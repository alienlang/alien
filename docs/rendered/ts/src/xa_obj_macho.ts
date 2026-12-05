// [Alien pure view (ts) | 48 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_eq = (a: any, b: any): any => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
function al_equal(a: any, b: any): any { // equal: structural; returns true or null
  if (a === b) return true;
  if (Array.isArray(a) !== Array.isArray(b)) return null;
  if (a instanceof Map && b instanceof Map) return (a.size === b.size && [...a].every(([k, v]) => b.has(k) && al_equal(v, b.get(k)) === true)) ? true : null;
  if (a && b && typeof a === "object" && typeof b === "object") {
    if (a.constructor !== b.constructor) return null;
    const ka = Object.keys(a), kb = Object.keys(b);
    return (ka.length === kb.length && ka.every((k) => Object.prototype.hasOwnProperty.call(b, k) && al_equal(a[k], b[k]) === true)) ? true : null;
  }
  return null;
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
function al_len(v: any): any { // len: strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
function al_vec_ref(v: any, i: any): any { // negative i counts from the end; out of range is an error
  const k = i < 0 ? v.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= v.length) throw new Error("Index out of bounds");
  return (v instanceof Uint8Array || v instanceof Int32Array) ? BigInt(v[k]) : v[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Pack a major.minor.patch Apple version tuple into LC_BUILD_VERSION u32 format. */
export function xaMachoPackVer(major: unknown, minor: unknown, patch: unknown): unknown {
  return (al_wrap(((major & 65535n) << 16n)) | (al_wrap(((minor & 255n) << 8n)) | (patch & 255n)));
}

/** Align a non-negative byte offset up to a power-of-two boundary. */
export function xaMachoAlignUp(n: unknown, align: unknown): unknown {
  const rem = (n & al_wrap((align - 1n)));
  if ((rem === 0n)) {
    return n;
  } else {
    return al_wrap((n + al_wrap((align - rem))));
  }
}

/** Map an Apple OS string ("darwin", "ios", "ios-sim") to its Mach-O LC_BUILD_VERSION platform id. */
export function xaMachoPlatformId(os: unknown): unknown {
  if (al_equal(os, "darwin")) {
    return 1n;
  } else if (al_equal(os, "ios")) {
    return 2n;
  } else if (al_equal(os, "ios-sim")) {
    return 7n;
  } else {
    throw new Error(("xa-obj-macho-emit: unsupported Apple OS: " + al_str(os)));
  }
}

/** Return the default LC_BUILD_VERSION minos value for an Apple OS (14.0.0 macOS, 17.0.0 iOS/iOS-sim). */
export function xaMachoDefaultMinos(os: unknown): unknown {
  if (al_equal(os, "darwin")) {
    return xaMachoPackVer(14n, 0n, 0n);
  } else {
    return xaMachoPackVer(17n, 0n, 0n);
  }
}

/** Map an ObjBundle section symbol (text, data, bss) to its 1-based Mach-O section ordinal. */
export function xaMachoSecOrd(sec: unknown): unknown {
  if (al_eq(sec, sym("text"))) {
    return 1n;
  } else if (al_eq(sec, sym("data"))) {
    return 2n;
  } else if (al_eq(sec, sym("bss"))) {
    return 3n;
  } else {
    throw new Error(("xa-obj-macho-emit: invalid section: " + al_str(sec)));
  }
}

/** Return the segment-relative virtual address base of a 1-based Mach-O section ordinal. */
export function xaMachoSecBase(ord: unknown, dataAddr: unknown, bssAddr: unknown): unknown {
  if ((ord === 1n)) {
    return 0n;
  } else if ((ord === 2n)) {
    return dataAddr;
  } else if ((ord === 3n)) {
    return bssAddr;
  } else {
    throw new Error(("xa-obj-macho-emit: invalid section ordinal: " + al_str(ord)));
  }
}

/** Push a single unsigned byte onto a reversed byte accumulator. */
export function xaMachoPushU8(v: unknown, acc: unknown): unknown {
  return cons((v & 255n), acc);
}

/** Push a 16-bit little-endian integer onto a reversed byte accumulator. */
export function xaMachoPushU16(v: unknown, acc: unknown): unknown {
  return cons(((v >> 8n) & 255n), cons((v & 255n), acc));
}

/** Push a 32-bit little-endian integer onto a reversed byte accumulator. */
export function xaMachoPushU32(v: unknown, acc: unknown): unknown {
  return cons(
    ((v >> 24n) & 255n),
    cons(((v >> 16n) & 255n), cons(((v >> 8n) & 255n), cons((v & 255n), acc)))
  );
}

/** Push a 64-bit little-endian integer onto a reversed byte accumulator (handles negative values via two's complement). */
export function xaMachoPushU64(v: unknown, acc: unknown): unknown {
  const lo = (v & 4294967295n);
  const hi = ((v >> 32n) & 4294967295n);
  return xaMachoPushU32(hi, xaMachoPushU32(lo, acc));
}

/** Push `cnt` zero bytes onto a reversed byte accumulator. */
export function xaMachoPushZeros(cnt: unknown, acc: unknown): unknown {
  if ((cnt <= 0n)) {
    return acc;
  } else {
    return xaMachoPushZeros(al_wrap((cnt - 1n)), cons(0n, acc));
  }
}

/** Push ASCII characters of string `s` onto a reversed byte accumulator starting at index `i`. */
export function xaMachoPushStrLoop(s: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    return xaMachoPushStrLoop(s, al_wrap((i + 1n)), n, cons((al_at(s, i) & 255n), acc));
  }
}

/** Push a fixed-width NUL-padded ASCII field (e.g. 16-byte segname/sectname) onto a reversed byte accumulator. */
export function xaMachoPushFixedStr(s: unknown, width: unknown, acc: unknown): unknown {
  const n = al_len(s);
  const take = ((n > width) ? width : n);
  const a1 = xaMachoPushStrLoop(s, 0n, take, acc);
  return xaMachoPushZeros(al_wrap((width - take)), a1);
}

/** Convert a vector of byte integers into a plain list of byte integers. */
export function xaMachoVecToListLoop(v: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return reverse(acc);
  } else {
    return xaMachoVecToListLoop(v, al_wrap((i + 1n)), n, cons((al_vec_ref(v, i) & 255n), acc));
  }
}

/** Convert a byte string into a plain list of byte integers. */
export function xaMachoStrToListLoop(s: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return reverse(acc);
  } else {
    return xaMachoStrToListLoop(s, al_wrap((i + 1n)), n, cons((al_at(s, i) & 255n), acc));
  }
}

