// [Alien pure view (js) | 14 fns, 0 structs | 8 effectful]
// effects: sys-exec=1
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const al_str = (x) => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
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
 * The --self-test usage line, counted from the live suites so it cannot drift: AIR/M4b targets, -O2 AIR targets,
 * the AIR regress jobs (each xav-air-reg3-tags source air/m4b/-O2, plus reg_gql and reg_tailfall air/m4b), AIR
 * negatives (including the 2 extra trailing-form and handler-omit checks), gcd units and stub-hoist pass units.
 */
/** @returns {string} */
function xavSelfTestUsage() {
  return ("  --self-test         Run AIR/MIR (" + al_str(xavListLen(xavAirSelfTestTargets())) + "x2+" + al_str(xavListLen(xavAirO2SelfTestTargets())) + "xO2 + " + al_str(al_wrap((al_wrap((3n * xavListLen(xavAirReg3Tags()))) + 4n))) + " regress + " + al_str(al_wrap((xavListLen(xavAirNegativeTests()) + 2n))) + " neg), " + al_str(xavListLen(xavGcdUnitCases())) + " gcd + " + al_str(xavListLen(xavShUnitCases())) + " stub-hoist + " + al_str(xavListLen(xclUnitCases())) + " ct-leaf units & encoder cross-check");
}

/** Print CLI usage and option descriptions for alien-ir-verify. */
/** @caps !io */
function xavPrintHelp() {
  print("Alien Pure Native AIR/MIR CFG Verifier & 0..179 (177-Opcode) Encoder Cross-Checker");
  print("");
  print("Usage: alien-ir-verify [options]");
  print("  --file <aln>        Dump & verify AIR-H/AIR-L CFG/SSA/P1 and x86-64/AArch64 MIR at -O1 and -O2");
  print("  --arch <arch>       Target architecture for --file: x86-64 (default) or aarch64");
  print("  --target <triple>   Alias for --arch: x86_64-linux or aarch64-linux");
  print("  --air-file <dump>   Directly verify a dumped AIR, x86-64 MIR, or AArch64 MIR S-expression file");
  print("  --verify-elf-mir <elf>  Bind a closed packed x86-64 ELF to --air-file <mir> under strict MIR policy");
  print("  --strict-unpriv     Enforce Tier B capability-free MIR policy (reject FFI, JIT, I/O, and effectful closures)");
  print("  --check-encoder     Run exhaustive opcode size + ELF64 vs GAS cross-check");
  print("  --ct-check <fn>:<i,j,...>");
  print("                      Two-level constant-time taint check of <fn> with secret parameters i,j,... over");
  print("                      AIR-L (Level A) and post-RA x86-64 or AArch64 (--arch aarch64) MIR (Level B) of --file");
  print("                      (-O1 and -O2) or --air-file (an xa-air-a64-mir-dump selects the AArch64 model)");
  print("  --ct-declassify <fn> Allow secret branches in <fn> that only select its returned value (repeatable)");
  print("  --ct-level <a|b|both> Restrict --ct-check to one level (default: both)");
  print("  --ct-leaf <elf>     Decode and audit the machine code of every hand-emitted crypto leaf symbol of a -g");
  print("                      x86-64 or AArch64 ELF: allowlisted opcodes, no secret branches or addresses, wiped");
  print("                      vector registers and stack frame at every ret");
  print("  --ct-leaf-hex <hex> Audit a raw instruction stream for --arch (default x86-64)");
  print("  --leaf <sym>        With --ct-leaf: audit exactly these symbols (repeatable, each must exist); with");
  print("                      --ct-leaf-hex: use the policy of this known leaf");
  print(xavSelfTestUsage());
  print("  --selftest          Alias for --self-test");
  print("  --jobs <N>          Parallel worker threads for --self-test (1..16, default: 8)");
  print("  --compiler <path>   Compiler binary (default: next to this executable)");
  print("  --verbose, -v       Print per-target verification details");
  print("  --help, -h          Show this help message");
  return 0n;
}

