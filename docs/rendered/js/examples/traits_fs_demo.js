// [Alien pure view (js) | 6 fns, 2 structs | 4 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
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
function al_idx(i) { // integer index (BigInt) -> JS Number for array/string access; a float index is an error as in Alien
  if (typeof i !== "bigint") throw new TypeError("index must be an integer");
  return Number(i);
}
function al_at(v, i) { // at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
  if (v === null) return null;
  const b = typeof v === "string" ? al_bytes(v) : v; // strings are byte strings (UTF-8)
  const k = i < 0 ? b.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= b.length) throw new Error("Index out of bounds");
  return (b instanceof Uint8Array || b instanceof Int32Array) ? BigInt(b[k]) : b[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
function al_len(v) { // len: nil -> 0n, strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  if (v === null) return 0n;
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
function al_sub(s, i, j) { // sub: byte-string slice. APPROXIMATE: a cut inside a multi-byte character decodes to U+FFFD (JS strings cannot hold raw bytes)
  if (typeof s !== "string") return s.slice(al_idx(i), al_idx(j));
  return new TextDecoder().decode(al_bytes(s).slice(al_idx(i), al_idx(j)));
}
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Key-value source whose lookups perform effect !e, bound by each impl. */
/**
 * Alien trait Store: statically monomorphized, zero runtime dispatch.
 * Effects: !e
 * @template S
 * @typedef {Object} Store
 * @property {(x: S, k: string) => (string | null)} storeGet
 */

/** Pure in-memory store. */
class MemStore {
  constructor(m) {
    this.m = m;
    Object.freeze(this);
  }
}

/** Read-only directory store: key k names the file dir/k. */
class FileStore {
  constructor(dir) {
    this.dir = dir;
    Object.freeze(this);
  }
}

/** @param {MemStore} x @param {string} k @returns {(string | null)} */
function storeMemstoreStoreGet(x, k) {
  return (memstoreM(x).get(k) ?? null);
}

/** Alien impl (Store memstore) @type {Store<MemStore>} */
const Store_memstore = Object.freeze({ storeGet: storeMemstoreStoreGet });

/** Drops one trailing newline, so a one-line file reads as its bare value. */
// local
/** @param {string} s @returns {string} */
function chomp(s) {
  if (((al_len(s) > 0n) && (al_at(s, al_wrap((al_len(s) - 1n))) === 10n))) {
    return al_sub(s, 0n, al_wrap((al_len(s) - 1n)));
  } else {
    return s;
  }
}

/** @param {FileStore} x @param {string} k @caps !fs-ro @returns {(string | null)} */
function storeFilestoreStoreGet(x, k) {
  const path = (filestoreDir(x) + "/" + k);
  if (al_truthy(sysStat(path))) {
    return chomp(readFile(path));
  } else {
    return null;
  }
}

/** Alien impl (Store filestore) @type {Store<FileStore>} */
const Store_filestore = Object.freeze({ storeGet: storeFilestoreStoreGet });

// Alien resolves this trait method statically; this view forwards to the impls.
function storeGet(x, k) {
  if (x instanceof MemStore) {
    return storeMemstoreStoreGet(x, k);
  }
  return storeFilestoreStoreGet(x, k);
}

/** Effect-polymorphic lookup with a default: pure for MemStore, !fs-ro for FileStore. */
/** @requires A: Store @template A @param {A} st @param {string} k @param {string} d @caps !e @returns {string} */
function fetchOr(st, k, d) {
  const v = storeGet(st, k);
  if (al_truthy(v)) {
    return v;
  } else {
    return d;
  }
}

/** First store in a (dyn (Store !fs-ro)) chain holding k, or d; each call is charged !fs-ro. */
// local
/** @param {readonly Store[]} xs @param {string} k @param {string} d @caps !fs-ro @returns {string} */
function dynFetch(xs, k, d) {
  if ((xs === null)) {
    return d;
  } else {
    const v = head(xs).storeGet(k);
    if (al_truthy(v)) {
      return v;
    } else {
      return dynFetch(tail(xs), k, d);
    }
  }
}

/** Pure and !fs-ro lookups, then one heterogeneous trait-object chain over both instances. */
/** @caps !fs-ro @returns {readonly string[]} */
function main() {
  const mem = makeMemstore(new Map([["ostype", "mem-first"], ["lang", "alien"]]));
  const disk = makeFilestore("/proc/sys/kernel");
  const chain = [
    ((__d) => ({ storeGet: (k) => Store_filestore.storeGet(__d, k) }))(disk),
    ((__d) => ({ storeGet: (k) => Store_memstore.storeGet(__d, k) }))(mem)
  ];
  return [
    ("mem=" + fetchOr(mem, "lang", "?")),
    ("disk=" + fetchOr(disk, "ostype", "?") + "/" + fetchOr(disk, "no-such-key", "-")),
    ("chain=" + dynFetch(chain, "ostype", "-") + "/" + dynFetch(chain, "lang", "-") + "/" + dynFetch(chain, "zz", "-"))
  ];
}

