// [Alien pure view (ts) | 42 fns, 0 structs | 3 effectful]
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
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Unsigned little-endian integer of `n` bytes at `off`. */
export function xaDwoRd(b: unknown, off: unknown, n: unknown): unknown {
  return xaDwoRdLoop(b, off, al_wrap((n - 1n)), 0n);
}

/** Accumulate bytes from the most significant one down. */
export function xaDwoRdLoop(b: unknown, off: unknown, k: unknown, acc: unknown): unknown {
  if ((k < 0n)) {
    return acc;
  } else {
    return xaDwoRdLoop(b, off, al_wrap((k - 1n)), al_wrap((al_wrap((acc * 256n)) + al_at(b, al_wrap((off + k))))));
  }
}

/** NUL-terminated string of `b` at `off`. */
export function xaDwoCstrAt(b: unknown, off: unknown): unknown {
  const e = stringFind(b, bytesByte(0n), off);
  return al_sub(b, off, ((e < 0n) ? al_len(b) : e));
}

/** Section header `i` as `#(name type flags addr off size link info align entsize)` (name is the shstrtab offset). */
export function xaDwoShdr(b: unknown, shoff: unknown, i: unknown): unknown {
  const h = al_wrap((shoff + al_wrap((i * 64n))));
  return [
    xaDwoRd(b, h, 4n),
    xaDwoRd(b, al_wrap((h + 4n)), 4n),
    xaDwoRd(b, al_wrap((h + 8n)), 8n),
    xaDwoRd(b, al_wrap((h + 16n)), 8n),
    xaDwoRd(b, al_wrap((h + 24n)), 8n),
    xaDwoRd(b, al_wrap((h + 32n)), 8n),
    xaDwoRd(b, al_wrap((h + 40n)), 4n),
    xaDwoRd(b, al_wrap((h + 44n)), 4n),
    xaDwoRd(b, al_wrap((h + 48n)), 8n),
    xaDwoRd(b, al_wrap((h + 56n)), 8n)
  ];
}

/** All section headers of the object, in index order. */
export function xaDwoShdrs(b: unknown, shoff: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return reverse(acc);
  } else {
    return xaDwoShdrs(b, shoff, al_wrap((i + 1n)), n, cons(xaDwoShdr(b, shoff, i), acc));
  }
}

/** Contents of a section header record ("" for SHT_NOBITS). */
export function xaDwoSecData(b: unknown, h: unknown): unknown {
  if ((al_at(h, 1n) === 8n)) {
    return "";
  } else {
    return al_sub(b, al_at(h, 4n), al_wrap((al_at(h, 4n) + al_at(h, 5n))));
  }
}

/** Names of the sections, resolved through `.shstrtab`. */
export function xaDwoSecNames(b: unknown, hs: unknown, stroff: unknown, acc: unknown): unknown {
  if ((hs === null)) {
    return reverse(acc);
  } else {
    return xaDwoSecNames(b, tail(hs), stroff, cons(xaDwoCstrAt(b, al_wrap((stroff + al_at(head(hs), 0n)))), acc));
  }
}

/**
 * True when the object has exactly the ten-section layout the Alien object writer emits for x86-64 (EM_X86_64) and
 * AArch64 (EM_AARCH64).
 */
export function xaDwoLayoutOkP(b: unknown, names: unknown): unknown {
  return (
    (al_len(b) >= 64n)
      ? (
        al_truthy(stringEqAt(b, 0n, (bytesByte(127n) + "ELF")))
          ? (
            al_bool((xaDwoRd(b, 16n, 2n) === 1n)) &&
            (
              (al_bool((xaDwoRd(b, 18n, 2n) === 62n)) || al_bool((xaDwoRd(b, 18n, 2n) === 183n))) &&
              al_equal(names, [
                "",
                ".text",
                ".data",
                ".bss",
                ".rela.text",
                ".rela.data",
                ".symtab",
                ".strtab",
                ".shstrtab",
                ".note.GNU-stack"
              ])
            )
          )
          : null
      )
      : null
  );
}

