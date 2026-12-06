"""Generate a pure Alien program comparing exp.stats to live numerical references.

This is an optional reference generator, not a dependency of the pure test suite.
"""

import math
import random
import sys
import warnings
from decimal import Decimal, getcontext
from fractions import Fraction

checks = []
rchecks = []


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


def radd(label, expr, expected, tol):
    rchecks.append((label, expr, expected, tol))


def dec(value):
    return Decimal(value.numerator) / Decimal(value.denominator)


def exact_t(kind, xs, ys):
    """Exact rational t and df of the sampled doubles, with an 80-digit square root."""
    getcontext().prec = 80
    if kind == "paired-t-test":
        d = [Fraction(a) - Fraction(b) for a, b in zip(xs, ys)]
        n = len(d)
        m = sum(d) / n
        se2 = sum((v - m) ** 2 for v in d) / (n * (n - 1))
        return (float(dec(m) / dec(se2).sqrt()), float(n - 1)) if se2 > 0 else None
    x, y = [Fraction(v) for v in xs], [Fraction(v) for v in ys]
    nx, ny = len(x), len(y)
    mx, my = sum(x) / nx, sum(y) / ny
    m2x, m2y = sum((v - mx) ** 2 for v in x), sum((v - my) ** 2 for v in y)
    if kind == "student-t-test":
        df = Fraction(nx + ny - 2)
        se2 = (m2x + m2y) / df * (Fraction(1, nx) + Fraction(1, ny))
    else:
        u, w = m2x / (nx * (nx - 1)), m2y / (ny * (ny - 1))
        se2 = u + w
        df = se2 ** 2 / (u ** 2 / (nx - 1) + w ** 2 / (ny - 1)) if se2 > 0 else Fraction(0)
    return (float(dec(mx - my) / dec(se2).sqrt()), float(df)) if se2 > 0 else None


def exact_test(kind, xs, ys, tol=1e-13):
    ref = exact_t(kind, xs, ys)
    if ref is None or not abs(ref[0]) < 1e300:
        return
    t, df = ref
    call = f"(unwrap (s/{kind} {fvec(xs)} {fvec(ys)}))"
    radd(f"{kind}.statistic", f"(s/test-statistic {call})", t, tol)
    radd(f"{kind}.df", f"(s/test-df {call})", df, 1e-13)


def closed_beta_ppf(p, a, b):
    """Beta(1, b) and Beta(a, 1) quantiles in closed form at 80 digits."""
    getcontext().prec = 80
    if a == 1.0:
        return float(1 - (1 - Decimal(p)) ** (1 / Decimal(b)))
    return float((Decimal(p).ln() / Decimal(a)).exp())


# R84: exp.stats t-tests on samples of very different magnitude (per-sample rescaling), paired offsets shared within
# a pair (differences formed before rescaling), and beta-ppf upper tails just above 1 - p. Exact references need
# only the Python standard library.
for kind in ("welch-t-test", "student-t-test"):
    for xs, ys in (([1e101, 1e101, 1e101], [1e-65, 2e-65, 3e-65]), ([1e101, 1e101, 1e101], [1e-55, 2e-55, 3e-55]),
                   ([1e300, 1.5e300, 2e300], [1e-300, 3e-300, 2e-300]), ([1e-300, 1.5e-300, 2.5e-300], [1e-200, 3e-200]),
                   ([1.5e308, -1.5e308, 1e308], [1.0, 2.0, 4.0]), ([1e-160, 2e-160, 4e-160], [1e160, 3e160])):
        exact_test(kind, xs, ys)
for xs, ys in (([1e-99, 1e-200, 2e-200], [1e-99, 0.0, 0.0]), ([1e200, 1e-200, 2e-200], [1e200, 0.0, 0.0]),
               ([1e300, 5.0, 7.0], [1e300, 4.0, 4.5]), ([1.7e308, -1.7e308, 1e308], [-1.7e308, 1.7e308, 0.0])):
    exact_test("paired-t-test", xs, ys)
sweep = random.Random(20261206)
for _ in range(12):
    kx, ky = sweep.uniform(-300, 300), sweep.uniform(-300, 300)
    xs = [10.0 ** kx * (1.0 + sweep.uniform(-0.5, 0.5)) for _ in range(sweep.randint(2, 6))]
    ys = [10.0 ** ky * (sweep.uniform(-2.0, 2.0)) for _ in range(sweep.randint(2, 6))]
    exact_test(sweep.choice(("welch-t-test", "student-t-test")), xs, ys, 1e-12)
    offsets = [sweep.choice((0.0, 10.0 ** sweep.uniform(-300, 307))) for _ in range(len(xs))]
    diffs = [10.0 ** ky * (1.0 + sweep.uniform(-0.9, 0.9)) for _ in xs]
    exact_test("paired-t-test", [o + d for o, d in zip(offsets, diffs)], offsets, 1e-12)
