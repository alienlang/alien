// [Alien pure view (rust) | 13 fns, 0 structs | 8 effectful]
// effects: sys-exec=2
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_map_fold(fn, init, m): unordered entry fold; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
pub trait AlienTruthy { fn is_alien_truthy(&self) -> bool; } // nil is the only false value
impl AlienTruthy for bool { fn is_alien_truthy(&self) -> bool { *self } }
impl<T> AlienTruthy for Option<T> { fn is_alien_truthy(&self) -> bool { self.is_some() } } // nil is spelled None
impl<T> AlienTruthy for Vec<T> { fn is_alien_truthy(&self) -> bool { true } } // an empty vec is true in Alien
impl<T> AlienTruthy for [T] { fn is_alien_truthy(&self) -> bool { true } }
impl<T: AlienTruthy + ?Sized> AlienTruthy for &T { fn is_alien_truthy(&self) -> bool { (**self).is_alien_truthy() } }
macro_rules! alien_truthy_always { ($($t:ty),+) => { $(impl AlienTruthy for $t { fn is_alien_truthy(&self) -> bool { true } })+ }; }
alien_truthy_always!(i8, i16, i32, i64, i128, isize, u8, u16, u32, u64, u128, usize, f32, f64, char, str, String);
fn al_truthy<T: AlienTruthy + ?Sized>(x: &T) -> bool { x.is_alien_truthy() }
fn al_or<T: AlienTruthy>(a: T, b: impl FnOnce() -> T) -> T { if a.is_alien_truthy() { a } else { b() } } // first non-nil operand

/// The `(name newtype-source twin-source)` pairs of the AIR identity gate.
pub fn xat_t21a_air_pairs() -> Vec<Vec<String>> {
    vec![
        vec![
            "i64",
            "(newtype UserId i64)\n(def- next ((u UserId)) -> UserId (make-userid (fx+ (userid-val u) 1)))\n(def main () (userid-val (next (make-userid 41))))\n",
            "(def- next ((u i64)) -> i64 (fx+ u 1))\n(def main () (next 41))\n"
        ],
        vec![
            "f64",
            "(newtype Meters f64)\n(def- step ((m Meters) (d f64)) -> Meters (make-meters (f64+ (meters-val m) d)))\n(def main () (meters-val (step (make-meters 1.5) 2.0)))\n",
            "(def- step ((m f64) (d f64)) -> f64 (f64+ m d))\n(def main () (step 1.5 2.0))\n"
        ],
        vec![
            "f64_let",
            "(newtype Meters f64)\n(def- step ((m Meters) (d f64)) -> Meters\n  (let ((x (make-meters (f64+ (meters-val m) d))))\n    (make-meters (f64+ (meters-val x) 1.0))))\n(def main () (meters-val (step (make-meters 1.5) 2.0)))\n",
            "(def- step ((m f64) (d f64)) -> f64\n  (let ((x (f64+ m d)))\n    (f64+ x 1.0)))\n(def main () (step 1.5 2.0))\n"
        ],
        vec![
            "str",
            "(newtype Name str)\n(def- greet ((n Name)) -> str (cat \"hi \" (name-val n)))\n(def main () (greet (make-name \"bo\")))\n",
            "(def- greet ((n str)) -> str (cat \"hi \" n))\n(def main () (greet \"bo\"))\n"
        ],
        vec![
            "vec",
            "(newtype Scores (vec i64))\n(def- second ((s Scores)) -> i64 (vec-ref (scores-val s) 1))\n(def main () (second (make-scores (vec 10 20))))\n",
            "(def- second ((s (vec i64))) -> i64 (vec-ref s 1))\n(def main () (second (vec 10 20)))\n"
        ],
        vec![
            "struct_raw",
            "(newtype Meters f64)\n(struct Pt (x Meters) (y Meters))\n(def- sum ((p Pt)) -> f64 (f64+ (meters-val (pt-x p)) (meters-val (pt-y p))))\n(def main () (sum (make-pt (make-meters 1.5) (make-meters 2.0))))\n",
            "(struct Pt (x f64) (y f64))\n(def- sum ((p Pt)) -> f64 (f64+ (pt-x p) (pt-y p)))\n(def main () (sum (make-pt 1.5 2.0)))\n"
        ],
        vec![
            "generic",
            "(newtype (Tagged a) a)\n(def- tg ((s str)) -> (Tagged str) (make-tagged s))\n(def main () (tagged-val (tg \"hi\")))\n",
            "(def- tg ((s str)) -> any s)\n(def main () (tg \"hi\"))\n"
        ],
        vec![
            "affine",
            "(newtype Buf (!vec i64))\n(def- fill ((b Buf) (x i64)) -> Buf (make-buf (vec-set (buf-val b) 0 x)))\n(def- peek ((b &Buf)) -> i64 (vec-ref (buf-val b) 0))\n(def main () (peek (fill (make-buf (vec-make 3 0)) 5)))\n",
            "(def- fill ((b (!vec i64)) (x i64)) -> (!vec i64) (vec-set b 0 x))\n(def- peek ((b (&vec i64))) -> i64 (vec-ref b 0))\n(def main () (peek (fill (vec-make 3 0) 5)))\n"
        ]
    ]
}

