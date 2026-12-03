#!/bin/sh
# air_m4a_selftest.sh -- End-to-end AIR Milestone 4a gate:
#   1. Unit self-tests: xa-air-m4a-selftest, xa-be-x64-selftest, xa-air-rt-selftest, alien-air-eval --self-test.
#   2. Live standalone M4a portable-runtime x86-64 ELF64 execution & --backend elf parity:
#      - Fixnum arithmetic, floored div/mod, bitwise, shifts, comparisons
#      - Pairs, lists, dotted tails, car/cdr, cons, list, length, nth, reverse, append, quoted data across GC
#      - Strings (UTF-8, NUL bytes, len, byte/char-code-at/char-code, cat/string-append, substring, downcase, equal, str/sym/int)
#      - Symbols (case-folded interning, |nil|, symbol-to-string, surviving GC)
#      - Vectors (vec, vec-len, vec-ref, vec-set immutable/alias-safe, polymorphic len/at/put)
#      - Wide calls (32 args + 11 args with live GC roots), 120K self-TCO, case/cond/and/or/let*
#      - Runtime traps & exact error messages (Expected integer, Division by zero, Expected pair, Index out of bounds, len expects ...)
#      - Aggressive 64KB Cheney GC stress test (-s 65536 + --gc-size 65536, >500KB allocations + rt_gc_grow_for + rt_gc_sweep_syms)
#      - Standalone origin/arm64 source corpus on x86-64 via M4a portable runtime
# Usage: sh tests/air_m4a_selftest.sh [work-dir]
set -eu

COMP="${COMPILER:-build/alien-compiler}"
ALIEN="${ALIEN:-build/alien}"
EVAL="${AIR_EVAL:-build/alien-air-eval}"
OWN_W=0
if [ -n "${1:-}" ]; then
  W="$1"
  mkdir -p -- "$W"
else
  W=$(mktemp -d "${TMPDIR:-/tmp}/air-m4a-selftest.XXXXXX")
  OWN_W=1
fi
cleanup() { [ "$OWN_W" = 1 ] && rm -rf -- "$W" || true; }
trap cleanup EXIT
trap 'exit 1' HUP INT TERM

sh tests/alien_s_gen_lowered.sh --assembled >/dev/null || {
  echo "FAIL: src/xa_compiler_all.aln is stale (run make assemble)"
  exit 1
}
[ -x "$COMP" ] || { echo "FAIL: missing $COMP (run make compiler)"; exit 1; }
[ -x "$ALIEN" ] || { echo "FAIL: missing $ALIEN (run make tools)"; exit 1; }
[ -x "$EVAL" ] || { echo "FAIL: missing $EVAL (run make tools)"; exit 1; }

PASS_CNT=0

run_unit_selftest() {
  fn="$1"
  rc=0
  out=$("$COMP" --call "$fn" 2>&1) || rc=$?
  case "$out" in
    t|"(t "*) ;;
    *)
      echo "FAIL: $fn (rc=$rc): $out"
      exit 1
      ;;
  esac
  if [ "$rc" != 0 ]; then
    echo "FAIL: $fn (rc=$rc): $out"
    exit 1
  fi
  PASS_CNT=$((PASS_CNT + 1))
}

# 1. Unit self-tests
run_unit_selftest xa-air-m4a-selftest
run_unit_selftest xa-be-x64-selftest
run_unit_selftest xa-air-rt-selftest

eval_out=$("$EVAL" --self-test 2>&1) || {
  echo "FAIL: $EVAL --self-test: $eval_out"
  exit 1
}
case "$eval_out" in
  *"70/70 passed"*) ;;
  *)
    echo "FAIL: $EVAL --self-test unexpected output: $eval_out"
    exit 1
    ;;
esac
PASS_CNT=$((PASS_CNT + 1))

