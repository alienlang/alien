# [Alien pure view (python) | 254 fns, 0 structs | 48 effectful]
# effects: sys-exec=5, spawn=3
from __future__ import annotations
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_bool(x): return True if x else None  # Alien predicates return True or None (nil)
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
def al_or(a, b): return a if al_truthy(a) else b()  # Alien `or`: first non-nil operand
def al_eq(a, b):  # eq: identity (integers by value; bool != int, int != float); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    return True if (type(a) is int and type(b) is int and a == b) else None
def al_equal(a, b):  # equal: structural (bool != int, int != float, NaN != NaN, type-exact dict keys); returns True or None
    if (a is None or a is False) and (b is None or b is False): return True
    if type(a) is not type(b): return None
    if type(a) is float: return True if a == b else None
    if isinstance(a, (list, tuple)): return True if len(a) == len(b) and all(al_equal(x, y) is True for x, y in zip(a, b)) else None
    if isinstance(a, dict):
        if len(a) != len(b): return None
        bm = {(type(bk), bk): (bk, bv) for bk, bv in b.items()}
        for k, v in a.items():
            hit = bm.get((type(k), k))
            if hit is None or al_equal(k, hit[0]) is not True or al_equal(v, hit[1]) is not True: return None
        return True
    if hasattr(a, "__dataclass_fields__"): return True if all(al_equal(getattr(a, f), getattr(b, f)) is True for f in a.__dataclass_fields__) else None
    return True if (a is b or a == b) else None
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: nil -> 0, strings are byte strings (UTF-8 length), vectors/lists by element count
    return 0 if v is None else (len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v))
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
def al_map_get_or(m, k, d):  # preserves nil values when key is present
    if not isinstance(m, dict): raise TypeError("map-get-or: expected map")
    return m[k] if k in m else d
def al_vec_get_or(v, i, d):  # negative i counts from the end; out of range returns default
    if not isinstance(v, list): raise TypeError("vec-get-or: expected vec")
    if type(i) is not int: raise TypeError("index must be an integer")
    k = i + len(v) if i < 0 else i
    return v[k] if 0 <= k < len(v) else d
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Send one initial job to each spawned actor worker and return remaining queued jobs plus active count.
# !caps: !actors
def xal_dispatch_init[A](pids: list[Pid], jobs: list[A], pending: int):
    if ((pids is None) or (jobs is None)):
        return (jobs, pending)
    else:
        send(head(pids), head(jobs))
        return xal_dispatch_init(tail(pids), tail(jobs), al_wrap((pending + 1)))

# 8a. Parallel Source Content Hashing (keeps 3.5MB+ source strings OFF main thread GC heap!)
# Read a source file under xa-try, returning nil on I/O error.
# !caps: (!fs-ro !try)
def xal_read_input(path: str):
    result = xa_try((lambda : read_file(path)))
    if al_eq(al_at(result, 0), sym("ok")):
        return al_at(result, 1)
    else:
        return None

# Stat and read a non-directory file without !try for worker actor contexts.
# !caps: !fs-ro
def xal_read_input_notry(path: str):
    st = sys_stat(path)
    if ((st is None) or al_truthy(nth(3, st))):
        return None
    else:
        return read_file(path)

# Stat, read, and SHA-256 hash a worker's assigned batch of source files off the main heap.
# !caps: (!fs-ro !try)
def xal_hash_batch_loop(items: list[XalIntstrpair], acc: XalVeclist) -> list[Any]:
    if (items is None):
        return [sym("ok"), reverse(acc)]
    else:
        it = head(items)
        idx = head(it)
        p = tail(it)
        st = xal_stat_quiet(p)
        if (st is None):
            return [sym("err"), ("Source file not found or inaccessible: " + p)]
        else:
            sz = head(st)
            mt = head(tail(st))
            src = xal_read_input(p)
            if (src is None):
                return [sym("err"), ("Cannot read source file: " + p)]
            else:
                return xal_hash_batch_loop(tail(items), cons([idx, p, sz, mt, xal_hash16(src)], acc))

# Actor worker entrypoint that hashes a batch of source files and replies to the coordinator.
# !caps: (!fs-ro !actors !try)
def xal_hash_worker_fn(parent: Pid, batch: list[XalIntstrpair]):
    return send(parent, xal_hash_batch_loop(batch, None))

# Prepend an item into bucket bi of a round-robin worker batch vector.
def xal_bucket_add[A](bvec: list[list[A]], bi: int, item: A) -> list[list[A]]:
    return map_put(bvec, bi, cons(item, al_at(bvec, bi)))

# Partition manifest paths round-robin across nw worker buckets for parallel content hashing.
def xal_split_batches_loop(paths: XalStrlist, idx: int, nw: int, bvec: list[list[XalIntstrpair]]) -> list[Any]:
    if (paths is None):
        result = bvec
    else:
        bi = (idx % nw)
        result = xal_split_batches_loop(tail(paths), al_wrap((idx + 1)), nw, xal_bucket_add(bvec, bi, cons(idx, head(paths))))
    assert al_truthy([xal_intstrpair]), "ensures"
    return result

# Allocate a vector of n nil slots to hold worker job buckets.
def xal_make_nil_vec_loop(n: int, acc: list[list[XalIntstrpair]]) -> list[Any]:
    if (n <= 0):
        result = vec(*acc)
    else:
        result = xal_make_nil_vec_loop(al_wrap((n - 1)), cons(None, acc))
    assert al_truthy([xal_intstrpair]), "ensures"
    return result

# Spawn one content-hashing actor per populated bucket.
# !caps: (!fs-ro !actors !try)
def xal_spawn_hash_batches(bvec: list[list[XalIntstrpair]], i: int, nw: int, parent: Pid):
    if (i >= nw):
        return None
    else:
        spawn(xal_hash_worker_fn, [parent, reverse(al_at(bvec, i))])
        return xal_spawn_hash_batches(bvec, al_wrap((i + 1)), nw, parent)

# Merge a worker's returned (idx, path, size, mtime, hash16) records into the index map.
def xal_insert_hash_batch(ents: XalVeclist, hmap: XalIdxvecmap) -> XalIdxvecmap:
    if (ents is None):
        return hmap
    else:
        e = head(ents)
        return xal_insert_hash_batch(tail(ents), map_put(hmap, al_at(e, 0), e))

# Collect results from all spawned hashing workers, preserving the first I/O error if any.
# !caps: !actors
def xal_recv_hash_batches(rem: int, hmap: XalIdxvecmap, first_err):
    if (rem <= 0):
        return (hmap, first_err)
    else:
        res = (
            lambda __xar_m:
                (
                    (lambda msg: cons(None, msg))(__xar_m[1])
                    if (isinstance(__xar_m, list) and len(__xar_m) == 2 and al_equal(__xar_m[0], sym("err")) and True)
                    else (
                        (lambda items: cons(True, items))(__xar_m[1])
                        if (isinstance(__xar_m, list) and len(__xar_m) == 2 and al_equal(__xar_m[0], sym("ok")) and True)
                        else None
                    )
                )
        )(recv())
        if al_truthy(head(res)):
            return xal_recv_hash_batches(al_wrap((rem - 1)), xal_insert_hash_batch(tail(res), hmap), first_err)
        else:
            return xal_recv_hash_batches(al_wrap((rem - 1)), hmap, (first_err if al_truthy(first_err) else tail(res)))

# Reconstruct the manifest-ordered fstats list from the index-keyed hash result map.
def xal_collect_ordered_fstats(hmap: XalIdxvecmap, i: int, n: int, acc: XalVeclist) -> XalVeclist:
    if (i >= n):
        return reverse(acc)
    else:
        return xal_collect_ordered_fstats(hmap, al_wrap((i + 1)), n, cons(hmap.get(i), acc))

# Stat, read, and SHA-256 hash manifest source files sequentially, retaining in-memory sources up to 4 MiB total.
# !caps: (!fs-ro !try)
def xal_hash_seq_fstats_srcs(paths: XalStrlist, idx: int, acc: XalVeclist, src_map, tot_sz: int):
    if (paths is None):
        return (reverse(acc), src_map, None)
    else:
        p = head(paths)
        st = xal_stat_quiet(p)
        if (st is None):
            return (None, None, ("Source file not found or inaccessible: " + p))
        else:
            sz = head(st)
            mt = head(tail(st))
            src = xal_read_input(p)
            if (src is None):
                return (None, None, ("Cannot read source file: " + p))
            else:
                ntot = al_wrap((tot_sz + al_len(src)))
                nsmap = (map_put(src_map, idx, src) if ((not (src_map is None)) and (ntot <= 4194304)) else None)
                return xal_hash_seq_fstats_srcs(tail(paths), al_wrap((idx + 1)), cons([idx, p, sz, mt, xal_hash16(src)], acc), nsmap, ntot)

# Estimate source work without reading bytes; an inconclusive stat keeps the existing parallel path.
# local
# !caps: (!fs-ro !try)
def xal_source_work_at_least_p(paths: XalStrlist, remaining: int) -> bool:
    if (paths is None):
        return None
    else:
        st = xal_stat_quiet(head(paths))
        if ((st is None) or (head(st) >= remaining)):
            return True
        else:
            return xal_source_work_at_least_p(tail(paths), al_wrap((remaining - head(st))))

# Keep low-volume sources in RAM to avoid reading and hashing them again after a plan miss.
# !caps: (!fs-ro !actors !try)
def xal_hash_all_sources_with_srcs(paths: XalStrlist, workers: int):
    n = xal_list_len(paths)
    if ((workers <= 1) or
        (n < 16) or
        ((n <= 64) and (not al_truthy(xal_source_work_at_least_p(paths, 1048576))))):
        return xal_hash_seq_fstats_srcs(paths, 0, None, {}, 0)
    else:
        nw = xal_min2(workers, n)
        bvec = xal_split_batches_loop(paths, 0, nw, xal_make_nil_vec_loop(nw, None))
        xal_spawn_hash_batches(bvec, 0, nw, self())
        hmap, err = xal_recv_hash_batches(nw, {}, None)
        if al_truthy(err):
            return (None, None, err)
        else:
            return (xal_collect_ordered_fstats(hmap, 0, n, None), None, None)

# 8a2. Parallel Signature Scanning (workers read their own file path, zero main-heap src garbage!)
# Re-read a source file under xa-try and verify its SHA-256 still matches the pre-hashed expected digest (TOCTOU guard).
# !caps: (!fs-ro !try)
def xal_read_matching_source(path: str, expected: str):
    source = xal_read_input(path)
    if (al_truthy(source) and al_equal(xal_hash16(source), expected)):
        return source
    else:
        return None

# Re-read a source file without !try and verify its SHA-256 matches the expected digest (TOCTOU guard).
# !caps: !fs-ro
def xal_read_matching_source_notry(path: str, expected: str):
    source = xal_read_input_notry(path)
    if (al_truthy(source) and al_equal(xal_hash16(source), expected)):
        return source
    else:
        return None

# Verify a job's source file has not changed (or reuse pre-verified src-map entry) and run the signature scanner.
# !caps: (!fs-ro !try)
def xal_scan_matching_source_with(job, src_map):
    cached = (src_map.get(al_at(job, 0)) if al_truthy(src_map) else None)
    source = (cached if al_truthy(cached) else xal_read_matching_source(al_at(job, 1), al_at(job, 4)))
    if (source is None):
        return None
    else:
        return xal_scan_summary(source, al_at(job, 2), al_at(job, 3), al_at(job, 4))

# Verify a job's source file has not changed and run the signature scanner to build its XSG8 summary.
# !caps: (!fs-ro !try)
def xal_scan_matching_source(job: list[Any]):
    return xal_scan_matching_source_with(job, None)

# Actor worker loop receiving signature-scan jobs and replying with scanned summaries until nil shutdown.
# !caps: (!fs-ro !actors !try)
def xal_scan_worker_loop(parent: Pid):
    cont = (
        lambda __xar_m:
            (
                None
                if (__xar_m is None)
                else (lambda job: (send(parent, [sym("ok"), self(), al_at(job, 0), xal_scan_matching_source(job)]), True)[-1])(__xar_m)
            )
    )(recv())
    if al_truthy(cont):
        return xal_scan_worker_loop(parent)
    else:
        return None

# Coordinator loop feeding signature-scan misses to workers and collecting indexed scan results.
# !caps: !actors
def xal_scan_pool_loop(rem_jobs: XalVeclist, pending: int, res_map: dict[int, Any]) -> dict[int, Any]:
    if (pending <= 0):
        return res_map
    else:
        msg = (
            lambda __xar_m:
                (
                    (lambda wpid, idx, sum_2: [wpid, idx, sum_2])(__xar_m[1], __xar_m[2], __xar_m[3])
                    if (isinstance(__xar_m, list) and len(__xar_m) == 4 and al_equal(__xar_m[0], sym("ok")) and True and True and True)
                    else None
                )
        )(recv())
        wpid = al_at(msg, 0)
        idx = al_at(msg, 1)
        sum_2 = al_at(msg, 2)
        nmap = map_put(res_map, idx, sum_2)
        if (rem_jobs is None):
            send(wpid, None)
            return xal_scan_pool_loop(None, al_wrap((pending - 1)), nmap)
        else:
            send(wpid, head(rem_jobs))
            return xal_scan_pool_loop(tail(rem_jobs), pending, nmap)

# Scan signature-cache misses sequentially, reusing in-memory src-map entries when available.
# !caps: (!fs-ro !try)
def xal_run_scan_seq_with(misses: XalVeclist, src_map, acc: dict[int, Any]) -> dict[int, Any]:
    if (misses is None):
        return acc
    else:
        job = head(misses)
        sum_2 = xal_scan_matching_source_with(job, src_map)
        return xal_run_scan_seq_with(tail(misses), src_map, map_put(acc, al_at(job, 0), sum_2))

# Spawn n actor workers for parallel Lisp signature scanning.
# !caps: (!fs-ro !actors !try)
def xal_spawn_scan_workers(parent: Pid, n: int, acc: list[Pid]) -> list[Pid]:
    if (n <= 0):
        return acc
    else:
        return xal_spawn_scan_workers(parent, al_wrap((n - 1)), cons(spawn(xal_scan_worker_loop, [parent]), acc))

# Scan all signature-cache misses sequentially (when src-map is available or small) or via an LPT-sorted actor pool.
# !caps: (!fs-ro !actors !try)
def xal_run_scan_misses_with(misses: XalVeclist, workers: int, src_map) -> dict[int, Any]:
    if (misses is None):
        return {}
    elif ((not (src_map is None)) or (workers <= 1) or (tail(misses) is None)):
        return xal_run_scan_seq_with(misses, src_map, {})
    else:
        sorted = xal_sort_vdesc(misses, 2)
        nw = xal_min2(workers, xal_list_len(sorted))
        pids = xal_spawn_scan_workers(self(), nw, None)
        rem, pend = xal_dispatch_init(pids, sorted, 0)
        return xal_scan_pool_loop(rem, pend, {})

# 8b. Parallel XAO Compilation (sys-exec -> parse XAO1 -> encode XAO7 -> atomic write)
# Return the last maxn bytes of compiler stdout/stderr for concise error diagnostics.
def xal_tail_str(s: str, maxn: int) -> str:
    n = al_len(s)
    if (n <= maxn):
        return s
    else:
        return al_sub(s, al_wrap((n - maxn)), n)

# Map an XAO1 text compiler entrypoint name to its direct binary XAO7 counterpart.
def xal_xao6_entry_name(fn: str):
    if al_equal(fn, "xa-compile-xao-a64"):
        return "xa-compile-xao7-a64"
    elif al_equal(fn, "xa-compile-xao-air-x64"):
        return "xa-compile-xao7-air-x64"
    elif al_equal(fn, "xa-compile-xao-a64-xme"):
        return "xa-compile-xao7-a64-xme"
    elif al_equal(fn, "xa-compile-xao-air-x64-xme"):
        return "xa-compile-xao7-air-x64-xme"
    elif al_equal(fn, "xa-compile-stdlib-xao-a64"):
        return "xa-compile-stdlib-xao7-a64"
    elif al_equal(fn, "xa-compile-stdlib-xao-air-x64"):
        return "xa-compile-stdlib-xao7-air-x64"
    elif al_equal(fn, "xa-compile-rt-xao-a64"):
        return "xa-compile-rt-xao7-a64"
    elif al_equal(fn, "xa-compile-rt-xao-air-x64"):
        return "xa-compile-rt-xao7-air-x64"
    elif al_equal(fn, "xa-compile-rt-acr-xao-air-x64"):
        return "xa-compile-rt-acr-xao7-air-x64"
    else:
        return None

