// [Alien pure view (rust) | 254 fns, 0 structs | 48 effectful]
// effects: sys-exec=5, spawn=3
fn cons<A, B, A0: Into<A>, B0: Into<B>>(a: A0, b: B0) -> (A, B) { (a.into(), b.into()) }
fn concat(a: impl AsRef<str>, b: impl AsRef<str>) -> String { format!("{}{}", a.as_ref(), b.as_ref()) }
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_map_fold(fn, init, m): unordered entry fold; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
pub trait AlienTruthy { fn is_alien_truthy(&self) -> bool; } // nil is the only false value
impl AlienTruthy for bool { fn is_alien_truthy(&self) -> bool { *self } }
impl<T> AlienTruthy for Option<T> { fn is_alien_truthy(&self) -> bool { self.is_some() } } // nil is spelled None
impl<T> AlienTruthy for Vec<T> { fn is_alien_truthy(&self) -> bool { true } } // an empty vec is true in Alien
impl<T> AlienTruthy for [T] { fn is_alien_truthy(&self) -> bool { true } }
impl<T: AlienTruthy + ?Sized> AlienTruthy for &T { fn is_alien_truthy(&self) -> bool { (**self).is_alien_truthy() } }
macro_rules! alien_truthy_always { ($($t:ty),+) => { $(impl AlienTruthy for $t { fn is_alien_truthy(&self) -> bool { true } })+ }; }
alien_truthy_always!(i8, i16, i32, i64, i128, isize, u8, u16, u32, u64, u128, usize, f32, f64, char, str, String);
fn al_truthy<T: AlienTruthy + ?Sized>(x: &T) -> bool { x.is_alien_truthy() }
fn al_or<T: AlienTruthy>(a: T, b: impl FnOnce() -> T) -> T { if a.is_alien_truthy() { a } else { b() } } // first non-nil operand
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Send one initial job to each spawned actor worker and return remaining queued jobs plus active count.
// !caps: !actors
pub fn xal_dispatch_init<A>(pids: Vec<Pid>, jobs: Vec<A>, pending: i64) -> Val {
    if (pids.is_none() || jobs.is_none()) {
        (jobs, pending)
    } else {
        send(head(pids), head(jobs));
        xal_dispatch_init(tail(pids), tail(jobs), al_wrap((pending + 1)))
    }
}

/// 8a. Parallel Source Content Hashing (keeps 3.5MB+ source strings OFF main thread GC heap!)
/// Read a source file under xa-try, returning nil on I/O error.
// !caps: (!fs-ro !try)
pub fn xal_read_input(path: String) -> Val {
    let result = xa_try(
        (|| {
            read_file(path)
        })
    );
    if al_eq(al_at(result, 0), sym("ok")) {
        al_at(result, 1)
    } else {
        None
    }
}

/// Stat and read a non-directory file without !try for worker actor contexts.
// !caps: !fs-ro
pub fn xal_read_input_notry(path: String) -> Val {
    let st = sys_stat(path);
    if (st.is_none() || al_truthy(&(nth(3, st)))) {
        None
    } else {
        read_file(path)
    }
}

/// Stat, read, and SHA-256 hash a worker's assigned batch of source files off the main heap.
// !caps: (!fs-ro !try)
pub fn xal_hash_batch_loop(items: Vec<XalIntstrpair>, acc: XalVeclist) -> Vec<Val> {
    if items.is_none() {
        vec![sym("ok"), reverse(acc)]
    } else {
        let it = head(items);
        let idx = head(it);
        let p = tail(it);
        let st = xal_stat_quiet(p);
        if st.is_none() {
            vec![sym("err"), concat("Source file not found or inaccessible: ", p)]
        } else {
            let sz = head(st);
            let mt = head(tail(st));
            let src = xal_read_input(p);
            if src.is_none() {
                vec![sym("err"), concat("Cannot read source file: ", p)]
            } else {
                xal_hash_batch_loop(tail(items), cons(vec![idx, p, sz, mt, xal_hash16(src)], acc))
            }
        }
    }
}

/// Actor worker entrypoint that hashes a batch of source files and replies to the coordinator.
// !caps: (!fs-ro !actors !try)
pub fn xal_hash_worker_fn(parent: Pid, batch: Vec<XalIntstrpair>) -> Val {
    send(parent, xal_hash_batch_loop(batch, None))
}

/// Prepend an item into bucket bi of a round-robin worker batch vector.
pub fn xal_bucket_add<A>(bvec: Vec<Vec<A>>, bi: i64, item: A) -> Vec<Vec<A>> {
    map_put(bvec, bi, cons(item, al_at(bvec, bi)))
}

/// Partition manifest paths round-robin across nw worker buckets for parallel content hashing.
pub fn xal_split_batches_loop(paths: XalStrlist, idx: i64, nw: i64, bvec: Vec<Vec<XalIntstrpair>>) -> Vec<Val> {
    let result = if paths.is_none() {
        bvec
    } else {
        {
            let bi = al_mod(idx, nw);
            xal_split_batches_loop(tail(paths), al_wrap((idx + 1)), nw, xal_bucket_add(bvec, bi, cons(idx, head(paths))))
        }
    };
    debug_assert!(al_truthy(&(vec![xal_intstrpair])));
    result
}

/// Allocate a vector of n nil slots to hold worker job buckets.
pub fn xal_make_nil_vec_loop(n: i64, acc: Vec<Vec<XalIntstrpair>>) -> Vec<Val> {
    let result = if (n <= 0) {
        apply(vec, acc)
    } else {
        xal_make_nil_vec_loop(al_wrap((n - 1)), cons(None, acc))
    };
    debug_assert!(al_truthy(&(vec![xal_intstrpair])));
    result
}

/// Spawn one content-hashing actor per populated bucket.
// !caps: (!fs-ro !actors !try)
pub fn xal_spawn_hash_batches(bvec: Vec<Vec<XalIntstrpair>>, i: i64, nw: i64, parent: Pid) -> Val {
    if (i >= nw) {
        None
    } else {
        spawn(xal_hash_worker_fn, vec![parent, reverse(al_at(bvec, i))]);
        xal_spawn_hash_batches(bvec, al_wrap((i + 1)), nw, parent)
    }
}

/// Merge a worker's returned (idx, path, size, mtime, hash16) records into the index map.
pub fn xal_insert_hash_batch(ents: XalVeclist, hmap: XalIdxvecmap) -> XalIdxvecmap {
    if ents.is_none() {
        hmap
    } else {
        let e = head(ents);
        xal_insert_hash_batch(tail(ents), map_put(hmap, al_at(e, 0), e))
    }
}

/// Collect results from all spawned hashing workers, preserving the first I/O error if any.
// !caps: !actors
pub fn xal_recv_hash_batches(rem: i64, hmap: XalIdxvecmap, first_err: Val) -> Val {
    if (rem <= 0) {
        (hmap, first_err)
    } else {
        let res = {
            let __xar_msg = recv(); // recv-match
            if (is_vec(__xar_msg) && __xar_msg.len() == 2 && (__xar_msg[0] == sym("err"))) {
                let msg = __xar_msg[1];
                cons(None, msg)
            } else if (is_vec(__xar_msg) && __xar_msg.len() == 2 && (__xar_msg[0] == sym("ok"))) {
                let items = __xar_msg[1];
                cons(true, items)
            } else {
                None
            }
        };
        if al_truthy(&(head(res))) {
            xal_recv_hash_batches(al_wrap((rem - 1)), xal_insert_hash_batch(tail(res), hmap), first_err)
        } else {
            xal_recv_hash_batches(al_wrap((rem - 1)), hmap, (if al_truthy(&(first_err)) { first_err } else { tail(res) }))
        }
    }
}

/// Reconstruct the manifest-ordered fstats list from the index-keyed hash result map.
pub fn xal_collect_ordered_fstats(hmap: XalIdxvecmap, i: i64, n: i64, acc: XalVeclist) -> XalVeclist {
    if (i >= n) {
        reverse(acc)
    } else {
        xal_collect_ordered_fstats(hmap, al_wrap((i + 1)), n, cons(hmap.get(i), acc))
    }
}

/// Stat, read, and SHA-256 hash manifest source files sequentially, retaining in-memory sources up to 4 MiB total.
// !caps: (!fs-ro !try)
pub fn xal_hash_seq_fstats_srcs(paths: XalStrlist, idx: i64, acc: XalVeclist, src_map: Val, tot_sz: i64) -> Val {
    if paths.is_none() {
        (reverse(acc), src_map, None)
    } else {
        let p = head(paths);
        let st = xal_stat_quiet(p);
        if st.is_none() {
            (None, None, concat("Source file not found or inaccessible: ", p))
        } else {
            let sz = head(st);
            let mt = head(tail(st));
            let src = xal_read_input(p);
            if src.is_none() {
                (None, None, concat("Cannot read source file: ", p))
            } else {
                let ntot = al_wrap((tot_sz + src.len()));
                let nsmap = (if ((!src_map.is_none()) && (ntot <= 4194304)) { map_put(src_map, idx, src) } else { None });
                xal_hash_seq_fstats_srcs(tail(paths), al_wrap((idx + 1)), cons(vec![idx, p, sz, mt, xal_hash16(src)], acc), nsmap, ntot)
            }
        }
    }
}

/// Estimate source work without reading bytes; an inconclusive stat keeps the existing parallel path.
// local
// !caps: (!fs-ro !try)
fn xal_source_work_at_least_p(paths: XalStrlist, remaining: i64) -> bool {
    if paths.is_none() {
        None
    } else {
        let st = xal_stat_quiet(head(paths));
        if (st.is_none() || (head(st) >= remaining)) {
            true
        } else {
            xal_source_work_at_least_p(tail(paths), al_wrap((remaining - head(st))))
        }
    }
}

/// Keep low-volume sources in RAM to avoid reading and hashing them again after a plan miss.
// !caps: (!fs-ro !actors !try)
pub fn xal_hash_all_sources_with_srcs(paths: XalStrlist, workers: i64) -> Val {
    let n = xal_list_len(paths);
    if ((workers <= 1) ||
        (n < 16) ||
        ((n <= 64) && (!(al_truthy(&(xal_source_work_at_least_p(paths, 1048576))))))) {
        xal_hash_seq_fstats_srcs(paths, 0, None, HashMap::new(), 0)
    } else {
        let nw = xal_min2(workers, n);
        let bvec = xal_split_batches_loop(paths, 0, nw, xal_make_nil_vec_loop(nw, None));
        xal_spawn_hash_batches(bvec, 0, nw, self_());
        let (hmap, err) = xal_recv_hash_batches(nw, HashMap::new(), None);
        if al_truthy(&(err)) {
            (None, None, err)
        } else {
            (xal_collect_ordered_fstats(hmap, 0, n, None), None, None)
        }
    }
}

/// 8a2. Parallel Signature Scanning (workers read their own file path, zero main-heap src garbage!)
/// Re-read a source file under xa-try and verify its SHA-256 still matches the pre-hashed expected digest (TOCTOU guard).
// !caps: (!fs-ro !try)
pub fn xal_read_matching_source(path: String, expected: String) -> Val {
    let source = xal_read_input(path);
    if (al_truthy(&(source)) && (xal_hash16(source) == expected)) {
        source
    } else {
        None
    }
}

/// Re-read a source file without !try and verify its SHA-256 matches the expected digest (TOCTOU guard).
// !caps: !fs-ro
pub fn xal_read_matching_source_notry(path: String, expected: String) -> Val {
    let source = xal_read_input_notry(path);
    if (al_truthy(&(source)) && (xal_hash16(source) == expected)) {
        source
    } else {
        None
    }
}

/// Verify a job's source file has not changed (or reuse pre-verified src-map entry) and run the signature scanner.
// !caps: (!fs-ro !try)
pub fn xal_scan_matching_source_with(job: Val, src_map: Val) -> Val {
    let cached = (if al_truthy(&(src_map)) { src_map.get(al_at(job, 0)) } else { None });
    let source = if al_truthy(&(cached)) {
        cached
    } else {
        xal_read_matching_source(al_at(job, 1), al_at(job, 4))
    };
    if source.is_none() {
        None
    } else {
        xal_scan_summary(source, al_at(job, 2), al_at(job, 3), al_at(job, 4))
    }
}

/// Verify a job's source file has not changed and run the signature scanner to build its XSG8 summary.
// !caps: (!fs-ro !try)
pub fn xal_scan_matching_source(job: Vec<Val>) -> Val {
    xal_scan_matching_source_with(job, None)
}

/// Actor worker loop receiving signature-scan jobs and replying with scanned summaries until nil shutdown.
// !caps: (!fs-ro !actors !try)
pub fn xal_scan_worker_loop(parent: Pid) -> Val {
    let cont = {
        let __xar_msg = recv(); // recv-match
        match __xar_msg {
            None => {
                None
            }
            job => {
                send(parent, vec![sym("ok"), self_(), al_at(job, 0), xal_scan_matching_source(job)]);
                true
            }
        }
    };
    if al_truthy(&(cont)) {
        xal_scan_worker_loop(parent)
    } else {
        None
    }
}

/// Coordinator loop feeding signature-scan misses to workers and collecting indexed scan results.
// !caps: !actors
pub fn xal_scan_pool_loop(rem_jobs: XalVeclist, pending: i64, res_map: HashMap<i64, Val>) -> HashMap<i64, Val> {
    if (pending <= 0) {
        res_map
    } else {
        let msg = {
            let __xar_msg = recv(); // recv-match
            if (is_vec(__xar_msg) && __xar_msg.len() == 4 && (__xar_msg[0] == sym("ok"))) {
                let wpid = __xar_msg[1];
                let idx = __xar_msg[2];
                let sum_2 = __xar_msg[3];
                vec![wpid, idx, sum_2]
            } else {
                None
            }
        };
        let wpid = al_at(msg, 0);
        let idx = al_at(msg, 1);
        let sum_2 = al_at(msg, 2);
        let nmap = map_put(res_map, idx, sum_2);
        if rem_jobs.is_none() {
            send(wpid, None);
            xal_scan_pool_loop(None, al_wrap((pending - 1)), nmap)
        } else {
            send(wpid, head(rem_jobs));
            xal_scan_pool_loop(tail(rem_jobs), pending, nmap)
        }
    }
}

/// Scan signature-cache misses sequentially, reusing in-memory src-map entries when available.
// !caps: (!fs-ro !try)
pub fn xal_run_scan_seq_with(misses: XalVeclist, src_map: Val, acc: HashMap<i64, Val>) -> HashMap<i64, Val> {
    if misses.is_none() {
        acc
    } else {
        let job = head(misses);
        let sum_2 = xal_scan_matching_source_with(job, src_map);
        xal_run_scan_seq_with(tail(misses), src_map, map_put(acc, al_at(job, 0), sum_2))
    }
}

/// Spawn n actor workers for parallel Lisp signature scanning.
// !caps: (!fs-ro !actors !try)
pub fn xal_spawn_scan_workers(parent: Pid, n: i64, acc: Vec<Pid>) -> Vec<Pid> {
    if (n <= 0) {
        acc
    } else {
        xal_spawn_scan_workers(parent, al_wrap((n - 1)), cons(spawn(xal_scan_worker_loop, vec![parent]), acc))
    }
}

/// Scan all signature-cache misses sequentially (when src-map is available or small) or via an LPT-sorted actor pool.
// !caps: (!fs-ro !actors !try)
pub fn xal_run_scan_misses_with(misses: XalVeclist, workers: i64, src_map: Val) -> HashMap<i64, Val> {
    if misses.is_none() {
        HashMap::new()
    } else if ((!src_map.is_none()) || (workers <= 1) || tail(misses).is_none()) {
        xal_run_scan_seq_with(misses, src_map, HashMap::new())
    } else {
        let sorted = xal_sort_vdesc(misses, 2);
        let nw = xal_min2(workers, xal_list_len(sorted));
        let pids = xal_spawn_scan_workers(self_(), nw, None);
        let (rem, pend) = xal_dispatch_init(pids, sorted, 0);
        xal_scan_pool_loop(rem, pend, HashMap::new())
    }
}

