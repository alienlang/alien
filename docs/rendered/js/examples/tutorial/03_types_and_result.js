// [Alien pure view (js) | 5 fns, 1 structs | 1 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const al_str = (x) => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
function al_bytes(s) { // UTF-8 bytes of a string; a lone surrogate U+DC80..U+DCFF stands for the raw byte 0x80..0xFF
  const out = [];
  for (const ch of s) {
    const c = ch.codePointAt(0);
    if (c >= 0xDC80 && c <= 0xDCFF) out.push(c - 0xDC00);
    else for (const b of new TextEncoder().encode(ch)) out.push(b);
  }
  return Uint8Array.from(out);
}
function al_len(v) { // len: nil -> 0n, strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  if (v === null) return 0n;
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}

// import result as res

/** Parsed expense entry validated from raw input fields. */
class Entry {
  constructor(tag, cents) {
    this.tag = tag;
    this.cents = cents;
    Object.freeze(this);
  }
}

/** Validates a non-empty tag, returning Ok or a descriptive Err without throwing exceptions. */
/** @param {string} tag @returns {res.Result<string, string>} */
function validateTag(tag) {
  if ((al_len(tag) === 0n)) {
    return res.err("empty category tag");
  } else {
    return res.ok(tag);
  }
}

/** Validates that an expense amount is strictly positive and within the $10,000 single-item cap. */
/** @param {bigint} cents @returns {res.Result<bigint, string>} */
function validateCents(cents) {
  if ((cents <= 0n)) {
    return res.err("amount must be positive");
  } else if ((cents > 1000000n)) {
    return res.err("amount exceeds single-item cap");
  } else {
    return res.ok(cents);
  }
}

/** Chains both pure checks via result-and-then, short-circuiting on the first Err. */
/** @param {string} tag @param {bigint} cents @returns {res.Result<Entry, string>} */
function buildEntry(tag, cents) {
  return res.resultAndThen(
    validateTag(tag),
    ((cleanTag) => {
      return res.resultMap(
        validateCents(cents),
        ((cleanCents) => {
          return makeEntry(cleanTag, cleanCents);
        })
      );
    })
  );
}

/** Formats a Result into a human-readable status line using explicit Ok/Err accessors. */
/** @param {res.Result<Entry, string>} r @returns {string} */
function describeOutcome(r) {
  if (al_truthy(res.okP(r))) {
    const e = res.okVal(r);
    return ("OK: " + entryTag(e) + " = " + al_str(entryCents(e)) + "c");
  } else {
    return ("ERR: " + res.errErr(r));
  }
}

/** Exercises valid and invalid inputs under --strict-types with zero exceptions. */
/** @caps !io @returns {bigint} */
function main() {
  print(describeOutcome(buildEntry("travel", 8900n)));
  print(describeOutcome(buildEntry("", 500n)));
  print(describeOutcome(buildEntry("food", -50n)));
  return 0n;
}

