# [Alien pure view (python) | 95 fns, 0 structs | 61 effectful]
# effects: sys-exec=23, spawn=11
from __future__ import annotations
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
def al_or(a, b): return a if al_truthy(a) else b()  # Alien `or`: first non-nil operand
def al_eq(a, b):  # eq: identity (integers by value; bool != int, int != float); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    return True if (type(a) is int and type(b) is int and a == b) else None
def al_equal(a, b):  # equal: structural (bool != int, int != float, NaN != NaN, type-exact dict keys); returns True or None
    if (a is None or a is False) and (b is None or b is False): return True
    if type(a) is not type(b): return None
    if type(a) is float: return True if a == b else None
    if isinstance(a, (list, tuple)): return True if len(a) == len(b) and all(al_equal(x, y) is True for x, y in zip(a, b)) else None
    if isinstance(a, dict):
        if len(a) != len(b): return None
        bm = {(type(bk), bk): (bk, bv) for bk, bv in b.items()}
        for k, v in a.items():
            hit = bm.get((type(k), k))
            if hit is None or al_equal(k, hit[0]) is not True or al_equal(v, hit[1]) is not True: return None
        return True
    if hasattr(a, "__dataclass_fields__"): return True if all(al_equal(getattr(a, f), getattr(b, f)) is True for f in a.__dataclass_fields__) else None
    return True if (a is b or a == b) else None
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: nil -> 0, strings are byte strings (UTF-8 length), vectors/lists by element count
    return 0 if v is None else (len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v))
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Emit GAS assembly for the direct IR opcode test, assemble/link with `as`/`ld`, run it, and check `ldd`/`objdump`.
# !caps: (!io !fs !exec)
def xat_run_ir_gas(comp, args_s, s_p, o_p, gas_bin):
    return xat_bind_ok(
        ok1(out1, err1),
        xat_exec_check(
            [comp, "--call", "xa-emit-gas", "--args", args_s, "--raw", "--out", s_p],
            "",
            "Phase1 IR xa-emit-gas"
        ),
        xat_bind_ok(
            ok2(out2, err2),
            xat_exec_check([xat_which("as"), "--64", s_p, "-o", o_p], "", "Phase1 IR as"),
            xat_bind_ok(
                ok3(out3, err3),
                xat_exec_check([xat_which("ld"), o_p, "-o", gas_bin], "", "Phase1 IR ld"),
                (
                    lambda rg:
                        (
                            ("Phase1 IR GAS bad result rc=" + str(head(rg)) + " out=" + head(tail(rg)))
                            if (not (al_num_eq(head(rg), 42) and al_equal(head(tail(rg)), "OK:385\n")))
                            else xat_first_err([xat_check_ldd_static(gas_bin, "IR GAS"), xat_check_objdump_gas(gas_bin, "IR GAS")])
                        )
                )(sys_exec([gas_bin], ""))
            )
        )
    )

# Run the direct IR opcode suite on both GAS (when available) and direct ELF64 backends, asserting rc=42 and `OK:385`.
# !caps: (!io !fs !exec)
def xat_run_ir_opcodes(comp, td):
    args_s = xat_ir_test_args_str()
    s_p = xat_path_join(td, "ir_op.s")
    o_p = xat_path_join(td, "ir_op.o")
    gas_bin = xat_path_join(td, "ir_op_gas")
    elf_bin = xat_path_join(td, "ir_op_elf")
    return al_or(
        (
            xat_run_ir_gas(comp, args_s, s_p, o_p, gas_bin)
            if al_truthy(xat_gas_available())
            else xat_skip(("as" if al_equal(xat_which("as"), "") else "ld"), "Phase1 IR GAS backend (as/ld)", td)
        ),
        lambda: xat_bind_ok(
            ok4(out4, err4),
            xat_exec_check(
                [comp, "--call", "xa-emit-elf-packed", "--args", args_s, "--out-elf", elf_bin],
                "",
                "Phase1 IR xa-emit-elf-packed"
            ),
            (
                lambda re:
                    (
                        ("Phase1 IR ELF64 bad result rc=" + str(head(re)) + " out=" + head(tail(re)))
                        if (not (al_num_eq(head(re), 42) and al_equal(head(tail(re)), "OK:385\n")))
                        else xat_first_err([xat_check_ldd_static(elf_bin, "IR ELF64"), xat_check_objdump_elf(elf_bin, "IR ELF64")])
                    )
            )(sys_exec([elf_bin], ""))
        )
    )

# Return the Phase 1 Lisp workload covering mutual/8-arg/higher-order TCO, closures, BigInt divmod, inlining, builtins, and Cheney GC.
def xat_parity_lisp_src():
    return string_join(
        [
            "(defun g-pairs () '((alpha . 1) (beta . \"two\") (gamma 3 4)))",
            "(defun sum-to (n acc) (if (<= n 0) acc (sum-to (- n 1) (+ acc n))))",
            "(defun even-p (n) (if (= n 0) t (odd-p (- n 1))))",
            "(defun odd-p (n) (if (= n 0) nil (even-p (- n 1))))",
            "(defun mut-a (n acc) (if (<= n 0) acc (mut-b (- n 1) acc 1)))",
            "(defun mut-b (n acc step) (if (<= n 0) acc (mut-c (- n 1) (+ acc step) step 2)))",
            "(defun mut-c (n acc s1 s2) (if (<= n 0) acc (mut-a (- n 1) (+ acc s2))))",
            "(defun sum8 (a b c d e f g h) (if (<= a 0) (+ b c d e f g h) (sum8 (- a 1) (+ b 1) c d e f g (+ h 2))))",
            "(defun make-acc (start) (let ((x start)) (list (lambda (d) (+ x d)) (lambda () (let ((inner (lambda (k) (+ x k)))) (funcall inner 10))))))",
            "(defun test-closures () (let* ((pair (make-acc 5)) (inc (car pair)) (bump (cadr pair)) (a (funcall inc 3)) (b (funcall bump)) (c (apply inc (list 2)))) (list a b c)))",
            "(defun test-forms () (let ((x 10) (y 20)) (let ((x y) (y x)) (let* ((z (+ x y)) (w (* z 2))) (let ((t 42)) (list x y z w t (cond ((= 1 2) 'no) ((= 2 2) 'yes) (t 'other)) (and 1 2 3) (and 1 nil 3) (or nil nil 99 100) (or nil nil) (progn (+ 100 7) (+ 100 7))))))))",
            "(defun test-rec-catch-loop (i n acc) (if (< i n) (let ((acc1 (cons i acc)) (i1 (+ i 1))) (if (= i1 15) (return-val (list 'early i1 (length acc1))) (test-rec-catch-loop i1 n acc1))) (list 'done i (length acc))))",
            "(defun test-rec-catch (n) (catch-return (test-rec-catch-loop 0 n nil)))",
            "(defun test-divmod () (let ((big1 (+ (* 100000000000000000000 100000000000000000000) 7)) (big2 (+ 100000000000000000000 3)) (m17 -17) (m16 -16) (m1 -1) (p4294 4294967297)) (list (/ m17 5) (mod m17 5) (/ -15 5) (mod -15 5) (/ 17 -5) (mod 17 -5) (/ -17 -5) (mod -17 -5) (/ m17 8) (mod m17 8) (/ m16 8) (mod m16 8) (/ m1 16) (mod m1 16) (/ m1 4294967296) (mod m1 4294967296) (/ p4294 4294967296) (mod p4294 4294967296) (/ m1 1) (mod m1 1) (* 1000000000000000000 1000) (/ big1 16) (mod big1 16) (/ (- big1) 4294967296) (mod (- big1) 4294967296) (/ (- big1) 997) (mod (- big1) 997) (/ big1 big2) (mod big1 big2) (/ (- big1) big2) (mod (- big1) big2) (/ big1 (- big2)) (mod big1 (- big2)) (/ (- big1) (- big2)) (mod (- big1) (- big2)))))",
            "(defun leaf-get3 (r) (nth 3 r))",
            "(defun leaf-cmp3 (a b c) (if (and (< a b) (<= b c)) 'sorted 'unsorted))",
            "(defun leaf-ch (s i) (char-code (string-ref s i)))",
            "(defun test-opt-edges () (let ((xs '(10 20 30 40 50 60 70 80)) (s1 (string-append \"ab\" \"c\")) (s2 (string-append \"ab\" \"d\")) (e0 (substring \"hi\" 1 1))) (list (leaf-get3 xs) (leaf-get3 '(1 2)) (leaf-get3 nil) (leaf-get3 99) (nth 0 xs) (nth 7 xs) (nth 7 '(1 2)) (nth 0 nil) (leaf-cmp3 1 2 3) (leaf-cmp3 3 2 1) (leaf-ch \"Hello\" 0) (leaf-ch \"Hello\" -1) (char-code (string-ref \"XYZ\" 2)) (string-ref \"XYZ\" 0) (string-ref \"XYZ\" -1) (if (equal s1 \"abc\") 1 0) (if (equal s2 \"abc\") 1 0) (if (equal 42 \"abc\") 1 0) (if (equal e0 \"\") 1 0) (if (equal \"x\" \"\") 1 0) (if (equal (string-ref \"abc\" 1) \"b\") 1 0) (if (equal (string-ref \"abc\" 1) \"c\") 1 0) (if (not (null (pairp xs))) 'yes 'no) (list 1 2 3 4 5 6))))",
            "(defun fact-tail (n acc) (if (<= n 1) acc (fact-tail (- n 1) (* acc n))))",
            "(defun test-builtins () (let* ((xs (list 1 2 3 4 5)) (rev (reverse xs)) (app (append '(a b) '(c) '(d e))) (al '((k1 . 10) (\"k2\" . 20) ((1 2) . 30))) (big-ov (+ 1152921504606846975 1)) (demoted (- big-ov 1))) (list (car '(9 8)) (cdr '(9 8)) (cadr '(9 8 7)) (cddr '(9 8 7)) (caar '((5) 6)) (cdar '((5 . 6) 7)) (null nil) (null 0) (not nil) (not t) (pairp '(1)) (symbolp 'foo) (symbolp t) (symbolp nil) (stringp \"hi\") (numberp 42) (numberp (fact-tail 50 1)) (functionp sum-to) (functionp +) (eq 'foo (string-to-symbol \"FOO\")) (eq t (string-to-symbol \"T\")) (equal '((1 \"a\") . 2) (cons (list 1 (string-append \"a\" \"\")) 2)) (length xs) (length \"hello\") (nth 2 xs) (elt xs 3) (elt \"abcd\" 2) rev app (assoc \"k2\" al) (assoc '(1 2) al) (member 3 xs) (string-length \"hello\") (string-ref \"hello\" 1) (substring \"hello world\" 2 7) (string-append \"a\" \"b\" \"c\" \"d\") (string-downcase \"HeLLo!\") (char-code \"A\") (symbol-to-string 'hello) (symbol-to-string nil) (symbol-to-string t) (string-to-number \"-123456789012345678901234567890\") (number-to-string -98765432109876543210987654321) (apply + '(10 20 30 40)) (apply string-append \"x\" '(\"y\" \"z\")) (format-sexp '(a (quote b) \"hi\\n\" (1 . 2))) (= demoted 1152921504606846975) (g-pairs))))",
            "(defun ho-loop (fn n acc) (if (<= n 0) acc (funcall fn fn (- n 1) (+ acc 1))))",
            "(defun test-ho-tco (n) (let ((step (lambda (self k a) (if (<= k 0) a (funcall self self (- k 1) (+ a 2)))))) (ho-loop step n 0)))",
            "(defun inl-val () 100)",
            "(defun inl-add-g (a) (+ a (inl-val)))",
            "(defun inl-in-range (n lo hi) (and (>= n lo) (<= n hi)))",
            "(defun inl-nested (x) (let ((y (* x 3))) (+ (inl-add-g y) 1)))",
            "(defun inl-hygiene (x) (let ((a 999)) (list a (inl-add-g x))))",
            "(defun check-dm-one (n) (list (/ n 1) (mod n 1) (/ n 2) (mod n 2) (/ n 3) (mod n 3) (/ n 5) (mod n 5) (/ n 6) (mod n 6) (/ n 7) (mod n 7) (/ n 10) (mod n 10) (/ n 26) (mod n 26) (/ n 997) (mod n 997) (/ n 1000000007) (mod n 1000000007)))",
            "(defun check-dm-loop (ns acc) (if (null ns) (reverse acc) (check-dm-loop (cdr ns) (cons (check-dm-one (car ns)) acc))))",
            "(defun test-pass2-opt () (let ((a (list 1 2 3)) (b (string-append \"hi\" \"jit\")) (dm (check-dm-loop (list 0 1 -1 3 -3 5 -5 6 -6 7 -7 10 -10 26 -26 997 -997 1000000007 -1000000007 1152921504606846975 -1152921504606846976 1152921504606846976 -1152921504606846977) nil))) (list (if (inl-in-range 20 5 50) (list b a (inl-nested 20) (inl-hygiene 20)) 'oob) (if (inl-in-range 2 5 50) 'in 'out) dm)))",
            "(defun gc-build (n acc) (if (<= n 0) acc (gc-build (- n 1) (cons n acc))))",
            "(defun gc-churn (n) (if (<= n 0) 0 (progn (cons n nil) (gc-churn (- n 1)))))",
            "(defun gc-sum (xs acc) (if (null xs) acc (gc-sum (cdr xs) (+ acc (car xs)))))",
            "(defun gc-torture (live-n junk-n) (let ((live (gc-build live-n nil))) (gc-churn junk-n) (gc-sum live 0)))",
            "(defun run-all-parity () (list (sum-to 10000 0) (even-p 10000) (odd-p 10001) (mut-a 9000 0) (sum8 500 1 2 3 4 5 6 7) (test-closures) (test-forms) (test-rec-catch 50) (test-divmod) (test-opt-edges) (fact-tail 100 1) (test-builtins) (test-ho-tco 5000) (test-pass2-opt)))"
        ],
        "\n"
    )

# Validate a compiled Phase 1 parity binary: static/objdump checks, 64KB GC stats, 1M/300k/200k TCO runs, and GC torture.
# !caps: (!io !fs-ro !fs-rw !exec)
def xat_verify_parity_bin(bin, label, is_gas):
    e_static = xat_check_ldd_static(bin, label)
    e_dis = (xat_check_objdump_gas(bin, label) if al_truthy(is_gas) else xat_check_objdump_elf(bin, label))
    if (not (e_static is None)):
        return (None, e_static)
    elif (not (e_dis is None)):
        return (None, e_dis)
    else:
        ok1, out1, err1 = xat_exec_check(
    [bin, "--gc-size", "65536", "--gc-stats", "--call", "run-all-parity"],
    "",
    (label + " run-all-parity")
)
        if (ok1 is None):
            return (None, out1)
        else:
            par_s = xat_rstrip_nl(out1)
            f100 = "93326215443944152681699238856266700490715968264381621468592963895217599993229915608941463976156518286253697920827223758251185210916864000000000000000000000000"
            tok_err = xat_check_all_tokens(
                par_s,
                [
                    "50005000 t t 9000 1528 (8 15 7)",
                    "(20 10 30 60 42 yes 3 nil 99 nil 107)",
                    "(early 15 15)",
                    "99999999999999999997 16 -99999999999999999998 99999999999999999987 -99999999999999999998 -99999999999999999987 99999999999999999997 -16",
                    f100,
                    "9999",
                    "(\"hijit\" (1 2 3) 161 (999 120)) out"
                ]
            )
            if (not (tok_err is None)):
                return (None, (label + " parity check: " + tok_err))
            elif (not al_truthy(xat_contains(err1, "GC_COLLECTIONS="))):
                return (None, (label + " missing GC_COLLECTIONS"))
            else:
                ok2, out2, err2 = xat_exec_check([bin, "--call", "sum-to", "--args", "(1000000 0)"], "", (label + " sum-to 1M"))
                if ((ok2 is None) or (not al_equal(xat_trim(out2), "500000500000"))):
                    return (None, (label + " sum-to(1M) mismatch: " + out2))
                else:
                    ok3, out3, err3 = xat_exec_check([bin, "--call", "even-p", "--args", "(1000000)"], "", (label + " even-p 1M"))
                    if ((ok3 is None) or (not al_equal(xat_trim(out3), "t"))):
                        return (None, (label + " even-p(1M) mismatch: " + out3))
                    else:
                        ok4, out4, err4 = xat_exec_check([bin, "--call", "mut-a", "--args", "(300000 0)"], "", (label + " mut-a 300k"))
                        if ((ok4 is None) or (not al_equal(xat_trim(out4), "300000"))):
                            return (None, (label + " mut-a(300k) mismatch: " + out4))
                        else:
                            ok5, out5, err5 = xat_exec_check([bin, "--call", "test-ho-tco", "--args", "(200000)"], "", (label + " ho-tco 200k"))
                            if ((ok5 is None) or (not al_equal(xat_trim(out5), "399999"))):
                                return (None, (label + " ho-tco(200k) mismatch: " + out5))
                            else:
                                ok6, out6, err6 = xat_exec_check(
    [bin, "--gc-size", "65536", "--gc-stats", "--call", "gc-torture", "--args", "(1000 100000)"],
    "",
    (label + " gc-torture")
)
                                if ((ok6 is None) or (not al_equal(xat_trim(out6), "500500"))):
                                    return (None, (label + " gc-torture mismatch: " + out6))
                                else:
                                    gc_n = xat_extract_int_after(err6, "GC_COLLECTIONS=")
                                    if (gc_n < 10):
                                        return (None, (label + " expected >=10 GCs, got " + str(gc_n)))
                                    else:
                                        return (True, par_s)

# Run the optional reference-evaluator oracle on Phase 1 parity output and print the Phase 1 PASS line.
# !caps: (!io !fs !exec)
def xat_phase1_finish(t0, eval_bin, par_lp, oute):
    o_err = xat_oracle_check(eval_bin, par_lp, "run-all-parity", "()", oute, "Phase1")
    if (not (o_err is None)):
        return (o_err, "")
    else:
        print(("  [PASS] Phase 1 (" + str(xat_ms_since(t0)) + " ms): " + "IR 0..75 (popcnt/lock/pause) ELF64 rc=42 OK:385" + (", ldd=static, " + xat_objdump_note() + ", ") + "1M self/mut & 300k/200k TCO, 100!+BigInt divmod, 64KB Cheney GC OK"))
        return (None, oute)

# Phase 1: run IR opcode tests, then compile the parity workload and check its TCO/GC/BigInt output and the oracle.
# !caps: (!io !fs !exec)
def xat_run_phase1(cfg, td):
    t0 = sys_time_ns()
    comp = cfg.get("compiler")
    eval_bin = cfg.get("eval")
    ir_err = xat_run_ir_opcodes(comp, td)
    if (not (ir_err is None)):
        return (ir_err, "")
    else:
        par_lp = xat_put_file(td, "parity.aln", xat_parity_lisp_src())
        par_elf = xat_path_join(td, "parity_elf")
        ce = xat_compile_elf(comp, "xa-compile-air-m4b-elf-packed", par_lp, par_elf, "Phase1 parity ELF64")
        if (not (ce is None)):
            return (ce, "")
        else:
            oke, oute = xat_verify_parity_bin(par_elf, "Phase1 ELF64", None)
            if (oke is None):
                return (oute, "")
            else:
                return xat_phase1_finish(t0, eval_bin, par_lp, oute)

# Phase 2: self-compile the compiler in RAW and HEX modes to certify exact Stage-2 == Stage-3 fixed point and optional bijection round-trip.
# !caps: (!io !fs-ro !fs-rw !exec)
def xat_run_phase2(cfg, td):
    t0 = sys_time_ns()
    dir = cfg.get("dir")
    parent_dir = xat_dirname(dir)
    comp = cfg.get("compiler")
    all_path = xat_path_join(dir, "xa_compiler_all.aln")
    s3_raw = xat_path_join(td, "xa_s3_raw")
    s3_hex = xat_path_join(td, "xa_s3_hex")
    return xat_bind_ok(
        ok1(out1, err1),
        xat_exec_check(
            [
                comp,
                "--gc-stats",
                "--call",
                "xa-compile-air-m4b-elf-packed",
                "--aln-file-arg",
                all_path,
                "--out-elf",
                s3_raw
            ],
            "",
            "Phase2 Stage3 RAW"
        ),
        xat_bind_ok(
            ok2(out2, err2),
            xat_exec_check(
                [comp, "--call", "xa-compile-air-m4b-elf", "--aln-file-arg", all_path, "--out-elf-hex", s3_hex],
                "",
                "Phase2 Stage3 HEX"
            ),
            (
                lambda b_s2:
                    (
                        lambda b_raw:
                            (
                                lambda b_hex:
                                    (("Phase 2 FIXED POINT MISMATCH: Stage-2 (" + str(al_len(b_s2)) + " B) != Stage-3 RAW (" + str(al_len(b_raw)) + " B)") if (not al_equal(b_s2, b_raw)) else (("Phase 2 HEX MISMATCH: Stage-3 RAW (" + str(al_len(b_raw)) + " B) != Stage-3 HEX (" + str(al_len(b_hex)) + " B)") if (not al_equal(b_raw, b_hex)) else al_or(
                                        xat_first_err([xat_check_ldd_static(s3_raw, "Stage3 RAW"), xat_check_objdump_elf(s3_raw, "Stage3 RAW")]),
                                        lambda: (
                                            lambda bij_lp, bij_bin:
                                                (
                                                    xat_pass(
                                                        t0,
                                                        "Phase 2",
                                                        ("Stage-2 == Stage-3 RAW == Stage-3 HEX (" + str(al_len(b_raw)) + " B, exact byte-for-byte!), ldd=static, " + xat_objdump_note())
                                                    )
                                                    if (not al_truthy(xat_stat_exists(bij_lp)))
                                                    else al_or(
                                                        xat_compile_elf(comp, "xa-compile-air-m4b-elf-packed", bij_lp, bij_bin, "Phase2 bijection compile"),
                                                        lambda: xat_bind_ok(
                                                            okb(outb, errb),
                                                            xat_exec_check(
                                                                [bij_bin, "--call", "el-roundtrip-file", "--arg", all_path, "--raw"],
                                                                "",
                                                                "Phase2 el-roundtrip-file"
                                                            ),
                                                            (
                                                                lambda bt:
                                                                    (
                                                                        ("Phase 2 bijection failed: " + bt)
                                                                        if (not (al_truthy(xat_startswith(bt, "OK ")) and
                                                                            al_truthy(xat_contains(bt, "parens=0")) and
                                                                            al_truthy(xat_contains(bt, "exact=true"))))
                                                                        else xat_pass(
                                                                            t0,
                                                                            "Phase 2",
                                                                            ("Stage-2 == Stage-3 RAW == Stage-3 HEX (" + str(al_len(b_raw)) + " B, exact byte-for-byte!), ldd=static, " + xat_objdump_note() + ", " + "bijection=" + bt)
                                                                        )
                                                                    )
                                                            )(xat_trim(outb))
                                                        )
                                                    )
                                                )
                                        )(xat_path_join(parent_dir, "en_lisp_bijection.aln"), xat_path_join(td, "el_bij_elf"))
                                    )))
                            )(read_file(s3_hex))
                    )(read_file(s3_raw))
            )(read_file(comp))
        )
    )

# Unescape a JSON string literal (`\n`, `\t`, `\r`, `\"`, `\\`) up to its closing quote.
def xat_json_unesc_loop(s, idx, n, acc):
    if (idx >= n):
        return string_join(reverse(acc), "")
    else:
        cc = al_at(s, idx)
        if al_num_eq(cc, 34):
            return string_join(reverse(acc), "")
        elif (al_num_eq(cc, 92) and (al_wrap((idx + 1)) < n)):
            nc = al_at(s, al_wrap((idx + 1)))
            rep = ("\n" if al_num_eq(nc, 110) else ("\t" if al_num_eq(nc, 116) else ("\r" if al_num_eq(nc, 114) else ("\"" if al_num_eq(nc, 34) else ("\\" if al_num_eq(nc, 92) else al_sub(s, al_wrap((idx + 1)), al_wrap((idx + 2))))))))
            return xat_json_unesc_loop(s, al_wrap((idx + 2)), n, cons(rep, acc))
        else:
            return xat_json_unesc_loop(s, al_wrap((idx + 1)), n, cons(al_sub(s, idx, al_wrap((idx + 1))), acc))

