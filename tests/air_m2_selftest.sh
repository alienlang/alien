#!/bin/sh
# air_m2_selftest.sh -- End-to-end AIR Milestone 2 gate:
#   1. Backend x86-64 codegen unit self-test (xa-be-x64-selftest).
#   2. CLI --emit-air & --emit-air-l: emit, parse, verify (xa-air-verify-str),
#      and evaluate identically in alien-air-eval vs native ELF.
#   3. 16-program Differential Suite (--backend elf vs --backend air):
#      exact stdout + exit-code parity across fixnum/BigInt, GC stress (--gc-size 65536),
#      vecs/strs/maps, deep self/mutual/closure TCO, 10-arg calls/tailcalls,
#      2/4/6-value MV, with-arena + GC, local/cross-fn/arena catch-return,
#      cond/case/and/or/->>/Lisp-1 shadow, floats/quotes, typed guards + xa-try,
#      --call/--args + embedded stdlib, --caps enforcement, and top-level init + --shake.
# Usage: sh tests/air_m2_selftest.sh [work-dir]
set -eu

COMP="${COMPILER:-build/alien-compiler}"
ALIEN="${ALIEN:-build/alien}"
EVAL="${AIR_EVAL:-build/alien-air-eval}"
OWN_W=0
if [ -n "${1:-}" ]; then
  W="$1"
  mkdir -p -- "$W"
else
  W=$(mktemp -d "${TMPDIR:-/tmp}/air-m2-selftest.XXXXXX")
  OWN_W=1
fi
cleanup() { [ "$OWN_W" = 1 ] && rm -rf -- "$W" || true; }
trap cleanup EXIT
trap 'exit 1' HUP INT TERM

sh tests/alien_s_gen_lowered.sh --assembled >/dev/null || {
  echo "FAIL: src/xa_compiler_all.aln is stale (run make assemble)"
  exit 1
}
case "$W" in *\"*|*\\*) echo "FAIL: temp dir '$W' contains quote or backslash" >&2; exit 1 ;; esac
[ -x "$COMP" ] || { echo "FAIL: missing $COMP (run make compiler)"; exit 1; }
[ -x "$ALIEN" ] || { echo "FAIL: missing $ALIEN (run make tools)"; exit 1; }
[ -x "$EVAL" ] || { echo "FAIL: missing $EVAL (run make tools)"; exit 1; }

# 1. Backend x86-64 selftest
be_rc=0
be_out=$("$COMP" --call xa-be-x64-selftest 2>&1) || be_rc=$?
case "$be_out" in
  t|"(t "*) ;;
  *)
    echo "FAIL: xa-be-x64-selftest (rc=$be_rc): $be_out"
    exit 1
    ;;
esac
if [ "$be_rc" != 0 ]; then
  echo "FAIL: xa-be-x64-selftest (rc=$be_rc): $be_out"
  exit 1
fi

# 2. --emit-air and --emit-air-l verification + alien-air-eval parity
cat > "$W/emit_test.aln" <<'EOF'
(def add2 ((x i64) (y i64)) -> i64 (fx+ x y))
(def fact (n acc) (if (<= n 1) acc (fact (- n 1) (* acc n))))
(def run ()
  (let ((xs (list (add2 20 22) (fact 12 1))))
    (fx+ (car xs) (car (cdr xs)))))
(fx+ 1 2)
EOF

"$ALIEN" --compiler "$COMP" --emit-air --shake --file "$W/emit_test.aln" --out "$W/emit_h.air" >/dev/null
"$ALIEN" --compiler "$COMP" --emit-air-l --shake --file "$W/emit_test.aln" --out "$W/emit_l.air" >/dev/null
"$ALIEN" --compiler "$COMP" --emit-air --shake --file "$W/emit_test.aln" > "$W/emit_h_stdout.air"
cmp -s "$W/emit_h.air" "$W/emit_h_stdout.air" || {
  echo "FAIL: --emit-air stdout vs --out mismatch"
  exit 1
}

vh_out=$("$COMP" --call xa-air-verify-str --file-arg "$W/emit_h.air")
vl_out=$("$COMP" --call xa-air-verify-str --file-arg "$W/emit_l.air")
if [ "$vh_out" != "(t nil)" ]; then
  echo "FAIL: --emit-air verification failed: $vh_out"
  exit 1