/**
 * Default helper binaries are siblings of this executable (kernel view via /proc, symlinks
 * resolved), never CWD-relative: running a tool inside an untrusted checkout must not
 * execute that checkout's build/ binaries.  Explicit --flag <path> overrides still win.
 * Find the index of the final '/' separator in a path string, or -1 if none.
 */
/** @param {string} s @param {bigint} i @returns {bigint} */
function xavLastSlash(s, i) {
  if ((i < 0n)) {
    return -1n;
  } else if ((al_at(s, i) === 47n)) {
    return i;
  } else {
    return xavLastSlash(s, al_wrap((i - 1n)));
  }
}

/** Resolve the directory containing the running verifier binary via /proc/$PPID/exe. */
/** @caps !exec */
function xavSelfDir() {
  const ex = sysExec(["/bin/sh", "-c", "/bin/readlink -f \"/proc/$PPID/exe\" 2>/dev/null"], "");
  const raw = nth(1n, ex);
  const n0 = al_len(raw);
  const out = (
    ((n0 > 0n) && (al_at(raw, al_wrap((n0 - 1n))) === 10n))
      ? al_sub(raw, 0n, al_wrap((n0 - 1n)))
      : raw
  );
  const n = al_len(out);
  if (((nth(0n, ex) === 0n) && (n > 1n) && (al_at(out, 0n) === 47n))) {
    const i = xavLastSlash(out, al_wrap((n - 1n)));
    if ((i > 0n)) {
      return al_sub(out, 0n, i);
    } else {
      return "/";
    }
  } else {
    return null;
  }
}

/** Build a sibling binary path under the verifier's own install directory. */
/** @param {string} name @returns {string} */
function xavDefaultPath(dir, name) {
  if ((dir === null)) {
    return "";
  } else if (al_equal(dir, "/")) {
    return ("/" + name);
  } else {
    return (dir + "/" + name);
  }
}

/** Populate the default sibling alien-compiler path when --compiler was not supplied. */
/** @param {XaiCfgMap} cfg @caps !exec @returns {XaiCfgMap} */
function xavFillDefaults(cfg) {
  if (((cfg.get("compiler") ?? null) === null)) {
    return mapPut(cfg, "compiler", xavDefaultPath(xavSelfDir(), "alien-compiler"));
  } else {
    return cfg;
  }
}

/** Construct the default CLI configuration map before argument parsing. */
/** @returns {XaiCfgMap} */
function xavDefaultCfg() {
  const m = new Map();
  const m_2 = mapPut(m, "file", null);
  const m_3 = mapPut(m_2, "air-file", null);
  const m_4 = mapPut(m_3, "elf-mir", null);
  const m_5 = mapPut(m_4, "check-encoder", null);
  const m_6 = mapPut(m_5, "self-test", null);
  const m_7 = mapPut(m_6, "compiler", null);
  const m_8 = mapPut(m_7, "jobs", 8n);
  const m_9 = mapPut(m_8, "verbose", null);
  const m_10 = mapPut(m_9, "strict-unpriv", null);
  const m_11 = mapPut(m_10, "arch", "x86-64");
  const m_12 = mapPut(m_11, "help", null);
  const m_13 = mapPut(m_12, "ct-specs", null);
  const m_14 = mapPut(m_13, "ct-declass", null);
  const m_15 = mapPut(m_14, "ct-level", "both");
  const m_16 = mapPut(m_15, "ct-leaf", null);
  const m_17 = mapPut(m_16, "ct-leaf-hex", null);
  const m_18 = mapPut(m_17, "leaves", null);
  return m_18;
}

/** Parse a strictly positive decimal integer string for --jobs, returning nil on non-digits. */
/** @param {string} s @param {bigint} i @param {bigint} n @param {bigint} acc */
function xavParsePosIntLoop(s, i, n, acc) {
  if ((i >= n)) {
    return acc;
  } else {
    const c = al_at(s, i);
    if (((c >= 48n) && (c <= 57n))) {
      return xavParsePosIntLoop(s, al_wrap((i + 1n)), n, al_wrap((al_wrap((acc * 10n)) + al_wrap((c - 48n)))));
    } else {
      return null;
    }
  }
}