# Extract the `H2_stroop_rpn_cipher` prose payload from `hard_cases.json` for the cipher_lang workload.
# !caps: !fs-ro
def xat_extract_h2_prose(json_path):
    raw = read_file(json_path)
    p_id = string_find(raw, "H2_stroop_rpn_cipher", 0)
    if (p_id < 0):
        return None
    else:
        p_pr = string_find(raw, "\"prose\"", p_id)
        if (p_pr < 0):
            return None
        else:
            p_col = string_find(raw, ":", al_wrap((p_pr + 7)))
            if (p_col < 0):
                return None
            else:
                p_q = string_find(raw, "\"", al_wrap((p_col + 1)))
                if (p_q < 0):
                    return None
                else:
                    return xat_json_unesc_loop(raw, al_wrap((p_q + 1)), al_len(raw), None)

# Phase 3: verify W^X `--jit-aln` parity under 64KB GC (plus `self_hosted_v2` and `cipher_lang` AOT==JIT when present).
# !caps: (!io !fs !exec)
def xat_run_phase3(cfg, td, parity_exp):
    t0 = sys_time_ns()
    dir = cfg.get("dir")
    parent_dir = xat_dirname(dir)
    comp = cfg.get("compiler")
    v2_lp = xat_path_join(parent_dir, "self_hosted_v2.aln")
    comp_en = xat_path_join(parent_dir, "composer.en")
    if (not (al_truthy(xat_stat_exists(v2_lp)) and al_truthy(xat_stat_exists(comp_en)))):
        par_lp = xat_path_join(td, "parity.aln")
        return xat_bind_ok(
            ok_pj(out_pj, err_pj),
            xat_exec_check(
                [comp, "--gc-size", "65536", "--gc-stats", "--jit-aln", par_lp, "--call", "run-all-parity"],
                "",
                "Phase3 JIT parity 64KB"
            ),
            ("Phase 3 W^X JIT parity 64KB != Phase 1 AOT!" if (not al_equal(xat_rstrip_nl(out_pj), parity_exp)) else ("Phase 3 W^X JIT parity missing GC_COLLECTIONS" if (not al_truthy(xat_contains(err_pj, "GC_COLLECTIONS="))) else xat_pass(t0, "Phase 3", "W^X JIT parity(64KB GC)==EXACT (standalone Alien mode)")))
        )
    else:
        v2_bin = xat_path_join(td, "v2_elf")
        return al_or(
            xat_compile_elf(comp, "xa-compile-air-m4b-elf-packed", v2_lp, v2_bin, "Phase3 v2 compile"),
            lambda: xat_bind_ok(
                ok_va(out_va, err_va),
                xat_exec_check(
                    [v2_bin, "--call", "parse-english", "--file-arg", comp_en, "--format-program"],
                    "",
                    "Phase3 v2 AOT"
                ),
                xat_bind_ok(
                    ok_vj(out_vj, err_vj),
                    xat_exec_check(
                        [comp, "--jit-aln", v2_lp, "--call", "parse-english", "--file-arg", comp_en, "--format-program"],
                        "",
                        "Phase3 v2 JIT"
                    ),
                    (("Phase 3 self_hosted_v2 AOT!=JIT (" + str(al_len(out_va)) + " vs " + str(al_len(out_vj)) + ")") if ((al_len(out_va) < 1000) or (not al_equal(out_va, out_vj))) else (
                        lambda cl_lp:
                            (
                                lambda cl_bin:
                                    (
                                        lambda hc_json:
                                            (
                                                lambda h2_prose:
                                                    (
                                                        lambda h2_file:
                                                            (
                                                                "Phase 3 failed to extract H2_stroop_rpn_cipher prose from hard_cases.json"
                                                                if (h2_prose is None)
                                                                else (write_file(h2_file, h2_prose), al_or(
                                                                    xat_compile_elf(comp, "xa-compile-air-m4b-elf-packed", cl_lp, cl_bin, "Phase3 cipher_lang compile"),
                                                                    lambda: xat_bind_ok(
                                                                        ok_ca(out_ca, err_ca),
                                                                        xat_exec_check(
                                                                            [cl_bin, "--call", "cl-solve-story", "--file-arg", h2_file],
                                                                            "",
                                                                            "Phase3 cipher_lang AOT"
                                                                        ),
                                                                        xat_bind_ok(
                                                                            ok_cj(out_cj, err_cj),
                                                                            xat_exec_check(
                                                                                [comp, "--jit-aln", cl_lp, "--call", "cl-solve-story", "--file-arg", h2_file],
                                                                                "",
                                                                                "Phase3 cipher_lang JIT"
                                                                            ),
                                                                            ("Phase 3 cipher_lang AOT != W^X JIT!" if (not al_equal(out_ca, out_cj)) else (("Phase 3 cipher_lang H2 missing 760/1350: " + xat_trunc(out_ca, 200)) if ((not al_truthy(xat_contains(out_ca, "760"))) or (not al_truthy(xat_contains(out_ca, "1350")))) else (
                                                                                lambda par_lp:
                                                                                    xat_bind_ok(
                                                                                        ok_pj(out_pj, err_pj),
                                                                                        xat_exec_check(
                                                                                            [comp, "--gc-size", "65536", "--gc-stats", "--jit-aln", par_lp, "--call", "run-all-parity"],
                                                                                            "",
                                                                                            "Phase3 JIT parity 64KB"
                                                                                        ),
                                                                                        ("Phase 3 W^X JIT parity 64KB != Phase 1 AOT!" if (not al_equal(xat_rstrip_nl(out_pj), parity_exp)) else ("Phase 3 W^X JIT parity missing GC_COLLECTIONS" if (not al_truthy(xat_contains(err_pj, "GC_COLLECTIONS="))) else xat_pass(
                                                                                            t0,
                                                                                            "Phase 3",
                                                                                            ("self_hosted_v2(composer.en) AOT==JIT (" + str(al_len(out_va)) + " B), " + "cipher_lang(H2) AOT==JIT (760/1350), " + "W^X JIT parity(64KB GC)==EXACT")
                                                                                        )))
                                                                                    )
                                                                            )(xat_path_join(td, "parity.aln"))))
                                                                        )
                                                                    )
                                                                ))[-1]
                                                            )
                                                    )(xat_path_join(td, "h2_story.en"))
                                            )((xat_extract_h2_prose(hc_json) if al_truthy(xat_stat_exists(hc_json)) else None))
                                    )(xat_path_join(
                                            xat_path_join(xat_path_join(parent_dir, "llm_mysteries"), "hard_tier"),
                                            "hard_cases.json"
                                        ))
                            )(xat_path_join(td, "cipher_elf"))
                    )(xat_path_join(parent_dir, "cipher_lang.aln")))
                )
            )
        )

# Return the Phase 4 codegen workload testing 130-arg calls, 61-bit fixnum overflow, shadowed inlining, and 65-byte qword string equality.
def xat_p3_codegen_src():
    args130 = xat_gen_prefixed_loop("a", 0, 130, None)
    vals130 = xat_gen_range_loop(1, 130, None)
    return string_join(
        [
            "(defun inl-cmp (x) (and (>= x 10) (<= x 20)))",
            "(defun inl-add1 (x) (+ x 1))",
            ("(defun sum130 (" + args130 + ") (+ a0 a69 a70 a110 a129))"),
            "(defun test-p3-codegen ()",
            "  (let* ((a 1152921504606846975)",
            "         (b (- 0 1152921504606846976))",
            "         (ov1 (+ a 1)) (ov2 (- b 1)) (ov3 (* a 2)) (ov4 (* a a))",
            "         (c (char-code \"A\")) (l (string-length \"hello world 1234567890\"))",
            "         (sh1 (let ((x 15)) (let ((x ov1)) (list (> x 10) (< x 20) (inl-cmp x) (+ x 1) (* x 2) (/ x 3) (mod x 3)))))",
            "         (sh2 (let* ((x 15) (x ov1)) (list (> x 10) (= x ov1) (+ x 0) (* x 1))))",
            "         (sh3 (list (inl-cmp 15) (inl-cmp 5) (inl-cmp ov1) (inl-add1 a) (inl-add1 41)))",
            "         (s65 \"0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdefX\")",
            "         (s65b (string-append \"0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef\" \"X\"))",
            "         (s65d (string-append \"0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef\" \"Y\"))",
            ("         (r130 (sum130 " + vals130 + ")))"),
            "    (list ov1 ov2 ov3 ov4 (/ l 3) (mod l 3) (/ c 4) (mod c 4) sh1 sh2 sh3 (equal s65 s65b) (equal s65 s65d) r130)))"
        ],
        "\n"
    )

# Return the Phase 4 GC workload testing 2-generation write barriers, >6MB direct-tenured strings, and 30k weak-symbol sweeping.
def xat_p3_gc_src():
    return string_join(
        [
            "(defun make-junk (n acc) (if (<= n 0) acc (make-junk (- n 1) (cons n acc))))",
            "(defun test-wb-loop (i n prev getter ok)",
            "  (if (>= i n)",
            "    (list ok (car prev) (cadr prev))",
            "    (let* ((fresh (list i (string-append \"v-\" (number-to-string i))))",
            "           (chk (funcall getter)))",
            "      (make-junk 60 nil)",
            "      (let ((ok1 (and ok (and (= (car chk) 0) (equal (cadr chk) \"init\")))))",
            "        (test-wb-loop (+ i 1) n fresh getter ok1)))))",
            "(defun test-wb ()",
            "  (let* ((box (list 0 \"init\"))",
            "         (getter (lambda () box)))",
            "    (make-junk 4000 nil)",
            "    (test-wb-loop 0 1500 box getter t)))",
            "(defun test-large-loop (i s)",
            "  (if (< i 20) (test-large-loop (+ i 1) (string-append s s)) s))",
            "(defun test-large ()",
            "  (let ((s (test-large-loop 0 \"abcdef\")))",
            "    (list (string-length s) (substring s 0 6) (substring s 6291450 6291456))))",
            "(defun test-weak-live (i n acc)",
            "  (if (< i n)",
            "    (test-weak-live (+ i 1) n (cons (string-to-symbol (string-append \"LIVE-SYM-\" (number-to-string i))) acc))",
            "    acc))",
            "(defun test-weak-churn (j n)",
            "  (if (< j n)",
            "    (progn (string-to-symbol (string-append \"ephemeral-sym-\" (number-to-string j))) (test-weak-churn (+ j 1) n))",
            "    nil))",
            "(defun test-weak-chk (cur k ok)",
            "  (if (pairp cur)",
            "    (let* ((sym (car cur))",
            "           (again (string-to-symbol (string-append \"LIVE-SYM-\" (number-to-string k))))",
            "           (ok1 (and ok (and (symbolp sym) (and (eq sym again) (equal (symbol-to-string sym) (string-append \"live-sym-\" (number-to-string k))))))))",
            "      (test-weak-chk (cdr cur) (- k 1) ok1))",
            "    ok))",
            "(defun test-weak ()",
            "  (let ((live (test-weak-live 0 10 nil)))",
            "    (test-weak-churn 0 30000)",
            "    (let ((ok (test-weak-chk live 9 t)))",
            "      (list ok (eq (string-to-symbol \"ephemeral-sym-7\") (string-to-symbol \"EPHEMERAL-SYM-7\")) (eq 'imm (string-to-symbol \"IMM\"))))))"
        ],
        "\n"
    )

# Return the Phase 4 backtrace fixture producing multi-frame `error` and runtime `car` fatal traps.
def xat_p3_bt_src():
    return string_join(
        [
            "(defun bt-boom (x) (let ((y (+ x 1))) (error \"kaboom\" y)))",
            "(defun bt-inner (a b c d) (cons a (bt-boom (+ b c d))))",
            "(defun bt-middle (a b c d) (cons a (bt-inner a b c d)))",
            "(defun bt-outer (x) (car (bt-middle 0 x 0 0)))",
            "(defun bt-badcar (x) (cons 1 (car x)))"
        ],
        "\n"
    )

# Phase 4 part 1: compile and verify the 130-arg / 61-bit overflow / qword-eq codegen fixture against expected output and oracle.
# !caps: (!fs !exec)
def xat_run_phase4_part1(comp, eval_bin, td):
    cg_lp = xat_put_file(td, "p3_codegen.aln", xat_p3_codegen_src())
    cg_bin = xat_path_join(td, "p3_codegen_elf")
    exp_cg = "(1152921504606846976 -1152921504606846977 2305843009213693950 1329227995784915870597964051066650625 7 1 16 1 (t nil nil 1152921504606846977 2305843009213693952 384307168202282325 1) (t t 1152921504606846976 1152921504606846976) (t nil nil 1152921504606846976 42) t nil 383)"
    return al_or(
        xat_compile_elf(comp, "xa-compile-air-m4b-elf-packed", cg_lp, cg_bin, "Phase4 p3_codegen"),
        lambda: xat_bind_ok(
            ok(out, err),
            xat_exec_check([cg_bin, "--call", "test-p3-codegen"], "", "Phase4 test-p3-codegen"),
            (
                lambda got:
                    (
                        ("Phase4 p3_codegen mismatch:\n  GOT=" + got + "\n  EXP=" + exp_cg)
                        if (not al_equal(got, exp_cg))
                        else xat_oracle_check(eval_bin, cg_lp, "test-p3-codegen", "()", got, "Phase4 p3_codegen")
                    )
            )(xat_trim(out))
        )
    )

# Phase 4 part 2: verify 2-gen write barriers, 6MB tenured strings, and >=25k swept weak symbols under 64KB GC.
# !caps: (!fs !exec)
def xat_run_phase4_part2(comp, td):
    gc_lp = xat_put_file(td, "p3_gc.aln", xat_p3_gc_src())
    gc_bin = xat_path_join(td, "p3_gc_elf")
    return al_or(
        xat_compile_elf(comp, "xa-compile-air-m4b-elf-packed", gc_lp, gc_bin, "Phase4 p3_gc"),
        lambda: (
            lambda ok1, out1, err1:
                (
                    ("Phase4 test-wb failed: " + out1)
                    if ((ok1 is None) or (not al_equal(xat_trim(out1), "(t 1499 \"v-1499\")")))
                    else (
                        lambda ok2, out2, err2:
                            (
                                ("Phase4 test-large failed: " + out2)
                                if ((ok2 is None) or (not al_equal(xat_trim(out2), "(6291456 \"abcdef\" \"abcdef\")")))
                                else (
                                    lambda ok3, out3, err3:
                                        (
                                            ("Phase4 test-weak failed: " + out3)
                                            if ((ok3 is None) or (not al_equal(xat_trim(out3), "(t t t)")))
                                            else (
                                                lambda swept:
                                                    (("Phase4 WEAK_SWEPT too small: " + str(swept)) if (swept < 25000) else None)
                                            )(xat_extract_int_after(err3, "WEAK_SWEPT="))
                                        )
                                )(*(xat_exec_check(
                                        [gc_bin, "--call", "test-weak", "--gc-size", "65536", "--gc-stats"],
                                        "",
                                        "Phase4 test-weak"
                                    )))
                            )
                    )(*(xat_exec_check([gc_bin, "--call", "test-large", "--gc-size", "65536"], "", "Phase4 test-large")))
                )
        )(*(xat_exec_check(
                [gc_bin, "--call", "test-wb", "--gc-size", "65536", "--gc-stats"],
                "",
                "Phase4 test-wb"
            )))
    )

# Phase 4 part 3: verify full symbolic stack backtraces on both AOT, W^X JIT, and `rt_fatal` bad-car errors.
# !caps: (!fs !exec)
def xat_run_phase4_part3(comp, td):
    bt_lp = xat_put_file(td, "p3_bt.aln", xat_p3_bt_src())
    bt_bin = xat_path_join(td, "p3_bt_elf")
    req = [
        "LispError: kaboom 42",
        "Backtrace:",
        "  at bt-boom",
        "  at bt-inner",
        "  at bt-middle",
        "  at bt-outer"
    ]
    return al_or(
        xat_compile_elf(comp, "xa-compile-air-m4b-elf-packed", bt_lp, bt_bin, "Phase4 p3_bt"),
        lambda: (
            lambda r_aot:
                (
                    lambda r_jit:
                        (
                            lambda r_bad:
                                (
                                    ("Phase4 AOT bt expected rc=1 got " + str(head(r_aot)))
                                    if (not al_num_eq(head(r_aot), 1))
                                    else (
                                        lambda ea:
                                            (("Phase4 AOT bt: " + ea) if (not (ea is None)) else (("Phase4 JIT bt expected rc=1 got " + str(head(r_jit))) if (not al_num_eq(head(r_jit), 1)) else (
                                                lambda ej:
                                                    (("Phase4 JIT bt: " + ej) if (not (ej is None)) else (("Phase4 rt_fatal badcar mismatch: " + nth(2, r_bad)) if (not (al_num_eq(head(r_bad), 1) and
                                                        al_truthy(xat_contains(nth(2, r_bad), "Expected pair")) and
                                                        al_truthy(xat_contains(nth(2, r_bad), "  at bt-badcar")))) else None))
                                            )(xat_check_all_tokens(nth(2, r_jit), req))))
                                    )(xat_check_all_tokens(nth(2, r_aot), req))
                                )
                        )(sys_exec([bt_bin, "--call", "bt-badcar", "--int-arg", "42"], ""))
                )(sys_exec([comp, "--jit-aln", bt_lp, "--call", "bt-outer", "--int-arg", "41"], ""))
        )(sys_exec([bt_bin, "--call", "bt-outer", "--int-arg", "41"], ""))
    )

# Phase 4 part 4: verify multi-file `--aln-manifest` compilation, wire-compatible `--repl-*` turns, and `--script-file` mode.
# !caps: (!fs !exec)
def xat_run_phase4_part4(comp, td):
    m1 = xat_put_file(
        td,
        "m1.aln",
        "(defun d-init () (cons 0 \"boot\"))\n(defun d-step (cmd st) (let ((n (+ (car st) 1))) (cons n (string-append \"t\" (number-to-string n) \":\" cmd))))\n"
    )
    m2 = xat_put_file(td, "m2.aln", "(defun d-reply (st) (cdr st))\n")
    man = xat_put_file(td, "manifest.txt", ("# manifest\n" + m1 + "\n\n" + m2 + "\n"))
    repl_bin = xat_path_join(td, "p3_repl_elf")
    sf = xat_path_join(td, "script.txt")
    return xat_bind_ok(
        okc(outc, errc),
        xat_exec_check(
            [comp, "--call", "xa-compile-air-m4b-elf-packed", "--aln-manifest", man, "--out-elf", repl_bin],
            "",
            "Phase4 manifest compile"
        ),
        (
            lambda repl_in, repl_exp:
                xat_bind_ok(
                    okr(outr, errr),
                    xat_exec_check(
                        [
                            repl_bin,
                            "--repl-init",
                            "d-init",
                            "--repl-step",
                            "d-step",
                            "--repl-reply",
                            "d-reply",
                            "--turn-sep",
                            "===ENDTURN===",
                            "--gc-size",
                            "65536",
                            "--gc-stats"
                        ],
                        repl_in,
                        "Phase4 --repl-*"
                    ),
                    (("Phase4 --repl-* output mismatch:\nGOT=" + outr + "\nEXP=" + repl_exp) if (not al_equal(outr, repl_exp)) else (write_file(sf, "# skip\nalpha\nexit\nbeta\n"), xat_bind_ok(
                        oks(outs, errs),
                        xat_exec_check(
                            [
                                repl_bin,
                                "--repl-init",
                                "d-init",
                                "--repl-step",
                                "d-step",
                                "--repl-reply",
                                "d-reply",
                                "--script-file",
                                sf,
                                "--raw"
                            ],
                            "",
                            "Phase4 --script-file"
                        ),
                        (("Phase4 --script-file mismatch: " + outs) if (not al_equal(outs, "t1:alpha\n")) else None)
                    ))[-1])
                )
        )("hello\n===ENDTURN===\nline1\nline2\n===ENDTURN===\ndone\n===ENDTURN===\nQUIT\n===ENDTURN===\n", "===TURN 1===\nt1:hello\n===END_TURN 1===\n===TURN 2===\nt2:line1\nline2\n===END_TURN 2===\n===TURN 3===\nt3:done\n===END_TURN 3===\n")
    )

# Phase 4 part 5 -- runtime guards: stack overflow -> LispError, CLI flag validation,
# read-file/mmap-file on non-regular files, valid-UTF-8 --trace JSON.
# Return the Phase 4 part 5 fixture covering stack overflows (main/actor/pool/codec), non-regular file I/O, and UTF-8 `--trace` bytes.
def xat_p4g_src():
    return string_join(
        [
            "(def so-deep (n) (if (= n 0) 0 (+ 1 (so-deep (- n 1)))))",
            "(def so-ok () (so-deep 1000))",
            "(def so-run () (so-deep 100000000))",
            "(def so-worker (parent) !actors (send parent (so-deep 100000000)))",
            "(def so-actor () !actors (let ((p (spawn so-worker (list (self))))) (progn (monitor p) (recv-timeout 30000))))",
            "(def so-mk (n acc) (if (= n 0) acc (so-mk (- n 1) (list acc))))",
            "(def so-send () !actors (progn (send (self) (so-mk 3000000 nil)) 1))",
            "(def so-pool () !actors (pmap (lambda (i) (so-deep 100000000)) (list 1 2)))",
            "(def rf-len (p) !fs-ro (len (read-file p)))",
            "(def mm-len (p) !fs-ro (len (mmap-file p)))",
            "(def rf-proc (p) !fs-ro (if (> (len (read-file p)) 100) \"proc-ok\" \"proc-bad\"))",
            "(def mm-proc (p) !fs-ro (if (> (len (mmap-file p)) 100) \"proc-ok\" \"proc-bad\"))",
            "(def tr-id (s) s)",
            "(def tr-cases ()",
            "  (list (tr-id (bytes-u32 1118421825)) (tr-id (bytes-u32 1111589602)) (tr-id (bytes-u32 1111589056))",
            "        (tr-id (bytes-u32 1098948845)) (tr-id (bytes-u32 1128415733)) (tr-id (bytes-u32 1128415743))",
            "        (tr-id (bytes-u32 1101824738)) (tr-id (bytes-u32 1128415489)) (tr-id (bytes-u32 2157486064))))"
        ],
        "\n"
    )

# Execute a Phase 4 guard command under a 300s timeout and assert exact exit code plus required output tokens.
# !caps: !exec
def xat_p4g_run(argv, stdin_str, want_rc, toks, label):
    res = sys_exec(
        append(
            [
                "/bin/sh",
                "-c",
                "if [ -x /usr/bin/timeout ]; then exec /usr/bin/timeout 300 \"$@\"; else exec \"$@\"; fi",
                "sh"
            ],
            argv
        ),
        stdin_str
    )
    rc = head(res)
    out = head(tail(res))
    err = nth(2, res)
    if (not al_num_eq(rc, want_rc)):
        return (label + " expected rc=" + str(want_rc) + " got " + str(rc) + " stdout=" + xat_trunc(out, 120) + " stderr=" + xat_trunc(err, 200))
    else:
        miss = xat_check_all_tokens((out + err), toks)
        if (miss is None):
            return None
        else:
            return (label + " " + miss + " in: " + xat_trunc((out + err), 240))

# Verify stack overflow cleanly raises `LispError: Stack overflow` across -O1, -O2, GC64K, JIT, actors and pool workers, and
# that the message codec rejects a 3M-deep message cleanly (rc 1, `Unserializable message value`: 256-level depth cap).
# !caps: !exec
def xat_p4g_stack(comp, bin1, bin2, lp):
    return xat_first_err(
        [
            xat_p4g_run([bin1, "--call", "so-ok"], "", 0, ["1000"], "Phase4 stack ok"),
            xat_p4g_run([bin1, "--call", "so-run"], "", 1, ["LispError: Stack overflow", "Backtrace:", "  at so-deep"], "Phase4 stack overflow -O1"),
            xat_p4g_run([bin2, "--call", "so-run"], "", 1, ["LispError: Stack overflow", "  at so-deep"], "Phase4 stack overflow -O2"),
            xat_p4g_run([bin1, "--gc-size", "65536", "--call", "so-run"], "", 1, ["LispError: Stack overflow"], "Phase4 stack overflow GC64K"),
            xat_p4g_run([comp, "--jit-aln", lp, "--call", "so-run"], "", 1, ["LispError: Stack overflow", "  at so-deep"], "Phase4 stack overflow JIT"),
            xat_p4g_run([bin1, "--call", "so-actor"], "", 0, ["down"], "Phase4 stack overflow actor thread (actor dies alone, monitor gets down)"),
            xat_p4g_run([bin1, "--call", "so-pool"], "", 1, ["LispError: Stack overflow"], "Phase4 stack overflow pool thread"),
            xat_p4g_run([bin1, "--call", "so-send"], "", 1, ["LispError: Unserializable message value"], "Phase4 deep message codec"),
            xat_p4g_run([comp, "--jit-aln", lp, "--call", "so-send"], "", 1, ["LispError: Unserializable message value"], "Phase4 deep message codec JIT")
        ]
    )

