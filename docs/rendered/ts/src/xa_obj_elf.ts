// [Alien pure view (ts) | 83 fns, 0 structs | 1 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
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
function al_sub(s: any, i: any, j: any): any { // sub: byte-string slice. APPROXIMATE: a cut inside a multi-byte character decodes to U+FFFD (JS strings cannot hold raw bytes)
  if (typeof s !== "string") return s.slice(al_idx(i), al_idx(j));
  return new TextDecoder().decode(al_bytes(s).slice(al_idx(i), al_idx(j)));
}
function al_mod(a: any, b: any): any { // integer floored modulo: result has the sign of b
  if (typeof a !== "bigint" || typeof b !== "bigint") throw new TypeError("mod expects integer operands");
  if (b === 0n) throw new Error("division by zero");
  const m = a % b;
  return (m !== 0n && (m < 0n) !== (b < 0n)) ? m + b : m;
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Construct a unified relocatable object bundle consumed by ELF64 and Mach-O emitters. */
export function xaObjMkBundle(arch: unknown, os: unknown, objFmt: unknown, libP: unknown, libPfx: unknown, minos: unknown, sdk: unknown, textBytes: unknown, dataBytes: unknown, bssSize: unknown, textRelocs: unknown, dataRelocs: unknown, localDefs: unknown, globalDefs: unknown, extSyms: unknown): unknown {
  return [
    arch,
    os,
    objFmt,
    libP,
    libPfx,
    minos,
    sdk,
    textBytes,
    dataBytes,
    bssSize,
    textRelocs,
    dataRelocs,
    localDefs,
    globalDefs,
    extSyms
  ];
}

/** Accessors for ObjBundle fields (arch..ext-syms). */
export function xaObjBArch(b: unknown): unknown {
  return nth(0n, b);
}

/** Return the OS name string ("linux", "darwin", "ios", "ios-sim") of an ObjBundle. */
export function xaObjBOs(b: unknown): unknown {
  return nth(1n, b);
}

/** Return the object format string ("elf64" or "macho64") of an ObjBundle. */
export function xaObjBFmt(b: unknown): unknown {
  return nth(2n, b);
}

/** Return non-nil when the ObjBundle targets library mode (--lib). */
export function xaObjBLibP(b: unknown): unknown {
  return nth(3n, b);
}

/** Return the --lib-prefix string for lifecycle symbol exports. */
export function xaObjBLibPfx(b: unknown): unknown {
  return nth(4n, b);
}

/** Return the packed Apple minos version (major<<16 | minor<<8 | patch) or 0. */
export function xaObjBMinos(b: unknown): unknown {
  return nth(5n, b);
}

/** Return the packed Apple sdk version (major<<16 | minor<<8 | patch) or 0. */
export function xaObjBSdk(b: unknown): unknown {
  return nth(6n, b);
}

/** Return the raw .text byte list/vector of an ObjBundle. */
export function xaObjBText(b: unknown): unknown {
  return nth(7n, b);
}

/** Return the raw .data byte list/vector of an ObjBundle. */
export function xaObjBData(b: unknown): unknown {
  return nth(8n, b);
}

/** Return the .bss byte size of an ObjBundle. */
export function xaObjBBss(b: unknown): unknown {
  return nth(9n, b);
}

/** Return the list of text-section relocation descriptors. */
export function xaObjBTrelocs(b: unknown): unknown {
  return nth(10n, b);
}

/** Return the list of data-section 64-bit pointer relocation descriptors. */
export function xaObjBDrelocs(b: unknown): unknown {
  return nth(11n, b);
}

/** Return the list of local symbol definitions (required for every internal reloc target). */
export function xaObjBLocals(b: unknown): unknown {
  return nth(12n, b);
}

/** Return the list of global exported symbol definitions (unprefixed logical C names). */
export function xaObjBGlobals(b: unknown): unknown {
  return nth(13n, b);
}

/** Return the deduplicated list of external undefined C symbol names (unprefixed). */
export function xaObjBExts(b: unknown): unknown {
  return nth(14n, b);
}

/** Construct one .text relocation record: (off kind sym-kind sym-name addend next-off). */
export function xaObjMkTreloc(off: unknown, kind: unknown, symKind: unknown, symName: unknown, addend: unknown, nextOff: unknown): unknown {
  return [off, kind, symKind, symName, addend, nextOff];
}

/** Return the byte offset inside .text of a text relocation record. */
export function xaObjTrOff(r: unknown): unknown {
  return nth(0n, r);
}

/** Return the relocation kind symbol (x64-plt32, x64-pc32, a64-call26, a64-adrp, etc.). */
export function xaObjTrKind(r: unknown): unknown {
  return nth(1n, r);
}

/** Return the target section/binding symbol (ext, text, data, bss). */
export function xaObjTrSkind(r: unknown): unknown {
  return nth(2n, r);
}

/** Return the logical target symbol name string. */
export function xaObjTrSname(r: unknown): unknown {
  return nth(3n, r);
}

/** Return the signed byte addend of a text relocation record. */
export function xaObjTrAddend(r: unknown): unknown {
  return nth(4n, r);
}

/** Return the byte offset of the instruction immediately following this relocation. */
export function xaObjTrNextoff(r: unknown): unknown {
  return nth(5n, r);
}

/** Construct one .data 64-bit pointer relocation record: (off sym-kind sym-name addend). */
export function xaObjMkDreloc(off: unknown, symKind: unknown, symName: unknown, addend: unknown): unknown {
  return [off, symKind, symName, addend];
}

/** Return the byte offset inside .data of a data relocation record. */
export function xaObjDrOff(r: unknown): unknown {
  return nth(0n, r);
}

/** Return the target section/binding symbol (ext, text, data, bss). */
export function xaObjDrSkind(r: unknown): unknown {
  return nth(1n, r);
}

/** Return the logical target symbol name string. */
export function xaObjDrSname(r: unknown): unknown {
  return nth(2n, r);
}

/** Return the signed byte addend of a data relocation record. */
export function xaObjDrAddend(r: unknown): unknown {
  return nth(3n, r);
}

/** Construct one symbol definition record: (name sec off size kind). */
export function xaObjMkSym(name: unknown, sec: unknown, off: unknown, size: unknown, kind: unknown): unknown {
  return [name, sec, off, size, kind];
}

/** Return the symbol name string of a symbol definition record. */
export function xaObjSymName(s: unknown): unknown {
  return nth(0n, s);
}

/** Return the section symbol (text, data, bss) of a symbol definition record. */
export function xaObjSymSec(s: unknown): unknown {
  return nth(1n, s);
}

/** Return the section-relative byte offset of a symbol definition record. */
export function xaObjSymOff(s: unknown): unknown {
  return nth(2n, s);
}

/** Return the byte size of a symbol definition record. */
export function xaObjSymSize(s: unknown): unknown {
  return nth(3n, s);
}

/** Return the symbol kind (func or obj) of a symbol definition record. */
export function xaObjSymKind(s: unknown): unknown {
  return nth(4n, s);
}

/** Return the optional human-readable display name of a symbol definition record, falling back to its internal name. */
export function xaObjSymDisplayName(s: unknown): unknown {
  if ((xaListLen(s) >= 6n)) {
    return nth(5n, s);
  } else {
    return nth(0n, s);
  }
}

/**
 * Map a relocation target label to its object-file symbol name: numeric AIR block labels (catch-return handlers,
 * jump-table arms) become local `.Lxa_blk_<n>` symbols, string labels keep their name.
 */
export function xaObjLblName(lbl: unknown): unknown {
  if (stringp(lbl)) {
    return lbl;
  } else {
    return (".Lxa_blk_" + al_str(lbl));
  }
}

/** Return the section offset recorded for lbl in a label map whose values are offsets or (offset . extra) pairs. */
export function xaObjLblOff(m: unknown, lbl: unknown): unknown {
  const info = m.get(lbl);
  if (pairp(info)) {
    return head(info);
  } else {
    return info;
  }
}

/** Add one local def for numeric block label nm (text if text-m holds it, else data) unless seen already. */
export function xaObjNumLblDef(nm: unknown, textM: unknown, dataM: unknown, seen: unknown, defs: unknown): unknown {
  if (seen.has(nm)) {
    return defs;
  } else if (textM.has(nm)) {
    return cons(xaObjMkSym(xaObjLblName(nm), sym("text"), xaObjLblOff(textM, nm), 0n, sym("func")), defs);
  } else if (dataM.has(nm)) {
    return cons(xaObjMkSym(xaObjLblName(nm), sym("data"), xaObjLblOff(dataM, nm), 0n, sym("obj")), defs);
  } else {
    throw new Error(("xa-obj: relocation against undefined block label " + al_str(nm)));
  }
}

/**
 * Rename numeric block-label targets of text relocations to `.Lxa_blk_<n>`, collecting one local def per label.
 * Returns (renamed-relocs new-defs seen).
 */
export function xaObjMapNumTrelocs(rels: unknown, textM: unknown, dataM: unknown, seen: unknown, defs: unknown, acc: unknown): unknown {
  if ((rels === null)) {
    return [reverse(acc), defs, seen];
  } else {
    const r = head(rels);
    const nm = xaObjTrSname(r);
    if (stringp(nm)) {
      return xaObjMapNumTrelocs(tail(rels), textM, dataM, seen, defs, cons(r, acc));
    } else {
      return xaObjMapNumTrelocs(tail(rels), textM, dataM, mapPut(seen, nm, true), xaObjNumLblDef(nm, textM, dataM, seen, defs), cons(
        xaObjMkTreloc(xaObjTrOff(r), xaObjTrKind(r), xaObjTrSkind(r), xaObjLblName(nm), xaObjTrAddend(r), xaObjTrNextoff(r)),
        acc
      ));
    }
  }
}

/** Data-relocation twin of xa-obj-map-num-trelocs. Returns (renamed-relocs new-defs seen). */
export function xaObjMapNumDrelocs(rels: unknown, textM: unknown, dataM: unknown, seen: unknown, defs: unknown, acc: unknown): unknown {
  if ((rels === null)) {
    return [reverse(acc), defs, seen];
  } else {
    const r = head(rels);
    const nm = xaObjDrSname(r);
    if (stringp(nm)) {
      return xaObjMapNumDrelocs(tail(rels), textM, dataM, seen, defs, cons(r, acc));
    } else {
      return xaObjMapNumDrelocs(tail(rels), textM, dataM, mapPut(seen, nm, true), xaObjNumLblDef(nm, textM, dataM, seen, defs), cons(xaObjMkDreloc(xaObjDrOff(r), xaObjDrSkind(r), xaObjLblName(nm), xaObjDrAddend(r)), acc));
    }
  }
}

/** Start a stream of packed strings as (pending byte count, reversed chunks, reversed flat blocks). */
export function xaObjElfStream(): unknown {
  return [0n, null, null];
}

/** Close the pending block so only flat strings survive beyond the 4 KiB window. */
export function xaObjElfCloseBlock(chunks: unknown, blocks: unknown): unknown {
  if ((chunks === null)) {
    return blocks;
  } else {
    return cons(bytesConcat(reverse(chunks)), blocks);
  }
}

/** Append a packed field, keeping strings of at least 4 KiB as standalone blocks without copying. */
export function xaObjElfPush(s: unknown, acc: unknown): unknown {
  const n = al_len(s);
  const used = head(acc);
  const chunks = head(tail(acc));
  const blocks = nth(2n, acc);
  if ((n >= 4096n)) {
    return [0n, null, cons(s, xaObjElfCloseBlock(chunks, blocks))];
  } else if ((al_wrap((used + n)) > 4096n)) {
    return [n, [s], xaObjElfCloseBlock(chunks, blocks)];
  } else {
    return [al_wrap((used + n)), cons(s, chunks), blocks];
  }
}

/** Flatten a completed stream in file order, including the partial last block. */
export function xaObjElfFinish(acc: unknown): unknown {
  return bytesConcat(reverse(xaObjElfCloseBlock(head(tail(acc)), nth(2n, acc))));
}

/** Append an unsigned 8-bit field to the stream. */
export function xaObjElfPushU8(v: unknown, acc: unknown): unknown {
  return xaObjElfPush(bytesByte((v & 255n)), acc);
}

/** Append a little-endian 16-bit field to the stream. */
export function xaObjElfPushU16(v: unknown, acc: unknown): unknown {
  return xaObjElfPush(al_sub((bytesU32((v & 65535n))), 0n, 2n), acc);
}

/** Append a little-endian 32-bit field to the stream. */
export function xaObjElfPushU32(v: unknown, acc: unknown): unknown {
  return xaObjElfPush(bytesU32((v & 4294967295n)), acc);
}

/** Append a little-endian 64-bit field, including two's-complement relocation addends. */
export function xaObjElfPushU64(v: unknown, acc: unknown): unknown {
  const u = (
    ((v >= -1152921504606846976n) && (v <= 1152921504606846975n))
      ? v
      : al_mod(v, 18446744073709551616n)
  );
  return xaObjElfPush(bytesU64(u), acc);
}

/** Return zero padding for an ELF alignment of at most 16 bytes. */
export function xaObjElfZeros(n: unknown): unknown {
  return al_sub((bytesConcat([bytesU64(0n), bytesU64(0n)])), 0n, n);
}

/** Append string bytes with their ELF string-table terminator. */
export function xaObjElfPushCstr(s: unknown, acc: unknown): unknown {
  return xaObjElfPushU8(0n, xaObjElfPush(s, acc));
}

/** Pack four payload byte integers per chunk, matching the Mach-O block emitter. */
export function xaObjElfPack4(a: unknown, b: unknown, c: unknown, d: unknown): unknown {
  return bytesU32(((a & 255n) | (al_wrap(((b & 255n) << 8n)) | (al_wrap(((c & 255n) << 16n)) | al_wrap(((d & 255n) << 24n))))));
}

/** Pack a list directly into flat blocks without copying the source list. */
export function xaObjElfListStream(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return xaObjElfFinish(acc);
  } else if (((!(tail(xs) === null)) && (!(tail(tail(xs)) === null)) && (!(tail(tail(tail(xs))) === null)))) {
    return xaObjElfListStream(tail(tail(tail(tail(xs)))), xaObjElfPush(xaObjElfPack4(head(xs), head(tail(xs)), head(tail(tail(xs))), head(tail(tail(tail(xs))))), acc));
  } else {
    return xaObjElfListStream(tail(xs), xaObjElfPushU8(head(xs), acc));
  }
}

