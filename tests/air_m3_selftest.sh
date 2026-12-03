#!/bin/sh
# air_m3_selftest.sh -- End-to-end AIR Milestone 3 gate:
#   1. Optimizer unit self-test (xa-air-opt-selftest).
#   2. Full-language differential suite (--backend elf vs --backend air):
#      - lambda_captures_nested (0-capture + capturing + 3-level nested + pmap-vec/pfold/par-let/future)
#      - raw_structs_i64_f64 (all-i64 with >61-bit BigInt promotion + all-f64 defstructs)
#      - actors_recv_match (spawn/send/recv-match guards, stash reordering, :after timeout)
#      - profile_parity (--profile and --profile-json call-count parity)
#      - examples_parity (hello_pure, macros_demo, multicore_actors, tcp_actors)
#   3. AIR self-compile fixed point (AIR-Stage-1 -> AIR-Stage-2 == AIR-Stage-3).
#   4. Benchmark parity (f64_bench, hmac_bench, mini_alien).
#   5. Hostile sandbox/fast-RA DoS compile-time gate (§13).
# Usage: sh tests/air_m3_selftest.sh [work-dir]
set -eu

COMP="${COMPILER:-build/alien-compiler}"
ALIEN="${ALIEN:-build/alien}"
EVAL="${AIR_EVAL:-build/alien-air-eval}"
OWN_W=0
if [ -n "${1:-}" ]; then
  W="$1"
  mkdir -p -- "$W"
else
  W=$(mktemp -d "${TMPDIR:-/tmp}/air-m3-selftest.XXXXXX")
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

# 1. AIR Optimizer unit selftest
opt_rc=0
opt_out=$("$COMP" --call xa-air-opt-selftest 2>&1) || opt_rc=$?
case "$opt_out" in
  t|"(t "*) ;;
  *)
    echo "FAIL: xa-air-opt-selftest (rc=$opt_rc): $opt_out"
    exit 1
    ;;
esac
if [ "$opt_rc" != 0 ]; then
  echo "FAIL: xa-air-opt-selftest (rc=$opt_rc): $opt_out"
  exit 1
fi

PASS_CNT=0