# Verify runtime CLI flag validation (`--gc-size`, `--bench`, `--call`, `--args`, `--`, unknown/overflow values).
# !caps: !exec
def xat_p4g_flags(bin):
    return xat_first_err(
        [
            xat_p4g_run([bin, "--call", "so-ok", "--gc-size", "65536"], "", 0, ["1000"], "Phase4 flags --gc-size 65536"),
            xat_p4g_run([bin, "--gc-size", "0", "--call", "so-ok"], "", 0, ["1000"], "Phase4 flags --gc-size 0"),
            xat_p4g_run([bin, "--call", "so-ok", "--bench", "2"], "", 0, ["BENCH_MS"], "Phase4 flags --bench 2"),
            xat_p4g_run([bin, "--call", "so-ok", "--", "--bogus", "x"], "", 0, ["1000"], "Phase4 flags user args after --"),
            xat_p4g_run([bin, "--call", "so-ok", "--gc-size", "abc"], "", 2, ["invalid value 'abc' for '--gc-size'"], "Phase4 flags --gc-size abc"),
            xat_p4g_run([bin, "--call", "so-ok", "--gc-size", "-1"], "", 2, ["invalid value '-1'"], "Phase4 flags --gc-size -1"),
            xat_p4g_run([bin, "--call", "so-ok", "--gc-size", "1e9"], "", 2, ["invalid value '1e9'"], "Phase4 flags --gc-size 1e9"),
            xat_p4g_run([bin, "--call", "so-ok", "--gc-size", ""], "", 2, ["invalid value ''"], "Phase4 flags --gc-size empty"),
            xat_p4g_run([bin, "--call", "so-ok", "--gc-size", "99999999999999999999"], "", 2, ["invalid value"], "Phase4 flags --gc-size overflow"),
            xat_p4g_run([bin, "--gc-size", "18446744073709551615", "--call", "so-ok", "--", "x"], "", 2, ["invalid value"], "Phase4 flags --gc-size u64max no wrap"),
            xat_p4g_run([bin, "--gc-size", "9999999999999999999", "--call", "so-ok"], "", 2, ["invalid value"], "Phase4 flags --gc-size 19-digit no mmap crash"),
            xat_p4g_run([bin, "--call", "so-ok", "--gc-size"], "", 2, ["missing value for '--gc-size'"], "Phase4 flags --gc-size missing"),
            xat_p4g_run([bin, "--call", "so-ok", "--bench", "x"], "", 2, ["invalid value 'x' for '--bench'"], "Phase4 flags --bench bad"),
            xat_p4g_run([bin, "--call", "so-ok", "--bench"], "", 2, ["missing value for '--bench'"], "Phase4 flags --bench missing"),
            xat_p4g_run([bin, "--call"], "", 2, ["missing value for '--call'"], "Phase4 flags --call missing"),
            xat_p4g_run([bin, "--call", "so-ok", "--args"], "", 2, ["missing value for '--args'"], "Phase4 flags --args missing"),
            xat_p4g_run([bin, "--call", "so-ok", "--bogus"], "", 2, ["unknown option '--bogus'", "usage:"], "Phase4 flags unknown option"),
            xat_p4g_run([bin, "--call", "so-ok", "stray"], "", 2, ["unknown option 'stray'"], "Phase4 flags stray argument")
        ]
    )

# Verify `read-file` and `mmap-file` behavior on regular files, pipes, `/proc/self/status`, `/dev/zero`, and directories.
# !caps: (!fs !exec)
def xat_p4g_files(bin, td):
    reg = xat_put_file(td, "p4g_reg.txt", "hello")
    emp = xat_put_file(td, "p4g_empty.txt", "")
    return xat_first_err(
        [
            xat_p4g_run([bin, "--call", "rf-len", "--args", ("(\"" + reg + "\")")], "", 0, ["5"], "Phase4 read-file regular"),
            xat_p4g_run([bin, "--call", "rf-len", "--args", ("(\"" + emp + "\")")], "", 0, ["0"], "Phase4 read-file empty regular"),
            xat_p4g_run([bin, "--call", "rf-len", "--args", "(\"/dev/stdin\")"], "hello\nworld", 0, ["11"], "Phase4 read-file pipe /dev/stdin"),
            xat_p4g_run([bin, "--call", "rf-len", "--args", "(\"/dev/stdin\")"], "", 0, ["0"], "Phase4 read-file empty pipe"),
            xat_p4g_run([bin, "--call", "rf-proc", "--args", "(\"/proc/self/status\")"], "", 0, ["proc-ok"], "Phase4 read-file /proc size 0"),
            xat_p4g_run([bin, "--call", "rf-len", "--args", "(\"/dev/zero\")"], "", 1, ["67108864-byte limit"], "Phase4 read-file /dev/zero capped"),
            xat_p4g_run([bin, "--call", "rf-len", "--args", ("(\"" + td + "\")")], "", 1, ["File I/O error"], "Phase4 read-file directory"),
            xat_p4g_run([bin, "--call", "mm-len", "--args", ("(\"" + reg + "\")")], "", 0, ["5"], "Phase4 mmap-file regular"),
            xat_p4g_run([bin, "--call", "mm-len", "--args", ("(\"" + emp + "\")")], "", 0, ["0"], "Phase4 mmap-file empty regular"),
            xat_p4g_run([bin, "--call", "mm-proc", "--args", "(\"/proc/self/status\")"], "", 0, ["proc-ok"], "Phase4 mmap-file /proc falls back to read"),
            xat_p4g_run([bin, "--call", "mm-len", "--args", "(\"/dev/zero\")"], "", 1, ["mmap-file: not a regular file"], "Phase4 mmap-file /dev/zero rejected"),
            xat_p4g_run([bin, "--call", "mm-len", "--args", "(\"/dev/stdin\")"], "abc", 1, ["mmap-file: not a regular file"], "Phase4 mmap-file pipe rejected"),
            xat_p4g_run([bin, "--call", "mm-len", "--args", ("(\"" + td + "\")")], "", 1, ["mmap-file: not a regular file"], "Phase4 mmap-file directory rejected")
        ]
    )

# Verify `--trace` JSON escapes invalid UTF-8 bytes in values and function names and composes with `(export)` and `--shake`.
# !caps: (!fs !exec)
def xat_p4g_trace(cli_bin, comp, lp, td):
    exp_p = xat_put_file(td, "p4g_tr_exp.aln", "(export tr-exp)\n(def tr-exp (x) (+ x 1))\n")
    fn_p = xat_path_join(td, "p4g_tr_fn.aln")
    bad_fn = ("f" + al_sub(bytes_u32(255), 0, 1))
    _w2 = write_file(fn_p, ("(def " + bad_fn + " () 7)\n(def tr-run () (" + bad_fn + "))\n"))
    res = sys_exec([cli_bin, "--compiler", comp, "--file", lp, "--trace", "tr-id", "--run", "tr-cases"], "")
    err = nth(2, res)
    if (not al_num_eq(head(res), 0)):
        return ("Phase4 --trace JSON run failed rc=" + str(head(res)) + " " + xat_trunc(err, 200))
    else:
        miss = xat_check_all_tokens(
            err,
            [
                "TRACE {\"fn\":\"tr-id\"",
                "\\u00e2\\u0082AB",
                "\\u00c0\\u0080AB",
                "\\u00ed\\u00a0\\u0080A",
                "\\u00f5ABC",
                "\\u00ffABC",
                "\\u0001ABC",
                bytes_u32(1118421825),
                bytes_u32(1101824738),
                bytes_u32(2157486064)
            ]
        )
        if (not (miss is None)):
            return ("Phase4 --trace JSON " + miss + " in: " + xat_trunc(err, 300))
        elif (al_truthy(xat_contains(err, bytes_u32(1128415743))) or
            al_truthy(xat_contains(err, bytes_u32(1111589602))) or
            al_truthy(xat_contains(err, bytes_u32(1111589056))) or
            al_truthy(xat_contains(err, bytes_u32(1098948845))) or
            al_truthy(xat_contains(err, bytes_u32(1128415733)))):
            return "Phase4 --trace JSON leaked raw invalid UTF-8 bytes"
        else:
            return xat_first_err(
                [
                    xat_p4g_run([
                        cli_bin,
                        "--compiler",
                        comp,
                        "--file",
                        exp_p,
                        "--trace",
                        "tr-exp",
                        "--run",
                        "tr-exp",
                        "--args",
                        "(41)"
                    ], "", 0, ["42", "TRACE {\"fn\":\"tr-exp\""], "Phase4 --trace + (export)"),
                    xat_p4g_run([
                        cli_bin,
                        "--compiler",
                        comp,
                        "--file",
                        exp_p,
                        "--shake",
                        "--trace",
                        "tr-exp",
                        "--run",
                        "tr-exp",
                        "--args",
                        "(41)"
                    ], "", 0, ["42", "TRACE {\"fn\":\"tr-exp\""], "Phase4 --trace + --shake"),
                    (
                        lambda rfn:
                            (("Phase4 --trace invalid-UTF8 fn name failed rc=" + str(head(rfn)) + " " + xat_trunc(nth(2, rfn), 200)) if (not al_num_eq(head(rfn), 0)) else (("Phase4 --trace invalid-UTF8 fn name leaked raw bytes: " + xat_trunc(nth(2, rfn), 200)) if ((not al_truthy(xat_contains(nth(2, rfn), "TRACE {\"fn\":\"f\\u00ff\""))) or
                                al_truthy(xat_contains(nth(2, rfn), bad_fn))) else None))
                    )(sys_exec([cli_bin, "--compiler", comp, "--file", fn_p, "--trace", "*", "--run", "tr-run"], ""))
                ]
            )

# Phase 4 part 5: compile the runtime-guards fixture at -O1/-O2 and run stack, flag, file-I/O, and trace-JSON checks.
# !caps: (!fs !exec)
def xat_run_phase4_part5(cli_bin, comp, td):
    lp = xat_put_file(td, "p4g_guards.aln", xat_p4g_src())
    b1 = xat_path_join(td, "p4g_o1")
    b2 = xat_path_join(td, "p4g_o2")
    return al_or(
        xat_compile_elf(comp, "xa-compile-air-m4b-elf-packed", lp, b1, "Phase4 guards -O1"),
        lambda: al_or(
            xat_compile_elf(comp, "xa-compile-air-m4b-elf-o2", lp, b2, "Phase4 guards -O2"),
            lambda: xat_first_err(
                [
                    xat_p4g_stack(comp, b1, b2, lp),
                    xat_p4g_flags(b1),
                    xat_p4g_files(b1, td),
                    xat_p4g_trace(cli_bin, comp, lp, td)
                ]
            )
        )
    )

# Phase 4: run all 5 Pass-3 runtime, GC, backtrace, manifest/REPL, and runtime-guard verification parts.
# !caps: (!io !fs !exec)
def xat_run_phase4(cfg, td):
    t0 = sys_time_ns()
    comp = cfg.get("compiler")
    eval_bin = cfg.get("eval")
    return al_or(
        xat_first_err(
            [
                xat_run_phase4_part1(comp, eval_bin, td),
                xat_run_phase4_part2(comp, td),
                xat_run_phase4_part3(comp, td),
                xat_run_phase4_part4(comp, td),
                xat_run_phase4_part5(cfg.get("cli"), comp, td)
            ]
        ),
        lambda: xat_pass(
            t0,
            "Phase 4",
            ("Pass-3 130-arg+61b overflow+qword eq, 2-Gen WB+>6MB tenured+30k weak-sym, " + "real backtraces AOT+JIT+fatal, --aln-manifest & --repl-*, stack-overflow LispError, runtime flag validation, non-regular read-file/mmap-file, UTF-8-safe --trace OK")
        )
    )

# Return the Phase 5 pure-by-default dialect fixture exercising vectors, `values`/`mv-let`, `fx*`, `case`, HAMT maps, and byte ops.
def xat_p5_dialect_src(bytes_out):
    return string_join(
        [
            "(defun p5-vec (v)",
            "  (let* ((a #(10 20 30)) (b (vec 1 2 3 4)) (c (vec-set b 2 99)) (d (vec-set c -1 77))",
            "         (e '#(foo #(1 \"bar\") (x y))))",
            "    (list (vecp a) (vecp #()) (vecp '(1)) (vec-len a) (length b) (elt b 2)",
            "          (vec-ref a -1) (vec-ref b 2) (vec-ref c 2) (vec-ref d 3)",
            "          (equal a v) (equal b c) (format-sexp e) (format-sexp (list a #())))))",
            "(defun p5-ret2 (a b) (values (fx+ a b) (fx- a b)))",
            "(defun p5-ret8 (x) (values x (fx+ x 1) (fx+ x 2) (fx+ x 3) (fx+ x 4) (fx+ x 5) (fx+ x 6) (fx+ x 7)))",
            "(defun p5-mv-tco (n a b) (if (fx= n 0) (values a b (fx+ a b)) (p5-mv-tco (fx- n 1) b (fx+ a b))))",
            "(defun p5-mv-catch (k) (catch-return (progn (if (fx= k 1) (return-val (values 11 22 33)) nil) (values 44 55 66))))",
            "(defun p5-prod6-mv (a b c d e f) (values (fx+ a b) (fx+ c d) (fx+ e f) f))",
            "(defun p5-prod6-one (a b c d e f) (fx+ (fx+ a b) (fx+ (fx+ c d) (fx+ e (fx* f 100)))))",
            "(defun p5-prod8-mv (a b c d e f g h) (values (fx+ a f) (fx+ g h) f h))",
            "(defun p5-mv ()",
            "  (list",
            "    (mv-let (a b c) (p5-ret2 10 3) (list a b c))",
            "    (mv-let (a b) (values) (list a b))",
            "    (mv-let (a b) (let ((x (p5-ret2 10 3))) 99) (list a b))",
            "    (mv-let (v0 v1 v2 v3 v4 v5 v6 v7 v8) (p5-ret8 10) (list v0 v1 v2 v3 v4 v5 v6 v7 v8))",
            "    (mv-let (x y z) (p5-mv-tco 8 1 2) (list x y z))",
            "    (mv-let (x y z) (p5-mv-catch 1) (list x y z))",
            "    (mv-let (x y z) (p5-mv-catch 0) (list x y z))",
            "    (let ((f (lambda (u) (values (fx* u 2) (fx* u 3)))))",
            "      (mv-let (p q) (funcall f 7) (mv-let (r s) (apply f '(9)) (list p q r s))))",
            "    (mv-let (x y z w) (p5-prod6-mv 1 2 3 4 5 99) (list x y z w))",
            "    (mv-let (x y) (p5-prod6-one 1 2 3 4 5 7) (list x y))",
            "    (mv-let (p q r s) (p5-prod8-mv 10 20 30 40 50 60 70 80) (list p q r s))))",
            "(defun p5-fx (a b)",
            "  (list (fx+ a b) (fx- a b) (fx- a) (fx* a b) (fx/ a b) (fxmod a b)",
            "        (fxand a b) (fxor a b) (fxxor a b) (fxshl a 3) (fxshr a 2)",
            "        (fxshl a (fxand b 7)) (fxshr a (fxand b 7))",
            "        (if (fx< a b) 1 0) (if (fx<= a b) 1 0) (if (fx= a b) 1 0)",
            "        (funcall fx- a) (funcall fx- a b) (funcall fx/ a b) (funcall fxmod a b)))",
            "(defun p5-case-i (k) (case k ((-2 -1) \"neg\") (0 \"z\") (1 \"one\") (3 \"three\") (5 \"five\") (else \"other\")))",
            "(defun p5-case-s (s) (case s ((a b) 1) (\"hi\" 2) (t 9)))",
            "(defun p5-case () (list (p5-case-i -2) (p5-case-i 0) (p5-case-i 2) (p5-case-i 5) (p5-case-i \"x\") (p5-case-s 'b) (p5-case-s \"hi\") (p5-case-s 'z)))",
            "(defun p5-map-build (i n m) (if (fx>= i n) m (p5-map-build (fx+ i 1) n (map-put m (string-append \"k\" (number-to-string i)) (list i (fx* i i))))))",
            "(defun p5-map-build-rev (i m) (if (fx< i 0) m (p5-map-build-rev (fx- i 1) (map-put m (string-append \"k\" (number-to-string i)) (list i (fx* i i))))))",
            "(defun p5-map (n)",
            "  (let* ((m0 (make-map)) (m1 (p5-map-build 0 n m0)) (m1r (p5-map-build-rev (fx- n 1) m0))",
            "         (m2 (map-put (map-put (map-put (map-del m1 \"k0\") \"nil-v\" nil) #(1 2) 888) '(p q) 999))",
            "         (m3 (map-put m0 m1 \"nested-ok\")))",
            "    (list (mapp m0) (mapp '(1)) (map-len m0) (map-len m1) (map-len m2)",
            "          (equal m1 m1r) (equal m1 m2)",
            "          (map-has m1 \"k0\") (map-has m2 \"k0\") (map-has m2 \"nil-v\") (map-get m2 \"nil-v\")",
            "          (map-get m2 \"k1\") (map-get m2 #(1 2)) (map-get m2 '(p q)) (map-get m3 m1r)",
            "          (length (map-keys m2)) (format-sexp m0) (format-sexp m1))))",
            "(defun p5-bytes-str () !fs",
            "  (let* ((raw (bytes-concat (list (bytes-byte 65) \"bc\" (bytes-u32 0) (bytes-u64 287454020))))",
            "         (s (bytes-patch-u32 raw 3 1145258561)))",
            "    (list (string-length raw) (string-length s) (char-code-at raw 3) (char-code-at s 3)",
            "          (substring s 0 7) (char-code-at s 0) (char-code-at s -1)",
            "          (string-eq-at \"abcdefghijklmnop\" 0 \"abcdefghijkl\")",
            "          (string-find \"hello world\" \"world\" 0)",
            "          (string-find \"hello world\" \"zzz\" 0)",
            "          (string-join '(\"x\" \"yy\" \"z\") \"-\")",
            ("          (bytes-write-file s \"" + bytes_out + "\" 493))))")
        ],
        "\n"
    )

# Verify every Phase 5 dialect call produces identical expected output across AOT, GC64K, W^X JIT, and reference evaluator.
# !caps: (!fs-ro !exec)
def xat_check_p5_calls(comp, eval_bin, lp, bp, calls):
    if (calls is None):
        return None
    else:
        c = head(calls)
        fn = head(c)
        astr = head(tail(c))
        exp = nth(2, c)
        ok1, out1, err1 = xat_exec_check([bp, "--call", fn, "--args", astr], "", ("P5 AOT " + fn))
        if ((ok1 is None) or (not al_equal(xat_trim(out1), exp))):
            return ("Phase5 AOT " + fn + astr + " mismatch:\n  GOT=" + xat_trim(out1) + "\n  EXP=" + exp)
        else:
            ok2, out2, err2 = xat_exec_check([bp, "--gc-size", "65536", "--call", fn, "--args", astr], "", ("P5 GC64K " + fn))
            if ((ok2 is None) or (not al_equal(xat_trim(out2), exp))):
                return ("Phase5 GC64K " + fn + astr + " mismatch:\n  GOT=" + xat_trim(out2) + "\n  EXP=" + exp)
            else:
                ok3, out3, err3 = xat_exec_check([comp, "--jit-aln", lp, "--call", fn, "--args", astr], "", ("P5 JIT " + fn))
                if ((ok3 is None) or (not al_equal(xat_trim(out3), exp))):
                    return ("Phase5 JIT " + fn + astr + " mismatch:\n  GOT=" + xat_trim(out3) + "\n  EXP=" + exp)
                else:
                    return al_or(
                        xat_oracle_check(eval_bin, lp, fn, astr, exp, ("Phase5 " + fn)),
                        lambda: xat_check_p5_calls(comp, eval_bin, lp, bp, tail(calls))
                    )

# Phase 5 dialect check: compile and cross-verify pure dialect builtins and `bytes-write-file` mode 0755.
# !caps: (!fs !exec)
def xat_run_phase5_dialect(comp, eval_bin, td):
    bytes_out = xat_path_join(td, "p5_bytes_out.bin")
    lp = xat_put_file(td, "p5_dialect.aln", xat_p5_dialect_src(bytes_out))
    bp = xat_path_join(td, "p5_dialect_elf")
    return al_or(
        xat_compile_elf(comp, "xa-compile-air-m4b-elf-packed", lp, bp, "Phase5 dialect"),
        lambda: al_or(
            xat_check_p5_calls(comp, eval_bin, lp, bp, [
                [
                    "p5-vec",
                    "(#(10 20 30))",
                    "(t t nil 3 4 3 30 3 99 77 t nil \"#(foo #(1 \\\"bar\\\") (x y))\" \"(#(10 20 30) #())\")"
                ],
                [
                    "p5-mv",
                    "()",
                    "((13 7 nil) (nil nil) (99 nil) (10 11 12 13 14 15 16 17 nil) (55 89 144) (11 22 33) (44 55 66) (14 21 18 27) (3 7 104 99) (715 nil) (70 150 60 80))"
                ],
                ["p5-fx", "(-17 5)", "(-12 -22 17 -85 -4 3 5 -17 -22 -136 -5 -544 -1 1 1 0 17 -22 -4 3)"],
                ["p5-fx", "(17 -5)", "(12 22 -17 -85 -4 -3 17 -5 -22 136 4 136 2 0 0 0 -17 22 -4 -3)"],
                ["p5-case", "()", "(\"neg\" \"z\" \"other\" \"five\" \"other\" 1 2 9)"],
                [
                    "p5-map",
                    "(150)",
                    "(t nil 0 150 152 t nil t nil t nil (1 1) 888 999 \"nested-ok\" 152 \"#<map:0>\" \"#<map:150>\")"
                ],
                ["p5-bytes-str", "()", "(15 15 0 65 \"AbcABCD\" 65 0 t 6 -1 \"x-yy-z\" t)"]
            ]),
            lambda: (
                lambda st:
                    (
                        "Phase5 bytes-write-file mode != 0o755 (493)"
                        if ((st is None) or (not al_num_eq((nth(2, st) & 511), 493)))
                        else None
                    )
            )(sys_stat(bytes_out))
        )
    )

# Verify pure-by-default compilation rejects legacy imperative constructs (`defvar`, `setq`, `while`, `!pure`) with expected errors.
# !caps: (!fs !exec)
def xat_check_pure_rejects(comp, td, cases):
    if (cases is None):
        return None
    else:
        c = head(cases)
        lbl = head(c)
        src = head(tail(c))
        tok = nth(2, c)
        lp = xat_put_file(td, ("p5_bad_" + lbl + ".aln"), src)
        bp = xat_path_join(td, ("p5_bad_" + lbl + "_elf"))
        res = sys_exec(
            [comp, "--call", "xa-compile-air-m4b-elf-packed", "--aln-file-arg", lp, "--out-elf", bp],
            ""
        )
        rc = head(res)
        err = nth(2, res)
        if (al_num_eq(rc, 0) or (not al_truthy(xat_contains(err, tok)))):
            return ("Phase5 pure-by-default did not reject " + lbl + " (want " + tok + "): rc=" + str(rc) + " err=" + err)
        else:
            return xat_check_pure_rejects(comp, td, tail(cases))