/// 8b. Parallel XAO Compilation (sys-exec -> parse XAO1 -> encode XAO7 -> atomic write)
/// Return the last maxn bytes of compiler stdout/stderr for concise error diagnostics.
pub fn xal_tail_str(s: String, maxn: i64) -> String {
    let n = s.len();
    if (n <= maxn) {
        s
    } else {
        (&s[al_wrap((n - maxn))..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    }
}

/// Map an XAO1 text compiler entrypoint name to its direct binary XAO7 counterpart.
pub fn xal_xao6_entry_name(fn_: String) -> Val {
    if (fn_ == "xa-compile-xao-a64") {
        "xa-compile-xao7-a64"
    } else if (fn_ == "xa-compile-xao-air-x64") {
        "xa-compile-xao7-air-x64"
    } else if (fn_ == "xa-compile-xao-a64-xme") {
        "xa-compile-xao7-a64-xme"
    } else if (fn_ == "xa-compile-xao-air-x64-xme") {
        "xa-compile-xao7-air-x64-xme"
    } else if (fn_ == "xa-compile-stdlib-xao-a64") {
        "xa-compile-stdlib-xao7-a64"
    } else if (fn_ == "xa-compile-stdlib-xao-air-x64") {
        "xa-compile-stdlib-xao7-air-x64"
    } else if (fn_ == "xa-compile-rt-xao-a64") {
        "xa-compile-rt-xao7-a64"
    } else if (fn_ == "xa-compile-rt-xao-air-x64") {
        "xa-compile-rt-xao7-air-x64"
    } else if (fn_ == "xa-compile-rt-acr-xao-air-x64") {
        "xa-compile-rt-acr-xao7-air-x64"
    } else {
        None
    }
}

/// Return whether a compiler argv token consumes the following argument as its value.
// local
fn xal_xao6_val_flag_p(a: String) -> bool {
    (
        (a == "--arg") ||
        (
            (a == "--args") ||
            (
                (a == "--int-arg") ||
                (
                    (a == "--file-arg") ||
                    (
                        (a == "--file-arg2") ||
                        (
                            (a == "--aln-file-arg") ||
                            (
                                (a == "--aln-manifest") ||
                                (
                                    (a == "--out") ||
                                    (
                                        (a == "--out-elf") ||
                                        (
                                            (a == "--out-elf-hex") ||
                                            (
                                                (a == "--out-elf-raw") ||
                                                (
                                                    (a == "--jit-aln") ||
                                                    ((a == "--gc-size") || ((a == "--gc-thresh") || ((a == "-s") || (a == "--bench"))))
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
}

/// Scan compiler argv tokens after argv[0] for `--call <fn>` and rewrite `<fn>` to its direct XAO7 entrypoint.
// local
fn xal_xao6_cmd_loop(args: XalStrlist, rev_pfx: XalStrlist) -> XalStrlist {
    if args.is_none() {
        None
    } else {
        let a = head(args);
        let rest = tail(args);
        if (a == "--") {
            None
        } else if ((a == "--call") && pairp(rest)) {
            let x6 = xal_xao6_entry_name(head(rest));
            if al_truthy(&(x6)) {
                append(reverse(rev_pfx), cons("--call", cons(x6, tail(rest))))
            } else {
                None
            }
        } else if (al_truthy(&(xal_xao6_val_flag_p(a))) && pairp(rest)) {
            xal_xao6_cmd_loop(tail(rest), cons(head(rest), cons(a, rev_pfx)))
        } else {
            xal_xao6_cmd_loop(rest, cons(a, rev_pfx))
        }
    }
}

/// Rewrite a compiler argv list to try the direct binary XAO7 entrypoint when available.
pub fn xal_xao6_cmd(cmd: XalStrlist) -> XalStrlist {
    if pairp(cmd).is_none() {
        None
    } else {
        let tail_2 = xal_xao6_cmd_loop(tail(cmd), None);
        if al_truthy(&(tail_2)) {
            cons(head(cmd), tail_2)
        } else {
            None
        }
    }
}

/// Detect an 'Unknown exported/--call function' error indicating an older compiler lacking direct XAO7 entrypoints.
pub fn xal_xao6_missing_err_p(out_s: String, err_s: String) -> bool {
    (
        (string_find(err_s, "Unknown exported function", 0) >= 0) ||
        (
            (string_find(out_s, "Unknown exported function", 0) >= 0) ||
            (
                (string_find(err_s, "Unknown --call function", 0) >= 0) ||
                (string_find(out_s, "Unknown --call function", 0) >= 0)
            )
        )
    )
}

/// Execute the compiler to emit an object file, preferring direct XAO7 with automatic fallback to XAO1.
/// `dd` lists the compiler flags passed after `--` (`--verify-ir`, `--fp-contract=fast`).
// !caps: (!io !fs !exec)
pub fn xal_compile_one_xao_exec(cmd: XalStrlist, tmp_xao1: String, dd: XalStrlist) -> Val {
    let tail_2 = append(vec!["--raw", "--out", tmp_xao1], (if dd.is_none() { None } else { cons("--", dd) }));
    let x6_cmd = xal_xao6_cmd(cmd);
    if x6_cmd.is_none() {
        sys_exec(append(cmd, tail_2), "")
    } else {
        let r6 = sys_exec(append(x6_cmd, tail_2), "");
        let rc6 = head(r6);
        if (rc6 == 0) {
            r6
        } else if al_truthy(&(xal_xao6_missing_err_p(head(tail(r6)), nth(2, r6)))) {
            sys_unlink(tmp_xao1);
            sys_exec(append(cmd, tail_2), "")
        } else {
            r6
        }
    }
}

/// Invoke the compiler into a temp file, convert XAO1 to XAO7 if needed, and atomically write an HMAC-signed .xao2.
// !caps: (!io !fs !exec)
pub fn xal_compile_one_xao_nt(cmd: XalStrlist, out_xao2: String, label: String, cache_dir: String, tag: String, key: String, ts: String) -> Val {
    xal_compile_one_xao_mode(cmd, out_xao2, label, cache_dir, tag, key, ts, None)
}

/// Compile and authenticate a cache object under the job's explicit compiler flags `dd` (passed after `--`).
// local
// !caps: (!io !fs !exec)
fn xal_compile_one_xao_mode(cmd: XalStrlist, out_xao2: String, label: String, cache_dir: String, tag: String, key: String, ts: String, dd: XalStrlist) -> Val {
    let tmp_xao1 = xal_path_join(cache_dir, concat(".tmp_x1_", tag, "_", ts, ".xao"));
    let res = xal_compile_one_xao_exec(cmd, tmp_xao1, dd);
    let rc = head(res);
    let out_s = head(tail(res));
    let err_s = nth(2, res);
    if (!(rc == 0)) {
        sys_unlink(tmp_xao1);
        bytes_concat(
            vec![
                "Compiler failed for ",
                label,
                " (rc=",
                rc.to_string(),
                "):\nstdout: ",
                xal_tail_str(out_s, 800),
                "\nstderr: ",
                xal_tail_str(err_s, 800)
            ]
        )
    } else {
        let st = sys_stat(tmp_xao1);
        if (st.is_none() || (head(st) <= 0)) {
            sys_unlink(tmp_xao1);
            concat("Compiler produced empty .xao for ", label)
        } else {
            let raw = read_file(tmp_xao1);
            if (((raw.len() >= 92) && al_truthy(&(string_eq_at(raw, 0, "XAO7")))) ||
                al_truthy(&(xal_t18c_xao8_p(raw)))) {
                xal_decode_xao2(raw);
                if (al_truthy(&(sys_rename(tmp_xao1, out_xao2))) &&
                    al_truthy(&(xal_atomic_write_ts(
                        hmac_sha256(key, xal_mac_msg(out_xao2, raw)),
                        xal_mac_path(out_xao2),
                        384,
                        concat(tag, "m"),
                        ts
                    )))) {
                    None
                } else {
                    sys_unlink(tmp_xao1);
                    concat("Failed writing XAO2 for ", label)
                }
            } else {
                sys_unlink(tmp_xao1);
                let (obj, perr) = xal_parse_xao1(raw);
                if al_truthy(&(perr)) {
                    concat("Failed parsing XAO1 for ", label, ": ", perr)
                } else {
                    let x2 = xal_encode_xao2(obj);
                    if al_truthy(&(xal_atomic_write_auth_ts(key, x2, out_xao2, 420, tag, ts))) {
                        None
                    } else {
                        concat("Failed writing XAO2 for ", label)
                    }
                }
            }
        }
    }
}

/// Compile job vec (7 slots): #(kind arg1 arg2 arg3 arg4 out-xao2 sort-size)
/// Execute an 'iface' job: TOCTOU-verify source, run xa-xao-iface (or, when slot 3 carries phase-2 sibling
/// `(xif-meta ...)` items, xa-xao-iface-with), and atomically write an HMAC-signed .xif file.
// !caps: (!io !fs !exec)
pub fn xal_exec_iface_job_nt(job: Vec<Val>, ts: String) -> Val {
    let comp = al_at(job, 1);
    let src_path = al_at(job, 2);
    let items = al_at(job, 3);
    let meta = al_at(job, 4);
    let out = al_at(job, 5);
    let cdir = al_at(meta, 0);
    let idx = al_at(meta, 1);
    let orig_path = al_vec_get_or(meta, 3, src_path);
    let source = xal_read_matching_source_notry(src_path, al_at(meta, 2));
    let suffix = concat("i", idx.to_string(), "_", ts, ".aln");
    let src_tmp = xal_path_join(cdir, concat(".tmp_isrc_", suffix));
    let itm_tmp = xal_path_join(cdir, concat(".tmp_iitm_", suffix));
    let out_tmp = xal_path_join(cdir, concat(".tmp_xif_", suffix));
    if source.is_none() {
        concat("Source changed during XAO build: ", orig_path)
    } else {
        bytes_write_file(source, src_tmp, 420);
        if al_truthy(&(items)) {
            bytes_write_file(items, itm_tmp, 420);
        }
        let argv = if al_truthy(&(items)) {
            vec![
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
        } else {
            vec![
                comp,
                "--call",
                xal_xme_call_fn("xa-xao-iface", src_path),
                "--aln-file-arg",
                src_tmp,
                "--raw",
                "--out",
                out_tmp
            ]
        };
        let res = sys_exec(argv, "");
        let rc = head(res);
        sys_unlink(src_tmp);
        if al_truthy(&(items)) {
            sys_unlink(itm_tmp);
        }
        if (!(rc == 0)) {
            sys_unlink(out_tmp);
            bytes_concat(
                vec![
                    "Compiler failed for ",
                    orig_path,
                    " (interface, rc=",
                    rc.to_string(),
                    "):\nstdout: ",
                    xal_tail_str(head(tail(res)), 800),
                    "\nstderr: ",
                    xal_tail_str(nth(2, res), 800)
                ]
            )
        } else {
            let st = sys_stat(out_tmp);
            if (st.is_none() || (head(st) <= 0)) {
                sys_unlink(out_tmp);
                concat("Compiler produced empty interface for ", orig_path)
            } else {
                let txt = read_file(out_tmp);
                sys_unlink(out_tmp);
                let (_rec, perr) = xal_xif_parse(txt);
                if al_truthy(&(perr)) {
                    concat("Compiler produced malformed interface for ", orig_path, ": ", perr)
                } else if al_truthy(&(xal_atomic_write_auth_ts(al_at(job, 7), txt, out, 420, concat("xif", idx.to_string()), ts))) {
                    None
                } else {
                    concat("Failed writing interface for ", orig_path)
                }
            }
        }
    }
}

/// Execute an 'mexp' job: verify source and HMAC-authenticated macro prelude, run xa-xao-expand-unit, and cache .xme.
// !caps: (!io !fs !exec)
pub fn xal_exec_mexp_job_nt(job: Vec<Val>, ts: String) -> Val {
    let comp = al_at(job, 1);
    let src_path = al_at(job, 2);
    let pre_path = al_at(job, 3);
    let meta = al_at(job, 4);
    let out = al_at(job, 5);
    let secret = al_at(job, 7);
    let cdir = al_at(meta, 0);
    let idx = al_at(meta, 1);
    let src_h16 = al_at(meta, 2);
    let src_sha = al_at(meta, 3);
    let pre_sha = al_at(meta, 4);
    let comp_key = al_at(meta, 5);
    let source = xal_read_matching_source_notry(src_path, src_h16);
    let pre_src = xal_read_authentic_notry(secret, pre_path);
    let suffix = concat("m", idx.to_string(), "_", ts, ".aln");
    let src_tmp = xal_path_join(cdir, concat(".tmp_msrc_", suffix));
    let pre_tmp = xal_path_join(cdir, concat(".tmp_mpre_", suffix));
    let out_tmp = xal_path_join(cdir, concat(".tmp_xme_", suffix));
    if (source.is_none() || (!(xal_sha256_hex(source) == src_sha))) {
        concat("Source changed during XAO build: ", src_path)
    } else if (pre_src.is_none() || (!(xal_sha256_multi_hex(vec![comp_key, "xmac2", pre_src]) == pre_sha))) {
        concat("Macro prelude authentication failed: ", pre_path)
    } else {
        bytes_write_file(source, src_tmp, 420);
        bytes_write_file(pre_src, pre_tmp, 420);
        let res = sys_exec(
            vec![
                comp,
                "--call",
                "xa-xao-expand-unit-xme",
                "--aln-file-arg",
                src_tmp,
                "--aln-file-arg",
                pre_tmp,
                "--arg",
                idx.to_string(),
                "--raw",
                "--out",
                out_tmp
            ],
            ""
        );
        let rc = head(res);
        sys_unlink(src_tmp);
        sys_unlink(pre_tmp);
        if (!(rc == 0)) {
            sys_unlink(out_tmp);
            bytes_concat(
                vec![
                    "Compiler failed for ",
                    src_path,
                    " (macro expansion, rc=",
                    rc.to_string(),
                    "):\nstdout: ",
                    xal_tail_str(head(tail(res)), 800),
                    "\nstderr: ",
                    xal_tail_str(nth(2, res), 800)
                ]
            )
        } else {
            let st = sys_stat(out_tmp);
            if (st.is_none() || (head(st) < 0)) {
                sys_unlink(out_tmp);
                concat("Compiler produced no macro expansion output for ", src_path)
            } else {
                let txt = (if (head(st) == 0) { "" } else { read_file(out_tmp) });
                sys_unlink(out_tmp);
                if (xal_parse_xme_meta(txt).is_none() || (!(al_eq(al_at(try_parse_lisp(txt), 0), sym("ok"))))) {
                    concat("Compiler produced malformed macro expansion for ", src_path)
                } else if al_truthy(&(xal_atomic_write_auth_ts(secret, txt, out, 420, concat("xme", idx.to_string()), ts))) {
                    None
                } else {
                    concat("Failed writing macro expansion for ", src_path)
                }
            }
        }
    }
}

/// Encode verification and float contraction in the compiler build mode used by both cache keys and worker jobs; the
/// `+fp-contract=fast` suffix mirrors the compiler's xa-xao-fp-contract-key and is absent for the default (off).
pub fn xal_compiler_build_mode(tc_mode: String, verify_ir: bool, fpc: String) -> String {
    let m = (if al_truthy(&(verify_ir)) { concat(tc_mode, "+verify-ir") } else { tc_mode });
    if (fpc == "fast") {
        concat(m, "+fp-contract=fast")
    } else {
        m
    }
}

/// Append `+a64-lse` or `+no-a64-lse` onto a compiler build mode when an AArch64 LSE override is active.
pub fn xal_compiler_build_mode_lse(mode: String, lse: String) -> String {
    if (lse == "on") {
        concat(mode, "+a64-lse")
    } else if (lse == "off") {
        concat(mode, "+no-a64-lse")
    } else {
        mode
    }
}

/// Append `+a64-dotprod` or `+no-a64-dotprod` onto a compiler build mode when an AArch64 dotprod override is active.
pub fn xal_compiler_build_mode_dp(mode: String, dp: String) -> String {
    if (dp == "on") {
        concat(mode, "+a64-dotprod")
    } else if (dp == "off") {
        concat(mode, "+no-a64-dotprod")
    } else {
        mode
    }
}

/// Detect the verification suffix in an internally constructed compiler build mode.
pub fn xal_verify_ir_mode_p(mode: String) -> bool {
    (string_find(mode, "+verify-ir", 0) >= 0)
}

/// Recover the typecheck mode (the text before the first `+` suffix) from an internally constructed build mode.
// local
fn xal_build_tc_mode(mode: String) -> String {
    let i = string_find(mode, "+", 0);
    if (i < 0) {
        mode
    } else {
        (&mode[0..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    }
}

/// Compiler flags after `--` that a user-unit or stdlib job of build mode `mode` forwards (`--verify-ir`, `--fp-contract=fast`, `-O2`, `--acr`/`--acr-coop`).
// local
fn xal_build_dd_flags(mode: String) -> XalStrlist {
    xal_build_dd_flags_ext(mode)
}

/// Execute a base (_runtime/_stdlib) or user-unit XAO compilation job with TOCTOU-checked temp inputs.
// !caps: (!io !fs !exec)
pub fn xal_exec_compile_job_xao_nt(job: Vec<Val>, ts: String) -> Val {
    let kind = al_at(job, 0);
    let comp = al_at(job, 1);
    let out_xao2 = al_at(job, 5);
    if al_eq(kind, sym("base")) {
        let call_fn = al_at(job, 2);
        let label = al_at(job, 3);
        let cdir = al_at(job, 4);
        let bmode = al_vec_get_or(job, 8, None);
        let dd = (if stringp(bmode) { xal_build_dd_flags_ext(bmode) } else { (if al_truthy(&(bmode)) { vec!["--verify-ir"] } else { None }) });
        xal_compile_one_xao_mode(vec![comp, "--call", call_fn], out_xao2, label, cdir, label, al_at(job, 7), ts, dd)
    } else {
        let src_path = al_at(job, 2);
        let obj_id = al_at(job, 3);
        let meta = al_at(job, 4);
        let stem = al_at(meta, 0);
        let ext_b = al_at(meta, 1);
        let cdir = al_at(meta, 2);
        let idx = al_at(meta, 3);
        let orig_path = al_vec_get_or(meta, 5, src_path);
        let mode_tag = al_vec_get_or(meta, 6, None);
        let mode = al_vec_get_or(meta, 7, "");
        let tc_mode = xal_build_tc_mode(mode);
        let call_fn = xal_xme_call_fn(
            (if (al_eq(mode_tag, true) || (mode_tag == "aarch64-linux")) { "xa-compile-xao-a64" } else { "xa-compile-xao-air-x64" }),
            src_path
        );
        let source = xal_read_matching_source_notry(src_path, al_at(meta, 4));
        let tag = concat("u", idx.to_string());
        let suffix = concat(tag, "_", ts, "_", obj_id, stem, ".aln");
        let ext_tmp = xal_path_join(cdir, concat(".tmp_ext_", suffix));
        let src_tmp = xal_path_join(cdir, concat(".tmp_source_", suffix));
        let tc_argv = (if (tc_mode == "strict") { vec![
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
        ] } else { (if (tc_mode == "notc") { vec![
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
        ] } else { vec![comp, "--call", call_fn, "--aln-file-arg", src_tmp, "--arg", obj_id, "--aln-file-arg", ext_tmp] }) });
        if source.is_none() {
            concat("Source changed during XAO build: ", orig_path)
        } else {
            bytes_write_file(ext_b, ext_tmp, 420);
            bytes_write_file(source, src_tmp, 420);
            let err = xal_compile_one_xao_mode(tc_argv, out_xao2, concat(stem, " (", orig_path, ")"), cdir, tag, al_at(job, 7), ts, xal_build_dd_flags(mode));
            sys_unlink(ext_tmp);
            sys_unlink(src_tmp);
            err
        }
    }
}

/// Unlink any leftover temporary data or .mac sidecar files from an aborted atomic cache write.
// !caps: !fs
pub fn xal_cleanup_atomic_tmps(out_path: String, tag: String, ts: String) -> Val {
    let dir = xal_path_dirname(out_path);
    let base = xal_path_basename(out_path);
    let mpath = xal_mac_path(out_path);
    let mdir = xal_path_dirname(mpath);
    let mbase = xal_path_basename(mpath);
    sys_unlink(xal_path_join(dir, concat(".tmp_", tag, "_", ts, "_", base)));
    sys_unlink(xal_path_join(mdir, concat(".tmp_", tag, "m_", ts, "_", mbase)));
    None
}

/// Clean up all temporary input/output/atomic files created by a failed or aborted compile/iface/mexp job.
// !caps: !fs
pub fn xal_cleanup_job_tmps(job: Vec<Val>, ts: String) -> Val {
    let kind = al_at(job, 0);
    let out = al_at(job, 5);
    if al_eq(kind, sym("iface")) {
        let meta = al_at(job, 4);
        let cdir = al_at(meta, 0);
        let idx = al_at(meta, 1);
        let suffix = concat("i", idx.to_string(), "_", ts, ".aln");
        sys_unlink(xal_path_join(cdir, concat(".tmp_isrc_", suffix)));
        sys_unlink(xal_path_join(cdir, concat(".tmp_iitm_", suffix)));
        sys_unlink(xal_path_join(cdir, concat(".tmp_xif_", suffix)));
        xal_cleanup_atomic_tmps(out, concat("xif", idx.to_string()), ts)
    } else if al_eq(kind, sym("mexp")) {
        let meta = al_at(job, 4);
        let cdir = al_at(meta, 0);
        let idx = al_at(meta, 1);
        let suffix = concat("m", idx.to_string(), "_", ts, ".aln");
        sys_unlink(xal_path_join(cdir, concat(".tmp_msrc_", suffix)));
        sys_unlink(xal_path_join(cdir, concat(".tmp_mpre_", suffix)));
        sys_unlink(xal_path_join(cdir, concat(".tmp_xme_", suffix)));
        xal_cleanup_atomic_tmps(out, concat("xme", idx.to_string()), ts)
    } else if al_eq(kind, sym("upre")) {
        xal_cleanup_upre_tmps(job, ts)
    } else if al_eq(kind, sym("base")) {
        let label = al_at(job, 3);
        let cdir = al_at(job, 4);
        sys_unlink(xal_path_join(cdir, concat(".tmp_x1_", label, "_", ts, ".xao")));
        xal_cleanup_atomic_tmps(out, label, ts)
    } else {
        let obj_id = al_at(job, 3);
        let meta = al_at(job, 4);
        let stem = al_at(meta, 0);
        let cdir = al_at(meta, 2);
        let idx = al_at(meta, 3);
        let tag = concat("u", idx.to_string());
        let suffix = concat(tag, "_", ts, "_", obj_id, stem, ".aln");
        sys_unlink(xal_path_join(cdir, concat(".tmp_ext_", suffix)));
        sys_unlink(xal_path_join(cdir, concat(".tmp_source_", suffix)));
        sys_unlink(xal_path_join(cdir, concat(".tmp_x1_", tag, "_", ts, ".xao")));
        xal_cleanup_atomic_tmps(out, tag, ts)
    }
}

/// Dispatch a tagged compile job ('iface, 'mexp, 'upre, 'base, or 'user) without !try.
// !caps: (!io !fs !exec)
pub fn xal_exec_compile_job_nt(job: Vec<Val>, ts: String) -> Val {
    if al_eq(al_at(job, 0), sym("iface")) {
        xal_exec_iface_job_nt(job, ts)
    } else if al_eq(al_at(job, 0), sym("mexp")) {
        xal_exec_mexp_job_nt(job, ts)
    } else if al_eq(al_at(job, 0), sym("upre")) {
        xal_exec_upre_job_nt(job, ts)
    } else {
        xal_exec_compile_job_xao_nt(job, ts)
    }
}

/// Run a compile job under xa-try, cleaning up all temporary files if an exception occurs.
// !caps: (!io !fs !exec !try)
pub fn xal_exec_compile_job(job: Vec<Val>) -> Val {
    let ts = sys_time_ns().to_string();
    let tr = xa_try(
        (|| {
            xal_exec_compile_job_nt(job, ts)
        })
    );
    if al_eq(al_at(tr, 0), sym("ok")) {
        al_at(tr, 1)
    } else {
        xal_cleanup_job_tmps(job, ts);
        al_at(tr, 1)
    }
}

/// Actor worker loop executing compile/iface/mexp jobs under xa-try and reporting ok/err until nil shutdown.
// !caps: (!io !fs !exec !actors !try)
pub fn xal_comp_worker_loop(parent: Pid) -> Val {
    let cont = {
        let __xar_msg = recv(); // recv-match
        match __xar_msg {
            None => {
                None
            }
            job => {
                let ts = sys_time_ns().to_string();
                let tr = xa_try(
                    (|| {
                        xal_exec_compile_job_nt(job, ts)
                    })
                );
                let err = if al_eq(al_at(tr, 0), sym("ok")) {
                    al_at(tr, 1)
                } else {
                    {
                        xal_cleanup_job_tmps(job, ts);
                        al_at(tr, 1)
                    }
                };
                if al_truthy(&(err)) {
                    send(parent, vec![sym("err"), self_(), err]);
                } else {
                    send(parent, vec![sym("ok"), self_(), None]);
                }
                true
            }
        }
    };
    if al_truthy(&(cont)) {
        xal_comp_worker_loop(parent)
    } else {
        None
    }
}

/// Coordinator loop feeding compile jobs to workers and stopping dispatch on the first error while draining in-flight jobs.
// !caps: !actors
pub fn xal_comp_pool_loop(rem_jobs: XalVeclist, pending: i64, first_err: Val) -> Val {
    if (pending <= 0) {
        first_err
    } else {
        let msg = {
            let __xar_msg = recv(); // recv-match
            if (is_vec(__xar_msg) && __xar_msg.len() == 3 && (__xar_msg[0] == sym("err"))) {
                let wpid = __xar_msg[1];
                let err = __xar_msg[2];
                cons(wpid, err)
            } else if (is_vec(__xar_msg) && __xar_msg.len() == 3 && (__xar_msg[0] == sym("ok"))) {
                let wpid = __xar_msg[1];
                let _ok = __xar_msg[2];
                cons(wpid, None)
            } else {
                None
            }
        };
        let wpid = head(msg);
        let nerr = (if (al_truthy(&(tail(msg))) && first_err.is_none()) { tail(msg) } else { first_err });
        if (rem_jobs.is_none() || al_truthy(&(nerr))) {
            send(wpid, None);
            xal_comp_pool_loop(rem_jobs, al_wrap((pending - 1)), nerr)
        } else {
            send(wpid, head(rem_jobs));
            xal_comp_pool_loop(tail(rem_jobs), pending, nerr)
        }
    }
}

/// Execute compile jobs sequentially, stopping on the first error.
// !caps: (!io !fs !exec !try)
pub fn xal_run_compile_seq(jobs: XalVeclist) -> Val {
    if jobs.is_none() {
        None
    } else {
        let err = xal_exec_compile_job(head(jobs));
        if al_truthy(&(err)) {
            err
        } else {
            xal_run_compile_seq(tail(jobs))
        }
    }
}

/// Spawn n actor workers for parallel XAO/interface/macro-expansion compilation.
// !caps: (!io !fs !exec !actors !try)
pub fn xal_spawn_comp_workers(parent: Pid, n: i64, acc: Vec<Pid>) -> Vec<Pid> {
    if (n <= 0) {
        acc
    } else {
        xal_spawn_comp_workers(parent, al_wrap((n - 1)), cons(spawn(xal_comp_worker_loop, vec![parent]), acc))
    }
}

/// Run compile jobs sequentially or across an LPT-sorted multicore actor pool.
// !caps: (!io !fs !exec !actors !try)
pub fn xal_run_compile_jobs(jobs: XalVeclist, workers: i64) -> Val {
    if jobs.is_none() {
        None
    } else if ((workers <= 1) || tail(jobs).is_none()) {
        xal_run_compile_seq(jobs)
    } else {
        let sorted = xal_sort_vdesc(jobs, 6);
        let nw = xal_min2(workers, xal_list_len(sorted));
        let pids = xal_spawn_comp_workers(self_(), nw, None);
        let (rem, pend) = xal_dispatch_init(pids, sorted, 0);
        xal_comp_pool_loop(rem, pend, None)
    }
}

/// 8c. Fast Zero-Copy Direct XAO2 Loading (O(1) per file, zero actor msg copy overhead!)
/// Decode cached objects in manifest order, reusing authenticated bytes from a plan-hit list or an incremental path->bytes map.
// !caps: (!fs-ro !try)
pub fn xal_load_xao2_seq_map(key: String, paths: XalStrlist, verified_raws: XalStrlist, raws_map: Val, acc: XalVeclist) -> Val {
    if paths.is_none() {
        (reverse(acc), None)
    } else {
        let p = head(paths);
        let raw = (if al_truthy(&(verified_raws)) { head(verified_raws) } else { (if al_truthy(&(raws_map)) { raws_map.get(p) } else { None }) });
        let (obj, err) = (if al_truthy(&(raw)) { xal_decode_xao2_safe(raw) } else { xal_load_xao2_file(key, p) });
        if al_truthy(&(err)) {
            (None, err)
        } else {
            xal_load_xao2_seq_map(key, tail(paths), (if al_truthy(&(verified_raws)) { tail(verified_raws) } else { None }), raws_map, cons(obj, acc))
        }
    }
}

/// Manifest-level content-verified plan key: hashes comp-key + every (path, src-hash16)
/// Return the default x86-64 binary plan cache filename (_plan_v2.bin).
pub fn xal_plan_file_name() -> String {
    "_plan_v2.bin"
}

/// Return the default x86-64 binary signature cache filename (_sigs_v8.bin).
pub fn xal_sig_file_name() -> String {
    "_sigs_v8.bin"
}

/// Return the target-qualified binary plan cache filename so x86-64 and AArch64 caches stay isolated.
pub fn xal_plan_file_name_for(target: Val) -> String {
    if (target.is_none() || (target == "x86_64-linux")) {
        "_plan_v2.bin"
    } else {
        concat("_plan_v2_", target, ".bin")
    }
}

/// Return the target-qualified binary signature cache filename for the active target architecture.
pub fn xal_sig_file_name_for(target: Val) -> String {
    if (target.is_none() || (target == "x86_64-linux")) {
        "_sigs_v8.bin"
    } else {
        concat("_sigs_v8_", target, ".bin")
    }
}

/// Single source of truth for the .xao2 cache format version; bump whenever cached object metadata changes
/// meaning (CAP_CHECKED bit 9 !ffi and bit 16 did), so every pre-existing cached object and plan misses instead of being reused.
pub fn xal_cache_format_ver() -> String {
    "private-xao-v9"
}

/// Derive the compiler coherence key by SHA-256 hashing the format tag, target, and SHA-256 of compiler binary bytes (zero 16 MiB copy).
pub fn xal_compiler_cache_key(target: String, comp_bytes: String) -> String {
    xal_hash16_multi(vec![xal_cache_format_ver(), target, sha256(comp_bytes)])
}

/// Derive the compiler coherence key with optional typecheck mode isolation (`""`, `"strict"`, `"notc"`).
pub fn xal_compiler_cache_key_tc(target: String, tc_mode: String, comp_bytes: String) -> String {
    if (tc_mode.is_none() || (tc_mode == "")) {
        xal_compiler_cache_key(target, comp_bytes)
    } else {
        xal_hash16_multi(vec![xal_cache_format_ver(), target, concat("tc:", tc_mode), sha256(comp_bytes)])
    }
}

/// Accumulate (path, src-hash16) pairs from fstats into a multi-part manifest content hash.
pub fn xal_manifest_key_loop(fstats: XalVeclist, acc: XalStrlist) -> String {
    if fstats.is_none() {
        xal_hash16_multi(reverse(acc))
    } else {
        let fs = head(fstats);
        xal_manifest_key_loop(tail(fstats), cons(al_at(fs, 4), cons(al_at(fs, 1), acc)))
    }
}

/// Compute the XPL2 manifest-level cache key over the scanner version, compiler key, and every source path and content hash.
pub fn xal_manifest_key(comp_key: String, fstats: XalVeclist) -> String {
    xal_manifest_key_loop(fstats, vec!["xpl2", xal_sig_scanner_ver(), comp_key])
}

/// Binary Plan Cache (_plan_v2.bin, magic "XPL2")
/// Pack a list of strings as u32-length-prefixed binary records for the XPL2 plan file.
pub fn xal_pack_str_list(xs: XalStrlist, acc: XalStrlist) -> String {
    if xs.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let s = head(xs);
        xal_pack_str_list(tail(xs), cons(s, cons(bytes_u32(s.len()), acc)))
    }
}

/// Atomically write and HMAC-sign the XPL2 manifest plan cache (_plan_v2*.bin).
// !caps: (!io !fs)
pub fn xal_save_plan(key: String, plan_path: String, mkey: String, include_stdlib: bool, all_x2_paths: XalStrlist) -> bool {
    let hdr = vec![
        bytes_u32(xal_list_len(all_x2_paths)),
        bytes_u32((if al_truthy(&(include_stdlib)) { 1 } else { 0 })),
        mkey,
        "XPL2"
    ];
    let blob = xal_pack_str_list(all_x2_paths, hdr);
    xal_atomic_write_auth(key, blob, plan_path, 420, "plan")
}

/// Check whether a decoded cache path string contains an embedded NUL byte.
pub fn xal_has_nul_p(s: String, i: i64, n: i64) -> bool {
    if (i >= n) {
        None
    } else if (al_at(s, i) == 0) {
        true
    } else {
        xal_has_nul_p(s, al_wrap((i + 1)), n)
    }
}

/// Compare a segment by length and bytes so validation never copies the path.
// local
fn xal_bad_plan_segment_p(s: String, start: i64, end: i64) -> bool {
    let width = al_wrap((end - start));
    (
        (width == 0) ||
        (
            (width <= 2) &&
            ((al_at(s, start) == 46) && ((width == 1) || (al_at(s, al_wrap((start + 1))) == 46)))
        )
    )
}

/// Reject empty, '.', or '..' path segments by jumping from separator to separator.
// local
fn xal_bad_rel_segs_p(s: String, n: i64, start: i64) -> bool {
    let slash = bytes_find_byte(s, start, 47);
    if (slash < 0) {
        xal_bad_plan_segment_p(s, start, n)
    } else {
        al_or(
            xal_bad_plan_segment_p(s, start, slash),
            || xal_bad_rel_segs_p(s, n, al_wrap((slash + 1)))
        )
    }
}

/// Validate plan paths without building a prefix or copying the basename out of the packed path.
// local
fn xal_valid_plan_path_p(p: String, cache_dir: String) -> bool {
    let pn = p.len();
    let cn = cache_dir.len();
    if ((pn == 0) || (bytes_find_byte(p, 0, 0) >= 0)) {
        None
    } else if ((cn == 0) || (cache_dir == ".")) {
        (!(al_truthy(&(xal_bad_rel_segs_p(p, pn, 0)))))
    } else {
        let start = (if (al_at(cache_dir, al_wrap((cn - 1))) == 47) { cn } else { al_wrap((cn + 1)) });
        if (start < pn) {
            if al_truthy(&(string_eq_at(p, 0, cache_dir))) {
                (
                    (al_at(p, al_wrap((start - 1))) == 47) &&
                    ((bytes_find_byte(p, start, 47) < 0) && (!(al_truthy(&(xal_bad_plan_segment_p(p, start, pn))))))
                )
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Decode and validate each object path, rejecting plans copied outside their original cache directory.
/// Stat only while estimating parallel work; the authenticated reader handles absence on either path.
// local
// !caps: (!fs-ro !try)
fn xal_dec_plan_paths(buf: String, pos: i64, n: i64, rem: i64, cache_dir: String, acc: XalStrlist, bytes_left: i64) -> Val {
    if (rem <= 0) {
        if (pos == n) {
            (reverse(acc), true, (bytes_left == 0))
        } else {
            (None, None, None)
        }
    } else if (pos >= n) {
        (None, None, None)
    } else {
        let (p, np) = xal_read_str_at(buf, pos);
        if (!(al_truthy(&(xal_valid_plan_path_p(p, cache_dir))))) {
            (None, None, None)
        } else if (bytes_left == 0) {
            xal_dec_plan_paths(buf, np, n, al_wrap((rem - 1)), cache_dir, cons(p, acc), 0)
        } else {
            let st = xal_stat_quiet(p);
            if st.is_none() {
                (None, None, None)
            } else {
                let size = head(st);
                let left = (if (size >= bytes_left) { 0 } else { al_wrap((bytes_left - size)) });
                xal_dec_plan_paths(buf, np, n, al_wrap((rem - 1)), cache_dir, cons(p, acc), left)
            }
        }
    }
}

/// Validate an authenticated _plan_v2.bin header and decode its object paths: (values ok inc-std paths parallel-work).
/// A manifest-key mismatch or rejected path is a quiet miss (ok nil); a malformed header or count raises an error.
// local
// !caps: (!fs-ro !try)
fn xal_plan_paths(buf: String, mkey: String, cache_dir: String, workers: i64) -> Val {
    if (buf.len() < 76) {
        panic!("{}", "Truncated _plan_v2.bin header");
    } else if (!(al_truthy(&(string_eq_at(buf, 0, "XPL2"))))) {
        panic!("{}", "Invalid _plan_v2.bin header");
    } else if (!(al_truthy(&(string_eq_at(buf, 4, mkey))))) {
        (None, None, None, None)
    } else {
        let inc_std = (!(xal_read_u32_at(buf, 68) == 0));
        let cnt = xal_read_u32_at(buf, 72);
        if ((cnt < 0) || (cnt > 1000000)) {
            panic!("{}", "Invalid _plan_v2.bin entry count");
        } else {
            let (paths, ok, parallel_work) = xal_dec_plan_paths(buf, 76, buf.len(), cnt, cache_dir, None, (if ((workers > 1) && (cnt >= 16)) { 4194304 } else { 0 }));
            (ok, inc_std, paths, parallel_work)
        }
    }
}

/// Authenticate _plan_v2.bin, match its manifest key, and verify every referenced .xao2 artifact passes HMAC verification in parallel.
// !caps: (!fs-ro !actors !try)
pub fn xal_try_load_plan_par(key: Val, plan_path: Val, mkey: Val, cache_dir: Val, workers: Val) -> Val {
    let buf = xal_read_authentic(key, plan_path);
    if buf.is_none() {
        (None, None, None, None)
    } else {
        let (ok, inc_std, paths, parallel_work) = xal_plan_paths(buf, mkey, cache_dir, workers);
        if (!al_truthy(&(ok))) {
            (None, None, None, None)
        } else {
            let (raws, authentic) = xal_read_plan_objects_par(key, paths, workers, parallel_work);
            if al_truthy(&(authentic)) {
                (true, inc_std, paths, raws)
            } else {
                (None, None, None, None)
            }
        }
    }
}

/// Authenticate _plan_v2.bin, match its manifest key, and verify every referenced .xao2 artifact passes HMAC verification.
// !caps: (!fs-ro !try)
pub fn xal_try_load_plan(key: String, plan_path: String, mkey: String, cache_dir: String) -> Val {
    let buf = xal_read_authentic(key, plan_path);
    if buf.is_none() {
        (None, None, None, None)
    } else {
        let (ok, inc_std, paths, _parallel_work) = xal_plan_paths(buf, mkey, cache_dir, 1);
        if (!al_truthy(&(ok))) {
            (None, None, None, None)
        } else {
            let (raws, authentic) = xal_read_plan_objects(key, paths, None);
            if al_truthy(&(authentic)) {
                (true, inc_std, paths, raws)
            } else {
                (None, None, None, None)
            }
        }
    }
}

/// Stage 1 helper: check precomputed (idx, read-path, sz, mt, h16) against sig cache keyed by orig-path
pub fn xal_prep_sources(orig_paths: XalStrlist, fstats: XalVeclist, sig_cache: XalVecmap, hashes_rev: XalStrlist, sizes_rev: XalIntlist, hits_map: XalIdxvecmap, misses_rev: XalVeclist) -> Vec<Val> {
    if fstats.is_none() {
        vec![reverse(hashes_rev), reverse(sizes_rev), hits_map, reverse(misses_rev)]
    } else {
        let orig_p = head(orig_paths);
        let fs = head(fstats);
        let idx = al_at(fs, 0);
        let read_p = al_at(fs, 1);
        let sz = al_at(fs, 2);
        let mt = al_at(fs, 3);
        let h16 = al_at(fs, 4);
        let sig_h16 = xal_sig_entry_hash(h16);
        let ent = sig_cache.get(orig_p);
        if (al_truthy(&(ent)) &&
            (al_at(ent, 0) == sz) &&
            (al_at(ent, 1) == mt) &&
            (al_at(ent, 2) == sig_h16)) {
            xal_prep_sources(tail(orig_paths), tail(fstats), sig_cache, cons(h16, hashes_rev), cons(sz, sizes_rev), map_put(hits_map, idx, ent), misses_rev)
        } else {
            xal_prep_sources(tail(orig_paths), tail(fstats), sig_cache, cons(h16, hashes_rev), cons(sz, sizes_rev), hits_map, cons(vec![idx, read_p, sz, mt, h16, orig_p], misses_rev))
        }
    }
}

/// Split manifest sources into signature-cache hits and scan misses using size, mtime, and SHA-256 hash16.
pub fn xal_prep_all_sources(orig_paths: XalStrlist, fstats: XalVeclist, sig_cache: XalVecmap) -> Val {
    let r = xal_prep_sources(orig_paths, fstats, sig_cache, None, None, HashMap::new(), None);
    (al_at(r, 0), al_at(r, 1), al_at(r, 2), al_at(r, 3))
}

/// Combine signature-cache hits and newly scanned summaries in manifest order, updating the sig cache and stdlib flag.
pub fn xal_merge_summaries(paths: XalStrlist, idx: i64, hit_map: XalIdxvecmap, miss_map: HashMap<i64, Val>, sig_cache: XalVecmap, sums_rev: XalVeclist, has_std: bool) -> Vec<Val> {
    if paths.is_none() {
        vec![reverse(sums_rev), sig_cache, has_std]
    } else {
        let p = head(paths);
        let h = hit_map.get(idx);
        let sum_2 = (if al_truthy(&(h)) { h } else { miss_map.get(idx) });
        let ncache = (if al_truthy(&(h)) { sig_cache } else { map_put(sig_cache, p, sum_2) });
        let nhstd = (if al_truthy(&(has_std)) { has_std } else { al_at(sum_2, 3) });
        xal_merge_summaries(tail(paths), al_wrap((idx + 1)), hit_map, miss_map, ncache, cons(sum_2, sums_rev), nhstd)
    }
}

/// Merge all unit signature summaries and detect whether any user file defines xa-std-parse-lisp.
pub fn xal_merge_all_summaries(paths: XalStrlist, hit_map: XalIdxvecmap, miss_map: HashMap<i64, Val>, sig_cache: XalVecmap) -> Val {
    let r = xal_merge_summaries(paths, 0, hit_map, miss_map, sig_cache, None, None);
    (al_at(r, 0), al_at(r, 1), al_at(r, 2))
}

/// Return the first source path whose parallel signature scan failed (e.g., source modified mid-build), or nil.
pub fn xal_first_missing_scan(jobs: XalVeclist, scans: HashMap<i64, Val>) -> Val {
    if jobs.is_none() {
        None
    } else {
        let job = head(jobs);
        if al_truthy(&(scans.get(al_at(job, 0)))) {
            xal_first_missing_scan(tail(jobs), scans)
        } else {
            al_vec_get_or(job, 5, al_at(job, 1))
        }
    }
}

/// Advance past one packed EXPORT closure or cstring field (either local u32 offset or length-prefixed symbol).
pub fn xal_skip_exp_field(ebin: String, pos: i64) -> i64 {
    let off = xal_read_u32_at(ebin, pos);
    if (off == 4294967295) {
        let slen = xal_read_u32_at(ebin, al_wrap((pos + 4)));
        xal_check_range(ebin, al_wrap((pos + 8)), slen, "export field");
        al_wrap((pos + al_wrap((8 + slen))))
    } else {
        al_wrap((pos + 4))
    }
}

/// Seed the global function-arity map from the compiled _stdlib .xao2 object's packed EXPORT table.
pub fn xal_seed_stdlib_sigs(ebin: String, pos: i64, n: i64, gmap: XalUniqintmap) -> XalUniqintmap {
    if (pos >= n) {
        gmap
    } else {
        let (fn_, p1) = xal_read_str_at(ebin, pos);
        let p2 = xal_skip_exp_field(ebin, p1);
        let p3 = xal_skip_exp_field(ebin, p2);
        let ar = xal_u32_to_i32(xal_read_u32_at(ebin, p3));
        xal_seed_stdlib_sigs(ebin, al_wrap((p3 + 4)), n, map_put(gmap, string_downcase(fn_), ar))
    }
}

/// Merge one unit's ordered public definitions into global arity, uniqueness, and capability maps (last-def-wins).
pub fn xal_merge_top_ord_bin(tbin: String, pos: i64, n: i64, gmap: XalIntmap, umap: XalIntmap, cmap: XalIntmap) -> Val {
    if (pos >= n) {
        (gmap, umap, cmap)
    } else {
        let (nm, p1) = xal_read_str_at(tbin, pos);
        let ar = xal_u32_to_i32(xal_read_u32_at(tbin, p1));
        xal_merge_top_ord_bin(tbin, al_wrap((p1 + 4)), n, map_put(gmap, nm, ar), (if umap.contains_key(nm) { map_del(umap, nm) } else { umap }), xal_t18c_del_bor((if cmap.contains_key(nm) { map_del(cmap, nm) } else { cmap }), nm))
    }
}

/// Fold every unit's packed public definitions, !unique masks, and capability masks into the global signature maps. A
/// unit's Wave-T18 borrow masks ride in the capability map under the reserved `" ?b <name>"` keys (no symbol starts
/// with a space), so the extern channel needs no fourth map.
pub fn xal_merge_all_sigs_loop(sums: XalVeclist, gmap: XalIntmap, umap: XalIntmap, cmap: XalIntmap) -> Val {
    if sums.is_none() {
        (gmap, umap, cmap)
    } else {
        let sum_2 = head(sums);
        let tbin = al_at(sum_2, 4);
        let ubin = al_at(sum_2, 8);
        let cpbin = al_at(sum_2, 9);
        let (gm1, um1, cm1) = xal_merge_top_ord_bin(tbin, 0, tbin.len(), gmap, umap, cmap);
        let um2 = (if (ubin.len() == 0) { um1 } else { xal_unpack_u64_map_loop(ubin, 0, ubin.len(), um1) });
        let __th_1 = (if (cpbin.len() == 0) { cm1 } else { xal_unpack_u64_map_loop(cpbin, 0, cpbin.len(), cm1) });
        let __th_2 = xal_t18c_merge_bor(xal_t18c_sum_bor(sum_2), __th_1);
        xal_merge_all_sigs_loop(tail(sums), gm1, um2, __th_2)
    }
}

/// Build the merged cross-unit global arity, uniqueness, and capability maps from all unit summaries.
pub fn xal_merge_all_sigs(sums: XalVeclist, gmap: XalIntmap, umap: XalIntmap, cmap: XalIntmap) -> Val {
    xal_merge_all_sigs_loop(sums, gmap, umap, cmap)
}

/// Encode an extern signature entry as arity, (arity . umask), (arity umask . cmask) or, with a Wave-T18 borrow mask,
/// (arity umask cmask . bmask) depending on nonzero masks.
pub fn xal_ext_sig_val(sym_2: String, ar: i64, umap: XalIntmap, cmap: XalIntmap) -> Val {
    let um = {
        let u = al_map_get_or(umap, sym_2, 0);
        if (u > 0) {
            u
        } else {
            0
        }
    };
    let cm = {
        let c = al_map_get_or(cmap, sym_2, 0);
        if (c > 0) {
            c
        } else {
            0
        }
    };
    let bm = xal_t18c_bor_of(cmap, sym_2);
    if (bm > 0) {
        cons(ar, cons(um, cons(cm, bm)))
    } else if (cm > 0) {
        cons(ar, cons(um, cm))
    } else if (um > 0) {
        cons(ar, um)
    } else {
        ar
    }
}

/// Resolve a unit's external candidate symbols against global signature maps into an externs alist.
pub fn xal_collect_externs_bin(cbin: String, pos: i64, n: i64, gmap: XalIntmap, umap: XalIntmap, cmap: XalIntmap, acc: Vec<XalStranypair>) -> Vec<XalStranypair> {
    if (pos >= n) {
        acc
    } else {
        let (sym_2, npos) = xal_read_str_at(cbin, pos);
        let v = gmap.get(sym_2);
        if al_truthy(&(v)) {
            xal_collect_externs_bin(cbin, npos, n, gmap, umap, cmap, cons(cons(sym_2, xal_ext_sig_val(sym_2, v, umap, cmap)), acc))
        } else {
            xal_collect_externs_bin(cbin, npos, n, gmap, umap, cmap, acc)
        }
    }
}

/// Check whether any manifest unit declares external (import ...) dependencies.
pub fn xal_any_imports_p(sums: XalVeclist) -> bool {
    if sums.is_none() {
        None
    } else if ((al_at(head(sums), 6)).len() > 0) {
        true
    } else {
        xal_any_imports_p(tail(sums))
    }
}

/// Index '<module>/<fn>' global definitions by module prefix (supporting hierarchical modules a/b/fn) for fast import extern expansion.
pub fn xal_build_mod_sig_map_loop(keys: XalStrlist, gmap: XalIntmap, umap: XalIntmap, cmap: XalIntmap, msm: HashMap<String, Vec<XalStranypair>>) -> HashMap<String, Vec<XalStranypair>> {
    if keys.is_none() {
        msm
    } else {
        let k = head(keys);
        let sl = xal_xif_last_slash(k, 0, k.len(), -1);
        if (sl <= 0) {
            xal_build_mod_sig_map_loop(tail(keys), gmap, umap, cmap, msm)
        } else {
            let mname = (&k[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let ent = cons(k, xal_ext_sig_val(k, al_map_get_or(gmap, k, 0), umap, cmap));
            let cur = al_map_get_or(msm, mname, None);
            xal_build_mod_sig_map_loop(tail(keys), gmap, umap, cmap, map_put(msm, mname, cons(ent, cur)))
        }
    }
}

/// Build the module->signatures index when at least one unit uses (import ...).
pub fn xal_build_mod_sig_map(sums: XalVeclist, gmap: XalIntmap, umap: XalIntmap, cmap: XalIntmap) -> HashMap<String, Vec<XalStranypair>> {
    if al_truthy(&(xal_any_imports_p(sums))) {
        xal_build_mod_sig_map_loop(map_keys(gmap), gmap, umap, cmap, HashMap::new())
    } else {
        HashMap::new()
    }
}

/// Build a set of a unit's own public definition names so imported module signatures never shadow self definitions.
pub fn xal_collect_tbin_set(tbin: String, pos: i64, n: i64, acc: XalUniqstrset) -> XalUniqstrset {
    if (pos >= n) {
        acc
    } else {
        let (nm, p1) = xal_read_str_at(tbin, pos);
        xal_collect_tbin_set(tbin, al_wrap((p1 + 4)), n, map_put(acc, nm, true))
    }
}

/// Resolve a unit's candidate symbol references into a deduplicated externs HAMT map.
pub fn xal_collect_externs_map(cbin: String, pos: i64, n: i64, gmap: XalIntmap, umap: XalIntmap, cmap: XalIntmap, acc: XalUniqanymap) -> XalUniqanymap {
    if (pos >= n) {
        acc
    } else {
        let (sym_2, npos) = xal_read_str_at(cbin, pos);
        let v = gmap.get(sym_2);
        if al_truthy(&(v)) {
            xal_collect_externs_map(cbin, npos, n, gmap, umap, cmap, map_put(acc, sym_2, xal_ext_sig_val(sym_2, v, umap, cmap)))
        } else {
            xal_collect_externs_map(cbin, npos, n, gmap, umap, cmap, acc)
        }
    }
}

/// Add an imported module's exported signatures to a unit's externs map, skipping names defined by the unit itself.
pub fn xal_add_mod_sigs(ents: Vec<XalStranypair>, self_sigs: XalStrset, acc: XalUniqanymap) -> XalUniqanymap {
    if ents.is_none() {
        acc
    } else {
        let e = head(ents);
        let k = head(e);
        if self_sigs.contains_key(k) {
            xal_add_mod_sigs(tail(ents), self_sigs, acc)
        } else {
            xal_add_mod_sigs(tail(ents), self_sigs, map_put(acc, k, tail(e)))
        }
    }
}

/// Expand all (import <mod>) declarations in a unit into its externs map.
pub fn xal_collect_import_externs(ibin: String, pos: i64, n: i64, mod_sig_map: HashMap<String, Vec<XalStranypair>>, self_sigs: XalStrset, acc: XalUniqanymap) -> XalUniqanymap {
    if (pos >= n) {
        acc
    } else {
        let (imp_mod, npos) = xal_read_str_at(ibin, pos);
        let ents = al_map_get_or(mod_sig_map, imp_mod, None);
        xal_collect_import_externs(ibin, npos, n, mod_sig_map, self_sigs, xal_add_mod_sigs(ents, self_sigs, acc))
    }
}

/// Convert a HAMT map into an association list over the given key list.
pub fn xal_map_to_alist<K, V>(keys: Vec<K>, mp: HashMap<K, V>, acc: Vec<(K, V)>) -> Vec<(K, V)> {
    if keys.is_none() {
        acc
    } else {
        let key = head(keys);
        xal_map_to_alist(tail(keys), mp, cons(cons(key, mp.get(key)), acc))
    }
}

/// The compiler itself derives each module's interface (`xa-xao-iface`, run once
/// per distinct source+compiler and cached as an authenticated xif_<key>.xif
/// file). Line protocol: "XIF1" / "T trig..." / "M <meta>" / "S <name> <ar> <stub>".
/// A dependent module receives (xif-meta ..)/(xif-sig ..) items for exactly the
/// sibling names it references; they are part of its object cache key, so a
/// changed interface recompiles precisely the dependents that use it.
/// Find the offset of the next LF byte or end-of-text in an XIF1 interface buffer.
pub fn xal_xif_line_end(text: String, pos: i64, n: i64) -> i64 {
    let nl = string_find(text, "\n", pos);
    if (nl < 0) {
        n
    } else {
        nl
    }
}

/// Split an XIF1 'T' trigger line on ASCII spaces and unescape each token, failing closed on malformed escapes.
pub fn xal_xif_split_sp(s: String, i: i64, n: i64, start: i64, acc: XalStrlist) -> Val {
    if (i >= n) {
        if (start < n) {
            let u = xal_unesc_slice(s, start, n);
            if u.is_none() {
                (None, "Malformed interface trigger line")
            } else {
                (reverse(cons(u, acc)), None)
            }
        } else {
            (reverse(acc), None)
        }
    } else if (al_at(s, i) == 32) {
        if (start < i) {
            let u = xal_unesc_slice(s, start, i);
            if u.is_none() {
                (None, "Malformed interface trigger line")
            } else {
                xal_xif_split_sp(s, al_wrap((i + 1)), n, al_wrap((i + 1)), cons(u, acc))
            }
        } else {
            xal_xif_split_sp(s, al_wrap((i + 1)), n, al_wrap((i + 1)), acc)
        }
    } else {
        xal_xif_split_sp(s, al_wrap((i + 1)), n, start, acc)
    }
}

/// Reverse single-line XIF1 payload escapes (\\, \n, \r) on s[a,b), returning nil on malformed escapes or raw CR/LF.
pub fn xal_xif_unesc_line_loop(s: String, i: i64, b: i64, start: i64, acc: XalStrlist) -> Val {
    if (i >= b) {
        bytes_concat(reverse(cons((&s[start..b] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)))
    } else if ((al_at(s, i) == 10) || (al_at(s, i) == 13)) {
        None
    } else if (!(al_at(s, i) == 92)) {
        xal_xif_unesc_line_loop(s, al_wrap((i + 1)), b, start, acc)
    } else if (al_wrap((i + 1)) >= b) {
        None
    } else {
        let c = al_at(s, al_wrap((i + 1)));
        let rep = (if (c == 92) { "\\" } else { (if (c == 110) { "\n" } else { (if (c == 114) { "\r" } else { None }) }) });
        if rep.is_none() {
            None
        } else {
            xal_xif_unesc_line_loop(s, al_wrap((i + 2)), b, al_wrap((i + 2)), cons(rep, cons((&s[start..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)))
        }
    }
}

/// Decode an escaped XIF1 'M' or 'S' payload slice, returning nil if framing escapes are malformed.
pub fn xal_xif_unesc_line(s: String, a: i64, b: i64) -> Val {
    if (a >= b) {
        None
    } else {
        xal_xif_unesc_line_loop(s, a, b, a, None)
    }
}

/// Check that xs is a proper list of non-empty strings (for validating __xa_mod_meta export/nullary/macro lists).
pub fn xal_xif_str_list_p(xs: Val) -> bool {
    if xs.is_none() {
        true
    } else if (pairp(xs) && stringp(head(xs)) && (head(xs).len() > 0)) {
        xal_xif_str_list_p(tail(xs))
    } else {
        None
    }
}

/// Check that xs is a proper list of (non-empty-string . non-neg-int) pairs (for validating __xa_mod_meta type lists).
pub fn xal_xif_typ_list_p(xs: Val) -> bool {
    if xs.is_none() {
        true
    } else if pairp(xs) {
        let e = head(xs);
        if (pairp(e) && stringp(head(e)) && (head(e).len() > 0) && numberp(tail(e)) && (tail(e) >= 0)) {
            xal_xif_typ_list_p(tail(xs))
        } else {
            None
        }
    } else {
        None
    }
}

/// Check the parameter list of one Wave-T9C trait method: `(("<param>" <type>) ...)`, never dotted pairs, so a
/// record stays readable by the one reader every tool shares.
pub fn xal_xif_trait_params_p(ps: Val) -> bool {
    if ps.is_none() {
        true
    } else if pairp(ps) {
        let p = head(ps);
        if (pairp(p) &&
            al_truthy(&(xal_xif_proper_list_p(p))) &&
            (xal_list_len(p) == 2) &&
            stringp(head(p)) &&
            (head(p).len() > 0)) {
            xal_xif_trait_params_p(tail(ps))
        } else {
            None
        }
    } else {
        None
    }
}

/// Check the optional contract slot of a trait method: a non-empty proper list of `(requires e ...)` /
/// `(ensures e ...)` / `(decreases e ...)` clauses, mirroring the compiler's `xa-tr-valid-ctrs-p`.
pub fn xal_xif_trait_ctrs_p(cs: Val) -> bool {
    if cs.is_none() {
        true
    } else if pairp(cs) {
        let c = head(cs);
        if (pairp(c) &&
            al_truthy(&(xal_xif_proper_list_p(c))) &&
            symbolp(head(c)) &&
            (!head(c).is_none()) &&
            pairp(tail(c)) &&
            al_truthy(&({
                let h = string_downcase(head(c).to_string());
                ((h == "requires") || ((h == "ensures") || (h == "decreases")))
            }))) {
            xal_xif_trait_ctrs_p(tail(cs))
        } else {
            None
        }
    } else {
        None
    }
}

/// Check the method list of a __xa_trait_meta record: each entry is
/// `("<Method>" (("<param>" <type>) ...) <ret> ("<eff>" ...) [((requires ...) (ensures ...) ...)] [<default-p>])`
/// with a declared return type; the fifth slot carries the method's contracts to impls in sibling units and the
/// optional Wave-T11 sixth slot marks a method the trait declares a default body for.
pub fn xal_xif_trait_methods_p(ms: Val) -> bool {
    if ms.is_none() {
        true
    } else if pairp(ms) {
        let m = head(ms);
        if (pairp(m) &&
            al_truthy(&(xal_xif_proper_list_p(m))) &&
            al_truthy(&(xal_xif_trait_method_shape_p(m))) &&
            stringp(nth(0, m)) &&
            ((nth(0, m)).len() > 0) &&
            al_truthy(&(xal_xif_trait_params_p(nth(1, m)))) &&
            (!(nth(2, m)).is_none()) &&
            al_truthy(&(xal_xif_str_list_p(nth(3, m))))) {
            xal_xif_trait_methods_p(tail(ms))
        } else {
            None
        }
    } else {
        None
    }
}

/// Check the slot count and optional tail slots of one trait method entry: 4 bare slots, a 5th carrying the
/// method's contract clauses, or a Wave-T11 6th marking a method the trait declares a default body for (whose
/// contract slot may be empty).
pub fn xal_xif_trait_method_shape_p(m: Val) -> bool {
    let n = xal_list_len(m);
    if (n == 4) {
        true
    } else if (n == 5) {
        (if pairp(nth(4, m)) { xal_xif_trait_ctrs_p(nth(4, m)) } else { None })
    } else if (n == 6) {
        if al_truthy(&(if (nth(4, m)).is_none() {
                true
            } else {
                (if pairp(nth(4, m)) { xal_xif_trait_ctrs_p(nth(4, m)) } else { None })
            })) {
            ((nth(5, m)).is_none() || (nth(5, m) == true))
        } else {
            None
        }
    } else {
        None
    }
}

/// Check the optional Wave-T11 supertrait slot of a __xa_trait_meta record: a proper list of non-empty lowercased
/// trait names, so `(trait (Ord a) :super (Eq a) ...)` publishes the supertraits an impl of `Ord` also owes.
pub fn xal_xif_trait_supers_p(ss: Val) -> bool {
    if ss.is_none() {
        true
    } else if pairp(ss) {
        if (stringp(head(ss)) && (head(ss).len() > 0)) {
            xal_xif_trait_supers_p(tail(ss))
        } else {
            None
        }
    } else {
        None
    }
}

/// Check the optional Wave-T11 constraint slot of a __xa_impl_meta record: a proper list of
/// `("<tparam>" "<trait>" ...)` entries, the obligations a parameterized `(impl ((a Ord)) (Ord (list a)) ...)`
/// places on its type arguments.
pub fn xal_xif_impl_constraints_p(cs: Val) -> bool {
    if cs.is_none() {
        true
    } else if pairp(cs) {
        let c = head(cs);
        if (pairp(c) &&
            al_truthy(&(xal_xif_proper_list_p(c))) &&
            (xal_list_len(c) >= 2) &&
            al_truthy(&(xal_xif_str_list_p(c)))) {
            xal_xif_impl_constraints_p(tail(cs))
        } else {
            None
        }
    } else {
        None
    }
}

/// Check the method list of a __xa_impl_meta record: each entry is `("<method>" "<mangled>")`, pairing a trait
/// method with the impl helper name the shared mangling contract gives it.
pub fn xal_xif_impl_methods_p(ms: Val) -> bool {
    if ms.is_none() {
        true
    } else if pairp(ms) {
        let m = head(ms);
        if (pairp(m) &&
            al_truthy(&(xal_xif_proper_list_p(m))) &&
            (xal_list_len(m) == 2) &&
            stringp(nth(0, m)) &&
            ((nth(0, m)).len() > 0) &&
            stringp(nth(1, m)) &&
            ((nth(1, m)).len() > 0)) {
            xal_xif_impl_methods_p(tail(ms))
        } else {
            None
        }
    } else {
        None
    }
}

/// Validate that an unescaped XIF1 'M' payload parses as one well-formed __xa_struct_meta, __xa_data_meta, __xa_data_base, __xa_type_meta, __xa_mod_meta,
/// Wave-T9C trait/impl, or Wave-T14 __xa_tgen_meta (`xal-tgen-valid-p`) / __xa_tgen_none / __xa_tgen_retry form.
/// A __xa_type_meta record must carry its type-parameter list (effect parameters included, as "!e") in slot
/// 3 with exactly `arity` entries, so a record with tparams and target swapped is rejected here rather than
/// reaching the compiler's own interface validation.
pub fn xal_xif_valid_meta_p(m: String) -> bool {
    let r = try_parse_lisp(m);
    if (!(al_eq(al_at(r, 0), sym("ok")))) {
        None
    } else {
        let fs = al_at(r, 1);
        if pairp(fs) {
            if tail(fs).is_none() {
                {
                    let f = head(fs);
                    if pairp(f) {
                        if al_truthy(&(xal_xif_proper_list_p(f))) {
                            if symbolp(head(f)) {
                                {
                                    let h = string_downcase(head(f).to_string());
                                    if (h == "__xa_struct_meta") {
                                        if (xal_list_len(f) >= 4) {
                                            if stringp(nth(1, f)) {
                                                if ((nth(1, f)).len() > 0) {
                                                    if numberp(nth(2, f)) {
                                                        if (!(f64p(nth(2, f)))) {
                                                            (if (nth(2, f) >= 0) { xal_xif_proper_list_p(nth(3, f)) } else { None })
                                                        } else {
                                                            None
                                                        }
                                                    } else {
                                                        None
                                                    }
                                                } else {
                                                    None
                                                }
                                            } else {
                                                None
                                            }
                                        } else {
                                            None
                                        }
                                    } else if (h == "__xa_data_meta") {
                                        if (xal_list_len(f) >= 4) {
                                            if stringp(nth(1, f)) {
                                                if ((nth(1, f)).len() > 0) {
                                                    if numberp(nth(2, f)) {
                                                        (if (!(f64p(nth(2, f)))) { xal_xif_proper_list_p(nth(3, f)) } else { None })
                                                    } else {
                                                        None
                                                    }
                                                } else {
                                                    None
                                                }
                                            } else {
                                                None
                                            }
                                        } else {
                                            None
                                        }
                                    } else if (h == "__xa_data_base") {
                                        (
                                            (xal_list_len(f) == 3) &&
                                            (
                                                stringp(nth(1, f)) &&
                                                (
                                                    ((nth(1, f)).len() > 0) &&
                                                    (
                                                        numberp(nth(2, f)) &&
                                                        (
                                                            (!(f64p(nth(2, f)))) &&
                                                            (
                                                                (nth(2, f) >= 1000) &&
                                                                ((nth(2, f) < 6401000) && (al_mod(al_wrap((nth(2, f) - 1000)), 64) == 0))
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    } else if (h == "__xa_type_meta") {
                                        if al_truthy(&(if (xal_list_len(f) == 5) {
                                                true
                                            } else {
                                                if (xal_list_len(f) == 6) {
                                                    (if al_eq(nth(5, f), true) { true } else { xal_xif_ref_mark_p(nth(5, f)) })
                                                } else {
                                                    None
                                                }
                                            })) {
                                            if stringp(nth(1, f)) {
                                                if ((nth(1, f)).len() > 0) {
                                                    if numberp(nth(2, f)) {
                                                        if (!(f64p(nth(2, f)))) {
                                                            if (nth(2, f) >= 0) {
                                                                if al_truthy(&(xal_xif_str_list_p(nth(3, f)))) {
                                                                    (xal_list_len(nth(3, f)) == nth(2, f))
                                                                } else {
                                                                    None
                                                                }
                                                            } else {
                                                                None
                                                            }
                                                        } else {
                                                            None
                                                        }
                                                    } else {
                                                        None
                                                    }
                                                } else {
                                                    None
                                                }
                                            } else {
                                                None
                                            }
                                        } else {
                                            None
                                        }
                                    } else if (h == "__xa_trait_meta") {
                                        if (xal_list_len(f) >= 5) {
                                            if (xal_list_len(f) <= 6) {
                                                if stringp(nth(1, f)) {
                                                    if ((nth(1, f)).len() > 0) {
                                                        if stringp(nth(2, f)) {
                                                            if ((nth(2, f)).len() > 0) {
                                                                if stringp(nth(3, f)) {
                                                                    if ((nth(3, f)).len() > 0) {
                                                                        if al_truthy(&(xal_xif_proper_list_p(nth(4, f)))) {
                                                                            if pairp(nth(4, f)) {
                                                                                if al_truthy(&(xal_xif_trait_methods_p(nth(4, f)))) {
                                                                                    if (xal_list_len(f) == 5) {
                                                                                        true
                                                                                    } else {
                                                                                        if al_truthy(&(xal_xif_proper_list_p(nth(5, f)))) {
                                                                                            xal_xif_trait_supers_p(nth(5, f))
                                                                                        } else {
                                                                                            None
                                                                                        }
                                                                                    }
                                                                                } else {
                                                                                    None
                                                                                }
                                                                            } else {
                                                                                None
                                                                            }
                                                                        } else {
                                                                            None
                                                                        }
                                                                    } else {
                                                                        None
                                                                    }
                                                                } else {
                                                                    None
                                                                }
                                                            } else {
                                                                None
                                                            }
                                                        } else {
                                                            None
                                                        }
                                                    } else {
                                                        None
                                                    }
                                                } else {
                                                    None
                                                }
                                            } else {
                                                None
                                            }
                                        } else {
                                            None
                                        }
                                    } else if (h == "__xa_impl_meta") {
                                        if (xal_list_len(f) >= 4) {
                                            if (xal_list_len(f) <= 5) {
                                                if stringp(nth(1, f)) {
                                                    if ((nth(1, f)).len() > 0) {
                                                        if stringp(nth(2, f)) {
                                                            if ((nth(2, f)).len() > 0) {
                                                                if al_truthy(&(xal_xif_proper_list_p(nth(3, f)))) {
                                                                    if pairp(nth(3, f)) {
                                                                        if al_truthy(&(xal_xif_impl_methods_p(nth(3, f)))) {
                                                                            if (xal_list_len(f) == 4) {
                                                                                true
                                                                            } else {
                                                                                if al_truthy(&(xal_xif_proper_list_p(nth(4, f)))) {
                                                                                    xal_xif_impl_constraints_p(nth(4, f))
                                                                                } else {
                                                                                    None
                                                                                }
                                                                            }
                                                                        } else {
                                                                            None
                                                                        }
                                                                    } else {
                                                                        None
                                                                    }
                                                                } else {
                                                                    None
                                                                }
                                                            } else {
                                                                None
                                                            }
                                                        } else {
                                                            None
                                                        }
                                                    } else {
                                                        None
                                                    }
                                                } else {
                                                    None
                                                }
                                            } else {
                                                None
                                            }
                                        } else {
                                            None
                                        }
                                    } else if (h == "__xa_tgen_meta") {
                                        (if al_truthy(&(string_eq_at(m, 0, "(__xa_tgen_meta "))) { xal_tgen_valid_p(f) } else { None })
                                    } else if (h == "__xa_tgen_retry") {
                                        ((m == "(__xa_tgen_retry)") && (xal_list_len(f) == 1))
                                    } else if (h == "__xa_tgen_none") {
                                        if al_truthy(&(string_eq_at(m, 0, "(__xa_tgen_none "))) {
                                            if (xal_list_len(f) == 3) {
                                                if al_truthy(&(xal_tgen_name_p(nth(1, f)))) {
                                                    (stringp(nth(2, f)) && ((nth(2, f)).len() > 0))
                                                } else {
                                                    None
                                                }
                                            } else {
                                                None
                                            }
                                        } else {
                                            None
                                        }
                                    } else if (h == "__xa_xif_feat") {
                                        (if al_truthy(&(xal_t18_feat_marker_p(m))) { (xal_list_len(f) == 2) } else { None })
                                    } else if (h == "__xa_mod_meta") {
                                        if (xal_list_len(f) == 6) {
                                            if stringp(nth(1, f)) {
                                                if ((nth(1, f)).len() > 0) {
                                                    if al_truthy(&(xal_xif_str_list_p(nth(2, f)))) {
                                                        if al_truthy(&(xal_xif_typ_list_p(nth(3, f)))) {
                                                            (if al_truthy(&(xal_xif_str_list_p(nth(4, f)))) { xal_xif_str_list_p(nth(5, f)) } else { None })
                                                        } else {
                                                            None
                                                        }
                                                    } else {
                                                        None
                                                    }
                                                } else {
                                                    None
                                                }
                                            } else {
                                                None
                                            }
                                        } else {
                                            None
                                        }
                                    } else if al_truthy(&(xal_t15_member_p(
                                        h,
                                        vec!["__xa_trait_meta2", "__xa_impl_meta2", "__xa_xif_feat", "__xa_newtype_meta"]
                                    ))) {
                                        xal_xif_valid_meta2_p(h, m, f)
                                    } else if al_truthy(&(xal_xu_head_p(h))) {
                                        xal_xu_valid_p(h, m, f)
                                    } else if (h == "abi-entry") {
                                        xa_xao_abi_entry_form_ok_p(f)
                                    } else {
                                        None
                                    }
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                }
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Check that xs is a proper list of non-nil symbols (generic/effect-polymorphic def header params).
pub fn xal_xif_sym_list_p(xs: Val) -> bool {
    if xs.is_none() {
        true
    } else if (pairp(xs) && symbolp(head(xs)) && (!head(xs).is_none())) {
        xal_xif_sym_list_p(tail(xs))
    } else {
        None
    }
}

/// Check one def header type-parameter entry: a bare `a`/`!e` symbol, a `(a Trait ...)` constraint, or a constraint with list effect args like `(Store a (!io !fs))`.
pub fn xal_xif_hdr_tparam_p(x: Val) -> bool {
    if (symbolp(x) && (!x.is_none())) {
        true
    } else {
        if pairp(x) {
            if al_truthy(&(xal_xif_proper_list_p(x))) {
                if pairp(tail(x)) {
                    if symbolp(head(x)) {
                        (if (!head(x).is_none()) { xal_t18_hdr_entry_args_p(tail(x)) } else { None })
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Check a def header's type-parameter list, accepting trait-constrained entries and Wave-T15/T18 `:where` tails beside plain tparams.
pub fn xal_xif_hdr_tparam_list_p(xs: Val) -> bool {
    if xs.is_none() {
        true
    } else if (pairp(xs) &&
        symbolp(head(xs)) &&
        (!head(xs).is_none()) &&
        (string_downcase(head(xs).to_string()) == ":where")) {
        xal_t15_where_p(tail(xs))
    } else if (pairp(xs) && al_truthy(&(xal_xif_hdr_tparam_p(head(xs))))) {
        xal_xif_hdr_tparam_list_p(tail(xs))
    } else {
        None
    }
}

/// True when the worklist holds no symbol in the reserved `__xa_` namespace, no improper tail, and at most 4096
/// nodes: a serialized refinement predicate may only name user code and builtins (float and vector literals are data).
// local
fn xal_xif_mark_clean_p(stk: Vec<Val>, n: i64) -> bool {
    if stk.is_none() {
        true
    } else if (n > 4096) {
        None
    } else if pairp(head(stk)) {
        if al_truthy(&(xal_xif_proper_list_p(head(stk)))) {
            xal_xif_mark_clean_p(append(head(stk), tail(stk)), al_wrap((n + 1)))
        } else {
            None
        }
    } else if (symbolp(head(stk)) &&
        (!head(stk).is_none()) &&
        al_truthy(&({
            let s = string_downcase(head(stk).to_string());
            (
                (s.len() >= 5) &&
                ((&s[0..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__xa_")
            )
        }))) {
        None
    } else {
        xal_xif_mark_clean_p(tail(stk), al_wrap((n + 1)))
    }
}

/// True for a refinement binder symbol, exactly as the compiler's `xa-ref-binder-sym-p`: not nil, `t`, `_`, a keyword,
/// a `!` effect token or a module-qualified `a/b` name (the reserved `__xa_` space is rejected by the clean check).
// local
fn xal_xif_binder_p(b: Val) -> bool {
    if symbolp(b) {
        if (!b.is_none()) {
            if (!(al_eq(b, true))) {
                {
                    let s = string_downcase(b.to_string());
                    (
                        (s.len() > 0) &&
                        (
                            (!(al_at(s, 0) == 58)) &&
                            (
                                (!(al_at(s, 0) == 33)) &&
                                ((!(s == "t")) && ((!(s == "nil")) && ((!(s == "_")) && (string_find(s, "/", 0) < 0))))
                            )
                        )
                    )
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// True when every element of `ps` is a call-shaped predicate `(head ...)` with a symbol head.
// local
fn xal_xif_preds_p(ps: Val) -> bool {
    if ps.is_none() {
        true
    } else if (pairp(ps) && pairp(head(ps)) && symbolp(head(head(ps))) && (!head(head(ps)).is_none())) {
        xal_xif_preds_p(tail(ps))
    } else {
        None
    }
}

/// True when every chain level is `(binder pred ...)` with at least one predicate.
// local
fn xal_xif_levels_p(lvs: Val) -> bool {
    if lvs.is_none() {
        true
    } else if (pairp(lvs) &&
        pairp(head(lvs)) &&
        al_truthy(&(xal_xif_binder_p(head(head(lvs))))) &&
        pairp(tail(head(lvs))) &&
        al_truthy(&(xal_xif_preds_p(tail(head(lvs)))))) {
        xal_xif_levels_p(tail(lvs))
    } else {
        None
    }
}

/// Head of a container type node of a `(ctr T)` mark (`list`, `vec`, `vector`, `pvec`, `map`), or "".
// local
fn xal_xif_ctr_head(x: Val) -> String {
    if (pairp(x) && symbolp(head(x)) && (!head(x).is_none())) {
        let h = string_downcase(head(x).to_string());
        let n = xal_list_len(x);
        if ((n == 2) && ((h == "list") || (h == "vec") || (h == "vector") || (h == "pvec"))) {
            h
        } else if ((n == 3) &&
            ((h == "vec") || (h == "vector")) &&
            (symbolp(nth(2, x)) || (numberp(nth(2, x)) && (!(f64p(nth(2, x))))))) {
            h
        } else if ((n == 3) && (h == "map")) {
            h
        } else {
            ""
        }
    } else {
        ""
    }
}

/// True for a record type node `(record item ...)`.
// local
fn xal_xif_rec_p(x: Val) -> bool {
    (pairp(x) && (symbolp(head(x)) && (string_downcase(head(x).to_string()) == "record")))
}

/// True for a nullable type node `(? T)`.
// local
fn xal_xif_opt_p(x: Val) -> bool {
    (pairp(x) && (symbolp(head(x)) && ((head(x).to_string() == "?") && (xal_list_len(x) == 2))))
}

/// True for the top of a `(ctr T)` mark: a container, a nullable container or alias name `(? Name)`, or a record.
// local
fn xal_xif_ctr_top_p(x: Val) -> bool {
    let t0 = (if al_truthy(&(xal_xif_opt_p(x))) { nth(1, x) } else { x });
    al_or(
        xal_xif_rec_p(t0),
        || if (!(xal_xif_ctr_head(t0) == "")) {
            true
        } else {
            if al_truthy(&(xal_xif_opt_p(x))) {
                (symbolp(t0) && ((!t0.is_none()) && (!(al_eq(t0, true)))))
            } else {
                None
            }
        }
    )
}

/// Field types of a record's items `(:k T)` / `(:k :opt T)` pushed onto `stk`; `&open` and its row stay out.
// local
fn xal_xif_rec_items(items: Val, stk: Vec<Val>) -> Vec<Val> {
    if (!pairp(items)) {
        stk
    } else if (pairp(head(items)) && (xal_list_len(head(items)) >= 2)) {
        xal_xif_rec_items(tail(items), cons(head(reverse(head(items))), stk))
    } else {
        xal_xif_rec_items(tail(items), stk)
    }
}

/// Validates every type node of a `(ctr T)` mark: names, length indices, containers, `(? T)`, record forms, and
/// inline refinement specs `(Base binder pred ...)` with a valid binder and call-shaped predicates.
// local
fn xal_xif_ctr_types_p(stk: Vec<Val>, n: i64) -> bool {
    if stk.is_none() {
        true
    } else if (n > 4096) {
        None
    } else if (symbolp(head(stk)) || (numberp(head(stk)) && (!f64p(head(stk))))) {
        xal_xif_ctr_types_p(tail(stk), al_wrap((n + 1)))
    } else if (!(pairp(head(stk)) && al_truthy(&(xal_xif_proper_list_p(head(stk)))))) {
        None
    } else if (!(xal_xif_ctr_head(head(stk)) == "")) {
        xal_xif_ctr_types_p(append(tail(head(stk)), tail(stk)), al_wrap((n + 1)))
    } else if al_truthy(&(xal_xif_opt_p(head(stk)))) {
        xal_xif_ctr_types_p(cons(nth(1, head(stk)), tail(stk)), al_wrap((n + 1)))
    } else if al_truthy(&(xal_xif_rec_p(head(stk)))) {
        xal_xif_ctr_types_p(xal_xif_rec_items(tail(head(stk)), tail(stk)), al_wrap((n + 1)))
    } else if ((xal_list_len(head(stk)) >= 3) &&
        symbolp(head(head(stk))) &&
        al_truthy(&(xal_xif_binder_p(nth(1, head(stk))))) &&
        al_truthy(&(xal_xif_preds_p(tail(tail(head(stk))))))) {
        xal_xif_ctr_types_p(tail(stk), al_wrap((n + 1)))
    } else {
        None
    }
}

/// Strict check of slot 5 of a `__xa_type_meta` record: `(refine (binder pred ...) ...)`, the base-first chain
/// levels of a refined alias, or `(ctr T)`, the raw container, nullable container or record target of an alias that
/// carries a refinement inside.
// local
fn xal_xif_ref_mark_p(m: Val) -> bool {
    if pairp(m) {
        if al_truthy(&(xal_xif_proper_list_p(m))) {
            if symbolp(head(m)) {
                if pairp(tail(m)) {
                    if al_truthy(&(xal_xif_mark_clean_p(vec![m], 0))) {
                        {
                            let h = string_downcase(head(m).to_string());
                            if (h == "refine") {
                                xal_xif_levels_p(tail(m))
                            } else if (h == "ctr") {
                                if tail(tail(m)).is_none() {
                                    if al_truthy(&(xal_xif_ctr_top_p(nth(1, m)))) {
                                        xal_xif_ctr_types_p(vec![nth(1, m)], 0)
                                    } else {
                                        None
                                    }
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// Check that xs is a proper nil-terminated list (rejecting dotted tails on XIF1 stubs).
pub fn xal_xif_proper_list_p(xs: Val) -> bool {
    if xs.is_none() {
        true
    } else if pairp(xs) {
        xal_xif_proper_list_p(tail(xs))
    } else {
        None
    }
}

/// Count bound parameters in an XIF1 stub parameter list, excluding the `&rest` variadic marker.
pub fn xal_xif_param_count(ps: Val, acc: i64) -> i64 {
    if ps.is_none() {
        acc
    } else if (symbolp(head(ps)) &&
        (!head(ps).is_none()) &&
        (string_downcase(head(ps).to_string()) == "&rest")) {
        xal_xif_param_count(tail(ps), acc)
    } else {
        xal_xif_param_count(tail(ps), al_wrap((acc + 1)))
    }
}

/// Validate that an unescaped XIF1 'S' stub parses as one plain or generic/effect-poly def/defun matching the declared name, with optional expected arity (`< 0` skips arity match).
pub fn xal_xif_valid_stub_ar_p(name: String, ar: i64, stub: String) -> bool {
    let r = try_parse_lisp(stub);
    if (!(al_eq(al_at(r, 0), sym("ok")))) {
        None
    } else {
        let fs = al_at(r, 1);
        if pairp(fs) {
            if tail(fs).is_none() {
                {
                    let f = head(fs);
                    if pairp(f) {
                        if al_truthy(&(xal_xif_proper_list_p(f))) {
                            if symbolp(head(f)) {
                                if al_truthy(&({
                                        let h = string_downcase(head(f).to_string());
                                        ((h == "def") || (h == "defun"))
                                    })) {
                                    if pairp(tail(f)) {
                                        if pairp(tail(tail(f))) {
                                            if pairp(tail(tail(tail(f)))) {
                                                if al_truthy(&(xal_xif_proper_list_p(nth(2, f)))) {
                                                    if al_truthy(&(xal_xif_records_ok_p(xal_xif_stub_param_types(nth(2, f), vec![tail(tail(tail(f)))]), 0))) {
                                                        if ((ar < 0) || (xal_xif_param_count(nth(2, f), 0) == ar)) {
                                                            {
                                                                let hdr = nth(1, f);
                                                                if (symbolp(hdr) && (!hdr.is_none())) {
                                                                    (string_downcase(hdr.to_string()) == string_downcase(name))
                                                                } else if (pairp(hdr) &&
                                                                    symbolp(head(hdr)) &&
                                                                    (!head(hdr).is_none()) &&
                                                                    pairp(tail(hdr)) &&
                                                                    al_truthy(&(xal_xif_hdr_tparam_list_p(tail(hdr))))) {
                                                                    (string_downcase(head(hdr).to_string()) == string_downcase(name))
                                                                } else {
                                                                    None
                                                                }
                                                            }
                                                        } else {
                                                            None
                                                        }
                                                    } else {
                                                        None
                                                    }
                                                } else {
                                                    None
                                                }
                                            } else {
                                                None
                                            }
                                        } else {
                                            None
                                        }
                                    } else {
                                        None
                                    }
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                }
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Wave-T15: every `(record ...)` / `(!record ...)` form inside a stub's parameter list and return spec must follow
/// the record grammar (keyword keys, `(:k T)` or `(:k :opt T)`, no duplicate key, `&open [r]` last), so a hand-edited
/// `(record (:k))` is rejected rather than accepted as a well-formed list. Explicit stack; bounded node count.
pub fn xal_xif_records_ok_p(stk: Val, n: i64) -> bool {
    if stk.is_none() {
        true
    } else if (n > 100000) {
        None
    } else if (!pairp(head(stk))) {
        xal_xif_records_ok_p(tail(stk), al_wrap((n + 1)))
    } else if al_truthy(&(xal_xif_rec_head_p(head(head(stk))))) {
        if al_truthy(&(xal_xif_rec_items_ok_p(tail(head(stk)), None))) {
            if al_truthy(&(xal_t21_rec_fields_ok_p(tail(head(stk))))) {
                xal_xif_records_ok_p(xal_xif_rec_push_types(tail(head(stk)), tail(stk)), al_wrap((n + 1)))
            } else {
                None
            }
        } else {
            None
        }
    } else if al_truthy(&(xal_t18_dyn_head_p(head(head(stk))))) {
        if al_truthy(&(xal_t18_dyn_type_p(head(stk)))) {
            xal_xif_records_ok_p(xal_t18_dyn_push_types(head(stk), tail(stk)), al_wrap((n + 1)))
        } else {
            None
        }
    } else if al_truthy(&(xal_t21_vec_form_p(head(stk)))) {
        if al_truthy(&(xal_t21_vec_type_ok_p(head(stk)))) {
            xal_xif_records_ok_p(xal_t21_vec_push_types(head(stk), tail(stk)), al_wrap((n + 1)))
        } else {
            None
        }
    } else {
        xal_xif_records_ok_p(xal_xif_push_elems(head(stk), tail(stk)), al_wrap((n + 1)))
    }
}

/// Pushes every element of list `xs` (and an improper tail atom) onto the walk stack `rem`.
pub fn xal_xif_push_elems(xs: Val, rem: Val) -> Val {
    if xs.is_none() {
        rem
    } else if (!pairp(xs)) {
        cons(xs, rem)
    } else {
        xal_xif_push_elems(tail(xs), cons(head(xs), rem))
    }
}

/// Type positions of a stub: each typed parameter's annotation (never a binder name, so a parameter called `record`
/// is not read as a type), pushed in front of `acc` (the return spec and capability tail).
pub fn xal_xif_stub_param_types(ps: Val, acc: Val) -> Val {
    if (!pairp(ps)) {
        acc
    } else if (pairp(head(ps)) && pairp(tail(head(ps)))) {
        xal_xif_stub_param_types(tail(ps), cons(tail(head(ps)), acc))
    } else {
        xal_xif_stub_param_types(tail(ps), acc)
    }
}

/// True for the `record` / `!record` type heads.
pub fn xal_xif_rec_head_p(h: Val) -> bool {
    (
        symbolp(h) &&
        (
            (!h.is_none()) &&
            ((string_downcase(h.to_string()) == "record") || (string_downcase(h.to_string()) == "!record"))
        )
    )
}

/// True for a keyword record key symbol (`:k`, at least one byte after the colon).
pub fn xal_xif_rec_kw_p(k: Val) -> bool {
    (
        symbolp(k) &&
        ((!k.is_none()) && ((k.to_string().len() >= 2) && (al_at(k.to_string(), 0) == 58)))
    )
}

/// True when string `s` is in list `xs`.
pub fn xal_xif_rec_seen_p(s: String, xs: Val) -> bool {
    if xs.is_none() {
        None
    } else if (head(xs) == s) {
        true
    } else {
        xal_xif_rec_seen_p(s, tail(xs))
    }
}

/// Validates the items of one record form: fields, then an optional `&open [row]` tail, with no duplicate key.
pub fn xal_xif_rec_items_ok_p(items: Val, seen: Val) -> bool {
    if items.is_none() {
        true
    } else if (!pairp(items)) {
        None
    } else if (symbolp(head(items)) &&
        (!head(items).is_none()) &&
        (string_downcase(head(items).to_string()) == "&open")) {
        (
            tail(items).is_none() ||
            (
                pairp(tail(items)) &&
                (
                    tail(tail(items)).is_none() &&
                    (
                        symbolp(head(tail(items))) &&
                        (
                            (!head(tail(items)).is_none()) &&
                            (
                                (!(al_eq(head(tail(items)), true))) &&
                                (
                                    (!(al_at(head(tail(items)).to_string(), 0) == 33)) &&
                                    (!al_truthy(&(xal_xif_rec_kw_p(head(tail(items))))))
                                )
                            )
                        )
                    )
                )
            )
        )
    } else {
        let it = head(items);
        if pairp(it) {
            if al_truthy(&(xal_xif_proper_list_p(it))) {
                if al_truthy(&(xal_xif_rec_kw_p(head(it)))) {
                    if ((xal_list_len(it) == 2) ||
                            ((xal_list_len(it) == 3) &&
                                symbolp(nth(1, it)) &&
                                (!(nth(1, it)).is_none()) &&
                                (string_downcase((nth(1, it)).to_string()) == ":opt"))) {
                        if (!(al_truthy(&(xal_xif_rec_seen_p(head(it).to_string(), seen))))) {
                            xal_xif_rec_items_ok_p(tail(items), cons(head(it).to_string(), seen))
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Pushes the field types of a (validated) record form's items onto the walk stack, so nested records are checked.
pub fn xal_xif_rec_push_types(items: Val, rem: Val) -> Val {
    if (!pairp(items)) {
        rem
    } else if (pairp(head(items)) && pairp(tail(head(items)))) {
        xal_xif_rec_push_types(tail(items), cons((if pairp(tail(tail(head(items)))) { nth(2, head(items)) } else { nth(1, head(items)) }), rem))
    } else {
        xal_xif_rec_push_types(tail(items), rem)
    }
}

/// Validate that an unescaped XIF1 'S' stub parses as one plain or generic/effect-poly def/defun matching the declared name with proper parameter list.
pub fn xal_xif_valid_stub_p(name: String, stub: String) -> bool {
    xal_xif_valid_stub_ar_p(name, -1, stub)
}

/// S line body "name arity stub": returns (vec name arity stub-text) or nil
pub fn xal_xif_parse_sig(body: String) -> Val {
    let n = body.len();
    let s1 = string_find(body, " ", 0);
    if (s1 <= 0) {
        None
    } else {
        let s2 = string_find(body, " ", al_wrap((s1 + 1)));
        if (s2 <= al_wrap((s1 + 1))) {
            None
        } else if (!(al_truthy(&(xal_is_int_slice(body, al_wrap((s1 + 1)), s2))))) {
            None
        } else {
            let nm = xal_unesc_slice(body, 0, s1);
            let stub = xal_xif_unesc_line(body, al_wrap((s2 + 1)), n);
            if (nm.is_none() || stub.is_none()) {
                None
            } else {
                let (ar, ok) = xal_parse_int_slice(body, al_wrap((s1 + 1)), s2);
                if (al_truthy(&(ok)) && (ar >= 0) && al_truthy(&(xal_xif_valid_stub_ar_p(nm, ar, stub)))) {
                    vec![nm, ar, stub]
                } else {
                    None
                }
            }
        }
    }
}

/// Parses interface text -> (values (vec trigs metas sigs) err). metas: sexp texts, sigs: (vec name ar stub) in order.
pub fn xal_xif_parse_loop(text: String, pos: i64, n: i64, seen_t: bool, trigs: XalStrlist, metas: XalStrlist, sigs: XalVeclist) -> Val {
    if (pos >= n) {
        if (!al_truthy(&(xal_t18_iface_meta_ok_p(metas)))) {
            (None, "Malformed interface metadata line")
        } else if (!(al_truthy(&(xal_t21_iface_ok_p(metas, sigs))))) {
            (None, "cross-unit interface of unit uses Wave-T21 records without the t21 marker")
        } else {
            (vec![trigs, reverse(metas), reverse(sigs)], None)
        }
    } else {
        let e = xal_xif_line_end(text, pos, n);
        let nxt = al_wrap((e + 1));
        if (e == pos) {
            xal_xif_parse_loop(text, nxt, n, seen_t, trigs, metas, sigs)
        } else {
            let c = al_at(text, pos);
            if ((al_wrap((e - pos)) > 1) && (al_at(text, al_wrap((pos + 1))) == 32)) {
                if (c == 84) {
                    if al_truthy(&(seen_t)) {
                        (None, "Duplicate interface trigger line")
                    } else {
                        let (ts, terr) = xal_xif_split_sp(text, al_wrap((pos + 2)), e, al_wrap((pos + 2)), None);
                        if al_truthy(&(terr)) {
                            (None, terr)
                        } else {
                            xal_xif_parse_loop(text, nxt, n, true, ts, metas, sigs)
                        }
                    }
                } else if (c == 77) {
                    let m = xal_xif_unesc_line(text, al_wrap((pos + 2)), e);
                    if (al_truthy(&(m)) && al_truthy(&(xal_xif_valid_meta_p(m)))) {
                        xal_xif_parse_loop(text, nxt, n, seen_t, trigs, cons(m, metas), sigs)
                    } else {
                        (None, "Malformed interface metadata line")
                    }
                } else if (c == 83) {
                    let sg = xal_xif_parse_sig((&text[al_wrap((pos + 2))..e] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
                    if al_truthy(&(sg)) {
                        xal_xif_parse_loop(text, nxt, n, seen_t, trigs, metas, cons(sg, sigs))
                    } else {
                        (None, "Malformed interface signature line")
                    }
                } else {
                    (None, "Unknown interface line")
                }
            } else if ((c == 84) && (al_wrap((e - pos)) == 1)) {
                if al_truthy(&(seen_t)) {
                    (None, "Duplicate interface trigger line")
                } else {
                    xal_xif_parse_loop(text, nxt, n, true, None, metas, sigs)
                }
            } else {
                (None, "Unknown interface line")
            }
        }
    }
}

/// Validate the 'XIF1\n' header and parse a cached module interface into triggers, metas, and typed signatures; the
/// W13-C shard (xa-xao-abi-entry-check) vets the interface's `abi-entry` records first.
pub fn xal_xif_parse(text: String) -> Val {
    if (!(al_truthy(&(string_eq_at(text, 0, "XIF1\n"))))) {
        (None, "Invalid interface header")
    } else if (!al_truthy(&(xa_xao_abi_entry_check(text)))) {
        (None, "Invalid interface abi-entry record")
    } else {
        xal_xif_parse_loop(text, 5, text.len(), None, None, None, None)
    }
}

/// Compute the content-addressed cache filename ('xif_<hash>.xif') for a unit's interface file.
pub fn xal_xif_path(cache_dir: String, comp_key: String, h16: String) -> String {
    xal_path_join(cache_dir, concat("xif_", xal_hash16_multi(vec![comp_key, "xif5", h16]), ".xif"))
}

/// Check whether a byte is a true parse-lisp delimiter (whitespace 9/10/13/32 or syntax delimiters).
pub fn xal_prescan_delim_p(c: i64) -> bool {
    (
        (c == 32) ||
        (
            (c == 10) ||
            (
                (c == 9) ||
                (
                    (c == 13) ||
                    (
                        (c == 40) ||
                        ((c == 41) || ((c == 59) || ((c == 34) || ((c == 39) || ((c == 44) || (c == 96))))))
                    )
                )
            )
        )
    )
}

/// Scan end index of an unescaped Lisp atom token starting at i, stopping on true parse-lisp delimiters, escapes, or non-WS control bytes.
pub fn xal_prescan_atom_end(s: String, i: i64, n: i64) -> i64 {
    if (i >= n) {
        i
    } else {
        let c = al_at(s, i);
        if (al_truthy(&(xal_prescan_delim_p(c))) || (c < 32) || (c == 124) || (c == 92)) {
            i
        } else {
            xal_prescan_atom_end(s, al_wrap((i + 1)), n)
        }
    }
}

/// Test whether a top-level form head keyword requires XIF1 interface extraction.
pub fn xal_iface_head_kw_p(tok: String) -> bool {
    (
        (tok == "defmacro") ||
        (
            (tok == "module") ||
            (
                (tok == "struct") ||
                (
                    (tok == "defstruct") ||
                    (
                        (tok == "newtype") ||
                        (
                            (tok == "data") ||
                            (
                                (tok == "trait") ||
                                ((tok == "impl") || ((tok == "type") || ((tok == "extern-c") || (tok == "export-c"))))
                            )
                        )
                    )
                )
            )
        )
    )
}

/// Conservatively scan source text to test whether xa-xao-iface could emit any non-empty triggers, metas, or sigs.
pub fn xal_unit_may_have_iface_loop(s: String, i: i64, n: i64, depth: i64, hst: i64) -> bool {
    if (i >= n) {
        (!(depth == 0))
    } else {
        let c = al_at(s, i);
        if ((c == 32) || (c == 10) || (c == 9) || (c == 13)) {
            xal_unit_may_have_iface_loop(s, bytes_skip_ws(s, al_wrap((i + 1))), n, depth, hst)
        } else if (c < 32) {
            true
        } else if (c == 59) {
            let nl = bytes_find_byte(s, al_wrap((i + 1)), 10);
            xal_unit_may_have_iface_loop(s, (if (nl < 0) { n } else { al_wrap((nl + 1)) }), n, depth, hst)
        } else if (c == 34) {
            if ((hst >= 1) && (hst <= 4)) {
                true
            } else {
                xal_unit_may_have_iface_loop(s, xal_mac_skip_str(s, al_wrap((i + 1)), n), n, depth, (if ((hst == 5) || (hst == 6)) { 0 } else { hst }))
            }
        } else if (c == 124) {
            if ((hst >= 1) && (hst <= 6)) {
                true
            } else {
                let res = xal_mac_scan_bar(s, al_wrap((i + 1)), n, 0, true);
                if al_truthy(&(head(res))) {
                    true
                } else {
                    xal_unit_may_have_iface_loop(s, tail(res), n, depth, 0)
                }
            }
        } else if (c == 92) {
            if ((hst >= 1) && (hst <= 6)) {
                true
            } else {
                xal_unit_may_have_iface_loop(s, bytes_scan_atom(s, al_wrap((i + 1))), n, depth, 0)
            }
        } else if ((c == 39) || (c == 96) || (c == 44)) {
            if ((hst >= 1) && (hst <= 4)) {
                true
            } else {
                xal_unit_may_have_iface_loop(s, al_wrap((i + 1)), n, depth, 0)
            }
        } else if ((c == 35) && (al_wrap((i + 1)) < n) && (al_at(s, al_wrap((i + 1))) == 40)) {
            if ((hst >= 1) && (hst <= 4)) {
                true
            } else {
                xal_unit_may_have_iface_loop(s, al_wrap((i + 1)), n, depth, 0)
            }
        } else if (c == 40) {
            if (depth == 0) {
                xal_unit_may_have_iface_loop(s, al_wrap((i + 1)), n, 1, 1)
            } else if (hst == 1) {
                true
            } else if (hst == 2) {
                true
            } else if (hst == 3) {
                xal_unit_may_have_iface_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), 4)
            } else if (hst == 4) {
                true
            } else if (hst == 5) {
                xal_unit_may_have_iface_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), 6)
            } else {
                xal_unit_may_have_iface_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), 0)
            }
        } else if (c == 41) {
            if (depth <= 0) {
                true
            } else if ((depth == 2) && (hst == 4)) {
                xal_unit_may_have_iface_loop(s, al_wrap((i + 1)), n, 1, 5)
            } else if (depth == 1) {
                xal_unit_may_have_iface_loop(s, al_wrap((i + 1)), n, 0, 0)
            } else {
                xal_unit_may_have_iface_loop(s, al_wrap((i + 1)), n, al_wrap((depth - 1)), 0)
            }
        } else {
            let e = bytes_scan_atom(s, al_wrap((i + 1)));
            if (((c == 100) || (c == 68)) && al_truthy(&(xal_mac_match_at_p(s, i, n)))) {
                true
            } else if ((al_wrap((e - i)) == 6) &&
                ((c == 118) || (c == 86)) &&
                (string_downcase((&s[i..e] /* approximate: byte-string sub, panics off a UTF-8 boundary */)) == "values")) {
                true
            } else if (hst == 1) {
                let tok = string_downcase((&s[i..e] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
                if al_truthy(&(xal_iface_head_kw_p(tok))) {
                    true
                } else if ((tok == "def") || (tok == "defun")) {
                    xal_unit_may_have_iface_loop(s, e, n, depth, 2)
                } else {
                    xal_unit_may_have_iface_loop(s, e, n, depth, 0)
                }
            } else if (hst == 2) {
                xal_unit_may_have_iface_loop(s, e, n, depth, 3)
            } else if (hst == 3) {
                if (string_downcase((&s[i..e] /* approximate: byte-string sub, panics off a UTF-8 boundary */)) == "nil") {
                    xal_unit_may_have_iface_loop(s, e, n, depth, 5)
                } else {
                    true
                }
            } else if (hst == 4) {
                if (c == 33) {
                    true
                } else {
                    xal_unit_may_have_iface_loop(s, e, n, depth, 4)
                }
            } else if (hst == 5) {
                if (((al_wrap((e - i)) == 2) && (c == 45) && (al_at(s, al_wrap((i + 1))) == 62)) ||
                    ((c == 33) && (al_wrap((e - i)) >= 2))) {
                    true
                } else {
                    xal_unit_may_have_iface_loop(s, e, n, depth, 0)
                }
            } else if (hst == 6) {
                if ((c == 33) && (al_wrap((e - i)) >= 2)) {
                    true
                } else {
                    xal_unit_may_have_iface_loop(s, e, n, depth, 0)
                }
            } else {
                xal_unit_may_have_iface_loop(s, e, n, depth, 0)
            }
        }
    }
}

/// Conservative fast check deciding whether a unit's source may have a non-empty XIF1 interface.
pub fn xal_unit_may_have_iface_p(src: Val) -> bool {
    if src.is_none() {
        true
    } else {
        let n = src.len();
        xal_unit_may_have_iface_loop(src, xal_skip_shebang(src, n), n, 0, 0)
    }
}

/// Append a length-prefixed token onto the XIF header fingerprint accumulator.
pub fn xal_xif_push_tok(acc: Val, tok: Val) -> Val {
    cons(tok, cons(bytes_u32(tok.len()), acc))
}

/// Advance the interface header state at a list opener.
// local
fn xal_iface_hdr_open(s: String, i: i64, n: i64, depth: i64, bdepth: i64, mode: i64, may_if: bool, acc: Vec<String>) -> Val {
    if (depth == bdepth) {
        xal_iface_hdr_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), bdepth, 1, may_if, acc)
    } else if ((mode == 1) || (mode == 3) || (mode == 12) || (mode == 13)) {
        (None, true)
    } else if (mode == 4) {
        xal_iface_hdr_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), bdepth, 12, true, xal_xif_push_tok(acc, "("))
    } else if (mode == 2) {
        xal_iface_hdr_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), bdepth, 2, may_if, xal_xif_push_tok(acc, "("))
    } else if (mode == 5) {
        xal_iface_hdr_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), bdepth, 6, may_if, xal_xif_push_tok(acc, "("))
    } else if (mode == 6) {
        xal_iface_hdr_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), bdepth, 6, true, xal_xif_push_tok(acc, "("))
    } else if ((mode == 7) || (mode == 10)) {
        xal_iface_hdr_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), bdepth, 11, may_if, acc)
    } else if ((mode == 8) || (mode == 9)) {
        xal_iface_hdr_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), bdepth, 9, true, xal_xif_push_tok(acc, "("))
    } else {
        xal_iface_hdr_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), bdepth, 0, may_if, acc)
    }
}

/// Close a list and finalize completed module, type or capability header tokens.
// local
fn xal_iface_hdr_close(s: String, i: i64, n: i64, depth: i64, bdepth: i64, mode: i64, may_if: bool, acc: Vec<String>) -> Val {
    if (depth <= 0) {
        (None, true)
    } else if ((depth == 1) && (bdepth == 1)) {
        xal_iface_hdr_loop(s, al_wrap((i + 1)), n, 0, 0, 0, may_if, xal_xif_push_tok(acc, ")mod"))
    } else if ((mode == 1) || (mode == 3) || (mode == 4) || (mode == 5) || (mode == 8)) {
        (None, true)
    } else if (mode == 12) {
        let nd = al_wrap((depth - 1));
        if (nd == al_wrap((bdepth + 1))) {
            xal_iface_hdr_loop(s, al_wrap((i + 1)), n, nd, bdepth, 5, true, xal_xif_push_tok(acc, ")"))
        } else {
            (None, true)
        }
    } else if (mode == 13) {
        let nd = al_wrap((depth - 1));
        if (nd == al_wrap((bdepth + 1))) {
            xal_iface_hdr_loop(s, al_wrap((i + 1)), n, nd, bdepth, 0, true, xal_xif_push_tok(acc, ")!cap"))
        } else {
            (None, true)
        }
    } else if (mode == 2) {
        let nd = al_wrap((depth - 1));
        xal_iface_hdr_loop(s, al_wrap((i + 1)), n, nd, bdepth, (if (nd == bdepth) { 0 } else { 2 }), may_if, xal_xif_push_tok(acc, ")"))
    } else if (mode == 6) {
        let nd = al_wrap((depth - 1));
        if (nd == al_wrap((bdepth + 1))) {
            xal_iface_hdr_loop(s, al_wrap((i + 1)), n, nd, bdepth, 7, may_if, xal_xif_push_tok(acc, ")"))
        } else {
            xal_iface_hdr_loop(s, al_wrap((i + 1)), n, nd, bdepth, 6, may_if, xal_xif_push_tok(acc, ")"))
        }
    } else if (mode == 9) {
        let nd = al_wrap((depth - 1));
        if (nd == al_wrap((bdepth + 1))) {
            xal_iface_hdr_loop(s, al_wrap((i + 1)), n, nd, bdepth, 10, may_if, xal_xif_push_tok(acc, ")"))
        } else {
            xal_iface_hdr_loop(s, al_wrap((i + 1)), n, nd, bdepth, 9, may_if, xal_xif_push_tok(acc, ")"))
        }
    } else {
        xal_iface_hdr_loop(s, al_wrap((i + 1)), n, al_wrap((depth - 1)), bdepth, 0, may_if, acc)
    }
}

/// Record interface-relevant atoms, or give up the fast key when a token needs the full reader.
// local
fn xal_iface_hdr_atom(s: String, i: i64, n: i64, depth: i64, bdepth: i64, mode: i64, may_if: bool, acc: Vec<String>, c: i64) -> Val {
    let e = xal_prescan_atom_end(s, i, n);
    if ((e < n) &&
        ((al_at(s, e) == 124) ||
            (al_at(s, e) == 92) ||
            ((al_at(s, e) < 32) && (!((al_at(s, e) == 9) || (al_at(s, e) == 10) || (al_at(s, e) == 13)))))) {
        (None, true)
    } else if (((c == 100) || (c == 68)) && al_truthy(&(xal_mac_match_at_p(s, i, n)))) {
        (None, true)
    } else if ((al_wrap((e - i)) == 6) &&
        ((c == 118) || (c == 86)) &&
        (string_downcase((&s[i..e] /* approximate: byte-string sub, panics off a UTF-8 boundary */)) == "values")) {
        (None, true)
    } else if (depth == bdepth) {
        xal_iface_hdr_loop(s, e, n, depth, bdepth, 0, may_if, acc)
    } else if (mode == 1) {
        let tok = string_downcase((&s[i..e] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
        if (tok == "defmacro") {
            (None, true)
        } else if ((tok == "struct") ||
            (tok == "defstruct") ||
            (tok == "newtype") ||
            (tok == "data") ||
            (tok == "type") ||
            (tok == "export") ||
            (tok == "import") ||
            (tok == "extern-c") ||
            (tok == "export-c") ||
            (tok == "trait") ||
            (tok == "impl")) {
            xal_iface_hdr_loop(s, e, n, depth, bdepth, 2, true, xal_xif_push_tok(xal_xif_push_tok(acc, "("), tok))
        } else if (tok == "module") {
            if (bdepth > 0) {
                (None, true)
            } else {
                xal_iface_hdr_loop(s, e, n, depth, bdepth, 3, true, xal_xif_push_tok(xal_xif_push_tok(acc, "("), tok))
            }
        } else if ((tok == "def") || (tok == "defun")) {
            xal_iface_hdr_loop(s, e, n, depth, bdepth, 4, may_if, xal_xif_push_tok(xal_xif_push_tok(acc, "("), "def"))
        } else {
            xal_iface_hdr_loop(s, e, n, depth, bdepth, 0, may_if, acc)
        }
    } else if (mode == 2) {
        xal_iface_hdr_loop(s, e, n, depth, bdepth, 2, may_if, xal_xif_push_tok(acc, string_downcase((&s[i..e] /* approximate: byte-string sub, panics off a UTF-8 boundary */))))
    } else if (mode == 3) {
        xal_iface_hdr_loop(s, e, n, depth, 1, 0, true, xal_xif_push_tok(acc, string_downcase((&s[i..e] /* approximate: byte-string sub, panics off a UTF-8 boundary */))))
    } else if (mode == 4) {
        xal_iface_hdr_loop(s, e, n, depth, bdepth, 5, may_if, xal_xif_push_tok(acc, string_downcase((&s[i..e] /* approximate: byte-string sub, panics off a UTF-8 boundary */))))
    } else if (mode == 5) {
        let tok = string_downcase((&s[i..e] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
        if (tok == "nil") {
            xal_iface_hdr_loop(s, e, n, depth, bdepth, 7, may_if, xal_xif_push_tok(acc, "nil"))
        } else {
            (None, true)
        }
    } else if (mode == 6) {
        let ptok = string_downcase((&s[i..e] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
        xal_iface_hdr_loop(s, e, n, depth, bdepth, 6, (if al_truthy(&(may_if)) { may_if } else { ((c == 33) || (ptok == "&rest")) }), xal_xif_push_tok(acc, ptok))
    } else if (mode == 7) {
        if ((al_wrap((e - i)) == 2) && (c == 45) && (al_at(s, al_wrap((i + 1))) == 62)) {
            xal_iface_hdr_loop(s, e, n, depth, bdepth, 8, true, xal_xif_push_tok(acc, "->"))
        } else if ((c == 33) && (al_wrap((e - i)) >= 2)) {
            xal_iface_hdr_loop(s, e, n, depth, bdepth, 0, true, xal_xif_push_tok(acc, concat("!cap:", string_downcase((&s[i..e] /* approximate: byte-string sub, panics off a UTF-8 boundary */)))))
        } else {
            xal_iface_hdr_loop(s, e, n, depth, bdepth, 0, may_if, acc)
        }
    } else if (mode == 8) {
        xal_iface_hdr_loop(s, e, n, depth, bdepth, 10, true, xal_xif_push_tok(acc, string_downcase((&s[i..e] /* approximate: byte-string sub, panics off a UTF-8 boundary */))))
    } else if (mode == 9) {
        xal_iface_hdr_loop(s, e, n, depth, bdepth, 9, true, xal_xif_push_tok(acc, string_downcase((&s[i..e] /* approximate: byte-string sub, panics off a UTF-8 boundary */))))
    } else if (mode == 10) {
        if ((c == 33) && (al_wrap((e - i)) >= 2)) {
            xal_iface_hdr_loop(s, e, n, depth, bdepth, 0, true, xal_xif_push_tok(acc, concat("!cap:", string_downcase((&s[i..e] /* approximate: byte-string sub, panics off a UTF-8 boundary */)))))
        } else {
            xal_iface_hdr_loop(s, e, n, depth, bdepth, 0, may_if, acc)
        }
    } else if (mode == 11) {
        if ((c == 33) && (al_wrap((e - i)) >= 2)) {
            xal_iface_hdr_loop(s, e, n, depth, bdepth, 13, true, xal_xif_push_tok(xal_xif_push_tok(acc, "(!cap"), string_downcase((&s[i..e] /* approximate: byte-string sub, panics off a UTF-8 boundary */))))
        } else {
            xal_iface_hdr_loop(s, e, n, depth, bdepth, 0, may_if, acc)
        }
    } else if (mode == 12) {
        xal_iface_hdr_loop(s, e, n, depth, bdepth, 12, true, xal_xif_push_tok(acc, string_downcase((&s[i..e] /* approximate: byte-string sub, panics off a UTF-8 boundary */))))
    } else if (mode == 13) {
        xal_iface_hdr_loop(s, e, n, depth, bdepth, 13, true, xal_xif_push_tok(acc, string_downcase((&s[i..e] /* approximate: byte-string sub, panics off a UTF-8 boundary */))))
    } else {
        xal_iface_hdr_loop(s, e, n, depth, bdepth, 0, may_if, acc)
    }
}

/// Single-pass conservative scanner hashing only XIF-relevant forms (struct/defstruct/data/type/module/export/import + def/defun headers & caps),
/// skipping function bodies and comments while failing closed to full-h16 on defmacro, |...|, escapes, control bytes, or unusual syntax.
/// A bare `&rest` parameter marker counts as interface, even with no typed parameter and no return type: the
/// marker is what tells a dependent unit to pack its call sites, so a unit that gains or loses one must
/// produce a different header key instead of being written off as interface-free.
/// Modes: 0=skip body, 1=form head at bdepth+1, 2=record full decl form, 3=module name, 4=def header start, 5=def params start,
/// 6=def params body, 7=after def params (expect -> or !cap or skip), 8=return-type start, 9=return-type list body,
/// 10=after return-type (expect !cap or skip), 11=tentative cap list start, 12=generic def header body, 13=cap list body.
pub fn xal_iface_hdr_loop(s: Val, i: Val, n: Val, depth: Val, bdepth: Val, mode: Val, may_if: Val, acc: Val) -> Val {
    if (i >= n) {
        if ((depth == 0) && (bdepth == 0)) {
            ((if al_truthy(&(may_if)) { xal_hash16(bytes_concat(reverse(acc))) } else { "" }), may_if)
        } else {
            (None, true)
        }
    } else {
        let c = al_at(s, i);
        if ((c == 32) || (c == 10) || (c == 9) || (c == 13)) {
            xal_iface_hdr_loop(s, bytes_skip_ws(s, al_wrap((i + 1))), n, depth, bdepth, mode, may_if, acc)
        } else if (c < 32) {
            (None, true)
        } else if (c == 59) {
            let nl = bytes_find_byte(s, al_wrap((i + 1)), 10);
            xal_iface_hdr_loop(s, (if (nl < 0) { n } else { al_wrap((nl + 1)) }), n, depth, bdepth, mode, may_if, acc)
        } else if ((c == 124) || (c == 92)) {
            (None, true)
        } else if (c == 34) {
            let ni = xal_mac_skip_str(s, al_wrap((i + 1)), n);
            if (depth == bdepth) {
                (None, true)
            } else if ((mode == 1) || (mode == 3) || (mode == 4) || (mode == 5) || (mode == 12) || (mode == 13)) {
                (None, true)
            } else if ((mode == 2) || (mode == 6) || (mode == 9)) {
                xal_iface_hdr_loop(s, ni, n, depth, bdepth, mode, may_if, xal_xif_push_tok(acc, (&s[i..ni] /* approximate: byte-string sub, panics off a UTF-8 boundary */)))
            } else if (mode == 8) {
                xal_iface_hdr_loop(s, ni, n, depth, bdepth, 10, true, xal_xif_push_tok(acc, (&s[i..ni] /* approximate: byte-string sub, panics off a UTF-8 boundary */)))
            } else {
                xal_iface_hdr_loop(s, ni, n, depth, bdepth, 0, may_if, acc)
            }
        } else if ((c == 39) || (c == 96) || (c == 44)) {
            if (depth == bdepth) {
                (None, true)
            } else if ((mode == 1) ||
                (mode == 3) ||
                (mode == 4) ||
                (mode == 5) ||
                (mode == 8) ||
                (mode == 12) ||
                (mode == 13)) {
                (None, true)
            } else if ((mode == 2) || (mode == 6) || (mode == 9)) {
                let ni = if ((c == 44) && (al_wrap((i + 1)) < n) && (al_at(s, al_wrap((i + 1))) == 64)) {
                    al_wrap((i + 2))
                } else {
                    al_wrap((i + 1))
                };
                xal_iface_hdr_loop(s, ni, n, depth, bdepth, mode, may_if, xal_xif_push_tok(acc, (&s[i..ni] /* approximate: byte-string sub, panics off a UTF-8 boundary */)))
            } else {
                xal_iface_hdr_loop(s, al_wrap((i + 1)), n, depth, bdepth, 0, may_if, acc)
            }
        } else if ((c == 35) && (al_wrap((i + 1)) < n) && (al_at(s, al_wrap((i + 1))) == 40)) {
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
                (None, true)
            } else {
                xal_iface_hdr_loop(s, al_wrap((i + 1)), n, depth, bdepth, 0, may_if, acc)
            }
        } else if (c == 40) {
            xal_iface_hdr_open(s, i, n, depth, bdepth, mode, may_if, acc)
        } else if (c == 41) {
            xal_iface_hdr_close(s, i, n, depth, bdepth, mode, may_if, acc)
        } else {
            xal_iface_hdr_atom(s, i, n, depth, bdepth, mode, may_if, acc, c)
        }
    }
}

/// Compute a conservative XIF1 header cache key (falling back to full-h16 on defmacro/escapes) plus may-have-iface flag.
pub fn xal_iface_header_key(src: Val, full_h16: Val) -> Val {
    if src.is_none() {
        (full_h16, true)
    } else {
        let n = src.len();
        let (hdr_h16, may_if) = xal_iface_hdr_loop(src, xal_skip_shebang(src, n), n, 0, 0, 0, None, None);
        if (!al_truthy(&(may_if))) {
            ("", None)
        } else if hdr_h16.is_none() {
            (full_h16, true)
        } else {
            (hdr_h16, true)
        }
    }
}

/// Probe HMAC-authenticated .xif interface files (using header-key to skip body-only edits and keeping hit bytes) and enqueue 'iface' jobs for misses.
// !caps: (!fs-ro !try)
pub fn xal_xif_collect_loop_with(orig_paths: Val, paths: Val, hashes: Val, sizes: Val, idx: Val, comp_key: Val, cache_dir: Val, compiler_bin: Val, secret: Val, src_map: Val, jobs_rev: Val, out_rev: Val) -> Val {
    if paths.is_none() {
        (reverse(jobs_rev), reverse(out_rev))
    } else {
        let p = head(paths);
        let h16 = head(hashes);
        let cached_src = (if al_truthy(&(src_map)) { src_map.get(idx) } else { None });
        let src = (if al_truthy(&(cached_src)) { cached_src } else { xal_read_matching_source(p, h16) });
        let (xif_key, may_if) = xal_iface_header_key(src, h16);
        if ((!src.is_none()) && (!al_truthy(&(may_if)))) {
            xal_xif_collect_loop_with(tail(orig_paths), tail(paths), tail(hashes), tail(sizes), al_wrap((idx + 1)), comp_key, cache_dir, compiler_bin, secret, src_map, jobs_rev, cons(None, out_rev))
        } else {
            let xp = xal_xif_path(cache_dir, comp_key, xif_key);
            let txt = xal_read_authentic(secret, xp);
            if al_truthy(&(txt)) {
                xal_xif_collect_loop_with(tail(orig_paths), tail(paths), tail(hashes), tail(sizes), al_wrap((idx + 1)), comp_key, cache_dir, compiler_bin, secret, src_map, jobs_rev, cons(cons(sym("hit"), txt), out_rev))
            } else {
                let job = vec![
                    sym("iface"),
                    compiler_bin,
                    p,
                    None,
                    vec![cache_dir, idx, h16, head(orig_paths)],
                    xp,
                    head(sizes),
                    secret
                ];
                xal_xif_collect_loop_with(tail(orig_paths), tail(paths), tail(hashes), tail(sizes), al_wrap((idx + 1)), comp_key, cache_dir, compiler_bin, secret, src_map, cons(job, jobs_rev), cons(cons(sym("miss"), xp), out_rev))
            }
        }
    }
}

/// Authenticate and parse every unit's .xif interface file (reusing already-authenticated hit bytes) into an index->interface map.
// !caps: (!fs-ro !try)
pub fn xal_xif_load_all(xps: Val, secret: Val, idx: Val, acc: Val) -> Val {
    if xps.is_none() {
        (acc, None)
    } else {
        let xp = head(xps);
        if xp.is_none() {
            xal_xif_load_all(tail(xps), secret, al_wrap((idx + 1)), map_put(acc, idx, vec![None, None, None]))
        } else if (pairp(xp) && al_eq(head(xp), sym("hit"))) {
            let (rec, perr) = xal_xif_parse(tail(xp));
            if al_truthy(&(perr)) {
                (None, concat(perr, ": cached interface"))
            } else {
                xal_xif_load_all(tail(xps), secret, al_wrap((idx + 1)), map_put(acc, idx, rec))
            }
        } else {
            let path = (if pairp(xp) { tail(xp) } else { xp });
            let txt = xal_read_authentic(secret, path);
            if txt.is_none() {
                (None, concat("Cannot read module interface: ", path))
            } else {
                let (rec, perr) = xal_xif_parse(txt);
                if al_truthy(&(perr)) {
                    (None, concat(perr, ": ", path))
                } else {
                    xal_xif_load_all(tail(xps), secret, al_wrap((idx + 1)), map_put(acc, idx, rec))
                }
            }
        }
    }
}

/// Test whether `s` occurs in a list of strings (used to skip a generic struct/data's own type parameters).
pub fn xal_xif_str_in_list(s: String, xs: Val) -> bool {
    if (!pairp(xs)) {
        None
    } else if (stringp(head(xs)) && (s == head(xs))) {
        true
    } else {
        xal_xif_str_in_list(s, tail(xs))
    }
}

/// Test whether trigger owner list `idxs` includes any sibling unit index other than `self`.
pub fn xal_xif_has_sib_idx(idxs: XalIntlist, self_: i64) -> bool {
    if idxs.is_none() {
        None
    } else if (!(head(idxs) == self_)) {
        true
    } else {
        xal_xif_has_sib_idx(tail(idxs), self_)
    }
}

/// Test whether any non-type-parameter symbol in `syms` triggers a sibling unit's metas in `tmap`.
pub fn xal_xif_syms_hit_sib(syms: XalStrlist, tparams: Val, self_: i64, tmap: HashMap<String, XalIntlist>) -> bool {
    if syms.is_none() {
        None
    } else {
        let tok = head(syms);
        if ((!(al_truthy(&(xal_xif_str_in_list(tok, tparams))))) &&
            al_truthy(&(xal_xif_has_sib_idx(xal_xif_trig_idxs(tok, tmap), self_)))) {
            true
        } else {
            xal_xif_syms_hit_sib(tail(syms), tparams, self_, tmap)
        }
    }
}

/// Find the byte index of the last `/` in `s` (or -1 when absent) to derive generated constructor names.
pub fn xal_xif_last_slash(s: String, i: i64, n: i64, last: i64) -> i64 {
    if (i >= n) {
        last
    } else {
        xal_xif_last_slash(s, al_wrap((i + 1)), n, (if (al_at(s, i) == 47) { i } else { last }))
    }
}

/// Derive the generated constructor name (`make-<s>` or `<mod>/make-<s>`) for struct name `nstr`.
pub fn xal_xif_struct_ctor_name(nstr: String) -> String {
    let sl = xal_xif_last_slash(nstr, 0, nstr.len(), -1);
    if (sl < 0) {
        concat("make-", nstr)
    } else {
        concat((&nstr[0..al_wrap((sl + 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */), "make-", (&nstr[al_wrap((sl + 1))..nstr.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    }
}

/// Find the 2-arity constructor stub text for `ctor` in a unit's parsed XIF1 `S` records, or nil.
pub fn xal_xif_find_ctor2_stub(sigs: XalVeclist, ctor: String) -> Val {
    if sigs.is_none() {
        None
    } else {
        let sg = head(sigs);
        if ((al_at(sg, 0) == ctor) && (al_at(sg, 1) == 2)) {
            al_at(sg, 2)
        } else {
            xal_xif_find_ctor2_stub(tail(sigs), ctor)
        }
    }
}

/// Detect a 1-field struct `(struct S (x T))` that phase 1 misparsed as 2 untyped fields because `T` is a sibling type:
/// its generated 2-arg constructor stub `(def make-s (x t) ...)` carries the candidate type name `t` as its 2nd param.
pub fn xal_xif_one_field_hit_sib(nstr: String, sigs: XalVeclist, tparams: Val, self_: i64, tmap: HashMap<String, XalIntlist>) -> bool {
    let stub = xal_xif_find_ctor2_stub(sigs, xal_xif_struct_ctor_name(nstr));
    if stub.is_none() {
        None
    } else {
        let r = try_parse_lisp(stub);
        if (!(al_eq(al_at(r, 0), sym("ok")))) {
            None
        } else {
            let fs = al_at(r, 1);
            let f = (if pairp(fs) { head(fs) } else { None });
            let ps = (if (pairp(f) && pairp(tail(f)) && pairp(tail(tail(f)))) { nth(2, f) } else { None });
            let p2 = (if (pairp(ps) && pairp(tail(ps))) { head(tail(ps)) } else { None });
            if (symbolp(p2) && (!p2.is_none())) {
                let tok = string_downcase(p2.to_string());
                if (!(al_truthy(&(xal_xif_str_in_list(tok, tparams))))) {
                    xal_xif_has_sib_idx(xal_xif_trig_idxs(tok, tmap), self_)
                } else {
                    None
                }
            } else {
                None
            }
        }
    }
}

/// Test whether one `__xa_struct_meta` or `__xa_data_meta` string references any sibling meta trigger in `tmap`.
pub fn xal_xif_sd_meta_needs_p(m: String, sigs: XalVeclist, self_: i64, tmap: HashMap<String, XalIntlist>) -> bool {
    if al_truthy(&(string_eq_at(m, 0, "(__xa_struct_meta"))) {
        let r = try_parse_lisp(m);
        if (!(al_eq(al_at(r, 0), sym("ok")))) {
            true
        } else {
            let fs = al_at(r, 1);
            let f = (if pairp(fs) { head(fs) } else { None });
            let nstr = (if (pairp(f) && pairp(tail(f)) && stringp(nth(1, f))) { nth(1, f) } else { "" });
            let nf = (if (pairp(f) && pairp(tail(tail(f))) && numberp(nth(2, f))) { nth(2, f) } else { 0 });
            let ftypes = (if (pairp(f) && pairp(tail(tail(tail(f))))) { nth(3, f) } else { None });
            let rawftypes = (if (pairp(f) && pairp(tail(tail(tail(tail(tail(f))))))) { nth(5, f) } else { None });
            let tparams = (if (pairp(f) && pairp(tail(tail(tail(tail(tail(tail(f)))))))) { nth(6, f) } else { None });
            if al_truthy(&(xal_xif_syms_hit_sib(xal_xif_syms_loop(vec![rawftypes], None), tparams, self_, tmap))) {
                true
            } else {
                if (nf == 2) {
                    if (ftypes == vec![0, 0]) {
                        if (rawftypes == vec![0, 0]) {
                            xal_xif_one_field_hit_sib(nstr, sigs, tparams, self_, tmap)
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            }
        }
    } else if al_truthy(&(string_eq_at(m, 0, "(__xa_data_meta"))) {
        let r = try_parse_lisp(m);
        if (!(al_eq(al_at(r, 0), sym("ok")))) {
            true
        } else {
            let fs = al_at(r, 1);
            let f = (if pairp(fs) { head(fs) } else { None });
            let tparams = (if (pairp(f) && pairp(tail(tail(tail(tail(tail(f))))))) { nth(5, f) } else { None });
            let rawvars = (if (pairp(f) && pairp(tail(tail(tail(tail(tail(tail(f)))))))) { nth(6, f) } else { None });
            xal_xif_syms_hit_sib(xal_xif_syms_loop(vec![rawvars], None), tparams, self_, tmap)
        }
    } else {
        None
    }
}

/// Scan a unit's phase-1 metas to decide whether any own struct/data meta depends on a sibling meta trigger.
pub fn xal_xif_sd_needs_refine_loop(metas: XalStrlist, sigs: XalVeclist, self_: i64, tmap: HashMap<String, XalIntlist>) -> bool {
    if metas.is_none() {
        None
    } else if al_truthy(&(xal_xif_sd_meta_needs_p(head(metas), sigs, self_, tmap))) {
        true
    } else {
        xal_xif_sd_needs_refine_loop(tail(metas), sigs, self_, tmap)
    }
}

/// Gate interface phase 2: true only when unit `self` defines a struct/data whose field types mention a sibling trigger.
pub fn xal_xif_sd_needs_refine_p(self_: i64, rec: Vec<Val>, ictx: Vec<Val>) -> bool {
    xal_xif_sd_needs_refine_loop(al_at(rec, 1), al_at(rec, 2), self_, al_at(ictx, 1))
}

/// Polynomial ADT name hash mod 100000 seeded with 7, mirroring the compiler's xa-data-str-hash over the name bytes.
pub fn xal_dbase_hash(s: String, i: i64, n: i64, acc: i64) -> i64 {
    if (i >= n) {
        acc
    } else {
        xal_dbase_hash(s, al_wrap((i + 1)), n, al_mod(al_wrap((al_wrap((acc * 31)) + al_at(s, i))), 100000))
    }
}

/// First free 64-tag slot base at or after hash slot `h` (wrapping), mirroring xa-data-alloc-base-loop; -1 if exhausted.
pub fn xal_dbase_alloc(h: i64, cnt: i64, taken: XalIdxset) -> i64 {
    if (cnt >= 100000) {
        -1
    } else {
        let base = al_wrap((1000 + al_wrap((h * 64))));
        if taken.contains_key(base) {
            xal_dbase_alloc(al_mod(al_wrap((h + 1)), 100000), al_wrap((cnt + 1)), taken)
        } else {
            base
        }
    }
}

/// (name . base) of an XIF1 `__xa_data_meta` or private `__xa_data_base` metadata text, or nil for any other meta.
pub fn xal_dbase_meta_nb(m: String) -> Val {
    if (!(al_truthy(&(string_eq_at(m, 0, "(__xa_data_meta"))) ||
        al_truthy(&(string_eq_at(m, 0, "(__xa_data_base"))))) {
        None
    } else {
        let r = try_parse_lisp(m);
        if (!(al_eq(al_at(r, 0), sym("ok")))) {
            None
        } else {
            let fs = al_at(r, 1);
            let f = (if pairp(fs) { head(fs) } else { None });
            if (pairp(f) && pairp(tail(f)) && pairp(tail(tail(f))) && stringp(nth(1, f)) && numberp(nth(2, f))) {
                cons(nth(1, f), nth(2, f))
            } else {
                None
            }
        }
    }
}

/// Allocate one unit's data metas (declaration order) against the bases already taken; returns
/// (vec taken pin-items-rev mismatch) where mismatch is true when any allocated base differs from the interface's.
pub fn xal_dbase_unit(metas: XalStrlist, taken: XalIdxset, items: XalStrlist, mismatch: bool) -> Vec<Val> {
    if metas.is_none() {
        vec![taken, items, mismatch]
    } else {
        let nb = xal_dbase_meta_nb(head(metas));
        if nb.is_none() {
            xal_dbase_unit(tail(metas), taken, items, mismatch)
        } else {
            let nm = string_downcase(head(nb));
            let cb = xal_dbase_alloc(xal_dbase_hash(nm, 0, nm.len(), 7), 0, taken);
            xal_dbase_unit(tail(metas), map_put(taken, cb, true), cons(concat("(xif-meta (__xa_data_base ", format_sexp(nm), " ", cb.to_string(), "))"), items), (if al_truthy(&(mismatch)) { mismatch } else { (!(cb == tail(nb))) }))
        }
    }
}

/// Replay the whole-program tag-base allocation over units 0..n-1 in manifest order; a unit whose isolated interface
/// bases differ gets pins for ALL its data types.
pub fn xal_dbase_pins_loop(i: i64, n: i64, imap: XalIdxvecmap, taken: XalIdxset, pins: XalIdxstrmap) -> XalIdxstrmap {
    if (i >= n) {
        pins
    } else {
        let rec = imap.get(i);
        let r = xal_dbase_unit((if rec.is_none() { None } else { al_at(rec, 1) }), taken, None, None);
        xal_dbase_pins_loop(al_wrap((i + 1)), n, imap, al_at(r, 0), if al_truthy(&(al_at(r, 2))) {
            map_put(pins, i, string_join(reverse(al_at(r, 1)), " "))
        } else {
            pins
        })
    }
}

/// Unit index -> space-joined `(xif-meta (__xa_data_base ...))` pin items for every unit whose phase-1 interface bases
/// are not the whole-program ones (empty map in the common no-collision case).
pub fn xal_dbase_pins(imap: XalIdxvecmap, n: i64) -> XalIdxstrmap {
    xal_dbase_pins_loop(0, n, imap, HashMap::new(), HashMap::new())
}

/// Splice pin items into a "(item ...)\n" interface item list (creating the list when it is empty).
pub fn xal_xif_items_with_pins(txt: String, pin: String) -> String {
    if (pin.len() == 0) {
        txt
    } else if (txt.len() == 0) {
        concat("(", pin, ")\n")
    } else {
        concat((&txt[0..al_wrap((txt.len() - 2))] /* approximate: byte-string sub, panics off a UTF-8 boundary */), " ", pin, ")\n")
    }
}

/// Interface context extended with the unit index -> pin items map (slot 5) for object compiles.
pub fn xal_xif_with_pins(ictx: Vec<Val>, pins: XalIdxstrmap) -> Vec<Val> {
    vec![
        al_at(ictx, 0),
        al_at(ictx, 1),
        al_at(ictx, 2),
        al_at(ictx, 3),
        al_at(ictx, 4),
        pins,
        al_vec_get_or(ictx, 6, None)
    ]
}

/// Pin items of unit `idx` from an interface context ("" when the context carries none).
pub fn xal_xif_pin_for(ictx: Vec<Val>, idx: i64) -> String {
    let pm = al_vec_get_or(ictx, 5, None);
    if pm.is_none() {
        ""
    } else {
        al_map_get_or(pm, idx, "")
    }
}

/// Plan one interface re-derivation round. Mode 'pin re-derives every pinned unit from its pins alone (its isolated
/// phase-1 interface with whole-program ADT tag bases, never sibling metas); mode 'rest re-derives every unit whose
/// struct/data metas reference a sibling trigger or that imports sibling modules and publishes an interface, skipping
/// units whose effective item string is unchanged from `prev-items`. Returns (values jobs plan next-prev-items).
// !caps: (!fs-ro !try)
pub fn xal_xif_refine_plan(idx: Val, mode: Val, pins: Val, imap: Val, ictx: Val, sums: Val, orig_paths: Val, paths: Val, hashes: Val, sizes: Val, comp_key: Val, cache_dir: Val, compiler_bin: Val, secret: Val, src_map: Val, prev_items: Val, jobs: Val, plan: Val) -> Val {
    if paths.is_none() {
        (reverse(jobs), reverse(plan), prev_items)
    } else {
        let rec = imap.get(idx);
        let sum_2 = head(sums);
        let pin = al_map_get_or(pins, idx, "");
        let has_iface = if al_truthy(&(rec)) {
            ((!(al_at(rec, 1)).is_none()) || (!(al_at(rec, 2)).is_none()))
        } else {
            None
        };
        let needs_sib = if (!(al_eq(mode, sym("pin")))) {
            if al_truthy(&(rec)) {
                al_or(
                    xal_xif_sd_needs_refine_p(idx, rec, ictx),
                    || al_or(
                        xal_t21a_needs_refine_p(idx, rec, ictx),
                        || al_or(
                            (if al_truthy(&(has_iface)) { ((al_at(sum_2, 6)).len() > 0) } else { None }),
                            || xal_xif_tgen_retry_p(al_at(rec, 1))
                        )
                    )
                )
            } else {
                None
            }
        } else {
            None
        };
        let sib = if al_truthy(&(needs_sib)) {
            xal_xif_meta_text_refine(idx, al_at(sum_2, 5), al_at(sum_2, 10), al_at(sum_2, 6), ictx)
        } else {
            ""
        };
        let items = (if al_eq(mode, sym("pin")) { xal_xif_items_with_pins("", pin) } else { (if (sib.len() == 0) { "" } else { xal_xif_items_with_pins(sib, pin) }) });
        let unchanged = (
            (!(al_eq(mode, sym("pin")))) &&
            ((items.len() > 0) && (al_map_get_or(prev_items, idx, "") == items))
        );
        if ((items.len() == 0) || al_truthy(&(unchanged))) {
            xal_xif_refine_plan(al_wrap((idx + 1)), mode, pins, imap, ictx, tail(sums), tail(orig_paths), tail(paths), tail(hashes), tail(sizes), comp_key, cache_dir, compiler_bin, secret, src_map, prev_items, jobs, plan)
        } else {
            let p = head(paths);
            let h16 = head(hashes);
            let cached_src = (if al_truthy(&(src_map)) { src_map.get(idx) } else { None });
            let src = (if al_truthy(&(cached_src)) { cached_src } else { xal_read_matching_source(p, h16) });
            let nprev = (if al_eq(mode, sym("pin")) { prev_items } else { map_put(prev_items, idx, items) });
            let (hkey, _may) = xal_iface_header_key(src, h16);
            let xp = xal_xif_path(cache_dir, comp_key, xal_hash16_multi(vec!["xifr3", hkey, items]));
            let txt = xal_read_authentic(secret, xp);
            if al_truthy(&(txt)) {
                xal_xif_refine_plan(al_wrap((idx + 1)), mode, pins, imap, ictx, tail(sums), tail(orig_paths), tail(paths), tail(hashes), tail(sizes), comp_key, cache_dir, compiler_bin, secret, src_map, nprev, jobs, cons(cons(idx, cons(sym("hit"), txt)), plan))
            } else {
                xal_xif_refine_plan(al_wrap((idx + 1)), mode, pins, imap, ictx, tail(sums), tail(orig_paths), tail(paths), tail(hashes), tail(sizes), comp_key, cache_dir, compiler_bin, secret, src_map, nprev, cons(
                    vec![
                        sym("iface"),
                        compiler_bin,
                        p,
                        items,
                        vec![cache_dir, idx, h16, head(orig_paths)],
                        xp,
                        head(sizes),
                        secret
                    ],
                    jobs
                ), cons(cons(idx, cons(sym("miss"), xp)), plan))
            }
        }
    }
}

/// Whether a unit's interface carries the Wave-T14 `(__xa_tgen_retry)` marker: its templates could not expand without
/// sibling metas, so its interface is re-derived with them like any other sibling-dependent unit.
pub fn xal_xif_tgen_retry_p(metas: XalStrlist) -> bool {
    if metas.is_none() {
        None
    } else if al_truthy(&(string_eq_at(head(metas), 0, "(__xa_tgen_retry"))) {
        true
    } else {
        xal_xif_tgen_retry_p(tail(metas))
    }
}

/// Parse every planned refined interface (authenticating misses just written) into the index->interface map,
/// tracking whether any unit's parsed interface changed.
// !caps: (!fs-ro !try)
pub fn xal_xif_refine_load(plan: Val, imap: Val, secret: Val, changed: Val) -> Val {
    if plan.is_none() {
        (imap, None, changed)
    } else {
        let idx = head(head(plan));
        let ent = tail(head(plan));
        let txt = (if al_eq(head(ent), sym("hit")) { tail(ent) } else { xal_read_authentic(secret, tail(ent)) });
        if txt.is_none() {
            (None, concat("Cannot read refined module interface: ", tail(ent)), None)
        } else {
            let (rec, perr) = xal_xif_parse(txt);
            if al_truthy(&(perr)) {
                (None, concat(perr, ": refined interface"), None)
            } else {
                let old = imap.get(idx);
                xal_xif_refine_load(tail(plan), map_put(imap, idx, rec), secret, (if al_truthy(&(changed)) { changed } else { (!(old == rec)) }))
            }
        }
    }
}

/// Run one planned interface re-derivation round (`mode` 'pin or 'rest) and load its interfaces into `imap`.
// !caps: (!io !fs !exec !actors !try)
pub fn xal_xif_refine_round(mode: Val, pins: Val, imap: Val, ictx: Val, sums: Val, orig_paths: Val, paths: Val, hashes: Val, sizes: Val, comp_key: Val, cache_dir: Val, compiler_bin: Val, secret: Val, src_map: Val, prev_items: Val, nw: Val) -> Val {
    let (jobs, plan, nprev) = xal_xif_refine_plan(0, mode, pins, imap, ictx, sums, orig_paths, paths, hashes, sizes, comp_key, cache_dir, compiler_bin, secret, src_map, prev_items, None, None);
    if plan.is_none() {
        (imap, None, None, nprev)
    } else {
        let jerr = xal_run_compile_jobs(jobs, nw);
        if al_truthy(&(jerr)) {
            (None, jerr, None, nprev)
        } else {
            let (imap2, lerr, changed) = xal_xif_refine_load(plan, imap, secret, None);
            (imap2, lerr, changed, nprev)
        }
    }
}

/// Fixed-point sibling-interface refinement loop converging multi-hop cross-unit imports and alias chains; fails closed if max-rounds is reached while still changing.
// !caps: (!io !fs !exec !actors !try)
pub fn xal_xif_refine_fp(round: Val, max_rounds: Val, pins: Val, imap: Val, ictx: Val, sums: Val, orig_paths: Val, paths: Val, hashes: Val, sizes: Val, comp_key: Val, cache_dir: Val, compiler_bin: Val, secret: Val, src_map: Val, prev_items: Val, nw: Val) -> Val {
    if (round >= max_rounds) {
        (None, concat("Link error: XIF1 interface refinement did not converge within ", max_rounds.to_string(), " rounds"))
    } else {
        let (imap1, err, changed, nprev) = xal_xif_refine_round(sym("rest"), pins, imap, ictx, sums, orig_paths, paths, hashes, sizes, comp_key, cache_dir, compiler_bin, secret, src_map, prev_items, nw);
        if al_truthy(&(err)) {
            (None, err)
        } else if (!al_truthy(&(changed))) {
            (imap1, None)
        } else {
            xal_xif_refine_fp(al_wrap((round + 1)), max_rounds, pins, imap1, xal_xif_context(imap1, xal_list_len(paths), HashMap::new()), sums, orig_paths, paths, hashes, sizes, comp_key, cache_dir, compiler_bin, secret, src_map, nprev, nw)
        }
    }
}

/// Interface phase 2 (N-01/N-02): a unit's isolated interface parses its struct/data fields and sibling imports without
/// sibling `type` aliases, struct names, or module interfaces, while its compile sees them; re-derive such interfaces to
/// a fixed point with exactly the sibling metas the unit's compile receives so dependents get the same raw-f64/raw-i64
/// layout, single-field arity, and qualified imported types. When some unit's isolated ADT tag bases are not the
/// whole-program ones, a pins-only round first gives every unit its whole-program bases, so refinement never collides.
// !caps: (!io !fs !exec !actors !try)
pub fn xal_xif_refine(imap: Val, ictx: Val, sums: Val, orig_paths: Val, paths: Val, hashes: Val, sizes: Val, comp_key: Val, cache_dir: Val, compiler_bin: Val, secret: Val, src_map: Val, nw: Val) -> Val {
    let n = xal_list_len(paths);
    let max_rounds = (if (n < 8) { 12 } else { al_wrap((n + 4)) });
    let pins = xal_dbase_pins(imap, n);
    if (pins.len() == 0) {
        xal_xif_refine_fp(0, max_rounds, pins, imap, ictx, sums, orig_paths, paths, hashes, sizes, comp_key, cache_dir, compiler_bin, secret, src_map, HashMap::new(), nw)
    } else {
        let (imap1, perr, _ch, _np) = xal_xif_refine_round(sym("pin"), pins, imap, ictx, sums, orig_paths, paths, hashes, sizes, comp_key, cache_dir, compiler_bin, secret, src_map, HashMap::new(), nw);
        if al_truthy(&(perr)) {
            (None, perr)
        } else {
            xal_xif_refine_fp(0, max_rounds, pins, imap1, xal_xif_context(imap1, n, HashMap::new()), sums, orig_paths, paths, hashes, sizes, comp_key, cache_dir, compiler_bin, secret, src_map, HashMap::new(), nw)
        }
    }
}

/// A struct/data type name may be defined by exactly one module: two modules
/// defining the same name with different layouts would silently share the type
/// tag and confuse every cross-module accessor. Modules that only USE a type
/// carry no meta for it, so they are unaffected.
/// Unescape the first double-quoted string literal in an XIF1 'M' metadata S-expression.
pub fn xal_xif_meta_name_loop(m: String, i: i64, n: i64, start: i64, acc: XalStrlist) -> Val {
    if (i >= n) {
        None
    } else if (al_at(m, i) == 34) {
        bytes_concat(reverse(cons((&m[start..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)))
    } else if (al_at(m, i) == 92) {
        if (al_wrap((i + 1)) >= n) {
            None
        } else {
            let c = al_at(m, al_wrap((i + 1)));
            let rep = (if (c == 110) { "\n" } else { (if (c == 116) { "\t" } else { (if (c == 114) { "\r" } else { (if (c == 34) { "\"" } else { (if (c == 92) { "\\" } else { (&m[al_wrap((i + 1))..al_wrap((i + 2))] /* approximate: byte-string sub, panics off a UTF-8 boundary */) }) }) }) }) });
            xal_xif_meta_name_loop(m, al_wrap((i + 2)), n, al_wrap((i + 2)), cons(rep, cons((&m[start..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)))
        }
    } else {
        xal_xif_meta_name_loop(m, al_wrap((i + 1)), n, start, acc)
    }
}

/// Extract the double-quoted struct/data type name from an XIF1 'M' metadata S-expression.
pub fn xal_xif_meta_name(m: String) -> Val {
    let q1 = string_find(m, "\"", 0);
    if (q1 >= 0) {
        xal_xif_meta_name_loop(m, al_wrap((q1 + 1)), m.len(), al_wrap((q1 + 1)), None)
    } else {
        None
    }
}

/// Duplicate-detection kind and display name of one XIF1 'M' metadata record: a module, a struct/data/trait type
/// name, or a (trait, type) impl pair, which two units must never both provide.
pub fn xal_xif_meta_dup_key(m: String) -> Val {
    if al_truthy(&(xal_t15_member_p(xal_t15_meta_head(m), vec!["__xa_impl_meta2", "__xa_xif_feat"]))) {
        None
    } else if (xal_t15_meta_head(m) == "__xa_newtype_meta") {
        xal_t21a_dup_key(m)
    } else if al_truthy(&(xal_xu_head_p(xal_t15_meta_head(m)))) {
        xal_xu_dup_key(m)
    } else {
        xal_xif_meta_dup_key_1(m)
    }
}

/// Duplicate key of a Wave-T11 record (`xal-xif-meta-dup-key`; a meta2 impl is covered by the overlap pass).
pub fn xal_xif_meta_dup_key_1(m: String) -> Val {
    if (xal_t15_meta_head(m) == "__xa_impl_meta") {
        let r = try_parse_lisp(m);
        if (!(al_eq(al_at(r, 0), sym("ok")))) {
            None
        } else {
            let fs = al_at(r, 1);
            if (!pairp(fs)) {
                None
            } else {
                let f = head(fs);
                if (pairp(f) && (xal_list_len(f) >= 3) && stringp(nth(1, f)) && stringp(nth(2, f))) {
                    cons("impl", concat(nth(1, f), " for ", nth(2, f)))
                } else {
                    None
                }
            }
        }
    } else {
        let nm = xal_xif_meta_name(m);
        if nm.is_none() {
            None
        } else if (al_truthy(&(string_eq_at(m, 0, "(__xa_tgen_meta"))) ||
            al_truthy(&(string_eq_at(m, 0, "(__xa_tgen_none")))) {
            cons("tgen", nm)
        } else {
            cons((if al_truthy(&(string_eq_at(m, 0, "(__xa_mod_meta"))) { "mod" } else { "typ" }), nm)
        }
    }
}

/// Message prefix naming what a cross-unit metadata collision duplicates.
pub fn xal_xif_dup_kind_msg(kind: String) -> String {
    if (kind == "mod") {
        "Link error: duplicate module "
    } else if (kind == "impl") {
        "Link error: duplicate impl of trait "
    } else if (kind == "tgen") {
        "Link error: duplicate constrained generic template "
    } else if (kind == "pimpl") {
        "Link error: duplicate parameterized impl template transport of trait "
    } else if (kind == "tdef") {
        "Link error: duplicate default method template of trait "
    } else {
        "Link error: duplicate struct/data type "
    }
}

/// Check one unit's module, struct/data/trait type, and impl metadata entries against previously seen owners to
/// reject cross-file module, type, or (trait, type) impl collisions.
pub fn xal_xif_dup_metas(ms: XalStrlist, idx: i64, paths: XalStrlist, seen: HashMap<String, Val>) -> (Val, HashMap<String, Val>) {
    if ms.is_none() {
        cons(None, seen)
    } else {
        let m = head(ms);
        let kn = xal_xif_meta_dup_key(m);
        if kn.is_none() {
            xal_xif_dup_metas(tail(ms), idx, paths, seen)
        } else {
            let r = xal_t21a_dup_step(m, kn, idx, paths, seen);
            if al_truthy(&(head(r))) {
                r
            } else {
                xal_xif_dup_metas(tail(ms), idx, paths, tail(r))
            }
        }
    }
}

/// `((method . trait) ...)` of every method the `__xa_trait_meta` records of one unit declare.
pub fn xal_xif_trait_methods_of(ms: XalStrlist, acc: Vec<Val>) -> Vec<Val> {
    if ms.is_none() {
        acc
    } else {
        let m = head(ms);
        let h = xal_t15_meta_head(m);
        let r = if al_truthy(&(xal_t15_member_p(h, vec!["__xa_trait_meta", "__xa_trait_meta2"]))) {
            try_parse_lisp(m)
        } else {
            None
        };
        let f = if ((!r.is_none()) && al_eq(al_at(r, 0), sym("ok")) && pairp(al_at(r, 1))) {
            head(al_at(r, 1))
        } else {
            None
        };
        xal_xif_trait_methods_of(tail(ms), (if (h == "__xa_trait_meta2") { xal_t15_trait2_members(f, acc) } else { (if (pairp(f) && (xal_list_len(f) == 5) && stringp(nth(1, f))) { xal_xif_trait_meth_names(nth(4, f), nth(1, f), acc) } else { acc }) }))
    }
}

/// Pairs each method name of one trait record's method list with the trait name.
pub fn xal_xif_trait_meth_names(ms: Val, tname: String, acc: Vec<Val>) -> Vec<Val> {
    if (!pairp(ms)) {
        acc
    } else {
        xal_xif_trait_meth_names(tail(ms), tname, if (pairp(head(ms)) && stringp(head(head(ms)))) {
            cons(cons(head(head(ms)), tname), acc)
        } else {
            acc
        })
    }
}

/// Names of a unit's packed public top-level definitions (an XSG8 summary's u32-length-prefixed name and u32 arity
/// pairs), untyped functions included.
pub fn xal_top_ord_names(tbin: String, pos: i64, n: i64, acc: XalStrlist) -> XalStrlist {
    if (pos >= n) {
        acc
    } else {
        let (nm, p1) = xal_read_str_at(tbin, pos);
        xal_top_ord_names(tbin, al_wrap((p1 + 4)), n, cons(nm, acc))
    }
}

/// Records unit `idx` as an owner of every name in `names`.
pub fn xal_xif_add_owners(names: XalStrlist, idx: i64, owners: HashMap<String, XalIntlist>) -> HashMap<String, XalIntlist> {
    if names.is_none() {
        owners
    } else {
        xal_xif_add_owners(tail(names), idx, map_put(owners, head(names), cons(idx, al_map_get_or(owners, head(names), None))))
    }
}

/// Names of the XIF1 `S` signatures of one unit: its typed functions and the generated struct / ADT helpers
/// (`make-foo`, `foo-p`, `foo-x`, `foo-with-x`, constructors and accessors).
pub fn xal_xif_sig_names(sigs: XalVeclist, acc: XalStrlist) -> XalStrlist {
    if sigs.is_none() {
        acc
    } else {
        xal_xif_sig_names(tail(sigs), cons(al_at(head(sigs), 0), acc))
    }
}

/// Owner map of every name some unit defines for its siblings: XIF1 `S` signatures and, from the XSG8 summaries,
/// every public top-level definition.
pub fn xal_xif_owner_map(i: i64, n: i64, imap: XalIdxvecmap, sums: XalVeclist, owners: HashMap<String, XalIntlist>) -> Val {
    if (i >= n) {
        owners
    } else {
        let o1 = xal_xif_add_owners(xal_xif_sig_names(al_at(imap.get(i), 2), None), i, owners);
        let tbin = (if pairp(sums) { al_at(head(sums), 4) } else { "" });
        let o2 = if (tbin.len() == 0) {
            o1
        } else {
            xal_xif_add_owners(xal_top_ord_names(tbin, 0, tbin.len(), None), i, o1)
        };
        xal_xif_owner_map(al_wrap((i + 1)), n, imap, (if pairp(sums) { tail(sums) } else { None }), o2)
    }
}

/// First owner of `nm` other than unit `self`, or -1.
pub fn xal_xif_other_owner(ixs: XalIntlist, self_: i64) -> i64 {
    if ixs.is_none() {
        -1
    } else if (!(head(ixs) == self_)) {
        head(ixs)
    } else {
        xal_xif_other_owner(tail(ixs), self_)
    }
}

/// Checks the trait methods of unit `i` against every definition of the other units, every user macro (macros
/// expand across all units through the shared macro prelude and per-unit wave expansion), every unqualified
/// top-level import (`iowners`, which binds a module member in unqualified call position and captures the method),
/// and every binding a module body takes and calls (`sowners`, `xal-scope-owner-map`).
pub fn xal_xif_trait_collide_unit(ms: Vec<Val>, i: i64, owners: HashMap<String, XalIntlist>, mowners: HashMap<String, i64>, iowners: HashMap<String, i64>, sowners: HashMap<String, Val>, paths: XalStrlist) -> Val {
    if ms.is_none() {
        None
    } else {
        let m = head(head(ms));
        let k = al_map_get_or(mowners, m, -1);
        let q = al_map_get_or(iowners, m, -1);
        let s = al_map_get_or(sowners, m, None);
        let j = xal_xif_other_owner(al_map_get_or(owners, m, None), i);
        if (k >= 0) {
            concat("Link error: trait method ", m, " of trait ", tail(head(ms)), " (in ", nth(i, paths), ") collides with the definition of macro ", m, " in ", nth(k, paths))
        } else if (q >= 0) {
            concat("Link error: trait method ", m, " of trait ", tail(head(ms)), " (in ", nth(i, paths), ") collides with imported name ", m, " in ", nth(q, paths))
        } else if pairp(s) {
            concat("Link error: trait method ", m, " of trait ", tail(head(ms)), " (in ", nth(i, paths), ") collides with ", tail(s), " in ", nth(head(s), paths))
        } else if (j >= 0) {
            concat("Link error: trait method ", m, " of trait ", tail(head(ms)), " (in ", nth(i, paths), ") collides with the definition of ", m, " in ", nth(j, paths))
        } else {
            xal_xif_trait_collide_unit(tail(ms), i, owners, mowners, iowners, sowners, paths)
        }
    }
}

/// Trait methods resolve by head name in every unit that sees the trait, so a method named like a function another
/// unit defines (a struct or ADT helper, a typed or untyped public function), like a user macro of any wave in any
/// unit (`mowners`), like an unqualified top-level import (`iowners`) or like a module-scope binding a module body
/// calls (`sowners`) would capture calls. Rejects every such pair across the whole manifest, independent of which
/// interfaces each unit pulls.
pub fn xal_xif_trait_collide_check_with(imap: XalIdxvecmap, sums: XalVeclist, n: i64, paths: XalStrlist, mowners: HashMap<String, i64>, iowners: HashMap<String, i64>, sowners: HashMap<String, Val>) -> Val {
    let owners = xal_xif_owner_map(0, n, imap, sums, HashMap::new());
    xal_xif_trait_collide_loop(0, n, imap, owners, mowners, iowners, sowners, paths)
}

/// Wrapper for `xal-xif-trait-collide-check-with` with no unqualified import or module-scope owners.
pub fn xal_xif_trait_collide_check(imap: XalIdxvecmap, sums: XalVeclist, n: i64, paths: XalStrlist, mowners: HashMap<String, i64>) -> Val {
    xal_xif_trait_collide_check_with(imap, sums, n, paths, mowners, HashMap::new(), HashMap::new())
}

/// Walks every unit's trait records for `xal-xif-trait-collide-check-with`.
pub fn xal_xif_trait_collide_loop(i: i64, n: i64, imap: XalIdxvecmap, owners: HashMap<String, XalIntlist>, mowners: HashMap<String, i64>, iowners: HashMap<String, i64>, sowners: HashMap<String, Val>, paths: XalStrlist) -> Val {
    if (i >= n) {
        None
    } else {
        let e = xal_xif_trait_collide_unit(xal_xif_trait_methods_of(al_at(imap.get(i), 1), None), i, owners, mowners, iowners, sowners, paths);
        if al_truthy(&(e)) {
            e
        } else {
            xal_xif_trait_collide_loop(al_wrap((i + 1)), n, imap, owners, mowners, iowners, sowners, paths)
        }
    }
}

/// Tests whether any unit's interface declares a trait.
pub fn xal_xif_any_trait_p(i: i64, n: i64, imap: XalIdxvecmap) -> bool {
    if (i >= n) {
        None
    } else if (!(xal_xif_trait_methods_of(al_at(imap.get(i), 1), None)).is_none()) {
        true
    } else {
        xal_xif_any_trait_p(al_wrap((i + 1)), n, imap)
    }
}

/// Lowercase names of the top-level `defmacro` forms of parsed source forms.
pub fn xal_macro_names_loop(forms: Vec<Val>, acc: XalStrlist) -> XalStrlist {
    if (!pairp(forms)) {
        acc
    } else if (pairp(head(forms)) &&
        symbolp(head(head(forms))) &&
        (!head(head(forms)).is_none()) &&
        (string_downcase(head(head(forms)).to_string()) == "defmacro") &&
        pairp(tail(head(forms))) &&
        symbolp(head(tail(head(forms)))) &&
        (!head(tail(head(forms))).is_none())) {
        xal_macro_names_loop(tail(forms), cons(string_downcase(head(tail(head(forms))).to_string()), acc))
    } else {
        xal_macro_names_loop(tail(forms), acc)
    }
}

/// Top-level `defmacro` names of one unit source (nil when it mentions none or does not parse: its compile reports
/// that), after any `#!` line; uses `xal-may-have-defmacro-p` so uppercase and `|...|`-escaped spellings are caught.
pub fn xal_src_macro_names(src: String) -> XalStrlist {
    if (!al_truthy(&(xal_may_have_defmacro_p(src)))) {
        None
    } else {
        let n = src.len();
        let r = try_parse_lisp((&src[xal_skip_shebang(src, n)..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
        if al_eq(al_at(r, 0), sym("ok")) {
            xal_macro_names_loop(al_at(r, 1), None)
        } else {
            None
        }
    }
}

/// Merges all `(name -> unit-idx)` entries from `src` into `dst`.
pub fn xal_merge_owner_map(src: HashMap<String, i64>, dst: HashMap<String, i64>) -> HashMap<String, i64> {
    if (src.len() == 0) {
        dst
    } else {
        xal_merge_owner_keys(map_keys(src), src, dst)
    }
}

/// Parses the authenticated leading `;; xao-xme-meta: ((macs...) (imps...))` line of an `.xme` file, returning
/// `(macs . imps)` or `nil` when missing or malformed.
pub fn xal_parse_xme_meta(txt: String) -> Val {
    if (!(al_truthy(&(string_eq_at(txt, 0, ";; xao-xme-meta: "))))) {
        None
    } else {
        let nl = bytes_find_byte(txt, 17, 10);
        if (nl < 0) {
            None
        } else {
            let r = try_parse_lisp((&txt[17..nl] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
            if (al_eq(al_at(r, 0), sym("ok")) && pairp(al_at(r, 1)) && (tail(al_at(r, 1))).is_none()) {
                let hdr = head(al_at(r, 1));
                if (pairp(hdr) &&
                    pairp(tail(hdr)) &&
                    tail(tail(hdr)).is_none() &&
                    al_truthy(&(xal_xif_str_list_p(head(hdr)))) &&
                    al_truthy(&(xal_xif_str_list_p(head(tail(hdr)))))) {
                    cons(head(hdr), head(tail(hdr)))
                } else {
                    None
                }
            } else {
                None
            }
        }
    }
}

/// Records each `(xao-pre-item <uid> (defmacro <name> ...))` of a parsed macro prelude into `acc`.
pub fn xal_prelude_macro_owners_loop(items: Vec<Val>, n_units: i64, acc: HashMap<String, i64>) -> HashMap<String, i64> {
    if (!pairp(items)) {
        acc
    } else {
        let it = head(items);
        if (pairp(it) &&
            symbolp(head(it)) &&
            (!head(it).is_none()) &&
            (string_downcase(head(it).to_string()) == "xao-pre-item") &&
            pairp(tail(it)) &&
            numberp(head(tail(it))) &&
            (head(tail(it)) >= 0) &&
            (head(tail(it)) < n_units) &&
            pairp(tail(tail(it))) &&
            tail(tail(tail(it))).is_none()) {
            let form = nth(2, it);
            if (pairp(form) &&
                symbolp(head(form)) &&
                (!head(form).is_none()) &&
                (string_downcase(head(form).to_string()) == "defmacro") &&
                pairp(tail(form)) &&
                symbolp(nth(1, form)) &&
                (!(nth(1, form)).is_none())) {
                xal_prelude_macro_owners_loop(tail(items), n_units, map_put(acc, string_downcase((nth(1, form)).to_string()), head(tail(it))))
            } else {
                xal_prelude_macro_owners_loop(tail(items), n_units, acc)
            }
        } else {
            xal_prelude_macro_owners_loop(tail(items), n_units, acc)
        }
    }
}

/// Adds every macro from the extracted manifest prelude `pre-txt` (wave-generated macros included) to `acc`.
pub fn xal_prelude_macro_owners(pre_txt: String, n_units: i64, acc: HashMap<String, i64>) -> HashMap<String, i64> {
    if (pre_txt.len() == 0) {
        acc
    } else {
        let r = try_parse_lisp(pre_txt);
        if al_eq(al_at(r, 0), sym("ok")) {
            xal_prelude_macro_owners_loop(al_at(r, 1), n_units, acc)
        } else {
            acc
        }
    }
}

/// Macro owner map of the unit sources: each top-level `defmacro` name to the index of a unit defining it. Read only
/// when some unit declares a trait.
// !caps: !fs-ro
pub fn xal_macro_owner_map(paths: XalStrlist, i: i64, acc: HashMap<String, i64>) -> Val {
    if paths.is_none() {
        acc
    } else {
        let src = read_file(head(paths));
        xal_macro_owner_map(tail(paths), al_wrap((i + 1)), (if stringp(src) { xal_put_owner(xal_src_macro_names(src), i, acc) } else { acc }))
    }
}

/// Records every `(__xa_mod_meta mname exps ...)` export list from one unit's XIF1 metas into `acc`.
pub fn xal_xif_mod_exps_of(ms: XalStrlist, acc: HashMap<String, XalStrlist>) -> HashMap<String, XalStrlist> {
    if ms.is_none() {
        acc
    } else {
        let m = head(ms);
        let r = (if al_truthy(&(string_eq_at(m, 0, "(__xa_mod_meta"))) { try_parse_lisp(m) } else { None });
        let f = if ((!r.is_none()) && al_eq(al_at(r, 0), sym("ok")) && pairp(al_at(r, 1))) {
            head(al_at(r, 1))
        } else {
            None
        };
        xal_xif_mod_exps_of(tail(ms), if (pairp(f) &&
                (xal_list_len(f) == 6) &&
                stringp(nth(1, f)) &&
                al_truthy(&(xal_xif_str_list_p(nth(2, f))))) {
            map_put(acc, string_downcase(nth(1, f)), nth(2, f))
        } else {
            acc
        })
    }
}

/// Collects `module-name -> exported-names` from all units' XIF1 metas in `imap`.
pub fn xal_imap_mod_exports(i: i64, n: i64, imap: XalIdxvecmap, acc: HashMap<String, XalStrlist>) -> HashMap<String, XalStrlist> {
    if (i >= n) {
        acc
    } else {
        xal_imap_mod_exports(al_wrap((i + 1)), n, imap, xal_xif_mod_exps_of(al_at(imap.get(i), 1), acc))
    }
}

/// Records every `(mname exps ...)` entry of `(xao-pre-mods (...))` into `acc`.
pub fn xal_pre_mod_entries(ents: Vec<Val>, acc: HashMap<String, XalStrlist>) -> HashMap<String, XalStrlist> {
    if (!pairp(ents)) {
        acc
    } else {
        let e = head(ents);
        xal_pre_mod_entries(tail(ents), if (pairp(e) &&
                (xal_list_len(e) == 5) &&
                stringp(nth(0, e)) &&
                al_truthy(&(xal_xif_str_list_p(nth(1, e))))) {
            map_put(acc, string_downcase(nth(0, e)), nth(1, e))
        } else {
            acc
        })
    }
}

/// Adds module export lists carried in `(xao-pre-mods ...)` of a parsed macro prelude into `acc`.
pub fn xal_prelude_mod_exports_loop(items: Vec<Val>, acc: HashMap<String, XalStrlist>) -> HashMap<String, XalStrlist> {
    if (!pairp(items)) {
        acc
    } else {
        let it = head(items);
        if (pairp(it) &&
            symbolp(head(it)) &&
            (!head(it).is_none()) &&
            (string_downcase(head(it).to_string()) == "xao-pre-mods") &&
            pairp(tail(it)) &&
            tail(tail(it)).is_none() &&
            pairp(head(tail(it)))) {
            xal_prelude_mod_exports_loop(tail(items), xal_pre_mod_entries(head(tail(it)), acc))
        } else {
            xal_prelude_mod_exports_loop(tail(items), acc)
        }
    }
}

/// Collects module export lists from `pre-txt` (covering macro-only modules omitted from `.xme` XIFs).
pub fn xal_prelude_mod_exports(pre_txt: String, acc: HashMap<String, XalStrlist>) -> HashMap<String, XalStrlist> {
    if (pre_txt.len() == 0) {
        acc
    } else {
        let r = try_parse_lisp(pre_txt);
        if al_eq(al_at(r, 0), sym("ok")) {
            xal_prelude_mod_exports_loop(al_at(r, 1), acc)
        } else {
            acc
        }
    }
}

/// Lowercases symbol elements of an `(import m :only (...))` list onto `acc`.
pub fn xal_sym_names_lower(xs: Vec<Val>, acc: XalStrlist) -> XalStrlist {
    if (!pairp(xs)) {
        acc
    } else if (symbolp(head(xs)) && (!head(xs).is_none())) {
        xal_sym_names_lower(tail(xs), cons(string_downcase(head(xs).to_string()), acc))
    } else {
        xal_sym_names_lower(tail(xs), acc)
    }
}

/// Prepends all elements of `xs` onto `acc`.
pub fn xal_str_prepend(xs: XalStrlist, acc: XalStrlist) -> XalStrlist {
    if xs.is_none() {
        acc
    } else {
        xal_str_prepend(tail(xs), cons(head(xs), acc))
    }
}

/// Scans `(import <mod> ...)` options, returning `(has-as has-only . only-syms)`.
pub fn xal_import_opts(opts: Vec<Val>, has_as: bool, has_only: bool, only_syms: Vec<Val>) -> Val {
    if (!pairp(opts)) {
        cons(has_as, cons(has_only, only_syms))
    } else if (symbolp(head(opts)) && (!head(opts).is_none()) && pairp(tail(opts))) {
        let k = string_downcase(head(opts).to_string());
        if (k == ":as") {
            xal_import_opts(tail(tail(opts)), true, has_only, only_syms)
        } else if (k == ":only") {
            xal_import_opts(tail(tail(opts)), has_as, true, head(tail(opts)))
        } else {
            xal_import_opts(tail(opts), has_as, has_only, only_syms)
        }
    } else {
        xal_import_opts(tail(opts), has_as, has_only, only_syms)
    }
}

/// `(name . "imported <mod>/<name>")` of each name the unqualified `(import ...)` clauses of a module body bind.
pub fn xal_mod_import_names(body: Vec<Val>, mod_exps: HashMap<String, XalStrlist>, acc: Vec<Val>) -> Vec<Val> {
    if (!pairp(body)) {
        acc
    } else {
        let f = head(body);
        xal_mod_import_names(tail(body), mod_exps, if ((xal_form_head(f) == "import") &&
                pairp(tail(f)) &&
                symbolp(head(tail(f))) &&
                (!head(tail(f)).is_none())) {
            {
                let tname = string_downcase(head(tail(f)).to_string());
                let op = xal_import_opts(tail(tail(f)), None, None, None);
                let names = (if al_truthy(&(head(op))) { None } else { (if al_truthy(&(head(tail(op)))) { xal_sym_names_lower(tail(tail(op)), None) } else { al_map_get_or(mod_exps, tname, None) }) });
                xal_imported_descs(names, tname, acc)
            }
        } else {
            acc
        })
    }
}

/// Pairs each name of `names` with its `imported <mod>/<name>` description.
pub fn xal_imported_descs(names: XalStrlist, tname: String, acc: Vec<Val>) -> Vec<Val> {
    if names.is_none() {
        acc
    } else {
        xal_imported_descs(tail(names), tname, cons(cons(head(names), concat("imported ", tname, "/", head(names))), acc))
    }
}

/// Enforce that every module and struct/data/type name across the manifest is defined by at most one unit.
pub fn xal_xif_dup_check(i: i64, n: i64, imap: XalIdxvecmap, paths: XalStrlist, seen: HashMap<String, Val>) -> Val {
    if (i >= n) {
        xal_xu_coherence(n, imap, paths)
    } else {
        let r = xal_xif_dup_metas(al_at(imap.get(i), 1), i, paths, seen);
        if al_truthy(&(head(r))) {
            head(r)
        } else {
            xal_xif_dup_check(al_wrap((i + 1)), n, imap, paths, tail(r))
        }
    }
}

/// Index XIF1 trigger tokens to the list of unit indices that provide matching struct/data metadata.
pub fn xal_xif_index_trigs(trigs: XalStrlist, idx: i64, tmap: HashMap<String, XalIntlist>) -> HashMap<String, XalIntlist> {
    if trigs.is_none() {
        tmap
    } else {
        xal_xif_index_trigs(tail(trigs), idx, map_put(tmap, head(trigs), cons(idx, al_map_get_or(tmap, head(trigs), None))))
    }
}

/// Index XIF1 typed/unique function signatures by full name and by module prefix (supporting hierarchical modules a/b/fn).
pub fn xal_xif_index_sigs(sigs: XalVeclist, idx: i64, smap: XalVecmap, msmap: HashMap<String, XalStrlist>) -> Vec<Val> {
    if sigs.is_none() {
        vec![smap, msmap]
    } else {
        let sg = head(sigs);
        let nm = al_at(sg, 0);
        let sl = xal_xif_last_slash(nm, 0, nm.len(), -1);
        let nms = if (sl > 0) {
            map_put(msmap, (&nm[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */), cons(
                nm,
                al_map_get_or(msmap, (&nm[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */), None)
            ))
        } else {
            msmap
        };
        xal_xif_index_sigs(tail(sigs), idx, map_put(smap, nm, vec![idx, al_at(sg, 1), al_at(sg, 2)]), nms)
    }
}

/// Build the cross-module trigger, signature, and module-prefix maps across all loaded XIF1 interfaces.
pub fn xal_xif_index_loop(i: i64, n: i64, imap: XalIdxvecmap, tmap: HashMap<String, XalIntlist>, smap: XalVecmap, msmap: HashMap<String, XalStrlist>) -> Vec<Val> {
    if (i >= n) {
        vec![tmap, smap, msmap]
    } else {
        let rec = imap.get(i);
        let tm2 = xal_xif_index_trigs(al_at(rec, 0), i, tmap);
        let sm = xal_xif_index_sigs(al_at(rec, 2), i, smap, msmap);
        xal_xif_index_loop(al_wrap((i + 1)), n, imap, tm2, al_at(sm, 0), al_at(sm, 1))
    }
}

/// Interface context vec: 0:imap 1:trig-map 2:sig-map 3:module-prefix sig-name map 4:stdlib-override set 5:pins 6:t21-info
pub fn xal_xif_context(imap: XalIdxvecmap, n: i64, ovr: XalStrset) -> Vec<Val> {
    let ix = xal_xif_index_loop(0, n, imap, HashMap::new(), HashMap::new(), HashMap::new());
    vec![imap, al_at(ix, 0), al_at(ix, 1), al_at(ix, 2), ovr, None, xal_t21a_build_info(imap)]
}

/// Lowercased user top-level definition names that shadow a stdlib export (`std` = gmap0 keys), so callers in
/// other units stop treating them as the read-only builtin borrows (`xif-ustd` items, U4).
pub fn xal_stdlib_overrides(sums: XalVeclist, std: XalIntmap, acc: XalStrset) -> XalStrset {
    if sums.is_none() {
        acc
    } else {
        let tbin = al_at(head(sums), 4);
        xal_stdlib_overrides(tail(sums), std, xal_stdlib_overrides_bin(tbin, 0, tbin.len(), std, acc))
    }
}

/// Add every name of one packed `top-ord` table (u32-length name + u32 arity) that is also a stdlib export.
pub fn xal_stdlib_overrides_bin(tbin: String, pos: i64, n: i64, std: XalIntmap, acc: XalStrset) -> XalStrset {
    if (pos >= n) {
        acc
    } else {
        let (nm, p1) = xal_read_str_at(tbin, pos);
        let low = string_downcase(nm);
        xal_stdlib_overrides_bin(tbin, al_wrap((p1 + 4)), n, std, (if std.contains_key(low) { map_put(acc, low, true) } else { acc }))
    }
}

/// Arity map of generated/typed names so unqualified siblings resolve as externs
pub fn xal_xif_seed_gmap(names: XalStrlist, smap: XalVecmap, gmap: XalIntmap) -> XalIntmap {
    if names.is_none() {
        gmap
    } else {
        let nm = head(names);
        xal_xif_seed_gmap(tail(names), smap, (if gmap.contains_key(nm) { gmap } else { map_put(gmap, nm, al_at(smap.get(nm), 1)) }))
    }
}

/// Collect the set of signature names defined by the current unit so it never imports its own XIF stubs.
pub fn xal_xif_self_names(sigs: XalVeclist, acc: XalStrset) -> XalStrset {
    if sigs.is_none() {
        acc
    } else {
        xal_xif_self_names(tail(sigs), map_put(acc, al_at(head(sigs), 0), true))
    }
}

/// Record all sibling unit indices (excluding self) triggered by a referenced symbol.
pub fn xal_xif_add_idxs(idxs: XalIntlist, self_: i64, mods: XalIdxset) -> XalIdxset {
    if idxs.is_none() {
        mods
    } else {
        xal_xif_add_idxs(tail(idxs), self_, (if (head(idxs) == self_) { mods } else { map_put(mods, head(idxs), true) }))
    }
}

/// Record a referenced sibling XIF1 signature name when owned by a different unit, validating its producer's t21 marker.
pub fn xal_xif_add_sig(nm: String, self_: i64, ictx: Vec<Val>, sigs: XalStrset) -> XalStrset {
    let rec = (al_at(ictx, 2)).get(nm);
    if (al_truthy(&(rec)) && (!(al_at(rec, 0) == self_))) {
        xal_t21a_chk_producer(al_at(rec, 0), ictx);
        map_put(sigs, nm, true)
    } else {
        sigs
    }
}

/// Record all sibling XIF1 signature names exported by an imported module.
pub fn xal_xif_add_sig_names(names: XalStrlist, self_: i64, ictx: Vec<Val>, sigs: XalStrset) -> XalStrset {
    if names.is_none() {
        sigs
    } else {
        xal_xif_add_sig_names(tail(names), self_, ictx, xal_xif_add_sig(head(names), self_, ictx, sigs))
    }
}

/// Look up unit indices triggered by `tok` (also matching the base type name when `tok` carries a `!` or `&` prefix).
pub fn xal_xif_trig_idxs(tok: String, tmap: HashMap<String, XalIntlist>) -> XalIntlist {
    let hit = al_map_get_or(tmap, tok, None);
    if (hit.is_none() && (tok.len() > 1) && ((al_at(tok, 0) == 33) || (al_at(tok, 0) == 38))) {
        al_map_get_or(tmap, (&tok[1..tok.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */), None)
    } else {
        hit
    }
}

/// Scan a unit's external candidate tokens to find which sibling XIF1 metas and typed signatures it depends on.
pub fn xal_xif_scan_cands(cbin: String, pos: i64, n: i64, self_: i64, ictx: Vec<Val>, mods: XalIdxset, sigs: XalStrset) -> Vec<Val> {
    if (pos >= n) {
        vec![mods, sigs]
    } else {
        let (tok, np) = xal_read_str_at(cbin, pos);
        xal_xif_scan_cands(cbin, np, n, self_, ictx, xal_xif_add_idxs(xal_xif_trig_idxs(tok, al_at(ictx, 1)), self_, mods), xal_xif_add_sig(tok, self_, ictx, sigs))
    }
}

/// Scan locally-defined symbol tokens against the XIF1 trigger map only so sibling type/struct/data metas stay visible.
pub fn xal_xif_scan_meta_trigs(pbin: String, pos: i64, n: i64, self_: i64, tmap: HashMap<String, XalIntlist>, mods: XalIdxset) -> XalIdxset {
    if (pos >= n) {
        mods
    } else {
        let (tok, np) = xal_read_str_at(pbin, pos);
        xal_xif_scan_meta_trigs(pbin, np, n, self_, tmap, xal_xif_add_idxs(xal_xif_trig_idxs(tok, tmap), self_, mods))
    }
}

/// Scan a unit's imported module names to include their 'mod:<m>' metadata triggers and exported XIF1 signatures.
pub fn xal_xif_scan_imports(ibin: String, pos: i64, n: i64, self_: i64, ictx: Vec<Val>, mods: XalIdxset, sigs: XalStrset) -> Vec<Val> {
    if (pos >= n) {
        vec![mods, sigs]
    } else {
        let (m, np) = xal_read_str_at(ibin, pos);
        xal_xif_scan_imports(ibin, np, n, self_, ictx, xal_xif_add_idxs(al_map_get_or(al_at(ictx, 1), concat("mod:", m), None), self_, mods), xal_xif_add_sig_names(al_map_get_or(al_at(ictx, 3), m, None), self_, ictx, sigs))
    }
}

/// Format all referenced sibling units' metadata S-expressions into (xif-meta ...) entries, validating each producer.
pub fn xal_xif_meta_items(idxs: XalIntlist, ictx: Vec<Val>, acc: XalStrlist) -> XalStrlist {
    if idxs.is_none() {
        acc
    } else {
        xal_t21a_chk_producer(head(idxs), ictx);
        xal_xif_meta_items(tail(idxs), ictx, xal_xif_meta_items_one(al_at((al_at(ictx, 0)).get(head(idxs)), 1), acc))
    }
}

/// Wrap each public raw metadata S-expression from one sibling unit in an '(xif-meta ...)' form, skipping linker-only private __xa_data_base
/// reservations and the Wave-T14 __xa_tgen_retry marker.
pub fn xal_xif_meta_items_one(metas: XalStrlist, acc: XalStrlist) -> XalStrlist {
    if metas.is_none() {
        acc
    } else if (al_truthy(&(string_eq_at(head(metas), 0, "(__xa_data_base"))) ||
        al_truthy(&(string_eq_at(head(metas), 0, "(__xa_tgen_retry")))) {
        xal_xif_meta_items_one(tail(metas), acc)
    } else {
        xal_xif_meta_items_one(tail(metas), cons(concat("(xif-meta ", head(metas), ")\n"), acc))
    }
}

/// Format sorted referenced sibling signatures into '(xif-sig "<name>" <arity> <stub>)' entries with escaped string literals.
pub fn xal_xif_sig_items(names: XalStrlist, smap: XalVecmap, acc: XalStrlist) -> XalStrlist {
    if names.is_none() {
        acc
    } else {
        let r = smap.get(head(names));
        xal_xif_sig_items(tail(names), smap, cons(
            bytes_concat(vec!["(xif-sig ", format_sexp(head(names)), " ", (al_at(r, 1)).to_string(), " ", al_at(r, 2), ")\n"]),
            acc
        ))
    }
}

/// Pair each fixnum unit index with a dummy value so xal-sort-by-car-fx can sort indices.
pub fn xal_xif_pairs(xs: XalIntlist, acc: Vec<XalIntpair>) -> Vec<XalIntpair> {
    if xs.is_none() {
        acc
    } else {
        xal_xif_pairs(tail(xs), cons(cons(head(xs), 0), acc))
    }
}

/// Extract the sorted fixnum unit indices back out of dummy-paired tuples.
pub fn xal_xif_cars<A, B>(xs: Vec<(A, B)>, acc: Vec<A>) -> Vec<A> {
    if xs.is_none() {
        reverse(acc)
    } else {
        xal_xif_cars(tail(xs), cons(head(head(xs)), acc))
    }
}

/// Sort a list of unit indices ascending for deterministic XIF1 metadata ordering and cache keys.
pub fn xal_xif_sort_fx(xs: XalIntlist) -> XalIntlist {
    xal_xif_cars(xal_sort_by_car_fx(xal_xif_pairs(xs, None)), None)
}

/// Explicit-stack walk collecting the lowercased names of every non-nil symbol in a parsed S-expression.
pub fn xal_xif_syms_loop(stk: Val, acc: XalStrlist) -> XalStrlist {
    if stk.is_none() {
        acc
    } else {
        let x = head(stk);
        if pairp(x) {
            xal_xif_syms_loop(cons(head(x), cons(tail(x), tail(stk))), acc)
        } else if (symbolp(x) && (!x.is_none())) {
            xal_xif_syms_loop(tail(stk), cons(string_downcase(x.to_string()), acc))
        } else {
            xal_xif_syms_loop(tail(stk), acc)
        }
    }
}

/// The same walk, also taking string atoms as names. A Wave-T9C trait or impl record spells its trait, its
/// target type and its methods as strings, and they are exactly the triggers of every unit that declares or
/// implements that trait, so pulling one of those records must pull all of them: a unit that sees only some
/// of the program's impls would dispatch differently depending on manifest order.
pub fn xal_xif_syms_str_loop(stk: Val, acc: XalStrlist) -> XalStrlist {
    if stk.is_none() {
        acc
    } else {
        let x = head(stk);
        if pairp(x) {
            xal_xif_syms_str_loop(cons(head(x), cons(tail(x), tail(stk))), acc)
        } else if (symbolp(x) && (!x.is_none())) {
            xal_xif_syms_str_loop(tail(stk), cons(string_downcase(x.to_string()), acc))
        } else if (stringp(x) && (x.len() > 0)) {
            xal_xif_syms_str_loop(tail(stk), cons(string_downcase(x), acc))
        } else {
            xal_xif_syms_str_loop(tail(stk), acc)
        }
    }
}

/// Trigger tokens of one pulled metadata or stub text: symbols everywhere, and the string-spelled names of a
/// Wave-T9C trait or impl record as well.
pub fn xal_xif_meta_trig_syms(txt: String) -> XalStrlist {
    let r = try_parse_lisp(txt);
    if (!(al_eq(al_at(r, 0), sym("ok")))) {
        None
    } else if (al_truthy(&(string_eq_at(txt, 0, "(__xa_trait_meta"))) ||
        al_truthy(&(string_eq_at(txt, 0, "(__xa_impl_meta")))) {
        xal_xif_syms_str_loop(vec![al_at(r, 1)], None)
    } else {
        xal_xif_syms_loop(vec![al_at(r, 1)], None)
    }
}

/// Seed the transitive meta closure with the stub text of every pulled sibling signature and the metas of
/// every sibling unit a direct trigger already pulled.
pub fn xal_xif_closure_seed(snames: XalStrlist, smap: XalVecmap, idxs: XalIntlist, imap: XalIdxvecmap, acc: XalStrlist) -> XalStrlist {
    if (!snames.is_none()) {
        xal_xif_closure_seed(tail(snames), smap, idxs, imap, cons(al_at(smap.get(head(snames)), 2), acc))
    } else if (!idxs.is_none()) {
        xal_xif_closure_seed(None, smap, tail(idxs), imap, append(al_at(imap.get(head(idxs)), 1), acc))
    } else {
        acc
    }
}

/// Pull each not-yet-pulled sibling unit (never self) providing a trigger, queueing its metas; returns (mods . texts).
pub fn xal_xif_closure_idxs(idxs: XalIntlist, self_: i64, imap: XalIdxvecmap, mods: XalIdxset, texts: XalStrlist) -> Val {
    if idxs.is_none() {
        cons(mods, texts)
    } else if ((head(idxs) == self_) || mods.contains_key(head(idxs))) {
        xal_xif_closure_idxs(tail(idxs), self_, imap, mods, texts)
    } else {
        xal_xif_closure_idxs(tail(idxs), self_, imap, map_put(mods, head(idxs), true), append(al_at(imap.get(head(idxs)), 1), texts))
    }
}

/// Resolve every symbol token against the trigger map, pulling the units that define them; returns (mods . texts).
pub fn xal_xif_closure_add(toks: XalStrlist, self_: i64, ictx: Vec<Val>, mods: XalIdxset, texts: XalStrlist) -> Val {
    if toks.is_none() {
        cons(mods, texts)
    } else {
        let r = xal_xif_closure_idxs(xal_xif_trig_idxs(head(toks), al_at(ictx, 1)), self_, al_at(ictx, 0), mods, texts);
        xal_xif_closure_add(tail(toks), self_, ictx, head(r), tail(r))
    }
}

/// Worklist closure: a type alias, struct, or data name mentioned by a pulled stub or meta pulls its defining
/// unit's metas too, so a `!T` alias defined in a third unit still expands in the caller's stubs (U7).
pub fn xal_xif_meta_closure(texts: XalStrlist, self_: i64, ictx: Vec<Val>, mods: XalIdxset) -> XalIdxset {
    if texts.is_none() {
        mods
    } else {
        let r = xal_xif_closure_add(xal_xif_meta_trig_syms(head(texts)), self_, ictx, mods, tail(texts));
        xal_xif_meta_closure(tail(r), self_, ictx, head(r))
    }
}

/// Collect the caller's external references that some user unit defines over a stdlib export (U4).
pub fn xal_xif_ustd_scan(cbin: String, pos: i64, n: i64, ovr: XalStrset, acc: XalStrset) -> XalStrset {
    if (pos >= n) {
        acc
    } else {
        let (tok, np) = xal_read_str_at(cbin, pos);
        xal_xif_ustd_scan(cbin, np, n, ovr, (if ovr.contains_key(string_downcase(tok)) { map_put(acc, tok, true) } else { acc }))
    }
}

/// Format `(xif-ustd "<name>")` items: the named stdlib function is a sibling unit's user definition.
pub fn xal_xif_ustd_items(names: XalStrlist, acc: XalStrlist) -> XalStrlist {
    if names.is_none() {
        acc
    } else {
        xal_xif_ustd_items(tail(names), cons(bytes_concat(vec!["(xif-ustd ", format_sexp(head(names)), ")\n"]), acc))
    }
}

/// Metadata texts of a set of pulled sibling units, in index order.
pub fn xal_xif_mods_metas(idxs: XalIntlist, imap: XalIdxvecmap, acc: XalStrlist) -> XalStrlist {
    if idxs.is_none() {
        acc
    } else {
        xal_xif_mods_metas(tail(idxs), imap, append(al_at(imap.get(head(idxs)), 1), acc))
    }
}

/// Add the mangled impl-helper names of one `__xa_impl_meta` text that some sibling unit actually defines.
pub fn xal_xif_impl_names_of(m: String, smap: XalVecmap, acc: XalStrset) -> XalStrset {
    let r = try_parse_lisp(m);
    if (!(al_eq(al_at(r, 0), sym("ok")))) {
        acc
    } else {
        let fs = al_at(r, 1);
        let f = (if pairp(fs) { head(fs) } else { None });
        if (pairp(f) && (xal_list_len(f) >= 4)) {
            xal_xif_impl_names_loop(nth(3, f), smap, acc)
        } else {
            acc
        }
    }
}

/// Collect each `("<method>" "<mangled>")` pair's mangled name that the manifest's signature map knows.
pub fn xal_xif_impl_names_loop(ps: Val, smap: XalVecmap, acc: XalStrset) -> XalStrset {
    if (!pairp(ps)) {
        acc
    } else {
        let p = head(ps);
        let nm = (if (pairp(p) && pairp(tail(p)) && stringp(nth(1, p))) { nth(1, p) } else { None });
        xal_xif_impl_names_loop(tail(ps), smap, (if (al_truthy(&(nm)) && smap.contains_key(nm)) { map_put(acc, nm, true) } else { acc }))
    }
}

/// Fold every `__xa_impl_meta` of the pulled sibling units into the set of mangled impl-helper names.
pub fn xal_xif_impl_names(metas: XalStrlist, smap: XalVecmap, acc: XalStrset) -> XalStrset {
    if metas.is_none() {
        acc
    } else {
        xal_xif_impl_names(tail(metas), smap, if al_truthy(&(string_eq_at(head(metas), 0, "(__xa_impl_meta"))) {
            xal_xif_impl_names_of(head(metas), smap, acc)
        } else {
            acc
        })
    }
}

/// Encode a sorted name list the way a unit's candidate-reference binary does (u32 length, then bytes).
pub fn xal_xif_names_bin(names: XalStrlist, acc: XalStrlist) -> String {
    if names.is_none() {
        bytes_concat(reverse(acc))
    } else {
        xal_xif_names_bin(tail(names), cons(concat(bytes_u32(head(names).len()), head(names)), acc))
    }
}

/// Sibling units whose metas module `self` pulls (direct triggers from external and locally-pruned tokens, imports, and
/// the transitive meta closure), the sorted sibling signature names it references, the mangled Wave-T9C impl-helper
/// names those units publish plus every name a pulled Wave-T14 template mentions or a pulled refinement mark calls
/// (Wave-T18D), and the externs its link lists declare: `(vec mods snames extra-ref-bin link-map)`. A unit that calls a trait method never spells an impl
/// helper, because Pass B rewrites the call to one only after the linker has fixed the unit's externs and stubs, so
/// those names are added here or the direct dispatch would reach an undeclared symbol.
pub fn xal_xif_mods_for(self_: i64, cbin: String, pbin: String, ibin: String, ictx: Vec<Val>) -> Vec<Val> {
    let r1 = xal_xif_scan_cands(cbin, 0, cbin.len(), self_, ictx, HashMap::new(), HashMap::new());
    let m1 = if (pbin.len() == 0) {
        al_at(r1, 0)
    } else {
        xal_xif_scan_meta_trigs(pbin, 0, pbin.len(), self_, al_at(ictx, 1), al_at(r1, 0))
    };
    let r2 = if (ibin.len() == 0) {
        vec![m1, al_at(r1, 1)]
    } else {
        xal_xif_scan_imports(ibin, 0, ibin.len(), self_, ictx, m1, al_at(r1, 1))
    };
    let snames = xal_sort_str_list(map_keys(al_at(r2, 1)));
    let seed = xal_xif_closure_seed(snames, al_at(ictx, 2), map_keys(al_at(r2, 0)), al_at(ictx, 0), None);
    let tg = xal_tgen_extend(
        self_,
        ictx,
        xal_xif_meta_closure(seed, self_, ictx, al_at(r2, 0)),
        al_at(r2, 1),
        HashMap::new(),
        0,
        xal_tgen_bin_names(pbin, 0, pbin.len(), HashMap::new())
    );
    let mods = al_at(tg, 0);
    let mk = xal_xif_mark_sig_names(xal_xif_mods_metas(xal_xif_sort_fx(map_keys(mods)), al_at(ictx, 0), None), al_at(ictx, 2), HashMap::new());
    let snames2 = xal_sort_str_list(map_keys(xal_xif_union_keys(map_keys(mk), al_at(tg, 1))));
    let impls = xal_sort_str_list(map_keys(xal_xif_impl_names(xal_xif_mods_metas(xal_xif_sort_fx(map_keys(mods)), al_at(ictx, 0), None), al_at(ictx, 2), HashMap::new())));
    let xnames = xal_sort_str_list(map_keys(xal_xif_union_keys(impls, xal_xif_union_keys(map_keys(mk), al_at(tg, 2)))));
    vec![
        mods,
        (if impls.is_none() { snames2 } else { xal_sort_str_list(append(impls, snames2)) }),
        (if xnames.is_none() { "" } else { xal_xif_names_bin(xnames, None) }),
        xal_tgen_link_map(al_at(tg, 3), HashMap::new())
    ]
}

/// Adds to `acc` every sibling signature name (a key of `smap`) that the slot-5 refinement predicate of a pulled
/// `__xa_type_meta` calls, so a unit importing a refined alias whose predicate calls a helper of the declaring
/// unit also receives that helper's stub.
pub fn xal_xif_mark_sig_names(metas: XalStrlist, smap: XalVecmap, acc: XalStrset) -> XalStrset {
    if metas.is_none() {
        acc
    } else {
        xal_xif_mark_sig_names(tail(metas), smap, if al_truthy(&(string_eq_at(head(metas), 0, "(__xa_type_meta"))) {
            {
                let r = try_parse_lisp(head(metas));
                if (al_eq(al_at(r, 0), sym("ok")) &&
                    pairp(al_at(r, 1)) &&
                    pairp(head(al_at(r, 1))) &&
                    (xal_list_len(head(al_at(r, 1))) == 6) &&
                    pairp(nth(5, head(al_at(r, 1))))) {
                    xal_xif_mark_syms(vec![nth(5, head(al_at(r, 1)))], smap, acc, 0)
                } else {
                    acc
                }
            }
        } else {
            acc
        })
    }
}

/// Worklist worker of `xal-xif-mark-sig-names` over one mark's nodes (bounded by the mark node budget).
// local
fn xal_xif_mark_syms(stk: Vec<Val>, smap: XalVecmap, acc: XalStrset, n: i64) -> XalStrset {
    if (stk.is_none() || (n > 4096)) {
        acc
    } else if pairp(head(stk)) {
        xal_xif_mark_syms(cons(head(head(stk)), cons(tail(head(stk)), tail(stk))), smap, acc, al_wrap((n + 1)))
    } else if (symbolp(head(stk)) && (!head(stk).is_none()) && smap.contains_key(head(stk).to_string())) {
        xal_xif_mark_syms(tail(stk), smap, map_put(acc, head(stk).to_string(), true), al_wrap((n + 1)))
    } else {
        xal_xif_mark_syms(tail(stk), smap, acc, al_wrap((n + 1)))
    }
}

/// A name set holding a list's names and a set's keys.
pub fn xal_xif_union_keys(xs: XalStrlist, set_2: XalStrset) -> XalStrset {
    if xs.is_none() {
        set_2
    } else {
        xal_xif_union_keys(tail(xs), map_put(set_2, head(xs), true))
    }
}

/// Only the `(xif-meta ...)` items module `self`'s compile receives grouped by producer (or "" when none), the input of interface phase 2.
pub fn xal_xif_meta_text_for(self_: i64, cbin: String, pbin: String, ibin: String, ictx: Vec<Val>) -> String {
    xal_t21a_meta_text_for(al_at(xal_xif_mods_for(self_, cbin, pbin, ibin, ictx), 0), ictx)
}

/// Phase-2 sibling items for module `self`. While some unit's isolated interface still names a sibling newtype without
/// the t21 marker only its own phase-2 re-derivation adds (`xal-t21a-any-pending-p`), those producers' groups are
/// marked as this build's own (`xal-t21a-relax-pending`), so mutually dependent units refine in the same round; the
/// strict producer check still runs on the final interfaces every object compile reads (fail closed).
pub fn xal_xif_meta_text_refine(self_: i64, cbin: String, pbin: String, ibin: String, ictx: Vec<Val>) -> String {
    xal_xif_meta_text_for(self_, cbin, pbin, ibin, (if al_truthy(&(xal_t21a_any_pending_p(ictx))) { xal_t21a_relax_pending(ictx) } else { ictx }))
}

/// Interface item text for module `self` (or "" when it references no sibling interface names)
pub fn xal_xif_text_for(self_: i64, cbin: String, pbin: String, ibin: String, ictx: Vec<Val>) -> String {
    xal_xif_text_of(xal_xif_mods_for(self_, cbin, pbin, ibin, ictx), cbin, ictx)
}

/// Interface item text grouped by producer with `(xif-unit ...)` boundaries, from an already computed `xal-xif-mods-for` result.
pub fn xal_xif_text_of(ms: Vec<Val>, cbin: String, ictx: Vec<Val>) -> String {
    let mods = al_at(ms, 0);
    let snames = al_at(ms, 1);
    let ustd = xal_xif_ustd_scan(cbin, 0, cbin.len(), al_at(ictx, 4), HashMap::new());
    if ((xal_list_len(map_keys(mods)) == 0) && snames.is_none() && (xal_list_len(map_keys(ustd)) == 0)) {
        ""
    } else {
        xal_t21a_text_of(mods, snames, ustd, ictx)
    }
}

/// Drop extern entries shadowed by a unit's own XIF1-declared generated or typed definitions.
pub fn xal_xif_drop_self<V>(exts: Vec<(String, V)>, self_names: XalStrset, acc: Vec<(String, V)>) -> Vec<(String, V)> {
    if exts.is_none() {
        reverse(acc)
    } else {
        xal_xif_drop_self(tail(exts), self_names, (if self_names.contains_key(head(head(exts))) { acc } else { cons(head(exts), acc) }))
    }
}

/// Combine per-unit structural declaration hashes into one manifest-wide hash for cache coherence.
pub fn xal_collect_global_decls_h16(sums: XalVeclist, has_any: bool, acc: XalStrlist) -> String {
    if sums.is_none() {
        if al_truthy(&(has_any)) {
            xal_hash16_multi(reverse(acc))
        } else {
            ""
        }
    } else {
        let dbin = al_at(head(sums), 7);
        xal_collect_global_decls_h16(tail(sums), (if al_truthy(&(has_any)) { has_any } else { (dbin.len() > 0) }), cons(dbin, acc))
    }
}

