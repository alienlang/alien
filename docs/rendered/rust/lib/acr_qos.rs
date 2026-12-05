// [Alien pure view (rust) | 178 fns, 22 structs | 96 effectful]
// effects: sys-exec=1, spawn=8
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

pub mod acr_qos {
    // export: qosconfig, qos-build-flag-p, qos-config, qos-config-from-environ, qos-config-from-file, qos-enabled-p, qos-parse-cpu-list, qos-format-cpu-list, qos-affinity-syscall-nr, qos-get-affinity, qos-thread-affinity, qos-cpu-count, qos-threads, qos-thread-cpu, qos-set-thread-affinity, qos-pin-worker, qos-pin-workers, qos-pin-tool, qostask, qosreply, qosworkercmd, qoscmd, qosstats, qossubmit, qosdone, qosfailed, qossubmitted, qosprioack, qoscancelack, qosstatsack, qoslaneack, qosstopack, qos-sched-start, qos-sched-start-opts, qos-sched-start-capped, qos-submit, qos-await, qos-call, qos-spawn-lane, qos-set-priority, qos-stats, qos-sched-stop, qos-lane-norm, qosmeter, qosguardmsg, qosnotice, qosdown, qoshandle, qoshandoff, qoshandoffmsg, qos-spawn-quota, qos-charge, qos-release, qos-check-quota, qos-quota-stats, qoshandle-id, qoshandle-worker, qoshandle-guard, qosconfig-enabled, qosconfig-source, qosconfig-pin-workers, qosconfig-heap-quota-kb, qosconfig-mbox-watermark, qoschancmd, qoschanreply, qoschanstats, qossendresult, qosrecvresult, qosaccepted, qosfull, qostimedout, qosdeadconsumer, qosclosed, qosgot, qosempty, qosrecvtimedout, qosrecvclosed, qosrecvdenied, qos-chan-new, qos-chan-bind, qos-try-send, qos-send-backpressure, qos-recv, qos-chan-stats, qos-chan-close

    use acr_supervisor as sup;

    use result as res;

    /// Compile-time `--acr-rt-qos` stamp: the driver's rt-qos entries rewrite this exact form to t.
    // local
    fn qos_build_flag_p() -> bool {
        None
    }

    /// Effective rt-qos configuration: whether QoS enforcement defaults are on, why, and the knob values.
    pub struct QosConfig {
        pub enabled: bool,
        pub source: Symbol,
        pub pin_workers: bool,
        pub heap_quota_kb: i64,
        pub mbox_watermark: i64,
    }

    pub fn make_qosconfig(enabled: bool, source: Symbol, pin_workers: bool, heap_quota_kb: i64, mbox_watermark: i64) -> QosConfig {
        QosConfig { enabled, source, pin_workers, heap_quota_kb, mbox_watermark }
    }

    /// Parse a non-negative decimal integer at [i, n) of s, returning -1 on an empty, non-digit, or
    /// oversized (> 12 digits) field; the bound is checked before multiplying, so it never wraps.
    // local
    fn qos_parse_uint_loop(s: String, i: i64, n: i64, acc: i64) -> i64 {
        if (i >= n) {
            acc
        } else if ((al_at(s, i) >= 48) && (al_at(s, i) <= 57) && (acc < 100000000000)) {
            qos_parse_uint_loop(s, al_wrap((i + 1)), n, al_wrap((al_wrap(((if (acc < 0) { 0 } else { acc }) * 10)) + al_wrap((al_at(s, i) - 48)))))
        } else {
            -1
        }
    }

    /// Parse a whole string as a non-negative decimal integer, or -1 when it is malformed or empty.
    // local
    fn qos_parse_uint(s: Option<String>) -> i64 {
        if (s.is_none() || (s.len() == 0)) {
            -1
        } else {
            qos_parse_uint_loop(s, 0, s.len(), -1)
        }
    }

    /// Index of the first NUL byte at or after i in s, or n when none remains.
    // local
    fn qos_nul_at(s: String, i: i64, n: i64) -> i64 {
        if (i >= n) {
            n
        } else if (al_at(s, i) == 0) {
            i
        } else {
            qos_nul_at(s, al_wrap((i + 1)), n)
        }
    }

