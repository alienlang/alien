// [Alien pure view (go) | 254 fns, 0 structs | 48 effectful]
// effects: sys-exec=5, spawn=3
package alien

// Alien semantics helpers used below
type AlSym string

type AlPid[M any] any

type AlPair struct {
	Head any
	Tail any
}

func alSym(s string) AlSym { return AlSym(s) }
func alTruthy(x any) bool { return x != nil && x != false } // only nil is false (0, "", [] are true)
func alAnd(a any, b func() any) any { if alTruthy(a) { return b() }; return nil }
func alOr(a any, b func() any) any { if alTruthy(a) { return a }; return b() }
func alEq(a, b any) (eq bool) {
	switch a.(type) {
	case []any, map[any]any:
		return false
	}
	defer func() {
		if recover() != nil {
			eq = false
		}
	}()
	return a == b
}
func alEqual(a, b any) bool { // structural equality
	switch x := a.(type) {
	case []any:
		y, ok := b.([]any)
		if !ok || len(x) != len(y) {
			return false
		}
		for i := range x {
			if !alEqual(x[i], y[i]) {
				return false
			}
		}
		return true
	case map[any]any:
		y, ok := b.(map[any]any)
		if !ok || len(x) != len(y) {
			return false
		}
		for k, v := range x {
			yv, exists := y[k]
			if !exists || !alEqual(v, yv) {
				return false
			}
		}
		return true
	case AlPair:
		y, ok := b.(AlPair)
		return ok && alEqual(x.Head, y.Head) && alEqual(x.Tail, y.Tail)
	default:
		return alEq(a, b)
	}
}
func alMod(a, b int64) int64 { m := a % b; if m != 0 && (m < 0) != (b < 0) { return m + b }; return m } // floored
func alWrap(x int64) int64 { return (x << 3) >> 3 } // 61-bit fixnum wrap
func alAt(v any, i int64) any {
	switch x := v.(type) {
	case string:
		if i < 0 { i += int64(len(x)) }
		return int64(x[i])
	case []any:
		if i < 0 { i += int64(len(x)) }
		return x[i]
	case []float64:
		if i < 0 { i += int64(len(x)) }
		return x[i]
	case []int64:
		if i < 0 { i += int64(len(x)) }
		return x[i]
	case []float32:
		if i < 0 { i += int64(len(x)) }
		return float64(x[i])
	case []int32:
		if i < 0 { i += int64(len(x)) }
		return int64(x[i])
	case []uint8:
		if i < 0 { i += int64(len(x)) }
		return int64(x[i])
	default:
		return nil
	}
}
func alVecGetOr(v any, i any, d any) any {
	xs, ok := v.([]any)
	if !ok {
		panic("vec-get-or: expected vec")
	}
	var idx int64
	switch iv := i.(type) {
	case int64:
		idx = iv
	case int:
		idx = int64(iv)
	default:
		panic("vec-get-or: expected integer index")
	}
	if idx < 0 {
		idx += int64(len(xs))
	}
	if idx < 0 || idx >= int64(len(xs)) {
		return d
	}
	return xs[idx]
}
func alLen(v any) int64 {
	switch x := v.(type) {
	case string:
		return int64(len(x))
	case []any:
		return int64(len(x))
	case []float64:
		return int64(len(x))
	case []int64:
		return int64(len(x))
	case []float32:
		return int64(len(x))
	case []int32:
		return int64(len(x))
	case []uint8:
		return int64(len(x))
	case map[any]any:
		return int64(len(x))
	case AlPair:
		var n int64
		cur := v
		for p, ok := cur.(AlPair); ok; p, ok = cur.(AlPair) {
			n++
			cur = p.Tail
		}
		if s, ok := cur.([]any); ok {
			n += int64(len(s))
		}
		return n
	default:
		return 0
	}
}
func alSub(s any, i, j int64) any {
	switch x := s.(type) {
	case string:
		return x[i:j]
	case []any:
		return x[i:j]
	default:
		return nil
	}
}
func alStr(x any) string {
	switch v := x.(type) {
	case string:
		return v
	case int64:
		if v == 0 { return "0" }
		neg := v < 0
		var u uint64
		if neg { u = uint64(-v) } else { u = uint64(v) }
		var buf [20]byte
		i := len(buf)
		for u > 0 { i--; buf[i] = byte('0' + u%10); u /= 10 }
		if neg { i--; buf[i] = '-' }
		return string(buf[i:])
	case int:
		return alStr(int64(v))
	case bool:
		if v { return "t" }
		return "nil"
	case nil:
		return "nil"
	default:
		return ""
	}
}
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }
func alIsVec(x any) bool { _, ok := x.([]any); return ok }
func alGet(m any, k any) any { if mp, ok := m.(map[any]any); ok { return mp[k] }; panic("get: expected map[any]any") }
func alMapGetOr(m any, k any, d any) any {
	mp, ok := m.(map[any]any)
	if !ok {
		panic("map-get-or: expected map")
	}
	if v, found := mp[k]; found {
		return v
	}
	return d
}
func alPut(m any, k, v any) any {
	if mp, ok := m.(map[any]any); ok {
		out := make(map[any]any, len(mp)+1)
		for mk, mv := range mp { out[mk] = mv }
		out[k] = v
		return out
	}
	return m
}
func alHas(m any, k any) bool { if mp, ok := m.(map[any]any); ok { _, ok := mp[k]; return ok }; panic("map-has: expected map") }
func alDel(m any, k any) map[any]any {
	mp, ok := m.(map[any]any)
	if !ok { panic("map-del: expected map") }
	out := make(map[any]any, len(mp))
	for mk, mv := range mp { if mk != k { out[mk] = mv } }
	return out
}
func alApply(fn any, args any) any { _ = args; return fn }
func alAssert(ok bool, kind string) { if !ok { panic(kind + " contract failed") } }
func alRecv() any { return nil }
func alValues(xs ...any) []any { return xs }
func alNarrow[T any](x any) T {
	var zero T
	if x == nil { return zero }
	if v, ok := x.(T); ok { return v }
	switch any(zero).(type) {
	case int64:
		if n, ok := x.(int); ok { return any(int64(n)).(T) }
		if p, ok := x.(*int64); ok && p != nil { return any(*p).(T) }
	case *int64:
		switch n := x.(type) {
		case int64: return any(&n).(T)
		case int: v := int64(n); return any(&v).(T)
		}
	case *string:
		if s, ok := x.(string); ok { return any(&s).(T) }
	case *bool:
		if b, ok := x.(bool); ok { return any(&b).(T) }
	case *float64:
		if f, ok := x.(float64); ok { return any(&f).(T) }
	}
	return x.(T)
}

// Send one initial job to each spawned actor worker and return remaining queued jobs plus active count.
// !caps: !actors
func xalDispatchInit[A any](pids []AlPid[any], jobs []A, pending int64) (any, any) {
	if ((pids == nil) || (jobs == nil)) {
		return jobs, pending
	} else {
		send(alHead(pids), alHead(jobs))
		return xalDispatchInit(alTail(pids), alTail(jobs), alWrap((pending + 1)))
	}
}

// 8a. Parallel Source Content Hashing (keeps 3.5MB+ source strings OFF main thread GC heap!)
// Read a source file under xa-try, returning nil on I/O error.
// !caps: (!fs-ro !try)
func xalReadInput(path string) any {
	result := xaTry(
		func() any {
			return readFile(path)
		},
	)
	if alEq(alAt(result, 0), alSym("ok")) {
		return alAt(result, 1)
	} else {
		return nil
	}
}

// Stat and read a non-directory file without !try for worker actor contexts.
// !caps: !fs-ro
func xalReadInputNotry(path string) any {
	st := sysStat(path)
	if ((st == nil) || alTruthy(nth(3, st))) {
		return nil
	} else {
		return readFile(path)
	}
}

// Stat, read, and SHA-256 hash a worker's assigned batch of source files off the main heap.
// !caps: (!fs-ro !try)
func xalHashBatchLoop(items []XalIntstrpair, acc XalVeclist) []any {
	if (items == nil) {
		return []any{alSym("ok"), reverse(acc)}
	} else {
		it := alHead(items)
		idx := alHead(it)
		p := alTail(it)
		st := xalStatQuiet(p)
		if (st == nil) {
			return []any{alSym("err"), alCat("Source file not found or inaccessible: ", p)}
		} else {
			sz := alHead(st)
			mt := alHead(alTail(st))
			src := xalReadInput(p)
			if (src == nil) {
				return []any{alSym("err"), alCat("Cannot read source file: ", p)}
			} else {
				return xalHashBatchLoop(alTail(items), alCons([]any{idx, p, sz, mt, xalHash16(src)}, acc))
			}
		}
	}
}

// Actor worker entrypoint that hashes a batch of source files and replies to the coordinator.
// !caps: (!fs-ro !actors !try)
func xalHashWorkerFn(parent AlPid[any], batch []XalIntstrpair) any {
	return send(parent, xalHashBatchLoop(batch, nil))
}

// Prepend an item into bucket bi of a round-robin worker batch vector.
func xalBucketAdd[A any](bvec [][]A, bi int64, item A) [][]A {
	return alNarrow[[][]A](alPut(bvec, bi, alCons(item, alAt(bvec, bi))))
}

// Partition manifest paths round-robin across nw worker buckets for parallel content hashing.
func xalSplitBatchesLoop(paths XalStrlist, idx int64, nw int64, bvec [][]XalIntstrpair) []any {
	result := func() []any {
		if (paths == nil) {
			return bvec
		} else {
			bi := alMod(idx, nw)
			return xalSplitBatchesLoop(
				alTail(paths),
				alWrap((idx + 1)),
				nw,
				xalBucketAdd(bvec, bi, alCons(idx, alHead(paths))),
			)
		}
	}()
	alAssert(alTruthy([]any{xalIntstrpair}), "ensures")
	return result
}

// Allocate a vector of n nil slots to hold worker job buckets.
func xalMakeNilVecLoop(n int64, acc [][]XalIntstrpair) []any {
	result := func() []any {
		if (n <= 0) {
			return alApply(vec, acc)
		} else {
			return xalMakeNilVecLoop(alWrap((n - 1)), alCons(nil, acc))
		}
	}()
	alAssert(alTruthy([]any{xalIntstrpair}), "ensures")
	return result
}

// Spawn one content-hashing actor per populated bucket.
// !caps: (!fs-ro !actors !try)
func xalSpawnHashBatches(bvec [][]XalIntstrpair, i int64, nw int64, parent AlPid[any]) any {
	if (i >= nw) {
		return nil
	} else {
		spawn(xalHashWorkerFn, []any{parent, reverse(alAt(bvec, i))})
		return xalSpawnHashBatches(bvec, alWrap((i + 1)), nw, parent)
	}
}

// Merge a worker's returned (idx, path, size, mtime, hash16) records into the index map.
func xalInsertHashBatch(ents XalVeclist, hmap XalIdxvecmap) XalIdxvecmap {
	if (ents == nil) {
		return hmap
	} else {
		e := alHead(ents)
		return xalInsertHashBatch(alTail(ents), alPut(hmap, alAt(e, 0), e))
	}
}

// Collect results from all spawned hashing workers, preserving the first I/O error if any.
// !caps: !actors
func xalRecvHashBatches(rem int64, hmap XalIdxvecmap, firstErr any) (any, any) {
	if (rem <= 0) {
		return hmap, firstErr
	} else {
		res := func() any {
			__xar_msg := alRecv() // recv-match
			if (alIsVec(__xar_msg) && (alLen(__xar_msg) == 2) && (alAt(__xar_msg, 0) == alSym("err")) && true) {
				msg := alAt(__xar_msg, 1)
				_ = msg
				return alCons(nil, msg)
			}
			if (alIsVec(__xar_msg) && (alLen(__xar_msg) == 2) && (alAt(__xar_msg, 0) == alSym("ok")) && true) {
				items := alAt(__xar_msg, 1)
				_ = items
				return alCons(true, items)
			}
			return nil
		}()
		if alTruthy(alHead(res)) {
			return xalRecvHashBatches(alWrap((rem - 1)), xalInsertHashBatch(alTail(res), hmap), firstErr)
		} else {
			return xalRecvHashBatches(alWrap((rem - 1)), hmap, alOr(firstErr, func() any { return alTail(res) }))
		}
	}
}

// Reconstruct the manifest-ordered fstats list from the index-keyed hash result map.
func xalCollectOrderedFstats(hmap XalIdxvecmap, i int64, n int64, acc XalVeclist) XalVeclist {
	if (i >= n) {
		return reverse(acc)
	} else {
		return xalCollectOrderedFstats(hmap, alWrap((i + 1)), n, alCons(alGet(hmap, i), acc))
	}
}

// Stat, read, and SHA-256 hash manifest source files sequentially, retaining in-memory sources up to 4 MiB total.
// !caps: (!fs-ro !try)
func xalHashSeqFstatsSrcs(paths XalStrlist, idx int64, acc XalVeclist, srcMap any, totSz int64) (any, any, any) {
	if (paths == nil) {
		return reverse(acc), srcMap, nil
	} else {
		p := alHead(paths)
		st := xalStatQuiet(p)
		if (st == nil) {
			return nil, nil, alCat("Source file not found or inaccessible: ", p)
		} else {
			sz := alHead(st)
			mt := alHead(alTail(st))
			src := xalReadInput(p)
			if (src == nil) {
				return nil, nil, alCat("Cannot read source file: ", p)
			} else {
				ntot := alWrap((totSz + alLen(src)))
				nsmap := func() any { if ((!(srcMap == nil)) && (ntot <= 4194304)) { return alPut(srcMap, idx, src) }; return nil }()
				return xalHashSeqFstatsSrcs(
					alTail(paths),
					alWrap((idx + 1)),
					alCons([]any{idx, p, sz, mt, xalHash16(src)}, acc),
					nsmap,
					ntot,
				)
			}
		}
	}
}

// Estimate source work without reading bytes; an inconclusive stat keeps the existing parallel path.
// local
// !caps: (!fs-ro !try)
func xalSourceWorkAtLeastP(paths XalStrlist, remaining int64) bool {
	if (paths == nil) {
		return nil
	} else {
		st := xalStatQuiet(alHead(paths))
		if ((st == nil) || (alHead(st) >= remaining)) {
			return true
		} else {
			return xalSourceWorkAtLeastP(alTail(paths), alWrap((remaining - alHead(st))))
		}
	}
}

// Keep low-volume sources in RAM to avoid reading and hashing them again after a plan miss.
// !caps: (!fs-ro !actors !try)
func xalHashAllSourcesWithSrcs(paths XalStrlist, workers int64) (any, any, any) {
	n := xalListLen(paths)
	if ((workers <= 1) ||
		(n < 16) ||
		((n <= 64) && (!(alTruthy(xalSourceWorkAtLeastP(paths, 1048576)))))) {
		return xalHashSeqFstatsSrcs(paths, 0, nil, map[any]any{}, 0)
	} else {
		nw := xalMin2(workers, n)
		bvec := xalSplitBatchesLoop(paths, 0, nw, xalMakeNilVecLoop(nw, nil))
		xalSpawnHashBatches(bvec, 0, nw, self())
		hmap, err := xalRecvHashBatches(nw, map[any]any{}, nil)
		if alTruthy(err) {
			return nil, nil, err
		} else {
			return xalCollectOrderedFstats(hmap, 0, n, nil), nil, nil
		}
	}
}

// 8a2. Parallel Signature Scanning (workers read their own file path, zero main-heap src garbage!)
// Re-read a source file under xa-try and verify its SHA-256 still matches the pre-hashed expected digest (TOCTOU guard).
// !caps: (!fs-ro !try)
func xalReadMatchingSource(path string, expected string) any {
	source := xalReadInput(path)
	if (alTruthy(source) && alEqual(xalHash16(source), expected)) {
		return source
	} else {
		return nil
	}
}

// Re-read a source file without !try and verify its SHA-256 matches the expected digest (TOCTOU guard).
// !caps: !fs-ro
func xalReadMatchingSourceNotry(path string, expected string) any {
	source := xalReadInputNotry(path)
	if (alTruthy(source) && alEqual(xalHash16(source), expected)) {
		return source
	} else {
		return nil
	}
}

// Verify a job's source file has not changed (or reuse pre-verified src-map entry) and run the signature scanner.
// !caps: (!fs-ro !try)
func xalScanMatchingSourceWith(job any, srcMap any) any {
	cached := func() any { if alTruthy(srcMap) { return alGet(srcMap, alAt(job, 0)) }; return nil }()
	source := alOr(cached, func() any { return xalReadMatchingSource(alAt(job, 1), alAt(job, 4)) })
	if (source == nil) {
		return nil
	} else {
		return xalScanSummary(source, alAt(job, 2), alAt(job, 3), alAt(job, 4))
	}
}

// Verify a job's source file has not changed and run the signature scanner to build its XSG8 summary.
// !caps: (!fs-ro !try)
func xalScanMatchingSource(job []any) any {
	return xalScanMatchingSourceWith(job, nil)
}

// Actor worker loop receiving signature-scan jobs and replying with scanned summaries until nil shutdown.
// !caps: (!fs-ro !actors !try)
func xalScanWorkerLoop(parent AlPid[any]) any {
	cont := func() any {
		__xar_msg := alRecv() // recv-match
		if (__xar_msg == nil) {
			return nil
		}
		job := __xar_msg
		_ = job
		send(parent, []any{alSym("ok"), self(), alAt(job, 0), xalScanMatchingSource(job)})
		return true
	}()
	if alTruthy(cont) {
		return xalScanWorkerLoop(parent)
	} else {
		return nil
	}
}

// Coordinator loop feeding signature-scan misses to workers and collecting indexed scan results.
// !caps: !actors
func xalScanPoolLoop(remJobs XalVeclist, pending int64, resMap map[int64]any) map[int64]any {
	if (pending <= 0) {
		return resMap
	} else {
		msg := func() any {
			__xar_msg := alRecv() // recv-match
			if (alIsVec(__xar_msg) && (alLen(__xar_msg) == 4) && (alAt(__xar_msg, 0) == alSym("ok")) && true && true && true) {
				wpid := alAt(__xar_msg, 1)
				_ = wpid
				idx := alAt(__xar_msg, 2)
				_ = idx
				sum := alAt(__xar_msg, 3)
				_ = sum
				return []any{wpid, idx, sum}
			}
			return nil
		}()
		wpid := alAt(msg, 0)
		idx := alAt(msg, 1)
		sum := alAt(msg, 2)
		nmap := alPut(resMap, idx, sum)
		if (remJobs == nil) {
			send(wpid, nil)
			return xalScanPoolLoop(nil, alWrap((pending - 1)), nmap)
		} else {
			send(wpid, alHead(remJobs))
			return xalScanPoolLoop(alTail(remJobs), pending, nmap)
		}
	}
}

// Scan signature-cache misses sequentially, reusing in-memory src-map entries when available.
// !caps: (!fs-ro !try)
func xalRunScanSeqWith(misses XalVeclist, srcMap any, acc map[int64]any) map[int64]any {
	if (misses == nil) {
		return acc
	} else {
		job := alHead(misses)
		sum := xalScanMatchingSourceWith(job, srcMap)
		return xalRunScanSeqWith(alTail(misses), srcMap, alPut(acc, alAt(job, 0), sum))
	}
}

// Spawn n actor workers for parallel Lisp signature scanning.
// !caps: (!fs-ro !actors !try)
func xalSpawnScanWorkers(parent AlPid[any], n int64, acc []AlPid[any]) []AlPid[any] {
	if (n <= 0) {
		return acc
	} else {
		return xalSpawnScanWorkers(
			parent,
			alWrap((n - 1)),
			alCons(spawn(xalScanWorkerLoop, []any{parent}), acc),
		)
	}
}

// Scan all signature-cache misses sequentially (when src-map is available or small) or via an LPT-sorted actor pool.
// !caps: (!fs-ro !actors !try)
func xalRunScanMissesWith(misses XalVeclist, workers int64, srcMap any) map[int64]any {
	if (misses == nil) {
		return map[int64]any{}
	} else if ((!(srcMap == nil)) || (workers <= 1) || (alTail(misses) == nil)) {
		return xalRunScanSeqWith(misses, srcMap, map[any]any{})
	} else {
		sorted := xalSortVdesc(misses, 2)
		nw := xalMin2(workers, xalListLen(sorted))
		pids := xalSpawnScanWorkers(self(), nw, nil)
		rem, pend := xalDispatchInit(pids, sorted, 0)
		return xalScanPoolLoop(rem, pend, map[any]any{})
	}
}

// 8b. Parallel XAO Compilation (sys-exec -> parse XAO1 -> encode XAO7 -> atomic write)
// Return the last maxn bytes of compiler stdout/stderr for concise error diagnostics.
func xalTailStr(s string, maxn int64) string {
	n := alLen(s)
	if (n <= maxn) {
		return s
	} else {
		return alSub(s, alWrap((n - maxn)), n)
	}
}

// Map an XAO1 text compiler entrypoint name to its direct binary XAO7 counterpart.
func xalXao6EntryName(fn string) any {
	if alEqual(fn, "xa-compile-xao-a64") {
		return "xa-compile-xao7-a64"
	} else if alEqual(fn, "xa-compile-xao-air-x64") {
		return "xa-compile-xao7-air-x64"
	} else if alEqual(fn, "xa-compile-xao-a64-xme") {
		return "xa-compile-xao7-a64-xme"
	} else if alEqual(fn, "xa-compile-xao-air-x64-xme") {
		return "xa-compile-xao7-air-x64-xme"
	} else if alEqual(fn, "xa-compile-stdlib-xao-a64") {
		return "xa-compile-stdlib-xao7-a64"
	} else if alEqual(fn, "xa-compile-stdlib-xao-air-x64") {
		return "xa-compile-stdlib-xao7-air-x64"
	} else if alEqual(fn, "xa-compile-rt-xao-a64") {
		return "xa-compile-rt-xao7-a64"
	} else if alEqual(fn, "xa-compile-rt-xao-air-x64") {
		return "xa-compile-rt-xao7-air-x64"
	} else if alEqual(fn, "xa-compile-rt-acr-xao-air-x64") {
		return "xa-compile-rt-acr-xao7-air-x64"
	} else {
		return nil
	}
}

// Return whether a compiler argv token consumes the following argument as its value.
// local
func xalXao6ValFlagP(a string) bool {
	return (alEqual(a, "--arg") ||
		alEqual(a, "--args") ||
		alEqual(a, "--int-arg") ||
		alEqual(a, "--file-arg") ||
		alEqual(a, "--file-arg2") ||
		alEqual(a, "--aln-file-arg") ||
		alEqual(a, "--aln-manifest") ||
		alEqual(a, "--out") ||
		alEqual(a, "--out-elf") ||
		alEqual(a, "--out-elf-hex") ||
		alEqual(a, "--out-elf-raw") ||
		alEqual(a, "--jit-aln") ||
		alEqual(a, "--gc-size") ||
		alEqual(a, "--gc-thresh") ||
		alEqual(a, "-s") ||
		alEqual(a, "--bench"))
}

// Scan compiler argv tokens after argv[0] for `--call <fn>` and rewrite `<fn>` to its direct XAO7 entrypoint.
// local
func xalXao6CmdLoop(args XalStrlist, revPfx XalStrlist) XalStrlist {
	if (args == nil) {
		return nil
	} else {
		a := alHead(args)
		rest := alTail(args)
		if alEqual(a, "--") {
			return nil
		} else if (alEqual(a, "--call") && pairp(rest)) {
			x6 := xalXao6EntryName(alHead(rest))
			if alTruthy(x6) {
				return append(reverse(revPfx), alCons("--call", alCons(x6, alTail(rest))))
			} else {
				panic("non-exhaustive")
			}
		} else if (alTruthy(xalXao6ValFlagP(a)) && pairp(rest)) {
			return xalXao6CmdLoop(alTail(rest), alCons(alHead(rest), alCons(a, revPfx)))
		} else {
			return xalXao6CmdLoop(rest, alCons(a, revPfx))
		}
	}
}

// Rewrite a compiler argv list to try the direct binary XAO7 entrypoint when available.
func xalXao6Cmd(cmd XalStrlist) XalStrlist {
	if (pairp(cmd) == nil) {
		return nil
	} else {
		tail := xalXao6CmdLoop(alTail(cmd), nil)
		if alTruthy(tail) {
			return alCons(alHead(cmd), tail)
		} else {
			panic("non-exhaustive")
		}
	}
}

// Detect an 'Unknown exported/--call function' error indicating an older compiler lacking direct XAO7 entrypoints.
func xalXao6MissingErrP(outS string, errS string) bool {
	return ((stringFind(errS, "Unknown exported function", 0) >= 0) ||
		(stringFind(outS, "Unknown exported function", 0) >= 0) ||
		(stringFind(errS, "Unknown --call function", 0) >= 0) ||
		(stringFind(outS, "Unknown --call function", 0) >= 0))
}

// Execute the compiler to emit an object file, preferring direct XAO7 with automatic fallback to XAO1.
// `dd` lists the compiler flags passed after `--` (`--verify-ir`, `--fp-contract=fast`).
// !caps: (!io !fs !exec)
func xalCompileOneXaoExec(cmd XalStrlist, tmpXao1 string, dd XalStrlist) any {
	tail := append(
		[]any{"--raw", "--out", tmpXao1},
		func() any { if (dd == nil) { return nil }; return alCons("--", dd) }(),
	)
	x6Cmd := xalXao6Cmd(cmd)
	if (x6Cmd == nil) {
		return sysExec(append(cmd, tail), "")
	} else {
		r6 := sysExec(append(x6Cmd, tail), "")
		rc6 := alHead(r6)
		if (rc6 == 0) {
			return r6
		} else if alTruthy(xalXao6MissingErrP(alHead(alTail(r6)), nth(2, r6))) {
			sysUnlink(tmpXao1)
			return sysExec(append(cmd, tail), "")
		} else {
			return r6
		}
	}
}

// Invoke the compiler into a temp file, convert XAO1 to XAO7 if needed, and atomically write an HMAC-signed .xao2.
// !caps: (!io !fs !exec)
func xalCompileOneXaoNt(cmd XalStrlist, outXao2 string, label string, cacheDir string, tag string, key string, ts string) any {
	return xalCompileOneXaoMode(cmd, outXao2, label, cacheDir, tag, key, ts, nil)
}