# Phase 5 tooling check: verify `--shake`, `--profile`, `xa-jit-call` GC evacuation, and `--compile-daemon`.
# !caps: (!fs !exec)
def xat_run_phase5_tools(comp, td):
    sh_lp = xat_put_file(
        td,
        "p5_shake.aln",
        "(export entry)\n(defun-local loop-sum (n acc) (if (<= n 0) acc (loop-sum (- n 1) (+ acc n))))\n(defun dead-fn (x) \"DEAD_SHAKEN_MARKER\")\n(defun entry (n) (loop-sum (+ n 0) 0))\n"
    )
    sh_bp = xat_path_join(td, "p5_shake_elf")
    pr_bp = xat_path_join(td, "p5_prof_elf")
    jc_lp = xat_path_join(td, "p5_jitcall.aln")
    dm_lp = xat_path_join(td, "p5_dm.aln")
    dm_bp = xat_path_join(td, "p5_dm_elf")
    return al_or(
        xat_compile_elf(comp, "xa-compile-air-m4b-elf-packed", sh_lp, sh_bp, "Phase5 --shake"),
        lambda: (
            lambda ok1, out1, err1:
                (
                    ("Phase5 shaken entry mismatch: " + out1)
                    if ((ok1 is None) or (not al_equal(xat_trim(out1), "5050")))
                    else (
                        lambda r_dead:
                            ("Phase5 shaken dead-fn should fail!" if al_num_eq(head(r_dead), 0) else ("Phase5 DEAD_SHAKEN_MARKER still in shaken binary!" if al_truthy(xat_contains(read_file(sh_bp), "DEAD_SHAKEN_MARKER")) else xat_bind_ok(
                                okp(outp, errp),
                                xat_exec_check(
                                    [
                                        comp,
                                        "--call",
                                        "xa-compile-air-m4b-elf-full-prof",
                                        "--aln-file-arg",
                                        sh_lp,
                                        "--args",
                                        "(\"all\" t t t nil nil nil)",
                                        "--out-elf",
                                        pr_bp
                                    ],
                                    "",
                                    "Phase5 --profile"
                                ),
                                (
                                    lambda ok2, out2, err2:
                                        (
                                            ("Phase5 --profile mismatch out=" + out2 + " err=" + err2)
                                            if ((ok2 is None) or
                                                (not al_equal(xat_trim(out2), "20100")) or
                                                (not al_truthy(xat_contains(err2, "PROFILE_TOP:"))) or
                                                (not al_truthy(xat_contains(err2, "loop-sum calls=1 "))))
                                            else (write_file(
                                                jc_lp,
                                                ("(defun churn-jc (i g) (if (fx< i 3000) (churn-jc (fx+ i 1) (cons i g)) g))\n" + "(defun run-jc () !jit (let ((r (xa-jit-call '((defun mk (n) (list (fx+ n 1) \"jit-evac-ok\" (vec \"vstr\" n) (map-put (make-map) 'k n)))) \"mk\" '(41))) (_c (churn-jc 0 nil))) (list (nth 0 r) (nth 1 r) (nth 2 r) (map-get (nth 3 r) 'k))))\n")
                                            ), (
                                                lambda ok3, out3, err3:
                                                    (
                                                        ("Phase5 xa-jit-call evac mismatch: " + out3)
                                                        if ((ok3 is None) or (not al_equal(xat_trim(out3), "(42 \"jit-evac-ok\" #(\"vstr\" 41) 41)")))
                                                        else (write_file(dm_lp, "(defun sq (x) (fx* x x))\n"), (
                                                            lambda ok4, out4, err4:
                                                                (
                                                                    ("Phase5 --compile-daemon failed: " + out4)
                                                                    if ((ok4 is None) or (not al_truthy(xat_contains(out4, ("OK " + dm_bp)))))
                                                                    else (
                                                                        lambda ok5, out5, err5:
                                                                            (
                                                                                ("Phase5 daemon sq(11) mismatch: " + out5)
                                                                                if ((ok5 is None) or (not al_equal(xat_trim(out5), "121")))
                                                                                else None
                                                                            )
                                                                    )(*(xat_exec_check([dm_bp, "--call", "sq", "--args", "(11)"], "", "Phase5 daemon binary")))
                                                                )
                                                        )(*(xat_exec_check(
                                                                [comp, "--compile-daemon"],
                                                                ("file\t" + dm_lp + "\t" + dm_bp + "\nquit\n"),
                                                                "Phase5 --compile-daemon"
                                                            ))))[-1]
                                                    )
                                            )(*(xat_exec_check(
                                                    [comp, "--gc-size", "65536", "--jit-aln", jc_lp, "--call", "run-jc"],
                                                    "",
                                                    "Phase5 xa-jit-call"
                                                ))))[-1]
                                        )
                                )(*(xat_exec_check([pr_bp, "--profile", "--call", "entry", "--args", "(200)"], "", "Phase5 profile run")))
                            )))
                    )(sys_exec([sh_bp, "--call", "dead-fn", "--args", "(1)"], ""))
                )
        )(*(xat_exec_check([sh_bp, "--call", "entry", "--args", "(100)"], "", "Phase5 shaken entry")))
    )

# Return the Phase 5 actor fixture covering spawn/send/recv/monitor, 2500-hop ring, nested closure capture safety, and 1MiB zero-copy.
def xat_p5_actors_src():
    return string_join(
        [
            "(defun p5-worker-sq (parent id n) !actors (send parent (vec id (self) (map-put (map-put (make-map) 'id id) 'val (* n n)))))",
            "(defun p5-collect (k acc) !actors (if (fx<= k 0) acc (p5-collect (fx- k 1) (cons (recv) acc))))",
            "(defun p5-sum-vals (xs acc) (if (null xs) acc (p5-sum-vals (cdr xs) (+ acc (map-get (vec-ref (car xs) 2) 'val)))))",
            "(defun p5-actors () (!net !actors)",
            "  (let* ((me (self))",
            "         (p1 (spawn p5-worker-sq (list me 1 11)))",
            "         (p2 (spawn p5-worker-sq (list me 2 12)))",
            "         (p3 (spawn p5-worker-sq (list me 3 13)))",
            "         (p4 (spawn p5-worker-sq (list me 4 14)))",
            "         (res (p5-collect 4 nil))",
            "         (to0 (recv-timeout 10))",
            "         (mon-dead (progn (monitor (make-pid 0 99999)) (recv)))",
            "         (p5 (spawn (lambda (par) (progn (recv) (send par 'hi-mon))) (list me)))",
            "         (_m (monitor p5)) (_go (send p5 'go))",
            "         (mA (recv)) (mB (recv))",
            "         (got-hi (or (equal mA 'hi-mon) (equal mB 'hi-mon)))",
            "         (got-down (or (and (pairp mA) (eq (car mA) 'down) (eq (nth 2 mA) 'normal))",
            "                       (and (pairp mB) (eq (car mB) 'down) (eq (nth 2 mB) 'normal))))",
            "         (_s (send me 'queued))",
            "         (to1 (recv-timeout 50)))",
            "    (list (pidp me) (pidp p1) (pidp 42) (p5-sum-vals res 0) to0",
            "          (list (car mon-dead) (nth 2 mon-dead)) got-hi got-down to1)))",
            "(defun p5-ring-hop (next rem) !actors (if (fx<= rem 0) nil (let ((x (recv))) (send next (fx+ x 1)) (p5-ring-hop next (fx- rem 1)))))",
            "(defun p5-ring-drv (t0 k acc) !actors (if (fx<= k 0) acc (progn (send t0 acc) (p5-ring-drv t0 (fx- k 1) (recv)))))",
            "(defun p5-ring () !actors (let* ((me (self)) (p (spawn p5-ring-hop (list me 2500)))) (p5-ring-drv p 2500 0)))",
            "(defun p5-capture-list (n acc)",
            "  (if (fx<= n 0) acc (p5-capture-list (fx- n 1) (cons n acc))))",
            "(defun p5-capture-grandchild (me a holder) !actors",
            "  (recv)",
            "  (send me (list (eq a (at holder 0)) (car a) (len (p5-capture-list 12000 nil)))))",
            "(defun p5-capture-nested () !actors",
            "  (let* ((me (self)) (a (p5-capture-list 6000 nil)) (holder (vec a))",
            "         (p (spawn (lambda ()",
            "              (recv)",
            "              (send me (spawn (lambda () (p5-capture-grandchild me a holder)) nil))) nil)))",
            "    (monitor p) (send p 'go)",
            "    (let ((child (recv-timeout 2000)) (down (recv-timeout 2000)))",
            "      (if (and (eq (car child) 'ok) (pidp (cdr child)) (eq (nth 3 down) 'normal))",
            "        (progn (send (cdr child) 'go) (recv-timeout 2000))",
            "        (list child down)))))",
            "(defun p5-capture-repeat (n a holder) !actors",
            "  (if (fx<= n 0) 'capture-ok",
            "    (let* ((me (self)) (p (spawn (lambda ()",
            "              (recv) (send me (eq a (at holder 0)))) nil)))",
            "      (monitor p) (send p 'go)",
            "      (let ((same (recv-timeout 2000)) (down (recv-timeout 2000)))",
            "        (if (and (equal same '(ok . t)) (eq (nth 3 down) 'normal))",
            "          (p5-capture-repeat (fx- n 1) a holder)",
            "          (list same down))))))",
            "(defun p5-capture-decode () !actors",
            "  (let* ((me (self)) (a (p5-capture-list 1000 nil)) (holder (vec a))",
            "         (args (p5-capture-list 14000 nil)))",
            "    (spawn (lambda (xs)",
            "      (send me (list (eq a (at holder 0)) (car a) (len xs) (at xs 13999))))",
            "      (list args))",
            "    (recv-timeout 2000)))",
            "(defun p5-statm-space (s i)",
            "  (if (fx= (at s i) 32) i (p5-statm-space s (fx+ i 1))))",
            "(defun p5-vm-pages () !fs-ro",
            "  (let ((s (read-file \"/proc/self/statm\"))) (int (sub s 0 (p5-statm-space s 0)))))",
            "(defun p5-captures () (!actors !fs-ro)",
            "  (let* ((nested (p5-capture-nested)) (decoded (p5-capture-decode))",
            "         (a (p5-capture-list 4500 nil)) (holder (vec a))",
            "         (warm (p5-capture-repeat 5 a holder)) (_ (recv-timeout 20)) (before (p5-vm-pages))",
            "         (repeat (p5-capture-repeat 180 a holder)) (_ (recv-timeout 20))",
            "         (growth (fx- (p5-vm-pages) before)))",
            "    (list nested decoded warm repeat (fx< growth 4096))))",
            "(defun p5-dbl (s k) (if (fx<= k 0) s (p5-dbl (string-append s s) (fx- k 1))))",
            "(defun p5-echo-bin (par) !actors (let ((b (recv))) (send par (list (string-length b) (char-code-at b 0) (char-code-at b -1) b))))",
            "(defun p5-zerocopy () !actors",
            "  (let* ((me (self)) (big (p5-dbl \"ABCDEFGH\" 17)) (_ (send me big)) (sb (recv))",
            "         (w1 (spawn p5-echo-bin (list me))) (w2 (spawn p5-echo-bin (list me))))",
            "    (send w1 sb) (send w2 sb)",
            "    (let* ((r1 (recv)) (r2 (recv)) (b1 (nth 3 r1)) (b2 (nth 3 r2)))",
            "      (list (car r1) (cadr r1) (nth 2 r1) (eq sb b1) (eq b1 b2) (equal b1 big)))))"
        ],
        "\n"
    )

# Background actor spawning a JIT Node-1 TCP server process and forwarding its exit result to the test coordinator.
# !caps: (!actors !exec)
def xat_tcp_n1_worker(parent, comp, n1_lp):
    return send(parent, sys_exec([comp, "--jit-aln", n1_lp, "--call", "run-n1"], ""))

# Run a two-process TCP exchange: spawn the JIT node 1 from `n1-lp`, run the node 2 binary `n2-bp`, and require
# both to exit 0 with node 2 printing `exp-n2` and node 1 printing `bye`; returns nil or a labeled error.
# !caps: (!actors !exec)
def xat_tcp_pair_run(comp, n1_lp, n2_bp, exp_n2, label):
    me = self()
    _w = spawn(xat_tcp_n1_worker, [me, comp, n1_lp])
    early = recv_timeout(750)
    if (not (early is None)):
        return (label + " TCP Node1 exited prematurely: " + format_sexp(early))
    else:
        r_n2 = sys_exec([n2_bp, "--call", "run-n2"], "")
        m_n1 = recv_timeout(15000)
        if (m_n1 is None):
            return (label + " TCP Node1 timed out!")
        else:
            r_n1 = tail(m_n1)
            if (not al_num_eq(head(r_n1), 0)):
                return (label + " TCP Node1 rc=" + str(head(r_n1)) + " err=" + nth(2, r_n1))
            elif (not al_num_eq(head(r_n2), 0)):
                return (label + " TCP Node2 rc=" + str(head(r_n2)) + " err=" + nth(2, r_n2))
            elif (not al_equal(xat_trim(head(tail(r_n2))), exp_n2)):
                return (label + " TCP Node2 mismatch: " + head(tail(r_n2)))
            elif (not al_equal(xat_trim(head(tail(r_n1))), "bye")):
                return (label + " TCP Node1 stdout mismatch: " + head(tail(r_n1)))
            else:
                return None

# Run the closure-capture GC/VM-growth actor check under 64KB GC to verify captures survive parent exit without leaking memory.
# !caps: !exec
def xat_check_p5_actor_captures(bin):
    return xat_bind_ok(
        ok(out, err),
        xat_exec_check([bin, "--gc-size", "65536", "--call", "p5-captures"], "", "Phase5 closure captures"),
        (None if al_equal(xat_trim(out), "((ok t 1 12000) (ok t 1 14000 14000) capture-ok capture-ok t)") else ("Phase5 closure captures mismatch: " + out))
    )

# Phase 5 actors & distributed TCP check: verify local actors, ring, zero-copy binaries, and 2-process TCP remote JIT.
# !caps: (!io !fs !exec !actors)
def xat_run_phase5_actors_tcp(comp, eval_bin, td):
    act_lp = xat_put_file(td, "p5_actors.aln", xat_p5_actors_src())
    act_bp = xat_path_join(td, "p5_actors_elf")
    return al_or(
        xat_compile_elf(comp, "xa-compile-air-m4b-elf-packed", act_lp, act_bp, "Phase5 actors"),
        lambda: al_or(
            xat_check_p5_calls(comp, eval_bin, act_lp, act_bp, [["p5-actors", "()", "(t t nil 630 nil (down noproc) t t (ok . queued))"]]),
            lambda: al_or(
                xat_check_p5_actor_captures(act_bp),
                lambda: (
                    lambda ok_r, out_r, err_r:
                        (
                            ("Phase5 p5-ring mismatch: " + out_r)
                            if ((ok_r is None) or (not al_equal(xat_trim(out_r), "2500")))
                            else (
                                lambda ok_z, out_z, err_z:
                                    (
                                        ("Phase5 p5-zerocopy mismatch: " + out_z)
                                        if ((ok_z is None) or (not al_equal(xat_trim(out_z), "(1048576 65 72 t t t)")))
                                        else (
                                            lambda base:
                                                (
                                                    lambda p1_s:
                                                        (
                                                            lambda p2_s:
                                                                (
                                                                    lambda n1_lp:
                                                                        (
                                                                            lambda n2_lp:
                                                                                (
                                                                                    lambda n2_bp:
                                                                                        al_or(
                                                                                            xat_compile_elf(comp, "xa-compile-air-m4b-elf-packed", n2_lp, n2_bp, "Phase5 n2"),
                                                                                            lambda: xat_tcp_pair_run(comp, n1_lp, n2_bp, "(dist-ok #<pid:1.1> (tcp 2000000000000000000000000000000 t 2 4 t 0 4194304))", "Phase5")
                                                                                        )
                                                                                )(xat_path_join(td, "p5_n2_elf"))
                                                                        )(xat_put_file(
                                                                                td,
                                                                                "p5_n2.aln",
                                                                                ("(defun run-n2 () (!net !actors) (progn (node-listen 2 " + p2_s + ") " + "(node-connect 1 \"127.0.0.1\" " + p1_s + ") " + "(node-connect 1 \"127.0.0.1\" " + p1_s + ") " + "(let* ((rm (make-pid 1 1)) " + "(code '((defun rev (m) (list (map-get m 'k) (* (map-get m 'n) 2) (f64-vecp (map-get m 'fv)) (len (map-get m 'fv)) (f64->int (f64-vec-sum (map-get m 'fv))) (f64-vecp (map-get m 'fv0)) (len (map-get m 'fv0)) (len (map-get m 'big)))))) " + "(m (map-put (map-put (map-put (map-put (map-put (make-map) 'k 'tcp) 'n 1000000000000000000000000000000) 'fv (f64-vec-from-list (list (f64/ (f64 3) (f64 2)) (f64/ (f64 5) (f64 2))))) 'fv0 (f64-vec-from-list nil)) 'big (u8-vec-make 4194304 65)))) " + "(send rm (list (self) " + p2_s + " code \"rev\" m)) " + "(let ((ans (recv))) (send rm 'bye) ans))))\n")
                                                                            ))
                                                                )(xat_put_file(
                                                                        td,
                                                                        "p5_n1.aln",
                                                                        ("(defun run-n1 () (!net !actors !jit) (progn (node-listen 1 " + p1_s + ") " + "(let* ((msg (recv)) (rpid (nth 0 msg)) (rport (nth 1 msg)) " + "(code (nth 2 msg)) (fn (nth 3 msg)) (pay (nth 4 msg)) " + "(ans (xa-jit-call code fn (list pay)))) " + "(node-connect 2 \"127.0.0.1\" rport) " + "(send rpid (list 'dist-ok (self) ans)) (recv))))\n")
                                                                    ))
                                                        )(str((base + 1)))
                                                )(str(base))
                                        )((29500 + (sys_time_ns() % 3000)))
                                    )
                            )(*(xat_exec_check([act_bp, "--gc-size", "65536", "--call", "p5-zerocopy"], "", "Phase5 p5-zerocopy")))
                        )
                )(*(xat_exec_check([act_bp, "--gc-size", "65536", "--call", "p5-ring"], "", "Phase5 p5-ring")))
            )
        )
    )

# Convert a 0..15 nibble to an uppercase hex digit for `/proc/net/tcp` port matching.
def xat_sec_net_hexd(n):
    return al_sub("0123456789ABCDEF", n, al_wrap((n + 1)))

# Format a 16-bit TCP port as 4 uppercase hex digits matching `/proc/net/tcp`.
def xat_sec_net_hex4(n):
    return (xat_sec_net_hexd(((n >> 12) & 15)) + xat_sec_net_hexd(((n >> 8) & 15)) + xat_sec_net_hexd(((n >> 4) & 15)) + xat_sec_net_hexd((n & 15)))

# Return the SecNet TCP actor listener/client fixture collecting all received messages up to `"good"`.
def xat_sec_net_src():
    return string_join(
        [
            "(def sec-net-drain (acc) !actors",
            "  (let ((m (recv-timeout 400)))",
            "    (if (null m) (reverse acc) (sec-net-drain (cons (cdr m) acc)))))",
            "(def sec-net-loop (acc ms) !actors",
            "  (let ((m (recv-timeout ms)))",
            "    (if (null m)",
            "      (reverse acc)",
            "      (if (equal (cdr m) \"good\")",
            "        (sec-net-drain (cons (cdr m) acc))",
            "        (sec-net-loop (cons (cdr m) acc) ms)))))",
            "(def sec-net-srv (port ms) (!net !actors) (progn (node-listen 7 port) (sec-net-loop nil ms)))",
            "(def sec-net-cli (tag port) (!net !actors)",
            "  (progn (node-connect 7 \"127.0.0.1\" port) (send (make-pid 7 1) tag) (recv-timeout 300) 1))"
        ],
        "\n"
    )

# Build an `env` command invoking a binary with controlled `ALIEN_NODE_COOKIE` and cleared/overridden `ALIEN_NODE_BIND`.
def xat_sec_net_argv(cookie, extra, bin, args):
    return cons(
        "/usr/bin/env",
        cons(
            "-u",
            cons("ALIEN_NODE_BIND", cons(("ALIEN_NODE_COOKIE=" + cookie), append(extra, cons(bin, args))))
        )
    )

# Actor wrapper executing a SecNet server or fake peer subprocess and sending its tagged result back.
# !caps: (!actors !exec)
def xat_sec_net_srv_worker(parent, tag, argv):
    return send(parent, [tag, sys_exec(argv, "")])

# Actor opening a raw TCP connection that reads the challenge and stays idle to verify the ~5s handshake timeout.
# !caps: (!io !exec !actors)
def xat_sec_net_idle_worker(parent, port):
    t0 = sys_time_ns()
    res = sys_exec(
        [
            "/bin/bash",
            "-c",
            ("exec 3<>/dev/tcp/127.0.0.1/" + str(port) + "; head -c 40 <&3 >/dev/null; read -t 12 -n 1 -u 3 x; exit $?")
        ],
        ""
    )
    return send(parent, [sym("idle"), [head(res), xat_ms_since(t0)]])

# Inject an unauthenticated raw actor frame over `/dev/tcp` to verify listeners drop unauthenticated payloads.
# !caps: !exec
def xat_sec_net_inject(port):
    return sys_exec(
        [
            "/bin/bash",
            "-c",
            ("exec 3<>/dev/tcp/127.0.0.1/" + str(port) + "; " + "printf '\\x45\\x00\\x00\\x00\\x01\\x00\\x00\\x00\\x07\\x00\\x00\\x00\\x03\\x40\\x00\\x00\\x00INJECTED-FROM-NETWORK-0123456789abcdefghijklmnopqrstuvwxyzABCDEF' >&3; sleep 0.3")
        ],
        ""
    )

# Invoke the compiled SecNet client with a given cookie, tag, and port.
# !caps: !exec
def xat_sec_net_client(bin, cookie, tag, port):
    return sys_exec(
        xat_sec_net_argv(cookie, None, bin, ["--call", "sec-net-cli", "--args", ("(\"" + tag + "\" " + str(port) + ")")]),
        ""
    )

# Invoke the reference evaluator's SecNet client with a given cookie, tag, and port.
# !caps: !exec
def xat_sec_net_eval_client(eval_bin, lp, cookie, tag, port):
    return sys_exec(
        xat_sec_net_argv(cookie, None, eval_bin, ["--eval-file", lp, "--call", "sec-net-cli", "--args", ("(\"" + tag + "\" " + str(port) + ")")]),
        ""
    )

# Fire raw-frame injection, wrong-cookie, and wrong-length-cookie attack attempts at a SecNet listener.
# !caps: !exec
def xat_sec_net_battery(bin, port, ck):
    _a = xat_sec_net_inject(port)
    _b = xat_sec_net_client(bin, (ck + "B"), "bad-cookie", port)
    _c = xat_sec_net_client(bin, (ck + "AA"), "bad-length", port)
    return True

# Check whether `/proc/net/tcp` text contains every expected listening socket entry.
def xat_sec_net_all_in(txt, keys):
    if (keys is None):
        return True
    elif al_truthy(xat_contains(txt, head(keys))):
        return xat_sec_net_all_in(txt, tail(keys))
    else:
        return None

# Poll `/proc/net/tcp` until all expected test listeners enter LISTEN state (or retries expire).
# !caps: !exec
def xat_sec_net_wait_listen(keys, n):
    if (n <= 0):
        return None
    else:
        txt = head(tail(sys_exec(["/bin/cat", "/proc/net/tcp"], "")))
        if al_truthy(xat_sec_net_all_in(txt, keys)):
            return txt
        else:
            sys_exec(["sleep", "0.1"], "")
            return xat_sec_net_wait_listen(keys, al_wrap((n - 1)))

# Check whether all required worker tags have reported back into the accumulator alist.
def xat_sec_net_have_all(needs, acc):
    if (needs is None):
        return True
    elif (assoc(head(needs), acc) is None):
        return None
    else:
        return xat_sec_net_have_all(tail(needs), acc)

# Receive tagged worker results until every expected tag arrives or the 30s timeout expires.
# !caps: !actors
def xat_sec_net_collect(needs, acc):
    if al_truthy(xat_sec_net_have_all(needs, acc)):
        return acc
    else:
        m = recv_timeout(30000)
        if (m is None):
            return acc
        else:
            return xat_sec_net_collect(needs, cons(tail(m), acc))

# Verify a SecNet listener exited cleanly and delivered solely the single authenticated `"good"` message.
def xat_sec_net_srv_ok(acc, tag):
    e = assoc(tag, acc)
    if (e is None):
        return ("SecNet " + str(tag) + " server never finished")
    else:
        res = head(tail(e))
        if (not al_num_eq(head(res), 0)):
            return ("SecNet " + str(tag) + " server rc=" + str(head(res)) + " err=" + xat_trunc(nth(2, res), 200))
        elif al_equal(xat_trim(head(tail(res))), "(\"good\")"):
            return None
        else:
            return ("SecNet " + str(tag) + " delivered " + xat_trunc(head(tail(res)), 200) + " (expected only the authenticated message)")