/** Normalize raw section bytes (list of ints, vector of ints, or string) into a list of byte integers. */
export function xaMachoNormBytesList(bs: unknown): unknown {
  if ((bs === null)) {
    return null;
  } else if (stringp(bs)) {
    return xaMachoStrToListLoop(bs, 0n, al_len(bs), null);
  } else if (vecp(bs)) {
    return xaMachoVecToListLoop(bs, 0n, al_len(bs), null);
  } else if (pairp(bs)) {
    return bs;
  } else {
    throw new Error("xa-obj-macho-emit: section bytes must be list, vec, or string");
  }
}

/** Close a reversed block of small byte strings into one string pushed onto the reversed done list (no-op when empty). */
export function xaMachoCloseBlk(blk: unknown, done: unknown): unknown {
  if ((blk === null)) {
    return done;
  } else {
    return cons(bytesConcat(reverse(blk)), done);
  }
}

/** Join a reversed list of finished chunk strings into one flat string ("" when empty). */
export function xaMachoJoinDone(done: unknown): unknown {
  if ((done === null)) {
    return "";
  } else {
    return bytesConcat(reverse(done));
  }
}

/**
 * Convert a byte-integer list into a flat string, packing 4 bytes per chunk and closing a 4 KiB block every 1024 chunks
 * so the transient garbage stays bounded and only flat strings stay live (avoids OOM on multi-MB sections).
 */
export function xaMachoBlistStrLoop(bs: unknown, blk: unknown, nblk: unknown, done: unknown): unknown {
  if ((bs === null)) {
    return xaMachoJoinDone(xaMachoCloseBlk(blk, done));
  } else if ((nblk >= 1024n)) {
    return xaMachoBlistStrLoop(bs, null, 0n, xaMachoCloseBlk(blk, done));
  } else if (((!(tail(bs) === null)) && (!(tail(tail(bs)) === null)) && (!(tail(tail(tail(bs))) === null)))) {
    const w = ((head(bs) & 255n) | (al_wrap(((head(tail(bs)) & 255n) << 8n)) | (al_wrap(((head(tail(tail(bs))) & 255n) << 16n)) | al_wrap(((head(tail(tail(tail(bs)))) & 255n) << 24n)))));
    return xaMachoBlistStrLoop(tail(tail(tail(tail(bs)))), cons(bytesU32(w), blk), al_wrap((nblk + 1n)), done);
  } else {
    return xaMachoBlistStrLoop(tail(bs), cons(bytesByte((head(bs) & 255n)), blk), al_wrap((nblk + 1n)), done);
  }
}

/** Convert raw section bytes (list of ints, vector of ints, or string) into a flat string. */
export function xaMachoBytesStr(bs: unknown): unknown {
  if ((bs === null)) {
    return "";
  } else if (stringp(bs)) {
    return bs;
  } else if (vecp(bs)) {
    return xaMachoBlistStrLoop(xaMachoVecToListLoop(bs, 0n, al_len(bs), null), null, 0n, null);
  } else if (pairp(bs)) {
    return xaMachoBlistStrLoop(bs, null, 0n, null);
  } else {
    throw new Error("xa-obj-macho-emit: section bytes must be list, vec, or string");
  }
}

/** Return a string of n zero bytes (n is a small alignment pad). */
export function xaMachoZerosStr(n: unknown): unknown {
  return xaMachoBlistStrLoop(xaMachoPushZeros(n, null), null, 0n, null);
}

/** Return the 8-byte little-endian encoding of a 64-bit value (two's complement for negative addends). */
export function xaMachoU64Str(v: unknown): unknown {
  return bytesConcat([bytesU32((v & 4294967295n)), bytesU32(((v >> 32n) & 4294967295n))]);
}

