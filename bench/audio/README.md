# FLAC Audio Codec Benchmark

Compares pure-Alien FLAC decode and encode (`lib/flac_dec.aln`, `lib/flac_enc.aln`) against `soundfile` (`libsndfile`/`libFLAC`) and the `flac` CLI on a 60-second stereo PCM stream with exact SHA-256 PCM parity (`b24551ddd4e84ff944f08de4893d60ba163925acab7b11f906c18a52d97266c5`).

## Run

```sh
PATH="$PWD/build:$PATH" ./bench/audio/run.aln --out-json bench/audio/results.json
```

## Verified Results & Active WIP (`results.json`, CPU 144 / 144-159, 5 Rounds x 5 Reps, `soundfile 0.14.0` / `libsndfile 1.2.2` / bundled `libFLAC`, all 11 arms `med/min <= 1.014`, `flac` CLI omitted on this host)

Exact SHA-256 PCM parity (`b24551ddd4e84ff944f08de4893d60ba163925acab7b11f906c18a52d97266c5`) and Alien-encoded stream decode round-trip verified by `soundfile`:

- **1-core encode (`2/2 #1` vs `soundfile`/`libFLAC`):**
  - **Level 5 (`#1`):** Alien **`81.08 ms`** (`4,132,203 B`; **`1.02x`** faster than `soundfile`/`libFLAC` `82.65 ms`, `4,131,867 B`).
  - **Level 8 (`#1`):** Alien **`112.38 ms`** (`4,098,683 B`; **`1.94x`** faster than `soundfile`/`libFLAC` `217.66 ms`, `4,070,768 B`).
- **1-core decode (`#1` no-MD5; MD5-verified `Active WIP` vs `soundfile`/`libFLAC`):** Alien **`53.99 ms`** (no MD5, **`1.20x`** faster than `soundfile`/`libFLAC` `64.72 ms`) and `71.70 ms` (MD5 verified, `+10.8%` vs `soundfile`/`libFLAC` `64.72 ms`, `Active WIP`).
- **16-core multicore throughput (Alien parallel `pmap-vec`; `soundfile` baseline is single-core):** Alien 16-core decode **`23.08 ms`** (no MD5) / **`39.47 ms`** (MD5 verified) and 16-core encode **`22.07 ms`** (level 5) / **`22.40 ms`** (level 8). Single-core MD5-verified decode (`71.70` vs `64.72 ms`) remains `Active WIP (optimization in progress)`.