# Verify `node-listen` and `node-connect` reject missing/short cookies and invalid `ALIEN_NODE_BIND` addresses.
# !caps: (!fs-ro !exec)
def xat_sec_net_neg(bin, eval_bin, lp):
    arg = ["--call", "sec-net-srv", "--args", "(29990 100)"]
    carg = ["--call", "sec-net-cli", "--args", "(\"x\" 29990)"]
    return xat_first_err(
        [
            xat_expect_fail_tokens(
                cons("/usr/bin/env", cons("-u", cons("ALIEN_NODE_COOKIE", cons(bin, arg)))),
                ["ALIEN_NODE_COOKIE"],
                "SecNet node-listen without cookie"
            ),
            xat_expect_fail_tokens(
                xat_sec_net_argv("", None, bin, arg),
                ["ALIEN_NODE_COOKIE"],
                "SecNet node-listen empty cookie"
            ),
            xat_expect_fail_tokens(
                xat_sec_net_argv("0123456789abcde", None, bin, arg),
                ["ALIEN_NODE_COOKIE"],
                "SecNet node-listen 15-byte cookie"
            ),
            xat_expect_fail_tokens(
                cons("/usr/bin/env", cons("-u", cons("ALIEN_NODE_COOKIE", cons(bin, carg)))),
                ["ALIEN_NODE_COOKIE"],
                "SecNet node-connect without cookie"
            ),
            xat_expect_fail_tokens(
                xat_sec_net_argv("short", None, bin, carg),
                ["ALIEN_NODE_COOKIE"],
                "SecNet node-connect short cookie"
            ),
            xat_expect_fail_tokens(
                xat_sec_net_argv("0123456789abcdef", ["ALIEN_NODE_BIND=not-an-ip"], bin, arg),
                ["ALIEN_NODE_BIND"],
                "SecNet node-listen invalid ALIEN_NODE_BIND"
            ),
            (
                xat_expect_fail_tokens(
                    cons(
                        "/usr/bin/env",
                        cons(
                            "-u",
                            cons(
                                "ALIEN_NODE_COOKIE",
                                cons(eval_bin, ["--eval-file", lp, "--call", "sec-net-srv", "--args", "(29990 100)"])
                            )
                        )
                    ),
                    ["ALIEN_NODE_COOKIE"],
                    "SecNet evaluator node-listen without cookie"
                )
                if ((not al_equal(eval_bin, "")) and al_truthy(xat_stat_exists(eval_bin)))
                else None
            )
        ]
    )

# TCP port bands are disjoint and below the kernel ephemeral range (32768+) so phases can run
# in parallel: 5/hs 12000-18902, 6/eval 19000-19990, 5/pos 20000-24903, 16 25000-28499,
# 23 regress 28902-28903, 5/actors 29500-32500.
# Verify default loopback binding, explicit `ALIEN_NODE_BIND=0.0.0.0`, attack rejection, 5s idle timeout, and authenticated delivery.
# !caps: (!io !fs-ro !exec !actors)
def xat_sec_net_pos(bin, eval_bin, lp):
    have_eval = (xat_stat_exists(eval_bin) if (not al_equal(eval_bin, "")) else None)
    base = al_wrap((20000 + ((sys_time_ns() >> 7) % 4901)))
    p1 = base
    p2 = al_wrap((base + 1))
    p3 = al_wrap((base + 2))
    p4 = al_wrap((base + 3))
    ckb = ("sec-net-cookie-" + str(sys_time_ns()) + "-")
    ck = (ckb + "A")
    me = self()
    k1 = ("0100007F:" + xat_sec_net_hex4(p1) + " 00000000:0000 0A")
    k1_any = ("00000000:" + xat_sec_net_hex4(p1) + " 00000000:0000 0A")
    k2_any = ("00000000:" + xat_sec_net_hex4(p2) + " 00000000:0000 0A")
    k3 = ("0100007F:" + xat_sec_net_hex4(p3) + " 00000000:0000 0A")
    k4 = ("0100007F:" + xat_sec_net_hex4(p4) + " 00000000:0000 0A")
    _w1 = spawn(
        xat_sec_net_srv_worker,
        [
            me,
            sym("w1"),
            xat_sec_net_argv(ck, None, bin, ["--call", "sec-net-srv", "--args", ("(" + str(p1) + " 20000)")])
        ]
    )
    _w2 = spawn(
        xat_sec_net_srv_worker,
        [
            me,
            sym("w2"),
            xat_sec_net_argv(ck, ["ALIEN_NODE_BIND=0.0.0.0"], bin, ["--call", "sec-net-srv", "--args", ("(" + str(p2) + " 20000)")])
        ]
    )
    _w3 = spawn(
        xat_sec_net_srv_worker,
        [
            me,
            sym("w3"),
            xat_sec_net_argv(ck, None, bin, ["--call", "sec-net-srv", "--args", ("(" + str(p3) + " 20000)")])
        ]
    )
    _w4 = (
        spawn(
            xat_sec_net_srv_worker,
            [
                me,
                sym("w4"),
                xat_sec_net_argv(ck, None, eval_bin, ["--eval-file", lp, "--call", "sec-net-srv", "--args", ("(" + str(p4) + " 20000)")])
            ]
        )
        if al_truthy(have_eval)
        else None
    )
    tcp = xat_sec_net_wait_listen(([k1, k2_any, k3, k4] if al_truthy(have_eval) else [k1, k2_any, k3]), 80)
    if (tcp is None):
        return ("SecNet listeners (127.0.0.1:" + str(p1) + ", ALIEN_NODE_BIND 0.0.0.0:" + str(p2) + ", 127.0.0.1:" + str(p3) + ") not found in /proc/net/tcp")
    elif al_truthy(xat_contains(tcp, k1_any)):
        return ("SecNet node-listen bound 0.0.0.0:" + str(p1) + " by default (must be loopback only)")
    else:
        _idle = spawn(xat_sec_net_idle_worker, [me, p3])
        _a = xat_sec_net_battery(bin, p1, ckb)
        _d = xat_sec_net_client(bin, ck, "good", p1)
        _e = xat_sec_net_client(bin, ck, "good", p2)
        _g = (
            (xat_sec_net_battery(bin, p4, ckb), xat_sec_net_eval_client(eval_bin, lp, (ckb + "B"), "bad-cookie", p4), xat_sec_net_client(bin, ck, "good", p4))[-1]
            if al_truthy(have_eval)
            else None
        )
        acc1 = xat_sec_net_collect([sym("idle")], None)
        _f = (
            xat_sec_net_eval_client(eval_bin, lp, ck, "good", p3)
            if al_truthy(have_eval)
            else xat_sec_net_client(bin, ck, "good", p3)
        )
        acc = xat_sec_net_collect((
            [sym("w1"), sym("w2"), sym("w3"), sym("w4"), sym("idle")]
            if al_truthy(have_eval)
            else [sym("w1"), sym("w2"), sym("w3"), sym("idle")]
        ), acc1)
        idle = assoc(sym("idle"), acc)
        return xat_first_err(
            [
                xat_sec_net_srv_ok(acc, sym("w1")),
                xat_sec_net_srv_ok(acc, sym("w2")),
                xat_sec_net_srv_ok(acc, sym("w3")),
                (xat_sec_net_srv_ok(acc, sym("w4")) if al_truthy(have_eval) else None),
                (
                    "SecNet idle unauthenticated connection result missing"
                    if (idle is None)
                    else (
                        lambda rc, ms:
                            (("SecNet idle unauthenticated socket was not closed by the listener (rc=" + str(rc) + ")") if (not al_num_eq(rc, 1)) else (("SecNet handshake timeout not ~5 s: closed after " + str(ms) + " ms") if ((ms < 3500) or (ms > 7500)) else None))
                    )(head(head(tail(idle))), head(tail(head(tail(idle)))))
                )
            ]
        )

# Compile the SecNet fixture and run negative, positive, mutual-handshake, and SHA-256/HMAC KAT security suites.
# !caps: (!io !fs !exec !actors)
def xat_sec_net_run(comp, eval_bin, td):
    lp = xat_path_join(td, "sec_net.aln")
    bp = xat_path_join(td, "sec_net_elf")
    if (not al_truthy(xat_stat_exists("/bin/bash"))):
        return "SecNet needs /bin/bash (/dev/tcp raw client)"
    else:
        write_file(lp, xat_sec_net_src())
        return al_or(
            xat_compile_elf(comp, "xa-compile-air-m4b-elf-packed", lp, bp, "SecNet compile"),
            lambda: xat_first_err(
                [
                    xat_sec_net_neg(bp, eval_bin, lp),
                    xat_sec_net_pos(bp, eval_bin, lp),
                    xat_sec_net_hs(comp, bp, td),
                    xat_sec_kat_run(comp, eval_bin, td)
                ]
            )
        )

# Return the FIPS 180-4 SHA-256 and RFC 4231 HMAC-SHA256 known-answer, reference-parity, type-error, and sandbox fuel fixture.
def xat_sec_kat_src():
    return string_join(
        [
            "(def hx-d (n) (substring \"0123456789abcdef\" n (+ n 1)))",
            "(def hx-loop (s i n acc)",
            "  (if (>= i n)",
            "    (bytes-concat (reverse acc))",
            "    (let ((c (char-code-at s i)))",
            "      (hx-loop s (+ i 1) n (cons (hx-d (fxand c 15)) (cons (hx-d (fxshr c 4)) acc))))))",
            "(def hx (s) (hx-loop s 0 (string-length s) nil))",
            "(def rep-n (s n)",
            "  (if (<= n 0)",
            "    \"\"",
            "    (if (= n 1)",
            "      s",
            "      (let ((h (rep-n s (fxshr n 1))))",
            "        (if (= (fxand n 1) 1) (cat h h s) (cat h h))))))",
            "(def ramp-loop (i n acc)",
            "  (if (> i n) (bytes-concat (reverse acc)) (ramp-loop (+ i 1) n (cons (bytes-byte i) acc))))",
            "(def sec-kat ()",
            "  (list",
            "    (equal (hx (sha256 \"\")) \"e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855\")",
            "    (equal (hx (sha256 \"abc\")) \"ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad\")",
            "    (equal (hx (sha256 \"abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq\")) \"248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1\")",
            "    (equal (hx (sha256 \"abcdefghbcdefghicdefghijdefghijkefghijklfghijklmghijklmnhijklmnoijklmnopjklmnopqklmnopqrlmnopqrsmnopqrstnopqrstu\")) \"cf5b16a778af8380036ce59e7b0492370b249b11e8f07a51afac45037afee9d1\")",
            "    (equal (hx (sha256 (rep-n \"a\" 1000000))) \"cdc76e5c9914fb9281a1c7e284d73e67f1809a48a497200e046d39ccc7112cd0\")",
            "    (equal (hx (hmac-sha256 (rep-n (bytes-byte 11) 20) \"Hi There\")) \"b0344c61d8db38535ca8afceaf0bf12b881dc200c9833da726e9376c2e32cff7\")",
            "    (equal (hx (hmac-sha256 \"Jefe\" \"what do ya want for nothing?\")) \"5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843\")",
            "    (equal (hx (hmac-sha256 (rep-n (bytes-byte 170) 20) (rep-n (bytes-byte 221) 50))) \"773ea91e36800e46854db8ebd09181a72959098b3ef8c122d9635514ced565fe\")",
            "    (equal (hx (hmac-sha256 (ramp-loop 1 25 nil) (rep-n (bytes-byte 205) 50))) \"82558a389a443c0ea4cc819899f2083a85f0faa3e578f8077a2e3ff46729665b\")",
            "    (equal (hx (hmac-sha256 (rep-n (bytes-byte 170) 131) \"Test Using Larger Than Block-Size Key - Hash Key First\")) \"60e431591ee0b67f0d8a26aacbf5b77f8e0bc6213728c5140546040f0ee37f54\")",
            "    (equal (hx (hmac-sha256 (rep-n (bytes-byte 170) 131) \"This is a test using a larger than block-size key and a larger than block-size data. The key needs to be hashed before being used by the HMAC algorithm.\")) \"9b09ffa71b942fcb27635fbcd5b0e944bfdc63644f0713938a7f51535c3a35e2\")))",
            "(def lens-loop (ns acc)",
            "  (if (null ns) (reverse acc) (lens-loop (cdr ns) (cons (hx (sha256 (rep-n \"a\" (car ns)))) acc))))",
            "(def sec-kat-lens () (lens-loop '(0 1 54 55 56 57 63 64 65 119 120 127 128 129 1000 4097) nil))",
            "(def kb (k)",
            "  (let ((k2 (if (> (string-length k) 64) (sha256 k) k)))",
            "    (cat k2 (rep-n (bytes-byte 0) (- 64 (string-length k2))))))",
            "(def xorpad (kk c i acc)",
            "  (if (>= i 64)",
            "    (bytes-concat (reverse acc))",
            "    (xorpad kk c (+ i 1) (cons (bytes-byte (fxxor (char-code-at kk i) c)) acc))))",
            "(def hmac-ref (k m)",
            "  (let ((kk (kb k)))",
            "    (sha256 (cat (xorpad kk 92 0 nil) (sha256 (cat (xorpad kk 54 0 nil) m))))))",
            "(def ref-one (kl ml)",
            "  (let ((k (rep-n (bytes-byte 7) kl)) (m (rep-n \"xy\" ml)))",
            "    (equal (hmac-ref k m) (hmac-sha256 k m))))",
            "(def ref-row (kl mls acc)",
            "  (if (null mls) acc (ref-row kl (cdr mls) (cons (ref-one kl (car mls)) acc))))",
            "(def ref-all (kls mls acc)",
            "  (if (null kls) acc (ref-all (cdr kls) mls (ref-row (car kls) mls acc))))",
            "(def all-t (xs) (if (null xs) t (if (equal (car xs) t) (all-t (cdr xs)) nil)))",
            "(def sec-kat-ref-ok ()",
            "  (all-t (ref-all '(0 1 31 32 33 63 64 65 100 128 255 256) '(0 1 27 28 55 56 64 65 200) nil)))",
            "(def sec-kat-sb () !jit",
            "  (let ((r (xa-jit-sandbox '((def mk () (sha256 \"abc\"))) \"mk\" nil \"none\" 1048576 100000)))",
            "    (list (at r 0) (hx (at r 1)))))",
            "(def sec-kat-sb-fuel () !jit",
            "  (let ((r (xa-jit-sandbox '((def dbl (s k) (if (<= k 0) s (dbl (string-append s s) (- k 1))))",
            "                             (def mk () (let ((big (dbl \"abcdefgh\" 16))) (list (len (sha256 big)) (len (sha256 big)) (len (sha256 big)) (len (sha256 big)))))",
            "                             ) \"mk\" nil \"none\" 4194304 20000)))",
            "    (list (at r 0) (at r 1))))",
            "(def sec-kat-sb-fuel-ok () !jit",
            "  (let ((r (xa-jit-sandbox '((def dbl (s k) (if (<= k 0) s (dbl (string-append s s) (- k 1))))",
            "                             (def mk () (let ((big (dbl \"abcdefgh\" 4))) (list (len (sha256 big)) (len (hmac-sha256 big big)))))",
            "                             ) \"mk\" nil \"none\" 4194304 20000)))",
            "    (list (at r 0) (at r 1))))",
            "(def sec-kat-types () !try",
            "  (list (at (xa-try (lambda () (sha256 42))) 0)",
            "        (at (xa-try (lambda () (hmac-sha256 \"k\" 42))) 0)",
            "        (at (xa-try (lambda () (hmac-sha256 7 \"k\"))) 0)))"
        ],
        "\n"
    )

# Compute expected SHA-256 hex digests across padding boundary lengths using host `sha256sum`.
# !caps: !exec
def xat_sec_kat_expect_lens_loop(ns, acc):
    if (ns is None):
        return ("(" + string_join(reverse(acc), " ") + ")")
    else:
        res = sys_exec(["sha256sum"], xat_sec_kat_rep("a", head(ns)))
        hex = al_sub(head(tail(res)), 0, 64)
        return xat_sec_kat_expect_lens_loop(tail(ns), cons(("\"" + hex + "\""), acc))

# Repeat a string `n` times via doubling for SHA-256 boundary-length test inputs.
def xat_sec_kat_rep(s, n):
    if (n <= 0):
        return ""
    elif al_num_eq(n, 1):
        return s
    else:
        h = xat_sec_kat_rep(s, (n >> 1))
        if al_num_eq((n & 1), 1):
            return (h + h + s)
        else:
            return (h + h)

# Verify SHA-256/HMAC-SHA256 KATs, Lisp reference parity, GC64K, type checks, sandbox fuel metering, `sha256sum`, and evaluator parity.
# !caps: (!fs-ro !exec)
def xat_sec_kat_all(bin, eval_bin, lp, comp):
    all_t = "(t t t t t t t t t t t)"
    return xat_first_err(
        [
            xat_call_ok(bin, "sec-kat", all_t, "SecKat sha256/hmac-sha256 FIPS 180-4 + RFC 4231 (-O1)"),
            xat_cmd_call_ok(
                bin,
                "--gc-size",
                "65536",
                "sec-kat-ref-ok",
                "t",
                "SecKat hmac vs Lisp reference GC64K"
            ),
            xat_call_ok(bin, "sec-kat-ref-ok", "t", "SecKat hmac vs Lisp reference (key/msg lengths 0..256)"),
            xat_call_ok(bin, "sec-kat-types", "(err err err)", "SecKat non-string args are type errors"),
            xat_cmd_call_ok(
                comp,
                "--jit-aln",
                lp,
                "sec-kat-sb",
                "(ok \"ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad\")",
                "SecKat sha256 inside xa-jit-sandbox caps none"
            ),
            xat_cmd_call_ok(
                comp,
                "--jit-aln",
                lp,
                "sec-kat-sb-fuel",
                "(err \"Sandbox fuel limit exceeded\")",
                "SecKat sandbox charges fuel per hashed 64-byte block"
            ),
            xat_cmd_call_ok(
                comp,
                "--jit-aln",
                lp,
                "sec-kat-sb-fuel-ok",
                "(ok (32 32))",
                "SecKat sandbox small hash within fuel"
            ),
            xat_call_ok(
                bin,
                "sec-kat-lens",
                xat_sec_kat_expect_lens_loop([0, 1, 54, 55, 56, 57, 63, 64, 65, 119, 120, 127, 128, 129, 1000, 4097], None),
                "SecKat padding boundaries vs sha256sum"
            ),
            (
                xat_first_err(
                    [
                        xat_cmd_call_ok(eval_bin, "--eval-file", lp, "sec-kat", all_t, "SecKat reference interpreter"),
                        xat_cmd_call_ok(
                            eval_bin,
                            "--eval-file",
                            lp,
                            "sec-kat-ref-ok",
                            "t",
                            "SecKat reference interpreter hmac"
                        )
                    ]
                )
                if ((not al_equal(eval_bin, "")) and al_truthy(xat_stat_exists(eval_bin)))
                else None
            )
        ]
    )

# Compile the SHA-256/HMAC fixture at -O1/-O2 and run the full cryptographic KAT verification suite.
# !caps: (!fs !exec)
def xat_sec_kat_run(comp, eval_bin, td):
    lp = xat_put_file(td, "sec_kat.aln", xat_sec_kat_src())
    b1 = xat_path_join(td, "sec_kat_o1")
    b2 = xat_path_join(td, "sec_kat_o2")
    c1 = xat_compile_elf(comp, "xa-compile-air-m4b-elf-packed", lp, b1, "SecKat compile -O1")
    c2 = xat_compile_elf(comp, "xa-compile-air-m4b-elf-o2", lp, b2, "SecKat compile -O2")
    return xat_first_err(
        [
            c1,
            c2,
            xat_sec_kat_all(b1, eval_bin, lp, comp),
            xat_call_ok(b2, "sec-kat", "(t t t t t t t t t t t)", "SecKat -O2"),
            xat_cmd_call_ok(b2, "--gc-size", "65536", "sec-kat-ref-ok", "t", "SecKat -O2 GC64K")
        ]
    )

# Fake peers are tiny raw-IR ELFs (no libc, no Python): fake0 listens, sends "ALNODE02"|Ns(fixed), reads 64 bytes,
# answers with 32 zero bytes (a forged server MAC), then dumps every byte it received to stdout; fake1 accepts and
# stays silent for 8 s, then dumps whatever arrived.
# Byte-swap a 16-bit TCP port to network (big-endian) order for raw-IR `sockaddr_in` structs.
def xat_sec_net_be16(p):
    return (al_wrap(((p & 255) << 8)) | (p >> 8))

# Emit raw x86-64 IR prologue for a minimal fake TCP peer that binds, listens, and accepts one loopback connection.
def xat_sec_net_fake_head(port):
    return [
        ["label", "_start"],
        ["lea-rip", 15, "xa_bss_base"],
        ["mov-ri", 0, 41],
        ["mov-ri", 7, 2],
        ["mov-ri", 6, 1],
        ["mov-ri", 2, 0],
        ["syscall"],
        ["mov-rr", 14, 0],
        ["mov-ri", 0, 1],
        ["mov-mr", 15, 0, 0],
        ["mov-rr", 7, 14],
        ["mov-ri", 6, 1],
        ["mov-ri", 2, 2],
        ["mov-rr", 10, 15],
        ["mov-ri", 8, 4],
        ["mov-ri", 0, 54],
        ["syscall"],
        [
            "mov-ri",
            0,
            al_wrap((2 + al_wrap((al_wrap((xat_sec_net_be16(port) << 16)) + al_wrap((16777343 << 32))))))
        ],
        ["mov-mr", 15, 16, 0],
        ["mov-ri", 0, 0],
        ["mov-mr", 15, 24, 0],
        ["mov-rr", 7, 14],
        ["mov-rr", 6, 15],
        ["add-ri", 6, 16],
        ["mov-ri", 2, 16],
        ["mov-ri", 0, 49],
        ["syscall"],
        ["mov-rr", 7, 14],
        ["mov-ri", 6, 4],
        ["mov-ri", 0, 50],
        ["syscall"],
        ["mov-rr", 7, 14],
        ["mov-ri", 6, 0],
        ["mov-ri", 2, 0],
        ["mov-ri", 0, 43],
        ["syscall"],
        ["mov-rr", 13, 0]
    ]

# Emit raw IR for fake peer 0: send a fixed challenge, capture 64 client bytes, send a forged zero MAC, and dump received bytes.
def xat_sec_net_fake_tail0():
    return [
        ["mov-ri", 0, 842024260],
        ["shl-ri", 0, 32],
        ["mov-ri", 1, 1330531393],
        ["or-rr", 0, 1],
        ["mov-mr", 15, 64, 0],
        ["mov-ri", 0, 1229782938247303441],
        ["mov-mr", 15, 72, 0],
        ["mov-mr", 15, 80, 0],
        ["mov-mr", 15, 88, 0],
        ["mov-mr", 15, 96, 0],
        ["mov-rr", 7, 13],
        ["mov-rr", 6, 15],
        ["add-ri", 6, 64],
        ["mov-ri", 2, 40],
        ["mov-ri", 0, 1],
        ["syscall"],
        ["mov-ri", 8, 0],
        ["label", "rd"],
        ["mov-rr", 7, 13],
        ["mov-rr", 6, 15],
        ["add-ri", 6, 256],
        ["add-rr", 6, 8],
        ["mov-ri", 2, 64],
        ["sub-rr", 2, 8],
        ["mov-ri", 0, 0],
        ["syscall"],
        ["cmp-ri", 0, 0],
        ["jcc", "le", "dump"],
        ["add-rr", 8, 0],
        ["cmp-ri", 8, 64],
        ["jcc", "l", "rd"],
        ["mov-rr", 7, 13],
        ["mov-rr", 6, 15],
        ["add-ri", 6, 512],
        ["mov-ri", 2, 32],
        ["mov-ri", 0, 1],
        ["syscall"],
        ["label", "dump"],
        ["mov-ri", 7, 1],
        ["mov-rr", 6, 15],
        ["add-ri", 6, 256],
        ["mov-rr", 2, 8],
        ["mov-ri", 0, 1],
        ["syscall"],
        ["label", "more"],
        ["mov-rr", 7, 13],
        ["mov-rr", 6, 15],
        ["add-ri", 6, 1024],
        ["mov-ri", 2, 1024],
        ["mov-ri", 0, 0],
        ["syscall"],
        ["cmp-ri", 0, 0],
        ["jcc", "le", "fin"],
        ["mov-rr", 2, 0],
        ["mov-ri", 7, 1],
        ["mov-rr", 6, 15],
        ["add-ri", 6, 1024],
        ["mov-ri", 0, 1],
        ["syscall"],
        ["jmp", "more"],
        ["label", "fin"],
        ["mov-ri", 0, 231],
        ["mov-ri", 7, 0],
        ["syscall"]
    ]