/// AIR-L text of one source file at the given optimization flags, or a `(err . msg)` pair when emission fails.
// local
// !caps: !exec
fn xat_t21a_emit(cli: String, comp: String, path: String, o2: bool) -> Val {
    let argv = if al_truthy(&(o2)) {
        vec![cli, "--compiler", comp, "--file", path, "-O2", "--emit-air-l"]
    } else {
        vec![cli, "--compiler", comp, "--file", path, "--emit-air-l"]
    };
    let res = sys_exec(argv, "");
    if (head(res) == 0) {
        head(tail(res))
    } else {
        cons(sym("err"), concat(head(tail(res)), nth(2, res)))
    }
}

/// Compares one pair at one optimization level; returns nil on byte-identical AIR-L, else a failure message.
// local
// !caps: (!fs !exec)
fn xat_t21a_chk_one(cli: String, comp: String, td: String, pr: Vec<String>, o2: bool) -> Val {
    let nm = head(pr);
    let pa = xat_put_file(td, concat("t21a_air_", concat(nm, ".aln")), nth(1, pr));
    let pb = xat_put_file(td, concat("t21a_air_", concat(nm, "_twin.aln")), nth(2, pr));
    let a = xat_t21a_emit(cli, comp, pa, o2);
    let b = xat_t21a_emit(cli, comp, pb, o2);
    let lbl = concat("Phase21 t21a_air_identity_", concat(nm, (if al_truthy(&(o2)) { " -O2" } else { " -O1" })));
    if pairp(a) {
        concat(lbl, concat(": newtype program failed: ", tail(a)))
    } else if pairp(b) {
        concat(lbl, concat(": twin failed: ", tail(b)))
    } else if (!(a == b)) {
        concat(lbl, ": AIR-L differs from the base-type twin")
    } else if ((nm == "f64") && (!(al_truthy(&(xat_contains(a, "(func step ((m f64) (d f64)) -> (f64)")))))) {
        concat(lbl, ": step lost the unboxed f64 calling convention")
    } else {
        None
    }
}

/// Runs the AIR identity gate over every pair at -O1 and -O2; returns nil or the first failure message.
// local
// !caps: (!fs !exec)
fn xat_t21a_air_loop(cli: String, comp: String, td: String, prs: Vec<Vec<String>>, acc: Vec<Val>) -> Val {
    if prs.is_none() {
        xat_first_err(reverse(acc))
    } else {
        xat_t21a_air_loop(cli, comp, td, tail(prs), cons(
            xat_t21a_chk_one(cli, comp, td, head(prs), true),
            cons(xat_t21a_chk_one(cli, comp, td, head(prs), None), acc)
        ))
    }
}

