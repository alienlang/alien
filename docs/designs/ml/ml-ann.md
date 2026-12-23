# CPU ANN Retrieval Engine (`ANN_*` verbs, `ml.ann`, `ml.ann_rt`)

The `alien-ml-rt` daemon ships a CPU approximate nearest neighbor engine for the retrieval
stage of recommendation pipelines. It mirrors the open-source FAISS index family
(`IndexFlat`, `IndexIVFFlat`, `IndexIVFPQ`, `IndexHNSWFlat`) and hnswlib, and is driven
from Alien through [`lib/ml/ann_rt.aln`](../../../lib/ml/ann_rt.aln). Pure references
live in [`lib/ml/ann.aln`](../../../lib/ml/ann.aln) (`--caps none`), the engine in
[`ext/ml/rt_ann_ops.h`](../../../ext/ml/rt_ann_ops.h), the tests in
[`tests/ml/recsys/m11_ann_test.aln`](../../../tests/ml/recsys/m11_ann_test.aln), and a full retrieve-then-rank
demo in [`examples/ml/two_stage_retrieval.aln`](../../../examples/ml/two_stage_retrieval.aln).

## Index types

- **`flat`:**
  - **FAISS analogue:** `IndexFlatL2` / `IndexFlatIP`
  - **build:** none
  - **search knobs:** exact, queries tiled 8 at a time
- **`ivf_flat`:**
  - **FAISS analogue:** `IndexIVFFlat`
  - **build:** k-means (`nlist`, `iters`, `seed`)
  - **search knobs:** `nprobe`
- **`ivf_pq`:**
  - **FAISS analogue:** `IndexIVFPQ` (`nbits=8`)
  - **build:** coarse k-means + residual PQ (`m` sub-quantizers x 256 codes)
  - **search knobs:** `nprobe`, `rerank` (exact re-rank depth), `rerank_src`
- **`hnsw`:**
  - **FAISS analogue:** `IndexHNSWFlat`
  - **build:** graph (`hnsw_m`, `efc`, `seed`)
  - **search knobs:** `ef`

Metrics are `l2` (squared L2, ascending) and `ip` (inner product, descending). Cosine is `ip`
on L2-normalized vectors. Every search can take an allowed-id bitmap (`filter=h:<u8 tensor>`,
bit `id` of byte `id/8`, FAISS `IDSelectorBitmap` layout). Results are two daemon tensors:
`f32` distances and `i64` labels of shape `nq x k`, padded with `+inf`/`-inf` and `-1` when a
probe or filter yields fewer than `k` hits.

## Wire protocol

All verbs require the `cpu` backend (`ERR_UNSUPPORTED` on CUDA sessions). Index handles come
from a fixed 63-entry per-daemon table, are generation tagged (a freed or stale handle never
names a later index), and are independent of tensor slots and epochs. Daemon shutdown releases
every live index (heap buffers and `mmap` regions).

- **`ANN_CREATE`:**
  - **arguments:** `<flat|ivf_flat|ivf_pq|hnsw> <l2|ip> <d> [nlist= m= nbits=8 store=0|1 hnsw_m= efc= seed= iters=]`
  - **reply:** index handle
- **`ANN_TRAIN`:**
  - **arguments:** `<idx> h:<f32 n*d> <n>` (no-op for flat, hnsw)
  - **reply:** `n`
- **`ANN_ADD`:**
  - **arguments:** `<idx> h:<f32 n*d> <n> <h:<i64 ids>|none>`
  - **reply:** new `ntotal`
- **`ANN_SEARCH`:**
  - **arguments:** `<idx> h:<f32 nq*d> <nq> <k> [nprobe= ef= rerank= filter=h: rerank_src=h:]`
  - **reply:** `<dist_h> <label_h>`
- **`ANN_SAVE`:**
  - **arguments:** `<idx> </absolute/path>`
  - **reply:** file bytes
