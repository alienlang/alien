#!/bin/sh
# air_m4b_selftest.sh -- End-to-end AIR Milestone 4b gate (Full Portable Runtime Wave 1 + Wave 2):
#   1. Unit self-test: xa-air-rt-m4b-selftest (600 merged routines verified on x86-64 AND AArch64).
#   2. Dual-arch live parity (--backend air-m4b on x86-64 AND --target aarch64-linux under qemu-aarch64
#      vs --backend elf) covering:
#      - examples/hello_pure.aln, examples/macros_demo.aln
#      - examples/multicore_actors.aln --call demo (4-thread pool + 1 MiB zero-copy SHARED_BIN ptr-eq)
#      - examples/hmac_bench.aln --call small (SHA-256 + RFC 4231 HMAC-SHA256)
#      - examples/f64_bench.aln --call parse (Ryu exact shortest round-trip + Eisel-Lemire + RNE)
#      - bench/mini_alien.aln (eval-symbolic + parse-audit)
#      - examples/tcp_actors.aln --call demo (2-process sys-exec + mutual HMAC-SHA256 + 10^30 BigInt)
#      - Live CROSS-ARCH TCP actors: x86-64 M4b server <-> qemu-aarch64 client (mutual HMAC-SHA256 + 10^30 BigInt)
#      - Wave 1 + Wave 2 parity (default heap AND --gc-size 65536):
#        future/force/futurep, pmap/pmap-vec/pfold/par-run, xa-try (ok/error/stack-overflow),
#        catch-return/return-val, with-arena, MV apply & funcall, packed typed vecs (i64/f64/f32/i32/u8),
#        BigInt 2^60 & -2^60, HAMT maps/slices/bytes, parse-lisp/format-sexp, sys-stat/sys-readdir/
#        sys-mkdir/sys-rename/sys-unlink, Unix domain socket actor IPC, CLI --raw/--gc-stats
#      - Negative security checks on both x86-64 and AArch64:
#        --caps io rejects sys-stat; wrong ALIEN_NODE_COOKIE rejects TCP connection
# Usage: sh tests/air_m4b_selftest.sh [work-dir]
set -eu

COMP="${COMPILER:-build/alien-compiler}"
ALIEN="${ALIEN:-build/alien}"
OWN_W=0
if [ -n "${1:-}" ]; then
  W="$1"
  mkdir -p -- "$W"
else
  W=$(mktemp -d "${TMPDIR:-/tmp}/air-m4b-selftest.XXXXXX")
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

QEMU=$(PATH="$HOME/.local/bin:$PATH" command -v qemu-aarch64 || PATH="$HOME/.local/bin:$PATH" command -v qemu-aarch64-static || true)

PASS_CNT=0

# 1. Compiler unit self-test: 600 merged M4b routines verified on x86-64 and AArch64
rc=0
out=$("$COMP" --call xa-air-rt-m4b-selftest 2>&1) || rc=$?
case "$out" in
  "(t \"xa-air-rt-m4b-selftest\" "*) ;;
  *) echo "FAIL: xa-air-rt-m4b-selftest (rc=$rc): $out"; exit 1 ;;
esac
if [ "$rc" != 0 ]; then
  echo "FAIL: xa-air-rt-m4b-selftest (rc=$rc): $out"
  exit 1
fi
PASS_CNT=$((PASS_CNT + 1))

# Helper: compile a file on elf, air-m4b (x86-64), and aarch64-linux, run all & compare exact stdout + rc
diff_file_dual() {
  name="$1"
  srcfile="$2"
  shift 2
  "$ALIEN" --compiler "$COMP" --lib-dir lib --backend elf --file "$srcfile" --out-elf "$W/$name.elf" >/dev/null
  "$ALIEN" --compiler "$COMP" --lib-dir lib --backend air-m4b --file "$srcfile" --out-elf "$W/$name.x64" >/dev/null
  "$ALIEN" --compiler "$COMP" --lib-dir lib --target aarch64-linux --file "$srcfile" --out-elf "$W/$name.a64" >/dev/null

  elf_rc=0; x64_rc=0
  "$W/$name.elf" "$@" >"$W/$name.elf.out" 2>"$W/$name.elf.err" || elf_rc=$?
  "$W/$name.x64" "$@" >"$W/$name.x64.out" 2>"$W/$name.x64.err" || x64_rc=$?
  if [ "$elf_rc" != "$x64_rc" ] || ! cmp -s "$W/$name.elf.out" "$W/$name.x64.out"; then
    echo "FAIL: $name x64-m4b mismatch (elf_rc=$elf_rc x64_rc=$x64_rc)"
    echo "  elf: $(cat -- "$W/$name.elf.out") | err: $(cat -- "$W/$name.elf.err")"
    echo "  x64: $(cat -- "$W/$name.x64.out") | err: $(cat -- "$W/$name.x64.err")"
    exit 1
  fi
  PASS_CNT=$((PASS_CNT + 1))

  if [ -n "$QEMU" ]; then
    a64_rc=0
    "$QEMU" "$W/$name.a64" "$@" >"$W/$name.a64.out" 2>"$W/$name.a64.err" || a64_rc=$?
    if [ "$elf_rc" != "$a64_rc" ] || ! cmp -s "$W/$name.elf.out" "$W/$name.a64.out"; then
      echo "FAIL: $name a64 mismatch (elf_rc=$elf_rc a64_rc=$a64_rc)"
      echo "  elf: $(cat -- "$W/$name.elf.out") | err: $(cat -- "$W/$name.elf.err")"
      echo "  a64: $(cat -- "$W/$name.a64.out") | err: $(cat -- "$W/$name.a64.err")"
      exit 1
    fi
    PASS_CNT=$((PASS_CNT + 1))
  else
    echo "[SKIP] air-m4b $name aarch64 run: qemu-aarch64 not found"
  fi
}

# Exercise map keys across a moving collection and long apply on both AIR targets.
cat > "$W/runtime_keys_apply.aln" << 'EOF'
(def make-key (v) (lambda () v))
(def prepend-n (n v xs)
  (if (<= n 0) xs (prepend-n (- n 1) v (cons v xs))))
(def range-list (n xs)
  (if (<= n 0) xs (range-list (- n 1) (cons n xs))))
(def closure-lookups (m first second ballast)
  (list (len ballast) (map-get m first) (map-get m second)))
(def test-closure-keys (v)
  (let* ((first (make-key v))
         (second (make-key v))
         (m (map-put (map-put (make-map) first 19) second 21)))
    (closure-lookups m first second (range-list 10000 nil))))
(def test-long-keys ()
  (let* ((a (vec (prepend-n 520 0 (list 1)) 0))
         (b (vec (prepend-n 520 0 (list 2)) 1))
         (m (map-put (map-put (make-map) b 2) a 1))
         (ks (map-keys m)))
    (list (len ks) (map-get m (car ks)) (map-get m (car (cdr ks))))))
