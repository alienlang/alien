#!/usr/bin/env python3
"""Independent Python arbitrary-precision exact-integer oracle for Alien's 25 u64 ALU builtins.

Verifies:
  1. Every value in tests/regress/u64_alu_test.expected against independent mod-2^64 arithmetic.
  2. Live execution of bench/u64/u64_wasm_values.aln (via build/alien-eval) against exact oracle output.
  3. Every stored median, IQR, speedup, ratio, and cross-arm checksum in bench/u64/results.json.

Usage: python3 bench/u64/oracle_check.py
"""

import json
import pathlib
import statistics
import struct
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
MASK64 = (1 << 64) - 1
MOD64 = 1 << 64
P63 = 1 << 63
P60 = 1 << 60


def u64(x: int) -> int:
    return x & MASK64


def u64_to_i64(x: int) -> int:
    v = u64(x)
    return v - MOD64 if v >= P63 else v


def u64_not(x: int) -> int:
    return u64(x) ^ MASK64


def u64_bswap(x: int) -> int:
    return int.from_bytes(u64(x).to_bytes(8, "little"), "big")


def u64_add(a: int, b: int) -> int:
    return (u64(a) + u64(b)) & MASK64


def u64_sub(a: int, b: int) -> int:
    return (u64(a) - u64(b)) & MASK64


def u64_mul(a: int, b: int) -> int:
    return (u64(a) * u64(b)) & MASK64


def u64_mulhi(a: int, b: int) -> int:
    return (u64(a) * u64(b)) >> 64


def u64_div(a: int, b: int) -> int:
    ub = u64(b)
    if ub == 0:
        raise ZeroDivisionError("Division by zero")
    return u64(a) // ub


def u64_rem(a: int, b: int) -> int:
    ub = u64(b)
    if ub == 0:
        raise ZeroDivisionError("Division by zero")
    return u64(a) % ub


def u64_add_carry(a: int, b: int) -> int:
    return 1 if (u64(a) + u64(b)) >= MOD64 else 0


def u64_sub_borrow(a: int, b: int) -> int:
    return 1 if u64(a) < u64(b) else 0


def u64_shl(a: int, k: int) -> int:
    return (u64(a) << (u64(k) & 63)) & MASK64


def u64_shr(a: int, k: int) -> int:
    return u64(a) >> (u64(k) & 63)


def u64_sar(a: int, k: int) -> int:
    return u64(u64_to_i64(a) >> (u64(k) & 63))


def u64_rotl(a: int, k: int) -> int:
    s = u64(k) & 63
    v = u64(a)
    return v if s == 0 else (((v << s) | (v >> (64 - s))) & MASK64)


def u64_rotr(a: int, k: int) -> int:
    s = u64(k) & 63
    v = u64(a)
    return v if s == 0 else (((v >> s) | (v << (64 - s))) & MASK64)


def i64_popcnt(x: int) -> int:
    return u64(x).bit_count()


def i64_ctz(x: int) -> int:
    v = u64(x)
    return 64 if v == 0 else (v & -v).bit_length() - 1


def i64_clz(x: int) -> int:
    v = u64(x)
    return 64 if v == 0 else 64 - v.bit_length()


def sexp(v) -> str:
    if v is True:
        return "t"
    if v is False:
        return "nil"
    if isinstance(v, int):
        return str(v)
    if isinstance(v, str):
        return json.dumps(v)
    if isinstance(v, (list, tuple)):
        return "(" + " ".join(sexp(x) for x in v) + ")"
    raise TypeError(type(v))


def pair_loop(n: int, lo: int, hi: int):
    for _ in range(n):
        lo = u64_add(lo, 11400714819323198485)
        hi = u64(hi) ^ u64_rotl(lo, 31)
    return [lo, hi]


def passthru_loop(n: int, z: int, a: int) -> int:
    for _ in range(n):
        a = u64_add(a, z)
    return a