- **`ANN_LOAD`:**
  - **arguments:** `</absolute/path> [mmap=0|1]`
  - **reply:** index handle
- **`ANN_INFO`:**
  - **arguments:** `<idx>`
  - **reply:** `type= metric= d= ntotal= trained= readonly= nlist= pq_m= nbits= store= hnsw_m= efc= max_level= max_id= bytes=`
- **`ANN_EXPORT`:**
  - **arguments:** `<idx> centroids|codebook`
  - **reply:** `f32` tensor handle
- **`ANN_FREE`:**
  - **arguments:** `<idx>`
  - **reply:** empty

Validation fails closed with typed codes: `ERR_PARSE` (malformed tokens, unknown type/metric),
`ERR_INVALID_ARG` (bad options, `k` outside `[1, min(ntotal, 65536)]`, `nprobe > nlist`,
untrained index, wrong element count, non-finite inputs, `rerank < k`, read-only index),
`ERR_DTYPE` (non-`f32` vectors, non-`i64` ids, non-`u8` filters), `ERR_RANGE` (ids outside
`[0, 2^60)`, `rerank_src` rows `<= max id`, IVF-PQ training whose residuals overflow `f32`),
`ERR_STALE_HANDLE`, `ERR_OOM`, `ERR_IO`, `ERR_LIMIT`.

## Numeric and determinism contract

- **SEQ order.** Flat, IVF-Flat, k-means, PQ lookup tables and PQ re-ranking compute every
  distance as one `f32` accumulator over `j = 0..d-1` in order, without FMA. The AVX-512
  kernels keep this order by vectorizing across 16 vectors stored in transposed T16 blocks
  (`float blk[d][16]`); the portable scalar fallback is the same arithmetic. Results are
  bit-identical across `-march=native`, portable `-O2` builds, and the pure references, which
  emulate each `f32` operation exactly (`f64` op then binary32 rounding). `rt_ann_ops.h` pins
  FP contraction off for its own code (`#pragma clang fp contract(off)` under Clang,
  `#pragma GCC optimize("fp-contract=off")` under GCC, both pushed and popped), so the contract
  holds even when the daemon is built without `-ffp-contract=off`.
- **L16 order (HNSW).** 16 strided partial sums then a fixed pairwise tree, identical in the
  AVX-512 and scalar paths.
- **Ties.** Scores are minimized (L2, or `-dot`); equal scores keep the smaller id (or list /
  centroid index). NaN scores rank as `+inf`. HNSW queries apply the same rule inside the
  `ef`-bounded result heap: it is keyed by position while user ids increase with position
  (the default sequential ids), and by user id otherwise.
- **k-means.** MINSTD (`a = 48271`) partial Fisher-Yates init from `seed`, a fixed number of
  iterations, centroid sums in `f64` in point order, FAISS-style empty-cluster split (largest
  cluster, `+/- 1/1024` alternating perturbation, clamped to `[-FLT_MAX, FLT_MAX]`). PQ
  sub-quantizer `m` uses seed `seed + 1 + m`.
- **HNSW build.** Nodes are inserted highest level first (FAISS `hnsw_add_vertices` order).
  Insertion runs in batches (size `ntotal/16`, capped at 4096) whose searches read a frozen
  graph in parallel; reverse links are then applied per `(level, target)` group in insertion
  order. Level assignment hashes `(seed, position)`. The graph is therefore independent of the
  thread count; `m11_ann_test` checks byte-identical saved files from a default-pool daemon
  and an `ALIEN_ML_THREADS=1` daemon.
- Because every path is reproducible, `SET_DETERMINISTIC` needs no special ANN mode.

## Persistence

