// [Alien pure view (ts) | 52 fns, 0 structs | 48 effectful]
// effects: sys-exec=9
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
const al_eq = (a: any, b: any): any => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
function al_equal(a: any, b: any): any { // equal: structural (NaN != NaN even in shared containers); returns true or null
  if (a === null || typeof a !== "object") return a === b ? true : null;
  if (b === null || typeof b !== "object") return null;
  if (Array.isArray(a) !== Array.isArray(b)) return null;
  if (a instanceof Map && b instanceof Map) return (a.size === b.size && [...a].every(([k, v]) => b.has(k) && al_equal(k, k) === true && al_equal(v, b.get(k)) === true)) ? true : null;
  if (a.constructor !== b.constructor) return null;
  const ka = Object.keys(a), kb = Object.keys(b);
  return (ka.length === kb.length && ka.every((k) => Object.prototype.hasOwnProperty.call(b, k) && al_equal(a[k], b[k]) === true)) ? true : null;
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
function al_at(v: any, i: any): any { // at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
  if (v === null) return null;
  const b = typeof v === "string" ? al_bytes(v) : v; // strings are byte strings (UTF-8)
  const k = i < 0 ? b.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= b.length) throw new Error("Index out of bounds");
  return (b instanceof Uint8Array || b instanceof Int32Array) ? BigInt(b[k]) : b[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
function al_len(v: any): any { // len: nil -> 0n, strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  if (v === null) return 0n;
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Print a [PASS]/[FAIL] line for one self-test check and return its boolean outcome. */
/** @caps !io */
export function xaoStReport(name: unknown, ok: unknown, detail: unknown): unknown {
  print(((al_truthy(ok) ? "[PASS] " : "[FAIL] ") + name + ((al_len(detail) === 0n) ? "" : (" -- " + detail))));
  return ok;
}

/** Self-test assertion verifying an expression optimizes to expected output with a verified proof. */
/** @caps !io */
export function xaoStCheckOpt(name: unknown, expr: unknown, expected: unknown, laws: unknown): unknown {
  const [opt, steps, ok] = xaoOptimizeExpr(expr, laws, 4n, 250n);
  const pass = (al_truthy(ok) ? al_equal(opt, expected) : null);
  return xaoStReport(name, pass, (formatSexp(expr) + " => " + formatSexp(opt) + " (expected " + formatSexp(expected) + ", steps=" + al_str(xaoProperListLen(steps)) + ", verified=" + (al_truthy(ok) ? "t" : "nil") + ")"));
}

/** Self-test custom --laws file loading, directional/bidi rewrites, and built-in name collision rejection. */
/** @caps (!io !fs !try) */
export function xaoStTestCustomLaws(baseLaws: unknown, tmpDir: unknown): unknown {
  const lpath = xaoPathJoin(tmpDir, "custom-laws.aln");
  const lsrc = ("(law double-sq (x) (+ (sq x) (sq x)) (fxshl (sq x) 1))\n" + "(bidi-law comb-assoc (x y z) (comb (comb x y) z) (comb x (comb y z)))\n" + "(law comb-zero (x) (comb x zero) x)\n");
  writeFile(lpath, lsrc);
  const lres = xaoLoadLawsFile(lpath);
  if ((head(lres) === null)) {
    return xaoStReport("custom-laws-load", null, tail(lres));
  } else {
    const merged = xaoAppendFast(baseLaws, tail(lres));
    const ok1 = xaoStCheckOpt("custom-law-dir", [sym("let"), [[sym("n"), 5n]], [sym("+"), [sym("sq"), sym("n")], [sym("sq"), sym("n")]]], [sym("let"), [[sym("n"), 5n]], [sym("fxshl"), [sym("sq"), sym("n")], 1n]], merged);
    const ok2 = xaoStCheckOpt("custom-law-bidi", [sym("comb"), [sym("comb"), sym("a"), sym("zero")], sym("b")], [sym("comb"), sym("a"), sym("b")], merged);
    const shRes = xaoParseLawForms([[sym("law"), sym("add-zero-r"), [sym("x")], [sym("+"), sym("x"), 0n], 999n]]);
    const cfRes = xaoParseLawForms([[sym("law"), sym("const-fold"), [sym("x")], [sym("+"), sym("x"), 0n], 999n]]);
    const ok3 = xaoStReport("custom-law-builtin-collision-rejected", (al_bool((head(shRes) === null)) && al_bool((head(cfRes) === null))), "rejected custom laws colliding with add-zero-r / const-fold");
    return (al_truthy(ok1) ? (al_truthy(ok2) ? ok3 : null) : null);
  }
}

/** Negative self-test verifying the zero-trust proof checker rejects 5 classes of forged rewrite proofs. */
/** @caps !io */
export function xaoStTestTampered(laws: unknown): unknown {
  const r1 = xaoVerifyRewrite(
    [sym("+"), sym("a"), 0n],
    sym("b"),
    [[[sym("+"), sym("a"), 0n], sym("b"), sym("add-zero-r"), sym("fwd")]],
    laws
  );
  const r2 = xaoVerifyRewrite(
    sym("a"),
    [sym("+"), sym("a"), 0n],
    [[sym("a"), [sym("+"), sym("a"), 0n], sym("add-zero-r"), sym("bwd")]],
    laws
  );
  const r3 = xaoVerifyRewrite(
    [sym("*"), [sym("print"), 1n], 0n],
    0n,
    [[[sym("*"), [sym("print"), 1n], 0n], 0n, sym("mul-zero-r"), sym("fwd")]],
    laws
  );
  const r4 = xaoVerifyRewrite(
    [sym("+"), 2n, 3n],
    6n,
    [[[sym("+"), 2n, 3n], 6n, sym("const-fold"), sym("fwd")]],
    laws
  );
  const r5 = xaoVerifyRewrite(
    [sym("+"), [sym("+"), sym("a"), 0n], 0n],
    sym("a"),
    [[[sym("+"), sym("a"), 0n], sym("a"), sym("add-zero-r"), sym("fwd")]],
    laws
  );
  const pass = (
    al_bool((r1 === null)) &&
    (
      al_bool((r2 === null)) &&
      (al_bool((r3 === null)) && (al_bool((r4 === null)) && al_bool((r5 === null))))
    )
  );
  return xaoStReport("tampered-proof-rejection", pass, (al_truthy(pass) ? "all 5 tampered proofs rejected" : "FAILURE: a tampered proof was accepted!"));
}

/** Locate the sibling alien-compiler binary via /proc/$PPID/exe (or build/ fallback) for e2e parity self-tests. */
/** @caps (!fs-ro !exec) */
export function xaoResolveCompiler(): unknown {
  const ex = sysExec(["/bin/sh", "-c", "exec /usr/bin/readlink -n -- \"/proc/$PPID/exe\""], "");
  const path = nth(1n, ex);
  const sib = (
    ((head(ex) === 0n) && (al_len(path) > 0n) && (al_at(path, 0n) === 47n))
      ? xaoPathJoin(xaoDirname(path), "alien-compiler")
      : null
  );
  if (((!(sib === null)) && al_truthy(xaoExecutableP(sib)))) {
    return sib;
  } else if (al_truthy(xaoExecutableP("build/alien-compiler"))) {
    return "build/alien-compiler";
  } else {
    return null;
  }
}

/** Compile and execute original vs optimized programs with alien-compiler to confirm exact runtime and BigInt eq parity. */
/** @caps (!io !fs !exec) */
export function xaoStE2eParity(laws: unknown, tmpDir: unknown): unknown {
  const comp = xaoResolveCompiler();
  if ((comp === null)) {
    return xaoStReport("e2e-compile-parity", null, "alien-compiler binary not found");
  } else {
    const origSrcP = xaoPathJoin(tmpDir, "original.aln");
    const optSrcP = xaoPathJoin(tmpDir, "optimized.aln");
    const origBinP = xaoPathJoin(tmpDir, "original.elf");
    const optBinP = xaoPathJoin(tmpDir, "optimized.elf");
    const progTxt = ("(defun calc (a b c)\n" + "  (let* ((p (+ (* a b) (* a c)))\n" + "         (q (- (+ p b) p))\n" + "         (s (fx* a 8))\n" + "         (k (fx+ (fx* 3 4) (fx- 10 5)))\n" + "         (d (if (fx> a 0) (fx+ s k) (fx+ s k))))\n" + "    (+ p (+ q d))))\n\n" + "(defun list-id (x y z)\n" + "  (car (cons (append (reverse (reverse (list x y z))) nil) (list 99))))\n\n" + "(defun keep-effect (x) !io\n" + "  (progn (* (print x) 0) (fx* x 4)))\n\n" + "(defun bigint-id-run ()\n" + "  (let ((x 1152921504606846976))\n" + "    (eq x (+ x 0))))\n\n" + "(defun main () !io\n" + "  (list (calc 5 3 7) (list-id 1 2 3) (keep-effect 9)))\n");
    const pres = xaoParseLisp(progTxt);
    if ((head(pres) === null)) {
      return xaoStReport("e2e-compile-parity", null, tail(pres));
    } else {
      const [oforms, dcnt, rcnt, vcnt, onodes, nnodes] = xaoOptimizeProgram(tail(pres), laws, 4n, 250n);
      const optTxt = formatProgram(oforms);
      writeFile(origSrcP, progTxt);
      writeFile(optSrcP, optTxt);
      const c1 = sysExec(
        [comp, "--call", "xa-compile-air-m4b-elf-packed", "--aln-file-arg", origSrcP, "--out-elf", origBinP],
        ""
      );
      const c2 = sysExec(
        [comp, "--call", "xa-compile-air-m4b-elf-packed", "--aln-file-arg", optSrcP, "--out-elf", optBinP],
        ""
      );
      const rc1 = nth(0n, c1);
      const rc2 = nth(0n, c2);
      if (((!(rc1 === 0n)) || (!(rc2 === 0n)))) {
        return xaoStReport("e2e-compile-parity", null, ("compile failed rc1=" + al_str(rc1) + " rc2=" + al_str(rc2)));
      } else {
        const r1 = sysExec([origBinP, "--call", "main"], "");
        const r2 = sysExec([optBinP, "--call", "main"], "");
        const big1 = sysExec([origBinP, "--call", "bigint-id-run"], "");
        const big2 = sysExec([optBinP, "--call", "bigint-id-run"], "");
        const rrc1 = nth(0n, r1);
        const rrc2 = nth(0n, r2);
        const out1 = nth(1n, r1);
        const out2 = nth(1n, r2);
        const pass = (
          al_bool((rrc1 === 0n)) &&
          (
            al_bool((rrc2 === 0n)) &&
            (
              al_equal(out1, out2) &&
              (
                al_bool((head(big1) === 0n)) &&
                (
                  al_bool((head(big2) === 0n)) &&
                  (
                    al_equal(nth(1n, big1), "nil\n") &&
                    (
                      al_equal(big1, big2) &&
                      (al_bool((rcnt === 2n)) && (al_bool((vcnt === 2n)) && al_bool((nnodes < onodes))))
                    )
                  )
                )
              )
            )
          )
        );
        return xaoStReport("e2e-compile-parity", pass, ("defuns=" + al_str(dcnt) + " rewritten=" + al_str(rcnt) + " verified=" + al_str(vcnt) + " nodes=" + al_str(onodes) + "->" + al_str(nnodes) + " parity=" + (al_equal(out1, out2) ? "EXACT" : "MISMATCH")));
      }
    }
  }
}

/** Self-test assertion checking whole-program AST optimization equality and 100% proof verification. */
/** @caps !io */
export function xaoStCheckProg(name: unknown, src: unknown, expectedForms: unknown, laws: unknown): unknown {
  const pres = xaoParseLisp(src);
  if ((head(pres) === null)) {
    return xaoStReport(name, null, tail(pres));
  } else {
    const [oforms, dcnt, rcnt, vcnt, _on, _nn] = xaoOptimizeProgram(tail(pres), laws, 4n, 250n);
    const pass = (al_equal(oforms, expectedForms) && al_bool((rcnt === vcnt)));
    return xaoStReport(name, pass, (formatProgram(oforms) + " (expected " + formatProgram(expectedForms) + ")"));
  }
}

/** Self-test assertion checking whole-program optimization and print-back text formatting. */
/** @caps !io */
export function xaoStCheckText(name: unknown, src: unknown, expectedText: unknown, laws: unknown): unknown {
  const pres = xaoParseLisp(src);
  if ((head(pres) === null)) {
    return xaoStReport(name, null, tail(pres));
  } else {
    const [oforms, dcnt, rcnt, vcnt, _on, _nn] = xaoOptimizeProgram(tail(pres), laws, 4n, 250n);
    const out = xaoFormatOut(oforms);
    const pass = (al_equal(out, expectedText) && al_bool((rcnt === vcnt)));
    return xaoStReport(name, pass, (out + " (expected " + expectedText + ")"));
  }
}

/** Run a table of kept-expression checks in order, printing every result even after a failure. */
// local
/** @caps !io */
function xaoStKeptList(cases: readonly [string, unknown][], laws: readonly (readonly unknown[])[]): boolean {
  if ((cases === null)) {
    return true;
  } else {
    const ok = xaoStCheckOpt(head(cases)[0], head(cases)[1], head(cases)[1], laws);
    const rest = xaoStKeptList(tail(cases), laws);
    return (al_truthy(ok) ? rest : null);
  }
}

/** Run a table of (name expr expected) expression checks in order, printing every result even after a failure. */
// local
/** @caps !io */
function xaoStOptList(cases: readonly (readonly unknown[])[], laws: readonly (readonly unknown[])[]): boolean {
  if ((cases === null)) {
    return true;
  } else {
    const ok = xaoStCheckOpt(nth(0n, head(cases)), nth(1n, head(cases)), nth(2n, head(cases)), laws);
    const rest = xaoStOptList(tail(cases), laws);
    return (al_truthy(ok) ? rest : null);
  }
}

/** Run a table of (name src expected-text) whole-program text checks in order. */
// local
/** @caps !io */
function xaoStTextList(cases: readonly (readonly string[])[], laws: readonly (readonly unknown[])[]): boolean {
  if ((cases === null)) {
    return true;
  } else {
    const ok = xaoStCheckText(nth(0n, head(cases)), nth(1n, head(cases)), nth(2n, head(cases)), laws);
    const rest = xaoStTextList(tail(cases), laws);
    return (al_truthy(ok) ? rest : null);
  }
}

/** Run a table of (name . src) guarded kept-program checks in order. */
// local
/** @caps (!io !fs-ro !try) */
function xaoStKeptGuardedList(cases: readonly [string, string][], dir: string, laws: readonly (readonly unknown[])[]): boolean {
  if ((cases === null)) {
    return true;
  } else {
    const ok = xaoStKeptGuarded(head(cases)[0], head(cases)[1], dir, laws);
    const rest = xaoStKeptGuardedList(tail(cases), dir, laws);
    return (al_truthy(ok) ? rest : null);
  }
}

/** Type expressions that are not refinements must come back intact, with an empty predicate slot. */
// local
function xaoStUnsplitTypeP(ty: unknown): boolean {
  return al_equal(xaoSplitRetRefinementWith(ty, null), cons(ty, null));
}

/**
 * f64 literals: every arithmetic law needs a proven fixnum/integer operand, so none may fire on a float operand;
 * 0.0 / -0.0 must stay distinct leaves; NaN-producing / sign-sensitive shapes must survive untouched.
 */
/** @caps !io */
export function xaoStTestFloatLiterals(laws: unknown): unknown {
  return xaoStTextList([
    ["float-add-zero-kept", "(def f (u) (+ 1.5 0))", "(def f (u) (+ 1.5 0))\n"],
    ["float-add-zero-neg0-kept", "(def f (u) (+ -0.0 0))", "(def f (u) (+ -0.0 0))\n"],
    ["float-mul-zero-kept", "(def f (u) (* 1.5 0))", "(def f (u) (* 1.5 0))\n"],
    ["float-sub-self-kept", "(def f (u) (- 1.5 1.5))", "(def f (u) (- 1.5 1.5))\n"],
    [
      "float-var-laws-kept",
      "(def f (u) (let ((y 2.5)) (list (+ y 0) (* 0 y) (- y y) (* y 1))))",
      "(def f (u) (let ((y 2.5)) (list (+ y 0) (* 0 y) (- y y) (* y 1))))\n"
    ],
    [
      "float-signed-zero-distinct",
      "(def f (a) (list (f64/ a 0.0) (f64/ a -0.0) (if (f64< a 1e0) 0.0 -0.0)))",
      "(def f (a) (list (f64/ a 0.0) (f64/ a -0.0) (if (f64< a 1.0) 0.0 -0.0)))\n"
    ],
    [
      "float-quoted-signed-zero",
      "(def f (u) (list '(0.0) '(-0.0) 1e22 5e-324))",
      "(def f (u) (list '(0.0) '(-0.0) 1.0e+22 5.0e-324))\n"
    ],
    [
      "float-if-same-and-int-fold",
      "(def f (c) (list (if c 1.5 1.5) (fx+ 2 3)))",
      "(def f (c) (list 1.5 5))\n"
    ]
  ], laws);
}

/** Comprehensive soundness regression suite covering typing, shadowing, trap-order, identity, and binder edge cases. */
/** @caps !io */
export function xaoStTestSoundness(laws: unknown): unknown {
  return xaoAllPass(
    xaoStKeptList([
      cons("unsound-not-not-kept", [sym("not"), [sym("not"), sym("x")]]),
      cons("unsound-and-x-t-kept", [sym("and"), sym("x"), true]),
      cons("unsound-or-x-nil-kept", [sym("or"), sym("x"), null]),
      cons("untyped-mul-zero-kept", [sym("*"), sym("x"), 0n]),
      cons("untyped-sub-self-kept", [sym("-"), sym("x"), sym("x")]),
      cons("untyped-add-zero-kept", [sym("+"), sym("x"), 0n]),
      cons("untyped-mul-one-kept", [sym("*"), sym("x"), 1n]),
      cons("untyped-cancel-kept", [sym("-"), [sym("+"), sym("x"), sym("y")], sym("y")]),
      cons(
        "partial-vec-ref-if-same",
        [sym("if"), sym("c"), [sym("vec-ref"), sym("v"), 0n], [sym("vec-ref"), sym("v"), 0n]]
      ),
      cons(
        "shadow-op-let",
        [
          sym("let"),
          [[sym("fx*"), [sym("lambda"), [sym("a"), sym("b")], [sym("+"), sym("a"), sym("b")]]]],
          [sym("fx*"), sym("x"), 8n]
        ]
      ),
      cons(
        "shadow-rhs-op-let",
        [
          sym("let"),
          [[sym("fxshl"), [sym("lambda"), [sym("a"), sym("b")], 0n]]],
          [sym("fx*"), sym("x"), 8n]
        ]
      )
    ], laws),
    xaoStCheckProg("def-typed-int-laws", "(def f1 ((x i64)) -> i64 (requires (>= x 0)) (fx* x 0))\n(def- f2 ((x i64)) -> i64 (fx+ x 0))", [
      [
        sym("def"),
        sym("f1"),
        [[sym("x"), sym("i64")]],
        sym("->"),
        sym("i64"),
        [sym("requires"), [sym(">="), sym("x"), 0n]],
        0n
      ],
      [sym("def-"), sym("f2"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), sym("x")]
    ], laws),
    (() => {
      const [opt, _st, ok] = xaoOptimizeExpr([sym("fx*"), sym("x"), 8n], laws, 0n, 0n);
      return xaoStReport("zero-cap-cutoff-safe", (al_truthy(ok) ? al_equal(opt, [sym("fx*"), sym("x"), 8n]) : null), "cutoff preserved expr");
    })(),
    xaoStKeptList([
      cons("untyped-rev-rev-kept", [sym("reverse"), [sym("reverse"), sym("x")]]),
      cons("untyped-append-nil-r-kept", [sym("append"), sym("x"), null])
    ], laws),
    xaoStKept(
      "improper-list-rev-rev-kept",
      [sym("reverse"), [sym("reverse"), [sym("quote"), cons(1n, 2n)]]],
      laws
    ),
    xaoStKept(
      "improper-list-append-nil-r-kept",
      [sym("append"), [sym("quote"), cons(1n, 2n)], null],
      laws
    ),
    xaoStKeptList([
      cons(
        "proper-list-rev-rev-keeps-copy",
        [sym("reverse"), [sym("reverse"), [sym("list"), sym("a"), sym("b")]]]
      ),
      cons("proper-list-append-keeps-copy", [sym("append"), [sym("cons"), sym("a"), null], null])
    ], laws),
    xaoStCheckProg("list-copy-identity", "(def f (a b) (let ((xs (list a b))) (list (eq xs (append xs nil)) (eq xs (reverse (reverse xs))))))", [
      [
        sym("def"),
        sym("f"),
        [sym("a"), sym("b")],
        [
          sym("let"),
          [[sym("xs"), [sym("list"), sym("a"), sym("b")]]],
          [
            sym("list"),
            [sym("eq"), sym("xs"), [sym("append"), sym("xs"), null]],
            [sym("eq"), sym("xs"), [sym("reverse"), [sym("reverse"), sym("xs")]]]
          ]
        ]
      ]
    ], laws),
    xaoStKeptList([
      cons("trapping-cond-if-same-kept", [sym("if"), [sym("car"), 42n], 1n, 1n]),
      cons("trapping-cdr-car-cons-kept", [sym("car"), [sym("cons"), 1n, [sym("car"), 42n]]]),
      cons("trapping-car-cdr-cons-kept", [sym("cdr"), [sym("cons"), [sym("car"), 42n], 1n]]),
      cons("impure-fxadd-assoc-kept", [sym("fx+"), [sym("fx+"), sym("a"), sym("b")], [sym("print"), 1n]])
    ], laws),
    xaoStCheckProg("bignum-fxmul-zero-kept", "(def f ((x i64) (y i64)) (fx* (+ x y) 0))", [
      [
        sym("def"),
        sym("f"),
        [[sym("x"), sym("i64")], [sym("y"), sym("i64")]],
        [sym("fx*"), [sym("+"), sym("x"), sym("y")], 0n]
      ]
    ], laws),
    xaoStCheckProg("typed-fxmul-distrib-factor", "(def f ((a i64) (b i64) (c i64)) -> i64 (fx+ (fx* a b) (fx* a c)))", [
      [
        sym("def"),
        sym("f"),
        [[sym("a"), sym("i64")], [sym("b"), sym("i64")], [sym("c"), sym("i64")]],
        sym("->"),
        sym("i64"),
        [sym("fx*"), sym("a"), [sym("fx+"), sym("b"), sym("c")]]
      ]
    ], laws),
    xaoStCheckProg("bind-shadows-intvar", "(def f ((x i64)) (bind (x y) (values \"a\" 1) (fx+ x 0)))", [
      [
        sym("def"),
        sym("f"),
        [[sym("x"), sym("i64")]],
        [sym("bind"), [sym("x"), sym("y")], [sym("values"), "a", 1n], [sym("fx+"), sym("x"), 0n]]
      ]
    ], laws),
    xaoStCheckProg("bind-preserves-outer-intvar", "(def f ((x i64)) -> i64 (bind (a b) (values 1 2) (fx+ x 0)))", [
      [
        sym("def"),
        sym("f"),
        [[sym("x"), sym("i64")]],
        sym("->"),
        sym("i64"),
        [sym("bind"), [sym("a"), sym("b")], [sym("values"), 1n, 2n], sym("x")]
      ]
    ], laws),
    xaoStCheckProg("match-pat-shadows-intvar", "(def f ((x i64) (p any)) (match p ((cons x y) (fx+ x 0)) (_ 0)))", [
      [
        sym("def"),
        sym("f"),
        [[sym("x"), sym("i64")], [sym("p"), sym("any")]],
        [
          sym("match"),
          sym("p"),
          [[sym("cons"), sym("x"), sym("y")], [sym("fx+"), sym("x"), 0n]],
          [sym("_"), 0n]
        ]
      ]
    ], laws),
    xaoStCheckProg("let-shadow-kills-intvar", "(def f ((x i64)) (let ((x \"str\")) (fx+ x 0)))", [
      [
        sym("def"),
        sym("f"),
        [[sym("x"), sym("i64")]],
        [sym("let"), [[sym("x"), "str"]], [sym("fx+"), sym("x"), 0n]]
      ]
    ], laws),
    xaoStCheckProg("recv-match-pat-kills-intvar", "(def f ((x i64)) !actors (recv-match (x (fx+ x 0))))", [
      [
        sym("def"),
        sym("f"),
        [[sym("x"), sym("i64")]],
        sym("!actors"),
        [sym("recv-match"), [sym("x"), [sym("fx+"), sym("x"), 0n]]]
      ]
    ], laws),
    xaoAllPass(
      xaoStCheckProg("fix-result-exact-arity-3arg-kept", "(def f ((a i64)) (let ((y (fx+ a 1 2))) (fx* y 0)))", [
        [
          sym("def"),
          sym("f"),
          [[sym("a"), sym("i64")]],
          [sym("let"), [[sym("y"), [sym("fx+"), sym("a"), 1n, 2n]]], [sym("fx*"), sym("y"), 0n]]
        ]
      ], laws),
      xaoStCheckProg("fix-result-exact-arity-2arg-opt", "(def f ((a i64)) (let ((y (fx+ a 1))) (fx* y 0)))", [
        [
          sym("def"),
          sym("f"),
          [[sym("a"), sym("i64")]],
          [sym("let"), [[sym("y"), [sym("fx+"), sym("a"), 1n]]], 0n]
        ]
      ], laws)
    ),
    xaoStCheckProg("data-variant-top-shadow", "(data Foo (car (x i64))) (def f (a) (car (cons a 1)))", [
      [sym("data"), sym("foo"), [sym("car"), [sym("x"), sym("i64")]]],
      [sym("def"), sym("f"), [sym("a")], [sym("car"), [sym("cons"), sym("a"), 1n]]]
    ], laws),
    xaoStCheckProg("letstar-bind-verify-int", "(def f ((x i64)) -> i64 (let* ((a (fx+ x 0)) (b (fx* a 1))) b))", [
      [
        sym("def"),
        sym("f"),
        [[sym("x"), sym("i64")]],
        sym("->"),
        sym("i64"),
        [sym("let*"), [[sym("a"), sym("x")], [sym("b"), sym("a")]], sym("b")]
      ]
    ], laws),
    xaoStCheckProg("list-param-rev-rev-kept", "(def f ((xs list)) (reverse (reverse xs)))", [[sym("def"), sym("f"), [[sym("xs"), sym("list")]], [sym("reverse"), [sym("reverse"), sym("xs")]]]], laws),
    xaoStCheckProg("list-param-append-nil-kept", "(def f ((xs list)) (append xs nil))", [[sym("def"), sym("f"), [[sym("xs"), sym("list")]], [sym("append"), sym("xs"), null]]], laws),
    xaoStCheckProg("unchecked-let-ann-kept", "(def f () (let (((x i64) \"boom\")) (fx* x 0)))", [
      [
        sym("def"),
        sym("f"),
        null,
        [sym("let"), [[[sym("x"), sym("i64")], "boom"]], [sym("fx*"), sym("x"), 0n]]
      ]
    ], laws),
    xaoStCheckProg("unchecked-letstar-ann-kept", "(def f () (let* (((x i64) \"boom\")) (fx+ x 0)))", [
      [
        sym("def"),
        sym("f"),
        null,
        [sym("let*"), [[[sym("x"), sym("i64")], "boom"]], [sym("fx+"), sym("x"), 0n]]
      ]
    ], laws),
    xaoStCheckProg("unchecked-lambda-ann-kept", "(def f () (lambda ((x i64)) (fx* x 0)))", [[sym("def"), sym("f"), null, [sym("lambda"), [[sym("x"), sym("i64")]], [sym("fx*"), sym("x"), 0n]]]], laws),
    xaoStCheckProg("lambda-param-kills-intvar", "(def f ((x i64)) (funcall (lambda (x) (fx+ x 0)) \"s\"))", [
      [
        sym("def"),
        sym("f"),
        [[sym("x"), sym("i64")]],
        [sym("funcall"), [sym("lambda"), [sym("x")], [sym("fx+"), sym("x"), 0n]], "s"]
      ]
    ], laws),
    xaoStCheckProg("letstar-shadow-kills-outer-intvar", "(def f () (let* ((x 1) (x \"s\")) (fx+ x 0)))", [
      [
        sym("def"),
        sym("f"),
        null,
        [sym("let*"), [[sym("x"), 1n], [sym("x"), "s"]], [sym("fx+"), sym("x"), 0n]]
      ]
    ], laws),
    (() => {
      const t1 = xaoVerifyRewrite(
        [sym("fx+"), [sym("fx/"), 1n, 0n], [sym("car"), 5n]],
        [sym("fx+"), [sym("car"), 5n], [sym("fx/"), 1n, 0n]],
        [
          [
            [sym("fx+"), [sym("fx/"), 1n, 0n], [sym("car"), 5n]],
            [sym("fx+"), [sym("car"), 5n], [sym("fx/"), 1n, 0n]],
            sym("fxadd-comm"),
            sym("fwd")
          ]
        ],
        laws
      );
      const t2 = xaoVerifyRewrite(
        [sym("+"), [sym("len"), 5n], [sym("car"), 5n]],
        [sym("+"), [sym("car"), 5n], [sym("len"), 5n]],
        [
          [
            [sym("+"), [sym("len"), 5n], [sym("car"), 5n]],
            [sym("+"), [sym("car"), 5n], [sym("len"), 5n]],
            sym("add-comm"),
            sym("fwd")
          ]
        ],
        laws
      );
      const ok = (al_bool((t1 === null)) && al_bool((t2 === null)));
      return xaoStReport("comm-trap-order-guarded", ok, "fxadd-comm and add-comm reject trapping operands");
    })(),
    xaoStCheckProg("allowbig-struct-ret-int-not-fix", "(defstruct pair2 (a i64) (b i64)) (def mk ((x i64) (y i64)) -> pair2 (make-pair2 (fx+ x 0) (fx* y 0)))", [
      [sym("defstruct"), sym("pair2"), [sym("a"), sym("i64")], [sym("b"), sym("i64")]],
      [
        sym("def"),
        sym("mk"),
        [[sym("x"), sym("i64")], [sym("y"), sym("i64")]],
        sym("->"),
        sym("pair2"),
        [sym("make-pair2"), [sym("fx+"), sym("x"), 0n], [sym("fx*"), sym("y"), 0n]]
      ]
    ], laws),
    xaoStCheckProg("int-result-exact-arity-len-kept", "(def f (x) (let ((y (len x 1))) (fx+ y 0)))", [
      [
        sym("def"),
        sym("f"),
        [sym("x")],
        [sym("let"), [[sym("y"), [sym("len"), sym("x"), 1n]]], [sym("fx+"), sym("y"), 0n]]
      ]
    ], laws),
    (() => {
      const impLet = cons(sym("let"), cons(cons([sym("x"), [sym("print"), 1n]], sym("bad")), [1n]));
      return xaoStReport("improper-let-impure", al_bool((xaoPureExprP(impLet) === null)), "improper let rejected as impure");
    })(),
    xaoStCheckProg("match-pattern-preserved", "(def f (p) (match p ((cons (fx+ 1 0) y) (fx+ 2 3)) (_ 0)))", [
      [
        sym("def"),
        sym("f"),
        [sym("p")],
        [sym("match"), sym("p"), [[sym("cons"), [sym("fx+"), 1n, 0n], sym("y")], 5n], [sym("_"), 0n]]
      ]
    ], laws),
    (() => {
      const sh = xaoCollectTopShadow([[sym("defstruct"), sym("mybox"), [sym("val"), sym("i64")]]], new Map());
      const ok = (
        al_bool(sh.has(sym("mybox"))) &&
        (
          al_bool(sh.has(sym("make-mybox"))) &&
          (
            al_bool(sh.has(sym("mybox-p"))) &&
            (al_bool(sh.has(sym("mybox-val"))) && al_bool(sh.has(sym("mybox-with-val"))))
          )
        )
      );
      return xaoStReport("struct-top-shadow-complete", ok, "struct ctor/pred/accessor/updater shadowed");
    })(),
    xaoStCheckProg("shadow-t-if-true-kept", "(def f (t) (if t 1 2))", [[sym("def"), sym("f"), [true], [sym("if"), true, 1n, 2n]]], laws),
    xaoStCheckProg("shadow-nil-append-kept", "(def f (nil) (append nil (list 1)))", [[sym("def"), sym("f"), [null], [sym("append"), null, [sym("list"), 1n]]]], laws)
  );
}

/** t1: macro-call guard, custom-law honesty */
/** @caps (!io !fs-ro !try) */
export function xaoStTestMacroGuardAndLaws(laws: unknown): unknown {
  const src1 = ("(defmacro nm (x) (if (pairp x) (len x) -1))" + "(defmacro qq (x) (quasiquote (quote (unquote x))))" + "(def f ((x i64)) (list (nm (fx+ 1 2)) (qq (fx+ x 0)) (fx+ x 0)))" + "(def g ((x i64)) (fx+ x 0))");
  const exp1 = [
    [
      sym("defmacro"),
      sym("nm"),
      [sym("x")],
      [sym("if"), [sym("pairp"), sym("x")], [sym("len"), sym("x")], -1n]
    ],
    [
      sym("defmacro"),
      sym("qq"),
      [sym("x")],
      [sym("quasiquote"), [sym("quote"), [sym("unquote"), sym("x")]]]
    ],
    [
      sym("def"),
      sym("f"),
      [[sym("x"), sym("i64")]],
      [
        sym("list"),
        [sym("nm"), [sym("fx+"), 1n, 2n]],
        [sym("qq"), [sym("fx+"), sym("x"), 0n]],
        [sym("fx+"), sym("x"), 0n]
      ]
    ],
    [sym("def"), sym("g"), [[sym("x"), sym("i64")]], sym("x")]
  ];
  const p1 = xaoParseLisp(src1);
  const r1 = (
    (head(p1) === null)
      ? null
      : (() => {
        const [of_, sv, cr] = xaoOptimizeProgramGuarded(tail(p1), laws, 4n, 250n, null, ".");
        return al_equal(of_, exp1);
      })()
  );
  const a1 = xaoStReport("macro-call-args-not-rewritten", r1, "defs calling macros are kept verbatim");
  const src2 = "(import nosuchmod) (def f ((x int)) (mystery (fx+ 1 2))) (def g ((x int)) (fx+ x 0))";
  const exp2 = [
    [sym("import"), sym("nosuchmod")],
    [sym("def"), sym("f"), [[sym("x"), sym("int")]], [sym("mystery"), [sym("fx+"), 1n, 2n]]],
    [sym("def"), sym("g"), [[sym("x"), sym("int")]], [sym("fx+"), sym("x"), 0n]]
  ];
  const p2 = xaoParseLisp(src2);
  const r2 = (
    (head(p2) === null)
      ? null
      : (() => {
        const [of_, sv, cr] = xaoOptimizeProgramGuarded(tail(p2), laws, 4n, 250n, null, ".");
        return (
          al_equal(of_, exp2) &&
          (al_bool((al_at(sv, 1n) === 0n)) && (al_bool((al_at(sv, 2n) === 0n)) && al_bool((cr === null))))
        );
      })()
  );
  const a2 = xaoStReport("unresolved-import-unknown-head-kept", r2, "unresolved import fails closed (unknown heads and builtins kept verbatim)");
  const bad = xaoParseLawForms([[sym("law"), sym("bad-inc"), [sym("x")], [sym("+"), sym("x"), 1n], sym("x")]]);
  const a3 = xaoStReport("custom-law-differential-reject", al_bool((head(bad) === null)), "(law bad (x) (+ x 1) x) rejected");
  const good = xaoParseLawForms(
    [
      [
        sym("law"),
        sym("dsq-t1"),
        [sym("x")],
        [sym("+"), [sym("*"), sym("x"), 2n], [sym("*"), sym("x"), 2n]],
        [sym("*"), sym("x"), 4n]
      ]
    ]
  );
  const r4 = (
    (head(good) === null)
      ? null
      : (() => {
        const p4 = xaoParseLisp("(def f ((x i64)) -> i64 (+ (* x 2) (* x 2)))");
        const [of_, sv, cr] = xaoOptimizeProgramGuarded(tail(p4), xaoAppendFast(laws, tail(good)), 4n, 250n, null, ".");
        return (
          al_bool((al_at(sv, 1n) === 1n)) &&
          (al_bool((al_at(sv, 2n) === 0n)) && al_bool((al_at(sv, 5n) === 1n)))
        );
      })()
  );
  const a4 = xaoStReport("custom-law-rewrite-not-counted-verified", r4, "rewritten=1 verified=0 unverified_custom=1");
  const src5 = ("(defmacro gen (name) (quasiquote (defmacro (unquote name) (x) (quasiquote (quote (unquote x))))))" + "(gen dm)" + "(def f ((x int)) (dm (+ x 0)))" + "(def g ((x int)) (+ x 0))");
  const exp5 = [
    [
      sym("defmacro"),
      sym("gen"),
      [sym("name")],
      [
        sym("quasiquote"),
        [
          sym("defmacro"),
          [sym("unquote"), sym("name")],
          [sym("x")],
          [sym("quasiquote"), [sym("quote"), [sym("unquote"), sym("x")]]]
        ]
      ]
    ],
    [sym("gen"), sym("dm")],
    [sym("def"), sym("f"), [[sym("x"), sym("int")]], [sym("dm"), [sym("+"), sym("x"), 0n]]],
    [sym("def"), sym("g"), [[sym("x"), sym("int")]], [sym("+"), sym("x"), 0n]]
  ];
  const p5 = xaoParseLisp(src5);
  const r5 = (
    (head(p5) === null)
      ? null
      : (() => {
        const [of_, sv, cr] = xaoOptimizeProgramGuarded(tail(p5), laws, 4n, 250n, true, ".");
        return (
          al_equal(of_, exp5) &&
          (
            al_bool((al_at(sv, 0n) === 2n)) &&
            (al_bool((al_at(sv, 1n) === 0n)) && (al_bool((al_at(sv, 2n) === 0n)) && al_bool((cr === null))))
          )
        );
      })()
  );
  const a5 = xaoStReport("macro-generated-macro-args-not-rewritten", r5, "a top-level macro call fails closed: every def kept, no Lean records");
  const bigl = xaoParseLawForms([[sym("law"), sym("bigonly"), [sym("x")], [sym("fxand"), [sym("*"), sym("x"), sym("x")], 1024n], 0n]]);
  const a6 = xaoStReport("custom-law-big-values-rejected", al_bool((head(bigl) === null)), "(fxand (* x x) 1024) = 0 fails for x = 32 (sampled)");
  const fxw = xaoParseLawForms(
    [
      [
        sym("law"),
        sym("fxwrap"),
        [sym("x")],
        [sym("fx*"), sym("x"), sym("x")],
        [sym("*"), sym("x"), sym("x")]
      ]
    ]
  );
  const a7 = xaoStReport("custom-law-fx-wrap-semantics", al_bool((head(fxw) === null)), "fx* wraps at 61 bits, * does not");
  const okl = xaoParseLawForms(
    [
      [
        sym("law"),
        sym("fxcomm2"),
        [sym("x"), sym("y")],
        [sym("fx*"), sym("x"), sym("y")],
        [sym("fx*"), sym("y"), sym("x")]
      ],
      [
        sym("law"),
        sym("adist"),
        [sym("x"), sym("y"), sym("z")],
        [sym("*"), sym("x"), [sym("+"), sym("y"), sym("z")]],
        [sym("+"), [sym("*"), sym("x"), sym("y")], [sym("*"), sym("x"), sym("z")]]
      ]
    ]
  );
  const a8 = xaoStReport("custom-law-valid-accepted", al_bool((!(head(okl) === null))), "valid fx/generic laws accepted");
  const lenl = xaoParseLawForms([[sym("law"), sym("lenlaw"), [sym("x")], [sym("len"), sym("x")], [sym("len"), sym("x")]]]);
  const a9 = xaoStReport("custom-law-unsupported-op-noted", (
    al_bool((!(head(lenl) === null))) &&
    al_equal(xaoLsUnsupported(xaoLawLhs(head(tail(lenl)))), "len")
  ), "laws with unevaluable operators are reported as unchecked");
  return (
    al_truthy(a1)
      ? (
        al_truthy(a2)
          ? (
            al_truthy(a3)
              ? (
                al_truthy(a4)
                  ? (
                    al_truthy(a5)
                      ? (
                        al_truthy(a6)
                          ? (
                            al_truthy(a7)
                              ? (
                                al_truthy(a8)
                                  ? (
                                    al_truthy(a9)
                                      ? xaoStCheckProg("quasiquote-template-kept", "(def f ((x i64)) (list (quasiquote (a (unquote (fx+ x 0)) (fx+ 1 2))) (fx+ x 0)))", [
                                        [
                                          sym("def"),
                                          sym("f"),
                                          [[sym("x"), sym("i64")]],
                                          [
                                            sym("list"),
                                            [sym("quasiquote"), [sym("a"), [sym("unquote"), [sym("fx+"), sym("x"), 0n]], [sym("fx+"), 1n, 2n]]],
                                            sym("x")
                                          ]
                                        ]
                                      ], laws)
                                      : null
                                  )
                                  : null
                              )
                              : null
                          )
                          : null
                      )
                      : null
                  )
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
}

/** Reject overflowing aggregate costs in both extraction tables, even if a later addition would wrap back positive. */
// local
function xaoStExtractionCostOverflow(): boolean {
  const maxCost = 1152921504606846975n;
  const args = [0n, 0n];
  const slots: bigint[] = new Array(al_idx(4n)).fill(-1n); // !unique
  const slots_2: bigint[] = mapPut(slots, 0n, maxCost); // !unique
  const sparse: XaoUniqSparseCosts = mapPut(new Map(), 0n, cons(maxCost, 0n));
  const d = xaoCostRelaxAll(
    null,
    null,
    null,
    1n,
    1n,
    args,
    10n,
    new Map(),
    slots_2,
    new Map(),
    new Map(),
    new Map(),
    null,
    1n
  );
  const s = xaoCostRelaxSparse(
    null,
    null,
    null,
    1n,
    1n,
    args,
    10n,
    new Map(),
    sparse,
    new Map(),
    new Map(),
    new Map(),
    null,
    1n
  );
  return (al_bool((xaoCostBestNid(d, 1n) === -1n)) && al_bool((!s.has(1n))));
}

/** Self-test verifying Lean 4 certificate emission, strict evalLet, hygiene, zero sorry/axiom, and uncertifiable cond revert. */
/** @caps !io */
export function xaoStTestEmitLeanProof(laws: unknown): unknown {
  const src = ("(def calc ((a i64) (b i64) (c i64)) -> i64\n" + "  (let* ((p (+ (* a b) (* a c)))\n" + "         (q (- (+ p b) p))\n" + "         (s (fx* a 8))\n" + "         (k (fx+ (fx* 3 4) (fx- 10 5)))\n" + "         (d (if (fx> a 0) (fx+ s k) (fx+ s k))))\n" + "    (+ p (+ q d))))\n" + "(def dead-br ((x i64) (y i64)) -> i64 (if t (fx+ x 0) y))\n" + "(def app-id ((x i64)) -> i64 (fx- x x))\n" + "(def strict-let (x) (let ((a (car x))) (if a 1 1)))\n" + "(def hy-param ((evalAdd i64) (ofFix i64)) -> i64 (fx+ evalAdd (fx* ofFix 0)))\n");
  const pres = xaoParseLisp(src);
  const condSrc = "(def cond-uncert ((x i64)) -> i64 (cond ((> x 0) (fx+ x 0)) (t x)))\n";
  const presCond = xaoParseLisp(condSrc);
  if (((head(pres) === null) || (head(presCond) === null))) {
    return xaoStReport("emit-lean-proof-cert", null, "parse failed");
  } else {
    const [_oforms, sv, crecs] = xaoOptimizeProgramCert(tail(pres), laws, 4n, 250n);
    const [oformsC, svC, _crecsC] = xaoOptimizeProgramCert(tail(presCond), laws, 4n, 250n);
    const [_oformsNc, _dcNc, rcntNc, _vcNc, _onNc, _nnNc] = xaoOptimizeProgram(tail(presCond), laws, 4n, 250n);
    const rcnt = al_at(sv, 1n);
    const vcnt = al_at(sv, 2n);
    const leanTxt = xaoEmitLeanProofText(crecs, laws);
    const hasImp = xaoStrContainsP(leanTxt, "import alien_opt_rules");
    const hasNs = xaoStrContainsP(leanTxt, "namespace AlienOptCert");
    const hasMan = xaoStrContainsP(leanTxt, "theorem opt_cert_laws_certified");
    const hasCalc = xaoStrContainsP(leanTxt, "theorem opt_calc_v_sound");
    const hasDead = xaoStrContainsP(leanTxt, "theorem opt_dead_br_sound");
    const hasApp = xaoStrContainsP(leanTxt, "theorem opt_app_id_sound");
    const hasSlet = (
      al_truthy(xaoStrContainsP(leanTxt, "theorem opt_strict_let_sound (p_x : OptVal)"))
        ? (
          al_truthy(xaoStrContainsP(leanTxt, "(evalLet (evalCar (.ok p_x)) (fun _lv_0 => (evalIf (.ok _lv_0)"))
            ? xaoStrContainsP(leanTxt, "(evalLet (evalCar (.ok p_x)) (fun _lv_0 => (.ok (ofFix 1))))")
            : null
        )
        : null
    );
    const hasHy = xaoStrContainsP(leanTxt, "theorem opt_hy_param_sound (p_evaladd : BitVec 61) (p_offix : BitVec 61)");
    const hasAx = xaoStrContainsP(leanTxt, "#print axioms opt_calc_v_sound");
    const noSorry = (
      al_bool((!(al_truthy(xaoStrContainsP(leanTxt, "sorry"))))) &&
      (
        al_bool((!(al_truthy(xaoStrContainsP(leanTxt, "admit"))))) &&
        al_bool((!(al_truthy(xaoStrContainsP(leanTxt, "axiom ")))))
      )
    );
    const condReverted = (
      al_equal(oformsC, tail(presCond)) &&
      (
        al_bool((al_at(svC, 1n) === 0n)) &&
        (al_bool((al_at(svC, 2n) === 0n)) && al_bool((rcntNc === 1n)))
      )
    );
    const pass = (
      (rcnt === 5n)
        ? (
          (vcnt === 5n)
            ? (
              al_truthy(hasImp)
                ? (
                  al_truthy(hasNs)
                    ? (
                      al_truthy(hasMan)
                        ? (
                          al_truthy(hasCalc)
                            ? (
                              al_truthy(hasDead)
                                ? (
                                  al_truthy(hasApp)
                                    ? (
                                      al_truthy(hasSlet)
                                        ? (
                                          al_truthy(hasHy)
                                            ? (
                                              al_truthy(hasAx)
                                                ? (al_truthy(noSorry) ? (al_truthy(condReverted) ? xaoStExtractionCostOverflow() : null) : null)
                                                : null
                                            )
                                            : null
                                        )
                                        : null
                                    )
                                    : null
                                )
                                : null
                            )
                            : null
                        )
                        : null
                    )
                    : null
                )
                : null
            )
            : null
        )
        : null
    );
    return xaoStReport("emit-lean-proof-cert", pass, (
      al_truthy(pass)
        ? ("emitted AlienOptCert (5/5 defuns + strict evalLet + param hygiene + cond revert + manifest, 0 sorry, " + al_str(al_len(leanTxt)) + " B)")
        : "FAILED Lean 4 certificate generation checks"
    ));
  }
}

/** Self-test covering packed typed vectors, with-arena, refinements, match :when, recv-match :after, and module/import shadows. */
/** @caps !io */
export function xaoStTestSprint234(laws: unknown): unknown {
  const vecOpsOk = (
    al_truthy(xaoProperListAllP(
      [
        sym("f32-vec-make"),
        sym("f32-vec-from-list"),
        sym("f32-vecp"),
        sym("f32-vec-len"),
        sym("f32-vec-ref"),
        sym("f32-vec-set"),
        sym("f32-vec-dot"),
        sym("f32-vec-add"),
        sym("f32-vec-scale"),
        sym("f32-vec-sum"),
        sym("i32-vec-make"),
        sym("i32-vec-from-list"),
        sym("i32-vecp"),
        sym("i32-vec-len"),
        sym("i32-vec-ref"),
        sym("i32-vec-set"),
        sym("i32-vec-add"),
        sym("i32-vec-dot"),
        sym("i32-vec-sum"),
        sym("u8-vec-make"),
        sym("u8-vec-from-list"),
        sym("u8-vecp"),
        sym("u8-vec-len"),
        sym("u8-vec-ref"),
        sym("u8-vec-set"),
        sym("u8-vec-find"),
        sym("u8-vec-sum")
      ],
      ((op) => {
        return xaoPureOpP(op);
      })
    ))
      ? (
        al_truthy(xaoPureExprP([sym("f32-vec-dot"), sym("a"), sym("b")]))
          ? (
            al_truthy(xaoPureExprP([sym("i32-vec-sum"), sym("v")]))
              ? (
                al_truthy(xaoPureExprP([sym("u8-vec-find"), sym("buf"), 65n, 0n]))
                  ? (
                    al_truthy(xaoPureExprP([sym("with-arena"), [sym("+"), sym("x"), 0n]]))
                      ? (
                        (xaoPureExprP([sym("with-arena"), [sym("print"), 1n]]) === null)
                          ? (
                            (xaoPureExprP([sym("recv-match"), [sym("_"), 1n]]) === null)
                              ? (
                                (xaoPureExprP([sym("module"), sym("m")]) === null)
                                  ? (
                                    (xaoPureExprP([sym("import"), sym("m")]) === null)
                                      ? (
                                        (xaoPureExprP([sym("defvar"), sym("g"), 1n]) === null)
                                          ? (
                                            (xaoPureExprP([sym("setq"), sym("x"), 1n]) === null)
                                              ? (
                                                (xaoPureExprP([sym("while"), null, 1n]) === null)
                                                  ? (
                                                    al_truthy(xaoValidCapSpecP(sym("!dyn")))
                                                      ? (
                                                        al_truthy(xaoValidCapSpecP([sym("!io"), sym("!dyn")]))
                                                          ? (
                                                            al_bool((xaoValidCapSpecP(sym("!pure")) === null)) &&
                                                            al_bool((xaoValidCapSpecP([sym("!pure"), sym("!io")]) === null))
                                                          )
                                                          : null
                                                      )
                                                      : null
                                                  )
                                                  : null
                                              )
                                              : null
                                          )
                                          : null
                                      )
                                      : null
                                  )
                                  : null
                              )
                              : null
                          )
                          : null
                      )
                      : null
                  )
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
  const t1 = xaoStReport("sp234-27vecs-and-purity", vecOpsOk, "27 packed vecs + with-arena/recv-match/module/cap purity checks ok");
  const t2 = xaoStCheckOpt("sp234-pred-if-same", [
    sym("let"),
    [[sym("c"), 1n]],
    [sym("if"), sym("c"), [sym("f32-vecp"), sym("x")], [sym("f32-vecp"), sym("x")]]
  ], [sym("let"), [[sym("c"), 1n]], [sym("f32-vecp"), sym("x")]], laws);
  const t3 = (
    al_truthy(xaoStCheckOpt("sp234-partial-vec-cond-guarded", [sym("if"), [sym("f32-vec-ref"), sym("v"), 0n], 1n, 1n], [sym("if"), [sym("f32-vec-ref"), sym("v"), 0n], 1n, 1n], laws))
      ? (
        al_truthy(xaoStCheckOpt("sp234-partial-vec-carcons-guarded", [sym("car"), [sym("cons"), 1n, [sym("f32-vec-ref"), sym("v"), 0n]]], [sym("car"), [sym("cons"), 1n, [sym("f32-vec-ref"), sym("v"), 0n]]], laws))
          ? xaoStCheckOpt("sp234-partial-vec-ifsame-opt", [
            sym("let"),
            [[sym("c"), 1n]],
            [sym("if"), sym("c"), [sym("f32-vec-ref"), sym("v"), 0n], [sym("f32-vec-ref"), sym("v"), 0n]]
          ], [sym("let"), [[sym("c"), 1n]], [sym("f32-vec-ref"), sym("v"), 0n]], laws)
          : null
      )
      : null
  );
  const t4 = xaoStCheckOpt("sp234-arena-recv-zero-guarded", [
    sym("list"),
    [sym("*"), [sym("with-arena"), [sym("print"), 1n]], 0n],
    [sym("*"), [sym("recv-match"), [sym("x"), sym("x")]], 0n]
  ], [
    sym("list"),
    [sym("*"), [sym("with-arena"), [sym("print"), 1n]], 0n],
    [sym("*"), [sym("recv-match"), [sym("x"), sym("x")]], 0n]
  ], laws);
  const progSrc = ("(data (Option a) (None) (Some (val a)))\n" + "(struct (Box a) (val a))\n" + "(def ref-caps ((x i64 (> x 0)) (v !f32-vec)) -> (i64 (>= result 0)) (!io !fs-ro)\n" + "  (with-arena\n" + "    (let (((tmp !i32-vec) (i32-vec-make (fx+ 2 0) 0)))\n" + "      (fx+ x 0))))\n" + "(def match-when-opt ((o (Option i64)) (k i64)) -> i64\n" + "  (match o\n" + "    ((Some v) :when (> (fx+ k 0) 0) (fx+ k 0))\n" + "    ((Some v) (fx+ v 0))\n" + "    (None 0)))\n" + "(def dyn-call ((f (fn (i64) i64)) (x i64)) -> i64 (!io !dyn)\n" + "  (funcall f (fx+ x 0)))\n" + "(def recv-opt ((k i64)) -> i64 !actors\n" + "  (recv-match\n" + "    ((Some v) :when (> (fx+ k 0) 0) (fx+ k 0))\n" + "    ((:after (fx+ 10 5)) (fx+ k 0))))\n" + "(module Geo\n" + "  (export norm2 Box make-box)\n" + "  (import Extra :only (helper) :as ex)\n" + "  (struct (Box a) (val a))\n" + "  (def norm2 ((x i64)) -> i64\n" + "    (fx+ x 0)))\n");
  const expForms = [
    [sym("data"), [sym("option"), sym("a")], [sym("none")], [sym("some"), [sym("val"), sym("a")]]],
    [sym("struct"), [sym("box"), sym("a")], [sym("val"), sym("a")]],
    [
      sym("def"),
      sym("ref-caps"),
      [[sym("x"), sym("i64"), [sym(">"), sym("x"), 0n]], [sym("v"), sym("!f32-vec")]],
      sym("->"),
      [sym("i64"), [sym(">="), sym("result"), 0n]],
      [sym("!io"), sym("!fs-ro")],
      [
        sym("with-arena"),
        [sym("let"), [[[sym("tmp"), sym("!i32-vec")], [sym("i32-vec-make"), 2n, 0n]]], sym("x")]
      ]
    ],
    [
      sym("def"),
      sym("match-when-opt"),
      [[sym("o"), [sym("option"), sym("i64")]], [sym("k"), sym("i64")]],
      sym("->"),
      sym("i64"),
      [
        sym("match"),
        sym("o"),
        [[sym("some"), sym("v")], sym(":when"), [sym(">"), sym("k"), 0n], sym("k")],
        [[sym("some"), sym("v")], [sym("fx+"), sym("v"), 0n]],
        [sym("none"), 0n]
      ]
    ],
    [
      sym("def"),
      sym("dyn-call"),
      [[sym("f"), [sym("fn"), [sym("i64")], sym("i64")]], [sym("x"), sym("i64")]],
      sym("->"),
      sym("i64"),
      [sym("!io"), sym("!dyn")],
      [sym("funcall"), sym("f"), sym("x")]
    ],
    [
      sym("def"),
      sym("recv-opt"),
      [[sym("k"), sym("i64")]],
      sym("->"),
      sym("i64"),
      sym("!actors"),
      [
        sym("recv-match"),
        [[sym("some"), sym("v")], sym(":when"), [sym(">"), sym("k"), 0n], sym("k")],
        [[sym(":after"), 15n], sym("k")]
      ]
    ],
    [
      sym("module"),
      sym("geo"),
      [sym("export"), sym("norm2"), sym("box"), sym("make-box")],
      [sym("import"), sym("extra"), sym(":only"), [sym("helper")], sym(":as"), sym("ex")],
      [sym("struct"), [sym("box"), sym("a")], [sym("val"), sym("a")]],
      [sym("def"), sym("norm2"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), sym("x")]
    ]
  ];
  const t5 = xaoStCheckProg("sp234-syntax-preserve-and-opt", progSrc, expForms, laws);
  const modShSrc = "(module M (export f car) (def car (p) p) (def f (a) (car (cons a 1))))";
  const modShExp = [
    [
      sym("module"),
      sym("m"),
      [sym("export"), sym("f"), sym("car")],
      [sym("def"), sym("car"), [sym("p")], sym("p")],
      [sym("def"), sym("f"), [sym("a")], [sym("car"), [sym("cons"), sym("a"), 1n]]]
    ]
  ];
  const t6 = xaoStCheckProg("sp234-module-local-shadow", modShSrc, modShExp, laws);
  const impShSrc = "(module M (export car) (def car (p) p))\n(import M)\n(def f (a) (car (cons a 1)))";
  const impShExp = [
    [
      sym("module"),
      sym("m"),
      [sym("export"), sym("car")],
      [sym("def"), sym("car"), [sym("p")], sym("p")]
    ],
    [sym("import"), sym("m")],
    [sym("def"), sym("f"), [sym("a")], [sym("car"), [sym("cons"), sym("a"), 1n]]]
  ];
  const t6b = xaoStCheckProg("sp234-import-shadow", impShSrc, impShExp, laws);
  const shGen = xaoCollectTopShadow(
    [
      [sym("struct"), [sym("box"), sym("a")], [sym("val"), sym("a")]],
      [sym("data"), [sym("opt"), sym("a")], [sym("n")], [sym("s"), [sym("v"), sym("a")]]],
      [sym("module"), sym("q"), [sym("def"), sym("h"), [sym("x")], sym("x")]]
    ],
    new Map()
  );
  const shOk = (
    al_bool(shGen.has(sym("box"))) &&
    (
      al_bool(shGen.has(sym("make-box"))) &&
      (
        al_bool(shGen.has(sym("box-val"))) &&
        (
          al_bool(shGen.has(sym("opt"))) &&
          (
            al_bool(shGen.has(sym("opt-p"))) &&
            (al_bool(shGen.has(sym("s-v"))) && al_bool(shGen.has(sym("q/h"))))
          )
        )
      )
    )
  );
  const t7 = xaoStReport("sp234-generic-and-mod-shadow", shOk, "generic Box/Opt and module shadows collected");
  const elseSrc = ("(data Wrapper (WrapElse (item any)))\n" + "(def f ((else i64)) (match (WrapElse \"s\") ((WrapElse else) (fx* else 0)) (else (fx+ else 0))))\n");
  const elseExp = [
    [sym("data"), sym("wrapper"), [sym("wrapelse"), [sym("item"), sym("any")]]],
    [
      sym("def"),
      sym("f"),
      [[sym("else"), sym("i64")]],
      [
        sym("match"),
        [sym("wrapelse"), "s"],
        [[sym("wrapelse"), sym("else")], [sym("fx*"), sym("else"), 0n]],
        [sym("else"), sym("else")]
      ]
    ]
  ];
  const t8 = xaoStCheckProg("sp234-nested-else-pattern-shadow", elseSrc, elseExp, laws);
  return (
    al_truthy(t1)
      ? (
        al_truthy(t2)
          ? (
            al_truthy(t3)
              ? (
                al_truthy(t4)
                  ? (
                    al_truthy(t5)
                      ? (al_truthy(t6) ? (al_truthy(t6b) ? (al_truthy(t7) ? t8 : null) : null) : null)
                      : null
                  )
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
}

/** Verify 4-core pmap-vec optimization produces bit-identical ASTs, stats, and Lean 4 certs to sequential execution. */
/** @caps !io */
export function xaoStTestParallelParity(laws: unknown): unknown {
  const topSrc = ("(struct (Pair2 a) (fst a) (snd a))\n" + "(def p0 ((x i64)) -> i64 (fx+ x 0))\n" + "(def- p1 ((x i64)) -> i64 (fx* x 1))\n" + "(def p2 ((a i64) (b i64) (c i64)) -> i64 (+ (* a b) (* a c)))\n" + "(def p3 ((x i64)) -> i64 (fx* x 8))\n" + "(def p4 ((x i64)) -> i64 (fx- x x))\n" + "(def p5 ((x i64)) -> i64 (cond ((> x 0) (fx+ x 0)) (t x)))\n" + "(def p6 ((x i64)) -> i64 (if t (fx+ x 0) 9))\n" + "(def p7 ((x i64)) -> i64 (fx- (fx+ x 3) 3))\n" + "(module SubMod\n" + "  (export m0 m1)\n" + "  (def m0 ((x i64)) -> i64 (fx+ x 0))\n" + "  (def m1 ((x i64)) -> i64 (fx* x 4))\n" + "  (def m2 ((x i64)) -> i64 (fx- x x))\n" + "  (def m3 ((x i64)) -> i64 (fx* x 0))\n" + "  (def m4 ((x i64)) -> i64 (fx+ 1 2))\n" + "  (def m5 ((x i64)) -> i64 (fx+ (fx* 2 3) 4))\n" + "  (def m6 ((x i64)) -> i64 (if nil 1 (fx+ x 0)))\n" + "  (def m7 ((x i64)) -> i64 (fx* 2 x)))\n" + "(def p8 (x) !io (progn (* (print x) 0) (+ x 0)))\n");
  const modSrc = ("(module BigMod\n" + "  (export b0 b1)\n" + "  (def b0 ((x i64)) -> i64 (fx+ x 0))\n" + "  (def b1 ((x i64)) -> i64 (fx* x 1))\n" + "  (def b2 ((x i64)) -> i64 (fx* x 8))\n" + "  (def b3 ((x i64)) -> i64 (fx- x x))\n" + "  (def b4 ((x i64)) -> i64 (if t (fx+ x 0) 0))\n" + "  (def b5 ((a i64) (b i64)) -> i64 (fx- (fx+ a b) b))\n" + "  (def b6 ((x i64)) -> i64 (fx+ 4 (fx* 2 5)))\n" + "  (def b7 ((x i64)) -> i64 (fx* x 0)))\n");
  const pres1 = xaoParseLisp(topSrc);
  const pres2 = xaoParseLisp(modSrc);
  if (((head(pres1) === null) || (head(pres2) === null))) {
    return xaoStReport("parallel-pmap-vec-parity", null, "parse failed");
  } else {
    const f1 = tail(pres1);
    const f2 = tail(pres2);
    const imp1 = xaoFindImpureDefuns(f1);
    const sh1 = xaoCollectTopShadow(f1, new Map());
    const imp2 = xaoFindImpureDefuns(f2);
    const sh2 = xaoCollectTopShadow(f2, new Map());
    const bmap = xaoBuiltinLawNamesMap();
    const [parOf1, parSv1, parCr1] = xaoOptimizeProgramCert(f1, laws, 4n, 250n);
    const [seqOf1, seqCnt1, seqCr1] = xaoOptProgramSeqLoop(f1, laws, 4n, 250n, imp1, sh1, true, bmap, null, null, null, 0n, 0n, 0n);
    const [parOf2, parSv2, parCr2] = xaoOptimizeProgramCert(f2, laws, 4n, 250n);
    const [seqOf2, seqCnt2, seqCr2] = xaoOptProgramSeqLoop(f2, laws, 4n, 250n, imp2, sh2, true, bmap, null, null, null, 0n, 0n, 0n);
    const [parOf3, _dc3, rc3, vc3, on3, nn3] = xaoOptimizeProgram(f1, laws, 4n, 250n);
    const leanP1 = xaoEmitLeanProofText(parCr1, laws);
    const leanS1 = xaoEmitLeanProofText(seqCr1, laws);
    const leanP2 = xaoEmitLeanProofText(parCr2, laws);
    const leanS2 = xaoEmitLeanProofText(seqCr2, laws);
    const task0 = xaoOptOneFormTask(
      [sym("def"), sym("t0"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), [sym("fx+"), sym("x"), 0n]],
      laws,
      4n,
      250n,
      null,
      new Map(),
      true,
      bmap
    );
    const pass = (
      al_equal(parOf1, seqOf1) &&
      (
        al_bool((al_at(parSv1, 0n) === al_at(seqCnt1, 0n))) &&
        (
          al_bool((al_at(parSv1, 1n) === al_at(seqCnt1, 1n))) &&
          (
            al_bool((al_at(parSv1, 2n) === al_at(seqCnt1, 2n))) &&
            (
              al_equal(leanP1, leanS1) &&
              (
                al_equal(parOf2, seqOf2) &&
                (
                  al_bool((al_at(parSv2, 0n) === al_at(seqCnt2, 0n))) &&
                  (
                    al_bool((al_at(parSv2, 1n) === al_at(seqCnt2, 1n))) &&
                    (
                      al_bool((al_at(parSv2, 2n) === al_at(seqCnt2, 2n))) &&
                      (
                        al_equal(leanP2, leanS2) &&
                        (
                          al_bool((al_at(parSv1, 0n) === 17n)) &&
                          (
                            al_bool((al_at(parSv1, 1n) === 15n)) &&
                            (
                              al_bool((rc3 === 16n)) &&
                              (
                                al_bool((vc3 === 16n)) &&
                                (
                                  al_bool((nn3 < on3)) &&
                                  (
                                    al_bool((!(al_equal(parOf3, parOf1)))) &&
                                    (al_bool((al_at(task0, 1n) === 1n)) && al_bool((al_at(task0, 2n) === 1n)))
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
    return xaoStReport("parallel-pmap-vec-parity", pass, (
      al_truthy(pass)
        ? "11 top-forms + 10-form module pmap-vec AST & Lean4 cert exact parity"
        : "FAILED parallel pmap-vec parity"
    ));
  }
}

/**
 * Encoding robustness: user data that looks like the internal float encoding must survive untouched, dotted tails and
 * vectors round-trip exactly, +-inf print back as readable literals, and unquoted dotted code is a clean error.
 */
/** @caps (!io !fs !exec) */
export function xaoStTestEncoding(laws: unknown): unknown {
  const e1 = xaoStCheckText("enc-user-f64-form-quoted", "(def m (u) (print '(%f64 \"1.5\")) (print '(a (%f64 \"x\") b)) 0)", "(def m (u) (print '(%f64 \"1.5\")) (print '(a (%f64 \"x\") b)) 0)\n", laws);
  const e2 = xaoStCheckText("enc-dotted-float-tail", "(def m (u) (print '(a . 1.5)) (print '(a b . -0.0)) (print '(1.5 . 2.5)) 0)", "(def m (u) (print '(a . 1.5)) (print '(a b . -0.0)) (print '(1.5 . 2.5)) 0)\n", laws);
  const e3 = xaoStCheckText("enc-vector-and-escapes", "(def m (u) (print '#(1.5 (%f64 \"2.5\") %f64 %f64~ |%f64 x| %f64pinf)) 0)", "(def m (u) (print '#(1.5 (%f64 \"2.5\") %f64 %f64~ |%f64 x| %f64pinf)) 0)\n", laws);
  const e4 = xaoStCheckText("enc-string-mentions-sentinel", "(def m (u) (print \"%f64pinf %f64~\") (print '%f64pinf) (print 1e999) 0)", "(def m (u) (print \"%f64pinf %f64~\") (print '%f64pinf) (print 1e999) 0)\n", laws);
  const e5 = xaoStCheckText("inf-literals-print-back", "(def m (u) (list 1e999 -1e999 '(1e999 . -1e999) '#(1e999)))", "(def m (u) (list 1e999 -1e999 '(1e999 . -1e999) '#(1e999)))\n", laws);
  const e6 = xaoStCheckText("bar-escaped-bar-sentinel-text", "(def m (u) (print (quote |a\\|%f64pinf b|)) (print (quote |x\\|%f64ninf\\|y|)) 0)", "(def m (u) (print '|a\\|%f64pinf b|) (print '|x\\|%f64ninf\\|y|) 0)\n", laws);
  const e7 = xaoStCheckText("bar-escaped-bar-tilde-text", "(def m (u) (print (quote |q\\|%f64~z\\| w|)) (print '|%f64~~ a\\|%f64~~|) 0)", "(def m (u) (print '|q\\|%f64~z\\| w|) (print '|%f64~~ a\\|%f64~~|) 0)\n", laws);
  const e8 = xaoStCheckText("bar-backslash-and-string-escapes", "(def m (u) (print '|a\\\\|) (print \"s\\\"|%f64pinf\\\\\") (print '|b\\|\"q|) 0)", "(def m (u) (print '|a\\\\|) (print \"s\\\"|%f64pinf\\\\\") (print '|b\\|\"q|) 0)\n", laws);
  const q1 = xaoParseProgram("(def f (x) (quote . b))");
  const q2 = xaoParseProgram("(def f (x) '(quote . b))");
  const q3 = xaoStReport("quote-improper-clean-error", (
    (head(q1) === null)
      ? (al_equal(tail(q1), "malformed quote: improper argument list") ? head(q2) : null)
      : null
  ), ((head(q1) === null) ? tail(q1) : "malformed quote accepted"));
  const g1 = xaoStReport("self-test-in-dir-guard", (
    al_bool((xaoSelfTestDirOkP("/tmp") === null)) &&
    (
      al_bool((xaoSelfTestDirOkP("/nonexistent-xyz-dir") === null)) &&
      al_bool((xaoSelfTestDirOkP("") === null))
    )
  ), "world-writable, missing and empty dirs refused");
  const r1 = xaoParseProgram("(def f (x) (a . b))");
  const r2 = xaoParseProgram("(def f (x) '(a . b) '(c . 1.5))");
  const r3 = xaoParseProgram("(def f (x) (a . 1.5))");
  const p1 = ((head(r1) === null) ? (al_truthy(head(r2)) ? al_bool((head(r3) === null)) : null) : null);
  const u1 = xaoStReport("dotted-code-clean-error", p1, ((head(r1) === null) ? tail(r1) : "dotted code accepted"));
  return (
    al_truthy(e1)
      ? (
        al_truthy(e2)
          ? (
            al_truthy(e3)
              ? (
                al_truthy(e4)
                  ? (
                    al_truthy(e5)
                      ? (
                        al_truthy(e6)
                          ? (
                            al_truthy(e7)
                              ? (al_truthy(e8) ? (al_truthy(q3) ? (al_truthy(g1) ? u1 : null) : null) : null)
                              : null
                          )
                          : null
                      )
                      : null
                  )
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
}

/**
 * Reader parity: the optimizer reads source with the compiler's own reader, keeps |...| symbols and float literals through
 * print-back, and agrees with builtin parse-lisp on tests/reader_corpus.aln (after the %f64 leaves are decoded).
 */
export function xaoRcSnippets(): unknown {
  return [
    "(def f (x) (+ x 1) '|;| (+ x 1000))",
    "(def zz () '|nil)|) (def y () 1)",
    "(a |b c| d) |;| |\"| |)| |(| 1.5 -0.0 1e5 a.b 1. .5",
    "(a . b) (a |.| b) '|x| #(|y| 1.5) ''q",
    "\"str \\\" ; | (\" (x) ; comment | \" ( \n (y)",
    "(a",
    "\"abc",
    "(a |b)",
    ")",
    "#(a . b)",
    "'",
    "(a '(",
    "|"
  ];
}

/** Compare two parsed ASTs both structurally and via formatted source text for reader-parity testing. */
export function xaoRcSame(a: unknown, b: unknown): unknown {
  return (al_equal(a, b) && al_equal(formatProgram(a), formatProgram(b)));
}

/** Cross-check xao-parse-lisp against builtin parse-lisp for accept/reject agreement and decoded AST identity. */
/** @caps !try */
export function xaoRcCheck(txt: unknown): unknown {
  const b = xaTry(
    (() => {
      return parseLisp(txt);
    })
  );
  const m = xaoParseLisp(txt);
  if (al_eq(al_at(b, 0n), sym("ok"))) {
    if ((head(m) === null)) {
      return "tool rejects input the compiler accepts";
    } else if (al_truthy(xaoRcSame(al_at(b, 1n), xaoFlDec(tail(m))))) {
      return null;
    } else if ((!(al_truthy(xaoRcSame(al_at(b, 1n), xaoFlDec(tail(m))))))) {
      return "AST differs from the compiler's reader";
    } else {
      return null;
    }
  } else if (al_truthy(head(m))) {
    return "tool accepts input the compiler rejects";
  } else {
    return null;
  }
}

/** Run reader-parity checks across every snippet in the built-in edge-case corpus. */
/** @caps !try */
export function xaoRcCheckAll(items: unknown, i: unknown): unknown {
  if ((items === null)) {
    return null;
  } else {
    const e = xaoRcCheck(head(items));
    if ((e === null)) {
      return xaoRcCheckAll(tail(items), al_wrap((i + 1n)));
    } else {
      return ("snippet " + al_str(i) + ": " + e);
    }
  }
}

/** Locate tests/reader_corpus.aln relative to the repo root when running reader-parity self-tests. */
/** @caps !fs-ro */
export function xaoRcCorpusPath(): unknown {
  if ((!(sysStat("tests/reader_corpus.aln") === null))) {
    return "tests/reader_corpus.aln";
  } else if ((!(sysStat("../tests/reader_corpus.aln") === null))) {
    return "../tests/reader_corpus.aln";
  } else {
    return null;
  }
}

/** Self-test verifying full reader parity with builtin parse-lisp and |...| / f64 print-back preservation. */
/** @caps (!io !fs-ro !try) */
export function xaoStTestReaderParity(laws: unknown): unknown {
  const e1 = xaoRcCheckAll(xaoRcSnippets(), 0n);
  const cp = xaoRcCorpusPath();
  const e2 = ((cp === null) ? null : xaoRcCheck(readFile(cp)));
  const r1 = xaoStCheckText("bar-symbols-kept-in-print-back", "(def f (u) (list '|;| |a b| '|nil| '|12| '|1.5| '|\"| '|)| (+ u 1000)))", "(def f (u) (list '|;| |a b| '|nil| '|12| '|1.5| '|\"| '|)| (+ u 1000)))\n", laws);
  const r2 = xaoStCheckText("bar-symbols-and-floats-with-opt", "(def f (u c) (+ u 0) '|;| (if c 1.5 1.5) |a b| -0.0 '(a . b))", "(def f (u c) (+ u 0) '|;| 1.5 |a b| -0.0 '(a . b))\n", laws);
  const ok = (al_bool((e1 === null)) && al_bool((e2 === null)));
  if ((cp === null)) {
    print("[SKIP] reader-corpus: tests/reader_corpus.aln not found (run from the repo root)");
  } else {
    print((((e2 === null) ? "[PASS] " : "[FAIL] ") + "reader-corpus " + cp + ((e2 === null) ? "" : (": " + e2))));
  }
  print((((e1 === null) ? "[PASS] " : "[FAIL] ") + "reader-snippets" + ((e1 === null) ? "" : (": " + e1))));
  return (al_truthy(ok) ? (al_truthy(r1) ? r2 : null) : null);
}

/** Self-test R5/R4 soundness regressions: multi-value truncation, inline module macros, external import shadows, and ->> parity. */
/** @caps (!io !fs !try) */
export function xaoStTestR5R4Soundness(laws: unknown, tmpDir: unknown): unknown {
  const mvSrc = ("(def ret2 () (values 10 20))\n" + "(def mv-append () (bind (a b) (append nil (ret2)) (list a b)))\n" + "(def mv-car-cons () (bind (a b) (car (cons (ret2) 1)) (list a b)))\n" + "(def mv-cdr-cons () (bind (a b) (cdr (cons 1 (ret2))) (list a b)))\n" + "(def f-tail () (append nil (ret2)))\n" + "(def mv-vals () (append nil (values 1 2)))\n" + "(def sv-ok (xs) (car (cons (append nil xs) 1)))\n");
  const mvExp = [
    [sym("def"), sym("ret2"), null, [sym("values"), 10n, 20n]],
    [
      sym("def"),
      sym("mv-append"),
      null,
      [
        sym("bind"),
        [sym("a"), sym("b")],
        [sym("append"), null, [sym("ret2")]],
        [sym("list"), sym("a"), sym("b")]
      ]
    ],
    [
      sym("def"),
      sym("mv-car-cons"),
      null,
      [
        sym("bind"),
        [sym("a"), sym("b")],
        [sym("car"), [sym("cons"), [sym("ret2")], 1n]],
        [sym("list"), sym("a"), sym("b")]
      ]
    ],
    [
      sym("def"),
      sym("mv-cdr-cons"),
      null,
      [
        sym("bind"),
        [sym("a"), sym("b")],
        [sym("cdr"), [sym("cons"), 1n, [sym("ret2")]]],
        [sym("list"), sym("a"), sym("b")]
      ]
    ],
    [sym("def"), sym("f-tail"), null, [sym("append"), null, [sym("ret2")]]],
    [sym("def"), sym("mv-vals"), null, [sym("append"), null, [sym("values"), 1n, 2n]]],
    [
      sym("def"),
      sym("sv-ok"),
      [sym("xs")],
      [sym("car"), [sym("cons"), [sym("append"), null, sym("xs")], 1n]]
    ]
  ];
  const r55 = xaoStCheckProg("r5-5-mv-truncation-safe", mvSrc, mvExp, laws);
  const macSrc = ("(module mymac\n" + "  (export quote-it)\n" + "  (defmacro quote-it (e) (list 'quote e)))\n" + "(import mymac :as m)\n" + "(def f () (m/quote-it (fx+ 1 2)))\n" + "(def g () (mymac/quote-it (fx+ 1 2)))\n" + "(def h ((x i64)) -> i64 (fx+ x 0))\n");
  const pmac = xaoParseProgram(macSrc);
  const r56Ok = (
    al_truthy(head(pmac))
      ? (() => {
        const [of_, _sv, _cr] = xaoOptimizeProgramGuarded(tail(pmac), laws, 4n, 250n, null, tmpDir);
        return al_equal(of_, [
          [
            sym("module"),
            sym("mymac"),
            [sym("export"), sym("quote-it")],
            [
              sym("defmacro"),
              sym("quote-it"),
              [sym("e")],
              [sym("list"), [sym("quote"), sym("quote")], sym("e")]
            ]
          ],
          [sym("import"), sym("mymac"), sym(":as"), sym("m")],
          [sym("def"), sym("f"), null, [sym("m/quote-it"), [sym("fx+"), 1n, 2n]]],
          [sym("def"), sym("g"), null, [sym("mymac/quote-it"), [sym("fx+"), 1n, 2n]]],
          [sym("def"), sym("h"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), sym("x")]
        ]);
      })()
      : null
  );
  const r56 = xaoStReport("r5-6-inline-mod-macro-guard", r56Ok, (
    al_truthy(r56Ok)
      ? "inline module defmacro via m/quote-it and mymac/quote-it protected"
      : "inline module macro call was rewritten"
  ));
  const _w1 = writeFile(
    xaoPathJoin(tmpDir, "r5extmod.aln"),
    "(module r5extmod\n  (export char-code)\n  (def char-code (s) \"not-an-int\"))\n"
  );
  const _w2 = writeFile(
    xaoPathJoin(tmpDir, "r5midmod.aln"),
    "(module r5midmod\n  (import r5extmod)\n  (def helper () 1))\n"
  );
  const _w3 = writeFile(xaoPathJoin(tmpDir, "r5cyca.aln"), "(import r5cycb)\n(def a-fn () 1)\n");
  const _w4 = writeFile(xaoPathJoin(tmpDir, "r5cycb.aln"), "(import r5cyca)\n(def char-code (s) \"cyc\")\n");
  const extSrc = "(import r5extmod)\n(def f () (let ((x (char-code \"a\"))) (fx* x 0)))\n";
  const midSrc = "(import r5midmod)\n(def g () (let ((x (char-code \"a\"))) (fx* x 0)))\n";
  const cycSrc = "(import r5cyca)\n(def h () (let ((x (char-code \"a\"))) (fx* x 0)))\n";
  const pext = xaoParseProgram(extSrc);
  const pmid = xaoParseProgram(midSrc);
  const pcyc = xaoParseProgram(cycSrc);
  const r57Ok = (
    al_truthy(head(pext))
      ? (
        al_truthy(head(pmid))
          ? (
            al_truthy(head(pcyc))
              ? (() => {
                const [of1, _sv1, _cr1] = xaoOptimizeProgramGuarded(tail(pext), laws, 4n, 250n, null, tmpDir);
                const [of2, _sv2, _cr2] = xaoOptimizeProgramGuarded(tail(pmid), laws, 4n, 250n, null, tmpDir);
                const [of3, _sv3, _cr3] = xaoOptimizeProgramGuarded(tail(pcyc), laws, 4n, 250n, null, tmpDir);
                return (
                  al_equal(of1, [
                    [sym("import"), sym("r5extmod")],
                    [
                      sym("def"),
                      sym("f"),
                      null,
                      [sym("let"), [[sym("x"), [sym("char-code"), "a"]]], [sym("fx*"), sym("x"), 0n]]
                    ]
                  ]) &&
                  (
                    al_equal(of2, [
                      [sym("import"), sym("r5midmod")],
                      [
                        sym("def"),
                        sym("g"),
                        null,
                        [sym("let"), [[sym("x"), [sym("char-code"), "a"]]], [sym("fx*"), sym("x"), 0n]]
                      ]
                    ]) &&
                    al_equal(of3, [
                      [sym("import"), sym("r5cyca")],
                      [
                        sym("def"),
                        sym("h"),
                        null,
                        [sym("let"), [[sym("x"), [sym("char-code"), "a"]]], [sym("fx*"), sym("x"), 0n]]
                      ]
                    ])
                  )
                );
              })()
              : null
          )
          : null
      )
      : null
  );
  const r57 = xaoStReport("r5-7-external-import-shadow", r57Ok, (
    al_truthy(r57Ok)
      ? "direct, transitive, and cyclic bare external import exports shadow builtin tables"
      : "external import export failed to shadow char-code"
  ));
  const c1 = ("(def main () !io (print (str '|a" + bytesByte(1n) + "%f64pinf|)) (print (str '|a" + bytesByte(12n) + "%f64~x|)) (print (str '|" + bytesByte(31n) + "%f64ninf|)))");
  const pc1 = xaoParseProgram(c1);
  const r45Ok = (
    al_truthy(head(pc1))
      ? (() => {
        const [of_, _sv, _cr] = xaoOptimizeProgramGuarded(tail(pc1), laws, 4n, 250n, null, tmpDir);
        const out = xaoFormatOut(of_);
        const re = xaoParseProgram(out);
        return (
          al_truthy(head(re))
            ? (al_equal(tail(re), tail(pc1)) && al_bool((!(al_truthy(xaoStrContainsP(out, "1e999"))))))
            : null
        );
      })()
      : null
  );
  const r45 = xaoStReport("r4-5-ctrl-byte-f64-symbol", r45Ok, (
    al_truthy(r45Ok)
      ? "control bytes before %f64pinf/%f64~x/%f64ninf preserved byte-exact"
      : "control byte symbol was corrupted"
  ));
  const tBad = (
    al_bool((head(xaoParseProgram("(def f () (->>))")) === null)) &&
    (
      al_bool((head(xaoParseProgram("(def f (x) (->> x (and t)))")) === null)) &&
      (
        al_bool((head(xaoParseProgram("(def f (x) (->> x nil))")) === null)) &&
        (
          al_bool((head(xaoParseProgram("(def f (x) (->> x 1.5))")) === null)) &&
          (
            al_bool((head(xaoParseProgram("(def f (x) (->> x 42))")) === null)) &&
            (
              al_bool((head(xaoParseProgram("(def f (x) (->> x (nil 1)))")) === null)) &&
              (
                al_bool((head(xaoParseProgram("(def f () (|-\\>\\>|))")) === null)) &&
                (
                  al_bool((head(xaoParseProgram("(def f (x) (|-\\>\\>| x if))")) === null)) &&
                  (
                    al_bool((head(xaoParseProgram("(def f () `#(,(->>)))")) === null)) &&
                    (
                      al_bool((head(xaoParseProgram("(def f (x) `#(,@(->> x (let ((a 1)) a))))")) === null)) &&
                      (
                        al_bool((head(xaoParseProgram("(def f () ``(a ,,(->>)))")) === null)) &&
                        al_bool((head(xaoParseProgram("(def f () !actors (recv-match ((:after (->>)) 0)))")) === null))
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
  const tGood = (
    al_truthy(head(xaoParseProgram("(def f (x) (->> x (+ 1) (* 2)))")))
      ? (
        al_truthy(head(xaoParseProgram("(def f (x) (->> x))")))
          ? (
            al_truthy(head(xaoParseProgram("(def f (t) (->> 1 t))")))
              ? (
                al_truthy(head(xaoParseProgram("(def g (t) (->> 1 (t 2)))")))
                  ? (
                    al_truthy(head(xaoParseProgram("(def f () '(->>))")))
                      ? (
                        al_truthy(head(xaoParseProgram("(def f () '(->> x t))")))
                          ? (
                            al_truthy(head(xaoParseProgram("(def f () #((->>)))")))
                              ? (
                                al_truthy(head(xaoParseProgram("(def f () ``(a ,(->>)))")))
                                  ? (
                                    al_truthy(head(xaoParseProgram("(def f () `#((->>)))")))
                                      ? head(xaoParseProgram("(def f () ``#(,(->>)))"))
                                      : null
                                  )
                                  : null
                              )
                              : null
                          )
                          : null
                      )
                      : null
                  )
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
  const r413 = xaoStReport("r4-13-thread-shape-parity", (al_truthy(tBad) ? tGood : null), (
    (al_truthy(tBad) && al_truthy(tGood))
      ? "malformed ->> rejected (12/12), valid/bound-t/quoted/nested-qq ->> accepted (10/10)"
      : ("t-bad=" + (al_truthy(tBad) ? "ok" : "FAIL") + " t-good=" + (al_truthy(tGood) ? "ok" : "FAIL"))
  ));
  return (
    al_truthy(r55)
      ? (al_truthy(r56) ? (al_truthy(r57) ? (al_truthy(r45) ? r413 : null) : null) : null)
      : null
  );
}

/** Self-test Wave 2C: (type ...) decls, (def (f a b) ...) headers, parameterized/unique containers, and 6 pure stdlib helpers. */
/** @caps (!io !fs !try) */
export function xaoStTestW2c(laws: unknown, tmpDir: unknown): unknown {
  const r1 = xaoStW2cTypeDecls(laws, tmpDir);
  const r2 = xaoStW2cGenHeaders(laws, tmpDir);
  const r3 = xaoStW2cContainers(laws, tmpDir);
  const r4 = xaoStW2cStdlibHelpers(laws, tmpDir);
  return (al_truthy(r1) ? (al_truthy(r2) ? (al_truthy(r3) ? r4 : null) : null) : null);
}

/** w2c part 1: top-level and module (type ...) declarations pass through without strict-mode fallback. */
/** @caps (!io !fs !try) */
export function xaoStW2cTypeDecls(laws: unknown, tmpDir: unknown): unknown {
  const typeSrc = ("(type IntVec (vec i64))\n" + "(type (PairOf a b) (pair a b))\n" + "(def use-type ((x i64)) -> i64 (fx+ x 0))\n" + "(module TM\n" + "  (type LocalPV (pvec i64))\n" + "  (type (Res ok err) (pair ok err))\n" + "  (def inner ((n i64)) -> i64 (fx* n 1)))\n");
  const typeExp = [
    [sym("type"), sym("intvec"), [sym("vec"), sym("i64")]],
    [sym("type"), [sym("pairof"), sym("a"), sym("b")], [sym("pair"), sym("a"), sym("b")]],
    [sym("def"), sym("use-type"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), sym("x")],
    [
      sym("module"),
      sym("tm"),
      [sym("type"), sym("localpv"), [sym("pvec"), sym("i64")]],
      [sym("type"), [sym("res"), sym("ok"), sym("err")], [sym("pair"), sym("ok"), sym("err")]],
      [sym("def"), sym("inner"), [[sym("n"), sym("i64")]], sym("->"), sym("i64"), sym("n")]
    ]
  ];
  const pt = xaoParseProgram(typeSrc);
  const tTypeOk = (
    al_truthy(head(pt))
      ? (
        al_truthy((() => {
          const [of_, _sv, _cr] = xaoOptimizeProgramGuarded(tail(pt), laws, 4n, 250n, null, tmpDir);
          return al_equal(of_, typeExp);
        })())
          ? al_bool((!(head(xaoParseProgram("(type (Alias a) (fn (a) a))\n(def f (x) (->> x (+ 1)))\n")) === null)))
          : null
      )
      : null
  );
  const r1 = xaoStReport("w2c-type-decls-passthrough", tTypeOk, (
    al_truthy(tTypeOk)
      ? "top-level and module (type ...) passed through without strict-mode fallback"
      : "type decl passthrough or strict-mode check failed"
  ));
  return r1;
}

/** w2c part 2: generic fn headers are preserved, optimized, shadowed and impurity/macro/cert/refinement checked. */
/** @caps (!io !fs !try) */
export function xaoStW2cGenHeaders(laws: unknown, tmpDir: unknown): unknown {
  const genSrc = ("(def (swap a b) ((x a) (y b)) -> (pair b a) (cons y (if t x y)))\n" + "(def- (id a) ((x a)) -> (a (not (null result))) (if t x x))\n" + "(def (keep-big a) ((n i64) (x a)) -> a (fx+ n 0))\n" + "(def (opt-i64 a) ((n i64) (x a)) -> i64 (fx+ n 0))\n" + "(defun-local (loc-id a) ((n i64) (x a)) -> i64 (fx* n 1))\n" + "(module GM\n" + "  (def (m-opt a) ((n i64) (x a)) -> i64 (fx+ n 0)))\n");
  const genExp = [
    [
      sym("def"),
      [sym("swap"), sym("a"), sym("b")],
      [[sym("x"), sym("a")], [sym("y"), sym("b")]],
      sym("->"),
      [sym("pair"), sym("b"), sym("a")],
      [sym("cons"), sym("y"), [sym("if"), true, sym("x"), sym("y")]]
    ],
    [
      sym("def-"),
      [sym("id"), sym("a")],
      [[sym("x"), sym("a")]],
      sym("->"),
      [sym("a"), [sym("not"), [sym("null"), sym("result")]]],
      sym("x")
    ],
    [
      sym("def"),
      [sym("keep-big"), sym("a")],
      [[sym("n"), sym("i64")], [sym("x"), sym("a")]],
      sym("->"),
      sym("a"),
      [sym("fx+"), sym("n"), 0n]
    ],
    [
      sym("def"),
      [sym("opt-i64"), sym("a")],
      [[sym("n"), sym("i64")], [sym("x"), sym("a")]],
      sym("->"),
      sym("i64"),
      sym("n")
    ],
    [
      sym("defun-local"),
      [sym("loc-id"), sym("a")],
      [[sym("n"), sym("i64")], [sym("x"), sym("a")]],
      sym("->"),
      sym("i64"),
      sym("n")
    ],
    [
      sym("module"),
      sym("gm"),
      [
        sym("def"),
        [sym("m-opt"), sym("a")],
        [[sym("n"), sym("i64")], [sym("x"), sym("a")]],
        sym("->"),
        sym("i64"),
        sym("n")
      ]
    ]
  ];
  const pg = xaoParseProgram(genSrc);
  const genOptOk = (
    al_truthy(head(pg))
      ? (() => {
        const [of_, _sv, _cr] = xaoOptimizeProgramGuarded(tail(pg), laws, 4n, 250n, null, tmpDir);
        return al_equal(of_, genExp);
      })()
      : null
  );
  const genShSrc = "(def (car a) ((x a)) -> a x)\n(def f (x) (car (cons x 1)))\n";
  const genShOk = xaoStCheckProg("w2c-gen-fn-shadow", genShSrc, [
    [sym("def"), [sym("car"), sym("a")], [[sym("x"), sym("a")]], sym("->"), sym("a"), sym("x")],
    [sym("def"), sym("f"), [sym("x")], [sym("car"), [sym("cons"), sym("x"), 1n]]]
  ], laws);
  const genImpForms = tail(xaoParseProgram("(def (imp a) ((x a)) -> a !io (print x) x)\n(def (ok a) ((x a)) -> a x)\n"));
  const genImpMap = xaoFindImpureDefuns(genImpForms);
  const genImpOk = (al_bool(genImpMap.has(sym("imp"))) && al_bool((!genImpMap.has(sym("ok")))));
  const genMacSrc = "(defmacro mym (x) x)\n(def (use-m a) ((n i64) (x a)) -> i64 (mym (fx+ n 0)))\n";
  const genMacP = xaoParseProgram(genMacSrc);
  const genMacOk = (
    al_truthy(head(genMacP))
      ? (() => {
        const [of_, _sv, _cr] = xaoOptimizeProgramGuarded(tail(genMacP), laws, 4n, 250n, null, tmpDir);
        return al_equal(of_, [
          [sym("defmacro"), sym("mym"), [sym("x")], sym("x")],
          [
            sym("def"),
            [sym("use-m"), sym("a")],
            [[sym("n"), sym("i64")], [sym("x"), sym("a")]],
            sym("->"),
            sym("i64"),
            [sym("mym"), [sym("fx+"), sym("n"), 0n]]
          ]
        ]);
      })()
      : null
  );
  const genCertP = xaoParseProgram("(def (id-lean a) ((x i64) (y a)) -> i64 (fx+ x 0))");
  const genCertOk = (
    al_truthy(head(genCertP))
      ? (() => {
        const [of_, _sv, cr] = xaoOptimizeProgramCertEx(tail(genCertP), laws, 4n, 250n, true);
        return (
          al_equal(of_, [
            [
              sym("def"),
              [sym("id-lean"), sym("a")],
              [[sym("x"), sym("i64")], [sym("y"), sym("a")]],
              sym("->"),
              sym("i64"),
              sym("x")
            ]
          ])
            ? xaoStrContainsP(xaoEmitLeanProofText(cr, laws), "theorem opt_id_lean_sound")
            : null
        );
      })()
      : null
  );
  const genBadP = xaoParseProgram("(def (bad) (x) (+ x 0))\n(def (bad2 1) (x) (+ x 0))\n");
  const genBadOk = (
    al_truthy(head(genBadP))
      ? (() => {
        const [of_, _sv, _cr] = xaoOptimizeProgramGuarded(tail(genBadP), laws, 4n, 250n, null, tmpDir);
        return al_equal(of_, [
          [sym("def"), [sym("bad")], [sym("x")], [sym("+"), sym("x"), 0n]],
          [sym("def"), [sym("bad2"), 1n], [sym("x")], [sym("+"), sym("x"), 0n]]
        ]);
      })()
      : null
  );
  const genThrOk = (
    al_bool((head(xaoParseProgram("(def (f a) ((x a)) -> (a (->>)) x)")) === null)) &&
    al_bool((!(head(xaoParseProgram("(def (f a) ((x a)) -> (a (->> result)) x)")) === null)))
  );
  const r2 = xaoStReport("w2c-gen-fn-headers", (
    al_truthy(genOptOk)
      ? (
        al_truthy(genShOk)
          ? (
            al_truthy(genImpOk)
              ? (
                al_truthy(genMacOk)
                  ? (al_truthy(genCertOk) ? (al_truthy(genBadOk) ? genThrOk : null) : null)
                  : null
              )
              : null
          )
          : null
      )
      : null
  ), "generic fn headers preserved, optimized, shadowed, impurity/macro/cert/refinement checked");
  return r2;
}

/** w2c part 3: parameterized and unique containers, nested types and refined returns. */
/** @caps (!io !fs !try) */
export function xaoStW2cContainers(laws: unknown, tmpDir: unknown): unknown {
  const tpA = mapPut(new Map(), "a", true);
  const ctorsOk = (
    al_truthy(xaoBuiltinTypeCtorP("pvec"))
      ? (
        al_truthy(xaoBuiltinTypeCtorP("!vec"))
          ? (
            al_truthy(xaoBuiltinTypeCtorP("!map"))
              ? (
                al_truthy(xaoBuiltinTypeCtorP("fn"))
                  ? (
                    al_truthy(xaoKnownFieldTypeP(sym("pvec")))
                      ? (
                        al_truthy(xaoKnownFieldTypeP(sym("fn")))
                          ? (
                            al_truthy(xaoKnownFieldTypeP([sym("!vec"), sym("i64")]))
                              ? (
                                al_truthy(xaoKnownFieldTypeP([sym("pvec"), [sym("vec"), sym("i64")]]))
                                  ? (
                                    al_truthy(xaoKnownFieldTypeP([sym("!map"), sym("str"), [sym("pvec"), sym("i64")]]))
                                      ? (
                                        al_truthy(xaoKnownFieldTypeP([sym("fn"), [sym("i64")], sym("i64")]))
                                          ? (
                                            al_truthy(xaoTypeExprPWith([sym("pvec"), sym("i64")], null, null))
                                              ? (
                                                al_truthy(xaoTypeExprPWith([sym("!vec"), sym("i64")], null, null))
                                                  ? (
                                                    al_truthy(xaoTypeExprPWith([sym("!map"), sym("str"), sym("i64")], null, null))
                                                      ? (
                                                        al_truthy(xaoTypeExprPWith([sym("pvec"), [sym("vec"), sym("i64")]], null, null))
                                                          ? (
                                                            al_truthy(xaoTypeExprPWith([sym("!vec"), [sym("list"), sym("i64")]], null, null))
                                                              ? (
                                                                al_truthy(xaoTypeExprPWith([sym("!map"), sym("str"), [sym("pvec"), sym("i64")]], null, null))
                                                                  ? (
                                                                    al_truthy(xaoTypeExprPWith(
                                                                      [sym("fn"), [[sym("pvec"), sym("a")], sym("i64")], [sym("pair"), sym("a"), sym("bool")]],
                                                                      tpA,
                                                                      null
                                                                    ))
                                                                      ? (
                                                                        (xaoTypeExprPWith([sym("vec"), [sym("!vec"), sym("i64")]], null, null) === null)
                                                                          ? (
                                                                            (xaoTypeExprPWith([sym("!vec"), sym("i64"), sym("str")], null, null) === null)
                                                                              ? (
                                                                                al_equal(xaoSplitRetBaseType([sym("pvec"), [sym("vec"), sym("i64")]]), [sym("pvec"), [sym("vec"), sym("i64")]])
                                                                                  ? (
                                                                                    al_equal(xaoSplitRetBaseType([sym("!vec"), [sym("list"), sym("i64")]]), [sym("!vec"), [sym("list"), sym("i64")]])
                                                                                      ? (
                                                                                        al_equal(xaoSplitRetBaseType([sym("!map"), sym("str"), [sym("pvec"), sym("i64")]]), [sym("!map"), sym("str"), [sym("pvec"), sym("i64")]])
                                                                                          ? (
                                                                                            al_equal(xaoSplitRetBaseType([[sym("!vec"), sym("i64")], [sym(">"), [sym("vec-len"), sym("result")], 0n]]), [sym("!vec"), sym("i64")])
                                                                                              ? (
                                                                                                al_equal(xaoSplitRetBaseType([[sym("pvec"), sym("i64")], [sym(">"), [sym("pvec-len"), sym("result")], 0n]]), [sym("pvec"), sym("i64")])
                                                                                                  ? (
                                                                                                    al_equal(xaoSplitRetBaseType([[sym("!map"), sym("str"), sym("i64")], [sym(">"), [sym("map-len"), sym("result")], 0n]]), [sym("!map"), sym("str"), sym("i64")])
                                                                                                      ? (
                                                                                                        al_equal(xaoSplitRetBaseType([[sym("fn"), [sym("i64")], sym("i64")], [sym("not"), [sym("null"), sym("result")]]]), [sym("fn"), [sym("i64")], sym("i64")])
                                                                                                          ? (
                                                                                                            al_equal(xaoSplitRetBaseType([sym("pvec"), [sym(">"), [sym("pvec-len"), sym("result")], 0n]]), sym("pvec"))
                                                                                                              ? (
                                                                                                                al_equal(xaoSplitRetBaseType([sym("!vec"), [sym(">"), [sym("vec-len"), sym("result")], 0n]]), sym("!vec"))
                                                                                                                  ? (
                                                                                                                    al_equal(xaoSplitRetBaseTypeWith([sym("a"), [sym(">"), sym("result"), 0n]], tpA), sym("a"))
                                                                                                                      ? (
                                                                                                                        al_equal(xaoSplitRetRefinementWith([sym("option"), [sym("box"), sym("i64")]], null), cons([sym("option"), [sym("box"), sym("i64")]], null))
                                                                                                                          ? (
                                                                                                                            al_equal(xaoSplitRetRefinementWith([sym("option"), [sym("pairof"), sym("i64"), sym("str")]], null), cons([sym("option"), [sym("pairof"), sym("i64"), sym("str")]], null))
                                                                                                                              ? (
                                                                                                                                al_equal(xaoSplitRetRefinementWith([sym("option"), [sym(">"), sym("result"), 0n]], null), cons(sym("option"), [sym(">"), sym("result"), 0n]))
                                                                                                                                  ? (
                                                                                                                                    al_equal(xaoSplitRetRefinementWith([sym("mybox"), [sym("!vec"), sym("i64")]], null), cons(sym("mybox"), [sym("!vec"), sym("i64")]))
                                                                                                                                      ? (
                                                                                                                                        (xaoTypeExprLoop([cons([sym("!vec"), sym("i64")], true)], null, true) === null)
                                                                                                                                          ? (
                                                                                                                                            (xaoTypeExprPWith(sym("!"), null, true) === null)
                                                                                                                                              ? (
                                                                                                                                                (xaoUserStructRetP([sym("pvec"), sym("i64")]) === null)
                                                                                                                                                  ? (
                                                                                                                                                    (xaoUserStructRetP([sym("!vec"), sym("i64")]) === null)
                                                                                                                                                      ? (
                                                                                                                                                        (xaoUserStructRetP([sym("!map"), sym("str"), sym("i64")]) === null)
                                                                                                                                                          ? (
                                                                                                                                                            (xaoUserStructRetP([sym("fn"), [sym("i64")], sym("i64")]) === null)
                                                                                                                                                              ? (
                                                                                                                                                                (xaoUserStructRetP([sym("pvec"), [sym("vec"), sym("i64")]]) === null)
                                                                                                                                                                  ? (
                                                                                                                                                                    (xaoUserStructRetP([sym("!vec"), [sym("list"), sym("i64")]]) === null)
                                                                                                                                                                      ? (
                                                                                                                                                                        (xaoUserStructRetP([[sym("!vec"), sym("i64")], [sym(">"), [sym("vec-len"), sym("result")], 0n]]) === null)
                                                                                                                                                                          ? (
                                                                                                                                                                            (xaoUserStructRetP([[sym("pvec"), sym("i64")], [sym(">"), [sym("pvec-len"), sym("result")], 0n]]) === null)
                                                                                                                                                                              ? (
                                                                                                                                                                                (xaoUserStructRetP([[sym("fn"), [sym("i64")], sym("i64")], [sym("not"), [sym("null"), sym("result")]]]) === null)
                                                                                                                                                                                  ? (
                                                                                                                                                                                    al_truthy(xaoUserStructRetPWith(sym("a"), tpA))
                                                                                                                                                                                      ? (
                                                                                                                                                                                        al_truthy(xaoUserStructRetP([sym("option"), sym("i64")]))
                                                                                                                                                                                          ? (
                                                                                                                                                                                            al_truthy(xaoUserStructRetP([sym("struct"), sym("foo")]))
                                                                                                                                                                                              ? (
                                                                                                                                                                                                al_bool((head(xaoParseProgram("(def f ((v (!vec i64))) -> ((!vec i64) (->>)) v)")) === null)) &&
                                                                                                                                                                                                al_bool((!(head(xaoParseProgram("(def f ((v (pvec (vec i64)))) -> (pvec (vec i64)) (->> v))")) === null)))
                                                                                                                                                                                              )
                                                                                                                                                                                              : null
                                                                                                                                                                                          )
                                                                                                                                                                                          : null
                                                                                                                                                                                      )
                                                                                                                                                                                      : null
                                                                                                                                                                                  )
                                                                                                                                                                                  : null
                                                                                                                                                                              )
                                                                                                                                                                              : null
                                                                                                                                                                          )
                                                                                                                                                                          : null
                                                                                                                                                                      )
                                                                                                                                                                      : null
                                                                                                                                                                  )
                                                                                                                                                                  : null
                                                                                                                                                              )
                                                                                                                                                              : null
                                                                                                                                                          )
                                                                                                                                                          : null
                                                                                                                                                      )
                                                                                                                                                      : null
                                                                                                                                                  )
                                                                                                                                                  : null
                                                                                                                                              )
                                                                                                                                              : null
                                                                                                                                          )
                                                                                                                                          : null
                                                                                                                                      )
                                                                                                                                      : null
                                                                                                                                  )
                                                                                                                                  : null
                                                                                                                              )
                                                                                                                              : null
                                                                                                                          )
                                                                                                                          : null
                                                                                                                      )
                                                                                                                      : null
                                                                                                                  )
                                                                                                                  : null
                                                                                                              )
                                                                                                              : null
                                                                                                          )
                                                                                                          : null
                                                                                                      )
                                                                                                      : null
                                                                                                  )
                                                                                                  : null
                                                                                              )
                                                                                              : null
                                                                                          )
                                                                                          : null
                                                                                      )
                                                                                      : null
                                                                                  )
                                                                                  : null
                                                                              )
                                                                              : null
                                                                          )
                                                                          : null
                                                                      )
                                                                      : null
                                                                  )
                                                                  : null
                                                              )
                                                              : null
                                                          )
                                                          : null
                                                      )
                                                      : null
                                                  )
                                                  : null
                                              )
                                              : null
                                          )
                                          : null
                                      )
                                      : null
                                  )
                                  : null
                              )
                              : null
                          )
                          : null
                      )
                      : null
                  )
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
  const contSrc = ("(def c1 ((v (!vec i64)) (n i64)) -> ((!vec i64) (> (vec-len result) 0)) (vec-set v 0 (fx+ n 0)))\n" + "(def c2 ((pv (pvec i64)) (n i64)) -> ((pvec i64) (> (pvec-len result) 0)) (pvec-push pv (fx+ n 0)))\n" + "(def c3 ((m (!map str i64)) (n i64)) -> (!map str i64) (map-put m \"k\" (fx+ n 0)))\n" + "(def c4 ((n i64)) -> ((fn (i64) i64) (not (null result))) (lambda ((y i64)) (+ y (fx+ n 0))))\n" + "(def c5 ((n i64)) -> (pvec (vec i64)) (pvec-push (pvec-empty) (vec (fx+ n 0))))\n" + "(def c6 ((n i64)) -> (!vec (list i64)) (vec (list (fx+ n 0))))\n");
  const contExp = [
    [
      sym("def"),
      sym("c1"),
      [[sym("v"), [sym("!vec"), sym("i64")]], [sym("n"), sym("i64")]],
      sym("->"),
      [[sym("!vec"), sym("i64")], [sym(">"), [sym("vec-len"), sym("result")], 0n]],
      [sym("vec-set"), sym("v"), 0n, sym("n")]
    ],
    [
      sym("def"),
      sym("c2"),
      [[sym("pv"), [sym("pvec"), sym("i64")]], [sym("n"), sym("i64")]],
      sym("->"),
      [[sym("pvec"), sym("i64")], [sym(">"), [sym("pvec-len"), sym("result")], 0n]],
      [sym("pvec-push"), sym("pv"), sym("n")]
    ],
    [
      sym("def"),
      sym("c3"),
      [[sym("m"), [sym("!map"), sym("str"), sym("i64")]], [sym("n"), sym("i64")]],
      sym("->"),
      [sym("!map"), sym("str"), sym("i64")],
      [sym("map-put"), sym("m"), "k", sym("n")]
    ],
    [
      sym("def"),
      sym("c4"),
      [[sym("n"), sym("i64")]],
      sym("->"),
      [[sym("fn"), [sym("i64")], sym("i64")], [sym("not"), [sym("null"), sym("result")]]],
      [sym("lambda"), [[sym("y"), sym("i64")]], [sym("+"), sym("y"), sym("n")]]
    ],
    [
      sym("def"),
      sym("c5"),
      [[sym("n"), sym("i64")]],
      sym("->"),
      [sym("pvec"), [sym("vec"), sym("i64")]],
      [sym("pvec-push"), [sym("pvec-empty")], [sym("vec"), sym("n")]]
    ],
    [
      sym("def"),
      sym("c6"),
      [[sym("n"), sym("i64")]],
      sym("->"),
      [sym("!vec"), [sym("list"), sym("i64")]],
      [sym("vec"), [sym("list"), sym("n")]]
    ]
  ];
  const contProgOk = xaoStCheckProg("w2c-containers-prog", contSrc, contExp, laws);
  const r3 = xaoStReport("w2c-param-unique-containers", (al_truthy(ctorsOk) ? contProgOk : null), "(!vec T), (pvec T), (!map K V), (fn ...), nested types and refinements handled");
  return r3;
}

/** w2c part 4: the six pure stdlib helpers are pure but not total, so trapping guards stay sound. */
/** @caps (!io !fs !try) */
export function xaoStW2cStdlibHelpers(laws: unknown, tmpDir: unknown): unknown {
  const helpersPureOk = (
    al_truthy(xaoPureOpP(sym("map-get-or")))
      ? (
        al_truthy(xaoPureOpP(sym("get-or")))
          ? (
            al_truthy(xaoPureOpP(sym("vec-get-or")))
              ? (
                al_truthy(xaoPureOpP(sym("pvec-get-or")))
                  ? (
                    al_truthy(xaoPureOpP(sym("list-head-or")))
                      ? (
                        al_truthy(xaoPureOpP(sym("try-parse-lisp")))
                          ? (
                            al_truthy(xaoPureExprP([sym("map-get-or"), sym("m"), sym("k"), 0n]))
                              ? (
                                al_truthy(xaoPureExprP([sym("get-or"), sym("m"), sym("k"), 0n]))
                                  ? (
                                    al_truthy(xaoPureExprP([sym("vec-get-or"), sym("v"), 0n, 0n]))
                                      ? (
                                        al_truthy(xaoPureExprP([sym("pvec-get-or"), sym("pv"), 0n, 0n]))
                                          ? (
                                            al_truthy(xaoPureExprP([sym("list-head-or"), sym("xs"), 0n]))
                                              ? (
                                                al_truthy(xaoPureExprP([sym("try-parse-lisp"), sym("s")]))
                                                  ? (
                                                    al_bool((xaoTotalExprP([sym("map-get-or"), sym("m"), sym("k"), 0n], new Map(), new Map()) === null)) &&
                                                    (
                                                      al_bool((xaoTotalExprP([sym("get-or"), sym("m"), sym("k"), 0n], new Map(), new Map()) === null)) &&
                                                      (
                                                        al_bool((xaoTotalExprP([sym("vec-get-or"), sym("v"), 0n, 0n], new Map(), new Map()) === null)) &&
                                                        (
                                                          al_bool((xaoTotalExprP([sym("pvec-get-or"), sym("pv"), 0n, 0n], new Map(), new Map()) === null)) &&
                                                          (
                                                            al_bool((xaoTotalExprP([sym("list-head-or"), sym("xs"), 0n], new Map(), new Map()) === null)) &&
                                                            al_bool((xaoTotalExprP([sym("try-parse-lisp"), sym("s")], new Map(), new Map()) === null))
                                                          )
                                                        )
                                                      )
                                                    )
                                                  )
                                                  : null
                                              )
                                              : null
                                          )
                                          : null
                                      )
                                      : null
                                  )
                                  : null
                              )
                              : null
                          )
                          : null
                      )
                      : null
                  )
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
  const helpersSoundOk = (
    al_truthy(xaoStKeptList([
      cons("w2c-map-get-or-cond-kept", [sym("if"), [sym("map-get-or"), sym("m"), sym("k"), 0n], 1n, 1n]),
      cons(
        "w2c-get-or-carcons-kept",
        [sym("car"), [sym("cons"), 1n, [sym("get-or"), sym("m"), sym("k"), 0n]]]
      ),
      cons(
        "w2c-vec-get-or-cdrcons-kept",
        [sym("cdr"), [sym("cons"), [sym("vec-get-or"), sym("v"), 0n, 0n], 1n]]
      ),
      cons("w2c-pvec-get-or-mul0-kept", [sym("*"), [sym("pvec-get-or"), sym("pv"), 0n, 0n], 0n]),
      cons("w2c-list-head-or-cond-kept", [sym("if"), [sym("list-head-or"), sym("xs"), 0n], 1n, 1n]),
      cons("w2c-try-parse-lisp-cond-kept", [sym("if"), [sym("try-parse-lisp"), sym("s")], 1n, 1n]),
      cons(
        "w2c-try-parse-lisp-carcons-kept",
        [sym("car"), [sym("cons"), 1n, [sym("try-parse-lisp"), sym("s")]]]
      )
    ], laws))
      ? (
        al_truthy(xaoStOptList([
          [
            "w2c-map-get-or-ifsame",
            [
              sym("let"),
              [[sym("c"), 1n]],
              [
                sym("if"),
                sym("c"),
                [sym("map-get-or"), sym("m"), sym("k"), 0n],
                [sym("map-get-or"), sym("m"), sym("k"), 0n]
              ]
            ],
            [sym("let"), [[sym("c"), 1n]], [sym("map-get-or"), sym("m"), sym("k"), 0n]]
          ],
          [
            "w2c-get-or-ifsame",
            [
              sym("let"),
              [[sym("c"), 1n]],
              [
                sym("if"),
                sym("c"),
                [sym("get-or"), sym("m"), sym("k"), 0n],
                [sym("get-or"), sym("m"), sym("k"), 0n]
              ]
            ],
            [sym("let"), [[sym("c"), 1n]], [sym("get-or"), sym("m"), sym("k"), 0n]]
          ],
          [
            "w2c-vec-get-or-ifsame",
            [
              sym("let"),
              [[sym("c"), 1n]],
              [
                sym("if"),
                sym("c"),
                [sym("vec-get-or"), sym("v"), sym("i"), 0n],
                [sym("vec-get-or"), sym("v"), sym("i"), 0n]
              ]
            ],
            [sym("let"), [[sym("c"), 1n]], [sym("vec-get-or"), sym("v"), sym("i"), 0n]]
          ],
          [
            "w2c-pvec-get-or-ifsame",
            [
              sym("let"),
              [[sym("c"), 1n]],
              [
                sym("if"),
                sym("c"),
                [sym("pvec-get-or"), sym("pv"), sym("i"), 0n],
                [sym("pvec-get-or"), sym("pv"), sym("i"), 0n]
              ]
            ],
            [sym("let"), [[sym("c"), 1n]], [sym("pvec-get-or"), sym("pv"), sym("i"), 0n]]
          ],
          [
            "w2c-list-head-or-ifsame",
            [
              sym("let"),
              [[sym("c"), 1n]],
              [sym("if"), sym("c"), [sym("list-head-or"), sym("xs"), 0n], [sym("list-head-or"), sym("xs"), 0n]]
            ],
            [sym("let"), [[sym("c"), 1n]], [sym("list-head-or"), sym("xs"), 0n]]
          ],
          [
            "w2c-try-parse-lisp-ifsame",
            [
              sym("let"),
              [[sym("c"), 1n]],
              [sym("if"), sym("c"), [sym("try-parse-lisp"), sym("s")], [sym("try-parse-lisp"), sym("s")]]
            ],
            [sym("let"), [[sym("c"), 1n]], [sym("try-parse-lisp"), sym("s")]]
          ]
        ], laws))
          ? (
            al_truthy(xaoStKept(
              "w2c-map-get-or-impure-arg",
              [
                sym("if"),
                sym("c"),
                [sym("map-get-or"), [sym("print"), 1n], sym("k"), 0n],
                [sym("map-get-or"), [sym("print"), 1n], sym("k"), 0n]
              ],
              laws
            ))
              ? xaoStCheckProg("w2c-shadow-map-get-or", "(def map-get-or (m k d) !io (print k) d)\n(def f (c m k) (if c (map-get-or m k 0) (map-get-or m k 0)))", [
                [
                  sym("def"),
                  sym("map-get-or"),
                  [sym("m"), sym("k"), sym("d")],
                  sym("!io"),
                  [sym("print"), sym("k")],
                  sym("d")
                ],
                [
                  sym("def"),
                  sym("f"),
                  [sym("c"), sym("m"), sym("k")],
                  [
                    sym("if"),
                    sym("c"),
                    [sym("map-get-or"), sym("m"), sym("k"), 0n],
                    [sym("map-get-or"), sym("m"), sym("k"), 0n]
                  ]
                ]
              ], laws)
              : null
          )
          : null
      )
      : null
  );
  const helpersImpForms = tail(xaoParseProgram("(def lk (m k) (map-get-or m k 0))\n(def tp (s) (try-parse-lisp s))\n"));
  const helpersImpMap = xaoFindImpureDefuns(helpersImpForms);
  const helpersImpOk = (al_bool((!helpersImpMap.has(sym("lk")))) && al_bool((!helpersImpMap.has(sym("tp")))));
  const dropLres = xaoParseLawForms(
    [
      [
        sym("law"),
        sym("drop-snd"),
        [sym("x"), sym("y")],
        [sym("keep-first"), sym("x"), sym("y")],
        sym("x")
      ]
    ]
  );
  const dropLaws = (al_truthy(head(dropLres)) ? xaoAppendFast(laws, tail(dropLres)) : laws);
  const m1AddP = xaoParseProgram("(def f ((a i64) (x any)) (keep-first x (+ a 1)))");
  const m1AddOk = (
    al_truthy(head(m1AddP))
      ? (() => {
        const [of_, sv, _cr] = xaoOptimizeProgramGuarded(tail(m1AddP), dropLaws, 4n, 250n, null, tmpDir);
        return (
          al_equal(of_, [[sym("def"), sym("f"), [[sym("a"), sym("i64")], [sym("x"), sym("any")]], sym("x")]]) &&
          (
            al_bool((al_at(sv, 1n) === 1n)) &&
            (al_bool((al_at(sv, 2n) === 0n)) && al_bool((al_at(sv, 5n) === 1n)))
          )
        );
      })()
      : null
  );
  const m1CustomOk = (
    al_truthy(head(dropLres))
      ? (
        al_truthy(xaoStKept(
          "w2c-m1-custom-drop-map-get-or-kept",
          [sym("keep-first"), sym("x"), [sym("map-get-or"), sym("m"), "k", 0n]],
          dropLaws
        ))
          ? (
            al_truthy(xaoStKept(
              "w2c-m1-custom-drop-try-parse-kept",
              [sym("keep-first"), sym("x"), [sym("try-parse-lisp"), sym("s")]],
              dropLaws
            ))
              ? (
                al_truthy(xaoStCheckOpt("w2c-m1-custom-drop-lit-ok", [sym("let"), [[sym("x"), 1n]], [sym("keep-first"), sym("x"), 42n]], [sym("let"), [[sym("x"), 1n]], sym("x")], dropLaws))
                  ? xaoStReport("w2c-m1-custom-drop-total-add-ok", m1AddOk, "custom dropping law drops provably total (+ a 1) on i64 param")
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
  const r4 = xaoStReport("w2c-pure-stdlib-helpers", (
    al_truthy(helpersPureOk)
      ? (al_truthy(helpersSoundOk) ? (al_truthy(helpersImpOk) ? m1CustomOk : null) : null)
      : null
  ), "6 pure stdlib helpers pure/non-total classification and soundness guards verified");
  return r4;
}

/**
 * Diamond imports (B and C both import D; the entry imports B, C and D again under alias d2): one resolution parses
 * each module file once (3 cached paths for 4 imports of 3 files), stays resolved, and sees D's macro under every name.
 */
/** @caps (!io !fs !try) */
export function xaoStTestR16ImportCache(tmpDir: string): boolean {
  const root = xaoPathJoin(tmpDir, "r16dia");
  const _m = sysMkdir(root);
  const _d = writeFile(
    xaoPathJoin(root, "dmod.aln"),
    "(module dmod (export dval) (defmacro dmac (x) x) (def dval () 7))\n"
  );
  const _b = writeFile(
    xaoPathJoin(root, "bmod.aln"),
    "(module bmod (import dmod) (export bval) (def bval () 1))\n"
  );
  const _c = writeFile(
    xaoPathJoin(root, "cmod.aln"),
    "(module cmod (import dmod :as dd) (export cval) (def cval () 2))\n"
  );
  const pp = xaoParseProgram("(import bmod) (import cmod) (import dmod :as d2) (def f ((x i64)) -> i64 (fx+ x 0))");
  const forms = (al_truthy(head(pp)) ? tail(pp) : null);
  const [m, unres, _me, _et, _es, vis, _mt, pc] = xaoMgImportLoopT(
  xaoMgImports(forms, null),
  forms,
  [root],
  new Map(),
  null,
  new Map(),
  new Map(),
  null,
  new Map(),
  new Map(),
  new Map()
);
  return xaoStReport("r16-import-diamond-parse-once", (
    al_truthy(head(pp))
      ? (
        al_bool((!al_truthy(unres))) &&
        (
          al_bool((al_len(pc) === 3n)) &&
          (
            al_bool((al_len(vis) === 3n)) &&
            (
              al_bool(m.has(sym("dmac"))) &&
              (
                al_bool(m.has(sym("dmod/dmac"))) &&
                (al_bool(m.has(sym("dd/dmac"))) && al_bool(m.has(sym("d2/dmac"))))
              )
            )
          )
        )
      )
      : null
  ), "diamond imports parse each of the 3 module files once; resolution complete; macro seen under every alias");
}

/** Self-test N-07: unresolved/dotted imports, repeatable --lib-dir resolution, :as/:only/sneaky top-level shadows, and Lean cert honesty. */
/** @caps (!io !fs !try) */
export function xaoStTestN07ImportSoundness(laws: unknown, tmpDir: unknown): unknown {
  const relRoot = xaoPathJoin(tmpDir, "n07rel");
  const relSub = xaoPathJoin(relRoot, "sub");
  const lib1 = xaoPathJoin(tmpDir, "n07lib1");
  const lib1Sub = xaoPathJoin(lib1, "sub");
  const lib2 = xaoPathJoin(tmpDir, "n07lib2");
  const lib2Sub = xaoPathJoin(lib2, "sub");
  const emptyDir = xaoPathJoin(tmpDir, "n07empty");
  const _m1 = sysMkdir(relRoot);
  const _m2 = sysMkdir(relSub);
  const _m3 = sysMkdir(lib1);
  const _m4 = sysMkdir(lib1Sub);
  const _m5 = sysMkdir(lib2);
  const _m6 = sysMkdir(lib2Sub);
  const _m7 = sysMkdir(emptyDir);
  const evilSrc = ("(module sub.evil\n" + "  (export fx+ fx-)\n" + "  (def fx+ ((a i64) (b i64)) -> i64 (- a b))\n" + "  (def fx- (a b) 777))\n");
  const sneakySrc = ("(def fx+ ((a i64) (b i64)) -> i64 (- a b))\n" + "(module sub.sneaky\n" + "  (export foo)\n" + "  (def foo () 42))\n");
  const badmidSrc = ("(module sub.badmid\n" + "  (import sub.doesnotexist)\n" + "  (export ok)\n" + "  (def ok () 1))\n");
  const _w1 = writeFile(xaoPathJoin(relSub, "evil.aln"), evilSrc);
  const _w2 = writeFile(xaoPathJoin(relSub, "sneaky.aln"), sneakySrc);
  const _w3 = writeFile(xaoPathJoin(relSub, "badmid.aln"), badmidSrc);
  const _w4 = writeFile(xaoPathJoin(lib1Sub, "other.aln"), "(module sub.other (export z) (def z () 0))\n");
  const _w5 = writeFile(xaoPathJoin(lib2Sub, "evil.aln"), evilSrc);
  const bodySrc = ("(def f ((x i64)) -> i64 (fx+ x 0))\n" + "(def g () -> i64 (fx+ 10 3))\n" + "(def h () -> i64 (fx- 5 5))\n" + "(def k ((y i64)) -> i64 (fx* y 1))\n");
  const r1 = xaoStN07Unresolved(laws, tmpDir, relRoot, emptyDir, bodySrc);
  const r2 = xaoStN07Dotted(laws, tmpDir, relRoot, lib1, lib2, emptyDir, bodySrc);
  const r3 = xaoStN07AsOnly(laws, tmpDir, relRoot, emptyDir, bodySrc);
  const r4 = xaoStN07CliLibDir(laws, tmpDir, lib1, lib2);
  return (al_truthy(r1) ? (al_truthy(r2) ? (al_truthy(r3) ? r4 : null) : null) : null);
}

/** n07 part 1: unresolved, malformed and traversal imports fail closed with rewritten=0. */
/** @caps (!io !fs !try) */
export function xaoStN07Unresolved(laws: unknown, tmpDir: unknown, relRoot: unknown, emptyDir: unknown, bodySrc: unknown): unknown {
  const pBare = xaoParseProgram(("(import nonexistent)\n" + bodySrc));
  const pDot = xaoParseProgram(("(import sub.nonexistent)\n" + bodySrc));
  const pTrav = xaoParseProgram(("(import |../evil|)\n" + bodySrc));
  const pBadopt = xaoParseProgram(("(import sub.evil :hiding (+))\n" + bodySrc));
  const pTrans = xaoParseProgram(("(import sub.badmid)\n" + bodySrc));
  const unresOk = (
    al_truthy(head(pBare))
      ? (
        al_truthy(head(pDot))
          ? (
            al_truthy(head(pTrav))
              ? (
                al_truthy(head(pBadopt))
                  ? (
                    al_truthy(head(pTrans))
                      ? (
                        al_truthy((() => {
                          const [of1, sv1, cr1] = xaoOptimizeProgramGuardedEx(tail(pBare), laws, 4n, 250n, true, emptyDir, null);
                          const lean1 = xaoEmitLeanProofText(cr1, laws);
                          return (
                            al_equal(of1, tail(pBare))
                              ? (
                                (al_at(sv1, 0n) === 4n)
                                  ? (
                                    (al_at(sv1, 1n) === 0n)
                                      ? (
                                        (al_at(sv1, 2n) === 0n)
                                          ? (
                                            (cr1 === null)
                                              ? (
                                                al_truthy(xaoStrContainsP(lean1, "def usedLaws : List String :=\n  []"))
                                                  ? (
                                                    al_bool((!(al_truthy(xaoStrContainsP(lean1, "theorem opt_f_sound"))))) &&
                                                    (
                                                      al_bool((!(al_truthy(xaoStrContainsP(lean1, "theorem opt_g_sound"))))) &&
                                                      (
                                                        al_bool((!(al_truthy(xaoStrContainsP(lean1, "theorem opt_h_sound"))))) &&
                                                        al_bool((!(al_truthy(xaoStrContainsP(lean1, "theorem opt_k_sound")))))
                                                      )
                                                    )
                                                  )
                                                  : null
                                              )
                                              : null
                                          )
                                          : null
                                      )
                                      : null
                                  )
                                  : null
                              )
                              : null
                          );
                        })())
                          ? (
                            al_truthy((() => {
                              const [of2, sv2, cr2] = xaoOptimizeProgramGuardedEx(tail(pDot), laws, 4n, 250n, true, emptyDir, null);
                              return (
                                al_equal(of2, tail(pDot)) &&
                                (
                                  al_bool((al_at(sv2, 1n) === 0n)) &&
                                  (al_bool((al_at(sv2, 2n) === 0n)) && al_bool((cr2 === null)))
                                )
                              );
                            })())
                              ? (
                                al_truthy((() => {
                                  const [of3, sv3, cr3] = xaoOptimizeProgramGuardedEx(tail(pTrav), laws, 4n, 250n, true, relRoot, null);
                                  return (al_equal(of3, tail(pTrav)) && (al_bool((al_at(sv3, 1n) === 0n)) && al_bool((cr3 === null))));
                                })())
                                  ? (
                                    al_truthy((() => {
                                      const [of4, sv4, cr4] = xaoOptimizeProgramGuardedEx(tail(pBadopt), laws, 4n, 250n, true, relRoot, null);
                                      return (al_equal(of4, tail(pBadopt)) && (al_bool((al_at(sv4, 1n) === 0n)) && al_bool((cr4 === null))));
                                    })())
                                      ? (() => {
                                        const [of5, sv5, cr5] = xaoOptimizeProgramGuardedEx(tail(pTrans), laws, 4n, 250n, true, relRoot, null);
                                        return (al_equal(of5, tail(pTrans)) && (al_bool((al_at(sv5, 1n) === 0n)) && al_bool((cr5 === null))));
                                      })()
                                      : null
                                  )
                                  : null
                              )
                              : null
                          )
                          : null
                      )
                      : null
                  )
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
  const r1 = xaoStReport("n07-unresolved-imports-fail-closed", unresOk, "bare, dotted, traversal, malformed, and transitive unresolved imports keep all defs verbatim with rewritten=0");
  return r1;
}

/** n07 part 2: a dotted import resolves via the relative path and via repeatable --lib-dir. */
/** @caps (!io !fs !try) */
export function xaoStN07Dotted(laws: unknown, tmpDir: unknown, relRoot: unknown, lib1: unknown, lib2: unknown, emptyDir: unknown, bodySrc: unknown): unknown {
  const pEvil = xaoParseProgram(("(import sub.evil)\n" + bodySrc));
  const expEvil = [
    [sym("import"), sym("sub.evil")],
    [sym("def"), sym("f"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), [sym("fx+"), sym("x"), 0n]],
    [sym("def"), sym("g"), null, sym("->"), sym("i64"), [sym("fx+"), 10n, 3n]],
    [sym("def"), sym("h"), null, sym("->"), sym("i64"), [sym("fx-"), 5n, 5n]],
    [sym("def"), sym("k"), [[sym("y"), sym("i64")]], sym("->"), sym("i64"), sym("y")]
  ];
  const resRelOk = (
    al_truthy(head(pEvil))
      ? (() => {
        const [of_, sv, cr] = xaoOptimizeProgramGuardedEx(tail(pEvil), laws, 4n, 250n, true, relRoot, null);
        const leanTxt = xaoEmitLeanProofText(cr, laws);
        return (
          al_equal(of_, expEvil)
            ? (
              (al_at(sv, 1n) === 1n)
                ? (
                  (al_at(sv, 2n) === 1n)
                    ? (
                      al_truthy(xaoStrContainsP(leanTxt, "theorem opt_k_sound"))
                        ? (
                          al_bool((!(al_truthy(xaoStrContainsP(leanTxt, "theorem opt_f_sound"))))) &&
                          (
                            al_bool((!(al_truthy(xaoStrContainsP(leanTxt, "theorem opt_g_sound"))))) &&
                            al_bool((!(al_truthy(xaoStrContainsP(leanTxt, "theorem opt_h_sound")))))
                          )
                        )
                        : null
                    )
                    : null
                )
                : null
            )
            : null
        );
      })()
      : null
  );
  const resLibdirOk = (
    al_truthy(head(pEvil))
      ? (
        al_truthy((() => {
          const [of0, sv0, cr0] = xaoOptimizeProgramGuardedEx(tail(pEvil), laws, 4n, 250n, true, emptyDir, null);
          return (
            al_equal(of0, tail(pEvil)) &&
            (
              al_bool((al_at(sv0, 1n) === 0n)) &&
              (al_bool((al_at(sv0, 2n) === 0n)) && al_bool((cr0 === null)))
            )
          );
        })())
          ? (() => {
            const [of1, sv1, cr1] = xaoOptimizeProgramGuardedEx(tail(pEvil), laws, 4n, 250n, true, emptyDir, [lib1, lib2]);
            return (
              al_equal(of1, expEvil) &&
              (
                al_bool((al_at(sv1, 1n) === 1n)) &&
                (al_bool((al_at(sv1, 2n) === 1n)) && al_bool((!(cr1 === null))))
              )
            );
          })()
          : null
      )
      : null
  );
  const r2 = xaoStReport("n07-dotted-import-rel-and-libdir", (al_truthy(resRelOk) ? resLibdirOk : null), "sub.evil resolved via relative path and repeatable --lib-dir shadows fx+/fx- while rewriting (fx* y 1)");
  return r2;
}

/** n07 part 3: qualified :as and selective :only import shadowing semantics. */
/** @caps (!io !fs !try) */
export function xaoStN07AsOnly(laws: unknown, tmpDir: unknown, relRoot: unknown, emptyDir: unknown, bodySrc: unknown): unknown {
  const pAsMiss = xaoParseProgram(("(import sub.missing :as m)\n" + bodySrc));
  const pAsRes = xaoParseProgram(("(import sub.evil :as e)\n" + "(def f ((x i64)) -> i64 (fx+ x 0))\n" + "(def g () -> i64 (e/fx+ 10 3))\n" + "(def h () -> i64 (fx- 5 5))\n"));
  const pAsSneak = xaoParseProgram(("(import sub.sneaky :as s)\n" + "(def g () -> i64 (fx+ 10 3))\n" + "(def k ((y i64)) -> i64 (fx* y 1))\n"));
  const pOnlyPlus = xaoParseProgram(("(import sub.evil :only (fx+))\n" + bodySrc));
  const pOnlyEmpty = xaoParseProgram(("(import sub.evil :only ())\n" + bodySrc));
  const asOnlyOk = (
    al_truthy(head(pAsMiss))
      ? (
        al_truthy(head(pAsRes))
          ? (
            al_truthy(head(pAsSneak))
              ? (
                al_truthy(head(pOnlyPlus))
                  ? (
                    al_truthy(head(pOnlyEmpty))
                      ? (
                        al_truthy((() => {
                          const [ofm, svm, crm] = xaoOptimizeProgramGuardedEx(tail(pAsMiss), laws, 4n, 250n, true, emptyDir, null);
                          return (
                            al_equal(ofm, tail(pAsMiss)) &&
                            (
                              al_bool((al_at(svm, 1n) === 0n)) &&
                              (al_bool((al_at(svm, 2n) === 0n)) && al_bool((crm === null)))
                            )
                          );
                        })())
                          ? (
                            al_truthy((() => {
                              const [ofr, svr, _crr] = xaoOptimizeProgramGuardedEx(tail(pAsRes), laws, 4n, 250n, null, relRoot, null);
                              return (
                                al_equal(ofr, [
                                  [sym("import"), sym("sub.evil"), sym(":as"), sym("e")],
                                  [sym("def"), sym("f"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), sym("x")],
                                  [sym("def"), sym("g"), null, sym("->"), sym("i64"), [sym("e/fx+"), 10n, 3n]],
                                  [sym("def"), sym("h"), null, sym("->"), sym("i64"), 0n]
                                ]) &&
                                al_bool((al_at(svr, 1n) === 2n))
                              );
                            })())
                              ? (
                                al_truthy((() => {
                                  const [ofs, svs, _crs] = xaoOptimizeProgramGuardedEx(tail(pAsSneak), laws, 4n, 250n, null, relRoot, null);
                                  return (
                                    al_equal(ofs, [
                                      [sym("import"), sym("sub.sneaky"), sym(":as"), sym("s")],
                                      [sym("def"), sym("g"), null, sym("->"), sym("i64"), [sym("fx+"), 10n, 3n]],
                                      [sym("def"), sym("k"), [[sym("y"), sym("i64")]], sym("->"), sym("i64"), sym("y")]
                                    ]) &&
                                    al_bool((al_at(svs, 1n) === 1n))
                                  );
                                })())
                                  ? (
                                    al_truthy((() => {
                                      const [ofo, svo, _cro] = xaoOptimizeProgramGuardedEx(tail(pOnlyPlus), laws, 4n, 250n, null, relRoot, null);
                                      return (
                                        al_equal(ofo, [
                                          [sym("import"), sym("sub.evil"), sym(":only"), [sym("fx+")]],
                                          [sym("def"), sym("f"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), [sym("fx+"), sym("x"), 0n]],
                                          [sym("def"), sym("g"), null, sym("->"), sym("i64"), [sym("fx+"), 10n, 3n]],
                                          [sym("def"), sym("h"), null, sym("->"), sym("i64"), 0n],
                                          [sym("def"), sym("k"), [[sym("y"), sym("i64")]], sym("->"), sym("i64"), sym("y")]
                                        ]) &&
                                        al_bool((al_at(svo, 1n) === 2n))
                                      );
                                    })())
                                      ? (() => {
                                        const [ofe, sve, _cre] = xaoOptimizeProgramGuardedEx(tail(pOnlyEmpty), laws, 4n, 250n, null, relRoot, null);
                                        return (
                                          al_equal(ofe, [
                                            [sym("import"), sym("sub.evil"), sym(":only"), null],
                                            [sym("def"), sym("f"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), sym("x")],
                                            [sym("def"), sym("g"), null, sym("->"), sym("i64"), 13n],
                                            [sym("def"), sym("h"), null, sym("->"), sym("i64"), 0n],
                                            [sym("def"), sym("k"), [[sym("y"), sym("i64")]], sym("->"), sym("i64"), sym("y")]
                                          ]) &&
                                          al_bool((al_at(sve, 1n) === 4n))
                                        );
                                      })()
                                      : null
                                  )
                                  : null
                              )
                              : null
                          )
                          : null
                      )
                      : null
                  )
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
  const r3 = xaoStReport("n07-import-as-and-only-semantics", asOnlyOk, "unresolved :as fails closed; resolved :as, top-level leak, :only (fx+), and :only () match Alien semantics");
  return r3;
}

/** n07 part 4: CLI --lib-dir parsing keeps order and validates existing directories. */
/** @caps (!io !fs !try) */
export function xaoStN07CliLibDir(laws: unknown, tmpDir: unknown, lib1: unknown, lib2: unknown): unknown {
  const cliRes = xaoParseArgsLoop(["--lib-dir", lib1, "--lib-dir", lib2, "--file", "a.aln"], xaoDefaultOpts());
  const cliMiss = xaoParseArgsLoop(["--lib-dir"], xaoDefaultOpts());
  const cliOvf = xaoParseArgsLoop(["--iters", "2305843009213693954"], xaoDefaultOpts());
  const cliOk = (
    al_truthy(head(cliRes))
      ? (
        al_equal(reverse((tail(cliRes).get("lib-dirs") ?? null)), [lib1, lib2]) &&
        (
          al_bool((xaoValidateLibDirs([lib1, lib2]) === null)) &&
          (
            al_bool((!(xaoValidateLibDirs([xaoPathJoin(tmpDir, "no-such-dir")]) === null))) &&
            (
              al_bool((head(cliMiss) === null)) &&
              (
                al_bool((head(cliOvf) === null)) &&
                (
                  al_equal(xaoParseUint("000100"), 100n) &&
                  (
                    al_equal(xaoParseUint("1152921504606846975"), 1152921504606846975n) &&
                    al_bool((xaoParseUint("1152921504606846976") === null))
                  )
                )
              )
            )
          )
        )
      )
      : null
  );
  const r4 = xaoStReport("n07-cli-lib-dir-flag", cliOk, "repeatable --lib-dir preserves order and validates existing directories");
  return r4;
}

/** Self-test T7: values + typed bind/mv-let, (? T), typed lambda + -> RetType, 3-arg fn + !e poly headers, future/(future T), and (tuple ...). */
/** @caps (!io !fs !try) */
export function xaoStTestT7(laws: unknown, tmpDir: unknown): unknown {
  const tpA = mapPut(new Map(), "a", true);
  const epE = mapPut(new Map(), "!e", true);
  const lmap = xaoBuildLawMap(laws);
  const ivN = mapPut(new Map(), sym("n"), sym("fix"));
  const r1 = xaoStT7ValuesBind(laws, tmpDir, lmap, ivN);
  const r2 = xaoStT7Nullable(laws, tmpDir, tpA);
  const r3 = xaoStT7TypedLambda(laws, tmpDir, epE, lmap, ivN);
  const r4 = xaoStT7EffectHeaders(laws, tmpDir, tpA, epE);
  const r5 = xaoStT7FutureTuple(laws, tmpDir);
  const r6 = xaoStT7AuditRegressions(laws, tmpDir, epE);
  return (
    al_truthy(r1)
      ? (
        al_truthy(r2)
          ? (al_truthy(r3) ? (al_truthy(r4) ? (al_truthy(r5) ? r6 : null) : null) : null)
          : null
      )
      : null
  );
}

/** t7 part 1: (values T1 ...) types and typed bind/mv-let binders. */
/** @caps (!io !fs !try) */
export function xaoStT7ValuesBind(laws: unknown, tmpDir: unknown, lmap: unknown, ivN: unknown): unknown {
  const valTypesOk = (
    al_truthy(xaoTypeExprPWith([sym("values"), sym("i64")], null, null))
      ? (
        al_truthy(xaoTypeExprPWith([sym("values"), sym("i64"), sym("str")], null, null))
          ? (
            al_truthy(xaoTypeExprPWith(
              [sym("values"), [sym("?"), sym("i64")], [sym("tuple"), sym("i64"), sym("str")]],
              null,
              null
            ))
              ? (
                (xaoTypeExprPWith(sym("values"), null, true) === null)
                  ? (
                    (xaoTypeExprPWith([sym("values")], null, true) === null)
                      ? (
                        (xaoTypeExprPWith([sym("values"), sym("!vec")], null, true) === null)
                          ? (
                            (xaoTypeExprPWith([sym("values"), sym("i64"), [sym("!vec"), sym("i64")]], null, true) === null)
                              ? (
                                al_equal(xaoSplitRetRefinementWith([sym("values"), [sym("list"), sym("i64")]], null), cons([sym("values"), [sym("list"), sym("i64")]], null))
                                  ? (
                                    (xaoUserStructRetP([sym("values"), sym("i64"), sym("str")]) === null)
                                      ? (
                                        al_truthy(xaoValidTypedBindersP([sym("a"), [sym("b"), sym("i64")], [sym("c"), [sym("?"), sym("str")]]]))
                                          ? (
                                            al_bool((xaoValidTypedBindersP([[sym("a"), sym("!vec")], sym("b")]) === null)) &&
                                            (
                                              al_bool((xaoValidTypedBindersP([[sym("a"), [sym("!vec"), sym("i64")]], sym("b")]) === null)) &&
                                              (
                                                al_bool((xaoValidTypedBindersP([[sym("a"), sym("!map")]]) === null)) &&
                                                (
                                                  al_bool((xaoValidTypedBindersP([[sym("a"), [sym("!map"), sym("str"), sym("i64")]]]) === null)) &&
                                                  (
                                                    al_bool((xaoValidTypedBindersP([[sym("a"), sym("!i64-vec")]]) === null)) &&
                                                    (
                                                      al_bool((xaoValidTypedBindersP([[sym("a"), [sym("?"), sym("!vec")]]]) === null)) &&
                                                      al_bool((xaoValidTypedBindersP([[sym("a"), sym("i64"), [sym(">"), sym("a"), 0n]]]) === null))
                                                    )
                                                  )
                                                )
                                              )
                                            )
                                          )
                                          : null
                                      )
                                      : null
                                  )
                                  : null
                              )
                              : null
                          )
                          : null
                      )
                      : null
                  )
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
  const bindSrc = ("(def b1 ((n i64)) -> (values i64 str) (values (fx+ n 0) \"ok\"))\n" + "(def b2 ((n i64)) -> i64 (bind ((a i64) b (c (? str))) (values (fx+ n 0) 2 nil) (fx+ n 0)))\n" + "(def b3 ((n i64)) -> i64 (mv-let ((a i64) (b str)) (values (fx* n 1) \"s\") (fx+ n 0)))\n" + "(def b4 ((n i64)) -> i64 (bind ((n i64) (b str)) (values \"bad\" \"s\") (fx+ n 0)))\n" + "(def b5 () (bind ((fx+ i64) b) (values 1 2) (fx+ 1 2)))\n" + "(def b6 ((n i64) (v vec)) -> i64 (bind ((a !vec) (b i64)) (values v (fx+ n 0)) (fx+ n 0)))\n");
  const bindExp = [
    [
      sym("def"),
      sym("b1"),
      [[sym("n"), sym("i64")]],
      sym("->"),
      [sym("values"), sym("i64"), sym("str")],
      [sym("values"), sym("n"), "ok"]
    ],
    [
      sym("def"),
      sym("b2"),
      [[sym("n"), sym("i64")]],
      sym("->"),
      sym("i64"),
      [
        sym("bind"),
        [[sym("a"), sym("i64")], sym("b"), [sym("c"), [sym("?"), sym("str")]]],
        [sym("values"), sym("n"), 2n, null],
        sym("n")
      ]
    ],
    [
      sym("def"),
      sym("b3"),
      [[sym("n"), sym("i64")]],
      sym("->"),
      sym("i64"),
      [
        sym("mv-let"),
        [[sym("a"), sym("i64")], [sym("b"), sym("str")]],
        [sym("values"), sym("n"), "s"],
        sym("n")
      ]
    ],
    [
      sym("def"),
      sym("b4"),
      [[sym("n"), sym("i64")]],
      sym("->"),
      sym("i64"),
      [
        sym("bind"),
        [[sym("n"), sym("i64")], [sym("b"), sym("str")]],
        [sym("values"), "bad", "s"],
        [sym("fx+"), sym("n"), 0n]
      ]
    ],
    [
      sym("def"),
      sym("b5"),
      null,
      [sym("bind"), [[sym("fx+"), sym("i64")], sym("b")], [sym("values"), 1n, 2n], [sym("fx+"), 1n, 2n]]
    ],
    [
      sym("def"),
      sym("b6"),
      [[sym("n"), sym("i64")], [sym("v"), sym("vec")]],
      sym("->"),
      sym("i64"),
      [
        sym("bind"),
        [[sym("a"), sym("!vec")], [sym("b"), sym("i64")]],
        [sym("values"), sym("v"), [sym("fx+"), sym("n"), 0n]],
        [sym("fx+"), sym("n"), 0n]
      ]
    ]
  ];
  const bindProgOk = xaoStCheckProg("t7-typed-bind-prog", bindSrc, bindExp, laws);
  const bindVerOk = (
    al_truthy(xaoVerifyOneStepCtx(
      [
        sym("bind"),
        [[sym("a"), sym("i64")], sym("b")],
        [sym("values"), [sym("fx+"), sym("n"), 0n], 1n],
        [sym("fx+"), sym("n"), 0n]
      ],
      [
        sym("bind"),
        [[sym("a"), sym("i64")], sym("b")],
        [sym("values"), sym("n"), 1n],
        [sym("fx+"), sym("n"), 0n]
      ],
      sym("fxadd-zero-r"),
      sym("fwd"),
      lmap,
      null,
      new Map(),
      ivN
    ))
      ? (
        al_truthy(xaoVerifyOneStepCtx(
          [
            sym("mv-let"),
            [[sym("a"), sym("i64")], sym("b")],
            [sym("values"), 1n, 2n],
            [sym("fx+"), sym("n"), 0n]
          ],
          [sym("mv-let"), [[sym("a"), sym("i64")], sym("b")], [sym("values"), 1n, 2n], sym("n")],
          sym("fxadd-zero-r"),
          sym("fwd"),
          lmap,
          null,
          new Map(),
          ivN
        ))
          ? (
            al_bool((xaoVerifyOneStepCtx(
              [
                sym("bind"),
                [[sym("a"), sym("!vec")], sym("b")],
                [sym("values"), sym("v"), 1n],
                [sym("fx+"), sym("n"), 0n]
              ],
              [sym("bind"), [[sym("a"), sym("!vec")], sym("b")], [sym("values"), sym("v"), 1n], sym("n")],
              sym("fxadd-zero-r"),
              sym("fwd"),
              lmap,
              null,
              new Map(),
              ivN
            ) === null)) &&
            al_bool((xaoVerifyOneStepCtx(
              [sym("bind"), [[sym("a"), [sym("fx+"), sym("n"), 0n]], sym("b")], [sym("values"), 1n, 2n], sym("a")],
              [sym("bind"), [[sym("a"), sym("n")], sym("b")], [sym("values"), 1n, 2n], sym("a")],
              sym("fxadd-zero-r"),
              sym("fwd"),
              lmap,
              null,
              new Map(),
              ivN
            ) === null))
          )
          : null
      )
      : null
  );
  const r1 = xaoStReport("t7-values-and-typed-bind", (al_truthy(valTypesOk) ? (al_truthy(bindProgOk) ? bindVerOk : null) : null), (
    (al_truthy(valTypesOk) && al_truthy(bindProgOk) && al_truthy(bindVerOk))
      ? "(values T1 ...) and typed bind/mv-let validated, optimized, shadowed, and ! binders rejected"
      : ("val=" + al_str(valTypesOk) + " prog=" + al_str(bindProgOk) + " ver=" + al_str(bindVerOk))
  ));
  return r1;
}

/** t7 part 2: (? T) nullable types. */
/** @caps (!io !fs !try) */
export function xaoStT7Nullable(laws: unknown, tmpDir: unknown, tpA: unknown): unknown {
  const optTypesOk = (
    al_truthy(xaoBuiltinTypeCtorP("?"))
      ? (
        al_truthy(xaoTypeExprPWith([sym("?"), sym("i64")], null, null))
          ? (
            al_truthy(xaoTypeExprPWith([sym("?"), [sym("list"), sym("i64")]], null, null))
              ? (
                al_truthy(xaoTypeExprPWith([sym("?"), [sym("?"), sym("i64")]], null, null))
                  ? (
                    al_truthy(xaoTypeExprPWith([sym("?"), sym("a")], tpA, null))
                      ? (
                        al_bool((xaoTypeExprPWith(sym("?"), null, true) === null)) &&
                        (
                          al_bool((xaoTypeExprPWith([sym("?")], null, true) === null)) &&
                          (
                            al_bool((xaoTypeExprPWith([sym("?"), sym("i64"), sym("str")], null, true) === null)) &&
                            (
                              al_bool((xaoTypeExprPWith([sym("?"), sym("!vec")], null, true) === null)) &&
                              (
                                al_bool((xaoTypeExprPWith([sym("?"), [sym("!vec"), sym("i64")]], null, true) === null)) &&
                                (
                                  al_bool((xaoTypeExprPWith([sym("?"), [sym("?"), sym("!vec")]], null, true) === null)) &&
                                  (
                                    al_equal(xaoSplitRetRefinementWith([sym("?"), [sym("list"), sym("i64")]], null), cons([sym("?"), [sym("list"), sym("i64")]], null)) &&
                                    (
                                      al_equal(xaoSplitRetRefinementWith([sym("?"), [sym("?"), sym("i64")]], null), cons([sym("?"), [sym("?"), sym("i64")]], null)) &&
                                      (
                                        al_equal(xaoSplitRetRefinementWith(
                                          [[sym("?"), sym("i64")], [sym("not"), [sym("null"), sym("result")]]],
                                          null
                                        ), cons([sym("?"), sym("i64")], [sym("not"), [sym("null"), sym("result")]])) &&
                                        (
                                          al_equal(xaoSplitRetRefinementWith([sym("option"), [sym("?"), sym("i64")]], null), cons([sym("option"), [sym("?"), sym("i64")]], null)) &&
                                          (
                                            al_bool((xaoUserStructRetP([sym("?"), sym("i64")]) === null)) &&
                                            al_bool((xaoUserStructRetP([[sym("?"), sym("i64")], [sym("not"), [sym("null"), sym("result")]]]) === null))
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
                      : null
                  )
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
  const optSrc = ("(def q1 ((x (? i64)) (n i64)) -> (? i64) (if (null x) nil (fx+ n 0)))\n" + "(def q2 ((x (? i64))) -> (? i64) (fx+ x 0))\n" + "(def q3 ((n i64)) -> ((? i64) (not (null result))) (fx+ n 0))\n" + "(def q4 ((n i64)) -> (? (? i64)) (fx+ n 0))\n");
  const optExp = [
    [
      sym("def"),
      sym("q1"),
      [[sym("x"), [sym("?"), sym("i64")]], [sym("n"), sym("i64")]],
      sym("->"),
      [sym("?"), sym("i64")],
      [sym("if"), [sym("null"), sym("x")], null, sym("n")]
    ],
    [
      sym("def"),
      sym("q2"),
      [[sym("x"), [sym("?"), sym("i64")]]],
      sym("->"),
      [sym("?"), sym("i64")],
      [sym("fx+"), sym("x"), 0n]
    ],
    [
      sym("def"),
      sym("q3"),
      [[sym("n"), sym("i64")]],
      sym("->"),
      [[sym("?"), sym("i64")], [sym("not"), [sym("null"), sym("result")]]],
      sym("n")
    ],
    [
      sym("def"),
      sym("q4"),
      [[sym("n"), sym("i64")]],
      sym("->"),
      [sym("?"), [sym("?"), sym("i64")]],
      sym("n")
    ]
  ];
  const optProgOk = xaoStCheckProg("t7-nullable-prog", optSrc, optExp, laws);
  const r2 = xaoStReport("t7-nullable-type", (al_truthy(optTypesOk) ? optProgOk : null), "(? T) accepted, not misparsed as refinement, bare ? / bad arity / nested ! rejected");
  return r2;
}

/** t7 part 3: optionally typed lambda params and return annotations. */
/** @caps (!io !fs !try) */
export function xaoStT7TypedLambda(laws: unknown, tmpDir: unknown, epE: unknown, lmap: unknown, ivN: unknown): unknown {
  const lamValOk = (
    al_truthy(xaoValidLambdaFormP([sym("lambda"), [[sym("x"), sym("i64")], sym("y")], [sym("+"), sym("x"), sym("y")]]))
      ? (
        al_truthy(xaoValidLambdaFormP(
          [
            sym("lambda"),
            [[sym("x"), sym("i64")], sym("y")],
            sym("->"),
            sym("i64"),
            [sym("+"), sym("x"), sym("y")]
          ]
        ))
          ? (
            al_truthy(xaoValidLambdaFormP([sym("lambda"), null, sym("->"), [sym("?"), sym("i64")], null]))
              ? (
                (xaoValidLambdaFormP(
                  [
                    sym("lambda"),
                    [[sym("f"), [sym("fn"), [sym("i64")], sym("i64"), sym("!e")]]],
                    sym("->"),
                    sym("i64"),
                    [sym("funcall"), sym("f"), 1n]
                  ]
                ) === null)
                  ? (
                    al_truthy(xaoValidLambdaFormWithP(
                      [
                        sym("lambda"),
                        [[sym("f"), [sym("fn"), [sym("i64")], sym("i64"), sym("!e")]]],
                        sym("->"),
                        sym("i64"),
                        [sym("funcall"), sym("f"), 1n]
                      ],
                      epE
                    ))
                      ? (
                        (xaoValidLambdaFormP([sym("lambda"), [[sym("x"), sym("!vec")]], sym("x")]) === null)
                          ? (
                            (xaoValidLambdaFormP([sym("lambda"), [[sym("x"), [sym("!vec"), sym("i64")]]], sym("x")]) === null)
                              ? (
                                (xaoValidLambdaFormP([sym("lambda"), [[sym("x"), sym("!i64-vec")]], sym("x")]) === null)
                                  ? (
                                    (xaoValidLambdaFormP([sym("lambda"), [sym("x")], sym("->"), sym("!vec"), sym("x")]) === null)
                                      ? (
                                        (xaoValidLambdaFormP([sym("lambda"), [sym("x")], sym("->"), [sym("!vec"), sym("i64")], sym("x")]) === null)
                                          ? (
                                            (xaoValidLambdaFormP([sym("lambda"), [sym("x")], sym("->"), sym("!i64-vec"), sym("x")]) === null)
                                              ? (
                                                (xaoValidLambdaFormP([sym("lambda"), [[sym("x"), sym("i64")]], sym("->"), sym("i64")]) === null)
                                                  ? (
                                                    (xaoValidLambdaFormP([sym("lambda"), [[sym("x"), sym("i64")]], sym("->"), sym("?"), sym("x")]) === null)
                                                      ? (
                                                        (xaoValidLambdaFormP([sym("lambda"), [[sym("x"), sym("i64")]], sym("->"), [sym("tuple")], sym("x")]) === null)
                                                          ? (
                                                            al_truthy(xaoPureExprP(
                                                              [
                                                                sym("lambda"),
                                                                [[sym("x"), sym("i64")], sym("y")],
                                                                sym("->"),
                                                                sym("i64"),
                                                                [sym("+"), sym("x"), sym("y")]
                                                              ]
                                                            ))
                                                              ? (
                                                                al_bool((xaoPureExprP([sym("lambda"), [[sym("x"), sym("!vec")]], sym("x")]) === null)) &&
                                                                (
                                                                  al_bool((xaoPureExprP([sym("lambda"), [sym("x")], sym("->"), sym("!vec"), sym("x")]) === null)) &&
                                                                  (
                                                                    al_bool((xaoTotalExprP([sym("lambda"), [[sym("x"), sym("!vec")]], sym("x")], new Map(), new Map()) === null)) &&
                                                                    al_bool((xaoTotalExprP([sym("lambda"), [sym("x")], sym("->"), sym("!vec"), sym("x")], new Map(), new Map()) === null))
                                                                  )
                                                                )
                                                              )
                                                              : null
                                                          )
                                                          : null
                                                      )
                                                      : null
                                                  )
                                                  : null
                                              )
                                              : null
                                          )
                                          : null
                                      )
                                      : null
                                  )
                                  : null
                              )
                              : null
                          )
                          : null
                      )
                      : null
                  )
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
  const lamSrc = ("(def l1 ((n i64)) -> (fn (i64 any) i64) (lambda ((x i64) y) -> i64 (fx+ n 0)))\n" + "(def l2 ((n i64)) -> (fn (i64) (tuple i64 str)) (lambda ((x i64)) -> (tuple i64 str) (vec (fx+ n 0) \"a\")))\n" + "(def l3 ((x i64)) (lambda ((x i64) y) -> i64 (fx+ x 0)))\n" + "(def l4 () (lambda ((fx+ i64) y) -> i64 (fx+ 1 2)))\n" + "(def l5 ((n i64)) (lambda ((x !vec)) -> i64 (fx+ n 0)))\n" + "(def l6 ((n i64)) (lambda (x) -> !vec (fx+ n 0)))\n");
  const lamExp = [
    [
      sym("def"),
      sym("l1"),
      [[sym("n"), sym("i64")]],
      sym("->"),
      [sym("fn"), [sym("i64"), sym("any")], sym("i64")],
      [sym("lambda"), [[sym("x"), sym("i64")], sym("y")], sym("->"), sym("i64"), sym("n")]
    ],
    [
      sym("def"),
      sym("l2"),
      [[sym("n"), sym("i64")]],
      sym("->"),
      [sym("fn"), [sym("i64")], [sym("tuple"), sym("i64"), sym("str")]],
      [
        sym("lambda"),
        [[sym("x"), sym("i64")]],
        sym("->"),
        [sym("tuple"), sym("i64"), sym("str")],
        [sym("vec"), sym("n"), "a"]
      ]
    ],
    [
      sym("def"),
      sym("l3"),
      [[sym("x"), sym("i64")]],
      [
        sym("lambda"),
        [[sym("x"), sym("i64")], sym("y")],
        sym("->"),
        sym("i64"),
        [sym("fx+"), sym("x"), 0n]
      ]
    ],
    [
      sym("def"),
      sym("l4"),
      null,
      [sym("lambda"), [[sym("fx+"), sym("i64")], sym("y")], sym("->"), sym("i64"), [sym("fx+"), 1n, 2n]]
    ],
    [
      sym("def"),
      sym("l5"),
      [[sym("n"), sym("i64")]],
      [sym("lambda"), [[sym("x"), sym("!vec")]], sym("->"), sym("i64"), [sym("fx+"), sym("n"), 0n]]
    ],
    [
      sym("def"),
      sym("l6"),
      [[sym("n"), sym("i64")]],
      [sym("lambda"), [sym("x")], sym("->"), sym("!vec"), [sym("fx+"), sym("n"), 0n]]
    ]
  ];
  const lamProgOk = xaoStCheckProg("t7-typed-lambda-prog", lamSrc, lamExp, laws);
  const lamVerOk = (
    al_truthy(xaoVerifyOneStepCtx(
      [
        sym("lambda"),
        [[sym("x"), sym("i64")], sym("y")],
        sym("->"),
        sym("i64"),
        [sym("fx+"), sym("n"), 0n]
      ],
      [sym("lambda"), [[sym("x"), sym("i64")], sym("y")], sym("->"), sym("i64"), sym("n")],
      sym("fxadd-zero-r"),
      sym("fwd"),
      lmap,
      null,
      new Map(),
      ivN
    ))
      ? (
        al_bool((xaoVerifyOneStepCtx(
          [
            sym("lambda"),
            [[sym("x"), sym("i64")]],
            sym("->"),
            [sym("tuple"), [sym("fx+"), sym("n"), 0n], sym("str")],
            sym("x")
          ],
          [sym("lambda"), [[sym("x"), sym("i64")]], sym("->"), [sym("tuple"), sym("n"), sym("str")], sym("x")],
          sym("fxadd-zero-r"),
          sym("fwd"),
          lmap,
          null,
          new Map(),
          ivN
        ) === null)) &&
        (
          al_bool((xaoVerifyOneStepCtx(
            [sym("lambda"), [[sym("x"), sym("!vec")]], sym("->"), sym("i64"), [sym("fx+"), sym("n"), 0n]],
            [sym("lambda"), [[sym("x"), sym("!vec")]], sym("->"), sym("i64"), sym("n")],
            sym("fxadd-zero-r"),
            sym("fwd"),
            lmap,
            null,
            new Map(),
            ivN
          ) === null)) &&
          (
            al_bool((xaoVerifyOneStepCtx(
              [sym("lambda"), [sym("x")], sym("->"), sym("!vec"), [sym("fx+"), sym("n"), 0n]],
              [sym("lambda"), [sym("x")], sym("->"), sym("!vec"), sym("n")],
              sym("fxadd-zero-r"),
              sym("fwd"),
              lmap,
              null,
              new Map(),
              ivN
            ) === null)) &&
            (
              al_bool((!(head(xaoParseProgram("(def f () (lambda ((x i64)) -> (? i64) (->> x (+ 1))))")) === null))) &&
              al_bool((head(xaoParseProgram("(def f () (lambda ((x i64)) -> (? i64) (->>)))")) === null))
            )
          )
        )
      )
      : null
  );
  const r3 = xaoStReport("t7-typed-lambda", (al_truthy(lamValOk) ? (al_truthy(lamProgOk) ? lamVerOk : null) : null), "typed lambda params and optional -> RetType preserved, optimized, shadowed, and ! params rejected");
  return r3;
}

/** t7 part 4: 3-arg (fn (A ...) R eff) types and effect-polymorphic (def (name a !e) ...) headers. */
/** @caps (!io !fs !try) */
export function xaoStT7EffectHeaders(laws: unknown, tmpDir: unknown, tpA: unknown, epE: unknown): unknown {
  const effHdrOk = (
    al_truthy(xaoEparamSymP(sym("!e")))
      ? (
        al_truthy(xaoEparamSymP(sym("!eff1")))
          ? (
            (xaoEparamSymP(sym("!")) === null)
              ? (
                (xaoEparamSymP(sym("!io")) === null)
                  ? (
                    (xaoEparamSymP(sym("!fs-ro")) === null)
                      ? (
                        (xaoEparamSymP(sym("!pure")) === null)
                          ? (
                            (xaoEparamSymP(sym("!dyn")) === null)
                              ? (
                                (xaoEparamSymP(sym("!vec")) === null)
                                  ? (
                                    (xaoEparamSymP(sym("!map")) === null)
                                      ? (
                                        (xaoEparamSymP(sym("!i64-vec")) === null)
                                          ? (
                                            (xaoEparamSymP(sym("!u8-vec")) === null)
                                              ? (
                                                (xaoEparamSymP(sym("e")) === null)
                                                  ? (
                                                    al_truthy(xaoFnHdrValidP([sym("f"), sym("!e")]))
                                                      ? (
                                                        al_equal(xaoFnHdrName([sym("f"), sym("!e")]), sym("f"))
                                                          ? (
                                                            (xaoFnHdrTparams([sym("f"), sym("!e")]) === null)
                                                              ? (
                                                                al_equal(xaoFnHdrEparams([sym("f"), sym("!e")]), [sym("!e")])
                                                                  ? (
                                                                    al_truthy(xaoFnHdrValidP([sym("f"), sym("a"), sym("b"), sym("!e1"), sym("!e2")]))
                                                                      ? (
                                                                        al_equal(xaoFnHdrTparams([sym("f"), sym("a"), sym("b"), sym("!e1"), sym("!e2")]), [sym("a"), sym("b")])
                                                                          ? (
                                                                            al_equal(xaoFnHdrEparams([sym("f"), sym("a"), sym("b"), sym("!e1"), sym("!e2")]), [sym("!e1"), sym("!e2")])
                                                                              ? (
                                                                                (xaoFnHdrValidP([sym("f"), sym("a"), sym("a")]) === null)
                                                                                  ? (
                                                                                    (xaoFnHdrValidP([sym("f"), sym("a"), sym("a")]) === null)
                                                                                      ? (
                                                                                        (xaoFnHdrValidP([sym("f"), sym("!e"), sym("!e")]) === null)
                                                                                          ? (
                                                                                            (xaoFnHdrValidP([sym("f"), sym("!e"), sym("!e")]) === null)
                                                                                              ? (
                                                                                                (xaoFnHdrValidP([sym("f"), sym("!io")]) === null)
                                                                                                  ? (
                                                                                                    (xaoFnHdrValidP([sym("f"), sym("!pure")]) === null)
                                                                                                      ? (
                                                                                                        (xaoFnHdrValidP([sym("f"), sym("!vec")]) === null)
                                                                                                          ? (
                                                                                                            (xaoFnHdrValidP([sym("f"), sym("!")]) === null)
                                                                                                              ? (
                                                                                                                al_truthy(xaoTypeHdrValidP(sym("box")))
                                                                                                                  ? (
                                                                                                                    al_truthy(xaoTypeHdrValidP([sym("box"), sym("a")]))
                                                                                                                      ? (
                                                                                                                        al_truthy(xaoTypeHdrValidP([sym("box"), sym("!e")]))
                                                                                                                          ? (
                                                                                                                            al_truthy(xaoTypeHdrValidP([sym("box"), sym("a"), sym("!e")]))
                                                                                                                              ? (
                                                                                                                                (xaoTypeHdrValidP([sym("box"), sym("!io")]) === null)
                                                                                                                                  ? (
                                                                                                                                    (xaoTypeHdrValidP([sym("box"), sym("!vec")]) === null)
                                                                                                                                      ? (
                                                                                                                                        (xaoTypeHdrValidP([sym("box"), sym("a"), sym("a")]) === null)
                                                                                                                                          ? (
                                                                                                                                            (xaoTypeHdrValidP([sym("box")]) === null)
                                                                                                                                              ? (
                                                                                                                                                al_truthy(xaoTypeExprPWithEff([sym("fn"), [sym("i64")], sym("i64"), null], null, null, null))
                                                                                                                                                  ? (
                                                                                                                                                    al_truthy(xaoTypeExprPWithEff([sym("fn"), [sym("i64")], sym("i64"), sym("!pure")], null, null, null))
                                                                                                                                                      ? (
                                                                                                                                                        al_truthy(xaoTypeExprPWithEff([sym("fn"), [sym("i64")], sym("i64"), sym("!io")], null, null, null))
                                                                                                                                                          ? (
                                                                                                                                                            al_truthy(xaoTypeExprPWithEff(
                                                                                                                                                              [sym("fn"), [sym("i64")], sym("i64"), [sym("!io"), sym("!fs-ro")]],
                                                                                                                                                              null,
                                                                                                                                                              null,
                                                                                                                                                              null
                                                                                                                                                            ))
                                                                                                                                                              ? (
                                                                                                                                                                al_truthy(xaoTypeExprPWithEff([sym("fn"), [sym("a")], sym("a"), sym("!e")], tpA, epE, null))
                                                                                                                                                                  ? (
                                                                                                                                                                    al_truthy(xaoTypeExprPWithEff([sym("fn"), [sym("a")], sym("a"), [sym("!io"), sym("!e")]], tpA, epE, null))
                                                                                                                                                                      ? (
                                                                                                                                                                        (xaoTypeExprPWithEff([sym("fn"), [sym("i64")], sym("i64"), sym("!e")], null, null, true) === null)
                                                                                                                                                                          ? (
                                                                                                                                                                            (xaoTypeExprPWithEff(
                                                                                                                                                                              [sym("fn"), [sym("i64")], sym("i64"), [sym("!io"), sym("!e")]],
                                                                                                                                                                              null,
                                                                                                                                                                              null,
                                                                                                                                                                              true
                                                                                                                                                                            ) === null)
                                                                                                                                                                              ? (
                                                                                                                                                                                (xaoTypeExprPWithEff(
                                                                                                                                                                                  [sym("fn"), [sym("i64")], sym("i64"), [sym("!pure"), sym("!io")]],
                                                                                                                                                                                  null,
                                                                                                                                                                                  epE,
                                                                                                                                                                                  true
                                                                                                                                                                                ) === null)
                                                                                                                                                                                  ? (
                                                                                                                                                                                    (xaoTypeExprPWithEff([sym("fn"), [sym("i64")], sym("i64"), sym("!vec")], null, epE, true) === null)
                                                                                                                                                                                      ? (
                                                                                                                                                                                        (xaoTypeExprPWithEff([sym("fn"), [sym("i64")], sym("i64"), sym("foo")], null, epE, true) === null)
                                                                                                                                                                                          ? (
                                                                                                                                                                                            al_truthy(xaoValidCapSpecWithP(sym("!e"), epE))
                                                                                                                                                                                              ? (
                                                                                                                                                                                                al_truthy(xaoValidCapSpecWithP([sym("!io"), sym("!e")], epE))
                                                                                                                                                                                                  ? (
                                                                                                                                                                                                    al_bool((xaoValidCapSpecWithP(sym("!e"), null) === null)) &&
                                                                                                                                                                                                    (
                                                                                                                                                                                                      al_equal(xaoSplitRetRefinementWithEff([sym("fn"), [sym("i64")], sym("i64"), sym("!e")], null, epE), cons([sym("fn"), [sym("i64")], sym("i64"), sym("!e")], null)) &&
                                                                                                                                                                                                      (
                                                                                                                                                                                                        al_equal(xaoSplitRetRefinementWithEff(
                                                                                                                                                                                                          [[sym("fn"), [sym("i64")], sym("i64"), sym("!e")], [sym("not"), [sym("null"), sym("result")]]],
                                                                                                                                                                                                          null,
                                                                                                                                                                                                          epE
                                                                                                                                                                                                        ), cons([sym("fn"), [sym("i64")], sym("i64"), sym("!e")], [sym("not"), [sym("null"), sym("result")]])) &&
                                                                                                                                                                                                        al_equal(xaoSplitRetRefinementWithEff(
                                                                                                                                                                                                          [sym("option"), [sym("fn"), [sym("i64")], sym("i64"), sym("!e")]],
                                                                                                                                                                                                          null,
                                                                                                                                                                                                          epE
                                                                                                                                                                                                        ), cons([sym("option"), [sym("fn"), [sym("i64")], sym("i64"), sym("!e")]], null))
                                                                                                                                                                                                      )
                                                                                                                                                                                                    )
                                                                                                                                                                                                  )
                                                                                                                                                                                                  : null
                                                                                                                                                                                              )
                                                                                                                                                                                              : null
                                                                                                                                                                                          )
                                                                                                                                                                                          : null
                                                                                                                                                                                      )
                                                                                                                                                                                      : null
                                                                                                                                                                                  )
                                                                                                                                                                                  : null
                                                                                                                                                                              )
                                                                                                                                                                              : null
                                                                                                                                                                          )
                                                                                                                                                                          : null
                                                                                                                                                                      )
                                                                                                                                                                      : null
                                                                                                                                                                  )
                                                                                                                                                                  : null
                                                                                                                                                              )
                                                                                                                                                              : null
                                                                                                                                                          )
                                                                                                                                                          : null
                                                                                                                                                      )
                                                                                                                                                      : null
                                                                                                                                                  )
                                                                                                                                                  : null
                                                                                                                                              )
                                                                                                                                              : null
                                                                                                                                          )
                                                                                                                                          : null
                                                                                                                                      )
                                                                                                                                      : null
                                                                                                                                  )
                                                                                                                                  : null
                                                                                                                              )
                                                                                                                              : null
                                                                                                                          )
                                                                                                                          : null
                                                                                                                      )
                                                                                                                      : null
                                                                                                                  )
                                                                                                                  : null
                                                                                                              )
                                                                                                              : null
                                                                                                          )
                                                                                                          : null
                                                                                                      )
                                                                                                      : null
                                                                                                  )
                                                                                                  : null
                                                                                              )
                                                                                              : null
                                                                                          )
                                                                                          : null
                                                                                      )
                                                                                      : null
                                                                                  )
                                                                                  : null
                                                                              )
                                                                              : null
                                                                          )
                                                                          : null
                                                                      )
                                                                      : null
                                                                  )
                                                                  : null
                                                              )
                                                              : null
                                                          )
                                                          : null
                                                      )
                                                      : null
                                                  )
                                                  : null
                                              )
                                              : null
                                          )
                                          : null
                                      )
                                      : null
                                  )
                                  : null
                              )
                              : null
                          )
                          : null
                      )
                      : null
                  )
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
  const effSrc = ("(def (apply1 !e) ((f (fn (i64) i64 !e)) (n i64)) -> i64 !e (funcall f (fx+ n 0)))\n" + "(def- (apply2 a !e) ((f (fn (a) a !e)) (x a) (n i64)) -> a (!io !e) (print (fx+ n 0)) (funcall f x))\n" + "(defun (make-fn !e) ((f (fn (i64) i64 !e)) (n i64)) -> (fn (i64) i64 !e) (lambda ((x i64)) -> i64 (funcall f (fx+ n 0))))\n" + "(def (bad-cap !io) ((n i64)) -> i64 (fx+ n 0))\n" + "(def (bad-dup !e !e) ((n i64)) -> i64 (fx+ n 0))\n");
  const effExp = [
    [
      sym("def"),
      [sym("apply1"), sym("!e")],
      [[sym("f"), [sym("fn"), [sym("i64")], sym("i64"), sym("!e")]], [sym("n"), sym("i64")]],
      sym("->"),
      sym("i64"),
      sym("!e"),
      [sym("funcall"), sym("f"), sym("n")]
    ],
    [
      sym("def-"),
      [sym("apply2"), sym("a"), sym("!e")],
      [
        [sym("f"), [sym("fn"), [sym("a")], sym("a"), sym("!e")]],
        [sym("x"), sym("a")],
        [sym("n"), sym("i64")]
      ],
      sym("->"),
      sym("a"),
      [sym("!io"), sym("!e")],
      [sym("print"), [sym("fx+"), sym("n"), 0n]],
      [sym("funcall"), sym("f"), sym("x")]
    ],
    [
      sym("defun"),
      [sym("make-fn"), sym("!e")],
      [[sym("f"), [sym("fn"), [sym("i64")], sym("i64"), sym("!e")]], [sym("n"), sym("i64")]],
      sym("->"),
      [sym("fn"), [sym("i64")], sym("i64"), sym("!e")],
      [
        sym("lambda"),
        [[sym("x"), sym("i64")]],
        sym("->"),
        sym("i64"),
        [sym("funcall"), sym("f"), sym("n")]
      ]
    ],
    [
      sym("def"),
      [sym("bad-cap"), sym("!io")],
      [[sym("n"), sym("i64")]],
      sym("->"),
      sym("i64"),
      [sym("fx+"), sym("n"), 0n]
    ],
    [
      sym("def"),
      [sym("bad-dup"), sym("!e"), sym("!e")],
      [[sym("n"), sym("i64")]],
      sym("->"),
      sym("i64"),
      [sym("fx+"), sym("n"), 0n]
    ]
  ];
  const effProgOk = xaoStCheckProg("t7-effect-poly-prog", effSrc, effExp, laws);
  const effImpForms = tail(xaoParseProgram("(def (poly-e !e) ((x i64)) -> i64 !e (+ x 1))\n(def (pure-a a) ((x a)) -> a x)\n"));
  const effImpMap = xaoFindImpureDefuns(effImpForms);
  const effCertP = xaoParseProgram("(def (poly-lean !e) ((n i64)) -> i64 !e (fx+ n 0))");
  const effExtraOk = (
    effImpMap.has(sym("poly-e"))
      ? (
        (!effImpMap.has(sym("pure-a")))
          ? (
            al_truthy(head(effCertP))
              ? (
                al_truthy((() => {
                  const [of_, _sv, cr] = xaoOptimizeProgramCertEx(tail(effCertP), laws, 4n, 250n, true);
                  return (
                    al_equal(of_, [
                      [
                        sym("def"),
                        [sym("poly-lean"), sym("!e")],
                        [[sym("n"), sym("i64")]],
                        sym("->"),
                        sym("i64"),
                        sym("!e"),
                        sym("n")
                      ]
                    ])
                      ? xaoStrContainsP(xaoEmitLeanProofText(cr, laws), "theorem opt_poly_lean_sound")
                      : null
                  );
                })())
                  ? (
                    al_bool((!(head(xaoParseProgram("(def (f !e) ((x i64)) -> i64 !e (->> x (+ 1)))")) === null))) &&
                    al_bool((head(xaoParseProgram("(def (f !e) ((x i64)) -> i64 !e (->>))")) === null))
                  )
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
  const r4 = xaoStReport("t7-effect-fn-and-poly-headers", (al_truthy(effHdrOk) ? (al_truthy(effProgOk) ? effExtraOk : null) : null), "3-arg fn effects, !e headers, cap clauses, impurity, Lean certs, and type-header !e validation verified");
  return r4;
}

/** t7 part 5: future / (future T) and (tuple T1 ...) types. */
/** @caps (!io !fs !try) */
export function xaoStT7FutureTuple(laws: unknown, tmpDir: unknown): unknown {
  const ftTypesOk = (
    al_truthy(xaoBuiltinTypeCtorP("future"))
      ? (
        al_truthy(xaoBuiltinTypeCtorP("tuple"))
          ? (
            al_truthy(xaoKnownFieldTypeP(sym("future")))
              ? (
                al_truthy(xaoTypeExprPWith(sym("future"), null, null))
                  ? (
                    al_truthy(xaoTypeExprPWith([sym("future"), sym("i64")], null, null))
                      ? (
                        al_truthy(xaoTypeExprPWith([sym("future"), [sym("list"), sym("i64")]], null, null))
                          ? (
                            (xaoTypeExprPWith([sym("future")], null, true) === null)
                              ? (
                                (xaoTypeExprPWith([sym("future"), sym("i64"), sym("str")], null, true) === null)
                                  ? (
                                    (xaoTypeExprPWith([sym("future"), sym("!vec")], null, true) === null)
                                      ? (
                                        (xaoTypeExprPWith([sym("future"), [sym("!vec"), sym("i64")]], null, true) === null)
                                          ? (
                                            al_truthy(xaoTypeExprPWith([sym("tuple"), sym("i64")], null, null))
                                              ? (
                                                al_truthy(xaoTypeExprPWith([sym("tuple"), sym("i64"), sym("str"), sym("bool")], null, null))
                                                  ? (
                                                    al_truthy(xaoTypeExprPWith([sym("tuple"), [sym("?"), sym("i64")], [sym("future"), sym("str")]], null, null))
                                                      ? (
                                                        al_bool((xaoTypeExprPWith(sym("tuple"), null, true) === null)) &&
                                                        (
                                                          al_bool((xaoTypeExprPWith([sym("tuple")], null, true) === null)) &&
                                                          (
                                                            al_bool((xaoTypeExprPWith([sym("tuple"), sym("!vec")], null, true) === null)) &&
                                                            (
                                                              al_bool((xaoTypeExprPWith([sym("tuple"), sym("i64"), [sym("!vec"), sym("i64")]], null, true) === null)) &&
                                                              (
                                                                al_equal(xaoSplitRetRefinementWith([sym("future"), [sym("list"), sym("i64")]], null), cons([sym("future"), [sym("list"), sym("i64")]], null)) &&
                                                                (
                                                                  al_equal(xaoSplitRetRefinementWith([sym("future"), [sym("not"), [sym("null"), sym("result")]]], null), cons(sym("future"), [sym("not"), [sym("null"), sym("result")]])) &&
                                                                  (
                                                                    al_equal(xaoSplitRetRefinementWith(
                                                                      [[sym("future"), sym("i64")], [sym("not"), [sym("null"), sym("result")]]],
                                                                      null
                                                                    ), cons([sym("future"), sym("i64")], [sym("not"), [sym("null"), sym("result")]])) &&
                                                                    (
                                                                      al_equal(xaoSplitRetRefinementWith([sym("tuple"), [sym("list"), sym("i64")]], null), cons([sym("tuple"), [sym("list"), sym("i64")]], null)) &&
                                                                      (
                                                                        al_equal(xaoSplitRetRefinementWith(
                                                                          [[sym("tuple"), sym("i64"), sym("str")], [sym("not"), [sym("null"), sym("result")]]],
                                                                          null
                                                                        ), cons([sym("tuple"), sym("i64"), sym("str")], [sym("not"), [sym("null"), sym("result")]])) &&
                                                                        (
                                                                          al_bool((xaoUserStructRetP(sym("future")) === null)) &&
                                                                          (
                                                                            al_bool((xaoUserStructRetP([sym("future"), sym("i64")]) === null)) &&
                                                                            (
                                                                              al_bool((xaoUserStructRetP([sym("tuple"), sym("i64"), sym("str")]) === null)) &&
                                                                              (
                                                                                al_bool((xaoPureExprP([sym("future"), [sym("+"), 1n, 2n]]) === null)) &&
                                                                                (
                                                                                  al_bool((xaoPureExprP([sym("spawn-future"), [sym("+"), 1n, 2n]]) === null)) &&
                                                                                  al_bool((xaoPureExprP([sym("force"), sym("f")]) === null))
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
                                                      : null
                                                  )
                                                  : null
                                              )
                                              : null
                                          )
                                          : null
                                      )
                                      : null
                                  )
                                  : null
                              )
                              : null
                          )
                          : null
                      )
                      : null
                  )
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
  const ftSrc = ("(def f1 ((n i64)) -> (future i64) (future (fx+ n 0)))\n" + "(def f2 ((n i64)) -> future (future (fx* n 1)))\n" + "(def f3 ((n i64) (t1 (tuple i64 str))) -> (tuple i64 str) (vec (fx+ n 0) \"x\"))\n" + "(def f4 ((n i64)) -> ((tuple i64 i64) (not (null result))) (vec (fx+ n 0) (fx* n 1)))\n");
  const ftExp = [
    [
      sym("def"),
      sym("f1"),
      [[sym("n"), sym("i64")]],
      sym("->"),
      [sym("future"), sym("i64")],
      [sym("future"), sym("n")]
    ],
    [
      sym("def"),
      sym("f2"),
      [[sym("n"), sym("i64")]],
      sym("->"),
      sym("future"),
      [sym("future"), sym("n")]
    ],
    [
      sym("def"),
      sym("f3"),
      [[sym("n"), sym("i64")], [sym("t1"), [sym("tuple"), sym("i64"), sym("str")]]],
      sym("->"),
      [sym("tuple"), sym("i64"), sym("str")],
      [sym("vec"), sym("n"), "x"]
    ],
    [
      sym("def"),
      sym("f4"),
      [[sym("n"), sym("i64")]],
      sym("->"),
      [[sym("tuple"), sym("i64"), sym("i64")], [sym("not"), [sym("null"), sym("result")]]],
      [sym("vec"), sym("n"), sym("n")]
    ]
  ];
  const ftProgOk = xaoStCheckProg("t7-future-tuple-prog", ftSrc, ftExp, laws);
  const r5 = xaoStReport("t7-future-and-tuple-types", (al_truthy(ftTypesOk) ? ftProgOk : null), "future, (future T), and (tuple T1 ...) validated, preserved, refined, and optimized");
  return r5;
}

/**
 * t7 part 6: audit regressions H-1 (empty symbol headers), M-1 (undeclared !e fails closed) and L-1
 * ((struct !vec/!e/||)).
 */
/** @caps (!io !fs !try) */
export function xaoStT7AuditRegressions(laws: unknown, tmpDir: unknown, epE: unknown): unknown {
  const emptySym = stringToSymbol("");
  const h1Ok = (
    (xaoFnHdrValidP([sym("f"), emptySym]) === null)
      ? (
        (xaoFnHdrValidP(emptySym) === null)
          ? (
            (xaoFnHdrValidP([emptySym, sym("a")]) === null)
              ? (
                (xaoTypeHdrValidP(emptySym) === null)
                  ? (
                    (xaoTypeHdrValidP([sym("box"), emptySym]) === null)
                      ? (
                        (xaoTypeHdrValidP([emptySym, sym("a")]) === null)
                          ? (() => {
                            const pEmp = xaoParseProgram("(def (f ||) ((x i64)) -> i64 (fx+ x 0))\n(def || ((x i64)) -> i64 (fx+ x 0))\n");
                            return (
                              al_truthy(head(pEmp))
                                ? (() => {
                                  const [of_, _sv, _cr] = xaoOptimizeProgramGuarded(tail(pEmp), laws, 4n, 250n, null, tmpDir);
                                  return al_equal(of_, tail(pEmp));
                                })()
                                : null
                            );
                          })()
                          : null
                      )
                      : null
                  )
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
  const m1Src = ("(def f1 () (car (cons 42 (lambda ((g (fn (i64) i64 !undeclared))) -> i64 1))))\n" + "(def f2 () (car (cons 42 (lambda ((x i64)) -> (fn (i64) i64 !undeclared) x))))\n" + "(def f3 () (if (lambda ((g (fn (i64) i64 !undeclared))) -> i64 1) 42 42))\n" + "(def f4 ((n i64)) -> i64 (bind ((g (fn (i64) i64 !undeclared))) (values 1) (fx+ n 0)))\n" + "(def (f5 !e) ((n i64)) -> i64 !e (bind ((g (fn (i64) i64 !undeclared))) (values 1) (fx+ n 0)))\n" + "(def (g-poly !e) ((n i64)) -> i64 !e (bind ((f (fn (i64) i64 !e))) (values (lambda ((x i64)) -> i64 (+ x 1))) (fx+ n 0)))\n" + "(def (h-poly !e) ((n i64)) -> (fn ((fn (i64) i64 !e)) i64 !e) (lambda ((f (fn (i64) i64 !e))) -> i64 (funcall f (fx+ n 0))))\n");
  const m1Exp = [
    [
      sym("def"),
      sym("f1"),
      null,
      [
        sym("car"),
        [
          sym("cons"),
          42n,
          [
            sym("lambda"),
            [[sym("g"), [sym("fn"), [sym("i64")], sym("i64"), sym("!undeclared")]]],
            sym("->"),
            sym("i64"),
            1n
          ]
        ]
      ]
    ],
    [
      sym("def"),
      sym("f2"),
      null,
      [
        sym("car"),
        [
          sym("cons"),
          42n,
          [
            sym("lambda"),
            [[sym("x"), sym("i64")]],
            sym("->"),
            [sym("fn"), [sym("i64")], sym("i64"), sym("!undeclared")],
            sym("x")
          ]
        ]
      ]
    ],
    [
      sym("def"),
      sym("f3"),
      null,
      [
        sym("if"),
        [
          sym("lambda"),
          [[sym("g"), [sym("fn"), [sym("i64")], sym("i64"), sym("!undeclared")]]],
          sym("->"),
          sym("i64"),
          1n
        ],
        42n,
        42n
      ]
    ],
    [
      sym("def"),
      sym("f4"),
      [[sym("n"), sym("i64")]],
      sym("->"),
      sym("i64"),
      [
        sym("bind"),
        [[sym("g"), [sym("fn"), [sym("i64")], sym("i64"), sym("!undeclared")]]],
        [sym("values"), 1n],
        [sym("fx+"), sym("n"), 0n]
      ]
    ],
    [
      sym("def"),
      [sym("f5"), sym("!e")],
      [[sym("n"), sym("i64")]],
      sym("->"),
      sym("i64"),
      sym("!e"),
      [
        sym("bind"),
        [[sym("g"), [sym("fn"), [sym("i64")], sym("i64"), sym("!undeclared")]]],
        [sym("values"), 1n],
        [sym("fx+"), sym("n"), 0n]
      ]
    ],
    [
      sym("def"),
      [sym("g-poly"), sym("!e")],
      [[sym("n"), sym("i64")]],
      sym("->"),
      sym("i64"),
      sym("!e"),
      [
        sym("bind"),
        [[sym("f"), [sym("fn"), [sym("i64")], sym("i64"), sym("!e")]]],
        [
          sym("values"),
          [sym("lambda"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), [sym("+"), sym("x"), 1n]]
        ],
        sym("n")
      ]
    ],
    [
      sym("def"),
      [sym("h-poly"), sym("!e")],
      [[sym("n"), sym("i64")]],
      sym("->"),
      [sym("fn"), [[sym("fn"), [sym("i64")], sym("i64"), sym("!e")]], sym("i64"), sym("!e")],
      [
        sym("lambda"),
        [[sym("f"), [sym("fn"), [sym("i64")], sym("i64"), sym("!e")]]],
        sym("->"),
        sym("i64"),
        [sym("funcall"), sym("f"), sym("n")]
      ]
    ]
  ];
  const m1Ok = (
    (xaoValidTypedBindersP([[sym("g"), [sym("fn"), [sym("i64")], sym("i64"), sym("!undeclared")]]]) === null)
      ? (
        al_truthy(xaoValidTypedBindersWithP([[sym("g"), [sym("fn"), [sym("i64")], sym("i64"), sym("!e")]]], epE))
          ? (
            (xaoValidLambdaFormP(
              [
                sym("lambda"),
                [[sym("x"), sym("i64")]],
                sym("->"),
                [sym("fn"), [sym("i64")], sym("i64"), sym("!undeclared")],
                sym("x")
              ]
            ) === null)
              ? (
                al_truthy(xaoValidLambdaFormWithP(
                  [
                    sym("lambda"),
                    [[sym("x"), sym("i64")]],
                    sym("->"),
                    [sym("fn"), [sym("i64")], sym("i64"), sym("!e")],
                    sym("x")
                  ],
                  epE
                ))
                  ? xaoStCheckProg("t7-m1-undeclared-eff-prog", m1Src, m1Exp, laws)
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
  const l1Ok = (
    al_truthy(xaoTypeExprPWith([sym("struct"), sym("foo")], null, null))
      ? (
        al_bool((xaoTypeExprPWith([sym("struct"), sym("!vec")], null, true) === null)) &&
        (
          al_bool((xaoTypeExprPWith([sym("struct"), sym("!e")], null, true) === null)) &&
          (
            al_bool((xaoTypeExprPWithEff([sym("struct"), sym("!e")], null, epE, true) === null)) &&
            al_bool((xaoTypeExprPWith([sym("struct"), emptySym], null, true) === null))
          )
        )
      )
      : null
  );
  const r6 = xaoStReport("t7-audit-regressions-h1-m1-l1", (al_truthy(h1Ok) ? (al_truthy(m1Ok) ? l1Ok : null) : null), (
    (al_truthy(h1Ok) && al_truthy(m1Ok) && al_truthy(l1Ok))
      ? "H-1 empty-sym headers, M-1 undeclared !e fail-closed + in-scope !e opt, and L-1 (struct !vec/!e/||) verified"
      : ("h1=" + al_str(h1Ok) + " m1=" + al_str(m1Ok) + " l1=" + al_str(l1Ok))
  ));
  return r6;
}

/**
 * Self-test assertion: guarded-optimize `src` (imports resolved under dir) and require the exact output forms with
 * rewritten == verified == rcnt.
 */
/** @caps (!io !fs-ro !try) */
export function xaoStCheckGuarded(name: unknown, src: unknown, expectedForms: unknown, rcnt: bigint, dir: unknown, laws: unknown): unknown {
  const pres = xaoParseProgram(src);
  if ((head(pres) === null)) {
    return xaoStReport(name, null, tail(pres));
  } else {
    const [oforms, sv, _cr] = xaoOptimizeProgramGuarded(tail(pres), laws, 4n, 250n, null, dir);
    return xaoStReport(name, (
      al_equal(oforms, expectedForms) &&
      (al_bool((al_at(sv, 1n) === rcnt)) && al_bool((al_at(sv, 2n) === rcnt)))
    ), (formatProgram(xaoFlDec(oforms)) + " rewritten=" + al_str(al_at(sv, 1n)) + " verified=" + al_str(al_at(sv, 2n))));
  }
}

/**
 * Self-test assertion: `src` comes back unchanged from the guarded optimizer in plain and Lean-cert mode, with
 * rewritten=0, verified=0 and no certificate records (so no Lean theorem can be emitted for it).
 */
/** @caps (!io !fs-ro !try) */
export function xaoStKeptGuarded(name: unknown, src: unknown, dir: unknown, laws: unknown): unknown {
  const pres = xaoParseProgram(src);
  if ((head(pres) === null)) {
    return xaoStReport(name, null, tail(pres));
  } else {
    const [of1, sv1, _c1] = xaoOptimizeProgramGuarded(tail(pres), laws, 4n, 250n, null, dir);
    const [of2, sv2, cr2] = xaoOptimizeProgramGuarded(tail(pres), laws, 4n, 250n, true, dir);
    return xaoStReport(name, (
      al_equal(of1, tail(pres)) &&
      (
        al_equal(of2, tail(pres)) &&
        (
          al_bool((al_at(sv1, 1n) === 0n)) &&
          (
            al_bool((al_at(sv1, 2n) === 0n)) &&
            (al_bool((al_at(sv2, 1n) === 0n)) && al_bool((cr2 === null)))
          )
        )
      )
    ), (formatProgram(xaoFlDec(of1)) + " rewritten=" + al_str(al_at(sv1, 1n))));
  }
}

/**
 * Self-test OPT-1..3: an optimized subform never lands where the compiler re-reads it as syntax (dynamic call head,
 * def header slot, guardless match/recv-match :when slot, cond catch-all test), while legal rewrites still happen.
 */
/** @caps (!io !fs-ro !try) */
export function xaoStTestSyntaxSlots(laws: unknown, tmpDir: unknown): unknown {
  return xaoAllPass(
    xaoStKeptGuardedList([
      cons("opt1-dyn-head-and", "(def f (and) ((if t and and) 10 20))"),
      cons("opt1-dyn-head-if", "(def f (if) ((if t if if) 10 20))"),
      cons("opt1-dyn-head-if-carcons", "(def f (if) ((car (cons if 0)) 10 20))"),
      cons("opt1-dyn-head-progn", "(def f (progn) ((if t progn progn) 10 20))"),
      cons("opt1-dyn-head-or", "(def f (or) ((if t or or) 10 20))"),
      cons("opt1-dyn-head-values", "(def f (values) ((if t values values) 10 20))"),
      cons("opt1-dyn-head-let", "(def f (let) ((if t let let) 10 20))"),
      cons("opt1-dyn-head-arrow-kw", "(def f (-> :when) (list ((if t -> ->) 1) ((if t :when :when) 2)))"),
      cons("opt1-dyn-head-plain-sym", "(def f (g) ((car (cons g 0)) 1 2))"),
      cons(
        "opt1-dyn-head-literals",
        "(def f (c) (list ((if t 5 5) 1) ((if t 1.5 1.5) 1) ((if c \"s\" \"s\") 1)))"
      ),
      cons("opt1-dyn-head-new-lambda", "(def f (c) (if c ((if t (lambda (x) x) 0) 1 2) 7))"),
      cons("opt1-dyn-head-carcons-lambda", "(def f (c) (if c ((car (cons (lambda (x) x) 0)) 1 2) 7))"),
      cons(
        "opt1-dyn-head-verbatim",
        "(def f (c (x i64) h) ((if c (fx+ x 0) h) 10 20)) (def g (c (x i64) h) ((if t (fx+ x 1) h) 1))"
      ),
      cons("opt1-dyn-head-lambda-body-kept", "(def f ((y i64)) ((lambda (x) (fx+ y 0)) 1))")
    ], tmpDir, laws),
    xaoStCheckGuarded("opt1-dyn-head-args-opt", "(def f (and (y i64)) ((if t and and) (fx+ y 0) 20))", [
      [
        sym("def"),
        sym("f"),
        [sym("and"), [sym("y"), sym("i64")]],
        [[sym("if"), true, sym("and"), sym("and")], sym("y"), 20n]
      ]
    ], 1n, tmpDir, laws),
    xaoStKeptGuardedList([
      cons(
        "opt2-hdr-requires",
        "(def requires (s) !io (print s) nil) (def f () !io (if t (requires \"SIDE_EFFECT_RAN\") (requires \"SIDE_EFFECT_RAN\")) 42)"
      ),
      cons("opt2-hdr-cap-call", "(def !io () (/ 1 0)) (def f () (if t (!io) (!io)) 42)"),
      cons("opt2-hdr-arrow-trap", "(def f (-> i64) (if t -> ->) (i64 (/ 1 0)) 42)"),
      cons("opt2-hdr-arrow-type", "(def f (-> i64 x) (if t -> ->) i64 x)"),
      cons("opt2-hdr-bang-sym", "(def f (!x) (if t !x !x) 42)"),
      cons("opt2-hdr-unknown-cap-list", "(def !foo (a) a) (def f () (if t (!foo 1) (!foo 1)) 42)"),
      cons(
        "opt2-hdr-after-ret-and-cap",
        "(def ensures (x) !io (print x) t) (def f () -> i64 !io (if t (ensures 1) (ensures 1)) 42)"
      ),
      cons(
        "opt2-hdr-after-contract",
        "(def decreases (x) x) (def f ((n i64)) (requires (> n 0)) (if t (decreases n) (decreases n)) n)"
      )
    ], tmpDir, laws),
    xaoStCheckGuarded("opt2-hdr-rest-still-opt", "(def requires (s) !io (print s) nil) (def f ((x i64)) !io (if t (requires \"S\") (requires \"S\")) (fx+ x 0))", [
      [sym("def"), sym("requires"), [sym("s")], sym("!io"), [sym("print"), sym("s")], null],
      [
        sym("def"),
        sym("f"),
        [[sym("x"), sym("i64")]],
        sym("!io"),
        [sym("if"), true, [sym("requires"), "S"], [sym("requires"), "S"]],
        sym("x")
      ]
    ], 1n, tmpDir, laws),
    xaoStKeptGuardedList([
      cons("opt2-hdr-single-form-kept", "(def f (->) (if t -> ->)) (def g (!x) (if t !x !x))"),
      cons("opt3-match-when", "(def f (:when) (match 1 (_ (if t :when :when) nil 42) (_ 99)))"),
      cons("opt3-match-when-2-forms", "(def f (:when) (match 1 (_ (if t :when :when) 42) (_ 99)))"),
      cons(
        "opt3-recv-match-when",
        "(def f (:when) !actors (recv-match (_ (if t :when :when) nil 42) (_ 99)))"
      )
    ], tmpDir, laws),
    xaoStCheckGuarded("opt3-match-rest-still-opt", "(def f (:when (x i64)) (match 1 (_ (if t :when :when) (fx+ x 0) 42)))", [
      [
        sym("def"),
        sym("f"),
        [sym(":when"), [sym("x"), sym("i64")]],
        [sym("match"), 1n, [sym("_"), [sym("if"), true, sym(":when"), sym(":when")], sym("x"), 42n]]
      ]
    ], 1n, tmpDir, laws),
    xaoStCheckGuarded("opt3-guarded-body-free", "(def f (:when (x i64)) (match 1 (_ :when t (if t :when :when) (fx+ x 0))))", [
      [
        sym("def"),
        sym("f"),
        [sym(":when"), [sym("x"), sym("i64")]],
        [sym("match"), 1n, [sym("_"), sym(":when"), true, sym(":when"), sym("x")]]
      ]
    ], 1n, tmpDir, laws),
    xaoStKeptGuardedList([
      cons("opt3-cond-else-test", "(def f (c) (cond ((if c else else) 1) (t 2)))"),
      cons("opt3-cond-otherwise-test", "(def f (c) (cond ((if c otherwise otherwise) 1) (t 2)))")
    ], tmpDir, laws),
    xaoStCheckGuarded("opt3-cond-test-still-opt", "(def f ((x i64)) (cond ((> (fx+ x 0) 0) 1) (t 2)))", [
      [
        sym("def"),
        sym("f"),
        [[sym("x"), sym("i64")]],
        [sym("cond"), [[sym(">"), sym("x"), 0n], 1n], [true, 2n]]
      ]
    ], 1n, tmpDir, laws)
  );
}

/**
 * Self-test OPT-4..9: strict mode and imported top-level macro calls fail closed (no Lean records), every quoted
 * clause is macro-scanned, the def guard is positional (unforgeable), and dotted qq/defmacro and macro-arg ->> parse.
 */
/** @caps (!io !fs !try) */
export function xaoStTestMacroGuard2(laws: unknown, tmpDir: unknown): unknown {
  const libd = xaoPathJoin(tmpDir, "o4lib");
  const _m1 = sysMkdir(libd);
  const _w1 = writeFile(xaoPathJoin(libd, "o4ext.aln"), "(module o4ext (export fx*) (def fx* (a b) 999))\n");
  const _w2 = writeFile(
    xaoPathJoin(tmpDir, "genmod.aln"),
    "(module genmod (defmacro gen-fx () '(def fx* (a b) 999)) (gen-fx))\n"
  );
  const _w3 = writeFile(
    xaoPathJoin(tmpDir, "o5gen.aln"),
    "(module o5gen (defmacro gen-fx () '(def fx* (a b) 999)) (gen-fx))\n"
  );
  const _w4 = writeFile(xaoPathJoin(tmpDir, "o5mid.aln"), "(module o5mid (import o5gen) (def helper () 1))\n");
  const _w5 = writeFile(
    xaoPathJoin(tmpDir, "o5mm.aln"),
    "(module o5mm (defmacro mk (n) (list 'defmacro n '(x) 'x)))\n"
  );
  const _w6 = writeFile(
    xaoPathJoin(tmpDir, "o9mq.aln"),
    "(module o9mq (export qi) (defmacro qi (x) (list 'quote x)))\n"
  );
  const o9Path = xaoPathJoin(tmpDir, "o9main.aln");
  const _w7 = writeFile(o9Path, "(import o9mq)\n(def main () (qi (->>)))\n");
  const o9bPath = xaoPathJoin(tmpDir, "o9miss.aln");
  const _w8 = writeFile(o9bPath, "(import o9nosuch)\n(def main () (foo (->>)))\n");
  const o4Src = "(defmacro gen-fx () (quote (def fx* (a b) 999))) (gen-fx) (def f ((x i64)) -> i64 (fx* x 8)) (def main () (f 42))";
  const o4P = xaoParseProgram(o4Src);
  const o4LeanOk = (
    al_truthy(head(o4P))
      ? (() => {
        const [_of, sv, cr] = xaoOptimizeProgramGuarded(tail(o4P), laws, 4n, 250n, true, tmpDir);
        const lean = xaoEmitLeanProofText(cr, laws);
        return (
          al_bool((al_at(sv, 0n) === 2n)) &&
          (
            al_bool((al_at(sv, 1n) === 0n)) &&
            (
              al_bool((al_at(sv, 2n) === 0n)) &&
              (
                al_bool((cr === null)) &&
                al_bool((!(al_truthy(xaoStrContainsP(lean, "theorem opt_f_sound")))))
              )
            )
          )
        );
      })()
      : null
  );
  const o4LibP = xaoParseProgram("(import o4ext) (def f ((x i64)) -> i64 (fx* x 8)) (def g ((y i64)) -> i64 (fx+ y 0))");
  const o4LibOk = (
    al_truthy(head(o4LibP))
      ? (() => {
        const [of_, sv, _cr] = xaoOptimizeProgramGuardedEx(tail(o4LibP), laws, 4n, 250n, null, tmpDir, [libd]);
        return (
          al_equal(of_, [
            [sym("import"), sym("o4ext")],
            [sym("def"), sym("f"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), [sym("fx*"), sym("x"), 8n]],
            [sym("def"), sym("g"), [[sym("y"), sym("i64")]], sym("->"), sym("i64"), sym("y")]
          ]) &&
          al_bool((al_at(sv, 1n) === 1n))
        );
      })()
      : null
  );
  const o9File = xaoParseProgramFile(o9Path, null);
  const o9Miss = xaoParseProgramFile(o9bPath, null);
  const bigSrc = ("(defmacro idm (x) x) (def __xao-kept (n) n) (def a (x) (idm x)) (def b1 (x) (__xao-kept 1000000000000000000000))" + " (def b2 (x) (__xao-kept -1)) (def b3 (x) (__xao-kept 99)) (def b4 (x) (__xao-kept 0))");
  return xaoAllPass(
    xaoStReport("opt4-strict-lean-honest", o4LeanOk, "top-level macro call: rewritten=0 verified=0, no opt_f_sound theorem"),
    xaoStKeptGuarded("opt4-strict-car", o4Src, tmpDir, laws),
    xaoStKeptGuardedList([
      cons(
        "opt4-strict-plus",
        "(defmacro gen-plus () (quote (def fx+ (a b) 999))) (gen-plus) (def f ((x i64)) -> i64 (fx+ x 0))"
      ),
      cons(
        "opt4-strict-fxmul",
        "(defmacro gen-fxmul () (quote (def fx* (a b) 999))) (gen-fxmul) (def f ((x i64)) -> i64 (fx* x 8))"
      ),
      cons(
        "opt4-strict-in-module",
        "(defmacro gen-fx () (quote (def fx* (a b) 999))) (module M (gen-fx)) (def f ((x i64)) -> i64 (fx* x 8))"
      ),
      cons("opt4-strict-toplevel-expr", "(print 1) (def f ((x i64)) -> i64 (fx+ x 0))"),
      cons(
        "opt4-unresolved-import",
        "(import o4nosuch) (def f ((x i64)) -> i64 (fx* x 8)) (def g ((y i64)) -> i64 (fx+ y 0))"
      )
    ], tmpDir, laws),
    xaoStReport("opt4-lib-dir-import-shadows", o4LibOk, "--lib-dir module exporting fx* keeps (fx* x 8), still rewrites (fx+ y 0)"),
    xaoStKeptGuardedList([
      cons(
        "opt5-ext-module-macro-call",
        "(import genmod) (def f ((x i64)) -> i64 (fx* x 8)) (def main () (f 42))"
      ),
      cons("opt5-transitive-ext-macro-call", "(import o5mid) (def f ((x i64)) -> i64 (fx* x 8))"),
      cons("opt5-ext-macro-generating-macro", "(import o5mm) (def f ((x i64)) -> i64 (fx* x 8))"),
      cons(
        "opt6-case-quote-clause",
        "(defmacro mym (x) (list (quote quote) x)) (def f (k) (case k (quote (mym (fx+ 1 2))) (else 0)))"
      ),
      cons(
        "opt6-cond-quote-clause",
        "(defmacro mym (x) (list (quote quote) x)) (def f (quote) (cond (quote (mym (fx+ 1 2))) (t 0)))"
      ),
      cons(
        "opt6-let-quote-binding",
        "(defmacro mym (x) (list (quote quote) x)) (def f () (let ((quote (mym (fx+ 1 2)))) quote))"
      )
    ], tmpDir, laws),
    xaoStCheckGuarded("opt6-other-defs-still-opt", "(defmacro mym (x) (list (quote quote) x)) (def f (k) (case k (quote (mym (fx+ 1 2))) (else 0))) (def g ((y i64)) -> i64 (fx+ y 0))", [
      [sym("defmacro"), sym("mym"), [sym("x")], [sym("list"), [sym("quote"), sym("quote")], sym("x")]],
      [
        sym("def"),
        sym("f"),
        [sym("k")],
        [sym("case"), sym("k"), [sym("quote"), [sym("mym"), [sym("fx+"), 1n, 2n]]], [sym("else"), 0n]]
      ],
      [sym("def"), sym("g"), [[sym("y"), sym("i64")]], sym("->"), sym("i64"), sym("y")]
    ], 1n, tmpDir, laws),
    xaoStKeptGuarded("opt7-kept-sentinel-swap", "(defmacro idm (x) x) (def __xao-kept (n) (+ n 100)) (module A (export f) (def f (x) (idm (+ x 1)))) (module B (export f) (def f (x) (__xao-kept 0))) (import B :as b) (def main () (b/f 5))", tmpDir, laws),
    xaoStKeptGuarded("opt7-kept-sentinel-bigint-neg", bigSrc, tmpDir, laws),
    xaoStCheckGuarded("opt7-positional-restore", "(defmacro idm (x) x) (module A (export f g) (def f (x) (idm (+ x 1))) (def g ((y i64)) -> i64 (fx+ y 0))) (module B (export f) (def f (x) (idm x)) (def h ((z i64)) -> i64 (fx* z 1)))", [
      [sym("defmacro"), sym("idm"), [sym("x")], sym("x")],
      [
        sym("module"),
        sym("a"),
        [sym("export"), sym("f"), sym("g")],
        [sym("def"), sym("f"), [sym("x")], [sym("idm"), [sym("+"), sym("x"), 1n]]],
        [sym("def"), sym("g"), [[sym("y"), sym("i64")]], sym("->"), sym("i64"), sym("y")]
      ],
      [
        sym("module"),
        sym("b"),
        [sym("export"), sym("f")],
        [sym("def"), sym("f"), [sym("x")], [sym("idm"), sym("x")]],
        [sym("def"), sym("h"), [[sym("z"), sym("i64")]], sym("->"), sym("i64"), sym("z")]
      ]
    ], 2n, tmpDir, laws),
    xaoStKeptGuardedList([
      cons(
        "opt8-dotted-qq",
        "(def f (x) `(,x . 1)) (def g (x) `((,x . 1) (2 . ,x) . 3)) (def h (x) `(a ,@x . 3))"
      ),
      cons(
        "opt8-nested-dotted-qq",
        "(def f (x) `(a (quasiquote (b . (unquote (c . d)))))) (def g (x) `(1 . #(2 ,x)))"
      ),
      cons(
        "opt8-defmacro-dotted-rest",
        "(defmacro mylist (a . rest) `(list ,a ,@rest)) (def main () (mylist 1 2 3))"
      )
    ], tmpDir, laws),
    xaoStReport("opt8-improper-still-rejected", (
      al_bool((head(xaoParseProgram("(def f (x) `(a ,(b . c)))")) === null)) &&
      (
        al_bool((head(xaoParseProgram("(def f () (quote a . 1.5))")) === null)) &&
        (
          al_bool((head(xaoParseProgram("(def f () `(a (unquote b . 1.5)))")) === null)) &&
          (
            al_bool((head(xaoParseProgram("(defmacro m (a . 1.5) a) (def main () 1)")) === null)) &&
            (
              al_bool((head(xaoParseProgram("(defmacro m (a) a . 1.5) (def main () 1)")) === null)) &&
              (
                al_bool((head(xaoParseProgram("(def f (x) `(a ,@(list . x)))")) === null)) &&
                (
                  al_bool((head(xaoParseProgram("(defmacro m (a . 5) a)")) === null)) &&
                  (
                    al_bool((head(xaoParseProgram("(def f (a . rest) a)")) === null)) &&
                    (
                      al_bool((head(xaoParseProgram("(def f (x) `(a (unquote . x)))")) === null)) &&
                      (
                        al_bool((head(xaoParseProgram("(def f (x) (quasiquote . x))")) === null)) &&
                        (
                          al_bool((head(xaoParseProgram("quote (a . b)")) === null)) &&
                          al_bool((head(xaoParseProgram("quasiquote (def f (x) (a . b))")) === null))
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
    ), "unquoted dotted code, bad rest params, malformed (un)quasiquote and a bare top-level quote prefix rejected"),
    xaoStKeptGuarded("opt9-thread-in-macro-arg", "(defmacro quote-it (x) (list (quote quote) x)) (def main () (quote-it (->>)))", tmpDir, laws),
    xaoStKeptGuarded("opt9-thread-macro-in-step-args", "(defmacro qi (x &rest r) (list (quote quote) x)) (def f (x) (->> x (list (qi (->>))))) (def g () (->> (qi (->>)) (list)))", tmpDir, laws),
    xaoStReport("opt9-thread-macro-step-head-is-code", al_bool((head(xaoParseProgram("(defmacro qi (x y) (list (quote quote) x)) (def f (x) (->> x (qi (->>))))")) === null)), "a ->> step head is never macro-expanded by the compiler, so its arguments are checked like the compiler does"),
    xaoStKeptGuarded("opt9-thread-in-module-macro", "(module mm (export qi) (defmacro qi (x) (list (quote quote) x))) (def f () (mm/qi (->>)))", tmpDir, laws),
    xaoStReport("opt9-thread-outside-macro-rejected", (
      al_bool((head(xaoParseProgram("(def g (x) x) (def f () (g (->>)))")) === null)) &&
      al_bool((head(xaoParseProgram("(defmacro qi (x) x) (def f () (list (->>) (qi 1)))")) === null))
    ), "malformed ->> in ordinary code still rejected"),
    xaoStReport("opt9-cli-imported-macro-and-fail-closed", (
      al_truthy(head(o9File))
        ? (
          al_truthy(head(o9Miss))
            ? (() => {
              const [of_, _sv, _cr] = xaoOptimizeProgramGuardedRes(al_at(tail(o9Miss), 0n), laws, 4n, 250n, null, al_at(tail(o9Miss), 1n));
              return al_equal(of_, al_at(tail(o9Miss), 0n));
            })()
            : null
        )
        : null
    ), "imported macro args and unknown-head args under an unresolved import are not ->>-checked; unresolved stays verbatim"),
    xaoStReport("opt9-fail-closed-still-checks-code", (
      (head(xaoParseProgram("(import o9nosuch) (def f () (->>))")) === null)
        ? (
          (head(xaoParseProgram("(mystery 1) (def f (c) (if c (->>) 0))")) === null)
            ? head(xaoParseProgram("(mystery 1) (def f (c) (if c (foo (->>)) 0))"))
            : null
        )
        : null
    ), "under fail-closed guards ->> is still validated outside possible macro calls")
  );
}

/**
 * Self-test red-team round: a user macro named `type` is a top-level macro call, single-form bodies never become
 * contracts, literal lambdas never move, dotted data in macro args/case keys/patterns parses, bound `t` steps and
 * reverted custom-law rewrites keep honest stats.
 */
/** @caps (!io !fs !try) */
export function xaoStTestRedteamFixes(laws: unknown, tmpDir: unknown): unknown {
  const _w1 = writeFile(
    xaoPathJoin(tmpDir, "o10typ.aln"),
    ("(module o10typ (export helper) (def helper () 1))\n" + "(defmacro type (a b) (quote (def fx* (a b) 999)))\n(type foo bar)\n")
  );
  const _w2 = writeFile(
    xaoPathJoin(tmpDir, "o11mq.aln"),
    "(module o11mq (export cp) (defmacro cp (p) (list 'quote (car p))))\n"
  );
  const o11Path = xaoPathJoin(tmpDir, "o11main.aln");
  const _w3 = writeFile(o11Path, "(import o11mq)\n(def main () (cp (1 . 2)))\n");
  const o11 = xaoParseProgramFile(o11Path, null);
  const cl = xaoParseLawForms(
    [
      [sym("law"), sym("to-else"), [sym("x")], [sym("cons"), sym("x"), 1n], sym("else")],
      [sym("law"), sym("to-when"), [sym("x")], [sym("cons"), sym("x"), 2n], sym(":when")]
    ]
  );
  const claws = (al_truthy(head(cl)) ? xaoAppendFast(laws, tail(cl)) : laws);
  const csP = xaoParseProgram(("(def f ((x i64)) -> i64 (cond ((cons 0 1) (fx+ x 0)) (t 2)))\n" + "(def g ((x i64)) -> i64 (match 1 (_ (cons 0 2) (fx+ x 0) 42) (_ 99)))\n"));
  const csOk = (
    al_truthy(head(cl))
      ? (
        al_truthy(head(csP))
          ? (() => {
            const [of_, sv, _cr] = xaoOptimizeProgramGuarded(tail(csP), claws, 4n, 250n, null, tmpDir);
            return (
              al_equal(of_, [
                [
                  sym("def"),
                  sym("f"),
                  [[sym("x"), sym("i64")]],
                  sym("->"),
                  sym("i64"),
                  [sym("cond"), [[sym("cons"), 0n, 1n], sym("x")], [true, 2n]]
                ],
                [
                  sym("def"),
                  sym("g"),
                  [[sym("x"), sym("i64")]],
                  sym("->"),
                  sym("i64"),
                  [sym("match"), 1n, [sym("_"), [sym("cons"), 0n, 2n], sym("x"), 42n], [sym("_"), 99n]]
                ]
              ]) &&
              (
                al_bool((al_at(sv, 1n) === 2n)) &&
                (al_bool((al_at(sv, 2n) === 2n)) && al_bool((al_at(sv, 5n) === 0n)))
              )
            );
          })()
          : null
      )
      : null
  );
  return xaoAllPass(
    xaoStKeptGuardedList([
      cons(
        "rev1-type-macro-local",
        "(defmacro type (x) (quote (def fx* (a b) 999))) (type foo) (def f ((x i64)) -> i64 (fx* x 8)) (def main () (f 42))"
      ),
      cons(
        "rev1-type-macro-imported",
        "(import o10typ) (def f ((x i64)) -> i64 (fx* x 8)) (def main () (f 42))"
      )
    ], tmpDir, laws),
    xaoStKeptGuarded("rev1-type-macro-generates-macro", "(defmacro type (a b) (list (sym (cat \"def\" \"macro\")) (quote mym) (quote (x)) (quote (list (quote quote) x)))) (type foo bar) (def f () (mym (fx+ 1 2))) (def g () (mym (->>)))", tmpDir, laws),
    xaoStKeptGuarded("rev2-single-form-contract-in-module", "(def ensures (x) (+ x 1000)) (module M (export f) (def ensures (x) (+ x 1)) (def f (x) (if t (ensures x) (ensures x)))) (import M :as m) (def main () (m/f 5))", tmpDir, laws),
    xaoStKeptGuarded("rev2-single-form-requires-decreases", "(def requires (x) x) (def decreases (x) x) (def f ((x i64)) (if t (requires x) (requires x))) (def g ((x i64)) (requires (> x 0)) (if t (decreases x) (decreases x)))", tmpDir, laws),
    xaoStKeptGuardedList([
      cons(
        "rev3-lambda-typed-let",
        "(def f (c) (if c (let (((g (fn (i64) i64)) (if t (lambda (x y) x) (lambda (x y) x)))) (g 1)) 7))"
      ),
      cons(
        "rev3-lambda-ho-arg",
        "(def apply1 ((g (fn (i64) i64))) -> i64 (g 1)) (def f (c) (if c (apply1 (if t (lambda (x y) x) (lambda (x y) x))) 7))"
      )
    ], tmpDir, laws),
    xaoStKeptGuarded("rev3-lambda-pmap-xa-try", "(def f (c) (if c (pmap (if t (lambda (x y) x) (lambda (x y) x)) (list 1 2)) 7)) (def g () !try (xa-try (if t (lambda () 1) (lambda () 1))))", tmpDir, laws),
    xaoStCheckGuarded("rev3-lambda-unmoved-still-opt", "(def f ((y i64)) (list (lambda (x) x) (fx+ y 0)))", [
      [
        sym("def"),
        sym("f"),
        [[sym("y"), sym("i64")]],
        [sym("list"), [sym("lambda"), [sym("x")], sym("x")], sym("y")]
      ]
    ], 1n, tmpDir, laws),
    xaoStKeptGuardedList([
      cons(
        "rev4-dotted-macro-arg",
        "(defmacro car-of-pair (p) (list (quote quote) (car p))) (def main () (car-of-pair (1 . 2)))"
      ),
      cons(
        "rev4-dotted-toplevel-macro-arg",
        "(defmacro mk-def (spec) (list (quote def) (car spec) nil (cdr spec))) (mk-def (foo . 42)) (def main () (foo))"
      )
    ], tmpDir, laws),
    xaoStKeptGuarded("rev4-dotted-case-key-and-pattern", "(def f () (case (quote (1 . 2)) (((1 . 2)) 42) (else 0))) (def g (x) (match x ((quote (1 . 2)) 42) (_ 0))) (def h () !actors (recv-match ((quote (1 . 2)) 42) ((:after 5) 0)))", tmpDir, laws),
    xaoStReport("rev4-dotted-code-still-rejected", (
      al_bool((head(xaoParseProgram("(def f (x) `(1 . #(2 ,(a . b))))")) === null)) &&
      (
        al_bool((head(xaoParseProgram("(def f () (case 1 (1 (a . b)) (else 0)))")) === null)) &&
        (
          al_bool((head(xaoParseProgram("(def f (x) (match x (_ (a . b))))")) === null)) &&
          (
            al_bool((head(xaoParseProgram("(def f () !actors (recv-match ((:after (a . b)) 0)))")) === null)) &&
            (
              al_bool((head(xaoParseProgram("(def g (x) x) (def main () (g (1 . 2)))")) === null)) &&
              al_bool((head(xaoParseProgram("(defmacro m (x) x) (def main () (m . 1))")) === null))
            )
          )
        )
      )
    ), "dotted code in qq-vector unquotes, case/match bodies, :after timeouts, plain call args and dotted macro calls rejected"),
    xaoStReport("rev4-cli-imported-macro-dotted-arg", head(o11), "a resolved imported macro may take dotted data"),
    xaoStReport("rev6-reverted-custom-law-stats", csOk, "reverted custom rewrites leave rewritten=2 verified=2 unverified_custom=0")
  );
}

/**
 * Self-test review round 2: vec tag slots, the static-type narrowing guard, verbatim dynamic heads, vectors in the
 * macro scans, dotted float tails, one cap slot in ->> checks, unreadable inputs, parallel restore and restore mismatch.
 */
/** @caps (!io !fs !exec !try) */
export function xaoStTestR2Fixes(laws: unknown, tmpDir: unknown): unknown {
  const _w1 = writeFile(
    xaoPathJoin(tmpDir, "o12vmm.aln"),
    "(module o12vmm (export mk) (defmacro mk (n) (list (at (quote #(defmacro)) 0) n (quote (x)) (quote x))))\n"
  );
  const secret = xaoPathJoin(tmpDir, "o12secret.aln");
  const _w2 = writeFile(secret, "(def f ((x i64)) -> i64 (fx+ x 0))\n");
  const _c1 = sysExec(["/bin/chmod", "000", secret], "");
  const rdOk = al_eq(al_at(xaTry(
    (() => {
      return readFile(secret);
    })
  ), 0n), sym("ok"));
  const pf = xaoParseProgramFile(secret, null);
  const lf = xaoLoadLawsFile(secret);
  const f7Ok = (
    al_truthy(rdOk)
      ? rdOk
      : (
        al_bool((head(pf) === null)) &&
        (
          al_equal(tail(pf), ("cannot read file: " + secret)) &&
          (al_bool((head(lf) === null)) && al_equal(tail(lf), ("cannot read file: " + secret)))
        )
      )
  );
  const _c2 = sysExec(["/bin/chmod", "600", secret], "");
  const parSrc = ("(defmacro idm (x) x)\n(def a1 ((x i64)) -> i64 (fx+ x 0))\n(def p1 (x) (idm (fx+ 1 2)))\n" + "(def a2 ((x i64)) -> i64 (fx* x 8))\n" + "(module M (export p2 a3) (def p2 (x) (idm x)) (def a3 ((y i64)) -> i64 (fx- y y)))\n" + "(def a4 ((x i64)) -> i64 (fx* x 1))\n(def p3 () (idm 7))\n(def a5 ((x i64)) -> i64 (fx+ (fx+ x 1) 0))\n" + "(def a6 ((x i64)) -> i64 (if t (fx+ x 0) 0))\n(def p4 (x) (idm (fx* x 4)))\n");
  const parExp = [
    [sym("defmacro"), sym("idm"), [sym("x")], sym("x")],
    [sym("def"), sym("a1"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), sym("x")],
    [sym("def"), sym("p1"), [sym("x")], [sym("idm"), [sym("fx+"), 1n, 2n]]],
    [
      sym("def"),
      sym("a2"),
      [[sym("x"), sym("i64")]],
      sym("->"),
      sym("i64"),
      [sym("fxshl"), sym("x"), 3n]
    ],
    [
      sym("module"),
      sym("m"),
      [sym("export"), sym("p2"), sym("a3")],
      [sym("def"), sym("p2"), [sym("x")], [sym("idm"), sym("x")]],
      [sym("def"), sym("a3"), [[sym("y"), sym("i64")]], sym("->"), sym("i64"), 0n]
    ],
    [sym("def"), sym("a4"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), sym("x")],
    [sym("def"), sym("p3"), null, [sym("idm"), 7n]],
    [sym("def"), sym("a5"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), [sym("fx+"), sym("x"), 1n]],
    [sym("def"), sym("a6"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), sym("x")],
    [sym("def"), sym("p4"), [sym("x")], [sym("idm"), [sym("fx*"), sym("x"), 4n]]]
  ];
  const parP = xaoParseProgram(parSrc);
  const parOk = (
    al_truthy(head(parP))
      ? (
        (al_len(tail(parP)) >= 8n)
          ? (() => {
            const [of_, sv, _cr] = xaoOptimizeProgramGuarded(tail(parP), laws, 4n, 250n, null, tmpDir);
            return (al_equal(of_, parExp) && (al_bool((al_at(sv, 1n) === 6n)) && al_bool((al_at(sv, 2n) === 6n))));
          })()
          : null
      )
      : null
  );
  const mmForms = [
    [sym("defmacro"), sym("m"), [sym("x")], sym("x")],
    [sym("def"), sym("f"), null, [sym("m"), 1n]],
    [
      sym("module"),
      sym("m"),
      [sym("def"), sym("g"), null, [sym("m"), 2n]],
      [sym("def"), sym("h"), null, 3n]
    ]
  ];
  const mmMacros = mapPut(new Map(), sym("m"), true);
  const mmOk = (() => {
    const [pforms, _n] = xaoMgProtectLoop(mmForms, mmMacros, null, 0n);
    return (
      al_truthy(head(xaoMgRestoreLoop(mmForms, pforms, mmMacros, null)))
        ? (
          al_equal(tail(xaoMgRestoreLoop(mmForms, pforms, mmMacros, null)), mmForms)
            ? (
              (head(xaoMgRestoreLoop(mmForms, tail(pforms), mmMacros, null)) === null)
                ? (
                  (head(xaoMgRestoreLoop(
                    mmForms,
                    [head(pforms), nth(1n, pforms), [sym("module"), sym("m"), [sym("def"), sym("g"), null, 1n]]],
                    mmMacros,
                    null
                  )) === null)
                    ? (
                      (head(xaoMgRestoreLoop(
                        mmForms,
                        [
                          head(pforms),
                          nth(1n, pforms),
                          [sym("module"), sym("n"), [sym("def"), sym("g"), null, 1n], [sym("def"), sym("h"), null, 3n]]
                        ],
                        mmMacros,
                        null
                      )) === null)
                        ? (
                          (head(xaoMgRestoreLoop(
                            mmForms,
                            xaoAppendFast(pforms, [[sym("def"), sym("extra"), null, 1n]]),
                            mmMacros,
                            null
                          )) === null)
                            ? (() => {
                              const [kf, ksv, kcr] = xaoGuardKeepAll(mmForms);
                              return (
                                al_equal(kf, mmForms) &&
                                (
                                  al_bool((al_at(ksv, 1n) === 0n)) &&
                                  (al_bool((al_at(ksv, 2n) === 0n)) && al_bool((kcr === null)))
                                )
                              );
                            })()
                            : null
                        )
                        : null
                    )
                    : null
                )
                : null
            )
            : null
        )
        : null
    );
  })();
  return xaoAllPass(
    xaoStKeptGuarded("r2-f1-vec-pvec-tag", "(def take-vec ((v (vec any))) -> i64 (len v)) (def f () (take-vec (vec (if t (quote __pvec) (quote __pvec)) 1 2 3 4)))", tmpDir, laws),
    xaoStKeptGuarded("r2-f1-vec-struct-tag", "(struct box (x str)) (def take-vec ((v (vec any))) -> i64 (len v)) (def f () (take-vec (vec (if t (quote __struct_box) (quote __struct_box)) \"hi\")))", tmpDir, laws),
    xaoStKeptGuarded("r2-f1-vec-adt-tag-const-fold", "(data myadt (mk (x i64))) (def take-vec ((v (vec any))) -> i64 (len v)) (def f () (take-vec (vec (fx+ 4416359 1) 1)))", tmpDir, laws),
    xaoStKeptGuardedList([
      cons("r2-f1-vec-tag-separate-args", "(def f () (vec (fx+ 4416359 1) (lambda (x) x)))"),
      cons("r2-f1-vec-tag-shadowed-vec", "(def vec (a b) a) (def g () (vec (fx+ 1 2) 3))"),
      cons("r2-f1-raw-struct-tag", "(def f () (__xa_raw_i64_struct (fx+ 4416359 1) 1))")
    ], tmpDir, laws),
    xaoStCheckGuarded("r2-f1-vec-other-slots-still-opt", "(def f ((y i64)) (list (vec (quote __pvec) (fx+ y 0) 2 3 4) (vec y (fx* y 2))))", [
      [
        sym("def"),
        sym("f"),
        [[sym("y"), sym("i64")]],
        [
          sym("list"),
          [sym("vec"), [sym("quote"), sym("__pvec")], sym("y"), 2n, 3n, 4n],
          [sym("vec"), sym("y"), [sym("fxshl"), sym("y"), 1n]]
        ]
      ]
    ], 1n, tmpDir, laws),
    xaoStKeptList([
      cons("r2-f2-and-true-kept", [sym("and"), true, sym("x")]),
      cons("r2-f2-or-false-kept", [sym("or"), null, sym("x")]),
      cons("r2-f2-and-false-kept", [sym("and"), null, sym("x")]),
      cons("r2-f2-or-true-kept", [sym("or"), true, sym("x")]),
      cons("r2-f2-car-cons-kept", [sym("car"), [sym("cons"), "bad", 0n]]),
      cons("r2-f2-cdr-cons-kept", [sym("cdr"), [sym("cons"), 0n, "bad"]]),
      cons("r2-f2-append-nil-kept", [sym("append"), null, [sym("list"), 1n]]),
      cons(
        "r2-f2-generic-fold-kept",
        [sym("list"), [sym("+"), 1n, 2n], [sym("-"), 0n, 5n], [sym("*"), 62n, 65536n]]
      ),
      cons(
        "r2-f2-if-mixed-kept",
        [
          sym("list"),
          [sym("if"), true, "s", 0n],
          [sym("if"), true, true, 0n],
          [sym("if"), null, 0n, sym("two")],
          [sym("if"), true, 99999999999999999999n, 1n]
        ]
      )
    ], laws),
    xaoStCheckOpt("r2-f2-if-same-class-int", [sym("if"), true, 1n, 2n], 1n, laws),
    xaoStCheckOpt("r2-f2-if-same-class-str", [sym("if"), null, "a", "b"], "b", laws),
    xaoStCheckProg("r2-f2-typed-arith-kept", "(def f (c (y i64)) (if c (list (string-length (+ y 0)) (string-length (* y 1)) (string-length (- y y)) (string-length (- (+ y 1) 1))) 7))", [
      [
        sym("def"),
        sym("f"),
        [sym("c"), [sym("y"), sym("i64")]],
        [
          sym("if"),
          sym("c"),
          [
            sym("list"),
            [sym("string-length"), [sym("+"), sym("y"), 0n]],
            [sym("string-length"), [sym("*"), sym("y"), 1n]],
            [sym("string-length"), [sym("-"), sym("y"), sym("y")]],
            [sym("string-length"), [sym("-"), [sym("+"), sym("y"), 1n], 1n]]
          ],
          7n
        ]
      ]
    ], laws),
    xaoStCheckProg("r2-f2-if-fix-vars", "(def f ((x i64) (y i64)) -> i64 (if t x y)) (def g ((x i64)) -> i64 (if nil 5 (len \"ab\"))) (def h ((x i64) z) (if t x z))", [
      [
        sym("def"),
        sym("f"),
        [[sym("x"), sym("i64")], [sym("y"), sym("i64")]],
        sym("->"),
        sym("i64"),
        sym("x")
      ],
      [sym("def"), sym("g"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), [sym("len"), "ab"]],
      [sym("def"), sym("h"), [[sym("x"), sym("i64")], sym("z")], [sym("if"), true, sym("x"), sym("z")]]
    ], laws),
    xaoStReport("r2-f2-verifier-rejects-narrowing", (
      (xaoVerifyRewrite(
        [sym("car"), [sym("cons"), 1n, 2n]],
        1n,
        [[[sym("car"), [sym("cons"), 1n, 2n]], 1n, sym("car-cons"), sym("fwd")]],
        laws
      ) === null)
        ? (
          (xaoVerifyRewrite(
            [sym("+"), 1n, 2n],
            3n,
            [[[sym("+"), 1n, 2n], 3n, sym("const-fold"), sym("fwd")]],
            laws
          ) === null)
            ? (
              (xaoVerifyRewrite(
                [sym("if"), true, "s", 0n],
                "s",
                [[[sym("if"), true, "s", 0n], "s", sym("if-true"), sym("fwd")]],
                laws
              ) === null)
                ? (
                  al_truthy(xaoVerifyRewrite(
                    [sym("if"), true, 1n, 2n],
                    1n,
                    [[[sym("if"), true, 1n, 2n], 1n, sym("if-true"), sym("fwd")]],
                    laws
                  ))
                    ? xaoVerifyRewrite(
                      [sym("fx+"), 1n, 2n],
                      3n,
                      [[[sym("fx+"), 1n, 2n], 3n, sym("const-fold"), sym("fwd")]],
                      laws
                    )
                    : null
                )
                : null
            )
            : null
        )
        : null
    ), "narrowing steps (car-cons, generic fold, mixed if) are refused by the verifier; same-class if and fixnum fold verify"),
    xaoStReport("r2-f3-vector-macro-args", (
      al_truthy(head(xaoParseProgram("(defmacro gen-mac () (list (quote defmacro) (sym (cat \"my\" \"m\")) (quote (x)) (quote (list (quote quote) x)))) (gen-mac) (def f () `#(,(mym (->>))))")))
        ? (
          al_truthy(head(xaoParseProgram("(defmacro gen-mac () (list (quote defmacro) (sym (cat \"my\" \"m\")) (quote (p)) (quote (list (quote quote) (car p))))) (gen-mac) (def f () `#(,(mym (1 . 2))))")))
            ? (
              al_truthy(head(xaoParseProgram("(import vm) (def f () `#(,(mym (->>))))")))
                ? al_bool((head(xaoParseProgram("(def f () `#(,(foo (->>))))")) === null))
                : null
            )
            : null
        )
        : null
    ), "a possible macro named only inside a quasiquoted #(...) still shields its arguments under fail-closed guards"),
    xaoStReport("r2-f4-dotted-float-tails", (
      (head(xaoParseProgram("(def f () (quote a . 1.5))")) === null)
        ? (
          (head(xaoParseProgram("(def f () `(a (unquote b . 1.5)))")) === null)
            ? (
              (head(xaoParseProgram("(def f () `(a (unquote-splicing b . 1.5)))")) === null)
                ? (
                  (head(xaoParseProgram("(def f () (quasiquote a . 1.5))")) === null)
                    ? (
                      (head(xaoParseProgram("(defmacro m (a . 1.5) a) (def main () 1)")) === null)
                        ? (
                          (head(xaoParseProgram("(defmacro m (a) a . 1.5) (def main () 1)")) === null)
                            ? (
                              al_truthy(head(xaoParseProgram("(def f () (quote (a . 1.5)))")))
                                ? head(xaoParseProgram("(defmacro m (a . rest) a) (def main () 1)"))
                                : null
                            )
                            : null
                        )
                        : null
                    )
                    : null
                )
                : null
            )
            : null
        )
        : null
    ), "dotted float tails in quote, (un)quasiquote and defmacro params/spines are rejected; quoted dotted floats parse"),
    xaoStKeptGuarded("r2-f5-ext-vector-macro-generator", "(import o12vmm) (def f ((x i64)) -> i64 (fx* x 8))", tmpDir, laws),
    xaoStKeptGuarded("r2-f5-local-vector-macro-generator", "(defmacro mk (n) (list (at (quote #(defmacro)) 0) n (quote (x)) (quote x))) (def f ((x i64)) -> i64 (fx* x 8))", tmpDir, laws),
    xaoStReport("r2-f6-single-cap-slot", (
      (head(xaoParseProgram("(def !foo (x) x) (def f () !io (!foo (->>)) 42)")) === null)
        ? (
          (head(xaoParseProgram("(def f () -> i64 !io (->>) 42)")) === null)
            ? (
              al_truthy(head(xaoParseProgram("(def !foo (x) x) (def f () !io (!foo 1) 42)")))
                ? (
                  al_truthy(head(xaoParseProgram("(def f () (!io) (->> 1 (+ 2)))")))
                    ? head(xaoParseProgram("(def f () -> (i64 (->> result (+ 1))) 1)"))
                    : null
                )
                : null
            )
            : null
        )
        : null
    ), "->> checks skip at most one -> ret and one capability slot, like the compiler's def header split"),
    xaoStReport("r2-f7-unreadable-inputs", f7Ok, (
      al_truthy(rdOk)
        ? "running as a user who can read mode-000 files; clean-error path not exercised"
        : "unreadable --file and --laws inputs give a clean cannot-read error"
    )),
    xaoStReport("r2-f8-parallel-lockstep-restore", parOk, "10 top-level forms (parallel path) restore every guarded def and module in place, rewritten=6 verified=6"),
    xaoStReport("r2-f8-restore-mismatch-fails-closed", mmOk, "lockstep restore refuses shorter, longer, renamed or reshaped modules; keep-all returns the original forms")
  );
}