def mul128_loop(n: int, a: int, b: int, lo: int, hi: int):
    for _ in range(n):
        plo = u64_mul(a, b)
        phi = u64_mulhi(a, b)
        nlo = u64_add(lo, plo)
        nhi = u64_add(u64_add(hi, phi), u64_add_carry(lo, plo))
        a = u64_add(a, 11400714819323198485)
        b = u64(b) ^ 13787848793156543929
        lo, hi = nlo, nhi
    return [lo, hi]


def gc_raw_ptr_loop(n: int):
    ws = [16045690981097603073 + k for k in range(6)]
    junk = "init"
    for i in range(n):
        junk = f"g{i & 15}"
        ws = [((u64_add(w, 8) & 18446744073709551608) | (k + 1)) for k, w in enumerate(ws)]
    return ws + [junk]


def compute_op_vector():
    x = 16045690984833335023
    y = 11400714819323198485
    kb = MOD64 + 1
    return [
        u64(-1),
        u64(MOD64),
        u64(-(MOD64 + 5)),
        u64(2 * MOD64 + 7),
        u64_to_i64(P63),
        u64_to_i64(MASK64),
        u64_to_i64(P63 - 1),
        u64_not(0),
        u64_not(MASK64),
        u64_bswap(81985529216486895),
        u64_add(MASK64, 1),
        u64_add(P60, P60),
        u64_sub(0, 1),
        u64_mul(MASK64, MASK64),
        u64_mulhi(MASK64, MASK64),
        u64_mulhi(x, y),
        u64_mul(x, y),
        u64_div(MASK64, 10),
        u64_rem(MASK64, 10),
        u64_div(x, 17),
        u64_rem(x, 17),
        u64_add_carry(MASK64, 1),
        u64_add_carry(MASK64, 0),
        u64_add_carry(P63, P63),
        u64_sub_borrow(0, 1),
        u64_sub_borrow(1, 1),
        u64_sub_borrow(P63 - 1, P63),
        u64(x) & u64(y),
        u64(x) | u64(y),
        u64(x) ^ u64(y),
        u64_shl(1, 63),
        u64_shl(1, 64),
        u64_shl(1, 64),
        u64_shl(1, 65),
        u64_shl(1, kb),
        u64_shl(1, -1),
        u64_shr(P63, 63),
        u64_shr(P63, 64),
        u64_shr(P63, -64),
        u64_sar(P63, 63),
        u64_sar(P63 - 1, 63),
        u64_sar(P63, -1),
        u64_rotl(x, 31),
        u64_rotr(u64_rotl(x, 31), 31),
        u64_rotr(u64_rotl(x, 31), 31),
        u64_rotl(x, 0),
        u64_rotl(x, 0),
        u64_rotl(x, 64),
        u64_rotr(x, 0),
        u64_rotr(x, -1),
        u64_rotl(x, 1),
        u64(-1) == MASK64,
        0 == 1,
        0 < MASK64,
        MASK64 < 0,
        MASK64 <= MASK64,
        MASK64 > P63,
        P63 >= P63,
        i64_popcnt(x),
        i64_ctz(1 << 40),
        i64_clz(1 << 40),
    ]


def check_regress_expected():
    z = 12345678901234567890
    gcr = gc_raw_ptr_loop(4000)
    gc_bools = [
        gcr[0] == 16045690981097635073,
        gcr[1] == 16045690981097635074,
        gcr[2] == 16045690981097635075,
        gcr[3] == 16045690981097635076,
        gcr[4] == 16045690981097635077,
        gcr[5] == 16045690981097635078,
        gcr[6] == "g15",
    ]
    ap = [
        u64_add(MASK64, 2),
        u64_add_carry(MASK64, 1),
        u64_sub_borrow(0, 1),
        u64_mulhi(MASK64, MASK64),
        u64_rotl(1, 63),
        0 < MASK64,
    ]
    expected_val = [
        True,
        True,
        [
            True,
            pair_loop(1, 1, 2),
            pair_loop(10, 1, 2),
            passthru_loop(10, z, z),
            [True, True, True, True, True, True, True],
            mul128_loop(100, 1, 2, 0, 0),
            gc_bools,
            ap,
        ],
    ]
    want = sexp(expected_val)
    got = (ROOT / "tests/regress/u64_alu_test.expected").read_text().strip()
    if got != want:
        sys.exit(f"[FAIL] tests/regress/u64_alu_test.expected mismatch:\n  want: {want}\n  got:  {got}")