`ANN_SAVE` writes `path.tmp.<pid>` (`O_EXCL`, `O_NOFOLLOW`), `fsync`s and renames it into
place. Layout: a 128-byte header (`ALIENANN`, version 1, type, metric, dims and parameters),
64-byte aligned sections (`CENT`, `LSIZ`, `IDS `, `VECT`/`CBK `/`CODE`/`RAW ` for IVF;
`IDS `, `VECR`, `LEVL`, `LNK0`, `LNKU` for HNSW), each with a 64-byte header carrying its tag
and exact length, then a 16-byte trailer (total length, CRC32C, `AEND`). CRC32C uses SSE4.2
when available and a bit-identical table otherwise. Unused HNSW link slots are always zero
(storage is zeroed on growth and pruned tails are cleared), so saved files never carry stale
heap bytes and are byte-identical across thread counts.

`ANN_LOAD` refuses relative paths and symlinks, checks the trailer and checksum, then validates
every header field, section tag and length (overflow-checked), list sizes against `ntotal`,
ids, HNSW levels, entry point (an empty HNSW must have `max_level = 0`; HNSW files must have
`flags = 0`), every link target, and that every float payload (`CENT`, `CBK `, `VECT`, `VECR`,
`RAW `) is finite, the same invariant `ANN_ADD` and `ANN_TRAIN` enforce. `mmap=1` keeps vectors, codes, raw rows
and ids zero-copy in a read-only private mapping (the index becomes read-only); all values that
drive addressing (list sizes, links, levels, centroids, codebooks) are copied to the heap and
validated there, and labels read from the mapping are re-checked at every use, so a file
rewritten after load cannot cause out-of-bounds access. Truncating a mapped file under a live
daemon still raises `SIGBUS` (the same caveat as FAISS mmap indexes); use `mmap=0` for files
that may change.

## Client API (`ml.ann_rt`)

`ann-rt-create`, `ann-rt-train`, `ann-rt-add`, `ann-rt-search`, `ann-rt-save`, `ann-rt-load`,
`ann-rt-free`, `ann-rt-info`, `ann-rt-export`, plus host-vector helpers `ann-rt-train-vecs`,
`ann-rt-add-vecs`, `ann-rt-search-vecs`, `ann-rt-upload-bitmap`, and
`ann-rt-download-labels` (signed labels, `-1` padding). Specs and search parameters come from
`ml.ann` (`ann-flat-spec`, `ann-ivf-flat-spec`, `ann-ivf-pq-spec`, `ann-hnsw-spec`,
`ann-search-params`), which also provides `ann-exact-topk`, `ann-ivf-topk`, `ann-kmeans`,
`ann-pq-train`, `ann-pq-encode`, `ann-ivfpq-topk`, `ann-recall-at-k` (k-recall@k),
`ann-hit-rate-at-k` (1-recall@k) and `ann-mrr`.

## Known limits

- `rt-raw-rpc` waits at most 60 s per request, so add very large HNSW datasets in chunks of
  `ANN_ADD` (each chunk extends the graph deterministically).
- Only 8-bit PQ codes; 4-bit fast-scan is not implemented.
- Filtered HNSW search explores until `ef` allowed results are found; very selective filters
  cost more (as in hnswlib).
- IVF-PQ trains on every residual of the training set it receives (FAISS subsamples to 65536),
  which makes PQ training slower; pass a subsample to `ANN_TRAIN` to match FAISS.
- Index memory reports capacity (lists grow by doubling), so `bytes` exceeds the serialized size.

## Benchmarks

Reproduce with [`bench/ml/cpu_recsys/bench_ann.aln`](../../../bench/ml/cpu_recsys/bench_ann.aln)
(the FAISS side is [`bench_ann_ref_faiss.py`](../../../bench/ml/cpu_recsys/bench_ann_ref_faiss.py),
which also generates the clustered dataset and exact ground truth):

```sh
build/alien-run -O2 bench/ml/cpu_recsys/bench_ann.aln --scale small --reps 7 --threads 16 --py <python-with-faiss>
build/alien-run -O2 bench/ml/cpu_recsys/bench_ann.aln --scale large --reps 7 --threads 16 --py <python-with-faiss>
build/alien-run -O2 bench/ml/cpu_recsys/bench_ann.aln --scale base-exact --reps 7 --threads 16
```

