# [Alien pure view (python) | 5 fns, 1 structs | 1 effectful]
from __future__ import annotations
from dataclasses import dataclass
# Alien semantics helpers used below
def al_str(x): return "nil" if x is None or x is False else ("t" if x is True else str(x))  # str: nil and t keep their Alien spelling, never None or True
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
def al_len(v):  # len: nil -> 0, strings are byte strings (UTF-8 length), vectors/lists by element count
    return 0 if v is None else (len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v))

import result as res

# Parsed expense entry validated from raw input fields.
@dataclass(frozen=True)
class Entry:
    tag: str
    cents: int

# Validates a non-empty tag, returning Ok or a descriptive Err without throwing exceptions.
def validate_tag(tag: str) -> res.Result[str, str]:
    if al_num_eq(al_len(tag), 0):
        return res.err("empty category tag")
    else:
        return res.ok(tag)

# Validates that an expense amount is strictly positive and within the $10,000 single-item cap.
def validate_cents(cents: int) -> res.Result[int, str]:
    if (cents <= 0):
        return res.err("amount must be positive")
    elif (cents > 1000000):
        return res.err("amount exceeds single-item cap")
    else:
        return res.ok(cents)

# Chains both pure checks via result-and-then, short-circuiting on the first Err.
def build_entry(tag: str, cents: int) -> res.Result[Entry, str]:
    return res.result_and_then(
        validate_tag(tag),
        (lambda clean_tag: res.result_map(validate_cents(cents), (lambda clean_cents: make_entry(clean_tag, clean_cents))))
    )

# Formats a Result into a human-readable status line using explicit Ok/Err accessors.
def describe_outcome(r: res.Result[Entry, str]) -> str:
    if al_truthy(res.ok_p(r)):
        e = res.ok_val(r)
        return ("OK: " + entry_tag(e) + " = " + al_str(entry_cents(e)) + "c")
    else:
        return ("ERR: " + res.err_err(r))

# Exercises valid and invalid inputs under --strict-types with zero exceptions.
# !caps: !io
def main() -> int:
    print(describe_outcome(build_entry("travel", 8900)))
    print(describe_outcome(build_entry("", 500)))
    print(describe_outcome(build_entry("food", -50)))
    return 0

