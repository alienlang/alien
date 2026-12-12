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

Measured on an AMD EPYC-Genoa host (`rounds = 5`, `reps = 3`, 1-core arms pinned to CPU 48, 8-core arms pinned to CPUs 48-55, load average `9.81 -> 12.35`, [`results.json`](results.json)). Tools: GCC 15.2.1, rustc 1.100.1, Go 1.27.3, Node 24.19.0, Python 3.14 with NumPy 2.5.5 and SciPy 1.18.1. Ratios are each language's median time over Alien's (above 1.00x means Alien is faster).

- **`iir` (median ms, Alien #1):**
  - **Alien:** 8.80
  - **C:** 17.90 (2.03x)
  - **Rust:** 18.05 (2.05x)
  - **Go:** 20.60 (2.34x)
  - **Node:** 20.14 (2.29x)
  - **Python:** 11.15 (1.27x)
- **`fir` (median ms, Alien #1):**
  - **Alien:** 17.69
  - **C:** 77.33 (4.37x)
  - **Rust:** 73.41 (4.15x)
  - **Go:** 77.97 (4.41x)
  - **Node:** 151.50 (8.56x)
  - **Python:** 25.00 (1.41x)
- **`fftconv` (median ms, Active WIP vs SciPy PocketFFT):**
  - **Alien:** 28.73
  - **C:** 56.63 (1.97x)
  - **Rust:** 57.98 (2.02x)
  - **Go:** 68.89 (2.40x)
  - **Node:** 90.61 (3.15x)
  - **Python:** 27.59 (0.96x)
- **`resmel` (median ms, Alien #1):**
  - **Alien:** 58.98
  - **C:** 97.99 (1.66x)
  - **Rust:** 87.42 (1.48x)
  - **Go:** 101.32 (1.72x)
  - **Node:** 198.13 (3.36x)
  - **Python:** 157.32 (2.67x)
- **`resmel8` (median ms, Active WIP vs C):**
  - **Alien:** 21.40
  - **C:** 19.66 (0.92x)
  - **Rust:** 21.46 (1.00x)
  - **Go:** 29.31 (1.37x)
  - **Node:** n/a
  - **Python:** n/a

Parity: the `iir` and `fir` outputs of Alien, C, Rust, Go and Node are bit-identical (`0.0` relative error; SciPy `lfilter` differs by `3.85e-16` relative); `fftconv` agrees to `2.35e-15` (C/Rust/Node), `2.45e-15` (Go) and `2.94e-15` (Python); `resmel` and `resmel8` agree to `9.45e-16` across every arm. C arm under ASan + UBSan + LSan: **clean** on all 5 workloads.

## Open Compiler Optimization Opportunities

Alien leads `iir`, `fir`, and `resmel` and beats all compiled rivals on `fftconv` and Rust/Go on `resmel8`, while trailing SciPy PocketFFT slightly on `fftconv` (`28.73 ms` vs `27.59 ms`) and C pthreads on `resmel8` (`21.40 ms` vs `19.66 ms`, both Active WIP):

- **8-core `pmap-vec` return-value cloning and GC pressure (`resmel8`)**: each parallel worker allocates and clones its resampled/mel output slice back into the main heap, adding stop-the-world GC pause overhead on 8-core runs that C pthreads avoid by writing disjoint spans of a shared output buffer.
- **Scalar `f64` dot-product reductions and 4x4 transpose (`resmel`, `resmel8`, `fftconv`)**: `poly-dot4x4-64` (64-tap polyphase dot product) and `trans-tile4-row` (4x4 tile transpose) currently compile to scalar loops in `-O2`; horizontal AVX2 `f64` reduction vectorization and 4x4 SLP transpose would further reduce both 1-core and 8-core `resmel` and `fftconv` times.