fi
if [ "$vl_out" != "(t nil)" ]; then
  echo "FAIL: --emit-air-l verification failed: $vl_out"
  exit 1
fi

"$ALIEN" --compiler "$COMP" --backend elf --file "$W/emit_test.aln" --out-elf "$W/emit_nat.elf" >/dev/null
"$ALIEN" --compiler "$COMP" --backend air --file "$W/emit_test.aln" --out-elf "$W/emit_air.elf" >/dev/null
nat_emit=$("$W/emit_nat.elf" --call run)
air_emit=$("$W/emit_air.elf" --call run)
ev_h=$("$EVAL" --check-facts --file "$W/emit_h.air" --call run)
ev_l=$("$EVAL" --check-facts --file "$W/emit_l.air" --call run)
if [ "$nat_emit" != "$air_emit" ] || [ "$nat_emit" != "$ev_h" ] || [ "$nat_emit" != "$ev_l" ]; then
  echo "FAIL: emit-air 4-way mismatch: nat=$nat_emit air=$air_emit air-h=$ev_h air-l=$ev_l"
  exit 1
fi

# 3. Differential compile & run suite (--backend elf vs --backend air)
PASS_CNT=0

diff_air() {
  name="$1"
  src="$2"
  call_fn="${3:-run}"
  args_sexp="${4:-}"
  run_gc="${5:-}"
  comp_flags="${6:-}"
  printf '%s\n' "$src" > "$W/$name.aln"
  # shellcheck disable=SC2086
  "$ALIEN" --compiler "$COMP" --backend elf $comp_flags --file "$W/$name.aln" --out-elf "$W/$name.elf" >/dev/null
  # shellcheck disable=SC2086
  "$ALIEN" --compiler "$COMP" --backend air $comp_flags --file "$W/$name.aln" --out-elf "$W/$name.air.elf" >/dev/null

  set -- "$W/$name.elf" --call "$call_fn"
  if [ -n "$args_sexp" ]; then set -- "$@" --args "$args_sexp"; fi
  if [ -n "$run_gc" ]; then set -- "$@" --gc-size "$run_gc"; fi
  elf_rc=0
  "$@" > "$W/$name.elf.out" 2>"$W/$name.elf.err" || elf_rc=$?

  set -- "$W/$name.air.elf" --call "$call_fn"
  if [ -n "$args_sexp" ]; then set -- "$@" --args "$args_sexp"; fi
  if [ -n "$run_gc" ]; then set -- "$@" --gc-size "$run_gc"; fi
  air_rc=0
  "$@" > "$W/$name.air.out" 2>"$W/$name.air.err" || air_rc=$?

  if [ "$elf_rc" != "$air_rc" ]; then
    echo "FAIL: $name exit code mismatch (elf=$elf_rc air=$air_rc)"
    echo "  elf err: $(cat -- "$W/$name.elf.err")"
    echo "  air err: $(cat -- "$W/$name.air.err")"
    exit 1
  fi
  if ! cmp -s "$W/$name.elf.out" "$W/$name.air.out"; then
    echo "FAIL: $name stdout mismatch:"
    echo "  elf: $(cat -- "$W/$name.elf.out")"
    echo "  air: $(cat -- "$W/$name.air.out")"
    exit 1
  fi
  PASS_CNT=$((PASS_CNT + 1))
}

# Test 1: arith_fx_bigint
diff_air "arith_fx_bigint" '
(def fact (n acc)
  (if (<= n 1) acc (fact (- n 1) (* acc n))))
(def run ()
  (let* ((big1 (* 1000000000000 1000000000000))
         (big2 (+ big1 12345))
         (big3 (* 1000000000000 1000000000001)))
    (list
      (fx+ 1152921504606846975 1)
      (fx- -1152921504606846976 1)
      (fx/ -7 2)
      (fxmod -7 2)
      (fx/ 7 -2)
      (fxmod 7 -2)
      (fxshl 3 4)
      (fxshr -16 2)
      (fxshr -7 1)
      (fact 25 1)
      big2
      (/ big2 1000000000000)
      (mod big2 1000000000000)
      (< big1 big3)
      (= big1 (* 1000000000000 1000000000000)))))'