/** Pack vector bytes directly, without first building a byte list. */
export function xaObjElfVecStream(v: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return xaObjElfFinish(acc);
  } else if ((al_wrap((i + 4n)) <= n)) {
    return xaObjElfVecStream(v, al_wrap((i + 4n)), n, xaObjElfPush(xaObjElfPack4(al_at(v, i), al_at(v, al_wrap((i + 1n))), al_at(v, al_wrap((i + 2n))), al_at(v, al_wrap((i + 3n)))), acc));
  } else {
    return xaObjElfVecStream(v, al_wrap((i + 1n)), n, xaObjElfPushU8(al_at(v, i), acc));
  }
}

/** Return the byte length of a section payload (list, string, or vec). */
export function xaObjElfPayloadLen(p: unknown): unknown {
  if ((p === null)) {
    return 0n;
  } else if (pairp(p)) {
    return xaListLen(p);
  } else if (stringp(p)) {
    return al_len(p);
  } else if (vecp(p)) {
    return al_len(p);
  } else {
    throw new Error("xa-obj-elf-emit: section payload must be byte list, string, or vec");
  }
}

/** Reuse binary strings and flatten list or vector payloads in bounded blocks. */
export function xaObjElfPayloadStr(p: unknown): unknown {
  if ((p === null)) {
    return "";
  } else if (stringp(p)) {
    return p;
  } else if (pairp(p)) {
    return xaObjElfListStream(p, xaObjElfStream());
  } else if (vecp(p)) {
    return xaObjElfVecStream(p, 0n, al_len(p), xaObjElfStream());
  } else {
    throw new Error("xa-obj-elf-emit: unsupported section payload");
  }
}

