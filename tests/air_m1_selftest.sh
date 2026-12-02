#!/bin/sh
# air_m1_selftest.sh -- End-to-end AIR Milestone 1 gate:
#   1. Lowering + Verify + Round-trip + MIR RA (x64 + a64) + 100-blk/1000-vreg stress bench.
#   2. Live Differential Oracle: Native x86-64 ELF == AST -> AIR-H -> AIR Verify -> alien-air-eval --check-facts
#      across 11 real ALIEN programs (incl. self-TCO, mutual TCO, BigInt, vec/str/map, values/mv-let,
#      with-arena, dynamic cross-function catch-return, and div0/error trap parity).
# Usage: sh tests/air_m1_selftest.sh [work-dir]
set -eu
COMP="${COMPILER:-build/alien-compiler}"
EVAL="${AIR_EVAL:-build/alien-air-eval}"
OWN_W=0
if [ -n "${1:-}" ]; then
  W="$1"
  mkdir -p -- "$W"
else
  W=$(mktemp -d "${TMPDIR:-/tmp}/air-m1-selftest.XXXXXX")
  OWN_W=1
fi
cleanup() { [ "$OWN_W" = 1 ] && rm -rf -- "$W" || true; }
trap cleanup EXIT
trap 'exit 1' HUP INT TERM

sh tests/alien_s_gen_lowered.sh --assembled >/dev/null || { echo "FAIL: src/xa_compiler_all.aln is stale (run make assemble)"; exit 1; }
case "$W" in *\"*|*\\*) echo "FAIL: temp dir '$W' contains quote or backslash" >&2; exit 1 ;; esac
[ -x "$COMP" ] || { echo "FAIL: missing $COMP (run make compiler)"; exit 1; }
[ -x "$EVAL" ] || { echo "FAIL: missing $EVAL (run make tools)"; exit 1; }

cat src/xa_compiler_all.aln tests/air_m1_selftest.aln > "$W/air_m1_all.aln"
"$COMP" --call xa-compile-to-elf-packed --aln-file-arg "$W/air_m1_all.aln" --out-elf "$W/air_m1_bin" >/dev/null

# 1. Run lowering + verify + RA + bench self-test
rc=0
"$W/air_m1_bin" --call xa-air-m1-selftest > "$W/st.out" 2>&1 || rc=$?
st_out=$(cat -- "$W/st.out")
if [ "$rc" != 0 ] || [ "$st_out" != '"ok"' ]; then
  echo "FAIL: xa-air-m1-selftest (rc=$rc): $st_out"
  exit 1
fi

# 2. Live differential oracle: Native x86-64 vs AST -> AIR-H -> alien-air-eval --check-facts
diff_ok() {
  name="$1"
  src="$2"
  printf '%s\n' "$src" > "$W/$name.aln"
  "$COMP" --call xa-compile-to-elf-packed --aln-file-arg "$W/$name.aln" --out-elf "$W/$name.elf" >/dev/null
  nat_out=$("$W/$name.elf" --call run)
  "$W/air_m1_bin" --call xa-air-m1-lower-to-file --args "(\"$W/$name.aln\" \"$W/$name.air\")" >/dev/null
  air_out=$("$EVAL" --check-facts --file "$W/$name.air" --call run)
  if [ "$nat_out" != "$air_out" ]; then
    echo "FAIL: diff $name mismatch:"
    echo "  native:   $nat_out"
    echo "  air-eval: $air_out"
    exit 1
  fi
}

diff_trap() {
  name="$1"
  kind="$2"
  src="$3"
  printf '%s\n' "$src" > "$W/$name.aln"
  "$COMP" --call xa-compile-to-elf-packed --aln-file-arg "$W/$name.aln" --out-elf "$W/$name.elf" >/dev/null
  nat_rc=0
  "$W/$name.elf" --call run >"$W/$name.nat.err" 2>&1 || nat_rc=$?
  if [ "$nat_rc" -le 0 ] || [ "$nat_rc" -ge 126 ]; then
    echo "FAIL: diff_trap $name: native exited $nat_rc (expected runtime error 1..125)"
    exit 1
  fi
  "$W/air_m1_bin" --call xa-air-m1-lower-to-file --args "(\"$W/$name.aln\" \"$W/$name.air\")" >/dev/null
  "$EVAL" --check-facts --expect-trap "$kind" --file "$W/$name.air" --call run >/dev/null || {
    echo "FAIL: diff_trap $name: air-eval did not trap $kind"
    exit 1
  }
}

diff_ok "sum_list" '
(def sum-list (xs acc)
  (if (pairp xs) (sum-list (cdr xs) (+ acc (car xs))) acc))
(def run () (sum-list (list 1 2 3 4 5 6 7 8 9 10) 0))'