// Compile and authenticate a cache object under the job's explicit compiler flags `dd` (passed after `--`).
// local
// !caps: (!io !fs !exec)
func xalCompileOneXaoMode(cmd XalStrlist, outXao2 string, label string, cacheDir string, tag string, key string, ts string, dd XalStrlist) any {
	tmpXao1 := xalPathJoin(cacheDir, alCat(".tmp_x1_", tag, "_", ts, ".xao"))
	res := xalCompileOneXaoExec(cmd, tmpXao1, dd)
	rc := alHead(res)
	outS := alHead(alTail(res))
	errS := nth(2, res)
	if (!(rc == 0)) {
		sysUnlink(tmpXao1)
		return bytesConcat(
			[]any{
				"Compiler failed for ",
				label,
				" (rc=",
				alStr(rc),
				"):\nstdout: ",
				xalTailStr(outS, 800),
				"\nstderr: ",
				xalTailStr(errS, 800),
			},
		)
	} else {
		st := sysStat(tmpXao1)
		if ((st == nil) || (alHead(st) <= 0)) {
			sysUnlink(tmpXao1)
			return alCat("Compiler produced empty .xao for ", label)
		} else {
			raw := readFile(tmpXao1)
			if (((alLen(raw) >= 92) && alTruthy(stringEqAt(raw, 0, "XAO7"))) || alTruthy(xalT18cXao8P(raw))) {
				xalDecodeXao2(raw)
				if (alTruthy(sysRename(tmpXao1, outXao2)) &&
					alTruthy(xalAtomicWriteTs(
						hmacSha256(key, xalMacMsg(outXao2, raw)),
						xalMacPath(outXao2),
						384,
						alCat(tag, "m"),
						ts,
					))) {
					return nil
				} else {
					sysUnlink(tmpXao1)
					return alCat("Failed writing XAO2 for ", label)
				}
			} else {
				sysUnlink(tmpXao1)
				obj, perr := xalParseXao1(raw)
				if alTruthy(perr) {
					return alCat("Failed parsing XAO1 for ", label, ": ", perr)
				} else {
					x2 := xalEncodeXao2(obj)
					if alTruthy(xalAtomicWriteAuthTs(key, x2, outXao2, 420, tag, ts)) {
						return nil
					} else {
						return alCat("Failed writing XAO2 for ", label)
					}
				}
			}
		}
	}
}

// Compile job vec (7 slots): #(kind arg1 arg2 arg3 arg4 out-xao2 sort-size)
// Execute an 'iface' job: TOCTOU-verify source, run xa-xao-iface (or, when slot 3 carries phase-2 sibling
// `(xif-meta ...)` items, xa-xao-iface-with), and atomically write an HMAC-signed .xif file.
// !caps: (!io !fs !exec)
func xalExecIfaceJobNt(job []any, ts string) any {
	comp := alAt(job, 1)
	srcPath := alAt(job, 2)
	items := alAt(job, 3)
	meta := alAt(job, 4)
	out := alAt(job, 5)
	cdir := alAt(meta, 0)
	idx := alAt(meta, 1)
	origPath := alVecGetOr(meta, 3, srcPath)
	source := xalReadMatchingSourceNotry(srcPath, alAt(meta, 2))
	suffix := alCat("i", alStr(idx), "_", ts, ".aln")
	srcTmp := xalPathJoin(cdir, alCat(".tmp_isrc_", suffix))
	itmTmp := xalPathJoin(cdir, alCat(".tmp_iitm_", suffix))
	outTmp := xalPathJoin(cdir, alCat(".tmp_xif_", suffix))
	if (source == nil) {
		return alCat("Source changed during XAO build: ", origPath)
	} else {
		bytesWriteFile(source, srcTmp, 420)
		if alTruthy(items) {
			bytesWriteFile(items, itmTmp, 420)
		}
		argv := func() any {
			if alTruthy(items) {
				return []any{
					comp,
					"--call",
					xalXmeCallFn("xa-xao-iface-with", srcPath),
					"--aln-file-arg",
					srcTmp,
					"--aln-file-arg",
					itmTmp,
					"--raw",
					"--out",
					outTmp,
				}
			} else {
				return []any{
					comp,
					"--call",
					xalXmeCallFn("xa-xao-iface", srcPath),
					"--aln-file-arg",
					srcTmp,
					"--raw",
					"--out",
					outTmp,
				}
			}
		}()
		res := sysExec(argv, "")
		rc := alHead(res)
		sysUnlink(srcTmp)
		if alTruthy(items) {
			sysUnlink(itmTmp)
		}
		if (!(rc == 0)) {
			sysUnlink(outTmp)
			return bytesConcat(
				[]any{
					"Compiler failed for ",
					origPath,
					" (interface, rc=",
					alStr(rc),
					"):\nstdout: ",
					xalTailStr(alHead(alTail(res)), 800),
					"\nstderr: ",
					xalTailStr(nth(2, res), 800),
				},
			)
		} else {
			st := sysStat(outTmp)
			if ((st == nil) || (alHead(st) <= 0)) {
				sysUnlink(outTmp)
				return alCat("Compiler produced empty interface for ", origPath)
			} else {
				txt := readFile(outTmp)
				sysUnlink(outTmp)
				_, perr := xalXifParse(txt)
				if alTruthy(perr) {
					return alCat("Compiler produced malformed interface for ", origPath, ": ", perr)
				} else if alTruthy(xalAtomicWriteAuthTs(alAt(job, 7), txt, out, 420, alCat("xif", alStr(idx)), ts)) {
					return nil
				} else {
					return alCat("Failed writing interface for ", origPath)
				}
			}
		}
	}
}

// Execute an 'mexp' job: verify source and HMAC-authenticated macro prelude, run xa-xao-expand-unit, and cache .xme.
// !caps: (!io !fs !exec)
func xalExecMexpJobNt(job []any, ts string) any {
	comp := alAt(job, 1)
	srcPath := alAt(job, 2)
	prePath := alAt(job, 3)
	meta := alAt(job, 4)
	out := alAt(job, 5)
	secret := alAt(job, 7)
	cdir := alAt(meta, 0)
	idx := alAt(meta, 1)
	srcH16 := alAt(meta, 2)
	srcSha := alAt(meta, 3)
	preSha := alAt(meta, 4)
	compKey := alAt(meta, 5)
	source := xalReadMatchingSourceNotry(srcPath, srcH16)
	preSrc := xalReadAuthenticNotry(secret, prePath)
	suffix := alCat("m", alStr(idx), "_", ts, ".aln")
	srcTmp := xalPathJoin(cdir, alCat(".tmp_msrc_", suffix))
	preTmp := xalPathJoin(cdir, alCat(".tmp_mpre_", suffix))
	outTmp := xalPathJoin(cdir, alCat(".tmp_xme_", suffix))
	if ((source == nil) || (!(alEqual(xalSha256Hex(source), srcSha)))) {
		return alCat("Source changed during XAO build: ", srcPath)
	} else if ((preSrc == nil) || (!(alEqual(xalSha256MultiHex([]any{compKey, "xmac2", preSrc}), preSha)))) {
		return alCat("Macro prelude authentication failed: ", prePath)
	} else {
		bytesWriteFile(source, srcTmp, 420)
		bytesWriteFile(preSrc, preTmp, 420)
		res := sysExec(
			[]any{
				comp,
				"--call",
				"xa-xao-expand-unit-xme",
				"--aln-file-arg",
				srcTmp,
				"--aln-file-arg",
				preTmp,
				"--arg",
				alStr(idx),
				"--raw",
				"--out",
				outTmp,
			},
			"",
		)
		rc := alHead(res)
		sysUnlink(srcTmp)
		sysUnlink(preTmp)
		if (!(rc == 0)) {
			sysUnlink(outTmp)
			return bytesConcat(
				[]any{
					"Compiler failed for ",
					srcPath,
					" (macro expansion, rc=",
					alStr(rc),
					"):\nstdout: ",
					xalTailStr(alHead(alTail(res)), 800),
					"\nstderr: ",
					xalTailStr(nth(2, res), 800),
				},
			)
		} else {
			st := sysStat(outTmp)
			if ((st == nil) || (alHead(st) < 0)) {
				sysUnlink(outTmp)
				return alCat("Compiler produced no macro expansion output for ", srcPath)
			} else {
				txt := func() any { if (alHead(st) == 0) { return "" }; return readFile(outTmp) }()
				sysUnlink(outTmp)
				if ((xalParseXmeMeta(txt) == nil) || (!(alEq(alAt(tryParseLisp(txt), 0), alSym("ok"))))) {
					return alCat("Compiler produced malformed macro expansion for ", srcPath)
				} else if alTruthy(xalAtomicWriteAuthTs(secret, txt, out, 420, alCat("xme", alStr(idx)), ts)) {
					return nil
				} else {
					return alCat("Failed writing macro expansion for ", srcPath)
				}
			}
		}
	}
}

// Encode verification and float contraction in the compiler build mode used by both cache keys and worker jobs; the
// `+fp-contract=fast` suffix mirrors the compiler's xa-xao-fp-contract-key and is absent for the default (off).
func xalCompilerBuildMode(tcMode string, verifyIr bool, fpc string) string {
	m := func() any { if alTruthy(verifyIr) { return alCat(tcMode, "+verify-ir") }; return tcMode }()
	if alEqual(fpc, "fast") {
		return alCat(m, "+fp-contract=fast")
	} else {
		return m
	}
}

// Append `+a64-lse` or `+no-a64-lse` onto a compiler build mode when an AArch64 LSE override is active.
func xalCompilerBuildModeLse(mode string, lse string) string {
	if alEqual(lse, "on") {
		return alCat(mode, "+a64-lse")
	} else if alEqual(lse, "off") {
		return alCat(mode, "+no-a64-lse")
	} else {
		return mode
	}
}

// Append `+a64-dotprod` or `+no-a64-dotprod` onto a compiler build mode when an AArch64 dotprod override is active.
func xalCompilerBuildModeDp(mode string, dp string) string {
	if alEqual(dp, "on") {
		return alCat(mode, "+a64-dotprod")
	} else if alEqual(dp, "off") {
		return alCat(mode, "+no-a64-dotprod")
	} else {
		return mode
	}
}

// Detect the verification suffix in an internally constructed compiler build mode.
func xalVerifyIrModeP(mode string) bool {
	return (stringFind(mode, "+verify-ir", 0) >= 0)
}

// Recover the typecheck mode (the text before the first `+` suffix) from an internally constructed build mode.
// local
func xalBuildTcMode(mode string) string {
	i := stringFind(mode, "+", 0)
	if (i < 0) {
		return mode
	} else {
		return alSub(mode, 0, i)
	}
}

// Compiler flags after `--` that a user-unit or stdlib job of build mode `mode` forwards (`--verify-ir`, `--fp-contract=fast`, `-O2`, `--acr`/`--acr-coop`).
// local
func xalBuildDdFlags(mode string) XalStrlist {
	return xalBuildDdFlagsExt(mode)
}

// Execute a base (_runtime/_stdlib) or user-unit XAO compilation job with TOCTOU-checked temp inputs.
// !caps: (!io !fs !exec)
func xalExecCompileJobXaoNt(job []any, ts string) any {
	kind := alAt(job, 0)
	comp := alAt(job, 1)
	outXao2 := alAt(job, 5)
	if alEq(kind, alSym("base")) {
		callFn := alAt(job, 2)
		label := alAt(job, 3)
		cdir := alAt(job, 4)
		bmode := alVecGetOr(job, 8, nil)
		dd := func() any {
			if stringp(bmode) {
				return xalBuildDdFlagsExt(bmode)
			} else if alTruthy(bmode) {
				return []any{"--verify-ir"}
			} else {
				return nil
			}
		}()
		return xalCompileOneXaoMode(
			[]any{comp, "--call", callFn},
			outXao2,
			label,
			cdir,
			label,
			alAt(job, 7),
			ts,
			dd,
		)
	} else {
		srcPath := alAt(job, 2)
		objId := alAt(job, 3)
		meta := alAt(job, 4)
		stem := alAt(meta, 0)
		extB := alAt(meta, 1)
		cdir := alAt(meta, 2)
		idx := alAt(meta, 3)
		origPath := alVecGetOr(meta, 5, srcPath)
		modeTag := alVecGetOr(meta, 6, nil)
		mode := alVecGetOr(meta, 7, "")
		tcMode := xalBuildTcMode(mode)
		callFn := xalXmeCallFn(
			func() any {
				if (alEq(modeTag, true) || alEqual(modeTag, "aarch64-linux")) {
					return "xa-compile-xao-a64"
				} else {
					return "xa-compile-xao-air-x64"
				}
			}(),
			srcPath,
		)
		source := xalReadMatchingSourceNotry(srcPath, alAt(meta, 4))
		tag := alCat("u", alStr(idx))
		suffix := alCat(tag, "_", ts, "_", objId, stem, ".aln")
		extTmp := xalPathJoin(cdir, alCat(".tmp_ext_", suffix))
		srcTmp := xalPathJoin(cdir, alCat(".tmp_source_", suffix))
		tcArgv := func() any {
			if alEqual(tcMode, "strict") {
				return []any{
					comp,
					"--call",
					callFn,
					"--strict-types",
					"--aln-file-arg",
					srcTmp,
					"--arg",
					objId,
					"--aln-file-arg",
					extTmp,
				}
			} else if alEqual(tcMode, "notc") {
				return []any{
					comp,
					"--call",
					callFn,
					"--no-typecheck",
					"--aln-file-arg",
					srcTmp,
					"--arg",
					objId,
					"--aln-file-arg",
					extTmp,
				}
			} else {
				return []any{
					comp,
					"--call",
					callFn,
					"--aln-file-arg",
					srcTmp,
					"--arg",
					objId,
					"--aln-file-arg",
					extTmp,
				}
			}
		}()
		if (source == nil) {
			return alCat("Source changed during XAO build: ", origPath)
		} else {
			bytesWriteFile(extB, extTmp, 420)
			bytesWriteFile(source, srcTmp, 420)
			err := xalCompileOneXaoMode(
				tcArgv,
				outXao2,
				alCat(stem, " (", origPath, ")"),
				cdir,
				tag,
				alAt(job, 7),
				ts,
				xalBuildDdFlags(mode),
			)
			sysUnlink(extTmp)
			sysUnlink(srcTmp)
			return err
		}
	}
}

// Unlink any leftover temporary data or .mac sidecar files from an aborted atomic cache write.
// !caps: !fs
func xalCleanupAtomicTmps(outPath string, tag string, ts string) any {
	dir := xalPathDirname(outPath)
	base := xalPathBasename(outPath)
	mpath := xalMacPath(outPath)
	mdir := xalPathDirname(mpath)
	mbase := xalPathBasename(mpath)
	sysUnlink(xalPathJoin(dir, alCat(".tmp_", tag, "_", ts, "_", base)))
	sysUnlink(xalPathJoin(mdir, alCat(".tmp_", tag, "m_", ts, "_", mbase)))
	return nil
}

// Clean up all temporary input/output/atomic files created by a failed or aborted compile/iface/mexp job.
// !caps: !fs
func xalCleanupJobTmps(job []any, ts string) any {
	kind := alAt(job, 0)
	out := alAt(job, 5)
	if alEq(kind, alSym("iface")) {
		meta := alAt(job, 4)
		cdir := alAt(meta, 0)
		idx := alAt(meta, 1)
		suffix := alCat("i", alStr(idx), "_", ts, ".aln")
		sysUnlink(xalPathJoin(cdir, alCat(".tmp_isrc_", suffix)))
		sysUnlink(xalPathJoin(cdir, alCat(".tmp_iitm_", suffix)))
		sysUnlink(xalPathJoin(cdir, alCat(".tmp_xif_", suffix)))
		return xalCleanupAtomicTmps(out, alCat("xif", alStr(idx)), ts)
	} else if alEq(kind, alSym("mexp")) {
		meta := alAt(job, 4)
		cdir := alAt(meta, 0)
		idx := alAt(meta, 1)
		suffix := alCat("m", alStr(idx), "_", ts, ".aln")
		sysUnlink(xalPathJoin(cdir, alCat(".tmp_msrc_", suffix)))
		sysUnlink(xalPathJoin(cdir, alCat(".tmp_mpre_", suffix)))
		sysUnlink(xalPathJoin(cdir, alCat(".tmp_xme_", suffix)))
		return xalCleanupAtomicTmps(out, alCat("xme", alStr(idx)), ts)
	} else if alEq(kind, alSym("upre")) {
		return xalCleanupUpreTmps(job, ts)
	} else if alEq(kind, alSym("base")) {
		label := alAt(job, 3)
		cdir := alAt(job, 4)
		sysUnlink(xalPathJoin(cdir, alCat(".tmp_x1_", label, "_", ts, ".xao")))
		return xalCleanupAtomicTmps(out, label, ts)
	} else {
		objId := alAt(job, 3)
		meta := alAt(job, 4)
		stem := alAt(meta, 0)
		cdir := alAt(meta, 2)
		idx := alAt(meta, 3)
		tag := alCat("u", alStr(idx))
		suffix := alCat(tag, "_", ts, "_", objId, stem, ".aln")
		sysUnlink(xalPathJoin(cdir, alCat(".tmp_ext_", suffix)))
		sysUnlink(xalPathJoin(cdir, alCat(".tmp_source_", suffix)))
		sysUnlink(xalPathJoin(cdir, alCat(".tmp_x1_", tag, "_", ts, ".xao")))
		return xalCleanupAtomicTmps(out, tag, ts)
	}
}

// Dispatch a tagged compile job ('iface, 'mexp, 'upre, 'base, or 'user) without !try.
// !caps: (!io !fs !exec)
func xalExecCompileJobNt(job []any, ts string) any {
	if alEq(alAt(job, 0), alSym("iface")) {
		return xalExecIfaceJobNt(job, ts)
	} else if alEq(alAt(job, 0), alSym("mexp")) {
		return xalExecMexpJobNt(job, ts)
	} else if alEq(alAt(job, 0), alSym("upre")) {
		return xalExecUpreJobNt(job, ts)
	} else {
		return xalExecCompileJobXaoNt(job, ts)
	}
}

// Run a compile job under xa-try, cleaning up all temporary files if an exception occurs.
// !caps: (!io !fs !exec !try)
func xalExecCompileJob(job []any) any {
	ts := alStr(sysTimeNs())
	tr := xaTry(
		func() any {
			return xalExecCompileJobNt(job, ts)
		},
	)
	if alEq(alAt(tr, 0), alSym("ok")) {
		return alAt(tr, 1)
	} else {
		xalCleanupJobTmps(job, ts)
		return alAt(tr, 1)
	}
}

// Actor worker loop executing compile/iface/mexp jobs under xa-try and reporting ok/err until nil shutdown.
// !caps: (!io !fs !exec !actors !try)
func xalCompWorkerLoop(parent AlPid[any]) any {
	cont := func() any {
		__xar_msg := alRecv() // recv-match
		if (__xar_msg == nil) {
			return nil
		}
		job := __xar_msg
		_ = job
		ts := alStr(sysTimeNs())
		tr := xaTry(
			func() any {
				return xalExecCompileJobNt(job, ts)
			},
		)
		err := func() any {
			if alEq(alAt(tr, 0), alSym("ok")) {
				return alAt(tr, 1)
			} else {
				xalCleanupJobTmps(job, ts)
				return alAt(tr, 1)
			}
		}()
		if alTruthy(err) {
			send(parent, []any{alSym("err"), self(), err})
		} else {
			send(parent, []any{alSym("ok"), self(), nil})
		}
		return true
	}()
	if alTruthy(cont) {
		return xalCompWorkerLoop(parent)
	} else {
		return nil
	}
}

// Coordinator loop feeding compile jobs to workers and stopping dispatch on the first error while draining in-flight jobs.
// !caps: !actors
func xalCompPoolLoop(remJobs XalVeclist, pending int64, firstErr any) any {
	if (pending <= 0) {
		return firstErr
	} else {
		msg := func() any {
			__xar_msg := alRecv() // recv-match
			if (alIsVec(__xar_msg) && (alLen(__xar_msg) == 3) && (alAt(__xar_msg, 0) == alSym("err")) && true && true) {
				wpid := alAt(__xar_msg, 1)
				_ = wpid
				err := alAt(__xar_msg, 2)
				_ = err
				return alCons(wpid, err)
			}
			if (alIsVec(__xar_msg) && (alLen(__xar_msg) == 3) && (alAt(__xar_msg, 0) == alSym("ok")) && true && true) {
				wpid := alAt(__xar_msg, 1)
				_ = wpid
				_ok := alAt(__xar_msg, 2)
				_ = _ok
				return alCons(wpid, nil)
			}
			return nil
		}()
		wpid := alHead(msg)
		nerr := func() any { if (alTruthy(alTail(msg)) && (firstErr == nil)) { return alTail(msg) }; return firstErr }()
		if ((remJobs == nil) || alTruthy(nerr)) {
			send(wpid, nil)
			return xalCompPoolLoop(remJobs, alWrap((pending - 1)), nerr)
		} else {
			send(wpid, alHead(remJobs))
			return xalCompPoolLoop(alTail(remJobs), pending, nerr)
		}
	}
}

// Execute compile jobs sequentially, stopping on the first error.
// !caps: (!io !fs !exec !try)
func xalRunCompileSeq(jobs XalVeclist) any {
	if (jobs == nil) {
		return nil
	} else {
		err := xalExecCompileJob(alHead(jobs))
		if alTruthy(err) {
			return err
		} else {
			return xalRunCompileSeq(alTail(jobs))
		}
	}
}

// Spawn n actor workers for parallel XAO/interface/macro-expansion compilation.
// !caps: (!io !fs !exec !actors !try)
func xalSpawnCompWorkers(parent AlPid[any], n int64, acc []AlPid[any]) []AlPid[any] {
	if (n <= 0) {
		return acc
	} else {
		return xalSpawnCompWorkers(
			parent,
			alWrap((n - 1)),
			alCons(spawn(xalCompWorkerLoop, []any{parent}), acc),
		)
	}
}

// Run compile jobs sequentially or across an LPT-sorted multicore actor pool.
// !caps: (!io !fs !exec !actors !try)
func xalRunCompileJobs(jobs XalVeclist, workers int64) any {
	if (jobs == nil) {
		return nil
	} else if ((workers <= 1) || (alTail(jobs) == nil)) {
		return xalRunCompileSeq(jobs)
	} else {
		sorted := xalSortVdesc(jobs, 6)
		nw := xalMin2(workers, xalListLen(sorted))
		pids := xalSpawnCompWorkers(self(), nw, nil)
		rem, pend := xalDispatchInit(pids, sorted, 0)
		return xalCompPoolLoop(rem, pend, nil)
	}
}

// 8c. Fast Zero-Copy Direct XAO2 Loading (O(1) per file, zero actor msg copy overhead!)
// Decode cached objects in manifest order, reusing authenticated bytes from a plan-hit list or an incremental path->bytes map.
// !caps: (!fs-ro !try)
func xalLoadXao2SeqMap(key string, paths XalStrlist, verifiedRaws XalStrlist, rawsMap any, acc XalVeclist) (any, any) {
	if (paths == nil) {
		return reverse(acc), nil
	} else {
		p := alHead(paths)
		raw := func() any {
			if alTruthy(verifiedRaws) {
				return alHead(verifiedRaws)
			} else if alTruthy(rawsMap) {
				return alGet(rawsMap, p)
			} else {
				return nil
			}
		}()
		obj, err := func() any { if alTruthy(raw) { return xalDecodeXao2Safe(raw) }; return xalLoadXao2File(key, p) }()
		if alTruthy(err) {
			return nil, err
		} else {
			return xalLoadXao2SeqMap(
				key,
				alTail(paths),
				func() any { if alTruthy(verifiedRaws) { return alTail(verifiedRaws) }; return nil }(),
				rawsMap,
				alCons(obj, acc),
			)
		}
	}
}

// Manifest-level content-verified plan key: hashes comp-key + every (path, src-hash16)
// Return the default x86-64 binary plan cache filename (_plan_v2.bin).
func xalPlanFileName() string {
	return "_plan_v2.bin"
}

// Return the default x86-64 binary signature cache filename (_sigs_v8.bin).
func xalSigFileName() string {
	return "_sigs_v8.bin"
}

// Return the target-qualified binary plan cache filename so x86-64 and AArch64 caches stay isolated.
func xalPlanFileNameFor(target any) string {
	if ((target == nil) || alEqual(target, "x86_64-linux")) {
		return "_plan_v2.bin"
	} else {
		return alCat("_plan_v2_", target, ".bin")
	}
}

// Return the target-qualified binary signature cache filename for the active target architecture.
func xalSigFileNameFor(target any) string {
	if ((target == nil) || alEqual(target, "x86_64-linux")) {
		return "_sigs_v8.bin"
	} else {
		return alCat("_sigs_v8_", target, ".bin")
	}
}

// Single source of truth for the .xao2 cache format version; bump whenever cached object metadata changes
// meaning (CAP_CHECKED bit 9 !ffi and bit 16 did), so every pre-existing cached object and plan misses instead of being reused.
func xalCacheFormatVer() string {
	return "private-xao-v9"
}

// Derive the compiler coherence key by SHA-256 hashing the format tag, target, and SHA-256 of compiler binary bytes (zero 16 MiB copy).
func xalCompilerCacheKey(target string, compBytes string) string {
	return xalHash16Multi([]any{xalCacheFormatVer(), target, sha256(compBytes)})
}

// Derive the compiler coherence key with optional typecheck mode isolation (`""`, `"strict"`, `"notc"`).
func xalCompilerCacheKeyTc(target string, tcMode string, compBytes string) string {
	if ((tcMode == nil) || alEqual(tcMode, "")) {
		return xalCompilerCacheKey(target, compBytes)
	} else {
		return xalHash16Multi([]any{xalCacheFormatVer(), target, alCat("tc:", tcMode), sha256(compBytes)})
	}
}

// Accumulate (path, src-hash16) pairs from fstats into a multi-part manifest content hash.
func xalManifestKeyLoop(fstats XalVeclist, acc XalStrlist) string {
	if (fstats == nil) {
		return xalHash16Multi(reverse(acc))
	} else {
		fs := alHead(fstats)
		return xalManifestKeyLoop(alTail(fstats), alCons(alAt(fs, 4), alCons(alAt(fs, 1), acc)))
	}
}

// Compute the XPL2 manifest-level cache key over the scanner version, compiler key, and every source path and content hash.
func xalManifestKey(compKey string, fstats XalVeclist) string {
	return xalManifestKeyLoop(fstats, []any{"xpl2", xalSigScannerVer(), compKey})
}

// Binary Plan Cache (_plan_v2.bin, magic "XPL2")
// Pack a list of strings as u32-length-prefixed binary records for the XPL2 plan file.
func xalPackStrList(xs XalStrlist, acc XalStrlist) string {
	if (xs == nil) {
		return bytesConcat(reverse(acc))
	} else {
		s := alHead(xs)
		return xalPackStrList(alTail(xs), alCons(s, alCons(bytesU32(alLen(s)), acc)))
	}
}

// Atomically write and HMAC-sign the XPL2 manifest plan cache (_plan_v2*.bin).
// !caps: (!io !fs)
func xalSavePlan(key string, planPath string, mkey string, includeStdlib bool, allX2Paths XalStrlist) bool {
	hdr := []any{
		bytesU32(xalListLen(allX2Paths)),
		bytesU32(func() any { if alTruthy(includeStdlib) { return 1 }; return 0 }()),
		mkey,
		"XPL2",
	}
	blob := xalPackStrList(allX2Paths, hdr)
	return xalAtomicWriteAuth(key, blob, planPath, 420, "plan")
}

// Check whether a decoded cache path string contains an embedded NUL byte.
func xalHasNulP(s string, i int64, n int64) bool {
	if (i >= n) {
		return nil
	} else if (alAt(s, i) == 0) {
		return true
	} else {
		return xalHasNulP(s, alWrap((i + 1)), n)
	}
}

// Compare a segment by length and bytes so validation never copies the path.
// local
func xalBadPlanSegmentP(s string, start int64, end int64) bool {
	width := alWrap((end - start))
	return ((width == 0) ||
		((width <= 2) &&
			(alAt(s, start) == 46) &&
			((width == 1) || (alAt(s, alWrap((start + 1))) == 46))))
}

// Reject empty, '.', or '..' path segments by jumping from separator to separator.
// local
func xalBadRelSegsP(s string, n int64, start int64) bool {
	slash := bytesFindByte(s, start, 47)
	if (slash < 0) {
		return xalBadPlanSegmentP(s, start, n)
	} else {
		return (alTruthy(xalBadPlanSegmentP(s, start, slash)) ||
			alTruthy(xalBadRelSegsP(s, n, alWrap((slash + 1)))))
	}
}

