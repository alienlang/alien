#!/usr/bin/env bash
# Build once, then run isolated samples. Python's standard library validates the exact row
# schema and atomically publishes JSON without shell quoting or third-party dependencies.
set -euo pipefail

for tool in dirname git mktemp rm timeout; do
    command -v "$tool" >/dev/null || { echo "[SKIP] proto_bench: $tool not found" >&2; exit 1; }
done
[[ -x /usr/bin/python3 ]] || { echo '[SKIP] proto_bench: /usr/bin/python3 not found' >&2; exit 1; }
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../../.."
suite=bench/acr/proto_bench
base_revision=$(git rev-parse --short HEAD)
for tool in alien alien-compiler; do
    [[ -x build/$tool ]] || { echo "[SKIP] proto_bench: build/$tool not found (run make compiler build/alien)" >&2; exit 1; }
done
[[ -r /proc/self/status ]] || { echo '[SKIP] proto_bench: Linux /proc/self/status not readable' >&2; exit 1; }

# Bound compiler and benchmark processes, including the 500k-actor run.
ulimit -v 8388608
work=$(mktemp -d "${TMPDIR:-/tmp}/alien-proto-bench.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
trap 'exit 1' HUP INT TERM
for name in scale tls_https h2_grpc quic_h3 raft; do
    timeout 60 build/alien --acr -O2 --lib-dir lib --file "$suite/bench_$name.aln" --bin "$work/$name"
done

/usr/bin/python3 - "$work" "$suite/results.json" "$base_revision" <<'PY'
from hashlib import sha256
import json
import os
from pathlib import Path
import platform
from statistics import median
import subprocess
import sys
import tempfile

work, output = map(Path, sys.argv[1:3])
iterations = 3
workers = 4
scale_sizes = (100000, 250000, 500000)
latency = {"p50_ns", "p99_ns"}
h3_metrics = latency | {"response_bytes", "client_tx_packets", "client_rx_packets"}
cases = [("scale", ["--", str(n)], {("scale", n): {"spawn_ns", "barrier_sum_ns", "vmhwm_kb"}})
         for n in scale_sizes] + [
    ("tls_https", [], {("https_keep_alive", 3200): latency, ("https_fresh", 512): latency}),
    ("h2_grpc", [], {("grpc_serial", 2048): latency, ("grpc_mux", 2048): latency}),
    ("quic_h3", [], {("h3_get", 1600): h3_metrics, ("h3_echo_8k", 400): h3_metrics,
                     **{("quic_ack_senttree", n): {"acked_packets", "bytes_in_flight"}
                        for n in (128, 512, 2048, 8192)}}),
    ("raft", [], {("raft", 1024): {"election_ns"}}),
]
env = {key: value for key, value in os.environ.items() if not key.startswith("ALIEN_ACR_")}
env.update(ALIEN_ACR_WORKERS=str(workers), ALIEN_ACR_MAX_LIVE="550000")


def parse(line):
    fields = {}
    for field in line.split()[1:]:
        key, value = field.split("=", 1)
        if key in fields:
            raise ValueError(f"duplicate result field: {key}")
        fields[key] = value if key == "workload" else int(value)
    name, n, checksum = (fields.pop(key) for key in ("workload", "n", "checksum"))
    if n <= 0 or fields["elapsed_ns"] <= 0 or min(fields.values()) < 0:
        raise ValueError(f"invalid result: {line}")
    return (name, n), checksum, fields


def expected(key):
    name, n = key
    if name == "quic_ack_senttree":
        return sum(range(n // 2, n))
    return n * (n + 1) // 2 * (3 if name == "raft" else 1)


results = []
for binary, args, schema in cases:
    samples = {}
    for _ in range(iterations):
        proc = subprocess.run([work / binary, *args], env=env, stdout=subprocess.PIPE,
                              text=True, timeout=25, check=False)
        print(proc.stdout, end="", flush=True)
        proc.check_returncode()
        rows = {}
        for line in proc.stdout.splitlines():
            if not line.startswith("RESULT "):
                continue
            key, checksum, metrics = parse(line)
            if key not in schema or key in rows or checksum != expected(key):
                raise ValueError(f"unexpected case, duplicate case or wrong checksum: {line}")
            if metrics.keys() != schema[key] | {"elapsed_ns"} or min(metrics.values()) <= 0:
                raise ValueError(f"wrong metric columns or nonpositive metric: {line}")
            if "p99_ns" in metrics and not metrics["p50_ns"] <= metrics["p99_ns"] <= metrics["elapsed_ns"]:
                raise ValueError(f"inconsistent latency metrics: {line}")
            if binary == "scale" and metrics["elapsed_ns"] != metrics["spawn_ns"] + metrics["barrier_sum_ns"]:
                raise ValueError(f"inconsistent scale result: {line}")
            if key[0] == "quic_ack_senttree" and metrics["acked_packets"] != key[1] // 2:
                raise ValueError(f"wrong ACK count: {line}")
            rows[key] = metrics
        if rows.keys() != schema.keys():
            raise ValueError(f"{binary}: missing result rows {schema.keys() - rows.keys()}")
        for key, metrics in rows.items():
            samples.setdefault(key, []).append(metrics)

    for key in schema:
        runs = samples[key]
        name, n = key
        summary = {metric: median(run[metric] for run in runs) for metric in runs[0]}
        if name != "quic_ack_senttree":
            summary["ops_per_sec"] = round(n * 1e9 / summary["elapsed_ns"], 2)
        for direction in ("tx", "rx"):
            counter = f"client_{direction}_packets"
            if counter in summary:
                summary[f"client_{direction}_packets_per_sec"] = round(
                    median(run[counter] * 1e9 / run["elapsed_ns"] for run in runs), 2)
        if name == "scale":
            summary["kb_per_actor"] = round(summary["vmhwm_kb"] / n, 4)
        results.append(dict(workload=name, n=n, checksum=expected(key),
                            samples=runs, median=summary))

cpuinfo = Path("/proc/cpuinfo").read_text().splitlines()
model = next((line.split(":", 1)[1].strip() for line in cpuinfo if line.startswith("model name")), None)
sources = sorted(output.parent.glob("bench_*.aln")) + [output.parent / "run_proto_bench.sh"]
report = dict(schema_version=1, base_revision=sys.argv[3], host="linux-" + platform.machine(),
              architecture=platform.machine(), kernel=platform.release().split("-")[0], cpu=model,
              logical_cpus=os.cpu_count(), acr_workers=workers, runs=iterations,
              sources_sha256={src.name: sha256(src.read_bytes()).hexdigest() for src in sources},
              results=results)
with tempfile.NamedTemporaryFile(mode="w", dir=output.parent, prefix=".results.", delete=False) as f:
    pending = Path(f.name)
    try:
        json.dump(report, f, indent=2, allow_nan=False)
        f.write("\n")
        f.close()
        pending.chmod(0o644)
        pending.replace(output)
    finally:
        pending.unlink(missing_ok=True)
print(f"Wrote {output}")
PY