Setup for the numbers below: shared 192-vCPU AMD EPYC Genoa host (load average 100 to 160 from
other jobs), 16 threads on both sides (`ALIEN_ML_THREADS=16`; FAISS `omp_set_num_threads(16)`
with OpenMP/OpenBLAS pools pinned to 16), FAISS 1.16.1 (AVX-512 build), identical data,
training rows, `niter=10`, `efConstruction=40`. Each round runs every Alien configuration and
then every FAISS configuration; one warmup round, then 7 measured rounds. For IVF indexes the
FAISS time is the faster of `parallel_mode` 0 (default) and 2 in each round, because mode 0
scales poorly on this loaded host. Recall is 10-recall@10 against exact search.

#### CPU ANN, small: n=100000 d=128 nq=5000 k=10, threads=16, 7 interleaved reps (median [p10, p90])

- **flat:**
  - **param:** nprobe=0
  - **Alien R@10:** 1.00
  - **FAISS R@10:** 1.00
  - **Alien QPS:** 14398.6 [13343.0, 14634.5]
  - **FAISS QPS:** 16357.9 [14275.3, 17343.9]
  - **Alien/FAISS:** 0.88
- **ivf1k:**
  - **param:** nprobe=1
  - **Alien R@10:** 0.95
  - **FAISS R@10:** 0.95
  - **Alien QPS:** 734309.1 [700808.7, 818996.8]
  - **FAISS QPS:** 102362.0 [77051.8, 156935.7]
  - **Alien/FAISS:** 7.17
- **ivf1k:**
  - **param:** nprobe=4
  - **Alien R@10:** 1.00
  - **FAISS R@10:** 1.00
  - **Alien QPS:** 430582.8 [387032.0, 491161.1]
  - **FAISS QPS:** 113949.9 [110840.0, 132951.4]
  - **Alien/FAISS:** 3.78
- **ivf1k:**
  - **param:** nprobe=16
  - **Alien R@10:** 1.00
  - **FAISS R@10:** 1.00
  - **Alien QPS:** 163471.3 [148581.6, 180937.8]
  - **FAISS QPS:** 75947.5 [75001.9, 91856.5]
  - **Alien/FAISS:** 2.15
- **ivf1k:**
  - **param:** nprobe=64
  - **Alien R@10:** 1.00
  - **FAISS R@10:** 1.00
  - **Alien QPS:** 44980.7 [40367.7, 51300.6]
  - **FAISS QPS:** 26584.1 [25929.6, 33343.6]
  - **Alien/FAISS:** 1.69
- **ivf4k:**
  - **param:** nprobe=1
  - **Alien R@10:** 0.53
  - **FAISS R@10:** 0.55
  - **Alien QPS:** 283209.0 [273493.9, 314279.7]
  - **FAISS QPS:** 136920.0 [98935.6, 160869.1]
  - **Alien/FAISS:** 2.07
- **ivf4k:**
  - **param:** nprobe=4
  - **Alien R@10:** 0.97
  - **FAISS R@10:** 0.97
  - **Alien QPS:** 251937.1 [230626.2, 275504.2]
  - **FAISS QPS:** 93550.9 [90470.2, 111507.5]
  - **Alien/FAISS:** 2.69
- **ivf4k:**
  - **param:** nprobe=16
  - **Alien R@10:** 1.00
  - **FAISS R@10:** 1.00
  - **Alien QPS:** 167455.1 [162144.7, 186110.0]
  - **FAISS QPS:** 73253.3 [68567.0, 75805.7]
  - **Alien/FAISS:** 2.29
- **ivf4k:**
  - **param:** nprobe=64
  - **Alien R@10:** 1.00
  - **FAISS R@10:** 1.00
  - **Alien QPS:** 74441.5 [71116.0, 84962.3]
  - **FAISS QPS:** 61174.7 [54044.6, 66735.9]
  - **Alien/FAISS:** 1.22
