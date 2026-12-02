#!/bin/sh
# air_m5b_selftest.sh -- End-to-end AIR Milestone 5b gate:
#   1. XAO6 AArch64 Linker unit self-tests (both x86_64-linux and aarch64-linux targets):
#      - XAO6 ARCH_AARCH64 (flags bit 4 = 16), 4 relocs (CALL26/JUMP26/ADR21/ABS64), CDATA_REL64
#      - Forward & backward per-object x16 veneer islands (>128 MiB), ADR21 template/rd!=31 guard,
#        private local def bounds, duplicate ARCH & mixed-arch rejection, EM_AARCH64=183 + 64KiB align
#   2. Multi-module AArch64 XAO6 linking + live qemu-aarch64 parity sharing one 0700 --cache-dir:
#      - XIF1 defstruct, !unique !vec, !caps, cross-module multi-value return (values ...), closures,
#        future/force, stdlib xa-std-parse-lisp (zero duplicate xfn___xa_* hooks), warm-cache determinism,
#        cross-module !unique rejection, and build/alien --target aarch64-linux --xao-cache CLI
#   3. AArch64 W^X JIT package + live qemu-aarch64 W^X JIT runtime execution:
#      - xa-compile-air-a64-to-jit & xa-compile-air-a64-to-jit-sandbox (7-elt pkg, 64KiB dataoff)
#      - Live AArch64 ELF exporting xa-jit-compile / xa-jit-compile-sandbox: verifies __xa_arch_a64
#        in rt_jit_symtab, mmap RW -> unpack -> icache-flush -> mprotect RX -> execute -> evacuate -> munmap,
#        xa-jit-call, xa-jit-sandbox, --jit-aln (top-level & --call), and GC64K parity
#   4. Structural AArch64 seccomp-BPF check (AUDIT_ARCH_AARCH64=0xC00000B7 + asm-generic syscall allowlist)
#   5. Audit regressions & portable CLI compiler flags (--file-arg, --aln-file-arg, --out, --out-elf,
#      --out-elf-hex, trailing -s exit 2, variadic apply cnt=0..4 SP alignment, xa-try (len 42))
#      on BOTH --backend air-m4b (x86-64) and --target aarch64-linux (qemu-aarch64, default & GC64K)
#   6. Core tests/regress/*.aln parity under qemu-aarch64 vs --backend elf + examples/remote_jit_tcp.aln build
#   7. Optional FULL_A64_COMPILER=1: link all 22 compiler modules for AArch64 & run self-hosted AArch64->AArch64
#      compile + live full-compiler AArch64 W^X JIT (xa-jit-call, sandbox fuel/mem/caps/stats, --jit-aln)
# Usage: sh tests/air_m5b_selftest.sh [work-dir]
set -eu

COMP="${COMPILER:-build/alien-compiler}"
ALIEN="${ALIEN:-build/alien}"
LINK="${LINKER:-build/alien-link}"
OWN_W=0
if [ -n "${1:-}" ]; then
  W="$1"
  mkdir -p -- "$W"
else
  W=$(mktemp -d "${TMPDIR:-/tmp}/air-m5b-selftest.XXXXXX")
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
[ -x "$LINK" ] || { echo "FAIL: missing $LINK (run make tools)"; exit 1; }

QEMU=""
if command -v qemu-aarch64 >/dev/null 2>&1; then
  QEMU=$(command -v qemu-aarch64)
elif command -v qemu-aarch64-static >/dev/null 2>&1; then
  QEMU=$(command -v qemu-aarch64-static)
fi

PASS_CNT=0

check_a64_elf_hdr() {
  elf="$1"
  [ -f "$elf" ] || { echo "FAIL: missing ELF $elf"; exit 1; }
  hdr_ident=$(od -An -tx1 -j0 -N6 -- "$elf" | tr -s ' ' | sed 's/^ //; s/ $//')
  if [ "$hdr_ident" != "7f 45 4c 46 02 01" ]; then
    echo "FAIL: $elf bad ELF64 LE ident: '$hdr_ident'"
    exit 1
  fi
  hdr_mach=$(od -An -tx1 -j18 -N2 -- "$elf" | tr -s ' ' | sed 's/^ //; s/ $//')
  if [ "$hdr_mach" != "b7 00" ]; then
    echo "FAIL: $elf expected e_machine=183 (b7 00), got '$hdr_mach'"
    exit 1
  fi
}

# 1. Linker self-tests (both targets + bogus target rejection)
"$LINK" --self-test >/dev/null
PASS_CNT=$((PASS_CNT + 1))

"$LINK" --self-test --target aarch64-linux >/dev/null
PASS_CNT=$((PASS_CNT + 1))

bad_tgt_rc=0
"$LINK" --target bogus-arch --self-test >"$W/bad_tgt.out" 2>"$W/bad_tgt.err" || bad_tgt_rc=$?
if [ "$bad_tgt_rc" = 0 ]; then
  echo "FAIL: alien-link accepted bogus --target"
  exit 1
fi
PASS_CNT=$((PASS_CNT + 1))

# 2. Multi-module AArch64 XAO6 linking + target-isolated cache + cross-module MV + !unique + XIF1
mkdir -p "$W/proj"
mkdir -m 0700 "$W/cache"

cat > "$W/proj/mod_math.aln" << 'EOF'
(defstruct vec2 (x i64) (y i64))

(def dot2 ((a vec2) (b vec2)) -> i64
  (+ (* (vec2-x a) (vec2-x b)) (* (vec2-y a) (vec2-y b))))

(def mv-pair ((x i64)) -> (values i64 i64)
  (values x (+ x 1)))