# Emit raw IR for fake peer 1: accept, sleep 8s silently, then dump any bytes sent by the connector.
def xat_sec_net_fake_tail1():
    return [
        ["mov-ri", 0, 8],
        ["mov-mr", 15, 0, 0],
        ["mov-ri", 0, 0],
        ["mov-mr", 15, 8, 0],
        ["mov-rr", 7, 15],
        ["mov-ri", 6, 0],
        ["mov-ri", 0, 35],
        ["syscall"],
        ["mov-rr", 7, 13],
        ["mov-rr", 6, 15],
        ["add-ri", 6, 256],
        ["mov-ri", 2, 512],
        ["mov-ri", 10, 64],
        ["mov-ri", 8, 0],
        ["mov-ri", 9, 0],
        ["mov-ri", 0, 45],
        ["syscall"],
        ["cmp-ri", 0, 0],
        ["jcc", "le", "fin"],
        ["mov-rr", 2, 0],
        ["mov-ri", 7, 1],
        ["mov-rr", 6, 15],
        ["add-ri", 6, 256],
        ["mov-ri", 0, 1],
        ["syscall"],
        ["label", "fin"],
        ["mov-ri", 0, 231],
        ["mov-ri", 7, 0],
        ["syscall"]
    ]

# Emit a standalone raw-IR ELF binary for fake peer 0 (forged MAC) or fake peer 1 (silent listener).
# !caps: !exec
def xat_sec_net_mk_fake(comp, td, name, port, mode):
    args = format_sexp(
        [
            append(
                xat_sec_net_fake_head(port),
                (xat_sec_net_fake_tail0() if al_num_eq(mode, 0) else xat_sec_net_fake_tail1())
            ),
            [["label", "d0"], ["quad-data", 0]],
            8192
        ]
    )
    ok, out, err = xat_exec_check(
    [comp, "--call", "xa-emit-elf-packed", "--args", args, "--out-elf", xat_path_join(td, name)],
    "",
    ("SecNet fake peer " + name)
)
    if al_truthy(ok):
        return None
    else:
        return out

# Hex-escape raw bytes as `\xHH` for bash `printf` in `/dev/tcp` handshake tests.
def xat_sec_net_esc_loop(s, i, n, acc):
    if (i >= n):
        return string_join(reverse(acc), "")
    else:
        c = al_at(s, i)
        return xat_sec_net_esc_loop(s, al_wrap((i + 1)), n, cons(("\\x" + xat_sec_net_hexd((c >> 4)) + xat_sec_net_hexd((c & 15))), acc))

# Raw (bash /dev/tcp) peer: read the 40-byte challenge, send `payload`, count what the listener sends back afterwards.
# stdout = "<80 hex chars of the challenge>\n<bytes received after payload>\n".
# !caps: !exec
def xat_sec_net_chat(port, payload):
    return head(tail(sys_exec(
        [
            "/bin/bash",
            "-c",
            ("exec 3<>/dev/tcp/127.0.0.1/" + str(port) + "; head -c 40 <&3 | od -An -tx1 | tr -d ' \\n'; echo; " + "printf '" + xat_sec_net_esc_loop(payload, 0, al_len(payload), None) + "' >&3; " + "timeout 4 cat <&3 | wc -c")
        ],
        ""
    )))

# Build a forged raw actor wire frame used in handshake replay and garbage-MAC probing.
def xat_sec_net_frame():
    payload = (bytes_byte(3) + bytes_u32(64) + "INJECTED-FROM-NETWORK-0123456789abcdefghijklmnopqrstuvwxyzABCDEF")
    return (bytes_u32(al_len(payload)) + bytes_u64(al_wrap((al_wrap((7 << 32)) + 1))) + payload)

# Run a SecNet client in an actor and report its exit code, stderr, and elapsed ms for timeout assertions.
# !caps: (!io !exec !actors)
def xat_sec_net_timed_client(bin, cookie, tag, port, parent, msgtag):
    t0 = sys_time_ns()
    res = xat_sec_net_client(bin, cookie, tag, port)
    return send(parent, [msgtag, [head(res), nth(2, res), xat_ms_since(t0)]])

# Assert mutual HMAC authentication: fake MAC rejected, cookie never on wire, replay/garbage MAC dropped, unique nonces, 5s timeout.
def xat_sec_net_hs_checks(acc, ck, chal1, chal2, cap, r0, rpl, dial, rwrong, rwrong2, w5_ok):
    w6 = assoc(sym("w6"), acc)
    f1 = assoc(sym("f1"), acc)
    c1 = assoc(sym("c1"), acc)
    return xat_first_err(
        [
            ("SecNet handshake: node-connect to a fake listener (forged server MAC) was accepted" if al_num_eq(head(r0), 0) else (None if al_truthy(xat_contains(nth(2, r0), "authentication")) else ("SecNet fake-listener error text: " + xat_trunc(nth(2, r0), 160)))),
            (
                None
                if al_num_eq(al_len(cap), 64)
                else ("SecNet fake listener should receive exactly Nc|MAC (64 bytes), got " + str(al_len(cap)))
            ),
            ("SecNet COOKIE LEAKED to a fake listener" if al_truthy(xat_contains(cap, ck)) else None),
            (
                None
                if (al_num_eq(al_len(rpl), 83) and al_truthy(xat_endswith(rpl, "\n0\n")))
                else ("SecNet replayed handshake got a reply / was accepted: " + xat_trunc(rpl, 120))
            ),
            ("SecNet listener reused its challenge nonce" if al_equal(chal1, chal2) else None),
            (
                None
                if (al_num_eq(al_len(dial), 83) and al_truthy(xat_endswith(dial, "\n0\n")))
                else ("SecNet garbage-MAC dialer got more than the challenge: " + xat_trunc(dial, 120))
            ),
            ("SecNet node-connect with the wrong cookie succeeded" if al_num_eq(head(rwrong), 0) else None),
            (
                "SecNet node-connect to a listener holding another cookie succeeded"
                if al_num_eq(head(rwrong2), 0)
                else None
            ),
            (
                None
                if al_truthy(xat_contains(nth(2, rwrong2), "authentication"))
                else ("SecNet wrong-listener-cookie error text: " + xat_trunc(nth(2, rwrong2), 160))
            ),
            w5_ok,
            (
                "SecNet wrong-cookie listener never finished"
                if (w6 is None)
                else (
                    lambda res:
                        (
                            None
                            if (al_num_eq(head(res), 0) and al_equal(xat_trim(head(tail(res))), "nil"))
                            else ("SecNet listener with a different cookie delivered/failed: " + xat_trunc(head(tail(res)), 160) + xat_trunc(nth(2, res), 160))
                        )
                )(head(tail(w6)))
            ),
            (
                "SecNet silent-listener connector result missing"
                if (c1 is None)
                else (
                    lambda rc, ms:
                        ("SecNet node-connect to a silent listener did not fail" if al_num_eq(rc, 0) else (("SecNet connector handshake timeout not ~5 s: " + str(ms) + " ms") if ((ms < 3500) or (ms > 7800)) else None))
                )(head(head(tail(c1))), nth(2, head(tail(c1))))
            ),
            ("SecNet silent fake listener result missing" if (f1 is None) else (None if al_equal(head(tail(head(tail(f1)))), "") else "SecNet connector sent bytes to a listener that never spoke (cookie/data leak)"))
        ]
    )

# Orchestrate fake peers and real listeners to verify the mutual HMAC-SHA256 TCP handshake end to end.
# !caps: (!io !exec !actors)
def xat_sec_net_hs(comp, bin, td):
    base = al_wrap((12000 + ((sys_time_ns() >> 7) % 6900)))
    pf0 = base
    pf1 = al_wrap((base + 1))
    p5 = al_wrap((base + 2))
    p6 = al_wrap((base + 3))
    ckb = ("sec-hs-cookie-" + str(sys_time_ns()) + "-")
    ck = (ckb + "A")
    ckw = (ckb + "W")
    me = self()
    e0 = xat_sec_net_mk_fake(comp, td, "sec_fake0", pf0, 0)
    e1 = xat_sec_net_mk_fake(comp, td, "sec_fake1", pf1, 1)
    if (not (e0 is None)):
        return e0
    elif (not (e1 is None)):
        return e1
    else:
        _f0 = spawn(xat_sec_net_srv_worker, [me, sym("f0"), [xat_path_join(td, "sec_fake0")]])
        _f1 = spawn(xat_sec_net_srv_worker, [me, sym("f1"), [xat_path_join(td, "sec_fake1")]])
        _w5 = spawn(
            xat_sec_net_srv_worker,
            [
                me,
                sym("w5"),
                xat_sec_net_argv(ck, None, bin, ["--call", "sec-net-srv", "--args", ("(" + str(p5) + " 20000)")])
            ]
        )
        _w6 = spawn(
            xat_sec_net_srv_worker,
            [
                me,
                sym("w6"),
                xat_sec_net_argv(ckw, None, bin, ["--call", "sec-net-srv", "--args", ("(" + str(p6) + " 6000)")])
            ]
        )
        keys = [
            ("0100007F:" + xat_sec_net_hex4(pf0) + " 00000000:0000 0A"),
            ("0100007F:" + xat_sec_net_hex4(pf1) + " 00000000:0000 0A"),
            ("0100007F:" + xat_sec_net_hex4(p5) + " 00000000:0000 0A"),
            ("0100007F:" + xat_sec_net_hex4(p6) + " 00000000:0000 0A")
        ]
        tcp = xat_sec_net_wait_listen(keys, 80)
        if (tcp is None):
            return "SecNet handshake test listeners did not come up"
        else:
            _c1 = spawn(xat_sec_net_timed_client, [bin, ck, "silent", pf1, me, sym("c1")])
            r0 = xat_sec_net_client(bin, ck, "to-fake", pf0)
            accf = xat_sec_net_collect([sym("f0")], None)
            cap = (lambda e: ("" if (e is None) else head(tail(head(tail(e))))))(assoc(sym("f0"), accf))
            rpl = xat_sec_net_chat(p5, (cap + xat_sec_net_frame()))
            dial = xat_sec_net_chat(p5, (xat_sec_kat_rep("Z", 64) + xat_sec_net_frame()))
            chal1 = al_sub(rpl, 0, (al_len(rpl) if (al_len(rpl) < 80) else 80))
            chal2 = al_sub(dial, 0, (al_len(dial) if (al_len(dial) < 80) else 80))
            rwrong = xat_sec_net_client(bin, (ckb + "B"), "bad-cookie", p5)
            rwrong2 = xat_sec_net_client(bin, ck, "to-wrong-listener", p6)
            _g = xat_sec_net_client(bin, ck, "good", p5)
            acc = xat_sec_net_collect([sym("w5"), sym("w6"), sym("f1"), sym("c1")], accf)
            return xat_sec_net_hs_checks(acc, ck, chal1, chal2, cap, r0, rpl, dial, rwrong, rwrong2, xat_sec_net_srv_ok(acc, sym("w5")))

# Find a top-level `(def name ...)` form by symbol in a parsed example file.
def xat_p5_find_def(forms, name):
    if (forms is None):
        return None
    else:
        form = head(forms)
        if (pairp(form) and al_eq(head(form), sym("def")) and al_eq(head(tail(form)), name)):
            return form
        else:
            return xat_p5_find_def(tail(forms), name)

# The callback's connection and send must both be inside xa-try, with the
# continuation outside it so service resumes after either operation fails.
# !caps: !fs-ro
def xat_check_p5_jit_callback(dir):
    example = xat_path_join(dir, "../examples/remote_jit_tcp.aln")
    server = xat_p5_find_def(parse_lisp(read_file(example)), sym("srv-loop"))
    dispatch = nth(4, server)
    request = nth(2, dispatch)
    body = nth(3, request)
    if (al_eq(head(dispatch), sym("recv-match")) and
        al_eq(head(head(request)), sym("jitreq")) and
        al_eq(head(body), sym("let*")) and
        al_equal(nth(2, body), [
            sym("xa-try"),
            [
                sym("lambda"),
                None,
                [sym("node-connect"), 2, "127.0.0.1", sym("reply-port")],
                [
                    sym("send"),
                    sym("reply-pid"),
                    [sym("jitresp"), [sym("quote"), sym("remote-jit-ok")], [sym("self")], sym("jit-ans")]
                ]
            ]
        ]) and
        al_equal(nth(3, body), [sym("srv-loop")])):
        return None
    else:
        return "Phase5 remote JIT must catch callback failures and resume receiving"

# Phase 5: run dialect, pure rejects, tooling, actors/TCP, remote-JIT callback check, and SecNet/KAT suites.
# !caps: (!io !fs !exec !actors)
def xat_run_phase5(cfg, td):
    t0 = sys_time_ns()
    comp = cfg.get("compiler")
    eval_bin = cfg.get("eval")
    return al_or(
        xat_first_err(
            [
                xat_run_phase5_dialect(comp, eval_bin, td),
                xat_check_pure_rejects(comp, td, [
                    ["defvar", "(defvar *g* 1)\n(defun f () *g*)\n", "Pure error"],
                    ["global-setq", "(defun f () (setq *x* 2))\n", "Pure error"],
                    ["captured-setq", "(defun f (n) (let ((x n)) (lambda (d) (setq x (+ x d)) x)))\n", "Pure error"],
                    ["while", "(defun f () (while t 1))\n", "Pure error"],
                    ["bang-pure", "(defun f (x) !pure x)\n", "Capability error"]
                ]),
                xat_run_phase5_tools(comp, td),
                xat_run_phase5_actors_tcp(comp, eval_bin, td),
                xat_check_p5_jit_callback(cfg.get("dir")),
                xat_sec_net_run(comp, eval_bin, td)
            ]
        ),
        lambda: xat_pass(
            t0,
            "Phase 5",
            ("Pass-5 pure-by-default dialect (vec/values/fx/case/HAMT/bytes), 5 legacy rejects, " + "--shake/--profile/xa-jit-call/--compile-daemon, " + "actors+5k ring+1MiB zero-copy eq=(t t t), 2-proc TCP remote JIT OK, " + "TCP transport loopback + mutual HMAC-SHA256 handshake (no cookie on the wire, replay/fake-peer rejected) + SHA-256/HMAC KATs OK")
        )
    )

# Verify Pass-6 OS and binary builtins (`sys-argv`, `sys-mkdir/stat/readdir/rename/unlink`, `sys-time-ns`, `sys-wall-seconds`, `sys-exec`, `bytes-u32/u64-at`).
# !caps: (!io !fs !exec)
def xat_verify_os_builtins(td):
    av = sys_argv()
    t1 = sys_time_ns()
    w1 = sys_wall_seconds()
    sub = xat_path_join(td, "os_sub")
    f1 = xat_path_join(sub, "f1.txt")
    f2 = xat_path_join(sub, "f2.txt")
    if ((pairp(av) is None) or (stringp(head(av)) is None)):
        return "Phase6 sys-argv invalid"
    elif (sys_mkdir(sub) is None):
        return "Phase6 sys-mkdir failed"
    else:
        st_d = sys_stat(sub)
        if ((st_d is None) or (nth(3, st_d) is None)):
            return "Phase6 sys-stat dir failed"
        else:
            write_file(f1, "hello-p6!")
            st_f = sys_stat(f1)
            rd = sys_readdir(sub)
            if ((st_f is None) or
                (not al_num_eq(head(st_f), 9)) or
                (head(tail(st_f)) <= 0) or
                (not (nth(3, st_f) is None))):
                return "Phase6 sys-stat file failed"
            elif ((not al_equal(xat_list_len(rd), 1)) or (not al_equal(head(rd), "f1.txt"))):
                return ("Phase6 sys-readdir mismatch: " + format_sexp(rd))
            elif (sys_rename(f1, f2) is None):
                return "Phase6 sys-rename failed"
            elif ((not (sys_stat(f1) is None)) or (sys_stat(f2) is None)):
                return "Phase6 sys-rename post-stat failed"
            elif (sys_unlink(f2) is None):
                return "Phase6 sys-unlink failed"
            elif (not (sys_stat(f2) is None)):
                return "Phase6 sys-unlink post-stat failed"
            else:
                t2 = sys_time_ns()
                w2 = sys_wall_seconds()
                ex_ok = sys_exec(["cat"], "pipe-ok-42")
                ex_fl = sys_exec(["false"], "")
                raw = bytes_concat([bytes_u32(305419896), bytes_u64(1147797409030816545), bytes_u64(18446744073709551615)])
                u32v = bytes_u32_at(raw, 0)
                u64a = bytes_u64_at(raw, 4)
                u64b = bytes_u64_at(raw, 12)
                if (not (numberp(t1) and (t1 > 0) and (t2 >= t1))):
                    return "Phase6 sys-time-ns non-monotonic"
                elif (not (numberp(w1) and (w1 > 1700000000) and (w2 >= w1) and ((w2 - w1) <= 60))):
                    return "Phase6 sys-wall-seconds invalid"
                elif (not (al_num_eq(head(ex_ok), 0) and
                    al_equal(head(tail(ex_ok)), "pipe-ok-42") and
                    al_equal(nth(2, ex_ok), ""))):
                    return "Phase6 sys-exec cat mismatch"
                elif (not al_num_eq(head(ex_fl), 1)):
                    return "Phase6 sys-exec false expected rc=1"
                elif (not (al_num_eq(u32v, 305419896) and
                    al_num_eq(u64a, 1147797409030816545) and
                    al_num_eq(u64b, 18446744073709551615))):
                    return "Phase6 bytes-u32-at / bytes-u64-at mismatch"
                else:
                    return None

# Forward each `[SKIP]` line a child self-test printed to the phase's skips.log under tool tag "=" (printed verbatim),
# so a skipped child check makes the phase PASS-WITH-SKIPS instead of vanishing behind its PASS.
# !caps: (!io !fs)
def xat_forward_child_skips(lines, td):
    if (lines is None):
        return None
    else:
        ln = xat_trim(head(lines))
        sk = xat_td_of(td)
        if (al_truthy(xat_startswith(ln, "[SKIP] ")) and (not al_equal(sk, ""))):
            print(("  " + ln))
            append_file((sk + "/skips.log"), ("=|" + al_sub(ln, 7, al_len(ln)) + "\n"))
        return xat_forward_child_skips(tail(lines), td)

# Run `alien-eval --self-test` when the evaluator binary is present; a missing binary is logged as a skip.
# !caps: (!io !fs !fs-ro !exec)
def xat_verify_eval_bin(eval_bin, td):
    if (al_equal(eval_bin, "") or (xat_stat_exists(eval_bin) is None)):
        xat_skip("alien-eval", "Phase 6 alien-eval --self-test", td)
        return (None, "eval:skip")
    else:
        ok, out, err = xat_exec_check([eval_bin, "--self-test"], "", "Phase6 eval --self-test")
        if al_truthy(ok):
            return (None, "eval:PASS")
        else:
            return (out, "eval:FAIL")

# Run `alien-link --self-test` (with this phase's compiler, its [SKIP] lines forwarded) plus cold, warm, and 1-file-edit
# incremental XAO link verification; a missing linker binary is logged as a skip.
# !caps: (!io !fs !exec)
def xat_verify_linker_bin(linker_bin, comp, td):
    if (al_equal(linker_bin, "") or (xat_stat_exists(linker_bin) is None)):
        xat_skip("alien-link", "Phase 6 alien-link --self-test and XAO links", td)
        return (None, "linker:skip")
    else:
        ok0, out0, err0 = xat_exec_check([linker_bin, "--self-test", "--compiler", comp], "", "Phase6 linker --self-test")
        if (ok0 is None):
            return (out0, "linker:FAIL")
        else:
            _sk = xat_forward_child_skips(xat_split_lines_loop(out0, 0, al_len(out0), None), td)
            xa = xat_put_file(
                td,
                "xao_a.aln",
                "(defun bias () 10)\n(defun-local h (x) (fx+ x 1))\n(defun fa (x) (fx+ (h x) (bias)))\n"
            )
            xb = xat_put_file(td, "xao_b.aln", "(defun-local h (x) (fx* x 2))\n(defun fb (x) (fx+ (fa x) (h x)))\n")
            xm = xat_put_file(td, "xao.manifest", (xa + "\n" + xb + "\n"))
            xc = xat_path_join(td, "xao_cache")
            xe = xat_path_join(td, "xao_linked_elf")
            ok1, out1, err1 = xat_exec_check(
    [
        linker_bin,
        "--manifest",
        xm,
        "--out-elf",
        xe,
        "--compiler",
        comp,
        "--cache-dir",
        xc,
        "--workers",
        "2"
    ],
    "",
    "Phase6 linker cold"
)
            if (ok1 is None):
                return (out1, "linker:FAIL")
            else:
                okr1, outr1, errr1 = xat_exec_check([xe, "--call", "fb", "--args", "(5)"], "", "Phase6 linker run1")
                if ((okr1 is None) or (not al_equal(xat_trim(outr1), "26"))):
                    return (("Phase6 linker run1 expected 26 got " + outr1), "linker:FAIL")
                else:
                    ok2, out2, err2 = xat_exec_check(
    [
        linker_bin,
        "--manifest",
        xm,
        "--out-elf",
        xe,
        "--compiler",
        comp,
        "--cache-dir",
        xc,
        "--workers",
        "2"
    ],
    "",
    "Phase6 linker warm"
)
                    if (ok2 is None):
                        return (out2, "linker:FAIL")
                    else:
                        write_file(xb, "(defun-local h (x) (fx* x 3))\n(defun fb (x) (fx+ (fa x) (h x)))\n")
                        ok3, out3, err3 = xat_exec_check(
    [
        linker_bin,
        "--manifest",
        xm,
        "--out-elf",
        xe,
        "--compiler",
        comp,
        "--cache-dir",
        xc,
        "--workers",
        "2"
    ],
    "",
    "Phase6 linker 1-edit"
)
                        if (ok3 is None):
                            return (out3, "linker:FAIL")
                        else:
                            okr2, outr2, errr2 = xat_exec_check([xe, "--call", "fb", "--args", "(5)"], "", "Phase6 linker run2")
                            if ((okr2 is None) or (not al_equal(xat_trim(outr2), "31"))):
                                return (("Phase6 linker run2 expected 31 got " + outr2), "linker:FAIL")
                            else:
                                return (None, "linker:PASS")

# Cross-module interface regression (structs, ADTs + match, uniqueness, static types, cache exactness)
# Replace the first occurrence of a substring in a string to synthesize incremental source edits.
def xat_replace_first(s, old, new):
    i = string_find(s, old, 0)
    if (i < 0):
        return s
    else:
        return (al_sub(s, 0, i) + new + al_sub(s, al_wrap((i + al_len(old))), al_len(s)))

# Construct the `alien-link --json` argument vector for cross-module XAO regression tests.
def xat_xm_link_argv(linker, comp, man, elf, cache):
    return [
        linker,
        "--manifest",
        man,
        "--out-elf",
        elf,
        "--compiler",
        comp,
        "--cache-dir",
        cache,
        "--workers",
        "2",
        "--json"
    ]

# Link must succeed and report exactly `want-umiss` user-object recompiles; returns nil or an error string
# !caps: !exec
def xat_xm_link(linker, comp, man, elf, cache, want_umiss, label):
    return xat_bind_ok(
        ok(out, err),
        xat_exec_check(xat_xm_link_argv(linker, comp, man, elf, cache), "", label),
        ((label + " expected user_misses=" + str(want_umiss) + " got: " + xat_trunc(out, 400)) if (al_truthy(want_umiss) and
            (not al_truthy(xat_contains(out, ("\"user_misses\": " + str(want_umiss) + ","))))) else None)
    )

