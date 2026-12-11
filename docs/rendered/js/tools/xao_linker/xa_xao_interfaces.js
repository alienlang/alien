// [Alien pure view (js) | 254 fns, 0 structs | 48 effectful]
// effects: sys-exec=5, spawn=3
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x) => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x) => (x ? true : null); // Alien predicates return true or null (nil)
const al_or = (a, b) => (al_truthy(a) ? a : b()); // Alien `or`: first non-nil operand
const al_eq = (a, b) => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
function al_equal(a, b) { // equal: structural (NaN != NaN even in shared containers); returns true or null
  if (a === null || typeof a !== "object") return a === b ? true : null;
  if (b === null || typeof b !== "object") return null;
  if (Array.isArray(a) !== Array.isArray(b)) return null;
  if (a instanceof Map && b instanceof Map) return (a.size === b.size && [...a].every(([k, v]) => b.has(k) && al_equal(k, k) === true && al_equal(v, b.get(k)) === true)) ? true : null;
  if (a.constructor !== b.constructor) return null;
  const ka = Object.keys(a), kb = Object.keys(b);
  return (ka.length === kb.length && ka.every((k) => Object.prototype.hasOwnProperty.call(b, k) && al_equal(a[k], b[k]) === true)) ? true : null;
}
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
function al_map_get_or(m, k, d) { // preserves nil values when key is present
  if (!(m instanceof Map)) throw new TypeError("map-get-or: expected map");
  return m.has(k) ? m.get(k) : d;
}
function al_vec_get_or(v, i, d) { // negative i counts from the end; out of range returns default
  if (!Array.isArray(v)) throw new TypeError("vec-get-or: expected vec");
  const idx = al_idx(i);
  const k = idx < 0 ? v.length + idx : idx;
  return (k >= 0 && k < v.length) ? v[k] : d;
}
function al_mod(a, b) { // integer floored modulo: result has the sign of b
  if (typeof a !== "bigint" || typeof b !== "bigint") throw new TypeError("mod expects integer operands");
  if (b === 0n) throw new Error("division by zero");
  const m = a % b;
  return (m !== 0n && (m < 0n) !== (b < 0n)) ? m + b : m;
}
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Send one initial job to each spawned actor worker and return remaining queued jobs plus active count. */
/** @template A @param {readonly Pid[]} pids @param {readonly A[]} jobs @param {bigint} pending @caps !actors */
function xalDispatchInit(pids, jobs, pending) {
  if (((pids === null) || (jobs === null))) {
    return [jobs, pending];
  } else {
    send(head(pids), head(jobs));
    return xalDispatchInit(tail(pids), tail(jobs), al_wrap((pending + 1n)));
  }
}

/**
 * 8a. Parallel Source Content Hashing (keeps 3.5MB+ source strings OFF main thread GC heap!)
 * Read a source file under xa-try, returning nil on I/O error.
 */
/** @param {string} path @caps (!fs-ro !try) */
function xalReadInput(path) {
  const result = xaTry(
    (() => {
      return readFile(path);
    })
  );
  if (al_eq(al_at(result, 0n), sym("ok"))) {
    return al_at(result, 1n);
  } else {
    return null;
  }
}

/** Stat and read a non-directory file without !try for worker actor contexts. */
/** @param {string} path @caps !fs-ro */
function xalReadInputNotry(path) {
  const st = sysStat(path);
  if (((st === null) || al_truthy(nth(3n, st)))) {
    return null;
  } else {
    return readFile(path);
  }
}

/** Stat, read, and SHA-256 hash a worker's assigned batch of source files off the main heap. */
/** @param {readonly XalIntstrpair[]} items @param {XalVeclist} acc @caps (!fs-ro !try) @returns {readonly unknown[]} */
function xalHashBatchLoop(items, acc) {
  if ((items === null)) {
    return [sym("ok"), reverse(acc)];
  } else {
    const it = head(items);
    const idx = head(it);
    const p = tail(it);
    const st = xalStatQuiet(p);
    if ((st === null)) {
      return [sym("err"), ("Source file not found or inaccessible: " + p)];
    } else {
      const sz = head(st);
      const mt = head(tail(st));
      const src = xalReadInput(p);
      if ((src === null)) {
        return [sym("err"), ("Cannot read source file: " + p)];
      } else {
        return xalHashBatchLoop(tail(items), cons([idx, p, sz, mt, xalHash16(src)], acc));
      }
    }
  }
}

/** Actor worker entrypoint that hashes a batch of source files and replies to the coordinator. */
/** @param {Pid} parent @param {readonly XalIntstrpair[]} batch @caps (!fs-ro !actors !try) */
function xalHashWorkerFn(parent, batch) {
  return send(parent, xalHashBatchLoop(batch, null));
}

/** Prepend an item into bucket bi of a round-robin worker batch vector. */
/** @template A @param {readonly (readonly A[])[]} bvec @param {bigint} bi @param {A} item @returns {readonly (readonly A[])[]} */
function xalBucketAdd(bvec, bi, item) {
  return mapPut(bvec, bi, cons(item, al_at(bvec, bi)));
}

/** Partition manifest paths round-robin across nw worker buckets for parallel content hashing. */
/** @param {XalStrlist} paths @param {bigint} idx @param {bigint} nw @param {readonly (readonly XalIntstrpair[])[]} bvec @ensures al_truthy([xalIntstrpair]) @returns {readonly unknown[]} */
function xalSplitBatchesLoop(paths, idx, nw, bvec) {
  if ((paths === null)) {
    return bvec;
  } else {
    const bi = al_mod(idx, nw);
    return xalSplitBatchesLoop(tail(paths), al_wrap((idx + 1n)), nw, xalBucketAdd(bvec, bi, cons(idx, head(paths))));
  }
}

/** Allocate a vector of n nil slots to hold worker job buckets. */
/** @param {bigint} n @param {readonly (readonly XalIntstrpair[])[]} acc @ensures al_truthy([xalIntstrpair]) @returns {readonly unknown[]} */
function xalMakeNilVecLoop(n, acc) {
  if ((n <= 0n)) {
    return vec(...acc);
  } else {
    return xalMakeNilVecLoop(al_wrap((n - 1n)), cons(null, acc));
  }
}

/** Spawn one content-hashing actor per populated bucket. */
/** @param {readonly (readonly XalIntstrpair[])[]} bvec @param {bigint} i @param {bigint} nw @param {Pid} parent @caps (!fs-ro !actors !try) */
function xalSpawnHashBatches(bvec, i, nw, parent) {
  if ((i >= nw)) {
    return null;
  } else {
    spawn(xalHashWorkerFn, [parent, reverse(al_at(bvec, i))]);
    return xalSpawnHashBatches(bvec, al_wrap((i + 1n)), nw, parent);
  }
}

/** Merge a worker's returned (idx, path, size, mtime, hash16) records into the index map. */
/** @param {XalVeclist} ents @param {XalIdxvecmap} hmap @returns {XalIdxvecmap} */
function xalInsertHashBatch(ents, hmap) {
  if ((ents === null)) {
    return hmap;
  } else {
    const e = head(ents);
    return xalInsertHashBatch(tail(ents), mapPut(hmap, al_at(e, 0n), e));
  }
}

/** Collect results from all spawned hashing workers, preserving the first I/O error if any. */
/** @param {bigint} rem @param {XalIdxvecmap} hmap @caps !actors */
function xalRecvHashBatches(rem, hmap, firstErr) {
  if ((rem <= 0n)) {
    return [hmap, firstErr];
  } else {
    const res = (() => {
      const __xar_msg = recv(); // recv-match
      if ((Array.isArray(__xar_msg) && __xar_msg.length === 2 && (__xar_msg[0] === sym("err")) && true)) {
        const msg = __xar_msg[1];
        return cons(null, msg);
      }
      if ((Array.isArray(__xar_msg) && __xar_msg.length === 2 && (__xar_msg[0] === sym("ok")) && true)) {
        const items = __xar_msg[1];
        return cons(true, items);
      }
      return null;
    })();
    if (al_truthy(head(res))) {
      return xalRecvHashBatches(al_wrap((rem - 1n)), xalInsertHashBatch(tail(res), hmap), firstErr);
    } else {
      return xalRecvHashBatches(al_wrap((rem - 1n)), hmap, (al_truthy(firstErr) ? firstErr : tail(res)));
    }
  }
}

/** Reconstruct the manifest-ordered fstats list from the index-keyed hash result map. */
/** @param {XalIdxvecmap} hmap @param {bigint} i @param {bigint} n @param {XalVeclist} acc @returns {XalVeclist} */
function xalCollectOrderedFstats(hmap, i, n, acc) {
  if ((i >= n)) {
    return reverse(acc);
  } else {
    return xalCollectOrderedFstats(hmap, al_wrap((i + 1n)), n, cons((hmap.get(i) ?? null), acc));
  }
}

/** Stat, read, and SHA-256 hash manifest source files sequentially, retaining in-memory sources up to 4 MiB total. */
/** @param {XalStrlist} paths @param {bigint} idx @param {XalVeclist} acc @param {bigint} totSz @caps (!fs-ro !try) */
function xalHashSeqFstatsSrcs(paths, idx, acc, srcMap, totSz) {
  if ((paths === null)) {
    return [reverse(acc), srcMap, null];
  } else {
    const p = head(paths);
    const st = xalStatQuiet(p);
    if ((st === null)) {
      return [null, null, ("Source file not found or inaccessible: " + p)];
    } else {
      const sz = head(st);
      const mt = head(tail(st));
      const src = xalReadInput(p);
      if ((src === null)) {
        return [null, null, ("Cannot read source file: " + p)];
      } else {
        const ntot = al_wrap((totSz + al_len(src)));
        const nsmap = (((!(srcMap === null)) && (ntot <= 4194304n)) ? mapPut(srcMap, idx, src) : null);
        return xalHashSeqFstatsSrcs(tail(paths), al_wrap((idx + 1n)), cons([idx, p, sz, mt, xalHash16(src)], acc), nsmap, ntot);
      }
    }
  }
}

/** Estimate source work without reading bytes; an inconclusive stat keeps the existing parallel path. */
// local
/** @param {XalStrlist} paths @param {bigint} remaining @caps (!fs-ro !try) @returns {boolean} */
function xalSourceWorkAtLeastP(paths, remaining) {
  if ((paths === null)) {
    return null;
  } else {
    const st = xalStatQuiet(head(paths));
    if (((st === null) || (head(st) >= remaining))) {
      return true;
    } else {
      return xalSourceWorkAtLeastP(tail(paths), al_wrap((remaining - head(st))));
    }
  }
}

/** Keep low-volume sources in RAM to avoid reading and hashing them again after a plan miss. */
/** @param {XalStrlist} paths @param {bigint} workers @caps (!fs-ro !actors !try) */
function xalHashAllSourcesWithSrcs(paths, workers) {
  const n = xalListLen(paths);
  if (((workers <= 1n) ||
    (n < 16n) ||
    ((n <= 64n) && (!(al_truthy(xalSourceWorkAtLeastP(paths, 1048576n))))))) {
    return xalHashSeqFstatsSrcs(paths, 0n, null, new Map(), 0n);
  } else {
    const nw = xalMin2(workers, n);
    const bvec = xalSplitBatchesLoop(paths, 0n, nw, xalMakeNilVecLoop(nw, null));
    xalSpawnHashBatches(bvec, 0n, nw, self());
    const [hmap, err] = xalRecvHashBatches(nw, new Map(), null);
    if (al_truthy(err)) {
      return [null, null, err];
    } else {
      return [xalCollectOrderedFstats(hmap, 0n, n, null), null, null];
    }
  }
}

/**
 * 8a2. Parallel Signature Scanning (workers read their own file path, zero main-heap src garbage!)
 * Re-read a source file under xa-try and verify its SHA-256 still matches the pre-hashed expected digest (TOCTOU guard).
 */
/** @param {string} path @param {string} expected @caps (!fs-ro !try) */
function xalReadMatchingSource(path, expected) {
  const source = xalReadInput(path);
  if ((al_truthy(source) && al_equal(xalHash16(source), expected))) {
    return source;
  } else {
    return null;
  }
}

/** Re-read a source file without !try and verify its SHA-256 matches the expected digest (TOCTOU guard). */
/** @param {string} path @param {string} expected @caps !fs-ro */
function xalReadMatchingSourceNotry(path, expected) {
  const source = xalReadInputNotry(path);
  if ((al_truthy(source) && al_equal(xalHash16(source), expected))) {
    return source;
  } else {
    return null;
  }
}

/** Verify a job's source file has not changed (or reuse pre-verified src-map entry) and run the signature scanner. */
/** @caps (!fs-ro !try) */
function xalScanMatchingSourceWith(job, srcMap) {
  const cached = (al_truthy(srcMap) ? (srcMap.get(al_at(job, 0n)) ?? null) : null);
  const source = (al_truthy(cached) ? cached : xalReadMatchingSource(al_at(job, 1n), al_at(job, 4n)));
  if ((source === null)) {
    return null;
  } else {
    return xalScanSummary(source, al_at(job, 2n), al_at(job, 3n), al_at(job, 4n));
  }
}

/** Verify a job's source file has not changed and run the signature scanner to build its XSG8 summary. */
/** @param {readonly unknown[]} job @caps (!fs-ro !try) */
function xalScanMatchingSource(job) {
  return xalScanMatchingSourceWith(job, null);
}

/** Actor worker loop receiving signature-scan jobs and replying with scanned summaries until nil shutdown. */
/** @param {Pid} parent @caps (!fs-ro !actors !try) */
function xalScanWorkerLoop(parent) {
  const cont = (() => {
    const __xar_msg = recv(); // recv-match
    if ((__xar_msg === null)) {
      return null;
    }
    const job = __xar_msg;
    send(parent, [sym("ok"), self(), al_at(job, 0n), xalScanMatchingSource(job)]);
    return true;
  })();
  if (al_truthy(cont)) {
    return xalScanWorkerLoop(parent);
  } else {
    return null;
  }
}

/** Coordinator loop feeding signature-scan misses to workers and collecting indexed scan results. */
/** @param {XalVeclist} remJobs @param {bigint} pending @param {ReadonlyMap<bigint, unknown>} resMap @caps !actors @returns {ReadonlyMap<bigint, unknown>} */
function xalScanPoolLoop(remJobs, pending, resMap) {
  if ((pending <= 0n)) {
    return resMap;
  } else {
    const msg = (() => {
      const __xar_msg = recv(); // recv-match
      if ((Array.isArray(__xar_msg) && __xar_msg.length === 4 && (__xar_msg[0] === sym("ok")) && true && true && true)) {
        const wpid = __xar_msg[1];
        const idx = __xar_msg[2];
        const sum_2 = __xar_msg[3];
        return [wpid, idx, sum_2];
      }
      return null;
    })();
    const wpid = al_at(msg, 0n);
    const idx = al_at(msg, 1n);
    const sum_2 = al_at(msg, 2n);
    const nmap = mapPut(resMap, idx, sum_2);
    if ((remJobs === null)) {
      send(wpid, null);
      return xalScanPoolLoop(null, al_wrap((pending - 1n)), nmap);
    } else {
      send(wpid, head(remJobs));
      return xalScanPoolLoop(tail(remJobs), pending, nmap);
    }
  }
}

/** Scan signature-cache misses sequentially, reusing in-memory src-map entries when available. */
/** @param {XalVeclist} misses @param {ReadonlyMap<bigint, unknown>} acc @caps (!fs-ro !try) @returns {ReadonlyMap<bigint, unknown>} */
function xalRunScanSeqWith(misses, srcMap, acc) {
  if ((misses === null)) {
    return acc;
  } else {
    const job = head(misses);
    const sum_2 = xalScanMatchingSourceWith(job, srcMap);
    return xalRunScanSeqWith(tail(misses), srcMap, mapPut(acc, al_at(job, 0n), sum_2));
  }
}

/** Spawn n actor workers for parallel Lisp signature scanning. */
/** @param {Pid} parent @param {bigint} n @param {readonly Pid[]} acc @caps (!fs-ro !actors !try) @returns {readonly Pid[]} */
function xalSpawnScanWorkers(parent, n, acc) {
  if ((n <= 0n)) {
    return acc;
  } else {
    return xalSpawnScanWorkers(parent, al_wrap((n - 1n)), cons(spawn(xalScanWorkerLoop, [parent]), acc));
  }
}

/** Scan all signature-cache misses sequentially (when src-map is available or small) or via an LPT-sorted actor pool. */
/** @param {XalVeclist} misses @param {bigint} workers @caps (!fs-ro !actors !try) @returns {ReadonlyMap<bigint, unknown>} */
function xalRunScanMissesWith(misses, workers, srcMap) {
  if ((misses === null)) {
    return new Map();
  } else if (((!(srcMap === null)) || (workers <= 1n) || (tail(misses) === null))) {
    return xalRunScanSeqWith(misses, srcMap, new Map());
  } else {
    const sorted = xalSortVdesc(misses, 2n);
    const nw = xalMin2(workers, xalListLen(sorted));
    const pids = xalSpawnScanWorkers(self(), nw, null);
    const [rem, pend] = xalDispatchInit(pids, sorted, 0n);
    return xalScanPoolLoop(rem, pend, new Map());
  }
}

/**
 * 8b. Parallel XAO Compilation (sys-exec -> parse XAO1 -> encode XAO7 -> atomic write)
 * Return the last maxn bytes of compiler stdout/stderr for concise error diagnostics.
 */
/** @param {string} s @param {bigint} maxn @returns {string} */
function xalTailStr(s, maxn) {
  const n = al_len(s);
  if ((n <= maxn)) {
    return s;
  } else {
    return al_sub(s, al_wrap((n - maxn)), n);
  }
}

/** Map an XAO1 text compiler entrypoint name to its direct binary XAO7 counterpart. */
/** @param {string} fn */
function xalXao6EntryName(fn) {
  if (al_equal(fn, "xa-compile-xao-a64")) {
    return "xa-compile-xao7-a64";
  } else if (al_equal(fn, "xa-compile-xao-air-x64")) {
    return "xa-compile-xao7-air-x64";
  } else if (al_equal(fn, "xa-compile-xao-a64-xme")) {
    return "xa-compile-xao7-a64-xme";
  } else if (al_equal(fn, "xa-compile-xao-air-x64-xme")) {
    return "xa-compile-xao7-air-x64-xme";
  } else if (al_equal(fn, "xa-compile-stdlib-xao-a64")) {
    return "xa-compile-stdlib-xao7-a64";
  } else if (al_equal(fn, "xa-compile-stdlib-xao-air-x64")) {
    return "xa-compile-stdlib-xao7-air-x64";
  } else if (al_equal(fn, "xa-compile-rt-xao-a64")) {
    return "xa-compile-rt-xao7-a64";
  } else if (al_equal(fn, "xa-compile-rt-xao-air-x64")) {
    return "xa-compile-rt-xao7-air-x64";
  } else if (al_equal(fn, "xa-compile-rt-acr-xao-air-x64")) {
    return "xa-compile-rt-acr-xao7-air-x64";
  } else {
    return null;
  }
}