    /// Scan NUL-separated KEY=VALUE records from i for the exact prefix pfx.
    // local
    fn qos_environ_scan(env: String, pfx: String, i: i64, n: i64) -> Option<String> {
        if (i >= n) {
            None
        } else {
            let e = qos_nul_at(env, i, n);
            if al_truthy(string_eq_at(env, i, pfx)) {
                (&env[al_wrap((i + pfx.len()))..e] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
            } else {
                qos_environ_scan(env, pfx, al_wrap((e + 1)), n)
            }
        }
    }

    /// Look up one variable in a raw /proc/self/environ image (exact name match), or nil.
    // local
    fn qos_environ_get(env: String, name: String) -> Option<String> {
        qos_environ_scan(env, concat(name, "="), 0, env.len())
    }

    /// Build the effective configuration from a raw environ image and the compile-time stamp; the
    /// knobs are ignored unless rt-qos is enabled, so stray variables never change a non-QoS build.
    pub fn qos_config_from_environ(env: String, build_flag: bool) -> QosConfig {
        let on_env = (qos_environ_get(env, "ALIEN_ACR_RT_QOS") == "1");
        let enabled = (if al_truthy(build_flag) { build_flag } else { on_env });
        let src = (if al_truthy(build_flag) { sym(":flag") } else { (if al_truthy(on_env) { sym(":env") } else { sym(":off") }) });
        let pin = (if al_truthy(enabled) { (qos_environ_get(env, "ALIEN_ACR_PIN_WORKERS") == "1") } else { None });
        let qkb = qos_parse_uint(qos_environ_get(env, "ALIEN_ACR_HEAP_QUOTA_KB"));
        let wm = qos_parse_uint(qos_environ_get(env, "ALIEN_ACR_MBOX_WATERMARK"));
        make_qosconfig(
            enabled,
            src,
            pin,
            (if (al_truthy(enabled) && (qkb > 0)) { qkb } else { 0 }),
            (if (al_truthy(enabled) && (wm > 0)) { wm } else { 0 })
        )
    }

    /// Configuration from a raw environ image file (as /proc/self/environ); a missing, unreadable or
    /// non-regular path is trapped and reads as an empty environment instead of raising.
    // !caps: (!fs-ro !try)
    pub fn qos_config_from_file(path: String, build_flag: bool) -> QosConfig {
        let env = qos_read_proc(path);
        qos_config_from_environ((if env.is_none() { "" } else { env }), build_flag)
    }

    /// Effective rt-qos configuration of the running process.
    // !caps: (!fs-ro !try)
    pub fn qos_config() -> QosConfig {
        qos_config_from_file("/proc/self/environ", qos_build_flag_p())
    }

    /// True when rt-qos was requested by `--acr-rt-qos` or ALIEN_ACR_RT_QOS=1.
    // !caps: (!fs-ro !try)
    pub fn qos_enabled_p() -> bool {
        qosconfig_enabled(qos_config())
    }

    /// Largest CPU id and largest CPU count a cpulist may name (Linux NR_CPUS tops out far below).
    // local
    fn qos_cpu_id_max() -> i64 {
        65535
    }

    /// Push lo..hi (inclusive, ascending) onto a reversed accumulator.
    // local
    fn qos_add_range(lo: i64, hi: i64, acc: Vec<i64>) -> Vec<i64> {
        if (lo > hi) {
            acc
        } else {
            qos_add_range(al_wrap((lo + 1)), hi, cons(lo, acc))
        }
    }

    /// Parse one decimal CPU id at [i, n) as (pair value end); value -1 when there is no digit or the id
    /// exceeds qos-cpu-id-max (checked before each multiply, so accumulation never wraps).
    // local
    fn qos_cpu_num(s: String, i: i64, n: i64, acc: i64, any: bool) -> (i64, i64) {
        if ((i < n) && (al_at(s, i) >= 48) && (al_at(s, i) <= 57)) {
            let v = al_wrap((al_wrap((acc * 10)) + al_wrap((al_at(s, i) - 48))));
            if (v > qos_cpu_id_max()) {
                cons(-1, i)
            } else {
                qos_cpu_num(s, al_wrap((i + 1)), n, v, true)
            }
        } else {
            cons((if al_truthy(any) { acc } else { -1 }), i)
        }
    }

    /// Parse comma-separated `a` / `a-b` tokens strictly from i; nil on any malformed token (signs,
    /// stray bytes, empty fields, reversed ranges) or once more than qos-cpu-id-max + 1 ids accumulate.
    // local
    fn qos_cpu_tokens(s: String, i: i64, n: i64, acc: Vec<i64>, cnt: i64) -> Option<Vec<i64>> {
        let a = qos_cpu_num(s, i, n, 0, None);
        let lo = head(a);
        let j = tail(a);
        if (lo < 0) {
            None
        } else {
            let rng = ((j < n) && (al_at(s, j) == 45));
            let b = (if al_truthy(rng) { qos_cpu_num(s, al_wrap((j + 1)), n, 0, None) } else { cons(lo, j) });
            let hi = head(b);
            let k = tail(b);
            let cnt1 = al_wrap((cnt + al_wrap((al_wrap((hi - lo)) + 1))));
            if ((hi < 0) || (lo > hi) || (cnt1 > al_wrap((qos_cpu_id_max() + 1)))) {
                None
            } else if (k == n) {
                qos_add_range(lo, hi, acc)
            } else if ((al_at(s, k) == 44) && (al_wrap((k + 1)) < n)) {
                qos_cpu_tokens(s, al_wrap((k + 1)), n, qos_add_range(lo, hi, acc), cnt1)
            } else {
                None
            }
        }
    }

    /// End of s with trailing newline, carriage return, space, and tab bytes trimmed.
    // local
    fn qos_trim_end(s: String, n: i64) -> i64 {
        if ((n > 0) &&
            ((al_at(s, al_wrap((n - 1))) == 10) ||
                (al_at(s, al_wrap((n - 1))) == 13) ||
                (al_at(s, al_wrap((n - 1))) == 32) ||
                (al_at(s, al_wrap((n - 1))) == 9))) {
            qos_trim_end(s, al_wrap((n - 1)))
        } else {
            n
        }
    }

    /// Merge two ascending id lists.
    // local
    fn qos_merge(a: Vec<i64>, b: Vec<i64>, acc: Vec<i64>) -> Vec<i64> {
        if a.is_none() {
            append(reverse(acc), b)
        } else if b.is_none() {
            append(reverse(acc), a)
        } else if (head(a) <= head(b)) {
            qos_merge(tail(a), b, cons(head(a), acc))
        } else {
            qos_merge(a, tail(b), cons(head(b), acc))
        }
    }

    /// Deal a list alternately into two halves.
    // local
    fn qos_split(xs: Vec<i64>, a: Vec<i64>, b: Vec<i64>) -> (Vec<i64>, Vec<i64>) {
        if xs.is_none() {
            cons(a, b)
        } else {
            qos_split(tail(xs), cons(head(xs), b), a)
        }
    }

    /// O(n log n) merge sort of an id list (recursion depth is log2 n).
    // local
    fn qos_msort(xs: Vec<i64>) -> Vec<i64> {
        if (xs.is_none() || tail(xs).is_none()) {
            xs
        } else {
            let p = qos_split(xs, None, None);
            qos_merge(qos_msort(head(p)), qos_msort(tail(p)), None)
        }
    }

    /// Drop adjacent duplicates of an ascending list.
    // local
    fn qos_dedup(xs: Vec<i64>, acc: Vec<i64>) -> Vec<i64> {
        if xs.is_none() {
            reverse(acc)
        } else if ((!acc.is_none()) && (head(xs) == head(acc))) {
            qos_dedup(tail(xs), acc)
        } else {
            qos_dedup(tail(xs), cons(head(xs), acc))
        }
    }

    /// Canonical CPU set: ascending with duplicates removed, so procfs readback compares exactly.
    // local
    fn qos_cpu_set(xs: Vec<i64>) -> Vec<i64> {
        qos_dedup(qos_msort(xs), None)
    }

    /// Parse a Linux cpulist (`0-3,8,10-11`, trailing newline allowed) into an ascending, duplicate-free
    /// CPU id list; a malformed list (`-1`, `2x3`, `1--4`, empty fields, reversed ranges) yields nil.
    pub fn qos_parse_cpu_list(s: String) -> Vec<i64> {
        let n = qos_trim_end(s, s.len());
        if (n == 0) {
            None
        } else {
            let r = qos_cpu_tokens(s, 0, n, None, 0);
            if r.is_none() {
                None
            } else {
                qos_cpu_set(r)
            }
        }
    }

    /// Render a CPU id list as a comma-separated cpulist accepted by taskset -c.
    pub fn qos_format_cpu_list(cpus: Vec<i64>) -> String {
        string_join(qos_cpu_strs(cpus, None), ",")
    }

    /// Convert CPU ids to decimal strings, preserving order.
    // local
    fn qos_cpu_strs(cpus: Vec<i64>, acc: Vec<String>) -> Vec<String> {
        if cpus.is_none() {
            reverse(acc)
        } else {
            qos_cpu_strs(tail(cpus), cons(head(cpus).to_string(), acc))
        }
    }

    /// Verified Linux syscall numbers for affinity work: x86-64 203/204/309, AArch64 122/123/168
    /// (asm-generic); -1 for unknown names or targets. Mirrors xa-acr-rt-qos-syscall-nr in the driver.
    pub fn qos_affinity_syscall_nr(target: Symbol, name: Symbol) -> i64 {
        if al_eq(target, sym(":x86-64")) {
            if al_eq(name, sym(":sched_setaffinity")) {
                203
            } else if al_eq(name, sym(":sched_getaffinity")) {
                204
            } else if al_eq(name, sym(":getcpu")) {
                309
            } else {
                -1
            }
        } else if al_eq(target, sym(":aarch64")) {
            if al_eq(name, sym(":sched_setaffinity")) {
                122
            } else if al_eq(name, sym(":sched_getaffinity")) {
                123
            } else if al_eq(name, sym(":getcpu")) {
                168
            } else {
                -1
            }
        } else {
            -1
        }
    }

    /// Verdict sent by a one-shot liveness proxy.
    #[derive(Debug, Clone, PartialEq)]
    pub enum QosProbeMsg {
        QosProbe(i64, bool),
    }

    /// Busy-wait until CLOCK_MONOTONIC has moved past t0 (a few nanoseconds).
    // local
    // !caps: !io
    fn qos_tick_past(t0: i64) -> bool {
        if (sys_time_ns() > t0) {
            true
        } else {
            qos_tick_past(t0)
        }
    }

    /// Per-actor strictly increasing correlation ref: the CLOCK_MONOTONIC tick, returned only after the
    /// clock has moved past it, so two calls in one actor never share a ref; requests pair it with the
    /// requester pid, which makes (pid, ref) unique across actors too.
    // local
    // !caps: !io
    fn qos_fresh_ref() -> i64 {
        let t0 = sys_time_ns();
        qos_tick_past(t0);
        t0
    }

    /// Liveness proxy body: trap exits and link p (a reaped p reports `exit ... noproc` at once), then
    /// unlink and report, so the caller's own links, monitors, and trap flag stay untouched.
    // local
    // !caps: !actors
    fn qos_probe_body<M>(p: Pid<M>, to: Pid<QosProbeMsg>, ref_: i64) -> bool {
        sup::trap_exit(true);
        sup::link(p);
        let __xar_msg = recv_timeout(0); // recv-match
        match __xar_msg {
            None => {
                sup::unlink(p);
                send(to, acr_qos::QosProbeMsg::QosProbe(ref_, true));
                true
            }
            Some(__xar_m) => {
                if ((is_pair(__xar_m) && (head(__xar_m) == sym("exit")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) &&
                    (|q| (q == p))(head(tail(__xar_m)))) {
                    let q = head(tail(__xar_m));
                    send(to, acr_qos::QosProbeMsg::QosProbe(ref_, None));
                    true
                } else {
                    None
                }
            }
        }
    }

    /// True unless p is a reaped local actor; spawns one short-lived proxy, used only on slow paths.
    // local
    // !caps: (!io !actors)
    fn qos_alive_p<M>(p: Pid<M>) -> bool {
        let ref_ = qos_fresh_ref();
        let me: Pid<QosProbeMsg> = self_();
        spawn(
            (|| {
                qos_probe_body(p, me, ref_)
            }),
            None
        );
        let __xar_msg = recv_timeout(5000); // recv-match
        match __xar_msg {
            None => {
                true
            }
            Some(__xar_m) => {
                match __xar_m {
                    acr_qos::QosProbeMsg::QosProbe(r2, alive) if (r2 == ref_) => {
                        alive
                    }
                    _ => None
                }
            }
        }
    }

    /// Exponential liveness-probe backoff in ms: 25, 50, ... capped at 2000.
    // local
    fn qos_next_slice(s: i64) -> i64 {
        if (s >= 1000) {
            2000
        } else {
            al_wrap((s * 2))
        }
    }

    /// Whole milliseconds left before deadline (sys-time-ns), rounded UP so a positive sub-millisecond
    /// remainder still waits 1 ms instead of spinning on `:after 0`; 0 once the deadline has passed.
    // local
    // !caps: !io
    fn qos_ms_left(deadline: i64) -> i64 {
        let rem = al_wrap((deadline - sys_time_ns()));
        if (rem <= 0) {
            0
        } else {
            al_wrap((1 + al_wrap(al_div(al_wrap((rem - 1)), 1000000))))
        }
    }

    /// Quiet-slice wait before the next liveness probe: the slice, capped by the deadline (< 0: none).
    // local
    // !caps: !io
    fn qos_slice_wait(slice: i64, deadline: i64) -> i64 {
        if (deadline < 0) {
            slice
        } else {
            let left = qos_ms_left(deadline);
            if (left < slice) {
                left
            } else {
                slice
            }
        }
    }

    /// Send from a server actor, trapping a raised send failure (a message nested past the wire encoder's
    /// depth limit, a full mailbox): t when the runtime took the message, nil when the send raised. A send to
    /// a dead pid is taken and silently dropped, so dead peers are detected through links or probes instead.
    // local
    // !caps: (!actors !try)
    fn qos_send<M>(p: Pid<M>, msg: M) -> bool {
        let r = xa_try(
            (|| -> bool {
                send(p, msg)
            })
        );
        (vecp(r) && al_eq(al_at(r, 0), sym("ok")))
    }

    /// Skip spaces and tabs from i.
    // local
    fn qos_skip_ws(s: String, i: i64, n: i64) -> i64 {
        if ((i < n) && ((al_at(s, i) == 32) || (al_at(s, i) == 9))) {
            qos_skip_ws(s, al_wrap((i + 1)), n)
        } else {
            i
        }
    }

    /// Value of a `Key:\tvalue` line in a /proc status image, or nil when the key is absent.
    // local
    fn qos_status_field(text: String, key: String) -> Option<String> {
        let pfx = concat(key, ":");
        let p0 = if al_truthy(string_eq_at(text, 0, pfx)) {
            0
        } else {
            string_find(text, concat("\n", pfx), 0)
        };
        let start = (if (p0 < 0) { -1 } else { (if (p0 == 0) { pfx.len() } else { al_wrap((p0 + al_wrap((1 + pfx.len())))) }) });
        if (start < 0) {
            None
        } else {
            let n = text.len();
            let v0 = qos_skip_ws(text, start, n);
            let nl = string_find(text, "\n", v0);
            (&text[v0..(if (nl < 0) { n } else { nl })] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        }
    }

    /// Read a procfs file, or nil when it is missing or vanishes between lookup and read (a thread that
    /// exited, a missing mount): the read is trapped, so no I/O error escapes the Result API.
    // local
    // !caps: (!fs-ro !try)
    fn qos_read_proc(path: String) -> Option<String> {
        let r = xa_try(
            (|| -> String {
                read_file(path)
            })
        );
        if (vecp(r) && al_eq(al_at(r, 0), sym("ok")) && stringp(al_at(r, 1))) {
            al_at(r, 1)
        } else {
            None
        }
    }

    /// Parse Cpus_allowed_list from a status image into an Ok CPU list, or Err :affinity_unavailable.
    // local
    fn qos_affinity_of(text: Option<String>) -> res::Result<Vec<i64>, Symbol> {
        let v = (if text.is_none() { None } else { qos_status_field(text, "Cpus_allowed_list") });
        if v.is_none() {
            res::err(sym(":affinity_unavailable"))
        } else {
            let cpus = qos_parse_cpu_list(v);
            if cpus.is_none() {
                res::err(sym(":affinity_unavailable"))
            } else {
                res::ok(cpus)
            }
        }
    }

    /// CPUs this process may run on (sched_getaffinity view honoring cgroup cpusets).
    // !caps: (!fs-ro !try)
    pub fn qos_get_affinity() -> res::Result<Vec<i64>, Symbol> {
        qos_affinity_of(qos_read_proc("/proc/self/status"))
    }

    /// CPUs one OS thread of this process may run on, or Err :no_such_thread.
    // !caps: (!fs-ro !try)
    pub fn qos_thread_affinity(tid: i64) -> res::Result<Vec<i64>, Symbol> {
        let text = qos_read_proc(concat("/proc/self/task/", tid.to_string(), "/status"));
        if text.is_none() {
            res::err(sym(":no_such_thread"))
        } else {
            qos_affinity_of(text)
        }
    }

    /// Number of CPUs usable by this process (affinity mask, then sysfs online list, then 1).
    // !caps: (!fs-ro !try)
    pub fn qos_cpu_count() -> i64 {
        let __xar_m = qos_get_affinity();
        if false {
            cpus.len()
        } else if false {
            let on = qos_read_proc("/sys/devices/system/cpu/online");
            let n = (if on.is_none() { 0 } else { qos_parse_cpu_list(on).len() });
            if (n > 0) {
                n
            } else {
                1
            }
        } else {
            None
        }
    }

    /// Parse decimal directory names into thread ids, ignoring anything else.
    // local
    fn qos_tids_of(names: Vec<String>, acc: Vec<i64>) -> Vec<i64> {
        if names.is_none() {
            acc
        } else {
            let v = qos_parse_uint(head(names));
            qos_tids_of(tail(names), (if (v > 0) { cons(v, acc) } else { acc }))
        }
    }

    /// Ascending OS thread ids of this process (main thread, ACR workers, dirty I/O, reactor).
    // !caps: (!fs-ro !try)
    pub fn qos_threads() -> Vec<i64> {
        let r = xa_try(
            (|| -> Vec<String> {
                sys_readdir("/proc/self/task")
            })
        );
        if (vecp(r) && al_eq(al_at(r, 0), sym("ok"))) {
            qos_cpu_set(qos_tids_of(al_at(r, 1), None))
        } else {
            None
        }
    }

    /// Index of the last ')' in s (end of the comm field of a stat line), or -1.
    // local
    fn qos_last_paren(s: String, i: i64) -> i64 {
        if (i < 0) {
            -1
        } else if (al_at(s, i) == 41) {
            i
        } else {
            qos_last_paren(s, al_wrap((i - 1)))
        }
    }

    /// Return the k-th space-separated field of s starting at i, or nil.
    // local
    fn qos_nth_field(s: String, i: i64, n: i64, k: i64) -> Option<String> {
        let b = qos_skip_ws(s, i, n);
        let e = string_find(s, " ", b);
        let e1 = (if (e < 0) { n } else { e });
        if (b >= n) {
            None
        } else if (k == 0) {
            (&s[b..e1] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        } else {
            qos_nth_field(s, e1, n, al_wrap((k - 1)))
        }
    }

    /// CPU a thread last ran on (`/proc/self/task/<tid>/stat` field 39, the getcpu view), or -1.
    // !caps: (!fs-ro !try)
    pub fn qos_thread_cpu(tid: i64) -> i64 {
        let st = qos_read_proc(concat("/proc/self/task/", tid.to_string(), "/stat"));
        if st.is_none() {
            -1
        } else {
            let rp = qos_last_paren(st, al_wrap((st.len() - 1)));
            if (rp < 0) {
                -1
            } else {
                let f = qos_nth_field(st, al_wrap((rp + 1)), st.len(), 36);
                qos_parse_uint(f)
            }
        }
    }

    /// True when path is a regular file with at least one execute bit (directories never qualify).
    // local
    // !caps: (!fs-ro !try)
    fn qos_exec_file_p(path: String) -> bool {
        let r = xa_try(
            (|| {
                sys_stat(path)
            })
        );
        if (vecp(r) && al_eq(al_at(r, 0), sym("ok")) && pairp(al_at(r, 1))) {
            let mode = nth(2, al_at(r, 1));
            (numberp(mode) && (((mode & 61440) == 32768) && (!((mode & 73) == 0))))
        } else {
            None
        }
    }

    /// First executable regular taskset among the trusted system bin directories, or nil.
    // !caps: (!fs-ro !try)
    pub fn qos_pin_tool() -> Option<String> {
        if al_truthy(qos_exec_file_p("/usr/bin/taskset")) {
            "/usr/bin/taskset"
        } else if al_truthy(qos_exec_file_p("/bin/taskset")) {
            "/bin/taskset"
        } else if al_truthy(qos_exec_file_p("/usr/local/bin/taskset")) {
            "/usr/local/bin/taskset"
        } else {
            None
        }
    }

    /// True when every element of xs is a member of allowed.
    // local
    fn qos_all_member(xs: Vec<i64>, allowed: Vec<i64>) -> bool {
        if xs.is_none() {
            true
        } else if (member(head(xs), allowed)).is_none() {
            None
        } else {
            qos_all_member(tail(xs), allowed)
        }
    }

    /// Restrict one OS thread to cpus (sched_setaffinity via taskset), verifying the canonical (sorted,
    /// deduplicated) set through procfs. Errors: :empty_cpu_set, :affinity_unavailable,
    /// :cpu_not_allowed (outside the container cpuset), :no_such_thread, :pin_tool_missing,
    /// :pin_denied, :pin_unverified.
    // !caps: (!fs-ro !exec !try)
    pub fn qos_set_thread_affinity(tid: i64, cpus0: Vec<i64>) -> res::Result<Vec<i64>, Symbol> {
        let cpus = qos_cpu_set(cpus0);
        if cpus.is_none() {
            res::err(sym(":empty_cpu_set"))
        } else {
            let __xar_m = qos_get_affinity();
            if false {
                res::err(e)
            } else if false {
                if (!(al_truthy(qos_all_member(cpus, allowed)))) {
                    res::err(sym(":cpu_not_allowed"))
                } else if al_truthy(res::err_p(qos_thread_affinity(tid))) {
                    res::err(sym(":no_such_thread"))
                } else {
                    let tool = qos_pin_tool();
                    if tool.is_none() {
                        res::err(sym(":pin_tool_missing"))
                    } else {
                        let ex = sys_exec(vec![tool, "-p", "-c", qos_format_cpu_list(cpus), tid.to_string()], "");
                        if (!(nth(0, ex) == 0)) {
                            if al_truthy(res::err_p(qos_thread_affinity(tid))) {
                                res::err(sym(":no_such_thread"))
                            } else {
                                res::err(sym(":pin_denied"))
                            }
                        } else {
                            let __xar_m_2 = qos_thread_affinity(tid);
                            if false {
                                if (now == cpus) {
                                    res::ok(now)
                                } else {
                                    res::err(sym(":pin_unverified"))
                                }
                            } else if false {
                                res::err(e)
                            } else {
                                None
                            }
                        }
                    }
                }
            } else {
                None
            }
        }
    }

    /// Pin one OS thread (an ACR worker) to a single CPU.
    // !caps: (!fs-ro !exec !try)
    pub fn qos_pin_worker(tid: i64, cpu: i64) -> res::Result<i64, Symbol> {
        let __xar_m = qos_set_thread_affinity(tid, vec![cpu]);
        if false {
            res::ok(cpu)
        } else if false {
            res::err(e)
        } else {
            None
        }
    }

    /// Best-effort restore of saved (tid . original-cpus) affinities after a partial pin failure.
    // local
    // !caps: (!fs-ro !exec !try)
    fn qos_pin_rollback(saved: Vec<(i64, Vec<i64>)>) -> bool {
        if saved.is_none() {
            true
        } else {
            qos_set_thread_affinity(head(head(saved)), tail(head(saved)));
            qos_pin_rollback(tail(saved))
        }
    }

    /// Pin each thread in tids round-robin over allowed CPUs. A thread that exits meanwhile is skipped;
    /// any other error restores every thread already pinned to its original mask and is returned.
    // local
    // !caps: (!fs-ro !exec !try)
    fn qos_pin_loop(tids: Vec<i64>, cpus: Vec<i64>, all: Vec<i64>, acc: Vec<(i64, i64)>, saved: Vec<(i64, Vec<i64>)>) -> res::Result<Vec<(i64, i64)>, Symbol> {
        if tids.is_none() {
            res::ok(reverse(acc))
        } else {
            let tid = head(tids);
            let cpu = (if cpus.is_none() { head(all) } else { head(cpus) });
            let rest = (if cpus.is_none() { tail(all) } else { tail(cpus) });
            let __xar_m = qos_thread_affinity(tid);
            if false {
                qos_pin_loop(tail(tids), cpus, all, acc, saved)
            } else if false {
                let __xar_m_2 = qos_pin_worker(tid, cpu);
                if false {
                    qos_pin_loop(tail(tids), rest, all, cons(cons(tid, cpu), acc), cons(cons(tid, orig), saved))
                } else if false {
                    if al_eq(e, sym(":no_such_thread")) {
                        qos_pin_loop(tail(tids), cpus, all, acc, saved)
                    } else {
                        qos_pin_rollback(cons(cons(tid, orig), saved));
                        res::err(e)
                    }
                } else {
                    None
                }
            } else {
                None
            }
        }
    }

    /// Remove one id from an ascending id list.
    // local
    fn qos_drop_id(xs: Vec<i64>, id: i64, acc: Vec<i64>) -> Vec<i64> {
        if xs.is_none() {
            reverse(acc)
        } else if (head(xs) == id) {
            qos_drop_id(tail(xs), id, acc)
        } else {
            qos_drop_id(tail(xs), id, cons(head(xs), acc))
        }
    }

    /// Pin every non-main OS thread (ACR scheduler workers plus I/O helpers) to its own allowed CPU,
    /// returning (tid . cpu) pairs; a failure leaves no thread partially pinned (see qos-pin-loop).
    // !caps: (!fs-ro !exec !try)
    pub fn qos_pin_workers() -> res::Result<Vec<(i64, i64)>, Symbol> {
        let __xar_m = qos_get_affinity();
        if false {
            res::err(e)
        } else if false {
            let self_link = sys_readlink("/proc/self");
            let main_tid = (if self_link.is_none() { -1 } else { qos_parse_uint(self_link) });
            let all = qos_threads();
            let tids = (if (main_tid > 0) { qos_drop_id(all, main_tid, None) } else { (if all.is_none() { None } else { tail(all) }) });
            if all.is_none() {
                res::err(sym(":no_such_thread"))
            } else {
                qos_pin_loop(tids, allowed, allowed, None, None)
            }
        } else {
            None
        }
    }

    /// Map any lane symbol onto :high, :normal, or :low (unknown lanes run as :normal).
    pub fn qos_lane_norm(lane: Symbol) -> Symbol {
        if al_eq(lane, sym(":high")) {
            sym(":high")
        } else if al_eq(lane, sym(":low")) {
            sym(":low")
        } else {
            sym(":normal")
        }
    }

    /// Telemetry snapshot: counters keyed "submitted.<lane>", "done.<lane>", "queued.<lane>",
    /// "dispatched.<lane>", "maxwait_us.<lane>", "failed", "aged", "burst", "reprioritized",
    /// "reprio_rejected", "canceled", "abandoned", "workers", "idle", "pinned", "rejected", "cap".
    pub type QosStats = HashMap<String, i64>;

    /// One submitted unit of work: a scheduler-assigned id (strictly increasing per scheduler) and the
    /// submitter's sys-time-ns stamp.
    pub struct QosTask<A, R> {
        pub id: i64,
        pub lane: Symbol,
        pub arg: A,
        pub reply_to: Pid<QosReply<R>>,
        pub submit_ns: i64,
    }

    pub fn make_qostask<A, R>(id: i64, lane: Symbol, arg: A, reply_to: Pid<QosReply<R>>, submit_ns: i64) -> QosTask<A, R> {
        QosTask { id, lane, arg, reply_to, submit_ns }
    }

    /// Replies sent by the dispatcher. Every admitted task gets exactly one terminal QosDone or
    /// QosFailed, unless its caller canceled it first (qos-call timeout). Task ids are only unique per
    /// scheduler, so terminal replies carry the dispatcher's pid (sched) to keep schedulers apart.
    #[derive(Debug, Clone, PartialEq)]
    pub enum QosReply<R> {
        QosDone(Pid<Symbol>, i64, Symbol, R, i64, i64),
        QosFailed(Pid<Symbol>, i64, Symbol),
        QosSubmitted(i64, i64, bool),
        QosPrioAck(i64, bool),
        QosCancelAck(i64, Symbol),
        QosStatsAck(i64, QosStats),
        QosLaneAck(i64, i64),
        QosStopAck(i64, bool),
    }

    /// Commands accepted by a lane worker actor.
    #[derive(Debug, Clone, PartialEq)]
    pub enum QosWorkerCmd<A, R> {
        QosRun(QosTask<A, R>),
    }

    /// Commands accepted by the QoS dispatcher actor (workers report results through it, so the
    /// dispatcher alone decides each task's terminal outcome).
    #[derive(Debug, Clone, PartialEq)]
    pub enum QosCmd<A, R> {
        QosSubmit(i64, Symbol, A, Pid<QosReply<R>>, i64),
        QosResult(Pid<QosWorkerCmd<A, R>>, i64, R, i64, i64),
        QosSetPrio(i64, i64, Symbol, Pid<QosReply<R>>),
        QosCancel(i64, i64, Pid<QosReply<R>>),
        QosAddLane(i64, Symbol, i64, Pid<QosReply<R>>),
        QosStatsReq(i64, Pid<QosReply<R>>),
        QosSchedStop(i64, Pid<QosReply<R>>),
    }

    /// Persistent two-list FIFO of queued tasks with its length.
    pub struct QosQueue<A, R> {
        pub front: Vec<QosTask<A, R>>,
        pub back: Vec<QosTask<A, R>>,
        pub n: i64,
    }

    pub fn make_qosqueue<A, R>(front: Vec<QosTask<A, R>>, back: Vec<QosTask<A, R>>, n: i64) -> QosQueue<A, R> {
        QosQueue { front, back, n }
    }

    /// Dispatcher state: per-lane queues, idle workers by class (:any or a dedicated lane), busy
    /// assignments, worker classes, counters, the consecutive higher-lane streak, policy knobs, the
    /// per-lane queue cap, the last assigned task id, and in-flight ids whose callers gave up.
    pub struct QosSt<A, R> {
        pub hi: QosQueue<A, R>,
        pub nm: QosQueue<A, R>,
        pub lo: QosQueue<A, R>,
        pub idle: HashMap<Symbol, Vec<Pid<QosWorkerCmd<A, R>>>>,
        pub busy: HashMap<Pid<QosWorkerCmd<A, R>>, QosTask<A, R>>,
        pub classes: HashMap<Pid<QosWorkerCmd<A, R>>, Symbol>,
        pub ctr: HashMap<String, i64>,
        pub streak: i64,
        pub aging_ns: i64,
        pub burst: i64,
        pub cap: i64,
        pub seq: i64,
        pub abandoned: HashMap<i64, bool>,
    }

    pub fn make_qosst<A, R>(hi: QosQueue<A, R>, nm: QosQueue<A, R>, lo: QosQueue<A, R>, idle: HashMap<Symbol, Vec<Pid<QosWorkerCmd<A, R>>>>, busy: HashMap<Pid<QosWorkerCmd<A, R>>, QosTask<A, R>>, classes: HashMap<Pid<QosWorkerCmd<A, R>>, Symbol>, ctr: HashMap<String, i64>, streak: i64, aging_ns: i64, burst: i64, cap: i64, seq: i64, abandoned: HashMap<i64, bool>) -> QosSt<A, R> {
        QosSt { hi, nm, lo, idle, busy, classes, ctr, streak, aging_ns, burst, cap, seq, abandoned }
    }

    /// Empty task queue.
    // local
    fn qos_q_empty<A, R>() -> QosQueue<A, R> {
        make_qosqueue(None, None, 0)
    }

    /// Append a task at the back of a queue.
    // local
    fn qos_q_push<A, R>(q: QosQueue<A, R>, t0: QosTask<A, R>) -> QosQueue<A, R> {
        make_qosqueue(qosqueue_front(q), cons(t0, qosqueue_back(q)), al_wrap((qosqueue_n(q) + 1)))
    }

    /// Normalize a queue so a non-empty queue always has a non-empty front.
    // local
    fn qos_q_norm<A, R>(q: QosQueue<A, R>) -> QosQueue<A, R> {
        if (qosqueue_front(q).is_none() && (!qosqueue_back(q).is_none())) {
            make_qosqueue(reverse(qosqueue_back(q)), None, qosqueue_n(q))
        } else {
            q
        }
    }

    /// Oldest queued task of a normalized queue, or nil (never reverses: callers persist qos-q-norm).
    // local
    fn qos_q_head<A, R>(q: QosQueue<A, R>) -> Option<QosTask<A, R>> {
        if qosqueue_front(q).is_none() {
            None
        } else {
            head(qosqueue_front(q))
        }
    }

    /// Normalized queue without its oldest task.
    // local
    fn qos_q_pop<A, R>(q: QosQueue<A, R>) -> QosQueue<A, R> {
        let q1 = qos_q_norm(q);
        if qosqueue_front(q1).is_none() {
            q1
        } else {
            qos_q_norm(make_qosqueue(tail(qosqueue_front(q1)), qosqueue_back(q1), al_wrap((qosqueue_n(q1) - 1))))
        }
    }

    /// Remove the first task with id from a list, returning (pair found-task remaining-list).
    /// Clamp millisecond durations so multiplying by 1_000_000 ns never wraps i64.
    // local
    fn qos_bounded_ms(ms: i64) -> i64 {
        if (ms <= 0) {
            0
        } else if (ms > 1000000000) {
            1000000000
        } else {
            ms
        }
    }

    /// Remove the task with id owned by owner (when owner is non-nil) from xs.
    // local
    fn qos_take_id_for<A, R>(xs: Vec<QosTask<A, R>>, id: i64, owner: Option<Pid<QosReply<R>>>, pre: Vec<QosTask<A, R>>) -> (Option<QosTask<A, R>>, Vec<QosTask<A, R>>) {
        if xs.is_none() {
            cons(None, reverse(pre))
        } else if ((qostask_id(head(xs)) == id) && (owner.is_none() || (qostask_reply_to(head(xs)) == owner))) {
            cons(head(xs), append(reverse(pre), tail(xs)))
        } else {
            qos_take_id_for(tail(xs), id, owner, cons(head(xs), pre))
        }
    }

    /// Remove the task with id owned by owner (when non-nil) from a queue, returning (pair found-task new-queue).
    // local
    fn qos_q_remove_for<A, R>(q: QosQueue<A, R>, id: i64, owner: Option<Pid<QosReply<R>>>) -> (Option<QosTask<A, R>>, QosQueue<A, R>) {
        let all = append(qosqueue_front(q), reverse(qosqueue_back(q)));
        let hit = qos_take_id_for(all, id, owner, None);
        if head(hit).is_none() {
            cons(None, q)
        } else {
            cons(head(hit), make_qosqueue(tail(hit), None, al_wrap((qosqueue_n(q) - 1))))
        }
    }

    /// Add delta to one named counter.
    // local
    fn qos_bump(ctr: HashMap<String, i64>, k: String, delta: i64) -> HashMap<String, i64> {
        map_put(ctr, k, al_wrap((al_map_get_or(ctr, k, 0) + delta)))
    }

    /// Raise one named counter to at least v.
    // local
    fn qos_raise(ctr: HashMap<String, i64>, k: String, v: i64) -> HashMap<String, i64> {
        if (v > al_map_get_or(ctr, k, 0)) {
            map_put(ctr, k, v)
        } else {
            ctr
        }
    }

    /// Short lane label used in counter keys.
    // local
    fn qos_lane_key(lane: Symbol) -> String {
        if al_eq(lane, sym(":high")) {
            "high"
        } else if al_eq(lane, sym(":low")) {
            "low"
        } else {
            "normal"
        }
    }

    /// Queue of one lane.
    // local
    fn qos_st_queue<A, R>(st: QosSt<A, R>, lane: Symbol) -> QosQueue<A, R> {
        if al_eq(lane, sym(":high")) {
            qosst_hi(st)
        } else if al_eq(lane, sym(":low")) {
            qosst_lo(st)
        } else {
            qosst_nm(st)
        }
    }

    /// Replace all three lane queues.
    // local
    fn qos_st_set_queues<A, R>(st: QosSt<A, R>, hi: QosQueue<A, R>, nm: QosQueue<A, R>, lo: QosQueue<A, R>) -> QosSt<A, R> {
        make_qosst(
            hi,
            nm,
            lo,
            qosst_idle(st),
            qosst_busy(st),
            qosst_classes(st),
            qosst_ctr(st),
            qosst_streak(st),
            qosst_aging_ns(st),
            qosst_burst(st),
            qosst_cap(st),
            qosst_seq(st),
            qosst_abandoned(st)
        )
    }

    /// Replace the queue of one lane.
    // local
    fn qos_st_set_queue<A, R>(st: QosSt<A, R>, lane: Symbol, q: QosQueue<A, R>) -> QosSt<A, R> {
        qos_st_set_queues(st, (if al_eq(lane, sym(":high")) { q } else { qosst_hi(st) }), (if al_eq(lane, sym(":normal")) { q } else { qosst_nm(st) }), (if al_eq(lane, sym(":low")) { q } else { qosst_lo(st) }))
    }

    /// Persist normalized lane queues, so peeking a head never re-reverses a backlog (amortized O(1)).
    // local
    fn qos_st_norm<A, R>(st: QosSt<A, R>) -> QosSt<A, R> {
        qos_st_set_queues(st, qos_q_norm(qosst_hi(st)), qos_q_norm(qosst_nm(st)), qos_q_norm(qosst_lo(st)))
    }

    /// Replace the worker bookkeeping maps.
    // local
    fn qos_st_set_workers<A, R>(st: QosSt<A, R>, idle: HashMap<Symbol, Vec<Pid<QosWorkerCmd<A, R>>>>, busy: HashMap<Pid<QosWorkerCmd<A, R>>, QosTask<A, R>>, classes: HashMap<Pid<QosWorkerCmd<A, R>>, Symbol>) -> QosSt<A, R> {
        make_qosst(
            qosst_hi(st),
            qosst_nm(st),
            qosst_lo(st),
            idle,
            busy,
            classes,
            qosst_ctr(st),
            qosst_streak(st),
            qosst_aging_ns(st),
            qosst_burst(st),
            qosst_cap(st),
            qosst_seq(st),
            qosst_abandoned(st)
        )
    }

    /// Replace the counters and streak.
    // local
    fn qos_st_set_ctr<A, R>(st: QosSt<A, R>, ctr: HashMap<String, i64>, streak: i64) -> QosSt<A, R> {
        make_qosst(
            qosst_hi(st),
            qosst_nm(st),
            qosst_lo(st),
            qosst_idle(st),
            qosst_busy(st),
            qosst_classes(st),
            ctr,
            streak,
            qosst_aging_ns(st),
            qosst_burst(st),
            qosst_cap(st),
            qosst_seq(st),
            qosst_abandoned(st)
        )
    }

    /// Replace the last assigned id and the abandoned set.
    // local
    fn qos_st_set_ids<A, R>(st: QosSt<A, R>, seq: i64, abandoned: HashMap<i64, bool>) -> QosSt<A, R> {
        make_qosst(
            qosst_hi(st),
            qosst_nm(st),
            qosst_lo(st),
            qosst_idle(st),
            qosst_busy(st),
            qosst_classes(st),
            qosst_ctr(st),
            qosst_streak(st),
            qosst_aging_ns(st),
            qosst_burst(st),
            qosst_cap(st),
            seq,
            abandoned
        )
    }

    /// Bump one counter, keeping the streak.
    // local
    fn qos_st_bump<A, R>(st: QosSt<A, R>, k: String) -> QosSt<A, R> {
        qos_st_set_ctr(st, qos_bump(qosst_ctr(st), k, 1), qosst_streak(st))
    }

    /// Idle worker list of one class.
    // local
    fn qos_idle_of<A, R>(st: QosSt<A, R>, cls: Symbol) -> Vec<Pid<QosWorkerCmd<A, R>>> {
        al_map_get_or(qosst_idle(st), cls, None)
    }

    /// Wait of a normalized queue head at now (clamped at 0, so a stamp ahead of the dispatcher's clock
    /// never reads as empty), or -1 strictly for an empty queue.
    // local
    fn qos_head_wait<A, R>(q: QosQueue<A, R>, now: i64) -> i64 {
        let h = qos_q_head(q);
        if h.is_none() {
            -1
        } else {
            let w = al_wrap((now - qostask_submit_ns(h)));
            if (w < 0) {
                0
            } else {
                w
            }
        }
    }

    /// The dispatcher's own pid, stamped on terminal replies (only ever called inside the dispatcher).
    // local
    // !caps: !actors
    fn qos_me() -> Pid<Symbol> {
        self_()
    }

    /// Terminal failure reply for task tk.
    // local
    // !caps: (!actors !try)
    fn qos_send_failed<A, R>(tk: QosTask<A, R>) -> bool {
        qos_send(qostask_reply_to(tk), acr_qos::QosReply::QosFailed(qos_me(), qostask_id(tk), qostask_lane(tk)))
    }

    /// Choose the lane a general worker serves next (weighted round-robin with aging) from a state
    /// whose queues are normalized. While :high work waits it wins, except that after `burst`
    /// consecutive higher-lane picks with lower work waiting the oldest lower head is served (:burst),
    /// so :high keeps its latency yet :normal/:low get at least 1/(burst+1) of dispatches. Without :high
    /// work, :normal wins over :low unless the :low head has waited aging-ns (then they alternate 1:1,
    /// :aged) or the burst share is due. Returns (pair lane reason) with reason :aged, :burst, or
    /// :strict, or a nil lane when every queue is empty.
    // local
    fn qos_pick_lane<A, R>(st: QosSt<A, R>, now: i64) -> (Option<Symbol>, Symbol) {
        let wh = qos_head_wait(qosst_hi(st), now);
        let wn = qos_head_wait(qosst_nm(st), now);
        let wl = qos_head_wait(qosst_lo(st), now);
        let share = (qosst_streak(st) >= qosst_burst(st));
        let lower = (if ((wl >= 0) && (wl >= wn)) { sym(":low") } else { (if (wn >= 0) { sym(":normal") } else { None }) });
        if (wh >= 0) {
            if (al_truthy(share) && (!lower.is_none())) {
                cons(lower, sym(":burst"))
            } else {
                cons(sym(":high"), sym(":strict"))
            }
        } else if ((wn >= 0) && (wl >= 0)) {
            if ((wl >= qosst_aging_ns(st)) && (qosst_streak(st) >= 1)) {
                cons(sym(":low"), sym(":aged"))
            } else if al_truthy(share) {
                cons(sym(":low"), sym(":burst"))
            } else {
                cons(sym(":normal"), sym(":strict"))
            }
        } else if (wn >= 0) {
            cons(sym(":normal"), sym(":strict"))
        } else if (wl >= 0) {
            cons(sym(":low"), sym(":strict"))
        } else {
            cons(None, sym(":strict"))
        }
    }

    /// Hand task to worker w, recording it busy and updating wait counters. A task the runtime cannot
    /// forward (its argument nested past the wire depth limit) fails alone with QosFailed (counter
    /// "undeliverable") and w is offered the next task, so the dispatcher itself never dies of it.
    // local
    // !caps: (!io !actors !try)
    fn qos_dispatch<A, R>(st: QosSt<A, R>, w: Pid<QosWorkerCmd<A, R>>, task: QosTask<A, R>, now: i64) -> QosSt<A, R> {
        if (!(al_truthy(qos_send(w, acr_qos::QosWorkerCmd::QosRun(task))))) {
            qos_send_failed(task);
            qos_assign(qos_st_bump(st, "undeliverable"), w, al_map_get_or(qosst_classes(st), w, sym(":any")))
        } else {
            let lane = qostask_lane(task);
            let k = qos_lane_key(lane);
            let ctr = qos_raise(qos_bump(qosst_ctr(st), concat("dispatched.", k), 1), concat("maxwait_us.", k), al_wrap(al_div(al_wrap((now - qostask_submit_ns(task))), 1000)));
            qos_st_set_workers(qos_st_set_ctr(st, ctr, qosst_streak(st)), qosst_idle(st), map_put(qosst_busy(st), w, task), qosst_classes(st))
        }
    }

    /// Park an idle worker of class cls on its idle list.
    // local
    fn qos_park_idle<A, R>(st: QosSt<A, R>, w: Pid<QosWorkerCmd<A, R>>, cls: Symbol) -> QosSt<A, R> {
        let idle = qosst_idle(st);
        qos_st_set_workers(st, map_put(idle, cls, cons(w, al_map_get_or(idle, cls, None))), map_del(qosst_busy(st), w), qosst_classes(st))
    }

    /// Give an idle worker of class cls its next task, or park it on the idle list for its class.
    // local
    // !caps: (!io !actors !try)
    fn qos_assign<A, R>(st0: QosSt<A, R>, w: Pid<QosWorkerCmd<A, R>>, cls: Symbol) -> QosSt<A, R> {
        let st = qos_st_norm(st0);
        let now = sys_time_ns();
        let pick = (if al_eq(cls, sym(":any")) { qos_pick_lane(st, now) } else { cons(cls, sym(":strict")) });
        let lane0 = head(pick);
        if lane0.is_none() {
            qos_park_idle(st, w, cls)
        } else {
            let lane = qos_lane_norm(lane0);
            let q = qos_st_queue(st, lane);
            let task = qos_q_head(q);
            if task.is_none() {
                qos_park_idle(st, w, cls)
            } else {
                let st1 = qos_st_set_queue(st, lane, qos_q_pop(q));
                let others = (if al_eq(lane, sym(":high")) { al_wrap((qosqueue_n(qosst_nm(st1)) + qosqueue_n(qosst_lo(st1)))) } else { (if al_eq(lane, sym(":normal")) { qosqueue_n(qosst_lo(st1)) } else { 0 }) });
                let reason = tail(pick);
                let streak = (if (!(al_eq(cls, sym(":any")))) { qosst_streak(st1) } else { (if (al_eq(reason, sym(":strict")) && (others > 0)) { al_wrap((qosst_streak(st1) + 1)) } else { 0 }) });
                let ctr0 = qosst_ctr(st1);
                let ctr = (if al_eq(reason, sym(":aged")) { qos_bump(ctr0, "aged", 1) } else { (if al_eq(reason, sym(":burst")) { qos_bump(ctr0, "burst", 1) } else { ctr0 }) });
                qos_dispatch(qos_st_set_ctr(st1, ctr, streak), w, task, now)
            }
        }
    }

    /// Re-offer queued work to each worker in ws (each is parked again when nothing suits it).
    // local
    // !caps: (!io !actors !try)
    fn qos_assign_all<A, R>(st: QosSt<A, R>, ws: Vec<Pid<QosWorkerCmd<A, R>>>, cls: Symbol) -> QosSt<A, R> {
        if ws.is_none() {
            st
        } else {
            qos_assign_all(qos_assign(st, head(ws), cls), tail(ws), cls)
        }
    }

    /// Re-offer queued work to every idle worker of the given classes, in order.
    // local
    // !caps: (!io !actors !try)
    fn qos_pump_classes<A, R>(st: QosSt<A, R>, cs: Vec<Symbol>) -> QosSt<A, R> {
        if cs.is_none() {
            st
        } else {
            let cls = head(cs);
            let ws = qos_idle_of(st, cls);
            let st1 = qos_st_set_workers(st, map_put(qosst_idle(st), cls, None), qosst_busy(st), qosst_classes(st));
            qos_pump_classes(qos_assign_all(st1, ws, cls), tail(cs))
        }
    }

    /// Dispatch queued work onto idle eligible workers (dedicated lanes first, then general workers);
    /// run after a task changes lane so an idle reserved worker picks it up at once.
    // local
    // !caps: (!io !actors !try)
    fn qos_pump<A, R>(st: QosSt<A, R>) -> QosSt<A, R> {
        qos_pump_classes(st, vec![sym(":high"), sym(":normal"), sym(":low"), sym(":any")])
    }

    /// Lane worker loop: run worker-fn on each task and report the result (and the observed wait) to
    /// the dispatcher, which relays the single terminal reply to the submitter.
    // local
    // !caps: (!io !actors !e)
    fn qos_worker_loop<A, R>(sched: Pid<QosCmd<A, R>>, worker_fn: impl Fn(A) -> R) -> Symbol {
        let me: Pid<QosWorkerCmd<A, R>> = self_();
        let __xar_msg = recv(); // recv-match
        match __xar_msg {
            acr_qos::QosWorkerCmd::QosRun(task) => {
                let t0 = sys_time_ns();
                let v = worker_fn(qostask_arg(task));
                let t1 = sys_time_ns();
                send(
                    sched,
                    acr_qos::QosCmd::QosResult(
                        me,
                        qostask_id(task),
                        v,
                        al_wrap((t0 - qostask_submit_ns(task))),
                        al_wrap((t1 - t0))
                    )
                );
                qos_worker_loop(sched, worker_fn)
            }
            _ => {
                qos_worker_loop(sched, worker_fn)
            }
        }
    }

    /// Spawn one worker linked to the exit-trapping dispatcher.
    // local
    // !caps: (!io !actors !e)
    fn qos_spawn_worker<A, R>(sched: Pid<QosCmd<A, R>>, worker_fn: impl Fn(A) -> R) -> Pid<QosWorkerCmd<A, R>> {
        let w: Pid<QosWorkerCmd<A, R>> = spawn(
            (|| {
                qos_worker_loop(sched, worker_fn)
            }),
            None
        );
        sup::link(w);
        w
    }

    /// Spawn n workers of class cls, registering each and offering it queued work.
    // local
    // !caps: (!io !actors !try !e)
    fn qos_add_workers<A, R>(st: QosSt<A, R>, sched: Pid<QosCmd<A, R>>, worker_fn: impl Fn(A) -> R, cls: Symbol, n: i64) -> QosSt<A, R> {
        if (n <= 0) {
            st
        } else {
            let w = qos_spawn_worker(sched, worker_fn);
            let st1 = qos_st_set_workers(st, qosst_idle(st), qosst_busy(st), map_put(qosst_classes(st), w, cls));
            qos_add_workers(qos_assign(st1, w, cls), sched, worker_fn, cls, al_wrap((n - 1)))
        }
    }

    /// Pick an idle worker able to run a task of lane: a dedicated lane worker first, then a general one.
    /// Returns (pair class-or-nil worker-list).
    // local
    fn qos_find_idle<A, R>(st: QosSt<A, R>, lane: Symbol) -> (Option<Symbol>, Vec<Pid<QosWorkerCmd<A, R>>>) {
        let ded = qos_idle_of(st, lane);
        if (!ded.is_none()) {
            cons(lane, ded)
        } else {
            let gen = qos_idle_of(st, sym(":any"));
            if gen.is_none() {
                cons(None, None)
            } else {
                cons(sym(":any"), gen)
            }
        }
    }

    /// Admit one submitted task under the next id: acknowledge the submitter (QosSubmitted), then
    /// dispatch it to a suitable idle worker, append it to its lane queue, or reject it with QosFailed
    /// (counter "rejected") when that queue already holds `cap` tasks. A submit stamp ahead of the
    /// dispatcher's clock is clamped to now, so reported waits are never negative.
    // local
    // !caps: (!io !actors !try)
    fn qos_admit<A, R>(st0: QosSt<A, R>, ref_: i64, task0: QosTask<A, R>) -> QosSt<A, R> {
        let now = sys_time_ns();
        let task = if (qostask_submit_ns(task0) > now) {
            make_qostask(
                qostask_id(task0),
                qostask_lane(task0),
                qostask_arg(task0),
                qostask_reply_to(task0),
                now
            )
        } else {
            task0
        };
        let lane = qostask_lane(task);
        let id = qostask_id(task);
        let from = qostask_reply_to(task);
        let st = qos_st_set_ids(qos_st_bump(st0, concat("submitted.", qos_lane_key(lane))), id, qosst_abandoned(st0));
        let hit = qos_find_idle(st, lane);
        let cls = head(hit);
        if (cls.is_none() && (qosqueue_n(qos_st_queue(st, lane)) >= qosst_cap(st))) {
            qos_send(from, acr_qos::QosReply::QosSubmitted(ref_, id, None));
            qos_send_failed(task);
            qos_st_bump(st, "rejected")
        } else if cls.is_none() {
            qos_send(from, acr_qos::QosReply::QosSubmitted(ref_, id, true));
            qos_st_set_queue(st, lane, qos_q_push(qos_st_queue(st, lane), task))
        } else {
            qos_send(from, acr_qos::QosReply::QosSubmitted(ref_, id, true));
            let ws = tail(hit);
            let st2 = qos_st_set_workers(st, map_put(qosst_idle(st), cls, tail(ws)), qosst_busy(st), qosst_classes(st));
            qos_dispatch(st2, head(ws), task, sys_time_ns())
        }
    }

    /// Remove a queued task by id owned by owner (when non-nil) from whichever lane holds it.
    // local
    fn qos_remove_any_for<A, R>(st: QosSt<A, R>, id: i64, owner: Option<Pid<QosReply<R>>>) -> (Option<QosTask<A, R>>, QosSt<A, R>) {
        let h = qos_q_remove_for(qosst_hi(st), id, owner);
        if (!head(h).is_none()) {
            cons(head(h), qos_st_set_queue(st, sym(":high"), tail(h)))
        } else {
            let n = qos_q_remove_for(qosst_nm(st), id, owner);
            if (!head(n).is_none()) {
                cons(head(n), qos_st_set_queue(st, sym(":normal"), tail(n)))
            } else {
                let l = qos_q_remove_for(qosst_lo(st), id, owner);
                if (!head(l).is_none()) {
                    cons(head(l), qos_st_set_queue(st, sym(":low"), tail(l)))
                } else {
                    cons(None, st)
                }
            }
        }
    }

    /// Move a queued task owned by from (its submitter, like a cancel) to another lane, keeping its submit
    /// stamp and honoring the target lane cap; (pair outcome new-state) with outcome :moved, :same,
    /// :capped, or :missing (also for another actor's task, so ids cannot be hijacked).
    // local
    fn qos_reprio<A, R>(st: QosSt<A, R>, id: i64, lane: Symbol, from: Pid<QosReply<R>>) -> (Symbol, QosSt<A, R>) {
        let rm = qos_remove_any_for(st, id, from);
        let found = head(rm);
        if found.is_none() {
            cons(sym(":missing"), st)
        } else if al_eq(qostask_lane(found), lane) {
            cons(sym(":same"), st)
        } else if (qosqueue_n(qos_st_queue(st, lane)) >= qosst_cap(st)) {
            cons(sym(":capped"), qos_st_bump(st, "reprio_rejected"))
        } else {
            let st1 = qos_st_bump(tail(rm), "reprioritized");
            let moved = make_qostask(
                qostask_id(found),
                lane,
                qostask_arg(found),
                qostask_reply_to(found),
                qostask_submit_ns(found)
            );
            cons(sym(":moved"), qos_st_set_queue(st1, lane, qos_q_push(qos_st_queue(st1, lane), moved)))
        }
    }

    /// True when some busy worker in ws runs the task with id owned by owner.
    // local
    fn qos_busy_id_for_p<A, R>(ws: Vec<Pid<QosWorkerCmd<A, R>>>, busy: HashMap<Pid<QosWorkerCmd<A, R>>, QosTask<A, R>>, id: i64, owner: Pid<QosReply<R>>) -> bool {
        if ws.is_none() {
            None
        } else if al_truthy({
            let tsk = busy.get(head(ws));
            ((qostask_id(tsk) == id) && (qostask_reply_to(tsk) == owner))
        }) {
            true
        } else {
            qos_busy_id_for_p(tail(ws), busy, id, owner)
        }
    }

    /// Count all idle workers across classes.
    // local
    fn qos_idle_count<A, R>(idle: HashMap<Symbol, Vec<Pid<QosWorkerCmd<A, R>>>>) -> i64 {
        al_wrap((al_wrap(((al_map_get_or(idle, sym(":any"), None)).len() + (al_map_get_or(idle, sym(":high"), None)).len())) + al_wrap(((al_map_get_or(idle, sym(":normal"), None)).len() + (al_map_get_or(idle, sym(":low"), None)).len()))))
    }

    /// Telemetry snapshot of the dispatcher state.
    // local
    fn qos_snapshot<A, R>(st: QosSt<A, R>) -> QosStats {
        map_put(map_put(map_put(map_put(map_put(map_put(map_put(qosst_ctr(st), "queued.high", qosqueue_n(qosst_hi(st))), "queued.normal", qosqueue_n(qosst_nm(st))), "queued.low", qosqueue_n(qosst_lo(st))), "workers", qosst_classes(st).len()), "idle", qos_idle_count(qosst_idle(st))), "abandoned", qosst_abandoned(st).len()), "cap", qosst_cap(st))
    }

    /// Reply QosFailed to every task in a list.
    // local
    // !caps: (!actors !try)
    fn qos_fail_list<A, R>(xs: Vec<QosTask<A, R>>) -> bool {
        if xs.is_none() {
            true
        } else {
            qos_send_failed(head(xs));
            qos_fail_list(tail(xs))
        }
    }

    /// Fail every queued task of a queue.
    // local
    // !caps: (!actors !try)
    fn qos_fail_queue<A, R>(q: QosQueue<A, R>) -> bool {
        qos_fail_list(qosqueue_front(q));
        qos_fail_list(reverse(qosqueue_back(q)))
    }

    /// Remove one pid from a worker list.
    // local
    fn qos_remove_pid<A, R>(ws: Vec<Pid<QosWorkerCmd<A, R>>>, w: Pid<QosWorkerCmd<A, R>>, acc: Vec<Pid<QosWorkerCmd<A, R>>>) -> Vec<Pid<QosWorkerCmd<A, R>>> {
        if ws.is_none() {
            reverse(acc)
        } else if (head(ws) == w) {
            qos_remove_pid(tail(ws), w, acc)
        } else {
            qos_remove_pid(tail(ws), w, cons(head(ws), acc))
        }
    }

    /// Complete the task worker w reported: relay QosDone to its submitter unless the caller abandoned
    /// it, count it done, and mark w no longer busy. A stale or duplicate report changes nothing.
    // local
    // !caps: (!actors !try)
    fn qos_complete<A, R>(st: QosSt<A, R>, w: Pid<QosWorkerCmd<A, R>>, id: i64, v: R, wait: i64, run: i64) -> (bool, QosSt<A, R>) {
        let busy = qosst_busy(st);
        if (busy.contains_key(w) && (qostask_id(busy.get(w)) == id)) {
            let tk = busy.get(w);
            let abd = qosst_abandoned(st);
            let lane = qostask_lane(tk);
            if abd.contains_key(id) {
                None;
            } else {
                qos_send(qostask_reply_to(tk), acr_qos::QosReply::QosDone(qos_me(), id, lane, v, wait, run));
            }
            cons(
                true,
                qos_st_set_ids(qos_st_set_workers(qos_st_bump(st, concat("done.", qos_lane_key(lane))), qosst_idle(st), map_del(busy, w), qosst_classes(st)), qosst_seq(st), map_del(abd, id))
            )
        } else {
            cons(None, st)
        }
    }

    /// Fail the task held by a dead (or abandoned-at-stop) worker w: QosFailed unless its caller already
    /// gave up, counted "failed"; w is no longer busy.
    // local
    // !caps: (!actors !try)
    fn qos_fail_busy<A, R>(st: QosSt<A, R>, w: Pid<QosWorkerCmd<A, R>>) -> QosSt<A, R> {
        let busy = qosst_busy(st);
        if busy.contains_key(w) {
            let tk = busy.get(w);
            let id = qostask_id(tk);
            let abd = qosst_abandoned(st);
            if abd.contains_key(id) {
                None;
            } else {
                qos_send_failed(tk);
            }
            qos_st_set_ids(qos_st_set_workers(qos_st_bump(st, "failed"), qosst_idle(st), map_del(busy, w), qosst_classes(st)), qosst_seq(st), map_del(abd, id))
        } else {
            st
        }
    }

    /// Forget a dead worker: drop it from its idle list and the class map.
    // local
    fn qos_forget_worker<A, R>(st: QosSt<A, R>, w: Pid<QosWorkerCmd<A, R>>) -> QosSt<A, R> {
        let cls = al_map_get_or(qosst_classes(st), w, sym(":any"));
        let idle = qosst_idle(st);
        qos_st_set_workers(st, map_put(idle, cls, qos_remove_pid(al_map_get_or(idle, cls, None), w, None)), qosst_busy(st), map_del(qosst_classes(st), w))
    }

    /// Fail the tasks of every worker in ws.
    // local
    // !caps: (!actors !try)
    fn qos_fail_all_busy<A, R>(st: QosSt<A, R>, ws: Vec<Pid<QosWorkerCmd<A, R>>>) -> QosSt<A, R> {
        if ws.is_none() {
            st
        } else {
            qos_fail_all_busy(qos_fail_busy(st, head(ws)), tail(ws))
        }
    }

    /// Send an untrappable kill to every worker (they stay linked, so each death is reported back).
    // local
    // !caps: !actors
    fn qos_kill_all<A, R>(ws: Vec<Pid<QosWorkerCmd<A, R>>>) -> bool {
        if ws.is_none() {
            true
        } else {
            sup::exit_actor(head(ws), sym("kill"));
            qos_kill_all(tail(ws))
        }
    }

    /// Answer a cancel from a qos-call that timed out: only the task's submitter (reply-to == from)
    /// may cancel it; a queued task is dropped silently (:removed), an in-flight task is marked so its
    /// result is discarded (:abandoned), anything else is :gone.
    // local
    // !caps: (!actors !try)
    fn qos_on_cancel<A, R>(st: QosSt<A, R>, ref_: i64, id: i64, from: Pid<QosReply<R>>) -> QosSt<A, R> {
        let rm = qos_remove_any_for(st, id, from);
        if (!head(rm).is_none()) {
            qos_send(from, acr_qos::QosReply::QosCancelAck(ref_, sym(":removed")));
            qos_st_bump(tail(rm), "canceled")
        } else if al_truthy(qos_busy_id_for_p(map_keys(qosst_busy(st)), qosst_busy(st), id, from)) {
            qos_send(from, acr_qos::QosReply::QosCancelAck(ref_, sym(":abandoned")));
            qos_st_set_ids(st, qosst_seq(st), map_put(qosst_abandoned(st), id, true))
        } else {
            qos_send(from, acr_qos::QosReply::QosCancelAck(ref_, sym(":gone")));
            st
        }
    }

    /// After stop: reject every message already queued (submits get QosSubmitted nil plus QosFailed,
    /// controls get negative acks), collecting extra stop requesters; ends when the mailbox is empty.
    // local
    // !caps: (!io !actors !try)
    fn qos_stop_drain<A, R>(st: QosSt<A, R>, stoppers: Vec<(i64, Pid<QosReply<R>>)>) -> Vec<(i64, Pid<QosReply<R>>)> {
        let __xar_msg = recv_timeout(0); // recv-match
        match __xar_msg {
            None => {
                stoppers
            }
            Some(__xar_m) => {
                match __xar_m {
                    acr_qos::QosCmd::QosSubmit(ref_, lane, _, from, _) => {
                        let id = al_wrap((qosst_seq(st) + 1));
                        qos_send(from, acr_qos::QosReply::QosSubmitted(ref_, id, None));
                        qos_send(from, acr_qos::QosReply::QosFailed(qos_me(), id, qos_lane_norm(lane)));
                        qos_stop_drain(qos_st_set_ids(st, id, qosst_abandoned(st)), stoppers)
                    }
                    acr_qos::QosCmd::QosSetPrio(ref_, _, _, from) => {
                        qos_send(from, acr_qos::QosReply::QosPrioAck(ref_, None));
                        qos_stop_drain(st, stoppers)
                    }
                    acr_qos::QosCmd::QosCancel(ref_, _, from) => {
                        qos_send(from, acr_qos::QosReply::QosCancelAck(ref_, sym(":gone")));
                        qos_stop_drain(st, stoppers)
                    }
                    acr_qos::QosCmd::QosAddLane(ref_, _, _, from) => {
                        qos_send(from, acr_qos::QosReply::QosLaneAck(ref_, -1));
                        qos_stop_drain(st, stoppers)
                    }
                    acr_qos::QosCmd::QosStatsReq(ref_, from) => {
                        qos_send(from, acr_qos::QosReply::QosStatsAck(ref_, qos_snapshot(st)));
                        qos_stop_drain(st, stoppers)
                    }
                    acr_qos::QosCmd::QosSchedStop(ref_, from) => {
                        qos_stop_drain(st, cons(cons(ref_, from), stoppers))
                    }
                    _ => {
                        qos_stop_drain(st, stoppers)
                    }
                }
            }
        }
    }

    /// Acknowledge every stop requester with whether all workers were confirmed dead.
    // local
    // !caps: (!actors !try)
    fn qos_ack_stoppers<R>(xs: Vec<(i64, Pid<QosReply<R>>)>, clean: bool) -> bool {
        if xs.is_none() {
            true
        } else {
            qos_send(tail(head(xs)), acr_qos::QosReply::QosStopAck(head(head(xs)), clean));
            qos_ack_stoppers(tail(xs), clean)
        }
    }

    /// Wait (until deadline-ns) for every killed worker's exit report, relaying results that raced the
    /// kill, so each task gets exactly one terminal outcome; then drain the mailbox and acknowledge.
    // local
    // !caps: (!io !actors !try)
    fn qos_stop_wait<A, R>(st: QosSt<A, R>, deadline: i64, stoppers: Vec<(i64, Pid<QosReply<R>>)>) -> Symbol {
        if (qosst_classes(st).len() == 0) {
            qos_ack_stoppers(qos_stop_drain(st, stoppers), true);
            sym("stopped")
        } else {
            let left = al_wrap(al_div(al_wrap((deadline - sys_time_ns())), 1000000));
            let __xar_msg = recv_timeout((if (left < 0) { 0 } else { left })); // recv-match
            match __xar_msg {
                None => {
                    let st1 = qos_fail_all_busy(st, map_keys(qosst_busy(st)));
                    qos_ack_stoppers(qos_stop_drain(st1, stoppers), None);
                    sym("stopped")
                }
                Some(__xar_m) => {
                    if matches!(__xar_m, acr_qos::QosCmd::QosResult(..)) {
                        let w = __xar_m.worker;
                        let id = __xar_m.id;
                        let v = __xar_m.val;
                        let wait = __xar_m.wait_ns;
                        let run = __xar_m.run_ns;
                        qos_stop_wait(tail(qos_complete(st, w, id, v, wait, run)), deadline, stoppers)
                    } else if ((is_pair(__xar_m) && (head(__xar_m) == sym("exit")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) &&
                        (|dead| (al_truthy(pidp(dead)) && qosst_classes(st).contains_key(dead)))(head(tail(__xar_m)))) {
                        let dead = head(tail(__xar_m));
                        qos_stop_wait(qos_forget_worker(qos_fail_busy(st, dead), dead), deadline, stoppers)
                    } else if matches!(__xar_m, acr_qos::QosCmd::QosSchedStop(..)) {
                        let ref_ = __xar_m.ref_;
                        let from = __xar_m.reply_to;
                        qos_stop_wait(st, deadline, cons(cons(ref_, from), stoppers))
                    } else {
                        None
                    }
                }
            }
        }
    }

    /// Begin stop: fail every queued task, kill every worker, and wait up to 5 s for their exits.
    // local
    // !caps: (!io !actors !try)
    fn qos_stop_begin<A, R>(st: QosSt<A, R>, ref_: i64, from: Pid<QosReply<R>>) -> Symbol {
        qos_fail_queue(qosst_hi(st));
        qos_fail_queue(qosst_nm(st));
        qos_fail_queue(qosst_lo(st));
        qos_kill_all(map_keys(qosst_classes(st)));
        qos_stop_wait(qos_st_set_queues(st, qos_q_empty(), qos_q_empty(), qos_q_empty()), al_wrap((sys_time_ns() + 5000000000)), vec![cons(ref_, from)])
    }

    /// Dispatcher recv-match TCO loop: admission, results, reprioritization (with immediate dispatch),
    /// cancellation, lane growth, telemetry, crash replacement (an in-flight task of a crashed worker
    /// gets QosFailed), and stop.
    // local
    // !caps: (!io !actors !try !e)
    fn qos_sched_loop<A, R>(me: Pid<QosCmd<A, R>>, worker_fn: impl Fn(A) -> R, st: QosSt<A, R>) -> Symbol {
        let __xar_msg = recv(); // recv-match
        if matches!(__xar_msg, acr_qos::QosCmd::QosSubmit(..)) {
            let ref_ = __xar_msg.ref_;
            let lane = __xar_msg.lane;
            let arg = __xar_msg.arg;
            let from = __xar_msg.reply_to;
            let sub_ns = __xar_msg.submit_ns;
            qos_sched_loop(me, worker_fn, qos_admit(st, ref_, make_qostask(al_wrap((qosst_seq(st) + 1)), qos_lane_norm(lane), arg, from, sub_ns)))
        } else if matches!(__xar_msg, acr_qos::QosCmd::QosResult(..)) {
            let w = __xar_msg.worker;
            let id = __xar_msg.id;
            let v = __xar_msg.val;
            let wait = __xar_msg.wait_ns;
            let run = __xar_msg.run_ns;
            let c = qos_complete(st, w, id, v, wait, run);
            qos_sched_loop(me, worker_fn, if al_truthy(head(c)) {
                qos_assign(tail(c), w, al_map_get_or(qosst_classes(st), w, sym(":any")))
            } else {
                tail(c)
            })
        } else if matches!(__xar_msg, acr_qos::QosCmd::QosSetPrio(..)) {
            let ref_ = __xar_msg.ref_;
            let id = __xar_msg.id;
            let lane = __xar_msg.lane;
            let from = __xar_msg.reply_to;
            let rp = qos_reprio(st, id, qos_lane_norm(lane), from);
            let out = head(rp);
            qos_send(from, acr_qos::QosReply::QosPrioAck(ref_, (al_eq(out, sym(":moved")) || al_eq(out, sym(":same")))));
            qos_sched_loop(me, worker_fn, (if al_eq(out, sym(":moved")) { qos_pump(tail(rp)) } else { tail(rp) }))
        } else if matches!(__xar_msg, acr_qos::QosCmd::QosCancel(..)) {
            let ref_ = __xar_msg.ref_;
            let id = __xar_msg.id;
            let from = __xar_msg.reply_to;
            qos_sched_loop(me, worker_fn, qos_on_cancel(st, ref_, id, from))
        } else if matches!(__xar_msg, acr_qos::QosCmd::QosAddLane(..)) {
            let ref_ = __xar_msg.ref_;
            let lane = __xar_msg.lane;
            let n = __xar_msg.count;
            let from = __xar_msg.reply_to;
            let cls = (if al_eq(lane, sym(":any")) { sym(":any") } else { qos_lane_norm(lane) });
            let st1 = qos_add_workers(st, me, worker_fn, cls, n);
            qos_send(from, acr_qos::QosReply::QosLaneAck(ref_, qosst_classes(st1).len()));
            qos_sched_loop(me, worker_fn, st1)
        } else if matches!(__xar_msg, acr_qos::QosCmd::QosStatsReq(..)) {
            let ref_ = __xar_msg.ref_;
            let from = __xar_msg.reply_to;
            qos_send(from, acr_qos::QosReply::QosStatsAck(ref_, qos_snapshot(st)));
            qos_sched_loop(me, worker_fn, st)
        } else if matches!(__xar_msg, acr_qos::QosCmd::QosSchedStop(..)) {
            let ref_ = __xar_msg.ref_;
            let from = __xar_msg.reply_to;
            qos_stop_begin(st, ref_, from)
        } else if (is_pair(__xar_msg) && (head(__xar_msg) == sym("exit")) && (is_pair(tail(__xar_msg)) && (is_pair(tail(tail(__xar_msg))) && tail(tail(tail(__xar_msg))).is_none()))) {
            let dead = head(tail(__xar_msg));
            if (al_truthy(pidp(dead)) && qosst_classes(st).contains_key(dead)) {
                let cls = qosst_classes(st).get(dead);
                let st1 = qos_forget_worker(qos_fail_busy(st, dead), dead);
                qos_sched_loop(me, worker_fn, qos_add_workers(st1, me, worker_fn, cls, 1))
            } else {
                qos_sched_loop(me, worker_fn, st)
            }
        } else {
            qos_sched_loop(me, worker_fn, st)
        }
    }

    /// Start a QoS dispatcher with `general` workers serving all lanes by priority, `reserved` workers
    /// dedicated to :high, aging-ms (>= 1) before a waiting :normal/:low head is promoted, `burst` (>= 1)
    /// consecutive higher-lane picks before a lower lane is served, and at most `cap` (>= 1) queued tasks
    /// per lane. With rt-qos enabled and ALIEN_ACR_PIN_WORKERS=1 the dispatcher first pins every
    /// scheduler OS thread to its own allowed CPU (stats key "pinned": thread count, or -1 on failure).
    // !caps: (!io !fs-ro !exec !try !actors !e)
    pub fn qos_sched_start_capped<A, R>(general: i64, reserved: i64, aging_ms: i64, burst: i64, cap: i64, worker_fn: impl Fn(A) -> R) -> Pid<QosCmd<A, R>> {
        let cfg = qos_config();
        let ng = (if (general < 1) { 1 } else { general });
        let nr = (if (reserved < 0) { 0 } else { reserved });
        let age = al_wrap((qos_bounded_ms((if (aging_ms < 1) { 1 } else { aging_ms })) * 1000000));
        let bst = (if (burst < 1) { 1 } else { burst });
        let lcap = (if (cap < 1) { 1 } else { cap });
        spawn(
            (|| {
                sup::trap_exit(true);
                let me: Pid<QosCmd<A, R>> = self_();
                let pinned = if al_truthy(qosconfig_pin_workers(cfg)) {
                    {
                        let __xar_m = qos_pin_workers();
                        if false {
                            ps.len()
                        } else if false {
                            -1
                        } else {
                            None
                        }
                    }
                } else {
                    0
                };
                let st0 = make_qosst(
                    qos_q_empty(),
                    qos_q_empty(),
                    qos_q_empty(),
                    HashMap::new(),
                    HashMap::new(),
                    HashMap::new(),
                    map_put(HashMap::new(), "pinned", pinned),
                    0,
                    age,
                    bst,
                    lcap,
                    0,
                    HashMap::new()
                );
                let st1 = qos_add_workers(st0, me, worker_fn, sym(":any"), ng);
                let st2 = qos_add_workers(st1, me, worker_fn, sym(":high"), nr);
                qos_sched_loop(me, worker_fn, st2)
            }),
            None
        )
    }

    /// qos-sched-start-capped with the default per-lane cap of 65536 queued tasks.
    // !caps: (!io !fs-ro !exec !try !actors !e)
    pub fn qos_sched_start_opts<A, R>(general: i64, reserved: i64, aging_ms: i64, burst: i64, worker_fn: impl Fn(A) -> R) -> Pid<QosCmd<A, R>> {
        qos_sched_start_capped(general, reserved, aging_ms, burst, 65536, worker_fn)
    }

    /// Start a QoS dispatcher with default policy: 1 reserved :high worker, 5 ms aging, burst 8.
    // !caps: (!io !fs-ro !exec !try !actors !e)
    pub fn qos_sched_start<A, R>(workers: i64, worker_fn: impl Fn(A) -> R) -> Pid<QosCmd<A, R>> {
        qos_sched_start_opts(workers, 1, 5, 8, worker_fn)
    }

    /// Take an already-queued dispatcher reply for ref without waiting, or nil.
    // local
    // !caps: !actors
    fn qos_ctl_drain<R>(ref_: i64) -> Option<QosReply<R>> {
        let __xar_msg = recv_timeout(0); // recv-match
        match __xar_msg {
            None => {
                None
            }
            Some(__xar_m) => {
                match __xar_m {
                    acr_qos::QosReply::QosSubmitted(r2, i, o) if (r2 == ref_) => {
                        acr_qos::QosReply::QosSubmitted(r2, i, o)
                    }
                    acr_qos::QosReply::QosPrioAck(r2, f) if (r2 == ref_) => {
                        acr_qos::QosReply::QosPrioAck(r2, f)
                    }
                    acr_qos::QosReply::QosCancelAck(r2, s) if (r2 == ref_) => {
                        acr_qos::QosReply::QosCancelAck(r2, s)
                    }
                    acr_qos::QosReply::QosStatsAck(r2, s) if (r2 == ref_) => {
                        acr_qos::QosReply::QosStatsAck(r2, s)
                    }
                    acr_qos::QosReply::QosLaneAck(r2, c) if (r2 == ref_) => {
                        acr_qos::QosReply::QosLaneAck(r2, c)
                    }
                    acr_qos::QosReply::QosStopAck(r2, c) if (r2 == ref_) => {
                        acr_qos::QosReply::QosStopAck(r2, c)
                    }
                    _ => None
                }
            }
        }
    }

    /// Wait for the dispatcher's reply to ref, probing its liveness after each quiet slice; nil once
    /// the dispatcher is gone with no reply queued (a live dispatcher always answers).
    // local
    // !caps: (!io !actors)
    fn qos_ctl_wait<A, R>(sched: Pid<QosCmd<A, R>>, ref_: i64, slice: i64) -> Option<QosReply<R>> {
        let __xar_msg = recv_timeout(slice); // recv-match
        match __xar_msg {
            None => {
                if al_truthy(qos_alive_p(sched)) {
                    qos_ctl_wait(sched, ref_, qos_next_slice(slice))
                } else {
                    qos_ctl_drain(ref_)
                }
            }
            Some(__xar_m) => {
                match __xar_m {
                    acr_qos::QosReply::QosSubmitted(r2, i, o) if (r2 == ref_) => {
                        acr_qos::QosReply::QosSubmitted(r2, i, o)
                    }
                    acr_qos::QosReply::QosPrioAck(r2, f) if (r2 == ref_) => {
                        acr_qos::QosReply::QosPrioAck(r2, f)
                    }
                    acr_qos::QosReply::QosCancelAck(r2, s) if (r2 == ref_) => {
                        acr_qos::QosReply::QosCancelAck(r2, s)
                    }
                    acr_qos::QosReply::QosStatsAck(r2, s) if (r2 == ref_) => {
                        acr_qos::QosReply::QosStatsAck(r2, s)
                    }
                    acr_qos::QosReply::QosLaneAck(r2, c) if (r2 == ref_) => {
                        acr_qos::QosReply::QosLaneAck(r2, c)
                    }
                    acr_qos::QosReply::QosStopAck(r2, c) if (r2 == ref_) => {
                        acr_qos::QosReply::QosStopAck(r2, c)
                    }
                    _ => None
                }
            }
        }
    }

    /// Submit arg on lane and return its scheduler-assigned id (strictly increasing per scheduler), or
    /// -1 when the scheduler is gone. The synchronous admission ack bounds each submitter to one
    /// in-flight submit; the terminal QosDone/QosFailed for the id later goes to the caller.
    // !caps: (!io !actors)
    pub fn qos_submit<A, R>(sched: Pid<QosCmd<A, R>>, lane: Symbol, arg: A) -> i64 {
        let me: Pid<QosReply<R>> = self_();
        let ref_ = qos_fresh_ref();
        send(sched, acr_qos::QosCmd::QosSubmit(ref_, qos_lane_norm(lane), arg, me, sys_time_ns()));
        let rep: Option<QosReply<R>> = qos_ctl_wait(sched, ref_, 25);
        if rep.is_none() {
            -1
        } else {
            match rep {
                acr_qos::QosReply::QosSubmitted(_, id, _) => {
                    id
                }
                _ => {
                    -1
                }
            }
        }
    }

    /// Take an already-queued terminal reply from sched for id (any id when id < 0) without waiting:
    /// (pair :ok reply), or (pair :dead nil) when there is none.
    // local
    // !caps: !actors
    fn qos_await_drain<A, R>(sched: Pid<QosCmd<A, R>>, id: i64) -> (Symbol, Option<QosReply<R>>) {
        let __xar_msg = recv_timeout(0); // recv-match
        match __xar_msg {
            None => {
                cons(sym(":dead"), None)
            }
            Some(__xar_m) => {
                match __xar_m {
                    acr_qos::QosReply::QosDone(s, i, l, v, w, x) if ((s == sched) && ((id < 0) || (i == id))) => {
                        cons(sym(":ok"), acr_qos::QosReply::QosDone(s, i, l, v, w, x))
                    }
                    acr_qos::QosReply::QosFailed(s, i, l) if ((s == sched) && ((id < 0) || (i == id))) => {
                        cons(sym(":ok"), acr_qos::QosReply::QosFailed(s, i, l))
                    }
                    _ => None
                }
            }
        }
    }

    /// Wait until deadline (< 0: none) for sched's terminal reply to id (any id when id < 0), matching
    /// only that scheduler's replies and probing its liveness after each quiet slice: (pair :ok reply),
    /// (pair :timeout nil), or (pair :dead nil) once the dispatcher is gone with nothing queued.
    // local
    // !caps: (!io !actors)
    fn qos_await_loop<A, R>(sched: Pid<QosCmd<A, R>>, id: i64, slice: i64, deadline: i64) -> (Symbol, Option<QosReply<R>>) {
        let __xar_msg = recv_timeout(qos_slice_wait(slice, deadline)); // recv-match
        match __xar_msg {
            None => {
                if ((deadline >= 0) && (sys_time_ns() >= deadline)) {
                    cons(sym(":timeout"), None)
                } else if al_truthy(qos_alive_p(sched)) {
                    qos_await_loop(sched, id, qos_next_slice(slice), deadline)
                } else {
                    qos_await_drain(sched, id)
                }
            }
            Some(__xar_m) => {
                match __xar_m {
                    acr_qos::QosReply::QosDone(s, i, l, v, w, x) if ((s == sched) && ((id < 0) || (i == id))) => {
                        cons(sym(":ok"), acr_qos::QosReply::QosDone(s, i, l, v, w, x))
                    }
                    acr_qos::QosReply::QosFailed(s, i, l) if ((s == sched) && ((id < 0) || (i == id))) => {
                        cons(sym(":ok"), acr_qos::QosReply::QosFailed(s, i, l))
                    }
                    _ => None
                }
            }
        }
    }

    /// Wait for sched's reply to one submitted id (any id when id < 0); nil on timeout or once the
    /// dispatcher is gone (timeout-ms < 0 waits until one of those, 0 only takes an already-queued reply).
    /// Replies from other schedulers are never taken, even when their ids collide.
    // !caps: (!io !actors)
    pub fn qos_await<A, R>(sched: Pid<QosCmd<A, R>>, id: i64, timeout_ms: i64) -> Option<QosReply<R>> {
        tail(qos_await_loop(sched, id, 25, qos_deadline(timeout_ms)))
    }

    /// Value of a QosDone reply, or nil.
    // local
    fn qos_reply_val<R>(rep: QosReply<R>) -> Option<R> {
        match rep {
            acr_qos::QosReply::QosDone(_, _, _, v, _, _) => {
                v
            }
            _ => {
                None
            }
        }
    }

    /// After a qos-call timeout, cancel the task and settle it: once the dispatcher acks, no reply for
    /// id can arrive later, so a completion that raced the timeout is collected here instead of leaking
    /// into a later qos-await.
    // local
    // !caps: (!io !actors)
    fn qos_call_abandon<A, R>(sched: Pid<QosCmd<A, R>>, id: i64) -> Option<R> {
        let me: Pid<QosReply<R>> = self_();
        let ref_ = qos_fresh_ref();
        send(sched, acr_qos::QosCmd::QosCancel(ref_, id, me));
        qos_ctl_wait(sched, ref_, 25);
        let late: Option<QosReply<R>> = tail(qos_await_drain(sched, id));
        if late.is_none() {
            None
        } else {
            qos_reply_val(late)
        }
    }

    /// Synchronous submit: the task result, or nil on failure, timeout (a timed-out task is canceled and
    /// leaves no stray reply behind), or the dispatcher's death (even with timeout-ms < 0).
    // !caps: (!io !actors)
    pub fn qos_call<A, R>(sched: Pid<QosCmd<A, R>>, lane: Symbol, arg: A, timeout_ms: i64) -> Option<R> {
        let id = qos_submit(sched, lane, arg);
        if (id < 0) {
            None
        } else {
            let w = qos_await_loop(sched, id, 25, qos_deadline(timeout_ms));
            let rep: Option<QosReply<R>> = tail(w);
            if (!rep.is_none()) {
                qos_reply_val(rep)
            } else if al_eq(head(w), sym(":dead")) {
                None
            } else {
                qos_call_abandon(sched, id)
            }
        }
    }

    /// Add count workers dedicated to lane (:high, :normal, :low, or :any for general workers);
    /// returns the total worker count, or -1 when the scheduler is gone or stopping.
    // !caps: (!io !actors)
    pub fn qos_spawn_lane<A, R>(sched: Pid<QosCmd<A, R>>, lane: Symbol, count: i64) -> i64 {
        let me: Pid<QosReply<R>> = self_();
        let ref_ = qos_fresh_ref();
        send(sched, acr_qos::QosCmd::QosAddLane(ref_, lane, count, me));
        let rep = qos_ctl_wait(sched, ref_, 25);
        if rep.is_none() {
            -1
        } else {
            match rep {
                acr_qos::QosReply::QosLaneAck(_, c) => {
                    c
                }
                _ => {
                    -1
                }
            }
        }
    }

    /// Move a still-queued task to another lane, dispatching it at once if an eligible worker is idle;
    /// t when it was found queued and the target lane had room.
    // !caps: (!io !actors)
    pub fn qos_set_priority<A, R>(sched: Pid<QosCmd<A, R>>, id: i64, lane: Symbol) -> bool {
        let me: Pid<QosReply<R>> = self_();
        let ref_ = qos_fresh_ref();
        send(sched, acr_qos::QosCmd::QosSetPrio(ref_, id, lane, me));
        let rep = qos_ctl_wait(sched, ref_, 25);
        if rep.is_none() {
            None
        } else {
            match rep {
                acr_qos::QosReply::QosPrioAck(_, f) => {
                    f
                }
                _ => {
                    None
                }
            }
        }
    }

    /// Dispatcher telemetry snapshot (an empty map when the scheduler is gone).
    // !caps: (!io !actors)
    pub fn qos_stats<A, R>(sched: Pid<QosCmd<A, R>>) -> QosStats {
        let me: Pid<QosReply<R>> = self_();
        let ref_ = qos_fresh_ref();
        send(sched, acr_qos::QosCmd::QosStatsReq(ref_, me));
        let rep = qos_ctl_wait(sched, ref_, 25);
        if rep.is_none() {
            HashMap::new()
        } else {
            match rep {
                acr_qos::QosReply::QosStatsAck(_, s) => {
                    s
                }
                _ => {
                    HashMap::new()
                }
            }
        }
    }

    /// Stop the dispatcher: queued tasks and tasks of killed workers get QosFailed (each task's terminal
    /// outcome is sent at most once), submits that raced the stop are rejected, and the ack waits for
    /// every worker's exit. t when all workers were confirmed dead within 5 s; nil otherwise or when the
    /// scheduler was already gone.
    // !caps: (!io !actors)
    pub fn qos_sched_stop<A, R>(sched: Pid<QosCmd<A, R>>) -> bool {
        let me: Pid<QosReply<R>> = self_();
        let ref_ = qos_fresh_ref();
        send(sched, acr_qos::QosCmd::QosSchedStop(ref_, me));
        let rep = qos_ctl_wait(sched, ref_, 25);
        if rep.is_none() {
            None
        } else {
            match rep {
                acr_qos::QosReply::QosStopAck(_, c) => {
                    c
                }
                _ => {
                    None
                }
            }
        }
    }

    /// Usage reports sent by a metered actor to its guard: absolute used and peak bytes after every change
    /// (releases included), so the guard's final view is exact; over marks a refused overrun.
    #[derive(Debug, Clone, PartialEq)]
    pub enum QosGuardMsg {
        QosUsage(i64, i64, bool),
    }

    /// Supervisor notice delivered exactly once when a quota-guarded actor terminates (reason :normal,
    /// :error, :heap_quota_exceeded, :guard_down when its guard died first and the actor was killed, or
    /// :unknown when only a liveness probe saw it die), with its final used and peak bytes and its quota.
    #[derive(Debug, Clone, PartialEq)]
    pub enum QosNotice {
        QosDown(Symbol, Symbol, i64, i64, i64),
    }

    /// Guard-to-notifier messages: the usage shadow after each report, then the final notice fields.
    #[derive(Debug, Clone, PartialEq)]
    pub enum QosNotifyMsg {
        QosShadow(i64, i64),
        QosFinal(Symbol, i64, i64),
    }

    /// Allocation meter threaded through a quota-guarded actor: charges are checked against the quota
    /// (invariant 0 <= used <= quota) and every change is reported to the guard.
    pub struct QosMeter {
        pub guard: Pid<QosGuardMsg>,
        pub quota: i64,
        pub used: i64,
        pub peak: i64,
        pub charges: i64,
    }

    pub fn make_qosmeter(guard: Pid<QosGuardMsg>, quota: i64, used: i64, peak: i64, charges: i64) -> QosMeter {
        QosMeter { guard, quota, used, peak, charges }
    }

    /// Start-up handoff from a freshly spawned quota-guarded actor to its creator.
    #[derive(Debug, Clone, PartialEq)]
    pub enum QosHandoff<M> {
        QosHandoffMsg(i64, Pid<M>, Pid<QosGuardMsg>),
    }

    /// Handle of a quota-guarded actor: id, the actor (typed by its own protocol), and its guard.
    pub struct QosHandle<M> {
        pub id: Symbol,
        pub worker: Pid<M>,
        pub guard: Pid<QosGuardMsg>,
    }

    pub fn make_qoshandle<M>(id: Symbol, worker: Pid<M>, guard: Pid<QosGuardMsg>) -> QosHandle<M> {
        QosHandle { id, worker, guard }
    }

    /// Largest fixnum, the saturation point of usage telemetry.
    // local
    fn qos_fix_max() -> i64 {
        1152921504606846975
    }

    /// Largest of three byte counts.
    // local
    fn qos_max3(a: i64, b: i64, c: i64) -> i64 {
        let ab = (if (a > b) { a } else { b });
        if (ab > c) {
            ab
        } else {
            c
        }
    }

    /// Send a usage report, retrying up to tries more times (1 ms apart) while the send raises (a full guard
    /// mailbox); a raised send failure never escapes. t once the runtime took the report.
    // local
    // !caps: (!actors !try)
    fn qos_report(g: Pid<QosGuardMsg>, used: i64, peak: i64, over: bool, tries: i64) -> bool {
        if al_truthy(qos_send(g, acr_qos::QosGuardMsg::QosUsage(used, peak, over))) {
            true
        } else if (tries <= 0) {
            None
        } else {
            {
                let __xar_msg = recv_timeout(1); // recv-match
                match __xar_msg {
                    None => {
                        true;
                    }
                    Some(__xar_m) => {
                                        }
                }
            }
            qos_report(g, used, peak, over, al_wrap((tries - 1)))
        }
    }

    /// Charge bytes (>= 0) against the meter. The fit test compares against the remaining capacity
    /// before adding, so no charge (even 2^60-1) can wrap the meter. Crossing the quota delivers the
    /// overrun to the guard (retrying while its mailbox is full), which kills the actor even if it
    /// catches the raised "heap_quota_exceeded". Every accepted charge is reported. The guard's death is
    /// enforced by its link to the actor (and, for an actor that traps exits, the hidden notifier's
    /// untrappable kill), not by charges. A negative charge raises "qos: negative byte count".
    // !caps: (!actors !try)
    pub fn qos_charge(m: QosMeter, bytes: i64) -> QosMeter {
        let used0 = qosmeter_used(m);
        let room = al_wrap((qosmeter_quota(m) - used0));
        if (bytes < 0) {
            panic!("{}", "qos: negative byte count");
        } else if (bytes > room) {
            let sat = if (bytes > al_wrap((qos_fix_max() - used0))) {
                qos_fix_max()
            } else {
                al_wrap((used0 + bytes))
            };
            qos_report(qosmeter_guard(m), sat, sat, true, 5000);
            panic!("{}", "heap_quota_exceeded");
        } else {
            let used = al_wrap((used0 + bytes));
            let peak = (if (used > qosmeter_peak(m)) { used } else { qosmeter_peak(m) });
            if (bytes > 0) {
                qos_report(qosmeter_guard(m), used, peak, None, 0);
            }
            make_qosmeter(qosmeter_guard(m), qosmeter_quota(m), used, peak, al_wrap((qosmeter_charges(m) + 1)))
        }
    }

    /// Return bytes (>= 0) the actor no longer retains to the meter (usage never drops below 0) and report
    /// the new usage; a negative count raises "qos: negative byte count", matching qos-charge.
    // !caps: (!actors !try)
    pub fn qos_release(m: QosMeter, bytes: i64) -> QosMeter {
        if (bytes < 0) {
            panic!("{}", "qos: negative byte count");
        } else {
            let used = (if (bytes > qosmeter_used(m)) { 0 } else { al_wrap((qosmeter_used(m) - bytes)) });
            if (used < qosmeter_used(m)) {
                qos_report(qosmeter_guard(m), used, qosmeter_peak(m), None, 0);
            }
            make_qosmeter(qosmeter_guard(m), qosmeter_quota(m), used, qosmeter_peak(m), qosmeter_charges(m))
        }
    }

    /// True when charging bytes more would still fit the quota (nil for a negative count, matching
    /// qos-charge); overflow-free because it compares against the remaining capacity.
    pub fn qos_check_quota(m: QosMeter, bytes: i64) -> bool {
        ((bytes >= 0) && (bytes <= al_wrap((qosmeter_quota(m) - qosmeter_used(m)))))
    }

    /// Meter telemetry: "used", "peak", "quota", "remaining", "charges".
    pub fn qos_quota_stats(m: QosMeter) -> HashMap<String, i64> {
        map_put(map_put(map_put(map_put(map_put(HashMap::new(), "used", qosmeter_used(m)), "peak", qosmeter_peak(m)), "quota", qosmeter_quota(m)), "remaining", al_wrap((qosmeter_quota(m) - qosmeter_used(m)))), "charges", qosmeter_charges(m))
    }

    /// Map a local exit reason onto the notice reason vocabulary.
    // local
    fn qos_down_reason(why: Symbol, over: bool) -> Symbol {
        if al_truthy(over) {
            sym(":heap_quota_exceeded")
        } else if al_eq(why, sym("normal")) {
            sym(":normal")
        } else {
            sym(":error")
        }
    }

    /// Fold reports already queued behind the actor's exit, then hand the final notice to the notifier,
    /// which delivers it, so the notice still goes out exactly once if this guard dies right after.
    // local
    // !caps: (!actors !try)
    fn qos_guard_final<M>(w: Pid<M>, quota: i64, nt: Pid<QosNotifyMsg>, used: i64, peak: i64, over: bool, why: Symbol) -> Symbol {
        let __xar_msg = recv_timeout(0); // recv-match
        match __xar_msg {
            None => {
                qos_send(nt, acr_qos::QosNotifyMsg::QosFinal(
                    (if al_truthy(over) { sym(":heap_quota_exceeded") } else { why }),
                    used,
                    peak
                ));
                sym("done")
            }
            Some(__xar_m) => {
                match __xar_m {
                    acr_qos::QosGuardMsg::QosUsage(u, p, o) => {
                        qos_guard_final(w, quota, nt, u, qos_max3(peak, p, u), (if al_truthy(over) { over } else { (if al_truthy(o) { o } else { (u > quota) }) }), why)
                    }
                }
            }
        }
    }

    /// Guard watchdog loop: trapping the exit of the actor it is linked to, it tracks reported usage
    /// (mirroring it to the notifier), kills the actor on overrun, and finalizes once it exits. A
    /// liveness probe after 5 s of silence covers an exit notice the runtime dropped on a full mailbox.
    // local
    // !caps: (!io !actors !try)
    fn qos_guard_loop<M>(w: Pid<M>, quota: i64, nt: Pid<QosNotifyMsg>, used: i64, peak: i64, over: bool) -> Symbol {
        let __xar_msg = recv_timeout(5000); // recv-match
        match __xar_msg {
            None => {
                if al_truthy(qos_alive_p(w)) {
                    qos_guard_loop(w, quota, nt, used, peak, over)
                } else {
                    qos_guard_final(w, quota, nt, used, peak, over, sym(":unknown"))
                }
            }
            Some(__xar_m) => {
                if matches!(__xar_m, acr_qos::QosGuardMsg::QosUsage(..)) {
                    let u = __xar_m.used;
                    let p = __xar_m.peak;
                    let o = __xar_m.over;
                    let now_over = (if al_truthy(over) { over } else { (if al_truthy(o) { o } else { (u > quota) }) });
                    let pk = qos_max3(peak, p, u);
                    if (al_truthy(now_over) && (!al_truthy(over))) {
                        sup::exit_actor(w, sym("kill"));
                    }
                    qos_send(nt, acr_qos::QosNotifyMsg::QosShadow(u, pk));
                    qos_guard_loop(w, quota, nt, u, pk, now_over)
                } else if ((is_pair(__xar_m) && (head(__xar_m) == sym("exit")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) &&
                    (|p, why| (al_truthy(pidp(p)) && (p == w)))(head(tail(__xar_m)), head(tail(tail(__xar_m))))) {
                    let p = head(tail(__xar_m));
                    let why = head(tail(tail(__xar_m)));
                    qos_guard_final(w, quota, nt, used, peak, over, qos_down_reason((if symbolp(why) { why } else { sym("error") }), None))
                } else {
                    qos_guard_loop(w, quota, nt, used, peak, over)
                }
            }
        }
    }

    /// Hidden notifier loop (its pid is never handed out): it sends the single QosDown, either the guard's
    /// final notice or, when the guard dies first, :guard_down with the last usage shadow after killing
    /// the guarded actor, which could otherwise keep running without a quota.
    // local
    // !caps: (!actors !try)
    fn qos_notify_loop<M>(id: Symbol, w: Pid<M>, g: Pid<QosGuardMsg>, quota: i64, sup_pid: Pid<QosNotice>, used: i64, peak: i64, w_dead: bool) -> Symbol {
        let __xar_msg = recv(); // recv-match
        if matches!(__xar_msg, acr_qos::QosNotifyMsg::QosShadow(..)) {
            let u = __xar_msg.used;
            let p = __xar_msg.peak;
            qos_notify_loop(id, w, g, quota, sup_pid, u, p, w_dead)
        } else if matches!(__xar_msg, acr_qos::QosNotifyMsg::QosFinal(..)) {
            let why = __xar_msg.reason;
            let u = __xar_msg.used;
            let p = __xar_msg.peak;
            qos_send(sup_pid, acr_qos::QosNotice::QosDown(id, why, u, p, quota));
            sym("done")
        } else if ((is_pair(__xar_msg) && (head(__xar_msg) == sym("down")) && (is_pair(tail(__xar_msg)) && (is_pair(tail(tail(__xar_msg))) && tail(tail(tail(__xar_msg))).is_none()))) &&
            (|q| (al_truthy(pidp(q)) && (q == w)))(head(tail(__xar_msg)))) {
            let q = head(tail(__xar_msg));
            qos_notify_loop(id, w, g, quota, sup_pid, used, peak, true)
        } else if ((is_pair(__xar_msg) && (head(__xar_msg) == sym("exit")) && (is_pair(tail(__xar_msg)) && (is_pair(tail(tail(__xar_msg))) && tail(tail(tail(__xar_msg))).is_none()))) &&
            (|q| (al_truthy(pidp(q)) && (q == g)))(head(tail(__xar_msg)))) {
            let q = head(tail(__xar_msg));
            sup::exit_actor(w, sym("kill"));
            if al_truthy(w_dead) {
                true;
            } else {
                let __xar_msg_2 = recv_timeout(5000); // recv-match
                match __xar_msg_2 {
                    None => {
                        true;
                    }
                    Some(__xar_m) => {
                        if ((is_pair(__xar_m) && (head(__xar_m) == sym("down")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) &&
                            (|q2| (al_truthy(pidp(q2)) && (q2 == w)))(head(tail(__xar_m)))) {
                            let q2 = head(tail(__xar_m));
                            true;
                        }
                    }
                }
            }
            qos_send(sup_pid, acr_qos::QosNotice::QosDown(id, sym(":guard_down"), used, peak, quota));
            sym("guard-down")
        } else {
            qos_notify_loop(id, w, g, quota, sup_pid, used, peak, w_dead)
        }
    }

    /// Guard entry: trap exits and link the actor (so killing the guard also kills the actor), start the
    /// hidden notifier, then release the actor's start gate.
    // local
    // !caps: (!io !actors !try)
    fn qos_guard_start<M>(id: Symbol, w: Pid<M>, gate: Pid<QosGuardMsg>, quota: i64, sup_pid: Pid<QosNotice>) -> Symbol {
        sup::trap_exit(true);
        sup::link(w);
        let g: Pid<QosGuardMsg> = self_();
        let nt: Pid<QosNotifyMsg> = spawn(
            (|| {
                sup::trap_exit(true);
                sup::link(g);
                monitor(w);
                qos_notify_loop(id, w, g, quota, sup_pid, 0, 0, None)
            }),
            None
        );
        qos_send(gate, acr_qos::QosGuardMsg::QosUsage(0, 0, None));
        qos_guard_loop(w, quota, nt, 0, 0, None)
    }

    /// Spawn body under a heap quota (bytes; <= 0 uses ALIEN_ACR_HEAP_QUOTA_KB when rt-qos is enabled,
    /// else 64 MiB). A guard actor linked to the body kills it when it charges past its quota, and sup-pid
    /// receives (QosDown id :heap_quota_exceeded used peak quota) while siblings keep running. Normal and
    /// crashed exits are reported as :normal and :error; killing the guard kills the body (:guard_down).
    // !caps: (!io !fs-ro !actors !try !e)
    pub fn qos_spawn_quota<M, R>(sup_pid: Pid<QosNotice>, id: Symbol, quota: i64, body: impl Fn(QosMeter) -> R) -> QosHandle<M> {
        let qkb = (if (quota > 0) { 0 } else { qosconfig_heap_quota_kb(qos_config()) });
        let q = (if (quota > 0) { quota } else { (if (qkb > 0) { al_wrap((qkb * 1024)) } else { 67108864 }) });
        let ref_ = qos_fresh_ref();
        let me: Pid<QosHandoff<M>> = self_();
        let w0: Pid<M> = spawn(
            (|| {
                let wg: Pid<QosGuardMsg> = self_();
                let wm: Pid<M> = self_();
                let g: Pid<QosGuardMsg> = spawn(
                    (|| {
                        qos_guard_start(id, wm, wg, q, sup_pid)
                    }),
                    None
                );
                {
                    let __xar_msg = recv_timeout(10000); // recv-match
                    match __xar_msg {
                        None => {
                            panic!("{}", "qos-spawn-quota: guard failed to start");
                        }
                        Some(__xar_m) => {
                            match __xar_m {
                                acr_qos::QosGuardMsg::QosUsage(_, _, _) => {
                                    true;
                                }
                            }
                        }
                    }
                }
                send(me, acr_qos::QosHandoff::QosHandoffMsg(ref_, wm, g));
                body(make_qosmeter(g, q, 0, 0, 0))
            }),
            None
        );
        let __xar_msg = recv_timeout(10000); // recv-match
        match __xar_msg {
            None => {
                panic!("{}", "qos-spawn-quota: actor failed to start");
            }
            Some(__xar_m) => {
                match __xar_m {
                    acr_qos::QosHandoff::QosHandoffMsg(r2, w, g) if ((r2 == ref_) && (w == w0)) => {
                        make_qoshandle(id, w, g)
                    }
                    _ => None
                }
            }
        }
    }

    /// Outcome of a send attempt.
    #[derive(Debug, Clone, PartialEq)]
    pub enum QosSendResult {
        QosAccepted(i64),
        QosFull(i64),
        QosTimedOut,
        QosDeadConsumer,
        QosClosed,
    }

    /// Outcome of a receive attempt (QosRecvDenied: another actor is the bound consumer).
    #[derive(Debug, Clone, PartialEq)]
    pub enum QosRecvResult<V> {
        QosGot(V),
        QosEmpty,
        QosRecvTimedOut,
        QosRecvClosed,
        QosRecvDenied,
    }

    /// Channel telemetry: "depth", "max_depth", "high", "low", "backpressure" (0/1), "blocked",
    /// "waiting" (0/1), "sent", "received", "full", "timeouts", "bp_episodes", "dead_wakes", "dropped",
    /// "pruned", "denied", "bind_rejected", "dead", "closed".
    pub type QosChanStats = HashMap<String, i64>;

    /// Replies sent by a channel broker (QosRCancelAck canceled=nil means the decision was sent first).
    /// QosRGot hands over an item at the same nesting depth its QosPut carried it, so any value a producer
    /// could send can be delivered; QosRItem carries the other receive outcomes.
    #[derive(Debug, Clone, PartialEq)]
    pub enum QosChanReply<V> {
        QosRSent(i64, QosSendResult),
        QosRGot(i64, V),
        QosRCancelAck(i64, bool),
        QosRItem(i64, QosRecvResult<V>),
        QosRStats(i64, QosChanStats),
        QosRBind(i64, bool),
        QosRAck(i64),
    }

    /// Commands accepted by a channel broker. Requests and cancels are matched on (ref, reply-to).
    #[derive(Debug, Clone, PartialEq)]
    pub enum QosChanCmd<V> {
        QosPut(i64, V, bool, Pid<QosChanReply<V>>),
        QosPutCancel(i64, Pid<QosChanReply<V>>),
        QosTake(i64, bool, Pid<QosChanReply<V>>),
        QosTakeCancel(i64, Pid<QosChanReply<V>>),
        QosBind(i64, Pid<QosChanReply<V>>),
        QosCStats(i64, Pid<QosChanReply<V>>),
        QosCClose(i64, Pid<QosChanReply<V>>),
        QosWatchDown(Pid<QosChanReply<V>>),
    }

    /// Commands for a channel's death watcher (reference-counted links to parked producers and the consumer).
    #[derive(Debug, Clone, PartialEq)]
    pub enum QosWatchCmd<V> {
        QosWatch(Pid<QosChanReply<V>>),
        QosUnwatch(Pid<QosChanReply<V>>),
    }

    /// A blocked producer waiting for the depth to fall to the low watermark.
    pub struct QosParked<V> {
        pub ref_: i64,
        pub val: V,
        pub reply_to: Pid<QosChanReply<V>>,
    }

    pub fn make_qosparked<V>(ref_: i64, val: V, reply_to: Pid<QosChanReply<V>>) -> QosParked<V> {
        QosParked { ref_, val, reply_to }
    }

    /// The bound consumer's blocked take.
    pub struct QosWaiter<V> {
        pub ref_: i64,
        pub reply_to: Pid<QosChanReply<V>>,
    }

    pub fn make_qoswaiter<V>(ref_: i64, reply_to: Pid<QosChanReply<V>>) -> QosWaiter<V> {
        QosWaiter { ref_, reply_to }
    }

    /// Broker state: item FIFO, watermarks, hysteresis flag, parked producers (two-list FIFO), the
    /// consumer's blocked take, the bound consumer, the death watcher, terminal flags, and counters.
    pub struct QosChanSt<V> {
        pub front: Vec<V>,
        pub back: Vec<V>,
        pub depth: i64,
        pub high: i64,
        pub low: i64,
        pub bp: bool,
        pub pfront: Vec<QosParked<V>>,
        pub pback: Vec<QosParked<V>>,
        pub npark: i64,
        pub waiter: Option<QosWaiter<V>>,
        pub consumer: Option<Pid<QosChanReply<V>>>,
        pub watcher: Pid<QosWatchCmd<V>>,
        pub dead: bool,
        pub closed: bool,
        pub ctr: HashMap<String, i64>,
    }

    pub fn make_qoschanst<V>(front: Vec<V>, back: Vec<V>, depth: i64, high: i64, low: i64, bp: bool, pfront: Vec<QosParked<V>>, pback: Vec<QosParked<V>>, npark: i64, waiter: Option<QosWaiter<V>>, consumer: Option<Pid<QosChanReply<V>>>, watcher: Pid<QosWatchCmd<V>>, dead: bool, closed: bool, ctr: HashMap<String, i64>) -> QosChanSt<V> {
        QosChanSt { front, back, depth, high, low, bp, pfront, pback, npark, waiter, consumer, watcher, dead, closed, ctr }
    }

    /// Replace the item FIFO and depth, tracking the depth high-water mark.
    // local
    fn qos_cs_items<V>(st: QosChanSt<V>, front: Vec<V>, back: Vec<V>, depth: i64) -> QosChanSt<V> {
        make_qoschanst(
            front,
            back,
            depth,
            qoschanst_high(st),
            qoschanst_low(st),
            qoschanst_bp(st),
            qoschanst_pfront(st),
            qoschanst_pback(st),
            qoschanst_npark(st),
            qoschanst_waiter(st),
            qoschanst_consumer(st),
            qoschanst_watcher(st),
            qoschanst_dead(st),
            qoschanst_closed(st),
            qos_raise(qoschanst_ctr(st), "max_depth", depth)
        )
    }

    /// Replace the back-pressure flag and counters.
    // local
    fn qos_cs_flow<V>(st: QosChanSt<V>, bp: bool, ctr: HashMap<String, i64>) -> QosChanSt<V> {
        make_qoschanst(
            qoschanst_front(st),
            qoschanst_back(st),
            qoschanst_depth(st),
            qoschanst_high(st),
            qoschanst_low(st),
            bp,
            qoschanst_pfront(st),
            qoschanst_pback(st),
            qoschanst_npark(st),
            qoschanst_waiter(st),
            qoschanst_consumer(st),
            qoschanst_watcher(st),
            qoschanst_dead(st),
            qoschanst_closed(st),
            ctr
        )
    }

    /// Replace the parked-producer FIFO.
    // local
    fn qos_cs_park<V>(st: QosChanSt<V>, pf: Vec<QosParked<V>>, pb: Vec<QosParked<V>>, n: i64) -> QosChanSt<V> {
        make_qoschanst(
            qoschanst_front(st),
            qoschanst_back(st),
            qoschanst_depth(st),
            qoschanst_high(st),
            qoschanst_low(st),
            qoschanst_bp(st),
            pf,
            pb,
            n,
            qoschanst_waiter(st),
            qoschanst_consumer(st),
            qoschanst_watcher(st),
            qoschanst_dead(st),
            qoschanst_closed(st),
            qoschanst_ctr(st)
        )
    }

    /// Replace the consumer's blocked take.
    // local
    fn qos_cs_wait<V>(st: QosChanSt<V>, w: Option<QosWaiter<V>>) -> QosChanSt<V> {
        make_qoschanst(
            qoschanst_front(st),
            qoschanst_back(st),
            qoschanst_depth(st),
            qoschanst_high(st),
            qoschanst_low(st),
            qoschanst_bp(st),
            qoschanst_pfront(st),
            qoschanst_pback(st),
            qoschanst_npark(st),
            w,
            qoschanst_consumer(st),
            qoschanst_watcher(st),
            qoschanst_dead(st),
            qoschanst_closed(st),
            qoschanst_ctr(st)
        )
    }

    /// Replace the bound consumer and terminal flags.
    // local
    fn qos_cs_term<V>(st: QosChanSt<V>, consumer: Option<Pid<QosChanReply<V>>>, dead: bool, closed: bool) -> QosChanSt<V> {
        make_qoschanst(
            qoschanst_front(st),
            qoschanst_back(st),
            qoschanst_depth(st),
            qoschanst_high(st),
            qoschanst_low(st),
            qoschanst_bp(st),
            qoschanst_pfront(st),
            qoschanst_pback(st),
            qoschanst_npark(st),
            qoschanst_waiter(st),
            consumer,
            qoschanst_watcher(st),
            dead,
            closed,
            qoschanst_ctr(st)
        )
    }

    /// Bump one broker counter by delta.
    // local
    fn qos_cs_bump<V>(st: QosChanSt<V>, k: String, delta: i64) -> QosChanSt<V> {
        qos_cs_flow(st, qoschanst_bp(st), qos_bump(qoschanst_ctr(st), k, delta))
    }

    /// All parked producers in FIFO order.
    // local
    fn qos_cs_parked<V>(st: QosChanSt<V>) -> Vec<QosParked<V>> {
        append(qoschanst_pfront(st), reverse(qoschanst_pback(st)))
    }

    /// Append one item, engaging back-pressure when the depth reaches the high watermark.
    // local
    fn qos_cs_enqueue<V>(st: QosChanSt<V>, x: V) -> QosChanSt<V> {
        let d = al_wrap((qoschanst_depth(st) + 1));
        let st1 = qos_cs_items(st, qoschanst_front(st), cons(x, qoschanst_back(st)), d);
        let engage = ((!al_truthy(qoschanst_bp(st1))) && (d >= qoschanst_high(st1)));
        qos_cs_flow(st1, al_or(qoschanst_bp(st1), || engage), qos_bump(if al_truthy(engage) {
            qos_bump(qoschanst_ctr(st1), "bp_episodes", 1)
        } else {
            qoschanst_ctr(st1)
        }, "sent", 1))
    }

    /// Deliver x straight to the consumer's blocked take, or enqueue it (also when that delivery fails,
    /// so an accepted item is never lost).
    // local
    // !caps: (!actors !try)
    fn qos_cs_offer<V>(st: QosChanSt<V>, x: V) -> QosChanSt<V> {
        let w = qoschanst_waiter(st);
        if w.is_none() {
            qos_cs_enqueue(st, x)
        } else if al_truthy(qos_send(qoswaiter_reply_to(w), acr_qos::QosChanReply::QosRGot(qoswaiter_ref(w), x))) {
            qos_cs_bump(qos_cs_bump(qos_cs_wait(st, None), "sent", 1), "received", 1)
        } else {
            qos_cs_enqueue(qos_cs_wait(st, None), x)
        }
    }

    /// Admit parked producers in FIFO order while back-pressure is released, releasing their watch.
    // local
    // !caps: (!actors !try)
    fn qos_cs_admit<V>(st: QosChanSt<V>) -> QosChanSt<V> {
        let pf0 = qoschanst_pfront(st);
        let pf = (if pf0.is_none() { reverse(qoschanst_pback(st)) } else { pf0 });
        let pb = (if pf0.is_none() { None } else { qoschanst_pback(st) });
        if (pf.is_none() || al_truthy(qoschanst_bp(st))) {
            st
        } else {
            let p = head(pf);
            let st1 = qos_cs_offer(qos_cs_park(st, tail(pf), pb, al_wrap((qoschanst_npark(st) - 1))), qosparked_val(p));
            qos_send(qosparked_reply_to(p), acr_qos::QosChanReply::QosRSent(
                qosparked_ref(p),
                acr_qos::QosSendResult::QosAccepted(qoschanst_depth(st1))
            ));
            qos_send(qoschanst_watcher(st), acr_qos::QosWatchCmd::QosUnwatch(qosparked_reply_to(p)));
            qos_cs_admit(st1)
        }
    }

    /// Persist a normalized item FIFO, so a non-empty FIFO always has a non-empty front to peek.
    // local
    fn qos_cs_norm<V>(st: QosChanSt<V>) -> QosChanSt<V> {
        if (qoschanst_front(st).is_none() && (!qoschanst_back(st).is_none())) {
            qos_cs_items(st, reverse(qoschanst_back(st)), None, qoschanst_depth(st))
        } else {
            st
        }
    }

    /// Pop the oldest item as (pair (list item) state), with an empty list when the FIFO is empty (so a
    /// nil payload is never mistaken for emptiness), releasing back-pressure at the low watermark.
    // local
    // !caps: (!actors !try)
    fn qos_cs_pop<V>(st: QosChanSt<V>) -> (Vec<V>, QosChanSt<V>) {
        let front0 = qoschanst_front(st);
        let front = (if front0.is_none() { reverse(qoschanst_back(st)) } else { front0 });
        let back = (if front0.is_none() { None } else { qoschanst_back(st) });
        if front.is_none() {
            cons(None, st)
        } else {
            let d = al_wrap((qoschanst_depth(st) - 1));
            let st1 = qos_cs_items(st, tail(front), back, d);
            let release = (if al_truthy(qoschanst_bp(st1)) { (d <= qoschanst_low(st1)) } else { None });
            let st2 = qos_cs_flow(st1, (if al_truthy(qoschanst_bp(st1)) { (!al_truthy(release)) } else { None }), qos_bump(qoschanst_ctr(st1), "received", 1));
            cons(vec![head(front)], (if al_truthy(release) { qos_cs_admit(st2) } else { st2 }))
        }
    }

    /// Wake every parked producer with res and release its watch, returning how many were woken.
    // local
    // !caps: (!actors !try)
    fn qos_wake_parked<V>(ps: Vec<QosParked<V>>, res: QosSendResult, watcher: Pid<QosWatchCmd<V>>, n: i64) -> i64 {
        if ps.is_none() {
            n
        } else {
            qos_send(qosparked_reply_to(head(ps)), acr_qos::QosChanReply::QosRSent(qosparked_ref(head(ps)), res));
            qos_send(watcher, acr_qos::QosWatchCmd::QosUnwatch(qosparked_reply_to(head(ps))));
            qos_wake_parked(tail(ps), res, watcher, al_wrap((n + 1)))
        }
    }

    /// Wake the consumer's blocked take, if any, with res.
    // local
    // !caps: (!actors !try)
    fn qos_wake_waiter<V>(w: Option<QosWaiter<V>>, res: QosRecvResult<V>) -> bool {
        if w.is_none() {
            None
        } else {
            qos_send(qoswaiter_reply_to(w), acr_qos::QosChanReply::QosRItem(qoswaiter_ref(w), res));
            true
        }
    }

    /// Remove the parked producer matching (ref, from), returning (pair found new-list).
    // local
    fn qos_unpark<V>(ps: Vec<QosParked<V>>, ref_: i64, from: Pid<QosChanReply<V>>, pre: Vec<QosParked<V>>) -> (bool, Vec<QosParked<V>>) {
        if ps.is_none() {
            cons(None, reverse(pre))
        } else if ((qosparked_ref(head(ps)) == ref_) && (qosparked_reply_to(head(ps)) == from)) {
            cons(true, append(reverse(pre), tail(ps)))
        } else {
            qos_unpark(tail(ps), ref_, from, cons(head(ps), pre))
        }
    }

    /// Drop every parked producer owned by a dead actor, returning (pair dropped-count kept-list).
    // local
    fn qos_prune<V>(ps: Vec<QosParked<V>>, who: Pid<QosChanReply<V>>, n: i64, acc: Vec<QosParked<V>>) -> (i64, Vec<QosParked<V>>) {
        if ps.is_none() {
            cons(n, reverse(acc))
        } else if (qosparked_reply_to(head(ps)) == who) {
            qos_prune(tail(ps), who, al_wrap((n + 1)), acc)
        } else {
            qos_prune(tail(ps), who, n, cons(head(ps), acc))
        }
    }

    /// Bind c as the consumer and watch it so its death wakes blocked producers.
    // local
    // !caps: (!actors !try)
    fn qos_cs_bind<V>(st: QosChanSt<V>, c: Pid<QosChanReply<V>>) -> QosChanSt<V> {
        qos_send(qoschanst_watcher(st), acr_qos::QosWatchCmd::QosWatch(c));
        qos_cs_term(st, c, qoschanst_dead(st), qoschanst_closed(st))
    }

    /// Telemetry snapshot of a broker.
    // local
    fn qos_cs_snapshot<V>(st: QosChanSt<V>) -> QosChanStats {
        map_put(map_put(map_put(map_put(map_put(map_put(map_put(map_put(qoschanst_ctr(st), "depth", qoschanst_depth(st)), "high", qoschanst_high(st)), "low", qoschanst_low(st)), "backpressure", (if al_truthy(qoschanst_bp(st)) { 1 } else { 0 })), "blocked", qoschanst_npark(st)), "waiting", (if qoschanst_waiter(st).is_none() { 0 } else { 1 })), "dead", (if al_truthy(qoschanst_dead(st)) { 1 } else { 0 })), "closed", (if al_truthy(qoschanst_closed(st)) { 1 } else { 0 }))
    }

    /// Answer one put request according to the channel state; a blocking put that must wait is parked
    /// and its producer watched, so a producer that dies while parked is pruned.
    // local
    // !caps: (!actors !try)
    fn qos_cs_put<V>(st: QosChanSt<V>, ref_: i64, x: V, block: bool, from: Pid<QosChanReply<V>>) -> QosChanSt<V> {
        if al_truthy(qoschanst_closed(st)) {
            qos_send(from, acr_qos::QosChanReply::QosRSent(ref_, acr_qos::QosSendResult::QosClosed));
            st
        } else if al_truthy(qoschanst_dead(st)) {
            qos_send(from, acr_qos::QosChanReply::QosRSent(ref_, acr_qos::QosSendResult::QosDeadConsumer));
            st
        } else if (!al_truthy(qoschanst_bp(st))) {
            let st1 = qos_cs_offer(st, x);
            qos_send(from, acr_qos::QosChanReply::QosRSent(ref_, acr_qos::QosSendResult::QosAccepted(qoschanst_depth(st1))));
            st1
        } else if al_truthy(block) {
            qos_send(qoschanst_watcher(st), acr_qos::QosWatchCmd::QosWatch(from));
            qos_cs_park(st, qoschanst_pfront(st), cons(make_qosparked(ref_, x, from), qoschanst_pback(st)), al_wrap((qoschanst_npark(st) + 1)))
        } else {
            qos_send(from, acr_qos::QosChanReply::QosRSent(ref_, acr_qos::QosSendResult::QosFull(qoschanst_depth(st))));
            qos_cs_bump(st, "full", 1)
        }
    }

    /// Answer one take request. Only the bound consumer may take (the first taker binds when nobody
    /// is bound); others get QosRecvDenied. A dead or closed-and-empty channel answers QosRecvClosed.
    /// The oldest item is removed only once its delivery succeeded, so a failed send never loses it.
    // local
    // !caps: (!actors !try)
    fn qos_cs_take<V>(st0: QosChanSt<V>, ref_: i64, block: bool, from: Pid<QosChanReply<V>>) -> QosChanSt<V> {
        let c = qoschanst_consumer(st0);
        if al_truthy(qoschanst_dead(st0)) {
            qos_send(from, acr_qos::QosChanReply::QosRItem(ref_, acr_qos::QosRecvResult::QosRecvClosed));
            st0
        } else if ((!c.is_none()) && (!(c == from))) {
            qos_send(from, acr_qos::QosChanReply::QosRItem(ref_, acr_qos::QosRecvResult::QosRecvDenied));
            qos_cs_bump(st0, "denied", 1)
        } else {
            let st = qos_cs_norm(if (c.is_none() && (!al_truthy(qoschanst_closed(st0)))) {
                qos_cs_bind(st0, from)
            } else {
                st0
            });
            let front = qoschanst_front(st);
            if (!front.is_none()) {
                if al_truthy(qos_send(from, acr_qos::QosChanReply::QosRGot(ref_, head(front)))) {
                    tail(qos_cs_pop(st))
                } else {
                    st
                }
            } else if al_truthy(qoschanst_closed(st)) {
                qos_send(from, acr_qos::QosChanReply::QosRItem(ref_, acr_qos::QosRecvResult::QosRecvClosed));
                st
            } else if al_truthy(block) {
                qos_cs_wait(st, make_qoswaiter(ref_, from))
            } else {
                qos_send(from, acr_qos::QosChanReply::QosRItem(ref_, acr_qos::QosRecvResult::QosEmpty));
                st
            }
        }
    }

    /// React to a watched actor's death: the consumer's death drops queued items and wakes parked
    /// producers with QosDeadConsumer; a dead producer's parked puts are pruned.
    // local
    // !caps: (!actors !try)
    fn qos_cs_down<V>(st: QosChanSt<V>, who: Pid<QosChanReply<V>>) -> QosChanSt<V> {
        let c = qoschanst_consumer(st);
        if ((!c.is_none()) && (c == who) && (!al_truthy(qoschanst_dead(st)))) {
            let n = qos_wake_parked(qos_cs_parked(st), acr_qos::QosSendResult::QosDeadConsumer, qoschanst_watcher(st), 0);
            let ctr = qos_bump(qos_bump(qoschanst_ctr(st), "dead_wakes", n), "dropped", qoschanst_depth(st));
            let st1 = qos_cs_wait(qos_cs_park(qos_cs_items(st, None, None, 0), None, None, 0), None);
            qos_cs_term(qos_cs_flow(st1, None, ctr), c, true, qoschanst_closed(st1))
        } else {
            let pr = qos_prune(qos_cs_parked(st), who, 0, None);
            if (head(pr) == 0) {
                st
            } else {
                qos_cs_bump(qos_cs_park(st, tail(pr), None, al_wrap((qoschanst_npark(st) - head(pr)))), "pruned", head(pr))
            }
        }
    }

    /// Close: wake parked producers with QosClosed and a blocked take with QosRecvClosed; queued items
    /// stay receivable and the broker exits once the FIFO is empty.
    // local
    // !caps: (!actors !try)
    fn qos_cs_close<V>(st: QosChanSt<V>) -> QosChanSt<V> {
        qos_wake_parked(qos_cs_parked(st), acr_qos::QosSendResult::QosClosed, qoschanst_watcher(st), 0);
        qos_wake_waiter(qoschanst_waiter(st), acr_qos::QosRecvResult::QosRecvClosed);
        qos_cs_term(qos_cs_wait(qos_cs_park(st, None, None, 0), None), qoschanst_consumer(st), qoschanst_dead(st), true)
    }

    /// Continue the broker loop, or exit (terminating the actor and, through its link, the watcher)
    /// once the channel is closed and drained.
    // local
    // !caps: (!actors !try)
    fn qos_chan_next<V>(st: QosChanSt<V>) -> Symbol {
        if (al_truthy(qoschanst_closed(st)) && (qoschanst_depth(st) == 0)) {
            sym("closed")
        } else {
            qos_chan_loop(st)
        }
    }

    /// Broker recv-match TCO loop.
    // local
    // !caps: (!actors !try)
    fn qos_chan_loop<V>(st: QosChanSt<V>) -> Symbol {
        let __xar_msg = recv(); // recv-match
        match __xar_msg {
            acr_qos::QosChanCmd::QosPut(ref_, x, block, from) => {
                qos_chan_next(qos_cs_put(st, ref_, x, block, from))
            }
            acr_qos::QosChanCmd::QosPutCancel(ref_, from) => {
                let hit = qos_unpark(qos_cs_parked(st), ref_, from, None);
                qos_send(from, acr_qos::QosChanReply::QosRCancelAck(ref_, head(hit)));
                if al_truthy(head(hit)) {
                    qos_send(qoschanst_watcher(st), acr_qos::QosWatchCmd::QosUnwatch(from));
                    qos_chan_next(qos_cs_bump(qos_cs_park(st, tail(hit), None, al_wrap((qoschanst_npark(st) - 1))), "timeouts", 1))
                } else {
                    qos_chan_next(st)
                }
            }
            acr_qos::QosChanCmd::QosTake(ref_, block, from) => {
                qos_chan_next(qos_cs_take(st, ref_, block, from))
            }
            acr_qos::QosChanCmd::QosTakeCancel(ref_, from) => {
                let w = qoschanst_waiter(st);
                let hit = ((!w.is_none()) && ((qoswaiter_ref(w) == ref_) && (qoswaiter_reply_to(w) == from)));
                qos_send(from, acr_qos::QosChanReply::QosRCancelAck(ref_, hit));
                qos_chan_next((if al_truthy(hit) { qos_cs_bump(qos_cs_wait(st, None), "timeouts", 1) } else { st }))
            }
            acr_qos::QosChanCmd::QosBind(ref_, c) => {
                let cur = qoschanst_consumer(st);
                if (al_truthy(qoschanst_dead(st)) || al_truthy(qoschanst_closed(st))) {
                    qos_send(c, acr_qos::QosChanReply::QosRBind(ref_, None));
                    qos_chan_next(st)
                } else if cur.is_none() {
                    qos_send(c, acr_qos::QosChanReply::QosRBind(ref_, true));
                    qos_chan_next(qos_cs_bind(st, c))
                } else if (cur == c) {
                    qos_send(c, acr_qos::QosChanReply::QosRBind(ref_, true));
                    qos_chan_next(st)
                } else {
                    qos_send(c, acr_qos::QosChanReply::QosRBind(ref_, None));
                    qos_chan_next(qos_cs_bump(st, "bind_rejected", 1))
                }
            }
            acr_qos::QosChanCmd::QosCStats(ref_, from) => {
                qos_send(from, acr_qos::QosChanReply::QosRStats(ref_, qos_cs_snapshot(st)));
                qos_chan_next(st)
            }
            acr_qos::QosChanCmd::QosCClose(ref_, from) => {
                let st1 = qos_cs_close(st);
                qos_send(from, acr_qos::QosChanReply::QosRAck(ref_));
                qos_chan_next(st1)
            }
            acr_qos::QosChanCmd::QosWatchDown(who) => {
                qos_chan_next(qos_cs_down(st, who))
            }
            _ => {
                qos_chan_next(st)
            }
        }
    }

    /// Unlink every watched actor.
    // local
    // !caps: !actors
    fn qos_unlink_all<V>(ps: Vec<Pid<QosChanReply<V>>>) -> bool {
        if ps.is_none() {
            true
        } else {
            sup::unlink(head(ps));
            qos_unlink_all(tail(ps))
        }
    }

    /// Death watcher loop: reference-counted trapped links to the consumer and parked producers report
    /// each death to the broker; when the broker exits the watcher unlinks everyone and exits, so a
    /// closed channel leaves no actor, link, or monitor behind.
    // local
    // !caps: (!actors !try)
    fn qos_watch_loop<V>(broker: Pid<QosChanCmd<V>>, cnt: HashMap<Pid<QosChanReply<V>>, i64>) -> Symbol {
        let __xar_msg = recv(); // recv-match
        if matches!(__xar_msg, acr_qos::QosWatchCmd::QosWatch(..)) {
            let p = __xar_msg.who;
            let c = al_map_get_or(cnt, p, 0);
            if (c == 0) {
                sup::link(p);
            }
            qos_watch_loop(broker, map_put(cnt, p, al_wrap((c + 1))))
        } else if matches!(__xar_msg, acr_qos::QosWatchCmd::QosUnwatch(..)) {
            let p = __xar_msg.who;
            let c = al_map_get_or(cnt, p, 0);
            if (c <= 0) {
                qos_watch_loop(broker, cnt)
            } else if (c == 1) {
                sup::unlink(p);
                qos_watch_loop(broker, map_del(cnt, p))
            } else {
                qos_watch_loop(broker, map_put(cnt, p, al_wrap((c - 1))))
            }
        } else if ((is_pair(__xar_msg) && (head(__xar_msg) == sym("exit")) && (is_pair(tail(__xar_msg)) && (is_pair(tail(tail(__xar_msg))) && tail(tail(tail(__xar_msg))).is_none()))) &&
            (|q| al_truthy(pidp(q)))(head(tail(__xar_msg)))) {
            let q = head(tail(__xar_msg));
            if (q == broker) {
                qos_unlink_all(map_keys(cnt));
                sym("done")
            } else if cnt.contains_key(q) {
                qos_send(broker, acr_qos::QosChanCmd::QosWatchDown(q));
                qos_watch_loop(broker, map_del(cnt, q))
            } else {
                qos_watch_loop(broker, cnt)
            }
        } else {
            qos_watch_loop(broker, cnt)
        }
    }

    /// Watcher entry: trap exits and link the broker (a broker that already exited reports noproc).
    // local
    // !caps: (!actors !try)
    fn qos_watch_start<V>(broker: Pid<QosChanCmd<V>>) -> Symbol {
        sup::trap_exit(true);
        sup::link(broker);
        qos_watch_loop(broker, HashMap::new())
    }

    /// Create a bounded channel: back-pressure engages when depth reaches high (<= 0 uses
    /// ALIEN_ACR_MBOX_WATERMARK under rt-qos, else 1024) and releases at low (clamped below high).
    // !caps: (!fs-ro !actors !try)
    pub fn qos_chan_new<V>(high: i64, low: i64) -> Pid<QosChanCmd<V>> {
        let wm = (if (high > 0) { 0 } else { qosconfig_mbox_watermark(qos_config()) });
        let h = (if (high > 0) { high } else { (if (wm > 0) { wm } else { 1024 }) });
        let l = (if (low < 0) { 0 } else { (if (low >= h) { al_wrap((h - 1)) } else { low }) });
        spawn(
            (|| {
                let me: Pid<QosChanCmd<V>> = self_();
                let w: Pid<QosWatchCmd<V>> = spawn(
                    (|| {
                        qos_watch_start(me)
                    }),
                    None
                );
                qos_chan_loop(make_qoschanst(None, None, 0, h, l, None, None, None, 0, None, None, w, None, None, HashMap::new()))
            }),
            None
        )
    }

    /// Take an already-queued broker reply for ref without waiting: (pair :ok reply) or (pair :dead nil).
    // local
    // !caps: !actors
    fn qos_cw_drain<V>(ref_: i64) -> (Symbol, Option<QosChanReply<V>>) {
        let __xar_msg = recv_timeout(0); // recv-match
        match __xar_msg {
            None => {
                cons(sym(":dead"), None)
            }
            Some(__xar_m) => {
                match __xar_m {
                    acr_qos::QosChanReply::QosRSent(r2, x) if (r2 == ref_) => {
                        cons(sym(":ok"), acr_qos::QosChanReply::QosRSent(r2, x))
                    }
                    acr_qos::QosChanReply::QosRGot(r2, x) if (r2 == ref_) => {
                        cons(sym(":ok"), acr_qos::QosChanReply::QosRGot(r2, x))
                    }
                    acr_qos::QosChanReply::QosRCancelAck(r2, x) if (r2 == ref_) => {
                        cons(sym(":ok"), acr_qos::QosChanReply::QosRCancelAck(r2, x))
                    }
                    acr_qos::QosChanReply::QosRItem(r2, x) if (r2 == ref_) => {
                        cons(sym(":ok"), acr_qos::QosChanReply::QosRItem(r2, x))
                    }
                    acr_qos::QosChanReply::QosRStats(r2, x) if (r2 == ref_) => {
                        cons(sym(":ok"), acr_qos::QosChanReply::QosRStats(r2, x))
                    }
                    acr_qos::QosChanReply::QosRBind(r2, x) if (r2 == ref_) => {
                        cons(sym(":ok"), acr_qos::QosChanReply::QosRBind(r2, x))
                    }
                    acr_qos::QosChanReply::QosRAck(r2) if (r2 == ref_) => {
                        cons(sym(":ok"), acr_qos::QosChanReply::QosRAck(r2))
                    }
                    _ => None
                }
            }
        }
    }

    /// Wait for the broker's next reply to ref until deadline-ns (< 0: no deadline), probing broker
    /// liveness after each quiet slice; the wait rounds the remaining time up, so a sub-millisecond rest
    /// never spins. Returns (pair :ok reply), (pair :timeout nil) only while the broker is alive, or (pair
    /// :dead nil) once it is gone with nothing queued (a dead broker can admit nothing further).
    // local
    // !caps: (!io !actors)
    fn qos_cw_wait<V>(ch: Pid<QosChanCmd<V>>, ref_: i64, slice: i64, deadline: i64) -> (Symbol, Option<QosChanReply<V>>) {
        let __xar_msg = recv_timeout(qos_slice_wait(slice, deadline)); // recv-match
        match __xar_msg {
            None => {
                if ((deadline >= 0) && (sys_time_ns() >= deadline)) {
                    if al_truthy(qos_alive_p(ch)) {
                        cons(sym(":timeout"), None)
                    } else {
                        qos_cw_drain(ref_)
                    }
                } else if al_truthy(qos_alive_p(ch)) {
                    qos_cw_wait(ch, ref_, qos_next_slice(slice), deadline)
                } else {
                    qos_cw_drain(ref_)
                }
            }
            Some(__xar_m) => {
                match __xar_m {
                    acr_qos::QosChanReply::QosRSent(r2, x) if (r2 == ref_) => {
                        cons(sym(":ok"), acr_qos::QosChanReply::QosRSent(r2, x))
                    }
                    acr_qos::QosChanReply::QosRGot(r2, x) if (r2 == ref_) => {
                        cons(sym(":ok"), acr_qos::QosChanReply::QosRGot(r2, x))
                    }
                    acr_qos::QosChanReply::QosRCancelAck(r2, x) if (r2 == ref_) => {
                        cons(sym(":ok"), acr_qos::QosChanReply::QosRCancelAck(r2, x))
                    }
                    acr_qos::QosChanReply::QosRItem(r2, x) if (r2 == ref_) => {
                        cons(sym(":ok"), acr_qos::QosChanReply::QosRItem(r2, x))
                    }
                    acr_qos::QosChanReply::QosRStats(r2, x) if (r2 == ref_) => {
                        cons(sym(":ok"), acr_qos::QosChanReply::QosRStats(r2, x))
                    }
                    acr_qos::QosChanReply::QosRBind(r2, x) if (r2 == ref_) => {
                        cons(sym(":ok"), acr_qos::QosChanReply::QosRBind(r2, x))
                    }
                    acr_qos::QosChanReply::QosRAck(r2) if (r2 == ref_) => {
                        cons(sym(":ok"), acr_qos::QosChanReply::QosRAck(r2))
                    }
                    _ => None
                }
            }
        }
    }

    /// Absolute deadline timeout-ms from now (clamped against i64 overflow), or -1 to wait without one.
    // local
    // !caps: !io
    fn qos_deadline(timeout_ms: i64) -> i64 {
        if (timeout_ms < 0) {
            -1
        } else {
            al_wrap((sys_time_ns() + al_wrap((qos_bounded_ms(timeout_ms) * 1000000))))
        }
    }

    /// Send result carried by a reply, or QosClosed for anything else.
    // local
    fn qos_sent_of<V>(rep: Option<QosChanReply<V>>) -> QosSendResult {
        if rep.is_none() {
            acr_qos::QosSendResult::QosClosed
        } else {
            match rep {
                acr_qos::QosChanReply::QosRSent(_, x) => {
                    x
                }
                _ => {
                    acr_qos::QosSendResult::QosClosed
                }
            }
        }
    }

    /// Receive result carried by a reply, or QosRecvClosed for anything else.
    // local
    fn qos_item_of<V>(rep: Option<QosChanReply<V>>) -> QosRecvResult<V> {
        if rep.is_none() {
            acr_qos::QosRecvResult::QosRecvClosed
        } else {
            match rep {
                acr_qos::QosChanReply::QosRGot(_, x) => {
                    acr_qos::QosRecvResult::QosGot(x)
                }
                acr_qos::QosChanReply::QosRItem(_, x) => {
                    x
                }
                _ => {
                    acr_qos::QosRecvResult::QosRecvClosed
                }
            }
        }
    }

    /// Settle a canceled put: wait for the broker's cancel ack (and the decision, which the broker sends
    /// first when it already admitted or failed the put). Returns that decision, QosTimedOut only when
    /// the broker confirmed the put was withdrawn, or QosClosed when it died before deciding, so a
    /// timed-out value is never admitted behind the caller's back.
    // local
    // !caps: (!io !actors)
    fn qos_send_settle<V>(ch: Pid<QosChanCmd<V>>, ref_: i64, got: Option<QosSendResult>, acked: bool) -> QosSendResult {
        let w = qos_cw_wait(ch, ref_, 25, -1);
        let rep = tail(w);
        if ((!(al_eq(head(w), sym(":ok")))) || rep.is_none()) {
            if got.is_none() {
                acr_qos::QosSendResult::QosClosed
            } else {
                got
            }
        } else {
            match rep {
                acr_qos::QosChanReply::QosRSent(_, x) => {
                    if al_truthy(acked) {
                        x
                    } else {
                        qos_send_settle(ch, ref_, x, None)
                    }
                }
                acr_qos::QosChanReply::QosRCancelAck(_, canceled) => {
                    if al_truthy(canceled) {
                        acr_qos::QosSendResult::QosTimedOut
                    } else if (!got.is_none()) {
                        got
                    } else {
                        qos_send_settle(ch, ref_, None, true)
                    }
                }
                _ => {
                    qos_send_settle(ch, ref_, got, acked)
                }
            }
        }
    }

    /// Settle a canceled take, like qos-send-settle: an item the broker handed over before the cancel
    /// is returned, never silently consumed.
    // local
    // !caps: (!io !actors)
    fn qos_recv_settle<V>(ch: Pid<QosChanCmd<V>>, ref_: i64, got: Option<QosRecvResult<V>>, acked: bool) -> QosRecvResult<V> {
        let w = qos_cw_wait(ch, ref_, 25, -1);
        let rep = tail(w);
        if ((!(al_eq(head(w), sym(":ok")))) || rep.is_none()) {
            if got.is_none() {
                acr_qos::QosRecvResult::QosRecvClosed
            } else {
                got
            }
        } else {
            match rep {
                acr_qos::QosChanReply::QosRGot(_, x) => {
                    if al_truthy(acked) {
                        acr_qos::QosRecvResult::QosGot(x)
                    } else {
                        qos_recv_settle(ch, ref_, acr_qos::QosRecvResult::QosGot(x), None)
                    }
                }
                acr_qos::QosChanReply::QosRItem(_, x) => {
                    if al_truthy(acked) {
                        x
                    } else {
                        qos_recv_settle(ch, ref_, x, None)
                    }
                }
                acr_qos::QosChanReply::QosRCancelAck(_, canceled) => {
                    if al_truthy(canceled) {
                        acr_qos::QosRecvResult::QosRecvTimedOut
                    } else if (!got.is_none()) {
                        got
                    } else {
                        qos_recv_settle(ch, ref_, None, true)
                    }
                }
                _ => {
                    qos_recv_settle(ch, ref_, got, acked)
                }
            }
        }
    }

    /// Bind the calling actor as the channel's only consumer (its death wakes blocked producers with
    /// QosDeadConsumer); t once the broker accepted, nil when another consumer is bound, the channel
    /// is closed or dead, or the broker is gone.
    // !caps: (!io !actors)
    pub fn qos_chan_bind<V>(ch: Pid<QosChanCmd<V>>) -> bool {
        let me: Pid<QosChanReply<V>> = self_();
        let ref_ = qos_fresh_ref();
        send(ch, acr_qos::QosChanCmd::QosBind(ref_, me));
        let w = qos_cw_wait(ch, ref_, 25, -1);
        let rep = tail(w);
        if rep.is_none() {
            None
        } else {
            match rep {
                acr_qos::QosChanReply::QosRBind(_, ok) => {
                    ok
                }
                _ => {
                    None
                }
            }
        }
    }

    /// Non-blocking send: QosAccepted, QosFull while back-pressure is engaged, QosDeadConsumer, or
    /// QosClosed (also when the broker is gone); it never parks, so it needs no cancellation.
    // !caps: (!io !actors)
    pub fn qos_try_send<V>(ch: Pid<QosChanCmd<V>>, x: V) -> QosSendResult {
        let me: Pid<QosChanReply<V>> = self_();
        let ref_ = qos_fresh_ref();
        send(ch, acr_qos::QosChanCmd::QosPut(ref_, x, None, me));
        qos_sent_of(tail(qos_cw_wait(ch, ref_, 25, -1)))
    }

    /// Blocking send honoring back-pressure: waits (up to timeout-ms; < 0 waits forever) until the depth
    /// falls to the low watermark, waking immediately with QosDeadConsumer or QosClosed. QosTimedOut
    /// means the broker withdrew the value; a put admitted while the timeout raced reports QosAccepted.
    // !caps: (!io !actors)
    pub fn qos_send_backpressure<V>(ch: Pid<QosChanCmd<V>>, x: V, timeout_ms: i64) -> QosSendResult {
        let me: Pid<QosChanReply<V>> = self_();
        let ref_ = qos_fresh_ref();
        send(ch, acr_qos::QosChanCmd::QosPut(ref_, x, true, me));
        let w = qos_cw_wait(ch, ref_, 25, qos_deadline(timeout_ms));
        if al_eq(head(w), sym(":timeout")) {
            send(ch, acr_qos::QosChanCmd::QosPutCancel(ref_, me));
            qos_send_settle(ch, ref_, None, None)
        } else {
            qos_sent_of(tail(w))
        }
    }

    /// Receive the oldest item: timeout-ms 0 polls (QosEmpty), < 0 waits forever, otherwise waits up to
    /// timeout-ms (QosRecvTimedOut, only once the broker withdrew the take). The first receiver becomes
    /// the bound consumer; other actors get QosRecvDenied. A gone broker yields QosRecvClosed.
    // !caps: (!io !actors)
    pub fn qos_recv<V>(ch: Pid<QosChanCmd<V>>, timeout_ms: i64) -> QosRecvResult<V> {
        let me: Pid<QosChanReply<V>> = self_();
        let ref_ = qos_fresh_ref();
        send(ch, acr_qos::QosChanCmd::QosTake(ref_, (!(timeout_ms == 0)), me));
        let w = qos_cw_wait(ch, ref_, 25, (if (timeout_ms > 0) { qos_deadline(timeout_ms) } else { -1 }));
        if al_eq(head(w), sym(":timeout")) {
            send(ch, acr_qos::QosChanCmd::QosTakeCancel(ref_, me));
            qos_recv_settle(ch, ref_, None, None)
        } else {
            qos_item_of(tail(w))
        }
    }

    /// Channel telemetry snapshot (an empty map when the broker is gone).
    // !caps: (!io !actors)
    pub fn qos_chan_stats<V>(ch: Pid<QosChanCmd<V>>) -> QosChanStats {
        let me: Pid<QosChanReply<V>> = self_();
        let ref_ = qos_fresh_ref();
        send(ch, acr_qos::QosChanCmd::QosCStats(ref_, me));
        let rep = tail(qos_cw_wait(ch, ref_, 25, -1));
        if rep.is_none() {
            HashMap::new()
        } else {
            match rep {
                acr_qos::QosChanReply::QosRStats(_, s) => {
                    s
                }
                _ => {
                    HashMap::new()
                }
            }
        }
    }

    /// Close the channel: blocked producers get QosClosed, a blocked take QosRecvClosed, later sends
    /// fail, queued items stay receivable, and the broker (with its watcher) exits once drained.
    /// t once closed (including when the broker was already gone).
    // !caps: (!io !actors)
    pub fn qos_chan_close<V>(ch: Pid<QosChanCmd<V>>) -> bool {
        let me: Pid<QosChanReply<V>> = self_();
        let ref_ = qos_fresh_ref();
        send(ch, acr_qos::QosChanCmd::QosCClose(ref_, me));
        qos_cw_wait(ch, ref_, 25, -1);
        true
    }

}