diff_air() {
  name="$1"
  src="$2"
  call_fn="${3:-run}"
  extra_flags="${4:-}"
  printf '%s\n' "$src" > "$W/$name.aln"
  # shellcheck disable=SC2086
  "$ALIEN" --compiler "$COMP" --backend elf $extra_flags --file "$W/$name.aln" --out-elf "$W/$name.elf" >/dev/null
  # shellcheck disable=SC2086
  "$ALIEN" --compiler "$COMP" --backend air $extra_flags --file "$W/$name.aln" --out-elf "$W/$name.air.elf" >/dev/null

  elf_rc=0
  "$W/$name.elf" --call "$call_fn" > "$W/$name.elf.out" 2>"$W/$name.elf.err" || elf_rc=$?
  air_rc=0
  "$W/$name.air.elf" --call "$call_fn" > "$W/$name.air.out" 2>"$W/$name.air.err" || air_rc=$?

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

# Default AIR exports include user functions sharing the private pvec helper prefix.
diff_air "public_pvec_name" '(def xa-pvec-sample () 77)' "xa-pvec-sample"
[ "$(cat "$W/public_pvec_name.air.out")" = 77 ] || exit 1

# 2a. lambda_captures_nested
diff_air "lambda_captures_nested" '
(def make-adder (k) !dyn
  (lambda (x) (+ x k)))
(def make-3 (a) !dyn
  (lambda (b)
    (lambda (c)
      (lambda (d) (+ a b c d)))))
(def apply-twice (f x) !dyn
  (funcall f (funcall f x)))
(def run () !dyn
  (let* ((z0 (lambda (x) (fx+ x 1)))
         (znull (lambda () 42))
         (add5 (make-adder 5))
         (c1 (make-3 10))
         (c2 (funcall c1 20))
         (c3 (funcall c2 30))
         (base 7)
         (pv (pmap-vec (lambda (x) (+ x base)) (vec 1 2 3 4)))
         (pf (pfold (lambda (k) (* k base)) (lambda (a b) (+ a b)) 0 (vec 1 2 3 4)))
         (pl (par-let ((a (funcall add5 10))
                       (b (funcall c3 40)))
               (+ a b)))
         (ft (future (funcall add5 95))))
    (list
      (funcall z0 41)
      (funcall znull)
      (apply-twice z0 10)
      (funcall add5 37)
      (funcall c3 40)
      pv
      pf
      pl
      (force ft))))'

# 2b. raw_structs_i64_f64
diff_air "raw_structs_i64_f64" '
(defstruct pair64 (a i64) (b i64))
(defstruct vec3f (x f64) (y f64) (z f64))
(def sum-pair64 ((p pair64)) (+ (pair64-a p) (pair64-b p)))
(def dot3f ((u vec3f) (v vec3f)) -> f64
  (f64+ (f64* (vec3f-x u) (vec3f-x v))
        (f64+ (f64* (vec3f-y u) (vec3f-y v))
              (f64* (vec3f-z u) (vec3f-z v)))))
(def run ()
  (let* ((big1 1152921504606846976)
         (big2 -1152921504606846977)
         (big3 4611686018427387904)
         (p1 (make-pair64 big1 100))
         (p2 (make-pair64 big2 big3))
         (u (make-vec3f 1.5 2.5 -3.0))
         (v (make-vec3f 4.0 -2.0 0.5)))
    (list
      (pair64-a p1)
      (pair64-b p1)
      (pair64-a p2)
      (pair64-b p2)
      (sum-pair64 p1)
      (sum-pair64 p2)
      (f64->str (dot3f u v))
      (f64->str (vec3f-z u)))))'

# 2c. actors_recv_match
diff_air "actors_recv_match" '
(def- worker (parent tag n) !actors
  (send parent (list tag n)))
(def run () !actors
  (let* ((me (self))
         (_w1 (spawn worker (list me (quote alpha) 10)))
         (_w2 (spawn worker (list me (quote beta) 25)))
         (_w3 (spawn worker (list me (quote alpha) 30)))
         ;; Selective match with :when guard must stash (alpha 10) and (beta 25) until matched later
         (m-hi (recv-match
                 ((list (quote alpha) v) :when (> v 20) v)
                 ((:after 2000) -1)))
         (m-b (recv-match
                ((list (quote beta) v) v)
                ((:after 2000) -2)))
         (m-lo (recv-match
                 ((list (quote alpha) v) v)
                 ((:after 2000) -3)))
         (m-to (recv-match
                 ((list (quote never) v) v)
                 ((:after 15) (quote timed-out)))))
    (list m-hi m-b m-lo m-to)))'

# 2d. profile_parity (--profile & --profile-json)
cat > "$W/prof_test.aln" <<'EOF'
(def fib-p (n)
  (if (<= n 1) n (+ (fib-p (- n 1)) (fib-p (- n 2)))))
(def run () (fib-p 10))
EOF
"$ALIEN" --compiler "$COMP" --backend elf --profile --file "$W/prof_test.aln" --out-elf "$W/prof_elf.elf" >/dev/null
"$ALIEN" --compiler "$COMP" --backend air --profile --file "$W/prof_test.aln" --out-elf "$W/prof_air.elf" >/dev/null

"$W/prof_elf.elf" --call run --profile >"$W/prof_elf.out" 2>"$W/prof_elf.err"
"$W/prof_air.elf" --call run --profile >"$W/prof_air.out" 2>"$W/prof_air.err"
cmp -s "$W/prof_elf.out" "$W/prof_air.out" || {
  echo "FAIL: profile_parity stdout mismatch"
  exit 1
}
elf_calls=$(grep 'fib-p calls=' "$W/prof_elf.err" | sed 's/.*calls=\([0-9]*\).*/\1/' | head -n 1)
air_calls=$(grep 'fib-p calls=' "$W/prof_air.err" | sed 's/.*calls=\([0-9]*\).*/\1/' | head -n 1)
if [ -z "$elf_calls" ] || [ "$elf_calls" = "0" ] || [ "$elf_calls" != "$air_calls" ]; then
  echo "FAIL: profile_parity call count mismatch (elf='$elf_calls' air='$air_calls')"
  echo "  elf err: $(cat -- "$W/prof_elf.err")"
  echo "  air err: $(cat -- "$W/prof_air.err")"
  exit 1
fi

"$W/prof_elf.elf" --call run --profile-json >"$W/profj_elf.out" 2>"$W/profj_elf.err"
"$W/prof_air.elf" --call run --profile-json >"$W/profj_air.out" 2>"$W/profj_air.err"
cmp -s "$W/profj_elf.out" "$W/profj_air.out" || {
  echo "FAIL: profile-json stdout mismatch"
  exit 1
}
if ! grep -q "\"fn\":\"fib-p\",\"calls\":$elf_calls,\"cycles\":" "$W/profj_air.err" || \
   ! grep -q '^{"profile":\[.*\].*}$' "$W/profj_air.err"; then
  echo "FAIL: profile-json invalid or mismatched JSON on --backend air:"
  echo "  air err: $(cat -- "$W/profj_air.err")"
  exit 1
fi
PASS_CNT=$((PASS_CNT + 1))

# 2e. examples_parity (hello_pure, macros_demo, multicore_actors, tcp_actors)
check_example_parity() {
  ex_name="$1"
  ex_file="$2"
  ex_flags="${3:-}"
  ex_cookie="${4:-}"
  # shellcheck disable=SC2086
  "$ALIEN" --compiler "$COMP" --backend elf $ex_flags --file "$ex_file" --out-elf "$W/ex_${ex_name}.elf" >/dev/null
  # shellcheck disable=SC2086
  "$ALIEN" --compiler "$COMP" --backend air $ex_flags --file "$ex_file" --out-elf "$W/ex_${ex_name}.air.elf" >/dev/null

  if [ -n "$ex_cookie" ]; then
    ALIEN_NODE_COOKIE="$ex_cookie" "$W/ex_${ex_name}.elf" --call demo >"$W/ex_${ex_name}.elf.out" 2>"$W/ex_${ex_name}.elf.err"
    ALIEN_NODE_COOKIE="$ex_cookie" "$W/ex_${ex_name}.air.elf" --call demo >"$W/ex_${ex_name}.air.out" 2>"$W/ex_${ex_name}.air.err"
  else
    "$W/ex_${ex_name}.elf" --call demo >"$W/ex_${ex_name}.elf.out" 2>"$W/ex_${ex_name}.elf.err"
    "$W/ex_${ex_name}.air.elf" --call demo >"$W/ex_${ex_name}.air.out" 2>"$W/ex_${ex_name}.air.err"
  fi
  if ! cmp -s "$W/ex_${ex_name}.elf.out" "$W/ex_${ex_name}.air.out"; then
    echo "FAIL: example $ex_name stdout mismatch:"
    echo "  elf: $(cat -- "$W/ex_${ex_name}.elf.out")"
    echo "  air: $(cat -- "$W/ex_${ex_name}.air.out")"
    exit 1
  fi
  PASS_CNT=$((PASS_CNT + 1))
}

cookie_hex=$(head -c 24 /dev/urandom | od -An -tx1 | tr -d ' \n')
check_example_parity "hello_pure" "examples/hello_pure.aln" "" ""
check_example_parity "macros_demo" "examples/macros_demo.aln" "--lib-dir lib" ""
check_example_parity "multicore_actors" "examples/multicore_actors.aln" "" ""
check_example_parity "tcp_actors" "examples/tcp_actors.aln" "" "$cookie_hex"

# 3. AIR Self-Compile Fixed-Point Gate (AIR-Stage-1 -> AIR-Stage-2 == AIR-Stage-3)
t_s0=$(date +%s)
"$COMP" --call xa-compile-air-to-elf-packed --aln-file-arg src/xa_compiler_all.aln --out-elf "$W/air_stage1"
t_s1=$(date +%s)
"$W/air_stage1" --call xa-compile-air-to-elf-packed --aln-file-arg src/xa_compiler_all.aln --out-elf "$W/air_stage2"
t_s2=$(date +%s)
"$W/air_stage2" --call xa-compile-air-to-elf-packed --aln-file-arg src/xa_compiler_all.aln --out-elf "$W/air_stage3"
t_s3=$(date +%s)
if ! cmp -s "$W/air_stage2" "$W/air_stage3"; then
  echo "FAIL: AIR self-compile fixed point mismatch (air_stage2 != air_stage3)"
  exit 1
fi
echo "  [PASS] AIR fixed point: stage1=$((t_s1 - t_s0))s stage2=$((t_s2 - t_s1))s stage3=$((t_s3 - t_s2))s ($(stat -c%s "$W/air_stage2") B)"
PASS_CNT=$((PASS_CNT + 1))

# 4. Benchmark Parity Check (f64_bench, hmac_bench, mini_alien)
check_bench_parity() {
  b_name="$1"
  b_file="$2"
  shift 2
  "$ALIEN" --compiler "$COMP" --backend elf --file "$b_file" --out-elf "$W/bench_${b_name}.elf" >/dev/null
  "$ALIEN" --compiler "$COMP" --backend air --file "$b_file" --out-elf "$W/bench_${b_name}.air.elf" >/dev/null
  "$W/bench_${b_name}.elf" "$@" >"$W/bench_${b_name}.elf.out" 2>"$W/bench_${b_name}.elf.err"
  "$W/bench_${b_name}.air.elf" "$@" >"$W/bench_${b_name}.air.out" 2>"$W/bench_${b_name}.air.err"
  if ! cmp -s "$W/bench_${b_name}.elf.out" "$W/bench_${b_name}.air.out"; then
    echo "FAIL: benchmark $b_name stdout mismatch:"
    echo "  elf: $(cat -- "$W/bench_${b_name}.elf.out")"
    echo "  air: $(cat -- "$W/bench_${b_name}.air.out")"
    exit 1
  fi
  PASS_CNT=$((PASS_CNT + 1))
}

check_bench_parity "f64_rt" "bench/f64_bench.aln" --call rt
check_bench_parity "hmac_bulk" "bench/hmac_bench.aln" --call bulk
check_bench_parity "mini_alien_eval" "bench/mini_alien.aln" eval-symbolic bench/workload_eval.aln
check_bench_parity "mini_alien_parse" "bench/mini_alien.aln" parse-audit examples/hello_pure.aln

# 5. Hostile Sandbox/Fast-RA DoS Compile-Time Gate (§13)
{
  printf '%s\n' '(def hostile-diamond (n)'
  printf '%s\n' '  (let* ((x0 n)'
  i=1
  while [ "$i" -le 79 ]; do
    prev=$((i - 1))
    odd=$((i * 2 + 1))
    printf '         (x%d (if (fx= (fxand x%d 1) 0) (fx+ x%d %d) (fx+ x%d %d)))\n' \
      "$i" "$prev" "$prev" "$i" "$prev" "$odd"
    i=$((i + 1))
  done
  printf '%s\n' '        )'
  printf '%s\n' '    (fx+ x0'
  i=1
  while [ "$i" -le 78 ]; do
    printf '      (fx+ x%d\n' "$i"
    i=$((i + 1))
  done
  printf '%s\n' '        x79'
  i=1
  while [ "$i" -le 78 ]; do
    printf ')'
    i=$((i + 1))
  done
  printf '%s\n' ')))'
  printf '%s\n' '(def run () (hostile-diamond 42))'
} > "$W/dos_hostile.aln"

"$ALIEN" --compiler "$COMP" --backend elf --file "$W/dos_hostile.aln" --out-elf "$W/dos_hostile.elf" >/dev/null
t_air0=$(date +%s%3N)
"$ALIEN" --compiler "$COMP" --backend air --file "$W/dos_hostile.aln" --out-elf "$W/dos_hostile.air.elf" >/dev/null
t_air1=$(date +%s%3N)
air_dos_ms=$((t_air1 - t_air0))
if [ "$air_dos_ms" -ge 5000 ]; then
  echo "FAIL: hostile 80-stage diamond AIR compile took ${air_dos_ms}ms (limit < 5000ms)"
  exit 1
fi

dos_elf_rc=0
"$W/dos_hostile.elf" --call run >"$W/dos_hostile.elf.out" 2>"$W/dos_hostile.elf.err" || dos_elf_rc=$?
dos_air_rc=0
"$W/dos_hostile.air.elf" --call run >"$W/dos_hostile.air.out" 2>"$W/dos_hostile.air.err" || dos_air_rc=$?
if [ "$dos_elf_rc" != "$dos_air_rc" ] || ! cmp -s "$W/dos_hostile.elf.out" "$W/dos_hostile.air.out"; then
  echo "FAIL: hostile 80-stage diamond ELF vs AIR mismatch (elf_rc=$dos_elf_rc air_rc=$dos_air_rc)"
  echo "  elf: $(cat -- "$W/dos_hostile.elf.out")"
  echo "  air: $(cat -- "$W/dos_hostile.air.out")"
  exit 1
fi

t_sb0=$(date +%s%3N)
"$ALIEN" --compiler "$COMP" --jit-aln "$W/dos_hostile.aln" --sandbox --run run >"$W/dos_hostile.sb.out" 2>"$W/dos_hostile.sb.err"
t_sb1=$(date +%s%3N)
sb_dos_ms=$((t_sb1 - t_sb0))
if [ "$sb_dos_ms" -ge 5000 ]; then
  echo "FAIL: hostile 80-stage diamond sandbox compile+run took ${sb_dos_ms}ms (limit < 5000ms)"
  exit 1
fi
if ! cmp -s "$W/dos_hostile.elf.out" "$W/dos_hostile.sb.out"; then
  echo "FAIL: hostile 80-stage diamond ELF vs sandbox mismatch"
  exit 1
fi

t_ra0=$(date +%s%3N)
ra_rc=0
ra_out=$("$COMP" --call xa-air-ra-bench-suite 2>&1) || ra_rc=$?
t_ra1=$(date +%s%3N)
ra_ms=$((t_ra1 - t_ra0))
case "$ra_out" in
  t|"(t "*) ;;
  *)
    echo "FAIL: xa-air-ra-bench-suite (rc=$ra_rc): $ra_out"
    exit 1
    ;;
