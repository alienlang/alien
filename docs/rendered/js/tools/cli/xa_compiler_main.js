// [Alien pure view (js) | 22 fns, 1 structs | 6 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const al_str = (x) => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x) => (x ? true : null); // Alien predicates return true or null (nil)
function al_equal(a, b) { // equal: structural; returns true or null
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
function al_len(v) { // len: strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
function al_sub(s, i, j) { // sub: byte-string slice. APPROXIMATE: a cut inside a multi-byte character decodes to U+FFFD (JS strings cannot hold raw bytes)
  if (typeof s !== "string") return s.slice(al_idx(i), al_idx(j));
  return new TextDecoder().decode(al_bytes(s).slice(al_idx(i), al_idx(j)));
}
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/**
 * The compiler entry points reachable through `--call` and their arities (every name `build/alien`, `alien-fuzz`,
 * `alien-ir-verify`, `alien-self-test`, the Makefile and the tests pass); entries are invoked by direct calls in
 * `xacm-invoke`, never as first-class closures.
 */
// local
/** @returns {readonly unknown[]} */
function xacmEntries() {
  return [
    cons("xa-compile-air-obj-cli", 0n),
    cons("xa-acr-compile-a64-obj-cli", 0n),
    cons("xa-acr-compile-x64-obj-cli", 0n),
    cons("xa-obj-wasm-selftest-cli", 0n),
    cons("xa-qs-min-cells", 0n),
    cons("xa-compile-air-m4b-elf-packed", 1n),
    cons("xa-compile-air-m4b-elf-o2", 1n),
    cons("xa-compile-air-m4b-elf", 1n),
    cons("xa-compile-air-m4b-elf-contracts", 1n),
    cons("xa-compile-air-m4b-elf-contracts-o2", 1n),
    cons("xa-compile-air-m4b-elf-full-prof", 8n),
    cons("xa-compile-air-m4b-elf-dbg", 9n),
    cons("xa-compile-air-m4b-elf-eval", 1n),
    cons("xa-compile-air-a64-to-elf-packed", 1n),
    cons("xa-compile-air-a64-to-elf-o2", 1n),
    cons("xa-compile-air-a64-to-elf-full-prof", 8n),
    cons("xa-compile-air-a64-elf-dbg", 9n),
    cons("xa-acr-compile-elf-packed", 1n),
    cons("xa-acr-compile-elf-rt-qos-packed", 1n),
    cons("xa-acr-compile-elf-o2-packed", 1n),
    cons("xa-acr-compile-elf-o2-rt-qos-packed", 1n),
    cons("xa-acr-compile-elf-coop-packed", 1n),
    cons("xa-acr-compile-elf-coop-rt-qos-packed", 1n),
    cons("xa-acr-compile-elf-opts", 7n),
    cons("xa-acr-compile-a64-elf-packed", 1n),
    cons("xa-acr-compile-a64-elf-rt-qos-packed", 1n),
    cons("xa-acr-compile-a64-elf-o2-packed", 1n),
    cons("xa-acr-compile-a64-elf-o2-rt-qos-packed", 1n),
    cons("xa-acr-compile-a64-elf-coop-packed", 1n),
    cons("xa-acr-compile-a64-elf-coop-rt-qos-packed", 1n),
    cons("xa-acr-compile-a64-elf-opts", 7n),
    cons("xa-expand-program-source", 1n),
    cons("xa-expand-program-source-cacheable", 1n),
    cons("xa-expand-program", 1n),
    cons("xa-expand-module-private-macros-source", 1n),
    cons("xa-xao-macro-prelude-srcs", 1n),
    cons("xa-xao-expand-unit", 3n),
    cons("xa-xao-expand-unit-xme", 3n),
    cons("xa-xao-iface", 1n),
    cons("xa-xao-iface-with", 2n),
    cons("xa-xao-iface-with-xme", 2n),
    cons("xa-xao-iface-xme", 1n),
    cons("xa-compile-xao-air-x64", 3n),
    cons("xa-compile-xao-air-x64-xme", 3n),
    cons("xa-compile-rt-xao-air-x64", 0n),
    cons("xa-compile-stdlib-xao-air-x64", 0n),
    cons("xa-compile-xao7-air-x64", 3n),
    cons("xa-compile-xao7-air-x64-xme", 3n),
    cons("xa-compile-rt-xao7-air-x64", 0n),
    cons("xa-compile-stdlib-xao7-air-x64", 0n),
    cons("xa-compile-xao-a64", 3n),
    cons("xa-compile-xao-a64-xme", 3n),
    cons("xa-compile-rt-xao-a64", 0n),
    cons("xa-compile-stdlib-xao-a64", 0n),
    cons("xa-compile-xao7-a64", 3n),
    cons("xa-compile-xao7-a64-xme", 3n),
    cons("xa-compile-rt-xao7-a64", 0n),
    cons("xa-compile-stdlib-xao7-a64", 0n),
    cons("xa-emit-air-text", 4n),
    cons("xa-emit-air-l-text", 4n),
    cons("xa-unix-daemon-serve-air", 1n),
    cons("xa-dump-air-mir-to", 2n),
    cons("xa-dump-air-m4b-mir-to", 2n),
    cons("xa-dump-air-mir-o2-to", 2n),
    cons("xa-check-enc-sizes", 1n),
    cons("xa-assemble-raw-ir-elf", 1n),
    cons("xa-emit-raw-ir-gas-to", 2n),
    cons("xa-emit-gas", 3n),
    cons("xa-emit-elf-packed", 3n),
    cons("xa-gcd-run", 7n),
    cons("xa-be-x64-stub-hoist", 4n),
    cons("xa-peephole-o2", 1n),
    cons("xa-peep-op-modifies-reg-p", 2n)
  ];
}

/** Find the entry named `name`, or nil when `--call` names a function outside the table. */
// local
/** @param {readonly unknown[]} es @param {string} name @returns {unknown} */
function xacmFind(es, name) {
  if ((es === null)) {
    return null;
  } else if (al_equal(head(head(es)), name)) {
    return head(es);
  } else {
    return xacmFind(tail(es), name);
  }
}

/** Comma-separated list of every dispatchable entry name, for the unknown `--call` diagnostic. */
// local
/** @param {readonly unknown[]} es @param {string} acc @returns {string} */
function xacmNames(es, acc) {
  if ((es === null)) {
    return acc;
  } else {
    return xacmNames(tail(es), (al_equal(acc, "") ? head(head(es)) : (acc + ", " + head(head(es)))));
  }
}

/** Trim leading and trailing spaces, tabs and carriage returns (the runtime manifest reader's whitespace set). */
// local
/** @param {string} s @returns {string} */
function xacmTrim(s) {
  const n = al_len(s);
  const b = xacmTrimLeft(s, 0n, n);
  const e = xacmTrimRight(s, b, n);
  return al_sub(s, b, e);
}

/** First index at or after `i` that is not manifest whitespace. */
// local
/** @param {string} s @param {bigint} i @param {bigint} n @returns {bigint} */
function xacmTrimLeft(s, i, n) {
  if (((i < n) && al_truthy(xacmWsP(al_at(s, i))))) {
    return xacmTrimLeft(s, al_wrap((i + 1n)), n);
  } else {
    return i;
  }
}

/** Exclusive end index after dropping trailing manifest whitespace down to `b`. */
// local
/** @param {string} s @param {bigint} b @param {bigint} e @returns {bigint} */
function xacmTrimRight(s, b, e) {
  if (((e > b) && al_truthy(xacmWsP(al_at(s, al_wrap((e - 1n))))))) {
    return xacmTrimRight(s, b, al_wrap((e - 1n)));
  } else {
    return e;
  }
}

/** Space, tab or carriage return. */
// local
/** @param {bigint} c @returns {boolean} */
function xacmWsP(c) {
  return (al_bool((c === 32n)) || (al_bool((c === 9n)) || al_bool((c === 13n))));
}

/** Split manifest text on newlines into trimmed, non-empty, non-`#` file paths (rt_cli_aln_manifest_val rules). */
// local
/** @param {string} s @param {bigint} pos @param {bigint} n @param {readonly string[]} acc @returns {readonly string[]} */
function xacmManifestPaths(s, pos, n, acc) {
  if ((pos >= n)) {
    return reverse(acc);
  } else {
    const nl = stringFind(s, "\n", pos);
    const eol = ((nl < 0n) ? n : nl);
    const ln = xacmTrim(al_sub(s, pos, eol));
    const keep = (al_bool((al_len(ln) > 0n)) && al_bool((!(al_at(ln, 0n) === 35n))));
    return xacmManifestPaths(s, al_wrap((eol + 1n)), n, (al_truthy(keep) ? cons(ln, acc) : acc));
  }
}

/** Parse every manifest file in order and concatenate their top-level forms into one list. */
// local
/** @param {readonly string[]} paths @param {readonly unknown[]} acc @caps !fs-ro @returns {readonly unknown[]} */
function xacmManifestForms(paths, acc) {
  if ((paths === null)) {
    return reverse(acc);
  } else {
    return xacmManifestForms(tail(paths), xacmRevOnto(parseLisp(readFile(head(paths))), acc));
  }
}

/** Prepend the elements of `xs` onto `acc` in reverse order. */
// local
/** @param {readonly unknown[]} xs @param {readonly unknown[]} acc @returns {readonly unknown[]} */
function xacmRevOnto(xs, acc) {
  if ((xs === null)) {
    return acc;
  } else {
    return xacmRevOnto(tail(xs), cons(head(xs), acc));
  }
}

/** Runtime flags that take no value and that the compiler entry points read from argv themselves (or ignore). */
// local
/** @param {string} a @returns {boolean} */
function xacmBoolFlagP(a) {
  return (
    al_equal(a, "--no-typecheck") ||
    (
      al_equal(a, "--strict-types") ||
      (al_equal(a, "--gc-stats") || (al_equal(a, "--profile") || al_equal(a, "--profile-json")))
    )
  );
}

/** Runtime flags whose value the dispatcher skips (heap sizing is fixed when the object is linked). */
// local
/** @param {string} a @returns {boolean} */
function xacmSkipValFlagP(a) {
  return (al_equal(a, "--gc-size") || (al_equal(a, "--gc-thresh") || al_equal(a, "-s")));
}

/** Parsed dispatcher state: the `--call` name, reversed call arguments, output paths, `--raw` mode and first error. */
class XacmCli {
  constructor(call, argsRev, out, outElf, raw, err) {
    this.call = call;
    this.argsRev = argsRev;
    this.out = out;
    this.outElf = outElf;
    this.raw = raw;
    this.err = err;
    Object.freeze(this);
  }
}

/** Record a parse error (scanning stops at the first one). */
// local
/** @param {XacmCli} c @param {string} msg @returns {XacmCli} */
function xacmFail(c, msg) {
  return xacmCliWithErr(c, msg);
}

/** Push one call argument. */
// local
/** @param {XacmCli} c @param {unknown} v @returns {XacmCli} */
function xacmPush(c, v) {
  return xacmCliWithArgsRev(c, cons(v, xacmCliArgsRev(c)));
}

/** True when `v` is nil or a nil-terminated chain of pairs. */
// local
/** @param {unknown} v @returns {boolean} */
function xacmProperListP(v) {
  if ((v === null)) {
    return true;
  } else if (pairp(v)) {
    return xacmProperListP(tail(v));
  } else {
    return null;
  }
}

/**
 * Unwrap `--args` like rt_cli_args_list: no forms push nothing, exactly one proper list pushes each of its elements
 * as a separate call argument, anything else fails closed before dispatch.
 */
// local
/** @param {XacmCli} c @param {string} v @returns {XacmCli} */
function xacmPushArgs(c, v) {
  const forms = parseLisp(v);
  if ((forms === null)) {
    return c;
  } else if (((tail(forms) === null) && al_truthy(xacmProperListP(head(forms))))) {
    return xacmPushAll(c, head(forms));
  } else {
    return xacmFail(c, "invalid --args: expected exactly one proper list");
  }
}

/** Push every element of a parsed `--args` list as a separate call argument. */
// local
/** @param {XacmCli} c @param {unknown} vs @returns {XacmCli} */
function xacmPushAll(c, vs) {
  if (pairp(vs)) {
    return xacmPushAll(xacmPush(c, head(vs)), tail(vs));
  } else {
    return c;
  }
}

/** Scan argv up to `--` the way the packed ELF runtime does, collecting the call, its arguments and the outputs. */
// local
/** @param {readonly string[]} av @param {XacmCli} c @caps !fs-ro @returns {XacmCli} */
function xacmParse(av, c) {
  if (((av === null) || al_equal(head(av), "--") || (!(xacmCliErr(c) === null)))) {
    return c;
  } else if (al_truthy(xacmBoolFlagP(head(av)))) {
    return xacmParse(tail(av), c);
  } else if (al_equal(head(av), "--raw")) {
    return xacmParse(tail(av), xacmCliWithRaw(c, 1n));
  } else if (al_equal(head(av), "--format-program")) {
    return xacmParse(tail(av), xacmCliWithRaw(c, 2n));
  } else if ((tail(av) === null)) {
    return xacmFail(c, ("missing value for " + head(av)));
  } else {
    return xacmParse(tail(tail(av)), xacmParseKv(head(av), head(tail(av)), c));
  }
}

/** Apply one value-taking flag. */
// local
/** @param {string} a @param {string} v @param {XacmCli} c @caps !fs-ro @returns {XacmCli} */
function xacmParseKv(a, v, c) {
  if (al_equal(a, "--call")) {
    return xacmCliWithCall(c, v);
  } else if (al_equal(a, "--out")) {
    return xacmCliWithOut(c, v);
  } else if (al_equal(a, "--out-elf")) {
    return xacmCliWithOutElf(c, v);
  } else if (al_equal(a, "--aln-file-arg")) {
    return xacmPush(c, parseLisp(readFile(v)));
  } else if (al_equal(a, "--aln-manifest")) {
    const m = readFile(v);
    return xacmPush(c, xacmManifestForms(xacmManifestPaths(m, 0n, al_len(m), null), null));
  } else if ((al_equal(a, "--file-arg") || al_equal(a, "--file-arg2"))) {
    return xacmPush(c, readFile(v));
  } else if (al_equal(a, "--arg")) {
    return xacmPush(c, v);
  } else if (al_equal(a, "--int-arg")) {
    return xacmPush(c, stringToNumber(v));
  } else if (al_equal(a, "--args")) {
    return xacmPushArgs(c, v);
  } else if (al_truthy(xacmSkipValFlagP(a))) {
    return c;
  } else {
    return xacmFail(c, ("unsupported flag for an object-built compiler: " + a));
  }
}

/**
 * Write the entry's result like rt_cli_emit_result: `--out-elf` (packed chunks or bytes, mode 0755), `--out` (0644),
 * else stdout; `--raw` prints strings verbatim and `--format-program` pretty-prints a form list.
 */
// local
/** @param {XacmCli} c @param {unknown} res @caps (!io !fs) @returns {bigint} */
function xacmEmit(c, res) {
  const raw = xacmCliRaw(c);
  const text = (() => {
    if ((raw === 2n)) {
      return formatProgram(res);
    } else if (((raw === 1n) && stringp(res))) {
      return res;
    } else {
      return formatSexp(res);
    }
  });
  if ((!(xacmCliOutElf(c) === null))) {
    if (stringp(res)) {
      bytesWriteFile(res, xacmCliOutElf(c), 493n);
    } else {
      xaWriteElfRaw(xacmCliOutElf(c), res);
    }
    return 0n;
  } else if ((!(xacmCliOut(c) === null))) {
    bytesWriteFile(text(), xacmCliOut(c), 420n);
    return 0n;
  } else if (((raw === 2n) || ((raw === 1n) && stringp(res)))) {
    writeStdout(text());
    return 0n;
  } else {
    print(text());
    return 0n;
  }
}

/**
 * Call the named entry with the already arity-checked argument list `xs` (direct calls keep the module free of
 * escaping effectful closures, so no `!dyn` taint reaches the compiler's own funcalls).
 */
// local
/** @param {string} name @param {readonly unknown[]} xs @caps (!io !fs !fs-ro !exec !net !try !jit) @returns {unknown} */
function xacmInvoke(name, xs) {
  if (al_equal(name, "xa-compile-air-obj-cli")) {
    return xaCompileAirObjCli();
  } else if (al_equal(name, "xa-acr-compile-a64-obj-cli")) {
    return xaAcrCompileA64ObjCli();
  } else if (al_equal(name, "xa-acr-compile-x64-obj-cli")) {
    return xaAcrCompileX64ObjCli();
  } else if (al_equal(name, "xa-obj-wasm-selftest-cli")) {
    return xaObjWasmSelftestCli();
  } else if (al_equal(name, "xa-qs-min-cells")) {
    return xaQsMinCells();
  } else if (al_equal(name, "xa-compile-air-m4b-elf-packed")) {
    return xaCompileAirM4bElfPacked(nth(0n, xs));
  } else if (al_equal(name, "xa-compile-air-m4b-elf-o2")) {
    return xaCompileAirM4bElfO2(nth(0n, xs));
  } else if (al_equal(name, "xa-compile-air-m4b-elf")) {
    return xaCompileAirM4bElf(nth(0n, xs));
  } else if (al_equal(name, "xa-compile-air-m4b-elf-contracts")) {
    return xaCompileAirM4bElfContracts(nth(0n, xs));
  } else if (al_equal(name, "xa-compile-air-m4b-elf-contracts-o2")) {
    return xaCompileAirM4bElfContractsO2(nth(0n, xs));
  } else if (al_equal(name, "xa-compile-air-m4b-elf-full-prof")) {
    return xaCompileAirM4bElfFullProf(
      nth(0n, xs),
      nth(1n, xs),
      nth(2n, xs),
      nth(3n, xs),
      nth(4n, xs),
      nth(5n, xs),
      nth(6n, xs),
      nth(7n, xs)
    );
  } else if (al_equal(name, "xa-compile-air-m4b-elf-dbg")) {
    return xaCompileAirM4bElfDbg(
      nth(0n, xs),
      nth(1n, xs),
      nth(2n, xs),
      nth(3n, xs),
      nth(4n, xs),
      nth(5n, xs),
      nth(6n, xs),
      nth(7n, xs),
      nth(8n, xs)
    );
  } else if (al_equal(name, "xa-compile-air-m4b-elf-eval")) {
    return xaCompileAirM4bElfEval(nth(0n, xs));
  } else if (al_equal(name, "xa-compile-air-a64-to-elf-packed")) {
    return xaCompileAirA64ToElfPacked(nth(0n, xs));
  } else if (al_equal(name, "xa-compile-air-a64-to-elf-o2")) {
    return xaCompileAirA64ToElfO2(nth(0n, xs));
  } else if (al_equal(name, "xa-compile-air-a64-to-elf-full-prof")) {
    return xaCompileAirA64ToElfFullProf(
      nth(0n, xs),
      nth(1n, xs),
      nth(2n, xs),
      nth(3n, xs),
      nth(4n, xs),
      nth(5n, xs),
      nth(6n, xs),
      nth(7n, xs)
    );
  } else if (al_equal(name, "xa-compile-air-a64-elf-dbg")) {
    return xaCompileAirA64ElfDbg(
      nth(0n, xs),
      nth(1n, xs),
      nth(2n, xs),
      nth(3n, xs),
      nth(4n, xs),
      nth(5n, xs),
      nth(6n, xs),
      nth(7n, xs),
      nth(8n, xs)
    );
  } else if (al_equal(name, "xa-acr-compile-elf-packed")) {
    return xaAcrCompileElfPacked(nth(0n, xs));
  } else if (al_equal(name, "xa-acr-compile-elf-rt-qos-packed")) {
    return xaAcrCompileElfRtQosPacked(nth(0n, xs));
  } else if (al_equal(name, "xa-acr-compile-elf-o2-packed")) {
    return xaAcrCompileElfO2Packed(nth(0n, xs));
  } else if (al_equal(name, "xa-acr-compile-elf-o2-rt-qos-packed")) {
    return xaAcrCompileElfO2RtQosPacked(nth(0n, xs));
  } else if (al_equal(name, "xa-acr-compile-elf-coop-packed")) {
    return xaAcrCompileElfCoopPacked(nth(0n, xs));
  } else if (al_equal(name, "xa-acr-compile-elf-coop-rt-qos-packed")) {
    return xaAcrCompileElfCoopRtQosPacked(nth(0n, xs));
  } else if (al_equal(name, "xa-acr-compile-elf-opts")) {
    return xaAcrCompileElfOpts(
      nth(0n, xs),
      nth(1n, xs),
      nth(2n, xs),
      nth(3n, xs),
      nth(4n, xs),
      nth(5n, xs),
      nth(6n, xs)
    );
  } else if (al_equal(name, "xa-acr-compile-a64-elf-packed")) {
    return xaAcrCompileA64ElfPacked(nth(0n, xs));
  } else if (al_equal(name, "xa-acr-compile-a64-elf-rt-qos-packed")) {
    return xaAcrCompileA64ElfRtQosPacked(nth(0n, xs));
  } else if (al_equal(name, "xa-acr-compile-a64-elf-o2-packed")) {
    return xaAcrCompileA64ElfO2Packed(nth(0n, xs));
  } else if (al_equal(name, "xa-acr-compile-a64-elf-o2-rt-qos-packed")) {
    return xaAcrCompileA64ElfO2RtQosPacked(nth(0n, xs));
  } else if (al_equal(name, "xa-acr-compile-a64-elf-coop-packed")) {
    return xaAcrCompileA64ElfCoopPacked(nth(0n, xs));
  } else if (al_equal(name, "xa-acr-compile-a64-elf-coop-rt-qos-packed")) {
    return xaAcrCompileA64ElfCoopRtQosPacked(nth(0n, xs));
  } else if (al_equal(name, "xa-acr-compile-a64-elf-opts")) {
    return xaAcrCompileA64ElfOpts(
      nth(0n, xs),
      nth(1n, xs),
      nth(2n, xs),
      nth(3n, xs),
      nth(4n, xs),
      nth(5n, xs),
      nth(6n, xs)
    );
  } else if (al_equal(name, "xa-expand-program-source")) {
    return xaExpandProgramSource(nth(0n, xs));
  } else if (al_equal(name, "xa-expand-program-source-cacheable")) {
    return xaExpandProgramSourceCacheable(nth(0n, xs));
  } else if (al_equal(name, "xa-expand-program")) {
    return xaExpandProgram(nth(0n, xs));
  } else if (al_equal(name, "xa-expand-module-private-macros-source")) {
    return xaExpandModulePrivateMacrosSource(nth(0n, xs));
  } else if (al_equal(name, "xa-xao-macro-prelude-srcs")) {
    return xaXaoMacroPreludeSrcs(nth(0n, xs));
  } else if (al_equal(name, "xa-xao-expand-unit")) {
    return xaXaoExpandUnit(nth(0n, xs), nth(1n, xs), nth(2n, xs));
  } else if (al_equal(name, "xa-xao-expand-unit-xme")) {
    return xaXaoExpandUnitXme(nth(0n, xs), nth(1n, xs), nth(2n, xs));
  } else if (al_equal(name, "xa-xao-iface")) {
    return xaXaoIface(nth(0n, xs));
  } else if (al_equal(name, "xa-xao-iface-with")) {
    return xaXaoIfaceWith(nth(0n, xs), nth(1n, xs));
  } else if (al_equal(name, "xa-xao-iface-with-xme")) {
    return xaXaoIfaceWithXme(nth(0n, xs), nth(1n, xs));
  } else if (al_equal(name, "xa-xao-iface-xme")) {
    return xaXaoIfaceXme(nth(0n, xs));
  } else if (al_equal(name, "xa-compile-xao-air-x64")) {
    return xaCompileXaoAirX64(nth(0n, xs), nth(1n, xs), nth(2n, xs));
  } else if (al_equal(name, "xa-compile-xao-air-x64-xme")) {
    return xaCompileXaoAirX64Xme(nth(0n, xs), nth(1n, xs), nth(2n, xs));
  } else if (al_equal(name, "xa-compile-rt-xao-air-x64")) {
    return xaCompileRtXaoAirX64();
  } else if (al_equal(name, "xa-compile-stdlib-xao-air-x64")) {
    return xaCompileStdlibXaoAirX64();
  } else if (al_equal(name, "xa-compile-xao7-air-x64")) {
    return xaCompileXao7AirX64(nth(0n, xs), nth(1n, xs), nth(2n, xs));
  } else if (al_equal(name, "xa-compile-xao7-air-x64-xme")) {
    return xaCompileXao7AirX64Xme(nth(0n, xs), nth(1n, xs), nth(2n, xs));
  } else if (al_equal(name, "xa-compile-rt-xao7-air-x64")) {
    return xaCompileRtXao7AirX64();
  } else if (al_equal(name, "xa-compile-stdlib-xao7-air-x64")) {
    return xaCompileStdlibXao7AirX64();
  } else if (al_equal(name, "xa-compile-xao-a64")) {
    return xaCompileXaoA64(nth(0n, xs), nth(1n, xs), nth(2n, xs));
  } else if (al_equal(name, "xa-compile-xao-a64-xme")) {
    return xaCompileXaoA64Xme(nth(0n, xs), nth(1n, xs), nth(2n, xs));
  } else if (al_equal(name, "xa-compile-rt-xao-a64")) {
    return xaCompileRtXaoA64();
  } else if (al_equal(name, "xa-compile-stdlib-xao-a64")) {
    return xaCompileStdlibXaoA64();
  } else if (al_equal(name, "xa-compile-xao7-a64")) {
    return xaCompileXao7A64(nth(0n, xs), nth(1n, xs), nth(2n, xs));
  } else if (al_equal(name, "xa-compile-xao7-a64-xme")) {
    return xaCompileXao7A64Xme(nth(0n, xs), nth(1n, xs), nth(2n, xs));
  } else if (al_equal(name, "xa-compile-rt-xao7-a64")) {
    return xaCompileRtXao7A64();
  } else if (al_equal(name, "xa-compile-stdlib-xao7-a64")) {
    return xaCompileStdlibXao7A64();
  } else if (al_equal(name, "xa-emit-air-text")) {
    return xaEmitAirText(nth(0n, xs), nth(1n, xs), nth(2n, xs), nth(3n, xs));
  } else if (al_equal(name, "xa-emit-air-l-text")) {
    return xaEmitAirLText(nth(0n, xs), nth(1n, xs), nth(2n, xs), nth(3n, xs));
  } else if (al_equal(name, "xa-unix-daemon-serve-air")) {
    return xaUnixDaemonServeAir(nth(0n, xs));
  } else if (al_equal(name, "xa-dump-air-mir-to")) {
    return xaDumpAirMirTo(nth(0n, xs), nth(1n, xs));
  } else if (al_equal(name, "xa-dump-air-m4b-mir-to")) {
    return xaDumpAirM4bMirTo(nth(0n, xs), nth(1n, xs));
  } else if (al_equal(name, "xa-dump-air-mir-o2-to")) {
    return xaDumpAirMirO2To(nth(0n, xs), nth(1n, xs));
  } else if (al_equal(name, "xa-check-enc-sizes")) {
    return xaCheckEncSizes(nth(0n, xs));
  } else if (al_equal(name, "xa-assemble-raw-ir-elf")) {
    return xaAssembleRawIrElf(nth(0n, xs));
  } else if (al_equal(name, "xa-emit-raw-ir-gas-to")) {
    return xaEmitRawIrGasTo(nth(0n, xs), nth(1n, xs));
  } else if (al_equal(name, "xa-emit-gas")) {
    return xaEmitGas(nth(0n, xs), nth(1n, xs), nth(2n, xs));
  } else if (al_equal(name, "xa-emit-elf-packed")) {
    return xaEmitElfPacked(nth(0n, xs), nth(1n, xs), nth(2n, xs));
  } else if (al_equal(name, "xa-gcd-run")) {
    return xaGcdRun(nth(0n, xs), nth(1n, xs), nth(2n, xs), nth(3n, xs), nth(4n, xs), nth(5n, xs), nth(6n, xs));
  } else if (al_equal(name, "xa-be-x64-stub-hoist")) {
    return xaBeX64StubHoist(nth(0n, xs), nth(1n, xs), nth(2n, xs), nth(3n, xs));
  } else if (al_equal(name, "xa-peephole-o2")) {
    return xaPeepholeO2(nth(0n, xs));
  } else if (al_equal(name, "xa-peep-op-modifies-reg-p")) {
    return xaPeepOpModifiesRegP(nth(0n, xs), nth(1n, xs));
  } else {
    throw new Error(("alien-compiler: no dispatch for " + name));
  }
}

/** C `main` of object-built compilers: dispatch `--call <fn>` with the packed ELF runtime's argument conventions. */
/** @caps (!io !fs !fs-ro !exec !net !try !jit) @returns {bigint} */
function xaCliMain() {
  const av = sysArgv();
  const c = xacmParse((pairp(av) ? tail(av) : null), makeXacmCli(null, null, null, null, 0n, null));
  if ((!(xacmCliErr(c) === null))) {
    throw new Error(("alien-compiler: " + xacmCliErr(c)));
  } else if ((xacmCliCall(c) === null)) {
    throw new Error("alien-compiler: missing --call <fn> (object-built compiler; see tools/cli/xa_compiler_main.aln)");
  } else {
    const e = xacmFind(xacmEntries(), xacmCliCall(c));
    if ((e === null)) {
      throw new Error(("alien-compiler: --call " + xacmCliCall(c) + " is not dispatchable from an object-built compiler" + " (supported: " + xacmNames(xacmEntries(), "") + ")"));
    } else {
      const xs = reverse(xacmCliArgsRev(c));
      if ((!(al_len(xs) === tail(e)))) {
        throw new Error(("alien-compiler: --call " + head(e) + " expects " + al_str(tail(e)) + " argument(s), got " + al_str(al_len(xs))));
      } else {
        return xacmEmit(c, xacmInvoke(head(e), xs));
      }
    }
  }
}

