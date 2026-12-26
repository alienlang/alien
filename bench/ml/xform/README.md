# Fused Transformer kernel pack: parity tests and A100 benchmarks

These files exercise `ext/ml/rt_cuda_xform_ops.h`, the runtime's built-in PTX 7.0 Transformer kernel
pack, through the Alien client `lib/ml/cuda_ops_mods/cuda_xform_ops.aln`.

- **`parity_xform_pt.py`, `parity_xform.aln`:** Per-kernel fwd/bwd parity against PyTorch (f32 `< 1e-5`, bf16 `< 5e-3`)
- **`gpt4l_ref_pt.py`, `bench_gpt4l_xform.aln`:** GPT-4L training step (fwd + bwd + clip + AdamW in one CUDA Graph), loss and parameter parity against PyTorch, timing
- **`decode_ref_pt.py`, `bench_decode_xform.aln`, `run_decode_xform.aln`:** GPT-2 / Llama-3 KV-cache decode with a static per-token CUDA Graph, logits parity, timing

Environment used on the A100 host:

```bash
export WT=/tmp/alien-swarm/wt-s2 LD_LIBRARY_PATH=/tmp/cuda_libs PATH="$WT/build:/usr/local/cuda/bin:$PATH"
mkdir -p ext/ml/build && W2=$(./build/alien-run --lib-dir lib ext/ml/kernels/build_fs_leaf_obj.aln --batch-w2 all --repo . --out-dir ext/ml/build --cache)
gcc -std=c11 -O2 -Wall -Wextra -Werror -pthread ext/ml/alien_ml_rt.c $W2 -o build/alien-ml-rt -lm -ldl
```

GPT-4L training step:

```bash
CUDA_VISIBLE_DEVICES=0 /tmp/torch_python bench/ml/xform/gpt4l_ref_pt.py /tmp/gpt4l_data --steps 3
build/alien --file bench/ml/xform/bench_gpt4l_xform.aln --lib-dir lib --bin /tmp/bench_gpt4l -O2
CUDA_VISIBLE_DEVICES=0 /tmp/bench_gpt4l --call main -- --data /tmp/gpt4l_data --rt $WT/build/alien-ml-rt --attn auto
CUDA_VISIBLE_DEVICES=0 /tmp/torch_python bench/ml/xform/gpt4l_ref_pt.py /tmp/gpt4l_data --check
```

The GPT-4L step keeps parameters, gradients and Adam moments in single flat f32 slots, so the
optimizer is three launches (`XFORM_OPT_BEGIN`, `XFORM_GRAD_SUMSQ`, `XFORM_ADAMW`). In bf16 mode the
AdamW kernel also writes the bf16 weight shadow used by the tensor-core GEMMs; the residual stream,
norm statistics, softmax inputs, logits and loss stay in f32.

KV-cache decode (prefill 8 tokens, then N teacher-forced steps, each step one static CUDA Graph):

```bash
# PyTorch reference data, Alien runs, logits parity table
build/alien-run --lib-dir lib --lib-dir bench/ml/xform bench/ml/xform/run_decode_xform.aln
```

`--help` lists all settings. Each one is an option and an environment variable, for example `--iters 10` or `ITERS=10`.

- **Checkout:** `WT`, or else the checkout that contains the script.
- **Other paths:** below `TMPDIR`, or `/tmp` when that is unset. Programs that share GPU 0 must use the same `LOCK` file.
- **Reference data:** `SKIP_REF=1` reuses it.
- **Perturbed norms:** `PN_CONFIGS=" "` disables these runs. An empty variable selects the default, as for all settings.
- **Output:** `OUT/<run>/log.txt` holds the complete output of a run. No directory in the path may be a symbolic link.
- **File size limit:** A write to a log, stdout or stderr that would exceed `RLIMIT_FSIZE` is skipped, so later runs and
  the parity check still happen. Any lost output makes the exit status 1. `alien-run` writes the output of the driver at
  its end and applies the same rule to all of it at once.
- **Programs:** The driver looks up names in `PATH` after `$WT/build` and `/usr/local/cuda/bin`. It skips empty entries
  on purpose, where a shell would search the current directory, so that no program there runs by accident. Add `.` to
  `PATH` to search the current directory.
- **Tests:** `make test-ml-cpu` checks the driver without a GPU or Python.

## Results (NVIDIA A100-SXM4-80GB, PyTorch 2.17 with TF32 off, single-GPU locked run)

- **GPT-4L train step f32 (fused attention):**
  - **Alien (wall / GPU):** 3.25 / 3.18 ms
  - **PyTorch eager:** 17.6 ms (brief: 8.50)
  - **PyTorch best:** compile 6.8 ms
  - **Parity vs PyTorch:** loss 3.8e-6, step-1 grads 2.8e-9 abs (3e-7 rel)
- **GPT-4L train step bf16 (cuBLAS BMM attention):**
  - **Alien (wall / GPU):** 1.23 / 1.17 ms
  - **PyTorch eager:** 20.3 ms (brief: 9.91)
  - **PyTorch best:** compile 9.1 ms
  - **Parity vs PyTorch:** loss 2.1e-4 vs autocast
- **gpt2_16 decode:**
  - **Alien (wall / GPU):** 0.066 ms/tok
  - **PyTorch eager:** 1.33 ms/tok (brief: 1.276)
  - **PyTorch best:** CUDA graph 0.095
  - **Parity vs PyTorch:** logits 7.6e-6
- **gpt2_128 decode:**
  - **Alien (wall / GPU):** 0.066 ms/tok
  - **PyTorch eager:** 1.35 ms/tok
  - **PyTorch best:** CUDA graph 0.094
  - **Parity vs PyTorch:** logits 1.1e-5
- **llama3_16 decode (GQA, RoPE, SwiGLU):**
  - **Alien (wall / GPU):** 0.139 ms/tok
  - **PyTorch eager:** 4.82 ms/tok
  - **PyTorch best:** CUDA graph 0.435
  - **Parity vs PyTorch:** logits 4.8e-7
- **llama3_128 decode:**
  - **Alien (wall / GPU):** 0.157 ms/tok
  - **PyTorch eager:** 4.58 ms/tok
  - **PyTorch best:** CUDA graph 0.400
  - **Parity vs PyTorch:** logits 4.8e-7

PyTorch eager GPT-4L on this shared host is CPU-launch-bound (649 to 775 kernels per step); its pure
GPU time is 7.3 ms (f32) / 5.3 ms (bf16). bf16 keeps cuBLAS tensor-core BMMs for attention because they
beat the f32-math flash kernels there; `--attn both` reports every combination.