/** Symbols of `.symtab` as `#(name info other shndx value size)` records, in index order. */
export function xaDwoSyms(st: unknown, strs: unknown, off: unknown, acc: unknown): unknown {
  if ((al_wrap((off + 24n)) > al_len(st))) {
    return reverse(acc);
  } else {
    return xaDwoSyms(st, strs, al_wrap((off + 24n)), cons(
      [
        xaDwoCstrAt(strs, xaDwoRd(st, off, 4n)),
        al_at(st, al_wrap((off + 4n))),
        al_at(st, al_wrap((off + 5n))),
        xaDwoRd(st, al_wrap((off + 6n)), 2n),
        xaDwoRd(st, al_wrap((off + 8n)), 8n),
        xaDwoRd(st, al_wrap((off + 16n)), 8n)
      ],
      acc
    ));
  }
}

/** Address -> labels map of the `.text` function symbols (jump-table landing and dot labels excluded). */
export function xaDwoCodeLabels(syms: unknown, m: unknown): unknown {
  if ((syms === null)) {
    return m;
  } else {
    const s = head(syms);
    return xaDwoCodeLabels(tail(syms), (
      (((al_at(s, 1n) & 15n) === 2n) &&
        (al_at(s, 3n) === 1n) &&
        al_truthy(xaDwFnLabelP(al_at(s, 0n))))
        ? mapPut(m, al_at(s, 4n), cons(al_at(s, 0n), (m.get(al_at(s, 4n)) ?? null)))
        : m
    ));
  }
}

/** fid -> source name map from the `xen_<fid>` name strings in `.data`. */
export function xaDwoFidNames(syms: unknown, data: unknown, m: unknown): unknown {
  if ((syms === null)) {
    return m;
  } else {
    const s = head(syms);
    const fid = (
      ((al_at(s, 3n) === 2n) && al_truthy(xaDwPrefixP(al_at(s, 0n), "xen_")))
        ? xaDwDigits(al_at(s, 0n), 4n)
        : null
    );
    return xaDwoFidNames(tail(syms), data, (
      (al_truthy(fid) && (al_at(s, 4n) < al_len(data)))
        ? mapPut(m, fid, xaDwoCstrAt(data, al_at(s, 4n)))
        : m
    ));
  }
}

/** Names of all symbols, for the lambda-owner scan. */
export function xaDwoSymNames(syms: unknown, acc: unknown): unknown {
  if ((syms === null)) {
    return acc;
  } else {
    return xaDwoSymNames(tail(syms), cons(al_at(head(syms), 0n), acc));
  }
}

/**
 * Subprogram DIEs of the records from DIE offset `pos`: `(bytes-list . relocs)` with a `.text` relocation on every
 * low_pc.
 */
export function xaDwoDies(fs: unknown, pos: unknown, parts: unknown, rel: unknown): unknown {
  if ((fs === null)) {
    return cons(reverse(parts), rel);
  } else {
    const f = head(fs);
    const die = xaDwSubprogramDie(f);
    const lp = al_wrap((al_wrap((2n + al_len(al_at(f, 2n)))) + (
      (al_at(f, 5n) > 0n)
        ? al_wrap((al_len(xaDwUleb(al_at(f, 4n))) + al_len(xaDwUleb(al_at(f, 5n)))))
        : 0n
    )));
    return xaDwoDies(tail(fs), al_wrap((pos + al_len(die))), cons(die, parts), cons([al_wrap((pos + lp)), 1n, sym("text"), al_at(f, 0n)], rel));
  }
}

/**
 * One compile unit at `.debug_info` offset `base`: `(bytes . relocs)`, with relocations for the abbreviation offset,
 * the CU base address, the range list and the line program.
 */
export function xaDwoCuInfo(fs: unknown, name: unknown, compDir: unknown, rangesOff: unknown, lineOff: unknown, base: unknown): unknown {
  const pre = xaDwJoin([xaDwU8(1n), xaDwCstr(xaDwProducer()), xaDwU16(xaDwLang()), xaDwCstr(name), xaDwCstr(compDir)]);
  const lowpc = al_wrap((al_wrap((base + 11n)) + al_len(pre)));
  const cu = xaDwJoin([pre, xaDwU64(0n), xaDwU32(rangesOff), xaDwU32(lineOff)]);
  const dies = xaDwoDies(fs, al_wrap((al_wrap((base + 11n)) + al_len(cu))), null, null);
  const body = xaDwJoin(cons(cu, append(head(dies), [xaDwU8(0n)])));
  const hdr = xaDwJoin([xaDwU16(4n), xaDwU32(0n), xaDwU8(8n)]);
  return cons(
    xaDwJoin([xaDwU32(al_wrap((al_len(hdr) + al_len(body)))), hdr, body]),
    append(
      [
        [al_wrap((base + 6n)), 10n, sym("abbrev"), 0n],
        [lowpc, 1n, sym("text"), 0n],
        [al_wrap((lowpc + 8n)), 10n, sym("ranges"), rangesOff],
        [al_wrap((lowpc + 12n)), 10n, sym("line"), lineOff]
      ],
      tail(dies)
    )
  );
}

