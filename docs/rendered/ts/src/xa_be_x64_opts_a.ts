// [Alien pure view (ts) | 163 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
function mapPut(m: any, k: any, v: any): any { const out = new Map(m); out.set(k, v); return out; }
function mapDel(m: any, k: any): any { const out = new Map(m); out.delete(k); return out; }
function cons<A, B>(a: A, b: B): [A, B] { return [a, b]; }
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
const al_or = (a: any, b: any) => (al_truthy(a) ? a : b()); // Alien `or`: first non-nil operand
const al_eq = (a: any, b: any): any => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
function al_equal(a: any, b: any): any { // equal: structural (NaN != NaN even in shared containers); returns true or null
  if (a === null || typeof a !== "object") return a === b ? true : null;
  if (b === null || typeof b !== "object") return null;
  if (Array.isArray(a) !== Array.isArray(b)) return null;
  if (a instanceof Map && b instanceof Map) return (a.size === b.size && [...a].every(([k, v]) => b.has(k) && al_equal(k, k) === true && al_equal(v, b.get(k)) === true)) ? true : null;
  if (a.constructor !== b.constructor) return null;
  const ka = Object.keys(a), kb = Object.keys(b);
  return (ka.length === kb.length && ka.every((k) => Object.prototype.hasOwnProperty.call(b, k) && al_equal(a[k], b[k]) === true)) ? true : null;
}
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
function al_vec_ref(v: any, i: any): any { // negative i counts from the end; out of range is an error
  const k = i < 0 ? v.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= v.length) throw new Error("Index out of bounds");
  return (v instanceof Uint8Array || v instanceof Int32Array) ? BigInt(v[k]) : v[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Map a known fixed call arity `k` (0..5) to the SysV GPR argument mask plus `r10`, `rsp`, `rbp`, `r12`, `r13`. */
export function xaBeX64LvArityUseMask(k: unknown): unknown {
  switch (k) {
    case 0n:
    {
      return 13360n;
    }
    case 1n:
    {
      return 13488n;
    }
    case 2n:
    {
      return 13552n;
    }
    case 3n:
    {
      return 13556n;
    }
    case 4n:
    {
      return 13558n;
    }
    case 5n:
    {
      return 13814n;
    }
    default:
    {
      return 14326n;
    }
  }
}

/** Return the exact conservative GPR use mask read by a direct call to `tgt` (using `call-arity-m` and known RT ABIs). */
export function xaBeX64LvCallUseMask(tgt: unknown, callArityM: unknown): unknown {
  const arity = ((callArityM === null) ? null : (callArityM.get(tgt) ?? null));
  if ((al_equal(tgt, "rt_tail_guard_chk") || al_equal(tgt, "rt_tail_guard"))) {
    return 65535n;
  } else if ((!(arity === null))) {
    return xaBeX64LvArityUseMask(arity);
  } else if ((stringp(tgt) && (al_len(tgt) >= 4n) && al_truthy(stringEqAt(tgt, 0n, "rt_")))) {
    if ((al_equal(tgt, "rt_prim_oob") ||
      al_equal(tgt, "rt_prim_oob_val") ||
      al_equal(tgt, "rt_gc_oom") ||
      al_equal(tgt, "rt_sandbox_fuel_err") ||
      al_equal(tgt, "rt_sb_stack_err") ||
      al_equal(tgt, "rt_err_catch_depth"))) {
      return 13360n;
    } else if (al_equal(tgt, "rt_fatal_str")) {
      return 13488n;
    } else if (al_truthy(xaBeX64RtVariadicP(tgt))) {
      return 13552n;
    } else if ((al_equal(tgt, "rt_err_type") ||
      al_equal(tgt, "rt_err_pair") ||
      al_equal(tgt, "rt_err_not_num") ||
      al_equal(tgt, "rt_err_i64_val") ||
      al_equal(tgt, "rt_err_arity") ||
      al_equal(tgt, "rt_err_i64raw_ovf") ||
      al_equal(tgt, "rt_err_not_str") ||
      al_equal(tgt, "rt_err_not_vec") ||
      al_equal(tgt, "rt_err_not_map") ||
      al_equal(tgt, "rt_err_not_slice") ||
      al_equal(tgt, "rt_err_notfn") ||
      al_equal(tgt, "rt_err_expects"))) {
      return 13552n;
    } else {
      const rk = xaBeX64RtFixedArity1(tgt);
      if ((rk >= 0n)) {
        return xaBeX64LvArityUseMask(rk);
      } else {
        return 14326n;
      }
    }
  } else if ((stringp(tgt) && (al_len(tgt) >= 4n) && al_truthy(stringEqAt(tgt, 0n, "xfn_")))) {
    return 14326n;
  } else {
    return 14327n;
  }
}

/** A lane of -1 was never written. Some cold-call root checks distinguish an absent lane from an explicit zero. */
export function xaBeX64LvGet(liveIn: unknown, bid: unknown): unknown {
  const v = al_vec_ref(liveIn, bid);
  if ((v < 0n)) {
    return null;
  } else {
    return v;
  }
}

/**
 * Compute the 17-bit liveness mask (bits 0..15 = GPRs, bit 16 = RFLAGS) immediately BEFORE `ins` given `live` after.
 * Conservatively over-approximates reads and under-approximates defs for every x86-64 IR opcode 0..176. A call also
 * reads the GC root registers rbx/r14/r15 (49160): a callee saves them into GC-scanned slots, so the nil scrub of a
 * dead arena pointer before `rt_arena_exit` (xa-be-x64-emit-arena-exit) must never be deleted as a dead def.
 */
export function xaBeX64LvStep(ins: unknown, live: unknown, lblToBid: unknown, liveInM: unknown, callArityM: unknown, retMask: unknown): unknown {
  const op = head(ins);
  switch (op) {
    case 0n:
    case 51n:
    case 191n:
    case 75n:
    case 186n:
    {
      return live;
    }
    case 5n:
    case 6n:
    {
      const tgt = nth(2n, ins);
      const tbid = (lblToBid.get(tgt) ?? null);
      const tRaw = ((tbid === null) ? null : xaBeX64LvGet(liveInM, tbid));
      const tIn = ((!(tbid === null)) ? ((tRaw === null) ? 0n : tRaw) : (al_equal(tgt, "rt_sb_stack_err") ? 13360n : 65535n));
      return (live | (65536n | tIn));
    }
    case 7n:
    case 8n:
    {
      const tgt = head(tail(ins));
      const tbid = (lblToBid.get(tgt) ?? null);
      if ((!(tbid === null))) {
        const tr = xaBeX64LvGet(liveInM, tbid);
        if ((tr === null)) {
          return 0n;
        } else {
          return tr;
        }
      } else {
        return ((retMask & 49160n) | xaBeX64LvCallUseMask(tgt, callArityM));
      }
    }
    case 21n:
    {
      return retMask;
    }
    case 60n:
    {
      return 65535n;
    }
    case 9n:
    {
      const tgt = head(tail(ins));
      if (al_equal(tgt, "rt_tail_guard_chk")) {
        return 65535n;
      } else {
        return ((live & 61496n) | (49160n | xaBeX64LvCallUseMask(tgt, callArityM)));
      }
    }
    case 59n:
    {
      return ((live & 61496n) | (63486n | al_wrap((1n << (head(tail(ins)) & 63n)))));
    }
    case 1n:
    {
      return ((live & (131071n ^ al_wrap((1n << (head(tail(ins)) & 63n))))) | al_wrap((1n << (nth(2n, ins) & 63n))));
    }
    case 2n:
    case 14n:
    case 38n:
    case 135n:
    case 143n:
    case 245n:
    {
      return ((live & (131071n ^ al_wrap((1n << (head(tail(ins)) & 63n))))) | al_wrap((1n << (nth(2n, ins) & 63n))));
    }
    case 3n:
    case 39n:
    case 136n:
    case 144n:
    {
      return (live | (al_wrap((1n << (head(tail(ins)) & 63n))) | al_wrap((1n << (nth(3n, ins) & 63n)))));
    }
    case 4n:
    case 15n:
    case 16n:
    case 70n:
    case 80n:
    case 84n:
    case 93n:
    case 132n:
    {
      return (live & (131071n ^ al_wrap((1n << (head(tail(ins)) & 63n)))));
    }
    case 10n:
    case 13n:
    {
      return ((live & 65535n) | al_wrap((1n << (head(tail(ins)) & 63n))));
    }
    case 11n:
    case 12n:
    case 31n:
    case 32n:
    case 33n:
    {
      const db = al_wrap((1n << (head(tail(ins)) & 63n)));
      if (al_truthy(xaPeepNopP(ins))) {
        return (live | db);
      } else {
        return ((live & 65535n) | db);
      }
    }
    case 17n:
    case 71n:
    case 79n:
    case 92n:
    {
      return (live | al_wrap((1n << (nth(2n, ins) & 63n))));
    }
    case 18n:
    {
      return (live | (16n | al_wrap((1n << (head(tail(ins)) & 63n)))));
    }
    case 19n:
    {
      return ((live & (131071n ^ al_wrap((1n << (head(tail(ins)) & 63n))))) | 16n);
    }
    case 20n:
    {
      return (live | 16n);
    }
    case 22n:
    case 28n:
    {
      return ((live & 65535n) | (al_wrap((1n << (head(tail(ins)) & 63n))) | al_wrap((1n << (nth(2n, ins) & 63n)))));
    }
    case 23n:
    case 24n:
    case 25n:
    case 26n:
    {
      return ((live & 65535n) | (al_wrap((1n << (head(tail(ins)) & 63n))) | al_wrap((1n << (nth(2n, ins) & 63n)))));
    }
    case 27n:
    case 163n:
    {
      const d = head(tail(ins));
      const s = nth(2n, ins);
      if ((d === s)) {
        return (live & (131071n ^ (65536n | al_wrap((1n << (d & 63n))))));
      } else {
        return ((live & 65535n) | (al_wrap((1n << (d & 63n))) | al_wrap((1n << (s & 63n)))));
      }
    }
    case 29n:
    case 30n:
    {
      return (live | (65536n | (al_wrap((1n << (head(tail(ins)) & 63n))) | al_wrap((1n << (nth(2n, ins) & 63n))))));
    }
    case 34n:
    case 35n:
    case 36n:
    case 61n:
    case 62n:
    case 137n:
    case 183n:
    case 138n:
    case 207n:
    case 141n:
    {
      return (live | al_wrap((1n << (head(tail(ins)) & 63n))));
    }
    case 37n:
    {
      return (live | (al_wrap((1n << (head(tail(ins)) & 63n))) | al_wrap((1n << (nth(2n, ins) & 63n)))));
    }
    case 40n:
    case 42n:
    case 44n:
    case 187n:
    case 120n:
    case 148n:
    case 246n:
    case 247n:
    {
      return ((live & (131071n ^ al_wrap((1n << (head(tail(ins)) & 63n))))) | (al_wrap((1n << (nth(2n, ins) & 63n))) | al_wrap((1n << (nth(3n, ins) & 63n)))));
    }
    case 41n:
    case 43n:
    case 45n:
    case 188n:
    case 190n:
    case 248n:
    {
      return (live | (al_wrap((1n << (head(tail(ins)) & 63n))) | (al_wrap((1n << (nth(2n, ins) & 63n))) | al_wrap((1n << (nth(3n, ins) & 63n))))));
    }
    case 196n:
    case 197n:
    case 210n:
    {
      return (live | (al_wrap((1n << (nth(2n, ins) & 63n))) | al_wrap((1n << (nth(3n, ins) & 63n)))));
    }
    case 211n:
    {
      return (live | (al_wrap((1n << (head(tail(ins)) & 63n))) | al_wrap((1n << (nth(2n, ins) & 63n)))));
    }
    case 52n:
    {
      return ((live & (131071n ^ 4n)) | 1n);
    }
    case 54n:
    case 55n:
    {
      return (live | 194n);
    }
    case 243n:
    case 244n:
    {
      return (live | 131n);
    }
    case 56n:
    case 77n:
    case 78n:
    case 189n:
    case 139n:
    {
      return ((live & (131071n ^ al_wrap((1n << (head(tail(ins)) & 63n))))) | al_wrap((1n << (nth(2n, ins) & 63n))));
    }
    case 57n:
    case 58n:
    case 67n:
    {
      return (live | (2n | al_wrap((1n << (head(tail(ins)) & 63n)))));
    }
    case 63n:
    case 64n:
    {
      return ((live & (131071n ^ 5n)) | (1n | al_wrap((1n << (head(tail(ins)) & 63n)))));
    }
    case 65n:
    case 66n:
    case 238n:
    {
      return (live | (5n | al_wrap((1n << (head(tail(ins)) & 63n)))));
    }
    case 68n:
    {
      return (live & (131071n ^ 5n));
    }
    case 69n:
    {
      return ((live & (131071n ^ (65536n | al_wrap((1n << (head(tail(ins)) & 63n)))))) | al_wrap((1n << (nth(2n, ins) & 63n))));
    }
    case 72n:
    case 73n:
    {
      return (live | (al_wrap((1n << (head(tail(ins)) & 63n))) | al_wrap((1n << (nth(3n, ins) & 63n)))));
    }
    case 74n:
    {
      return ((live & 65535n) | (1n | (al_wrap((1n << (head(tail(ins)) & 63n))) | al_wrap((1n << (nth(3n, ins) & 63n))))));
    }
    case 76n:
    {
      return (live | (65536n | (al_wrap((1n << (nth(2n, ins) & 63n))) | al_wrap((1n << (nth(3n, ins) & 63n))))));
    }
    case 140n:
    {
      return (live | (65536n | al_wrap((1n << (nth(2n, ins) & 63n)))));
    }
    case 142n:
    {
      return (live | al_wrap((1n << (head(tail(ins)) & 63n))));
    }
    case 145n:
    {
      return ((live & (131071n ^ al_wrap((1n << (nth(2n, ins) & 63n))))) | al_wrap((1n << (nth(3n, ins) & 63n))));
    }
    case 150n:
    {
      return live;
    }
    case 91n:
    {
      return (live & 65535n);
    }
    case 81n:
    case 95n:
    case 97n:
    case 106n:
    case 111n:
    case 114n:
    case 121n:
    case 126n:
    case 127n:
    case 134n:
    case 171n:
    {
      return (live | al_wrap((1n << (nth(2n, ins) & 63n))));
    }
    case 96n:
    case 98n:
    case 107n:
    case 115n:
    case 122n:
    case 128n:
    case 151n:
    {
      return (live | al_wrap((1n << (head(tail(ins)) & 63n))));
    }
    case 82n:
    case 83n:
    case 85n:
    case 86n:
    case 87n:
    case 88n:
    case 89n:
    case 90n:
    case 94n:
    case 99n:
    case 100n:
    case 101n:
    case 102n:
    case 105n:
    case 108n:
    case 109n:
    case 110n:
    case 112n:
    case 113n:
    case 116n:
    case 117n:
    case 118n:
    case 119n:
    case 123n:
    case 124n:
    case 125n:
    case 129n:
    case 130n:
    case 131n:
    case 133n:
    case 152n:
    case 153n:
    case 154n:
    case 155n:
    case 156n:
    case 157n:
    case 158n:
    case 159n:
    case 160n:
    case 161n:
    case 162n:
    case 164n:
    case 165n:
    case 166n:
    case 167n:
    case 168n:
    case 169n:
    case 170n:
    case 172n:
    case 173n:
    case 174n:
    case 175n:
    case 176n:
    case 179n:
    case 180n:
    case 181n:
    case 184n:
    case 185n:
    case 192n:
    case 193n:
    case 194n:
    case 195n:
    case 198n:
    case 199n:
    case 200n:
    case 201n:
    case 202n:
    case 203n:
    case 204n:
    case 205n:
    case 206n:
    case 208n:
    case 209n:
    case 212n:
    case 213n:
    case 214n:
    case 215n:
    case 216n:
    case 217n:
    case 218n:
    case 219n:
    case 220n:
    case 221n:
    case 222n:
    case 223n:
    case 224n:
    case 225n:
    case 226n:
    {
      return live;
    }
    default:
    {
      return 131071n;
    }
  }
}

/**
 * Summarize reversed straight-line IR (calls read the GC roots just as in `lv-step`).
 * Return packed `(use | kill << 17)`, or pair it with the unconsumed tail at the first conditional branch.
 */
export function xaBeX64LvBodyUd(revBody: unknown, u: unknown, k: unknown, callArityM: unknown): unknown {
  if ((revBody === null)) {
    return (u | al_wrap((k << 17n)));
  } else {
    const ins = head(revBody);
    const op = head(ins);
    const rem = tail(revBody);
    switch (op) {
      case 5n:
      case 6n:
      {
        return cons((u | al_wrap((k << 17n))), revBody);
      }
      case 0n:
      case 51n:
      case 191n:
      case 75n:
      case 186n:
      case 150n:
      case 82n:
      case 83n:
      case 85n:
      case 86n:
      case 87n:
      case 88n:
      case 89n:
      case 90n:
      case 94n:
      case 99n:
      case 100n:
      case 101n:
      case 102n:
      case 105n:
      case 108n:
      case 109n:
      case 110n:
      case 112n:
      case 113n:
      case 116n:
      case 117n:
      case 118n:
      case 119n:
      case 123n:
      case 124n:
      case 125n:
      case 129n:
      case 130n:
      case 131n:
      case 133n:
      case 152n:
      case 153n:
      case 154n:
      case 155n:
      case 156n:
      case 157n:
      case 158n:
      case 159n:
      case 160n:
      case 161n:
      case 162n:
      case 164n:
      case 165n:
      case 166n:
      case 167n:
      case 168n:
      case 169n:
      case 170n:
      case 172n:
      case 173n:
      case 174n:
      case 175n:
      case 176n:
      case 179n:
      case 180n:
      case 181n:
      case 184n:
      case 185n:
      case 192n:
      case 193n:
      case 194n:
      case 195n:
      case 198n:
      case 199n:
      case 200n:
      case 201n:
      case 202n:
      case 203n:
      case 204n:
      case 205n:
      case 206n:
      case 208n:
      case 209n:
      case 212n:
      case 213n:
      case 214n:
      case 215n:
      case 216n:
      case 217n:
      case 218n:
      case 219n:
      case 220n:
      case 221n:
      case 222n:
      case 223n:
      case 224n:
      case 225n:
      case 226n:
      {
        return xaBeX64LvBodyUd(rem, u, k, callArityM);
      }
      case 9n:
      {
        const tgt = head(tail(ins));
        if (al_equal(tgt, "rt_tail_guard_chk")) {
          return xaBeX64LvBodyUd(rem, 65535n, (k | 65536n), callArityM);
        } else {
          return xaBeX64LvBodyUd(rem, ((u & 61496n) | (49160n | xaBeX64LvCallUseMask(tgt, callArityM))), (k | 69575n), callArityM);
        }
      }
      case 59n:
      {
        return xaBeX64LvBodyUd(rem, ((u & 61496n) | (63486n | al_wrap((1n << (head(tail(ins)) & 63n))))), (k | 69575n), callArityM);
      }
      case 1n:
      case 2n:
      case 14n:
      case 38n:
      case 56n:
      case 77n:
      case 78n:
      case 189n:
      case 135n:
      case 139n:
      case 143n:
      case 245n:
      {
        const db = al_wrap((1n << (head(tail(ins)) & 63n)));
        return xaBeX64LvBodyUd(rem, ((u & (131071n ^ db)) | al_wrap((1n << (nth(2n, ins) & 63n)))), (k | db), callArityM);
      }
      case 3n:
      case 39n:
      case 136n:
      case 144n:
      case 72n:
      case 73n:
      {
        return xaBeX64LvBodyUd(rem, (u | (al_wrap((1n << (head(tail(ins)) & 63n))) | al_wrap((1n << (nth(3n, ins) & 63n))))), k, callArityM);
      }
      case 4n:
      case 15n:
      case 16n:
      case 70n:
      case 80n:
      case 84n:
      case 93n:
      case 132n:
      {
        const db = al_wrap((1n << (head(tail(ins)) & 63n)));
        return xaBeX64LvBodyUd(rem, (u & (131071n ^ db)), (k | db), callArityM);
      }
      case 10n:
      case 13n:
      {
        return xaBeX64LvBodyUd(rem, ((u & 65535n) | al_wrap((1n << (head(tail(ins)) & 63n)))), (k | 65536n), callArityM);
      }
      case 11n:
      case 12n:
      case 31n:
      case 32n:
      case 33n:
      {
        const db = al_wrap((1n << (head(tail(ins)) & 63n)));
        if (al_truthy(xaPeepNopP(ins))) {
          return xaBeX64LvBodyUd(rem, (u | db), k, callArityM);
        } else {
          return xaBeX64LvBodyUd(rem, ((u & 65535n) | db), (k | 65536n), callArityM);
        }
      }
      case 17n:
      case 71n:
      case 79n:
      case 92n:
      {
        return xaBeX64LvBodyUd(rem, (u | al_wrap((1n << (nth(2n, ins) & 63n)))), k, callArityM);
      }
      case 18n:
      {
        return xaBeX64LvBodyUd(rem, (u | (16n | al_wrap((1n << (head(tail(ins)) & 63n))))), k, callArityM);
      }
      case 19n:
      {
        const db = al_wrap((1n << (head(tail(ins)) & 63n)));
        return xaBeX64LvBodyUd(rem, ((u & (131071n ^ db)) | 16n), (k | db), callArityM);
      }
      case 20n:
      {
        return xaBeX64LvBodyUd(rem, (u | 16n), k, callArityM);
      }
      case 22n:
      case 23n:
      case 24n:
      case 25n:
      case 26n:
      case 28n:
      {
        return xaBeX64LvBodyUd(rem, ((u & 65535n) | (al_wrap((1n << (head(tail(ins)) & 63n))) | al_wrap((1n << (nth(2n, ins) & 63n))))), (k | 65536n), callArityM);
      }
      case 27n:
      case 163n:
      {
        const d = head(tail(ins));
        const s = nth(2n, ins);
        if ((d === s)) {
          const db = (65536n | al_wrap((1n << (d & 63n))));
          return xaBeX64LvBodyUd(rem, (u & (131071n ^ db)), (k | db), callArityM);
        } else {
          return xaBeX64LvBodyUd(rem, ((u & 65535n) | (al_wrap((1n << (d & 63n))) | al_wrap((1n << (s & 63n))))), (k | 65536n), callArityM);
        }
      }
      case 29n:
      case 30n:
      {
        return xaBeX64LvBodyUd(rem, (u | (65536n | (al_wrap((1n << (head(tail(ins)) & 63n))) | al_wrap((1n << (nth(2n, ins) & 63n)))))), k, callArityM);
      }
      case 34n:
      case 35n:
      case 36n:
      case 61n:
      case 62n:
      case 137n:
      case 183n:
      case 138n:
      case 207n:
      {
        return xaBeX64LvBodyUd(rem, (u | al_wrap((1n << (head(tail(ins)) & 63n)))), k, callArityM);
      }
      case 141n:
      {
        const d = head(tail(ins));
        if ((pairp(rem) && (head(head(rem)) === 140n) && (nth(2n, head(rem)) === d))) {
          const db = al_wrap((1n << (d & 63n)));
          return xaBeX64LvBodyUd(tail(rem), ((u & (131071n ^ db)) | 65536n), (k | db), callArityM);
        } else {
          return xaBeX64LvBodyUd(rem, (u | al_wrap((1n << (d & 63n)))), k, callArityM);
        }
      }
      case 142n:
      case 96n:
      case 98n:
      case 107n:
      case 115n:
      case 122n:
      case 128n:
      case 151n:
      {
        return xaBeX64LvBodyUd(rem, (u | al_wrap((1n << (head(tail(ins)) & 63n)))), k, callArityM);
      }
      case 37n:
      {
        return xaBeX64LvBodyUd(rem, (u | (al_wrap((1n << (head(tail(ins)) & 63n))) | al_wrap((1n << (nth(2n, ins) & 63n))))), k, callArityM);
      }
      case 40n:
      case 42n:
      case 44n:
      case 187n:
      case 120n:
      case 148n:
      case 246n:
      case 247n:
      {
        const db = al_wrap((1n << (head(tail(ins)) & 63n)));
        return xaBeX64LvBodyUd(rem, ((u & (131071n ^ db)) | (al_wrap((1n << (nth(2n, ins) & 63n))) | al_wrap((1n << (nth(3n, ins) & 63n))))), (k | db), callArityM);
      }
      case 41n:
      case 43n:
      case 45n:
      case 188n:
      case 190n:
      case 248n:
      {
        return xaBeX64LvBodyUd(rem, (u | (al_wrap((1n << (head(tail(ins)) & 63n))) | (al_wrap((1n << (nth(2n, ins) & 63n))) | al_wrap((1n << (nth(3n, ins) & 63n)))))), k, callArityM);
      }
      case 52n:
      {
        return xaBeX64LvBodyUd(rem, ((u & (131071n ^ 4n)) | 1n), (k | 4n), callArityM);
      }
      case 54n:
      case 55n:
      {
        return xaBeX64LvBodyUd(rem, (u | 194n), k, callArityM);
      }
      case 243n:
      case 244n:
      {
        return xaBeX64LvBodyUd(rem, (u | 131n), k, callArityM);
      }
      case 57n:
      case 58n:
      case 67n:
      {
        return xaBeX64LvBodyUd(rem, (u | (2n | al_wrap((1n << (head(tail(ins)) & 63n))))), k, callArityM);
      }
      case 63n:
      case 64n:
      {
        return xaBeX64LvBodyUd(rem, ((u & (131071n ^ 5n)) | (1n | al_wrap((1n << (head(tail(ins)) & 63n))))), (k | 5n), callArityM);
      }
      case 65n:
      case 66n:
      case 238n:
      {
        return xaBeX64LvBodyUd(rem, (u | (5n | al_wrap((1n << (head(tail(ins)) & 63n))))), k, callArityM);
      }
      case 68n:
      {
        return xaBeX64LvBodyUd(rem, (u & (131071n ^ 5n)), (k | 5n), callArityM);
      }
      case 69n:
      {
        const db = (65536n | al_wrap((1n << (head(tail(ins)) & 63n))));
        return xaBeX64LvBodyUd(rem, ((u & (131071n ^ db)) | al_wrap((1n << (nth(2n, ins) & 63n)))), (k | db), callArityM);
      }
      case 74n:
      {
        return xaBeX64LvBodyUd(rem, ((u & 65535n) | (1n | (al_wrap((1n << (head(tail(ins)) & 63n))) | al_wrap((1n << (nth(3n, ins) & 63n)))))), (k | 65536n), callArityM);
      }
      case 76n:
      {
        return xaBeX64LvBodyUd(rem, (u | (65536n | (al_wrap((1n << (nth(2n, ins) & 63n))) | al_wrap((1n << (nth(3n, ins) & 63n)))))), k, callArityM);
      }
      case 140n:
      {
        return xaBeX64LvBodyUd(rem, (u | (65536n | al_wrap((1n << (nth(2n, ins) & 63n))))), k, callArityM);
      }
      case 145n:
      {
        const db = al_wrap((1n << (nth(2n, ins) & 63n)));
        return xaBeX64LvBodyUd(rem, ((u & (131071n ^ db)) | al_wrap((1n << (nth(3n, ins) & 63n)))), (k | db), callArityM);
      }
      case 91n:
      {
        return xaBeX64LvBodyUd(rem, (u & 65535n), (k | 65536n), callArityM);
      }
      case 81n:
      case 95n:
      case 97n:
      case 106n:
      case 111n:
      case 114n:
      case 121n:
      case 126n:
      case 127n:
      case 134n:
      case 171n:
      {
        return xaBeX64LvBodyUd(rem, (u | al_wrap((1n << (nth(2n, ins) & 63n)))), k, callArityM);
      }
      case 196n:
      case 197n:
      case 210n:
      {
        return xaBeX64LvBodyUd(rem, (u | (al_wrap((1n << (nth(2n, ins) & 63n))) | al_wrap((1n << (nth(3n, ins) & 63n))))), k, callArityM);
      }
      case 211n:
      {
        return xaBeX64LvBodyUd(rem, (u | (al_wrap((1n << (head(tail(ins)) & 63n))) | al_wrap((1n << (nth(2n, ins) & 63n))))), k, callArityM);
      }
      default:
      {
        return xaBeX64LvBodyUd(rem, 131071n, k, callArityM);
      }
    }
  }
}

/**
 * Split a flat x86-64 IR list into basic blocks at labels and unconditional terminators (keeping mid-block jccs
 * inside their block to keep block counts small), dropping unreferenced local labels inline (preserving `cold-first`),
 * tracking per-block `has-jcc-p` and whole-function `mv-ret-p` in a single pass.
 */
/** @unique lblMap: !map */
export function xaBeX64LvSplit(xs: unknown, refM: unknown, coldFirst: unknown, bid: unknown, curLbls: unknown, curRev: unknown, curJcc: unknown, mvP: unknown, blksAcc: unknown, lblMap: ReadonlyMap<unknown, unknown>): unknown {
  if ((xs === null)) {
    const bFinal = (
      ((curLbls === null) && (curRev === null))
        ? blksAcc
        : cons([bid, reverse(curLbls), curRev, null, curJcc], blksAcc)
    );
    return [reverse(bFinal), lblMap, mvP];
  } else {
    const ins = head(xs);
    const op = head(ins);
    if ((op === 0n)) {
      const lbl = nth(1n, ins);
      if (((!(refM === null)) &&
        al_truthy(xaBeX64PeepLocalLblP(lbl)) &&
        (!refM.has(lbl)) &&
        (!(al_equal(ins, coldFirst))))) {
        return xaBeX64LvSplit(tail(xs), refM, coldFirst, bid, curLbls, curRev, curJcc, mvP, blksAcc, lblMap);
      } else if ((curRev === null)) {
        return xaBeX64LvSplit(tail(xs), refM, coldFirst, bid, cons(ins, curLbls), null, null, mvP, blksAcc, mapPut(lblMap, lbl, bid));
      } else {
        const nbid = al_wrap((bid + 1n));
        return xaBeX64LvSplit(tail(xs), refM, coldFirst, nbid, [ins], null, null, mvP, cons([bid, reverse(curLbls), curRev, true, curJcc], blksAcc), mapPut(lblMap, lbl, nbid));
      }
    } else if (((op === 7n) || (op === 8n) || (op === 21n) || (op === 60n))) {
      const nbid = al_wrap((bid + 1n));
      return xaBeX64LvSplit(tail(xs), refM, coldFirst, nbid, null, null, null, mvP, cons([bid, reverse(curLbls), cons(ins, curRev), null, curJcc], blksAcc), lblMap);
    } else if (((op === 5n) || (op === 6n))) {
      return xaBeX64LvSplit(tail(xs), refM, coldFirst, bid, curLbls, cons(ins, curRev), true, mvP, blksAcc, lblMap);
    } else {
      const mv1 = (
        al_truthy(mvP)
          ? mvP
          : (
            (
              al_bool((op === 71n)) &&
              (al_bool((nth(1n, ins) === 216n)) || al_bool((nth(1n, ins) === 224n)))
            ) ||
            (al_bool((op === 70n)) && al_bool((nth(2n, ins) === 224n)))
          )
      );
      return xaBeX64LvSplit(tail(xs), refM, coldFirst, bid, curLbls, cons(ins, curRev), curJcc, mv1, blksAcc, lblMap);
    }
  }
}

/**
 * Pre-resolve each mid-block conditional branch and summarize the straight-line segment after it.
 * The segments are consumed backwards, in the same order as the original instruction transfers.
 */
// local
function xaBeX64LvJccSegments(revBody: unknown, lblToBid: unknown, callArityM: unknown, acc: unknown): unknown {
  const uk = xaBeX64LvBodyUd(revBody, 0n, 0n, callArityM);
  if ((!pairp(uk))) {
    return cons(uk, reverse(acc));
  } else {
    const rest = tail(uk);
    const tgt = nth(2n, head(rest));
    const bid = (lblToBid.get(tgt) ?? null);
    const edge = ((bid === null) ? (al_equal(tgt, "rt_sb_stack_err") ? -13361n : -65536n) : bid);
    return xaBeX64LvJccSegments(tail(rest), lblToBid, callArityM, cons(cons(head(uk), edge), acc));
  }
}

/** Prepare the terminal transfer and the ordered straight-line summaries of a block with internal branches. */
// local
function xaBeX64LvPrepJcc(revInsts: unknown, lblToBid: unknown, callArityM: unknown, retMask: unknown): unknown {
  const ins = head(revInsts);
  const op = head(ins);
  switch (op) {
    case 7n:
    case 8n:
    {
      const tgt = head(tail(ins));
      const bid = (lblToBid.get(tgt) ?? null);
      const segs = xaBeX64LvJccSegments(tail(revInsts), lblToBid, callArityM, null);
      if ((bid === null)) {
        return [head(segs), 3n, ((retMask & 49160n) | xaBeX64LvCallUseMask(tgt, callArityM)), tail(segs)];
      } else {
        return [head(segs), 2n, bid, tail(segs)];
      }
    }
    case 21n:
    case 60n:
    {
      const segs = xaBeX64LvJccSegments(tail(revInsts), lblToBid, callArityM, null);
      return [head(segs), 3n, ((op === 21n) ? retMask : 65535n), tail(segs)];
    }
    default:
    {
      const segs = xaBeX64LvJccSegments(revInsts, lblToBid, callArityM, null);
      return [head(segs), 0n, 0n, tail(segs)];
    }
  }
}

/** Precompute body and terminal transfers once so the sweeps visit only blocks and conditional edges. */
export function xaBeX64LvPrepBlks(blksList: unknown, lblToBid: unknown, callArityM: unknown, retMask: unknown, acc: unknown): unknown {
  if ((blksList === null)) {
    return xaAirListToVec(reverse(acc));
  } else {
    const b = head(blksList);
    const revInsts = al_vec_ref(b, 2n);
    const ftP = al_vec_ref(b, 3n);
    const hasJcc = al_vec_ref(b, 4n);
    if (al_truthy(hasJcc)) {
      const summary = xaBeX64LvPrepJcc(revInsts, lblToBid, callArityM, retMask);
      const uk = head(summary);
      return xaBeX64LvPrepBlks(tail(blksList), lblToBid, callArityM, retMask, cons(
        [
          al_vec_ref(b, 0n),
          al_vec_ref(b, 1n),
          revInsts,
          ftP,
          (uk & 131071n),
          (uk >> 17n),
          4n,
          tail(summary)
        ],
        acc
      ));
    } else {
      const lastIns = (pairp(revInsts) ? head(revInsts) : null);
      const lop = ((lastIns === null) ? -1n : head(lastIns));
      if (((lop === 7n) || (lop === 8n))) {
        const tgt = nth(1n, lastIns);
        const tbid = (lblToBid.get(tgt) ?? null);
        const uk = xaBeX64LvBodyUd(tail(revInsts), 0n, 0n, callArityM);
        if ((!(tbid === null))) {
          return xaBeX64LvPrepBlks(tail(blksList), lblToBid, callArityM, retMask, cons(
            [al_vec_ref(b, 0n), al_vec_ref(b, 1n), revInsts, null, (uk & 131071n), (uk >> 17n), 2n, tbid],
            acc
          ));
        } else {
          return xaBeX64LvPrepBlks(tail(blksList), lblToBid, callArityM, retMask, cons(
            [
              al_vec_ref(b, 0n),
              al_vec_ref(b, 1n),
              revInsts,
              null,
              (uk & 131071n),
              (uk >> 17n),
              3n,
              ((retMask & 49160n) | xaBeX64LvCallUseMask(tgt, callArityM))
            ],
            acc
          ));
        }
      } else if ((lop === 21n)) {
        const uk = xaBeX64LvBodyUd(tail(revInsts), 0n, 0n, callArityM);
        return xaBeX64LvPrepBlks(tail(blksList), lblToBid, callArityM, retMask, cons(
          [al_vec_ref(b, 0n), al_vec_ref(b, 1n), revInsts, null, (uk & 131071n), (uk >> 17n), 3n, retMask],
          acc
        ));
      } else if ((lop === 60n)) {
        const uk = xaBeX64LvBodyUd(tail(revInsts), 0n, 0n, callArityM);
        return xaBeX64LvPrepBlks(tail(blksList), lblToBid, callArityM, retMask, cons(
          [al_vec_ref(b, 0n), al_vec_ref(b, 1n), revInsts, null, (uk & 131071n), (uk >> 17n), 3n, 65535n],
          acc
        ));
      } else {
        const uk = xaBeX64LvBodyUd(revInsts, 0n, 0n, callArityM);
        return xaBeX64LvPrepBlks(tail(blksList), lblToBid, callArityM, retMask, cons(
          [al_vec_ref(b, 0n), al_vec_ref(b, 1n), revInsts, ftP, (uk & 131071n), (uk >> 17n), 0n, 0n],
          acc
        ));
      }
    }
  }
}

/** Apply the precomputed straight-line transfer after the terminator or the last internal edge. */
// local
function xaBeX64LvBlockIn(blk: unknown, tailIn: unknown): unknown {
  return (al_vec_ref(blk, 4n) | (tailIn & (131071n ^ al_vec_ref(blk, 5n))));
}

/** Apply each cached conditional edge, threading ownership back to the descending block sweep. */
// local
/** @unique liveIn: !i64-vec */
function xaBeX64LvSweepJcc(blks: unknown, i: unknown, nb: unknown, liveIn: bigint[], iter: unknown, chg: unknown, segs: unknown, live: unknown): unknown {
  if ((segs === null)) {
    const old = al_vec_ref(liveIn, i);
    const newIn = xaBeX64LvBlockIn(al_vec_ref(blks, i), live);
    if ((newIn === ((old < 0n) ? 0n : old))) {
      return xaBeX64LvSweep(blks, al_wrap((i - 1n)), nb, liveIn, iter, chg);
    } else {
      return xaBeX64LvSweep(blks, al_wrap((i - 1n)), nb, i64VecSet(liveIn, i, newIn), iter, true);
    }
  } else {
    const seg = head(segs);
    const uk = head(seg);
    const edge = tail(seg);
    const edgeIn = ((edge < 0n) ? al_wrap((-1n - edge)) : al_vec_ref(liveIn, edge));
    const v = ((uk & 131071n) | (live & (131071n ^ (uk >> 17n))));
    return xaBeX64LvSweepJcc(blks, i, nb, liveIn, iter, chg, tail(segs), (65536n | (v | ((edgeIn < 0n) ? 0n : edgeIn))));
  }
}

/** Sweep backwards using dense live-in masks. Keep the original update order and 24-sweep fail-closed bound. */
// local
/** @unique liveIn: !i64-vec */
function xaBeX64LvSweep(blks: unknown, i: unknown, nb: unknown, liveIn: bigint[], iter: unknown, chg: unknown): unknown {
  if ((i < 0n)) {
    if ((!al_truthy(chg))) {
      return liveIn;
    } else if ((iter >= 23n)) {
      return null;
    } else {
      return xaBeX64LvSweep(blks, al_wrap((nb - 1n)), nb, liveIn, al_wrap((iter + 1n)), null);
    }
  } else {
    const blk = al_vec_ref(blks, i);
    const tk0 = al_vec_ref(blk, 6n);
    const ta0 = al_vec_ref(blk, 7n);
    const mixedP = al_bool((tk0 === 4n));
    const tk = (al_truthy(mixedP) ? head(ta0) : tk0);
    const ta = (al_truthy(mixedP) ? nth(1n, ta0) : ta0);
    const next = al_wrap((i + 1n));
    const raw = (() => {
      switch (tk) {
        case 0n:
        {
          if ((al_truthy(al_vec_ref(blk, 3n)) && (next < nb))) {
            return al_vec_ref(liveIn, next);
          } else {
            return 0n;
          }
        }
        case 2n:
        {
          return al_vec_ref(liveIn, ta);
        }
        default:
        {
          return ta;
        }
      }
    })();
    const tailIn = ((raw < 0n) ? 0n : raw);
    if (al_truthy(mixedP)) {
      return xaBeX64LvSweepJcc(blks, i, nb, liveIn, iter, chg, nth(2n, ta0), tailIn);
    } else {
      const old = al_vec_ref(liveIn, i);
      const newIn = xaBeX64LvBlockIn(blk, tailIn);
      if ((newIn === ((old < 0n) ? 0n : old))) {
        return xaBeX64LvSweep(blks, al_wrap((i - 1n)), nb, liveIn, iter, chg);
      } else {
        return xaBeX64LvSweep(blks, al_wrap((i - 1n)), nb, i64VecSet(liveIn, i, newIn), iter, true);
      }
    }
  }
}

/** Solve from an untouched live-in table; retain unwritten lanes for the cold-call root analysis. */
export function xaBeX64LvSolve(blks: unknown, nb: unknown): unknown {
  return xaBeX64LvSweep(blks, al_wrap((nb - 1n)), nb, new Array(al_idx(nb)).fill(-1n), 0n, null);
}

/**
 * Check whether `ins` is a pure single-GPR-defining instruction safe to delete when its destination is dead
 * (respecting stack-only loads for non-faulting safety and requiring flags dead for flag-setting ops).
 */
export function xaBeX64LvDeadDefP(ins: unknown, live: unknown): unknown {
  const op = head(ins);
  switch (op) {
    case 1n:
    case 4n:
    case 14n:
    case 15n:
    case 16n:
    case 56n:
    case 70n:
    case 141n:
    case 148n:
    {
      const d = nth(1n, ins);
      return (
        al_bool((!(d === 4n))) &&
        (al_bool((!(d === 5n))) && al_bool(((live & al_wrap((1n << (d & 63n)))) === 0n)))
      );
    }
    case 76n:
    case 140n:
    case 145n:
    {
      const d = nth(2n, ins);
      return (
        al_bool((!(d === 4n))) &&
        (al_bool((!(d === 5n))) && al_bool(((live & al_wrap((1n << (d & 63n)))) === 0n)))
      );
    }
    case 2n:
    case 38n:
    case 135n:
    case 143n:
    case 245n:
    {
      const d = nth(1n, ins);
      return (
        al_bool((nth(2n, ins) === 5n)) &&
        (
          al_bool((!(d === 4n))) &&
          (al_bool((!(d === 5n))) && al_bool(((live & al_wrap((1n << (d & 63n)))) === 0n)))
        )
      );
    }
    case 11n:
    case 12n:
    case 23n:
    case 24n:
    case 25n:
    case 26n:
    case 27n:
    case 31n:
    case 32n:
    case 33n:
    case 34n:
    case 35n:
    case 36n:
    case 37n:
    case 61n:
    case 62n:
    case 69n:
    case 77n:
    case 137n:
    case 183n:
    case 138n:
    case 207n:
    case 163n:
    {
      const d = nth(1n, ins);
      return (
        al_bool((!(d === 4n))) &&
        (
          al_bool((!(d === 5n))) &&
          (al_bool(((live & al_wrap((1n << (d & 63n)))) === 0n)) && al_bool(((live & 65536n) === 0n)))
        )
      );
    }
    default:
    {
      return null;
    }
  }
}

/**
 * Retarget a single-def producer instruction's destination GPR from `r` to `dst`, returning the rewritten
 * instruction (or `'drop` if `(1 dst dst)`), or nil when `ins` is not a retargetable producer of `r`.
 */
export function xaBeX64LvRetargetProd(ins: unknown, r: unknown, dst: unknown, flagFreeOnlyP: unknown): unknown {
  const op = head(ins);
  switch (op) {
    case 1n:
    {
      if ((nth(1n, ins) === r)) {
        if ((dst === nth(2n, ins))) {
          return sym("drop");
        } else {
          return [1n, dst, nth(2n, ins)];
        }
      } else {
        return null;
      }
    }
    case 4n:
    case 15n:
    case 16n:
    case 56n:
    case 70n:
    case 80n:
    case 84n:
    case 93n:
    case 132n:
    {
      if ((nth(1n, ins) === r)) {
        return [op, dst, nth(2n, ins)];
      } else {
        return null;
      }
    }
    case 2n:
    case 14n:
    case 38n:
    case 135n:
    case 143n:
    case 245n:
    {
      if ((nth(1n, ins) === r)) {
        return [op, dst, nth(2n, ins), nth(3n, ins)];
      } else {
        return null;
      }
    }
    case 145n:
    {
      if ((nth(2n, ins) === r)) {
        return [145n, nth(1n, ins), dst, nth(3n, ins)];
      } else {
        return null;
      }
    }
    case 148n:
    {
      if ((nth(1n, ins) === r)) {
        return [148n, dst, nth(2n, ins), nth(3n, ins), nth(4n, ins), nth(5n, ins)];
      } else {
        return null;
      }
    }
    case 40n:
    case 42n:
    case 44n:
    case 187n:
    case 120n:
    case 246n:
    case 247n:
    {
      if ((nth(1n, ins) === r)) {
        const t4 = tail(tail(tail(tail(ins))));
        if (pairp(t4)) {
          return [op, dst, nth(2n, ins), nth(3n, ins), head(t4)];
        } else {
          return [op, dst, nth(2n, ins), nth(3n, ins)];
        }
      } else {
        return null;
      }
    }
    case 163n:
    {
      if (((!al_truthy(flagFreeOnlyP)) && (nth(1n, ins) === r) && (nth(2n, ins) === r))) {
        return [163n, dst, dst];
      } else {
        return null;
      }
    }
    case 69n:
    case 78n:
    case 189n:
    case 139n:
    {
      if (((!al_truthy(flagFreeOnlyP)) && (nth(1n, ins) === r))) {
        return [op, dst, nth(2n, ins)];
      } else {
        return null;
      }
    }
    case 77n:
    {
      if (((!al_truthy(flagFreeOnlyP)) && (nth(1n, ins) === r))) {
        return [77n, dst, nth(2n, ins), nth(3n, ins)];
      } else {
        return null;
      }
    }
    default:
    {
      return null;
    }
  }
}

/** Retarget a 2-op read-modify-write ALU instruction on `r` to operate on `dst` (when `dst` is not its rhs). */
export function xaBeX64LvRetargetRmw(ins: unknown, r: unknown, dst: unknown): unknown {
  const op = head(ins);
  switch (op) {
    case 11n:
    case 12n:
    case 31n:
    case 32n:
    case 33n:
    case 34n:
    case 35n:
    case 36n:
    {
      if ((nth(1n, ins) === r)) {
        return [op, dst, nth(2n, ins)];
      } else {
        return null;
      }
    }
    case 61n:
    case 62n:
    {
      if ((nth(1n, ins) === r)) {
        return [op, dst];
      } else {
        return null;
      }
    }
    case 23n:
    case 24n:
    case 25n:
    case 26n:
    case 27n:
    case 37n:
    {
      if (((nth(1n, ins) === r) && (!(nth(2n, ins) === dst)))) {
        return [op, dst, ((nth(2n, ins) === r) ? dst : nth(2n, ins))];
      } else {
        return null;
      }
    }
    default:
    {
      return null;
    }
  }
}

/** Extract the read GPR bitmask of a flag-free producer instruction (for 1-instruction commute hazard check). */
export function xaBeX64LvProdUseMask(ins: unknown): unknown {
  switch (head(ins)) {
    case 1n:
    case 2n:
    case 14n:
    case 38n:
    case 56n:
    case 135n:
    case 143n:
    case 245n:
    {
      return al_wrap((1n << (nth(2n, ins) & 63n)));
    }
    case 145n:
    {
      return al_wrap((1n << (nth(3n, ins) & 63n)));
    }
    case 40n:
    case 42n:
    case 44n:
    case 187n:
    case 120n:
    case 148n:
    case 246n:
    case 247n:
    {
      return (al_wrap((1n << (nth(2n, ins) & 63n))) | al_wrap((1n << (nth(3n, ins) & 63n))));
    }
    default:
    {
      return 0n;
    }
  }
}

/**
 * Fold `(14 r base disp)` into a directly following memory op `ins1` whose base is `r` (when `r` is dead after `ins1`,
 * even when `dst != r`), returning the folded memory op or nil.
 */
export function xaBeX64LvFoldLeaMem(r: unknown, base: unknown, disp: unknown, ins1: unknown): unknown {
  const op1 = head(ins1);
  if ((((op1 === 2n) || (op1 === 38n) || (op1 === 135n) || (op1 === 143n) || (op1 === 245n)) &&
    (nth(2n, ins1) === r))) {
    const sum_2 = (disp + nth(3n, ins1));
    if ((al_truthy(xaBeX64I32Fits(sum_2)) && (!((base === 5n) && (sum_2 < 0n))))) {
      return [op1, nth(1n, ins1), base, sum_2];
    } else {
      return null;
    }
  } else if ((((op1 === 3n) || (op1 === 39n) || (op1 === 136n) || (op1 === 144n)) &&
    (nth(1n, ins1) === r) &&
    (!(nth(3n, ins1) === r)))) {
    const sum_2 = (disp + nth(2n, ins1));
    if ((al_truthy(xaBeX64I32Fits(sum_2)) && (!((base === 5n) && (sum_2 < 0n))))) {
      return [op1, base, sum_2, nth(3n, ins1)];
    } else {
      return null;
    }
  } else if ((((op1 === 40n) ||
      (op1 === 42n) ||
      (op1 === 44n) ||
      (op1 === 187n) ||
      (op1 === 120n) ||
      (op1 === 246n) ||
      (op1 === 247n)) &&
    (nth(2n, ins1) === r) &&
    (!(nth(3n, ins1) === r)) &&
    al_truthy(xaBeX64SibRegsOkP(base, nth(3n, ins1))))) {
    const t4 = tail(tail(tail(tail(ins1))));
    const disp2 = (pairp(t4) ? head(t4) : 0n);
    const sum_2 = (disp + disp2);
    if ((al_truthy(xaBeX64I32Fits(sum_2)) && (!((base === 5n) && (sum_2 < 0n))))) {
      if ((sum_2 === 0n)) {
        return [op1, nth(1n, ins1), base, nth(3n, ins1)];
      } else {
        return [op1, nth(1n, ins1), base, nth(3n, ins1), sum_2];
      }
    } else {
      return null;
    }
  } else if ((((op1 === 41n) || (op1 === 43n) || (op1 === 45n) || (op1 === 188n) || (op1 === 248n)) &&
    (nth(1n, ins1) === r) &&
    (!(nth(2n, ins1) === r)) &&
    (!(nth(3n, ins1) === r)) &&
    al_truthy(xaBeX64SibRegsOkP(base, nth(2n, ins1))))) {
    const t4 = tail(tail(tail(tail(ins1))));
    const disp2 = (pairp(t4) ? head(t4) : 0n);
    const sum_2 = (disp + disp2);
    if ((al_truthy(xaBeX64I32Fits(sum_2)) && (!((base === 5n) && (sum_2 < 0n))))) {
      if ((sum_2 === 0n)) {
        return [op1, base, nth(2n, ins1), nth(3n, ins1)];
      } else {
        return [op1, base, nth(2n, ins1), nth(3n, ins1), sum_2];
      }
    } else {
      return null;
    }
  } else if (((op1 === 148n) &&
    (nth(2n, ins1) === r) &&
    (!(nth(3n, ins1) === r)) &&
    al_truthy(xaBeX64SibRegsOkP(base, nth(3n, ins1))))) {
    const sum_2 = (disp + nth(5n, ins1));
    if ((al_truthy(xaBeX64I32Fits(sum_2)) && (!((base === 5n) && (sum_2 < 0n))))) {
      return [148n, nth(1n, ins1), base, nth(3n, ins1), nth(4n, ins1), sum_2];
    } else {
      return null;
    }
  } else {
    return xaBeX64LvFoldLeaIdx(r, base, disp, ins1);
  }
}

/**
 * True when the value a `lea r, ...` leaves in `r` is dead after memory op `o0` (`l0` = live after `o0`): `r` is not
 * live there, or `o0` is a load or `lea-sib` overwriting `r` after forming its address from it.
 */
export function xaBeX64LvLeaDiesP(r: unknown, o0: unknown, l0: unknown): unknown {
  return (
    ((l0 & al_wrap((1n << (r & 63n)))) === 0n)
      ? true
      : (
        pairp(o0)
          ? (() => {
            switch (head(o0)) {
              case 2n:
              case 38n:
              case 135n:
              case 143n:
              case 245n:
              case 40n:
              case 42n:
              case 44n:
              case 187n:
              case 120n:
              case 148n:
              case 246n:
              case 247n:
              {
                return al_bool((nth(1n, o0) === r));
              }
              default:
              {
                return null;
              }
            }
          })()
          : null
      )
  );
}

/** Index scale (1, 4 or 8) of indexed load or store opcode `op`, or 0 for any other opcode. */
// local
function xaBeX64LvIdxScale(op: unknown): unknown {
  switch (op) {
    case 40n:
    case 41n:
    case 187n:
    case 188n:
    case 246n:
    case 247n:
    case 248n:
    {
      return 1n;
    }
    case 42n:
    case 43n:
    case 120n:
    {
      return 4n;
    }
    case 44n:
    case 45n:
    {
      return 8n;
    }
    default:
    {
      return 0n;
    }
  }
}

/**
 * Fold `(14 r base disp)` into a directly following indexed load, store or `lea-sib` `ins1` that uses `r` only as its
 * index (the caller proves `r` dead after `ins1`): `[b + (base + disp) * sc + d2]` is `[b + base * sc + (d2 + disp * sc)]`
 * in wrapping 64-bit address arithmetic. The new index is never rsp, rbp or r11 and the memory base is never rbp, so no
 * frame-slot access shape changes. Returns the folded instruction or nil.
 */
// local
function xaBeX64LvFoldLeaIdx(r: unknown, base: unknown, disp: unknown, ins1: unknown): unknown {
  const op1 = head(ins1);
  const sc = ((op1 === 148n) ? al_wrap((1n << (nth(4n, ins1) & 63n))) : xaBeX64LvIdxScale(op1));
  if (((sc === 0n) || (base === 4n) || (base === 5n) || (base === 11n) || (!numberp(disp)))) {
    return null;
  } else if ((((op1 === 40n) ||
      (op1 === 42n) ||
      (op1 === 44n) ||
      (op1 === 187n) ||
      (op1 === 120n) ||
      (op1 === 246n) ||
      (op1 === 247n)) &&
    (nth(3n, ins1) === r) &&
    (!(nth(2n, ins1) === r)) &&
    (!(nth(2n, ins1) === 5n)) &&
    al_truthy(xaBeX64SibRegsOkP(nth(2n, ins1), base)))) {
    const sum_2 = (xaIdxDisp(ins1) + (disp * sc));
    if ((!al_truthy(xaBeX64I32Fits(sum_2)))) {
      return null;
    } else if ((sum_2 === 0n)) {
      return [op1, nth(1n, ins1), nth(2n, ins1), base];
    } else {
      return [op1, nth(1n, ins1), nth(2n, ins1), base, sum_2];
    }
  } else if ((((op1 === 41n) || (op1 === 43n) || (op1 === 45n) || (op1 === 188n) || (op1 === 248n)) &&
    (nth(2n, ins1) === r) &&
    (!(nth(1n, ins1) === r)) &&
    (!(nth(3n, ins1) === r)) &&
    (!(nth(1n, ins1) === 5n)) &&
    al_truthy(xaBeX64SibRegsOkP(nth(1n, ins1), base)))) {
    const sum_2 = (xaIdxDisp(ins1) + (disp * sc));
    if ((!al_truthy(xaBeX64I32Fits(sum_2)))) {
      return null;
    } else if ((sum_2 === 0n)) {
      return [op1, nth(1n, ins1), base, nth(3n, ins1)];
    } else {
      return [op1, nth(1n, ins1), base, nth(3n, ins1), sum_2];
    }
  } else if (((op1 === 148n) &&
    (nth(3n, ins1) === r) &&
    (!(nth(2n, ins1) === r)) &&
    (!(nth(2n, ins1) === 5n)) &&
    al_truthy(xaBeX64SibRegsOkP(nth(2n, ins1), base)))) {
    const sum_2 = (nth(5n, ins1) + (disp * sc));
    if (al_truthy(xaBeX64I32Fits(sum_2))) {
      return [148n, nth(1n, ins1), nth(2n, ins1), base, nth(4n, ins1), sum_2];
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Check whether a flag-free instruction `ins` touches (reads or writes) register `r` (for `setcc+cmovcc` collapse). */
export function xaBeX64LvTranspTouchesP(ins: unknown, r: unknown): unknown {
  const op = head(ins);
  switch (op) {
    case 4n:
    case 15n:
    case 16n:
    {
      return al_bool((nth(1n, ins) === r));
    }
    case 1n:
    case 2n:
    case 14n:
    case 38n:
    case 135n:
    case 143n:
    case 245n:
    {
      return (al_bool((nth(1n, ins) === r)) || al_bool((nth(2n, ins) === r)));
    }
    case 148n:
    {
      return (
        al_bool((nth(1n, ins) === r)) ||
        (al_bool((nth(2n, ins) === r)) || al_bool((nth(3n, ins) === r)))
      );
    }
    default:
    {
      return true;
    }
  }
}

/** Check whether `ins` is a pure flag-free GPR/load op safe to keep across `setcc+movzx+test+cmovcc` collapse. */
export function xaBeX64LvCmovTranspP(ins: unknown): unknown {
  switch (head(ins)) {
    case 1n:
    case 2n:
    case 4n:
    case 14n:
    case 15n:
    case 16n:
    case 38n:
    case 135n:
    case 143n:
    case 245n:
    case 148n:
    {
      return true;
    }
    default:
    {
      return null;
    }
  }
}

/** Scan up to `rem` flag-transparent instructions after `test r, r` to find a `(76 "e"|"ne" dst src)` with flags dead. */
export function xaBeX64LvFindCmovPost(xs: unknown, ls: unknown, rem: unknown, postAcc: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else {
    const x = head(xs);
    const lx = head(ls);
    const op = head(x);
    if (((op === 76n) &&
      (al_equal(nth(1n, x), "e") || al_equal(nth(1n, x), "ne")) &&
      ((lx & 65536n) === 0n))) {
      return [reverse(postAcc), x, lx, tail(xs), tail(ls)];
    } else if (((rem > 0n) && al_truthy(xaBeX64LvCmovTranspP(x)))) {
      return xaBeX64LvFindCmovPost(tail(xs), tail(ls), al_wrap((rem - 1n)), cons(x, postAcc));
    } else {
      return null;
    }
  }
}

/** Scan up to `rem` flag-transparent instructions (not touching `r`) after `movzx-rb r` to find `(28 r r)` + `cmovcc`. */
export function xaBeX64LvFindCmovPre(r: unknown, xs: unknown, ls: unknown, rem: unknown, preAcc: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else {
    const x = head(xs);
    const lx = head(ls);
    const op = head(x);
    if (((op === 28n) &&
      (nth(1n, x) === r) &&
      (nth(2n, x) === r) &&
      ((lx & al_wrap((1n << (r & 63n)))) === 0n))) {
      const post = xaBeX64LvFindCmovPost(tail(xs), tail(ls), 2n, null);
      if ((post === null)) {
        return null;
      } else {
        return cons(reverse(preAcc), post);
      }
    } else if (((rem > 0n) &&
      al_truthy(xaBeX64LvCmovTranspP(x)) &&
      (!(al_truthy(xaBeX64LvTranspTouchesP(x, r)))))) {
      return xaBeX64LvFindCmovPre(r, tail(xs), tail(ls), al_wrap((rem - 1n)), cons(x, preAcc));
    } else {
      return null;
    }
  }
}

/** Prepend a reversed list of rewritten instructions onto `(out . out-lives)` recomputing exact live-after masks. */
export function xaBeX64LvPrependRewritten(revXs: unknown, live: unknown, out: unknown, outLives: unknown, lblToBid: unknown, liveInM: unknown, callArityM: unknown, retMask: unknown): unknown {
  if ((revXs === null)) {
    return [live, out, outLives];
  } else {
    const x = head(revXs);
    const nl = xaBeX64LvStep(x, live, lblToBid, liveInM, callArityM, retMask);
    return xaBeX64LvPrependRewritten(tail(revXs), nl, cons(x, out), cons(live, outLives), lblToBid, liveInM, callArityM, retMask);
  }
}

/** Return the bitmask of GPRs read or written by a straight-line instruction allowed inside spill-cache promotion, or -1 if disallowed. */
export function xaBeX64LvScRwMask(ins: unknown, off: unknown): unknown {
  const op = head(ins);
  switch (op) {
    case 1n:
    case 22n:
    case 23n:
    case 24n:
    case 25n:
    case 26n:
    case 27n:
    case 28n:
    case 37n:
    case 56n:
    case 77n:
    case 163n:
    {
      return (al_wrap((1n << (nth(1n, ins) & 63n))) | al_wrap((1n << (nth(2n, ins) & 63n))));
    }
    case 4n:
    case 10n:
    case 11n:
    case 12n:
    case 13n:
    case 15n:
    case 16n:
    case 31n:
    case 32n:
    case 33n:
    case 34n:
    case 35n:
    case 36n:
    case 61n:
    case 62n:
    case 70n:
    case 141n:
    {
      return al_wrap((1n << (nth(1n, ins) & 63n)));
    }
    case 71n:
    {
      return al_wrap((1n << (nth(2n, ins) & 63n)));
    }
    case 150n:
    {
      return 0n;
    }
    case 2n:
    case 38n:
    case 135n:
    case 143n:
    case 245n:
    {
      return (al_wrap((1n << (nth(1n, ins) & 63n))) | al_wrap((1n << (nth(2n, ins) & 63n))));
    }
    case 14n:
    {
      if (((nth(2n, ins) === 5n) && (nth(3n, ins) < 0n))) {
        return -1n;
      } else {
        return (al_wrap((1n << (nth(1n, ins) & 63n))) | al_wrap((1n << (nth(2n, ins) & 63n))));
      }
    }
    case 3n:
    case 39n:
    case 136n:
    case 144n:
    {
      if (((nth(1n, ins) === 5n) &&
        (nth(2n, ins) <= al_wrap((off + 7n))) &&
        (nth(2n, ins) >= al_wrap((off - 7n))))) {
        return -1n;
      } else {
        return (al_wrap((1n << (nth(1n, ins) & 63n))) | al_wrap((1n << (nth(3n, ins) & 63n))));
      }
    }
    case 142n:
    {
      if (((nth(1n, ins) === 5n) &&
        (nth(2n, ins) <= al_wrap((off + 7n))) &&
        (nth(2n, ins) >= al_wrap((off - 7n))))) {
        return -1n;
      } else {
        return al_wrap((1n << (nth(1n, ins) & 63n)));
      }
    }
    case 40n:
    case 42n:
    case 44n:
    case 187n:
    case 120n:
    case 246n:
    case 247n:
    {
      return (al_wrap((1n << (nth(1n, ins) & 63n))) | (al_wrap((1n << (nth(2n, ins) & 63n))) | al_wrap((1n << (nth(3n, ins) & 63n)))));
    }
    case 196n:
    case 197n:
    case 210n:
    {
      return (al_wrap((1n << (nth(2n, ins) & 63n))) | al_wrap((1n << (nth(3n, ins) & 63n))));
    }
    case 211n:
    {
      if (((nth(1n, ins) === 5n) || (nth(2n, ins) === 5n))) {
        return -1n;
      } else {
        return (al_wrap((1n << (nth(1n, ins) & 63n))) | al_wrap((1n << (nth(2n, ins) & 63n))));
      }
    }
    case 148n:
    {
      if (((nth(2n, ins) === 5n) && (nth(5n, ins) < 0n))) {
        return -1n;
      } else {
        return (al_wrap((1n << (nth(1n, ins) & 63n))) | (al_wrap((1n << (nth(2n, ins) & 63n))) | al_wrap((1n << (nth(3n, ins) & 63n)))));
      }
    }
    case 41n:
    case 43n:
    case 45n:
    case 188n:
    case 190n:
    case 248n:
    {
      if ((nth(1n, ins) === 5n)) {
        return -1n;
      } else {
        return (al_wrap((1n << (nth(1n, ins) & 63n))) | (al_wrap((1n << (nth(2n, ins) & 63n))) | al_wrap((1n << (nth(3n, ins) & 63n)))));
      }
    }
    case 76n:
    {
      return (al_wrap((1n << (nth(2n, ins) & 63n))) | al_wrap((1n << (nth(3n, ins) & 63n))));
    }
    case 140n:
    {
      return al_wrap((1n << (nth(2n, ins) & 63n)));
    }
    case 145n:
    {
      return (al_wrap((1n << (nth(2n, ins) & 63n))) | al_wrap((1n << (nth(3n, ins) & 63n))));
    }
    default:
    {
      return -1n;
    }
  }
}

/** Pick a free caller-saved GPR from `(10 0 1 2 6 7 8 9)` not set in `busy-m`, preferring `pref` when eligible. */
export function xaBeX64LvPickFreeSc(pref: unknown, busyM: unknown, cands: unknown): unknown {
  if (((pref >= 0n) &&
    ((pref === 0n) ||
      (pref === 1n) ||
      (pref === 2n) ||
      (pref === 6n) ||
      (pref === 7n) ||
      (pref === 8n) ||
      (pref === 9n) ||
      (pref === 10n)) &&
    ((busyM & al_wrap((1n << (pref & 63n)))) === 0n))) {
    return pref;
  } else if ((cands === null)) {
    return -1n;
  } else if (((busyM & al_wrap((1n << (head(cands) & 63n)))) === 0n)) {
    return head(cands);
  } else {
    return xaBeX64LvPickFreeSc(-1n, busyM, tail(cands));
  }
}

/**
 * Scan up to `steps` straight-line instructions after `(3 5 off 11)` for a reload `(2 r_use 5 off)` where a free
 * caller-saved GPR can cache `[rbp+off]` in place of `r11`, avoiding the store-to-load reload stall.
 */
export function xaBeX64LvScFind(xs: unknown, ls: unknown, off: unknown, steps: unknown, busyM: unknown, midRev: unknown): unknown {
  if (((xs === null) || (steps <= 0n))) {
    return null;
  } else {
    const x = head(xs);
    const lx = head(ls);
    const xop = head(x);
    if (((xop === 2n) &&
      (nth(2n, x) === 5n) &&
      (nth(3n, x) === off) &&
      (!(nth(1n, x) === 4n)) &&
      (!(nth(1n, x) === 5n)))) {
      const rUse = nth(1n, x);
      const rf = xaBeX64LvPickFreeSc(rUse, busyM, [10n, 0n, 1n, 2n, 6n, 7n, 8n, 9n]);
      if ((rf < 0n)) {
        return null;
      } else {
        return [rf, rUse, midRev, lx, tail(xs), tail(ls)];
      }
    } else {
      const rw = xaBeX64LvScRwMask(x, off);
      if ((rw < 0n)) {
        return null;
      } else {
        return xaBeX64LvScFind(tail(xs), tail(ls), off, al_wrap((steps - 1n)), (busyM | (lx | rw)), cons(x, midRev));
      }
    }
  }
}

/**
 * Try Rule 5/5b/5c/6 when the next emitted instruction `o0` is a register move `(1 dst r)` with `r` dead in `l0`,
 * returning `(list next-rem nlive new-out new-lives)` or nil.
 */
export function xaBeX64LvTryMovNext(ins: unknown, op: unknown, rem: unknown, o0: unknown, l0: unknown, out: unknown, outLives: unknown, lblToBid: unknown, liveInM: unknown, callArityM: unknown, retMask: unknown): unknown {
  const dst = nth(1n, o0);
  const r = nth(2n, o0);
  if (((dst === r) ||
    (dst === 4n) ||
    (dst === 5n) ||
    (r === 4n) ||
    (r === 5n) ||
    (!((l0 & al_wrap((1n << (r & 63n)))) === 0n)))) {
    return null;
  } else {
    const rw1 = xaBeX64LvRetargetProd(ins, r, dst, null);
    if ((!(rw1 === null))) {
      if (al_eq(rw1, sym("drop"))) {
        return [rem, l0, tail(out), tail(outLives)];
      } else {
        const nlive = xaBeX64LvStep(rw1, l0, lblToBid, liveInM, callArityM, retMask);
        return [rem, nlive, cons(rw1, tail(out)), cons(l0, tail(outLives))];
      }
    } else if ((((op === 23n) || (op === 25n) || (op === 26n) || (op === 27n) || (op === 37n)) &&
      (nth(1n, ins) === r) &&
      (nth(2n, ins) === dst))) {
      const nins = [op, dst, r];
      const nlive = xaBeX64LvStep(nins, l0, lblToBid, liveInM, callArityM, retMask);
      return [rem, nlive, cons(nins, tail(out)), cons(l0, tail(outLives))];
    } else if ((((op === 11n) || (op === 12n)) &&
      (nth(1n, ins) === r) &&
      ((l0 & 65536n) === 0n) &&
      al_truthy((() => {
        const disp = ((op === 11n) ? nth(2n, ins) : al_wrap((0n - nth(2n, ins))));
        return xaBeX64I32Fits(disp);
      })()))) {
      const disp = ((op === 11n) ? nth(2n, ins) : al_wrap((0n - nth(2n, ins))));
      const nins = ((disp === 0n) ? [1n, dst, r] : [14n, dst, r, disp]);
      const nlive = xaBeX64LvStep(nins, l0, lblToBid, liveInM, callArityM, retMask);
      return [rem, nlive, cons(nins, tail(out)), cons(l0, tail(outLives))];
    } else if (((op === 23n) &&
      (nth(1n, ins) === r) &&
      ((l0 & 65536n) === 0n) &&
      al_truthy((() => {
        const s = nth(2n, ins);
        return (
          al_bool((!(s === 4n))) &&
          (al_bool((!(s === 5n))) && (al_bool((!((r & 7n) === 4n))) || al_bool((!((s & 7n) === 4n)))))
        );
      })()))) {
      const s = nth(2n, ins);
      const swp = al_bool(((s & 7n) === 4n));
      const nins = [148n, dst, (al_truthy(swp) ? s : r), (al_truthy(swp) ? r : s), 0n, 0n];
      const nlive = xaBeX64LvStep(nins, l0, lblToBid, liveInM, callArityM, retMask);
      return [rem, nlive, cons(nins, tail(out)), cons(l0, tail(outLives))];
    } else if (((op === 4n) || (op === 15n) || (op === 16n))) {
      return xaBeX64LvFoldConstSwap(ins, op, rem, o0, out, outLives, lblToBid, liveInM, callArityM, retMask);
    } else if (pairp(rem)) {
      const aluRw = xaBeX64LvRetargetRmw(ins, r, dst);
      if ((aluRw === null)) {
        return null;
      } else {
        const prodRw = xaBeX64LvRetargetProd(head(rem), r, dst, null);
        if ((prodRw === null)) {
          return null;
        } else {
          const lMid = xaBeX64LvStep(aluRw, l0, lblToBid, liveInM, callArityM, retMask);
          if (al_eq(prodRw, sym("drop"))) {
            return [tail(rem), lMid, cons(aluRw, tail(out)), cons(l0, tail(outLives))];
          } else {
            const lPre = xaBeX64LvStep(prodRw, lMid, lblToBid, liveInM, callArityM, retMask);
            return [tail(rem), lPre, cons(prodRw, cons(aluRw, tail(out))), cons(lMid, cons(l0, tail(outLives)))];
          }
        }
      }
    } else {
      return null;
    }
  }
}

/** Destination GPR written by a retargetable single-def producer instruction, or -1 otherwise. */
// local
function xaBeX64LvProdDst(ins: unknown): unknown {
  const op = head(ins);
  switch (op) {
    case 1n:
    case 2n:
    case 4n:
    case 14n:
    case 15n:
    case 16n:
    case 38n:
    case 40n:
    case 42n:
    case 44n:
    case 56n:
    case 69n:
    case 70n:
    case 77n:
    case 78n:
    case 80n:
    case 84n:
    case 93n:
    case 120n:
    case 132n:
    case 135n:
    case 139n:
    case 143n:
    case 148n:
    case 187n:
    case 189n:
    case 245n:
    case 246n:
    case 247n:
    {
      return nth(1n, ins);
    }
    case 163n:
    {
      if ((nth(1n, ins) === nth(2n, ins))) {
        return nth(1n, ins);
      } else {
        return -1n;
      }
    }
    case 145n:
    {
      return nth(2n, ins);
    }
    default:
    {
      return -1n;
    }
  }
}

/**
 * Scan up to 3 independent straight-line ops past `ins` (producing `r`) for a terminal `(1 dst r)` with `r` dead,
 * retargeting `ins` in place without reordering loads/stores. Returns `(list nlive new-out new-lives)` or nil.
 */
// local
function xaBeX64LvRetargetScan(ins: unknown, r: unknown, xs: unknown, ls: unknown, touched: unknown, steps: unknown, midRev: unknown, lblToBid: unknown, liveInM: unknown, callArityM: unknown, retMask: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else {
    const x = head(xs);
    const lx = head(ls);
    if ((pairp(midRev) &&
      (head(x) === 1n) &&
      (nth(2n, x) === r) &&
      al_truthy((() => {
        const dst = nth(1n, x);
        return (
          al_bool((!(dst === r))) &&
          (
            al_bool((!(dst === 4n))) &&
            (
              al_bool((!(dst === 5n))) &&
              (
                al_bool(((lx & al_wrap((1n << (r & 63n)))) === 0n)) &&
                al_bool(((touched & (al_wrap((1n << (r & 63n))) | al_wrap((1n << (dst & 63n))))) === 0n))
              )
            )
          )
        );
      })()))) {
      const rw = xaBeX64LvRetargetProd(ins, r, nth(1n, x), null);
      if ((rw === null)) {
        return null;
      } else {
        const allRev = (al_eq(rw, sym("drop")) ? midRev : xaAppendFast(midRev, [rw]));
        return xaBeX64LvPrependRewritten(allRev, lx, tail(xs), tail(ls), lblToBid, liveInM, callArityM, retMask);
      }
    } else if ((steps <= 0n)) {
      return null;
    } else {
      const mw = xaBeX64LvStraightRwMask(x);
      if (((mw < 0n) || (!((mw & al_wrap((1n << (r & 63n)))) === 0n)))) {
        return null;
      } else {
        return xaBeX64LvRetargetScan(ins, r, tail(xs), tail(ls), (touched | mw), al_wrap((steps - 1n)), cons(x, midRev), lblToBid, liveInM, callArityM, retMask);
      }
    }
  }
}

/**
 * Try Rule 5d/7 (1-op add/sub->lea commute past `o0`, or in-place producer retarget across 1..3 independent ops),
 * returning `(list nlive new-out new-lives)` or nil.
 */
export function xaBeX64LvTryMovNext2(ins: unknown, op: unknown, o0: unknown, o1: unknown, l1: unknown, out: unknown, outLives: unknown, lblToBid: unknown, liveInM: unknown, callArityM: unknown, retMask: unknown): unknown {
  const op0 = head(o0);
  const dst = (pairp(o1) ? nth(1n, o1) : -1n);
  const r = (pairp(o1) ? nth(2n, o1) : -1n);
  if ((pairp(o1) &&
    (head(o1) === 1n) &&
    (!(dst === r)) &&
    (!(dst === 4n)) &&
    (!(dst === 5n)) &&
    (!(r === 4n)) &&
    (!(r === 5n)) &&
    ((l1 & al_wrap((1n << (r & 63n)))) === 0n) &&
    ((op === 11n) || (op === 12n)) &&
    (nth(1n, ins) === r) &&
    ((l1 & 65536n) === 0n) &&
    ((op0 === 1n) || (op0 === 2n) || (op0 === 4n) || (op0 === 14n)) &&
    (!(nth(1n, o0) === r)) &&
    (!(nth(1n, o0) === dst)) &&
    ((op0 === 4n) || (!(nth(2n, o0) === r))) &&
    al_truthy(xaBeX64I32Fits(((op === 11n) ? nth(2n, ins) : al_wrap((0n - nth(2n, ins)))))))) {
    const disp = ((op === 11n) ? nth(2n, ins) : al_wrap((0n - nth(2n, ins))));
    const nins = ((disp === 0n) ? [1n, dst, r] : [14n, dst, r, disp]);
    const lMid = xaBeX64LvStep(nins, l1, lblToBid, liveInM, callArityM, retMask);
    const nlive = xaBeX64LvStep(o0, lMid, lblToBid, liveInM, callArityM, retMask);
    return [nlive, cons(o0, cons(nins, tail(tail(out)))), cons(lMid, cons(l1, tail(tail(outLives))))];
  } else {
    const pr = xaBeX64LvProdDst(ins);
    if (((pr < 0n) || (pr === 4n) || (pr === 5n))) {
      return null;
    } else {
      return xaBeX64LvRetargetScan(ins, pr, out, outLives, 0n, 3n, null, lblToBid, liveInM, callArityM, retMask);
    }
  }
}

/** Return the 16-bit GPR read/write mask for a straight-line instruction with no implicit GPRs, or -1 otherwise. */
export function xaBeX64LvStraightRwMask(ins: unknown): unknown {
  switch (head(ins)) {
    case 1n:
    case 2n:
    case 14n:
    case 22n:
    case 23n:
    case 24n:
    case 25n:
    case 26n:
    case 27n:
    case 28n:
    case 37n:
    case 38n:
    case 56n:
    case 69n:
    case 77n:
    case 78n:
    case 189n:
    case 135n:
    case 139n:
    case 143n:
    case 245n:
    case 163n:
    {
      return (al_wrap((1n << (nth(1n, ins) & 63n))) | al_wrap((1n << (nth(2n, ins) & 63n))));
    }
    case 4n:
    case 10n:
    case 11n:
    case 12n:
    case 13n:
    case 15n:
    case 16n:
    case 31n:
    case 32n:
    case 33n:
    case 34n:
    case 35n:
    case 36n:
    case 61n:
    case 62n:
    case 70n:
    case 80n:
    case 84n:
    case 93n:
    case 96n:
    case 98n:
    case 107n:
    case 115n:
    case 122n:
    case 128n:
    case 132n:
    case 137n:
    case 183n:
    case 138n:
    case 207n:
    case 141n:
    case 142n:
    case 151n:
    {
      return al_wrap((1n << (nth(1n, ins) & 63n)));
    }
    case 71n:
    case 79n:
    case 81n:
    case 92n:
    case 95n:
    case 97n:
    case 106n:
    case 111n:
    case 114n:
    case 121n:
    case 126n:
    case 127n:
    case 134n:
    case 140n:
    case 171n:
    {
      return al_wrap((1n << (nth(2n, ins) & 63n)));
    }
    case 3n:
    case 39n:
    case 136n:
    case 144n:
    {
      return (al_wrap((1n << (nth(1n, ins) & 63n))) | al_wrap((1n << (nth(3n, ins) & 63n))));
    }
    case 40n:
    case 41n:
    case 42n:
    case 43n:
    case 44n:
    case 187n:
    case 45n:
    case 188n:
    case 190n:
    case 120n:
    case 148n:
    case 246n:
    case 247n:
    case 248n:
    {
      return (al_wrap((1n << (nth(1n, ins) & 63n))) | (al_wrap((1n << (nth(2n, ins) & 63n))) | al_wrap((1n << (nth(3n, ins) & 63n)))));
    }
    case 196n:
    case 197n:
    case 210n:
    {
      return (al_wrap((1n << (nth(2n, ins) & 63n))) | al_wrap((1n << (nth(3n, ins) & 63n))));
    }
    case 211n:
    {
      return (al_wrap((1n << (nth(1n, ins) & 63n))) | al_wrap((1n << (nth(2n, ins) & 63n))));
    }
    case 76n:
    case 145n:
    {
      return (al_wrap((1n << (nth(2n, ins) & 63n))) | al_wrap((1n << (nth(3n, ins) & 63n))));
    }
    case 150n:
    {
      return 0n;
    }
    default:
    {
      return -1n;
    }
  }
}

/**
 * True when `(145 w r r)` is followed within `steps` straight-line instructions not touching `r` by an equal-or-narrower
 * store of `r` (not using `r` as base or index) after which `r` is dead in `ls`.
 */
// local
function xaBeX64LvDeadSextP(w: unknown, r: unknown, xs: unknown, ls: unknown, steps: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else {
    const x = head(xs);
    const lx = head(ls);
    const xop = head(x);
    const rbit = al_wrap((1n << (r & 63n)));
    if ((((xop === 39n) || ((xop === 144n) && (w >= 16n)) || ((xop === 136n) && (w >= 32n))) &&
      (nth(3n, x) === r) &&
      (!(nth(1n, x) === r)))) {
      return al_bool(((lx & rbit) === 0n));
    } else if ((((xop === 41n) || ((xop === 43n) && (w >= 32n))) &&
      (nth(3n, x) === r) &&
      (!(nth(1n, x) === r)) &&
      (!(nth(2n, x) === r)))) {
      return al_bool(((lx & rbit) === 0n));
    } else if ((steps <= 0n)) {
      return null;
    } else {
      const rw = xaBeX64LvStraightRwMask(x);
      if (((rw >= 0n) && ((rw & rbit) === 0n))) {
        return xaBeX64LvDeadSextP(w, r, tail(xs), tail(ls), al_wrap((steps - 1n)));
      } else {
        return null;
      }
    }
  }
}

/** Return the GPR tested against zero by `(28 r r)` or `(10 r 0)`, or -1 otherwise. */
// local
function xaBeX64LvNzTestReg(ins: unknown): unknown {
  const op = head(ins);
  if (((op === 28n) && (nth(1n, ins) === nth(2n, ins)))) {
    return nth(1n, ins);
  } else if (((op === 10n) && numberp(nth(2n, ins)) && (nth(2n, ins) === 0n))) {
    return nth(1n, ins);
  } else {
    return -1n;
  }
}

/** True when `(xs, ls)` begins with `mov $imm, r11; bsf/bsr dst, src; cmove dst, r11` with `src/dst != r11` and `r11` dead after `cmove`. */
// local
function xaBeX64LvCtzGuardMatchP(src: unknown, xs: unknown, ls: unknown): unknown {
  if (((src >= 0n) && (!(src === 11n)) && pairp(xs) && pairp(tail(xs)) && pairp(tail(tail(xs))))) {
    const x0 = nth(0n, xs);
    const x1 = nth(1n, xs);
    const x2 = nth(2n, xs);
    const l2 = nth(2n, ls);
    return (
      (head(x0) === 4n)
        ? (
          (nth(1n, x0) === 11n)
            ? (
              ((head(x1) === 78n) || (head(x1) === 139n))
                ? (
                  (nth(2n, x1) === src)
                    ? (() => {
                      const dst = nth(1n, x1);
                      return (
                        al_bool((!(dst === 11n))) &&
                        (
                          al_bool((head(x2) === 76n)) &&
                          (
                            al_equal(nth(1n, x2), "e") &&
                            (
                              al_bool((nth(2n, x2) === dst)) &&
                              (al_bool((nth(3n, x2) === 11n)) && al_bool(((l2 & 2048n) === 0n)))
                            )
                          )
                        )
                      );
                    })()
                    : null
                )
                : null
            )
            : null
        )
        : null
    );
  } else {
    return null;
  }
}

/** Drop redundant `mov $imm, r11; ...; cmove dst, r11` around `bsf`/`bsr` immediately after `test/cmp src, 0; je lbl`. */
// local
function xaBeX64LvRwNzCtz(ins: unknown, rem: unknown, o0: unknown, o0Op: unknown, out: unknown, outLives: unknown, lblToBid: unknown, liveInM: unknown, callArityM: unknown, retMask: unknown): unknown {
  const src = xaBeX64LvNzTestReg(ins);
  if (((src >= 0n) &&
    ((o0Op === 5n) || (o0Op === 6n)) &&
    al_equal(nth(1n, o0), "e") &&
    al_truthy(xaBeX64LvCtzGuardMatchP(src, tail(out), tail(outLives))))) {
    const o2 = nth(2n, out);
    const l3 = nth(3n, outLives);
    const tailO = tail(tail(tail(tail(out))));
    const tailL = tail(tail(tail(tail(outLives))));
    const l0New = xaBeX64LvStep(o2, l3, lblToBid, liveInM, callArityM, retMask);
    const lIns = xaBeX64LvStep(o0, l0New, lblToBid, liveInM, callArityM, retMask);
    const nlive = xaBeX64LvStep(ins, lIns, lblToBid, liveInM, callArityM, retMask);
    return [rem, nlive, cons(ins, cons(o0, cons(o2, tailO))), cons(lIns, cons(l0New, cons(l3, tailL)))];
  } else {
    return null;
  }
}

/** Finalize a rewritten block, stripping a leading `mov $imm, r11; ...; cmove dst, r11` when `nz-r` is proven non-zero on entry. */
// local
function xaBeX64LvFinishBlk(nzR: unknown, out: unknown, outLives: unknown): unknown {
  if (al_truthy(xaBeX64LvCtzGuardMatchP(nzR, out, outLives))) {
    return cons(nth(1n, out), tail(tail(tail(out))));
  } else {
    return out;
  }
}

/** Live-in mask of local jump target `lbl`, or -1 when it is not a block of this function or liveness is unsolved. */
export function xaBeX64LvTgtIn(lbl: unknown, lblToBid: unknown, liveInM: unknown): unknown {
  const tbid = (((liveInM === null) || (lblToBid === null)) ? null : (lblToBid.get(lbl) ?? null));
  if ((tbid === null)) {
    return -1n;
  } else {
    const v = xaBeX64LvGet(liveInM, tbid);
    if ((v === null)) {
      return 0n;
    } else {
      return v;
    }
  }
}

/** True when RFLAGS (bit 65536) is dead at jump target `lbl` (local block or external non-local ABI/trap label). */
// local
function xaBeX64LvTgtFlDeadP(lbl: unknown, lblToBid: unknown, liveInM: unknown): unknown {
  const tin = xaBeX64LvTgtIn(lbl, lblToBid, liveInM);
  if ((tin >= 0n)) {
    return al_bool(((tin & 65536n) === 0n));
  } else {
    return al_bool((!al_truthy(xaBeX64PeepLocalLblP(lbl))));
  }
}

/**
 * True when flags consumer `o0` (jcc, setcc or cmovcc) reads only ZF or SF (`e`, `ne`, `s`, `ns`) and RFLAGS is dead
 * after it on every path (`l0` = live after `o0`; a jcc needs a local or external target whose live-in lacks RFLAGS).
 */
// local
function xaBeX64LvZsUseP(o0: unknown, l0: unknown, lblToBid: unknown, liveInM: unknown): unknown {
  return (
    ((l0 & 65536n) === 0n)
      ? (
        al_truthy((() => {
          const cc = nth(1n, o0);
          return (al_equal(cc, "e") || (al_equal(cc, "ne") || (al_equal(cc, "s") || al_equal(cc, "ns"))));
        })())
          ? (() => {
            switch (head(o0)) {
              case 5n:
              case 6n:
              {
                return xaBeX64LvTgtFlDeadP(nth(2n, o0), lblToBid, liveInM);
              }
              case 76n:
              case 140n:
              {
                return true;
              }
              default:
              {
                return null;
              }
            }
          })()
          : null
      )
      : null
  );
}

/**
 * True when `p` leaves ZF and SF exactly as `test r, r` on its 64-bit result in `r` would: add, sub, and, or, xor, neg,
 * or a shift by a count that is nonzero mod 64 (a zero count leaves RFLAGS untouched). Immediate forms with a zero
 * operand are excluded because the assembler peepholes may delete them; `imul` leaves ZF and SF undefined.
 */
// local
function xaBeX64LvZsSrcP(p: unknown, r: unknown): unknown {
  return (
    pairp(p)
      ? (() => {
        switch (head(p)) {
          case 23n:
          case 24n:
          case 25n:
          case 26n:
          case 27n:
          case 61n:
          {
            return al_bool((nth(1n, p) === r));
          }
          case 11n:
          case 12n:
          case 31n:
          case 32n:
          case 33n:
          {
            return (al_bool((nth(1n, p) === r)) && (numberp(nth(2n, p)) && al_bool((!(al_equal(nth(2n, p), 0n))))));
          }
          case 34n:
          case 35n:
          case 36n:
          {
            return (
              al_bool((nth(1n, p) === r)) &&
              (numberp(nth(2n, p)) && al_bool((!((nth(2n, p) & 63n) === 0n))))
            );
          }
          default:
          {
            return null;
          }
        }
      })()
      : null
  );
}

/**
 * `shr t, 63` (after an optional `mov t, r`) right before `test t, t` whose jcc `o0` reads ZF only: when `t` is dead
 * after the jcc on both paths, returns `(cons src rest)` (the register whose sign bit the jcc can test directly and the
 * instructions before the idiom), else nil.
 */
// local
function xaBeX64LvSignSrc(tr: unknown, rem: unknown, o0: unknown, l0: unknown, lblToBid: unknown, liveInM: unknown): unknown {
  const p = head(rem);
  if ((((head(o0) === 5n) || (head(o0) === 6n)) &&
    (al_equal(nth(1n, o0), "e") || al_equal(nth(1n, o0), "ne")) &&
    (head(p) === 35n) &&
    (nth(1n, p) === tr) &&
    al_equal(nth(2n, p), 63n) &&
    ((l0 & al_wrap((1n << (tr & 63n)))) === 0n) &&
    ((xaBeX64LvTgtIn(nth(2n, o0), lblToBid, liveInM) & al_wrap((1n << (tr & 63n)))) === 0n))) {
    const q = (pairp(tail(rem)) ? nth(1n, rem) : null);
    if ((pairp(q) &&
      (head(q) === 1n) &&
      (nth(1n, q) === tr) &&
      (!(nth(2n, q) === tr)) &&
      (!(nth(2n, q) === 4n)) &&
      (!(nth(2n, q) === 5n)))) {
      return cons(nth(2n, q), tail(tail(rem)));
    } else {
      return cons(tr, tail(rem));
    }
  } else {
    return null;
  }
}

/**
 * Zero-test elision at `ins` = `test r, r` / `cmp r, 0` feeding only the ZF/SF consumer `o0`: the test vanishes when
 * the instruction before it already set ZF and SF from `r`, and `mov t, r; shr t, 63; test t, t; jne/je L` with `t`
 * dead becomes `test r, r; js/jns L`. Returns the rewrite continuation `(rem live out out-lives)` or nil.
 */
// local
function xaBeX64LvRwTestElide(ins: unknown, rem: unknown, live: unknown, o0: unknown, l0: unknown, out: unknown, outLives: unknown, lblToBid: unknown, liveInM: unknown, callArityM: unknown, retMask: unknown): unknown {
  const r = xaBeX64LvNzTestReg(ins);
  if (((r < 0n) ||
    (r === 4n) ||
    (r === 5n) ||
    (!pairp(rem)) ||
    (!(al_truthy(xaBeX64LvZsUseP(o0, l0, lblToBid, liveInM)))))) {
    return null;
  } else {
    const sg = xaBeX64LvSignSrc(r, rem, o0, l0, lblToBid, liveInM);
    if ((!(sg === null))) {
      const nt = [28n, head(sg), head(sg)];
      const nj = [head(o0), (al_equal(nth(1n, o0), "ne") ? "s" : "ns"), nth(2n, o0)];
      const lj = xaBeX64LvStep(nj, l0, lblToBid, liveInM, callArityM, retMask);
      return [
        tail(sg),
        xaBeX64LvStep(nt, lj, lblToBid, liveInM, callArityM, retMask),
        cons(nt, cons(nj, tail(out))),
        cons(lj, cons(l0, tail(outLives)))
      ];
    } else if (al_truthy(xaBeX64LvZsSrcP(head(rem), r))) {
      return [rem, live, out, outLives];
    } else {
      return null;
    }
  }
}

/** Zero-test rewrites at `ins` = `test r, r` / `cmp r, 0`: the guarded `bsf`/`bsr` cleanup, else zero-test elision. */
// local
function xaBeX64LvRwTest(ins: unknown, rem: unknown, live: unknown, o0: unknown, l0: unknown, out: unknown, outLives: unknown, lblToBid: unknown, liveInM: unknown, callArityM: unknown, retMask: unknown): unknown {
  const h = xaBeX64LvRwNzCtz(ins, rem, o0, head(o0), out, outLives, lblToBid, liveInM, callArityM, retMask);
  if ((h === null)) {
    return xaBeX64LvRwTestElide(ins, rem, live, o0, l0, out, outLives, lblToBid, liveInM, callArityM, retMask);
  } else {
    return h;
  }
}

/** Merge label `lbl`'s incoming non-zero register provenance (`r >= 0` or `-1` for mixed/poisoned) into `m`. */
// local
function xaBeX64LvNzLblMerge(m: unknown, lbl: unknown, r: unknown): unknown {
  const cur = (m.get(lbl) ?? null);
  if ((cur === null)) {
    return mapPut(m, lbl, r);
  } else if ((cur === r)) {
    return m;
  } else {
    return mapPut(m, lbl, -1n);
  }
}

/**
 * Scan one block's reversed instructions for `test/cmp r, 0; jne lbl` provenance, poisoning all other label uses;
 * returns `nil` if an indirect `jmp-r` (op 60) is present.
 */
// local
function xaBeX64LvNzScanRev(xs: unknown, m: unknown): unknown {
  if ((xs === null)) {
    return m;
  } else {
    const ins = head(xs);
    const op = head(ins);
    const rest = tail(xs);
    switch (op) {
      case 60n:
      {
        return null;
      }
      case 5n:
      case 6n:
      {
        const r = ((al_equal(nth(1n, ins), "ne") && pairp(rest)) ? xaBeX64LvNzTestReg(head(rest)) : -1n);
        return xaBeX64LvNzScanRev(rest, xaBeX64LvNzLblMerge(m, nth(2n, ins), r));
      }
      case 7n:
      case 8n:
      case 9n:
      case 17n:
      case 47n:
      {
        return xaBeX64LvNzScanRev(rest, mapPut(m, nth(1n, ins), -1n));
      }
      case 15n:
      case 16n:
      case 180n:
      {
        return xaBeX64LvNzScanRev(rest, mapPut(m, nth(2n, ins), -1n));
      }
      default:
      {
        return xaBeX64LvNzScanRev(rest, m);
      }
    }
  }
}

/** Build a map from local labels to a GPR guaranteed non-zero on every incoming edge, or `nil` if indirect jumps exist. */
// local
function xaBeX64LvNzLbls(blks: unknown, i: unknown, nb: unknown, m: unknown): unknown {
  if ((i >= nb)) {
    return m;
  } else {
    const m1 = xaBeX64LvNzScanRev(al_vec_ref(al_vec_ref(blks, i), 2n), m);
    if ((m1 === null)) {
      return null;
    } else {
      return xaBeX64LvNzLbls(blks, al_wrap((i + 1n)), nb, m1);
    }
  }
}

/**
 * Rewrite one basic block backwards using exact 17-bit liveness (`out-lives` parallels `out`, holding the exact
 * live-after mask of each instruction in `out`): dead-def deletion, zero-idiom `xor32`, dead-dst `and->test`,
 * `setcc+movzx+test+jcc/cmovcc` collapse, zero-test elision, `lea`/`add`/`shl`/`lea-sib` SIB folding, multi-cmp
 * `movzx/movl+shl+cmp` elision, spill-cache promotion, and producer-to-copy retargeting.
 */
export function xaBeX64LvRewriteBlk(revInsts: unknown, live: unknown, out: unknown, outLives: unknown, lblToBid: unknown, liveInM: unknown, callArityM: unknown, retMask: unknown, safeSlotMin: unknown, nzR: unknown): unknown {
  if ((revInsts === null)) {
    return xaBeX64LvFinishBlk(nzR, out, outLives);
  } else {
    const ins0 = head(revInsts);
    const rem = tail(revInsts);
    const op0In = head(ins0);
    const ins = (((op0In === 4n) && al_equal(nth(2n, ins0), 0n) && ((live & 65536n) === 0n)) ? [163n, nth(1n, ins0), nth(1n, ins0)] : (((op0In === 31n) &&
      al_truthy((() => {
        const r = nth(1n, ins0);
        const imm = nth(2n, ins0);
        return (
          (!(r === 4n))
            ? (
              (!(r === 5n))
                ? (
                  al_truthy((((imm >= 0n) && (imm <= 127n)) ? true : ((!(r === 0n)) ? xaBeX64I32Fits(imm) : null)))
                    ? (al_bool(((live & al_wrap((1n << (r & 63n)))) === 0n)) && al_bool((!((live & 65536n) === 0n))))
                    : null
                )
                : null
            )
            : null
        );
      })())) ? [13n, nth(1n, ins0), nth(2n, ins0)] : (((op0In === 26n) &&
      (!(nth(1n, ins0) === 4n)) &&
      (!(nth(1n, ins0) === 5n)) &&
      ((live & al_wrap((1n << (nth(1n, ins0) & 63n)))) === 0n) &&
      (!((live & 65536n) === 0n))) ? [28n, nth(1n, ins0), nth(2n, ins0)] : (((op0In === 77n) &&
      ((live & 65536n) === 0n) &&
      al_truthy((() => {
        const d = nth(1n, ins0);
        const s = nth(2n, ins0);
        return (
          al_bool((!(d === 4n))) &&
          (
            al_bool((!(d === 5n))) &&
            (
              al_bool((!(s === 4n))) &&
              (
                al_bool((!(s === 5n))) &&
                (al_bool((!((s & 7n) === 4n))) && al_bool((xaBeX64MulLeaSc(nth(3n, ins0)) > 0n)))
              )
            )
          )
        );
      })())) ? [148n, nth(1n, ins0), nth(2n, ins0), nth(2n, ins0), xaBeX64MulLeaSc(nth(3n, ins0)), 0n] : ins0))));
    const op = head(ins);
    if ((al_truthy(xaBeX64LvDeadDefP(ins, live)) ||
      ((op === 145n) &&
        (nth(2n, ins) === nth(3n, ins)) &&
        al_truthy((() => {
          const w = nth(1n, ins);
          return (
            ((w === 8n) || (w === 16n) || (w === 32n))
              ? xaBeX64LvDeadSextP(w, nth(2n, ins), out, outLives, 8n)
              : null
          );
        })())))) {
      return xaBeX64LvRewriteBlk(rem, live, out, outLives, lblToBid, liveInM, callArityM, retMask, safeSlotMin, nzR);
    } else if ((out === null)) {
      const nlive = xaBeX64LvStep(ins, live, lblToBid, liveInM, callArityM, retMask);
      return xaBeX64LvRewriteBlk(rem, nlive, cons(ins, out), cons(live, outLives), lblToBid, liveInM, callArityM, retMask, safeSlotMin, nzR);
    } else {
      const o0 = head(out);
      const o0Op = head(o0);
      const l0 = head(outLives);
      const resSp = (
        ((o0Op === 3n) &&
          (!(safeSlotMin === null)) &&
          (nth(1n, o0) === 5n) &&
          (nth(3n, o0) === 11n) &&
          (nth(2n, o0) < 0n) &&
          (nth(2n, o0) >= safeSlotMin) &&
          ((l0 & 2048n) === 0n) &&
          (!(xaBeX64LvRetargetProd(ins, 11n, 10n, true) === null)))
          ? xaBeX64LvScFind(tail(out), tail(outLives), nth(2n, o0), 6n, l0, null)
          : null
      );
      if ((!(resSp === null))) {
        const off = nth(2n, o0);
        const rf = nth(0n, resSp);
        const rUse = nth(1n, resSp);
        const midRev = nth(2n, resSp);
        const lLd = nth(3n, resSp);
        const tailO = nth(4n, resSp);
        const tailL = nth(5n, resSp);
        const insRw = xaBeX64LvRetargetProd(ins, 11n, rf, true);
        const o0Rw = [3n, 5n, off, rf];
        const preRev = ((rf === rUse) ? midRev : cons([1n, rUse, rf], midRev));
        const allRev = (() => {
          const w0 = xaAppendFast(preRev, [o0Rw]);
          if (al_eq(insRw, sym("drop"))) {
            return w0;
          } else {
            return xaAppendFast(w0, [insRw]);
          }
        })();
        const res = xaBeX64LvPrependRewritten(allRev, lLd, tailO, tailL, lblToBid, liveInM, callArityM, retMask);
        return xaBeX64LvRewriteBlk(rem, nth(0n, res), nth(1n, res), nth(2n, res), lblToBid, liveInM, callArityM, retMask, safeSlotMin, nzR);
      } else {
        const opHit = (() => {
          switch (op) {
            case 10n:
            case 28n:
            {
              return xaBeX64LvRwTest(ins, rem, live, o0, l0, out, outLives, lblToBid, liveInM, callArityM, retMask);
            }
            case 140n:
            {
              return xaBeX64LvRwSetcc(ins, rem, o0, out, outLives, lblToBid, liveInM, callArityM, retMask);
            }
            case 38n:
            case 40n:
            case 135n:
            case 42n:
            {
              const r = nth(1n, ins);
              if (((op === 42n) &&
                (o0Op === 145n) &&
                (nth(1n, o0) === 32n) &&
                (nth(3n, o0) === r) &&
                ((nth(2n, o0) === r) || ((l0 & al_wrap((1n << (r & 63n)))) === 0n)))) {
                const nd = nth(2n, o0);
                const nins = (
                  pairp(tail(tail(tail(tail(ins)))))
                    ? [120n, nd, nth(2n, ins), nth(3n, ins), nth(4n, ins)]
                    : [120n, nd, nth(2n, ins), nth(3n, ins)]
                );
                return [
                  rem,
                  xaBeX64LvStep(nins, l0, lblToBid, liveInM, callArityM, retMask),
                  cons(nins, tail(out)),
                  cons(l0, tail(outLives))
                ];
              } else if (((o0Op === 34n) &&
                (nth(1n, o0) === r) &&
                (!(r === 4n)) &&
                (!(r === 5n)) &&
                numberp(nth(2n, o0)) &&
                (nth(2n, o0) >= 1n) &&
                (nth(2n, o0) <= 3n))) {
                const k = nth(2n, o0);
                const ch = xaBeX64LvShlCmpChain(
                  r,
                  k,
                  al_wrap((al_wrap((1n << (k & 63n))) - 1n)),
                  tail(out),
                  tail(outLives),
                  lblToBid,
                  liveInM,
                  8n,
                  null
                );
                if ((ch === null)) {
                  return null;
                } else {
                  const res = xaBeX64LvPrependRewritten(xaAppendFast(nth(0n, ch), [ins]), nth(1n, ch), nth(2n, ch), nth(3n, ch), lblToBid, liveInM, callArityM, retMask);
                  return [rem, nth(0n, res), nth(1n, res), nth(2n, res)];
                }
              } else {
                return null;
              }
            }
            case 15n:
            {
              const r = nth(1n, ins);
              if ((((l0 & al_wrap((1n << (r & 63n)))) === 0n) &&
                (((o0Op === 2n) && (nth(2n, o0) === r) && (nth(3n, o0) === 0n)) ||
                  ((o0Op === 3n) &&
                    (nth(1n, o0) === r) &&
                    (nth(2n, o0) === 0n) &&
                    (!(nth(3n, o0) === r)) &&
                    (!(nth(3n, o0) === 11n)) &&
                    ((l0 & 2048n) === 0n))))) {
                const lbl = nth(2n, ins);
                const nins = ((o0Op === 2n) ? [16n, nth(1n, o0), lbl] : [17n, lbl, nth(3n, o0)]);
                const nlive = xaBeX64LvStep(nins, l0, lblToBid, liveInM, callArityM, retMask);
                return [rem, nlive, cons(nins, tail(out)), cons(l0, tail(outLives))];
              } else {
                return null;
              }
            }
            case 11n:
            case 12n:
            {
              const d = nth(1n, ins);
              const dp = ((op === 11n) ? nth(2n, ins) : al_wrap((0n - nth(2n, ins))));
              if (((o0Op === 23n) &&
                (nth(1n, o0) === d) &&
                (!(d === 4n)) &&
                (!(d === 5n)) &&
                al_truthy((() => {
                  const s = nth(2n, o0);
                  return (al_bool((!(s === d))) && (al_bool((!(s === 4n))) && al_bool((!(s === 5n)))));
                })()) &&
                ((l0 & 65536n) === 0n) &&
                al_truthy(xaBeX64I32Fits(dp)))) {
                const f = [148n, d, d, nth(2n, o0), 0n, dp];
                return [
                  rem,
                  xaBeX64LvStep(f, l0, lblToBid, liveInM, callArityM, retMask),
                  cons(f, tail(out)),
                  cons(l0, tail(outLives))
                ];
              } else {
                return null;
              }
            }
            case 14n:
            {
              return xaBeX64LvRwLea(ins, rem, o0, o0Op, l0, out, outLives, lblToBid, liveInM, callArityM, retMask);
            }
            case 23n:
            {
              const f = xaBeX64LvFoldAddSib(nth(1n, ins), nth(2n, ins), o0, l0);
              if ((f === null)) {
                return null;
              } else {
                return [
                  rem,
                  xaBeX64LvStep(f, l0, lblToBid, liveInM, callArityM, retMask),
                  cons(f, tail(out)),
                  cons(l0, tail(outLives))
                ];
              }
            }
            case 34n:
            {
              const f = xaBeX64LvFoldShlAdd(nth(1n, ins), nth(2n, ins), o0, l0);
              if ((f === null)) {
                return null;
              } else {
                return [
                  rem,
                  xaBeX64LvStep(f, l0, lblToBid, liveInM, callArityM, retMask),
                  cons(f, tail(out)),
                  cons(l0, tail(outLives))
                ];
              }
            }
            case 148n:
            {
              const f = xaBeX64LvFoldLeasib(ins, o0, l0);
              if ((f === null)) {
                return null;
              } else {
                return [
                  rem,
                  xaBeX64LvStep(f, l0, lblToBid, liveInM, callArityM, retMask),
                  cons(f, tail(out)),
                  cons(l0, tail(outLives))
                ];
              }
            }
            case 1n:
            {
              return xaBeX64LvRwMov(ins, rem, o0, o0Op, l0, out, outLives, lblToBid, liveInM, callArityM, retMask);
            }
            default:
            {
              return null;
            }
          }
        })();
        if ((!(opHit === null))) {
          return xaBeX64LvRewriteBlk(nth(0n, opHit), nth(1n, opHit), nth(2n, opHit), nth(3n, opHit), lblToBid, liveInM, callArityM, retMask, safeSlotMin, nzR);
        } else {
          const mv1 = (
            (o0Op === 1n)
              ? xaBeX64LvTryMovNext(ins, op, rem, o0, l0, out, outLives, lblToBid, liveInM, callArityM, retMask)
              : null
          );
          if ((!(mv1 === null))) {
            return xaBeX64LvRewriteBlk(nth(0n, mv1), nth(1n, mv1), nth(2n, mv1), nth(3n, mv1), lblToBid, liveInM, callArityM, retMask, safeSlotMin, nzR);
          } else {
            const mv2 = (
              pairp(tail(out))
                ? xaBeX64LvTryMovNext2(ins, op, o0, nth(1n, out), nth(1n, outLives), out, outLives, lblToBid, liveInM, callArityM, retMask)
                : null
            );
            if ((!(mv2 === null))) {
              return xaBeX64LvRewriteBlk(rem, nth(0n, mv2), nth(1n, mv2), nth(2n, mv2), lblToBid, liveInM, callArityM, retMask, safeSlotMin, nzR);
            } else {
              const nlive = (
                ((op === 140n) && (o0Op === 141n) && (nth(1n, o0) === nth(2n, ins)))
                  ? ((l0 & (131071n ^ al_wrap((1n << (nth(2n, ins) & 63n))))) | 65536n)
                  : xaBeX64LvStep(ins, live, lblToBid, liveInM, callArityM, retMask)
              );
              return xaBeX64LvRewriteBlk(rem, nlive, cons(ins, out), cons(live, outLives), lblToBid, liveInM, callArityM, retMask, safeSlotMin, nzR);
            }
          }
        }
      }
    }
  }
}

/**
 * Setcc-after-movzx-rb peephole: when the current `setcc r` is followed by a `movzx r, r` and a test/jcc on r,
 * collapse into a direct `jcc` (materializing fallthrough constant 0/1 after `jcc` when `r` is dead at target for
 * macro-fusion, or propagating through a subsequent `cmov`).
 */
export function xaBeX64LvRwSetcc(ins: unknown, rem: unknown, o0: unknown, out: unknown, outLives: unknown, lblToBid: unknown, liveInM: unknown, callArityM: unknown, retMask: unknown): unknown {
  if (((head(o0) === 141n) && (nth(1n, o0) === nth(2n, ins)))) {
    const r = nth(2n, ins);
    if ((pairp(tail(out)) &&
      pairp(tail(tail(out))) &&
      al_truthy((() => {
        const o1 = nth(1n, out);
        const o2 = nth(2n, out);
        const l2 = nth(2n, outLives);
        return (
          (((head(o1) === 28n) && (nth(1n, o1) === r) && (nth(2n, o1) === r)) ||
            ((head(o1) === 10n) && (nth(1n, o1) === r) && al_equal(nth(2n, o1), 0n)))
            ? (
              ((head(o2) === 5n) || (head(o2) === 6n))
                ? (
                  (al_equal(nth(1n, o2), "e") || al_equal(nth(1n, o2), "ne"))
                    ? (
                      al_truthy((al_equal(nth(1n, o2), "ne") ? true : xaBeX64InvertibleCcP(nth(1n, ins))))
                        ? (((l2 & 65536n) === 0n) ? xaBeX64LvTgtFlDeadP(nth(2n, o2), lblToBid, liveInM) : null)
                        : null
                    )
                    : null
                )
                : null
            )
            : null
        );
      })()))) {
      const o2 = nth(2n, out);
      const l1 = nth(1n, outLives);
      const l2 = nth(2n, outLives);
      const cc = nth(1n, ins);
      const effCc = (al_equal(nth(1n, o2), "e") ? xaBeX64InvertCc(cc) : cc);
      const njcc = [head(o2), effCc, nth(2n, o2)];
      const tailO = tail(tail(tail(out)));
      const tailL = tail(tail(tail(outLives)));
      const tin = xaBeX64LvTgtIn(nth(2n, o2), lblToBid, liveInM);
      if (((l1 & al_wrap((1n << (r & 63n)))) === 0n)) {
        const nlive = xaBeX64LvStep(njcc, l2, lblToBid, liveInM, callArityM, retMask);
        return [rem, nlive, cons(njcc, tailO), cons(l2, tailL)];
      } else if (((tin >= 0n) && ((tin & al_wrap((1n << (r & 63n)))) === 0n) && (!(r === 4n)) && (!(r === 5n)))) {
        const fv = (al_equal(nth(1n, o2), "e") ? 1n : 0n);
        const mi = (((fv === 0n) && ((l2 & 65536n) === 0n)) ? [163n, r, r] : [4n, r, fv]);
        const lm = xaBeX64LvStep(mi, l2, lblToBid, liveInM, callArityM, retMask);
        const nlive = xaBeX64LvStep(njcc, lm, lblToBid, liveInM, callArityM, retMask);
        return [rem, nlive, cons(njcc, cons(mi, tailO)), cons(lm, cons(l2, tailL))];
      } else {
        const lj = xaBeX64LvStep(njcc, l2, lblToBid, liveInM, callArityM, retMask);
        const lzx = xaBeX64LvStep(o0, lj, lblToBid, liveInM, callArityM, retMask);
        const nlive = ((lj & (131071n ^ al_wrap((1n << (r & 63n))))) | 65536n);
        return [rem, nlive, cons(ins, cons(o0, cons(njcc, tailO))), cons(lzx, cons(lj, cons(l2, tailL)))];
      }
    } else {
      const m = xaBeX64LvFindCmovPre(r, tail(out), tail(outLives), 2n, null);
      if ((m === null)) {
        return null;
      } else {
        const preTs = nth(0n, m);
        const postTs = nth(1n, m);
        const cmov = nth(2n, m);
        const lCmov = nth(3n, m);
        const tailO = nth(4n, m);
        const tailL = nth(5n, m);
        const effCc = (al_equal(nth(1n, cmov), "e") ? xaBeX64InvertCc(nth(1n, ins)) : nth(1n, ins));
        const cmovRw = [76n, effCc, nth(2n, cmov), nth(3n, cmov)];
        const revSeq = cons(cmovRw, xaAppendFast(reverse(postTs), reverse(preTs)));
        const res = xaBeX64LvPrependRewritten(revSeq, lCmov, tailO, tailL, lblToBid, liveInM, callArityM, retMask);
        return [rem, nth(0n, res), nth(1n, res), nth(2n, res)];
      }
    }
  } else {
    return null;
  }
}

/** True when `o0` unconditionally overwrites `r` after reading it (so `mov r, s` can substitute `s` even if `r` is live). */
// local
function xaBeX64LvMovOvwP(o0: unknown, o0Op: unknown, r: unknown): unknown {
  switch (o0Op) {
    case 2n:
    case 14n:
    case 38n:
    case 135n:
    case 143n:
    case 245n:
    case 40n:
    case 42n:
    case 44n:
    case 120n:
    case 148n:
    case 187n:
    case 246n:
    case 247n:
    case 56n:
    case 69n:
    case 77n:
    case 189n:
    {
      return al_bool((nth(1n, o0) === r));
    }
    case 145n:
    {
      return al_bool((nth(2n, o0) === r));
    }
    default:
    {
      return null;
    }
  }
}

/**
 * `mov r, s` peephole: fold `and r,m; cmp r,k; jcc` into `test s,m; jcc` (for k=0 or single-bit k=m) or
 * `lea r,[s-k]; test r,m; jcc`, and substitute source `s` into `o0` when `r` dies or `o0` overwrites `r`.
 */
export function xaBeX64LvRwMov(ins: unknown, rem: unknown, o0: unknown, o0Op: unknown, l0: unknown, out: unknown, outLives: unknown, lblToBid: unknown, liveInM: unknown, callArityM: unknown, retMask: unknown): unknown {
  const r = nth(1n, ins);
  const s = nth(2n, ins);
  if (((!(r === s)) &&
    (!(r === 4n)) &&
    (!(r === 5n)) &&
    (!(s === 4n)) &&
    (!(s === 5n)) &&
    (o0Op === 31n) &&
    (nth(1n, o0) === r) &&
    numberp(nth(2n, o0)) &&
    pairp(tail(out)) &&
    pairp(tail(tail(out))) &&
    al_truthy((() => {
      const o1 = nth(1n, out);
      const o2 = nth(2n, out);
      const l1 = nth(1n, outLives);
      const l2 = nth(2n, outLives);
      return (
        (head(o1) === 10n)
          ? (
            (nth(1n, o1) === r)
              ? (
                numberp(nth(2n, o1))
                  ? (
                    ((l1 & al_wrap((1n << (r & 63n)))) === 0n)
                      ? (
                        ((head(o2) === 5n) || (head(o2) === 6n))
                          ? (
                            (al_equal(nth(1n, o2), "e") || al_equal(nth(1n, o2), "ne"))
                              ? (((l2 & 65536n) === 0n) ? xaBeX64LvTgtFlDeadP(nth(2n, o2), lblToBid, liveInM) : null)
                              : null
                          )
                          : null
                      )
                      : null
                  )
                  : null
              )
              : null
          )
          : null
      );
    })()))) {
    const m = nth(2n, o0);
    const k = nth(2n, nth(1n, out));
    const o2 = nth(2n, out);
    const l2 = nth(2n, outLives);
    const tailO = tail(tail(tail(out)));
    const tailL = tail(tail(tail(outLives)));
    const tok = (((m >= 0n) && (m <= 127n)) ? true : ((!(s === 0n)) ? xaBeX64I32Fits(m) : null));
    if ((al_truthy(tok) && (k === 0n))) {
      const nt = [13n, s, m];
      const lo2 = xaBeX64LvStep(o2, l2, lblToBid, liveInM, callArityM, retMask);
      const nlive = xaBeX64LvStep(nt, lo2, lblToBid, liveInM, callArityM, retMask);
      return [rem, nlive, cons(nt, cons(o2, tailO)), cons(lo2, cons(l2, tailL))];
    } else if ((al_truthy(tok) && (m > 0n) && al_equal(k, m) && ((m & al_wrap((m - 1n))) === 0n))) {
      const nt = [13n, s, m];
      const nj = [head(o2), xaBeX64InvertCc(nth(1n, o2)), nth(2n, o2)];
      const lo2 = xaBeX64LvStep(nj, l2, lblToBid, liveInM, callArityM, retMask);
      const nlive = xaBeX64LvStep(nt, lo2, lblToBid, liveInM, callArityM, retMask);
      return [rem, nlive, cons(nt, cons(nj, tailO)), cons(lo2, cons(l2, tailL))];
    } else if (((m > 0n) && (m <= 127n) && ((m & al_wrap((m + 1n))) === 0n) && (k > 0n) && (k <= m))) {
      const nlea = [14n, r, s, al_wrap((0n - k))];
      const ntst = [13n, r, m];
      const lo2 = xaBeX64LvStep(o2, l2, lblToBid, liveInM, callArityM, retMask);
      const ltst = xaBeX64LvStep(ntst, lo2, lblToBid, liveInM, callArityM, retMask);
      const nlive = xaBeX64LvStep(nlea, ltst, lblToBid, liveInM, callArityM, retMask);
      return [rem, nlive, cons(nlea, cons(ntst, cons(o2, tailO))), cons(ltst, cons(lo2, cons(l2, tailL)))];
    } else {
      return null;
    }
  } else if (((!(r === s)) &&
    (!(r === 4n)) &&
    (!(r === 5n)) &&
    (!(s === 4n)) &&
    (!(s === 5n)) &&
    (((l0 & al_wrap((1n << (r & 63n)))) === 0n) || al_truthy(xaBeX64LvMovOvwP(o0, o0Op, r))))) {
    const nins = xaBeX64LvRwMovSubst(o0, o0Op, r, s, al_bool(((l0 & al_wrap((1n << (r & 63n)))) === 0n)));
    if ((nins === null)) {
      return null;
    } else {
      const nlive = xaBeX64LvStep(nins, l0, lblToBid, liveInM, callArityM, retMask);
      return [rem, nlive, cons(nins, tail(out)), cons(l0, tail(outLives))];
    }
  } else {
    return null;
  }
}

/** Attempt to rewrite `o0` by substituting source `s` for `r` (when `r` is dead in `l0`, or `o0` overwrites `r`). */
export function xaBeX64LvRwMovSubst(o0: unknown, o0Op: unknown, r: unknown, s: unknown, rDeadP: unknown): unknown {
  switch (o0Op) {
    case 10n:
    case 13n:
    {
      if ((al_truthy(rDeadP) && (nth(1n, o0) === r))) {
        return [o0Op, s, nth(2n, o0)];
      } else {
        return null;
      }
    }
    case 31n:
    {
      if ((al_truthy(rDeadP) &&
        (nth(1n, o0) === r) &&
        (((nth(2n, o0) >= 0n) && (nth(2n, o0) <= 127n)) ||
          ((!(s === 0n)) && al_truthy(xaBeX64I32Fits(nth(2n, o0))))))) {
        return [13n, s, nth(2n, o0)];
      } else {
        return null;
      }
    }
    case 22n:
    case 28n:
    {
      if ((al_truthy(rDeadP) && ((nth(1n, o0) === r) || (nth(2n, o0) === r)))) {
        return [o0Op, ((nth(1n, o0) === r) ? s : nth(1n, o0)), ((nth(2n, o0) === r) ? s : nth(2n, o0))];
      } else {
        return null;
      }
    }
    case 2n:
    case 14n:
    case 38n:
    case 135n:
    case 143n:
    case 245n:
    {
      if (((nth(2n, o0) === r) && (al_truthy(rDeadP) || (nth(1n, o0) === r)))) {
        return [o0Op, nth(1n, o0), s, nth(3n, o0)];
      } else {
        return null;
      }
    }
    case 40n:
    case 42n:
    case 44n:
    case 120n:
    case 187n:
    case 246n:
    case 247n:
    {
      const b = nth(2n, o0);
      const ix = nth(3n, o0);
      if ((((b === r) || (ix === r)) && (al_truthy(rDeadP) || (nth(1n, o0) === r)))) {
        const nb = ((b === r) ? s : b);
        const nix = ((ix === r) ? s : ix);
        const t4 = tail(tail(tail(tail(o0))));
        if (pairp(t4)) {
          return [o0Op, nth(1n, o0), nb, nix, head(t4)];
        } else {
          return [o0Op, nth(1n, o0), nb, nix];
        }
      } else {
        return null;
      }
    }
    case 148n:
    {
      const b = nth(2n, o0);
      const ix = nth(3n, o0);
      if ((((b === r) || (ix === r)) && (al_truthy(rDeadP) || (nth(1n, o0) === r)))) {
        return [148n, nth(1n, o0), ((b === r) ? s : b), ((ix === r) ? s : ix), nth(4n, o0), nth(5n, o0)];
      } else {
        return null;
      }
    }
    case 41n:
    case 43n:
    case 45n:
    case 188n:
    case 248n:
    {
      const b = nth(1n, o0);
      const ix = nth(2n, o0);
      const v = nth(3n, o0);
      if ((al_truthy(rDeadP) && ((b === r) || (ix === r) || (v === r)))) {
        const nb = ((b === r) ? s : b);
        const nix = ((ix === r) ? s : ix);
        const nv = ((v === r) ? s : v);
        const t4 = tail(tail(tail(tail(o0))));
        if (pairp(t4)) {
          return [o0Op, nb, nix, nv, head(t4)];
        } else {
          return [o0Op, nb, nix, nv];
        }
      } else {
        return null;
      }
    }
    case 3n:
    case 39n:
    case 136n:
    case 144n:
    {
      if ((al_truthy(rDeadP) && ((nth(1n, o0) === r) || (nth(3n, o0) === r)))) {
        return [
          o0Op,
          ((nth(1n, o0) === r) ? s : nth(1n, o0)),
          nth(2n, o0),
          ((nth(3n, o0) === r) ? s : nth(3n, o0))
        ];
      } else {
        return null;
      }
    }
    case 142n:
    {
      if ((al_truthy(rDeadP) && (nth(1n, o0) === r))) {
        return [142n, s, nth(2n, o0), nth(3n, o0)];
      } else {
        return null;
      }
    }
    case 23n:
    case 24n:
    case 25n:
    case 26n:
    case 27n:
    case 37n:
    {
      if ((al_truthy(rDeadP) && (nth(2n, o0) === r) && (!(nth(1n, o0) === r)))) {
        return [o0Op, nth(1n, o0), s];
      } else {
        return null;
      }
    }
    case 56n:
    case 69n:
    case 189n:
    {
      if (((nth(2n, o0) === r) && (al_truthy(rDeadP) || (nth(1n, o0) === r)))) {
        return [o0Op, nth(1n, o0), s];
      } else {
        return null;
      }
    }
    case 78n:
    case 139n:
    {
      if ((al_truthy(rDeadP) && (nth(2n, o0) === r) && (!(nth(1n, o0) === r)))) {
        return [o0Op, nth(1n, o0), s];
      } else {
        return null;
      }
    }
    case 77n:
    {
      if (((nth(2n, o0) === r) && (al_truthy(rDeadP) || (nth(1n, o0) === r)))) {
        return [77n, nth(1n, o0), s, nth(3n, o0)];
      } else {
        return null;
      }
    }
    case 76n:
    {
      if ((al_truthy(rDeadP) && (nth(3n, o0) === r) && (!(nth(2n, o0) === r)))) {
        return [76n, nth(1n, o0), nth(2n, o0), s];
      } else {
        return null;
      }
    }
    case 145n:
    {
      if (((nth(3n, o0) === r) && (al_truthy(rDeadP) || (nth(2n, o0) === r)))) {
        return [145n, nth(1n, o0), nth(2n, o0), s];
      } else {
        return null;
      }
    }
    case 17n:
    {
      if ((al_truthy(rDeadP) && (nth(2n, o0) === r) && (!(s === 11n)))) {
        return [17n, nth(1n, o0), s];
      } else {
        return null;
      }
    }
    case 71n:
    case 79n:
    case 92n:
    {
      if ((al_truthy(rDeadP) && (nth(2n, o0) === r))) {
        return [o0Op, nth(1n, o0), s];
      } else {
        return null;
      }
    }
    case 81n:
    case 95n:
    case 97n:
    case 106n:
    case 111n:
    case 114n:
    case 121n:
    case 126n:
    case 127n:
    case 134n:
    case 171n:
    {
      if ((al_truthy(rDeadP) && (nth(2n, o0) === r))) {
        return [o0Op, nth(1n, o0), s, nth(3n, o0)];
      } else {
        return null;
      }
    }
    case 96n:
    case 98n:
    case 107n:
    case 115n:
    case 122n:
    case 128n:
    case 151n:
    {
      if ((al_truthy(rDeadP) && (nth(1n, o0) === r))) {
        return [o0Op, s, nth(2n, o0), nth(3n, o0)];
      } else {
        return null;
      }
    }
    default:
    {
      return null;
    }
  }
}

/**
 * Rewrite from the last block to the first, prepending each rewritten body once.
 * Keep the accumulated suffix out of the block rewriter so its local folds cannot cross labels.
 */
// local
function xaBeX64LvEmitBlks(blks: unknown, i: unknown, nb: unknown, lblToBid: unknown, liveInM: unknown, callArityM: unknown, retMask: unknown, safeSlotMin: unknown, nzM: unknown, acc: unknown): unknown {
  if ((i < 0n)) {
    return acc;
  } else {
    const blk = al_vec_ref(blks, i);
    const next = al_wrap((i + 1n));
    const ftRaw = ((al_truthy(al_vec_ref(blk, 3n)) && (next < nb)) ? xaBeX64LvGet(liveInM, next) : null);
    const liveOut = ((ftRaw === null) ? 0n : ftRaw);
    const lbls = al_vec_ref(blk, 1n);
    const nzR = (
      ((!(nzM === null)) &&
        (i > 0n) &&
        (!(al_truthy(al_vec_ref(al_vec_ref(blks, al_wrap((i - 1n))), 3n)))) &&
        pairp(lbls) &&
        (tail(lbls) === null) &&
        al_truthy(xaBeX64PeepLocalLblP(nth(1n, head(lbls)))))
        ? (() => {
          const v = (nzM.get(nth(1n, head(lbls))) ?? null);
          if ((v === null)) {
            return -1n;
          } else {
            return v;
          }
        })()
        : -1n
    );
    const rwInsts = xaBeX64LvRewriteBlk(al_vec_ref(blk, 2n), liveOut, null, null, lblToBid, liveInM, callArityM, retMask, safeSlotMin, nzR);
    return xaBeX64LvEmitBlks(blks, al_wrap((i - 1n)), nb, lblToBid, liveInM, callArityM, retMask, safeSlotMin, nzM, xaAppendFast(lbls, xaAppendFast(rwInsts, acc)));
  }
}

/**
 * Exact 17-bit (16 GPR + RFLAGS) backward liveness and dead-def/copy-retarget optimization over one function's IR,
 * stripping unreferenced local labels inline (preserving `cold-first`), fast-pathing single-block leaf functions,
 * seeding `mv-ret-p` so `raw-mv` and multi-return `no-tc` functions keep `rdx`/`rcx`/`r8` live at `ret`,
 * and using pre-summarized O(1) block fixpoint sweeps for multi-block functions.
 */
export function xaBeX64LivenessOptR3(irList: unknown, refM: unknown, coldFirst: unknown, callArityM: unknown, safeSlotMin: unknown, mvRetP: unknown): unknown {
  if ((irList === null)) {
    return irList;
  } else {
    const sp = xaBeX64LvSplit(irList, refM, coldFirst, 0n, null, null, null, mvRetP, null, new Map());
    const blksRaw = nth(0n, sp);
    const lblToBid = nth(1n, sp);
    const retMask = (al_truthy(nth(2n, sp)) ? 61759n : 61497n);
    if ((blksRaw === null)) {
      return irList;
    } else if (((tail(blksRaw) === null) && (!(al_truthy(al_at(head(blksRaw), 4n)))))) {
      const b0 = head(blksRaw);
      const rev0 = al_vec_ref(b0, 2n);
      const lop = (pairp(rev0) ? head(head(rev0)) : -1n);
      const selfJmp = ((al_bool((lop === 7n)) || al_bool((lop === 8n))) && al_bool(lblToBid.has(nth(1n, head(rev0)))));
      if ((!al_truthy(selfJmp))) {
        const rw0 = xaBeX64LvRewriteBlk(rev0, 0n, null, null, lblToBid, null, callArityM, retMask, safeSlotMin, -1n);
        return xaAppendFast(al_vec_ref(b0, 1n), rw0);
      } else {
        const blks = xaBeX64LvPrepBlks(blksRaw, lblToBid, callArityM, retMask, null);
        const liveInM = xaBeX64LvSolve(blks, 1n);
        if ((liveInM === null)) {
          return irList;
        } else {
          return xaBeX64LvEmitBlks(blks, 0n, 1n, lblToBid, liveInM, callArityM, retMask, safeSlotMin, null, null);
        }
      }
    } else {
      const blks = xaBeX64LvPrepBlks(blksRaw, lblToBid, callArityM, retMask, null);
      const nb = al_len(blks);
      const liveInM = xaBeX64LvSolve(blks, nb);
      if ((liveInM === null)) {
        return irList;
      } else {
        const nzM = ((nb > 1n) ? xaBeX64LvNzLbls(blks, 0n, nb, new Map()) : null);
        return xaBeX64LvEmitBlks(blks, al_wrap((nb - 1n)), nb, lblToBid, liveInM, callArityM, retMask, safeSlotMin, nzM, null);
      }
    }
  }
}

/** Backwards-compatible 5-argument liveness pass entry point (`mv-ret-p` inferred from TC ops only). */
export function xaBeX64LivenessOptR2(irList: unknown, refM: unknown, coldFirst: unknown, callArityM: unknown, safeSlotMin: unknown): unknown {
  return xaBeX64LivenessOptR3(irList, refM, coldFirst, callArityM, safeSlotMin, null);
}

/** Backwards-compatible 4-argument liveness pass entry point (spill-cache promotion disabled). */
export function xaBeX64LivenessOptEx(irList: unknown, refM: unknown, coldFirst: unknown, callArityM: unknown): unknown {
  return xaBeX64LivenessOptR2(irList, refM, coldFirst, callArityM, null);
}

/** Backwards-compatible 1-argument liveness pass entry point. */
export function xaBeX64LivenessOpt(irList: unknown): unknown {
  return xaBeX64LivenessOptEx(irList, null, null, null);
}

/** Copy the unchanged run up to `stop` onto the reversed edited prefix, only when an edit needs it. */
// local
function xaBeX64BrFlush(xs: unknown, stop: unknown, acc: unknown): unknown {
  if (al_eq(xs, stop)) {
    return acc;
  } else {
    return xaBeX64BrFlush(tail(xs), stop, cons(head(xs), acc));
  }
}

/**
 * Trim exposed fallthrough branches, sharing the untouched suffix. `prev` is the last emitted instruction,
 * whether it lives in the pending original run or the already edited prefix.
 */
// local
function xaBeX64BrCleanLoop(xs: unknown, pending: unknown, prev: unknown, hasLj: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return cons(xaRevPrepend(acc, pending), hasLj);
  } else {
    const ins = head(xs);
    const r1 = tail(xs);
    switch (head(ins)) {
      case 5n:
      {
        const dst = nth(2n, ins);
        if (al_truthy(xaBeX64PeepLeadingLblP(r1, dst))) {
          return xaBeX64BrCleanLoop(r1, r1, prev, hasLj, xaBeX64BrFlush(pending, xs, acc));
        } else if ((pairp(r1) &&
          (caar(r1) === 7n) &&
          al_truthy(xaBeX64PeepLocalLblP(head(tail(head(r1))))) &&
          al_truthy(xaBeX64PeepLeadingLblP(tail(r1), dst)))) {
          const dst2 = head(tail(head(r1)));
          const rest = tail(r1);
          const pre = xaBeX64BrFlush(pending, xs, acc);
          if (al_truthy(xaBeX64PeepLeadingLblP(rest, dst2))) {
            return xaBeX64BrCleanLoop(rest, rest, prev, hasLj, pre);
          } else {
            const j = [5n, xaBeX64InvertCc(head(tail(ins))), dst2];
            return xaBeX64BrCleanLoop(rest, rest, j, hasLj, cons(j, pre));
          }
        } else {
          return xaBeX64BrCleanLoop(r1, pending, ins, hasLj, acc);
        }
      }
      case 7n:
      {
        const dst = head(tail(ins));
        if (al_truthy(xaBeX64PeepLeadingLblP(r1, dst))) {
          return xaBeX64BrCleanLoop(r1, r1, prev, hasLj, xaBeX64BrFlush(pending, xs, acc));
        } else if ((pairp(prev) &&
          (head(prev) === 5n) &&
          al_truthy(xaBeX64PeepLocalLblP(dst)) &&
          al_truthy(xaBeX64PeepLeadingLblP(r1, nth(2n, prev))))) {
          const j = [5n, xaBeX64InvertCc(head(tail(prev))), dst];
          const pre = xaBeX64BrFlush(pending, xs, acc);
          return xaBeX64BrCleanLoop(r1, r1, j, hasLj, cons(j, tail(pre)));
        } else {
          return xaBeX64BrCleanLoop(r1, pending, ins, (al_truthy(hasLj) ? hasLj : xaBeX64PeepLocalLblP(dst)), acc);
        }
      }
      default:
      {
        return xaBeX64BrCleanLoop(r1, pending, ins, hasLj, acc);
      }
    }
  }
}

/** Return `(cleaned-ir . has-local-jmp)` to let the caller skip stub analysis on straight-line code. */
// local
function xaBeX64BrClean(ir: unknown): unknown {
  return xaBeX64BrCleanLoop(ir, ir, null, null, null);
}

/** Scan IR to count direct branch refs to local labels, detect fallthrough/aliased labels, and mark indirect targets. */
export function xaBeX64StubScan(xs: unknown, prevTermP: unknown, refCnt: unknown, fallM: unknown, badM: unknown): unknown {
  if ((xs === null)) {
    return [refCnt, fallM, badM];
  } else {
    const ins = head(xs);
    const r1 = tail(xs);
    const op = head(ins);
    switch (op) {
      case 0n:
      {
        const l = nth(1n, ins);
        const nextLbl = (pairp(r1) && al_bool((head(head(r1)) === 0n)));
        const fm1 = (((!al_truthy(prevTermP)) || al_truthy(nextLbl)) ? mapPut(fallM, l, true) : fallM);
        return xaBeX64StubScan(r1, null, refCnt, fm1, badM);
      }
      case 5n:
      case 6n:
      {
        const l = nth(2n, ins);
        const c = (refCnt.get(l) ?? null);
        return xaBeX64StubScan(r1, null, mapPut(refCnt, l, ((c === null) ? 1n : al_wrap((c + 1n)))), fallM, badM);
      }
      case 7n:
      case 8n:
      {
        const l = nth(1n, ins);
        const c = (refCnt.get(l) ?? null);
        return xaBeX64StubScan(r1, true, mapPut(refCnt, l, ((c === null) ? 1n : al_wrap((c + 1n)))), fallM, badM);
      }
      case 21n:
      case 60n:
      {
        return xaBeX64StubScan(r1, true, refCnt, fallM, badM);
      }
      case 15n:
      case 16n:
      {
        return xaBeX64StubScan(r1, null, refCnt, fallM, mapPut(badM, nth(2n, ins), true));
      }
      case 17n:
      case 47n:
      {
        return xaBeX64StubScan(r1, null, refCnt, fallM, mapPut(badM, nth(1n, ins), true));
      }
      default:
      {
        return xaBeX64StubScan(r1, null, refCnt, fallM, badM);
      }
    }
  }
}

/** Extract a 1..4-instruction straight-line stub body followed by `(7 tgt)`, returning `(cons body tgt)` or nil. */
export function xaBeX64StubBody(xs: unknown, k: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else {
    const ins = head(xs);
    const op = head(ins);
    if (((op === 7n) && (k > 0n))) {
      return cons(reverse(acc), nth(1n, ins));
    } else if (((k >= 4n) ||
      (op === 0n) ||
      (op === 5n) ||
      (op === 6n) ||
      (op === 7n) ||
      (op === 8n) ||
      (op === 9n) ||
      (op === 21n) ||
      (op === 51n) ||
      (op === 191n) ||
      (op === 59n) ||
      (op === 60n) ||
      (op === 75n) ||
      (op === 186n))) {
      return null;
    } else {
      return xaBeX64StubBody(tail(xs), al_wrap((k + 1n)), cons(ins, acc));
    }
  }
}

/**
 * Find possible hoistable stubs before allocating the full reference and fallthrough tables.
 * A stub must follow a terminator, cannot alias the next label, and ends in a local direct jump.
 */
// local
function xaBeX64StubCandidates(xs: unknown, prevTerm: unknown, keepLbl: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const ins = head(xs);
    const rest = tail(xs);
    const op = head(ins);
    switch (op) {
      case 0n:
      {
        const l = head(tail(ins));
        const sb = (
          (al_truthy(prevTerm) && al_truthy(xaBeX64PeepLocalLblP(l)) && (!(al_equal(l, keepLbl))))
            ? xaBeX64StubBody(rest, 0n, null)
            : null
        );
        const dst = (al_truthy(sb) ? tail(sb) : null);
        return xaBeX64StubCandidates(rest, null, keepLbl, (
          (al_truthy(sb) &&
            al_truthy(xaBeX64PeepLocalLblP(dst)) &&
            (!(al_equal(l, dst))) &&
            (!(al_equal(dst, keepLbl))))
            ? cons(cons(l, sb), acc)
            : acc
        ));
      }
      case 7n:
      case 8n:
      case 21n:
      case 60n:
      {
        return xaBeX64StubCandidates(rest, true, keepLbl, acc);
      }
      default:
      {
        return xaBeX64StubCandidates(rest, null, keepLbl, acc);
      }
    }
  }
}

/**
 * Select stubs with one destination predecessor and neither fallthrough nor address-taken aliases.
 * Process them in source order so conflicting candidates keep the original winner.
 */
// local
function xaBeX64StubCollect(cands: unknown, refCnt: unknown, fallM: unknown, badM: unknown, dropM: unknown, redirM: unknown, spliceM: unknown, usedM: unknown): unknown {
  if ((cands === null)) {
    return [dropM, redirM, spliceM];
  } else {
    const entry = head(cands);
    const ls = head(entry);
    const sb = tail(entry);
    const lt = tail(sb);
    const sc = (refCnt.get(ls) ?? null);
    if (((!(sc === null)) &&
      (sc >= 1n) &&
      al_equal((refCnt.get(lt) ?? null), 1n) &&
      (!fallM.has(ls)) &&
      (!badM.has(ls)) &&
      (!usedM.has(ls)) &&
      (!fallM.has(lt)) &&
      (!badM.has(lt)) &&
      (!usedM.has(lt)))) {
      return xaBeX64StubCollect(tail(cands), refCnt, fallM, badM, mapPut(dropM, ls, true), mapPut(redirM, ls, lt), mapPut(spliceM, lt, head(sb)), mapPut(mapPut(usedM, ls, true), lt, true));
    } else {
      return xaBeX64StubCollect(tail(cands), refCnt, fallM, badM, dropM, redirM, spliceM, usedM);
    }
  }
}

/** Skip a dropped stub's instructions up through its terminating `(7 tgt)`. */
export function xaBeX64StubSkip(xs: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if ((head(head(xs)) === 7n)) {
    return tail(xs);
  } else {
    return xaBeX64StubSkip(tail(xs));
  }
}

/** Apply single-predecessor stub hoisting: drop hoisted stubs, redirect branches to `L_tgt`, and splice body at `L_tgt`. */
export function xaBeX64StubRewrite(xs: unknown, dropM: unknown, redirM: unknown, spliceM: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const ins = head(xs);
    const op = head(ins);
    if (((op === 0n) && dropM.has(nth(1n, ins)))) {
      return xaBeX64StubRewrite(xaBeX64StubSkip(tail(xs)), dropM, redirM, spliceM, acc);
    } else if (((op === 0n) && spliceM.has(nth(1n, ins)))) {
      return xaBeX64StubRewrite(tail(xs), dropM, redirM, spliceM, xaRevPrepend((spliceM.get(nth(1n, ins)) ?? null), cons(ins, acc)));
    } else if ((((op === 5n) || (op === 6n)) && redirM.has(nth(2n, ins)))) {
      return xaBeX64StubRewrite(tail(xs), dropM, redirM, spliceM, cons([op, nth(1n, ins), (redirM.get(nth(2n, ins)) ?? null)], acc));
    } else if ((((op === 7n) || (op === 8n)) && redirM.has(nth(1n, ins)))) {
      return xaBeX64StubRewrite(tail(xs), dropM, redirM, spliceM, cons([op, (redirM.get(nth(1n, ins)) ?? null)], acc));
    } else {
      return xaBeX64StubRewrite(tail(xs), dropM, redirM, spliceM, cons(ins, acc));
    }
  }
}

/**
 * Collect branch/address references and the only label shapes that may need CFG cleanup.
 * Keep candidate trampolines until all RIP-relative references are known, including forward ones.
 */
// local
function xaBeX64DdbIndex(xs: unknown, afterTerm: unknown, allM: unknown, addrM: unknown, dead: unknown, tramps: unknown): unknown {
  if ((xs === null)) {
    return [allM, addrM, dead, tramps];
  } else {
    const ins = head(xs);
    const rest = tail(xs);
    const op = head(ins);
    switch (op) {
      case 0n:
      {
        const l = nth(1n, ins);
        if (al_truthy(xaBeX64PeepLocalLblP(l))) {
          const next = ((rest === null) ? null : head(rest));
          const dst = ((pairp(next) && (head(next) === 7n)) ? nth(1n, next) : null);
          return xaBeX64DdbIndex(rest, afterTerm, allM, addrM, ((al_truthy(afterTerm) && (!allM.has(l))) ? cons(l, dead) : dead), (
            ((!(dst === null)) && al_truthy(xaBeX64PeepLocalLblP(dst)) && (!(al_equal(l, dst))))
              ? mapPut(tramps, l, dst)
              : tramps
          ));
        } else {
          return xaBeX64DdbIndex(rest, null, allM, addrM, dead, tramps);
        }
      }
      case 5n:
      case 6n:
      case 7n:
      case 8n:
      case 15n:
      case 16n:
      case 17n:
      case 47n:
      {
        const l = (((op === 5n) || (op === 6n) || (op === 15n) || (op === 16n)) ? nth(2n, ins) : nth(1n, ins));
        const locP = xaBeX64PeepLocalLblP(l);
        const all1 = ((al_truthy(locP) && (!allM.has(l))) ? mapPut(allM, l, true) : allM);
        const addr1 = (
          (al_truthy(locP) &&
            ((op === 15n) || (op === 16n) || (op === 17n) || (op === 47n)) &&
            (!addrM.has(l)))
            ? mapPut(addrM, l, true)
            : addrM
        );
        const dead1 = (
          (al_truthy(afterTerm) && ((dead === null) || (!(al_eq(head(dead), sym("unlabeled-dead"))))))
            ? cons(sym("unlabeled-dead"), dead)
            : dead
        );
        return xaBeX64DdbIndex(rest, (al_bool((op === 7n)) || al_bool((op === 8n))), all1, addr1, dead1, tramps);
      }
      case 21n:
      case 60n:
      case 75n:
      {
        return xaBeX64DdbIndex(rest, true, allM, addrM, (
          (al_truthy(afterTerm) && ((dead === null) || (!(al_eq(head(dead), sym("unlabeled-dead"))))))
            ? cons(sym("unlabeled-dead"), dead)
            : dead
        ), tramps);
      }
      case 51n:
      case 191n:
      {
        return xaBeX64DdbIndex(rest, afterTerm, allM, addrM, dead, tramps);
      }
      default:
      {
        return xaBeX64DdbIndex(rest, null, allM, addrM, (
          (al_truthy(afterTerm) && ((dead === null) || (!(al_eq(head(dead), sym("unlabeled-dead"))))))
            ? cons(sym("unlabeled-dead"), dead)
            : dead
        ), tramps);
      }
    }
  }
}

/**
 * xa-be-x64-ddb-index with each referenced fixnum label of `lo..hi` marked in slot `l - lo` of `sb` (filled in place)
 * instead of `all-m`, which keeps every other referenced label; returns `(list all-m addr-m dead tramps sb)`.
 */
// local
/** @unique sb: !i64-vec */
function xaBeX64DdbIndexBs(xs: unknown, afterTerm: unknown, allM: unknown, sb: bigint[], lo: bigint, hi: bigint, addrM: unknown, dead: unknown, tramps: unknown): unknown {
  if ((xs === null)) {
    return [allM, addrM, dead, tramps, sb];
  } else {
    const ins = head(xs);
    const rest = tail(xs);
    const op = head(ins);
    switch (op) {
      case 0n:
      {
        const l = nth(1n, ins);
        if (al_truthy(xaBeX64PeepLocalLblP(l))) {
          const next = ((rest === null) ? null : head(rest));
          const dst = ((pairp(next) && (head(next) === 7n)) ? nth(1n, next) : null);
          const dead1 = (
            (al_truthy(afterTerm) &&
              (!(al_truthy((
                (numberp(l) && (l >= lo) && (l <= hi))
                  ? al_bool((al_vec_ref(sb, al_wrap((l - lo))) === 1n))
                  : al_bool(allM.has(l))
              )))))
              ? cons(l, dead)
              : dead
          );
          return xaBeX64DdbIndexBs(rest, afterTerm, allM, sb, lo, hi, addrM, dead1, (
            ((!(dst === null)) && al_truthy(xaBeX64PeepLocalLblP(dst)) && (!(al_equal(l, dst))))
              ? mapPut(tramps, l, dst)
              : tramps
          ));
        } else {
          return xaBeX64DdbIndexBs(rest, null, allM, sb, lo, hi, addrM, dead, tramps);
        }
      }
      case 5n:
      case 6n:
      case 7n:
      case 8n:
      case 15n:
      case 16n:
      case 17n:
      case 47n:
      {
        const l = (((op === 5n) || (op === 6n) || (op === 15n) || (op === 16n)) ? nth(2n, ins) : nth(1n, ins));
        const termP = (al_bool((op === 7n)) || al_bool((op === 8n)));
        const dead1 = (
          (al_truthy(afterTerm) && ((dead === null) || (!(al_eq(head(dead), sym("unlabeled-dead"))))))
            ? cons(sym("unlabeled-dead"), dead)
            : dead
        );
        const addrM1 = (
          ((op === 15n) || (op === 16n) || (op === 17n) || (op === 47n))
            ? ((al_truthy(xaBeX64PeepLocalLblP(l)) && (!addrM.has(l))) ? mapPut(addrM, l, true) : addrM)
            : addrM
        );
        if ((numberp(l) && (l >= lo) && (l <= hi))) {
          return xaBeX64DdbIndexBs(rest, termP, allM, i64VecSet(sb, al_wrap((l - lo)), 1n), lo, hi, addrM1, dead1, tramps);
        } else {
          return xaBeX64DdbIndexBs(rest, termP, ((al_truthy(xaBeX64PeepLocalLblP(l)) && (!allM.has(l))) ? mapPut(allM, l, true) : allM), sb, lo, hi, addrM1, dead1, tramps);
        }
      }
      case 21n:
      case 60n:
      case 75n:
      {
        return xaBeX64DdbIndexBs(rest, true, allM, sb, lo, hi, addrM, (
          (al_truthy(afterTerm) && ((dead === null) || (!(al_eq(head(dead), sym("unlabeled-dead"))))))
            ? cons(sym("unlabeled-dead"), dead)
            : dead
        ), tramps);
      }
      case 51n:
      case 191n:
      {
        return xaBeX64DdbIndexBs(rest, afterTerm, allM, sb, lo, hi, addrM, dead, tramps);
      }
      default:
      {
        return xaBeX64DdbIndexBs(rest, null, allM, sb, lo, hi, addrM, (
          (al_truthy(afterTerm) && ((dead === null) || (!(al_eq(head(dead), sym("unlabeled-dead"))))))
            ? cons(sym("unlabeled-dead"), dead)
            : dead
        ), tramps);
      }
    }
  }
}

/** Marks the fixnum labels of `ks` within `lo..hi` in `sb` (the jump-table seed labels of xa-be-x64-ddb-index-bs). */
// local
/** @unique sb: !i64-vec, -> !i64-vec */
function xaBeX64DdbSeedBits(ks: unknown, sb: bigint[], lo: bigint, hi: bigint): bigint[] {
  if ((ks === null)) {
    return sb;
  } else if (al_truthy((() => {
    const k = head(ks);
    return (numberp(k) && (al_bool((k >= lo)) && al_bool((k <= hi))));
  })())) {
    return xaBeX64DdbSeedBits(tail(ks), i64VecSet(sb, al_wrap((head(ks) - lo)), 1n), lo, hi);
  } else {
    return xaBeX64DdbSeedBits(tail(ks), sb, lo, hi);
  }
}

/** xa-be-x64-ddb-unreferenced-p over the referenced set of xa-be-x64-ddb-index-bs (`sb` for `lo..hi`, else `refs`). */
export function xaBeX64DdbUnreferencedBsP(candidates: unknown, refs: unknown, sb: unknown, lo: unknown, hi: unknown): unknown {
  if ((candidates === null)) {
    return null;
  } else if (al_truthy((() => {
    const c = head(candidates);
    return al_bool((!(al_truthy((
      (numberp(c) && (c >= lo) && (c <= hi))
        ? al_bool((al_vec_ref(sb, al_wrap((c - lo))) === 1n))
        : al_bool(refs.has(c))
    )))));
  })())) {
    return true;
  } else {
    return xaBeX64DdbUnreferencedBsP(tail(candidates), refs, sb, lo, hi);
  }
}

/** If every candidate is referenced, no local block can trigger dead-block reachability. */
// local
function xaBeX64DdbUnreferencedP(candidates: unknown, refs: unknown): unknown {
  if ((candidates === null)) {
    return null;
  } else if ((!refs.has(head(candidates)))) {
    return true;
  } else {
    return xaBeX64DdbUnreferencedP(tail(candidates), refs);
  }
}

/** True if any label in `lbls` is non-local or present in `root-m` (jump-table target or address-taken handler). */
export function xaBeX64DdbRootLblsP(lbls: unknown, rootM: unknown): unknown {
  if ((lbls === null)) {
    return null;
  } else if (al_truthy((() => {
    const l = nth(1n, head(lbls));
    return (al_bool((!al_truthy(xaBeX64PeepLocalLblP(l)))) || al_bool(rootM.has(l)));
  })())) {
    return true;
  } else {
    return xaBeX64DdbRootLblsP(tail(lbls), rootM);
  }
}

/**
 * Seed BFS worklist and reachable `!map` with entry block 0 plus all non-local/data-ref/address-taken root blocks,
 * then run `xa-be-x64-ddb-bfs` directly to keep `reach` uniquely owned (`!map`).
 */
/** @unique reach: !map */
export function xaBeX64DdbSeed(blks: unknown, i: unknown, nb: unknown, rootM: unknown, l2b: unknown, work: unknown, reach: ReadonlyMap<unknown, unknown>): unknown {
  if ((i >= nb)) {
    return xaBeX64DdbBfs(blks, nb, l2b, work, reach);
  } else if (((i === 0n) || al_truthy(xaBeX64DdbRootLblsP(al_at(al_vec_ref(blks, i), 1n), rootM)))) {
    return xaBeX64DdbSeed(blks, al_wrap((i + 1n)), nb, rootM, l2b, cons(i, work), mapPut(reach, i, true));
  } else {
    return xaBeX64DdbSeed(blks, al_wrap((i + 1n)), nb, rootM, l2b, work, reach);
  }
}

/** Iterative BFS over local CFG edges computing the exact `!map` of reachable block ids. */
/** @unique reach: !map */
export function xaBeX64DdbBfs(blks: unknown, nb: unknown, l2b: unknown, work: unknown, reach: ReadonlyMap<unknown, unknown>): unknown {
  if ((work === null)) {
    return reach;
  } else {
    const bid = head(work);
    const b = al_vec_ref(blks, bid);
    return xaBeX64DdbBfsIns(al_at(b, 2n), al_at(b, 3n), al_wrap((bid + 1n)), blks, nb, l2b, tail(work), reach);
  }
}

/** Walks one block's reversed instructions pushing unseen local branch/jump targets onto BFS `work` and `!map` `reach`. */
// local
/** @unique reach: !map */
function xaBeX64DdbBfsIns(revIns: unknown, ftP: unknown, ftId: unknown, blks: unknown, nb: unknown, l2b: unknown, work: unknown, reach: ReadonlyMap<unknown, unknown>): unknown {
  if ((revIns === null)) {
    if ((al_truthy(ftP) && (ftId < nb) && (!reach.has(ftId)))) {
      return xaBeX64DdbBfs(blks, nb, l2b, cons(ftId, work), mapPut(reach, ftId, true));
    } else {
      return xaBeX64DdbBfs(blks, nb, l2b, work, reach);
    }
  } else {
    const ins = head(revIns);
    const op = head(ins);
    const tgt = (((op === 5n) || (op === 6n)) ? nth(2n, ins) : (((op === 7n) || (op === 8n)) ? nth(1n, ins) : null));
    const tbid = ((tgt === null) ? null : (l2b.get(tgt) ?? null));
    if (((!(tbid === null)) && (!reach.has(tbid)))) {
      return xaBeX64DdbBfsIns(tail(revIns), ftP, ftId, blks, nb, l2b, cons(tbid, work), mapPut(reach, tbid, true));
    } else {
      return xaBeX64DdbBfsIns(tail(revIns), ftP, ftId, blks, nb, l2b, work, reach);
    }
  }
}

/**
 * Emit reachable blocks back into a flat x86-64 IR list, keeping any bare `(51)` alignment directive
 * that `lv-split` separated immediately before a reachable block header.
 */
export function xaBeX64DdbEmit(blks: unknown, i: unknown, nb: unknown, reach: unknown, acc: unknown): unknown {
  if ((i >= nb)) {
    return reverse(acc);
  } else if (reach.has(i)) {
    const b = al_vec_ref(blks, i);
    const __th_1 = acc;
    const __th_2 = xaRevPrepend(al_at(b, 1n), __th_1);
    const __th_3 = xaRevPrepend(reverse(al_at(b, 2n)), __th_2);
    return xaBeX64DdbEmit(blks, al_wrap((i + 1n)), nb, reach, __th_3);
  } else if (((al_wrap((i + 1n)) < nb) &&
    reach.has(al_wrap((i + 1n))) &&
    al_truthy((() => {
      const b = al_vec_ref(blks, i);
      return (
        al_bool((al_at(b, 1n) === null)) &&
        (al_equal(al_at(b, 2n), [[51n]]) || al_equal(al_at(b, 2n), [[191n]]))
      );
    })()))) {
    return xaBeX64DdbEmit(blks, al_wrap((i + 1n)), nb, reach, cons(head(al_at(al_vec_ref(blks, i), 2n)), acc));
  } else {
    return xaBeX64DdbEmit(blks, al_wrap((i + 1n)), nb, reach, acc);
  }
}

/** Exclude address-taken trampoline labels and caller-supplied roots from threading. */
// local
function xaBeX64DdbPruneTramps(labels: unknown, rootM: unknown, tramps: unknown): unknown {
  if ((labels === null)) {
    return tramps;
  } else {
    const l = head(labels);
    return xaBeX64DdbPruneTramps(tail(labels), rootM, (rootM.has(l) ? mapDel(tramps, l) : tramps));
  }
}

/** Resolve local trampoline chain `L -> tramp-m[L] -> ...` with bounded fuel (safe on cycles). */
export function xaBeX64DdbResolve(lbl: unknown, trampM: unknown, fuel: unknown): unknown {
  if (((fuel <= 0n) || (!trampM.has(lbl)))) {
    return lbl;
  } else {
    const nxt = (trampM.get(lbl) ?? null);
    if (al_equal(nxt, lbl)) {
      return lbl;
    } else {
      return xaBeX64DdbResolve(nxt, trampM, al_wrap((fuel - 1n)));
    }
  }
}

/** Rewrite `(5/6 cc L)` and `(7/8 L)` through `tramp-m`, returning `(cons rewritten-ir changed-p)`. */
export function xaBeX64DdbApplyTramps(xs: unknown, trampM: unknown, chg: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return cons(reverse(acc), chg);
  } else {
    const ins = head(xs);
    const op = head(ins);
    if ((((op === 5n) || (op === 6n)) && trampM.has(nth(2n, ins)))) {
      const nt = xaBeX64DdbResolve(nth(2n, ins), trampM, 8n);
      if (al_equal(nt, nth(2n, ins))) {
        return xaBeX64DdbApplyTramps(tail(xs), trampM, chg, cons(ins, acc));
      } else {
        return xaBeX64DdbApplyTramps(tail(xs), trampM, true, cons([op, nth(1n, ins), nt], acc));
      }
    } else if ((((op === 7n) || (op === 8n)) && trampM.has(nth(1n, ins)))) {
      const nt = xaBeX64DdbResolve(nth(1n, ins), trampM, 8n);
      if (al_equal(nt, nth(1n, ins))) {
        return xaBeX64DdbApplyTramps(tail(xs), trampM, chg, cons(ins, acc));
      } else {
        return xaBeX64DdbApplyTramps(tail(xs), trampM, true, cons([op, nt], acc));
      }
    } else {
      return xaBeX64DdbApplyTramps(tail(xs), trampM, chg, cons(ins, acc));
    }
  }
}