esac
if [ "$ra_rc" != 0 ] || [ "$ra_ms" -ge 5000 ]; then
  echo "FAIL: xa-air-ra-bench-suite failed or exceeded 5000ms (rc=$ra_rc, ${ra_ms}ms)"
  exit 1
fi
echo "  [PASS] hostile DoS gate: air=${air_dos_ms}ms sb=${sb_dos_ms}ms ra-stress=${ra_ms}ms (out=$(cat -- "$W/dos_hostile.air.out"))"
PASS_CNT=$((PASS_CNT + 1))

# 6. Audit Regressions (C2, H2, H3, H4+M2, H5, M4)
# 6a. C2: catch-return + __xa_setq + return-val (local conditional, cross-fn helper, inner let)
cat > "$W/c2_catch_setq.aln" <<'EOF'
(def c2-local (flag)
  (let ((x 10))
    (let ((r (catch-return
               (progn
                 (__xa_setq x 11)
                 (if flag (return-val 99) nil)
                 (__xa_setq x 20)
                 x))))
      (list r x))))
(def c2-helper (flag)
  (if flag (return-val 77) 5))
(def c2-cross (flag)
  (let ((x 10))
    (let ((r (catch-return
               (progn
                 (let ((v (c2-helper flag)))
                   (__xa_setq x 30)
                   (fx+ v x))))))
      (list r x))))
