#!/usr/bin/python3
"""External OpenSSL oracle under the design's Section 5.1 scripting exception.

All Alien regressions run in the pure Alien test binary. Python only drives
that binary and the OpenSSL CLI, with no Python crypto dependencies.
"""

import argparse
import json
import pathlib
import random
import re
import shutil
import subprocess
import tempfile

ROOT = pathlib.Path(__file__).resolve().parents[2]
# (parameter set, OID suffix, challenge bytes, omega, rows, z width, beta)
SETS = ((44, 17, 32, 80, 4, 18, 78), (65, 18, 48, 55, 6, 20, 196), (87, 19, 64, 75, 8, 20, 120))


def run(*argv, reject=False):
    result = subprocess.run(argv, cwd=ROOT, capture_output=True, timeout=120)
    if reject:
        # pkeyutl returns 1 for bad signatures as well as some invocation errors.
        if result.returncode != 1 or b"Signature Verification Failure" not in result.stdout:
            raise RuntimeError(f"expected OpenSSL signature rejection: {result}")
    elif result.returncode:
        raise RuntimeError(f"{argv[0]} returned {result.returncode}: {result.stderr.decode(errors='replace')}")
    return result.stdout


def rpc(binary, entry, *args):
    encoded = "(" + " ".join(str(x) if isinstance(x, int) else json.dumps(x.hex()) for x in args) + ")"
    return json.loads(run(*binary, "--call", entry, "--args", encoded))


