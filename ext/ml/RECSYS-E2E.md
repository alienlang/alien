# Native RecSysUniArch baseline

`alien-recsys-e2e` is a standalone C11 training and inference benchmark. It uses the CUDA driver, cuBLASLt, and (for multi-GPU training) NCCL through `dlopen`. Building and running the CPU tests does not require a CUDA SDK or a GPU.

```sh
make ext/ml/build/alien-recsys-e2e
./ext/ml/build/alien-recsys-e2e --self-test-cpu           # quick CLI/config/ckpt/ALDW smoke
./build/alien-run --lib-dir lib tests/ml/m18_recsys_e2e_ffi_test.aln  # full Pure-Alien CPU certification suite
```

## Model and input

The baseline feeds normalized dense inputs and mean-pooled BF16 table embeddings into two Swish/LayerNorm layers. One output matrix holds a clipped, negatively weighted click head, a soft-label binary head, and a seven-class softmax head. `--spec` takes a flat JSON object with optional overrides for `dense`, `hidden`, `features`, `tables`, `rows` (per table), `dim`, `pool`, `seed`, `lr`, `sparse_lr`, `dense_mean`, and `dense_std`. Unknown keys are errors. For example:

```json
{"dense":2558,"hidden":2048,"features":1440,"tables":64,"rows":128,"dim":240,"pool":38}
```

Those widths change the compact baseline, not its topology. The baseline does not implement specialized towers, MegaFormer, WHEN/DCN, or production checkpoint compatibility.

Without `--shard`, a background thread generates deterministic synthetic batches. Shards are concatenated ALDW v1 frames with raw columns, no UHM data, and three labels and weights per sample. Sample weights must be between 0 and 1,000,000. CSR offsets may be 32 or 64 bit. Each bag keeps its first `pool` positions and pads with ID `-1`. A short or invalid shard fails the run rather than falling back to synthetic input. `--batch` is per GPU; each step reads one frame per GPU in device-list order.

## Execution and reporting

- BF16 uses cuBLASLt on SM80 or newer with padded matrix widths. If `--dtype=fp8` finds a native E4M3 plan on every device (SM89 or newer, per-device batch divisible by 16), it quantizes forward GEMM operands with per-tensor scales. Otherwise all ranks use BF16. Backward always uses BF16 operands.
- One device arena contains the weights, optimizer state, inputs, activations, and temporary buffers. Training uses clipped AMSGrad-style Adam for dense weights and Adagrad for sparse weights, accumulating the mean squared gradient per row. Integer occurrence lists avoid floating-point atomics in sparse backward, but accumulation order can vary across runs.
- One-GPU `--cuda-graph=1` captures ingest kernels, forward, and, in train mode, backward and updates. H2D from the three-slot pinned host ring and D2H of logits are outside capture. Multi-GPU training uses eager, single-node replicated DDP with an averaged NCCL all-reduce. It does not implement FSDP, sharded embedding exchange, or multi-node rendezvous.
- `--ckpt-save` and `--ckpt-load` save and restore weights and optimizer state using the ALNCKPT v1 format defined in `rt_recsys_e2e_checkpoint.h`. The synthetic input sequence starts over on restart; the checkpoint does not store a data cursor.
- `--out-json` writes telemetry to a new file; omit it to print JSON to stdout. Step time includes input wait, device work, and transfers but not CPU metric aggregation. `peak_hbm_gb` is the sum of reserved arenas, not a measurement of driver or library allocations. Metrics aggregate task-weighted totals over measured steps. NE divides loss by the best constant predictor's loss under the same weights, including the click negative-class weight. Calibration is predicted positives divided by observed positives. For softmax, CTR and calibration refer to class zero. Undefined ratios are `null`.

```sh
./ext/ml/build/alien-recsys-e2e --mode=train --gpus=0 --batch=16 --steps=30 --warmup=5 \
  --dtype=bf16 --cuda-graph=1 --ckpt-save=run.alnckpt --out-json=run.json
./ext/ml/build/alien-recsys-e2e --mode=serve --gpus=0 --batch=16 --steps=30 \
  --dtype=fp8 --cuda-graph=1 --ckpt-load=run.alnckpt
```

The Pure-Alien FFI suite (`tests/ml/m18_recsys_e2e_ffi_test.aln`) checks the embedded PTX entry inventory alongside CPU metrics, checkpoints, shards, and ring parity. To validate PTX grammar offline, emit the modules with `--dump-ptx=bf16` and `--dump-ptx=fp8` and assemble them using `ptxas` for SM80 and SM89, respectively. Offline assembly does not validate numerical results or graph replay on a GPU.
