// [Alien pure view (ts) | 10 fns, 0 structs | 1 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
const al_eq = (a: any, b: any): any => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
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
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** The 32-bit word at offset `i` of `s`. */
export function xaDwaWord(s: unknown, i: unknown): unknown {
  return (al_at(s, i) | (al_wrap((al_at(s, al_wrap((i + 1n))) << 8n)) | (al_wrap((al_at(s, al_wrap((i + 2n))) << 16n)) | al_wrap((al_at(s, al_wrap((i + 3n))) << 24n)))));
}

/** Sign-extend the low `n` bits of `v`. */
export function xaDwaSext(v: unknown, n: unknown): unknown {
  const m = al_wrap((1n << (al_wrap((n - 1n)) & 63n)));
  if (((v & m) === 0n)) {
    return v;
  } else {
    return al_wrap((v - al_wrap((m << 1n))));
  }
}

/** Branch record of kind `k` whose `n`-bit word offset field starts at bit `lo` of `w`. */
export function xaDwaBranch(w: unknown, k: unknown, lo: unknown, n: unknown): unknown {
  return xaDwcPk(
    4n,
    k,
    al_wrap((al_wrap((4n * xaDwaSext(((w >> (lo & 63n)) & al_wrap((al_wrap((1n << (n & 63n))) - 1n))), n))) - 4n))
  );
}

/** Amount of an `add`/`sub` (immediate) word: imm12, shifted left 12 when bit 22 is set. */
export function xaDwaAddsubImm(w: unknown): unknown {
  const imm = ((w >> 10n) & 4095n);
  if (((w & 4194304n) === 0n)) {
    return imm;
  } else {
    return al_wrap((imm << 12n));
  }
}

/** Classify a branch, exception or system word, or nil when it is none of them. */
export function xaDwaClsBranch(w: unknown): unknown {
  if (((w & 4227858432n) === 335544320n)) {
    return xaDwaBranch(w, 9n, 0n, 26n);
  } else if (((w & 4227858432n) === 2483027968n)) {
    return xaDwaBranch(w, 18n, 0n, 26n);
  } else if (((w & 4278190096n) === 1409286144n)) {
    return xaDwaBranch(w, 10n, 5n, 19n);
  } else if (((w & 2113929216n) === 872415232n)) {
    return xaDwaBranch(w, 10n, 5n, 19n);
  } else if (((w & 2113929216n) === 905969664n)) {
    return xaDwaBranch(w, 10n, 5n, 14n);
  } else if (((w & 4294966303n) === 3592355840n)) {
    return xaDwcPk(4n, 11n, 0n);
  } else if (((w & 4294966303n) === 3594452992n)) {
    return xaDwcPk(4n, 18n, xaDwcNoTarget());
  } else if (((w & 4294966303n) === 3596550144n)) {
    return xaDwcPk(4n, 8n, 0n);
  } else if (((w & 4292870175n) === 3558866944n)) {
    return xaDwcPk(4n, 12n, 0n);
  } else if (((w >> 16n) === 0n)) {
    return xaDwcPk(4n, 12n, 0n);
  } else {
    return null;
  }
}

/**
 * Classify an `add`/`sub` (immediate) or logical (immediate) word that may name sp: the tracked frame forms, any
 * other write to sp (kind 13) or to x29 (kind 14), or nil.
 */
export function xaDwaClsImm(w: unknown): unknown {
  const rd = (w & 31n);
  if ((w === 2432697341n)) {
    return xaDwcPk(4n, 5n, 0n);
  } else if ((w === 2432697279n)) {
    return xaDwcPk(4n, 6n, 0n);
  } else if (((w & 4286579711n) === 3506439167n)) {
    return xaDwcPk(4n, 3n, xaDwaAddsubImm(w));
  } else if (((w & 4286579711n) === 2432697343n)) {
    return xaDwcPk(4n, 4n, xaDwaAddsubImm(w));
  } else if ((((w & 520093696n) === 285212672n) && ((w & 536870912n) === 0n) && (rd === 31n))) {
    return xaDwcPk(4n, 13n, 0n);
  } else if ((((w & 528482304n) === 301989888n) && (!((w & 1610612736n) === 1610612736n)) && (rd === 31n))) {
    return xaDwcPk(4n, 13n, 0n);
  } else if ((((w & 469762048n) === 268435456n) && (rd === 29n))) {
    return xaDwcPk(4n, 14n, 0n);
  } else {
    return null;
  }
}

/**
 * Classify a load/store word: the frame-record pair forms, any load into x29 (kind 14), any write-back to sp
 * (kind 13), or nil (plain).
 */