- **pq16:**
  - **param:** nprobe=4
  - **Alien R@10:** 0.40
  - **FAISS R@10:** 0.40
  - **Alien QPS:** 442678.8 [420078.1, 468769.1]
  - **FAISS QPS:** 122785.2 [102291.9, 152534.1]
  - **Alien/FAISS:** 3.61
- **pq16:**
  - **param:** nprobe=16
  - **Alien R@10:** 0.40
  - **FAISS R@10:** 0.40
  - **Alien QPS:** 152364.9 [147862.0, 163354.7]
  - **FAISS QPS:** 86385.3 [81296.6, 96213.8]
  - **Alien/FAISS:** 1.76
- **pq16:**
  - **param:** nprobe=64
  - **Alien R@10:** 0.40
  - **FAISS R@10:** 0.40
  - **Alien QPS:** 44702.6 [43144.2, 46577.3]
  - **FAISS QPS:** 37741.4 [33070.7, 42879.8]
  - **Alien/FAISS:** 1.18
- **pq32:**
  - **param:** nprobe=4
  - **Alien R@10:** 0.62
  - **FAISS R@10:** 0.63
  - **Alien QPS:** 357000.5 [330158.8, 375520.6]
  - **FAISS QPS:** 179227.6 [166554.2, 193553.7]
  - **Alien/FAISS:** 1.99
- **pq32:**
  - **param:** nprobe=16
  - **Alien R@10:** 0.62
  - **FAISS R@10:** 0.63
  - **Alien QPS:** 113384.9 [109576.6, 118162.0]
  - **FAISS QPS:** 70114.4 [64829.4, 72134.9]
  - **Alien/FAISS:** 1.62
- **pq32:**
  - **param:** nprobe=64
  - **Alien R@10:** 0.62
  - **FAISS R@10:** 0.63
  - **Alien QPS:** 31831.9 [31187.8, 34287.1]
  - **FAISS QPS:** 22298.9 [22122.2, 25368.1]
  - **Alien/FAISS:** 1.43
- **hnsw16:**
  - **param:** ef=16
  - **Alien R@10:** 0.89
  - **FAISS R@10:** 0.89
  - **Alien QPS:** 434688.3 [385767.8, 482979.4]
  - **FAISS QPS:** 430004.6 [411616.6, 466867.0]
  - **Alien/FAISS:** 1.01
- **hnsw16:**
  - **param:** ef=32
  - **Alien R@10:** 0.96
  - **FAISS R@10:** 0.96
  - **Alien QPS:** 280409.7 [274334.3, 309268.5]
  - **FAISS QPS:** 316894.4 [296932.8, 345659.2]
  - **Alien/FAISS:** 0.88
- **hnsw16:**
  - **param:** ef=64
  - **Alien R@10:** 0.99
  - **FAISS R@10:** 0.98
  - **Alien QPS:** 193409.7 [174508.5, 210725.4]
  - **FAISS QPS:** 209950.7 [200097.2, 220990.4]
  - **Alien/FAISS:** 0.92
- **hnsw16:**
  - **param:** ef=128
  - **Alien R@10:** 0.99
  - **FAISS R@10:** 0.99
  - **Alien QPS:** 107131.7 [105934.8, 122512.3]
  - **FAISS QPS:** 107781.9 [103676.6, 117510.5]
  - **Alien/FAISS:** 0.99
- **hnsw16:**
  - **param:** ef=256
  - **Alien R@10:** 1.00
  - **FAISS R@10:** 1.00
  - **Alien QPS:** 50228.9 [47534.3, 56985.7]
  - **FAISS QPS:** 49718.6 [45879.7, 54403.5]
  - **Alien/FAISS:** 1.01
- **hnsw32:**
  - **param:** ef=16
  - **Alien R@10:** 0.95
  - **FAISS R@10:** 0.96
  - **Alien QPS:** 376171.9 [340060.3, 444126.4]
  - **FAISS QPS:** 353425.5 [183075.7, 411392.4]
  - **Alien/FAISS:** 1.06
