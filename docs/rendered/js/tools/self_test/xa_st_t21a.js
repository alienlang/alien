// [Alien pure view (js) | 13 fns, 0 structs | 8 effectful]
// effects: sys-exec=2
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x) => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_or = (a, b) => (al_truthy(a) ? a : b()); // Alien `or`: first non-nil operand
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

/** The `(name newtype-source twin-source)` pairs of the AIR identity gate. */
/** @returns {readonly (readonly string[])[]} */
function xatT21aAirPairs() {
  return [
    [
      "i64",
      "(newtype UserId i64)\n(def- next ((u UserId)) -> UserId (make-userid (fx+ (userid-val u) 1)))\n(def main () (userid-val (next (make-userid 41))))\n",
      "(def- next ((u i64)) -> i64 (fx+ u 1))\n(def main () (next 41))\n"
    ],
    [
      "f64",
      "(newtype Meters f64)\n(def- step ((m Meters) (d f64)) -> Meters (make-meters (f64+ (meters-val m) d)))\n(def main () (meters-val (step (make-meters 1.5) 2.0)))\n",
      "(def- step ((m f64) (d f64)) -> f64 (f64+ m d))\n(def main () (step 1.5 2.0))\n"
    ],
    [
      "f64_let",
      "(newtype Meters f64)\n(def- step ((m Meters) (d f64)) -> Meters\n  (let ((x (make-meters (f64+ (meters-val m) d))))\n    (make-meters (f64+ (meters-val x) 1.0))))\n(def main () (meters-val (step (make-meters 1.5) 2.0)))\n",
      "(def- step ((m f64) (d f64)) -> f64\n  (let ((x (f64+ m d)))\n    (f64+ x 1.0)))\n(def main () (step 1.5 2.0))\n"
    ],
    [
      "str",
      "(newtype Name str)\n(def- greet ((n Name)) -> str (cat \"hi \" (name-val n)))\n(def main () (greet (make-name \"bo\")))\n",
      "(def- greet ((n str)) -> str (cat \"hi \" n))\n(def main () (greet \"bo\"))\n"
    ],
    [
      "vec",
      "(newtype Scores (vec i64))\n(def- second ((s Scores)) -> i64 (vec-ref (scores-val s) 1))\n(def main () (second (make-scores (vec 10 20))))\n",
      "(def- second ((s (vec i64))) -> i64 (vec-ref s 1))\n(def main () (second (vec 10 20)))\n"
    ],
    [
      "struct_raw",
      "(newtype Meters f64)\n(struct Pt (x Meters) (y Meters))\n(def- sum ((p Pt)) -> f64 (f64+ (meters-val (pt-x p)) (meters-val (pt-y p))))\n(def main () (sum (make-pt (make-meters 1.5) (make-meters 2.0))))\n",
      "(struct Pt (x f64) (y f64))\n(def- sum ((p Pt)) -> f64 (f64+ (pt-x p) (pt-y p)))\n(def main () (sum (make-pt 1.5 2.0)))\n"
    ],
    [
      "generic",
      "(newtype (Tagged a) a)\n(def- tg ((s str)) -> (Tagged str) (make-tagged s))\n(def main () (tagged-val (tg \"hi\")))\n",
      "(def- tg ((s str)) -> any s)\n(def main () (tg \"hi\"))\n"
    ],
    [
      "affine",
      "(newtype Buf (!vec i64))\n(def- fill ((b Buf) (x i64)) -> Buf (make-buf (vec-set (buf-val b) 0 x)))\n(def- peek ((b &Buf)) -> i64 (vec-ref (buf-val b) 0))\n(def main () (peek (fill (make-buf (vec-make 3 0)) 5)))\n",
      "(def- fill ((b (!vec i64)) (x i64)) -> (!vec i64) (vec-set b 0 x))\n(def- peek ((b (&vec i64))) -> i64 (vec-ref b 0))\n(def main () (peek (fill (vec-make 3 0) 5)))\n"
    ]
  ];
}