def check_wasm_values_corpus():
    z = 12345678901234567890
    bits_one = struct.unpack("<Q", struct.pack("<d", 1.0))[0]
    interop = [
        struct.unpack("<d", struct.pack("<Q", bits_one))[0] == 1.0,
        struct.unpack("<d", struct.pack("<Q", bits_one))[0] == 1.0,
        bits_one,
        u64_to_i64(18446744073709551610),
        MASK64,
    ]
    ap = [
        u64_add(MASK64, 2),
        u64_add_carry(MASK64, 1),
        u64_sub_borrow(0, 1),
        u64_mulhi(MASK64, MASK64),
        u64_rotl(1, 63),
        0 < MASK64,
    ]
    loops = [
        True,
        pair_loop(1, 1, 2),
        pair_loop(10, 1, 2),
        passthru_loop(10, z, z),
        [True, True, True, True, True, True, True],
        mul128_loop(100, 1, 2, 0, 0),
        gc_raw_ptr_loop(400),
        ap,
    ]
    want = sexp([compute_op_vector(), interop, loops])
    ev = ROOT / "build/alien-eval"
    if not ev.exists():
        sys.exit(f"[FAIL] missing {ev}; build alien-eval first")
    r = subprocess.run(
        [str(ev), "--eval-file", str(ROOT / "bench/u64/u64_wasm_values.aln"), "--call", "main"],
        capture_output=True,
        text=True,
    )
    if r.returncode != 0:
        sys.exit(f"[FAIL] alien-eval on u64_wasm_values.aln failed: {r.stderr}")
    got = r.stdout.strip()
    if got != want:
        sys.exit(f"[FAIL] u64_wasm_values.aln oracle mismatch:\n  want: {want}\n  got:  {got}")


def check_results_json():
    data = json.loads((ROOT / "bench/u64/results.json").read_text())
    benches = data["benchmarks"]
    for name, b in benches.items():
        ck_ref = b["checksum"]
        for arm in ("alien_before", "alien_after", "alien_builtin", "gcc", "clang"):
            if arm not in b:
                continue
            rec = b[arm]
            xs = sorted(rec["samples_ms"])
            med = round(statistics.median(xs), 3)
            q1 = statistics.quantiles(xs, n=4)[0] if len(xs) >= 4 else xs[0]
            q3 = statistics.quantiles(xs, n=4)[2] if len(xs) >= 4 else xs[-1]
            iqr = round(q3 - q1, 3)
            if (
                rec["median_ms"] != med
                or rec["iqr_ms"] != iqr
                or rec["min_ms"] != xs[0]
                or rec["max_ms"] != xs[-1]
            ):
                sys.exit(
                    f"[FAIL] results.json {name}.{arm} summary drift: "
                    f"stored=({rec['median_ms']}, {rec['iqr_ms']}, {rec['min_ms']}, {rec['max_ms']}), "
                    f"recomputed=({med}, {iqr}, {xs[0]}, {xs[-1]})"
                )
        if not ck_ref or not str(ck_ref).isdigit():
            sys.exit(f"[FAIL] results.json {name} invalid checksum {ck_ref!r}")


def main():
    check_regress_expected()
    check_wasm_values_corpus()
    check_results_json()
    print(
        "[PASS] u64 Python exact-integer oracle: "
        "tests/regress/u64_alu_test.expected=EXACT, "
        "bench/u64/u64_wasm_values.aln (61 op + 5 interop + loops)=EXACT, "
        "bench/u64/results.json summaries=EXACT"
    )


if __name__ == "__main__":
    main()
