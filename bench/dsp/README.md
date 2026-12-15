# dsp 6-language benchmark

[`run.aln`](run.aln) times the same five DSP workloads in Alien (`dsp`, `-O2`), C (`gcc -O3 -march=native`), Rust (`rustc -O -C target-cpu=native`), Go, Node (V8) and Python (NumPy/SciPy) on 1,048,576 samples (about 21.8 s of audio at 48 kHz):

- **`iir`:** 8th-order Butterworth lowpass at 1 kHz as 4 transposed direct form II biquads (`scipy.signal.sosfilt` arithmetic)
- **`fir`:** 129-tap Hamming lowpass at 4 kHz, direct form (`scipy.signal.lfilter(h, 1, x)`)
- **`fftconv`:** full linear convolution with a 16,384-tap reverb IR by FFT overlap-add (`scipy.signal.oaconvolve`)
- **`resmel`:** 44.1 kHz -> 48 kHz polyphase resampling (160/147, Kaiser(14) prototype with 10,241 taps) followed by a centered 2048-point, hop-512, 128-band Slaney mel spectrogram
- **`resmel8`:** `resmel` on 8 cores: Alien `pmap-vec`, C pthreads, Rust scoped threads, Go goroutines (Node and Python have no 8-core arm)

## Method

- [`alien_arm.aln`](alien_arm.aln) writes the shared inputs (signal, SOS coefficients, FIR taps, IR, padded polyphase filter and its parameters, window, mel filterbank) as raw little-endian doubles; every arm reads the same files, so only the processing is timed.
- Every arm runs `--reps` timed runs after a warm-up and reports the median; arms are interleaved round by round (the start position rotates) and the results report the median over `--rounds` rounds. One-core arms are pinned with `taskset` to `--cpu`, 8-core arms to the 8 CPUs starting at `--cpu8`. NumPy's BLAS is limited to one thread.
- Every output is compared with Alien's and must agree to 1e-12 relative (the IIR outputs of all six languages are bit-identical; the others differ only in the last bits because summation orders differ).
- The C arm is also built with `-fsanitize=address,undefined` (LeakSanitizer on) and run once per workload; the run prints `[SKIP]` when no compiler on the host links the sanitizer runtimes.
- Algorithmic details: all compiled/JIT arms use TDF-II sections in SciPy's arithmetic order for `iir`, direct-form multi-accumulator dot products for `fir` and polyphase resampling, half-length packed real FFTs with 65,536-point overlap-add blocks for `fftconv`, and sparse mel filter spans for `resmel`/`resmel8`. Alien's `dsp_spectral` uses a 4-step Stockham radix-4/2 AVX2 overlap-add transform and 64-frame batched radix-4 AVX2 STFT + mel accumulation, whereas C/Rust/Go/Node run per-frame radix-2 real FFTs; Python calls SciPy/NumPy kernels (`sosfilt`, `lfilter`, `oaconvolve` / PocketFFT, `resample_poly`, `rfft`).

Run it with:

```sh
PATH="$PWD/build:$PATH" ALIEN_PYTHON_BIN=/path/to/python3 ./bench/dsp/run.aln --rounds 5 --reps 3 --cpu 24 --cpu8 24 --out-json bench/dsp/results.json
```

Tools come from `$ALIEN_CC` (else `cc`, `gcc`, `clang`), `$ALIEN_SANITIZER_CC` (else `clang`, `cc`, `gcc`), `$ALIEN_RUSTC_BIN` (else `rustc`), `go`, `node` (`/usr/bin/node` first) and `$ALIEN_PYTHON_BIN` (else `python3`) with NumPy and SciPy; a missing tool prints `[SKIP]` for its arm.

## Results

Measured on an AMD EPYC-Genoa host (`rounds = 5`, `reps = 3`, load average `18.75 -> 16.02`, [`results.json`](results.json)). Ratios are each language's median time over Alien's (above 1.00x means Alien is faster).

- **`iir` (median ms, Alien #1):**
  - **Alien:** 7.17
  - **C:** 18.01 (2.51x)
  - **Rust:** 18.16 (2.53x)
  - **Go:** 20.70 (2.89x)
  - **Node:** 20.35 (2.84x)
  - **Python:** 9.67 (1.35x)
- **`fir` (median ms, Alien #1):**
  - **Alien:** 15.37
  - **C:** 26.51 (1.73x)
  - **Rust:** 73.72 (4.80x)
  - **Go:** 78.46 (5.11x)
  - **Node:** 152.13 (9.90x)
  - **Python:** 23.55 (1.53x)
- **`fftconv` (median ms, Active WIP vs SciPy PocketFFT):**
  - **Alien:** 26.60 (L1D-tiled 256-bit AVX2 real-FFT unpack + complex multiply + irfft-pack; beats C by 1.91x and Rust by 2.20x, vs SciPy PocketFFT `23.87 ms`)
  - **C:** 50.78 (1.91x)
  - **Rust:** 58.40 (2.20x)
  - **Go:** 68.69 (2.58x)
  - **Node:** 90.35 (3.40x)
  - **Python:** 23.87 (0.90x)
- **`resmel` (median ms, Alien #1):**
  - **Alien:** 38.77
  - **C:** 62.52 (1.61x)
  - **Rust:** 87.66 (2.26x)
  - **Go:** 102.48 (2.64x)
  - **Node:** 199.69 (5.15x)
  - **Python:** 120.84 (3.12x)
- **`resmel8` (median ms, Active WIP, 1.2% behind C; beats Rust & Go):**
  - **Alien:** 14.06 (beats Rust `21.99 ms` by 1.56x and Go `28.25 ms` by 2.01x; Active WIP, 1.2% behind C `13.90 ms`)
  - **C:** 13.90 (0.99x)
  - **Rust:** 21.99 (1.56x)
  - **Go:** 28.25 (2.01x)
  - **Node:** n/a
  - **Python:** n/a

Parity: the `iir` and `fir` outputs of Alien, C, Rust, Go and Node are bit-identical (`0.0` relative error; SciPy `lfilter` differs by `3.85e-16` relative); `fftconv` agrees to `2.35e-15` (C/Rust/Node), `2.45e-15` (Go) and `2.94e-15` (Python); `resmel` and `resmel8` agree to `9.45e-16` across every arm.

## Open Compiler Optimization Opportunities

Alien leads `iir`, `fir`, and `resmel` and beats all compiled rivals on `fftconv` (`1.91x` C / `2.20x` Rust) and Rust/Go on `resmel8`, while trailing SciPy PocketFFT on `fftconv` (`26.60 ms` vs `23.87 ms`, Active WIP) and C pthreads on `resmel8` (`14.06 ms` vs `13.90 ms`, Active WIP, `1.2%` behind C):

- **8-core `pmap-vec` return-value cloning and GC pressure (`resmel8`)**: each parallel worker allocates and clones its resampled/mel output slice back into the main heap, adding stop-the-world GC pause overhead on 8-core runs that C pthreads avoid by writing disjoint spans of a shared output buffer.
- **Scalar `f64` dot-product reductions and 4x4 transpose (`resmel`, `resmel8`, `fftconv`)**: `poly-dot4x4-64` (64-tap polyphase dot product) and `trans-tile4-row` (4x4 tile transpose) currently compile to scalar loops in `-O2`; horizontal AVX2 `f64` reduction vectorization and 4x4 SLP transpose would further reduce both 1-core and 8-core `resmel` and `fftconv` times.
