// [Alien pure view (js) | 36 fns, 0 structs | 18 effectful]
// effects: sys-exec=7
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x) => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x) => (x ? true : null); // Alien predicates return true or null (nil)
const al_eq = (a, b) => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
function al_equal(a, b) { // equal: structural (NaN != NaN even in shared containers); returns true or null
  if (a === null || typeof a !== "object") return a === b ? true : null;
  if (b === null || typeof b !== "object") return null;
  if (Array.isArray(a) !== Array.isArray(b)) return null;
  if (a instanceof Map && b instanceof Map) return (a.size === b.size && [...a].every(([k, v]) => b.has(k) && al_equal(k, k) === true && al_equal(v, b.get(k)) === true)) ? true : null;
  if (a.constructor !== b.constructor) return null;
  const ka = Object.keys(a), kb = Object.keys(b);
  return (ka.length === kb.length && ka.every((k) => Object.prototype.hasOwnProperty.call(b, k) && al_equal(a[k], b[k]) === true)) ? true : null;
}
function al_bytes(s) { // UTF-8 bytes of a string; a lone surrogate U+DC80..U+DCFF stands for the raw byte 0x80..0xFF
  const out = [];
  for (const ch of s) {
    const c = ch.codePointAt(0);
    if (c >= 0xDC80 && c <= 0xDCFF) out.push(c - 0xDC00);
    else for (const b of new TextEncoder().encode(ch)) out.push(b);
  }
  return Uint8Array.from(out);
}
function al_idx(i) { // integer index (BigInt) -> JS Number for array/string access; a float index is an error as in Alien
  if (typeof i !== "bigint") throw new TypeError("index must be an integer");
  return Number(i);
}
function al_at(v, i) { // at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
  if (v === null) return null;
  const b = typeof v === "string" ? al_bytes(v) : v; // strings are byte strings (UTF-8)
  const k = i < 0 ? b.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= b.length) throw new Error("Index out of bounds");
  return (b instanceof Uint8Array || b instanceof Int32Array) ? BigInt(b[k]) : b[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
function al_len(v) { // len: nil -> 0n, strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  if (v === null) return 0n;
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
function al_sub(s, i, j) { // sub: byte-string slice. APPROXIMATE: a cut inside a multi-byte character decodes to U+FFFD (JS strings cannot hold raw bytes)
  if (typeof s !== "string") return s.slice(al_idx(i), al_idx(j));
  return new TextDecoder().decode(al_bytes(s).slice(al_idx(i), al_idx(j)));
}
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Render Alien source to one target, returning the rendered text or empty string on parse error. */
// local
/** @param {string} src @param {string} lang @returns {string} */
function xarT15TestRender(src, lang) {
  const pres = xarParseLisp(src);
  if ((head(pres) === null)) {
    return "";
  } else {
    const forms = tail(pres);
    if (al_equal(lang, "compact-src")) {
      return xarStMRcmpSrc(src, forms, new Map());
    } else if (al_equal(lang, "compact-ast")) {
      return xarStMRcmp(forms, "", new Map());
    } else {
      return xarStMRs(src, forms, lang, null);
    }
  }
}

/** Render Alien source inside `xa-try` so diagnostic tests can assert fail-closed error messages. */
// local
/** @param {string} src @param {string} lang @caps !try */
function xarT15TestTryRender(src, lang) {
  const pres = xarParseLisp(src);
  if ((head(pres) === null)) {
    return [null, tail(pres)];
  } else {
    const forms = tail(pres);
    const tr = xaTry(
      (() => {
        if (al_equal(lang, "compact")) {
          return xarStMRcmpSrc(src, forms, new Map());
        } else {
          return xarStMRs(src, forms, lang, null);
        }
      })
    );
    if ((vecp(tr) && al_eq(al_at(tr, 0n), sym("ok")))) {
      return [true, al_str(al_at(tr, 1n))];
    } else {
      return [null, al_str((vecp(tr) ? al_at(tr, 1n) : tr))];
    }
  }
}

/** Check that every needle substring appears in `hay`. */
// local
/** @param {string} hay @returns {boolean} */
function xarT15TestHasList(hay, needles) {
  if ((needles === null)) {
    return true;
  } else if (al_truthy(xarStrContainsP(hay, head(needles)))) {
    return xarT15TestHasList(hay, tail(needles));
  } else {
    return null;
  }
}

/** Confirm that internal Wave-T15 resolution markers never leak into target code. */
// local
/** @param {string} out @returns {boolean} */
function xarT15TestNoMarkersP(out) {
  return ((al_len(out) > 0n) ? xarStMHasNone(out, "__xar_t15_call", "__xar_t15_generic") : null);
}

/** Type-check rendered TypeScript with `tsc --noEmit --strict` when installed, else emit `[SKIP]`. */
// local
/** @param {string} stem @param {string} ts @caps (!io !fs !exec) */
function xarT15TestCheckTsc(td, stem, ts) {
  const tsc = xarWhichCached("tsc", td);
  if (al_equal(tsc, "")) {
    xarSkip("tsc", (stem + " tsc --noEmit --strict"), (td + "/x"));
    return [true, "SKIPPED"];
  } else {
    const tp = xarPathJoin(td, (stem + "_strict.ts"));
    const _w = writeFile(tp, ts);
    const r = sysExec([tsc, "--noEmit", "--strict", "--target", "ES2022", "--module", "ES2022", tp], "");
    const err = xarTrim((nth(1n, r) + " " + nth(2n, r)));
    xarSafeUnlink(tp);
    if ((head(r) === 0n)) {
      return [true, ""];
    } else {
      print(("  " + stem + " tsc: " + err));
      return [null, err];
    }
  }
}

/** Compile and execute a rendered Rust file with an optional prelude and `main` tail under `rustc`. */
// local
/** @param {string} stem @param {string} hdr @param {string} rs @param {string} tail_2 @param {string} want @caps (!io !fs !exec) @returns {boolean} */
function xarT15TestRunRust(td, stem, hdr, rs, tail_2, want) {
  const rc = xarWhichCached("rustc", td);
  if (al_equal(rc, "")) {
    xarSkip("rustc", (stem + " rust run"), (td + "/x"));
    return true;
  } else {
    const src = xarPathJoin(td, (stem + ".rs"));
    const exe = xarPathJoin(td, (stem + "_bin"));
    const full = (((al_len(hdr) > 0n) ? (hdr + "\n") : "") + rs + "\n" + tail_2 + "\n");
    const _w = writeFile(src, full);
    const cr = sysExec([rc, "--edition=2021", "-o", exe, src], "");
    xarSafeUnlink(src);
    if ((!(head(cr) === 0n))) {
      print(("  " + stem + " rustc: " + xarTrim(nth(2n, cr))));
      return null;
    } else {
      const rr = sysExec([exe], "");
      xarSafeUnlink(exe);
      return (al_bool((head(rr) === 0n)) && al_equal(xarTrim(head(tail(rr))), want));
    }
  }
}

/** Build, vet, and execute a rendered Go view alongside a separate `main` driver file in an offline module. */
// local
/** @param {string} tag @param {string} goSrc @param {string} driverBody @param {string} want @caps (!io !fs !exec) @returns {boolean} */
function xarT15TestRunGo(td, tag, goSrc, driverBody, want) {
  const gob = xarWhichCached("go", (td + "/x"));
  if (al_equal(gob, "")) {
    xarSkip("go", (tag + " go build+run"), (td + "/x"));
    return true;
  } else {
    const dir = xarPathJoin(td, (tag + "_go"));
    const _mk = sysMkdir(dir);
    const pkgLine = "package alien\n";
    const pos = stringFind(goSrc, pkgLine, 0n);
    const view = (
      (pos >= 0n)
        ? (al_sub(goSrc, 0n, pos) + "package main\n" + al_sub(goSrc, al_wrap((pos + al_len(pkgLine))), al_len(goSrc)))
        : goSrc
    );
    const drv = ("package main\nimport \"fmt\"\nfunc main() {\n" + driverBody + "\n}\n");
    const _m = writeFile(xarPathJoin(dir, "go.mod"), ("module " + tag + "\n\ngo 1.21\n"));
    const _v = writeFile(xarPathJoin(dir, "view.go"), view);
    const _d = writeFile(xarPathJoin(dir, "driver_main.go"), drv);
    const sh = "cd \"$2\" && export GOFLAGS=-mod=mod GOTOOLCHAIN=local GOPROXY=off && \"$1\" vet ./... && \"$1\" build -o run_bin ./... && ./run_bin";
    const r = sysExec(["/bin/sh", "-c", sh, "_", gob, dir], "");
    sysExec(["/bin/rm", "-rf", "--", dir], "");
    if (((head(r) === 0n) && al_equal(xarTrim(head(tail(r))), want))) {
      return true;
    } else {
      print(("  " + tag + " go run: rc=" + al_str(head(r)) + " out=" + xarTrim(head(tail(r))) + " err=" + xarTrim(nth(2n, r))));
      return null;
    }
  }
}

/** Run optional `swiftc -parse` syntax validation, emitting `[SKIP]` when `swiftc` is absent. */
// local
/** @param {string} stem @param {string} code @caps (!io !fs !exec) @returns {boolean} */
function xarT15TestSwiftTool(td, stem, code) {
  const swb = xarWhichCached("swiftc", td);
  if (al_equal(swb, "")) {
    xarSkip("swiftc", (stem + " swift syntax check"), (td + "/x"));
    return true;
  } else {
    const p = xarPathJoin(td, (stem + ".swift"));
    const _w = writeFile(p, code);
    const r = sysExec([swb, "-parse", p], "");
    xarSafeUnlink(p);
    return al_bool((head(r) === 0n));
  }
}

/** Run optional `kotlinc` syntax validation, emitting `[SKIP]` when `kotlinc` is absent. */
// local
/** @param {string} stem @param {string} code @caps (!io !fs !exec) @returns {boolean} */
function xarT15TestKotlinTool(td, stem, code) {
  const ktb = xarWhichCached("kotlinc", td);
  if (al_equal(ktb, "")) {
    xarSkip("kotlinc", (stem + " kotlin syntax check"), (td + "/x"));
    return true;
  } else {
    const p = xarPathJoin(td, (stem + ".kt"));
    const jar = xarPathJoin(td, (stem + ".jar"));
    const _w = writeFile(p, code);
    const r = sysExec([ktb, p, "-d", jar], "");
    xarSafeUnlink(p);
    xarSafeUnlink(jar);
    return al_bool((head(r) === 0n));
  }
}

/** Verify Swift and Kotlin delimiter balance, determinism, target needles, clean markers, and optional compilers. */
// local
/** @param {string} stem @param {string} src @caps (!io !fs !exec) */
function xarT15TestCheckSk(td, stem, src, swNeedles, ktNeedles) {
  const sw1 = xarT15TestRender(src, "swift");
  const sw2 = xarT15TestRender(src, "swift");
  const kt1 = xarT15TestRender(src, "kotlin");
  const kt2 = xarT15TestRender(src, "kotlin");
  const swDet = al_equal(sw1, sw2);
  const ktDet = al_equal(kt1, kt2);
  const swBal = xarStSkBalancedP(sw1);
  const ktBal = xarStSkBalancedP(kt1);
  const swTxt = (al_truthy(xarT15TestNoMarkersP(sw1)) ? xarT15TestHasList(sw1, swNeedles) : null);
  const ktTxt = (al_truthy(xarT15TestNoMarkersP(kt1)) ? xarT15TestHasList(kt1, ktNeedles) : null);
  const swTool = xarT15TestSwiftTool(td, stem, sw1);
  const ktTool = xarT15TestKotlinTool(td, stem, kt1);
  const ok = (
    al_truthy(swDet)
      ? (
        al_truthy(ktDet)
          ? (
            al_truthy(swBal)
              ? (
                al_truthy(ktBal)
                  ? (al_truthy(swTxt) ? (al_truthy(ktTxt) ? (al_truthy(swTool) ? ktTool : null) : null) : null)
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
  return [
    ok,
    (" sk:" + xarStMFlags(
      "sw-d"(swDet),
      "sw-b"(swBal),
      "sw-t"(swTxt),
      "sw-c"(swTool),
      "kt-d"(ktDet),
      "kt-b"(ktBal),
      "kt-t"(ktTxt),
      "kt-c"(ktTool)
    ))
  ];
}

/** Verify both source-preserving and AST compact views preserve Wave-T15 forms and re-parse cleanly. */
// local
/** @param {string} src @returns {boolean} */
function xarT15TestCheckCompact(src, srcNeedles, astNeedles) {
  const cs = xarT15TestRender(src, "compact-src");
  const ca = xarT15TestRender(src, "compact-ast");
  const ps = xarParseLisp(cs);
  const pa = xarParseLisp(ca);
  return (
    (!(head(ps) === null))
      ? (
        (!(head(pa) === null))
          ? (al_truthy(xarT15TestHasList(cs, srcNeedles)) ? xarT15TestHasList(ca, astNeedles) : null)
          : null
      )
      : null
  );
}

/** Core two-result Convert fixture with three concrete impls (including def-) and return-only resolution contexts. */
// local
/** @returns {string} */
function xarT15TestConvSrc() {
  return ("(trait (Convert a b)\n" + "  (convert ((x a)) -> b))\n" + "(impl (Convert i64 str)\n" + "  (def convert ((x i64)) -> str (if (= x 42) (str \"42\") (str \"other\"))))\n" + "(impl (Convert i64 f64)\n" + "  (def convert ((x i64)) -> f64 (if (= x 42) 42.5 1.5)))\n" + "(impl (Convert i64 bool)\n" + "  (def- convert ((x i64)) -> bool (= x 42)))\n" + "(def conv-str ((n i64)) -> str (convert n))\n" + "(def conv-f64 ((n i64)) -> f64 (convert n))\n" + "(def conv-bool ((n i64)) -> bool (convert n))\n" + "(def conv-let ((n i64)) -> str (let (((s str) (convert n))) s))\n" + "(def recv-str ((x str)) -> str x)\n" + "(def conv-arg ((n i64)) -> str (recv-str (convert n)))\n" + "(def conv-lam () -> (fn (i64) str) (lambda ((x i64)) -> str (convert x)))\n" + "(def conv-bind ((n i64)) -> str\n" + "  (bind ((s str) (b bool)) (values (convert n) (convert n))\n" + "    (if b s (str \"no\"))))\n");
}

/** Check multi-parameter Convert rendering idioms and marker erasure across the 7 compiled/interpreted targets. */
// local
/** @param {string} py @param {string} js @param {string} ts @param {string} rs @param {string} go @param {string} erl @param {string} cpp @returns {boolean} */
function xarT15TestConvTextOk(py, js, ts, rs, go, erl, cpp) {
  return (
    al_truthy(xarT15TestNoMarkersP(py))
      ? (
        al_truthy(xarT15TestNoMarkersP(js))
          ? (
            al_truthy(xarT15TestNoMarkersP(ts))
              ? (
                al_truthy(xarT15TestNoMarkersP(rs))
                  ? (
                    al_truthy(xarT15TestNoMarkersP(go))
                      ? (
                        al_truthy(xarT15TestNoMarkersP(erl))
                          ? (
                            al_truthy(xarT15TestNoMarkersP(cpp))
                              ? (
                                al_truthy(xarHasAll(py, "Protocol", "Convert_i64_str", "Convert_i64_f64", "Convert_i64_bool"))
                                  ? (
                                    al_truthy(xarHasAll(js, "Convert_i64_str", "Convert_i64_f64", "Convert_i64_bool"))
                                      ? (
                                        al_truthy(xarHasAll(ts, "interface Convert", "Convert_i64_str", "Convert_i64_f64", "Convert_i64_bool"))
                                          ? (
                                            al_truthy(xarHasAll(
                                              rs,
                                              "pub trait Convert",
                                              "impl Convert<String> for i64",
                                              "impl Convert<f64> for i64",
                                              "impl Convert<bool> for i64"
                                            ))
                                              ? (
                                                al_truthy(xarHasAll(go, "type Convert[", "interface"))
                                                  ? (
                                                    al_truthy(xarHasAll(erl, "convert_i64_str", "convert_i64_f64", "convert_i64_bool"))
                                                      ? xarHasAll(
                                                        cpp,
                                                        "struct Convert",
                                                        "template <>",
                                                        "Convert<int64_t, std::string>",
                                                        "Convert<int64_t, double>",
                                                        "Convert<int64_t, bool>"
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
}

/** Build the Rust main driver exercising all Convert impls and return-only call sites. */
// local
/** @returns {string} */
function xarT15TestConvRsTail() {
  return ("fn main() {\n" + "    let b1 = if conv_bool(42) { 1 } else { 0 };\n" + "    let b0 = if conv_bool(7) { 1 } else { 0 };\n" + "    println!(\"{}|{}|{}|{}|{}|{}|{}|{}|{}|{}|{}\",\n" + "        conv_str(42), conv_str(7), conv_f64(42), conv_f64(7), b1, b0,\n" + "        conv_let(42), conv_arg(42), conv_lam()(42), conv_bind(42), conv_bind(7));\n" + "}\n");
}

/** Build the Go driver body exercising all Convert impls and return-only call sites. */
// local
/** @returns {string} */
function xarT15TestConvGoBody() {
  return ("b2i := func(b bool) int { if b { return 1 }; return 0 }\n" + "fmt.Printf(\"%s|%s|%.1f|%.1f|%d|%d|%s|%s|%s|%s|%s\\n\",\n" + "  convStr(42), convStr(7), convF64(42), convF64(7), b2i(convBool(42)), b2i(convBool(7)),\n" + "  convLet(42), convArg(42), convLam()(42), convBind(42), convBind(7))");
}

/** Build the C++20 main driver exercising all Convert impls and return-only call sites. */
// local
/** @returns {string} */
function xarT15TestConvCppTail() {
  return ("#include <iostream>\n" + "int main() {\n" + "  std::cout << conv_str(42) << \"|\" << conv_str(7) << \"|\" << conv_f64(42) << \"|\" << conv_f64(7)\n" + "            << \"|\" << (conv_bool(42) ? 1 : 0) << \"|\" << (conv_bool(7) ? 1 : 0)\n" + "            << \"|\" << conv_let(42) << \"|\" << conv_arg(42) << \"|\" << conv_lam()(42)\n" + "            << \"|\" << conv_bind(42) << \"|\" << conv_bind(7) << \"\\n\";\n" + "  return 0;\n" + "}\n");
}

/** Self-test: two-result Convert (i64 -> str, f64, bool) across all 10 targets with live execution. */
// local
/** @caps (!io !fs !exec) @returns {boolean} */
function xarT15TestConvRun(td) {
  const src = xarT15TestConvSrc();
  const want = "42|other|42.5|1.5|1|0|42|42|42|42|no";
  const py = xarT15TestRender(src, "py");
  const js = xarT15TestRender(src, "js");
  const ts = xarT15TestRender(src, "ts");
  const rs = xarT15TestRender(src, "rust");
  const go = xarT15TestRender(src, "go");
  const erl = xarT15TestRender(src, "erl");
  const cpp = xarT15TestRender(src, "cpp");
  const pyDrv = "print('|'.join([conv_str(42), conv_str(7), str(conv_f64(42)), str(conv_f64(7)), str(1 if conv_bool(42) else 0), str(1 if conv_bool(7) else 0), conv_let(42), conv_arg(42), conv_lam()(42), conv_bind(42), conv_bind(7)]))";
  const jsDrv = "console.log([convStr(42n), convStr(7n), String(convF64(42n)), String(convF64(7n)), convBool(42n)?'1':'0', convBool(7n)?'1':'0', convLet(42n), convArg(42n), convLam()(42n), convBind(42n), convBind(7n)].join('|'));";
  const erlExpr = "{alien_mod:conv_str(42), alien_mod:conv_str(7), alien_mod:conv_f64(42), alien_mod:conv_f64(7), alien_mod:conv_bool(42), alien_mod:conv_bool(7), alien_mod:conv_let(42), alien_mod:conv_arg(42), (alien_mod:conv_lam())(42), alien_mod:conv_bind(42), alien_mod:conv_bind(7)}";
  const okPy = xarStRunPy(td, "t15-conv-py", py, pyDrv, want);
  const okJs = xarStRunJs(td, "t15-conv-js", js, jsDrv, want);
  const okTs = xarStRunTs(td, "t15_conv_ts", ts, jsDrv, want);
  const okRs = xarT15TestRunRust(td, "t15_conv_rs", "", rs, xarT15TestConvRsTail(), want);
  const okGo = xarT15TestRunGo(td, "t15conv", go, xarT15TestConvGoBody(), want);
  const okErl = xarStRunErl(
    td,
    "t15-conv-erl",
    erl,
    erlExpr,
    "{\"42\",\"other\",42.5,1.5,true,false,\"42\",\"42\",\"42\",\"42\",\"no\"}"
  );
  const okCpp = xarStRunCppOne(td, "t15_conv_cpp", cpp, xarT15TestConvCppTail(), want);
  const txt = xarT15TestConvTextOk(py, js, ts, rs, go, erl, cpp);
  const sk = xarT15TestCheckSk(td, "t15_conv", src, ["protocol Convert", "associatedtype", "Convert_i64_str"], ["interface Convert", "ConvertI64Str"]);
  const cmp = xarT15TestCheckCompact(src, [
    "(trait (Convert a b)",
    "(impl (Convert i64 str)",
    "(impl (Convert i64 f64)",
    "(impl (Convert i64 bool)",
    "(def- convert"
  ], [
    "(trait (convert a b)",
    "(impl (convert i64 str)",
    "(impl (convert i64 f64)",
    "(impl (convert i64 bool)"
  ]);
  const [okTsc, tscErr] = xarT15TestCheckTsc(td, "t15_conv", ts);
  const ok = (
    al_truthy(okPy)
      ? (
        al_truthy(okJs)
          ? (
            al_truthy(okTs)
              ? (
                al_truthy(okTsc)
                  ? (
                    al_truthy(okRs)
                      ? (
                        al_truthy(okGo)
                          ? (
                            al_truthy(okErl)
                              ? (al_truthy(okCpp) ? (al_truthy(txt) ? (al_truthy(al_at(sk, 0n)) ? cmp : null) : null) : null)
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
  return xarStReport(
    "t15-two-result-convert",
    ok,
    (
      al_truthy(ok)
        ? "two-result Convert (i64->str/f64/bool, return/let/arg/lambda/bind) across all 10 targets + live py/js/ts/rust/go/erl/cpp ok"
        : (xarStMFlags(
          "py"(okPy),
          "js"(okJs),
          "ts"(okTs),
          "rs"(okRs),
          "go"(okGo),
          "erl"(okErl),
          "cpp"(okCpp),
          "txt"(txt),
          "cmp"(cmp)
        ) + " tsc=" + xarOkstr(okTsc, tscErr) + al_at(sk, 1n))
    )
  );
}

/** Associated-type Seq/Elem fixture with two concrete impls, :where projection, and equality constraint. */
// local
/** @returns {string} */
function xarT15TestSeqSrc() {
  return ("(trait (Seq c)\n" + "  (:type Elem)\n" + "  (seq-head ((xs c) (d Elem)) -> Elem)\n" + "  (seq-len ((xs c)) -> i64))\n" + "(impl (Seq str)\n" + "  (:type Elem i64)\n" + "  (def seq-head ((xs str) (d i64)) -> i64 (if (equal xs \"\") d (int (len xs))))\n" + "  (def seq-len ((xs str)) -> i64 (int (len xs))))\n" + "(impl (Seq i64)\n" + "  (:type Elem str)\n" + "  (def seq-head ((xs i64) (d str)) -> str (if (= xs 0) d (str \"nz\")))\n" + "  (def seq-len ((xs i64)) -> i64 xs))\n" + "(def (first-or c :where (Seq c)) ((xs c) (d (Elem c))) -> (Elem c)\n" + "  (seq-head xs d))\n" + "(def (sum-seq c :where (Seq c) (= (Elem c) i64)) ((xs c)) -> i64\n" + "  (+ (seq-head xs 0) (seq-len xs)))\n" + "(def use-str-head () -> i64 (seq-head \"abc\" 9))\n" + "(def use-empty-head () -> i64 (seq-head \"\" 9))\n" + "(def use-i64-head () -> str (seq-head 5 (str \"z\")))\n" + "(def use-first-or () -> i64 (first-or \"abcd\" 0))\n" + "(def use-sum-seq () -> i64 (sum-seq \"abc\"))\n");
}

/** Check associated-type Seq/Elem rendering idioms and marker erasure across the 7 core code targets. */
// local
/** @param {string} py @param {string} js @param {string} ts @param {string} rs @param {string} go @param {string} erl @param {string} cpp @returns {boolean} */
function xarT15TestSeqTextOk(py, js, ts, rs, go, erl, cpp) {
  return (
    al_truthy(xarT15TestNoMarkersP(py))
      ? (
        al_truthy(xarT15TestNoMarkersP(js))
          ? (
            al_truthy(xarT15TestNoMarkersP(ts))
              ? (
                al_truthy(xarT15TestNoMarkersP(rs))
                  ? (
                    al_truthy(xarT15TestNoMarkersP(go))
                      ? (
                        al_truthy(xarT15TestNoMarkersP(erl))
                          ? (
                            al_truthy(xarT15TestNoMarkersP(cpp))
                              ? (
                                al_truthy(xarHasAll(py, "Seq", "Elem", "Seq_str", "Seq_i64"))
                                  ? (
                                    al_truthy(xarHasAll(js, "Seq_str", "Seq_i64"))
                                      ? (
                                        al_truthy(xarHasAll(ts, "interface Seq", "Seq_str", "Seq_i64"))
                                          ? (
                                            al_truthy(xarHasAll(
                                              rs,
                                              "pub trait Seq",
                                              "type Elem;",
                                              "type Elem = i64;",
                                              "type Elem = String;",
                                              "<C as Seq>::Elem"
                                            ))
                                              ? (
                                                al_truthy(xarHasAll(go, "type Seq[", "interface"))
                                                  ? (
                                                    al_truthy(xarHasAll(erl, "seq_head_str", "seq_head_i64", "Elem"))
                                                      ? xarHasAll(cpp, "struct Seq", "using Elem = int64_t;", "using Elem = std::string;")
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
}

/** Self-test: associated types Seq/Elem and :where constraints across all 10 targets with live execution. */
// local
/** @caps (!io !fs !exec) @returns {boolean} */
function xarT15TestSeqRun(td) {
  const src = xarT15TestSeqSrc();
  const want = "3|9|nz|4|6";
  const py = xarT15TestRender(src, "py");
  const js = xarT15TestRender(src, "js");
  const ts = xarT15TestRender(src, "ts");
  const rs = xarT15TestRender(src, "rust");
  const go = xarT15TestRender(src, "go");
  const erl = xarT15TestRender(src, "erl");
  const cpp = xarT15TestRender(src, "cpp");
  const pyDrv = "print('|'.join([str(use_str_head()), str(use_empty_head()), use_i64_head(), str(use_first_or()), str(use_sum_seq())]))";
  const jsDrv = "console.log([String(useStrHead()), String(useEmptyHead()), useI64Head(), String(useFirstOr()), String(useSumSeq())].join('|'));";
  const rsTail = "fn main() { println!(\"{}|{}|{}|{}|{}\", use_str_head(), use_empty_head(), use_i64_head(), use_first_or(), use_sum_seq()); }";
  const goBody = "fmt.Printf(\"%d|%d|%s|%d|%d\\n\", useStrHead(), useEmptyHead(), useI64Head(), useFirstOr(), useSumSeq())";
  const cppTail = "#include <iostream>\nint main() { std::cout << use_str_head() << \"|\" << use_empty_head() << \"|\" << use_i64_head() << \"|\" << use_first_or() << \"|\" << use_sum_seq() << \"\\n\"; return 0; }";
  const erlExpr = "{alien_mod:use_str_head(), alien_mod:use_empty_head(), alien_mod:use_i64_head(), alien_mod:use_first_or(), alien_mod:use_sum_seq()}";
  const okPy = xarStRunPy(td, "t15-seq-py", py, pyDrv, want);
  const okJs = xarStRunJs(td, "t15-seq-js", js, jsDrv, want);
  const okTs = xarStRunTs(td, "t15_seq_ts", ts, jsDrv, want);
  const okRs = xarT15TestRunRust(td, "t15_seq_rs", "", rs, rsTail, want);
  const okGo = xarT15TestRunGo(td, "t15seq", go, goBody, want);
  const okErl = xarStRunErl(td, "t15-seq-erl", erl, erlExpr, "{3,9,\"nz\",4,6}");
  const okCpp = xarStRunCppOne(td, "t15_seq_cpp", cpp, cppTail, want);
  const txt = xarT15TestSeqTextOk(py, js, ts, rs, go, erl, cpp);
  const sk = xarT15TestCheckSk(td, "t15_seq", src, ["protocol Seq", "associatedtype Elem", "Seq_str"], ["interface Seq", "SeqStr"]);
  const cmp = xarT15TestCheckCompact(src, [
    "(trait (Seq c)",
    "(:type Elem)",
    "(:type Elem i64)",
    "(:type Elem str)",
    ":where (Seq c)",
    "(= (Elem c) i64)",
    "(Elem c)"
  ], [
    "(trait (seq c)",
    "(:type elem)",
    "(:type elem i64)",
    "(:type elem str)",
    ":where (seq c)",
    "(= (elem c) i64)"
  ]);
  const [okTsc, tscErr] = xarT15TestCheckTsc(td, "t15_seq", ts);
  const ok = (
    al_truthy(okPy)
      ? (
        al_truthy(okJs)
          ? (
            al_truthy(okTs)
              ? (
                al_truthy(okTsc)
                  ? (
                    al_truthy(okRs)
                      ? (
                        al_truthy(okGo)
                          ? (
                            al_truthy(okErl)
                              ? (al_truthy(okCpp) ? (al_truthy(txt) ? (al_truthy(al_at(sk, 0n)) ? cmp : null) : null) : null)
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
  return xarStReport(
    "t15-assoc-seq-where",
    ok,
    (
      al_truthy(ok)
        ? "associated Seq/Elem + :where + equality constraint across all 10 targets + live py/js/ts/rust/go/erl/cpp ok"
        : (xarStMFlags(
          "py"(okPy),
          "js"(okJs),
          "ts"(okTs),
          "rs"(okRs),
          "go"(okGo),
          "erl"(okErl),
          "cpp"(okCpp),
          "txt"(txt),
          "cmp"(cmp)
        ) + " tsc=" + xarOkstr(okTsc, tscErr) + al_at(sk, 1n))
    )
  );
}

/** Parameterized multi-parameter impl and constructor expected-type fixture kept separate for attribution. */
// local
/** @returns {string} */
function xarT15TestParamSrc() {
  return ("(trait (Show a)\n" + "  (shw ((v a)) -> str))\n" + "(impl (Show i64)\n" + "  (def shw ((v i64)) -> str (if (= v 1) (str \"1\") (str \"n\"))))\n" + "(impl (Show str)\n" + "  (def shw ((v str)) -> str v))\n" + "(trait (Convert a b)\n" + "  (convert ((x a)) -> b))\n" + "(impl (Convert i64 str)\n" + "  (def convert ((x i64)) -> str (if (= x 42) (str \"42\") (str \"other\"))))\n" + "(impl (Convert i64 bool)\n" + "  (def- convert ((x i64)) -> bool (= x 42)))\n" + "(impl ((a Show) (b Show)) (Convert (pair a b) str)\n" + "  (def convert ((x (pair a b))) -> str (cat (shw (car x)) (cat \",\" (shw (cdr x))))))\n" + "(def (to-str a :where (Convert a str)) ((x a)) -> str (convert x))\n" + "(def (to-bool a :where (Convert a bool)) ((x a)) -> bool (convert x))\n" + "(def (to-pair a b :where (Convert a b)) ((x a)) -> (pair a b) (cons x (convert x)))\n" + "(def conv-ctor () -> (pair i64 bool) (cons 1 (convert 42)))\n" + "(def use-pair-bool () -> (pair i64 bool) (to-pair 42))\n" + "(def use-to-str () -> str (to-str 42))\n" + "(def use-to-bool () -> bool (to-bool 42))\n");
}

/** Self-test: parameterized (Convert (pair a b) str), :where generic, and cons expected-type across 10 targets. */
// local
/** @caps (!io !fs !exec) @returns {boolean} */
function xarT15TestParamRun(td) {
  const src = xarT15TestParamSrc();
  const py = xarT15TestRender(src, "py");
  const js = xarT15TestRender(src, "js");
  const ts = xarT15TestRender(src, "ts");
  const rs = xarT15TestRender(src, "rust");
  const go = xarT15TestRender(src, "go");
  const erl = xarT15TestRender(src, "erl");
  const cpp = xarT15TestRender(src, "cpp");
  const noM = (
    al_truthy(xarT15TestNoMarkersP(py))
      ? (
        al_truthy(xarT15TestNoMarkersP(js))
          ? (
            al_truthy(xarT15TestNoMarkersP(ts))
              ? (
                al_truthy(xarT15TestNoMarkersP(rs))
                  ? (
                    al_truthy(xarT15TestNoMarkersP(go))
                      ? (al_truthy(xarT15TestNoMarkersP(erl)) ? xarT15TestNoMarkersP(cpp) : null)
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
  const okPy = xarStRunPy(td, "t15-param-py", py, "print(use_to_str())", "42");
  const okJs = xarStRunJs(td, "t15-param-js", js, "console.log(useToStr());", "42");
  const okTs = xarStRunTs(td, "t15_param_ts", ts, "console.log(useToStr());", "42");
  const okErlLive = xarStRunErl(
    td,
    "t15-param-erl",
    erl,
    "{alien_mod:use_to_str(),alien_mod:use_to_bool(),alien_mod:use_pair_bool()}",
    "{\"42\",true,[42|true]}"
  );
  const okRs = xarT15TestRunRust(td, "t15_param_rs", "", rs, "fn main() { println!(\"{}|{}\", use_to_str(), <(i64, String) as Convert<String>>::convert((1, String::from(\"b\")))); }\n", "42|1,b");
  const sk = xarT15TestCheckSk(td, "t15_param", src, ["protocol Convert", "Convert_i64_str"], ["interface Convert", "ConvertI64Str"]);
  const cmp = xarT15TestCheckCompact(src, [
    "(impl ((a Show) (b Show)) (Convert (pair a b) str)",
    ":where (Convert a str)",
    "(cons 1 (convert 42))"
  ], ["(impl ((a show) (b show)) (convert (pair a b) str)", ":where (convert a str)"]);
  return xarStMWithVal(
    td,
    (goOk(goErr, "t15_param.go", go, "go"))(
      erlOk(erlErr, "alien_mod.erl", erl, "erl"),
      cppOk(cppErr, "t15_param.cpp", cpp, "cpp")
    ),
    (() => {
      const ok = (
        al_truthy(noM)
          ? (
            al_truthy(okPy)
              ? (
                al_truthy(okJs)
                  ? (
                    al_truthy(okTs)
                      ? (
                        al_truthy(okRs)
                          ? (
                            al_truthy(okErlLive)
                              ? (
                                al_truthy(goOk)
                                  ? (al_truthy(erlOk) ? (al_truthy(cppOk) ? (al_truthy(al_at(sk, 0n)) ? cmp : null) : null) : null)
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
      return xarStReport(
        "t15-param-impl-ctor",
        ok,
        (
          al_truthy(ok)
            ? "parameterized Convert (pair a b) str, :where generic, and cons want across all 10 targets + live py/js/ts/rust/erl ok"
            : (xarStMFlags(
              "nom"(noM),
              "py"(okPy),
              "js"(okJs),
              "ts"(okTs),
              "rs"(okRs),
              "erl-live"(okErlLive),
              "cmp"(cmp)
            ) + " " + xarStMOkstrs("go"(goOk, goErr), "erl"(erlOk, erlErr), "cpp"(cppOk, cppErr)) + al_at(sk, 1n))
        )
      );
    })()
  );
}

/** Full typed structural record fixture exercising unsorted keys, optional absent, present nil, open numeric key, and !record. */
// local
/** @returns {string} */
function xarT15TestRecSrc() {
  return ("(type Cfg (record (:port i64) (:host str) (:tls (? bool)) (:timeout :opt i64) (:note :opt (? str))))\n" + "(def mk-absent () -> Cfg (map ':host \"127.0.0.1\" ':port 8080 ':tls nil))\n" + "(def mk-present () -> Cfg (map ':host \"127.0.0.1\" ':port 8080 ':tls t ':timeout 250 ':note nil))\n" + "(def read-host ((c Cfg)) -> str (get c ':host))\n" + "(def read-opt-timeout ((c Cfg)) -> (? i64) (get c ':timeout))\n" + "(def read-opt-note ((c Cfg)) -> (? str) (get c ':note))\n" + "(def read-timeout-or ((c Cfg)) -> i64 (get-or c ':timeout 5000))\n" + "(def read-tls-or ((c Cfg)) -> (? bool) (get-or c ':tls t))\n" + "(def read-note-or ((c Cfg)) -> (? str) (get-or c ':note \"fb\"))\n" + "(def open-host ((m (record (:host str) &open))) -> str (get m ':host))\n" + "(def (row-host r) ((m (record (:host str) &open r))) -> str (get m ':host))\n" + "(def mk-open () -> (record (:host str) &open) (map ':host \"srv\" 99 \"extra\"))\n" + "(def read-open-num ((m (record (:host str) &open))) -> any (get m 99))\n" + "(def keep-uniq ((c (!record (:host str) (:port i64)))) -> (!record (:host str) (:port i64)) c)\n" + "(def uniq-host ((c (!record (:host str) (:port i64)))) -> str (get c ':host))\n" + "(def mk-uniq () -> (!record (:host str) (:port i64)) (map ':host \"u\" ':port 9000))\n");
}

/** Go and C++20 live-executable record fixture using universal map returns compatible with heterogeneous AlMap/map[any]any. */
// local
/** @returns {string} */
function xarT15TestRecNativeSrc() {
  return ("(type Cfg (record (:port i64) (:host str) (:tls (? bool)) (:timeout :opt i64) (:note :opt (? str))))\n" + "(def mk-absent () -> Cfg (map ':host \"127.0.0.1\" ':port 8080 ':tls nil))\n" + "(def mk-present () -> Cfg (map ':host \"127.0.0.1\" ':port 8080 ':tls t ':timeout 250 ':note nil))\n" + "(def read-host ((c Cfg)) -> any (get c ':host))\n" + "(def opt-timeout-nil-p ((c Cfg)) -> i64 (if (null (get c ':timeout)) 1 0))\n" + "(def opt-note-nil-p ((c Cfg)) -> i64 (if (null (get c ':note)) 1 0))\n" + "(def read-timeout-or ((c Cfg)) -> any (get-or c ':timeout 5000))\n" + "(def tls-or-nil-p ((c Cfg)) -> i64 (if (null (get-or c ':tls t)) 1 0))\n" + "(def note-or-nil-p ((c Cfg)) -> i64 (if (null (get-or c ':note \"fb\")) 1 0))\n" + "(def open-host ((m (record (:host str) &open))) -> any (get m ':host))\n" + "(def (row-host r) ((m (record (:host str) &open r))) -> any (get m ':host))\n" + "(def mk-open () -> (record (:host str) &open) (map ':host \"srv\" 99 \"extra\"))\n" + "(def read-open-num ((m (record (:host str) &open))) -> any (get m 99))\n" + "(def keep-uniq ((c (!record (:host str) (:port i64)))) -> (!record (:host str) (:port i64)) c)\n" + "(def uniq-host ((c (!record (:host str) (:port i64)))) -> any (get c ':host))\n" + "(def mk-uniq () -> (!record (:host str) (:port i64)) (map ':host \"u\" ':port 9000))\n");
}

/** Rust live-executable record signature fixture checking closed, open, row-polymorphic, and !record types. */
// local
/** @returns {string} */
function xarT15TestRecRsSrc() {
  return ("(type Cfg (record (:port i64) (:host str) (:tls (? bool)) (:timeout :opt i64) (:note :opt (? str))))\n" + "(def keep-cfg ((c Cfg)) -> Cfg c)\n" + "(def keep-open ((m (record (:host str) &open))) -> (record (:host str) &open) m)\n" + "(def (keep-row r) ((m (record (:host str) &open r))) -> (record (:host str) &open r) m)\n" + "(def keep-uniq ((c (!record (:host str) (:port i64)))) -> (!record (:host str) (:port i64)) c)\n");
}

/** Check canonical record type spellings and annotations across the 7 core code targets. */
// local
/** @param {string} py @param {string} js @param {string} ts @param {string} rs @param {string} go @param {string} erl @param {string} cpp @returns {boolean} */
function xarT15TestRecTextOk(py, js, ts, rs, go, erl, cpp) {
  return (
    al_truthy(xarT15TestNoMarkersP(py))
      ? (
        al_truthy(xarT15TestNoMarkersP(js))
          ? (
            al_truthy(xarT15TestNoMarkersP(ts))
              ? (
                al_truthy(xarT15TestNoMarkersP(rs))
                  ? (
                    al_truthy(xarT15TestNoMarkersP(go))
                      ? (
                        al_truthy(xarT15TestNoMarkersP(erl))
                          ? (
                            al_truthy(xarT15TestNoMarkersP(cpp))
                              ? (
                                al_truthy(xarHasAll(
                                  py,
                                  "Annotated[dict[_AlSym, Any], \"record :host",
                                  ":timeout",
                                  "Annotated[dict[Any, Any], \"record :host",
                                  "open",
                                  "@unique"
                                ))
                                  ? (
                                    al_truthy(xarHasAll(js, "Map<symbol, *>", "@unique"))
                                      ? (
                                        al_truthy(xarHasAll(
                                          ts,
                                          "AlRecord<{ \":host\": string; \":note\"?: string | null; \":port\": bigint; \":timeout\"?: bigint | null; \":tls\": boolean | null }>",
                                          "ReadonlyMap<unknown, unknown>",
                                          "/** @unique */"
                                        ))
                                          ? (
                                            al_truthy(xarHasAll(rs, "HashMap<Val, Val> /* record {:host: String", "/* record {:host: String} open */"))
                                              ? (
                                                al_truthy(xarHasAll(go, "map[any]any /* record {:host string", "/* record {:host string} open */"))
                                                  ? (
                                                    al_truthy(xarHasAll(erl, "#{':host' := string()", "':timeout' => integer()", "_ => term()"))
                                                      ? xarHasAll(cpp, "AlMap /* record {:host: std::string", "/* record {:host: std::string} open */")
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
}

/** Build the Rust driver exercising closed, open (with numeric key), row-polymorphic, and unique records. */
// local
/** @returns {string} */
function xarT15TestRecRsTail() {
  return ("fn main() {\n" + "    let mut c = HashMap::new();\n" + "    c.insert(Val::Sym(\":host\"), Val::Str(\"127.0.0.1\"));\n" + "    c.insert(Val::Sym(\":port\"), Val::Int(8080));\n" + "    c.insert(Val::Sym(\":tls\"), Val::Nil);\n" + "    let mut o = HashMap::new();\n" + "    o.insert(Val::Sym(\":host\"), Val::Str(\"srv\"));\n" + "    o.insert(Val::Int(99), Val::Str(\"extra\"));\n" + "    let mut u = HashMap::new();\n" + "    u.insert(Val::Sym(\":host\"), Val::Str(\"u\"));\n" + "    u.insert(Val::Sym(\":port\"), Val::Int(9000));\n" + "    let c2 = keep_cfg(c);\n" + "    let o2 = keep_open(o.clone());\n" + "    let r2 = keep_row(o);\n" + "    let u2 = keep_uniq(u);\n" + "    println!(\"{}|{}|{}|{}\", c2.len(), o2.len(), r2.len(), u2.len());\n" + "}\n");
}

/** Build the C++20 main driver verifying optional absent, present nil, get-or presence, open numeric key, and !record. */
// local
/** @returns {string} */
function xarT15TestRecCppTail() {
  return ("#include <iostream>\n" + "int main() {\n" + "  auto a = mk_absent();\n" + "  auto b = mk_present();\n" + "  auto o = mk_open();\n" + "  auto u = keep_uniq(mk_uniq());\n" + "  std::cout << static_cast<std::string>(read_host(a))\n" + "            << \"|\" << opt_timeout_nil_p(a) << \"|\" << opt_note_nil_p(b)\n" + "            << \"|\" << static_cast<int64_t>(read_timeout_or(a))\n" + "            << \"|\" << static_cast<int64_t>(read_timeout_or(b))\n" + "            << \"|\" << tls_or_nil_p(a) << \"|\" << note_or_nil_p(b)\n" + "            << \"|\" << static_cast<std::string>(open_host(o))\n" + "            << \"|\" << static_cast<std::string>(row_host(o))\n" + "            << \"|\" << static_cast<std::string>(read_open_num(o))\n" + "            << \"|\" << static_cast<std::string>(uniq_host(u)) << \"\\n\";\n" + "  return 0;\n" + "}\n");
}

/** Run the Python, JS, TS (Node + optional strict tsc), and Erlang live record checks. */
// local
/** @param {string} py @param {string} js @param {string} ts @param {string} erl @caps (!io !fs !exec) */
function xarT15TestRecDyn(td, py, js, ts, erl) {
  const pyDrv = ("a = mk_absent(); b = mk_present(); o = mk_open(); u = keep_uniq(mk_uniq())\n" + "print('|'.join([read_host(a), str(read_opt_timeout(a) is None), str(read_opt_note(b) is None), " + "str(read_timeout_or(a)), str(read_timeout_or(b)), str(read_tls_or(a) is None), str(read_note_or(b) is None), " + "open_host(o), row_host(o), str(read_open_num(o)), uniq_host(u)]))");
  const jsDrv = ("const a = mkAbsent(), b = mkPresent(), o = mkOpen(), u = keepUniq(mkUniq());\n" + "console.log([readHost(a), String(readOptTimeout(a) == null), String(readOptNote(b) === null), " + "String(readTimeoutOr(a)), String(readTimeoutOr(b)), String(readTlsOr(a) === null), String(readNoteOr(b) === null), " + "openHost(o), rowHost(o), String(readOpenNum(o)), uniqHost(u)].join('|'));");
  const tsDrv = ("const a = mkAbsent(), b = mkPresent(), o = mkOpen(), u = keepUniq(mkUniq());\n" + "console.log([readHost(a), String(readOptTimeout(a) === null), String(readOptNote(b) === null), " + "String(readTimeoutOr(a)), String(readTimeoutOr(b)), String(readTlsOr(a) === null), String(readNoteOr(b) === null), " + "openHost(o), rowHost(o), String(readOpenNum(o)), uniqHost(u)].join('|'));");
  const erlExpr = ("begin A = alien_mod:mk_absent(), B = alien_mod:mk_present(), O = alien_mod:mk_open(), U = alien_mod:keep_uniq(alien_mod:mk_uniq()), " + "{alien_mod:read_host(A), alien_mod:read_opt_timeout(A), alien_mod:read_opt_note(B), " + "alien_mod:read_timeout_or(A), alien_mod:read_timeout_or(B), alien_mod:read_tls_or(A), alien_mod:read_note_or(B), " + "alien_mod:open_host(O), alien_mod:row_host(O), alien_mod:read_open_num(O), alien_mod:uniq_host(U)} end");
  const okPy = xarStRunPy(td, "t15-rec-py", py, pyDrv, "127.0.0.1|True|True|5000|250|True|True|srv|srv|extra|u");
  const okJs = xarStRunJs(td, "t15-rec-js", js, jsDrv, "127.0.0.1|true|true|5000|250|true|true|srv|srv|extra|u");
  const okTs = xarStRunTs(td, "t15_rec_ts", ts, tsDrv, "127.0.0.1|true|true|5000|250|true|true|srv|srv|extra|u");
  const okErl = xarStRunErl(
    td,
    "t15-rec-erl",
    erl,
    erlExpr,
    "{\"127.0.0.1\",nil,nil,5000,250,nil,nil,\"srv\",\"srv\",\"extra\",\"u\"}"
  );
  const [okTsc, tscErr] = xarT15TestCheckTsc(td, "t15_rec", ts);
  return [
    (
      al_truthy(okPy)
        ? (al_truthy(okJs) ? (al_truthy(okTs) ? (al_truthy(okTsc) ? okErl : null) : null) : null)
        : null
    ),
    (xarStMFlags("py"(okPy), "js"(okJs), "ts"(okTs), "erl"(okErl)) + " tsc=" + xarOkstr(okTsc, tscErr))
  ];
}

/** Self-test: structural records (optional absent, present nil, get-or presence, open numeric key, !record) across 10 targets. */
// local
/** @caps (!io !fs !exec) @returns {boolean} */
function xarT15TestRecRun(td) {
  const src = xarT15TestRecSrc();
  const nsrc = xarT15TestRecNativeSrc();
  const rsrc = xarT15TestRecRsSrc();
  const py = xarT15TestRender(src, "py");
  const js = xarT15TestRender(src, "js");
  const ts = xarT15TestRender(src, "ts");
  const rs = xarT15TestRender(src, "rust");
  const go = xarT15TestRender(src, "go");
  const erl = xarT15TestRender(src, "erl");
  const cpp = xarT15TestRender(src, "cpp");
  const goNat = xarT15TestRender(nsrc, "go");
  const cppNat = xarT15TestRender(nsrc, "cpp");
  const rsNat = xarT15TestRender(rsrc, "rust");
  const rsHdr = "use std::collections::HashMap;\n#[derive(Clone, Debug, PartialEq, Eq, Hash)]\npub enum Val { Sym(&'static str), Int(i64), Str(&'static str), Nil }\n";
  const goBody = ("a := mkAbsent(); b := mkPresent(); o := mkOpen(); u := keepUniq(mkUniq())\n" + "fmt.Printf(\"%v|%d|%d|%v|%v|%d|%d|%v|%v|%v|%v\\n\", " + "readHost(a), optTimeoutNilP(a), optNoteNilP(b), readTimeoutOr(a), readTimeoutOr(b), " + "tlsOrNilP(a), noteOrNilP(b), openHost(o), rowHost(o), readOpenNum(o), uniqHost(u))");
  const dyn = xarT15TestRecDyn(td, py, js, ts, erl);
  const okGo = xarT15TestRunGo(td, "t15rec", goNat, goBody, "127.0.0.1|1|1|5000|250|1|1|srv|srv|extra|u");
  const okCpp = xarStRunCppOne(
    td,
    "t15_rec_cpp",
    cppNat,
    xarT15TestRecCppTail(),
    "127.0.0.1|1|1|5000|250|1|1|srv|srv|extra|u"
  );
  const okRs = xarT15TestRunRust(td, "t15_rec_rs", rsHdr, rsNat, xarT15TestRecRsTail(), "3|2|2|2");
  const txt = xarT15TestRecTextOk(py, js, ts, rs, go, erl, cpp);
  const sk = xarT15TestCheckSk(td, "t15_rec", src, ["[AnyHashable: Any] /* record", "open", "inout"], ["Map<Any, Any?> /* record", "open"]);
  const cmp = xarT15TestCheckCompact(src, [
    "(record (:port i64) (:host str)",
    "(:timeout :opt i64)",
    "(:note :opt (? str))",
    "&open",
    "(!record (:host str) (:port i64))",
    "(get-or c ':timeout 5000)"
  ], [
    "(record",
    "(:port i64)",
    "(:host str)",
    "(:timeout :opt i64)",
    "&open",
    "(!record (:host str) (:port i64))"
  ]);
  const ok = (
    al_truthy(al_at(dyn, 0n))
      ? (
        al_truthy(okGo)
          ? (
            al_truthy(okCpp)
              ? (al_truthy(okRs) ? (al_truthy(txt) ? (al_truthy(al_at(sk, 0n)) ? cmp : null) : null) : null)
              : null
          )
          : null
      )
      : null
  );
  return xarStReport(
    "t15-records",
    ok,
    (
      al_truthy(ok)
        ? "records (optional absent/present nil, get-or presence, open numeric key, &open r, !record) across all 10 targets + live py/js/ts/erl/go/cpp/rust ok"
        : (al_at(dyn, 1n) + xarStMFlags("go"(okGo), "cpp"(okCpp), "rs"(okRs), "txt"(txt), "cmp"(cmp)) + al_at(sk, 1n))
    )
  );
}

/** Assert that rendering `src` fails closed with an error containing `needle` for every language in `langs`. */
// local
/** @param {string} src @param {string} needle @caps !try @returns {boolean} */
function xarT15TestDiagRaisesAll(src, langs, needle) {
  if ((langs === null)) {
    return true;
  } else {
    const [ok, msg] = xarT15TestTryRender(src, head(langs));
    if (((!al_truthy(ok)) && al_truthy(xarStrContainsP(msg, needle)))) {
      return xarT15TestDiagRaisesAll(src, tail(langs), needle);
    } else {
      return null;
    }
  }
}

/** Self-test: fail-closed erasure collision, return-only ambiguity, and duplicate record key diagnostics. */
// local
/** @caps (!io !try) @returns {boolean} */
function xarT15TestDiagRun() {
  const colLblSrc = ("(struct foo-bar (x i64))\n" + "(struct foo_bar (x i64))\n" + "(trait (Convert a b) (convert ((x a)) -> b))\n" + "(impl (Convert foo-bar str) (def convert ((x foo-bar)) -> str (str \"a\")))\n" + "(impl (Convert foo_bar str) (def convert ((x foo_bar)) -> str (str \"b\")))\n");
  const colNatSrc = ("(type AliasI64 i64)\n" + "(trait (Convert a b) (convert ((x a)) -> b))\n" + "(impl (Convert i64 str) (def convert ((x i64)) -> str (str \"a\")))\n" + "(impl (Convert AliasI64 str) (def convert ((x AliasI64)) -> str (str \"b\")))\n");
  const ambigSrc = ("(trait (Convert a b) (convert ((x a)) -> b))\n" + "(impl (Convert i64 str) (def convert ((x i64)) -> str (str \"42\")))\n" + "(impl (Convert i64 f64) (def convert ((x i64)) -> f64 42.5))\n" + "(def ambig () (convert 42))\n");
  const dupRecSrc = "(def bad-rec ((r (record (:host str) (:host i64)))) -> i64 0)\n";
  const all9 = ["py", "js", "ts", "rust", "go", "erl", "cpp", "swift", "kotlin"];
  const okColLbl = xarT15TestDiagRaisesAll(colLblSrc, ["py", "js", "ts", "go", "erl", "swift", "kotlin"], "collide after erasure in ");
  const okColNat = xarT15TestDiagRaisesAll(colNatSrc, ["rust", "cpp"], "collide after erasure in ");
  const okAmbig = xarT15TestDiagRaisesAll(ambigSrc, all9, "needs an explicit witness in ");
  const okAmbigCmp = (() => {
    const [ok, _o] = xarT15TestTryRender(ambigSrc, "compact");
    return ok;
  })();
  const okDup = xarT15TestDiagRaisesAll(dupRecSrc, all9, "duplicate record key");
  const rowSrc = "(def (f r) ((x r) (c (record (:host str) &open r))) -> str (get c ':host))";
  const okRow = xarT15TestDiagRaisesAll(rowSrc, all9, "also occurs as a value type");
  const helpers = ("(trait (Dual a b) (m-fast ((x a)) -> b) (m_fast ((x a)) -> b))\n" + "(impl (Dual i64 str) (def m-fast ((x i64)) -> str \"dash\") (def m_fast ((x i64)) -> str \"under\"))\n");
  const okHelpers = xarT15TestDiagRaisesAll(helpers, ["py"], "collide after erasure in ");
  const aliasSrc = ("(type ResultText str)\n(trait (Convert a b) (convert ((x a)) -> b))\n" + "(impl (Convert i64 ResultText) (def convert ((x i64)) -> ResultText \"ok\"))\n" + "(def use-alias () -> ResultText (convert 1))\n");
  const okAlias = (() => {
    const [pass, _out] = xarT15TestTryRender(aliasSrc, "ts");
    return pass;
  })();
  const ok = (
    al_truthy(okColLbl)
      ? (
        al_truthy(okColNat)
          ? (
            al_truthy(okAmbig)
              ? (
                al_truthy(okAmbigCmp)
                  ? (al_truthy(okDup) ? (al_truthy(okRow) ? (al_truthy(okHelpers) ? okAlias : null) : null) : null)
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
  return xarStReport(
    "t15-diagnostics",
    ok,
    (
      al_truthy(ok)
        ? "erasure collision (label + native alias), return-only ambiguity (9 targets, compact kept), and duplicate record key fail closed"
        : ("diag:" + xarStMFlags(
          "col-lbl"(okColLbl),
          "col-nat"(okColNat),
          "ambig"(okAmbig),
          "ambig-cmp"(okAmbigCmp),
          "dup"(okDup)
        ))
    )
  );
}

/** Render both record-call fixtures on every target so row and refinement metadata reach their type printers. */
// local
/** @caps !io @returns {boolean} */
function xarT15TestRecordCalls() {
  const portSrc = ("(type Port (i64 port (>= port 1)))\n" + "(def f ((c (record (:port Port)))) -> i64 1)\n" + "(def use-port () -> i64 (f (map ':port 80)))\n" + "(def make-cfg () -> (record (:port Port)) (map ':port 80))\n");
  const rowSrc = ("(def (with-host r) ((cfg (record (:host str) &open r)) (h str))\n" + "  -> (record (:host str) &open r) (put cfg ':host h))\n" + "(def use-host () (get (with-host (map ':host \"a\" ':port 1) \"b\") ':port))\n");
  const langs = ["py", "js", "ts", "rust", "go", "erl", "cpp", "swift", "kotlin", "compact-ast"];
  const check = ((src) => {
    return xarAllP(
      langs,
      ((lang) => {
        return xarT15TestNoMarkersP(xarT15TestRender(src, lang));
      })
    );
  });
  return (
    al_truthy(xarStReport("t15-record-refinement-call", check(portSrc), "refinement binder shares its alias name"))
      ? xarStReport(
        "t15-record-row-call",
        check(rowSrc),
        "row-polymorphic record call across all 10 targets"
      )
      : null
  );
}

/** Check that C++ aliases and flattened witness names get an explicit collision diagnostic. */
// local
/** @caps (!io !try) @returns {boolean} */
function xarT15TestCppCollisions() {
  const aliasSrc = ("(trait (Conv a b) (conv ((p a)) -> b))\n" + "(impl (Conv i64 int) (def conv ((p i64)) -> int 1))\n" + "(impl (Conv i64 i64) (def conv ((p i64)) -> i64 2))\n");
  const labelSrc = ("(struct x (v i64)) (struct x_y (v i64)) (struct y_z (v i64)) (struct z (v i64))\n" + "(trait (C a b) (cc ((p a) (q b)) -> i64))\n" + "(impl (C x y_z) (def cc ((p x) (q y_z)) -> i64 1))\n" + "(impl (C x_y z) (def cc ((p x_y) (q z)) -> i64 2))\n" + "(def main () (list (cc (x 1) (y_z 2)) (cc (x_y 1) (z 2))))\n");
  const needle = "collide after erasure in cpp";
  const aliasOk = xarT15TestDiagRaisesAll(aliasSrc, ["cpp"], needle);
  const labelOk = xarT15TestDiagRaisesAll(labelSrc, ["cpp"], needle);
  return xarStReport(
    "t15-cpp-collisions",
    (al_truthy(aliasOk) ? labelOk : null),
    xarStMFlags("int-alias"(aliasOk), "witness-label"(labelOk))
  );
}

/** Compile and execute a C++ constraint using a module-qualified associated type and method. */
// local
/** @caps (!io !fs !exec) @returns {boolean} */
function xarT15TestCppQualifiedProjection(td) {
  const src = ("(module sq (export Seq hd Elem)\n" + "  (trait (Seq c) (:type Elem) (hd ((xs c)) -> Elem))\n" + "  (impl (Seq i64) (:type Elem i64) (def hd ((xs i64)) -> i64 3)))\n" + "(import sq)\n" + "(def (g c :where (sq/Seq c) (= (sq/Elem c) i64)) ((xs c)) -> i64 (sq/hd xs))\n" + "(import sq :as s)\n" + "(def (from-alias c :where (s/Seq c) (= (s/Elem c) i64)) ((xs c)) -> i64 (s/hd xs))\n");
  const code = xarT15TestRender(src, "cpp");
  const textOk = xarHasAll(code, "std::same_as<typename sq::Seq<C>::Elem, int64_t>", "return sq::Seq<C>::hd(xs);");
  const runOk = xarStRunCppOne(
    td,
    "t15_cpp_qualified_projection",
    code,
    "#include <iostream>\nint main() { std::cout << g(int64_t{1}) << '|' << from_alias(int64_t{2}) << '\\n'; }",
    "3|3"
  );
  return xarStReport(
    "t15-cpp-qualified-projection",
    (al_truthy(textOk) ? runOk : null),
    xarStMFlags("text"(textOk), "cpp"(runOk))
  );
}

/** Run Wave-T15 renderer self-tests, including the merge-review regressions. */
/** @caps (!io !fs !exec !try) @returns {boolean} */
function xarT15TestRun(td) {
  const ok1 = xarT15TestConvRun(td);
  const ok2 = xarT15TestSeqRun(td);
  const ok3 = xarT15TestParamRun(td);
  const ok4 = xarT15TestRecRun(td);
  const ok5 = xarT15TestDiagRun();
  const ok6 = xarT15TestRecordCalls();
  const ok7 = xarT15TestCppCollisions();
  const ok8 = xarT15TestCppQualifiedProjection(td);
  return (
    al_truthy(ok1)
      ? (
        al_truthy(ok2)
          ? (
            al_truthy(ok3)
              ? (
                al_truthy(ok4)
                  ? (al_truthy(ok5) ? (al_truthy(ok6) ? (al_truthy(ok7) ? ok8 : null) : null) : null)
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
}