/**
 * Line-program rows with relocations: like `xa-dw-line-rows`, tracking the byte position `pos` so every sequence
 * start's address operand gets a `.text` relocation. Returns `(reversed-parts . relocs)`.
 */
export function xaDwoLineRows(fs: unknown, st: unknown, pos: unknown, acc: unknown, rel: unknown): unknown {
  if (((fs === null) && (st === null))) {
    return cons(acc, rel);
  } else if (((fs === null) ||
    (al_at(head(fs), 5n) === 0n) ||
    (pairp(st) && (!(nth(3n, st) === al_at(head(fs), 0n)))))) {
    if ((st === null)) {
      return xaDwoLineRows(tail(fs), null, pos, acc, rel);
    } else {
      const c = xaDwLineClose(st);
      return xaDwoLineRows(fs, null, al_wrap((pos + al_len(c))), cons(c, acc), rel);
    }
  } else {
    const f = head(fs);
    const row = xaDwLineRow(f, st);
    return xaDwoLineRows(tail(fs), [al_at(f, 0n), al_at(f, 4n), al_at(f, 5n), al_at(f, 1n)], al_wrap((pos + al_len(row))), cons(row, acc), ((st === null) ? cons([al_wrap((pos + 3n)), 1n, sym("text"), al_at(f, 0n)], rel) : rel));
  }
}

/** One line program at `.debug_line` offset `base` (the `xa-dw-line` layout): `(bytes . relocs)`. */
export function xaDwoLine(fs: unknown, paths: unknown, base: unknown): unknown {
  const fixed = xaDwcBytes(reverse([1n, 1n, 1n, 251n, 14n, 13n, 0n, 1n, 1n, 1n, 1n, 0n, 0n, 0n, 1n, 0n, 0n, 1n, 0n]));
  const hrest = (fixed + xaDwLineFiles(paths, null));
  const rows = xaDwoLineRows(fs, null, al_wrap((al_wrap((base + 10n)) + al_len(hrest))), null, null);
  const prog = xaDwJoin(reverse(head(rows)));
  const afterLen = xaDwJoin([xaDwU16(4n), xaDwU32(al_len(hrest)), hrest, prog]);
  return cons((xaDwU32(al_len(afterLen)) + afterLen), tail(rows));
}

/** One `.debug_aranges` set at offset `base` for the CU at `.debug_info` offset `cu-off`: `(bytes . relocs)`. */
export function xaDwoAranges(runs: unknown, cuOff: unknown, base: unknown): unknown {
  return cons(
    xaDwAranges(runs, cuOff),
    cons(
      [al_wrap((base + 6n)), 10n, sym("info"), cuOff],
      xaDwoArangesRel(runs, al_wrap((base + 16n)), null)
    )
  );
}

/** `.text` relocations of the aranges tuple addresses from offset `pos`. */
export function xaDwoArangesRel(runs: unknown, pos: unknown, acc: unknown): unknown {
  if ((runs === null)) {
    return acc;
  } else {
    return xaDwoArangesRel(tail(runs), al_wrap((pos + 16n)), cons([pos, 1n, sym("text"), head(head(runs))], acc));
  }
}

/**
 * Relocations of `.debug_frame` from the builder's `(field-offset . code-offset)` list: each FDE's CIE pointer
 * (into `.debug_frame`) and initial location (into `.text`).
 */
export function xaDwoFrameRel(locs: unknown, acc: unknown): unknown {
  if ((locs === null)) {
    return acc;
  } else {
    const l = head(locs);
    return xaDwoFrameRel(tail(locs), cons(
      [al_wrap((head(l) - 4n)), 10n, sym("frame"), 0n],
      cons([head(l), 1n, sym("text"), tail(l)], acc)
    ));
  }
}

/**
 * The DWARF sections of the program CU (`ufs`, `usrcs`, `comp-dir`) and the runtime CU (`rfs`, `rsrcs`,
 * `rt-comp-dir`) with their relocations: `#(info info-rel line line-rel ranges aranges aranges-rel)`.
 * Byte-string half of a `(bytes . relocs)` pair, narrowed for XAO1 unit compilation.
 */