def tlv(tag, data):
    size = len(data)
    if size < 128:
        length = bytes([size])
    else:
        digits = size.to_bytes((size.bit_length() + 7) // 8, "big")
        length = bytes([128 + len(digits)]) + digits
    return bytes([tag]) + length + data


def key_encodings(oid_tail, pk, sk):
    oid = bytes.fromhex("6086480165030403") + bytes([oid_tail])
    alg = tlv(0x30, tlv(6, oid))
    return tlv(0x30, alg + tlv(3, b"\0" + pk)), tlv(0x30, b"\x02\x01\x00" + alg + tlv(4, sk))


def check(condition, label):
    if not condition:
        raise RuntimeError(label)


def malformed_hints(signatures, omega, k):
    """Keep the challenge and z intact, changing only the signature's hint encoding."""
    cases = {}
    for sig in signatures:
        start = len(sig) - omega - k
        ends = sig[-k:]
        used = ends[-1]
        if used < omega and "nonzero hint tail" not in cases:
            bad = bytearray(sig)
            bad[start + used] = 1
            cases["nonzero hint tail"] = bad
        lo = 0
        for row, hi in enumerate(ends):
            pos = start + lo
            if lo < hi and used < omega and "duplicate hint index" not in cases:
                bad = bytearray(sig)
                # Insert a duplicate without removing any index. A decoder that
                # tolerates duplicates will reconstruct the original hint vector.
                bad[pos + 1:start + used + 1] = sig[pos:start + used]
                bad[-k + row:] = bytes(end + 1 for end in ends[row:])
                cases["duplicate hint index"] = bad
            if lo + 1 < hi and "descending hint pair" not in cases:
                bad = bytearray(sig)
                bad[pos], bad[pos + 1] = bad[pos + 1], bad[pos]
                cases["descending hint pair"] = bad
            lo = hi
    check(len(cases) == 3, f"no suitable signature fixtures for all hint mutations: {list(cases)}")
    return cases.items()


def trial(ossl, binary, work, params, seed, msg, ctx, rnd):
    level, oid, cbytes, omega, k, bits, beta = params
    private, public, message, signature = (work / n for n in ("key.pem", "pub.der", "msg", "sig"))
    message.write_bytes(msg)
    run(ossl, "genpkey", "-algorithm", f"ML-DSA-{level}", "-pkeyopt", f"hexseed:{seed.hex()}", "-out", private)
    pk, sk = map(bytes.fromhex, rpc(binary, "oracle-key", level, seed).split(":"))
    spki, pkcs8 = key_encodings(oid, pk, sk)
    check(run(ossl, "pkey", "-in", private, "-pubout", "-outform", "DER") == spki, f"{level}: public key bytes")
    check(run(ossl, "pkey", "-in", private, "-outform", "DER", "-provparam",
              "ml-dsa.output_formats=bare-priv") == pkcs8, f"{level}: expanded private key bytes")
    public.write_bytes(spki)
    ctx_opts = ("-pkeyopt", f"hexcontext-string:{ctx.hex()}") if ctx else ()
    sign = (ossl, "pkeyutl", "-sign", "-inkey", private, "-in", message, *ctx_opts)
    verify = (ossl, "pkeyutl", "-verify", "-pubin", "-keyform", "DER", "-inkey", public,
              "-in", message, "-sigfile", signature, *ctx_opts)
    valid = []
    for entropy, opts in ((bytes(32), ("-pkeyopt", "deterministic:1")),
                          (rnd, ("-pkeyopt", f"hextest-entropy:{rnd.hex()}"))):
        ours = bytes.fromhex(rpc(binary, "oracle-sign", level, seed, msg, ctx, entropy))
        theirs = run(*sign, *opts)
        check(ours == theirs, f"{level}: signature byte mismatch")
        signature.write_bytes(ours)
        run(*verify)
        check(rpc(binary, "oracle-verify", level, pk, msg, ctx, theirs) == 1, f"{level}: OpenSSL signature rejected")
        valid.append(theirs)
    randomized = run(*sign)
    check(rpc(binary, "oracle-verify", level, pk, msg, ctx, randomized) == 1, f"{level}: DRBG signature rejected")
    # Encode z[0] = gamma1 - beta exactly, preserving the neighboring packed bits.
    z0 = int.from_bytes(valid[0][cbytes:cbytes + 3], "little")
    boundary = ((z0 & ~((1 << bits) - 1)) | beta).to_bytes(3, "little")
    # A changed challenge also fails the lattice check. Assert these two failures at
    # the decoder so the integration rejection cannot mask a missing structural check.
    bad_z = valid[0][:cbytes] + boundary + valid[0][cbytes + 3:]
    bad_endpoint = valid[0][:-k] + bytes([omega + 1]) + valid[0][1-k:]
    check(rpc(binary, "oracle-decode", level, valid[0]) == "ok", f"{level}: valid signature did not decode")
    check(rpc(binary, "oracle-decode", level, bad_z) == "mldsa: z out of range", f"{level}: decoder missed z bound")
    check(rpc(binary, "oracle-decode", level, bad_endpoint) == "mldsa: hint endpoint exceeds omega",
          f"{level}: decoder missed omega limit")
    bad_cases = (
        ("changed challenge", bytes([valid[0][0] ^ 1]) + valid[0][1:]),
        ("z at strict bound", bad_z),
        ("hint endpoint above omega", bad_endpoint),
        *malformed_hints(valid, omega, k),
    )
    for label, bad in bad_cases:
        signature.write_bytes(bad)
        try:
            run(*verify, reject=True)
        except RuntimeError as exc:
            raise RuntimeError(f"{level}: OpenSSL did not reject {label}") from exc
        check(rpc(binary, "oracle-verify", level, pk, msg, ctx, bad) == 0, f"{level}: Alien accepted {label}")
    return 9 + 2 * len(bad_cases)


def run_cases(ossl, binary, work, args, mode):
    check(rpc(binary, "main") == "PASS: ML-DSA functional regressions", f"{mode}: functional regression marker missing")
    print(f"[PASS] {mode}: ML-DSA functional regressions", flush=True)
    rng = random.Random(args.seed)
    for params in SETS:
        count = 0
        for i in range(args.trials):
            count += trial(ossl, binary, work, params, rng.randbytes(32), rng.randbytes((1, 31, 513)[i % 3]),
                           rng.randbytes((0, 13, 255)[i % 3]), rng.randbytes(32))
        print(f"[PASS] {mode} ML-DSA-{params[0]}: {count} OpenSSL 3.5.9 checks, "
              f"{3 * args.trials} production decoder checks", flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--trials", type=int, default=3, help="test cases per parameter set")
    parser.add_argument("--seed", type=int, default=204, help="reproducible test fixture seed")
    parser.add_argument("--require", action="store_true", help="fail if OpenSSL 3.5.9 or qemu-aarch64 is unavailable")
    args = parser.parse_args()
    if args.trials < 1:
        parser.error("--trials must be positive")
    ossl = shutil.which("openssl")
    if not ossl or not re.match(rb"OpenSSL 3\.5\.9\b.*\(Library: OpenSSL 3\.5\.9\b", run(ossl, "version")):
        print(f"[{'FAIL' if args.require else 'SKIP'}] ML-DSA oracle: OpenSSL CLI and library 3.5.9 not found")
        return int(args.require)
    alien = shutil.which(str(ROOT / "build/alien"))
    if not alien:
        print("[FAIL] ML-DSA oracle: build/alien not found")
        return 1
    features = run(ossl, "list", "-signature-algorithms")
    for level, *_ in SETS:
        check(f"ML-DSA-{level}".encode() in features, f"OpenSSL lacks ML-DSA-{level}")
    qemu = shutil.which("qemu-aarch64")
    with tempfile.TemporaryDirectory(prefix="alien-mldsa-") as directory:
        work = pathlib.Path(directory)
        for opt, target in (("-O1", "x86-64-linux"), ("-O2", "x86-64-linux"),
                            ("-O1", "aarch64-linux"), ("-O2", "aarch64-linux")):
            emulated = target == "aarch64-linux"
            if emulated and not qemu:
                print("[SKIP] ML-DSA aarch64: qemu-aarch64 not found")
                return int(args.require)
            binary = work / "mldsa"
            run(alien, opt, "--target", target, "--strict-types", "--caps", "none", "--lib-dir", "lib",
                "--file", "tests/crypto/pqc_mldsa_test.aln", "--bin", binary)
            prefix = (qemu, binary) if emulated else (binary,)
            run_cases(ossl, prefix, work, args, f"{target} {opt}")
            if not emulated and opt == "-O2":
                run_cases(ossl, (*prefix, "--gc-size", "65536"), work, args, "x86-64-linux -O2 GC64K")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