/** Round n up to a multiple of align (power of two). */
export function xaObjElfAlign(n: unknown, align: unknown): unknown {
  const mask = al_wrap((align - 1n));
  return (al_wrap((n + mask)) & al_wrap((0n - align)));
}

/** Map logical section symbol (text, data, bss) to its ELF64 section header index (1, 2, 3). */
export function xaObjElfSecShndx(sec: unknown): unknown {
  if ((al_eq(sec, sym("text")) || al_equal(sec, "text"))) {
    return 1n;
  } else if ((al_eq(sec, sym("data")) || al_equal(sec, "data"))) {
    return 2n;
  } else if ((al_eq(sec, sym("bss")) || al_equal(sec, "bss"))) {
    return 3n;
  } else {
    throw new Error(("xa-obj-elf-emit: invalid section " + al_str(sec)));
  }
}

/** Return byte size of section sec from (text-sz data-sz bss-sz). */
export function xaObjElfSecSize(sec: unknown, textSz: unknown, dataSz: unknown, bssSz: unknown): unknown {
  if ((al_eq(sec, sym("text")) || al_equal(sec, "text"))) {
    return textSz;
  } else if ((al_eq(sec, sym("data")) || al_equal(sec, "data"))) {
    return dataSz;
  } else if ((al_eq(sec, sym("bss")) || al_equal(sec, "bss"))) {
    return bssSz;
  } else {
    throw new Error(("xa-obj-elf-emit: invalid section " + al_str(sec)));
  }
}

