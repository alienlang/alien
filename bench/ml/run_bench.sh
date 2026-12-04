#!/usr/bin/env bash
# bench/ml/run_bench.sh -- Build and run Alien-ML vs PyTorch benchmarks side by side.
#
# Usage:
#   bench/ml/run_bench.sh [--backend cpu|cuda|auto] [--device N]
#                         [--iters N] [--warmup N]
#                         [--out-dir DIR] [--bin PATH]
#                         [--alien-json PATH] [--pytorch-json PATH]
#                         [--skip-build]

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"

BACKEND="cpu"
DEVICE="0"
ITERS="10"
WARMUP="3"
OUT_DIR=""
BENCH_BIN=""
ALIEN_JSON=""
PYTORCH_JSON=""
SKIP_BUILD="0"

usage() {
  cat <<'EOF'
Usage: bench/ml/run_bench.sh [options]

Options:
  --backend <cpu|cuda|auto>  Execution backend (default: cpu)
  --device <N>               Device ordinal for CUDA (default: 0)
  --iters <N>                Timed iterations per workload (default: 10)
  --warmup <N>               Warmup iterations per workload (default: 3)
  --out-dir <dir>            Directory for compiled binary and JSON files
  --bin <path>               Output path for compiled bench_ml binary
  --alien-json <path>        Output path for Alien-ML JSON results
  --pytorch-json <path>      Output path for PyTorch JSON results
  --skip-build               Reuse existing --bin instead of recompiling
  -h, --help                 Show this help message
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --backend)
      BACKEND="${2:?missing value for --backend}"
      shift 2
      ;;
    --device)
      DEVICE="${2:?missing value for --device}"
      shift 2
      ;;
    --iters)
      ITERS="${2:?missing value for --iters}"
      shift 2
      ;;
    --warmup)
      WARMUP="${2:?missing value for --warmup}"
      shift 2
      ;;
    --out-dir)
      OUT_DIR="${2:?missing value for --out-dir}"
      shift 2
      ;;
    --bin)
      BENCH_BIN="${2:?missing value for --bin}"
      shift 2
      ;;
    --alien-json)
      ALIEN_JSON="${2:?missing value for --alien-json}"
      shift 2
      ;;
    --pytorch-json)
      PYTORCH_JSON="${2:?missing value for --pytorch-json}"
      shift 2
      ;;
    --skip-build)
      SKIP_BUILD="1"
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Error: unknown argument: $1" >&2
      usage >&2
      exit 2
      ;;
  esac
done

case "${BACKEND}" in
  cpu|cuda|auto) ;;
  *)
    echo "Error: --backend must be one of cpu, cuda, auto (got: ${BACKEND})" >&2
    exit 2
    ;;
esac

if [[ -z "${OUT_DIR}" ]]; then
  OUT_DIR="/tmp/exp-ml-m7"
fi
mkdir -p "${OUT_DIR}"

if [[ -z "${BENCH_BIN}" ]]; then
  BENCH_BIN="${OUT_DIR}/bench_ml_bin"
fi
if [[ -z "${ALIEN_JSON}" ]]; then
  ALIEN_JSON="${OUT_DIR}/alien_ml_${BACKEND}.json"
fi
if [[ -z "${PYTORCH_JSON}" ]]; then
  PYTORCH_JSON="${OUT_DIR}/pytorch_ml_${BACKEND}.json"
fi

cd "${REPO_ROOT}"

if [[ ! -x "./build/alien" ]]; then
  echo "Error: ./build/alien not found or not executable. Build the compiler first." >&2
  exit 1
fi

echo "==> Step 1: Build bench/ml/bench_ml.aln (-O2)"
if [[ "${SKIP_BUILD}" == "1" && -x "${BENCH_BIN}" ]]; then
  echo "    Reusing existing binary: ${BENCH_BIN}"
else
  ./build/alien --file bench/ml/bench_ml.aln -O2 --lib-dir lib --bin "${BENCH_BIN}"
fi

echo ""
echo "==> Step 2: Run Alien-ML benchmark (backend=${BACKEND}, device=${DEVICE}, iters=${ITERS}, warmup=${WARMUP})"
"${BENCH_BIN}" --call main -- \
  --backend "${BACKEND}" \
  --device "${DEVICE}" \
  --iters "${ITERS}" \
  --warmup "${WARMUP}" \
  --json "${ALIEN_JSON}"

echo ""
echo "==> Step 3: Run PyTorch benchmark (backend=${BACKEND}, device=${DEVICE}, iters=${ITERS}, warmup=${WARMUP})"
PYTORCH_RAN="0"
if ! command -v python3 >/dev/null 2>&1; then
  echo "[SKIP] bench_pytorch.py: python3 not found"
elif ! python3 -c "import torch" >/dev/null 2>&1; then
  echo "[SKIP] bench_pytorch.py: python3 torch package not found"
