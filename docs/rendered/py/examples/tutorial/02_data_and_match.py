# [Alien pure view (python) | 4 fns, 2 structs | 1 effectful]
from __future__ import annotations
from dataclasses import dataclass
# Alien semantics helpers used below
def al_str(x): return "nil" if x is None or x is False else ("t" if x is True else str(x))  # str: nil and t keep their Alien spelling, never None or True

# Closed algebraic data type for expense categories (omitting a variant in match fails to compile).
@dataclass(frozen=True)
class Food:
    pass

@dataclass(frozen=True)
class Travel:
    pass

@dataclass(frozen=True)
class Tools:
    pass

@dataclass(frozen=True)
class Other:
    label: str

Category = Food | Travel | Tools | Other

# Immutable expense record carrying a category, amount in cents, and short note.
@dataclass(frozen=True)
class Expense:
    cat: Category
    cents: int
    note: str

# Maps a Category variant to a display label via exhaustive pattern matching.
def category_name(c: Category) -> str:
    match c:
        case Food():
            return "food"
        case Travel():
            return "travel"
        case Tools():
            return "tools"
        case Other(lbl):
            return ("other:" + lbl)

# Computes reimbursable cents: Travel and Tools at 100%, Food capped at $25, Other at 0.
def reimbursable_cents(e: Expense) -> int:
    amt = expense_cents(e)
    match expense_cat(e):
        case Travel():
            return amt
        case Tools():
            return amt
        case Food() if (amt > 2500):
            return 2500
        case Food():
            return amt
        case Other(_):
            return 0

# Pure tail-recursive sum of reimbursable cents across a list of expenses.
def sum_reimbursable(items: list[Expense], acc: int) -> int:
    if (items is None):
        return acc
    else:
        return sum_reimbursable(tail(items), (acc + reimbursable_cents(head(items))))

# Builds a sample expense list and prints each category and total reimbursable cents.
# !caps: !io
def main() -> int:
    e1 = make_expense(Food(), 3200, "team lunch")
    e2 = make_expense(Travel(), 14500, "train ticket")
    e3 = make_expense(Tools(), 4900, "profiler license")
    e4 = make_expense(Other("swag"), 1800, "stickers")
    items = [e1, e2, e3, e4]
    reimb = sum_reimbursable(items, 0)
    print(("Categories: " + category_name(expense_cat(e1)) + ", " + category_name(expense_cat(e2)) + ", " + category_name(expense_cat(e3)) + ", " + category_name(expense_cat(e4))))
    print(("Reimbursable cents: " + al_str(reimb)))
    return 0