/**
 * Thread empty local trampolines and remove unreachable local basic blocks (such as 0-indegree trampolines or dead
 * exits left after branch folding, jump threading, shrink-wrapping, or external-tailcall rewrites) so ACR CFG
 * verification sees no orphan roots and `xa-peephole-o2` leaves no dead trampoline blocks behind.
 */
export function xaBeX64DropDeadBlks(ir: unknown, ref0: unknown): unknown {
  if ((ir === null)) {
    return ir;
  } else {
    const r0 = ((ref0 === null) ? new Map() : ref0);
    const rg = xaBeX64PeepDefLblSpan(ir, 0n, 0n, null);
    const bsP = (al_bool((!(rg === null))) && al_bool((al_wrap((tail(rg) - head(rg))) <= 65535n)));
    const lo = (al_truthy(bsP) ? head(rg) : 0n);
    const hi = (al_truthy(bsP) ? tail(rg) : -1n);
    const idx = (
      al_truthy(bsP)
        ? xaBeX64DdbIndexBs(ir, null, r0, xaBeX64DdbSeedBits(((al_len(r0) === 0n) ? null : mapKeys(r0)), new Array(al_idx(al_wrap((al_wrap((hi - lo)) + 1n)))).fill(0n), lo, hi), lo, hi, r0, null, new Map())
        : xaBeX64DdbIndex(ir, null, r0, r0, null, new Map())
    );
    const tm0 = nth(3n, idx);
    const tm = ((al_len(tm0) === 0n) ? tm0 : xaBeX64DdbPruneTramps(mapKeys(tm0), nth(1n, idx), tm0));
    const tr = ((al_len(tm) === 0n) ? cons(ir, null) : xaBeX64DdbApplyTramps(ir, tm, null, null));
    const ir1 = head(tr);
    if ((!(al_truthy(tail(tr)) ||
      al_truthy((
        al_truthy(bsP)
          ? xaBeX64DdbUnreferencedBsP(nth(2n, idx), nth(0n, idx), nth(4n, idx), lo, hi)
          : xaBeX64DdbUnreferencedP(nth(2n, idx), nth(0n, idx))
      ))))) {
      return ir1;
    } else {
      const sp = xaBeX64LvSplit(ir1, null, null, 0n, null, null, null, null, null, new Map());
      const blksRaw = nth(0n, sp);
      const l2b = nth(1n, sp);
      if ((blksRaw === null)) {
        return ir1;
      } else {
        const blks = xaAirListToVec(blksRaw);
        const nb = al_len(blks);
        const reach = xaBeX64DdbSeed(blks, 0n, nb, nth(1n, idx), l2b, null, new Map());
        if ((al_len(reach) === nb)) {
          return ir1;
        } else {
          return xaBeX64DdbEmit(blks, 0n, nb, reach, null);
        }
      }
    }
  }
}