(def c2-inner-let ()
  (let ((x 7))
    (let ((r (catch-return
               (let ((y 1))
                 (__xa_setq y 2)
                 (__xa_setq x 17)
                 (return-val 100)))))
      (list r x))))
(def run ()
  (list (c2-local t) (c2-local nil) (c2-cross t) (c2-cross nil) (c2-inner-let)))
EOF
"$COMP" --call xa-air-lower-src-h-text --file-arg "$W/c2_catch_setq.aln" --raw > "$W/c2_h.air"
"$COMP" --call xa-air-lower-src-l-text --file-arg "$W/c2_catch_setq.aln" --raw > "$W/c2_l.air"
c2_vh=$("$COMP" --call xa-air-verify-str --file-arg "$W/c2_h.air")
c2_vl=$("$COMP" --call xa-air-verify-str --file-arg "$W/c2_l.air")
if [ "$c2_vh" != "(t nil)" ] || [ "$c2_vl" != "(t nil)" ]; then
  echo "FAIL: C2 AIR verify failed: h=$c2_vh l=$c2_vl"
  exit 1
fi
c2_ev_h=$("$EVAL" --check-facts --file "$W/c2_h.air" --call run)
c2_ev_l=$("$EVAL" --check-facts --file "$W/c2_l.air" --call run)
c2_exp="((99 11) (20 20) (77 10) (35 30) (100 17))"
if [ "$c2_ev_h" != "$c2_exp" ] || [ "$c2_ev_l" != "$c2_exp" ]; then
  echo "FAIL: C2 eval mismatch: exp='$c2_exp' air-h='$c2_ev_h' air-l='$c2_ev_l'"
  exit 1
fi
# Also verify real user recv-match (__xa_setq + __xa_while) inside catch-return natively (ELF vs AIR)
diff_air "c2_recv_catch" '
(def run () !actors
  (progn
    (send (self) (list (quote ping) 42))
    (catch-return
      (recv-match
        ((list (quote ping) v) (return-val (fx+ v 1)))
        ((:after 50) 0)))))'
PASS_CNT=$((PASS_CNT + 1))

# 6b. H2: large fixnum l.val.bits + l.shl / l.rotr32 (2^59 -> 2^62 imm-i)
be_rc=0
be_out=$("$COMP" --call xa-be-x64-selftest 2>&1) || be_rc=$?
case "$be_out" in
  t|"(t "*) ;;
  *) echo "FAIL: xa-be-x64-selftest (H2) (rc=$be_rc): $be_out"; exit 1 ;;
esac
if [ "$be_rc" != 0 ]; then
  echo "FAIL: xa-be-x64-selftest (H2) failed (rc=$be_rc): $be_out"
  exit 1
fi
diff_air "h2_big_shift" '
(def run ()
  (let ((k 576460752303423488))
    (list (fxshl 1 59) (fxshl 3 k) (fxshr k 58) (fxand k 63))))'

# 6c. H3: closure capability escape rejection vs allowed (!io !dyn)
cat > "$W/h3_bad1.aln" <<'EOF'
(def f () (lambda () (print 1)))
(def run () (f))
EOF
cat > "$W/h3_bad2.aln" <<'EOF'
(def f () !dyn (funcall (lambda () (print 1))))
(def run () (f))
EOF
cat > "$W/h3_good.aln" <<'EOF'
(def f () (!io !dyn) (lambda () (print 1)))
(def run () (!io !dyn) (f))
EOF
h3_rc1=0
"$ALIEN" --compiler "$COMP" --emit-air --file "$W/h3_bad1.aln" --out "$W/h3_bad1.air" >/dev/null 2>&1 || h3_rc1=$?
if [ "$h3_rc1" = 0 ]; then
  echo "FAIL: H3 bad1 unexpectedly succeeded"
  exit 1
fi
h3_rc2=0
"$ALIEN" --compiler "$COMP" --emit-air --file "$W/h3_bad2.aln" --out "$W/h3_bad2.air" >/dev/null 2>&1 || h3_rc2=$?
if [ "$h3_rc2" = 0 ]; then
  echo "FAIL: H3 bad2 unexpectedly succeeded"
  exit 1
fi
"$ALIEN" --compiler "$COMP" --emit-air --file "$W/h3_good.aln" --out "$W/h3_good.air" >/dev/null
h3_vg=$("$COMP" --call xa-air-verify-str --file-arg "$W/h3_good.air")
if [ "$h3_vg" != "(t nil)" ]; then
  echo "FAIL: H3 good verify failed: $h3_vg"
  exit 1
fi
sed 's/(caps io dyn)//g; s/(caps dyn io)//g' "$W/h3_good.air" > "$W/h3_vbad1.air"
h3_vb1=$("$COMP" --call xa-air-verify-str --file-arg "$W/h3_vbad1.air")
case "$h3_vb1" in
  "(nil "*) ;;
  *) echo "FAIL: H3 verifier did not reject stripped caps: $h3_vb1"; exit 1 ;;
esac
sed 's/(caps io dyn)/(caps dyn)/g; s/(caps dyn io)/(caps dyn)/g' "$W/h3_good.air" > "$W/h3_vbad2.air"
h3_vb2=$("$COMP" --call xa-air-verify-str --file-arg "$W/h3_vbad2.air")
case "$h3_vb2" in
  "(nil "*) ;;
  *) echo "FAIL: H3 verifier did not reject !dyn-only caps on !io closure: $h3_vb2"; exit 1 ;;