/** Map symbol kind (func, obj, notype) to ELF64 STT_* constant. */
export function xaObjElfSymType(kind: unknown): unknown {
  if ((al_eq(kind, sym("func")) || al_equal(kind, "func"))) {
    return 2n;
  } else if ((al_eq(kind, sym("obj")) || al_equal(kind, "obj"))) {
    return 1n;
  } else {
    return 0n;
  }
}

/** Insert string into sorted unique list using xa-str-cmp. */
export function xaObjElfInsertSorted(s: unknown, xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return xaRevPrepend(acc, [s]);
  } else if (al_equal(s, head(xs))) {
    return xaRevPrepend(acc, xs);
  } else if ((xaStrCmp(s, head(xs)) < 0n)) {
    return xaRevPrepend(acc, cons(s, xs));
  } else {
    return xaObjElfInsertSorted(s, tail(xs), cons(head(xs), acc));
  }
}

/** Deduplicate and sort external symbol name strings deterministically. */
export function xaObjElfSortUniqueStrs(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else {
    return xaObjElfSortUniqueStrs(tail(xs), xaObjElfInsertSorted(head(xs), acc, null));
  }
}

/** Build a lookup map of local-defs (name -> sym-rec) and validate section bounds. */
export function xaObjElfIndexLocals(defs: unknown, textSz: unknown, dataSz: unknown, bssSz: unknown, m: unknown): unknown {
  if ((defs === null)) {
    return m;
  } else {
    const d = head(defs);
    const nm = xaObjSymName(d);
    const sec = xaObjSymSec(d);
    const off = xaObjSymOff(d);
    const sz = xaObjSymSize(d);
    const lim = xaObjElfSecSize(sec, textSz, dataSz, bssSz);
    if (((off < 0n) || (off > lim) || (sz < 0n) || ((off + sz) > lim))) {
      throw new Error(("xa-obj-elf-emit: local symbol out of section bounds: " + nm));
    } else {
      return xaObjElfIndexLocals(tail(defs), textSz, dataSz, bssSz, mapPut(m, nm, d));
    }
  }
}

/** Validate global-defs for duplicates and section bounds, returning a set map of global names. */
export function xaObjElfCheckGlobals(defs: unknown, textSz: unknown, dataSz: unknown, bssSz: unknown, seen: unknown): unknown {
  if ((defs === null)) {
    return seen;
  } else {
    const d = head(defs);
    const nm = xaObjSymName(d);
    const sec = xaObjSymSec(d);
    const off = xaObjSymOff(d);
    const sz = xaObjSymSize(d);
    const lim = xaObjElfSecSize(sec, textSz, dataSz, bssSz);
    if (seen.has(nm)) {
      throw new Error(("xa-obj-elf-emit: duplicate global symbol: " + nm));
    } else if (((off < 0n) || (off > lim) || (sz < 0n) || ((off + sz) > lim))) {
      throw new Error(("xa-obj-elf-emit: global symbol out of section bounds: " + nm));
    } else {
      return xaObjElfCheckGlobals(tail(defs), textSz, dataSz, bssSz, mapPut(seen, nm, true));
    }
  }
}

/** Verify no external symbol collides with a defined global symbol. */
export function xaObjElfCheckExts(exts: unknown, gseen: unknown): unknown {
  if ((exts === null)) {
    return true;
  } else if (gseen.has(head(exts))) {
    throw new Error(("xa-obj-elf-emit: external symbol collides with global definition: " + head(exts)));
  } else {
    return xaObjElfCheckExts(tail(exts), gseen);
  }
}

/** Intern a symbol name into the .strtab builder state (off-map next-off stream). */
export function xaObjElfStrtabAdd(s: unknown, st: unknown): unknown {
  const om = head(st);
  const hit = om.get(s);
  if ((!(hit === null))) {
    return cons(hit, st);
  } else {
    const off = head(tail(st));
    const stream = xaObjElfPushCstr(s, nth(2n, st));
    const noff = al_wrap((off + al_wrap((al_len(s) + 1n))));
    return cons(off, [mapPut(om, s, off), noff, stream]);
  }
}

/** Encode one 24-byte Elf64_Sym entry into the symbol stream. */
export function xaObjElfPushSym(stName: unknown, stInfo: unknown, stOther: unknown, stShndx: unknown, stValue: unknown, stSize: unknown, acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaObjElfPushU32(stName, __th_1);
  const __th_3 = xaObjElfPushU8(stInfo, __th_2);
  const __th_4 = xaObjElfPushU8(stOther, __th_3);
  const __th_5 = xaObjElfPushU16(stShndx, __th_4);
  const __th_6 = xaObjElfPushU64(stValue, __th_5);
  return xaObjElfPushU64(stSize, __th_6);
}

/** Append defined symbols to .symtab and .strtab, returning the symbol stream followed by the string-table state. */
export function xaObjElfEmitDefSyms(defs: unknown, bind: unknown, symAcc: unknown, strSt: unknown): unknown {
  if ((defs === null)) {
    return cons(symAcc, strSt);
  } else {
    const d = head(defs);
    const nm = ((bind === 0n) ? xaObjSymDisplayName(d) : xaObjSymName(d));
    const shndx = xaObjElfSecShndx(xaObjSymSec(d));
    const off = xaObjSymOff(d);
    const sz = xaObjSymSize(d);
    const stt = xaObjElfSymType(xaObjSymKind(d));
    const info = (al_wrap((bind << 4n)) | stt);
    const sr = xaObjElfStrtabAdd(nm, strSt);
    const nsym = xaObjElfPushSym(head(sr), info, 0n, shndx, off, sz, symAcc);
    return xaObjElfEmitDefSyms(tail(defs), bind, nsym, tail(sr));
  }
}

