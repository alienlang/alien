#!/usr/bin/python3
"""Live FIPS 204 oracle (external OpenSSL CLI, no Python crypto dependencies)."""

import argparse
import json
import pathlib
import random
import re
import shutil
import subprocess
import tempfile

ROOT = pathlib.Path(__file__).resolve().parents[2]
SETS = ((44, 17, 32, 80, 4), (65, 18, 48, 55, 6), (87, 19, 64, 75, 8))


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


def trial(ossl, binary, work, params, seed, msg, ctx, rnd):
    level, oid, cbytes, omega, k = params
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
    for entropy, opts in ((bytes(32), ("-pkeyopt", "deterministic:1")),
                          (rnd, ("-pkeyopt", f"hextest-entropy:{rnd.hex()}"))):
        ours = bytes.fromhex(rpc(binary, "oracle-sign", level, seed, msg, ctx, entropy))
        theirs = run(*sign, *opts)
        check(ours == theirs, f"{level}: signature byte mismatch")
        signature.write_bytes(ours)
        run(*verify)
        check(rpc(binary, "oracle-verify", level, pk, msg, ctx, theirs) == 1, f"{level}: OpenSSL signature rejected")
    randomized = run(*sign)
    check(rpc(binary, "oracle-verify", level, pk, msg, ctx, randomized) == 1, f"{level}: DRBG signature rejected")
    for bad in (bytes([randomized[0] ^ 1]) + randomized[1:],
                randomized[:cbytes] + bytes(3) + randomized[cbytes + 3:],
                randomized[:-k] + bytes([omega + 1]) + randomized[1-k:]):
        signature.write_bytes(bad)
        run(*verify, reject=True)
        check(rpc(binary, "oracle-verify", level, pk, msg, ctx, bad) == 0, f"{level}: invalid signature accepted")
    return 15


def run_cases(ossl, binary, work, args, mode):
    rng = random.Random(args.seed)
    for params in SETS:
        count = 0
        for i in range(args.trials):
            count += trial(ossl, binary, work, params, rng.randbytes(32), rng.randbytes((1, 31, 513)[i % 3]),
                           rng.randbytes((0, 13, 255)[i % 3]), rng.randbytes(32))
        print(f"[PASS] {mode} ML-DSA-{params[0]}: {count} OpenSSL 3.5.9 checks")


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
        for opt, target in (("-O1", "x86-64-linux"), ("-O2", "x86-64-linux"), ("-O2", "aarch64-linux")):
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