// Validate plan paths without building a prefix or copying the basename out of the packed path.
// local
func xalValidPlanPathP(p string, cacheDir string) bool {
	pn := alLen(p)
	cn := alLen(cacheDir)
	if ((pn == 0) || (bytesFindByte(p, 0, 0) >= 0)) {
		return nil
	} else if ((cn == 0) || alEqual(cacheDir, ".")) {
		return (!(alTruthy(xalBadRelSegsP(p, pn, 0))))
	} else {
		start := func() any { if (alAt(cacheDir, alWrap((cn - 1))) == 47) { return cn }; return alWrap((cn + 1)) }()
		return ((start < pn) &&
			alTruthy(stringEqAt(p, 0, cacheDir)) &&
			(alAt(p, alWrap((start - 1))) == 47) &&
			(bytesFindByte(p, start, 47) < 0) &&
			(!(alTruthy(xalBadPlanSegmentP(p, start, pn)))))
	}
}

// Decode and validate each object path, rejecting plans copied outside their original cache directory.
// Stat only while estimating parallel work; the authenticated reader handles absence on either path.
// local
// !caps: (!fs-ro !try)
func xalDecPlanPaths(buf string, pos int64, n int64, rem int64, cacheDir string, acc XalStrlist, bytesLeft int64) any {
	if (rem <= 0) {
		if (pos == n) {
			return alValues(reverse(acc), true, (bytesLeft == 0))
		} else {
			return alValues(nil, nil, nil)
		}
	} else if (pos >= n) {
		return alValues(nil, nil, nil)
	} else {
		p, np := xalReadStrAt(buf, pos)
		if (!(alTruthy(xalValidPlanPathP(p, cacheDir)))) {
			return alValues(nil, nil, nil)
		} else if (bytesLeft == 0) {
			return xalDecPlanPaths(buf, np, n, alWrap((rem - 1)), cacheDir, alCons(p, acc), 0)
		} else {
			st := xalStatQuiet(p)
			if (st == nil) {
				return alValues(nil, nil, nil)
			} else {
				size := alHead(st)
				left := func() any { if (size >= bytesLeft) { return 0 }; return alWrap((bytesLeft - size)) }()
				return xalDecPlanPaths(buf, np, n, alWrap((rem - 1)), cacheDir, alCons(p, acc), left)
			}
		}
	}
}

// Validate an authenticated _plan_v2.bin header and decode its object paths: (values ok inc-std paths parallel-work).
// A manifest-key mismatch or rejected path is a quiet miss (ok nil); a malformed header or count raises an error.
// local
// !caps: (!fs-ro !try)
func xalPlanPaths(buf string, mkey string, cacheDir string, workers int64) any {
	if (alLen(buf) < 76) {
		panic("Truncated _plan_v2.bin header")
	} else if (!(alTruthy(stringEqAt(buf, 0, "XPL2")))) {
		panic("Invalid _plan_v2.bin header")
	} else if (!(alTruthy(stringEqAt(buf, 4, mkey)))) {
		return alValues(nil, nil, nil, nil)
	} else {
		incStd := (!(xalReadU32At(buf, 68) == 0))
		cnt := xalReadU32At(buf, 72)
		if ((cnt < 0) || (cnt > 1000000)) {
			panic("Invalid _plan_v2.bin entry count")
		} else {
			paths, ok, parallelWork := xalDecPlanPaths(
	buf,
	76,
	alLen(buf),
	cnt,
	cacheDir,
	nil,
	func() any { if ((workers > 1) && (cnt >= 16)) { return 4194304 }; return 0 }(),
)
			return alValues(ok, incStd, paths, parallelWork)
		}
	}
}

// Authenticate _plan_v2.bin, match its manifest key, and verify every referenced .xao2 artifact passes HMAC verification in parallel.
// !caps: (!fs-ro !actors !try)
func xalTryLoadPlanPar(key any, planPath any, mkey any, cacheDir any, workers any) (any, any, any, any) {
	buf := xalReadAuthentic(key, planPath)
	if (buf == nil) {
		return nil, nil, nil, nil
	} else {
		ok, incStd, paths, parallelWork := xalPlanPaths(buf, mkey, cacheDir, workers)
		if (!alTruthy(ok)) {
			return nil, nil, nil, nil
		} else {
			raws, authentic := xalReadPlanObjectsPar(key, paths, workers, parallelWork)
			if alTruthy(authentic) {
				return true, incStd, paths, raws
			} else {
				return nil, nil, nil, nil
			}
		}
	}
}

// Authenticate _plan_v2.bin, match its manifest key, and verify every referenced .xao2 artifact passes HMAC verification.
// !caps: (!fs-ro !try)
func xalTryLoadPlan(key string, planPath string, mkey string, cacheDir string) (any, any, any, any) {
	buf := xalReadAuthentic(key, planPath)
	if (buf == nil) {
		return nil, nil, nil, nil
	} else {
		ok, incStd, paths, _ := xalPlanPaths(buf, mkey, cacheDir, 1)
		if (!alTruthy(ok)) {
			return nil, nil, nil, nil
		} else {
			raws, authentic := xalReadPlanObjects(key, paths, nil)
			if alTruthy(authentic) {
				return true, incStd, paths, raws
			} else {
				return nil, nil, nil, nil
			}
		}
	}
}

// Stage 1 helper: check precomputed (idx, read-path, sz, mt, h16) against sig cache keyed by orig-path
func xalPrepSources(origPaths XalStrlist, fstats XalVeclist, sigCache XalVecmap, hashesRev XalStrlist, sizesRev XalIntlist, hitsMap XalIdxvecmap, missesRev XalVeclist) []any {
	if (fstats == nil) {
		return []any{reverse(hashesRev), reverse(sizesRev), hitsMap, reverse(missesRev)}
	} else {
		origP := alHead(origPaths)
		fs := alHead(fstats)
		idx := alAt(fs, 0)
		readP := alAt(fs, 1)
		sz := alAt(fs, 2)
		mt := alAt(fs, 3)
		h16 := alAt(fs, 4)
		sigH16 := xalSigEntryHash(h16)
		ent := alGet(sigCache, origP)
		if (alTruthy(ent) &&
			alEqual(alAt(ent, 0), sz) &&
			alEqual(alAt(ent, 1), mt) &&
			alEqual(alAt(ent, 2), sigH16)) {
			return xalPrepSources(
				alTail(origPaths),
				alTail(fstats),
				sigCache,
				alCons(h16, hashesRev),
				alCons(sz, sizesRev),
				alPut(hitsMap, idx, ent),
				missesRev,
			)
		} else {
			return xalPrepSources(
				alTail(origPaths),
				alTail(fstats),
				sigCache,
				alCons(h16, hashesRev),
				alCons(sz, sizesRev),
				hitsMap,
				alCons([]any{idx, readP, sz, mt, h16, origP}, missesRev),
			)
		}
	}
}

// Split manifest sources into signature-cache hits and scan misses using size, mtime, and SHA-256 hash16.
func xalPrepAllSources(origPaths XalStrlist, fstats XalVeclist, sigCache XalVecmap) (any, any, any, any) {
	r := xalPrepSources(origPaths, fstats, sigCache, nil, nil, map[any]any{}, nil)
	return alAt(r, 0), alAt(r, 1), alAt(r, 2), alAt(r, 3)
}

// Combine signature-cache hits and newly scanned summaries in manifest order, updating the sig cache and stdlib flag.
func xalMergeSummaries(paths XalStrlist, idx int64, hitMap XalIdxvecmap, missMap map[int64]any, sigCache XalVecmap, sumsRev XalVeclist, hasStd bool) []any {
	if (paths == nil) {
		return []any{reverse(sumsRev), sigCache, hasStd}
	} else {
		p := alHead(paths)
		h := alGet(hitMap, idx)
		sum := alOr(h, func() any { return missMap[idx] })
		ncache := func() any { if alTruthy(h) { return sigCache }; return alPut(sigCache, p, sum) }()
		nhstd := alOr(hasStd, func() any { return alAt(sum, 3) })
		return xalMergeSummaries(
			alTail(paths),
			alWrap((idx + 1)),
			hitMap,
			missMap,
			ncache,
			alCons(sum, sumsRev),
			nhstd,
		)
	}
}

// Merge all unit signature summaries and detect whether any user file defines xa-std-parse-lisp.
func xalMergeAllSummaries(paths XalStrlist, hitMap XalIdxvecmap, missMap map[int64]any, sigCache XalVecmap) (any, any, any) {
	r := xalMergeSummaries(paths, 0, hitMap, missMap, sigCache, nil, nil)
	return alAt(r, 0), alAt(r, 1), alAt(r, 2)
}

// Return the first source path whose parallel signature scan failed (e.g., source modified mid-build), or nil.
func xalFirstMissingScan(jobs XalVeclist, scans map[int64]any) any {
	if (jobs == nil) {
		return nil
	} else {
		job := alHead(jobs)
		if alTruthy(scans[alAt(job, 0)]) {
			return xalFirstMissingScan(alTail(jobs), scans)
		} else {
			return alVecGetOr(job, 5, alAt(job, 1))
		}
	}
}

// Advance past one packed EXPORT closure or cstring field (either local u32 offset or length-prefixed symbol).
func xalSkipExpField(ebin string, pos int64) int64 {
	off := xalReadU32At(ebin, pos)
	if (off == 4294967295) {
		slen := xalReadU32At(ebin, alWrap((pos + 4)))
		xalCheckRange(ebin, alWrap((pos + 8)), slen, "export field")
		return alWrap((pos + alWrap((8 + slen))))
	} else {
		return alWrap((pos + 4))
	}
}

// Seed the global function-arity map from the compiled _stdlib .xao2 object's packed EXPORT table.
func xalSeedStdlibSigs(ebin string, pos int64, n int64, gmap XalUniqintmap) XalUniqintmap {
	if (pos >= n) {
		return gmap
	} else {
		fn, p1 := xalReadStrAt(ebin, pos)
		p2 := xalSkipExpField(ebin, p1)
		p3 := xalSkipExpField(ebin, p2)
		ar := xalU32ToI32(xalReadU32At(ebin, p3))
		return xalSeedStdlibSigs(ebin, alWrap((p3 + 4)), n, alPut(gmap, stringDowncase(fn), ar))
	}
}

// Merge one unit's ordered public definitions into global arity, uniqueness, and capability maps (last-def-wins).
func xalMergeTopOrdBin(tbin string, pos int64, n int64, gmap XalIntmap, umap XalIntmap, cmap XalIntmap) (any, any, any) {
	if (pos >= n) {
		return gmap, umap, cmap
	} else {
		nm, p1 := xalReadStrAt(tbin, pos)
		ar := xalU32ToI32(xalReadU32At(tbin, p1))
		return xalMergeTopOrdBin(
			tbin,
			alWrap((p1 + 4)),
			n,
			alPut(gmap, nm, ar),
			func() any { if alHas(umap, nm) { return alDel(umap, nm) }; return umap }(),
			xalT18cDelBor(func() any { if alHas(cmap, nm) { return alDel(cmap, nm) }; return cmap }(), nm),
		)
	}
}

// Fold every unit's packed public definitions, !unique masks, and capability masks into the global signature maps. A
// unit's Wave-T18 borrow masks ride in the capability map under the reserved `" ?b <name>"` keys (no symbol starts
// with a space), so the extern channel needs no fourth map.
func xalMergeAllSigsLoop(sums XalVeclist, gmap XalIntmap, umap XalIntmap, cmap XalIntmap) (any, any, any) {
	if (sums == nil) {
		return gmap, umap, cmap
	} else {
		sum := alHead(sums)
		tbin := alAt(sum, 4)
		ubin := alAt(sum, 8)
		cpbin := alAt(sum, 9)
		gm1, um1, cm1 := xalMergeTopOrdBin(tbin, 0, alLen(tbin), gmap, umap, cmap)
		um2 := func() any { if (alLen(ubin) == 0) { return um1 }; return xalUnpackU64MapLoop(ubin, 0, alLen(ubin), um1) }()
		__th_1 := func() any { if (alLen(cpbin) == 0) { return cm1 }; return xalUnpackU64MapLoop(cpbin, 0, alLen(cpbin), cm1) }()
		__th_2 := xalT18cMergeBor(xalT18cSumBor(sum), __th_1)
		return xalMergeAllSigsLoop(alTail(sums), gm1, um2, __th_2)
	}
}

// Build the merged cross-unit global arity, uniqueness, and capability maps from all unit summaries.
func xalMergeAllSigs(sums XalVeclist, gmap XalIntmap, umap XalIntmap, cmap XalIntmap) any {
	return xalMergeAllSigsLoop(sums, gmap, umap, cmap)
}

// Encode an extern signature entry as arity, (arity . umask), (arity umask . cmask) or, with a Wave-T18 borrow mask,
// (arity umask cmask . bmask) depending on nonzero masks.
func xalExtSigVal(sym string, ar int64, umap XalIntmap, cmap XalIntmap) any {
	um := func() any {
		u := alMapGetOr(umap, sym, 0)
		if (u > 0) {
			return u
		} else {
			return 0
		}
	}()
	cm := func() any {
		c := alMapGetOr(cmap, sym, 0)
		if (c > 0) {
			return c
		} else {
			return 0
		}
	}()
	bm := xalT18cBorOf(cmap, sym)
	if (bm > 0) {
		return alCons(ar, alCons(um, alCons(cm, bm)))
	} else if (cm > 0) {
		return alCons(ar, alCons(um, cm))
	} else if (um > 0) {
		return alCons(ar, um)
	} else {
		return ar
	}
}

// Resolve a unit's external candidate symbols against global signature maps into an externs alist.
func xalCollectExternsBin(cbin string, pos int64, n int64, gmap XalIntmap, umap XalIntmap, cmap XalIntmap, acc []XalStranypair) []XalStranypair {
	if (pos >= n) {
		return acc
	} else {
		sym, npos := xalReadStrAt(cbin, pos)
		v := alGet(gmap, sym)
		if alTruthy(v) {
			return xalCollectExternsBin(
				cbin,
				npos,
				n,
				gmap,
				umap,
				cmap,
				alCons(alCons(sym, xalExtSigVal(sym, v, umap, cmap)), acc),
			)
		} else {
			return xalCollectExternsBin(cbin, npos, n, gmap, umap, cmap, acc)
		}
	}
}

// Check whether any manifest unit declares external (import ...) dependencies.
func xalAnyImportsP(sums XalVeclist) bool {
	if (sums == nil) {
		return nil
	} else if (alLen(alAt(alHead(sums), 6)) > 0) {
		return true
	} else {
		return xalAnyImportsP(alTail(sums))
	}
}

// Index '<module>/<fn>' global definitions by module prefix (supporting hierarchical modules a/b/fn) for fast import extern expansion.
func xalBuildModSigMapLoop(keys XalStrlist, gmap XalIntmap, umap XalIntmap, cmap XalIntmap, msm map[string][]XalStranypair) map[string][]XalStranypair {
	if (keys == nil) {
		return msm
	} else {
		k := alHead(keys)
		sl := xalXifLastSlash(k, 0, alLen(k), -1)
		if (sl <= 0) {
			return xalBuildModSigMapLoop(alTail(keys), gmap, umap, cmap, msm)
		} else {
			mname := alSub(k, 0, sl)
			ent := alCons(k, xalExtSigVal(k, alMapGetOr(gmap, k, 0), umap, cmap))
			cur := alMapGetOr(msm, mname, nil)
			return xalBuildModSigMapLoop(alTail(keys), gmap, umap, cmap, alPut(msm, mname, alCons(ent, cur)))
		}
	}
}

// Build the module->signatures index when at least one unit uses (import ...).
func xalBuildModSigMap(sums XalVeclist, gmap XalIntmap, umap XalIntmap, cmap XalIntmap) map[string][]XalStranypair {
	if alTruthy(xalAnyImportsP(sums)) {
		return xalBuildModSigMapLoop(mapKeys(gmap), gmap, umap, cmap, map[any]any{})
	} else {
		return map[string][]XalStranypair{}
	}
}

// Build a set of a unit's own public definition names so imported module signatures never shadow self definitions.
func xalCollectTbinSet(tbin string, pos int64, n int64, acc XalUniqstrset) XalUniqstrset {
	if (pos >= n) {
		return acc
	} else {
		nm, p1 := xalReadStrAt(tbin, pos)
		return xalCollectTbinSet(tbin, alWrap((p1 + 4)), n, alPut(acc, nm, true))
	}
}

// Resolve a unit's candidate symbol references into a deduplicated externs HAMT map.
func xalCollectExternsMap(cbin string, pos int64, n int64, gmap XalIntmap, umap XalIntmap, cmap XalIntmap, acc XalUniqanymap) XalUniqanymap {
	if (pos >= n) {
		return acc
	} else {
		sym, npos := xalReadStrAt(cbin, pos)
		v := alGet(gmap, sym)
		if alTruthy(v) {
			return xalCollectExternsMap(
				cbin,
				npos,
				n,
				gmap,
				umap,
				cmap,
				alPut(acc, sym, xalExtSigVal(sym, v, umap, cmap)),
			)
		} else {
			return xalCollectExternsMap(cbin, npos, n, gmap, umap, cmap, acc)
		}
	}
}

// Add an imported module's exported signatures to a unit's externs map, skipping names defined by the unit itself.
func xalAddModSigs(ents []XalStranypair, selfSigs XalStrset, acc XalUniqanymap) XalUniqanymap {
	if (ents == nil) {
		return acc
	} else {
		e := alHead(ents)
		k := alHead(e)
		if alHas(selfSigs, k) {
			return xalAddModSigs(alTail(ents), selfSigs, acc)
		} else {
			return xalAddModSigs(alTail(ents), selfSigs, alPut(acc, k, alTail(e)))
		}
	}
}

// Expand all (import <mod>) declarations in a unit into its externs map.
func xalCollectImportExterns(ibin string, pos int64, n int64, modSigMap map[string][]XalStranypair, selfSigs XalStrset, acc XalUniqanymap) XalUniqanymap {
	if (pos >= n) {
		return acc
	} else {
		impMod, npos := xalReadStrAt(ibin, pos)
		ents := alMapGetOr(modSigMap, impMod, nil)
		return xalCollectImportExterns(ibin, npos, n, modSigMap, selfSigs, xalAddModSigs(ents, selfSigs, acc))
	}
}

// Convert a HAMT map into an association list over the given key list.
func xalMapToAlist[K any, V any](keys []K, mp map[K]V, acc []struct{ Head K; Tail V }) []struct{ Head K; Tail V } {
	if (keys == nil) {
		return acc
	} else {
		key := alHead(keys)
		return xalMapToAlist(alTail(keys), mp, alCons(alCons(key, mp[key]), acc))
	}
}

// The compiler itself derives each module's interface (`xa-xao-iface`, run once
// per distinct source+compiler and cached as an authenticated xif_<key>.xif
// file). Line protocol: "XIF1" / "T trig..." / "M <meta>" / "S <name> <ar> <stub>".
// A dependent module receives (xif-meta ..)/(xif-sig ..) items for exactly the
// sibling names it references; they are part of its object cache key, so a
// changed interface recompiles precisely the dependents that use it.
// Find the offset of the next LF byte or end-of-text in an XIF1 interface buffer.
func xalXifLineEnd(text string, pos int64, n int64) int64 {
	nl := stringFind(text, "\n", pos)
	if (nl < 0) {
		return n
	} else {
		return nl
	}
}

// Split an XIF1 'T' trigger line on ASCII spaces and unescape each token, failing closed on malformed escapes.
func xalXifSplitSp(s string, i int64, n int64, start int64, acc XalStrlist) any {
	if (i >= n) {
		if (start < n) {
			u := xalUnescSlice(s, start, n)
			if (u == nil) {
				return alValues(nil, "Malformed interface trigger line")
			} else {
				return alValues(reverse(alCons(u, acc)), nil)
			}
		} else {
			return alValues(reverse(acc), nil)
		}
	} else if (alAt(s, i) == 32) {
		if (start < i) {
			u := xalUnescSlice(s, start, i)
			if (u == nil) {
				return alValues(nil, "Malformed interface trigger line")
			} else {
				return xalXifSplitSp(s, alWrap((i + 1)), n, alWrap((i + 1)), alCons(u, acc))
			}
		} else {
			return xalXifSplitSp(s, alWrap((i + 1)), n, alWrap((i + 1)), acc)
		}
	} else {
		return xalXifSplitSp(s, alWrap((i + 1)), n, start, acc)
	}
}

// Reverse single-line XIF1 payload escapes (\\, \n, \r) on s[a,b), returning nil on malformed escapes or raw CR/LF.
func xalXifUnescLineLoop(s string, i int64, b int64, start int64, acc XalStrlist) any {
	if (i >= b) {
		return bytesConcat(reverse(alCons(alSub(s, start, b), acc)))
	} else if ((alAt(s, i) == 10) || (alAt(s, i) == 13)) {
		return nil
	} else if (!(alAt(s, i) == 92)) {
		return xalXifUnescLineLoop(s, alWrap((i + 1)), b, start, acc)
	} else if (alWrap((i + 1)) >= b) {
		return nil
	} else {
		c := alAt(s, alWrap((i + 1)))
		rep := func() any {
			if (c == 92) {
				return "\\"
			} else if (c == 110) {
				return "\n"
			} else if (c == 114) {
				return "\r"
			} else {
				return nil
			}
		}()
		if (rep == nil) {
			return nil
		} else {
			return xalXifUnescLineLoop(
				s,
				alWrap((i + 2)),
				b,
				alWrap((i + 2)),
				alCons(rep, alCons(alSub(s, start, i), acc)),
			)
		}
	}
}

// Decode an escaped XIF1 'M' or 'S' payload slice, returning nil if framing escapes are malformed.
func xalXifUnescLine(s string, a int64, b int64) any {
	if (a >= b) {
		return nil
	} else {
		return xalXifUnescLineLoop(s, a, b, a, nil)
	}
}

// Check that xs is a proper list of non-empty strings (for validating __xa_mod_meta export/nullary/macro lists).
func xalXifStrListP(xs any) bool {
	if (xs == nil) {
		return true
	} else if (pairp(xs) && stringp(alHead(xs)) && (alLen(alHead(xs)) > 0)) {
		return xalXifStrListP(alTail(xs))
	} else {
		return nil
	}
}

// Check that xs is a proper list of (non-empty-string . non-neg-int) pairs (for validating __xa_mod_meta type lists).
func xalXifTypListP(xs any) bool {
	if (xs == nil) {
		return true
	} else if pairp(xs) {
		e := alHead(xs)
		if (pairp(e) &&
			stringp(alHead(e)) &&
			(alLen(alHead(e)) > 0) &&
			numberp(alTail(e)) &&
			(alTail(e) >= 0)) {
			return xalXifTypListP(alTail(xs))
		} else {
			panic("non-exhaustive")
		}
	} else {
		return nil
	}
}

// Check the parameter list of one Wave-T9C trait method: `(("<param>" <type>) ...)`, never dotted pairs, so a
// record stays readable by the one reader every tool shares.
func xalXifTraitParamsP(ps any) bool {
	if (ps == nil) {
		return true
	} else if pairp(ps) {
		p := alHead(ps)
		if (pairp(p) &&
			alTruthy(xalXifProperListP(p)) &&
			(xalListLen(p) == 2) &&
			stringp(alHead(p)) &&
			(alLen(alHead(p)) > 0)) {
			return xalXifTraitParamsP(alTail(ps))
		} else {
			panic("non-exhaustive")
		}
	} else {
		return nil
	}
}

// Check the optional contract slot of a trait method: a non-empty proper list of `(requires e ...)` /
// `(ensures e ...)` / `(decreases e ...)` clauses, mirroring the compiler's `xa-tr-valid-ctrs-p`.
func xalXifTraitCtrsP(cs any) bool {
	if (cs == nil) {
		return true
	} else if pairp(cs) {
		c := alHead(cs)
		if (pairp(c) &&
			alTruthy(xalXifProperListP(c)) &&
			symbolp(alHead(c)) &&
			(!(alHead(c) == nil)) &&
			pairp(alTail(c)) &&
			alTruthy(func() any {
				h := stringDowncase(alStr(alHead(c)))
				return (alEqual(h, "requires") || alEqual(h, "ensures") || alEqual(h, "decreases"))
			}())) {
			return xalXifTraitCtrsP(alTail(cs))
		} else {
			panic("non-exhaustive")
		}
	} else {
		return nil
	}
}

// Check the method list of a __xa_trait_meta record: each entry is
// `("<Method>" (("<param>" <type>) ...) <ret> ("<eff>" ...) [((requires ...) (ensures ...) ...)] [<default-p>])`
// with a declared return type; the fifth slot carries the method's contracts to impls in sibling units and the
// optional Wave-T11 sixth slot marks a method the trait declares a default body for.
func xalXifTraitMethodsP(ms any) bool {
	if (ms == nil) {
		return true
	} else if pairp(ms) {
		m := alHead(ms)
		if (pairp(m) &&
			alTruthy(xalXifProperListP(m)) &&
			alTruthy(xalXifTraitMethodShapeP(m)) &&
			stringp(nth(0, m)) &&
			(alLen(nth(0, m)) > 0) &&
			alTruthy(xalXifTraitParamsP(nth(1, m))) &&
			(!(nth(2, m) == nil)) &&
			alTruthy(xalXifStrListP(nth(3, m)))) {
			return xalXifTraitMethodsP(alTail(ms))
		} else {
			panic("non-exhaustive")
		}
	} else {
		return nil
	}
}

// Check the slot count and optional tail slots of one trait method entry: 4 bare slots, a 5th carrying the
// method's contract clauses, or a Wave-T11 6th marking a method the trait declares a default body for (whose
// contract slot may be empty).
func xalXifTraitMethodShapeP(m any) bool {
	n := xalListLen(m)
	if (n == 4) {
		return true
	} else if (n == 5) {
		return (pairp(nth(4, m)) && alTruthy(xalXifTraitCtrsP(nth(4, m))))
	} else if (n == 6) {
		return (((nth(4, m) == nil) || (pairp(nth(4, m)) && alTruthy(xalXifTraitCtrsP(nth(4, m))))) &&
			((nth(5, m) == nil) || alEqual(nth(5, m), true)))
	} else {
		return nil
	}
}

// Check the optional Wave-T11 supertrait slot of a __xa_trait_meta record: a proper list of non-empty lowercased
// trait names, so `(trait (Ord a) :super (Eq a) ...)` publishes the supertraits an impl of `Ord` also owes.
func xalXifTraitSupersP(ss any) bool {
	if (ss == nil) {
		return true
	} else if pairp(ss) {
		if (stringp(alHead(ss)) && (alLen(alHead(ss)) > 0)) {
			return xalXifTraitSupersP(alTail(ss))
		} else {
			panic("non-exhaustive")
		}
	} else {
		return nil
	}
}

// Check the optional Wave-T11 constraint slot of a __xa_impl_meta record: a proper list of
// `("<tparam>" "<trait>" ...)` entries, the obligations a parameterized `(impl ((a Ord)) (Ord (list a)) ...)`
// places on its type arguments.
func xalXifImplConstraintsP(cs any) bool {
	if (cs == nil) {
		return true
	} else if pairp(cs) {
		c := alHead(cs)
		if (pairp(c) &&
			alTruthy(xalXifProperListP(c)) &&
			(xalListLen(c) >= 2) &&
			alTruthy(xalXifStrListP(c))) {
			return xalXifImplConstraintsP(alTail(cs))
		} else {
			panic("non-exhaustive")
		}
	} else {
		return nil
	}
}

