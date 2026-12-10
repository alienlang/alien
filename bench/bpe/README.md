# Native BPE benchmark

From the repository root, with `build/alien` and `build/alien-run` built:

```sh
scratch=$(mktemp -d)
python3 -m pip install --target "$scratch/python" tiktoken==0.14.0
npm install --prefix "$scratch" --ignore-scripts @dqbd/tiktoken@1.0.22
export PATH="$PWD/build:$PATH"
export PYTHONPATH="$scratch/python" NODE_PATH="$scratch/node_modules"
./bench/bpe/run.aln "$scratch" 0,1,2,3,4,5,6,7
```

Use eight distinct physical cores available to this process (the first is also the single-core pin). `ALIEN_PYTHON_BIN`, `ALIEN_NODE_BIN`, `ALIEN_GO_BIN`, `ALIEN_BIN` and `CC` override tool locations. The C arm requires PCRE2 development headers with JIT, with `pkg-config`, plus pthreads. Go builds against the pinned `tiktoken-go` and first needs its dependencies in the Go module cache or access to a Go proxy. Python may need to fetch the published cl100k ranks once; set `TIKTOKEN_CACHE_DIR` to select a prepopulated cache. Native library users need none of these benchmark dependencies.

`oracle.py` generates 64 independent documents of 64 KiB each (exactly 4 MiB of UTF-8) containing code, prose, JSON, numbers, and multiple non-ASCII scripts. Every arm loads the same 100,256 cl100k ranks. C `-O3` uses PCRE2 for the split, an independent hash table and BPE loop, and pthreads; Go uses a pinned pure-Go implementation and goroutines; Node uses Rust/Wasm and worker threads; Python uses the Rust extension and a thread pool; Alien `-O2` uses the native suite and `pmap-vec`.

Before timing, the runner checks SHA-256 of the concatenated little-endian u32 outputs at both affinities against every other arm. It also hashes the raw decoded bytes from exactly 1,000,000 IDs. It prints nine rounds and decimal MB/s medians. Arms rotate; only one process group runs at a time. Times are measured inside each process after the inputs and model have loaded and exclude verification/output I/O. Eight-core times include delivering results to the caller. Decode repeats the first document's ID sequence, slices it at 1,000,000 IDs, and measures raw bytes produced (not UTF-8 repair). Training measures the native incremental trainer on the first 1 MiB of the fixture and checks that it reaches 4,096 vocabulary entries. The comparison APIs do not expose the same deterministic trainer, so this is a native-only training measurement.

The runner prints start/end `uptime` and the CPU masks. Do not use measurements from a shared, saturated host to claim a speed ranking.