/** Parse CLI flags and option values into the configuration map, rejecting unknown or incomplete flags. */
/** @param {XaiStrList} args @param {XaiCfgMap} cfg @returns {[boolean, unknown]} */
function xavParseArgsLoop(args, cfg) {
  if ((args === null)) {
    return cons(true, cfg);
  } else {
    const a = head(args);
    const rem = tail(args);
    if ((al_equal(a, "--help") || al_equal(a, "-h"))) {
      return xavParseArgsLoop(rem, mapPut(cfg, "help", true));
    } else if (al_equal(a, "--verbose")) {
      return xavParseArgsLoop(rem, mapPut(cfg, "verbose", true));
    } else if (al_equal(a, "-v")) {
      return xavParseArgsLoop(rem, mapPut(cfg, "verbose", true));
    } else if (al_equal(a, "--strict-unpriv")) {
      return xavParseArgsLoop(rem, mapPut(cfg, "strict-unpriv", true));
    } else if (al_equal(a, "--arch")) {
      if (((rem === null) || (!(al_equal(head(rem), "x86-64") || al_equal(head(rem), "aarch64"))))) {
        return cons(null, "invalid --arch value (expected x86-64 or aarch64)");
      } else {
        return xavParseArgsLoop(tail(rem), mapPut(cfg, "arch", head(rem)));
      }
    } else if (al_equal(a, "--target")) {
      if ((pairp(rem) && al_equal(head(rem), "x86_64-linux"))) {
        return xavParseArgsLoop(tail(rem), mapPut(cfg, "arch", "x86-64"));
      } else if ((pairp(rem) && al_equal(head(rem), "aarch64-linux"))) {
        return xavParseArgsLoop(tail(rem), mapPut(cfg, "arch", "aarch64"));
      } else {
        return cons(null, "invalid --target value (expected x86_64-linux or aarch64-linux)");
      }
    } else if (al_equal(a, "--check-encoder")) {
      return xavParseArgsLoop(rem, mapPut(cfg, "check-encoder", true));
    } else if ((al_equal(a, "--self-test") || al_equal(a, "--selftest"))) {
      return xavParseArgsLoop(rem, mapPut(cfg, "self-test", true));
    } else if (al_equal(a, "--jobs")) {
      if ((rem === null)) {
        return cons(null, "missing value for --jobs");
      } else {
        const sv = head(rem);
        const jv = ((al_len(sv) === 0n) ? null : xavParsePosIntLoop(sv, 0n, al_len(sv), 0n));
        if (((jv === null) || (jv < 1n) || (jv > 16n))) {
          return cons(null, ("invalid --jobs value (expected 1..16): " + sv));
        } else {
          return xavParseArgsLoop(tail(rem), mapPut(cfg, "jobs", jv));
        }
      }
    } else if (al_equal(a, "--file")) {
      if ((rem === null)) {
        return cons(null, "missing value for --file");
      } else {
        return xavParseArgsLoop(tail(rem), mapPut(cfg, "file", head(rem)));
      }
    } else if (al_equal(a, "--air-file")) {
      if (((rem === null) || al_truthy((cfg.get("air-file") ?? null)))) {
        return cons(null, "expected one --air-file <dump>");
      } else {
        return xavParseArgsLoop(tail(rem), mapPut(cfg, "air-file", head(rem)));
      }
    } else if (al_equal(a, "--verify-elf-mir")) {
      if (((rem === null) || al_truthy((cfg.get("elf-mir") ?? null)))) {
        return cons(null, "expected one --verify-elf-mir <elf>");
      } else {
        return xavParseArgsLoop(tail(rem), mapPut(cfg, "elf-mir", head(rem)));
      }
    } else if (al_equal(a, "--ct-check")) {
      if ((rem === null)) {
        return cons(null, "missing value for --ct-check");
      } else {
        return xavParseArgsLoop(tail(rem), mapPut(cfg, "ct-specs", xavAppendFast((cfg.get("ct-specs") ?? null), [head(rem)])));
      }
    } else if (al_equal(a, "--ct-declassify")) {
      if ((rem === null)) {
        return cons(null, "missing value for --ct-declassify");
      } else {
        return xavParseArgsLoop(tail(rem), mapPut(cfg, "ct-declass", cons(head(rem), (cfg.get("ct-declass") ?? null))));
      }
    } else if (al_equal(a, "--ct-level")) {
      if (((rem === null) ||
        (!(al_equal(head(rem), "a") || al_equal(head(rem), "b") || al_equal(head(rem), "both"))))) {
        return cons(null, "invalid --ct-level value (expected a, b or both)");
      } else {
        return xavParseArgsLoop(tail(rem), mapPut(cfg, "ct-level", head(rem)));
      }
    } else if (al_equal(a, "--ct-leaf")) {
      if ((rem === null)) {
        return cons(null, "missing value for --ct-leaf");
      } else {
        return xavParseArgsLoop(tail(rem), mapPut(cfg, "ct-leaf", head(rem)));
      }
    } else if (al_equal(a, "--ct-leaf-hex")) {
      if ((rem === null)) {
        return cons(null, "missing value for --ct-leaf-hex");
      } else {
        return xavParseArgsLoop(tail(rem), mapPut(cfg, "ct-leaf-hex", head(rem)));
      }
    } else if (al_equal(a, "--leaf")) {
      if ((rem === null)) {
        return cons(null, "missing value for --leaf");
      } else {
        return xavParseArgsLoop(tail(rem), mapPut(cfg, "leaves", xavAppendFast((cfg.get("leaves") ?? null), [head(rem)])));
      }
    } else if (al_equal(a, "--compiler")) {
      if ((rem === null)) {
        return cons(null, "missing value for --compiler");
      } else {
        return xavParseArgsLoop(tail(rem), mapPut(cfg, "compiler", head(rem)));
      }
    } else {
      return cons(null, ("unknown argument: " + a));
    }
  }
}