for p, a, b, tol in ((1 - 2.0 ** -53, 1.0, 52.5, 1e-13), (1 - 1e-15, 1.0, 49.8, 1e-13),
                     (1 - 1e-12, 1.0, 39.86309697700694, 1e-13), (1 - 2.0 ** -53, 2.3e-16, 1.0, 1e-13),
                     (1 - 2.0 ** -52, 3.203426503814918e-16, 1.0, 1e-13), (1 - 1e-15, 1.4415419267167138e-15, 1.0, 1e-13),
                     (1 - 1e-12, 1e-13, 1.0, 1e-10), (2.0 ** -52, 1.0, 1.79326081105757e-17, 1e-13),
                     (2.0 ** -53, 1.0, 9.169749779738885e-17, 1e-13)):
    radd("beta-ppf closed form", f"(unwrap (s/beta-ppf {scalar(p)} {scalar(a)} {scalar(b)}))", closed_beta_ppf(p, a, b), tol)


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
    for a, b in ((1.0, 52.5), (2.0, 41.0), (1.5, 30.0), (3.0, 47.0), (0.5, 20.0)):
        q = 1.0 - (1.0 - st.beta.sf(0.5, a, b) / 1.5)
        p = 1.0 - q
        if abs(st.beta.ppf(p, a, b) / st.beta.isf(1.0 - p, a, b) - 1.0) < 1e-14:
            radd("beta-ppf upper tail just above 1 - p", f"(unwrap (s/beta-ppf {scalar(p)} {scalar(a)} {scalar(b)}))",
                 st.beta.ppf(p, a, b), 1e-12)
    for p, a, b in ((1 - 2.0 ** -53, 1.0, 52.5), (1 - 2.0 ** -53, 2.3e-16, 1.0),
                    (1 - 1e-15, 2.0842453030478427e-16, 2.0)):
        radd("beta-ppf vs SciPy", f"(unwrap (s/beta-ppf {scalar(p)} {scalar(a)} {scalar(b)}))", st.beta.ppf(p, a, b), 1e-12)
    for xs, ys in (([1e101, 1e101, 1e101], [1e-65, 2e-65, 3e-65]), ([1e101, 1e101, 1e101], [1e-55, 2e-55, 3e-55])):
        for equal in (False, True):
            with warnings.catch_warnings():
                warnings.simplefilter("ignore", RuntimeWarning)
                ref = st.ttest_ind(xs, ys, equal_var=equal)
            kind = "student-t-test" if equal else "welch-t-test"
            radd(f"{kind}.statistic vs SciPy", f"(s/test-statistic (unwrap (s/{kind} {fvec(xs)} {fvec(ys)})))",
                 ref.statistic, 1e-14)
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
      (error (cat label ": actual=" (str x) " reference=" (str want) " error=" (str delta))))))
(def- rcheck ((label str) (x f64) (want f64) (tol f64) (worst f64)) -> f64
  (let ((rel (f64/ (n/abs (f64- x want)) (n/abs want))))
    (if (or (f64< rel tol) (f64= rel tol)) (n/max-f worst rel)
      (error (cat label ": actual=" (str x) " reference=" (str want) " relative error=" (str rel))))))''')
for i in range(0, len(checks), 20):
    print(f"(def- part-{i} ((worst f64)) -> f64 (let* (")
    for label, expr, expected, tolerance in checks[i:i + 20]:
        print(f'  (worst (check "{label}" {expr} {scalar(expected)} {scalar(tolerance)} worst))')
    print(") worst))")
for i in range(0, len(rchecks), 20):
    print(f"(def- rpart-{i} ((worst f64)) -> f64 (let* (")
    for label, expr, expected, tolerance in rchecks[i:i + 20]:
        print(f'  (worst (rcheck "{label}" {expr} {scalar(expected)} {scalar(tolerance)} worst))')
    print(") worst))")
print("(def main () -> str (let* ((worst 0.0) (rworst 0.0)")
for i in range(0, len(checks), 20):
    print(f"  (worst (part-{i} worst))")
for i in range(0, len(rchecks), 20):
    print(f"  (rworst (rpart-{i} rworst))")
print(f') (cat "STATS_REFERENCE_OK checks={len(checks)} max_abs_error=" (str worst)')
print(f'  " relative_checks={len(rchecks)} max_rel_error=" (str rworst))))')
