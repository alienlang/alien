// [Alien pure view (ts) | 175 fns, 0 structs | 90 effectful]
// effects: sys-exec=1, spawn=1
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
function al_at(v: any, i: any): any { // at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
  if (v === null) return null;
  const b = typeof v === "string" ? al_bytes(v) : v; // strings are byte strings (UTF-8)
  const k = i < 0 ? b.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= b.length) throw new Error("Index out of bounds");
  return (b instanceof Uint8Array || b instanceof Int32Array) ? BigInt(b[k]) : b[k]; // integer-typed arrays hold Numbers: widen to BigInt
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
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

import * as s from "./exp/str";

import * as cli from "./exp/cli";

import * as sh from "./exp/sh";

import * as tk from "./exp/testkit";

/** List of string tokens (argv, lines, file paths, tool names). */
export type XrtStrList = readonly string[];

/** Fixed-arity command result triple #(rc stdout stderr). */
export type XrtCmdRes = [bigint, string, string];

/** Timed job execution result #(rc stdout stderr elapsed-ms). */
export type XrtJobRes = [bigint, string, string, bigint];

/** Immutable runner accounting state #(fails-rev skipped-rev skiplines-rev capture-p captured-rev). */
export type XrtState = [XrtStrList, XrtStrList, XrtStrList, boolean, XrtStrList];

/** Tagged job specification #(kind label log-save payload). */
export type XrtJob = [string, string, string, unknown];

/** Indexed actor-wave work item #(idx job). */
export type XrtIdxJob = [bigint, XrtJob];

/** Map from string keys to boolean membership flags. */
export type XrtStrSet = ReadonlyMap<string, boolean>;

/** Map from worker actor PID to boolean live-monitor membership. */
export type XrtPidSet = ReadonlyMap<Pid, boolean>;

/** Map from worker actor PID to its active indexed job item. */
export type XrtActiveMap = ReadonlyMap<Pid, XrtIdxJob>;

/** Map from 0-based submission index to settled timed job result. */
export type XrtResMap = ReadonlyMap<bigint, XrtJobRes>;

/** Immutable runner configuration map. */
export type XrtCfg = ReadonlyMap<string, unknown>;

/** Convert a dynamic exp.sh ExecRes vector into a statically checked #(rc stdout stderr) tuple. */
export function xrtAsCmdRes(r: readonly unknown[]): XrtCmdRes {
  return [al_at(r, 0n), al_at(r, 1n), al_at(r, 2n)];
}

/** Write non-empty text to stdout without adding a duplicate trailing newline. */
/** @caps !io */
export function xrtWriteStdout(text: string): unknown {
  const n = al_len(text);
  if ((n === 0n)) {
    return null;
  } else if ((al_at(text, al_wrap((n - 1n))) === 10n)) {
    return print(al_sub(text, 0n, al_wrap((n - 1n))));
  } else {
    return print(text);
  }
}

/** Write non-empty text to stderr via print-err without adding a duplicate trailing newline. */
/** @caps !io */
export function xrtWriteStderr(text: string): unknown {
  const n = al_len(text);
  if ((n === 0n)) {
    return null;
  } else if ((al_at(text, al_wrap((n - 1n))) === 10n)) {
    return printErr(al_sub(text, 0n, al_wrap((n - 1n))));
  } else {
    return printErr(text);
  }
}

/** Combine captured stdout and stderr strings without gluing adjacent lines when stdout lacks a trailing LF. */
export function xrtCombineOutput(out: string, err: string): string {
  if ((al_len(err) === 0n)) {
    return out;
  } else if ((al_len(out) === 0n)) {
    return err;
  } else if ((al_at(out, al_wrap((al_len(out) - 1n))) === 10n)) {
    return (out + err);
  } else {
    return (out + "\n" + err);
  }
}

/** Check whether a string contains no unsafe control bytes (CR, LF, NUL) or '..' path segments. */
export function xrtSafeHomeP(home: unknown): unknown {
  return (
    stringp(home) &&
    (
      al_bool((al_len(home) > 0n)) &&
      (
        al_bool((al_at(home, 0n) === 47n)) &&
        (
          al_bool((bytesFindByte(home, 0n, 0n) < 0n)) &&
          (
            al_bool((bytesFindByte(home, 0n, 10n) < 0n)) &&
            (
              al_bool((bytesFindByte(home, 0n, 13n) < 0n)) &&
              (
                al_bool((!(al_truthy(s.endsWith(home, "/.."))))) &&
                al_bool((!(al_truthy(s.contains(home, "/../")))))
              )
            )
          )
        )
      )
    )
  );
}

/** Build the augmented PATH including rootless user tool directories. */
export function xrtAugmentPath(home: unknown, basePath: unknown): unknown {
  const base = (stringp(basePath) ? basePath : "/usr/bin:/bin");
  if ((!al_truthy(xrtSafeHomeP(home)))) {
    return base;
  } else {
    return s.joinNonempty(
      [
        (home + "/.local/bin"),
        (home + "/.local/lean4/bin"),
        (home + "/.elan/bin"),
        (home + "/.cargo/bin"),
        base
      ],
      ":"
    );
  }
}

/** Test whether dir looks like an Alien repository root containing compiler sources and CLI tool. */
/** @caps !fs-ro */
export function xrtRepoRootP(dir: unknown): unknown {
  return (
    stringp(dir)
      ? (
        (al_len(dir) > 0n)
          ? (
            al_truthy(sh.fileP(sh.pathJoin(dir, "src/xa_ir_asm.aln")))
              ? sh.fileP(sh.pathJoin(dir, "tools/xa_cli.aln"))
              : null
          )
          : null
      )
      : null
  );
}

/** Walk upward from dir (bounded to 16 levels) to locate an enclosing Alien repository root, or nil. */
/** @caps !fs-ro */
export function xrtWalkUpRepo(dir: string | null, depth: bigint): string | null {
  if (((dir === null) || (depth <= 0n))) {
    return null;
  } else if (al_truthy(xrtRepoRootP(dir))) {
    return dir;
  } else {
    const parent = sh.dirname(dir);
    if (al_equal(parent, dir)) {
      return null;
    } else {
      return xrtWalkUpRepo(parent, al_wrap((depth - 1n)));
    }
  }
}

/** Scan colon-separated absolute PATH directories in order for an executable regular file matching name. */
/** @caps !fs-ro */
export function xrtWhichInDirs(name: string, dirs: XrtStrList): string | null {
  if ((dirs === null)) {
    return null;
  } else {
    const d = head(dirs);
    if (((al_len(d) === 0n) || (!(al_at(d, 0n) === 47n)))) {
      return xrtWhichInDirs(name, tail(dirs));
    } else {
      const p = sh.pathJoin(d, name);
      if ((al_truthy(sh.fileP(p)) && al_truthy(sh.execP(p)))) {
        return p;
      } else {
        return xrtWhichInDirs(name, tail(dirs));
      }
    }
  }
}

/** Locate a bare executable strictly along search-path in PATH precedence order with zero forks. */
/** @caps !fs-ro */
export function xrtWhichInPath(name: unknown, searchPath: unknown): string | null {
  if (((!stringp(name)) ||
    (al_len(name) === 0n) ||
    al_equal(name, ".") ||
    al_equal(name, "..") ||
    al_truthy(s.contains(name, "/")))) {
    return null;
  } else if (((!stringp(searchPath)) || (al_len(searchPath) === 0n))) {
    return null;
  } else {
    return xrtWhichInDirs(name, s.splitChar(searchPath, ":"));
  }
}

/** Resolve the canonical path of the running executable via /proc/self/exe with PATH/slash-safe argv0 fallback. */
/** @caps (!fs-ro !exec) */
export function xrtSelfExe(argv0: string, basePath: string): string {
  const lnk = sysReadlink("/proc/self/exe");
  if ((stringp(lnk) && (al_len(lnk) > 1n) && (al_at(lnk, 0n) === 47n) && al_truthy(sh.fileP(lnk)))) {
    return lnk;
  } else if (((al_len(argv0) > 0n) && al_truthy(s.contains(argv0, "/")))) {
    const rp = sh.realpath(argv0);
    if ((stringp(rp) && al_truthy(sh.fileP(rp)))) {
      return rp;
    } else {
      return "";
    }
  } else if ((al_len(argv0) > 0n)) {
    const hit = xrtWhichInPath(argv0, basePath);
    if ((!(hit === null))) {
      return hit;
    } else {
      return "";
    }
  } else {
    return "";
  }
}

/** Detect the Alien repository root from ALIEN_REPO_ROOT, CWD, ALIEN_SCRIPT_PATH ancestors, executable ancestors, or CWD ancestors. */
/** @caps !fs-ro */
export function xrtDetectRepoRoot(envRepo: string | null, curDir: string, selfExe: string, envScript: string | null): string {
  const dSp = (((!(envScript === null)) && (al_len(envScript) > 0n)) ? sh.dirname(envScript) : "");
  const d1 = ((al_len(selfExe) > 0n) ? sh.dirname(selfExe) : "");
  if (((!(envRepo === null)) && (al_len(envRepo) > 0n) && al_truthy(xrtRepoRootP(envRepo)))) {
    return envRepo;
  } else if (al_truthy(xrtRepoRootP(curDir))) {
    return curDir;
  } else {
    const fromSp = ((al_len(dSp) > 0n) ? xrtWalkUpRepo(dSp, 16n) : null);
    if ((!(fromSp === null))) {
      return fromSp;
    } else {
      const fromExe = ((al_len(d1) > 0n) ? xrtWalkUpRepo(d1, 16n) : null);
      if ((!(fromExe === null))) {
        return fromExe;
      } else {
        const up = xrtWalkUpRepo(curDir, 16n);
        if ((!(up === null))) {
          return up;
        } else {
          return curDir;
        }
      }
    }
  }
}

/** Test whether path is a non-symlink regular file with at least one read permission bit via sys-lstat. */
/** @caps !fs-ro */
export function xrtPlainRegFileP(path: unknown): unknown {
  if (((!stringp(path)) || (al_len(path) === 0n))) {
    return null;
  } else {
    const st = sysLstat(path);
    return (
      al_bool((!(st === null))) &&
      (
        al_bool((!(al_truthy(nth(3n, st))))) &&
        (al_bool(((nth(2n, st) & 61440n) === 32768n)) && al_bool((!((nth(2n, st) & 292n) === 0n))))
      )
    );
  }
}

/** Filter sys-readdir entries (excluding hidden dotfiles) by prefix, suffix, exclusion, and regular-file status. */
/** @caps !fs-ro */
export function xrtFilterDirFiles(absDir: unknown, relDir: unknown, entries: unknown, pfx: unknown, sfx: unknown, excl: unknown, acc: unknown): unknown {
  if ((entries === null)) {
    return s.sortStrings(acc);
  } else {
    const nm = head(entries);
    if (((al_len(nm) > 0n) &&
      (!(al_at(nm, 0n) === 46n)) &&
      ((al_len(pfx) === 0n) || al_truthy(s.startsWith(nm, pfx))) &&
      ((al_len(sfx) === 0n) || al_truthy(s.endsWith(nm, sfx))) &&
      ((excl === null) || (!(al_equal(nm, excl)))) &&
      al_truthy(sh.fileP(sh.pathJoin(absDir, nm))))) {
      return xrtFilterDirFiles(absDir, relDir, tail(entries), pfx, sfx, excl, cons(sh.pathJoin(relDir, nm), acc));
    } else {
      return xrtFilterDirFiles(absDir, relDir, tail(entries), pfx, sfx, excl, acc);
    }
  }
}

/** List sorted repo-relative regular files under rel-dir matching optional prefix, suffix, and exclusion. */
/** @caps !fs-ro */
export function xrtListMatchingFiles(repoRoot: unknown, relDir: unknown, pfx: unknown, sfx: unknown, excl: unknown): unknown {
  const absDir = sh.pathJoin(repoRoot, relDir);
  if ((!al_truthy(sh.dirP(absDir)))) {
    return null;
  } else {
    return xrtFilterDirFiles(absDir, relDir, sysReaddir(absDir), pfx, sfx, excl, null);
  }
}

/** Parse NUL-delimited /proc/self/environ into a map keeping only keys in want-set (zero forks). */
// local
function xrtParseProcEnvLoop(buf: string, pos: bigint, n: bigint, want: XrtStrSet, acc: ReadonlyMap<string, string>): ReadonlyMap<string, string> {
  if ((pos >= n)) {
    return acc;
  } else {
    const nul = bytesFindByte(buf, pos, 0n);
    const end = ((nul < 0n) ? n : nul);
    const eqp = bytesFindByte(buf, pos, 61n);
    if (((eqp > pos) && (eqp < end))) {
      const k = al_sub(buf, pos, eqp);
      if (want.has(k)) {
        return xrtParseProcEnvLoop(buf, al_wrap((end + 1n)), n, want, mapPut(acc, k, al_sub(buf, al_wrap((eqp + 1n)), end)));
      } else {
        return xrtParseProcEnvLoop(buf, al_wrap((end + 1n)), n, want, acc);
      }
    } else {
      return xrtParseProcEnvLoop(buf, al_wrap((end + 1n)), n, want, acc);
    }
  }
}

/** Build a membership map from a list of environment variable names. */
// local
function xrtStrListToSet(xs: XrtStrList, acc: XrtStrSet): XrtStrSet {
  if ((xs === null)) {
    return acc;
  } else {
    return xrtStrListToSet(tail(xs), mapPut(acc, head(xs), true));
  }
}

/** Read requested environment variables directly from /proc/self/environ without forking, falling back to exp.sh/getenv-many. */
// local
/** @caps (!fs-ro !exec !try) */
function xrtGetenvMany(names: XrtStrList): ReadonlyMap<string, string> {
  const r = xaTry(
    ((): string => {
      return readFile("/proc/self/environ");
    })
  );
  if ((vecp(r) && al_eq(al_at(r, 0n), sym("ok")))) {
    const buf = al_at(r, 1n);
    return xrtParseProcEnvLoop(buf, 0n, al_len(buf), xrtStrListToSet(names, new Map()), new Map());
  } else {
    return sh.getenvMany(names);
  }
}

/** Load runner environment variables without forking when procfs is available and construct the immutable config map. */
/** @caps (!fs-ro !exec !try) */
export function xrtBuildConfig(argv0: unknown): unknown {
  const envm = xrtGetenvMany([
    "HOME",
    "PATH",
    "ALIEN_TEST_JOBS",
    "ALIEN_DEPS_DONE",
    "CC",
    "MAKE",
    "FULL_A64_COMPILER",
    "ALIEN_REPO_ROOT",
    "ALIEN_SCRIPT_PATH",
    "OMP_NUM_THREADS",
    "OMP_THREAD_LIMIT"
  ]);
  const cur = sysGetcwd();
  const home = (envm.has("HOME") ? (envm.get("HOME") ?? null) : "");
  const basePath = (envm.has("PATH") ? (envm.get("PATH") ?? null) : "/usr/bin:/bin");
  const augPath = xrtAugmentPath(home, basePath);
  const selfExe = xrtSelfExe(argv0, augPath);
  const envRepo = (envm.has("ALIEN_REPO_ROOT") ? (envm.get("ALIEN_REPO_ROOT") ?? null) : null);
  const envScript = (envm.has("ALIEN_SCRIPT_PATH") ? (envm.get("ALIEN_SCRIPT_PATH") ?? null) : null);
  const repo = xrtDetectRepoRoot(envRepo, cur, selfExe, envScript);
  const scriptPath = s.joinNonempty([sh.pathJoin(repo, "build"), augPath], ":");
  const ccVal = (envm.has("CC") ? (envm.get("CC") ?? null) : "cc");
  const makeVal = (envm.has("MAKE") ? (envm.get("MAKE") ?? null) : "make");
  const fullA64 = (
    (envm.has("FULL_A64_COMPILER") && (al_len((envm.get("FULL_A64_COMPILER") ?? null)) > 0n))
      ? (envm.get("FULL_A64_COMPILER") ?? null)
      : "1"
  );
  const depsDone = (
    al_bool(envm.has("ALIEN_DEPS_DONE")) &&
    al_bool((al_len((envm.get("ALIEN_DEPS_DONE") ?? null)) > 0n))
  );
  const hasEnvJobs = al_bool(envm.has("ALIEN_TEST_JOBS"));
  const envJobs = (al_truthy(hasEnvJobs) ? (envm.get("ALIEN_TEST_JOBS") ?? null) : null);
  const hasOmpEnv = (
    (
      al_bool(envm.has("OMP_NUM_THREADS")) &&
      al_bool((al_len((envm.get("OMP_NUM_THREADS") ?? null)) > 0n))
    ) ||
    (
      al_bool(envm.has("OMP_THREAD_LIMIT")) &&
      al_bool((al_len((envm.get("OMP_THREAD_LIMIT") ?? null)) > 0n))
    )
  );
  const needCd = al_bool((!(al_equal(cur, repo))));
  return new Map<any, any>([
    ["repo", repo],
    ["cwd", cur],
    ["need-cd", needCd],
    ["self-exe", selfExe],
    ["home", home],
    ["aug-path", augPath],
    ["script-path", scriptPath],
    ["cc", ccVal],
    ["make", makeVal],
    ["full-a64", fullA64],
    ["deps-done", depsDone],
    ["has-env-jobs", hasEnvJobs],
    ["env-jobs", envJobs],
    ["has-omp-env", hasOmpEnv]
  ]);
}

/** Declare CLI option specs parsed by exp.cli (keeping jobs as string for strict 1..9999 validation). */
export function xrtCliSpecs(): unknown {
  return [
    ["jobs", sym("str"), "-j", null, "Max parallel jobs (1..9999; default auto 1..8)"],
    ["gc-size", sym("str"), null, null, "Runtime GC nursery size in bytes (ELF _start flag)"],
    ["gc-thresh", sym("str"), null, null, "Runtime GC threshold in bytes (ELF _start flag)"],
    ["fast", sym("flag"), null, null, "Run the default AlienWeb suite (web only)"],
    ["full", sym("flag"), null, null, "Include long fuzz and DST suites (web only)"]
  ];
}

/** Format the concise usage string plus exp.cli option details. */
export function xrtUsageText(prog: unknown): unknown {
  const p = ((stringp(prog) && (al_len(prog) > 0n)) ? prog : "alien-runner");
  return ("usage: " + p + " [-j N|--jobs N] [deps|test|web|examples|verify|all|fuzz|summary-selftest]\n\n" + cli.formatUsage(p, "Native Alien test, examples, and verification runner.", xrtCliSpecs()));
}

/** Scan past leading '0' bytes in an all-digit string, returning the index of the first non-zero digit. */
export function xrtSkipZeros(raw: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return n;
  } else if ((al_at(raw, i) === 48n)) {
    return xrtSkipZeros(raw, al_wrap((i + 1n)), n);
  } else {
    return i;
  }
}

/** Strictly validate a jobs string (digits only, 1..9999 after stripping leading zeros) without huge-int noise. */
export function xrtValidateJobs(raw: unknown): unknown {
  if (((!stringp(raw)) || (!al_truthy(s.digitsP(raw))))) {
    return cli.err(("ERROR: invalid jobs value '" + (stringp(raw) ? raw : "") + "' (expected positive integer >= 1)"));
  } else {
    const n = al_len(raw);
    const nz = xrtSkipZeros(raw, 0n, n);
    const norm = al_sub(raw, nz, n);
    const nl = al_len(norm);
    if ((nl > 4n)) {
      return cli.err(("ERROR: invalid jobs value '" + raw + "' (expected positive integer 1..9999)"));
    } else if ((nl === 0n)) {
      return cli.err(("ERROR: invalid jobs value '" + raw + "' (expected positive integer >= 1)"));
    } else {
      const v = stringToNumber(norm);
      if ((v < 1n)) {
        return cli.err(("ERROR: invalid jobs value '" + raw + "' (expected positive integer >= 1)"));
      } else {
        return cli.ok(v);
      }
    }
  }
}

/** Strictly validate a --gc-size or --gc-thresh value (unsigned decimal integer 0..4294967296). */
export function xrtValidateGcOpt(flag: unknown, raw: unknown): unknown {
  if ((raw === null)) {
    return cli.ok(null);
  } else if (((!stringp(raw)) || (!al_truthy(s.digitsP(raw))))) {
    return cli.err(("ERROR: invalid value '" + (stringp(raw) ? raw : "") + "' for '" + flag + "' (expected integer 0..4294967296)"));
  } else {
    const n = al_len(raw);
    const nz = xrtSkipZeros(raw, 0n, n);
    const norm = al_sub(raw, nz, n);
    if ((al_len(norm) === 0n)) {
      return cli.ok(0n);
    } else if ((al_len(norm) > 10n)) {
      return cli.err(("ERROR: invalid value '" + raw + "' for '" + flag + "' (expected integer 0..4294967296)"));
    } else {
      const v = stringToNumber(norm);
      if ((v > 4294967296n)) {
        return cli.err(("ERROR: invalid value '" + raw + "' for '" + flag + "' (expected integer 0..4294967296)"));
      } else {
        return cli.ok(v);
      }
    }
  }
}

/** Reject `--gc-size=...` or `--gc-thresh=...` forms before `--` because ELF `_start` only accepts space-separated values. */
export function xrtCheckRawGcEq(args: unknown): unknown {
  if ((args === null)) {
    return cli.ok(true);
  } else if (al_equal(head(args), "--")) {
    return cli.ok(true);
  } else if ((al_truthy(s.startsWith(head(args), "--gc-size=")) ||
    al_truthy(s.startsWith(head(args), "--gc-thresh=")))) {
    return cli.err(("ERROR: unsupported syntax '" + head(args) + "' (use space-separated --gc-size N / --gc-thresh N)"));
  } else {
    return xrtCheckRawGcEq(tail(args));
  }
}

/** Parse comma-separated strictly ascending Linux CPU range tokens (e.g. "0,2-3") into inclusive (lo . hi) pairs, or nil on invalid syntax. */
// local
function xrtParseCpuRangeList(parts: XrtStrList, prevHi: bigint, acc: readonly [bigint, bigint][]): readonly [bigint, bigint][] | null {
  if ((parts === null)) {
    if ((acc === null)) {
      return null;
    } else {
      return reverse(acc);
    }
  } else {
    const seg = s.trim(head(parts));
    const dash = s.indexOf(seg, "-");
    if ((al_len(seg) === 0n)) {
      return null;
    } else if ((dash < 0n)) {
      if (al_truthy(s.digitsP(seg))) {
        const v = stringToNumber(seg);
        if (((v >= 0n) && (v <= 65536n) && (v > prevHi))) {
          return xrtParseCpuRangeList(tail(parts), v, cons(cons(v, v), acc));
        } else {
          return null;
        }
      } else {
        return null;
      }
    } else {
      const loS = al_sub(seg, 0n, dash);
      const hiS = al_sub(seg, al_wrap((dash + 1n)), al_len(seg));
      if (((al_len(loS) > 0n) &&
        (al_len(hiS) > 0n) &&
        al_truthy(s.digitsP(loS)) &&
        al_truthy(s.digitsP(hiS)))) {
        const lo = stringToNumber(loS);
        const hi = stringToNumber(hiS);
        if (((lo >= 0n) && (hi >= lo) && (hi <= 65536n) && (lo > prevHi))) {
          return xrtParseCpuRangeList(tail(parts), hi, cons(cons(lo, hi), acc));
        } else {
          return null;
        }
      } else {
        return null;
      }
    }
  }
}

/** Sum the number of CPUs covered by a list of inclusive (lo . hi) ranges. */
// local
function xrtSumCpuRanges(rs: readonly [bigint, bigint][], acc: bigint): bigint {
  if ((rs === null)) {
    return acc;
  } else {
    const r = head(rs);
    return xrtSumCpuRanges(tail(rs), al_wrap((acc + al_wrap((al_wrap((r[1] - r[0])) + 1n)))));
  }
}

/** Count CPUs in the intersection of two sorted disjoint inclusive (lo . hi) range lists in O(|a| + |b|). */
// local
function xrtIntersectCpuRanges(a: readonly [bigint, bigint][], b: readonly [bigint, bigint][], acc: bigint): bigint {
  if (((a === null) || (b === null))) {
    return acc;
  } else {
    const ra = head(a);
    const rb = head(b);
    const alo = ra[0];
    const ahi = ra[1];
    const blo = rb[0];
    const bhi = rb[1];
    const lo = ((alo > blo) ? alo : blo);
    const hi = ((ahi < bhi) ? ahi : bhi);
    const add = ((lo <= hi) ? al_wrap((al_wrap((hi - lo)) + 1n)) : 0n);
    if ((ahi <= bhi)) {
      return xrtIntersectCpuRanges(tail(a), b, al_wrap((acc + add)));
    } else {
      return xrtIntersectCpuRanges(a, tail(b), al_wrap((acc + add)));
    }
  }
}

/** Extract the trimmed Cpus_allowed_list value from /proc/self/status text, or nil. */
// local
function xrtExtractCpusAllowed(txt: string): string | null {
  const key = "\nCpus_allowed_list:";
  const klen = al_len(key);
  const p0 = (
    al_truthy(s.startsWith(txt, "Cpus_allowed_list:"))
      ? 18n
      : (() => {
        const hit = stringFind(txt, key, 0n);
        if ((hit < 0n)) {
          return -1n;
        } else {
          return al_wrap((hit + klen));
        }
      })()
  );
  if ((p0 < 0n)) {
    return null;
  } else {
    const nl = bytesFindByte(txt, p0, 10n);
    const end = ((nl < 0n) ? al_len(txt) : nl);
    const val = s.trim(al_sub(txt, p0, end));
    if ((al_len(val) > 0n)) {
      return val;
    } else {
      return null;
    }
  }
}

/** Count effective affinity-allowed online CPUs via /proc/self/status Cpus_allowed_list intersected with sysfs online, or -1 if unavailable. */
// local
/** @caps (!fs-ro !try) */
function xrtDetectAffinityCpus(): bigint {
  const rs = xaTry(
    ((): string => {
      return readFile("/proc/self/status");
    })
  );
  if ((!(vecp(rs) && al_eq(al_at(rs, 0n), sym("ok"))))) {
    return -1n;
  } else {
    const allowedS = xrtExtractCpusAllowed(al_at(rs, 1n));
    if ((allowedS === null)) {
      return -1n;
    } else {
      const allowed = xrtParseCpuRangeList(s.splitChar(allowedS, ","), -1n, null);
      if ((allowed === null)) {
        return -1n;
      } else {
        const ro = xaTry(
          ((): string => {
            return readFile("/sys/devices/system/cpu/online");
          })
        );
        const online = (
          (vecp(ro) && al_eq(al_at(ro, 0n), sym("ok")))
            ? (() => {
              const ot = s.trim(al_at(ro, 1n));
              if ((al_len(ot) > 0n)) {
                return xrtParseCpuRangeList(s.splitChar(ot, ","), -1n, null);
              } else {
                return null;
              }
            })()
            : null
        );
        if ((!(online === null))) {
          return xrtIntersectCpuRanges(allowed, online, 0n);
        } else {
          return xrtSumCpuRanges(allowed, 0n);
        }
      }
    }
  }
}

/** Auto-detect default parallel job count honoring process CPU affinity (taskset/cpuset) and OMP_* env vars, clamped to 1..8. */
// local
/** @caps (!fs-ro !exec !try) */
function xrtDetectJobsWith(hasOmpEnv: boolean): bigint {
  const fastN = (al_truthy(hasOmpEnv) ? -1n : xrtDetectAffinityCpus());
  const n = ((fastN > 0n) ? fastN : sh.nproc());
  if ((n < 1n)) {
    return 4n;
  } else if ((n > 8n)) {
    return 8n;
  } else {
    return n;
  }
}

/** Auto-detect default parallel job count honoring process CPU affinity (falling back to exp.sh/nproc), clamped to 1..8. */
/** @caps (!fs-ro !exec !try) */
export function xrtDetectJobs(): unknown {
  return xrtDetectJobsWith(null);
}

/** Clamp a parallel worker count to the 1..16 range accepted by Alien tool --jobs flags. */
export function xrtCap16(n: unknown): unknown {
  if ((n > 16n)) {
    return 16n;
  } else if ((n < 1n)) {
    return 1n;
  } else {
    return n;
  }
}