// Check the method list of a __xa_impl_meta record: each entry is `("<method>" "<mangled>")`, pairing a trait
// method with the impl helper name the shared mangling contract gives it.
func xalXifImplMethodsP(ms any) bool {
	if (ms == nil) {
		return true
	} else if pairp(ms) {
		m := alHead(ms)
		if (pairp(m) &&
			alTruthy(xalXifProperListP(m)) &&
			(xalListLen(m) == 2) &&
			stringp(nth(0, m)) &&
			(alLen(nth(0, m)) > 0) &&
			stringp(nth(1, m)) &&
			(alLen(nth(1, m)) > 0)) {
			return xalXifImplMethodsP(alTail(ms))
		} else {
			panic("non-exhaustive")
		}
	} else {
		return nil
	}
}

// Validate that an unescaped XIF1 'M' payload parses as one well-formed __xa_struct_meta, __xa_data_meta, __xa_data_base, __xa_type_meta, __xa_mod_meta,
// Wave-T9C trait/impl, or Wave-T14 __xa_tgen_meta (`xal-tgen-valid-p`) / __xa_tgen_none / __xa_tgen_retry form.
// A __xa_type_meta record must carry its type-parameter list (effect parameters included, as "!e") in slot
// 3 with exactly `arity` entries, so a record with tparams and target swapped is rejected here rather than
// reaching the compiler's own interface validation.
func xalXifValidMetaP(m string) bool {
	r := tryParseLisp(m)
	if (!(alEq(alAt(r, 0), alSym("ok")))) {
		return nil
	} else {
		fs := alAt(r, 1)
		return (pairp(fs) &&
			(alTail(fs) == nil) &&
			alTruthy(func() any {
				f := alHead(fs)
				return alAnd(
					pairp(f),
					func() any {
						return alAnd(
							xalXifProperListP(f),
							func() any {
								return alAnd(
									symbolp(alHead(f)),
									func() any {
										return func() any {
											h := stringDowncase(alStr(alHead(f)))
											if alEqual(h, "__xa_struct_meta") {
												return alAnd(
													(xalListLen(f) >= 4),
													func() any {
														return alAnd(
															stringp(nth(1, f)),
															func() any {
																return alAnd(
																	(alLen(nth(1, f)) > 0),
																	func() any {
																		return alAnd(
																			numberp(nth(2, f)),
																			func() any {
																				return alAnd(
																					(!(f64p(nth(2, f)))),
																					func() any {
																						return alAnd((nth(2, f) >= 0), func() any { return xalXifProperListP(nth(3, f)) })
																					},
																				)
																			},
																		)
																	},
																)
															},
														)
													},
												)
											} else if alEqual(h, "__xa_data_meta") {
												return alAnd(
													(xalListLen(f) >= 4),
													func() any {
														return alAnd(
															stringp(nth(1, f)),
															func() any {
																return alAnd(
																	(alLen(nth(1, f)) > 0),
																	func() any {
																		return alAnd(
																			numberp(nth(2, f)),
																			func() any {
																				return alAnd((!(f64p(nth(2, f)))), func() any { return xalXifProperListP(nth(3, f)) })
																			},
																		)
																	},
																)
															},
														)
													},
												)
											} else if alEqual(h, "__xa_data_base") {
												return ((xalListLen(f) == 3) &&
													stringp(nth(1, f)) &&
													(alLen(nth(1, f)) > 0) &&
													numberp(nth(2, f)) &&
													(!(f64p(nth(2, f)))) &&
													(nth(2, f) >= 1000) &&
													(nth(2, f) < 6401000) &&
													(alMod(alWrap((nth(2, f) - 1000)), 64) == 0))
											} else if alEqual(h, "__xa_type_meta") {
												return alAnd(
													alOr(
														(xalListLen(f) == 5),
														func() any {
															return alAnd(
																(xalListLen(f) == 6),
																func() any {
																	return alOr(alEq(nth(5, f), true), func() any { return xalXifRefMarkP(nth(5, f)) })
																},
															)
														},
													),
													func() any {
														return alAnd(
															stringp(nth(1, f)),
															func() any {
																return alAnd(
																	(alLen(nth(1, f)) > 0),
																	func() any {
																		return alAnd(
																			numberp(nth(2, f)),
																			func() any {
																				return alAnd(
																					(!(f64p(nth(2, f)))),
																					func() any {
																						return alAnd(
																							(nth(2, f) >= 0),
																							func() any {
																								return alAnd(xalXifStrListP(nth(3, f)), func() any { return (xalListLen(nth(3, f)) == nth(2, f)) })
																							},
																						)
																					},
																				)
																			},
																		)
																	},
																)
															},
														)
													},
												)
											} else if alEqual(h, "__xa_trait_meta") {
												return alAnd(
													(xalListLen(f) >= 5),
													func() any {
														return alAnd(
															(xalListLen(f) <= 6),
															func() any {
																return alAnd(
																	stringp(nth(1, f)),
																	func() any {
																		return alAnd(
																			(alLen(nth(1, f)) > 0),
																			func() any {
																				return alAnd(
																					stringp(nth(2, f)),
																					func() any {
																						return alAnd(
																							(alLen(nth(2, f)) > 0),
																							func() any {
																								return alAnd(
																									stringp(nth(3, f)),
																									func() any {
																										return alAnd(
																											(alLen(nth(3, f)) > 0),
																											func() any {
																												return alAnd(
																													xalXifProperListP(nth(4, f)),
																													func() any {
																														return alAnd(
																															pairp(nth(4, f)),
																															func() any {
																																return alAnd(
																																	xalXifTraitMethodsP(nth(4, f)),
																																	func() any {
																																		return alOr(
																																			(xalListLen(f) == 5),
																																			func() any {
																																				return alAnd(xalXifProperListP(nth(5, f)), func() any { return xalXifTraitSupersP(nth(5, f)) })
																																			},
																																		)
																																	},
																																)
																															},
																														)
																													},
																												)
																											},
																										)
																									},
																								)
																							},
																						)
																					},
																				)
																			},
																		)
																	},
																)
															},
														)
													},
												)
											} else if alEqual(h, "__xa_impl_meta") {
												return alAnd(
													(xalListLen(f) >= 4),
													func() any {
														return alAnd(
															(xalListLen(f) <= 5),
															func() any {
																return alAnd(
																	stringp(nth(1, f)),
																	func() any {
																		return alAnd(
																			(alLen(nth(1, f)) > 0),
																			func() any {
																				return alAnd(
																					stringp(nth(2, f)),
																					func() any {
																						return alAnd(
																							(alLen(nth(2, f)) > 0),
																							func() any {
																								return alAnd(
																									xalXifProperListP(nth(3, f)),
																									func() any {
																										return alAnd(
																											pairp(nth(3, f)),
																											func() any {
																												return alAnd(
																													xalXifImplMethodsP(nth(3, f)),
																													func() any {
																														return alOr(
																															(xalListLen(f) == 4),
																															func() any {
																																return alAnd(xalXifProperListP(nth(4, f)), func() any { return xalXifImplConstraintsP(nth(4, f)) })
																															},
																														)
																													},
																												)
																											},
																										)
																									},
																								)
																							},
																						)
																					},
																				)
																			},
																		)
																	},
																)
															},
														)
													},
												)
											} else if alEqual(h, "__xa_tgen_meta") {
												return alAnd(stringEqAt(m, 0, "(__xa_tgen_meta "), func() any { return xalTgenValidP(f) })
											} else if alEqual(h, "__xa_tgen_retry") {
												return (alEqual(m, "(__xa_tgen_retry)") && (xalListLen(f) == 1))
											} else if alEqual(h, "__xa_tgen_none") {
												return alAnd(
													stringEqAt(m, 0, "(__xa_tgen_none "),
													func() any {
														return alAnd(
															(xalListLen(f) == 3),
															func() any {
																return alAnd(
																	xalTgenNameP(nth(1, f)),
																	func() any {
																		return (stringp(nth(2, f)) && (alLen(nth(2, f)) > 0))
																	},
																)
															},
														)
													},
												)
											} else if alEqual(h, "__xa_xif_feat") {
												return alAnd(xalT18FeatMarkerP(m), func() any { return (xalListLen(f) == 2) })
											} else if alEqual(h, "__xa_mod_meta") {
												return alAnd(
													(xalListLen(f) == 6),
													func() any {
														return alAnd(
															stringp(nth(1, f)),
															func() any {
																return alAnd(
																	(alLen(nth(1, f)) > 0),
																	func() any {
																		return alAnd(
																			xalXifStrListP(nth(2, f)),
																			func() any {
																				return alAnd(
																					xalXifTypListP(nth(3, f)),
																					func() any {
																						return alAnd(xalXifStrListP(nth(4, f)), func() any { return xalXifStrListP(nth(5, f)) })
																					},
																				)
																			},
																		)
																	},
																)
															},
														)
													},
												)
											} else if alTruthy(xalT15MemberP(
												h,
												[]any{"__xa_trait_meta2", "__xa_impl_meta2", "__xa_xif_feat", "__xa_newtype_meta"},
											)) {
												return xalXifValidMeta2P(h, m, f)
											} else if alTruthy(xalXuHeadP(h)) {
												return xalXuValidP(h, m, f)
											} else if alEqual(h, "abi-entry") {
												return xaXaoAbiEntryFormOkP(f)
											} else {
												return nil
											}
										}()
									},
								)
							},
						)
					},
				)
			}()))
	}
}

// Check that xs is a proper list of non-nil symbols (generic/effect-polymorphic def header params).
func xalXifSymListP(xs any) bool {
	if (xs == nil) {
		return true
	} else if (pairp(xs) && symbolp(alHead(xs)) && (!(alHead(xs) == nil))) {
		return xalXifSymListP(alTail(xs))
	} else {
		return nil
	}
}

// Check one def header type-parameter entry: a bare `a`/`!e` symbol, a `(a Trait ...)` constraint, or a constraint with list effect args like `(Store a (!io !fs))`.
func xalXifHdrTparamP(x any) bool {
	return ((symbolp(x) && (!(x == nil))) ||
		(pairp(x) &&
			alTruthy(xalXifProperListP(x)) &&
			pairp(alTail(x)) &&
			symbolp(alHead(x)) &&
			(!(alHead(x) == nil)) &&
			alTruthy(xalT18HdrEntryArgsP(alTail(x)))))
}

// Check a def header's type-parameter list, accepting trait-constrained entries and Wave-T15/T18 `:where` tails beside plain tparams.
func xalXifHdrTparamListP(xs any) bool {
	if (xs == nil) {
		return true
	} else if (pairp(xs) &&
		symbolp(alHead(xs)) &&
		(!(alHead(xs) == nil)) &&
		alEqual(stringDowncase(alStr(alHead(xs))), ":where")) {
		return xalT15WhereP(alTail(xs))
	} else if (pairp(xs) && alTruthy(xalXifHdrTparamP(alHead(xs)))) {
		return xalXifHdrTparamListP(alTail(xs))
	} else {
		return nil
	}
}

// True when the worklist holds no symbol in the reserved `__xa_` namespace, no improper tail, and at most 4096
// nodes: a serialized refinement predicate may only name user code and builtins (float and vector literals are data).
// local
func xalXifMarkCleanP(stk []any, n int64) bool {
	if (stk == nil) {
		return true
	} else if (n > 4096) {
		return nil
	} else if pairp(alHead(stk)) {
		if alTruthy(xalXifProperListP(alHead(stk))) {
			return xalXifMarkCleanP(append(alHead(stk), alTail(stk)), alWrap((n + 1)))
		} else {
			panic("non-exhaustive")
		}
	} else if (symbolp(alHead(stk)) &&
		(!(alHead(stk) == nil)) &&
		alTruthy(func() any {
			s := stringDowncase(alStr(alHead(stk)))
			return ((alLen(s) >= 5) && alEqual(alSub(s, 0, 5), "__xa_"))
		}())) {
		return nil
	} else {
		return xalXifMarkCleanP(alTail(stk), alWrap((n + 1)))
	}
}

// True for a refinement binder symbol, exactly as the compiler's `xa-ref-binder-sym-p`: not nil, `t`, `_`, a keyword,
// a `!` effect token or a module-qualified `a/b` name (the reserved `__xa_` space is rejected by the clean check).
// local
func xalXifBinderP(b any) bool {
	return (symbolp(b) &&
		(!(b == nil)) &&
		(!(alEq(b, true))) &&
		alTruthy(func() any {
			s := stringDowncase(alStr(b))
			return ((alLen(s) > 0) &&
				(!(alAt(s, 0) == 58)) &&
				(!(alAt(s, 0) == 33)) &&
				(!(alEqual(s, "t"))) &&
				(!(alEqual(s, "nil"))) &&
				(!(alEqual(s, "_"))) &&
				(stringFind(s, "/", 0) < 0))
		}()))
}

// True when every element of `ps` is a call-shaped predicate `(head ...)` with a symbol head.
// local
func xalXifPredsP(ps any) bool {
	if (ps == nil) {
		return true
	} else if (pairp(ps) &&
		pairp(alHead(ps)) &&
		symbolp(alHead(alHead(ps))) &&
		(!(alHead(alHead(ps)) == nil))) {
		return xalXifPredsP(alTail(ps))
	} else {
		return nil
	}
}

// True when every chain level is `(binder pred ...)` with at least one predicate.
// local
func xalXifLevelsP(lvs any) bool {
	if (lvs == nil) {
		return true
	} else if (pairp(lvs) &&
		pairp(alHead(lvs)) &&
		alTruthy(xalXifBinderP(alHead(alHead(lvs)))) &&
		pairp(alTail(alHead(lvs))) &&
		alTruthy(xalXifPredsP(alTail(alHead(lvs))))) {
		return xalXifLevelsP(alTail(lvs))
	} else {
		return nil
	}
}

// Head of a container type node of a `(ctr T)` mark (`list`, `vec`, `vector`, `pvec`, `map`), or "".
// local
func xalXifCtrHead(x any) string {
	if (pairp(x) && symbolp(alHead(x)) && (!(alHead(x) == nil))) {
		h := stringDowncase(alStr(alHead(x)))
		n := xalListLen(x)
		if ((n == 2) &&
			(alEqual(h, "list") || alEqual(h, "vec") || alEqual(h, "vector") || alEqual(h, "pvec"))) {
			return h
		} else if ((n == 3) &&
			(alEqual(h, "vec") || alEqual(h, "vector")) &&
			(symbolp(nth(2, x)) || (numberp(nth(2, x)) && (!(f64p(nth(2, x))))))) {
			return h
		} else if ((n == 3) && alEqual(h, "map")) {
			return h
		} else {
			return ""
		}
	} else {
		return ""
	}
}

// True for a record type node `(record item ...)`.
// local
func xalXifRecP(x any) bool {
	return (pairp(x) && symbolp(alHead(x)) && alEqual(stringDowncase(alStr(alHead(x))), "record"))
}

// True for a nullable type node `(? T)`.
// local
func xalXifOptP(x any) bool {
	return (pairp(x) && symbolp(alHead(x)) && alEqual(alStr(alHead(x)), "?") && (xalListLen(x) == 2))
}

// True for the top of a `(ctr T)` mark: a container, a nullable container or alias name `(? Name)`, or a record.
// local
func xalXifCtrTopP(x any) bool {
	t0 := func() any { if alTruthy(xalXifOptP(x)) { return nth(1, x) }; return x }()
	return (alTruthy(xalXifRecP(t0)) ||
		(!(alEqual(xalXifCtrHead(t0), ""))) ||
		(alTruthy(xalXifOptP(x)) && symbolp(t0) && (!(t0 == nil)) && (!(alEq(t0, true)))))
}

// Field types of a record's items `(:k T)` / `(:k :opt T)` pushed onto `stk`; `&open` and its row stay out.
// local
func xalXifRecItems(items any, stk []any) []any {
	if (!pairp(items)) {
		return stk
	} else if (pairp(alHead(items)) && (xalListLen(alHead(items)) >= 2)) {
		return xalXifRecItems(alTail(items), alCons(alHead(reverse(alHead(items))), stk))
	} else {
		return xalXifRecItems(alTail(items), stk)
	}
}

// Validates every type node of a `(ctr T)` mark: names, length indices, containers, `(? T)`, record forms, and
// inline refinement specs `(Base binder pred ...)` with a valid binder and call-shaped predicates.
// local
func xalXifCtrTypesP(stk []any, n int64) bool {
	if (stk == nil) {
		return true
	} else if (n > 4096) {
		return nil
	} else if (symbolp(alHead(stk)) || (numberp(alHead(stk)) && (!f64p(alHead(stk))))) {
		return xalXifCtrTypesP(alTail(stk), alWrap((n + 1)))
	} else if (!(pairp(alHead(stk)) && alTruthy(xalXifProperListP(alHead(stk))))) {
		return nil
	} else if (!(alEqual(xalXifCtrHead(alHead(stk)), ""))) {
		return xalXifCtrTypesP(append(alTail(alHead(stk)), alTail(stk)), alWrap((n + 1)))
	} else if alTruthy(xalXifOptP(alHead(stk))) {
		return xalXifCtrTypesP(alCons(nth(1, alHead(stk)), alTail(stk)), alWrap((n + 1)))
	} else if alTruthy(xalXifRecP(alHead(stk))) {
		return xalXifCtrTypesP(xalXifRecItems(alTail(alHead(stk)), alTail(stk)), alWrap((n + 1)))
	} else if ((xalListLen(alHead(stk)) >= 3) &&
		symbolp(alHead(alHead(stk))) &&
		alTruthy(xalXifBinderP(nth(1, alHead(stk)))) &&
		alTruthy(xalXifPredsP(alTail(alTail(alHead(stk)))))) {
		return xalXifCtrTypesP(alTail(stk), alWrap((n + 1)))
	} else {
		return nil
	}
}

// Strict check of slot 5 of a `__xa_type_meta` record: `(refine (binder pred ...) ...)`, the base-first chain
// levels of a refined alias, or `(ctr T)`, the raw container, nullable container or record target of an alias that
// carries a refinement inside.
// local
func xalXifRefMarkP(m any) bool {
	return (pairp(m) &&
		alTruthy(xalXifProperListP(m)) &&
		symbolp(alHead(m)) &&
		pairp(alTail(m)) &&
		alTruthy(xalXifMarkCleanP([]any{m}, 0)) &&
		alTruthy(func() any {
			h := stringDowncase(alStr(alHead(m)))
			if alEqual(h, "refine") {
				return xalXifLevelsP(alTail(m))
			} else if alEqual(h, "ctr") {
				return alAnd(
					(alTail(alTail(m)) == nil),
					func() any {
						return alAnd(xalXifCtrTopP(nth(1, m)), func() any { return xalXifCtrTypesP([]any{nth(1, m)}, 0) })
					},
				)
			} else {
				return nil
			}
		}()))
}

// Check that xs is a proper nil-terminated list (rejecting dotted tails on XIF1 stubs).
func xalXifProperListP(xs any) bool {
	if (xs == nil) {
		return true
	} else if pairp(xs) {
		return xalXifProperListP(alTail(xs))
	} else {
		return nil
	}
}

// Count bound parameters in an XIF1 stub parameter list, excluding the `&rest` variadic marker.
func xalXifParamCount(ps any, acc int64) int64 {
	if (ps == nil) {
		return acc
	} else if (symbolp(alHead(ps)) &&
		(!(alHead(ps) == nil)) &&
		alEqual(stringDowncase(alStr(alHead(ps))), "&rest")) {
		return xalXifParamCount(alTail(ps), acc)
	} else {
		return xalXifParamCount(alTail(ps), alWrap((acc + 1)))
	}
}

// Validate that an unescaped XIF1 'S' stub parses as one plain or generic/effect-poly def/defun matching the declared name, with optional expected arity (`< 0` skips arity match).
func xalXifValidStubArP(name string, ar int64, stub string) bool {
	r := tryParseLisp(stub)
	if (!(alEq(alAt(r, 0), alSym("ok")))) {
		return nil
	} else {
		fs := alAt(r, 1)
		return (pairp(fs) &&
			(alTail(fs) == nil) &&
			alTruthy(func() any {
				f := alHead(fs)
				return alAnd(
					pairp(f),
					func() any {
						return alAnd(
							xalXifProperListP(f),
							func() any {
								return alAnd(
									symbolp(alHead(f)),
									func() any {
										return alAnd(
											func() any {
												h := stringDowncase(alStr(alHead(f)))
												return (alEqual(h, "def") || alEqual(h, "defun"))
											}(),
											func() any {
												return alAnd(
													pairp(alTail(f)),
													func() any {
														return alAnd(
															pairp(alTail(alTail(f))),
															func() any {
																return alAnd(
																	pairp(alTail(alTail(alTail(f)))),
																	func() any {
																		return alAnd(
																			xalXifProperListP(nth(2, f)),
																			func() any {
																				return alAnd(
																					xalXifRecordsOkP(xalXifStubParamTypes(nth(2, f), []any{alTail(alTail(alTail(f)))}), 0),
																					func() any {
																						return alAnd(
																							((ar < 0) || (xalXifParamCount(nth(2, f), 0) == ar)),
																							func() any {
																								return func() any {
																									hdr := nth(1, f)
																									if (symbolp(hdr) && (!(hdr == nil))) {
																										return alEqual(stringDowncase(alStr(hdr)), stringDowncase(name))
																									} else if (pairp(hdr) &&
																										symbolp(alHead(hdr)) &&
																										(!(alHead(hdr) == nil)) &&
																										pairp(alTail(hdr)) &&
																										alTruthy(xalXifHdrTparamListP(alTail(hdr)))) {
																										return alEqual(stringDowncase(alStr(alHead(hdr))), stringDowncase(name))
																									} else {
																										return nil
																									}
																								}()
																							},
																						)
																					},
																				)
																			},
																		)
																	},
																)
															},
														)
													},
												)
											},
										)
									},
								)
							},
						)
					},
				)
			}()))
	}
}

// Wave-T15: every `(record ...)` / `(!record ...)` form inside a stub's parameter list and return spec must follow
// the record grammar (keyword keys, `(:k T)` or `(:k :opt T)`, no duplicate key, `&open [r]` last), so a hand-edited
// `(record (:k))` is rejected rather than accepted as a well-formed list. Explicit stack; bounded node count.
func xalXifRecordsOkP(stk any, n int64) bool {
	if (stk == nil) {
		return true
	} else if (n > 100000) {
		return nil
	} else if (!pairp(alHead(stk))) {
		return xalXifRecordsOkP(alTail(stk), alWrap((n + 1)))
	} else if alTruthy(xalXifRecHeadP(alHead(alHead(stk)))) {
		return (alTruthy(xalXifRecItemsOkP(alTail(alHead(stk)), nil)) &&
			alTruthy(xalT21RecFieldsOkP(alTail(alHead(stk)))) &&
			alTruthy(xalXifRecordsOkP(xalXifRecPushTypes(alTail(alHead(stk)), alTail(stk)), alWrap((n + 1)))))
	} else if alTruthy(xalT18DynHeadP(alHead(alHead(stk)))) {
		return (alTruthy(xalT18DynTypeP(alHead(stk))) &&
			alTruthy(xalXifRecordsOkP(xalT18DynPushTypes(alHead(stk), alTail(stk)), alWrap((n + 1)))))
	} else if alTruthy(xalT21VecFormP(alHead(stk))) {
		return (alTruthy(xalT21VecTypeOkP(alHead(stk))) &&
			alTruthy(xalXifRecordsOkP(xalT21VecPushTypes(alHead(stk), alTail(stk)), alWrap((n + 1)))))
	} else {
		return xalXifRecordsOkP(xalXifPushElems(alHead(stk), alTail(stk)), alWrap((n + 1)))
	}
}

// Pushes every element of list `xs` (and an improper tail atom) onto the walk stack `rem`.
func xalXifPushElems(xs any, rem any) any {
	if (xs == nil) {
		return rem
	} else if (!pairp(xs)) {
		return alCons(xs, rem)
	} else {
		return xalXifPushElems(alTail(xs), alCons(alHead(xs), rem))
	}
}

// Type positions of a stub: each typed parameter's annotation (never a binder name, so a parameter called `record`
// is not read as a type), pushed in front of `acc` (the return spec and capability tail).
func xalXifStubParamTypes(ps any, acc any) any {
	if (!pairp(ps)) {
		return acc
	} else if (pairp(alHead(ps)) && pairp(alTail(alHead(ps)))) {
		return xalXifStubParamTypes(alTail(ps), alCons(alTail(alHead(ps)), acc))
	} else {
		return xalXifStubParamTypes(alTail(ps), acc)
	}
}

// True for the `record` / `!record` type heads.
func xalXifRecHeadP(h any) bool {
	return (symbolp(h) &&
		(!(h == nil)) &&
		(alEqual(stringDowncase(alStr(h)), "record") || alEqual(stringDowncase(alStr(h)), "!record")))
}

// True for a keyword record key symbol (`:k`, at least one byte after the colon).
func xalXifRecKwP(k any) bool {
	return (symbolp(k) && (!(k == nil)) && (alLen(alStr(k)) >= 2) && (alAt(alStr(k), 0) == 58))
}

// True when string `s` is in list `xs`.
func xalXifRecSeenP(s string, xs any) bool {
	if (xs == nil) {
		return nil
	} else if alEqual(alHead(xs), s) {
		return true
	} else {
		return xalXifRecSeenP(s, alTail(xs))
	}
}

// Validates the items of one record form: fields, then an optional `&open [row]` tail, with no duplicate key.
func xalXifRecItemsOkP(items any, seen any) bool {
	if (items == nil) {
		return true
	} else if (!pairp(items)) {
		return nil
	} else if (symbolp(alHead(items)) &&
		(!(alHead(items) == nil)) &&
		alEqual(stringDowncase(alStr(alHead(items))), "&open")) {
		return ((alTail(items) == nil) ||
			(pairp(alTail(items)) &&
				(alTail(alTail(items)) == nil) &&
				symbolp(alHead(alTail(items))) &&
				(!(alHead(alTail(items)) == nil)) &&
				(!(alEq(alHead(alTail(items)), true))) &&
				(!(alAt(alStr(alHead(alTail(items))), 0) == 33)) &&
				(!alTruthy(xalXifRecKwP(alHead(alTail(items)))))))
	} else {
		it := alHead(items)
		return (pairp(it) &&
			alTruthy(xalXifProperListP(it)) &&
			alTruthy(xalXifRecKwP(alHead(it))) &&
			((xalListLen(it) == 2) ||
				((xalListLen(it) == 3) &&
					symbolp(nth(1, it)) &&
					(!(nth(1, it) == nil)) &&
					alEqual(stringDowncase(alStr(nth(1, it))), ":opt"))) &&
			(!(alTruthy(xalXifRecSeenP(alStr(alHead(it)), seen)))) &&
			alTruthy(xalXifRecItemsOkP(alTail(items), alCons(alStr(alHead(it)), seen))))
	}
}

// Pushes the field types of a (validated) record form's items onto the walk stack, so nested records are checked.
func xalXifRecPushTypes(items any, rem any) any {
	if (!pairp(items)) {
		return rem
	} else if (pairp(alHead(items)) && pairp(alTail(alHead(items)))) {
		return xalXifRecPushTypes(
			alTail(items),
			alCons(func() any { if pairp(alTail(alTail(alHead(items)))) { return nth(2, alHead(items)) }; return nth(1, alHead(items)) }(), rem),
		)
	} else {
		return xalXifRecPushTypes(alTail(items), rem)
	}
}

