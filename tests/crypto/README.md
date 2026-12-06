# Linked crypto regression checks

- `wycheproof_acvp_test.aln`: locally curated Wycheproof-style adversarial cases, RFC known answers, and FIPS 203 validation. Not a full upstream corpus run or an ACVP certification. The RSA signatures are from a disposable test key. The bounds test exercises actual ChaCha20 counter wrap; it does not allocate a 64 GiB AES-GCM message.
  The Ed25519 identity cases were mutation-checked independently: in a temporary library copy, deleting only the `a-pt` or only the `r-pt` small-order check from `ed25519-verify` makes the respective identity-only assertion fail.
- `hw_aead_v2_test.aln` (strict-typed, `--call main`) and `hw_aead_v2_driver.aln` (alien-run script): AES-128-ECB, AES-128-GCM and AES-256-GCM hardware leaves (x86-64 AES-NI + PCLMULQDQ, AArch64 AESE + PMULL) against the portable path and OpenSSL. `main` checks NIST SP 800-38D test cases 1-4 and 13-16, OpenSSL-pinned 65/256/4096/16384-byte vectors, tamper and length rejection, and an OpenSSL-pinned aggregate over 328 swept lengths in 0..16384; it raises (non-zero exit) on any failure and prints 16 KiB MB/s figures, which are informational and not a benchmark. The driver compares 1,289 swept lengths against a live OpenSSL libcrypto oracle under automatic dispatch and `ALIEN_NO_HW_AEAD=1` (x86-64 -O1/-O2/GC64K and `qemu-aarch64 -cpu max`, the emulated portable run on the 328-length subset) and requires QEMU op-log evidence that `crypto_aese`/`crypto_aesmc`/PMULL helpers run only with hardware enabled.
- `sha256_hw_parity_test.aln`: dispatched one-shot SHA-256 versus the portable incremental compressor at each of 518 lengths, with a pinned transcript, standard known answers, and separate HMAC parity. The incremental compressor is in `exp.crypto`; this does not test private runtime streaming entry points.
- `ct_dudect_linked.aln`: checks exact known answers and expected fixture outcomes before timing the linked calls. Includes both the experimental and TLS/QUIC ChaCha20-Poly1305 implementations, TLS AES-GCM, Ed25519, X25519, TLS RFC 6979 ECDSA-P256 signing and P-256 key derivation (low versus high Hamming-weight private scalars; the key-derivation row feeds `d` straight into the ladder), ML-KEM-768, and both QUIC HP paths (ChaCha20 and AES-128-ECB) through `acr_quic_crypto/quic-hp-mask`. The shipped software AES header-protection path uses a lookup table; a non-detection on this harness does not make that path constant-time.

## Functional and backend checks

`make test` and `make test-exp` run the functional checks below via `tests/run_exp_pkg_test.aln crypto`. The runner checks both SHA dispatch settings and runs dudect only in smoke mode. The native timing gate is separate because shared, unpinned and emulated CPUs are not suitable for a timing claim.

For a standalone run, compile each file with `build/alien --strict-types --lib-dir lib --file <file> --out-elf <bin>`, adding either `-O1` or `-O2`, and either `--target x86-64-linux` or `--target aarch64-linux`. Run each binary with default settings and with `--gc-size 65536`. Run the AArch64 binaries with `qemu-aarch64 -cpu max` if available; otherwise report `[SKIP] AArch64 functional checks: qemu-aarch64 not found`. Do not pass `--timing` under emulation or GC stress.

For SHA-256 run the native binary both with `ALIEN_NO_SHA_NI` unset and with `ALIEN_NO_SHA_NI=1`. Require SHA-NI, SSSE3 and SSE4.1 CPU feature flags before counting the auto run as hardware coverage. On AArch64 QEMU set `ALIEN_A64_SHA2=0` and `ALIEN_A64_SHA2=1` in separate runs, leaving `ALIEN_NO_SHA_NI` unset. Setting `1` is still subject to the guest's feature bits. Use QEMU translation logs (`-d op -D <log>`) in a fresh process for each case: require calls to `crypto_sha256h`, `crypto_sha256h2`, `crypto_sha256su0` and `crypto_sha256su1` only in the enabled trace. A digest PASS without dispatch evidence is functional parity, not hardware coverage.

## Native timing

Use a quiet Linux host and an idle physical core (including its SMT sibling). The nursery may collect even with a large `--gc-size`: the runtime starts with a smaller allocation window. Instead, timing mode uses scoped arenas for fixture setup, warmup, trial bookkeeping and per-call scratch. The timer starts after entering the call's arena and stops before checking the result and leaving the arena. Warmup exercises the linked code and the scratch space before timing. Arenas can still fall back to GC, so check the runtime's actual counters, not the configured heap size.

Bound the process with a memory cgroup, not `ulimit -v` or `ulimit -d`: finite address-space or data limits disable the runtime's arena growth reservation. Record the compiler and binary SHA-256, build flags, host CPU/microcode, CPU affinity, runtime heap settings and logs. For example, after building a native binary as above and preflighting `systemd-run`, `timeout`, `taskset`, `sha256sum` and `grep`:

```sh
# Set bin and cpu before running. Use a fresh log for each build.
# Do not substitute a QEMU invocation here.
set -eu
sha256sum build/alien-compiler "$bin"
systemd-run --user --scope -p MemoryMax=512M -p MemorySwapMax=0 \
  timeout 180 taskset -c "$cpu" "$bin" --gc-size 67108864 --gc-stats -- --timing \
  > timing.log 2>&1 || { echo 'INCONCLUSIVE: timing process did not finish normally'; exit 1; }
grep -Eq '^GC_COLLECTIONS=0 .* MINOR=0 MAJOR=0 ' timing.log || {
  echo 'INCONCLUSIVE: missing GC telemetry or a collection occurred'; exit 1;
}
grep -q '^NO SIGNAL in sampled trials' timing.log
```

For TLS AEAD, keep separate logs for automatic dispatch (unset `ALIEN_NO_HW_AEAD`) and forced portable execution (`ALIEN_NO_HW_AEAD=1`). Automatic dispatch does not establish hardware coverage without the required CPU features. This setting does not change the QUIC AES header-protection implementation.

The runtime counters cover the entire process, including setup and every timed call. A collection anywhere invalidates the run rather than guessing which samples it affected. The measuring executable prints verdicts and exits normally so GC telemetry is available even for failed or inconclusive trials. The log checks above are the gate; the executable's exit code alone is not a timing verdict.

Each of three predetermined trials collects 400 samples per class for Ed25519, X25519, P-256 signing and ML-KEM, and 6,400 per class for faster rows, with randomized order within each pair. Every gated row must have `|t| < 4.5` for uncropped means, means below the pooled 90th-percentile cutoff, and tail-membership rates. The raw `4.5 * SE / mean` noise screen must be at most 5%; this is a coarse resolution screen, not a bound on undetectable leaks. The intentional early-exit control must exceed 20 on the cropped statistic in every trial. Keep failed and inconclusive runs; do not retry until one passes.

AEAD valid/invalid rows report a **public-outcome** difference: invalid inputs skip plaintext decryption. Separate same-outcome rows vary keys and test first/last mismatch. ML-KEM valid/implicit-reject is a gated contrast because the Fujisaki-Okamoto selection is not a public validity result. Timing non-detection in these conditions is not proof of constant-time execution and does not establish coverage of unused or unavailable backends.
