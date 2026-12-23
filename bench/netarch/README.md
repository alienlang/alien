# Network and archive round-trip benchmarks

Run on Linux after `make -j6 compiler tools`. Select an idle CPU in the process affinity mask; the recipe below creates a private scratch directory with `mktemp -d`. The runner resets common profiling environment variables, uses the real system interpreters, pins each child, and rotates the order of arms in every timing round. It runs every eligible arm through a full SHA-256 check before recording timings for a workload.

```sh
(
  set -eu
  export PATH="$PWD/build:$PATH"
  cpu=0                         # an allowed, otherwise idle logical CPU
  before_revision=origin/main   # optional reference: any compatible revision, same compiler
  scratch=$(mktemp -d)
  trap 'rm -rf -- "$scratch"' EXIT   # a failed run leaves no scratch behind
  git archive --format=tar -o "$scratch/before.tar" "$before_revision" lib
  mkdir -- "$scratch/before"
  tar -xf "$scratch/before.tar" -C "$scratch/before"
  lib="$scratch/before/lib"
  # Exactly one archive layout, probed once: compress/archive.aln (nested) or archive.aln (flat).
  if [ -L "$lib/compress" ] || { [ -e "$lib/compress" ] && [ ! -d "$lib/compress" ]; }; then
    echo "netarch: $lib/compress is a symlink or not a directory" >&2; exit 1
  fi
  layout=
  for cand in nested:compress/archive.aln flat:archive.aln; do
    f="$lib/${cand#*:}"
    if [ -e "$f" ] || [ -L "$f" ]; then
      if [ -L "$f" ] || [ ! -f "$f" ]; then echo "netarch: $f is not a regular file" >&2; exit 1; fi
      if [ -n "$layout" ]; then echo "netarch: $lib holds both archive layouts" >&2; exit 1; fi
      layout=${cand%%:*}
    fi
  done
  if [ -z "$layout" ]; then echo "netarch: $lib holds neither archive layout" >&2; exit 1; fi
  src=bench/netarch/driver.aln
  if [ "$layout" = flat ]; then
    mkdir -- "$scratch/flat-src"
    sed 's/(import compress\.archive /(import archive /' "$src" > "$scratch/flat-src/driver.aln"
    if cmp -s "$src" "$scratch/flat-src/driver.aln"; then echo "netarch: flat import rewrite changed nothing" >&2; exit 1; fi
    src="$scratch/flat-src/driver.aln"
  fi
  build/alien -O2 --strict-types --caps io,fs --lib-dir "$lib" --file "$src" --bin "$scratch/alien-before"
  ./bench/netarch/run.aln "$cpu" "$scratch" "$scratch/alien-before" 9
  trap - EXIT   # success: keep the results
  echo "netarch: results under $scratch"
)
```

The driver imports `compress.archive`. For a reference tree from before the `lib/compress/` move (flat `archive.aln`), the block builds `alien-before` from a scratch copy of the driver whose only change is the flat `(import archive` spelling. A tree holding both layouts or neither, whose `compress` entry is a symlink (dangling or not) or not a directory, or whose `archive.aln` entry is a symlink, directory or other non-regular file, stops with exit status 1 before anything is built. A failed run removes its scratch directory; a successful run keeps it for the results.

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

Run the same [differential driver](diff.aln) against the before and after `--lib-dir` trees. Compile at `-O1`, `-O2` and `--target aarch64-linux -O2`, always with `--caps none --strict-types`. Run each ELF with `--call main`; repeat the native tiers with `--gc-size 65536`, and run the AArch64 ELF under `qemu-aarch64`. The four returned SHA-256 values cover 2,048 fixed-order cases each, hashing framed successful values, formats, and errors. Unpacked archive entries are hashed field by field (path, kind, data, mode, mtime, or the verbatim error text), so the module-qualified record tag never enters the digest and a flat reference tree hashes the same bytes. The block below applies the same single-probe layout rule as the benchmark recipe; for a flat tree it compiles a scratch copy of `diff.aln` (flat `(import archive` spelling) beside a copy of `corpus.aln`.

