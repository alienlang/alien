# FLAC Audio Codec Benchmark

Compares pure-Alien FLAC decode and encode (`lib/flac_dec.aln`, `lib/sound_mods/flac_enc.aln`) against `soundfile` (`libsndfile`/`libFLAC`) and the `flac` CLI on a 60-second stereo PCM stream with exact SHA-256 PCM parity (`b24551ddd4e84ff944f08de4893d60ba163925acab7b11f906c18a52d97266c5`).

## Run

```sh
PATH="$PWD/build:$PATH" ./bench/audio/run.aln --out-json bench/audio/results.json
```

## Verified Results & Near-Tie Disclosure (`results.json`, CPU 92 / 16 threads, 5 Rounds x 5 Reps, `soundfile 0.14.0` / `libsndfile 1.2.2` / bundled `libFLAC`, all 11 arms `med/min <= 1.021`, `flac` CLI omitted on this host)

Exact SHA-256 PCM parity (`b24551ddd4e84ff944f08de4893d60ba163925acab7b11f906c18a52d97266c5`) and Alien-encoded stream decode round-trip verified by `soundfile`:

- **1-core encode (`2/2 #1` vs `soundfile`/`libFLAC`):**
  - **Level 5 (`#1`):** Alien **`78.35 ms`** (`4,132,203 B`; **`1.06x`** faster than `soundfile`/`libFLAC` `82.68 ms`, `4,131,867 B`).
  - **Level 8 (`#1`):** Alien **`108.95 ms`** (`4,098,683 B`; **`2.00x`** faster than `soundfile`/`libFLAC` `217.45 ms`, `4,070,768 B`).
- **1-core decode (`#1` no-MD5; MD5-verified `+1.27%` near-tie vs `soundfile`/`libFLAC`):** Alien **`48.84 ms`** (no MD5, **`1.33x`** faster than `soundfile`/`libFLAC` `64.89 ms`) and **`65.71 ms`** (MD5 verified, `0.987x` / `+1.27%` within-3% near-tie vs `soundfile`/`libFLAC` `64.89 ms`).
- **16-core multicore throughput (Alien parallel `pmap-vec`; `soundfile` baseline is single-core):** Alien 16-core decode **`19.34 ms`** (no MD5, **`3.35x`** vs 1c `soundfile`) / **`35.63 ms`** (MD5 verified, **`1.82x`** vs 1c `soundfile`) and 16-core encode **`19.22 ms`** (level 5, **`4.30x`**) / **`19.54 ms`** (level 8, **`11.13x`**).