/** Append undefined external symbols to .symtab and .strtab, recording name -> symtab index. */
export function xaObjElfEmitExtSyms(exts: unknown, idx: unknown, extIdxM: unknown, symAcc: unknown, strSt: unknown): unknown {
  if ((exts === null)) {
    return [extIdxM, symAcc, strSt];
  } else {
    const nm = head(exts);
    const sr = xaObjElfStrtabAdd(nm, strSt);
    const nsym = xaObjElfPushSym(head(sr), 16n, 0n, 0n, 0n, 0n, symAcc);
    return xaObjElfEmitExtSyms(tail(exts), al_wrap((idx + 1n)), mapPut(extIdxM, nm, idx), nsym, tail(sr));
  }
}

/** Encode one 24-byte Elf64_Rela entry into the relocation stream. */
export function xaObjElfPushRela(rOff: unknown, symIdx: unknown, rType: unknown, rAddend: unknown, acc: unknown): unknown {
  const rInfo = ((symIdx * 4294967296n) + rType);
  const __th_1 = acc;
  const __th_2 = xaObjElfPushU64(rOff, __th_1);
  const __th_3 = xaObjElfPushU64(rInfo, __th_2);
  return xaObjElfPushU64(rAddend, __th_3);
}

/** Fail-closed check that addend fits within small PIC signed 32-bit range (±2 GiB). */
export function xaObjElfChkPicAddend(a: unknown, ctx: unknown): unknown {
  if (((a < -2147483648n) || (a > 2147483647n))) {
    throw new Error(("xa-obj-elf-emit: small-PIC addend overflow in " + (ctx + (": " + al_str(a)))));
  } else {
    return a;
  }
}

/** Resolve an internal relocation target symbol against local-defs, verifying existence and section match. */
export function xaObjElfResolveLocal(skind: unknown, sname: unknown, localM: unknown): unknown {
  const ldef = localM.get(sname);
  if ((ldef === null)) {
    throw new Error(("xa-obj-elf-emit: unresolved internal reloc symbol: " + sname));
  } else {
    const lsec = xaObjSymSec(ldef);
    if ((!(xaObjElfSecShndx(lsec) === xaObjElfSecShndx(skind)))) {
      throw new Error(("xa-obj-elf-emit: section mismatch for symbol " + (sname + (": expected " + (al_str(skind) + (", got " + al_str(lsec)))))));
    } else {
      return cons(xaObjElfSecShndx(skind), xaObjSymOff(ldef));
    }
  }
}

/** Resolve an external relocation symbol against the undefined symbol index map. */
export function xaObjElfResolveExt(sname: unknown, extIdxM: unknown): unknown {
  const idx = extIdxM.get(sname);
  if ((idx === null)) {
    throw new Error(("xa-obj-elf-emit: unresolved external symbol: " + sname));
  } else {
    return idx;
  }
}

/** Validate and append one x86-64 .text relocation to the .rela.text stream. */
export function xaObjElfEmitX64Treloc(r: unknown, textSz: unknown, localM: unknown, extIdxM: unknown, acc: unknown): unknown {
  const off = xaObjTrOff(r);
  const kind = xaObjTrKind(r);
  const skind = xaObjTrSkind(r);
  const sname = xaObjTrSname(r);
  const addend = xaObjTrAddend(r);
  const nextoff = xaObjTrNextoff(r);
  const delta = ((nextoff > off) ? al_wrap((nextoff - off)) : 4n);
  if (((off < 0n) || ((off + 4n) > textSz))) {
    throw new Error(("xa-obj-elf-emit: x86-64 text reloc offset out of bounds: " + al_str(off)));
  } else if ((al_eq(kind, sym("x64-plt32")) || al_equal(kind, "x64-plt32"))) {
    if ((al_eq(skind, sym("ext")) || al_equal(skind, "ext"))) {
      const sidx = xaObjElfResolveExt(sname, extIdxM);
      const ra = al_wrap((addend - delta));
      xaObjElfChkPicAddend(ra, sname);
      return xaObjElfPushRela(off, sidx, 4n, ra, acc);
    } else {
      const lr = xaObjElfResolveLocal(skind, sname, localM);
      const ra = al_wrap(((tail(lr) + addend) - delta));
      xaObjElfChkPicAddend(ra, sname);
      return xaObjElfPushRela(off, head(lr), 4n, ra, acc);
    }
  } else if ((al_eq(kind, sym("x64-pc32")) || al_equal(kind, "x64-pc32"))) {
    if ((al_eq(skind, sym("ext")) || al_equal(skind, "ext"))) {
      const sidx = xaObjElfResolveExt(sname, extIdxM);
      const ra = al_wrap((addend - delta));
      xaObjElfChkPicAddend(ra, sname);
      return xaObjElfPushRela(off, sidx, 2n, ra, acc);
    } else {
      const lr = xaObjElfResolveLocal(skind, sname, localM);
      const ra = al_wrap(((tail(lr) + addend) - delta));
      xaObjElfChkPicAddend(ra, sname);
      return xaObjElfPushRela(off, head(lr), 2n, ra, acc);
    }
  } else {
    throw new Error(("xa-obj-elf-emit: unsupported x86-64 text reloc kind: " + al_str(kind)));
  }
}