diff_ok "mutual_tco" '
(def my-even (n) (if (fx= n 0) t (my-odd (fx- n 1))))
(def my-odd (n) (if (fx= n 0) nil (my-even (fx- n 1))))
(def run () (list (my-even 2000) (my-odd 2000) (my-odd 1999)))'

diff_ok "let_shadow_pipe" '
(def inc (x) (fx+ x 1))
(def dbl (x) (fx* x 2))
(def run ()
  (let ((x 10) (y 20))
    (let ((x y) (y x))
      (let* ((a (fx- x y))
             (b (->> a inc dbl inc)))
        (list x y a b)))))'

diff_ok "cond_and_or_case" '
(def classify (k)
  (case k
    ((0 1) (quote small))
    ((2 3) (quote mid))
    ("hi" (quote greet))
    ((nil) (quote empty))
    (else (quote other))))
(def run ()
  (list
    (cond ((fx< 5 2) (quote no)) ((and 7 9)) (else (quote bad)))
    (or nil nil 42 99)
    (and 1 2 nil 4)
    (classify 0) (classify 3) (classify "hi") (classify nil) (classify 9)))'

diff_ok "fx_and_bigint" '
(def fact (n acc)
  (if (<= n 1) acc (fact (- n 1) (* acc n))))
(def run ()
  (list
    (fact 25 1)
    (fxand (fxor 5 10) 12)
    (fxshl 3 4)
    (fxshr -16 2)
    (fx/ -7 2)
    (fxmod -7 2)))'

diff_ok "vec_str_map" '
(def run ()
  (let* ((v0 (vec 10 20 30))
         (v1 (vec-set v0 1 99))
         (s (cat "al" "ien"))
         (m0 (put (put (map) (quote a) 1) (quote b) 2)))
    (list (vec-len v1) (vec-ref v0 1) (vec-ref v1 1)
          (string-length s) (char-code-at s 0)
          (get m0 (quote a)) (get m0 (quote b)))))'

diff_ok "mv_values" '
(def divmod2 (a b) (values (fx/ a b) (fxmod a b)))
(def run ()
  (mv-let (q r) (divmod2 47 5)
    (list q r (fx+ (fx* q 5) r))))'

diff_ok "with_arena" '
(def build-rev (n acc)
  (if (fx<= n 0) acc (build-rev (fx- n 1) (cons n acc))))
(def run ()
  (with-arena
    (let ((xs (build-rev 5 nil)))
      (cons (car xs) (car (cdr xs))))))'

diff_ok "catch_return" '
(def helper (n)
  (if (fx= n 3) (return-val (fx+ n 100)) (helper (fx+ n 1))))
(def relay (n) (helper n))
(def run ()
  (catch-return (relay 0)))'

cat > "$W/catch_exact.aln" <<'ALN'
(def escape (x) (return-val (values x nil)))
(def relay (x) (escape x))
(def one (x) x)
(def two (x) (values x nil))
(def escape-call (f x) !dyn (return-val (f x)))
(def run () (catch-return (relay 17)))
(def run-normal () (catch-return (one 21)))
(def run-call-one () !dyn (catch-return (escape-call one 23)))
(def run-call-two () !dyn (catch-return (escape-call two 25)))
(def run-nested () (catch-return (catch-return (relay 27))))
(def run-let () (let ((x 29)) (catch-return (one x))))
(def run-tail-if () (if t (catch-return (relay 31)) (one 0)))
(def run-join (flag) (catch-return (if flag (one 33) (values 35 nil))))
(def run-cond (flag) (catch-return (cond (flag (one 40)) (t (values 41 nil)))))
(def run-case (flag) (catch-return (case flag ((1) (one 40)) (else (values 41 nil)))))
(def run-switch (flag)
  (catch-return (case flag ((1) (one 40)) ((2) 2) ((3) 3) ((4) 4) (else (values 41 nil)))))
(def run-and (flag) (catch-return (and flag (one 40) (values 41 nil))))
(def run-or (flag) (catch-return (or flag (one nil) (values 41 nil))))
(def run-arena (flag f) !dyn
  (with-arena (if flag (f (cons 40 nil)) (values (cons 41 nil) nil))))
(def run-arena-default (flag) !dyn (run-arena flag one))
(def run-catch-arena (flag)
  (catch-return (with-arena (if flag (one 40) (values 41 nil)))))
ALN
"$W/air_m1_bin" --call xa-air-m1-lower-to-file --args "(\"$W/catch_exact.aln\" \"$W/catch_exact.air\")" >/dev/null
for entry in run run-normal run-call-one run-call-two run-nested run-let run-tail-if; do
  case "$entry" in
    run) expected="(values 17 nil)" ;;
    run-normal) expected="21" ;;
    run-call-one) expected="23" ;;
    run-call-two) expected="(values 25 nil)" ;;
    run-nested) expected="(values 27 nil)" ;;
    run-let) expected="29" ;;
    run-tail-if) expected="(values 31 nil)" ;;
  esac
  catch_out=$("$EVAL" --check-facts --file "$W/catch_exact.air" --call "$entry")
  if [ "$catch_out" != "$expected" ]; then
    echo "FAIL: catch_return $entry expected $expected, got $catch_out"
    exit 1
  fi