/// Writes one multi-unit project (`(file . text)` pairs plus a manifest naming them in order) under `td/sub` with a
/// fresh 0700 cache directory; returns `(manifest cache out)`.
// local
// !caps: (!fs !exec)
fn xat_t21a_project(td: String, sub: String, files: Vec<Val>) -> Val {
    let dir = xat_path_join(td, sub);
    let cache = xat_path_join(dir, "cache");
    let _mk = sys_exec(
        vec![
            "/bin/sh",
            "-c",
            "rm -rf \"$1\" && mkdir -p \"$2\" && chmod 700 \"$1\" \"$2\"",
            "_",
            dir,
            cache
        ],
        ""
    );
    let _w = xat_t21a_write_files(dir, files);
    let man = xat_put_file(dir, "app.manifest", xat_t21a_manifest_text(files, ""));
    vec![man, cache, xat_path_join(dir, "out_elf")]
}

/// Writes each `(file . text)` pair under `dir`.
// local
// !caps: !fs
fn xat_t21a_write_files(dir: String, files: Vec<Val>) -> Val {
    if files.is_none() {
        true
    } else {
        let _p = xat_put_file(dir, head(head(files)), tail(head(files)));
        xat_t21a_write_files(dir, tail(files))
    }
}

/// Manifest text naming every file of a project, one per line.
// local
fn xat_t21a_manifest_text(files: Vec<Val>, acc: String) -> String {
    if files.is_none() {
        acc
    } else {
        xat_t21a_manifest_text(tail(files), concat(acc, concat(head(head(files)), "\n")))
    }
}

/// Shared two-unit fixture: a module declaring and exporting a newtype plus a function over it.
// local
fn xat_t21a_ids_unit() -> String {
    "(module ids (export UserId make-userid userid-val bump)\n  (newtype UserId i64)\n  (def bump ((u UserId)) -> UserId (make-userid (fx+ (userid-val u) 1))))\n"
}

/// Three-unit affine fixture: unit A declares `Buf`, unit B exports a `!Buf` updater, a bare-affine updater and a
/// `&Buf` reader, unit C lends a `Buf` to the reader and then updates it in place.
// local
fn xat_t21a_affine_units(main: String) -> Vec<Val> {
    vec![
        cons("bufs.aln", "(module bufs (export Buf make-buf buf-val)\n  (newtype Buf (!vec i64)))\n"),
        cons(
            "ops.aln",
            concat("(module ops (export fill fill2 peek)\n  (import bufs)\n", concat("  (def fill ((b !Buf) (x i64)) -> Buf (make-buf (vec-set (buf-val b) 0 x)))\n", concat("  (def fill2 ((b Buf) (x i64)) -> Buf (make-buf (vec-set (buf-val b) 1 x)))\n", "  (def peek ((b &Buf)) -> i64 (vec-ref (buf-val b) 0)))\n")))
        ),
        cons("main.aln", main)
    ]
}

