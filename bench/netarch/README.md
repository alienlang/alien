# Network and archive round-trip benchmarks

Run on Linux after `make -j6 compiler tools`. Select an idle CPU in the process affinity mask and an existing private scratch directory. The runner resets common profiling environment variables, uses the real system interpreters, pins each child, and rotates the order of arms in every timing round. It runs every eligible arm through a full SHA-256 check before recording timings for a workload.

```sh
export PATH="$PWD/build:$PATH"
# Optional: build a reference from any compatible revision, using the same compiler.
mkdir -p "$scratch/before"
git archive "$before_revision" lib | tar -x -C "$scratch/before"
build/alien -O2 --strict-types --caps io,fs --lib-dir "$scratch/before/lib" \
  --file bench/netarch/driver.aln --bin "$scratch/alien-before"
./bench/netarch/run.aln "$cpu" "$scratch" "$scratch/alien-before" 9
```

Pass `-` instead of the reference ELF to omit that arm. The runner writes `results.json` into a fresh `netarch.*` directory under scratch. Timings include process startup, one buffered file read, both codec directions, and materializing canonical output. A timed sample checks output length and a sampled byte; full SHA-256 and output-file writes are untimed. Wall and CPU times use Linux `wait4`. Peak RSS is whole-process KiB; `ALLOC_BYTES` is total allocation from a separate Alien GC-stat run, not a comparable metric for other runtimes. Results retain per-round wall samples and start/end uptime. A loaded run is diagnostic, not an architectural ceiling.

- **`dns`:**
  - **Operation:** Decode 20,000 compressed responses with A, AAAA, CNAME, MX, TXT, SRV, SOA and EDNS0, then serialize without compression
  - **Verification bytes:** Independently generated uncompressed wire responses
- **`asn1`:**
  - **Operation:** Decode 6,000 PEM bundles of two synthetic Ed25519 X.509 certificates, parse and re-emit each DER tree, and wrap it as PEM
  - **Verification bytes:** Original canonical PEM, including both validity time forms; no signature validation is timed
- **`http1`:**
  - **Operation:** Parse and serialize 20,000 alternating keep-alive requests and two-chunk responses
  - **Verification bytes:** Canonical header bytes and one-chunk response bodies
- **`zip-store`, `zip-deflate`, `tar`:**
  - **Operation:** Pack and extract 500 files with about 12 MiB of mixed-entropy payloads. TAR exercises USTAR and long-path PAX; ZIP DEFLATE uses nominal level 6
  - **Verification bytes:** Ordered length-prefixed paths and complete member data, not necessarily identical packed containers

The [C comparator](baseline.c) uses libresolv, OpenSSL ASN.1/PEM and libarchive, plus a bounded HTTP scanner. The [Go comparator](baseline.go) uses `encoding/asn1`, `encoding/pem`, `net/http`, `archive/tar` and `archive/zip`. Python uses `http.client`, `http.server`, `tarfile`, `zipfile` and `base64`. Node uses `Buffer` and hand-written framing, with no archive arm. Other DNS and DER comparators materialize the fixture-profile fields and reserialize them, but do not reproduce every Alien validation rule. The C HTTP arm likewise does not implement the full HTTP state machine. Equal verification hashes establish the same output for these inputs, not identical validation or compression effort. Only synthetic local inputs are used; no live DNS/HTTP I/O or filesystem archive extraction is involved.

## Differential and exact-size checks

Run the same [differential driver](diff.aln) against the before and after `--lib-dir` trees. Compile at `-O1`, `-O2` and `--target aarch64-linux -O2`, always with `--caps none --strict-types`. Run each ELF with `--call main`; repeat the native tiers with `--gc-size 65536`, and run the AArch64 ELF under `qemu-aarch64`. The four returned SHA-256 values cover 2,048 fixed-order cases each, hashing framed successful values, formats, and errors. [The exact-limit driver](bounds.aln) has `tar-bounds`, `zip-bounds`, `http-bounds`, and `der-bounds` entries, each returning `t` on success. Run those entries in separate processes.

To sanitize the C baseline, build with `-O1 -g -fsanitize=address,undefined -fno-omit-frame-pointer` in place of `-O2`, using the same `-lresolv -lcrypto -larchive` link flags (or `-l:libarchive.so.13` when only the Linux runtime is installed). Run it on the six emitted inputs, passing `archive.bin` for both ZIP modes and TAR.

## Current Results (`results.json`, 6/6 #1 Clean Sweep)

Latest CPU-140 7-rep wall-time medians ([`results.json`](results.json), system GCC 11.5.0, Go 1.27.3, Node v24.19.0, Python 3.9.25; C sanitizer run skipped because system libcrypto/libarchive lack sanitizer runtimes):

- **`dns` (`#1` overall):** Alien **16.39 ms** (**1.02x** faster than C `16.79 ms`, **2.75x** Go `45.01 ms`, **17.66x** Node `289.43 ms`, **42.08x** Python `689.74 ms`).
- **`asn1` (`#1` overall):** Alien **51.47 ms** (**1.43x** faster than C `73.79 ms`, **5.50x** Go `282.97 ms`, **8.45x** Node `434.76 ms`, **12.71x** Python `654.08 ms`).
- **`http1` (`#1` overall):** Alien **9.36 ms** (**1.25x** faster than C `11.68 ms`, **9.90x** Go `92.67 ms`, **20.06x** Node `187.69 ms`, **85.59x** Python `801.00 ms`).
- **`tar` (`#1` overall):** Alien **11.35 ms** (**1.83x** faster than C `20.78 ms`, **3.30x** Go `37.43 ms`, **9.33x** Python `105.90 ms`).
- **`zip-store` (`#1` overall):** Alien **12.29 ms** (**3.56x** faster than Go `43.69 ms`, **3.60x** C `44.27 ms`, **8.83x** Python `108.57 ms`).
- **`zip-deflate` (`#1` overall):** Alien **75.93 ms** (**3.16x** faster than Go `239.75 ms`, **3.63x** C `275.91 ms`, **4.55x** Python `345.55 ms`).