esac
PASS_CNT=$((PASS_CNT + 1))

# 6d. H4 + M2: AIR-L eval host-load shortcuts (vec-ref, str byte, map get) + raw-struct equal
cat > "$W/h4_m2.aln" <<'EOF'
(defstruct Pt (x f64) (y f64))
(def t_vecref () (vec-ref #(10 20 30) 1))
(def t_strbyte () (byte "abc" 1))
(def t_mapget () (let ((m (map (quote a) 42))) (if (mapp m) (get m (quote a)) 0)))
(def t_raweq () (equal (make-Pt 1.0 2.0) (make-Pt 1.0 2.0)))
(def t_rawne () (equal (make-Pt 1.0 2.0) (make-Pt 1.0 3.0)))
(def run () (list (t_vecref) (t_strbyte) (t_mapget) (t_raweq) (t_rawne)))
EOF
"$ALIEN" --compiler "$COMP" --emit-air-l --file "$W/h4_m2.aln" --out "$W/h4_m2.air" >/dev/null
h4_v=$("$EVAL" --check-facts --file "$W/h4_m2.air" --call t_vecref)
h4_s=$("$EVAL" --check-facts --file "$W/h4_m2.air" --call t_strbyte)
h4_m=$("$EVAL" --check-facts --file "$W/h4_m2.air" --call t_mapget)
m2_eq=$("$EVAL" --check-facts --file "$W/h4_m2.air" --call t_raweq)
m2_ne=$("$EVAL" --check-facts --file "$W/h4_m2.air" --call t_rawne)
if [ "$h4_v" != "20" ] || [ "$h4_s" != "98" ] || [ "$h4_m" != "42" ] || [ "$m2_eq" != "t" ] || [ "$m2_ne" != "nil" ]; then
  echo "FAIL: H4+M2 eval mismatch: vec=$h4_v str=$h4_s map=$h4_m eq=$m2_eq ne=$m2_ne"
  exit 1
fi
PASS_CNT=$((PASS_CNT + 1))

# 6e. H5: 2^61 imm-i constant index on h.vec.ref / h.str.byte MUST trap OOB
cat > "$W/h5_oob.airh" <<'EOF'
(air-module h5_mod
  (attrs target-independent)
  (data d0 string "abc")
  (func t_vec () -> (val)
    (attrs (effects read write alloc move hp trap))
    (block entry ()
      (= (c0 val) (h.const 10))
      (= (c1 val) (h.const 20))
      (= (v val) (h.vec.new c0 c1))
      (= (r val) (h.vec.ref v (i 2305843009213693952)))
      (ret r)))
  (func t_str () -> (val)
    (attrs (effects read trap))
    (block entry ()
      (= (s val) (h.const (data d0)))
      (= (r val) (h.str.byte s (i 2305843009213693952)))
      (ret r))))
EOF
h5_vh=$("$COMP" --call xa-air-verify-str --file-arg "$W/h5_oob.airh")
if [ "$h5_vh" != "(t nil)" ]; then
  echo "FAIL: H5 AIR-H verify failed: $h5_vh"
  exit 1
fi
"$COMP" --call xa-air-h2l-text --file-arg "$W/h5_oob.airh" --raw > "$W/h5_oob.airl"
h5_vrc=0
h5_vout=$("$EVAL" --check-facts --file "$W/h5_oob.airl" --call t_vec 2>&1) || h5_vrc=$?
if [ "$h5_vrc" = 0 ]; then
  echo "FAIL: H5 h.vec.ref 2^61 did not trap OOB (out=$h5_vout)"
  exit 1
fi
h5_src=0
h5_sout=$("$EVAL" --check-facts --file "$W/h5_oob.airl" --call t_str 2>&1) || h5_src=$?
if [ "$h5_src" = 0 ]; then
  echo "FAIL: H5 h.str.byte 2^61 did not trap OOB (out=$h5_sout)"
  exit 1
fi
PASS_CNT=$((PASS_CNT + 1))

# 6f. M4: typed raw-f64 / raw-i64 struct parameter guards reject fake normal vectors
diff_air "m4_raw_guard" '
(defstruct RawPt (x f64) (y f64))
(defstruct RawI2 (a i64) (b i64))
(def use-rawpt ((p RawPt)) -> f64 (f64+ (RawPt-x p) (RawPt-y p)))
(def use-rawi2 ((q RawI2)) -> i64 (+ (RawI2-a q) (RawI2-b q)))
(def dyn-raw (k)
  (cond
    ((fx= k 0) (make-RawPt 1.5 2.5))
    ((fx= k 1) (vec (quote __struct_rawpt) 1.0 "bad"))
    ((fx= k 2) (vec (quote RawPt) 1.0 "bad"))
    ((fx= k 3) (make-RawI2 10 32))
    ((fx= k 4) (vec (quote __struct_rawi2) 10 "bad"))
    (t (vec (quote RawI2) 10 "bad"))))
(def ok-rawpt () (f64->str (use-rawpt (dyn-raw 0))))
(def bad-rawpt-1 () (use-rawpt (dyn-raw 1)))
(def bad-rawpt-2 () (use-rawpt (dyn-raw 2)))
(def ok-rawi2 () (use-rawi2 (dyn-raw 3)))
(def bad-rawi2-1 () (use-rawi2 (dyn-raw 4)))
(def bad-rawi2-2 () (use-rawi2 (dyn-raw 5)))
(def try-err (fn) !try
  (let ((r (xa-try fn)))
    (if (eq (at r 0) (quote ok)) (list (quote ok) (at r 1)) (quote err))))
(def run () !try
  (list (try-err ok-rawpt)
        (try-err bad-rawpt-1)
        (try-err bad-rawpt-2)
        (try-err ok-rawi2)
        (try-err bad-rawi2-1)
        (try-err bad-rawi2-2)))'
m4_out=$(cat -- "$W/m4_raw_guard.air.out")
if [ "$m4_out" != "((ok \"4.0\") err err (ok 42) err err)" ]; then
  echo "FAIL: M4 raw struct guard mismatch: got $m4_out"
  exit 1
fi

# 6g. Audit 1 B/C: nested catch-return + catch+loop fact isolation (middle-end -O1 & -O2)
catch_loop_src='
(def cr-helper (n) (if (> n 0) (return-val 99) 10))
(def nested-cr (n a b)
  (catch-return
    (let* ((x (catch-return (+ (cr-helper n) a)))
           (y (catch-return (if (> n 1) (return-val (+ x b)) (+ x 1)))))
      (+ x y))))
(def loop-facts (n acc) !try
  (if (<= n 0)
    acc
    (let* ((v (if (= (mod n 2) 0) (cons n 1) n))
           (r (catch-return
                (let ((t0 (xa-try (lambda () (if (pairp v) (+ (car v) (cdr v)) (error "odd"))))))
                  (if (eq (vec-ref t0 0) (quote ok))
                    (return-val (vec-ref t0 1))
                    (if (pairp v) 999 -1))))))
      (loop-facts (- n 1) (+ acc r)))))
(def run () !try
  (list (nested-cr 0 2 3) (nested-cr 1 2 3) (nested-cr 2 2 3) (loop-facts 10 0)))'
diff_air "catch_loop_facts" "$catch_loop_src"
diff_air "catch_loop_facts_o2" "$catch_loop_src" "run" "-O2"
if [ "$(cat -- "$W/catch_loop_facts.air.out")" != "(25 199 201 30)" ]; then
  echo "FAIL: catch_loop_facts mismatch: $(cat -- "$W/catch_loop_facts.air.out")"
  exit 1
fi
echo "  [PASS] audit-regressions (C2, H2, H3, H4+M2, H5, M4, catch+loop)"

# 6h. Round 2 AIR verifier & x64 SIMD return regressions:
#   - h.catch-ret must reject FP/SIMD operands (f64, f32, vec) while accepting val
#   - x64 AIR backend must compile (vec f64 2) return alone and with 8 i64s without 'x64 MV return overflow'
cat > "$W/r2_catch_ok.airh" <<'EOF'
(air-module m_catch
  (attrs target-independent)
  (func catch_ok ((x val)) -> (val)
    (attrs (effects move hp trap noreturn) (caps))
    (block entry ((x val))
      (h.catch.enter (blk hblk))
      (h.catch-ret x))
    (block hblk ((hv val))
      (attrs handler)
      (ret hv))))
EOF
r2_cok=$("$COMP" --call xa-air-verify-str --file-arg "$W/r2_catch_ok.airh")
if [ "$r2_cok" != "(t nil)" ]; then
  echo "FAIL: R2 valid h.catch-ret failed verify: $r2_cok"
  exit 1
fi
for cty in f64 f32 "(vec f64 2)"; do
  cat > "$W/r2_catch_bad.airh" <<EOF
(air-module m_catch
  (attrs target-independent)
  (func catch_bad ((x $cty)) -> (val)
    (attrs (effects move hp trap noreturn) (caps))
    (block entry ((x $cty))
      (h.catch.enter (blk hblk))
      (h.catch-ret x))
    (block hblk ((hv val))
      (attrs handler)
      (ret hv))))
EOF
  r2_cbad=$("$COMP" --call xa-air-verify-str --file-arg "$W/r2_catch_bad.airh")
  case "$r2_cbad" in
    "(nil "*) ;;
    *) echo "FAIL: R2 h.catch-ret with $cty was not rejected: $r2_cbad"; exit 1 ;;
  esac