/** Hoist single-predecessor cold edge stubs into their unique target blocks and collapse exposed fallthrough branches. */
export function xaBeX64PostLvBrClean(ir: unknown, ref0: unknown, coldFirst: unknown, countedP: unknown): unknown {
  const keepLbl = ((pairp(coldFirst) && (head(coldFirst) === 0n)) ? nth(1n, coldFirst) : null);
  const bc1 = xaBeX64BrClean(ir);
  const ir1 = head(bc1);
  const cands = (al_truthy(tail(bc1)) ? xaBeX64StubCandidates(ir1, null, keepLbl, null) : null);
  const ir2 = (
    (cands === null)
      ? ir1
      : (() => {
        const sc = xaBeX64StubScan(ir1, null, new Map(), new Map(), ref0);
        const col = xaBeX64StubCollect(cands, nth(0n, sc), nth(1n, sc), nth(2n, sc), new Map(), new Map(), new Map(), new Map());
        if ((al_len(nth(0n, col)) === 0n)) {
          return ir1;
        } else {
          return head(xaBeX64BrClean(xaBeX64StubRewrite(ir1, nth(0n, col), nth(1n, col), nth(2n, col), null)));
        }
      })()
  );
  return xaBeX64DropDeadBlks(ir2, ((keepLbl === null) ? ref0 : mapPut(((ref0 === null) ? new Map() : ref0), keepLbl, true)));
}