export function xaDwoBytes(p: unknown): unknown {
  const s = head(p);
  if (stringp(s)) {
    return s;
  } else {
    return "";
  }
}

export function xaDwoDebugSections(ufs: unknown, usrcs: unknown, rfs: unknown, rsrcs: unknown, compDir: unknown, rtCompDir: unknown): unknown {
  const l1 = xaDwoLine(ufs, usrcs, 0n);
  const l1b = xaDwoBytes(l1);
  const l2 = xaDwoLine(rfs, rsrcs, al_len(l1b));
  const uRuns = xaDwoRelRuns(ufs);
  const rRuns = xaDwoRelRuns(rfs);
  const rg1 = xaDwRanges(uRuns, null);
  const i1 = xaDwoCuInfo(ufs, ((usrcs === null) ? "<unknown>" : head(usrcs)), compDir, 0n, 0n, 0n);
  const i1b = xaDwoBytes(i1);
  const i2 = xaDwoCuInfo(rfs, "<alien-runtime>", rtCompDir, al_len(rg1), al_len(l1b), al_len(i1b));
  const a1 = xaDwoAranges(xaDwRuns(ufs, 0n, null, null), 0n, 0n);
  const a1b = xaDwoBytes(a1);
  const a2 = xaDwoAranges(xaDwRuns(rfs, 0n, null, null), al_len(i1b), al_len(a1b));
  return [
    xaDwoZero((i1b + xaDwoBytes(i2)), append(tail(i1), tail(i2))),
    append(tail(i1), tail(i2)),
    xaDwoZero((l1b + xaDwoBytes(l2)), append(tail(l1), tail(l2))),
    append(tail(l1), tail(l2)),
    (rg1 + xaDwRanges(rRuns, null)),
    xaDwoZero((a1b + xaDwoBytes(a2)), append(tail(a1), tail(a2))),
    append(tail(a1), tail(a2))
  ];
}

/**
 * Bytes of `s` with every relocated field zeroed (8 bytes for R_X86_64_64, 4 for R_X86_64_32): the value lives in
 * the RELA addend only, as assemblers write it, so linkers that add the field's contents to the addend agree with
 * those that do not.
 */
export function xaDwoZero(s: unknown, rels: unknown): unknown {
  const m = xaDwoFieldMap(rels, new Map());
  return xaDwoZeroLoop(s, xaDwcIsort(mapKeys(m)), m, 0n, null);
}

/** Offset -> field size map of relocations. */
export function xaDwoFieldMap(rels: unknown, m: unknown): unknown {
  if ((rels === null)) {
    return m;
  } else {
    return xaDwoFieldMap(tail(rels), mapPut(m, nth(0n, head(rels)), ((nth(1n, head(rels)) === 1n) ? 8n : 4n)));
  }
}

/** Copy `s` from `pos`, replacing the field at each ascending offset of `offs` with zeros. */
export function xaDwoZeroLoop(s: unknown, offs: unknown, m: unknown, pos: unknown, acc: unknown): unknown {
  if ((offs === null)) {
    return xaDwJoin(reverse(cons(al_sub(s, pos, al_len(s)), acc)));
  } else {
    const o = head(offs);
    return xaDwoZeroLoop(s, tail(offs), m, al_wrap((o + (m.get(o) ?? null))), cons(xaDwZeros((m.get(o) ?? null)), cons(al_sub(s, pos, o), acc)));
  }
}

/** Range-list runs of the records: absolute `.text` offsets, which are relative to the CU base (`.text` + 0). */
export function xaDwoRelRuns(fs: unknown): unknown {
  return xaDwRuns(fs, 0n, null, null);
}

/** New index of the object's symbol `i`. */
export function xaDwoSymIndex(i: unknown): unknown {
  if ((i < 1n)) {
    return i;
  } else if ((i < 4n)) {
    return al_wrap((i + 1n));
  } else {
    return al_wrap((i + 6n));
  }
}

/** Symbol index of a relocation target key. */
export function xaDwoTargetSym(k: unknown): unknown {
  if (al_eq(k, sym("text"))) {
    return 2n;
  } else if (al_eq(k, sym("abbrev"))) {
    return 5n;
  } else if (al_eq(k, sym("info"))) {
    return 6n;
  } else if (al_eq(k, sym("line"))) {
    return 7n;
  } else if (al_eq(k, sym("ranges"))) {
    return 8n;
  } else {
    return 9n;
  }
}