else
  python3 bench/ml/bench_pytorch.py \
    --backend "${BACKEND}" \
    --device "${DEVICE}" \
    --iters "${ITERS}" \
    --warmup "${WARMUP}" \
    --json "${PYTORCH_JSON}"
  PYTORCH_RAN="1"
fi

echo ""
echo "==> Step 4: Side-by-Side Markdown Comparison"
echo ""

if ! command -v python3 >/dev/null 2>&1; then
  echo "[SKIP] Markdown comparison formatter: python3 not found (see ${ALIEN_JSON})"
  exit 0
fi

python3 - "${ALIEN_JSON}" "${PYTORCH_JSON}" "${PYTORCH_RAN}" <<'PYEOF'
import json
import sys
from pathlib import Path

alien_path = Path(sys.argv[1])
pt_path = Path(sys.argv[2])
pt_ran = sys.argv[3] == "1"

alien = json.loads(alien_path.read_text(encoding="utf-8"))
pt = json.loads(pt_path.read_text(encoding="utf-8")) if (pt_ran and pt_path.exists()) else None

aw = alien["workloads"]
pw = pt["workloads"] if pt else {}


def fmt_ms(v):
    return f"{v:.3f} ms" if isinstance(v, (int, float)) else "N/A"


def fmt_ratio(pt_val, al_val):
    if not (isinstance(pt_val, (int, float)) and isinstance(al_val, (int, float))):
        return "N/A"
    if al_val <= 0.0 or pt_val <= 0.0:
        return "N/A"
    r = pt_val / al_val
    return f"{r:.2f}x"


def fmt_mb(b):
    if not isinstance(b, (int, float)):
        return "N/A"
    return f"{b / 1048576.0:.2f} MB"


header_bits = [
    f"backend=`{alien.get('backend', 'unknown')}`",
    f"warmup={alien.get('warmup')}",
    f"iters={alien.get('iters')}",
]
if pt:
    header_bits.append(f"torch=`{pt.get('torch_version')}` ({pt.get('device_name')})")
else:
    header_bits.append("PyTorch=SKIP")

print(f"### Alien-ML vs PyTorch Baseline ({', '.join(header_bits)})")
print("")
print("| Workload | Metric | Alien-ML | PyTorch | Alien-ML vs PyTorch (PT/Alien) |")
print("|---|---|---:|---:|---:|")

# 1. gemm_f32_256
ag = aw["gemm_f32_256"]
pg = pw.get("gemm_f32_256", {})
pg_single = f"{pg['median_ms']:.3f} ms ({pg['gflops']:.2f} GF/s)" if pg else "SKIP"
pg_batch = f"{pg['batch_median_ms']:.3f} ms ({pg['batch_gflops']:.2f} GF/s)" if pg else "SKIP"
print(
    f"| `gemm_f32_256` (256x256) | Median latency (GFLOP/s) | "
    f"{ag['median_ms']:.3f} ms ({ag['gflops']:.2f} GF/s) | "
    f"{pg_single} | "
    f"{fmt_ratio(pg.get('median_ms'), ag['median_ms'])} |"
)
print(
    f"| `gemm_f32_256` (batch 8x256x256) | Median latency (GFLOP/s) | "
    f"{ag['batch_median_ms']:.3f} ms ({ag['batch_gflops']:.2f} GF/s) | "
    f"{pg_batch} | "
    f"{fmt_ratio(pg.get('batch_median_ms'), ag['batch_median_ms'])} |"
)

# 2. minigpt_step_small
am = aw["minigpt_step_small"]
pm = pw.get("minigpt_step_small", {})
pm_str = f"{pm['median_ms']:.3f} ms ({pm['tok_per_sec']:.1f} tok/s)" if pm else "SKIP"
print(
    f"| `minigpt_step_small` (fwd+bwd+AdamW) | Median ms/step (tok/s) | "
    f"{am['median_ms']:.3f} ms ({am['tok_per_sec']:.1f} tok/s) | "
    f"{pm_str} | "
    f"{fmt_ratio(pm.get('median_ms'), am['median_ms'])} |"
)

# 3. fused_rmsnorm_gelu_block
af = aw["fused_rmsnorm_gelu_block"]
pf = pw.get("fused_rmsnorm_gelu_block", {})
print(
    f"| `fused_rmsnorm_gelu_block` (eager) | Median latency | "
    f"{af['eager_median_ms']:.3f} ms | "
    f"{fmt_ms(pf.get('eager_median_ms')) if pf else 'SKIP'} | "
    f"{fmt_ratio(pf.get('eager_median_ms'), af['eager_median_ms'])} |"
)
if pf and pf.get("compile_available"):
    pt_fused_str = f"{pf['fused_median_ms']:.3f} ms ({pf['speedup']:.2f}x vs eager)"
    pt_fused_val = pf["fused_median_ms"]
    pt_c_str = f"{pf['compile_ms']:.3f} ms"
    pt_c_val = pf["compile_ms"]
