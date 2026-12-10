# dsp 6-language benchmark

[`run.aln`](run.aln) times the same four DSP workloads in Alien (`dsp`, `-O2`), C (`-O3 -march=native`), Rust (`rustc -O -C target-cpu=native`), Go, Node (V8) and Python (NumPy/SciPy) on 1,048,576 samples (about 21.8 s of audio at 48 kHz):

- **`iir`:** 8th-order Butterworth lowpass at 1 kHz as 4 transposed direct form II biquads (`scipy.signal.sosfilt` arithmetic)
- **`fir`:** 129-tap Hamming lowpass at 4 kHz, direct form (`scipy.signal.lfilter(h, 1, x)`)
- **`fftconv`:** full linear convolution with a 16,384-tap reverb IR by FFT overlap-add (`scipy.signal.oaconvolve`)
- **`resmel`:** 44.1 kHz -> 48 kHz polyphase resampling (160/147, Kaiser(14) prototype with 10,241 taps) followed by a centered 2048-point, hop-512, 128-band Slaney mel spectrogram
- **`resmel8`:** `resmel` on 8 cores: Alien `pmap-vec`, C pthreads, Rust scoped threads, Go goroutines (Node and Python have no 8-core arm)

## Method

- [`alien_arm.aln`](alien_arm.aln) writes the shared inputs (signal, SOS coefficients, FIR taps, IR, padded polyphase filter and its parameters, window, mel filterbank) as raw little-endian doubles; every arm reads the same files, so only the processing is timed.
- Every arm runs `--reps` timed runs after a warm-up and reports the median; arms are interleaved round by round (the start position rotates) and the table reports the median over `--rounds` rounds. One-core arms are pinned with `taskset` to `--cpu`, 8-core arms to the 8 CPUs from `--cpu8`. NumPy's BLAS is limited to one thread.
- Every output is compared with Alien's and must agree to 1e-12 relative (the IIR outputs of all six languages are bit-identical; the others differ in the last bits because summation orders differ).
- The C arm is also built with `-fsanitize=address,undefined` (LeakSanitizer on) and run once per workload; the run prints `[SKIP]` when no compiler on the host links the sanitizer runtimes.
- The C, Rust, Go and Node arms use the same algorithms as Alien (TDF-II sections in scipy's arithmetic order, the four-accumulator dot product of `dsp` for the FIR and every polyphase output, radix-2 real FFTs with half-length packing and overlap-add blocks of `4 * next_pow2(K)` points, sparse mel spans); Python calls the SciPy and NumPy kernels.

Run it with:

```sh
PATH="$PWD/build:$PATH" ALIEN_PYTHON_BIN=/path/to/python3 ./bench/dsp/run.aln --rounds 5 --reps 3 --cpu 2 --cpu8 8 --out-json bench/dsp/results.json
```

Tools come from `$ALIEN_CC` (else `cc`, `gcc`, `clang`), `$ALIEN_RUSTC_BIN` (else `rustc`), `go`, `node` (`/usr/bin/node` first) and `$ALIEN_PYTHON_BIN` (else `python3`) with NumPy and SciPy; a missing tool prints `[SKIP]` for its arm.

## Results

Run of 2026-12-06 on an otherwise idle 44-vCPU Intel Xeon Platinum 8339HC (1.8 GHz) VM, load average 3.2 before and 4.5 after; 7 rounds of 3 timed runs each, 1-core arms on CPU 2 and 8-core arms on CPUs 8-15 ([`results.json`](results.json)). Tools: GCC 11.5, rustc 1.100.1, Go 1.27.3, Node 16.20, Python 3.9 with NumPy 2.0.2 and SciPy 1.13.1. Ratios are each language's time over Alien's (above 1.00x means Alien is faster).

- **`iir`:**
  - **Alien:** 31.27
  - **C:** 29.04 (0.93x)
  - **Rust:** 28.27 (0.90x)
  - **Go:** 36.23 (1.16x)
  - **Node:** 37.32 (1.19x)
  - **Python:** 18.07 (0.58x)
- **`fir`:**
  - **Alien:** 241.68
  - **C:** 51.41 (0.21x)
  - **Rust:** 136.93 (0.57x)
  - **Go:** 138.23 (0.57x)
  - **Node:** 280.63 (1.16x)
  - **Python:** 33.67 (0.14x)
- **`fftconv`:**
  - **Alien:** 206.37
  - **C:** 76.88 (0.37x)
  - **Rust:** 85.23 (0.41x)
  - **Go:** 99.35 (0.48x)
  - **Node:** 167.18 (0.81x)
  - **Python:** 59.26 (0.29x)
- **`resmel`:**
  - **Alien:** 371.09
  - **C:** 125.30 (0.34x)
  - **Rust:** 165.72 (0.45x)
  - **Go:** 197.61 (0.53x)
  - **Node:** 359.74 (0.97x)
  - **Python:** 249.05 (0.67x)
- **`resmel8`:**
  - **Alien:** 98.46
  - **C:** 21.94 (0.22x)
  - **Rust:** 33.73 (0.34x)
  - **Go:** 38.57 (0.39x)
  - **Node:** n/a
  - **Python:** n/a

Parity: the `iir` and `fir` outputs of Alien, C, Rust, Go and Node are bit-identical (SciPy's `lfilter` differs by at most 3.8e-16 relative); `fftconv` agrees to 1.3e-15 and `resmel` to 6.8e-16 relative in every language. The C arm is clean under ASan, UBSan and LeakSanitizer on every workload.

## Where Alien loses, and why

Alien is within 11% of C and Rust on the IIR cascade and ahead of Go and Node there, ahead of Node on the FIR, and behind C, Rust and Go elsewhere. The causes, measured while writing `dsp`:

- **Scalar dot products (`fir`, the resampler inside `resmel`)**: every arm runs the same four-accumulator dot product (135 M multiply-adds for `fir`). GCC packs the four accumulators into one AVX register and reaches 0.38 ns per multiply-add; Alien runs the loop scalar with two bounds-checked loads per multiply-add, 1.8 ns at 1.8 GHz. A variant computing two outputs per pass with eight accumulators shares the tap loads but ran 2.7x slower, so the extra loop parameters cost more than the loads they save. SciPy's `lfilter` calls a vectorized correlation kernel.
- **IIR**: TDF-II sections are a serial recurrence in every language; Alien is 8% behind C and 11% behind Rust. SciPy's `sosfilt` is faster because it runs every section per sample with the states in registers; a fused four-section Alien loop measured no faster, because the generated code calls the runtime writability check on every `f64-vec-set` of a unique vector.
- **`fft` transforms (`fftconv`, the mel stage of `resmel`)**: `fft`'s `irfft-with-plan` recomputes its twiddles with `mp/cos`/`mp/sin` on every call and measured 2.6-2.8x slower than `rfft-with-plan` at 65,536 and 262,144 points, and `rfft-with-plan` does the same when the half length is below 4,096. `dsp` therefore runs each overlap-add inverse as one half-length complex inverse FFT of the packed spectrum, and each STFT frame as one half-length complex FFT of its even and odd samples, both with twiddles computed once per call; overlap-add blocks stop at 65,536 points because larger blocks leave L2 (these changes took `fftconv` from 330 ms to 206 ms here). What remains is the transform itself: below 4,096 points `fft` runs a scalar radix kernel, and the 1,024-point complex FFT behind each 2,048-sample frame is the largest cost of the mel stage.
- **8-core scaling (`resmel8`)**: Alien gains 3.8x from 8 cores where C gains 5.7x. `pmap-vec` workers that allocate per frame (FFT buffers) contend in the allocator: a micro-benchmark allocating 16 KiB vectors in 8 workers ran no faster than one core, while pure arithmetic scaled 7.3x.

These are compiler, runtime and `fft` costs rather than `dsp` algorithms; the numbers above are the baseline for that work.
