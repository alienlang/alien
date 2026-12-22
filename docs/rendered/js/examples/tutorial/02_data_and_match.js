// [Alien pure view (js) | 4 fns, 2 structs | 1 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const al_str = (x) => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n

/** Closed algebraic data type for expense categories (omitting a variant in match fails to compile). */
/** @typedef {{ tag: "Food" } | { tag: "Travel" } | { tag: "Tools" } | { tag: "Other", label: string }} Category */
/** @returns {Category} */
function Food() { return { tag: "Food" }; }
/** @returns {Category} */
function Travel() { return { tag: "Travel" }; }
/** @returns {Category} */
function Tools() { return { tag: "Tools" }; }
/** @param {string} label @returns {Category} */
function Other(label) { return { tag: "Other", label }; }

/** Immutable expense record carrying a category, amount in cents, and short note. */
class Expense {
  constructor(cat, cents, note) {
    this.cat = cat;
    this.cents = cents;
    this.note = note;
    Object.freeze(this);
  }
}

/** Maps a Category variant to a display label via exhaustive pattern matching. */
/** @param {Category} c @returns {string} */
function categoryName(c) {
  const __xar_m = c;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "Food")) {
    return "food";
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "Travel")) {
    return "travel";
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "Tools")) {
    return "tools";
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "Other")) {
    const lbl = __xar_m.label;
    return ("other:" + lbl);
  }
  return null;
}

/** Computes reimbursable cents: Travel and Tools at 100%, Food capped at $25, Other at 0. */
/** @param {Expense} e @returns {bigint} */
function reimbursableCents(e) {
  const amt = expenseCents(e);
  const __xar_m = expenseCat(e);
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "Travel")) {
    return amt;
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "Tools")) {
    return amt;
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "Food")) {
    if ((amt > 2500n)) {
      return 2500n;
    }
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "Food")) {
    return amt;
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "Other")) {
    return 0n;
  }
  return null;
}

/** Pure tail-recursive sum of reimbursable cents across a list of expenses. */
/** @param {readonly Expense[]} items @param {bigint} acc @returns {bigint} */
function sumReimbursable(items, acc) {
  if ((items === null)) {
    return acc;
  } else {
    return sumReimbursable(tail(items), (acc + reimbursableCents(head(items))));
  }
}

/** Builds a sample expense list and prints each category and total reimbursable cents. */
/** @caps !io @returns {bigint} */
function main() {
  const e1 = makeExpense(Food(), 3200n, "team lunch");
  const e2 = makeExpense(Travel(), 14500n, "train ticket");
  const e3 = makeExpense(Tools(), 4900n, "profiler license");
  const e4 = makeExpense(Other("swag"), 1800n, "stickers");
  const items = [e1, e2, e3, e4];
  const reimb = sumReimbursable(items, 0n);
  print(("Categories: " + categoryName(expenseCat(e1)) + ", " + categoryName(expenseCat(e2)) + ", " + categoryName(expenseCat(e3)) + ", " + categoryName(expenseCat(e4))));
  print(("Reimbursable cents: " + al_str(reimb)));
  return 0n;
}