/** AIR-L text of one source file at the given optimization flags, or a `(err . msg)` pair when emission fails. */
// local
/** @param {string} cli @param {string} comp @param {string} path @param {boolean} o2 @caps !exec */
function xatT21aEmit(cli, comp, path, o2) {
  const argv = (
    al_truthy(o2)
      ? [cli, "--compiler", comp, "--file", path, "-O2", "--emit-air-l"]
      : [cli, "--compiler", comp, "--file", path, "--emit-air-l"]
  );
  const res = sysExec(argv, "");
  if ((head(res) === 0n)) {
    return head(tail(res));
  } else {
    return cons(sym("err"), (head(tail(res)) + nth(2n, res)));
  }
}

/** Compares one pair at one optimization level; returns nil on byte-identical AIR-L, else a failure message. */
// local
/** @param {string} cli @param {string} comp @param {string} td @param {readonly string[]} pr @param {boolean} o2 @caps (!fs !exec) */
function xatT21aChkOne(cli, comp, td, pr, o2) {
  const nm = head(pr);
  const pa = xatPutFile(td, ("t21a_air_" + (nm + ".aln")), nth(1n, pr));
  const pb = xatPutFile(td, ("t21a_air_" + (nm + "_twin.aln")), nth(2n, pr));
  const a = xatT21aEmit(cli, comp, pa, o2);
  const b = xatT21aEmit(cli, comp, pb, o2);
  const lbl = ("Phase21 t21a_air_identity_" + (nm + (al_truthy(o2) ? " -O2" : " -O1")));
  if (pairp(a)) {
    return (lbl + (": newtype program failed: " + tail(a)));
  } else if (pairp(b)) {
    return (lbl + (": twin failed: " + tail(b)));
  } else if ((!(al_equal(a, b)))) {
    return (lbl + ": AIR-L differs from the base-type twin");
  } else if ((al_equal(nm, "f64") && (!(al_truthy(xatContains(a, "(func step ((m f64) (d f64)) -> (f64)")))))) {
    return (lbl + ": step lost the unboxed f64 calling convention");
  } else {
    return null;
  }
}

/** Runs the AIR identity gate over every pair at -O1 and -O2; returns nil or the first failure message. */
// local
/** @param {string} cli @param {string} comp @param {string} td @param {readonly (readonly string[])[]} prs @param {readonly unknown[]} acc @caps (!fs !exec) */
function xatT21aAirLoop(cli, comp, td, prs, acc) {
  if ((prs === null)) {
    return xatFirstErr(reverse(acc));
  } else {
    return xatT21aAirLoop(cli, comp, td, tail(prs), cons(
      xatT21aChkOne(cli, comp, td, head(prs), true),
      cons(xatT21aChkOne(cli, comp, td, head(prs), null), acc)
    ));
  }
}

/**
 * Writes one multi-unit project (`(file . text)` pairs plus a manifest naming them in order) under `td/sub` with a
 * fresh 0700 cache directory; returns `(manifest cache out)`.
 */
// local
/** @param {string} td @param {string} sub @param {readonly unknown[]} files @caps (!fs !exec) */
function xatT21aProject(td, sub, files) {
  const dir = xatPathJoin(td, sub);
  const cache = xatPathJoin(dir, "cache");
  const _mk = sysExec(
    ["/bin/sh", "-c", "rm -rf \"$1\" && mkdir -p \"$2\" && chmod 700 \"$1\" \"$2\"", "_", dir, cache],
    ""
  );
  const _w = xatT21aWriteFiles(dir, files);
  const man = xatPutFile(dir, "app.manifest", xatT21aManifestText(files, ""));
  return [man, cache, xatPathJoin(dir, "out_elf")];
}

/** Writes each `(file . text)` pair under `dir`. */
// local
/** @param {string} dir @param {readonly unknown[]} files @caps !fs */
function xatT21aWriteFiles(dir, files) {
  if ((files === null)) {
    return true;
  } else {
    const _p = xatPutFile(dir, head(head(files)), tail(head(files)));
    return xatT21aWriteFiles(dir, tail(files));
  }
}

/** Manifest text naming every file of a project, one per line. */
// local
/** @param {readonly unknown[]} files @param {string} acc @returns {string} */
function xatT21aManifestText(files, acc) {
  if ((files === null)) {
    return acc;
  } else {
    return xatT21aManifestText(tail(files), (acc + (head(head(files)) + "\n")));
  }
}

