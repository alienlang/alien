# Renderer split manifests

Each manifest records one contiguous split in `RENDER_MODULES` order. Replay the checks at the mechanical split commit, before helper extraction and standalone formatting:

```sh
for manifest in tools/render/split-manifests/*.sexp; do
    ./build/alien-run --lib-dir lib tools/scripts/split-file.aln \
        --check --source-rev HEAD^ --manifest "$manifest" || exit 1
done
```

The commands assume the mechanical split commit is checked out and its parent is the unsplit baseline. The original shards and definitions remain in the same concatenation order.