done

cat > "$W/r2_simd_ret.airl" <<'EOF'
(air-module m
  (func f_only () -> ((vec f64 2))
    (attrs (effects) (caps))
    (block entry ()
      (= (v (vec f64 2)) (v.broadcast (type (vec f64 2)) (f 1.5)))
      (ret v)))
  (func f_mv () -> (i64 i64 i64 i64 i64 i64 i64 i64 (vec f64 2))
    (attrs (effects) (caps))
    (block entry ()
      (= (v (vec f64 2)) (v.broadcast (type (vec f64 2)) (f 1.5)))
      (ret (i 0) (i 1) (i 2) (i 3) (i 4) (i 5) (i 6) (i 7) v)))
  (func caller () -> (f64)
    (attrs (effects trap) (caps))
    (block entry ()
      (= (v0 (vec f64 2)) (call f_only))
      (= ((a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64) (a5 i64) (a6 i64) (a7 i64) (v1 (vec f64 2))) (call f_mv))
      (= (r0 f64) (v.reduce v0))
      (= (r1 f64) (v.reduce v1))
      (= (s f64) (l.fadd r0 r1))
      (ret s))))
EOF

cat > "$W/r2_simd_ret_priv.airl" <<'EOF'
(air-module m_priv
  (attrs privileged)
  (func f_only () -> ((vec f64 2))
    (attrs (effects read write) (caps))
    (block entry ()
      (= (p ptr) (l.alloca (i 16)))
      (l.store (type f64) p (i 0) (f 1.5))
      (l.store (type f64) p (i 8) (f 4.25))
      (= (v (vec f64 2)) (v.load (type (vec f64 2)) p (i 0)))
      (ret v)))
  (func f_mv () -> (i64 i64 i64 i64 i64 i64 i64 i64 (vec f64 2))
    (attrs (effects read write) (caps))
    (block entry ()
      (= (p ptr) (l.alloca (i 16)))
      (l.store (type f64) p (i 0) (f 2.25))
      (l.store (type f64) p (i 8) (f 7.5))
      (= (v (vec f64 2)) (v.load (type (vec f64 2)) p (i 0)))
      (ret (i 10) (i 11) (i 12) (i 13) (i 14) (i 15) (i 16) (i 17) v)))
  (func caller () -> (f64)
    (attrs (effects read write trap) (caps))
    (block entry ()
      (= (v0 (vec f64 2)) (call f_only))
      (= ((a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64) (a5 i64) (a6 i64) (a7 i64) (v1 (vec f64 2))) (call f_mv))
      (= (p ptr) (l.alloca (i 16)))
      (v.store (type (vec f64 2)) p (i 0) v1)
      (= (l0 f64) (l.load (type f64) p (i 0)))
      (= (l1 f64) (l.load (type f64) p (i 8)))
      (= (r0 f64) (v.reduce v0))
      (= (sumi i64) (l.add a0 a7))
      (= (sumf f64) (l.cvt.f64.i64 sumi))
      (= (lsum f64) (l.fadd l0 l1))
      (= (s0 f64) (l.fadd r0 lsum))
      (= (s1 f64) (l.fadd s0 sumf))
      (ret s1))))
