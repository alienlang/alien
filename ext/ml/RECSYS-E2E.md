# Native RecSysUniArch baseline

`alien-recsys-e2e` is a standalone Pure-Alien training and inference benchmark (`ext/ml/rt_aln/engines/engine_recsys_e2e*.aln`). It uses the CUDA driver, cuBLASLt, and (for multi-GPU training) NCCL through `dlopen`. Building and running the CPU tests does not require a CUDA SDK or a GPU.

```sh
make ext/ml/build/alien-recsys-e2e
./ext/ml/build/alien-recsys-e2e --self-test-cpu           # quick CLI/config/ckpt/ALDW smoke
./build/alien-run --lib-dir lib tests/ml/m18_recsys_e2e_ffi_test.aln  # CLI plus recording-driver traces
```

## Model and input

The baseline feeds normalized dense inputs and mean-pooled BF16 table embeddings into two Swish/LayerNorm layers. One output matrix holds a clipped, negatively weighted click head, a soft-label binary head, and a seven-class softmax head. `--spec` takes a flat JSON object with optional overrides for `dense`, `hidden`, `features`, `tables`, `rows` (per table), `dim`, `pool`, `seed`, `lr`, `sparse_lr`, `dense_mean`, and `dense_std`. Unknown keys are errors. For example:

```json
{"dense":2558,"hidden":2048,"features":1440,"tables":64,"rows":128,"dim":240,"pool":38}
```

Those widths change the compact baseline, not its topology. The baseline does not implement specialized towers, MegaFormer, WHEN/DCN, or production checkpoint compatibility.

Without `--shard`, the engine generates deterministic synthetic batches serially after the start stamp of the step that needs them. There is no producer thread, so large synthetic batches honestly cost more here than they did in C. Shards are concatenated ALDW v1 frames with raw columns, no UHM data, and three labels and weights per sample. Sample weights must be between 0 and 1,000,000. CSR offsets may be 32 or 64 bit. Each bag keeps its first `pool` positions and pads with ID `-1`. A short or invalid shard fails the run rather than falling back to synthetic input. `--batch` is per GPU; each step reads one frame per GPU in device-list order.

## Execution and reporting

- BF16 uses cuBLASLt on SM80 or newer with padded matrix widths. If `--dtype=fp8` finds a native E4M3 plan on every device (SM89 or newer, per-device batch divisible by 16), it quantizes forward GEMM operands with per-tensor scales. Otherwise all ranks use BF16. Backward always uses BF16 operands.
- One device arena contains the weights, optimizer state, inputs, activations, and temporary buffers. Training uses clipped AMSGrad-style Adam for dense weights and Adagrad for sparse weights, accumulating the mean squared gradient per row. Integer occurrence lists avoid floating-point atomics in sparse backward, but accumulation order can vary across runs.
- One-GPU `--cuda-graph=1` captures ingest kernels, forward, and, in train mode, backward and updates. H2D from the three-slot pinned host ring and D2H of logits are outside capture. Multi-GPU training uses eager, single-node replicated DDP with an averaged NCCL all-reduce. It does not implement FSDP, sharded embedding exchange, or multi-node rendezvous.
- `--ckpt-save` and `--ckpt-load` save and restore weights and optimizer state using the ALNCKPT v1 format defined in `rt_aln/engines/engine_recsys_e2e_ckpt.aln`. The synthetic input sequence starts over on restart; the checkpoint does not store a data cursor.
- `--out-json` writes telemetry to a new file; omit it to print JSON to stdout. Step timings start before input preparation, as they did in C, and include host input, dispatch, synchronization and transfers. CPU metric aggregation stays outside. On the recording driver (batch 4096, 50 steps, warmup 5, median of five pinned runs), synthetic input took 7.344 ms and 557,728 qps at -Os and 4.060 ms and 1,008,832 qps at -O2, against 0.816 ms and 5,016,810 qps for legacy C. A shard of the same shape took 7.521 ms and 544,589 qps at -Os and 5.133 ms and 797,903 qps at -O2, against 0.763 ms and 5,371,098 qps for C. The Makefile ships -Os for size even though -O2 is faster here. Serial host input dominates a driver that doesn't compute kernels, so none of these numbers is a GPU result. `peak_hbm_gb` is the sum of reserved arenas, not a measurement of driver or library allocations. Metrics aggregate task-weighted totals over measured steps. NE divides loss by the best constant predictor's loss under the same weights, including the click negative-class weight. Calibration is predicted positives divided by observed positives. For softmax, CTR and calibration refer to class zero. Undefined ratios are `null`.

```sh
./ext/ml/build/alien-recsys-e2e --mode=train --gpus=0 --batch=16 --steps=30 --warmup=5 \
  --dtype=bf16 --cuda-graph=1 --ckpt-save=run.alnckpt --out-json=run.json
./ext/ml/build/alien-recsys-e2e --mode=serve --gpus=0 --batch=16 --steps=30 \
  --dtype=fp8 --cuda-graph=1 --ckpt-load=run.alnckpt
```

The engine suite (`tests/ml/rt_aln/engines/engine_recsys_e2e_test.aln`) checks CPU metrics, checkpoints, shards, ring behavior, and the PTX entry inventory on a strict mock driver. The FFI suite (`tests/ml/m18_recsys_e2e_ffi_test.aln`) runs the built binary itself on a recording CUDA, cuBLASLt, and NCCL driver, with every driver call also refused once. To validate PTX grammar offline, emit the modules with `--dump-ptx=bf16` and `--dump-ptx=fp8` and assemble them using `ptxas` for SM80 and SM89, respectively. Offline assembly does not validate numerical results or graph replay on a GPU.
