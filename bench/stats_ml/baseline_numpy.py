"""NumPy K-Means++ and 20 Lloyd updates on the shared deterministic fixture."""
import sys
import time

import numpy as np


def matrix(n, d):
    s = 57621
    noise = np.empty(n * d, dtype=np.float64)
    for i in range(noise.size):
        s = s * 48271 % 2147483647
        noise[i] = ((s & 1023) - 512) / 512
    k = np.arange(16)[:, None]
    j = np.arange(d)[None, :]
    centers = 2 * (((37 * (k + 1) * (j + 3)) ^ (11 * (k + 3) * (k + 7))) % 19 - 9)
    return centers[np.arange(n) % 16] + noise.reshape(n, d)


def fit(x):
    s = 43 * 48271 % 2147483647
    row = s % len(x)
    centers = np.empty((16, 32), dtype=np.float64)
    nearest = np.full(len(x), np.inf)
    norms = np.einsum("ij,ij->i", x, x)
    for k in range(len(centers)):
        centers[k] = x[row]
        if k + 1 == len(centers):
            break
        diff = x - centers[k]
        np.minimum(nearest, np.einsum("ij,ij->i", diff, diff), out=nearest)
        prefix = np.cumsum(nearest)
        s = s * 48271 % 2147483647
        row = min(np.searchsorted(prefix, prefix[-1] * (s / 2147483647), side="right"), len(x) - 1)
    rows = np.arange(len(x))
    for i in range(21):
        dist = norms[:, None] + np.einsum("ij,ij->i", centers, centers) - 2 * (x @ centers.T)
        ids = np.argmin(dist, axis=1)
        if i == 20:
            return ids, centers, dist[rows, ids].sum()
        count = np.bincount(ids, minlength=16)
        nonempty = count > 0
        for j in range(x.shape[1]):
            sums = np.bincount(ids, weights=x[:, j], minlength=16)
            centers[nonempty, j] = sums[nonempty] / count[nonempty]


def main():
    if len(sys.argv) != 3 or sys.argv[1] != "kmeans":
        raise SystemExit("expected kmeans verify|time")
    x = matrix(50_000, 32)
    start = time.perf_counter_ns()
    ids, centers, loss = fit(x)
    elapsed = time.perf_counter_ns() - start
    if sys.argv[2] == "verify":
        values = (*ids, *centers.flat, loss)
        print("(" + " ".join(format(v, ".17g") for v in values) + ")")
    else:
        print(f"({elapsed} 0)")


if __name__ == "__main__":
    main()