/** Return whether a compiler argv token consumes the following argument as its value. */
// local
/** @param {string} a @returns {boolean} */
function xalXao6ValFlagP(a) {
  return (
    al_equal(a, "--arg") ||
    (
      al_equal(a, "--args") ||
      (
        al_equal(a, "--int-arg") ||
        (
          al_equal(a, "--file-arg") ||
          (
            al_equal(a, "--file-arg2") ||
            (
              al_equal(a, "--aln-file-arg") ||
              (
                al_equal(a, "--aln-manifest") ||
                (
                  al_equal(a, "--out") ||
                  (
                    al_equal(a, "--out-elf") ||
                    (
                      al_equal(a, "--out-elf-hex") ||
                      (
                        al_equal(a, "--out-elf-raw") ||
                        (
                          al_equal(a, "--jit-aln") ||
                          (
                            al_equal(a, "--gc-size") ||
                            (al_equal(a, "--gc-thresh") || (al_equal(a, "-s") || al_equal(a, "--bench")))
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
      )
    )
  );
}

/** Scan compiler argv tokens after argv[0] for `--call <fn>` and rewrite `<fn>` to its direct XAO7 entrypoint. */
// local
/** @param {XalStrlist} args @param {XalStrlist} revPfx @returns {XalStrlist} */
function xalXao6CmdLoop(args, revPfx) {
  if ((args === null)) {
    return null;
  } else {
    const a = head(args);
    const rest = tail(args);
    if (al_equal(a, "--")) {
      return null;
    } else if ((al_equal(a, "--call") && pairp(rest))) {
      const x6 = xalXao6EntryName(head(rest));
      if (al_truthy(x6)) {
        return append(reverse(revPfx), cons("--call", cons(x6, tail(rest))));
      } else {
        return null;
      }
    } else if ((al_truthy(xalXao6ValFlagP(a)) && pairp(rest))) {
      return xalXao6CmdLoop(tail(rest), cons(head(rest), cons(a, revPfx)));
    } else {
      return xalXao6CmdLoop(rest, cons(a, revPfx));
    }
  }
}

/** Rewrite a compiler argv list to try the direct binary XAO7 entrypoint when available. */
/** @param {XalStrlist} cmd @returns {XalStrlist} */
function xalXao6Cmd(cmd) {
  if ((pairp(cmd) === null)) {
    return null;
  } else {
    const tail_2 = xalXao6CmdLoop(tail(cmd), null);
    if (al_truthy(tail_2)) {
      return cons(head(cmd), tail_2);
    } else {
      return null;
    }
  }
}

/** Detect an 'Unknown exported/--call function' error indicating an older compiler lacking direct XAO7 entrypoints. */
/** @param {string} outS @param {string} errS @returns {boolean} */
function xalXao6MissingErrP(outS, errS) {
  return (
    al_bool((stringFind(errS, "Unknown exported function", 0n) >= 0n)) ||
    (
      al_bool((stringFind(outS, "Unknown exported function", 0n) >= 0n)) ||
      (
        al_bool((stringFind(errS, "Unknown --call function", 0n) >= 0n)) ||
        al_bool((stringFind(outS, "Unknown --call function", 0n) >= 0n))
      )
    )
  );
}

/**
 * Execute the compiler to emit an object file, preferring direct XAO7 with automatic fallback to XAO1.
 * `dd` lists the compiler flags passed after `--` (`--verify-ir`, `--fp-contract=fast`).
 */
/** @param {XalStrlist} cmd @param {string} tmpXao1 @param {XalStrlist} dd @caps (!io !fs !exec) */
function xalCompileOneXaoExec(cmd, tmpXao1, dd) {
  const tail_2 = append(["--raw", "--out", tmpXao1], ((dd === null) ? null : cons("--", dd)));
  const x6Cmd = xalXao6Cmd(cmd);
  if ((x6Cmd === null)) {
    return sysExec(append(cmd, tail_2), "");
  } else {
    const r6 = sysExec(append(x6Cmd, tail_2), "");
    const rc6 = head(r6);
    if ((rc6 === 0n)) {
      return r6;
    } else if (al_truthy(xalXao6MissingErrP(head(tail(r6)), nth(2n, r6)))) {
      sysUnlink(tmpXao1);
      return sysExec(append(cmd, tail_2), "");
    } else {
      return r6;
    }
  }
}

/** Invoke the compiler into a temp file, convert XAO1 to XAO7 if needed, and atomically write an HMAC-signed .xao2. */
/** @param {XalStrlist} cmd @param {string} outXao2 @param {string} label @param {string} cacheDir @param {string} tag @param {string} key @param {string} ts @caps (!io !fs !exec) */
function xalCompileOneXaoNt(cmd, outXao2, label, cacheDir, tag, key, ts) {
  return xalCompileOneXaoMode(cmd, outXao2, label, cacheDir, tag, key, ts, null);
}

/** Compile and authenticate a cache object under the job's explicit compiler flags `dd` (passed after `--`). */
// local
/** @param {XalStrlist} cmd @param {string} outXao2 @param {string} label @param {string} cacheDir @param {string} tag @param {string} key @param {string} ts @param {XalStrlist} dd @caps (!io !fs !exec) */
function xalCompileOneXaoMode(cmd, outXao2, label, cacheDir, tag, key, ts, dd) {
  const tmpXao1 = xalPathJoin(cacheDir, (".tmp_x1_" + tag + "_" + ts + ".xao"));
  const res = xalCompileOneXaoExec(cmd, tmpXao1, dd);
  const rc = head(res);
  const outS = head(tail(res));
  const errS = nth(2n, res);
  if ((!(rc === 0n))) {
    sysUnlink(tmpXao1);
    return bytesConcat(
      [
        "Compiler failed for ",
        label,
        " (rc=",
        al_str(rc),
        "):\nstdout: ",
        xalTailStr(outS, 800n),
        "\nstderr: ",
        xalTailStr(errS, 800n)
      ]
    );
  } else {
    const st = sysStat(tmpXao1);
    if (((st === null) || (head(st) <= 0n))) {
      sysUnlink(tmpXao1);
      return ("Compiler produced empty .xao for " + label);
    } else {
      const raw = readFile(tmpXao1);
      if ((((al_len(raw) >= 92n) && al_truthy(stringEqAt(raw, 0n, "XAO7"))) ||
        al_truthy(xalT18cXao8P(raw)))) {
        xalDecodeXao2(raw);
        if ((al_truthy(sysRename(tmpXao1, outXao2)) &&
          al_truthy(xalAtomicWriteTs(
            hmacSha256(key, xalMacMsg(outXao2, raw)),
            xalMacPath(outXao2),
            384n,
            (tag + "m"),
            ts
          )))) {
          return null;
        } else {
          sysUnlink(tmpXao1);
          return ("Failed writing XAO2 for " + label);
        }
      } else {
        sysUnlink(tmpXao1);
        const [obj, perr] = xalParseXao1(raw);
        if (al_truthy(perr)) {
          return ("Failed parsing XAO1 for " + label + ": " + perr);
        } else {
          const x2 = xalEncodeXao2(obj);
          if (al_truthy(xalAtomicWriteAuthTs(key, x2, outXao2, 420n, tag, ts))) {
            return null;
          } else {
            return ("Failed writing XAO2 for " + label);
          }
        }
      }
    }
  }
}

/**
 * Compile job vec (7 slots): #(kind arg1 arg2 arg3 arg4 out-xao2 sort-size)
 * Execute an 'iface' job: TOCTOU-verify source, run xa-xao-iface (or, when slot 3 carries phase-2 sibling
 * `(xif-meta ...)` items, xa-xao-iface-with), and atomically write an HMAC-signed .xif file.
 */
/** @param {readonly unknown[]} job @param {string} ts @caps (!io !fs !exec) */
function xalExecIfaceJobNt(job, ts) {
  const comp = al_at(job, 1n);
  const srcPath = al_at(job, 2n);
  const items = al_at(job, 3n);
  const meta = al_at(job, 4n);
  const out = al_at(job, 5n);
  const cdir = al_at(meta, 0n);
  const idx = al_at(meta, 1n);
  const origPath = al_vec_get_or(meta, 3n, srcPath);
  const source = xalReadMatchingSourceNotry(srcPath, al_at(meta, 2n));
  const suffix = ("i" + al_str(idx) + "_" + ts + ".aln");
  const srcTmp = xalPathJoin(cdir, (".tmp_isrc_" + suffix));
  const itmTmp = xalPathJoin(cdir, (".tmp_iitm_" + suffix));
  const outTmp = xalPathJoin(cdir, (".tmp_xif_" + suffix));
  if ((source === null)) {
    return ("Source changed during XAO build: " + origPath);
  } else {
    bytesWriteFile(source, srcTmp, 420n);
    if (al_truthy(items)) {
      bytesWriteFile(items, itmTmp, 420n);
    }
    const argv = (
      al_truthy(items)
        ? [
          comp,
          "--call",
          xalXmeCallFn("xa-xao-iface-with", srcPath),
          "--aln-file-arg",
          srcTmp,
          "--aln-file-arg",
          itmTmp,
          "--raw",
          "--out",
          outTmp
        ]
        : [
          comp,
          "--call",
          xalXmeCallFn("xa-xao-iface", srcPath),
          "--aln-file-arg",
          srcTmp,
          "--raw",
          "--out",
          outTmp
        ]
    );
    const res = sysExec(argv, "");
    const rc = head(res);
    sysUnlink(srcTmp);
    if (al_truthy(items)) {
      sysUnlink(itmTmp);
    }
    if ((!(rc === 0n))) {
      sysUnlink(outTmp);
      return bytesConcat(
        [
          "Compiler failed for ",
          origPath,
          " (interface, rc=",
          al_str(rc),
          "):\nstdout: ",
          xalTailStr(head(tail(res)), 800n),
          "\nstderr: ",
          xalTailStr(nth(2n, res), 800n)
        ]
      );
    } else {
      const st = sysStat(outTmp);
      if (((st === null) || (head(st) <= 0n))) {
        sysUnlink(outTmp);
        return ("Compiler produced empty interface for " + origPath);
      } else {
        const txt = readFile(outTmp);
        sysUnlink(outTmp);
        const [_rec, perr] = xalXifParse(txt);
        if (al_truthy(perr)) {
          return ("Compiler produced malformed interface for " + origPath + ": " + perr);
        } else if (al_truthy(xalAtomicWriteAuthTs(al_at(job, 7n), txt, out, 420n, ("xif" + al_str(idx)), ts))) {
          return null;
        } else {
          return ("Failed writing interface for " + origPath);
        }
      }
    }
  }
}

/** Execute an 'mexp' job: verify source and HMAC-authenticated macro prelude, run xa-xao-expand-unit, and cache .xme. */
/** @param {readonly unknown[]} job @param {string} ts @caps (!io !fs !exec) */
function xalExecMexpJobNt(job, ts) {
  const comp = al_at(job, 1n);
  const srcPath = al_at(job, 2n);
  const prePath = al_at(job, 3n);
  const meta = al_at(job, 4n);
  const out = al_at(job, 5n);
  const secret = al_at(job, 7n);
  const cdir = al_at(meta, 0n);
  const idx = al_at(meta, 1n);
  const srcH16 = al_at(meta, 2n);
  const srcSha = al_at(meta, 3n);
  const preSha = al_at(meta, 4n);
  const compKey = al_at(meta, 5n);
  const source = xalReadMatchingSourceNotry(srcPath, srcH16);
  const preSrc = xalReadAuthenticNotry(secret, prePath);
  const suffix = ("m" + al_str(idx) + "_" + ts + ".aln");
  const srcTmp = xalPathJoin(cdir, (".tmp_msrc_" + suffix));
  const preTmp = xalPathJoin(cdir, (".tmp_mpre_" + suffix));
  const outTmp = xalPathJoin(cdir, (".tmp_xme_" + suffix));
  if (((source === null) || (!(al_equal(xalSha256Hex(source), srcSha))))) {
    return ("Source changed during XAO build: " + srcPath);
  } else if (((preSrc === null) || (!(al_equal(xalSha256MultiHex([compKey, "xmac2", preSrc]), preSha))))) {
    return ("Macro prelude authentication failed: " + prePath);
  } else {
    bytesWriteFile(source, srcTmp, 420n);
    bytesWriteFile(preSrc, preTmp, 420n);
    const res = sysExec(
      [
        comp,
        "--call",
        "xa-xao-expand-unit-xme",
        "--aln-file-arg",
        srcTmp,
        "--aln-file-arg",
        preTmp,
        "--arg",
        al_str(idx),
        "--raw",
        "--out",
        outTmp
      ],
      ""
    );
    const rc = head(res);
    sysUnlink(srcTmp);
    sysUnlink(preTmp);
    if ((!(rc === 0n))) {
      sysUnlink(outTmp);
      return bytesConcat(
        [
          "Compiler failed for ",
          srcPath,
          " (macro expansion, rc=",
          al_str(rc),
          "):\nstdout: ",
          xalTailStr(head(tail(res)), 800n),
          "\nstderr: ",
          xalTailStr(nth(2n, res), 800n)
        ]
      );
    } else {
      const st = sysStat(outTmp);
      if (((st === null) || (head(st) < 0n))) {
        sysUnlink(outTmp);
        return ("Compiler produced no macro expansion output for " + srcPath);
      } else {
        const txt = ((head(st) === 0n) ? "" : readFile(outTmp));
        sysUnlink(outTmp);
        if (((xalParseXmeMeta(txt) === null) || (!(al_eq(al_at(tryParseLisp(txt), 0n), sym("ok")))))) {
          return ("Compiler produced malformed macro expansion for " + srcPath);
        } else if (al_truthy(xalAtomicWriteAuthTs(secret, txt, out, 420n, ("xme" + al_str(idx)), ts))) {
          return null;
        } else {
          return ("Failed writing macro expansion for " + srcPath);
        }
      }
    }
  }
}

/**
 * Encode verification and float contraction in the compiler build mode used by both cache keys and worker jobs; the
 * `+fp-contract=fast` suffix mirrors the compiler's xa-xao-fp-contract-key and is absent for the default (off).
 */
/** @param {string} tcMode @param {boolean} verifyIr @param {string} fpc @returns {string} */
function xalCompilerBuildMode(tcMode, verifyIr, fpc) {
  const m = (al_truthy(verifyIr) ? (tcMode + "+verify-ir") : tcMode);
  if (al_equal(fpc, "fast")) {
    return (m + "+fp-contract=fast");
  } else {
    return m;
  }
}

/** Append `+a64-lse` or `+no-a64-lse` onto a compiler build mode when an AArch64 LSE override is active. */
/** @param {string} mode @param {string} lse @returns {string} */
function xalCompilerBuildModeLse(mode, lse) {
  if (al_equal(lse, "on")) {
    return (mode + "+a64-lse");
  } else if (al_equal(lse, "off")) {
    return (mode + "+no-a64-lse");
  } else {
    return mode;
  }
}

/** Append `+a64-dotprod` or `+no-a64-dotprod` onto a compiler build mode when an AArch64 dotprod override is active. */
/** @param {string} mode @param {string} dp @returns {string} */
function xalCompilerBuildModeDp(mode, dp) {
  if (al_equal(dp, "on")) {
    return (mode + "+a64-dotprod");
  } else if (al_equal(dp, "off")) {
    return (mode + "+no-a64-dotprod");
  } else {
    return mode;
  }
}

/** Detect the verification suffix in an internally constructed compiler build mode. */
/** @param {string} mode @returns {boolean} */
function xalVerifyIrModeP(mode) {
  return al_bool((stringFind(mode, "+verify-ir", 0n) >= 0n));
}

/** Recover the typecheck mode (the text before the first `+` suffix) from an internally constructed build mode. */
// local
/** @param {string} mode @returns {string} */
function xalBuildTcMode(mode) {
  const i = stringFind(mode, "+", 0n);
  if ((i < 0n)) {
    return mode;
  } else {
    return al_sub(mode, 0n, i);
  }
}

/** Compiler flags after `--` that a user-unit or stdlib job of build mode `mode` forwards (`--verify-ir`, `--fp-contract=fast`, `-O2`, `--acr`/`--acr-coop`). */
// local
/** @param {string} mode @returns {XalStrlist} */
function xalBuildDdFlags(mode) {
  return xalBuildDdFlagsExt(mode);
}

/** Execute a base (_runtime/_stdlib) or user-unit XAO compilation job with TOCTOU-checked temp inputs. */
/** @param {readonly unknown[]} job @param {string} ts @caps (!io !fs !exec) */
function xalExecCompileJobXaoNt(job, ts) {
  const kind = al_at(job, 0n);
  const comp = al_at(job, 1n);
  const outXao2 = al_at(job, 5n);
  if (al_eq(kind, sym("base"))) {
    const callFn = al_at(job, 2n);
    const label = al_at(job, 3n);
    const cdir = al_at(job, 4n);
    const bmode = al_vec_get_or(job, 8n, null);
    const dd = (stringp(bmode) ? xalBuildDdFlagsExt(bmode) : (al_truthy(bmode) ? ["--verify-ir"] : null));
    return xalCompileOneXaoMode([comp, "--call", callFn], outXao2, label, cdir, label, al_at(job, 7n), ts, dd);
  } else {
    const srcPath = al_at(job, 2n);
    const objId = al_at(job, 3n);
    const meta = al_at(job, 4n);
    const stem = al_at(meta, 0n);
    const extB = al_at(meta, 1n);
    const cdir = al_at(meta, 2n);
    const idx = al_at(meta, 3n);
    const origPath = al_vec_get_or(meta, 5n, srcPath);
    const modeTag = al_vec_get_or(meta, 6n, null);
    const mode = al_vec_get_or(meta, 7n, "");
    const tcMode = xalBuildTcMode(mode);
    const callFn = xalXmeCallFn(
      ((al_eq(modeTag, true) || al_equal(modeTag, "aarch64-linux")) ? "xa-compile-xao-a64" : "xa-compile-xao-air-x64"),
      srcPath
    );
    const source = xalReadMatchingSourceNotry(srcPath, al_at(meta, 4n));
    const tag = ("u" + al_str(idx));
    const suffix = (tag + "_" + ts + "_" + objId + stem + ".aln");
    const extTmp = xalPathJoin(cdir, (".tmp_ext_" + suffix));
    const srcTmp = xalPathJoin(cdir, (".tmp_source_" + suffix));
    const tcArgv = (al_equal(tcMode, "strict") ? [
      comp,
      "--call",
      callFn,
      "--strict-types",
      "--aln-file-arg",
      srcTmp,
      "--arg",
      objId,
      "--aln-file-arg",
      extTmp
    ] : (al_equal(tcMode, "notc") ? [
      comp,
      "--call",
      callFn,
      "--no-typecheck",
      "--aln-file-arg",
      srcTmp,
      "--arg",
      objId,
      "--aln-file-arg",
      extTmp
    ] : [comp, "--call", callFn, "--aln-file-arg", srcTmp, "--arg", objId, "--aln-file-arg", extTmp]));
    if ((source === null)) {
      return ("Source changed during XAO build: " + origPath);
    } else {
      bytesWriteFile(extB, extTmp, 420n);
      bytesWriteFile(source, srcTmp, 420n);
      const err = xalCompileOneXaoMode(tcArgv, outXao2, (stem + " (" + origPath + ")"), cdir, tag, al_at(job, 7n), ts, xalBuildDdFlags(mode));
      sysUnlink(extTmp);
      sysUnlink(srcTmp);
      return err;
    }
  }
}

/** Unlink any leftover temporary data or .mac sidecar files from an aborted atomic cache write. */
/** @param {string} outPath @param {string} tag @param {string} ts @caps !fs */
function xalCleanupAtomicTmps(outPath, tag, ts) {
  const dir = xalPathDirname(outPath);
  const base = xalPathBasename(outPath);
  const mpath = xalMacPath(outPath);
  const mdir = xalPathDirname(mpath);
  const mbase = xalPathBasename(mpath);
  sysUnlink(xalPathJoin(dir, (".tmp_" + tag + "_" + ts + "_" + base)));
  sysUnlink(xalPathJoin(mdir, (".tmp_" + tag + "m_" + ts + "_" + mbase)));
  return null;
}

/** Clean up all temporary input/output/atomic files created by a failed or aborted compile/iface/mexp job. */
/** @param {readonly unknown[]} job @param {string} ts @caps !fs */
function xalCleanupJobTmps(job, ts) {
  const kind = al_at(job, 0n);
  const out = al_at(job, 5n);
  if (al_eq(kind, sym("iface"))) {
    const meta = al_at(job, 4n);
    const cdir = al_at(meta, 0n);
    const idx = al_at(meta, 1n);
    const suffix = ("i" + al_str(idx) + "_" + ts + ".aln");
    sysUnlink(xalPathJoin(cdir, (".tmp_isrc_" + suffix)));
    sysUnlink(xalPathJoin(cdir, (".tmp_iitm_" + suffix)));
    sysUnlink(xalPathJoin(cdir, (".tmp_xif_" + suffix)));
    return xalCleanupAtomicTmps(out, ("xif" + al_str(idx)), ts);
  } else if (al_eq(kind, sym("mexp"))) {
    const meta = al_at(job, 4n);
    const cdir = al_at(meta, 0n);
    const idx = al_at(meta, 1n);
    const suffix = ("m" + al_str(idx) + "_" + ts + ".aln");
    sysUnlink(xalPathJoin(cdir, (".tmp_msrc_" + suffix)));
    sysUnlink(xalPathJoin(cdir, (".tmp_mpre_" + suffix)));
    sysUnlink(xalPathJoin(cdir, (".tmp_xme_" + suffix)));
    return xalCleanupAtomicTmps(out, ("xme" + al_str(idx)), ts);
  } else if (al_eq(kind, sym("upre"))) {
    return xalCleanupUpreTmps(job, ts);
  } else if (al_eq(kind, sym("base"))) {
    const label = al_at(job, 3n);
    const cdir = al_at(job, 4n);
    sysUnlink(xalPathJoin(cdir, (".tmp_x1_" + label + "_" + ts + ".xao")));
    return xalCleanupAtomicTmps(out, label, ts);
  } else {
    const objId = al_at(job, 3n);
    const meta = al_at(job, 4n);
    const stem = al_at(meta, 0n);
    const cdir = al_at(meta, 2n);
    const idx = al_at(meta, 3n);
    const tag = ("u" + al_str(idx));
    const suffix = (tag + "_" + ts + "_" + objId + stem + ".aln");
    sysUnlink(xalPathJoin(cdir, (".tmp_ext_" + suffix)));
    sysUnlink(xalPathJoin(cdir, (".tmp_source_" + suffix)));
    sysUnlink(xalPathJoin(cdir, (".tmp_x1_" + tag + "_" + ts + ".xao")));
    return xalCleanupAtomicTmps(out, tag, ts);
  }
}

/** Dispatch a tagged compile job ('iface, 'mexp, 'upre, 'base, or 'user) without !try. */
/** @param {readonly unknown[]} job @param {string} ts @caps (!io !fs !exec) */
function xalExecCompileJobNt(job, ts) {
  if (al_eq(al_at(job, 0n), sym("iface"))) {
    return xalExecIfaceJobNt(job, ts);
  } else if (al_eq(al_at(job, 0n), sym("mexp"))) {
    return xalExecMexpJobNt(job, ts);
  } else if (al_eq(al_at(job, 0n), sym("upre"))) {
    return xalExecUpreJobNt(job, ts);
  } else {
    return xalExecCompileJobXaoNt(job, ts);
  }
}

/** Run a compile job under xa-try, cleaning up all temporary files if an exception occurs. */
/** @param {readonly unknown[]} job @caps (!io !fs !exec !try) */
function xalExecCompileJob(job) {
  const ts = al_str(sysTimeNs());
  const tr = xaTry(
    (() => {
      return xalExecCompileJobNt(job, ts);
    })
  );
  if (al_eq(al_at(tr, 0n), sym("ok"))) {
    return al_at(tr, 1n);
  } else {
    xalCleanupJobTmps(job, ts);
    return al_at(tr, 1n);
  }
}

/** Actor worker loop executing compile/iface/mexp jobs under xa-try and reporting ok/err until nil shutdown. */
/** @param {Pid} parent @caps (!io !fs !exec !actors !try) */
function xalCompWorkerLoop(parent) {
  const cont = (() => {
    const __xar_msg = recv(); // recv-match
    if ((__xar_msg === null)) {
      return null;
    }
    const job = __xar_msg;
    const ts = al_str(sysTimeNs());
    const tr = xaTry(
      (() => {
        return xalExecCompileJobNt(job, ts);
      })
    );
    const err = (
      al_eq(al_at(tr, 0n), sym("ok"))
        ? al_at(tr, 1n)
        : (() => {
          xalCleanupJobTmps(job, ts);
          return al_at(tr, 1n);
        })()
    );
    if (al_truthy(err)) {
      send(parent, [sym("err"), self(), err]);
    } else {
      send(parent, [sym("ok"), self(), null]);
    }
    return true;
  })();
  if (al_truthy(cont)) {
    return xalCompWorkerLoop(parent);
  } else {
    return null;
  }
}

/** Coordinator loop feeding compile jobs to workers and stopping dispatch on the first error while draining in-flight jobs. */
/** @param {XalVeclist} remJobs @param {bigint} pending @caps !actors */
function xalCompPoolLoop(remJobs, pending, firstErr) {
  if ((pending <= 0n)) {
    return firstErr;
  } else {
    const msg = (() => {
      const __xar_msg = recv(); // recv-match
      if ((Array.isArray(__xar_msg) && __xar_msg.length === 3 && (__xar_msg[0] === sym("err")) && true && true)) {
        const wpid = __xar_msg[1];
        const err = __xar_msg[2];
        return cons(wpid, err);
      }
      if ((Array.isArray(__xar_msg) && __xar_msg.length === 3 && (__xar_msg[0] === sym("ok")) && true && true)) {
        const wpid = __xar_msg[1];
        const _ok = __xar_msg[2];
        return cons(wpid, null);
      }
      return null;
    })();
    const wpid = head(msg);
    const nerr = ((al_truthy(tail(msg)) && (firstErr === null)) ? tail(msg) : firstErr);
    if (((remJobs === null) || al_truthy(nerr))) {
      send(wpid, null);
      return xalCompPoolLoop(remJobs, al_wrap((pending - 1n)), nerr);
    } else {
      send(wpid, head(remJobs));
      return xalCompPoolLoop(tail(remJobs), pending, nerr);
    }
  }
}

/** Execute compile jobs sequentially, stopping on the first error. */
/** @param {XalVeclist} jobs @caps (!io !fs !exec !try) */
function xalRunCompileSeq(jobs) {
  if ((jobs === null)) {
    return null;
  } else {
    const err = xalExecCompileJob(head(jobs));
    if (al_truthy(err)) {
      return err;
    } else {
      return xalRunCompileSeq(tail(jobs));
    }
  }
}

/** Spawn n actor workers for parallel XAO/interface/macro-expansion compilation. */
/** @param {Pid} parent @param {bigint} n @param {readonly Pid[]} acc @caps (!io !fs !exec !actors !try) @returns {readonly Pid[]} */
function xalSpawnCompWorkers(parent, n, acc) {
  if ((n <= 0n)) {
    return acc;
  } else {
    return xalSpawnCompWorkers(parent, al_wrap((n - 1n)), cons(spawn(xalCompWorkerLoop, [parent]), acc));
  }
}

/** Run compile jobs sequentially or across an LPT-sorted multicore actor pool. */
/** @param {XalVeclist} jobs @param {bigint} workers @caps (!io !fs !exec !actors !try) */
function xalRunCompileJobs(jobs, workers) {
  if ((jobs === null)) {
    return null;
  } else if (((workers <= 1n) || (tail(jobs) === null))) {
    return xalRunCompileSeq(jobs);
  } else {
    const sorted = xalSortVdesc(jobs, 6n);
    const nw = xalMin2(workers, xalListLen(sorted));
    const pids = xalSpawnCompWorkers(self(), nw, null);
    const [rem, pend] = xalDispatchInit(pids, sorted, 0n);
    return xalCompPoolLoop(rem, pend, null);
  }
}

/**
 * 8c. Fast Zero-Copy Direct XAO2 Loading (O(1) per file, zero actor msg copy overhead!)
 * Decode cached objects in manifest order, reusing authenticated bytes from a plan-hit list or an incremental path->bytes map.
 */
/** @param {string} key @param {XalStrlist} paths @param {XalStrlist} verifiedRaws @param {XalVeclist} acc @caps (!fs-ro !try) */
function xalLoadXao2SeqMap(key, paths, verifiedRaws, rawsMap, acc) {
  if ((paths === null)) {
    return [reverse(acc), null];
  } else {
    const p = head(paths);
    const raw = (al_truthy(verifiedRaws) ? head(verifiedRaws) : (al_truthy(rawsMap) ? (rawsMap.get(p) ?? null) : null));
    const [obj, err] = (al_truthy(raw) ? xalDecodeXao2Safe(raw) : xalLoadXao2File(key, p));
    if (al_truthy(err)) {
      return [null, err];
    } else {
      return xalLoadXao2SeqMap(key, tail(paths), (al_truthy(verifiedRaws) ? tail(verifiedRaws) : null), rawsMap, cons(obj, acc));
    }
  }
}

/**
 * Manifest-level content-verified plan key: hashes comp-key + every (path, src-hash16)
 * Return the default x86-64 binary plan cache filename (_plan_v2.bin).
 */
/** @returns {string} */
function xalPlanFileName() {
  return "_plan_v2.bin";
}

/** Return the default x86-64 binary signature cache filename (_sigs_v8.bin). */
/** @returns {string} */
function xalSigFileName() {
  return "_sigs_v8.bin";
}

/** Return the target-qualified binary plan cache filename so x86-64 and AArch64 caches stay isolated. */
/** @returns {string} */
function xalPlanFileNameFor(target) {
  if (((target === null) || al_equal(target, "x86_64-linux"))) {
    return "_plan_v2.bin";
  } else {
    return ("_plan_v2_" + target + ".bin");
  }
}

/** Return the target-qualified binary signature cache filename for the active target architecture. */
/** @returns {string} */
function xalSigFileNameFor(target) {
  if (((target === null) || al_equal(target, "x86_64-linux"))) {
    return "_sigs_v8.bin";
  } else {
    return ("_sigs_v8_" + target + ".bin");
  }
}

/**
 * Single source of truth for the .xao2 cache format version; bump whenever cached object metadata changes
 * meaning (CAP_CHECKED bit 9 !ffi and bit 16 did), so every pre-existing cached object and plan misses instead of being reused.
 */
/** @returns {string} */
function xalCacheFormatVer() {
  return "private-xao-v9";
}

/** Derive the compiler coherence key by SHA-256 hashing the format tag, target, and SHA-256 of compiler binary bytes (zero 16 MiB copy). */
/** @param {string} target @param {string} compBytes @returns {string} */
function xalCompilerCacheKey(target, compBytes) {
  return xalHash16Multi([xalCacheFormatVer(), target, sha256(compBytes)]);
}

/** Derive the compiler coherence key with optional typecheck mode isolation (`""`, `"strict"`, `"notc"`). */
/** @param {string} target @param {string} tcMode @param {string} compBytes @returns {string} */
function xalCompilerCacheKeyTc(target, tcMode, compBytes) {
  if (((tcMode === null) || al_equal(tcMode, ""))) {
    return xalCompilerCacheKey(target, compBytes);
  } else {
    return xalHash16Multi([xalCacheFormatVer(), target, ("tc:" + tcMode), sha256(compBytes)]);
  }
}

/** Accumulate (path, src-hash16) pairs from fstats into a multi-part manifest content hash. */
/** @param {XalVeclist} fstats @param {XalStrlist} acc @returns {string} */
function xalManifestKeyLoop(fstats, acc) {
  if ((fstats === null)) {
    return xalHash16Multi(reverse(acc));
  } else {
    const fs = head(fstats);
    return xalManifestKeyLoop(tail(fstats), cons(al_at(fs, 4n), cons(al_at(fs, 1n), acc)));
  }
}

/** Compute the XPL2 manifest-level cache key over the scanner version, compiler key, and every source path and content hash. */
/** @param {string} compKey @param {XalVeclist} fstats @returns {string} */
function xalManifestKey(compKey, fstats) {
  return xalManifestKeyLoop(fstats, ["xpl2", xalSigScannerVer(), compKey]);
}

/**
 * Binary Plan Cache (_plan_v2.bin, magic "XPL2")
 * Pack a list of strings as u32-length-prefixed binary records for the XPL2 plan file.
 */
/** @param {XalStrlist} xs @param {XalStrlist} acc @returns {string} */
function xalPackStrList(xs, acc) {
  if ((xs === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const s = head(xs);
    return xalPackStrList(tail(xs), cons(s, cons(bytesU32(al_len(s)), acc)));
  }
}

/** Atomically write and HMAC-sign the XPL2 manifest plan cache (_plan_v2*.bin). */
/** @param {string} key @param {string} planPath @param {string} mkey @param {boolean} includeStdlib @param {XalStrlist} allX2Paths @caps (!io !fs) @returns {boolean} */
function xalSavePlan(key, planPath, mkey, includeStdlib, allX2Paths) {
  const hdr = [bytesU32(xalListLen(allX2Paths)), bytesU32((al_truthy(includeStdlib) ? 1n : 0n)), mkey, "XPL2"];
  const blob = xalPackStrList(allX2Paths, hdr);
  return xalAtomicWriteAuth(key, blob, planPath, 420n, "plan");
}

/** Check whether a decoded cache path string contains an embedded NUL byte. */
/** @param {string} s @param {bigint} i @param {bigint} n @returns {boolean} */
function xalHasNulP(s, i, n) {
  if ((i >= n)) {
    return null;
  } else if ((al_at(s, i) === 0n)) {
    return true;
  } else {
    return xalHasNulP(s, al_wrap((i + 1n)), n);
  }
}

/** Compare a segment by length and bytes so validation never copies the path. */
// local
/** @param {string} s @param {bigint} start @param {bigint} end @returns {boolean} */
function xalBadPlanSegmentP(s, start, end) {
  const width = al_wrap((end - start));
  return (
    al_bool((width === 0n)) ||
    (
      al_bool((width <= 2n)) &&
      (
        al_bool((al_at(s, start) === 46n)) &&
        (al_bool((width === 1n)) || al_bool((al_at(s, al_wrap((start + 1n))) === 46n)))
      )
    )
  );
}

/** Reject empty, '.', or '..' path segments by jumping from separator to separator. */
// local
/** @param {string} s @param {bigint} n @param {bigint} start @returns {boolean} */
function xalBadRelSegsP(s, n, start) {
  const slash = bytesFindByte(s, start, 47n);
  if ((slash < 0n)) {
    return xalBadPlanSegmentP(s, start, n);
  } else {
    return al_or(xalBadPlanSegmentP(s, start, slash), () => xalBadRelSegsP(s, n, al_wrap((slash + 1n))));
  }
}

/** Validate plan paths without building a prefix or copying the basename out of the packed path. */
// local
/** @param {string} p @param {string} cacheDir @returns {boolean} */
function xalValidPlanPathP(p, cacheDir) {
  const pn = al_len(p);
  const cn = al_len(cacheDir);
  if (((pn === 0n) || (bytesFindByte(p, 0n, 0n) >= 0n))) {
    return null;
  } else if (((cn === 0n) || al_equal(cacheDir, "."))) {
    return al_bool((!(al_truthy(xalBadRelSegsP(p, pn, 0n)))));
  } else {
    const start = ((al_at(cacheDir, al_wrap((cn - 1n))) === 47n) ? cn : al_wrap((cn + 1n)));
    return (
      (start < pn)
        ? (
          al_truthy(stringEqAt(p, 0n, cacheDir))
            ? (
              al_bool((al_at(p, al_wrap((start - 1n))) === 47n)) &&
              (
                al_bool((bytesFindByte(p, start, 47n) < 0n)) &&
                al_bool((!(al_truthy(xalBadPlanSegmentP(p, start, pn)))))
              )
            )
            : null
        )
        : null
    );
  }
}

/**
 * Decode and validate each object path, rejecting plans copied outside their original cache directory.
 * Stat only while estimating parallel work; the authenticated reader handles absence on either path.
 */
// local
/** @param {string} buf @param {bigint} pos @param {bigint} n @param {bigint} rem @param {string} cacheDir @param {XalStrlist} acc @param {bigint} bytesLeft @caps (!fs-ro !try) */
function xalDecPlanPaths(buf, pos, n, rem, cacheDir, acc, bytesLeft) {
  if ((rem <= 0n)) {
    if ((pos === n)) {
      return [reverse(acc), true, al_bool((bytesLeft === 0n))];
    } else {
      return [null, null, null];
    }
  } else if ((pos >= n)) {
    return [null, null, null];
  } else {
    const [p, np] = xalReadStrAt(buf, pos);
    if ((!(al_truthy(xalValidPlanPathP(p, cacheDir))))) {
      return [null, null, null];
    } else if ((bytesLeft === 0n)) {
      return xalDecPlanPaths(buf, np, n, al_wrap((rem - 1n)), cacheDir, cons(p, acc), 0n);
    } else {
      const st = xalStatQuiet(p);
      if ((st === null)) {
        return [null, null, null];
      } else {
        const size = head(st);
        const left = ((size >= bytesLeft) ? 0n : al_wrap((bytesLeft - size)));
        return xalDecPlanPaths(buf, np, n, al_wrap((rem - 1n)), cacheDir, cons(p, acc), left);
      }
    }
  }
}

/**
 * Validate an authenticated _plan_v2.bin header and decode its object paths: (values ok inc-std paths parallel-work).
 * A manifest-key mismatch or rejected path is a quiet miss (ok nil); a malformed header or count raises an error.
 */
// local
/** @param {string} buf @param {string} mkey @param {string} cacheDir @param {bigint} workers @caps (!fs-ro !try) */
function xalPlanPaths(buf, mkey, cacheDir, workers) {
  if ((al_len(buf) < 76n)) {
    throw new Error("Truncated _plan_v2.bin header");
  } else if ((!(al_truthy(stringEqAt(buf, 0n, "XPL2"))))) {
    throw new Error("Invalid _plan_v2.bin header");
  } else if ((!(al_truthy(stringEqAt(buf, 4n, mkey))))) {
    return [null, null, null, null];
  } else {
    const incStd = al_bool((!(xalReadU32At(buf, 68n) === 0n)));
    const cnt = xalReadU32At(buf, 72n);
    if (((cnt < 0n) || (cnt > 1000000n))) {
      throw new Error("Invalid _plan_v2.bin entry count");
    } else {
      const [paths, ok, parallelWork] = xalDecPlanPaths(buf, 76n, al_len(buf), cnt, cacheDir, null, (((workers > 1n) && (cnt >= 16n)) ? 4194304n : 0n));
      return [ok, incStd, paths, parallelWork];
    }
  }
}

/** Authenticate _plan_v2.bin, match its manifest key, and verify every referenced .xao2 artifact passes HMAC verification in parallel. */
/** @caps (!fs-ro !actors !try) */
function xalTryLoadPlanPar(key, planPath, mkey, cacheDir, workers) {
  const buf = xalReadAuthentic(key, planPath);
  if ((buf === null)) {
    return [null, null, null, null];
  } else {
    const [ok, incStd, paths, parallelWork] = xalPlanPaths(buf, mkey, cacheDir, workers);
    if ((!al_truthy(ok))) {
      return [null, null, null, null];
    } else {
      const [raws, authentic] = xalReadPlanObjectsPar(key, paths, workers, parallelWork);
      if (al_truthy(authentic)) {
        return [true, incStd, paths, raws];
      } else {
        return [null, null, null, null];
      }
    }
  }
}

/** Authenticate _plan_v2.bin, match its manifest key, and verify every referenced .xao2 artifact passes HMAC verification. */
/** @param {string} key @param {string} planPath @param {string} mkey @param {string} cacheDir @caps (!fs-ro !try) */
function xalTryLoadPlan(key, planPath, mkey, cacheDir) {
  const buf = xalReadAuthentic(key, planPath);
  if ((buf === null)) {
    return [null, null, null, null];
  } else {
    const [ok, incStd, paths, _parallelWork] = xalPlanPaths(buf, mkey, cacheDir, 1n);
    if ((!al_truthy(ok))) {
      return [null, null, null, null];
    } else {
      const [raws, authentic] = xalReadPlanObjects(key, paths, null);
      if (al_truthy(authentic)) {
        return [true, incStd, paths, raws];
      } else {
        return [null, null, null, null];
      }
    }
  }
}

/** Stage 1 helper: check precomputed (idx, read-path, sz, mt, h16) against sig cache keyed by orig-path */
/** @param {XalStrlist} origPaths @param {XalVeclist} fstats @param {XalVecmap} sigCache @param {XalStrlist} hashesRev @param {XalIntlist} sizesRev @param {XalIdxvecmap} hitsMap @param {XalVeclist} missesRev @returns {readonly unknown[]} */
function xalPrepSources(origPaths, fstats, sigCache, hashesRev, sizesRev, hitsMap, missesRev) {
  if ((fstats === null)) {
    return [reverse(hashesRev), reverse(sizesRev), hitsMap, reverse(missesRev)];
  } else {
    const origP = head(origPaths);
    const fs = head(fstats);
    const idx = al_at(fs, 0n);
    const readP = al_at(fs, 1n);
    const sz = al_at(fs, 2n);
    const mt = al_at(fs, 3n);
    const h16 = al_at(fs, 4n);
    const sigH16 = xalSigEntryHash(h16);
    const ent = (sigCache.get(origP) ?? null);
    if ((al_truthy(ent) &&
      al_equal(al_at(ent, 0n), sz) &&
      al_equal(al_at(ent, 1n), mt) &&
      al_equal(al_at(ent, 2n), sigH16))) {
      return xalPrepSources(tail(origPaths), tail(fstats), sigCache, cons(h16, hashesRev), cons(sz, sizesRev), mapPut(hitsMap, idx, ent), missesRev);
    } else {
      return xalPrepSources(tail(origPaths), tail(fstats), sigCache, cons(h16, hashesRev), cons(sz, sizesRev), hitsMap, cons([idx, readP, sz, mt, h16, origP], missesRev));
    }
  }
}

/** Split manifest sources into signature-cache hits and scan misses using size, mtime, and SHA-256 hash16. */
/** @param {XalStrlist} origPaths @param {XalVeclist} fstats @param {XalVecmap} sigCache */
function xalPrepAllSources(origPaths, fstats, sigCache) {
  const r = xalPrepSources(origPaths, fstats, sigCache, null, null, new Map(), null);
  return [al_at(r, 0n), al_at(r, 1n), al_at(r, 2n), al_at(r, 3n)];
}

/** Combine signature-cache hits and newly scanned summaries in manifest order, updating the sig cache and stdlib flag. */
/** @param {XalStrlist} paths @param {bigint} idx @param {XalIdxvecmap} hitMap @param {ReadonlyMap<bigint, unknown>} missMap @param {XalVecmap} sigCache @param {XalVeclist} sumsRev @param {boolean} hasStd @returns {readonly unknown[]} */
function xalMergeSummaries(paths, idx, hitMap, missMap, sigCache, sumsRev, hasStd) {
  if ((paths === null)) {
    return [reverse(sumsRev), sigCache, hasStd];
  } else {
    const p = head(paths);
    const h = (hitMap.get(idx) ?? null);
    const sum_2 = (al_truthy(h) ? h : (missMap.get(idx) ?? null));
    const ncache = (al_truthy(h) ? sigCache : mapPut(sigCache, p, sum_2));
    const nhstd = (al_truthy(hasStd) ? hasStd : al_at(sum_2, 3n));
    return xalMergeSummaries(tail(paths), al_wrap((idx + 1n)), hitMap, missMap, ncache, cons(sum_2, sumsRev), nhstd);
  }
}

/** Merge all unit signature summaries and detect whether any user file defines xa-std-parse-lisp. */
/** @param {XalStrlist} paths @param {XalIdxvecmap} hitMap @param {ReadonlyMap<bigint, unknown>} missMap @param {XalVecmap} sigCache */
function xalMergeAllSummaries(paths, hitMap, missMap, sigCache) {
  const r = xalMergeSummaries(paths, 0n, hitMap, missMap, sigCache, null, null);
  return [al_at(r, 0n), al_at(r, 1n), al_at(r, 2n)];
}

/** Return the first source path whose parallel signature scan failed (e.g., source modified mid-build), or nil. */
/** @param {XalVeclist} jobs @param {ReadonlyMap<bigint, unknown>} scans */
function xalFirstMissingScan(jobs, scans) {
  if ((jobs === null)) {
    return null;
  } else {
    const job = head(jobs);
    if (al_truthy((scans.get(al_at(job, 0n)) ?? null))) {
      return xalFirstMissingScan(tail(jobs), scans);
    } else {
      return al_vec_get_or(job, 5n, al_at(job, 1n));
    }
  }
}

/** Advance past one packed EXPORT closure or cstring field (either local u32 offset or length-prefixed symbol). */
/** @param {string} ebin @param {bigint} pos @returns {bigint} */
function xalSkipExpField(ebin, pos) {
  const off = xalReadU32At(ebin, pos);
  if ((off === 4294967295n)) {
    const slen = xalReadU32At(ebin, al_wrap((pos + 4n)));
    xalCheckRange(ebin, al_wrap((pos + 8n)), slen, "export field");
    return al_wrap((pos + al_wrap((8n + slen))));
  } else {
    return al_wrap((pos + 4n));
  }
}

/** Seed the global function-arity map from the compiled _stdlib .xao2 object's packed EXPORT table. */
/** @param {string} ebin @param {bigint} pos @param {bigint} n @param {XalUniqintmap} gmap @returns {XalUniqintmap} */
function xalSeedStdlibSigs(ebin, pos, n, gmap) {
  if ((pos >= n)) {
    return gmap;
  } else {
    const [fn, p1] = xalReadStrAt(ebin, pos);
    const p2 = xalSkipExpField(ebin, p1);
    const p3 = xalSkipExpField(ebin, p2);
    const ar = xalU32ToI32(xalReadU32At(ebin, p3));
    return xalSeedStdlibSigs(ebin, al_wrap((p3 + 4n)), n, mapPut(gmap, stringDowncase(fn), ar));
  }
}

/** Merge one unit's ordered public definitions into global arity, uniqueness, and capability maps (last-def-wins). */
/** @param {string} tbin @param {bigint} pos @param {bigint} n @param {XalIntmap} gmap @param {XalIntmap} umap @param {XalIntmap} cmap */
function xalMergeTopOrdBin(tbin, pos, n, gmap, umap, cmap) {
  if ((pos >= n)) {
    return [gmap, umap, cmap];
  } else {
    const [nm, p1] = xalReadStrAt(tbin, pos);
    const ar = xalU32ToI32(xalReadU32At(tbin, p1));
    return xalMergeTopOrdBin(tbin, al_wrap((p1 + 4n)), n, mapPut(gmap, nm, ar), (umap.has(nm) ? mapDel(umap, nm) : umap), xalT18cDelBor((cmap.has(nm) ? mapDel(cmap, nm) : cmap), nm));
  }
}

/**
 * Fold every unit's packed public definitions, !unique masks, and capability masks into the global signature maps. A
 * unit's Wave-T18 borrow masks ride in the capability map under the reserved `" ?b <name>"` keys (no symbol starts
 * with a space), so the extern channel needs no fourth map.
 */
/** @param {XalVeclist} sums @param {XalIntmap} gmap @param {XalIntmap} umap @param {XalIntmap} cmap */
function xalMergeAllSigsLoop(sums, gmap, umap, cmap) {
  if ((sums === null)) {
    return [gmap, umap, cmap];
  } else {
    const sum_2 = head(sums);
    const tbin = al_at(sum_2, 4n);
    const ubin = al_at(sum_2, 8n);
    const cpbin = al_at(sum_2, 9n);
    const [gm1, um1, cm1] = xalMergeTopOrdBin(tbin, 0n, al_len(tbin), gmap, umap, cmap);
    const um2 = ((al_len(ubin) === 0n) ? um1 : xalUnpackU64MapLoop(ubin, 0n, al_len(ubin), um1));
    const __th_1 = ((al_len(cpbin) === 0n) ? cm1 : xalUnpackU64MapLoop(cpbin, 0n, al_len(cpbin), cm1));
    const __th_2 = xalT18cMergeBor(xalT18cSumBor(sum_2), __th_1);
    return xalMergeAllSigsLoop(tail(sums), gm1, um2, __th_2);
  }
}

/** Build the merged cross-unit global arity, uniqueness, and capability maps from all unit summaries. */
/** @param {XalVeclist} sums @param {XalIntmap} gmap @param {XalIntmap} umap @param {XalIntmap} cmap */
function xalMergeAllSigs(sums, gmap, umap, cmap) {
  return xalMergeAllSigsLoop(sums, gmap, umap, cmap);
}

/**
 * Encode an extern signature entry as arity, (arity . umask), (arity umask . cmask) or, with a Wave-T18 borrow mask,
 * (arity umask cmask . bmask) depending on nonzero masks.
 */
/** @param {string} sym_2 @param {bigint} ar @param {XalIntmap} umap @param {XalIntmap} cmap */
function xalExtSigVal(sym_2, ar, umap, cmap) {
  const um = (() => {
    const u = al_map_get_or(umap, sym_2, 0n);
    if ((u > 0n)) {
      return u;
    } else {
      return 0n;
    }
  })();
  const cm = (() => {
    const c = al_map_get_or(cmap, sym_2, 0n);
    if ((c > 0n)) {
      return c;
    } else {
      return 0n;
    }
  })();
  const bm = xalT18cBorOf(cmap, sym_2);
  if ((bm > 0n)) {
    return cons(ar, cons(um, cons(cm, bm)));
  } else if ((cm > 0n)) {
    return cons(ar, cons(um, cm));
  } else if ((um > 0n)) {
    return cons(ar, um);
  } else {
    return ar;
  }
}

/** Resolve a unit's external candidate symbols against global signature maps into an externs alist. */
/** @param {string} cbin @param {bigint} pos @param {bigint} n @param {XalIntmap} gmap @param {XalIntmap} umap @param {XalIntmap} cmap @param {readonly XalStranypair[]} acc @returns {readonly XalStranypair[]} */
function xalCollectExternsBin(cbin, pos, n, gmap, umap, cmap, acc) {
  if ((pos >= n)) {
    return acc;
  } else {
    const [sym_2, npos] = xalReadStrAt(cbin, pos);
    const v = (gmap.get(sym_2) ?? null);
    if (al_truthy(v)) {
      return xalCollectExternsBin(cbin, npos, n, gmap, umap, cmap, cons(cons(sym_2, xalExtSigVal(sym_2, v, umap, cmap)), acc));
    } else {
      return xalCollectExternsBin(cbin, npos, n, gmap, umap, cmap, acc);
    }
  }
}

/** Check whether any manifest unit declares external (import ...) dependencies. */
/** @param {XalVeclist} sums @returns {boolean} */
function xalAnyImportsP(sums) {
  if ((sums === null)) {
    return null;
  } else if ((al_len(al_at(head(sums), 6n)) > 0n)) {
    return true;
  } else {
    return xalAnyImportsP(tail(sums));
  }
}

/** Index '<module>/<fn>' global definitions by module prefix (supporting hierarchical modules a/b/fn) for fast import extern expansion. */
/** @param {XalStrlist} keys @param {XalIntmap} gmap @param {XalIntmap} umap @param {XalIntmap} cmap @param {ReadonlyMap<string, readonly XalStranypair[]>} msm @returns {ReadonlyMap<string, readonly XalStranypair[]>} */
function xalBuildModSigMapLoop(keys, gmap, umap, cmap, msm) {
  if ((keys === null)) {
    return msm;
  } else {
    const k = head(keys);
    const sl = xalXifLastSlash(k, 0n, al_len(k), -1n);
    if ((sl <= 0n)) {
      return xalBuildModSigMapLoop(tail(keys), gmap, umap, cmap, msm);
    } else {
      const mname = al_sub(k, 0n, sl);
      const ent = cons(k, xalExtSigVal(k, al_map_get_or(gmap, k, 0n), umap, cmap));
      const cur = al_map_get_or(msm, mname, null);
      return xalBuildModSigMapLoop(tail(keys), gmap, umap, cmap, mapPut(msm, mname, cons(ent, cur)));
    }
  }
}

/** Build the module->signatures index when at least one unit uses (import ...). */
/** @param {XalVeclist} sums @param {XalIntmap} gmap @param {XalIntmap} umap @param {XalIntmap} cmap @returns {ReadonlyMap<string, readonly XalStranypair[]>} */
function xalBuildModSigMap(sums, gmap, umap, cmap) {
  if (al_truthy(xalAnyImportsP(sums))) {
    return xalBuildModSigMapLoop(mapKeys(gmap), gmap, umap, cmap, new Map());
  } else {
    return new Map();
  }
}

/** Build a set of a unit's own public definition names so imported module signatures never shadow self definitions. */
/** @param {string} tbin @param {bigint} pos @param {bigint} n @param {XalUniqstrset} acc @returns {XalUniqstrset} */
function xalCollectTbinSet(tbin, pos, n, acc) {
  if ((pos >= n)) {
    return acc;
  } else {
    const [nm, p1] = xalReadStrAt(tbin, pos);
    return xalCollectTbinSet(tbin, al_wrap((p1 + 4n)), n, mapPut(acc, nm, true));
  }
}

/** Resolve a unit's candidate symbol references into a deduplicated externs HAMT map. */
/** @param {string} cbin @param {bigint} pos @param {bigint} n @param {XalIntmap} gmap @param {XalIntmap} umap @param {XalIntmap} cmap @param {XalUniqanymap} acc @returns {XalUniqanymap} */
function xalCollectExternsMap(cbin, pos, n, gmap, umap, cmap, acc) {
  if ((pos >= n)) {
    return acc;
  } else {
    const [sym_2, npos] = xalReadStrAt(cbin, pos);
    const v = (gmap.get(sym_2) ?? null);
    if (al_truthy(v)) {
      return xalCollectExternsMap(cbin, npos, n, gmap, umap, cmap, mapPut(acc, sym_2, xalExtSigVal(sym_2, v, umap, cmap)));
    } else {
      return xalCollectExternsMap(cbin, npos, n, gmap, umap, cmap, acc);
    }
  }
}

/** Add an imported module's exported signatures to a unit's externs map, skipping names defined by the unit itself. */
/** @param {readonly XalStranypair[]} ents @param {XalStrset} selfSigs @param {XalUniqanymap} acc @returns {XalUniqanymap} */
function xalAddModSigs(ents, selfSigs, acc) {
  if ((ents === null)) {
    return acc;
  } else {
    const e = head(ents);
    const k = head(e);
    if (selfSigs.has(k)) {
      return xalAddModSigs(tail(ents), selfSigs, acc);
    } else {
      return xalAddModSigs(tail(ents), selfSigs, mapPut(acc, k, tail(e)));
    }
  }
}

/** Expand all (import <mod>) declarations in a unit into its externs map. */
/** @param {string} ibin @param {bigint} pos @param {bigint} n @param {ReadonlyMap<string, readonly XalStranypair[]>} modSigMap @param {XalStrset} selfSigs @param {XalUniqanymap} acc @returns {XalUniqanymap} */
function xalCollectImportExterns(ibin, pos, n, modSigMap, selfSigs, acc) {
  if ((pos >= n)) {
    return acc;
  } else {
    const [impMod, npos] = xalReadStrAt(ibin, pos);
    const ents = al_map_get_or(modSigMap, impMod, null);
    return xalCollectImportExterns(ibin, npos, n, modSigMap, selfSigs, xalAddModSigs(ents, selfSigs, acc));
  }
}

/** Convert a HAMT map into an association list over the given key list. */
/** @template K, V @param {readonly K[]} keys @param {ReadonlyMap<K, V>} mp @param {readonly [K, V][]} acc @returns {readonly [K, V][]} */
function xalMapToAlist(keys, mp, acc) {
  if ((keys === null)) {
    return acc;
  } else {
    const key = head(keys);
    return xalMapToAlist(tail(keys), mp, cons(cons(key, (mp.get(key) ?? null)), acc));
  }
}

/**
 * The compiler itself derives each module's interface (`xa-xao-iface`, run once
 * per distinct source+compiler and cached as an authenticated xif_<key>.xif
 * file). Line protocol: "XIF1" / "T trig..." / "M <meta>" / "S <name> <ar> <stub>".
 * A dependent module receives (xif-meta ..)/(xif-sig ..) items for exactly the
 * sibling names it references; they are part of its object cache key, so a
 * changed interface recompiles precisely the dependents that use it.
 * Find the offset of the next LF byte or end-of-text in an XIF1 interface buffer.
 */
/** @param {string} text @param {bigint} pos @param {bigint} n @returns {bigint} */
function xalXifLineEnd(text, pos, n) {
  const nl = stringFind(text, "\n", pos);
  if ((nl < 0n)) {
    return n;
  } else {
    return nl;
  }
}

/** Split an XIF1 'T' trigger line on ASCII spaces and unescape each token, failing closed on malformed escapes. */
/** @param {string} s @param {bigint} i @param {bigint} n @param {bigint} start @param {XalStrlist} acc */
function xalXifSplitSp(s, i, n, start, acc) {
  if ((i >= n)) {
    if ((start < n)) {
      const u = xalUnescSlice(s, start, n);
      if ((u === null)) {
        return [null, "Malformed interface trigger line"];
      } else {
        return [reverse(cons(u, acc)), null];
      }
    } else {
      return [reverse(acc), null];
    }
  } else if ((al_at(s, i) === 32n)) {
    if ((start < i)) {
      const u = xalUnescSlice(s, start, i);
      if ((u === null)) {
        return [null, "Malformed interface trigger line"];
      } else {
        return xalXifSplitSp(s, al_wrap((i + 1n)), n, al_wrap((i + 1n)), cons(u, acc));
      }
    } else {
      return xalXifSplitSp(s, al_wrap((i + 1n)), n, al_wrap((i + 1n)), acc);
    }
  } else {
    return xalXifSplitSp(s, al_wrap((i + 1n)), n, start, acc);
  }
}

/** Reverse single-line XIF1 payload escapes (\\, \n, \r) on s[a,b), returning nil on malformed escapes or raw CR/LF. */
/** @param {string} s @param {bigint} i @param {bigint} b @param {bigint} start @param {XalStrlist} acc */
function xalXifUnescLineLoop(s, i, b, start, acc) {
  if ((i >= b)) {
    return bytesConcat(reverse(cons(al_sub(s, start, b), acc)));
  } else if (((al_at(s, i) === 10n) || (al_at(s, i) === 13n))) {
    return null;
  } else if ((!(al_at(s, i) === 92n))) {
    return xalXifUnescLineLoop(s, al_wrap((i + 1n)), b, start, acc);
  } else if ((al_wrap((i + 1n)) >= b)) {
    return null;
  } else {
    const c = al_at(s, al_wrap((i + 1n)));
    const rep = ((c === 92n) ? "\\" : ((c === 110n) ? "\n" : ((c === 114n) ? "\r" : null)));
    if ((rep === null)) {
      return null;
    } else {
      return xalXifUnescLineLoop(s, al_wrap((i + 2n)), b, al_wrap((i + 2n)), cons(rep, cons(al_sub(s, start, i), acc)));
    }
  }
}

/** Decode an escaped XIF1 'M' or 'S' payload slice, returning nil if framing escapes are malformed. */
/** @param {string} s @param {bigint} a @param {bigint} b */
function xalXifUnescLine(s, a, b) {
  if ((a >= b)) {
    return null;
  } else {
    return xalXifUnescLineLoop(s, a, b, a, null);
  }
}

/** Check that xs is a proper list of non-empty strings (for validating __xa_mod_meta export/nullary/macro lists). */
/** @returns {boolean} */
function xalXifStrListP(xs) {
  if ((xs === null)) {
    return true;
  } else if ((pairp(xs) && stringp(head(xs)) && (al_len(head(xs)) > 0n))) {
    return xalXifStrListP(tail(xs));
  } else {
    return null;
  }
}

/** Check that xs is a proper list of (non-empty-string . non-neg-int) pairs (for validating __xa_mod_meta type lists). */
/** @returns {boolean} */
function xalXifTypListP(xs) {
  if ((xs === null)) {
    return true;
  } else if (pairp(xs)) {
    const e = head(xs);
    if ((pairp(e) && stringp(head(e)) && (al_len(head(e)) > 0n) && numberp(tail(e)) && (tail(e) >= 0n))) {
      return xalXifTypListP(tail(xs));
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * Check the parameter list of one Wave-T9C trait method: `(("<param>" <type>) ...)`, never dotted pairs, so a
 * record stays readable by the one reader every tool shares.
 */
/** @returns {boolean} */
function xalXifTraitParamsP(ps) {
  if ((ps === null)) {
    return true;
  } else if (pairp(ps)) {
    const p = head(ps);
    if ((pairp(p) &&
      al_truthy(xalXifProperListP(p)) &&
      (xalListLen(p) === 2n) &&
      stringp(head(p)) &&
      (al_len(head(p)) > 0n))) {
      return xalXifTraitParamsP(tail(ps));
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * Check the optional contract slot of a trait method: a non-empty proper list of `(requires e ...)` /
 * `(ensures e ...)` / `(decreases e ...)` clauses, mirroring the compiler's `xa-tr-valid-ctrs-p`.
 */
/** @returns {boolean} */
function xalXifTraitCtrsP(cs) {
  if ((cs === null)) {
    return true;
  } else if (pairp(cs)) {
    const c = head(cs);
    if ((pairp(c) &&
      al_truthy(xalXifProperListP(c)) &&
      symbolp(head(c)) &&
      (!(head(c) === null)) &&
      pairp(tail(c)) &&
      al_truthy((() => {
        const h = stringDowncase(al_str(head(c)));
        return (al_equal(h, "requires") || (al_equal(h, "ensures") || al_equal(h, "decreases")));
      })()))) {
      return xalXifTraitCtrsP(tail(cs));
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * Check the method list of a __xa_trait_meta record: each entry is
 * `("<Method>" (("<param>" <type>) ...) <ret> ("<eff>" ...) [((requires ...) (ensures ...) ...)] [<default-p>])`
 * with a declared return type; the fifth slot carries the method's contracts to impls in sibling units and the
 * optional Wave-T11 sixth slot marks a method the trait declares a default body for.
 */
/** @returns {boolean} */
function xalXifTraitMethodsP(ms) {
  if ((ms === null)) {
    return true;
  } else if (pairp(ms)) {
    const m = head(ms);
    if ((pairp(m) &&
      al_truthy(xalXifProperListP(m)) &&
      al_truthy(xalXifTraitMethodShapeP(m)) &&
      stringp(nth(0n, m)) &&
      (al_len(nth(0n, m)) > 0n) &&
      al_truthy(xalXifTraitParamsP(nth(1n, m))) &&
      (!(nth(2n, m) === null)) &&
      al_truthy(xalXifStrListP(nth(3n, m))))) {
      return xalXifTraitMethodsP(tail(ms));
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * Check the slot count and optional tail slots of one trait method entry: 4 bare slots, a 5th carrying the
 * method's contract clauses, or a Wave-T11 6th marking a method the trait declares a default body for (whose
 * contract slot may be empty).
 */
/** @returns {boolean} */
function xalXifTraitMethodShapeP(m) {
  const n = xalListLen(m);
  if ((n === 4n)) {
    return true;
  } else if ((n === 5n)) {
    return (pairp(nth(4n, m)) ? xalXifTraitCtrsP(nth(4n, m)) : null);
  } else if ((n === 6n)) {
    return (
      al_truthy(((nth(4n, m) === null) ? true : (pairp(nth(4n, m)) ? xalXifTraitCtrsP(nth(4n, m)) : null)))
        ? (al_bool((nth(5n, m) === null)) || al_equal(nth(5n, m), true))
        : null
    );
  } else {
    return null;
  }
}

/**
 * Check the optional Wave-T11 supertrait slot of a __xa_trait_meta record: a proper list of non-empty lowercased
 * trait names, so `(trait (Ord a) :super (Eq a) ...)` publishes the supertraits an impl of `Ord` also owes.
 */
/** @returns {boolean} */
function xalXifTraitSupersP(ss) {
  if ((ss === null)) {
    return true;
  } else if (pairp(ss)) {
    if ((stringp(head(ss)) && (al_len(head(ss)) > 0n))) {
      return xalXifTraitSupersP(tail(ss));
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * Check the optional Wave-T11 constraint slot of a __xa_impl_meta record: a proper list of
 * `("<tparam>" "<trait>" ...)` entries, the obligations a parameterized `(impl ((a Ord)) (Ord (list a)) ...)`
 * places on its type arguments.
 */
/** @returns {boolean} */
function xalXifImplConstraintsP(cs) {
  if ((cs === null)) {
    return true;
  } else if (pairp(cs)) {
    const c = head(cs);
    if ((pairp(c) &&
      al_truthy(xalXifProperListP(c)) &&
      (xalListLen(c) >= 2n) &&
      al_truthy(xalXifStrListP(c)))) {
      return xalXifImplConstraintsP(tail(cs));
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * Check the method list of a __xa_impl_meta record: each entry is `("<method>" "<mangled>")`, pairing a trait
 * method with the impl helper name the shared mangling contract gives it.
 */
/** @returns {boolean} */
function xalXifImplMethodsP(ms) {
  if ((ms === null)) {
    return true;
  } else if (pairp(ms)) {
    const m = head(ms);
    if ((pairp(m) &&
      al_truthy(xalXifProperListP(m)) &&
      (xalListLen(m) === 2n) &&
      stringp(nth(0n, m)) &&
      (al_len(nth(0n, m)) > 0n) &&
      stringp(nth(1n, m)) &&
      (al_len(nth(1n, m)) > 0n))) {
      return xalXifImplMethodsP(tail(ms));
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * Validate that an unescaped XIF1 'M' payload parses as one well-formed __xa_struct_meta, __xa_data_meta, __xa_data_base, __xa_type_meta, __xa_mod_meta,
 * Wave-T9C trait/impl, or Wave-T14 __xa_tgen_meta (`xal-tgen-valid-p`) / __xa_tgen_none / __xa_tgen_retry form.
 * A __xa_type_meta record must carry its type-parameter list (effect parameters included, as "!e") in slot
 * 3 with exactly `arity` entries, so a record with tparams and target swapped is rejected here rather than
 * reaching the compiler's own interface validation.
 */
/** @param {string} m @returns {boolean} */
function xalXifValidMetaP(m) {
  const r = tryParseLisp(m);
  if ((!(al_eq(al_at(r, 0n), sym("ok"))))) {
    return null;
  } else {
    const fs = al_at(r, 1n);
    return (
      pairp(fs)
        ? (
          (tail(fs) === null)
            ? (() => {
              const f = head(fs);
              return (
                pairp(f)
                  ? (
                    al_truthy(xalXifProperListP(f))
                      ? (
                        symbolp(head(f))
                          ? (() => {
                            const h = stringDowncase(al_str(head(f)));
                            if (al_equal(h, "__xa_struct_meta")) {
                              return (
                                (xalListLen(f) >= 4n)
                                  ? (
                                    stringp(nth(1n, f))
                                      ? (
                                        (al_len(nth(1n, f)) > 0n)
                                          ? (
                                            numberp(nth(2n, f))
                                              ? ((!(f64p(nth(2n, f)))) ? ((nth(2n, f) >= 0n) ? xalXifProperListP(nth(3n, f)) : null) : null)
                                              : null
                                          )
                                          : null
                                      )
                                      : null
                                  )
                                  : null
                              );
                            } else if (al_equal(h, "__xa_data_meta")) {
                              return (
                                (xalListLen(f) >= 4n)
                                  ? (
                                    stringp(nth(1n, f))
                                      ? (
                                        (al_len(nth(1n, f)) > 0n)
                                          ? (numberp(nth(2n, f)) ? ((!(f64p(nth(2n, f)))) ? xalXifProperListP(nth(3n, f)) : null) : null)
                                          : null
                                      )
                                      : null
                                  )
                                  : null
                              );
                            } else if (al_equal(h, "__xa_data_base")) {
                              return (
                                al_bool((xalListLen(f) === 3n)) &&
                                (
                                  stringp(nth(1n, f)) &&
                                  (
                                    al_bool((al_len(nth(1n, f)) > 0n)) &&
                                    (
                                      numberp(nth(2n, f)) &&
                                      (
                                        al_bool((!(f64p(nth(2n, f))))) &&
                                        (
                                          al_bool((nth(2n, f) >= 1000n)) &&
                                          (
                                            al_bool((nth(2n, f) < 6401000n)) &&
                                            al_bool((al_mod(al_wrap((nth(2n, f) - 1000n)), 64n) === 0n))
                                          )
                                        )
                                      )
                                    )
                                  )
                                )
                              );
                            } else if (al_equal(h, "__xa_type_meta")) {
                              return (
                                al_truthy((
                                  (xalListLen(f) === 5n)
                                    ? true
                                    : ((xalListLen(f) === 6n) ? (al_eq(nth(5n, f), true) ? true : xalXifRefMarkP(nth(5n, f))) : null)
                                ))
                                  ? (
                                    stringp(nth(1n, f))
                                      ? (
                                        (al_len(nth(1n, f)) > 0n)
                                          ? (
                                            numberp(nth(2n, f))
                                              ? (
                                                (!(f64p(nth(2n, f))))
                                                  ? (
                                                    (nth(2n, f) >= 0n)
                                                      ? (
                                                        al_truthy(xalXifStrListP(nth(3n, f)))
                                                          ? al_bool((xalListLen(nth(3n, f)) === nth(2n, f)))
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
                                  )
                                  : null
                              );
                            } else if (al_equal(h, "__xa_trait_meta")) {
                              return (
                                (xalListLen(f) >= 5n)
                                  ? (
                                    (xalListLen(f) <= 6n)
                                      ? (
                                        stringp(nth(1n, f))
                                          ? (
                                            (al_len(nth(1n, f)) > 0n)
                                              ? (
                                                stringp(nth(2n, f))
                                                  ? (
                                                    (al_len(nth(2n, f)) > 0n)
                                                      ? (
                                                        stringp(nth(3n, f))
                                                          ? (
                                                            (al_len(nth(3n, f)) > 0n)
                                                              ? (
                                                                al_truthy(xalXifProperListP(nth(4n, f)))
                                                                  ? (
                                                                    pairp(nth(4n, f))
                                                                      ? (
                                                                        al_truthy(xalXifTraitMethodsP(nth(4n, f)))
                                                                          ? (
                                                                            (xalListLen(f) === 5n)
                                                                              ? true
                                                                              : (al_truthy(xalXifProperListP(nth(5n, f))) ? xalXifTraitSupersP(nth(5n, f)) : null)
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
                                  )
                                  : null
                              );
                            } else if (al_equal(h, "__xa_impl_meta")) {
                              return (
                                (xalListLen(f) >= 4n)
                                  ? (
                                    (xalListLen(f) <= 5n)
                                      ? (
                                        stringp(nth(1n, f))
                                          ? (
                                            (al_len(nth(1n, f)) > 0n)
                                              ? (
                                                stringp(nth(2n, f))
                                                  ? (
                                                    (al_len(nth(2n, f)) > 0n)
                                                      ? (
                                                        al_truthy(xalXifProperListP(nth(3n, f)))
                                                          ? (
                                                            pairp(nth(3n, f))
                                                              ? (
                                                                al_truthy(xalXifImplMethodsP(nth(3n, f)))
                                                                  ? (
                                                                    (xalListLen(f) === 4n)
                                                                      ? true
                                                                      : (al_truthy(xalXifProperListP(nth(4n, f))) ? xalXifImplConstraintsP(nth(4n, f)) : null)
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
                                              )
                                              : null
                                          )
                                          : null
                                      )
                                      : null
                                  )
                                  : null
                              );
                            } else if (al_equal(h, "__xa_tgen_meta")) {
                              return (al_truthy(stringEqAt(m, 0n, "(__xa_tgen_meta ")) ? xalTgenValidP(f) : null);
                            } else if (al_equal(h, "__xa_tgen_retry")) {
                              return (al_equal(m, "(__xa_tgen_retry)") && al_bool((xalListLen(f) === 1n)));
                            } else if (al_equal(h, "__xa_tgen_none")) {
                              return (
                                al_truthy(stringEqAt(m, 0n, "(__xa_tgen_none "))
                                  ? (
                                    (xalListLen(f) === 3n)
                                      ? (
                                        al_truthy(xalTgenNameP(nth(1n, f)))
                                          ? (stringp(nth(2n, f)) && al_bool((al_len(nth(2n, f)) > 0n)))
                                          : null
                                      )
                                      : null
                                  )
                                  : null
                              );
                            } else if (al_equal(h, "__xa_xif_feat")) {
                              return (al_truthy(xalT18FeatMarkerP(m)) ? al_bool((xalListLen(f) === 2n)) : null);
                            } else if (al_equal(h, "__xa_mod_meta")) {
                              return (
                                (xalListLen(f) === 6n)
                                  ? (
                                    stringp(nth(1n, f))
                                      ? (
                                        (al_len(nth(1n, f)) > 0n)
                                          ? (
                                            al_truthy(xalXifStrListP(nth(2n, f)))
                                              ? (
                                                al_truthy(xalXifTypListP(nth(3n, f)))
                                                  ? (al_truthy(xalXifStrListP(nth(4n, f))) ? xalXifStrListP(nth(5n, f)) : null)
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
                            } else if (al_truthy(xalT15MemberP(h, ["__xa_trait_meta2", "__xa_impl_meta2", "__xa_xif_feat", "__xa_newtype_meta"]))) {
                              return xalXifValidMeta2P(h, m, f);
                            } else if (al_truthy(xalXuHeadP(h))) {
                              return xalXuValidP(h, m, f);
                            } else if (al_equal(h, "abi-entry")) {
                              return xaXaoAbiEntryFormOkP(f);
                            } else {
                              return null;
                            }
                          })()
                          : null
                      )
                      : null
                  )
                  : null
              );
            })()
            : null
        )
        : null
    );
  }
}

/** Check that xs is a proper list of non-nil symbols (generic/effect-polymorphic def header params). */
/** @returns {boolean} */
function xalXifSymListP(xs) {
  if ((xs === null)) {
    return true;
  } else if ((pairp(xs) && symbolp(head(xs)) && (!(head(xs) === null)))) {
    return xalXifSymListP(tail(xs));
  } else {
    return null;
  }
}

/** Check one def header type-parameter entry: a bare `a`/`!e` symbol, a `(a Trait ...)` constraint, or a constraint with list effect args like `(Store a (!io !fs))`. */
/** @returns {boolean} */
function xalXifHdrTparamP(x) {
  return (
    (symbolp(x) && (!(x === null)))
      ? true
      : (
        pairp(x)
          ? (
            al_truthy(xalXifProperListP(x))
              ? (
                pairp(tail(x))
                  ? (symbolp(head(x)) ? ((!(head(x) === null)) ? xalT18HdrEntryArgsP(tail(x)) : null) : null)
                  : null
              )
              : null
          )
          : null
      )
  );
}

/** Check a def header's type-parameter list, accepting trait-constrained entries and Wave-T15/T18 `:where` tails beside plain tparams. */
/** @returns {boolean} */
function xalXifHdrTparamListP(xs) {
  if ((xs === null)) {
    return true;
  } else if ((pairp(xs) &&
    symbolp(head(xs)) &&
    (!(head(xs) === null)) &&
    al_equal(stringDowncase(al_str(head(xs))), ":where"))) {
    return xalT15WhereP(tail(xs));
  } else if ((pairp(xs) && al_truthy(xalXifHdrTparamP(head(xs))))) {
    return xalXifHdrTparamListP(tail(xs));
  } else {
    return null;
  }
}

/**
 * True when the worklist holds no symbol in the reserved `__xa_` namespace, no improper tail, and at most 4096
 * nodes: a serialized refinement predicate may only name user code and builtins (float and vector literals are data).
 */
// local
/** @param {readonly unknown[]} stk @param {bigint} n @returns {boolean} */
function xalXifMarkCleanP(stk, n) {
  if ((stk === null)) {
    return true;
  } else if ((n > 4096n)) {
    return null;
  } else if (pairp(head(stk))) {
    if (al_truthy(xalXifProperListP(head(stk)))) {
      return xalXifMarkCleanP(append(head(stk), tail(stk)), al_wrap((n + 1n)));
    } else {
      return null;
    }
  } else if ((symbolp(head(stk)) &&
    (!(head(stk) === null)) &&
    al_truthy((() => {
      const s = stringDowncase(al_str(head(stk)));
      return (al_bool((al_len(s) >= 5n)) && al_equal(al_sub(s, 0n, 5n), "__xa_"));
    })()))) {
    return null;
  } else {
    return xalXifMarkCleanP(tail(stk), al_wrap((n + 1n)));
  }
}

/**
 * True for a refinement binder symbol, exactly as the compiler's `xa-ref-binder-sym-p`: not nil, `t`, `_`, a keyword,
 * a `!` effect token or a module-qualified `a/b` name (the reserved `__xa_` space is rejected by the clean check).
 */
// local
/** @returns {boolean} */
function xalXifBinderP(b) {
  return (
    symbolp(b)
      ? (
        (!(b === null))
          ? (
            (!(al_eq(b, true)))
              ? (() => {
                const s = stringDowncase(al_str(b));
                return (
                  al_bool((al_len(s) > 0n)) &&
                  (
                    al_bool((!(al_at(s, 0n) === 58n))) &&
                    (
                      al_bool((!(al_at(s, 0n) === 33n))) &&
                      (
                        al_bool((!(al_equal(s, "t")))) &&
                        (
                          al_bool((!(al_equal(s, "nil")))) &&
                          (al_bool((!(al_equal(s, "_")))) && al_bool((stringFind(s, "/", 0n) < 0n)))
                        )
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
  );
}

/** True when every element of `ps` is a call-shaped predicate `(head ...)` with a symbol head. */
// local
/** @returns {boolean} */
function xalXifPredsP(ps) {
  if ((ps === null)) {
    return true;
  } else if ((pairp(ps) && pairp(head(ps)) && symbolp(head(head(ps))) && (!(head(head(ps)) === null)))) {
    return xalXifPredsP(tail(ps));
  } else {
    return null;
  }
}

/** True when every chain level is `(binder pred ...)` with at least one predicate. */
// local
/** @returns {boolean} */
function xalXifLevelsP(lvs) {
  if ((lvs === null)) {
    return true;
  } else if ((pairp(lvs) &&
    pairp(head(lvs)) &&
    al_truthy(xalXifBinderP(head(head(lvs)))) &&
    pairp(tail(head(lvs))) &&
    al_truthy(xalXifPredsP(tail(head(lvs)))))) {
    return xalXifLevelsP(tail(lvs));
  } else {
    return null;
  }
}

/** Head of a container type node of a `(ctr T)` mark (`list`, `vec`, `vector`, `pvec`, `map`), or "". */
// local
/** @returns {string} */
function xalXifCtrHead(x) {
  if ((pairp(x) && symbolp(head(x)) && (!(head(x) === null)))) {
    const h = stringDowncase(al_str(head(x)));
    const n = xalListLen(x);
    if (((n === 2n) &&
      (al_equal(h, "list") || al_equal(h, "vec") || al_equal(h, "vector") || al_equal(h, "pvec")))) {
      return h;
    } else if (((n === 3n) &&
      (al_equal(h, "vec") || al_equal(h, "vector")) &&
      (symbolp(nth(2n, x)) || (numberp(nth(2n, x)) && (!(f64p(nth(2n, x)))))))) {
      return h;
    } else if (((n === 3n) && al_equal(h, "map"))) {
      return h;
    } else {
      return "";
    }
  } else {
    return "";
  }
}

/** True for a record type node `(record item ...)`. */
// local
/** @returns {boolean} */
function xalXifRecP(x) {
  return (pairp(x) && (symbolp(head(x)) && al_equal(stringDowncase(al_str(head(x))), "record")));
}

/** True for a nullable type node `(? T)`. */
// local
/** @returns {boolean} */
function xalXifOptP(x) {
  return (
    pairp(x) &&
    (symbolp(head(x)) && (al_equal(al_str(head(x)), "?") && al_bool((xalListLen(x) === 2n))))
  );
}

/** True for the top of a `(ctr T)` mark: a container, a nullable container or alias name `(? Name)`, or a record. */
// local
/** @returns {boolean} */
function xalXifCtrTopP(x) {
  const t0 = (al_truthy(xalXifOptP(x)) ? nth(1n, x) : x);
  return al_or(
    xalXifRecP(t0),
    () => (
      (!(al_equal(xalXifCtrHead(t0), "")))
        ? true
        : (
          al_truthy(xalXifOptP(x))
            ? (symbolp(t0) && (al_bool((!(t0 === null))) && al_bool((!(al_eq(t0, true))))))
            : null
        )
    )
  );
}

/** Field types of a record's items `(:k T)` / `(:k :opt T)` pushed onto `stk`; `&open` and its row stay out. */
// local
/** @param {unknown} items @param {readonly unknown[]} stk @returns {readonly unknown[]} */
function xalXifRecItems(items, stk) {
  if ((!pairp(items))) {
    return stk;
  } else if ((pairp(head(items)) && (xalListLen(head(items)) >= 2n))) {
    return xalXifRecItems(tail(items), cons(head(reverse(head(items))), stk));
  } else {
    return xalXifRecItems(tail(items), stk);
  }
}

/**
 * Validates every type node of a `(ctr T)` mark: names, length indices, containers, `(? T)`, record forms, and
 * inline refinement specs `(Base binder pred ...)` with a valid binder and call-shaped predicates.
 */
// local
/** @param {readonly unknown[]} stk @param {bigint} n @returns {boolean} */
function xalXifCtrTypesP(stk, n) {
  if ((stk === null)) {
    return true;
  } else if ((n > 4096n)) {
    return null;
  } else if ((symbolp(head(stk)) || (numberp(head(stk)) && (!f64p(head(stk)))))) {
    return xalXifCtrTypesP(tail(stk), al_wrap((n + 1n)));
  } else if ((!(pairp(head(stk)) && al_truthy(xalXifProperListP(head(stk)))))) {
    return null;
  } else if ((!(al_equal(xalXifCtrHead(head(stk)), "")))) {
    return xalXifCtrTypesP(append(tail(head(stk)), tail(stk)), al_wrap((n + 1n)));
  } else if (al_truthy(xalXifOptP(head(stk)))) {
    return xalXifCtrTypesP(cons(nth(1n, head(stk)), tail(stk)), al_wrap((n + 1n)));
  } else if (al_truthy(xalXifRecP(head(stk)))) {
    return xalXifCtrTypesP(xalXifRecItems(tail(head(stk)), tail(stk)), al_wrap((n + 1n)));
  } else if (((xalListLen(head(stk)) >= 3n) &&
    symbolp(head(head(stk))) &&
    al_truthy(xalXifBinderP(nth(1n, head(stk)))) &&
    al_truthy(xalXifPredsP(tail(tail(head(stk))))))) {
    return xalXifCtrTypesP(tail(stk), al_wrap((n + 1n)));
  } else {
    return null;
  }
}

/**
 * Strict check of slot 5 of a `__xa_type_meta` record: `(refine (binder pred ...) ...)`, the base-first chain
 * levels of a refined alias, or `(ctr T)`, the raw container, nullable container or record target of an alias that
 * carries a refinement inside.
 */
// local
/** @returns {boolean} */
function xalXifRefMarkP(m) {
  return (
    pairp(m)
      ? (
        al_truthy(xalXifProperListP(m))
          ? (
            symbolp(head(m))
              ? (
                pairp(tail(m))
                  ? (
                    al_truthy(xalXifMarkCleanP([m], 0n))
                      ? (() => {
                        const h = stringDowncase(al_str(head(m)));
                        if (al_equal(h, "refine")) {
                          return xalXifLevelsP(tail(m));
                        } else if (al_equal(h, "ctr")) {
                          return (
                            (tail(tail(m)) === null)
                              ? (al_truthy(xalXifCtrTopP(nth(1n, m))) ? xalXifCtrTypesP([nth(1n, m)], 0n) : null)
                              : null
                          );
                        } else {
                          return null;
                        }
                      })()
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
}

/** Check that xs is a proper nil-terminated list (rejecting dotted tails on XIF1 stubs). */
/** @returns {boolean} */
function xalXifProperListP(xs) {
  if ((xs === null)) {
    return true;
  } else if (pairp(xs)) {
    return xalXifProperListP(tail(xs));
  } else {
    return null;
  }
}

/** Count bound parameters in an XIF1 stub parameter list, excluding the `&rest` variadic marker. */
/** @param {bigint} acc @returns {bigint} */
function xalXifParamCount(ps, acc) {
  if ((ps === null)) {
    return acc;
  } else if ((symbolp(head(ps)) &&
    (!(head(ps) === null)) &&
    al_equal(stringDowncase(al_str(head(ps))), "&rest"))) {
    return xalXifParamCount(tail(ps), acc);
  } else {
    return xalXifParamCount(tail(ps), al_wrap((acc + 1n)));
  }
}

/** Validate that an unescaped XIF1 'S' stub parses as one plain or generic/effect-poly def/defun matching the declared name, with optional expected arity (`< 0` skips arity match). */
/** @param {string} name @param {bigint} ar @param {string} stub @returns {boolean} */
function xalXifValidStubArP(name, ar, stub) {
  const r = tryParseLisp(stub);
  if ((!(al_eq(al_at(r, 0n), sym("ok"))))) {
    return null;
  } else {
    const fs = al_at(r, 1n);
    return (
      pairp(fs)
        ? (
          (tail(fs) === null)
            ? (() => {
              const f = head(fs);
              return (
                pairp(f)
                  ? (
                    al_truthy(xalXifProperListP(f))
                      ? (
                        symbolp(head(f))
                          ? (
                            al_truthy((() => {
                              const h = stringDowncase(al_str(head(f)));
                              return (al_equal(h, "def") || al_equal(h, "defun"));
                            })())
                              ? (
                                pairp(tail(f))
                                  ? (
                                    pairp(tail(tail(f)))
                                      ? (
                                        pairp(tail(tail(tail(f))))
                                          ? (
                                            al_truthy(xalXifProperListP(nth(2n, f)))
                                              ? (
                                                al_truthy(xalXifRecordsOkP(xalXifStubParamTypes(nth(2n, f), [tail(tail(tail(f)))]), 0n))
                                                  ? (
                                                    ((ar < 0n) || (xalXifParamCount(nth(2n, f), 0n) === ar))
                                                      ? (() => {
                                                        const hdr = nth(1n, f);
                                                        if ((symbolp(hdr) && (!(hdr === null)))) {
                                                          return al_equal(stringDowncase(al_str(hdr)), stringDowncase(name));
                                                        } else if ((pairp(hdr) &&
                                                          symbolp(head(hdr)) &&
                                                          (!(head(hdr) === null)) &&
                                                          pairp(tail(hdr)) &&
                                                          al_truthy(xalXifHdrTparamListP(tail(hdr))))) {
                                                          return al_equal(stringDowncase(al_str(head(hdr))), stringDowncase(name));
                                                        } else {
                                                          return null;
                                                        }
                                                      })()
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
                              )
                              : null
                          )
                          : null
                      )
                      : null
                  )
                  : null
              );
            })()
            : null
        )
        : null
    );
  }
}

/**
 * Wave-T15: every `(record ...)` / `(!record ...)` form inside a stub's parameter list and return spec must follow
 * the record grammar (keyword keys, `(:k T)` or `(:k :opt T)`, no duplicate key, `&open [r]` last), so a hand-edited
 * `(record (:k))` is rejected rather than accepted as a well-formed list. Explicit stack; bounded node count.
 */
/** @param {bigint} n @returns {boolean} */
function xalXifRecordsOkP(stk, n) {
  if ((stk === null)) {
    return true;
  } else if ((n > 100000n)) {
    return null;
  } else if ((!pairp(head(stk)))) {
    return xalXifRecordsOkP(tail(stk), al_wrap((n + 1n)));
  } else if (al_truthy(xalXifRecHeadP(head(head(stk))))) {
    return (
      al_truthy(xalXifRecItemsOkP(tail(head(stk)), null))
        ? (
          al_truthy(xalT21RecFieldsOkP(tail(head(stk))))
            ? xalXifRecordsOkP(xalXifRecPushTypes(tail(head(stk)), tail(stk)), al_wrap((n + 1n)))
            : null
        )
        : null
    );
  } else if (al_truthy(xalT18DynHeadP(head(head(stk))))) {
    return (
      al_truthy(xalT18DynTypeP(head(stk)))
        ? xalXifRecordsOkP(xalT18DynPushTypes(head(stk), tail(stk)), al_wrap((n + 1n)))
        : null
    );
  } else if (al_truthy(xalT21VecFormP(head(stk)))) {
    return (
      al_truthy(xalT21VecTypeOkP(head(stk)))
        ? xalXifRecordsOkP(xalT21VecPushTypes(head(stk), tail(stk)), al_wrap((n + 1n)))
        : null
    );
  } else {
    return xalXifRecordsOkP(xalXifPushElems(head(stk), tail(stk)), al_wrap((n + 1n)));
  }
}

/** Pushes every element of list `xs` (and an improper tail atom) onto the walk stack `rem`. */
function xalXifPushElems(xs, rem) {
  if ((xs === null)) {
    return rem;
  } else if ((!pairp(xs))) {
    return cons(xs, rem);
  } else {
    return xalXifPushElems(tail(xs), cons(head(xs), rem));
  }
}

/**
 * Type positions of a stub: each typed parameter's annotation (never a binder name, so a parameter called `record`
 * is not read as a type), pushed in front of `acc` (the return spec and capability tail).
 */
function xalXifStubParamTypes(ps, acc) {
  if ((!pairp(ps))) {
    return acc;
  } else if ((pairp(head(ps)) && pairp(tail(head(ps))))) {
    return xalXifStubParamTypes(tail(ps), cons(tail(head(ps)), acc));
  } else {
    return xalXifStubParamTypes(tail(ps), acc);
  }
}

/** True for the `record` / `!record` type heads. */
/** @returns {boolean} */
function xalXifRecHeadP(h) {
  return (
    symbolp(h) &&
    (
      al_bool((!(h === null))) &&
      (
        al_equal(stringDowncase(al_str(h)), "record") ||
        al_equal(stringDowncase(al_str(h)), "!record")
      )
    )
  );
}

/** True for a keyword record key symbol (`:k`, at least one byte after the colon). */
/** @returns {boolean} */
function xalXifRecKwP(k) {
  return (
    symbolp(k) &&
    (
      al_bool((!(k === null))) &&
      (al_bool((al_len(al_str(k)) >= 2n)) && al_bool((al_at(al_str(k), 0n) === 58n)))
    )
  );
}

/** True when string `s` is in list `xs`. */
/** @param {string} s @returns {boolean} */
function xalXifRecSeenP(s, xs) {
  if ((xs === null)) {
    return null;
  } else if (al_equal(head(xs), s)) {
    return true;
  } else {
    return xalXifRecSeenP(s, tail(xs));
  }
}

/** Validates the items of one record form: fields, then an optional `&open [row]` tail, with no duplicate key. */
/** @returns {boolean} */
function xalXifRecItemsOkP(items, seen) {
  if ((items === null)) {
    return true;
  } else if ((!pairp(items))) {
    return null;
  } else if ((symbolp(head(items)) &&
    (!(head(items) === null)) &&
    al_equal(stringDowncase(al_str(head(items))), "&open"))) {
    return (
      al_bool((tail(items) === null)) ||
      (
        pairp(tail(items)) &&
        (
          al_bool((tail(tail(items)) === null)) &&
          (
            symbolp(head(tail(items))) &&
            (
              al_bool((!(head(tail(items)) === null))) &&
              (
                al_bool((!(al_eq(head(tail(items)), true)))) &&
                (
                  al_bool((!(al_at(al_str(head(tail(items))), 0n) === 33n))) &&
                  al_bool((!al_truthy(xalXifRecKwP(head(tail(items))))))
                )
              )
            )
          )
        )
      )
    );
  } else {
    const it = head(items);
    return (
      pairp(it)
        ? (
          al_truthy(xalXifProperListP(it))
            ? (
              al_truthy(xalXifRecKwP(head(it)))
                ? (
                  ((xalListLen(it) === 2n) ||
                    ((xalListLen(it) === 3n) &&
                      symbolp(nth(1n, it)) &&
                      (!(nth(1n, it) === null)) &&
                      al_equal(stringDowncase(al_str(nth(1n, it))), ":opt")))
                    ? (
                      (!(al_truthy(xalXifRecSeenP(al_str(head(it)), seen))))
                        ? xalXifRecItemsOkP(tail(items), cons(al_str(head(it)), seen))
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
  }
}

/** Pushes the field types of a (validated) record form's items onto the walk stack, so nested records are checked. */
function xalXifRecPushTypes(items, rem) {
  if ((!pairp(items))) {
    return rem;
  } else if ((pairp(head(items)) && pairp(tail(head(items))))) {
    return xalXifRecPushTypes(tail(items), cons((pairp(tail(tail(head(items)))) ? nth(2n, head(items)) : nth(1n, head(items))), rem));
  } else {
    return xalXifRecPushTypes(tail(items), rem);
  }
}

/** Validate that an unescaped XIF1 'S' stub parses as one plain or generic/effect-poly def/defun matching the declared name with proper parameter list. */
/** @param {string} name @param {string} stub @returns {boolean} */
function xalXifValidStubP(name, stub) {
  return xalXifValidStubArP(name, -1n, stub);
}

/** S line body "name arity stub": returns (vec name arity stub-text) or nil */
/** @param {string} body */
function xalXifParseSig(body) {
  const n = al_len(body);
  const s1 = stringFind(body, " ", 0n);
  if ((s1 <= 0n)) {
    return null;
  } else {
    const s2 = stringFind(body, " ", al_wrap((s1 + 1n)));
    if ((s2 <= al_wrap((s1 + 1n)))) {
      return null;
    } else if ((!(al_truthy(xalIsIntSlice(body, al_wrap((s1 + 1n)), s2))))) {
      return null;
    } else {
      const nm = xalUnescSlice(body, 0n, s1);
      const stub = xalXifUnescLine(body, al_wrap((s2 + 1n)), n);
      if (((nm === null) || (stub === null))) {
        return null;
      } else {
        const [ar, ok] = xalParseIntSlice(body, al_wrap((s1 + 1n)), s2);
        if ((al_truthy(ok) && (ar >= 0n) && al_truthy(xalXifValidStubArP(nm, ar, stub)))) {
          return [nm, ar, stub];
        } else {
          return null;
        }
      }
    }
  }
}

/** Parses interface text -> (values (vec trigs metas sigs) err). metas: sexp texts, sigs: (vec name ar stub) in order. */
/** @param {string} text @param {bigint} pos @param {bigint} n @param {boolean} seenT @param {XalStrlist} trigs @param {XalStrlist} metas @param {XalVeclist} sigs */
function xalXifParseLoop(text, pos, n, seenT, trigs, metas, sigs) {
  if ((pos >= n)) {
    if ((!al_truthy(xalT18IfaceMetaOkP(metas)))) {
      return [null, "Malformed interface metadata line"];
    } else if ((!(al_truthy(xalT21IfaceOkP(metas, sigs))))) {
      return [null, "cross-unit interface of unit uses Wave-T21 records without the t21 marker"];
    } else {
      return [[trigs, reverse(metas), reverse(sigs)], null];
    }
  } else {
    const e = xalXifLineEnd(text, pos, n);
    const nxt = al_wrap((e + 1n));
    if ((e === pos)) {
      return xalXifParseLoop(text, nxt, n, seenT, trigs, metas, sigs);
    } else {
      const c = al_at(text, pos);
      if (((al_wrap((e - pos)) > 1n) && (al_at(text, al_wrap((pos + 1n))) === 32n))) {
        if ((c === 84n)) {
          if (al_truthy(seenT)) {
            return [null, "Duplicate interface trigger line"];
          } else {
            const [ts, terr] = xalXifSplitSp(text, al_wrap((pos + 2n)), e, al_wrap((pos + 2n)), null);
            if (al_truthy(terr)) {
              return [null, terr];
            } else {
              return xalXifParseLoop(text, nxt, n, true, ts, metas, sigs);
            }
          }
        } else if ((c === 77n)) {
          const m = xalXifUnescLine(text, al_wrap((pos + 2n)), e);
          if ((al_truthy(m) && al_truthy(xalXifValidMetaP(m)))) {
            return xalXifParseLoop(text, nxt, n, seenT, trigs, cons(m, metas), sigs);
          } else {
            return [null, "Malformed interface metadata line"];
          }
        } else if ((c === 83n)) {
          const sg = xalXifParseSig(al_sub(text, al_wrap((pos + 2n)), e));
          if (al_truthy(sg)) {
            return xalXifParseLoop(text, nxt, n, seenT, trigs, metas, cons(sg, sigs));
          } else {
            return [null, "Malformed interface signature line"];
          }
        } else {
          return [null, "Unknown interface line"];
        }
      } else if (((c === 84n) && (al_wrap((e - pos)) === 1n))) {
        if (al_truthy(seenT)) {
          return [null, "Duplicate interface trigger line"];
        } else {
          return xalXifParseLoop(text, nxt, n, true, null, metas, sigs);
        }
      } else {
        return [null, "Unknown interface line"];
      }
    }
  }
}

/**
 * Validate the 'XIF1\n' header and parse a cached module interface into triggers, metas, and typed signatures; the
 * W13-C shard (xa-xao-abi-entry-check) vets the interface's `abi-entry` records first.
 */
/** @param {string} text */
function xalXifParse(text) {
  if ((!(al_truthy(stringEqAt(text, 0n, "XIF1\n"))))) {
    return [null, "Invalid interface header"];
  } else if ((!al_truthy(xaXaoAbiEntryCheck(text)))) {
    return [null, "Invalid interface abi-entry record"];
  } else {
    return xalXifParseLoop(text, 5n, al_len(text), null, null, null, null);
  }
}

/** Compute the content-addressed cache filename ('xif_<hash>.xif') for a unit's interface file. */
/** @param {string} cacheDir @param {string} compKey @param {string} h16 @returns {string} */
function xalXifPath(cacheDir, compKey, h16) {
  return xalPathJoin(cacheDir, ("xif_" + xalHash16Multi([compKey, "xif5", h16]) + ".xif"));
}

/** Check whether a byte is a true parse-lisp delimiter (whitespace 9/10/13/32 or syntax delimiters). */
/** @param {bigint} c @returns {boolean} */
function xalPrescanDelimP(c) {
  return (
    al_bool((c === 32n)) ||
    (
      al_bool((c === 10n)) ||
      (
        al_bool((c === 9n)) ||
        (
          al_bool((c === 13n)) ||
          (
            al_bool((c === 40n)) ||
            (
              al_bool((c === 41n)) ||
              (
                al_bool((c === 59n)) ||
                (
                  al_bool((c === 34n)) ||
                  (al_bool((c === 39n)) || (al_bool((c === 44n)) || al_bool((c === 96n))))
                )
              )
            )
          )
        )
      )
    )
  );
}

/** Scan end index of an unescaped Lisp atom token starting at i, stopping on true parse-lisp delimiters, escapes, or non-WS control bytes. */
/** @param {string} s @param {bigint} i @param {bigint} n @returns {bigint} */
function xalPrescanAtomEnd(s, i, n) {
  if ((i >= n)) {
    return i;
  } else {
    const c = al_at(s, i);
    if ((al_truthy(xalPrescanDelimP(c)) || (c < 32n) || (c === 124n) || (c === 92n))) {
      return i;
    } else {
      return xalPrescanAtomEnd(s, al_wrap((i + 1n)), n);
    }
  }
}

/** Test whether a top-level form head keyword requires XIF1 interface extraction. */
/** @param {string} tok @returns {boolean} */
function xalIfaceHeadKwP(tok) {
  return (
    al_equal(tok, "defmacro") ||
    (
      al_equal(tok, "module") ||
      (
        al_equal(tok, "struct") ||
        (
          al_equal(tok, "defstruct") ||
          (
            al_equal(tok, "newtype") ||
            (
              al_equal(tok, "data") ||
              (
                al_equal(tok, "trait") ||
                (
                  al_equal(tok, "impl") ||
                  (al_equal(tok, "type") || (al_equal(tok, "extern-c") || al_equal(tok, "export-c")))
                )
              )
            )
          )
        )
      )
    )
  );
}

/** Conservatively scan source text to test whether xa-xao-iface could emit any non-empty triggers, metas, or sigs. */
/** @param {string} s @param {bigint} i @param {bigint} n @param {bigint} depth @param {bigint} hst @returns {boolean} */
function xalUnitMayHaveIfaceLoop(s, i, n, depth, hst) {
  if ((i >= n)) {
    return al_bool((!(depth === 0n)));
  } else {
    const c = al_at(s, i);
    if (((c === 32n) || (c === 10n) || (c === 9n) || (c === 13n))) {
      return xalUnitMayHaveIfaceLoop(s, bytesSkipWs(s, al_wrap((i + 1n))), n, depth, hst);
    } else if ((c < 32n)) {
      return true;
    } else if ((c === 59n)) {
      const nl = bytesFindByte(s, al_wrap((i + 1n)), 10n);
      return xalUnitMayHaveIfaceLoop(s, ((nl < 0n) ? n : al_wrap((nl + 1n))), n, depth, hst);
    } else if ((c === 34n)) {
      if (((hst >= 1n) && (hst <= 4n))) {
        return true;
      } else {
        return xalUnitMayHaveIfaceLoop(s, xalMacSkipStr(s, al_wrap((i + 1n)), n), n, depth, (((hst === 5n) || (hst === 6n)) ? 0n : hst));
      }
    } else if ((c === 124n)) {
      if (((hst >= 1n) && (hst <= 6n))) {
        return true;
      } else {
        const res = xalMacScanBar(s, al_wrap((i + 1n)), n, 0n, true);
        if (al_truthy(head(res))) {
          return true;
        } else {
          return xalUnitMayHaveIfaceLoop(s, tail(res), n, depth, 0n);
        }
      }
    } else if ((c === 92n)) {
      if (((hst >= 1n) && (hst <= 6n))) {
        return true;
      } else {
        return xalUnitMayHaveIfaceLoop(s, bytesScanAtom(s, al_wrap((i + 1n))), n, depth, 0n);
      }
    } else if (((c === 39n) || (c === 96n) || (c === 44n))) {
      if (((hst >= 1n) && (hst <= 4n))) {
        return true;
      } else {
        return xalUnitMayHaveIfaceLoop(s, al_wrap((i + 1n)), n, depth, 0n);
      }
    } else if (((c === 35n) && (al_wrap((i + 1n)) < n) && (al_at(s, al_wrap((i + 1n))) === 40n))) {
      if (((hst >= 1n) && (hst <= 4n))) {
        return true;
      } else {
        return xalUnitMayHaveIfaceLoop(s, al_wrap((i + 1n)), n, depth, 0n);
      }
    } else if ((c === 40n)) {
      if ((depth === 0n)) {
        return xalUnitMayHaveIfaceLoop(s, al_wrap((i + 1n)), n, 1n, 1n);
      } else if ((hst === 1n)) {
        return true;
      } else if ((hst === 2n)) {
        return true;
      } else if ((hst === 3n)) {
        return xalUnitMayHaveIfaceLoop(s, al_wrap((i + 1n)), n, al_wrap((depth + 1n)), 4n);
      } else if ((hst === 4n)) {
        return true;
      } else if ((hst === 5n)) {
        return xalUnitMayHaveIfaceLoop(s, al_wrap((i + 1n)), n, al_wrap((depth + 1n)), 6n);
      } else {
        return xalUnitMayHaveIfaceLoop(s, al_wrap((i + 1n)), n, al_wrap((depth + 1n)), 0n);
      }
    } else if ((c === 41n)) {
      if ((depth <= 0n)) {
        return true;
      } else if (((depth === 2n) && (hst === 4n))) {
        return xalUnitMayHaveIfaceLoop(s, al_wrap((i + 1n)), n, 1n, 5n);
      } else if ((depth === 1n)) {
        return xalUnitMayHaveIfaceLoop(s, al_wrap((i + 1n)), n, 0n, 0n);
      } else {
        return xalUnitMayHaveIfaceLoop(s, al_wrap((i + 1n)), n, al_wrap((depth - 1n)), 0n);
      }
    } else {
      const e = bytesScanAtom(s, al_wrap((i + 1n)));
      if ((((c === 100n) || (c === 68n)) && al_truthy(xalMacMatchAtP(s, i, n)))) {
        return true;
      } else if (((al_wrap((e - i)) === 6n) &&
        ((c === 118n) || (c === 86n)) &&
        al_equal(stringDowncase(al_sub(s, i, e)), "values"))) {
        return true;
      } else if ((hst === 1n)) {
        const tok = stringDowncase(al_sub(s, i, e));
        if (al_truthy(xalIfaceHeadKwP(tok))) {
          return true;
        } else if ((al_equal(tok, "def") || al_equal(tok, "defun"))) {
          return xalUnitMayHaveIfaceLoop(s, e, n, depth, 2n);
        } else {
          return xalUnitMayHaveIfaceLoop(s, e, n, depth, 0n);
        }
      } else if ((hst === 2n)) {
        return xalUnitMayHaveIfaceLoop(s, e, n, depth, 3n);
      } else if ((hst === 3n)) {
        if (al_equal(stringDowncase(al_sub(s, i, e)), "nil")) {
          return xalUnitMayHaveIfaceLoop(s, e, n, depth, 5n);
        } else {
          return true;
        }
      } else if ((hst === 4n)) {
        if ((c === 33n)) {
          return true;
        } else {
          return xalUnitMayHaveIfaceLoop(s, e, n, depth, 4n);
        }
      } else if ((hst === 5n)) {
        if ((((al_wrap((e - i)) === 2n) && (c === 45n) && (al_at(s, al_wrap((i + 1n))) === 62n)) ||
          ((c === 33n) && (al_wrap((e - i)) >= 2n)))) {
          return true;
        } else {
          return xalUnitMayHaveIfaceLoop(s, e, n, depth, 0n);
        }
      } else if ((hst === 6n)) {
        if (((c === 33n) && (al_wrap((e - i)) >= 2n))) {
          return true;
        } else {
          return xalUnitMayHaveIfaceLoop(s, e, n, depth, 0n);
        }
      } else {
        return xalUnitMayHaveIfaceLoop(s, e, n, depth, 0n);
      }
    }
  }
}

/** Conservative fast check deciding whether a unit's source may have a non-empty XIF1 interface. */
/** @returns {boolean} */
function xalUnitMayHaveIfaceP(src) {
  if ((src === null)) {
    return true;
  } else {
    const n = al_len(src);
    return xalUnitMayHaveIfaceLoop(src, xalSkipShebang(src, n), n, 0n, 0n);
  }
}

/** Append a length-prefixed token onto the XIF header fingerprint accumulator. */
function xalXifPushTok(acc, tok) {
  return cons(tok, cons(bytesU32(al_len(tok)), acc));
}

/** Advance the interface header state at a list opener. */
// local
/** @param {string} s @param {bigint} i @param {bigint} n @param {bigint} depth @param {bigint} bdepth @param {bigint} mode @param {boolean} mayIf @param {readonly string[]} acc */
function xalIfaceHdrOpen(s, i, n, depth, bdepth, mode, mayIf, acc) {
  if ((depth === bdepth)) {
    return xalIfaceHdrLoop(s, al_wrap((i + 1n)), n, al_wrap((depth + 1n)), bdepth, 1n, mayIf, acc);
  } else if (((mode === 1n) || (mode === 3n) || (mode === 12n) || (mode === 13n))) {
    return [null, true];
  } else if ((mode === 4n)) {
    return xalIfaceHdrLoop(s, al_wrap((i + 1n)), n, al_wrap((depth + 1n)), bdepth, 12n, true, xalXifPushTok(acc, "("));
  } else if ((mode === 2n)) {
    return xalIfaceHdrLoop(s, al_wrap((i + 1n)), n, al_wrap((depth + 1n)), bdepth, 2n, mayIf, xalXifPushTok(acc, "("));
  } else if ((mode === 5n)) {
    return xalIfaceHdrLoop(s, al_wrap((i + 1n)), n, al_wrap((depth + 1n)), bdepth, 6n, mayIf, xalXifPushTok(acc, "("));
  } else if ((mode === 6n)) {
    return xalIfaceHdrLoop(s, al_wrap((i + 1n)), n, al_wrap((depth + 1n)), bdepth, 6n, true, xalXifPushTok(acc, "("));
  } else if (((mode === 7n) || (mode === 10n))) {
    return xalIfaceHdrLoop(s, al_wrap((i + 1n)), n, al_wrap((depth + 1n)), bdepth, 11n, mayIf, acc);
  } else if (((mode === 8n) || (mode === 9n))) {
    return xalIfaceHdrLoop(s, al_wrap((i + 1n)), n, al_wrap((depth + 1n)), bdepth, 9n, true, xalXifPushTok(acc, "("));
  } else {
    return xalIfaceHdrLoop(s, al_wrap((i + 1n)), n, al_wrap((depth + 1n)), bdepth, 0n, mayIf, acc);
  }
}

/** Close a list and finalize completed module, type or capability header tokens. */
// local
/** @param {string} s @param {bigint} i @param {bigint} n @param {bigint} depth @param {bigint} bdepth @param {bigint} mode @param {boolean} mayIf @param {readonly string[]} acc */
function xalIfaceHdrClose(s, i, n, depth, bdepth, mode, mayIf, acc) {
  if ((depth <= 0n)) {
    return [null, true];
  } else if (((depth === 1n) && (bdepth === 1n))) {
    return xalIfaceHdrLoop(s, al_wrap((i + 1n)), n, 0n, 0n, 0n, mayIf, xalXifPushTok(acc, ")mod"));
  } else if (((mode === 1n) || (mode === 3n) || (mode === 4n) || (mode === 5n) || (mode === 8n))) {
    return [null, true];
  } else if ((mode === 12n)) {
    const nd = al_wrap((depth - 1n));
    if ((nd === al_wrap((bdepth + 1n)))) {
      return xalIfaceHdrLoop(s, al_wrap((i + 1n)), n, nd, bdepth, 5n, true, xalXifPushTok(acc, ")"));
    } else {
      return [null, true];
    }
  } else if ((mode === 13n)) {
    const nd = al_wrap((depth - 1n));
    if ((nd === al_wrap((bdepth + 1n)))) {
      return xalIfaceHdrLoop(s, al_wrap((i + 1n)), n, nd, bdepth, 0n, true, xalXifPushTok(acc, ")!cap"));
    } else {
      return [null, true];
    }
  } else if ((mode === 2n)) {
    const nd = al_wrap((depth - 1n));
    return xalIfaceHdrLoop(s, al_wrap((i + 1n)), n, nd, bdepth, ((nd === bdepth) ? 0n : 2n), mayIf, xalXifPushTok(acc, ")"));
  } else if ((mode === 6n)) {
    const nd = al_wrap((depth - 1n));
    if ((nd === al_wrap((bdepth + 1n)))) {
      return xalIfaceHdrLoop(s, al_wrap((i + 1n)), n, nd, bdepth, 7n, mayIf, xalXifPushTok(acc, ")"));
    } else {
      return xalIfaceHdrLoop(s, al_wrap((i + 1n)), n, nd, bdepth, 6n, mayIf, xalXifPushTok(acc, ")"));
    }
  } else if ((mode === 9n)) {
    const nd = al_wrap((depth - 1n));
    if ((nd === al_wrap((bdepth + 1n)))) {
      return xalIfaceHdrLoop(s, al_wrap((i + 1n)), n, nd, bdepth, 10n, mayIf, xalXifPushTok(acc, ")"));
    } else {
      return xalIfaceHdrLoop(s, al_wrap((i + 1n)), n, nd, bdepth, 9n, mayIf, xalXifPushTok(acc, ")"));
    }
  } else {
    return xalIfaceHdrLoop(s, al_wrap((i + 1n)), n, al_wrap((depth - 1n)), bdepth, 0n, mayIf, acc);
  }
}

/** Record interface-relevant atoms, or give up the fast key when a token needs the full reader. */
// local
/** @param {string} s @param {bigint} i @param {bigint} n @param {bigint} depth @param {bigint} bdepth @param {bigint} mode @param {boolean} mayIf @param {readonly string[]} acc @param {bigint} c */
function xalIfaceHdrAtom(s, i, n, depth, bdepth, mode, mayIf, acc, c) {
  const e = xalPrescanAtomEnd(s, i, n);
  if (((e < n) &&
    ((al_at(s, e) === 124n) ||
      (al_at(s, e) === 92n) ||
      ((al_at(s, e) < 32n) &&
        (!((al_at(s, e) === 9n) || (al_at(s, e) === 10n) || (al_at(s, e) === 13n))))))) {
    return [null, true];
  } else if ((((c === 100n) || (c === 68n)) && al_truthy(xalMacMatchAtP(s, i, n)))) {
    return [null, true];
  } else if (((al_wrap((e - i)) === 6n) &&
    ((c === 118n) || (c === 86n)) &&
    al_equal(stringDowncase(al_sub(s, i, e)), "values"))) {
    return [null, true];
  } else if ((depth === bdepth)) {
    return xalIfaceHdrLoop(s, e, n, depth, bdepth, 0n, mayIf, acc);
  } else if ((mode === 1n)) {
    const tok = stringDowncase(al_sub(s, i, e));
    if (al_equal(tok, "defmacro")) {
      return [null, true];
    } else if ((al_equal(tok, "struct") ||
      al_equal(tok, "defstruct") ||
      al_equal(tok, "newtype") ||
      al_equal(tok, "data") ||
      al_equal(tok, "type") ||
      al_equal(tok, "export") ||
      al_equal(tok, "import") ||
      al_equal(tok, "extern-c") ||
      al_equal(tok, "export-c") ||
      al_equal(tok, "trait") ||
      al_equal(tok, "impl"))) {
      return xalIfaceHdrLoop(s, e, n, depth, bdepth, 2n, true, xalXifPushTok(xalXifPushTok(acc, "("), tok));
    } else if (al_equal(tok, "module")) {
      if ((bdepth > 0n)) {
        return [null, true];
      } else {
        return xalIfaceHdrLoop(s, e, n, depth, bdepth, 3n, true, xalXifPushTok(xalXifPushTok(acc, "("), tok));
      }
    } else if ((al_equal(tok, "def") || al_equal(tok, "defun"))) {
      return xalIfaceHdrLoop(s, e, n, depth, bdepth, 4n, mayIf, xalXifPushTok(xalXifPushTok(acc, "("), "def"));
    } else {
      return xalIfaceHdrLoop(s, e, n, depth, bdepth, 0n, mayIf, acc);
    }
  } else if ((mode === 2n)) {
    return xalIfaceHdrLoop(s, e, n, depth, bdepth, 2n, mayIf, xalXifPushTok(acc, stringDowncase(al_sub(s, i, e))));
  } else if ((mode === 3n)) {
    return xalIfaceHdrLoop(s, e, n, depth, 1n, 0n, true, xalXifPushTok(acc, stringDowncase(al_sub(s, i, e))));
  } else if ((mode === 4n)) {
    return xalIfaceHdrLoop(s, e, n, depth, bdepth, 5n, mayIf, xalXifPushTok(acc, stringDowncase(al_sub(s, i, e))));
  } else if ((mode === 5n)) {
    const tok = stringDowncase(al_sub(s, i, e));
    if (al_equal(tok, "nil")) {
      return xalIfaceHdrLoop(s, e, n, depth, bdepth, 7n, mayIf, xalXifPushTok(acc, "nil"));
    } else {
      return [null, true];
    }
  } else if ((mode === 6n)) {
    const ptok = stringDowncase(al_sub(s, i, e));
    return xalIfaceHdrLoop(s, e, n, depth, bdepth, 6n, (al_truthy(mayIf) ? mayIf : (al_bool((c === 33n)) || al_equal(ptok, "&rest"))), xalXifPushTok(acc, ptok));
  } else if ((mode === 7n)) {
    if (((al_wrap((e - i)) === 2n) && (c === 45n) && (al_at(s, al_wrap((i + 1n))) === 62n))) {
      return xalIfaceHdrLoop(s, e, n, depth, bdepth, 8n, true, xalXifPushTok(acc, "->"));
    } else if (((c === 33n) && (al_wrap((e - i)) >= 2n))) {
      return xalIfaceHdrLoop(s, e, n, depth, bdepth, 0n, true, xalXifPushTok(acc, ("!cap:" + stringDowncase(al_sub(s, i, e)))));
    } else {
      return xalIfaceHdrLoop(s, e, n, depth, bdepth, 0n, mayIf, acc);
    }
  } else if ((mode === 8n)) {
    return xalIfaceHdrLoop(s, e, n, depth, bdepth, 10n, true, xalXifPushTok(acc, stringDowncase(al_sub(s, i, e))));
  } else if ((mode === 9n)) {
    return xalIfaceHdrLoop(s, e, n, depth, bdepth, 9n, true, xalXifPushTok(acc, stringDowncase(al_sub(s, i, e))));
  } else if ((mode === 10n)) {
    if (((c === 33n) && (al_wrap((e - i)) >= 2n))) {
      return xalIfaceHdrLoop(s, e, n, depth, bdepth, 0n, true, xalXifPushTok(acc, ("!cap:" + stringDowncase(al_sub(s, i, e)))));
    } else {
      return xalIfaceHdrLoop(s, e, n, depth, bdepth, 0n, mayIf, acc);
    }
  } else if ((mode === 11n)) {
    if (((c === 33n) && (al_wrap((e - i)) >= 2n))) {
      return xalIfaceHdrLoop(s, e, n, depth, bdepth, 13n, true, xalXifPushTok(xalXifPushTok(acc, "(!cap"), stringDowncase(al_sub(s, i, e))));
    } else {
      return xalIfaceHdrLoop(s, e, n, depth, bdepth, 0n, mayIf, acc);
    }
  } else if ((mode === 12n)) {
    return xalIfaceHdrLoop(s, e, n, depth, bdepth, 12n, true, xalXifPushTok(acc, stringDowncase(al_sub(s, i, e))));
  } else if ((mode === 13n)) {
    return xalIfaceHdrLoop(s, e, n, depth, bdepth, 13n, true, xalXifPushTok(acc, stringDowncase(al_sub(s, i, e))));
  } else {
    return xalIfaceHdrLoop(s, e, n, depth, bdepth, 0n, mayIf, acc);
  }
}

/**
 * Single-pass conservative scanner hashing only XIF-relevant forms (struct/defstruct/data/type/module/export/import + def/defun headers & caps),
 * skipping function bodies and comments while failing closed to full-h16 on defmacro, |...|, escapes, control bytes, or unusual syntax.
 * A bare `&rest` parameter marker counts as interface, even with no typed parameter and no return type: the
 * marker is what tells a dependent unit to pack its call sites, so a unit that gains or loses one must
 * produce a different header key instead of being written off as interface-free.
 * Modes: 0=skip body, 1=form head at bdepth+1, 2=record full decl form, 3=module name, 4=def header start, 5=def params start,
 * 6=def params body, 7=after def params (expect -> or !cap or skip), 8=return-type start, 9=return-type list body,
 * 10=after return-type (expect !cap or skip), 11=tentative cap list start, 12=generic def header body, 13=cap list body.
 */
function xalIfaceHdrLoop(s, i, n, depth, bdepth, mode, mayIf, acc) {
  if ((i >= n)) {
    if (((depth === 0n) && (bdepth === 0n))) {
      return [(al_truthy(mayIf) ? xalHash16(bytesConcat(reverse(acc))) : ""), mayIf];
    } else {
      return [null, true];
    }
  } else {
    const c = al_at(s, i);
    if (((c === 32n) || (c === 10n) || (c === 9n) || (c === 13n))) {
      return xalIfaceHdrLoop(s, bytesSkipWs(s, al_wrap((i + 1n))), n, depth, bdepth, mode, mayIf, acc);
    } else if ((c < 32n)) {
      return [null, true];
    } else if ((c === 59n)) {
      const nl = bytesFindByte(s, al_wrap((i + 1n)), 10n);
      return xalIfaceHdrLoop(s, ((nl < 0n) ? n : al_wrap((nl + 1n))), n, depth, bdepth, mode, mayIf, acc);
    } else if (((c === 124n) || (c === 92n))) {
      return [null, true];
    } else if ((c === 34n)) {
      const ni = xalMacSkipStr(s, al_wrap((i + 1n)), n);
      if ((depth === bdepth)) {
        return [null, true];
      } else if (((mode === 1n) ||
        (mode === 3n) ||
        (mode === 4n) ||
        (mode === 5n) ||
        (mode === 12n) ||
        (mode === 13n))) {
        return [null, true];
      } else if (((mode === 2n) || (mode === 6n) || (mode === 9n))) {
        return xalIfaceHdrLoop(s, ni, n, depth, bdepth, mode, mayIf, xalXifPushTok(acc, al_sub(s, i, ni)));
      } else if ((mode === 8n)) {
        return xalIfaceHdrLoop(s, ni, n, depth, bdepth, 10n, true, xalXifPushTok(acc, al_sub(s, i, ni)));
      } else {
        return xalIfaceHdrLoop(s, ni, n, depth, bdepth, 0n, mayIf, acc);
      }
    } else if (((c === 39n) || (c === 96n) || (c === 44n))) {
      if ((depth === bdepth)) {
        return [null, true];
      } else if (((mode === 1n) ||
        (mode === 3n) ||
        (mode === 4n) ||
        (mode === 5n) ||
        (mode === 8n) ||
        (mode === 12n) ||
        (mode === 13n))) {
        return [null, true];
      } else if (((mode === 2n) || (mode === 6n) || (mode === 9n))) {
        const ni = (
          ((c === 44n) && (al_wrap((i + 1n)) < n) && (al_at(s, al_wrap((i + 1n))) === 64n))
            ? al_wrap((i + 2n))
            : al_wrap((i + 1n))
        );
        return xalIfaceHdrLoop(s, ni, n, depth, bdepth, mode, mayIf, xalXifPushTok(acc, al_sub(s, i, ni)));
      } else {
        return xalIfaceHdrLoop(s, al_wrap((i + 1n)), n, depth, bdepth, 0n, mayIf, acc);
      }
    } else if (((c === 35n) && (al_wrap((i + 1n)) < n) && (al_at(s, al_wrap((i + 1n))) === 40n))) {
      if (((depth === bdepth) ||
        (mode === 1n) ||
        (mode === 2n) ||
        (mode === 3n) ||
        (mode === 4n) ||
        (mode === 5n) ||
        (mode === 6n) ||
        (mode === 8n) ||
        (mode === 9n) ||
        (mode === 12n) ||
        (mode === 13n))) {
        return [null, true];
      } else {
        return xalIfaceHdrLoop(s, al_wrap((i + 1n)), n, depth, bdepth, 0n, mayIf, acc);
      }
    } else if ((c === 40n)) {
      return xalIfaceHdrOpen(s, i, n, depth, bdepth, mode, mayIf, acc);
    } else if ((c === 41n)) {
      return xalIfaceHdrClose(s, i, n, depth, bdepth, mode, mayIf, acc);
    } else {
      return xalIfaceHdrAtom(s, i, n, depth, bdepth, mode, mayIf, acc, c);
    }
  }
}

/** Compute a conservative XIF1 header cache key (falling back to full-h16 on defmacro/escapes) plus may-have-iface flag. */
function xalIfaceHeaderKey(src, fullH16) {
  if ((src === null)) {
    return [fullH16, true];
  } else {
    const n = al_len(src);
    const [hdrH16, mayIf] = xalIfaceHdrLoop(src, xalSkipShebang(src, n), n, 0n, 0n, 0n, null, null);
    if ((!al_truthy(mayIf))) {
      return ["", null];
    } else if ((hdrH16 === null)) {
      return [fullH16, true];
    } else {
      return [hdrH16, true];
    }
  }
}

/** Probe HMAC-authenticated .xif interface files (using header-key to skip body-only edits and keeping hit bytes) and enqueue 'iface' jobs for misses. */
/** @caps (!fs-ro !try) */
function xalXifCollectLoopWith(origPaths, paths, hashes, sizes, idx, compKey, cacheDir, compilerBin, secret, srcMap, jobsRev, outRev) {
  if ((paths === null)) {
    return [reverse(jobsRev), reverse(outRev)];
  } else {
    const p = head(paths);
    const h16 = head(hashes);
    const cachedSrc = (al_truthy(srcMap) ? (srcMap.get(idx) ?? null) : null);
    const src = (al_truthy(cachedSrc) ? cachedSrc : xalReadMatchingSource(p, h16));
    const [xifKey, mayIf] = xalIfaceHeaderKey(src, h16);
    if (((!(src === null)) && (!al_truthy(mayIf)))) {
      return xalXifCollectLoopWith(tail(origPaths), tail(paths), tail(hashes), tail(sizes), al_wrap((idx + 1n)), compKey, cacheDir, compilerBin, secret, srcMap, jobsRev, cons(null, outRev));
    } else {
      const xp = xalXifPath(cacheDir, compKey, xifKey);
      const txt = xalReadAuthentic(secret, xp);
      if (al_truthy(txt)) {
        return xalXifCollectLoopWith(tail(origPaths), tail(paths), tail(hashes), tail(sizes), al_wrap((idx + 1n)), compKey, cacheDir, compilerBin, secret, srcMap, jobsRev, cons(cons(sym("hit"), txt), outRev));
      } else {
        const job = [sym("iface"), compilerBin, p, null, [cacheDir, idx, h16, head(origPaths)], xp, head(sizes), secret];
        return xalXifCollectLoopWith(tail(origPaths), tail(paths), tail(hashes), tail(sizes), al_wrap((idx + 1n)), compKey, cacheDir, compilerBin, secret, srcMap, cons(job, jobsRev), cons(cons(sym("miss"), xp), outRev));
      }
    }
  }
}

/** Authenticate and parse every unit's .xif interface file (reusing already-authenticated hit bytes) into an index->interface map. */
/** @caps (!fs-ro !try) */
function xalXifLoadAll(xps, secret, idx, acc) {
  if ((xps === null)) {
    return [acc, null];
  } else {
    const xp = head(xps);
    if ((xp === null)) {
      return xalXifLoadAll(tail(xps), secret, al_wrap((idx + 1n)), mapPut(acc, idx, [null, null, null]));
    } else if ((pairp(xp) && al_eq(head(xp), sym("hit")))) {
      const [rec, perr] = xalXifParse(tail(xp));
      if (al_truthy(perr)) {
        return [null, (perr + ": cached interface")];
      } else {
        return xalXifLoadAll(tail(xps), secret, al_wrap((idx + 1n)), mapPut(acc, idx, rec));
      }
    } else {
      const path = (pairp(xp) ? tail(xp) : xp);
      const txt = xalReadAuthentic(secret, path);
      if ((txt === null)) {
        return [null, ("Cannot read module interface: " + path)];
      } else {
        const [rec, perr] = xalXifParse(txt);
        if (al_truthy(perr)) {
          return [null, (perr + ": " + path)];
        } else {
          return xalXifLoadAll(tail(xps), secret, al_wrap((idx + 1n)), mapPut(acc, idx, rec));
        }
      }
    }
  }
}

/** Test whether `s` occurs in a list of strings (used to skip a generic struct/data's own type parameters). */
/** @param {string} s @returns {boolean} */
function xalXifStrInList(s, xs) {
  if ((!pairp(xs))) {
    return null;
  } else if ((stringp(head(xs)) && al_equal(s, head(xs)))) {
    return true;
  } else {
    return xalXifStrInList(s, tail(xs));
  }
}

/** Test whether trigger owner list `idxs` includes any sibling unit index other than `self`. */
/** @param {XalIntlist} idxs @param {bigint} self @returns {boolean} */
function xalXifHasSibIdx(idxs, self) {
  if ((idxs === null)) {
    return null;
  } else if ((!(head(idxs) === self))) {
    return true;
  } else {
    return xalXifHasSibIdx(tail(idxs), self);
  }
}

/** Test whether any non-type-parameter symbol in `syms` triggers a sibling unit's metas in `tmap`. */
/** @param {XalStrlist} syms @param {bigint} self @param {ReadonlyMap<string, XalIntlist>} tmap @returns {boolean} */
function xalXifSymsHitSib(syms, tparams, self, tmap) {
  if ((syms === null)) {
    return null;
  } else {
    const tok = head(syms);
    if (((!(al_truthy(xalXifStrInList(tok, tparams)))) &&
      al_truthy(xalXifHasSibIdx(xalXifTrigIdxs(tok, tmap), self)))) {
      return true;
    } else {
      return xalXifSymsHitSib(tail(syms), tparams, self, tmap);
    }
  }
}

/** Find the byte index of the last `/` in `s` (or -1 when absent) to derive generated constructor names. */
/** @param {string} s @param {bigint} i @param {bigint} n @param {bigint} last @returns {bigint} */
function xalXifLastSlash(s, i, n, last) {
  if ((i >= n)) {
    return last;
  } else {
    return xalXifLastSlash(s, al_wrap((i + 1n)), n, ((al_at(s, i) === 47n) ? i : last));
  }
}

/** Derive the generated constructor name (`make-<s>` or `<mod>/make-<s>`) for struct name `nstr`. */
/** @param {string} nstr @returns {string} */
function xalXifStructCtorName(nstr) {
  const sl = xalXifLastSlash(nstr, 0n, al_len(nstr), -1n);
  if ((sl < 0n)) {
    return ("make-" + nstr);
  } else {
    return (al_sub(nstr, 0n, al_wrap((sl + 1n))) + "make-" + al_sub(nstr, al_wrap((sl + 1n)), al_len(nstr)));
  }
}

/** Find the 2-arity constructor stub text for `ctor` in a unit's parsed XIF1 `S` records, or nil. */
/** @param {XalVeclist} sigs @param {string} ctor */
function xalXifFindCtor2Stub(sigs, ctor) {
  if ((sigs === null)) {
    return null;
  } else {
    const sg = head(sigs);
    if ((al_equal(al_at(sg, 0n), ctor) && (al_at(sg, 1n) === 2n))) {
      return al_at(sg, 2n);
    } else {
      return xalXifFindCtor2Stub(tail(sigs), ctor);
    }
  }
}

/**
 * Detect a 1-field struct `(struct S (x T))` that phase 1 misparsed as 2 untyped fields because `T` is a sibling type:
 * its generated 2-arg constructor stub `(def make-s (x t) ...)` carries the candidate type name `t` as its 2nd param.
 */
/** @param {string} nstr @param {XalVeclist} sigs @param {bigint} self @param {ReadonlyMap<string, XalIntlist>} tmap @returns {boolean} */
function xalXifOneFieldHitSib(nstr, sigs, tparams, self, tmap) {
  const stub = xalXifFindCtor2Stub(sigs, xalXifStructCtorName(nstr));
  if ((stub === null)) {
    return null;
  } else {
    const r = tryParseLisp(stub);
    if ((!(al_eq(al_at(r, 0n), sym("ok"))))) {
      return null;
    } else {
      const fs = al_at(r, 1n);
      const f = (pairp(fs) ? head(fs) : null);
      const ps = ((pairp(f) && pairp(tail(f)) && pairp(tail(tail(f)))) ? nth(2n, f) : null);
      const p2 = ((pairp(ps) && pairp(tail(ps))) ? head(tail(ps)) : null);
      if ((symbolp(p2) && (!(p2 === null)))) {
        const tok = stringDowncase(al_str(p2));
        return (
          (!(al_truthy(xalXifStrInList(tok, tparams))))
            ? xalXifHasSibIdx(xalXifTrigIdxs(tok, tmap), self)
            : null
        );
      } else {
        return null;
      }
    }
  }
}

/** Test whether one `__xa_struct_meta` or `__xa_data_meta` string references any sibling meta trigger in `tmap`. */
/** @param {string} m @param {XalVeclist} sigs @param {bigint} self @param {ReadonlyMap<string, XalIntlist>} tmap @returns {boolean} */
function xalXifSdMetaNeedsP(m, sigs, self, tmap) {
  if (al_truthy(stringEqAt(m, 0n, "(__xa_struct_meta"))) {
    const r = tryParseLisp(m);
    if ((!(al_eq(al_at(r, 0n), sym("ok"))))) {
      return true;
    } else {
      const fs = al_at(r, 1n);
      const f = (pairp(fs) ? head(fs) : null);
      const nstr = ((pairp(f) && pairp(tail(f)) && stringp(nth(1n, f))) ? nth(1n, f) : "");
      const nf = ((pairp(f) && pairp(tail(tail(f))) && numberp(nth(2n, f))) ? nth(2n, f) : 0n);
      const ftypes = ((pairp(f) && pairp(tail(tail(tail(f))))) ? nth(3n, f) : null);
      const rawftypes = ((pairp(f) && pairp(tail(tail(tail(tail(tail(f))))))) ? nth(5n, f) : null);
      const tparams = ((pairp(f) && pairp(tail(tail(tail(tail(tail(tail(f)))))))) ? nth(6n, f) : null);
      if (al_truthy(xalXifSymsHitSib(xalXifSymsLoop([rawftypes], null), tparams, self, tmap))) {
        return true;
      } else {
        return (
          (nf === 2n)
            ? (
              al_equal(ftypes, [0n, 0n])
                ? (al_equal(rawftypes, [0n, 0n]) ? xalXifOneFieldHitSib(nstr, sigs, tparams, self, tmap) : null)
                : null
            )
            : null
        );
      }
    }
  } else if (al_truthy(stringEqAt(m, 0n, "(__xa_data_meta"))) {
    const r = tryParseLisp(m);
    if ((!(al_eq(al_at(r, 0n), sym("ok"))))) {
      return true;
    } else {
      const fs = al_at(r, 1n);
      const f = (pairp(fs) ? head(fs) : null);
      const tparams = ((pairp(f) && pairp(tail(tail(tail(tail(tail(f))))))) ? nth(5n, f) : null);
      const rawvars = ((pairp(f) && pairp(tail(tail(tail(tail(tail(tail(f)))))))) ? nth(6n, f) : null);
      return xalXifSymsHitSib(xalXifSymsLoop([rawvars], null), tparams, self, tmap);
    }
  } else {
    return null;
  }
}

/** Scan a unit's phase-1 metas to decide whether any own struct/data meta depends on a sibling meta trigger. */
/** @param {XalStrlist} metas @param {XalVeclist} sigs @param {bigint} self @param {ReadonlyMap<string, XalIntlist>} tmap @returns {boolean} */
function xalXifSdNeedsRefineLoop(metas, sigs, self, tmap) {
  if ((metas === null)) {
    return null;
  } else if (al_truthy(xalXifSdMetaNeedsP(head(metas), sigs, self, tmap))) {
    return true;
  } else {
    return xalXifSdNeedsRefineLoop(tail(metas), sigs, self, tmap);
  }
}

/** Gate interface phase 2: true only when unit `self` defines a struct/data whose field types mention a sibling trigger. */
/** @param {bigint} self @param {readonly unknown[]} rec @param {readonly unknown[]} ictx @returns {boolean} */
function xalXifSdNeedsRefineP(self, rec, ictx) {
  return xalXifSdNeedsRefineLoop(al_at(rec, 1n), al_at(rec, 2n), self, al_at(ictx, 1n));
}

/** Polynomial ADT name hash mod 100000 seeded with 7, mirroring the compiler's xa-data-str-hash over the name bytes. */
/** @param {string} s @param {bigint} i @param {bigint} n @param {bigint} acc @returns {bigint} */
function xalDbaseHash(s, i, n, acc) {
  if ((i >= n)) {
    return acc;
  } else {
    return xalDbaseHash(s, al_wrap((i + 1n)), n, al_mod(al_wrap((al_wrap((acc * 31n)) + al_at(s, i))), 100000n));
  }
}

/** First free 64-tag slot base at or after hash slot `h` (wrapping), mirroring xa-data-alloc-base-loop; -1 if exhausted. */
/** @param {bigint} h @param {bigint} cnt @param {XalIdxset} taken @returns {bigint} */
function xalDbaseAlloc(h, cnt, taken) {
  if ((cnt >= 100000n)) {
    return -1n;
  } else {
    const base = al_wrap((1000n + al_wrap((h * 64n))));
    if (taken.has(base)) {
      return xalDbaseAlloc(al_mod(al_wrap((h + 1n)), 100000n), al_wrap((cnt + 1n)), taken);
    } else {
      return base;
    }
  }
}

/** (name . base) of an XIF1 `__xa_data_meta` or private `__xa_data_base` metadata text, or nil for any other meta. */
/** @param {string} m */
function xalDbaseMetaNb(m) {
  if ((!(al_truthy(stringEqAt(m, 0n, "(__xa_data_meta")) ||
    al_truthy(stringEqAt(m, 0n, "(__xa_data_base"))))) {
    return null;
  } else {
    const r = tryParseLisp(m);
    if ((!(al_eq(al_at(r, 0n), sym("ok"))))) {
      return null;
    } else {
      const fs = al_at(r, 1n);
      const f = (pairp(fs) ? head(fs) : null);
      if ((pairp(f) &&
        pairp(tail(f)) &&
        pairp(tail(tail(f))) &&
        stringp(nth(1n, f)) &&
        numberp(nth(2n, f)))) {
        return cons(nth(1n, f), nth(2n, f));
      } else {
        return null;
      }
    }
  }
}

/**
 * Allocate one unit's data metas (declaration order) against the bases already taken; returns
 * (vec taken pin-items-rev mismatch) where mismatch is true when any allocated base differs from the interface's.
 */
/** @param {XalStrlist} metas @param {XalIdxset} taken @param {XalStrlist} items @param {boolean} mismatch @returns {readonly unknown[]} */
function xalDbaseUnit(metas, taken, items, mismatch) {
  if ((metas === null)) {
    return [taken, items, mismatch];
  } else {
    const nb = xalDbaseMetaNb(head(metas));
    if ((nb === null)) {
      return xalDbaseUnit(tail(metas), taken, items, mismatch);
    } else {
      const nm = stringDowncase(head(nb));
      const cb = xalDbaseAlloc(xalDbaseHash(nm, 0n, al_len(nm), 7n), 0n, taken);
      return xalDbaseUnit(tail(metas), mapPut(taken, cb, true), cons(("(xif-meta (__xa_data_base " + formatSexp(nm) + " " + al_str(cb) + "))"), items), (al_truthy(mismatch) ? mismatch : al_bool((!(al_equal(cb, tail(nb)))))));
    }
  }
}

/**
 * Replay the whole-program tag-base allocation over units 0..n-1 in manifest order; a unit whose isolated interface
 * bases differ gets pins for ALL its data types.
 */
/** @param {bigint} i @param {bigint} n @param {XalIdxvecmap} imap @param {XalIdxset} taken @param {XalIdxstrmap} pins @returns {XalIdxstrmap} */
function xalDbasePinsLoop(i, n, imap, taken, pins) {
  if ((i >= n)) {
    return pins;
  } else {
    const rec = (imap.get(i) ?? null);
    const r = xalDbaseUnit(((rec === null) ? null : al_at(rec, 1n)), taken, null, null);
    return xalDbasePinsLoop(al_wrap((i + 1n)), n, imap, al_at(r, 0n), (al_truthy(al_at(r, 2n)) ? mapPut(pins, i, stringJoin(reverse(al_at(r, 1n)), " ")) : pins));
  }
}

/**
 * Unit index -> space-joined `(xif-meta (__xa_data_base ...))` pin items for every unit whose phase-1 interface bases
 * are not the whole-program ones (empty map in the common no-collision case).
 */
/** @param {XalIdxvecmap} imap @param {bigint} n @returns {XalIdxstrmap} */
function xalDbasePins(imap, n) {
  return xalDbasePinsLoop(0n, n, imap, new Map(), new Map());
}

/** Splice pin items into a "(item ...)\n" interface item list (creating the list when it is empty). */
/** @param {string} txt @param {string} pin @returns {string} */
function xalXifItemsWithPins(txt, pin) {
  if ((al_len(pin) === 0n)) {
    return txt;
  } else if ((al_len(txt) === 0n)) {
    return ("(" + pin + ")\n");
  } else {
    return (al_sub(txt, 0n, al_wrap((al_len(txt) - 2n))) + " " + pin + ")\n");
  }
}

/** Interface context extended with the unit index -> pin items map (slot 5) for object compiles. */
/** @param {readonly unknown[]} ictx @param {XalIdxstrmap} pins @returns {readonly unknown[]} */
function xalXifWithPins(ictx, pins) {
  return [
    al_at(ictx, 0n),
    al_at(ictx, 1n),
    al_at(ictx, 2n),
    al_at(ictx, 3n),
    al_at(ictx, 4n),
    pins,
    al_vec_get_or(ictx, 6n, null)
  ];
}

/** Pin items of unit `idx` from an interface context ("" when the context carries none). */
/** @param {readonly unknown[]} ictx @param {bigint} idx @returns {string} */
function xalXifPinFor(ictx, idx) {
  const pm = al_vec_get_or(ictx, 5n, null);
  if ((pm === null)) {
    return "";
  } else {
    return al_map_get_or(pm, idx, "");
  }
}

/**
 * Plan one interface re-derivation round. Mode 'pin re-derives every pinned unit from its pins alone (its isolated
 * phase-1 interface with whole-program ADT tag bases, never sibling metas); mode 'rest re-derives every unit whose
 * struct/data metas reference a sibling trigger or that imports sibling modules and publishes an interface, skipping
 * units whose effective item string is unchanged from `prev-items`. Returns (values jobs plan next-prev-items).
 */
/** @caps (!fs-ro !try) */
function xalXifRefinePlan(idx, mode, pins, imap, ictx, sums, origPaths, paths, hashes, sizes, compKey, cacheDir, compilerBin, secret, srcMap, prevItems, jobs, plan) {
  if ((paths === null)) {
    return [reverse(jobs), reverse(plan), prevItems];
  } else {
    const rec = (imap.get(idx) ?? null);
    const sum_2 = head(sums);
    const pin = al_map_get_or(pins, idx, "");
    const hasIface = (
      al_truthy(rec)
        ? (al_bool((!(al_at(rec, 1n) === null))) || al_bool((!(al_at(rec, 2n) === null))))
        : null
    );
    const needsSib = (
      (!(al_eq(mode, sym("pin"))))
        ? (
          al_truthy(rec)
            ? al_or(
              xalXifSdNeedsRefineP(idx, rec, ictx),
              () => al_or(
                xalT21aNeedsRefineP(idx, rec, ictx),
                () => al_or(
                  (al_truthy(hasIface) ? al_bool((al_len(al_at(sum_2, 6n)) > 0n)) : null),
                  () => xalXifTgenRetryP(al_at(rec, 1n))
                )
              )
            )
            : null
        )
        : null
    );
    const sib = (
      al_truthy(needsSib)
        ? xalXifMetaTextRefine(idx, al_at(sum_2, 5n), al_at(sum_2, 10n), al_at(sum_2, 6n), ictx)
        : ""
    );
    const items = (al_eq(mode, sym("pin")) ? xalXifItemsWithPins("", pin) : ((al_len(sib) === 0n) ? "" : xalXifItemsWithPins(sib, pin)));
    const unchanged = (
      al_bool((!(al_eq(mode, sym("pin"))))) &&
      (al_bool((al_len(items) > 0n)) && al_equal(al_map_get_or(prevItems, idx, ""), items))
    );
    if (((al_len(items) === 0n) || al_truthy(unchanged))) {
      return xalXifRefinePlan(al_wrap((idx + 1n)), mode, pins, imap, ictx, tail(sums), tail(origPaths), tail(paths), tail(hashes), tail(sizes), compKey, cacheDir, compilerBin, secret, srcMap, prevItems, jobs, plan);
    } else {
      const p = head(paths);
      const h16 = head(hashes);
      const cachedSrc = (al_truthy(srcMap) ? (srcMap.get(idx) ?? null) : null);
      const src = (al_truthy(cachedSrc) ? cachedSrc : xalReadMatchingSource(p, h16));
      const nprev = (al_eq(mode, sym("pin")) ? prevItems : mapPut(prevItems, idx, items));
      const [hkey, _may] = xalIfaceHeaderKey(src, h16);
      const xp = xalXifPath(cacheDir, compKey, xalHash16Multi(["xifr3", hkey, items]));
      const txt = xalReadAuthentic(secret, xp);
      if (al_truthy(txt)) {
        return xalXifRefinePlan(al_wrap((idx + 1n)), mode, pins, imap, ictx, tail(sums), tail(origPaths), tail(paths), tail(hashes), tail(sizes), compKey, cacheDir, compilerBin, secret, srcMap, nprev, jobs, cons(cons(idx, cons(sym("hit"), txt)), plan));
      } else {
        return xalXifRefinePlan(al_wrap((idx + 1n)), mode, pins, imap, ictx, tail(sums), tail(origPaths), tail(paths), tail(hashes), tail(sizes), compKey, cacheDir, compilerBin, secret, srcMap, nprev, cons(
          [
            sym("iface"),
            compilerBin,
            p,
            items,
            [cacheDir, idx, h16, head(origPaths)],
            xp,
            head(sizes),
            secret
          ],
          jobs
        ), cons(cons(idx, cons(sym("miss"), xp)), plan));
      }
    }
  }
}

/**
 * Whether a unit's interface carries the Wave-T14 `(__xa_tgen_retry)` marker: its templates could not expand without
 * sibling metas, so its interface is re-derived with them like any other sibling-dependent unit.
 */
/** @param {XalStrlist} metas @returns {boolean} */
function xalXifTgenRetryP(metas) {
  if ((metas === null)) {
    return null;
  } else if (al_truthy(stringEqAt(head(metas), 0n, "(__xa_tgen_retry"))) {
    return true;
  } else {
    return xalXifTgenRetryP(tail(metas));
  }
}

/**
 * Parse every planned refined interface (authenticating misses just written) into the index->interface map,
 * tracking whether any unit's parsed interface changed.
 */
/** @caps (!fs-ro !try) */
function xalXifRefineLoad(plan, imap, secret, changed) {
  if ((plan === null)) {
    return [imap, null, changed];
  } else {
    const idx = head(head(plan));
    const ent = tail(head(plan));
    const txt = (al_eq(head(ent), sym("hit")) ? tail(ent) : xalReadAuthentic(secret, tail(ent)));
    if ((txt === null)) {
      return [null, ("Cannot read refined module interface: " + tail(ent)), null];
    } else {
      const [rec, perr] = xalXifParse(txt);
      if (al_truthy(perr)) {
        return [null, (perr + ": refined interface"), null];
      } else {
        const old = (imap.get(idx) ?? null);
        return xalXifRefineLoad(tail(plan), mapPut(imap, idx, rec), secret, (al_truthy(changed) ? changed : al_bool((!(al_equal(old, rec))))));
      }
    }
  }
}

/** Run one planned interface re-derivation round (`mode` 'pin or 'rest) and load its interfaces into `imap`. */
/** @caps (!io !fs !exec !actors !try) */
function xalXifRefineRound(mode, pins, imap, ictx, sums, origPaths, paths, hashes, sizes, compKey, cacheDir, compilerBin, secret, srcMap, prevItems, nw) {
  const [jobs, plan, nprev] = xalXifRefinePlan(0n, mode, pins, imap, ictx, sums, origPaths, paths, hashes, sizes, compKey, cacheDir, compilerBin, secret, srcMap, prevItems, null, null);
  if ((plan === null)) {
    return [imap, null, null, nprev];
  } else {
    const jerr = xalRunCompileJobs(jobs, nw);
    if (al_truthy(jerr)) {
      return [null, jerr, null, nprev];
    } else {
      const [imap2, lerr, changed] = xalXifRefineLoad(plan, imap, secret, null);
      return [imap2, lerr, changed, nprev];
    }
  }
}

/** Fixed-point sibling-interface refinement loop converging multi-hop cross-unit imports and alias chains; fails closed if max-rounds is reached while still changing. */
/** @caps (!io !fs !exec !actors !try) */
function xalXifRefineFp(round, maxRounds, pins, imap, ictx, sums, origPaths, paths, hashes, sizes, compKey, cacheDir, compilerBin, secret, srcMap, prevItems, nw) {
  if ((round >= maxRounds)) {
    return [null, ("Link error: XIF1 interface refinement did not converge within " + al_str(maxRounds) + " rounds")];
  } else {
    const [imap1, err, changed, nprev] = xalXifRefineRound(sym("rest"), pins, imap, ictx, sums, origPaths, paths, hashes, sizes, compKey, cacheDir, compilerBin, secret, srcMap, prevItems, nw);
    if (al_truthy(err)) {
      return [null, err];
    } else if ((!al_truthy(changed))) {
      return [imap1, null];
    } else {
      return xalXifRefineFp(al_wrap((round + 1n)), maxRounds, pins, imap1, xalXifContext(imap1, xalListLen(paths), new Map()), sums, origPaths, paths, hashes, sizes, compKey, cacheDir, compilerBin, secret, srcMap, nprev, nw);
    }
  }
}

/**
 * Interface phase 2 (N-01/N-02): a unit's isolated interface parses its struct/data fields and sibling imports without
 * sibling `type` aliases, struct names, or module interfaces, while its compile sees them; re-derive such interfaces to
 * a fixed point with exactly the sibling metas the unit's compile receives so dependents get the same raw-f64/raw-i64
 * layout, single-field arity, and qualified imported types. When some unit's isolated ADT tag bases are not the
 * whole-program ones, a pins-only round first gives every unit its whole-program bases, so refinement never collides.
 */
/** @caps (!io !fs !exec !actors !try) */
function xalXifRefine(imap, ictx, sums, origPaths, paths, hashes, sizes, compKey, cacheDir, compilerBin, secret, srcMap, nw) {
  const n = xalListLen(paths);
  const maxRounds = ((n < 8n) ? 12n : al_wrap((n + 4n)));
  const pins = xalDbasePins(imap, n);
  if ((al_len(pins) === 0n)) {
    return xalXifRefineFp(0n, maxRounds, pins, imap, ictx, sums, origPaths, paths, hashes, sizes, compKey, cacheDir, compilerBin, secret, srcMap, new Map(), nw);
  } else {
    const [imap1, perr, _ch, _np] = xalXifRefineRound(sym("pin"), pins, imap, ictx, sums, origPaths, paths, hashes, sizes, compKey, cacheDir, compilerBin, secret, srcMap, new Map(), nw);
    if (al_truthy(perr)) {
      return [null, perr];
    } else {
      return xalXifRefineFp(0n, maxRounds, pins, imap1, xalXifContext(imap1, n, new Map()), sums, origPaths, paths, hashes, sizes, compKey, cacheDir, compilerBin, secret, srcMap, new Map(), nw);
    }
  }
}

/**
 * A struct/data type name may be defined by exactly one module: two modules
 * defining the same name with different layouts would silently share the type
 * tag and confuse every cross-module accessor. Modules that only USE a type
 * carry no meta for it, so they are unaffected.
 * Unescape the first double-quoted string literal in an XIF1 'M' metadata S-expression.
 */
/** @param {string} m @param {bigint} i @param {bigint} n @param {bigint} start @param {XalStrlist} acc */
function xalXifMetaNameLoop(m, i, n, start, acc) {
  if ((i >= n)) {
    return null;
  } else if ((al_at(m, i) === 34n)) {
    return bytesConcat(reverse(cons(al_sub(m, start, i), acc)));
  } else if ((al_at(m, i) === 92n)) {
    if ((al_wrap((i + 1n)) >= n)) {
      return null;
    } else {
      const c = al_at(m, al_wrap((i + 1n)));
      const rep = ((c === 110n) ? "\n" : ((c === 116n) ? "\t" : ((c === 114n) ? "\r" : ((c === 34n) ? "\"" : ((c === 92n) ? "\\" : al_sub(m, al_wrap((i + 1n)), al_wrap((i + 2n))))))));
      return xalXifMetaNameLoop(m, al_wrap((i + 2n)), n, al_wrap((i + 2n)), cons(rep, cons(al_sub(m, start, i), acc)));
    }
  } else {
    return xalXifMetaNameLoop(m, al_wrap((i + 1n)), n, start, acc);
  }
}

/** Extract the double-quoted struct/data type name from an XIF1 'M' metadata S-expression. */
/** @param {string} m */
function xalXifMetaName(m) {
  const q1 = stringFind(m, "\"", 0n);
  if ((q1 >= 0n)) {
    return xalXifMetaNameLoop(m, al_wrap((q1 + 1n)), al_len(m), al_wrap((q1 + 1n)), null);
  } else {
    return null;
  }
}

/**
 * Duplicate-detection kind and display name of one XIF1 'M' metadata record: a module, a struct/data/trait type
 * name, or a (trait, type) impl pair, which two units must never both provide.
 */
/** @param {string} m */
function xalXifMetaDupKey(m) {
  if (al_truthy(xalT15MemberP(xalT15MetaHead(m), ["__xa_impl_meta2", "__xa_xif_feat"]))) {
    return null;
  } else if (al_equal(xalT15MetaHead(m), "__xa_newtype_meta")) {
    return xalT21aDupKey(m);
  } else if (al_truthy(xalXuHeadP(xalT15MetaHead(m)))) {
    return xalXuDupKey(m);
  } else {
    return xalXifMetaDupKey1(m);
  }
}

/** Duplicate key of a Wave-T11 record (`xal-xif-meta-dup-key`; a meta2 impl is covered by the overlap pass). */
/** @param {string} m */
function xalXifMetaDupKey1(m) {
  if (al_equal(xalT15MetaHead(m), "__xa_impl_meta")) {
    const r = tryParseLisp(m);
    if ((!(al_eq(al_at(r, 0n), sym("ok"))))) {
      return null;
    } else {
      const fs = al_at(r, 1n);
      if ((!pairp(fs))) {
        return null;
      } else {
        const f = head(fs);
        if ((pairp(f) && (xalListLen(f) >= 3n) && stringp(nth(1n, f)) && stringp(nth(2n, f)))) {
          return cons("impl", (nth(1n, f) + " for " + nth(2n, f)));
        } else {
          return null;
        }
      }
    }
  } else {
    const nm = xalXifMetaName(m);
    if ((nm === null)) {
      return null;
    } else if ((al_truthy(stringEqAt(m, 0n, "(__xa_tgen_meta")) ||
      al_truthy(stringEqAt(m, 0n, "(__xa_tgen_none")))) {
      return cons("tgen", nm);
    } else {
      return cons((al_truthy(stringEqAt(m, 0n, "(__xa_mod_meta")) ? "mod" : "typ"), nm);
    }
  }
}

/** Message prefix naming what a cross-unit metadata collision duplicates. */
/** @param {string} kind @returns {string} */
function xalXifDupKindMsg(kind) {
  if (al_equal(kind, "mod")) {
    return "Link error: duplicate module ";
  } else if (al_equal(kind, "impl")) {
    return "Link error: duplicate impl of trait ";
  } else if (al_equal(kind, "tgen")) {
    return "Link error: duplicate constrained generic template ";
  } else if (al_equal(kind, "pimpl")) {
    return "Link error: duplicate parameterized impl template transport of trait ";
  } else if (al_equal(kind, "tdef")) {
    return "Link error: duplicate default method template of trait ";
  } else {
    return "Link error: duplicate struct/data type ";
  }
}

/**
 * Check one unit's module, struct/data/trait type, and impl metadata entries against previously seen owners to
 * reject cross-file module, type, or (trait, type) impl collisions.
 */
/** @param {XalStrlist} ms @param {bigint} idx @param {XalStrlist} paths @param {ReadonlyMap<string, unknown>} seen @returns {[unknown, ReadonlyMap<string, unknown>]} */
function xalXifDupMetas(ms, idx, paths, seen) {
  if ((ms === null)) {
    return cons(null, seen);
  } else {
    const m = head(ms);
    const kn = xalXifMetaDupKey(m);
    if ((kn === null)) {
      return xalXifDupMetas(tail(ms), idx, paths, seen);
    } else {
      const r = xalT21aDupStep(m, kn, idx, paths, seen);
      if (al_truthy(head(r))) {
        return r;
      } else {
        return xalXifDupMetas(tail(ms), idx, paths, tail(r));
      }
    }
  }
}

/** `((method . trait) ...)` of every method the `__xa_trait_meta` records of one unit declare. */
/** @param {XalStrlist} ms @param {readonly unknown[]} acc @returns {readonly unknown[]} */
function xalXifTraitMethodsOf(ms, acc) {
  if ((ms === null)) {
    return acc;
  } else {
    const m = head(ms);
    const h = xalT15MetaHead(m);
    const r = (al_truthy(xalT15MemberP(h, ["__xa_trait_meta", "__xa_trait_meta2"])) ? tryParseLisp(m) : null);
    const f = (
      ((!(r === null)) && al_eq(al_at(r, 0n), sym("ok")) && pairp(al_at(r, 1n)))
        ? head(al_at(r, 1n))
        : null
    );
    return xalXifTraitMethodsOf(tail(ms), (al_equal(h, "__xa_trait_meta2") ? xalT15Trait2Members(f, acc) : ((pairp(f) && (xalListLen(f) === 5n) && stringp(nth(1n, f))) ? xalXifTraitMethNames(nth(4n, f), nth(1n, f), acc) : acc)));
  }
}

/** Pairs each method name of one trait record's method list with the trait name. */
/** @param {string} tname @param {readonly unknown[]} acc @returns {readonly unknown[]} */
function xalXifTraitMethNames(ms, tname, acc) {
  if ((!pairp(ms))) {
    return acc;
  } else {
    return xalXifTraitMethNames(tail(ms), tname, ((pairp(head(ms)) && stringp(head(head(ms)))) ? cons(cons(head(head(ms)), tname), acc) : acc));
  }
}

/**
 * Names of a unit's packed public top-level definitions (an XSG8 summary's u32-length-prefixed name and u32 arity
 * pairs), untyped functions included.
 */
/** @param {string} tbin @param {bigint} pos @param {bigint} n @param {XalStrlist} acc @returns {XalStrlist} */
function xalTopOrdNames(tbin, pos, n, acc) {
  if ((pos >= n)) {
    return acc;
  } else {
    const [nm, p1] = xalReadStrAt(tbin, pos);
    return xalTopOrdNames(tbin, al_wrap((p1 + 4n)), n, cons(nm, acc));
  }
}

/** Records unit `idx` as an owner of every name in `names`. */
/** @param {XalStrlist} names @param {bigint} idx @param {ReadonlyMap<string, XalIntlist>} owners @returns {ReadonlyMap<string, XalIntlist>} */
function xalXifAddOwners(names, idx, owners) {
  if ((names === null)) {
    return owners;
  } else {
    return xalXifAddOwners(tail(names), idx, mapPut(owners, head(names), cons(idx, al_map_get_or(owners, head(names), null))));
  }
}

/**
 * Names of the XIF1 `S` signatures of one unit: its typed functions and the generated struct / ADT helpers
 * (`make-foo`, `foo-p`, `foo-x`, `foo-with-x`, constructors and accessors).
 */
/** @param {XalVeclist} sigs @param {XalStrlist} acc @returns {XalStrlist} */
function xalXifSigNames(sigs, acc) {
  if ((sigs === null)) {
    return acc;
  } else {
    return xalXifSigNames(tail(sigs), cons(al_at(head(sigs), 0n), acc));
  }
}

/**
 * Owner map of every name some unit defines for its siblings: XIF1 `S` signatures and, from the XSG8 summaries,
 * every public top-level definition.
 */
/** @param {bigint} i @param {bigint} n @param {XalIdxvecmap} imap @param {XalVeclist} sums @param {ReadonlyMap<string, XalIntlist>} owners */
function xalXifOwnerMap(i, n, imap, sums, owners) {
  if ((i >= n)) {
    return owners;
  } else {
    const o1 = xalXifAddOwners(xalXifSigNames(al_at((imap.get(i) ?? null), 2n), null), i, owners);
    const tbin = (pairp(sums) ? al_at(head(sums), 4n) : "");
    const o2 = (
      (al_len(tbin) === 0n)
        ? o1
        : xalXifAddOwners(xalTopOrdNames(tbin, 0n, al_len(tbin), null), i, o1)
    );
    return xalXifOwnerMap(al_wrap((i + 1n)), n, imap, (pairp(sums) ? tail(sums) : null), o2);
  }
}

/** First owner of `nm` other than unit `self`, or -1. */
/** @param {XalIntlist} ixs @param {bigint} self @returns {bigint} */
function xalXifOtherOwner(ixs, self) {
  if ((ixs === null)) {
    return -1n;
  } else if ((!(head(ixs) === self))) {
    return head(ixs);
  } else {
    return xalXifOtherOwner(tail(ixs), self);
  }
}

/**
 * Checks the trait methods of unit `i` against every definition of the other units, every user macro (macros
 * expand across all units through the shared macro prelude and per-unit wave expansion), every unqualified
 * top-level import (`iowners`, which binds a module member in unqualified call position and captures the method),
 * and every binding a module body takes and calls (`sowners`, `xal-scope-owner-map`).
 */
/** @param {readonly unknown[]} ms @param {bigint} i @param {ReadonlyMap<string, XalIntlist>} owners @param {ReadonlyMap<string, bigint>} mowners @param {ReadonlyMap<string, bigint>} iowners @param {ReadonlyMap<string, unknown>} sowners @param {XalStrlist} paths */
function xalXifTraitCollideUnit(ms, i, owners, mowners, iowners, sowners, paths) {
  if ((ms === null)) {
    return null;
  } else {
    const m = head(head(ms));
    const k = al_map_get_or(mowners, m, -1n);
    const q = al_map_get_or(iowners, m, -1n);
    const s = al_map_get_or(sowners, m, null);
    const j = xalXifOtherOwner(al_map_get_or(owners, m, null), i);
    if ((k >= 0n)) {
      return ("Link error: trait method " + m + " of trait " + tail(head(ms)) + " (in " + nth(i, paths) + ") collides with the definition of macro " + m + " in " + nth(k, paths));
    } else if ((q >= 0n)) {
      return ("Link error: trait method " + m + " of trait " + tail(head(ms)) + " (in " + nth(i, paths) + ") collides with imported name " + m + " in " + nth(q, paths));
    } else if (pairp(s)) {
      return ("Link error: trait method " + m + " of trait " + tail(head(ms)) + " (in " + nth(i, paths) + ") collides with " + tail(s) + " in " + nth(head(s), paths));
    } else if ((j >= 0n)) {
      return ("Link error: trait method " + m + " of trait " + tail(head(ms)) + " (in " + nth(i, paths) + ") collides with the definition of " + m + " in " + nth(j, paths));
    } else {
      return xalXifTraitCollideUnit(tail(ms), i, owners, mowners, iowners, sowners, paths);
    }
  }
}

/**
 * Trait methods resolve by head name in every unit that sees the trait, so a method named like a function another
 * unit defines (a struct or ADT helper, a typed or untyped public function), like a user macro of any wave in any
 * unit (`mowners`), like an unqualified top-level import (`iowners`) or like a module-scope binding a module body
 * calls (`sowners`) would capture calls. Rejects every such pair across the whole manifest, independent of which
 * interfaces each unit pulls.
 */
/** @param {XalIdxvecmap} imap @param {XalVeclist} sums @param {bigint} n @param {XalStrlist} paths @param {ReadonlyMap<string, bigint>} mowners @param {ReadonlyMap<string, bigint>} iowners @param {ReadonlyMap<string, unknown>} sowners */
function xalXifTraitCollideCheckWith(imap, sums, n, paths, mowners, iowners, sowners) {
  const owners = xalXifOwnerMap(0n, n, imap, sums, new Map());
  return xalXifTraitCollideLoop(0n, n, imap, owners, mowners, iowners, sowners, paths);
}

/** Wrapper for `xal-xif-trait-collide-check-with` with no unqualified import or module-scope owners. */
/** @param {XalIdxvecmap} imap @param {XalVeclist} sums @param {bigint} n @param {XalStrlist} paths @param {ReadonlyMap<string, bigint>} mowners */
function xalXifTraitCollideCheck(imap, sums, n, paths, mowners) {
  return xalXifTraitCollideCheckWith(imap, sums, n, paths, mowners, new Map(), new Map());
}

/** Walks every unit's trait records for `xal-xif-trait-collide-check-with`. */
/** @param {bigint} i @param {bigint} n @param {XalIdxvecmap} imap @param {ReadonlyMap<string, XalIntlist>} owners @param {ReadonlyMap<string, bigint>} mowners @param {ReadonlyMap<string, bigint>} iowners @param {ReadonlyMap<string, unknown>} sowners @param {XalStrlist} paths */
function xalXifTraitCollideLoop(i, n, imap, owners, mowners, iowners, sowners, paths) {
  if ((i >= n)) {
    return null;
  } else {
    const e = xalXifTraitCollideUnit(xalXifTraitMethodsOf(al_at((imap.get(i) ?? null), 1n), null), i, owners, mowners, iowners, sowners, paths);
    if (al_truthy(e)) {
      return e;
    } else {
      return xalXifTraitCollideLoop(al_wrap((i + 1n)), n, imap, owners, mowners, iowners, sowners, paths);
    }
  }
}

/** Tests whether any unit's interface declares a trait. */
/** @param {bigint} i @param {bigint} n @param {XalIdxvecmap} imap @returns {boolean} */
function xalXifAnyTraitP(i, n, imap) {
  if ((i >= n)) {
    return null;
  } else if ((!(xalXifTraitMethodsOf(al_at((imap.get(i) ?? null), 1n), null) === null))) {
    return true;
  } else {
    return xalXifAnyTraitP(al_wrap((i + 1n)), n, imap);
  }
}

/** Lowercase names of the top-level `defmacro` forms of parsed source forms. */
/** @param {readonly unknown[]} forms @param {XalStrlist} acc @returns {XalStrlist} */
function xalMacroNamesLoop(forms, acc) {
  if ((!pairp(forms))) {
    return acc;
  } else if ((pairp(head(forms)) &&
    symbolp(head(head(forms))) &&
    (!(head(head(forms)) === null)) &&
    al_equal(stringDowncase(al_str(head(head(forms)))), "defmacro") &&
    pairp(tail(head(forms))) &&
    symbolp(head(tail(head(forms)))) &&
    (!(head(tail(head(forms))) === null)))) {
    return xalMacroNamesLoop(tail(forms), cons(stringDowncase(al_str(head(tail(head(forms))))), acc));
  } else {
    return xalMacroNamesLoop(tail(forms), acc);
  }
}

/**
 * Top-level `defmacro` names of one unit source (nil when it mentions none or does not parse: its compile reports
 * that), after any `#!` line; uses `xal-may-have-defmacro-p` so uppercase and `|...|`-escaped spellings are caught.
 */
/** @param {string} src @returns {XalStrlist} */
function xalSrcMacroNames(src) {
  if ((!al_truthy(xalMayHaveDefmacroP(src)))) {
    return null;
  } else {
    const n = al_len(src);
    const r = tryParseLisp(al_sub(src, xalSkipShebang(src, n), n));
    if (al_eq(al_at(r, 0n), sym("ok"))) {
      return xalMacroNamesLoop(al_at(r, 1n), null);
    } else {
      return null;
    }
  }
}

/** Merges all `(name -> unit-idx)` entries from `src` into `dst`. */
/** @param {ReadonlyMap<string, bigint>} src @param {ReadonlyMap<string, bigint>} dst @returns {ReadonlyMap<string, bigint>} */
function xalMergeOwnerMap(src, dst) {
  if ((al_len(src) === 0n)) {
    return dst;
  } else {
    return xalMergeOwnerKeys(mapKeys(src), src, dst);
  }
}

/**
 * Parses the authenticated leading `;; xao-xme-meta: ((macs...) (imps...))` line of an `.xme` file, returning
 * `(macs . imps)` or `nil` when missing or malformed.
 */
/** @param {string} txt */
function xalParseXmeMeta(txt) {
  if ((!(al_truthy(stringEqAt(txt, 0n, ";; xao-xme-meta: "))))) {
    return null;
  } else {
    const nl = bytesFindByte(txt, 17n, 10n);
    if ((nl < 0n)) {
      return null;
    } else {
      const r = tryParseLisp(al_sub(txt, 17n, nl));
      if ((al_eq(al_at(r, 0n), sym("ok")) && pairp(al_at(r, 1n)) && (tail(al_at(r, 1n)) === null))) {
        const hdr = head(al_at(r, 1n));
        if ((pairp(hdr) &&
          pairp(tail(hdr)) &&
          (tail(tail(hdr)) === null) &&
          al_truthy(xalXifStrListP(head(hdr))) &&
          al_truthy(xalXifStrListP(head(tail(hdr)))))) {
          return cons(head(hdr), head(tail(hdr)));
        } else {
          return null;
        }
      } else {
        return null;
      }
    }
  }
}

/** Records each `(xao-pre-item <uid> (defmacro <name> ...))` of a parsed macro prelude into `acc`. */
/** @param {readonly unknown[]} items @param {bigint} nUnits @param {ReadonlyMap<string, bigint>} acc @returns {ReadonlyMap<string, bigint>} */
function xalPreludeMacroOwnersLoop(items, nUnits, acc) {
  if ((!pairp(items))) {
    return acc;
  } else {
    const it = head(items);
    if ((pairp(it) &&
      symbolp(head(it)) &&
      (!(head(it) === null)) &&
      al_equal(stringDowncase(al_str(head(it))), "xao-pre-item") &&
      pairp(tail(it)) &&
      numberp(head(tail(it))) &&
      (head(tail(it)) >= 0n) &&
      (head(tail(it)) < nUnits) &&
      pairp(tail(tail(it))) &&
      (tail(tail(tail(it))) === null))) {
      const form = nth(2n, it);
      if ((pairp(form) &&
        symbolp(head(form)) &&
        (!(head(form) === null)) &&
        al_equal(stringDowncase(al_str(head(form))), "defmacro") &&
        pairp(tail(form)) &&
        symbolp(nth(1n, form)) &&
        (!(nth(1n, form) === null)))) {
        return xalPreludeMacroOwnersLoop(tail(items), nUnits, mapPut(acc, stringDowncase(al_str(nth(1n, form))), head(tail(it))));
      } else {
        return xalPreludeMacroOwnersLoop(tail(items), nUnits, acc);
      }
    } else {
      return xalPreludeMacroOwnersLoop(tail(items), nUnits, acc);
    }
  }
}

/** Adds every macro from the extracted manifest prelude `pre-txt` (wave-generated macros included) to `acc`. */
/** @param {string} preTxt @param {bigint} nUnits @param {ReadonlyMap<string, bigint>} acc @returns {ReadonlyMap<string, bigint>} */
function xalPreludeMacroOwners(preTxt, nUnits, acc) {
  if ((al_len(preTxt) === 0n)) {
    return acc;
  } else {
    const r = tryParseLisp(preTxt);
    if (al_eq(al_at(r, 0n), sym("ok"))) {
      return xalPreludeMacroOwnersLoop(al_at(r, 1n), nUnits, acc);
    } else {
      return acc;
    }
  }
}

/**
 * Macro owner map of the unit sources: each top-level `defmacro` name to the index of a unit defining it. Read only
 * when some unit declares a trait.
 */
/** @param {XalStrlist} paths @param {bigint} i @param {ReadonlyMap<string, bigint>} acc @caps !fs-ro */
function xalMacroOwnerMap(paths, i, acc) {
  if ((paths === null)) {
    return acc;
  } else {
    const src = readFile(head(paths));
    return xalMacroOwnerMap(tail(paths), al_wrap((i + 1n)), (stringp(src) ? xalPutOwner(xalSrcMacroNames(src), i, acc) : acc));
  }
}

/** Records every `(__xa_mod_meta mname exps ...)` export list from one unit's XIF1 metas into `acc`. */
/** @param {XalStrlist} ms @param {ReadonlyMap<string, XalStrlist>} acc @returns {ReadonlyMap<string, XalStrlist>} */
function xalXifModExpsOf(ms, acc) {
  if ((ms === null)) {
    return acc;
  } else {
    const m = head(ms);
    const r = (al_truthy(stringEqAt(m, 0n, "(__xa_mod_meta")) ? tryParseLisp(m) : null);
    const f = (
      ((!(r === null)) && al_eq(al_at(r, 0n), sym("ok")) && pairp(al_at(r, 1n)))
        ? head(al_at(r, 1n))
        : null
    );
    return xalXifModExpsOf(tail(ms), (
      (pairp(f) &&
        (xalListLen(f) === 6n) &&
        stringp(nth(1n, f)) &&
        al_truthy(xalXifStrListP(nth(2n, f))))
        ? mapPut(acc, stringDowncase(nth(1n, f)), nth(2n, f))
        : acc
    ));
  }
}

/** Collects `module-name -> exported-names` from all units' XIF1 metas in `imap`. */
/** @param {bigint} i @param {bigint} n @param {XalIdxvecmap} imap @param {ReadonlyMap<string, XalStrlist>} acc @returns {ReadonlyMap<string, XalStrlist>} */
function xalImapModExports(i, n, imap, acc) {
  if ((i >= n)) {
    return acc;
  } else {
    return xalImapModExports(al_wrap((i + 1n)), n, imap, xalXifModExpsOf(al_at((imap.get(i) ?? null), 1n), acc));
  }
}

/** Records every `(mname exps ...)` entry of `(xao-pre-mods (...))` into `acc`. */
/** @param {readonly unknown[]} ents @param {ReadonlyMap<string, XalStrlist>} acc @returns {ReadonlyMap<string, XalStrlist>} */
function xalPreModEntries(ents, acc) {
  if ((!pairp(ents))) {
    return acc;
  } else {
    const e = head(ents);
    return xalPreModEntries(tail(ents), (
      (pairp(e) &&
        (xalListLen(e) === 5n) &&
        stringp(nth(0n, e)) &&
        al_truthy(xalXifStrListP(nth(1n, e))))
        ? mapPut(acc, stringDowncase(nth(0n, e)), nth(1n, e))
        : acc
    ));
  }
}

/** Adds module export lists carried in `(xao-pre-mods ...)` of a parsed macro prelude into `acc`. */
/** @param {readonly unknown[]} items @param {ReadonlyMap<string, XalStrlist>} acc @returns {ReadonlyMap<string, XalStrlist>} */
function xalPreludeModExportsLoop(items, acc) {
  if ((!pairp(items))) {
    return acc;
  } else {
    const it = head(items);
    if ((pairp(it) &&
      symbolp(head(it)) &&
      (!(head(it) === null)) &&
      al_equal(stringDowncase(al_str(head(it))), "xao-pre-mods") &&
      pairp(tail(it)) &&
      (tail(tail(it)) === null) &&
      pairp(head(tail(it))))) {
      return xalPreludeModExportsLoop(tail(items), xalPreModEntries(head(tail(it)), acc));
    } else {
      return xalPreludeModExportsLoop(tail(items), acc);
    }
  }
}

/** Collects module export lists from `pre-txt` (covering macro-only modules omitted from `.xme` XIFs). */
/** @param {string} preTxt @param {ReadonlyMap<string, XalStrlist>} acc @returns {ReadonlyMap<string, XalStrlist>} */
function xalPreludeModExports(preTxt, acc) {
  if ((al_len(preTxt) === 0n)) {
    return acc;
  } else {
    const r = tryParseLisp(preTxt);
    if (al_eq(al_at(r, 0n), sym("ok"))) {
      return xalPreludeModExportsLoop(al_at(r, 1n), acc);
    } else {
      return acc;
    }
  }
}

/** Lowercases symbol elements of an `(import m :only (...))` list onto `acc`. */
/** @param {readonly unknown[]} xs @param {XalStrlist} acc @returns {XalStrlist} */
function xalSymNamesLower(xs, acc) {
  if ((!pairp(xs))) {
    return acc;
  } else if ((symbolp(head(xs)) && (!(head(xs) === null)))) {
    return xalSymNamesLower(tail(xs), cons(stringDowncase(al_str(head(xs))), acc));
  } else {
    return xalSymNamesLower(tail(xs), acc);
  }
}

/** Prepends all elements of `xs` onto `acc`. */
/** @param {XalStrlist} xs @param {XalStrlist} acc @returns {XalStrlist} */
function xalStrPrepend(xs, acc) {
  if ((xs === null)) {
    return acc;
  } else {
    return xalStrPrepend(tail(xs), cons(head(xs), acc));
  }
}

/** Scans `(import <mod> ...)` options, returning `(has-as has-only . only-syms)`. */
/** @param {readonly unknown[]} opts @param {boolean} hasAs @param {boolean} hasOnly @param {readonly unknown[]} onlySyms */
function xalImportOpts(opts, hasAs, hasOnly, onlySyms) {
  if ((!pairp(opts))) {
    return cons(hasAs, cons(hasOnly, onlySyms));
  } else if ((symbolp(head(opts)) && (!(head(opts) === null)) && pairp(tail(opts)))) {
    const k = stringDowncase(al_str(head(opts)));
    if (al_equal(k, ":as")) {
      return xalImportOpts(tail(tail(opts)), true, hasOnly, onlySyms);
    } else if (al_equal(k, ":only")) {
      return xalImportOpts(tail(tail(opts)), hasAs, true, head(tail(opts)));
    } else {
      return xalImportOpts(tail(opts), hasAs, hasOnly, onlySyms);
    }
  } else {
    return xalImportOpts(tail(opts), hasAs, hasOnly, onlySyms);
  }
}

/** `(name . "imported <mod>/<name>")` of each name the unqualified `(import ...)` clauses of a module body bind. */
/** @param {readonly unknown[]} body @param {ReadonlyMap<string, XalStrlist>} modExps @param {readonly unknown[]} acc @returns {readonly unknown[]} */
function xalModImportNames(body, modExps, acc) {
  if ((!pairp(body))) {
    return acc;
  } else {
    const f = head(body);
    return xalModImportNames(tail(body), modExps, (
      (al_equal(xalFormHead(f), "import") &&
        pairp(tail(f)) &&
        symbolp(head(tail(f))) &&
        (!(head(tail(f)) === null)))
        ? (() => {
          const tname = stringDowncase(al_str(head(tail(f))));
          const op = xalImportOpts(tail(tail(f)), null, null, null);
          const names = (al_truthy(head(op)) ? null : (al_truthy(head(tail(op))) ? xalSymNamesLower(tail(tail(op)), null) : al_map_get_or(modExps, tname, null)));
          return xalImportedDescs(names, tname, acc);
        })()
        : acc
    ));
  }
}

/** Pairs each name of `names` with its `imported <mod>/<name>` description. */
/** @param {XalStrlist} names @param {string} tname @param {readonly unknown[]} acc @returns {readonly unknown[]} */
function xalImportedDescs(names, tname, acc) {
  if ((names === null)) {
    return acc;
  } else {
    return xalImportedDescs(tail(names), tname, cons(cons(head(names), ("imported " + tname + "/" + head(names))), acc));
  }
}

/** Enforce that every module and struct/data/type name across the manifest is defined by at most one unit. */
/** @param {bigint} i @param {bigint} n @param {XalIdxvecmap} imap @param {XalStrlist} paths @param {ReadonlyMap<string, unknown>} seen */
function xalXifDupCheck(i, n, imap, paths, seen) {
  if ((i >= n)) {
    return xalXuCoherence(n, imap, paths);
  } else {
    const r = xalXifDupMetas(al_at((imap.get(i) ?? null), 1n), i, paths, seen);
    if (al_truthy(head(r))) {
      return head(r);
    } else {
      return xalXifDupCheck(al_wrap((i + 1n)), n, imap, paths, tail(r));
    }
  }
}

/** Index XIF1 trigger tokens to the list of unit indices that provide matching struct/data metadata. */
/** @param {XalStrlist} trigs @param {bigint} idx @param {ReadonlyMap<string, XalIntlist>} tmap @returns {ReadonlyMap<string, XalIntlist>} */
function xalXifIndexTrigs(trigs, idx, tmap) {
  if ((trigs === null)) {
    return tmap;
  } else {
    return xalXifIndexTrigs(tail(trigs), idx, mapPut(tmap, head(trigs), cons(idx, al_map_get_or(tmap, head(trigs), null))));
  }
}

/** Index XIF1 typed/unique function signatures by full name and by module prefix (supporting hierarchical modules a/b/fn). */
/** @param {XalVeclist} sigs @param {bigint} idx @param {XalVecmap} smap @param {ReadonlyMap<string, XalStrlist>} msmap @returns {readonly unknown[]} */
function xalXifIndexSigs(sigs, idx, smap, msmap) {
  if ((sigs === null)) {
    return [smap, msmap];
  } else {
    const sg = head(sigs);
    const nm = al_at(sg, 0n);
    const sl = xalXifLastSlash(nm, 0n, al_len(nm), -1n);
    const nms = (
      (sl > 0n)
        ? mapPut(msmap, al_sub(nm, 0n, sl), cons(nm, al_map_get_or(msmap, al_sub(nm, 0n, sl), null)))
        : msmap
    );
    return xalXifIndexSigs(tail(sigs), idx, mapPut(smap, nm, [idx, al_at(sg, 1n), al_at(sg, 2n)]), nms);
  }
}

/** Build the cross-module trigger, signature, and module-prefix maps across all loaded XIF1 interfaces. */
/** @param {bigint} i @param {bigint} n @param {XalIdxvecmap} imap @param {ReadonlyMap<string, XalIntlist>} tmap @param {XalVecmap} smap @param {ReadonlyMap<string, XalStrlist>} msmap @returns {readonly unknown[]} */
function xalXifIndexLoop(i, n, imap, tmap, smap, msmap) {
  if ((i >= n)) {
    return [tmap, smap, msmap];
  } else {
    const rec = (imap.get(i) ?? null);
    const tm2 = xalXifIndexTrigs(al_at(rec, 0n), i, tmap);
    const sm = xalXifIndexSigs(al_at(rec, 2n), i, smap, msmap);
    return xalXifIndexLoop(al_wrap((i + 1n)), n, imap, tm2, al_at(sm, 0n), al_at(sm, 1n));
  }
}

/** Interface context vec: 0:imap 1:trig-map 2:sig-map 3:module-prefix sig-name map 4:stdlib-override set 5:pins 6:t21-info */
/** @param {XalIdxvecmap} imap @param {bigint} n @param {XalStrset} ovr @returns {readonly unknown[]} */
function xalXifContext(imap, n, ovr) {
  const ix = xalXifIndexLoop(0n, n, imap, new Map(), new Map(), new Map());
  return [imap, al_at(ix, 0n), al_at(ix, 1n), al_at(ix, 2n), ovr, null, xalT21aBuildInfo(imap)];
}

/**
 * Lowercased user top-level definition names that shadow a stdlib export (`std` = gmap0 keys), so callers in
 * other units stop treating them as the read-only builtin borrows (`xif-ustd` items, U4).
 */
/** @param {XalVeclist} sums @param {XalIntmap} std @param {XalStrset} acc @returns {XalStrset} */
function xalStdlibOverrides(sums, std, acc) {
  if ((sums === null)) {
    return acc;
  } else {
    const tbin = al_at(head(sums), 4n);
    return xalStdlibOverrides(tail(sums), std, xalStdlibOverridesBin(tbin, 0n, al_len(tbin), std, acc));
  }
}

/** Add every name of one packed `top-ord` table (u32-length name + u32 arity) that is also a stdlib export. */
/** @param {string} tbin @param {bigint} pos @param {bigint} n @param {XalIntmap} std @param {XalStrset} acc @returns {XalStrset} */
function xalStdlibOverridesBin(tbin, pos, n, std, acc) {
  if ((pos >= n)) {
    return acc;
  } else {
    const [nm, p1] = xalReadStrAt(tbin, pos);
    const low = stringDowncase(nm);
    return xalStdlibOverridesBin(tbin, al_wrap((p1 + 4n)), n, std, (std.has(low) ? mapPut(acc, low, true) : acc));
  }
}

/** Arity map of generated/typed names so unqualified siblings resolve as externs */
/** @param {XalStrlist} names @param {XalVecmap} smap @param {XalIntmap} gmap @returns {XalIntmap} */
function xalXifSeedGmap(names, smap, gmap) {
  if ((names === null)) {
    return gmap;
  } else {
    const nm = head(names);
    return xalXifSeedGmap(tail(names), smap, (gmap.has(nm) ? gmap : mapPut(gmap, nm, al_at((smap.get(nm) ?? null), 1n))));
  }
}

/** Collect the set of signature names defined by the current unit so it never imports its own XIF stubs. */
/** @param {XalVeclist} sigs @param {XalStrset} acc @returns {XalStrset} */
function xalXifSelfNames(sigs, acc) {
  if ((sigs === null)) {
    return acc;
  } else {
    return xalXifSelfNames(tail(sigs), mapPut(acc, al_at(head(sigs), 0n), true));
  }
}

/** Record all sibling unit indices (excluding self) triggered by a referenced symbol. */
/** @param {XalIntlist} idxs @param {bigint} self @param {XalIdxset} mods @returns {XalIdxset} */
function xalXifAddIdxs(idxs, self, mods) {
  if ((idxs === null)) {
    return mods;
  } else {
    return xalXifAddIdxs(tail(idxs), self, ((head(idxs) === self) ? mods : mapPut(mods, head(idxs), true)));
  }
}

/** Record a referenced sibling XIF1 signature name when owned by a different unit, validating its producer's t21 marker. */
/** @param {string} nm @param {bigint} self @param {readonly unknown[]} ictx @param {XalStrset} sigs @returns {XalStrset} */
function xalXifAddSig(nm, self, ictx, sigs) {
  const rec = ((al_at(ictx, 2n)).get(nm) ?? null);
  if ((al_truthy(rec) && (!(al_at(rec, 0n) === self)))) {
    xalT21aChkProducer(al_at(rec, 0n), ictx);
    return mapPut(sigs, nm, true);
  } else {
    return sigs;
  }
}

/** Record all sibling XIF1 signature names exported by an imported module. */
/** @param {XalStrlist} names @param {bigint} self @param {readonly unknown[]} ictx @param {XalStrset} sigs @returns {XalStrset} */
function xalXifAddSigNames(names, self, ictx, sigs) {
  if ((names === null)) {
    return sigs;
  } else {
    return xalXifAddSigNames(tail(names), self, ictx, xalXifAddSig(head(names), self, ictx, sigs));
  }
}

/** Look up unit indices triggered by `tok` (also matching the base type name when `tok` carries a `!` or `&` prefix). */
/** @param {string} tok @param {ReadonlyMap<string, XalIntlist>} tmap @returns {XalIntlist} */
function xalXifTrigIdxs(tok, tmap) {
  const hit = al_map_get_or(tmap, tok, null);
  if (((hit === null) && (al_len(tok) > 1n) && ((al_at(tok, 0n) === 33n) || (al_at(tok, 0n) === 38n)))) {
    return al_map_get_or(tmap, al_sub(tok, 1n, al_len(tok)), null);
  } else {
    return hit;
  }
}

/** Scan a unit's external candidate tokens to find which sibling XIF1 metas and typed signatures it depends on. */
/** @param {string} cbin @param {bigint} pos @param {bigint} n @param {bigint} self @param {readonly unknown[]} ictx @param {XalIdxset} mods @param {XalStrset} sigs @returns {readonly unknown[]} */
function xalXifScanCands(cbin, pos, n, self, ictx, mods, sigs) {
  if ((pos >= n)) {
    return [mods, sigs];
  } else {
    const [tok, np] = xalReadStrAt(cbin, pos);
    return xalXifScanCands(cbin, np, n, self, ictx, xalXifAddIdxs(xalXifTrigIdxs(tok, al_at(ictx, 1n)), self, mods), xalXifAddSig(tok, self, ictx, sigs));
  }
}

/** Scan locally-defined symbol tokens against the XIF1 trigger map only so sibling type/struct/data metas stay visible. */
/** @param {string} pbin @param {bigint} pos @param {bigint} n @param {bigint} self @param {ReadonlyMap<string, XalIntlist>} tmap @param {XalIdxset} mods @returns {XalIdxset} */
function xalXifScanMetaTrigs(pbin, pos, n, self, tmap, mods) {
  if ((pos >= n)) {
    return mods;
  } else {
    const [tok, np] = xalReadStrAt(pbin, pos);
    return xalXifScanMetaTrigs(pbin, np, n, self, tmap, xalXifAddIdxs(xalXifTrigIdxs(tok, tmap), self, mods));
  }
}

/** Scan a unit's imported module names to include their 'mod:<m>' metadata triggers and exported XIF1 signatures. */
/** @param {string} ibin @param {bigint} pos @param {bigint} n @param {bigint} self @param {readonly unknown[]} ictx @param {XalIdxset} mods @param {XalStrset} sigs @returns {readonly unknown[]} */
function xalXifScanImports(ibin, pos, n, self, ictx, mods, sigs) {
  if ((pos >= n)) {
    return [mods, sigs];
  } else {
    const [m, np] = xalReadStrAt(ibin, pos);
    return xalXifScanImports(ibin, np, n, self, ictx, xalXifAddIdxs(al_map_get_or(al_at(ictx, 1n), ("mod:" + m), null), self, mods), xalXifAddSigNames(al_map_get_or(al_at(ictx, 3n), m, null), self, ictx, sigs));
  }
}

/** Format all referenced sibling units' metadata S-expressions into (xif-meta ...) entries, validating each producer. */
/** @param {XalIntlist} idxs @param {readonly unknown[]} ictx @param {XalStrlist} acc @returns {XalStrlist} */
function xalXifMetaItems(idxs, ictx, acc) {
  if ((idxs === null)) {
    return acc;
  } else {
    xalT21aChkProducer(head(idxs), ictx);
    return xalXifMetaItems(tail(idxs), ictx, xalXifMetaItemsOne(al_at(((al_at(ictx, 0n)).get(head(idxs)) ?? null), 1n), acc));
  }
}

/**
 * Wrap each public raw metadata S-expression from one sibling unit in an '(xif-meta ...)' form, skipping linker-only private __xa_data_base
 * reservations and the Wave-T14 __xa_tgen_retry marker.
 */
/** @param {XalStrlist} metas @param {XalStrlist} acc @returns {XalStrlist} */
function xalXifMetaItemsOne(metas, acc) {
  if ((metas === null)) {
    return acc;
  } else if ((al_truthy(stringEqAt(head(metas), 0n, "(__xa_data_base")) ||
    al_truthy(stringEqAt(head(metas), 0n, "(__xa_tgen_retry")))) {
    return xalXifMetaItemsOne(tail(metas), acc);
  } else {
    return xalXifMetaItemsOne(tail(metas), cons(("(xif-meta " + head(metas) + ")\n"), acc));
  }
}

/** Format sorted referenced sibling signatures into '(xif-sig "<name>" <arity> <stub>)' entries with escaped string literals. */
/** @param {XalStrlist} names @param {XalVecmap} smap @param {XalStrlist} acc @returns {XalStrlist} */
function xalXifSigItems(names, smap, acc) {
  if ((names === null)) {
    return acc;
  } else {
    const r = (smap.get(head(names)) ?? null);
    return xalXifSigItems(tail(names), smap, cons(
      bytesConcat(["(xif-sig ", formatSexp(head(names)), " ", al_str(al_at(r, 1n)), " ", al_at(r, 2n), ")\n"]),
      acc
    ));
  }
}

/** Pair each fixnum unit index with a dummy value so xal-sort-by-car-fx can sort indices. */
/** @param {XalIntlist} xs @param {readonly XalIntpair[]} acc @returns {readonly XalIntpair[]} */
function xalXifPairs(xs, acc) {
  if ((xs === null)) {
    return acc;
  } else {
    return xalXifPairs(tail(xs), cons(cons(head(xs), 0n), acc));
  }
}

/** Extract the sorted fixnum unit indices back out of dummy-paired tuples. */
/** @template A, B @param {readonly [A, B][]} xs @param {readonly A[]} acc @returns {readonly A[]} */
function xalXifCars(xs, acc) {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    return xalXifCars(tail(xs), cons(head(head(xs)), acc));
  }
}

/** Sort a list of unit indices ascending for deterministic XIF1 metadata ordering and cache keys. */
/** @param {XalIntlist} xs @returns {XalIntlist} */
function xalXifSortFx(xs) {
  return xalXifCars(xalSortByCarFx(xalXifPairs(xs, null)), null);
}

/** Explicit-stack walk collecting the lowercased names of every non-nil symbol in a parsed S-expression. */
/** @param {XalStrlist} acc @returns {XalStrlist} */
function xalXifSymsLoop(stk, acc) {
  if ((stk === null)) {
    return acc;
  } else {
    const x = head(stk);
    if (pairp(x)) {
      return xalXifSymsLoop(cons(head(x), cons(tail(x), tail(stk))), acc);
    } else if ((symbolp(x) && (!(x === null)))) {
      return xalXifSymsLoop(tail(stk), cons(stringDowncase(al_str(x)), acc));
    } else {
      return xalXifSymsLoop(tail(stk), acc);
    }
  }
}

/**
 * The same walk, also taking string atoms as names. A Wave-T9C trait or impl record spells its trait, its
 * target type and its methods as strings, and they are exactly the triggers of every unit that declares or
 * implements that trait, so pulling one of those records must pull all of them: a unit that sees only some
 * of the program's impls would dispatch differently depending on manifest order.
 */
/** @param {XalStrlist} acc @returns {XalStrlist} */
function xalXifSymsStrLoop(stk, acc) {
  if ((stk === null)) {
    return acc;
  } else {
    const x = head(stk);
    if (pairp(x)) {
      return xalXifSymsStrLoop(cons(head(x), cons(tail(x), tail(stk))), acc);
    } else if ((symbolp(x) && (!(x === null)))) {
      return xalXifSymsStrLoop(tail(stk), cons(stringDowncase(al_str(x)), acc));
    } else if ((stringp(x) && (al_len(x) > 0n))) {
      return xalXifSymsStrLoop(tail(stk), cons(stringDowncase(x), acc));
    } else {
      return xalXifSymsStrLoop(tail(stk), acc);
    }
  }
}

/**
 * Trigger tokens of one pulled metadata or stub text: symbols everywhere, and the string-spelled names of a
 * Wave-T9C trait or impl record as well.
 */
/** @param {string} txt @returns {XalStrlist} */
function xalXifMetaTrigSyms(txt) {
  const r = tryParseLisp(txt);
  if ((!(al_eq(al_at(r, 0n), sym("ok"))))) {
    return null;
  } else if ((al_truthy(stringEqAt(txt, 0n, "(__xa_trait_meta")) ||
    al_truthy(stringEqAt(txt, 0n, "(__xa_impl_meta")))) {
    return xalXifSymsStrLoop([al_at(r, 1n)], null);
  } else {
    return xalXifSymsLoop([al_at(r, 1n)], null);
  }
}

/**
 * Seed the transitive meta closure with the stub text of every pulled sibling signature and the metas of
 * every sibling unit a direct trigger already pulled.
 */
/** @param {XalStrlist} snames @param {XalVecmap} smap @param {XalIntlist} idxs @param {XalIdxvecmap} imap @param {XalStrlist} acc @returns {XalStrlist} */
function xalXifClosureSeed(snames, smap, idxs, imap, acc) {
  if ((!(snames === null))) {
    return xalXifClosureSeed(tail(snames), smap, idxs, imap, cons(al_at((smap.get(head(snames)) ?? null), 2n), acc));
  } else if ((!(idxs === null))) {
    return xalXifClosureSeed(null, smap, tail(idxs), imap, append(al_at((imap.get(head(idxs)) ?? null), 1n), acc));
  } else {
    return acc;
  }
}

/** Pull each not-yet-pulled sibling unit (never self) providing a trigger, queueing its metas; returns (mods . texts). */
/** @param {XalIntlist} idxs @param {bigint} self @param {XalIdxvecmap} imap @param {XalIdxset} mods @param {XalStrlist} texts */
function xalXifClosureIdxs(idxs, self, imap, mods, texts) {
  if ((idxs === null)) {
    return cons(mods, texts);
  } else if (((head(idxs) === self) || mods.has(head(idxs)))) {
    return xalXifClosureIdxs(tail(idxs), self, imap, mods, texts);
  } else {
    return xalXifClosureIdxs(tail(idxs), self, imap, mapPut(mods, head(idxs), true), append(al_at((imap.get(head(idxs)) ?? null), 1n), texts));
  }
}

/** Resolve every symbol token against the trigger map, pulling the units that define them; returns (mods . texts). */
/** @param {XalStrlist} toks @param {bigint} self @param {readonly unknown[]} ictx @param {XalIdxset} mods @param {XalStrlist} texts */
function xalXifClosureAdd(toks, self, ictx, mods, texts) {
  if ((toks === null)) {
    return cons(mods, texts);
  } else {
    const r = xalXifClosureIdxs(xalXifTrigIdxs(head(toks), al_at(ictx, 1n)), self, al_at(ictx, 0n), mods, texts);
    return xalXifClosureAdd(tail(toks), self, ictx, head(r), tail(r));
  }
}

/**
 * Worklist closure: a type alias, struct, or data name mentioned by a pulled stub or meta pulls its defining
 * unit's metas too, so a `!T` alias defined in a third unit still expands in the caller's stubs (U7).
 */
/** @param {XalStrlist} texts @param {bigint} self @param {readonly unknown[]} ictx @param {XalIdxset} mods @returns {XalIdxset} */
function xalXifMetaClosure(texts, self, ictx, mods) {
  if ((texts === null)) {
    return mods;
  } else {
    const r = xalXifClosureAdd(xalXifMetaTrigSyms(head(texts)), self, ictx, mods, tail(texts));
    return xalXifMetaClosure(tail(r), self, ictx, head(r));
  }
}

/** Collect the caller's external references that some user unit defines over a stdlib export (U4). */
/** @param {string} cbin @param {bigint} pos @param {bigint} n @param {XalStrset} ovr @param {XalStrset} acc @returns {XalStrset} */
function xalXifUstdScan(cbin, pos, n, ovr, acc) {
  if ((pos >= n)) {
    return acc;
  } else {
    const [tok, np] = xalReadStrAt(cbin, pos);
    return xalXifUstdScan(cbin, np, n, ovr, (ovr.has(stringDowncase(tok)) ? mapPut(acc, tok, true) : acc));
  }
}

/** Format `(xif-ustd "<name>")` items: the named stdlib function is a sibling unit's user definition. */
/** @param {XalStrlist} names @param {XalStrlist} acc @returns {XalStrlist} */
function xalXifUstdItems(names, acc) {
  if ((names === null)) {
    return acc;
  } else {
    return xalXifUstdItems(tail(names), cons(bytesConcat(["(xif-ustd ", formatSexp(head(names)), ")\n"]), acc));
  }
}

/** Metadata texts of a set of pulled sibling units, in index order. */
/** @param {XalIntlist} idxs @param {XalIdxvecmap} imap @param {XalStrlist} acc @returns {XalStrlist} */
function xalXifModsMetas(idxs, imap, acc) {
  if ((idxs === null)) {
    return acc;
  } else {
    return xalXifModsMetas(tail(idxs), imap, append(al_at((imap.get(head(idxs)) ?? null), 1n), acc));
  }
}

/** Add the mangled impl-helper names of one `__xa_impl_meta` text that some sibling unit actually defines. */
/** @param {string} m @param {XalVecmap} smap @param {XalStrset} acc @returns {XalStrset} */
function xalXifImplNamesOf(m, smap, acc) {
  const r = tryParseLisp(m);
  if ((!(al_eq(al_at(r, 0n), sym("ok"))))) {
    return acc;
  } else {
    const fs = al_at(r, 1n);
    const f = (pairp(fs) ? head(fs) : null);
    if ((pairp(f) && (xalListLen(f) >= 4n))) {
      return xalXifImplNamesLoop(nth(3n, f), smap, acc);
    } else {
      return acc;
    }
  }
}

/** Collect each `("<method>" "<mangled>")` pair's mangled name that the manifest's signature map knows. */
/** @param {unknown} ps @param {XalVecmap} smap @param {XalStrset} acc @returns {XalStrset} */
function xalXifImplNamesLoop(ps, smap, acc) {
  if ((!pairp(ps))) {
    return acc;
  } else {
    const p = head(ps);
    const nm = ((pairp(p) && pairp(tail(p)) && stringp(nth(1n, p))) ? nth(1n, p) : null);
    return xalXifImplNamesLoop(tail(ps), smap, ((al_truthy(nm) && smap.has(nm)) ? mapPut(acc, nm, true) : acc));
  }
}

/** Fold every `__xa_impl_meta` of the pulled sibling units into the set of mangled impl-helper names. */
/** @param {XalStrlist} metas @param {XalVecmap} smap @param {XalStrset} acc @returns {XalStrset} */
function xalXifImplNames(metas, smap, acc) {
  if ((metas === null)) {
    return acc;
  } else {
    return xalXifImplNames(tail(metas), smap, (
      al_truthy(stringEqAt(head(metas), 0n, "(__xa_impl_meta"))
        ? xalXifImplNamesOf(head(metas), smap, acc)
        : acc
    ));
  }
}

/** Encode a sorted name list the way a unit's candidate-reference binary does (u32 length, then bytes). */
/** @param {XalStrlist} names @param {XalStrlist} acc @returns {string} */
function xalXifNamesBin(names, acc) {
  if ((names === null)) {
    return bytesConcat(reverse(acc));
  } else {
    return xalXifNamesBin(tail(names), cons((bytesU32(al_len(head(names))) + head(names)), acc));
  }
}

/**
 * Sibling units whose metas module `self` pulls (direct triggers from external and locally-pruned tokens, imports, and
 * the transitive meta closure), the sorted sibling signature names it references, the mangled Wave-T9C impl-helper
 * names those units publish plus every name a pulled Wave-T14 template mentions or a pulled refinement mark calls
 * (Wave-T18D), and the externs its link lists declare: `(vec mods snames extra-ref-bin link-map)`. A unit that calls a trait method never spells an impl
 * helper, because Pass B rewrites the call to one only after the linker has fixed the unit's externs and stubs, so
 * those names are added here or the direct dispatch would reach an undeclared symbol.
 */
/** @param {bigint} self @param {string} cbin @param {string} pbin @param {string} ibin @param {readonly unknown[]} ictx @returns {readonly unknown[]} */
function xalXifModsFor(self, cbin, pbin, ibin, ictx) {
  const r1 = xalXifScanCands(cbin, 0n, al_len(cbin), self, ictx, new Map(), new Map());
  const m1 = (
    (al_len(pbin) === 0n)
      ? al_at(r1, 0n)
      : xalXifScanMetaTrigs(pbin, 0n, al_len(pbin), self, al_at(ictx, 1n), al_at(r1, 0n))
  );
  const r2 = (
    (al_len(ibin) === 0n)
      ? [m1, al_at(r1, 1n)]
      : xalXifScanImports(ibin, 0n, al_len(ibin), self, ictx, m1, al_at(r1, 1n))
  );
  const snames = xalSortStrList(mapKeys(al_at(r2, 1n)));
  const seed = xalXifClosureSeed(snames, al_at(ictx, 2n), mapKeys(al_at(r2, 0n)), al_at(ictx, 0n), null);
  const tg = xalTgenExtend(
    self,
    ictx,
    xalXifMetaClosure(seed, self, ictx, al_at(r2, 0n)),
    al_at(r2, 1n),
    new Map(),
    0n,
    xalTgenBinNames(pbin, 0n, al_len(pbin), new Map())
  );
  const mods = al_at(tg, 0n);
  const mk = xalXifMarkSigNames(xalXifModsMetas(xalXifSortFx(mapKeys(mods)), al_at(ictx, 0n), null), al_at(ictx, 2n), new Map());
  const snames2 = xalSortStrList(mapKeys(xalXifUnionKeys(mapKeys(mk), al_at(tg, 1n))));
  const impls = xalSortStrList(mapKeys(xalXifImplNames(xalXifModsMetas(xalXifSortFx(mapKeys(mods)), al_at(ictx, 0n), null), al_at(ictx, 2n), new Map())));
  const xnames = xalSortStrList(mapKeys(xalXifUnionKeys(impls, xalXifUnionKeys(mapKeys(mk), al_at(tg, 2n)))));
  return [
    mods,
    ((impls === null) ? snames2 : xalSortStrList(append(impls, snames2))),
    ((xnames === null) ? "" : xalXifNamesBin(xnames, null)),
    xalTgenLinkMap(al_at(tg, 3n), new Map())
  ];
}

/**
 * Adds to `acc` every sibling signature name (a key of `smap`) that the slot-5 refinement predicate of a pulled
 * `__xa_type_meta` calls, so a unit importing a refined alias whose predicate calls a helper of the declaring
 * unit also receives that helper's stub.
 */
/** @param {XalStrlist} metas @param {XalVecmap} smap @param {XalStrset} acc @returns {XalStrset} */
function xalXifMarkSigNames(metas, smap, acc) {
  if ((metas === null)) {
    return acc;
  } else {
    return xalXifMarkSigNames(tail(metas), smap, (
      al_truthy(stringEqAt(head(metas), 0n, "(__xa_type_meta"))
        ? (() => {
          const r = tryParseLisp(head(metas));
          if ((al_eq(al_at(r, 0n), sym("ok")) &&
            pairp(al_at(r, 1n)) &&
            pairp(head(al_at(r, 1n))) &&
            (xalListLen(head(al_at(r, 1n))) === 6n) &&
            pairp(nth(5n, head(al_at(r, 1n)))))) {
            return xalXifMarkSyms([nth(5n, head(al_at(r, 1n)))], smap, acc, 0n);
          } else {
            return acc;
          }
        })()
        : acc
    ));
  }
}

/** Worklist worker of `xal-xif-mark-sig-names` over one mark's nodes (bounded by the mark node budget). */
// local
/** @param {readonly unknown[]} stk @param {XalVecmap} smap @param {XalStrset} acc @param {bigint} n @returns {XalStrset} */
function xalXifMarkSyms(stk, smap, acc, n) {
  if (((stk === null) || (n > 4096n))) {
    return acc;
  } else if (pairp(head(stk))) {
    return xalXifMarkSyms(cons(head(head(stk)), cons(tail(head(stk)), tail(stk))), smap, acc, al_wrap((n + 1n)));
  } else if ((symbolp(head(stk)) && (!(head(stk) === null)) && smap.has(al_str(head(stk))))) {
    return xalXifMarkSyms(tail(stk), smap, mapPut(acc, al_str(head(stk)), true), al_wrap((n + 1n)));
  } else {
    return xalXifMarkSyms(tail(stk), smap, acc, al_wrap((n + 1n)));
  }
}

/** A name set holding a list's names and a set's keys. */
/** @param {XalStrlist} xs @param {XalStrset} set_2 @returns {XalStrset} */
function xalXifUnionKeys(xs, set_2) {
  if ((xs === null)) {
    return set_2;
  } else {
    return xalXifUnionKeys(tail(xs), mapPut(set_2, head(xs), true));
  }
}

/** Only the `(xif-meta ...)` items module `self`'s compile receives grouped by producer (or "" when none), the input of interface phase 2. */
/** @param {bigint} self @param {string} cbin @param {string} pbin @param {string} ibin @param {readonly unknown[]} ictx @returns {string} */
function xalXifMetaTextFor(self, cbin, pbin, ibin, ictx) {
  return xalT21aMetaTextFor(al_at(xalXifModsFor(self, cbin, pbin, ibin, ictx), 0n), ictx);
}

/**
 * Phase-2 sibling items for module `self`. While some unit's isolated interface still names a sibling newtype without
 * the t21 marker only its own phase-2 re-derivation adds (`xal-t21a-any-pending-p`), those producers' groups are
 * marked as this build's own (`xal-t21a-relax-pending`), so mutually dependent units refine in the same round; the
 * strict producer check still runs on the final interfaces every object compile reads (fail closed).
 */
/** @param {bigint} self @param {string} cbin @param {string} pbin @param {string} ibin @param {readonly unknown[]} ictx @returns {string} */
function xalXifMetaTextRefine(self, cbin, pbin, ibin, ictx) {
  return xalXifMetaTextFor(self, cbin, pbin, ibin, (al_truthy(xalT21aAnyPendingP(ictx)) ? xalT21aRelaxPending(ictx) : ictx));
}

/** Interface item text for module `self` (or "" when it references no sibling interface names) */
/** @param {bigint} self @param {string} cbin @param {string} pbin @param {string} ibin @param {readonly unknown[]} ictx @returns {string} */
function xalXifTextFor(self, cbin, pbin, ibin, ictx) {
  return xalXifTextOf(xalXifModsFor(self, cbin, pbin, ibin, ictx), cbin, ictx);
}

/** Interface item text grouped by producer with `(xif-unit ...)` boundaries, from an already computed `xal-xif-mods-for` result. */
/** @param {readonly unknown[]} ms @param {string} cbin @param {readonly unknown[]} ictx @returns {string} */
function xalXifTextOf(ms, cbin, ictx) {
  const mods = al_at(ms, 0n);
  const snames = al_at(ms, 1n);
  const ustd = xalXifUstdScan(cbin, 0n, al_len(cbin), al_at(ictx, 4n), new Map());
  if (((xalListLen(mapKeys(mods)) === 0n) && (snames === null) && (xalListLen(mapKeys(ustd)) === 0n))) {
    return "";
  } else {
    return xalT21aTextOf(mods, snames, ustd, ictx);
  }
}

/** Drop extern entries shadowed by a unit's own XIF1-declared generated or typed definitions. */
/** @template V @param {readonly [string, V][]} exts @param {XalStrset} selfNames @param {readonly [string, V][]} acc @returns {readonly [string, V][]} */
function xalXifDropSelf(exts, selfNames, acc) {
  if ((exts === null)) {
    return reverse(acc);
  } else {
    return xalXifDropSelf(tail(exts), selfNames, (selfNames.has(head(head(exts))) ? acc : cons(head(exts), acc)));
  }
}

/** Combine per-unit structural declaration hashes into one manifest-wide hash for cache coherence. */
/** @param {XalVeclist} sums @param {boolean} hasAny @param {XalStrlist} acc @returns {string} */
function xalCollectGlobalDeclsH16(sums, hasAny, acc) {
  if ((sums === null)) {
    if (al_truthy(hasAny)) {
      return xalHash16Multi(reverse(acc));
    } else {
      return "";
    }
  } else {
    const dbin = al_at(head(sums), 7n);
    return xalCollectGlobalDeclsH16(tail(sums), (al_truthy(hasAny) ? hasAny : al_bool((al_len(dbin) > 0n))), cons(dbin, acc));
  }
}