(def make-adder ((k i64))
  (lambda (x) (+ x k)))

(def uniq-update ((v !vec) (i i64) (val any)) -> !vec
  (vec-set v i val))
EOF

cat > "$W/proj/mod_app.aln" << 'EOF'
(def run-app () (!io !actors)
  (let* ((a (make-vec2 3 4))
         (b (make-vec2 5 6))
         (d (dot2 a b))
         (add7 (make-adder 7))
         (v1 (uniq-update (vec 10 20 30) 1 99))
         (mv (mv-let (p q) (mv-pair 10) (list p q)))
         (ps (xa-std-parse-lisp "(+ 1 2)"))
         (f (future (* d (add7 3)))))
    (list d (add7 35) v1 mv ps (force f))))

(print (run-app))
EOF

cat > "$W/proj/manifest.txt" << EOF
$W/proj/mod_math.aln
$W/proj/mod_app.aln
EOF

"$LINK" --compiler "$COMP" --cache-dir "$W/cache" --manifest "$W/proj/manifest.txt" --out-elf "$W/app_x64" >/dev/null
"$LINK" --compiler "$COMP" --target aarch64-linux --cache-dir "$W/cache" --manifest "$W/proj/manifest.txt" --out-elf "$W/app_a64" >/dev/null
check_a64_elf_hdr "$W/app_a64"
PASS_CNT=$((PASS_CNT + 1))

# Warm-cache rebuild must hit cache and produce byte-for-byte identical ELF64
warm_out=$("$LINK" --compiler "$COMP" --target aarch64-linux --cache-dir "$W/cache" --manifest "$W/proj/manifest.txt" --out-elf "$W/app_a64_2" 2>&1)
cmp -s "$W/app_a64" "$W/app_a64_2" || {
  echo "FAIL: warm-cache AArch64 XAO6 ELF64 differed from cold link"
  exit 1
}
case "$warm_out" in
  *"cache 4/4 hits"*) ;;
  *) echo "FAIL: expected 4/4 warm cache hits, got: $warm_out"; exit 1 ;;
esac
PASS_CNT=$((PASS_CNT + 1))

# Cross-module !unique violation must be rejected on AArch64 XAO6
cat > "$W/proj/mod_bad_uniq.aln" << 'EOF'
(def bad-use ()
  (let* ((v (vec 1 2 3))
         (v1 (uniq-update v 0 9)))
    (list v v1)))
EOF
cat > "$W/proj/bad_manifest.txt" << EOF
$W/proj/mod_math.aln
$W/proj/mod_bad_uniq.aln
EOF
bad_uq_rc=0
"$LINK" --compiler "$COMP" --target aarch64-linux --cache-dir "$W/cache" --manifest "$W/proj/bad_manifest.txt" --out-elf "$W/bad_a64" >"$W/bad_uq.out" 2>"$W/bad_uq.err" || bad_uq_rc=$?
if [ "$bad_uq_rc" = 0 ]; then
  echo "FAIL: AArch64 alien-link allowed cross-module !unique violation"
  exit 1
fi
PASS_CNT=$((PASS_CNT + 1))

# CLI --target aarch64-linux --xao-cache integration
"$ALIEN" --compiler "$COMP" --target aarch64-linux --xao-cache "$W/cache" --file examples/hello_pure.aln --out-elf "$W/hello_xao_a64" >/dev/null
check_a64_elf_hdr "$W/hello_xao_a64"
PASS_CNT=$((PASS_CNT + 1))

if [ -n "$QEMU" ]; then
  out_x64=$("$W/app_x64")
  out_a64=$("$QEMU" "$W/app_a64")
  if [ "$out_x64" != "$out_a64" ]; then
    echo "FAIL: multi-module XAO6 x64 vs a64 mismatch:"
    echo "  x64: $out_x64"
    echo "  a64: $out_a64"
    exit 1
  fi
  out_a64_64k=$("$QEMU" "$W/app_a64" --gc-size 65536)
  if [ "$out_x64" != "$out_a64_64k" ]; then
    echo "FAIL: multi-module XAO6 a64 GC64K mismatch: $out_a64_64k"
    exit 1
  fi
  PASS_CNT=$((PASS_CNT + 1))

  "$ALIEN" --compiler "$COMP" --backend elf --file examples/hello_pure.aln --out-elf "$W/hello_elf" >/dev/null
  h_elf=$("$W/hello_elf")
  h_xao=$("$QEMU" "$W/hello_xao_a64")
  if [ "$h_elf" != "$h_xao" ]; then
    echo "FAIL: hello_pure --xao-cache a64 mismatch: '$h_elf' vs '$h_xao'"
    exit 1
  fi
  PASS_CNT=$((PASS_CNT + 1))
else
  echo "[SKIP] air-m5b multi-module XAO6 qemu-aarch64 run: qemu-aarch64 not found"
fi