// Validate that an unescaped XIF1 'S' stub parses as one plain or generic/effect-poly def/defun matching the declared name with proper parameter list.
func xalXifValidStubP(name string, stub string) bool {
	return xalXifValidStubArP(name, -1, stub)
}

// S line body "name arity stub": returns (vec name arity stub-text) or nil
func xalXifParseSig(body string) any {
	n := alLen(body)
	s1 := stringFind(body, " ", 0)
	if (s1 <= 0) {
		return nil
	} else {
		s2 := stringFind(body, " ", alWrap((s1 + 1)))
		if (s2 <= alWrap((s1 + 1))) {
			return nil
		} else if (!(alTruthy(xalIsIntSlice(body, alWrap((s1 + 1)), s2)))) {
			return nil
		} else {
			nm := xalUnescSlice(body, 0, s1)
			stub := xalXifUnescLine(body, alWrap((s2 + 1)), n)
			if ((nm == nil) || (stub == nil)) {
				return nil
			} else {
				ar, ok := xalParseIntSlice(body, alWrap((s1 + 1)), s2)
				if (alTruthy(ok) && (ar >= 0) && alTruthy(xalXifValidStubArP(nm, ar, stub))) {
					return []any{nm, ar, stub}
				} else {
					return nil
				}
			}
		}
	}
}

// Parses interface text -> (values (vec trigs metas sigs) err). metas: sexp texts, sigs: (vec name ar stub) in order.
func xalXifParseLoop(text string, pos int64, n int64, seenT bool, trigs XalStrlist, metas XalStrlist, sigs XalVeclist) any {
	if (pos >= n) {
		if (!alTruthy(xalT18IfaceMetaOkP(metas))) {
			return alValues(nil, "Malformed interface metadata line")
		} else if (!(alTruthy(xalT21IfaceOkP(metas, sigs)))) {
			return alValues(nil, "cross-unit interface of unit uses Wave-T21 records without the t21 marker")
		} else {
			return alValues([]any{trigs, reverse(metas), reverse(sigs)}, nil)
		}
	} else {
		e := xalXifLineEnd(text, pos, n)
		nxt := alWrap((e + 1))
		if (e == pos) {
			return xalXifParseLoop(text, nxt, n, seenT, trigs, metas, sigs)
		} else {
			c := alAt(text, pos)
			if ((alWrap((e - pos)) > 1) && (alAt(text, alWrap((pos + 1))) == 32)) {
				if (c == 84) {
					if alTruthy(seenT) {
						return alValues(nil, "Duplicate interface trigger line")
					} else {
						ts, terr := xalXifSplitSp(text, alWrap((pos + 2)), e, alWrap((pos + 2)), nil)
						if alTruthy(terr) {
							return alValues(nil, terr)
						} else {
							return xalXifParseLoop(text, nxt, n, true, ts, metas, sigs)
						}
					}
				} else if (c == 77) {
					m := xalXifUnescLine(text, alWrap((pos + 2)), e)
					if (alTruthy(m) && alTruthy(xalXifValidMetaP(m))) {
						return xalXifParseLoop(text, nxt, n, seenT, trigs, alCons(m, metas), sigs)
					} else {
						return alValues(nil, "Malformed interface metadata line")
					}
				} else if (c == 83) {
					sg := xalXifParseSig(alSub(text, alWrap((pos + 2)), e))
					if alTruthy(sg) {
						return xalXifParseLoop(text, nxt, n, seenT, trigs, metas, alCons(sg, sigs))
					} else {
						return alValues(nil, "Malformed interface signature line")
					}
				} else {
					return alValues(nil, "Unknown interface line")
				}
			} else if ((c == 84) && (alWrap((e - pos)) == 1)) {
				if alTruthy(seenT) {
					return alValues(nil, "Duplicate interface trigger line")
				} else {
					return xalXifParseLoop(text, nxt, n, true, nil, metas, sigs)
				}
			} else {
				return alValues(nil, "Unknown interface line")
			}
		}
	}
}

// Validate the 'XIF1\n' header and parse a cached module interface into triggers, metas, and typed signatures; the
// W13-C shard (xa-xao-abi-entry-check) vets the interface's `abi-entry` records first.
func xalXifParse(text string) any {
	if (!(alTruthy(stringEqAt(text, 0, "XIF1\n")))) {
		return alValues(nil, "Invalid interface header")
	} else if (!alTruthy(xaXaoAbiEntryCheck(text))) {
		return alValues(nil, "Invalid interface abi-entry record")
	} else {
		return xalXifParseLoop(text, 5, alLen(text), nil, nil, nil, nil)
	}
}

// Compute the content-addressed cache filename ('xif_<hash>.xif') for a unit's interface file.
func xalXifPath(cacheDir string, compKey string, h16 string) string {
	return xalPathJoin(cacheDir, alCat("xif_", xalHash16Multi([]any{compKey, "xif5", h16}), ".xif"))
}

// Check whether a byte is a true parse-lisp delimiter (whitespace 9/10/13/32 or syntax delimiters).
func xalPrescanDelimP(c int64) bool {
	return ((c == 32) ||
		(c == 10) ||
		(c == 9) ||
		(c == 13) ||
		(c == 40) ||
		(c == 41) ||
		(c == 59) ||
		(c == 34) ||
		(c == 39) ||
		(c == 44) ||
		(c == 96))
}

// Scan end index of an unescaped Lisp atom token starting at i, stopping on true parse-lisp delimiters, escapes, or non-WS control bytes.
func xalPrescanAtomEnd(s string, i int64, n int64) int64 {
	if (i >= n) {
		return i
	} else {
		c := alAt(s, i)
		if (alTruthy(xalPrescanDelimP(c)) || (c < 32) || (c == 124) || (c == 92)) {
			return i
		} else {
			return xalPrescanAtomEnd(s, alWrap((i + 1)), n)
		}
	}
}

// Test whether a top-level form head keyword requires XIF1 interface extraction.
func xalIfaceHeadKwP(tok string) bool {
	return (alEqual(tok, "defmacro") ||
		alEqual(tok, "module") ||
		alEqual(tok, "struct") ||
		alEqual(tok, "defstruct") ||
		alEqual(tok, "newtype") ||
		alEqual(tok, "data") ||
		alEqual(tok, "trait") ||
		alEqual(tok, "impl") ||
		alEqual(tok, "type") ||
		alEqual(tok, "extern-c") ||
		alEqual(tok, "export-c"))
}

// Conservatively scan source text to test whether xa-xao-iface could emit any non-empty triggers, metas, or sigs.
func xalUnitMayHaveIfaceLoop(s string, i int64, n int64, depth int64, hst int64) bool {
	if (i >= n) {
		return (!(depth == 0))
	} else {
		c := alAt(s, i)
		if ((c == 32) || (c == 10) || (c == 9) || (c == 13)) {
			return xalUnitMayHaveIfaceLoop(s, bytesSkipWs(s, alWrap((i + 1))), n, depth, hst)
		} else if (c < 32) {
			return true
		} else if (c == 59) {
			nl := bytesFindByte(s, alWrap((i + 1)), 10)
			return xalUnitMayHaveIfaceLoop(
				s,
				func() any { if (nl < 0) { return n }; return alWrap((nl + 1)) }(),
				n,
				depth,
				hst,
			)
		} else if (c == 34) {
			if ((hst >= 1) && (hst <= 4)) {
				return true
			} else {
				return xalUnitMayHaveIfaceLoop(
					s,
					xalMacSkipStr(s, alWrap((i + 1)), n),
					n,
					depth,
					func() any { if ((hst == 5) || (hst == 6)) { return 0 }; return hst }(),
				)
			}
		} else if (c == 124) {
			if ((hst >= 1) && (hst <= 6)) {
				return true
			} else {
				res := xalMacScanBar(s, alWrap((i + 1)), n, 0, true)
				if alTruthy(alHead(res)) {
					return true
				} else {
					return xalUnitMayHaveIfaceLoop(s, alTail(res), n, depth, 0)
				}
			}
		} else if (c == 92) {
			if ((hst >= 1) && (hst <= 6)) {
				return true
			} else {
				return xalUnitMayHaveIfaceLoop(s, bytesScanAtom(s, alWrap((i + 1))), n, depth, 0)
			}
		} else if ((c == 39) || (c == 96) || (c == 44)) {
			if ((hst >= 1) && (hst <= 4)) {
				return true
			} else {
				return xalUnitMayHaveIfaceLoop(s, alWrap((i + 1)), n, depth, 0)
			}
		} else if ((c == 35) && (alWrap((i + 1)) < n) && (alAt(s, alWrap((i + 1))) == 40)) {
			if ((hst >= 1) && (hst <= 4)) {
				return true
			} else {
				return xalUnitMayHaveIfaceLoop(s, alWrap((i + 1)), n, depth, 0)
			}
		} else if (c == 40) {
			if (depth == 0) {
				return xalUnitMayHaveIfaceLoop(s, alWrap((i + 1)), n, 1, 1)
			} else if (hst == 1) {
				return true
			} else if (hst == 2) {
				return true
			} else if (hst == 3) {
				return xalUnitMayHaveIfaceLoop(s, alWrap((i + 1)), n, alWrap((depth + 1)), 4)
			} else if (hst == 4) {
				return true
			} else if (hst == 5) {
				return xalUnitMayHaveIfaceLoop(s, alWrap((i + 1)), n, alWrap((depth + 1)), 6)
			} else {
				return xalUnitMayHaveIfaceLoop(s, alWrap((i + 1)), n, alWrap((depth + 1)), 0)
			}
		} else if (c == 41) {
			if (depth <= 0) {
				return true
			} else if ((depth == 2) && (hst == 4)) {
				return xalUnitMayHaveIfaceLoop(s, alWrap((i + 1)), n, 1, 5)
			} else if (depth == 1) {
				return xalUnitMayHaveIfaceLoop(s, alWrap((i + 1)), n, 0, 0)
			} else {
				return xalUnitMayHaveIfaceLoop(s, alWrap((i + 1)), n, alWrap((depth - 1)), 0)
			}
		} else {
			e := bytesScanAtom(s, alWrap((i + 1)))
			if (((c == 100) || (c == 68)) && alTruthy(xalMacMatchAtP(s, i, n))) {
				return true
			} else if ((alWrap((e - i)) == 6) &&
				((c == 118) || (c == 86)) &&
				alEqual(stringDowncase(alSub(s, i, e)), "values")) {
				return true
			} else if (hst == 1) {
				tok := stringDowncase(alSub(s, i, e))
				if alTruthy(xalIfaceHeadKwP(tok)) {
					return true
				} else if (alEqual(tok, "def") || alEqual(tok, "defun")) {
					return xalUnitMayHaveIfaceLoop(s, e, n, depth, 2)
				} else {
					return xalUnitMayHaveIfaceLoop(s, e, n, depth, 0)
				}
			} else if (hst == 2) {
				return xalUnitMayHaveIfaceLoop(s, e, n, depth, 3)
			} else if (hst == 3) {
				if alEqual(stringDowncase(alSub(s, i, e)), "nil") {
					return xalUnitMayHaveIfaceLoop(s, e, n, depth, 5)
				} else {
					return true
				}
			} else if (hst == 4) {
				if (c == 33) {
					return true
				} else {
					return xalUnitMayHaveIfaceLoop(s, e, n, depth, 4)
				}
			} else if (hst == 5) {
				if (((alWrap((e - i)) == 2) && (c == 45) && (alAt(s, alWrap((i + 1))) == 62)) ||
					((c == 33) && (alWrap((e - i)) >= 2))) {
					return true
				} else {
					return xalUnitMayHaveIfaceLoop(s, e, n, depth, 0)
				}
			} else if (hst == 6) {
				if ((c == 33) && (alWrap((e - i)) >= 2)) {
					return true
				} else {
					return xalUnitMayHaveIfaceLoop(s, e, n, depth, 0)
				}
			} else {
				return xalUnitMayHaveIfaceLoop(s, e, n, depth, 0)
			}
		}
	}
}

// Conservative fast check deciding whether a unit's source may have a non-empty XIF1 interface.
func xalUnitMayHaveIfaceP(src any) bool {
	if (src == nil) {
		return true
	} else {
		n := alLen(src)
		return xalUnitMayHaveIfaceLoop(src, xalSkipShebang(src, n), n, 0, 0)
	}
}

// Append a length-prefixed token onto the XIF header fingerprint accumulator.
func xalXifPushTok(acc any, tok any) any {
	return alCons(tok, alCons(bytesU32(alLen(tok)), acc))
}

// Advance the interface header state at a list opener.
// local
func xalIfaceHdrOpen(s string, i int64, n int64, depth int64, bdepth int64, mode int64, mayIf bool, acc []string) any {
	if (depth == bdepth) {
		return xalIfaceHdrLoop(s, alWrap((i + 1)), n, alWrap((depth + 1)), bdepth, 1, mayIf, acc)
	} else if ((mode == 1) || (mode == 3) || (mode == 12) || (mode == 13)) {
		return alValues(nil, true)
	} else if (mode == 4) {
		return xalIfaceHdrLoop(
			s,
			alWrap((i + 1)),
			n,
			alWrap((depth + 1)),
			bdepth,
			12,
			true,
			xalXifPushTok(acc, "("),
		)
	} else if (mode == 2) {
		return xalIfaceHdrLoop(
			s,
			alWrap((i + 1)),
			n,
			alWrap((depth + 1)),
			bdepth,
			2,
			mayIf,
			xalXifPushTok(acc, "("),
		)
	} else if (mode == 5) {
		return xalIfaceHdrLoop(
			s,
			alWrap((i + 1)),
			n,
			alWrap((depth + 1)),
			bdepth,
			6,
			mayIf,
			xalXifPushTok(acc, "("),
		)
	} else if (mode == 6) {
		return xalIfaceHdrLoop(
			s,
			alWrap((i + 1)),
			n,
			alWrap((depth + 1)),
			bdepth,
			6,
			true,
			xalXifPushTok(acc, "("),
		)
	} else if ((mode == 7) || (mode == 10)) {
		return xalIfaceHdrLoop(s, alWrap((i + 1)), n, alWrap((depth + 1)), bdepth, 11, mayIf, acc)
	} else if ((mode == 8) || (mode == 9)) {
		return xalIfaceHdrLoop(
			s,
			alWrap((i + 1)),
			n,
			alWrap((depth + 1)),
			bdepth,
			9,
			true,
			xalXifPushTok(acc, "("),
		)
	} else {
		return xalIfaceHdrLoop(s, alWrap((i + 1)), n, alWrap((depth + 1)), bdepth, 0, mayIf, acc)
	}
}

// Close a list and finalize completed module, type or capability header tokens.
// local
func xalIfaceHdrClose(s string, i int64, n int64, depth int64, bdepth int64, mode int64, mayIf bool, acc []string) any {
	if (depth <= 0) {
		return alValues(nil, true)
	} else if ((depth == 1) && (bdepth == 1)) {
		return xalIfaceHdrLoop(s, alWrap((i + 1)), n, 0, 0, 0, mayIf, xalXifPushTok(acc, ")mod"))
	} else if ((mode == 1) || (mode == 3) || (mode == 4) || (mode == 5) || (mode == 8)) {
		return alValues(nil, true)
	} else if (mode == 12) {
		nd := alWrap((depth - 1))
		if (nd == alWrap((bdepth + 1))) {
			return xalIfaceHdrLoop(s, alWrap((i + 1)), n, nd, bdepth, 5, true, xalXifPushTok(acc, ")"))
		} else {
			return alValues(nil, true)
		}
	} else if (mode == 13) {
		nd := alWrap((depth - 1))
		if (nd == alWrap((bdepth + 1))) {
			return xalIfaceHdrLoop(s, alWrap((i + 1)), n, nd, bdepth, 0, true, xalXifPushTok(acc, ")!cap"))
		} else {
			return alValues(nil, true)
		}
	} else if (mode == 2) {
		nd := alWrap((depth - 1))
		return xalIfaceHdrLoop(
			s,
			alWrap((i + 1)),
			n,
			nd,
			bdepth,
			func() any { if (nd == bdepth) { return 0 }; return 2 }(),
			mayIf,
			xalXifPushTok(acc, ")"),
		)
	} else if (mode == 6) {
		nd := alWrap((depth - 1))
		if (nd == alWrap((bdepth + 1))) {
			return xalIfaceHdrLoop(s, alWrap((i + 1)), n, nd, bdepth, 7, mayIf, xalXifPushTok(acc, ")"))
		} else {
			return xalIfaceHdrLoop(s, alWrap((i + 1)), n, nd, bdepth, 6, mayIf, xalXifPushTok(acc, ")"))
		}
	} else if (mode == 9) {
		nd := alWrap((depth - 1))
		if (nd == alWrap((bdepth + 1))) {
			return xalIfaceHdrLoop(s, alWrap((i + 1)), n, nd, bdepth, 10, mayIf, xalXifPushTok(acc, ")"))
		} else {
			return xalIfaceHdrLoop(s, alWrap((i + 1)), n, nd, bdepth, 9, mayIf, xalXifPushTok(acc, ")"))
		}
	} else {
		return xalIfaceHdrLoop(s, alWrap((i + 1)), n, alWrap((depth - 1)), bdepth, 0, mayIf, acc)
	}
}

// Record interface-relevant atoms, or give up the fast key when a token needs the full reader.
// local
func xalIfaceHdrAtom(s string, i int64, n int64, depth int64, bdepth int64, mode int64, mayIf bool, acc []string, c int64) any {
	e := xalPrescanAtomEnd(s, i, n)
	if ((e < n) &&
		((alAt(s, e) == 124) ||
			(alAt(s, e) == 92) ||
			((alAt(s, e) < 32) && (!((alAt(s, e) == 9) || (alAt(s, e) == 10) || (alAt(s, e) == 13)))))) {
		return alValues(nil, true)
	} else if (((c == 100) || (c == 68)) && alTruthy(xalMacMatchAtP(s, i, n))) {
		return alValues(nil, true)
	} else if ((alWrap((e - i)) == 6) &&
		((c == 118) || (c == 86)) &&
		alEqual(stringDowncase(alSub(s, i, e)), "values")) {
		return alValues(nil, true)
	} else if (depth == bdepth) {
		return xalIfaceHdrLoop(s, e, n, depth, bdepth, 0, mayIf, acc)
	} else if (mode == 1) {
		tok := stringDowncase(alSub(s, i, e))
		if alEqual(tok, "defmacro") {
			return alValues(nil, true)
		} else if (alEqual(tok, "struct") ||
			alEqual(tok, "defstruct") ||
			alEqual(tok, "newtype") ||
			alEqual(tok, "data") ||
			alEqual(tok, "type") ||
			alEqual(tok, "export") ||
			alEqual(tok, "import") ||
			alEqual(tok, "extern-c") ||
			alEqual(tok, "export-c") ||
			alEqual(tok, "trait") ||
			alEqual(tok, "impl")) {
			return xalIfaceHdrLoop(s, e, n, depth, bdepth, 2, true, xalXifPushTok(xalXifPushTok(acc, "("), tok))
		} else if alEqual(tok, "module") {
			if (bdepth > 0) {
				return alValues(nil, true)
			} else {
				return xalIfaceHdrLoop(s, e, n, depth, bdepth, 3, true, xalXifPushTok(xalXifPushTok(acc, "("), tok))
			}
		} else if (alEqual(tok, "def") || alEqual(tok, "defun")) {
			return xalIfaceHdrLoop(s, e, n, depth, bdepth, 4, mayIf, xalXifPushTok(xalXifPushTok(acc, "("), "def"))
		} else {
			return xalIfaceHdrLoop(s, e, n, depth, bdepth, 0, mayIf, acc)
		}
	} else if (mode == 2) {
		return xalIfaceHdrLoop(
			s,
			e,
			n,
			depth,
			bdepth,
			2,
			mayIf,
			xalXifPushTok(acc, stringDowncase(alSub(s, i, e))),
		)
	} else if (mode == 3) {
		return xalIfaceHdrLoop(s, e, n, depth, 1, 0, true, xalXifPushTok(acc, stringDowncase(alSub(s, i, e))))
	} else if (mode == 4) {
		return xalIfaceHdrLoop(
			s,
			e,
			n,
			depth,
			bdepth,
			5,
			mayIf,
			xalXifPushTok(acc, stringDowncase(alSub(s, i, e))),
		)
	} else if (mode == 5) {
		tok := stringDowncase(alSub(s, i, e))
		if alEqual(tok, "nil") {
			return xalIfaceHdrLoop(s, e, n, depth, bdepth, 7, mayIf, xalXifPushTok(acc, "nil"))
		} else {
			return alValues(nil, true)
		}
	} else if (mode == 6) {
		ptok := stringDowncase(alSub(s, i, e))
		return xalIfaceHdrLoop(
			s,
			e,
			n,
			depth,
			bdepth,
			6,
			alOr(mayIf, func() any { return ((c == 33) || alEqual(ptok, "&rest")) }),
			xalXifPushTok(acc, ptok),
		)
	} else if (mode == 7) {
		if ((alWrap((e - i)) == 2) && (c == 45) && (alAt(s, alWrap((i + 1))) == 62)) {
			return xalIfaceHdrLoop(s, e, n, depth, bdepth, 8, true, xalXifPushTok(acc, "->"))
		} else if ((c == 33) && (alWrap((e - i)) >= 2)) {
			return xalIfaceHdrLoop(
				s,
				e,
				n,
				depth,
				bdepth,
				0,
				true,
				xalXifPushTok(acc, alCat("!cap:", stringDowncase(alSub(s, i, e)))),
			)
		} else {
			return xalIfaceHdrLoop(s, e, n, depth, bdepth, 0, mayIf, acc)
		}
	} else if (mode == 8) {
		return xalIfaceHdrLoop(
			s,
			e,
			n,
			depth,
			bdepth,
			10,
			true,
			xalXifPushTok(acc, stringDowncase(alSub(s, i, e))),
		)
	} else if (mode == 9) {
		return xalIfaceHdrLoop(
			s,
			e,
			n,
			depth,
			bdepth,
			9,
			true,
			xalXifPushTok(acc, stringDowncase(alSub(s, i, e))),
		)
	} else if (mode == 10) {
		if ((c == 33) && (alWrap((e - i)) >= 2)) {
			return xalIfaceHdrLoop(
				s,
				e,
				n,
				depth,
				bdepth,
				0,
				true,
				xalXifPushTok(acc, alCat("!cap:", stringDowncase(alSub(s, i, e)))),
			)
		} else {
			return xalIfaceHdrLoop(s, e, n, depth, bdepth, 0, mayIf, acc)
		}
	} else if (mode == 11) {
		if ((c == 33) && (alWrap((e - i)) >= 2)) {
			return xalIfaceHdrLoop(
				s,
				e,
				n,
				depth,
				bdepth,
				13,
				true,
				xalXifPushTok(xalXifPushTok(acc, "(!cap"), stringDowncase(alSub(s, i, e))),
			)
		} else {
			return xalIfaceHdrLoop(s, e, n, depth, bdepth, 0, mayIf, acc)
		}
	} else if (mode == 12) {
		return xalIfaceHdrLoop(
			s,
			e,
			n,
			depth,
			bdepth,
			12,
			true,
			xalXifPushTok(acc, stringDowncase(alSub(s, i, e))),
		)
	} else if (mode == 13) {
		return xalIfaceHdrLoop(
			s,
			e,
			n,
			depth,
			bdepth,
			13,
			true,
			xalXifPushTok(acc, stringDowncase(alSub(s, i, e))),
		)
	} else {
		return xalIfaceHdrLoop(s, e, n, depth, bdepth, 0, mayIf, acc)
	}
}

// Single-pass conservative scanner hashing only XIF-relevant forms (struct/defstruct/data/type/module/export/import + def/defun headers & caps),
// skipping function bodies and comments while failing closed to full-h16 on defmacro, |...|, escapes, control bytes, or unusual syntax.
// A bare `&rest` parameter marker counts as interface, even with no typed parameter and no return type: the
// marker is what tells a dependent unit to pack its call sites, so a unit that gains or loses one must
// produce a different header key instead of being written off as interface-free.
// Modes: 0=skip body, 1=form head at bdepth+1, 2=record full decl form, 3=module name, 4=def header start, 5=def params start,
// 6=def params body, 7=after def params (expect -> or !cap or skip), 8=return-type start, 9=return-type list body,
// 10=after return-type (expect !cap or skip), 11=tentative cap list start, 12=generic def header body, 13=cap list body.
func xalIfaceHdrLoop(s any, i any, n any, depth any, bdepth any, mode any, mayIf any, acc any) (any, any) {
	if (i >= n) {
		if ((depth == 0) && (bdepth == 0)) {
			return func() any { if alTruthy(mayIf) { return xalHash16(bytesConcat(reverse(acc))) }; return "" }(), mayIf
		} else {
			return nil, true
		}
	} else {
		c := alAt(s, i)
		if ((c == 32) || (c == 10) || (c == 9) || (c == 13)) {
			return xalIfaceHdrLoop(s, bytesSkipWs(s, alWrap((i + 1))), n, depth, bdepth, mode, mayIf, acc)
		} else if (c < 32) {
			return nil, true
		} else if (c == 59) {
			nl := bytesFindByte(s, alWrap((i + 1)), 10)
			return xalIfaceHdrLoop(
				s,
				func() any { if (nl < 0) { return n }; return alWrap((nl + 1)) }(),
				n,
				depth,
				bdepth,
				mode,
				mayIf,
				acc,
			)
		} else if ((c == 124) || (c == 92)) {
			return nil, true
		} else if (c == 34) {
			ni := xalMacSkipStr(s, alWrap((i + 1)), n)
			if (depth == bdepth) {
				return nil, true
			} else if ((mode == 1) || (mode == 3) || (mode == 4) || (mode == 5) || (mode == 12) || (mode == 13)) {
				return nil, true
			} else if ((mode == 2) || (mode == 6) || (mode == 9)) {
				return xalIfaceHdrLoop(s, ni, n, depth, bdepth, mode, mayIf, xalXifPushTok(acc, alSub(s, i, ni)))
			} else if (mode == 8) {
				return xalIfaceHdrLoop(s, ni, n, depth, bdepth, 10, true, xalXifPushTok(acc, alSub(s, i, ni)))
			} else {
				return xalIfaceHdrLoop(s, ni, n, depth, bdepth, 0, mayIf, acc)
			}
		} else if ((c == 39) || (c == 96) || (c == 44)) {
			if (depth == bdepth) {
				return nil, true
			} else if ((mode == 1) ||
				(mode == 3) ||
				(mode == 4) ||
				(mode == 5) ||
				(mode == 8) ||
				(mode == 12) ||
				(mode == 13)) {
				return nil, true
			} else if ((mode == 2) || (mode == 6) || (mode == 9)) {
				ni := func() any { if ((c == 44) && (alWrap((i + 1)) < n) && (alAt(s, alWrap((i + 1))) == 64)) { return alWrap((i + 2)) }; return alWrap((i + 1)) }()
				return xalIfaceHdrLoop(s, ni, n, depth, bdepth, mode, mayIf, xalXifPushTok(acc, alSub(s, i, ni)))
			} else {
				return xalIfaceHdrLoop(s, alWrap((i + 1)), n, depth, bdepth, 0, mayIf, acc)
			}
		} else if ((c == 35) && (alWrap((i + 1)) < n) && (alAt(s, alWrap((i + 1))) == 40)) {
			if ((depth == bdepth) ||
				(mode == 1) ||
				(mode == 2) ||
				(mode == 3) ||
				(mode == 4) ||
				(mode == 5) ||
				(mode == 6) ||
				(mode == 8) ||
				(mode == 9) ||
				(mode == 12) ||
				(mode == 13)) {
				return nil, true
			} else {
				return xalIfaceHdrLoop(s, alWrap((i + 1)), n, depth, bdepth, 0, mayIf, acc)
			}
		} else if (c == 40) {
			return xalIfaceHdrOpen(s, i, n, depth, bdepth, mode, mayIf, acc)
		} else if (c == 41) {
			return xalIfaceHdrClose(s, i, n, depth, bdepth, mode, mayIf, acc)
		} else {
			return xalIfaceHdrAtom(s, i, n, depth, bdepth, mode, mayIf, acc, c)
		}
	}
}