/**
 * Convert __data bytes into a flat string, writing each ascending (off . addend) relocation patch as an 8-byte
 * little-endian addend over the original bytes. Overlapping data relocations fail closed.
 */
export function xaMachoDataStrLoop(bs: unknown, idx: unknown, pats: unknown, blk: unknown, nblk: unknown, done: unknown): unknown {
  if (((!(pats === null)) && (head(head(pats)) < idx))) {
    throw new Error(("xa-obj-macho-emit: overlapping .data relocations at offset " + al_str(head(head(pats)))));
  } else if ((bs === null)) {
    return xaMachoJoinDone(xaMachoCloseBlk(blk, done));
  } else if ((nblk >= 1024n)) {
    return xaMachoDataStrLoop(bs, idx, pats, null, 0n, xaMachoCloseBlk(blk, done));
  } else if (((!(pats === null)) && (head(head(pats)) === idx))) {
    return xaMachoDataStrLoop(xaMachoListDrop(bs, 8n), al_wrap((idx + 8n)), tail(pats), cons(xaMachoU64Str(tail(head(pats))), blk), al_wrap((nblk + 1n)), done);
  } else if ((((pats === null) || (head(head(pats)) >= al_wrap((idx + 4n)))) &&
    (!(tail(bs) === null)) &&
    (!(tail(tail(bs)) === null)) &&
    (!(tail(tail(tail(bs))) === null)))) {
    const w = ((head(bs) & 255n) | (al_wrap(((head(tail(bs)) & 255n) << 8n)) | (al_wrap(((head(tail(tail(bs))) & 255n) << 16n)) | al_wrap(((head(tail(tail(tail(bs)))) & 255n) << 24n)))));
    return xaMachoDataStrLoop(tail(tail(tail(tail(bs)))), al_wrap((idx + 4n)), pats, cons(bytesU32(w), blk), al_wrap((nblk + 1n)), done);
  } else {
    return xaMachoDataStrLoop(tail(bs), al_wrap((idx + 1n)), pats, cons(bytesByte((head(bs) & 255n)), blk), al_wrap((nblk + 1n)), done);
  }
}

/** Drop the first n elements of a list (fewer when the list is shorter). */
export function xaMachoListDrop(xs: unknown, n: unknown): unknown {
  if (((xs === null) || (n <= 0n))) {
    return xs;
  } else {
    return xaMachoListDrop(tail(xs), al_wrap((n - 1n)));
  }
}

/** Deduplicate and sort a list of strings in ascending lexicographic order (insertion/merge helper). */
export function xaMachoDedupStrsLoop(xs: unknown, seen: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const s = head(xs);
    if (seen.has(s)) {
      return xaMachoDedupStrsLoop(tail(xs), seen, acc);
    } else {
      return xaMachoDedupStrsLoop(tail(xs), mapPut(seen, s, true), cons(s, acc));
    }
  }
}

/** Merge two sorted string lists in ascending order. */
export function xaMachoMergeStrs(a: unknown, b: unknown, acc: unknown): unknown {
  if ((a === null)) {
    return xaAppendFast(reverse(acc), b);
  } else if ((b === null)) {
    return xaAppendFast(reverse(acc), a);
  } else if ((xaStrCmp(head(a), head(b)) <= 0n)) {
    return xaMachoMergeStrs(tail(a), b, cons(head(a), acc));
  } else {
    return xaMachoMergeStrs(a, tail(b), cons(head(b), acc));
  }
}

/** Pairwise bottom-up merge pass over a list of sorted string runs. */
export function xaMachoMergeStrRuns(runs: unknown, acc: unknown): unknown {
  if ((runs === null)) {
    return reverse(acc);
  } else if ((tail(runs) === null)) {
    return reverse(cons(head(runs), acc));
  } else {
    return xaMachoMergeStrRuns(tail(tail(runs)), cons(xaMachoMergeStrs(head(runs), head(tail(runs)), null), acc));
  }
}

/** Wrap each element in a singleton run for bottom-up merge sort. */
export function xaMachoWrapRuns(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    return xaMachoWrapRuns(tail(xs), cons([head(xs)], acc));
  }
}

/** Bottom-up merge-sort driver for string runs. */
export function xaMachoSortStrRuns(runs: unknown): unknown {
  if ((runs === null)) {
    return null;
  } else if ((tail(runs) === null)) {
    return head(runs);
  } else {
    return xaMachoSortStrRuns(xaMachoMergeStrRuns(runs, null));
  }
}

/** Sort and deduplicate a list of symbol name strings deterministically. */
export function xaMachoSortDedupStrs(xs: unknown): unknown {
  return xaMachoSortStrRuns(xaMachoWrapRuns(xaMachoDedupStrsLoop(xs, new Map(), null), null));
}

/**
 * Compare two Mach-O relocation pairs (addr . word1) for strict descending r_address order.
 * When addresses match, preserve original relative order (so ADDEND precedes PAGE21/PAGEOFF12).
 */
export function xaMachoMergeRelocs(a: unknown, b: unknown, acc: unknown): unknown {
  if ((a === null)) {
    return xaAppendFast(reverse(acc), b);
  } else if ((b === null)) {
    return xaAppendFast(reverse(acc), a);
  } else if ((head(head(a)) >= head(head(b)))) {
    return xaMachoMergeRelocs(tail(a), b, cons(head(a), acc));
  } else {
    return xaMachoMergeRelocs(a, tail(b), cons(head(b), acc));
  }
}

