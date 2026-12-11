// [Alien pure view (ts) | 64 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
function mapPut(m: any, k: any, v: any): any { const out = new Map(m); out.set(k, v); return out; }
function cons<A, B>(a: A, b: B): [A, B] { return [a, b]; }
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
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
      (!(pairp(rem) && (head(head(rem)) === 15n) && (nth(1n, head(rem)) === r))) &&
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
export function xaBeX64LvTryMovNext2(ins: unknown, op: unknown, rem: unknown, o0: unknown, o1: unknown, l1: unknown, out: unknown, outLives: unknown, lblToBid: unknown, liveInM: unknown, callArityM: unknown, retMask: unknown): unknown {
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
    (!(pairp(rem) && (head(head(rem)) === 15n) && (nth(1n, head(rem)) === r))) &&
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
    } else if ((((xop === 41n) || (((xop === 43n) || (xop === 248n)) && (w >= 32n))) &&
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

/** Per-opcode backward liveness folds for `xa-be-x64-lv-rewrite-blk`, falling through to `xa-be-x64-lv-rw-extra`. */
// local
function xaBeX64LvRwOp(ins: unknown, op: unknown, rem: unknown, live: unknown, o0: unknown, o0Op: unknown, l0: unknown, out: unknown, outLives: unknown, lblToBid: unknown, liveInM: unknown, callArityM: unknown, retMask: unknown, localSlotM: unknown): unknown {
  const hit = (() => {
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
  if ((!(hit === null))) {
    return hit;
  } else {
    return xaBeX64LvRwExtra(
      ins,
      op,
      rem,
      o0,
      o0Op,
      l0,
      out,
      outLives,
      lblToBid,
      liveInM,
      callArityM,
      retMask,
      localSlotM
    );
  }
}

/**
 * Rewrite one basic block backwards using exact 17-bit liveness (`out-lives` parallels `out`, holding the exact
 * live-after mask of each instruction in `out`): dead-def deletion, zero-idiom `xor32`, dead-dst `and->test`,
 * `setcc+movzx+test+jcc/cmovcc` collapse, zero-test elision, `lea`/`add`/`shl`/`lea-sib` SIB folding, multi-cmp
 * `movzx/movl+shl+cmp` elision, spill-cache promotion, emergency-scratch elimination, and producer-to-copy retargeting.
 */
export function xaBeX64LvRewriteBlk(revInsts: unknown, live: unknown, out: unknown, outLives: unknown, lblToBid: unknown, liveInM: unknown, callArityM: unknown, retMask: unknown, safeSlotMin: unknown, nzR: unknown, localSlotM: unknown): unknown {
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
      ((op === 3n) &&
        (!(localSlotM === null)) &&
        (nth(1n, ins) === 5n) &&
        localSlotM.has(nth(2n, ins)) &&
        al_truthy(xaBeX64LvLocalSlotDeadP(out, nth(2n, ins)))) ||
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
      return xaBeX64LvRewriteBlk(rem, live, out, outLives, lblToBid, liveInM, callArityM, retMask, safeSlotMin, nzR, localSlotM);
    } else if ((out === null)) {
      const nlive = xaBeX64LvStep(ins, live, lblToBid, liveInM, callArityM, retMask);
      return xaBeX64LvRewriteBlk(rem, nlive, cons(ins, out), cons(live, outLives), lblToBid, liveInM, callArityM, retMask, safeSlotMin, nzR, localSlotM);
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
        return xaBeX64LvRewriteBlk(rem, nth(0n, res), nth(1n, res), nth(2n, res), lblToBid, liveInM, callArityM, retMask, safeSlotMin, nzR, localSlotM);
      } else {
        const opHit = xaBeX64LvRwOp(ins, op, rem, live, o0, o0Op, l0, out, outLives, lblToBid, liveInM, callArityM, retMask, localSlotM);
        if ((!(opHit === null))) {
          return xaBeX64LvRewriteBlk(nth(0n, opHit), nth(1n, opHit), nth(2n, opHit), nth(3n, opHit), lblToBid, liveInM, callArityM, retMask, safeSlotMin, nzR, localSlotM);
        } else {
          const mv1 = (
            (o0Op === 1n)
              ? xaBeX64LvTryMovNext(ins, op, rem, o0, l0, out, outLives, lblToBid, liveInM, callArityM, retMask)
              : null
          );
          if ((!(mv1 === null))) {
            return xaBeX64LvRewriteBlk(nth(0n, mv1), nth(1n, mv1), nth(2n, mv1), nth(3n, mv1), lblToBid, liveInM, callArityM, retMask, safeSlotMin, nzR, localSlotM);
          } else {
            const mv2 = (
              pairp(tail(out))
                ? xaBeX64LvTryMovNext2(ins, op, rem, o0, nth(1n, out), nth(1n, outLives), out, outLives, lblToBid, liveInM, callArityM, retMask)
                : null
            );
            if ((!(mv2 === null))) {
              return xaBeX64LvRewriteBlk(rem, nth(0n, mv2), nth(1n, mv2), nth(2n, mv2), lblToBid, liveInM, callArityM, retMask, safeSlotMin, nzR, localSlotM);
            } else {
              const nlive = (
                ((op === 140n) && (o0Op === 141n) && (nth(1n, o0) === nth(2n, ins)))
                  ? ((l0 & (131071n ^ al_wrap((1n << (nth(2n, ins) & 63n))))) | 65536n)
                  : xaBeX64LvStep(ins, live, lblToBid, liveInM, callArityM, retMask)
              );
              return xaBeX64LvRewriteBlk(rem, nlive, cons(ins, out), cons(live, outLives), lblToBid, liveInM, callArityM, retMask, safeSlotMin, nzR, localSlotM);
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
      const ex = xaBeX64LvRwSetccExtra(ins, rem, o0, out, outLives, lblToBid, liveInM, callArityM, retMask);
      if ((!(ex === null))) {
        return ex;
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
      return xaBeX64LvFoldMovRmwSt(r, s, rem, o0, out, outLives, lblToBid, liveInM, callArityM, retMask);
    } else {
      const nlive = xaBeX64LvStep(nins, l0, lblToBid, liveInM, callArityM, retMask);
      return [rem, nlive, cons(nins, tail(out)), cons(l0, tail(outLives))];
    }
  } else {
    return xaBeX64LvFoldMovRmwSt(r, s, rem, o0, out, outLives, lblToBid, liveInM, callArityM, retMask);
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
function xaBeX64LvEmitBlks(blks: unknown, i: unknown, nb: unknown, lblToBid: unknown, liveInM: unknown, callArityM: unknown, retMask: unknown, safeSlotMin: unknown, nzM: unknown, localSlotM: unknown, acc: unknown): unknown {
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
    const rwInsts = xaBeX64LvRewriteBlk(al_vec_ref(blk, 2n), liveOut, null, null, lblToBid, liveInM, callArityM, retMask, safeSlotMin, nzR, localSlotM);
    return xaBeX64LvEmitBlks(blks, al_wrap((i - 1n)), nb, lblToBid, liveInM, callArityM, retMask, safeSlotMin, nzM, localSlotM, xaAppendFast(lbls, xaAppendFast(rwInsts, acc)));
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
    const dcl = xaBeX64LvDupColdLoad(irList, refM, coldFirst);
    const ir0 = head(dcl);
    const ref0 = tail(dcl);
    const lslots = xaBeX64LvLocalSlots(ir0, safeSlotMin);
    const sp = xaBeX64LvSplit(ir0, ref0, coldFirst, 0n, null, null, null, mvRetP, null, new Map());
    const blksRaw = nth(0n, sp);
    const lblToBid = nth(1n, sp);
    const retMask = (al_truthy(nth(2n, sp)) ? 61759n : 61497n);
    if ((blksRaw === null)) {
      return ir0;
    } else if (((tail(blksRaw) === null) && (!(al_truthy(al_at(head(blksRaw), 4n)))))) {
      const b0 = head(blksRaw);
      const rev0 = al_vec_ref(b0, 2n);
      const lop = (pairp(rev0) ? head(head(rev0)) : -1n);
      const selfJmp = ((al_bool((lop === 7n)) || al_bool((lop === 8n))) && al_bool(lblToBid.has(nth(1n, head(rev0)))));
      if ((!al_truthy(selfJmp))) {
        const rw0 = xaBeX64LvRewriteBlk(rev0, 0n, null, null, lblToBid, null, callArityM, retMask, safeSlotMin, -1n, lslots);
        return xaAppendFast(al_vec_ref(b0, 1n), rw0);
      } else {
        const blks = xaBeX64LvPrepBlks(blksRaw, lblToBid, callArityM, retMask, null);
        const liveInM = xaBeX64LvSolve(blks, 1n);
        if ((liveInM === null)) {
          return ir0;
        } else {
          return xaBeX64LvEmitBlks(blks, 0n, 1n, lblToBid, liveInM, callArityM, retMask, safeSlotMin, null, lslots, null);
        }
      }
    } else {
      const blks = xaBeX64LvPrepBlks(blksRaw, lblToBid, callArityM, retMask, null);
      const nb = al_len(blks);
      const liveInM = xaBeX64LvSolve(blks, nb);
      if ((liveInM === null)) {
        return ir0;
      } else {
        const nzM = ((nb > 1n) ? xaBeX64LvNzLbls(blks, 0n, nb, new Map()) : null);
        const outIr = xaBeX64LvEmitBlks(blks, al_wrap((nb - 1n)), nb, lblToBid, liveInM, callArityM, retMask, safeSlotMin, nzM, lslots, null);
        return xaBeX64LvSinkSetccCold(outIr, coldFirst, lblToBid, liveInM);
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

