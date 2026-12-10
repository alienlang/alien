#!/bin/sh
# External-process smoke tests also compare the native binaries against a
# literal wire-format fixture and POSIX exit statuses, independently of Alien.
set -eu

bins=${1:-build/aln}
engine=${2:-ext/ml/build/alien-recsys-e2e}
rtlib=${3:-ext/ml/build}
compiler=${4:-build/alien}
ckpt=$bins/aln_ckpt_tool
score=$bins/aln_scorecard_report
runner=$bins/aln_recsys_runner
serve=$bins/aln_serve_daemon
for tool in "$ckpt" "$score" "$runner" "$engine" "$serve" "$bins/aln_serve_engine"; do
    if [ ! -x "$tool" ]; then
        printf '[FAIL] missing executable: %s\n' "$tool" >&2
        exit 1
    fi
done
for tool in awk cat chmod cmp cp dirname grep kill ln mkfifo mktemp ps rm sed sleep timeout tr truncate; do
    if ! command -v "$tool" >/dev/null 2>&1; then
        printf '[FAIL] native tools require %s\n' "$tool" >&2
        exit 1
    fi
done

tmp=$(mktemp -d)
daemon_pids=
engine_pids=
# Kill any paused engine that is still a child of one of our servers (never a recycled pid), then the servers.
cleanup() {
    for p in $engine_pids; do
        parent=$(ps -o ppid= -p "$p" 2>/dev/null | tr -d " ") || parent=
        for d in $daemon_pids; do
            if [ -n "$parent" ] && [ "$parent" = "$d" ]; then kill -KILL "$p" 2>/dev/null || :; fi
        done
    done
    for p in $daemon_pids; do kill "$p" 2>/dev/null || :; done
    rm -rf -- "$tmp"
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM

fail() { printf '[FAIL] %s\n' "$*" >&2; exit 1; }
expect_status() {
    expected=$1
    shift
    observed=0
    timeout 30 "$@" || observed=$?
    [ "$observed" -eq "$expected" ] || fail "expected status $expected, got $observed: $*"
}

# Unsorted tensor names, an empty tensor, a scalar, and arbitrary binary bytes.
manifest='[{"bytes":4,"dtype":"BF16","name":"z","offset":0,"rank":1,"shape":[2]},{"bytes":0,"dtype":"U8","name":"empty","offset":4,"rank":2,"shape":[0,4]},{"bytes":1,"dtype":"U8","name":"a","offset":4,"rank":0,"shape":[]}]'
printf '%s\n' "$manifest" > "$tmp/in.json"
printf '\000\377\001\015\200' > "$tmp/in.bin"
timeout 30 "$ckpt" inspect "$tmp/in.json" > "$tmp/inspect.json"
grep -Fq '"payload_bytes":5' "$tmp/inspect.json"
timeout 30 "$ckpt" to-safetensors "$tmp/in.json" "$tmp/in.bin" "$tmp/model.safetensors"
timeout 30 "$ckpt" inspect "$tmp/model.safetensors" > "$tmp/safe.json"
grep -Fq '"format":"safetensors"' "$tmp/safe.json"
grep -Fq '"payload_bytes":5' "$tmp/safe.json"
timeout 30 "$ckpt" from-safetensors "$tmp/model.safetensors" "$tmp/out.json" "$tmp/out.bin"
cmp "$tmp/in.bin" "$tmp/out.bin"
cmp "$tmp/in.json" "$tmp/out.json"
timeout 30 "$ckpt" verify "$tmp/in.bin" "$tmp/out.bin" > "$tmp/verify.json"
grep -Fq '"status":"PASS"' "$tmp/verify.json"
grep -Fq '"max_byte_diff":0' "$tmp/verify.json"
timeout 30 "$ckpt" to-safetensors "$tmp/out.json" "$tmp/out.bin" "$tmp/again.safetensors"
cmp "$tmp/model.safetensors" "$tmp/again.safetensors"

write_frame() {
    header=$1
    pad=$(( (8 - ${#header} % 8) % 8 ))
    header_len=$(( ${#header} + pad ))
    printf '%b' "\\0$(printf '%03o' "$header_len")\\000\\000\\000\\000\\000\\000\\000"
    printf '%s' "$header"
    while [ "$pad" -gt 0 ]; do printf ' '; pad=$((pad - 1)); done
    printf '\052'
}

# Independent frame: scalar U8 tensor, one payload byte, and global metadata.
write_frame '{"x":{"dtype":"U8","shape":[],"data_offsets":[0,1]},"__metadata__":{"format":"demo"}}' > "$tmp/literal.safetensors"
ln -s literal.safetensors "$tmp/symlink.safetensors"
timeout 30 "$ckpt" from-safetensors "$tmp/symlink.safetensors" "$tmp/literal.json" "$tmp/literal.bin"
write_frame '{"x":{"dtype":"U8","shape":[],"data_offsets":[0,1]},"__metadata__":null}' > "$tmp/null-meta.safetensors"
timeout 30 "$ckpt" inspect "$tmp/null-meta.safetensors" > /dev/null
printf '\052' > "$tmp/scalar.bin"
cmp "$tmp/scalar.bin" "$tmp/literal.bin"
grep -Fq '"__metadata__":{"format":"demo"}' "$tmp/literal.json"
timeout 30 "$ckpt" to-safetensors "$tmp/literal.json" "$tmp/literal.bin" "$tmp/repacked.safetensors"
timeout 30 "$ckpt" inspect "$tmp/repacked.safetensors" > "$tmp/repacked.json"
grep -Fq '"__metadata__":{"format":"demo"}' "$tmp/repacked.json"
timeout 30 "$ckpt" verify "$tmp/scalar.bin" "$tmp/literal.bin" > "$tmp/known.json"
grep -Fq '"fnv1a32_a":789356349' "$tmp/known.json"

# A changed byte, a length mismatch, truncated header and overwritten output.
printf '\000\377\001\015\177' > "$tmp/bad.bin"
expect_status 1 "$ckpt" verify "$tmp/in.bin" "$tmp/bad.bin" > "$tmp/mismatch.json"
grep -Fq '"max_byte_diff":1' "$tmp/mismatch.json"
expect_status 1 "$ckpt" verify "$tmp/in.bin" "$tmp/scalar.bin" > /dev/null
printf '\377\377\377\377\377\377\377\377' > "$tmp/bad.safetensors"
expect_status 2 "$ckpt" inspect "$tmp/bad.safetensors" > /dev/null 2>&1
expect_status 2 "$ckpt" to-safetensors "$tmp/in.json" "$tmp/in.bin" "$tmp/in.bin" > /dev/null 2>&1
cmp "$tmp/in.bin" "$tmp/out.bin"
expect_status 2 "$ckpt" from-safetensors "$tmp/model.safetensors" "$tmp/in.json" "$tmp/unpublished.bin" > /dev/null 2>&1
[ ! -e "$tmp/unpublished.bin" ] || fail 'partial output was not cleaned up'

# A malformed layout must fail before creating any destination.
printf '%s\n' '[{"bytes":1,"dtype":"U8","name":"x","offset":1,"rank":0,"shape":[]}]' > "$tmp/gap.json"
expect_status 2 "$ckpt" to-safetensors "$tmp/gap.json" "$tmp/in.bin" "$tmp/gap.safetensors" > /dev/null 2>&1
[ ! -e "$tmp/gap.safetensors" ] || fail 'created output for invalid layout'
# Exercise conversion with more tensor rows than a conventional vararg ABI supports.
awk 'BEGIN {printf "["; for (i=0;i<4096;i++) printf "%s{\"name\":\"t%d\",\"dtype\":\"U8\",\"rank\":1,\"shape\":[0],\"bytes\":0,\"offset\":0}", i ? "," : "", i; print "]"}' > "$tmp/many.json"
: > "$tmp/empty.bin"
timeout 30 "$ckpt" to-safetensors "$tmp/many.json" "$tmp/empty.bin" "$tmp/many.safetensors"
timeout 30 "$ckpt" from-safetensors "$tmp/many.safetensors" "$tmp/many-out.json" "$tmp/many-out.bin"
grep -Fq '"name":"t4095"' "$tmp/many-out.json"
cmp "$tmp/empty.bin" "$tmp/many-out.bin"
# A header beyond the 64 MiB runtime string limit fails with an explicit message, not a read error.
printf '\010\000\000\004\000\000\000\000' > "$tmp/huge-header.safetensors"
truncate -s 67108880 "$tmp/huge-header.safetensors"
expect_status 2 "$ckpt" inspect "$tmp/huge-header.safetensors" > /dev/null 2> "$tmp/huge-header.err"
grep -Fq '64 MiB' "$tmp/huge-header.err"

# 256B aligned/padded byte_offset/nbytes manifest with all lowercase dtype aliases,
# unsorted tensor rows, empty and scalar tensors, optional rank, and metadata.
padded_manifest='{"alignment":256,"__metadata__":{"suite":"aligned"},"tensors":[{"name":"t_fp8e5m2","dtype":"fp8_e5m2","shape":[2],"byte_offset":1792,"nbytes":2},{"name":"t_bf16","dtype":"bfloat16","shape":[2],"byte_offset":0,"nbytes":4},{"name":"t_f32","dtype":"float32","rank":2,"shape":[1,2],"byte_offset":256,"nbytes":8},{"name":"t_f16","dtype":"float16","shape":[3],"byte_offset":512,"nbytes":6},{"name":"t_empty","dtype":"uint8","shape":[0,4],"byte_offset":768,"nbytes":0},{"name":"t_i32","dtype":"int32","shape":[1],"byte_offset":768,"nbytes":4},{"name":"t_i64","dtype":"int64","shape":[1],"byte_offset":1024,"nbytes":8},{"name":"t_u8","dtype":"uint8","shape":[],"byte_offset":1280,"nbytes":1},{"name":"t_fp8e4m3","dtype":"fp8_e4m3","shape":[3],"byte_offset":1536,"nbytes":3}]}'
printf '%s\n' "$padded_manifest" > "$tmp/padded.json"
LC_ALL=C awk 'BEGIN {
    split("0 256 512 768 1024 1280 1536 1792", offs, " ");
    split("4 8 6 4 8 1 3 2", lens, " ");
    for (i = 0; i < 2048; i++) b[i] = 170;
    v = 1;
    for (k = 1; k <= 8; k++) {
        o = offs[k] + 0; n = lens[k] + 0;
        for (j = 0; j < n; j++) {
            b[o + j] = (v * 37) % 256;
            v++;
        }
    }
    b[0] = 0; b[1] = 255;
    for (i = 0; i < 2048; i++) printf "%c", b[i];
}' > "$tmp/padded.bin"
LC_ALL=C awk 'BEGIN {
    split("4 8 6 4 8 1 3 2", lens, " ");
    v = 1; idx = 0;
    for (k = 1; k <= 8; k++) {
        n = lens[k] + 0;
        for (j = 0; j < n; j++) {
            x = (v * 37) % 256;
            if (idx == 0) x = 0;
            if (idx == 1) x = 255;
            printf "%c", x;
            v++; idx++;
        }
    }
}' > "$tmp/padded-tight.bin"
timeout 30 "$ckpt" inspect "$tmp/padded.json" > "$tmp/padded-inspect.json"
grep -Fq '"format":"ALNCKPT"' "$tmp/padded-inspect.json"
grep -Fq '"payload_bytes":36' "$tmp/padded-inspect.json"
grep -Fq '"__metadata__":{"suite":"aligned"}' "$tmp/padded-inspect.json"
for dt in '"BF16"' '"F32"' '"F16"' '"I32"' '"I64"' '"U8"' '"F8_E4M3"' '"F8_E5M2"'; do
    grep -Fq "\"dtype\":$dt" "$tmp/padded-inspect.json" || fail "missing normalized dtype $dt in inspect"
done
timeout 30 "$ckpt" to-safetensors "$tmp/padded.json" "$tmp/padded.bin" "$tmp/padded.safetensors"
timeout 30 "$ckpt" inspect "$tmp/padded.safetensors" > "$tmp/padded-safe.json"
grep -Fq '"format":"safetensors"' "$tmp/padded-safe.json"
grep -Fq '"payload_bytes":36' "$tmp/padded-safe.json"
grep -Fq '"__metadata__":{"suite":"aligned"}' "$tmp/padded-safe.json"
timeout 30 "$ckpt" from-safetensors "$tmp/padded.safetensors" "$tmp/padded-out.json" "$tmp/padded-out.bin"
cmp "$tmp/padded-tight.bin" "$tmp/padded-out.bin"
timeout 30 "$ckpt" verify "$tmp/padded-tight.bin" "$tmp/padded-out.bin" > "$tmp/padded-verify.json"
grep -Fq '"status":"PASS"' "$tmp/padded-verify.json"
grep -Fq '"max_byte_diff":0' "$tmp/padded-verify.json"
timeout 30 "$ckpt" to-safetensors "$tmp/padded-out.json" "$tmp/padded-out.bin" "$tmp/padded-again.safetensors"
cmp "$tmp/padded.safetensors" "$tmp/padded-again.safetensors"

# Unpadded tail (exact end of last tensor at byte 1794) produces identical safetensors.
cat "$tmp/padded.bin" > "$tmp/padded-exact.bin"
truncate -s 1794 "$tmp/padded-exact.bin"
timeout 30 "$ckpt" to-safetensors "$tmp/padded.json" "$tmp/padded-exact.bin" "$tmp/padded-exact.safetensors"
cmp "$tmp/padded.safetensors" "$tmp/padded-exact.safetensors"

# Legacy tight manifest also accepts lowercase dtype aliases and normalizes them.
printf '%s\n' '[{"name":"w","dtype":"bfloat16","rank":1,"shape":[2],"bytes":4,"offset":0},{"name":"q","dtype":"fp8_e4m3","rank":1,"shape":[1],"bytes":1,"offset":4}]' > "$tmp/legacy-lower.json"
timeout 30 "$ckpt" to-safetensors "$tmp/legacy-lower.json" "$tmp/in.bin" "$tmp/legacy-lower.safetensors"
timeout 30 "$ckpt" from-safetensors "$tmp/legacy-lower.safetensors" "$tmp/legacy-lower-out.json" "$tmp/legacy-lower-out.bin"
cmp "$tmp/in.bin" "$tmp/legacy-lower-out.bin"
grep -Fq '"dtype":"BF16"' "$tmp/legacy-lower-out.json"
grep -Fq '"dtype":"F8_E4M3"' "$tmp/legacy-lower-out.json"

# Multi-chunk (> 1 MiB) slice streaming from a 256B-padded payload strips the gap cleanly.
printf '%s\n' '[{"name":"head","dtype":"uint8","shape":[4],"byte_offset":0,"nbytes":4},{"name":"big","dtype":"uint8","shape":[1048580],"byte_offset":256,"nbytes":1048580}]' > "$tmp/stream.json"
LC_ALL=C awk 'BEGIN {
    printf "%c%c%c%c", 11, 22, 33, 44;
    for (i = 0; i < 252; i++) printf "%c", 170;
    s = "";
    for (i = 0; i < 256; i++) s = s sprintf("%c", (i * 7 + 3) % 256);
    for (k = 0; k < 4096; k++) printf "%s", s;
    printf "%c%c%c%c", 99, 88, 77, 66;
    for (i = 0; i < 252; i++) printf "%c", 170;
}' > "$tmp/stream.bin"
LC_ALL=C awk 'BEGIN {
    printf "%c%c%c%c", 11, 22, 33, 44;
    s = "";
    for (i = 0; i < 256; i++) s = s sprintf("%c", (i * 7 + 3) % 256);
    for (k = 0; k < 4096; k++) printf "%s", s;
    printf "%c%c%c%c", 99, 88, 77, 66;
}' > "$tmp/stream-expected.bin"
timeout 30 "$ckpt" to-safetensors "$tmp/stream.json" "$tmp/stream.bin" "$tmp/stream.safetensors"
timeout 30 "$ckpt" from-safetensors "$tmp/stream.safetensors" "$tmp/stream-out.json" "$tmp/stream-out.bin"
cmp "$tmp/stream-expected.bin" "$tmp/stream-out.bin"

# Malformed padded/legacy manifests must fail with status 2 and leave no destination file.
reject_to_safe() {
    case_name=$1
    json_body=$2
    bin_path=$3
    printf '%s\n' "$json_body" > "$tmp/bad-$case_name.json"
    expect_status 2 "$ckpt" to-safetensors "$tmp/bad-$case_name.json" "$bin_path" "$tmp/bad-$case_name.safetensors" > /dev/null 2>&1
    [ ! -e "$tmp/bad-$case_name.safetensors" ] || fail "created output for malformed case: $case_name"
}

# Overlaps: partial overlap across 256B boundary, duplicate offset, empty inside tensor.
reject_to_safe overlap-span '[{"name":"a","dtype":"uint8","shape":[300],"byte_offset":0,"nbytes":300},{"name":"b","dtype":"uint8","shape":[4],"byte_offset":256,"nbytes":4}]' "$tmp/padded.bin"
reject_to_safe overlap-same '[{"name":"a","dtype":"uint8","shape":[4],"byte_offset":256,"nbytes":4},{"name":"b","dtype":"uint8","shape":[4],"byte_offset":256,"nbytes":4}]' "$tmp/padded.bin"
reject_to_safe overlap-empty '[{"name":"a","dtype":"uint8","shape":[300],"byte_offset":0,"nbytes":300},{"name":"e","dtype":"uint8","shape":[0],"byte_offset":256,"nbytes":0}]' "$tmp/padded.bin"

# Bounds: truncated weights, empty tensor past EOF, negative offset/nbytes, offset+nbytes overflow.
cat "$tmp/padded.bin" > "$tmp/padded-short.bin"
truncate -s 1793 "$tmp/padded-short.bin"
expect_status 2 "$ckpt" to-safetensors "$tmp/padded.json" "$tmp/padded-short.bin" "$tmp/bad-short.safetensors" > /dev/null 2>&1
[ ! -e "$tmp/bad-short.safetensors" ] || fail 'created output for truncated padded payload'
cat "$tmp/padded.bin" > "$tmp/padded-long.bin"
truncate -s 2049 "$tmp/padded-long.bin"
expect_status 2 "$ckpt" to-safetensors "$tmp/padded.json" "$tmp/padded-long.bin" "$tmp/bad-long.safetensors" > /dev/null 2>&1
[ ! -e "$tmp/bad-long.safetensors" ] || fail 'created output for oversized padded payload'
reject_to_safe oob-empty '[{"name":"a","dtype":"uint8","shape":[4],"byte_offset":0,"nbytes":4},{"name":"e","dtype":"uint8","shape":[0],"byte_offset":256,"nbytes":0}]' "$tmp/in.bin"
reject_to_safe neg-offset '[{"name":"a","dtype":"uint8","shape":[1],"byte_offset":-256,"nbytes":1}]' "$tmp/padded.bin"
reject_to_safe neg-nbytes '[{"name":"a","dtype":"uint8","shape":[1],"byte_offset":0,"nbytes":-1}]' "$tmp/padded.bin"
reject_to_safe overflow-sum '[{"name":"a","dtype":"uint8","shape":[4],"byte_offset":1125899906842624,"nbytes":4}]' "$tmp/padded.bin"

# Unaligned byte_offset in padded manifest.
reject_to_safe unaligned-mid '[{"name":"a","dtype":"uint8","shape":[4],"byte_offset":0,"nbytes":4},{"name":"b","dtype":"uint8","shape":[4],"byte_offset":16,"nbytes":4}]' "$tmp/padded.bin"
reject_to_safe unaligned-start '[{"name":"a","dtype":"uint8","shape":[1],"byte_offset":1,"nbytes":1}]' "$tmp/padded.bin"

# Shape/size/rank mismatches and shape overflow.
reject_to_safe bad-size-bf16 '[{"name":"a","dtype":"bfloat16","shape":[2],"byte_offset":0,"nbytes":8}]' "$tmp/padded.bin"
reject_to_safe bad-size-fp8 '[{"name":"a","dtype":"fp8_e4m3","shape":[3],"byte_offset":0,"nbytes":6}]' "$tmp/padded.bin"
reject_to_safe bad-rank '[{"name":"a","dtype":"float32","rank":2,"shape":[2],"byte_offset":0,"nbytes":8}]' "$tmp/padded.bin"
reject_to_safe shape-overflow '[{"name":"a","dtype":"uint8","shape":[1000000000,1000000000],"byte_offset":0,"nbytes":1}]' "$tmp/padded.bin"

# Duplicate names and reserved __metadata__ tensor name.
reject_to_safe dup-name '[{"name":"dup","dtype":"bfloat16","shape":[2],"byte_offset":0,"nbytes":4},{"name":"dup","dtype":"bfloat16","shape":[2],"byte_offset":256,"nbytes":4}]' "$tmp/padded.bin"
reject_to_safe reserved-name '[{"name":"__metadata__","dtype":"uint8","shape":[1],"byte_offset":0,"nbytes":1}]' "$tmp/padded.bin"

# Mixed schema keys, mixed rows, unsupported dtype, legacy trailing bytes, and lowercase safetensors dtype.
reject_to_safe mix-row-keys '[{"name":"a","dtype":"uint8","shape":[1],"offset":0,"nbytes":1}]' "$tmp/padded.bin"
reject_to_safe dup-offset-keys '[{"name":"a","dtype":"uint8","shape":[1],"offset":0,"byte_offset":0,"nbytes":1}]' "$tmp/padded.bin"
reject_to_safe mix-manifest-modes '[{"name":"a","dtype":"uint8","rank":1,"shape":[4],"offset":0,"bytes":4},{"name":"b","dtype":"uint8","shape":[4],"byte_offset":256,"nbytes":4}]' "$tmp/padded.bin"
reject_to_safe bad-dtype '[{"name":"a","dtype":"float128","shape":[1],"byte_offset":0,"nbytes":16}]' "$tmp/padded.bin"
printf '\000\377\001\015\200\000' > "$tmp/in-extra.bin"
expect_status 2 "$ckpt" to-safetensors "$tmp/in.json" "$tmp/in-extra.bin" "$tmp/bad-legacy-extra.safetensors" > /dev/null 2>&1
[ ! -e "$tmp/bad-legacy-extra.safetensors" ] || fail 'created output for legacy payload with extra bytes'
write_frame '{"x":{"dtype":"uint8","shape":[],"data_offsets":[0,1]}}' > "$tmp/bad-safe-dtype.safetensors"
expect_status 2 "$ckpt" inspect "$tmp/bad-safe-dtype.safetensors" > /dev/null 2>&1

printf '[PASS] checkpoint round trip, independent frame, and rejection cases\n'

# Read both repeated and positional input paths, normalize units, and apply gates.
printf '%s\n' '{"suite":"synthetic","gates":{"min_speedup":1.25,"max_p95_ms":3},"rows":[{"id":"fast","p50_ms":2,"p95_ms":2.5,"baseline_ms":4,"qps":500,"hbm_gbs":128,"parity_ok":true}]}' > "$tmp/card-a.json"
printf '%s\n' '{"suite":"synthetic","rows":[{"id":"other","p50_us":1000,"baseline_ms":2,"qps":1000,"hbm_gbs":64,"parity_ok":true}]}' > "$tmp/card-b.json"
timeout 30 "$score" "--in=$tmp/card-a.json" "--in=$tmp/card-b.json" "--out-md=$tmp/report.md" "--out-json=$tmp/report.json"
grep -Eq '"overall_status"[[:space:]]*:[[:space:]]*"PASS"' "$tmp/report.json"
grep -Eq '"total_rows"[[:space:]]*:[[:space:]]*2' "$tmp/report.json"
grep -Fq 'fast' "$tmp/report.md"
grep -Fq 'other' "$tmp/report.md"
timeout 30 "$score" "$tmp/card-a.json" "$tmp/card-b.json" "--out-json=$tmp/positional.json" > /dev/null
printf '%s\n' '{"rows":[{"id":"regression","p50_ms":2,"baseline_ms":1,"parity_ok":false}]}' > "$tmp/card-fail.json"
expect_status 1 "$score" "$tmp/card-fail.json" "--out-json=$tmp/failed.json" > /dev/null
grep -Eq '"overall_status"[[:space:]]*:[[:space:]]*"FAIL"' "$tmp/failed.json"
# Measurements and row-local limits must never weaken applicable gates.
printf '%s\n' '{"gates":{"max_abs_err":0.001},"rows":[{"id":"bad-parity","p50_ms":1,"parity_ok":true,"max_abs_err":0.5}]}' > "$tmp/card-parity.json"
expect_status 1 "$score" "$tmp/card-parity.json" "--out-json=$tmp/parity.json" > /dev/null
grep -Eq '"overall_status"[[:space:]]*:[[:space:]]*"FAIL"' "$tmp/parity.json"
printf '%s\n' '{"rows":[{"id":"slow","p50_ms":20,"p95_ms":50,"baseline_ms":10,"parity_ok":true,"gates":{"min_speedup":0.1,"max_p95_ms":100}}]}' > "$tmp/card-loose.json"
expect_status 1 "$score" "$tmp/card-loose.json" --min-speedup=1.5 --max-p95-ms=5.0 "--out-json=$tmp/loose.json" > /dev/null
grep -Eq '"overall_status"[[:space:]]*:[[:space:]]*"FAIL"' "$tmp/loose.json"
printf '%s\n' '{"rows":[{"id":"invalid-hbm","p50_ms":2,"parity_ok":true,"hbm_pct":500}]}' > "$tmp/card-hbm.json"
expect_status 1 "$score" "$tmp/card-hbm.json" --min-hbm-pct=90.0 "--out-json=$tmp/hbm.json" > /dev/null
grep -Eq '"overall_status"[[:space:]]*:[[:space:]]*"FAIL"' "$tmp/hbm.json"
# Explicit false is distinct from missing, even when presence is optional.
printf '%s\n' '{"gates":{"require_parity":false},"rows":[{"id":"no-parity","p50_ms":1,"parity_ok":false,"top1_exact":false}]}' > "$tmp/card-explicit-false.json"
expect_status 1 "$score" "$tmp/card-explicit-false.json" "--out-md=$tmp/false.md" "--out-json=$tmp/false.json" > /dev/null
grep -Fq 'parity_failed' "$tmp/false.json"
grep -Eq '"ok"[[:space:]]*:[[:space:]]*false' "$tmp/false.json"
grep -Eq '"top1_exact"[[:space:]]*:[[:space:]]*false' "$tmp/false.json"
printf '%s\n' '{"gates":{"require_parity":false},"rows":[{"id":"parity-omitted","p50_ms":1}]}' > "$tmp/card-omitted.json"
timeout 30 "$score" "$tmp/card-omitted.json" --quiet
# A passing alias cannot conceal a second explicit, failing measurement.
printf '%s\n' '{"rows":[{"id":"parity-conflict","p50_ms":1,"parity":{"ok":true},"parity_ok":false},{"id":"latency-conflict","p50_ms":1,"p95_ms":1,"latency":{"p95_ms":50},"parity_ok":true}]}' > "$tmp/card-conflict.json"
expect_status 1 "$score" "$tmp/card-conflict.json" "--out-json=$tmp/conflict.json" > /dev/null
grep -Eq '"failed_rows"[[:space:]]*:[[:space:]]*2' "$tmp/conflict.json"
# An unrepresentable max_errors gate is malformed input (status 2), never an uncaught crash.
printf '%s\n' '{"gates":{"max_errors":100000000000000000000},"rows":[{"id":"a","p50_ms":1,"parity_ok":true}]}' > "$tmp/card-bigint.json"
expect_status 2 "$score" "$tmp/card-bigint.json" "--out-json=$tmp/bigint.json" > /dev/null 2> "$tmp/bigint.err"
grep -Fq 'gate_out_of_range:max_errors' "$tmp/bigint.err"
[ ! -e "$tmp/bigint.json" ] || fail 'wrote a report for an invalid gate'
# A positive microsecond latency that underflows to 0 ms after scaling is non-positive.
printf '%s\n' '{"rows":[{"id":"zero","p50_us":5e-324,"qps":100,"parity_ok":true}]}' > "$tmp/card-zero.json"
expect_status 1 "$score" "$tmp/card-zero.json" "--out-json=$tmp/zero.json" > /dev/null
grep -Fq 'non_positive:p50_us' "$tmp/zero.json"
# Untrusted strings render as literal Markdown: no raw HTML, live links, or code-span breakout.
printf '%s\n' '{"title":"T <script>x</script> [l](javascript:x)","rows":[{"id":"a` <img src=x> `b","p50_ms":1,"qps":5,"parity_ok":true,"status":"<b>bad</b>"}]}' > "$tmp/card-md.json"
expect_status 1 "$score" "$tmp/card-md.json" "--out-md=$tmp/md.md" > /dev/null
! grep -Eq '(^|[^\\])<(script|b)>' "$tmp/md.md" || fail 'raw HTML in Markdown report'
! grep -Eq '(^|[^\\])\]\(javascript' "$tmp/md.md" || fail 'live link in Markdown report'
! grep -Fq 'a` <img' "$tmp/md.md" || fail 'row id escaped its code span'
printf '[PASS] scorecard multi-file aggregation and failure gating\n'

# Real native engine CPU checks (not a GPU run).
timeout 30 "$runner" "--engine=$engine" --self-test-cpu --json > "$tmp/cpu.json"
grep -Eq '"passed"[[:space:]]*:[[:space:]]*true' "$tmp/cpu.json"
printf '[PASS] recommender engine CPU self-test\n'

# A fake launcher tests the GPU-independent sweep and threshold plumbing.
# Print to the requested JSON file, exactly like the real engine does.
fake="$tmp/fake engine"
cat > "$fake" <<'EOF'
#!/bin/sh
for arg do
    case "$arg" in
        --out-json=*) out=${arg#--out-json=} ;;
        --batch=*) batch=${arg#--batch=} ;;
        --mode=*) mode=${arg#--mode=} ;;
    esac
done
case "${mode-}:${batch-}" in
    train:8|train:16|serve:8|serve:16) ;;
    *) exit 7 ;;
esac
printf '%s\n' '{"compile_startup_ms":20,"steady_step_ms":1.1,"p50_ms":1,"p95_ms":1.5,"qps_global":1500,"peak_hbm_gb":0.5,"cpu_util_cores":1,"per_task_loss":[0.1,0.2,0.3],"per_task_ne":[null,0.9,1.0],"per_task_cal":[null,0.9,1.0],"per_task_ctr":[0.1,0.2,0.3],"fp8_active":false,"world_size":1}' > "${out:?missing --out-json}"
EOF
chmod +x "$fake"
timeout 30 "$runner" "--engine=$fake" --mode=sweep --batches=8,16 --max-p95-ms=2 --json > "$tmp/sweep.json"
grep -Eq '"checks_passed"[[:space:]]*:[[:space:]]*4' "$tmp/sweep.json"
expect_status 1 "$runner" "--engine=$fake" --mode=serve --max-p95-ms=1 --json > "$tmp/slow.json"
grep -Eq '"checks_failed"[[:space:]]*:[[:space:]]*1' "$tmp/slow.json"
expect_status 1 "$runner" "--engine=$fake" --mode=serve --dtypes=fp8 --json > "$tmp/unsupported-fp8.json"
grep -Eq '"checks_failed"[[:space:]]*:[[:space:]]*1' "$tmp/unsupported-fp8.json"
expect_status 1 "$runner" "--engine=$fake" --mode=train --batches=9 --json > "$tmp/child-failure.json"
grep -Eq '"exit_code"[[:space:]]*:[[:space:]]*7' "$tmp/child-failure.json"
# Telemetry nested deeper than the report can embed fails its check instead of crashing the encoder.
deepjson="$tmp/deep-telemetry.json"
awk 'BEGIN {printf "{\"compile_startup_ms\":20,\"steady_step_ms\":1.1,\"p50_ms\":1,\"p95_ms\":1.5,\"qps_global\":1500,\"peak_hbm_gb\":0.5,\"cpu_util_cores\":1,\"per_task_loss\":[0.1,0.2,0.3],\"per_task_ne\":[null,0.9,1.0],\"per_task_cal\":[null,0.9,1.0],\"per_task_ctr\":[0.1,0.2,0.3],\"fp8_active\":false,\"world_size\":1,\"extra\":"; for (i=0;i<126;i++) printf "["; for (i=0;i<126;i++) printf "]"; print "}"}' > "$deepjson"
deepfake="$tmp/deep engine"
cat > "$deepfake" <<DEEP
#!/bin/sh
for arg do
    case "\$arg" in
        --out-json=*) out=\${arg#--out-json=} ;;
    esac
done
cat '$deepjson' > "\${out:?missing --out-json}"
DEEP
chmod +x "$deepfake"
expect_status 1 "$runner" "--engine=$deepfake" --mode=serve --json > "$tmp/deep.out"
grep -Fq 'telemetry JSON nesting exceeds 64 levels' "$tmp/deep.out"
grep -Eq '"checks_failed"[[:space:]]*:[[:space:]]*1' "$tmp/deep.out"
printf '[PASS] recommender sweep, threshold gate, and child exit status\n'

# ---------------------------------------------------------------------------
# Model server: live loopback CPU smoke of every endpoint through the
# dependency-free client subcommand (no curl needed).
# ---------------------------------------------------------------------------
fixtures=$(dirname "$0")/fixtures
cp "$fixtures/serve_mlp_v1.json" "$tmp/demo.json"
LD_LIBRARY_PATH=$rtlib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}
export LD_LIBRARY_PATH

# start_server LOG ARGS...: starts the daemon in the background and sets port and daemon_pid.
start_server() {
    log=$1
    shift
    "$serve" "$@" > "$log.out" 2> "$log.err" &
    daemon_pid=$!
    daemon_pids="$daemon_pids $daemon_pid"
    i=0
    while ! grep -q '^LISTENING ' "$log.out" 2>/dev/null; do
        i=$((i + 1))
        if [ "$i" -gt 300 ] || ! kill -0 "$daemon_pid" 2>/dev/null; then
            cat "$log.err" >&2
            fail "model server did not start: $*"
        fi
        sleep 0.1
    done
    grep -q '^LISTENING 127\.0\.0\.1:' "$log.out" || fail 'model server did not bind loopback by default'
    port=$(sed -n 's/^LISTENING 127\.0\.0\.1:\([0-9]*\).*/\1/p' "$log.out")
}
stop_server() {
    kill "$daemon_pid" 2>/dev/null || :
    wait "$daemon_pid" 2>/dev/null || :
}
# call OUT ARGS...: one client request; OUT holds `STATUS <code>` then the body.
call() {
    out=$1
    shift
    timeout 60 "$serve" client --port "$port" "$@" > "$out" || fail "client failed: $*"
}
expect_http() {
    code=$1
    out=$2
    shift 2
    call "$out" "$@"
    grep -qx "STATUS $code" "$out" || { cat "$out" >&2; fail "expected HTTP $code: $*"; }
}
predict() {
    expect_http "$1" "$tmp/http.out" --method POST --path "/predict/$2" --body "$3"
}

start_server "$tmp/srv" --model "demo=$tmp/demo.json" --model "logit=$fixtures/serve_mlp_sigmoid.json" \
    --backend=cpu --port 0 --max-batch-rows 4 --max-batch-delay-ms 300 --max-queue-rows 64 --request-timeout-ms 1500 \
    --engine-timeout-ms 3000
expect_http 200 "$tmp/health.out" --path /health
grep -Fq '"status":"ok"' "$tmp/health.out"
grep -Fq '"device":"cpu"' "$tmp/health.out"
grep -Fq '{"input_dim":3,"name":"demo","output_dim":2,"version":1}' "$tmp/health.out"
predict 200 demo '{"inputs":[[1,2,3],[4,5,6]]}'
grep -Fqx '{"model":"demo","version":1,"outputs":[[9.0,5.5],[21.0,11.5]]}' "$tmp/http.out"
predict 200 demo '{"inputs":[3, 0.5, 1.0]}'
grep -Fqx '{"model":"demo","version":1,"outputs":[[9.0,5.5]]}' "$tmp/http.out"
predict 200 logit '{"inputs":[[0,0],[1,-1]]}'
grep -Fqx '{"model":"logit","version":1,"outputs":[[0.5],[0.5]]}' "$tmp/http.out"
for bad in '{"inputs":[1,2]}' '{"inputs":[[1,2,3],[1,2]]}' '{"inputs":[1,true,3]}' '{"inputs":[1,"2",3]}' \
    '{"inputs":[1,null,3]}' '{"inputs":[[[1,2,3]]]}' '{"inputs":[1e39,0,0]}' '{"inputs":[]}' '[1,2,3]' \
    '{"inputs":[1,2,3],"model_path":"/tmp/x"}' '{"inputs":[[1,2,3],[1,2,3],[1,2,3],[1,2,3],[1,2,3]]}' '{"inputs":' ''; do
    predict 400 demo "$bad"
    grep -Fq '"error":' "$tmp/http.out" || fail "missing error body for $bad"
done
predict 422 demo '{"inputs":[3e38,3e38,3e38]}'
grep -Fq 'non-finite' "$tmp/http.out"
predict 404 missing '{"inputs":[1,2,3]}'
predict 404 'demo/../demo' '{"inputs":[1,2,3]}'
expect_http 405 "$tmp/http.out" --path /predict/demo
expect_http 405 "$tmp/http.out" --method POST --path /health
expect_http 404 "$tmp/http.out" --path /
expect_http 200 "$tmp/http.out" --path '/metrics?xformat=jsonx'
grep -q '^# HELP ' "$tmp/http.out" || fail 'only an exact format=json query selects JSON metrics'
printf '[PASS] model server health, predict, and request validation\n'

# Hot reload re-reads only the registered path; failed reloads keep the previous version serving.
cp "$fixtures/serve_mlp_v2.json" "$tmp/demo.json"
expect_http 200 "$tmp/http.out" --method POST --path /reload/demo
grep -Fqx '{"model":"demo","status":"reloaded","version":2}' "$tmp/http.out"
predict 200 demo '{"inputs":[1,2,3]}'
grep -Fqx '{"model":"demo","version":2,"outputs":[[109.0,104.5]]}' "$tmp/http.out"
expect_http 400 "$tmp/http.out" --method POST --path /reload/demo --body '{"path":"/etc/hosts"}'
expect_http 404 "$tmp/http.out" --method POST --path /reload/missing
expect_http 405 "$tmp/http.out" --path /reload/demo
printf '{"format":"aln-mlp-v1","input_dim":3,"layers":[' > "$tmp/demo.json"
expect_http 422 "$tmp/http.out" --method POST --path /reload/demo
grep -Fq 'previous version kept' "$tmp/http.out"
cp "$fixtures/serve_mlp_wide.json" "$tmp/demo.json"
expect_http 409 "$tmp/http.out" --method POST --path /reload/demo
rm -f "$tmp/demo.json"
mkfifo "$tmp/demo.json"
expect_http 422 "$tmp/http.out" --method POST --path /reload/demo
grep -Fq 'not a regular file' "$tmp/http.out"
predict 200 demo '{"inputs":[1,2,3]}'
grep -Fqx '{"model":"demo","version":2,"outputs":[[109.0,104.5]]}' "$tmp/http.out"
rm -f "$tmp/demo.json"
cp "$fixtures/serve_mlp_v1.json" "$tmp/demo.json"
# Coalescing: with the engine paused mid-reload, three more reloads queue and then share one engine reload.
predict 200 demo '{"inputs":[1,2,3]}'
engine_pid=$(ps -o pid= --ppid "$daemon_pid" | awk 'NR == 1 {print $1}')
[ -n "$engine_pid" ] || fail 'cannot find the engine process'
engine_pids="$engine_pids $engine_pid"
kill -STOP "$engine_pid"
call "$tmp/reload_a.out" --method POST --path /reload/demo &
reload_a=$!
sleep 0.5
call "$tmp/reload_b.out" --method POST --path /reload/demo --concurrency 3 &
reload_b=$!
sleep 0.5
kill -CONT "$engine_pid"
wait "$reload_a" || fail 'first reload failed'
wait "$reload_b" || fail 'coalesced reloads failed'
grep -Fqx '{"model":"demo","status":"reloaded","version":3}' "$tmp/reload_a.out" || { cat "$tmp/reload_a.out" >&2; fail 'first reload did not produce version 3'; }
[ "$(grep -Fcx '{"model":"demo","status":"reloaded","version":4}' "$tmp/reload_b.out")" -eq 3 ] ||
    { cat "$tmp/reload_b.out" >&2; fail 'queued reloads were not coalesced into version 4'; }
predict 200 demo '{"inputs":[1,2,3]}'
grep -Fqx '{"model":"demo","version":4,"outputs":[[9.0,5.5]]}' "$tmp/http.out" || fail 'reloaded v1 weights are not serving'
expect_http 200 "$tmp/metrics.prom" --path /metrics
grep -Fqx 'aln_serve_model_reloads_total{model="demo"} 3' "$tmp/metrics.prom" || fail 'expected 3 engine reloads'
grep -Fqx 'aln_serve_model_reload_failures_total{model="demo"} 3' "$tmp/metrics.prom"
grep -Fqx 'aln_serve_model_requests_total{model="demo"} 6' "$tmp/metrics.prom"
grep -Fqx 'recsys_serve_active_version 3' "$tmp/metrics.prom" || fail 'global reload generation is not monotonic'
grep -Fqx 'aln_serve_engine_up 1' "$tmp/metrics.prom"
grep -Fq 'recsys_serve_batches_total ' "$tmp/metrics.prom"
printf '[PASS] model server atomic hot reload, exact reload coalescing and rejected reloads\n'

# A hung engine: requests time out (504), the watchdog stops the engine, and the server fails closed (503).
engine_pid=$(ps -o pid= --ppid "$daemon_pid" | awk 'NR == 1 {print $1}')
[ -n "$engine_pid" ] || fail 'cannot find the engine process'
engine_pids="$engine_pids $engine_pid"
kill -STOP "$engine_pid"
predict 504 demo '{"inputs":[1,2,3]}'
i=0
until call "$tmp/health.out" --path /health && grep -qx 'STATUS 503' "$tmp/health.out"; do
    i=$((i + 1))
    [ "$i" -lt 100 ] || fail 'health did not report the hung engine'
    sleep 0.1
done
grep -Fq '"engine":"unresponsive"' "$tmp/health.out" || grep -Fq '"engine":"exited"' "$tmp/health.out" ||
    fail 'health did not name the engine failure'
predict 503 demo '{"inputs":[1,2,3]}'
expect_http 503 "$tmp/http.out" --method POST --path /reload/demo
expect_http 200 "$tmp/metrics.prom" --path /metrics
grep -Fqx 'aln_serve_model_timeouts_total{model="demo"} 1' "$tmp/metrics.prom"
grep -Fqx 'aln_serve_engine_up 0' "$tmp/metrics.prom"
i=0
while [ -n "$(ps -o pid= --ppid "$daemon_pid")" ]; do
    i=$((i + 1))
    [ "$i" -lt 100 ] || fail 'the stopped engine was not reaped'
    sleep 0.1
done
grep -Fqx 'aln_serve_model_reload_failures_total{model="demo"} 4' "$tmp/metrics.prom" || fail 'a 503 reload was not counted'
kill -0 "$daemon_pid" || fail 'model server exited after its engine was stopped'
stop_server
printf '[PASS] model server engine watchdog and fail-closed 503s\n'

# Concurrent requests coalesce into bounded batches, and one non-finite row fails only its own request.
start_server "$tmp/burst" --model "demo=$fixtures/serve_mlp_v1.json" --port 0 --max-batch-rows 4 \
    --max-batch-delay-ms 2000
call "$tmp/mixed.out" --method POST --path /predict/demo --body '{"inputs":[[1,2,3]]}' --concurrency 3 &
mixed_pid=$!
sleep 0.5
predict 422 demo '{"inputs":[[3e38,3e38,3e38]]}'
wait "$mixed_pid" || fail 'mixed-batch client failed'
[ "$(grep -cx 'STATUS 200' "$tmp/mixed.out")" -eq 3 ] || { cat "$tmp/mixed.out" >&2; fail 'a bad row failed its batch peers'; }
expect_http 200 "$tmp/metrics.json" --path '/metrics?format=json'
grep -Fq '"demo":{"batches":1,"errors":1,"max_batch_rows":4,' "$tmp/metrics.json" ||
    { cat "$tmp/metrics.json" >&2; fail 'the bad row was not batched with its peers'; }
call "$tmp/burst.out" --method POST --path /predict/demo --body '{"inputs":[[1,2,3]]}' --concurrency 16
[ "$(grep -cx 'STATUS 200' "$tmp/burst.out")" -eq 16 ] || fail 'concurrent predictions failed'
[ "$(grep -Fcx '{"model":"demo","version":1,"outputs":[[9.0,5.5]]}' "$tmp/burst.out")" -eq 16 ] || fail 'wrong batched outputs'
expect_http 200 "$tmp/metrics.json" --path '/metrics?format=json'
demo_stats=$(sed -n 's/.*"demo":{\([^}]*\)}.*/\1/p' "$tmp/metrics.json")
batches=$(printf '%s\n' "$demo_stats" | sed -n 's/.*"batches":\([0-9]*\).*/\1/p')
requests=$(printf '%s\n' "$demo_stats" | sed -n 's/.*"requests":\([0-9]*\).*/\1/p')
max_rows=$(printf '%s\n' "$demo_stats" | sed -n 's/.*"max_batch_rows":\([0-9]*\).*/\1/p')
[ "$requests" -eq 19 ] || fail "expected 19 demo requests, got $requests"
[ "$max_rows" -ge 2 ] && [ "$max_rows" -le 4 ] || fail "batch rows outside the 4-row bound: $demo_stats"
[ "$batches" -le 9 ] || fail "concurrent requests were not coalesced ($batches batches)"
stop_server
printf '[PASS] model server dynamic micro-batching (%s batches for 20 requests, at most %s rows)\n' "$batches" "$max_rows"

# A bounded queue answers 429 once its row budget is used, and an idle engine crash is noticed without traffic.
start_server "$tmp/q" --model "demo=$fixtures/serve_mlp_v1.json" --port 0 --max-batch-rows 64 \
    --max-batch-delay-ms 3000 --max-queue-rows 3
call "$tmp/q.http" --method POST --path /predict/demo --body '{"inputs":[[1,2,3]]}' --concurrency 8
[ "$(grep -cx 'STATUS 200' "$tmp/q.http")" -eq 3 ] || { cat "$tmp/q.http" >&2; fail 'expected 3 queued requests'; }
[ "$(grep -cx 'STATUS 429' "$tmp/q.http")" -eq 5 ] || fail 'expected 5 rejected requests'
engine_pid=$(ps -o pid= --ppid "$daemon_pid" | awk 'NR == 1 {print $1}')
kill -9 "$engine_pid"
i=0
until call "$tmp/health.out" --path /health && grep -qx 'STATUS 503' "$tmp/health.out"; do
    i=$((i + 1))
    [ "$i" -lt 100 ] || fail 'health did not notice the idle engine crash'
    sleep 0.1
done
grep -Fq '"engine":"exited"' "$tmp/health.out"
q_port=$port
stop_server
printf '[PASS] model server queue bound (429) and idle crash detection\n'

# Expired queued requests are pruned before a new request is refused with 429 while the engine is busy.
start_server "$tmp/prune" --model "demo=$fixtures/serve_mlp_v1.json" --port 0 --max-batch-rows 64 \
    --max-batch-delay-ms 100 --max-queue-rows 2 --request-timeout-ms 1000 --engine-timeout-ms 20000
engine_pid=$(ps -o pid= --ppid "$daemon_pid" | awk 'NR == 1 {print $1}')
engine_pids="$engine_pids $engine_pid"
predict 200 demo '{"inputs":[1,2,3]}'
kill -STOP "$engine_pid"
predict 504 demo '{"inputs":[1,2,3]}'
call "$tmp/prune.out" --method POST --path /predict/demo --body '{"inputs":[[1,2,3]]}' --concurrency 2
[ "$(grep -cx 'STATUS 504' "$tmp/prune.out")" -eq 2 ] || { cat "$tmp/prune.out" >&2; fail 'expected 2 queued timeouts'; }
predict 504 demo '{"inputs":[1,2,3]}'
kill -CONT "$engine_pid"
predict 200 demo '{"inputs":[1,2,3]}'
expect_http 200 "$tmp/metrics.prom" --path /metrics
grep -Fqx 'aln_serve_model_rejected_total{model="demo"} 0' "$tmp/metrics.prom" || fail 'expired requests caused a false 429'
grep -Fqx 'aln_serve_model_requests_total{model="demo"} 2' "$tmp/metrics.prom" || fail 'timed-out requests were counted as successes'
stop_server
printf '[PASS] model server prunes expired queue entries before 429\n'

# With --bind any, reload is refused unless explicitly allowed.
"$serve" --model "demo=$fixtures/serve_mlp_v1.json" --bind any --port "$q_port" > "$tmp/any.out" 2> "$tmp/any.err" &
daemon_pid=$!
daemon_pids="$daemon_pids $daemon_pid"
i=0
while ! grep -q '^LISTENING ' "$tmp/any.out" 2>/dev/null && kill -0 "$daemon_pid" 2>/dev/null && [ "$i" -lt 300 ]; do
    i=$((i + 1))
    sleep 0.1
done
if grep -q "^LISTENING 0\.0\.0\.0:$q_port " "$tmp/any.out"; then
    port=$q_port
    expect_http 403 "$tmp/http.out" --method POST --path /reload/demo
    predict 200 demo '{"inputs":[1,2,3]}'
    stop_server
    printf '[PASS] model server remote reload refusal\n'
else
    stop_server
    printf '[SKIP] model server remote reload refusal: port %s was not free again\n' "$q_port"
fi

# Startup is bounded and always discards an engine it will not serve.
gone() { i=0; while ps -eo args | grep -q -- "$1"; do i=$((i + 1)); [ "$i" -lt 100 ] || return 1; sleep 0.1; done; }
gone_exact() { i=0; while ps -eo args | grep -qx -- "$1"; do i=$((i + 1)); [ "$i" -lt 100 ] || return 1; sleep 0.1; done; }
printf '#!/bin/sh\nexec sleep 7777\n' > "$tmp/stuck-engine"
printf '#!/bin/sh\necho banner\necho more banner\nexec "%s" "$@"\n' "$(cd "$bins" && pwd)/aln_serve_engine" > "$tmp/noisy-engine"
printf '#!/bin/sh\n"%s" "$@"\n' "$(cd "$bins" && pwd)/aln_serve_engine" > "$tmp/fork-engine"
chmod +x "$tmp/stuck-engine" "$tmp/noisy-engine" "$tmp/fork-engine"
expect_status 2 "$serve" --model "demo=$fixtures/serve_mlp_v1.json" --engine "$tmp/stuck-engine" --startup-timeout-ms 1000 \
    --port 0 > /dev/null 2> "$tmp/stuck.err"
grep -Fq 'did not report READY' "$tmp/stuck.err"
gone_exact 'sleep 7777' || fail 'a stuck engine survived the startup timeout'
expect_status 2 "$serve" --model "forked=$fixtures/serve_mlp_v1.json" --engine "$tmp/fork-engine" --port 0 > /dev/null 2> "$tmp/fork.err"
grep -Fq 'engine pid does not match' "$tmp/fork.err"
gone '[a]ln_serve_engine .*--model forked=' || fail 'a forking engine wrapper left its engine running'
start_server "$tmp/noisy" --model "demo=$fixtures/serve_mlp_v1.json" --engine "$tmp/noisy-engine" --port 0
grep -Fq 'ignoring engine output: banner' "$tmp/noisy.err"
predict 200 demo '{"inputs":[1,2,3]}'
expect_status 2 "$serve" --model "bindfail=$fixtures/serve_mlp_v1.json" --port "$port" > /dev/null 2> "$tmp/bind.err"
grep -Fq 'cannot listen' "$tmp/bind.err"
gone '[a]ln_serve_engine .*--model bindfail=' || fail 'a failed bind left its engine running'
stop_server
printf '[PASS] model server bounded startup and engine cleanup\n'

# Startup refuses unsafe or invalid configurations.
expect_status 2 "$serve" --model "a/b=$fixtures/serve_mlp_v1.json" --port 0 > /dev/null 2>&1
expect_status 2 "$serve" --model "demo=$fixtures/serve_mlp_v1.json" --bind any --port 0 > /dev/null 2>&1
expect_status 2 "$serve" --model "demo=$tmp/missing.json" --port 0 > /dev/null 2>&1
expect_status 2 "$serve" --model "demo=$fixtures/serve_mlp_v1.json" --engine /bin/false --port 0 > /dev/null 2>&1
expect_status 2 "$serve" --port 0 > /dev/null 2>&1
cuda_status=0
timeout 300 "$serve" --model "demo=$fixtures/serve_mlp_v1.json" --backend=cuda --port 0 > "$tmp/cuda.out" 2> "$tmp/cuda.err" &
cuda_pid=$!
daemon_pids="$daemon_pids $cuda_pid"
i=0
while ! grep -q "^LISTENING " "$tmp/cuda.out" 2>/dev/null && kill -0 "$cuda_pid" 2>/dev/null && [ "$i" -lt 3000 ]; do
    i=$((i + 1))
    sleep 0.1
done
if grep -q '^LISTENING 127\.0\.0\.1:' "$tmp/cuda.out"; then
    port=$(sed -n 's/^LISTENING 127\.0\.0\.1:\([0-9]*\).*/\1/p' "$tmp/cuda.out")
    predict 200 demo '{"inputs":[[1,2,3],[4,5,6]]}'
    grep -Fqx '{"model":"demo","version":1,"outputs":[[9.0,5.5],[21.0,11.5]]}' "$tmp/http.out"
    kill "$cuda_pid" 2>/dev/null || :
    wait "$cuda_pid" 2>/dev/null || :
    printf '[PASS] model server CUDA predict parity\n'
else
    wait "$cuda_pid" || cuda_status=$?
    [ "$cuda_status" -eq 2 ] || fail "cuda startup without a GPU must exit 2, got $cuda_status"
    grep -Fq 'cuda runtime unavailable' "$tmp/cuda.err" || fail 'missing cuda startup diagnostic'
    printf '[SKIP] model server CUDA predict: no usable CUDA runtime (startup failed closed)\n'
fi
printf '[PASS] model server startup validation\n'
[ -x "$compiler" ] || fail "missing executable compiler for recsys_layers purity test: $compiler"
[ -f tests/ml/m14_recsys_layers_test.aln ] || fail 'missing tests/ml/m14_recsys_layers_test.aln'
timeout 60 "$compiler" -O1 --caps none --lib-dir lib --file tests/ml/m14_recsys_layers_test.aln --run main > "$tmp/recsys_layers.out"
grep -Fq 'M14_RECSYS_LAYERS_OK' "$tmp/recsys_layers.out" || fail 'pure recsys_layers (--caps none) test failed'
printf '[PASS] pure recsys_layers (--caps none)\n'
[ -f tests/ml/m15_quant_ptq_test.aln ] || fail 'missing tests/ml/m15_quant_ptq_test.aln'
timeout 60 "$compiler" -O1 --caps none --lib-dir lib --file tests/ml/m15_quant_ptq_test.aln --run main > "$tmp/quant_ptq.out"
grep -Fq 'M15_QUANT_PTQ_OK' "$tmp/quant_ptq.out" || fail 'pure quant_ptq (--caps none) test failed'
printf '[PASS] pure quant_ptq (--caps none)\n'
[ -f tests/ml/m15_dmp_shard_test.aln ] || fail 'missing tests/ml/m15_dmp_shard_test.aln'
timeout 60 "$compiler" -O1 --caps none --lib-dir lib --file tests/ml/m15_dmp_shard_test.aln --run main > "$tmp/dmp_shard.out"
grep -Fq 'M15_DMP_SHARD_OK' "$tmp/dmp_shard.out" || fail 'pure dmp_shard (--caps none) test failed'
printf '[PASS] pure dmp_shard (--caps none)\n'
[ -f tests/ml/m16_swish_ln_ffi_test.aln ] || fail 'missing tests/ml/m16_swish_ln_ffi_test.aln'
ALIEN_BIN="$compiler" ALIEN_ML_RT_LIBDIR="$rtlib" timeout 300 "$compiler" -O1 --lib-dir lib --file tests/ml/m16_swish_ln_ffi_test.aln --run xa-cli-main > "$tmp/swish_ln_ffi.out"
grep -Fq 'M16_SWISH_LN_FFI_OK' "$tmp/swish_ln_ffi.out" || fail 'm16_swish_ln_ffi_test failed'
printf '[PASS] swish_ln + fp8 quant FFI (CPU + Mock CUDA/capture + Alien driver)\n'
[ -f tests/ml/m17_sm90a_wgmma_ffi_test.aln ] || fail 'missing tests/ml/m17_sm90a_wgmma_ffi_test.aln'
ALIEN_BIN="$compiler" ALIEN_ML_RT_LIBDIR="$rtlib" timeout 300 "$compiler" -O1 --lib-dir lib --file tests/ml/m17_sm90a_wgmma_ffi_test.aln --run xa-cli-main > "$tmp/sm90a_wgmma_ffi.out"
grep -Fq 'M17_SM90A_WGMMA_FFI_OK' "$tmp/sm90a_wgmma_ffi.out" || fail 'm17_sm90a_wgmma_ffi_test failed'
printf '[PASS] sm90a wgmma jagged attn + grouped gemm FFI (CPU + Mock CUDA/capture + Alien driver)\n'
[ -f tests/ml/m18_fp8_lt_ffi_test.aln ] || fail 'missing tests/ml/m18_fp8_lt_ffi_test.aln'
ALIEN_BIN="$compiler" ALIEN_ML_RT_LIBDIR="$rtlib" timeout 300 "$compiler" -O1 --lib-dir lib --file tests/ml/m18_fp8_lt_ffi_test.aln --run xa-cli-main > "$tmp/fp8_lt_ffi.out"
grep -Fq 'M18_FP8_LT_FFI_OK' "$tmp/fp8_lt_ffi.out" || fail 'm18_fp8_lt_ffi_test failed'
printf '[PASS] cublaslt fp8 gemm FFI (CPU + Mock CUDA/cuBLASLt/capture + Alien driver)\n'
printf '[PASS] all native Alien ML tools\n'
