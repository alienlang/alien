# bench/dsp/baseline_scipy.py -- Python/NumPy/SciPy baseline arm for bench/dsp: scipy.signal.sosfilt, lfilter,
# oaconvolve and resample_poly (with the same Kaiser(14) prototype as the other arms), then a numpy.fft mel
# spectrogram (single-threaded BLAS; resmel8 is not run for Python).
# Usage: python3 baseline_scipy.py <iir|fir|fftconv|resmel> <data-dir> <reps>
# Prints "RESULT <workload> <median-ms> <checksum>" and writes out_python_<workload>.bin.
import os
import sys
import time

import numpy as np
import scipy.signal as ss


def rd(d, name):
    return np.fromfile(os.path.join(d, name), dtype='<f8')


def resmel(x, hq, win, fb, par):
    up, down, pre, n_out, nm = (int(round(v)) for v in par)
    half = 32 * max(up, down)
    pre_pad = down - half % down
    h = hq[pre_pad:pre_pad + 2 * half + 1] / up
    y = ss.resample_poly(x, up, down, window=h)
    assert y.size == n_out
    nfft = win.size
    sig = np.pad(y, nfft // 2)
    frames = 1 + (sig.size - nfft) // 512
    idx = np.arange(nfft)[None, :] + 512 * np.arange(frames)[:, None]
    spec = np.fft.rfft(sig[idx] * win, axis=1)
    power = spec.real ** 2 + spec.imag ** 2
    return power @ fb.reshape(nm, nfft // 2 + 1).T


def main():
    wl, d, reps = sys.argv[1], sys.argv[2], max(1, int(sys.argv[3]))
    x, sos, fir, ir = rd(d, 'x.bin'), rd(d, 'sos.bin').reshape(-1, 6), rd(d, 'fir.bin'), rd(d, 'ir.bin')
    hq, win, fb, par = rd(d, 'hq.bin'), rd(d, 'win.bin'), rd(d, 'melfb.bin'), rd(d, 'params.bin')
    fns = {
        'iir': lambda: ss.sosfilt(sos, x),
        'fir': lambda: ss.lfilter(fir, [1.0], x),
        'fftconv': lambda: ss.oaconvolve(x, ir),
        'resmel': lambda: resmel(x, hq, win, fb, par),
    }
    if wl not in fns:
        print('unknown workload ' + wl, file=sys.stderr)
        sys.exit(2)
    times, out = [], None
    for rep in range(reps + 1):
        t0 = time.perf_counter()
        out = np.ascontiguousarray(fns[wl](), dtype=np.float64).ravel()
        if rep > 0:
            times.append((time.perf_counter() - t0) * 1e3)
    times.sort()
    out.astype('<f8').tofile(os.path.join(d, 'out_python_' + wl + '.bin'))
    print('RESULT %s %.3f %r' % (wl, times[len(times) // 2], float(np.sum(out))))


if __name__ == '__main__':
    main()
