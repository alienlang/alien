//! examples/tutorial/02_data_and_match.aln -- Lesson 2: Structs, ADTs & exhaustive match
//! Run: build/alien --strict-types --file examples/tutorial/02_data_and_match.aln --run main

/// Closed algebraic data type for expense categories (omitting a variant in match fails to compile).
enum category { food(), travel(), tools(), other(label: str) }

/// Immutable expense record carrying a category, amount in cents, and short note.
struct expense { cat: category, cents: i64, note: str }

/// Maps a Category variant to a display label via exhaustive pattern matching.
pub fn `category-name`(c: category) -> str {
  match c {
    food() => "food",
    travel() => "travel",
    tools() => "tools",
    other(lbl) => cat("other:", lbl),
  }
}

/// Computes reimbursable cents: Travel and Tools at 100%, Food capped at $25, Other at 0.
pub fn `reimbursable-cents`(e: expense) -> i64 {
  let_par { amt = `expense-cents`(e) } {
    match `expense-cat`(e) {
      travel() => amt,
      tools() => amt,
      food() if amt > 2500 => 2500,
      food() => amt,
      other(_) => 0,
    }
  }
}

/// Pure tail-recursive sum of reimbursable cents across a list of expenses.
pub fn `sum-reimbursable`(items: list<expense>, acc: i64) -> i64 {
  if null(items) { acc } else {
    `sum-reimbursable`(cdr(items), acc + `reimbursable-cents`(car(items)))
  }
}

/// Builds a sample expense list and prints each category and total reimbursable cents.
pub fn main() -> i64 !io {
  let e1 = `make-expense`(food(), 3200, "team lunch");
  let e2 = `make-expense`(travel(), 14500, "train ticket");
  let e3 = `make-expense`(tools(), 4900, "profiler license");
  let e4 = `make-expense`(other("swag"), 1800, "stickers");
  let items = list(e1, e2, e3, e4);
  let reimb = `sum-reimbursable`(items, 0);
  print(cat("Categories: ", `category-name`(`expense-cat`(e1)), ", ", `category-name`(`expense-cat`(e2)), ", ", `category-name`(`expense-cat`(e3)), ", ", `category-name`(`expense-cat`(e4))));
  print(cat("Reimbursable cents: ", str(reimb)));
  0
}
