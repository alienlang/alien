# [Alien pure view (python) | 3 fns, 0 structs | 0 effectful]
from __future__ import annotations
# Alien semantics helpers used below
def al_div(a, b):  # integers: floored division; floats: IEEE 754 division; mixing int and float is an error
    if type(a) is int and type(b) is int: return a // b
    if type(a) is float and type(b) is float:
        if b == 0.0:
            if a == 0.0 or a != a: return float("nan")
            return float("-inf") if ((a < 0.0) != (str(b) == "-0.0")) else float("inf")
        return a / b
    raise TypeError("Cannot mix integer and float operands")

# Pure core module: declares zero effects, so the whole file compiles under --caps none.
# module ledger.core

# export: apply-tax, net-budget

# Applies an integer percentage tax rate (e.g. 8 for 8%) purely without any I/O.
def ledger_core__apply_tax(cents: int, rate_pct: int) -> int:
    return (cents + al_div((cents * rate_pct), 100))

# Computes remaining budget after taxed spend.
def ledger_core__net_budget(budget_cents: int, spend_cents: int, rate_pct: int) -> int:
    return (budget_cents - ledger_core__apply_tax(spend_cents, rate_pct))

# Pure entry point: compiles and runs under --caps none (zero filesystem, network, or stdout authority).
def main() -> int:
    return ledger_core__net_budget(50000, 12000, 8)