# Return whether a compiler argv token consumes the following argument as its value.
# local
def xal_xao6_val_flag_p(a: str) -> bool:
    return (
        al_equal(a, "--arg") or
        (
            al_equal(a, "--args") or
            (
                al_equal(a, "--int-arg") or
                (
                    al_equal(a, "--file-arg") or
                    (
                        al_equal(a, "--file-arg2") or
                        (
                            al_equal(a, "--aln-file-arg") or
                            (
                                al_equal(a, "--aln-manifest") or
                                (
                                    al_equal(a, "--out") or
                                    (
                                        al_equal(a, "--out-elf") or
                                        (
                                            al_equal(a, "--out-elf-hex") or
                                            (
                                                al_equal(a, "--out-elf-raw") or
                                                (
                                                    al_equal(a, "--jit-aln") or
                                                    (
                                                        al_equal(a, "--gc-size") or
                                                        (al_equal(a, "--gc-thresh") or (al_equal(a, "-s") or al_equal(a, "--bench")))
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
    )

# Scan compiler argv tokens after argv[0] for `--call <fn>` and rewrite `<fn>` to its direct XAO7 entrypoint.
# local
def xal_xao6_cmd_loop(args: XalStrlist, rev_pfx: XalStrlist) -> XalStrlist:
    if (args is None):
        return None
    else:
        a = head(args)
        rest = tail(args)
        if al_equal(a, "--"):
            return None
        elif (al_equal(a, "--call") and pairp(rest)):
            x6 = xal_xao6_entry_name(head(rest))
            if al_truthy(x6):
                return append(reverse(rev_pfx), cons("--call", cons(x6, tail(rest))))
            else:
                return None
        elif (al_truthy(xal_xao6_val_flag_p(a)) and pairp(rest)):
            return xal_xao6_cmd_loop(tail(rest), cons(head(rest), cons(a, rev_pfx)))
        else:
            return xal_xao6_cmd_loop(rest, cons(a, rev_pfx))

# Rewrite a compiler argv list to try the direct binary XAO7 entrypoint when available.
def xal_xao6_cmd(cmd: XalStrlist) -> XalStrlist:
    if (pairp(cmd) is None):
        return None
    else:
        tail_2 = xal_xao6_cmd_loop(tail(cmd), None)
        if al_truthy(tail_2):
            return cons(head(cmd), tail_2)
        else:
            return None

# Detect an 'Unknown exported/--call function' error indicating an older compiler lacking direct XAO7 entrypoints.
def xal_xao6_missing_err_p(out_s: str, err_s: str) -> bool:
    return (
        al_bool((string_find(err_s, "Unknown exported function", 0) >= 0)) or
        (
            al_bool((string_find(out_s, "Unknown exported function", 0) >= 0)) or
            (
                al_bool((string_find(err_s, "Unknown --call function", 0) >= 0)) or
                al_bool((string_find(out_s, "Unknown --call function", 0) >= 0))
            )
        )
    )

# Execute the compiler to emit an object file, preferring direct XAO7 with automatic fallback to XAO1.
# `dd` lists the compiler flags passed after `--` (`--verify-ir`, `--fp-contract=fast`).
# !caps: (!io !fs !exec)
def xal_compile_one_xao_exec(cmd: XalStrlist, tmp_xao1: str, dd: XalStrlist):
    tail_2 = append(["--raw", "--out", tmp_xao1], (None if (dd is None) else cons("--", dd)))
    x6_cmd = xal_xao6_cmd(cmd)
    if (x6_cmd is None):
        return sys_exec(append(cmd, tail_2), "")
    else:
        r6 = sys_exec(append(x6_cmd, tail_2), "")
        rc6 = head(r6)
        if al_num_eq(rc6, 0):
            return r6
        elif al_truthy(xal_xao6_missing_err_p(head(tail(r6)), nth(2, r6))):
            sys_unlink(tmp_xao1)
            return sys_exec(append(cmd, tail_2), "")
        else:
            return r6

# Invoke the compiler into a temp file, convert XAO1 to XAO7 if needed, and atomically write an HMAC-signed .xao2.
# !caps: (!io !fs !exec)
def xal_compile_one_xao_nt(cmd: XalStrlist, out_xao2: str, label: str, cache_dir: str, tag: str, key: str, ts: str):
    return xal_compile_one_xao_mode(cmd, out_xao2, label, cache_dir, tag, key, ts, None)

# Compile and authenticate a cache object under the job's explicit compiler flags `dd` (passed after `--`).
# local
# !caps: (!io !fs !exec)
def xal_compile_one_xao_mode(cmd: XalStrlist, out_xao2: str, label: str, cache_dir: str, tag: str, key: str, ts: str, dd: XalStrlist):
    tmp_xao1 = xal_path_join(cache_dir, (".tmp_x1_" + tag + "_" + ts + ".xao"))
    res = xal_compile_one_xao_exec(cmd, tmp_xao1, dd)
    rc = head(res)
    out_s = head(tail(res))
    err_s = nth(2, res)
    if (not al_num_eq(rc, 0)):
        sys_unlink(tmp_xao1)
        return bytes_concat(
            [
                "Compiler failed for ",
                label,
                " (rc=",
                str(rc),
                "):\nstdout: ",
                xal_tail_str(out_s, 800),
                "\nstderr: ",
                xal_tail_str(err_s, 800)
            ]
        )
    else:
        st = sys_stat(tmp_xao1)
        if ((st is None) or (head(st) <= 0)):
            sys_unlink(tmp_xao1)
            return ("Compiler produced empty .xao for " + label)
        else:
            raw = read_file(tmp_xao1)
            if (((al_len(raw) >= 92) and al_truthy(string_eq_at(raw, 0, "XAO7"))) or
                al_truthy(xal_t18c_xao8_p(raw))):
                xal_decode_xao2(raw)
                if (al_truthy(sys_rename(tmp_xao1, out_xao2)) and
                    al_truthy(xal_atomic_write_ts(
                        hmac_sha256(key, xal_mac_msg(out_xao2, raw)),
                        xal_mac_path(out_xao2),
                        384,
                        (tag + "m"),
                        ts
                    ))):
                    return None
                else:
                    sys_unlink(tmp_xao1)
                    return ("Failed writing XAO2 for " + label)
            else:
                sys_unlink(tmp_xao1)
                obj, perr = xal_parse_xao1(raw)
                if al_truthy(perr):
                    return ("Failed parsing XAO1 for " + label + ": " + perr)
                else:
                    x2 = xal_encode_xao2(obj)
                    if al_truthy(xal_atomic_write_auth_ts(key, x2, out_xao2, 420, tag, ts)):
                        return None
                    else:
                        return ("Failed writing XAO2 for " + label)

# Compile job vec (7 slots): #(kind arg1 arg2 arg3 arg4 out-xao2 sort-size)
# Execute an 'iface' job: TOCTOU-verify source, run xa-xao-iface (or, when slot 3 carries phase-2 sibling
# `(xif-meta ...)` items, xa-xao-iface-with), and atomically write an HMAC-signed .xif file.
# !caps: (!io !fs !exec)
def xal_exec_iface_job_nt(job: list[Any], ts: str):
    comp = al_at(job, 1)
    src_path = al_at(job, 2)
    items = al_at(job, 3)
    meta = al_at(job, 4)
    out = al_at(job, 5)
    cdir = al_at(meta, 0)
    idx = al_at(meta, 1)
    orig_path = al_vec_get_or(meta, 3, src_path)
    source = xal_read_matching_source_notry(src_path, al_at(meta, 2))
    suffix = ("i" + str(idx) + "_" + ts + ".aln")
    src_tmp = xal_path_join(cdir, (".tmp_isrc_" + suffix))
    itm_tmp = xal_path_join(cdir, (".tmp_iitm_" + suffix))
    out_tmp = xal_path_join(cdir, (".tmp_xif_" + suffix))
    if (source is None):
        return ("Source changed during XAO build: " + orig_path)
    else:
        bytes_write_file(source, src_tmp, 420)
        if al_truthy(items):
            bytes_write_file(items, itm_tmp, 420)
        argv = (
            [
                comp,
                "--call",
                xal_xme_call_fn("xa-xao-iface-with", src_path),
                "--aln-file-arg",
                src_tmp,
                "--aln-file-arg",
                itm_tmp,
                "--raw",
                "--out",
                out_tmp
            ]
            if al_truthy(items)
            else [
                comp,
                "--call",
                xal_xme_call_fn("xa-xao-iface", src_path),
                "--aln-file-arg",
                src_tmp,
                "--raw",
                "--out",
                out_tmp
            ]
        )
        res = sys_exec(argv, "")
        rc = head(res)
        sys_unlink(src_tmp)
        if al_truthy(items):
            sys_unlink(itm_tmp)
        if (not al_num_eq(rc, 0)):
            sys_unlink(out_tmp)
            return bytes_concat(
                [
                    "Compiler failed for ",
                    orig_path,
                    " (interface, rc=",
                    str(rc),
                    "):\nstdout: ",
                    xal_tail_str(head(tail(res)), 800),
                    "\nstderr: ",
                    xal_tail_str(nth(2, res), 800)
                ]
            )
        else:
            st = sys_stat(out_tmp)
            if ((st is None) or (head(st) <= 0)):
                sys_unlink(out_tmp)
                return ("Compiler produced empty interface for " + orig_path)
            else:
                txt = read_file(out_tmp)
                sys_unlink(out_tmp)
                _rec, perr = xal_xif_parse(txt)
                if al_truthy(perr):
                    return ("Compiler produced malformed interface for " + orig_path + ": " + perr)
                elif al_truthy(xal_atomic_write_auth_ts(al_at(job, 7), txt, out, 420, ("xif" + str(idx)), ts)):
                    return None
                else:
                    return ("Failed writing interface for " + orig_path)

# Execute an 'mexp' job: verify source and HMAC-authenticated macro prelude, run xa-xao-expand-unit, and cache .xme.
# !caps: (!io !fs !exec)
def xal_exec_mexp_job_nt(job: list[Any], ts: str):
    comp = al_at(job, 1)
    src_path = al_at(job, 2)
    pre_path = al_at(job, 3)
    meta = al_at(job, 4)
    out = al_at(job, 5)
    secret = al_at(job, 7)
    cdir = al_at(meta, 0)
    idx = al_at(meta, 1)
    src_h16 = al_at(meta, 2)
    src_sha = al_at(meta, 3)
    pre_sha = al_at(meta, 4)
    comp_key = al_at(meta, 5)
    source = xal_read_matching_source_notry(src_path, src_h16)
    pre_src = xal_read_authentic_notry(secret, pre_path)
    suffix = ("m" + str(idx) + "_" + ts + ".aln")
    src_tmp = xal_path_join(cdir, (".tmp_msrc_" + suffix))
    pre_tmp = xal_path_join(cdir, (".tmp_mpre_" + suffix))
    out_tmp = xal_path_join(cdir, (".tmp_xme_" + suffix))
    if ((source is None) or (not al_equal(xal_sha256_hex(source), src_sha))):
        return ("Source changed during XAO build: " + src_path)
    elif ((pre_src is None) or
        (not al_equal(xal_sha256_multi_hex([comp_key, "xmac2", pre_src]), pre_sha))):
        return ("Macro prelude authentication failed: " + pre_path)
    else:
        bytes_write_file(source, src_tmp, 420)
        bytes_write_file(pre_src, pre_tmp, 420)
        res = sys_exec(
            [
                comp,
                "--call",
                "xa-xao-expand-unit-xme",
                "--aln-file-arg",
                src_tmp,
                "--aln-file-arg",
                pre_tmp,
                "--arg",
                str(idx),
                "--raw",
                "--out",
                out_tmp
            ],
            ""
        )
        rc = head(res)
        sys_unlink(src_tmp)
        sys_unlink(pre_tmp)
        if (not al_num_eq(rc, 0)):
            sys_unlink(out_tmp)
            return bytes_concat(
                [
                    "Compiler failed for ",
                    src_path,
                    " (macro expansion, rc=",
                    str(rc),
                    "):\nstdout: ",
                    xal_tail_str(head(tail(res)), 800),
                    "\nstderr: ",
                    xal_tail_str(nth(2, res), 800)
                ]
            )
        else:
            st = sys_stat(out_tmp)
            if ((st is None) or (head(st) < 0)):
                sys_unlink(out_tmp)
                return ("Compiler produced no macro expansion output for " + src_path)
            else:
                txt = ("" if al_num_eq(head(st), 0) else read_file(out_tmp))
                sys_unlink(out_tmp)
                if ((xal_parse_xme_meta(txt) is None) or (not al_eq(al_at(try_parse_lisp(txt), 0), sym("ok")))):
                    return ("Compiler produced malformed macro expansion for " + src_path)
                elif al_truthy(xal_atomic_write_auth_ts(secret, txt, out, 420, ("xme" + str(idx)), ts)):
                    return None
                else:
                    return ("Failed writing macro expansion for " + src_path)

# Encode verification and float contraction in the compiler build mode used by both cache keys and worker jobs; the
# `+fp-contract=fast` suffix mirrors the compiler's xa-xao-fp-contract-key and is absent for the default (off).
def xal_compiler_build_mode(tc_mode: str, verify_ir: bool, fpc: str) -> str:
    m = ((tc_mode + "+verify-ir") if al_truthy(verify_ir) else tc_mode)
    if al_equal(fpc, "fast"):
        return (m + "+fp-contract=fast")
    else:
        return m

# Append `+a64-lse` or `+no-a64-lse` onto a compiler build mode when an AArch64 LSE override is active.
def xal_compiler_build_mode_lse(mode: str, lse: str) -> str:
    if al_equal(lse, "on"):
        return (mode + "+a64-lse")
    elif al_equal(lse, "off"):
        return (mode + "+no-a64-lse")
    else:
        return mode

# Append `+a64-dotprod` or `+no-a64-dotprod` onto a compiler build mode when an AArch64 dotprod override is active.
def xal_compiler_build_mode_dp(mode: str, dp: str) -> str:
    if al_equal(dp, "on"):
        return (mode + "+a64-dotprod")
    elif al_equal(dp, "off"):
        return (mode + "+no-a64-dotprod")
    else:
        return mode

# Detect the verification suffix in an internally constructed compiler build mode.
def xal_verify_ir_mode_p(mode: str) -> bool:
    return al_bool((string_find(mode, "+verify-ir", 0) >= 0))

# Recover the typecheck mode (the text before the first `+` suffix) from an internally constructed build mode.
# local
def xal_build_tc_mode(mode: str) -> str:
    i = string_find(mode, "+", 0)
    if (i < 0):
        return mode
    else:
        return al_sub(mode, 0, i)

# Compiler flags after `--` that a user-unit or stdlib job of build mode `mode` forwards (`--verify-ir`, `--fp-contract=fast`, `-O2`, `--acr`/`--acr-coop`).
# local
def xal_build_dd_flags(mode: str) -> XalStrlist:
    return xal_build_dd_flags_ext(mode)

# Execute a base (_runtime/_stdlib) or user-unit XAO compilation job with TOCTOU-checked temp inputs.
# !caps: (!io !fs !exec)
def xal_exec_compile_job_xao_nt(job: list[Any], ts: str):
    kind = al_at(job, 0)
    comp = al_at(job, 1)
    out_xao2 = al_at(job, 5)
    if al_eq(kind, sym("base")):
        call_fn = al_at(job, 2)
        label = al_at(job, 3)
        cdir = al_at(job, 4)
        bmode = al_vec_get_or(job, 8, None)
        dd = (xal_build_dd_flags_ext(bmode) if stringp(bmode) else (["--verify-ir"] if al_truthy(bmode) else None))
        return xal_compile_one_xao_mode([comp, "--call", call_fn], out_xao2, label, cdir, label, al_at(job, 7), ts, dd)
    else:
        src_path = al_at(job, 2)
        obj_id = al_at(job, 3)
        meta = al_at(job, 4)
        stem = al_at(meta, 0)
        ext_b = al_at(meta, 1)
        cdir = al_at(meta, 2)
        idx = al_at(meta, 3)
        orig_path = al_vec_get_or(meta, 5, src_path)
        mode_tag = al_vec_get_or(meta, 6, None)
        mode = al_vec_get_or(meta, 7, "")
        tc_mode = xal_build_tc_mode(mode)
        call_fn = xal_xme_call_fn(
            ("xa-compile-xao-a64" if (al_eq(mode_tag, True) or al_equal(mode_tag, "aarch64-linux")) else "xa-compile-xao-air-x64"),
            src_path
        )
        source = xal_read_matching_source_notry(src_path, al_at(meta, 4))
        tag = ("u" + str(idx))
        suffix = (tag + "_" + ts + "_" + obj_id + stem + ".aln")
        ext_tmp = xal_path_join(cdir, (".tmp_ext_" + suffix))
        src_tmp = xal_path_join(cdir, (".tmp_source_" + suffix))
        tc_argv = ([
            comp,
            "--call",
            call_fn,
            "--strict-types",
            "--aln-file-arg",
            src_tmp,
            "--arg",
            obj_id,
            "--aln-file-arg",
            ext_tmp
        ] if al_equal(tc_mode, "strict") else ([
            comp,
            "--call",
            call_fn,
            "--no-typecheck",
            "--aln-file-arg",
            src_tmp,
            "--arg",
            obj_id,
            "--aln-file-arg",
            ext_tmp
        ] if al_equal(tc_mode, "notc") else [comp, "--call", call_fn, "--aln-file-arg", src_tmp, "--arg", obj_id, "--aln-file-arg", ext_tmp]))
        if (source is None):
            return ("Source changed during XAO build: " + orig_path)
        else:
            bytes_write_file(ext_b, ext_tmp, 420)
            bytes_write_file(source, src_tmp, 420)
            err = xal_compile_one_xao_mode(tc_argv, out_xao2, (stem + " (" + orig_path + ")"), cdir, tag, al_at(job, 7), ts, xal_build_dd_flags(mode))
            sys_unlink(ext_tmp)
            sys_unlink(src_tmp)
            return err

# Unlink any leftover temporary data or .mac sidecar files from an aborted atomic cache write.
# !caps: !fs
def xal_cleanup_atomic_tmps(out_path: str, tag: str, ts: str):
    dir = xal_path_dirname(out_path)
    base = xal_path_basename(out_path)
    mpath = xal_mac_path(out_path)
    mdir = xal_path_dirname(mpath)
    mbase = xal_path_basename(mpath)
    sys_unlink(xal_path_join(dir, (".tmp_" + tag + "_" + ts + "_" + base)))
    sys_unlink(xal_path_join(mdir, (".tmp_" + tag + "m_" + ts + "_" + mbase)))
    return None

# Clean up all temporary input/output/atomic files created by a failed or aborted compile/iface/mexp job.
# !caps: !fs
def xal_cleanup_job_tmps(job: list[Any], ts: str):
    kind = al_at(job, 0)
    out = al_at(job, 5)
    if al_eq(kind, sym("iface")):
        meta = al_at(job, 4)
        cdir = al_at(meta, 0)
        idx = al_at(meta, 1)
        suffix = ("i" + str(idx) + "_" + ts + ".aln")
        sys_unlink(xal_path_join(cdir, (".tmp_isrc_" + suffix)))
        sys_unlink(xal_path_join(cdir, (".tmp_iitm_" + suffix)))
        sys_unlink(xal_path_join(cdir, (".tmp_xif_" + suffix)))
        return xal_cleanup_atomic_tmps(out, ("xif" + str(idx)), ts)
    elif al_eq(kind, sym("mexp")):
        meta = al_at(job, 4)
        cdir = al_at(meta, 0)
        idx = al_at(meta, 1)
        suffix = ("m" + str(idx) + "_" + ts + ".aln")
        sys_unlink(xal_path_join(cdir, (".tmp_msrc_" + suffix)))
        sys_unlink(xal_path_join(cdir, (".tmp_mpre_" + suffix)))
        sys_unlink(xal_path_join(cdir, (".tmp_xme_" + suffix)))
        return xal_cleanup_atomic_tmps(out, ("xme" + str(idx)), ts)
    elif al_eq(kind, sym("upre")):
        return xal_cleanup_upre_tmps(job, ts)
    elif al_eq(kind, sym("base")):
        label = al_at(job, 3)
        cdir = al_at(job, 4)
        sys_unlink(xal_path_join(cdir, (".tmp_x1_" + label + "_" + ts + ".xao")))
        return xal_cleanup_atomic_tmps(out, label, ts)
    else:
        obj_id = al_at(job, 3)
        meta = al_at(job, 4)
        stem = al_at(meta, 0)
        cdir = al_at(meta, 2)
        idx = al_at(meta, 3)
        tag = ("u" + str(idx))
        suffix = (tag + "_" + ts + "_" + obj_id + stem + ".aln")
        sys_unlink(xal_path_join(cdir, (".tmp_ext_" + suffix)))
        sys_unlink(xal_path_join(cdir, (".tmp_source_" + suffix)))
        sys_unlink(xal_path_join(cdir, (".tmp_x1_" + tag + "_" + ts + ".xao")))
        return xal_cleanup_atomic_tmps(out, tag, ts)

# Dispatch a tagged compile job ('iface, 'mexp, 'upre, 'base, or 'user) without !try.
# !caps: (!io !fs !exec)
def xal_exec_compile_job_nt(job: list[Any], ts: str):
    if al_eq(al_at(job, 0), sym("iface")):
        return xal_exec_iface_job_nt(job, ts)
    elif al_eq(al_at(job, 0), sym("mexp")):
        return xal_exec_mexp_job_nt(job, ts)
    elif al_eq(al_at(job, 0), sym("upre")):
        return xal_exec_upre_job_nt(job, ts)
    else:
        return xal_exec_compile_job_xao_nt(job, ts)

# Run a compile job under xa-try, cleaning up all temporary files if an exception occurs.
# !caps: (!io !fs !exec !try)
def xal_exec_compile_job(job: list[Any]):
    ts = str(sys_time_ns())
    tr = xa_try((lambda : xal_exec_compile_job_nt(job, ts)))
    if al_eq(al_at(tr, 0), sym("ok")):
        return al_at(tr, 1)
    else:
        xal_cleanup_job_tmps(job, ts)
        return al_at(tr, 1)

# Actor worker loop executing compile/iface/mexp jobs under xa-try and reporting ok/err until nil shutdown.
# !caps: (!io !fs !exec !actors !try)
def xal_comp_worker_loop(parent: Pid):
    cont = (
        lambda __xar_m:
            (
                None
                if (__xar_m is None)
                else (lambda job: (
                    lambda ts:
                        (
                            lambda tr:
                                (
                                    lambda err:
                                        ((
                                            send(parent, [sym("err"), self(), err])
                                            if al_truthy(err)
                                            else send(parent, [sym("ok"), self(), None])
                                        ), True)[-1]
                                )((
                                        al_at(tr, 1)
                                        if al_eq(al_at(tr, 0), sym("ok"))
                                        else (xal_cleanup_job_tmps(job, ts), al_at(tr, 1))[-1]
                                    ))
                        )(xa_try((lambda : xal_exec_compile_job_nt(job, ts))))
                )(str(sys_time_ns())))(__xar_m)
            )
    )(recv())
    if al_truthy(cont):
        return xal_comp_worker_loop(parent)
    else:
        return None

# Coordinator loop feeding compile jobs to workers and stopping dispatch on the first error while draining in-flight jobs.
# !caps: !actors
def xal_comp_pool_loop(rem_jobs: XalVeclist, pending: int, first_err):
    if (pending <= 0):
        return first_err
    else:
        msg = (
            lambda __xar_m:
                (
                    (lambda wpid, err: cons(wpid, err))(__xar_m[1], __xar_m[2])
                    if (isinstance(__xar_m, list) and len(__xar_m) == 3 and al_equal(__xar_m[0], sym("err")) and True and True)
                    else (
                        (lambda wpid, _ok: cons(wpid, None))(__xar_m[1], __xar_m[2])
                        if (isinstance(__xar_m, list) and len(__xar_m) == 3 and al_equal(__xar_m[0], sym("ok")) and True and True)
                        else None
                    )
                )
        )(recv())
        wpid = head(msg)
        nerr = (tail(msg) if (al_truthy(tail(msg)) and (first_err is None)) else first_err)
        if ((rem_jobs is None) or al_truthy(nerr)):
            send(wpid, None)
            return xal_comp_pool_loop(rem_jobs, al_wrap((pending - 1)), nerr)
        else:
            send(wpid, head(rem_jobs))
            return xal_comp_pool_loop(tail(rem_jobs), pending, nerr)

# Execute compile jobs sequentially, stopping on the first error.
# !caps: (!io !fs !exec !try)
def xal_run_compile_seq(jobs: XalVeclist):
    if (jobs is None):
        return None
    else:
        err = xal_exec_compile_job(head(jobs))
        if al_truthy(err):
            return err
        else:
            return xal_run_compile_seq(tail(jobs))

# Spawn n actor workers for parallel XAO/interface/macro-expansion compilation.
# !caps: (!io !fs !exec !actors !try)
def xal_spawn_comp_workers(parent: Pid, n: int, acc: list[Pid]) -> list[Pid]:
    if (n <= 0):
        return acc
    else:
        return xal_spawn_comp_workers(parent, al_wrap((n - 1)), cons(spawn(xal_comp_worker_loop, [parent]), acc))

# Run compile jobs sequentially or across an LPT-sorted multicore actor pool.
# !caps: (!io !fs !exec !actors !try)
def xal_run_compile_jobs(jobs: XalVeclist, workers: int):
    if (jobs is None):
        return None
    elif ((workers <= 1) or (tail(jobs) is None)):
        return xal_run_compile_seq(jobs)
    else:
        sorted = xal_sort_vdesc(jobs, 6)
        nw = xal_min2(workers, xal_list_len(sorted))
        pids = xal_spawn_comp_workers(self(), nw, None)
        rem, pend = xal_dispatch_init(pids, sorted, 0)
        return xal_comp_pool_loop(rem, pend, None)

# 8c. Fast Zero-Copy Direct XAO2 Loading (O(1) per file, zero actor msg copy overhead!)
# Decode cached objects in manifest order, reusing authenticated bytes from a plan-hit list or an incremental path->bytes map.
# !caps: (!fs-ro !try)
def xal_load_xao2_seq_map(key: str, paths: XalStrlist, verified_raws: XalStrlist, raws_map, acc: XalVeclist):
    if (paths is None):
        return (reverse(acc), None)
    else:
        p = head(paths)
        raw = (head(verified_raws) if al_truthy(verified_raws) else (raws_map.get(p) if al_truthy(raws_map) else None))
        obj, err = (xal_decode_xao2_safe(raw) if al_truthy(raw) else xal_load_xao2_file(key, p))
        if al_truthy(err):
            return (None, err)
        else:
            return xal_load_xao2_seq_map(key, tail(paths), (tail(verified_raws) if al_truthy(verified_raws) else None), raws_map, cons(obj, acc))

# Manifest-level content-verified plan key: hashes comp-key + every (path, src-hash16)
# Return the default x86-64 binary plan cache filename (_plan_v2.bin).
def xal_plan_file_name() -> str:
    return "_plan_v2.bin"

# Return the default x86-64 binary signature cache filename (_sigs_v8.bin).
def xal_sig_file_name() -> str:
    return "_sigs_v8.bin"

# Return the target-qualified binary plan cache filename so x86-64 and AArch64 caches stay isolated.
def xal_plan_file_name_for(target) -> str:
    if ((target is None) or al_equal(target, "x86_64-linux")):
        return "_plan_v2.bin"
    else:
        return ("_plan_v2_" + target + ".bin")

# Return the target-qualified binary signature cache filename for the active target architecture.
def xal_sig_file_name_for(target) -> str:
    if ((target is None) or al_equal(target, "x86_64-linux")):
        return "_sigs_v8.bin"
    else:
        return ("_sigs_v8_" + target + ".bin")

# Single source of truth for the .xao2 cache format version; bump whenever cached object metadata changes
# meaning (CAP_CHECKED bit 9 !ffi and bit 16 did), so every pre-existing cached object and plan misses instead of being reused.
def xal_cache_format_ver() -> str:
    return "private-xao-v9"

# Derive the compiler coherence key by SHA-256 hashing the format tag, target, and SHA-256 of compiler binary bytes (zero 16 MiB copy).
def xal_compiler_cache_key(target: str, comp_bytes: str) -> str:
    return xal_hash16_multi([xal_cache_format_ver(), target, sha256(comp_bytes)])

# Derive the compiler coherence key with optional typecheck mode isolation (`""`, `"strict"`, `"notc"`).
def xal_compiler_cache_key_tc(target: str, tc_mode: str, comp_bytes: str) -> str:
    if ((tc_mode is None) or al_equal(tc_mode, "")):
        return xal_compiler_cache_key(target, comp_bytes)
    else:
        return xal_hash16_multi([xal_cache_format_ver(), target, ("tc:" + tc_mode), sha256(comp_bytes)])

# Accumulate (path, src-hash16) pairs from fstats into a multi-part manifest content hash.
def xal_manifest_key_loop(fstats: XalVeclist, acc: XalStrlist) -> str:
    if (fstats is None):
        return xal_hash16_multi(reverse(acc))
    else:
        fs = head(fstats)
        return xal_manifest_key_loop(tail(fstats), cons(al_at(fs, 4), cons(al_at(fs, 1), acc)))

# Compute the XPL2 manifest-level cache key over the scanner version, compiler key, and every source path and content hash.
def xal_manifest_key(comp_key: str, fstats: XalVeclist) -> str:
    return xal_manifest_key_loop(fstats, ["xpl2", xal_sig_scanner_ver(), comp_key])

# Binary Plan Cache (_plan_v2.bin, magic "XPL2")
# Pack a list of strings as u32-length-prefixed binary records for the XPL2 plan file.
def xal_pack_str_list(xs: XalStrlist, acc: XalStrlist) -> str:
    if (xs is None):
        return bytes_concat(reverse(acc))
    else:
        s = head(xs)
        return xal_pack_str_list(tail(xs), cons(s, cons(bytes_u32(al_len(s)), acc)))

# Atomically write and HMAC-sign the XPL2 manifest plan cache (_plan_v2*.bin).
# !caps: (!io !fs)
def xal_save_plan(key: str, plan_path: str, mkey: str, include_stdlib: bool, all_x2_paths: XalStrlist) -> bool:
    hdr = [
        bytes_u32(xal_list_len(all_x2_paths)),
        bytes_u32((1 if al_truthy(include_stdlib) else 0)),
        mkey,
        "XPL2"
    ]
    blob = xal_pack_str_list(all_x2_paths, hdr)
    return xal_atomic_write_auth(key, blob, plan_path, 420, "plan")

# Check whether a decoded cache path string contains an embedded NUL byte.
def xal_has_nul_p(s: str, i: int, n: int) -> bool:
    if (i >= n):
        return None
    elif al_num_eq(al_at(s, i), 0):
        return True
    else:
        return xal_has_nul_p(s, al_wrap((i + 1)), n)

# Compare a segment by length and bytes so validation never copies the path.
# local
def xal_bad_plan_segment_p(s: str, start: int, end: int) -> bool:
    width = al_wrap((end - start))
    return (
        al_bool(al_num_eq(width, 0)) or
        (
            al_bool((width <= 2)) and
            (
                al_bool(al_num_eq(al_at(s, start), 46)) and
                (al_bool(al_num_eq(width, 1)) or al_bool(al_num_eq(al_at(s, al_wrap((start + 1))), 46)))
            )
        )
    )

# Reject empty, '.', or '..' path segments by jumping from separator to separator.
# local
def xal_bad_rel_segs_p(s: str, n: int, start: int) -> bool:
    slash = bytes_find_byte(s, start, 47)
    if (slash < 0):
        return xal_bad_plan_segment_p(s, start, n)
    else:
        return al_or(
            xal_bad_plan_segment_p(s, start, slash),
            lambda: xal_bad_rel_segs_p(s, n, al_wrap((slash + 1)))
        )

# Validate plan paths without building a prefix or copying the basename out of the packed path.
# local
def xal_valid_plan_path_p(p: str, cache_dir: str) -> bool:
    pn = al_len(p)
    cn = al_len(cache_dir)
    if (al_num_eq(pn, 0) or (bytes_find_byte(p, 0, 0) >= 0)):
        return None
    elif (al_num_eq(cn, 0) or al_equal(cache_dir, ".")):
        return al_bool((not al_truthy(xal_bad_rel_segs_p(p, pn, 0))))
    else:
        start = (cn if al_num_eq(al_at(cache_dir, al_wrap((cn - 1))), 47) else al_wrap((cn + 1)))
        return (
            (
                (
                    al_bool(al_num_eq(al_at(p, al_wrap((start - 1))), 47)) and
                    (
                        al_bool((bytes_find_byte(p, start, 47) < 0)) and
                        al_bool((not al_truthy(xal_bad_plan_segment_p(p, start, pn))))
                    )
                )
                if al_truthy(string_eq_at(p, 0, cache_dir))
                else None
            )
            if (start < pn)
            else None
        )

# Decode and validate each object path, rejecting plans copied outside their original cache directory.
# Stat only while estimating parallel work; the authenticated reader handles absence on either path.
# local
# !caps: (!fs-ro !try)
def xal_dec_plan_paths(buf: str, pos: int, n: int, rem: int, cache_dir: str, acc: XalStrlist, bytes_left: int):
    if (rem <= 0):
        if al_num_eq(pos, n):
            return (reverse(acc), True, al_bool(al_num_eq(bytes_left, 0)))
        else:
            return (None, None, None)
    elif (pos >= n):
        return (None, None, None)
    else:
        p, np = xal_read_str_at(buf, pos)
        if (not al_truthy(xal_valid_plan_path_p(p, cache_dir))):
            return (None, None, None)
        elif al_num_eq(bytes_left, 0):
            return xal_dec_plan_paths(buf, np, n, al_wrap((rem - 1)), cache_dir, cons(p, acc), 0)
        else:
            st = xal_stat_quiet(p)
            if (st is None):
                return (None, None, None)
            else:
                size = head(st)
                left = (0 if (size >= bytes_left) else al_wrap((bytes_left - size)))
                return xal_dec_plan_paths(buf, np, n, al_wrap((rem - 1)), cache_dir, cons(p, acc), left)

# Validate an authenticated _plan_v2.bin header and decode its object paths: (values ok inc-std paths parallel-work).
# A manifest-key mismatch or rejected path is a quiet miss (ok nil); a malformed header or count raises an error.
# local
# !caps: (!fs-ro !try)
def xal_plan_paths(buf: str, mkey: str, cache_dir: str, workers: int):
    if (al_len(buf) < 76):
        raise RuntimeError("Truncated _plan_v2.bin header")
    elif (not al_truthy(string_eq_at(buf, 0, "XPL2"))):
        raise RuntimeError("Invalid _plan_v2.bin header")
    elif (not al_truthy(string_eq_at(buf, 4, mkey))):
        return (None, None, None, None)
    else:
        inc_std = al_bool((not al_num_eq(xal_read_u32_at(buf, 68), 0)))
        cnt = xal_read_u32_at(buf, 72)
        if ((cnt < 0) or (cnt > 1000000)):
            raise RuntimeError("Invalid _plan_v2.bin entry count")
        else:
            paths, ok, parallel_work = xal_dec_plan_paths(buf, 76, al_len(buf), cnt, cache_dir, None, (4194304 if ((workers > 1) and (cnt >= 16)) else 0))
            return (ok, inc_std, paths, parallel_work)

# Authenticate _plan_v2.bin, match its manifest key, and verify every referenced .xao2 artifact passes HMAC verification in parallel.
# !caps: (!fs-ro !actors !try)
def xal_try_load_plan_par(key, plan_path, mkey, cache_dir, workers):
    buf = xal_read_authentic(key, plan_path)
    if (buf is None):
        return (None, None, None, None)
    else:
        ok, inc_std, paths, parallel_work = xal_plan_paths(buf, mkey, cache_dir, workers)
        if (not al_truthy(ok)):
            return (None, None, None, None)
        else:
            raws, authentic = xal_read_plan_objects_par(key, paths, workers, parallel_work)
            if al_truthy(authentic):
                return (True, inc_std, paths, raws)
            else:
                return (None, None, None, None)

# Authenticate _plan_v2.bin, match its manifest key, and verify every referenced .xao2 artifact passes HMAC verification.
# !caps: (!fs-ro !try)
def xal_try_load_plan(key: str, plan_path: str, mkey: str, cache_dir: str):
    buf = xal_read_authentic(key, plan_path)
    if (buf is None):
        return (None, None, None, None)
    else:
        ok, inc_std, paths, _parallel_work = xal_plan_paths(buf, mkey, cache_dir, 1)
        if (not al_truthy(ok)):
            return (None, None, None, None)
        else:
            raws, authentic = xal_read_plan_objects(key, paths, None)
            if al_truthy(authentic):
                return (True, inc_std, paths, raws)
            else:
                return (None, None, None, None)

# Stage 1 helper: check precomputed (idx, read-path, sz, mt, h16) against sig cache keyed by orig-path
def xal_prep_sources(orig_paths: XalStrlist, fstats: XalVeclist, sig_cache: XalVecmap, hashes_rev: XalStrlist, sizes_rev: XalIntlist, hits_map: XalIdxvecmap, misses_rev: XalVeclist) -> list[Any]:
    if (fstats is None):
        return [reverse(hashes_rev), reverse(sizes_rev), hits_map, reverse(misses_rev)]
    else:
        orig_p = head(orig_paths)
        fs = head(fstats)
        idx = al_at(fs, 0)
        read_p = al_at(fs, 1)
        sz = al_at(fs, 2)
        mt = al_at(fs, 3)
        h16 = al_at(fs, 4)
        sig_h16 = xal_sig_entry_hash(h16)
        ent = sig_cache.get(orig_p)
        if (al_truthy(ent) and
            al_equal(al_at(ent, 0), sz) and
            al_equal(al_at(ent, 1), mt) and
            al_equal(al_at(ent, 2), sig_h16)):
            return xal_prep_sources(tail(orig_paths), tail(fstats), sig_cache, cons(h16, hashes_rev), cons(sz, sizes_rev), map_put(hits_map, idx, ent), misses_rev)
        else:
            return xal_prep_sources(tail(orig_paths), tail(fstats), sig_cache, cons(h16, hashes_rev), cons(sz, sizes_rev), hits_map, cons([idx, read_p, sz, mt, h16, orig_p], misses_rev))

# Split manifest sources into signature-cache hits and scan misses using size, mtime, and SHA-256 hash16.
def xal_prep_all_sources(orig_paths: XalStrlist, fstats: XalVeclist, sig_cache: XalVecmap):
    r = xal_prep_sources(orig_paths, fstats, sig_cache, None, None, {}, None)
    return (al_at(r, 0), al_at(r, 1), al_at(r, 2), al_at(r, 3))

# Combine signature-cache hits and newly scanned summaries in manifest order, updating the sig cache and stdlib flag.
def xal_merge_summaries(paths: XalStrlist, idx: int, hit_map: XalIdxvecmap, miss_map: dict[int, Any], sig_cache: XalVecmap, sums_rev: XalVeclist, has_std: bool) -> list[Any]:
    if (paths is None):
        return [reverse(sums_rev), sig_cache, has_std]
    else:
        p = head(paths)
        h = hit_map.get(idx)
        sum_2 = (h if al_truthy(h) else miss_map.get(idx))
        ncache = (sig_cache if al_truthy(h) else map_put(sig_cache, p, sum_2))
        nhstd = (has_std if al_truthy(has_std) else al_at(sum_2, 3))
        return xal_merge_summaries(tail(paths), al_wrap((idx + 1)), hit_map, miss_map, ncache, cons(sum_2, sums_rev), nhstd)

# Merge all unit signature summaries and detect whether any user file defines xa-std-parse-lisp.
def xal_merge_all_summaries(paths: XalStrlist, hit_map: XalIdxvecmap, miss_map: dict[int, Any], sig_cache: XalVecmap):
    r = xal_merge_summaries(paths, 0, hit_map, miss_map, sig_cache, None, None)
    return (al_at(r, 0), al_at(r, 1), al_at(r, 2))

# Return the first source path whose parallel signature scan failed (e.g., source modified mid-build), or nil.
def xal_first_missing_scan(jobs: XalVeclist, scans: dict[int, Any]):
    if (jobs is None):
        return None
    else:
        job = head(jobs)
        if al_truthy(scans.get(al_at(job, 0))):
            return xal_first_missing_scan(tail(jobs), scans)
        else:
            return al_vec_get_or(job, 5, al_at(job, 1))

# Advance past one packed EXPORT closure or cstring field (either local u32 offset or length-prefixed symbol).
def xal_skip_exp_field(ebin: str, pos: int) -> int:
    off = xal_read_u32_at(ebin, pos)
    if al_num_eq(off, 4294967295):
        slen = xal_read_u32_at(ebin, al_wrap((pos + 4)))
        xal_check_range(ebin, al_wrap((pos + 8)), slen, "export field")
        return al_wrap((pos + al_wrap((8 + slen))))
    else:
        return al_wrap((pos + 4))

# Seed the global function-arity map from the compiled _stdlib .xao2 object's packed EXPORT table.
def xal_seed_stdlib_sigs(ebin: str, pos: int, n: int, gmap: XalUniqintmap) -> XalUniqintmap:
    if (pos >= n):
        return gmap
    else:
        fn, p1 = xal_read_str_at(ebin, pos)
        p2 = xal_skip_exp_field(ebin, p1)
        p3 = xal_skip_exp_field(ebin, p2)
        ar = xal_u32_to_i32(xal_read_u32_at(ebin, p3))
        return xal_seed_stdlib_sigs(ebin, al_wrap((p3 + 4)), n, map_put(gmap, string_downcase(fn), ar))

# Merge one unit's ordered public definitions into global arity, uniqueness, and capability maps (last-def-wins).
def xal_merge_top_ord_bin(tbin: str, pos: int, n: int, gmap: XalIntmap, umap: XalIntmap, cmap: XalIntmap):
    if (pos >= n):
        return (gmap, umap, cmap)
    else:
        nm, p1 = xal_read_str_at(tbin, pos)
        ar = xal_u32_to_i32(xal_read_u32_at(tbin, p1))
        return xal_merge_top_ord_bin(tbin, al_wrap((p1 + 4)), n, map_put(gmap, nm, ar), (map_del(umap, nm) if (nm in umap) else umap), xal_t18c_del_bor((map_del(cmap, nm) if (nm in cmap) else cmap), nm))

# Fold every unit's packed public definitions, !unique masks, and capability masks into the global signature maps. A
# unit's Wave-T18 borrow masks ride in the capability map under the reserved `" ?b <name>"` keys (no symbol starts
# with a space), so the extern channel needs no fourth map.
def xal_merge_all_sigs_loop(sums: XalVeclist, gmap: XalIntmap, umap: XalIntmap, cmap: XalIntmap):
    if (sums is None):
        return (gmap, umap, cmap)
    else:
        sum_2 = head(sums)
        tbin = al_at(sum_2, 4)
        ubin = al_at(sum_2, 8)
        cpbin = al_at(sum_2, 9)
        gm1, um1, cm1 = xal_merge_top_ord_bin(tbin, 0, al_len(tbin), gmap, umap, cmap)
        um2 = (um1 if al_num_eq(al_len(ubin), 0) else xal_unpack_u64_map_loop(ubin, 0, al_len(ubin), um1))
        __th_1 = (cm1 if al_num_eq(al_len(cpbin), 0) else xal_unpack_u64_map_loop(cpbin, 0, al_len(cpbin), cm1))
        __th_2 = xal_t18c_merge_bor(xal_t18c_sum_bor(sum_2), __th_1)
        return xal_merge_all_sigs_loop(tail(sums), gm1, um2, __th_2)

# Build the merged cross-unit global arity, uniqueness, and capability maps from all unit summaries.
def xal_merge_all_sigs(sums: XalVeclist, gmap: XalIntmap, umap: XalIntmap, cmap: XalIntmap):
    return xal_merge_all_sigs_loop(sums, gmap, umap, cmap)

# Encode an extern signature entry as arity, (arity . umask), (arity umask . cmask) or, with a Wave-T18 borrow mask,
# (arity umask cmask . bmask) depending on nonzero masks.
def xal_ext_sig_val(sym_2: str, ar: int, umap: XalIntmap, cmap: XalIntmap):
    um = (lambda u: (u if (u > 0) else 0))(al_map_get_or(umap, sym_2, 0))
    cm = (lambda c: (c if (c > 0) else 0))(al_map_get_or(cmap, sym_2, 0))
    bm = xal_t18c_bor_of(cmap, sym_2)
    if (bm > 0):
        return cons(ar, cons(um, cons(cm, bm)))
    elif (cm > 0):
        return cons(ar, cons(um, cm))
    elif (um > 0):
        return cons(ar, um)
    else:
        return ar

# Resolve a unit's external candidate symbols against global signature maps into an externs alist.
def xal_collect_externs_bin(cbin: str, pos: int, n: int, gmap: XalIntmap, umap: XalIntmap, cmap: XalIntmap, acc: list[XalStranypair]) -> list[XalStranypair]:
    if (pos >= n):
        return acc
    else:
        sym_2, npos = xal_read_str_at(cbin, pos)
        v = gmap.get(sym_2)
        if al_truthy(v):
            return xal_collect_externs_bin(cbin, npos, n, gmap, umap, cmap, cons(cons(sym_2, xal_ext_sig_val(sym_2, v, umap, cmap)), acc))
        else:
            return xal_collect_externs_bin(cbin, npos, n, gmap, umap, cmap, acc)

# Check whether any manifest unit declares external (import ...) dependencies.
def xal_any_imports_p(sums: XalVeclist) -> bool:
    if (sums is None):
        return None
    elif (al_len(al_at(head(sums), 6)) > 0):
        return True
    else:
        return xal_any_imports_p(tail(sums))

# Index '<module>/<fn>' global definitions by module prefix (supporting hierarchical modules a/b/fn) for fast import extern expansion.
def xal_build_mod_sig_map_loop(keys: XalStrlist, gmap: XalIntmap, umap: XalIntmap, cmap: XalIntmap, msm: dict[str, list[XalStranypair]]) -> dict[str, list[XalStranypair]]:
    if (keys is None):
        return msm
    else:
        k = head(keys)
        sl = xal_xif_last_slash(k, 0, al_len(k), -1)
        if (sl <= 0):
            return xal_build_mod_sig_map_loop(tail(keys), gmap, umap, cmap, msm)
        else:
            mname = al_sub(k, 0, sl)
            ent = cons(k, xal_ext_sig_val(k, al_map_get_or(gmap, k, 0), umap, cmap))
            cur = al_map_get_or(msm, mname, None)
            return xal_build_mod_sig_map_loop(tail(keys), gmap, umap, cmap, map_put(msm, mname, cons(ent, cur)))

# Build the module->signatures index when at least one unit uses (import ...).
def xal_build_mod_sig_map(sums: XalVeclist, gmap: XalIntmap, umap: XalIntmap, cmap: XalIntmap) -> dict[str, list[XalStranypair]]:
    if al_truthy(xal_any_imports_p(sums)):
        return xal_build_mod_sig_map_loop(map_keys(gmap), gmap, umap, cmap, {})
    else:
        return {}

# Build a set of a unit's own public definition names so imported module signatures never shadow self definitions.
def xal_collect_tbin_set(tbin: str, pos: int, n: int, acc: XalUniqstrset) -> XalUniqstrset:
    if (pos >= n):
        return acc
    else:
        nm, p1 = xal_read_str_at(tbin, pos)
        return xal_collect_tbin_set(tbin, al_wrap((p1 + 4)), n, map_put(acc, nm, True))

# Resolve a unit's candidate symbol references into a deduplicated externs HAMT map.
def xal_collect_externs_map(cbin: str, pos: int, n: int, gmap: XalIntmap, umap: XalIntmap, cmap: XalIntmap, acc: XalUniqanymap) -> XalUniqanymap:
    if (pos >= n):
        return acc
    else:
        sym_2, npos = xal_read_str_at(cbin, pos)
        v = gmap.get(sym_2)
        if al_truthy(v):
            return xal_collect_externs_map(cbin, npos, n, gmap, umap, cmap, map_put(acc, sym_2, xal_ext_sig_val(sym_2, v, umap, cmap)))
        else:
            return xal_collect_externs_map(cbin, npos, n, gmap, umap, cmap, acc)

# Add an imported module's exported signatures to a unit's externs map, skipping names defined by the unit itself.
def xal_add_mod_sigs(ents: list[XalStranypair], self_sigs: XalStrset, acc: XalUniqanymap) -> XalUniqanymap:
    if (ents is None):
        return acc
    else:
        e = head(ents)
        k = head(e)
        if (k in self_sigs):
            return xal_add_mod_sigs(tail(ents), self_sigs, acc)
        else:
            return xal_add_mod_sigs(tail(ents), self_sigs, map_put(acc, k, tail(e)))

# Expand all (import <mod>) declarations in a unit into its externs map.
def xal_collect_import_externs(ibin: str, pos: int, n: int, mod_sig_map: dict[str, list[XalStranypair]], self_sigs: XalStrset, acc: XalUniqanymap) -> XalUniqanymap:
    if (pos >= n):
        return acc
    else:
        imp_mod, npos = xal_read_str_at(ibin, pos)
        ents = al_map_get_or(mod_sig_map, imp_mod, None)
        return xal_collect_import_externs(ibin, npos, n, mod_sig_map, self_sigs, xal_add_mod_sigs(ents, self_sigs, acc))

# Convert a HAMT map into an association list over the given key list.
def xal_map_to_alist[K, V](keys: list[K], mp: dict[K, V], acc: list[tuple[K, V]]) -> list[tuple[K, V]]:
    if (keys is None):
        return acc
    else:
        key = head(keys)
        return xal_map_to_alist(tail(keys), mp, cons(cons(key, mp.get(key)), acc))

# The compiler itself derives each module's interface (`xa-xao-iface`, run once
# per distinct source+compiler and cached as an authenticated xif_<key>.xif
# file). Line protocol: "XIF1" / "T trig..." / "M <meta>" / "S <name> <ar> <stub>".
# A dependent module receives (xif-meta ..)/(xif-sig ..) items for exactly the
# sibling names it references; they are part of its object cache key, so a
# changed interface recompiles precisely the dependents that use it.
# Find the offset of the next LF byte or end-of-text in an XIF1 interface buffer.
def xal_xif_line_end(text: str, pos: int, n: int) -> int:
    nl = string_find(text, "\n", pos)
    if (nl < 0):
        return n
    else:
        return nl

# Split an XIF1 'T' trigger line on ASCII spaces and unescape each token, failing closed on malformed escapes.
def xal_xif_split_sp(s: str, i: int, n: int, start: int, acc: XalStrlist):
    if (i >= n):
        if (start < n):
            u = xal_unesc_slice(s, start, n)
            if (u is None):
                return (None, "Malformed interface trigger line")
            else:
                return (reverse(cons(u, acc)), None)
        else:
            return (reverse(acc), None)
    elif al_num_eq(al_at(s, i), 32):
        if (start < i):
            u = xal_unesc_slice(s, start, i)
            if (u is None):
                return (None, "Malformed interface trigger line")
            else:
                return xal_xif_split_sp(s, al_wrap((i + 1)), n, al_wrap((i + 1)), cons(u, acc))
        else:
            return xal_xif_split_sp(s, al_wrap((i + 1)), n, al_wrap((i + 1)), acc)
    else:
        return xal_xif_split_sp(s, al_wrap((i + 1)), n, start, acc)

# Reverse single-line XIF1 payload escapes (\\, \n, \r) on s[a,b), returning nil on malformed escapes or raw CR/LF.
def xal_xif_unesc_line_loop(s: str, i: int, b: int, start: int, acc: XalStrlist):
    if (i >= b):
        return bytes_concat(reverse(cons(al_sub(s, start, b), acc)))
    elif (al_num_eq(al_at(s, i), 10) or al_num_eq(al_at(s, i), 13)):
        return None
    elif (not al_num_eq(al_at(s, i), 92)):
        return xal_xif_unesc_line_loop(s, al_wrap((i + 1)), b, start, acc)
    elif (al_wrap((i + 1)) >= b):
        return None
    else:
        c = al_at(s, al_wrap((i + 1)))
        rep = ("\\" if al_num_eq(c, 92) else ("\n" if al_num_eq(c, 110) else ("\r" if al_num_eq(c, 114) else None)))
        if (rep is None):
            return None
        else:
            return xal_xif_unesc_line_loop(s, al_wrap((i + 2)), b, al_wrap((i + 2)), cons(rep, cons(al_sub(s, start, i), acc)))

# Decode an escaped XIF1 'M' or 'S' payload slice, returning nil if framing escapes are malformed.
def xal_xif_unesc_line(s: str, a: int, b: int):
    if (a >= b):
        return None
    else:
        return xal_xif_unesc_line_loop(s, a, b, a, None)

# Check that xs is a proper list of non-empty strings (for validating __xa_mod_meta export/nullary/macro lists).
def xal_xif_str_list_p(xs) -> bool:
    if (xs is None):
        return True
    elif (pairp(xs) and stringp(head(xs)) and (al_len(head(xs)) > 0)):
        return xal_xif_str_list_p(tail(xs))
    else:
        return None

# Check that xs is a proper list of (non-empty-string . non-neg-int) pairs (for validating __xa_mod_meta type lists).
def xal_xif_typ_list_p(xs) -> bool:
    if (xs is None):
        return True
    elif pairp(xs):
        e = head(xs)
        if (pairp(e) and
            stringp(head(e)) and
            (al_len(head(e)) > 0) and
            numberp(tail(e)) and
            (tail(e) >= 0)):
            return xal_xif_typ_list_p(tail(xs))
        else:
            return None
    else:
        return None

# Check the parameter list of one Wave-T9C trait method: `(("<param>" <type>) ...)`, never dotted pairs, so a
# record stays readable by the one reader every tool shares.
def xal_xif_trait_params_p(ps) -> bool:
    if (ps is None):
        return True
    elif pairp(ps):
        p = head(ps)
        if (pairp(p) and
            al_truthy(xal_xif_proper_list_p(p)) and
            al_num_eq(xal_list_len(p), 2) and
            stringp(head(p)) and
            (al_len(head(p)) > 0)):
            return xal_xif_trait_params_p(tail(ps))
        else:
            return None
    else:
        return None

# Check the optional contract slot of a trait method: a non-empty proper list of `(requires e ...)` /
# `(ensures e ...)` / `(decreases e ...)` clauses, mirroring the compiler's `xa-tr-valid-ctrs-p`.
def xal_xif_trait_ctrs_p(cs) -> bool:
    if (cs is None):
        return True
    elif pairp(cs):
        c = head(cs)
        if (pairp(c) and
            al_truthy(xal_xif_proper_list_p(c)) and
            symbolp(head(c)) and
            (not (head(c) is None)) and
            pairp(tail(c)) and
            al_truthy((
                lambda h:
                    (al_equal(h, "requires") or (al_equal(h, "ensures") or al_equal(h, "decreases")))
            )(string_downcase(str(head(c)))))):
            return xal_xif_trait_ctrs_p(tail(cs))
        else:
            return None
    else:
        return None

# Check the method list of a __xa_trait_meta record: each entry is
# `("<Method>" (("<param>" <type>) ...) <ret> ("<eff>" ...) [((requires ...) (ensures ...) ...)] [<default-p>])`
# with a declared return type; the fifth slot carries the method's contracts to impls in sibling units and the
# optional Wave-T11 sixth slot marks a method the trait declares a default body for.
def xal_xif_trait_methods_p(ms) -> bool:
    if (ms is None):
        return True
    elif pairp(ms):
        m = head(ms)
        if (pairp(m) and
            al_truthy(xal_xif_proper_list_p(m)) and
            al_truthy(xal_xif_trait_method_shape_p(m)) and
            stringp(nth(0, m)) and
            (al_len(nth(0, m)) > 0) and
            al_truthy(xal_xif_trait_params_p(nth(1, m))) and
            (not (nth(2, m) is None)) and
            al_truthy(xal_xif_str_list_p(nth(3, m)))):
            return xal_xif_trait_methods_p(tail(ms))
        else:
            return None
    else:
        return None

# Check the slot count and optional tail slots of one trait method entry: 4 bare slots, a 5th carrying the
# method's contract clauses, or a Wave-T11 6th marking a method the trait declares a default body for (whose
# contract slot may be empty).
def xal_xif_trait_method_shape_p(m) -> bool:
    n = xal_list_len(m)
    if al_num_eq(n, 4):
        return True
    elif al_num_eq(n, 5):
        return (xal_xif_trait_ctrs_p(nth(4, m)) if pairp(nth(4, m)) else None)
    elif al_num_eq(n, 6):
        return (
            (al_bool((nth(5, m) is None)) or al_equal(nth(5, m), True))
            if al_truthy((
                True
                if (nth(4, m) is None)
                else (xal_xif_trait_ctrs_p(nth(4, m)) if pairp(nth(4, m)) else None)
            ))
            else None
        )
    else:
        return None

# Check the optional Wave-T11 supertrait slot of a __xa_trait_meta record: a proper list of non-empty lowercased
# trait names, so `(trait (Ord a) :super (Eq a) ...)` publishes the supertraits an impl of `Ord` also owes.
def xal_xif_trait_supers_p(ss) -> bool:
    if (ss is None):
        return True
    elif pairp(ss):
        if (stringp(head(ss)) and (al_len(head(ss)) > 0)):
            return xal_xif_trait_supers_p(tail(ss))
        else:
            return None
    else:
        return None

# Check the optional Wave-T11 constraint slot of a __xa_impl_meta record: a proper list of
# `("<tparam>" "<trait>" ...)` entries, the obligations a parameterized `(impl ((a Ord)) (Ord (list a)) ...)`
# places on its type arguments.
def xal_xif_impl_constraints_p(cs) -> bool:
    if (cs is None):
        return True
    elif pairp(cs):
        c = head(cs)
        if (pairp(c) and
            al_truthy(xal_xif_proper_list_p(c)) and
            (xal_list_len(c) >= 2) and
            al_truthy(xal_xif_str_list_p(c))):
            return xal_xif_impl_constraints_p(tail(cs))
        else:
            return None
    else:
        return None

# Check the method list of a __xa_impl_meta record: each entry is `("<method>" "<mangled>")`, pairing a trait
# method with the impl helper name the shared mangling contract gives it.
def xal_xif_impl_methods_p(ms) -> bool:
    if (ms is None):
        return True
    elif pairp(ms):
        m = head(ms)
        if (pairp(m) and
            al_truthy(xal_xif_proper_list_p(m)) and
            al_num_eq(xal_list_len(m), 2) and
            stringp(nth(0, m)) and
            (al_len(nth(0, m)) > 0) and
            stringp(nth(1, m)) and
            (al_len(nth(1, m)) > 0)):
            return xal_xif_impl_methods_p(tail(ms))
        else:
            return None
    else:
        return None

# Validate that an unescaped XIF1 'M' payload parses as one well-formed __xa_struct_meta, __xa_data_meta, __xa_data_base, __xa_type_meta, __xa_mod_meta,
# Wave-T9C trait/impl, or Wave-T14 __xa_tgen_meta (`xal-tgen-valid-p`) / __xa_tgen_none / __xa_tgen_retry form.
# A __xa_type_meta record must carry its type-parameter list (effect parameters included, as "!e") in slot
# 3 with exactly `arity` entries, so a record with tparams and target swapped is rejected here rather than
# reaching the compiler's own interface validation.
def xal_xif_valid_meta_p(m: str) -> bool:
    r = try_parse_lisp(m)
    if (not al_eq(al_at(r, 0), sym("ok"))):
        return None
    else:
        fs = al_at(r, 1)
        return (
            (
                (
                    lambda f:
                        (
                            (
                                (
                                    (
                                        lambda h:
                                            ((
                                                (
                                                    (
                                                        (
                                                            (
                                                                (xal_xif_proper_list_p(nth(3, f)) if (nth(2, f) >= 0) else None)
                                                                if (not f64p(nth(2, f)))
                                                                else None
                                                            )
                                                            if numberp(nth(2, f))
                                                            else None
                                                        )
                                                        if (al_len(nth(1, f)) > 0)
                                                        else None
                                                    )
                                                    if stringp(nth(1, f))
                                                    else None
                                                )
                                                if (xal_list_len(f) >= 4)
                                                else None
                                            ) if al_equal(h, "__xa_struct_meta") else ((
                                                (
                                                    (
                                                        (
                                                            (xal_xif_proper_list_p(nth(3, f)) if (not f64p(nth(2, f))) else None)
                                                            if numberp(nth(2, f))
                                                            else None
                                                        )
                                                        if (al_len(nth(1, f)) > 0)
                                                        else None
                                                    )
                                                    if stringp(nth(1, f))
                                                    else None
                                                )
                                                if (xal_list_len(f) >= 4)
                                                else None
                                            ) if al_equal(h, "__xa_data_meta") else ((
                                                al_bool(al_num_eq(xal_list_len(f), 3)) and
                                                (
                                                    stringp(nth(1, f)) and
                                                    (
                                                        al_bool((al_len(nth(1, f)) > 0)) and
                                                        (
                                                            numberp(nth(2, f)) and
                                                            (
                                                                al_bool((not f64p(nth(2, f)))) and
                                                                (
                                                                    al_bool((nth(2, f) >= 1000)) and
                                                                    (al_bool((nth(2, f) < 6401000)) and al_bool(al_num_eq((al_wrap((nth(2, f) - 1000)) % 64), 0)))
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            ) if al_equal(h, "__xa_data_base") else ((
                                                (
                                                    (
                                                        (
                                                            (
                                                                (
                                                                    (
                                                                        al_bool(al_num_eq(xal_list_len(nth(3, f)), nth(2, f)))
                                                                        if al_truthy(xal_xif_str_list_p(nth(3, f)))
                                                                        else None
                                                                    )
                                                                    if (nth(2, f) >= 0)
                                                                    else None
                                                                )
                                                                if (not f64p(nth(2, f)))
                                                                else None
                                                            )
                                                            if numberp(nth(2, f))
                                                            else None
                                                        )
                                                        if (al_len(nth(1, f)) > 0)
                                                        else None
                                                    )
                                                    if stringp(nth(1, f))
                                                    else None
                                                )
                                                if al_truthy((
                                                    True
                                                    if al_num_eq(xal_list_len(f), 5)
                                                    else (
                                                        (True if al_eq(nth(5, f), True) else xal_xif_ref_mark_p(nth(5, f)))
                                                        if al_num_eq(xal_list_len(f), 6)
                                                        else None
                                                    )
                                                ))
                                                else None
                                            ) if al_equal(h, "__xa_type_meta") else ((
                                                (
                                                    (
                                                        (
                                                            (
                                                                (
                                                                    (
                                                                        (
                                                                            (
                                                                                (
                                                                                    (
                                                                                        (
                                                                                            True
                                                                                            if al_num_eq(xal_list_len(f), 5)
                                                                                            else (xal_xif_trait_supers_p(nth(5, f)) if al_truthy(xal_xif_proper_list_p(nth(5, f))) else None)
                                                                                        )
                                                                                        if al_truthy(xal_xif_trait_methods_p(nth(4, f)))
                                                                                        else None
                                                                                    )
                                                                                    if pairp(nth(4, f))
                                                                                    else None
                                                                                )
                                                                                if al_truthy(xal_xif_proper_list_p(nth(4, f)))
                                                                                else None
                                                                            )
                                                                            if (al_len(nth(3, f)) > 0)
                                                                            else None
                                                                        )
                                                                        if stringp(nth(3, f))
                                                                        else None
                                                                    )
                                                                    if (al_len(nth(2, f)) > 0)
                                                                    else None
                                                                )
                                                                if stringp(nth(2, f))
                                                                else None
                                                            )
                                                            if (al_len(nth(1, f)) > 0)
                                                            else None
                                                        )
                                                        if stringp(nth(1, f))
                                                        else None
                                                    )
                                                    if (xal_list_len(f) <= 6)
                                                    else None
                                                )
                                                if (xal_list_len(f) >= 5)
                                                else None
                                            ) if al_equal(h, "__xa_trait_meta") else ((
                                                (
                                                    (
                                                        (
                                                            (
                                                                (
                                                                    (
                                                                        (
                                                                            (
                                                                                (
                                                                                    True
                                                                                    if al_num_eq(xal_list_len(f), 4)
                                                                                    else (xal_xif_impl_constraints_p(nth(4, f)) if al_truthy(xal_xif_proper_list_p(nth(4, f))) else None)
                                                                                )
                                                                                if al_truthy(xal_xif_impl_methods_p(nth(3, f)))
                                                                                else None
                                                                            )
                                                                            if pairp(nth(3, f))
                                                                            else None
                                                                        )
                                                                        if al_truthy(xal_xif_proper_list_p(nth(3, f)))
                                                                        else None
                                                                    )
                                                                    if (al_len(nth(2, f)) > 0)
                                                                    else None
                                                                )
                                                                if stringp(nth(2, f))
                                                                else None
                                                            )
                                                            if (al_len(nth(1, f)) > 0)
                                                            else None
                                                        )
                                                        if stringp(nth(1, f))
                                                        else None
                                                    )
                                                    if (xal_list_len(f) <= 5)
                                                    else None
                                                )
                                                if (xal_list_len(f) >= 4)
                                                else None
                                            ) if al_equal(h, "__xa_impl_meta") else ((xal_tgen_valid_p(f) if al_truthy(string_eq_at(m, 0, "(__xa_tgen_meta ")) else None) if al_equal(h, "__xa_tgen_meta") else ((al_equal(m, "(__xa_tgen_retry)") and al_bool(al_num_eq(xal_list_len(f), 1))) if al_equal(h, "__xa_tgen_retry") else ((
                                                (
                                                    (
                                                        (stringp(nth(2, f)) and al_bool((al_len(nth(2, f)) > 0)))
                                                        if al_truthy(xal_tgen_name_p(nth(1, f)))
                                                        else None
                                                    )
                                                    if al_num_eq(xal_list_len(f), 3)
                                                    else None
                                                )
                                                if al_truthy(string_eq_at(m, 0, "(__xa_tgen_none "))
                                                else None
                                            ) if al_equal(h, "__xa_tgen_none") else ((al_bool(al_num_eq(xal_list_len(f), 2)) if al_truthy(xal_t18_feat_marker_p(m)) else None) if al_equal(h, "__xa_xif_feat") else ((
                                                (
                                                    (
                                                        (
                                                            (
                                                                (xal_xif_str_list_p(nth(5, f)) if al_truthy(xal_xif_str_list_p(nth(4, f))) else None)
                                                                if al_truthy(xal_xif_typ_list_p(nth(3, f)))
                                                                else None
                                                            )
                                                            if al_truthy(xal_xif_str_list_p(nth(2, f)))
                                                            else None
                                                        )
                                                        if (al_len(nth(1, f)) > 0)
                                                        else None
                                                    )
                                                    if stringp(nth(1, f))
                                                    else None
                                                )
                                                if al_num_eq(xal_list_len(f), 6)
                                                else None
                                            ) if al_equal(h, "__xa_mod_meta") else (xal_xif_valid_meta2_p(h, m, f) if al_truthy(xal_t15_member_p(h, ["__xa_trait_meta2", "__xa_impl_meta2", "__xa_xif_feat", "__xa_newtype_meta"])) else (xal_xu_valid_p(h, m, f) if al_truthy(xal_xu_head_p(h)) else (xa_xao_abi_entry_form_ok_p(f) if al_equal(h, "abi-entry") else None))))))))))))))
                                    )(string_downcase(str(head(f))))
                                    if symbolp(head(f))
                                    else None
                                )
                                if al_truthy(xal_xif_proper_list_p(f))
                                else None
                            )
                            if pairp(f)
                            else None
                        )
                )(head(fs))
                if (tail(fs) is None)
                else None
            )
            if pairp(fs)
            else None
        )

# Check that xs is a proper list of non-nil symbols (generic/effect-polymorphic def header params).
def xal_xif_sym_list_p(xs) -> bool:
    if (xs is None):
        return True
    elif (pairp(xs) and symbolp(head(xs)) and (not (head(xs) is None))):
        return xal_xif_sym_list_p(tail(xs))
    else:
        return None

# Check one def header type-parameter entry: a bare `a`/`!e` symbol, a `(a Trait ...)` constraint, or a constraint with list effect args like `(Store a (!io !fs))`.
def xal_xif_hdr_tparam_p(x) -> bool:
    return (
        True
        if (symbolp(x) and (not (x is None)))
        else (
            (
                (
                    (
                        (xal_t18_hdr_entry_args_p(tail(x)) if (not (head(x) is None)) else None)
                        if symbolp(head(x))
                        else None
                    )
                    if pairp(tail(x))
                    else None
                )
                if al_truthy(xal_xif_proper_list_p(x))
                else None
            )
            if pairp(x)
            else None
        )
    )

# Check a def header's type-parameter list, accepting trait-constrained entries and Wave-T15/T18 `:where` tails beside plain tparams.
def xal_xif_hdr_tparam_list_p(xs) -> bool:
    if (xs is None):
        return True
    elif (pairp(xs) and
        symbolp(head(xs)) and
        (not (head(xs) is None)) and
        al_equal(string_downcase(str(head(xs))), ":where")):
        return xal_t15_where_p(tail(xs))
    elif (pairp(xs) and al_truthy(xal_xif_hdr_tparam_p(head(xs)))):
        return xal_xif_hdr_tparam_list_p(tail(xs))
    else:
        return None

# True when the worklist holds no symbol in the reserved `__xa_` namespace, no improper tail, and at most 4096
# nodes: a serialized refinement predicate may only name user code and builtins (float and vector literals are data).
# local
def xal_xif_mark_clean_p(stk: list[Any], n: int) -> bool:
    if (stk is None):
        return True
    elif (n > 4096):
        return None
    elif pairp(head(stk)):
        if al_truthy(xal_xif_proper_list_p(head(stk))):
            return xal_xif_mark_clean_p(append(head(stk), tail(stk)), al_wrap((n + 1)))
        else:
            return None
    elif (symbolp(head(stk)) and
        (not (head(stk) is None)) and
        al_truthy((
            lambda s:
                (al_bool((al_len(s) >= 5)) and al_equal(al_sub(s, 0, 5), "__xa_"))
        )(string_downcase(str(head(stk)))))):
        return None
    else:
        return xal_xif_mark_clean_p(tail(stk), al_wrap((n + 1)))

# True for a refinement binder symbol, exactly as the compiler's `xa-ref-binder-sym-p`: not nil, `t`, `_`, a keyword,
# a `!` effect token or a module-qualified `a/b` name (the reserved `__xa_` space is rejected by the clean check).
# local
def xal_xif_binder_p(b) -> bool:
    return (
        (
            (
                (
                    lambda s:
                        (
                            al_bool((al_len(s) > 0)) and
                            (
                                al_bool((not al_num_eq(al_at(s, 0), 58))) and
                                (
                                    al_bool((not al_num_eq(al_at(s, 0), 33))) and
                                    (
                                        al_bool((not al_equal(s, "t"))) and
                                        (
                                            al_bool((not al_equal(s, "nil"))) and
                                            (al_bool((not al_equal(s, "_"))) and al_bool((string_find(s, "/", 0) < 0)))
                                        )
                                    )
                                )
                            )
                        )
                )(string_downcase(str(b)))
                if (not al_eq(b, True))
                else None
            )
            if (not (b is None))
            else None
        )
        if symbolp(b)
        else None
    )

# True when every element of `ps` is a call-shaped predicate `(head ...)` with a symbol head.
# local
def xal_xif_preds_p(ps) -> bool:
    if (ps is None):
        return True
    elif (pairp(ps) and pairp(head(ps)) and symbolp(head(head(ps))) and (not (head(head(ps)) is None))):
        return xal_xif_preds_p(tail(ps))
    else:
        return None

# True when every chain level is `(binder pred ...)` with at least one predicate.
# local
def xal_xif_levels_p(lvs) -> bool:
    if (lvs is None):
        return True
    elif (pairp(lvs) and
        pairp(head(lvs)) and
        al_truthy(xal_xif_binder_p(head(head(lvs)))) and
        pairp(tail(head(lvs))) and
        al_truthy(xal_xif_preds_p(tail(head(lvs))))):
        return xal_xif_levels_p(tail(lvs))
    else:
        return None

# Head of a container type node of a `(ctr T)` mark (`list`, `vec`, `vector`, `pvec`, `map`), or "".
# local
def xal_xif_ctr_head(x) -> str:
    if (pairp(x) and symbolp(head(x)) and (not (head(x) is None))):
        h = string_downcase(str(head(x)))
        n = xal_list_len(x)
        if (al_num_eq(n, 2) and
            (al_equal(h, "list") or al_equal(h, "vec") or al_equal(h, "vector") or al_equal(h, "pvec"))):
            return h
        elif (al_num_eq(n, 3) and
            (al_equal(h, "vec") or al_equal(h, "vector")) and
            (symbolp(nth(2, x)) or (numberp(nth(2, x)) and (not f64p(nth(2, x)))))):
            return h
        elif (al_num_eq(n, 3) and al_equal(h, "map")):
            return h
        else:
            return ""
    else:
        return ""

# True for a record type node `(record item ...)`.
# local
def xal_xif_rec_p(x) -> bool:
    return (pairp(x) and (symbolp(head(x)) and al_equal(string_downcase(str(head(x))), "record")))

# True for a nullable type node `(? T)`.
# local
def xal_xif_opt_p(x) -> bool:
    return (
        pairp(x) and
        (symbolp(head(x)) and (al_equal(str(head(x)), "?") and al_bool(al_num_eq(xal_list_len(x), 2))))
    )

# True for the top of a `(ctr T)` mark: a container, a nullable container or alias name `(? Name)`, or a record.
# local
def xal_xif_ctr_top_p(x) -> bool:
    t0 = (nth(1, x) if al_truthy(xal_xif_opt_p(x)) else x)
    return al_or(
        xal_xif_rec_p(t0),
        lambda: (
            True
            if (not al_equal(xal_xif_ctr_head(t0), ""))
            else (
                (symbolp(t0) and (al_bool((not (t0 is None))) and al_bool((not al_eq(t0, True)))))
                if al_truthy(xal_xif_opt_p(x))
                else None
            )
        )
    )

# Field types of a record's items `(:k T)` / `(:k :opt T)` pushed onto `stk`; `&open` and its row stay out.
# local
def xal_xif_rec_items(items: Any, stk: list[Any]) -> list[Any]:
    if (not pairp(items)):
        return stk
    elif (pairp(head(items)) and (xal_list_len(head(items)) >= 2)):
        return xal_xif_rec_items(tail(items), cons(head(reverse(head(items))), stk))
    else:
        return xal_xif_rec_items(tail(items), stk)

# Validates every type node of a `(ctr T)` mark: names, length indices, containers, `(? T)`, record forms, and
# inline refinement specs `(Base binder pred ...)` with a valid binder and call-shaped predicates.
# local
def xal_xif_ctr_types_p(stk: list[Any], n: int) -> bool:
    if (stk is None):
        return True
    elif (n > 4096):
        return None
    elif (symbolp(head(stk)) or (numberp(head(stk)) and (not f64p(head(stk))))):
        return xal_xif_ctr_types_p(tail(stk), al_wrap((n + 1)))
    elif (not (pairp(head(stk)) and al_truthy(xal_xif_proper_list_p(head(stk))))):
        return None
    elif (not al_equal(xal_xif_ctr_head(head(stk)), "")):
        return xal_xif_ctr_types_p(append(tail(head(stk)), tail(stk)), al_wrap((n + 1)))
    elif al_truthy(xal_xif_opt_p(head(stk))):
        return xal_xif_ctr_types_p(cons(nth(1, head(stk)), tail(stk)), al_wrap((n + 1)))
    elif al_truthy(xal_xif_rec_p(head(stk))):
        return xal_xif_ctr_types_p(xal_xif_rec_items(tail(head(stk)), tail(stk)), al_wrap((n + 1)))
    elif ((xal_list_len(head(stk)) >= 3) and
        symbolp(head(head(stk))) and
        al_truthy(xal_xif_binder_p(nth(1, head(stk)))) and
        al_truthy(xal_xif_preds_p(tail(tail(head(stk)))))):
        return xal_xif_ctr_types_p(tail(stk), al_wrap((n + 1)))
    else:
        return None

# Strict check of slot 5 of a `__xa_type_meta` record: `(refine (binder pred ...) ...)`, the base-first chain
# levels of a refined alias, or `(ctr T)`, the raw container, nullable container or record target of an alias that
# carries a refinement inside.
# local
def xal_xif_ref_mark_p(m) -> bool:
    return (
        (
            (
                (
                    (
                        (
                            lambda h:
                                (xal_xif_levels_p(tail(m)) if al_equal(h, "refine") else ((
                                    (xal_xif_ctr_types_p([nth(1, m)], 0) if al_truthy(xal_xif_ctr_top_p(nth(1, m))) else None)
                                    if (tail(tail(m)) is None)
                                    else None
                                ) if al_equal(h, "ctr") else None))
                        )(string_downcase(str(head(m))))
                        if al_truthy(xal_xif_mark_clean_p([m], 0))
                        else None
                    )
                    if pairp(tail(m))
                    else None
                )
                if symbolp(head(m))
                else None
            )
            if al_truthy(xal_xif_proper_list_p(m))
            else None
        )
        if pairp(m)
        else None
    )

# Check that xs is a proper nil-terminated list (rejecting dotted tails on XIF1 stubs).
def xal_xif_proper_list_p(xs) -> bool:
    if (xs is None):
        return True
    elif pairp(xs):
        return xal_xif_proper_list_p(tail(xs))
    else:
        return None

# Count bound parameters in an XIF1 stub parameter list, excluding the `&rest` variadic marker.
def xal_xif_param_count(ps, acc: int) -> int:
    if (ps is None):
        return acc
    elif (symbolp(head(ps)) and
        (not (head(ps) is None)) and
        al_equal(string_downcase(str(head(ps))), "&rest")):
        return xal_xif_param_count(tail(ps), acc)
    else:
        return xal_xif_param_count(tail(ps), al_wrap((acc + 1)))

# Validate that an unescaped XIF1 'S' stub parses as one plain or generic/effect-poly def/defun matching the declared name, with optional expected arity (`< 0` skips arity match).
def xal_xif_valid_stub_ar_p(name: str, ar: int, stub: str) -> bool:
    r = try_parse_lisp(stub)
    if (not al_eq(al_at(r, 0), sym("ok"))):
        return None
    else:
        fs = al_at(r, 1)
        return (
            (
                (
                    lambda f:
                        (
                            (
                                (
                                    (
                                        (
                                            (
                                                (
                                                    (
                                                        (
                                                            (
                                                                (
                                                                    lambda hdr:
                                                                        (al_equal(string_downcase(str(hdr)), string_downcase(name)) if (symbolp(hdr) and (not (hdr is None))) else (al_equal(string_downcase(str(head(hdr))), string_downcase(name)) if (pairp(hdr) and
                                                                            symbolp(head(hdr)) and
                                                                            (not (head(hdr) is None)) and
                                                                            pairp(tail(hdr)) and
                                                                            al_truthy(xal_xif_hdr_tparam_list_p(tail(hdr)))) else None))
                                                                )(nth(1, f))
                                                                if ((ar < 0) or al_num_eq(xal_xif_param_count(nth(2, f), 0), ar))
                                                                else None
                                                            )
                                                            if al_truthy(xal_xif_records_ok_p(xal_xif_stub_param_types(nth(2, f), [tail(tail(tail(f)))]), 0))
                                                            else None
                                                        )
                                                        if al_truthy(xal_xif_proper_list_p(nth(2, f)))
                                                        else None
                                                    )
                                                    if pairp(tail(tail(tail(f))))
                                                    else None
                                                )
                                                if pairp(tail(tail(f)))
                                                else None
                                            )
                                            if pairp(tail(f))
                                            else None
                                        )
                                        if al_truthy((lambda h: (al_equal(h, "def") or al_equal(h, "defun")))(string_downcase(str(head(f)))))
                                        else None
                                    )
                                    if symbolp(head(f))
                                    else None
                                )
                                if al_truthy(xal_xif_proper_list_p(f))
                                else None
                            )
                            if pairp(f)
                            else None
                        )
                )(head(fs))
                if (tail(fs) is None)
                else None
            )
            if pairp(fs)
            else None
        )

# Wave-T15: every `(record ...)` / `(!record ...)` form inside a stub's parameter list and return spec must follow
# the record grammar (keyword keys, `(:k T)` or `(:k :opt T)`, no duplicate key, `&open [r]` last), so a hand-edited
# `(record (:k))` is rejected rather than accepted as a well-formed list. Explicit stack; bounded node count.
def xal_xif_records_ok_p(stk, n: int) -> bool:
    if (stk is None):
        return True
    elif (n > 100000):
        return None
    elif (not pairp(head(stk))):
        return xal_xif_records_ok_p(tail(stk), al_wrap((n + 1)))
    elif al_truthy(xal_xif_rec_head_p(head(head(stk)))):
        return (
            (
                xal_xif_records_ok_p(xal_xif_rec_push_types(tail(head(stk)), tail(stk)), al_wrap((n + 1)))
                if al_truthy(xal_t21_rec_fields_ok_p(tail(head(stk))))
                else None
            )
            if al_truthy(xal_xif_rec_items_ok_p(tail(head(stk)), None))
            else None
        )
    elif al_truthy(xal_t18_dyn_head_p(head(head(stk)))):
        return (
            xal_xif_records_ok_p(xal_t18_dyn_push_types(head(stk), tail(stk)), al_wrap((n + 1)))
            if al_truthy(xal_t18_dyn_type_p(head(stk)))
            else None
        )
    elif al_truthy(xal_t21_vec_form_p(head(stk))):
        return (
            xal_xif_records_ok_p(xal_t21_vec_push_types(head(stk), tail(stk)), al_wrap((n + 1)))
            if al_truthy(xal_t21_vec_type_ok_p(head(stk)))
            else None
        )
    else:
        return xal_xif_records_ok_p(xal_xif_push_elems(head(stk), tail(stk)), al_wrap((n + 1)))

# Pushes every element of list `xs` (and an improper tail atom) onto the walk stack `rem`.
def xal_xif_push_elems(xs, rem):
    if (xs is None):
        return rem
    elif (not pairp(xs)):
        return cons(xs, rem)
    else:
        return xal_xif_push_elems(tail(xs), cons(head(xs), rem))

# Type positions of a stub: each typed parameter's annotation (never a binder name, so a parameter called `record`
# is not read as a type), pushed in front of `acc` (the return spec and capability tail).
def xal_xif_stub_param_types(ps, acc):
    if (not pairp(ps)):
        return acc
    elif (pairp(head(ps)) and pairp(tail(head(ps)))):
        return xal_xif_stub_param_types(tail(ps), cons(tail(head(ps)), acc))
    else:
        return xal_xif_stub_param_types(tail(ps), acc)

# True for the `record` / `!record` type heads.
def xal_xif_rec_head_p(h) -> bool:
    return (
        symbolp(h) and
        (
            al_bool((not (h is None))) and
            (al_equal(string_downcase(str(h)), "record") or al_equal(string_downcase(str(h)), "!record"))
        )
    )

# True for a keyword record key symbol (`:k`, at least one byte after the colon).
def xal_xif_rec_kw_p(k) -> bool:
    return (
        symbolp(k) and
        (
            al_bool((not (k is None))) and
            (al_bool((al_len(str(k)) >= 2)) and al_bool(al_num_eq(al_at(str(k), 0), 58)))
        )
    )

# True when string `s` is in list `xs`.
def xal_xif_rec_seen_p(s: str, xs) -> bool:
    if (xs is None):
        return None
    elif al_equal(head(xs), s):
        return True
    else:
        return xal_xif_rec_seen_p(s, tail(xs))

# Validates the items of one record form: fields, then an optional `&open [row]` tail, with no duplicate key.
def xal_xif_rec_items_ok_p(items, seen) -> bool:
    if (items is None):
        return True
    elif (not pairp(items)):
        return None
    elif (symbolp(head(items)) and
        (not (head(items) is None)) and
        al_equal(string_downcase(str(head(items))), "&open")):
        return (
            al_bool((tail(items) is None)) or
            (
                pairp(tail(items)) and
                (
                    al_bool((tail(tail(items)) is None)) and
                    (
                        symbolp(head(tail(items))) and
                        (
                            al_bool((not (head(tail(items)) is None))) and
                            (
                                al_bool((not al_eq(head(tail(items)), True))) and
                                (
                                    al_bool((not al_num_eq(al_at(str(head(tail(items))), 0), 33))) and
                                    al_bool((not al_truthy(xal_xif_rec_kw_p(head(tail(items))))))
                                )
                            )
                        )
                    )
                )
            )
        )
    else:
        it = head(items)
        return (
            (
                (
                    (
                        (
                            xal_xif_rec_items_ok_p(tail(items), cons(str(head(it)), seen))
                            if (not al_truthy(xal_xif_rec_seen_p(str(head(it)), seen)))
                            else None
                        )
                        if (al_num_eq(xal_list_len(it), 2) or
                            (al_num_eq(xal_list_len(it), 3) and
                                symbolp(nth(1, it)) and
                                (not (nth(1, it) is None)) and
                                al_equal(string_downcase(str(nth(1, it))), ":opt")))
                        else None
                    )
                    if al_truthy(xal_xif_rec_kw_p(head(it)))
                    else None
                )
                if al_truthy(xal_xif_proper_list_p(it))
                else None
            )
            if pairp(it)
            else None
        )

# Pushes the field types of a (validated) record form's items onto the walk stack, so nested records are checked.
def xal_xif_rec_push_types(items, rem):
    if (not pairp(items)):
        return rem
    elif (pairp(head(items)) and pairp(tail(head(items)))):
        return xal_xif_rec_push_types(tail(items), cons((nth(2, head(items)) if pairp(tail(tail(head(items)))) else nth(1, head(items))), rem))
    else:
        return xal_xif_rec_push_types(tail(items), rem)

# Validate that an unescaped XIF1 'S' stub parses as one plain or generic/effect-poly def/defun matching the declared name with proper parameter list.
def xal_xif_valid_stub_p(name: str, stub: str) -> bool:
    return xal_xif_valid_stub_ar_p(name, -1, stub)

# S line body "name arity stub": returns (vec name arity stub-text) or nil
def xal_xif_parse_sig(body: str):
    n = al_len(body)
    s1 = string_find(body, " ", 0)
    if (s1 <= 0):
        return None
    else:
        s2 = string_find(body, " ", al_wrap((s1 + 1)))
        if (s2 <= al_wrap((s1 + 1))):
            return None
        elif (not al_truthy(xal_is_int_slice(body, al_wrap((s1 + 1)), s2))):
            return None
        else:
            nm = xal_unesc_slice(body, 0, s1)
            stub = xal_xif_unesc_line(body, al_wrap((s2 + 1)), n)
            if ((nm is None) or (stub is None)):
                return None
            else:
                ar, ok = xal_parse_int_slice(body, al_wrap((s1 + 1)), s2)
                if (al_truthy(ok) and (ar >= 0) and al_truthy(xal_xif_valid_stub_ar_p(nm, ar, stub))):
                    return [nm, ar, stub]
                else:
                    return None

# Parses interface text -> (values (vec trigs metas sigs) err). metas: sexp texts, sigs: (vec name ar stub) in order.
def xal_xif_parse_loop(text: str, pos: int, n: int, seen_t: bool, trigs: XalStrlist, metas: XalStrlist, sigs: XalVeclist):
    if (pos >= n):
        if (not al_truthy(xal_t18_iface_meta_ok_p(metas))):
            return (None, "Malformed interface metadata line")
        elif (not al_truthy(xal_t21_iface_ok_p(metas, sigs))):
            return (None, "cross-unit interface of unit uses Wave-T21 records without the t21 marker")
        else:
            return ([trigs, reverse(metas), reverse(sigs)], None)
    else:
        e = xal_xif_line_end(text, pos, n)
        nxt = al_wrap((e + 1))
        if al_num_eq(e, pos):
            return xal_xif_parse_loop(text, nxt, n, seen_t, trigs, metas, sigs)
        else:
            c = al_at(text, pos)
            if ((al_wrap((e - pos)) > 1) and al_num_eq(al_at(text, al_wrap((pos + 1))), 32)):
                if al_num_eq(c, 84):
                    if al_truthy(seen_t):
                        return (None, "Duplicate interface trigger line")
                    else:
                        ts, terr = xal_xif_split_sp(text, al_wrap((pos + 2)), e, al_wrap((pos + 2)), None)
                        if al_truthy(terr):
                            return (None, terr)
                        else:
                            return xal_xif_parse_loop(text, nxt, n, True, ts, metas, sigs)
                elif al_num_eq(c, 77):
                    m = xal_xif_unesc_line(text, al_wrap((pos + 2)), e)
                    if (al_truthy(m) and al_truthy(xal_xif_valid_meta_p(m))):
                        return xal_xif_parse_loop(text, nxt, n, seen_t, trigs, cons(m, metas), sigs)
                    else:
                        return (None, "Malformed interface metadata line")
                elif al_num_eq(c, 83):
                    sg = xal_xif_parse_sig(al_sub(text, al_wrap((pos + 2)), e))
                    if al_truthy(sg):
                        return xal_xif_parse_loop(text, nxt, n, seen_t, trigs, metas, cons(sg, sigs))
                    else:
                        return (None, "Malformed interface signature line")
                else:
                    return (None, "Unknown interface line")
            elif (al_num_eq(c, 84) and al_num_eq(al_wrap((e - pos)), 1)):
                if al_truthy(seen_t):
                    return (None, "Duplicate interface trigger line")
                else:
                    return xal_xif_parse_loop(text, nxt, n, True, None, metas, sigs)
            else:
                return (None, "Unknown interface line")

# Validate the 'XIF1\n' header and parse a cached module interface into triggers, metas, and typed signatures; the
# W13-C shard (xa-xao-abi-entry-check) vets the interface's `abi-entry` records first.
def xal_xif_parse(text: str):
    if (not al_truthy(string_eq_at(text, 0, "XIF1\n"))):
        return (None, "Invalid interface header")
    elif (not al_truthy(xa_xao_abi_entry_check(text))):
        return (None, "Invalid interface abi-entry record")
    else:
        return xal_xif_parse_loop(text, 5, al_len(text), None, None, None, None)

# Compute the content-addressed cache filename ('xif_<hash>.xif') for a unit's interface file.
def xal_xif_path(cache_dir: str, comp_key: str, h16: str) -> str:
    return xal_path_join(cache_dir, ("xif_" + xal_hash16_multi([comp_key, "xif5", h16]) + ".xif"))

# Check whether a byte is a true parse-lisp delimiter (whitespace 9/10/13/32 or syntax delimiters).
def xal_prescan_delim_p(c: int) -> bool:
    return (
        al_bool(al_num_eq(c, 32)) or
        (
            al_bool(al_num_eq(c, 10)) or
            (
                al_bool(al_num_eq(c, 9)) or
                (
                    al_bool(al_num_eq(c, 13)) or
                    (
                        al_bool(al_num_eq(c, 40)) or
                        (
                            al_bool(al_num_eq(c, 41)) or
                            (
                                al_bool(al_num_eq(c, 59)) or
                                (
                                    al_bool(al_num_eq(c, 34)) or
                                    (al_bool(al_num_eq(c, 39)) or (al_bool(al_num_eq(c, 44)) or al_bool(al_num_eq(c, 96))))
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Scan end index of an unescaped Lisp atom token starting at i, stopping on true parse-lisp delimiters, escapes, or non-WS control bytes.
def xal_prescan_atom_end(s: str, i: int, n: int) -> int:
    if (i >= n):
        return i
    else:
        c = al_at(s, i)
        if (al_truthy(xal_prescan_delim_p(c)) or (c < 32) or al_num_eq(c, 124) or al_num_eq(c, 92)):
            return i
        else:
            return xal_prescan_atom_end(s, al_wrap((i + 1)), n)

# Test whether a top-level form head keyword requires XIF1 interface extraction.
def xal_iface_head_kw_p(tok: str) -> bool:
    return (
        al_equal(tok, "defmacro") or
        (
            al_equal(tok, "module") or
            (
                al_equal(tok, "struct") or
                (
                    al_equal(tok, "defstruct") or
                    (
                        al_equal(tok, "newtype") or
                        (
                            al_equal(tok, "data") or
                            (
                                al_equal(tok, "trait") or
                                (
                                    al_equal(tok, "impl") or
                                    (al_equal(tok, "type") or (al_equal(tok, "extern-c") or al_equal(tok, "export-c")))
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Conservatively scan source text to test whether xa-xao-iface could emit any non-empty triggers, metas, or sigs.
def xal_unit_may_have_iface_loop(s: str, i: int, n: int, depth: int, hst: int) -> bool:
    if (i >= n):
        return al_bool((not al_num_eq(depth, 0)))
    else:
        c = al_at(s, i)
        if (al_num_eq(c, 32) or al_num_eq(c, 10) or al_num_eq(c, 9) or al_num_eq(c, 13)):
            return xal_unit_may_have_iface_loop(s, bytes_skip_ws(s, al_wrap((i + 1))), n, depth, hst)
        elif (c < 32):
            return True
        elif al_num_eq(c, 59):
            nl = bytes_find_byte(s, al_wrap((i + 1)), 10)
            return xal_unit_may_have_iface_loop(s, (n if (nl < 0) else al_wrap((nl + 1))), n, depth, hst)
        elif al_num_eq(c, 34):
            if ((hst >= 1) and (hst <= 4)):
                return True
            else:
                return xal_unit_may_have_iface_loop(s, xal_mac_skip_str(s, al_wrap((i + 1)), n), n, depth, (0 if (al_num_eq(hst, 5) or al_num_eq(hst, 6)) else hst))
        elif al_num_eq(c, 124):
            if ((hst >= 1) and (hst <= 6)):
                return True
            else:
                res = xal_mac_scan_bar(s, al_wrap((i + 1)), n, 0, True)
                if al_truthy(head(res)):
                    return True
                else:
                    return xal_unit_may_have_iface_loop(s, tail(res), n, depth, 0)
        elif al_num_eq(c, 92):
            if ((hst >= 1) and (hst <= 6)):
                return True
            else:
                return xal_unit_may_have_iface_loop(s, bytes_scan_atom(s, al_wrap((i + 1))), n, depth, 0)
        elif (al_num_eq(c, 39) or al_num_eq(c, 96) or al_num_eq(c, 44)):
            if ((hst >= 1) and (hst <= 4)):
                return True
            else:
                return xal_unit_may_have_iface_loop(s, al_wrap((i + 1)), n, depth, 0)
        elif (al_num_eq(c, 35) and (al_wrap((i + 1)) < n) and al_num_eq(al_at(s, al_wrap((i + 1))), 40)):
            if ((hst >= 1) and (hst <= 4)):
                return True
            else:
                return xal_unit_may_have_iface_loop(s, al_wrap((i + 1)), n, depth, 0)
        elif al_num_eq(c, 40):
            if al_num_eq(depth, 0):
                return xal_unit_may_have_iface_loop(s, al_wrap((i + 1)), n, 1, 1)
            elif al_num_eq(hst, 1):
                return True
            elif al_num_eq(hst, 2):
                return True
            elif al_num_eq(hst, 3):
                return xal_unit_may_have_iface_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), 4)
            elif al_num_eq(hst, 4):
                return True
            elif al_num_eq(hst, 5):
                return xal_unit_may_have_iface_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), 6)
            else:
                return xal_unit_may_have_iface_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), 0)
        elif al_num_eq(c, 41):
            if (depth <= 0):
                return True
            elif (al_num_eq(depth, 2) and al_num_eq(hst, 4)):
                return xal_unit_may_have_iface_loop(s, al_wrap((i + 1)), n, 1, 5)
            elif al_num_eq(depth, 1):
                return xal_unit_may_have_iface_loop(s, al_wrap((i + 1)), n, 0, 0)
            else:
                return xal_unit_may_have_iface_loop(s, al_wrap((i + 1)), n, al_wrap((depth - 1)), 0)
        else:
            e = bytes_scan_atom(s, al_wrap((i + 1)))
            if ((al_num_eq(c, 100) or al_num_eq(c, 68)) and al_truthy(xal_mac_match_at_p(s, i, n))):
                return True
            elif (al_num_eq(al_wrap((e - i)), 6) and
                (al_num_eq(c, 118) or al_num_eq(c, 86)) and
                al_equal(string_downcase(al_sub(s, i, e)), "values")):
                return True
            elif al_num_eq(hst, 1):
                tok = string_downcase(al_sub(s, i, e))
                if al_truthy(xal_iface_head_kw_p(tok)):
                    return True
                elif (al_equal(tok, "def") or al_equal(tok, "defun")):
                    return xal_unit_may_have_iface_loop(s, e, n, depth, 2)
                else:
                    return xal_unit_may_have_iface_loop(s, e, n, depth, 0)
            elif al_num_eq(hst, 2):
                return xal_unit_may_have_iface_loop(s, e, n, depth, 3)
            elif al_num_eq(hst, 3):
                if al_equal(string_downcase(al_sub(s, i, e)), "nil"):
                    return xal_unit_may_have_iface_loop(s, e, n, depth, 5)
                else:
                    return True
            elif al_num_eq(hst, 4):
                if al_num_eq(c, 33):
                    return True
                else:
                    return xal_unit_may_have_iface_loop(s, e, n, depth, 4)
            elif al_num_eq(hst, 5):
                if ((al_num_eq(al_wrap((e - i)), 2) and
                        al_num_eq(c, 45) and
                        al_num_eq(al_at(s, al_wrap((i + 1))), 62)) or
                    (al_num_eq(c, 33) and (al_wrap((e - i)) >= 2))):
                    return True
                else:
                    return xal_unit_may_have_iface_loop(s, e, n, depth, 0)
            elif al_num_eq(hst, 6):
                if (al_num_eq(c, 33) and (al_wrap((e - i)) >= 2)):
                    return True
                else:
                    return xal_unit_may_have_iface_loop(s, e, n, depth, 0)
            else:
                return xal_unit_may_have_iface_loop(s, e, n, depth, 0)

# Conservative fast check deciding whether a unit's source may have a non-empty XIF1 interface.
def xal_unit_may_have_iface_p(src) -> bool:
    if (src is None):
        return True
    else:
        n = al_len(src)
        return xal_unit_may_have_iface_loop(src, xal_skip_shebang(src, n), n, 0, 0)

# Append a length-prefixed token onto the XIF header fingerprint accumulator.
def xal_xif_push_tok(acc, tok):
    return cons(tok, cons(bytes_u32(al_len(tok)), acc))

# Advance the interface header state at a list opener.
# local
def xal_iface_hdr_open(s: str, i: int, n: int, depth: int, bdepth: int, mode: int, may_if: bool, acc: list[str]):
    if al_num_eq(depth, bdepth):
        return xal_iface_hdr_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), bdepth, 1, may_if, acc)
    elif (al_num_eq(mode, 1) or al_num_eq(mode, 3) or al_num_eq(mode, 12) or al_num_eq(mode, 13)):
        return (None, True)
    elif al_num_eq(mode, 4):
        return xal_iface_hdr_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), bdepth, 12, True, xal_xif_push_tok(acc, "("))
    elif al_num_eq(mode, 2):
        return xal_iface_hdr_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), bdepth, 2, may_if, xal_xif_push_tok(acc, "("))
    elif al_num_eq(mode, 5):
        return xal_iface_hdr_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), bdepth, 6, may_if, xal_xif_push_tok(acc, "("))
    elif al_num_eq(mode, 6):
        return xal_iface_hdr_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), bdepth, 6, True, xal_xif_push_tok(acc, "("))
    elif (al_num_eq(mode, 7) or al_num_eq(mode, 10)):
        return xal_iface_hdr_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), bdepth, 11, may_if, acc)
    elif (al_num_eq(mode, 8) or al_num_eq(mode, 9)):
        return xal_iface_hdr_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), bdepth, 9, True, xal_xif_push_tok(acc, "("))
    else:
        return xal_iface_hdr_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), bdepth, 0, may_if, acc)

# Close a list and finalize completed module, type or capability header tokens.
# local
def xal_iface_hdr_close(s: str, i: int, n: int, depth: int, bdepth: int, mode: int, may_if: bool, acc: list[str]):
    if (depth <= 0):
        return (None, True)
    elif (al_num_eq(depth, 1) and al_num_eq(bdepth, 1)):
        return xal_iface_hdr_loop(s, al_wrap((i + 1)), n, 0, 0, 0, may_if, xal_xif_push_tok(acc, ")mod"))
    elif (al_num_eq(mode, 1) or
        al_num_eq(mode, 3) or
        al_num_eq(mode, 4) or
        al_num_eq(mode, 5) or
        al_num_eq(mode, 8)):
        return (None, True)
    elif al_num_eq(mode, 12):
        nd = al_wrap((depth - 1))
        if al_num_eq(nd, al_wrap((bdepth + 1))):
            return xal_iface_hdr_loop(s, al_wrap((i + 1)), n, nd, bdepth, 5, True, xal_xif_push_tok(acc, ")"))
        else:
            return (None, True)
    elif al_num_eq(mode, 13):
        nd = al_wrap((depth - 1))
        if al_num_eq(nd, al_wrap((bdepth + 1))):
            return xal_iface_hdr_loop(s, al_wrap((i + 1)), n, nd, bdepth, 0, True, xal_xif_push_tok(acc, ")!cap"))
        else:
            return (None, True)
    elif al_num_eq(mode, 2):
        nd = al_wrap((depth - 1))
        return xal_iface_hdr_loop(s, al_wrap((i + 1)), n, nd, bdepth, (0 if al_num_eq(nd, bdepth) else 2), may_if, xal_xif_push_tok(acc, ")"))
    elif al_num_eq(mode, 6):
        nd = al_wrap((depth - 1))
        if al_num_eq(nd, al_wrap((bdepth + 1))):
            return xal_iface_hdr_loop(s, al_wrap((i + 1)), n, nd, bdepth, 7, may_if, xal_xif_push_tok(acc, ")"))
        else:
            return xal_iface_hdr_loop(s, al_wrap((i + 1)), n, nd, bdepth, 6, may_if, xal_xif_push_tok(acc, ")"))
    elif al_num_eq(mode, 9):
        nd = al_wrap((depth - 1))
        if al_num_eq(nd, al_wrap((bdepth + 1))):
            return xal_iface_hdr_loop(s, al_wrap((i + 1)), n, nd, bdepth, 10, may_if, xal_xif_push_tok(acc, ")"))
        else:
            return xal_iface_hdr_loop(s, al_wrap((i + 1)), n, nd, bdepth, 9, may_if, xal_xif_push_tok(acc, ")"))
    else:
        return xal_iface_hdr_loop(s, al_wrap((i + 1)), n, al_wrap((depth - 1)), bdepth, 0, may_if, acc)

# Record interface-relevant atoms, or give up the fast key when a token needs the full reader.
# local
def xal_iface_hdr_atom(s: str, i: int, n: int, depth: int, bdepth: int, mode: int, may_if: bool, acc: list[str], c: int):
    e = xal_prescan_atom_end(s, i, n)
    if ((e < n) and
        (al_num_eq(al_at(s, e), 124) or
            al_num_eq(al_at(s, e), 92) or
            ((al_at(s, e) < 32) and
                (not (al_num_eq(al_at(s, e), 9) or al_num_eq(al_at(s, e), 10) or al_num_eq(al_at(s, e), 13)))))):
        return (None, True)
    elif ((al_num_eq(c, 100) or al_num_eq(c, 68)) and al_truthy(xal_mac_match_at_p(s, i, n))):
        return (None, True)
    elif (al_num_eq(al_wrap((e - i)), 6) and
        (al_num_eq(c, 118) or al_num_eq(c, 86)) and
        al_equal(string_downcase(al_sub(s, i, e)), "values")):
        return (None, True)
    elif al_num_eq(depth, bdepth):
        return xal_iface_hdr_loop(s, e, n, depth, bdepth, 0, may_if, acc)
    elif al_num_eq(mode, 1):
        tok = string_downcase(al_sub(s, i, e))
        if al_equal(tok, "defmacro"):
            return (None, True)
        elif (al_equal(tok, "struct") or
            al_equal(tok, "defstruct") or
            al_equal(tok, "newtype") or
            al_equal(tok, "data") or
            al_equal(tok, "type") or
            al_equal(tok, "export") or
            al_equal(tok, "import") or
            al_equal(tok, "extern-c") or
            al_equal(tok, "export-c") or
            al_equal(tok, "trait") or
            al_equal(tok, "impl")):
            return xal_iface_hdr_loop(s, e, n, depth, bdepth, 2, True, xal_xif_push_tok(xal_xif_push_tok(acc, "("), tok))
        elif al_equal(tok, "module"):
            if (bdepth > 0):
                return (None, True)
            else:
                return xal_iface_hdr_loop(s, e, n, depth, bdepth, 3, True, xal_xif_push_tok(xal_xif_push_tok(acc, "("), tok))
        elif (al_equal(tok, "def") or al_equal(tok, "defun")):
            return xal_iface_hdr_loop(s, e, n, depth, bdepth, 4, may_if, xal_xif_push_tok(xal_xif_push_tok(acc, "("), "def"))
        else:
            return xal_iface_hdr_loop(s, e, n, depth, bdepth, 0, may_if, acc)
    elif al_num_eq(mode, 2):
        return xal_iface_hdr_loop(s, e, n, depth, bdepth, 2, may_if, xal_xif_push_tok(acc, string_downcase(al_sub(s, i, e))))
    elif al_num_eq(mode, 3):
        return xal_iface_hdr_loop(s, e, n, depth, 1, 0, True, xal_xif_push_tok(acc, string_downcase(al_sub(s, i, e))))
    elif al_num_eq(mode, 4):
        return xal_iface_hdr_loop(s, e, n, depth, bdepth, 5, may_if, xal_xif_push_tok(acc, string_downcase(al_sub(s, i, e))))
    elif al_num_eq(mode, 5):
        tok = string_downcase(al_sub(s, i, e))
        if al_equal(tok, "nil"):
            return xal_iface_hdr_loop(s, e, n, depth, bdepth, 7, may_if, xal_xif_push_tok(acc, "nil"))
        else:
            return (None, True)
    elif al_num_eq(mode, 6):
        ptok = string_downcase(al_sub(s, i, e))
        return xal_iface_hdr_loop(s, e, n, depth, bdepth, 6, (may_if if al_truthy(may_if) else (al_bool(al_num_eq(c, 33)) or al_equal(ptok, "&rest"))), xal_xif_push_tok(acc, ptok))
    elif al_num_eq(mode, 7):
        if (al_num_eq(al_wrap((e - i)), 2) and
            al_num_eq(c, 45) and
            al_num_eq(al_at(s, al_wrap((i + 1))), 62)):
            return xal_iface_hdr_loop(s, e, n, depth, bdepth, 8, True, xal_xif_push_tok(acc, "->"))
        elif (al_num_eq(c, 33) and (al_wrap((e - i)) >= 2)):
            return xal_iface_hdr_loop(s, e, n, depth, bdepth, 0, True, xal_xif_push_tok(acc, ("!cap:" + string_downcase(al_sub(s, i, e)))))
        else:
            return xal_iface_hdr_loop(s, e, n, depth, bdepth, 0, may_if, acc)
    elif al_num_eq(mode, 8):
        return xal_iface_hdr_loop(s, e, n, depth, bdepth, 10, True, xal_xif_push_tok(acc, string_downcase(al_sub(s, i, e))))
    elif al_num_eq(mode, 9):
        return xal_iface_hdr_loop(s, e, n, depth, bdepth, 9, True, xal_xif_push_tok(acc, string_downcase(al_sub(s, i, e))))
    elif al_num_eq(mode, 10):
        if (al_num_eq(c, 33) and (al_wrap((e - i)) >= 2)):
            return xal_iface_hdr_loop(s, e, n, depth, bdepth, 0, True, xal_xif_push_tok(acc, ("!cap:" + string_downcase(al_sub(s, i, e)))))
        else:
            return xal_iface_hdr_loop(s, e, n, depth, bdepth, 0, may_if, acc)
    elif al_num_eq(mode, 11):
        if (al_num_eq(c, 33) and (al_wrap((e - i)) >= 2)):
            return xal_iface_hdr_loop(s, e, n, depth, bdepth, 13, True, xal_xif_push_tok(xal_xif_push_tok(acc, "(!cap"), string_downcase(al_sub(s, i, e))))
        else:
            return xal_iface_hdr_loop(s, e, n, depth, bdepth, 0, may_if, acc)
    elif al_num_eq(mode, 12):
        return xal_iface_hdr_loop(s, e, n, depth, bdepth, 12, True, xal_xif_push_tok(acc, string_downcase(al_sub(s, i, e))))
    elif al_num_eq(mode, 13):
        return xal_iface_hdr_loop(s, e, n, depth, bdepth, 13, True, xal_xif_push_tok(acc, string_downcase(al_sub(s, i, e))))
    else:
        return xal_iface_hdr_loop(s, e, n, depth, bdepth, 0, may_if, acc)

# Single-pass conservative scanner hashing only XIF-relevant forms (struct/defstruct/data/type/module/export/import + def/defun headers & caps),
# skipping function bodies and comments while failing closed to full-h16 on defmacro, |...|, escapes, control bytes, or unusual syntax.
# A bare `&rest` parameter marker counts as interface, even with no typed parameter and no return type: the
# marker is what tells a dependent unit to pack its call sites, so a unit that gains or loses one must
# produce a different header key instead of being written off as interface-free.
# Modes: 0=skip body, 1=form head at bdepth+1, 2=record full decl form, 3=module name, 4=def header start, 5=def params start,
# 6=def params body, 7=after def params (expect -> or !cap or skip), 8=return-type start, 9=return-type list body,
# 10=after return-type (expect !cap or skip), 11=tentative cap list start, 12=generic def header body, 13=cap list body.
def xal_iface_hdr_loop(s, i, n, depth, bdepth, mode, may_if, acc):
    if (i >= n):
        if (al_num_eq(depth, 0) and al_num_eq(bdepth, 0)):
            return ((xal_hash16(bytes_concat(reverse(acc))) if al_truthy(may_if) else ""), may_if)
        else:
            return (None, True)
    else:
        c = al_at(s, i)
        if (al_num_eq(c, 32) or al_num_eq(c, 10) or al_num_eq(c, 9) or al_num_eq(c, 13)):
            return xal_iface_hdr_loop(s, bytes_skip_ws(s, al_wrap((i + 1))), n, depth, bdepth, mode, may_if, acc)
        elif (c < 32):
            return (None, True)
        elif al_num_eq(c, 59):
            nl = bytes_find_byte(s, al_wrap((i + 1)), 10)
            return xal_iface_hdr_loop(s, (n if (nl < 0) else al_wrap((nl + 1))), n, depth, bdepth, mode, may_if, acc)
        elif (al_num_eq(c, 124) or al_num_eq(c, 92)):
            return (None, True)
        elif al_num_eq(c, 34):
            ni = xal_mac_skip_str(s, al_wrap((i + 1)), n)
            if al_num_eq(depth, bdepth):
                return (None, True)
            elif (al_num_eq(mode, 1) or
                al_num_eq(mode, 3) or
                al_num_eq(mode, 4) or
                al_num_eq(mode, 5) or
                al_num_eq(mode, 12) or
                al_num_eq(mode, 13)):
                return (None, True)
            elif (al_num_eq(mode, 2) or al_num_eq(mode, 6) or al_num_eq(mode, 9)):
                return xal_iface_hdr_loop(s, ni, n, depth, bdepth, mode, may_if, xal_xif_push_tok(acc, al_sub(s, i, ni)))
            elif al_num_eq(mode, 8):
                return xal_iface_hdr_loop(s, ni, n, depth, bdepth, 10, True, xal_xif_push_tok(acc, al_sub(s, i, ni)))
            else:
                return xal_iface_hdr_loop(s, ni, n, depth, bdepth, 0, may_if, acc)
        elif (al_num_eq(c, 39) or al_num_eq(c, 96) or al_num_eq(c, 44)):
            if al_num_eq(depth, bdepth):
                return (None, True)
            elif (al_num_eq(mode, 1) or
                al_num_eq(mode, 3) or
                al_num_eq(mode, 4) or
                al_num_eq(mode, 5) or
                al_num_eq(mode, 8) or
                al_num_eq(mode, 12) or
                al_num_eq(mode, 13)):
                return (None, True)
            elif (al_num_eq(mode, 2) or al_num_eq(mode, 6) or al_num_eq(mode, 9)):
                ni = (
                    al_wrap((i + 2))
                    if (al_num_eq(c, 44) and (al_wrap((i + 1)) < n) and al_num_eq(al_at(s, al_wrap((i + 1))), 64))
                    else al_wrap((i + 1))
                )
                return xal_iface_hdr_loop(s, ni, n, depth, bdepth, mode, may_if, xal_xif_push_tok(acc, al_sub(s, i, ni)))
            else:
                return xal_iface_hdr_loop(s, al_wrap((i + 1)), n, depth, bdepth, 0, may_if, acc)
        elif (al_num_eq(c, 35) and (al_wrap((i + 1)) < n) and al_num_eq(al_at(s, al_wrap((i + 1))), 40)):
            if (al_num_eq(depth, bdepth) or
                al_num_eq(mode, 1) or
                al_num_eq(mode, 2) or
                al_num_eq(mode, 3) or
                al_num_eq(mode, 4) or
                al_num_eq(mode, 5) or
                al_num_eq(mode, 6) or
                al_num_eq(mode, 8) or
                al_num_eq(mode, 9) or
                al_num_eq(mode, 12) or
                al_num_eq(mode, 13)):
                return (None, True)
            else:
                return xal_iface_hdr_loop(s, al_wrap((i + 1)), n, depth, bdepth, 0, may_if, acc)
        elif al_num_eq(c, 40):
            return xal_iface_hdr_open(s, i, n, depth, bdepth, mode, may_if, acc)
        elif al_num_eq(c, 41):
            return xal_iface_hdr_close(s, i, n, depth, bdepth, mode, may_if, acc)
        else:
            return xal_iface_hdr_atom(s, i, n, depth, bdepth, mode, may_if, acc, c)

# Compute a conservative XIF1 header cache key (falling back to full-h16 on defmacro/escapes) plus may-have-iface flag.
def xal_iface_header_key(src, full_h16):
    if (src is None):
        return (full_h16, True)
    else:
        n = al_len(src)
        hdr_h16, may_if = xal_iface_hdr_loop(src, xal_skip_shebang(src, n), n, 0, 0, 0, None, None)
        if (not al_truthy(may_if)):
            return ("", None)
        elif (hdr_h16 is None):
            return (full_h16, True)
        else:
            return (hdr_h16, True)

# Probe HMAC-authenticated .xif interface files (using header-key to skip body-only edits and keeping hit bytes) and enqueue 'iface' jobs for misses.
# !caps: (!fs-ro !try)
def xal_xif_collect_loop_with(orig_paths, paths, hashes, sizes, idx, comp_key, cache_dir, compiler_bin, secret, src_map, jobs_rev, out_rev):
    if (paths is None):
        return (reverse(jobs_rev), reverse(out_rev))
    else:
        p = head(paths)
        h16 = head(hashes)
        cached_src = (src_map.get(idx) if al_truthy(src_map) else None)
        src = (cached_src if al_truthy(cached_src) else xal_read_matching_source(p, h16))
        xif_key, may_if = xal_iface_header_key(src, h16)
        if ((not (src is None)) and (not al_truthy(may_if))):
            return xal_xif_collect_loop_with(tail(orig_paths), tail(paths), tail(hashes), tail(sizes), al_wrap((idx + 1)), comp_key, cache_dir, compiler_bin, secret, src_map, jobs_rev, cons(None, out_rev))
        else:
            xp = xal_xif_path(cache_dir, comp_key, xif_key)
            txt = xal_read_authentic(secret, xp)
            if al_truthy(txt):
                return xal_xif_collect_loop_with(tail(orig_paths), tail(paths), tail(hashes), tail(sizes), al_wrap((idx + 1)), comp_key, cache_dir, compiler_bin, secret, src_map, jobs_rev, cons(cons(sym("hit"), txt), out_rev))
            else:
                job = [
                    sym("iface"),
                    compiler_bin,
                    p,
                    None,
                    [cache_dir, idx, h16, head(orig_paths)],
                    xp,
                    head(sizes),
                    secret
                ]
                return xal_xif_collect_loop_with(tail(orig_paths), tail(paths), tail(hashes), tail(sizes), al_wrap((idx + 1)), comp_key, cache_dir, compiler_bin, secret, src_map, cons(job, jobs_rev), cons(cons(sym("miss"), xp), out_rev))

# Authenticate and parse every unit's .xif interface file (reusing already-authenticated hit bytes) into an index->interface map.
# !caps: (!fs-ro !try)
def xal_xif_load_all(xps, secret, idx, acc):
    if (xps is None):
        return (acc, None)
    else:
        xp = head(xps)
        if (xp is None):
            return xal_xif_load_all(tail(xps), secret, al_wrap((idx + 1)), map_put(acc, idx, [None, None, None]))
        elif (pairp(xp) and al_eq(head(xp), sym("hit"))):
            rec, perr = xal_xif_parse(tail(xp))
            if al_truthy(perr):
                return (None, (perr + ": cached interface"))
            else:
                return xal_xif_load_all(tail(xps), secret, al_wrap((idx + 1)), map_put(acc, idx, rec))
        else:
            path = (tail(xp) if pairp(xp) else xp)
            txt = xal_read_authentic(secret, path)
            if (txt is None):
                return (None, ("Cannot read module interface: " + path))
            else:
                rec, perr = xal_xif_parse(txt)
                if al_truthy(perr):
                    return (None, (perr + ": " + path))
                else:
                    return xal_xif_load_all(tail(xps), secret, al_wrap((idx + 1)), map_put(acc, idx, rec))

# Test whether `s` occurs in a list of strings (used to skip a generic struct/data's own type parameters).
def xal_xif_str_in_list(s: str, xs) -> bool:
    if (not pairp(xs)):
        return None
    elif (stringp(head(xs)) and al_equal(s, head(xs))):
        return True
    else:
        return xal_xif_str_in_list(s, tail(xs))

# Test whether trigger owner list `idxs` includes any sibling unit index other than `self`.
def xal_xif_has_sib_idx(idxs: XalIntlist, self: int) -> bool:
    if (idxs is None):
        return None
    elif (not al_num_eq(head(idxs), self)):
        return True
    else:
        return xal_xif_has_sib_idx(tail(idxs), self)

# Test whether any non-type-parameter symbol in `syms` triggers a sibling unit's metas in `tmap`.
def xal_xif_syms_hit_sib(syms: XalStrlist, tparams, self: int, tmap: dict[str, XalIntlist]) -> bool:
    if (syms is None):
        return None
    else:
        tok = head(syms)
        if ((not al_truthy(xal_xif_str_in_list(tok, tparams))) and
            al_truthy(xal_xif_has_sib_idx(xal_xif_trig_idxs(tok, tmap), self))):
            return True
        else:
            return xal_xif_syms_hit_sib(tail(syms), tparams, self, tmap)

# Find the byte index of the last `/` in `s` (or -1 when absent) to derive generated constructor names.
def xal_xif_last_slash(s: str, i: int, n: int, last: int) -> int:
    if (i >= n):
        return last
    else:
        return xal_xif_last_slash(s, al_wrap((i + 1)), n, (i if al_num_eq(al_at(s, i), 47) else last))

# Derive the generated constructor name (`make-<s>` or `<mod>/make-<s>`) for struct name `nstr`.
def xal_xif_struct_ctor_name(nstr: str) -> str:
    sl = xal_xif_last_slash(nstr, 0, al_len(nstr), -1)
    if (sl < 0):
        return ("make-" + nstr)
    else:
        return (al_sub(nstr, 0, al_wrap((sl + 1))) + "make-" + al_sub(nstr, al_wrap((sl + 1)), al_len(nstr)))

# Find the 2-arity constructor stub text for `ctor` in a unit's parsed XIF1 `S` records, or nil.
def xal_xif_find_ctor2_stub(sigs: XalVeclist, ctor: str):
    if (sigs is None):
        return None
    else:
        sg = head(sigs)
        if (al_equal(al_at(sg, 0), ctor) and al_num_eq(al_at(sg, 1), 2)):
            return al_at(sg, 2)
        else:
            return xal_xif_find_ctor2_stub(tail(sigs), ctor)

# Detect a 1-field struct `(struct S (x T))` that phase 1 misparsed as 2 untyped fields because `T` is a sibling type:
# its generated 2-arg constructor stub `(def make-s (x t) ...)` carries the candidate type name `t` as its 2nd param.
def xal_xif_one_field_hit_sib(nstr: str, sigs: XalVeclist, tparams, self: int, tmap: dict[str, XalIntlist]) -> bool:
    stub = xal_xif_find_ctor2_stub(sigs, xal_xif_struct_ctor_name(nstr))
    if (stub is None):
        return None
    else:
        r = try_parse_lisp(stub)
        if (not al_eq(al_at(r, 0), sym("ok"))):
            return None
        else:
            fs = al_at(r, 1)
            f = (head(fs) if pairp(fs) else None)
            ps = (nth(2, f) if (pairp(f) and pairp(tail(f)) and pairp(tail(tail(f)))) else None)
            p2 = (head(tail(ps)) if (pairp(ps) and pairp(tail(ps))) else None)
            if (symbolp(p2) and (not (p2 is None))):
                tok = string_downcase(str(p2))
                return (
                    xal_xif_has_sib_idx(xal_xif_trig_idxs(tok, tmap), self)
                    if (not al_truthy(xal_xif_str_in_list(tok, tparams)))
                    else None
                )
            else:
                return None

# Test whether one `__xa_struct_meta` or `__xa_data_meta` string references any sibling meta trigger in `tmap`.
def xal_xif_sd_meta_needs_p(m: str, sigs: XalVeclist, self: int, tmap: dict[str, XalIntlist]) -> bool:
    if al_truthy(string_eq_at(m, 0, "(__xa_struct_meta")):
        r = try_parse_lisp(m)
        if (not al_eq(al_at(r, 0), sym("ok"))):
            return True
        else:
            fs = al_at(r, 1)
            f = (head(fs) if pairp(fs) else None)
            nstr = (nth(1, f) if (pairp(f) and pairp(tail(f)) and stringp(nth(1, f))) else "")
            nf = (nth(2, f) if (pairp(f) and pairp(tail(tail(f))) and numberp(nth(2, f))) else 0)
            ftypes = (nth(3, f) if (pairp(f) and pairp(tail(tail(tail(f))))) else None)
            rawftypes = (nth(5, f) if (pairp(f) and pairp(tail(tail(tail(tail(tail(f))))))) else None)
            tparams = (nth(6, f) if (pairp(f) and pairp(tail(tail(tail(tail(tail(tail(f)))))))) else None)
            if al_truthy(xal_xif_syms_hit_sib(xal_xif_syms_loop([rawftypes], None), tparams, self, tmap)):
                return True
            else:
                return (
                    (
                        (
                            xal_xif_one_field_hit_sib(nstr, sigs, tparams, self, tmap)
                            if al_equal(rawftypes, [0, 0])
                            else None
                        )
                        if al_equal(ftypes, [0, 0])
                        else None
                    )
                    if al_num_eq(nf, 2)
                    else None
                )
    elif al_truthy(string_eq_at(m, 0, "(__xa_data_meta")):
        r = try_parse_lisp(m)
        if (not al_eq(al_at(r, 0), sym("ok"))):
            return True
        else:
            fs = al_at(r, 1)
            f = (head(fs) if pairp(fs) else None)
            tparams = (nth(5, f) if (pairp(f) and pairp(tail(tail(tail(tail(tail(f))))))) else None)
            rawvars = (nth(6, f) if (pairp(f) and pairp(tail(tail(tail(tail(tail(tail(f)))))))) else None)
            return xal_xif_syms_hit_sib(xal_xif_syms_loop([rawvars], None), tparams, self, tmap)
    else:
        return None

# Scan a unit's phase-1 metas to decide whether any own struct/data meta depends on a sibling meta trigger.
def xal_xif_sd_needs_refine_loop(metas: XalStrlist, sigs: XalVeclist, self: int, tmap: dict[str, XalIntlist]) -> bool:
    if (metas is None):
        return None
    elif al_truthy(xal_xif_sd_meta_needs_p(head(metas), sigs, self, tmap)):
        return True
    else:
        return xal_xif_sd_needs_refine_loop(tail(metas), sigs, self, tmap)

# Gate interface phase 2: true only when unit `self` defines a struct/data whose field types mention a sibling trigger.
def xal_xif_sd_needs_refine_p(self: int, rec: list[Any], ictx: list[Any]) -> bool:
    return xal_xif_sd_needs_refine_loop(al_at(rec, 1), al_at(rec, 2), self, al_at(ictx, 1))

# Polynomial ADT name hash mod 100000 seeded with 7, mirroring the compiler's xa-data-str-hash over the name bytes.
def xal_dbase_hash(s: str, i: int, n: int, acc: int) -> int:
    if (i >= n):
        return acc
    else:
        return xal_dbase_hash(s, al_wrap((i + 1)), n, (al_wrap((al_wrap((acc * 31)) + al_at(s, i))) % 100000))

# First free 64-tag slot base at or after hash slot `h` (wrapping), mirroring xa-data-alloc-base-loop; -1 if exhausted.
def xal_dbase_alloc(h: int, cnt: int, taken: XalIdxset) -> int:
    if (cnt >= 100000):
        return -1
    else:
        base = al_wrap((1000 + al_wrap((h * 64))))
        if (base in taken):
            return xal_dbase_alloc((al_wrap((h + 1)) % 100000), al_wrap((cnt + 1)), taken)
        else:
            return base

# (name . base) of an XIF1 `__xa_data_meta` or private `__xa_data_base` metadata text, or nil for any other meta.
def xal_dbase_meta_nb(m: str):
    if (not (al_truthy(string_eq_at(m, 0, "(__xa_data_meta")) or
        al_truthy(string_eq_at(m, 0, "(__xa_data_base")))):
        return None
    else:
        r = try_parse_lisp(m)
        if (not al_eq(al_at(r, 0), sym("ok"))):
            return None
        else:
            fs = al_at(r, 1)
            f = (head(fs) if pairp(fs) else None)
            if (pairp(f) and
                pairp(tail(f)) and
                pairp(tail(tail(f))) and
                stringp(nth(1, f)) and
                numberp(nth(2, f))):
                return cons(nth(1, f), nth(2, f))
            else:
                return None

# Allocate one unit's data metas (declaration order) against the bases already taken; returns
# (vec taken pin-items-rev mismatch) where mismatch is true when any allocated base differs from the interface's.
def xal_dbase_unit(metas: XalStrlist, taken: XalIdxset, items: XalStrlist, mismatch: bool) -> list[Any]:
    if (metas is None):
        return [taken, items, mismatch]
    else:
        nb = xal_dbase_meta_nb(head(metas))
        if (nb is None):
            return xal_dbase_unit(tail(metas), taken, items, mismatch)
        else:
            nm = string_downcase(head(nb))
            cb = xal_dbase_alloc(xal_dbase_hash(nm, 0, al_len(nm), 7), 0, taken)
            return xal_dbase_unit(tail(metas), map_put(taken, cb, True), cons(("(xif-meta (__xa_data_base " + format_sexp(nm) + " " + str(cb) + "))"), items), (mismatch if al_truthy(mismatch) else al_bool((not al_equal(cb, tail(nb))))))

# Replay the whole-program tag-base allocation over units 0..n-1 in manifest order; a unit whose isolated interface
# bases differ gets pins for ALL its data types.
def xal_dbase_pins_loop(i: int, n: int, imap: XalIdxvecmap, taken: XalIdxset, pins: XalIdxstrmap) -> XalIdxstrmap:
    if (i >= n):
        return pins
    else:
        rec = imap.get(i)
        r = xal_dbase_unit((None if (rec is None) else al_at(rec, 1)), taken, None, None)
        return xal_dbase_pins_loop(al_wrap((i + 1)), n, imap, al_at(r, 0), (map_put(pins, i, string_join(reverse(al_at(r, 1)), " ")) if al_truthy(al_at(r, 2)) else pins))

# Unit index -> space-joined `(xif-meta (__xa_data_base ...))` pin items for every unit whose phase-1 interface bases
# are not the whole-program ones (empty map in the common no-collision case).
def xal_dbase_pins(imap: XalIdxvecmap, n: int) -> XalIdxstrmap:
    return xal_dbase_pins_loop(0, n, imap, {}, {})

# Splice pin items into a "(item ...)\n" interface item list (creating the list when it is empty).
def xal_xif_items_with_pins(txt: str, pin: str) -> str:
    if al_num_eq(al_len(pin), 0):
        return txt
    elif al_num_eq(al_len(txt), 0):
        return ("(" + pin + ")\n")
    else:
        return (al_sub(txt, 0, al_wrap((al_len(txt) - 2))) + " " + pin + ")\n")

# Interface context extended with the unit index -> pin items map (slot 5) for object compiles.
def xal_xif_with_pins(ictx: list[Any], pins: XalIdxstrmap) -> list[Any]:
    return [
        al_at(ictx, 0),
        al_at(ictx, 1),
        al_at(ictx, 2),
        al_at(ictx, 3),
        al_at(ictx, 4),
        pins,
        al_vec_get_or(ictx, 6, None)
    ]

# Pin items of unit `idx` from an interface context ("" when the context carries none).
def xal_xif_pin_for(ictx: list[Any], idx: int) -> str:
    pm = al_vec_get_or(ictx, 5, None)
    if (pm is None):
        return ""
    else:
        return al_map_get_or(pm, idx, "")

# Plan one interface re-derivation round. Mode 'pin re-derives every pinned unit from its pins alone (its isolated
# phase-1 interface with whole-program ADT tag bases, never sibling metas); mode 'rest re-derives every unit whose
# struct/data metas reference a sibling trigger or that imports sibling modules and publishes an interface, skipping
# units whose effective item string is unchanged from `prev-items`. Returns (values jobs plan next-prev-items).
# !caps: (!fs-ro !try)
def xal_xif_refine_plan(idx, mode, pins, imap, ictx, sums, orig_paths, paths, hashes, sizes, comp_key, cache_dir, compiler_bin, secret, src_map, prev_items, jobs, plan):
    if (paths is None):
        return (reverse(jobs), reverse(plan), prev_items)
    else:
        rec = imap.get(idx)
        sum_2 = head(sums)
        pin = al_map_get_or(pins, idx, "")
        has_iface = (
            (al_bool((not (al_at(rec, 1) is None))) or al_bool((not (al_at(rec, 2) is None))))
            if al_truthy(rec)
            else None
        )
        needs_sib = (
            (
                al_or(
                    xal_xif_sd_needs_refine_p(idx, rec, ictx),
                    lambda: al_or(
                        xal_t21a_needs_refine_p(idx, rec, ictx),
                        lambda: al_or(
                            (al_bool((al_len(al_at(sum_2, 6)) > 0)) if al_truthy(has_iface) else None),
                            lambda: xal_xif_tgen_retry_p(al_at(rec, 1))
                        )
                    )
                )
                if al_truthy(rec)
                else None
            )
            if (not al_eq(mode, sym("pin")))
            else None
        )
        sib = (
            xal_xif_meta_text_refine(idx, al_at(sum_2, 5), al_at(sum_2, 10), al_at(sum_2, 6), ictx)
            if al_truthy(needs_sib)
            else ""
        )
        items = (xal_xif_items_with_pins("", pin) if al_eq(mode, sym("pin")) else ("" if al_num_eq(al_len(sib), 0) else xal_xif_items_with_pins(sib, pin)))
        unchanged = (
            al_bool((not al_eq(mode, sym("pin")))) and
            (al_bool((al_len(items) > 0)) and al_equal(al_map_get_or(prev_items, idx, ""), items))
        )
        if (al_num_eq(al_len(items), 0) or al_truthy(unchanged)):
            return xal_xif_refine_plan(al_wrap((idx + 1)), mode, pins, imap, ictx, tail(sums), tail(orig_paths), tail(paths), tail(hashes), tail(sizes), comp_key, cache_dir, compiler_bin, secret, src_map, prev_items, jobs, plan)
        else:
            p = head(paths)
            h16 = head(hashes)
            cached_src = (src_map.get(idx) if al_truthy(src_map) else None)
            src = (cached_src if al_truthy(cached_src) else xal_read_matching_source(p, h16))
            nprev = (prev_items if al_eq(mode, sym("pin")) else map_put(prev_items, idx, items))
            hkey, _may = xal_iface_header_key(src, h16)
            xp = xal_xif_path(cache_dir, comp_key, xal_hash16_multi(["xifr3", hkey, items]))
            txt = xal_read_authentic(secret, xp)
            if al_truthy(txt):
                return xal_xif_refine_plan(al_wrap((idx + 1)), mode, pins, imap, ictx, tail(sums), tail(orig_paths), tail(paths), tail(hashes), tail(sizes), comp_key, cache_dir, compiler_bin, secret, src_map, nprev, jobs, cons(cons(idx, cons(sym("hit"), txt)), plan))
            else:
                return xal_xif_refine_plan(al_wrap((idx + 1)), mode, pins, imap, ictx, tail(sums), tail(orig_paths), tail(paths), tail(hashes), tail(sizes), comp_key, cache_dir, compiler_bin, secret, src_map, nprev, cons(
                    [
                        sym("iface"),
                        compiler_bin,
                        p,
                        items,
                        [cache_dir, idx, h16, head(orig_paths)],
                        xp,
                        head(sizes),
                        secret
                    ],
                    jobs
                ), cons(cons(idx, cons(sym("miss"), xp)), plan))

# Whether a unit's interface carries the Wave-T14 `(__xa_tgen_retry)` marker: its templates could not expand without
# sibling metas, so its interface is re-derived with them like any other sibling-dependent unit.
def xal_xif_tgen_retry_p(metas: XalStrlist) -> bool:
    if (metas is None):
        return None
    elif al_truthy(string_eq_at(head(metas), 0, "(__xa_tgen_retry")):
        return True
    else:
        return xal_xif_tgen_retry_p(tail(metas))

# Parse every planned refined interface (authenticating misses just written) into the index->interface map,
# tracking whether any unit's parsed interface changed.
# !caps: (!fs-ro !try)
def xal_xif_refine_load(plan, imap, secret, changed):
    if (plan is None):
        return (imap, None, changed)
    else:
        idx = head(head(plan))
        ent = tail(head(plan))
        txt = (tail(ent) if al_eq(head(ent), sym("hit")) else xal_read_authentic(secret, tail(ent)))
        if (txt is None):
            return (None, ("Cannot read refined module interface: " + tail(ent)), None)
        else:
            rec, perr = xal_xif_parse(txt)
            if al_truthy(perr):
                return (None, (perr + ": refined interface"), None)
            else:
                old = imap.get(idx)
                return xal_xif_refine_load(tail(plan), map_put(imap, idx, rec), secret, (changed if al_truthy(changed) else al_bool((not al_equal(old, rec)))))

# Run one planned interface re-derivation round (`mode` 'pin or 'rest) and load its interfaces into `imap`.
# !caps: (!io !fs !exec !actors !try)
def xal_xif_refine_round(mode, pins, imap, ictx, sums, orig_paths, paths, hashes, sizes, comp_key, cache_dir, compiler_bin, secret, src_map, prev_items, nw):
    jobs, plan, nprev = xal_xif_refine_plan(0, mode, pins, imap, ictx, sums, orig_paths, paths, hashes, sizes, comp_key, cache_dir, compiler_bin, secret, src_map, prev_items, None, None)
    if (plan is None):
        return (imap, None, None, nprev)
    else:
        jerr = xal_run_compile_jobs(jobs, nw)
        if al_truthy(jerr):
            return (None, jerr, None, nprev)
        else:
            imap2, lerr, changed = xal_xif_refine_load(plan, imap, secret, None)
            return (imap2, lerr, changed, nprev)

# Fixed-point sibling-interface refinement loop converging multi-hop cross-unit imports and alias chains; fails closed if max-rounds is reached while still changing.
# !caps: (!io !fs !exec !actors !try)
def xal_xif_refine_fp(round, max_rounds, pins, imap, ictx, sums, orig_paths, paths, hashes, sizes, comp_key, cache_dir, compiler_bin, secret, src_map, prev_items, nw):
    if (round >= max_rounds):
        return (None, ("Link error: XIF1 interface refinement did not converge within " + str(max_rounds) + " rounds"))
    else:
        imap1, err, changed, nprev = xal_xif_refine_round(sym("rest"), pins, imap, ictx, sums, orig_paths, paths, hashes, sizes, comp_key, cache_dir, compiler_bin, secret, src_map, prev_items, nw)
        if al_truthy(err):
            return (None, err)
        elif (not al_truthy(changed)):
            return (imap1, None)
        else:
            return xal_xif_refine_fp(al_wrap((round + 1)), max_rounds, pins, imap1, xal_xif_context(imap1, xal_list_len(paths), {}), sums, orig_paths, paths, hashes, sizes, comp_key, cache_dir, compiler_bin, secret, src_map, nprev, nw)

# Interface phase 2 (N-01/N-02): a unit's isolated interface parses its struct/data fields and sibling imports without
# sibling `type` aliases, struct names, or module interfaces, while its compile sees them; re-derive such interfaces to
# a fixed point with exactly the sibling metas the unit's compile receives so dependents get the same raw-f64/raw-i64
# layout, single-field arity, and qualified imported types. When some unit's isolated ADT tag bases are not the
# whole-program ones, a pins-only round first gives every unit its whole-program bases, so refinement never collides.
# !caps: (!io !fs !exec !actors !try)
def xal_xif_refine(imap, ictx, sums, orig_paths, paths, hashes, sizes, comp_key, cache_dir, compiler_bin, secret, src_map, nw):
    n = xal_list_len(paths)
    max_rounds = (12 if (n < 8) else al_wrap((n + 4)))
    pins = xal_dbase_pins(imap, n)
    if al_num_eq(al_len(pins), 0):
        return xal_xif_refine_fp(0, max_rounds, pins, imap, ictx, sums, orig_paths, paths, hashes, sizes, comp_key, cache_dir, compiler_bin, secret, src_map, {}, nw)
    else:
        imap1, perr, _ch, _np = xal_xif_refine_round(sym("pin"), pins, imap, ictx, sums, orig_paths, paths, hashes, sizes, comp_key, cache_dir, compiler_bin, secret, src_map, {}, nw)
        if al_truthy(perr):
            return (None, perr)
        else:
            return xal_xif_refine_fp(0, max_rounds, pins, imap1, xal_xif_context(imap1, n, {}), sums, orig_paths, paths, hashes, sizes, comp_key, cache_dir, compiler_bin, secret, src_map, {}, nw)

# A struct/data type name may be defined by exactly one module: two modules
# defining the same name with different layouts would silently share the type
# tag and confuse every cross-module accessor. Modules that only USE a type
# carry no meta for it, so they are unaffected.
# Unescape the first double-quoted string literal in an XIF1 'M' metadata S-expression.
def xal_xif_meta_name_loop(m: str, i: int, n: int, start: int, acc: XalStrlist):
    if (i >= n):
        return None
    elif al_num_eq(al_at(m, i), 34):
        return bytes_concat(reverse(cons(al_sub(m, start, i), acc)))
    elif al_num_eq(al_at(m, i), 92):
        if (al_wrap((i + 1)) >= n):
            return None
        else:
            c = al_at(m, al_wrap((i + 1)))
            rep = ("\n" if al_num_eq(c, 110) else ("\t" if al_num_eq(c, 116) else ("\r" if al_num_eq(c, 114) else ("\"" if al_num_eq(c, 34) else ("\\" if al_num_eq(c, 92) else al_sub(m, al_wrap((i + 1)), al_wrap((i + 2))))))))
            return xal_xif_meta_name_loop(m, al_wrap((i + 2)), n, al_wrap((i + 2)), cons(rep, cons(al_sub(m, start, i), acc)))
    else:
        return xal_xif_meta_name_loop(m, al_wrap((i + 1)), n, start, acc)

# Extract the double-quoted struct/data type name from an XIF1 'M' metadata S-expression.
def xal_xif_meta_name(m: str):
    q1 = string_find(m, "\"", 0)
    if (q1 >= 0):
        return xal_xif_meta_name_loop(m, al_wrap((q1 + 1)), al_len(m), al_wrap((q1 + 1)), None)
    else:
        return None

# Duplicate-detection kind and display name of one XIF1 'M' metadata record: a module, a struct/data/trait type
# name, or a (trait, type) impl pair, which two units must never both provide.
def xal_xif_meta_dup_key(m: str):
    if al_truthy(xal_t15_member_p(xal_t15_meta_head(m), ["__xa_impl_meta2", "__xa_xif_feat"])):
        return None
    elif al_equal(xal_t15_meta_head(m), "__xa_newtype_meta"):
        return xal_t21a_dup_key(m)
    elif al_truthy(xal_xu_head_p(xal_t15_meta_head(m))):
        return xal_xu_dup_key(m)
    else:
        return xal_xif_meta_dup_key_1(m)

# Duplicate key of a Wave-T11 record (`xal-xif-meta-dup-key`; a meta2 impl is covered by the overlap pass).
def xal_xif_meta_dup_key_1(m: str):
    if al_equal(xal_t15_meta_head(m), "__xa_impl_meta"):
        r = try_parse_lisp(m)
        if (not al_eq(al_at(r, 0), sym("ok"))):
            return None
        else:
            fs = al_at(r, 1)
            if (not pairp(fs)):
                return None
            else:
                f = head(fs)
                if (pairp(f) and (xal_list_len(f) >= 3) and stringp(nth(1, f)) and stringp(nth(2, f))):
                    return cons("impl", (nth(1, f) + " for " + nth(2, f)))
                else:
                    return None
    else:
        nm = xal_xif_meta_name(m)
        if (nm is None):
            return None
        elif (al_truthy(string_eq_at(m, 0, "(__xa_tgen_meta")) or
            al_truthy(string_eq_at(m, 0, "(__xa_tgen_none"))):
            return cons("tgen", nm)
        else:
            return cons(("mod" if al_truthy(string_eq_at(m, 0, "(__xa_mod_meta")) else "typ"), nm)

# Message prefix naming what a cross-unit metadata collision duplicates.
def xal_xif_dup_kind_msg(kind: str) -> str:
    if al_equal(kind, "mod"):
        return "Link error: duplicate module "
    elif al_equal(kind, "impl"):
        return "Link error: duplicate impl of trait "
    elif al_equal(kind, "tgen"):
        return "Link error: duplicate constrained generic template "
    elif al_equal(kind, "pimpl"):
        return "Link error: duplicate parameterized impl template transport of trait "
    elif al_equal(kind, "tdef"):
        return "Link error: duplicate default method template of trait "
    else:
        return "Link error: duplicate struct/data type "

# Check one unit's module, struct/data/trait type, and impl metadata entries against previously seen owners to
# reject cross-file module, type, or (trait, type) impl collisions.
def xal_xif_dup_metas(ms: XalStrlist, idx: int, paths: XalStrlist, seen: dict[str, Any]) -> tuple[Any, dict[str, Any]]:
    if (ms is None):
        return cons(None, seen)
    else:
        m = head(ms)
        kn = xal_xif_meta_dup_key(m)
        if (kn is None):
            return xal_xif_dup_metas(tail(ms), idx, paths, seen)
        else:
            r = xal_t21a_dup_step(m, kn, idx, paths, seen)
            if al_truthy(head(r)):
                return r
            else:
                return xal_xif_dup_metas(tail(ms), idx, paths, tail(r))

# `((method . trait) ...)` of every method the `__xa_trait_meta` records of one unit declare.
def xal_xif_trait_methods_of(ms: XalStrlist, acc: list[Any]) -> list[Any]:
    if (ms is None):
        return acc
    else:
        m = head(ms)
        h = xal_t15_meta_head(m)
        r = (
            try_parse_lisp(m)
            if al_truthy(xal_t15_member_p(h, ["__xa_trait_meta", "__xa_trait_meta2"]))
            else None
        )
        f = (
            head(al_at(r, 1))
            if ((not (r is None)) and al_eq(al_at(r, 0), sym("ok")) and pairp(al_at(r, 1)))
            else None
        )
        return xal_xif_trait_methods_of(tail(ms), (xal_t15_trait2_members(f, acc) if al_equal(h, "__xa_trait_meta2") else (xal_xif_trait_meth_names(nth(4, f), nth(1, f), acc) if (pairp(f) and al_num_eq(xal_list_len(f), 5) and stringp(nth(1, f))) else acc)))

# Pairs each method name of one trait record's method list with the trait name.
def xal_xif_trait_meth_names(ms, tname: str, acc: list[Any]) -> list[Any]:
    if (not pairp(ms)):
        return acc
    else:
        return xal_xif_trait_meth_names(tail(ms), tname, (
            cons(cons(head(head(ms)), tname), acc)
            if (pairp(head(ms)) and stringp(head(head(ms))))
            else acc
        ))

# Names of a unit's packed public top-level definitions (an XSG8 summary's u32-length-prefixed name and u32 arity
# pairs), untyped functions included.
def xal_top_ord_names(tbin: str, pos: int, n: int, acc: XalStrlist) -> XalStrlist:
    if (pos >= n):
        return acc
    else:
        nm, p1 = xal_read_str_at(tbin, pos)
        return xal_top_ord_names(tbin, al_wrap((p1 + 4)), n, cons(nm, acc))

# Records unit `idx` as an owner of every name in `names`.
def xal_xif_add_owners(names: XalStrlist, idx: int, owners: dict[str, XalIntlist]) -> dict[str, XalIntlist]:
    if (names is None):
        return owners
    else:
        return xal_xif_add_owners(tail(names), idx, map_put(owners, head(names), cons(idx, al_map_get_or(owners, head(names), None))))

# Names of the XIF1 `S` signatures of one unit: its typed functions and the generated struct / ADT helpers
# (`make-foo`, `foo-p`, `foo-x`, `foo-with-x`, constructors and accessors).
def xal_xif_sig_names(sigs: XalVeclist, acc: XalStrlist) -> XalStrlist:
    if (sigs is None):
        return acc
    else:
        return xal_xif_sig_names(tail(sigs), cons(al_at(head(sigs), 0), acc))

# Owner map of every name some unit defines for its siblings: XIF1 `S` signatures and, from the XSG8 summaries,
# every public top-level definition.
def xal_xif_owner_map(i: int, n: int, imap: XalIdxvecmap, sums: XalVeclist, owners: dict[str, XalIntlist]):
    if (i >= n):
        return owners
    else:
        o1 = xal_xif_add_owners(xal_xif_sig_names(al_at(imap.get(i), 2), None), i, owners)
        tbin = (al_at(head(sums), 4) if pairp(sums) else "")
        o2 = (
            o1
            if al_num_eq(al_len(tbin), 0)
            else xal_xif_add_owners(xal_top_ord_names(tbin, 0, al_len(tbin), None), i, o1)
        )
        return xal_xif_owner_map(al_wrap((i + 1)), n, imap, (tail(sums) if pairp(sums) else None), o2)

# First owner of `nm` other than unit `self`, or -1.
def xal_xif_other_owner(ixs: XalIntlist, self: int) -> int:
    if (ixs is None):
        return -1
    elif (not al_num_eq(head(ixs), self)):
        return head(ixs)
    else:
        return xal_xif_other_owner(tail(ixs), self)

# Checks the trait methods of unit `i` against every definition of the other units, every user macro (macros
# expand across all units through the shared macro prelude and per-unit wave expansion), every unqualified
# top-level import (`iowners`, which binds a module member in unqualified call position and captures the method),
# and every binding a module body takes and calls (`sowners`, `xal-scope-owner-map`).
def xal_xif_trait_collide_unit(ms: list[Any], i: int, owners: dict[str, XalIntlist], mowners: dict[str, int], iowners: dict[str, int], sowners: dict[str, Any], paths: XalStrlist):
    if (ms is None):
        return None
    else:
        m = head(head(ms))
        k = al_map_get_or(mowners, m, -1)
        q = al_map_get_or(iowners, m, -1)
        s = al_map_get_or(sowners, m, None)
        j = xal_xif_other_owner(al_map_get_or(owners, m, None), i)
        if (k >= 0):
            return ("Link error: trait method " + m + " of trait " + tail(head(ms)) + " (in " + nth(i, paths) + ") collides with the definition of macro " + m + " in " + nth(k, paths))
        elif (q >= 0):
            return ("Link error: trait method " + m + " of trait " + tail(head(ms)) + " (in " + nth(i, paths) + ") collides with imported name " + m + " in " + nth(q, paths))
        elif pairp(s):
            return ("Link error: trait method " + m + " of trait " + tail(head(ms)) + " (in " + nth(i, paths) + ") collides with " + tail(s) + " in " + nth(head(s), paths))
        elif (j >= 0):
            return ("Link error: trait method " + m + " of trait " + tail(head(ms)) + " (in " + nth(i, paths) + ") collides with the definition of " + m + " in " + nth(j, paths))
        else:
            return xal_xif_trait_collide_unit(tail(ms), i, owners, mowners, iowners, sowners, paths)

# Trait methods resolve by head name in every unit that sees the trait, so a method named like a function another
# unit defines (a struct or ADT helper, a typed or untyped public function), like a user macro of any wave in any
# unit (`mowners`), like an unqualified top-level import (`iowners`) or like a module-scope binding a module body
# calls (`sowners`) would capture calls. Rejects every such pair across the whole manifest, independent of which
# interfaces each unit pulls.
def xal_xif_trait_collide_check_with(imap: XalIdxvecmap, sums: XalVeclist, n: int, paths: XalStrlist, mowners: dict[str, int], iowners: dict[str, int], sowners: dict[str, Any]):
    owners = xal_xif_owner_map(0, n, imap, sums, {})
    return xal_xif_trait_collide_loop(0, n, imap, owners, mowners, iowners, sowners, paths)

# Wrapper for `xal-xif-trait-collide-check-with` with no unqualified import or module-scope owners.
def xal_xif_trait_collide_check(imap: XalIdxvecmap, sums: XalVeclist, n: int, paths: XalStrlist, mowners: dict[str, int]):
    return xal_xif_trait_collide_check_with(imap, sums, n, paths, mowners, {}, {})

# Walks every unit's trait records for `xal-xif-trait-collide-check-with`.
def xal_xif_trait_collide_loop(i: int, n: int, imap: XalIdxvecmap, owners: dict[str, XalIntlist], mowners: dict[str, int], iowners: dict[str, int], sowners: dict[str, Any], paths: XalStrlist):
    if (i >= n):
        return None
    else:
        e = xal_xif_trait_collide_unit(xal_xif_trait_methods_of(al_at(imap.get(i), 1), None), i, owners, mowners, iowners, sowners, paths)
        if al_truthy(e):
            return e
        else:
            return xal_xif_trait_collide_loop(al_wrap((i + 1)), n, imap, owners, mowners, iowners, sowners, paths)

# Tests whether any unit's interface declares a trait.
def xal_xif_any_trait_p(i: int, n: int, imap: XalIdxvecmap) -> bool:
    if (i >= n):
        return None
    elif (not (xal_xif_trait_methods_of(al_at(imap.get(i), 1), None) is None)):
        return True
    else:
        return xal_xif_any_trait_p(al_wrap((i + 1)), n, imap)

# Lowercase names of the top-level `defmacro` forms of parsed source forms.
def xal_macro_names_loop(forms: list[Any], acc: XalStrlist) -> XalStrlist:
    if (not pairp(forms)):
        return acc
    elif (pairp(head(forms)) and
        symbolp(head(head(forms))) and
        (not (head(head(forms)) is None)) and
        al_equal(string_downcase(str(head(head(forms)))), "defmacro") and
        pairp(tail(head(forms))) and
        symbolp(head(tail(head(forms)))) and
        (not (head(tail(head(forms))) is None))):
        return xal_macro_names_loop(tail(forms), cons(string_downcase(str(head(tail(head(forms))))), acc))
    else:
        return xal_macro_names_loop(tail(forms), acc)

# Top-level `defmacro` names of one unit source (nil when it mentions none or does not parse: its compile reports
# that), after any `#!` line; uses `xal-may-have-defmacro-p` so uppercase and `|...|`-escaped spellings are caught.
def xal_src_macro_names(src: str) -> XalStrlist:
    if (not al_truthy(xal_may_have_defmacro_p(src))):
        return None
    else:
        n = al_len(src)
        r = try_parse_lisp(al_sub(src, xal_skip_shebang(src, n), n))
        if al_eq(al_at(r, 0), sym("ok")):
            return xal_macro_names_loop(al_at(r, 1), None)
        else:
            return None

# Merges all `(name -> unit-idx)` entries from `src` into `dst`.
def xal_merge_owner_map(src: dict[str, int], dst: dict[str, int]) -> dict[str, int]:
    if al_num_eq(al_len(src), 0):
        return dst
    else:
        return xal_merge_owner_keys(map_keys(src), src, dst)

# Parses the authenticated leading `;; xao-xme-meta: ((macs...) (imps...))` line of an `.xme` file, returning
# `(macs . imps)` or `nil` when missing or malformed.
def xal_parse_xme_meta(txt: str):
    if (not al_truthy(string_eq_at(txt, 0, ";; xao-xme-meta: "))):
        return None
    else:
        nl = bytes_find_byte(txt, 17, 10)
        if (nl < 0):
            return None
        else:
            r = try_parse_lisp(al_sub(txt, 17, nl))
            if (al_eq(al_at(r, 0), sym("ok")) and pairp(al_at(r, 1)) and (tail(al_at(r, 1)) is None)):
                hdr = head(al_at(r, 1))
                if (pairp(hdr) and
                    pairp(tail(hdr)) and
                    (tail(tail(hdr)) is None) and
                    al_truthy(xal_xif_str_list_p(head(hdr))) and
                    al_truthy(xal_xif_str_list_p(head(tail(hdr))))):
                    return cons(head(hdr), head(tail(hdr)))
                else:
                    return None
            else:
                return None

# Records each `(xao-pre-item <uid> (defmacro <name> ...))` of a parsed macro prelude into `acc`.
def xal_prelude_macro_owners_loop(items: list[Any], n_units: int, acc: dict[str, int]) -> dict[str, int]:
    if (not pairp(items)):
        return acc
    else:
        it = head(items)
        if (pairp(it) and
            symbolp(head(it)) and
            (not (head(it) is None)) and
            al_equal(string_downcase(str(head(it))), "xao-pre-item") and
            pairp(tail(it)) and
            numberp(head(tail(it))) and
            (head(tail(it)) >= 0) and
            (head(tail(it)) < n_units) and
            pairp(tail(tail(it))) and
            (tail(tail(tail(it))) is None)):
            form = nth(2, it)
            if (pairp(form) and
                symbolp(head(form)) and
                (not (head(form) is None)) and
                al_equal(string_downcase(str(head(form))), "defmacro") and
                pairp(tail(form)) and
                symbolp(nth(1, form)) and
                (not (nth(1, form) is None))):
                return xal_prelude_macro_owners_loop(tail(items), n_units, map_put(acc, string_downcase(str(nth(1, form))), head(tail(it))))
            else:
                return xal_prelude_macro_owners_loop(tail(items), n_units, acc)
        else:
            return xal_prelude_macro_owners_loop(tail(items), n_units, acc)

# Adds every macro from the extracted manifest prelude `pre-txt` (wave-generated macros included) to `acc`.
def xal_prelude_macro_owners(pre_txt: str, n_units: int, acc: dict[str, int]) -> dict[str, int]:
    if al_num_eq(al_len(pre_txt), 0):
        return acc
    else:
        r = try_parse_lisp(pre_txt)
        if al_eq(al_at(r, 0), sym("ok")):
            return xal_prelude_macro_owners_loop(al_at(r, 1), n_units, acc)
        else:
            return acc

# Macro owner map of the unit sources: each top-level `defmacro` name to the index of a unit defining it. Read only
# when some unit declares a trait.
# !caps: !fs-ro
def xal_macro_owner_map(paths: XalStrlist, i: int, acc: dict[str, int]):
    if (paths is None):
        return acc
    else:
        src = read_file(head(paths))
        return xal_macro_owner_map(tail(paths), al_wrap((i + 1)), (xal_put_owner(xal_src_macro_names(src), i, acc) if stringp(src) else acc))

# Records every `(__xa_mod_meta mname exps ...)` export list from one unit's XIF1 metas into `acc`.
def xal_xif_mod_exps_of(ms: XalStrlist, acc: dict[str, XalStrlist]) -> dict[str, XalStrlist]:
    if (ms is None):
        return acc
    else:
        m = head(ms)
        r = (try_parse_lisp(m) if al_truthy(string_eq_at(m, 0, "(__xa_mod_meta")) else None)
        f = (
            head(al_at(r, 1))
            if ((not (r is None)) and al_eq(al_at(r, 0), sym("ok")) and pairp(al_at(r, 1)))
            else None
        )
        return xal_xif_mod_exps_of(tail(ms), (
            map_put(acc, string_downcase(nth(1, f)), nth(2, f))
            if (pairp(f) and
                al_num_eq(xal_list_len(f), 6) and
                stringp(nth(1, f)) and
                al_truthy(xal_xif_str_list_p(nth(2, f))))
            else acc
        ))

# Collects `module-name -> exported-names` from all units' XIF1 metas in `imap`.
def xal_imap_mod_exports(i: int, n: int, imap: XalIdxvecmap, acc: dict[str, XalStrlist]) -> dict[str, XalStrlist]:
    if (i >= n):
        return acc
    else:
        return xal_imap_mod_exports(al_wrap((i + 1)), n, imap, xal_xif_mod_exps_of(al_at(imap.get(i), 1), acc))

# Records every `(mname exps ...)` entry of `(xao-pre-mods (...))` into `acc`.
def xal_pre_mod_entries(ents: list[Any], acc: dict[str, XalStrlist]) -> dict[str, XalStrlist]:
    if (not pairp(ents)):
        return acc
    else:
        e = head(ents)
        return xal_pre_mod_entries(tail(ents), (
            map_put(acc, string_downcase(nth(0, e)), nth(1, e))
            if (pairp(e) and
                al_num_eq(xal_list_len(e), 5) and
                stringp(nth(0, e)) and
                al_truthy(xal_xif_str_list_p(nth(1, e))))
            else acc
        ))

# Adds module export lists carried in `(xao-pre-mods ...)` of a parsed macro prelude into `acc`.
def xal_prelude_mod_exports_loop(items: list[Any], acc: dict[str, XalStrlist]) -> dict[str, XalStrlist]:
    if (not pairp(items)):
        return acc
    else:
        it = head(items)
        if (pairp(it) and
            symbolp(head(it)) and
            (not (head(it) is None)) and
            al_equal(string_downcase(str(head(it))), "xao-pre-mods") and
            pairp(tail(it)) and
            (tail(tail(it)) is None) and
            pairp(head(tail(it)))):
            return xal_prelude_mod_exports_loop(tail(items), xal_pre_mod_entries(head(tail(it)), acc))
        else:
            return xal_prelude_mod_exports_loop(tail(items), acc)

# Collects module export lists from `pre-txt` (covering macro-only modules omitted from `.xme` XIFs).
def xal_prelude_mod_exports(pre_txt: str, acc: dict[str, XalStrlist]) -> dict[str, XalStrlist]:
    if al_num_eq(al_len(pre_txt), 0):
        return acc
    else:
        r = try_parse_lisp(pre_txt)
        if al_eq(al_at(r, 0), sym("ok")):
            return xal_prelude_mod_exports_loop(al_at(r, 1), acc)
        else:
            return acc

# Lowercases symbol elements of an `(import m :only (...))` list onto `acc`.
def xal_sym_names_lower(xs: list[Any], acc: XalStrlist) -> XalStrlist:
    if (not pairp(xs)):
        return acc
    elif (symbolp(head(xs)) and (not (head(xs) is None))):
        return xal_sym_names_lower(tail(xs), cons(string_downcase(str(head(xs))), acc))
    else:
        return xal_sym_names_lower(tail(xs), acc)

# Prepends all elements of `xs` onto `acc`.
def xal_str_prepend(xs: XalStrlist, acc: XalStrlist) -> XalStrlist:
    if (xs is None):
        return acc
    else:
        return xal_str_prepend(tail(xs), cons(head(xs), acc))

# Scans `(import <mod> ...)` options, returning `(has-as has-only . only-syms)`.
def xal_import_opts(opts: list[Any], has_as: bool, has_only: bool, only_syms: list[Any]):
    if (not pairp(opts)):
        return cons(has_as, cons(has_only, only_syms))
    elif (symbolp(head(opts)) and (not (head(opts) is None)) and pairp(tail(opts))):
        k = string_downcase(str(head(opts)))
        if al_equal(k, ":as"):
            return xal_import_opts(tail(tail(opts)), True, has_only, only_syms)
        elif al_equal(k, ":only"):
            return xal_import_opts(tail(tail(opts)), has_as, True, head(tail(opts)))
        else:
            return xal_import_opts(tail(opts), has_as, has_only, only_syms)
    else:
        return xal_import_opts(tail(opts), has_as, has_only, only_syms)

# `(name . "imported <mod>/<name>")` of each name the unqualified `(import ...)` clauses of a module body bind.
def xal_mod_import_names(body: list[Any], mod_exps: dict[str, XalStrlist], acc: list[Any]) -> list[Any]:
    if (not pairp(body)):
        return acc
    else:
        f = head(body)
        return xal_mod_import_names(tail(body), mod_exps, (
            (
                lambda tname:
                    (
                        lambda op:
                            (
                                lambda names:
                                    xal_imported_descs(names, tname, acc)
                            )((None if al_truthy(head(op)) else (xal_sym_names_lower(tail(tail(op)), None) if al_truthy(head(tail(op))) else al_map_get_or(mod_exps, tname, None))))
                    )(xal_import_opts(tail(tail(f)), None, None, None))
            )(string_downcase(str(head(tail(f)))))
            if (al_equal(xal_form_head(f), "import") and
                pairp(tail(f)) and
                symbolp(head(tail(f))) and
                (not (head(tail(f)) is None)))
            else acc
        ))

# Pairs each name of `names` with its `imported <mod>/<name>` description.
def xal_imported_descs(names: XalStrlist, tname: str, acc: list[Any]) -> list[Any]:
    if (names is None):
        return acc
    else:
        return xal_imported_descs(tail(names), tname, cons(cons(head(names), ("imported " + tname + "/" + head(names))), acc))

# Enforce that every module and struct/data/type name across the manifest is defined by at most one unit.
def xal_xif_dup_check(i: int, n: int, imap: XalIdxvecmap, paths: XalStrlist, seen: dict[str, Any]):
    if (i >= n):
        return xal_xu_coherence(n, imap, paths)
    else:
        r = xal_xif_dup_metas(al_at(imap.get(i), 1), i, paths, seen)
        if al_truthy(head(r)):
            return head(r)
        else:
            return xal_xif_dup_check(al_wrap((i + 1)), n, imap, paths, tail(r))

# Index XIF1 trigger tokens to the list of unit indices that provide matching struct/data metadata.
def xal_xif_index_trigs(trigs: XalStrlist, idx: int, tmap: dict[str, XalIntlist]) -> dict[str, XalIntlist]:
    if (trigs is None):
        return tmap
    else:
        return xal_xif_index_trigs(tail(trigs), idx, map_put(tmap, head(trigs), cons(idx, al_map_get_or(tmap, head(trigs), None))))

# Index XIF1 typed/unique function signatures by full name and by module prefix (supporting hierarchical modules a/b/fn).
def xal_xif_index_sigs(sigs: XalVeclist, idx: int, smap: XalVecmap, msmap: dict[str, XalStrlist]) -> list[Any]:
    if (sigs is None):
        return [smap, msmap]
    else:
        sg = head(sigs)
        nm = al_at(sg, 0)
        sl = xal_xif_last_slash(nm, 0, al_len(nm), -1)
        nms = (
            map_put(msmap, al_sub(nm, 0, sl), cons(nm, al_map_get_or(msmap, al_sub(nm, 0, sl), None)))
            if (sl > 0)
            else msmap
        )
        return xal_xif_index_sigs(tail(sigs), idx, map_put(smap, nm, [idx, al_at(sg, 1), al_at(sg, 2)]), nms)

# Build the cross-module trigger, signature, and module-prefix maps across all loaded XIF1 interfaces.
def xal_xif_index_loop(i: int, n: int, imap: XalIdxvecmap, tmap: dict[str, XalIntlist], smap: XalVecmap, msmap: dict[str, XalStrlist]) -> list[Any]:
    if (i >= n):
        return [tmap, smap, msmap]
    else:
        rec = imap.get(i)
        tm2 = xal_xif_index_trigs(al_at(rec, 0), i, tmap)
        sm = xal_xif_index_sigs(al_at(rec, 2), i, smap, msmap)
        return xal_xif_index_loop(al_wrap((i + 1)), n, imap, tm2, al_at(sm, 0), al_at(sm, 1))

# Interface context vec: 0:imap 1:trig-map 2:sig-map 3:module-prefix sig-name map 4:stdlib-override set 5:pins 6:t21-info
def xal_xif_context(imap: XalIdxvecmap, n: int, ovr: XalStrset) -> list[Any]:
    ix = xal_xif_index_loop(0, n, imap, {}, {}, {})
    return [imap, al_at(ix, 0), al_at(ix, 1), al_at(ix, 2), ovr, None, xal_t21a_build_info(imap)]

# Lowercased user top-level definition names that shadow a stdlib export (`std` = gmap0 keys), so callers in
# other units stop treating them as the read-only builtin borrows (`xif-ustd` items, U4).
def xal_stdlib_overrides(sums: XalVeclist, std: XalIntmap, acc: XalStrset) -> XalStrset:
    if (sums is None):
        return acc
    else:
        tbin = al_at(head(sums), 4)
        return xal_stdlib_overrides(tail(sums), std, xal_stdlib_overrides_bin(tbin, 0, al_len(tbin), std, acc))

# Add every name of one packed `top-ord` table (u32-length name + u32 arity) that is also a stdlib export.
def xal_stdlib_overrides_bin(tbin: str, pos: int, n: int, std: XalIntmap, acc: XalStrset) -> XalStrset:
    if (pos >= n):
        return acc
    else:
        nm, p1 = xal_read_str_at(tbin, pos)
        low = string_downcase(nm)
        return xal_stdlib_overrides_bin(tbin, al_wrap((p1 + 4)), n, std, (map_put(acc, low, True) if (low in std) else acc))

# Arity map of generated/typed names so unqualified siblings resolve as externs
def xal_xif_seed_gmap(names: XalStrlist, smap: XalVecmap, gmap: XalIntmap) -> XalIntmap:
    if (names is None):
        return gmap
    else:
        nm = head(names)
        return xal_xif_seed_gmap(tail(names), smap, (gmap if (nm in gmap) else map_put(gmap, nm, al_at(smap.get(nm), 1))))

# Collect the set of signature names defined by the current unit so it never imports its own XIF stubs.
def xal_xif_self_names(sigs: XalVeclist, acc: XalStrset) -> XalStrset:
    if (sigs is None):
        return acc
    else:
        return xal_xif_self_names(tail(sigs), map_put(acc, al_at(head(sigs), 0), True))

# Record all sibling unit indices (excluding self) triggered by a referenced symbol.
def xal_xif_add_idxs(idxs: XalIntlist, self: int, mods: XalIdxset) -> XalIdxset:
    if (idxs is None):
        return mods
    else:
        return xal_xif_add_idxs(tail(idxs), self, (mods if al_num_eq(head(idxs), self) else map_put(mods, head(idxs), True)))

# Record a referenced sibling XIF1 signature name when owned by a different unit, validating its producer's t21 marker.
def xal_xif_add_sig(nm: str, self: int, ictx: list[Any], sigs: XalStrset) -> XalStrset:
    rec = (al_at(ictx, 2)).get(nm)
    if (al_truthy(rec) and (not al_num_eq(al_at(rec, 0), self))):
        xal_t21a_chk_producer(al_at(rec, 0), ictx)
        return map_put(sigs, nm, True)
    else:
        return sigs

# Record all sibling XIF1 signature names exported by an imported module.
def xal_xif_add_sig_names(names: XalStrlist, self: int, ictx: list[Any], sigs: XalStrset) -> XalStrset:
    if (names is None):
        return sigs
    else:
        return xal_xif_add_sig_names(tail(names), self, ictx, xal_xif_add_sig(head(names), self, ictx, sigs))

# Look up unit indices triggered by `tok` (also matching the base type name when `tok` carries a `!` or `&` prefix).
def xal_xif_trig_idxs(tok: str, tmap: dict[str, XalIntlist]) -> XalIntlist:
    hit = al_map_get_or(tmap, tok, None)
    if ((hit is None) and
        (al_len(tok) > 1) and
        (al_num_eq(al_at(tok, 0), 33) or al_num_eq(al_at(tok, 0), 38))):
        return al_map_get_or(tmap, al_sub(tok, 1, al_len(tok)), None)
    else:
        return hit

# Scan a unit's external candidate tokens to find which sibling XIF1 metas and typed signatures it depends on.
def xal_xif_scan_cands(cbin: str, pos: int, n: int, self: int, ictx: list[Any], mods: XalIdxset, sigs: XalStrset) -> list[Any]:
    if (pos >= n):
        return [mods, sigs]
    else:
        tok, np = xal_read_str_at(cbin, pos)
        return xal_xif_scan_cands(cbin, np, n, self, ictx, xal_xif_add_idxs(xal_xif_trig_idxs(tok, al_at(ictx, 1)), self, mods), xal_xif_add_sig(tok, self, ictx, sigs))

# Scan locally-defined symbol tokens against the XIF1 trigger map only so sibling type/struct/data metas stay visible.
def xal_xif_scan_meta_trigs(pbin: str, pos: int, n: int, self: int, tmap: dict[str, XalIntlist], mods: XalIdxset) -> XalIdxset:
    if (pos >= n):
        return mods
    else:
        tok, np = xal_read_str_at(pbin, pos)
        return xal_xif_scan_meta_trigs(pbin, np, n, self, tmap, xal_xif_add_idxs(xal_xif_trig_idxs(tok, tmap), self, mods))

# Scan a unit's imported module names to include their 'mod:<m>' metadata triggers and exported XIF1 signatures.
def xal_xif_scan_imports(ibin: str, pos: int, n: int, self: int, ictx: list[Any], mods: XalIdxset, sigs: XalStrset) -> list[Any]:
    if (pos >= n):
        return [mods, sigs]
    else:
        m, np = xal_read_str_at(ibin, pos)
        return xal_xif_scan_imports(ibin, np, n, self, ictx, xal_xif_add_idxs(al_map_get_or(al_at(ictx, 1), ("mod:" + m), None), self, mods), xal_xif_add_sig_names(al_map_get_or(al_at(ictx, 3), m, None), self, ictx, sigs))

# Format all referenced sibling units' metadata S-expressions into (xif-meta ...) entries, validating each producer.
def xal_xif_meta_items(idxs: XalIntlist, ictx: list[Any], acc: XalStrlist) -> XalStrlist:
    if (idxs is None):
        return acc
    else:
        xal_t21a_chk_producer(head(idxs), ictx)
        return xal_xif_meta_items(tail(idxs), ictx, xal_xif_meta_items_one(al_at((al_at(ictx, 0)).get(head(idxs)), 1), acc))

# Wrap each public raw metadata S-expression from one sibling unit in an '(xif-meta ...)' form, skipping linker-only private __xa_data_base
# reservations and the Wave-T14 __xa_tgen_retry marker.
def xal_xif_meta_items_one(metas: XalStrlist, acc: XalStrlist) -> XalStrlist:
    if (metas is None):
        return acc
    elif (al_truthy(string_eq_at(head(metas), 0, "(__xa_data_base")) or
        al_truthy(string_eq_at(head(metas), 0, "(__xa_tgen_retry"))):
        return xal_xif_meta_items_one(tail(metas), acc)
    else:
        return xal_xif_meta_items_one(tail(metas), cons(("(xif-meta " + head(metas) + ")\n"), acc))

# Format sorted referenced sibling signatures into '(xif-sig "<name>" <arity> <stub>)' entries with escaped string literals.
def xal_xif_sig_items(names: XalStrlist, smap: XalVecmap, acc: XalStrlist) -> XalStrlist:
    if (names is None):
        return acc
    else:
        r = smap.get(head(names))
        return xal_xif_sig_items(tail(names), smap, cons(
            bytes_concat(["(xif-sig ", format_sexp(head(names)), " ", str(al_at(r, 1)), " ", al_at(r, 2), ")\n"]),
            acc
        ))

# Pair each fixnum unit index with a dummy value so xal-sort-by-car-fx can sort indices.
def xal_xif_pairs(xs: XalIntlist, acc: list[XalIntpair]) -> list[XalIntpair]:
    if (xs is None):
        return acc
    else:
        return xal_xif_pairs(tail(xs), cons(cons(head(xs), 0), acc))

# Extract the sorted fixnum unit indices back out of dummy-paired tuples.
def xal_xif_cars[A, B](xs: list[tuple[A, B]], acc: list[A]) -> list[A]:
    if (xs is None):
        return reverse(acc)
    else:
        return xal_xif_cars(tail(xs), cons(head(head(xs)), acc))

# Sort a list of unit indices ascending for deterministic XIF1 metadata ordering and cache keys.
def xal_xif_sort_fx(xs: XalIntlist) -> XalIntlist:
    return xal_xif_cars(xal_sort_by_car_fx(xal_xif_pairs(xs, None)), None)

# Explicit-stack walk collecting the lowercased names of every non-nil symbol in a parsed S-expression.
def xal_xif_syms_loop(stk, acc: XalStrlist) -> XalStrlist:
    if (stk is None):
        return acc
    else:
        x = head(stk)
        if pairp(x):
            return xal_xif_syms_loop(cons(head(x), cons(tail(x), tail(stk))), acc)
        elif (symbolp(x) and (not (x is None))):
            return xal_xif_syms_loop(tail(stk), cons(string_downcase(str(x)), acc))
        else:
            return xal_xif_syms_loop(tail(stk), acc)

# The same walk, also taking string atoms as names. A Wave-T9C trait or impl record spells its trait, its
# target type and its methods as strings, and they are exactly the triggers of every unit that declares or
# implements that trait, so pulling one of those records must pull all of them: a unit that sees only some
# of the program's impls would dispatch differently depending on manifest order.
def xal_xif_syms_str_loop(stk, acc: XalStrlist) -> XalStrlist:
    if (stk is None):
        return acc
    else:
        x = head(stk)
        if pairp(x):
            return xal_xif_syms_str_loop(cons(head(x), cons(tail(x), tail(stk))), acc)
        elif (symbolp(x) and (not (x is None))):
            return xal_xif_syms_str_loop(tail(stk), cons(string_downcase(str(x)), acc))
        elif (stringp(x) and (al_len(x) > 0)):
            return xal_xif_syms_str_loop(tail(stk), cons(string_downcase(x), acc))
        else:
            return xal_xif_syms_str_loop(tail(stk), acc)

# Trigger tokens of one pulled metadata or stub text: symbols everywhere, and the string-spelled names of a
# Wave-T9C trait or impl record as well.
def xal_xif_meta_trig_syms(txt: str) -> XalStrlist:
    r = try_parse_lisp(txt)
    if (not al_eq(al_at(r, 0), sym("ok"))):
        return None
    elif (al_truthy(string_eq_at(txt, 0, "(__xa_trait_meta")) or
        al_truthy(string_eq_at(txt, 0, "(__xa_impl_meta"))):
        return xal_xif_syms_str_loop([al_at(r, 1)], None)
    else:
        return xal_xif_syms_loop([al_at(r, 1)], None)

# Seed the transitive meta closure with the stub text of every pulled sibling signature and the metas of
# every sibling unit a direct trigger already pulled.
def xal_xif_closure_seed(snames: XalStrlist, smap: XalVecmap, idxs: XalIntlist, imap: XalIdxvecmap, acc: XalStrlist) -> XalStrlist:
    if (not (snames is None)):
        return xal_xif_closure_seed(tail(snames), smap, idxs, imap, cons(al_at(smap.get(head(snames)), 2), acc))
    elif (not (idxs is None)):
        return xal_xif_closure_seed(None, smap, tail(idxs), imap, append(al_at(imap.get(head(idxs)), 1), acc))
    else:
        return acc

# Pull each not-yet-pulled sibling unit (never self) providing a trigger, queueing its metas; returns (mods . texts).
def xal_xif_closure_idxs(idxs: XalIntlist, self: int, imap: XalIdxvecmap, mods: XalIdxset, texts: XalStrlist):
    if (idxs is None):
        return cons(mods, texts)
    elif (al_num_eq(head(idxs), self) or (head(idxs) in mods)):
        return xal_xif_closure_idxs(tail(idxs), self, imap, mods, texts)
    else:
        return xal_xif_closure_idxs(tail(idxs), self, imap, map_put(mods, head(idxs), True), append(al_at(imap.get(head(idxs)), 1), texts))

# Resolve every symbol token against the trigger map, pulling the units that define them; returns (mods . texts).
def xal_xif_closure_add(toks: XalStrlist, self: int, ictx: list[Any], mods: XalIdxset, texts: XalStrlist):
    if (toks is None):
        return cons(mods, texts)
    else:
        r = xal_xif_closure_idxs(xal_xif_trig_idxs(head(toks), al_at(ictx, 1)), self, al_at(ictx, 0), mods, texts)
        return xal_xif_closure_add(tail(toks), self, ictx, head(r), tail(r))

# Worklist closure: a type alias, struct, or data name mentioned by a pulled stub or meta pulls its defining
# unit's metas too, so a `!T` alias defined in a third unit still expands in the caller's stubs (U7).
def xal_xif_meta_closure(texts: XalStrlist, self: int, ictx: list[Any], mods: XalIdxset) -> XalIdxset:
    if (texts is None):
        return mods
    else:
        r = xal_xif_closure_add(xal_xif_meta_trig_syms(head(texts)), self, ictx, mods, tail(texts))
        return xal_xif_meta_closure(tail(r), self, ictx, head(r))

# Collect the caller's external references that some user unit defines over a stdlib export (U4).
def xal_xif_ustd_scan(cbin: str, pos: int, n: int, ovr: XalStrset, acc: XalStrset) -> XalStrset:
    if (pos >= n):
        return acc
    else:
        tok, np = xal_read_str_at(cbin, pos)
        return xal_xif_ustd_scan(cbin, np, n, ovr, (map_put(acc, tok, True) if (string_downcase(tok) in ovr) else acc))

# Format `(xif-ustd "<name>")` items: the named stdlib function is a sibling unit's user definition.
def xal_xif_ustd_items(names: XalStrlist, acc: XalStrlist) -> XalStrlist:
    if (names is None):
        return acc
    else:
        return xal_xif_ustd_items(tail(names), cons(bytes_concat(["(xif-ustd ", format_sexp(head(names)), ")\n"]), acc))

# Metadata texts of a set of pulled sibling units, in index order.
def xal_xif_mods_metas(idxs: XalIntlist, imap: XalIdxvecmap, acc: XalStrlist) -> XalStrlist:
    if (idxs is None):
        return acc
    else:
        return xal_xif_mods_metas(tail(idxs), imap, append(al_at(imap.get(head(idxs)), 1), acc))

# Add the mangled impl-helper names of one `__xa_impl_meta` text that some sibling unit actually defines.
def xal_xif_impl_names_of(m: str, smap: XalVecmap, acc: XalStrset) -> XalStrset:
    r = try_parse_lisp(m)
    if (not al_eq(al_at(r, 0), sym("ok"))):
        return acc
    else:
        fs = al_at(r, 1)
        f = (head(fs) if pairp(fs) else None)
        if (pairp(f) and (xal_list_len(f) >= 4)):
            return xal_xif_impl_names_loop(nth(3, f), smap, acc)
        else:
            return acc

# Collect each `("<method>" "<mangled>")` pair's mangled name that the manifest's signature map knows.
def xal_xif_impl_names_loop(ps: Any, smap: XalVecmap, acc: XalStrset) -> XalStrset:
    if (not pairp(ps)):
        return acc
    else:
        p = head(ps)
        nm = (nth(1, p) if (pairp(p) and pairp(tail(p)) and stringp(nth(1, p))) else None)
        return xal_xif_impl_names_loop(tail(ps), smap, (map_put(acc, nm, True) if (al_truthy(nm) and (nm in smap)) else acc))

# Fold every `__xa_impl_meta` of the pulled sibling units into the set of mangled impl-helper names.
def xal_xif_impl_names(metas: XalStrlist, smap: XalVecmap, acc: XalStrset) -> XalStrset:
    if (metas is None):
        return acc
    else:
        return xal_xif_impl_names(tail(metas), smap, (
            xal_xif_impl_names_of(head(metas), smap, acc)
            if al_truthy(string_eq_at(head(metas), 0, "(__xa_impl_meta"))
            else acc
        ))

# Encode a sorted name list the way a unit's candidate-reference binary does (u32 length, then bytes).
def xal_xif_names_bin(names: XalStrlist, acc: XalStrlist) -> str:
    if (names is None):
        return bytes_concat(reverse(acc))
    else:
        return xal_xif_names_bin(tail(names), cons((bytes_u32(al_len(head(names))) + head(names)), acc))

# Sibling units whose metas module `self` pulls (direct triggers from external and locally-pruned tokens, imports, and
# the transitive meta closure), the sorted sibling signature names it references, the mangled Wave-T9C impl-helper
# names those units publish plus every name a pulled Wave-T14 template mentions or a pulled refinement mark calls
# (Wave-T18D), and the externs its link lists declare: `(vec mods snames extra-ref-bin link-map)`. A unit that calls a trait method never spells an impl
# helper, because Pass B rewrites the call to one only after the linker has fixed the unit's externs and stubs, so
# those names are added here or the direct dispatch would reach an undeclared symbol.
def xal_xif_mods_for(self: int, cbin: str, pbin: str, ibin: str, ictx: list[Any]) -> list[Any]:
    r1 = xal_xif_scan_cands(cbin, 0, al_len(cbin), self, ictx, {}, {})
    m1 = (
        al_at(r1, 0)
        if al_num_eq(al_len(pbin), 0)
        else xal_xif_scan_meta_trigs(pbin, 0, al_len(pbin), self, al_at(ictx, 1), al_at(r1, 0))
    )
    r2 = (
        [m1, al_at(r1, 1)]
        if al_num_eq(al_len(ibin), 0)
        else xal_xif_scan_imports(ibin, 0, al_len(ibin), self, ictx, m1, al_at(r1, 1))
    )
    snames = xal_sort_str_list(map_keys(al_at(r2, 1)))
    seed = xal_xif_closure_seed(snames, al_at(ictx, 2), map_keys(al_at(r2, 0)), al_at(ictx, 0), None)
    tg = xal_tgen_extend(
        self,
        ictx,
        xal_xif_meta_closure(seed, self, ictx, al_at(r2, 0)),
        al_at(r2, 1),
        {},
        0,
        xal_tgen_bin_names(pbin, 0, al_len(pbin), {})
    )
    mods = al_at(tg, 0)
    mk = xal_xif_mark_sig_names(xal_xif_mods_metas(xal_xif_sort_fx(map_keys(mods)), al_at(ictx, 0), None), al_at(ictx, 2), {})
    snames2 = xal_sort_str_list(map_keys(xal_xif_union_keys(map_keys(mk), al_at(tg, 1))))
    impls = xal_sort_str_list(map_keys(xal_xif_impl_names(xal_xif_mods_metas(xal_xif_sort_fx(map_keys(mods)), al_at(ictx, 0), None), al_at(ictx, 2), {})))
    xnames = xal_sort_str_list(map_keys(xal_xif_union_keys(impls, xal_xif_union_keys(map_keys(mk), al_at(tg, 2)))))
    return [
        mods,
        (snames2 if (impls is None) else xal_sort_str_list(append(impls, snames2))),
        ("" if (xnames is None) else xal_xif_names_bin(xnames, None)),
        xal_tgen_link_map(al_at(tg, 3), {})
    ]

# Adds to `acc` every sibling signature name (a key of `smap`) that the slot-5 refinement predicate of a pulled
# `__xa_type_meta` calls, so a unit importing a refined alias whose predicate calls a helper of the declaring
# unit also receives that helper's stub.
def xal_xif_mark_sig_names(metas: XalStrlist, smap: XalVecmap, acc: XalStrset) -> XalStrset:
    if (metas is None):
        return acc
    else:
        return xal_xif_mark_sig_names(tail(metas), smap, (
            (
                lambda r:
                    (
                        xal_xif_mark_syms([nth(5, head(al_at(r, 1)))], smap, acc, 0)
                        if (al_eq(al_at(r, 0), sym("ok")) and
                            pairp(al_at(r, 1)) and
                            pairp(head(al_at(r, 1))) and
                            al_num_eq(xal_list_len(head(al_at(r, 1))), 6) and
                            pairp(nth(5, head(al_at(r, 1)))))
                        else acc
                    )
            )(try_parse_lisp(head(metas)))
            if al_truthy(string_eq_at(head(metas), 0, "(__xa_type_meta"))
            else acc
        ))

# Worklist worker of `xal-xif-mark-sig-names` over one mark's nodes (bounded by the mark node budget).
# local
def xal_xif_mark_syms(stk: list[Any], smap: XalVecmap, acc: XalStrset, n: int) -> XalStrset:
    if ((stk is None) or (n > 4096)):
        return acc
    elif pairp(head(stk)):
        return xal_xif_mark_syms(cons(head(head(stk)), cons(tail(head(stk)), tail(stk))), smap, acc, al_wrap((n + 1)))
    elif (symbolp(head(stk)) and (not (head(stk) is None)) and (str(head(stk)) in smap)):
        return xal_xif_mark_syms(tail(stk), smap, map_put(acc, str(head(stk)), True), al_wrap((n + 1)))
    else:
        return xal_xif_mark_syms(tail(stk), smap, acc, al_wrap((n + 1)))

# A name set holding a list's names and a set's keys.
def xal_xif_union_keys(xs: XalStrlist, set_2: XalStrset) -> XalStrset:
    if (xs is None):
        return set_2
    else:
        return xal_xif_union_keys(tail(xs), map_put(set_2, head(xs), True))

# Only the `(xif-meta ...)` items module `self`'s compile receives grouped by producer (or "" when none), the input of interface phase 2.
def xal_xif_meta_text_for(self: int, cbin: str, pbin: str, ibin: str, ictx: list[Any]) -> str:
    return xal_t21a_meta_text_for(al_at(xal_xif_mods_for(self, cbin, pbin, ibin, ictx), 0), ictx)

# Phase-2 sibling items for module `self`. While some unit's isolated interface still names a sibling newtype without
# the t21 marker only its own phase-2 re-derivation adds (`xal-t21a-any-pending-p`), those producers' groups are
# marked as this build's own (`xal-t21a-relax-pending`), so mutually dependent units refine in the same round; the
# strict producer check still runs on the final interfaces every object compile reads (fail closed).
def xal_xif_meta_text_refine(self: int, cbin: str, pbin: str, ibin: str, ictx: list[Any]) -> str:
    return xal_xif_meta_text_for(self, cbin, pbin, ibin, (xal_t21a_relax_pending(ictx) if al_truthy(xal_t21a_any_pending_p(ictx)) else ictx))

# Interface item text for module `self` (or "" when it references no sibling interface names)
def xal_xif_text_for(self: int, cbin: str, pbin: str, ibin: str, ictx: list[Any]) -> str:
    return xal_xif_text_of(xal_xif_mods_for(self, cbin, pbin, ibin, ictx), cbin, ictx)

# Interface item text grouped by producer with `(xif-unit ...)` boundaries, from an already computed `xal-xif-mods-for` result.
def xal_xif_text_of(ms: list[Any], cbin: str, ictx: list[Any]) -> str:
    mods = al_at(ms, 0)
    snames = al_at(ms, 1)
    ustd = xal_xif_ustd_scan(cbin, 0, al_len(cbin), al_at(ictx, 4), {})
    if (al_num_eq(xal_list_len(map_keys(mods)), 0) and
        (snames is None) and
        al_num_eq(xal_list_len(map_keys(ustd)), 0)):
        return ""
    else:
        return xal_t21a_text_of(mods, snames, ustd, ictx)

# Drop extern entries shadowed by a unit's own XIF1-declared generated or typed definitions.
def xal_xif_drop_self[V](exts: list[tuple[str, V]], self_names: XalStrset, acc: list[tuple[str, V]]) -> list[tuple[str, V]]:
    if (exts is None):
        return reverse(acc)
    else:
        return xal_xif_drop_self(tail(exts), self_names, (acc if (head(head(exts)) in self_names) else cons(head(exts), acc)))

# Combine per-unit structural declaration hashes into one manifest-wide hash for cache coherence.
def xal_collect_global_decls_h16(sums: XalVeclist, has_any: bool, acc: XalStrlist) -> str:
    if (sums is None):
        if al_truthy(has_any):
            return xal_hash16_multi(reverse(acc))
        else:
            return ""
    else:
        dbin = al_at(head(sums), 7)
        return xal_collect_global_decls_h16(tail(sums), (has_any if al_truthy(has_any) else al_bool((al_len(dbin) > 0))), cons(dbin, acc))

