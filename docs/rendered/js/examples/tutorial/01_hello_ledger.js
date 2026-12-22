// [Alien pure view (js) | 3 fns, 0 structs | 1 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const al_str = (x) => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
function al_div(a, b) { // integers (BigInt): floored division (rounds toward -infinity); f64: true division; mixing is an error
  if (typeof a === "bigint" && typeof b === "bigint") {
    if (b === 0n) throw new Error("division by zero");
    const q = a / b; return (a % b !== 0n && (a < 0n) !== (b < 0n)) ? q - 1n : q;
  }
  if (typeof a === "number" && typeof b === "number") return a / b;
  throw new TypeError("Cannot mix integer and float operands");
}
function al_mod(a, b) { // integer floored modulo: result has the sign of b
  if (typeof a !== "bigint" || typeof b !== "bigint") throw new TypeError("mod expects integer operands");
  if (b === 0n) throw new Error("division by zero");
  const m = a % b;
  return (m !== 0n && (m < 0n) !== (b < 0n)) ? m + b : m;
}

/** Formats an integer amount in cents as a readable dollar string (e.g. 1250 -> "$12.50"). */
/** @param {bigint} cents @returns {string} */
function formatCents(cents) {
  const dollars = al_div(cents, 100n);
  const rem = al_mod(cents, 100n);
  const pad = ((rem < 10n) ? "0" : "");
  return ("$" + al_str(dollars) + "." + pad + al_str(rem));
}

/** Pure helper computing the total of three expense amounts in cents. */
/** @param {bigint} a @param {bigint} b @param {bigint} c @returns {bigint} */
function totalThree(a, b, c) {
  return (a + (b + c));
}

/** Script and native CLI entry point printing our first formatted ledger total. */
/** @caps !io @returns {bigint} */
function xaCliMain() {
  const total = totalThree(1250n, 480n, 2305n);
  print(("Ledger total: " + formatCents(total)));
  return 0n;
}