/** Validate and append one AArch64 .text relocation to the .rela.text stream. */
export function xaObjElfEmitA64Treloc(r: unknown, textSz: unknown, localM: unknown, extIdxM: unknown, acc: unknown): unknown {
  const off = xaObjTrOff(r);
  const kind = xaObjTrKind(r);
  const skind = xaObjTrSkind(r);
  const sname = xaObjTrSname(r);
  const addend = xaObjTrAddend(r);
  if (((off < 0n) || ((off + 4n) > textSz) || (!((off & 3n) === 0n)))) {
    throw new Error(("xa-obj-elf-emit: AArch64 text reloc offset invalid/unaligned: " + al_str(off)));
  } else if ((al_eq(kind, sym("a64-call26")) ||
    al_equal(kind, "a64-call26") ||
    al_eq(kind, sym("a64-jump26")) ||
    al_equal(kind, "a64-jump26"))) {
    const rtype = ((al_eq(kind, sym("a64-call26")) || al_equal(kind, "a64-call26")) ? 283n : 282n);
    const sidx = (
      (al_eq(skind, sym("ext")) || al_equal(skind, "ext"))
        ? xaObjElfResolveExt(sname, extIdxM)
        : head(xaObjElfResolveLocal(skind, sname, localM))
    );
    const ra = (
      (al_eq(skind, sym("ext")) || al_equal(skind, "ext"))
        ? addend
        : (tail(xaObjElfResolveLocal(skind, sname, localM)) + addend)
    );
    xaObjElfChkPicAddend(ra, sname);
    return xaObjElfPushRela(off, sidx, rtype, ra, acc);
  } else if ((al_eq(kind, sym("a64-adrp")) ||
    al_equal(kind, "a64-adrp") ||
    al_eq(kind, sym("a64-add-lo12")) ||
    al_equal(kind, "a64-add-lo12") ||
    al_eq(kind, sym("a64-ldst64-lo12")) ||
    al_equal(kind, "a64-ldst64-lo12") ||
    al_eq(kind, sym("a64-ldst32-lo12")) ||
    al_equal(kind, "a64-ldst32-lo12") ||
    al_eq(kind, sym("a64-ldst16-lo12")) ||
    al_equal(kind, "a64-ldst16-lo12") ||
    al_eq(kind, sym("a64-ldst8-lo12")) ||
    al_equal(kind, "a64-ldst8-lo12"))) {
    const lr = xaObjElfResolveLocal(skind, sname, localM);
    const sidx = head(lr);
    const ra = (tail(lr) + addend);
    const rtype = ((al_eq(kind, sym("a64-adrp")) || al_equal(kind, "a64-adrp")) ? 275n : ((al_eq(kind, sym("a64-add-lo12")) || al_equal(kind, "a64-add-lo12")) ? 277n : ((al_eq(kind, sym("a64-ldst64-lo12")) || al_equal(kind, "a64-ldst64-lo12")) ? (
      (!((ra & 7n) === 0n))
        ? (() => { throw new Error(("xa-obj-elf-emit: misaligned 8B target for a64-ldst64-lo12: " + sname)); })()
        : 286n
    ) : ((al_eq(kind, sym("a64-ldst32-lo12")) || al_equal(kind, "a64-ldst32-lo12")) ? (
      (!((ra & 3n) === 0n))
        ? (() => { throw new Error(("xa-obj-elf-emit: misaligned 4B target for a64-ldst32-lo12: " + sname)); })()
        : 285n
    ) : ((al_eq(kind, sym("a64-ldst16-lo12")) || al_equal(kind, "a64-ldst16-lo12")) ? (
      (!((ra & 1n) === 0n))
        ? (() => { throw new Error(("xa-obj-elf-emit: misaligned 2B target for a64-ldst16-lo12: " + sname)); })()
        : 284n
    ) : 278n)))));
    xaObjElfChkPicAddend(ra, sname);
    return xaObjElfPushRela(off, sidx, rtype, ra, acc);
  } else {
    throw new Error(("xa-obj-elf-emit: unsupported AArch64 text reloc kind: " + al_str(kind)));
  }
}

/** Stream all .text relocations in input order. */
export function xaObjElfEmitTrelocs(trelocs: unknown, isX64: unknown, textSz: unknown, localM: unknown, extIdxM: unknown, acc: unknown): unknown {
  if ((trelocs === null)) {
    return acc;
  } else {
    const nacc = (
      al_truthy(isX64)
        ? xaObjElfEmitX64Treloc(head(trelocs), textSz, localM, extIdxM, acc)
        : xaObjElfEmitA64Treloc(head(trelocs), textSz, localM, extIdxM, acc)
    );
    return xaObjElfEmitTrelocs(tail(trelocs), isX64, textSz, localM, extIdxM, nacc);
  }
}

/** Stream all .data pointer relocations in input order. */
export function xaObjElfEmitDrelocs(drelocs: unknown, rtype: unknown, dataSz: unknown, localM: unknown, extIdxM: unknown, acc: unknown): unknown {
  if ((drelocs === null)) {
    return acc;
  } else {
    const r = head(drelocs);
    const off = xaObjDrOff(r);
    const skind = xaObjDrSkind(r);
    const sname = xaObjDrSname(r);
    const addend = xaObjDrAddend(r);
    if (((off < 0n) || ((off + 8n) > dataSz))) {
      throw new Error(("xa-obj-elf-emit: data reloc offset out of bounds: " + al_str(off)));
    } else {
      const nacc = (
        (al_eq(skind, sym("ext")) || al_equal(skind, "ext"))
          ? xaObjElfPushRela(off, xaObjElfResolveExt(sname, extIdxM), rtype, addend, acc)
          : (() => {
            const lr = xaObjElfResolveLocal(skind, sname, localM);
            return xaObjElfPushRela(off, head(lr), rtype, (tail(lr) + addend), acc);
          })()
      );
      return xaObjElfEmitDrelocs(tail(drelocs), rtype, dataSz, localM, extIdxM, nacc);
    }
  }
}