/** Pairwise bottom-up merge pass over sorted relocation runs. */
export function xaMachoMergeRelocRuns(runs: unknown, acc: unknown): unknown {
  if ((runs === null)) {
    return reverse(acc);
  } else if ((tail(runs) === null)) {
    return reverse(cons(head(runs), acc));
  } else {
    return xaMachoMergeRelocRuns(tail(tail(runs)), cons(xaMachoMergeRelocs(head(runs), head(tail(runs)), null), acc));
  }
}

/** Bottom-up merge-sort driver for relocation runs. */
export function xaMachoSortRelocRuns(runs: unknown): unknown {
  if ((runs === null)) {
    return null;
  } else if ((tail(runs) === null)) {
    return head(runs);
  } else {
    return xaMachoSortRelocRuns(xaMachoMergeRelocRuns(runs, null));
  }
}

/**
 * Sort relocation entries (list of (r_address . r_word1)) in descending r_address order,
 * preserving ADDEND-before-target ordering at identical r_address.
 */
export function xaMachoSortRelocsDesc(rels: unknown): unknown {
  return xaMachoSortRelocRuns(xaMachoWrapRuns(rels, null));
}

/** Return the byte size of the Mach-O section identified by ordinal (1=.text, 2=.data, 3=.bss). */
export function xaMachoSecSize(ord: unknown, secSzs: unknown): unknown {
  if ((ord === 1n)) {
    return nth(0n, secSzs);
  } else if ((ord === 2n)) {
    return nth(1n, secSzs);
  } else {
    return nth(2n, secSzs);
  }
}

/** Build local N_SECT symbol entries and a name -> (sym-idx sec-ord off) lookup map from ObjBundle.local-defs. */
export function xaMachoBuildLocals(locals: unknown, idx: unknown, dataAddr: unknown, bssAddr: unknown, secSzs: unknown, locMap: unknown, symsAcc: unknown): unknown {
  if ((locals === null)) {
    return [idx, locMap, reverse(symsAcc)];
  } else {
    const d = head(locals);
    const nm = xaObjSymName(d);
    const sec = xaObjSymSec(d);
    const off = xaObjSymOff(d);
    const ord = xaMachoSecOrd(sec);
    const secSz = xaMachoSecSize(ord, secSzs);
    const val = al_wrap((xaMachoSecBase(ord, dataAddr, bssAddr) + off));
    const mname = ("l_xa_" + al_str(idx));
    if (((off < 0n) || (off > secSz))) {
      throw new Error(("xa-obj-macho-emit: local symbol offset out of bounds: " + al_str(nm)));
    } else if (locMap.has(nm)) {
      throw new Error(("xa-obj-macho-emit: duplicate local symbol: " + al_str(nm)));
    } else {
      return xaMachoBuildLocals(tail(locals), al_wrap((idx + 1n)), dataAddr, bssAddr, secSzs, mapPut(locMap, nm, [idx, ord, off]), cons([mname, 14n, ord, val], symsAcc));
    }
  }
}

/** Build external defined N_SECT|N_EXT symbol entries (with leading '_') and reject duplicate global symbols. */
export function xaMachoBuildGlobals(globals: unknown, idx: unknown, dataAddr: unknown, bssAddr: unknown, secSzs: unknown, globSeen: unknown, symsAcc: unknown): unknown {
  if ((globals === null)) {
    return [idx, globSeen, reverse(symsAcc)];
  } else {
    const d = head(globals);
    const nm = xaObjSymName(d);
    const sec = xaObjSymSec(d);
    const off = xaObjSymOff(d);
    const ord = xaMachoSecOrd(sec);
    const secSz = xaMachoSecSize(ord, secSzs);
    const val = al_wrap((xaMachoSecBase(ord, dataAddr, bssAddr) + off));
    const mname = ("_" + nm);
    if (((off < 0n) || (off > secSz))) {
      throw new Error(("xa-obj-macho-emit: global symbol offset out of bounds: " + al_str(nm)));
    } else if (globSeen.has(nm)) {
      throw new Error(("xa-obj-macho-emit: duplicate global symbol: " + al_str(nm)));
    } else {
      return xaMachoBuildGlobals(tail(globals), al_wrap((idx + 1n)), dataAddr, bssAddr, secSzs, mapPut(globSeen, nm, idx), cons([mname, 15n, ord, val], symsAcc));
    }
  }
}

/** Build undefined external N_UNDF|N_EXT symbol entries (with leading '_') and name -> sym-idx map. */
export function xaMachoBuildExts(exts: unknown, idx: unknown, globSeen: unknown, extMap: unknown, symsAcc: unknown): unknown {
  if ((exts === null)) {
    return [idx, extMap, reverse(symsAcc)];
  } else {
    const nm = head(exts);
    const mname = ("_" + nm);
    if (globSeen.has(nm)) {
      throw new Error(("xa-obj-macho-emit: external symbol collides with defined global: " + al_str(nm)));
    } else {
      return xaMachoBuildExts(tail(exts), al_wrap((idx + 1n)), globSeen, mapPut(extMap, nm, idx), cons([mname, 1n, 0n, 0n], symsAcc));
    }
  }
}