# Helper: compile via --backend elf and xa-compile-air-m4a-elf-packed, run both, compare exact stdout + rc
diff_m4a() {
  name="$1"
  src="$2"
  gc_flag="${3:-}"
  printf '%s\n' "$src" > "$W/$name.aln"
  "$ALIEN" --compiler "$COMP" --backend elf --file "$W/$name.aln" --out-elf "$W/$name.elf" >/dev/null
  "$COMP" --call xa-compile-air-m4a-elf-packed --aln-file-arg "$W/$name.aln" --out-elf "$W/$name.m4a" >/dev/null

  elf_rc=0
  m4a_rc=0
  if [ -n "$gc_flag" ]; then
    # shellcheck disable=SC2086
    "$W/$name.elf" $gc_flag -- >"$W/$name.elf.out" 2>"$W/$name.elf.err" || elf_rc=$?
    # shellcheck disable=SC2086
    "$W/$name.m4a" $gc_flag -- >"$W/$name.m4a.out" 2>"$W/$name.m4a.err" || m4a_rc=$?
  else
    "$W/$name.elf" >"$W/$name.elf.out" 2>"$W/$name.elf.err" || elf_rc=$?
    "$W/$name.m4a" >"$W/$name.m4a.out" 2>"$W/$name.m4a.err" || m4a_rc=$?
  fi

  if [ "$elf_rc" != "$m4a_rc" ]; then
    echo "FAIL: $name exit code mismatch (elf=$elf_rc m4a=$m4a_rc)"
    echo "  elf err: $(cat -- "$W/$name.elf.err")"
    echo "  m4a err: $(cat -- "$W/$name.m4a.err")"
    exit 1
  fi
  if ! cmp -s "$W/$name.elf.out" "$W/$name.m4a.out"; then
    echo "FAIL: $name stdout mismatch:"
    echo "  elf: $(cat -- "$W/$name.elf.out")"
    echo "  m4a: $(cat -- "$W/$name.m4a.out")"
    exit 1
  fi
  PASS_CNT=$((PASS_CNT + 1))
}

# Helper: compile & assert exact M4a error + parity exit code
diff_m4a_err() {
  name="$1"
  expected_err="$2"
  src="$3"
  oracle_backend="${4:-elf}"
  printf '%s\n' "$src" > "$W/$name.aln"
  "$ALIEN" --compiler "$COMP" --backend "$oracle_backend" --file "$W/$name.aln" --out-elf "$W/$name.elf" >/dev/null
  "$COMP" --call xa-compile-air-m4a-elf-packed --aln-file-arg "$W/$name.aln" --out-elf "$W/$name.m4a" >/dev/null

  elf_rc=0
  "$W/$name.elf" >"$W/$name.elf.out" 2>"$W/$name.elf.err" || elf_rc=$?
  m4a_rc=0
  "$W/$name.m4a" >"$W/$name.m4a.out" 2>"$W/$name.m4a.err" || m4a_rc=$?

  if [ "$elf_rc" != 1 ] || [ "$m4a_rc" != 1 ]; then
    echo "FAIL: $name expected exit 1 on both (elf=$elf_rc m4a=$m4a_rc)"
    echo "  elf err: $(cat -- "$W/$name.elf.err")"
    echo "  m4a err: $(cat -- "$W/$name.m4a.err")"
    exit 1
  fi
  printf '%s\n' "$expected_err" > "$W/$name.exp.err"
  if ! cmp -s "$W/$name.exp.err" "$W/$name.m4a.err"; then
    echo "FAIL: $name m4a stderr mismatch:"
    echo "  expected: $expected_err"
    echo "  got:      $(cat -- "$W/$name.m4a.err")"
    exit 1
  fi
  if ! grep -Fq -- "$expected_err" "$W/$name.elf.err"; then
    echo "FAIL: $name elf stderr did not contain '$expected_err':"
    cat -- "$W/$name.elf.err"
    exit 1
  fi
  PASS_CNT=$((PASS_CNT + 1))
}