/** Clean up the scratch directory, print timed PASS/FAIL summary, and return exit code 0 or 1. */
/** @param {boolean} okP @param {string} msg @caps (!io !fs-ro !exec) @returns {bigint} */
function xavFinish(td, t0, okP, msg) {
  const _rm = xavRmRf(td);
  const ms = xavMsSince(t0);
  if (al_truthy(okP)) {
    print(("IR-VERIFY PASS (" + al_str(ms) + " ms): " + msg));
    return 0n;
  } else {
    xavWriteStderr(("IR-VERIFY FAIL (" + al_str(ms) + " ms): " + msg + "\n"));
    return 1n;
  }
}

/** Verify a single .aln source file's AIR-H/AIR-L/MIR under AIR, AIR m4b, and AIR -O2. */
/** @param {XaiCfgMap} cfg @param {string} td @caps (!io !fs-ro !exec !try) @returns {bigint} */
function xavRunFileMode(cfg, td, t0) {
  const comp = (cfg.get("compiler") ?? null);
  const lp = (cfg.get("file") ?? null);
  if ((!al_truthy(xavFileExistsP(lp)))) {
    return xavFinish(td, t0, null, ("source file not found: " + lp));
  } else {
    const rtTbls = xavMakeRtTablesOpts((cfg.get("strict-unpriv") ?? null));
    const [ok1, m1, af1, mf1, mi1] = xavVerifyLispAirRt(comp, lp, td, "file_air", null, rtTbls);
    if ((ok1 === null)) {
      return xavFinish(td, t0, null, (lp + " (AIR): " + m1));
    } else {
      const [ok2, m2, af2, mf2, mi2] = xavVerifyLispAirRt(comp, lp, td, "file_m4b", true, rtTbls);
      if ((ok2 === null)) {
        return xavFinish(td, t0, null, (lp + " (AIR m4b): " + m2));
      } else {
        const [ok3, m3, af3, mf3, mi3] = xavVerifyLispAirO2Rt(comp, lp, td, "file_air_o2", rtTbls);
        if ((ok3 === null)) {
          return xavFinish(td, t0, null, (lp + " (AIR -O2): " + m3));
        } else {
          return xavFinish(td, t0, true, ("file=" + lp + " air(air_fns=" + al_str(af1) + ",mir_fns=" + al_str(mf1) + ",mir_insts=" + al_str(mi1) + ")" + " air-m4b(air_fns=" + al_str(af2) + ",mir_fns=" + al_str(mf2) + ",mir_insts=" + al_str(mi2) + ")" + " air-o2(air_fns=" + al_str(af3) + ",mir_fns=" + al_str(mf3) + ",mir_insts=" + al_str(mi3) + ")"));
        }
      }
    }
  }
}