done
for branch in t nil; do
  if [ "$branch" = t ]; then expected="33"; else expected="(values 35 nil)"; fi
  catch_out=$("$EVAL" --check-facts --file "$W/catch_exact.air" --call run-join --args "($branch)")
  if [ "$catch_out" != "$expected" ]; then
    echo "FAIL: catch_return if join expected $expected, got $catch_out"
    exit 1
  fi
done
for fixture in   "run-cond|t|40" "run-cond|nil|(values 41 nil)"   "run-case|1|40" "run-case|0|(values 41 nil)"   "run-switch|1|40" "run-switch|0|(values 41 nil)"   "run-and|nil|nil" "run-and|t|(values 41 nil)"   "run-or|40|40" "run-or|nil|(values 41 nil)"   "run-arena-default|t|(40)" "run-arena-default|nil|(values (41) nil)"   "run-catch-arena|t|40" "run-catch-arena|nil|(values 41 nil)"; do
  entry=${fixture%%|*}
  tail=${fixture#*|}
  args=${tail%%|*}
  expected=${tail#*|}
  catch_out=$("$EVAL" --check-facts --file "$W/catch_exact.air" --call "$entry" --args "($args)")
  if [ "$catch_out" != "$expected" ]; then
    echo "FAIL: $entry expected $expected, got $catch_out"
    exit 1
  fi
done

diff_trap "trap_div0" "div0" '
(def run () (fx/ 10 0))'

diff_trap "trap_error" "user" '
(def run () (error "boom"))'

diff_ok "shadow_lisp1" '
(def f10 (x) (fx+ x 10))
(def alt (x) (fx+ x 1))
(def myloop (x) !dyn (let ((myloop alt)) (myloop x)))
(def car (x) (fx+ x 1))
(def run () !dyn
  (list (let ((+ f10)) (+ 5)) (myloop 5) (car 5)))'

diff_ok "cond_term_and_mv" '
(def cond-term (a)
  (catch-return
    (let ((r (cond (a 10) ((return-val 99) 20) (t 30))))
      (fx+ r 1))))
(def cond-mv (c) (cond (c (values 1 2)) (t (values 3 4))))
(def wrap-mv (c) (cond-mv c))
(def run ()
  (mv-let (a b) (wrap-mv t)
    (list (cond-term t) (cond-term nil) a b)))'

diff_ok "catch_nonmain_mv" '
(def throw-mv () (return-val (values 10 20)))
(def catcher ()
  (mv-let (a b) (catch-return (throw-mv) (values 1 2))
    (list a b)))
(def enclosed-mv ()
  (mv-let (a b) (catch-return (return-val (values 7 8)) (values 1 2))
    (list a b)))
(def run () (list (catcher) (enclosed-mv)))'

diff_ok "bigint_eq_and_case" '
(def f-else (else k) (case k (1 (quote a)) (else (quote b))))
(def run ()
  (list
    (= (* 1000000000000 1000000000000) (* 1000000000000 1000000000000))
    (case 0 (1 (quote a)) (otherwise (quote b)))
    (f-else 99 2)
    (case (+ 99999999999999999999 1) (100000000000000000000 (quote yes)) (else (quote no)))))'

diff_ok "thread_ltr" '
(def f (a x) (fx+ a x))
(def run () (catch-return (->> (return-val 1) (f (return-val 2)))))'

diff_ok "poly_put" '
(def run ()
  (let* ((v1 (put (vec 10 20 30) 1 99))
         (m1 (put (map) (quote k) 7)))
    (list (vec-ref v1 0) (vec-ref v1 1) (vec-ref v1 2) (get m1 (quote k)))))'

diff_ok "frozen_eq" '
(def qlist () (quote (1 2)))
(def qflt () 1.5)
(def run () (list (eq (qlist) (qlist)) (equal (qflt) (qflt)) (qflt)))'

diff_ok "typed_guards_ok" '
(def add2 ((x i64) (y i64)) -> i64 (fx+ x y))
(def run () (add2 20 22))'

diff_trap "trap_num_eq_type" "type" '
(def run () (= nil nil))'

diff_trap "trap_fx_eq_type" "type" '
(def run () (fx= nil nil))'

diff_trap "trap_fx_lt_bigint" "type" '
(def run () (fx< (* 1000000000000 1000000000000) (* 2000000000000 1000000000000)))'

diff_trap "trap_param_guard" "type" '
(def need-pair ((p (pair i64 i64))) 42)
(def dyn-box (flag) (if flag 99 (cons 1 2)))
(def run () (need-pair (dyn-box t)))'

echo "air m1 selftest ok (RA + 23 native-vs-AIR differential tests)"
exit 0
