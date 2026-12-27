# [Alien pure view (python) | 3 fns, 0 structs | 1 effectful]
from __future__ import annotations
# Alien semantics helpers used below
def al_str(x): return "nil" if x is None or x is False else ("t" if x is True else str(x))  # str: nil and t keep their Alien spelling, never None or True
def al_div(a, b):  # integers: floored division; floats: IEEE 754 division; mixing int and float is an error
    if type(a) is int and type(b) is int: return a // b
    if type(a) is float and type(b) is float:
        if b == 0.0:
            if a == 0.0 or a != a: return float("nan")
            return float("-inf") if ((a < 0.0) != (str(b) == "-0.0")) else float("inf")
        return a / b
    raise TypeError("Cannot mix integer and float operands")

# Formats an integer amount in cents as a readable dollar string (e.g. 1250 -> "$12.50").
def format_cents(cents: int) -> str:
    dollars = al_div(cents, 100)
    rem = (cents % 100)
    pad = ("0" if (rem < 10) else "")
    return ("$" + al_str(dollars) + "." + pad + al_str(rem))

# Pure helper computing the total of three expense amounts in cents.
def total_three(a: int, b: int, c: int) -> int:
    return (a + (b + c))

# Script and native CLI entry point printing our first formatted ledger total.
# !caps: !io
def xa_cli_main() -> int:
    total = total_three(1250, 480, 2305)
    print(("Ledger total: " + format_cents(total)))
    return 0