# 2a. Fixnum arithmetic, floored div/mod, bitwise, shifts, comparisons
diff_m4a "m4a_fixnums" '
(def as-box (x) x)
(print (+) (+ 10 20 30) (- 5) (- 100 30 15) (*) (* 2 3 7))
(print (fx+ 1 2) (fx- 10 3) (fx* -6 7))
(print (fx/ 7 3) (fx/ -7 3) (fx/ 7 -3) (fx/ -7 -3))
(print (fxmod 7 3) (fxmod -7 3) (fxmod 7 -3) (fxmod -7 -3))
(print (/ (as-box -7) (as-box 3)) (mod (as-box -7) (as-box 3)))
(print (fxand 255 15) (fxor 8 4) (fxxor 15 9) (fxshl 3 5) (fxshr -64 3))
(print (< 1 2) (<= 2 2) (> 3 2) (>= 3 3) (= 5 5) (fx< -5 5) (fx>= -5 -5))
(print (fx< (as-box -10) (as-box 10)) (= (as-box 42) (as-box 42)))
'

# 2b. Pairs, lists, dotted tails, car/cdr, quoted data surviving 250+ GC flips
diff_m4a "m4a_lists_quotes" '
(def- keep-quote ((n i64) held)
  (if (fx< n 1) held (let ((d (cons 1 2))) (keep-quote (fx- n 1) held))))
(def- make-seq ((n i64) acc)
  (if (<= n 0) acc (make-seq (- n 1) (cons n acc))))
