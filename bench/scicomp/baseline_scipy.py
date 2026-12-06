"""bench/scicomp/baseline_scipy.py -- Python / SciPy baseline for the exp.sparse / exp.ode / exp.interp benchmark.

Usage: python3 baseline_scipy.py <workload> <reps>
Uses scipy.sparse (CSR SpMV, Jacobi-preconditioned cg), scipy.integrate.solve_ivp (Radau with the analytic Jacobian
for the stiff Van der Pol problem; RK45 for Lorenz, the same Dormand-Prince algorithm as the other arms),
scipy.interpolate.CubicSpline and scipy.integrate.quad (QUADPACK QAGS). spmv_8c is not offered (SciPy SpMV is
single-threaded).
"""
import sys
import time

import numpy as np
import scipy.sparse as sps
import scipy.sparse.linalg as spla
from scipy.integrate import quad, solve_ivp
from scipy.interpolate import CubicSpline


def emit(name, ns, reps, ck, res):
    print(f"WORKLOAD {name} MS {ns / (reps * 1e6):.6f} CHECKSUM {float(ck)!r} RESIDUAL {float(res)!r}")


def poisson(n):
    t = sps.diags([-np.ones(n - 1), 2 * np.ones(n), -np.ones(n - 1)], [-1, 0, 1])
    a = (sps.kron(sps.identity(n), t) + sps.kron(t, sps.identity(n))).tocsr()
    a.eliminate_zeros()
    a.sort_indices()
    return a


def run_pcg(reps):
    a = poisson(200)
    b = np.ones(40000)
    m = sps.diags(1.0 / a.diagonal())
    cnt = [0]

    def cb(_x):
        cnt[0] += 1

    x, _ = spla.cg(a, b, rtol=1e-10, maxiter=10000, M=m)
    t0 = time.perf_counter_ns()
    for _ in range(reps):
        cnt[0] = 0
        x, _ = spla.cg(a, b, rtol=1e-10, maxiter=10000, M=m, callback=cb)
    ns = time.perf_counter_ns() - t0
    emit("pcg_poisson200", ns, reps, float(np.sum(x)) + cnt[0], float(np.linalg.norm(b - a @ x) / 200.0))


def run_spmv(reps):
    a = poisson(200)
    x = 1.0 + 0.1 * (np.arange(40000) % 7)
    for _ in range(10):
        y = a @ x
    acc = 0.0
    t0 = time.perf_counter_ns()
    for k in range(100 * reps, 0, -1):
        y = a @ x
        acc += y[(k * 7919) % 40000]
    ns = time.perf_counter_ns() - t0
    emit("spmv_1c", ns, reps, acc + float(np.sum(a @ x)), 0.0)


def run_vdp(reps):
    def f(_t, y):
        return [y[1], 1000.0 * ((1.0 - y[0] * y[0]) * y[1]) - y[0]]

    def jac(_t, y):
        return [[0.0, 1.0], [-2000.0 * y[0] * y[1] - 1.0, 1000.0 * (1.0 - y[0] * y[0])]]

    sol = solve_ivp(f, (0.0, 3000.0), [2.0, 0.0], method="Radau", rtol=1e-6, atol=1e-9, jac=jac, t_eval=[3000.0])
    t0 = time.perf_counter_ns()
    for _ in range(reps):
        sol = solve_ivp(f, (0.0, 3000.0), [2.0, 0.0], method="Radau", rtol=1e-6, atol=1e-9, jac=jac, t_eval=[3000.0])
    ns = time.perf_counter_ns() - t0
    emit("vdp_rodas3", ns, reps, float(sol.y[0, -1]) + 1e-6 * (len(sol.t) - 1), 0.0)


def lorenz_batch():
    def f(_t, y):
        return [10.0 * (y[1] - y[0]), y[0] * (28.0 - y[2]) - y[1], y[0] * y[1] - (8.0 / 3.0) * y[2]]

    acc, steps = 0.0, 0
    for k in range(20):
        sol = solve_ivp(f, (0.0, 20.0), [1.0 + 0.01 * k, 1.0, 1.0], method="RK45", rtol=1e-9, atol=1e-12)
        acc += (sol.y[0, -1] + sol.y[1, -1]) + sol.y[2, -1]
        steps += len(sol.t) - 1
    return acc, steps


def run_lorenz(reps):
    ck, st = lorenz_batch()
    t0 = time.perf_counter_ns()
    for _ in range(reps):
        ck, st = lorenz_batch()
    ns = time.perf_counter_ns() - t0
    emit("lorenz_rk45", ns, reps, float(ck) + 1e-6 * st, 0.0)


def run_spline(reps):
    i = np.arange(100000)
    x = i + (0.25 * ((7919 * i) % 13)) / 13.0
    y = 0.01 * (i % 97) + 0.003 * ((31 * i) % 89)
    q = x[0] + ((x[-1] - x[0]) * np.arange(500000)) / 500000.0
    ck = float(np.sum(CubicSpline(x, y)(q)))
    t0 = time.perf_counter_ns()
    for _ in range(reps):
        ck = float(np.sum(CubicSpline(x, y)(q)))
    ns = time.perf_counter_ns() - t0
    emit("spline_100k", ns, reps, ck, 0.0)


def quad_batch():
    acc = 0.0
    for k in range(1000):
        c = 1.0 + 0.01 * k
        acc += quad(lambda t, c=c: 1.0 / (1.0 + c * (t * t)) + t ** 0.5, 0.0, 1.0 + k / 100.0,
                    epsabs=1e-10, epsrel=1e-10, limit=200)[0]
    return acc


def run_quad(reps):
    ck = quad_batch()
    t0 = time.perf_counter_ns()
    for _ in range(reps):
        ck = quad_batch()
    ns = time.perf_counter_ns() - t0
    emit("quad_1000", ns, reps, ck, 0.0)


def main():
    wl = sys.argv[1] if len(sys.argv) > 1 else "pcg_poisson200"
    reps = int(sys.argv[2]) if len(sys.argv) > 2 and int(sys.argv[2]) > 0 else 3
    table = {"pcg_poisson200": run_pcg, "spmv_1c": run_spmv, "vdp_rodas3": run_vdp, "lorenz_rk45": run_lorenz,
             "spline_100k": run_spline, "quad_1000": run_quad}
    if wl not in table:
        print(f"unsupported workload {wl}", file=sys.stderr)
        sys.exit(2)
    table[wl](reps)


if __name__ == "__main__":
    main()
