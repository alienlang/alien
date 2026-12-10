"""Regenerate the independent Decimal golden values in cryst_xrd_test.aln.

Use 85-digit arithmetic and compare orders 48 and 56 on half-unit panels.
The thermal integrands' exponential tails after x=174 are below 1e-65
relative to their complete integrals, so those tails can be omitted here.
"""
from decimal import Decimal as D, getcontext
from functools import lru_cache
from math import cos, pi

getcontext().prec = 85


@lru_cache(maxsize=2)
def nodes(n):
    def evaluate(x):
        a, b = D(0), D(1)
        for k in range(1, n+1):
            a, b = b, ((2*k-1)*x*b-(k-1)*a)/k
        return b, n*(a-x*b)/(1-x*x)

    out = []
    for k in range(n//2):
        x = D(cos(pi*(k+.75)/(n+.5)))
        for _ in range(9):
            y, dy = evaluate(x)
            x -= y/dy
        _, dy = evaluate(x)
        out.append((x, 2/((1-x*x)*dy*dy)))
    return out


def integrals(y, n):
    cv = u = D(0)
    end = min(y, D(174))
    m = int(2*end)+1
    h = end/(2*m)
    for i in range(m):
        for x, w in nodes(n):
            for sign in (-1, 1):
                t = h*(2*i+1+sign*x)
                e = (-t).exp()
                cv += w*t**4*e/(1-e)**2
                u += w*t**3*e/(1-e)
    cv, u = h*cv*9/y**3, h*u*9/y**3
    entropy = 4*u/3-3*(1-(-y).exp()).ln()
    return cv, u/y, entropy


def main():
    cases = ('0.0001', '0.001', '0.01', '0.02', '0.02001', '0.07', '0.125',
             '0.2', '0.5', '1.0', '2.0', '5.0', '10.0', '100.0', '1000.0', '10000.0')
    for ratio in cases:
        a, b = (integrals(1/D(ratio), n) for n in (48, 56))
        if not all(abs(x-y) < abs(y)*D('1e-60') for x, y in zip(a, b)):
            raise RuntimeError(f'quadrature orders differ at T/Theta={ratio}')
        print(f'({ratio} ' + ' '.join(f'{v:.17g}' for v in b) + ')')


if __name__ == '__main__':
    main()