EOF

r2_sv1=$("$COMP" --call xa-air-verify-str --file-arg "$W/r2_simd_ret.airl")
r2_sv2=$("$COMP" --call xa-air-verify-str-priv --file-arg "$W/r2_simd_ret_priv.airl")
if [ "$r2_sv1" != "(t nil)" ] || [ "$r2_sv2" != "(t nil)" ]; then
  echo "FAIL: R2 simd_ret AIR verify failed: v1=$r2_sv1 v2=$r2_sv2"
  exit 1
fi
r2_ev1=$("$EVAL" --check-facts --file "$W/r2_simd_ret.airl" --call caller)
r2_ev2=$("$EVAL" --check-facts --file "$W/r2_simd_ret_priv.airl" --call caller)
if [ "$r2_ev1" != "6.0" ] || [ "$r2_ev2" != "42.5" ]; then
  echo "FAIL: R2 simd_ret eval mismatch: ev1=$r2_ev1 ev2=$r2_ev2"
  exit 1
fi

cat > "$W/r2_simd_drv.aln" <<'EOF'
(def test-x64-simd-ret (src)
  (let* ((pr (xa-air-parse-str src))
         (mod (if (car pr) (cdr pr) (error "parse")))
         (flm (->> (map)
                (xa-sb-put "f_only" (list "xfn_f_only" "xclo_f_only" 0))
                (xa-sb-put "f_mv" (list "xfn_f_mv" "xclo_f_mv" 0))
                (xa-sb-put "caller" (list "xfn_caller" "xclo_caller" 0))))
         (cmod0 (xa-cmod-new))
         (rfull (xa-be-x64-compile-mod-opts mod flm cmod0 nil t))
         (rfast (xa-be-x64-compile-mod-opts mod flm cmod0 t t)))
    (list (not (xa-air-err-p rfull))
          (not (xa-air-err-p rfast))
          (xa-be-x64-check-all-fns-ir (nth 0 (cdr rfull)) (xa-air-mod-funcs mod))
          (xa-be-x64-check-all-fns-ir (nth 0 (cdr rfast)) (xa-air-mod-funcs mod)))))
EOF
cat src/xa_compiler_all.aln "$W/r2_simd_drv.aln" > "$W/r2_comp_simd.aln"
"$ALIEN" --compiler "$COMP" --backend elf --file "$W/r2_comp_simd.aln" --out-elf "$W/r2_simd_drv" >/dev/null
r2_x64_1=$("$W/r2_simd_drv" --call test-x64-simd-ret --file-arg "$W/r2_simd_ret.airl")
r2_x64_2=$("$W/r2_simd_drv" --call test-x64-simd-ret --file-arg "$W/r2_simd_ret_priv.airl")
if [ "$r2_x64_1" != "(t t t t)" ] || [ "$r2_x64_2" != "(t t t t)" ]; then
  echo "FAIL: R2 x64 SIMD return compile failed: r1=$r2_x64_1 r2=$r2_x64_2"
  exit 1
fi
PASS_CNT=$((PASS_CNT + 1))

# 6i. Round 3: unique/reuse linearity verifier regression
#   - h.map.put.reuse on an operand with >1 uses must be rejected (not (t nil))
#   - linear reuse chain m0 -> m1 -> m2 -> m3 must verify as (t nil)
cat > "$W/r3_reuse_bad.airh" <<'EOF'
(air-module m_trig (attrs target-independent)
  (func f ((k1 val) (v1 val) (k2 val) (v2 val)) -> (val)
    (attrs (effects read write alloc move hp trap div) (caps))
    (block entry ((k1 val) (v1 val) (k2 val) (v2 val))
      (= (m0 val) (call.rt "rt_b_make_map"))
      (= (m1 val) (h.map.put m0 k1 v1) (facts unique))
      (= (m2 val) (h.map.put m1 k2 v2))
      (= (m3 val) (h.map.put.reuse m1 k1 v2))
      (ret m3))))
EOF
r3_rbad=$("$COMP" --call xa-air-verify-str --file-arg "$W/r3_reuse_bad.airh")
case "$r3_rbad" in
  "(nil "*) ;;
  *) echo "FAIL: R3 non-linear h.map.put.reuse was not rejected: $r3_rbad"; exit 1 ;;
esac

cat > "$W/r3_reuse_ok.airh" <<'EOF'
(air-module m_lin (attrs target-independent)
  (func f ((k1 val) (v1 val) (k2 val) (v2 val)) -> (val)
    (attrs (effects read write alloc move hp trap div) (caps))
    (block entry ((k1 val) (v1 val) (k2 val) (v2 val))
      (= (m0 val) (call.rt "rt_b_make_map"))
      (= (m1 val) (h.map.put m0 k1 v1) (facts unique))
      (= (m2 val) (h.map.put.reuse m1 k2 v2) (facts unique))
      (= (m3 val) (h.map.put.reuse m2 k1 v2))
      (ret m3))))
EOF
r3_rok=$("$COMP" --call xa-air-verify-str --file-arg "$W/r3_reuse_ok.airh")
if [ "$r3_rok" != "(t nil)" ]; then
  echo "FAIL: R3 linear reuse chain failed verify: $r3_rok"
  exit 1
fi
PASS_CNT=$((PASS_CNT + 1))

# 6j. Round 3 re-audit: lowered allocation unique facts & rt_fbip_vec_set (reuse t) gate
cat > "$W/r3_lowered_alloc_ok.airl" <<'EOF'
(air-module m_alloc_uniq
  (attrs privileged target-independent)
  (func f_ok ((x val) (f f64)) -> (val val val)
    (attrs (effects read write alloc move hp trap div) (caps))
    (block entry ((x val) (f f64))
      (= (p ptr) (l.alloc (i 24) (i 6152)))
      (l.store (type val) p (i 8) x)
      (l.store (type val) p (i 16) x)
      (= (v0 val) (l.tag p (i 1)) (facts unique))
      (= (v1 val) (call.rt "rt_b_vec" x x) (facts unique))
      (= (v2 val) (call.rt "rt_f64_box" f) (facts unique))
      (ret v0 v1 v2))))