// Compute a conservative XIF1 header cache key (falling back to full-h16 on defmacro/escapes) plus may-have-iface flag.
func xalIfaceHeaderKey(src any, fullH16 any) (any, any) {
	if (src == nil) {
		return fullH16, true
	} else {
		n := alLen(src)
		hdrH16, mayIf := xalIfaceHdrLoop(src, xalSkipShebang(src, n), n, 0, 0, 0, nil, nil)
		if (!alTruthy(mayIf)) {
			return "", nil
		} else if (hdrH16 == nil) {
			return fullH16, true
		} else {
			return hdrH16, true
		}
	}
}

// Probe HMAC-authenticated .xif interface files (using header-key to skip body-only edits and keeping hit bytes) and enqueue 'iface' jobs for misses.
// !caps: (!fs-ro !try)
func xalXifCollectLoopWith(origPaths any, paths any, hashes any, sizes any, idx any, compKey any, cacheDir any, compilerBin any, secret any, srcMap any, jobsRev any, outRev any) (any, any) {
	if (paths == nil) {
		return reverse(jobsRev), reverse(outRev)
	} else {
		p := alHead(paths)
		h16 := alHead(hashes)
		cachedSrc := func() any { if alTruthy(srcMap) { return alGet(srcMap, idx) }; return nil }()
		src := alOr(cachedSrc, func() any { return xalReadMatchingSource(p, h16) })
		xifKey, mayIf := xalIfaceHeaderKey(src, h16)
		if ((!(src == nil)) && (!alTruthy(mayIf))) {
			return xalXifCollectLoopWith(
				alTail(origPaths),
				alTail(paths),
				alTail(hashes),
				alTail(sizes),
				alWrap((idx + 1)),
				compKey,
				cacheDir,
				compilerBin,
				secret,
				srcMap,
				jobsRev,
				alCons(nil, outRev),
			)
		} else {
			xp := xalXifPath(cacheDir, compKey, xifKey)
			txt := xalReadAuthentic(secret, xp)
			if alTruthy(txt) {
				return xalXifCollectLoopWith(
					alTail(origPaths),
					alTail(paths),
					alTail(hashes),
					alTail(sizes),
					alWrap((idx + 1)),
					compKey,
					cacheDir,
					compilerBin,
					secret,
					srcMap,
					jobsRev,
					alCons(alCons(alSym("hit"), txt), outRev),
				)
			} else {
				job := []any{
					alSym("iface"),
					compilerBin,
					p,
					nil,
					[]any{cacheDir, idx, h16, alHead(origPaths)},
					xp,
					alHead(sizes),
					secret,
				}
				return xalXifCollectLoopWith(
					alTail(origPaths),
					alTail(paths),
					alTail(hashes),
					alTail(sizes),
					alWrap((idx + 1)),
					compKey,
					cacheDir,
					compilerBin,
					secret,
					srcMap,
					alCons(job, jobsRev),
					alCons(alCons(alSym("miss"), xp), outRev),
				)
			}
		}
	}
}

// Authenticate and parse every unit's .xif interface file (reusing already-authenticated hit bytes) into an index->interface map.
// !caps: (!fs-ro !try)
func xalXifLoadAll(xps any, secret any, idx any, acc any) (any, any) {
	if (xps == nil) {
		return acc, nil
	} else {
		xp := alHead(xps)
		if (xp == nil) {
			return xalXifLoadAll(alTail(xps), secret, alWrap((idx + 1)), alPut(acc, idx, []any{nil, nil, nil}))
		} else if (pairp(xp) && alEq(alHead(xp), alSym("hit"))) {
			rec, perr := xalXifParse(alTail(xp))
			if alTruthy(perr) {
				return nil, alCat(perr, ": cached interface")
			} else {
				return xalXifLoadAll(alTail(xps), secret, alWrap((idx + 1)), alPut(acc, idx, rec))
			}
		} else {
			path := func() any { if pairp(xp) { return alTail(xp) }; return xp }()
			txt := xalReadAuthentic(secret, path)
			if (txt == nil) {
				return nil, alCat("Cannot read module interface: ", path)
			} else {
				rec, perr := xalXifParse(txt)
				if alTruthy(perr) {
					return nil, alCat(perr, ": ", path)
				} else {
					return xalXifLoadAll(alTail(xps), secret, alWrap((idx + 1)), alPut(acc, idx, rec))
				}
			}
		}
	}
}

// Test whether `s` occurs in a list of strings (used to skip a generic struct/data's own type parameters).
func xalXifStrInList(s string, xs any) bool {
	if (!pairp(xs)) {
		return nil
	} else if (stringp(alHead(xs)) && alEqual(s, alHead(xs))) {
		return true
	} else {
		return xalXifStrInList(s, alTail(xs))
	}
}

// Test whether trigger owner list `idxs` includes any sibling unit index other than `self`.
func xalXifHasSibIdx(idxs XalIntlist, self int64) bool {
	if (idxs == nil) {
		return nil
	} else if (!(alHead(idxs) == self)) {
		return true
	} else {
		return xalXifHasSibIdx(alTail(idxs), self)
	}
}

// Test whether any non-type-parameter symbol in `syms` triggers a sibling unit's metas in `tmap`.
func xalXifSymsHitSib(syms XalStrlist, tparams any, self int64, tmap map[string]XalIntlist) bool {
	if (syms == nil) {
		return nil
	} else {
		tok := alHead(syms)
		if ((!(alTruthy(xalXifStrInList(tok, tparams)))) &&
			alTruthy(xalXifHasSibIdx(xalXifTrigIdxs(tok, tmap), self))) {
			return true
		} else {
			return xalXifSymsHitSib(alTail(syms), tparams, self, tmap)
		}
	}
}

// Find the byte index of the last `/` in `s` (or -1 when absent) to derive generated constructor names.
func xalXifLastSlash(s string, i int64, n int64, last int64) int64 {
	if (i >= n) {
		return last
	} else {
		return xalXifLastSlash(
			s,
			alWrap((i + 1)),
			n,
			func() any { if (alAt(s, i) == 47) { return i }; return last }(),
		)
	}
}

// Derive the generated constructor name (`make-<s>` or `<mod>/make-<s>`) for struct name `nstr`.
func xalXifStructCtorName(nstr string) string {
	sl := xalXifLastSlash(nstr, 0, alLen(nstr), -1)
	if (sl < 0) {
		return alCat("make-", nstr)
	} else {
		return alCat(alSub(nstr, 0, alWrap((sl + 1))), "make-", alSub(nstr, alWrap((sl + 1)), alLen(nstr)))
	}
}

// Find the 2-arity constructor stub text for `ctor` in a unit's parsed XIF1 `S` records, or nil.
func xalXifFindCtor2Stub(sigs XalVeclist, ctor string) any {
	if (sigs == nil) {
		return nil
	} else {
		sg := alHead(sigs)
		if (alEqual(alAt(sg, 0), ctor) && (alAt(sg, 1) == 2)) {
			return alAt(sg, 2)
		} else {
			return xalXifFindCtor2Stub(alTail(sigs), ctor)
		}
	}
}

// Detect a 1-field struct `(struct S (x T))` that phase 1 misparsed as 2 untyped fields because `T` is a sibling type:
// its generated 2-arg constructor stub `(def make-s (x t) ...)` carries the candidate type name `t` as its 2nd param.
func xalXifOneFieldHitSib(nstr string, sigs XalVeclist, tparams any, self int64, tmap map[string]XalIntlist) bool {
	stub := xalXifFindCtor2Stub(sigs, xalXifStructCtorName(nstr))
	if (stub == nil) {
		return nil
	} else {
		r := tryParseLisp(stub)
		if (!(alEq(alAt(r, 0), alSym("ok")))) {
			return nil
		} else {
			fs := alAt(r, 1)
			f := func() any { if pairp(fs) { return alHead(fs) }; return nil }()
			ps := func() any { if (pairp(f) && pairp(alTail(f)) && pairp(alTail(alTail(f)))) { return nth(2, f) }; return nil }()
			p2 := func() any { if (pairp(ps) && pairp(alTail(ps))) { return alHead(alTail(ps)) }; return nil }()
			if (symbolp(p2) && (!(p2 == nil))) {
				tok := stringDowncase(alStr(p2))
				return ((!(alTruthy(xalXifStrInList(tok, tparams)))) &&
					alTruthy(xalXifHasSibIdx(xalXifTrigIdxs(tok, tmap), self)))
			} else {
				panic("non-exhaustive")
			}
		}
	}
}

// Test whether one `__xa_struct_meta` or `__xa_data_meta` string references any sibling meta trigger in `tmap`.
func xalXifSdMetaNeedsP(m string, sigs XalVeclist, self int64, tmap map[string]XalIntlist) bool {
	if alTruthy(stringEqAt(m, 0, "(__xa_struct_meta")) {
		r := tryParseLisp(m)
		if (!(alEq(alAt(r, 0), alSym("ok")))) {
			return true
		} else {
			fs := alAt(r, 1)
			f := func() any { if pairp(fs) { return alHead(fs) }; return nil }()
			nstr := func() any { if (pairp(f) && pairp(alTail(f)) && stringp(nth(1, f))) { return nth(1, f) }; return "" }()
			nf := func() any { if (pairp(f) && pairp(alTail(alTail(f))) && numberp(nth(2, f))) { return nth(2, f) }; return 0 }()
			ftypes := func() any { if (pairp(f) && pairp(alTail(alTail(alTail(f))))) { return nth(3, f) }; return nil }()
			rawftypes := func() any { if (pairp(f) && pairp(alTail(alTail(alTail(alTail(alTail(f))))))) { return nth(5, f) }; return nil }()
			tparams := func() any { if (pairp(f) && pairp(alTail(alTail(alTail(alTail(alTail(alTail(f)))))))) { return nth(6, f) }; return nil }()
			if alTruthy(xalXifSymsHitSib(xalXifSymsLoop([]any{rawftypes}, nil), tparams, self, tmap)) {
				return true
			} else {
				return ((nf == 2) &&
					alEqual(ftypes, []any{0, 0}) &&
					alEqual(rawftypes, []any{0, 0}) &&
					alTruthy(xalXifOneFieldHitSib(nstr, sigs, tparams, self, tmap)))
			}
		}
	} else if alTruthy(stringEqAt(m, 0, "(__xa_data_meta")) {
		r := tryParseLisp(m)
		if (!(alEq(alAt(r, 0), alSym("ok")))) {
			return true
		} else {
			fs := alAt(r, 1)
			f := func() any { if pairp(fs) { return alHead(fs) }; return nil }()
			tparams := func() any { if (pairp(f) && pairp(alTail(alTail(alTail(alTail(alTail(f))))))) { return nth(5, f) }; return nil }()
			rawvars := func() any { if (pairp(f) && pairp(alTail(alTail(alTail(alTail(alTail(alTail(f)))))))) { return nth(6, f) }; return nil }()
			return xalXifSymsHitSib(xalXifSymsLoop([]any{rawvars}, nil), tparams, self, tmap)
		}
	} else {
		return nil
	}
}

// Scan a unit's phase-1 metas to decide whether any own struct/data meta depends on a sibling meta trigger.
func xalXifSdNeedsRefineLoop(metas XalStrlist, sigs XalVeclist, self int64, tmap map[string]XalIntlist) bool {
	if (metas == nil) {
		return nil
	} else if alTruthy(xalXifSdMetaNeedsP(alHead(metas), sigs, self, tmap)) {
		return true
	} else {
		return xalXifSdNeedsRefineLoop(alTail(metas), sigs, self, tmap)
	}
}

// Gate interface phase 2: true only when unit `self` defines a struct/data whose field types mention a sibling trigger.
func xalXifSdNeedsRefineP(self int64, rec []any, ictx []any) bool {
	return xalXifSdNeedsRefineLoop(alAt(rec, 1), alAt(rec, 2), self, alAt(ictx, 1))
}

// Polynomial ADT name hash mod 100000 seeded with 7, mirroring the compiler's xa-data-str-hash over the name bytes.
func xalDbaseHash(s string, i int64, n int64, acc int64) int64 {
	if (i >= n) {
		return acc
	} else {
		return xalDbaseHash(s, alWrap((i + 1)), n, alMod(alWrap((alWrap((acc * 31)) + alAt(s, i))), 100000))
	}
}

// First free 64-tag slot base at or after hash slot `h` (wrapping), mirroring xa-data-alloc-base-loop; -1 if exhausted.
func xalDbaseAlloc(h int64, cnt int64, taken XalIdxset) int64 {
	if (cnt >= 100000) {
		return -1
	} else {
		base := alWrap((1000 + alWrap((h * 64))))
		if alHas(taken, base) {
			return xalDbaseAlloc(alMod(alWrap((h + 1)), 100000), alWrap((cnt + 1)), taken)
		} else {
			return base
		}
	}
}

// (name . base) of an XIF1 `__xa_data_meta` or private `__xa_data_base` metadata text, or nil for any other meta.
func xalDbaseMetaNb(m string) any {
	if (!(alTruthy(stringEqAt(m, 0, "(__xa_data_meta")) || alTruthy(stringEqAt(m, 0, "(__xa_data_base")))) {
		return nil
	} else {
		r := tryParseLisp(m)
		if (!(alEq(alAt(r, 0), alSym("ok")))) {
			return nil
		} else {
			fs := alAt(r, 1)
			f := func() any { if pairp(fs) { return alHead(fs) }; return nil }()
			if (pairp(f) &&
				pairp(alTail(f)) &&
				pairp(alTail(alTail(f))) &&
				stringp(nth(1, f)) &&
				numberp(nth(2, f))) {
				return alCons(nth(1, f), nth(2, f))
			} else {
				return nil
			}
		}
	}
}

// Allocate one unit's data metas (declaration order) against the bases already taken; returns
// (vec taken pin-items-rev mismatch) where mismatch is true when any allocated base differs from the interface's.
func xalDbaseUnit(metas XalStrlist, taken XalIdxset, items XalStrlist, mismatch bool) []any {
	if (metas == nil) {
		return []any{taken, items, mismatch}
	} else {
		nb := xalDbaseMetaNb(alHead(metas))
		if (nb == nil) {
			return xalDbaseUnit(alTail(metas), taken, items, mismatch)
		} else {
			nm := stringDowncase(alHead(nb))
			cb := xalDbaseAlloc(xalDbaseHash(nm, 0, alLen(nm), 7), 0, taken)
			return xalDbaseUnit(
				alTail(metas),
				alPut(taken, cb, true),
				alCons(alCat("(xif-meta (__xa_data_base ", formatSexp(nm), " ", alStr(cb), "))"), items),
				alOr(mismatch, func() any { return (!(alEqual(cb, alTail(nb)))) }),
			)
		}
	}
}

// Replay the whole-program tag-base allocation over units 0..n-1 in manifest order; a unit whose isolated interface
// bases differ gets pins for ALL its data types.
func xalDbasePinsLoop(i int64, n int64, imap XalIdxvecmap, taken XalIdxset, pins XalIdxstrmap) XalIdxstrmap {
	if (i >= n) {
		return pins
	} else {
		rec := alGet(imap, i)
		r := xalDbaseUnit(
			func() any { if (rec == nil) { return nil }; return alAt(rec, 1) }(),
			taken,
			nil,
			nil,
		)
		return xalDbasePinsLoop(
			alWrap((i + 1)),
			n,
			imap,
			alAt(r, 0),
			func() any { if alTruthy(alAt(r, 2)) { return alPut(pins, i, stringJoin(reverse(alAt(r, 1)), " ")) }; return pins }(),
		)
	}
}

// Unit index -> space-joined `(xif-meta (__xa_data_base ...))` pin items for every unit whose phase-1 interface bases
// are not the whole-program ones (empty map in the common no-collision case).
func xalDbasePins(imap XalIdxvecmap, n int64) XalIdxstrmap {
	return xalDbasePinsLoop(0, n, imap, map[any]any{}, map[any]any{})
}

// Splice pin items into a "(item ...)\n" interface item list (creating the list when it is empty).
func xalXifItemsWithPins(txt string, pin string) string {
	if (alLen(pin) == 0) {
		return txt
	} else if (alLen(txt) == 0) {
		return alCat("(", pin, ")\n")
	} else {
		return alCat(alSub(txt, 0, alWrap((alLen(txt) - 2))), " ", pin, ")\n")
	}
}

// Interface context extended with the unit index -> pin items map (slot 5) for object compiles.
func xalXifWithPins(ictx []any, pins XalIdxstrmap) []any {
	return []any{
		alAt(ictx, 0),
		alAt(ictx, 1),
		alAt(ictx, 2),
		alAt(ictx, 3),
		alAt(ictx, 4),
		pins,
		alVecGetOr(ictx, 6, nil),
	}
}

// Pin items of unit `idx` from an interface context ("" when the context carries none).
func xalXifPinFor(ictx []any, idx int64) string {
	pm := alVecGetOr(ictx, 5, nil)
	if (pm == nil) {
		return ""
	} else {
		return alNarrow[string](alMapGetOr(pm, idx, ""))
	}
}

// Plan one interface re-derivation round. Mode 'pin re-derives every pinned unit from its pins alone (its isolated
// phase-1 interface with whole-program ADT tag bases, never sibling metas); mode 'rest re-derives every unit whose
// struct/data metas reference a sibling trigger or that imports sibling modules and publishes an interface, skipping
// units whose effective item string is unchanged from `prev-items`. Returns (values jobs plan next-prev-items).
// !caps: (!fs-ro !try)
func xalXifRefinePlan(idx any, mode any, pins any, imap any, ictx any, sums any, origPaths any, paths any, hashes any, sizes any, compKey any, cacheDir any, compilerBin any, secret any, srcMap any, prevItems any, jobs any, plan any) (any, any, any) {
	if (paths == nil) {
		return reverse(jobs), reverse(plan), prevItems
	} else {
		rec := alGet(imap, idx)
		sum := alHead(sums)
		pin := alMapGetOr(pins, idx, "")
		hasIface := alAnd(rec, func() any { return ((!(alAt(rec, 1) == nil)) || (!(alAt(rec, 2) == nil))) })
		needsSib := alAnd(
			(!(alEq(mode, alSym("pin")))),
			func() any {
				return alAnd(
					rec,
					func() any {
						return alOr(
							xalXifSdNeedsRefineP(idx, rec, ictx),
							func() any {
								return alOr(
									xalT21aNeedsRefineP(idx, rec, ictx),
									func() any {
										return alOr(
											alAnd(hasIface, func() any { return (alLen(alAt(sum, 6)) > 0) }),
											func() any {
												return xalXifTgenRetryP(alAt(rec, 1))
											},
										)
									},
								)
							},
						)
					},
				)
			},
		)
		sib := func() any { if alTruthy(needsSib) { return xalXifMetaTextRefine(idx, alAt(sum, 5), alAt(sum, 10), alAt(sum, 6), ictx) }; return "" }()
		items := func() any {
			if alEq(mode, alSym("pin")) {
				return xalXifItemsWithPins("", pin)
			} else if (alLen(sib) == 0) {
				return ""
			} else {
				return xalXifItemsWithPins(sib, pin)
			}
		}()
		unchanged := ((!(alEq(mode, alSym("pin")))) &&
			(alLen(items) > 0) &&
			alEqual(alMapGetOr(prevItems, idx, ""), items))
		if ((alLen(items) == 0) || alTruthy(unchanged)) {
			return xalXifRefinePlan(
				alWrap((idx + 1)),
				mode,
				pins,
				imap,
				ictx,
				alTail(sums),
				alTail(origPaths),
				alTail(paths),
				alTail(hashes),
				alTail(sizes),
				compKey,
				cacheDir,
				compilerBin,
				secret,
				srcMap,
				prevItems,
				jobs,
				plan,
			)
		} else {
			p := alHead(paths)
			h16 := alHead(hashes)
			cachedSrc := func() any { if alTruthy(srcMap) { return alGet(srcMap, idx) }; return nil }()
			src := alOr(cachedSrc, func() any { return xalReadMatchingSource(p, h16) })
			nprev := func() any { if alEq(mode, alSym("pin")) { return prevItems }; return alPut(prevItems, idx, items) }()
			hkey, _ := xalIfaceHeaderKey(src, h16)
			xp := xalXifPath(cacheDir, compKey, xalHash16Multi([]any{"xifr3", hkey, items}))
			txt := xalReadAuthentic(secret, xp)
			if alTruthy(txt) {
				return xalXifRefinePlan(
					alWrap((idx + 1)),
					mode,
					pins,
					imap,
					ictx,
					alTail(sums),
					alTail(origPaths),
					alTail(paths),
					alTail(hashes),
					alTail(sizes),
					compKey,
					cacheDir,
					compilerBin,
					secret,
					srcMap,
					nprev,
					jobs,
					alCons(alCons(idx, alCons(alSym("hit"), txt)), plan),
				)
			} else {
				return xalXifRefinePlan(
					alWrap((idx + 1)),
					mode,
					pins,
					imap,
					ictx,
					alTail(sums),
					alTail(origPaths),
					alTail(paths),
					alTail(hashes),
					alTail(sizes),
					compKey,
					cacheDir,
					compilerBin,
					secret,
					srcMap,
					nprev,
					alCons([]any{
						alSym("iface"),
						compilerBin,
						p,
						items,
						[]any{cacheDir, idx, h16, alHead(origPaths)},
						xp,
						alHead(sizes),
						secret,
					}, jobs),
					alCons(alCons(idx, alCons(alSym("miss"), xp)), plan),
				)
			}
		}
	}
}

// Whether a unit's interface carries the Wave-T14 `(__xa_tgen_retry)` marker: its templates could not expand without
// sibling metas, so its interface is re-derived with them like any other sibling-dependent unit.
func xalXifTgenRetryP(metas XalStrlist) bool {
	if (metas == nil) {
		return nil
	} else if alTruthy(stringEqAt(alHead(metas), 0, "(__xa_tgen_retry")) {
		return true
	} else {
		return xalXifTgenRetryP(alTail(metas))
	}
}

// Parse every planned refined interface (authenticating misses just written) into the index->interface map,
// tracking whether any unit's parsed interface changed.
// !caps: (!fs-ro !try)
func xalXifRefineLoad(plan any, imap any, secret any, changed any) (any, any, any) {
	if (plan == nil) {
		return imap, nil, changed
	} else {
		idx := alHead(alHead(plan))
		ent := alTail(alHead(plan))
		txt := func() any { if alEq(alHead(ent), alSym("hit")) { return alTail(ent) }; return xalReadAuthentic(secret, alTail(ent)) }()
		if (txt == nil) {
			return nil, alCat("Cannot read refined module interface: ", alTail(ent)), nil
		} else {
			rec, perr := xalXifParse(txt)
			if alTruthy(perr) {
				return nil, alCat(perr, ": refined interface"), nil
			} else {
				old := alGet(imap, idx)
				return xalXifRefineLoad(
					alTail(plan),
					alPut(imap, idx, rec),
					secret,
					alOr(changed, func() any { return (!(alEqual(old, rec))) }),
				)
			}
		}
	}
}

// Run one planned interface re-derivation round (`mode` 'pin or 'rest) and load its interfaces into `imap`.
// !caps: (!io !fs !exec !actors !try)
func xalXifRefineRound(mode any, pins any, imap any, ictx any, sums any, origPaths any, paths any, hashes any, sizes any, compKey any, cacheDir any, compilerBin any, secret any, srcMap any, prevItems any, nw any) (any, any, any, any) {
	jobs, plan, nprev := xalXifRefinePlan(
	0,
	mode,
	pins,
	imap,
	ictx,
	sums,
	origPaths,
	paths,
	hashes,
	sizes,
	compKey,
	cacheDir,
	compilerBin,
	secret,
	srcMap,
	prevItems,
	nil,
	nil,
)
	if (plan == nil) {
		return imap, nil, nil, nprev
	} else {
		jerr := xalRunCompileJobs(jobs, nw)
		if alTruthy(jerr) {
			return nil, jerr, nil, nprev
		} else {
			imap2, lerr, changed := xalXifRefineLoad(plan, imap, secret, nil)
			return imap2, lerr, changed, nprev
		}
	}
}

// Fixed-point sibling-interface refinement loop converging multi-hop cross-unit imports and alias chains; fails closed if max-rounds is reached while still changing.
// !caps: (!io !fs !exec !actors !try)
func xalXifRefineFp(round any, maxRounds any, pins any, imap any, ictx any, sums any, origPaths any, paths any, hashes any, sizes any, compKey any, cacheDir any, compilerBin any, secret any, srcMap any, prevItems any, nw any) (any, any) {
	if (round >= maxRounds) {
		return nil, alCat("Link error: XIF1 interface refinement did not converge within ", alStr(maxRounds), " rounds")
	} else {
		imap1, err, changed, nprev := xalXifRefineRound(
	alSym("rest"),
	pins,
	imap,
	ictx,
	sums,
	origPaths,
	paths,
	hashes,
	sizes,
	compKey,
	cacheDir,
	compilerBin,
	secret,
	srcMap,
	prevItems,
	nw,
)
		if alTruthy(err) {
			return nil, err
		} else if (!alTruthy(changed)) {
			return imap1, nil
		} else {
			return xalXifRefineFp(
				alWrap((round + 1)),
				maxRounds,
				pins,
				imap1,
				xalXifContext(imap1, xalListLen(paths), map[any]any{}),
				sums,
				origPaths,
				paths,
				hashes,
				sizes,
				compKey,
				cacheDir,
				compilerBin,
				secret,
				srcMap,
				nprev,
				nw,
			)
		}
	}
}