/** Pack the second 32-bit word of a Mach-O relocation_info entry. */
export function xaMachoRelocWord1(symnum: unknown, pcrel: unknown, rlen: unknown, ext: unknown, rtype: unknown): unknown {
  return ((symnum & 16777215n) | (al_wrap(((pcrel & 1n) << 24n)) | (al_wrap(((rlen & 3n) << 25n)) | (al_wrap(((ext & 1n) << 27n)) | al_wrap(((rtype & 15n) << 28n))))));
}

/** Validate that a signed addend fits in ARM64_RELOC_ADDEND's 24-bit signed field [-8388608, 8388607]. */
export function xaMachoChkAddend24(addend: unknown, symName: unknown): unknown {
  if (((addend >= -8388608n) && (addend <= 8388607n))) {
    return (addend & 16777215n);
  } else {
    throw new Error(("xa-obj-macho-emit: ARM64_RELOC_ADDEND out of 24-bit signed range (" + al_str(addend) + ") for symbol " + al_str(symName)));
  }
}

/** Resolve a relocation target (sym-kind, sym-name) to (sym-idx . base-off), failing closed if missing. */
export function xaMachoResolveTarget(skind: unknown, sname: unknown, locMap: unknown, extMap: unknown): unknown {
  if (al_eq(skind, sym("ext"))) {
    const eidx = extMap.get(sname);
    if ((eidx === null)) {
      throw new Error(("xa-obj-macho-emit: missing external symbol in ext-syms: " + al_str(sname)));
    } else {
      return cons(eidx, 0n);
    }
  } else if ((al_eq(skind, sym("text")) || al_eq(skind, sym("data")) || al_eq(skind, sym("bss")))) {
    const linfo = locMap.get(sname);
    if ((linfo === null)) {
      throw new Error(("xa-obj-macho-emit: internal reloc target missing from local-defs: " + al_str(sname)));
    } else {
      const wantOrd = xaMachoSecOrd(skind);
      if ((!(nth(1n, linfo) === wantOrd))) {
        throw new Error(("xa-obj-macho-emit: local symbol section mismatch for " + al_str(sname)));
      } else {
        return cons(nth(0n, linfo), nth(2n, linfo));
      }
    }
  } else {
    throw new Error(("xa-obj-macho-emit: invalid relocation sym-kind: " + al_str(skind)));
  }
}

/** Encode all .text relocations into Mach-O relocation_info pairs, validating ranges and alignments. */
export function xaMachoEncodeTrelocs(trelocs: unknown, textSz: unknown, locMap: unknown, extMap: unknown, acc: unknown): unknown {
  if ((trelocs === null)) {
    return xaMachoSortRelocsDesc(reverse(acc));
  } else {
    const r = head(trelocs);
    const off = xaObjTrOff(r);
    const kind = xaObjTrKind(r);
    const skind = xaObjTrSkind(r);
    const sname = xaObjTrSname(r);
    const addend = xaObjTrAddend(r);
    if (((off < 0n) || ((off + 4n) > textSz) || (!((off & 3n) === 0n)))) {
      throw new Error(("xa-obj-macho-emit: invalid .text reloc offset " + al_str(off) + " for " + al_str(sname)));
    } else {
      const tgt = xaMachoResolveTarget(skind, sname, locMap, extMap);
      const sidx = head(tgt);
      const baseOff = tail(tgt);
      if ((al_eq(kind, sym("a64-call26")) || al_eq(kind, sym("a64-jump26")))) {
        if ((!(addend === 0n))) {
          throw new Error(("xa-obj-macho-emit: non-zero addend on branch26 for " + al_str(sname)));
        } else {
          const w1 = xaMachoRelocWord1(sidx, 1n, 2n, 1n, 2n);
          return xaMachoEncodeTrelocs(tail(trelocs), textSz, locMap, extMap, cons(cons(off, w1), acc));
        }
      } else if (al_eq(kind, sym("a64-adrp"))) {
        const wPg = xaMachoRelocWord1(sidx, 1n, 2n, 1n, 3n);
        const acc1 = (
          (addend === 0n)
            ? acc
            : (() => {
              const a24 = xaMachoChkAddend24(addend, sname);
              return cons(cons(off, xaMachoRelocWord1(a24, 0n, 2n, 0n, 10n)), acc);
            })()
        );
        return xaMachoEncodeTrelocs(tail(trelocs), textSz, locMap, extMap, cons(cons(off, wPg), acc1));
      } else if ((al_eq(kind, sym("a64-add-lo12")) ||
        al_eq(kind, sym("a64-ldst64-lo12")) ||
        al_eq(kind, sym("a64-ldst32-lo12")) ||
        al_eq(kind, sym("a64-ldst16-lo12")) ||
        al_eq(kind, sym("a64-ldst8-lo12")))) {
        const effOff = (baseOff + addend);
        const _al = (al_eq(kind, sym("a64-ldst64-lo12")) ? (
          ((effOff & 7n) === 0n)
            ? true
            : (() => { throw new Error(("xa-obj-macho-emit: unaligned ldst64-lo12 for " + al_str(sname))); })()
        ) : (al_eq(kind, sym("a64-ldst32-lo12")) ? (
          ((effOff & 3n) === 0n)
            ? true
            : (() => { throw new Error(("xa-obj-macho-emit: unaligned ldst32-lo12 for " + al_str(sname))); })()
        ) : (al_eq(kind, sym("a64-ldst16-lo12")) ? (
          ((effOff & 1n) === 0n)
            ? true
            : (() => { throw new Error(("xa-obj-macho-emit: unaligned ldst16-lo12 for " + al_str(sname))); })()
        ) : true)));
        const wLo = xaMachoRelocWord1(sidx, 0n, 2n, 1n, 4n);
        const acc1 = (
          (addend === 0n)
            ? acc
            : (() => {
              const a24 = xaMachoChkAddend24(addend, sname);
              return cons(cons(off, xaMachoRelocWord1(a24, 0n, 2n, 0n, 10n)), acc);
            })()
        );
        return xaMachoEncodeTrelocs(tail(trelocs), textSz, locMap, extMap, cons(cons(off, wLo), acc1));
      } else {
        throw new Error(("xa-obj-macho-emit: unsupported AArch64 text reloc kind: " + al_str(kind)));
      }
    }
  }
}