- **hnsw32:**
  - **param:** ef=64
  - **Alien R@10:** 1.00
  - **FAISS R@10:** 1.00
  - **Alien QPS:** 184893.6 [170356.9, 215833.4]
  - **FAISS QPS:** 189182.9 [158521.3, 212994.2]
  - **Alien/FAISS:** 0.98
- **hnsw32:**
  - **param:** ef=256
  - **Alien R@10:** 1.00
  - **FAISS R@10:** 1.00
  - **Alien QPS:** 46488.3 [42205.3, 51002.5]
  - **FAISS QPS:** 39821.3 [36906.7, 48567.2]
  - **Alien/FAISS:** 1.17

- **flat:**
  - **Alien build s:** 0.05
  - **FAISS build s:** 0.03
  - **Alien MiB:** 65
  - **FAISS MiB (serialized):** 48
- **ivf1k:**
  - **Alien build s:** 0.72
  - **FAISS build s:** 0.89
  - **Alien MiB:** 68
  - **FAISS MiB (serialized):** 50
- **ivf4k:**
  - **Alien build s:** 3.45
  - **FAISS build s:** 3.48
  - **Alien MiB:** 79
  - **FAISS MiB (serialized):** 51
- **pq16:**
  - **Alien build s:** 1.72
  - **FAISS build s:** 1.20
  - **Alien MiB:** 4
  - **FAISS MiB (serialized):** 2
- **pq32:**
  - **Alien build s:** 2.93
  - **FAISS build s:** 1.18
  - **Alien MiB:** 6
  - **FAISS MiB (serialized):** 4
- **hnsw16:**
  - **Alien build s:** 0.82
  - **FAISS build s:** 0.65
  - **Alien MiB:** 83
  - **FAISS MiB (serialized):** 62
- **hnsw32:**
  - **Alien build s:** 0.93
  - **FAISS build s:** 0.95
  - **Alien MiB:** 99
  - **FAISS MiB (serialized):** 74

#### CPU ANN, large: n=1000000 d=128 nq=1000 k=10, threads=16, 7 interleaved reps (median [p10, p90])

- **ivf1k:**
  - **param:** nprobe=1
  - **Alien R@10:** 0.99
  - **FAISS R@10:** 0.99
  - **Alien QPS:** 70232.9 [38109.7, 96412.6]
  - **FAISS QPS:** 53982.9 [26593.1, 65601.9]
  - **Alien/FAISS:** 1.30
- **ivf1k:**
  - **param:** nprobe=4
  - **Alien R@10:** 1.00
  - **FAISS R@10:** 1.00
  - **Alien QPS:** 14739.5 [13320.9, 22073.8]
  - **FAISS QPS:** 14401.6 [13002.2, 16389.6]
  - **Alien/FAISS:** 1.02
- **ivf1k:**
  - **param:** nprobe=16
  - **Alien R@10:** 1.00
  - **FAISS R@10:** 1.00
  - **Alien QPS:** 3690.3 [3621.6, 5412.0]
  - **FAISS QPS:** 3920.9 [3050.7, 4146.4]
  - **Alien/FAISS:** 0.94
- **ivf1k:**
  - **param:** nprobe=64
  - **Alien R@10:** 1.00
  - **FAISS R@10:** 1.00
  - **Alien QPS:** 973.8 [894.5, 1329.5]
  - **FAISS QPS:** 1021.2 [958.3, 1230.8]
  - **Alien/FAISS:** 0.95
- **ivf4k:**
  - **param:** nprobe=1
  - **Alien R@10:** 0.96
  - **FAISS R@10:** 0.94
  - **Alien QPS:** 195195.1 [86141.7, 228285.8]
  - **FAISS QPS:** 66922.1 [34842.1, 245401.6]
  - **Alien/FAISS:** 2.92