/// Cross-unit newtype builds (Section 7.1): two-unit ok and nominal rejection, a declaration-only unit, and the
/// three-unit affine build with its double-use rejection.
// local
// !caps: (!fs !exec)
fn xat_t21a_xif_run(cfg: Val, td: Val) -> Val {
    let linker = cfg.get("linker");
    let comp = cfg.get("compiler");
    let p1 = xat_t21a_project(td, "t21a_xif_two_unit_ok", vec![
        cons("ids.aln", xat_t21a_ids_unit()),
        cons("main.aln", "(import ids)\n(def main () (userid-val (bump (make-userid 41))))\n")
    ]);
    let p2 = xat_t21a_project(td, "t21a_xif_two_unit_rej", vec![
        cons("ids.aln", xat_t21a_ids_unit()),
        cons("main.aln", "(import ids)\n(def main () (userid-val (bump 41)))\n")
    ]);
    let p3 = xat_t21a_project(td, "t21a_xif_decl_only_unit_ok", vec![
        cons("uid.aln", "(module uid (export UserId make-userid userid-val)\n  (newtype UserId i64))\n"),
        cons(
            "main.aln",
            "(import uid)\n(def- twice ((u UserId)) -> i64 (fx* 2 (userid-val u)))\n(def main () (twice (make-userid 21)))\n"
        )
    ]);
    let p4 = xat_t21a_project(td, "t21a_xif_three_unit_affine_ok", xat_t21a_affine_units("(import bufs)\n(import ops)\n(def- run ((b Buf)) -> i64 (let ((x (peek b))) (+ x (peek (fill2 (fill b 9) 3)))))\n(def main () (run (make-buf (vec-make 3 5))))\n"));
    let p5 = xat_t21a_project(td, "t21a_xif_three_unit_affine_rej", xat_t21a_affine_units("(import bufs)\n(import ops)\n(def- bad ((b Buf)) -> i64 (+ (peek (fill b 1)) (peek (fill b 2))))\n(def main () (bad (make-buf (vec-make 3 5))))\n"));
    xat_checks(
        _ok(
            linker("--manifest", nth(0, p1), "--out-elf", nth(2, p1), "--compiler", comp, "--cache-dir", nth(1, p1), "--workers", "2"),
            ("Built ")(),
            "Phase21 t21a_xif_two_unit_ok build"
        ),
        xat_call_ok(nth(2, p1), "main", "42", "Phase21 t21a_xif_two_unit_ok run"),
        _fail(
            linker("--manifest", nth(0, p2), "--out-elf", nth(2, p2), "--compiler", comp, "--cache-dir", nth(1, p2), "--workers", "2"),
            ("argument to ids/bump expected ids/userid, got i64")(),
            "Phase21 t21a_xif_two_unit nominal rejection"
        ),
        _ok(
            linker("--manifest", nth(0, p3), "--out-elf", nth(2, p3), "--compiler", comp, "--cache-dir", nth(1, p3), "--workers", "2"),
            ("Built ")(),
            "Phase21 t21a_xif_decl_only_unit_ok build"
        ),
        xat_call_ok(nth(2, p3), "main", "42", "Phase21 t21a_xif_decl_only_unit_ok run"),
        _ok(
            linker("--manifest", nth(0, p4), "--out-elf", nth(2, p4), "--compiler", comp, "--cache-dir", nth(1, p4), "--workers", "2"),
            ("Built ")(),
            "Phase21 t21a_xif_three_unit_affine_ok build"
        ),
        xat_call_ok(nth(2, p4), "main", "14", "Phase21 t21a_xif_three_unit_affine_ok run"),
        _fail(
            linker("--manifest", nth(0, p5), "--out-elf", nth(2, p5), "--compiler", comp, "--cache-dir", nth(1, p5), "--workers", "2"),
            ("Uniqueness error")(),
            "Phase21 t21a_xif_three_unit affine double use"
        )
    )
}

