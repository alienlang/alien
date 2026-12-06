"""Generate a pure Alien program comparing exp.stats to live numerical references.

This is an optional reference generator, not a dependency of the pure test suite.
"""

import math
import sys

checks = []


def scalar(value):
    return repr(float(value))


def fvec(values):
    return "(f64-vec-from-list (list " + " ".join(map(scalar, values)) + "))"


def add(name, args, expected, tol=1e-10):
    expr = f"(unwrap (s/{name} {' '.join(map(scalar, args))}))"
    checks.append((name, expr, expected, tol))


def test(name, xs, ys, reference):
    for field in ("statistic", "pvalue", "df"):
        if hasattr(reference, field):
            expr = f"(s/test-{field} (unwrap (s/{name} {fvec(xs)} {fvec(ys)})))"
            checks.append((f"{name}.{field}", expr, getattr(reference, field), 1e-10))


for x in (-17.7, -4.99, -0.75, -0.1, 0.0, 0.01, 0.2, 0.75, 1.0, 2.5, 11.0, 50.125):
    add("erf", [x], math.erf(x))
    add("erfc", [x], math.erfc(x))
    if x != 0.0:
        add("lgamma", [x], math.lgamma(x))

try:
    import numpy as np
    import scipy.stats as st
except ModuleNotFoundError as error:
    print(f"[SKIP] SciPy/NumPy reference checks: {error.name} not found", file=sys.stderr)
else:
    for x in (-12.0, -6.0, -1.0, -0.015, 0.0, 0.15, 1.0, 3.0, 8.0):
        add("normal-cdf", [x], st.norm.cdf(x))
        add("normal-pdf", [x], st.norm.pdf(x))
    for p in (1e-310, 1e-100, 1e-24, 1e-6, 0.02424, 0.02426, 0.12, 0.5, 0.77, 0.995, 1-1e-14):
        add("normal-ppf", [p], st.norm.ppf(p), 1e-12)
    for df in (2.5, 5.0, 18.75, 200.0):
        for x in (-9.0, -0.04, 0.1, 1.0, 7.1):
            add("student-t-cdf", [x, df], st.t.cdf(x, df))
        for x in (0.01, 0.6, 3.5, 21.0, 200.0):
            add("chi2-cdf", [x, df], st.chi2.cdf(x, df))
        for p in (0.012, 0.17, 0.5, 0.618, 0.9, 0.98):
            add("student-t-ppf", [p, df], st.t.ppf(p, df))
            add("chi2-ppf", [p, df], st.chi2.ppf(p, df))
    for a, b in ((0.2, 0.5), (0.57, 8.0), (3.0, 5.0), (21.0, 2.75), (110.0, 2.5)):
        for x in (0.01, 0.23, 0.67, 0.95, 0.999):
            add("beta-cdf", [x, a, b], st.beta.cdf(x, a, b))
            add("gamma-cdf", [x, a, b], st.gamma.cdf(x, a, scale=b))
        for p in (0.022, 0.15, 0.5, 0.77, 0.94):
            add("beta-ppf", [p, a, b], st.beta.ppf(p, a, b))
            add("gamma-ppf", [p, a, b], st.gamma.ppf(p, a, scale=b))
    rng = np.random.default_rng(20261205)
    for i in range(5):
        x = rng.normal(size=15 + i)
        y = rng.normal(loc=0.4, scale=1.4, size=21 + i)
        test("welch-t-test", x, y, st.ttest_ind(x, y, equal_var=False))
        test("ks-2sample", x, y, st.ks_2samp(x, y, method="exact"))
        test("mann-whitney-u", x[:5], y[:7], st.mannwhitneyu(x[:5], y[:7], method="exact"))
    for cols in (1, 3, 7):
        rows = 35
        x = rng.normal(size=(rows, cols))
        y = 0.75 + x @ rng.normal(size=cols) + rng.normal(size=rows)
        mat = np.c_[np.ones(rows), x]
        for penalty in (0.0, 1.7):
            if penalty == 0.0:
                want = np.linalg.lstsq(mat, y, rcond=None)[0]
            else:
                want = np.linalg.solve(mat.T @ mat + np.diag([0.0] + [penalty] * cols), mat.T @ y)
            expr = f"(unwrap (s/ridge {fvec(x.flat)} {fvec(y)} {rows} {cols} {scalar(penalty)}))"
            checks.append(("intercept", f"(s/linearmodel-intercept {expr})", want[0], 1e-10))
            for j, ref in enumerate(want[1:]):
                checks.append(("coefficient", f"(f64-vec-ref (s/linearmodel-coefficients {expr}) {j})", ref, 1e-10))

print('''(import result :as res)
(import exp.stats :as s)
(import exp.stats_num :as n)
(def (unwrap a) ((x (res/Result a str))) -> a
  (match x ((res/Ok v) v) ((res/Err e) (error e))))
(def- check ((label str) (x f64) (want f64) (tol f64) (worst f64)) -> f64
  (let ((delta (n/abs (f64- x want))))
    (if (or (f64< delta tol) (f64= delta tol)) (n/max-f worst delta)
      (error (cat label ": actual=" (str x) " reference=" (str want) " error=" (str delta))))))''')
for i in range(0, len(checks), 20):
    print(f"(def- part-{i} ((worst f64)) -> f64 (let* (")
    for label, expr, expected, tolerance in checks[i:i + 20]:
        print(f'  (worst (check "{label}" {expr} {scalar(expected)} {scalar(tolerance)} worst))')
    print(") worst))")
print("(def main () -> str (let* ((worst 0.0)")
for i in range(0, len(checks), 20):
    print(f"  (worst (part-{i} worst))")
print(f') (cat "STATS_REFERENCE_OK checks={len(checks)} max_abs_error=" (str worst))))')
