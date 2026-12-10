"""Specialized NumPy reference: reverse chain, mixed dual numbers, and analytic-Jacobian LM."""
import sys
from time import perf_counter_ns

import numpy as np


def point(i, k):
    return ((17 * i + 3 * k) % 31 - 15) / 32


def quant(x):
    return np.trunc(1e5 * x + np.copysign(.5, x)).astype(np.int64)


def checksum(x):
    flat = np.ravel(x)
    return int(quant(flat) @ (1 + np.arange(flat.size) % 17))


def gradient():
    indices = np.arange(1000)
    total = 0
    for k in range(500):
        x = point(indices, k)
        a = x[:-1]
        d = 200 * (x[1:] - a * a)
        g = np.zeros_like(x)
        g[1:] += d
        g[:-1] += (-2 * a) * d - 2 * (1 - a) + np.cos(a)
        total += checksum(g)
    return total


def add(x, y):
    return x + y


def mul(x, y):
    a, b, c, d = x
    e, f, g, h = y
    return np.array((a*e, b*e+a*f, c*e+a*g, d*e+a*h+b*g+c*f))


def sine(x):
    a, b, c, d = x
    s, k = np.sin(a), np.cos(a)
    return np.array((s, k*b, k*c, k*d-s*b*c))


def hessian():
    i = np.arange(50)
    values, zero = point(i, 7), np.zeros(50)
    one = np.array((np.ones(49), zero[:-1], zero[:-1], zero[:-1]))
    h = np.zeros((50, 50))
    for a in range(50):
        for b in range(a, 50):
            p = np.array((values, i == a, i == b, zero))
            x, y = p[:, :-1], p[:, 1:]
            r, q = y - mul(x, x), one - x
            h[a, b] = h[b, a] = np.sum(add(add(100 * mul(r, r), mul(q, q)), sine(x))[3])
    return checksum(h)


def sample(p, t, gaussian):
    u = t - p[1]
    z = -1.3 * (u * u) if gaussian else -p[1] * t
    e = np.exp(z)
    return p[0] * e + (p[2] + p[3] * t), e, p[0]*e*(2.6*u if gaussian else -t)


def fit():
    t = np.arange(200) / 199
    one = np.ones_like(t)
    total = 0
    for k in range(100):
        gaussian = bool(k % 2)
        truth = (2+.002*k, .7+.001*k, .2+.001*k, -.1+.0005*k)
        y = sample(truth, t, gaussian)[0]
        x, mu, nu = np.array([1.8, .6, .35, -.06]), 1e-3, 2.
        for _ in range(200):
            v, a, b = sample(x, t, gaussian)
            r = v - y
            cost = .5 * (r @ r)
            jac = np.column_stack((a, b, one, t))
            grad = jac.T @ r
            gram = jac.T @ jac
            diag = np.diag(np.diag(gram))
            if np.max(np.abs(grad)) <= 1e-12:
                break
            for _ in range(30):
                try:
                    l = np.linalg.cholesky(gram + mu * diag)
                    trial = x + np.linalg.solve(l.T, np.linalg.solve(l, -grad))
                    d = trial - x
                    pred = -(grad @ d) - .5 * (d @ gram @ d)
                    err = sample(trial, t, gaussian)[0] - y
                    actual = cost - .5 * (err @ err)
                    if pred > 0 and actual > 0:
                        v = 2 * min(1, actual / pred) - 1
                        x, mu, nu = trial, max(1e-30, mu * max(1/3, 1-v**3)), 2.
                        break
                except np.linalg.LinAlgError:
                    pass
                mu, nu = mu * nu, 2 * nu
                if mu > 1e30:
                    break
            if mu > 1e30:
                break
        if not cost < 1e-15:
            raise RuntimeError("fit failed")
        total += checksum(x)
    return total


if __name__ == "__main__":
    name = sys.argv[1]
    work = {"gradient": gradient, "hessian": hessian, "fit": fit}[name]
    start = perf_counter_ns()
    result = work()
    print(name, perf_counter_ns() - start, result)