/** Encode the 64-byte ET_REL header, including the ELF64 little-endian identification. */
export function xaObjElfPushEhdr(eMachine: unknown, shoff: unknown, shnum: unknown, shstrndx: unknown, acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaObjElfPushU32(1179403647n, __th_1);
  const __th_3 = xaObjElfPushU32(65794n, __th_2);
  const __th_4 = xaObjElfPush(xaObjElfZeros(8n), __th_3);
  const __th_5 = xaObjElfPushU16(1n, __th_4);
  const __th_6 = xaObjElfPushU16(eMachine, __th_5);
  const __th_7 = xaObjElfPushU32(1n, __th_6);
  const __th_8 = xaObjElfPushU64(0n, __th_7);
  const __th_9 = xaObjElfPushU64(0n, __th_8);
  const __th_10 = xaObjElfPushU64(shoff, __th_9);
  const __th_11 = xaObjElfPushU32(0n, __th_10);
  const __th_12 = xaObjElfPushU16(64n, __th_11);
  const __th_13 = xaObjElfPushU16(0n, __th_12);
  const __th_14 = xaObjElfPushU16(0n, __th_13);
  const __th_15 = xaObjElfPushU16(64n, __th_14);
  const __th_16 = xaObjElfPushU16(shnum, __th_15);
  return xaObjElfPushU16(shstrndx, __th_16);
}

/** Encode one 64-byte Elf64_Shdr entry into the section header stream. */
export function xaObjElfPushShdr(shName: unknown, shType: unknown, shFlags: unknown, shAddr: unknown, shOff: unknown, shSize: unknown, shLink: unknown, shInfo: unknown, shAlign: unknown, shEntsz: unknown, acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaObjElfPushU32(shName, __th_1);
  const __th_3 = xaObjElfPushU32(shType, __th_2);
  const __th_4 = xaObjElfPushU64(shFlags, __th_3);
  const __th_5 = xaObjElfPushU64(shAddr, __th_4);
  const __th_6 = xaObjElfPushU64(shOff, __th_5);
  const __th_7 = xaObjElfPushU64(shSize, __th_6);
  const __th_8 = xaObjElfPushU32(shLink, __th_7);
  const __th_9 = xaObjElfPushU32(shInfo, __th_8);
  const __th_10 = xaObjElfPushU64(shAlign, __th_9);
  return xaObjElfPushU64(shEntsz, __th_10);
}

/**
 * Return true if symbol name nm is a private assembler label (.L*) that should be omitted from .symtab
 * (keeping .Lxa_blk_* catch-return block symbols visible).
 */
export function xaObjElfPrivateLblP(nm: unknown): unknown {
  return (
    al_bool((al_len(nm) >= 2n)) &&
    (
      al_bool((al_at(nm, 0n) === 46n)) &&
      (
        al_bool((al_at(nm, 1n) === 76n)) &&
        al_bool((!((al_len(nm) >= 9n) && al_equal(al_sub(nm, 0n, 9n), ".Lxa_blk_"))))
      )
    )
  );
}

/**
 * Filter out local-defs whose internal names are already exported in global-defs, plus private .L* labels,
 * so .symtab has no duplicate LOCAL+GLOBAL entries or trampoline label bloat.
 */
export function xaObjElfFilterLocals(defs: unknown, gseen: unknown, acc: unknown): unknown {
  if ((defs === null)) {
    return reverse(acc);
  } else {
    const d = head(defs);
    const nm = xaObjSymName(d);
    return xaObjElfFilterLocals(tail(defs), gseen, ((gseen.has(nm) || al_truthy(xaObjElfPrivateLblP(nm))) ? acc : cons(d, acc)));
  }
}