/** Mark an 8-byte aligned range `[off .. off + n - 8]` in `used-m` for dead stack-slot store analysis. */
export function xaBeX64DssMarkSpan(off: unknown, n: unknown, usedM: unknown): unknown {
  if ((n <= 0n)) {
    return usedM;
  } else {
    return xaBeX64DssMarkSpan(al_wrap((off + 8n)), al_wrap((n - 8n)), (usedM.has(off) ? usedM : mapPut(usedM, off, true)));
  }
}

/** Mark the `[rbp - 8q]` save slot of one no-heap-regs header field `q` (`2..6`, `0` = none) in `used-m`. */
// local
function xaBeX64DssNhrQ(q: unknown, usedM: unknown): unknown {
  if (((q >= 2n) && (q <= 6n))) {
    return mapPut(usedM, al_wrap((0n - al_wrap((q << 3n)))), true);
  } else {
    return usedM;
  }
}

/**
 * Mark the `r12`/`r13` save slots a `push-i` no-heap-regs header `0x5A5A5A00 | (q12 << 4) | q13` declares: on an error
 * trap rt_restore_heap_regs reloads `r12`/`r13` from them, so their saves stay live after the epilogue reload is folded.
 */
// local
function xaBeX64DssNhrMark(h: unknown, usedM: unknown): unknown {
  if ((numberp(h) && ((h & -256n) === 1515870720n))) {
    return xaBeX64DssNhrQ((h & 15n), xaBeX64DssNhrQ(((h >> 4n) & 15n), usedM));
  } else {
    return usedM;
  }
}