/**
 * Encode all .data 64-bit pointer relocations into ARM64_RELOC_UNSIGNED pairs and collect (off . addend) patches;
 * returns (ascending-patches . descending-relocs).
 */
export function xaMachoEncodeDrelocs(drelocs: unknown, dataSz: unknown, locMap: unknown, extMap: unknown, pm: unknown, acc: unknown): unknown {
  if ((drelocs === null)) {
    return cons(reverse(xaMachoSortRelocsDesc(reverse(pm))), xaMachoSortRelocsDesc(reverse(acc)));
  } else {
    const r = head(drelocs);
    const off = xaObjDrOff(r);
    const skind = xaObjDrSkind(r);
    const sname = xaObjDrSname(r);
    const addend = xaObjDrAddend(r);
    if (((off < 0n) || ((off + 8n) > dataSz))) {
      throw new Error(("xa-obj-macho-emit: invalid .data reloc offset " + al_str(off) + " for " + al_str(sname)));
    } else {
      const tgt = xaMachoResolveTarget(skind, sname, locMap, extMap);
      const sidx = head(tgt);
      const pm1 = cons(cons(off, addend), pm);
      const w1 = xaMachoRelocWord1(sidx, 0n, 3n, 1n, 0n);
      return xaMachoEncodeDrelocs(tail(drelocs), dataSz, locMap, extMap, pm1, cons(cons(off, w1), acc));
    }
  }
}

/**
 * Build the NUL-terminated string table and assign n_strx offsets to each symbol record (name n_type n_sect n_value).
 * str-acc is a reversed list of chunk strings; returns (size flat-string nlists).
 */
export function xaMachoBuildStrtab(syms: unknown, curOff: unknown, strAcc: unknown, nlistAcc: unknown): unknown {
  if ((syms === null)) {
    const pad = al_wrap((xaMachoAlignUp(curOff, 8n) - curOff));
    const strAcc2 = cons(xaMachoZerosStr(pad), strAcc);
    return [al_wrap((curOff + pad)), bytesConcat(reverse(strAcc2)), reverse(nlistAcc)];
  } else {
    const s = head(syms);
    const nm = nth(0n, s);
    const nty = nth(1n, s);
    const nsec = nth(2n, s);
    const nval = nth(3n, s);
    const slen = al_wrap((al_len(nm) + 1n));
    const strAcc1 = cons(bytesByte(0n), cons(nm, strAcc));
    return xaMachoBuildStrtab(tail(syms), al_wrap((curOff + slen)), strAcc1, cons([curOff, nty, nsec, nval], nlistAcc));
  }
}

/** Push an 80-byte Mach-O section_64 header onto the reversed byte accumulator. */
export function xaMachoPushSect64(sectname: unknown, segname: unknown, addr: unknown, sz: unknown, off: unknown, align: unknown, reloff: unknown, nreloc: unknown, flags: unknown, acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaMachoPushFixedStr(sectname, 16n, __th_1);
  const __th_3 = xaMachoPushFixedStr(segname, 16n, __th_2);
  const __th_4 = xaMachoPushU64(addr, __th_3);
  const __th_5 = xaMachoPushU64(sz, __th_4);
  const __th_6 = xaMachoPushU32(off, __th_5);
  const __th_7 = xaMachoPushU32(align, __th_6);
  const __th_8 = xaMachoPushU32(reloff, __th_7);
  const __th_9 = xaMachoPushU32(nreloc, __th_8);
  const __th_10 = xaMachoPushU32(flags, __th_9);
  const __th_11 = xaMachoPushU32(0n, __th_10);
  const __th_12 = xaMachoPushU32(0n, __th_11);
  return xaMachoPushU32(0n, __th_12);
}

