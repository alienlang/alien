// [Alien pure view (ts) | 95 fns, 0 structs | 61 effectful]
// effects: sys-exec=23, spawn=11
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_or = (a: any, b: any) => (al_truthy(a) ? a : b()); // Alien `or`: first non-nil operand
const al_eq = (a: any, b: any): any => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
function al_equal(a: any, b: any): any { // equal: structural (NaN != NaN even in shared containers); returns true or null
  if (a === null || typeof a !== "object") return a === b ? true : null;
  if (b === null || typeof b !== "object") return null;
  if (Array.isArray(a) !== Array.isArray(b)) return null;
  if (a instanceof Map && b instanceof Map) return (a.size === b.size && [...a].every(([k, v]) => b.has(k) && al_equal(k, k) === true && al_equal(v, b.get(k)) === true)) ? true : null;
  if (a.constructor !== b.constructor) return null;
  const ka = Object.keys(a), kb = Object.keys(b);
  return (ka.length === kb.length && ka.every((k) => Object.prototype.hasOwnProperty.call(b, k) && al_equal(a[k], b[k]) === true)) ? true : null;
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
function al_len(v: any): any { // len: nil -> 0n, strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  if (v === null) return 0n;
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
function al_sub(s: any, i: any, j: any): any { // sub: byte-string slice. APPROXIMATE: a cut inside a multi-byte character decodes to U+FFFD (JS strings cannot hold raw bytes)
  if (typeof s !== "string") return s.slice(al_idx(i), al_idx(j));
  return new TextDecoder().decode(al_bytes(s).slice(al_idx(i), al_idx(j)));
}
function al_mod(a: any, b: any): any { // integer floored modulo: result has the sign of b
  if (typeof a !== "bigint" || typeof b !== "bigint") throw new TypeError("mod expects integer operands");
  if (b === 0n) throw new Error("division by zero");
  const m = a % b;
  return (m !== 0n && (m < 0n) !== (b < 0n)) ? m + b : m;
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Emit GAS assembly for the direct IR opcode test, assemble/link with `as`/`ld`, run it, and check `ldd`/`objdump`. */
/** @caps (!io !fs !exec) */
export function xatRunIrGas(comp: unknown, argsS: unknown, sP: unknown, oP: unknown, gasBin: unknown): unknown {
  return xatBindOk(
    ok1(out1, err1),
    xatExecCheck(
      [comp, "--call", "xa-emit-gas", "--args", argsS, "--raw", "--out", sP],
      "",
      "Phase1 IR xa-emit-gas"
    ),
    xatBindOk(
      ok2(out2, err2),
      xatExecCheck([xatWhich("as"), "--64", sP, "-o", oP], "", "Phase1 IR as"),
      xatBindOk(
        ok3(out3, err3),
        xatExecCheck([xatWhich("ld"), oP, "-o", gasBin], "", "Phase1 IR ld"),
        (() => {
          const rg = sysExec([gasBin], "");
          if ((!((head(rg) === 42n) && al_equal(head(tail(rg)), "OK:385\n")))) {
            return ("Phase1 IR GAS bad result rc=" + al_str(head(rg)) + " out=" + head(tail(rg)));
          } else {
            return xatFirstErr([xatCheckLddStatic(gasBin, "IR GAS"), xatCheckObjdumpGas(gasBin, "IR GAS")]);
          }
        })()
      )
    )
  );
}

/** Run the direct IR opcode suite on both GAS (when available) and direct ELF64 backends, asserting rc=42 and `OK:385`. */
/** @caps (!io !fs !exec) */
export function xatRunIrOpcodes(comp: unknown, td: unknown): unknown {
  const argsS = xatIrTestArgsStr();
  const sP = xatPathJoin(td, "ir_op.s");
  const oP = xatPathJoin(td, "ir_op.o");
  const gasBin = xatPathJoin(td, "ir_op_gas");
  const elfBin = xatPathJoin(td, "ir_op_elf");
  return al_or(
    (
      al_truthy(xatGasAvailable())
        ? xatRunIrGas(comp, argsS, sP, oP, gasBin)
        : xatSkip((al_equal(xatWhich("as"), "") ? "as" : "ld"), "Phase1 IR GAS backend (as/ld)", td)
    ),
    () => xatBindOk(
      ok4(out4, err4),
      xatExecCheck(
        [comp, "--call", "xa-emit-elf-packed", "--args", argsS, "--out-elf", elfBin],
        "",
        "Phase1 IR xa-emit-elf-packed"
      ),
      (() => {
        const re = sysExec([elfBin], "");
        if ((!((head(re) === 42n) && al_equal(head(tail(re)), "OK:385\n")))) {
          return ("Phase1 IR ELF64 bad result rc=" + al_str(head(re)) + " out=" + head(tail(re)));
        } else {
          return xatFirstErr([xatCheckLddStatic(elfBin, "IR ELF64"), xatCheckObjdumpElf(elfBin, "IR ELF64")]);
        }
      })()
    )
  );
}

/** Return the Phase 1 Lisp workload covering mutual/8-arg/higher-order TCO, closures, BigInt divmod, inlining, builtins, and Cheney GC. */
export function xatParityLispSrc(): unknown {
  return stringJoin(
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
  );
}

/** Validate a compiled Phase 1 parity binary: static/objdump checks, 64KB GC stats, 1M/300k/200k TCO runs, and GC torture. */
/** @caps (!io !fs-ro !fs-rw !exec) */
export function xatVerifyParityBin(bin: unknown, label: unknown, isGas: unknown): unknown {
  const eStatic = xatCheckLddStatic(bin, label);
  const eDis = (al_truthy(isGas) ? xatCheckObjdumpGas(bin, label) : xatCheckObjdumpElf(bin, label));
  if ((!(eStatic === null))) {
    return [null, eStatic];
  } else if ((!(eDis === null))) {
    return [null, eDis];
  } else {
    const [ok1, out1, err1] = xatExecCheck(
  [bin, "--gc-size", "65536", "--gc-stats", "--call", "run-all-parity"],
  "",
  (label + " run-all-parity")
);
    if ((ok1 === null)) {
      return [null, out1];
    } else {
      const parS = xatRstripNl(out1);
      const f100 = "93326215443944152681699238856266700490715968264381621468592963895217599993229915608941463976156518286253697920827223758251185210916864000000000000000000000000";
      const tokErr = xatCheckAllTokens(
        parS,
        [
          "50005000 t t 9000 1528 (8 15 7)",
          "(20 10 30 60 42 yes 3 nil 99 nil 107)",
          "(early 15 15)",
          "99999999999999999997 16 -99999999999999999998 99999999999999999987 -99999999999999999998 -99999999999999999987 99999999999999999997 -16",
          f100,
          "9999",
          "(\"hijit\" (1 2 3) 161 (999 120)) out"
        ]
      );
      if ((!(tokErr === null))) {
        return [null, (label + " parity check: " + tokErr)];
      } else if ((!(al_truthy(xatContains(err1, "GC_COLLECTIONS="))))) {
        return [null, (label + " missing GC_COLLECTIONS")];
      } else {
        const [ok2, out2, err2] = xatExecCheck([bin, "--call", "sum-to", "--args", "(1000000 0)"], "", (label + " sum-to 1M"));
        if (((ok2 === null) || (!(al_equal(xatTrim(out2), "500000500000"))))) {
          return [null, (label + " sum-to(1M) mismatch: " + out2)];
        } else {
          const [ok3, out3, err3] = xatExecCheck([bin, "--call", "even-p", "--args", "(1000000)"], "", (label + " even-p 1M"));
          if (((ok3 === null) || (!(al_equal(xatTrim(out3), "t"))))) {
            return [null, (label + " even-p(1M) mismatch: " + out3)];
          } else {
            const [ok4, out4, err4] = xatExecCheck([bin, "--call", "mut-a", "--args", "(300000 0)"], "", (label + " mut-a 300k"));
            if (((ok4 === null) || (!(al_equal(xatTrim(out4), "300000"))))) {
              return [null, (label + " mut-a(300k) mismatch: " + out4)];
            } else {
              const [ok5, out5, err5] = xatExecCheck([bin, "--call", "test-ho-tco", "--args", "(200000)"], "", (label + " ho-tco 200k"));
              if (((ok5 === null) || (!(al_equal(xatTrim(out5), "399999"))))) {
                return [null, (label + " ho-tco(200k) mismatch: " + out5)];
              } else {
                const [ok6, out6, err6] = xatExecCheck(
  [bin, "--gc-size", "65536", "--gc-stats", "--call", "gc-torture", "--args", "(1000 100000)"],
  "",
  (label + " gc-torture")
);
                if (((ok6 === null) || (!(al_equal(xatTrim(out6), "500500"))))) {
                  return [null, (label + " gc-torture mismatch: " + out6)];
                } else {
                  const gcN = xatExtractIntAfter(err6, "GC_COLLECTIONS=");
                  if ((gcN < 10n)) {
                    return [null, (label + " expected >=10 GCs, got " + al_str(gcN))];
                  } else {
                    return [true, parS];
                  }
                }
              }
            }
          }
        }
      }
    }
  }
}

/** Run the optional reference-evaluator oracle on Phase 1 parity output and print the Phase 1 PASS line. */
/** @caps (!io !fs !exec) */
export function xatPhase1Finish(t0: unknown, evalBin: unknown, parLp: unknown, oute: unknown): unknown {
  const oErr = xatOracleCheck(evalBin, parLp, "run-all-parity", "()", oute, "Phase1");
  if ((!(oErr === null))) {
    return [oErr, ""];
  } else {
    print(("  [PASS] Phase 1 (" + al_str(xatMsSince(t0)) + " ms): " + "IR 0..75 (popcnt/lock/pause) ELF64 rc=42 OK:385" + (", ldd=static, " + xatObjdumpNote() + ", ") + "1M self/mut & 300k/200k TCO, 100!+BigInt divmod, 64KB Cheney GC OK"));
    return [null, oute];
  }
}

/** Phase 1: run IR opcode tests, then compile the parity workload and check its TCO/GC/BigInt output and the oracle. */
/** @caps (!io !fs !exec) */
export function xatRunPhase1(cfg: unknown, td: unknown): unknown {
  const t0 = sysTimeNs();
  const comp = (cfg.get("compiler") ?? null);
  const evalBin = (cfg.get("eval") ?? null);
  const irErr = xatRunIrOpcodes(comp, td);
  if ((!(irErr === null))) {
    return [irErr, ""];
  } else {
    const parLp = xatPutFile(td, "parity.aln", xatParityLispSrc());
    const parElf = xatPathJoin(td, "parity_elf");
    const ce = xatCompileElf(comp, "xa-compile-air-m4b-elf-packed", parLp, parElf, "Phase1 parity ELF64");
    if ((!(ce === null))) {
      return [ce, ""];
    } else {
      const [oke, oute] = xatVerifyParityBin(parElf, "Phase1 ELF64", null);
      if ((oke === null)) {
        return [oute, ""];
      } else {
        return xatPhase1Finish(t0, evalBin, parLp, oute);
      }
    }
  }
}

/** Phase 2: self-compile the compiler in RAW and HEX modes to certify exact Stage-2 == Stage-3 fixed point and optional bijection round-trip. */
/** @caps (!io !fs-ro !fs-rw !exec) */
export function xatRunPhase2(cfg: unknown, td: unknown): unknown {
  const t0 = sysTimeNs();
  const dir = (cfg.get("dir") ?? null);
  const parentDir = xatDirname(dir);
  const comp = (cfg.get("compiler") ?? null);
  const allPath = xatPathJoin(dir, "xa_compiler_all.aln");
  const s3Raw = xatPathJoin(td, "xa_s3_raw");
  const s3Hex = xatPathJoin(td, "xa_s3_hex");
  return xatBindOk(
    ok1(out1, err1),
    xatExecCheck(
      [
        comp,
        "--gc-stats",
        "--call",
        "xa-compile-air-m4b-elf-packed",
        "--aln-file-arg",
        allPath,
        "--out-elf",
        s3Raw
      ],
      "",
      "Phase2 Stage3 RAW"
    ),
    xatBindOk(
      ok2(out2, err2),
      xatExecCheck(
        [comp, "--call", "xa-compile-air-m4b-elf", "--aln-file-arg", allPath, "--out-elf-hex", s3Hex],
        "",
        "Phase2 Stage3 HEX"
      ),
      (() => {
        const bS2 = readFile(comp);
        const bRaw = readFile(s3Raw);
        const bHex = readFile(s3Hex);
        if ((!(al_equal(bS2, bRaw)))) {
          return ("Phase 2 FIXED POINT MISMATCH: Stage-2 (" + al_str(al_len(bS2)) + " B) != Stage-3 RAW (" + al_str(al_len(bRaw)) + " B)");
        } else if ((!(al_equal(bRaw, bHex)))) {
          return ("Phase 2 HEX MISMATCH: Stage-3 RAW (" + al_str(al_len(bRaw)) + " B) != Stage-3 HEX (" + al_str(al_len(bHex)) + " B)");
        } else {
          return al_or(
            xatFirstErr([xatCheckLddStatic(s3Raw, "Stage3 RAW"), xatCheckObjdumpElf(s3Raw, "Stage3 RAW")]),
            () => (() => {
              const bijLp = xatPathJoin(parentDir, "en_lisp_bijection.aln");
              const bijBin = xatPathJoin(td, "el_bij_elf");
              if ((!al_truthy(xatStatExists(bijLp)))) {
                return xatPass(
                  t0,
                  "Phase 2",
                  ("Stage-2 == Stage-3 RAW == Stage-3 HEX (" + al_str(al_len(bRaw)) + " B, exact byte-for-byte!), ldd=static, " + xatObjdumpNote())
                );
              } else {
                return al_or(
                  xatCompileElf(comp, "xa-compile-air-m4b-elf-packed", bijLp, bijBin, "Phase2 bijection compile"),
                  () => xatBindOk(
                    okb(outb, errb),
                    xatExecCheck(
                      [bijBin, "--call", "el-roundtrip-file", "--arg", allPath, "--raw"],
                      "",
                      "Phase2 el-roundtrip-file"
                    ),
                    (() => {
                      const bt = xatTrim(outb);
                      if ((!(al_truthy(xatStartswith(bt, "OK ")) &&
                        al_truthy(xatContains(bt, "parens=0")) &&
                        al_truthy(xatContains(bt, "exact=true"))))) {
                        return ("Phase 2 bijection failed: " + bt);
                      } else {
                        return xatPass(
                          t0,
                          "Phase 2",
                          ("Stage-2 == Stage-3 RAW == Stage-3 HEX (" + al_str(al_len(bRaw)) + " B, exact byte-for-byte!), ldd=static, " + xatObjdumpNote() + ", " + "bijection=" + bt)
                        );
                      }
                    })()
                  )
                );
              }
            })()
          );
        }
      })()
    )
  );
}

/** Unescape a JSON string literal (`\n`, `\t`, `\r`, `\"`, `\\`) up to its closing quote. */
export function xatJsonUnescLoop(s: unknown, idx: unknown, n: unknown, acc: unknown): unknown {
  if ((idx >= n)) {
    return stringJoin(reverse(acc), "");
  } else {
    const cc = al_at(s, idx);
    if ((cc === 34n)) {
      return stringJoin(reverse(acc), "");
    } else if (((cc === 92n) && (al_wrap((idx + 1n)) < n))) {
      const nc = al_at(s, al_wrap((idx + 1n)));
      const rep = ((nc === 110n) ? "\n" : ((nc === 116n) ? "\t" : ((nc === 114n) ? "\r" : ((nc === 34n) ? "\"" : ((nc === 92n) ? "\\" : al_sub(s, al_wrap((idx + 1n)), al_wrap((idx + 2n))))))));
      return xatJsonUnescLoop(s, al_wrap((idx + 2n)), n, cons(rep, acc));
    } else {
      return xatJsonUnescLoop(s, al_wrap((idx + 1n)), n, cons(al_sub(s, idx, al_wrap((idx + 1n))), acc));
    }
  }
}

/** Extract the `H2_stroop_rpn_cipher` prose payload from `hard_cases.json` for the cipher_lang workload. */
/** @caps !fs-ro */
export function xatExtractH2Prose(jsonPath: unknown): unknown {
  const raw = readFile(jsonPath);
  const pId = stringFind(raw, "H2_stroop_rpn_cipher", 0n);
  if ((pId < 0n)) {
    return null;
  } else {
    const pPr = stringFind(raw, "\"prose\"", pId);
    if ((pPr < 0n)) {
      return null;
    } else {
      const pCol = stringFind(raw, ":", al_wrap((pPr + 7n)));
      if ((pCol < 0n)) {
        return null;
      } else {
        const pQ = stringFind(raw, "\"", al_wrap((pCol + 1n)));
        if ((pQ < 0n)) {
          return null;
        } else {
          return xatJsonUnescLoop(raw, al_wrap((pQ + 1n)), al_len(raw), null);
        }
      }
    }
  }
}

/** Phase 3: verify W^X `--jit-aln` parity under 64KB GC (plus `self_hosted_v2` and `cipher_lang` AOT==JIT when present). */
/** @caps (!io !fs !exec) */
export function xatRunPhase3(cfg: unknown, td: unknown, parityExp: unknown): unknown {
  const t0 = sysTimeNs();
  const dir = (cfg.get("dir") ?? null);
  const parentDir = xatDirname(dir);
  const comp = (cfg.get("compiler") ?? null);
  const v2Lp = xatPathJoin(parentDir, "self_hosted_v2.aln");
  const compEn = xatPathJoin(parentDir, "composer.en");
  if ((!(al_truthy(xatStatExists(v2Lp)) && al_truthy(xatStatExists(compEn))))) {
    const parLp = xatPathJoin(td, "parity.aln");
    return xatBindOk(
      okPj(outPj, errPj),
      xatExecCheck(
        [comp, "--gc-size", "65536", "--gc-stats", "--jit-aln", parLp, "--call", "run-all-parity"],
        "",
        "Phase3 JIT parity 64KB"
      ),
      ((!(al_equal(xatRstripNl(outPj), parityExp))) ? "Phase 3 W^X JIT parity 64KB != Phase 1 AOT!" : ((!(al_truthy(xatContains(errPj, "GC_COLLECTIONS=")))) ? "Phase 3 W^X JIT parity missing GC_COLLECTIONS" : xatPass(t0, "Phase 3", "W^X JIT parity(64KB GC)==EXACT (standalone Alien mode)")))
    );
  } else {
    const v2Bin = xatPathJoin(td, "v2_elf");
    return al_or(
      xatCompileElf(comp, "xa-compile-air-m4b-elf-packed", v2Lp, v2Bin, "Phase3 v2 compile"),
      () => xatBindOk(
        okVa(outVa, errVa),
        xatExecCheck(
          [v2Bin, "--call", "parse-english", "--file-arg", compEn, "--format-program"],
          "",
          "Phase3 v2 AOT"
        ),
        xatBindOk(
          okVj(outVj, errVj),
          xatExecCheck(
            [comp, "--jit-aln", v2Lp, "--call", "parse-english", "--file-arg", compEn, "--format-program"],
            "",
            "Phase3 v2 JIT"
          ),
          (((al_len(outVa) < 1000n) || (!(al_equal(outVa, outVj)))) ? ("Phase 3 self_hosted_v2 AOT!=JIT (" + al_str(al_len(outVa)) + " vs " + al_str(al_len(outVj)) + ")") : (() => {
            const clLp = xatPathJoin(parentDir, "cipher_lang.aln");
            const clBin = xatPathJoin(td, "cipher_elf");
            const hcJson = xatPathJoin(xatPathJoin(xatPathJoin(parentDir, "llm_mysteries"), "hard_tier"), "hard_cases.json");
            const h2Prose = (al_truthy(xatStatExists(hcJson)) ? xatExtractH2Prose(hcJson) : null);
            const h2File = xatPathJoin(td, "h2_story.en");
            if ((h2Prose === null)) {
              return "Phase 3 failed to extract H2_stroop_rpn_cipher prose from hard_cases.json";
            } else {
              writeFile(h2File, h2Prose);
              return al_or(
                xatCompileElf(comp, "xa-compile-air-m4b-elf-packed", clLp, clBin, "Phase3 cipher_lang compile"),
                () => xatBindOk(
                  okCa(outCa, errCa),
                  xatExecCheck(
                    [clBin, "--call", "cl-solve-story", "--file-arg", h2File],
                    "",
                    "Phase3 cipher_lang AOT"
                  ),
                  xatBindOk(
                    okCj(outCj, errCj),
                    xatExecCheck(
                      [comp, "--jit-aln", clLp, "--call", "cl-solve-story", "--file-arg", h2File],
                      "",
                      "Phase3 cipher_lang JIT"
                    ),
                    ((!(al_equal(outCa, outCj))) ? "Phase 3 cipher_lang AOT != W^X JIT!" : (((!(al_truthy(xatContains(outCa, "760")))) || (!(al_truthy(xatContains(outCa, "1350"))))) ? ("Phase 3 cipher_lang H2 missing 760/1350: " + xatTrunc(outCa, 200n)) : (() => {
                      const parLp = xatPathJoin(td, "parity.aln");
                      return xatBindOk(
                        okPj(outPj, errPj),
                        xatExecCheck(
                          [comp, "--gc-size", "65536", "--gc-stats", "--jit-aln", parLp, "--call", "run-all-parity"],
                          "",
                          "Phase3 JIT parity 64KB"
                        ),
                        ((!(al_equal(xatRstripNl(outPj), parityExp))) ? "Phase 3 W^X JIT parity 64KB != Phase 1 AOT!" : ((!(al_truthy(xatContains(errPj, "GC_COLLECTIONS=")))) ? "Phase 3 W^X JIT parity missing GC_COLLECTIONS" : xatPass(
                          t0,
                          "Phase 3",
                          ("self_hosted_v2(composer.en) AOT==JIT (" + al_str(al_len(outVa)) + " B), " + "cipher_lang(H2) AOT==JIT (760/1350), " + "W^X JIT parity(64KB GC)==EXACT")
                        )))
                      );
                    })()))
                  )
                )
              );
            }
          })())
        )
      )
    );
  }
}

/** Return the Phase 4 codegen workload testing 130-arg calls, 61-bit fixnum overflow, shadowed inlining, and 65-byte qword string equality. */
export function xatP3CodegenSrc(): unknown {
  const args130 = xatGenPrefixedLoop("a", 0n, 130n, null);
  const vals130 = xatGenRangeLoop(1n, 130n, null);
  return stringJoin(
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
  );
}

/** Return the Phase 4 GC workload testing 2-generation write barriers, >6MB direct-tenured strings, and 30k weak-symbol sweeping. */
export function xatP3GcSrc(): unknown {
  return stringJoin(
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
  );
}

/** Return the Phase 4 backtrace fixture producing multi-frame `error` and runtime `car` fatal traps. */
export function xatP3BtSrc(): unknown {
  return stringJoin(
    [
      "(defun bt-boom (x) (let ((y (+ x 1))) (error \"kaboom\" y)))",
      "(defun bt-inner (a b c d) (cons a (bt-boom (+ b c d))))",
      "(defun bt-middle (a b c d) (cons a (bt-inner a b c d)))",
      "(defun bt-outer (x) (car (bt-middle 0 x 0 0)))",
      "(defun bt-badcar (x) (cons 1 (car x)))"
    ],
    "\n"
  );
}

/** Phase 4 part 1: compile and verify the 130-arg / 61-bit overflow / qword-eq codegen fixture against expected output and oracle. */
/** @caps (!fs !exec) */
export function xatRunPhase4Part1(comp: unknown, evalBin: unknown, td: unknown): unknown {
  const cgLp = xatPutFile(td, "p3_codegen.aln", xatP3CodegenSrc());
  const cgBin = xatPathJoin(td, "p3_codegen_elf");
  const expCg = "(1152921504606846976 -1152921504606846977 2305843009213693950 1329227995784915870597964051066650625 7 1 16 1 (t nil nil 1152921504606846977 2305843009213693952 384307168202282325 1) (t t 1152921504606846976 1152921504606846976) (t nil nil 1152921504606846976 42) t nil 383)";
  return al_or(
    xatCompileElf(comp, "xa-compile-air-m4b-elf-packed", cgLp, cgBin, "Phase4 p3_codegen"),
    () => xatBindOk(
      ok(out, err),
      xatExecCheck([cgBin, "--call", "test-p3-codegen"], "", "Phase4 test-p3-codegen"),
      (() => {
        const got = xatTrim(out);
        if ((!(al_equal(got, expCg)))) {
          return ("Phase4 p3_codegen mismatch:\n  GOT=" + got + "\n  EXP=" + expCg);
        } else {
          return xatOracleCheck(evalBin, cgLp, "test-p3-codegen", "()", got, "Phase4 p3_codegen");
        }
      })()
    )
  );
}

/** Phase 4 part 2: verify 2-gen write barriers, 6MB tenured strings, and >=25k swept weak symbols under 64KB GC. */
/** @caps (!fs !exec) */
export function xatRunPhase4Part2(comp: unknown, td: unknown): unknown {
  const gcLp = xatPutFile(td, "p3_gc.aln", xatP3GcSrc());
  const gcBin = xatPathJoin(td, "p3_gc_elf");
  return al_or(
    xatCompileElf(comp, "xa-compile-air-m4b-elf-packed", gcLp, gcBin, "Phase4 p3_gc"),
    () => (() => {
      const [ok1, out1, err1] = xatExecCheck([gcBin, "--call", "test-wb", "--gc-size", "65536", "--gc-stats"], "", "Phase4 test-wb");
      if (((ok1 === null) || (!(al_equal(xatTrim(out1), "(t 1499 \"v-1499\")"))))) {
        return ("Phase4 test-wb failed: " + out1);
      } else {
        const [ok2, out2, err2] = xatExecCheck([gcBin, "--call", "test-large", "--gc-size", "65536"], "", "Phase4 test-large");
        if (((ok2 === null) || (!(al_equal(xatTrim(out2), "(6291456 \"abcdef\" \"abcdef\")"))))) {
          return ("Phase4 test-large failed: " + out2);
        } else {
          const [ok3, out3, err3] = xatExecCheck(
      [gcBin, "--call", "test-weak", "--gc-size", "65536", "--gc-stats"],
      "",
      "Phase4 test-weak"
    );
          if (((ok3 === null) || (!(al_equal(xatTrim(out3), "(t t t)"))))) {
            return ("Phase4 test-weak failed: " + out3);
          } else {
            const swept = xatExtractIntAfter(err3, "WEAK_SWEPT=");
            if ((swept < 25000n)) {
              return ("Phase4 WEAK_SWEPT too small: " + al_str(swept));
            } else {
              return null;
            }
          }
        }
      }
    })()
  );
}

/** Phase 4 part 3: verify full symbolic stack backtraces on both AOT, W^X JIT, and `rt_fatal` bad-car errors. */
/** @caps (!fs !exec) */
export function xatRunPhase4Part3(comp: unknown, td: unknown): unknown {
  const btLp = xatPutFile(td, "p3_bt.aln", xatP3BtSrc());
  const btBin = xatPathJoin(td, "p3_bt_elf");
  const req = [
    "LispError: kaboom 42",
    "Backtrace:",
    "  at bt-boom",
    "  at bt-inner",
    "  at bt-middle",
    "  at bt-outer"
  ];
  return al_or(
    xatCompileElf(comp, "xa-compile-air-m4b-elf-packed", btLp, btBin, "Phase4 p3_bt"),
    () => (() => {
      const rAot = sysExec([btBin, "--call", "bt-outer", "--int-arg", "41"], "");
      const rJit = sysExec([comp, "--jit-aln", btLp, "--call", "bt-outer", "--int-arg", "41"], "");
      const rBad = sysExec([btBin, "--call", "bt-badcar", "--int-arg", "42"], "");
      if ((!(head(rAot) === 1n))) {
        return ("Phase4 AOT bt expected rc=1 got " + al_str(head(rAot)));
      } else {
        const ea = xatCheckAllTokens(nth(2n, rAot), req);
        if ((!(ea === null))) {
          return ("Phase4 AOT bt: " + ea);
        } else if ((!(head(rJit) === 1n))) {
          return ("Phase4 JIT bt expected rc=1 got " + al_str(head(rJit)));
        } else {
          const ej = xatCheckAllTokens(nth(2n, rJit), req);
          if ((!(ej === null))) {
            return ("Phase4 JIT bt: " + ej);
          } else if ((!((head(rBad) === 1n) &&
            al_truthy(xatContains(nth(2n, rBad), "Expected pair")) &&
            al_truthy(xatContains(nth(2n, rBad), "  at bt-badcar"))))) {
            return ("Phase4 rt_fatal badcar mismatch: " + nth(2n, rBad));
          } else {
            return null;
          }
        }
      }
    })()
  );
}

/** Phase 4 part 4: verify multi-file `--aln-manifest` compilation, wire-compatible `--repl-*` turns, and `--script-file` mode. */
/** @caps (!fs !exec) */
export function xatRunPhase4Part4(comp: unknown, td: unknown): unknown {
  const m1 = xatPutFile(
    td,
    "m1.aln",
    "(defun d-init () (cons 0 \"boot\"))\n(defun d-step (cmd st) (let ((n (+ (car st) 1))) (cons n (string-append \"t\" (number-to-string n) \":\" cmd))))\n"
  );
  const m2 = xatPutFile(td, "m2.aln", "(defun d-reply (st) (cdr st))\n");
  const man = xatPutFile(td, "manifest.txt", ("# manifest\n" + m1 + "\n\n" + m2 + "\n"));
  const replBin = xatPathJoin(td, "p3_repl_elf");
  const sf = xatPathJoin(td, "script.txt");
  return xatBindOk(
    okc(outc, errc),
    xatExecCheck(
      [comp, "--call", "xa-compile-air-m4b-elf-packed", "--aln-manifest", man, "--out-elf", replBin],
      "",
      "Phase4 manifest compile"
    ),
    (() => {
      const replIn = "hello\n===ENDTURN===\nline1\nline2\n===ENDTURN===\ndone\n===ENDTURN===\nQUIT\n===ENDTURN===\n";
      const replExp = "===TURN 1===\nt1:hello\n===END_TURN 1===\n===TURN 2===\nt2:line1\nline2\n===END_TURN 2===\n===TURN 3===\nt3:done\n===END_TURN 3===\n";
      return xatBindOk(
        okr(outr, errr),
        xatExecCheck(
          [
            replBin,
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
          replIn,
          "Phase4 --repl-*"
        ),
        ((!(al_equal(outr, replExp))) ? ("Phase4 --repl-* output mismatch:\nGOT=" + outr + "\nEXP=" + replExp) : (() => {
          writeFile(sf, "# skip\nalpha\nexit\nbeta\n");
          return xatBindOk(
            oks(outs, errs),
            xatExecCheck(
              [
                replBin,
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
            ((!(al_equal(outs, "t1:alpha\n"))) ? ("Phase4 --script-file mismatch: " + outs) : null)
          );
        })())
      );
    })()
  );
}

/**
 * Phase 4 part 5 -- runtime guards: stack overflow -> LispError, CLI flag validation,
 * read-file/mmap-file on non-regular files, valid-UTF-8 --trace JSON.
 * Return the Phase 4 part 5 fixture covering stack overflows (main/actor/pool/codec), non-regular file I/O, and UTF-8 `--trace` bytes.
 */
export function xatP4gSrc(): unknown {
  return stringJoin(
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
  );
}

/** Execute a Phase 4 guard command under a 300s timeout and assert exact exit code plus required output tokens. */
/** @caps !exec */
export function xatP4gRun(argv: unknown, stdinStr: unknown, wantRc: unknown, toks: unknown, label: unknown): unknown {
  const res = sysExec(
    append(
      [
        "/bin/sh",
        "-c",
        "if [ -x /usr/bin/timeout ]; then exec /usr/bin/timeout 300 \"$@\"; else exec \"$@\"; fi",
        "sh"
      ],
      argv
    ),
    stdinStr
  );
  const rc = head(res);
  const out = head(tail(res));
  const err = nth(2n, res);
  if ((!(rc === wantRc))) {
    return (label + " expected rc=" + al_str(wantRc) + " got " + al_str(rc) + " stdout=" + xatTrunc(out, 120n) + " stderr=" + xatTrunc(err, 200n));
  } else {
    const miss = xatCheckAllTokens((out + err), toks);
    if ((miss === null)) {
      return null;
    } else {
      return (label + " " + miss + " in: " + xatTrunc((out + err), 240n));
    }
  }
}

/**
 * Verify stack overflow cleanly raises `LispError: Stack overflow` across -O1, -O2, GC64K, JIT, actors and pool workers, and
 * that the message codec rejects a 3M-deep message cleanly (rc 1, `Unserializable message value`: 256-level depth cap).
 */
/** @caps !exec */
export function xatP4gStack(comp: unknown, bin1: unknown, bin2: unknown, lp: unknown): unknown {
  return xatFirstErr(
    [
      xatP4gRun([bin1, "--call", "so-ok"], "", 0n, ["1000"], "Phase4 stack ok"),
      xatP4gRun([bin1, "--call", "so-run"], "", 1n, ["LispError: Stack overflow", "Backtrace:", "  at so-deep"], "Phase4 stack overflow -O1"),
      xatP4gRun([bin2, "--call", "so-run"], "", 1n, ["LispError: Stack overflow", "  at so-deep"], "Phase4 stack overflow -O2"),
      xatP4gRun([bin1, "--gc-size", "65536", "--call", "so-run"], "", 1n, ["LispError: Stack overflow"], "Phase4 stack overflow GC64K"),
      xatP4gRun([comp, "--jit-aln", lp, "--call", "so-run"], "", 1n, ["LispError: Stack overflow", "  at so-deep"], "Phase4 stack overflow JIT"),
      xatP4gRun([bin1, "--call", "so-actor"], "", 0n, ["down"], "Phase4 stack overflow actor thread (actor dies alone, monitor gets down)"),
      xatP4gRun([bin1, "--call", "so-pool"], "", 1n, ["LispError: Stack overflow"], "Phase4 stack overflow pool thread"),
      xatP4gRun([bin1, "--call", "so-send"], "", 1n, ["LispError: Unserializable message value"], "Phase4 deep message codec"),
      xatP4gRun([comp, "--jit-aln", lp, "--call", "so-send"], "", 1n, ["LispError: Unserializable message value"], "Phase4 deep message codec JIT")
    ]
  );
}

/** Verify runtime CLI flag validation (`--gc-size`, `--bench`, `--call`, `--args`, `--`, unknown/overflow values). */
/** @caps !exec */
export function xatP4gFlags(bin: unknown): unknown {
  return xatFirstErr(
    [
      xatP4gRun([bin, "--call", "so-ok", "--gc-size", "65536"], "", 0n, ["1000"], "Phase4 flags --gc-size 65536"),
      xatP4gRun([bin, "--gc-size", "0", "--call", "so-ok"], "", 0n, ["1000"], "Phase4 flags --gc-size 0"),
      xatP4gRun([bin, "--call", "so-ok", "--bench", "2"], "", 0n, ["BENCH_MS"], "Phase4 flags --bench 2"),
      xatP4gRun([bin, "--call", "so-ok", "--", "--bogus", "x"], "", 0n, ["1000"], "Phase4 flags user args after --"),
      xatP4gRun([bin, "--call", "so-ok", "--gc-size", "abc"], "", 2n, ["invalid value 'abc' for '--gc-size'"], "Phase4 flags --gc-size abc"),
      xatP4gRun([bin, "--call", "so-ok", "--gc-size", "-1"], "", 2n, ["invalid value '-1'"], "Phase4 flags --gc-size -1"),
      xatP4gRun([bin, "--call", "so-ok", "--gc-size", "1e9"], "", 2n, ["invalid value '1e9'"], "Phase4 flags --gc-size 1e9"),
      xatP4gRun([bin, "--call", "so-ok", "--gc-size", ""], "", 2n, ["invalid value ''"], "Phase4 flags --gc-size empty"),
      xatP4gRun([bin, "--call", "so-ok", "--gc-size", "99999999999999999999"], "", 2n, ["invalid value"], "Phase4 flags --gc-size overflow"),
      xatP4gRun([bin, "--gc-size", "18446744073709551615", "--call", "so-ok", "--", "x"], "", 2n, ["invalid value"], "Phase4 flags --gc-size u64max no wrap"),
      xatP4gRun([bin, "--gc-size", "9999999999999999999", "--call", "so-ok"], "", 2n, ["invalid value"], "Phase4 flags --gc-size 19-digit no mmap crash"),
      xatP4gRun([bin, "--call", "so-ok", "--gc-size"], "", 2n, ["missing value for '--gc-size'"], "Phase4 flags --gc-size missing"),
      xatP4gRun([bin, "--call", "so-ok", "--bench", "x"], "", 2n, ["invalid value 'x' for '--bench'"], "Phase4 flags --bench bad"),
      xatP4gRun([bin, "--call", "so-ok", "--bench"], "", 2n, ["missing value for '--bench'"], "Phase4 flags --bench missing"),
      xatP4gRun([bin, "--call"], "", 2n, ["missing value for '--call'"], "Phase4 flags --call missing"),
      xatP4gRun([bin, "--call", "so-ok", "--args"], "", 2n, ["missing value for '--args'"], "Phase4 flags --args missing"),
      xatP4gRun([bin, "--call", "so-ok", "--bogus"], "", 2n, ["unknown option '--bogus'", "usage:"], "Phase4 flags unknown option"),
      xatP4gRun([bin, "--call", "so-ok", "stray"], "", 2n, ["unknown option 'stray'"], "Phase4 flags stray argument")
    ]
  );
}

/** Verify `read-file` and `mmap-file` behavior on regular files, pipes, `/proc/self/status`, `/dev/zero`, and directories. */
/** @caps (!fs !exec) */
export function xatP4gFiles(bin: unknown, td: unknown): unknown {
  const reg = xatPutFile(td, "p4g_reg.txt", "hello");
  const emp = xatPutFile(td, "p4g_empty.txt", "");
  return xatFirstErr(
    [
      xatP4gRun([bin, "--call", "rf-len", "--args", ("(\"" + reg + "\")")], "", 0n, ["5"], "Phase4 read-file regular"),
      xatP4gRun([bin, "--call", "rf-len", "--args", ("(\"" + emp + "\")")], "", 0n, ["0"], "Phase4 read-file empty regular"),
      xatP4gRun([bin, "--call", "rf-len", "--args", "(\"/dev/stdin\")"], "hello\nworld", 0n, ["11"], "Phase4 read-file pipe /dev/stdin"),
      xatP4gRun([bin, "--call", "rf-len", "--args", "(\"/dev/stdin\")"], "", 0n, ["0"], "Phase4 read-file empty pipe"),
      xatP4gRun([bin, "--call", "rf-proc", "--args", "(\"/proc/self/status\")"], "", 0n, ["proc-ok"], "Phase4 read-file /proc size 0"),
      xatP4gRun([bin, "--call", "rf-len", "--args", "(\"/dev/zero\")"], "", 1n, ["67108864-byte limit"], "Phase4 read-file /dev/zero capped"),
      xatP4gRun([bin, "--call", "rf-len", "--args", ("(\"" + td + "\")")], "", 1n, ["File I/O error"], "Phase4 read-file directory"),
      xatP4gRun([bin, "--call", "mm-len", "--args", ("(\"" + reg + "\")")], "", 0n, ["5"], "Phase4 mmap-file regular"),
      xatP4gRun([bin, "--call", "mm-len", "--args", ("(\"" + emp + "\")")], "", 0n, ["0"], "Phase4 mmap-file empty regular"),
      xatP4gRun([bin, "--call", "mm-proc", "--args", "(\"/proc/self/status\")"], "", 0n, ["proc-ok"], "Phase4 mmap-file /proc falls back to read"),
      xatP4gRun([bin, "--call", "mm-len", "--args", "(\"/dev/zero\")"], "", 1n, ["mmap-file: not a regular file"], "Phase4 mmap-file /dev/zero rejected"),
      xatP4gRun([bin, "--call", "mm-len", "--args", "(\"/dev/stdin\")"], "abc", 1n, ["mmap-file: not a regular file"], "Phase4 mmap-file pipe rejected"),
      xatP4gRun([bin, "--call", "mm-len", "--args", ("(\"" + td + "\")")], "", 1n, ["mmap-file: not a regular file"], "Phase4 mmap-file directory rejected")
    ]
  );
}

/** Verify `--trace` JSON escapes invalid UTF-8 bytes in values and function names and composes with `(export)` and `--shake`. */
/** @caps (!fs !exec) */
export function xatP4gTrace(cliBin: unknown, comp: unknown, lp: unknown, td: unknown): unknown {
  const expP = xatPutFile(td, "p4g_tr_exp.aln", "(export tr-exp)\n(def tr-exp (x) (+ x 1))\n");
  const fnP = xatPathJoin(td, "p4g_tr_fn.aln");
  const badFn = ("f" + al_sub(bytesU32(255n), 0n, 1n));
  const _w2 = writeFile(fnP, ("(def " + badFn + " () 7)\n(def tr-run () (" + badFn + "))\n"));
  const res = sysExec([cliBin, "--compiler", comp, "--file", lp, "--trace", "tr-id", "--run", "tr-cases"], "");
  const err = nth(2n, res);
  if ((!(head(res) === 0n))) {
    return ("Phase4 --trace JSON run failed rc=" + al_str(head(res)) + " " + xatTrunc(err, 200n));
  } else {
    const miss = xatCheckAllTokens(
      err,
      [
        "TRACE {\"fn\":\"tr-id\"",
        "\\u00e2\\u0082AB",
        "\\u00c0\\u0080AB",
        "\\u00ed\\u00a0\\u0080A",
        "\\u00f5ABC",
        "\\u00ffABC",
        "\\u0001ABC",
        bytesU32(1118421825n),
        bytesU32(1101824738n),
        bytesU32(2157486064n)
      ]
    );
    if ((!(miss === null))) {
      return ("Phase4 --trace JSON " + miss + " in: " + xatTrunc(err, 300n));
    } else if ((al_truthy(xatContains(err, bytesU32(1128415743n))) ||
      al_truthy(xatContains(err, bytesU32(1111589602n))) ||
      al_truthy(xatContains(err, bytesU32(1111589056n))) ||
      al_truthy(xatContains(err, bytesU32(1098948845n))) ||
      al_truthy(xatContains(err, bytesU32(1128415733n))))) {
      return "Phase4 --trace JSON leaked raw invalid UTF-8 bytes";
    } else {
      return xatFirstErr(
        [
          xatP4gRun([
            cliBin,
            "--compiler",
            comp,
            "--file",
            expP,
            "--trace",
            "tr-exp",
            "--run",
            "tr-exp",
            "--args",
            "(41)"
          ], "", 0n, ["42", "TRACE {\"fn\":\"tr-exp\""], "Phase4 --trace + (export)"),
          xatP4gRun([
            cliBin,
            "--compiler",
            comp,
            "--file",
            expP,
            "--shake",
            "--trace",
            "tr-exp",
            "--run",
            "tr-exp",
            "--args",
            "(41)"
          ], "", 0n, ["42", "TRACE {\"fn\":\"tr-exp\""], "Phase4 --trace + --shake"),
          (() => {
            const rfn = sysExec([cliBin, "--compiler", comp, "--file", fnP, "--trace", "*", "--run", "tr-run"], "");
            if ((!(head(rfn) === 0n))) {
              return ("Phase4 --trace invalid-UTF8 fn name failed rc=" + al_str(head(rfn)) + " " + xatTrunc(nth(2n, rfn), 200n));
            } else if (((!(al_truthy(xatContains(nth(2n, rfn), "TRACE {\"fn\":\"f\\u00ff\"")))) ||
              al_truthy(xatContains(nth(2n, rfn), badFn)))) {
              return ("Phase4 --trace invalid-UTF8 fn name leaked raw bytes: " + xatTrunc(nth(2n, rfn), 200n));
            } else {
              return null;
            }
          })()
        ]
      );
    }
  }
}

/** Phase 4 part 5: compile the runtime-guards fixture at -O1/-O2 and run stack, flag, file-I/O, and trace-JSON checks. */
/** @caps (!fs !exec) */
export function xatRunPhase4Part5(cliBin: unknown, comp: unknown, td: unknown): unknown {
  const lp = xatPutFile(td, "p4g_guards.aln", xatP4gSrc());
  const b1 = xatPathJoin(td, "p4g_o1");
  const b2 = xatPathJoin(td, "p4g_o2");
  return al_or(
    xatCompileElf(comp, "xa-compile-air-m4b-elf-packed", lp, b1, "Phase4 guards -O1"),
    () => al_or(
      xatCompileElf(comp, "xa-compile-air-m4b-elf-o2", lp, b2, "Phase4 guards -O2"),
      () => xatFirstErr(
        [
          xatP4gStack(comp, b1, b2, lp),
          xatP4gFlags(b1),
          xatP4gFiles(b1, td),
          xatP4gTrace(cliBin, comp, lp, td)
        ]
      )
    )
  );
}

/** Phase 4: run all 5 Pass-3 runtime, GC, backtrace, manifest/REPL, and runtime-guard verification parts. */
/** @caps (!io !fs !exec) */
export function xatRunPhase4(cfg: unknown, td: unknown): unknown {
  const t0 = sysTimeNs();
  const comp = (cfg.get("compiler") ?? null);
  const evalBin = (cfg.get("eval") ?? null);
  return al_or(
    xatFirstErr(
      [
        xatRunPhase4Part1(comp, evalBin, td),
        xatRunPhase4Part2(comp, td),
        xatRunPhase4Part3(comp, td),
        xatRunPhase4Part4(comp, td),
        xatRunPhase4Part5((cfg.get("cli") ?? null), comp, td)
      ]
    ),
    () => xatPass(
      t0,
      "Phase 4",
      ("Pass-3 130-arg+61b overflow+qword eq, 2-Gen WB+>6MB tenured+30k weak-sym, " + "real backtraces AOT+JIT+fatal, --aln-manifest & --repl-*, stack-overflow LispError, runtime flag validation, non-regular read-file/mmap-file, UTF-8-safe --trace OK")
    )
  );
}

/** Return the Phase 5 pure-by-default dialect fixture exercising vectors, `values`/`mv-let`, `fx*`, `case`, HAMT maps, and byte ops. */
export function xatP5DialectSrc(bytesOut: unknown): unknown {
  return stringJoin(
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
      ("          (bytes-write-file s \"" + bytesOut + "\" 493))))")
    ],
    "\n"
  );
}

/** Verify every Phase 5 dialect call produces identical expected output across AOT, GC64K, W^X JIT, and reference evaluator. */
/** @caps (!fs-ro !exec) */
export function xatCheckP5Calls(comp: unknown, evalBin: unknown, lp: unknown, bp: unknown, calls: unknown): unknown {
  if ((calls === null)) {
    return null;
  } else {
    const c = head(calls);
    const fn = head(c);
    const astr = head(tail(c));
    const exp = nth(2n, c);
    const [ok1, out1, err1] = xatExecCheck([bp, "--call", fn, "--args", astr], "", ("P5 AOT " + fn));
    if (((ok1 === null) || (!(al_equal(xatTrim(out1), exp))))) {
      return ("Phase5 AOT " + fn + astr + " mismatch:\n  GOT=" + xatTrim(out1) + "\n  EXP=" + exp);
    } else {
      const [ok2, out2, err2] = xatExecCheck([bp, "--gc-size", "65536", "--call", fn, "--args", astr], "", ("P5 GC64K " + fn));
      if (((ok2 === null) || (!(al_equal(xatTrim(out2), exp))))) {
        return ("Phase5 GC64K " + fn + astr + " mismatch:\n  GOT=" + xatTrim(out2) + "\n  EXP=" + exp);
      } else {
        const [ok3, out3, err3] = xatExecCheck([comp, "--jit-aln", lp, "--call", fn, "--args", astr], "", ("P5 JIT " + fn));
        if (((ok3 === null) || (!(al_equal(xatTrim(out3), exp))))) {
          return ("Phase5 JIT " + fn + astr + " mismatch:\n  GOT=" + xatTrim(out3) + "\n  EXP=" + exp);
        } else {
          return al_or(
            xatOracleCheck(evalBin, lp, fn, astr, exp, ("Phase5 " + fn)),
            () => xatCheckP5Calls(comp, evalBin, lp, bp, tail(calls))
          );
        }
      }
    }
  }
}

/** Phase 5 dialect check: compile and cross-verify pure dialect builtins and `bytes-write-file` mode 0755. */
/** @caps (!fs !exec) */
export function xatRunPhase5Dialect(comp: unknown, evalBin: unknown, td: unknown): unknown {
  const bytesOut = xatPathJoin(td, "p5_bytes_out.bin");
  const lp = xatPutFile(td, "p5_dialect.aln", xatP5DialectSrc(bytesOut));
  const bp = xatPathJoin(td, "p5_dialect_elf");
  return al_or(
    xatCompileElf(comp, "xa-compile-air-m4b-elf-packed", lp, bp, "Phase5 dialect"),
    () => al_or(
      xatCheckP5Calls(comp, evalBin, lp, bp, [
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
      () => (() => {
        const st = sysStat(bytesOut);
        if (((st === null) || (!((nth(2n, st) & 511n) === 493n)))) {
          return "Phase5 bytes-write-file mode != 0o755 (493)";
        } else {
          return null;
        }
      })()
    )
  );
}

/** Verify pure-by-default compilation rejects legacy imperative constructs (`defvar`, `setq`, `while`, `!pure`) with expected errors. */
/** @caps (!fs !exec) */
export function xatCheckPureRejects(comp: unknown, td: unknown, cases: unknown): unknown {
  if ((cases === null)) {
    return null;
  } else {
    const c = head(cases);
    const lbl = head(c);
    const src = head(tail(c));
    const tok = nth(2n, c);
    const lp = xatPutFile(td, ("p5_bad_" + lbl + ".aln"), src);
    const bp = xatPathJoin(td, ("p5_bad_" + lbl + "_elf"));
    const res = sysExec(
      [comp, "--call", "xa-compile-air-m4b-elf-packed", "--aln-file-arg", lp, "--out-elf", bp],
      ""
    );
    const rc = head(res);
    const err = nth(2n, res);
    if (((rc === 0n) || (!(al_truthy(xatContains(err, tok)))))) {
      return ("Phase5 pure-by-default did not reject " + lbl + " (want " + tok + "): rc=" + al_str(rc) + " err=" + err);
    } else {
      return xatCheckPureRejects(comp, td, tail(cases));
    }
  }
}

/** Phase 5 tooling check: verify `--shake`, `--profile`, `xa-jit-call` GC evacuation, and `--compile-daemon`. */
/** @caps (!fs !exec) */
export function xatRunPhase5Tools(comp: unknown, td: unknown): unknown {
  const shLp = xatPutFile(
    td,
    "p5_shake.aln",
    "(export entry)\n(defun-local loop-sum (n acc) (if (<= n 0) acc (loop-sum (- n 1) (+ acc n))))\n(defun dead-fn (x) \"DEAD_SHAKEN_MARKER\")\n(defun entry (n) (loop-sum (+ n 0) 0))\n"
  );
  const shBp = xatPathJoin(td, "p5_shake_elf");
  const prBp = xatPathJoin(td, "p5_prof_elf");
  const jcLp = xatPathJoin(td, "p5_jitcall.aln");
  const dmLp = xatPathJoin(td, "p5_dm.aln");
  const dmBp = xatPathJoin(td, "p5_dm_elf");
  return al_or(
    xatCompileElf(comp, "xa-compile-air-m4b-elf-packed", shLp, shBp, "Phase5 --shake"),
    () => (() => {
      const [ok1, out1, err1] = xatExecCheck([shBp, "--call", "entry", "--args", "(100)"], "", "Phase5 shaken entry");
      if (((ok1 === null) || (!(al_equal(xatTrim(out1), "5050"))))) {
        return ("Phase5 shaken entry mismatch: " + out1);
      } else {
        const rDead = sysExec([shBp, "--call", "dead-fn", "--args", "(1)"], "");
        if ((head(rDead) === 0n)) {
          return "Phase5 shaken dead-fn should fail!";
        } else if (al_truthy(xatContains(readFile(shBp), "DEAD_SHAKEN_MARKER"))) {
          return "Phase5 DEAD_SHAKEN_MARKER still in shaken binary!";
        } else {
          return xatBindOk(
            okp(outp, errp),
            xatExecCheck(
              [
                comp,
                "--call",
                "xa-compile-air-m4b-elf-full-prof",
                "--aln-file-arg",
                shLp,
                "--args",
                "(\"all\" t t t nil nil nil)",
                "--out-elf",
                prBp
              ],
              "",
              "Phase5 --profile"
            ),
            (() => {
              const [ok2, out2, err2] = xatExecCheck([prBp, "--profile", "--call", "entry", "--args", "(200)"], "", "Phase5 profile run");
              if (((ok2 === null) ||
                (!(al_equal(xatTrim(out2), "20100"))) ||
                (!(al_truthy(xatContains(err2, "PROFILE_TOP:")))) ||
                (!(al_truthy(xatContains(err2, "loop-sum calls=1 ")))))) {
                return ("Phase5 --profile mismatch out=" + out2 + " err=" + err2);
              } else {
                writeFile(
                  jcLp,
                  ("(defun churn-jc (i g) (if (fx< i 3000) (churn-jc (fx+ i 1) (cons i g)) g))\n" + "(defun run-jc () !jit (let ((r (xa-jit-call '((defun mk (n) (list (fx+ n 1) \"jit-evac-ok\" (vec \"vstr\" n) (map-put (make-map) 'k n)))) \"mk\" '(41))) (_c (churn-jc 0 nil))) (list (nth 0 r) (nth 1 r) (nth 2 r) (map-get (nth 3 r) 'k))))\n")
                );
                const [ok3, out3, err3] = xatExecCheck(
              [comp, "--gc-size", "65536", "--jit-aln", jcLp, "--call", "run-jc"],
              "",
              "Phase5 xa-jit-call"
            );
                if (((ok3 === null) || (!(al_equal(xatTrim(out3), "(42 \"jit-evac-ok\" #(\"vstr\" 41) 41)"))))) {
                  return ("Phase5 xa-jit-call evac mismatch: " + out3);
                } else {
                  writeFile(dmLp, "(defun sq (x) (fx* x x))\n");
                  const [ok4, out4, err4] = xatExecCheck(
              [comp, "--compile-daemon"],
              ("file\t" + dmLp + "\t" + dmBp + "\nquit\n"),
              "Phase5 --compile-daemon"
            );
                  if (((ok4 === null) || (!(al_truthy(xatContains(out4, ("OK " + dmBp))))))) {
                    return ("Phase5 --compile-daemon failed: " + out4);
                  } else {
                    const [ok5, out5, err5] = xatExecCheck([dmBp, "--call", "sq", "--args", "(11)"], "", "Phase5 daemon binary");
                    if (((ok5 === null) || (!(al_equal(xatTrim(out5), "121"))))) {
                      return ("Phase5 daemon sq(11) mismatch: " + out5);
                    } else {
                      return null;
                    }
                  }
                }
              }
            })()
          );
        }
      }
    })()
  );
}

/** Return the Phase 5 actor fixture covering spawn/send/recv/monitor, 2500-hop ring, nested closure capture safety, and 1MiB zero-copy. */
export function xatP5ActorsSrc(): unknown {
  return stringJoin(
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
  );
}

/** Background actor spawning a JIT Node-1 TCP server process and forwarding its exit result to the test coordinator. */
/** @caps (!actors !exec) */
export function xatTcpN1Worker(parent: unknown, comp: unknown, n1Lp: unknown): unknown {
  return send(parent, sysExec([comp, "--jit-aln", n1Lp, "--call", "run-n1"], ""));
}

/**
 * Run a two-process TCP exchange: spawn the JIT node 1 from `n1-lp`, run the node 2 binary `n2-bp`, and require
 * both to exit 0 with node 2 printing `exp-n2` and node 1 printing `bye`; returns nil or a labeled error.
 */
/** @caps (!actors !exec) */
export function xatTcpPairRun(comp: unknown, n1Lp: unknown, n2Bp: unknown, expN2: unknown, label: unknown): unknown {
  const me = self();
  const _w = spawn(xatTcpN1Worker, [me, comp, n1Lp]);
  const early = recvTimeout(750n);
  if ((!(early === null))) {
    return (label + " TCP Node1 exited prematurely: " + formatSexp(early));
  } else {
    const rN2 = sysExec([n2Bp, "--call", "run-n2"], "");
    const mN1 = recvTimeout(15000n);
    if ((mN1 === null)) {
      return (label + " TCP Node1 timed out!");
    } else {
      const rN1 = tail(mN1);
      if ((!(head(rN1) === 0n))) {
        return (label + " TCP Node1 rc=" + al_str(head(rN1)) + " err=" + nth(2n, rN1));
      } else if ((!(head(rN2) === 0n))) {
        return (label + " TCP Node2 rc=" + al_str(head(rN2)) + " err=" + nth(2n, rN2));
      } else if ((!(al_equal(xatTrim(head(tail(rN2))), expN2)))) {
        return (label + " TCP Node2 mismatch: " + head(tail(rN2)));
      } else if ((!(al_equal(xatTrim(head(tail(rN1))), "bye")))) {
        return (label + " TCP Node1 stdout mismatch: " + head(tail(rN1)));
      } else {
        return null;
      }
    }
  }
}

/** Run the closure-capture GC/VM-growth actor check under 64KB GC to verify captures survive parent exit without leaking memory. */
/** @caps !exec */
export function xatCheckP5ActorCaptures(bin: unknown): unknown {
  return xatBindOk(
    ok(out, err),
    xatExecCheck([bin, "--gc-size", "65536", "--call", "p5-captures"], "", "Phase5 closure captures"),
    (al_equal(xatTrim(out), "((ok t 1 12000) (ok t 1 14000 14000) capture-ok capture-ok t)") ? null : ("Phase5 closure captures mismatch: " + out))
  );
}

/** Phase 5 actors & distributed TCP check: verify local actors, ring, zero-copy binaries, and 2-process TCP remote JIT. */
/** @caps (!io !fs !exec !actors) */
export function xatRunPhase5ActorsTcp(comp: unknown, evalBin: unknown, td: unknown): unknown {
  const actLp = xatPutFile(td, "p5_actors.aln", xatP5ActorsSrc());
  const actBp = xatPathJoin(td, "p5_actors_elf");
  return al_or(
    xatCompileElf(comp, "xa-compile-air-m4b-elf-packed", actLp, actBp, "Phase5 actors"),
    () => al_or(
      xatCheckP5Calls(comp, evalBin, actLp, actBp, [["p5-actors", "()", "(t t nil 630 nil (down noproc) t t (ok . queued))"]]),
      () => al_or(
        xatCheckP5ActorCaptures(actBp),
        () => (() => {
          const [okR, outR, errR] = xatExecCheck([actBp, "--gc-size", "65536", "--call", "p5-ring"], "", "Phase5 p5-ring");
          if (((okR === null) || (!(al_equal(xatTrim(outR), "2500"))))) {
            return ("Phase5 p5-ring mismatch: " + outR);
          } else {
            const [okZ, outZ, errZ] = xatExecCheck([actBp, "--gc-size", "65536", "--call", "p5-zerocopy"], "", "Phase5 p5-zerocopy");
            if (((okZ === null) || (!(al_equal(xatTrim(outZ), "(1048576 65 72 t t t)"))))) {
              return ("Phase5 p5-zerocopy mismatch: " + outZ);
            } else {
              const base = (29500n + al_mod(sysTimeNs(), 3000n));
              const p1S = al_str(base);
              const p2S = al_str((base + 1n));
              const n1Lp = xatPutFile(
                td,
                "p5_n1.aln",
                ("(defun run-n1 () (!net !actors !jit) (progn (node-listen 1 " + p1S + ") " + "(let* ((msg (recv)) (rpid (nth 0 msg)) (rport (nth 1 msg)) " + "(code (nth 2 msg)) (fn (nth 3 msg)) (pay (nth 4 msg)) " + "(ans (xa-jit-call code fn (list pay)))) " + "(node-connect 2 \"127.0.0.1\" rport) " + "(send rpid (list 'dist-ok (self) ans)) (recv))))\n")
              );
              const n2Lp = xatPutFile(
                td,
                "p5_n2.aln",
                ("(defun run-n2 () (!net !actors) (progn (node-listen 2 " + p2S + ") " + "(node-connect 1 \"127.0.0.1\" " + p1S + ") " + "(node-connect 1 \"127.0.0.1\" " + p1S + ") " + "(let* ((rm (make-pid 1 1)) " + "(code '((defun rev (m) (list (map-get m 'k) (* (map-get m 'n) 2) (f64-vecp (map-get m 'fv)) (len (map-get m 'fv)) (f64->int (f64-vec-sum (map-get m 'fv))) (f64-vecp (map-get m 'fv0)) (len (map-get m 'fv0)) (len (map-get m 'big)))))) " + "(m (map-put (map-put (map-put (map-put (map-put (make-map) 'k 'tcp) 'n 1000000000000000000000000000000) 'fv (f64-vec-from-list (list (f64/ (f64 3) (f64 2)) (f64/ (f64 5) (f64 2))))) 'fv0 (f64-vec-from-list nil)) 'big (u8-vec-make 4194304 65)))) " + "(send rm (list (self) " + p2S + " code \"rev\" m)) " + "(let ((ans (recv))) (send rm 'bye) ans))))\n")
              );
              const n2Bp = xatPathJoin(td, "p5_n2_elf");
              return al_or(
                xatCompileElf(comp, "xa-compile-air-m4b-elf-packed", n2Lp, n2Bp, "Phase5 n2"),
                () => xatTcpPairRun(comp, n1Lp, n2Bp, "(dist-ok #<pid:1.1> (tcp 2000000000000000000000000000000 t 2 4 t 0 4194304))", "Phase5")
              );
            }
          }
        })()
      )
    )
  );
}

/** Convert a 0..15 nibble to an uppercase hex digit for `/proc/net/tcp` port matching. */
export function xatSecNetHexd(n: unknown): unknown {
  return al_sub("0123456789ABCDEF", n, al_wrap((n + 1n)));
}

/** Format a 16-bit TCP port as 4 uppercase hex digits matching `/proc/net/tcp`. */
export function xatSecNetHex4(n: unknown): unknown {
  return (xatSecNetHexd(((n >> 12n) & 15n)) + xatSecNetHexd(((n >> 8n) & 15n)) + xatSecNetHexd(((n >> 4n) & 15n)) + xatSecNetHexd((n & 15n)));
}

/** Return the SecNet TCP actor listener/client fixture collecting all received messages up to `"good"`. */
export function xatSecNetSrc(): unknown {
  return stringJoin(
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
  );
}

/** Build an `env` command invoking a binary with controlled `ALIEN_NODE_COOKIE` and cleared/overridden `ALIEN_NODE_BIND`. */
export function xatSecNetArgv(cookie: unknown, extra: unknown, bin: unknown, args: unknown): unknown {
  return cons(
    "/usr/bin/env",
    cons(
      "-u",
      cons("ALIEN_NODE_BIND", cons(("ALIEN_NODE_COOKIE=" + cookie), append(extra, cons(bin, args))))
    )
  );
}

/** Actor wrapper executing a SecNet server or fake peer subprocess and sending its tagged result back. */
/** @caps (!actors !exec) */
export function xatSecNetSrvWorker(parent: unknown, tag: unknown, argv: unknown): unknown {
  return send(parent, [tag, sysExec(argv, "")]);
}

/** Actor opening a raw TCP connection that reads the challenge and stays idle to verify the ~5s handshake timeout. */
/** @caps (!io !exec !actors) */
export function xatSecNetIdleWorker(parent: unknown, port: unknown): unknown {
  const t0 = sysTimeNs();
  const res = sysExec(
    [
      "/bin/bash",
      "-c",
      ("exec 3<>/dev/tcp/127.0.0.1/" + al_str(port) + "; head -c 40 <&3 >/dev/null; read -t 12 -n 1 -u 3 x; exit $?")
    ],
    ""
  );
  return send(parent, [sym("idle"), [head(res), xatMsSince(t0)]]);
}

/** Inject an unauthenticated raw actor frame over `/dev/tcp` to verify listeners drop unauthenticated payloads. */
/** @caps !exec */
export function xatSecNetInject(port: unknown): unknown {
  return sysExec(
    [
      "/bin/bash",
      "-c",
      ("exec 3<>/dev/tcp/127.0.0.1/" + al_str(port) + "; " + "printf '\\x45\\x00\\x00\\x00\\x01\\x00\\x00\\x00\\x07\\x00\\x00\\x00\\x03\\x40\\x00\\x00\\x00INJECTED-FROM-NETWORK-0123456789abcdefghijklmnopqrstuvwxyzABCDEF' >&3; sleep 0.3")
    ],
    ""
  );
}

/** Invoke the compiled SecNet client with a given cookie, tag, and port. */
/** @caps !exec */
export function xatSecNetClient(bin: unknown, cookie: unknown, tag: unknown, port: unknown): unknown {
  return sysExec(
    xatSecNetArgv(cookie, null, bin, ["--call", "sec-net-cli", "--args", ("(\"" + tag + "\" " + al_str(port) + ")")]),
    ""
  );
}

/** Invoke the reference evaluator's SecNet client with a given cookie, tag, and port. */
/** @caps !exec */
export function xatSecNetEvalClient(evalBin: unknown, lp: unknown, cookie: unknown, tag: unknown, port: unknown): unknown {
  return sysExec(
    xatSecNetArgv(cookie, null, evalBin, ["--eval-file", lp, "--call", "sec-net-cli", "--args", ("(\"" + tag + "\" " + al_str(port) + ")")]),
    ""
  );
}

/** Fire raw-frame injection, wrong-cookie, and wrong-length-cookie attack attempts at a SecNet listener. */
/** @caps !exec */
export function xatSecNetBattery(bin: unknown, port: unknown, ck: unknown): unknown {
  const _a = xatSecNetInject(port);
  const _b = xatSecNetClient(bin, (ck + "B"), "bad-cookie", port);
  const _c = xatSecNetClient(bin, (ck + "AA"), "bad-length", port);
  return true;
}

/** Check whether `/proc/net/tcp` text contains every expected listening socket entry. */
export function xatSecNetAllIn(txt: unknown, keys: unknown): unknown {
  if ((keys === null)) {
    return true;
  } else if (al_truthy(xatContains(txt, head(keys)))) {
    return xatSecNetAllIn(txt, tail(keys));
  } else {
    return null;
  }
}

/** Poll `/proc/net/tcp` until all expected test listeners enter LISTEN state (or retries expire). */
/** @caps !exec */
export function xatSecNetWaitListen(keys: unknown, n: unknown): unknown {
  if ((n <= 0n)) {
    return null;
  } else {
    const txt = head(tail(sysExec(["/bin/cat", "/proc/net/tcp"], "")));
    if (al_truthy(xatSecNetAllIn(txt, keys))) {
      return txt;
    } else {
      sysExec(["sleep", "0.1"], "");
      return xatSecNetWaitListen(keys, al_wrap((n - 1n)));
    }
  }
}

/** Check whether all required worker tags have reported back into the accumulator alist. */
export function xatSecNetHaveAll(needs: unknown, acc: unknown): unknown {
  if ((needs === null)) {
    return true;
  } else if ((assoc(head(needs), acc) === null)) {
    return null;
  } else {
    return xatSecNetHaveAll(tail(needs), acc);
  }
}

/** Receive tagged worker results until every expected tag arrives or the 30s timeout expires. */
/** @caps !actors */
export function xatSecNetCollect(needs: unknown, acc: unknown): unknown {
  if (al_truthy(xatSecNetHaveAll(needs, acc))) {
    return acc;
  } else {
    const m = recvTimeout(30000n);
    if ((m === null)) {
      return acc;
    } else {
      return xatSecNetCollect(needs, cons(tail(m), acc));
    }
  }
}

/** Verify a SecNet listener exited cleanly and delivered solely the single authenticated `"good"` message. */
export function xatSecNetSrvOk(acc: unknown, tag: unknown): unknown {
  const e = assoc(tag, acc);
  if ((e === null)) {
    return ("SecNet " + al_str(tag) + " server never finished");
  } else {
    const res = head(tail(e));
    if ((!(head(res) === 0n))) {
      return ("SecNet " + al_str(tag) + " server rc=" + al_str(head(res)) + " err=" + xatTrunc(nth(2n, res), 200n));
    } else if (al_equal(xatTrim(head(tail(res))), "(\"good\")")) {
      return null;
    } else {
      return ("SecNet " + al_str(tag) + " delivered " + xatTrunc(head(tail(res)), 200n) + " (expected only the authenticated message)");
    }
  }
}

/** Verify `node-listen` and `node-connect` reject missing/short cookies and invalid `ALIEN_NODE_BIND` addresses. */
/** @caps (!fs-ro !exec) */
export function xatSecNetNeg(bin: unknown, evalBin: unknown, lp: unknown): unknown {
  const arg = ["--call", "sec-net-srv", "--args", "(29990 100)"];
  const carg = ["--call", "sec-net-cli", "--args", "(\"x\" 29990)"];
  return xatFirstErr(
    [
      xatExpectFailTokens(
        cons("/usr/bin/env", cons("-u", cons("ALIEN_NODE_COOKIE", cons(bin, arg)))),
        ["ALIEN_NODE_COOKIE"],
        "SecNet node-listen without cookie"
      ),
      xatExpectFailTokens(
        xatSecNetArgv("", null, bin, arg),
        ["ALIEN_NODE_COOKIE"],
        "SecNet node-listen empty cookie"
      ),
      xatExpectFailTokens(
        xatSecNetArgv("0123456789abcde", null, bin, arg),
        ["ALIEN_NODE_COOKIE"],
        "SecNet node-listen 15-byte cookie"
      ),
      xatExpectFailTokens(
        cons("/usr/bin/env", cons("-u", cons("ALIEN_NODE_COOKIE", cons(bin, carg)))),
        ["ALIEN_NODE_COOKIE"],
        "SecNet node-connect without cookie"
      ),
      xatExpectFailTokens(
        xatSecNetArgv("short", null, bin, carg),
        ["ALIEN_NODE_COOKIE"],
        "SecNet node-connect short cookie"
      ),
      xatExpectFailTokens(
        xatSecNetArgv("0123456789abcdef", ["ALIEN_NODE_BIND=not-an-ip"], bin, arg),
        ["ALIEN_NODE_BIND"],
        "SecNet node-listen invalid ALIEN_NODE_BIND"
      ),
      (
        ((!(al_equal(evalBin, ""))) && al_truthy(xatStatExists(evalBin)))
          ? xatExpectFailTokens(
            cons(
              "/usr/bin/env",
              cons(
                "-u",
                cons(
                  "ALIEN_NODE_COOKIE",
                  cons(evalBin, ["--eval-file", lp, "--call", "sec-net-srv", "--args", "(29990 100)"])
                )
              )
            ),
            ["ALIEN_NODE_COOKIE"],
            "SecNet evaluator node-listen without cookie"
          )
          : null
      )
    ]
  );
}

/**
 * TCP port bands are disjoint and below the kernel ephemeral range (32768+) so phases can run
 * in parallel: 5/hs 12000-18902, 6/eval 19000-19990, 5/pos 20000-24903, 16 25000-28499,
 * 23 regress 28902-28903, 5/actors 29500-32500.
 * Verify default loopback binding, explicit `ALIEN_NODE_BIND=0.0.0.0`, attack rejection, 5s idle timeout, and authenticated delivery.
 */
/** @caps (!io !fs-ro !exec !actors) */
export function xatSecNetPos(bin: unknown, evalBin: unknown, lp: unknown): unknown {
  const haveEval = ((!(al_equal(evalBin, ""))) ? xatStatExists(evalBin) : null);
  const base = al_wrap((20000n + al_mod((sysTimeNs() >> 7n), 4901n)));
  const p1 = base;
  const p2 = al_wrap((base + 1n));
  const p3 = al_wrap((base + 2n));
  const p4 = al_wrap((base + 3n));
  const ckb = ("sec-net-cookie-" + al_str(sysTimeNs()) + "-");
  const ck = (ckb + "A");
  const me = self();
  const k1 = ("0100007F:" + xatSecNetHex4(p1) + " 00000000:0000 0A");
  const k1Any = ("00000000:" + xatSecNetHex4(p1) + " 00000000:0000 0A");
  const k2Any = ("00000000:" + xatSecNetHex4(p2) + " 00000000:0000 0A");
  const k3 = ("0100007F:" + xatSecNetHex4(p3) + " 00000000:0000 0A");
  const k4 = ("0100007F:" + xatSecNetHex4(p4) + " 00000000:0000 0A");
  const _w1 = spawn(
    xatSecNetSrvWorker,
    [
      me,
      sym("w1"),
      xatSecNetArgv(ck, null, bin, ["--call", "sec-net-srv", "--args", ("(" + al_str(p1) + " 20000)")])
    ]
  );
  const _w2 = spawn(
    xatSecNetSrvWorker,
    [
      me,
      sym("w2"),
      xatSecNetArgv(ck, ["ALIEN_NODE_BIND=0.0.0.0"], bin, ["--call", "sec-net-srv", "--args", ("(" + al_str(p2) + " 20000)")])
    ]
  );
  const _w3 = spawn(
    xatSecNetSrvWorker,
    [
      me,
      sym("w3"),
      xatSecNetArgv(ck, null, bin, ["--call", "sec-net-srv", "--args", ("(" + al_str(p3) + " 20000)")])
    ]
  );
  const _w4 = (
    al_truthy(haveEval)
      ? spawn(
        xatSecNetSrvWorker,
        [
          me,
          sym("w4"),
          xatSecNetArgv(ck, null, evalBin, ["--eval-file", lp, "--call", "sec-net-srv", "--args", ("(" + al_str(p4) + " 20000)")])
        ]
      )
      : null
  );
  const tcp = xatSecNetWaitListen((al_truthy(haveEval) ? [k1, k2Any, k3, k4] : [k1, k2Any, k3]), 80n);
  if ((tcp === null)) {
    return ("SecNet listeners (127.0.0.1:" + al_str(p1) + ", ALIEN_NODE_BIND 0.0.0.0:" + al_str(p2) + ", 127.0.0.1:" + al_str(p3) + ") not found in /proc/net/tcp");
  } else if (al_truthy(xatContains(tcp, k1Any))) {
    return ("SecNet node-listen bound 0.0.0.0:" + al_str(p1) + " by default (must be loopback only)");
  } else {
    const _idle = spawn(xatSecNetIdleWorker, [me, p3]);
    const _a = xatSecNetBattery(bin, p1, ckb);
    const _d = xatSecNetClient(bin, ck, "good", p1);
    const _e = xatSecNetClient(bin, ck, "good", p2);
    const _g = (
      al_truthy(haveEval)
        ? (() => {
          xatSecNetBattery(bin, p4, ckb);
          xatSecNetEvalClient(evalBin, lp, (ckb + "B"), "bad-cookie", p4);
          return xatSecNetClient(bin, ck, "good", p4);
        })()
        : null
    );
    const acc1 = xatSecNetCollect([sym("idle")], null);
    const _f = (
      al_truthy(haveEval)
        ? xatSecNetEvalClient(evalBin, lp, ck, "good", p3)
        : xatSecNetClient(bin, ck, "good", p3)
    );
    const acc = xatSecNetCollect((
      al_truthy(haveEval)
        ? [sym("w1"), sym("w2"), sym("w3"), sym("w4"), sym("idle")]
        : [sym("w1"), sym("w2"), sym("w3"), sym("idle")]
    ), acc1);
    const idle = assoc(sym("idle"), acc);
    return xatFirstErr(
      [
        xatSecNetSrvOk(acc, sym("w1")),
        xatSecNetSrvOk(acc, sym("w2")),
        xatSecNetSrvOk(acc, sym("w3")),
        (al_truthy(haveEval) ? xatSecNetSrvOk(acc, sym("w4")) : null),
        (
          (idle === null)
            ? "SecNet idle unauthenticated connection result missing"
            : (() => {
              const rc = head(head(tail(idle)));
              const ms = head(tail(head(tail(idle))));
              if ((!(rc === 1n))) {
                return ("SecNet idle unauthenticated socket was not closed by the listener (rc=" + al_str(rc) + ")");
              } else if (((ms < 3500n) || (ms > 7500n))) {
                return ("SecNet handshake timeout not ~5 s: closed after " + al_str(ms) + " ms");
              } else {
                return null;
              }
            })()
        )
      ]
    );
  }
}

/** Compile the SecNet fixture and run negative, positive, mutual-handshake, and SHA-256/HMAC KAT security suites. */
/** @caps (!io !fs !exec !actors) */
export function xatSecNetRun(comp: unknown, evalBin: unknown, td: unknown): unknown {
  const lp = xatPathJoin(td, "sec_net.aln");
  const bp = xatPathJoin(td, "sec_net_elf");
  if ((!al_truthy(xatStatExists("/bin/bash")))) {
    return "SecNet needs /bin/bash (/dev/tcp raw client)";
  } else {
    writeFile(lp, xatSecNetSrc());
    return al_or(
      xatCompileElf(comp, "xa-compile-air-m4b-elf-packed", lp, bp, "SecNet compile"),
      () => xatFirstErr(
        [
          xatSecNetNeg(bp, evalBin, lp),
          xatSecNetPos(bp, evalBin, lp),
          xatSecNetHs(comp, bp, td),
          xatSecKatRun(comp, evalBin, td)
        ]
      )
    );
  }
}

/** Return the FIPS 180-4 SHA-256 and RFC 4231 HMAC-SHA256 known-answer, reference-parity, type-error, and sandbox fuel fixture. */
export function xatSecKatSrc(): unknown {
  return stringJoin(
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
  );
}

/** Compute expected SHA-256 hex digests across padding boundary lengths using host `sha256sum`. */
/** @caps !exec */
export function xatSecKatExpectLensLoop(ns: unknown, acc: unknown): unknown {
  if ((ns === null)) {
    return ("(" + stringJoin(reverse(acc), " ") + ")");
  } else {
    const res = sysExec(["sha256sum"], xatSecKatRep("a", head(ns)));
    const hex = al_sub(head(tail(res)), 0n, 64n);
    return xatSecKatExpectLensLoop(tail(ns), cons(("\"" + hex + "\""), acc));
  }
}

/** Repeat a string `n` times via doubling for SHA-256 boundary-length test inputs. */
export function xatSecKatRep(s: unknown, n: unknown): unknown {
  if ((n <= 0n)) {
    return "";
  } else if ((n === 1n)) {
    return s;
  } else {
    const h = xatSecKatRep(s, (n >> 1n));
    if (((n & 1n) === 1n)) {
      return (h + h + s);
    } else {
      return (h + h);
    }
  }
}

/** Verify SHA-256/HMAC-SHA256 KATs, Lisp reference parity, GC64K, type checks, sandbox fuel metering, `sha256sum`, and evaluator parity. */
/** @caps (!fs-ro !exec) */
export function xatSecKatAll(bin: unknown, evalBin: unknown, lp: unknown, comp: unknown): unknown {
  const allT = "(t t t t t t t t t t t)";
  return xatFirstErr(
    [
      xatCallOk(bin, "sec-kat", allT, "SecKat sha256/hmac-sha256 FIPS 180-4 + RFC 4231 (-O1)"),
      xatCmdCallOk(
        bin,
        "--gc-size",
        "65536",
        "sec-kat-ref-ok",
        "t",
        "SecKat hmac vs Lisp reference GC64K"
      ),
      xatCallOk(bin, "sec-kat-ref-ok", "t", "SecKat hmac vs Lisp reference (key/msg lengths 0..256)"),
      xatCallOk(bin, "sec-kat-types", "(err err err)", "SecKat non-string args are type errors"),
      xatCmdCallOk(
        comp,
        "--jit-aln",
        lp,
        "sec-kat-sb",
        "(ok \"ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad\")",
        "SecKat sha256 inside xa-jit-sandbox caps none"
      ),
      xatCmdCallOk(
        comp,
        "--jit-aln",
        lp,
        "sec-kat-sb-fuel",
        "(err \"Sandbox fuel limit exceeded\")",
        "SecKat sandbox charges fuel per hashed 64-byte block"
      ),
      xatCmdCallOk(
        comp,
        "--jit-aln",
        lp,
        "sec-kat-sb-fuel-ok",
        "(ok (32 32))",
        "SecKat sandbox small hash within fuel"
      ),
      xatCallOk(
        bin,
        "sec-kat-lens",
        xatSecKatExpectLensLoop([0n, 1n, 54n, 55n, 56n, 57n, 63n, 64n, 65n, 119n, 120n, 127n, 128n, 129n, 1000n, 4097n], null),
        "SecKat padding boundaries vs sha256sum"
      ),
      (
        ((!(al_equal(evalBin, ""))) && al_truthy(xatStatExists(evalBin)))
          ? xatFirstErr(
            [
              xatCmdCallOk(evalBin, "--eval-file", lp, "sec-kat", allT, "SecKat reference interpreter"),
              xatCmdCallOk(evalBin, "--eval-file", lp, "sec-kat-ref-ok", "t", "SecKat reference interpreter hmac")
            ]
          )
          : null
      )
    ]
  );
}

/** Compile the SHA-256/HMAC fixture at -O1/-O2 and run the full cryptographic KAT verification suite. */
/** @caps (!fs !exec) */
export function xatSecKatRun(comp: unknown, evalBin: unknown, td: unknown): unknown {
  const lp = xatPutFile(td, "sec_kat.aln", xatSecKatSrc());
  const b1 = xatPathJoin(td, "sec_kat_o1");
  const b2 = xatPathJoin(td, "sec_kat_o2");
  const c1 = xatCompileElf(comp, "xa-compile-air-m4b-elf-packed", lp, b1, "SecKat compile -O1");
  const c2 = xatCompileElf(comp, "xa-compile-air-m4b-elf-o2", lp, b2, "SecKat compile -O2");
  return xatFirstErr(
    [
      c1,
      c2,
      xatSecKatAll(b1, evalBin, lp, comp),
      xatCallOk(b2, "sec-kat", "(t t t t t t t t t t t)", "SecKat -O2"),
      xatCmdCallOk(b2, "--gc-size", "65536", "sec-kat-ref-ok", "t", "SecKat -O2 GC64K")
    ]
  );
}

/**
 * Fake peers are tiny raw-IR ELFs (no libc, no Python): fake0 listens, sends "ALNODE02"|Ns(fixed), reads 64 bytes,
 * answers with 32 zero bytes (a forged server MAC), then dumps every byte it received to stdout; fake1 accepts and
 * stays silent for 8 s, then dumps whatever arrived.
 * Byte-swap a 16-bit TCP port to network (big-endian) order for raw-IR `sockaddr_in` structs.
 */
export function xatSecNetBe16(p: unknown): unknown {
  return (al_wrap(((p & 255n) << 8n)) | (p >> 8n));
}

/** Emit raw x86-64 IR prologue for a minimal fake TCP peer that binds, listens, and accepts one loopback connection. */
export function xatSecNetFakeHead(port: unknown): unknown {
  return [
    ["label", "_start"],
    ["lea-rip", 15n, "xa_bss_base"],
    ["mov-ri", 0n, 41n],
    ["mov-ri", 7n, 2n],
    ["mov-ri", 6n, 1n],
    ["mov-ri", 2n, 0n],
    ["syscall"],
    ["mov-rr", 14n, 0n],
    ["mov-ri", 0n, 1n],
    ["mov-mr", 15n, 0n, 0n],
    ["mov-rr", 7n, 14n],
    ["mov-ri", 6n, 1n],
    ["mov-ri", 2n, 2n],
    ["mov-rr", 10n, 15n],
    ["mov-ri", 8n, 4n],
    ["mov-ri", 0n, 54n],
    ["syscall"],
    [
      "mov-ri",
      0n,
      al_wrap((2n + al_wrap((al_wrap((xatSecNetBe16(port) << 16n)) + al_wrap((16777343n << 32n))))))
    ],
    ["mov-mr", 15n, 16n, 0n],
    ["mov-ri", 0n, 0n],
    ["mov-mr", 15n, 24n, 0n],
    ["mov-rr", 7n, 14n],
    ["mov-rr", 6n, 15n],
    ["add-ri", 6n, 16n],
    ["mov-ri", 2n, 16n],
    ["mov-ri", 0n, 49n],
    ["syscall"],
    ["mov-rr", 7n, 14n],
    ["mov-ri", 6n, 4n],
    ["mov-ri", 0n, 50n],
    ["syscall"],
    ["mov-rr", 7n, 14n],
    ["mov-ri", 6n, 0n],
    ["mov-ri", 2n, 0n],
    ["mov-ri", 0n, 43n],
    ["syscall"],
    ["mov-rr", 13n, 0n]
  ];
}

/** Emit raw IR for fake peer 0: send a fixed challenge, capture 64 client bytes, send a forged zero MAC, and dump received bytes. */
export function xatSecNetFakeTail0(): unknown {
  return [
    ["mov-ri", 0n, 842024260n],
    ["shl-ri", 0n, 32n],
    ["mov-ri", 1n, 1330531393n],
    ["or-rr", 0n, 1n],
    ["mov-mr", 15n, 64n, 0n],
    ["mov-ri", 0n, 1229782938247303441n],
    ["mov-mr", 15n, 72n, 0n],
    ["mov-mr", 15n, 80n, 0n],
    ["mov-mr", 15n, 88n, 0n],
    ["mov-mr", 15n, 96n, 0n],
    ["mov-rr", 7n, 13n],
    ["mov-rr", 6n, 15n],
    ["add-ri", 6n, 64n],
    ["mov-ri", 2n, 40n],
    ["mov-ri", 0n, 1n],
    ["syscall"],
    ["mov-ri", 8n, 0n],
    ["label", "rd"],
    ["mov-rr", 7n, 13n],
    ["mov-rr", 6n, 15n],
    ["add-ri", 6n, 256n],
    ["add-rr", 6n, 8n],
    ["mov-ri", 2n, 64n],
    ["sub-rr", 2n, 8n],
    ["mov-ri", 0n, 0n],
    ["syscall"],
    ["cmp-ri", 0n, 0n],
    ["jcc", "le", "dump"],
    ["add-rr", 8n, 0n],
    ["cmp-ri", 8n, 64n],
    ["jcc", "l", "rd"],
    ["mov-rr", 7n, 13n],
    ["mov-rr", 6n, 15n],
    ["add-ri", 6n, 512n],
    ["mov-ri", 2n, 32n],
    ["mov-ri", 0n, 1n],
    ["syscall"],
    ["label", "dump"],
    ["mov-ri", 7n, 1n],
    ["mov-rr", 6n, 15n],
    ["add-ri", 6n, 256n],
    ["mov-rr", 2n, 8n],
    ["mov-ri", 0n, 1n],
    ["syscall"],
    ["label", "more"],
    ["mov-rr", 7n, 13n],
    ["mov-rr", 6n, 15n],
    ["add-ri", 6n, 1024n],
    ["mov-ri", 2n, 1024n],
    ["mov-ri", 0n, 0n],
    ["syscall"],
    ["cmp-ri", 0n, 0n],
    ["jcc", "le", "fin"],
    ["mov-rr", 2n, 0n],
    ["mov-ri", 7n, 1n],
    ["mov-rr", 6n, 15n],
    ["add-ri", 6n, 1024n],
    ["mov-ri", 0n, 1n],
    ["syscall"],
    ["jmp", "more"],
    ["label", "fin"],
    ["mov-ri", 0n, 231n],
    ["mov-ri", 7n, 0n],
    ["syscall"]
  ];
}

/** Emit raw IR for fake peer 1: accept, sleep 8s silently, then dump any bytes sent by the connector. */
export function xatSecNetFakeTail1(): unknown {
  return [
    ["mov-ri", 0n, 8n],
    ["mov-mr", 15n, 0n, 0n],
    ["mov-ri", 0n, 0n],
    ["mov-mr", 15n, 8n, 0n],
    ["mov-rr", 7n, 15n],
    ["mov-ri", 6n, 0n],
    ["mov-ri", 0n, 35n],
    ["syscall"],
    ["mov-rr", 7n, 13n],
    ["mov-rr", 6n, 15n],
    ["add-ri", 6n, 256n],
    ["mov-ri", 2n, 512n],
    ["mov-ri", 10n, 64n],
    ["mov-ri", 8n, 0n],
    ["mov-ri", 9n, 0n],
    ["mov-ri", 0n, 45n],
    ["syscall"],
    ["cmp-ri", 0n, 0n],
    ["jcc", "le", "fin"],
    ["mov-rr", 2n, 0n],
    ["mov-ri", 7n, 1n],
    ["mov-rr", 6n, 15n],
    ["add-ri", 6n, 256n],
    ["mov-ri", 0n, 1n],
    ["syscall"],
    ["label", "fin"],
    ["mov-ri", 0n, 231n],
    ["mov-ri", 7n, 0n],
    ["syscall"]
  ];
}

/** Emit a standalone raw-IR ELF binary for fake peer 0 (forged MAC) or fake peer 1 (silent listener). */
/** @caps !exec */
export function xatSecNetMkFake(comp: unknown, td: unknown, name: unknown, port: unknown, mode: unknown): unknown {
  const args = formatSexp(
    [
      append(xatSecNetFakeHead(port), ((mode === 0n) ? xatSecNetFakeTail0() : xatSecNetFakeTail1())),
      [["label", "d0"], ["quad-data", 0n]],
      8192n
    ]
  );
  const [ok, out, err] = xatExecCheck(
  [comp, "--call", "xa-emit-elf-packed", "--args", args, "--out-elf", xatPathJoin(td, name)],
  "",
  ("SecNet fake peer " + name)
);
  if (al_truthy(ok)) {
    return null;
  } else {
    return out;
  }
}

/** Hex-escape raw bytes as `\xHH` for bash `printf` in `/dev/tcp` handshake tests. */
export function xatSecNetEscLoop(s: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return stringJoin(reverse(acc), "");
  } else {
    const c = al_at(s, i);
    return xatSecNetEscLoop(s, al_wrap((i + 1n)), n, cons(("\\x" + xatSecNetHexd((c >> 4n)) + xatSecNetHexd((c & 15n))), acc));
  }
}

/**
 * Raw (bash /dev/tcp) peer: read the 40-byte challenge, send `payload`, count what the listener sends back afterwards.
 * stdout = "<80 hex chars of the challenge>\n<bytes received after payload>\n".
 */
/** @caps !exec */
export function xatSecNetChat(port: unknown, payload: unknown): unknown {
  return head(tail(sysExec(
    [
      "/bin/bash",
      "-c",
      ("exec 3<>/dev/tcp/127.0.0.1/" + al_str(port) + "; head -c 40 <&3 | od -An -tx1 | tr -d ' \\n'; echo; " + "printf '" + xatSecNetEscLoop(payload, 0n, al_len(payload), null) + "' >&3; " + "timeout 4 cat <&3 | wc -c")
    ],
    ""
  )));
}

/** Build a forged raw actor wire frame used in handshake replay and garbage-MAC probing. */
export function xatSecNetFrame(): unknown {
  const payload = (bytesByte(3n) + bytesU32(64n) + "INJECTED-FROM-NETWORK-0123456789abcdefghijklmnopqrstuvwxyzABCDEF");
  return (bytesU32(al_len(payload)) + bytesU64(al_wrap((al_wrap((7n << 32n)) + 1n))) + payload);
}

/** Run a SecNet client in an actor and report its exit code, stderr, and elapsed ms for timeout assertions. */
/** @caps (!io !exec !actors) */
export function xatSecNetTimedClient(bin: unknown, cookie: unknown, tag: unknown, port: unknown, parent: unknown, msgtag: unknown): unknown {
  const t0 = sysTimeNs();
  const res = xatSecNetClient(bin, cookie, tag, port);
  return send(parent, [msgtag, [head(res), nth(2n, res), xatMsSince(t0)]]);
}

/** Assert mutual HMAC authentication: fake MAC rejected, cookie never on wire, replay/garbage MAC dropped, unique nonces, 5s timeout. */
export function xatSecNetHsChecks(acc: unknown, ck: unknown, chal1: unknown, chal2: unknown, cap: unknown, r0: unknown, rpl: unknown, dial: unknown, rwrong: unknown, rwrong2: unknown, w5Ok: unknown): unknown {
  const w6 = assoc(sym("w6"), acc);
  const f1 = assoc(sym("f1"), acc);
  const c1 = assoc(sym("c1"), acc);
  return xatFirstErr(
    [
      ((head(r0) === 0n) ? "SecNet handshake: node-connect to a fake listener (forged server MAC) was accepted" : (al_truthy(xatContains(nth(2n, r0), "authentication")) ? null : ("SecNet fake-listener error text: " + xatTrunc(nth(2n, r0), 160n)))),
      (
        (al_len(cap) === 64n)
          ? null
          : ("SecNet fake listener should receive exactly Nc|MAC (64 bytes), got " + al_str(al_len(cap)))
      ),
      (al_truthy(xatContains(cap, ck)) ? "SecNet COOKIE LEAKED to a fake listener" : null),
      (
        ((al_len(rpl) === 83n) && al_truthy(xatEndswith(rpl, "\n0\n")))
          ? null
          : ("SecNet replayed handshake got a reply / was accepted: " + xatTrunc(rpl, 120n))
      ),
      (al_equal(chal1, chal2) ? "SecNet listener reused its challenge nonce" : null),
      (
        ((al_len(dial) === 83n) && al_truthy(xatEndswith(dial, "\n0\n")))
          ? null
          : ("SecNet garbage-MAC dialer got more than the challenge: " + xatTrunc(dial, 120n))
      ),
      ((head(rwrong) === 0n) ? "SecNet node-connect with the wrong cookie succeeded" : null),
      (
        (head(rwrong2) === 0n)
          ? "SecNet node-connect to a listener holding another cookie succeeded"
          : null
      ),
      (
        al_truthy(xatContains(nth(2n, rwrong2), "authentication"))
          ? null
          : ("SecNet wrong-listener-cookie error text: " + xatTrunc(nth(2n, rwrong2), 160n))
      ),
      w5Ok,
      (
        (w6 === null)
          ? "SecNet wrong-cookie listener never finished"
          : (() => {
            const res = head(tail(w6));
            if (((head(res) === 0n) && al_equal(xatTrim(head(tail(res))), "nil"))) {
              return null;
            } else {
              return ("SecNet listener with a different cookie delivered/failed: " + xatTrunc(head(tail(res)), 160n) + xatTrunc(nth(2n, res), 160n));
            }
          })()
      ),
      (
        (c1 === null)
          ? "SecNet silent-listener connector result missing"
          : (() => {
            const rc = head(head(tail(c1)));
            const ms = nth(2n, head(tail(c1)));
            if ((rc === 0n)) {
              return "SecNet node-connect to a silent listener did not fail";
            } else if (((ms < 3500n) || (ms > 7800n))) {
              return ("SecNet connector handshake timeout not ~5 s: " + al_str(ms) + " ms");
            } else {
              return null;
            }
          })()
      ),
      ((f1 === null) ? "SecNet silent fake listener result missing" : (al_equal(head(tail(head(tail(f1)))), "") ? null : "SecNet connector sent bytes to a listener that never spoke (cookie/data leak)"))
    ]
  );
}

/** Orchestrate fake peers and real listeners to verify the mutual HMAC-SHA256 TCP handshake end to end. */
/** @caps (!io !exec !actors) */
export function xatSecNetHs(comp: unknown, bin: unknown, td: unknown): unknown {
  const base = al_wrap((12000n + al_mod((sysTimeNs() >> 7n), 6900n)));
  const pf0 = base;
  const pf1 = al_wrap((base + 1n));
  const p5 = al_wrap((base + 2n));
  const p6 = al_wrap((base + 3n));
  const ckb = ("sec-hs-cookie-" + al_str(sysTimeNs()) + "-");
  const ck = (ckb + "A");
  const ckw = (ckb + "W");
  const me = self();
  const e0 = xatSecNetMkFake(comp, td, "sec_fake0", pf0, 0n);
  const e1 = xatSecNetMkFake(comp, td, "sec_fake1", pf1, 1n);
  if ((!(e0 === null))) {
    return e0;
  } else if ((!(e1 === null))) {
    return e1;
  } else {
    const _f0 = spawn(xatSecNetSrvWorker, [me, sym("f0"), [xatPathJoin(td, "sec_fake0")]]);
    const _f1 = spawn(xatSecNetSrvWorker, [me, sym("f1"), [xatPathJoin(td, "sec_fake1")]]);
    const _w5 = spawn(
      xatSecNetSrvWorker,
      [
        me,
        sym("w5"),
        xatSecNetArgv(ck, null, bin, ["--call", "sec-net-srv", "--args", ("(" + al_str(p5) + " 20000)")])
      ]
    );
    const _w6 = spawn(
      xatSecNetSrvWorker,
      [
        me,
        sym("w6"),
        xatSecNetArgv(ckw, null, bin, ["--call", "sec-net-srv", "--args", ("(" + al_str(p6) + " 6000)")])
      ]
    );
    const keys = [
      ("0100007F:" + xatSecNetHex4(pf0) + " 00000000:0000 0A"),
      ("0100007F:" + xatSecNetHex4(pf1) + " 00000000:0000 0A"),
      ("0100007F:" + xatSecNetHex4(p5) + " 00000000:0000 0A"),
      ("0100007F:" + xatSecNetHex4(p6) + " 00000000:0000 0A")
    ];
    const tcp = xatSecNetWaitListen(keys, 80n);
    if ((tcp === null)) {
      return "SecNet handshake test listeners did not come up";
    } else {
      const _c1 = spawn(xatSecNetTimedClient, [bin, ck, "silent", pf1, me, sym("c1")]);
      const r0 = xatSecNetClient(bin, ck, "to-fake", pf0);
      const accf = xatSecNetCollect([sym("f0")], null);
      const cap = (() => {
        const e = assoc(sym("f0"), accf);
        if ((e === null)) {
          return "";
        } else {
          return head(tail(head(tail(e))));
        }
      })();
      const rpl = xatSecNetChat(p5, (cap + xatSecNetFrame()));
      const dial = xatSecNetChat(p5, (xatSecKatRep("Z", 64n) + xatSecNetFrame()));
      const chal1 = al_sub(rpl, 0n, ((al_len(rpl) < 80n) ? al_len(rpl) : 80n));
      const chal2 = al_sub(dial, 0n, ((al_len(dial) < 80n) ? al_len(dial) : 80n));
      const rwrong = xatSecNetClient(bin, (ckb + "B"), "bad-cookie", p5);
      const rwrong2 = xatSecNetClient(bin, ck, "to-wrong-listener", p6);
      const _g = xatSecNetClient(bin, ck, "good", p5);
      const acc = xatSecNetCollect([sym("w5"), sym("w6"), sym("f1"), sym("c1")], accf);
      return xatSecNetHsChecks(acc, ck, chal1, chal2, cap, r0, rpl, dial, rwrong, rwrong2, xatSecNetSrvOk(acc, sym("w5")));
    }
  }
}

/** Find a top-level `(def name ...)` form by symbol in a parsed example file. */
export function xatP5FindDef(forms: unknown, name: unknown): unknown {
  if ((forms === null)) {
    return null;
  } else {
    const form = head(forms);
    if ((pairp(form) && al_eq(head(form), sym("def")) && al_eq(head(tail(form)), name))) {
      return form;
    } else {
      return xatP5FindDef(tail(forms), name);
    }
  }
}

/**
 * The callback's connection and send must both be inside xa-try, with the
 * continuation outside it so service resumes after either operation fails.
 */
/** @caps !fs-ro */
export function xatCheckP5JitCallback(dir: unknown): unknown {
  const example = xatPathJoin(dir, "../examples/remote_jit_tcp.aln");
  const server = xatP5FindDef(parseLisp(readFile(example)), sym("srv-loop"));
  const dispatch = nth(4n, server);
  const request = nth(2n, dispatch);
  const body = nth(3n, request);
  if ((al_eq(head(dispatch), sym("recv-match")) &&
    al_eq(head(head(request)), sym("jitreq")) &&
    al_eq(head(body), sym("let*")) &&
    al_equal(nth(2n, body), [
      sym("xa-try"),
      [
        sym("lambda"),
        null,
        [sym("node-connect"), 2n, "127.0.0.1", sym("reply-port")],
        [
          sym("send"),
          sym("reply-pid"),
          [sym("jitresp"), [sym("quote"), sym("remote-jit-ok")], [sym("self")], sym("jit-ans")]
        ]
      ]
    ]) &&
    al_equal(nth(3n, body), [sym("srv-loop")]))) {
    return null;
  } else {
    return "Phase5 remote JIT must catch callback failures and resume receiving";
  }
}

/** Phase 5: run dialect, pure rejects, tooling, actors/TCP, remote-JIT callback check, and SecNet/KAT suites. */
/** @caps (!io !fs !exec !actors) */
export function xatRunPhase5(cfg: unknown, td: unknown): unknown {
  const t0 = sysTimeNs();
  const comp = (cfg.get("compiler") ?? null);
  const evalBin = (cfg.get("eval") ?? null);
  return al_or(
    xatFirstErr(
      [
        xatRunPhase5Dialect(comp, evalBin, td),
        xatCheckPureRejects(comp, td, [
          ["defvar", "(defvar *g* 1)\n(defun f () *g*)\n", "Pure error"],
          ["global-setq", "(defun f () (setq *x* 2))\n", "Pure error"],
          ["captured-setq", "(defun f (n) (let ((x n)) (lambda (d) (setq x (+ x d)) x)))\n", "Pure error"],
          ["while", "(defun f () (while t 1))\n", "Pure error"],
          ["bang-pure", "(defun f (x) !pure x)\n", "Capability error"]
        ]),
        xatRunPhase5Tools(comp, td),
        xatRunPhase5ActorsTcp(comp, evalBin, td),
        xatCheckP5JitCallback((cfg.get("dir") ?? null)),
        xatSecNetRun(comp, evalBin, td)
      ]
    ),
    () => xatPass(
      t0,
      "Phase 5",
      ("Pass-5 pure-by-default dialect (vec/values/fx/case/HAMT/bytes), 5 legacy rejects, " + "--shake/--profile/xa-jit-call/--compile-daemon, " + "actors+5k ring+1MiB zero-copy eq=(t t t), 2-proc TCP remote JIT OK, " + "TCP transport loopback + mutual HMAC-SHA256 handshake (no cookie on the wire, replay/fake-peer rejected) + SHA-256/HMAC KATs OK")
    )
  );
}

/** Verify Pass-6 OS and binary builtins (`sys-argv`, `sys-mkdir/stat/readdir/rename/unlink`, `sys-time-ns`, `sys-wall-seconds`, `sys-exec`, `bytes-u32/u64-at`). */
/** @caps (!io !fs !exec) */
export function xatVerifyOsBuiltins(td: unknown): unknown {
  const av = sysArgv();
  const t1 = sysTimeNs();
  const w1 = sysWallSeconds();
  const sub = xatPathJoin(td, "os_sub");
  const f1 = xatPathJoin(sub, "f1.txt");
  const f2 = xatPathJoin(sub, "f2.txt");
  if (((pairp(av) === null) || (stringp(head(av)) === null))) {
    return "Phase6 sys-argv invalid";
  } else if ((sysMkdir(sub) === null)) {
    return "Phase6 sys-mkdir failed";
  } else {
    const stD = sysStat(sub);
    if (((stD === null) || (nth(3n, stD) === null))) {
      return "Phase6 sys-stat dir failed";
    } else {
      writeFile(f1, "hello-p6!");
      const stF = sysStat(f1);
      const rd = sysReaddir(sub);
      if (((stF === null) ||
        (!(head(stF) === 9n)) ||
        (head(tail(stF)) <= 0n) ||
        (!(nth(3n, stF) === null)))) {
        return "Phase6 sys-stat file failed";
      } else if (((!(al_equal(xatListLen(rd), 1n))) || (!(al_equal(head(rd), "f1.txt"))))) {
        return ("Phase6 sys-readdir mismatch: " + formatSexp(rd));
      } else if ((sysRename(f1, f2) === null)) {
        return "Phase6 sys-rename failed";
      } else if (((!(sysStat(f1) === null)) || (sysStat(f2) === null))) {
        return "Phase6 sys-rename post-stat failed";
      } else if ((sysUnlink(f2) === null)) {
        return "Phase6 sys-unlink failed";
      } else if ((!(sysStat(f2) === null))) {
        return "Phase6 sys-unlink post-stat failed";
      } else {
        const t2 = sysTimeNs();
        const w2 = sysWallSeconds();
        const exOk = sysExec(["cat"], "pipe-ok-42");
        const exFl = sysExec(["false"], "");
        const raw = bytesConcat([bytesU32(305419896n), bytesU64(1147797409030816545n), bytesU64(18446744073709551615n)]);
        const u32v = bytesU32At(raw, 0n);
        const u64a = bytesU64At(raw, 4n);
        const u64b = bytesU64At(raw, 12n);
        if ((!(numberp(t1) && (t1 > 0n) && (t2 >= t1)))) {
          return "Phase6 sys-time-ns non-monotonic";
        } else if ((!(numberp(w1) && (w1 > 1700000000n) && (w2 >= w1) && ((w2 - w1) <= 60n)))) {
          return "Phase6 sys-wall-seconds invalid";
        } else if ((!((head(exOk) === 0n) && al_equal(head(tail(exOk)), "pipe-ok-42") && al_equal(nth(2n, exOk), "")))) {
          return "Phase6 sys-exec cat mismatch";
        } else if ((!(head(exFl) === 1n))) {
          return "Phase6 sys-exec false expected rc=1";
        } else if ((!((u32v === 305419896n) && (u64a === 1147797409030816545n) && (u64b === 18446744073709551615n)))) {
          return "Phase6 bytes-u32-at / bytes-u64-at mismatch";
        } else {
          return null;
        }
      }
    }
  }
}

/**
 * Forward each `[SKIP]` line a child self-test printed to the phase's skips.log under tool tag "=" (printed verbatim),
 * so a skipped child check makes the phase PASS-WITH-SKIPS instead of vanishing behind its PASS.
 */
/** @caps (!io !fs) */
export function xatForwardChildSkips(lines: unknown, td: unknown): unknown {
  if ((lines === null)) {
    return null;
  } else {
    const ln = xatTrim(head(lines));
    const sk = xatTdOf(td);
    if ((al_truthy(xatStartswith(ln, "[SKIP] ")) && (!(al_equal(sk, ""))))) {
      print(("  " + ln));
      appendFile((sk + "/skips.log"), ("=|" + al_sub(ln, 7n, al_len(ln)) + "\n"));
    }
    return xatForwardChildSkips(tail(lines), td);
  }
}

/** Run `alien-eval --self-test` when the evaluator binary is present; a missing binary is logged as a skip. */
/** @caps (!io !fs !fs-ro !exec) */
export function xatVerifyEvalBin(evalBin: unknown, td: unknown): unknown {
  if ((al_equal(evalBin, "") || (xatStatExists(evalBin) === null))) {
    xatSkip("alien-eval", "Phase 6 alien-eval --self-test", td);
    return [null, "eval:skip"];
  } else {
    const [ok, out, err] = xatExecCheck([evalBin, "--self-test"], "", "Phase6 eval --self-test");
    if (al_truthy(ok)) {
      return [null, "eval:PASS"];
    } else {
      return [out, "eval:FAIL"];
    }
  }
}

/**
 * Run `alien-link --self-test` (with this phase's compiler, its [SKIP] lines forwarded) plus cold, warm, and 1-file-edit
 * incremental XAO link verification; a missing linker binary is logged as a skip.
 */
/** @caps (!io !fs !exec) */
export function xatVerifyLinkerBin(linkerBin: unknown, comp: unknown, td: unknown): unknown {
  if ((al_equal(linkerBin, "") || (xatStatExists(linkerBin) === null))) {
    xatSkip("alien-link", "Phase 6 alien-link --self-test and XAO links", td);
    return [null, "linker:skip"];
  } else {
    const [ok0, out0, err0] = xatExecCheck([linkerBin, "--self-test", "--compiler", comp], "", "Phase6 linker --self-test");
    if ((ok0 === null)) {
      return [out0, "linker:FAIL"];
    } else {
      const _sk = xatForwardChildSkips(xatSplitLinesLoop(out0, 0n, al_len(out0), null), td);
      const xa = xatPutFile(
        td,
        "xao_a.aln",
        "(defun bias () 10)\n(defun-local h (x) (fx+ x 1))\n(defun fa (x) (fx+ (h x) (bias)))\n"
      );
      const xb = xatPutFile(td, "xao_b.aln", "(defun-local h (x) (fx* x 2))\n(defun fb (x) (fx+ (fa x) (h x)))\n");
      const xm = xatPutFile(td, "xao.manifest", (xa + "\n" + xb + "\n"));
      const xc = xatPathJoin(td, "xao_cache");
      const xe = xatPathJoin(td, "xao_linked_elf");
      const [ok1, out1, err1] = xatExecCheck(
  [
    linkerBin,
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
);
      if ((ok1 === null)) {
        return [out1, "linker:FAIL"];
      } else {
        const [okr1, outr1, errr1] = xatExecCheck([xe, "--call", "fb", "--args", "(5)"], "", "Phase6 linker run1");
        if (((okr1 === null) || (!(al_equal(xatTrim(outr1), "26"))))) {
          return [("Phase6 linker run1 expected 26 got " + outr1), "linker:FAIL"];
        } else {
          const [ok2, out2, err2] = xatExecCheck(
  [
    linkerBin,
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
);
          if ((ok2 === null)) {
            return [out2, "linker:FAIL"];
          } else {
            writeFile(xb, "(defun-local h (x) (fx* x 3))\n(defun fb (x) (fx+ (fa x) (h x)))\n");
            const [ok3, out3, err3] = xatExecCheck(
  [
    linkerBin,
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
);
            if ((ok3 === null)) {
              return [out3, "linker:FAIL"];
            } else {
              const [okr2, outr2, errr2] = xatExecCheck([xe, "--call", "fb", "--args", "(5)"], "", "Phase6 linker run2");
              if (((okr2 === null) || (!(al_equal(xatTrim(outr2), "31"))))) {
                return [("Phase6 linker run2 expected 31 got " + outr2), "linker:FAIL"];
              } else {
                return [null, "linker:PASS"];
              }
            }
          }
        }
      }
    }
  }
}

/**
 * Cross-module interface regression (structs, ADTs + match, uniqueness, static types, cache exactness)
 * Replace the first occurrence of a substring in a string to synthesize incremental source edits.
 */
export function xatReplaceFirst(s: unknown, old: unknown, new_: unknown): unknown {
  const i = stringFind(s, old, 0n);
  if ((i < 0n)) {
    return s;
  } else {
    return (al_sub(s, 0n, i) + new_ + al_sub(s, al_wrap((i + al_len(old))), al_len(s)));
  }
}

/** Construct the `alien-link --json` argument vector for cross-module XAO regression tests. */
export function xatXmLinkArgv(linker: unknown, comp: unknown, man: unknown, elf: unknown, cache: unknown): unknown {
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
  ];
}

/** Link must succeed and report exactly `want-umiss` user-object recompiles; returns nil or an error string */
/** @caps !exec */
export function xatXmLink(linker: unknown, comp: unknown, man: unknown, elf: unknown, cache: unknown, wantUmiss: unknown, label: unknown): unknown {
  return xatBindOk(
    ok(out, err),
    xatExecCheck(xatXmLinkArgv(linker, comp, man, elf, cache), "", label),
    ((al_truthy(wantUmiss) &&
      (!(al_truthy(xatContains(out, ("\"user_misses\": " + al_str(wantUmiss) + ",")))))) ? (label + " expected user_misses=" + al_str(wantUmiss) + " got: " + xatTrunc(out, 400n)) : null)
  );
}

/** Execute a cross-module linked binary's 0-arg entry function and assert exact trimmed output. */
/** @caps !exec */
export function xatXmRun(elf: unknown, fn: unknown, want: unknown, label: unknown): unknown {
  const [ok, out, err] = xatExecCheck([elf, "--call", fn, "--args", "()"], "", label);
  if (((ok === null) || (!(al_equal(xatTrim(out), want))))) {
    return (label + " expected " + want + " got " + xatTrunc(out, 160n));
  } else {
    return null;
  }
}

/** Assert that `alien-link` fails with expected error tokens on an invalid cross-module build. */
/** @caps !exec */
export function xatXmReject(linker: unknown, comp: unknown, man: unknown, elf: unknown, cache: unknown, toks: unknown, label: unknown): unknown {
  return xatExpectFailTokens(xatXmLinkArgv(linker, comp, man, elf, cache), toks, label);
}

/** Return cross-module base unit A defining structs, generic `Box`/`Opt`, ADT `E`, unique `mut`, and typed `fa`. */
export function xatXmA0(): unknown {
  return stringJoin(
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
  );
}

/** Return cross-module consumer unit B exercising A's structs, ADTs, match, predicates, uniqueness, and generics. */
export function xatXmB(): unknown {
  return stringJoin(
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
  );
}

/** Verify cross-module XAO linking: structs/ADTs/generics/uniqueness, body-edit caching, interface invalidation, and cross-module type/uniqueness rejects. */
/** @caps (!fs !exec) */
export function xatVerifyLinkerXmod(linkerBin: unknown, comp: unknown, td: unknown): unknown {
  if ((al_equal(linkerBin, "") || (xatStatExists(linkerBin) === null))) {
    return null;
  } else {
    const xa = xatPathJoin(td, "xm_a.aln");
    const xn = xatPathJoin(td, "xm_n.aln");
    const xm = xatPathJoin(td, "xm.manifest");
    const xc = xatPathJoin(td, "xao_cache");
    const xe = xatPathJoin(td, "xm_elf");
    const a0 = xatXmA0();
    const xb = xatPutFile(td, "xm_b.aln", xatXmB());
    const xd = xatPutFile(td, "xm_d.aln", "(def dd () 5)\n");
    const xmn = xatPutFile(td, "xm_n.manifest", (xa + "\n" + xn + "\n"));
    writeFile(xa, a0);
    writeFile(xm, (xa + "\n" + xb + "\n" + xd + "\n"));
    return al_or(
      xatXmLink(linkerBin, comp, xm, xe, xc, null, "Phase6 xmod cold"),
      () => al_or(
        xatXmRun(xe, "tb", "110", "Phase6 xmod struct/ADT/match"),
        () => al_or(
          xatXmRun(xe, "tp", "1", "Phase6 xmod predicates"),
          () => al_or(
            xatXmRun(xe, "t2", "99", "Phase6 xmod unique call"),
            () => al_or(
              xatXmRun(xe, "tg", "15", "Phase6 xmod generic struct/data"),
              () => al_or(
                xatXmRun(xe, "tqq", "9", "Phase6 xmod typed struct param"),
                () => (() => {
                  writeFile(xa, (a0 + ";; body-only edit\n(def fz () 3)\n"));
                  return al_or(
                    xatXmLink(linkerBin, comp, xm, xe, xc, 1n, "Phase6 xmod 1-edit (body)"),
                    () => al_or(
                      xatXmRun(xe, "tb", "110", "Phase6 xmod after body edit"),
                      () => (() => {
                        writeFile(
                          xa,
                          xatReplaceFirst(a0, "(struct P (x any) (y any))", "(struct P (x any) (y any) (z any))")
                        );
                        return al_or(
                          xatXmReject(linkerBin, comp, xm, xe, xc, ["make-p"], "Phase6 xmod interface edit reaches B"),
                          () => (() => {
                            writeFile(xa, a0);
                            return al_or(
                              xatXmLink(linkerBin, comp, xm, xe, xc, 0n, "Phase6 xmod revert reuses objects"),
                              () => al_or(
                                xatXmRun(xe, "tb", "110", "Phase6 xmod after revert"),
                                () => (() => {
                                  writeFile(xn, "(def t1 () (let ((s (vec 1 2 3))) (list (mut s) s)))\n");
                                  return al_or(
                                    xatXmReject(linkerBin, comp, xmn, xe, xc, ["Uniqueness error"], "Phase6 xmod uniqueness (shared vec)"),
                                    () => (() => {
                                      writeFile(xn, "(def t5 () (let ((f mut)) 1))\n");
                                      return al_or(
                                        xatXmReject(linkerBin, comp, xmn, xe, xc, ["first-class"], "Phase6 xmod uniqueness (first-class)"),
                                        () => (() => {
                                          writeFile(xn, "(def t6 () (fa \"str\"))\n");
                                          return al_or(
                                            xatXmReject(linkerBin, comp, xmn, xe, xc, ["Type error"], "Phase6 xmod static type error"),
                                            () => (() => {
                                              writeFile(xa, xatReplaceFirst(a0, "(def mut ((v !vec)) -> !vec", "(def mut ((v vec)) -> vec"));
                                              writeFile(xn, "(def t1 () (let ((s (vec 1 2 3))) (list (mut s) s)))\n");
                                              return xatXmLink(linkerBin, comp, xmn, xe, xc, null, "Phase6 xmod unique->plain signature change");
                                            })()
                                          );
                                        })()
                                      );
                                    })()
                                  );
                                })()
                              )
                            );
                          })()
                        );
                      })()
                    )
                  );
                })()
              )
            )
          )
        )
      )
    );
  }
}

/** Verify the standalone `alien` CLI compiles and runs a program; a missing CLI binary is logged as a skip. */
/** @caps (!io !fs !exec) */
export function xatVerifyCliBin(cliBin: unknown, comp: unknown, td: unknown): unknown {
  if ((al_equal(cliBin, "") || (xatStatExists(cliBin) === null))) {
    xatSkip("alien", "Phase 6 alien CLI ELF run", td);
    return [null, "cli:skip"];
  } else {
    const src = xatPutFile(
      td,
      "cli_demo.aln",
      ("(defun sq-sum (n acc) (if (<= n 0) acc (sq-sum (- n 1) (+ acc (* n n)))))\n" + "(def wall-clo () -> i64 (!io !dyn) (let* ((f sys-wall-seconds) (w (funcall f))) (if (fx> w 1700000000) 1 0)))\n")
    );
    const [ok1, out1, err1] = xatExecCheck(
  [cliBin, "--native-compiler", comp, "--file", src, "--run", "sq-sum", "--args", "(100 0)"],
  "",
  "Phase6 cli ELF"
);
    if (((ok1 === null) || (!(al_equal(xatLastNonemptyLine(out1), "338350"))))) {
      return [("Phase6 cli ELF mismatch: " + out1), "cli:FAIL"];
    } else {
      const [ok2, out2, err2] = xatExecCheck(
  [cliBin, "--native-compiler", comp, "--file", src, "--run", "wall-clo"],
  "",
  "Phase6 cli wall-clo ELF"
);
      if (((ok2 === null) || (!(al_equal(xatLastNonemptyLine(out2), "1"))))) {
        return [("Phase6 cli wall-clo mismatch: " + out2), "cli:FAIL"];
      } else {
        return [null, "cli:PASS"];
      }
    }
  }
}

/** Phase 6: verify Pass-6 OS/binary builtins, `alien-eval`, `alien-link` (+ cross-module), and `alien` CLI integration. */
/** @caps (!io !fs !exec) */
export function xatRunPhase6(cfg: unknown, td: unknown): unknown {
  const t0 = sysTimeNs();
  const comp = (cfg.get("compiler") ?? null);
  return al_or(
    xatVerifyOsBuiltins(td),
    () => xatBindErr(
      eEv(sEv),
      xatVerifyEvalBin((cfg.get("eval") ?? null), td),
      xatBindErr(
        eLk(sLk),
        xatVerifyLinkerBin((cfg.get("linker") ?? null), comp, td),
        xatBindErr(
          eCl(sCl),
          xatVerifyCliBin((cfg.get("cli") ?? null), comp, td),
          al_or(
            xatVerifyLinkerXmod((cfg.get("linker") ?? null), comp, td),
            () => xatPass(
              t0,
              "Phase 6",
              ("10/10 Pass-6 OS/binary builtins OK, " + sEv + ", " + sLk + "+xmod, " + sCl)
            )
          )
        )
      )
    )
  );
}

/** First half of the Phase 7 fixture string list: structs, repeat helpers, SSE2 scanners, slice+GC and HAMT. */
// local
function xatP7V2SrcA(): unknown {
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
  ];
}

/** Second half of the Phase 7 fixture string list: f64, match, pvec, pmap and 8-actor sys-exec probes. */
// local
function xatP7V2SrcB(): unknown {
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
  ];
}

/** Return the Phase 7 Wave 1-3 fixture testing SSE2 scanners, slices+GC, HAMT, f64, `defstruct`+`match`, 32-way `pvec`, `pmap`, and 8-actor `sys-exec`. */
export function xatP7V2Src(): unknown {
  return stringJoin(append(xatP7V2SrcA(), xatP7V2SrcB()), "\n");
}

/** Verify every Phase 7 feature call matches expected output under both normal heap and 64KB GC. */
/** @caps !exec */
export function xatCheckP7Calls(bp: unknown, calls: unknown): unknown {
  if ((calls === null)) {
    return null;
  } else {
    const c = head(calls);
    const fn = head(c);
    const exp = head(tail(c));
    const [ok1, out1, err1] = xatExecCheck([bp, "--call", fn], "", ("P7 AOT " + fn));
    if (((ok1 === null) || (!(al_equal(xatTrim(out1), exp))))) {
      return ("Phase7 AOT " + fn + " mismatch:\n  GOT=" + xatTrim(out1) + "\n  EXP=" + exp);
    } else {
      const [ok2, out2, err2] = xatExecCheck([bp, "--gc-size", "65536", "--call", fn], "", ("P7 GC64K " + fn));
      if (((ok2 === null) || (!(al_equal(xatTrim(out2), exp))))) {
        return ("Phase7 GC64K " + fn + " mismatch:\n  GOT=" + xatTrim(out2) + "\n  EXP=" + exp);
      } else {
        return xatCheckP7Calls(bp, tail(calls));
      }
    }
  }
}

/** Phase 7: compile and verify all Wave 1-3 Alien v2 runtime capabilities, static/objdump checks, and slice GC survival. */
/** @caps (!io !fs !exec) */
export function xatRunPhase7(cfg: unknown, td: unknown): unknown {
  const t0 = sysTimeNs();
  const comp = (cfg.get("compiler") ?? null);
  const lp = xatPutFile(td, "p7_v2.aln", xatP7V2Src());
  const bp = xatPathJoin(td, "p7_v2_elf");
  return al_or(
    xatCompileElf(comp, "xa-compile-air-m4b-elf-packed", lp, bp, "Phase7 v2"),
    () => al_or(
      xatFirstErr([xatCheckLddStatic(bp, "Phase7 ELF64"), xatCheckObjdumpElf(bp, "Phase7 ELF64")]),
      () => (() => {
        const expSse = "(4 4 6 70 70 70 11 5 0 5 72 72 72 4 -1 -1 65 65 -1 -1 123456789012345 -42 -1 -9223372036854775808)";
        const expSl = "(t nil nil 0 14 9 3 70 122 122 70 \"\" \"F\" \"Bar\" t t t t t nil nil t)";
        const expHm = "(500 41541750 250 nil nil 249001 500 10000 t t nil 2 77 20 0 3 1 99 3 t)";
        const expF64 = "(t nil nil \"42.0\" \"-3.25\" 3 -3 \"3.75\" \"6.5\" \"10.0\" \"2.25\" \"1.5\" t nil t nil t nil t 0 3 \"1.5\" \"-3.0\" \"-2.0\")";
        const expSm = "(t nil 10 20 99 20 30 610 15 wild-hit 55 100000)";
        const expPv = "(t nil nil 0 1500 1500 0 31 32 500 1023 1024 1055 1056 1499 1499 0 999999 1499 999999 888888)";
        const expPm = "((1 4 9 16 25 36 49 64 81 100 121 144 169 196 225 256) ((11 12 13 14) (15 16 17 18) (19 20 21 22) (23 24 25 26)) nil (42))";
        const expEx = "(t 8)";
        return al_or(
          xatCheckP7Calls(bp, [
            ["p7-sse", expSse],
            ["p7-slice", expSl],
            ["p7-hamt", expHm],
            ["p7-f64", expF64],
            ["p7-struct-match", expSm],
            ["p7-pvec", expPv],
            ["p7-pmap", expPm],
            ["p7-exec-actors", expEx]
          ]),
          () => (() => {
            const [okG, outG, errG] = xatExecCheck(
            [bp, "--gc-size", "65536", "--gc-stats", "--call", "p7-slice"],
            "",
            "Phase7 slice GC stats"
          );
            if (((okG === null) || (!(al_equal(xatTrim(outG), expSl))))) {
              return ("Phase7 slice GC64K stats mismatch: " + outG);
            } else {
              const gcN = xatExtractIntAfter(errG, "GC_COLLECTIONS=");
              if ((gcN < 3n)) {
                return ("Phase7 slice expected >=3 GCs, got " + al_str(gcN));
              } else {
                return xatPass(
                  t0,
                  "Phase 7",
                  ("Wave 1-3 pure-by-default + " + xatObjdumpNote() + ": SSE2, slice+GC(" + al_str(gcN) + "), " + "HAMT(eq-noop/merge), f64+vec, defstruct+match(100k TCO), " + "pvec(1500), pmap(pool+nested), 8-actor sys-exec OK")
                );
              }
            }
          })()
        );
      })()
    )
  );
}

/** Return the Phase 8 -O2 differential fixture exercising leaf TCO, escape slices, FBIP spine reuse, `mv-let`, 6-arg TCO, cons batching, and peel inlining. */
export function xatP8O2Src(): unknown {
  return stringJoin(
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
  );
}

/** Verify `alien -O2` produces a binary whose output matches the Phase 8 differential baseline. */
/** @caps (!fs-ro !exec) */
export function xatVerifyCliO2(cliBin: unknown, comp: unknown, lp: unknown, bpCli: unknown, expOut: unknown): unknown {
  if ((al_equal(cliBin, "") || (xatStatExists(cliBin) === null))) {
    return [null, "cli-o2:skip"];
  } else {
    const [ok1, out1, err1] = xatExecCheck(
  [cliBin, "--native-compiler", comp, "--file", lp, "-O2", "--out-elf", bpCli],
  "",
  "Phase8 cli -O2 build"
);
    if ((ok1 === null)) {
      return [("Phase8 cli -O2 build failed: " + out1), "cli-o2:FAIL"];
    } else {
      const [ok2, out2, err2] = xatExecCheck([bpCli, "--call", "o2-run-all"], "", "Phase8 cli -O2 run");
      if (((ok2 === null) || (!(al_equal(xatTrim(out2), expOut))))) {
        return [("Phase8 cli -O2 parity mismatch:\n  GOT=" + xatTrim(out2) + "\n  EXP=" + expOut), "cli-o2:FAIL"];
      } else {
        return [null, "cli-o2:PASS"];
      }
    }
  }
}

/** Phase 8: compile the -O2 suite at -O1 and -O2 and verify exact `-O1 == -O2 == GC64K == cli -O2` parity plus objdump. */
/** @caps (!io !fs !exec) */
export function xatRunPhase8(cfg: unknown, td: unknown): unknown {
  const t0 = sysTimeNs();
  const comp = (cfg.get("compiler") ?? null);
  const cliBin = (cfg.get("cli") ?? null);
  const lp = xatPutFile(td, "p8_o2.aln", xatP8O2Src());
  const bp1 = xatPathJoin(td, "p8_o1_elf");
  const bp2 = xatPathJoin(td, "p8_o2_elf");
  const bpCli = xatPathJoin(td, "p8_cli_o2_elf");
  const ce1 = xatCompileElf(comp, "xa-compile-air-m4b-elf-packed", lp, bp1, "Phase8 -O1");
  const ce2 = xatCompileElf(comp, "xa-compile-air-m4b-elf-o2", lp, bp2, "Phase8 -O2");
  return al_or(
    xatFirstErr([ce1, ce2]),
    () => al_or(
      xatFirstErr([xatCheckLddStatic(bp2, "Phase8 -O2 ELF64"), xatCheckObjdumpElf(bp2, "Phase8 -O2 ELF64")]),
      () => xatBindOk(
        ok1(out1, err1),
        xatExecCheck([bp1, "--call", "o2-run-all"], "", "Phase8 -O1 run"),
        xatBindOk(
          ok2(out2, err2),
          xatExecCheck([bp2, "--call", "o2-run-all"], "", "Phase8 -O2 run"),
          (() => {
            const s1 = xatTrim(out1);
            const s2 = xatTrim(out2);
            if ((!(al_equal(s1, s2)))) {
              return ("Phase8 -O1 vs -O2 parity mismatch:\n  O1=" + s1 + "\n  O2=" + s2);
            } else {
              const [ok1g, out1g, err1g] = xatExecCheck([bp1, "--gc-size", "65536", "--call", "o2-run-all"], "", "Phase8 -O1 GC64K");
              if (((ok1g === null) || (!(al_equal(xatTrim(out1g), s1))))) {
                return ("Phase8 -O1 GC64K mismatch: " + out1g);
              } else {
                const [ok2g, out2g, err2g] = xatExecCheck(
            [bp2, "--gc-size", "65536", "--gc-stats", "--call", "o2-run-all"],
            "",
            "Phase8 -O2 GC64K"
          );
                if (((ok2g === null) || (!(al_equal(xatTrim(out2g), s1))))) {
                  return ("Phase8 -O2 GC64K mismatch: " + out2g);
                } else {
                  return xatBindErr(
                    eCli(sCli),
                    xatVerifyCliO2(cliBin, comp, lp, bpCli, s1),
                    (() => {
                      const gcN = xatExtractIntAfter(err2g, "GC_COLLECTIONS=");
                      const ms = xatMsSince(t0);
                      print(("  [PASS] Phase 8 (" + al_str(ms) + " ms): " + "-O1 == -O2 exact parity + " + xatObjdumpNote() + " + GC64K(" + al_str(gcN) + "): " + "leaf-TCO, escape-slice, FBIP(5000+nil-guard), mv3, tco6, cons2, peel-inline, " + sCli));
                      return null;
                    })()
                  );
                }
              }
            }
          })()
        )
      )
    )
  );
}

/** Return the Phase 9 gradual-typing fixture exercising typed structs, unboxed f64 ops, polymorphic `len`/`at`/`put`/`str`/`sym`/`int`, and dynamic ops. */
export function xatP9TypesSrc(): unknown {
  return stringJoin(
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
  );
}