EOF
r3_la_ok=$("$COMP" --call xa-air-verify-str-priv --file-arg "$W/r3_lowered_alloc_ok.airl")
if [ "$r3_la_ok" != "(t nil)" ]; then
  echo "FAIL: R3 lowered alloc chain unique verify failed: $r3_la_ok"
  exit 1
fi

cat > "$W/r3_fbip_noreuse.airl" <<'EOF'
(air-module m_fbip_bad
  (attrs privileged target-independent)
  (func f_bad ((x val)) -> (val)
    (attrs (effects read write alloc move hp trap div) (caps))
    (block entry ((x val))
      (= (v0 val) (call.rt "rt_b_vec" x) (facts unique))
      (= (idx val) (h.const (i 0)))
      (= (v1 val) (call.rt "rt_fbip_vec_set" v0 idx x) (facts unique))
      (ret v1))))
EOF
r3_fb_bad=$("$COMP" --call xa-air-verify-str-priv --file-arg "$W/r3_fbip_noreuse.airl")
case "$r3_fb_bad" in
  "(nil "*) ;;
  *) echo "FAIL: R3 rt_fbip_vec_set without (reuse t) was not rejected: $r3_fb_bad"; exit 1 ;;
esac

cat > "$W/r3_fbip_reuse.airl" <<'EOF'
(air-module m_fbip_ok
  (attrs privileged target-independent)
  (func f_ok ((x val)) -> (val)
    (attrs (effects read write alloc move hp trap div) (caps))
    (block entry ((x val))
      (= (v0 val) (call.rt "rt_b_vec" x) (facts unique))
      (= (idx val) (h.const (i 0)))
      (= (v1 val) (call.rt "rt_fbip_vec_set" v0 idx x) (facts unique) (reuse t))
      (ret v1))))
EOF
r3_fb_ok=$("$COMP" --call xa-air-verify-str-priv --file-arg "$W/r3_fbip_reuse.airl")
if [ "$r3_fb_ok" != "(t nil)" ]; then
  echo "FAIL: R3 rt_fbip_vec_set with (reuse t) failed verify: $r3_fb_ok"
  exit 1
fi
PASS_CNT=$((PASS_CNT + 1))

# 6k. C-gap optimization regressions:
#   - bytes-u64-at / bytes-i64-at BigInt returns must not be assumed fixnum
#   - tag-CSE must not reuse l.val.bits across moving-GC safepoints (h.clo.new / h.arena.exit)
#   - -O2 vlin sibling reads must preserve -O1 == -O2 parity, and rlin/mlin must pass --emit-air verify
#   - direct call return-type facts must not emit illegal (kind list)/(kind number)
#   - inline rt_b_numberp must reject f64 (1.5) while accepting fixnum/bigint
cat > "$W/cgap_reg.aln" <<'EOF'
(def make8 () (bytes-patch-u32 "aaaaaaaa" 4 2147483648))
(def test-u64 (s) (let ((u (bytes-u64-at s 0))) (list u (+ u 1))))
(def test-i64 (s) (let ((v (bytes-i64-at s 0))) (list v (+ v 1) (< v 0))))
(def force-gc-clo (x y n)
  (if (pairp x)
    (let ((c (lambda (z) (cons y (cons n z)))))
      (if (eq x y) c 'broken-clo))
    'not-pair))
(def gc-loop (i live)
  (if (fx>= i 4000) 'all-ok
    (let* ((p (cons i live)) (r (force-gc-clo p p i)))
      (if (eq r 'broken-clo) (list 'broken-clo-at i)
        (gc-loop (fx+ i 1) (cons i live))))))
(def- vlin-sib (v i)
  (if (fx>= i 3) v (vlin-sib (vec-set v i 99) (fx+ i (vec-ref v i)))))
(def- mlin-ok (m i)
  (if (fx>= i 3) m (mlin-ok (map-put m i i) (fx+ i 1))))
(def- rlin-ok (i acc)
  (if (fx<= i 0) (reverse acc) (rlin-ok (fx- i 1) (cons i acc))))
(def ret-list (x) -> list (cons x nil))
(def ret-num (x) -> number x)
(def main ()
  (let ((s (make8)))
    (list
      (test-u64 s)
      (test-i64 s)
      (gc-loop 0 nil)
      (vlin-sib (vec 1 2 3) 0)
      (map-len (mlin-ok (map) 0))
      (rlin-ok 3 nil)
      (ret-list 7)
      (ret-num 42)
      (numberp 1.5)
      (numberp 42)
      (numberp (bytes-u64-at s 0)))))
EOF
"$ALIEN" --compiler "$COMP" --file "$W/cgap_reg.aln" -O2 --emit-air > "$W/cgap_reg.airh"
"$ALIEN" --compiler "$COMP" --backend elf -O1 --file "$W/cgap_reg.aln" --out-elf "$W/cgap_elf_o1"
"$ALIEN" --compiler "$COMP" --backend air -O1 --file "$W/cgap_reg.aln" --out-elf "$W/cgap_air_o1"
"$ALIEN" --compiler "$COMP" --backend air -O2 --file "$W/cgap_reg.aln" --out-elf "$W/cgap_air_o2"
cgap_ref=$("$W/cgap_elf_o1" --gc-size 65536 --call main)
cgap_o1=$("$W/cgap_air_o1" --gc-size 65536 --call main)
cgap_o2=$("$W/cgap_air_o2" --gc-size 65536 --call main)
if [ "$cgap_ref" != "$cgap_o1" ] || [ "$cgap_ref" != "$cgap_o2" ]; then
  echo "FAIL: cgap_reg mismatch:"
  echo "  elf-O1: $cgap_ref"
  echo "  air-O1: $cgap_o1"
  echo "  air-O2: $cgap_o2"
  exit 1
fi
echo "  [PASS] cgap-regressions (u64/i64 bigint, tag-cse moving-GC, vlin/mlin/rlin verify+parity, ret-list/num, numberp)"
PASS_CNT=$((PASS_CNT + 1))

echo "air m3 selftest ok (air-opt selftest + $PASS_CNT differential/fixed-point/bench/dos/audit checks)"
exit 0
