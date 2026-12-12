# Text formats benchmark (YAML, TOML, XML, Markdown)

Pinned, SHA-256-verified 6-language benchmark comparing Alien `-O2` against C, Rust, Go, Node V8, and Python 3 on ~1.5-1.8 MiB YAML, TOML, XML, and CommonMark Markdown corpora using process-level `wait4` wall/CPU/RSS timing plus in-process op timing.

## Run

```sh
taskset -c 0 ./bench/textfmt/run.aln --out bench/textfmt/results.json --reps 7
```

All tool version banners, per-run samples, medians, and host load averages are recorded directly into [`results.json`](results.json).

## Open Compiler Optimization Opportunities (Active WIP)

- **YAML, TOML, XML, and Markdown (Active WIP vs C and Rust):** Alien beats Go on YAML, TOML, and XML, beats Rust wall time on XML, and beats Node V8 and Python across all supported workloads, while trailing C and Rust on in-process op time and Go on Markdown.
- **Persistent AST allocation and scanner dispatch:** Reference C and Rust parsers build flat arena/slice ASTs with zero GC write barriers; eliminating per-token heap allocations and specializing hot byte-scanning loops are active compiler/runtime optimization opportunities.