(def wrap-key (kind n x)
  (if (<= n 0) x
    (wrap-key kind (- n 1)
      (if (eq kind 'vec) (vec x)
        (if (eq kind 'pair) (cons x nil)
          (if (eq kind 'map-key)
            (map-put (map-put (make-map) x 1) 0 2)
            (map-put (map-put (make-map) 0 2) 1 x)))))))
(def test-nested-keys (kind)
  (let* ((a (vec (wrap-key kind 520 1) 0))
         (b (vec (wrap-key kind 520 2) 1))
         (m (map-put (map-put (make-map) b 2) a 1))
         (ks (map-keys m)))
    (list (len ks) (map-get m (car ks)) (map-get m (car (cdr ks))))))
(def test-bad-long-append ()
  (apply append 17 (prepend-n 1031 nil (list 'last))))
(def test-bad-long-append-string ()
  (apply append 17 (cons "bad" (prepend-n 1031 nil (list 'last)))))
(def test-long-apply ()
  (let ((ns (range-list 1031 nil)))
    (list (apply + ns)
          (apply + 9 ns)
          (apply * 1152921504606846976 (prepend-n 1031 1 nil))
          (len (apply list 0 ns))
          (vec-ref (apply vec 7 ns) 1031)
          (len (apply append (list 0) (prepend-n 1031 (list 1) nil)))
          (len (apply string-append "q" (prepend-n 1031 "x" nil)))
          (apply append (cons 1 17) (prepend-n 1031 nil (list 'last)))
          (apply append 17 (list 'last)))))
(print (test-closure-keys 98))
(print (test-long-keys))
(print (list (test-nested-keys 'vec) (test-nested-keys 'pair)
             (test-nested-keys 'map-key) (test-nested-keys 'map-value)))
(print (test-long-apply))
EOF
diff_file_dual "runtime_keys_apply" "$W/runtime_keys_apply.aln" --gc-size 65536
printf '%s\n' '(10000 19 21)' '(2 1 2)' '((2 1 2) (2 1 2) (2 1 2) (2 1 2))' \
  '(531996 532005 1152921504606846976 1032 1031 1032 1032 (1 . last) last)' > "$W/runtime_keys_apply.expected"
if ! cmp -s "$W/runtime_keys_apply.expected" "$W/runtime_keys_apply.elf.out"; then
  echo "FAIL: runtime_keys_apply unexpected result"
  cat "$W/runtime_keys_apply.elf.out"
  exit 1
fi
check_bad_append() {
  for bad_append_type in integer string; do
    bad_append_rc=0
    bad_append_call=test-bad-long-append
    if [ "$bad_append_type" = string ]; then bad_append_call=test-bad-long-append-string; fi
    "$@" --gc-size 65536 --call "$bad_append_call" >"$W/bad_append.out" 2>"$W/bad_append.err" || bad_append_rc=$?
    if [ "$bad_append_rc" != 1 ] || ! grep -Fq "append expects lists, got $bad_append_type" "$W/bad_append.err"; then
      echo "FAIL: $* accepted a $bad_append_type append prefix or raised the wrong error"
      cat "$W/bad_append.out" "$W/bad_append.err"
      exit 1
    fi
  done
  PASS_CNT=$((PASS_CNT + 1))
}
check_bad_append "$W/runtime_keys_apply.elf"
check_bad_append "$W/runtime_keys_apply.x64"
if [ -n "$QEMU" ]; then
  check_bad_append "$QEMU" "$W/runtime_keys_apply.a64"
fi

check_shared_keys() {
  if ! shared_keys_out=$(timeout 15 "$@" --gc-size 65536 --call test-shared-nested-key) ||
     [ "$shared_keys_out" != "((2 1 2) (2 0 1))" ]; then
    echo "FAIL: $* shared nested map key result: $shared_keys_out"
    exit 1
  fi
  PASS_CNT=$((PASS_CNT + 1))
}
if command -v timeout >/dev/null 2>&1; then
  cat > "$W/shared_nested_key.aln" << 'EOF'
(def wrap-shared-key (n x)
  (if (<= n 0) x
    (wrap-shared-key (- n 1)
      (if (= (mod n 2) 0) (vec x x) (cons x x)))))
(def test-shared-key-order ()
  (let* ((shared (wrap-shared-key 30 7))
         (a (map-put (map-put (make-map) shared 1) 0 1))
         (b (map-put (map-put (make-map) shared 1) 0 2))
         (outer (map-put (map-put (make-map) (vec b 0) 2) (vec a 1) 1))
         (keys (map-keys outer)))
    (list (len keys) (map-get outer (car keys)) (map-get outer (car (cdr keys))))))

;; Each layer adds a distinct map and shares both the map and the previous
;; layer. This grows the identity table while its key and result slots move.
(def nested-key-layers (n tail)
  (if (= n 0) tail
    (let* ((m (map-put (map-put (make-map) n tail) (- 0 n) n))
           (p (cons m tail)))
      (nested-key-layers (- n 1) (vec p m)))))
(def test-map-cache-order ()
  (let* ((shared (nested-key-layers 384 nil))
         ;; The suffix order differs from the map order, so comparing all
         ;; three inner maps as equal fails the check.
         (a (vec (map-put (map-put (map) 0 shared) 1 0) 2))
         (b (vec (map-put (map-put (map) 1 1) 0 shared) 0))
         (c (vec (map-put (map-put (map) 0 shared) 2 0) 1))
         (outer (map-put (map-put (map-put (map) c t) b t) a t))
         (keys (map-keys outer)))
    (list (vec-ref (car keys) 1)
          (vec-ref (car (cdr keys)) 1)
          (vec-ref (car (cdr (cdr keys))) 1))))
(def test-shared-nested-key ()
  (list (test-shared-key-order) (test-map-cache-order)))
EOF
  "$ALIEN" --compiler "$COMP" --lib-dir lib --backend air-m4b --file "$W/shared_nested_key.aln" --out-elf "$W/shared_nested_key.x64" >/dev/null
  check_shared_keys "$W/shared_nested_key.x64"
  if [ -n "$QEMU" ]; then
    "$ALIEN" --compiler "$COMP" --lib-dir lib --target aarch64-linux --file "$W/shared_nested_key.aln" --out-elf "$W/shared_nested_key.a64" >/dev/null
    check_shared_keys "$QEMU" "$W/shared_nested_key.a64"
  else
    echo "[SKIP] shared nested map keys AArch64 run: qemu-aarch64 not found"
  fi
else
  echo "[SKIP] shared nested map keys: timeout not found"
fi

# 2. Live dual-arch showcase & benchmark parity
diff_file_dual "hello_pure" "examples/hello_pure.aln"
diff_file_dual "macros_demo" "examples/macros_demo.aln"
diff_file_dual "multicore_actors" "examples/multicore_actors.aln" --call demo
diff_file_dual "hmac_bench" "bench/hmac_bench.aln" --call small
diff_file_dual "f64_bench" "bench/f64_bench.aln" --call parse
diff_file_dual "mini_alien_eval" "bench/mini_alien.aln" eval-symbolic bench/workload_eval.aln
diff_file_dual "mini_alien_parse" "bench/mini_alien.aln" parse-audit examples/hello_pure.aln
diff_file_dual "adv5_df1_i64vec_sum_overflow" "tests/regress/adv5_df1_i64vec_sum_overflow.aln" --call main
diff_file_dual "adv5_df4_le_ge_f64" "tests/regress/adv5_df4_le_ge_f64.aln" --call main
diff_file_dual "adv5_rtdata2_number_to_string_f64" "tests/regress/adv5_rtdata2_number_to_string_f64.aln" --call main
diff_file_dual "adv5_rtdata4_at_map" "tests/regress/adv5_rtdata4_at_map.aln" --call main
diff_file_dual "adv5_df5_format_deep" "tests/regress/adv5_df5_format_deep.aln" --call main
diff_file_dual "adv5_df7_error_messages" "tests/regress/adv5_df7_error_messages.aln" --call main

# 3. Comprehensive Wave 1 + Wave 2 parity suite (default heap AND --gc-size 65536)
cat > "$W/w12_suite.aln" << EOF
(def blow (n)
  (if (<= n 0) 0 (+ 1 (blow (- n 1)))))

(def mv-add (a b) (values (+ a b) (* a b) (- a b)))

(def big-pow2 (k)
  (if (<= k 0) 1 (* 2 (big-pow2 (- k 1)))))

(def throw-inner (x)
  (if (> x 5) (return-val (+ x 99)) 0))

(def ux-srv (sock-path parent)
  (!actors !fs-rw !net)
  (let* ((lfd (unix-listen sock-path))
         (_ (send parent 'ready))
         (cfd (unix-accept lfd))
         (msg (unix-read-line-bounded cfd 128 2000))
         (_ (unix-write-bounded cfd (cat "echo:" msg "\n") 2000))
         (_ (unix-close cfd))
         (_ (unix-close lfd)))
    (send parent (list 'srv-done msg))))

(def test-suite ()
  (!actors !try !fs-ro !fs-rw !net)
  (let* ((f1 (future (+ 40 2)))
         (f2 (future (* 6 7)))
         (pm (pmap (lambda (x) (* x x)) (list 1 2 3 4 5)))
         (pv (pmap-vec (lambda (x) (+ x 10)) (vec 1 2 3 4)))
         (pf (pfold (lambda (x) (* x 2)) (lambda (a b) (+ a b)) 0 (list 1 2 3 4 5 6 7 8 9 10)))
         (pr (par-let ((pa (+ 10 1)) (pb (+ 20 2)) (pc (+ 30 3))) (list pa pb pc)))
         (t0 (xa-try (lambda () (+ 20 22))))
         (t1 (xa-try (lambda () (error "boom-m4b"))))
         (t2 (xa-try (lambda () (blow 200000))))
         (cr (catch-return (throw-inner 10)))
         (ar (with-arena (list (cons 1 2) (cat "hi-" "arena"))))
         (mv1 (mv-let (s p d) (apply mv-add (list 10 3)) (list s p d)))
         (mv2 (mv-let (s p d) (funcall mv-add 10 3) (list s p d)))
         (iv (i64-vec-make 3 0))
         (iv (i64-vec-set iv 0 1152921504606846975))
         (iv (i64-vec-set iv 1 -1152921504606846976))
         (iv (i64-vec-set iv 2 42))
         (iv-res (list (i64-vec-ref iv 0) (i64-vec-ref iv 1) (i64-vec-ref iv 2) (i64-vec-sum iv)))
         (fv (f64-vec-from-list (list 1.5 2.25)))
         (f32v (f32-vec-set (f32-vec-set (f32-vec-make 2 0.0) 0 3.0) 1 4.5))
         (i32v (i32-vec-set (i32-vec-set (i32-vec-make 2 0) 0 -7) 1 19))
         (u8v (u8-vec-set (u8-vec-set (u8-vec-make 2 0) 0 65) 1 66))
         (pv-res (list (f64-vec-sum fv) (f32-vec-sum f32v) (i32-vec-ref i32v 0) (i32-vec-ref i32v 1) (u8-vec-sum u8v)))
         (b60 (big-pow2 60))
         (b60-s (number-to-string b60))
         (b60-neg (number-to-string (- 0 b60)))
         (hm (map-put (map-put (map-put (make-map) 'a 1) 'b 2) 'c 3))
         (hm2 (map-del hm 'b))
         (hm-res (list (map-len hm2) (map-get hm2 'a) (map-get hm2 'b) (map-keys hm2)))
         (ps (parse-lisp "(+ 1 (quote |a b|) \"hi\")"))
         (fs (format-sexp (car ps)))
         (st (sys-stat "/etc/hosts"))
         (rd (sys-readdir "/tmp"))
         (dpath "$W/m4b_dir")
         (_ (sys-mkdir dpath))
         (fpath1 "$W/m4b_dir/f1.txt")
         (fpath2 "$W/m4b_dir/f2.txt")
         (_ (bytes-write-file "hello-m4b" fpath1 420))
         (_ (sys-rename fpath1 fpath2))
         (fcont (read-file fpath2))
         (_ (sys-unlink fpath2))
         (spath "$W/m4b_ux.sock")
         (_ (sys-unlink spath))
         (_ (spawn ux-srv (list spath (self))))
         (_ (recv))
         (cfd (unix-connect spath))
         (_ (unix-write-bounded cfd "ping-ux\n" 2000))
         (ureply (unix-read-line-bounded cfd 128 2000))
         (_ (unix-close cfd))
         (sdone (recv))
         (_ (sys-unlink spath)))
    (list
      (list (force f1) (force f2) (futurep f1))
      pm pv pf pr t0 t1 (list (vec-ref t2 0) (stringp (vec-ref t2 1)))
      cr ar mv1 mv2 iv-res pv-res
      (list b60-s b60-neg (= (string-to-number b60-s) b60))
      hm-res fs
      (and (pairp st) (> (car st) 0))
      (pairp rd)
      fcont ureply sdone)))

(print (test-suite))
EOF

diff_file_dual "w12_suite" "$W/w12_suite.aln"

# Re-run w12_suite under aggressive --gc-size 65536 on both x64-m4b and AArch64!
"$W/w12_suite.x64" --gc-size 65536 >"$W/w12_x64_64k.out" 2>"$W/w12_x64_64k.err"
cmp -s "$W/w12_suite.elf.out" "$W/w12_x64_64k.out" || {
  echo "FAIL: w12_suite x64-m4b --gc-size 65536 mismatch"
  exit 1
}
PASS_CNT=$((PASS_CNT + 1))

if [ -n "$QEMU" ]; then
  "$QEMU" "$W/w12_suite.a64" --gc-size 65536 >"$W/w12_a64_64k.out" 2>"$W/w12_a64_64k.err"
  cmp -s "$W/w12_suite.elf.out" "$W/w12_a64_64k.out" || {
    echo "FAIL: w12_suite a64 --gc-size 65536 mismatch"
    exit 1
  }
  PASS_CNT=$((PASS_CNT + 1))
fi

# 4. Distributed TCP actors (examples/tcp_actors.aln --call demo on x64-m4b + cross-arch x64 <-> a64!)
"$ALIEN" --compiler "$COMP" --backend air-m4b --file examples/tcp_actors.aln --out-elf "$W/tcp_x64" >/dev/null
COOKIE="m4b-selftest-cookie-$$-2026"
tcp_out=$(ALIEN_NODE_COOKIE="$COOKIE" "$W/tcp_x64" --call demo)
if [ "$tcp_out" != "(tcp-actors-ok 2000000000000000000000000000000 4)" ]; then
  echo "FAIL: tcp_actors x64-m4b --call demo got: $tcp_out"
  exit 1
fi
PASS_CNT=$((PASS_CNT + 1))

# Cross-arch TCP (x64-m4b server <-> qemu-aarch64 client, mutual HMAC-SHA256 + 10^30 BigInt)
cat > "$W/tcp_cli.aln" << 'EOF'
(data TcpMsg
  (TcpReq (n any) (values vec))
  (TcpOk (tag sym) (doubled any) (count i64)))
(def main-cli ((sport i64) (cport i64)) (!actors !net)
  (node-listen 2 cport)
  (node-connect 1 "127.0.0.1" sport)
  (send (make-pid 1 1) (TcpReq 1000000000000000000000000000000 #(10 20 30 40)))
  (recv-match
    ((TcpOk tag doubled count) (list tag doubled count))
    ((:after 3000) (error "timeout"))))
EOF
"$ALIEN" --compiler "$COMP" --target aarch64-linux --file "$W/tcp_cli.aln" --out-elf "$W/tcp_cli_a64" >/dev/null

if [ -n "$QEMU" ]; then
  SPORT=$((24000 + ($$ % 4000) * 2))
  CPORT=$((SPORT + 1))
  ALIEN_NODE_COOKIE="$COOKIE" "$W/tcp_x64" --call run-server --args "($SPORT $CPORT)" >"$W/srv.out" 2>&1 &
  SPID=$!
  sleep 0.2
  c_out=$(ALIEN_NODE_COOKIE="$COOKIE" "$QEMU" "$W/tcp_cli_a64" --call main-cli --args "($SPORT $CPORT)")
  wait "$SPID"
  if [ "$c_out" != "(tcp-actors-ok 2000000000000000000000000000000 4)" ]; then
    echo "FAIL: cross-arch TCP x64<->a64 got: $c_out"
    exit 1
  fi
  PASS_CNT=$((PASS_CNT + 1))

  # Negative auth check: wrong cookie must fail handshake
  BAD_SPORT=$((SPORT + 2))
  BAD_CPORT=$((SPORT + 3))
  ALIEN_NODE_COOKIE="good-cookie-$$" "$W/tcp_x64" --call run-server --args "($BAD_SPORT $BAD_CPORT)" >"$W/badsrv.out" 2>&1 &
  BSPID=$!
  sleep 0.2
  bad_rc=0
  ALIEN_NODE_COOKIE="wrong-cookie-$$" "$QEMU" "$W/tcp_cli_a64" --call main-cli --args "($BAD_SPORT $BAD_CPORT)" >"$W/badcli.out" 2>"$W/badcli.err" || bad_rc=$?
  kill "$BSPID" 2>/dev/null || true
  wait "$BSPID" 2>/dev/null || true
  if [ "$bad_rc" = 0 ]; then
    echo "FAIL: wrong ALIEN_NODE_COOKIE unexpectedly succeeded"
    exit 1
  fi
  PASS_CNT=$((PASS_CNT + 1))
fi

# 5. Static capability enforcement (--caps io rejects sys-stat on BOTH air-m4b and aarch64-linux) & --gc-stats
printf '%s\n' '(def main () (!fs-ro !io) (print (sys-stat "/etc/hosts"))) (main)' > "$W/cap_test.aln"
cap_x64_rc=0
"$ALIEN" --compiler "$COMP" --backend air-m4b --caps io --file "$W/cap_test.aln" --out-elf "$W/cap_x64" >"$W/cap_x64.out" 2>"$W/cap_x64.err" || cap_x64_rc=$?
if [ "$cap_x64_rc" = 0 ]; then
  echo "FAIL: --caps io allowed sys-stat compile on air-m4b"
  exit 1
fi
PASS_CNT=$((PASS_CNT + 1))

cap_a64_rc=0
"$ALIEN" --compiler "$COMP" --target aarch64-linux --caps io --file "$W/cap_test.aln" --out-elf "$W/cap_a64" >"$W/cap_a64.out" 2>"$W/cap_a64.err" || cap_a64_rc=$?
if [ "$cap_a64_rc" = 0 ]; then
  echo "FAIL: --caps io allowed sys-stat compile on aarch64-linux"
  exit 1
fi
PASS_CNT=$((PASS_CNT + 1))

# Verify --gc-stats and --raw flags work cleanly on both arches
"$W/hello_pure.x64" --gc-stats >"$W/gcs_x64.out" 2>"$W/gcs_x64.err"
grep -q "gc" "$W/gcs_x64.err" || grep -q "GC" "$W/gcs_x64.err" || {
  echo "FAIL: --gc-stats did not print stats on x64-m4b: $(cat -- "$W/gcs_x64.err")"
  exit 1
}
PASS_CNT=$((PASS_CNT + 1))

if [ -n "$QEMU" ]; then
  "$QEMU" "$W/hello_pure.a64" --gc-stats >"$W/gcs_a64.out" 2>"$W/gcs_a64.err"
  grep -q "gc" "$W/gcs_a64.err" || grep -q "GC" "$W/gcs_a64.err" || {
    echo "FAIL: --gc-stats did not print stats on a64: $(cat -- "$W/gcs_a64.err")"
    exit 1
  }
  PASS_CNT=$((PASS_CNT + 1))
fi

# 6. Round 1 Audit 1 regressions (dual-arch elf == air-m4b == aarch64-linux + GC64K)
cat > "$W/audit1_reg.aln" << 'EOF'
(def cr-helper (n)
  (if (> n 0) (return-val 99) 10))

;; Nested catch-return with live outer locals + cross-fn inner return-val (Audit 1 B)
(def nested-cr (n a b c d)
  (catch-return
    (let* ((x (catch-return
                (let ((y (cr-helper n)))
                  (+ y a))))
           (z (catch-return
                (if (> n 1) (return-val (+ x b)) (+ x c)))))
      (+ (+ x z) d))))

;; Catch + loop fact isolation (Audit 1 C): v varies pair vs int across iterations & catch
(def catch-loop-facts (n acc) !try
  (if (<= n 0)
    acc
    (let* ((v (if (= (mod n 2) 0) (cons n 1) n))
           (r (catch-return
                (let ((inner (xa-try (lambda ()
                                       (if (pairp v)
                                         (+ (car v) (cdr v))
                                         (error "odd"))))))
                  (if (eq (vec-ref inner 0) (quote ok))
                    (return-val (vec-ref inner 1))
                    (if (pairp v) 999 -1))))))
      (catch-loop-facts (- n 1) (+ acc r)))))

;; 20 live locals across loop rotation + call (AArch64 deep-spill parcopy cycle, Audit 1 D & F)
(def bump1 (x) (+ x 1))
(def deep-spill-loop (k a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 b0 b1 b2 b3 b4 b5 b6 b7 b8 b9)
  (if (<= k 0)
    (+ (+ (+ (+ a0 a1) (+ a2 a3)) (+ (+ a4 a5) (+ a6 a7)))
       (+ (+ (+ a8 a9) (+ b0 b1)) (+ (+ b2 b3) (+ b4 b5)))
       (+ (+ b6 b7) (+ b8 b9)))
    (let ((na0 (bump1 a0)))
      (deep-spill-loop (- k 1)
        a1 a2 a3 a4 a5 a6 a7 a8 a9 b0 b1 b2 b3 b4 b5 b6 b7 b8 b9 na0))))

;; Colliding shift operands (x86-64 shift ag==1 && bg==dg clobber, Audit 1 E)
(def shift-mix (x y k acc)
  (if (<= k 0)
    acc
    (let* ((s1 (fxshl x (fxand y 7)))
           (s2 (fxshr y (fxand x 7)))
           (s3 (fxshl y (fxand x 3)))
           (s4 (fxshr x (fxand y 3)))
           (nx (fxand (+ s1 s3 k) 65535))
           (ny (fxand (+ s2 s4 x) 65535)))
      (shift-mix nx ny (- k 1) (+ acc (fxand (+ s1 s2 s3 s4) 65535))))))

(def run-audit1 () (!actors !try)
  (let* ((f1 (future (deep-spill-loop 12 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20)))
         (nc (list (nested-cr 0 1 2 3 4) (nested-cr 1 1 2 3 4) (nested-cr 2 1 2 3 4)))
         (cl (catch-loop-facts 10 0))
         (ds (deep-spill-loop 25 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20))
         (sm (shift-mix 13 5 8 0)))
    (list nc cl ds (force f1) sm)))

(print (run-audit1))
EOF

diff_file_dual "audit1_reg" "$W/audit1_reg.aln"
"$W/audit1_reg.x64" --gc-size 65536 >"$W/audit1_x64_64k.out"
cmp -s "$W/audit1_reg.elf.out" "$W/audit1_x64_64k.out" || { echo "FAIL: audit1_reg x64 GC64K"; exit 1; }
PASS_CNT=$((PASS_CNT + 1))
if [ -n "$QEMU" ]; then
  "$QEMU" "$W/audit1_reg.a64" --gc-size 65536 >"$W/audit1_a64_64k.out"
  cmp -s "$W/audit1_reg.elf.out" "$W/audit1_a64_64k.out" || { echo "FAIL: audit1_reg a64 GC64K"; exit 1; }
  PASS_CNT=$((PASS_CNT + 1))
fi

# Audit 1 H: --no-shake on --target aarch64-linux builds cleanly, runs under qemu, and is larger than shaken
cat > "$W/noshake_test.aln" << 'EOF'
(def- dead-unused-calc (x y z) (+ (* x y) (* y z) (* x z) 12345))
(def- dead-unused-hash (s) (sha256 (cat s "-unused-payload")))
(def main () (+ 40 2))
(print (main))
EOF
"$ALIEN" --compiler "$COMP" --target aarch64-linux --file "$W/noshake_test.aln" --out-elf "$W/ns_shaken.a64" >/dev/null
"$ALIEN" --compiler "$COMP" --target aarch64-linux --no-shake --file "$W/noshake_test.aln" --out-elf "$W/ns_full.a64" >/dev/null
sz_shaken=$(wc -c < "$W/ns_shaken.a64")
sz_noshake=$(wc -c < "$W/ns_full.a64")
if [ "$sz_noshake" -le "$sz_shaken" ]; then
  echo "FAIL: --no-shake aarch64 ELF ($sz_noshake) not strictly larger than shaken ($sz_shaken)"
  exit 1
fi
if [ -n "$QEMU" ]; then
  ns_out=$("$QEMU" "$W/ns_full.a64")
  if [ "$ns_out" != "42" ]; then
    echo "FAIL: --no-shake aarch64 output expected 42, got: $ns_out"
    exit 1
  fi
fi
PASS_CNT=$((PASS_CNT + 1))

# 7. Round 1 Audit 2 regressions (SHARED_BIN GC64K, par-run/future cross-heap, pmap/pfold GC64K, monitor, sys-exec)
cat > "$W/audit2_reg.aln" << 'EOF'
(def rep-str (s n)
  (cond
    ((<= n 0) "")
    ((= n 1) s)
    (t (let ((h (rep-str s (fxshr n 1))))
         (if (= (fxand n 1) 1) (cat h h s) (cat h h))))))

(def mk-garbage (k acc)
  (if (<= k 0) acc (mk-garbage (- k 1) (cons k acc))))

(def sbin-worker (parent) !actors
  (let ((m (recv)))
    (if (eq m (quote stop))
      (send parent (quote worker-stopped))
      (let* ((ok (and (stringp m) (= (len m) 8192)
                      (= (char-code-at m 0) 65)
                      (= (char-code-at m 8191) 90)))
             (_g (len (mk-garbage 20 nil))))
        (send parent ok)
        (sbin-worker parent)))))

(def sbin-loop (w i n pad) !actors
  (if (>= i n)
    (progn (send w (quote stop)) (recv))
    (let* ((payload (cat "A" (number-to-string i) pad "Z"))
           (payload (cat (substring payload 0 8191) "Z"))
           (_s (send w payload))
           (_g (len (mk-garbage 20 nil)))
           (ack (recv)))
      (if ack (sbin-loop w (+ i 1) n pad) (error "sbin-corrupt")))))

(def test-sbin () !actors
  (let* ((me (self))
         (z 0)
         (pad (rep-str "x" 8200))
         (w (spawn sbin-worker (list me)))
         (r0 (sbin-loop w 0 200 pad))
         ;; Also test spawn capturing fixnum 0 and a received SHARED_BIN across parent GC
         (_s0 (send me (cat (substring pad 0 8191) "Z")))
         (sb (recv))
         (_c (spawn (lambda () (send me (list z (len sb) (char-code-at sb 8191)))) nil))
         (_g (len (mk-garbage 200 nil)))
         (r1 (recv)))
    (list r0 r1)))

(def test-par-future () (!actors !try)
  (let* ((f (future (cons (list 1 2 3) "hello")))
         (res (par-let ((r0 (force f)) (r1 (force f))) (list r0 r1)))
         (own (force f))
         (fe (future (error "fut-boom")))
         (e1 (xa-try (lambda () (force fe))))
         (e2 (xa-try (lambda () (force fe)))))
    (list (equal (car res) (cons (list 1 2 3) "hello"))
          (equal (cadr res) (cons (list 1 2 3) "hello"))
          (equal own (cons (list 1 2 3) "hello"))
          (eq (vec-ref e1 0) (quote err))
          (eq (vec-ref e2 0) (quote err)))))

(def iota-list (i n acc)
  (if (>= i n) (reverse acc) (iota-list (+ i 1) n (cons i acc))))

(def test-par-gc64k () !actors
  (let* ((xs (iota-list 0 40 nil))
         (xv (apply vec xs))
         (pm (pmap (lambda (x) (list x (* x x) (cat "p-" (number-to-string x)))) xs))
         (pv (pmap-vec (lambda (x) (cons x (list (+ x 1) (+ x 2)))) xv))
         (pf (pfold (lambda (x) (list x (+ x 1)))
                    (lambda (a b) (list (+ (car a) (car b)) (+ (cadr a) (cadr b))))
                    (list 0 0)
                    xs)))
    (list (len pm) (nth 39 pm) (len pv) (vec-ref pv 39) pf)))

(def mon-err-actor () !actors (recv) (error "boom"))
(def mon-ok-actor () !actors (recv) (quote done))

(def find-down-reason (pid m1 m2)
  (cond
    ((and (pairp m1) (eq (car m1) (quote ok)) (eq (nth 1 m1) (quote down)) (equal (nth 2 m1) pid)) (nth 3 m1))
    ((and (pairp m2) (eq (car m2) (quote ok)) (eq (nth 1 m2) (quote down)) (equal (nth 2 m2) pid)) (nth 3 m2))
    (t (quote missing))))

(def test-monitor () !actors
  (let* ((p-err (spawn mon-err-actor nil))
         (_m1 (monitor p-err))
         (_g1 (send p-err (quote go)))
         (p-ok (spawn mon-ok-actor nil))
         (_m2 (monitor p-ok))
         (_g2 (send p-ok (quote go)))
         (m1 (recv-timeout 3000))
         (m2 (recv-timeout 3000)))
    (list (find-down-reason p-err m1 m2)
          (find-down-reason p-ok m1 m2))))

(def test-sysexec () !exec
  (let ((r (sys-exec (list "/bin/sh" "-c" "echo out; echo err >&2") "")))
    (list (car r) (cadr r) (nth 2 r))))

(def run-audit2 () (!actors !exec !try)
  (list (test-sbin) (test-par-future) (test-par-gc64k) (test-monitor) (test-sysexec)))

(print (run-audit2))
EOF

diff_file_dual "audit2_reg" "$W/audit2_reg.aln"
"$W/audit2_reg.x64" --gc-size 65536 >"$W/audit2_x64_64k.out"
cmp -s "$W/audit2_reg.elf.out" "$W/audit2_x64_64k.out" || { echo "FAIL: audit2_reg x64 GC64K"; exit 1; }
PASS_CNT=$((PASS_CNT + 1))
if [ -n "$QEMU" ]; then
  "$QEMU" "$W/audit2_reg.a64" --gc-size 65536 >"$W/audit2_a64_64k.out"
  cmp -s "$W/audit2_reg.elf.out" "$W/audit2_a64_64k.out" || { echo "FAIL: audit2_reg a64 GC64K"; exit 1; }
  PASS_CNT=$((PASS_CNT + 1))
fi

# 8. Hostile TCP wire op 5 (cons bomb) & op 7 (map bomb) rejection (Audit 2 #7)
if command -v bash >/dev/null 2>&1; then
  cat > "$W/tcp_wire_srv.aln" << 'EOF'
(def srv-loop (n) (!actors !io)
  (let ((m (recv-timeout 4000)))
    (if (null m)
      (list (quote timeout) n)
      (if (eq (cdr m) (quote done))
        (list (quote ok) n)
        (progn (print (list (quote srv-got) m)) (srv-loop (+ n 1)))))))

(def main ((port i64)) (!actors !net !io)
  (node-listen 1 port)
  (srv-loop 0))
EOF
  cat > "$W/tcp_wire_gen.aln" << 'EOF'
(def rep-bytes (b n acc)
  (if (<= n 0) (bytes-concat acc) (rep-bytes b (- n 1) (cons b acc))))

(def mk-frame (pid payload)
  (bytes-concat (list (bytes-u32 (len payload)) (bytes-u64 pid) payload)))

(def prep-hs () (!fs-ro !fs-rw)
  (let* ((cookie (read-file "cookie.txt"))
         (g (read-file "g.bin"))
         (ns (substring g 8 40))
         (nc "0123456789abcdef0123456789abcdef")
         (cmac (hmac-sha256 cookie (cat "ALNODE-C" ns nc)))
         (smac (hmac-sha256 cookie (cat "ALNODE-S" nc ns))))
    (bytes-write-file (cat nc cmac) "resp.bin" 420)
    (bytes-write-file smac "expect.bin" 420)))

(def gen-bombs () !fs-rw
  (let* ((pid 4294967297) ;; (1 << 32) | 1
         ;; op 5 cons chain: 132000 * (5, 0) + 0 => 264001 nodes > 262144 limit
         (pair50 (bytes-concat (list (bytes-byte 5) (bytes-byte 0))))
         (k1k (rep-bytes pair50 1000 nil))
         (op5-pl (bytes-concat (list (rep-bytes k1k 132 nil) (bytes-byte 0))))
         ;; op 7 map bomb: tag 7, u32 cnt=65537 (> 65536 map_bgt), followed by 65537 * (0, 0)
         (pair00 (bytes-concat (list (bytes-byte 0) (bytes-byte 0))))
         (m1k (rep-bytes pair00 1024 nil))
         (op7-pl (bytes-concat (list (bytes-byte 7) (bytes-u32 65537)
                                     (rep-bytes m1k 64 nil) pair00)))
         ;; valid symbol 'done frame: tag 4, u32 len=4, "done"
         (done-pl (bytes-concat (list (bytes-byte 4) (bytes-u32 4) "done"))))
    (bytes-write-file (mk-frame pid op5-pl) "bomb5.bin" 420)
    (bytes-write-file (mk-frame pid op7-pl) "bomb7.bin" 420)
    (bytes-write-file (mk-frame pid done-pl) "done.bin" 420)))
EOF
  "$ALIEN" --compiler "$COMP" --backend air-m4b --file "$W/tcp_wire_srv.aln" --out-elf "$W/tcp_wire_srv" >/dev/null
  "$ALIEN" --compiler "$COMP" --backend air-m4b --file "$W/tcp_wire_gen.aln" --out-elf "$W/tcp_wire_gen" >/dev/null
  (cd "$W" && "$W/tcp_wire_gen" --call gen-bombs >/dev/null)
  WPORT=$((26000 + ($$ % 4000)))
  WCOOKIE="wire-bomb-cookie-$$"
  printf '%s' "$WCOOKIE" > "$W/cookie.txt"
  ALIEN_NODE_COOKIE="$WCOOKIE" "$W/tcp_wire_srv" --call main --args "($WPORT)" >"$W/wsrv.out" 2>"$W/wsrv.err" &
  WSPID=$!
  sleep 0.2
  bash -s -- "$W" "$WPORT" << 'BASH'
set -eu
W="$1"; PORT="$2"
send_wire_file() {
  fname="$1"; want_close="$2"
  : > "$W/g.bin"; : > "$W/reply.bin"
  exec 3<>/dev/tcp/127.0.0.1/$PORT
  timeout 4 head -c 40 <&3 > "$W/g.bin" || true
  [ "$(wc -c < "$W/g.bin")" = 40 ] || { echo "FAIL: wire $fname no 40B greeting"; exec 3>&-; exit 1; }
  (cd "$W" && "$W/tcp_wire_gen" --call prep-hs >/dev/null)
  cat "$W/resp.bin" >&3
  timeout 4 head -c 32 <&3 > "$W/reply.bin" || true
  [ "$(wc -c < "$W/reply.bin")" = 32 ] && cmp -s "$W/reply.bin" "$W/expect.bin" || {
    echo "FAIL: wire $fname handshake failed"; exec 3>&-; exit 1;
  }
  cat "$W/$fname" >&3
  if [ "$want_close" = 1 ]; then
    : > "$W/after.bin"
    timeout 2 head -c 1 <&3 > "$W/after.bin" || true
    if [ "$(wc -c < "$W/after.bin")" != 0 ]; then
      echo "FAIL: hostile wire $fname was not closed cleanly"
      exec 3>&-
      exit 1
    fi
  fi
  exec 3>&-
}
send_wire_file "bomb5.bin" 1
send_wire_file "bomb7.bin" 1
send_wire_file "done.bin" 0
BASH
  wait "$WSPID"
  wsrv_out=$(cat -- "$W/wsrv.out")
  if [ "$wsrv_out" != "(ok 0)" ]; then
    echo "FAIL: tcp_wire_srv expected (ok 0), got: $wsrv_out (err: $(cat -- "$W/wsrv.err"))"
    exit 1
  fi
  PASS_CNT=$((PASS_CNT + 1))
fi

# 9. Runtime perf correctness regressions (Knuth D BigInt, O(N) format-sexp, SWAR string-find,
#    i64-vec equal, sha256/hmac-sha256, unix-read-line multi-line, string-to-symbol + GC64K)
cat > "$W/perf_reg.aln" << EOF
(def pow10 (k acc)
  (if (<= k 0) acc (pow10 (- k 1) (* acc 10))))

(def big-pow2 (k acc)
  (if (<= k 0) acc (big-pow2 (- k 1) (* acc 2))))

(def hx-d (n) (substring "0123456789abcdef" n (+ n 1)))
(def hx-loop (s i n acc)
  (if (>= i n)
    (bytes-concat (reverse acc))
    (let ((c (char-code-at s i)))
      (hx-loop s (+ i 1) n (cons (hx-d (fxand c 15)) (cons (hx-d (fxshr c 4)) acc))))))
(def hx (s) (hx-loop s 0 (string-length s) nil))

(def mk-num-list (i n acc)
  (if (>= i n) (reverse acc) (mk-num-list (+ i 1) n (cons i acc))))

(def check-finds (hay i n)
  (if (> i n)
    t
    (let ((needle (substring hay i (+ i 3))))
      (if (= (string-find hay needle 0) i)
        (check-finds hay (+ i 1) n)
        nil))))

(def intern-loop (i n acc)
  (if (>= i n)
    acc
    (let ((sym (string-to-symbol (cat "perf-sym-" (number-to-string i)))))
      (intern-loop (+ i 1) n (cons sym acc)))))

(def ux-ml-srv (spath parent) (!actors !fs-rw !net)
  (let* ((lfd (unix-listen spath))
         (_ (send parent (quote ready)))
         (cfd (unix-accept lfd))
         (l1 (unix-read-line cfd))
         (l2 (unix-read-line cfd))
         (l3 (unix-read-line cfd))
         (_ (unix-close cfd))
         (_ (unix-close lfd)))
    (send parent (list l1 l2 l3))))

(def run-perf () (!actors !fs-rw !net)
  (let* ((p40 (- (pow10 40 1) 1))
         (p20 (- (pow10 20 1) 1))
         (q40 (/ p40 p20))
         (r40 (mod p40 p20))
         ;; s=0 MSB-set 2-limb divisor: d = 2^63 + 2^32 - 1; borrow add-back trigger
         (b63 (big-pow2 63 1))
         (b32 (big-pow2 32 1))
         (b96 (big-pow2 96 1))
         (d-msb (+ b63 (- b32 1)))
         (u-bor (+ (* (- b32 1) b63) (* (- b32 1) b32) 7))
         (qb (/ u-bor d-msb))
         (rb (mod u-bor d-msb))
         (bor-ok (= (+ (* qb d-msb) rb) u-bor))
         ;; Negative sign combinations (floored div/mod) + na < nb
         (na (* -1 p40))
         (nb (* -1 p20))
         (u-m (+ (* p20 3) 7))
         (u-mn (- 0 u-m))
         (neg-ok (and (= (/ na p20) (* -1 q40))
                      (= (/ p40 nb) (* -1 q40))
                      (= (/ na nb) q40)
                      (= (+ (* (/ u-mn p20) p20) (mod u-mn p20)) u-mn)
                      (= (mod u-mn p20) (- p20 7))
                      (= (+ (* (/ u-m nb) nb) (mod u-m nb)) u-m)
                      (= (mod u-m nb) (- 7 p20))
                      (= (/ p20 p40) 0)
                      (= (mod p20 p40) p20)))
         ;; O(N) format-sexp on 500-element list and vector
         (lst500 (mk-num-list 0 500 nil))
         (vec500 (apply vec lst500))
         (fsl (format-sexp lst500))
         (fsv (format-sexp vec500))
         (fs-ok (and (equal (car (parse-lisp fsl)) lst500)
                     (equal (car (parse-lisp fsv)) vec500)))
         ;; SWAR string-find across 8-byte boundaries, short haystack, missing, empty
         (hay "0123456789abcdefghijklmnopqrstuvwxyzABCD")
         (sf-ok (and (check-finds hay 0 36)
                     (= (string-find hay "xyz" 10) 33)
                     (= (string-find hay "NOTHERE" 0) -1)
                     (= (string-find hay "" 5) 5)
                     (= (string-find "abcdef" "de" 0) 3)
                     (= (string-find "abcdef" "efg" 0) -1)))
         ;; i64-vec equal
         (iv1 (i64-vec-set (i64-vec-set (i64-vec-make 2 0) 0 -999999999999) 1 1234567890123))
         (iv2 (i64-vec-set (i64-vec-set (i64-vec-make 2 0) 0 -999999999999) 1 1234567890123))
         (iv3 (i64-vec-set (i64-vec-make 2 0) 0 -999999999999))
         (iv-ok (and (equal iv1 iv2) (not (equal iv1 iv3)) (not (equal iv1 (i64-vec-make 3 0)))))
         ;; sha256 & hmac-sha256 RFC vectors
         (cr-ok (and (equal (hx (sha256 "abc")) "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
                     (equal (hx (hmac-sha256 "Jefe" "what do ya want for nothing?")) "5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843")))
         ;; unix-read-line multi-line payload
         (spath "$W/perf_ux.sock")
         (_u1 (sys-unlink spath))
         (_sp (spawn ux-ml-srv (list spath (self))))
         (_ry (recv))
         (cfd (unix-connect spath))
         (_uw (unix-write cfd "line1\nline2\nline3\n"))
         (_uc (unix-close cfd))
         (lines (recv))
         (_u2 (sys-unlink spath))
         ;; 500 symbols intern + identity + lookup
         (syms (intern-loop 0 500 nil))
         (sym42 (string-to-symbol "PERF-SYM-42"))
         (sym-ok (and (= (len syms) 500)
                      (eq sym42 (nth (- 499 42) syms))
                      (= (map-get (map-put (make-map) sym42 777) (string-to-symbol "perf-sym-42")) 777))))
    (list (= q40 (+ (pow10 20 1) 1)) (= r40 0) bor-ok neg-ok fs-ok sf-ok iv-ok cr-ok lines sym-ok)))

(print (run-perf))
EOF

diff_file_dual "perf_reg" "$W/perf_reg.aln"
"$W/perf_reg.x64" --gc-size 65536 >"$W/perf_x64_64k.out"
cmp -s "$W/perf_reg.elf.out" "$W/perf_x64_64k.out" || { echo "FAIL: perf_reg x64 GC64K"; exit 1; }
PASS_CNT=$((PASS_CNT + 1))
if [ -n "$QEMU" ]; then
  "$QEMU" "$W/perf_reg.a64" --gc-size 65536 >"$W/perf_a64_64k.out"
  cmp -s "$W/perf_reg.elf.out" "$W/perf_a64_64k.out" || { echo "FAIL: perf_reg a64 GC64K"; exit 1; }
  PASS_CNT=$((PASS_CNT + 1))
fi

# 10. Round 2 audit & perf regressions
# 10a. BCE wrap (-O2 legacy elf vs default elf vs air-m4b + positive loop)
cat > "$W/r2_bce.aln" << 'EOF'
(def leak ((v u8-vec) (n int) (i int))
  (if (and (fx>= i 0) (fx<= n (u8-vec-len v)) (fx< i (fx- n 1)))
    (u8-vec-ref v i)
    -1))

(def sum-pairs ((v u8-vec) i acc)
  (if (fx< i (fx- (u8-vec-len v) 1))
    (sum-pairs v (fx+ i 1) (+ acc (u8-vec-ref v i) (u8-vec-ref v (fx+ i 1))))
    acc))

(def main-pos ()
  (let ((v (u8-vec-set (u8-vec-set (u8-vec-set (u8-vec-make 3 0) 0 10) 1 20) 2 30)))
    (sum-pairs v 0 0)))

(def main-neg ()
  (leak (u8-vec-make 2 0) (- 0 4611686018427387904) 100000))

(def main-fxmin ()
  (leak (u8-vec-make 2 0) (- 0 1152921504606846976) 100000))
EOF
"$ALIEN" --compiler "$COMP" --backend elf -O2 --file "$W/r2_bce.aln" --out-elf "$W/r2_bce.elf_o2" >/dev/null
"$ALIEN" --compiler "$COMP" --backend elf --file "$W/r2_bce.aln" --out-elf "$W/r2_bce.elf" >/dev/null
"$ALIEN" --compiler "$COMP" --backend air-m4b --file "$W/r2_bce.aln" --out-elf "$W/r2_bce.m4b" >/dev/null
for b in r2_bce.elf_o2 r2_bce.elf r2_bce.m4b; do
  pos_out=$("$W/$b" --call main-pos)
  if [ "$pos_out" != "80" ]; then
    echo "FAIL: $b main-pos expected 80, got: $pos_out"
    exit 1
  fi
  for fn in main-neg main-fxmin; do
    rc=0
    out=$("$W/$b" --call "$fn" 2>&1) || rc=$?
    if [ "$rc" = 0 ] || [ "$rc" = 139 ] || [ "$rc" = 134 ]; then
      echo "FAIL: $b $fn unsafe rc=$rc out=$out"
      exit 1
    fi
  done
done
PASS_CNT=$((PASS_CNT + 1))

# 10b. values > 8 rejected at compile time; values == 8 compiles & matches across all 3
cat > "$W/r2_val9.aln" << 'EOF'
(def f () (values 1 2 3 4 5 6 7 8 9))
(print (f))
EOF
for tgt in "--backend elf" "--backend air-m4b" "--target aarch64-linux"; do
  v9_rc=0
  v9_out=$("$ALIEN" --compiler "$COMP" $tgt --file "$W/r2_val9.aln" --out-elf "$W/r2_v9" 2>&1) || v9_rc=$?
  if [ "$v9_rc" = 0 ] || [ "$v9_rc" = 139 ] || [ "$v9_rc" = 134 ] || [ -z "$v9_out" ]; then
    echo "FAIL: values > 8 not cleanly rejected on $tgt (rc=$v9_rc out=$v9_out)"
    exit 1
  fi
done
PASS_CNT=$((PASS_CNT + 1))

cat > "$W/r2_val8.aln" << 'EOF'
(def f () (values 1 2 3 4 5 6 7 8))
(print (mv-let (a b c d e g h i) (f) (list a b c d e g h i)))
EOF
diff_file_dual "r2_val8" "$W/r2_val8.aln"
if [ "$(cat -- "$W/r2_val8.elf.out")" != "(1 2 3 4 5 6 7 8)" ]; then
  echo "FAIL: r2_val8 unexpected output: $(cat -- "$W/r2_val8.elf.out")"
  exit 1
fi
PASS_CNT=$((PASS_CNT + 1))

# 10c. > 1030 params rejected cleanly on air-m4b and aarch64-linux
i=1
{
  printf '(def big ('
  while [ "$i" -le 1031 ]; do
    [ "$i" -gt 1 ] && printf ' '
    printf 'p%d' "$i"
    i=$((i + 1))
  done
  printf ') p1)\n(print 1)\n'
} > "$W/r2_p1031.aln"
for tgt in "--backend air-m4b" "--target aarch64-linux"; do
  p_rc=0
  p_out=$("$ALIEN" --compiler "$COMP" $tgt --file "$W/r2_p1031.aln" --out-elf "$W/r2_p1031" 2>&1) || p_rc=$?
  if [ "$p_rc" = 0 ] || [ "$p_rc" = 139 ] || [ "$p_rc" = 134 ] || [ -z "$p_out" ]; then
    echo "FAIL: >1030 params not cleanly rejected on $tgt (rc=$p_rc out=$p_out)"
    exit 1
  fi
done
PASS_CNT=$((PASS_CNT + 1))

# 10d. Encode/unwind: deep nested list (depth 300) in xa-try + follow-up send/recv
cat > "$W/r2_enc_unwind.aln" << 'EOF'
(def mk-deep (n acc)
  (if (<= n 0) acc (mk-deep (- n 1) (list acc))))

(def test-enc () (!actors !try)
  (let* ((deep (mk-deep 300 1))
         (r (xa-try (lambda () (send (self) deep))))
         (_ (send (self) (quote ok)))
         (got (recv)))
    (list (vec-ref r 0) (stringp (vec-ref r 1)) got)))

(print (test-enc))
EOF
"$ALIEN" --compiler "$COMP" --backend air-m4b --file "$W/r2_enc_unwind.aln" --out-elf "$W/r2_enc.x64" >/dev/null
"$ALIEN" --compiler "$COMP" --target aarch64-linux --file "$W/r2_enc_unwind.aln" --out-elf "$W/r2_enc.a64" >/dev/null
for args in "" "--gc-size 65536"; do
  enc_x64=$("$W/r2_enc.x64" $args)
  if [ "$enc_x64" != "(err t ok)" ]; then
    echo "FAIL: r2_enc_unwind x64 ($args) got: $enc_x64"
    exit 1
  fi
  if [ -n "$QEMU" ]; then
    enc_a64=$("$QEMU" "$W/r2_enc.a64" $args)
    if [ "$enc_a64" != "(err t ok)" ]; then
      echo "FAIL: r2_enc_unwind a64 ($args) got: $enc_a64"
      exit 1
    fi
  fi
done
PASS_CNT=$((PASS_CNT + 1))

# 10e. Non-JIT binary stubs (--sandbox-worker & --jit-aln exit non-zero cleanly, --call main works)
cat > "$W/r2_nonjit.aln" << 'EOF'
(def main () (+ 40 2))
EOF
printf '%s\n' '(def main () 99)' > "$W/r2_jit_other.aln"
"$ALIEN" --compiler "$COMP" --backend air-m4b --file "$W/r2_nonjit.aln" --out-elf "$W/r2_nj.x64" >/dev/null
"$ALIEN" --compiler "$COMP" --target aarch64-linux --file "$W/r2_nonjit.aln" --out-elf "$W/r2_nj.a64" >/dev/null
sbw_x64_rc=0
"$W/r2_nj.x64" --sandbox-worker >"$W/sbw_x64.out" 2>"$W/sbw_x64.err" || sbw_x64_rc=$?
if [ "$sbw_x64_rc" = 0 ] || [ "$sbw_x64_rc" = 139 ] || [ "$sbw_x64_rc" = 134 ]; then
  echo "FAIL: non-JIT air-m4b --sandbox-worker bad rc=$sbw_x64_rc"
  exit 1
fi
jitaln_x64_rc=0
"$W/r2_nj.x64" --jit-aln "$W/r2_jit_other.aln" --call main >"$W/ja_x64.out" 2>"$W/ja_x64.err" || jitaln_x64_rc=$?
if [ "$jitaln_x64_rc" = 0 ] || [ "$jitaln_x64_rc" = 139 ] || [ "$jitaln_x64_rc" = 134 ]; then
  echo "FAIL: non-JIT air-m4b --jit-aln bad rc=$jitaln_x64_rc (out=$(cat -- "$W/ja_x64.out"))"
  exit 1
fi
nj_x64_main=$("$W/r2_nj.x64" --call main)
if [ "$nj_x64_main" != "42" ]; then
  echo "FAIL: non-JIT air-m4b --call main got: $nj_x64_main"
  exit 1
fi
PASS_CNT=$((PASS_CNT + 1))

if [ -n "$QEMU" ]; then
  sbw_a64_rc=0
  "$QEMU" "$W/r2_nj.a64" --sandbox-worker >"$W/sbw_a64.out" 2>"$W/sbw_a64.err" || sbw_a64_rc=$?
  if [ "$sbw_a64_rc" = 0 ] || [ "$sbw_a64_rc" = 139 ] || [ "$sbw_a64_rc" = 134 ]; then
    echo "FAIL: non-JIT aarch64-linux --sandbox-worker bad rc=$sbw_a64_rc"
    exit 1
  fi
  jitaln_a64_rc=0
  "$QEMU" "$W/r2_nj.a64" --jit-aln "$W/r2_jit_other.aln" --call main >"$W/ja_a64.out" 2>"$W/ja_a64.err" || jitaln_a64_rc=$?
  if [ "$jitaln_a64_rc" = 0 ] || [ "$jitaln_a64_rc" = 139 ] || [ "$jitaln_a64_rc" = 134 ]; then
    echo "FAIL: non-JIT aarch64-linux --jit-aln bad rc=$jitaln_a64_rc (out=$(cat -- "$W/ja_a64.out"))"
    exit 1
  fi
  nj_a64_main=$("$QEMU" "$W/r2_nj.a64" --call main)
  if [ "$nj_a64_main" != "42" ]; then
    echo "FAIL: non-JIT aarch64-linux --call main got: $nj_a64_main"
    exit 1
  fi
  PASS_CNT=$((PASS_CNT + 1))
fi

# 10f. Round 2 perf correctness: f64 parse edge suite, HMAC-SHA256 RFC 4231 1-7 + len boundaries, 512/513-char syms & slices
cat > "$W/r2_perf.aln" << 'EOF'
(def rep-str (s n)
  (cond
    ((<= n 0) "")
    ((= n 1) s)
    (t (let ((h (rep-str s (fxshr n 1))))
         (if (= (fxand n 1) 1) (cat h h s) (cat h h))))))

(def rep-byte (b n acc)
  (if (<= n 0) (bytes-concat acc) (rep-byte b (- n 1) (cons b acc))))

(def hx-d (n) (substring "0123456789abcdef" n (+ n 1)))
(def hx-loop (s i n acc)
  (if (>= i n)
    (bytes-concat (reverse acc))
    (let ((c (char-code-at s i)))
      (hx-loop s (+ i 1) n (cons (hx-d (fxand c 15)) (cons (hx-d (fxshr c 4)) acc))))))
(def hx (s) (hx-loop s 0 (string-length s) nil))

(def f64-list (xs acc)
  (if (null xs) (reverse acc) (f64-list (cdr xs) (cons (f64->str (f64 (car xs))) acc))))

(def hmac-lens (xs acc)
  (if (null xs)
    (reverse acc)
    (hmac-lens (cdr xs) (cons (hx (hmac-sha256 "hmac-key-edge" (rep-str "a" (car xs)))) acc))))

(def test-f64-edges ()
  (f64-list
    (list "9007199254740993"
          "2.2250738585072011e-308"
          "5e-324"
          "1e308"
          "1e400"
          "0.1"
          "-0.0"
          "1e-400"
          "123456789012345678901234567890"
          ".5"
          "-.5e-3"
          "1.7976931348623157e308"
          "1.7976931348623158079e308"
          "1.7976931348623159e308"
          "-1e309"
          "9007199254740992.9999999999999999999"
          "9007199254740993.0000000000000000001"
          "4503599627370496.5"
          "2.2250738585072012e-308"
          "4.9406564584124654e-324"
          "2.4703282292062328e-324")
    nil))

(def test-hmac-rfc4231 ()
  (let* ((k1 (rep-byte (bytes-byte 11) 20 nil))
         (d1 "Hi There")
         (k2 "Jefe")
         (d2 "what do ya want for nothing?")
         (k3 (rep-byte (bytes-byte 170) 20 nil))
         (d3 (rep-byte (bytes-byte 221) 50 nil))
         (k4 (bytes-concat (list (bytes-byte 1) (bytes-byte 2) (bytes-byte 3) (bytes-byte 4) (bytes-byte 5)
                                 (bytes-byte 6) (bytes-byte 7) (bytes-byte 8) (bytes-byte 9) (bytes-byte 10)
                                 (bytes-byte 11) (bytes-byte 12) (bytes-byte 13) (bytes-byte 14) (bytes-byte 15)
                                 (bytes-byte 16) (bytes-byte 17) (bytes-byte 18) (bytes-byte 19) (bytes-byte 20)
                                 (bytes-byte 21) (bytes-byte 22) (bytes-byte 23) (bytes-byte 24) (bytes-byte 25))))
         (d4 (rep-byte (bytes-byte 205) 50 nil))
         (k5 (rep-byte (bytes-byte 12) 20 nil))
         (d5 "Test With Truncation")
         (k6 (rep-byte (bytes-byte 170) 131 nil))
         (d6 "Test Using Larger Than Block-Size Key - Hash Key First")
         (k7 (rep-byte (bytes-byte 170) 131 nil))
         (d7 "This is a test using a larger than block-size key and a larger than block-size data. The key needs to be hashed before being used by the HMAC algorithm.")
         (lres (hmac-lens (list 0 55 56 63 64 119 120) nil)))
    (list (hx (hmac-sha256 k1 d1))
          (hx (hmac-sha256 k2 d2))
          (hx (hmac-sha256 k3 d3))
          (hx (hmac-sha256 k4 d4))
          (hx (hmac-sha256 k5 d5))
          (hx (hmac-sha256 k6 d6))
          (hx (hmac-sha256 k7 d7))
          lres)))

(def test-sym512 ()
  (let* ((s512 (rep-str "a" 512))
         (s513 (rep-str "b" 513))
         (big520 (cat "xx " (rep-str "c" 513) " yy"))
         (sl512 (slice big520 3 515))
         (sl513 (slice big520 3 516))
         (sub512 (substring big520 3 515))
         (sub513 (substring big520 3 516))
         (p512 (car (parse-lisp s512)))
         (p513 (car (parse-lisp s513)))
         (ps512 (car (parse-lisp (slice-to-string sl512))))
         (ps513 (car (parse-lisp (slice-to-string sl513))))
         (q512 (string-to-symbol s512))
         (q513 (string-to-symbol s513))
         (r512 (string-to-symbol sub512))
         (r513 (string-to-symbol sub513)))
    (list (eq p512 q512)
          (eq p513 q513)
          (eq ps512 r512)
          (eq ps513 r513)
          (eq r512 (string-to-symbol (rep-str "c" 512)))
          (eq r513 (string-to-symbol (rep-str "c" 513)))
          (not (eq p512 p513)))))

(print (list (test-f64-edges) (test-hmac-rfc4231) (test-sym512)))
EOF

diff_file_dual "r2_perf" "$W/r2_perf.aln"
ALIEN_NO_SHA_NI=1 "$W/r2_perf.elf" >"$W/r2_perf_elf_noshani.out"
cmp -s "$W/r2_perf.elf.out" "$W/r2_perf_elf_noshani.out" || { echo "FAIL: r2_perf elf ALIEN_NO_SHA_NI=1"; exit 1; }
PASS_CNT=$((PASS_CNT + 1))
ALIEN_NO_SHA_NI=1 "$W/r2_perf.x64" >"$W/r2_perf_x64_noshani.out"
cmp -s "$W/r2_perf.elf.out" "$W/r2_perf_x64_noshani.out" || { echo "FAIL: r2_perf x64 ALIEN_NO_SHA_NI=1"; exit 1; }
PASS_CNT=$((PASS_CNT + 1))
"$W/r2_perf.x64" --gc-size 65536 >"$W/r2_perf_x64_64k.out"
cmp -s "$W/r2_perf.elf.out" "$W/r2_perf_x64_64k.out" || { echo "FAIL: r2_perf x64 GC64K"; exit 1; }
PASS_CNT=$((PASS_CNT + 1))
if [ -n "$QEMU" ]; then
  "$QEMU" "$W/r2_perf.a64" --gc-size 65536 >"$W/r2_perf_a64_64k.out"
  cmp -s "$W/r2_perf.elf.out" "$W/r2_perf_a64_64k.out" || { echo "FAIL: r2_perf a64 GC64K"; exit 1; }
  PASS_CNT=$((PASS_CNT + 1))
fi

# 11. Round 3 regressions
# 11a. -O2 hygiene (legacy elf -O1 vs -O2) + positive struct ctor/pred/accessor
cat > "$W/r3_o2_hyg.aln" << 'EOF'
(def bad (x) (if (= 1 1) (vec-ref x 0) (error "bad")))
(def main () (let ((v (vec 42)) (= (lambda (a b) nil))) (bad v)))
(print (main))
EOF
"$ALIEN" --compiler "$COMP" --backend elf -O1 --file "$W/r3_o2_hyg.aln" --out-elf "$W/r3_hyg.o1" >/dev/null
"$ALIEN" --compiler "$COMP" --backend elf -O2 --file "$W/r3_o2_hyg.aln" --out-elf "$W/r3_hyg.o2" >/dev/null
hyg_o1=$("$W/r3_hyg.o1")
hyg_o2=$("$W/r3_hyg.o2")
if [ "$hyg_o1" != "42" ] || [ "$hyg_o2" != "42" ]; then
  echo "FAIL: r3_o2_hyg mismatch: o1='$hyg_o1' o2='$hyg_o2'"
  exit 1
fi
PASS_CNT=$((PASS_CNT + 1))

cat > "$W/r3_o2_struct.aln" << 'EOF'
(defstruct Pt (x i64) (y i64))
(def sum-pt (p)
  (if (Pt-p p) (+ (Pt-x p) (Pt-y p)) -1))
(def main ()
  (let ((p (make-Pt 17 25)))
    (list (Pt-p p) (Pt-p (vec 1 2)) (Pt-x p) (Pt-y p) (sum-pt p))))
(print (main))
EOF
"$ALIEN" --compiler "$COMP" --backend elf -O1 --file "$W/r3_o2_struct.aln" --out-elf "$W/r3_st.o1" >/dev/null
"$ALIEN" --compiler "$COMP" --backend elf -O2 --file "$W/r3_o2_struct.aln" --out-elf "$W/r3_st.o2" >/dev/null
st_o1=$("$W/r3_st.o1")
st_o2=$("$W/r3_st.o2")
if [ "$st_o1" != "(t nil 17 25 42)" ] || [ "$st_o2" != "(t nil 17 25 42)" ]; then
  echo "FAIL: r3_o2_struct mismatch: o1='$st_o1' o2='$st_o2'"
  exit 1
fi
PASS_CNT=$((PASS_CNT + 1))

# 11b. Module privacy: macro-constructed m/secret reference must fail to compile; legit module works
cat > "$W/r3_mod_priv_bad.aln" << 'EOF'
(module m (export pub) (def- secret () 42) (def pub () (secret)))
(defmacro mk () (list 'def (sym (cat "m" "/steal")) '() (list (sym (cat "m" "/secret")))))
(mk)
(print (m/steal))
EOF
for tgt in "--backend elf" "--backend air-m4b" "--target aarch64-linux"; do
  mp_rc=0
  mp_out=$("$ALIEN" --compiler "$COMP" $tgt --file "$W/r3_mod_priv_bad.aln" --out-elf "$W/r3_mp_bad" 2>&1) || mp_rc=$?
  if [ "$mp_rc" = 0 ] || [ "$mp_rc" = 139 ] || [ "$mp_rc" = 134 ] || [ -z "$mp_out" ]; then
    echo "FAIL: module privacy bypass compiled or crashed on $tgt (rc=$mp_rc out=$mp_out)"
    exit 1
  fi
done
PASS_CNT=$((PASS_CNT + 1))

cat > "$W/r3_mod_priv_ok.aln" << 'EOF'
(module m
  (export pub)
  (def- secret () 42)
  (def pub () (+ (secret) 1)))
(import m)
(print (list (pub) (m/pub)))
EOF
diff_file_dual "r3_mod_priv_ok" "$W/r3_mod_priv_ok.aln"
if [ "$(cat -- "$W/r3_mod_priv_ok.elf.out")" != "(43 43)" ]; then
  echo "FAIL: r3_mod_priv_ok unexpected output: $(cat -- "$W/r3_mod_priv_ok.elf.out")"
  exit 1
fi
PASS_CNT=$((PASS_CNT + 1))

# 11c. force inside xa-try + long symbol parse (R3W2) on air-m4b & aarch64 (default + GC64K)
cat > "$W/r3_force_try.aln" << 'EOF'
(def blow-stack (n)
  (if (<= n 0) 0 (+ 1 (blow-stack (- n 1)))))

(def find-limit-rec (n)
  (!try)
  (let ((r (xa-try (lambda () (blow-stack n)))))
    (if (eq (vec-ref r 0) 'err)
      n
      (find-limit-rec (+ n 20)))))

(def recurse-then-force (n depth-in-fut)
  (!actors)
  (if (<= n 0)
    (let* ((cap (list 1 2 3))
           (f (future (+ (car cap) (blow-stack depth-in-fut)))))
      (force f))
    (+ 0 (recurse-then-force (- n 1) depth-in-fut))))

(def make-long-str (n acc)
  (if (<= n 0) acc (make-long-str (- n 1) (cat acc "A"))))

(def main ()
  (!actors !try !io)
  (let* ((r1 (xa-try (lambda () (force (future (error "x"))))))
         (_ (if (not (and (eq (vec-ref r1 0) 'err) (equal (vec-ref r1 1) "x")))
              (error "fail-1" r1)))
         (f2 (future (error "twice")))
         (r2a (xa-try (lambda () (force f2))))
         (r2b (xa-try (lambda () (force f2))))
         (_ (if (not (and (eq (vec-ref r2a 0) 'err) (eq (vec-ref r2b 0) 'err)))
              (error "fail-2" (list r2a r2b))))
         (lim (find-limit-rec 8000))
         (near (if (> lim 100) (- lim 100) 100))
         (r3 (xa-try (lambda () (recurse-then-force near 500))))
         (_ (if (not (eq (vec-ref r3 0) 'err))
              (error "fail-3" (list lim near r3))))
         (f4b (future (error "nested-err")))
         (f4a (future (force f4b)))
         (r4a (xa-try (lambda () (force f4a))))
         (r4b (xa-try (lambda () (force f4a))))
         (r4c (xa-try (lambda () (force f4b))))
         (_ (if (not (and (eq (vec-ref r4a 0) 'err) (eq (vec-ref r4b 0) 'err) (eq (vec-ref r4c 0) 'err)))
              (error "fail-4" (list r4a r4b r4c))))
         (r5 (xa-try (lambda () (let ((f5 (future (+ 20 22)))) (force f5)))))
         (_ (if (not (and (eq (vec-ref r5 0) 'ok) (= (vec-ref r5 1) 42)))
              (error "fail-5" r5)))
         (ls (make-long-str 600 ""))
         (sym1 (sym ls))
         (sym2 (sym ls))
         (_ (if (not (eq sym1 sym2)) (error "fail-6")))
         (parsed (parse-lisp (cat "|" ls "|")))
         (_ (if (not (eq (car parsed) sym1)) (error "fail-6b"))))
    (print "PASS-R3W2")))
EOF
"$ALIEN" --compiler "$COMP" --backend air-m4b --file "$W/r3_force_try.aln" --out-elf "$W/r3_ft.x64" >/dev/null
"$ALIEN" --compiler "$COMP" --target aarch64-linux --file "$W/r3_force_try.aln" --out-elf "$W/r3_ft.a64" >/dev/null
ft_exp=$(printf 'PASS-R3W2\n"PASS-R3W2"')
for args in "" "--gc-size 65536"; do
  ft_x64=$("$W/r3_ft.x64" $args --call main)
  if [ "$ft_x64" != "$ft_exp" ]; then
    echo "FAIL: r3_force_try x64 ($args) got: $ft_x64"
    exit 1
  fi
  if [ -n "$QEMU" ]; then
    ft_a64=$("$QEMU" "$W/r3_ft.a64" $args --call main)
    if [ "$ft_a64" != "$ft_exp" ]; then
      echo "FAIL: r3_force_try a64 ($args) got: $ft_a64"
      exit 1
    fi
  fi
done
PASS_CNT=$((PASS_CNT + 1))

# 11d. f64 print parity (R3W8): elf vs air-m4b vs air-m4b GC64K vs aarch64
cat > "$W/r3_f64_parity.aln" << 'EOF'
(def prng-next (s)
  (fxand (+ (* s 69069) 12345) 2147483647))

(def pow2-loop (e base acc)
  (if (<= e 0) acc
    (let ((acc2 (if (= (fxand e 1) 1) (f64* acc base) acc))
          (e2 (fxshr e 1)))
      (if (= e2 0) acc2
        (pow2-loop e2 (f64* base base) acc2)))))

(def mk-pow2 (e)
  (if (= e 0) (f64 1)
    (if (> e 0) (pow2-loop e (f64 2) (f64 1))
      (pow2-loop (- 0 e) (f64 0.5) (f64 1)))))

(def mk-f64 (mi ex neg)
  (let ((v (f64* (f64 mi) (mk-pow2 ex))))
    (if (= neg 0) v (f64* v (f64 -1)))))

(def same-f64 (a b)
  (if (f64= a (f64 0))
    (and (f64= b (f64 0))
         (equal (f64< (f64/ (f64 1) a) (f64 0))
                (f64< (f64/ (f64 1) b) (f64 0))))
    (f64= a b)))

(def emit-one (v h rt-bad) !io
  (let* ((s (f64->str v))
         (ok (if (or (equal s "nan") (equal s "inf") (equal s "-inf"))
               t
               (same-f64 v (f64 s))))
         (h1 (fxand (+ (* h 131) (len s)) 1073741823)))
    (print s)
    (cons h1 (if ok rt-bad (+ rt-bad 1)))))

(def run-specials (xs h bad) !io
  (if (null xs) (cons h bad)
    (let ((r (emit-one (car xs) h bad)))
      (run-specials (cdr xs) (car r) (cdr r)))))

(def run-ints (i n h bad) !io
  (if (>= i n) (cons h bad)
    (let* ((r1 (emit-one (f64 i) h bad))
           (r2 (emit-one (f64 (- 0 i)) (car r1) (cdr r1))))
      (run-ints (+ i 1) n (car r2) (cdr r2)))))

(def run-subnormals (i n s h bad) !io
  (if (>= i n) (cons h bad)
    (let* ((s1 (prng-next s))
           (s2 (prng-next s1))
           (m52 (+ (* (fxand s1 2097151) 2147483648) s2))
           (mi (if (= i 0) 1 (if (< i 64) i (+ 1 m52))))
           (v (mk-f64 mi -1074 (fxand i 1)))
           (r (emit-one v h bad)))
      (run-subnormals (+ i 1) n s2 (car r) (cdr r)))))

(def run-pow2-loop (ex max-ex h bad) !io
  (if (> ex max-ex) (cons h bad)
    (let* ((r1 (emit-one (mk-f64 4503599627370496 ex 0) h bad))
           (r2 (emit-one (mk-f64 4503599627370495 ex 0) (car r1) (cdr r1)))
           (r3 (emit-one (mk-f64 4503599627370497 ex 0) (car r2) (cdr r2)))
           (r4 (emit-one (mk-f64 9007199254740991 ex 1) (car r3) (cdr r3))))
      (run-pow2-loop (+ ex 7) max-ex (car r4) (cdr r4)))))

(def run-pow10-loop (e max-e cur-pos cur-neg h bad) !io
  (if (> e max-e) (cons h bad)
    (let* ((r1 (emit-one cur-pos h bad))
           (r2 (emit-one cur-neg (car r1) (cdr r1))))
      (run-pow10-loop (+ e 1) max-e (f64* cur-pos (f64 10)) (f64/ cur-neg (f64 10)) (car r2) (cdr r2)))))

(def run-rand (i n s h bad) !io
  (if (>= i n) (cons h bad)
    (let* ((s1 (prng-next s))
           (s2 (prng-next s1))
           (s3 (prng-next s2))
           (m52 (+ (* (fxand s1 2097151) 2147483648) s2))
           (e-raw (mod s3 2047))
           (mi (if (= e-raw 0) (if (= m52 0) 1 m52) (+ 4503599627370496 m52)))
           (ex (if (= e-raw 0) -1074 (- e-raw 1075)))
           (v (mk-f64 mi ex (fxand (fxshr s3 12) 1)))
           (r (emit-one v h bad)))
      (run-rand (+ i 1) n s3 (car r) (cdr r)))))

(def main () !io
  (let* ((specs (list (f64 0) (f64 -0.0) (f64 "1e400") (f64 "-1e400")
                      (f64/ (f64 0) (f64 0))
                      (f64 "0.1") (f64 "0.2") (f64 "0.3") (f64 "0.5")
                      (f64 "1e-5") (f64 "1e-4") (f64 "1e14") (f64 "1e15") (f64 "1e16")
                      (f64 "1e21") (f64 "1e22") (f64 "1e23")
                      (f64 4503599627370496) (f64 9007199254740991)
                      (mk-f64 9007199254740991 971 0)
                      (mk-f64 9007199254740991 971 1)
                      (mk-f64 4503599627370496 -1074 0)
                      (mk-f64 1 -1074 0) (mk-f64 1 -1074 1)))
         (r1 (run-specials specs 0 0))
         (r2 (run-ints 0 300 (car r1) (cdr r1)))
         (r3 (run-subnormals 0 1000 424242 (car r2) (cdr r2)))
         (r4 (run-pow2-loop -1074 971 (car r3) (cdr r3)))
         (r5 (run-pow10-loop 0 25 (f64 1) (f64 1) (car r4) (cdr r4)))
         (r6 (run-rand 0 8000 987654321 (car r5) (cdr r5))))
    (print (list 'DONE (car r6) (cdr r6)))))
EOF
diff_file_dual "r3_f64_parity" "$W/r3_f64_parity.aln" --call main
"$W/r3_f64_parity.x64" --gc-size 65536 --call main >"$W/r3_f64_x64_64k.out"
cmp -s "$W/r3_f64_parity.elf.out" "$W/r3_f64_x64_64k.out" || { echo "FAIL: r3_f64_parity x64 GC64K"; exit 1; }
if [ "$(tail -n 1 "$W/r3_f64_parity.elf.out")" != "(done 25759830 0)" ]; then
  echo "FAIL: r3_f64_parity unexpected tail: $(tail -n 1 "$W/r3_f64_parity.elf.out")"
  exit 1
fi
PASS_CNT=$((PASS_CNT + 1))

# 11e. Division by constants (/, mod, fx/, fxmod, int->str) across elf vs air-m4b vs aarch64
cat > "$W/r3_div_const.aln" << 'EOF'
(def divmod-consts (x)
  (list
    (/ x 1) (mod x 1)
    (/ x 2) (mod x 2)
    (/ x 3) (mod x 3)
    (/ x 5) (mod x 5)
    (/ x 7) (mod x 7)
    (/ x 10) (mod x 10)
    (/ x 100) (mod x 100)
    (/ x 1000) (mod x 1000)
    (/ x 1000000000) (mod x 1000000000)
    (str x)))

(def fx-divmod-consts (x)
  (list
    (fx/ x 1) (fxmod x 1)
    (fx/ x 2) (fxmod x 2)
    (fx/ x 3) (fxmod x 3)
    (fx/ x 5) (fxmod x 5)
    (fx/ x 7) (fxmod x 7)
    (fx/ x 10) (fxmod x 10)
    (fx/ x 100) (fxmod x 100)
    (fx/ x 1000) (fxmod x 1000)
    (fx/ x 1000000000) (fxmod x 1000000000)))

(def run-xs (xs acc)
  (if (null xs) (reverse acc) (run-xs (cdr xs) (cons (divmod-consts (car xs)) acc))))

(def run-fxs (xs acc)
  (if (null xs) (reverse acc) (run-fxs (cdr xs) (cons (fx-divmod-consts (car xs)) acc))))

(def main ()
  (let ((fxs (list 0 1 2 9 10 11 99 100 101 2147483648 1152921504606846975 -1 -10 -101))
        (bigs (list 1152921504606846976 9223372036854775807 1208925819614629174706179 -1208925819614629174706179)))
    (list (run-fxs fxs nil)
          (run-xs fxs nil)
          (run-xs bigs nil))))

(print (main))
EOF
diff_file_dual "r3_div_const" "$W/r3_div_const.aln"
[ -s "$W/r3_div_const.elf.out" ] || { echo "FAIL: r3_div_const empty output"; exit 1; }
PASS_CNT=$((PASS_CNT + 1))

# 11f. Compare/branch (incl. f64 NaN), select (max/min/abs), memset/memcpy (u8-vec-make/substring/bytes-concat), clz
cat > "$W/r3_cmp_sel_mem_clz.aln" << 'EOF'
(def fcmp-if (a b)
  (list
    (if (f64< a b) 1 0)
    (if (f64> a b) 1 0)
    (if (f64= a b) 1 0)
    (if (not (f64< a b)) 1 0)
    (if (not (f64> a b)) 1 0)
    (if (not (f64= a b)) 1 0)
    (if (f64< a b) 'lt 'ge)))

(def my-max ((a i64) (b i64)) -> i64 (if (> a b) a b))
(def my-min ((a i64) (b i64)) -> i64 (if (< a b) a b))
(def my-abs ((a i64)) -> i64 (if (< a 0) (- 0 a) a))

(def fx-selects (a b)
  (list
    (if (fx< a b) a b)
    (if (fx> a b) a b)
    (if (fx<= a b) 1 0)
    (if (fx>= a b) 1 0)
    (if (fx= a b) 1 0)
    (my-max a b)
    (my-min a b)
    (my-abs a)
    (my-abs b)))

(def test-fill-copy (lens base acc)
  (if (null lens)
    (reverse acc)
    (let* ((n (car lens))
           (uv (u8-vec-make n (+ 65 (mod n 23))))
           (sub1 (substring base 0 n))
           (sub2 (substring base 1 (+ 1 n)))
           (bc (bytes-concat (list sub1 sub2)))
           (c0 (if (> n 0) (u8-vec-ref uv 0) -1))
           (cl (if (> n 0) (u8-vec-ref uv (- n 1)) -1))
           (s0 (if (> n 0) (char-code-at bc 0) -1))
           (sl (if (> n 0) (char-code-at bc (- (* 2 n) 1)) -1)))
      (test-fill-copy (cdr lens) base
        (cons (list n (u8-vec-len uv) (u8-vec-sum uv) c0 cl (string-length bc) s0 sl) acc)))))

(def test-clz ()
  (let* ((f1 (f64 "123.456"))
         (f2 (f64 "5e-324"))
         (f3 (f64 "1.7976931348623157e308"))
         (f4 (f64 1))
         (f5 (f64 1152921504606846976))
         (f6 (f64 1180591620717411303424))
         (f7 (f64 -1180591620717411303424))
         (b1 1267650600228229401496703205376)
         (b2 1234567890123456789012345)
         (fv (f32-vec-from-list (list 0 1 -7 1152921504606846975 1180591620717411303424))))
    (list (f64->str f1) (f64->str f2) (f64->str f3) (f64->str f4)
          (f64->str f5) (f64->str f6) (f64->str f7)
          (/ b1 b2) (mod b1 b2)
          (f64->str (f32-vec-ref fv 0))
          (f64->str (f32-vec-ref fv 1))
          (f64->str (f32-vec-ref fv 2))
          (f64->str (f32-vec-ref fv 3))
          (f64->str (f32-vec-ref fv 4)))))

(def main ()
  (let* ((nan (f64/ (f64 0) (f64 0)))
         (pinf (f64 "1e400"))
         (ninf (f64 "-1e400"))
         (f0 (f64 0))
         (fn0 (f64 -0.0))
         (f1 (f64 1.5))
         (f2 (f64 -2.5))
         (fcmp (list (fcmp-if nan nan) (fcmp-if nan f1) (fcmp-if f1 nan)
                     (fcmp-if f0 fn0) (fcmp-if f2 f1) (fcmp-if f1 f2)
                     (fcmp-if pinf f1) (fcmp-if ninf pinf)))
         (icmp (list (fx-selects 0 0) (fx-selects -1 1) (fx-selects 42 -99)
                     (fx-selects -1152921504606846975 1152921504606846975)
                     (fx-selects 1152921504606846975 -1152921504606846975)
                     (my-max -1152921504606846976 1152921504606846975)
                     (my-min -1152921504606846976 1152921504606846975)))
         (s10 "0123456789")
         (s30 (cat s10 s10 s10))
         (base (cat s30 s30 s30 s30))
         (fc (test-fill-copy (list 0 1 7 8 9 15 16 17 100) base nil)))
    (list fcmp icmp fc (test-clz))))

(print (main))
EOF
diff_file_dual "r3_cmp_sel_mem_clz" "$W/r3_cmp_sel_mem_clz.aln"
[ -s "$W/r3_cmp_sel_mem_clz.elf.out" ] || { echo "FAIL: r3_cmp_sel_mem_clz empty output"; exit 1; }
PASS_CNT=$((PASS_CNT + 1))

# Raw struct fields participate in ordinary vector operations on every backend.
cat > "$W/raw_struct_vector.aln" << 'EOF'
(struct pt (x i64) (y i64))
(struct fpt (x f64) (y f64))
(def probe (p q)
  (list (length p) (length q) (vec-len p) (vec-len q)
        (vec-ref p 1) (vec-ref p -1) (at p -1)
        (f64= (vec-ref q 1) (f64 "1.5")) (f64= (vec-ref q -1) (f64 "2.5"))))
(print (probe (make-pt 1152921504606846976 23) (make-fpt (f64 "1.5") (f64 "2.5"))))
EOF
diff_file_dual "raw_struct_vector" "$W/raw_struct_vector.aln"
[ "$(cat "$W/raw_struct_vector.elf.out")" = "(3 3 3 3 1152921504606846976 23 23 t t)" ] || {
  echo "FAIL: raw struct vector operations returned $(cat "$W/raw_struct_vector.elf.out")"
  exit 1
}
cat > "$W/raw_struct_core.aln" << 'EOF'
(struct pt (x i64) (y i64))
(def probe (p) (list (length p) (len p) (vec-len p) (at p -1) (vec-ref p -1)))
(print (probe (make-pt 1 2)))
EOF
"$ALIEN" --compiler "$COMP" --backend air-m4a --file "$W/raw_struct_core.aln" --out-elf "$W/raw_struct_core.x64" >/dev/null
[ "$("$W/raw_struct_core.x64")" = "(3 3 3 2 2)" ] || {
  echo "FAIL: raw struct vector operations in the core AIR runtime"
  exit 1
}

# 11g. Lean 4 --verify soundness: unmodeled (int (f32-vec-ref ...)) must NOT verify as nil
PATH="$HOME/.local/bin:$HOME/.local/lean4/bin:$HOME/.elan/bin:$PATH"
LEAN_TOOL="${ALIEN_LEAN:-build/alien-lean}"
if command -v lean >/dev/null 2>&1 && [ -x "$LEAN_TOOL" ]; then
  cat > "$W/r3_lean_bad.aln" << 'EOF'
(verify-theorem bad () (int (f32-vec-ref (f32-vec-make 1 3) 0)) nil)
EOF
  lb_cli_rc=0
  "$ALIEN" --compiler "$COMP" --verify --file "$W/r3_lean_bad.aln" >"$W/lb_cli.out" 2>"$W/lb_cli.err" || lb_cli_rc=$?
  if [ "$lb_cli_rc" = 0 ] || [ "$lb_cli_rc" = 139 ] || [ "$lb_cli_rc" = 134 ]; then
    echo "FAIL: alien --verify passed or crashed on r3_lean_bad (rc=$lb_cli_rc)"
    exit 1
  fi
  "$LEAN_TOOL" --file "$W/r3_lean_bad.aln" --out "$W/r3_lean_bad.lean" >/dev/null
  lb_rc=0
  lean "$W/r3_lean_bad.lean" >"$W/lb_lean.out" 2>"$W/lb_lean.err" || lb_rc=$?
  if [ "$lb_rc" = 0 ]; then
    echo "FAIL: lean accepted unsound verify-theorem bad!"
    exit 1
  fi

  cat > "$W/r3_lean_ok.aln" << 'EOF'
(verify-theorem ok () (+ 1 2) 3)
EOF
  "$ALIEN" --compiler "$COMP" --lean-bin "$LEAN_TOOL" --verify --json --file "$W/r3_lean_ok.aln" >"$W/lo_cli.out" 2>"$W/lo_cli.err" || {
    echo "FAIL: alien --verify rejected valid standalone theorem: $(cat -- "$W/lo_cli.out" "$W/lo_cli.err")"
    exit 1
  }
  grep -F '"theorems":1,' "$W/lo_cli.out" >/dev/null || {
    echo "FAIL: alien --verify omitted the standalone theorem"
    exit 1
  }
  "$LEAN_TOOL" --file "$W/r3_lean_ok.aln" --out "$W/r3_lean_ok.lean" >/dev/null
  lean "$W/r3_lean_ok.lean" >"$W/lo_lean.out" 2>"$W/lo_lean.err" || {
    echo "FAIL: lean rejected valid verify-theorem ok: $(cat -- "$W/lo_lean.out" "$W/lo_lean.err")"
    exit 1
  }

  # R3 re-audit: (at nil 0) and (numberp (at (map 'k 42) 'k)) Lean soundness
  cat > "$W/r3_law_bad_at_nil.aln" << 'EOF'
(law bad-at-nil () (if (at nil 0) 1 2) 1)
EOF
  lban_cli_rc=0
  "$ALIEN" --compiler "$COMP" --verify --file "$W/r3_law_bad_at_nil.aln" >"$W/lban_cli.out" 2>"$W/lban_cli.err" || lban_cli_rc=$?
  if [ "$lban_cli_rc" = 0 ] || [ "$lban_cli_rc" = 139 ] || [ "$lban_cli_rc" = 134 ]; then
    echo "FAIL: alien --verify passed or crashed on bad-at-nil (rc=$lban_cli_rc)"
    exit 1
  fi
  "$LEAN_TOOL" --file "$W/r3_law_bad_at_nil.aln" --out "$W/r3_law_bad_at_nil.lean" >/dev/null
  lban_rc=0
  lean "$W/r3_law_bad_at_nil.lean" >"$W/lban_lean.out" 2>"$W/lban_lean.err" || lban_rc=$?
  if [ "$lban_rc" = 0 ]; then
    echo "FAIL: lean accepted unsound bad-at-nil!"
    exit 1
  fi

  cat > "$W/r3_law_ok_at_nil.aln" << 'EOF'
(law ok-at-nil () (if (at nil 0) 1 2) 2)
EOF
  "$LEAN_TOOL" --file "$W/r3_law_ok_at_nil.aln" --out "$W/r3_law_ok_at_nil.lean" >/dev/null
  lean "$W/r3_law_ok_at_nil.lean" >"$W/loan_lean.out" 2>"$W/loan_lean.err" || {
    echo "FAIL: lean rejected valid ok-at-nil: $(cat -- "$W/loan_lean.out" "$W/loan_lean.err")"
    exit 1
  }

  cat > "$W/r3_bad_num_at_map.aln" << 'EOF'
(verify-theorem bad-num-at-map () (numberp (at (map 'k 42) 'k)) nil)
EOF
  bnm_cli_rc=0
  "$ALIEN" --compiler "$COMP" --verify --file "$W/r3_bad_num_at_map.aln" >"$W/bnm_cli.out" 2>"$W/bnm_cli.err" || bnm_cli_rc=$?
  if [ "$bnm_cli_rc" = 0 ] || [ "$bnm_cli_rc" = 139 ] || [ "$bnm_cli_rc" = 134 ]; then
    echo "FAIL: alien --verify passed or crashed on bad-num-at-map (rc=$bnm_cli_rc)"
    exit 1
  fi
  "$LEAN_TOOL" --file "$W/r3_bad_num_at_map.aln" --out "$W/r3_bad_num_at_map.lean" >/dev/null
  bnm_rc=0
  lean "$W/r3_bad_num_at_map.lean" >"$W/bnm_lean.out" 2>"$W/bnm_lean.err" || bnm_rc=$?
  if [ "$bnm_rc" = 0 ]; then
    echo "FAIL: lean accepted unsound bad-num-at-map!"
    exit 1
  fi

  cat > "$W/r3_bad_at_map_keys.aln" << 'EOF'
(verify-theorem bad-at-map-keys () (at (map 'a 1 'b 2) 'a) (at (map 'a 1 'b 2) 'b))
EOF
  bam_cli_rc=0
  "$ALIEN" --compiler "$COMP" --lean-bin "$LEAN_TOOL" --verify --file "$W/r3_bad_at_map_keys.aln" >"$W/bam_cli.out" 2>"$W/bam_cli.err" || bam_cli_rc=$?
  if [ "$bam_cli_rc" != 1 ] || ! grep -F 'unsolved goals' "$W/bam_cli.out" "$W/bam_cli.err" >/dev/null; then
    echo "FAIL: alien --verify should reject distinct map lookups at the Lean kernel stage: $(cat -- "$W/bam_cli.out" "$W/bam_cli.err")"
    exit 1
  fi

  cat > "$W/r3_lean_malformed.aln" << 'EOF'
(verify-theorem malformed () (+ 1 2) 3 extra)
EOF
  lm_cli_rc=0
  "$ALIEN" --compiler "$COMP" --lean-bin "$LEAN_TOOL" --verify --file "$W/r3_lean_malformed.aln" >"$W/lm_cli.out" 2>"$W/lm_cli.err" || lm_cli_rc=$?
  if [ "$lm_cli_rc" != 1 ] || ! grep -F 'Malformed verify-theorem' "$W/lm_cli.out" "$W/lm_cli.err" >/dev/null; then
    echo "FAIL: alien --verify should report the malformed theorem at extraction: $(cat -- "$W/lm_cli.out" "$W/lm_cli.err")"
    exit 1
  fi

  cat > "$W/r3_lean_impure.aln" << 'EOF'
(verify-theorem ok () (+ 1 2) 3)
(print 99)
EOF
  li_cli_rc=0
  "$ALIEN" --compiler "$COMP" --lean-bin "$LEAN_TOOL" --verify --file "$W/r3_lean_impure.aln" >"$W/li_cli.out" 2>"$W/li_cli.err" || li_cli_rc=$?
  if [ "$li_cli_rc" != 1 ] || ! grep -F 'print requires capability io' "$W/li_cli.out" "$W/li_cli.err" >/dev/null; then
    echo "FAIL: alien --verify should reject executable I/O at pure compilation: $(cat -- "$W/li_cli.out" "$W/li_cli.err")"
    exit 1
  fi
  PASS_CNT=$((PASS_CNT + 1))
else
  echo "[SKIP] R3 Lean soundness check: lean or $LEAN_TOOL not found"
fi

# 11h. --backend air binary --call main --format-program matches --backend elf (no Type error)
cat > "$W/r3_fmt_prog.aln" << 'EOF'
(def main () '((def foo (x) (+ x 1)) (print (foo 2))))
EOF
"$ALIEN" --compiler "$COMP" --backend elf --file "$W/r3_fmt_prog.aln" --out-elf "$W/r3_fp.elf" >/dev/null
"$ALIEN" --compiler "$COMP" --backend air --file "$W/r3_fmt_prog.aln" --out-elf "$W/r3_fp.air" >/dev/null
"$W/r3_fp.elf" --call main --format-program >"$W/r3_fp.elf.out" 2>"$W/r3_fp.elf.err"
fp_air_rc=0
"$W/r3_fp.air" --call main --format-program >"$W/r3_fp.air.out" 2>"$W/r3_fp.air.err" || fp_air_rc=$?
if [ "$fp_air_rc" != 0 ] || ! cmp -s "$W/r3_fp.elf.out" "$W/r3_fp.air.out"; then
  echo "FAIL: --backend air --call main --format-program mismatch (rc=$fp_air_rc)"
  echo "  elf: $(cat -- "$W/r3_fp.elf.out")"
  echo "  air: $(cat -- "$W/r3_fp.air.out") | err: $(cat -- "$W/r3_fp.air.err")"
  exit 1
fi
PASS_CNT=$((PASS_CNT + 1))

# 11i. pmap failing element in xa-try with outer/subsequent futures (default + GC64K on x64 & aarch64)
cat > "$W/r3_pmap_try_fut.aln" << 'EOF'
(def main () (!actors !try)
  (let* ((f-outer (future (+ 100 23)))
         (r1 (xa-try (lambda ()
                       (pmap (lambda (x) (if (= x 1) (error "boom") x))
                             (list 1 2 3 4 5 6 7 8)))))
         (r2 (force (future (+ 20 22))))
         (r3 (force f-outer)))
    (list (vec-ref r1 0) (stringp (vec-ref r1 1)) r2 r3)))
(print (main))
EOF
"$ALIEN" --compiler "$COMP" --backend air-m4b --file "$W/r3_pmap_try_fut.aln" --out-elf "$W/r3_ptf.x64" >/dev/null
"$ALIEN" --compiler "$COMP" --target aarch64-linux --file "$W/r3_pmap_try_fut.aln" --out-elf "$W/r3_ptf.a64" >/dev/null
for args in "" "--gc-size 65536"; do
  ptf_x64=$("$W/r3_ptf.x64" $args)
  if [ "$ptf_x64" != "(err t 42 123)" ]; then
    echo "FAIL: r3_pmap_try_fut x64 ($args) got: $ptf_x64"
    exit 1
  fi
  if [ -n "$QEMU" ]; then
    ptf_a64=$("$QEMU" "$W/r3_ptf.a64" $args)
    if [ "$ptf_a64" != "(err t 42 123)" ]; then
      echo "FAIL: r3_pmap_try_fut a64 ($args) got: $ptf_a64"
      exit 1
    fi
  fi
done
PASS_CNT=$((PASS_CNT + 1))

# 11j. R4: with-arena MV & 'dyn + stale-marker leak across elf (-O1/-O2), air, air-m4b (default+GC64K), aarch64 (default+GC64K)
cat > "$W/r4_arena_mv.aln" << 'EOF'
(def churn (n acc)
  (if (<= n 0) 0 (churn (- n 1) (cons n acc))))

(def mv-pair ()
  (values 1 (cons 10 20)))

(def mv-big ()
  (values (u8-vec-make 16384 7) 1))

(def stale-loop (n)
  (if (<= n 0) 0
    (progn (with-arena (progn (mv-big) 0))
           (stale-loop (- n 1)))))

(def main ()
  (let* ((r1 (mv-let (s k) (with-arena (let ((s (cat "a" "b"))) (values s 1)))
               (churn 2000 0)
               (list s k (len s))))
         (r2 (mv-let (a b) (with-arena (mv-pair))
               (churn 2000 0)
               (list a (car b) (cdr b))))
         (r3 (stale-loop 5000)))
    (list r1 r2 r3)))

(print (main))
EOF
r4_amv_exp='(("ab" 1 2) (1 10 20) 0)'
"$ALIEN" --compiler "$COMP" --backend elf -O1 --file "$W/r4_arena_mv.aln" --out-elf "$W/r4_amv.elf_o1" >/dev/null
"$ALIEN" --compiler "$COMP" --backend elf -O2 --file "$W/r4_arena_mv.aln" --out-elf "$W/r4_amv.elf_o2" >/dev/null
"$ALIEN" --compiler "$COMP" --backend air --file "$W/r4_arena_mv.aln" --out-elf "$W/r4_amv.air" >/dev/null
"$ALIEN" --compiler "$COMP" --backend air-m4b --file "$W/r4_arena_mv.aln" --out-elf "$W/r4_amv.m4b" >/dev/null
"$ALIEN" --compiler "$COMP" --target aarch64-linux --file "$W/r4_arena_mv.aln" --out-elf "$W/r4_amv.a64" >/dev/null
for bin in "$W/r4_amv.elf_o1" "$W/r4_amv.elf_o2" "$W/r4_amv.air" "$W/r4_amv.m4b"; do
  got=$("$bin")
  if [ "$got" != "$r4_amv_exp" ]; then
    echo "FAIL: r4_arena_mv ($bin) got: $got"
    exit 1
  fi
done
got_64k=$("$W/r4_amv.m4b" --gc-size 65536)
if [ "$got_64k" != "$r4_amv_exp" ]; then
  echo "FAIL: r4_arena_mv air-m4b GC64K got: $got_64k"
  exit 1
fi
if [ -n "$QEMU" ]; then
  for g in "" "--gc-size 65536"; do
    got_a64=$("$QEMU" "$W/r4_amv.a64" $g)
    if [ "$got_a64" != "$r4_amv_exp" ]; then
      echo "FAIL: r4_arena_mv a64 ($g) got: $got_a64"
      exit 1
    fi
  done
fi
PASS_CNT=$((PASS_CNT + 1))

# 11k. R4: Macro & runtime map-keys determinism across 4x compiles on elf & air-m4b + aarch64 parity
cat > "$W/r4_mapkeys_det.aln" << 'EOF'
(defmacro mac-u8-keys ()
  (let* ((k1 (u8-vec-make 1 1))
         (k2 (u8-vec-make 1 2))
         (m1 (map-put (map-put (make-map) k2 'two) k1 'one))
         (m2 (map-put (map-put (make-map) k1 'one) k2 'two))
         (ks1 (map-keys m1))
         (ks2 (map-keys m2)))
    (list 'quote
          (list (list (u8-vec-ref (car ks1) 0) (u8-vec-ref (car (cdr ks1)) 0))
                (list (u8-vec-ref (car ks2) 0) (u8-vec-ref (car (cdr ks2)) 0))))))

(def rt-u8-keys ()
  (let* ((a (u8-vec-make 1 1))
         (b (u8-vec-make 1 2))
         (c (u8-vec-from-list '(1 2)))
         (m (map-put (map-put (map-put (make-map) c 3) b 2) a 1))
         (ks (map-keys m)))
    (list (len ks)
          (u8-vec-len (nth 0 ks)) (u8-vec-ref (nth 0 ks) 0)
          (u8-vec-len (nth 1 ks)) (u8-vec-ref (nth 1 ks) 0)
          (u8-vec-len (nth 2 ks)) (u8-vec-ref (nth 2 ks) 0) (u8-vec-ref (nth 2 ks) 1))))

(def rt-i32-keys ()
  (let* ((a (i32-vec-set (i32-vec-make 1 0) 0 -5))
         (b (i32-vec-set (i32-vec-make 1 0) 0 5))
         (m (map-put (map-put (make-map) b 'pos) a 'neg))
         (ks (map-keys m)))
    (list (i32-vec-ref (nth 0 ks) 0) (i32-vec-ref (nth 1 ks) 0))))

(def rt-f32-keys ()
  (let* ((a (f32-vec-set (f32-vec-make 1 0.0) 0 -1.5))
         (b (f32-vec-set (f32-vec-make 1 0.0) 0 1.5))
         (m (map-put (map-put (make-map) b 'pos) a 'neg))
         (ks (map-keys m)))
    (list (f64->str (f32-vec-ref (nth 0 ks) 0))
          (f64->str (f32-vec-ref (nth 1 ks) 0)))))

(def rt-f64-keys ()
  (let* ((a (f64-vec-from-list (list -2.5)))
         (b (f64-vec-from-list (list 2.5)))
         (m (map-put (map-put (make-map) b 'pos) a 'neg))
         (ks (map-keys m)))
    (list (f64->str (f64-vec-ref (nth 0 ks) 0))
          (f64->str (f64-vec-ref (nth 1 ks) 0)))))

(def rt-f64-zeros ()
  (let* ((k1 (cons (f64 0.0) 1))
         (k2 (cons (f64 -0.0) 2))
         (m1 (map-put (map-put (make-map) k1 'pos) k2 'neg))
         (m2 (map-put (map-put (make-map) k2 'neg) k1 'pos))
         (ks1 (map-keys m1))
         (ks2 (map-keys m2)))
    (list (map-len m1) (map-len m2)
          (list (f64->str (car (nth 0 ks1))) (cdr (nth 0 ks1))
                (f64->str (car (nth 1 ks1))) (cdr (nth 1 ks1)))
          (list (f64->str (car (nth 0 ks2))) (cdr (nth 0 ks2))
                (f64->str (car (nth 1 ks2))) (cdr (nth 1 ks2))))))

(def main ()
  (list (mac-u8-keys) (rt-u8-keys) (rt-i32-keys) (rt-f32-keys) (rt-f64-keys) (rt-f64-zeros)))

(print (main))
EOF
diff_file_dual "r4_mapkeys_det" "$W/r4_mapkeys_det.aln"
mk_base=$(cat -- "$W/r4_mapkeys_det.elf.out")
for run_i in 1 2 3 4; do
  "$ALIEN" --compiler "$COMP" --backend elf --file "$W/r4_mapkeys_det.aln" --out-elf "$W/r4_mk_elf_$run_i" >/dev/null
  "$ALIEN" --compiler "$COMP" --backend air-m4b --file "$W/r4_mapkeys_det.aln" --out-elf "$W/r4_mk_m4b_$run_i" >/dev/null
  o_elf=$("$W/r4_mk_elf_$run_i")
  o_m4b=$("$W/r4_mk_m4b_$run_i")
  if [ "$o_elf" != "$mk_base" ] || [ "$o_m4b" != "$mk_base" ]; then
    echo "FAIL: r4_mapkeys_det determinism run=$run_i mismatch: base='$mk_base' elf='$o_elf' m4b='$o_m4b'"
    exit 1
  fi
done
PASS_CNT=$((PASS_CNT + 1))

# 11l. R4: Packed chunk (vec pvec rvec) validation + dirty upper-bit masking
cat > "$W/r4_packed_chunk.aln" << EOF
(def read-bytes-list (s i n acc)
  (if (>= i n) (reverse acc)
    (read-bytes-list s (+ i 1) n (cons (char-code-at s i) acc))))

(def main () (!fs-rw !fs-ro !try)
  (let* ((outp "$W/r4_raw_chunk.bin")
         (pvec (i64-vec-from-list (list (+ (fxshl 1 56) 12345678) -4 (+ (fxshl 2 56) 16961) -9)))
         (rvec (i64-vec-from-list (list 2 (+ (fxshl 2 56) 22616))))
         (_w (xa-write-elf-raw outp (cons 16 (list (vec pvec rvec)))))
         (raw (read-file outp))
         (bytes (read-bytes-list raw 0 (len raw) nil))
         (badp "$W/r4_raw_bad.bin")
         (e-odd (xa-try (lambda () (xa-write-elf-raw badp (cons 8 (list (vec (i64-vec-make 1 0) (i64-vec-make 1 0))))))))
         (e-unsort (xa-try (lambda () (xa-write-elf-raw badp (cons 8 (list (vec (i64-vec-make 3 0) (i64-vec-from-list (list 2 0 1 0)))))))))
         (e-oob (xa-try (lambda () (xa-write-elf-raw badp (cons 8 (list (vec (i64-vec-make 2 0) (i64-vec-from-list (list 5 0)))))))))
         (e-sub (xa-try (lambda () (xa-write-elf-raw badp (cons 8 (list (vec (u8-vec-make 1 0) (i64-vec-make 0 0))))))))
         (e-cnt (xa-try (lambda () (xa-write-elf-raw badp (cons 16 (list (vec (i64-vec-from-list (list (fxshl 8 56))) (i64-vec-make 0 0)))))))))
    (list (len raw) bytes
          (vec-ref e-odd 0) (vec-ref e-unsort 0) (vec-ref e-oob 0)
          (vec-ref e-sub 0) (vec-ref e-cnt 0))))

(print (main))
EOF
diff_file_dual "r4_packed_chunk" "$W/r4_packed_chunk.aln"
pc_exp='(16 (78 0 0 0 0 88 88 0 0 0 0 0 0 0 0 0) err err err err err)'
pc_got=$(cat -- "$W/r4_packed_chunk.elf.out")
if [ "$pc_got" != "$pc_exp" ]; then
  echo "FAIL: r4_packed_chunk expected '$pc_exp', got '$pc_got'"
  exit 1
fi
PASS_CNT=$((PASS_CNT + 1))

# 11m. R4: f64 single-buffer printing edges + unboxed f64 / inline len / leaf inliner / call.clo / l.memcpy sizes
cat > "$W/r4_perf_reg.aln" << 'EOF'
(def leaf-i ((x i64)) -> i64
  (+ (* x 3) 7))

(def leaf-f ((x f64) (y f64)) -> f64
  (f64+ (f64* x y) (f64/ x (f64 2))))

(def leaf-loop (i n acc-i acc-f)
  (if (>= i n)
    (list acc-i (f64->str acc-f))
    (leaf-loop (+ i 1) n
               (+ acc-i (leaf-i i))
               (f64+ acc-f (leaf-f (f64 (+ i 1)) (f64 1.25))))))

(def fmt-f64-edges (xs acc)
  (if (null xs)
    (reverse acc)
    (let ((v (car xs)))
      (fmt-f64-edges (cdr xs)
        (cons (list (f64->str v) (str v) (format-sexp v)) acc)))))

(def test-nan-cmp ()
  (let ((nan (f64/ (f64 0) (f64 0)))
        (one (f64 1.5)))
    (list (f64< nan one) (f64> nan one) (f64= nan one)
          (f64= nan nan) (not (f64< nan one)) (not (f64= nan nan)))))

(def test-lens ()
  (list (len "hello") (len "")
        (len (vec 1 2 3))
        (len (i64-vec-make 4 0))
        (len (f64-vec-from-list (list 1.0 2.0 3.0 4.0 5.0)))
        (len (f32-vec-make 6 0.0))
        (len (i32-vec-make 7 0))
        (len (u8-vec-make 8 0))
        (len (list 1 2 3 4 5))
        (len nil)
        (len (map 'a 1 'b 2))
        (len (slice "abcdef" 1 4))))

(def test-closures () !try
  (let* ((k 100)
         (f0 (lambda () k))
         (f1 (lambda (a) (+ k a)))
         (f2 (lambda (a b) (+ k a b)))
         (f3 (lambda (a b c) (+ k a b c)))
         (f4 (lambda (a b c d) (+ k a b c d)))
         (f5 (lambda (a b c d e) (+ k a b c d e)))
         (f6 (lambda (a b c d e f) (+ k a b c d e f)))
         (f7 (lambda (a b c d e f g) (+ k a b c d e f g)))
         (vf list)
         (mv-clo (lambda (x) (values (+ x k) (* x k))))
         (bad-arity (xa-try (lambda () (funcall f2 1)))))
    (list
      (+ 1 (funcall f0))
      (+ 1 (funcall f1 1))
      (+ 1 (funcall f2 1 2))
      (+ 1 (funcall f3 1 2 3))
      (+ 1 (funcall f4 1 2 3 4))
      (+ 1 (funcall f5 1 2 3 4 5))
      (+ 1 (funcall f6 1 2 3 4 5 6))
      (+ 1 (funcall f7 1 2 3 4 5 6 7))
      (funcall vf)
      (funcall vf 1)
      (funcall vf 1 2 3)
      (funcall vf 1 2 3 4 5 6 7)
      (funcall vf 1 2 3 4 5 6 7 8)
      (+ 1 (funcall mv-clo 5))
      (list (vec-ref bad-arity 0) (stringp (vec-ref bad-arity 1))))))

(def make-1k (s k)
  (if (<= k 0) s (make-1k (cat s s) (- k 1))))

(def test-mem-lens (lens base acc)
  (if (null lens)
    (reverse acc)
    (let* ((n (car lens))
           (s1 (substring base 0 n))
           (s2 (substring base 1 (+ 1 n)))
           (c (cat s1 s2))
           (b (bytes-concat (list s1 s2)))
           (ok (and (equal c b) (= (len c) (* 2 n))))
           (c0 (if (> n 0) (char-code-at c 0) -1))
           (cl (if (> n 0) (char-code-at c (- (* 2 n) 1)) -1)))
      (test-mem-lens (cdr lens) base (cons (list n ok c0 cl) acc)))))

(def test-byte-find ()
  (let ((bytes (cat "xabcd" (bytes-byte 255) (bytes-byte 254) (bytes-byte 255) "efghijklmnopqrstu")))
    (list (bytes-find-byte bytes 1 -1)
          (bytes-find-byte bytes 6 511)
          (bytes-find-byte "abcdefghijklmnopqr" 0 0)
          (bytes-find-byte "xabcdefghijklmnopqr" 1 114)
          (bytes-find-byte "xabcdefghijklmnopqrz" 1 122))))

(def main () !try
  (let* ((fvals (list (f64 "1e-7") (f64 "1.5e-300") (f64 "-1.7976931348623157e308")
                      (f64 "4.9e-324") (f64 "0.30000000000000004") (f64 "100.0")
                      (f64 "1e21") (f64 "1e22") (f64 -0.0)
                      (f64 0) (f64 -1) (f64 9007199254740992) (f64 9007199254740993)))
         (base (make-1k "0123456789abcdef" 7))
         (mlens (list 0 1 7 8 9 15 16 17 31 32 33 63 64 65 100 1000)))
    (list (fmt-f64-edges fvals nil)
          (leaf-loop 0 200 0 (f64 0))
          (test-nan-cmp)
          (test-lens)
          (test-closures)
          (test-byte-find)
          (test-mem-lens mlens base nil))))

(print (main))
EOF
diff_file_dual "r4_perf_reg" "$W/r4_perf_reg.aln"
[ -s "$W/r4_perf_reg.elf.out" ] || { echo "FAIL: r4_perf_reg empty output"; exit 1; }
"$W/r4_perf_reg.x64" --gc-size 65536 >"$W/r4_perf_x64_64k.out" 2>"$W/r4_perf_x64_64k.err"
cmp -s "$W/r4_perf_reg.elf.out" "$W/r4_perf_x64_64k.out" || {
  echo "FAIL: r4_perf_reg x64 air-m4b GC64K mismatch"
  exit 1
}
if [ -n "$QEMU" ]; then
  "$QEMU" "$W/r4_perf_reg.a64" --gc-size 65536 >"$W/r4_perf_a64_64k.out" 2>"$W/r4_perf_a64_64k.err"
  cmp -s "$W/r4_perf_reg.elf.out" "$W/r4_perf_a64_64k.out" || {
    echo "FAIL: r4_perf_reg a64 GC64K mismatch"
    exit 1
  }
fi
PASS_CNT=$((PASS_CNT + 1))

# 11n. R4: --profile on < 160 forms with leaf helper (leaf inliner must NOT erase leaf)
cat > "$W/r4_prof_leaf.aln" << 'EOF'
(def leaf (x) (+ x 1))
(def main () (+ (leaf 10) (leaf 20)))
EOF
"$ALIEN" --compiler "$COMP" --backend elf --profile --file "$W/r4_prof_leaf.aln" --out-elf "$W/r4_prof_leaf.elf" >/dev/null
"$ALIEN" --compiler "$COMP" --backend air --profile --file "$W/r4_prof_leaf.aln" --out-elf "$W/r4_prof_leaf.air" >/dev/null
"$W/r4_prof_leaf.elf" --call main --profile >"$W/r4_pl_elf.out" 2>"$W/r4_pl_elf.err"
"$W/r4_prof_leaf.air" --call main --profile >"$W/r4_pl_air.out" 2>"$W/r4_pl_air.err"
if [ "$(cat -- "$W/r4_pl_elf.out")" != "32" ] || [ "$(cat -- "$W/r4_pl_air.out")" != "32" ]; then
  echo "FAIL: r4_prof_leaf stdout mismatch (elf='$(cat -- "$W/r4_pl_elf.out")' air='$(cat -- "$W/r4_pl_air.out")')"
  exit 1
fi
elf_leaf_c=$(grep 'leaf calls=' "$W/r4_pl_elf.err" | sed 's/.*calls=\([0-9]*\).*/\1/' | head -n 1)
air_leaf_c=$(grep 'leaf calls=' "$W/r4_pl_air.err" | sed 's/.*calls=\([0-9]*\).*/\1/' | head -n 1)
if [ "$elf_leaf_c" != "2" ] || [ "$air_leaf_c" != "2" ]; then
  echo "FAIL: r4_prof_leaf call count expected 2 (elf='$elf_leaf_c' air='$air_leaf_c')"
  echo "  air err: $(cat -- "$W/r4_pl_air.err")"
  exit 1
fi
PASS_CNT=$((PASS_CNT + 1))

# 11o. R5: arena unwind MV (rt_unwind_return preserving rcx/r8) + non-symbol-head with-arena ('dyn)
cat > "$W/r5_arena_mv.aln" << 'EOF'
(def get-mv-fn ()
  (lambda () (values (cons 1 2) (cons 3 4))))

(def test-unwind-mv ()
  (catch-return
    (with-arena
      (return-val (values 10 20 30 40)))))

(def test-unwind-nested ()
  (catch-return
    (with-arena
      (with-arena
        (return-val (values (cons 9 10) 11 12 13))))))

(def test-nonsym-head ()
  (mv-let (a b) (with-arena ((get-mv-fn)))
    (mv-let (c d) (with-arena ((lambda () (values (cons 5 6) (cons 7 8)))))
      (list (car a) (cdr a) (car b) (cdr b) (car c) (cdr c) (car d) (cdr d)))))

(def main ()
  (mv-let (u1 u2 u3 u4) (test-unwind-mv)
    (mv-let (n1 n2 n3 n4) (test-unwind-nested)
      (list u1 u2 u3 u4 (car n1) (cdr n1) n2 n3 n4 (test-nonsym-head)))))

(print (main))
EOF
diff_file_dual "r5_arena_mv" "$W/r5_arena_mv.aln"
r5_amv_exp='(10 20 30 40 9 10 11 12 13 (1 2 3 4 5 6 7 8))'
if [ "$(cat -- "$W/r5_arena_mv.elf.out")" != "$r5_amv_exp" ]; then
  echo "FAIL: r5_arena_mv expected '$r5_amv_exp', got '$(cat -- "$W/r5_arena_mv.elf.out")'"
  exit 1
fi
"$ALIEN" --compiler "$COMP" --backend elf -O2 --file "$W/r5_arena_mv.aln" --out-elf "$W/r5_arena_mv.o2" >/dev/null
"$ALIEN" --compiler "$COMP" --backend air --file "$W/r5_arena_mv.aln" --out-elf "$W/r5_arena_mv.air" >/dev/null
for bin in "$W/r5_arena_mv.o2" "$W/r5_arena_mv.air" "$W/r5_arena_mv.x64"; do
  out=$("$bin" --gc-size 65536)
  if [ "$out" != "$r5_amv_exp" ]; then
    echo "FAIL: r5_arena_mv GC64K ($bin) got '$out'"
    exit 1
  fi
done
if [ -n "$QEMU" ]; then
  a64_out=$("$QEMU" "$W/r5_arena_mv.a64" --gc-size 65536)
  if [ "$a64_out" != "$r5_amv_exp" ]; then
    echo "FAIL: r5_arena_mv a64 GC64K got '$a64_out'"
    exit 1
  fi
fi
PASS_CNT=$((PASS_CNT + 1))

# 11p. R5: xa-write-elf-raw improper list & 0-byte chunk + NaN map-keys antisymmetry + 0.0/-0.0 FBIP map-put parity
cat > "$W/r5_data_edges.aln" << EOF
(def read-bytes-list (s i n acc)
  (if (>= i n) (reverse acc)
    (read-bytes-list s (+ i 1) n (cons (char-code-at s i) acc))))

(def test-neg0-fbip ()
  (let* ((m1 (map-put (map) (f64 0.0) 1))
         (m2 (map-put m1 (f64 -0.0) 2)))
    (list (map-get m2 (f64 0.0)) (map-get m2 (f64 -0.0)) (f64->str (car (map-keys m2))))))

(def test-nan-keys ()
  (let* ((nan1 (f64/ (f64 0) (f64 0)))
         (nan1b (f64/ (f64 0) (f64 0)))
         (nan2 (f64- (f64 0) nan1))
         (m (map-put (map-put (map-put (map-put (map-put (map) nan1 1) 10 2) nan1b 5) nan2 3) -5 4))
         (ks (map-keys m)))
    (list (len ks) (map-get m 10) (map-get m -5))))

(def main () (!fs-rw !fs-ro !try)
  (let* ((outp "$W/r5_raw_zero.bin")
         (badp "$W/r5_raw_bad.bin")
         (_w (xa-write-elf-raw outp (cons 8 (list 0 (+ (fxshl 1 56) 12345678) 0 (+ (fxshl 1 56) 65) 0 "CD" -4))))
         (raw (read-file outp))
         (bytes (read-bytes-list raw 0 (len raw) nil))
         (e-imp (xa-try (lambda () (xa-write-elf-raw badp (cons 16 (cons 0 42)))))))
    (list (len raw) bytes (vec-ref e-imp 0) (test-neg0-fbip) (test-nan-keys))))

(print (main))
EOF
diff_file_dual "r5_data_edges" "$W/r5_data_edges.aln"
"$ALIEN" --compiler "$COMP" --backend elf -O2 --file "$W/r5_data_edges.aln" --out-elf "$W/r5_data_edges.o2" >/dev/null
"$W/r5_data_edges.o2" >"$W/r5_data_edges.o2.out"
cmp -s "$W/r5_data_edges.elf.out" "$W/r5_data_edges.o2.out" || {
  echo "FAIL: r5_data_edges -O1 vs -O2 mismatch:"
  echo "  O1: $(cat -- "$W/r5_data_edges.elf.out")"
  echo "  O2: $(cat -- "$W/r5_data_edges.o2.out")"
  exit 1
}
r5_de_exp='(8 (78 65 67 68 0 0 0 0) err (2 2 "-0.0") (5 2 4))'
r5_de_got=$(cat -- "$W/r5_data_edges.elf.out")
if [ "$r5_de_got" != "$r5_de_exp" ]; then
  echo "FAIL: r5_data_edges expected '$r5_de_exp', got '$r5_de_got'"
  exit 1
fi
PASS_CNT=$((PASS_CNT + 1))

# 11q. R5: H2L region-safe "type" trap blocks (--backend air --caps io forces AIR verifier) + compound-quote eq identity
cat > "$W/r5_region_quote.aln" << 'EOF'
(def qlist () '(1 2 (3 4)))
(def qvec () #(10 20 30))

(def region-trap-fn (x y)
  (let* ((a (with-arena (car x)))
         (b (catch-return (if (eq y 0) (return-val (+ (car x) 100)) (vec-ref y 0)))))
    (+ a b)))

(def main () (!io !try)
  (let* ((ok1 (region-trap-fn (cons 7 8) (vec 30 40)))
         (ok2 (region-trap-fn (cons 7 8) 0))
         (e1 (xa-try (lambda () (region-trap-fn 99 (vec 1)))))
         (e2 (xa-try (lambda () (region-trap-fn (cons 1 2) 99))))
         (post (with-arena (cons 5 6)))
         (qi (list (eq (qlist) (qlist))
                   (eq (qlist) (funcall qlist))
                   (eq (qvec) (qvec))
                   (eq (qvec) (funcall qvec)))))
    (list ok1 ok2 (vec-ref e1 0) (vec-ref e2 0) (car post) (cdr post) qi)))

(print (main))
EOF
diff_file_dual "r5_region_quote" "$W/r5_region_quote.aln"
r5_rq_exp='(37 114 err err 5 6 (t t t t))'
if [ "$(cat -- "$W/r5_region_quote.elf.out")" != "$r5_rq_exp" ]; then
  echo "FAIL: r5_region_quote expected '$r5_rq_exp', got '$(cat -- "$W/r5_region_quote.elf.out")'"
  exit 1
fi
"$ALIEN" --compiler "$COMP" --backend elf -O2 --file "$W/r5_region_quote.aln" --out-elf "$W/r5_region_quote.o2" >/dev/null
"$ALIEN" --compiler "$COMP" --backend air --caps io,try --file "$W/r5_region_quote.aln" --out-elf "$W/r5_region_quote.air" >/dev/null
for bin in "$W/r5_region_quote.o2" "$W/r5_region_quote.air"; do
  out=$("$bin")
  if [ "$out" != "$r5_rq_exp" ]; then
    echo "FAIL: r5_region_quote ($bin) got '$out'"
    exit 1
  fi
done
PASS_CNT=$((PASS_CNT + 1))

# 11r. R5: unforced/arena-forced futures weak sweep + spawn cap-err cleanup + apply MV tailcall + sdiv/srem const SR
cat > "$W/r5_rt_sdiv.aln" << 'EOF'
(def mv3 (a b c) (values (+ a b) (* b c) (- c a)))

(def spawn-unforced (i n) !actors
  (if (>= i n)
    n
    (progn
      (future (+ i 1))
      (spawn-unforced (+ i 1) n))))

(def force-in-arena (i n acc) !actors
  (if (>= i n)
    acc
    (let ((v (with-arena (force (future (cons i (+ i 1)))))))
      (force-in-arena (+ i 1) n (+ acc (car v))))))

(def spawn-fut-cap () !actors
  (let* ((me (self))
         (f (future (+ 100 23)))
         (_ (spawn (lambda () (send me (force f))) nil)))
    (recv)))

(def gc-churn (i n acc)
  (if (>= i n)
    (len acc)
    (gc-churn (+ i 1) n (cons (list i (+ i 1)) acc))))

(def sdiv-row ((x i64))
  (list (/ x 2) (mod x 2)
        (/ x -2) (mod x -2)
        (/ x 3) (mod x 3)
        (/ x -3) (mod x -3)
        (/ x 7) (mod x 7)
        (/ x -7) (mod x -7)
        (/ x 10) (mod x 10)
        (/ x -10) (mod x -10)
        (/ x 16) (mod x 16)
        (/ x -16) (mod x -16)
        (/ x 100) (mod x 100)
        (/ x -100) (mod x -100)))

(def sdiv-all (xs acc)
  (if (null xs)
    (reverse acc)
    (sdiv-all (cdr xs) (cons (sdiv-row (car xs)) acc))))

(def main () (!actors !try)
  (let* ((u (spawn-unforced 0 80))
         (fa (force-in-arena 0 25 0))
         (fc (spawn-fut-cap))
         (ch (gc-churn 0 400 nil))
         (fok (force (future (+ u fa fc))))
         (amv1 (mv-let (x y z) (apply mv3 10 (list 3 17)) (list x y z)))
         (amv2 (mv-let (x y z) (apply mv3 (list 10 3 17)) (list x y z)))
         (sd (sdiv-all (list 0 1 -1 2 -2 7 -7 15 -15 1000000007 -1000000007
                             -123456789012345 1152921504606846975 -1152921504606846976) nil)))
    (list u fa fc ch fok amv1 amv2 sd)))

(print (main))
EOF
diff_file_dual "r5_rt_sdiv" "$W/r5_rt_sdiv.aln"
"$W/r5_rt_sdiv.x64" --gc-size 65536 >"$W/r5_rt_sdiv.x64_64k.out"
cmp -s "$W/r5_rt_sdiv.elf.out" "$W/r5_rt_sdiv.x64_64k.out" || {
  echo "FAIL: r5_rt_sdiv x64 air-m4b GC64K mismatch"
  exit 1
}
if [ -n "$QEMU" ]; then
  "$QEMU" "$W/r5_rt_sdiv.a64" --gc-size 65536 >"$W/r5_rt_sdiv.a64_64k.out"
  cmp -s "$W/r5_rt_sdiv.elf.out" "$W/r5_rt_sdiv.a64_64k.out" || {
    echo "FAIL: r5_rt_sdiv a64 GC64K mismatch"
    exit 1
  }
fi
cat > "$W/r5_spawn_cap_err.aln" << 'EOF'
(def nest-vec (n v)
  (if (<= n 0) v (nest-vec (- n 1) (vec v))))

(def mk-dag (n node)
  (if (<= n 0) node (mk-dag (- n 1) (cons node node))))

(def spawn-arg-errs (i n acc) (!actors !try)
  (if (>= i n)
    acc
    (let* ((deep (nest-vec 260 i))
           (f (future (+ i 10)))
           (r (xa-try (lambda () (spawn (lambda (x) (list x f)) (list deep))))))
      (spawn-arg-errs (+ i 1) n (+ acc (if (eq (vec-ref r 0) 'err) 1 0))))))

(def main () (!actors !try)
  (let* ((ce (spawn-arg-errs 0 25 0))
         (me (self))
         (deep (nest-vec 300 42))
         (dag (mk-dag 32 1))
         (_p1 (spawn (lambda () (send me (vecp deep))) nil))
         (r1 (recv))
         (_p2 (spawn (lambda () (send me (pairp dag))) nil))
         (r2 (recv))
         (ok (force (future (+ ce 100)))))
    (list ce ok r1 r2)))

(print (main))
EOF
"$ALIEN" --compiler "$COMP" --backend air-m4b --file "$W/r5_spawn_cap_err.aln" --out-elf "$W/r5_spawn_cap_err.x64" >/dev/null
"$ALIEN" --compiler "$COMP" --target aarch64-linux --file "$W/r5_spawn_cap_err.aln" --out-elf "$W/r5_spawn_cap_err.a64" >/dev/null
for g in "" "--gc-size 65536"; do
  ce_x64=$("$W/r5_spawn_cap_err.x64" $g)
  if [ "$ce_x64" != "(25 125 t t)" ]; then
    echo "FAIL: r5_spawn_cap_err x64 ($g) got '$ce_x64'"
    exit 1
  fi
  if [ -n "$QEMU" ]; then
    ce_a64=$("$QEMU" "$W/r5_spawn_cap_err.a64" $g)
    if [ "$ce_a64" != "(25 125 t t)" ]; then
      echo "FAIL: r5_spawn_cap_err a64 ($g) got '$ce_a64'"
      exit 1
    fi
  fi
done
PASS_CNT=$((PASS_CNT + 1))


# R5: a receiver can release dead nested future results while it stays alive.
if [ -r /proc/self/statm ] && command -v timeout >/dev/null 2>&1; then
  cat > "$W/r5_future_receiver.aln" << 'EOF'
(def double-n (n s)
  (if (<= n 0) s (double-n (- n 1) (cat s s))))
(def produce-futures (i n receiver) !actors
  (if (>= i n) i
    (let* ((inner (future (double-n 19 (cat "x" (str i)))))
           (f (future inner)))
      (send receiver f)
      (force f)
      (force inner)
      (produce-futures (+ i 1) n receiver))))
(def producer (n receiver) !actors
  (recv)
  (produce-futures 0 n receiver))
(def collect-futures (n keep) !actors
  (if (<= n 0)
    (let ((done (recv)))
      (if (eq done 'drop) (len keep) 0))
    (collect-futures (- n 1) (cons (recv) keep))))
(def churn (n x)
  (if (<= n 0) (len x)
    (churn (- n 1) (cons n x))))
(def pages () !fs-ro
  (car (parse-lisp (read-file "/proc/self/statm"))))
(def receiver (n owner) (!actors !fs-ro)
  (let* ((num (collect-futures n nil))
         (g (churn 20000 nil))
         (before (pages)))
    (send owner 'ready)
    (recv)
    (send owner (list num g (> (- before (pages)) 4096)))))
(def main () (!actors !fs-ro)
  (let* ((n 48)
         (me (self))
         (r (spawn receiver (list n me)))
         (p (spawn producer (list n r))))
    (monitor p)
    (send p 'go)
    ;; fail fast (instead of hanging) if the producer or receiver dies: every wait is bounded (recv-timeout gives nil or (ok . msg))
    (let ((m1 (recv-timeout 20000)))
      (if (not (and (pairp m1) (eq (nth 1 m1) 'down) (eq (nth 3 m1) 'normal)))
        (list 'fail-producer-did-not-exit-normally m1)
        (progn
          (send r 'drop)
          (let ((m2 (recv-timeout 20000)))
            (if (not (and (pairp m2) (eq (cdr m2) 'ready)))
              (list 'fail-no-ready m2)
              (progn
                (send r 'measure)
                (let ((m3 (recv-timeout 20000)))
                  (if (null m3) (list 'fail-no-measure) (cdr m3)))))))))))
EOF
  "$ALIEN" --compiler "$COMP" --backend air-m4b --file "$W/r5_future_receiver.aln" --out-elf "$W/r5_future_receiver.x64" >/dev/null
  x64_reclaimed=$(ulimit -v 3145728; timeout 60 "$W/r5_future_receiver.x64" --gc-size 65536 --call main)
  if [ "$x64_reclaimed" != "(48 20000 t)" ]; then
    echo "FAIL: r5_future_receiver x64 expected reclaimed results, got '$x64_reclaimed'"
    exit 1
  fi
  PASS_CNT=$((PASS_CNT + 1))
  if [ -n "$QEMU" ]; then
    "$ALIEN" --compiler "$COMP" --target aarch64-linux --file "$W/r5_future_receiver.aln" --out-elf "$W/r5_future_receiver.a64" >/dev/null
    a64_reclaimed=$(ulimit -v 3145728; timeout 60 "$QEMU" "$W/r5_future_receiver.a64" --gc-size 65536 --call main)
    if [ "$a64_reclaimed" != "(48 20000 t)" ]; then
      echo "FAIL: r5_future_receiver a64 expected reclaimed results, got '$a64_reclaimed'"
      exit 1
    fi
    PASS_CNT=$((PASS_CNT + 1))
  else
    echo "[SKIP] r5_future_receiver aarch64 run: qemu-aarch64 not found"
  fi
else
  echo "[SKIP] r5_future_receiver: /proc/self/statm or timeout unavailable"
fi

# 12. Typed Alien-S rt_w1d_cmp_bytes live parity (strings, slices, 0/high bytes, empty, prefix, equal/first/last diffs)
cat > "$W/typed_s_cmp_bytes.aln" << 'EOF'
(def bytes-from-codes-rev (cs acc)
  (if (null cs)
    (bytes-concat (reverse acc))
    (bytes-from-codes-rev (cdr cs) (cons (bytes-byte (car cs)) acc))))

(def mk-bytes (cs)
  (bytes-from-codes-rev cs nil))

(def str->codes-loop (s i n acc)
  (if (>= i n)
    (reverse acc)
    (str->codes-loop s (+ i 1) n (cons (char-code-at s i) acc))))

(def str->codes (s)
  (str->codes-loop s 0 (string-length s) nil))

(def slice->codes-loop (sl i n acc)
  (if (>= i n)
    (reverse acc)
    (slice->codes-loop sl (+ i 1) n (cons (slice-ref sl i) acc))))

(def slice->codes (sl)
  (slice->codes-loop sl 0 (slice-len sl) nil))

(def map-put-all (ks idx m)
  (if (null ks)
    m
    (map-put-all (cdr ks) (+ idx 1) (map-put m (car ks) idx))))

(def map-str-codes (ks acc)
  (if (null ks)
    (reverse acc)
    (map-str-codes (cdr ks) (cons (str->codes (car ks)) acc))))

(def map-slice-codes (ks acc)
  (if (null ks)
    (reverse acc)
    (map-slice-codes (cdr ks) (cons (slice->codes (car ks)) acc))))

(def map-pair-codes (ks is-slice acc)
  (if (null ks)
    (reverse acc)
    (let* ((p (car ks))
           (c (if is-slice (slice->codes (car p)) (str->codes (car p)))))
      (map-pair-codes (cdr ks) is-slice (cons (list c (cdr p)) acc)))))

(def mk-guarded-slice (pre codes post)
  (let* ((n (len codes))
         (p (len pre))
         (buf (bytes-concat (list (mk-bytes pre) (mk-bytes codes) (mk-bytes post)))))
    (slice buf p (+ p n))))

(def test-str-order ()
  (let* ((p19 '(65 66 67 68 69 70 71 72 73 74 75 76 77 78 79 80 81 82 83))
         (expected
           (list
             nil
             '(0)
             '(0 0)
             '(0 1)
             '(0 127)
             '(0 128)
             '(0 255)
             '(0 255 255)
             '(1 0 0)
             p19
             (append p19 '(0))
             (append p19 '(127))
             (append p19 '(128))
             (append p19 '(255))
             '(97)
             '(97 0)
             '(97 0 97)
             '(97 0 98)
             '(97 97)
             '(97 98)
             '(97 98 48 122)
             '(97 98 49 97)
             '(97 98 99)
             '(97 98 100)
             '(98)
             '(98 98 99)
             '(127)
             '(127 255)
             '(128)
             '(128 0)
             '(128 255)
             '(254)
             '(255)
             '(255 0)
             '(255 254)
             '(255 255)))
         (s-fwd (list
                  (mk-bytes nil) (mk-bytes '(0)) (mk-bytes '(0 0)) (mk-bytes '(0 1))
                  (mk-bytes '(0 127)) (mk-bytes '(0 128)) (mk-bytes '(0 255))
                  (mk-bytes '(0 255 255)) (mk-bytes '(1 0 0))
                  (mk-bytes p19) (mk-bytes (append p19 '(0))) (mk-bytes (append p19 '(127)))
                  (mk-bytes (append p19 '(128))) (mk-bytes (append p19 '(255)))
                  (mk-bytes '(97)) (mk-bytes '(97 0)) (mk-bytes '(97 0 97)) (mk-bytes '(97 0 98))
                  (mk-bytes '(97 97)) (mk-bytes '(97 98)) (mk-bytes '(97 98 48 122))
                  (mk-bytes '(97 98 49 97)) (mk-bytes '(97 98 99)) (mk-bytes '(97 98 100))
                  (mk-bytes '(98)) (mk-bytes '(98 98 99))
                  (mk-bytes '(127)) (mk-bytes '(127 255))
                  (mk-bytes '(128)) (mk-bytes '(128 0)) (mk-bytes '(128 255))
                  (mk-bytes '(254)) (mk-bytes '(255)) (mk-bytes '(255 0))
                  (mk-bytes '(255 254)) (mk-bytes '(255 255))))
         (m-fwd (map-put-all s-fwd 0 (make-map)))
         (m-rev (map-put-all (reverse s-fwd) 0 (make-map)))
         (k-fwd (map-str-codes (map-keys m-fwd) nil))
         (k-rev (map-str-codes (map-keys m-rev) nil)))
    (list (equal k-fwd expected) (equal k-rev expected) (len k-fwd))))

(def test-slice-order ()
  (let* ((p19 '(65 66 67 68 69 70 71 72 73 74 75 76 77 78 79 80 81 82 83))
         (expected
           (list
             nil
             '(0)
             '(0 0)
             '(0 127)
             '(0 128)
             '(0 255)
             '(0 255 255)
             '(1 0 0)
             p19
             (append p19 '(0))
             (append p19 '(127))
             (append p19 '(128))
             (append p19 '(255))
             '(97 98)
             '(97 98 0)
             '(97 98 99)
             '(97 98 255)
             '(127)
             '(127 255 255)
             '(128)
             '(128 0 0)
             '(255)
             '(255 0 0)
             '(255 255)))
         ;; Alternate opposite guard bytes around every slice so any base/len over-read mis-orders.
         (sl-fwd (list
                   (mk-guarded-slice '(255 254) nil '(255 253))
                   (mk-guarded-slice '(255) '(0) '(255))
                   (mk-guarded-slice '(0 0) '(0 0) '(0 0))
                   (mk-guarded-slice '(255) '(0 127) '(255))
                   (mk-guarded-slice '(0) '(0 128) '(0))
                   (mk-guarded-slice '(255 1 2) '(0 255) '(0))
                   (mk-guarded-slice '(255) '(0 255 255) '(0))
                   (mk-guarded-slice '(0) '(1 0 0) '(255))
                   (mk-guarded-slice '(255 255 255) p19 '(255 255))
                   (mk-guarded-slice '(0 1) (append p19 '(0)) '(255))
                   (mk-guarded-slice '(255 0) (append p19 '(127)) '(0))
                   (mk-guarded-slice '(0 255) (append p19 '(128)) '(255))
                   (mk-guarded-slice '(254 253 252) (append p19 '(255)) '(0 1))
                   (mk-guarded-slice '(255) '(97 98) '(255))
                   (mk-guarded-slice '(0) '(97 98 0) '(0))
                   (mk-guarded-slice '(255 255) '(97 98 99) '(0))
                   (mk-guarded-slice '(0 0) '(97 98 255) '(255))
                   (mk-guarded-slice '(255) '(127) '(255))
                   (mk-guarded-slice '(0) '(127 255 255) '(0))
                   (mk-guarded-slice '(255) '(128) '(0))
                   (mk-guarded-slice '(0) '(128 0 0) '(255))
                   (mk-guarded-slice '(0) '(255) '(255))
                   (mk-guarded-slice '(255) '(255 0 0) '(0))
                   (mk-guarded-slice '(0 1 2 3 4) '(255 255) '(0))))
         (m-fwd (map-put-all sl-fwd 0 (make-map)))
         (m-rev (map-put-all (reverse sl-fwd) 0 (make-map)))
         (k-fwd (map-slice-codes (map-keys m-fwd) nil))
         (k-rev (map-slice-codes (map-keys m-rev) nil)))
    (list (equal k-fwd expected) (equal k-rev expected) (len k-fwd))))

(def test-equal-tiebreakers ()
  ;; Distinct-address equal strings & slices inside (cons payload tag) bypass
  ;; rt_w1d_key_cmp pointer-equality shortcut and require rt_w1d_cmp_bytes == 0.
  (let* ((p20 '(65 66 67 68 69 70 71 72 73 74 75 76 77 78 79 80 81 82 83 255))
         (es1 (substring "abc" 1 1))
         (es2 (substring "xyz" 2 2))
         (as1 (cat "ab" "cd"))
         (as2 (cat "a" "bcd"))
         (hb1 (mk-bytes '(0 127 128 255)))
         (hb2 (mk-bytes '(0 127 128 255)))
         (hb3 (mk-bytes '(0 127 128 255)))
         (m-str (map-put-all
                  (list (cons hb3 3) (cons as2 2) (cons es2 2)
                        (cons hb1 1) (cons es1 1) (cons as1 1) (cons hb2 2))
                  0 (make-map)))
         (got-str (map-pair-codes (map-keys m-str) nil nil))
         (exp-str (list (list nil 1) (list nil 2)
                        (list '(0 127 128 255) 1) (list '(0 127 128 255) 2) (list '(0 127 128 255) 3)
                        (list '(97 98 99 100) 1) (list '(97 98 99 100) 2)))
         (esl1 (mk-guarded-slice '(255 255) nil '(255)))
         (esl2 (mk-guarded-slice '(0) nil '(0 0)))
         (hsl1 (mk-guarded-slice '(255) '(0 127 128 255) '(255)))
         (hsl2 (mk-guarded-slice '(0 0) '(0 127 128 255) '(0)))
         (lsl1 (mk-guarded-slice '(255 254) p20 '(255)))
         (lsl2 (mk-guarded-slice '(0 1 2) p20 '(0)))
         (m-sl (map-put-all
                 (list (cons lsl2 2) (cons hsl2 2) (cons esl2 2)
                       (cons esl1 1) (cons lsl1 1) (cons hsl1 1))
                 0 (make-map)))
         (got-sl (map-pair-codes (map-keys m-sl) t nil))
         (exp-sl (list (list nil 1) (list nil 2)
                       (list '(0 127 128 255) 1) (list '(0 127 128 255) 2)
                       (list p20 1) (list p20 2))))
    (list (equal got-str exp-str) (equal got-sl exp-sl))))

(def test-sym-order ()
  (let* ((syms (list (sym "ba") (sym "az") (sym "ab") (sym "aa") (sym "a") (sym "")))
         (m (map-put-all syms 0 (make-map)))
         (ks (map-keys m)))
    (list (equal (str (nth 0 ks)) "")
          (equal (str (nth 1 ks)) "a")
          (equal (str (nth 2 ks)) "aa")
          (equal (str (nth 3 ks)) "ab")
          (equal (str (nth 4 ks)) "az")
          (equal (str (nth 5 ks)) "ba"))))

(print (list (test-str-order) (test-slice-order) (test-equal-tiebreakers) (test-sym-order)))
EOF
diff_file_dual "typed_s_cmp_bytes" "$W/typed_s_cmp_bytes.aln"
ts_cmp_exp='((t t 36) (t t 24) (t t) (t t t t t t))'
ts_cmp_got=$(cat -- "$W/typed_s_cmp_bytes.elf.out")
if [ "$ts_cmp_got" != "$ts_cmp_exp" ]; then
  echo "FAIL: typed_s_cmp_bytes expected '$ts_cmp_exp', got '$ts_cmp_got'"
  exit 1
fi
"$W/typed_s_cmp_bytes.x64" --gc-size 65536 >"$W/typed_s_cmp_bytes.x64_64k.out"
cmp -s "$W/typed_s_cmp_bytes.elf.out" "$W/typed_s_cmp_bytes.x64_64k.out" || {
  echo "FAIL: typed_s_cmp_bytes x64 air-m4b GC64K mismatch"
  exit 1
}
PASS_CNT=$((PASS_CNT + 1))
if [ -n "$QEMU" ]; then
  "$QEMU" "$W/typed_s_cmp_bytes.a64" --gc-size 65536 >"$W/typed_s_cmp_bytes.a64_64k.out"
  cmp -s "$W/typed_s_cmp_bytes.elf.out" "$W/typed_s_cmp_bytes.a64_64k.out" || {
    echo "FAIL: typed_s_cmp_bytes a64 GC64K mismatch"
    exit 1
  }
  PASS_CNT=$((PASS_CNT + 1))
else
  echo "[SKIP] typed_s_cmp_bytes a64 GC64K: qemu-aarch64 not found"
fi

# 13. Typed Alien-S rt_w1d_eq_bytes_raw & rt_w1d_find_byte_raw live parity (-O1 and -O2 + sandbox fuel)
diff_file_dual "typed_s_data_diff" "tests/alien_s_data_diff.aln"
if [ "$elf_rc" != 0 ]; then
  echo "FAIL: typed_s_data_diff (-O1) exited $elf_rc (expected 0)"
  exit 1
fi
grep -Fq '((1 127 128 254) (1 127 128 255) (1 128 0 0))' "$W/typed_s_data_diff.elf.out" || {
  echo "FAIL: typed_s_data_diff missing expected sorted high-byte order: $(cat -- "$W/typed_s_data_diff.elf.out")"
  exit 1
}
"$W/typed_s_data_diff.x64" --gc-size 65536 >"$W/typed_s_data_diff.x64_64k.out"
cmp -s "$W/typed_s_data_diff.elf.out" "$W/typed_s_data_diff.x64_64k.out" || {
  echo "FAIL: typed_s_data_diff x64 air-m4b GC64K mismatch"
  exit 1
}
PASS_CNT=$((PASS_CNT + 1))
if [ -n "$QEMU" ]; then
  "$QEMU" "$W/typed_s_data_diff.a64" --gc-size 65536 >"$W/typed_s_data_diff.a64_64k.out"
  cmp -s "$W/typed_s_data_diff.elf.out" "$W/typed_s_data_diff.a64_64k.out" || {
    echo "FAIL: typed_s_data_diff a64 GC64K mismatch"
    exit 1
  }
  PASS_CNT=$((PASS_CNT + 1))
else
  echo "[SKIP] typed_s_data_diff a64 GC64K: qemu-aarch64 not found"
fi
# Also compile & run at -O2 so fused rt_str_range_eq and rt_map_get_str_range -> rt_w1d_slice_eq_range execute
"$ALIEN" --compiler "$COMP" --lib-dir lib --backend elf -O2 --file tests/alien_s_data_diff.aln --out-elf "$W/typed_s_data_diff_o2.elf" >/dev/null
"$ALIEN" --compiler "$COMP" --lib-dir lib --backend air-m4b -O2 --file tests/alien_s_data_diff.aln --out-elf "$W/typed_s_data_diff_o2.x64" >/dev/null
"$ALIEN" --compiler "$COMP" --lib-dir lib --target aarch64-linux -O2 --file tests/alien_s_data_diff.aln --out-elf "$W/typed_s_data_diff_o2.a64" >/dev/null
"$W/typed_s_data_diff_o2.elf" >"$W/typed_s_data_diff_o2.elf.out"
cmp -s "$W/typed_s_data_diff.elf.out" "$W/typed_s_data_diff_o2.elf.out" || {
  echo "FAIL: typed_s_data_diff -O1 vs -O2 elf mismatch"
  exit 1
}
for gcf in "" "--gc-size 65536"; do
  # shellcheck disable=SC2086
  "$W/typed_s_data_diff_o2.x64" $gcf >"$W/typed_s_data_diff_o2.x64.out"
  cmp -s "$W/typed_s_data_diff.elf.out" "$W/typed_s_data_diff_o2.x64.out" || {
    echo "FAIL: typed_s_data_diff -O2 x64 mismatch ($gcf)"
    exit 1
  }
  PASS_CNT=$((PASS_CNT + 1))
  if [ -n "$QEMU" ]; then
    # shellcheck disable=SC2086
    "$QEMU" "$W/typed_s_data_diff_o2.a64" $gcf >"$W/typed_s_data_diff_o2.a64.out"
    cmp -s "$W/typed_s_data_diff.elf.out" "$W/typed_s_data_diff_o2.a64.out" || {
      echo "FAIL: typed_s_data_diff -O2 a64 mismatch ($gcf)"
      exit 1
    }
    PASS_CNT=$((PASS_CNT + 1))
  else
    echo "[SKIP] typed_s_data_diff -O2 a64 ($gcf): qemu-aarch64 not found"
  fi
done
# Verify rt_b_u8_vec_find sandbox fuel accounting LIVE on elf, air-m4b (x86-64), and aarch64-linux (qemu)
# by invoking rt_b_u8_vec_find directly from each binary's own rt_jit_symtab inside xa-jit-sandbox.
cat > "$W/typed_s_u8find_fuel.aln" << 'EOF'
(def- mk-x64-u8find-pkg (find-addr jitvbase)
  (let* ((tbytes (bytes-concat
                   (list
                     ;; offset 0: xa_init_program = ret + 15 nops
                     (bytes-byte 195)
                     (bytes-byte 144) (bytes-byte 144) (bytes-byte 144) (bytes-byte 144) (bytes-byte 144)
                     (bytes-byte 144) (bytes-byte 144) (bytes-byte 144) (bytes-byte 144) (bytes-byte 144)
                     (bytes-byte 144) (bytes-byte 144) (bytes-byte 144) (bytes-byte 144) (bytes-byte 144)
                     ;; offset 16: find_u8(rdi=v, rsi=byte, rdx=start) -> tailcall rt_b_u8_vec_find
                     (bytes-byte 72) (bytes-byte 184) (bytes-u64 find-addr) ;; movabs rax, rt_b_u8_vec_find
                     (bytes-byte 255) (bytes-byte 224))))                   ;; jmp rax
         (dataoff 65536)
         (pad (- 0 (- dataoff (len tbytes))))
         (dva (+ jitvbase dataoff))
         (dbytes (bytes-concat
                   (list
                     "find_u8" (bytes-byte 0)
                     (bytes-u64 10272) (bytes-u64 (+ jitvbase 16)) (bytes-u64 3) (bytes-u64 0) (bytes-u64 7)
                     (bytes-u64 dva) (bytes-u64 (+ dva 8)) (bytes-u64 1)
                     (bytes-u64 0) (bytes-u64 0) (bytes-u64 0)))))
    (list (+ dataoff (len dbytes)) dataoff jitvbase (+ dva 48) (+ dva 96) (+ dva 96) (list tbytes pad dbytes))))

(def- mk-a64-u8find-pkg (find-addr jitvbase)
  (let* ((w0 (fxand find-addr 65535))
         (w1 (fxand (fxshr find-addr 16) 65535))
         (w2 (fxand (fxshr find-addr 32) 65535))
         (w3 (fxand (fxshr find-addr 48) 65535))
         (tbytes (bytes-concat
                   (list
                     ;; offset 0: xa_init_program = ret
                     (bytes-u32 3596551104)
                     ;; offset 4: find_u8(x0=v, x1=byte, x2=start) -> tailcall rt_b_u8_vec_find
                     (bytes-u32 (+ 3531603984 (* w0 32))) ;; movz x16, #w0
                     (bytes-u32 (+ 4070572048 (* w1 32))) ;; movk x16, #w1, lsl #16
                     (bytes-u32 (+ 4072669200 (* w2 32))) ;; movk x16, #w2, lsl #32
                     (bytes-u32 (+ 4074766352 (* w3 32))) ;; movk x16, #w3, lsl #48
                     (bytes-u32 3592356352))))          ;; br x16
         (dataoff 65536)
         (pad (- 0 (- dataoff (len tbytes))))
         (dva (+ jitvbase dataoff))
         (dbytes (bytes-concat
                   (list
                     "find_u8" (bytes-byte 0)
                     (bytes-u64 10272) (bytes-u64 (+ jitvbase 4)) (bytes-u64 3) (bytes-u64 0) (bytes-u64 7)
                     (bytes-u64 dva) (bytes-u64 (+ dva 8)) (bytes-u64 1)
                     (bytes-u64 0) (bytes-u64 0) (bytes-u64 0)))))
    (list (+ dataoff (len dbytes)) dataoff jitvbase (+ dva 48) (+ dva 96) (+ dva 96) (list tbytes pad dbytes))))

(def xa-jit-compile-sandbox (forms symalist jitvbase caps)
  (let ((fh (assoc "rt_b_u8_vec_find" symalist)))
    (if (null fh)
      (error "missing rt_b_u8_vec_find in rt_jit_symtab")
      (if (not (null (assoc "__xa_arch_a64" symalist)))
        (mk-a64-u8find-pkg (cdr fh) jitvbase)
        (mk-x64-u8find-pkg (cdr fh) jitvbase)))))

(def main () !jit
  (let* ((v (u8-vec-make 8000 1))
         (ok-r (xa-jit-sandbox nil "find_u8" (list v 2 0) "none" 1048576 2000))
         (low-r (xa-jit-sandbox nil "find_u8" (list v 2 0) "none" 1048576 50)))
    (list (at ok-r 0) (at ok-r 1) (at low-r 0) (at low-r 1))))

(print (main))
EOF
diff_file_dual "typed_s_u8find_fuel" "$W/typed_s_u8find_fuel.aln"
fuel_got=$(cat -- "$W/typed_s_u8find_fuel.elf.out")
[ "$fuel_got" = '(ok -1 err "Sandbox fuel limit exceeded")' ] || {
  echo "FAIL: typed_s_u8find_fuel expected '(ok -1 err \"Sandbox fuel limit exceeded\")', got: $fuel_got"
  exit 1
}
# 14. R2 runtime/GC regressions under the default heap AND --gc-size 65536 (the regress corpus runs the AIR modes on the
#     default heap only): old-alt must never alias the old-gen mapping (a spawned actor's capture region, the pmap
#     caller-steal scratch heap), else a major GC leaves it naming unmapped memory that the next GC swaps in as the
#     nursery or unmaps twice (R2-1); and literal `t` must stay the frozen symbol a quoted '(t) holds (R2-3).
cat > "$W/r2_gc_alias.aln" << 'EOF'
(def make-junk (n acc) (if (<= n 0) acc (make-junk (- n 1) (cons (vec n (+ n 1) (+ n 2)) acc))))
(def alloc-junk (n acc) (if (<= n 0) acc (alloc-junk (- n 1) (cons n acc))))
(def t-spawn () !actors
  (let* ((big (make-junk 3000 nil))
         (me (self))
         (_p (spawn (lambda ()
                      (let* ((a (make-junk 4000 nil)) (b (make-junk 4000 nil))
                             (c (alloc-junk 8000 nil)) (d (alloc-junk 8000 nil)))
                        (send me (list (length big) (length a) (length b) (length c) (length d)))))
                    nil)))
    (recv)))
(def work1 (x) (let ((a (make-junk 3000 nil))) (+ x (length a))))
(def work2 (x)
  (let* ((a (make-junk 12000 nil)) (b (make-junk 12000 nil)) (c (make-junk 5000 nil)))
    (+ x (length a) (length b) (length c))))
(def t-pmap () !actors (list (pmap work1 '(1 2 3 4 5 6 7 8)) (pmap work2 '(1 2 3 4 5 6 7 8))))
(def probe () (let ((q (car '(t)))) (list (eq q t) (equal q t) (map-get (map-put (map) t 42) q) (equal '(t) (list t)))))
(def t-freeze () (let* ((b (probe)) (_ (alloc-junk 20000 nil)) (a (probe))) (list b a)))
(def main () !actors (list (t-spawn) (t-pmap) (t-freeze)))
EOF
"$ALIEN" --compiler "$COMP" --backend air-m4b --file "$W/r2_gc_alias.aln" --out-elf "$W/r2_gc_alias.x64" >/dev/null
"$ALIEN" --compiler "$COMP" --target aarch64-linux --file "$W/r2_gc_alias.aln" --out-elf "$W/r2_gc_alias.a64" >/dev/null
ga_exp='((3000 4000 4000 8000 8000) ((3001 3002 3003 3004 3005 3006 3007 3008) (29001 29002 29003 29004 29005 29006 29007 29008)) ((t t 42 t) (t t 42 t)))'
for args in "" "--gc-size 65536"; do
  ga_x64=$(timeout 60 "$W/r2_gc_alias.x64" $args --call main 2>&1) || true
  if [ "$ga_x64" != "$ga_exp" ]; then
    echo "FAIL: r2_gc_alias x64 ($args) got: $ga_x64"
    exit 1
  fi
  if [ -n "$QEMU" ]; then
    ga_a64=$(timeout 120 "$QEMU" "$W/r2_gc_alias.a64" $args --call main 2>&1) || true
    if [ "$ga_a64" != "$ga_exp" ]; then
      echo "FAIL: r2_gc_alias a64 ($args) got: $ga_a64"
      exit 1
    fi
  fi
done
PASS_CNT=$((PASS_CNT + 1))
[ -n "$QEMU" ] || echo "[SKIP] r2_gc_alias aarch64 run: qemu-aarch64 not found"

# 15. FBIP map-put through an arena-evacuated handle (R2-10 review): h.arena.exit copies the result map to old-gen while
#     the leaf pairs it shares with the live m0 stay in the nursery, so h.map.put.reuse on it must copy, never overwrite
#     m0's leaf in place. Alien source cannot express this alias (the uniqueness checker rejects it), so the AIR-H module
#     is compiled by the test-only driver tests/air_fbip_arena_drv.aln on the portable (m4b) and legacy (air) runtimes.
cat > "$W/fbip_arena.airh" << 'EOF'
(air-module fbip_arena (attrs target-independent)
  (func main () -> (val)
    (attrs (effects read write alloc move hp trap div) (caps))
    (block entry ()
      (= (k1 val) (h.const (i 1)))
      (= (v1 val) (h.const (i 111)))
      (= (k2 val) (h.const (i 2)))
      (= (v2 val) (h.const (i 222)))
      (= (k3 val) (h.const (i 3)))
      (= (v3 val) (h.const (i 333)))
      (= (vbad val) (h.const (i 999999)))
      (= (me val) (call.rt "rt_b_make_map"))
      (= (m0a val) (h.map.put me k1 v1))
      (= (m0 val) (h.map.put m0a k2 v2))
      (h.arena.enter)
      (= (m1_in val) (h.map.put m0 k3 v3))
      (= (m1 val) (h.arena.exit m1_in))
      (= (m2 val) (h.map.put.reuse m1 k1 vbad))
      (= (g0 val) (h.map.get m0 k1))
      (= (g2 val) (h.map.get m2 k1))
      (= (res val) (h.cons g0 g2))
      (ret res))))
EOF
cat src/xa_compiler_all.aln tests/air_fbip_arena_drv.aln > "$W/fbip_arena_drv_all.aln"
"$COMP" --call xa-compile-to-elf-packed --aln-file-arg "$W/fbip_arena_drv_all.aln" --out-elf "$W/fbip_arena_drv" >/dev/null
"$W/fbip_arena_drv" --call xa-tfa-m4b-elf --file-arg "$W/fbip_arena.airh" --out-elf "$W/fbip_arena.m4b" >/dev/null
"$W/fbip_arena_drv" --call xa-tfa-legacy-elf --file-arg "$W/fbip_arena.airh" --out-elf "$W/fbip_arena.leg" >/dev/null
chmod +x "$W/fbip_arena.m4b" "$W/fbip_arena.leg"
for fa_rt in m4b leg; do
  for args in "" "--gc-size 65536"; do
    fa_got=$(timeout 60 "$W/fbip_arena.$fa_rt" $args --call main 2>&1) || true
    if [ "$fa_got" != "(111 . 999999)" ]; then
      echo "FAIL: fbip_arena $fa_rt ($args) expected '(111 . 999999)' (m0 intact), got: $fa_got"
      exit 1
    fi
  done
done
PASS_CNT=$((PASS_CNT + 1))

echo "AIR-M4B SELFTEST: $PASS_CNT checks passed (x86-64 air-m4b + AArch64 qemu parity)"