# Test 2: lists_gc_stress (--gc-size 65536)
diff_air "lists_gc_stress" '
(def build-list (n acc)
  (if (fx<= n 0) acc (build-list (fx- n 1) (cons n acc))))
(def sum-list (xs acc)
  (if (pairp xs) (sum-list (cdr xs) (+ acc (car xs))) acc))
(def run ()
  (let ((xs (build-list 10000 nil)))
    (sum-list xs 0)))' "run" "" "65536"

# Test 3: vecs_strs_maps
diff_air "vecs_strs_maps" '
(def run ()
  (let* ((v0 (vec 10 20 30))
         (v1 (vec-set v0 1 99))
         (v2 (put v1 2 77))
         (s (cat "al" "ien"))
         (m0 (make-map))
         (m1 (map-put (map-put m0 (quote a) 1) (quote b) 2))
         (m2 (put m1 (quote c) 3)))
    (list
      (vec-len v2) (len v2)
      (vec-ref v0 1) (vec-ref v1 1) (at v2 2)
      (string-length s) (len s) (char-code-at s 0) (at s 4)
      (map-get m2 (quote a)) (map-get m2 (quote b)) (get m2 (quote c))
      (len m2))))'

# Test 4: self_tco_deep (200,000 iterations)
diff_air "self_tco_deep" '
(def sum-to (n acc)
  (if (fx<= n 0) acc (sum-to (fx- n 1) (+ acc n))))
(def run () (sum-to 200000 0))'

# Test 5: mutual_tco_deep (100,000 iterations)
diff_air "mutual_tco_deep" '
(def my-even (n) (if (fx= n 0) t (my-odd (fx- n 1))))
(def my-odd (n) (if (fx= n 0) nil (my-even (fx- n 1))))
(def run () (list (my-even 100000) (my-odd 100000) (my-odd 99999)))'

# Test 6: closures_hof (first-class fn refs, funcall, apply, my-map, my-fold, 50k tailcall.clo)
diff_air "closures_hof" '
(def inc (x) (fx+ x 1))
(def add2 (x y) (fx+ x y))
(def my-map (f xs acc) !dyn
  (if (null xs) (reverse acc) (my-map f (cdr xs) (cons (funcall f (car xs)) acc))))
(def my-fold (f acc xs) !dyn
  (if (null xs) acc (my-fold f (funcall f acc (car xs)) (cdr xs))))
(def clo-step (self n acc) !dyn
  (if (fx<= n 0) acc (funcall self self (fx- n 1) (+ acc n))))
(def run () !dyn
  (let* ((f inc)
         (xs (list 1 2 3 4 5))
         (ys (my-map f xs nil))
         (s1 (my-fold add2 0 ys))
         (s2 (apply add2 (list 100 23)))
         (s3 (clo-step clo-step 50000 0)))
    (list ys s1 s2 s3)))'

# Test 7: extra_args_10 (10-arg normal call + mutual 10-arg tailcall)
diff_air "extra_args_10" '
(def sum10 (a0 a1 a2 a3 a4 a5 a6 a7 a8 a9)
  (+ a0 a1 a2 a3 a4 a5 a6 a7 a8 a9))
(def tc10-a (n a1 a2 a3 a4 a5 a6 a7 a8 acc)
  (if (fx<= n 0)
    (list acc a1 a5 a8)
    (tc10-b (fx- n 1) a2 a3 a4 a5 a6 a7 a8 a1 (+ acc a1 a8))))
(def tc10-b (n a1 a2 a3 a4 a5 a6 a7 a8 acc)
  (if (fx<= n 0)
    (list acc a1 a5 a8)
    (tc10-a (fx- n 1) a2 a3 a4 a5 a6 a7 a8 a1 (+ acc a2 a8))))
(def run ()
  (list
    (sum10 1 2 3 4 5 6 7 8 9 10)
    (tc10-a 5000 1 2 3 4 5 6 7 8 0)))'

