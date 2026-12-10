"""NumPy (OpenBLAS/pocketfft) benchmark baseline for FFT, RFFT, 2D-FFT, GEMM, LU, Cholesky, QR."""
import sys, time
import numpy as np


def gen_vec(n, seed):
    out = np.empty(n, dtype=np.float64)
    s = seed
    for i in range(n):
        s = (s * 1103515245 + 12345) & 0x7fffffff
        out[i] = (s % 20000) / 10000.0 - 1.0
    return out


def gen_mat(n, seed):
    return gen_vec(n * n, seed).reshape((n, n))


def main():
    wl = sys.argv[1] if len(sys.argv) > 1 else "fft_64k"
    reps = max(1, int(sys.argv[2])) if len(sys.argv) > 2 else 3

    if wl in ("fft_64k", "fft_1m"):
        n = 65536 if wl == "fft_64k" else 1048576
        s1, s2 = (101, 102) if n == 65536 else (103, 104)
        z = gen_vec(n, s1) + 1j * gen_vec(n, s2)
        out = np.fft.fft(z)
        t0 = time.perf_counter()
        for _ in range(reps):
            out = np.fft.fft(z)
        ms = (time.perf_counter() - t0) * 1000.0 / reps
        ck = out[0].real + out[0].imag + (out[17].real - out[17].imag) + out[n // 2].real + out[n - 1].real
        et = float(np.sum(np.abs(z) ** 2))
        ef = float(np.sum(np.abs(out) ** 2)) / n
        print(f"WORKLOAD {wl} MS {ms:.6f} CHECKSUM {ck:.15g} RESIDUAL {abs(et - ef) / et:.6e}")
    elif wl == "rfft_1m":
        n = 1048576
        x = gen_vec(n, 105)
        out = np.fft.rfft(x)
        t0 = time.perf_counter()
        for _ in range(reps):
            out = np.fft.rfft(x)
        ms = (time.perf_counter() - t0) * 1000.0 / reps
        ck = out[0].real + (out[17].real - out[17].imag) + out[n // 2].real
        et = float(np.dot(x, x))
        ef = (2.0 * float(np.sum(np.abs(out) ** 2)) - out[0].real ** 2 - out[n // 2].real ** 2) / n
        print(f"WORKLOAD {wl} MS {ms:.6f} CHECKSUM {ck:.15g} RESIDUAL {abs(et - ef) / et:.6e}")
    elif wl == "fft2_512":
        m = 512
        z = (gen_vec(m * m, 106) + 1j * gen_vec(m * m, 107)).reshape((m, m))
        out = np.fft.fft2(z)
        t0 = time.perf_counter()
        for _ in range(reps):
            out = np.fft.fft2(z)
        ms = (time.perf_counter() - t0) * 1000.0 / reps
        flat = out.ravel()
        ck = flat[0].real + flat[0].imag + (flat[513].real - flat[513].imag) + flat[m * m - 1].real
        et = float(np.sum(np.abs(z) ** 2))
        ef = float(np.sum(np.abs(out) ** 2)) / (m * m)
        print(f"WORKLOAD {wl} MS {ms:.6f} CHECKSUM {ck:.15g} RESIDUAL {abs(et - ef) / et:.6e}")
    elif wl.startswith("gemm_"):
        n = 256 if "256" in wl else 512
        s1, s2 = (201, 202) if n == 256 else (203, 204)
        a, b = gen_mat(n, s1), gen_mat(n, s2)
        c = a @ b
        t0 = time.perf_counter()
        for _ in range(reps):
            c = a @ b
        ms = (time.perf_counter() - t0) * 1000.0 / reps
        flat = c.ravel()
        ck = float(np.sum(flat)) + (flat[0] - flat[n * n - 1])
        print(f"WORKLOAD {wl} MS {ms:.6f} CHECKSUM {ck:.15g} RESIDUAL 0.0")
    elif wl == "lu_solve_256":
        n = 256
        a, b = gen_mat(n, 301), gen_vec(n, 302)
        x = np.linalg.solve(a, b)
        t0 = time.perf_counter()
        for _ in range(reps):
            x = np.linalg.solve(a, b)
        ms = (time.perf_counter() - t0) * 1000.0 / reps
        ck = float(np.sum(x)) + x[0] - x[n - 1]
        res = float(np.linalg.norm(a @ x - b) / np.linalg.norm(b))
        print(f"WORKLOAD {wl} MS {ms:.6f} CHECKSUM {ck:.15g} RESIDUAL {res:.6e}")
    elif wl == "chol_256":
        n = 256
        m = gen_mat(n, 401)
        spd = m.T @ m + n * np.eye(n)
        l = np.linalg.cholesky(spd)
        t0 = time.perf_counter()
        for _ in range(reps):
            l = np.linalg.cholesky(spd)
        ms = (time.perf_counter() - t0) * 1000.0 / reps
        flat = l.ravel()
        ck = float(np.sum(flat)) + flat[0] + flat[n * n - 1]
        res = float(np.linalg.norm(spd - l @ l.T) / np.linalg.norm(spd))
        print(f"WORKLOAD {wl} MS {ms:.6f} CHECKSUM {ck:.15g} RESIDUAL {res:.6e}")
    elif wl == "qr_256":
        n = 256
        a = gen_mat(n, 501)
        q, r = np.linalg.qr(a)
        t0 = time.perf_counter()
        for _ in range(reps):
            q, r = np.linalg.qr(a)
        ms = (time.perf_counter() - t0) * 1000.0 / reps
        ck = float(np.sum(np.abs(np.diag(r))))
        res = float(np.linalg.norm(a - q @ r) / np.linalg.norm(a))
        print(f"WORKLOAD {wl} MS {ms:.6f} CHECKSUM {ck:.15g} RESIDUAL {res:.6e}")


if __name__ == "__main__":
    main()
