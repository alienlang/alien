# Alien Beginner Tutorial: Build an Expense Ledger in 7 Steps

> **Related docs:** [Language Intro](language-intro.md) | [Language Guide (Full Reference)](language-guide.md) | [API Reference](api-reference.md) | [Rendered Example Views](rendered/README.md) | [App Builder Guide](app-builder.md)

This hands-on tutorial builds one small, real program (an expense ledger analyzer) across seven runnable
files under [`examples/tutorial/`](../examples/tutorial/). Canonical S-expression `.aln` stays primary
throughout; each step pairs the `.aln` source with a writeable, lossless **Alien-H (`.alh`)** braces-style
view (`build/alien-surface`) plus read-only rendered views in familiar languages (Python, TypeScript, Rust,
and six more via `alien-render`), and links straight to the [Language Guide](language-guide.md) instead of
duplicating the reference manual.

## Prerequisites

- **[Build the toolchain from source](install.md#build-from-source)** for the repository examples below, or try Alien with zero install in the [Live Browser Playground](https://alienlang.github.io/alien/playground/) (includes a live `S-expr (.aln)` / `Alien-H (.alh)` syntax toggle powered by Pure-Alien Wasm32).
- **Run every lesson automatically:** `make test-tutorial` (executes [`tests/tooling/tutorial_examples_test.aln`](../tests/tooling/tutorial_examples_test.aln), also wired into `make examples`).
- **Optional writeable braces syntax (Alien-H, `.alh`):** Prefer curly braces and infix operators over
  S-expressions? Build the Pure-Alien bidirectional transpiler once (`make build/alien-surface`), convert
  any lesson losslessly
  (`build/alien-surface from-aln examples/tutorial/01_hello_ledger.aln --verify --out /tmp/01.alh`), convert
  back with `ALMAP1` source maps
  (`build/alien-surface to-aln /tmp/01.alh --out /tmp/01.aln --sourcemap /tmp/01.alh.map`), or compile/run
  `.alh` directly on Linux via `build/alien --file /tmp/01.alh --run xa-cli-main` (zero extra syscalls or heap
  allocations on `.aln` compile paths). See
  [Alien-H in the Language Guide](language-guide.md#optional-surface-syntax-alien-h-alh-and-aln), the
  [Alien-H Design Spec](designs/compiler/alien-surface-syntax-design.md), and the Wasm32 browser bridge
  [`lib/surface/alien_h_wasm.aln`](../lib/surface/alien_h_wasm.aln).
- **Rendered views in 10 syntaxes (Alien-H first):** run `build/alien-render --lang <alien-h|py|js|ts|rust|go|erlang|cpp|swift|kotlin> <file.aln>` at any time.
- **Note on command output:** `build/alien --run <fn>` prints a `Built <path> (...) in <ms>` line before running and prints the function's return value on the last line (such as `0` in Lessons 2, 3, 5, and 7, or `37040` in Lesson 4); the `# =>` blocks below focus on the program output.

## Lesson 1: First Program, Native Binaries & Rendered Views

Start with a small script ([`examples/tutorial/01_hello_ledger.aln`](../examples/tutorial/01_hello_ledger.aln)) that totals three expense amounts in cents and prints a formatted dollar string.

```lisp
;;; examples/tutorial/01_hello_ledger.aln -- Lesson 1: First program, pure functions & --render
;;; Script: build/alien-run examples/tutorial/01_hello_ledger.aln
;;; Native: build/alien --strict-types --file examples/tutorial/01_hello_ledger.aln --run xa-cli-main
;;; Render: build/alien-render --lang py examples/tutorial/01_hello_ledger.aln

;; Formats an integer amount in cents as a readable dollar string (e.g. 1250 -> "$12.50").
(def format-cents ((cents i64)) -> str
  (let* ((dollars (/ cents 100))
         (rem (mod cents 100))
         (pad (if (< rem 10) "0" "")))
    (cat "$" (str dollars) "." pad (str rem))))

;; Pure helper computing the total of three expense amounts in cents.
(def total-three ((a i64) (b i64) (c i64)) -> i64
  (+ a (+ b c)))

;; Script and native CLI entry point printing our first formatted ledger total.
(def xa-cli-main () -> i64 !io
  (let ((total (total-three 1250 480 2305)))
    (print (cat "Ledger total: " (format-cents total)))
    0))
```

Run it immediately as a cached native script or compile and run it under `--strict-types`:

```sh
build/alien-run examples/tutorial/01_hello_ledger.aln
# => Ledger total: $40.35

build/alien --strict-types --file examples/tutorial/01_hello_ledger.aln --run xa-cli-main
# => Ledger total: $40.35
```

<details>
<summary>Writeable Alien-H (<code>.alh</code>) view (rewrapped; verified via <code>build/alien-surface from-aln --verify</code>)</summary>

```rust
//! examples/tutorial/01_hello_ledger.aln -- Lesson 1: First program, pure
//! functions & --render
//! Script: build/alien-run examples/tutorial/01_hello_ledger.aln
//! Native: build/alien --strict-types \
//!         --file examples/tutorial/01_hello_ledger.aln --run xa-cli-main
//! Render: build/alien-render --lang py examples/tutorial/01_hello_ledger.aln

/// Formats an integer amount in cents as a readable dollar string (e.g. 1250
/// -> "$12.50").
pub fn format_cents(cents: i64) -> str {
  let dollars = cents / 100;
  let rem = cents % 100;
  let pad = if rem < 10 { "0" } else { "" };
  cat("$", str(dollars), ".", pad, str(rem))
}

/// Pure helper computing the total of three expense amounts in cents.
pub fn total_three(a: i64, b: i64, c: i64) -> i64 { a + (b + c) }

/// Script and native CLI entry point printing our first formatted ledger
/// total.
pub fn xa_cli_main() -> i64 !io {
  let_par { total = total_three(1250, 480, 2305) } {
    print(cat("Ledger total: ", format_cents(total)));
    0
  }
}
```

</details>

<details>
<summary>Rendered views of Lesson 1 (Python &amp; TypeScript, generated by <code>build/alien-render</code>; preamble/semantics helpers omitted)</summary>

**Python** (`build/alien-render --lang py examples/tutorial/01_hello_ledger.aln`):

```python
# [Alien pure view (python) | 3 fns, 0 structs | 1 effectful]

# Formats an integer amount in cents as a readable dollar string (e.g. 1250 -> "$12.50").
def format_cents(cents: int) -> str:
    dollars = al_div(cents, 100)
    rem = (cents % 100)
    pad = ("0" if (rem < 10) else "")
    return ("$" + str(dollars) + "." + pad + str(rem))

# Pure helper computing the total of three expense amounts in cents.
def total_three(a: int, b: int, c: int) -> int:
    return (a + (b + c))

# Script and native CLI entry point printing our first formatted ledger total.
# !caps: !io
def xa_cli_main() -> int:
    total = total_three(1250, 480, 2305)
    print(("Ledger total: " + format_cents(total)))
    return 0
```

**TypeScript** (`build/alien-render --lang ts examples/tutorial/01_hello_ledger.aln`):

```typescript
// [Alien pure view (ts) | 3 fns, 0 structs | 1 effectful]

/** Formats an integer amount in cents as a readable dollar string (e.g. 1250 -> "$12.50"). */
export function formatCents(cents: bigint): string {
  const dollars = al_div(cents, 100n);
  const rem = al_mod(cents, 100n);
  const pad = ((rem < 10n) ? "0" : "");
  return ("$" + al_str(dollars) + "." + pad + al_str(rem));
}

/** Pure helper computing the total of three expense amounts in cents. */
export function totalThree(a: bigint, b: bigint, c: bigint): bigint {
  return (a + (b + c));
}

/** Script and native CLI entry point printing our first formatted ledger total. */
/** @caps !io */
export function xaCliMain(): bigint {
  const total = totalThree(1250n, 480n, 2305n);
  print(("Ledger total: " + formatCents(total)));
  return 0n;
}
```

</details>

- **All 10 rendered views:** [Alien-H](rendered/alien-h/examples/tutorial/01_hello_ledger.alh) |
  [Python](rendered/py/examples/tutorial/01_hello_ledger.py) |
  [JS](rendered/js/examples/tutorial/01_hello_ledger.js) |
  [TS](rendered/ts/examples/tutorial/01_hello_ledger.ts) |
  [Rust](rendered/rust/examples/tutorial/01_hello_ledger.rs) |
  [Go](rendered/go/examples/tutorial/01_hello_ledger.go) |
  [Erlang](rendered/erlang/examples/tutorial/01_hello_ledger.erl) |
  [C++](rendered/cpp/examples/tutorial/01_hello_ledger.cpp) |
  [Swift](rendered/swift/examples/tutorial/01_hello_ledger.swift) |
  [Kotlin](rendered/kotlin/examples/tutorial/01_hello_ledger.kt)
- **Mental model:** Every expression in Alien is a uniform S-expression `(op arg1 arg2 ...)`, so there is no operator precedence to memorize and `let*` binds immutable values sequentially. Functions are pure by default; `xa-cli-main` explicitly declares `!io` because it calls `print`.
- **Go deeper:** [Syntax & Reader Rules](language-guide.md#syntax--reader-rules) | [Definitions, Bindings & Control Flow](language-guide.md#definitions-bindings--control-flow) | [CLI & Tooling](cli-and-tooling.md)

## Lesson 2: Immutable Structs, ADTs & Exhaustive `match`

Next, model expense categories and records in [`examples/tutorial/02_data_and_match.aln`](../examples/tutorial/02_data_and_match.aln) using `(data ...)` algebraic data types, `(struct ...)` records, and guarded pattern matching.

```lisp
;;; examples/tutorial/02_data_and_match.aln -- Lesson 2: Structs, ADTs & exhaustive match
;;; Run: build/alien --strict-types --file examples/tutorial/02_data_and_match.aln --run main

;; Closed algebraic data type for expense categories (omitting a variant in match fails to compile).
(data Category
  (Food)
  (Travel)
  (Tools)
  (Other (label str)))

;; Immutable expense record carrying a category, amount in cents, and short note.
(struct Expense
  (cat Category)
  (cents i64)
  (note str))

;; Maps a Category variant to a display label via exhaustive pattern matching.
(def category-name ((c Category)) -> str
  (match c
    ((Food) "food")
    ((Travel) "travel")
    ((Tools) "tools")
    ((Other lbl) (cat "other:" lbl))))

;; Computes reimbursable cents: Travel and Tools at 100%, Food capped at $25, Other at 0.
(def reimbursable-cents ((e Expense)) -> i64
  (let ((amt (expense-cents e)))
    (match (expense-cat e)
      ((Travel) amt)
      ((Tools) amt)
      ((Food) :when (> amt 2500) 2500)
      ((Food) amt)
      ((Other _) 0))))

;; Pure tail-recursive sum of reimbursable cents across a list of expenses.
(def sum-reimbursable ((items (list Expense)) (acc i64)) -> i64
  (if (null items)
    acc
    (sum-reimbursable (cdr items) (+ acc (reimbursable-cents (car items))))))

;; Builds a sample expense list and prints each category and total reimbursable cents.
(def main () -> i64 !io
  (let* ((e1 (make-expense (Food) 3200 "team lunch"))
         (e2 (make-expense (Travel) 14500 "train ticket"))
         (e3 (make-expense (Tools) 4900 "profiler license"))
         (e4 (make-expense (Other "swag") 1800 "stickers"))
         (items (list e1 e2 e3 e4))
         (reimb (sum-reimbursable items 0)))
    (print (cat "Categories: " (category-name (expense-cat e1)) ", "
                (category-name (expense-cat e2)) ", "
                (category-name (expense-cat e3)) ", "
                (category-name (expense-cat e4))))
    (print (cat "Reimbursable cents: " (str reimb)))
    0))
```

```sh
build/alien --strict-types --file examples/tutorial/02_data_and_match.aln --run main
# => Categories: food, travel, tools, other:swag
# => Reimbursable cents: 21900
```

<details>
<summary>Writeable Alien-H (<code>.alh</code>) view (rewrapped; verified via <code>build/alien-surface from-aln --verify</code>)</summary>

```rust
//! examples/tutorial/02_data_and_match.aln -- Lesson 2: Structs, ADTs &
//! exhaustive match
//! Run: build/alien --strict-types \
//!      --file examples/tutorial/02_data_and_match.aln --run main

/// Closed algebraic data type for expense categories (omitting a variant in
/// match fails to compile).
enum category { food(), travel(), tools(), other(label: str) }

/// Immutable expense record carrying a category, amount in cents, and short
/// note.
struct expense { cat: category, cents: i64, note: str }

/// Maps a Category variant to a display label via exhaustive pattern
/// matching.
pub fn category_name(c: category) -> str {
  match c {
    food() => "food",
    travel() => "travel",
    tools() => "tools",
    other(lbl) => cat("other:", lbl),
  }
}

/// Computes reimbursable cents: Travel and Tools at 100%, Food capped at $25,
/// Other at 0.
pub fn reimbursable_cents(e: expense) -> i64 {
  let_par { amt = expense_cents(e) } {
    match expense_cat(e) {
      travel() => amt,
      tools() => amt,
      food() if amt > 2500 => 2500,
      food() => amt,
      other(_) => 0,
    }
  }
}

/// Pure tail-recursive sum of reimbursable cents across a list of expenses.
pub fn sum_reimbursable(items: list<expense>, acc: i64) -> i64 {
  if null(items) {
    acc
  } else {
    sum_reimbursable(cdr(items), acc + reimbursable_cents(car(items)))
  }
}

/// Builds a sample expense list and prints each category and total
/// reimbursable cents.
pub fn main() -> i64 !io {
  let e1 = make_expense(food(), 3200, "team lunch");
  let e2 = make_expense(travel(), 14500, "train ticket");
  let e3 = make_expense(tools(), 4900, "profiler license");
  let e4 = make_expense(other("swag"), 1800, "stickers");
  let items = list(e1, e2, e3, e4);
  let reimb = sum_reimbursable(items, 0);
  print(
    cat(
      "Categories: ",
      category_name(expense_cat(e1)),
      ", ",
      category_name(expense_cat(e2)),
      ", ",
      category_name(expense_cat(e3)),
      ", ",
      category_name(expense_cat(e4))
    )
  );
  print(cat("Reimbursable cents: ", str(reimb)));
  0
}
```

</details>

<details>
<summary>Rendered view of Lesson 2 (Rust, generated verbatim by <code>build/alien-render --lang rust</code>)</summary>

```rust
// [Alien pure view (rust) | 4 fns, 2 structs | 1 effectful]

/// Closed algebraic data type for expense categories (omitting a variant in match fails to compile).
#[derive(Debug, Clone, PartialEq)]
pub enum Category {
    Food,
    Travel,
    Tools,
    Other(String),
}

/// Immutable expense record carrying a category, amount in cents, and short note.
pub struct Expense {
    pub cat: Category,
    pub cents: i64,
    pub note: String,
}

pub fn make_expense(cat: Category, cents: i64, note: String) -> Expense {
    Expense { cat, cents, note }
}

/// Maps a Category variant to a display label via exhaustive pattern matching.
pub fn category_name(c: Category) -> String {
    match c {
        Category::Food => {
            "food"
        }
        Category::Travel => {
            "travel"
        }
        Category::Tools => {
            "tools"
        }
        Category::Other(lbl) => {
            concat("other:", lbl)
        }
    }
}

/// Computes reimbursable cents: Travel and Tools at 100%, Food capped at $25, Other at 0.
pub fn reimbursable_cents(e: Expense) -> i64 {
    let amt = expense_cents(e);
    match expense_cat(e) {
        Category::Travel => {
            amt
        }
        Category::Tools => {
            amt
        }
        Category::Food if (amt > 2500) => {
            2500
        }
        Category::Food => {
            amt
        }
        Category::Other(_) => {
            0
        }
    }
}

/// Pure tail-recursive sum of reimbursable cents across a list of expenses.
pub fn sum_reimbursable(items: Vec<Expense>, acc: i64) -> i64 {
    if items.is_none() {
        acc
    } else {
        sum_reimbursable(tail(items), (acc + reimbursable_cents(head(items))))
    }
}

/// Builds a sample expense list and prints each category and total reimbursable cents.
// !caps: !io
pub fn main() -> i64 {
    let e1 = make_expense(Category::Food, 3200, "team lunch");
    let e2 = make_expense(Category::Travel, 14500, "train ticket");
    let e3 = make_expense(Category::Tools, 4900, "profiler license");
    let e4 = make_expense(Category::Other("swag"), 1800, "stickers");
    let items = vec![e1, e2, e3, e4];
    let reimb = sum_reimbursable(items, 0);
    print(concat("Categories: ", category_name(expense_cat(e1)), ", ", category_name(expense_cat(e2)), ", ", category_name(expense_cat(e3)), ", ", category_name(expense_cat(e4))));
    print(concat("Reimbursable cents: ", reimb.to_string()));
    0
}
```

</details>

- **All 10 rendered views:** [Alien-H](rendered/alien-h/examples/tutorial/02_data_and_match.alh) |
  [Python](rendered/py/examples/tutorial/02_data_and_match.py) |
  [JS](rendered/js/examples/tutorial/02_data_and_match.js) |
  [TS](rendered/ts/examples/tutorial/02_data_and_match.ts) |
  [Rust](rendered/rust/examples/tutorial/02_data_and_match.rs) |
  [Go](rendered/go/examples/tutorial/02_data_and_match.go) |
  [Erlang](rendered/erlang/examples/tutorial/02_data_and_match.erl) |
  [C++](rendered/cpp/examples/tutorial/02_data_and_match.cpp) |
  [Swift](rendered/swift/examples/tutorial/02_data_and_match.swift) |
  [Kotlin](rendered/kotlin/examples/tutorial/02_data_and_match.kt)
- **Mental model:** `(struct Expense ...)` automatically generates `make-expense`, `expense-cat`, `expense-cents`, and `expense-note` without mutating state. `(match ...)` is checked for exhaustiveness at compile time: delete the `((Other _) 0)` arm and the compiler refuses to build until every `Category` variant is handled.
- **Go deeper:** [Data Types, Generics, `struct`, `data`, and `match`](language-guide.md#data-types-generics-struct-data-and-match)

## Lesson 3: `--strict-types` & Pure `Result` Error Handling

Real input can be empty or negative. [`examples/tutorial/03_types_and_result.aln`](../examples/tutorial/03_types_and_result.aln) imports [`lib/result.aln`](../lib/result.aln) to return typed `Ok`/`Err` values with zero exceptions.

```lisp
;;; examples/tutorial/03_types_and_result.aln -- Lesson 3: --strict-types & pure Result error handling
;;; Run: build/alien --strict-types --lib-dir lib --file examples/tutorial/03_types_and_result.aln --run main

(import result :as res)

;; Parsed expense entry validated from raw input fields.
(struct Entry
  (tag str)
  (cents i64))

;; Validates a non-empty tag, returning Ok or a descriptive Err without throwing exceptions.
(def validate-tag ((tag str)) -> (res/Result str str)
  (if (= (len tag) 0)
    (res/Err "empty category tag")
    (res/Ok tag)))

;; Validates that an expense amount is strictly positive and within the $10,000 single-item cap.
(def validate-cents ((cents i64)) -> (res/Result i64 str)
  (cond
    ((<= cents 0) (res/Err "amount must be positive"))
    ((> cents 1000000) (res/Err "amount exceeds single-item cap"))
    (t (res/Ok cents))))

;; Chains both pure checks via result-and-then, short-circuiting on the first Err.
(def build-entry ((tag str) (cents i64)) -> (res/Result Entry str)
  (res/result-and-then
    (validate-tag tag)
    (lambda ((clean-tag str)) -> (res/Result Entry str)
      (res/result-map
        (validate-cents cents)
        (lambda ((clean-cents i64)) -> Entry
          (make-entry clean-tag clean-cents))))))

;; Formats a Result into a human-readable status line using explicit Ok/Err accessors.
(def describe-outcome ((r (res/Result Entry str))) -> str
  (if (res/ok-p r)
    (let ((e (res/ok-val r)))
      (cat "OK: " (entry-tag e) " = " (str (entry-cents e)) "c"))
    (cat "ERR: " (res/err-err r))))

;; Exercises valid and invalid inputs under --strict-types with zero exceptions.
(def main () -> i64 !io
  (print (describe-outcome (build-entry "travel" 8900)))
  (print (describe-outcome (build-entry "" 500)))
  (print (describe-outcome (build-entry "food" -50)))
  0)
```

```sh
build/alien --strict-types --lib-dir lib --file examples/tutorial/03_types_and_result.aln --run main
# => OK: travel = 8900c
# => ERR: empty category tag
# => ERR: amount must be positive
```

<details>
<summary>Writeable Alien-H (<code>.alh</code>) view (rewrapped; verified via <code>build/alien-surface from-aln --verify</code>)</summary>

```rust
//! examples/tutorial/03_types_and_result.aln -- Lesson 3: --strict-types &
//! pure Result error handling
//! Run: build/alien --strict-types --lib-dir lib \
//!      --file examples/tutorial/03_types_and_result.aln --run main

import result as res;

/// Parsed expense entry validated from raw input fields.
struct entry { tag: str, cents: i64 }

/// Validates a non-empty tag, returning Ok or a descriptive Err without
/// throwing exceptions.
pub fn validate_tag(tag: str) -> res::result<str, str> {
  if len(tag) === 0 {
    res::err("empty category tag")
  } else {
    res::ok(tag)
  }
}

/// Validates that an expense amount is strictly positive and within the
/// $10,000 single-item cap.
pub fn validate_cents(cents: i64) -> res::result<i64, str> {
  cond {
    cents <= 0 => res::err("amount must be positive"),
    cents > 1000000 => res::err("amount exceeds single-item cap"),
    t => res::ok(cents),
  }
}

/// Chains both pure checks via result-and-then, short-circuiting on the first
/// Err.
pub fn build_entry(tag: str, cents: i64) -> res::result<entry, str> {
  res::result_and_then(
    validate_tag(tag),
    |clean_tag: str| -> res::result<entry, str> {
      res::result_map(
        validate_cents(cents),
        |clean_cents: i64| -> entry { make_entry(clean_tag, clean_cents) }
      )
    }
  )
}

/// Formats a Result into a human-readable status line using explicit Ok/Err
/// accessors.
pub fn describe_outcome(r: res::result<entry, str>) -> str {
  if res::ok_p(r) {
    let_par { e = res::ok_val(r) } {
      cat("OK: ", entry_tag(e), " = ", str(entry_cents(e)), "c")
    }
  } else {
    cat("ERR: ", res::err_err(r))
  }
}

/// Exercises valid and invalid inputs under --strict-types with zero
/// exceptions.
pub fn main() -> i64 !io {
  print(describe_outcome(build_entry("travel", 8900)));
  print(describe_outcome(build_entry("", 500)));
  print(describe_outcome(build_entry("food", -50)));
  0
}
```

</details>

<details>
<summary>Rendered view of Lesson 3 (Python, generated by <code>build/alien-render --lang py</code>; preamble/imports &amp; semantics helpers omitted)</summary>

```python
# [Alien pure view (python) | 5 fns, 1 structs | 1 effectful]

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
        return ("OK: " + entry_tag(e) + " = " + str(entry_cents(e)) + "c")
    else:
        return ("ERR: " + res.err_err(r))

# Exercises valid and invalid inputs under --strict-types with zero exceptions.
# !caps: !io
def main() -> int:
    print(describe_outcome(build_entry("travel", 8900)))
    print(describe_outcome(build_entry("", 500)))
    print(describe_outcome(build_entry("food", -50)))
    return 0
```

</details>

- **All 10 rendered views:** [Alien-H](rendered/alien-h/examples/tutorial/03_types_and_result.alh) |
  [Python](rendered/py/examples/tutorial/03_types_and_result.py) |
  [JS](rendered/js/examples/tutorial/03_types_and_result.js) |
  [TS](rendered/ts/examples/tutorial/03_types_and_result.ts) |
  [Rust](rendered/rust/examples/tutorial/03_types_and_result.rs) |
  [Go](rendered/go/examples/tutorial/03_types_and_result.go) |
  [Erlang](rendered/erlang/examples/tutorial/03_types_and_result.erl) |
  [C++](rendered/cpp/examples/tutorial/03_types_and_result.cpp) |
  [Swift](rendered/swift/examples/tutorial/03_types_and_result.swift) |
  [Kotlin](rendered/kotlin/examples/tutorial/03_types_and_result.kt)
- **Mental model:** Alien uses a Rust/Erlang error split: expected domain failures (`empty category tag`, `amount must be positive`) are ordinary pure `Result` values checked by the typechecker, reserving runtime traps for bugs and isolated actor crashes. Flipping on `--strict-types` ensures every top-level function signature is explicit and rejects accidental `any`.
- **Go deeper:** [Error Handling Model](language-guide.md#error-handling-model-rusterlang-3-layer-split) | [Standard Option & Result Libraries](api-reference.md#12-standard-option--result-libraries-libresultaln-libresult_ioaln)

## Lesson 4: Explicit Effects & Zero Ambient Authority (`--caps none`)

Split pure business logic into a module ([`examples/tutorial/04_effects_and_caps.aln`](../examples/tutorial/04_effects_and_caps.aln)) and ask the compiler to prove it performs zero I/O, filesystem, or network operations.

```lisp
;;; examples/tutorial/04_effects_and_caps.aln -- Lesson 4: Explicit effects & zero ambient authority
;;; Pure run:    build/alien --strict-types --caps none --file examples/tutorial/04_effects_and_caps.aln --run main
;;; Contrast:    build/alien --strict-types --caps none --file examples/tutorial/01_hello_ledger.aln --run xa-cli-main
;;;              (rejected at compile time because Lesson 1's xa-cli-main declares !io)

;; Pure core module: declares zero effects, so the whole file compiles under --caps none.
(module ledger.core
  (export apply-tax net-budget)

  ;; Applies an integer percentage tax rate (e.g. 8 for 8%) purely without any I/O.
  (def apply-tax ((cents i64) (rate-pct i64)) -> i64
    (+ cents (/ (* cents rate-pct) 100)))

  ;; Computes remaining budget after taxed spend.
  (def net-budget ((budget-cents i64) (spend-cents i64) (rate-pct i64)) -> i64
    (- budget-cents (apply-tax spend-cents rate-pct))))

(import ledger.core :as core)

;; Pure entry point: compiles and runs under --caps none (zero filesystem, network, or stdout authority).
(def main () -> i64
  (core/net-budget 50000 12000 8))
```

```sh
# Pure module compiles and runs cleanly with zero capabilities (returns 37040):
build/alien --strict-types --caps none --file examples/tutorial/04_effects_and_caps.aln --run main
# => 37040

# Trying the same --caps none flag on Lesson 1 fails at compile time because xa-cli-main declares !io:
build/alien --strict-types --caps none --file examples/tutorial/01_hello_ledger.aln --run xa-cli-main
# => LispError: Capability error in xa-cli-main: declared !io not allowed by module --caps
```

<details>
<summary>Writeable Alien-H (<code>.alh</code>) view (rewrapped; verified via <code>build/alien-surface from-aln --verify</code>)</summary>

```rust
//! examples/tutorial/04_effects_and_caps.aln -- Lesson 4: Explicit effects &
//! zero ambient authority
//! Pure run:    build/alien --strict-types --caps none \
//!              --file examples/tutorial/04_effects_and_caps.aln --run main
//! Contrast:    build/alien --strict-types --caps none \
//!              --file examples/tutorial/01_hello_ledger.aln \
//!              --run xa-cli-main
//!              (rejected at compile time because Lesson 1's xa-cli-main
//!              declares !io)

/// Pure core module: declares zero effects, so the whole file compiles under
/// --caps none.
module ledger.core {
  export { apply_tax, net_budget };


  /// Applies an integer percentage tax rate (e.g. 8 for 8%) purely without
  /// any I/O.
  pub fn apply_tax(cents: i64, rate_pct: i64) -> i64 {
    cents + cents * rate_pct / 100
  }


  /// Computes remaining budget after taxed spend.
  pub fn net_budget(
    budget_cents: i64,
    spend_cents: i64,
    rate_pct: i64
  ) -> i64 {
    budget_cents - apply_tax(spend_cents, rate_pct)
  }
}

import ledger.core as core;

/// Pure entry point: compiles and runs under --caps none (zero filesystem,
/// network, or stdout authority).
pub fn main() -> i64 { core::net_budget(50000, 12000, 8) }
```

</details>

<details>
<summary>Rendered view of Lesson 4 (TypeScript, generated by <code>build/alien-render --lang ts</code>; preamble/semantics helpers omitted)</summary>

```typescript
// [Alien pure view (ts) | 3 fns, 0 structs | 0 effectful]

/** Pure core module: declares zero effects, so the whole file compiles under --caps none. */
export namespace ledger.core {
  // export: apply-tax, net-budget

  /** Applies an integer percentage tax rate (e.g. 8 for 8%) purely without any I/O. */
  export function applyTax(cents: bigint, ratePct: bigint): bigint {
    return (cents + al_div((cents * ratePct), 100n));
  }

  /** Computes remaining budget after taxed spend. */
  export function netBudget(budgetCents: bigint, spendCents: bigint, ratePct: bigint): bigint {
    return (budgetCents - applyTax(spendCents, ratePct));
  }

}

import core = ledger.core;

/** Pure entry point: compiles and runs under --caps none (zero filesystem, network, or stdout authority). */
export function main(): bigint {
  return core.netBudget(50000n, 12000n, 8n);
}
```

</details>

- **All 10 rendered views:** [Alien-H](rendered/alien-h/examples/tutorial/04_effects_and_caps.alh) |
  [Python](rendered/py/examples/tutorial/04_effects_and_caps.py) |
  [JS](rendered/js/examples/tutorial/04_effects_and_caps.js) |
  [TS](rendered/ts/examples/tutorial/04_effects_and_caps.ts) |
  [Rust](rendered/rust/examples/tutorial/04_effects_and_caps.rs) |
  [Go](rendered/go/examples/tutorial/04_effects_and_caps.go) |
  [Erlang](rendered/erlang/examples/tutorial/04_effects_and_caps.erl) |
  [C++](rendered/cpp/examples/tutorial/04_effects_and_caps.cpp) |
  [Swift](rendered/swift/examples/tutorial/04_effects_and_caps.swift) |
  [Kotlin](rendered/kotlin/examples/tutorial/04_effects_and_caps.kt)
- **Mental model:** Unlike Python, JavaScript, Go, or Rust where any dependency can silently open a socket or read disk, Alien functions have zero ambient authority. If a file compiles under `--caps none`, the compiler guarantees no code path can print, touch files, or open network sockets.
- **Go deeper:** [Modules & Imports](language-guide.md#modules--imports) | [Effects & Capabilities](language-guide.md#effects--capabilities)

## Lesson 5: Pure Parallelism (`par-let`) & In-Place Affine `!T` Buffers

When datasets grow, [`examples/tutorial/05_parallel_and_unique.aln`](../examples/tutorial/05_parallel_and_unique.aln) combines two Alien performance tools without locks or data races: read-only `&i64-vec` borrows inside deterministic `par-let`, and uniquely owned `!i64-vec` buffers updated in place.

```lisp
;;; examples/tutorial/05_parallel_and_unique.aln -- Lesson 5: Pure parallelism (par-let) & affine !T
;;; Run: build/alien --strict-types --file examples/tutorial/05_parallel_and_unique.aln --run main

;; Sums elements in [i, n) of a borrowed &i64-vec without copying.
(def- sum-range ((v &i64-vec) (i i64) (n i64) (acc i64)) -> i64
  (if (>= i n)
    acc
    (sum-range v (+ i 1) n (+ acc (i64-vec-ref v i)))))

;; Pure helper summing a borrowed batch of expense amounts via pure par-let (scheduled across available cores when beneficial).
(def par-sum-batch ((v &i64-vec)) -> i64
  (let* ((n (i64-vec-len v))
         (mid (/ n 2)))
    (par-let ((lo (sum-range v 0 mid 0))
              (hi (sum-range v mid n 0)))
      (+ lo hi))))

;; Fills a uniquely owned !i64-vec in place (zero extra copies; each i64-vec-set returns the unique handle).
(def fill-buckets ((buf !i64-vec) (i i64) (n i64)) -> !i64-vec
  (if (>= i n)
    buf
    (fill-buckets (i64-vec-set buf i (* (+ i 1) 100)) (+ i 1) n)))

;; Builds two unique !i64-vec buffers in place, sums both concurrently with pure par-let,
;; then updates slot 0 of buffer a in place (FBIP) and re-sums with zero copies.
(def analyze-parallel () -> (tuple i64 i64 i64)
  (let* (((a !i64-vec) (fill-buckets (i64-vec-make 4 0) 0 4))
         ((b !i64-vec) (fill-buckets (i64-vec-make 6 0) 0 6))
         (totals (par-let ((ta (par-sum-batch a))
                           (tb (par-sum-batch b)))
                   (vec ta tb)))
         ((a2 !i64-vec) (i64-vec-set a 0 500))
         (after-a (par-sum-batch a2)))
    (vec (vec-ref totals 0) (vec-ref totals 1) after-a)))

;; Prints deterministic parallel totals and post-FBIP sum.
(def main () -> i64 !io
  (let ((res (analyze-parallel)))
    (print (cat "Batch A=" (str (vec-ref res 0))
                " Batch B=" (str (vec-ref res 1))
                " After in-place update=" (str (vec-ref res 2))))
    0))
```

```sh
build/alien --strict-types --file examples/tutorial/05_parallel_and_unique.aln --run main
# => Batch A=1000 Batch B=2100 After in-place update=1400
```

<details>
<summary>Writeable Alien-H (<code>.alh</code>) view (rewrapped; verified via <code>build/alien-surface from-aln --verify</code>)</summary>

```rust
//! examples/tutorial/05_parallel_and_unique.aln -- Lesson 5: Pure parallelism
//! (par-let) & affine !T
//! Run: build/alien --strict-types \
//!      --file examples/tutorial/05_parallel_and_unique.aln --run main

/// Sums elements in [i, n) of a borrowed &i64-vec without copying.
fn sum_range(v: &i64_vec, i: i64, n: i64, acc: i64) -> i64 {
  if i >= n {
    acc
  } else {
    sum_range(v, i + 1, n, acc + i64_vec_ref(v, i))
  }
}

/// Pure helper summing a borrowed batch of expense amounts via pure par-let
/// (scheduled across available cores when beneficial).
pub fn par_sum_batch(v: &i64_vec) -> i64 {
  let n = i64_vec_len(v);
  let mid = n / 2;
  par_let {
    lo = sum_range(v, 0, mid, 0),
    hi = sum_range(v, mid, n, 0)
  } {
    lo + hi
  }
}

/// Fills a uniquely owned !i64-vec in place (zero extra copies; each
/// i64-vec-set returns the unique handle).
pub fn fill_buckets(buf: !i64_vec, i: i64, n: i64) -> !i64_vec {
  if i >= n {
    buf
  } else {
    fill_buckets(i64_vec_set(buf, i, (i + 1) * 100), i + 1, n)
  }
}

/// Builds two unique !i64-vec buffers in place, sums both concurrently with
/// pure par-let, then updates slot 0 of buffer a in place (FBIP) and re-sums
/// with zero copies.
pub fn analyze_parallel() -> (i64, i64, i64) {
  let a: !i64_vec = fill_buckets(i64_vec_make(4, 0), 0, 4);
  let b: !i64_vec = fill_buckets(i64_vec_make(6, 0), 0, 6);
  let totals =
    par_let {
      ta = par_sum_batch(a),
      tb = par_sum_batch(b)
    } {
      [ta, tb]
    };
  let a2: !i64_vec = i64_vec_set(a, 0, 500);
  let after_a = par_sum_batch(a2);
  [vec_ref(totals, 0), vec_ref(totals, 1), after_a]
}

/// Prints deterministic parallel totals and post-FBIP sum.
pub fn main() -> i64 !io {
  let_par { res = analyze_parallel() } {
    print(
      cat(
        "Batch A=",
        str(vec_ref(res, 0)),
        " Batch B=",
        str(vec_ref(res, 1)),
        " After in-place update=",
        str(vec_ref(res, 2))
      )
    );
    0
  }
}
```

</details>

<details>
<summary>Rendered view of Lesson 5 (Rust, generated by <code>build/alien-render --lang rust</code>; semantics helpers omitted)</summary>

```rust
// [Alien pure view (rust) | 5 fns, 0 structs | 1 effectful]

/// Sums elements in [i, n) of a borrowed &i64-vec without copying.
// local
fn sum_range(v: &[i64], i: i64, n: i64, acc: i64) -> i64 {
    if (i >= n) {
        acc
    } else {
        sum_range(v, (i + 1), n, (acc + al_vec_ref(v, i)))
    }
}

/// Pure helper summing a borrowed batch of expense amounts via pure par-let (scheduled across available cores when beneficial).
pub fn par_sum_batch(v: &[i64]) -> i64 {
    let n = v.len();
    let mid = al_div(n, 2);
    // par-let
    let lo = sum_range(v, 0, mid, 0);
    let hi = sum_range(v, mid, n, 0);
    (lo + hi)
}

/// Fills a uniquely owned !i64-vec in place (zero extra copies; each i64-vec-set returns the unique handle).
// !unique: buf: !i64-vec, -> !i64-vec
pub fn fill_buckets(buf: Vec<i64>, i: i64, n: i64) -> Vec<i64> {
    if (i >= n) {
        buf
    } else {
        fill_buckets(i64_vec_set(buf, i, ((i + 1) * 100)), (i + 1), n)
    }
}

/// Builds two unique !i64-vec buffers in place, sums both concurrently with pure par-let,
/// then updates slot 0 of buffer a in place (FBIP) and re-sums with zero copies.
pub fn analyze_parallel() -> (i64, i64, i64) {
    let a: Vec<i64> = fill_buckets(vec![0; (4) as usize], 0, 4); // !unique
    let b: Vec<i64> = fill_buckets(vec![0; (6) as usize], 0, 6); // !unique
    let totals = {
        // par-let
        let ta = par_sum_batch(&a);
        let tb = par_sum_batch(&b);
        vec![ta, tb]
    };
    let a2: Vec<i64> = i64_vec_set(a, 0, 500); // !unique
    let after_a = par_sum_batch(&a2);
    vec![totals[0], totals[1], after_a]
}

/// Prints deterministic parallel totals and post-FBIP sum.
// !caps: !io
pub fn main() -> i64 {
    let res = analyze_parallel();
    print(concat("Batch A=", res[0].to_string(), " Batch B=", res[1].to_string(), " After in-place update=", res[2].to_string()));
    0
}
```

</details>

- **All 10 rendered views:** [Alien-H](rendered/alien-h/examples/tutorial/05_parallel_and_unique.alh) |
  [Python](rendered/py/examples/tutorial/05_parallel_and_unique.py) |
  [JS](rendered/js/examples/tutorial/05_parallel_and_unique.js) |
  [TS](rendered/ts/examples/tutorial/05_parallel_and_unique.ts) |
  [Rust](rendered/rust/examples/tutorial/05_parallel_and_unique.rs) |
  [Go](rendered/go/examples/tutorial/05_parallel_and_unique.go) |
  [Erlang](rendered/erlang/examples/tutorial/05_parallel_and_unique.erl) |
  [C++](rendered/cpp/examples/tutorial/05_parallel_and_unique.cpp) |
  [Swift](rendered/swift/examples/tutorial/05_parallel_and_unique.swift) |
  [Kotlin](rendered/kotlin/examples/tutorial/05_parallel_and_unique.kt)
- **Mental model:** `!i64-vec` means "this binding is the sole owner of the buffer", so `i64-vec-set` mutates memory in place with zero copies while preserving functional semantics (using an old handle after consuming it is a compile-time error). Inside `par-let`, read-only borrows (`&i64-vec`) let the runtime evaluate disjoint halves safely in parallel across available cores (or inline when small) with identical deterministic results.
- **Go deeper:** [Affine Uniqueness (`!T`) & Scoped Arenas](language-guide.md#affine-uniqueness-t--scoped-arenas-with-arena) | [Concurrency Guide](concurrency-guide.md)

## Lesson 6: Zero-Install Formal Verification (`--verify-native`)

Unit tests check sample inputs; [`examples/tutorial/06_prove_it.aln`](../examples/tutorial/06_prove_it.aln) attaches `requires`, `ensures`, and `decreases` contracts directly to the ledger functions and proves them mathematically for all inputs satisfying the declared preconditions, in milliseconds, with no external solver or Lean install required.

```lisp
;;; examples/tutorial/06_prove_it.aln -- Lesson 6: Zero-install formal verification (--verify-native)
;;; Run:    build/alien --strict-types --caps none --file examples/tutorial/06_prove_it.aln --run demo
;;; Verify: build/alien --verify-native --caps none --file examples/tutorial/06_prove_it.aln

;; Clamps an expense spend into [0, cap] with a machine-checked postcondition.
(def clamp-spend ((spend i64) (cap i64)) -> i64
  (requires (>= cap 0))
  (ensures (and (>= result 0) (<= result cap)))
  (cond
    ((< spend 0) 0)
    ((> spend cap) cap)
    (t spend)))

;; Computes remaining non-negative budget after a clamped spend (proven never to underflow below 0).
(def safe-remaining ((budget i64) (spend i64)) -> i64
  (requires (>= budget 0))
  (ensures (and (>= result 0) (<= result budget)))
  (- budget (clamp-spend spend budget)))

;; Verified terminating recursive sum of 1..n (proven non-negative and overflow-free in 61-bit i64).
(def sum-tiers ((n i64)) -> i64
  (requires (and (>= n 0) (<= n 1000)))
  (ensures (and (>= result 0) (<= result (* n 1000))))
  (decreases n)
  (if (<= n 0)
    0
    (+ n (sum-tiers (- n 1)))))

;; Pure verified entry point combining all three proven invariants.
(def demo () -> (tuple i64 i64 i64)
  (vec (clamp-spend 4200 2500)
       (safe-remaining 10000 14000)
       (sum-tiers 10)))
```

```sh
build/alien --strict-types --caps none --file examples/tutorial/06_prove_it.aln --run demo
# => #(2500 0 55)

build/alien --verify-native --caps none --file examples/tutorial/06_prove_it.aln
# => [VERIFIED-NATIVE] examples/tutorial/06_prove_it.aln (...): pure --caps none OK,
#    native kernel exit=0, contracts=3, specs=3, laws=0, vcs=72, kernel_certs=56 in ~25 ms
```

<details>
<summary>Writeable Alien-H (<code>.alh</code>) view (rewrapped; verified via <code>build/alien-surface from-aln --verify</code>)</summary>

```rust
//! examples/tutorial/06_prove_it.aln -- Lesson 6: Zero-install formal
//! verification (--verify-native)
//! Run:    build/alien --strict-types --caps none \
//!         --file examples/tutorial/06_prove_it.aln --run demo
//! Verify: build/alien --verify-native --caps none \
//!         --file examples/tutorial/06_prove_it.aln

/// Clamps an expense spend into [0, cap] with a machine-checked
/// postcondition.
pub fn clamp_spend(spend: i64, cap: i64) -> i64 {
  requires(cap >= 0);
  ensures(result >= 0 && result <= cap);
  cond {
    spend < 0 => 0,
    spend > cap => cap,
    t => spend,
  }
}

/// Computes remaining non-negative budget after a clamped spend (proven never
/// to underflow below 0).
pub fn safe_remaining(budget: i64, spend: i64) -> i64 {
  requires(budget >= 0);
  ensures(result >= 0 && result <= budget);
  budget - clamp_spend(spend, budget)
}

/// Verified terminating recursive sum of 1..n (proven non-negative and
/// overflow-free in 61-bit i64).
pub fn sum_tiers(n: i64) -> i64 {
  requires(n >= 0 && n <= 1000);
  ensures(result >= 0 && result <= n * 1000);
  decreases(n);
  if n <= 0 { 0 } else { n + sum_tiers(n - 1) }
}

/// Pure verified entry point combining all three proven invariants.
pub fn demo() -> (i64, i64, i64) {
  [clamp_spend(4200, 2500), safe_remaining(10000, 14000), sum_tiers(10)]
}
```

</details>

<details>
<summary>Rendered view of Lesson 6 (Python, generated by <code>build/alien-render --lang py</code>; preamble omitted)</summary>

```python
# [Alien pure view (python) | 4 fns, 0 structs | 0 effectful]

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
```

</details>

- **All 10 rendered views:** [Alien-H](rendered/alien-h/examples/tutorial/06_prove_it.alh) |
  [Python](rendered/py/examples/tutorial/06_prove_it.py) |
  [JS](rendered/js/examples/tutorial/06_prove_it.js) | [TS](rendered/ts/examples/tutorial/06_prove_it.ts) |
  [Rust](rendered/rust/examples/tutorial/06_prove_it.rs) |
  [Go](rendered/go/examples/tutorial/06_prove_it.go) |
  [Erlang](rendered/erlang/examples/tutorial/06_prove_it.erl) |
  [C++](rendered/cpp/examples/tutorial/06_prove_it.cpp) |
  [Swift](rendered/swift/examples/tutorial/06_prove_it.swift) |
  [Kotlin](rendered/kotlin/examples/tutorial/06_prove_it.kt)
- **Mental model:** Inline contracts prove both business invariants (`safe-remaining` can never underflow below `0` for any `budget >= 0`) and machine-level safety (`sum-tiers` always terminates via `decreases n` and never overflows 61-bit `i64` for `0 <= n <= 1000`). When you need an external proof assistant check, `alien --verify` extracts the exact same file to Lean 4 with zero drift.
- **Go deeper:** [Verification & Security](verification-and-security.md) | [Translation Validation](translation-validation.md)

## Lesson 7: Stateful Concurrency with Typed Actors & Selective Receive

Pure `par-let` covers stateless data parallelism. When you need a long-lived stateful service without shared mutable memory or locks, [`examples/tutorial/07_actors.aln`](../examples/tutorial/07_actors.aln) runs the ledger as an Erlang-style actor with a statically typed mailbox (`(pid LedgerMsg)`), selective `recv-match`, and a synchronous shutdown handshake.

```lisp
;;; examples/tutorial/07_actors.aln -- Lesson 7: Stateful concurrency with typed actors & selective receive
;;; Stock actors: build/alien --strict-types --file examples/tutorial/07_actors.aln --run main
;;; Green actors: build/alien --acr --strict-types --file examples/tutorial/07_actors.aln --run main

;; Reply messages sent back from the ledger actor to a caller.
(data ReplyMsg
  (TotalReply (cents i64))
  (Stopped))

;; Typed actor handle that only accepts ReplyMsg values.
(type ReplyPid (pid ReplyMsg))

;; Command protocol accepted by the stateful ledger actor.
(data LedgerMsg
  (AddExpense (cents i64))
  (GetTotal (reply-to ReplyPid))
  (Stop (reply-to ReplyPid)))

;; Typed actor handle that only accepts LedgerMsg commands.
(type LedgerPid (pid LedgerMsg))

;; Stateful actor loop holding the running total purely as a tail-recursive argument (zero locks).
(def- ledger-loop ((total i64)) -> i64 !actors
  (recv-match
    ((AddExpense cents) (ledger-loop (+ total cents)))
    ((GetTotal caller)
     (progn
       (send caller (TotalReply total))
       (ledger-loop total)))
    ((Stop caller)
     (progn
       (send caller (Stopped))
       total))))

;; Selectively receives a TotalReply from the ledger actor.
(def- await-total () -> i64 !actors
  (recv-match
    ((TotalReply cents) cents)))

;; Selectively receives the synchronous Stopped confirmation before main exits.
(def- await-stop () -> sym !actors
  (recv-match
    ((Stopped) 'stopped)))

;; Spawns a stateful ledger actor, sends three expenses, queries the running total, and confirms shutdown.
(def main () -> i64 (!io !actors)
  (let* (((ledger LedgerPid) (spawn ledger-loop (list 0)))
         (_1 (send ledger (AddExpense 1250)))
         (_2 (send ledger (AddExpense 480)))
         (_3 (send ledger (AddExpense 2305)))
         (_4 (send ledger (GetTotal (self))))
         (total (await-total))
         (_5 (send ledger (Stop (self))))
         (_6 (await-stop)))
    (print (cat "Actor ledger total: " (str total)))
    0))
```

Run the exact same code on stock OS-thread actors, or add `--acr` for M:N preemptive green actors:

```sh
# Stock OS-thread actors:
build/alien --strict-types --file examples/tutorial/07_actors.aln --run main
# => Actor ledger total: 4035

# ACR M:N preemptive green actors (same source, scales to 100k+ concurrent actors):
build/alien --acr --strict-types --file examples/tutorial/07_actors.aln --run main
# => Actor ledger total: 4035
```

<details>
<summary>Writeable Alien-H (<code>.alh</code>) view (rewrapped; verified via <code>build/alien-surface from-aln --verify</code>)</summary>

Note: `recv-match` has no dedicated v1 `.alh` sugar yet, so Alien-H preserves it verbatim via `sexp("...")` to guarantee a bit-exact `.aln <-> .alh` round-trip.

```rust
//! examples/tutorial/07_actors.aln -- Lesson 7: Stateful concurrency with
//! typed actors & selective receive
//! Stock actors: build/alien --strict-types \
//!               --file examples/tutorial/07_actors.aln --run main
//! Green actors: build/alien --acr --strict-types \
//!               --file examples/tutorial/07_actors.aln --run main

/// Reply messages sent back from the ledger actor to a caller.
enum replymsg { totalreply(cents: i64), stopped() }

/// Typed actor handle that only accepts ReplyMsg values.
type replypid = pid<replymsg>;

/// Command protocol accepted by the stateful ledger actor.
enum ledgermsg {
  addexpense(cents: i64),
  gettotal(reply_to: replypid),
  stop(reply_to: replypid)
}

/// Typed actor handle that only accepts LedgerMsg commands.
type ledgerpid = pid<ledgermsg>;

/// Stateful actor loop holding the running total purely as a tail-recursive
/// argument (zero locks).
sexp("(def- ledger-loop ((total i64)) -> i64 !actors
  (recv-match
    ((AddExpense cents) (ledger-loop (+ total cents)))
    ((GetTotal caller)
     (progn
       (send caller (TotalReply total))
       (ledger-loop total)))
    ((Stop caller)
     (progn
       (send caller (Stopped))
       total))))")

/// Selectively receives a TotalReply from the ledger actor.
sexp("(def- await-total () -> i64 !actors
  (recv-match
    ((TotalReply cents) cents)))")

/// Selectively receives the synchronous Stopped confirmation before main
/// exits.
sexp("(def- await-stop () -> sym !actors
  (recv-match
    ((Stopped) 'stopped)))")

/// Spawns a stateful ledger actor, sends three expenses, queries the running
/// total, and confirms shutdown.
pub fn main() -> i64 (!io !actors) {
  let ledger: ledgerpid = spawn(ledger_loop, list(0));
  let _1 = send(ledger, addexpense(1250));
  let _2 = send(ledger, addexpense(480));
  let _3 = send(ledger, addexpense(2305));
  let _4 = send(ledger, gettotal(self()));
  let total = await_total();
  let _5 = send(ledger, stop(self()));
  let _6 = await_stop();
  print(cat("Actor ledger total: ", str(total)));
  0
}
```

</details>

<details>
<summary>Rendered views of Lesson 7 (Erlang, trailing helper omitted; and Python, body verbatim)</summary>

**Erlang** (`build/alien-render --lang erlang examples/tutorial/07_actors.aln`, trailing `al_str` helper omitted):

```erlang
% [Alien pure view (erlang) | 4 fns, 2 structs | 4 effectful]
% effects: spawn=1
-module(alien_mod).
-export([main/0]).
-export_type([replypid/0, ledgerpid/0]).

%% Reply messages sent back from the ledger actor to a caller.
%% -type replymsg() :: {totalreply, integer()} | {stopped}.

%% Typed actor handle that only accepts ReplyMsg values.
-type replypid() :: pid().

%% Command protocol accepted by the stateful ledger actor.
%% -type ledgermsg() :: {addexpense, integer()} | {gettotal, replypid()} | {stop, replypid()}.

%% Typed actor handle that only accepts LedgerMsg commands.
-type ledgerpid() :: pid().

%% Stateful actor loop holding the running total purely as a tail-recursive argument (zero locks).
% local
% !caps: !actors
% -spec ledger_loop(integer()) -> integer().
ledger_loop(Total) ->
    receive
        {addexpense, Cents} -> ledger_loop((Total + Cents));
        {gettotal, Caller} -> (Caller ! {totalreply, Total}),
        ledger_loop(Total);
        {stop, Caller_1} -> (Caller_1 ! {stopped}),
        Total
    end.

%% Selectively receives a TotalReply from the ledger actor.
% local
% !caps: !actors
% -spec await_total() -> integer().
await_total() ->
    receive
        {totalreply, Cents} -> Cents
    end.

%% Selectively receives the synchronous Stopped confirmation before main exits.
% local
% !caps: !actors
% -spec await_stop() -> atom().
await_stop() ->
    receive
        {stopped} -> stopped
    end.

%% Spawns a stateful ledger actor, sends three expenses, queries the running total, and confirms shutdown.
% !caps: (!io !actors)
% -spec main() -> integer().
main() ->
    Ledger = spawn(fun() -> ledger_loop(0) end),
    _1 = (Ledger ! {addexpense, 1250}),
    _2 = (Ledger ! {addexpense, 480}),
    _3 = (Ledger ! {addexpense, 2305}),
    _4 = (Ledger ! {gettotal, self()}),
    Total = await_total(),
    _5 = (Ledger ! {stop, self()}),
    _6 = await_stop(),
    print(("Actor ledger total: " ++ al_str(Total))),
    0.
```

**Python** (`build/alien-render --lang py examples/tutorial/07_actors.aln`, body verbatim):

```python
# [Alien pure view (python) | 4 fns, 2 structs | 4 effectful]
# effects: spawn=1
from __future__ import annotations
from dataclasses import dataclass
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))

# Reply messages sent back from the ledger actor to a caller.
@dataclass(frozen=True)
class TotalReply:
    cents: int

@dataclass(frozen=True)
class Stopped:
    pass

ReplyMsg = TotalReply | Stopped

# Typed actor handle that only accepts ReplyMsg values.
type ReplyPid = Pid[ReplyMsg]

# Command protocol accepted by the stateful ledger actor.
@dataclass(frozen=True)
class AddExpense:
    cents: int

@dataclass(frozen=True)
class GetTotal:
    reply_to: ReplyPid

@dataclass(frozen=True)
class Stop:
    reply_to: ReplyPid

LedgerMsg = AddExpense | GetTotal | Stop

# Typed actor handle that only accepts LedgerMsg commands.
type LedgerPid = Pid[LedgerMsg]

# Stateful actor loop holding the running total purely as a tail-recursive argument (zero locks).
# local
# !caps: !actors
def ledger_loop(total: int) -> int:
    __xar_msg = recv()  # recv-match
    match __xar_msg:
        case AddExpense(cents):
            return ledger_loop((total + cents))
        case GetTotal(caller):
            send(caller, TotalReply(total))
            return ledger_loop(total)
        case Stop(caller):
            send(caller, Stopped())
            return total

# Selectively receives a TotalReply from the ledger actor.
# local
# !caps: !actors
def await_total() -> int:
    __xar_msg = recv()  # recv-match
    match __xar_msg:
        case TotalReply(cents):
            return cents

# Selectively receives the synchronous Stopped confirmation before main exits.
# local
# !caps: !actors
def await_stop() -> str:
    __xar_msg = recv()  # recv-match
    match __xar_msg:
        case Stopped():
            return sym("stopped")

# Spawns a stateful ledger actor, sends three expenses, queries the running total, and confirms shutdown.
# !caps: (!io !actors)
def main() -> int:
    ledger: LedgerPid = spawn(ledger_loop, [0])
    _1 = send(ledger, AddExpense(1250))
    _2 = send(ledger, AddExpense(480))
    _3 = send(ledger, AddExpense(2305))
    _4 = send(ledger, GetTotal(self()))
    total = await_total()
    _5 = send(ledger, Stop(self()))
    _6 = await_stop()
    print(("Actor ledger total: " + str(total)))
    return 0
```

</details>

- **All 10 rendered views:** [Alien-H](rendered/alien-h/examples/tutorial/07_actors.alh) |
  [Python](rendered/py/examples/tutorial/07_actors.py) | [JS](rendered/js/examples/tutorial/07_actors.js) |
  [TS](rendered/ts/examples/tutorial/07_actors.ts) | [Rust](rendered/rust/examples/tutorial/07_actors.rs) |
  [Go](rendered/go/examples/tutorial/07_actors.go) |
  [Erlang](rendered/erlang/examples/tutorial/07_actors.erl) |
  [C++](rendered/cpp/examples/tutorial/07_actors.cpp) |
  [Swift](rendered/swift/examples/tutorial/07_actors.swift) |
  [Kotlin](rendered/kotlin/examples/tutorial/07_actors.kt)
- **Mental model:** An actor owns its state privately as a tail-recursive function argument (`(ledger-loop (+ total cents))`), so there are no mutexes or data races. Typed handles (`(pid LedgerMsg)`) let the compiler reject wrong message types at `send`, `recv-match` selectively pulls matching messages (and supports optional `((:after ms) fallback)` timeouts when needed), and functions touching actors must declare `!actors` explicitly.
- **Go deeper:** [Actor Basics & Selective Receive](concurrency-guide.md#4-actor-basics--selective-receive) | [Links, Trapping Exits & Supervision Trees](concurrency-guide.md#5-links-trapping-exits--supervision-trees) | [ACR Runtime Reference](acr.md)

## Where to Go Next

- **Build real multi-platform apps (Web, iOS/Android, Desktop, DB, ML):** [App Builder Guide](app-builder.md)
- **Look up full language rules, macros, and semantics:** [Language Guide](language-guide.md)
- **Write Alien in braces syntax (Alien-H `.alh` <-> `.aln`):** [Alien-H Guide](language-guide.md#optional-surface-syntax-alien-h-alh-and-aln) | [Alien-H Design Spec](designs/compiler/alien-surface-syntax-design.md) | [`lib/surface/`](../lib/surface/)
- **Browse every builtin, collection, and `lib/` package:** [API & Builtins Reference](api-reference.md) | [`lib/README.md`](../lib/README.md)
- **Explore tooling (LSP, formatter, cross-compilation, `--render`):** [CLI & Tooling Reference](cli-and-tooling.md) | [Rendered Example Views](rendered/README.md)