# Test 8: mv_values_2_4_6 (2, 4, 6 values + single-value callee padding with nil)
diff_air "mv_values_2_4_6" '
(def mv2 (x) (values x (fx+ x 1)))
(def mv4 (x) (values x (fx+ x 1) (fx+ x 2) (fx+ x 3)))
(def mv6 (x) (values x (fx+ x 1) (fx+ x 2) (fx+ x 3) (fx+ x 4) (fx+ x 5)))
(def one-val (x) (fx* x 2))
(def run ()
  (mv-let (a b) (mv2 10)
    (bind (c d e f) (mv4 20)
      (mv-let (g h i j k l) (mv6 30)
        (mv-let (p q r) (one-val 21)
          (list a b c d e f g h i j k l p q r))))))'

# Test 9: with_arena_gc (heavy arena alloc + evacuated pair/list + post-arena GC)
diff_air "with_arena_gc" '
(def build-pairs (n acc)
  (if (fx<= n 0) acc (build-pairs (fx- n 1) (cons (cons n (fx+ n 1)) acc))))
(def sum-pairs (xs acc)
  (if (pairp xs) (sum-pairs (cdr xs) (+ acc (car (car xs)))) acc))
(def run ()
  (let* ((evac
           (with-arena
             (let ((xs (build-pairs 400 nil)))
               (list (car xs) (car (cdr xs)) (car (cdr (cdr xs)))))))
         (junk (build-pairs 4000 nil)))
    (list evac (sum-pairs junk 0))))' "run" "" "65536"

# Test 10: catch_return_local_and_xfunc
diff_air "catch_return_local_and_xfunc" '
(def lvl3 (x) (if (fx= x 7) (return-val (fx+ x 100)) (fx+ x 1)))
(def lvl2 (x) (fx+ 1000 (lvl3 x)))
(def lvl1 (x) (fx+ 2000 (lvl2 x)))
(def throw-mv3 () (return-val (values 11 22 33)))
(def catch-mv3 ()
  (mv-let (a b c) (catch-return (throw-mv3) (values 0 0 0))
    (list a b c)))
(def catch-arena ()
  (catch-return
    (with-arena
      (let ((p (cons 88 99)))
        (return-val (cons (car p) (cdr p)))))))
(def run ()
  (list
    (catch-return (let ((x 5)) (if (fx= x 5) (return-val 55) 0)))
    (catch-return (lvl1 7))
    (catch-return (lvl1 3))
    (catch-mv3)
    (catch-arena)))'

# Calls can unwind across frames before the catch body's normal return.
diff_air "catch_return_indirect_values" '
(def wide (x) (values x 2 3 4 5 6 7 8))
(def scalar (x) x)
(def escape (f x) !dyn (return-val (funcall f x)))
(def wrapped-catch (f x) !dyn (catch-return (escape f x) 0))
(def run () !dyn
  (list (bind (a b c d e f g h) (wrapped-catch wide 1) (list a b c d e f g h))
        (bind (a b) (wrapped-catch scalar 9) (list a b))))' "run" "" "65536"

# Test 11: cond_case_and_or_shadow
diff_air "cond_case_and_or_shadow" '
(def inc (x) (fx+ x 1))
(def dbl (x) (fx* x 2))
(def f10 (x) (fx+ x 10))
(def alt (x) (fx+ x 1))
(def myloop (x) !dyn (let ((myloop alt)) (myloop x)))
(def car (x) (fx+ x 3))
(def classify (k)
  (case k
    ((0 1) (quote small))
    ((2 3) (quote mid))
    ((quote hi) (quote sym-hi))
    (100000000000000000000 (quote big))
    (else (quote other))))
(def run () !dyn
  (list
    (cond ((fx< 5 2) (quote no)) ((and 7 9)) (else (quote bad)))
    (or nil nil 42 99)
    (and 1 2 nil 4)
    (->> 5 inc dbl inc)
    (classify 0) (classify 3) (classify (quote hi))
    (classify (+ 99999999999999999999 1)) (classify 9)
    (let ((+ f10)) (+ 5))
    (myloop 5)
    (car 5)))'

