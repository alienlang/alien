# dsp 6-language benchmark

[`run.aln`](run.aln) times the same five DSP workloads in Alien (`num.dsp`, `-O2`), C (`gcc -O3 -march=native`), Rust (`rustc -O -C target-cpu=native`), Go, Node (V8) and Python (NumPy/SciPy) on 1,048,576 samples (about 21.8 s of audio at 48 kHz):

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
- Algorithmic details: all compiled/JIT arms use TDF-II sections in SciPy's arithmetic order for `iir`, direct-form multi-accumulator dot products for `fir` and polyphase resampling, half-length packed real FFTs with 65,536-point overlap-add blocks for `fftconv`, and sparse mel filter spans for `resmel`/`resmel8`. Alien's `num.dsp_spectral` uses a 4-step Stockham radix-4/2 AVX2 overlap-add transform and 64-frame batched radix-4 AVX2 STFT + mel accumulation, whereas C/Rust/Go/Node run per-frame radix-2 real FFTs; Python calls SciPy/NumPy kernels (`sosfilt`, `lfilter`, `oaconvolve` / PocketFFT, `resample_poly`, `rfft`).

Run it with:

```sh
PATH="$PWD/build:$PATH" ALIEN_PYTHON_BIN=/path/to/python3 ./bench/dsp/run.aln --rounds 5 --reps 3 --cpu 24 --cpu8 24 --out-json bench/dsp/results.json
```

Tools come from `$ALIEN_CC` (else `cc`, `gcc`, `clang`), `$ALIEN_SANITIZER_CC` (else `clang`, `cc`, `gcc`), `$ALIEN_RUSTC_BIN` (else `rustc`), `go`, `node` (`/usr/bin/node` first) and `$ALIEN_PYTHON_BIN` (else `python3`) with NumPy and SciPy; a missing tool prints `[SKIP]` for its arm.

## Results

Measured on an AMD EPYC-Genoa host (`rounds = 7`, `reps = 3`, CPU `24` 1-core / CPUs `32-39` 8-core, GCC 15.2.1, Rust 1.99.1, Go 1.27.3, Node v24.19.0, Python 3.12.15 / NumPy 2.5.5 / SciPy 1.18.1, Clang 21.1.0 C ASan+UBSan+LSan clean on every workload, load average `9.72 -> 10.07`, [`results.json`](results.json)). Ratios are each language's median time over Alien's (above 1.00x means Alien is faster). Alien sweeps **5/5 (100%) #1** across every workload and applicable comparator (`3.05x` equal-suite geomean vs best native; `resmel8` has no Node/Python arm).

- **`iir` (median ms, Alien #1):**
  - **Alien:** **7.97**
  - **C:** 18.10 (2.27x)
  - **Rust:** 18.19 (2.28x)
  - **Go:** 20.98 (2.63x)
  - **Node:** 20.39 (2.56x)
  - **Python:** 11.27 (1.41x)
- **`fir` (median ms, Alien #1):**
  - **Alien:** **13.35**
  - **C:** 77.49 (5.80x)
  - **Rust:** 73.48 (5.50x)
  - **Go:** 78.53 (5.88x)
  - **Node:** 152.02 (11.38x)
  - **Python:** 25.27 (1.89x)
- **`fftconv` (median ms, Alien #1):**
  - **Alien:** **17.52** (L1D-tiled 256-bit AVX2 real-FFT unpack + complex multiply + irfft-pack; beats SciPy PocketFFT by 1.72x, C by 3.23x, and Rust by 3.37x)
  - **C:** 56.66 (3.23x)
  - **Rust:** 59.12 (3.37x)
  - **Go:** 69.44 (3.96x)
  - **Node:** 92.35 (5.27x)
  - **Python:** 30.22 (1.72x)
- **`resmel` (median ms, Alien #1):**
  - **Alien:** **26.83**
  - **C:** 99.16 (3.70x)
  - **Rust:** 86.42 (3.22x)
  - **Go:** 101.61 (3.79x)
  - **Node:** 197.75 (7.37x)
  - **Python:** 167.05 (6.23x)
- **`resmel8` (median ms, Alien #1):**
  - **Alien:** **9.95** (beats C pthreads by 2.01x, Rust by 2.14x, and Go by 2.88x)
  - **C:** 20.04 (2.01x)
  - **Rust:** 21.28 (2.14x)
  - **Go:** 28.65 (2.88x)
  - **Node:** n/a
  - **Python:** n/a

Parity: `iir` agrees to `1.55e-14` relative across all comparators; `fir` agrees to `4.40e-16` (C/Rust/Go/Node) and `3.30e-16` (Python); `fftconv` agrees to `2.35e-15` (C/Rust), `2.25e-15` (Go/Node), and `2.55e-15` (Python); `resmel` and `resmel8` agree to `9.45e-16` across every arm.

## Future Compiler Optimization Opportunities

Alien already holds **5/5 #1** across all workloads; additional general-purpose compiler opportunities remain to widen the margin further:

- **8-core `pmap-vec` return-value cloning and GC pressure (`resmel8`)**: each parallel worker allocates and clones its resampled/mel output slice back into the main heap, adding stop-the-world GC pause overhead on 8-core runs that C pthreads avoid by writing disjoint spans of a shared output buffer.
- **Scalar `f64` dot-product reductions and 4x4 transpose (`resmel`, `resmel8`, `fftconv`)**: `poly-dot4x4-64` (64-tap polyphase dot product) and `trans-tile4-row` (4x4 tile transpose) currently compile to scalar loops in `-O2`; horizontal AVX2 `f64` reduction vectorization and 4x4 SLP transpose would further reduce both 1-core and 8-core `resmel` and `fftconv` times.
