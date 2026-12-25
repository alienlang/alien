# Network and archive round-trip benchmarks

Run on Linux after `make -j6 compiler tools`. Select an idle CPU in the process affinity mask; the recipe below creates a private scratch directory with `mktemp -d`. The runner resets common profiling environment variables, uses the real system interpreters, pins each child, and rotates the order of arms in every timing round. It runs every eligible arm through a full SHA-256 check before recording timings for a workload.

```sh
(
  set -eu
  export PATH="$PWD/build:$PATH"
  cpu=0                         # an allowed, otherwise idle logical CPU
  before_revision=origin/main   # optional reference: must provide the TAR slice APIs
  scratch=$(mktemp -d)
  trap 'rm -rf -- "$scratch"' EXIT   # a failed run leaves no scratch behind
  git archive --format=tar -o "$scratch/before.tar" "$before_revision" lib
  mkdir -- "$scratch/before"
  tar -xf "$scratch/before.tar" -C "$scratch/before"
  lib="$scratch/before/lib"
  # Exactly one layout per moved module, probed once: nested (<pkg>/<stem>.aln) or flat (<stem>.aln).
  flat_mods=
  for mod in compress:archive http:http1; do
    pkg=${mod%%:*}; stem=${mod#*:}
    if [ -L "$lib/$pkg" ] || { [ -e "$lib/$pkg" ] && [ ! -d "$lib/$pkg" ]; }; then
      echo "netarch: $lib/$pkg is a symlink or not a directory" >&2; exit 1
    fi
    layout=
    for cand in "nested:$pkg/$stem.aln" "flat:$stem.aln"; do
      f="$lib/${cand#*:}"
      if [ -e "$f" ] || [ -L "$f" ]; then
        if [ -L "$f" ] || [ ! -f "$f" ]; then echo "netarch: $f is not a regular file" >&2; exit 1; fi
        if [ -n "$layout" ]; then echo "netarch: $lib holds both $stem layouts" >&2; exit 1; fi
        layout=${cand%%:*}
      fi
    done
    if [ -z "$layout" ]; then echo "netarch: $lib holds neither $stem layout" >&2; exit 1; fi
    if [ "$layout" = flat ]; then flat_mods="$flat_mods $mod"; fi
  done
  src=bench/netarch/driver.aln
  if [ -n "$flat_mods" ]; then
    mkdir -- "$scratch/flat-src"
    cp -- "$src" "$scratch/flat-src/driver.aln"
    for mod in $flat_mods; do
      pkg=${mod%%:*}; stem=${mod#*:}
      sed "s/(import $pkg\\.$stem /(import $stem /" "$scratch/flat-src/driver.aln" > "$scratch/flat-src/driver.aln.tmp"
      if cmp -s "$scratch/flat-src/driver.aln" "$scratch/flat-src/driver.aln.tmp"; then
        echo "netarch: flat $stem import rewrite changed nothing" >&2; exit 1
      fi
      mv -- "$scratch/flat-src/driver.aln.tmp" "$scratch/flat-src/driver.aln"
    done
    src="$scratch/flat-src/driver.aln"
  fi
  build/alien -O2 --strict-types --caps io,fs --lib-dir "$lib" --file "$src" --bin "$scratch/alien-before"
  ./bench/netarch/run.aln "$cpu" "$scratch" "$scratch/alien-before" 9
  trap - EXIT   # success: keep the results
  echo "netarch: results under $scratch"
)
```

