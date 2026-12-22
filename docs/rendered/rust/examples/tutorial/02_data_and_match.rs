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