/**
 * Scan IR for all read/address-taken `[rbp + off]` slots (including the no-heap-regs header save slots, see
 * xa-be-x64-dss-nhr-mark); returns `'bail` if any negative-rbp address escapes or is unaligned.
 */
export function xaBeX64DssScan(xs: unknown, usedM: unknown): unknown {
  if ((xs === null)) {
    return usedM;
  } else {
    const ins = head(xs);
    const op = head(ins);
    switch (op) {
      case 20n:
      {
        return xaBeX64DssScan(tail(xs), xaBeX64DssNhrMark(nth(1n, ins), usedM));
      }
      case 2n:
      case 38n:
      case 135n:
      case 143n:
      case 245n:
      {
        if ((nth(2n, ins) === 5n)) {
          const off = nth(3n, ins);
          if ((off < 0n)) {
            if ((!((off & 7n) === 0n))) {
              return sym("bail");
            } else {
              return xaBeX64DssScan(tail(xs), (usedM.has(off) ? usedM : mapPut(usedM, off, true)));
            }
          } else {
            return xaBeX64DssScan(tail(xs), usedM);
          }
        } else {
          return xaBeX64DssScan(tail(xs), usedM);
        }
      }
      case 95n:
      case 114n:
      {
        if (((nth(2n, ins) === 5n) && (nth(3n, ins) < 0n))) {
          if ((!((nth(3n, ins) & 7n) === 0n))) {
            return sym("bail");
          } else {
            return xaBeX64DssScan(tail(xs), mapPut(usedM, nth(3n, ins), true));
          }
        } else {
          return xaBeX64DssScan(tail(xs), usedM);
        }
      }
      case 81n:
      case 97n:
      case 111n:
      case 126n:
      case 134n:
      case 171n:
      {
        if (((nth(2n, ins) === 5n) && (nth(3n, ins) < 0n))) {
          if ((!((nth(3n, ins) & 7n) === 0n))) {
            return sym("bail");
          } else {
            return xaBeX64DssScan(tail(xs), xaBeX64DssMarkSpan(nth(3n, ins), 16n, usedM));
          }
        } else {
          return xaBeX64DssScan(tail(xs), usedM);
        }
      }
      case 106n:
      case 121n:
      case 127n:
      {
        if (((nth(2n, ins) === 5n) && (nth(3n, ins) < 0n))) {
          if ((!((nth(3n, ins) & 7n) === 0n))) {
            return sym("bail");
          } else {
            return xaBeX64DssScan(tail(xs), xaBeX64DssMarkSpan(nth(3n, ins), 32n, usedM));
          }
        } else {
          return xaBeX64DssScan(tail(xs), usedM);
        }
      }
      case 98n:
      case 151n:
      {
        if (((nth(1n, ins) === 5n) && (nth(2n, ins) < 0n))) {
          if ((!((nth(2n, ins) & 7n) === 0n))) {
            return sym("bail");
          } else {
            return xaBeX64DssScan(tail(xs), xaBeX64DssMarkSpan(nth(2n, ins), 16n, usedM));
          }
        } else {
          return xaBeX64DssScan(tail(xs), usedM);
        }
      }
      case 107n:
      case 122n:
      case 128n:
      {
        if (((nth(1n, ins) === 5n) && (nth(2n, ins) < 0n))) {
          if ((!((nth(2n, ins) & 7n) === 0n))) {
            return sym("bail");
          } else {
            return xaBeX64DssScan(tail(xs), xaBeX64DssMarkSpan(nth(2n, ins), 32n, usedM));
          }
        } else {
          return xaBeX64DssScan(tail(xs), usedM);
        }
      }
      case 39n:
      case 136n:
      case 144n:
      case 96n:
      case 115n:
      {
        if (((nth(1n, ins) === 5n) && (nth(2n, ins) < 0n))) {
          if ((!((nth(2n, ins) & 7n) === 0n))) {
            return sym("bail");
          } else {
            return xaBeX64DssScan(tail(xs), mapPut(usedM, nth(2n, ins), true));
          }
        } else {
          return xaBeX64DssScan(tail(xs), usedM);
        }
      }
      case 14n:
      case 148n:
      {
        if (((nth(2n, ins) === 5n) && (((op === 14n) ? nth(3n, ins) : nth(5n, ins)) < 0n))) {
          return sym("bail");
        } else {
          return xaBeX64DssScan(tail(xs), usedM);
        }
      }
      case 40n:
      case 42n:
      case 44n:
      case 187n:
      case 196n:
      case 197n:
      case 120n:
      case 246n:
      case 247n:
      {
        if ((nth(2n, ins) === 5n)) {
          return sym("bail");
        } else {
          return xaBeX64DssScan(tail(xs), usedM);
        }
      }
      case 41n:
      case 43n:
      case 45n:
      case 188n:
      case 190n:
      case 248n:
      case 72n:
      case 73n:
      case 74n:
      {
        if ((nth(1n, ins) === 5n)) {
          return sym("bail");
        } else {
          return xaBeX64DssScan(tail(xs), usedM);
        }
      }
      case 210n:
      {
        if (((nth(2n, ins) === 5n) || (nth(3n, ins) === 5n))) {
          return sym("bail");
        } else {
          return xaBeX64DssScan(tail(xs), usedM);
        }
      }
      case 211n:
      {
        if (((nth(1n, ins) === 5n) || (nth(2n, ins) === 5n))) {
          return sym("bail");
        } else {
          return xaBeX64DssScan(tail(xs), usedM);
        }
      }
      default:
      {
        return xaBeX64DssScan(tail(xs), usedM);
      }
    }
  }
}

