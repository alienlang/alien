#!/usr/bin/env bash
# Driver for the Alien fused-kernel KV-cache decode benchmark (Stream S2):
#   1. decode_ref_pt.py builds the seed-42 PyTorch models, dumps weights + reference logits
#   2. bench_decode_xform.aln is compiled once and run per config under the GPU0 lock
#   3. decode_ref_pt.py --check recomputes parity on the CPU from the logits Alien wrote
#      and prints a summary table.
# Env overrides: WT, DATA, OUT, ITERS, CONFIGS, PN_CONFIGS (perturbed-norm parity runs),
# SKIP_REF=1 (reuse existing reference data), PYTHON3.
set -euo pipefail

WT=${WT:-/tmp/alien-swarm/wt-s2}
HERE="$WT/bench/ml/xform"
DATA=${DATA:-/tmp/alien-swarm/s2-work/decode_data}
OUT=${OUT:-/tmp/alien-swarm/s2-work/decode_out}
ITERS=${ITERS:-30}
CONFIGS=${CONFIGS:-"gpt2_16 gpt2_128 llama3_16 llama3_128"}
PN_CONFIGS=${PN_CONFIGS:-"gpt2_16 llama3_16"}
PY=${PYTHON3:-/tmp/torch_python}
BIN=/tmp/out_bin_s2_dec_bench
LOCK=/tmp/alien-swarm/gpu0.lock
export LD_LIBRARY_PATH=/tmp/cuda_libs PATH="$WT/build:/usr/local/cuda/bin:$PATH"

for tool in "$PY" "$WT/build/alien" "$WT/build/alien-ml-rt" flock; do
  command -v "$tool" >/dev/null || { echo "missing tool: $tool" >&2; exit 2; }
done

join_csv() { echo "$*" | tr ' ' ','; }

if [ "${SKIP_REF:-0}" != 1 ]; then
  CUDA_VISIBLE_DEVICES=0 flock "$LOCK" "$PY" "$HERE/decode_ref_pt.py" --configs "$(join_csv $CONFIGS)" --out "$DATA"
  if [ -n "$PN_CONFIGS" ]; then
    CUDA_VISIBLE_DEVICES=0 flock "$LOCK" "$PY" "$HERE/decode_ref_pt.py" --configs "$(join_csv $PN_CONFIGS)" \
      --out "$DATA" --perturb-norms
  fi
fi

"$WT/build/alien" --file "$HERE/bench_decode_xform.aln" --lib-dir "$WT/lib" --bin "$BIN" -O2

runs=""
for c in $CONFIGS; do runs="$runs $c"; done
for c in $PN_CONFIGS; do runs="$runs ${c}_pn"; done
rc=0
for run in $runs; do
  mkdir -p "$OUT/$run"
  CUDA_VISIBLE_DEVICES=0 flock "$LOCK" "$BIN" --call main -- "${run%_pn}" "$DATA/$run" "$ITERS" "$OUT/$run" \
    | tee "$OUT/$run/log.txt" | grep -v '^RESULT' || rc=1
done

"$PY" "$HERE/decode_ref_pt.py" --out "$DATA" --check "$OUT" --configs "$(join_csv $runs)" || rc=1
exit $rc