# Execute a cross-module linked binary's 0-arg entry function and assert exact trimmed output.
# !caps: !exec
def xat_xm_run(elf, fn, want, label):
    ok, out, err = xat_exec_check([elf, "--call", fn, "--args", "()"], "", label)
    if ((ok is None) or (not al_equal(xat_trim(out), want))):
        return (label + " expected " + want + " got " + xat_trunc(out, 160))
    else:
        return None

# Assert that `alien-link` fails with expected error tokens on an invalid cross-module build.
# !caps: !exec
def xat_xm_reject(linker, comp, man, elf, cache, toks, label):
    return xat_expect_fail_tokens(xat_xm_link_argv(linker, comp, man, elf, cache), toks, label)

# Return cross-module base unit A defining structs, generic `Box`/`Opt`, ADT `E`, unique `mut`, and typed `fa`.
def xat_xm_a0():
    return string_join(
        [
            "(struct P (x any) (y any))",
            "(struct Q (a i64) (b i64))",
            "(struct V (x f64) (y f64))",
            "(struct (Box a) (v a))",
            "(data E (Lit (n i64)) (Neg (e E)) Zero)",
            "(data (Opt a) (Some (v a)) None)",
            "(def mut ((v !vec)) -> !vec (vec-set v 0 99))",
            "(def fa ((x i64)) -> i64 (+ x 1))",
            ""
        ],
        "\n"
    )

# Return cross-module consumer unit B exercising A's structs, ADTs, match, predicates, uniqueness, and generics.
def xat_xm_b():
    return string_join(
        [
            "(def tb ()",
            "  (let ((p (make-P 1 2)) (q (make-Q 3 4)) (v (make-V (f64 3) (f64 5))) (e (Neg (Lit 5))))",
            "    (+ (+ (P-x p) (Q-b q)) (+ (match e ((Neg (Lit n)) n) (_ 0)) (if (f64> (V-y v) (f64 2)) 100 0)))))",
            "(def tp () (if (and (P-p (make-P 1 2)) (and (E-p (Zero)) (Lit-p (Lit 1)))) 1 0))",
            "(def t2 () (vec-ref (mut (vec 1 2 3)) 0))",
            "(def tg () (let ((b (make-Box 7)) (o (Some 8))) (+ (Box-v b) (match o ((Some z) z) (None 0)))))",
            "(def tq ((q Q)) -> i64 (Q-a q))",
            "(def tqq () (tq (make-Q 9 1)))",
            ""
        ],
        "\n"
    )

# Verify cross-module XAO linking: structs/ADTs/generics/uniqueness, body-edit caching, interface invalidation, and cross-module type/uniqueness rejects.
# !caps: (!fs !exec)
def xat_verify_linker_xmod(linker_bin, comp, td):
    if (al_equal(linker_bin, "") or (xat_stat_exists(linker_bin) is None)):
        return None
    else:
        xa = xat_path_join(td, "xm_a.aln")
        xn = xat_path_join(td, "xm_n.aln")
        xm = xat_path_join(td, "xm.manifest")
        xc = xat_path_join(td, "xao_cache")
        xe = xat_path_join(td, "xm_elf")
        a0 = xat_xm_a0()
        xb = xat_put_file(td, "xm_b.aln", xat_xm_b())
        xd = xat_put_file(td, "xm_d.aln", "(def dd () 5)\n")
        xmn = xat_put_file(td, "xm_n.manifest", (xa + "\n" + xn + "\n"))
        write_file(xa, a0)
        write_file(xm, (xa + "\n" + xb + "\n" + xd + "\n"))
        return al_or(
            xat_xm_link(linker_bin, comp, xm, xe, xc, None, "Phase6 xmod cold"),
            lambda: al_or(
                xat_xm_run(xe, "tb", "110", "Phase6 xmod struct/ADT/match"),
                lambda: al_or(
                    xat_xm_run(xe, "tp", "1", "Phase6 xmod predicates"),
                    lambda: al_or(
                        xat_xm_run(xe, "t2", "99", "Phase6 xmod unique call"),
                        lambda: al_or(
                            xat_xm_run(xe, "tg", "15", "Phase6 xmod generic struct/data"),
                            lambda: al_or(
                                xat_xm_run(xe, "tqq", "9", "Phase6 xmod typed struct param"),
                                lambda: (write_file(xa, (a0 + ";; body-only edit\n(def fz () 3)\n")), al_or(
                                    xat_xm_link(linker_bin, comp, xm, xe, xc, 1, "Phase6 xmod 1-edit (body)"),
                                    lambda: al_or(
                                        xat_xm_run(xe, "tb", "110", "Phase6 xmod after body edit"),
                                        lambda: (write_file(
                                            xa,
                                            xat_replace_first(a0, "(struct P (x any) (y any))", "(struct P (x any) (y any) (z any))")
                                        ), al_or(
                                            xat_xm_reject(linker_bin, comp, xm, xe, xc, ["make-p"], "Phase6 xmod interface edit reaches B"),
                                            lambda: (write_file(xa, a0), al_or(
                                                xat_xm_link(linker_bin, comp, xm, xe, xc, 0, "Phase6 xmod revert reuses objects"),
                                                lambda: al_or(
                                                    xat_xm_run(xe, "tb", "110", "Phase6 xmod after revert"),
                                                    lambda: (write_file(xn, "(def t1 () (let ((s (vec 1 2 3))) (list (mut s) s)))\n"), al_or(
                                                        xat_xm_reject(linker_bin, comp, xmn, xe, xc, ["Uniqueness error"], "Phase6 xmod uniqueness (shared vec)"),
                                                        lambda: (write_file(xn, "(def t5 () (let ((f mut)) 1))\n"), al_or(
                                                            xat_xm_reject(linker_bin, comp, xmn, xe, xc, ["first-class"], "Phase6 xmod uniqueness (first-class)"),
                                                            lambda: (write_file(xn, "(def t6 () (fa \"str\"))\n"), al_or(
                                                                xat_xm_reject(linker_bin, comp, xmn, xe, xc, ["Type error"], "Phase6 xmod static type error"),
                                                                lambda: (write_file(xa, xat_replace_first(a0, "(def mut ((v !vec)) -> !vec", "(def mut ((v vec)) -> vec")), write_file(xn, "(def t1 () (let ((s (vec 1 2 3))) (list (mut s) s)))\n"), xat_xm_link(linker_bin, comp, xmn, xe, xc, None, "Phase6 xmod unique->plain signature change"))[-1]
                                                            ))[-1]
                                                        ))[-1]
                                                    ))[-1]
                                                )
                                            ))[-1]
                                        ))[-1]
                                    )
                                ))[-1]
                            )
                        )
                    )
                )
            )
        )

# Verify the standalone `alien` CLI compiles and runs a program; a missing CLI binary is logged as a skip.
# !caps: (!io !fs !exec)
def xat_verify_cli_bin(cli_bin, comp, td):
    if (al_equal(cli_bin, "") or (xat_stat_exists(cli_bin) is None)):
        xat_skip("alien", "Phase 6 alien CLI ELF run", td)
        return (None, "cli:skip")
    else:
        src = xat_put_file(
            td,
            "cli_demo.aln",
            ("(defun sq-sum (n acc) (if (<= n 0) acc (sq-sum (- n 1) (+ acc (* n n)))))\n" + "(def wall-clo () -> i64 (!io !dyn) (let* ((f sys-wall-seconds) (w (funcall f))) (if (fx> w 1700000000) 1 0)))\n")
        )
        ok1, out1, err1 = xat_exec_check(
    [cli_bin, "--native-compiler", comp, "--file", src, "--run", "sq-sum", "--args", "(100 0)"],
    "",
    "Phase6 cli ELF"
)
        if ((ok1 is None) or (not al_equal(xat_last_nonempty_line(out1), "338350"))):
            return (("Phase6 cli ELF mismatch: " + out1), "cli:FAIL")
        else:
            ok2, out2, err2 = xat_exec_check(
    [cli_bin, "--native-compiler", comp, "--file", src, "--run", "wall-clo"],
    "",
    "Phase6 cli wall-clo ELF"
)
            if ((ok2 is None) or (not al_equal(xat_last_nonempty_line(out2), "1"))):
                return (("Phase6 cli wall-clo mismatch: " + out2), "cli:FAIL")
            else:
                return (None, "cli:PASS")

# Phase 6: verify Pass-6 OS/binary builtins, `alien-eval`, `alien-link` (+ cross-module), and `alien` CLI integration.
# !caps: (!io !fs !exec)
def xat_run_phase6(cfg, td):
    t0 = sys_time_ns()
    comp = cfg.get("compiler")
    return al_or(
        xat_verify_os_builtins(td),
        lambda: xat_bind_err(
            e_ev(s_ev),
            xat_verify_eval_bin(cfg.get("eval"), td),
            xat_bind_err(
                e_lk(s_lk),
                xat_verify_linker_bin(cfg.get("linker"), comp, td),
                xat_bind_err(
                    e_cl(s_cl),
                    xat_verify_cli_bin(cfg.get("cli"), comp, td),
                    al_or(
                        xat_verify_linker_xmod(cfg.get("linker"), comp, td),
                        lambda: xat_pass(
                            t0,
                            "Phase 6",
                            ("10/10 Pass-6 OS/binary builtins OK, " + s_ev + ", " + s_lk + "+xmod, " + s_cl)
                        )
                    )
                )
            )
        )
    )

# First half of the Phase 7 fixture string list: structs, repeat helpers, SSE2 scanners, slice+GC and HAMT.
# local
def xat_p7_v2_src_a():
    return [
        "(defstruct p7-pt x y)",
        "(defstruct p7-box tag val)",
        "(defun p7-rep-loop (s k acc) (if (fx<= k 0) (bytes-concat acc) (p7-rep-loop s (fx- k 1) (cons s acc))))",
        "(defun p7-rep (s k) (p7-rep-loop s k nil))",
        "(defun p7-churn (n acc) (if (fx<= n 0) (car acc) (p7-churn (fx- n 1) (cons (list n (string-append \"g\" (number-to-string n))) nil))))",
        "(defun p7-sse ()",
        "  (let* ((ws70 (p7-rep \" \" 70))",
        "         (ws-long (string-append ws70 \"atom;end\"))",
        "         (a72 (p7-rep \"x\" 72))",
        "         (sa-long (string-append a72 \";comment\"))",
        "         (fb-long (string-append (p7-rep \"a\" 65) \"Z\" (p7-rep \"b\" 10)))",
        "         (b (bytes-concat (list (bytes-u64 123456789012345) (bytes-u64 -42) (bytes-u64 18446744073709551615) (bytes-u64 9223372036854775808)))))",
        "    (list",
        "      (bytes-skip-ws \"  \\t\\nhello\" 0)",
        "      (bytes-skip-ws \"  \\t\\nhello\" 4)",
        "      (bytes-skip-ws \"   \\t\\r\\n\" 0)",
        "      (bytes-skip-ws ws-long 0)",
        "      (bytes-skip-ws ws-long 15)",
        "      (bytes-skip-ws ws70 0)",
        "      (bytes-scan-atom \"hello-world(1)\" 0)",
        "      (bytes-scan-atom \"  foo)bar\" 2)",
        "      (bytes-scan-atom \"(abc)\" 0)",
        "      (bytes-scan-atom \"plain\" 0)",
        "      (bytes-scan-atom sa-long 0)",
        "      (bytes-scan-atom sa-long 50)",
        "      (bytes-scan-atom a72 0)",
        "      (bytes-find-byte \"hello!\" 0 111)",
        "      (bytes-find-byte \"hello!\" 5 111)",
        "      (bytes-find-byte \"hello!\" 0 122)",
        "      (bytes-find-byte fb-long 0 90)",
        "      (bytes-find-byte fb-long 65 90)",
        "      (bytes-find-byte fb-long 66 90)",
        "      (bytes-find-byte fb-long 0 113)",
        "      (bytes-i64-at b 0)",
        "      (bytes-i64-at b 8)",
        "      (bytes-i64-at b 16)",
        "      (bytes-i64-at b 24))))",
        "(defun p7-slice ()",
        "  (let* ((dyn (string-append (p7-rep \"X\" 40) \"FooBarBaz\" (p7-rep \"Y\" 40)))",
        "         (s1 (slice dyn 38 52))",
        "         (s2 (slice s1 2 11))",
        "         (s3 (slice s2 3 6))",
        "         (s0 (slice s2 0 0))",
        "         (sch (slice s2 0 1))",
        "         (_gc (p7-churn 12000 nil)))",
        "    (list",
        "      (slicep s2) (slicep dyn) (slicep nil)",
        "      (slice-len s0) (slice-len s1) (slice-len s2) (slice-len s3)",
        "      (slice-ref s2 0) (slice-ref s2 8) (slice-ref s2 -1) (slice-ref s2 -9)",
        "      (slice-to-string s0) (slice-to-string sch) (slice-to-string s3)",
        "      (eq (slice-to-symbol s3) 'bar)",
        "      (eq (slice-to-symbol (slice s2 0 3)) 'foo)",
        "      (slice-eq s3 \"Bar\")",
        "      (slice-eq \"Bar\" s3)",
        "      (slice-eq s3 (slice \"zzBarww\" 2 5))",
        "      (slice-eq s3 \"Baz\")",
        "      (slice-eq s2 s3)",
        "      (equal s3 (slice \"zzBarww\" 2 5)))))",
        "(defun p7-hamt-build (i n m) (if (fx>= i n) m (p7-hamt-build (fx+ i 1) n (map-put m (string-append \"k\" (number-to-string i)) (fx* i i)))))",
        "(defun p7-hamt-sum (i n m acc) (if (fx>= i n) acc (p7-hamt-sum (fx+ i 1) n m (fx+ acc (map-get m (string-append \"k\" (number-to-string i)))))))",
        "(defun p7-hamt-del-evens (i n m) (if (fx>= i n) m (p7-hamt-del-evens (fx+ i 2) n (map-del m (string-append \"k\" (number-to-string i))))))",
        "(defun p7-hamt ()",
        "  (let* ((m500 (p7-hamt-build 0 500 (make-map)))",
        "         (tot (p7-hamt-sum 0 500 m500 0))",
        "         (m250 (p7-hamt-del-evens 0 500 m500))",
        "         (m-noop (map-put m500 \"k42\" 1764))",
        "         (ma (map-put (make-map) 'alpha 123))",
        "         (ma-noop (map-put ma 'alpha 123))",
        "         (ma-diff (map-put ma 'alpha 124))",
        "         (mp (map-from-pairs (list (cons 'x 10) (cons \"y\" 20) (cons 'x 77))))",
        "         (me (map-from-pairs nil))",
        "         (mm (map-merge (map-from-pairs '((a . 1) (b . 2))) (map-from-pairs '((b . 99) (c . 3))))))",
        "    (list",
        "      (map-len m500) tot (map-len m250)",
        "      (map-has m250 \"k0\") (map-has m250 \"k498\") (map-get m250 \"k499\")",
        "      (map-len m500) (map-get m500 \"k100\")",
        "      (eq m500 m-noop) (eq ma ma-noop) (eq ma ma-diff)",
        "      (map-len mp) (map-get mp 'x) (map-get mp \"y\") (map-len me)",
        "      (map-len mm) (map-get mm 'a) (map-get mm 'b) (map-get mm 'c)",
        "      (equal (map-merge mm (make-map)) mm))))"
    ]

# Second half of the Phase 7 fixture string list: f64, match, pvec, pmap and 8-actor sys-exec probes.
# local
def xat_p7_v2_src_b():
    return [
        "(defun p7-f64 ()",
        "  (let* ((v0 (f64-vec-from-list nil))",
        "         (va (f64-vec-from-list (list (f64 \"1.5\") 2 (f64 \"-3.0\"))))",
        "         (vb (f64-vec-from-list (list 4 (f64 \"5.0\") 6))))",
        "    (list",
        "      (f64p (f64 5)) (f64p 5) (f64p \"5.0\")",
        "      (f64->str (f64 42)) (f64->str (f64 \"-3.25\"))",
        "      (f64->int (f64 \"3.75\")) (f64->int (f64 \"-3.75\"))",
        "      (f64->str (f64+ (f64 \"1.5\") (f64 \"2.25\")))",
        "      (f64->str (f64- (f64 10) (f64 \"3.5\")))",
        "      (f64->str (f64* (f64 \"2.5\") (f64 4)))",
        "      (f64->str (f64/ (f64 9) (f64 4)))",
        "      (f64->str (f64sqrt (f64 \"2.25\")))",
        "      (f64< (f64 \"1.5\") (f64 \"2.0\")) (f64< (f64 \"2.0\") (f64 \"1.5\"))",
        "      (f64> (f64 \"2.0\") (f64 \"1.5\")) (f64> (f64 \"1.5\") (f64 \"2.0\"))",
        "      (f64= (f64 \"3.5\") (f64+ (f64 1) (f64 \"2.5\"))) (f64= (f64 1) (f64 2))",
        "      (equal (f64 \"3.5\") (f64+ (f64 1) (f64 \"2.5\")))",
        "      (f64-vec-len v0) (f64-vec-len va)",
        "      (f64->str (f64-vec-ref va 0)) (f64->str (f64-vec-ref va 2))",
        "      (f64->str (f64-vec-dot va vb)))))",
        "(defun p7-match-sum (xs acc) (match xs (nil acc) ((cons h tl) (p7-match-sum tl (fx+ acc h)))))",
        "(defun p7-match-cnt (n acc) (match n (0 acc) (_ (p7-match-cnt (fx- n 1) (fx+ acc 1)))))",
        "(defun p7-struct-match ()",
        "  (let* ((p1 (make-p7-pt 10 20))",
        "         (p2 (p7-pt-with-x p1 99))",
        "         (bx (make-p7-box 'ok p1)))",
        "    (list",
        "      (p7-pt-p p1) (p7-pt-p '(1 2))",
        "      (p7-pt-x p1) (p7-pt-y p1) (p7-pt-x p2) (p7-pt-y p2)",
        "      (match bx ((p7-box 'ok (p7-pt a b)) (fx+ a b)) (_ -1))",
        "      (match '(10 20 30) ((list a b c) (fx+ a (fx* b c))) (_ 0))",
        "      (match '(7 8 9) ((cons h (cons m _)) (fx+ h m)) (_ 0))",
        "      (match 'unmatched ((list x) x) (_ 'wild-hit))",
        "      (p7-match-sum '(1 2 3 4 5 6 7 8 9 10) 0)",
        "      (p7-match-cnt 100000 0))))",
        "(defun p7-pvec-build (i n pv) (if (fx>= i n) pv (p7-pvec-build (fx+ i 1) n (pvec-push pv i))))",
        "(defun p7-pvec ()",
        "  (let* ((pv0 (pvec-empty))",
        "         (pv1 (p7-pvec-build 0 1500 pv0))",
        "         (pv2 (pvec-set pv1 500 999999))",
        "         (pv3 (pvec-set pv2 -1 888888)))",
        "    (list",
        "      (pvecp pv0) (pvecp #(1 2)) (pvecp nil)",
        "      (pvec-len pv0) (pvec-len pv1) (pvec-len pv3)",
        "      (pvec-ref pv1 0) (pvec-ref pv1 31) (pvec-ref pv1 32)",
        "      (pvec-ref pv1 500) (pvec-ref pv1 1023) (pvec-ref pv1 1024)",
        "      (pvec-ref pv1 1055) (pvec-ref pv1 1056) (pvec-ref pv1 1499)",
        "      (pvec-ref pv1 -1) (pvec-ref pv1 -1500)",
        "      (pvec-ref pv2 500) (pvec-ref pv2 1499)",
        "      (pvec-ref pv3 500) (pvec-ref pv3 -1))))",
        "(defun p7-row-add10 (row) (if (null row) nil (cons (fx+ (car row) 10) (p7-row-add10 (cdr row)))))",
        "(defun p7-pmap () !actors",
        "  (list",
        "    (pmap (lambda (x) (fx* x x)) '(1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16))",
        "    (pmap p7-row-add10 '((1 2 3 4) (5 6 7 8) (9 10 11 12) (13 14 15 16)))",
        "    (pmap (lambda (x) (fx+ x 1)) nil)",
        "    (pmap (lambda (x) (fx+ x 1)) '(41))))",
        "(defun p7-exec-loop (id k) !exec",
        "  (if (fx<= k 0) t",
        "    (let* ((pay (string-append \"w\" (number-to-string id) \"-\" (number-to-string k)))",
        "           (res (sys-exec (list \"cat\") pay)))",
        "      (if (and (fx= (car res) 0) (equal (cadr res) pay) (equal (nth 2 res) \"\"))",
        "        (p7-exec-loop id (fx- k 1)) nil))))",
        "(defun p7-exec-worker (parent id) (!actors !exec) (send parent (cons id (p7-exec-loop id 4))))",
        "(defun p7-spawn8 (me i) (!actors !exec) (if (fx>= i 8) nil (progn (spawn p7-exec-worker (list me i)) (p7-spawn8 me (fx+ i 1)))))",
        "(defun p7-collect8 (rem okc) !actors (if (fx<= rem 0) okc (let ((m (recv))) (p7-collect8 (fx- rem 1) (if (cdr m) (fx+ okc 1) okc)))))",
        "(defun p7-exec-actors () (!actors !exec) (let ((me (self))) (p7-spawn8 me 0) (let ((n (p7-collect8 8 0))) (list (fx= n 8) n))))"
    ]

# Return the Phase 7 Wave 1-3 fixture testing SSE2 scanners, slices+GC, HAMT, f64, `defstruct`+`match`, 32-way `pvec`, `pmap`, and 8-actor `sys-exec`.
def xat_p7_v2_src():
    return string_join(append(xat_p7_v2_src_a(), xat_p7_v2_src_b()), "\n")

# Verify every Phase 7 feature call matches expected output under both normal heap and 64KB GC.
# !caps: !exec
def xat_check_p7_calls(bp, calls):
    if (calls is None):
        return None
    else:
        c = head(calls)
        fn = head(c)
        exp = head(tail(c))
        ok1, out1, err1 = xat_exec_check([bp, "--call", fn], "", ("P7 AOT " + fn))
        if ((ok1 is None) or (not al_equal(xat_trim(out1), exp))):
            return ("Phase7 AOT " + fn + " mismatch:\n  GOT=" + xat_trim(out1) + "\n  EXP=" + exp)
        else:
            ok2, out2, err2 = xat_exec_check([bp, "--gc-size", "65536", "--call", fn], "", ("P7 GC64K " + fn))
            if ((ok2 is None) or (not al_equal(xat_trim(out2), exp))):
                return ("Phase7 GC64K " + fn + " mismatch:\n  GOT=" + xat_trim(out2) + "\n  EXP=" + exp)
            else:
                return xat_check_p7_calls(bp, tail(calls))

