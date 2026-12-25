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

Relative wall-time gains against the faster of C and Go on each workload:

- **Geometric mean:** **1.813x** faster.
- **ZIP DEFLATE:** **4.237x** faster than Go.
- **ASN.1:** **3.379x** faster than C.
- **ZIP store** (Active WIP): **1.441x** faster than C.
- **TAR:** **1.302x** faster than C.
- **HTTP/1:** **1.252x** faster than C by median wall time. The ranges overlap (Active WIP).
- **DNS** (Active WIP): **1.055x** faster than C.

Alien had the lowest median on all six workloads. It beat C and Go in every paired round except one DNS round and one HTTP/1 round, both won by C.

### Active WIP and limits

- **DNS is a narrow lead.** Alien beat C in eight of nine rounds, with a median paired ratio of `1.073x`. The sample ranges overlap. In the [previous capture](https://github.com/alienlang/alien/blob/d94edcea989/bench/netarch/results.json), Alien won only three of nine rounds and the median paired ratio was `0.983x`. One better capture does not settle the comparison.
- **ZIP store was slower than in the previous capture.** The Alien median rose `10.1%`, from `29.320 ms` to `32.271 ms`, while the C median fell `0.8%`. The lead over C narrowed from `1.599x` to `1.441x`. Alien CPU time also rose `9.8%`. The cause is not established.
- **ASN.1 and TAR also had higher Alien medians.** ASN.1 rose `5.3%` and TAR rose `4.4%`. Their C medians rose `1.3%` and `2.8%`. The sample ranges overlap between captures.
- **The geometric mean fell from `1.926x` to `1.813x`.** Most of that change comes from DNS, where the C median fell from `23.660 ms` to `18.751 ms`.
- **Comparisons between captures are not controlled.** They used different source revisions and logical CPUs, and their rounds were not interleaved. They neither prove nor rule out a code regression.

### Capture details

- [Nine rotated rounds](results.json) ran at [`b64d66d1927`](https://github.com/alienlang/alien/commit/b64d66d19270f259223b36dd0ad72f732b60d1e6) on CPU 144 of a shared 166-CPU AMD EPYC Genoa host. Both hardware threads were at least 98% idle during the three-second preflight. A check just after timing found them `91.7%` and `96.0%` idle, so background activity during the run cannot be ruled out. One-minute load moved from `8.10` to `9.88` during timing.
- All 27 arms matched the expected full-output SHA-256 before timing. The workloads, input hashes and output hashes match the previous capture.
- Toolchains: Alien `-O2 --strict-types`, GCC 15.2.1 `-O2`, Go 1.27.4, Node v24.19.0 and Python 3.12.15. Node has no archive arm. This run had no Alien reference arm. C sanitizer runtimes were unavailable, so the sanitizer check was skipped.
- TAR allocated `38,230,808 B` in the separate allocation check. This is not peak RSS.

### Wall times by workload

Times are medians with the full range in brackets. Ratios divide the rival median by the Alien median.

- **`dns`** (Active WIP):
  - vs C: **1.055x** faster (`18.751 ms` [17.999-24.408]).
  - vs Go: **2.590x** faster (`46.043 ms` [44.585-47.880]).
  - vs Node: **16.775x** faster (`298.246 ms` [292.698-306.527]).
  - vs Python: **27.624x** faster (`491.126 ms` [484.440-497.932]).
  - Alien time: `17.779 ms` [16.342-20.374].
- **`asn1`**:
  - vs C: **3.379x** faster (`74.881 ms` [73.390-75.251]).
  - vs Go: **12.729x** faster (`282.094 ms` [278.854-293.533]).
  - vs Node: **19.853x** faster (`439.967 ms` [434.420-446.661]).
  - vs Python: **21.946x** faster (`486.347 ms` [473.412-491.890]).
  - Alien time: `22.162 ms` [19.881-24.047].
- **`http1`**:
  - vs C: **1.252x** faster (`12.483 ms` [11.751-13.388]).
  - vs Go: **9.544x** faster (`95.175 ms` [94.079-100.704]).
  - vs Node: **19.729x** faster (`196.747 ms` [193.200-206.706]).
  - vs Python: **59.681x** faster (`595.158 ms` [590.775-604.619]).
  - Alien time: `9.972 ms` [9.610-11.866].
- **`tar`**:
  - vs C: **1.302x** faster (`24.148 ms` [21.262-26.735]).
  - vs Go: **2.232x** faster (`41.384 ms` [38.684-47.889]).
  - vs Python: **5.181x** faster (`96.089 ms` [92.377-103.426]).
  - Alien time: `18.545 ms` [17.942-19.686].
- **`zip-store`** (Active WIP):
  - vs C: **1.441x** faster (`46.488 ms` [45.441-51.093]).
  - vs Go: **1.517x** faster (`48.952 ms` [47.090-54.586]).
  - vs Python: **2.828x** faster (`91.262 ms` [86.906-100.279]).
  - Alien time: `32.271 ms` [30.369-35.271].
- **`zip-deflate`**:
  - vs C: **4.808x** faster (`283.410 ms` [280.657-300.103]).
  - vs Go: **4.237x** faster (`249.776 ms` [242.841-258.940]).
  - vs Python: **6.048x** faster (`356.499 ms` [351.330-386.840]).
  - Alien time: `58.945 ms` [56.242-61.486].