/**
 * `.rela` bytes of relocations `(offset type target addend)`, type 1 (64-bit absolute) or 10 (32-bit absolute)
 * written as R_X86_64_64 / R_X86_64_32, or R_AARCH64_ABS64 (257) / R_AARCH64_ABS32 (258) when `a64`.
 */
export function xaDwoRela(rels: unknown, acc: unknown, a64: unknown): unknown {
  if ((rels === null)) {
    return xaDwJoin(reverse(acc));
  } else {
    const r = head(rels);
    const ty = (al_truthy(a64) ? ((nth(1n, r) === 1n) ? 257n : 258n) : nth(1n, r));
    return xaDwoRela(tail(rels), cons(
      xaDwJoin([xaDwU64(nth(0n, r)), xaDwU32(ty), xaDwU32(xaDwoTargetSym(nth(2n, r))), xaDwU64(nth(3n, r))]),
      acc
    ), a64);
  }
}

/** Existing `.rela` bytes with every symbol index renumbered by `xa-dwo-sym-index`. */
export function xaDwoShiftRela(r: unknown, off: unknown, acc: unknown): unknown {
  if ((al_wrap((off + 24n)) > al_len(r))) {
    return xaDwJoin(reverse(acc));
  } else {
    const sym_2 = xaDwoRd(r, al_wrap((off + 12n)), 4n);
    return xaDwoShiftRela(r, al_wrap((off + 24n)), cons(
      xaDwJoin(
        [
          al_sub(r, off, al_wrap((off + 12n))),
          xaDwU32(xaDwoSymIndex(sym_2)),
          al_sub(r, al_wrap((off + 16n)), al_wrap((off + 24n)))
        ]
      ),
      acc
    ));
  }
}

/**
 * Source name for a local `xfn_*` function symbol (nil to keep the name): the record at its address when that
 * record is user code.
 */