The [current driver](driver.aln) needs a reference library that exports both `tar-pack-slices` and `tar-unpack-slices`. The [archive API change](https://github.com/alienlang/alien/commit/c8444d5b69d3e6a30e953a9260b9a8bf07f2650e) introduced them. Rewriting flat imports in the recipe only adapts paths. It does not make an older API compatible. For a run without a reference arm, build the current tools and pass `-` instead of the reference executable.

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

The TAR driver now passes slices into the fixture and the packed archive rather than copying each payload into a separate string. C uses spans into the input and reads the archive through `libarchive`. Go uses `io.ReadAll` for each entry. All three materialize the same canonical output. The result is a round-trip comparison, not an isolated measure of the unpacker.

## Differential and exact-size checks

Run the same [differential driver](diff.aln) against the before and after `--lib-dir` trees. Compile at `-O1`, `-O2` and `--target aarch64-linux -O2`, always with `--caps none --strict-types`. Run each ELF with `--call main`; repeat the native tiers with `--gc-size 65536`, and run the AArch64 ELF under `qemu-aarch64`. The four returned SHA-256 values cover 2,048 fixed-order cases each, hashing framed successful values, formats, and errors. Unpacked archive entries are hashed field by field (path, kind, data, mode, mtime, or the verbatim error text), and HTTP cases serialize every parse result field by field through the public `http1` accessors (Result, `Complete`/`Incomplete`, body framing, headers, trailers, consumed bytes, persistence, formatter wire bytes and exact error text), never through `format-sexp` of a record, so no module-qualified record tag or constructor ID enters any digest and flat, mixed, and nested reference trees hash identical bytes. The block below applies the same per-module single-probe layout rule as the benchmark recipe; when either `archive` or `http1` is flat in the reference tree, it compiles a scratch copy of `diff.aln` (rewriting only the flat import(s) with a `cmp -s` no-op guard) beside a copy of [`corpus.aln`](corpus.aln).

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
  flat_mods=
  for mod in compress:archive http:http1; do
    pkg=${mod%%:*}; stem=${mod#*:}
    if [ -L "$lib/$pkg" ] || { [ -e "$lib/$pkg" ] && [ ! -d "$lib/$pkg" ]; }; then
      echo "netarch: $lib/$pkg is a symlink or not a directory" >&2; exit 1
    fi
    layout=
    for cand in "nested:$pkg/$stem.aln" "flat:$stem.aln"; do
      f="$lib/${cand#*:}"
      if [ -e "$f" ] || [ -L "$f" ]; then
        if [ -L "$f" ] || [ ! -f "$f" ]; then echo "netarch: $f is not a regular file" >&2; exit 1; fi
        if [ -n "$layout" ]; then echo "netarch: $lib holds both $stem layouts" >&2; exit 1; fi
        layout=${cand%%:*}
      fi
    done
    if [ -z "$layout" ]; then echo "netarch: $lib holds neither $stem layout" >&2; exit 1; fi
    if [ "$layout" = flat ]; then flat_mods="$flat_mods $mod"; fi
  done
  bsrc=bench/netarch/diff.aln
  if [ -n "$flat_mods" ]; then
    mkdir -- "$scratch/flat-src"
    cp -- bench/netarch/corpus.aln "$scratch/flat-src/corpus.aln"
    cp -- "$bsrc" "$scratch/flat-src/diff.aln"
    for mod in $flat_mods; do
      pkg=${mod%%:*}; stem=${mod#*:}
      sed "s/(import $pkg\\.$stem /(import $stem /" "$scratch/flat-src/diff.aln" > "$scratch/flat-src/diff.aln.tmp"
      if cmp -s "$scratch/flat-src/diff.aln" "$scratch/flat-src/diff.aln.tmp"; then
        echo "netarch: flat $stem import rewrite changed nothing" >&2; exit 1
      fi
      mv -- "$scratch/flat-src/diff.aln.tmp" "$scratch/flat-src/diff.aln"
    done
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
  echo "netarch: differential digests match (flat:${flat_mods:- none})"
)
```

[The exact-limit driver](bounds.aln) has `tar-bounds`, `zip-bounds`, `http-bounds`, and `der-bounds` entries, each returning `t` on success. Run those entries in separate processes (using the same flat import rewrite beside `corpus.aln` when comparing against a flat reference tree).

To sanitize the C baseline, build with `-O1 -g -fsanitize=address,undefined -fno-omit-frame-pointer` in place of `-O2`, using the same `-lresolv -lcrypto -larchive` link flags (or `-l:libarchive.so.13` when only the Linux runtime is installed). Run it on the six emitted inputs, passing `archive.bin` for both ZIP modes and TAR.

## Recorded results

Alien had the lowest median wall time on all six workloads. The geometric mean against the faster of C and Go on each workload was **1.926x**. DNS remains Active WIP: the relative order changes with the statistic.

- [Nine rotated rounds](results.json) ran on CPU 100 of an AMD EPYC Genoa host. Both hardware threads were at least 98% idle during the three-second preflight. One-minute load moved from `8.73` to `9.59` during timing.
- All 27 arms passed their full-output SHA-256 checks before timing. Toolchains: Alien `-O2 --strict-types`, GCC 15.2.1 `-O2`, Go 1.27.4, Node v24.19.0 and Python 3.12.15. Node has no archive arm. C sanitizer runtimes were unavailable, so the sanitizer check was skipped.
- DNS median wall time favors Alien (`1.297x`), but Alien finished first against C in only three of nine rounds. The median of the nine paired C/Alien ratios is `0.983x`. The C median rose from `18.271 ms` in the previous capture to `23.660 ms` here; the overlapping samples do not establish a consistent win.
- TAR allocated `38,230,792 B` in the separate allocation check. This is not peak RSS.

### Wall times by workload

Times are medians with the full range in brackets. Ratios divide the rival median by the Alien median. The capture predates later DEFLATE changes; it is not a controlled before-and-after comparison.

- **`dns`** (Active WIP):
  - Alien: `18.237 ms` [17.734-29.509].
  - C: `23.660 ms` [17.116-27.950] (Alien `1.297x`).
  - Go: `50.227 ms` [45.274-77.994] (Alien `2.754x`).
  - Node: `301.259 ms` [296.633-529.991] (Alien `16.519x`).
  - Python: `508.610 ms` [491.275-820.536] (Alien `27.889x`).
- **`asn1`**:
  - Alien: `21.055 ms` [18.374-22.206].
  - C: `73.944 ms` [72.763-75.271] (Alien `3.512x`).
  - Go: `274.134 ms` [266.930-292.918] (Alien `13.020x`).
  - Node: `438.372 ms` [430.967-446.018] (Alien `20.820x`).
  - Python: `483.113 ms` [477.221-490.173] (Alien `22.945x`).
- **`http1`**:
  - Alien: `10.244 ms` [9.263-10.979].
  - C: `12.719 ms` [11.453-12.950] (Alien `1.242x`).
  - Go: `102.033 ms` [90.299-110.687] (Alien `9.960x`).
  - Node: `202.708 ms` [192.124-208.162] (Alien `19.788x`).
  - Python: `589.716 ms` [587.358-597.524] (Alien `57.566x`).
- **`tar`**:
  - Alien: `17.770 ms` [16.906-19.281].
  - C: `23.486 ms` [22.477-26.433] (Alien `1.322x`).
  - Go: `40.816 ms` [39.191-45.747] (Alien `2.297x`).
  - Python: `96.356 ms` [93.468-99.188] (Alien `5.422x`).
- **`zip-store`**:
  - Alien: `29.320 ms` [28.663-30.630].
  - C: `46.881 ms` [45.529-49.029] (Alien `1.599x`).
  - Go: `47.727 ms` [45.101-51.729] (Alien `1.628x`).
  - Python: `89.392 ms` [87.364-92.116] (Alien `3.049x`).
- **`zip-deflate`**:
  - Alien: `59.003 ms` [57.984-61.326].
  - C: `282.462 ms` [280.058-284.082] (Alien `4.787x`).
  - Go: `251.570 ms` [239.934-258.209] (Alien `4.264x`).
  - Python: `352.095 ms` [348.720-355.371] (Alien `5.967x`).