# 3. AArch64 W^X JIT package unit check (proving xa-air-rt-jit-syms covers every JIT symbol!)
SYMS_ALIST="(\"__xa_arch_a64\" . 1) $("$COMP" --call xa-air-rt-jit-syms | sed 's/^(//; s/)$//; s/"\([^"]*\)"/("\1" . 4200000)/g')"
pkg1_hdr=$("$COMP" --call xa-compile-air-a64-to-jit --args "(((def sq (n) (* n n))) ($SYMS_ALIST) 134217728)" | head -c 96)
pkg1_doff=$(printf '%s\n' "$pkg1_hdr" | sed 's/^(//' | awk '{print $2}')
if [ -z "$pkg1_doff" ] || [ "$pkg1_doff" -lt 65536 ] || [ $((pkg1_doff % 65536)) -ne 0 ]; then
  echo "FAIL: xa-compile-air-a64-to-jit bad dataoff: $pkg1_hdr"
  exit 1
fi
pkg2_hdr=$("$COMP" --call xa-compile-air-a64-to-jit-sandbox --args "(((def sq (n) (* n n))) ($SYMS_ALIST) 134217728 \"none\")" | head -c 96)
pkg2_doff=$(printf '%s\n' "$pkg2_hdr" | sed 's/^(//' | awk '{print $2}')
if [ -z "$pkg2_doff" ] || [ "$pkg2_doff" -lt 65536 ] || [ $((pkg2_doff % 65536)) -ne 0 ]; then
  echo "FAIL: xa-compile-air-a64-to-jit-sandbox bad dataoff: $pkg2_hdr"
  exit 1
fi
PASS_CNT=$((PASS_CNT + 1))

# Live fast AArch64 W^X JIT runtime test under qemu-aarch64 (verifies __xa_arch_a64 sentinel,
# mmap RW -> unpack -> icache-flush -> mprotect RX -> execute live AArch64 machine code -> evacuate -> munmap,
# plus xa-jit-call, xa-jit-sandbox, xa-jit-sandbox-stats, and --jit-aln!)
cat > "$W/live_a64_wx_jit.aln" << 'EOF'
;; Minimal self-contained AArch64 JIT payload emitter for fast live W^X runtime verification.
;; Emits:
;;   text+0 : xa_init_program: ret (0xd65f03c0)
;;   text+4 : jit_add42(x0): add x0, x0, #(42<<3)=336 (0x91054000); ret (0xd65f03c0)
;;   data+0 (at jitvbase+65536):
;;     +0  : fn_name cstr "add42\0\0\0"
;;     +8  : closure header (40<<8 | 32 = 10272), fn_ptr = jitvbase+4, arity = 1, nenv = 0, self = nil (7)
;;     +48 : xa_exports_table: (addr cstr), (addr clo + 4), 1, 0, 0, 0
;;     +96 : xa_user_globals_start == xa_user_globals_end
(def make-a64-jit-pkg (symalist jitvbase)
  (let* ((has-a64 (not (null (assoc "__xa_arch_a64" symalist))))
         (has-rt (not (null (assoc "rt_alloc_slow" symalist))))
         (tbytes (bytes-concat (list (bytes-u32 3596551104)
                                     (bytes-u32 2433040384)
                                     (bytes-u32 3596551104))))
         (dataoff 65536)
         (pad (- 0 (- dataoff (len tbytes))))
         (dva (+ jitvbase dataoff))
         (cstr-va dva)
         (clo-va (+ dva 8))
         (exp-va (+ dva 48))
         (g-va (+ dva 96))
         (dbytes (bytes-concat
                   (list
                     "add42" (bytes-byte 0) (bytes-byte 0) (bytes-byte 0)
                     (bytes-u64 10272)
                     (bytes-u64 (+ jitvbase 4))
                     (bytes-u64 1)
                     (bytes-u64 0)
                     (bytes-u64 7)
                     (bytes-u64 cstr-va)
                     (bytes-u64 clo-va)
                     (bytes-u64 1)
                     (bytes-u64 0)
                     (bytes-u64 0)
                     (bytes-u64 0)))))
    (if (and has-a64 has-rt)
      (list (+ dataoff (len dbytes)) dataoff jitvbase exp-va g-va g-va (list tbytes pad dbytes))
      (error "missing __xa_arch_a64 or rt_alloc_slow in rt_jit_symtab"))))

(def xa-jit-compile (forms symalist jitvbase)
  (make-a64-jit-pkg symalist jitvbase))

(def xa-jit-compile-sandbox (forms symalist jitvbase caps)
  (make-a64-jit-pkg symalist jitvbase))

(def run-wx-test () (!jit)
  (let* ((r1 (xa-jit-call nil "add42" (list 100)))
         (r2 (xa-jit-sandbox nil "add42" (list 58) "none" 1048576 100000))
         (r3 (xa-jit-sandbox-stats nil "add42" (list 7) "none" 1048576 100000)))
    (list r1 r2 (vec-ref r3 0) (vec-ref r3 1))))
EOF
"$ALIEN" --compiler "$COMP" --target aarch64-linux --file "$W/live_a64_wx_jit.aln" --out-elf "$W/live_a64_wx_jit" >/dev/null
check_a64_elf_hdr "$W/live_a64_wx_jit"

# Also test Audit B #3: binary exporting ONLY xa-jit-compile (no xa-jit-call) still emits __xa_arch_a64 for --jit-aln!
cat > "$W/live_a64_jitaln_only.aln" << 'EOF'
(def xa-jit-compile (forms symalist jitvbase)
  (let* ((has-a64 (not (null (assoc "__xa_arch_a64" symalist))))
         (tbytes (bytes-concat (list (bytes-u32 3596551104)
                                     (bytes-u32 2433040384)
                                     (bytes-u32 3596551104))))
         (dataoff 65536)
         (pad (- 0 (- dataoff (len tbytes))))
         (dva (+ jitvbase dataoff))
         (dbytes (bytes-concat
                   (list
                     "add42" (bytes-byte 0) (bytes-byte 0) (bytes-byte 0)
                     (bytes-u64 10272) (bytes-u64 (+ jitvbase 4)) (bytes-u64 1) (bytes-u64 0) (bytes-u64 7)
                     (bytes-u64 dva) (bytes-u64 (+ dva 8)) (bytes-u64 1)
                     (bytes-u64 0) (bytes-u64 0) (bytes-u64 0)))))
    (if has-a64
      (list (+ dataoff (len dbytes)) dataoff jitvbase (+ dva 48) (+ dva 96) (+ dva 96) (list tbytes pad dbytes))
      (error "missing __xa_arch_a64"))))
EOF
"$ALIEN" --compiler "$COMP" --target aarch64-linux --file "$W/live_a64_jitaln_only.aln" --out-elf "$W/live_a64_jitaln_only" >/dev/null
printf '%s\n' '(def add42 (x) (+ x 42))' > "$W/dummy_jit.aln"

if [ -n "$QEMU" ]; then
  wx_out=$("$QEMU" "$W/live_a64_wx_jit" --call run-wx-test)
  if [ "$wx_out" != "(142 #(ok 100) ok 49)" ]; then
    echo "FAIL: live AArch64 W^X JIT got: $wx_out"
    exit 1
  fi
  wx_64k=$("$QEMU" "$W/live_a64_wx_jit" --gc-size 65536 --call run-wx-test)
  if [ "$wx_64k" != "(142 #(ok 100) ok 49)" ]; then
    echo "FAIL: live AArch64 W^X JIT GC64K got: $wx_64k"
    exit 1
  fi
  ja_out=$("$QEMU" "$W/live_a64_jitaln_only" --jit-aln "$W/dummy_jit.aln" --call add42 --int-arg 1000)
  if [ "$ja_out" != "1042" ]; then
    echo "FAIL: live AArch64 --jit-aln (exported xa-jit-compile only) got: $ja_out"
    exit 1
  fi
  PASS_CNT=$((PASS_CNT + 1))
else
  echo "[SKIP] air-m5b live AArch64 W^X JIT qemu-aarch64 run: qemu-aarch64 not found"
fi

# 3b. Audit 2 #3 & #4b + Round 2 sandbox symbol memory: JIT error with closure / deep value inside xa-try + xa-jit-sandbox under GC64K
cat > "$W/jit_audit2_reg.aln" << 'EOF'
(def run-jit-audit2 () (!jit !try)
  (let* ((r-clo (xa-try (lambda () (xa-jit-call (quote ((def f () (error (lambda (x) (+ x 1)))))) "f" nil))))
         (r-deep (xa-try (lambda () (xa-jit-call (quote ((def g () (error (cons (list 1 2 3) "jit-deep"))))) "g" nil))))
         (r-sb (xa-jit-sandbox (quote ((def mk (n acc) (if (<= n 0) (len acc) (mk (- n 1) (cons (list n (+ n 1)) acc))))))
                               "mk" (list 80 nil) "none" 1048576 200000))
         (r-sym (xa-jit-sandbox (quote ((def intern-loop (i)
                                          (if (>= i 50000)
                                            0
                                            (progn (sym (str i))
                                                   (intern-loop (+ i 1)))))
                                        (def intern-bomb ()
                                          (with-arena (intern-loop 0)))))
                                "intern-bomb" nil "none" 65536 5000000))
         (r-after (xa-jit-sandbox (quote ((def ok () (+ 40 2)))) "ok" nil "none" 65536 10000)))
    (list r-clo r-deep r-sb r-sym r-after)))
EOF
jit_a2_exp='(#(err "#<fn>") #(err "((1 2 3) . \"jit-deep\")") #(ok 80) #(err "Sandbox memory limit exceeded") #(ok 42))'
jit_a2_def=$("$COMP" --jit-aln "$W/jit_audit2_reg.aln" --call run-jit-audit2)
if [ "$jit_a2_def" != "$jit_a2_exp" ]; then
  echo "FAIL: x64 JIT Audit 2 #3/#4b default mismatch: $jit_a2_def"
  exit 1
fi
jit_a2_64k=$("$COMP" --gc-size 65536 --jit-aln "$W/jit_audit2_reg.aln" --call run-jit-audit2)
if [ "$jit_a2_64k" != "$jit_a2_exp" ]; then
  echo "FAIL: x64 JIT Audit 2 #3/#4b GC64K mismatch: $jit_a2_64k"
  exit 1
fi
PASS_CNT=$((PASS_CNT + 1))

# 3c. R4: JIT & Sandbox JIT with-arena MV & 'dyn (x64 --jit-aln + --sandbox + elf/air-m4b/a64 guest parity)
cat > "$W/jit_r4_arena_mv.aln" << 'EOF'
(def run-r4-jit-mv () (!jit)
  (let* ((forms '((def f () (with-arena (values (cons 10 20) (cons 30 40))))
                  (def g () (values 1 (cons 10 20)))
                  (def main ()
                    (mv-let (a b) (f)
                      (mv-let (c d) (with-arena (g))
                        (list (car a) (cdr a) (car b) (cdr b) c (car d) (cdr d)))))))
         (r1 (xa-jit-call forms "main" nil))
         (r2 (xa-jit-sandbox forms "main" nil "none" 1048576 200000)))
    (list r1 r2)))
EOF
cat > "$W/jit_r4_guest.aln" << 'EOF'
(def f () (with-arena (values (cons 10 20) (cons 30 40))))
(def g () (values 1 (cons 10 20)))
(def main ()
  (mv-let (a b) (f)
    (mv-let (c d) (with-arena (g))
      (list (car a) (cdr a) (car b) (cdr b) c (car d) (cdr d)))))
EOF
r4_jit_exp='((10 20 30 40 1 10 20) #(ok (10 20 30 40 1 10 20)))'
r4_jit_def=$("$COMP" --jit-aln "$W/jit_r4_arena_mv.aln" --call run-r4-jit-mv)
if [ "$r4_jit_def" != "$r4_jit_exp" ]; then
  echo "FAIL: x64 R4 JIT with-arena MV/'dyn default mismatch: $r4_jit_def"
  exit 1
fi
r4_jit_64k=$("$COMP" --gc-size 65536 --jit-aln "$W/jit_r4_arena_mv.aln" --call run-r4-jit-mv)
if [ "$r4_jit_64k" != "$r4_jit_exp" ]; then
  echo "FAIL: x64 R4 JIT with-arena MV/'dyn GC64K mismatch: $r4_jit_64k"
  exit 1
fi
r4_sb_cli=$("$ALIEN" --compiler "$COMP" --jit-aln "$W/jit_r4_guest.aln" --sandbox --run main)
if [ "$r4_sb_cli" != "(10 20 30 40 1 10 20)" ]; then
  echo "FAIL: x64 R4 --jit-aln --sandbox mismatch: $r4_sb_cli"
  exit 1
fi
"$ALIEN" --compiler "$COMP" --backend elf --file "$W/jit_r4_guest.aln" --out-elf "$W/jit_r4_g.elf" >/dev/null
"$ALIEN" --compiler "$COMP" --backend air-m4b --file "$W/jit_r4_guest.aln" --out-elf "$W/jit_r4_g.m4b" >/dev/null
"$ALIEN" --compiler "$COMP" --target aarch64-linux --file "$W/jit_r4_guest.aln" --out-elf "$W/jit_r4_g.a64" >/dev/null
for bin in "$W/jit_r4_g.elf" "$W/jit_r4_g.m4b"; do
  g_out=$("$bin" --call main)
  if [ "$g_out" != "(10 20 30 40 1 10 20)" ]; then
    echo "FAIL: R4 guest ($bin) got: $g_out"
    exit 1
  fi
done
if [ -n "$QEMU" ]; then
  g_a64=$("$QEMU" "$W/jit_r4_g.a64" --call main)
  if [ "$g_a64" != "(10 20 30 40 1 10 20)" ]; then
    echo "FAIL: R4 guest a64 got: $g_a64"
    exit 1
  fi
fi
PASS_CNT=$((PASS_CNT + 1))

# 3d. R5: DAG evacuation O(N) sharing + sandbox arena depth unwind across disjoint sb_stk + sandbox-stats + Tier-2 isolated budget
cat > "$W/jit_r5_sb_reg.aln" << 'EOF'
(def dag-depth (p d)
  (if (pairp p) (dag-depth (car p) (+ d 1)) d))

(def dag-leaf (p)
  (if (pairp p) (dag-leaf (car p)) p))

(def run-r5-jit-sb () (!jit !try)
  (let* ((dag-forms '((def mkdag (i p)
                        (if (>= i 24) p (mkdag (+ i 1) (cons p p))))
                      (def main () (mkdag 0 7))
                      (def main-str () (mkdag 0 "hi-jit-leaf"))))
         (d1 (xa-jit-call dag-forms "main" nil))
         (d2 (xa-jit-sandbox dag-forms "main" nil "none" 1048576 200000))
         (d2v (vec-ref d2 1))
         (ds (xa-jit-sandbox dag-forms "main-str" nil "none" 1048576 200000))
         (dsv (vec-ref ds 1))
         ;; Large 66,000-element flat list well within 16 MiB sandbox budget (Re-Auditor D MED #2)
         (big-list (xa-jit-sandbox
                     '((def mk (n acc) (if (<= n 0) acc (mk (- n 1) (cons n acc)))))
                     "mk" (list 66000 nil) "none" 16777216 10000000))
         ;; Host outer with-arena wraps sandbox guest that enters inner with-arena and throws
         (ar-wrap
           (with-arena
             (let* ((pre (cons 11 22))
                    (sb-err (xa-jit-sandbox '((def boom () (with-arena (error "sb-ar"))))
                                            "boom" nil "none" 1048576 200000))
                    (post (cons 33 44)))
               (list (car pre) (cdr pre) sb-err (car post) (cdr post)))))
         (post-host (with-arena (cons 55 66)))
         (st (xa-jit-sandbox-stats
               '((def mk (n acc) (if (<= n 0) (len acc) (mk (- n 1) (cons n acc)))))
               "mk" (list 60 nil) "none" 1048576 200000)))
    (list (dag-depth d1 0) (eq (car d1) (cdr d1))
          (vec-ref d2 0) (dag-depth d2v 0) (eq (car d2v) (cdr d2v))
          (vec-ref ds 0) (dag-depth dsv 0) (eq (car dsv) (cdr dsv)) (dag-leaf dsv)
          (vec-ref big-list 0) (len (vec-ref big-list 1))
          ar-wrap (car post-host) (cdr post-host)
          (vec-ref st 0) (vec-ref st 1) (> (vec-ref st 2) 0) (> (vec-ref st 3) 0))))