/** Recognize a supported subcommand before probing the toolchain. */
export function xrtValidCmdP(cmd: unknown): unknown {
  return (
    al_equal(cmd, "deps") ||
    (
      al_equal(cmd, "test") ||
      (
        al_equal(cmd, "web") ||
        (
          al_equal(cmd, "examples") ||
          (
            al_equal(cmd, "verify") ||
            (al_equal(cmd, "all") || (al_equal(cmd, "fuzz") || al_equal(cmd, "summary-selftest")))
          )
        )
      )
    )
  );
}

/** System-path optional tools probed strictly via exp.sh/sys-which. */
export function xrtSysTools(): unknown {
  return ["as", "ld", "objdump", "ldd", "python3", "node", "gcc"];
}

/** PATH/user-dir optional tools probed via exp.sh/which (with specialized probes for lean and qemu-aarch64). */
export function xrtPathTools(): unknown {
  return ["rustc", "cargo", "lean", "make", "timeout", "qemu-aarch64", "go", "erlc", "erl"];
}

/** Required native binaries under build/ that must exist and be executable for any gate to run. */
export function xrtRequiredBins(): unknown {
  return [
    "alien-compiler",
    "alien",
    "alien-link",
    "alien-eval",
    "alien-air-eval",
    "alien-opt",
    "alien-test",
    "alien-lean",
    "alien-verify",
    "alien-render",
    "alien-fuzz",
    "alien-ir-verify",
    "alien-fmt",
    "alien-run",
    "alien-runner"
  ];
}

/** Probe an optional tool along aug-path in PATH order (checking qemu-aarch64-static fallback for qemu-aarch64). */
/** @caps !fs-ro */
export function xrtProbePathTool(name: string, augPath: string): string | null {
  const hit = xrtWhichInPath(name, augPath);
  if ((!(hit === null))) {
    return hit;
  } else if (al_equal(name, "qemu-aarch64")) {
    return xrtWhichInPath("qemu-aarch64-static", augPath);
  } else {
    return null;
  }
}

/** Probe and print status lines for system-path optional host tools. */
/** @caps (!io !fs-ro !exec) */
export function xrtDepsSysLoop(tools: unknown): unknown {
  if ((tools === null)) {
    return null;
  } else {
    const tname = head(tools);
    const hit = sh.sysWhich(tname);
    if (stringp(hit)) {
      print(("  found    " + tname + ": " + hit));
    } else {
      print(("  MISSING  " + tname + " (dependent checks will [SKIP]; checked /usr/bin, /bin, /usr/local/bin, ~/.local/bin)"));
    }
    return xrtDepsSysLoop(tail(tools));
  }
}

/** Probe and print status lines for PATH/user-dir optional host tools in PATH precedence order. */
/** @caps (!io !fs-ro) */
export function xrtDepsPathLoop(tools: unknown, augPath: unknown): unknown {
  if ((tools === null)) {
    return null;
  } else {
    const tname = head(tools);
    const hit = xrtProbePathTool(tname, augPath);
    if (stringp(hit)) {
      print(("  found    " + tname + ": " + hit));
    } else {
      print(("  MISSING  " + tname + " (dependent checks will [SKIP])"));
    }
    return xrtDepsPathLoop(tail(tools), augPath);
  }
}

/** Check that every required build/<bin> artifact exists and is executable, returning missing names. */
/** @caps (!io !fs-ro) */
export function xrtDepsBinsLoop(repoRoot: unknown, bins: unknown, missingRev: unknown): unknown {
  if ((bins === null)) {
    return reverse(missingRev);
  } else {
    const b = head(bins);
    const p = sh.pathJoin(repoRoot, ("build/" + b));
    if ((al_truthy(sh.fileP(p)) && al_truthy(sh.execP(p)))) {
      return xrtDepsBinsLoop(repoRoot, tail(bins), missingRev);
    } else {
      print(("  MISSING  build/" + b + " (REQUIRED: build it first, see Makefile)"));
      return xrtDepsBinsLoop(repoRoot, tail(bins), cons(b, missingRev));
    }
  }
}

/** Run the full dependency preflight; fail closed (exit 1) if any required build/ binary is missing. */
/** @caps (!io !fs-ro !exec) */
export function xrtRunDeps(repoRoot: unknown, augPath: unknown): unknown {
  print("--- dependency preflight (kernel-only core; everything below is OPTIONAL) ---");
  xrtDepsSysLoop(xrtSysTools());
  xrtDepsPathLoop(xrtPathTools(), augPath);
  const missing = xrtDepsBinsLoop(repoRoot, xrtRequiredBins(), null);
  print("--- end preflight ---");
  if ((missing === null)) {
    return 0n;
  } else {
    printErr(("FATAL: required build artifacts missing: " + stringJoin(missing, " ") + " (not optional tools; nothing was verified)"));
    return 1n;
  }
}

/** Construct a fresh immutable runner state #(fails-rev skipped-rev skiplines-rev capture-p captured-rev). */
export function xrtNewState(captureP: boolean): XrtState {
  return [null, null, null, captureP, null];
}

/** Emit one line either directly to stdout (normal mode) or into the state capture buffer (selftest mode). */
/** @caps !io */
export function xrtEmitLine(st: XrtState, line: string): XrtState {
  if (al_truthy(al_at(st, 3n))) {
    return [al_at(st, 0n), al_at(st, 1n), al_at(st, 2n), true, cons(line, al_at(st, 4n))];
  } else {
    print(line);
    return st;
  }
}

/** Emit captured multi-line step output directly to stdout or append its lines to the state capture buffer. */
export function xrtEmitOutputLines(lines: XrtStrList, capRev: XrtStrList): XrtStrList {
  if ((lines === null)) {
    return capRev;
  } else {
    return xrtEmitOutputLines(tail(lines), cons(head(lines), capRev));
  }
}

/** Emit a step's combined output string to stdout or into the selftest capture buffer without extra blank lines. */
/** @caps !io */
export function xrtEmitOutput(st: XrtState, text: string): XrtState {
  if ((al_len(text) === 0n)) {
    return st;
  } else if (al_truthy(al_at(st, 3n))) {
    return [
      al_at(st, 0n),
      al_at(st, 1n),
      al_at(st, 2n),
      true,
      xrtEmitOutputLines(s.splitLines(text), al_at(st, 4n))
    ];
  } else {
    xrtWriteStdout(text);
    return st;
  }
}

/** Return the full newline-joined text captured in a selftest state. */
export function xrtCapturedText(st: XrtState): string {
  return stringJoin(reverse(al_at(st, 4n)), "\n");
}

/** Prepend formatted "  (<label>) <skip-line>" entries onto skiplines-rev in submission order. */
export function xrtAppendSkiplines(label: string, skips: XrtStrList, skiplinesRev: XrtStrList): XrtStrList {
  if ((skips === null)) {
    return skiplinesRev;
  } else {
    return xrtAppendSkiplines(label, tail(skips), cons(("  (" + label + ") " + head(skips)), skiplinesRev));
  }
}

/** Test whether path is a symbolic link without following it via sys-lstat (zero forks). */
/** @caps !fs-ro */
export function xrtSymlinkP(path: unknown): boolean {
  if (((!stringp(path)) || (al_len(path) === 0n))) {
    return null;
  } else {
    const st = sysLstat(path);
    return (al_bool((!(st === null))) && al_bool(((nth(2n, st) & 61440n) === 40960n)));
  }
}

/** Save step output and exit code sidecar (<path> and <path>.rc) safely, refusing symlinks and catching I/O errors. */
/** @caps (!io !fs !try) */
export function xrtSaveLog(logSave: string, text: string, rc: bigint): unknown {
  if ((al_len(logSave) > 0n)) {
    const rcPath = (logSave + ".rc");
    if ((al_truthy(xrtSymlinkP(logSave)) || al_truthy(xrtSymlinkP(rcPath)))) {
      printErr(("WARNING: refusing to write log through symlink: " + logSave));
      return null;
    } else {
      const tr = xaTry(
        ((): boolean => {
          writeFile(logSave, text);
          writeFile(rcPath, (al_str(rc) + "\n"));
          return true;
        })
      );
      if (al_eq(al_at(tr, 0n), sym("ok"))) {
        return null;
      } else {
        printErr(("WARNING: failed to save log " + logSave + ": " + al_str(al_at(tr, 1n))));
        return null;
      }
    }
  } else {
    return null;
  }
}

/** Emit a step's header, output, and [PASS]/[PASS-WITH-SKIPS]/[FAIL] verdict, updating runner state. */
/** @caps (!io !fs !try) */
export function xrtRecordStep(st: XrtState, label: string, combined: string, rc: bigint, durStr: string, logSave: string): XrtState {
  const _sv = xrtSaveLog(logSave, combined, rc);
  const st1 = xrtEmitLine(st, (">>> " + label));
  const st2 = xrtEmitOutput(st1, combined);
  const skips = (
    ((stringFind(combined, "[SKIP]", 0n) >= 0n) ||
      (stringFind(combined, "elf_vs_gas=SKIPPED(", 0n) >= 0n))
      ? tk.skipScan(combined)
      : null
  );
  const nsk = al_len(skips);
  const durSfx = ((al_len(durStr) > 0n) ? (" (" + durStr + ")") : "");
  if ((!(rc === 0n))) {
    const st3 = xrtEmitLine(st2, ("[FAIL] " + label + " (rc=" + al_str(rc) + ")"));
    return [cons(label, al_at(st3, 0n)), al_at(st3, 1n), al_at(st3, 2n), al_at(st3, 3n), al_at(st3, 4n)];
  } else if ((nsk > 0n)) {
    const tools = tk.skipTools(skips);
    const toolsDisp = ((al_len(tools) > 0n) ? tools : "see [SKIP] lines");
    const toolsSum = ((al_len(tools) > 0n) ? tools : "unspecified");
    const verdict = ("[PASS-WITH-SKIPS] " + label + " (" + al_str(nsk) + " skipped: " + toolsDisp + "; skipped checks are NOT verified)" + durSfx);
    const stepRec = ("  " + label + ": " + al_str(nsk) + " skipped (" + toolsSum + ")");
    const st3 = xrtEmitLine(st2, verdict);
    return [
      al_at(st3, 0n),
      cons(stepRec, al_at(st3, 1n)),
      xrtAppendSkiplines(label, skips, al_at(st3, 2n)),
      al_at(st3, 3n),
      al_at(st3, 4n)
    ];
  } else {
    return xrtEmitLine(st2, ("[PASS] " + label + durSfx));
  }
}

/** Emit every string in xs sequentially through xrt-emit-line. */
/** @caps !io */
export function xrtEmitList(st: XrtState, xs: XrtStrList): XrtState {
  if ((xs === null)) {
    return st;
  } else {
    return xrtEmitList(xrtEmitLine(st, head(xs)), tail(xs));
  }
}

/** Emit failure labels prefixed with two spaces through xrt-emit-line. */
/** @caps !io */
export function xrtEmitFails(st: XrtState, xs: XrtStrList): XrtState {
  if ((xs === null)) {
    return st;
  } else {
    return xrtEmitFails(xrtEmitLine(st, ("  " + head(xs))), tail(xs));
  }
}

/** Print the honest final runner summary and return (cons rc final-state); skips never yield plain all-passed. */
/** @caps !io */
export function xrtSummary(st: XrtState): [bigint, XrtState] {
  const fails = reverse(al_at(st, 0n));
  const skipped = reverse(al_at(st, 1n));
  const skiplines = reverse(al_at(st, 2n));
  const nsteps = al_len(skipped);
  const nskips = al_len(skiplines);
  const st1 = xrtEmitLine(st, "=== alien-runner summary ===");
  const st2 = (
    (nsteps > 0n)
      ? (() => {
        const sa = xrtEmitLine(st1, ("SKIPPED: " + al_str(nskips) + " skipped check(s) in " + al_str(nsteps) + " step(s) (optional tools missing; NOT verified):"));
        const sb = xrtEmitList(sa, skipped);
        return xrtEmitList(sb, skiplines);
      })()
      : st1
  );
  if ((!(fails === null))) {
    const st3 = xrtEmitLine(st2, "FAILED steps:");
    const st4 = xrtEmitFails(st3, fails);
    return cons(1n, st4);
  } else if ((nsteps > 0n)) {
    const st3 = xrtEmitLine(st2, ("PASSED-WITH-SKIPS: all executed steps passed, but " + al_str(nskips) + " check(s) were skipped (see SKIPPED list above); this is NOT a full pass"));
    return cons(0n, st3);
  } else {
    const st3 = xrtEmitLine(st2, "all steps passed (0 checks skipped)");
    return cons(0n, st3);
  }
}

/** Whitelist of intentionally allowed duplicate top-level definitions (currently empty). */
export function xrtDupDefsAllow(): unknown {
  return null;
}

/** Test whether byte c is ASCII horizontal/vertical whitespace (space, tab, VT, FF, CR). */
export function xrtHwsByteP(c: unknown): unknown {
  return (
    al_bool((c === 32n)) ||
    (
      al_bool((c === 9n)) ||
      (al_bool((c === 11n)) || (al_bool((c === 12n)) || al_bool((c === 13n))))
    )
  );
}

/** Test whether byte c belongs to [a-z0-9-] for matching def-* definition form keywords. */
export function xrtDefDashByteP(c: unknown): unknown {
  return (
    (al_bool((c >= 97n)) && al_bool((c <= 122n))) ||
    ((al_bool((c >= 48n)) && al_bool((c <= 57n))) || al_bool((c === 45n)))
  );
}

/** Verify every byte in kw[i..n) is in [a-z0-9-]. */
export function xrtAllDefDashP(kw: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return true;
  } else if (al_truthy(xrtDefDashByteP(al_at(kw, i)))) {
    return xrtAllDefDashP(kw, al_wrap((i + 1n)), n);
  } else {
    return null;
  }
}

