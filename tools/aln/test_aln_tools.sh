#!/bin/sh
# External-process smoke tests also compare the native binaries against a
# literal wire-format fixture and POSIX exit statuses, independently of Alien.
set -eu

bins=${1:-build/aln}
engine=${2:-ext/ml/build/alien-recsys-e2e}
ckpt=$bins/aln_ckpt_tool
score=$bins/aln_scorecard_report
runner=$bins/aln_recsys_runner
for tool in "$ckpt" "$score" "$runner" "$engine"; do
    if [ ! -x "$tool" ]; then
        printf '[FAIL] missing executable: %s\n' "$tool" >&2
        exit 1
    fi
done
for tool in awk cat chmod cmp grep ln mktemp rm timeout truncate; do
    if ! command -v "$tool" >/dev/null 2>&1; then
        printf '[FAIL] native tools require %s\n' "$tool" >&2
        exit 1
    fi
done

tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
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
printf '[PASS] all native Alien ML tools\n'