/**
 * Constant-time taint mode: check every --ct-check spec against --air-file, or against the -O1 and -O2 dumps of
 * --file produced by the compiler; returns exit code 0 only when every check passes.
 */
/** @param {XaiCfgMap} cfg @caps (!io !fs-ro !exec !try) @returns {bigint} */
function xavRunCtMode(cfg, t0) {
  const specs = (cfg.get("ct-specs") ?? null);
  const lvl = (cfg.get("ct-level") ?? null);
  const dc = (cfg.get("ct-declass") ?? null);
  if ((!((cfg.get("air-file") ?? null) === null))) {
    if (al_truthy(xcbRunDump((cfg.get("air-file") ?? null), specs, "dump", lvl, dc, xavMakeRtTables()))) {
      return 0n;
    } else {
      return 1n;
    }
  } else if (((cfg.get("file") ?? null) === null)) {
    return xavErr("--ct-check requires --file <aln> or --air-file <dump>");
  } else if ((!(al_truthy(xavFileExistsP((cfg.get("file") ?? null)))))) {
    return xavErr(("source file not found: " + (cfg.get("file") ?? null)));
  } else if ((!(al_truthy(xavFileExistsP((cfg.get("compiler") ?? null)))))) {
    return xavErr(("compiler not found: " + (cfg.get("compiler") ?? null)));
  } else {
    const tdRes = xavMktempDir();
    if ((head(tdRes) === null)) {
      return xavErr(tail(tdRes));
    } else {
      const ok = xcbRunFile(
        (cfg.get("compiler") ?? null),
        (cfg.get("file") ?? null),
        tail(tdRes),
        specs,
        lvl,
        dc,
        al_equal((cfg.get("arch") ?? null), "aarch64")
      );
      xavRmRf(tail(tdRes));
      if (al_truthy(ok)) {
        return 0n;
      } else {
        return 1n;
      }
    }
  }
}

/** Dispatch binary binding before the dump-only and CT modes so it cannot accidentally report their PASS. */
// local
/** @param {XaiCfgMap} cfg @caps (!io !fs !exec !try) @returns {bigint} */
function xavRunElfMirMode(cfg, t0) {
  const elf = (cfg.get("elf-mir") ?? null);
  const mir = (cfg.get("air-file") ?? null);
  const comp = (cfg.get("compiler") ?? null);
  if (((mir === null) ||
    (!(al_equal((cfg.get("arch") ?? null), "x86-64"))) ||
    al_truthy((cfg.get("file") ?? null)) ||
    al_truthy((cfg.get("check-encoder") ?? null)) ||
    al_truthy((cfg.get("self-test") ?? null)) ||
    al_truthy((cfg.get("ct-leaf") ?? null)) ||
    al_truthy((cfg.get("ct-leaf-hex") ?? null)) ||
    al_truthy((cfg.get("ct-specs") ?? null)))) {
    return xavErr("--verify-elf-mir requires --air-file <x86-64 MIR dump> and no other verifier mode");
  } else if ((!al_truthy(xavExecutableP(comp)))) {
    return xavErr(("encoder compiler not executable: " + comp));
  } else {
    const td = xavMktempDir();
    if ((!al_truthy(head(td)))) {
      return xavErr(tail(td));
    } else {
      const err = xavElfBindFiles(elf, mir, comp, tail(td));
      return xavFinish(tail(td), t0, al_equal(err, ""), (al_equal(err, "") ? "packed ELF text and jump-table bytes match verified MIR" : err));
    }
  }
}