/** Shared two-unit fixture: a module declaring and exporting a newtype plus a function over it. */
// local
/** @returns {string} */
function xatT21aIdsUnit() {
  return "(module ids (export UserId make-userid userid-val bump)\n  (newtype UserId i64)\n  (def bump ((u UserId)) -> UserId (make-userid (fx+ (userid-val u) 1))))\n";
}

/**
 * Three-unit affine fixture: unit A declares `Buf`, unit B exports a `!Buf` updater, a bare-affine updater and a
 * `&Buf` reader, unit C lends a `Buf` to the reader and then updates it in place.
 */
// local
/** @param {string} main @returns {readonly unknown[]} */
function xatT21aAffineUnits(main) {
  return [
    cons("bufs.aln", "(module bufs (export Buf make-buf buf-val)\n  (newtype Buf (!vec i64)))\n"),
    cons(
      "ops.aln",
      ("(module ops (export fill fill2 peek)\n  (import bufs)\n" + ("  (def fill ((b !Buf) (x i64)) -> Buf (make-buf (vec-set (buf-val b) 0 x)))\n" + ("  (def fill2 ((b Buf) (x i64)) -> Buf (make-buf (vec-set (buf-val b) 1 x)))\n" + "  (def peek ((b &Buf)) -> i64 (vec-ref (buf-val b) 0)))\n")))
    ),
    cons("main.aln", main)
  ];
}

/**
 * Cross-unit newtype builds (Section 7.1): two-unit ok and nominal rejection, a declaration-only unit, and the
 * three-unit affine build with its double-use rejection.
 */
// local
/** @caps (!fs !exec) */
function xatT21aXifRun(cfg, td) {
  const linker = (cfg.get("linker") ?? null);
  const comp = (cfg.get("compiler") ?? null);
  const p1 = xatT21aProject(td, "t21a_xif_two_unit_ok", [
    cons("ids.aln", xatT21aIdsUnit()),
    cons("main.aln", "(import ids)\n(def main () (userid-val (bump (make-userid 41))))\n")
  ]);
  const p2 = xatT21aProject(td, "t21a_xif_two_unit_rej", [
    cons("ids.aln", xatT21aIdsUnit()),
    cons("main.aln", "(import ids)\n(def main () (userid-val (bump 41)))\n")
  ]);
  const p3 = xatT21aProject(td, "t21a_xif_decl_only_unit_ok", [
    cons("uid.aln", "(module uid (export UserId make-userid userid-val)\n  (newtype UserId i64))\n"),
    cons(
      "main.aln",
      "(import uid)\n(def- twice ((u UserId)) -> i64 (fx* 2 (userid-val u)))\n(def main () (twice (make-userid 21)))\n"
    )
  ]);
  const p4 = xatT21aProject(td, "t21a_xif_three_unit_affine_ok", xatT21aAffineUnits("(import bufs)\n(import ops)\n(def- run ((b Buf)) -> i64 (let ((x (peek b))) (+ x (peek (fill2 (fill b 9) 3)))))\n(def main () (run (make-buf (vec-make 3 5))))\n"));
  const p5 = xatT21aProject(td, "t21a_xif_three_unit_affine_rej", xatT21aAffineUnits("(import bufs)\n(import ops)\n(def- bad ((b Buf)) -> i64 (+ (peek (fill b 1)) (peek (fill b 2))))\n(def main () (bad (make-buf (vec-make 3 5))))\n"));
  return xatChecks(
    _ok(
      linker("--manifest", nth(0n, p1), "--out-elf", nth(2n, p1), "--compiler", comp, "--cache-dir", nth(1n, p1), "--workers", "2"),
      ("Built ")(),
      "Phase21 t21a_xif_two_unit_ok build"
    ),
    xatCallOk(nth(2n, p1), "main", "42", "Phase21 t21a_xif_two_unit_ok run"),
    _fail(
      linker("--manifest", nth(0n, p2), "--out-elf", nth(2n, p2), "--compiler", comp, "--cache-dir", nth(1n, p2), "--workers", "2"),
      ("argument to ids/bump expected ids/userid, got i64")(),
      "Phase21 t21a_xif_two_unit nominal rejection"
    ),
    _ok(
      linker("--manifest", nth(0n, p3), "--out-elf", nth(2n, p3), "--compiler", comp, "--cache-dir", nth(1n, p3), "--workers", "2"),
      ("Built ")(),
      "Phase21 t21a_xif_decl_only_unit_ok build"
    ),
    xatCallOk(nth(2n, p3), "main", "42", "Phase21 t21a_xif_decl_only_unit_ok run"),
    _ok(
      linker("--manifest", nth(0n, p4), "--out-elf", nth(2n, p4), "--compiler", comp, "--cache-dir", nth(1n, p4), "--workers", "2"),
      ("Built ")(),
      "Phase21 t21a_xif_three_unit_affine_ok build"
    ),
    xatCallOk(nth(2n, p4), "main", "14", "Phase21 t21a_xif_three_unit_affine_ok run"),
    _fail(
      linker("--manifest", nth(0n, p5), "--out-elf", nth(2n, p5), "--compiler", comp, "--cache-dir", nth(1n, p5), "--workers", "2"),
      ("Uniqueness error")(),
      "Phase21 t21a_xif_three_unit affine double use"
    )
  );
}