- **ivf4k:**
  - **param:** nprobe=4
  - **Alien R@10:** 1.00
  - **FAISS R@10:** 1.00
  - **Alien QPS:** 61735.8 [49317.6, 75431.1]
  - **FAISS QPS:** 48406.3 [40136.0, 79134.4]
  - **Alien/FAISS:** 1.28
- **ivf4k:**
  - **param:** nprobe=16
  - **Alien R@10:** 1.00
  - **FAISS R@10:** 1.00
  - **Alien QPS:** 15908.8 [15064.5, 22209.9]
  - **FAISS QPS:** 15434.9 [11133.7, 21948.4]
  - **Alien/FAISS:** 1.03
- **ivf4k:**
  - **param:** nprobe=64
  - **Alien R@10:** 1.00
  - **FAISS R@10:** 1.00
  - **Alien QPS:** 4079.7 [3927.1, 5206.1]
  - **FAISS QPS:** 3989.1 [3544.9, 5304.2]
  - **Alien/FAISS:** 1.02
- **pq16:**
  - **param:** nprobe=4
  - **Alien R@10:** 0.18
  - **FAISS R@10:** 0.17
  - **Alien QPS:** 77759.1 [71532.6, 86890.0]
  - **FAISS QPS:** 58586.5 [57211.8, 68476.8]
  - **Alien/FAISS:** 1.33
- **pq16:**
  - **param:** nprobe=16
  - **Alien R@10:** 0.18
  - **FAISS R@10:** 0.17
  - **Alien QPS:** 20440.3 [18440.9, 22412.5]
  - **FAISS QPS:** 15662.1 [14718.2, 17930.7]
  - **Alien/FAISS:** 1.31
- **pq16:**
  - **param:** nprobe=64
  - **Alien R@10:** 0.18
  - **FAISS R@10:** 0.17
  - **Alien QPS:** 5631.1 [5118.1, 5893.6]
  - **FAISS QPS:** 4243.8 [4027.9, 4511.2]
  - **Alien/FAISS:** 1.33
- **pq32:**
  - **param:** nprobe=4
  - **Alien R@10:** 0.37
  - **FAISS R@10:** 0.38
  - **Alien QPS:** 47218.8 [42440.7, 54478.2]
  - **FAISS QPS:** 44266.6 [42478.1, 50632.6]
  - **Alien/FAISS:** 1.07
- **pq32:**
  - **param:** nprobe=16
  - **Alien R@10:** 0.37
  - **FAISS R@10:** 0.38
  - **Alien QPS:** 11626.0 [10683.5, 13259.7]
  - **FAISS QPS:** 11407.4 [10143.3, 11757.3]
  - **Alien/FAISS:** 1.02
- **pq32:**
  - **param:** nprobe=64
  - **Alien R@10:** 0.37
  - **FAISS R@10:** 0.38
  - **Alien QPS:** 3209.3 [3022.6, 3594.2]
  - **FAISS QPS:** 2985.8 [2759.3, 3401.0]
  - **Alien/FAISS:** 1.07
- **hnsw16:**
  - **param:** ef=16
  - **Alien R@10:** 0.63
  - **FAISS R@10:** 0.63
  - **Alien QPS:** 248033.2 [209315.5, 264542.0]
  - **FAISS QPS:** 109975.7 [42596.1, 133789.1]
  - **Alien/FAISS:** 2.26
- **hnsw16:**
  - **param:** ef=64
  - **Alien R@10:** 0.80
  - **FAISS R@10:** 0.81
  - **Alien QPS:** 108953.4 [94114.5, 119095.8]
  - **FAISS QPS:** 103905.2 [60041.2, 110917.8]
  - **Alien/FAISS:** 1.05
- **hnsw16:**
  - **param:** ef=256
  - **Alien R@10:** 0.91
  - **FAISS R@10:** 0.92
  - **Alien QPS:** 42843.0 [39627.9, 51031.6]
  - **FAISS QPS:** 37607.2 [36211.5, 41243.2]
  - **Alien/FAISS:** 1.14