/** Exported CLI entrypoint dispatching dump, binary binding, source and self-test modes. */
/** @caps (!io !fs !exec !actors !try) */
function xaCliMain() {
  const t0 = sysTimeNs();
  const pres = xavParseArgsLoop(tail(sysArgv()), xavDefaultCfg());
  if ((head(pres) === null)) {
    return xavErr(tail(pres));
  } else {
    const cfg = xavFillDefaults(tail(pres));
    if (al_truthy((cfg.get("help") ?? null))) {
      return xavPrintHelp();
    } else if (al_truthy((cfg.get("elf-mir") ?? null))) {
      return xavRunElfMirMode(cfg, t0);
    } else if ((!((cfg.get("ct-leaf") ?? null) === null))) {
      if ((!(al_truthy(xavFileExistsP((cfg.get("ct-leaf") ?? null)))))) {
        return xavErr(("ELF file not found: " + (cfg.get("ct-leaf") ?? null)));
      } else {
        return xavFinish(null, t0, xclRunElf((cfg.get("ct-leaf") ?? null), (cfg.get("leaves") ?? null)), ("ct-leaf " + (cfg.get("ct-leaf") ?? null)));
      }
    } else if ((!((cfg.get("ct-leaf-hex") ?? null) === null))) {
      return xavFinish(null, t0, xclRunHex(
        (cfg.get("ct-leaf-hex") ?? null),
        (cfg.get("arch") ?? null),
        (((cfg.get("leaves") ?? null) === null) ? null : head((cfg.get("leaves") ?? null)))
      ), "ct-leaf-hex");
    } else if ((!((cfg.get("ct-specs") ?? null) === null))) {
      return xavRunCtMode(cfg, t0);
    } else if ((!((cfg.get("air-file") ?? null) === null))) {
      const ap = (cfg.get("air-file") ?? null);
      const rtTbls = xavMakeRtTablesOpts((cfg.get("strict-unpriv") ?? null));
      const [ok, msg, af, mf, mi] = xavA64VerifyAirFileRt(ap, rtTbls);
      if (al_truthy(ok)) {
        return xavFinish(null, t0, true, ("air-file=" + ap + " air_fns=" + al_str(af) + " mir_fns=" + al_str(mf) + " mir_insts=" + al_str(mi)));
      } else {
        return xavFinish(null, t0, null, (ap + ": " + msg));
      }
    } else if ((al_truthy((cfg.get("self-test") ?? null)) ||
      al_truthy((cfg.get("check-encoder") ?? null)) ||
      (!((cfg.get("file") ?? null) === null)))) {
      const comp = (cfg.get("compiler") ?? null);
      if ((!al_truthy(xavFileExistsP(comp)))) {
        return xavErr(("compiler not found: " + comp));
      } else {
        const tdRes = xavMktempDir();
        if ((head(tdRes) === null)) {
          return xavErr(tail(tdRes));
        } else {
          const td = tail(tdRes);
          if (al_truthy((cfg.get("self-test") ?? null))) {
            const [ok, msg] = xavRunSelfTest(comp, td, (cfg.get("verbose") ?? null), (cfg.get("jobs") ?? null));
            const sipErr = (al_truthy(ok) ? xavSipSelftest(comp, td) : "");
            return xavFinish(td, t0, (al_truthy(ok) ? al_equal(sipErr, "") : null), ((!al_truthy(ok)) ? msg : (al_equal(sipErr, "") ? (msg + " elf_mir_binding=OK") : ("ELF/MIR binding self-test: " + sipErr))));
          } else if (al_truthy((cfg.get("check-encoder") ?? null))) {
            const [ok, msg] = xavRunCheckEncoder(comp, td);
            return xavFinish(td, t0, ok, msg);
          } else if (al_equal((cfg.get("arch") ?? null), "aarch64")) {
            return xavA64RunFileMode(cfg, td, t0);
          } else {
            return xavRunFileMode(cfg, td, t0);
          }
        }
      }
    } else {
      xavPrintHelp();
      return 1n;
    }
  }
}