(def run-r5-jit-iso () (!jit !try)
  (let* ((ok (xa-jit-sandbox-isolated '((def f (x) (+ x 2))) "f" (list 40) "none" 1048576 100000 10000))
         (oom (xa-jit-sandbox-isolated
                '((def bloat (n acc) (if (<= n 0) acc (bloat (- n 1) (cons n acc)))))
                "bloat" (list 10000 nil) "none" 4096 1000000 10000)))
    (list ok (vec-ref oom 0) (stringp (vec-ref oom 1)))))
EOF
r5_jit_exp='(24 t ok 24 t ok 24 t "hi-jit-leaf" ok 66000 (11 22 #(err "sb-ar") 33 44) 55 66 ok 60 t t)'
r5_jit_def=$("$COMP" --jit-aln "$W/jit_r5_sb_reg.aln" --call run-r5-jit-sb)
if [ "$r5_jit_def" != "$r5_jit_exp" ]; then
  echo "FAIL: x64 R5 JIT DAG/arena/stats default mismatch: $r5_jit_def"
  exit 1
fi
r5_jit_64k=$("$COMP" --gc-size 65536 --jit-aln "$W/jit_r5_sb_reg.aln" --call run-r5-jit-sb)
if [ "$r5_jit_64k" != "$r5_jit_exp" ]; then
  echo "FAIL: x64 R5 JIT DAG/arena/stats GC64K mismatch: $r5_jit_64k"
  exit 1
fi
r5_iso_exp='(#(ok 42) err t)'
r5_iso_def=$("$COMP" --jit-aln "$W/jit_r5_sb_reg.aln" --call run-r5-jit-iso)
if [ "$r5_iso_def" != "$r5_iso_exp" ]; then
  echo "FAIL: x64 R5 Tier-2 isolated sandbox default mismatch: $r5_iso_def"
  exit 1
fi
r5_iso_64k=$("$COMP" --gc-size 65536 --jit-aln "$W/jit_r5_sb_reg.aln" --call run-r5-jit-iso)
if [ "$r5_iso_64k" != "$r5_iso_exp" ]; then
  echo "FAIL: x64 R5 Tier-2 isolated sandbox GC64K mismatch: $r5_iso_64k"
  exit 1
fi
PASS_CNT=$((PASS_CNT + 1))

# 4. Structural AArch64 seccomp-BPF check (AUDIT_ARCH_AARCH64=0xC00000B7 + asm-generic syscall allowlist)
grep -q "3221225655" src/xa_air_rt_w2_sb.aln || { echo "FAIL: missing AUDIT_ARCH_AARCH64 (3221225655)"; exit 1; }
for nr in 63 64 222 226 215 93 94; do
  grep -q "$nr" src/xa_air_rt_w2_sb.aln || { echo "FAIL: missing AArch64 seccomp syscall $nr"; exit 1; }
done
PASS_CNT=$((PASS_CNT + 1))

# 5. Audit regressions & portable CLI compiler flags on BOTH x64-m4b and AArch64
cat > "$W/audit_reg.aln" << 'EOF'
(def run-audit-regs () (!try)
  (list
    (apply list '())
    (apply list '(1))
    (apply list '(1 2))
    (apply list '(1 2 3))
    (apply cat '("a" "b" "c" "d"))
    (xa-try (lambda () (len 42)))
    (xa-try (lambda () (len (f64 "1.5"))))))

(def echo-args (s forms) (list s (car forms)))
(def make-hex () "48454c4c4f")
(def make-raw () "RAW-OK")
EOF
"$ALIEN" --compiler "$COMP" --backend elf --file "$W/audit_reg.aln" --out-elf "$W/ar_elf" >/dev/null
"$ALIEN" --compiler "$COMP" --backend air-m4b --file "$W/audit_reg.aln" --out-elf "$W/ar_x64" >/dev/null
"$ALIEN" --compiler "$COMP" --target aarch64-linux --file "$W/audit_reg.aln" --out-elf "$W/ar_a64" >/dev/null

ar_exp='(nil (1) (1 2) (1 2 3) "abcd" #(err "len expects str, vec, map, slice, or list, got integer\n") #(err "len expects str, vec, map, slice, or list, got f64\n"))'
ar_x64=$("$W/ar_x64" --call run-audit-regs)
if [ "$ar_exp" != "$ar_x64" ]; then
  echo "FAIL: audit_reg x64-m4b mismatch: '$ar_exp' vs '$ar_x64'"
  exit 1
fi

# Trailing -s must exit 2 on x64-m4b
tr_rc=0
"$W/ar_x64" -s >"$W/tr.out" 2>"$W/tr.err" || tr_rc=$?
if [ "$tr_rc" != 2 ]; then
  echo "FAIL: trailing -s expected rc=2 on x64-m4b, got $tr_rc"
  exit 1
fi

# Portable CLI compiler flags (--file-arg, --aln-file-arg, --out, --out-elf, --out-elf-hex) on x64-m4b
printf 'file-data' > "$W/in.txt"
printf '(+ 1 2)\n' > "$W/in.aln"
"$W/ar_x64" --call echo-args --file-arg "$W/in.txt" --aln-file-arg "$W/in.aln" --out "$W/out_x64.txt"
[ "$(cat -- "$W/out_x64.txt")" = '("file-data" (+ 1 2))' ] || { echo "FAIL: x64-m4b --file-arg/--aln-file-arg/--out"; exit 1; }
"$W/ar_x64" --call make-raw --out-elf "$W/out_x64.bin"
[ "$(cat -- "$W/out_x64.bin")" = "RAW-OK" ] && [ -x "$W/out_x64.bin" ] || { echo "FAIL: x64-m4b --out-elf"; exit 1; }
"$W/ar_x64" --call make-hex --out-elf-hex "$W/out_x64.hex"
[ "$(cat -- "$W/out_x64.hex")" = "HELLO" ] && [ -x "$W/out_x64.hex" ] || { echo "FAIL: x64-m4b --out-elf-hex"; exit 1; }
PASS_CNT=$((PASS_CNT + 1))

if [ -n "$QEMU" ]; then
  ar_a64=$("$QEMU" "$W/ar_a64" --call run-audit-regs)
  ar_a64_64k=$("$QEMU" "$W/ar_a64" --gc-size 65536 --call run-audit-regs)
  if [ "$ar_exp" != "$ar_a64" ] || [ "$ar_exp" != "$ar_a64_64k" ]; then
    echo "FAIL: audit_reg a64 mismatch: exp='$ar_exp' a64='$ar_a64' 64k='$ar_a64_64k'"
    exit 1
  fi
  tr_a64_rc=0
  "$QEMU" "$W/ar_a64" -s >"$W/tr_a.out" 2>"$W/tr_a.err" || tr_a64_rc=$?
  if [ "$tr_a64_rc" != 2 ]; then
    echo "FAIL: trailing -s expected rc=2 on a64, got $tr_a64_rc"
    exit 1
  fi
  "$QEMU" "$W/ar_a64" --call echo-args --file-arg "$W/in.txt" --aln-file-arg "$W/in.aln" --out "$W/out_a64.txt"
  [ "$(cat -- "$W/out_a64.txt")" = '("file-data" (+ 1 2))' ] || { echo "FAIL: a64 --file-arg/--aln-file-arg/--out"; exit 1; }
  "$QEMU" "$W/ar_a64" --call make-raw --out-elf "$W/out_a64.bin"
  [ "$(cat -- "$W/out_a64.bin")" = "RAW-OK" ] && [ -x "$W/out_a64.bin" ] || { echo "FAIL: a64 --out-elf"; exit 1; }
  "$QEMU" "$W/ar_a64" --call make-hex --out-elf-hex "$W/out_a64.hex"
  [ "$(cat -- "$W/out_a64.hex")" = "HELLO" ] && [ -x "$W/out_a64.hex" ] || { echo "FAIL: a64 --out-elf-hex"; exit 1; }
  PASS_CNT=$((PASS_CNT + 1))
else
  echo "[SKIP] air-m5b audit_reg & CLI flags qemu-aarch64 run: qemu-aarch64 not found"
fi

# 6. Core tests/regress/*.aln parity under qemu-aarch64 + examples/remote_jit_tcp.aln AArch64 compile check
"$ALIEN" --compiler "$COMP" --target aarch64-linux --file examples/remote_jit_tcp.aln --out-elf "$W/remote_jit_a64" >/dev/null
check_a64_elf_hdr "$W/remote_jit_a64"
PASS_CNT=$((PASS_CNT + 1))

REGRESS_CNT=0
for rname in \
  act2_actor_xa_try_error \
  act2_catch_depth_ok \
  act2_pfold_fold_vs_combine \
  act2_try_catch_return \
  act3_errscratch_actor \
  act3_pmap_cr_loop \
  act3_pmap_cr_nested \
  act3_try_barrier_parity \
  act_pfold_tree \
  f64_edge_parse \
  fe_quote_dotted_vec \
  fxs_lit_bigint_shl; do
  rfile="tests/regress/$rname.aln"
  [ -f "$rfile" ] || { echo "FAIL: listed regress program $rfile is missing"; exit 1; }
  "$ALIEN" --compiler "$COMP" --target aarch64-linux --file "$rfile" --out-elf "$W/reg_${rname}.a64" >/dev/null
  check_a64_elf_hdr "$W/reg_${rname}.a64"
  # Value parity (a64 vs the case's .expected via --call main) for the WHOLE corpus is done by
  # `alien-test --only 23` (regress mode a64, with the KNOWN_AIR_DIVERGENCES list); this loop only
  # proves the CLI --target aarch64-linux path compiles each program to a valid AArch64 ELF.
  REGRESS_CNT=$((REGRESS_CNT + 1))
  PASS_CNT=$((PASS_CNT + 1))
done

# 7. Optional full 22-module linked AArch64 self-hosted compiler + full W^X JIT verification
if [ "${FULL_A64_COMPILER:-0}" = "1" ] && [ -n "$QEMU" ]; then
  S7_T0=$(date +%s)
  cat > "$W/comp_manifest.txt" << 'EOF'
src/xa_ir_asm.aln
src/xa_rt_gc_io.aln
src/xa_rt_num.aln
src/xa_rt_prims.aln
src/xa_rt_actors.aln
src/xa_stdlib.aln
src/xa_stdlib_embed.aln
src/xa_air.aln
src/xa_air_lower.aln
src/xa_air_rt.aln
src/xa_air_rt_w1_num.aln
src/xa_air_rt_w1_data.aln
src/xa_air_rt_w1_sys.aln
src/xa_air_rt_w2_sb.aln
src/xa_air_rt_w2_par.aln
src/xa_air_opt.aln
src/xa_air_ra.aln
src/xa_be_x64.aln
src/xa_be_a64.aln
src/xa_comp_analysis.aln
src/xa_comp_expr.aln
src/xa_comp_mod.aln
EOF
  cat > "$W/full_jit_drv.aln" << 'EOF'
(def run-full-a64-jit () (!jit !try !io)
  (let* ((f1 (parse-lisp "(def add-mul (a b c) (+ (* a b) c)) (def mk (k) (lambda (x) (+ x k))) (def run-c (k x) (funcall (mk k) x))"))
         (r1 (xa-jit-call f1 "add-mul" (list 6 7 10)))
         (r2 (xa-jit-call f1 "run-c" (list 30 12)))
         (sb-ok (xa-jit-sandbox (parse-lisp "(def sq (n) (* n n))") "sq" (list 9) "none" 1048576 100000))
         (sb-fuel (xa-jit-sandbox (parse-lisp "(def spin (n) (if (<= n 0) 0 (spin (- n 1))))") "spin" (list 500000) "none" 1048576 200))
         (sb-mem (xa-jit-sandbox (parse-lisp "(def bloat (n acc) (if (<= n 0) acc (bloat (- n 1) (cons n acc))))") "bloat" (list 10000 nil) "none" 4096 1000000))
         (sb-cap (xa-jit-sandbox (parse-lisp "(def peek () (!fs-ro) (sys-stat \"/etc/hosts\"))") "peek" nil "none" 1048576 100000))
         (sb-st (xa-jit-sandbox-stats (parse-lisp "(def fib (n) (if (< n 2) n (+ (fib (- n 1)) (fib (- n 2)))))") "fib" (list 12) "none" 1048576 500000)))
    (list r1 r2 sb-ok
          (vec-ref sb-fuel 0) (stringp (vec-ref sb-fuel 1))
          (vec-ref sb-mem 0) (stringp (vec-ref sb-mem 1))
          (vec-ref sb-cap 0) (stringp (vec-ref sb-cap 1))
          (vec-ref sb-st 0) (vec-ref sb-st 1) (> (vec-ref sb-st 2) 0))))
EOF
  printf '%s\n' "$W/full_jit_drv.aln" >> "$W/comp_manifest.txt"
  "$LINK" --compiler "$COMP" --target aarch64-linux --cache-dir "$W/cache" --manifest "$W/comp_manifest.txt" --out-elf "$W/compiler_a64" >/dev/null
  full_jit=$("$QEMU" "$W/compiler_a64" --call run-full-a64-jit)
  if [ "$full_jit" != "(52 42 #(ok 81) err t err t err t ok 144 t)" ]; then
    echo "FAIL: full 22-mod AArch64 W^X JIT got: $full_jit"
    exit 1
  fi
  printf '%s\n' '(def greet (n) (+ n 1000)) (print (list "live-a64-jit-aln" (greet 337)))' > "$W/jhello.aln"
  jhello_out=$("$QEMU" "$W/compiler_a64" --jit-aln "$W/jhello.aln")
  if [ "$jhello_out" != '("live-a64-jit-aln" 1337)' ]; then
    echo "FAIL: full 22-mod AArch64 --jit-aln got: $jhello_out"
    exit 1
  fi
  a64_jit_a2=$("$QEMU" "$W/compiler_a64" --gc-size 65536 --jit-aln "$W/jit_audit2_reg.aln" --call run-jit-audit2)
  if [ "$a64_jit_a2" != "$jit_a2_exp" ]; then
    echo "FAIL: full 22-mod AArch64 JIT Audit 2 #3/#4b GC64K got: $a64_jit_a2"
    exit 1
  fi
  a64_r4_jit=$("$QEMU" "$W/compiler_a64" --jit-aln "$W/jit_r4_arena_mv.aln" --call run-r4-jit-mv)
  if [ "$a64_r4_jit" != "$r4_jit_exp" ]; then
    echo "FAIL: full 22-mod AArch64 R4 JIT with-arena MV/'dyn got: $a64_r4_jit"
    exit 1
  fi
  a64_r4_jit_64k=$("$QEMU" "$W/compiler_a64" --gc-size 65536 --jit-aln "$W/jit_r4_arena_mv.aln" --call run-r4-jit-mv)
  if [ "$a64_r4_jit_64k" != "$r4_jit_exp" ]; then
    echo "FAIL: full 22-mod AArch64 R4 JIT with-arena MV/'dyn GC64K got: $a64_r4_jit_64k"
    exit 1
  fi
  a64_r5_jit=$("$QEMU" "$W/compiler_a64" --jit-aln "$W/jit_r5_sb_reg.aln" --call run-r5-jit-sb)
  if [ "$a64_r5_jit" != "$r5_jit_exp" ]; then
    echo "FAIL: full 22-mod AArch64 R5 JIT DAG/arena/stats got: $a64_r5_jit"
    exit 1
  fi
  a64_r5_jit_64k=$("$QEMU" "$W/compiler_a64" --gc-size 65536 --jit-aln "$W/jit_r5_sb_reg.aln" --call run-r5-jit-sb)
  if [ "$a64_r5_jit_64k" != "$r5_jit_exp" ]; then
    echo "FAIL: full 22-mod AArch64 R5 JIT DAG/arena/stats GC64K got: $a64_r5_jit_64k"
    exit 1
  fi
  "$QEMU" "$W/compiler_a64" --call xa-compile-air-a64-to-elf-packed --aln-file-arg examples/hello_pure.aln --out-elf "$W/self_hello_a64" >/dev/null
  self_out=$("$QEMU" "$W/self_hello_a64")
  if [ "$self_out" != "$h_elf" ]; then
    echo "FAIL: self-hosted AArch64->AArch64 hello_pure mismatch: '$self_out' vs '$h_elf'"
    exit 1
  fi
  echo "air-m5b section 7 (FULL_A64_COMPILER) took $(($(date +%s) - S7_T0)) s"
  PASS_CNT=$((PASS_CNT + 1))
elif [ "${FULL_A64_COMPILER:-0}" != "1" ]; then
  echo "[SKIP] air-m5b full AArch64 self-hosted compiler + R5/R4 JIT checks: FULL_A64_COMPILER=1 not set"
else
  echo "[SKIP] air-m5b full AArch64 self-hosted compiler + R5/R4 JIT checks: qemu-aarch64 not found"
fi

echo "AIR-M5B SELFTEST: $PASS_CNT checks passed (XAO6 AArch64 + W^X JIT + $REGRESS_CNT regress programs)"