// Interface phase 2 (N-01/N-02): a unit's isolated interface parses its struct/data fields and sibling imports without
// sibling `type` aliases, struct names, or module interfaces, while its compile sees them; re-derive such interfaces to
// a fixed point with exactly the sibling metas the unit's compile receives so dependents get the same raw-f64/raw-i64
// layout, single-field arity, and qualified imported types. When some unit's isolated ADT tag bases are not the
// whole-program ones, a pins-only round first gives every unit its whole-program bases, so refinement never collides.
// !caps: (!io !fs !exec !actors !try)
func xalXifRefine(imap any, ictx any, sums any, origPaths any, paths any, hashes any, sizes any, compKey any, cacheDir any, compilerBin any, secret any, srcMap any, nw any) (any, any) {
	n := xalListLen(paths)
	maxRounds := func() any { if (n < 8) { return 12 }; return alWrap((n + 4)) }()
	pins := xalDbasePins(imap, n)
	if (alLen(pins) == 0) {
		return xalXifRefineFp(
			0,
			maxRounds,
			pins,
			imap,
			ictx,
			sums,
			origPaths,
			paths,
			hashes,
			sizes,
			compKey,
			cacheDir,
			compilerBin,
			secret,
			srcMap,
			map[any]any{},
			nw,
		)
	} else {
		imap1, perr, _, _ := xalXifRefineRound(
	alSym("pin"),
	pins,
	imap,
	ictx,
	sums,
	origPaths,
	paths,
	hashes,
	sizes,
	compKey,
	cacheDir,
	compilerBin,
	secret,
	srcMap,
	map[any]any{},
	nw,
)
		if alTruthy(perr) {
			return nil, perr
		} else {
			return xalXifRefineFp(
				0,
				maxRounds,
				pins,
				imap1,
				xalXifContext(imap1, n, map[any]any{}),
				sums,
				origPaths,
				paths,
				hashes,
				sizes,
				compKey,
				cacheDir,
				compilerBin,
				secret,
				srcMap,
				map[any]any{},
				nw,
			)
		}
	}
}

// A struct/data type name may be defined by exactly one module: two modules
// defining the same name with different layouts would silently share the type
// tag and confuse every cross-module accessor. Modules that only USE a type
// carry no meta for it, so they are unaffected.
// Unescape the first double-quoted string literal in an XIF1 'M' metadata S-expression.
func xalXifMetaNameLoop(m string, i int64, n int64, start int64, acc XalStrlist) any {
	if (i >= n) {
		return nil
	} else if (alAt(m, i) == 34) {
		return bytesConcat(reverse(alCons(alSub(m, start, i), acc)))
	} else if (alAt(m, i) == 92) {
		if (alWrap((i + 1)) >= n) {
			return nil
		} else {
			c := alAt(m, alWrap((i + 1)))
			rep := func() any {
				if (c == 110) {
					return "\n"
				} else if (c == 116) {
					return "\t"
				} else if (c == 114) {
					return "\r"
				} else if (c == 34) {
					return "\""
				} else if (c == 92) {
					return "\\"
				} else {
					return alSub(m, alWrap((i + 1)), alWrap((i + 2)))
				}
			}()
			return xalXifMetaNameLoop(
				m,
				alWrap((i + 2)),
				n,
				alWrap((i + 2)),
				alCons(rep, alCons(alSub(m, start, i), acc)),
			)
		}
	} else {
		return xalXifMetaNameLoop(m, alWrap((i + 1)), n, start, acc)
	}
}

// Extract the double-quoted struct/data type name from an XIF1 'M' metadata S-expression.
func xalXifMetaName(m string) any {
	q1 := stringFind(m, "\"", 0)
	if (q1 >= 0) {
		return xalXifMetaNameLoop(m, alWrap((q1 + 1)), alLen(m), alWrap((q1 + 1)), nil)
	} else {
		return nil
	}
}

// Duplicate-detection kind and display name of one XIF1 'M' metadata record: a module, a struct/data/trait type
// name, or a (trait, type) impl pair, which two units must never both provide.
func xalXifMetaDupKey(m string) any {
	if alTruthy(xalT15MemberP(xalT15MetaHead(m), []any{"__xa_impl_meta2", "__xa_xif_feat"})) {
		return nil
	} else if alEqual(xalT15MetaHead(m), "__xa_newtype_meta") {
		return xalT21aDupKey(m)
	} else if alTruthy(xalXuHeadP(xalT15MetaHead(m))) {
		return xalXuDupKey(m)
	} else {
		return xalXifMetaDupKey1(m)
	}
}

// Duplicate key of a Wave-T11 record (`xal-xif-meta-dup-key`; a meta2 impl is covered by the overlap pass).
func xalXifMetaDupKey1(m string) any {
	if alEqual(xalT15MetaHead(m), "__xa_impl_meta") {
		r := tryParseLisp(m)
		if (!(alEq(alAt(r, 0), alSym("ok")))) {
			return nil
		} else {
			fs := alAt(r, 1)
			if (!pairp(fs)) {
				return nil
			} else {
				f := alHead(fs)
				if (pairp(f) && (xalListLen(f) >= 3) && stringp(nth(1, f)) && stringp(nth(2, f))) {
					return alCons("impl", alCat(nth(1, f), " for ", nth(2, f)))
				} else {
					return nil
				}
			}
		}
	} else {
		nm := xalXifMetaName(m)
		if (nm == nil) {
			return nil
		} else if (alTruthy(stringEqAt(m, 0, "(__xa_tgen_meta")) || alTruthy(stringEqAt(m, 0, "(__xa_tgen_none"))) {
			return alCons("tgen", nm)
		} else {
			return alCons(func() any { if alTruthy(stringEqAt(m, 0, "(__xa_mod_meta")) { return "mod" }; return "typ" }(), nm)
		}
	}
}

// Message prefix naming what a cross-unit metadata collision duplicates.
func xalXifDupKindMsg(kind string) string {
	if alEqual(kind, "mod") {
		return "Link error: duplicate module "
	} else if alEqual(kind, "impl") {
		return "Link error: duplicate impl of trait "
	} else if alEqual(kind, "tgen") {
		return "Link error: duplicate constrained generic template "
	} else if alEqual(kind, "pimpl") {
		return "Link error: duplicate parameterized impl template transport of trait "
	} else if alEqual(kind, "tdef") {
		return "Link error: duplicate default method template of trait "
	} else {
		return "Link error: duplicate struct/data type "
	}
}

// Check one unit's module, struct/data/trait type, and impl metadata entries against previously seen owners to
// reject cross-file module, type, or (trait, type) impl collisions.
func xalXifDupMetas(ms XalStrlist, idx int64, paths XalStrlist, seen map[string]any) struct{ Head any; Tail map[string]any } {
	if (ms == nil) {
		return struct{ Head any; Tail map[string]any }{Head: nil, Tail: seen}
	} else {
		m := alHead(ms)
		kn := xalXifMetaDupKey(m)
		if (kn == nil) {
			return xalXifDupMetas(alTail(ms), idx, paths, seen)
		} else {
			r := xalT21aDupStep(m, kn, idx, paths, seen)
			if alTruthy(alHead(r)) {
				return r
			} else {
				return xalXifDupMetas(alTail(ms), idx, paths, alTail(r))
			}
		}
	}
}

// `((method . trait) ...)` of every method the `__xa_trait_meta` records of one unit declare.
func xalXifTraitMethodsOf(ms XalStrlist, acc []any) []any {
	if (ms == nil) {
		return acc
	} else {
		m := alHead(ms)
		h := xalT15MetaHead(m)
		r := func() any { if alTruthy(xalT15MemberP(h, []any{"__xa_trait_meta", "__xa_trait_meta2"})) { return tryParseLisp(m) }; return nil }()
		f := func() any { if ((!(r == nil)) && alEq(alAt(r, 0), alSym("ok")) && pairp(alAt(r, 1))) { return alHead(alAt(r, 1)) }; return nil }()
		return xalXifTraitMethodsOf(
			alTail(ms),
			func() any {
				if alEqual(h, "__xa_trait_meta2") {
					return xalT15Trait2Members(f, acc)
				} else if (pairp(f) && (xalListLen(f) == 5) && stringp(nth(1, f))) {
					return xalXifTraitMethNames(nth(4, f), nth(1, f), acc)
				} else {
					return acc
				}
			}(),
		)
	}
}

// Pairs each method name of one trait record's method list with the trait name.
func xalXifTraitMethNames(ms any, tname string, acc []any) []any {
	if (!pairp(ms)) {
		return acc
	} else {
		return xalXifTraitMethNames(
			alTail(ms),
			tname,
			func() any { if (pairp(alHead(ms)) && stringp(alHead(alHead(ms)))) { return alCons(alCons(alHead(alHead(ms)), tname), acc) }; return acc }(),
		)
	}
}

// Names of a unit's packed public top-level definitions (an XSG8 summary's u32-length-prefixed name and u32 arity
// pairs), untyped functions included.
func xalTopOrdNames(tbin string, pos int64, n int64, acc XalStrlist) XalStrlist {
	if (pos >= n) {
		return acc
	} else {
		nm, p1 := xalReadStrAt(tbin, pos)
		return xalTopOrdNames(tbin, alWrap((p1 + 4)), n, alCons(nm, acc))
	}
}

// Records unit `idx` as an owner of every name in `names`.
func xalXifAddOwners(names XalStrlist, idx int64, owners map[string]XalIntlist) map[string]XalIntlist {
	if (names == nil) {
		return owners
	} else {
		return xalXifAddOwners(
			alTail(names),
			idx,
			alPut(owners, alHead(names), alCons(idx, alMapGetOr(owners, alHead(names), nil))),
		)
	}
}

// Names of the XIF1 `S` signatures of one unit: its typed functions and the generated struct / ADT helpers
// (`make-foo`, `foo-p`, `foo-x`, `foo-with-x`, constructors and accessors).
func xalXifSigNames(sigs XalVeclist, acc XalStrlist) XalStrlist {
	if (sigs == nil) {
		return acc
	} else {
		return xalXifSigNames(alTail(sigs), alCons(alAt(alHead(sigs), 0), acc))
	}
}

// Owner map of every name some unit defines for its siblings: XIF1 `S` signatures and, from the XSG8 summaries,
// every public top-level definition.
func xalXifOwnerMap(i int64, n int64, imap XalIdxvecmap, sums XalVeclist, owners map[string]XalIntlist) any {
	if (i >= n) {
		return owners
	} else {
		o1 := xalXifAddOwners(xalXifSigNames(alAt(alGet(imap, i), 2), nil), i, owners)
		tbin := func() any { if pairp(sums) { return alAt(alHead(sums), 4) }; return "" }()
		o2 := func() any { if (alLen(tbin) == 0) { return o1 }; return xalXifAddOwners(xalTopOrdNames(tbin, 0, alLen(tbin), nil), i, o1) }()
		return xalXifOwnerMap(
			alWrap((i + 1)),
			n,
			imap,
			func() any { if pairp(sums) { return alTail(sums) }; return nil }(),
			o2,
		)
	}
}

// First owner of `nm` other than unit `self`, or -1.
func xalXifOtherOwner(ixs XalIntlist, self int64) int64 {
	if (ixs == nil) {
		return -1
	} else if (!(alHead(ixs) == self)) {
		return alHead(ixs)
	} else {
		return xalXifOtherOwner(alTail(ixs), self)
	}
}

// Checks the trait methods of unit `i` against every definition of the other units, every user macro (macros
// expand across all units through the shared macro prelude and per-unit wave expansion), every unqualified
// top-level import (`iowners`, which binds a module member in unqualified call position and captures the method),
// and every binding a module body takes and calls (`sowners`, `xal-scope-owner-map`).
func xalXifTraitCollideUnit(ms []any, i int64, owners map[string]XalIntlist, mowners map[string]int64, iowners map[string]int64, sowners map[string]any, paths XalStrlist) any {
	if (ms == nil) {
		return nil
	} else {
		m := alHead(alHead(ms))
		k := alMapGetOr(mowners, m, -1)
		q := alMapGetOr(iowners, m, -1)
		s := alMapGetOr(sowners, m, nil)
		j := xalXifOtherOwner(alMapGetOr(owners, m, nil), i)
		if (k >= 0) {
			return alCat("Link error: trait method ", m, " of trait ", alTail(alHead(ms)), " (in ", nth(i, paths), ") collides with the definition of macro ", m, " in ", nth(k, paths))
		} else if (q >= 0) {
			return alCat("Link error: trait method ", m, " of trait ", alTail(alHead(ms)), " (in ", nth(i, paths), ") collides with imported name ", m, " in ", nth(q, paths))
		} else if pairp(s) {
			return alCat("Link error: trait method ", m, " of trait ", alTail(alHead(ms)), " (in ", nth(i, paths), ") collides with ", alTail(s), " in ", nth(alHead(s), paths))
		} else if (j >= 0) {
			return alCat("Link error: trait method ", m, " of trait ", alTail(alHead(ms)), " (in ", nth(i, paths), ") collides with the definition of ", m, " in ", nth(j, paths))
		} else {
			return xalXifTraitCollideUnit(alTail(ms), i, owners, mowners, iowners, sowners, paths)
		}
	}
}

// Trait methods resolve by head name in every unit that sees the trait, so a method named like a function another
// unit defines (a struct or ADT helper, a typed or untyped public function), like a user macro of any wave in any
// unit (`mowners`), like an unqualified top-level import (`iowners`) or like a module-scope binding a module body
// calls (`sowners`) would capture calls. Rejects every such pair across the whole manifest, independent of which
// interfaces each unit pulls.
func xalXifTraitCollideCheckWith(imap XalIdxvecmap, sums XalVeclist, n int64, paths XalStrlist, mowners map[string]int64, iowners map[string]int64, sowners map[string]any) any {
	owners := xalXifOwnerMap(0, n, imap, sums, map[any]any{})
	return xalXifTraitCollideLoop(0, n, imap, owners, mowners, iowners, sowners, paths)
}

// Wrapper for `xal-xif-trait-collide-check-with` with no unqualified import or module-scope owners.
func xalXifTraitCollideCheck(imap XalIdxvecmap, sums XalVeclist, n int64, paths XalStrlist, mowners map[string]int64) any {
	return xalXifTraitCollideCheckWith(imap, sums, n, paths, mowners, map[any]any{}, map[any]any{})
}

// Walks every unit's trait records for `xal-xif-trait-collide-check-with`.
func xalXifTraitCollideLoop(i int64, n int64, imap XalIdxvecmap, owners map[string]XalIntlist, mowners map[string]int64, iowners map[string]int64, sowners map[string]any, paths XalStrlist) any {
	if (i >= n) {
		return nil
	} else {
		e := xalXifTraitCollideUnit(
			xalXifTraitMethodsOf(alAt(alGet(imap, i), 1), nil),
			i,
			owners,
			mowners,
			iowners,
			sowners,
			paths,
		)
		if alTruthy(e) {
			return e
		} else {
			return xalXifTraitCollideLoop(alWrap((i + 1)), n, imap, owners, mowners, iowners, sowners, paths)
		}
	}
}

// Tests whether any unit's interface declares a trait.
func xalXifAnyTraitP(i int64, n int64, imap XalIdxvecmap) bool {
	if (i >= n) {
		return nil
	} else if (!(xalXifTraitMethodsOf(alAt(alGet(imap, i), 1), nil) == nil)) {
		return true
	} else {
		return xalXifAnyTraitP(alWrap((i + 1)), n, imap)
	}
}

// Lowercase names of the top-level `defmacro` forms of parsed source forms.
func xalMacroNamesLoop(forms []any, acc XalStrlist) XalStrlist {
	if (!pairp(forms)) {
		return acc
	} else if (pairp(alHead(forms)) &&
		symbolp(alHead(alHead(forms))) &&
		(!(alHead(alHead(forms)) == nil)) &&
		alEqual(stringDowncase(alStr(alHead(alHead(forms)))), "defmacro") &&
		pairp(alTail(alHead(forms))) &&
		symbolp(alHead(alTail(alHead(forms)))) &&
		(!(alHead(alTail(alHead(forms))) == nil))) {
		return xalMacroNamesLoop(
			alTail(forms),
			alCons(stringDowncase(alStr(alHead(alTail(alHead(forms))))), acc),
		)
	} else {
		return xalMacroNamesLoop(alTail(forms), acc)
	}
}

// Top-level `defmacro` names of one unit source (nil when it mentions none or does not parse: its compile reports
// that), after any `#!` line; uses `xal-may-have-defmacro-p` so uppercase and `|...|`-escaped spellings are caught.
func xalSrcMacroNames(src string) XalStrlist {
	if (!alTruthy(xalMayHaveDefmacroP(src))) {
		return nil
	} else {
		n := alLen(src)
		r := tryParseLisp(alSub(src, xalSkipShebang(src, n), n))
		if alEq(alAt(r, 0), alSym("ok")) {
			return xalMacroNamesLoop(alAt(r, 1), nil)
		} else {
			panic("non-exhaustive")
		}
	}
}

// Merges all `(name -> unit-idx)` entries from `src` into `dst`.
func xalMergeOwnerMap(src map[string]int64, dst map[string]int64) map[string]int64 {
	if (alLen(src) == 0) {
		return dst
	} else {
		return xalMergeOwnerKeys(mapKeys(src), src, dst)
	}
}

// Parses the authenticated leading `;; xao-xme-meta: ((macs...) (imps...))` line of an `.xme` file, returning
// `(macs . imps)` or `nil` when missing or malformed.
func xalParseXmeMeta(txt string) any {
	if (!(alTruthy(stringEqAt(txt, 0, ";; xao-xme-meta: ")))) {
		return nil
	} else {
		nl := bytesFindByte(txt, 17, 10)
		if (nl < 0) {
			return nil
		} else {
			r := tryParseLisp(alSub(txt, 17, nl))
			if (alEq(alAt(r, 0), alSym("ok")) && pairp(alAt(r, 1)) && (alTail(alAt(r, 1)) == nil)) {
				hdr := alHead(alAt(r, 1))
				if (pairp(hdr) &&
					pairp(alTail(hdr)) &&
					(alTail(alTail(hdr)) == nil) &&
					alTruthy(xalXifStrListP(alHead(hdr))) &&
					alTruthy(xalXifStrListP(alHead(alTail(hdr))))) {
					return alCons(alHead(hdr), alHead(alTail(hdr)))
				} else {
					return nil
				}
			} else {
				return nil
			}
		}
	}
}

// Records each `(xao-pre-item <uid> (defmacro <name> ...))` of a parsed macro prelude into `acc`.
func xalPreludeMacroOwnersLoop(items []any, nUnits int64, acc map[string]int64) map[string]int64 {
	if (!pairp(items)) {
		return acc
	} else {
		it := alHead(items)
		if (pairp(it) &&
			symbolp(alHead(it)) &&
			(!(alHead(it) == nil)) &&
			alEqual(stringDowncase(alStr(alHead(it))), "xao-pre-item") &&
			pairp(alTail(it)) &&
			numberp(alHead(alTail(it))) &&
			(alHead(alTail(it)) >= 0) &&
			(alHead(alTail(it)) < nUnits) &&
			pairp(alTail(alTail(it))) &&
			(alTail(alTail(alTail(it))) == nil)) {
			form := nth(2, it)
			if (pairp(form) &&
				symbolp(alHead(form)) &&
				(!(alHead(form) == nil)) &&
				alEqual(stringDowncase(alStr(alHead(form))), "defmacro") &&
				pairp(alTail(form)) &&
				symbolp(nth(1, form)) &&
				(!(nth(1, form) == nil))) {
				return xalPreludeMacroOwnersLoop(
					alTail(items),
					nUnits,
					alPut(acc, stringDowncase(alStr(nth(1, form))), alHead(alTail(it))),
				)
			} else {
				return xalPreludeMacroOwnersLoop(alTail(items), nUnits, acc)
			}
		} else {
			return xalPreludeMacroOwnersLoop(alTail(items), nUnits, acc)
		}
	}
}

// Adds every macro from the extracted manifest prelude `pre-txt` (wave-generated macros included) to `acc`.
func xalPreludeMacroOwners(preTxt string, nUnits int64, acc map[string]int64) map[string]int64 {
	if (alLen(preTxt) == 0) {
		return acc
	} else {
		r := tryParseLisp(preTxt)
		if alEq(alAt(r, 0), alSym("ok")) {
			return xalPreludeMacroOwnersLoop(alAt(r, 1), nUnits, acc)
		} else {
			return acc
		}
	}
}

// Macro owner map of the unit sources: each top-level `defmacro` name to the index of a unit defining it. Read only
// when some unit declares a trait.
// !caps: !fs-ro
func xalMacroOwnerMap(paths XalStrlist, i int64, acc map[string]int64) any {
	if (paths == nil) {
		return acc
	} else {
		src := readFile(alHead(paths))
		return xalMacroOwnerMap(
			alTail(paths),
			alWrap((i + 1)),
			func() any { if stringp(src) { return xalPutOwner(xalSrcMacroNames(src), i, acc) }; return acc }(),
		)
	}
}

// Records every `(__xa_mod_meta mname exps ...)` export list from one unit's XIF1 metas into `acc`.
func xalXifModExpsOf(ms XalStrlist, acc map[string]XalStrlist) map[string]XalStrlist {
	if (ms == nil) {
		return acc
	} else {
		m := alHead(ms)
		r := func() any { if alTruthy(stringEqAt(m, 0, "(__xa_mod_meta")) { return tryParseLisp(m) }; return nil }()
		f := func() any { if ((!(r == nil)) && alEq(alAt(r, 0), alSym("ok")) && pairp(alAt(r, 1))) { return alHead(alAt(r, 1)) }; return nil }()
		return xalXifModExpsOf(
			alTail(ms),
			func() any { if (pairp(f) && (xalListLen(f) == 6) && stringp(nth(1, f)) && alTruthy(xalXifStrListP(nth(2, f)))) { return alPut(acc, stringDowncase(nth(1, f)), nth(2, f)) }; return acc }(),
		)
	}
}

// Collects `module-name -> exported-names` from all units' XIF1 metas in `imap`.
func xalImapModExports(i int64, n int64, imap XalIdxvecmap, acc map[string]XalStrlist) map[string]XalStrlist {
	if (i >= n) {
		return acc
	} else {
		return xalImapModExports(alWrap((i + 1)), n, imap, xalXifModExpsOf(alAt(alGet(imap, i), 1), acc))
	}
}

// Records every `(mname exps ...)` entry of `(xao-pre-mods (...))` into `acc`.
func xalPreModEntries(ents []any, acc map[string]XalStrlist) map[string]XalStrlist {
	if (!pairp(ents)) {
		return acc
	} else {
		e := alHead(ents)
		return xalPreModEntries(
			alTail(ents),
			func() any { if (pairp(e) && (xalListLen(e) == 5) && stringp(nth(0, e)) && alTruthy(xalXifStrListP(nth(1, e)))) { return alPut(acc, stringDowncase(nth(0, e)), nth(1, e)) }; return acc }(),
		)
	}
}

// Adds module export lists carried in `(xao-pre-mods ...)` of a parsed macro prelude into `acc`.
func xalPreludeModExportsLoop(items []any, acc map[string]XalStrlist) map[string]XalStrlist {
	if (!pairp(items)) {
		return acc
	} else {
		it := alHead(items)
		if (pairp(it) &&
			symbolp(alHead(it)) &&
			(!(alHead(it) == nil)) &&
			alEqual(stringDowncase(alStr(alHead(it))), "xao-pre-mods") &&
			pairp(alTail(it)) &&
			(alTail(alTail(it)) == nil) &&
			pairp(alHead(alTail(it)))) {
			return xalPreludeModExportsLoop(alTail(items), xalPreModEntries(alHead(alTail(it)), acc))
		} else {
			return xalPreludeModExportsLoop(alTail(items), acc)
		}
	}
}

// Collects module export lists from `pre-txt` (covering macro-only modules omitted from `.xme` XIFs).
func xalPreludeModExports(preTxt string, acc map[string]XalStrlist) map[string]XalStrlist {
	if (alLen(preTxt) == 0) {
		return acc
	} else {
		r := tryParseLisp(preTxt)
		if alEq(alAt(r, 0), alSym("ok")) {
			return xalPreludeModExportsLoop(alAt(r, 1), acc)
		} else {
			return acc
		}
	}
}

// Lowercases symbol elements of an `(import m :only (...))` list onto `acc`.
func xalSymNamesLower(xs []any, acc XalStrlist) XalStrlist {
	if (!pairp(xs)) {
		return acc
	} else if (symbolp(alHead(xs)) && (!(alHead(xs) == nil))) {
		return xalSymNamesLower(alTail(xs), alCons(stringDowncase(alStr(alHead(xs))), acc))
	} else {
		return xalSymNamesLower(alTail(xs), acc)
	}
}

// Prepends all elements of `xs` onto `acc`.
func xalStrPrepend(xs XalStrlist, acc XalStrlist) XalStrlist {
	if (xs == nil) {
		return acc
	} else {
		return xalStrPrepend(alTail(xs), alCons(alHead(xs), acc))
	}
}

// Scans `(import <mod> ...)` options, returning `(has-as has-only . only-syms)`.
func xalImportOpts(opts []any, hasAs bool, hasOnly bool, onlySyms []any) any {
	if (!pairp(opts)) {
		return alCons(hasAs, alCons(hasOnly, onlySyms))
	} else if (symbolp(alHead(opts)) && (!(alHead(opts) == nil)) && pairp(alTail(opts))) {
		k := stringDowncase(alStr(alHead(opts)))
		if alEqual(k, ":as") {
			return xalImportOpts(alTail(alTail(opts)), true, hasOnly, onlySyms)
		} else if alEqual(k, ":only") {
			return xalImportOpts(alTail(alTail(opts)), hasAs, true, alHead(alTail(opts)))
		} else {
			return xalImportOpts(alTail(opts), hasAs, hasOnly, onlySyms)
		}
	} else {
		return xalImportOpts(alTail(opts), hasAs, hasOnly, onlySyms)
	}
}

// `(name . "imported <mod>/<name>")` of each name the unqualified `(import ...)` clauses of a module body bind.
func xalModImportNames(body []any, modExps map[string]XalStrlist, acc []any) []any {
	if (!pairp(body)) {
		return acc
	} else {
		f := alHead(body)
		return xalModImportNames(
			alTail(body),
			modExps,
			func() any {
				if (alEqual(xalFormHead(f), "import") &&
					pairp(alTail(f)) &&
					symbolp(alHead(alTail(f))) &&
					(!(alHead(alTail(f)) == nil))) {
					tname := stringDowncase(alStr(alHead(alTail(f))))
					op := xalImportOpts(alTail(alTail(f)), nil, nil, nil)
					names := func() any {
						if alTruthy(alHead(op)) {
							return nil
						} else if alTruthy(alHead(alTail(op))) {
							return xalSymNamesLower(alTail(alTail(op)), nil)
						} else {
							return alMapGetOr(modExps, tname, nil)
						}
					}()
					return xalImportedDescs(names, tname, acc)
				} else {
					return acc
				}
			}(),
		)
	}
}

// Pairs each name of `names` with its `imported <mod>/<name>` description.
func xalImportedDescs(names XalStrlist, tname string, acc []any) []any {
	if (names == nil) {
		return acc
	} else {
		return xalImportedDescs(
			alTail(names),
			tname,
			alCons(alCons(alHead(names), alCat("imported ", tname, "/", alHead(names))), acc),
		)
	}
}

// Enforce that every module and struct/data/type name across the manifest is defined by at most one unit.
func xalXifDupCheck(i int64, n int64, imap XalIdxvecmap, paths XalStrlist, seen map[string]any) any {
	if (i >= n) {
		return xalXuCoherence(n, imap, paths)
	} else {
		r := xalXifDupMetas(alAt(alGet(imap, i), 1), i, paths, seen)
		if alTruthy(alHead(r)) {
			return alHead(r)
		} else {
			return xalXifDupCheck(alWrap((i + 1)), n, imap, paths, alTail(r))
		}
	}
}

// Index XIF1 trigger tokens to the list of unit indices that provide matching struct/data metadata.
func xalXifIndexTrigs(trigs XalStrlist, idx int64, tmap map[string]XalIntlist) map[string]XalIntlist {
	if (trigs == nil) {
		return tmap
	} else {
		return xalXifIndexTrigs(
			alTail(trigs),
			idx,
			alPut(tmap, alHead(trigs), alCons(idx, alMapGetOr(tmap, alHead(trigs), nil))),
		)
	}
}