/** Encode Mach-O relocation_info (r_address . r_word1) pairs as a flat string in bounded 512-entry blocks. */
export function xaMachoRelocsStrLoop(rels: unknown, blk: unknown, nblk: unknown, done: unknown): unknown {
  if ((rels === null)) {
    return xaMachoJoinDone(xaMachoCloseBlk(blk, done));
  } else if ((nblk >= 512n)) {
    return xaMachoRelocsStrLoop(rels, null, 0n, xaMachoCloseBlk(blk, done));
  } else {
    const r = head(rels);
    return xaMachoRelocsStrLoop(tail(rels), cons(bytesU32((tail(r) & 4294967295n)), cons(bytesU32((head(r) & 4294967295n)), blk)), al_wrap((nblk + 1n)), done);
  }
}

/** Encode nlist_64 records (n_strx n_type n_sect n_value) as a flat string in bounded 512-entry blocks. */
export function xaMachoNlistsStrLoop(nlists: unknown, blk: unknown, nblk: unknown, done: unknown): unknown {
  if ((nlists === null)) {
    return xaMachoJoinDone(xaMachoCloseBlk(blk, done));
  } else if ((nblk >= 512n)) {
    return xaMachoNlistsStrLoop(nlists, null, 0n, xaMachoCloseBlk(blk, done));
  } else {
    const nl = head(nlists);
    return xaMachoNlistsStrLoop(tail(nlists), cons(
      xaMachoU64Str(nth(3n, nl)),
      cons(
        bytesByte(0n),
        cons(
          bytesByte(0n),
          cons(
            bytesByte((nth(2n, nl) & 255n)),
            cons(bytesByte((nth(1n, nl) & 255n)), cons(bytesU32((nth(0n, nl) & 4294967295n)), blk))
          )
        )
      )
    ), al_wrap((nblk + 1n)), done);
  }
}

/**
 * Emit a standard Mach-O 64-bit ARM64 relocatable object (MH_OBJECT) from an ObjBundle as one flat byte string
 * (sections are packed into bounded string blocks, never one cons cell per output byte).
 */