```sh
(
  set -eu
  export PATH="$PWD/build:$PATH"
  before_revision=origin/main
  scratch=$(mktemp -d)
  trap 'rm -rf -- "$scratch"' EXIT
  git archive --format=tar -o "$scratch/before.tar" "$before_revision" lib
  mkdir -- "$scratch/before"
  tar -xf "$scratch/before.tar" -C "$scratch/before"
  lib="$scratch/before/lib"
  if [ -L "$lib/compress" ] || { [ -e "$lib/compress" ] && [ ! -d "$lib/compress" ]; }; then
    echo "netarch: $lib/compress is a symlink or not a directory" >&2; exit 1
  fi
  layout=
  for cand in nested:compress/archive.aln flat:archive.aln; do
    f="$lib/${cand#*:}"
    if [ -e "$f" ] || [ -L "$f" ]; then
      if [ -L "$f" ] || [ ! -f "$f" ]; then echo "netarch: $f is not a regular file" >&2; exit 1; fi
      if [ -n "$layout" ]; then echo "netarch: $lib holds both archive layouts" >&2; exit 1; fi
      layout=${cand%%:*}
    fi
  done
  if [ -z "$layout" ]; then echo "netarch: $lib holds neither archive layout" >&2; exit 1; fi
  bsrc=bench/netarch/diff.aln
  if [ "$layout" = flat ]; then
    mkdir -- "$scratch/flat-src"
    cp -- bench/netarch/corpus.aln "$scratch/flat-src/corpus.aln"
    sed 's/(import compress\.archive /(import archive /' "$bsrc" > "$scratch/flat-src/diff.aln"
    if cmp -s "$bsrc" "$scratch/flat-src/diff.aln"; then echo "netarch: flat import rewrite changed nothing" >&2; exit 1; fi
    bsrc="$scratch/flat-src/diff.aln"
  fi
  for mode in o1 o2 a64; do
    opt=-O2; target=x86-64-linux
    case "$mode" in o1) opt=-O1;; a64) target=aarch64-linux;; esac
    build/alien "$opt" --target "$target" --strict-types --caps none --lib-dir "$lib" --file "$bsrc" --bin "$scratch/before-$mode"
    build/alien "$opt" --target "$target" --strict-types --caps none --lib-dir lib --file bench/netarch/diff.aln --bin "$scratch/after-$mode"
  done
  for run in o1 o2 o1:--gc-size=65536 o2:--gc-size=65536; do
    mode=${run%%:*}; gc=
    case "$run" in *:*) gc="--gc-size 65536";; esac
    b=$("$scratch/before-$mode" $gc --call main); a=$("$scratch/after-$mode" $gc --call main)
    if [ "$b" != "$a" ]; then echo "netarch: $run digests differ" >&2; exit 1; fi
  done
  b=$(qemu-aarch64 "$scratch/before-a64" --call main); a=$(qemu-aarch64 "$scratch/after-a64" --call main)
  if [ "$b" != "$a" ]; then echo "netarch: a64 digests differ" >&2; exit 1; fi
  echo "netarch: differential digests match ($layout reference)"
)
```

[The exact-limit driver](bounds.aln) has `tar-bounds`, `zip-bounds`, `http-bounds`, and `der-bounds` entries, each returning `t` on success. Run those entries in separate processes.

To sanitize the C baseline, build with `-O1 -g -fsanitize=address,undefined -fno-omit-frame-pointer` in place of `-O2`, using the same `-lresolv -lcrypto -larchive` link flags (or `-l:libarchive.so.13` when only the Linux runtime is installed). Run it on the six emitted inputs, passing `archive.bin` for both ZIP modes and TAR.

## Current Results (`results.json`, 4/6 `#1` + 2 Active WIP)

Latest CPU-60 9-rep wall-time medians ([`results.json`](results.json), GCC 15.2.1, Go 1.27.3, Node v24.19.0, Python 3.12.15, all 27 arms `med/min <= 1.045`, `1.40x` equal-suite geomean vs best native; C sanitizer run skipped because system libcrypto/libarchive lack sanitizer runtimes):

- **`asn1` (`#1` overall):** Alien **37.64 ms** (**1.95x** faster than C `73.54 ms`, **7.42x** Go `279.34 ms`, **11.63x** Node `437.92 ms`, **12.71x** Python `478.31 ms`).
- **`http1` (`#1` overall):** Alien **10.38 ms** (**1.16x** faster than C `12.06 ms`, **9.25x** Go `95.98 ms`, **18.93x** Node `196.46 ms`, **56.70x** Python `588.38 ms`).
- **`zip-store` (`#1` overall):** Alien **28.39 ms** (**1.62x** faster than C `45.86 ms`, **1.65x** Go `46.82 ms`, **3.20x** Python `90.77 ms`).
- **`zip-deflate` (`#1` overall):** Alien **93.65 ms** (**2.64x** faster than Go `246.81 ms`, **3.01x** C `281.57 ms`, **3.82x** Python `358.12 ms`).
- **`dns` (Active WIP vs C):** Alien **18.77 ms** beats Go `47.47 ms` (**2.53x**), Node `297.73 ms` (**15.86x**), and Python `486.08 ms` (**25.89x**) while trailing C `18.03 ms` by `+4.1%` (`0.96x`, Active WIP).
- **`tar` (Active WIP vs C):** Alien **27.44 ms** beats Go `39.47 ms` (**1.44x**) and Python `94.80 ms` (**3.45x**) while trailing C `21.83 ms` by `+25.7%` (`0.80x`, Active WIP).