elif pf:
    pt_fused_str = f"SKIP ({pf.get('compile_skip_reason', 'unavailable')})"
    pt_fused_val = None
    pt_c_str = "SKIP"
    pt_c_val = None
else:
    pt_fused_str = "SKIP"
    pt_fused_val = None
    pt_c_str = "SKIP"
    pt_c_val = None

print(
    f"| `fused_rmsnorm_gelu_block` (fused / compile) | Median latency (speedup) | "
    f"{af['fused_median_ms']:.3f} ms ({af['speedup']:.2f}x, {af['unfused_ops']}->{af['fused_launches']} ops) | "
    f"{pt_fused_str} | "
    f"{fmt_ratio(pt_fused_val, af['fused_median_ms'])} |"
)
print(
    f"| `fused_rmsnorm_gelu_block` (plan compile) | Cold compile time | "
    f"{af['compile_ms']:.3f} ms | "
    f"{pt_c_str} | "
    f"{fmt_ratio(pt_c_val, af['compile_ms'])} |"
)

# 4. gpt2_kv_decode
ak = aw["gpt2_kv_decode"]
pk = pw.get("gpt2_kv_decode", {})
pk_kv = f"{pk['kv_ms_per_tok']:.3f} ms/tok ({pk['kv_tok_per_sec']:.1f} tok/s)" if pk else "SKIP"
pk_rc = f"{pk['recompute_ms_per_tok']:.3f} ms/tok ({pk['recompute_tok_per_sec']:.1f} tok/s)" if pk else "SKIP"
print(
    f"| `gpt2_kv_decode` (16-tok KV-cache) | ms/tok (tok/s) | "
    f"{ak['kv_ms_per_tok']:.3f} ms/tok ({ak['kv_tok_per_sec']:.1f} tok/s) | "
    f"{pk_kv} | "
    f"{fmt_ratio(pk.get('kv_ms_per_tok'), ak['kv_ms_per_tok'])} |"
)
print(
    f"| `gpt2_kv_decode` (16-tok recompute) | ms/tok (tok/s) | "
    f"{ak['recompute_ms_per_tok']:.3f} ms/tok ({ak['recompute_tok_per_sec']:.1f} tok/s) | "
    f"{pk_rc} | "
    f"{fmt_ratio(pk.get('recompute_ms_per_tok'), ak['recompute_ms_per_tok'])} |"
)

# 5. cold_compile_plan
ac = aw["cold_compile_plan"]
pc = pw.get("cold_compile_plan", {})
if pc and pc.get("compile_available"):
    pt_cold_first = f"{pc['first_cold_ms']:.3f} ms"
    pt_cold_med = f"{pc['median_ms']:.3f} ms"
    pt_cold_first_v = pc["first_cold_ms"]
    pt_cold_med_v = pc["median_ms"]
elif pc:
    pt_cold_first = f"SKIP ({pc.get('compile_skip_reason', 'unavailable')})"
    pt_cold_med = "SKIP"
    pt_cold_first_v = None
    pt_cold_med_v = None
else:
    pt_cold_first = "SKIP"
    pt_cold_med = "SKIP"
    pt_cold_first_v = None
    pt_cold_med_v = None

print(
    f"| `cold_compile_plan` (first cold) | Cold compile time | "
    f"{ac['first_cold_ms']:.3f} ms ({ac['unfused_ops']}->{ac['fused_launches']} ops) | "
    f"{pt_cold_first} | "
    f"{fmt_ratio(pt_cold_first_v, ac['first_cold_ms'])} |"
)
print(
    f"| `cold_compile_plan` (median) | Median compile time | "
    f"{ac['median_ms']:.3f} ms | "
    f"{pt_cold_med} | "
    f"{fmt_ratio(pt_cold_med_v, ac['median_ms'])} |"
)

print("")
print("#### Peak Memory & Handle Hygiene")
print("")
print("| Workload | Alien-ML Peak Tensor Mem | Alien-ML Leaked Handles | PyTorch Peak Mem (CPU RSS / CUDA Alloc) |")
print("|---|---:|---:|---:|")
for key in (
    "gemm_f32_256",
    "minigpt_step_small",
    "fused_rmsnorm_gelu_block",
    "gpt2_kv_decode",
    "cold_compile_plan",
):
    a_entry = aw[key]
    p_entry = pw.get(key, {})
    print(
        f"| `{key}` | {fmt_mb(a_entry.get('peak_bytes'))} | "
        f"{a_entry.get('active_handles', 'N/A')} | "
        f"{fmt_mb(p_entry.get('peak_bytes')) if p_entry else 'SKIP'} |"
    )

print("")
print(f"JSON artifacts: Alien-ML=`{alien_path}`, PyTorch=`{pt_path if pt else 'SKIP'}`")
PYEOF