/**
 * Flag-dependent newtype checks the regress corpus cannot express: refined constructors under `--check-contracts`,
 * `--strict-types`, the carrier printed by `--macroexpand`, and first-class helpers of a declaration-only unit.
 */
// local
/** @caps (!fs !exec) */
function xatT21aFlagsRun(cfg, td) {
  const cli = (cfg.get("cli") ?? null);
  const comp = (cfg.get("compiler") ?? null);
  const linker = (cfg.get("linker") ?? null);
  const port = xatPutFile(
    td,
    "t21a_refined_contracts.aln",
    "(newtype Port (i64 p (and (>= p 1) (<= p 65535))))\n(def- mk ((n i64)) -> i64 (port-val (make-port n)))\n(def main () (list (mk 80) (mk 0)))\n"
  );
  const strict = xatPutFile(
    td,
    "t21a_strict_types.aln",
    "(newtype UserId i64)\n(newtype (Id a) i64)\n(def- next ((u UserId)) -> UserId (make-userid (fx+ (userid-val u) 1)))\n(def- idv ((x (Id str))) -> i64 (id-val x))\n(def main () -> i64 (fx+ (userid-val (next (make-userid 41))) (idv (make-id 0))))\n"
  );
  const mexp = xatPutFile(td, "t21a_macroexpand.aln", "(newtype Meters f64 len)\n(def main () 0)\n");
  const big = xatPutFile(
    td,
    "t21a_bigint_guard.aln",
    "(newtype UserId i64)\n(def main () (make-userid 999999999999999999999999999999))\n"
  );
  const dir = (cfg.get("dir") ?? null);
  const libd = (al_equal(dir, "src") ? "lib" : xatPathJoin(dir, "../lib"));
  const cimp = xatPutFile(
    td,
    "t21a_compat_import_ok.aln",
    "(import macros)\n(newtype Score i64)\n(def main () (score-val (make-score (when t 42))))\n"
  );
  const cqual = xatPutFile(
    td,
    "t21a_compat_qualified_ok.aln",
    "(import macros :as m)\n(m/newtype Score i64)\n(macros/newtype Rank i64)\n(def main () (m/when t (+ (score-val (make-score 40)) (rank-val (make-rank 2)))))\n"
  );
  const p2 = xatT21aProject(td, "t21a_xif_firstclass_module_helpers", [
    cons("a.aln", "(module ids (export UserId make-userid userid-val) (newtype UserId i64))\n"),
    cons(
      "b.aln",
      "(import ids)\n(def apply1 ((f (fn (i64) UserId)) (x i64)) -> UserId (funcall f x))\n(def main () (userid-val (apply1 make-userid 42)))\n"
    )
  ]);
  const p1 = xatT21aProject(td, "t21a_xif_firstclass_helpers", [
    cons("uid.aln", "(newtype UserId i64)\n"),
    cons(
      "main.aln",
      "(def main () (let ((f make-userid) (g userid-val)) (funcall g (funcall f 42))))\n"
    )
  ]);
  return xatChecks(
    _fail(
      cli("--compiler", comp, "--check-contracts", "--file", port, "--run", "main"),
      ("Contract violation")(),
      "Phase21 t21a_refined_contracts_trap (--check-contracts)"
    ),
    _ok(
      cli("--compiler", comp, "--file", port, "--run", "main"),
      ("(80 0)")(),
      "Phase21 t21a refined constructor without contracts"
    ),
    _ok(
      cli("--compiler", comp, "--strict-types", "--file", strict, "--run", "main"),
      "42"(),
      "Phase21 t21a --strict-types"
    ),
    _ok(
      cli("--compiler", comp, "--lib-dir", libd, "--file", cimp, "--run", "main"),
      "42"(),
      "Phase21 t21a_compat_import_ok"
    ),
    _ok(
      cli("--compiler", comp, "--lib-dir", libd, "-O2", "--file", cqual, "--run", "main"),
      "42"(),
      "Phase21 t21a_compat_qualified_ok"
    ),
    _ok(
      cli("--compiler", comp, "--file", mexp, "--macroexpand"),
      ("(struct meters (len (__xa_ntbase f64)))")(),
      "Phase21 t21a --macroexpand prints the carrier"
    ),
    _ok(
      linker("--manifest", nth(0n, p1), "--out-elf", nth(2n, p1), "--compiler", comp, "--cache-dir", nth(1n, p1), "--workers", "2"),
      ("Built ")(),
      "Phase21 t21a first-class helpers of a declaration-only unit build"
    ),
    xatCallOk(
      nth(2n, p1),
      "main",
      "42",
      "Phase21 t21a first-class helpers of a declaration-only unit run"
    ),
    _ok(
      linker("--manifest", nth(0n, p2), "--out-elf", nth(2n, p2), "--compiler", comp, "--cache-dir", nth(1n, p2), "--workers", "2"),
      ("Built ")(),
      "Phase21 t21a first-class exported module helpers build"
    ),
    xatCallOk(nth(2n, p2), "main", "42", "Phase21 t21a first-class exported module helpers run"),
    _fail(
      cli("--compiler", comp, "--no-typecheck", "--file", big, "--run", "main"),
      ("Runtime type error")(),
      "Phase21 t21a BigInt literal keeps the i64 guard (--no-typecheck)"
    ),
    _exact(
      comp("--call", "xa-nte-valid-meta-p", "--args", "((__xa_newtype_meta \"evil\" 0 () (__xa_ntwrap evil 1) \"val\" nil))"),
      "nil",
      "Phase21 t21a compiler rejects an XIF newtype record with an internal base"
    ),
    _exact(
      comp("--call", "xa-nte-valid-meta-p", "--args", "((__xa_newtype_meta \"Upper\" 0 () i64 \"val\" nil))"),
      "nil",
      "Phase21 t21a compiler rejects an XIF newtype record with an uppercase name"
    ),
    _fail(
      comp("--call", "xa-xao-unpack-extforms", "--args", "((nil ((xif-unit 0 t) (xif-meta (__xa_xif_feat \"t21\")) (xif-meta (__xa_newtype_meta \"userid\" 0 () i64 \"val\" nil)) (xif-unit 1 nil) (xif-meta (__xa_struct_meta \"holder\" 1 (1) 0 (userid) nil)))))"),
      ("without the t21 marker")(),
      "Phase21 t21a unmarked struct record over a newtype"
    )
  );
}

/**
 * Phase 21 entry of Wave-T21 Pillar A: the zero-cost AIR identity gate, the cross-unit newtype builds and the
 * flag-dependent checks.
 */
/** @caps (!fs !exec) */
function xatT21aRun(cfg, td) {
  return al_or(
    xatT21aAirLoop((cfg.get("cli") ?? null), (cfg.get("compiler") ?? null), td, xatT21aAirPairs(), null),
    () => al_or(xatT21aXifRun(cfg, td), () => xatT21aFlagsRun(cfg, td))
  );
}

/**
 * Phase 0 Wave-T21 source guard: compiler modules stay Stage-0 compliant, so no top-level form of the assembled
 * compiler may be a `newtype` declaration (Stage-0 rejects a reached one); returns nil or a diagnostic.
 */
function xatPhase0T21aGuard(forms) {
  if ((forms === null)) {
    return null;
  } else if ((pairp(head(forms)) &&
    symbolp(head(head(forms))) &&
    (!(head(head(forms)) === null)) &&
    al_equal(stringDowncase(al_str(head(head(forms)))), "newtype"))) {
    return "compiler modules may not use Wave-T21 forms: a (newtype ...) declaration was found";
  } else {
    return xatPhase0T21aGuard(tail(forms));
  }
}