- **hnsw32:**
  - **param:** ef=16
  - **Alien R@10:** 0.76
  - **FAISS R@10:** 0.82
  - **Alien QPS:** 205642.8 [157058.2, 262649.1]
  - **FAISS QPS:** 165069.1 [70727.6, 185750.8]
  - **Alien/FAISS:** 1.25
- **hnsw32:**
  - **param:** ef=64
  - **Alien R@10:** 0.91
  - **FAISS R@10:** 0.92
  - **Alien QPS:** 100469.1 [84969.1, 120952.5]
  - **FAISS QPS:** 70933.6 [41383.7, 105546.0]
  - **Alien/FAISS:** 1.42
- **hnsw32:**
  - **param:** ef=256
  - **Alien R@10:** 0.96
  - **FAISS R@10:** 0.97
  - **Alien QPS:** 44522.4 [39754.0, 51533.7]
  - **FAISS QPS:** 35166.6 [31593.9, 43557.9]
  - **Alien/FAISS:** 1.27

- **ivf1k:**
  - **Alien build s:** 2.77
  - **FAISS build s:** 3.24
  - **Alien MiB:** 700
  - **FAISS MiB (serialized):** 496
- **ivf4k:**
  - **Alien build s:** 11.38
  - **FAISS build s:** 9.48
  - **Alien MiB:** 682
  - **FAISS MiB (serialized):** 497
- **pq16:**
  - **Alien build s:** 5.64
  - **FAISS build s:** 3.32
  - **Alien MiB:** 33
  - **FAISS MiB (serialized):** 23
- **pq32:**
  - **Alien build s:** 8.66
  - **FAISS build s:** 2.90
  - **Alien MiB:** 55
  - **FAISS MiB (serialized):** 38
- **hnsw16:**
  - **Alien build s:** 10.14
  - **FAISS build s:** 8.63
  - **Alien MiB:** 668
  - **FAISS MiB (serialized):** 625
- **hnsw32:**
  - **Alien build s:** 10.10
  - **FAISS build s:** 13.96
  - **Alien MiB:** 796
  - **FAISS MiB (serialized):** 747

#### BASE retrieval path vs new ANN engine: n=20000 d=64 nq=64 k=10 IP, threads=16, 7 interleaved reps

- **BASE pure topk-dot-retrieve (matmul+argsort):**
  - **R@10 vs pure exact:** 1.00
  - **QPS median [p10, p90]:** 0.4 [0.4, 0.4]
  - **speedup vs BASE:** 1.00
- **Alien ANN flat (exact):**
  - **R@10 vs pure exact:** 1.00
  - **QPS median [p10, p90]:** 36988.2 [33092.8, 41916.6]
  - **speedup vs BASE:** 98001.5
- **Alien ANN HNSW M=16 ef=64:**
  - **R@10 vs pure exact:** 0.75
  - **QPS median [p10, p90]:** 60267.5 [23122.8, 67378.1]
  - **speedup vs BASE:** 159680.8

Summary: at 100k vectors Alien leads FAISS on IVF-Flat (1.2x to 7.2x) and IVF-PQ (1.2x to
3.6x) at equal recall, is on par for HNSW (0.88x to 1.17x) and slower for exact flat search
(0.88x; FAISS uses BLAS GEMM, Alien keeps the bit-exact SEQ order). At 1M vectors the scans are
memory bound and the engines converge: IVF-Flat 0.94x to 2.9x, IVF-PQ 1.02x to 1.33x, HNSW
1.05x to 2.3x, though Alien's HNSW `M=32` recall at `ef=16` is lower (0.76 vs 0.82, equal
within 0.01 from `ef=64`). FAISS builds IVF-PQ faster (it subsamples PQ training) and `nlist=4096`
k-means slightly faster; Alien builds HNSW `M=32` faster.
