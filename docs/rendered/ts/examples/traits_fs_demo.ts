// [Alien pure view (ts) | 6 fns, 2 structs | 4 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
function al_bytes(s: any): any { // UTF-8 bytes of a string; a lone surrogate U+DC80..U+DCFF stands for the raw byte 0x80..0xFF
  const out: number[] = [];
  for (const ch of s) {
    const c = ch.codePointAt(0)!;
    if (c >= 0xDC80 && c <= 0xDCFF) out.push(c - 0xDC00);
    else for (const b of new TextEncoder().encode(ch)) out.push(b);
  }
  return Uint8Array.from(out);
}
function al_idx(i: any): number { // integer index (BigInt) -> JS Number for array/string access; a float index is an error as in Alien
  if (typeof i !== "bigint") throw new TypeError("index must be an integer");
  return Number(i);
}
function al_at(v: any, i: any): any { // at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
  if (v === null) return null;
  const b = typeof v === "string" ? al_bytes(v) : v; // strings are byte strings (UTF-8)
  const k = i < 0 ? b.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= b.length) throw new Error("Index out of bounds");
  return (b instanceof Uint8Array || b instanceof Int32Array) ? BigInt(b[k]) : b[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
function al_len(v: any): any { // len: nil -> 0n, strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  if (v === null) return 0n;
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
function al_sub(s: any, i: any, j: any): any { // sub: byte-string slice. APPROXIMATE: a cut inside a multi-byte character decodes to U+FFFD (JS strings cannot hold raw bytes)
  if (typeof s !== "string") return s.slice(al_idx(i), al_idx(j));
  return new TextDecoder().decode(al_bytes(s).slice(al_idx(i), al_idx(j)));
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Key-value source whose lookups perform effect !e, bound by each impl. */
/** Alien trait Store: statically monomorphized, zero runtime dispatch. */
// Effects: !e
export interface Store<S = unknown> {
  storeGet(x: S, k: string): string | null;
}

export interface StoreDyn {
  storeGet(k: string): string | null;
}

/** Pure in-memory store. */
export interface MemStore {
  readonly m: ReadonlyMap<string, string>;
}

/** Read-only directory store: key k names the file dir/k. */
export interface FileStore {
  readonly dir: string;
}

export function storeMemstoreStoreGet(x: MemStore, k: string): string | null {
  return (memstoreM(x).get(k) ?? null);
}

/** Alien impl (Store memstore) */
const Store_memstore: Store<MemStore> = { storeGet: storeMemstoreStoreGet };

/** Drops one trailing newline, so a one-line file reads as its bare value. */
// local
function chomp(s: string): string {
  if (((al_len(s) > 0n) && (al_at(s, al_wrap((al_len(s) - 1n))) === 10n))) {
    return al_sub(s, 0n, al_wrap((al_len(s) - 1n)));
  } else {
    return s;
  }
}

/** @caps !fs-ro */
export function storeFilestoreStoreGet(x: FileStore, k: string): string | null {
  const path = (filestoreDir(x) + "/" + k);
  if (al_truthy(sysStat(path))) {
    return chomp(readFile(path));
  } else {
    return null;
  }
}

/** Alien impl (Store filestore) */
const Store_filestore: Store<FileStore> = { storeGet: storeFilestoreStoreGet };

// Alien resolves this trait method statically; this view forwards to the impls.
export function storeGet(x: any, k: any): any {
  if ((x !== null && typeof x === "object" && !Array.isArray(x) && "m" in x && Object.keys(x).length === 1)) {
    return storeMemstoreStoreGet(x, k);
  }
  return storeFilestoreStoreGet(x, k);
}

/** Effect-polymorphic lookup with a default: pure for MemStore, !fs-ro for FileStore. */
/** @caps !e */
export function fetchOr<A extends Store>(st: A, k: string, d: string): string {
  const v = storeGet(st, k);
  if (al_truthy(v)) {
    return v;
  } else {
    return d;
  }
}

/** First store in a (dyn (Store !fs-ro)) chain holding k, or d; each call is charged !fs-ro. */
// local
/** @caps !fs-ro */
function dynFetch(xs: readonly StoreDyn[], k: string, d: string): string {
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
/** @caps !fs-ro */
export function main(): readonly string[] {
  const mem: MemStore = makeMemstore(new Map<any, any>([["ostype", "mem-first"], ["lang", "alien"]]));
  const disk: FileStore = makeFilestore("/proc/sys/kernel");
  const chain: readonly StoreDyn[] = [
    ((__d: FileStore): StoreDyn => ({ storeGet: (k: string) => Store_filestore.storeGet(__d, k) }))(disk),
    ((__d: MemStore): StoreDyn => ({ storeGet: (k: string) => Store_memstore.storeGet(__d, k) }))(mem)
  ];
  return [
    ("mem=" + fetchOr(mem, "lang", "?")),
    ("disk=" + fetchOr(disk, "ostype", "?") + "/" + fetchOr(disk, "no-such-key", "-")),
    ("chain=" + dynFetch(chain, "ostype", "-") + "/" + dynFetch(chain, "lang", "-") + "/" + dynFetch(chain, "zz", "-"))
  ];
}