# Phase 7: compile and verify all Wave 1-3 Alien v2 runtime capabilities, static/objdump checks, and slice GC survival.
# !caps: (!io !fs !exec)
def xat_run_phase7(cfg, td):
    t0 = sys_time_ns()
    comp = cfg.get("compiler")
    lp = xat_put_file(td, "p7_v2.aln", xat_p7_v2_src())
    bp = xat_path_join(td, "p7_v2_elf")
    return al_or(
        xat_compile_elf(comp, "xa-compile-air-m4b-elf-packed", lp, bp, "Phase7 v2"),
        lambda: al_or(
            xat_first_err([xat_check_ldd_static(bp, "Phase7 ELF64"), xat_check_objdump_elf(bp, "Phase7 ELF64")]),
            lambda: (
                lambda exp_sse:
                    (
                        lambda exp_sl:
                            (
                                lambda exp_hm:
                                    (
                                        lambda exp_f64:
                                            (
                                                lambda exp_sm:
                                                    (
                                                        lambda exp_pv:
                                                            (
                                                                lambda exp_pm:
                                                                    (
                                                                        lambda exp_ex:
                                                                            al_or(
                                                                                xat_check_p7_calls(bp, [
                                                                                    ["p7-sse", exp_sse],
                                                                                    ["p7-slice", exp_sl],
                                                                                    ["p7-hamt", exp_hm],
                                                                                    ["p7-f64", exp_f64],
                                                                                    ["p7-struct-match", exp_sm],
                                                                                    ["p7-pvec", exp_pv],
                                                                                    ["p7-pmap", exp_pm],
                                                                                    ["p7-exec-actors", exp_ex]
                                                                                ]),
                                                                                lambda: (
                                                                                    lambda ok_g, out_g, err_g:
                                                                                        (
                                                                                            ("Phase7 slice GC64K stats mismatch: " + out_g)
                                                                                            if ((ok_g is None) or (not al_equal(xat_trim(out_g), exp_sl)))
                                                                                            else (
                                                                                                lambda gc_n:
                                                                                                    (
                                                                                                        ("Phase7 slice expected >=3 GCs, got " + str(gc_n))
                                                                                                        if (gc_n < 3)
                                                                                                        else xat_pass(
                                                                                                            t0,
                                                                                                            "Phase 7",
                                                                                                            ("Wave 1-3 pure-by-default + " + xat_objdump_note() + ": SSE2, slice+GC(" + str(gc_n) + "), " + "HAMT(eq-noop/merge), f64+vec, defstruct+match(100k TCO), " + "pvec(1500), pmap(pool+nested), 8-actor sys-exec OK")
                                                                                                        )
                                                                                                    )
                                                                                            )(xat_extract_int_after(err_g, "GC_COLLECTIONS="))
                                                                                        )
                                                                                )(*(xat_exec_check(
                                                                                        [bp, "--gc-size", "65536", "--gc-stats", "--call", "p7-slice"],
                                                                                        "",
                                                                                        "Phase7 slice GC stats"
                                                                                    )))
                                                                            )
                                                                    )("(t 8)")
                                                            )("((1 4 9 16 25 36 49 64 81 100 121 144 169 196 225 256) ((11 12 13 14) (15 16 17 18) (19 20 21 22) (23 24 25 26)) nil (42))")
                                                    )("(t nil nil 0 1500 1500 0 31 32 500 1023 1024 1055 1056 1499 1499 0 999999 1499 999999 888888)")
                                            )("(t nil 10 20 99 20 30 610 15 wild-hit 55 100000)")
                                    )("(t nil nil \"42.0\" \"-3.25\" 3 -3 \"3.75\" \"6.5\" \"10.0\" \"2.25\" \"1.5\" t nil t nil t nil t 0 3 \"1.5\" \"-3.0\" \"-2.0\")")
                            )("(500 41541750 250 nil nil 249001 500 10000 t t nil 2 77 20 0 3 1 99 3 t)")
                    )("(t nil nil 0 14 9 3 70 122 122 70 \"\" \"F\" \"Bar\" t t t t t nil nil t)")
            )("(4 4 6 70 70 70 11 5 0 5 72 72 72 4 -1 -1 65 65 -1 -1 123456789012345 -42 -1 -9223372036854775808)")
        )
    )

# Return the Phase 8 -O2 differential fixture exercising leaf TCO, escape slices, FBIP spine reuse, `mv-let`, 6-arg TCO, cons batching, and peel inlining.
def xat_p8_o2_src():
    return string_join(
        [
            "(defun o2-make-alist (n acc)",
            "  (if (fx<= n 0) acc",
            "    (o2-make-alist (fx- n 1)",
            "      (cons (cons (string-to-symbol (string-append \"k\" (number-to-string n))) (fx* n 3)) acc))))",
            "(defun o2-lenv-find (key env)",
            "  (if (null env) nil",
            "    (if (eq (car (car env)) key)",
            "      (cdr (car env))",
            "      (o2-lenv-find key (cdr env)))))",
            "(defun o2-sum-bytes (s i n acc)",
            "  (if (fx>= i n) acc",
            "    (o2-sum-bytes s (fx+ i 1) n (fx+ acc (char-code-at s i)))))",
            "(defun o2-swap-loop (n a b)",
            "  (if (fx<= n 0) (list a b)",
            "    (o2-swap-loop (fx- n 1) b (fx+ a 1))))",
            "(defun o2-slice-sym (s i j)",
            "  (let ((sl (slice s i j)))",
            "    (slice-to-symbol sl)))",
            "(defun o2-slice-branch (s i j flag tbl)",
            "  (let ((sl (slice s i j)))",
            "    (if flag (slice-to-symbol sl) (map-get tbl sl))))",
            "(defun o2-slice-sink (s i j tbl val)",
            "  (let ((sl (slice s i j)))",
            "    (if (map-has tbl sl)",
            "      (map-get tbl sl)",
            "      (let ((m2 (map-put tbl sl val)))",
            "        (list (map-len m2) (map-get m2 (substring s i j)))))))",
            "(defun o2-slice-eq-check (s i j)",
            "  (let ((sl (slice s i j)))",
            "    (list (slice-eq sl \"Gamma\") (slice-eq \"Gamma\" sl) (slice-eq sl \"Delta\"))))",
            "(defun-local o2-fbip-loop (n stk acc)",
            "  (if (fx<= n 0)",
            "    (list acc (car (car stk)))",
            "    (if (fx= (fxmod n 3) 0)",
            "      (o2-fbip-loop (fx- n 1) (cons nil stk) (fx+ acc 1))",
            "      (o2-fbip-loop (fx- n 1) (cons (cons n (car stk)) (cdr stk)) (fx+ acc (fxmod n 7))))))",
            "(defun-local o2-fbip-nil-guard (n stk acc)",
            "  (if (fx<= n 0)",
            "    (list acc (car stk))",
            "    (o2-fbip-nil-guard (fx- n 1) (cons n (cdr stk)) (fx+ acc n))))",
            "(defun o2-mv-leaf (x)",
            "  (if (fx< x 0)",
            "    (error \"o2-mv-leaf: negative\")",
            "    (values (fx+ x 1) (fx* x 2) (fx- x 3))))",
            "(defun o2-mv3 (x)",
            "  (if (fx= x 0)",
            "    (values 0 0 0)",
            "    (o2-mv-leaf x)))",
            "(defun o2-mv-use (x)",
            "  (mv-let (a b c) (o2-mv3 x)",
            "    (list a b c)))",
            "(defun o2-tco6 (n idx a b c d)",
            "  (if (fx<= n 0)",
            "    (list idx a b c d)",
            "    (let* ((p (cons (fx+ n a) (fx+ idx b)))",
            "           (u (car p))",
            "           (v (cdr p)))",
            "      (o2-tco6 (fx- n 1) (fx+ idx (fxmod (fx+ u v) 7)) a b c d))))",
            "(defun o2-cons-batch (n acc)",
            "  (if (fx<= n 0)",
            "    (list (car (car acc)) (cdr (car acc)) (car (cdr acc)))",
            "    (o2-cons-batch (fx- n 1) (cons (cons n (fx+ n 1)) (cons (fx* n 2) acc)))))",
            "(defun o2-skip-line (s i n)",
            "  (if (fx>= i n) i",
            "    (if (fx= (char-code-at s i) 10) (fx+ i 1)",
            "      (o2-skip-line s (fx+ i 1) n))))",
            "(defun o2-skip-ws (s i n)",
            "  (if (fx>= i n) i",
            "    (let ((c (char-code-at s i)))",
            "      (if (or (fx= c 32) (or (fx= c 9) (or (fx= c 10) (fx= c 13))))",
            "        (o2-skip-ws s (fx+ i 1) n)",
            "        (if (fx= c 59)",
            "          (o2-skip-ws s (o2-skip-line s (fx+ i 1) n) n)",
            "          i)))))",
            "(defun o2-run-all ()",
            "  (let* ((env (o2-make-alist 50 nil))",
            "         (tbl0 (map-put (map-put (make-map) \"Alpha\" 123) \"Gamma\" 456))",
            "         (tbls (map-put (map-put (make-map) (slice \"zzAlphaww\" 2 7) 888) (slice \"qqGammaee\" 2 7) 999))",
            "         (s-ws \"  \\t; skip comment\\n  ; second\\n  target\")",
            "         (pos (o2-skip-ws s-ws 0 (string-length s-ws))))",
            "    (list",
            "      (o2-lenv-find 'k1 env) (o2-lenv-find 'k25 env) (o2-lenv-find 'k50 env) (o2-lenv-find 'nope env)",
            "      (o2-sum-bytes \"Hello-O2!\" 0 9 0)",
            "      (o2-swap-loop 101 10 20)",
            "      (eq (o2-slice-sym \"xxAlphayy\" 2 7) 'alpha)",
            "      (eq (o2-slice-branch \"xxAlphayy\" 2 7 t tbl0) 'alpha)",
            "      (o2-slice-branch \"xxAlphayy\" 2 7 nil tbl0)",
            "      (o2-slice-branch \"xxAlphayy\" 2 7 nil tbls)",
            "      (o2-slice-branch \"xxMissing\" 2 9 nil tbls)",
            "      (o2-slice-sink \"xxAlphayy\" 2 7 tbl0 99)",
            "      (o2-slice-sink \"xxBetayy\" 2 6 tbl0 777)",
            "      (o2-slice-eq-check \"zzGammaww\" 2 7)",
            "      (o2-fbip-loop 5000 (list nil) 0)",
            "      (o2-fbip-nil-guard 10 nil 0)",
            "      (o2-mv-use 0)",
            "      (o2-mv-use 7)",
            "      (o2-tco6 200 1 11 22 33 44)",
            "      (o2-cons-batch 4000 nil)",
            "      pos",
            "      (substring s-ws pos (string-length s-ws)))))"
        ],
        "\n"
    )

# Verify `alien -O2` produces a binary whose output matches the Phase 8 differential baseline.
# !caps: (!fs-ro !exec)
def xat_verify_cli_o2(cli_bin, comp, lp, bp_cli, exp_out):
    if (al_equal(cli_bin, "") or (xat_stat_exists(cli_bin) is None)):
        return (None, "cli-o2:skip")
    else:
        ok1, out1, err1 = xat_exec_check(
    [cli_bin, "--native-compiler", comp, "--file", lp, "-O2", "--out-elf", bp_cli],
    "",
    "Phase8 cli -O2 build"
)
        if (ok1 is None):
            return (("Phase8 cli -O2 build failed: " + out1), "cli-o2:FAIL")
        else:
            ok2, out2, err2 = xat_exec_check([bp_cli, "--call", "o2-run-all"], "", "Phase8 cli -O2 run")
            if ((ok2 is None) or (not al_equal(xat_trim(out2), exp_out))):
                return (("Phase8 cli -O2 parity mismatch:\n  GOT=" + xat_trim(out2) + "\n  EXP=" + exp_out), "cli-o2:FAIL")
            else:
                return (None, "cli-o2:PASS")

# Phase 8: compile the -O2 suite at -O1 and -O2 and verify exact `-O1 == -O2 == GC64K == cli -O2` parity plus objdump.
# !caps: (!io !fs !exec)
def xat_run_phase8(cfg, td):
    t0 = sys_time_ns()
    comp = cfg.get("compiler")
    cli_bin = cfg.get("cli")
    lp = xat_put_file(td, "p8_o2.aln", xat_p8_o2_src())
    bp1 = xat_path_join(td, "p8_o1_elf")
    bp2 = xat_path_join(td, "p8_o2_elf")
    bp_cli = xat_path_join(td, "p8_cli_o2_elf")
    ce1 = xat_compile_elf(comp, "xa-compile-air-m4b-elf-packed", lp, bp1, "Phase8 -O1")
    ce2 = xat_compile_elf(comp, "xa-compile-air-m4b-elf-o2", lp, bp2, "Phase8 -O2")
    return al_or(
        xat_first_err([ce1, ce2]),
        lambda: al_or(
            xat_first_err([xat_check_ldd_static(bp2, "Phase8 -O2 ELF64"), xat_check_objdump_elf(bp2, "Phase8 -O2 ELF64")]),
            lambda: xat_bind_ok(
                ok1(out1, err1),
                xat_exec_check([bp1, "--call", "o2-run-all"], "", "Phase8 -O1 run"),
                xat_bind_ok(
                    ok2(out2, err2),
                    xat_exec_check([bp2, "--call", "o2-run-all"], "", "Phase8 -O2 run"),
                    (
                        lambda s1, s2:
                            (
                                ("Phase8 -O1 vs -O2 parity mismatch:\n  O1=" + s1 + "\n  O2=" + s2)
                                if (not al_equal(s1, s2))
                                else (
                                    lambda ok1g, out1g, err1g:
                                        (
                                            ("Phase8 -O1 GC64K mismatch: " + out1g)
                                            if ((ok1g is None) or (not al_equal(xat_trim(out1g), s1)))
                                            else (
                                                lambda ok2g, out2g, err2g:
                                                    (
                                                        ("Phase8 -O2 GC64K mismatch: " + out2g)
                                                        if ((ok2g is None) or (not al_equal(xat_trim(out2g), s1)))
                                                        else xat_bind_err(
                                                            e_cli(s_cli),
                                                            xat_verify_cli_o2(cli_bin, comp, lp, bp_cli, s1),
                                                            (
                                                                lambda gc_n, ms:
                                                                    (print(("  [PASS] Phase 8 (" + str(ms) + " ms): " + "-O1 == -O2 exact parity + " + xat_objdump_note() + " + GC64K(" + str(gc_n) + "): " + "leaf-TCO, escape-slice, FBIP(5000+nil-guard), mv3, tco6, cons2, peel-inline, " + s_cli)), None)[-1]
                                                            )(xat_extract_int_after(err2g, "GC_COLLECTIONS="), xat_ms_since(t0))
                                                        )
                                                    )
                                            )(*(xat_exec_check(
                                                    [bp2, "--gc-size", "65536", "--gc-stats", "--call", "o2-run-all"],
                                                    "",
                                                    "Phase8 -O2 GC64K"
                                                )))
                                        )
                                )(*(xat_exec_check([bp1, "--gc-size", "65536", "--call", "o2-run-all"], "", "Phase8 -O1 GC64K")))
                            )
                    )(xat_trim(out1), xat_trim(out2))
                )
            )
        )
    )

# Return the Phase 9 gradual-typing fixture exercising typed structs, unboxed f64 ops, polymorphic `len`/`at`/`put`/`str`/`sym`/`int`, and dynamic ops.
def xat_p9_types_src():
    return string_join(
        [
            "(defstruct pt2 (x i64) (y i64))",
            "(defstruct vec3 (x f64) (y f64) (z f64))",
            "(defstruct box1 (val i64))",
            "(defstruct leg2 (a b))",
            "(struct seg (s str) (a i64) (b i64))",
            "(defun p9-add-i64 ((a i64) (b i64)) -> i64 (fx+ a b))",
            "(defun-local p9-str-sum ((s str) (i i64) (n i64) (acc i64)) -> i64",
            "  (if (fx>= i n) acc",
            "    (p9-str-sum s (fx+ i 1) n (fx+ acc (char-code-at s i)))))",
            "(defun p9-dot3 ((a vec3) (b vec3)) -> f64",
            "  (f64+ (f64* (vec3-x a) (vec3-x b))",
            "        (f64+ (f64* (vec3-y a) (vec3-y b))",
            "              (f64* (vec3-z a) (vec3-z b)))))",
            "(def- p9-f64-overload ((a vec3) (b vec3)) -> f64",
            "  (+ (* (vec3-x a) (vec3-x b)) (* (vec3-y a) (vec3-y b)) (* (vec3-z a) (vec3-z b))))",
            "(def- p9-f64-ops ((x f64) (y f64))",
            "  (list (int (+ x y)) (int (- x y)) (int (* x y)) (int (/ x y))",
            "        (< x y) (> x y) (= x y)",
            "        (if (< x y) 11 12)",
            "        (if (> x y) 21 22)",
            "        (if (= x x) 31 32)",
            "        (if (= x y) 41 42)))",
            "(defun p9-pair-sum ((p pair)) -> i64 (fx+ (car p) (cdr p)))",
            "(defun p9-vec-second ((v vec)) -> i64 (vec-ref v 2))",
            "(defun-local p9-f64vec-sum ((fv f64-vec) (i i64) (n i64) (acc f64)) -> f64",
            "  (if (fx>= i n) acc",
            "    (p9-f64vec-sum fv (fx+ i 1) n (f64+ acc (f64-vec-ref fv i)))))",
            "(defun p9-typed-lets ((n i64)) -> i64",
            "  (let (((x i64) (fx+ n 5))",
            "        ((y f64) (f64 3)))",
            "    (let* (((a i64) (fx* x 2))",
            "           ((b f64) (f64+ (f64 a) y)))",
            "      (f64->int b))))",
            "(defun p9-vec-arities ()",
            "  (let* ((v0 (vec))",
            "         (v1a (vec 10)) (v1b (vec (fx+ 5 5)))",
            "         (v2a (vec 1 2)) (v2b (vec (fx+ 0 1) (fx+ 1 1)))",
            "         (v3a (vec 1 2 3)) (v3b (vec (fx+ 0 1) (fx+ 1 1) (fx+ 1 2)))",
            "         (v4a (vec 1 2 3 4)) (v4b (vec (fx+ 0 1) (fx+ 1 1) (fx+ 1 2) (fx+ 2 2)))",
            "         (v5a (vec 1 2 3 4 5)) (v5b (vec (fx+ 0 1) (fx+ 1 1) (fx+ 1 2) (fx+ 2 2) (fx+ 2 3)))",
            "         (v6a (vec 1 2 3 4 5 6)) (v6b (vec (fx+ 0 1) (fx+ 1 1) (fx+ 1 2) (fx+ 2 2) (fx+ 2 3) (fx+ 3 3))))",
            "    (list (vec-len v0) (vec-ref v1a 0) (vec-ref v1b 0)",
            "          (vec-ref v2a 1) (vec-ref v2b 1)",
            "          (vec-ref v3a 2) (vec-ref v3b 2)",
            "          (vec-ref v4a 3) (vec-ref v4b 3)",
            "          (vec-ref v5a 4) (vec-ref v5b 4)",
            "          (vec-ref v6a 5) (vec-ref v6b 5))))",
            "(defun-local p9-churn-loop ((i i64) (acc i64)) -> i64",
            "  (if (fx<= i 0) acc",
            "    (let* (((p pt2) (make-pt2 i (fx+ i 1)))",
            "           ((b box1) (make-box1 (pt2-x p)))",
            "           ((v vec) (vec i (pt2-y p) (box1-val b))))",
            "      (p9-churn-loop (fx- i 1) (fx+ acc (fx+ (vec-ref v 0) (vec-ref v 2)))))))",
            "(defun p9-f64-cmp ()",
            "  (list (f64< (f64 1) (f64 2)) (f64> (f64 1) (f64 2)) (f64= (f64 5) (f64 5))",
            "        (if (f64< (f64 2) (f64 5)) 11 22)",
            "        (if (f64> (f64 2) (f64 5)) 11 22)",
            "        (if (f64= (f64 5) (f64 5)) 33 44)))",
            "(defun p9-preds ((n i64))",
            "  (let ((anyv (if (fx= (p9-add-i64 n 2) 5) \"hi\" 0)))",
            "    (list (stringp \"ok\") (stringp anyv)",
            "          (vecp (make-pt2 1 2)) (pairp (cons 1 2))",
            "          (f64p (f64 1)) (numberp 42) (numberp anyv))))",
            "(defun p9-opt-checks ((x i64)) -> i64",
            "  (let ((dead (cons x 99))",
            "        (p (cons (fx+ x 0) (fx* 1 20)))",
            "        (k (fx* x 1))",
            "        (z (fx* x 0)))",
            "    (let* ((a x)",
            "           (b a)",
            "           (dead2 (vec a b 3))",
            "           (c (if (not (fx< b 5)) (vec-ref (vec 100 b 300) 1) 999))",
            "           (d (if (null (fx= b 10)) 888 (vec-len (vec b 1 2 3))))",
            "           (e (fx+ (car (cons c 0)) (cdr (cons 0 d)))))",
            "      (fx+ (fx+ (car p) (cdr p))",
            "           (fx+ (fx+ k z)",
            "                (fx+ e (fx+ (if (not nil) 7 8) (if (not t) 7 8))))))))",
            "(def- p9-mv-pair ((x i64)) (values (+ x 10) (* x 2)))",
            "(def- p9-dyn ((x any)) -> any x)\n(def- p9-poly-static ((s str) (v vec) (sg seg) (m map) (sl slice) (fv f64-vec) (pr pair) (ls list))",
            "  (let* (((m0 map) (map))",
            "         ((m2 map) (put m 'k4 40))",
            "         ((m3 map) (del m2 'k1))",
            "         ((v2 vec) (put v 1 88))",
            "         ((sg2 vec) (put (p9-dyn sg) 2 99))",
            "         ((n0 i64) 55)",
            "         ((x0 f64) (f64 3))",
            "         ((sy sym) 'bar))",
            "    (list",
            "      (list (len s) (len v) (len sg) (len m0) (len m) (len sl) (len fv) (len pr) (len ls))",
            "      (list (at s 1) (at v 2) (at sg 3) (at sl 1) (int (at fv 2)) (at pr 1) (at ls 2))",
            "      (list (len m2) (get m2 'k4) (has m 'k1) (has m3 'k1) (len m3) (at v2 1) (at sg2 2) (seg-a sg))",
            "      (list (str n0) (str x0) (str 'ok) (str sl) (str s))",
            "      (list (sym \"foo\") (sym (slice s 1 4)) (sym sy))",
            "      (list (int x0) (int \"123\") (int n0))",
            "      (list (cat) (cat \"x\") (cat \"a\" \"b\") (cat \"a\" \"b\" \"c\" \"d\"))",
            "      (list (sub s 1 4) (byte s 0)))))",
            "(def- p9-slice-escape ((s str) (i i64) (j i64) (m map))",
            "  (list (sym (slice s i j)) (str (slice s i j)) (get m (slice s i j))))",
            "(def- p9-dyn-ops (c i m)",
            "  (list (len c) (at c i) (str i) (sym \"DynSym\") (int \"42\")",
            "        (len (put m 'z 99)) (funcall len c) (apply cat (list \"a\" \"b\" \"c\"))))",
            "(def p9-run-all ()",
            "  (let* (((va vec3) (make-vec3 (f64 3) (f64 4) (f64 0)))",
            "         ((vb vec3) (make-vec3 (f64 3) (f64 4) (f64 12)))",
            "         ((d f64) (p9-dot3 va vb))",
            "         ((fv f64-vec) (f64-vec-from-list (list (f64 1) (f64 2) (f64 3) (f64 4))))",
            "         (sl (slice \"abcdef\" 1 5))",
            "         (lg (make-leg2 13 29))",
            "         ((sg seg) (make-seg \"abcdef\" 1 4))",
            "         ((m1 map) (map 'k1 10 'k2 20 'k3 30))",
            "         ((ms map) (map (slice \"xxbcdyy\" 2 5) 77 (slice \"qqefzz\" 2 4) 88))",
            "         (v3 (vec 10 20 30))",
            "         (pr (cons 11 (cons 22 nil)))",
            "         (ls (list 11 22 33)))",
            "    (bind (u v) (p9-mv-pair 7)",
            "      (list",
            "        (p9-add-i64 19 23)",
            "        (p9-str-sum \"ABC\" 0 (len \"ABC\") 0)",
            "        (f64->int (f64sqrt d))",
            "        (p9-pair-sum (cons 17 25))",
            "        (p9-typed-lets 10)",
            "        (p9-vec-arities)",
            "        (p9-churn-loop 3000 0)",
            "        (p9-f64-cmp)",
            "        (f64->int (p9-f64vec-sum fv 0 4 (f64 0)))",
            "        (list (slice-ref sl 0) (slice-ref sl 3) (slice-ref sl -1) (slice-ref sl -4))",
            "        (p9-preds 3)",
            "        (p9-opt-checks 10)",
            "        (pt2-x (make-pt2 7 9))",
            "        (if (not nil) 9)",
            "        (if (not t) 9)",
            "        (list (fxand 15 6) (fxor 8 3) (fxxor 12 10) (fxshl 3 4) (fxshr 64 3))",
            "        (fx+ (leg2-a lg) (leg2-b lg))",
            "        (p9-vec-second (make-pt2 33 77))",
            "        (+ u v)",
            "        (int (p9-f64-overload va vb))",
            "        (p9-f64-ops (f64 6) (f64 3))",
            "        (p9-poly-static \"abcdef\" v3 sg m1 sl fv pr ls)",
            "        (p9-slice-escape \"abcdef\" 1 4 ms)",
            "        (list (p9-dyn-ops \"ABCD\" 2 (map 'a 1))",
            "              (p9-dyn-ops v3 1 (map))",
            "              (p9-dyn-ops ls 2 (map 'k 5))",
            "              (p9-dyn-ops sl 0 (map)))))))"
        ],
        "\n"
    )