export function xaObjMachoEmit(bundle: unknown): unknown {
  const arch = xaObjBArch(bundle);
  const os = xaObjBOs(bundle);
  const _chkArch = (
    al_equal(arch, "aarch64")
      ? true
      : (() => { throw new Error(("xa-obj-macho-emit: unsupported arch: " + al_str(arch))); })()
  );
  const plat = xaMachoPlatformId(os);
  const minos0 = xaObjBMinos(bundle);
  const minos = ((numberp(minos0) && (minos0 > 0n)) ? minos0 : xaMachoDefaultMinos(os));
  const sdk0 = xaObjBSdk(bundle);
  const sdk = ((numberp(sdk0) && (sdk0 > 0n)) ? sdk0 : 0n);
  const textStr = xaMachoBytesStr(xaObjBText(bundle));
  const dataBs = xaMachoNormBytesList(xaObjBData(bundle));
  const textSz = al_len(textStr);
  const dataSz = xaListLen(dataBs);
  const bssSz = (() => {
    const b = xaObjBBss(bundle);
    if ((numberp(b) && (b > 0n))) {
      return b;
    } else {
      return 0n;
    }
  })();
  const fileoff = 480n;
  const dataAddr = xaMachoAlignUp(textSz, 16n);
  const textPad = al_wrap((dataAddr - textSz));
  const dataOff = al_wrap((fileoff + dataAddr));
  const bssAddr = xaMachoAlignUp(al_wrap((dataAddr + dataSz)), 16n);
  const vmsize = al_wrap((bssAddr + bssSz));
  const filesize = al_wrap((al_wrap((dataOff + dataSz)) - fileoff));
  const secSzs = [textSz, dataSz, bssSz];
  const locRes = xaMachoBuildLocals(xaObjBLocals(bundle), 0n, dataAddr, bssAddr, secSzs, new Map(), null);
  const nLoc = nth(0n, locRes);
  const locMap = nth(1n, locRes);
  const locSyms = nth(2n, locRes);
  const globRes = xaMachoBuildGlobals(xaObjBGlobals(bundle), nLoc, dataAddr, bssAddr, secSzs, new Map(), null);
  const afterGlob = nth(0n, globRes);
  const globSeen = nth(1n, globRes);
  const nExtdef = al_wrap((afterGlob - nLoc));
  const globSyms = nth(2n, globRes);
  const extsSorted = xaMachoSortDedupStrs(xaObjBExts(bundle));
  const extRes = xaMachoBuildExts(extsSorted, afterGlob, globSeen, new Map(), null);
  const nsyms = nth(0n, extRes);
  const extMap = nth(1n, extRes);
  const extSyms = nth(2n, extRes);
  const nUndef = al_wrap((nsyms - afterGlob));
  const allSyms = xaAppendFast(locSyms, xaAppendFast(globSyms, extSyms));
  const trelEnc = xaMachoEncodeTrelocs(xaObjBTrelocs(bundle), textSz, locMap, extMap, null);
  const drelRes = xaMachoEncodeDrelocs(xaObjBDrelocs(bundle), dataSz, locMap, extMap, new Map(), null);
  const dataPats = head(drelRes);
  const drelEnc = tail(drelRes);
  const nTrel = xaListLen(trelEnc);
  const nDrel = xaListLen(drelEnc);
  const afterData = al_wrap((dataOff + dataSz));
  const relBase = xaMachoAlignUp(afterData, 8n);
  const relPad = al_wrap((relBase - afterData));
  const trelOff = ((nTrel > 0n) ? relBase : 0n);
  const drelBase = al_wrap((relBase + al_wrap((nTrel * 8n))));
  const drelOff = ((nDrel > 0n) ? drelBase : 0n);
  const symOff = xaMachoAlignUp(al_wrap((drelBase + al_wrap((nDrel * 8n)))), 8n);
  const strOff = al_wrap((symOff + al_wrap((nsyms * 16n))));
  const stRes = xaMachoBuildStrtab(allSyms, 1n, [bytesByte(0n)], null);
  const strSz = nth(0n, stRes);
  const strBytes = nth(1n, stRes);
  const nlists = nth(2n, stRes);
  const a0 = (() => {
    const __th_1 = null;
    const __th_2 = xaMachoPushU32(4277009103n, __th_1);
    const __th_3 = xaMachoPushU32(16777228n, __th_2);
    const __th_4 = xaMachoPushU32(0n, __th_3);
    const __th_5 = xaMachoPushU32(1n, __th_4);
    const __th_6 = xaMachoPushU32(4n, __th_5);
    const __th_7 = xaMachoPushU32(440n, __th_6);
    const __th_8 = xaMachoPushU32(0n, __th_7);
    return xaMachoPushU32(0n, __th_8);
  })();
  const a1 = (() => {
    const __th_1 = a0;
    const __th_2 = xaMachoPushU32(25n, __th_1);
    const __th_3 = xaMachoPushU32(312n, __th_2);
    const __th_4 = xaMachoPushFixedStr("", 16n, __th_3);
    const __th_5 = xaMachoPushU64(0n, __th_4);
    const __th_6 = xaMachoPushU64(vmsize, __th_5);
    const __th_7 = xaMachoPushU64(fileoff, __th_6);
    const __th_8 = xaMachoPushU64(filesize, __th_7);
    const __th_9 = xaMachoPushU32(7n, __th_8);
    const __th_10 = xaMachoPushU32(7n, __th_9);
    const __th_11 = xaMachoPushU32(3n, __th_10);
    return xaMachoPushU32(0n, __th_11);
  })();
  const a2 = (() => {
    const __th_1 = a1;
    const __th_2 = xaMachoPushSect64("__text", "__TEXT", 0n, textSz, fileoff, 4n, trelOff, nTrel, 2147484672n, __th_1);
    const __th_3 = xaMachoPushSect64("__data", "__DATA", dataAddr, dataSz, dataOff, 4n, drelOff, nDrel, 0n, __th_2);
    return xaMachoPushSect64("__bss", "__DATA", bssAddr, bssSz, 0n, 4n, 0n, 0n, 1n, __th_3);
  })();
  const a3 = (() => {
    const __th_1 = a2;
    const __th_2 = xaMachoPushU32(50n, __th_1);
    const __th_3 = xaMachoPushU32(24n, __th_2);
    const __th_4 = xaMachoPushU32(plat, __th_3);
    const __th_5 = xaMachoPushU32(minos, __th_4);
    const __th_6 = xaMachoPushU32(sdk, __th_5);
    return xaMachoPushU32(0n, __th_6);
  })();
  const a4 = (() => {
    const __th_1 = a3;
    const __th_2 = xaMachoPushU32(2n, __th_1);
    const __th_3 = xaMachoPushU32(24n, __th_2);
    const __th_4 = xaMachoPushU32(symOff, __th_3);
    const __th_5 = xaMachoPushU32(nsyms, __th_4);
    const __th_6 = xaMachoPushU32(strOff, __th_5);
    return xaMachoPushU32(strSz, __th_6);
  })();
  const a5 = (() => {
    const __th_1 = a4;
    const __th_2 = xaMachoPushU32(11n, __th_1);
    const __th_3 = xaMachoPushU32(80n, __th_2);
    const __th_4 = xaMachoPushU32(0n, __th_3);
    const __th_5 = xaMachoPushU32(nLoc, __th_4);
    const __th_6 = xaMachoPushU32(nLoc, __th_5);
    const __th_7 = xaMachoPushU32(nExtdef, __th_6);
    const __th_8 = xaMachoPushU32(afterGlob, __th_7);
    const __th_9 = xaMachoPushU32(nUndef, __th_8);
    return xaMachoPushZeros(48n, __th_9);
  })();
  const hdrStr = xaMachoBlistStrLoop(reverse(xaMachoPushZeros(8n, a5)), null, 0n, null);
  return bytesConcat(
    [
      hdrStr,
      textStr,
      xaMachoZerosStr(textPad),
      xaMachoDataStrLoop(dataBs, 0n, dataPats, null, 0n, null),
      xaMachoZerosStr(relPad),
      xaMachoRelocsStrLoop(trelEnc, null, 0n, null),
      xaMachoRelocsStrLoop(drelEnc, null, 0n, null),
      xaMachoNlistsStrLoop(nlists, null, 0n, null),
      strBytes
    ]
  );
}