# Test 12: floats_and_quotes
diff_air "floats_and_quotes" '
(def qlist () (quote (1 2 (3 4))))
(def qvec () (quote #(10 20 30)))
(def qsym () (quote alpha))
(def run ()
  (let* ((a 1.5)
         (b 2.25)
         (c (f64* (f64+ a b) 2.0))
         (s (f64sqrt 9.0)))
    (list
      (f64->str c)
      (f64->str s)
      (f64->str -0.0)
      (eq (qlist) (qlist))
      (equal (qlist) (quote (1 2 (3 4))))
      (equal (qvec) (quote #(10 20 30)))
      (eq (qsym) (quote alpha))
      (equal 1.5 1.5))))'

# Test 13: typed_guards_and_try
diff_air "typed_guards_and_try" '
(defstruct mbox (v any))
(data boxadt (bval (v i64)) (bempty))
(def add-i64 ((x i64) (y i64)) -> i64 (fx+ x y))
(def need-pair ((p (pair i64 i64))) -> i64 42)
(def bad-ret (x) -> pair x)
(def need-list ((xs list)) -> list xs)
(def need-box ((b mbox)) -> mbox b)
(def bad-box-ret (x) -> mbox x)
(def need-adt ((a boxadt)) -> boxadt a)
(def dyn-val (n)
  (cond ((fx= n 0) (cons 10 32))
        ((fx= n 1) 99)
        ((fx= n 2) (vec 1 2))
        ((fx= n 3) 42)
        ((fx= n 4) (vec 999 7))
        (t nil)))
(def ok-typed () (add-i64 20 (need-pair (dyn-val 0))))
(def ok-list-nil () (need-list (dyn-val 9)))
(def ok-list-pair () (need-list (list 1 2)))
(def ok-box () (mbox-v (need-box (make-mbox 7))))
(def ok-adt () (list (need-adt (bval 7)) (need-adt (bempty))))
(def bad-div0 () (fx/ 10 0))
(def bad-type () (need-pair (dyn-val 1)))
(def bad-ret-pair () (bad-ret (dyn-val 3)))
(def bad-list () (need-list (dyn-val 3)))
(def bad-box-vec () (need-box (dyn-val 2)))
(def bad-box-int () (need-box (dyn-val 3)))
(def bad-box-r () (bad-box-ret (dyn-val 2)))
(def bad-adt-vec () (need-adt (dyn-val 4)))
(def bad-adt-int () (need-adt (dyn-val 3)))
(def bad-bounds () (vec-ref (dyn-val 2) 5))
(def bad-err () (error "boom"))
(def try-norm (fn) !try
  (let ((r (xa-try fn)))
    (cons (eq (at r 0) (quote ok)) (at r 1))))
(def run () !try
  (list
    (try-norm ok-typed)
    (try-norm ok-list-nil)
    (try-norm ok-list-pair)
    (try-norm ok-box)
    (try-norm ok-adt)
    (try-norm bad-div0)
    (try-norm bad-type)
    (try-norm bad-ret-pair)
    (try-norm bad-list)
    (try-norm bad-box-vec)
    (try-norm bad-box-int)
    (try-norm bad-box-r)
    (try-norm bad-adt-vec)
    (try-norm bad-adt-int)
    (try-norm bad-bounds)
    (try-norm bad-err)))'

# Test 14: cli_call_and_stdlib
diff_air "cli_call_and_stdlib" '
(def entry (n xs s)
  (let* ((fmt (format-sexp (list n xs s)))
         (parsed (parse-lisp "(foo (bar 42))")))
    (list fmt parsed (car (cdr (car (cdr (car parsed))))))))' "entry" '(10 (20 30) "hi")'

# Test 15: top_level_init_and_shake (incl. __air_top_init collision avoidance)
diff_air "top_level_init_and_shake" '
(def unused-fn (x) (fx+ x 999))
(def __air_top_init () 77)
(def used-fn (x) (fx* x 3))
(def run () (fx+ (used-fn 14) (__air_top_init)))
(print "TOP_INIT_OK")' "run" "" "" "--shake --caps io"

# Test 16: caps_enforcement (--caps "" rejects print at compile time)
cat > "$W/caps_fail.aln" <<'EOF'
(def run () !io (progn (print "nope") 1))
EOF
elf_cap_rc=0
"$ALIEN" --compiler "$COMP" --backend elf --caps "" --file "$W/caps_fail.aln" --out-elf "$W/cap_elf.bin" >"$W/cap_elf.out" 2>&1 || elf_cap_rc=$?
air_cap_rc=0
"$ALIEN" --compiler "$COMP" --backend air --caps "" --file "$W/caps_fail.aln" --out-elf "$W/cap_air.bin" >"$W/cap_air.out" 2>&1 || air_cap_rc=$?
if [ "$elf_cap_rc" = 0 ] || [ "$air_cap_rc" = 0 ]; then
  echo "FAIL: caps_enforcement unexpectedly succeeded (elf_rc=$elf_cap_rc air_rc=$air_cap_rc)"
  exit 1
fi
if ! grep -q "Capability error" "$W/cap_elf.out" || ! grep -q "Capability error" "$W/cap_air.out"; then
  echo "FAIL: caps_enforcement missing Capability error diagnostic"
  echo "  elf: $(cat -- "$W/cap_elf.out")"
  echo "  air: $(cat -- "$W/cap_air.out")"
  exit 1
fi
PASS_CNT=$((PASS_CNT + 1))

# Test 17: o2_slice_deforest (-O2 differential test)
diff_air "o2_slice_deforest" '
(def slice-head3 ((s str)) -> str
  (let ((sl (slice s 0 3)))
    (slice-to-string sl)))
(def run ()
  (let ((m (map "abc" 123)))
    (list
      (slice-head3 "abcdef")
      (map-get m (slice "abcdef" 0 3))
      (equal (slice "abcdef" 0 3) "abc"))))' "run" "" "" "-O2"

# Test 18: check_contracts (--check-contracts differential test)
diff_air "check_contracts" '
(def dec-sum (n acc)
  (requires (>= n 0))
  (decreases n)
  (ensures (>= result acc))
  (if (fx<= n 0) acc (dec-sum (fx- n 1) (+ acc n))))
(def bad-ens (x)
  (ensures (> result 0))
  (fx- x 10))
(def try-norm (fn) !try
  (let ((r (xa-try fn)))
    (cons (eq (at r 0) (quote ok)) (at r 1))))
(def ok-c () (dec-sum 5 0))
(def bad-req () (dec-sum -1 0))
(def bad-ens-c () (bad-ens 5))
(def run () !try
  (list (try-norm ok-c) (try-norm bad-req) (try-norm bad-ens-c)))' "run" "" "" "--check-contracts"

# Test 19: trace_parity (--trace add2 differential test)
cat > "$W/trace_test.aln" <<'EOF'
(def add2 ((x i64) (y i64)) -> i64 (fx+ x y))
(def run () (add2 20 22))
EOF
"$ALIEN" --compiler "$COMP" --backend elf --trace add2 --file "$W/trace_test.aln" --out-elf "$W/trace_elf.elf" >/dev/null
"$ALIEN" --compiler "$COMP" --backend air --trace add2 --file "$W/trace_test.aln" --out-elf "$W/trace_air.elf" >/dev/null
"$W/trace_elf.elf" --call run >"$W/trace_elf.out" 2>"$W/trace_elf.err"
"$W/trace_air.elf" --call run >"$W/trace_air.out" 2>"$W/trace_air.err"
cmp -s "$W/trace_elf.out" "$W/trace_air.out" || {
  echo "FAIL: trace_parity stdout mismatch"
  exit 1
}
if ! grep -q 'TRACE {"fn":"add2","args":"(20 22)","ret":"42"' "$W/trace_elf.err" || \
   ! grep -q 'TRACE {"fn":"add2","args":"(20 22)","ret":"42"' "$W/trace_air.err"; then
  echo "FAIL: trace_parity missing expected TRACE line"
  echo "  elf err: $(cat -- "$W/trace_elf.err")"
  echo "  air err: $(cat -- "$W/trace_air.err")"
  exit 1
fi
PASS_CNT=$((PASS_CNT + 1))

# Tracing captures the result packet while leaving the trace record's primary value unchanged.
cat > "$W/trace_mv.aln" <<'EOF'
(def eight (x) (values x 2 3 4 5 6 7 8))
(def one (x) x)
(def empty () (values))
(def dispatch (f x) !dyn (if f (f x) x))
(def typed-dispatch ((f any) (x i64)) -> i64 !dyn (funcall f x))
(def typed-values () -> i64 (values 4 5))
(def any-dispatch (f x) -> any !dyn (f x))
(def any-values () -> any (values 6 7))
(def tuple-over (x) -> (values any any) (values x 7 8))
(def tuple-under (x) -> (values any any any) (values x 11))
(def tuple-forward (x) (tuple-over x))
(def run () !dyn
  (list (bind (a b c d e f g h) (dispatch eight 1) (list a b c d e f g h))
        (bind (a b) (dispatch one 9) (list a b))
        (bind (a b) (dispatch nil 10) (list a b))
        (bind (a b) (empty) (list a b))
        (bind (a b) (typed-dispatch eight 3) (list a b))
        (bind (a b) (typed-values) (list a b))
        (bind (a b) (funcall any-dispatch eight 5) (list a b))
        (bind (a b) (any-values) (list a b))
        (bind (a b c) (tuple-over 4) (list a b c))
        (bind (a b c) (tuple-under 10) (list a b c))
        (bind (a b c) (tuple-forward 6) (list a b c))))
EOF
for backend in elf air; do
  for opt in -O1 -O2; do
    "$ALIEN" --compiler "$COMP" --backend "$backend" "$opt" --trace '*' --file "$W/trace_mv.aln" \
      --out-elf "$W/trace_mv.$backend" >/dev/null
    "$W/trace_mv.$backend" --call run --gc-size 65536 >"$W/trace_mv.out" 2>"$W/trace_mv.err"
    "$ALIEN" --compiler "$COMP" --backend "$backend" "$opt" --file "$W/trace_mv.aln" \
      --out-elf "$W/untraced_mv.$backend" >/dev/null
    "$W/untraced_mv.$backend" --call run --gc-size 65536 >"$W/untraced_mv.out"
    if ! cmp -s "$W/trace_mv.out" "$W/untraced_mv.out" || \
       [ "$(cat -- "$W/trace_mv.out")" != "((1 2 3 4 5 6 7 8) (9 nil) (10 nil) (nil nil) (3 nil) (4 nil) (5 nil) (6 nil) (4 7 8) (10 11 nil) (6 7 8))" ] || \
       ! grep -Fq 'TRACE {"fn":"eight","args":"(1)","ret":"1"' "$W/trace_mv.err"; then
      echo "FAIL: $backend $opt trace changed multiple-value returns"
      exit 1
    fi
    PASS_CNT=$((PASS_CNT + 1))
  done
done

# Test 20: negative CLI flag conflict rejections
emit_be_rc=0
"$ALIEN" --compiler "$COMP" --emit-air --backend elf --file "$W/trace_test.aln" >"$W/emit_be.out" 2>&1 || emit_be_rc=$?
if [ "$emit_be_rc" = 0 ]; then
  echo "FAIL: --emit-air --backend elf unexpectedly succeeded"
  exit 1
fi
emit_both_rc=0
"$ALIEN" --compiler "$COMP" --emit-air --emit-air-l --file "$W/trace_test.aln" >"$W/emit_both.out" 2>&1 || emit_both_rc=$?
if [ "$emit_both_rc" = 0 ]; then
  echo "FAIL: --emit-air --emit-air-l unexpectedly succeeded"
  exit 1
fi
PASS_CNT=$((PASS_CNT + 1))

# Test 21: alien-air-eval lowered AIR-L edge predicates
cat > "$W/eval_edge.aln" <<'EOF'
(def run ()
  (vec (numberp 1.5) (car nil) (eq (quote a) (quote b)) (eq (quote a) (quote a))))
EOF
"$ALIEN" --compiler "$COMP" --emit-air-l --file "$W/eval_edge.aln" --out "$W/eval_edge.air" >/dev/null
ev_edge=$("$EVAL" --check-facts --file "$W/eval_edge.air" --call run)
if [ "$ev_edge" != "#(nil nil nil t)" ]; then
  echo "FAIL: eval_edge expected #(nil nil nil t), got: $ev_edge"
  exit 1
fi
PASS_CNT=$((PASS_CNT + 1))

echo "air m2 selftest ok (be-x64 selftest + emit-air/l + $PASS_CNT differential tests)"
exit 0
