# X.509 CA-Bundle Parse & Chain Verification Benchmark (`bench/x509/`)

Head-to-head benchmark comparing pure zero-dependency Alien (`exp.x509` / `exp.pem` / `exp.x509_crypto` / `exp.x509_verify`, compiled with `-O2 --strict-types`) against:

- **Go (`crypto/x509` + `encoding/pem`)** (`bench/x509/go_arm.go`)
- **Node.js (`node:crypto` `X509Certificate`)** (`bench/x509/node_arm.mjs`, invoked via direct `/usr/bin/node`)
- **C OpenSSL `libcrypto` (`-O3 -lcrypto`)** (`bench/x509/openssl_arm.c`)

## Workloads

All four arms run pinned to a single CPU (`taskset -c <cpu>`), interleaved across 5 rounds with rotating start order, after verifying bit-for-bit **SHA-256 parity** over every parsed certificate's `(sha256_fingerprint, notBefore_unix, notAfter_unix, isCA)` and verified chain counts:

1. **CA Bundle Parse**: decode PEM and parse all 123 real Root CA certificates from the host system trust store (`/etc/ssl/certs/ca-bundle.crt`, 20 iterations averaged to ms per full bundle).
2. **1,000x Ed25519 3-Level Chain**: verify `leaf -> intermediate -> root` (2,000 Ed25519 signature verifications + RFC 6125 hostname, validity, CA, KeyUsage, and EKU checks).
3. **1,000x ECDSA P-256 3-Level Chain**: verify `leaf -> intermediate -> root` (2,000 P-256 ECDSA signature verifications via 5-limb radix-2^52 Montgomery arithmetic, 2-bit Shamir verification, and zero-inversion final `X == r * Z^2` check).
4. **1,000x RSA-2048 3-Level Chain**: verify `leaf -> intermediate -> root` (2,000 Bleichenbacher-safe RSA-2048 PKCS#1 v1.5 signature verifications).

## Reproduction

```bash
PATH="$PWD/build:$PATH" ./bench/x509/run.aln /tmp/x509_bench 0
```

## Notes on Architectural Ceilings

- **CA Bundle Parse**: pure Alien (`2.66 ms` median, `2.40 ms` quiet-round best) outperforms both C `-O3` OpenSSL (`4.49 ms`) and Node.js (`5.86 ms`), and is close to Go (`2.21 ms`).
- **Cryptographic Verification (Ed25519 / P-256 / RSA-2048)**: Go, Node.js, and OpenSSL invoke hand-written x86-64 ADX/BMI2/AVX2 assembly (`p256_asm`, `ed25519` AVX2, `bn_mul_mont` Montgomery assembly), whereas Alien executes 100% pure portable `--caps none --strict-types` Alien code (5-limb radix-2^51 `exp.crypto_field25519`, 5-limb radix-2^52 Montgomery P-256 with `fxmulhi`, and arbitrary-precision BigInt `mod-pow`).