export function xaDwaClsLdst(w: unknown): unknown {
  const rt = (w & 31n);
  const rn = ((w >> 5n) & 31n);
  const rt2 = ((w >> 10n) & 31n);
  const pair = al_bool(((w & 973078528n) === 671088640n));
  const load = al_bool((!((w & 4194304n) === 0n)));
  if (((w & 4290805759n) === 2843769853n)) {
    return xaDwcPk(4n, 19n, al_wrap((-8n * xaDwaSext(((w >> 15n) & 127n), 7n))));
  } else if (((w & 4290805759n) === 2831186941n)) {
    return xaDwcPk(4n, 20n, al_wrap((8n * xaDwaSext(((w >> 15n) & 127n), 7n))));
  } else if ((al_truthy(pair) && al_truthy(load) && ((rt === 29n) || (rt2 === 29n)))) {
    return xaDwcPk(4n, 14n, 0n);
  } else if (((!al_truthy(pair)) && al_truthy(load) && (rt === 29n) && ((w & 1006632960n) === 939524096n))) {
    return xaDwcPk(4n, 14n, 0n);
  } else if (((rn === 31n) &&
    al_truthy(pair) &&
    (!((w & 25165824n) === 16777216n)) &&
    (!((w & 25165824n) === 0n)))) {
    return xaDwcPk(4n, 13n, 0n);
  } else if (((rn === 31n) &&
    (!al_truthy(pair)) &&
    ((w & 1006632960n) === 939524096n) &&
    ((w & 16777216n) === 0n) &&
    ((w & 2097152n) === 0n) &&
    ((w & 1024n) === 1024n))) {
    return xaDwcPk(4n, 13n, 0n);
  } else {
    return null;
  }
}

/** Decode the AArch64 instruction at offset `i` of `s` into a packed record (0 when it runs past `end`). */
export function xaDwaDecode(s: unknown, i: unknown, end: unknown): unknown {
  if ((al_wrap((i + 4n)) > end)) {
    return 0n;
  } else {
    const w = xaDwaWord(s, i);
    const op0 = ((w >> 25n) & 15n);
    if (((op0 & 14n) === 10n)) {
      const b = xaDwaClsBranch(w);
      if ((b === null)) {
        return xaDwcPk(4n, 0n, 0n);
      } else {
        return b;
      }
    } else if (((op0 & 14n) === 8n)) {
      const b = xaDwaClsImm(w);
      if ((b === null)) {
        return xaDwcPk(4n, 0n, 0n);
      } else {
        return b;
      }
    } else if (((op0 & 5n) === 4n)) {
      const b = xaDwaClsLdst(w);
      if ((b === null)) {
        return xaDwcPk(4n, 0n, 0n);
      } else {
        return b;
      }
    } else if ((((op0 & 7n) === 5n) && ((w & 31n) === 29n))) {
      return xaDwcPk(4n, 14n, 0n);
    } else {
      if (((w >> 16n) === 0n)) {
        return xaDwcPk(4n, 12n, 0n);
      } else {
        return xaDwcPk(4n, 0n, 0n);
      }
    }
  }
}

/**
 * Final link of every AArch64 static ELF: an ordinary build gets `xa-be-a64-link-runtime-packed` unchanged; a module
 * flagged `:dbg` gets `#(xa-dwarf-capture parts funs)` instead, the linker parts having the x86-64 finisher's shape.
 */
export function xaDwarfA64Link(cmod: unknown, codeChunks: unknown, rtData: unknown, udata: unknown, jitNoteP: unknown): unknown {
  if ((xaCmodXcmdbg(cmod) === null)) {
    return xaBeA64LinkRuntimePacked(codeChunks, rtData, udata, jitNoteP);
  } else {
    return [
      sym("xa-dwarf-capture"),
      xaBeA64LinkRuntimeParts(codeChunks, rtData, udata, jitNoteP),
      xaCmodXcmfuns(cmod)
    ];
  }
}

/**
 * `-g` twin of `xa-compile-air-a64-to-elf-full-prof`: compiles exactly as it does with the module flagged `:dbg`, then
 * appends DWARF 4 debug info, AArch64 CFI and a symbol table to the unchanged image (`dbg` as for
 * `xa-compile-air-m4b-elf-dbg`). Returns the finished ELF as one byte string.
 */
/** @caps (!jit !io !fs-ro !try) */
export function xaCompileAirA64ElfDbg(forms: unknown, capsStr: unknown, shk: unknown, prof: unknown, pure: unknown, o2: unknown, contracts: unknown, traceFn: unknown, dbg: unknown): unknown {
  const cmod0 = xaBeA64CmodWithLse(
    xaAirPrepCmodOpts(forms, capsStr, shk, prof, pure, o2, contracts, traceFn, true),
    xaBeA64CliLseP()
  );
  const cap = xaBeA64BuildElfFromCmod(xaCmodUpd(cmod0, _dbg, true), prof);
  if ((vecp(cap) && al_eq(al_at(cap, 0n), sym("xa-dwarf-capture")))) {
    return xaDwarfElfFromCapture(cap, dbg, true);
  } else {
    throw new Error("-g: internal error: the AArch64 pipeline dropped the debug-info request");
  }
}

