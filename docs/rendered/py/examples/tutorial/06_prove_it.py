# [Alien pure view (python) | 4 fns, 0 structs | 0 effectful]
from __future__ import annotations

# Clamps an expense spend into [0, cap] with a machine-checked postcondition.
def clamp_spend(spend: int, cap: int) -> int:
    assert (cap >= 0), "requires"
    if (spend < 0):
        result = 0
    elif (spend > cap):
        result = cap
    else:
        result = spend
    assert ((result >= 0) and (result <= cap)), "ensures"
    return result

# Computes remaining non-negative budget after a clamped spend (proven never to underflow below 0).
def safe_remaining(budget: int, spend: int) -> int:
    assert (budget >= 0), "requires"
    result = (budget - clamp_spend(spend, budget))
    assert ((result >= 0) and (result <= budget)), "ensures"
    return result

# Verified terminating recursive sum of 1..n (proven non-negative and overflow-free in 61-bit i64).
def sum_tiers(n: int) -> int:
    # decreases: n
    assert ((n >= 0) and (n <= 1000)), "requires"
    if (n <= 0):
        result = 0
    else:
        result = (n + sum_tiers((n - 1)))
    assert ((result >= 0) and (result <= (n * 1000))), "ensures"
    return result

# Pure verified entry point combining all three proven invariants.
def demo() -> tuple[int, int, int]:
    return [clamp_spend(4200, 2500), safe_remaining(10000, 14000), sum_tiers(10)]