/** Emit a flat ELF64 relocatable object string from an x86-64 or AArch64 ObjBundle. */
export function xaObjElfEmit(bundle: unknown): unknown {
  const arch = xaObjBArch(bundle);
  const isX64 = al_equal(arch, "x86-64");
  const isA64 = al_equal(arch, "aarch64");
  const eMachine = (al_truthy(isX64) ? 62n : (al_truthy(isA64) ? 183n : (() => { throw new Error(("xa-obj-elf-emit: unsupported arch " + al_str(arch))); })()));
  const textP = xaObjBText(bundle);
  const dataP = xaObjBData(bundle);
  const textSz = xaObjElfPayloadLen(textP);
  const dataSz = xaObjElfPayloadLen(dataP);
  const bssSz = xaObjBBss(bundle);
  const _ = (
    ((bssSz < 0n) || (textSz > 2147483647n) || (dataSz > 2147483647n) || (bssSz > 2147483647n))
      ? (() => { throw new Error("xa-obj-elf-emit: section size exceeds small-PIC 2 GiB limit"); })()
      : true
  );
  const localDefs = xaObjBLocals(bundle);
  const globalDefs = xaObjBGlobals(bundle);
  const extSyms = xaObjElfSortUniqueStrs(xaObjBExts(bundle), null);
  const localM = xaObjElfIndexLocals(localDefs, textSz, dataSz, bssSz, new Map());
  const gseen = xaObjElfCheckGlobals(globalDefs, textSz, dataSz, bssSz, new Map());
  const __2 = xaObjElfCheckExts(extSyms, gseen);
  const emitLocals = xaObjElfFilterLocals(localDefs, gseen, null);
  const strSt0 = [new Map(), 1n, xaObjElfPushU8(0n, xaObjElfStream())];
  const sym0 = (() => {
    const __th_1 = xaObjElfStream();
    const __th_2 = xaObjElfPushSym(0n, 0n, 0n, 0n, 0n, 0n, __th_1);
    const __th_3 = xaObjElfPushSym(0n, 3n, 0n, 1n, 0n, 0n, __th_2);
    const __th_4 = xaObjElfPushSym(0n, 3n, 0n, 2n, 0n, 0n, __th_3);
    return xaObjElfPushSym(0n, 3n, 0n, 3n, 0n, 0n, __th_4);
  })();
  const locR = xaObjElfEmitDefSyms(emitLocals, 0n, sym0, strSt0);
  const firstGlobal = al_wrap((4n + xaListLen(emitLocals)));
  const globR = xaObjElfEmitDefSyms(globalDefs, 1n, head(locR), tail(locR));
  const extStart = al_wrap((firstGlobal + xaListLen(globalDefs)));
  const extR = xaObjElfEmitExtSyms(extSyms, extStart, new Map(), head(globR), tail(globR));
  const extIdxM = nth(0n, extR);
  const symBytes = xaObjElfFinish(nth(1n, extR));
  const strStFinal = nth(2n, extR);
  const strBytes = xaObjElfFinish(nth(2n, strStFinal));
  const strSz = al_len(strBytes);
  const symSz = al_len(symBytes);
  const rtBytes = xaObjElfFinish(xaObjElfEmitTrelocs(xaObjBTrelocs(bundle), isX64, textSz, localM, extIdxM, xaObjElfStream()));
  const rdBytes = xaObjElfFinish(xaObjElfEmitDrelocs(xaObjBDrelocs(bundle), (al_truthy(isX64) ? 1n : 257n), dataSz, localM, extIdxM, xaObjElfStream()));
  const rtSz = al_len(rtBytes);
  const rdSz = al_len(rdBytes);
  const shstrBytes = (() => {
    const __th_1 = xaObjElfStream();
    const __th_2 = xaObjElfPushU8(0n, __th_1);
    const __th_3 = xaObjElfPushCstr(".text", __th_2);
    const __th_4 = xaObjElfPushCstr(".data", __th_3);
    const __th_5 = xaObjElfPushCstr(".bss", __th_4);
    const __th_6 = xaObjElfPushCstr(".rela.text", __th_5);
    const __th_7 = xaObjElfPushCstr(".rela.data", __th_6);
    const __th_8 = xaObjElfPushCstr(".symtab", __th_7);
    const __th_9 = xaObjElfPushCstr(".strtab", __th_8);
    const __th_10 = xaObjElfPushCstr(".shstrtab", __th_9);
    const __th_11 = xaObjElfPushCstr(".note.GNU-stack", __th_10);
    return xaObjElfFinish(__th_11);
  })();
  const shstrSz = al_len(shstrBytes);
  const textOff = 64n;
  const dataOff = xaObjElfAlign(al_wrap((textOff + textSz)), 16n);
  const padText = al_wrap((dataOff - al_wrap((textOff + textSz))));
  const afterData = al_wrap((dataOff + dataSz));
  const bssOff = xaObjElfAlign(afterData, 16n);
  const rtOff = xaObjElfAlign(afterData, 8n);
  const padRt = al_wrap((rtOff - afterData));
  const rdOff = al_wrap((rtOff + rtSz));
  const symOff = al_wrap((rdOff + rdSz));
  const strOff = al_wrap((symOff + symSz));
  const shstrOff = al_wrap((strOff + strSz));
  const gnustackOff = al_wrap((shstrOff + shstrSz));
  const shdrOff = xaObjElfAlign(gnustackOff, 8n);
  const padShdr = al_wrap((shdrOff - gnustackOff));
  const ehdr = xaObjElfFinish(xaObjElfPushEhdr(eMachine, shdrOff, 10n, 8n, xaObjElfStream()));
  const shdr = (() => {
    const __th_1 = xaObjElfStream();
    const __th_2 = xaObjElfPushShdr(0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, __th_1);
    const __th_3 = xaObjElfPushShdr(1n, 1n, 6n, 0n, textOff, textSz, 0n, 0n, 16n, 0n, __th_2);
    const __th_4 = xaObjElfPushShdr(7n, 1n, 3n, 0n, dataOff, dataSz, 0n, 0n, 16n, 0n, __th_3);
    const __th_5 = xaObjElfPushShdr(13n, 8n, 3n, 0n, bssOff, bssSz, 0n, 0n, 16n, 0n, __th_4);
    const __th_6 = xaObjElfPushShdr(18n, 4n, 64n, 0n, rtOff, rtSz, 6n, 1n, 8n, 24n, __th_5);
    const __th_7 = xaObjElfPushShdr(29n, 4n, 64n, 0n, rdOff, rdSz, 6n, 2n, 8n, 24n, __th_6);
    const __th_8 = xaObjElfPushShdr(40n, 2n, 0n, 0n, symOff, symSz, 7n, firstGlobal, 8n, 24n, __th_7);
    const __th_9 = xaObjElfPushShdr(48n, 3n, 0n, 0n, strOff, strSz, 0n, 0n, 1n, 0n, __th_8);
    const __th_10 = xaObjElfPushShdr(56n, 3n, 0n, 0n, shstrOff, shstrSz, 0n, 0n, 1n, 0n, __th_9);
    return xaObjElfPushShdr(66n, 1n, 0n, 0n, gnustackOff, 0n, 0n, 0n, 1n, 0n, __th_10);
  })();
  return bytesConcat(
    [
      ehdr,
      xaObjElfPayloadStr(textP),
      xaObjElfZeros(padText),
      xaObjElfPayloadStr(dataP),
      xaObjElfZeros(padRt),
      rtBytes,
      rdBytes,
      symBytes,
      strBytes,
      shstrBytes,
      xaObjElfZeros(padShdr),
      xaObjElfFinish(shdr)
    ]
  );
}

/** Convert a list of byte integers (0..255) into a list of 1-byte strings for bytes-concat. */
export function xaObjBytesToStrs(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    return xaObjBytesToStrs(tail(xs), cons(bytesByte(head(xs)), acc));
  }
}

/** Write a raw object byte list (or binary string) directly to disk at path. */
/** @caps !fs-rw */
export function xaObjWriteFile(path: unknown, byteList: unknown): unknown {
  const bin = (stringp(byteList) ? byteList : bytesConcat(xaObjBytesToStrs(byteList, null)));
  return writeFile(path, bin);
}