(print (car nil) (cdr nil) (car (cons 11 22)) (cdr (cons 11 22)))
(print (cadr (list 1 2 3)) (cddr (list 1 2 3 4)))
(print (length (list 1 2 3)) (length (cons 10 (cons 20 30))) (length nil))
(print (nth -1 (list 10 20)) (nth 0 (list 10 20)) (nth 1 (list 10 20)) (nth 5 (list 10 20)))
(print (reverse (list 1 2 3 4)) (append) (append (list 1 2) (list 3 4) (list 5)))
(print (keep-quote 250 (quote ("quoted" (tag . -5) #(1 2 3) |MiX|))))
(print (equal (make-seq 40 nil) (reverse (reverse (make-seq 40 nil)))))
' "--gc-size 65536"

# 2c. Strings (UTF-8, NUL bytes, byte/char-code/char-code-at, cat, substring, downcase, equal, str/sym/int)
diff_m4a "m4a_strings" '
(print "hello" "" "λ!" "A\000B")
(print (len "") (len "λ!") (string-length "A\000B"))
(print (char-code "A") (char-code "") (byte "λa" 0) (byte "λa" -1) (char-code-at "λa" -3))
(print (cat) (cat "ab" "" "cd") (string-append "λ" "-" "ω"))
(print (substring "abcdef" 1 4) (substring "abcdef" -3 -1) (substring "abcdef" 4 2))
(print (string-downcase "HeLLo-123!"))
(print (string-ref "λa" 0) (string-ref "λa" -1))
(print (equal "abc" (cat "a" "bc")) (equal "abc" "abd") (equal "" ""))
(print (str 0) (str -42) (str (list 1 "a\"b\\c" (quote Foo) t nil)))
(print (int 123) (int "  -987abc"))
'

# 2d. Symbols (case-folded interning, |nil|, symbol-to-string, surviving GC)
diff_m4a "m4a_symbols" '
(def- churn-syms ((n i64) kept)
  (if (<= n 0)
    kept
    (let ((tmp (sym (cat "temp_" (str n)))))
      (churn-syms (- n 1) kept))))
(def as-box (x) x)
(let* ((s1 (quote ALpha))
       (s2 (sym "alpha"))
       (s3 (string-to-symbol "ALPHA"))
       (st1 (sym "T"))
       (st2 (sym "t"))
       (kept (churn-syms 300 (list s1 (quote |nil|) st1))))
  (print (eq s1 s2) (eq s2 s3) (symbolp s1) (symbolp t) (symbolp |nil|) (null |nil|))
  (print (eq st1 t) (eq st2 t) (symbol-to-string (as-box t)) (symbol-to-string (as-box |nil|)) (symbol-to-string s1))
  (print (equal kept (list (quote alpha) (as-box nil) t))))
' "--gc-size 65536"

# 2e. Vectors & polymorphic len/at/put (immutable copy, alias-safe, negative indices)
diff_m4a "m4a_vectors" '
(def- keep-vec ((n i64) v)
  (if (<= n 0) v (let ((junk (vec 0 1 2 3 4))) (keep-vec (- n 1) v))))
(let* ((v0 (vec))
       (v1 (vec 10 20 30))
       (v2 (vec-set v1 -1 (keep-vec 150 "ok")))
       (v3 (put v2 0 99))
       (v4 (vec-set (vec 7) 0 (vec 8))))
  (print v0 v1 v2 v3 v4)
  (print (vec-len v0) (vec-len v1) (len v1) (len "λ") (len (list 1 2)) (len nil))
  (print (vec-ref v1 0) (vec-ref v1 -1) (at v3 0) (at v3 -1) (at "λa" -1) (at (list 5 6) 1))
  (print (vecp v1) (vecp (cons 1 2)) (equal v1 (vec 10 20 30))))
' "--gc-size 65536"

# 2f. Wide calls (32 args + 11 args with live GC roots), 120K self-TCO, case/cond/and/or/let*
diff_m4a "m4a_wide_tco_ctrl" '
(def- tco-loop ((n i64) acc)
  (if (<= n 0) acc (tco-loop (- n 1) (+ acc 1))))
(def- churn ((v i64)) (car (cons (car (cons v nil)) nil)))
(def- wide11 (p0 a b c d e f g p8 p9 v p11)
  (let ((x (churn v)))
    (if (and (= (cdr p0) x) (= (cdr p8) x) (= (cdr p9) x) (= (cdr p11) x))
      (car p9)
      "bad")))
(def wide32 (a01 a02 a03 a04 a05 a06 a07 a08 a09 a10 a11 a12 a13 a14 a15 a16
             a17 a18 a19 a20 a21 a22 a23 a24 a25 a26 a27 a28 a29 a30 a31 a32)
  (+ a01 a07 a08 a16 a24 a32))
(def- test-case (v)
  (case v
    ((alpha beta) "sym")
    ((0 -1) "int")
    (("λ" "x") "str")
    ((nil) "nil")
    (else "other")))
(print (tco-loop 120000 0))
(let ((live (cons "wide-ok" 77)))
  (print (wide11 live 1 2 3 4 5 6 7 live live (churn 77) live)))
(print (wide32 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16
               17 18 19 20 21 22 23 24 25 26 27 28 29 30 31 32))
(print (test-case (quote ALPHA)) (test-case -1) (test-case "λ") (test-case nil) (test-case 99))
(print (let ((t nil)) (cond (t "bad") (else "local-t"))))
(print (and 1 2 3) (and 1 nil 3) (or nil nil 42) (or))
' "--gc-size 65536"

# 2g. Aggressive 64KB Cheney GC stress test (>500KB allocations + rt_gc_grow_for + rt_gc_sweep_syms)
diff_m4a "m4a_gc_stress" '
(def- build-tree ((d i64))
  (if (<= d 0)
    (cons "leaf" (vec 1 2 3))
    (cons (build-tree (- d 1)) (build-tree (- d 1)))))
(def- tree-sum (tr)
  (if (stringp (car tr))
    (+ (vec-ref (cdr tr) 0) (vec-ref (cdr tr) 1) (vec-ref (cdr tr) 2))
    (+ (tree-sum (car tr)) (tree-sum (cdr tr)))))
(def- alloc-churn ((n i64) kept-list)
  (if (<= n 0)
    kept-list
    (let* ((s (cat "item_" (str n)))
           (sy (sym s))
           (v (vec n s sy (list n (+ n 1))))
           (d (cons v (cons (str n) nil))))
      (if (= (mod n 50) 0)
        (alloc-churn (- n 1) (cons (list n s sy v) kept-list))
        (alloc-churn (- n 1) kept-list)))))
;; Build a live tree (>100KB -> forces rt_gc_grow_for from 64KB!), plus 1500 rounds of churn (>500KB dead + live)!
(let* ((big-tree (build-tree 10))
       (kept (alloc-churn 1500 (list (quote sentinel))))
       (s1 (sym "ITEM_50"))
       (s2 (sym "ITEM_1500")))
  (print (tree-sum big-tree) (len kept) (eq s1 (nth 2 (car (reverse (cdr (reverse kept)))))) (symbol-to-string s2)))
' "--gc-size 65536"

# Verify -s 65536 short flag also works on M4a standalone ELF
"$W/m4a_gc_stress.m4a" -s 65536 >"$W/m4a_gc_short.out" 2>"$W/m4a_gc_short.err"
cmp -s "$W/m4a_gc_stress.elf.out" "$W/m4a_gc_short.out" || {
  echo "FAIL: m4a_gc_stress -s 65536 mismatch"
  exit 1
}
PASS_CNT=$((PASS_CNT + 1))

# 2g2. CRITICAL-1 regression: live root registers across rt_gc_grow_for via vec/str/cons on 64KB heap
diff_m4a "m4a_grow_gc_roots" '
(def- grow-tree ((d i64))
  (if (<= d 0)
    (cons "leaf" (vec 1 2 3 4))
    (cons (grow-tree (- d 1)) (grow-tree (- d 1)))))
(def- grow-sum (tr)
  (if (stringp (car tr))
    (+ (vec-ref (cdr tr) 0) (vec-ref (cdr tr) 1) (vec-ref (cdr tr) 2) (vec-ref (cdr tr) 3))
    (+ (grow-sum (car tr)) (grow-sum (cdr tr)))))
(def- hold-roots-across-grow (a b c)
  (let* ((big1 (grow-tree 11))
         (v-live (vec a b c big1))
         (s-live (str (list a b c)))
         (p-live (cons a (cons b c)))
         (big2 (grow-tree 11)))
    (list (grow-sum big1) (grow-sum big2)
          (equal a (cons "root-a" (cons 111 222)))
          (equal b "root-b-98765")
          (equal c (vec 10 20 (cons 30 40) "end"))
          (equal (vec-ref v-live 0) a)
          (equal (vec-ref v-live 1) b)
          (equal (vec-ref v-live 2) c)
          (equal (car p-live) a)
          (equal (car (cdr p-live)) b)
          (equal (cdr (cdr p-live)) c)
          s-live)))
(let* ((live-a (cons (cat "root" "-a") (cons 111 222)))
       (live-b (cat "root-b-" (str 98765)))
       (live-c (vec 10 20 (cons 30 40) "end")))
  (print (hold-roots-across-grow live-a live-b live-c)))
' "--gc-size 65536"
"$W/m4a_grow_gc_roots.m4a" -s 65536 >"$W/m4a_grow_short.out" 2>"$W/m4a_grow_short.err"
cmp -s "$W/m4a_grow_gc_roots.elf.out" "$W/m4a_grow_short.out" || {
  echo "FAIL: m4a_grow_gc_roots -s 65536 mismatch"
  exit 1
}
PASS_CNT=$((PASS_CNT + 1))

# 2h. Runtime traps & exact error messages
diff_m4a_err "err_int" "LispError: Expected integer" '(def id (x) x) (print (+ 1 (id "x")))'
diff_m4a_err "err_div0" "LispError: Division by zero" '(def id (x) x) (print (fx/ 7 (id 0)))'
diff_m4a_err "err_pair" "LispError: Expected pair" '(def id (x) x) (print (car (id 123)))' air
diff_m4a_err "err_oob_str" "LispError: Index out of bounds" '(def id (x) x) (print (byte "ab" (id 5)))'
diff_m4a_err "err_oob_vec" "LispError: Index out of bounds" '(def id (x) x) (print (vec-ref (vec 1 2) (id -3)))'
diff_m4a_err "err_len_type" "LispError: len expects str, vec, map, slice, or list, got integer" '(def id (x) x) (print (len (id 42)))'
diff_m4a_err "err_user" "LispError: boom 42" '(print (error "boom" 42))'

# 2i. Verify xa-compile-air-m4a-elf (hex string entrypoint) emits valid ELF64 matching packed
printf '%s\n' '(print "hex-ok" (+ 20 22))' > "$W/hex_test.aln"
"$COMP" --call xa-compile-air-m4a-elf-packed --aln-file-arg "$W/hex_test.aln" --out-elf "$W/hex_packed.elf" >/dev/null
"$COMP" --call xa-compile-air-m4a-elf --aln-file-arg "$W/hex_test.aln" --out-elf-hex "$W/hex_unpacked.elf" >/dev/null
cmp -s "$W/hex_packed.elf" "$W/hex_unpacked.elf" || {
  echo "FAIL: xa-compile-air-m4a-elf != xa-compile-air-m4a-elf-packed"
  exit 1
}
hex_out=$("$W/hex_unpacked.elf")
[ "$hex_out" = "hex-ok 42" ] || {
  echo "FAIL: hex_unpacked.elf stdout '$hex_out' != 'hex-ok 42'"
  exit 1
}
PASS_CNT=$((PASS_CNT + 1))

# Indirect tail calls must forward all live result lanes through named and lifted wrappers.
cat > "$W/dispatch_mv.aln" <<'ALN'
(def eight (x) (values x 2 3 4 5 6 7 8))
(def one (x) x)
(def empty (x) (values))
(def via-funcall (f x) (!dyn) (funcall f x))
(def via-lexical (f x) (!dyn) (f x))
(def via-apply (f x) (!dyn) (apply f (list x)))
(def nested (f x) (!dyn) (via-apply f x))
(def mixed (f x forward) (!dyn) (if forward (via-funcall f x) x))
(def lifted (f x) (!dyn) (funcall (lambda (y) (f y)) x))
(def dispatch-demo () (!dyn)
  (list (bind (a b c d e f g h) (via-funcall eight 1) (list a b c d e f g h))
        (bind (a b c d e f g h) (nested eight 9) (list a b c d e f g h))
        (bind (a b) (via-lexical one 10) (list a b))
        (bind (a b) (via-apply empty 11) (list a b))
        (bind (a b) (mixed eight 12 nil) (list a b))
        (bind (a b) (mixed eight 13 t) (list a b))
        (bind (a b) (lifted eight 14) (list a b))
        (via-funcall eight 15)))
ALN
dispatch_expected='((1 2 3 4 5 6 7 8) (9 2 3 4 5 6 7 8) (10 nil) (nil nil) (12 nil) (13 2) (14 2) 15)'
for backend in air air-m4b; do
  "$ALIEN" --compiler "$COMP" --backend "$backend" --file "$W/dispatch_mv.aln" \
    --out-elf "$W/dispatch_mv.$backend" >/dev/null
  dispatch_out=$("$W/dispatch_mv.$backend" --call dispatch-demo --gc-size 65536)
  [ "$dispatch_out" = "$dispatch_expected" ] || {
    echo "FAIL: $backend multiple-value wrapper produced '$dispatch_out'"
    exit 1
  }
  PASS_CNT=$((PASS_CNT + 1))
done
"$ALIEN" --compiler "$COMP" --emit-air --file "$W/dispatch_mv.aln" --out "$W/dispatch_mv.air.txt" >/dev/null
dispatch_out=$("$EVAL" --file "$W/dispatch_mv.air.txt" --call dispatch-demo)
[ "$dispatch_out" = "$dispatch_expected" ] || {
  echo "FAIL: AIR interpreter multiple-value wrapper produced '$dispatch_out'"
  exit 1
}
# Exercise the reduced function-header map used by parallel AIR verification.
cp "$W/dispatch_mv.aln" "$W/dispatch_large.aln"
i=0
while [ "$i" -lt 165 ]; do
  printf '(def padding%s () %s)\n' "$i" "$i" >> "$W/dispatch_large.aln"
  i=$((i + 1))
done
"$ALIEN" --compiler "$COMP" --backend air --caps io --file "$W/dispatch_large.aln" --out-elf "$W/dispatch_large" >/dev/null
[ "$("$W/dispatch_large" --call dispatch-demo)" = "$dispatch_expected" ] || exit 1
# An ordinary branch of a variable-result function returns exactly one result.
dispatch_out=$("$EVAL" --file "$W/dispatch_mv.air.txt" --call mixed --args '(nil 12 nil)')
[ "$dispatch_out" = "12" ] || {
  echo "FAIL: AIR interpreter counted padded results for mixed wrapper: '$dispatch_out'"
  exit 1
}
PASS_CNT=$((PASS_CNT + 2))

# 2h. R1-5 completeness: xa-air-reconstruct-forms (>=160 defs + --backend air --caps try -O2, --emit-air-l, and M4a)
# must emit __xa_b_* struct/ADT guards and alpha-rename colliding params (__air_ret, __air_tag, error).
cat > "$W/r1_guard_reconstruct.aln" <<'ALN'
(def id (v) v)
(defstruct pt x y)
(data shape (circ r) (sq s))
(def error (msg) 'BYPASSED-ERROR!)
(def vecp (x) nil)
(def vec-len (v) 0)
(def vec-ref (v i) nil)
(def eq (a b) nil)
(def fx= (a b) nil)
(def fx>= (a b) nil)
(def numberp (x) nil)
(def >= (a b) nil)
(def < (a b) nil)
(def take-pt ((p pt) error __air_ret) (list (at p 1) error __air_ret))
(def ret-pt (__air_ret) -> pt (id __air_ret))
(def take-shape ((s shape) __air_tag) (list (match s ((circ r) r) ((sq n) (* n n))) __air_tag))
(def ret-shape (__air_ret) -> shape (id __air_ret))
(def tag (th) !try (at (xa-try th) 0))
(def main () !try
  (list
    (take-pt (make-pt 10 20) 7 8)
    (at (ret-pt (make-pt 30 40)) 2)
    (take-shape (sq 5) 9)
    (match (ret-shape (circ 11)) ((circ r) r) ((sq n) n))
    (tag (lambda () (take-pt (id 42) 7 8)))
    (tag (lambda () (ret-pt 999)))
    (tag (lambda () (take-shape (id 42) 9)))
    (tag (lambda () (ret-shape 999)))))
ALN
i=0
while [ "$i" -lt 165 ]; do
  printf '(def r1pad%s () %s)\n' "$i" "$i" >> "$W/r1_guard_reconstruct.aln"
  i=$((i + 1))
done
"$ALIEN" --compiler "$COMP" --backend air --caps try -O2 --file "$W/r1_guard_reconstruct.aln" \
  --out-elf "$W/r1_guard_reconstruct.air" >/dev/null
r1_rec_out=$("$W/r1_guard_reconstruct.air" --call main)
[ "$r1_rec_out" = "((10 7 8) 40 (25 9) 11 err err err err)" ] || {
  echo "FAIL: R1-5 reconstruct guard (--backend air --caps try -O2 >=160 defs) got '$r1_rec_out'"
  exit 1
}
"$ALIEN" --compiler "$COMP" --emit-air-l --caps try -O2 --file "$W/r1_guard_reconstruct.aln" \
  --out "$W/r1_guard_reconstruct.airl" >/dev/null
if ! grep -Fq '(trap (sym user)' "$W/r1_guard_reconstruct.airl"; then
  echo "FAIL: R1-5 --emit-air-l missing '(trap (sym user)' for struct/ADT runtime guard"
  exit 1
fi
if grep -Eq '\((tail)?call error\b' "$W/r1_guard_reconstruct.airl"; then
  echo "FAIL: R1-5 --emit-air-l captured top-level user 'error' instead of emitting trap user"
  exit 1
fi
cat > "$W/r1_guard_reconstruct_m4a.aln" <<'ALN'
(def id (v) v)
(defstruct pt x y)
(def error (msg) 'BYPASSED-ERROR!)
(def vecp (x) nil)
(def ret-pt (__air_ret) -> pt (id __air_ret))
(print (ret-pt 999))
ALN
"$COMP" --call xa-compile-air-m4a-elf-packed --aln-file-arg "$W/r1_guard_reconstruct_m4a.aln" \
  --out-elf "$W/r1_guard_reconstruct_m4a" >/dev/null
m4a_rc=0
"$W/r1_guard_reconstruct_m4a" >"$W/r1_guard_reconstruct_m4a.out" 2>"$W/r1_guard_reconstruct_m4a.err" || m4a_rc=$?
if [ "$m4a_rc" != 1 ] || ! grep -Fq 'LispError: Runtime type error' "$W/r1_guard_reconstruct_m4a.err"; then
  echo "FAIL: r1_guard_reconstruct_m4a expected rc=1 + Runtime type error (rc=$m4a_rc out='$(cat "$W/r1_guard_reconstruct_m4a.out")' err='$(cat "$W/r1_guard_reconstruct_m4a.err")')"
  exit 1
fi
PASS_CNT=$((PASS_CNT + 3))

# 3. Run standalone origin/arm64 source corpus on x86-64 via M4a portable runtime (when git branch is present)
ARM64_CNT=0
if command -v git >/dev/null 2>&1 && git rev-parse --verify origin/arm64 >/dev/null 2>&1; then
  sed -n '/^(def xa-std-scan-run /,/^$/{ s/xa-std-scan-run/scan-reader-run/g; p; }' src/xa_stdlib.aln > "$W/a64_scan_helper.aln"
  sed -n '/^(def xa-rev-prepend /,/^$/p' src/xa_ir_asm.aln > "$W/a64_list_helper.aln"
  sed -n '/^(def xa-case-norm-datums /,/^$/p' src/xa_comp_expr.aln > "$W/a64_case_helper.aln"
  sed -n '/^(def xa-str-cmp-rev /,/^$/p;/^(def xa-str-cmp /,/^$/p' src/xa_ir_asm.aln | sed 's/xa-str-cmp(/fixture-cmp-str (/g;s/xa-str-cmp /fixture-cmp-str /g' > "$W/a64_cmp_helper.aln"
  for name in \
    bounded-increment boxed-branches boxed-byte boxed-predicates bitwise-values \
    case-values cond-values dynamic-strings error-branches fixnum-arithmetic \
    fixnum-divmod fixnum-predicates fixnum-shifts lexical-bindings list-constructor \
    list-source numeric-compare polymorphic-reads quoted-data self-tail \
    sequences short-circuit-values static-symbols string-equality string-scanner \
    tag-predicates truth-values typed-pairs typed-string-reader typed-strings \
    vector-updates vectors wide-calls wide-tail; do
    case "$name" in
      string-scanner)
        { cat "$W/a64_scan_helper.aln"; git show "origin/arm64:tests/arm64/$name.aln"; } > "$W/a64_$name.src"
        ;;
      list-source)
        { cat "$W/a64_list_helper.aln"; git show "origin/arm64:tests/arm64/$name.aln"; } > "$W/a64_$name.src"
        ;;
      list-constructor)
        { cat "$W/a64_case_helper.aln"; git show "origin/arm64:tests/arm64/$name.aln"; } > "$W/a64_$name.src"
        ;;
      numeric-compare)
        { cat "$W/a64_cmp_helper.aln"; git show "origin/arm64:tests/arm64/$name.aln"; } > "$W/a64_$name.src"
        ;;
      polymorphic-reads)
        {
          printf '(defstruct xa-cmod xcmcode xcmcold xcmdata xcmfuns xcmfunord xcmtops xcmlams xcmid xcmsyms xcmsymord xcmstrs xcmstrord xcmbigs xcmbigord xcmquos xcmpure xcmglobs xcmglobord xcmlocals xcmexports xcmprof xcmcaps xcminline xcmutbl xcmo2)\n'
          git show "origin/arm64:tests/arm64/$name.aln"
        } > "$W/a64_$name.src"
        ;;
      *)
        git show "origin/arm64:tests/arm64/$name.aln" > "$W/a64_$name.src"
        ;;
    esac
    diff_m4a "a64_$name" "$(cat "$W/a64_$name.src")" "--gc-size 65536"
    ARM64_CNT=$((ARM64_CNT + 1))
  done
fi

echo "AIR-M4A SELFTEST: $PASS_CNT checks passed ($ARM64_CNT origin/arm64 source programs verified)"