/// Flag-dependent newtype checks the regress corpus cannot express: refined constructors under `--check-contracts`,
/// `--strict-types`, the carrier printed by `--macroexpand`, and first-class helpers of a declaration-only unit.
// local
// !caps: (!fs !exec)
fn xat_t21a_flags_run(cfg: Val, td: Val) -> Val {
    let cli = cfg.get("cli");
    let comp = cfg.get("compiler");
    let linker = cfg.get("linker");
    let port = xat_put_file(
        td,
        "t21a_refined_contracts.aln",
        "(newtype Port (i64 p (and (>= p 1) (<= p 65535))))\n(def- mk ((n i64)) -> i64 (port-val (make-port n)))\n(def main () (list (mk 80) (mk 0)))\n"
    );
    let strict = xat_put_file(
        td,
        "t21a_strict_types.aln",
        "(newtype UserId i64)\n(newtype (Id a) i64)\n(def- next ((u UserId)) -> UserId (make-userid (fx+ (userid-val u) 1)))\n(def- idv ((x (Id str))) -> i64 (id-val x))\n(def main () -> i64 (fx+ (userid-val (next (make-userid 41))) (idv (make-id 0))))\n"
    );
    let mexp = xat_put_file(td, "t21a_macroexpand.aln", "(newtype Meters f64 len)\n(def main () 0)\n");
    let big = xat_put_file(
        td,
        "t21a_bigint_guard.aln",
        "(newtype UserId i64)\n(def main () (make-userid 999999999999999999999999999999))\n"
    );
    let dir = cfg.get("dir");
    let libd = (if (dir == "src") { "lib" } else { xat_path_join(dir, "../lib") });
    let cimp = xat_put_file(
        td,
        "t21a_compat_import_ok.aln",
        "(import macros)\n(newtype Score i64)\n(def main () (score-val (make-score (when t 42))))\n"
    );
    let cqual = xat_put_file(
        td,
        "t21a_compat_qualified_ok.aln",
        "(import macros :as m)\n(m/newtype Score i64)\n(macros/newtype Rank i64)\n(def main () (m/when t (+ (score-val (make-score 40)) (rank-val (make-rank 2)))))\n"
    );
    let p2 = xat_t21a_project(td, "t21a_xif_firstclass_module_helpers", vec![
        cons("a.aln", "(module ids (export UserId make-userid userid-val) (newtype UserId i64))\n"),
        cons(
            "b.aln",
            "(import ids)\n(def apply1 ((f (fn (i64) UserId)) (x i64)) -> UserId (funcall f x))\n(def main () (userid-val (apply1 make-userid 42)))\n"
        )
    ]);
    let p1 = xat_t21a_project(td, "t21a_xif_firstclass_helpers", vec![
        cons("uid.aln", "(newtype UserId i64)\n"),
        cons(
            "main.aln",
            "(def main () (let ((f make-userid) (g userid-val)) (funcall g (funcall f 42))))\n"
        )
    ]);
    xat_checks(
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
            linker("--manifest", nth(0, p1), "--out-elf", nth(2, p1), "--compiler", comp, "--cache-dir", nth(1, p1), "--workers", "2"),
            ("Built ")(),
            "Phase21 t21a first-class helpers of a declaration-only unit build"
        ),
        xat_call_ok(
            nth(2, p1),
            "main",
            "42",
            "Phase21 t21a first-class helpers of a declaration-only unit run"
        ),
        _ok(
            linker("--manifest", nth(0, p2), "--out-elf", nth(2, p2), "--compiler", comp, "--cache-dir", nth(1, p2), "--workers", "2"),
            ("Built ")(),
            "Phase21 t21a first-class exported module helpers build"
        ),
        xat_call_ok(nth(2, p2), "main", "42", "Phase21 t21a first-class exported module helpers run"),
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
    )
}

/// Phase 21 entry of Wave-T21 Pillar A: the zero-cost AIR identity gate, the cross-unit newtype builds and the
/// flag-dependent checks.
// !caps: (!fs !exec)
pub fn xat_t21a_run(cfg: Val, td: Val) -> Val {
    al_or(
        xat_t21a_air_loop(cfg.get("cli"), cfg.get("compiler"), td, xat_t21a_air_pairs(), None),
        || al_or(xat_t21a_xif_run(cfg, td), || xat_t21a_flags_run(cfg, td))
    )
}

/// Phase 0 Wave-T21 source guard: compiler modules stay Stage-0 compliant, so no top-level form of the assembled
/// compiler may be a `newtype` declaration (Stage-0 rejects a reached one); returns nil or a diagnostic.
pub fn xat_phase0_t21a_guard(forms: Val) -> Val {
    if forms.is_none() {
        None
    } else if (pairp(head(forms)) &&
        symbolp(head(head(forms))) &&
        (!head(head(forms)).is_none()) &&
        (string_downcase(head(head(forms)).to_string()) == "newtype")) {
        "compiler modules may not use Wave-T21 forms: a (newtype ...) declaration was found"
    } else {
        xat_phase0_t21a_guard(tail(forms))
    }
}