/** Test whether a column-0 form head matches def|defun|defun-local|defmacro|defvar|defconst|defstruct|defn|def-[a-z0-9-]*. */
export function xrtDefKeywordP(kw: unknown): unknown {
  return (
    al_equal(kw, "def")
      ? true
      : (
        al_equal(kw, "defun")
          ? true
          : (
            al_equal(kw, "defun-local")
              ? true
              : (
                al_equal(kw, "defmacro")
                  ? true
                  : (
                    al_equal(kw, "defvar")
                      ? true
                      : (
                        al_equal(kw, "defconst")
                          ? true
                          : (
                            al_equal(kw, "defstruct")
                              ? true
                              : (
                                al_equal(kw, "defn")
                                  ? true
                                  : (
                                    (al_len(kw) >= 4n)
                                      ? (al_truthy(s.startsWith(kw, "def-")) ? xrtAllDefDashP(kw, 4n, al_len(kw)) : null)
                                      : null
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

/** Test whether byte c terminates the defined name token in dup_defs_check (whitespace or []()). */
export function xrtNameDelimP(c: unknown): unknown {
  return al_or(
    xrtHwsByteP(c),
    () => (
      al_bool((c === 10n)) ||
      (
        al_bool((c === 40n)) ||
        (al_bool((c === 41n)) || (al_bool((c === 91n)) || al_bool((c === 93n))))
      )
    )
  );
}

/** Scan forward over non-whitespace bytes to find the end of a column-0 form keyword. */
export function xrtScanKwEnd(ln: unknown, i: unknown, n: unknown): unknown {
  if (((i < n) &&
    (!(al_truthy(xrtHwsByteP(al_at(ln, i))))) &&
    (!(al_at(ln, i) === 40n)) &&
    (!(al_at(ln, i) === 41n)) &&
    (!(al_at(ln, i) === 91n)) &&
    (!(al_at(ln, i) === 93n)))) {
    return xrtScanKwEnd(ln, al_wrap((i + 1n)), n);
  } else {
    return i;
  }
}

/** Scan forward past horizontal whitespace bytes. */
export function xrtSkipHws(ln: unknown, i: unknown, n: unknown): unknown {
  if (((i < n) && al_truthy(xrtHwsByteP(al_at(ln, i))))) {
    return xrtSkipHws(ln, al_wrap((i + 1n)), n);
  } else {
    return i;
  }
}

/** Scan forward over name token bytes (anything except whitespace, '[', ']', '(', ')'). */
export function xrtScanNameEnd(ln: unknown, i: unknown, n: unknown): unknown {
  if (((i < n) && (!(al_truthy(xrtNameDelimP(al_at(ln, i))))))) {
    return xrtScanNameEnd(ln, al_wrap((i + 1n)), n);
  } else {
    return i;
  }
}

/** Extract the top-level defined symbol name from a column-0 source line (plain or generic header), or return nil if not a definition. */
export function xrtExtractDefName(ln: string): string | null {
  const n = al_len(ln);
  if (((n < 5n) || (!(al_at(ln, 0n) === 40n)))) {
    return null;
  } else {
    const kwEnd = xrtScanKwEnd(ln, 1n, n);
    const kw = al_sub(ln, 1n, kwEnd);
    if (((!al_truthy(xrtDefKeywordP(kw))) ||
      (kwEnd >= n) ||
      (!(al_truthy(xrtHwsByteP(al_at(ln, kwEnd))))))) {
      return null;
    } else {
      const nm0 = xrtSkipHws(ln, kwEnd, n);
      const nmStart = (((nm0 < n) && (al_at(ln, nm0) === 40n)) ? xrtSkipHws(ln, al_wrap((nm0 + 1n)), n) : nm0);
      const nmEnd = xrtScanNameEnd(ln, nmStart, n);
      if ((nmEnd > nmStart)) {
        return al_sub(ln, nmStart, nmEnd);
      } else {
        return null;
      }
    }
  }
}

/**
 * Test whether byte c ends a bare atom for the builtin reader (xa-std-is-delim: tab, LF, CR, space, `"`, `'`, `(`,
 * `)`, `,`, `;`, backtick), so the duplicate-definition scanner opens literals exactly where parse-lisp does.
 */
export function xrtReaderDelimP(c: bigint): boolean {
  return (
    al_bool((c === 9n)) ||
    (
      al_bool((c === 10n)) ||
      (
        al_bool((c === 13n)) ||
        (
          al_bool((c === 32n)) ||
          (
            al_bool((c === 34n)) ||
            (
              al_bool((c === 39n)) ||
              (
                al_bool((c === 40n)) ||
                (
                  al_bool((c === 41n)) ||
                  (al_bool((c === 44n)) || (al_bool((c === 59n)) || al_bool((c === 96n))))
                )
              )
            )
          )
        )
      )
    )
  );
}

/** Test whether ln[i] exists and is byte b. */
export function xrtByteAtP(ln: string, i: bigint, n: bigint, b: bigint): boolean {
  return (al_bool((i < n)) && al_bool((al_at(ln, i) === b)));
}

/**
 * Advance the reader's lexical state over ln[i..n): 0 = code, 34 = inside a "string", 124 = inside a |symbol| (both
 * span lines; a backslash escapes one byte). `at-tok` marks a token start, the only place `|` opens a symbol.
 */
export function xrtLexLineState(ln: string, i: bigint, n: bigint, st: bigint, atTok: boolean): bigint {
  if ((i >= n)) {
    return st;
  } else {
    const c = al_at(ln, i);
    if ((!(st === 0n))) {
      if ((c === 92n)) {
        return xrtLexLineState(ln, al_wrap((i + 2n)), n, st, null);
      } else if ((c === st)) {
        return xrtLexLineState(ln, al_wrap((i + 1n)), n, 0n, true);
      } else {
        return xrtLexLineState(ln, al_wrap((i + 1n)), n, st, null);
      }
    } else if ((!al_truthy(atTok))) {
      if (al_truthy(xrtReaderDelimP(c))) {
        return xrtLexLineState(ln, i, n, 0n, true);
      } else {
        return xrtLexLineState(ln, al_wrap((i + 1n)), n, 0n, null);
      }
    } else if ((c === 59n)) {
      return 0n;
    } else if (((c === 34n) || (c === 124n))) {
      return xrtLexLineState(ln, al_wrap((i + 1n)), n, c, null);
    } else if ((((c === 44n) && al_truthy(xrtByteAtP(ln, al_wrap((i + 1n)), n, 64n))) ||
      ((c === 35n) && al_truthy(xrtByteAtP(ln, al_wrap((i + 1n)), n, 40n))))) {
      return xrtLexLineState(ln, al_wrap((i + 2n)), n, 0n, true);
    } else if (al_truthy(xrtReaderDelimP(c))) {
      return xrtLexLineState(ln, al_wrap((i + 1n)), n, 0n, true);
    } else {
      return xrtLexLineState(ln, al_wrap((i + 1n)), n, 0n, null);
    }
  }
}

/** Return the lexical state after one whole line, skipping the byte walk when no byte can change it. */
export function xrtLineEndState(ln: string, st: bigint): bigint {
  if ((st === 0n)) {
    if (((bytesFindByte(ln, 0n, 34n) < 0n) && (bytesFindByte(ln, 0n, 124n) < 0n))) {
      return 0n;
    } else {
      return xrtLexLineState(ln, 0n, al_len(ln), 0n, true);
    }
  } else if (((bytesFindByte(ln, 0n, st) < 0n) && (bytesFindByte(ln, 0n, 92n) < 0n))) {
    return st;
  } else {
    return xrtLexLineState(ln, 0n, al_len(ln), st, null);
  }
}

/**
 * Collect column-0 definition names from lines that start outside every multi-line string or |symbol| literal
 * (embedded source payloads hold column-0 `(defun ...` text), returning (values names state-at-EOF).
 */
export function xrtCollectDefNamesLines(lines: XrtStrList, st: bigint, acc: XrtStrList): [XrtStrList, bigint] {
  if ((lines === null)) {
    return [acc, st];
  } else {
    const ln = head(lines);
    const nm = ((st === 0n) ? xrtExtractDefName(ln) : null);
    return xrtCollectDefNamesLines(tail(lines), xrtLineEndState(ln, st), ((nm === null) ? acc : cons(nm, acc)));
  }
}

/** Drop a line-0 `#!` shebang, which the builtin reader skips as a comment. */
export function xrtDropShebang(lines: XrtStrList): XrtStrList {
  if (((!(lines === null)) && al_truthy(s.startsWith(head(lines), "#!")))) {
    return tail(lines);
  } else {
    return lines;
  }
}

/**
 * Collect column-0 definition names across repo-relative files via pure read-file, returning (values names bad)
 * where bad lists the files that end inside a string or |symbol| literal (their line states cannot be trusted).
 */
/** @caps !fs-ro */
export function xrtCollectDefNamesFiles(rootDir: string, relFiles: XrtStrList, acc: XrtStrList, bad: XrtStrList): [XrtStrList, XrtStrList] {
  if ((relFiles === null)) {
    return [acc, bad];
  } else {
    const rel = head(relFiles);
    const full = sh.pathJoin(rootDir, rel);
    const src = (al_truthy(sh.fileP(full)) ? readFile(full) : "");
    const [acc2, st]: [XrtStrList, bigint] = xrtCollectDefNamesLines(xrtDropShebang(s.splitLines(src)), 0n, acc);
    return xrtCollectDefNamesFiles(rootDir, tail(relFiles), acc2, ((st === 0n) ? bad : cons(rel, bad)));
  }
}

/** Format the failure for files whose source ends inside a string or |symbol| literal. */
export function xrtUnterminatedMsg(files: XrtStrList): string {
  return ("unterminated string or |symbol| literal (duplicate-definition scan cannot trust its line state) in:\n" + stringJoin(reverse(files), "\n") + "\n");
}

/** Scan a sorted list of strings and return sorted unique names that appear at least twice (excluding whitelist). */
export function xrtFindSortedDups(xs: XrtStrList, prev: string | null, prevDup: boolean, allow: XrtStrList, acc: XrtStrList): XrtStrList {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const cur = head(xs);
    if (((!(prev === null)) && al_equal(cur, prev))) {
      if ((al_truthy(prevDup) || (!(member(cur, allow) === null)))) {
        return xrtFindSortedDups(tail(xs), cur, true, allow, acc);
      } else {
        return xrtFindSortedDups(tail(xs), cur, true, allow, cons(cur, acc));
      }
    } else {
      return xrtFindSortedDups(tail(xs), cur, null, allow, acc);
    }
  }
}

/** Compute sorted unique duplicate definition names from an unsorted list of extracted names. */
export function xrtDupNamesOnly(names: XrtStrList): XrtStrList {
  return xrtFindSortedDups(s.sortStrings(names), null, null, xrtDupDefsAllow(), null);
}

/** Check each tools/*.aln file individually for duplicate top-level definitions and unterminated literals. */
/** @caps !fs-ro */
export function xrtDupDefsToolsLoop(rootDir: string, files: XrtStrList, outRev: XrtStrList, failP: boolean): [boolean, XrtStrList] {
  if ((files === null)) {
    return [failP, outRev];
  } else {
    const rel = head(files);
    const [names, bad]: [XrtStrList, XrtStrList] = xrtCollectDefNamesFiles(rootDir, [rel], null, null);
    const dups = xrtDupNamesOnly(names);
    const out1 = ((bad === null) ? outRev : cons(xrtUnterminatedMsg(bad), outRev));
    const out2 = (
      (dups === null)
        ? out1
        : cons(("duplicate top-level definition in " + rel + ":\n" + stringJoin(dups, "\n") + "\n"), out1)
    );
    return xrtDupDefsToolsLoop(rootDir, tail(files), out2, (al_truthy(failP) ? failP : (al_bool((!(bad === null))) || al_bool((!(dups === null))))));
  }
}

/** Check tools/*.aln (per file) and src/xa_*.aln (across modules, excluding xa_compiler_all.aln) for duplicate defs. */
/** @caps !fs-ro */
export function xrtDupDefsCheck(rootDir: string): XrtCmdRes {
  const toolFiles = xrtListMatchingFiles(rootDir, "tools", "", ".aln", null);
  const srcFiles = xrtListMatchingFiles(rootDir, "src", "xa_", ".aln", "xa_compiler_all.aln");
  const [fail1, out1]: [boolean, XrtStrList] = xrtDupDefsToolsLoop(rootDir, toolFiles, null, null);
  const [srcNames, srcBad]: [XrtStrList, XrtStrList] = xrtCollectDefNamesFiles(rootDir, srcFiles, null, null);
  const srcDups = xrtDupNamesOnly(srcNames);
  const out1b = ((srcBad === null) ? out1 : cons(xrtUnterminatedMsg(srcBad), out1));
  const fail2 = (al_truthy(fail1) ? fail1 : (al_bool((!(srcBad === null))) || al_bool((!(srcDups === null)))));
  const out2 = (
    (srcDups === null)
      ? out1b
      : cons(
        ("duplicate top-level definition across src/xa_*.aln:\n" + stringJoin(srcDups, "\n") + "\n"),
        out1b
      )
  );
  return [(al_truthy(fail2) ? 1n : 0n), bytesConcat(reverse(out2)), ""];
}

/** Scan one line of tools/bootstrap/stage0_vm.c for every `reg_builtin(vm, "<nonempty>"` registration. */
export function xrtScanVmBuiltinsLine(ln: unknown, pos: unknown, n: unknown, have: unknown): unknown {
  const hit = stringFind(ln, "reg_builtin(vm,", pos);
  if ((hit < 0n)) {
    return have;
  } else {
    const p1 = xrtSkipHws(ln, al_wrap((hit + 15n)), n);
    if (((p1 < n) && (al_at(ln, p1) === 34n))) {
      const q2 = bytesFindByte(ln, al_wrap((p1 + 1n)), 34n);
      if ((q2 < 0n)) {
        return have;
      } else if ((q2 > al_wrap((p1 + 1n)))) {
        const nm = al_sub(ln, al_wrap((p1 + 1n)), q2);
        return xrtScanVmBuiltinsLine(ln, al_wrap((q2 + 1n)), n, mapPut(have, nm, true));
      } else {
        return xrtScanVmBuiltinsLine(ln, al_wrap((q2 + 1n)), n, have);
      }
    } else {
      return xrtScanVmBuiltinsLine(ln, al_wrap((hit + 15n)), n, have);
    }
  }
}

/** Scan tools/bootstrap/stage0_vm.c line-by-line for every `reg_builtin(vm, "<name>"` registration and return a HAMT set. */
export function xrtScanVmBuiltinsLines(lines: unknown, have: unknown): unknown {
  if ((lines === null)) {
    return have;
  } else {
    const ln = head(lines);
    return xrtScanVmBuiltinsLines(tail(lines), xrtScanVmBuiltinsLine(ln, 0n, al_len(ln), have));
  }
}

/** Find the byte offset of the first unquoted ';' comment character on a Lisp line, or n if absent. */
export function xrtLispCommentCut(ln: unknown, i: unknown, n: unknown, inStr: unknown, esc: unknown): unknown {
  if ((i >= n)) {
    return n;
  } else {
    const c = al_at(ln, i);
    if (al_truthy(inStr)) {
      if (al_truthy(esc)) {
        return xrtLispCommentCut(ln, al_wrap((i + 1n)), n, true, null);
      } else if ((c === 92n)) {
        return xrtLispCommentCut(ln, al_wrap((i + 1n)), n, true, true);
      } else if ((c === 34n)) {
        return xrtLispCommentCut(ln, al_wrap((i + 1n)), n, null, null);
      } else {
        return xrtLispCommentCut(ln, al_wrap((i + 1n)), n, true, null);
      }
    } else if ((c === 34n)) {
      return xrtLispCommentCut(ln, al_wrap((i + 1n)), n, true, null);
    } else if ((c === 59n)) {
      return i;
    } else {
      return xrtLispCommentCut(ln, al_wrap((i + 1n)), n, null, null);
    }
  }
}

/** Extract every double-quoted string literal on a comment-stripped line, deduplicating via seen map. */
export function xrtExtractQuotedLoop(ln: string, pos: bigint, n: bigint, seen: XrtStrSet, accRev: XrtStrList): [XrtStrSet, XrtStrList] {
  const q1 = bytesFindByte(ln, pos, 34n);
  if (((q1 < 0n) || (al_wrap((q1 + 1n)) >= n))) {
    return [seen, accRev];
  } else {
    const q2 = bytesFindByte(ln, al_wrap((q1 + 1n)), 34n);
    if ((q2 < 0n)) {
      return [seen, accRev];
    } else {
      const nm = al_sub(ln, al_wrap((q1 + 1n)), q2);
      if (((al_len(nm) > 0n) && (!seen.has(nm)))) {
        return xrtExtractQuotedLoop(ln, al_wrap((q2 + 1n)), n, mapPut(seen, nm, true), cons(nm, accRev));
      } else {
        return xrtExtractQuotedLoop(ln, al_wrap((q2 + 1n)), n, seen, accRev);
      }
    }
  }
}

/** Parse xat-stage0-vm-names and xat-stage0-native-only-names from tools/xa_self_test.aln lines. */
export function xrtParseStage0Lists(lines: XrtStrList, sec: bigint, seenV: XrtStrSet, vmnRev: XrtStrList, seenN: XrtStrSet, natRev: XrtStrList): [XrtStrList, XrtStrList] {
  if ((lines === null)) {
    return [reverse(vmnRev), reverse(natRev)];
  } else {
    const ln = head(lines);
    const sec2 = (al_truthy(s.contains(ln, "(def xat-stage0-vm-names")) ? 1n : (al_truthy(s.contains(ln, "(def xat-stage0-native-only-names")) ? 2n : (al_truthy(s.contains(ln, "(def xat-stage0-builtins-map")) ? 0n : sec)));
    if (((sec2 === 1n) || (sec2 === 2n))) {
      const n = al_len(ln);
      const cut = xrtLispCommentCut(ln, 0n, n, null, null);
      const clean = ((cut < n) ? al_sub(ln, 0n, cut) : ln);
      if ((sec2 === 1n)) {
        const [sv2, vr2]: [XrtStrSet, XrtStrList] = xrtExtractQuotedLoop(clean, 0n, al_len(clean), seenV, vmnRev);
        return xrtParseStage0Lists(tail(lines), sec2, sv2, vr2, seenN, natRev);
      } else {
        const [sn2, nr2]: [XrtStrSet, XrtStrList] = xrtExtractQuotedLoop(clean, 0n, al_len(clean), seenN, natRev);
        return xrtParseStage0Lists(tail(lines), sec2, seenV, vmnRev, sn2, nr2);
      }
    } else {
      return xrtParseStage0Lists(tail(lines), sec2, seenV, vmnRev, seenN, natRev);
    }
  }
}

/** Partition names into those missing from have (want-present = nil) or unexpectedly present (want-present = t). */
export function xrtFilterHave(names: XrtStrList, have: XrtStrSet, wantPresent: boolean, acc: XrtStrList): XrtStrList {
  if ((names === null)) {
    return reverse(acc);
  } else {
    const nm = head(names);
    const inH = al_bool(have.has(nm));
    if (al_truthy((al_truthy(wantPresent) ? inH : al_bool((!al_truthy(inH)))))) {
      return xrtFilterHave(tail(names), have, wantPresent, cons(nm, acc));
    } else {
      return xrtFilterHave(tail(names), have, wantPresent, acc);
    }
  }
}

/** Pure Alien port of stage0_map_check: verify xat-stage0-vm-names vs tools/bootstrap/stage0_vm.c builtins. */
/** @caps !fs-ro */
export function xrtStage0MapCheck(repoRoot: string): XrtCmdRes {
  const vmPath = sh.pathJoin(repoRoot, "tools/bootstrap/stage0_vm.c");
  const stPath = sh.pathJoin(repoRoot, "tools/self_test/xa_st_core.aln");
  if ((!al_truthy(sh.fileP(vmPath)))) {
    return [1n, "", ("missing " + vmPath + "\n")];
  } else if ((!al_truthy(sh.fileP(stPath)))) {
    return [1n, "", ("missing " + stPath + "\n")];
  } else {
    const vmSrc = readFile(vmPath);
    const have = xrtScanVmBuiltinsLines(s.splitLines(vmSrc), new Map());
    const stSrc = readFile(stPath);
    const [vmn, nat]: [XrtStrList, XrtStrList] = xrtParseStage0Lists(s.splitLines(stSrc), 0n, new Map(), null, new Map(), null);
    const miss = xrtFilterHave(vmn, have, null, null);
    const both = xrtFilterHave(nat, have, true, null);
    const m1 = (
      (miss === null)
        ? null
        : [("names in xat-stage0-vm-names missing from stage0_vm.c: " + stringJoin(miss, " "))]
    );
    const m2 = (
      (both === null)
        ? m1
        : append(
          m1,
          [("names in xat-stage0-native-only-names that stage0_vm.c provides (move them): " + stringJoin(both, " "))]
        )
    );
    const m3 = (
      ((vmn === null) || (nat === null))
        ? append(m2, ["could not parse the stage0 name lists"])
        : m2
    );
    if ((m3 === null)) {
      return [0n, "", ""];
    } else {
      return [1n, (stringJoin(m3, "\n") + "\n"), ""];
    }
  }
}

/** Resolve an executable command token (slash path or strict PATH-order lookup along search-path). */
/** @caps !fs-ro */
export function xrtResolveBinInPath(bin: unknown, searchPath: string): string | null {
  if (((!stringp(bin)) || (al_len(bin) === 0n))) {
    return null;
  } else if (al_truthy(s.contains(bin, "/"))) {
    if ((al_truthy(sh.fileP(bin)) && al_truthy(sh.execP(bin)))) {
      return bin;
    } else {
      return null;
    }
  } else {
    return xrtWhichInPath(bin, searchPath);
  }
}

/** Compile tools/bootstrap/stage0_vm.c with CC into a private temp dir and run --self-test ([SKIP] if CC absent). */
/** @caps (!fs !exec) */
export function xrtStage0VmSelftest(repoRoot: string, ccCmd: unknown, augPath: string): XrtCmdRes {
  const parts0 = s.splitWs((stringp(ccCmd) ? ccCmd : ""));
  const parts = ((parts0 === null) ? ["cc"] : parts0);
  const ccBin = head(parts);
  const resolved = xrtResolveBinInPath(ccBin, augPath);
  if ((resolved === null)) {
    return [0n, ("[SKIP] stage0_vm --self-test: " + ccBin + " not found\n"), ""];
  } else {
    const s0d = sh.mktempDir("alien-s0vm");
    if ((s0d === null)) {
      return [1n, "", "stage0_vm_selftest: failed to create temp dir\n"];
    } else {
      const outBin = sh.pathJoin(s0d, "stage0_vm");
      const srcC = sh.pathJoin(repoRoot, "tools/bootstrap/stage0_vm.c");
      const envp = [cons("PATH", augPath)];
      const compileArgv = append(
        cons(resolved, tail(parts)),
        ["-O2", "-std=c11", "-Wall", "-Wextra", "-o", outBin, srcC, "-lm"]
      );
      const cr = xrtAsCmdRes(sh.execEnv(envp, compileArgv, ""));
      if ((!(al_at(cr, 0n) === 0n))) {
        sh.rmRf(s0d);
        return cr;
      } else {
        const rr = xrtAsCmdRes(sh.execEnv(envp, [outBin, "--self-test"], ""));
        sh.rmRf(s0d);
        return [
          al_at(rr, 0n),
          xrtCombineOutput(xrtCombineOutput(al_at(cr, 1n), al_at(cr, 2n)), al_at(rr, 1n)),
          al_at(rr, 2n)
        ];
      }
    }
  }
}

/** Canonical ordered list of the 101 compiler modules matching Makefile COMPILER_MODULES. */
export function xrtCompilerModules(): unknown {
  return [
    "src/xa_ir_asm.aln",
    "src/xa_ir_asm_enc.aln",
    "src/xa_obj_elf.aln",
    "src/xa_obj_macho.aln",
    "src/xa_obj_coff.aln",
    "src/xa_obj_wasm.aln",
    "src/xa_stdlib.aln",
    "src/xa_stdlib_embed.aln",
    "src/xa_air.aln",
    "src/xa_air_fmt.aln",
    "src/xa_air_verify.aln",
    "src/xa_air_selftest.aln",
    "src/xa_air_lower.aln",
    "src/xa_air_lower_plan.aln",
    "src/xa_air_lower_expr.aln",
    "src/xa_air_lower_mod.aln",
    "src/xa_air_lower_dual.aln",
    "src/xa_air_lower_h2l.aln",
    "src/xa_air_lower_h2l_ops.aln",
    "src/xa_air_lower_h2l_flow.aln",
    "src/xa_air_lower_tvec.aln",
    "src/xa_ffi_abi.aln",
    "src/xa_air_rt.aln",
    "src/xa_air_rt_expand.aln",
    "src/xa_air_rt_core.aln",
    "src/xa_air_rt_core_str.aln",
    "src/xa_air_rt_link.aln",
    "src/xa_air_rt_pal.aln",
    "src/xa_air_rt_pal_ffi.aln",
    "src/xa_air_rt_pal_lib.aln",
    "src/xa_air_rt_pal_win.aln",
    "src/xa_air_rt_w1_num.aln",
    "src/xa_air_rt_w1_num_big.aln",
    "src/xa_air_rt_w1_data.aln",
    "src/xa_air_rt_w1_data_hamt_a.aln",
    "src/xa_air_rt_w1_data_hamt_b.aln",
    "src/xa_air_rt_w1_data_str.aln",
    "src/xa_air_rt_w1_data_pvec.aln",
    "src/xa_air_rt_w1_data_bytes.aln",
    "src/xa_air_rt_w1_data_poly.aln",
    "src/xa_air_rt_w1_data_aead.aln",
    "src/xa_air_rt_w1_sys.aln",
    "src/xa_air_rt_w1_sys_gc.aln",
    "src/xa_air_rt_w1_sys_gc_b.aln",
    "src/xa_air_rt_w1_sys_io.aln",
    "src/xa_air_rt_w1_fd.aln",
    "src/xa_air_rt_w1_uring.aln",
    "src/xa_air_rt_w2_sb.aln",
    "src/xa_air_rt_w2_sb_iso.aln",
    "src/xa_air_rt_w2_par.aln",
    "src/xa_air_rt_w2_par_lock.aln",
    "src/xa_air_rt_w2_par_pool.aln",
    "src/xa_air_rt_w2_par_tcp.aln",
    "src/xa_air_rt_x64_tmpl.aln",
    "src/xa_air_rt_x64_tmpl_core.aln",
    "src/xa_air_rt_x64_tmpl_num.aln",
    "src/xa_air_rt_x64_tmpl_data.aln",
    "src/xa_air_rt_x64_tmpl_sys.aln",
    "src/xa_air_rt_x64_tmpl_sb.aln",
    "src/xa_air_rt_x64_tmpl_par.aln",
    "src/xa_air_rt_x64_tmpl_pal.aln",
    "src/xa_air_opt.aln",
    "src/xa_air_opt_airh.aln",
    "src/xa_air_opt_sroa.aln",
    "src/xa_air_opt_ipa.aln",
    "src/xa_air_opt_airl_a.aln",
    "src/xa_air_opt_licm.aln",
    "src/xa_air_opt_loop.aln",
    "src/xa_air_opt_loop_vec.aln",
    "src/xa_air_opt_loop_slp.aln",
    "src/xa_air_opt_kb.aln",
    "src/xa_air_opt_airl_b.aln",
    "src/xa_air_opt_pwf.aln",
    "src/xa_air_opt_selftest.aln",
    "src/xa_air_ra.aln",
    "src/xa_air_ra_live.aln",
    "src/xa_air_ra_alloc.aln",
    "src/xa_air_ra_emit.aln",
    "src/xa_be_x64.aln",
    "src/xa_be_x64_isel_a.aln",
    "src/xa_be_x64_isel_b.aln",
    "src/xa_be_x64_term.aln",
    "src/xa_be_x64_peep.aln",
    "src/xa_be_x64_opts_a.aln",
    "src/xa_be_x64_opts_b.aln",
    "src/xa_be_x64_api.aln",
    "src/xa_be_x64_selftest_a.aln",
    "src/xa_be_x64_selftest_b.aln",
    "src/xa_be_x64_leaf.aln",
    "src/xa_be_a64.aln",
    "src/xa_be_a64_asm_a.aln",
    "src/xa_be_a64_asm_b.aln",
    "src/xa_be_a64_elf.aln",
    "src/xa_be_a64_abi.aln",
    "src/xa_be_a64_isel_a.aln",
    "src/xa_be_a64_isel_b.aln",
    "src/xa_be_a64_term.aln",
    "src/xa_be_a64_api_a.aln",
    "src/xa_be_a64_api_b.aln",
    "src/xa_be_a64_peep.aln",
    "src/xa_be_a64_prog_a.aln",
    "src/xa_be_a64_prog_b.aln",
    "src/xa_be_a64_selftest_a.aln",
    "src/xa_be_a64_selftest_b.aln",
    "src/xa_be_wasm.aln",
    "src/xa_be_wasm_isel.aln",
    "src/xa_comp_mac.aln",
    "src/xa_comp_mac_struct.aln",
    "src/xa_comp_mac_match.aln",
    "src/xa_comp_mpat.aln",
    "src/xa_comp_mac_expand.aln",
    "src/xa_comp_mac_hygiene.aln",
    "src/xa_comp_mac_module.aln",
    "src/xa_comp_traits.aln",
    "src/xa_comp_traits_mono.aln",
    "src/xa_comp_traits_prepass.aln",
    "src/xa_comp_traits_mp.aln",
    "src/xa_comp_traits_at.aln",
    "src/xa_comp_traits_xu.aln",
    "src/xa_comp_tref.aln",
    "src/xa_comp_trdyn.aln",
    "src/xa_comp_types.aln",
    "src/xa_comp_types_unify.aln",
    "src/xa_comp_types_join.aln",
    "src/xa_comp_types_bipoly.aln",
    "src/xa_comp_types_apply.aln",
    "src/xa_comp_types_chk.aln",
    "src/xa_comp_types_strict.aln",
    "src/xa_comp_o2.aln",
    "src/xa_comp_o2_rewrite.aln",
    "src/xa_comp_o2_fbip.aln",
    "src/xa_comp_o2_noalloc.aln",
    "src/xa_comp_caps.aln",
    "src/xa_comp_caps_check.aln",
    "src/xa_comp_borrow.aln",
    "src/xa_comp_effclaim.aln",
    "src/xa_comp_sym.aln",
    "src/xa_comp_vecn.aln",
    "src/xa_comp_refine.aln",
    "src/xa_comp_refine_ctr.aln",
    "src/xa_comp_rec.aln",
    "src/xa_comp_rec_ty.aln",
    "src/xa_comp_mty.aln",
    "src/xa_comp_mod.aln",
    "src/xa_comp_mod_xao.aln",
    "src/xa_comp_mod_iface.aln",
    "src/xa_comp_mod_macro.aln",
    "src/xa_comp_mod_mprelude.aln",
    "src/xa_comp_mod_mir.aln",
    "src/xa_comp_mod_tramp.aln",
    "src/xa_comp_mod_m4b.aln",
    "src/xa_comp_mod_obj.aln",
    "src/xa_comp_modscope.aln",
    "src/xa_comp_word.aln",
    "src/xa_comp_aead_x64.aln",
    "src/xa_comp_aead_a64.aln",
    "src/xa_dwarf_cfi.aln",
    "src/xa_dwarf.aln",
    "src/xa_dwarf_obj.aln",
    "src/xa_dwarf_stmt.aln",
    "src/xa_dwarf_a64.aln",
    "src/xa_dwarf_loc.aln",
    "src/xa_acr_driver.aln",
    "src/xa_acr_x64_switch.aln",
    "src/xa_acr_a64_switch.aln",
    "src/xa_acr_links.aln",
    "src/xa_acr_runtime.aln",
    "src/xa_acr_runtime_core.aln",
    "src/xa_acr_runtime_sched.aln",
    "src/xa_acr_dirty_io.aln",
    "src/xa_acr_dirty_io_pool.aln",
    "src/xa_acr_reactor.aln",
    "src/xa_acr_reactor_uring.aln",
    "src/xa_acr_reactor_core.aln",
    "src/xa_acr_reactor_net.aln",
    "src/xa_acr_reactor_node.aln",
    "src/xa_acr_reactor_tcp.aln",
    "src/xa_acr_uring_pbuf.aln",
    "src/xa_acr_par.aln",
    "src/xa_acr_pass.aln",
    "src/xa_acr_compile.aln",
    "src/xa_acr_compile_a64.aln"
  ];
}

/** Populate stub compiler module files under temp-dir/src for assemble atomicity verification. */
/** @caps !fs */
export function xrtWriteStubModules(dir: unknown, mods: unknown): unknown {
  if ((mods === null)) {
    return null;
  } else {
    const m = head(mods);
    writeFile(sh.pathJoin(dir, m), (";; " + m + "\n"));
    return xrtWriteStubModules(dir, tail(mods));
  }
}

/** Compare two regular files byte-for-byte without nesting xa-try (caller provides error boundary). */
/** @caps !fs-ro */
export function xrtFilesEqRaw(p1: unknown, p2: unknown): unknown {
  return (
    al_truthy(sh.fileP(p1))
      ? (al_truthy(sh.fileP(p2)) ? al_equal(readFile(p1), readFile(p2)) : null)
      : null
  );
}

/** Run optional Makefile assemble stale-rebuild, failure-preservation, and SIGTERM interruption checks. */
/** @caps (!fs !exec) */
export function xrtAssembleMakeChecks(repoRoot: string, d: string, out: string, expected: string, last: string, makeParts: XrtStrList, makeResolved: string, toResolved: string, augPath: string): XrtCmdRes {
  const envp = [cons("PATH", augPath), cons("MAKEFLAGS", null), cons("MFLAGS", null), cons("MAKELEVEL", null)];
  const mkArgv = append(cons(makeResolved, tail(makeParts)), ["--no-print-directory", "-s", "-C", d, "assemble"]);
  const cpOk = sh.cpFile(sh.pathJoin(repoRoot, "Makefile"), sh.pathJoin(d, "Makefile"));
  if ((!al_truthy(cpOk))) {
    return [1n, "", "assemble-atomicity: failed to copy Makefile\n"];
  } else {
    const r1 = xrtAsCmdRes(sh.execEnv(envp, mkArgv, ""));
    if ((!(al_at(r1, 0n) === 0n))) {
      return r1;
    } else if ((!(al_truthy(xrtFilesEqRaw(out, expected))))) {
      return [1n, "", "assemble-atomicity: make assemble output mismatch\n"];
    } else {
      writeFile(out, "stale\n");
      const r2 = xrtAsCmdRes(sh.execEnv(envp, mkArgv, ""));
      if ((!(al_at(r2, 0n) === 0n))) {
        return r2;
      } else if ((!(al_truthy(xrtFilesEqRaw(out, expected))))) {
        return [1n, "", "assemble-atomicity: make assemble failed to rebuild stale output\n"];
      } else {
        const lastBak = sh.pathJoin(d, "last-module");
        if ((!(al_truthy(sysRename(last, lastBak)) && al_truthy(sysMkdir(last))))) {
          return [1n, "", "assemble-atomicity: failed to replace last module with directory\n"];
        } else {
          const r3 = xrtAsCmdRes(sh.execEnv(envp, mkArgv, ""));
          if ((al_at(r3, 0n) === 0n)) {
            return [1n, "", "make assemble unexpectedly succeeded on directory module\n"];
          } else if ((!(al_truthy(xrtFilesEqRaw(out, expected))))) {
            return [1n, "", "assemble-atomicity: make assemble clobbered output on error\n"];
          } else {
            sh.rmRf(last);
            const sigSh = ("set -eu; d=\"$1\"; last=\"$2\"; out=\"$3\"; exp=\"$4\"; to_bin=\"$5\"; shift 5; " + "writer=\"\"; cleanup_sig() { [ -z \"$writer\" ] || { kill -TERM \"$writer\" 2>/dev/null || true; wait \"$writer\" 2>/dev/null || true; }; rm -f -- \"$last\"; }; " + "trap 'cleanup_sig' EXIT; trap 'cleanup_sig; trap - EXIT; exit 1' HUP INT TERM; " + "mkfifo \"$last\"; " + "\"$to_bin\" 10s \"$@\" > \"$d/interruption\" 2>&1 & writer=$!; " + "while :; do set -- \"$d/src\"/.xa_compiler_all.*; [ ! -s \"$1\" ] || break; " + "if ! kill -0 \"$writer\" 2>/dev/null; then cat \"$d/interruption\"; exit 1; fi; " + "sleep 0.05 2>/dev/null || sleep 1; done; " + "kill -TERM \"$writer\"; if wait \"$writer\" 2>/dev/null; then exit 1; fi; writer=\"\"; " + "rm -f -- \"$last\"; cmp \"$out\" \"$exp\"");
            const sigArgv = append(["/bin/sh", "-c", sigSh, "_", d, last, out, expected, toResolved], mkArgv);
            const r4 = xrtAsCmdRes(sh.execEnv(envp, sigArgv, ""));
            sysRename(lastBak, last);
            return r4;
          }
        }
      }
    }
  }
}

/** Return the final element of a non-empty list, or nil if empty. */
// local
function xrtLastItem(xs: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if ((tail(xs) === null)) {
    return head(xs);
  } else {
    return xrtLastItem(tail(xs));
  }
}

/** Port of assemble_atomicity_check: test build/alien --assemble atomicity + optional make assemble checks. */
/** @caps (!fs !exec) */
export function xrtAssembleAtomicityCheck(repoRoot: string, makeCmd: unknown, augPath: string): XrtCmdRes {
  const d = sh.mktempDir("alien-asm");
  if ((d === null)) {
    return [1n, "", "assemble-atomicity: failed to create temp dir\n"];
  } else {
    const srcDir = sh.pathJoin(d, "src");
    const alienBin = sh.pathJoin(repoRoot, "build/alien");
    const out = sh.pathJoin(d, "src/xa_compiler_all.aln");
    const expected = sh.pathJoin(d, "expected");
    const mods = xrtCompilerModules();
    const lastMod = xrtLastItem(mods);
    const last = sh.pathJoin(d, lastMod);
    const lastBak = sh.pathJoin(d, "last-module");
    const oldLink = sh.pathJoin(d, "old");
    if ((!al_truthy(sysMkdir(srcDir)))) {
      sh.rmRf(d);
      return [1n, "", "assemble-atomicity: failed to create src dir\n"];
    } else {
      xrtWriteStubModules(d, mods);
      const r0 = xrtAsCmdRes(sh.execCmd([alienBin, "--assemble", srcDir], ""));
      if ((!(al_at(r0, 0n) === 0n))) {
        sh.rmRf(d);
        return r0;
      } else if ((!al_truthy(sh.fileP(out)))) {
        sh.rmRf(d);
        return [1n, "", "assemble-atomicity: build/alien --assemble produced no output\n"];
      } else {
        writeFile(expected, readFile(out));
        if ((!(al_truthy(sysRename(last, lastBak)) && al_truthy(sysMkdir(last))))) {
          sh.rmRf(d);
          return [1n, "", "assemble-atomicity: failed to stage directory module\n"];
        } else {
          const r1 = xrtAsCmdRes(sh.execCmd([alienBin, "--assemble", srcDir], ""));
          if ((al_at(r1, 0n) === 0n)) {
            sh.rmRf(d);
            return [1n, "", "build/alien --assemble unexpectedly succeeded on directory module\n"];
          } else if ((!(al_truthy(xrtFilesEqRaw(out, expected))))) {
            sh.rmRf(d);
            return [1n, "", "assemble-atomicity: build/alien --assemble clobbered output on error\n"];
          } else {
            sh.rmRf(last);
            if ((!(al_truthy(sysRename(lastBak, last))))) {
              sh.rmRf(d);
              return [1n, "", "assemble-atomicity: failed to restore last module\n"];
            } else {
              writeFile(out, "previous\n");
              const hlOk = sh.hardlink(out, oldLink);
              const r2 = (
                al_truthy(hlOk)
                  ? xrtAsCmdRes(sh.execCmd([alienBin, "--assemble", srcDir], ""))
                  : [1n, "", "assemble-atomicity: hardlink failed\n"]
              );
              if ((!(al_at(r2, 0n) === 0n))) {
                sh.rmRf(d);
                return r2;
              } else if (((!al_truthy(sh.fileP(oldLink))) || (!(al_equal(readFile(oldLink), "previous\n"))))) {
                sh.rmRf(d);
                return [1n, "", "assemble-atomicity: build/alien --assemble overwrote hardlink in place\n"];
              } else if ((!(al_truthy(xrtFilesEqRaw(out, expected))))) {
                sh.rmRf(d);
                return [1n, "", "assemble-atomicity: hardlink replacement output mismatch\n"];
              } else {
                const mp0 = s.splitWs((stringp(makeCmd) ? makeCmd : ""));
                const mp = ((mp0 === null) ? ["make"] : mp0);
                const mbin = head(mp);
                const mres = xrtResolveBinInPath(mbin, augPath);
                const tres = xrtWhichInPath("timeout", augPath);
                if (((!(mres === null)) && (!(tres === null)))) {
                  const rm = xrtAssembleMakeChecks(repoRoot, d, out, expected, last, mp, mres, tres, augPath);
                  sh.rmRf(d);
                  return rm;
                } else {
                  const sk = ((
                    (mres === null)
                      ? ("[SKIP] assemble-atomicity (make assemble checks): " + mbin + " not found\n")
                      : ""
                  ) + ((tres === null) ? "[SKIP] assemble-atomicity (make assemble checks): timeout not found\n" : ""));
                  sh.rmRf(d);
                  return [0n, sk, ""];
                }
              }
            }
          }
        }
      }
    }
  }
}

/** Build argv invoking a ported executable Alien script through build/alien-run. */
export function xrtAlnScript(repoRoot: unknown, alnRel: unknown, extraArgs: unknown): unknown {
  return cons(sh.pathJoin(repoRoot, "build/alien-run"), cons(alnRel, extraArgs));
}

/** Build argv invoking one of the kept POSIX shell scripts through /bin/sh. */
export function xrtShScript(shRel: unknown, extraArgs: unknown): unknown {
  return cons("/bin/sh", cons(shRel, extraArgs));
}

/** Execute argv inside repo-root with env-pairs, skipping the cd shell wrapper when already in repo-root. */
/** @caps !exec */
export function xrtExecInRepo(repoRoot: string, needCd: boolean, envPairs: unknown, argv: XrtStrList): XrtCmdRes {
  return xrtAsCmdRes((
    al_truthy(needCd)
      ? sh.execInDir(repoRoot, envPairs, argv, "")
      : sh.execEnv(envPairs, argv, "")
  ));
}

/** Run bench/verify/run_verify.aln --summary-selftest directly via build/alien-run (zero bash dependency). */
/** @caps (!fs-ro !exec) */
export function xrtVerifySummarySelftest(repoRoot: string, needCd: boolean, scriptPath: string): XrtCmdRes {
  const alnAbs = sh.pathJoin(repoRoot, "bench/verify/run_verify.aln");
  const envp = [cons("PATH", scriptPath)];
  if ((!al_truthy(sh.fileP(alnAbs)))) {
    return [1n, "", "[FAIL] bench/verify/run_verify.aln: file not found\n"];
  } else {
    return xrtExecInRepo(repoRoot, needCd, envp, xrtAlnScript(repoRoot, "bench/verify/run_verify.aln", ["--summary-selftest"]));
  }
}

/** Run bench/verify/run_verify.aln directly via build/alien-run (zero bash dependency; fails closed if missing). */
/** @caps (!fs-ro !exec) */
export function xrtRunVerifyCmd(repoRoot: string, needCd: boolean, scriptPath: string, extraArgs: XrtStrList): XrtCmdRes {
  const alnAbs = sh.pathJoin(repoRoot, "bench/verify/run_verify.aln");
  const envp = [cons("PATH", scriptPath)];
  if ((!al_truthy(sh.fileP(alnAbs)))) {
    return [1n, "", "[FAIL] bench/verify/run_verify.aln: file not found\n"];
  } else {
    return xrtExecInRepo(repoRoot, needCd, envp, xrtAlnScript(repoRoot, "bench/verify/run_verify.aln", extraArgs));
  }
}

/** Run a raw-socket TCP wire/auth check script for a given target inside a private temp dir ([SKIP] if python3 missing). */
/** @caps (!fs-ro !exec) */
export function xrtTcpCheck(repoRoot: string, needCd: boolean, scriptPath: string, kind: string, be: string): XrtCmdRes {
  const isWire = al_equal(kind, "wire");
  const labelBase = (al_truthy(isWire) ? "tcp-wire-and-mailbox-cap" : "tcp-handshake-negative-auth");
  const shRel = (al_truthy(isWire) ? "tests/act_tcp_check.sh" : "tests/act_auth_check.sh");
  const pfx = (al_truthy(isWire) ? "acttcp" : "actauth");
  if (((!(al_equal(be, "aarch64"))) && (xrtWhichInPath("python3", scriptPath) === null))) {
    return [0n, ("[SKIP] " + labelBase + " (" + be + "): python3 not found\n"), ""];
  } else {
    const td = sh.mktempDir(pfx);
    if ((td === null)) {
      return [1n, "", (labelBase + ": failed to create temp dir\n")];
    } else {
      const res = xrtExecInRepo(repoRoot, needCd, [cons("PATH", scriptPath), cons("TARGET", be)], xrtShScript(shRel, [td]));
      sh.rmRf(td);
      return res;
    }
  }
}

/** Run a script inside a private temp dir passed as its final argument, removing the temp dir afterward. */
/** @caps (!fs-ro !exec) */
export function xrtTempCmd(repoRoot: string, needCd: boolean, pfx: string, argvPrefix: XrtStrList, envPairs: unknown): XrtCmdRes {
  const td = sh.mktempDir(pfx);
  if ((td === null)) {
    return [1n, "", (pfx + ": failed to create temp dir\n")];
  } else {
    const res = xrtExecInRepo(repoRoot, needCd, envPairs, append(argvPrefix, [td]));
    sh.rmRf(td);
    return res;
  }
}

/** Run the ELF showcase after delaying the compiler beyond the old fixed startup wait. */
/** @caps (!fs !exec !try) */
export function xrtRunRemoteJitElf(repoRoot: string, needCd: boolean, scriptPath: string, bin: string, work: string): XrtCmdRes {
  const ck = sh.randHex(24n);
  const env = [cons("PATH", scriptPath), cons("ALIEN_NODE_COOKIE", ck)];
  const sleepBin = sh.sysWhich("sleep");
  if ((sleepBin === null)) {
    const r = xrtExecInRepo(repoRoot, needCd, env, [bin, "--call", "demo", "--args", "(\"build/alien-compiler\")"]);
    return [
      al_at(r, 0n),
      ("[SKIP] delayed remote JIT startup: sleep not found\n" + al_at(r, 1n)),
      al_at(r, 2n)
    ];
  } else {
    const comp = sh.pathJoin(work, "remote_jit_delayed_compiler");
    const wrapper = ("#!/bin/sh\n" + sleepBin + " 1 || exit $?\nexec build/alien-compiler \"$@\"\n");
    if (al_truthy(sh.writeAtomic(comp, wrapper, 448n))) {
      return xrtExecInRepo(repoRoot, needCd, env, [bin, "--call", "demo", "--args", formatSexp([comp])]);
    } else {
      return [1n, "", "remote_jit_tcp: failed to stage delayed compiler\n"];
    }
  }
}

/** Check that a server launch failure reports the child exit and leaves no staged files behind. */
/** @caps (!fs-ro !exec) */
export function xrtExRemoteJitCleanup(repoRoot: string, needCd: boolean, scriptPath: string, bin: string): XrtCmdRes {
  const td = sh.mktempDir("rjitfail");
  if ((td === null)) {
    return [1n, "", "remote_jit_tcp cleanup: failed to create temp dir"];
  } else {
    const env = [
      cons("PATH", scriptPath),
      cons("TMPDIR", td),
      cons("ALIEN_NODE_BIND", "127.0.0.1"),
      cons("ALIEN_NODE_COOKIE", sh.randHex(24n))
    ];
    const r = xrtExecInRepo(repoRoot, needCd, env, [bin, "--call", "demo", "--args", formatSexp([sh.pathJoin(td, "missing-compiler")])]);
    const left = sysReaddir(td);
    const cleaned = sh.rmRf(td);
    if ((!((al_at(r, 0n) === 1n) &&
      al_truthy(s.contains(al_at(r, 2n), "Remote JIT server exited (rc=127):"))))) {
      return [
        1n,
        al_at(r, 1n),
        ("remote_jit_tcp cleanup: expected the server's launch failure: " + al_at(r, 2n))
      ];
    } else if (al_truthy(left)) {
      return [1n, "", ("remote_jit_tcp cleanup: staging directory leaked: " + formatSexp(left))];
    } else if ((cleaned === null)) {
      return [1n, "", "remote_jit_tcp cleanup: failed to remove test temp dir"];
    } else {
      return [0n, "", ""];
    }
  }
}

/**
 * Compile examples/remote_jit_tcp.aln into the runner's private work directory and run it against a delayed
 * build/alien-compiler JIT server, requiring the exact shipped-AST reply.
 */
/** @caps (!fs !exec !try) */
export function xrtExRemoteJit(repoRoot: string, needCd: boolean, scriptPath: string, work: string): XrtCmdRes {
  const want = "(remote-jit-ok #<pid:1.1> (shipped-ast 2000000000000000000000000000000 4))";
  const bin = sh.pathJoin(work, "ex_remote_jit");
  const env0 = [cons("PATH", scriptPath)];
  const r1 = xrtExecInRepo(repoRoot, needCd, env0, ["build/alien", "--file", "examples/remote_jit_tcp.aln", "--out-elf", bin]);
  if ((!(al_at(r1, 0n) === 0n))) {
    return r1;
  } else {
    const r2 = xrtRunRemoteJitElf(repoRoot, needCd, scriptPath, bin, work);
    const out2 = s.rstripNl(al_at(r2, 1n));
    const baseOut = xrtCombineOutput(al_at(r1, 1n), (out2 + "\n"));
    const baseErr = xrtCombineOutput(al_at(r1, 2n), al_at(r2, 2n));
    if ((!(al_at(r2, 0n) === 0n))) {
      return [al_at(r2, 0n), xrtCombineOutput(al_at(r1, 1n), al_at(r2, 1n)), baseErr];
    } else if ((!(al_truthy(s.endsWith(out2, want))))) {
      return [
        1n,
        xrtCombineOutput(al_at(r1, 1n), ("FAIL: remote_jit_tcp unexpected output: " + out2 + "\n")),
        baseErr
      ];
    } else {
      const r3 = xrtExRemoteJitCleanup(repoRoot, needCd, scriptPath, bin);
      return [al_at(r3, 0n), xrtCombineOutput(baseOut, al_at(r3, 1n)), xrtCombineOutput(baseErr, al_at(r3, 2n))];
    }
  }
}

/** Compile and run the loopback exchange in both a native binary and two evaluator processes. */
/** @caps (!fs-ro !exec) */
export function xrtExTcpActors(repoRoot: string, needCd: boolean, scriptPath: string, work: string): XrtCmdRes {
  const bin = sh.pathJoin(work, "ex_tcp_actors");
  const env0 = [cons("PATH", scriptPath)];
  const r1 = xrtExecInRepo(repoRoot, needCd, env0, ["build/alien", "--file", "examples/tcp_actors.aln", "--out-elf", bin]);
  if ((!(al_at(r1, 0n) === 0n))) {
    return r1;
  } else {
    const env = cons(cons("ALIEN_NODE_BIND", "127.0.0.1"), cons(cons("ALIEN_NODE_COOKIE", sh.randHex(24n)), env0));
    const r2 = xrtExecInRepo(repoRoot, needCd, env, [bin, "--call", "demo"]);
    if ((!(al_at(r2, 0n) === 0n))) {
      return r2;
    } else {
      const r3 = xrtExecInRepo(repoRoot, needCd, env, [
        "build/alien-eval",
        "--eval-file",
        "examples/tcp_actors.aln",
        "--call",
        "demo-with-server",
        "--args",
        "((\"build/alien-eval\" \"--eval-file\" \"examples/tcp_actors.aln\"))"
      ]);
      const want = "(tcp-actors-ok 2000000000000000000000000000000 4)";
      if ((!(al_at(r3, 0n) === 0n))) {
        return r3;
      } else if ((!(al_equal(s.rstripNl(al_at(r2, 1n)), want) && al_equal(s.rstripNl(al_at(r3, 1n)), want)))) {
        return [
          1n,
          xrtCombineOutput(al_at(r2, 1n), al_at(r3, 1n)),
          "TCP actor exchange returned an unexpected result"
        ];
      } else {
        return [0n, xrtCombineOutput(al_at(r1, 1n), al_at(r2, 1n)), xrtCombineOutput(al_at(r1, 2n), al_at(r2, 2n))];
      }
    }
  }
}

/** Construct a tagged job spec vector #(kind label log-save payload). */
export function xrtMkJob(kind: string, label: string, logSave: string, payload: unknown): XrtJob {
  return [kind, label, logSave, payload];
}

/** Construct a plain external command job spec #(cmd label log-save #(argv env-pairs cwd timeout-secs)). */
export function xrtCmdJob(label: string, logSave: string, argv: XrtStrList, envPairs: unknown, cwd: unknown, timeoutSecs: unknown): XrtJob {
  return xrtMkJob(sym("cmd"), label, logSave, [argv, envPairs, cwd, timeoutSecs]);
}

/** Return the first n elements of xs in order. */
// local
function xrtTakeN(xs: unknown, n: bigint, acc: unknown): unknown {
  if (((xs === null) || (n <= 0n))) {
    return reverse(acc);
  } else {
    return xrtTakeN(tail(xs), al_wrap((n - 1n)), cons(head(xs), acc));
  }
}

/** Drop the first n elements of xs and return the remaining tail. */
// local
function xrtDropN(xs: unknown, n: bigint): unknown {
  if (((xs === null) || (n <= 0n))) {
    return xs;
  } else {
    return xrtDropN(tail(xs), al_wrap((n - 1n)));
  }
}

/** Run build/alien-fmt --check in bounded argv batches so large shard counts never overflow sys-exec argv limits. */
// local
/** @caps !exec */
function xrtFmtCheckBatched(files: unknown, envp: unknown, dir: unknown, outAcc: string, errAcc: string, rcAcc: bigint): XrtCmdRes {
  if ((files === null)) {
    return [rcAcc, outAcc, errAcc];
  } else {
    const batch = xrtTakeN(files, 100n, null);
    const rest = xrtDropN(files, 100n);
    const argv = cons("build/alien-fmt", cons("--check", batch));
    const r = xrtAsCmdRes(((dir === null) ? sh.execEnv(envp, argv, "") : sh.execInDir(dir, envp, argv, "")));
    const rc2 = ((!(al_at(r, 0n) === 0n)) ? al_at(r, 0n) : rcAcc);
    return xrtFmtCheckBatched(rest, envp, dir, xrtCombineOutput(outAcc, al_at(r, 1n)), xrtCombineOutput(errAcc, al_at(r, 2n)), rc2);
  }
}

/** Execute one tagged job; the caller owns the outer error boundary for reporting unhandled failures. */
/** @caps (!io !fs !exec !try) */
export function xrtExecJob(job: XrtJob): XrtJobRes {
  const kind = al_at(job, 0n);
  const pay = al_at(job, 3n);
  const t0 = sysTimeNs();
  const res = (al_eq(kind, sym("cmd")) ? (() => {
    const argv = al_at(pay, 0n);
    const envp = al_at(pay, 1n);
    const dir = al_at(pay, 2n);
    const tsecs = al_at(pay, 3n);
    return xrtAsCmdRes((((dir === null) && (tsecs === null)) ? sh.execEnv(envp, argv, "") : ((dir === null) ? sh.execTimeout(tsecs, envp, argv, "") : ((tsecs === null) ? sh.execInDir(dir, envp, argv, "") : (() => {
      const shArgv = cons(
        "/bin/sh",
        cons(
          "-c",
          cons(
            "CDPATH=; d=\"$1\"; case \"$d\" in -) d=\"./-\";; esac; cd -- \"$d\" && shift && exec -- \"$@\"",
            cons("_", cons(dir, argv))
          )
        )
      );
      return sh.execTimeout(tsecs, envp, shArgv, "");
    })()))));
  })() : (al_eq(kind, sym("temp-cmd")) ? xrtTempCmd(al_at(pay, 0n), al_at(pay, 1n), al_at(pay, 2n), al_at(pay, 3n), al_at(pay, 4n)) : (al_eq(kind, sym("dup-defs")) ? xrtDupDefsCheck(pay) : (al_eq(kind, sym("stage0-map")) ? xrtStage0MapCheck(pay) : (al_eq(kind, sym("stage0-vm")) ? xrtStage0VmSelftest(al_at(pay, 0n), al_at(pay, 1n), al_at(pay, 2n)) : (al_eq(kind, sym("assemble-atomicity")) ? xrtAssembleAtomicityCheck(al_at(pay, 0n), al_at(pay, 1n), al_at(pay, 2n)) : (al_eq(kind, sym("fmt-check")) ? xrtFmtCheckBatched(al_at(pay, 0n), al_at(pay, 1n), al_at(pay, 2n), "", "", 0n) : (al_eq(kind, sym("verify-selftest")) ? xrtVerifySummarySelftest(al_at(pay, 0n), al_at(pay, 1n), al_at(pay, 2n)) : (al_eq(kind, sym("verify-cmd")) ? xrtRunVerifyCmd(al_at(pay, 0n), al_at(pay, 1n), al_at(pay, 2n), al_at(pay, 3n)) : (al_eq(kind, sym("tcp-check")) ? xrtTcpCheck(al_at(pay, 0n), al_at(pay, 1n), al_at(pay, 2n), al_at(pay, 3n), al_at(pay, 4n)) : (al_eq(kind, sym("ex-remote-jit")) ? xrtExRemoteJit(al_at(pay, 0n), al_at(pay, 1n), al_at(pay, 2n), al_at(pay, 3n)) : (al_eq(kind, sym("ex-tcp-actors")) ? xrtExTcpActors(al_at(pay, 0n), al_at(pay, 1n), al_at(pay, 2n), al_at(pay, 3n)) : [1n, "", ("alien-runner: unknown job kind: " + al_str(kind))]))))))))))));
  const t1 = sysTimeNs();
  const ms = ((t1 > t0) ? al_div((t1 - t0), 1000000n) : 0n);
  return [al_at(res, 0n), al_at(res, 1n), al_at(res, 2n), ms];
}

/** Execute one job spec guarded by a single-depth xa-try boundary, returning #(rc out err elapsed-ms). */
/** @caps (!io !fs !exec !try) */
export function xrtExecJobSafe(job: XrtJob): XrtJobRes {
  const t0 = sysTimeNs();
  const tr = xaTry(
    ((): XrtJobRes => {
      return xrtExecJob(job);
    })
  );
  if (al_eq(al_at(tr, 0n), sym("ok"))) {
    return al_at(tr, 1n);
  } else {
    const t1 = sysTimeNs();
    const ms = ((t1 > t0) ? al_div((t1 - t0), 1000000n) : 0n);
    return [1n, "", ("alien-runner: unhandled step error: " + al_str(al_at(tr, 1n)) + "\n"), ms];
  }
}

/** Run one job serially and record its output and verdict in runner state (no duration suffix on serial runs). */
/** @caps (!io !fs !exec !try) */
export function xrtRunSerialStep(st: XrtState, job: XrtJob): XrtState {
  const res = xrtExecJobSafe(job);
  const comb = xrtCombineOutput(al_at(res, 1n), al_at(res, 2n));
  return xrtRecordStep(st, al_at(job, 1n), comb, al_at(res, 0n), "", al_at(job, 2n));
}

/** Run a list of jobs serially in order, threading runner state. */
/** @caps (!io !fs !exec !try) */
export function xrtRunSerialList(st: XrtState, jobs: readonly XrtJob[]): XrtState {
  if ((jobs === null)) {
    return st;
  } else {
    return xrtRunSerialList(xrtRunSerialStep(st, head(jobs)), tail(jobs));
  }
}

/** Test whether every job in jobs has kind 'cmd so the wave can delegate directly to exp.sh/run-parallel. */
export function xrtAllCmdJobsP(jobs: readonly XrtJob[]): boolean {
  if ((jobs === null)) {
    return true;
  } else if (al_eq(al_at(head(jobs), 0n), sym("cmd"))) {
    return xrtAllCmdJobsP(tail(jobs));
  } else {
    return null;
  }
}

/** Convert a list of 'cmd jobs into exp.sh/run-parallel 5-element spec vectors #(id argv env-pairs cwd timeout-secs). */
export function xrtJobsToShSpecs(jobs: readonly XrtJob[], acc: unknown): unknown {
  if ((jobs === null)) {
    return reverse(acc);
  } else {
    const j = head(jobs);
    const pay = al_at(j, 3n);
    return xrtJobsToShSpecs(tail(jobs), cons([al_at(j, 1n), al_at(pay, 0n), al_at(pay, 1n), al_at(pay, 2n), al_at(pay, 3n)], acc));
  }
}

/** Replay ordered subprocess results; missing or mismatched records must never turn into a passing wave. */
/** @caps (!io !fs !try) */
export function xrtRecordShResults(st: XrtState, jobs: readonly XrtJob[], results: unknown): XrtState {
  if ((jobs === null)) {
    if ((results === null)) {
      return st;
    } else {
      return xrtRecordStep(st, "unexpected extra wave result", "", 1n, "", "");
    }
  } else {
    const j = head(jobs);
    const label = al_at(j, 1n);
    const r = head(results);
    const st2 = ((results === null) ? xrtRecordStep(st, label, "[FAIL] wave job produced no result\n", 1n, "", al_at(j, 2n)) : ((!(al_equal(al_at(r, 0n), label))) ? xrtRecordStep(st, label, "[FAIL] wave result does not match its job\n", 1n, "", al_at(j, 2n)) : (() => {
      const comb = xrtCombineOutput(al_at(r, 2n), al_at(r, 3n));
      const secStr = (al_str(al_div(al_at(r, 4n), 1000n)) + "s");
      return xrtRecordStep(st, label, comb, al_at(r, 1n), secStr, al_at(j, 2n));
    })()));
    return xrtRecordShResults(st2, tail(jobs), tail(results));
  }
}

/** OS-thread worker actor loop executing heterogeneous wave jobs until receiving a nil shutdown sentinel. */
/** @caps (!io !fs !exec !actors !try) */
export function xrtWaveWorkerLoop(parent: Pid): unknown {
  const msg = recv();
  if ((msg === null)) {
    return null;
  } else {
    const idx = al_at(msg, 0n);
    const job = al_at(msg, 1n);
    const res = xrtExecJobSafe(job);
    send(parent, [sym("xrt-done"), self(), idx, res]);
    return xrtWaveWorkerLoop(parent);
  }
}

/** Tag each job with its 0-based submission index, returning (values total indexed-items). */
export function xrtIndexJobs(jobs: readonly XrtJob[], idx: bigint, acc: readonly XrtIdxJob[]): [bigint, readonly XrtIdxJob[]] {
  if ((jobs === null)) {
    return [idx, reverse(acc)];
  } else {
    return xrtIndexJobs(tail(jobs), al_wrap((idx + 1n)), cons([idx, head(jobs)], acc));
  }
}

/** Spawn and monitor nw bounded OS-thread worker actors reporting back to parent. */
/** @caps (!io !fs !exec !actors !try) */
export function xrtSpawnWorkers(parent: Pid, nw: bigint, acc: readonly Pid[]): readonly Pid[] {
  if ((nw <= 0n)) {
    return acc;
  } else {
    const pid = spawn(xrtWaveWorkerLoop, [parent]);
    monitor(pid);
    return xrtSpawnWorkers(parent, al_wrap((nw - 1n)), cons(pid, acc));
  }
}

/** Build a HAMT membership set tracking monitored worker PIDs whose DOWN notices have not yet been drained. */
export function xrtInitLive(pids: readonly Pid[], acc: XrtPidSet): XrtPidSet {
  if ((pids === null)) {
    return acc;
  } else {
    return xrtInitLive(tail(pids), mapPut(acc, head(pids), true));
  }
}

/** Dispatch one initial job to each worker actor and return (values rem-jobs pending active-map). */
/** @caps !actors */
export function xrtDispatchInit(pids: readonly Pid[], items: readonly XrtIdxJob[], pending: bigint, active: XrtActiveMap): [readonly XrtIdxJob[], bigint, XrtActiveMap] {
  if (((pids === null) || (items === null))) {
    return [items, pending, active];
  } else {
    const wpid = head(pids);
    const item = head(items);
    send(wpid, item);
    return xrtDispatchInit(tail(pids), tail(items), al_wrap((pending + 1n)), mapPut(active, wpid, item));
  }
}

/** Synthesize failure results for queued items if every monitored worker crashes unexpectedly. */
export function xrtFailRemaining(remItems: readonly XrtIdxJob[], reason: unknown, results: XrtResMap): XrtResMap {
  if ((remItems === null)) {
    return results;
  } else {
    const item = head(remItems);
    const idx = al_at(item, 0n);
    const errRes = [1n, "", ("[FAIL] wave job wrapper died without reporting a result: " + al_str(reason) + "\n"), 0n];
    return xrtFailRemaining(tail(remItems), reason, mapPut(results, idx, errRes));
  }
}

/** Coordinator loop collecting OS-thread worker results and monitor DOWN notices while feeding queued jobs. */
/** @caps !actors */
export function xrtWaveCoordLoop(remItems: readonly XrtIdxJob[], pending: bigint, results: XrtResMap, active: XrtActiveMap, live: XrtPidSet): [XrtResMap, XrtPidSet] {
  if ((pending <= 0n)) {
    return [results, live];
  } else {
    const ev = (() => {
      const __xar_msg = recv(); // recv-match
      if ((Array.isArray(__xar_msg) && __xar_msg.length === 4 && (__xar_msg[0] === sym("xrt-done")) && true && true && true)) {
        const wpid = __xar_msg[1];
        const idx = __xar_msg[2];
        const res = __xar_msg[3];
        if (live.has(wpid)) {
          return [sym("done"), wpid, idx, res];
        }
      }
      if ((isPair(__xar_msg) && (head(__xar_msg) === sym("down")) && (isPair(tail(__xar_msg)) && true && (isPair(tail(tail(__xar_msg))) && true && (tail(tail(tail(__xar_msg))) === null))))) {
        const wpid = head(tail(__xar_msg));
        const reason = head(tail(tail(__xar_msg)));
        if (live.has(wpid)) {
          return [sym("down"), wpid, reason];
        }
      }
      return null;
    })();
    if (al_eq(al_at(ev, 0n), sym("done"))) {
      const wpid = al_at(ev, 1n);
      const idx = al_at(ev, 2n);
      const res = al_at(ev, 3n);
      const results1 = mapPut(results, idx, res);
      const active1 = (active.has(wpid) ? mapDel(active, wpid) : active);
      if ((remItems === null)) {
        send(wpid, null);
        return xrtWaveCoordLoop(null, al_wrap((pending - 1n)), results1, active1, live);
      } else {
        const nxt = head(remItems);
        send(wpid, nxt);
        return xrtWaveCoordLoop(tail(remItems), pending, results1, mapPut(active1, wpid, nxt), live);
      }
    } else {
      const wpid = al_at(ev, 1n);
      const reason = al_at(ev, 2n);
      const live1 = mapDel(live, wpid);
      if ((!active.has(wpid))) {
        return xrtWaveCoordLoop(remItems, pending, results, active, live1);
      } else {
        const item = (active.get(wpid) ?? null);
        const idx = al_at(item, 0n);
        const errRes = [1n, "", ("[FAIL] wave job wrapper died without reporting a result: " + al_str(reason) + "\n"), 0n];
        const results1 = mapPut(results, idx, errRes);
        const active1 = mapDel(active, wpid);
        const pending1 = al_wrap((pending - 1n));
        if (((pending1 <= 0n) && pairp(remItems))) {
          return [xrtFailRemaining(remItems, reason, results1), live1];
        } else {
          return xrtWaveCoordLoop(remItems, pending1, results1, active1, live1);
        }
      }
    }
  }
}

/** Drain remaining worker monitor DOWN notices so none leak into subsequent wave calls. */
/** @caps !actors */
export function xrtDrainDowns(live: XrtPidSet): unknown {
  if ((al_len(live) <= 0n)) {
    return null;
  } else {
    const wpid = (() => {
      const __xar_msg = recv(); // recv-match
      if ((isPair(__xar_msg) && (head(__xar_msg) === sym("down")) && (isPair(tail(__xar_msg)) && true && (isPair(tail(tail(__xar_msg))) && true && (tail(tail(tail(__xar_msg))) === null))))) {
        const p = head(tail(__xar_msg));
        if (live.has(p)) {
          return p;
        }
      }
      return null;
    })();
    return xrtDrainDowns(mapDel(live, wpid));
  }
}

/** Replay indexed actor-pool results 0..total-1 in deterministic submission order into runner state. */
/** @caps (!io !fs !try) */
export function xrtRecordActorResults(st: XrtState, jobs: readonly XrtJob[], idx: bigint, results: XrtResMap): XrtState {
  if ((jobs === null)) {
    return st;
  } else {
    const j = head(jobs);
    const raw = (results.has(idx) ? (results.get(idx) ?? null) : null);
    const r = ((!(raw === null)) ? raw : [1n, "", "[FAIL] wave job produced no result\n", 0n]);
    const comb = xrtCombineOutput(al_at(r, 1n), al_at(r, 2n));
    const secStr = (al_str(al_div(al_at(r, 3n), 1000n)) + "s");
    const st2 = xrtRecordStep(st, al_at(j, 1n), comb, al_at(r, 0n), secStr, al_at(j, 2n));
    return xrtRecordActorResults(st2, tail(jobs), al_wrap((idx + 1n)), results);
  }
}

/** Clamp a wave worker count to 1..64 so high -j values are not artificially capped to 16 on Wave 1. */
export function xrtClampWaveJobs(n: unknown): bigint {
  if ((!numberp(n))) {
    return 1n;
  } else if ((n < 1n)) {
    return 1n;
  } else if ((n > 64n)) {
    return 64n;
  } else {
    return n;
  }
}

/** Identify known multi-second Wave 1 and example jobs so LPT scheduling dispatches them first to minimize straggler tails. */
// local
function xrtHeavyJobP(label: string): boolean {
  return (
    al_equal(label, "air-m6-selfhost") ||
    (
      al_equal(label, "air-m4b-selftest") ||
      (
        al_equal(label, "air-m5b-selftest") ||
        (
          al_equal(label, "alien-fmt --check") ||
          (
            al_equal(label, "alien-ir-verify --self-test") ||
            (
              al_equal(label, "cli-flag-handling") ||
              (
                al_equal(label, "air-m3-selftest") ||
                (
                  al_equal(label, "air-m4b-jit-selftest") ||
                  (
                    al_equal(label, "air-m6-features") ||
                    (
                      al_equal(label, "alien-s-selftest") ||
                      (
                        al_equal(label, "alien-s-num-selftest") ||
                        (
                          al_equal(label, "sync-doc-links --check") ||
                          (
                            al_equal(label, "stage0_vm --self-test") ||
                            (
                              al_equal(label, "alien-opt --self-test") ||
                              (
                                al_equal(label, "alien-render --self-test") ||
                                (
                                  al_equal(label, "alien-verify --self-test") ||
                                  (
                                    al_equal(label, "example: remote_jit_tcp.aln") ||
                                    (al_equal(label, "example: macros_demo.aln") || al_equal(label, "example: tcp_actors.aln"))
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

/** Partition indexed wave items into heavy-first LPT dispatch order while keeping original 0-based indices for deterministic replay. */
// local
function xrtPrioritizeItems(items: readonly XrtIdxJob[], heavy: readonly XrtIdxJob[], light: readonly XrtIdxJob[]): readonly XrtIdxJob[] {
  if ((items === null)) {
    return append(reverse(heavy), reverse(light));
  } else {
    const it = head(items);
    const lbl = al_at(al_at(it, 1n), 1n);
    if (al_truthy(xrtHeavyJobP(lbl))) {
      return xrtPrioritizeItems(tail(items), cons(it, heavy), light);
    } else {
      return xrtPrioritizeItems(tail(items), heavy, cons(it, light));
    }
  }
}

/** Execute a wave of jobs using the monitored OS-thread actor pool with LPT dispatch and deterministic submission-order replay. */
/** @caps (!io !fs !exec !actors !try) */
export function xrtRunWaveActors(st: XrtState, maxJobs: unknown, jobs: readonly XrtJob[]): XrtState {
  if ((jobs === null)) {
    return st;
  } else {
    const mj = xrtClampWaveJobs(maxJobs);
    const [total, items]: [bigint, readonly XrtIdxJob[]] = xrtIndexJobs(jobs, 0n, null);
    const dispatchItems = xrtPrioritizeItems(items, null, null);
    const nw = ((mj < total) ? mj : total);
    const pids = xrtSpawnWorkers(self(), nw, null);
    const live0 = xrtInitLive(pids, new Map());
    const [rem, pend, active]: [readonly XrtIdxJob[], bigint, XrtActiveMap] = xrtDispatchInit(pids, dispatchItems, 0n, new Map());
    const [resMap, liveRem]: [XrtResMap, XrtPidSet] = xrtWaveCoordLoop(rem, pend, new Map(), active, live0);
    const _drain = xrtDrainDowns(liveRem);
    return xrtRecordActorResults(st, jobs, 0n, resMap);
  }
}

/** Execute a wave of jobs with bounded concurrency (delegating pure-cmd waves to exp.sh/run-parallel). */
/** @caps (!io !fs !exec !actors !try) */
export function xrtRunWave(st: XrtState, maxJobs: unknown, jobs: readonly XrtJob[]): XrtState {
  if ((jobs === null)) {
    return st;
  } else if (al_truthy(xrtAllCmdJobsP(jobs))) {
    const mj = xrtCap16((numberp(maxJobs) ? maxJobs : 1n));
    const specs = xrtJobsToShSpecs(jobs, null);
    const results = sh.runParallel(mj, specs);
    return xrtRecordShResults(st, jobs, results);
  } else {
    return xrtRunWaveActors(st, maxJobs, jobs);
  }
}

/** Collect xa_*.aln files from tool shard subdirectories under tools/ (excluding cli, scripts, bootstrap, ci). */
// local
/** @caps !fs-ro */
function xrtToolShardFilesLoop(repoRoot: unknown, toolsAbs: unknown, entries: unknown, acc: unknown): unknown {
  if ((entries === null)) {
    return acc;
  } else {
    const e = head(entries);
    if ((al_equal(e, ".") ||
      al_equal(e, "..") ||
      al_truthy(s.startsWith(e, ".")) ||
      al_equal(e, "cli") ||
      al_equal(e, "scripts") ||
      al_equal(e, "bootstrap") ||
      al_equal(e, "ci"))) {
      return xrtToolShardFilesLoop(repoRoot, toolsAbs, tail(entries), acc);
    } else {
      const subAbs = sh.pathJoin(toolsAbs, e);
      if (al_truthy(sh.dirP(subAbs))) {
        const relDir = ("tools/" + e);
        return xrtToolShardFilesLoop(repoRoot, toolsAbs, tail(entries), append(acc, xrtListMatchingFiles(repoRoot, relDir, "xa_", ".aln", null)));
      } else {
        return xrtToolShardFilesLoop(repoRoot, toolsAbs, tail(entries), acc);
      }
    }
  }
}

/** Discover all xa_*.aln tool shard files across tools/<subdir>/ (excluding tools/cli/). */
// local
/** @caps !fs-ro */
function xrtToolShardFiles(repoRoot: unknown): unknown {
  const toolsAbs = sh.pathJoin(repoRoot, "tools");
  if ((!al_truthy(sh.dirP(toolsAbs)))) {
    return null;
  } else {
    return xrtToolShardFilesLoop(repoRoot, toolsAbs, s.sortStrings(sysReaddir(toolsAbs)), null);
  }
}

/** Static benchmark source paths checked by alien-fmt --check. */
// local
function xrtFmtCheckBenchFiles(): unknown {
  return [
    "bench/vib_rotor/alien_arm.aln",
    "bench/vib_rotor/run.aln",
    "bench/plasma_mhd/alien_arm.aln",
    "bench/plasma_mhd/run.aln",
    "bench/echem_battery/alien_arm.aln",
    "bench/echem_battery/run.aln",
    "bench/power_grid/alien_arm.aln",
    "bench/power_grid/run.aln",
    "bench/astro_ephem/alien_arm.aln",
    "bench/astro_ephem/run.aln",
    "bench/rf_network/alien_arm.aln",
    "bench/rf_network/run.aln",
    "bench/sph_xpbd/alien_arm.aln",
    "bench/sph_xpbd/run.aln",
    "bench/color_cie/alien_arm.aln",
    "bench/color_cie/run.aln",
    "bench/mvg/alien_arm.aln",
    "bench/mvg/run.aln",
    "bench/sharm_optics/alien_arm.aln",
    "bench/sharm_optics/run.aln",
    "bench/mplan/alien_arm.aln",
    "bench/mplan/run.aln",
    "bench/poly2d/alien_arm.aln",
    "bench/poly2d/run.aln",
    "bench/gopt/alien_arm.aln",
    "bench/gopt/run.aln",
    "bench/heat_transfer/alien_arm.aln",
    "bench/heat_transfer/run.aln",
    "bench/manifold/alien_arm.aln",
    "bench/manifold/run.aln",
    "bench/bvp_colloc/alien_arm.aln",
    "bench/bvp_colloc/run.aln",
    "bench/tomo_radon/alien_arm.aln",
    "bench/tomo_radon/run.aln",
    "bench/struct_frame/alien_arm.aln",
    "bench/struct_frame/run.aln",
    "bench/sat/run.aln",
    "bench/sat/sat_alien.aln",
    "bench/sat/dlx_alien.aln",
    "bench/sat/maxsat_alien.aln",
    "bench/specfn/alien_arm.aln",
    "bench/specfn/run.aln",
    "bench/seis_ray/alien_arm.aln",
    "bench/seis_ray/run.aln",
    "bench/quad_nd/alien_arm.aln",
    "bench/quad_nd/run.aln",
    "bench/pcloud/alien_arm.aln",
    "bench/pcloud/run.aln",
    "bench/robo/alien_arm.aln",
    "bench/robo/run.aln",
    "bench/pgm/alien_arm.aln",
    "bench/pgm/run.aln",
    "bench/interp_rbf/alien_arm.aln",
    "bench/interp_rbf/run.aln",
    "bench/tsa/alien_arm.aln",
    "bench/tsa/run.aln",
    "bench/nfilt/alien_arm.aln",
    "bench/nfilt/run.aln",
    "bench/ntheory/alien_arm.aln",
    "bench/ntheory/run.aln",
    "bench/ssm/alien_arm.aln",
    "bench/ssm/run.aln",
    "bench/sysid/alien_arm.aln",
    "bench/sysid/run.aln",
    "bench/ecc/alien_arm.aln",
    "bench/ecc/run.aln",
    "bench/orbital/alien_arm.aln",
    "bench/orbital/run.aln",
    "bench/cas_poly/alien_arm.aln",
    "bench/cas_poly/run.aln",
    "bench/geodesy/alien_arm.aln",
    "bench/geodesy/run.aln",
    "bench/dist_copula/run.aln",
    "bench/dist_copula/alien_arm.aln",
    "bench/prox_opt/alien_arm.aln",
    "bench/prox_opt/run.aln",
    "bench/mini_alien.aln",
    "bench/workload_eval.aln",
    "bench/survival/run.aln",
    "bench/survival/alien_arm.aln",
    "bench/f64_bench_run.aln",
    "bench/hmac_bench_run.aln",
    "bench/milp/run.aln",
    "bench/milp/alien_arm.aln",
    "bench/run_bench.aln",
    "bench/verify/verif_targets.aln",
    "bench/verify/opt_law_obligations.aln",
    "bench/verify/audit_verif.aln",
    "bench/verify/run_verify.aln",
    "bench/pdf/pdf_report.aln",
    "bench/pdf/run_pdf_bench.aln",
    "bench/linalg_fft/alien_arm.aln",
    "bench/linalg_fft/run_bench.aln",
    "bench/graph_analytics/alien_arm.aln",
    "bench/graph_analytics/run.aln",
    "bench/econ/alien_arm.aln",
    "bench/econ/run.aln",
    "bench/tensor_decomp/alien_arm.aln",
    "bench/tensor_decomp/run.aln",
    "bench/sig_stats/alien_arm.aln",
    "bench/sig_stats/run.aln",
    "bench/bzip2_xz/run.aln",
    "bench/bzip2_xz/worker.aln",
    "bench/audio/run.aln",
    "bench/audio/bench_audio.aln",
    "bench/ot/run.aln",
    "bench/ot/alien_arm.aln",
    "bench/tsdb/run.aln",
    "bench/tsdb/driver.aln",
    "bench/tsdb/fixtures.aln",
    "bench/search/run.aln",
    "bench/search/bm25_alien.aln",
    "bench/search/hnsw_alien.aln",
    "bench/raster/scene.aln",
    "bench/raster/run.aln",
    "bench/physics2d/scene.aln",
    "bench/physics2d/run.aln",
    "bench/physics3d/scene.aln",
    "bench/physics3d/run.aln",
    "bench/gif_webp/run.aln",
    "bench/gif_webp/alien_arm.aln",
    "bench/raft/run.aln",
    "bench/raft/driver.aln",
    "bench/ecc_qr/alien_arm.aln",
    "bench/ecc_qr/run.aln",
    "bench/crypto_proto/alien_arm.aln",
    "bench/crypto_proto/run.aln",
    "bench/rope_crdt/workload.aln",
    "bench/rope_crdt/run.aln",
    "bench/h2_ws/run.aln",
    "bench/h2_ws/driver.aln",
    "bench/h2_ws/fixtures.aln",
    "bench/peg/fixtures.aln",
    "bench/peg/peg_alien.aln",
    "bench/peg/run.aln",
    "bench/scicomp/run.aln",
    "bench/scicomp/bench_scicomp.aln",
    "bench/sparse_direct/run.aln",
    "bench/sparse_direct/alien_arm.aln",
    "bench/multigrid/run.aln",
    "bench/multigrid/alien_arm.aln",
    "bench/stiff_ode/run.aln",
    "bench/stiff_ode/alien_arm.aln",
    "bench/nlp_opt/run.aln",
    "bench/nlp_opt/alien_arm.aln",
    "bench/fem/run.aln",
    "bench/fem/alien.aln",
    "bench/fem2d/run.aln",
    "bench/fem2d/alien.aln",
    "bench/bem_hmatrix/run.aln",
    "bench/bem_hmatrix/alien.aln",
    "bench/cfd/run.aln",
    "bench/cfd/alien.aln",
    "bench/fvm_euler/run.aln",
    "bench/fvm_euler/alien.aln",
    "bench/aero_vlm/run.aln",
    "bench/aero_vlm/alien.aln",
    "bench/acoust_room/run.aln",
    "bench/acoust_room/alien.aln",
    "bench/em_fdtd/run.aln",
    "bench/em_fdtd/alien_arm.aln",
    "bench/gp_bo/run.aln",
    "bench/gp_bo/alien.aln",
    "bench/spectral_pde/run.aln",
    "bench/spectral_pde/alien.aln",
    "bench/fmm_levelset/run.aln",
    "bench/fmm_levelset/alien.aln",
    "bench/raytrace/run.aln",
    "bench/raytrace/raytrace_alien.aln",
    "bench/vision/vision_alien.aln",
    "bench/vision/run.aln",
    "bench/bio/alien_arm.aln",
    "bench/bio/run.aln",
    "bench/pathfind/driver.aln",
    "bench/pathfind/run.aln",
    "bench/cas/run.aln",
    "bench/cas/bench_cas.aln",
    "bench/dsp/run.aln",
    "bench/dsp/alien_arm.aln",
    "bench/prob/alien_arm.aln",
    "bench/prob/run.aln",
    "bench/bayes_nuts/alien_arm.aln",
    "bench/bayes_nuts/run.aln",
    "bench/spice/alien_arm.aln",
    "bench/spice/run.aln",
    "bench/hydro_pipe/alien_arm.aln",
    "bench/hydro_pipe/run.aln",
    "bench/quant/alien_arm.aln",
    "bench/quant/run.aln",
    "bench/html5/alien_arm.aln",
    "bench/html5/run.aln",
    "bench/jsonschema/run.aln",
    "bench/jsonschema/alien_arm.aln",
    "bench/jsonschema/fixtures.aln",
    "bench/datalog/fixtures.aln",
    "bench/datalog/datalog_alien.aln",
    "bench/datalog/run.aln",
    "bench/geom3d/alien_arm.aln",
    "bench/geom3d/run.aln",
    "bench/delaunay/alien_arm.aln",
    "bench/delaunay/run.aln",
    "bench/hull3d/alien_arm.aln",
    "bench/hull3d/run.aln",
    "bench/spatial/alien_arm.aln",
    "bench/spatial/run.aln",
    "bench/nbody/alien_arm.aln",
    "bench/nbody/run.aln",
    "bench/md_thermo/alien_arm.aln",
    "bench/md_thermo/run.aln",
    "bench/chem_kinetics/alien_arm.aln",
    "bench/chem_kinetics/run.aln",
    "bench/cheb/alien_arm.aln",
    "bench/cheb/run.aln",
    "bench/ann/alien_arm.aln",
    "bench/ann/run.aln",
    "bench/cone/alien_arm.aln",
    "bench/cone/run.aln",
    "bench/sdp/alien_arm.aln",
    "bench/sdp/run.aln",
    "bench/ddg/alien_arm.aln",
    "bench/ddg/run.aln",
    "bench/slam/alien_arm.aln",
    "bench/slam/run.aln",
    "bench/control/alien_arm.aln",
    "bench/control/run.aln",
    "bench/wavelet/alien_arm.aln",
    "bench/wavelet/run.aln",
    "bench/nurbs/alien_arm.aln",
    "bench/nurbs/run.aln",
    "bench/stoch/alien_arm.aln",
    "bench/stoch/run.aln",
    "bench/quantum/alien_arm.aln",
    "bench/quantum/run.aln",
    "bench/netflow/alien_arm.aln",
    "bench/netflow/run.aln",
    "bench/textidx/alien_arm.aln",
    "bench/textidx/run.aln"
  ];
}

/** Static test source paths checked by alien-fmt --check. */
// local
function xrtFmtCheckTestFiles(): unknown {
  return [
    "tests/exp_vib_rotor_test.aln",
    "tests/exp_vib_rotor_edge_test.aln",
    "tests/exp_vib_rotor_review_test.aln",
    "tests/exp_plasma_mhd_test.aln",
    "tests/exp_plasma_mhd_edge_test.aln",
    "tests/exp_plasma_mhd_review_test.aln",
    "tests/exp_echem_battery_test.aln",
    "tests/exp_echem_battery_edge_test.aln",
    "tests/exp_echem_battery_review_test.aln",
    "tests/exp_power_grid_test.aln",
    "tests/exp_power_grid_edge_test.aln",
    "tests/exp_power_grid_review_test.aln",
    "tests/exp_astro_ephem_test.aln",
    "tests/exp_astro_ephem_edge_test.aln",
    "tests/exp_rf_network_test.aln",
    "tests/exp_rf_network_edge_test.aln",
    "tests/exp_rf_network_review_test.aln",
    "tests/exp_sph_xpbd_test.aln",
    "tests/exp_sph_xpbd_edge_test.aln",
    "tests/exp_color_cie_test.aln",
    "tests/exp_color_cie_edge_test.aln",
    "tests/exp_mvg_sfm_test.aln",
    "tests/exp_mvg_sfm_edge_test.aln",
    "tests/exp_sharm_optics_test.aln",
    "tests/exp_sharm_optics_edge_test.aln",
    "tests/exp_mplan_ompl_test.aln",
    "tests/exp_mplan_ompl_edge_test.aln",
    "tests/exp_poly2d_bool_test.aln",
    "tests/exp_poly2d_bool_edge_test.aln",
    "tests/exp_poly2d_offset_regress_test.aln",
    "tests/exp_gopt_cmaes_test.aln",
    "tests/exp_gopt_cmaes_edge_test.aln",
    "tests/exp_manifold_tsne_test.aln",
    "tests/exp_manifold_tsne_edge_test.aln",
    "tests/exp_manifold_review_test.aln",
    "tests/exp_heat_transfer_test.aln",
    "tests/exp_heat_transfer_edge_test.aln",
    "tests/exp_heat_transfer_review_test.aln",
    "tests/exp_quad_cubature_test.aln",
    "tests/exp_quad_cubature_edge_test.aln",
    "tests/exp_bvp_colloc_test.aln",
    "tests/exp_bvp_colloc_edge_test.aln",
    "tests/exp_tomo_radon_test.aln",
    "tests/exp_struct_frame_test.aln",
    "tests/exp_struct_frame_edge_test.aln",
    "tests/exp_tomo_radon_edge_test.aln",
    "tests/exp_tomo_radon_review_test.aln",
    "tests/exp_specfn_test.aln",
    "tests/exp_specfn_edge_test.aln",
    "tests/exp_seis_ray_test.aln",
    "tests/exp_seis_ray_edge_test.aln",
    "tests/exp_pcloud_icp_test.aln",
    "tests/exp_pcloud_icp_edge_test.aln",
    "tests/exp_pcloud_scaling_test.aln",
    "tests/exp_pgm_hmm_crf_test.aln",
    "tests/exp_pgm_hmm_crf_edge_test.aln",
    "tests/exp_interp_rbf_test.aln",
    "tests/exp_interp_rbf_edge_test.aln",
    "tests/exp_interp_rbf_scale_test.aln",
    "tests/exp_tsa_arima_garch_test.aln",
    "tests/exp_tsa_arima_garch_edge_test.aln",
    "tests/exp_tsa_scaling_test.aln",
    "tests/exp_nfilt_ukf_pf_test.aln",
    "tests/exp_nfilt_ukf_pf_edge_test.aln",
    "tests/exp_ssm_kalman_test.aln",
    "tests/exp_ssm_kalman_edge_test.aln",
    "tests/exp_ssm_kalman_review_test.aln",
    "tests/exp_sysid_dmd_test.aln",
    "tests/exp_sysid_dmd_edge_test.aln",
    "tests/exp_orbital_test.aln",
    "tests/exp_orbital_edge_test.aln",
    "tests/exp_orbital_review_test.aln",
    "tests/exp_geodesy_test.aln",
    "tests/exp_geodesy_edge_test.aln",
    "tests/exp_geodesy_regress_test.aln",
    "tests/exp_dist_copula_test.aln",
    "tests/exp_dist_copula_edge_test.aln",
    "tests/exp_prox_opt_test.aln",
    "tests/exp_prox_opt_edge_test.aln",
    "tests/compiler/p10_phi_clo_sroa_test.aln",
    "tests/compiler/p11_ipa_ret_sroa_test.aln",
    "tests/compiler/p11_autovec_v4_wasm_simd_test.aln",
    "tests/compiler/p11_ra_loop_opt_test.aln",
    ["p12-typefacts", "tests/compiler/p12_typefacts_debug_compat_test.aln", "run", null],
    ["p12-scalar-fp-los", "tests/compiler/p12_scalar_fp_los_test.aln", "run", null],
    ["p12-compile-speed-inliner", "tests/compiler/p12_compile_speed_inliner_test.aln", "run", null],
    "tests/multi_target/p10_a64_codegen_w2_test.aln",
    "tests/multi_target/p10_mt_apple_android_ml_test.aln",
    "tests/multi_target/p11_mt_gpu_fp16_wasm_test.aln",
    "tests/multi_target/p12_wasm32_opt_w2_test.aln",
    "tests/tooling_harness_check.aln",
    "tests/t2_cli_flags.aln",
    "tests/act2_oom_check.aln",
    "tests/rt3_tls_check.aln",
    "tests/dwarf_debuginfo_test.aln",
    "tests/run_alien_s_selftest.aln",
    "tests/run_alien_s_num_selftest.aln",
    "tests/run_alien_s_s2_mmio_test.aln",
    "tests/alien_s_s2_mmio_test.aln",
    "tests/run_air_selftest.aln",
    "tests/run_air_m1_selftest.aln",
    "tests/run_air_m2_selftest.aln",
    "tests/run_air_m3_selftest.aln",
    "tests/run_air_m4b_selftest.aln",
    "tests/run_air_m4b_jit_selftest.aln",
    "tests/air_m4b_jit_driver.aln",
    "tests/run_air_m4b_gen_templates.aln",
    "tests/air_m4b_gen_templates.aln",
    "tests/run_air_m5a_selftest.aln",
    "tests/run_air_m5b_selftest.aln",
    "tests/air_m6_features_test.aln",
    "tests/air_m6_selfhost.aln",
    "tests/run_exp_pkg_test.aln",
    "tests/run_exp_fs_safe_test.aln",
    "tests/exp_bio_test.aln",
    "tests/exp_bio_edge_test.aln",
    "tests/exp_cone_test.aln",
    "tests/exp_cone_edge_test.aln",
    "tests/exp_cone_review_test.aln",
    "tests/exp_sdp_solver_test.aln",
    "tests/exp_sdp_solver_edge_test.aln",
    "tests/exp_smt_test.aln",
    "tests/exp_smt_edge_test.aln",
    "tests/exp_cfd_test.aln",
    "tests/exp_cfd_edge_test.aln",
    "tests/exp_gp_bo_test.aln",
    "tests/exp_gp_bo_edge_test.aln",
    "tests/exp_gp_bo_review_test.aln",
    "tests/exp_spectral_pde_test.aln",
    "tests/exp_spectral_pde_edge_test.aln",
    "tests/exp_fmm_levelset_test.aln",
    "tests/exp_fmm_levelset_edge_test.aln",
    "tests/exp_cfd_ns_regress_test.aln",
    "tests/exp_fvm_euler_test.aln",
    "tests/exp_fvm_euler_edge_test.aln",
    "tests/exp_aero_vlm_test.aln",
    "tests/exp_aero_vlm_edge_test.aln",
    "tests/exp_acoust_room_test.aln",
    "tests/exp_acoust_room_edge_test.aln",
    "tests/exp_fdtd_test.aln",
    "tests/exp_fdtd_edge_test.aln",
    "tests/exp_sparse_direct_test.aln",
    "tests/exp_sparse_direct_edge_test.aln",
    "tests/exp_multigrid_test.aln",
    "tests/exp_multigrid_edge_test.aln",
    "tests/exp_multigrid_review_test.aln",
    "tests/exp_stiff_dae_test.aln",
    "tests/exp_stiff_dae_edge_test.aln",
    "tests/exp_stiff_dae_review_test.aln",
    "tests/exp_nlp_opt_test.aln",
    "tests/exp_nlp_opt_edge_test.aln",
    "tests/exp_nlp_opt_review_test.aln",
    "tests/exp_bzip2_xz_test.aln",
    "tests/exp_bzip2_xz_edge_test.aln",
    "tests/run_exp_bzip2_xz_oracle.aln",
    "tests/exp_script_pure_test.aln",
    "tests/exp_script_os_test.aln",
    "tests/exp_script_raises_test.aln",
    "tests/exp_pkg_test.aln",
    "tests/exp_fs_safe_test.aln",
    "tests/exp_sse_jsonrpc_test.aln",
    "tests/exp_sse_regress_test.aln",
    "tests/exp_jsonrpc_regress_test.aln",
    "tests/exp_lib_fastpaths_test.aln",
    "tests/exp_lsp_test.aln",
    "tests/exp_lsp_e2e_test.aln",
    "tests/exp_prop_test.aln",
    "tests/exp_prop_cli_test.aln",
    "tests/exp_regex_test.aln",
    "tests/exp_regex_redos_test.aln",
    "tests/exp_regex_diff_test.aln",
    "tests/exp_regex_perf_time.aln",
    "tests/exp_deflate_test.aln",
    "tests/exp_deflate_bomb_time.aln",
    "tests/exp_zstd_test.aln",
    "tests/exp_lz4_test.aln",
    "tests/exp_compression_scale_test.aln",
    "tests/exp_compression_mutations_test.aln",
    "tests/exp_crypto_test.aln",
    "tests/exp_crypto_mem_test.aln",
    "tests/exp_crypto_proto_test.aln",
    "tests/exp_crypto_proto_hostile_test.aln",
    "tests/exp_webauth_test.aln",
    "tests/exp_wasm_test.aln",
    "tests/exp_wasm_e2e_test.aln",
    "tests/exp_wasm_scale_test.aln",
    "tests/exp_archive_test.aln",
    "tests/exp_archive_bomb_time.aln",
    "tests/exp_sat_test.aln",
    "tests/exp_sql_test.aln",
    "tests/exp_sql_dos_time.aln",
    "tests/exp_toml_test.aln",
    "tests/exp_toml_dos_time.aln",
    "tests/exp_toml_mem_test.aln",
    "tests/exp_cbor_scale_test.aln",
    "tests/exp_graph_comm_test.aln",
    "tests/exp_graph_comm_edge_test.aln",
    "tests/exp_graph_comm_review_test.aln",
    "tests/exp_graph_test.aln",
    "tests/exp_diff_test.aln",
    "tests/exp_diff_scale_test.aln",
    "tests/exp_datetime_test.aln",
    "tests/exp_datetime_cron_time.aln",
    "tests/exp_markdown_test.aln",
    "tests/exp_markdown_redos_test.aln",
    "tests/exp_semver_test.aln",
    "tests/exp_http1_test.aln",
    "tests/exp_csv_test.aln",
    "tests/exp_csv_scale_test.aln",
    "tests/exp_template_test.aln",
    "tests/exp_template_bomb_time.aln",
    "tests/exp_glob_test.aln",
    "tests/exp_glob_redos_test.aln",
    "tests/exp_cbor_test.aln",
    "tests/exp_cbor_bomb_time.aln",
    "tests/exp_xml_test.aln",
    "tests/exp_xml_scale_test.aln",
    "tests/exp_cidr_test.aln",
    "tests/exp_cidr_scale_test.aln",
    "tests/exp_jsonpath_test.aln",
    "tests/exp_jsonpath_dos_time.aln",
    "tests/exp_yaml_test.aln",
    "tests/exp_yaml_bomb_time.aln",
    "tests/exp_uri_test.aln",
    "tests/exp_uri_scale_test.aln",
    "tests/exp_protobuf_test.aln",
    "tests/exp_protobuf_bomb_time.aln",
    "tests/exp_dns_test.aln",
    "tests/exp_dns_scale_test.aln",
    "tests/exp_graphql_test.aln",
    "tests/exp_graphql_dos_time.aln",
    "tests/exp_asn1_test.aln",
    "tests/exp_asn1_scale_test.aln",
    "tests/exp_sketch_test.aln",
    "tests/exp_sketch_scale_test.aln",
    "tests/exp_mime_test.aln",
    "tests/exp_mime_scale_test.aln",
    "tests/exp_cron_test.aln",
    "tests/exp_cron_scale_test.aln",
    "tests/exp_unicode_test.aln",
    "tests/exp_unicode_scale_test.aln",
    "tests/exp_unicode_python_test.aln",
    "tests/exp_thrift_compact_test.aln",
    "tests/exp_snappy_test.aln",
    "tests/exp_parquet_test.aln",
    "tests/exp_parquet_scale_test.aln",
    "tests/exp_parquet_fuzz_test.aln",
    "tests/exp_parquet_oracle_test.aln",
    "tests/exp_parquet_hostile_test.aln",
    "tests/exp_image_test.aln",
    "tests/exp_png_test.aln",
    "tests/exp_jpeg_test.aln",
    "tests/exp_image_scale_test.aln",
    "tests/exp_sqlite_test.aln",
    "tests/exp_sqlite_scale_test.aln",
    "tests/exp_sqlite_oracle_test.aln",
    "tests/exp_git_test.aln",
    "tests/exp_git_scale_test.aln",
    "tests/exp_git_oracle_test.aln",
    "tests/exp_survival_test.aln",
    "tests/exp_survival_edge_test.aln",
    "tests/exp_survival_review_test.aln",
    "tests/exp_econ_causal_test.aln",
    "tests/exp_econ_causal_edge_test.aln",
    "tests/exp_econ_causal_review_test.aln",
    "tests/exp_stats_test.aln",
    "tests/exp_stats_numeric_review_test.aln",
    "tests/exp_ntheory_test.aln",
    "tests/exp_ntheory_edge_test.aln",
    "tests/exp_sig_stats_test.aln",
    "tests/exp_sig_stats_edge_test.aln",
    "tests/exp_sig_stats_review_test.aln",
    "tests/exp_trees_test.aln",
    "tests/exp_cheb_test.aln",
    "tests/exp_cheb_edge_test.aln",
    "tests/exp_cheb_review_test.aln",
    "tests/exp_combopt_test.aln",
    "tests/exp_combopt_edge_test.aln",
    "tests/exp_combopt_milp_review_test.aln",
    "tests/exp_milp_test.aln",
    "tests/exp_milp_edge_test.aln",
    "tests/exp_milp_review_test.aln",
    "tests/exp_flatbuffers_test.aln",
    "tests/exp_arrow_ipc_test.aln",
    "tests/exp_arrow_ipc_hostile_test.aln",
    "tests/exp_arrow_ipc_oracle_test.aln",
    "tests/exp_arrow_ipc_scale_test.aln",
    "tests/exp_arrow_ipc_regress_test.aln",
    "tests/exp_pdf_test.aln",
    "tests/exp_pdf_hostile_test.aln",
    "tests/exp_pdf_oracle_test.aln",
    "tests/exp_pdf_scale_test.aln",
    "tests/exp_fft_test.aln",
    "tests/exp_linalg_test.aln",
    "tests/exp_linalg_fft_oracle_test.aln",
    "tests/exp_tensor_decomp_test.aln",
    "tests/exp_tensor_decomp_edge_test.aln",
    "tests/exp_tensor_decomp_scale_test.aln",
    "tests/exp_autodiff_test.aln",
    "tests/exp_autodiff_edge_test.aln",
    "tests/exp_autodiff_review_test.aln",
    "tests/exp_geom3d_test.aln",
    "tests/exp_geom3d_edge_test.aln",
    "tests/exp_geom3d_review_test.aln",
    "tests/exp_ddg_test.aln",
    "tests/exp_ddg_edge_test.aln",
    "tests/exp_ddg_review_test.aln",
    "tests/exp_slam_test.aln",
    "tests/exp_slam_edge_test.aln",
    "tests/exp_slam_review_test.aln",
    "tests/exp_stoch_test.aln",
    "tests/exp_stoch_edge_test.aln",
    "tests/exp_stoch_review_test.aln",
    "tests/exp_robo_dyn_ik_test.aln",
    "tests/exp_robo_dyn_ik_edge_test.aln",
    "tests/exp_delaunay_test.aln",
    "tests/exp_delaunay_review_test.aln",
    "tests/exp_delaunay_voronoi_test.aln",
    "tests/exp_delaunay_voronoi_edge_test.aln",
    "tests/exp_hull3d_tet_test.aln",
    "tests/exp_hull3d_tet_edge_test.aln",
    "tests/exp_spatial_test.aln",
    "tests/exp_spatial_edge_test.aln",
    "tests/exp_spatial_review_test.aln",
    "tests/exp_nbody_test.aln",
    "tests/exp_nbody_edge_test.aln",
    "tests/exp_md_thermo_test.aln",
    "tests/exp_md_thermo_edge_test.aln",
    "tests/exp_md_thermo_review_test.aln",
    "tests/exp_chem_kinetics_test.aln",
    "tests/exp_chem_kinetics_edge_test.aln",
    "tests/exp_chem_kinetics_review_test.aln",
    "tests/exp_ann_test.aln",
    "tests/exp_ann_edge_test.aln",
    "tests/exp_binfmt_test.aln",
    "tests/exp_binfmt_hostile_test.aln",
    "tests/exp_binfmt_oracle_test.aln",
    "tests/exp_audio_test.aln",
    "tests/exp_audio_hostile_test.aln",
    "tests/exp_audio_oracle_test.aln",
    "tests/exp_audio_regress_test.aln",
    "tests/exp_audio_mem_test.aln",
    "tests/exp_ot_test.aln",
    "tests/exp_ot_edge_test.aln",
    "tests/exp_ot_regress_test.aln",
    "tests/exp_tsdb_test.aln",
    "tests/exp_tsdb_hostile_test.aln",
    "tests/exp_tsdb_regress_test.aln",
    "tests/exp_search_test.aln",
    "tests/exp_search_hostile_test.aln",
    "tests/exp_geo_test.aln",
    "tests/exp_geo_hostile_test.aln",
    "tests/exp_geo_regress_test.aln",
    "tests/exp_xlsx_test.aln",
    "tests/exp_xlsx_regress_test.aln",
    "tests/exp_xlsx_hostile_test.aln",
    "tests/exp_xlsx_oracle_test.aln",
    "tests/exp_raster_test.aln",
    "tests/exp_raster_hostile_test.aln",
    "tests/exp_physics2d_test.aln",
    "tests/exp_physics2d_edge_test.aln",
    "tests/exp_physics2d_review_test.aln",
    "tests/exp_physics3d_test.aln",
    "tests/exp_physics3d_edge_test.aln",
    "tests/exp_physics3d_review_test.aln",
    "tests/exp_x509_test.aln",
    "tests/exp_x509_hostile_test.aln",
    "tests/exp_x509_oracle_test.aln",
    "tests/exp_x509_regress_test.aln",
    "tests/exp_gif_webp_test.aln",
    "tests/exp_gif_webp_hostile_test.aln",
    "tests/exp_gif_oracle_test.aln",
    "tests/exp_raft_test.aln",
    "tests/exp_raft_hostile_test.aln",
    "tests/exp_rope_crdt_test.aln",
    "tests/exp_rope_crdt_hostile_test.aln",
    "tests/exp_rope_crdt_oracle_test.aln",
    "tests/exp_ecc_qr_test.aln",
    "tests/exp_ecc_qr_edge_test.aln",
    "tests/exp_rope_crdt_regress_test.aln",
    "tests/exp_h2_ws_test.aln",
    "tests/exp_h2_ws_hostile_test.aln",
    "tests/exp_h2_ws_regress_test.aln",
    "tests/exp_peg_test.aln",
    "tests/exp_peg_hostile_test.aln",
    "tests/exp_scicomp_test.aln",
    "tests/exp_scicomp_oracle_test.aln",
    "tests/exp_scicomp_fuzz_test.aln",
    "tests/exp_scicomp_regress_test.aln",
    "tests/exp_fem_test.aln",
    "tests/exp_fem_edge_test.aln",
    "tests/exp_fem2d_test.aln",
    "tests/exp_fem2d_edge_test.aln",
    "tests/exp_bem_hmatrix_test.aln",
    "tests/exp_bem_hmatrix_edge_test.aln",
    "tests/exp_bem_hmatrix_review_test.aln",
    "tests/exp_raytrace_test.aln",
    "tests/exp_raytrace_hostile_test.aln",
    "tests/exp_raytrace_regress_test.aln",
    "tests/exp_vision_test.aln",
    "tests/exp_vision_regress_test.aln",
    "tests/exp_vision_hostile_test.aln",
    "tests/exp_vision_oracle_test.aln",
    "tests/exp_pathfind_test.aln",
    "tests/exp_pathfind_hostile_test.aln",
    "tests/exp_cas_test.aln",
    "tests/exp_cas_hostile_test.aln",
    "tests/exp_cas_oracle_test.aln",
    "tests/exp_cas_regress_test.aln",
    "tests/exp_cas_groebner_test.aln",
    "tests/exp_cas_groebner_edge_test.aln",
    "tests/exp_dsp_test.aln",
    "tests/exp_dsp_hostile_test.aln",
    "tests/exp_dsp_oracle_test.aln",
    "tests/exp_prob_test.aln",
    "tests/exp_prob_edge_test.aln",
    "tests/exp_bayes_nuts_test.aln",
    "tests/exp_bayes_nuts_edge_test.aln",
    "tests/exp_spice_test.aln",
    "tests/exp_spice_edge_test.aln",
    "tests/exp_spice_review_test.aln",
    "tests/exp_hydro_pipe_test.aln",
    "tests/exp_hydro_pipe_edge_test.aln",
    "tests/exp_hydro_pipe_review_test.aln",
    "tests/exp_quant_test.aln",
    "tests/exp_quant_hostile_test.aln",
    "tests/exp_quant_regress_test.aln",
    "tests/exp_html5_test.aln",
    "tests/exp_html5_hostile_test.aln",
    "tests/exp_html5_regress_test.aln",
    "tests/exp_jsonschema_test.aln",
    "tests/exp_jsonschema_hostile_test.aln",
    "tests/exp_jsonschema_regress_test.aln",
    "tests/exp_datalog_test.aln",
    "tests/exp_datalog_hostile_test.aln",
    "tests/exp_control_test.aln",
    "tests/exp_control_edge_test.aln",
    "tests/exp_wavelet_test.aln",
    "tests/exp_wavelet_edge_test.aln",
    "tests/exp_quantum_test.aln",
    "tests/exp_quantum_edge_test.aln",
    "tests/exp_ecc_coding_test.aln",
    "tests/exp_ecc_coding_edge_test.aln",
    "tests/exp_nurbs_test.aln",
    "tests/exp_nurbs_edge_test.aln",
    "tests/exp_nurbs_review_test.aln",
    "tests/exp_netflow_test.aln",
    "tests/exp_netflow_edge_test.aln",
    "tests/exp_textidx_test.aln",
    "tests/exp_textidx_edge_test.aln"
  ];
}

/** Collect all source files checked by alien-fmt --check (excluding the generated src/xa_compiler_all.aln). */
/** @caps !fs-ro */
export function xrtFmtCheckFiles(repoRoot: unknown): unknown {
  const srcFs = xrtListMatchingFiles(repoRoot, "src", "xa_", ".aln", "xa_compiler_all.aln");
  const toolFs = xrtListMatchingFiles(repoRoot, "tools", "xa_", ".aln", null);
  const toolShardFs = xrtToolShardFiles(repoRoot);
  const libFs = xrtListMatchingFiles(repoRoot, "lib", "", ".aln", null);
  const expFs = xrtListMatchingFiles(repoRoot, "lib/exp", "", ".aln", null);
  const mlFs = xrtListMatchingFiles(repoRoot, "lib/exp/ml", "", ".aln", null);
  const exFs = xrtListMatchingFiles(repoRoot, "examples", "", ".aln", null);
  const benchFs = xrtFmtCheckBenchFiles();
  const scriptFs = xrtListMatchingFiles(repoRoot, "tools/scripts", "", ".aln", null);
  const testFs = xrtFmtCheckTestFiles();
  return append(
    srcFs,
    append(
      toolFs,
      append(
        toolShardFs,
        append(libFs, append(expFs, append(mlFs, append(exFs, append(benchFs, append(scriptFs, testFs))))))
      )
    )
  );
}

/** Adds the experimental compression gates to the regular test wave. */
export function xrtCompressionJobs(cfg: unknown): unknown {
  const repo = (cfg.get("repo") ?? null);
  const wd = (al_truthy((cfg.get("need-cd") ?? null)) ? repo : null);
  const env = [cons("PATH", (cfg.get("script-path") ?? null))];
  return [
    xrtCmdJob("exp-zstd-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["zstd"]), env, wd, null),
    xrtCmdJob("exp-lz4-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["lz4"]), env, wd, null)
  ];
}

/** Adds P10-MT1/P11-MT1 multi-target ML and P12-C3 wasm32 optimization checks. */
export function xrtMtMlJobs(cfg: unknown): unknown {
  const repo = (cfg.get("repo") ?? null);
  const wd = (al_truthy((cfg.get("need-cd") ?? null)) ? repo : null);
  const env = [cons("PATH", (cfg.get("script-path") ?? null))];
  return [
    xrtCmdJob("p10-mt-apple-android-ml", "", xrtAlnScript(repo, "tests/multi_target/p10_mt_apple_android_ml_test.aln", null), env, wd, 300n),
    xrtCmdJob("p11-mt-gpu-fp16-wasm", "", xrtAlnScript(repo, "tests/multi_target/p11_mt_gpu_fp16_wasm_test.aln", null), env, wd, 300n),
    xrtCmdJob("p12-wasm32-opt-w2", "", xrtAlnScript(repo, "tests/multi_target/p12_wasm32_opt_w2_test.aln", null), env, wd, 120n)
  ];
}

/** Build Wave 1 core, actor, TLS, Alien-S, and AIR selftest jobs in deterministic order. */
// local
function xrtWave1CoreJobs(repo: unknown, needCd: unknown, wd: unknown, selfExe: unknown, scriptPath: unknown, envS: unknown, envM5b: unknown): unknown {
  return [
    xrtCmdJob("alien-runner summary-selftest", "", [selfExe, "summary-selftest"], [cons("PATH", scriptPath), cons("ALIEN_TEST_JOBS", null)], wd, null),
    xrtMkJob(sym("verify-selftest"), "run_verify --summary-selftest", "", [repo, needCd, scriptPath]),
    xrtMkJob(sym("dup-defs"), "no-duplicate-toplevel-defs", "", repo),
    xrtCmdJob("cli-flag-handling", "", xrtAlnScript(repo, "tests/t2_cli_flags.aln", null), envS, wd, null),
    xrtMkJob(sym("tcp-check"), "tcp-wire-and-mailbox-cap", "", [repo, needCd, scriptPath, "wire", "x86-64"]),
    xrtMkJob(sym("tcp-check"), "tcp-wire-and-mailbox-cap (aarch64)", "", [repo, needCd, scriptPath, "wire", "aarch64"]),
    xrtMkJob(sym("tcp-check"), "tcp-handshake-negative-auth", "", [repo, needCd, scriptPath, "auth", "x86-64"]),
    xrtMkJob(sym("tcp-check"), "tcp-handshake-negative-auth (aarch64)", "", [repo, needCd, scriptPath, "auth", "aarch64"]),
    xrtMkJob(sym("temp-cmd"), "actor-oom-isolation", "", [
      repo,
      needCd,
      "actoom",
      xrtAlnScript(repo, "tests/act2_oom_check.aln", null),
      [cons("PATH", scriptPath), cons("TARGET", "x86-64")]
    ]),
    xrtMkJob(sym("temp-cmd"), "actor-oom-isolation (aarch64)", "", [
      repo,
      needCd,
      "actoom",
      xrtAlnScript(repo, "tests/act2_oom_check.aln", null),
      [cons("PATH", scriptPath), cons("TARGET", "aarch64")]
    ]),
    xrtMkJob(sym("temp-cmd"), "tls-layout-sandbox", "", [repo, needCd, "tlschk", xrtAlnScript(repo, "tests/rt3_tls_check.aln", null), envS]),
    xrtMkJob(sym("temp-cmd"), "dwarf-debuginfo (-g)", "", [repo, needCd, "dwarf", xrtAlnScript(repo, "tests/dwarf_debuginfo_test.aln", null), envS]),
    xrtMkJob(sym("temp-cmd"), "alien-s-selftest", "", [repo, needCd, "alien-s", xrtAlnScript(repo, "tests/run_alien_s_selftest.aln", null), envS]),
    xrtMkJob(sym("temp-cmd"), "alien-s-s2-mmio-test", "", [repo, needCd, "alien-s-mmio", xrtAlnScript(repo, "tests/run_alien_s_s2_mmio_test.aln", null), envS]),
    xrtCmdJob("alien-s-num-selftest", "", xrtAlnScript(repo, "tests/run_alien_s_num_selftest.aln", ["--use-compiler", "build/alien-compiler"]), envS, wd, null),
    xrtMkJob(sym("temp-cmd"), "air-selftest", "", [repo, needCd, "air-st", xrtAlnScript(repo, "tests/run_air_selftest.aln", null), envS]),
    xrtMkJob(sym("temp-cmd"), "air-m1-selftest", "", [repo, needCd, "air-m1", xrtAlnScript(repo, "tests/run_air_m1_selftest.aln", null), envS]),
    xrtMkJob(sym("temp-cmd"), "air-m2-selftest", "", [repo, needCd, "air-m2", xrtAlnScript(repo, "tests/run_air_m2_selftest.aln", null), envS]),
    xrtMkJob(sym("temp-cmd"), "air-m3-selftest", "", [repo, needCd, "air-m3", xrtAlnScript(repo, "tests/run_air_m3_selftest.aln", null), envS]),
    xrtMkJob(sym("temp-cmd"), "air-m4b-selftest", "", [repo, needCd, "air-m4b", xrtAlnScript(repo, "tests/run_air_m4b_selftest.aln", null), envS]),
    xrtMkJob(sym("temp-cmd"), "air-m4b-jit-selftest", "", [repo, needCd, "air-m4b-jit", xrtAlnScript(repo, "tests/run_air_m4b_jit_selftest.aln", null), envS]),
    xrtMkJob(sym("temp-cmd"), "air-m5a-selftest", "", [repo, needCd, "air-m5a", xrtAlnScript(repo, "tests/run_air_m5a_selftest.aln", null), envS]),
    xrtMkJob(sym("temp-cmd"), "air-m5b-selftest", "", [repo, needCd, "air-m5b", xrtAlnScript(repo, "tests/run_air_m5b_selftest.aln", null), envM5b]),
    xrtMkJob(sym("temp-cmd"), "air-m6-features", "", [repo, needCd, "air-m6f", xrtAlnScript(repo, "tests/air_m6_features_test.aln", null), envS]),
    xrtMkJob(sym("temp-cmd"), "air-m6-selfhost", "", [repo, needCd, "air-m6s", xrtAlnScript(repo, "tests/air_m6_selfhost.aln", null), envS]),
    xrtMkJob(sym("temp-cmd"), "p10-autovec-v3", "", [
      repo,
      needCd,
      "p10-autovec-v3",
      xrtAlnScript(repo, "tests/compiler/p10_autovec_v3_test.aln", null),
      envS
    ]),
    xrtMkJob(sym("temp-cmd"), "p10-phi-clo-sroa", "", [repo, needCd, "p10pcs", xrtAlnScript(repo, "tests/compiler/p10_phi_clo_sroa_test.aln", null), envS]),
    xrtMkJob(sym("temp-cmd"), "p11-ipa-ret-sroa", "", [repo, needCd, "p11ipa", xrtAlnScript(repo, "tests/compiler/p11_ipa_ret_sroa_test.aln", null), envS]),
    xrtMkJob(sym("temp-cmd"), "p11-autovec-v4-wasm-simd", "", [
      repo,
      needCd,
      "p11-autovec-v4",
      xrtAlnScript(repo, "tests/compiler/p11_autovec_v4_wasm_simd_test.aln", null),
      envS
    ]),
    xrtMkJob(sym("temp-cmd"), "p11-ra-loop-opt", "", [repo, needCd, "p11rlo", xrtAlnScript(repo, "tests/compiler/p11_ra_loop_opt_test.aln", null), envS])
  ];
}

/** Build Wave 1 exp-* jobs (first half) to stay under the 150-LOC function cap. */
// local
function xrtWave1ExpJobsA(repo: unknown, envS: unknown, wd: unknown): unknown {
  return [
    xrtCmdJob("exp-pkg-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["pkg"]), envS, wd, null),
    xrtCmdJob("exp-fs-safe-test", "", xrtAlnScript(repo, "tests/run_exp_fs_safe_test.aln", null), envS, wd, null),
    xrtCmdJob("exp-script-pure-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["pure"]), envS, wd, null),
    xrtCmdJob("exp-script-os-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["os"]), envS, wd, null),
    xrtCmdJob("exp-lib-fastpaths-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["fastpaths"]), envS, wd, null),
    xrtCmdJob("exp-lsp-e2e-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["lsp"]), envS, wd, null),
    xrtCmdJob("exp-prop-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["prop"]), envS, wd, null),
    xrtCmdJob("exp-regex-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["regex"]), envS, wd, null),
    xrtCmdJob("exp-deflate-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["deflate"]), envS, wd, null),
    xrtCmdJob("exp-bzip2-xz-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["bzip2xz"]), envS, wd, null),
    xrtCmdJob("exp-crypto-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["crypto"]), envS, wd, null),
    xrtCmdJob("exp-webauth-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["webauth"]), envS, wd, null),
    xrtCmdJob("exp-wasm-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["wasm"]), envS, wd, null),
    xrtCmdJob("exp-archive-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["archive"]), envS, wd, null),
    xrtCmdJob("exp-sql-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["sql"]), envS, wd, null),
    xrtCmdJob("exp-toml-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["toml"]), envS, wd, null),
    xrtCmdJob("exp-graph-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["graph"]), envS, wd, null),
    xrtCmdJob("exp-diff-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["diff"]), envS, wd, null),
    xrtCmdJob("exp-datetime-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["datetime"]), envS, wd, null),
    xrtCmdJob("exp-markdown-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["markdown"]), envS, wd, null),
    xrtCmdJob("exp-semver-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["semver"]), envS, wd, null),
    xrtCmdJob("exp-http1-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["http1"]), envS, wd, null),
    xrtCmdJob("exp-csv-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["csv"]), envS, wd, null),
    xrtCmdJob("exp-template-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["template"]), envS, wd, null),
    xrtCmdJob("exp-glob-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["glob"]), envS, wd, null),
    xrtCmdJob("exp-cbor-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["cbor"]), envS, wd, null),
    xrtCmdJob("exp-msgpack-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["msgpack"]), envS, wd, null),
    xrtCmdJob("exp-xml-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["xml"]), envS, wd, null),
    xrtCmdJob("exp-cidr-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["cidr"]), envS, wd, null),
    xrtCmdJob("exp-jsonpath-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["jsonpath"]), envS, wd, null),
    xrtCmdJob("exp-yaml-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["yaml"]), envS, wd, null),
    xrtCmdJob("exp-uri-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["uri"]), envS, wd, null),
    xrtCmdJob("exp-protobuf-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["protobuf"]), envS, wd, null),
    xrtCmdJob("exp-dns-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["dns"]), envS, wd, null),
    xrtCmdJob("exp-graphql-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["graphql"]), envS, wd, null),
    xrtCmdJob("exp-asn1-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["asn1"]), envS, wd, null),
    xrtCmdJob("exp-sketch-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["sketch"]), envS, wd, null),
    xrtCmdJob("exp-mime-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["mime"]), envS, wd, null),
    xrtCmdJob("exp-cron-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["cron"]), envS, wd, null),
    xrtCmdJob("exp-unicode-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["unicode"]), envS, wd, null),
    xrtCmdJob("exp-thrift-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["thrift"]), envS, wd, null),
    xrtCmdJob("exp-snappy-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["snappy"]), envS, wd, null),
    xrtCmdJob("exp-parquet-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["parquet"]), envS, wd, null),
    xrtCmdJob("exp-image-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["png", "jpeg", "image"]), envS, wd, null),
    xrtCmdJob("exp-sqlite-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["sqlite"]), envS, wd, null),
    xrtCmdJob("exp-git-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["git"]), envS, wd, null),
    xrtCmdJob("exp-flatbuffers-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["flatbuffers"]), envS, wd, null),
    xrtCmdJob("exp-cheb-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["cheb"]), envS, wd, null)
  ];
}

/** Build Wave 1 exp-* jobs (second half) to stay under the 150-LOC function cap. */
// local
function xrtWave1ExpJobsB(repo: unknown, envS: unknown, wd: unknown): unknown {
  return [
    xrtCmdJob("exp-vib-rotor-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["vib_rotor"]), envS, wd, null),
    xrtCmdJob("exp-heat-transfer-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["heat_transfer"]), envS, wd, null),
    xrtCmdJob("exp-echem-battery-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["echem_battery"]), envS, wd, null),
    xrtCmdJob("exp-sph-xpbd-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["sph_xpbd"]), envS, wd, null),
    xrtCmdJob("exp-color-cie-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["color_cie"]), envS, wd, null),
    xrtCmdJob("exp-plasma-mhd-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["plasma_mhd"]), envS, wd, null),
    xrtCmdJob("exp-astro-ephem-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["astro_ephem"]), envS, wd, null),
    xrtCmdJob("exp-rf-network-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["rf_network"]), envS, wd, null),
    xrtCmdJob("exp-power-grid-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["power_grid"]), envS, wd, null),
    xrtCmdJob("exp-sharm-optics-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["sharm_optics"]), envS, wd, null),
    xrtCmdJob("exp-mvg-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["mvg"]), envS, wd, null),
    xrtCmdJob("exp-mplan-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["mplan"]), envS, wd, null),
    xrtCmdJob("exp-manifold-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["manifold"]), envS, wd, null),
    xrtCmdJob("exp-bvp-colloc-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["bvp_colloc"]), envS, wd, null),
    xrtCmdJob("exp-specfn-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["specfn"]), envS, wd, null),
    xrtCmdJob("exp-quad-nd-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["quad_nd"]), envS, wd, null),
    xrtCmdJob("exp-interp-rbf-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["interp_rbf"]), envS, wd, null),
    xrtCmdJob("exp-tsa-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["tsa"]), envS, wd, null),
    xrtCmdJob("exp-sat-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["sat"]), envS, wd, null),
    xrtCmdJob("exp-nfilt-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["nfilt"]), envS, wd, null),
    xrtCmdJob("exp-ssm-kalman-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["ssm"]), envS, wd, null),
    xrtCmdJob("exp-sysid-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["sysid"]), envS, wd, null),
    xrtCmdJob("exp-ecc-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["ecc"]), envS, wd, null),
    xrtCmdJob("exp-geodesy-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["geodesy"]), envS, wd, null),
    xrtCmdJob("exp-gopt-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["gopt"]), envS, wd, null),
    xrtCmdJob("exp-prox-opt-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["prox_opt"]), envS, wd, null),
    xrtCmdJob("exp-survival-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["survival"]), envS, wd, null),
    xrtCmdJob("exp-econ-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["econ"]), envS, wd, null),
    xrtCmdJob("exp-milp-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["milp"]), envS, wd, null),
    xrtCmdJob("exp-dist-copula-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["dist_copula"]), envS, wd, null),
    xrtCmdJob("exp-ntheory-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["ntheory"]), envS, wd, null),
    xrtCmdJob("exp-stats-trees-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["stats", "trees"]), envS, wd, null),
    xrtCmdJob("exp-sig-stats-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["sig_stats"]), envS, wd, null),
    xrtCmdJob("exp-graph-analytics-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["graph_comm"]), envS, wd, null),
    xrtCmdJob("exp-cfd-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["cfd"]), envS, wd, null),
    xrtCmdJob("exp-fvm-euler-aero-vlm-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["fvm_euler", "aero_vlm"]), envS, wd, null),
    xrtCmdJob("exp-fdtd-acoust-room-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["fdtd", "acoust_room"]), envS, wd, null),
    xrtCmdJob("exp-combopt-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["combopt"]), envS, wd, null),
    xrtCmdJob("exp-arrow-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["arrow"]), envS, wd, null),
    xrtCmdJob("exp-pdf-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["pdf"]), envS, wd, null),
    xrtCmdJob("exp-fft-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["fft", "tomo_radon"]), envS, wd, null),
    xrtCmdJob("exp-gp-bo-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["gp_bo"]), envS, wd, null),
    xrtCmdJob("exp-spectral-pde-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["spectral_pde"]), envS, wd, null),
    xrtCmdJob("exp-fmm-levelset-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["fmm_levelset"]), envS, wd, null),
    xrtCmdJob("exp-tensor-decomp-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["tensor_decomp"]), envS, wd, null),
    xrtCmdJob("exp-linalg-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["linalg"]), envS, wd, null),
    xrtCmdJob("exp-autodiff-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["autodiff"]), envS, wd, null),
    xrtCmdJob("exp-geom3d-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["geom3d"]), envS, wd, null),
    xrtCmdJob("exp-delaunay-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["delaunay"]), envS, wd, null),
    xrtCmdJob("exp-hull3d-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["hull3d"]), envS, wd, null),
    xrtCmdJob("exp-poly2d-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["poly2d"]), envS, wd, null),
    xrtCmdJob("exp-struct-frame-seis-ray-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["struct_frame", "seis_ray"]), envS, wd, null),
    xrtCmdJob("exp-pcloud-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["pcloud"]), envS, wd, null),
    xrtCmdJob("exp-orbital-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["orbital"]), envS, wd, null),
    xrtCmdJob("exp-pgm-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["pgm"]), envS, wd, null),
    xrtCmdJob("exp-spatial-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["spatial"]), envS, wd, null),
    xrtCmdJob("exp-nbody-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["nbody"]), envS, wd, null),
    xrtCmdJob("exp-md-thermo-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["md_thermo"]), envS, wd, null),
    xrtCmdJob("exp-chem-kinetics-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["chem_kinetics"]), envS, wd, null),
    xrtCmdJob("exp-cone-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["cone"]), envS, wd, null),
    xrtCmdJob("exp-sdp-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["sdp"]), envS, wd, null),
    xrtCmdJob("exp-ann-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["ann"]), envS, wd, null),
    xrtCmdJob("exp-ddg-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["ddg"]), envS, wd, null),
    xrtCmdJob("exp-binfmt-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["binfmt"]), envS, wd, null),
    xrtCmdJob("exp-bpe-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["bpe"]), envS, wd, null),
    xrtCmdJob("exp-audio-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["audio"]), envS, wd, null),
    xrtCmdJob("exp-ot-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["ot"]), envS, wd, null),
    xrtCmdJob("exp-tsdb-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["tsdb"]), envS, wd, null),
    xrtCmdJob("exp-cp-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["cp"]), envS, wd, null),
    xrtCmdJob("exp-smt-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["smt"]), envS, wd, null),
    xrtCmdJob("exp-timeseries-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["timeseries"]), envS, wd, null),
    xrtCmdJob("exp-search-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["search"]), envS, wd, null),
    xrtCmdJob("exp-geo-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["geo"]), envS, wd, null),
    xrtCmdJob("exp-xlsx-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["xlsx"]), envS, wd, null),
    xrtCmdJob("exp-raster-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["raster"]), envS, wd, null),
    xrtCmdJob("exp-physics2d-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["physics2d"]), envS, wd, null),
    xrtCmdJob("exp-physics3d-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["physics3d"]), envS, wd, null),
    xrtCmdJob("exp-robo-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["robo"]), envS, wd, null),
    xrtCmdJob("exp-x509-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["x509"]), envS, wd, null),
    xrtCmdJob("exp-gif-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["gif"]), envS, wd, null),
    xrtCmdJob("exp-automata-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["automata"]), envS, wd, null),
    xrtCmdJob("exp-bio-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["bio"]), envS, wd, null),
    xrtCmdJob("exp-raft-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["raft"]), envS, wd, null),
    xrtCmdJob("exp-cryptoproto-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["cryptoproto"]), envS, wd, null),
    xrtCmdJob("exp-eccqr-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["eccqr"]), envS, wd, null),
    xrtCmdJob("exp-ropecrdt-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["ropecrdt"]), envS, wd, null),
    xrtCmdJob("exp-http2-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["http2"]), envS, wd, null),
    xrtCmdJob("exp-peg-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["peg"]), envS, wd, null),
    xrtCmdJob("exp-scicomp-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["scicomp"]), envS, wd, null),
    xrtCmdJob("exp-sparse-direct-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["sparse_direct"]), envS, wd, null),
    xrtCmdJob("exp-multigrid-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["multigrid"]), envS, wd, null),
    xrtCmdJob("exp-stiff-dae-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["stiff_dae"]), envS, wd, null),
    xrtCmdJob("exp-nlp-opt-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["nlp_opt"]), envS, wd, null),
    xrtCmdJob("exp-fem-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["fem", "fem2d", "bem_hmatrix"]), envS, wd, null),
    xrtCmdJob("exp-raytrace-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["raytrace"]), envS, wd, null),
    xrtCmdJob("exp-vision-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["vision"]), envS, wd, null),
    xrtCmdJob("exp-pathfind-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["pathfind"]), envS, wd, null),
    xrtCmdJob("exp-cas-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["cas"]), envS, wd, null),
    xrtCmdJob("exp-cas-groebner-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["cas_groebner"]), envS, wd, null),
    xrtCmdJob("exp-dsp-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["dsp"]), envS, wd, null),
    xrtCmdJob("exp-spice-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["spice"]), envS, wd, null),
    xrtCmdJob("exp-hydro-pipe-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["hydro_pipe"]), envS, wd, null),
    xrtCmdJob("exp-prob-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["prob"]), envS, wd, null),
    xrtCmdJob("exp-bayes-nuts-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["bayes_nuts"]), envS, wd, null),
    xrtCmdJob("exp-quant-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["quant"]), envS, wd, null),
    xrtCmdJob("exp-html5-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["html5"]), envS, wd, null),
    xrtCmdJob("exp-jsonschema-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["jsonschema"]), envS, wd, null),
    xrtCmdJob("exp-datalog-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["datalog"]), envS, wd, null),
    xrtCmdJob("exp-slam-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["slam"]), envS, wd, null),
    xrtCmdJob("exp-control-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["control"]), envS, wd, null),
    xrtCmdJob("exp-wavelet-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["wavelet"]), envS, wd, null),
    xrtCmdJob("exp-stoch-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["stoch"]), envS, wd, null),
    xrtCmdJob("exp-quantum-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["quantum"]), envS, wd, null),
    xrtCmdJob("exp-netflow-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["netflow"]), envS, wd, null),
    xrtCmdJob("exp-textidx-test", "", xrtAlnScript(repo, "tests/run_exp_pkg_test.aln", ["textidx"]), envS, wd, null)
  ];
}

/** Build Wave 1 jobs for the exp-* package, scripting, and library suites in deterministic order. */
// local
function xrtWave1ExpJobs(repo: unknown, envS: unknown, wd: unknown): unknown {
  return append(xrtWave1ExpJobsA(repo, envS, wd), xrtWave1ExpJobsB(repo, envS, wd));
}

/** Build Wave 1 tool self-test, stage0, formatting, and doc-link check jobs in deterministic order. */
// local
function xrtWave1ToolJobs(cfg: unknown, repo: unknown, needCd: unknown, wd: unknown, augPath: unknown, scriptPath: unknown, envS: unknown, irvLog: unknown, fmtFiles: unknown): unknown {
  return [
    xrtCmdJob("alien-run --self-test", "", ["build/alien-run", "--self-test"], envS, wd, null),
    xrtCmdJob("alien-air-eval --self-test", "", ["build/alien-air-eval", "--self-test"], envS, wd, null),
    xrtCmdJob("tooling-harness-check", "", xrtAlnScript(repo, "tests/tooling_harness_check.aln", null), envS, wd, null),
    xrtMkJob(sym("temp-cmd"), "node-auth-negative", "", [
      repo,
      needCd,
      "nodeauth",
      xrtShScript("tests/node_auth_check.sh", null),
      [cons("PATH", scriptPath), cons("TARGET", "x86-64")]
    ]),
    xrtMkJob(sym("temp-cmd"), "node-auth-negative (aarch64)", "", [
      repo,
      needCd,
      "nodeauth",
      xrtShScript("tests/node_auth_check.sh", null),
      [cons("PATH", scriptPath), cons("TARGET", "aarch64")]
    ]),
    xrtMkJob(sym("assemble-atomicity"), "assemble-atomicity", "", [repo, (cfg.get("make") ?? null), augPath]),
    xrtMkJob(sym("stage0-map"), "stage0-map-vs-vm", "", repo),
    xrtMkJob(sym("stage0-vm"), "stage0_vm --self-test", "", [repo, (cfg.get("cc") ?? null), augPath]),
    xrtCmdJob("alien-opt --self-test", "", ["build/alien-opt", "--self-test"], envS, wd, null),
    xrtCmdJob("alien-render --self-test", "", ["build/alien-render", "--self-test"], envS, wd, null),
    xrtCmdJob("alien --reader-self-test", "", ["build/alien", "--reader-self-test"], envS, wd, null),
    xrtCmdJob("alien-ir-verify --self-test", irvLog, ["build/alien-ir-verify", "--self-test"], envS, wd, null),
    xrtCmdJob("alien-verify --self-test", "", ["build/alien-verify", "--self-test"], envS, wd, null),
    xrtCmdJob("alien-fmt --self-test", "", ["build/alien-fmt", "--self-test"], envS, wd, null),
    xrtMkJob(sym("fmt-check"), "alien-fmt --check", "", [fmtFiles, envS, wd]),
    xrtCmdJob("sync-doc-links --check", "", xrtAlnScript(repo, "tools/scripts/sync-doc-links.aln", ["--check"]), envS, wd, null),
    xrtCmdJob("update-bench-docs --check", "", xrtAlnScript(repo, "tools/scripts/update-bench-docs.aln", ["--check"]), envS, wd, null)
  ];
}

/** Build the complete Wave 1 fast-check job list with exact parity plus Wave 1/2 scripting suites. */
/** @caps !fs-ro */
export function xrtWave1Jobs(cfg: unknown, irvLog: unknown): unknown {
  const repo = (cfg.get("repo") ?? null);
  const needCd = (cfg.get("need-cd") ?? null);
  const wd = (al_truthy(needCd) ? repo : null);
  const selfExe = (cfg.get("self-exe") ?? null);
  const augPath = (cfg.get("aug-path") ?? null);
  const scriptPath = (cfg.get("script-path") ?? null);
  const envS = [cons("PATH", scriptPath)];
  const envM5b = [cons("PATH", scriptPath), cons("FULL_A64_COMPILER", (cfg.get("full-a64") ?? null))];
  const fmtFiles = xrtFmtCheckFiles(repo);
  return append(
    xrtWave1CoreJobs(repo, needCd, wd, selfExe, scriptPath, envS, envM5b),
    append(
      xrtWave1ExpJobs(repo, envS, wd),
      xrtWave1ToolJobs(cfg, repo, needCd, wd, augPath, scriptPath, envS, irvLog, fmtFiles)
    )
  );
}

/** Build the Wave 2 heavy suite job list (alien-test, alien-lean, alien-fuzz) with per-suite sub-job counts and a fresh cookie. */
/** @caps !fs-ro */
export function xrtWave2Jobs(cfg: unknown, testConfig: unknown, testJobs: unknown, leanJobs: unknown, fuzzJobs: unknown, leanLog: unknown): unknown {
  const repo = (cfg.get("repo") ?? null);
  const wd = (al_truthy((cfg.get("need-cd") ?? null)) ? repo : null);
  const scriptPath = (cfg.get("script-path") ?? null);
  const tjStr = al_str(xrtCap16(testJobs));
  const ljStr = al_str(xrtCap16(leanJobs));
  const fjStr = al_str(xrtCap16(fuzzJobs));
  const envS = [cons("PATH", scriptPath)];
  const envTest = [
    cons("PATH", scriptPath),
    cons("XDG_CONFIG_HOME", testConfig),
    cons("ALIEN_XAO_KEY_FILE", ""),
    cons("ALIEN_NODE_COOKIE", sh.randHex(24n))
  ];
  return [
    xrtCmdJob("alien-test", "", [
      "build/alien-test",
      "--jobs",
      tjStr,
      "--dir",
      "src",
      "--compiler",
      "build/alien-compiler",
      "--eval",
      "build/alien-eval",
      "--linker",
      "build/alien-link",
      "--cli",
      "build/alien"
    ], envTest, wd, null),
    xrtCmdJob("alien-lean --self-test", leanLog, ["build/alien-lean", "--self-test", "--jobs", ljStr], envS, wd, null),
    xrtCmdJob("alien-fuzz --self-test --ir-verify", "", ["build/alien-fuzz", "--self-test", "--ir-verify", "--jobs", fjStr], envS, wd, null)
  ];
}

/** Select native Mach-O tests only on the host for which the compiler and tools are built as Mach-O. */
// local
/** @caps !exec */
function xrtDarwinArm64P(): boolean {
  const r = sysExec(["/usr/bin/uname", "-sm"], "");
  return (al_bool((head(r) === 0n)) && al_equal(head(tail(r)), "Darwin arm64\n"));
}

/** Run the native phases plus host-independent source hygiene instead of executing Linux ELF test drivers. */
// local
/** @caps (!io !fs !exec !try) */
function xrtDarwinTestBody(st: XrtState, cfg: unknown): XrtState {
  const repo = (cfg.get("repo") ?? null);
  const wd = (al_truthy((cfg.get("need-cd") ?? null)) ? repo : null);
  const envp = [cons("PATH", (cfg.get("script-path") ?? null))];
  return xrtRunSerialList(st, [
    xrtCmdJob("alien-test (native Mach-O phases)", "", ["build/alien-test"], envp, wd, null),
    xrtMkJob(sym("fmt-check"), "alien-fmt --check", "", [xrtFmtCheckFiles(repo), envp, wd]),
    xrtCmdJob("sync-doc-links --check", "", xrtAlnScript(repo, "tools/scripts/sync-doc-links.aln", ["--check"]), envp, wd, null),
    xrtCmdJob("update-bench-docs --check", "", xrtAlnScript(repo, "tools/scripts/update-bench-docs.aln", ["--check"]), envp, wd, null)
  ]);
}

/** Run Wave 1 and Wave 2 test suites with CPU partitioning (3-way Wave 2 concurrency when jobs >= 6), returning updated runner state. */
/** @caps (!io !fs !exec !actors !try) */
export function xrtDoLinuxTestBody(st: unknown, cfg: unknown, jobs: unknown, leanLog: unknown, irvLog: unknown): unknown {
  const testConfig = sh.mktempDir("alien-tcfg");
  if ((testConfig === null)) {
    return xrtRecordStep(st, "test-config", "failed to create temp XDG_CONFIG_HOME dir\n", 1n, "", "");
  } else {
    const w1 = append(xrtWave1Jobs(cfg, irvLog), append(xrtCompressionJobs(cfg), xrtMtMlJobs(cfg)));
    const st1 = ((jobs > 1n) ? xrtRunWave(st, jobs, w1) : xrtRunSerialList(st, w1));
    const st2 = ((jobs >= 6n) ? (() => {
      const q = al_div(jobs, 4n);
      const lj = ((q < 2n) ? 2n : q);
      const fj = lj;
      const r = (jobs - (lj + fj));
      const tj = ((r < 2n) ? 2n : r);
      return xrtRunWave(st1, 3n, xrtWave2Jobs(cfg, testConfig, tj, lj, fj, leanLog));
    })() : ((jobs >= 4n) ? (() => {
      const sj = al_div(jobs, 2n);
      return xrtRunWave(st1, 2n, xrtWave2Jobs(cfg, testConfig, sj, sj, sj, leanLog));
    })() : ((jobs >= 2n) ? xrtRunWave(st1, 1n, xrtWave2Jobs(cfg, testConfig, jobs, jobs, jobs, leanLog)) : xrtRunSerialList(st1, xrtWave2Jobs(cfg, testConfig, 1n, 1n, 1n, leanLog)))));
    sh.rmRf(testConfig);
    return st2;
  }
}

/** Use the native phase dispatcher on Darwin and retain the full Linux suite elsewhere. */
/** @caps (!io !fs !exec !actors !try) */
export function xrtDoTestBody(st: unknown, cfg: unknown, jobs: unknown, leanLog: unknown, irvLog: unknown): unknown {
  if (al_truthy(xrtDarwinArm64P())) {
    return xrtDarwinTestBody(st, cfg);
  } else {
    return xrtDoLinuxTestBody(st, cfg, jobs, leanLog, irvLog);
  }
}

/** Build and execute the six showcase jobs inside a caller-owned private run directory, parallelizing when jobs > 1. */
/** @caps (!io !fs !exec !actors !try) */
export function xrtRunExamplesWork(st: unknown, cfg: unknown, work: unknown, jobs: unknown): unknown {
  const repo = (cfg.get("repo") ?? null);
  const needCd = (cfg.get("need-cd") ?? null);
  const wd = (al_truthy(needCd) ? repo : null);
  const scriptPath = (cfg.get("script-path") ?? null);
  const envS = [cons("PATH", scriptPath)];
  const exJobs = [
    xrtCmdJob("example: hello_pure.aln", "", ["build/alien", "--strict-types", "--file", "examples/hello_pure.aln", "--run", "demo"], envS, wd, null),
    xrtCmdJob("example: macros_demo.aln", "", ["build/alien", "--lib-dir", "lib", "--file", "examples/macros_demo.aln", "--run", "demo"], envS, wd, null),
    xrtCmdJob("example: traits_demo.aln", "", [
      "build/alien",
      "--strict-types",
      "--caps",
      "none",
      "--file",
      "examples/traits_demo.aln",
      "--run",
      "main"
    ], envS, wd, null),
    xrtCmdJob("example: multicore_actors.aln", "", ["build/alien", "--strict-types", "--file", "examples/multicore_actors.aln", "--run", "demo"], envS, wd, null),
    xrtMkJob(sym("ex-remote-jit"), "example: remote_jit_tcp.aln", "", [repo, needCd, scriptPath, work]),
    xrtMkJob(sym("ex-tcp-actors"), "example: tcp_actors.aln", "", [repo, needCd, scriptPath, work])
  ];
  if ((jobs > 1n)) {
    return xrtRunWave(st, jobs, exJobs);
  } else {
    return xrtRunSerialList(st, exJobs);
  }
}

/** Clean example binaries on both passing and failing steps, keeping concurrent runs independent. */
/** @caps (!io !fs !exec !actors !try) */
export function xrtDoExamplesBody(st: unknown, cfg: unknown, jobs: unknown): unknown {
  const work = sh.mktempDir("alien-examples");
  if ((work === null)) {
    return xrtRecordStep(st, "examples workspace", "failed to create temp dir", 1n, "", "");
  } else {
    const out = xrtRunExamplesWork(st, cfg, work, jobs);
    if (al_truthy(sh.rmRf(work))) {
      return out;
    } else {
      return xrtRecordStep(out, "examples workspace", ("could not clean " + work), 1n, "", "");
    }
  }
}

/** Validate that a string is a decimal number matching ^[0-9]+(\.[0-9]+)?$. */
export function xrtDecNumStrP(txt: unknown): unknown {
  const dot = s.indexOf(txt, ".");
  if ((dot < 0n)) {
    return s.digitsP(txt);
  } else {
    return (
      al_truthy(s.digitsP(al_sub(txt, 0n, dot)))
        ? s.digitsP(al_sub(txt, al_wrap((dot + 1n)), al_len(txt)))
        : null
    );
  }
}

/** Match anchored `^SELF-TEST ALL PASSED in [0-9]+(\.[0-9]+)? ms$` in an alien-lean log. */
export function xrtLeanAllPassedLineP(ln: unknown): unknown {
  const pfx = "SELF-TEST ALL PASSED in ";
  const sfx = " ms";
  return (
    al_truthy(s.startsWith(ln, pfx))
      ? (
        al_truthy(s.endsWith(ln, sfx))
          ? (() => {
            const start = al_len(pfx);
            const end = al_wrap((al_len(ln) - al_len(sfx)));
            return ((end > start) ? xrtDecNumStrP(al_sub(ln, start, end)) : null);
          })()
          : null
      )
      : null
  );
}

/** Scan lines to check whether any line satisfies xrt-lean-all-passed-line-p. */
export function xrtAnyLeanAllPassedP(lines: unknown): unknown {
  if ((lines === null)) {
    return null;
  } else if (al_truthy(xrtLeanAllPassedLineP(head(lines)))) {
    return true;
  } else {
    return xrtAnyLeanAllPassedP(tail(lines));
  }
}

/** Verify that a saved alien-lean log represents a complete, skip-free, passing run eligible for reuse in `all`. */
/** @caps (!fs-ro !try) */
export function xrtLeanLogReusableP(logPath: unknown): unknown {
  const rcPath = (logPath + ".rc");
  if ((!(al_truthy(xrtPlainRegFileP(logPath)) && al_truthy(xrtPlainRegFileP(rcPath))))) {
    return null;
  } else {
    const rcRaw = sh.readFileOr(rcPath, null);
    if (((rcRaw === null) || (!(al_equal(s.trim(rcRaw), "0"))))) {
      return null;
    } else {
      const body = sh.readFileOr(logPath, null);
      return (
        stringp(body)
          ? (
            al_truthy(xrtAnyLeanAllPassedP(s.splitLines(body)))
              ? (
                al_bool((!(al_truthy(s.contains(body, "[SKIP]"))))) &&
                (
                  al_bool((!(al_truthy(s.contains(body, "[FAIL]"))))) &&
                  (
                    al_bool((!(al_truthy(s.contains(body, "SELF-TEST FAILED"))))) &&
                    al_bool((!(al_truthy(s.contains(body, "SKIPPED CHECKS")))))
                  )
                )
              )
              : null
          )
          : null
      );
    }
  }
}

/** Verify that a saved alien-ir-verify log represents a clean passing run eligible for reuse in `all`. */
/** @caps (!fs-ro !try) */
export function xrtIrvLogReusableP(logPath: unknown): unknown {
  const rcPath = (logPath + ".rc");
  if ((!(al_truthy(xrtPlainRegFileP(logPath)) && al_truthy(xrtPlainRegFileP(rcPath))))) {
    return null;
  } else {
    const rcRaw = sh.readFileOr(rcPath, null);
    if (((rcRaw === null) || (!(al_equal(s.trim(rcRaw), "0"))))) {
      return null;
    } else {
      const body = sh.readFileOr(logPath, null);
      return (
        stringp(body) &&
        (
          al_bool((!(al_truthy(s.contains(body, "IR-VERIFY FAIL"))))) &&
          al_bool((!(al_truthy(s.contains(body, "[FAIL]")))))
        )
      );
    }
  }
}

/** Run deps preflight unless ALIEN_DEPS_DONE is set, returning 0 on success or 1 on fatal missing binaries. */
/** @caps (!io !fs-ro !exec) */
export function xrtEnsureDeps(cfg: unknown): unknown {
  if (al_truthy((cfg.get("deps-done") ?? null))) {
    return 0n;
  } else {
    return xrtRunDeps((cfg.get("repo") ?? null), (cfg.get("aug-path") ?? null));
  }
}

/** Run the `test` command: deps preflight, Wave 1 + Wave 2 test suites, and summary. */
/** @caps (!io !fs !exec !actors !try) */
export function xrtCmdTest(cfg: unknown, jobs: unknown): unknown {
  const drc = xrtEnsureDeps(cfg);
  if ((!(drc === 0n))) {
    return drc;
  } else {
    const st = xrtDoTestBody(xrtNewState(null), cfg, jobs, "", "");
    return head(xrtSummary(st));
  }
}

/** Delegate the opt-in web gate without requiring the compiler self-test or proof tools. */
// local
/** @caps (!io !fs-ro !exec) */
function xrtCmdWeb(cfg: unknown, jobs: unknown, opts: unknown): unknown {
  const repo = (cfg.get("repo") ?? null);
  const runner = sh.pathJoin(repo, "build/alien-run");
  const script = "tests/web/run_web_tests.aln";
  const args = append(
    ["--lib-dir", "lib", script, "--jobs", al_str(xrtCap16(jobs))],
    (al_truthy((opts.get("fast") ?? null)) ? ["--fast"] : null),
    (al_truthy((opts.get("full") ?? null)) ? ["--full"] : null)
  );
  if ((!(al_truthy(sh.fileP(runner)) && al_truthy(sh.execP(runner))))) {
    printErr("[FAIL] web: build/alien-run not found or not executable");
    return 1n;
  } else {
    const r = xrtExecInRepo(repo, (cfg.get("need-cd") ?? null), [cons("PATH", (cfg.get("script-path") ?? null))], cons(runner, args));
    xrtWriteStdout(al_at(r, 1n));
    xrtWriteStderr(al_at(r, 2n));
    return al_at(r, 0n);
  }
}

/** Run the `examples` command: deps preflight, all examples (parallel when jobs > 1), and summary. */
/** @caps (!io !fs !exec !actors !try) */
export function xrtCmdExamples(cfg: unknown, jobs: unknown): unknown {
  const drc = xrtEnsureDeps(cfg);
  if ((!(drc === 0n))) {
    return drc;
  } else {
    const st = xrtDoExamplesBody(xrtNewState(null), cfg, jobs);
    return head(xrtSummary(st));
  }
}

/** Run the `verify` command: deps preflight, bench/verify/run_verify, and summary. */
/** @caps (!io !fs !exec !try) */
export function xrtCmdVerify(cfg: unknown): unknown {
  const drc = xrtEnsureDeps(cfg);
  if ((!(drc === 0n))) {
    return drc;
  } else {
    const job = xrtMkJob(sym("verify-cmd"), "bench/verify/run_verify", "", [(cfg.get("repo") ?? null), (cfg.get("need-cd") ?? null), (cfg.get("script-path") ?? null), null]);
    const st = xrtRunSerialStep(xrtNewState(null), job);
    return head(xrtSummary(st));
  }
}

/** Run the `all` command: deps once, test + examples + verify with verified log reuse, and summary. */
/** @caps (!io !fs !exec !actors !try) */
export function xrtCmdAll(cfg: unknown, jobs: unknown): unknown {
  const drc = xrtEnsureDeps(cfg);
  if ((!(drc === 0n))) {
    return drc;
  } else {
    const vdir = sh.mktempDir("alien-vlogs");
    if ((vdir === null)) {
      printErr("FATAL: failed to create verify logs temp dir");
      return 1n;
    } else {
      const leanLog = sh.pathJoin(vdir, "alien_lean_selftest.log");
      const irvLog = sh.pathJoin(vdir, "alien_ir_verify_selftest.log");
      const st1 = xrtDoTestBody(xrtNewState(null), cfg, jobs, leanLog, irvLog);
      const st2 = xrtDoExamplesBody(st1, cfg, jobs);
      const vargs1 = (al_truthy(xrtLeanLogReusableP(leanLog)) ? ["--lean-selftest-log", leanLog] : null);
      const vargs2 = (al_truthy(xrtIrvLogReusableP(irvLog)) ? append(vargs1, ["--ir-verify-log", irvLog]) : vargs1);
      const vjob = xrtMkJob(sym("verify-cmd"), "bench/verify/run_verify", "", [(cfg.get("repo") ?? null), (cfg.get("need-cd") ?? null), (cfg.get("script-path") ?? null), vargs2]);
      const st3 = xrtRunSerialStep(st2, vjob);
      sh.rmRf(vdir);
      return head(xrtSummary(st3));
    }
  }
}

/** Run the `fuzz` command: deps preflight, alien-fuzz --self-test --lean-oracle --ir-verify, and summary. */
/** @caps (!io !fs !exec !try) */
export function xrtCmdFuzz(cfg: unknown, jobs: unknown): unknown {
  const drc = xrtEnsureDeps(cfg);
  if ((!(drc === 0n))) {
    return drc;
  } else {
    const wd = (al_truthy((cfg.get("need-cd") ?? null)) ? (cfg.get("repo") ?? null) : null);
    const envS = [cons("PATH", (cfg.get("script-path") ?? null))];
    const job = xrtCmdJob("alien-fuzz --self-test --lean-oracle --ir-verify", "", [
      "build/alien-fuzz",
      "--self-test",
      "--lean-oracle",
      "--ir-verify",
      "--jobs",
      al_str(xrtCap16(jobs))
    ], envS, wd, null);
    const st = xrtRunSerialStep(xrtNewState(null), job);
    return head(xrtSummary(st));
  }
}

/** Scan lines to test whether any line equals exact-str. */
export function xrtHasExactLineP(lines: unknown, exactStr: unknown): unknown {
  if ((lines === null)) {
    return null;
  } else if (al_equal(head(lines), exactStr)) {
    return true;
  } else {
    return xrtHasExactLineP(tail(lines), exactStr);
  }
}

/** Scan lines to test whether any line starts with pfx. */
export function xrtHasPrefixLineP(lines: unknown, pfx: unknown): unknown {
  if ((lines === null)) {
    return null;
  } else if (al_truthy(s.startsWith(head(lines), pfx))) {
    return true;
  } else {
    return xrtHasPrefixLineP(tail(lines), pfx);
  }
}

/** Test whether line matches `[PASS] <label> (<digits>s)`. */
export function xrtPassDurLineP(ln: unknown, label: unknown): unknown {
  const pfx = ("[PASS] " + label + " (");
  return (
    al_truthy(s.startsWith(ln, pfx))
      ? (
        al_truthy(s.endsWith(ln, "s)"))
          ? (() => {
            const mid = al_sub(ln, al_len(pfx), al_wrap((al_len(ln) - 2n)));
            return s.digitsP(mid);
          })()
          : null
      )
      : null
  );
}

/** Scan lines to test whether any line matches `[PASS] <label> (<digits>s)`. */
export function xrtHasPassDurLineP(lines: unknown, label: unknown): unknown {
  if ((lines === null)) {
    return null;
  } else if (al_truthy(xrtPassDurLineP(head(lines), label))) {
    return true;
  } else {
    return xrtHasPassDurLineP(tail(lines), label);
  }
}

/** Test whether line matches `[FAIL] <label> (rc=<positive-int>)`. */
export function xrtFailPosRcLineP(ln: unknown, label: unknown): unknown {
  const pfx = ("[FAIL] " + label + " (rc=");
  return (
    al_truthy(s.startsWith(ln, pfx))
      ? (
        al_truthy(s.endsWith(ln, ")"))
          ? (() => {
            const mid = al_sub(ln, al_len(pfx), al_wrap((al_len(ln) - 1n)));
            const v = s.parsePosInt(mid);
            return al_bool((!(v === null)));
          })()
          : null
      )
      : null
  );
}

/** Scan lines to test whether any line matches `[FAIL] <label> (rc=<positive-int>)`. */
export function xrtHasFailPosRcLineP(lines: unknown, label: unknown): unknown {
  if ((lines === null)) {
    return null;
  } else if (al_truthy(xrtFailPosRcLineP(head(lines), label))) {
    return true;
  } else {
    return xrtHasFailPosRcLineP(tail(lines), label);
  }
}

/** Return the 0-based line index of exact-str in lines, or -1 if not found. */
export function xrtLineIndex(lines: unknown, exactStr: unknown, idx: unknown): unknown {
  if ((lines === null)) {
    return -1n;
  } else if (al_equal(head(lines), exactStr)) {
    return idx;
  } else {
    return xrtLineIndex(tail(lines), exactStr, al_wrap((idx + 1n)));
  }
}

/** Assert condition ok in summary-selftest, printing a [FAIL] line on mismatch and returning updated fail count. */
/** @caps !io */
export function xrtStCheck(ok: unknown, desc: unknown, fail: unknown): unknown {
  if (al_truthy(ok)) {
    return fail;
  } else {
    print(("[FAIL] summary-selftest: " + desc));
    return al_wrap((fail + 1n));
  }
}

/** Run all invalid CLI flag tests against self-exe, verifying exit code 2 and zero arithmetic noise. */
/** @caps (!io !exec) */
export function xrtStBadCliLoop(selfExe: unknown, cases: unknown, fail: unknown): unknown {
  if ((cases === null)) {
    return fail;
  } else {
    const c = head(cases);
    const desc = head(c);
    const argv = cons(selfExe, tail(c));
    const res = sh.execCmd(argv, "");
    const rc = al_at(res, 0n);
    const comb = xrtCombineOutput(al_at(res, 1n), al_at(res, 2n));
    const __th_1 = fail;
    const __th_2 = xrtStCheck(al_bool((rc === 2n)), ("'" + desc + "' must exit 2 (got " + al_str(rc) + ")"), __th_1);
    const __th_3 = xrtStCheck((
      al_bool((!(al_truthy(s.contains(comb, "Illegal number"))))) &&
      al_bool((!(al_truthy(s.contains(comb, "integer expression")))))
    ), ("no arithmetic noise for '" + desc + "'"), __th_2);
    return xrtStBadCliLoop(selfExe, tail(cases), __th_3);
  }
}

/** Run summary-selftest Cases 1-3 covering serial clean, skip-aware, and failing step accounting. */
// local
/** @caps (!io !fs !exec !try) */
function xrtStSerialCases(f: unknown): unknown {
  const s1a = xrtRunSerialStep(xrtNewState(true), xrtCmdJob("fake-clean", "", ["/bin/sh", "-c", "echo ok"], null, null, null));
  const r1 = xrtSummary(s1a);
  const l1 = s.splitLines(xrtCapturedText(r1[1]));
  const f0 = xrtStCheck(xrtHasExactLineP(l1, "[PASS] fake-clean"), "case1 clean PASS", f);
  const f1 = xrtStCheck(xrtHasExactLineP(l1, "all steps passed (0 checks skipped)"), "case1 clean headline", f0);
  const f2 = xrtStCheck(al_bool((r1[0] === 0n)), "case1 clean rc", f1);
  const s2a = xrtRunSerialStep(xrtNewState(true), xrtCmdJob("fake-ir", "", ["/bin/sh", "-c", "echo \"IR-VERIFY PASS (1 ms): elf_vs_gas=SKIPPED(objdump not found)\""], null, null, null));
  const s2b = xrtRunSerialStep(s2a, xrtCmdJob("fake-skip", "", [
    "/bin/sh",
    "-c",
    "echo \"  [SKIP] a check: node not found\"; echo \"  [SKIP] b check: as not found\""
  ], null, null, null));
  const r2 = xrtSummary(s2b);
  const l2 = s.splitLines(xrtCapturedText(r2[1]));
  const f3 = xrtStCheck(xrtHasPrefixLineP(l2, "[PASS-WITH-SKIPS] fake-ir (1 skipped: objdump"), "case2 ir skip not PASS", f2);
  const f4 = xrtStCheck(al_bool((!(al_truthy(xrtHasPrefixLineP(l2, "[PASS] fake-ir"))))), "case2 ir plain PASS absent", f3);
  const f5 = xrtStCheck(xrtHasPrefixLineP(l2, "[PASS-WITH-SKIPS] fake-skip (2 skipped: as, node"), "case2 count and tools", f4);
  const f6 = xrtStCheck(xrtHasPrefixLineP(l2, "SKIPPED: 3 skipped check(s) in 2 step(s)"), "case2 SKIPPED list", f5);
  const f7 = xrtStCheck(xrtHasPrefixLineP(l2, "PASSED-WITH-SKIPS: "), "case2 final headline", f6);
  const f8 = xrtStCheck(al_bool((!(al_truthy(xrtHasPrefixLineP(l2, "all steps passed"))))), "case2 no plain all-passed", f7);
  const f9 = xrtStCheck(al_bool((r2[0] === 0n)), "case2 skip rc must stay 0", f8);
  const s3a = xrtRunSerialStep(xrtNewState(true), xrtCmdJob("fake-bad", "", ["/bin/sh", "-c", "exit 3"], null, null, null));
  const r3 = xrtSummary(s3a);
  const l3 = s.splitLines(xrtCapturedText(r3[1]));
  const f10 = xrtStCheck(xrtHasExactLineP(l3, "[FAIL] fake-bad (rc=3)"), "case3 fail line", f9);
  return xrtStCheck(al_bool((r3[0] === 1n)), "case3 fail rc", f10);
}

/** Run summary-selftest Cases 3b-3e covering dup-defs-check on clean, duplicate, multiline-literal, and unterminated trees. */
// local
/** @caps (!io !fs) */
function xrtStDupDefsCases(ddRoot: unknown, ddTools: unknown, ddSrc: unknown, f: unknown): unknown {
  const _m1 = sh.mkdirP(ddTools);
  const _m2 = sh.mkdirP(ddSrc);
  const _w1 = writeFile(sh.pathJoin(ddTools, "t.aln"), "(def a (x) 1)\n(defun b () 1)\n");
  const _w2 = writeFile(sh.pathJoin(ddSrc, "xa_a.aln"), "(def q () 1)\n");
  const _w3 = writeFile(sh.pathJoin(ddSrc, "xa_b.aln"), "(def r () 2)\n");
  const _w4 = writeFile(sh.pathJoin(ddSrc, "xa_compiler_all.aln"), "(def q () 1)\n(def r () 2)\n");
  const dd1 = xrtDupDefsCheck(ddRoot);
  const f12 = xrtStCheck(al_bool((al_at(dd1, 0n) === 0n)), "case3b dup_defs_check rejected a clean tree", f);
  const _w5 = writeFile(sh.pathJoin(ddTools, "t.aln"), "(def a (x) 1)\n(defun b () 1)\n(defmacro a (y) 2)\n");
  const dd2 = xrtDupDefsCheck(ddRoot);
  const f13 = xrtStCheck(al_bool((!(al_at(dd2, 0n) === 0n))), "case3b dup_defs_check missed a def/defmacro repeat in tools/", f12);
  const _w6 = writeFile(sh.pathJoin(ddTools, "t.aln"), "(def (g a) ((x a)) -> a x)\n(defun-local g (x) x)\n");
  const dd2b = xrtDupDefsCheck(ddRoot);
  const f13b = xrtStCheck(al_bool((!(al_at(dd2b, 0n) === 0n))), "case3b dup_defs_check missed generic def / defun-local repeat in tools/", f13);
  const _w6b = writeFile(sh.pathJoin(ddTools, "t.aln"), "(def (g a) ((x a)) -> a x)\n");
  const _w7 = writeFile(sh.pathJoin(ddSrc, "xa_b.aln"), "(def r () 2)\n(defun q () 2)\n");
  const dd3 = xrtDupDefsCheck(ddRoot);
  const f14a = xrtStCheck(al_bool((!(al_at(dd3, 0n) === 0n))), "case3b dup_defs_check missed a cross-module repeat in src/", f13b);
  const _w7b = writeFile(sh.pathJoin(ddSrc, "xa_b.aln"), "(def (q a) ((x a)) -> a x)\n");
  const dd3b = xrtDupDefsCheck(ddRoot);
  const f14 = xrtStCheck(al_bool((!(al_at(dd3b, 0n) === 0n))), "case3b dup_defs_check missed a generic cross-module repeat in src/", f14a);
  const _w7c = writeFile(sh.pathJoin(ddSrc, "xa_b.aln"), "(def r () 2)\n");
  const ddEmbed = (";; payload whose column-0 lines are string bytes\n" + "(def xa-c-embed () -> str\n" + "  \"(def q () 1)\n" + "(defun r () \\\"x\\\")\n" + "(def s () \\\"(\\\")\")\n" + ";; |bar| in a comment: \"quote\n" + "(def xa-c-sym () '|a\n" + "(def q () 2)|)\n" + "(def xa-c-after () 1)\n");
  const _w7d = writeFile(sh.pathJoin(ddSrc, "xa_c.aln"), ddEmbed);
  const dd3c = xrtDupDefsCheck(ddRoot);
  const f14c = xrtStCheck(al_bool((al_at(dd3c, 0n) === 0n)), "case3c dup_defs_check counted text inside a multi-line literal", f14);
  const _w7e = writeFile(sh.pathJoin(ddSrc, "xa_c.aln"), (ddEmbed + "(def q () 9)\n"));
  const dd3d = xrtDupDefsCheck(ddRoot);
  const f14d = xrtStCheck(((!(al_at(dd3d, 0n) === 0n)) ? s.contains(al_at(dd3d, 1n), "\nq\n") : null), "case3d dup_defs_check missed a repeat after a multi-line literal", f14c);
  const _w7f = writeFile(sh.pathJoin(ddSrc, "xa_c.aln"), "(def xa-c-bad () \"never closed\n(def q () 1)\n");
  const dd3e = xrtDupDefsCheck(ddRoot);
  const f14e = xrtStCheck(((!(al_at(dd3e, 0n) === 0n)) ? s.contains(al_at(dd3e, 1n), "unterminated string") : null), "case3e dup_defs_check accepted a file that ends inside a string literal", f14d);
  const _w7g = writeFile(sh.pathJoin(ddSrc, "xa_c.aln"), ddEmbed);
  return f14e;
}

/** Run summary-selftest Cases 4-6b covering parallel wave throttling, ordering, LOG_SAVE_PATH, failures, SIGKILL, and mixed actors. */
// local
/** @caps (!io !fs !exec !actors !try) */
function xrtStWaveCases(tdir: unknown, ddRoot: unknown, ddSrc: unknown, f: unknown): unknown {
  const p4Log = sh.pathJoin(tdir, "p4.log");
  const s4a = xrtRunWave(xrtNewState(true), 2n, [
    xrtCmdJob("fake-p1", "", ["/bin/sh", "-c", "sleep 0.25 2>/dev/null || true; echo ok1"], null, null, null),
    xrtCmdJob("fake-p2", "", [
      "/bin/sh",
      "-c",
      "sleep 0.1 2>/dev/null || true; echo \"IR-VERIFY PASS (1 ms): elf_vs_gas=SKIPPED(objdump not found)\""
    ], null, null, null),
    xrtCmdJob("fake-p3", "", [
      "/bin/sh",
      "-c",
      "echo \"  [SKIP] a check: node not found\"; echo \"  [SKIP] b check: as not found\""
    ], null, null, null),
    xrtCmdJob("fake-p4", p4Log, ["/bin/sh", "-c", "echo saved-line; exit 0"], null, null, null)
  ]);
  const r4 = xrtSummary(s4a);
  const l4 = s.splitLines(xrtCapturedText(r4[1]));
  const i4a = xrtLineIndex(l4, ">>> fake-p1", 0n);
  const i4b = xrtLineIndex(l4, ">>> fake-p2", 0n);
  const i4c = xrtLineIndex(l4, ">>> fake-p3", 0n);
  const i4d = xrtLineIndex(l4, ">>> fake-p4", 0n);
  const f15 = xrtStCheck(xrtHasPassDurLineP(l4, "fake-p1"), "case4 wave clean PASS", f);
  const f16 = xrtStCheck(xrtHasPrefixLineP(l4, "[PASS-WITH-SKIPS] fake-p2 (1 skipped: objdump"), "case4 wave ir skip", f15);
  const f17 = xrtStCheck(xrtHasPrefixLineP(l4, "[PASS-WITH-SKIPS] fake-p3 (2 skipped: as, node"), "case4 wave two skips", f16);
  const f18 = xrtStCheck(xrtHasPassDurLineP(l4, "fake-p4"), "case4 wave throttled 4th job", f17);
  const f19 = xrtStCheck(xrtHasPrefixLineP(l4, "SKIPPED: 3 skipped check(s) in 2 step(s)"), "case4 wave SKIPPED list", f18);
  const f20 = xrtStCheck(xrtHasPrefixLineP(l4, "PASSED-WITH-SKIPS: "), "case4 wave final headline", f19);
  const f21 = xrtStCheck(al_bool((!(al_truthy(xrtHasPrefixLineP(l4, "all steps passed"))))), "case4 wave no plain all-passed", f20);
  const f22 = xrtStCheck(al_bool((r4[0] === 0n)), "case4 wave skip rc must stay 0", f21);
  const f23 = xrtStCheck((
    al_bool((i4a >= 0n)) &&
    (al_bool((i4b > i4a)) && (al_bool((i4c > i4b)) && al_bool((i4d > i4c))))
  ), "case4 wave ordering broken", f22);
  const p4Body = sh.readFileOr(p4Log, null);
  const p4Rc = sh.readFileOr((p4Log + ".rc"), null);
  const p4Ok = (
    stringp(p4Body)
      ? (
        stringp(p4Rc)
          ? (
            al_truthy(xrtHasExactLineP(s.splitLines(p4Body), "saved-line"))
              ? al_equal(s.trim(p4Rc), "0")
              : null
          )
          : null
      )
      : null
  );
  const f24 = xrtStCheck(p4Ok, "case4 wave LOG_SAVE_PATH not captured", f23);
  const s5a = xrtRunWave(xrtNewState(true), 3n, [
    xrtCmdJob("fake-ok1", "", ["/bin/sh", "-c", "sleep 0.2 2>/dev/null || true; echo ok1"], null, null, null),
    xrtCmdJob("fake-bad2", "", ["/bin/sh", "-c", "sleep 0.05 2>/dev/null || true; echo boom; exit 3"], null, null, null),
    xrtCmdJob("fake-ok3", "", ["/bin/sh", "-c", "echo ok3"], null, null, null)
  ]);
  const r5 = xrtSummary(s5a);
  const l5 = s.splitLines(xrtCapturedText(r5[1]));
  const i5a = xrtLineIndex(l5, ">>> fake-ok1", 0n);
  const i5b = xrtLineIndex(l5, ">>> fake-bad2", 0n);
  const i5c = xrtLineIndex(l5, ">>> fake-ok3", 0n);
  const f25 = xrtStCheck(xrtHasPassDurLineP(l5, "fake-ok1"), "case5 ok1", f24);
  const f26 = xrtStCheck(xrtHasExactLineP(l5, "[FAIL] fake-bad2 (rc=3)"), "case5 bad2", f25);
  const f27 = xrtStCheck(xrtHasPassDurLineP(l5, "fake-ok3"), "case5 ok3", f26);
  const f28 = xrtStCheck(xrtHasExactLineP(l5, "FAILED steps:"), "case5 failed headline", f27);
  const f29 = xrtStCheck(al_bool((r5[0] === 1n)), "case5 wave fail rc must be 1", f28);
  const f30 = xrtStCheck((al_bool((i5a >= 0n)) && (al_bool((i5b > i5a)) && al_bool((i5c > i5b)))), "case5 wave ordering broken", f29);
  const s6a = xrtRunWave(xrtNewState(true), 0n, [
    xrtCmdJob("fake-killed", "", ["/bin/sh", "-c", "kill -9 $$"], null, null, null),
    xrtCmdJob("fake-ok6", "", ["/bin/sh", "-c", "echo ok6"], null, null, null)
  ]);
  const r6 = xrtSummary(s6a);
  const l6 = s.splitLines(xrtCapturedText(r6[1]));
  const f31 = xrtStCheck(xrtHasFailPosRcLineP(l6, "fake-killed"), "case6 killed FAIL", f30);
  const f32 = xrtStCheck(xrtHasPassDurLineP(l6, "fake-ok6"), "case6 ok PASS", f31);
  const f33 = xrtStCheck(al_bool((r6[0] === 1n)), "case6 SIGKILLed job rc must be 1", f32);
  const _w8 = writeFile(sh.pathJoin(ddSrc, "xa_b.aln"), "(def r () 2)\n");
  const s6b = xrtRunWave(xrtNewState(true), 2n, [
    xrtCmdJob("actor-cmd1", "", ["/bin/sh", "-c", "sleep 0.1 2>/dev/null || true; echo a1"], null, null, null),
    xrtMkJob(sym("dup-defs"), "actor-dup-clean", "", ddRoot),
    xrtCmdJob("actor-cmd2", "", ["/bin/sh", "-c", "echo a2"], null, null, null)
  ]);
  const r6b = xrtSummary(s6b);
  const l6b = s.splitLines(xrtCapturedText(r6b[1]));
  const i6a = xrtLineIndex(l6b, ">>> actor-cmd1", 0n);
  const i6b = xrtLineIndex(l6b, ">>> actor-dup-clean", 0n);
  const i6c = xrtLineIndex(l6b, ">>> actor-cmd2", 0n);
  return xrtStCheck((
    (r6b[0] === 0n)
      ? (
        al_truthy(xrtHasPassDurLineP(l6b, "actor-dup-clean"))
          ? (al_bool((i6a >= 0n)) && (al_bool((i6b > i6a)) && al_bool((i6c > i6b))))
          : null
      )
      : null
  ), "case6b heterogeneous actor wave", f33);
}

/** Run summary-selftest Cases 7-8 covering invalid CLI flags, empty ALIEN_TEST_JOBS, cap16, and result-list mismatches. */
// local
/** @caps (!io !fs !exec !try) */
function xrtStCliAndAccountingCases(selfExe: unknown, f: unknown): unknown {
  const badCases = [
    cons("-j ''", ["-j", "", "deps"]),
    cons("--jobs ''", ["--jobs", "", "deps"]),
    cons("-j 0", ["-j", "0", "deps"]),
    cons("-j0", ["-j0", "deps"]),
    cons("-j abc", ["-j", "abc", "deps"]),
    cons("-j huge", ["-j", "100000000000000000000", "deps"]),
    cons("--jobs=", ["--jobs=", "deps"]),
    cons("--jobs 10000", ["--jobs", "10000", "deps"]),
    cons("-j missing", ["-j"]),
    cons("--jobs missing", ["--jobs"]),
    cons("--gc-size abc", ["--gc-size", "abc", "deps"]),
    cons("--gc-thresh -1", ["--gc-thresh", "-1", "deps"]),
    cons("--gc-size=65536", ["--gc-size=65536", "deps"])
  ];
  const f35 = xrtStBadCliLoop(selfExe, badCases, f);
  const r7Env = sh.execEnv([cons("ALIEN_TEST_JOBS", "")], [selfExe, "deps"], "");
  const f36 = xrtStCheck(al_bool((al_at(r7Env, 0n) === 2n)), ("case7 empty ALIEN_TEST_JOBS must exit 2 (got " + al_str(al_at(r7Env, 0n)) + ")"), f35);
  const f37 = xrtStCheck((
    al_bool((xrtCap16(34n) === 16n)) &&
    (
      al_bool((xrtCap16(3n) === 3n)) &&
      (al_bool((xrtCap16(0n) === 1n)) && al_bool((xrtCap16(-5n) === 1n)))
    )
  ), "case7 cap16 broken", f36);
  const probeJobs = [xrtCmdJob("expected", "", null, null, null, null)];
  const probeResults = [["wrong", 0n, "", "", 0n]];
  const probeState = xrtNewState(true);
  return xrtStCheck((
    al_bool((head(xrtSummary(xrtRecordShResults(probeState, probeJobs, null))) === 1n)) &&
    (
      al_bool((head(xrtSummary(xrtRecordShResults(probeState, probeJobs, probeResults))) === 1n)) &&
      al_bool((head(xrtSummary(xrtRecordShResults(probeState, null, probeResults))) === 1n))
    )
  ), "case8 missing, mismatched, or extra results must fail", f37);
}

/** Comprehensive regression test of serial/parallel accounting, dup_defs, SIGKILL, LOG_SAVE_PATH, and CLI exit 2. */
/** @caps (!io !fs !exec !actors !try) */
export function xrtCmdSummarySelftest(cfg: unknown): unknown {
  const tdir = sh.mktempDir("alien-sst");
  if ((tdir === null)) {
    print("[FAIL] summary-selftest: failed to create temp dir");
    return 1n;
  } else {
    const selfExe = (cfg.get("self-exe") ?? null);
    const ddRoot = sh.pathJoin(tdir, "dd");
    const ddTools = sh.pathJoin(ddRoot, "tools");
    const ddSrc = sh.pathJoin(ddRoot, "src");
    const f1 = xrtStSerialCases(0n);
    const f2 = xrtStDupDefsCases(ddRoot, ddTools, ddSrc, f1);
    const f3 = xrtStWaveCases(tdir, ddRoot, ddSrc, f2);
    const f4 = xrtStCliAndAccountingCases(selfExe, f3);
    sh.rmRf(tdir);
    if ((f4 === 0n)) {
      print("[PASS] alien-runner summary-selftest (serial+parallel clean/skip/fail/throttle/SIGKILL/CLI accounting)");
      return 0n;
    } else {
      return 1n;
    }
  }
}

/** Standalone entrypoint supporting both build/alien-run invocation and native ELF64 compilation. */
/** @caps (!io !fs !exec !actors !try) */
export function xaCliMain(): unknown {
  const argv = sysArgv();
  const prog = ((argv === null) ? "alien-runner" : head(argv));
  const args = ((argv === null) ? null : tail(argv));
  const gcEqRes = xrtCheckRawGcEq(args);
  if ((!al_truthy(cli.okP(gcEqRes)))) {
    printErr(tail(gcEqRes));
    printErr(xrtUsageText(prog));
    return 2n;
  } else {
    const parsed = cli.parseArgs(args, xrtCliSpecs());
    if ((!al_truthy(cli.okP(parsed)))) {
      printErr(("ERROR: " + tail(parsed)));
      printErr(xrtUsageText(prog));
      return 2n;
    } else {
      const opts = tail(parsed);
      if (al_truthy((opts.get("help") ?? null))) {
        print(xrtUsageText(prog));
        return 0n;
      } else {
        const gcSzRes = xrtValidateGcOpt("--gc-size", (opts.get("gc-size") ?? null));
        const gcThRes = xrtValidateGcOpt("--gc-thresh", (opts.get("gc-thresh") ?? null));
        if ((!al_truthy(cli.okP(gcSzRes)))) {
          printErr(tail(gcSzRes));
          return 2n;
        } else if ((!al_truthy(cli.okP(gcThRes)))) {
          printErr(tail(gcThRes));
          return 2n;
        } else {
          const pos = (opts.get("_pos") ?? null);
          if ((pairp(pos) && (!(tail(pos) === null)))) {
            printErr(("ERROR: unexpected extra argument '" + head(tail(pos)) + "'"));
            printErr(xrtUsageText(prog));
            return 2n;
          } else {
            const cmd = ((pos === null) ? "test" : head(pos));
            if ((!al_truthy(xrtValidCmdP(cmd)))) {
              printErr(("ERROR: unknown command '" + cmd + "'"));
              printErr(xrtUsageText(prog));
              return 2n;
            } else {
              const cfg = xrtBuildConfig(prog);
              const cliJobs = (opts.get("jobs") ?? null);
              const jobsRes = ((!(cliJobs === null)) ? xrtValidateJobs(cliJobs) : (al_truthy((cfg.get("has-env-jobs") ?? null)) ? xrtValidateJobs((cfg.get("env-jobs") ?? null)) : cli.ok(xrtDetectJobsWith((cfg.get("has-omp-env") ?? null)))));
              if ((!al_truthy(cli.okP(jobsRes)))) {
                printErr(tail(jobsRes));
                return 2n;
              } else {
                const jobs = tail(jobsRes);
                if (al_equal(cmd, "web")) {
                  return xrtCmdWeb(cfg, jobs, opts);
                } else if ((al_truthy((opts.get("fast") ?? null)) || al_truthy((opts.get("full") ?? null)))) {
                  printErr("ERROR: --fast and --full are only supported by web");
                  return 2n;
                } else if (al_equal(cmd, "deps")) {
                  return xrtRunDeps((cfg.get("repo") ?? null), (cfg.get("aug-path") ?? null));
                } else if (al_equal(cmd, "summary-selftest")) {
                  return xrtCmdSummarySelftest(cfg);
                } else if (al_equal(cmd, "test")) {
                  return xrtCmdTest(cfg, jobs);
                } else if (al_equal(cmd, "examples")) {
                  return xrtCmdExamples(cfg, jobs);
                } else if (al_equal(cmd, "verify")) {
                  return xrtCmdVerify(cfg);
                } else if (al_equal(cmd, "all")) {
                  return xrtCmdAll(cfg, jobs);
                } else if (al_equal(cmd, "fuzz")) {
                  return xrtCmdFuzz(cfg, jobs);
                } else {
                  printErr(xrtUsageText(prog));
                  return 2n;
                }
              }
            }
          }
        }
      }
    }
  }
}