/** Drop stores `(3 5 off r)` / `(142 5 off imm)` to raw/tmp slots strictly below `gc-floor` that are never read. */
export function xaBeX64DssFilter(xs: unknown, gcFloor: unknown, safeSlotMin: unknown, usedM: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const ins = head(xs);
    const op = head(ins);
    if ((((op === 3n) || (op === 142n)) &&
      (nth(1n, ins) === 5n) &&
      al_truthy((() => {
        const off = nth(2n, ins);
        return (al_bool((off < gcFloor)) && (al_bool((off >= safeSlotMin)) && al_bool((!usedM.has(off)))));
      })()))) {
      return xaBeX64DssFilter(tail(xs), gcFloor, safeSlotMin, usedM, acc);
    } else {
      return xaBeX64DssFilter(tail(xs), gcFloor, safeSlotMin, usedM, cons(ins, acc));
    }
  }
}

/** Eliminate dead stores to non-GC raw/scratch stack slots (`off < gc-floor`, `off >= safe-slot-min`) with zero reads. */
export function xaBeX64DeadSlotStores(ir: unknown, fr: unknown, safeSlotMin: unknown, hasFpGetP: unknown): unknown {
  const gcFloor = (al_truthy(xaBeX64FrCountedP(fr)) ? al_wrap((-8n - al_wrap((8n * xaBeX64FrNTot(fr))))) : -8n);
  if ((al_truthy(hasFpGetP) ||
    al_truthy(xaBeX64FrFramelessP(fr)) ||
    (safeSlotMin >= gcFloor) ||
    (al_wrap((0n - xaBeX64FrTotBytes(fr))) >= gcFloor))) {
    return ir;
  } else {
    const usedM = xaBeX64DssScan(ir, new Map());
    if ((al_eq(usedM, sym("bail")) ||
      (!(al_truthy(xaBeX64DssAnyDeadP(ir, gcFloor, safeSlotMin, usedM)))))) {
      return ir;
    } else {
      return xaBeX64DssFilter(ir, gcFloor, safeSlotMin, usedM, null);
    }
  }
}

/** True when some store of `xs` is one `xa-be-x64-dss-filter` drops (so a function without any keeps its list). */
export function xaBeX64DssAnyDeadP(xs: unknown, gcFloor: unknown, safeSlotMin: unknown, usedM: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if (al_truthy((() => {
    const ins = head(xs);
    const op = head(ins);
    return (
      ((op === 3n) || (op === 142n))
        ? (
          (nth(1n, ins) === 5n)
            ? (() => {
              const off = nth(2n, ins);
              return (al_bool((off < gcFloor)) && (al_bool((off >= safeSlotMin)) && al_bool((!usedM.has(off)))));
            })()
            : null
        )
        : null
    );
  })())) {
    return true;
  } else {
    return xaBeX64DssAnyDeadP(tail(xs), gcFloor, safeSlotMin, usedM);
  }
}

/** Drop every lea fact `(d . (s . disp))` of alist `lm` that defines or reads register `r`. */
export function xaBeX64LcseKill(lm: unknown, r: unknown, acc: unknown): unknown {
  if ((lm === null)) {
    return acc;
  } else if (((head(head(lm)) === r) || (head(tail(head(lm))) === r))) {
    return xaBeX64LcseKill(tail(lm), r, acc);
  } else {
    return xaBeX64LcseKill(tail(lm), r, cons(head(lm), acc));
  }
}

/**
 * One pre-scan for the post-forward passes: returns `(list has-align16 lea-cse-worth jmp-targets)`, where
 * lea-cse-worth is true once `n` register-based `lea d, [s + disp]` (d != s, the only shape `xa-be-x64-lea-cse`
 * drops) have been seen and jmp-targets maps every label an unconditional `(7 L)` targets.
 */
export function xaBeX64LlPrescan(xs: unknown, n: unknown, a16: unknown, jm: unknown): unknown {
  if ((xs === null)) {
    return [a16, al_bool((n <= 0n)), jm];
  } else {
    const ins = head(xs);
    const op = head(ins);
    if ((op === 7n)) {
      return xaBeX64LlPrescan(tail(xs), n, a16, mapPut(jm, nth(1n, ins), true));
    } else if (((op === 51n) || (op === 191n))) {
      return xaBeX64LlPrescan(tail(xs), n, true, jm);
    } else if (((op === 14n) &&
      (!(nth(1n, ins) === nth(2n, ins))) &&
      (!(nth(2n, ins) === 4n)) &&
      (!(nth(2n, ins) === 5n)))) {
      return xaBeX64LlPrescan(tail(xs), al_wrap((n - 1n)), a16, jm);
    } else {
      return xaBeX64LlPrescan(tail(xs), n, a16, jm);
    }
  }
}

/**
 * Forward redundant-`lea` elimination over the peepholed IR: `lea d, [s + disp]` is dropped when d already holds
 * exactly s + disp (the same lea executed earlier on every path, with neither d nor s written since). Facts survive
 * fallthrough-only labels and the fallthrough of a jcc, and are dropped at referenced labels, unconditional
 * transfers, calls and any instruction whose GPR writes are not known exactly.
 */
export function xaBeX64LeaCse(xs: unknown, ref: unknown, lm: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const ins = head(xs);
    const op = head(ins);
    const r1 = tail(xs);
    if (((op === 1n) || (op === 2n) || (op === 4n))) {
      return xaBeX64LeaCse(r1, ref, ((lm === null) ? lm : xaBeX64LcseKill(lm, nth(1n, ins), null)), cons(ins, acc));
    } else if ((op === 3n)) {
      return xaBeX64LeaCse(r1, ref, lm, cons(ins, acc));
    } else if ((op === 0n)) {
      return xaBeX64LeaCse(r1, ref, ((ref.has(nth(1n, ins)) || (!(al_truthy(xaBeX64PeepLocalLblP(nth(1n, ins)))))) ? null : lm), cons(ins, acc));
    } else if (al_truthy((() => {
      switch (op) {
        case 5n:
        case 6n:
        case 10n:
        case 13n:
        case 22n:
        case 28n:
        case 51n:
        case 191n:
        case 91n:
        {
          return true;
        }
        default:
        {
          return null;
        }
      }
    })())) {
      return xaBeX64LeaCse(r1, ref, lm, cons(ins, acc));
    } else if ((op === 14n)) {
      const d = nth(1n, ins);
      const b = nth(2n, ins);
      const disp = nth(3n, ins);
      if (((!(d === b)) &&
        (!(b === 4n)) &&
        (!(b === 5n)) &&
        al_truthy((() => {
          const h = xaBeX64PeepAlGet(d, lm);
          return (pairp(h) && (al_bool((head(h) === b)) && al_equal(tail(h), disp)));
        })()))) {
        return xaBeX64LeaCse(r1, ref, lm, acc);
      } else if (((d === b) || (b === 4n) || (b === 5n) || (d === 4n) || (d === 5n))) {
        return xaBeX64LeaCse(r1, ref, xaBeX64LcseKill(lm, d, null), cons(ins, acc));
      } else {
        return xaBeX64LeaCse(r1, ref, cons(cons(d, cons(b, disp)), xaBeX64LcseKill(lm, d, null)), cons(ins, acc));
      }
    } else if (al_truthy((() => {
      switch (op) {
        case 39n:
        case 41n:
        case 43n:
        case 45n:
        case 188n:
        case 190n:
        case 248n:
        case 71n:
        case 96n:
        case 98n:
        case 107n:
        case 115n:
        case 122n:
        case 128n:
        case 136n:
        case 142n:
        case 144n:
        case 150n:
        case 151n:
        {
          return true;
        }
        default:
        {
          return null;
        }
      }
    })())) {
      return xaBeX64LeaCse(r1, ref, lm, cons(ins, acc));
    } else if ((al_truthy(xaBeX64PeepSingleGprDefP(op)) || (op === 163n))) {
      return xaBeX64LeaCse(r1, ref, ((lm === null) ? lm : xaBeX64LcseKill(lm, nth(1n, ins), null)), cons(ins, acc));
    } else if (((op === 76n) || (op === 140n) || (op === 145n))) {
      return xaBeX64LeaCse(r1, ref, ((lm === null) ? lm : xaBeX64LcseKill(lm, nth(2n, ins), null)), cons(ins, acc));
    } else if (al_truthy((() => {
      switch (op) {
        case 79n:
        case 81n:
        case 82n:
        case 83n:
        case 85n:
        case 86n:
        case 87n:
        case 88n:
        case 89n:
        case 90n:
        case 92n:
        case 94n:
        case 95n:
        case 97n:
        case 99n:
        case 100n:
        case 101n:
        case 102n:
        case 105n:
        case 106n:
        case 108n:
        case 109n:
        case 110n:
        case 111n:
        case 112n:
        case 113n:
        case 114n:
        case 116n:
        case 117n:
        case 118n:
        case 119n:
        case 121n:
        case 123n:
        case 124n:
        case 125n:
        case 126n:
        case 127n:
        case 129n:
        case 130n:
        case 131n:
        case 133n:
        case 134n:
        case 152n:
        case 153n:
        case 154n:
        case 155n:
        case 156n:
        case 157n:
        case 158n:
        case 159n:
        case 160n:
        case 161n:
        case 162n:
        case 164n:
        case 165n:
        case 166n:
        case 167n:
        case 168n:
        case 169n:
        case 170n:
        case 171n:
        case 172n:
        case 173n:
        case 174n:
        case 175n:
        case 176n:
        case 179n:
        case 180n:
        case 181n:
        case 184n:
        case 185n:
        case 192n:
        case 193n:
        case 194n:
        case 195n:
        case 196n:
        case 197n:
        case 198n:
        case 199n:
        case 200n:
        case 201n:
        case 202n:
        case 203n:
        case 204n:
        case 205n:
        case 206n:
        case 208n:
        case 209n:
        case 210n:
        case 211n:
        case 212n:
        case 213n:
        case 214n:
        case 215n:
        case 216n:
        case 217n:
        case 218n:
        case 219n:
        case 220n:
        case 221n:
        case 222n:
        case 223n:
        case 224n:
        case 225n:
        case 226n:
        {
          return true;
        }
        default:
        {
          return null;
        }
      }
    })())) {
      return xaBeX64LeaCse(r1, ref, lm, cons(ins, acc));
    } else {
      return xaBeX64LeaCse(r1, ref, null, cons(ins, acc));
    }
  }
}

/** True for the condition codes `xa-be-x64-invert-cc` accepts (integer and overflow/sign flags; never parity). */
export function xaBeX64InvertibleCcP(cc: unknown): unknown {
  return (
    stringp(cc) &&
    (
      al_equal(cc, "e") ||
      (
        al_equal(cc, "ne") ||
        (
          al_equal(cc, "l") ||
          (
            al_equal(cc, "ge") ||
            (
              al_equal(cc, "le") ||
              (
                al_equal(cc, "g") ||
                (
                  al_equal(cc, "b") ||
                  (
                    al_equal(cc, "ae") ||
                    (
                      al_equal(cc, "be") ||
                      (
                        al_equal(cc, "a") ||
                        (al_equal(cc, "o") || (al_equal(cc, "no") || (al_equal(cc, "s") || al_equal(cc, "ns"))))
                      )
                    )
                  )
                )
              )
            )
          )
        )
      )
    )
  );
}

/**
 * True for straight-line ops a moved or duplicated loop test or return block may contain: anything but a label,
 * branch, call, return, pause, syscall, data or alignment directive.
 */
export function xaBeX64RotPlainOpP(op: unknown): unknown {
  switch (op) {
    case 0n:
    case 5n:
    case 6n:
    case 7n:
    case 8n:
    case 9n:
    case 21n:
    case 46n:
    case 47n:
    case 48n:
    case 49n:
    case 50n:
    case 51n:
    case 191n:
    case 53n:
    case 59n:
    case 60n:
    case 75n:
    case 186n:
    {
      return null;
    }
    default:
    {
      return true;
    }
  }
}

/**
 * Parse a loop-header test right after its label: 1..12 straight-line instructions, one `(5 cc E)` exit with an
 * invertible integer cc to a local label, then the body's local label `(0 B1)`. Returns
 * `(list rev-code cc E B1 rest)` (rest follows the `(0 B1)`), or nil.
 */
export function xaBeX64RotHdr(xs: unknown, k: unknown, acc: unknown): unknown {
  if (((xs === null) || (k > 12n))) {
    return null;
  } else {
    const ins = head(xs);
    const op = head(ins);
    if (((op === 5n) &&
      (k > 0n) &&
      al_truthy(xaBeX64InvertibleCcP(nth(1n, ins))) &&
      al_truthy(xaBeX64PeepLocalLblP(nth(2n, ins))) &&
      pairp(tail(xs)) &&
      (head(head(tail(xs))) === 0n) &&
      al_truthy(xaBeX64PeepLocalLblP(nth(1n, head(tail(xs))))) &&
      (!(al_equal(nth(1n, head(tail(xs))), nth(2n, ins)))))) {
      return [acc, nth(1n, ins), nth(2n, ins), nth(1n, head(tail(xs))), tail(tail(xs))];
    } else if (al_truthy(xaBeX64RotPlainOpP(op))) {
      return xaBeX64RotHdr(tail(xs), al_wrap((k + 1n)), cons(ins, acc));
    } else {
      return null;
    }
  }
}

/**
 * Scan the hot remainder `xs` (stopping at `cold-first`) for the LAST unconditional back edge `(7 h)`, counting
 * calls before it. Returns `(list idx calls-before)` for that jump, or nil when there is none.
 */
export function xaBeX64RotLastBack(xs: unknown, h: unknown, coldFirst: unknown, i: unknown, calls: unknown, best: unknown): unknown {
  if (((xs === null) ||
    (pairp(coldFirst) && al_eq(head(head(xs)), head(coldFirst)) && al_equal(head(xs), coldFirst)))) {
    return best;
  } else {
    const ins = head(xs);
    const op = head(ins);
    if (((op === 7n) && al_equal(nth(1n, ins), h))) {
      return xaBeX64RotLastBack(tail(xs), h, coldFirst, al_wrap((i + 1n)), calls, [i, calls]);
    } else if (((op === 9n) || (op === 59n))) {
      return xaBeX64RotLastBack(tail(xs), h, coldFirst, al_wrap((i + 1n)), al_wrap((calls + 1n)), best);
    } else {
      return xaBeX64RotLastBack(tail(xs), h, coldFirst, al_wrap((i + 1n)), calls, best);
    }
  }
}

/** Split `xs` after `n` elements, returning `(cons reversed-prefix suffix)`. */
export function xaBeX64RotSplit(xs: unknown, n: unknown, acc: unknown): unknown {
  if (((n <= 0n) || (xs === null))) {
    return cons(acc, xs);
  } else {
    return xaBeX64RotSplit(tail(xs), al_wrap((n - 1n)), cons(head(xs), acc));
  }
}

/** True when the last emitted instruction `(car acc)` can fall through into what follows it. */
export function xaBeX64RotFallsP(acc: unknown): unknown {
  if ((acc === null)) {
    return true;
  } else {
    const op = head(head(acc));
    return al_bool((!((op === 7n) || (op === 8n) || (op === 21n) || (op === 60n))));
  }
}

/**
 * Turn the reversed loop body `rev` into forward order, replacing every other latch `(7 h)` by the inverted test copy
 * `test; j!cc B1; jmp E` (`rtest` is the reversed test code), so no iteration pays a jump to the bottom test plus the
 * jump back.
 */
export function xaBeX64RotLatches(rev: unknown, h: unknown, rtest: unknown, invCc: unknown, b1: unknown, eLbl: unknown, acc: unknown): unknown {
  if ((rev === null)) {
    return acc;
  } else if (((head(head(rev)) === 7n) && al_equal(nth(1n, head(rev)), h))) {
    return xaBeX64RotLatches(tail(rev), h, rtest, invCc, b1, eLbl, xaRevPrepend(rtest, cons([5n, invCc, b1], cons([7n, eLbl], acc))));
  } else {
    return xaBeX64RotLatches(tail(rev), h, rtest, invCc, b1, eLbl, cons(head(rev), acc));
  }
}

/**
 * Rotate aligned loops of the forward-peepholed IR (before liveness) so their exit test sits at the bottom:
 *   [P] (51) H: test; jcc E; B1: body; jmp H          ->  [P] [jmp H] (51) B1: body; H: test; j!cc B1; jmp E
 * Every CFG edge is kept (H's exit and fallthrough edges become the inverted jcc and the explicit jmp E; the old
 * fallthrough into H becomes jmp H), so the back-edge jmp disappears from every iteration and the 16-byte padding
 * now follows an unconditional jump instead of executing on loop entry. Other latches `jmp H` inside the body get
 * their own copy of a test of at most 6 instructions (`test; j!cc B1; jmp E`). Loops whose body (up to the last back
 * edge) contains a call are not rotated and lose their alignment padding, which only costs NOPs there. Only the hot
 * region (before `cold-first`) is searched for back edges. Returns `(cons ir referenced-label-map)`.
 */
export function xaBeX64RotateLoops(xs: unknown, ref: unknown, coldFirst: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return cons(reverse(acc), ref);
  } else if (((head(head(xs)) === 51n) &&
    pairp(tail(xs)) &&
    (head(head(tail(xs))) === 0n) &&
    al_truthy(xaBeX64PeepLocalLblP(nth(1n, head(tail(xs))))))) {
    const h = nth(1n, head(tail(xs)));
    const hdr = xaBeX64RotHdr(tail(tail(xs)), 0n, null);
    const scanFrom = ((hdr === null) ? tail(tail(xs)) : nth(4n, hdr));
    const lb = xaBeX64RotLastBack(scanFrom, h, coldFirst, 0n, 0n, null);
    if (((!(lb === null)) && (nth(1n, lb) > 0n))) {
      return xaBeX64RotateLoops(tail(xs), ref, coldFirst, acc);
    } else if (((hdr === null) || (lb === null))) {
      return xaBeX64RotateLoops(tail(xs), ref, coldFirst, cons(head(xs), acc));
    } else {
      const cc = nth(1n, hdr);
      const eLbl = nth(2n, hdr);
      const b1 = nth(3n, hdr);
      const sp = xaBeX64RotSplit(nth(4n, hdr), nth(0n, lb), null);
      const tail_2 = tail(tail(sp));
      const acc1 = (al_truthy(xaBeX64RotFallsP(acc)) ? cons([7n, h], acc) : acc);
      const acc2 = cons([0n, b1], cons([51n], acc1));
      const inv = xaBeX64InvertCc(cc);
      const body = (
        al_truthy(xaBeX64ListLongerP(nth(0n, hdr), 6n))
          ? reverse(head(sp))
          : xaBeX64RotLatches(head(sp), h, nth(0n, hdr), inv, b1, eLbl, null)
      );
      const moved = cons([0n, h], xaRevPrepend(nth(0n, hdr), cons([5n, inv, b1], cons([7n, eLbl], tail_2))));
      return xaBeX64RotateLoops(xaAppendFast(body, moved), mapPut(ref, b1, true), coldFirst, acc2);
    }
  } else {
    return xaBeX64RotateLoops(tail(xs), ref, coldFirst, cons(head(xs), acc));
  }
}

/** True when list `xs` has more than `n` elements (stops after n + 1). */
export function xaBeX64ListLongerP(xs: unknown, n: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if ((n <= 0n)) {
    return true;
  } else {
    return xaBeX64ListLongerP(tail(xs), al_wrap((n - 1n)));
  }
}

/** True when inverted loop body starting at `xs` reaches back-edge `(7 h)` within `k` ops without calls or indirect jumps. */
// local
function xaBeX64TightB1P(xs: unknown, h: unknown, k: unknown): unknown {
  if (((xs === null) || (k <= 0n))) {
    return null;
  } else if (((head(head(xs)) === 7n) && al_equal(nth(1n, head(xs)), h))) {
    return true;
  } else if (al_truthy((() => {
    const op = head(head(xs));
    return (al_bool((op === 9n)) || (al_bool((op === 59n)) || al_bool((op === 60n))));
  })())) {
    return null;
  } else {
    return xaBeX64TightB1P(tail(xs), h, al_wrap((k - 1n)));
  }
}

/**
 * Replace each hot back-edge `jmp H` to a collected unaligned loop header by a copy of H's test that branches back
 * into the body: `H-test; j!cc B1; jmp E` (loop inversion by duplication), aligning tight `B1` bodies to 16 bytes.
 */
export function xaBeX64DupBackEdges(xs: unknown, hdrs: unknown, seen: unknown, coldFirst: unknown, inCold: unknown, acc: unknown, ref: unknown): unknown {
  if ((xs === null)) {
    return cons(reverse(acc), ref);
  } else {
    const ins = head(xs);
    const op = head(ins);
    const cold1 = (
      al_truthy(inCold)
        ? inCold
        : (pairp(coldFirst) && (al_eq(head(ins), head(coldFirst)) && al_equal(ins, coldFirst)))
    );
    if (al_truthy(cold1)) {
      return cons(xaRevPrepend(acc, xs), ref);
    } else if (((op === 0n) && hdrs.has(nth(1n, ins)))) {
      const lbl = nth(1n, ins);
      const b1 = nth(3n, (hdrs.get(lbl) ?? null));
      const s0 = mapPut(seen, lbl, true);
      const s1 = (
        (s0.has(sym("no-align")) || al_eq((s0.get(b1) ?? null), true))
          ? s0
          : mapPut(s0, b1, cons(sym("b1"), lbl))
      );
      return xaBeX64DupBackEdges(tail(xs), hdrs, s1, coldFirst, cold1, cons(ins, acc), ref);
    } else if (((op === 0n) &&
      pairp((seen.get(nth(1n, ins)) ?? null)) &&
      al_eq(head((seen.get(nth(1n, ins)) ?? null)), sym("b1")) &&
      (!(pairp(acc) && ((head(head(acc)) === 51n) || (head(head(acc)) === 191n)))) &&
      al_truthy(xaBeX64TightB1P(tail(xs), tail((seen.get(nth(1n, ins)) ?? null)), 64n)))) {
      return xaBeX64DupBackEdges(tail(xs), hdrs, seen, coldFirst, cold1, cons(ins, cons([51n], acc)), ref);
    } else if (((op === 7n) && (!al_truthy(cold1)) && al_eq((seen.get(nth(1n, ins)) ?? null), true))) {
      const h = (hdrs.get(nth(1n, ins)) ?? null);
      const b1 = nth(3n, h);
      const acc1 = cons([7n, nth(2n, h)], cons([5n, xaBeX64InvertCc(nth(1n, h)), b1], xaAppendFast(nth(0n, h), acc)));
      return xaBeX64DupBackEdges(tail(xs), hdrs, seen, coldFirst, cold1, acc1, mapPut(ref, b1, true));
    } else {
      return xaBeX64DupBackEdges(tail(xs), hdrs, seen, coldFirst, cold1, cons(ins, acc), ref);
    }
  }
}

/**
 * One walk collecting both halves of the layout pass's label survey: `label -> (list rev-code cc E B1)` for unaligned
 * loop-header candidates (a local label some `jmp` targets, per `jm`, whose block is a 1..6 instruction straight-line
 * test, one invertible `jcc E`, then the body label B1) and `label -> code` for every local label whose block is a
 * small return block (a local label followed by at most 4 straight-line instructions and `ret`, the `ret`
 * included). Headers stop at `cold-first` (rotation never moves cold code); return
 * blocks span the whole list and are collected for all local labels, not only the jmp-targeted ones, because header
 * duplication grows the jump-target set with the header exits and must not pay a second traversal to see them.
 * Back-edge duplication only rewrites `jmp H` edges, which `xa-be-x64-ret-body` already refuses, so no return block
 * it collected here changes and none appears. Returns `(hdrs . rets)`.
 */
// local
function xaBeX64HdrRetScan(xs: unknown, coldFirst: unknown, prevOp: bigint, inCold: unknown, jm: unknown, hdrs: unknown, rets: unknown): unknown {
  if ((xs === null)) {
    return cons(hdrs, rets);
  } else {
    const ins = head(xs);
    const cold1 = (
      al_truthy(inCold)
        ? inCold
        : (pairp(coldFirst) && (al_eq(head(ins), head(coldFirst)) && al_equal(ins, coldFirst)))
    );
    if (((head(ins) === 0n) && al_truthy(xaBeX64PeepLocalLblP(nth(1n, ins))))) {
      const lbl = nth(1n, ins);
      const tgtP = al_bool(jm.has(lbl));
      const hdr = (
        (al_truthy(cold1) || (prevOp === 51n) || (!al_truthy(tgtP)))
          ? null
          : xaBeX64RotHdr(tail(xs), 0n, null)
      );
      const body = xaBeX64RetBody(tail(xs), 0n, null);
      return xaBeX64HdrRetScan(tail(xs), coldFirst, 0n, cold1, jm, (
        ((!(hdr === null)) && (!(al_truthy(xaBeX64ListLongerP(nth(0n, hdr), 6n)))))
          ? mapPut(hdrs, lbl, [nth(0n, hdr), nth(1n, hdr), nth(2n, hdr), nth(3n, hdr)])
          : hdrs
      ), ((body === null) ? rets : mapPut(rets, lbl, body)));
    } else {
      return xaBeX64HdrRetScan(tail(xs), coldFirst, head(ins), cold1, jm, hdrs, rets);
    }
  }
}

/**
 * Keep only the surveyed return blocks whose label some `jmp` targets (per `jm`): the set xa-be-x64-dup-ret-jumps
 * may copy, so no edge is lost by duplicating a block that only ends a function path.
 */
// local
function xaBeX64RetsForTgts(ks: unknown, rets: unknown, jm: unknown, m: unknown): unknown {
  if ((ks === null)) {
    return m;
  } else {
    const k = head(ks);
    return xaBeX64RetsForTgts(tail(ks), rets, jm, (jm.has(k) ? mapPut(m, k, (rets.get(k) ?? null)) : m));
  }
}

/** Return the forward code of a return block body (up to and including `ret`, at most 4 plain instructions), or nil. */
export function xaBeX64RetBody(xs: unknown, k: unknown, acc: unknown): unknown {
  if (((xs === null) || (k > 4n))) {
    return null;
  } else if ((head(head(xs)) === 21n)) {
    return reverse(cons(head(xs), acc));
  } else if (al_truthy(xaBeX64RotPlainOpP(head(head(xs))))) {
    return xaBeX64RetBody(tail(xs), al_wrap((k + 1n)), cons(head(xs), acc));
  } else {
    return null;
  }
}

/** Replace hot `jmp L` to a small return block by a copy of that block (saving the jump on every such exit). */
export function xaBeX64DupRetJumps(xs: unknown, rets: unknown, coldFirst: unknown, inCold: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const ins = head(xs);
    const cold1 = (
      al_truthy(inCold)
        ? inCold
        : (pairp(coldFirst) && (al_eq(head(ins), head(coldFirst)) && al_equal(ins, coldFirst)))
    );
    if (al_truthy(cold1)) {
      return xaRevPrepend(acc, xs);
    } else if (((head(ins) === 7n) && rets.has(nth(1n, ins)))) {
      return xaBeX64DupRetJumps(tail(xs), rets, coldFirst, cold1, xaRevPrepend((rets.get(nth(1n, ins)) ?? null), acc));
    } else {
      return xaBeX64DupRetJumps(tail(xs), rets, coldFirst, cold1, cons(ins, acc));
    }
  }
}

/** Collect local jump/address references for liveness label stripping. Global labels are never stripped. */
export function xaBeX64CollectRefLbls(xs: unknown, m: unknown): unknown {
  if ((xs === null)) {
    return m;
  } else {
    const ins = head(xs);
    const op = head(ins);
    switch (op) {
      case 5n:
      case 6n:
      case 15n:
      case 16n:
      {
        const lbl = nth(2n, ins);
        return xaBeX64CollectRefLbls(tail(xs), (al_truthy(xaBeX64PeepLocalLblP(lbl)) ? mapPut(m, lbl, true) : m));
      }
      case 7n:
      case 8n:
      case 17n:
      case 47n:
      {
        const lbl = head(tail(ins));
        return xaBeX64CollectRefLbls(tail(xs), (al_truthy(xaBeX64PeepLocalLblP(lbl)) ? mapPut(m, lbl, true) : m));
      }
      default:
      {
        return xaBeX64CollectRefLbls(tail(xs), m);
      }
    }
  }
}

/** Collect the labels targeted by an unconditional `(7 L)` into map `m`. */
export function xaBeX64JmpTgts(xs: unknown, m: unknown): unknown {
  if ((xs === null)) {
    return m;
  } else if ((head(head(xs)) === 7n)) {
    return xaBeX64JmpTgts(tail(xs), mapPut(m, nth(1n, head(xs)), true));
  } else {
    return xaBeX64JmpTgts(tail(xs), m);
  }
}

/** Add the exit label E of every collected header (`label -> (list rev-code cc E B1)`) to map `m`. */
export function xaBeX64HdrExits(ks: unknown, hdrs: unknown, m: unknown): unknown {
  if ((ks === null)) {
    return m;
  } else {
    return xaBeX64HdrExits(tail(ks), hdrs, mapPut(m, nth(2n, (hdrs.get(head(ks)) ?? null)), true));
  }
}

/**
 * Loop layout and exit cleanup between the forward passes and liveness: rotate aligned loops, invert small unaligned
 * loops by duplicating their test at each back edge, then copy small return blocks over the jumps that reach them.
 * `jm0` maps the `jmp` targets of `xs`. Returns `(cons ir referenced-label-map)`; the IR is the input list itself
 * (`eq`) when nothing applied.
 */
export function xaBeX64LoopLayout(xs: unknown, ref: unknown, coldFirst: unknown, has51P: unknown, jm0: unknown): unknown {
  const rot = (al_truthy(has51P) ? xaBeX64RotateLoops(xs, ref, coldFirst, null) : cons(xs, ref));
  const jm = (al_truthy(has51P) ? xaBeX64JmpTgts(head(rot), new Map()) : jm0);
  const hr = (
    (al_len(jm) === 0n)
      ? cons(jm, jm)
      : xaBeX64HdrRetScan(head(rot), coldFirst, 0n, null, jm, new Map(), new Map())
  );
  const hdrs = head(hr);
  const rets0 = tail(hr);
  const noHdr = al_bool((al_len(hdrs) === 0n));
  const dup = (
    al_truthy(noHdr)
      ? rot
      : xaBeX64DupBackEdges(head(rot), hdrs, (
        (pairp(xs) &&
          (head(head(xs)) === 0n) &&
          stringp(nth(1n, head(xs))) &&
          al_truthy(stringEqAt(nth(1n, head(xs)), 0n, "rt_")))
          ? mapPut(new Map(), sym("no-align"), true)
          : new Map()
      ), coldFirst, null, null, tail(rot))
  );
  const jm2 = (al_truthy(noHdr) ? jm : xaBeX64HdrExits(mapKeys(hdrs), hdrs, jm));
  const rets = ((al_len(jm2) === 0n) ? jm2 : xaBeX64RetsForTgts(mapKeys(rets0), rets0, jm2, new Map()));
  if ((al_len(rets) === 0n)) {
    return dup;
  } else {
    return cons(xaBeX64DupRetJumps(head(dup), rets, coldFirst, null, null), tail(dup));
  }
}

/**
 * Bitmask of callee-saved GPRs (`rbx=3, r12..r15`) written by `ins`, or `61448` (all five) for unlisted ops.
 * Returning direct calls (op 9) preserve `saved-cs` in uncounted frames (`r12`/`r13` only enter `saved-cs` in NHR).
 */