export function xaDwoNewName(s: unknown, recs: unknown): unknown {
  if ((((al_at(s, 1n) & 15n) === 2n) &&
    ((al_at(s, 1n) >> 4n) === 0n) &&
    al_truthy(xaDwPrefixP(al_at(s, 0n), "xfn")))) {
    const f = (recs.get(al_at(s, 4n)) ?? null);
    if ((al_truthy(f) && al_truthy(al_at(f, 3n)))) {
      return al_at(f, 2n);
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * New `.symtab` and `.strtab`: the null symbol, an STT_FILE symbol named `file`, the three section symbols, the
 * five debug section symbols, then the object's other symbols (local `xfn_*` functions renamed). Names are
 * appended to the original `.strtab`.
 */
export function xaDwoSymtab(st: unknown, strs: unknown, syms: unknown, recs: unknown, file: unknown): unknown {
  const sec = ((shndx) => {
    return xaDwJoin([xaDwU32(0n), xaDwU8(3n), xaDwU8(0n), xaDwU16(shndx), xaDwU64(0n), xaDwU64(0n)]);
  });
  const fsym = xaDwJoin([xaDwU32(al_len(strs)), xaDwU8(4n), xaDwU8(0n), xaDwU16(65521n), xaDwU64(0n), xaDwU64(0n)]);
  const head_2 = xaDwJoin([al_sub(st, 0n, 24n), fsym, al_sub(st, 24n, 96n), sec(10n), sec(11n), sec(13n), sec(15n), sec(18n)]);
  const spos = al_wrap((al_wrap((al_len(strs) + al_len(file))) + 1n));
  const rest = xaDwoSymtabRest(st, tail(tail(tail(tail(syms)))), 96n, recs, spos, null, null);
  return cons((head_2 + head(rest)), xaDwJoin([strs, xaDwCstr(file), tail(rest)]));
}

/** Copy symbol entries from offset `off`, renaming user functions with names appended at `.strtab` offset `spos`. */
export function xaDwoSymtabRest(st: unknown, syms: unknown, off: unknown, recs: unknown, spos: unknown, parts: unknown, names: unknown): unknown {
  if ((syms === null)) {
    return cons(xaDwJoin(reverse(parts)), xaDwJoin(reverse(names)));
  } else {
    const nn = xaDwoNewName(head(syms), recs);
    const ent = al_sub(st, off, al_wrap((off + 24n)));
    if ((nn === null)) {
      return xaDwoSymtabRest(st, tail(syms), al_wrap((off + 24n)), recs, spos, cons(ent, parts), names);
    } else {
      return xaDwoSymtabRest(st, tail(syms), al_wrap((off + 24n)), recs, al_wrap((al_wrap((spos + al_len(nn))) + 1n)), cons((xaDwU32(spos) + al_sub(ent, 4n, 24n)), parts), cons(xaDwCstr(nn), names));
    }
  }
}

/** Address -> record map of the function records. */
export function xaDwoRecMap(fs: unknown, m: unknown): unknown {
  if ((fs === null)) {
    return m;
  } else {
    return xaDwoRecMap(tail(fs), mapPut(m, al_at(head(fs), 0n), head(fs)));
  }
}

/** The original section `h` (named `nm`) as a section record carrying data `d` (nil for SHT_NOBITS). */
export function xaDwoKeep(h: unknown, nm: unknown, d: unknown): unknown {
  return xaDwSec(
    nm,
    al_at(h, 1n),
    al_at(h, 2n),
    al_at(h, 3n),
    0n,
    al_at(h, 5n),
    al_at(h, 6n),
    al_at(h, 7n),
    al_at(h, 8n),
    al_at(h, 9n),
    d
  );
}

/** Section records of the rewritten object (`.shstrtab` data filled in by `xa-dwo-assemble`). */
export function xaDwoSections(b: unknown, hs: unknown, names: unknown, dw: unknown, frames: unknown, frel: unknown, symtab: unknown, a64: unknown): unknown {
  const h = ((i) => {
    return nth(i, hs);
  });
  const d = ((i) => {
    return xaDwoSecData(b, nth(i, hs));
  });
  return [
    xaDwSec("", 0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, null),
    xaDwoKeep(h(1n), ".text", d(1n)),
    xaDwoKeep(h(2n), ".data", d(2n)),
    xaDwoKeep(h(3n), ".bss", null),
    xaDwoKeep(h(4n), ".rela.text", xaDwoShiftRela(d(4n), 0n, null)),
    xaDwoKeep(h(5n), ".rela.data", xaDwoShiftRela(d(5n), 0n, null)),
    xaDwSec(".symtab", 2n, 0n, 0n, 0n, 0n, 7n, al_wrap((al_at(h(6n), 7n) + 6n)), 8n, 24n, head(symtab)),
    xaDwSec(".strtab", 3n, 0n, 0n, 0n, 0n, 0n, 0n, 1n, 0n, tail(symtab)),
    xaDwSec(".shstrtab", 3n, 0n, 0n, 0n, 0n, 0n, 0n, 1n, 0n, ""),
    xaDwoKeep(h(9n), ".note.GNU-stack", ""),
    xaDwSec(".debug_abbrev", 1n, 0n, 0n, 0n, 0n, 0n, 0n, 1n, 0n, xaDwAbbrev()),
    xaDwSec(".debug_info", 1n, 0n, 0n, 0n, 0n, 0n, 0n, 1n, 0n, al_at(dw, 0n)),
    xaDwSec(
      ".rela.debug_info",
      4n,
      64n,
      0n,
      0n,
      0n,
      6n,
      11n,
      8n,
      24n,
      xaDwoRela(al_at(dw, 1n), null, a64)
    ),
    xaDwSec(".debug_line", 1n, 0n, 0n, 0n, 0n, 0n, 0n, 1n, 0n, al_at(dw, 2n)),
    xaDwSec(
      ".rela.debug_line",
      4n,
      64n,
      0n,
      0n,
      0n,
      6n,
      13n,
      8n,
      24n,
      xaDwoRela(al_at(dw, 3n), null, a64)
    ),
    xaDwSec(".debug_ranges", 1n, 0n, 0n, 0n, 0n, 0n, 0n, 1n, 0n, al_at(dw, 4n)),
    xaDwSec(".debug_aranges", 1n, 0n, 0n, 0n, 0n, 0n, 0n, 1n, 0n, al_at(dw, 5n)),
    xaDwSec(
      ".rela.debug_aranges",
      4n,
      64n,
      0n,
      0n,
      0n,
      6n,
      16n,
      8n,
      24n,
      xaDwoRela(al_at(dw, 6n), null, a64)
    ),
    xaDwSec(".debug_frame", 1n, 0n, 0n, 0n, 0n, 0n, 0n, 8n, 0n, frames),
    xaDwSec(".rela.debug_frame", 4n, 64n, 0n, 0n, 0n, 6n, 18n, 8n, 24n, xaDwoRela(frel, null, a64))
  ];
}

/**
 * Lay the sections out after the original ELF header `ehdr`, put `.bss` right after `.data`, append the section
 * header table and point the header at it.
 */
export function xaDwoAssemble(ehdr: unknown, secs0: unknown): unknown {
  const names = xaDwShstrtab(secs0, 0n, null, null);
  const secs1 = xaDwoSetNth(secs0, 8n, xaDwSetData(nth(8n, secs0), head(names)), 0n, null);
  const pl = xaDwPlace(secs1, 64n, null, null);
  const data = nth(2n, tail(pl));
  const bss = nth(3n, tail(pl));
  const secs2 = xaDwoSetNth(tail(pl), 3n, xaDwSec(
    al_at(bss, 0n),
    al_at(bss, 1n),
    al_at(bss, 2n),
    al_at(bss, 3n),
    al_wrap((al_at(data, 4n) + al_at(data, 5n))),
    al_at(bss, 5n),
    al_at(bss, 6n),
    al_at(bss, 7n),
    al_at(bss, 8n),
    al_at(bss, 9n),
    null
  ), 0n, null);
  const endpos = al_wrap((64n + al_len(head(pl))));
  const pad = xaDwPad(endpos, 8n);
  const shoff = al_wrap((endpos + al_len(pad)));
  return xaDwJoin([xaDwPatchEhdrN(ehdr, shoff, al_len(secs2), 8n), head(pl), pad, xaDwShdrs(secs2, tail(names), null)]);
}

/** List `xs` with element `n` replaced by `v`. */
export function xaDwoSetNth(xs: unknown, n: unknown, v: unknown, i: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    return xaDwoSetNth(tail(xs), n, v, al_wrap((i + 1n)), cons(((i === n) ? v : head(xs)), acc));
  }
}

/** ELF header bytes with e_shoff, e_shnum and e_shstrndx replaced (e_shentsize kept). */
export function xaDwPatchEhdrN(h: unknown, shoff: unknown, shnum: unknown, shstrndx: unknown): unknown {
  return xaDwJoin([al_sub(h, 0n, 40n), xaDwU64(shoff), al_sub(h, 48n, 60n), xaDwU16(shnum), xaDwU16(shstrndx)]);
}

/**
 * Add DWARF debug info, CFI and source-named symbols to the x86-64 or AArch64 ELF object `b`. `dbg` is the source
 * description of `xa-dwarf-elf-from-capture`.
 */
/** @caps (!fs-ro !try) */
export function xaDwarfObjAdd(b: unknown, dbg: unknown): unknown {
  const shoff = xaDwoRd(b, 40n, 8n);
  const hs = xaDwoShdrs(b, shoff, 0n, xaDwoRd(b, 60n, 2n), null);
  const names = xaDwoSecNames(b, hs, al_at(nth(xaDwoRd(b, 62n, 2n), hs), 4n), null);
  if ((!(al_truthy(xaDwoLayoutOkP(b, names))))) {
    throw new Error("-g: debug info supports the x86-64 and AArch64 ELF objects of the Alien object writer only");
  } else {
    return xaDwoAddChecked(b, hs, dbg, al_bool((xaDwoRd(b, 18n, 2n) === 183n)));
  }
}

/**
 * `xa-dwarf-obj-add` once the layout is known (`a64` for an AArch64 object): function model, CFI, DWARF, symbol
 * table and the rewritten object.
 */
/** @caps (!fs-ro !try) */
export function xaDwoAddChecked(b: unknown, hs: unknown, dbg: unknown, a64: unknown): unknown {
  const text = xaDwoSecData(b, nth(1n, hs));
  const data = xaDwoSecData(b, nth(2n, hs));
  const st = xaDwoSecData(b, nth(6n, hs));
  const strs = xaDwoSecData(b, nth(7n, hs));
  const syms = xaDwoSyms(st, strs, 0n, null);
  const lmap = xaDwoCodeLabels(syms, new Map());
  const usrcs = nth(1n, dbg);
  const rsrcs = nth(2n, dbg);
  const sc = xaDwScanSources(usrcs);
  const ctx = [
    lmap,
    xaDwoFidNames(syms, data, new Map()),
    xaDwLamOwners(xaDwoSymNames(syms, null), new Map()),
    al_at(sc, 0n),
    al_at(sc, 1n),
    xaDwScanRtSources(rsrcs, 1n, new Map(), a64),
    al_wrap((al_len(rsrcs) + 1n))
  ];
  const fs = xaDwFillLines(xaDwFnRecords(xaDwcIsort(mapKeys(lmap)), al_len(text), ctx, null), al_at(sc, 2n));
  const fr = xaDwcDebugFrame(text, 0n, xaDwCfiFuncs(fs, 0n, null), a64);
  const frel = xaDwoFrameRel(al_at(fr, 3n), null);
  const disp = xaDwDisplay(dbg);
  const dw = xaDwoDebugSections(xaDwFilterUser(fs, true, null), al_at(disp, 1n), xaDwFilterUser(fs, null, null), append(al_at(disp, 3n), ["<alien-runtime>"]), al_at(disp, 0n), al_at(disp, 2n));
  return xaDwoAssemble(al_sub(b, 0n, 64n), xaDwoSections(b, hs, null, dw, xaDwoZero(al_at(fr, 0n), frel), frel, xaDwoSymtab(st, strs, syms, xaDwoRecMap(fs, new Map()), ((al_at(disp, 1n) === null) ? "<unknown>" : head(al_at(disp, 1n)))), a64));
}

/**
 * Options of `xa-compile-air-obj-cli` beyond its own table: the `-g` source description (`--debug-comp-dir <dir>`,
 * repeated `--debug-src <path>`, `--debug-rt <path>` and `--debug-map OLD=NEW`, and `--debug-rt-root <dir>`);
 * anything else is the unknown-option error.
 */
export function xaDwarfObjCliOpt(a: unknown, rest: unknown, opts: unknown): unknown {
  if ((rest === null)) {
    throw new Error(("xa-compile-air-obj-cli: unknown option: " + al_str(a)));
  } else if (al_equal(a, "--debug-comp-dir")) {
    return xaObjCliParse(tail(rest), mapPut(opts, "debug-comp-dir", head(rest)));
  } else if (al_equal(a, "--debug-src")) {
    return xaObjCliParse(
      tail(rest),
      mapPut(opts, "debug-src", cons(head(rest), (opts.get("debug-src") ?? null)))
    );
  } else if (al_equal(a, "--debug-rt")) {
    return xaObjCliParse(
      tail(rest),
      mapPut(opts, "debug-rt", cons(head(rest), (opts.get("debug-rt") ?? null)))
    );
  } else if (al_equal(a, "--debug-rt-root")) {
    return xaObjCliParse(tail(rest), mapPut(opts, "debug-rt-root", head(rest)));
  } else if (al_equal(a, "--debug-map")) {
    const eqp = stringFind(head(rest), "=", 0n);
    if ((eqp <= 0n)) {
      throw new Error(("xa-compile-air-obj-cli: --debug-map expects OLD=NEW, got: " + head(rest)));
    } else {
      return xaObjCliParse(
        tail(rest),
        mapPut(opts, "debug-map", cons(
          cons(al_sub(head(rest), 0n, eqp), al_sub(head(rest), al_wrap((eqp + 1n)), al_len(head(rest)))),
          (opts.get("debug-map") ?? null)
        ))
      );
    }
  } else {
    throw new Error(("xa-compile-air-obj-cli: unknown option: " + al_str(a)));
  }
}

/**
 * After `xa-compile-air-obj-cli` wrote `out-obj`: with a `-g` source description, rewrite the object with debug
 * info (x86-64 and AArch64 Linux targets only). Returns the CLI exit status 0.
 */
/** @caps (!fs !try) */
export function xaDwarfObjCliPost(opts: unknown, outObj: unknown): unknown {
  if (((opts.get("debug-comp-dir") ?? null) === null)) {
    return 0n;
  } else if ((!(al_equal((opts.get("target") ?? null), "x86-64-linux") ||
    al_equal((opts.get("target") ?? null), "aarch64-linux")))) {
    throw new Error(("-g: debug info is not supported for --target " + al_str((opts.get("target") ?? null)) + " yet"));
  } else {
    const obj = xaDwarfObjAdd(readFile(outObj), [
      (opts.get("debug-comp-dir") ?? null),
      reverse((opts.get("debug-src") ?? null)),
      reverse((opts.get("debug-rt") ?? null)),
      reverse((opts.get("debug-map") ?? null)),
      (opts.get("debug-rt-root") ?? null)
    ]);
    writeFile(outObj, obj);
    return 0n;
  }
}