// Index XIF1 typed/unique function signatures by full name and by module prefix (supporting hierarchical modules a/b/fn).
func xalXifIndexSigs(sigs XalVeclist, idx int64, smap XalVecmap, msmap map[string]XalStrlist) []any {
	if (sigs == nil) {
		return []any{smap, msmap}
	} else {
		sg := alHead(sigs)
		nm := alAt(sg, 0)
		sl := xalXifLastSlash(nm, 0, alLen(nm), -1)
		nms := func() any { if (sl > 0) { return alPut(msmap, alSub(nm, 0, sl), alCons(nm, alMapGetOr(msmap, alSub(nm, 0, sl), nil))) }; return msmap }()
		return xalXifIndexSigs(alTail(sigs), idx, alPut(smap, nm, []any{idx, alAt(sg, 1), alAt(sg, 2)}), nms)
	}
}

// Build the cross-module trigger, signature, and module-prefix maps across all loaded XIF1 interfaces.
func xalXifIndexLoop(i int64, n int64, imap XalIdxvecmap, tmap map[string]XalIntlist, smap XalVecmap, msmap map[string]XalStrlist) []any {
	if (i >= n) {
		return []any{tmap, smap, msmap}
	} else {
		rec := alGet(imap, i)
		tm2 := xalXifIndexTrigs(alAt(rec, 0), i, tmap)
		sm := xalXifIndexSigs(alAt(rec, 2), i, smap, msmap)
		return xalXifIndexLoop(alWrap((i + 1)), n, imap, tm2, alAt(sm, 0), alAt(sm, 1))
	}
}

// Interface context vec: 0:imap 1:trig-map 2:sig-map 3:module-prefix sig-name map 4:stdlib-override set 5:pins 6:t21-info
func xalXifContext(imap XalIdxvecmap, n int64, ovr XalStrset) []any {
	ix := xalXifIndexLoop(0, n, imap, map[any]any{}, map[any]any{}, map[any]any{})
	return []any{imap, alAt(ix, 0), alAt(ix, 1), alAt(ix, 2), ovr, nil, xalT21aBuildInfo(imap)}
}

// Lowercased user top-level definition names that shadow a stdlib export (`std` = gmap0 keys), so callers in
// other units stop treating them as the read-only builtin borrows (`xif-ustd` items, U4).
func xalStdlibOverrides(sums XalVeclist, std XalIntmap, acc XalStrset) XalStrset {
	if (sums == nil) {
		return acc
	} else {
		tbin := alAt(alHead(sums), 4)
		return xalStdlibOverrides(alTail(sums), std, xalStdlibOverridesBin(tbin, 0, alLen(tbin), std, acc))
	}
}

// Add every name of one packed `top-ord` table (u32-length name + u32 arity) that is also a stdlib export.
func xalStdlibOverridesBin(tbin string, pos int64, n int64, std XalIntmap, acc XalStrset) XalStrset {
	if (pos >= n) {
		return acc
	} else {
		nm, p1 := xalReadStrAt(tbin, pos)
		low := stringDowncase(nm)
		return xalStdlibOverridesBin(
			tbin,
			alWrap((p1 + 4)),
			n,
			std,
			func() any { if alHas(std, low) { return alPut(acc, low, true) }; return acc }(),
		)
	}
}

// Arity map of generated/typed names so unqualified siblings resolve as externs
func xalXifSeedGmap(names XalStrlist, smap XalVecmap, gmap XalIntmap) XalIntmap {
	if (names == nil) {
		return gmap
	} else {
		nm := alHead(names)
		return xalXifSeedGmap(
			alTail(names),
			smap,
			func() any { if alHas(gmap, nm) { return gmap }; return alPut(gmap, nm, alAt(alGet(smap, nm), 1)) }(),
		)
	}
}

// Collect the set of signature names defined by the current unit so it never imports its own XIF stubs.
func xalXifSelfNames(sigs XalVeclist, acc XalStrset) XalStrset {
	if (sigs == nil) {
		return acc
	} else {
		return xalXifSelfNames(alTail(sigs), alPut(acc, alAt(alHead(sigs), 0), true))
	}
}

// Record all sibling unit indices (excluding self) triggered by a referenced symbol.
func xalXifAddIdxs(idxs XalIntlist, self int64, mods XalIdxset) XalIdxset {
	if (idxs == nil) {
		return mods
	} else {
		return xalXifAddIdxs(
			alTail(idxs),
			self,
			func() any { if (alHead(idxs) == self) { return mods }; return alPut(mods, alHead(idxs), true) }(),
		)
	}
}

// Record a referenced sibling XIF1 signature name when owned by a different unit, validating its producer's t21 marker.
func xalXifAddSig(nm string, self int64, ictx []any, sigs XalStrset) XalStrset {
	rec := alGet(alAt(ictx, 2), nm)
	if (alTruthy(rec) && (!(alAt(rec, 0) == self))) {
		xalT21aChkProducer(alAt(rec, 0), ictx)
		return alNarrow[XalStrset](alPut(sigs, nm, true))
	} else {
		return sigs
	}
}

// Record all sibling XIF1 signature names exported by an imported module.
func xalXifAddSigNames(names XalStrlist, self int64, ictx []any, sigs XalStrset) XalStrset {
	if (names == nil) {
		return sigs
	} else {
		return xalXifAddSigNames(alTail(names), self, ictx, xalXifAddSig(alHead(names), self, ictx, sigs))
	}
}

// Look up unit indices triggered by `tok` (also matching the base type name when `tok` carries a `!` or `&` prefix).
func xalXifTrigIdxs(tok string, tmap map[string]XalIntlist) XalIntlist {
	hit := alMapGetOr(tmap, tok, nil)
	if ((hit == nil) && (alLen(tok) > 1) && ((alAt(tok, 0) == 33) || (alAt(tok, 0) == 38))) {
		return alNarrow[XalIntlist](alMapGetOr(tmap, alSub(tok, 1, alLen(tok)), nil))
	} else {
		return hit
	}
}

// Scan a unit's external candidate tokens to find which sibling XIF1 metas and typed signatures it depends on.
func xalXifScanCands(cbin string, pos int64, n int64, self int64, ictx []any, mods XalIdxset, sigs XalStrset) []any {
	if (pos >= n) {
		return []any{mods, sigs}
	} else {
		tok, np := xalReadStrAt(cbin, pos)
		return xalXifScanCands(
			cbin,
			np,
			n,
			self,
			ictx,
			xalXifAddIdxs(xalXifTrigIdxs(tok, alAt(ictx, 1)), self, mods),
			xalXifAddSig(tok, self, ictx, sigs),
		)
	}
}

// Scan locally-defined symbol tokens against the XIF1 trigger map only so sibling type/struct/data metas stay visible.
func xalXifScanMetaTrigs(pbin string, pos int64, n int64, self int64, tmap map[string]XalIntlist, mods XalIdxset) XalIdxset {
	if (pos >= n) {
		return mods
	} else {
		tok, np := xalReadStrAt(pbin, pos)
		return xalXifScanMetaTrigs(
			pbin,
			np,
			n,
			self,
			tmap,
			xalXifAddIdxs(xalXifTrigIdxs(tok, tmap), self, mods),
		)
	}
}

// Scan a unit's imported module names to include their 'mod:<m>' metadata triggers and exported XIF1 signatures.
func xalXifScanImports(ibin string, pos int64, n int64, self int64, ictx []any, mods XalIdxset, sigs XalStrset) []any {
	if (pos >= n) {
		return []any{mods, sigs}
	} else {
		m, np := xalReadStrAt(ibin, pos)
		return xalXifScanImports(
			ibin,
			np,
			n,
			self,
			ictx,
			xalXifAddIdxs(alMapGetOr(alAt(ictx, 1), alCat("mod:", m), nil), self, mods),
			xalXifAddSigNames(alMapGetOr(alAt(ictx, 3), m, nil), self, ictx, sigs),
		)
	}
}

// Format all referenced sibling units' metadata S-expressions into (xif-meta ...) entries, validating each producer.
func xalXifMetaItems(idxs XalIntlist, ictx []any, acc XalStrlist) XalStrlist {
	if (idxs == nil) {
		return acc
	} else {
		xalT21aChkProducer(alHead(idxs), ictx)
		return xalXifMetaItems(
			alTail(idxs),
			ictx,
			xalXifMetaItemsOne(alAt(alGet(alAt(ictx, 0), alHead(idxs)), 1), acc),
		)
	}
}

// Wrap each public raw metadata S-expression from one sibling unit in an '(xif-meta ...)' form, skipping linker-only private __xa_data_base
// reservations and the Wave-T14 __xa_tgen_retry marker.
func xalXifMetaItemsOne(metas XalStrlist, acc XalStrlist) XalStrlist {
	if (metas == nil) {
		return acc
	} else if (alTruthy(stringEqAt(alHead(metas), 0, "(__xa_data_base")) ||
		alTruthy(stringEqAt(alHead(metas), 0, "(__xa_tgen_retry"))) {
		return xalXifMetaItemsOne(alTail(metas), acc)
	} else {
		return xalXifMetaItemsOne(alTail(metas), alCons(alCat("(xif-meta ", alHead(metas), ")\n"), acc))
	}
}

// Format sorted referenced sibling signatures into '(xif-sig "<name>" <arity> <stub>)' entries with escaped string literals.
func xalXifSigItems(names XalStrlist, smap XalVecmap, acc XalStrlist) XalStrlist {
	if (names == nil) {
		return acc
	} else {
		r := alGet(smap, alHead(names))
		return xalXifSigItems(
			alTail(names),
			smap,
			alCons(bytesConcat([]any{"(xif-sig ", formatSexp(alHead(names)), " ", alStr(alAt(r, 1)), " ", alAt(r, 2), ")\n"}), acc),
		)
	}
}

// Pair each fixnum unit index with a dummy value so xal-sort-by-car-fx can sort indices.
func xalXifPairs(xs XalIntlist, acc []XalIntpair) []XalIntpair {
	if (xs == nil) {
		return acc
	} else {
		return xalXifPairs(alTail(xs), alCons(alCons(alHead(xs), 0), acc))
	}
}

// Extract the sorted fixnum unit indices back out of dummy-paired tuples.
func xalXifCars[A any, B any](xs []struct{ Head A; Tail B }, acc []A) []A {
	if (xs == nil) {
		return reverse(acc)
	} else {
		return xalXifCars(alTail(xs), alCons(alHead(alHead(xs)), acc))
	}
}

// Sort a list of unit indices ascending for deterministic XIF1 metadata ordering and cache keys.
func xalXifSortFx(xs XalIntlist) XalIntlist {
	return xalXifCars(xalSortByCarFx(xalXifPairs(xs, nil)), nil)
}

// Explicit-stack walk collecting the lowercased names of every non-nil symbol in a parsed S-expression.
func xalXifSymsLoop(stk any, acc XalStrlist) XalStrlist {
	if (stk == nil) {
		return acc
	} else {
		x := alHead(stk)
		if pairp(x) {
			return xalXifSymsLoop(alCons(alHead(x), alCons(alTail(x), alTail(stk))), acc)
		} else if (symbolp(x) && (!(x == nil))) {
			return xalXifSymsLoop(alTail(stk), alCons(stringDowncase(alStr(x)), acc))
		} else {
			return xalXifSymsLoop(alTail(stk), acc)
		}
	}
}

// The same walk, also taking string atoms as names. A Wave-T9C trait or impl record spells its trait, its
// target type and its methods as strings, and they are exactly the triggers of every unit that declares or
// implements that trait, so pulling one of those records must pull all of them: a unit that sees only some
// of the program's impls would dispatch differently depending on manifest order.
func xalXifSymsStrLoop(stk any, acc XalStrlist) XalStrlist {
	if (stk == nil) {
		return acc
	} else {
		x := alHead(stk)
		if pairp(x) {
			return xalXifSymsStrLoop(alCons(alHead(x), alCons(alTail(x), alTail(stk))), acc)
		} else if (symbolp(x) && (!(x == nil))) {
			return xalXifSymsStrLoop(alTail(stk), alCons(stringDowncase(alStr(x)), acc))
		} else if (stringp(x) && (alLen(x) > 0)) {
			return xalXifSymsStrLoop(alTail(stk), alCons(stringDowncase(x), acc))
		} else {
			return xalXifSymsStrLoop(alTail(stk), acc)
		}
	}
}

// Trigger tokens of one pulled metadata or stub text: symbols everywhere, and the string-spelled names of a
// Wave-T9C trait or impl record as well.
func xalXifMetaTrigSyms(txt string) XalStrlist {
	r := tryParseLisp(txt)
	if (!(alEq(alAt(r, 0), alSym("ok")))) {
		return nil
	} else if (alTruthy(stringEqAt(txt, 0, "(__xa_trait_meta")) ||
		alTruthy(stringEqAt(txt, 0, "(__xa_impl_meta"))) {
		return xalXifSymsStrLoop([]any{alAt(r, 1)}, nil)
	} else {
		return xalXifSymsLoop([]any{alAt(r, 1)}, nil)
	}
}

// Seed the transitive meta closure with the stub text of every pulled sibling signature and the metas of
// every sibling unit a direct trigger already pulled.
func xalXifClosureSeed(snames XalStrlist, smap XalVecmap, idxs XalIntlist, imap XalIdxvecmap, acc XalStrlist) XalStrlist {
	if (!(snames == nil)) {
		return xalXifClosureSeed(
			alTail(snames),
			smap,
			idxs,
			imap,
			alCons(alAt(alGet(smap, alHead(snames)), 2), acc),
		)
	} else if (!(idxs == nil)) {
		return xalXifClosureSeed(
			nil,
			smap,
			alTail(idxs),
			imap,
			append(alAt(alGet(imap, alHead(idxs)), 1), acc),
		)
	} else {
		return acc
	}
}

// Pull each not-yet-pulled sibling unit (never self) providing a trigger, queueing its metas; returns (mods . texts).
func xalXifClosureIdxs(idxs XalIntlist, self int64, imap XalIdxvecmap, mods XalIdxset, texts XalStrlist) any {
	if (idxs == nil) {
		return alCons(mods, texts)
	} else if ((alHead(idxs) == self) || alHas(mods, alHead(idxs))) {
		return xalXifClosureIdxs(alTail(idxs), self, imap, mods, texts)
	} else {
		return xalXifClosureIdxs(
			alTail(idxs),
			self,
			imap,
			alPut(mods, alHead(idxs), true),
			append(alAt(alGet(imap, alHead(idxs)), 1), texts),
		)
	}
}

// Resolve every symbol token against the trigger map, pulling the units that define them; returns (mods . texts).
func xalXifClosureAdd(toks XalStrlist, self int64, ictx []any, mods XalIdxset, texts XalStrlist) any {
	if (toks == nil) {
		return alCons(mods, texts)
	} else {
		r := xalXifClosureIdxs(xalXifTrigIdxs(alHead(toks), alAt(ictx, 1)), self, alAt(ictx, 0), mods, texts)
		return xalXifClosureAdd(alTail(toks), self, ictx, alHead(r), alTail(r))
	}
}

// Worklist closure: a type alias, struct, or data name mentioned by a pulled stub or meta pulls its defining
// unit's metas too, so a `!T` alias defined in a third unit still expands in the caller's stubs (U7).
func xalXifMetaClosure(texts XalStrlist, self int64, ictx []any, mods XalIdxset) XalIdxset {
	if (texts == nil) {
		return mods
	} else {
		r := xalXifClosureAdd(xalXifMetaTrigSyms(alHead(texts)), self, ictx, mods, alTail(texts))
		return xalXifMetaClosure(alTail(r), self, ictx, alHead(r))
	}
}

// Collect the caller's external references that some user unit defines over a stdlib export (U4).
func xalXifUstdScan(cbin string, pos int64, n int64, ovr XalStrset, acc XalStrset) XalStrset {
	if (pos >= n) {
		return acc
	} else {
		tok, np := xalReadStrAt(cbin, pos)
		return xalXifUstdScan(
			cbin,
			np,
			n,
			ovr,
			func() any { if alHas(ovr, stringDowncase(tok)) { return alPut(acc, tok, true) }; return acc }(),
		)
	}
}

// Format `(xif-ustd "<name>")` items: the named stdlib function is a sibling unit's user definition.
func xalXifUstdItems(names XalStrlist, acc XalStrlist) XalStrlist {
	if (names == nil) {
		return acc
	} else {
		return xalXifUstdItems(
			alTail(names),
			alCons(bytesConcat([]any{"(xif-ustd ", formatSexp(alHead(names)), ")\n"}), acc),
		)
	}
}

// Metadata texts of a set of pulled sibling units, in index order.
func xalXifModsMetas(idxs XalIntlist, imap XalIdxvecmap, acc XalStrlist) XalStrlist {
	if (idxs == nil) {
		return acc
	} else {
		return xalXifModsMetas(alTail(idxs), imap, append(alAt(alGet(imap, alHead(idxs)), 1), acc))
	}
}

// Add the mangled impl-helper names of one `__xa_impl_meta` text that some sibling unit actually defines.
func xalXifImplNamesOf(m string, smap XalVecmap, acc XalStrset) XalStrset {
	r := tryParseLisp(m)
	if (!(alEq(alAt(r, 0), alSym("ok")))) {
		return acc
	} else {
		fs := alAt(r, 1)
		f := func() any { if pairp(fs) { return alHead(fs) }; return nil }()
		if (pairp(f) && (xalListLen(f) >= 4)) {
			return xalXifImplNamesLoop(nth(3, f), smap, acc)
		} else {
			return acc
		}
	}
}

// Collect each `("<method>" "<mangled>")` pair's mangled name that the manifest's signature map knows.
func xalXifImplNamesLoop(ps any, smap XalVecmap, acc XalStrset) XalStrset {
	if (!pairp(ps)) {
		return acc
	} else {
		p := alHead(ps)
		nm := func() any { if (pairp(p) && pairp(alTail(p)) && stringp(nth(1, p))) { return nth(1, p) }; return nil }()
		return xalXifImplNamesLoop(
			alTail(ps),
			smap,
			func() any { if (alTruthy(nm) && alHas(smap, nm)) { return alPut(acc, nm, true) }; return acc }(),
		)
	}
}

// Fold every `__xa_impl_meta` of the pulled sibling units into the set of mangled impl-helper names.
func xalXifImplNames(metas XalStrlist, smap XalVecmap, acc XalStrset) XalStrset {
	if (metas == nil) {
		return acc
	} else {
		return xalXifImplNames(
			alTail(metas),
			smap,
			func() any { if alTruthy(stringEqAt(alHead(metas), 0, "(__xa_impl_meta")) { return xalXifImplNamesOf(alHead(metas), smap, acc) }; return acc }(),
		)
	}
}

// Encode a sorted name list the way a unit's candidate-reference binary does (u32 length, then bytes).
func xalXifNamesBin(names XalStrlist, acc XalStrlist) string {
	if (names == nil) {
		return bytesConcat(reverse(acc))
	} else {
		return xalXifNamesBin(alTail(names), alCons(alCat(bytesU32(alLen(alHead(names))), alHead(names)), acc))
	}
}

// Sibling units whose metas module `self` pulls (direct triggers from external and locally-pruned tokens, imports, and
// the transitive meta closure), the sorted sibling signature names it references, the mangled Wave-T9C impl-helper
// names those units publish plus every name a pulled Wave-T14 template mentions or a pulled refinement mark calls
// (Wave-T18D), and the externs its link lists declare: `(vec mods snames extra-ref-bin link-map)`. A unit that calls a trait method never spells an impl
// helper, because Pass B rewrites the call to one only after the linker has fixed the unit's externs and stubs, so
// those names are added here or the direct dispatch would reach an undeclared symbol.
func xalXifModsFor(self int64, cbin string, pbin string, ibin string, ictx []any) []any {
	r1 := xalXifScanCands(cbin, 0, alLen(cbin), self, ictx, map[any]any{}, map[any]any{})
	m1 := func() any { if (alLen(pbin) == 0) { return alAt(r1, 0) }; return xalXifScanMetaTrigs(pbin, 0, alLen(pbin), self, alAt(ictx, 1), alAt(r1, 0)) }()
	r2 := func() any { if (alLen(ibin) == 0) { return []any{m1, alAt(r1, 1)} }; return xalXifScanImports(ibin, 0, alLen(ibin), self, ictx, m1, alAt(r1, 1)) }()
	snames := xalSortStrList(mapKeys(alAt(r2, 1)))
	seed := xalXifClosureSeed(snames, alAt(ictx, 2), mapKeys(alAt(r2, 0)), alAt(ictx, 0), nil)
	tg := xalTgenExtend(
		self,
		ictx,
		xalXifMetaClosure(seed, self, ictx, alAt(r2, 0)),
		alAt(r2, 1),
		map[any]any{},
		0,
		xalTgenBinNames(pbin, 0, alLen(pbin), map[any]any{}),
	)
	mods := alAt(tg, 0)
	mk := xalXifMarkSigNames(
		xalXifModsMetas(xalXifSortFx(mapKeys(mods)), alAt(ictx, 0), nil),
		alAt(ictx, 2),
		map[any]any{},
	)
	snames2 := xalSortStrList(mapKeys(xalXifUnionKeys(mapKeys(mk), alAt(tg, 1))))
	impls := xalSortStrList(
		mapKeys(
			xalXifImplNames(
				xalXifModsMetas(xalXifSortFx(mapKeys(mods)), alAt(ictx, 0), nil),
				alAt(ictx, 2),
				map[any]any{},
			),
		),
	)
	xnames := xalSortStrList(mapKeys(xalXifUnionKeys(impls, xalXifUnionKeys(mapKeys(mk), alAt(tg, 2)))))
	return []any{
		mods,
		func() any { if (impls == nil) { return snames2 }; return xalSortStrList(append(impls, snames2)) }(),
		func() any { if (xnames == nil) { return "" }; return xalXifNamesBin(xnames, nil) }(),
		xalTgenLinkMap(alAt(tg, 3), map[any]any{}),
	}
}

// Adds to `acc` every sibling signature name (a key of `smap`) that the slot-5 refinement predicate of a pulled
// `__xa_type_meta` calls, so a unit importing a refined alias whose predicate calls a helper of the declaring
// unit also receives that helper's stub.
func xalXifMarkSigNames(metas XalStrlist, smap XalVecmap, acc XalStrset) XalStrset {
	if (metas == nil) {
		return acc
	} else {
		return xalXifMarkSigNames(
			alTail(metas),
			smap,
			func() any {
				if alTruthy(stringEqAt(alHead(metas), 0, "(__xa_type_meta")) {
					r := tryParseLisp(alHead(metas))
					if (alEq(alAt(r, 0), alSym("ok")) &&
						pairp(alAt(r, 1)) &&
						pairp(alHead(alAt(r, 1))) &&
						(xalListLen(alHead(alAt(r, 1))) == 6) &&
						pairp(nth(5, alHead(alAt(r, 1))))) {
						return xalXifMarkSyms([]any{nth(5, alHead(alAt(r, 1)))}, smap, acc, 0)
					} else {
						return acc
					}
				} else {
					return acc
				}
			}(),
		)
	}
}

// Worklist worker of `xal-xif-mark-sig-names` over one mark's nodes (bounded by the mark node budget).
// local
func xalXifMarkSyms(stk []any, smap XalVecmap, acc XalStrset, n int64) XalStrset {
	if ((stk == nil) || (n > 4096)) {
		return acc
	} else if pairp(alHead(stk)) {
		return xalXifMarkSyms(
			alCons(alHead(alHead(stk)), alCons(alTail(alHead(stk)), alTail(stk))),
			smap,
			acc,
			alWrap((n + 1)),
		)
	} else if (symbolp(alHead(stk)) && (!(alHead(stk) == nil)) && alHas(smap, alStr(alHead(stk)))) {
		return xalXifMarkSyms(alTail(stk), smap, alPut(acc, alStr(alHead(stk)), true), alWrap((n + 1)))
	} else {
		return xalXifMarkSyms(alTail(stk), smap, acc, alWrap((n + 1)))
	}
}

// A name set holding a list's names and a set's keys.
func xalXifUnionKeys(xs XalStrlist, set XalStrset) XalStrset {
	if (xs == nil) {
		return set
	} else {
		return xalXifUnionKeys(alTail(xs), alPut(set, alHead(xs), true))
	}
}

// Only the `(xif-meta ...)` items module `self`'s compile receives grouped by producer (or "" when none), the input of interface phase 2.
func xalXifMetaTextFor(self int64, cbin string, pbin string, ibin string, ictx []any) string {
	return xalT21aMetaTextFor(alAt(xalXifModsFor(self, cbin, pbin, ibin, ictx), 0), ictx)
}

// Phase-2 sibling items for module `self`. While some unit's isolated interface still names a sibling newtype without
// the t21 marker only its own phase-2 re-derivation adds (`xal-t21a-any-pending-p`), those producers' groups are
// marked as this build's own (`xal-t21a-relax-pending`), so mutually dependent units refine in the same round; the
// strict producer check still runs on the final interfaces every object compile reads (fail closed).
func xalXifMetaTextRefine(self int64, cbin string, pbin string, ibin string, ictx []any) string {
	return xalXifMetaTextFor(
		self,
		cbin,
		pbin,
		ibin,
		func() any { if alTruthy(xalT21aAnyPendingP(ictx)) { return xalT21aRelaxPending(ictx) }; return ictx }(),
	)
}

// Interface item text for module `self` (or "" when it references no sibling interface names)
func xalXifTextFor(self int64, cbin string, pbin string, ibin string, ictx []any) string {
	return xalXifTextOf(xalXifModsFor(self, cbin, pbin, ibin, ictx), cbin, ictx)
}

// Interface item text grouped by producer with `(xif-unit ...)` boundaries, from an already computed `xal-xif-mods-for` result.
func xalXifTextOf(ms []any, cbin string, ictx []any) string {
	mods := alAt(ms, 0)
	snames := alAt(ms, 1)
	ustd := xalXifUstdScan(cbin, 0, alLen(cbin), alAt(ictx, 4), map[any]any{})
	if ((xalListLen(mapKeys(mods)) == 0) && (snames == nil) && (xalListLen(mapKeys(ustd)) == 0)) {
		return ""
	} else {
		return xalT21aTextOf(mods, snames, ustd, ictx)
	}
}

// Drop extern entries shadowed by a unit's own XIF1-declared generated or typed definitions.
func xalXifDropSelf[V any](exts []struct{ Head string; Tail V }, selfNames XalStrset, acc []struct{ Head string; Tail V }) []struct{ Head string; Tail V } {
	if (exts == nil) {
		return reverse(acc)
	} else {
		return xalXifDropSelf(
			alTail(exts),
			selfNames,
			func() any { if alHas(selfNames, alHead(alHead(exts))) { return acc }; return alCons(alHead(exts), acc) }(),
		)
	}
}

// Combine per-unit structural declaration hashes into one manifest-wide hash for cache coherence.
func xalCollectGlobalDeclsH16(sums XalVeclist, hasAny bool, acc XalStrlist) string {
	if (sums == nil) {
		if alTruthy(hasAny) {
			return xalHash16Multi(reverse(acc))
		} else {
			return ""
		}
	} else {
		dbin := alAt(alHead(sums), 7)
		return xalCollectGlobalDeclsH16(
			alTail(sums),
			alOr(hasAny, func() any { return (alLen(dbin) > 0) }),
			alCons(dbin, acc),
		)
	}
}