// local
function xaBeX64FcsWriteCsMask(ins: unknown): unknown {
  const op = head(ins);
  switch (op) {
    case 0n:
    case 3n:
    case 5n:
    case 6n:
    case 7n:
    case 8n:
    case 9n:
    case 10n:
    case 13n:
    case 17n:
    case 18n:
    case 20n:
    case 21n:
    case 22n:
    case 28n:
    case 39n:
    case 41n:
    case 43n:
    case 45n:
    case 50n:
    case 51n:
    case 52n:
    case 63n:
    case 64n:
    case 65n:
    case 66n:
    case 238n:
    case 71n:
    case 75n:
    case 79n:
    case 81n:
    case 82n:
    case 83n:
    case 85n:
    case 86n:
    case 87n:
    case 88n:
    case 89n:
    case 90n:
    case 91n:
    case 92n:
    case 94n:
    case 95n:
    case 96n:
    case 97n:
    case 98n:
    case 99n:
    case 100n:
    case 101n:
    case 102n:
    case 105n:
    case 106n:
    case 107n:
    case 108n:
    case 109n:
    case 110n:
    case 111n:
    case 112n:
    case 113n:
    case 114n:
    case 115n:
    case 116n:
    case 117n:
    case 118n:
    case 119n:
    case 121n:
    case 122n:
    case 123n:
    case 124n:
    case 125n:
    case 126n:
    case 127n:
    case 128n:
    case 129n:
    case 130n:
    case 131n:
    case 133n:
    case 134n:
    case 136n:
    case 142n:
    case 144n:
    case 150n:
    case 151n:
    case 152n:
    case 153n:
    case 154n:
    case 155n:
    case 156n:
    case 157n:
    case 158n:
    case 159n:
    case 160n:
    case 161n:
    case 162n:
    case 164n:
    case 165n:
    case 166n:
    case 167n:
    case 168n:
    case 169n:
    case 170n:
    case 171n:
    case 172n:
    case 173n:
    case 174n:
    case 175n:
    case 176n:
    case 178n:
    case 179n:
    case 180n:
    case 181n:
    case 184n:
    case 185n:
    case 186n:
    case 188n:
    case 190n:
    case 191n:
    case 192n:
    case 248n:
    case 193n:
    case 194n:
    case 195n:
    case 196n:
    case 197n:
    case 198n:
    case 199n:
    case 200n:
    case 201n:
    case 202n:
    case 203n:
    case 204n:
    case 205n:
    case 206n:
    case 208n:
    case 209n:
    case 210n:
    case 211n:
    case 212n:
    case 213n:
    case 214n:
    case 215n:
    case 216n:
    case 217n:
    case 218n:
    case 219n:
    case 220n:
    case 221n:
    case 222n:
    case 223n:
    case 224n:
    case 225n:
    case 226n:
    {
      return 0n;
    }
    case 1n:
    case 2n:
    case 4n:
    case 11n:
    case 12n:
    case 14n:
    case 15n:
    case 16n:
    case 19n:
    case 23n:
    case 24n:
    case 25n:
    case 26n:
    case 27n:
    case 29n:
    case 30n:
    case 31n:
    case 32n:
    case 33n:
    case 34n:
    case 35n:
    case 36n:
    case 37n:
    case 38n:
    case 40n:
    case 42n:
    case 44n:
    case 56n:
    case 57n:
    case 58n:
    case 61n:
    case 62n:
    case 67n:
    case 69n:
    case 70n:
    case 77n:
    case 78n:
    case 80n:
    case 84n:
    case 93n:
    case 120n:
    case 132n:
    case 135n:
    case 137n:
    case 138n:
    case 207n:
    case 139n:
    case 141n:
    case 143n:
    case 148n:
    case 163n:
    case 177n:
    case 183n:
    case 187n:
    case 189n:
    case 245n:
    case 246n:
    case 247n:
    {
      const r = nth(1n, ins);
      if (((r === 3n) || (r === 12n) || (r === 13n) || (r === 14n) || (r === 15n))) {
        return al_wrap((1n << (r & 63n)));
      } else {
        return 0n;
      }
    }
    case 76n:
    case 140n:
    case 145n:
    {
      const r = nth(2n, ins);
      if (((r === 3n) || (r === 12n) || (r === 13n) || (r === 14n) || (r === 15n))) {
        return al_wrap((1n << (r & 63n)));
      } else {
        return 0n;
      }
    }
    case 72n:
    case 73n:
    case 74n:
    {
      const r = nth(3n, ins);
      if (((r === 3n) || (r === 12n) || (r === 13n) || (r === 14n) || (r === 15n))) {
        return al_wrap((1n << (r & 63n)));
      } else {
        return 0n;
      }
    }
    default:
    {
      return 61448n;
    }
  }
}

/** Skip leading entry labels and match canonical uncounted prologue; returns `(list rev-prefix saves tail)` or nil. */
export function xaBeX64FcsSplitPro(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if ((head(head(xs)) === 0n)) {
    return xaBeX64FcsSplitPro(tail(xs), cons(head(xs), acc));
  } else if ((al_equal(head(xs), [18n, 5n]) &&
    pairp(tail(xs)) &&
    al_equal(head(tail(xs)), [1n, 5n, 4n]) &&
    pairp(tail(tail(xs))) &&
    pairp(head(tail(tail(xs)))) &&
    (head(head(tail(tail(xs)))) === 20n))) {
    const a1 = cons(head(tail(tail(xs))), cons(head(tail(xs)), cons(head(xs), acc)));
    const r0 = tail(tail(tail(xs)));
    const hasSub = (
      pairp(r0) &&
      (pairp(head(r0)) && (al_bool((head(head(r0)) === 12n)) && al_bool((nth(1n, head(r0)) === 4n))))
    );
    const a2 = (al_truthy(hasSub) ? cons(head(r0), a1) : a1);
    const r1 = (al_truthy(hasSub) ? tail(r0) : r0);
    return xaBeX64FcsMatchSaves(r1, new Map(), null, a2);
  } else {
    return null;
  }
}

/** Match consecutive callee-saved prologue stores `(3 5 off cs)` into `(list rev-prefix saves tail)`. */
// local
function xaBeX64FcsMatchSaves(xs: unknown, seen: unknown, saves: unknown, acc: unknown): unknown {
  if ((pairp(xs) &&
    pairp(head(xs)) &&
    (head(head(xs)) === 3n) &&
    (nth(1n, head(xs)) === 5n) &&
    (nth(2n, head(xs)) < -8n) &&
    al_truthy((() => {
      const r = nth(3n, head(xs));
      return (
        (
          al_bool((r === 3n)) ||
          (
            al_bool((r === 12n)) ||
            (al_bool((r === 13n)) || (al_bool((r === 14n)) || al_bool((r === 15n))))
          )
        ) &&
        al_bool((!seen.has(r)))
      );
    })()))) {
    const off = nth(2n, head(xs));
    const r = nth(3n, head(xs));
    return xaBeX64FcsMatchSaves(tail(xs), mapPut(seen, r, true), cons(cons(off, r), saves), cons(head(xs), acc));
  } else if ((saves === null)) {
    return null;
  } else {
    return [acc, reverse(saves), xs];
  }
}

/**
 * Walk consecutive entry `(3 5 off src)` spills, `(1 dst src)` moves, and unreferenced entry labels recording origins
 * and chronological `cs-ord` (so duplicate coalescing always keeps the earliest-defined callee-saved register).
 */
// local
function xaBeX64FcsScanEntry(xs: unknown, refLbls: unknown, savedCs: unknown, savedOffs: unknown, safeMin: unknown, valM: unknown, slotM: unknown, csM: unknown, csOrd: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return [acc, slotM, csM, xs, reverse(csOrd)];
  } else {
    const ins = head(xs);
    const op = head(ins);
    if (((op === 0n) && (!(refLbls.has(nth(1n, ins)))))) {
      return xaBeX64FcsScanEntry(tail(xs), refLbls, savedCs, savedOffs, safeMin, valM, slotM, csM, csOrd, cons(ins, acc));
    } else if (((op === 3n) &&
      (nth(1n, ins) === 5n) &&
      (nth(2n, ins) < -8n) &&
      (nth(2n, ins) >= safeMin) &&
      (!(savedOffs.has(nth(2n, ins)))) &&
      (!(nth(3n, ins) === 4n)) &&
      (!(nth(3n, ins) === 5n)))) {
      const off = nth(2n, ins);
      const src = nth(3n, ins);
      const orig = (valM.has(src) ? (valM.get(src) ?? null) : src);
      const sm1 = mapPut(slotM, off, (slotM.has(off) ? -1n : orig));
      return xaBeX64FcsScanEntry(tail(xs), refLbls, savedCs, savedOffs, safeMin, valM, sm1, csM, csOrd, cons(ins, acc));
    } else if (((op === 1n) &&
      (!(nth(1n, ins) === 4n)) &&
      (!(nth(1n, ins) === 5n)) &&
      (!(nth(2n, ins) === 4n)) &&
      (!(nth(2n, ins) === 5n)))) {
      const dst = nth(1n, ins);
      const src = nth(2n, ins);
      const orig = (valM.has(src) ? (valM.get(src) ?? null) : src);
      const vm1 = mapPut(valM, dst, orig);
      const isCs = al_bool(savedCs.has(dst));
      const cm1 = (al_truthy(isCs) ? mapPut(csM, dst, (csM.has(dst) ? -1n : orig)) : csM);
      const co1 = ((al_truthy(isCs) && (!csM.has(dst))) ? cons(dst, csOrd) : csOrd);
      return xaBeX64FcsScanEntry(tail(xs), refLbls, savedCs, savedOffs, safeMin, vm1, slotM, cm1, co1, cons(ins, acc));
    } else {
      return [acc, slotM, csM, xs, reverse(csOrd)];
    }
  }
}

/** Build initial `off -> cs` candidate map from entry spills and callee-saved moves sharing an entry origin. */
// local
function xaBeX64FcsBuildCands(offs: unknown, slotM: unknown, csKs: unknown, csM: unknown, acc: unknown): unknown {
  if ((offs === null)) {
    return acc;
  } else {
    const off = head(offs);
    const orig = (slotM.get(off) ?? null);
    const hit = ((orig < 0n) ? -1n : xaBeX64FcsFindCs(csKs, csM, orig));
    return xaBeX64FcsBuildCands(tail(offs), slotM, csKs, csM, ((hit >= 0n) ? mapPut(acc, off, hit) : acc));
  }
}

/** Find a callee-saved register in `cs-ks` whose entry origin equals `orig`, or -1. */
// local
function xaBeX64FcsFindCs(ks: unknown, csM: unknown, orig: unknown): unknown {
  if ((ks === null)) {
    return -1n;
  } else if (((csM.get(head(ks)) ?? null) === orig)) {
    return head(ks);
  } else {
    return xaBeX64FcsFindCs(tail(ks), csM, orig);
  }
}

/** Match an epilogue restore suffix (0..6 restores matching `save-m` followed by `mov rsp,rbp; pop rbp; ret`). */
// local
function xaBeX64FcsEpiTail(xs: unknown, saveM: unknown, n: unknown): unknown {
  if ((n > 6n)) {
    return null;
  } else if ((pairp(xs) &&
    al_equal(head(xs), [1n, 4n, 5n]) &&
    pairp(tail(xs)) &&
    al_equal(head(tail(xs)), [19n, 5n]) &&
    pairp(tail(tail(xs))) &&
    al_equal(head(tail(tail(xs))), [21n]))) {
    return tail(tail(tail(xs)));
  } else if ((pairp(xs) &&
    (head(head(xs)) === 2n) &&
    (nth(2n, head(xs)) === 5n) &&
    al_truthy((() => {
      const r = nth(1n, head(xs));
      const off = nth(3n, head(xs));
      return (al_bool(saveM.has(r)) && al_bool(((saveM.get(r) ?? null) === off)));
    })()))) {
    return xaBeX64FcsEpiTail(tail(xs), saveM, al_wrap((n + 1n)));
  } else {
    return null;
  }
}

/** Drop every `off -> cs` entry in `cands` whose slot overlaps `[d, d+sz)` or whose register bit is in `wmask`. */
// local
function xaBeX64FcsPrune(ks: unknown, cands: unknown, d: unknown, sz: unknown, wmask: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else {
    const off = head(ks);
    const cs = (cands.get(off) ?? null);
    const slotHit = (
      al_bool((!(d === null))) &&
      (al_bool((al_wrap((d + sz)) > off)) && al_bool((d < al_wrap((off + 8n)))))
    );
    const regHit = al_bool((!((wmask & al_wrap((1n << (cs & 63n)))) === 0n)));
    return xaBeX64FcsPrune(tail(ks), cands, d, sz, wmask, ((al_truthy(slotHit) || al_truthy(regHit)) ? acc : mapPut(acc, off, cs)));
  }
}

/** Validate `cands` over the entire post-entry body, dropping any candidate whose slot or callee-saved reg is written. */
// local
function xaBeX64FcsValidate(xs: unknown, cands: unknown, saveM: unknown): unknown {
  if (((xs === null) || (al_len(cands) === 0n))) {
    return cands;
  } else if ((!(xaBeX64FcsEpiTail(xs, saveM, 0n) === null))) {
    return xaBeX64FcsValidate(xaBeX64FcsEpiTail(xs, saveM, 0n), cands, saveM);
  } else {
    const ins = head(xs);
    const op = head(ins);
    if (((op === 14n) && (nth(2n, ins) === 5n))) {
      return new Map();
    } else if (((op === 148n) && ((nth(2n, ins) === 5n) || (nth(3n, ins) === 5n)))) {
      return new Map();
    } else if ((((op === 41n) ||
        (op === 43n) ||
        (op === 45n) ||
        (op === 188n) ||
        (op === 190n) ||
        (op === 211n) ||
        (op === 248n)) &&
      ((nth(1n, ins) === 5n) || (nth(2n, ins) === 5n)))) {
      return new Map();
    } else {
      const stBp = (
        al_truthy((() => {
          switch (op) {
            case 3n:
            case 39n:
            case 136n:
            case 144n:
            case 142n:
            case 72n:
            case 73n:
            case 74n:
            case 96n:
            case 98n:
            case 115n:
            case 151n:
            case 107n:
            case 122n:
            case 128n:
            {
              return true;
            }
            default:
            {
              return null;
            }
          }
        })())
          ? al_bool((nth(1n, ins) === 5n))
          : null
      );
      const d = (al_truthy(stBp) ? nth(2n, ins) : null);
      const sz = ((!al_truthy(stBp)) ? 0n : (((op === 107n) || (op === 122n) || (op === 128n)) ? 32n : (((op === 98n) || (op === 151n)) ? 16n : 8n)));
      const wm = xaBeX64FcsWriteCsMask(ins);
      const c1 = (
        (al_truthy(stBp) || (!(wm === 0n)))
          ? xaBeX64FcsPrune(mapKeys(cands), cands, d, sz, wm, new Map())
          : cands
      );
      return xaBeX64FcsValidate(tail(xs), c1, saveM);
    }
  }
}

/** Rewrite `(2 dst 5 off)` reloads in `xs` to `(1 dst cs)` for each proven invariant `off -> cs` in `cands`. */
// local
function xaBeX64FcsRewrite(xs: unknown, cands: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const ins = head(xs);
    if (((head(ins) === 2n) && (nth(2n, ins) === 5n) && cands.has(nth(3n, ins)))) {
      return xaBeX64FcsRewrite(tail(xs), cands, cons([1n, nth(1n, ins), (cands.get(nth(3n, ins)) ?? null)], acc));
    } else {
      return xaBeX64FcsRewrite(tail(xs), cands, cons(ins, acc));
    }
  }
}

/** Build maps `saved-cs` (`cs -> off`) and `saved-offs` (`off -> t`) from prologue `saves`. */
export function xaBeX64FcsSaveMaps(saves: unknown, csm: unknown, offm: unknown): unknown {
  if ((saves === null)) {
    return cons(csm, offm);
  } else {
    return xaBeX64FcsSaveMaps(tail(saves), mapPut(csm, tail(head(saves)), head(head(saves))), mapPut(offm, head(head(saves)), true));
  }
}

/** Build `cs1 -> cs2` duplicate map for pairs of invariant entry callee-saved registers sharing the same origin. */
// local
function xaBeX64FcsBuildDupCs(ks: unknown, csM: unknown, seen: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else {
    const cs = head(ks);
    const orig = (csM.get(cs) ?? null);
    if ((orig < 0n)) {
      return xaBeX64FcsBuildDupCs(tail(ks), csM, seen, acc);
    } else if (seen.has(orig)) {
      return xaBeX64FcsBuildDupCs(tail(ks), csM, seen, mapPut(acc, cs, (seen.get(orig) ?? null)));
    } else {
      return xaBeX64FcsBuildDupCs(tail(ks), csM, mapPut(seen, orig, cs), acc);
    }
  }
}

/** Substitute every register occurrence of key `cs1` -> `cs2` in `dup-m` across straight-line/body instruction `ins`. */
// local
function xaBeX64FcsSubstReg(r: unknown, dupM: unknown): unknown {
  if ((numberp(r) && dupM.has(r))) {
    return (dupM.get(r) ?? null);
  } else {
    return r;
  }
}

/**
 * Substitute register operands of `ins` using `dup-m` (returns `(cons ok new-ins)`; `ok=nil` on unmodeled op).
 * Passthrough ops (`0 5 6 7 8 9 20 21 50 51 52 75 150 186 191`) have zero callee-saved GPR operands per xa_ir_asm_enc;
 * `18` (`push r`) and `19` (`pop r`) intentionally bail out via `else`.
 */
// local
function xaBeX64FcsSubstIns(ins: unknown, dupM: unknown): unknown {
  const op = head(ins);
  switch (op) {
    case 0n:
    case 5n:
    case 6n:
    case 7n:
    case 8n:
    case 9n:
    case 20n:
    case 21n:
    case 50n:
    case 51n:
    case 52n:
    case 75n:
    case 150n:
    case 186n:
    case 191n:
    {
      return cons(true, ins);
    }
    case 1n:
    case 22n:
    case 23n:
    case 24n:
    case 25n:
    case 26n:
    case 27n:
    case 28n:
    case 29n:
    case 30n:
    case 37n:
    case 56n:
    case 69n:
    case 78n:
    case 139n:
    case 189n:
    case 163n:
    {
      return cons(true, [op, xaBeX64FcsSubstReg(nth(1n, ins), dupM), xaBeX64FcsSubstReg(nth(2n, ins), dupM)]);
    }
    case 2n:
    case 14n:
    case 38n:
    case 135n:
    case 143n:
    case 245n:
    {
      return cons(
        true,
        [op, xaBeX64FcsSubstReg(nth(1n, ins), dupM), xaBeX64FcsSubstReg(nth(2n, ins), dupM), nth(3n, ins)]
      );
    }
    case 3n:
    case 39n:
    case 136n:
    case 144n:
    case 72n:
    case 73n:
    case 74n:
    {
      return cons(
        true,
        [op, xaBeX64FcsSubstReg(nth(1n, ins), dupM), nth(2n, ins), xaBeX64FcsSubstReg(nth(3n, ins), dupM)]
      );
    }
    case 4n:
    case 10n:
    case 11n:
    case 12n:
    case 13n:
    case 31n:
    case 32n:
    case 33n:
    case 34n:
    case 35n:
    case 36n:
    case 137n:
    case 183n:
    {
      return cons(true, [op, xaBeX64FcsSubstReg(nth(1n, ins), dupM), nth(2n, ins)]);
    }
    case 57n:
    case 58n:
    case 61n:
    case 62n:
    case 63n:
    case 64n:
    case 65n:
    case 66n:
    case 238n:
    case 67n:
    case 138n:
    case 207n:
    case 141n:
    {
      return cons(true, [op, xaBeX64FcsSubstReg(nth(1n, ins), dupM)]);
    }
    case 142n:
    {
      return cons(true, [op, xaBeX64FcsSubstReg(nth(1n, ins), dupM), nth(2n, ins), nth(3n, ins)]);
    }
    case 15n:
    case 16n:
    case 70n:
    {
      return cons(true, [op, xaBeX64FcsSubstReg(nth(1n, ins), dupM), nth(2n, ins)]);
    }
    case 17n:
    case 71n:
    {
      return cons(true, [op, nth(1n, ins), xaBeX64FcsSubstReg(nth(2n, ins), dupM)]);
    }
    case 40n:
    case 42n:
    case 44n:
    case 120n:
    case 187n:
    case 41n:
    case 43n:
    case 45n:
    case 188n:
    case 246n:
    case 247n:
    case 248n:
    {
      const a1 = xaBeX64FcsSubstReg(nth(1n, ins), dupM);
      const a2 = xaBeX64FcsSubstReg(nth(2n, ins), dupM);
      const a3 = xaBeX64FcsSubstReg(nth(3n, ins), dupM);
      return cons(true, (pairp(tail(tail(tail(tail(ins))))) ? [op, a1, a2, a3, nth(4n, ins)] : [op, a1, a2, a3]));
    }
    case 148n:
    case 190n:
    {
      return cons(
        true,
        [
          op,
          xaBeX64FcsSubstReg(nth(1n, ins), dupM),
          xaBeX64FcsSubstReg(nth(2n, ins), dupM),
          xaBeX64FcsSubstReg(nth(3n, ins), dupM),
          nth(4n, ins),
          nth(5n, ins)
        ]
      );
    }
    case 76n:
    case 145n:
    {
      return cons(
        true,
        [op, nth(1n, ins), xaBeX64FcsSubstReg(nth(2n, ins), dupM), xaBeX64FcsSubstReg(nth(3n, ins), dupM)]
      );
    }
    case 77n:
    {
      return cons(
        true,
        [op, xaBeX64FcsSubstReg(nth(1n, ins), dupM), xaBeX64FcsSubstReg(nth(2n, ins), dupM), nth(3n, ins)]
      );
    }
    case 140n:
    {
      return cons(true, [op, nth(1n, ins), xaBeX64FcsSubstReg(nth(2n, ins), dupM)]);
    }
    default:
    {
      return cons(null, ins);
    }
  }
}

/** Prune any `cs1 -> cs2` pair from `dup-m` where either `cs1` or `cs2` is written in `xs` (outside epilogues). */
// local
function xaBeX64FcsValDup(xs: unknown, dupM: unknown, saveM: unknown): unknown {
  if (((xs === null) || (al_len(dupM) === 0n))) {
    return dupM;
  } else if ((!(xaBeX64FcsEpiTail(xs, saveM, 0n) === null))) {
    return xaBeX64FcsValDup(xaBeX64FcsEpiTail(xs, saveM, 0n), dupM, saveM);
  } else {
    const ins = head(xs);
    const wm = xaBeX64FcsWriteCsMask(ins);
    const d1 = ((wm === 0n) ? dupM : xaBeX64FcsPruneDup(mapKeys(dupM), dupM, wm, new Map()));
    return xaBeX64FcsValDup(tail(xs), d1, saveM);
  }
}

/** Filter `dup-m` dropping any `cs1 -> cs2` where either `cs1` or `cs2` appears in `wmask`. */
// local
function xaBeX64FcsPruneDup(ks: unknown, dupM: unknown, wmask: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else {
    const c1 = head(ks);
    const c2 = (dupM.get(c1) ?? null);
    return xaBeX64FcsPruneDup(tail(ks), dupM, wmask, (
      (((wmask & al_wrap((1n << (c1 & 63n)))) === 0n) &&
        ((wmask & al_wrap((1n << (c2 & 63n)))) === 0n))
        ? mapPut(acc, c1, c2)
        : acc
    ));
  }
}

/** Rewrite body `xs` substituting `dup-m` (leaving epilogues intact); returns rewritten list or nil on unmodeled op. */
// local
function xaBeX64FcsRewriteDup(xs: unknown, dupM: unknown, saveM: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else if ((!(xaBeX64FcsEpiTail(xs, saveM, 0n) === null))) {
    const et = xaBeX64FcsEpiTail(xs, saveM, 0n);
    return xaBeX64FcsRewriteDup(et, dupM, saveM, xaBeX64FcsPushUntil(xs, et, acc));
  } else {
    const sr = xaBeX64FcsSubstIns(head(xs), dupM);
    if ((head(sr) === null)) {
      return null;
    } else {
      return xaBeX64FcsRewriteDup(tail(xs), dupM, saveM, cons(tail(sr), acc));
    }
  }
}

/** Push elements of `xs` onto `acc` until `eq` to `stop`. */
// local
function xaBeX64FcsPushUntil(xs: unknown, stop: unknown, acc: unknown): unknown {
  if (((xs === null) || al_eq(xs, stop))) {
    return acc;
  } else {
    return xaBeX64FcsPushUntil(tail(xs), stop, cons(head(xs), acc));
  }
}

/**
 * Drop entry `(1 cs1 src)` moves in reversed post-prologue `rev-ent` for eliminated duplicate regs in `dup-m`,
 * and substitute `cs1 -> cs2` in any remaining entry move/spill reading `cs1`.
 */
// local
function xaBeX64FcsDropDupEntry(revEnt: unknown, dupM: unknown, acc: unknown): unknown {
  if ((revEnt === null)) {
    return acc;
  } else {
    const ins = head(revEnt);
    const op = head(ins);
    if (((op === 1n) && dupM.has(nth(1n, ins)))) {
      return xaBeX64FcsDropDupEntry(tail(revEnt), dupM, acc);
    } else if ((op === 1n)) {
      return xaBeX64FcsDropDupEntry(tail(revEnt), dupM, cons([1n, nth(1n, ins), xaBeX64FcsSubstReg(nth(2n, ins), dupM)], acc));
    } else if ((op === 3n)) {
      return xaBeX64FcsDropDupEntry(tail(revEnt), dupM, cons([3n, nth(1n, ins), nth(2n, ins), xaBeX64FcsSubstReg(nth(3n, ins), dupM)], acc));
    } else {
      return xaBeX64FcsDropDupEntry(tail(revEnt), dupM, cons(ins, acc));
    }
  }
}

/**
 * Forward function-invariant entry spill slots `[rbp+off]` to callee-saved registers holding the same entry value,
 * and coalesce duplicate invariant entry callee-saved registers (`cs1 -> cs2`) so `trim-framed-cs` can drop `cs1`.
 * Runs only on uncounted framed functions (`counted-p == nil` strictly implies `n-tot == 0`, zero GC-rooted slots per
 * `xa-be-x64-build-frame-opts`) without `l.fp.get`, before forward peephole copy propagation.
 */
export function xaBeX64FwdConstSlots(irList: unknown, refLbls: unknown, fr: unknown, safeSlotMin: unknown, hasFpGetP: unknown): unknown {
  if (((irList === null) ||
    al_truthy(hasFpGetP) ||
    al_truthy(xaBeX64FrCountedP(fr)) ||
    (!(xaBeX64FrNTot(fr) === 0n)) ||
    al_truthy(xaBeX64FrFramelessP(fr)))) {
    return irList;
  } else {
    const sp = xaBeX64FcsSplitPro(irList, null);
    if ((sp === null)) {
      return irList;
    } else {
      const sms = xaBeX64FcsSaveMaps(nth(1n, sp), new Map(), new Map());
      const er = xaBeX64FcsScanEntry(nth(2n, sp), refLbls, head(sms), tail(sms), safeSlotMin, new Map(), new Map(), new Map(), null, null);
      const csOrd = nth(4n, er);
      const c0 = xaBeX64FcsBuildCands(mapKeys(nth(1n, er)), nth(1n, er), csOrd, nth(2n, er), new Map());
      const c1 = ((al_len(c0) === 0n) ? c0 : xaBeX64FcsValidate(nth(3n, er), c0, head(sms)));
      const b1 = ((al_len(c1) === 0n) ? nth(3n, er) : xaBeX64FcsRewrite(nth(3n, er), c1, null));
      const d0 = xaBeX64FcsBuildDupCs(csOrd, nth(2n, er), new Map(), new Map());
      const d1 = ((al_len(d0) === 0n) ? d0 : xaBeX64FcsValDup(b1, d0, head(sms)));
      const b2 = ((al_len(d1) === 0n) ? null : xaBeX64FcsRewriteDup(b1, d1, head(sms), null));
      if ((!(b2 === null))) {
        return xaRevPrepend(nth(0n, sp), xaAppendFast(xaBeX64FcsDropDupEntry(nth(0n, er), d1, null), b2));
      } else if ((al_len(c1) > 0n)) {
        return xaRevPrepend(nth(0n, sp), xaRevPrepend(nth(0n, er), b1));
      } else {
        return irList;
      }
    }
  }
}

/** True when `(0 lbl)` is followed within `fuel` call-free instructions by a backward branch to `lbl` (tight inner loop). */
export function xaBeX64PpTightLoopP(lbl: unknown, xs: unknown, fuel: bigint): unknown {
  if (((xs === null) || (fuel <= 0n))) {
    return null;
  } else {
    const ins = head(xs);
    const op = head(ins);
    if ((((op === 5n) || (op === 6n)) && al_equal(nth(2n, ins), lbl))) {
      return true;
    } else if ((((op === 7n) || (op === 8n)) && al_equal(nth(1n, ins), lbl))) {
      return true;
    } else if (((op === 9n) || (op === 21n) || (op === 59n) || (op === 60n))) {
      return null;
    } else {
      return xaBeX64PpTightLoopP(lbl, tail(xs), al_wrap((fuel - 1n)));
    }
  }
}

/** Bit contribution of a GPR read of `r` for CRF `cs -> r11` analysis: bit 0 = reads `cs`, bit 3 = reads `r11`. */
// local
function xaBeX64CrfRd(r: unknown, cs: unknown): unknown {
  if ((r === cs)) {
    return 1n;
  } else if ((r === 11n)) {
    return 8n;
  } else {
    return 0n;
  }
}

/** Bit contribution of an unconditional 64-bit write of `r` (write + kill): bits 1..2 for `cs`, bits 4..5 for `r11`. */
// local
function xaBeX64CrfWk(r: unknown, cs: unknown): unknown {
  if ((r === cs)) {
    return 6n;
  } else if ((r === 11n)) {
    return 48n;
  } else {
    return 0n;
  }
}

/** Bit contribution of a partial or conditional write of `r` (write, no kill): bit 1 for `cs`, bit 4 for `r11`. */
// local
function xaBeX64CrfWr(r: unknown, cs: unknown): unknown {
  if ((r === cs)) {
    return 2n;
  } else if ((r === 11n)) {
    return 16n;
  } else {
    return 0n;
  }
}

/**
 * Classify `ins` with respect to `(cs, r11)` for CRF demotion: bits 0..2 = read/write/kill `cs`,
 * bits 3..5 = read/write/kill `r11`, bit 6 = returning call, or `-1` on any unmodeled or disallowed op.
 */
// local
function xaBeX64CrfRw11(ins: unknown, cs: unknown, saveOff: unknown): unknown {
  const op = head(ins);
  if (((op === 3n) && (nth(1n, ins) === 5n) && (nth(2n, ins) === saveOff) && (nth(3n, ins) === cs))) {
    return 0n;
  } else if (((op === 2n) && (nth(1n, ins) === cs) && (nth(2n, ins) === 5n) && (nth(3n, ins) === saveOff))) {
    return 0n;
  } else if ((al_equal(ins, [18n, 5n]) || al_equal(ins, [19n, 5n]) || (op === 20n))) {
    return 0n;
  } else {
    switch (op) {
      case 0n:
      case 5n:
      case 6n:
      case 7n:
      case 8n:
      case 21n:
      case 50n:
      case 51n:
      case 52n:
      case 75n:
      case 186n:
      case 191n:
      {
        return 0n;
      }
      case 9n:
      {
        const tgt = nth(1n, ins);
        if (al_truthy(xaBeX64NoreturnRtP(tgt))) {
          return 0n;
        } else if ((al_equal(tgt, "rt_tail_guard") || al_equal(tgt, "rt_tail_guard_chk"))) {
          return -1n;
        } else {
          return 112n;
        }
      }
      case 27n:
      case 163n:
      {
        const d = nth(1n, ins);
        const s = nth(2n, ins);
        if ((d === s)) {
          return xaBeX64CrfWk(d, cs);
        } else {
          return (xaBeX64CrfWk(d, cs) | (xaBeX64CrfRd(d, cs) | xaBeX64CrfRd(s, cs)));
        }
      }
      case 4n:
      case 15n:
      case 16n:
      {
        return xaBeX64CrfWk(nth(1n, ins), cs);
      }
      case 1n:
      case 2n:
      case 14n:
      case 38n:
      case 56n:
      case 69n:
      case 77n:
      case 135n:
      case 143n:
      case 245n:
      case 189n:
      {
        return (xaBeX64CrfWk(nth(1n, ins), cs) | xaBeX64CrfRd(nth(2n, ins), cs));
      }
      case 78n:
      case 139n:
      {
        return (xaBeX64CrfWr(nth(1n, ins), cs) | (xaBeX64CrfRd(nth(1n, ins), cs) | xaBeX64CrfRd(nth(2n, ins), cs)));
      }
      case 40n:
      case 42n:
      case 44n:
      case 120n:
      case 148n:
      case 187n:
      case 246n:
      case 247n:
      {
        return (xaBeX64CrfWk(nth(1n, ins), cs) | (xaBeX64CrfRd(nth(2n, ins), cs) | xaBeX64CrfRd(nth(3n, ins), cs)));
      }
      case 23n:
      case 24n:
      case 25n:
      case 26n:
      case 29n:
      case 30n:
      case 37n:
      {
        return (xaBeX64CrfWk(nth(1n, ins), cs) | (xaBeX64CrfRd(nth(1n, ins), cs) | xaBeX64CrfRd(nth(2n, ins), cs)));
      }
      case 11n:
      case 12n:
      case 31n:
      case 32n:
      case 33n:
      case 34n:
      case 35n:
      case 36n:
      case 57n:
      case 58n:
      case 61n:
      case 62n:
      case 67n:
      case 137n:
      case 138n:
      case 207n:
      case 141n:
      case 183n:
      {
        return (xaBeX64CrfWk(nth(1n, ins), cs) | xaBeX64CrfRd(nth(1n, ins), cs));
      }
      case 10n:
      case 13n:
      case 63n:
      case 64n:
      case 65n:
      case 66n:
      case 238n:
      case 142n:
      {
        return xaBeX64CrfRd(nth(1n, ins), cs);
      }
      case 22n:
      case 28n:
      {
        return (xaBeX64CrfRd(nth(1n, ins), cs) | xaBeX64CrfRd(nth(2n, ins), cs));
      }
      case 3n:
      case 39n:
      case 136n:
      case 144n:
      case 74n:
      {
        return (xaBeX64CrfRd(nth(1n, ins), cs) | xaBeX64CrfRd(nth(3n, ins), cs));
      }
      case 41n:
      case 43n:
      case 45n:
      case 188n:
      case 190n:
      case 248n:
      {
        return (xaBeX64CrfRd(nth(1n, ins), cs) | (xaBeX64CrfRd(nth(2n, ins), cs) | xaBeX64CrfRd(nth(3n, ins), cs)));
      }
      case 17n:
      {
        if ((nth(2n, ins) === cs)) {
          return -1n;
        } else {
          return xaBeX64CrfRd(nth(2n, ins), cs);
        }
      }
      case 72n:
      case 73n:
      {
        return (xaBeX64CrfRd(nth(1n, ins), cs) | (xaBeX64CrfRd(nth(3n, ins), cs) | xaBeX64CrfWk(nth(3n, ins), cs)));
      }
      case 76n:
      {
        return (xaBeX64CrfWr(nth(2n, ins), cs) | (xaBeX64CrfRd(nth(2n, ins), cs) | xaBeX64CrfRd(nth(3n, ins), cs)));
      }
      case 140n:
      {
        return (xaBeX64CrfWr(nth(2n, ins), cs) | xaBeX64CrfRd(nth(2n, ins), cs));
      }
      case 145n:
      {
        return (xaBeX64CrfWk(nth(2n, ins), cs) | xaBeX64CrfRd(nth(3n, ins), cs));
      }
      default:
      {
        return -1n;
      }
    }
  }
}

/** Build `lbl -> index` map for instruction vector `v`; returns nil if any label is duplicated. */
// local
function xaBeX64CrfLblIdx(v: unknown, i: unknown, n: unknown, lblM: unknown): unknown {
  if ((i >= n)) {
    return lblM;
  } else {
    const ins = al_vec_ref(v, i);
    if ((head(ins) === 0n)) {
      const lbl = nth(1n, ins);
      if (lblM.has(lbl)) {
        return null;
      } else {
        return xaBeX64CrfLblIdx(v, al_wrap((i + 1n)), n, mapPut(lblM, lbl, i));
      }
    } else {
      return xaBeX64CrfLblIdx(v, al_wrap((i + 1n)), n, lblM);
    }
  }
}

/** Populate per-instruction `(cs, r11)` rw masks in `rw`; returns nil on any unmodeled op or same-ins `cs`+`r11` touch. */
// local
/** @unique rw: !i64-vec */
function xaBeX64CrfFillRw(v: unknown, i: unknown, n: unknown, cs: unknown, saveOff: unknown, rw: bigint[]): unknown {
  if ((i >= n)) {
    return rw;
  } else {
    const m = xaBeX64CrfRw11(al_vec_ref(v, i), cs, saveOff);
    if (((m < 0n) || ((!((m & 7n) === 0n)) && (!((m & 56n) === 0n))))) {
      return null;
    } else {
      return xaBeX64CrfFillRw(v, al_wrap((i + 1n)), n, cs, saveOff, i64VecSet(rw, i, m));
    }
  }
}

/** Compute 2-bit live-out mask `(bit0=cs, bit1=r11)` after instruction `i` in `v`, or `-1` on invalid control flow. */
// local
function xaBeX64CrfLiveOut(v: unknown, i: unknown, n: unknown, lblM: unknown, liveIn: unknown): unknown {
  const ins = al_vec_ref(v, i);
  const op = head(ins);
  const next = al_wrap((i + 1n));
  if ((op === 21n)) {
    return 0n;
  } else if (((op === 9n) && al_truthy(xaBeX64NoreturnRtP(nth(1n, ins))))) {
    return 0n;
  } else if (((op === 7n) || (op === 8n))) {
    const tgt = nth(1n, ins);
    if (lblM.has(tgt)) {
      return al_vec_ref(liveIn, (lblM.get(tgt) ?? null));
    } else if (al_truthy(xaBeX64NoreturnRtP(tgt))) {
      return 0n;
    } else {
      return -1n;
    }
  } else if (((op === 5n) || (op === 6n))) {
    const tgt = nth(2n, ins);
    const tIn = (lblM.has(tgt) ? al_vec_ref(liveIn, (lblM.get(tgt) ?? null)) : (al_truthy(xaBeX64NoreturnRtP(tgt)) ? 0n : -1n));
    if (((tIn < 0n) || (next >= n))) {
      return -1n;
    } else {
      return (al_vec_ref(liveIn, next) | tIn);
    }
  } else if ((next < n)) {
    return al_vec_ref(liveIn, next);
  } else if ((op === 75n)) {
    return 0n;
  } else {
    return -1n;
  }
}

/** Backward fixed-point liveness sweep for `(cs, r11)` across `v[n-1..0]`; returns converged `live-in` or nil. */
// local
/** @unique liveIn: !i64-vec */
function xaBeX64CrfLvSweep(v: unknown, i: unknown, n: unknown, lblM: unknown, rw: unknown, liveIn: bigint[], iter: unknown, chg: unknown): unknown {
  if ((i < 0n)) {
    if ((!al_truthy(chg))) {
      return liveIn;
    } else if ((iter >= al_wrap((n + 4n)))) {
      return null;
    } else {
      return xaBeX64CrfLvSweep(v, al_wrap((n - 1n)), n, lblM, rw, liveIn, al_wrap((iter + 1n)), null);
    }
  } else {
    const ins = al_vec_ref(v, i);
    const op = head(ins);
    const next = al_wrap((i + 1n));
    const out = ((op === 21n) ? 0n : (((op === 9n) && al_truthy(xaBeX64NoreturnRtP(nth(1n, ins)))) ? 0n : (((op === 7n) || (op === 8n)) ? (() => {
      const tgt = nth(1n, ins);
      if (lblM.has(tgt)) {
        return al_vec_ref(liveIn, (lblM.get(tgt) ?? null));
      } else if (al_truthy(xaBeX64NoreturnRtP(tgt))) {
        return 0n;
      } else {
        return -1n;
      }
    })() : (((op === 5n) || (op === 6n)) ? (() => {
      const tgt = nth(2n, ins);
      const tIn = (lblM.has(tgt) ? al_vec_ref(liveIn, (lblM.get(tgt) ?? null)) : (al_truthy(xaBeX64NoreturnRtP(tgt)) ? 0n : -1n));
      if (((tIn < 0n) || (next >= n))) {
        return -1n;
      } else {
        return (al_vec_ref(liveIn, next) | tIn);
      }
    })() : ((next < n) ? al_vec_ref(liveIn, next) : ((op === 75n) ? 0n : -1n))))));
    if ((out < 0n)) {
      return null;
    } else {
      const m = al_vec_ref(rw, i);
      const rd = (((!((m & 1n) === 0n)) ? 1n : 0n) | ((!((m & 8n) === 0n)) ? 2n : 0n));
      const kl = (((!((m & 4n) === 0n)) ? 1n : 0n) | ((!((m & 32n) === 0n)) ? 2n : 0n));
      const nin = ((out & (kl ^ 3n)) | rd);
      const old = al_vec_ref(liveIn, i);
      if ((nin === old)) {
        return xaBeX64CrfLvSweep(v, al_wrap((i - 1n)), n, lblM, rw, liveIn, iter, chg);
      } else {
        return xaBeX64CrfLvSweep(v, al_wrap((i - 1n)), n, lblM, rw, i64VecSet(liveIn, i, nin), iter, true);
      }
    }
  }
}

/** Verify zero interference between `cs` and `r11` (and zero returning calls with `cs` live-out) across `v[i..n)`. */
// local
function xaBeX64CrfNoConflictP(v: unknown, i: unknown, n: unknown, lblM: unknown, rw: unknown, liveIn: unknown): unknown {
  if ((i >= n)) {
    return true;
  } else {
    const in_ = al_vec_ref(liveIn, i);
    const out = xaBeX64CrfLiveOut(v, i, n, lblM, liveIn);
    const m = al_vec_ref(rw, i);
    if (((out < 0n) ||
      (in_ === 3n) ||
      (out === 3n) ||
      ((!((m & 2n) === 0n)) && (!((out & 2n) === 0n))) ||
      ((!((m & 16n) === 0n)) && (!((out & 1n) === 0n))) ||
      ((!((m & 64n) === 0n)) && (!((out & 1n) === 0n))))) {
      return null;
    } else {
      return xaBeX64CrfNoConflictP(v, al_wrap((i + 1n)), n, lblM, rw, liveIn);
    }
  }
}

/**
 * Rewrite every body occurrence of `cs` to `r11` (11), keeping prologue save `(3 5 save-off cs)`, epilogue restore
 * `(2 cs 5 save-off)`, and frame push/pop `(18 5)` / `(19 5)` intact for `xa-be-x64-crf-rewrite`.
 */
// local
function xaBeX64CrfSubstAll(xs: unknown, cs: unknown, saveOff: unknown, dupM: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const ins = head(xs);
    const op = head(ins);
    if ((((op === 3n) && (nth(1n, ins) === 5n) && (nth(2n, ins) === saveOff) && (nth(3n, ins) === cs)) ||
      ((op === 2n) && (nth(1n, ins) === cs) && (nth(2n, ins) === 5n) && (nth(3n, ins) === saveOff)) ||
      al_equal(ins, [18n, 5n]) ||
      al_equal(ins, [19n, 5n]))) {
      return xaBeX64CrfSubstAll(tail(xs), cs, saveOff, dupM, cons(ins, acc));
    } else {
      const sr = xaBeX64FcsSubstIns(ins, dupM);
      if (al_truthy(head(sr))) {
        return xaBeX64CrfSubstAll(tail(xs), cs, saveOff, dupM, cons(tail(sr), acc));
      } else {
        return null;
      }
    }
  }
}

/** True when RFLAGS is dead (overwritten before any flag-reading op) in straight-line `xs` (up to `fuel` ops). */
export function xaBeX64PpFlagsDeadP(xs: unknown, fuel: bigint): unknown {
  if (((xs === null) || (fuel <= 0n))) {
    return null;
  } else {
    const ins = head(xs);
    const op = head(ins);
    if (((op === 9n) ||
      (op === 21n) ||
      (op === 10n) ||
      (op === 11n) ||
      (op === 12n) ||
      (op === 13n) ||
      (op === 22n) ||
      (op === 23n) ||
      (op === 24n) ||
      (op === 25n) ||
      (op === 26n) ||
      (op === 27n) ||
      (op === 28n) ||
      (op === 31n) ||
      (op === 32n) ||
      (op === 33n) ||
      (op === 163n))) {
      return true;
    } else if (((op === 5n) ||
      (op === 6n) ||
      (op === 7n) ||
      (op === 8n) ||
      (op === 76n) ||
      (op === 140n) ||
      (op === 29n) ||
      (op === 30n))) {
      return null;
    } else if (((op === 0n) ||
      (op === 1n) ||
      (op === 2n) ||
      (op === 3n) ||
      (op === 4n) ||
      (op === 14n) ||
      (op === 38n) ||
      (op === 39n) ||
      (op === 40n) ||
      (op === 41n) ||
      (op === 42n) ||
      (op === 43n) ||
      (op === 44n) ||
      (op === 45n) ||
      (op === 51n) ||
      (op === 186n) ||
      (op === 191n) ||
      (op === 135n) ||
      (op === 136n) ||
      (op === 142n) ||
      (op === 143n) ||
      (op === 144n) ||
      (op === 148n) ||
      (op === 187n) ||
      (op === 188n) ||
      (op === 245n) ||
      (op === 246n) ||
      (op === 247n) ||
      (op === 248n))) {
      return xaBeX64PpFlagsDeadP(tail(xs), al_wrap((fuel - 1n)));
    } else {
      return null;
    }
  }
}

/** Scan a framed `no-tc`+`noguard` body collecting callee-saved regs referenced outside exact save/restore slots. */
// local
function xaBeX64FramedUsedCs(xs: unknown, saveM: unknown, used: unknown): unknown {
  if ((xs === null)) {
    return used;
  } else {
    const ins = head(xs);
    const op = head(ins);
    if (((op === 2n) &&
      (nth(2n, ins) === 5n) &&
      saveM.has(nth(1n, ins)) &&
      ((saveM.get(nth(1n, ins)) ?? null) === nth(3n, ins)))) {
      return xaBeX64FramedUsedCs(tail(xs), saveM, used);
    } else if ((al_equal(ins, [1n, 4n, 5n]) || al_equal(ins, [19n, 5n]) || al_equal(ins, [18n, 5n]))) {
      return xaBeX64FramedUsedCs(tail(xs), saveM, used);
    } else {
      return xaBeX64FramedUsedCs(tail(xs), saveM, (used | xaBeX64CrfInsCsMask(ins)));
    }
  }
}

/**
 * Rewrite a callee-saved reg `cs` to `r11` (11) across `xs` when exact CFG liveness proves `cs` is never live on
 * entry, never live across a returning call, and never interferes with `r11`. Returns rewritten `xs` or nil.
 */
// local
function xaBeX64CrfDemoteOne(xs: unknown, cs: unknown, saveOff: unknown, _ltM: unknown, _acc: unknown): unknown {
  const v = xaAirListToVec(xs);
  const n = al_len(v);
  const lblM = ((n <= 0n) ? null : xaBeX64CrfLblIdx(v, 0n, n, new Map()));
  const rw = (
    (lblM === null)
      ? null
      : xaBeX64CrfFillRw(v, 0n, n, cs, saveOff, new Array(al_idx(n)).fill(0n))
  );
  const liveIn = (
    (rw === null)
      ? null
      : xaBeX64CrfLvSweep(v, al_wrap((n - 1n)), n, lblM, rw, new Array(al_idx(n)).fill(0n), 0n, null)
  );
  if (((!(liveIn === null)) &&
    (al_vec_ref(liveIn, 0n) === 0n) &&
    al_truthy(xaBeX64CrfNoConflictP(v, 0n, n, lblM, rw, liveIn)))) {
    return xaBeX64CrfSubstAll(xs, cs, saveOff, mapPut(new Map(), cs, 11n), null);
  } else {
    return null;
  }
}

/** Try to demote each callee-saved reg in `kept` to `r11` (eliminating `push`/`pop`); returns `(cons new-ir new-kept)`. */
export function xaBeX64CrfDemoteLoop(ir: unknown, kept: unknown, ltM: unknown, accKept: unknown): unknown {
  if ((kept === null)) {
    return cons(ir, reverse(accKept));
  } else {
    const sv = head(kept);
    const dem = xaBeX64CrfDemoteOne(ir, tail(sv), head(sv), ltM, null);
    if ((dem === null)) {
      return xaBeX64CrfDemoteLoop(ir, tail(kept), ltM, cons(sv, accKept));
    } else {
      return xaBeX64CrfDemoteLoop(dem, tail(kept), ltM, accKept);
    }
  }
}

/** Drop unused callee-saved saves/restores from a framed `no-tc`+`noguard` function and update its `(20 hdr)` tag. */
// local
function xaBeX64FramedStripCs(xs: unknown, dropM: unknown, newHdr: unknown, donePro: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const ins = head(xs);
    const op = head(ins);
    if (((!al_truthy(donePro)) && (op === 20n))) {
      return xaBeX64FramedStripCs(tail(xs), dropM, newHdr, true, cons([20n, newHdr], acc));
    } else if (((op === 3n) &&
      (nth(1n, ins) === 5n) &&
      dropM.has(nth(3n, ins)) &&
      ((dropM.get(nth(3n, ins)) ?? null) === nth(2n, ins)))) {
      return xaBeX64FramedStripCs(tail(xs), dropM, newHdr, donePro, acc);
    } else if (((op === 2n) &&
      (nth(2n, ins) === 5n) &&
      dropM.has(nth(1n, ins)) &&
      ((dropM.get(nth(1n, ins)) ?? null) === nth(3n, ins)))) {
      return xaBeX64FramedStripCs(tail(xs), dropM, newHdr, donePro, acc);
    } else {
      return xaBeX64FramedStripCs(tail(xs), dropM, newHdr, donePro, cons(ins, acc));
    }
  }
}

/**
 * Build `cs -> off` map for unused saves (absent from `used-cs`) and `kept` `(reg-name . off)` pairs for hdr tag.
 * Names all 5 callee-saved GPRs (`rbx`, `r12`..`r15`) and returns nil if any kept register or `r12`/`r13` slot is unsupported.
 */
// local
function xaBeX64FramedSplitCs(saves: unknown, usedCs: unknown, dropM: unknown, kept: unknown): unknown {
  if ((saves === null)) {
    return cons(dropM, reverse(kept));
  } else {
    const sv = head(saves);
    const off = head(sv);
    const r = tail(sv);
    if (((usedCs & al_wrap((1n << (r & 63n)))) === 0n)) {
      return xaBeX64FramedSplitCs(tail(saves), usedCs, mapPut(dropM, r, off), kept);
    } else {
      const rn = ((r === 3n) ? "rbx" : ((r === 12n) ? "r12" : ((r === 13n) ? "r13" : ((r === 14n) ? "r14" : ((r === 15n) ? "r15" : null)))));
      const q = (al_wrap((0n - off)) >> 3n);
      if (((rn === null) ||
        (((r === 12n) || (r === 13n)) && ((!((off & 7n) === 0n)) || (q < 2n) || (q > 6n))))) {
        return null;
      } else {
        return xaBeX64FramedSplitCs(tail(saves), usedCs, dropM, cons(cons(rn, off), kept));
      }
    }
  }
}

/** Trim unused callee-saved saves/restores in a framed `no-tc`+`noguard` function (when `crf` could not fire). */
export function xaBeX64TrimFramedCs(ir: unknown): unknown {
  const sp = xaBeX64FcsSplitPro(ir, null);
  if ((sp === null)) {
    return ir;
  } else {
    const saves = nth(1n, sp);
    const sm = head(xaBeX64FcsSaveMaps(saves, new Map(), new Map()));
    const used = xaBeX64FramedUsedCs(nth(2n, sp), sm, 0n);
    const sd = xaBeX64FramedSplitCs(saves, used, new Map(), null);
    if (((sd === null) || (al_len(head(sd)) === 0n))) {
      return ir;
    } else {
      return xaBeX64FramedStripCs(ir, head(sd), xaBeX64NhrHdrTag(tail(sd)), null, null);
    }
  }
}

/**
 * True when GPR `r` (non-callee-saved caller reg) is dead at label `lbl`: the target returns a constant
 * (`mov r0, imm` / `xor r0, r0`) after optional callee-saved pops (`19`), `add rsp` (`11 4`), or rbp epilogue.
 */
export function xaBeX64PpDeadAtLblP(r: unknown, lbl: unknown, ltM: unknown, singleRetP: unknown): unknown {
  const tail_2 = (ltM.get(lbl) ?? null);
  if (((tail_2 === null) ||
    (r === 3n) ||
    (r === 4n) ||
    (r === 5n) ||
    (r === 12n) ||
    (r === 13n) ||
    (r === 14n) ||
    (r === 15n))) {
    return null;
  } else {
    return xaBeX64PpConstRetP(r, tail_2, 12n, singleRetP);
  }
}

/** True when GPR `r` is a caller-saved scratch register never used as a SysV argument (only rax=0, r10=10, r11=11). */
// local
function xaBeX64PpNonArgP(r: unknown): unknown {
  return (al_bool((r === 0n)) || (al_bool((r === 10n)) || al_bool((r === 11n))));
}

/** Walk up to `fuel` instructions at a target checking that `r` is never read before `ret` or an overwrite of `r`. */
export function xaBeX64PpConstRetP(r: unknown, xs: unknown, fuel: bigint, singleRetP: unknown): unknown {
  if (((xs === null) || (fuel <= 0n))) {
    return null;
  } else {
    const ins = head(xs);
    const op = head(ins);
    if ((op === 21n)) {
      if (al_truthy(singleRetP)) {
        return al_bool((!(r === 0n)));
      } else {
        return (al_bool((r === 10n)) || al_bool((r === 11n)));
      }
    } else if ((((op === 7n) || (op === 9n)) && al_truthy(xaBeX64NoreturnRtP(nth(1n, ins))))) {
      return xaBeX64PpNonArgP(r);
    } else if (((op === 4n) && (head(tail(ins)) === r))) {
      return true;
    } else if ((((op === 27n) || (op === 163n)) && (head(tail(ins)) === r) && (nth(2n, ins) === r))) {
      return true;
    } else if (((op === 4n) || (((op === 27n) || (op === 163n)) && (head(tail(ins)) === nth(2n, ins))))) {
      return xaBeX64PpConstRetP(r, tail(xs), al_wrap((fuel - 1n)), singleRetP);
    } else if (((op === 2n) && (nth(2n, ins) === 5n) && (!(head(tail(ins)) === r)))) {
      return xaBeX64PpConstRetP(r, tail(xs), al_wrap((fuel - 1n)), singleRetP);
    } else if (((op === 33n) && (!(head(tail(ins)) === r)))) {
      return xaBeX64PpConstRetP(r, tail(xs), al_wrap((fuel - 1n)), singleRetP);
    } else if (((op === 190n) && (!(nth(1n, ins) === r)) && (!(nth(2n, ins) === r)) && (!(nth(3n, ins) === r)))) {
      return xaBeX64PpConstRetP(r, tail(xs), al_wrap((fuel - 1n)), singleRetP);
    } else if ((al_equal(ins, [1n, 4n, 5n]) || (op === 19n) || ((op === 11n) && (head(tail(ins)) === 4n)))) {
      return xaBeX64PpConstRetP(r, tail(xs), al_wrap((fuel - 1n)), singleRetP);
    } else {
      return null;
    }
  }
}

/** True when the first non-label instruction at label `lbl` in `lt-m` immediately overwrites GPR `a` without reading it. */
export function xaBeX64PpLblOverwritesP(a: unknown, lbl: unknown, ltM: unknown): unknown {
  return xaBeX64PpFirstOwP(a, (ltM.get(lbl) ?? null), 4n);
}

/**
 * Walk up to `fuel` leading labels/NOPs checking if the first real instruction overwrites `a` without reading `a`.
 * Single-base `[base+disp]` ops (`2, 14, 135`) check `base=(nth 2)`; indexed ops (`40, 42, 44, 120, 148, 187`) check both `base` and `idx`.
 */
// local
function xaBeX64PpFirstOwP(a: unknown, xs: unknown, fuel: bigint): unknown {
  if (((xs === null) || (fuel <= 0n))) {
    return null;
  } else {
    const ins = head(xs);
    const op = head(ins);
    if (((op === 0n) || (op === 51n) || (op === 191n))) {
      return xaBeX64PpFirstOwP(a, tail(xs), al_wrap((fuel - 1n)));
    } else if (((op === 4n) && (head(tail(ins)) === a))) {
      return true;
    } else if ((((op === 27n) || (op === 163n)) && (head(tail(ins)) === a) && (nth(2n, ins) === a))) {
      return true;
    } else if ((((op === 1n) ||
        (op === 2n) ||
        (op === 14n) ||
        (op === 38n) ||
        (op === 135n) ||
        (op === 143n) ||
        (op === 245n)) &&
      (head(tail(ins)) === a) &&
      (!(nth(2n, ins) === a)))) {
      return true;
    } else if ((((op === 40n) ||
        (op === 42n) ||
        (op === 44n) ||
        (op === 120n) ||
        (op === 148n) ||
        (op === 187n) ||
        (op === 246n) ||
        (op === 247n)) &&
      (head(tail(ins)) === a) &&
      (!(nth(2n, ins) === a)) &&
      (!(nth(3n, ins) === a)))) {
      return true;
    } else {
      return null;
    }
  }
}

/**
 * Tail-recursive worklist proving GPR `a` is overwritten before any read along every `(xs . fuel)` branch path.
 * At `ret` (21) `r10`/`r11` are always dead; volatile non-return GPRs (`rcx,rdx,r8,r9`) are dead only when `single-ret-p` is true.
 */
// local
function xaBeX64PpOwWork(a: unknown, work: unknown, ltM: unknown, singleRetP: unknown): unknown {
  if ((work === null)) {
    return true;
  } else {
    const item = head(work);
    const xs = head(item);
    const fuel = tail(item);
    const restW = tail(work);
    if (((xs === null) || (fuel <= 0n))) {
      return null;
    } else {
      const ins = head(xs);
      const op = head(ins);
      if (((op === 0n) || (op === 51n) || (op === 191n) || (op === 186n))) {
        return xaBeX64PpOwWork(a, cons(cons(tail(xs), al_wrap((fuel - 1n))), restW), ltM, singleRetP);
      } else if ((op === 21n)) {
        if (((a === 10n) ||
          (a === 11n) ||
          (al_truthy(singleRetP) && ((a === 1n) || (a === 2n) || (a === 8n) || (a === 9n))))) {
          return xaBeX64PpOwWork(a, restW, ltM, singleRetP);
        } else {
          return null;
        }
      } else if ((((op === 7n) || (op === 9n)) && al_truthy(xaBeX64NoreturnRtP(nth(1n, ins))))) {
        if (al_truthy(xaBeX64PpNonArgP(a))) {
          return xaBeX64PpOwWork(a, restW, ltM, singleRetP);
        } else {
          return null;
        }
      } else if ((((op === 7n) || (op === 8n)) && ltM.has(nth(1n, ins)))) {
        return xaBeX64PpOwWork(a, cons(cons((ltM.get(nth(1n, ins)) ?? null), al_wrap((fuel - 1n))), restW), ltM, singleRetP);
      } else if (((((op === 1n) ||
            (op === 2n) ||
            (op === 14n) ||
            (op === 38n) ||
            (op === 135n) ||
            (op === 143n) ||
            (op === 245n)) &&
          (head(tail(ins)) === a) &&
          (!(nth(2n, ins) === a))) ||
        (((op === 40n) ||
            (op === 42n) ||
            (op === 44n) ||
            (op === 120n) ||
            (op === 148n) ||
            (op === 187n) ||
            (op === 246n) ||
            (op === 247n)) &&
          (head(tail(ins)) === a) &&
          (!(nth(2n, ins) === a)) &&
          (!(nth(3n, ins) === a))) ||
        ((op === 4n) && (head(tail(ins)) === a)) ||
        (((op === 27n) || (op === 163n)) && (head(tail(ins)) === a) && (nth(2n, ins) === a)))) {
        return xaBeX64PpOwWork(a, restW, ltM, singleRetP);
      } else if (((((op === 1n) ||
            (op === 2n) ||
            (op === 14n) ||
            (op === 38n) ||
            (op === 135n) ||
            (op === 143n) ||
            (op === 245n)) &&
          (!(head(tail(ins)) === a)) &&
          (!(nth(2n, ins) === a))) ||
        (((op === 40n) ||
            (op === 42n) ||
            (op === 44n) ||
            (op === 120n) ||
            (op === 148n) ||
            (op === 187n) ||
            (op === 246n) ||
            (op === 247n)) &&
          (!(head(tail(ins)) === a)) &&
          (!(nth(2n, ins) === a)) &&
          (!(nth(3n, ins) === a))) ||
        (((op === 4n) ||
            (op === 10n) ||
            (op === 11n) ||
            (op === 12n) ||
            (op === 13n) ||
            (op === 31n) ||
            (op === 32n) ||
            (op === 33n) ||
            (op === 34n) ||
            (op === 35n) ||
            (op === 36n) ||
            (op === 61n) ||
            (op === 62n) ||
            (op === 137n) ||
            (op === 138n) ||
            (op === 207n) ||
            (op === 141n) ||
            (op === 142n) ||
            (op === 183n)) &&
          (!(head(tail(ins)) === a))) ||
        ((op === 140n) && (!(nth(2n, ins) === a))) ||
        (((op === 22n) ||
            (op === 25n) ||
            (op === 26n) ||
            (op === 27n) ||
            (op === 23n) ||
            (op === 24n) ||
            (op === 28n) ||
            (op === 163n)) &&
          (!(head(tail(ins)) === a)) &&
          (!(nth(2n, ins) === a))) ||
        (((op === 3n) || (op === 39n) || (op === 136n) || (op === 144n)) &&
          (!(head(tail(ins)) === a)) &&
          (!(nth(3n, ins) === a))) ||
        (((op === 188n) || (op === 190n) || (op === 248n)) &&
          (!(nth(1n, ins) === a)) &&
          (!(nth(2n, ins) === a)) &&
          (!(nth(3n, ins) === a))) ||
        ((op === 77n) && (!(head(tail(ins)) === a)) && (!(nth(2n, ins) === a))))) {
        return xaBeX64PpOwWork(a, cons(cons(tail(xs), al_wrap((fuel - 1n))), restW), ltM, singleRetP);
      } else if (((op === 5n) || (op === 6n))) {
        const tgt = nth(2n, ins);
        if ((al_truthy(xaBeX64PpDeadAtLblP(a, tgt, ltM, singleRetP)) ||
          al_truthy(xaBeX64PpLblOverwritesP(a, tgt, ltM)))) {
          return xaBeX64PpOwWork(a, cons(cons(tail(xs), al_wrap((fuel - 1n))), restW), ltM, singleRetP);
        } else if (((fuel > 12n) && ltM.has(tgt))) {
          return xaBeX64PpOwWork(a, cons(
            cons(tail(xs), al_wrap((fuel - 1n))),
            cons(cons((ltM.get(tgt) ?? null), al_wrap((fuel - 12n))), restW)
          ), ltM, singleRetP);
        } else {
          return null;
        }
      } else {
        return null;
      }
    }
  }
}

/** True when `xs` overwrites GPR `a` without reading it (conservative: only `r10`/`r11` dead at `ret`). */
export function xaBeX64PpOverwritesSoonP(a: unknown, xs: unknown, ltM: unknown, fuel: bigint): unknown {
  return xaBeX64PpOwWork(a, [cons(xs, fuel)], ltM, null);
}

/** Single-return-aware variant: treats volatile non-return GPRs (`rcx,rdx,r8,r9`) as dead at `ret` only when `single-ret-p` is true. */
export function xaBeX64PpOverwritesSoonSrP(a: unknown, xs: unknown, ltM: unknown, fuel: bigint, singleRetP: unknown): unknown {
  return xaBeX64PpOwWork(a, [cons(xs, fuel)], ltM, singleRetP);
}

/** True when `r` is dead at branch target `lbl` (either returning a constant or overwritten before any read). */
export function xaBeX64PpDeadAtTgtP(r: unknown, lbl: unknown, ltM: unknown, singleRetP: unknown): unknown {
  return al_or(
    xaBeX64PpDeadAtLblP(r, lbl, ltM, singleRetP),
    () => al_or(
      xaBeX64PpLblOverwritesP(r, lbl, ltM),
      () => xaBeX64PpOverwritesSoonSrP(r, (ltM.get(lbl) ?? null), ltM, 36n, singleRetP)
    )
  );
}

/**
 * Scan reversed cmod data list `xs` (up to `lim` items) for an immutable 16B constant pool entry matching `(lo, hi)`
 * whose label carries prefix `pfx` (`"xbx_dfk_"` or `"xbx_vb16_"`), returning the existing label or nil.
 */
// local
function xaBeX64FindFpPoolLbl(xs: unknown, lo: unknown, hi: unknown, pfx: unknown, lim: unknown): unknown {
  if (((xs === null) || (lim <= 0n))) {
    return null;
  } else {
    const d0 = head(xs);
    const r1 = tail(xs);
    if ((pairp(d0) &&
      al_eq(head(d0), 46n) &&
      al_equal(head(tail(d0)), hi) &&
      pairp(r1) &&
      pairp(head(r1)) &&
      al_eq(head(head(r1)), 46n) &&
      al_equal(head(tail(head(r1))), lo))) {
      const r2 = tail(r1);
      if ((pairp(r2) &&
        pairp(head(r2)) &&
        al_eq(head(head(r2)), 0n) &&
        stringp(head(tail(head(r2)))) &&
        al_truthy((() => {
          const p = stringFind(head(tail(head(r2))), pfx, 0n);
          return (numberp(p) && al_bool((p >= 0n)));
        })()) &&
        pairp(tail(r2)) &&
        al_equal(head(tail(r2)), [50n]))) {
        return head(tail(head(r2)));
      } else {
        return xaBeX64FindFpPoolLbl(r1, lo, hi, pfx, al_wrap((lim - 1n)));
      }
    } else {
      return xaBeX64FindFpPoolLbl(r1, lo, hi, pfx, al_wrap((lim - 1n)));
    }
  }
}

/**
 * Load a deduplicated 16-byte static data constant `(lo, hi)` into `xreg` via RIP-relative `movdqu` (op 180),
 * reusing any matching `pfx` pool slot already emitted in `cmod`.
 */
export function xaBeX64EmitPoolV16Load(lo: unknown, hi: unknown, pfx: unknown, xreg: unknown, st: unknown): unknown {
  const hit = xaBeX64FindFpPoolLbl(xaCmodXcmdata(nth(2n, st)), lo, hi, pfx, 512n);
  if ((!(hit === null))) {
    return xaBeX64Emit([180n, xreg, hit], st);
  } else {
    const lp = xaBeX64NewDataLbl(pfx, st);
    const lbl = head(lp);
    const st1 = tail(lp);
    const cm1 = (() => {
      const __th_1 = nth(2n, st1);
      const __th_2 = xaCmodEmitData([50n], __th_1);
      const __th_3 = xaCmodEmitData([0n, lbl], __th_2);
      const __th_4 = xaCmodEmitData([46n, lo], __th_3);
      return xaCmodEmitData([46n, hi], __th_4);
    })();
    return xaBeX64Emit([180n, xreg, lbl], [nth(0n, st1), nth(1n, st1), cm1]);
  }
}

/** Materialize 64-bit IEEE-754 bits into `xreg`: `pxor` for +0.0 (never -0.0), else deduplicated RIP-relative `movdqu`. */
export function xaBeX64EmitF64BitsXmm(bits: unknown, xreg: unknown, st: unknown): unknown {
  if (al_equal(bits, 0n)) {
    return xaBeX64Emit([168n, xreg, xreg], st);
  } else {
    return xaBeX64EmitPoolV16Load(bits, 0n, "xbx_dfk_", xreg, st);
  }
}

/**
 * Load an AIR operand into `xreg`, pooling `imm-f` constants via `xa-be-x64-emit-f64-bits-xmm` and narrowing to f32
 * via `cvtsd2ss` when `ety` is `"f32"` (skipping `cvtsd2ss` for +0.0).
 */
export function xaBeX64LoadOpXmmPooled(op: unknown, ety: unknown, xreg: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  if (al_eq(xaAirVOpTag(op), sym("imm-f"))) {
    const bits = xaBeA64ImmFBits(xaAirVOpArg1(op));
    if (al_equal(bits, 0n)) {
      return xaBeX64Emit([168n, xreg, xreg], st);
    } else {
      const st1 = xaBeX64EmitPoolV16Load(bits, 0n, "xbx_dfk_", xreg, st);
      if (al_equal(ety, "f32")) {
        return xaBeX64Emit([117n, xreg, xreg], st1);
      } else {
        return st1;
      }
    }
  } else {
    const st1 = xaBeX64LoadOpXmm(op, xreg, locMap, vmap, fr, dataMap, st);
    if ((al_equal(ety, "f32") && (!(al_eq(xaAirVOpTag(op), sym("var")))))) {
      return xaBeX64Emit([117n, xreg, xreg], st1);
    } else {
      return st1;
    }
  }
}

