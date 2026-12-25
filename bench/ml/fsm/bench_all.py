#!/usr/bin/env python3
"""Thin Python rival worker for AlienFSM benchmarks (--worker); orchestration lives in bench_all.aln."""
import base64, ctypes, json, os, struct, sys, time

def pct(xs, q):
    return sorted(xs)[int(q * (len(xs) - 1))]

def alloc_aligned(nbytes, align=64):
    raw = (ctypes.c_uint8 * (nbytes + align))()
    return raw, (ctypes.addressof(raw) + align - 1) & ~(align - 1)

def bench_py_alien(so_path, tb, offs_raw, vocab_size, eos_id, spec_id, workloads, n_rounds, allow_ctypes=False):
    lib = ctypes.CDLL(so_path)
    p, cp, i32, i64 = ctypes.c_void_p, ctypes.c_char_p, ctypes.c_int32, ctypes.c_int64
    csig = ([p, cp, i32, i32, p, i64], i64)
    for suf, (at, rt) in (
        ("vocab_size_bytes", ([i32, i32], i64)), ("vocab_init", ([p, i64, i32, p, i32, p, p, i32, p], i32)),
        ("matcher_size_bytes", ([i32], i64)), ("compile_json_schema", csig), ("compile_regex", csig), ("compile_ebnf", csig),
        ("matcher_init", ([p, i64, p, p, i64, i32], i32)), ("matcher_reset", ([p], i32)),
        ("fill_bitmask", ([p, p, i32], i32)), ("accept_token", ([p, i32], i32)), ("rollback", ([p, i32], i32)),
    ):
        fn = getattr(lib, "alien_fsm_" + suf)
        fn.argtypes, fn.restype = at, rt
    assert lib.alien_lib_init() == 0
    tb_b, ob_b = ctypes.create_string_buffer(tb, len(tb)), ctypes.create_string_buffer(offs_raw, len(offs_raw))
    eos_b, spec_b = (i32 * 1)(eos_id), (ctypes.c_uint8 * vocab_size)()
    spec_b[spec_id] = 1
    vsz, msz = lib.alien_fsm_vocab_size_bytes(vocab_size, len(tb)), lib.alien_fsm_matcher_size_bytes(128)
    (_vr, vptr), (_mr, mptr) = alloc_aligned(vsz), alloc_aligned(msz)
    assert lib.alien_fsm_vocab_init(vptr, vsz, vocab_size, tb_b, len(tb), ob_b, eos_b, 1, spec_b) == 0
    w64 = (vocab_size + 63) // 64
    mbuf = (ctypes.c_uint64 * w64)()
    out_ptr = ctypes.addressof(mbuf)
    try:
        import _alien_fsm_py as py_mod
        py_mod.init()
        fill_fn, acc_fn, rb_fn, backend = py_mod.fill_bitmask, py_mod.accept_token, py_mod.rollback, "ext"
    except Exception as e:
        if not allow_ctypes:
            raise RuntimeError(f"_alien_fsm_py unavailable ({e}); pass --allow-ctypes-fallback to benchmark ctypes")
        fill_fn, acc_fn, rb_fn, backend = lib.alien_fsm_fill_bitmask, lib.alien_fsm_accept_token, lib.alien_fsm_rollback, "ctypes"
    cmap = {"json": lib.alien_fsm_compile_json_schema, "regex": lib.alien_fsm_compile_regex, "ebnf": lib.alien_fsm_compile_ebnf}
    out, rounds, pc_ns = {}, min(n_rounds, 30), time.perf_counter_ns
    for w in workloads:
        sb, cfn, trace = w["spec"].encode("utf-8"), cmap[w["kind"]], w["trace"]
        gsz = cfn(vptr, sb, len(sb), 0, None, 0)
        assert gsz > 0
        _gr, gptr = alloc_aligned(gsz)
        assert cfn(vptr, sb, len(sb), 0, gptr, gsz) == gsz
        assert lib.alien_fsm_matcher_init(mptr, msz, vptr, gptr, gsz, 128) == 0 and lib.alien_fsm_matcher_reset(mptr) == 0
        assert all((fill_fn(mptr, out_ptr, w64), acc_fn(mptr, tid) == 0)[1] for tid in trace)
        fills, steps = [], []
        for _ in range(rounds):
            rb_fn(mptr, len(trace))
            for tid in trace:
                t0 = pc_ns()
                fill_fn(mptr, out_ptr, w64)
                t1 = pc_ns()
                acc_fn(mptr, tid)
                t2 = pc_ns()
                fills.append((t1 - t0) / 1000.0)
                steps.append((t2 - t0) / 1000.0)
        out[w["name"]] = (pct(fills, 0.5), pct(fills, 0.99), pct(steps, 0.5))
    return out, backend

def _run_rival(name, workloads, setup_fn, init_ms, per_wl, errs):
    try:
        init_ms[name], eval_fn = setup_fn()
    except Exception as e:
        errs.append(f"{name}: {e}")
        for w in workloads:
            per_wl[w["name"]][name] = f"ERR({e})"
        return
    for w in workloads:
        try:
            res = per_wl[w["name"]][name] = eval_fn(w)
            if res is None:
                errs.append(f"{name} rejected trace on {w['name']}")
        except Exception as e:
            errs.append(f"{name} {w['name']}: {e}")
            per_wl[w["name"]][name] = f"ERR({e})"

def bench_rivals(tokens, eos_id, spec_id, vocab_size, workloads, n_rounds, allow_missing=False):
    init_ms = {"xgrammar": None, "llguidance": None, "outlines_core": None}
    per_wl = {w["name"]: {"xgrammar": None, "llguidance": None, "outlines_core": "UNSUPPORTED"} for w in workloads}
    r30, r20, pc_ns, errs = min(n_rounds, 30), min(n_rounds, 20), time.perf_counter_ns, []
    def setup_xg():
        import xgrammar as xg
        t0 = time.perf_counter()
        comp = xg.GrammarCompiler(xg.TokenizerInfo([b.decode("latin-1") for b in tokens], vocab_type=xg.VocabType.RAW, vocab_size=vocab_size, stop_token_ids=[eos_id]), cache_enabled=False)
        t_init, bm = (time.perf_counter() - t0) * 1000.0, xg.allocate_token_bitmask(1, vocab_size)
        def eval_w(w):
            ts = time.perf_counter()
            cg = comp.compile_json_schema(w["spec"]) if w["kind"] == "json" else comp.compile_grammar(xg.Grammar.from_regex(w["spec"]) if w["kind"] == "regex" else xg.Grammar.from_ebnf(w["spec"]))
            tc, m, trace = (time.perf_counter() - ts) * 1000.0, xg.GrammarMatcher(cg), w["trace"]
            if not all((m.fill_next_token_bitmask(bm), m.accept_token(tid))[1] for tid in trace):
                return None
            fills, steps = [], []
            for _ in range(r30):
                m.rollback(len(trace))
                for tid in trace:
                    t0 = pc_ns()
                    m.fill_next_token_bitmask(bm)
                    t1 = pc_ns()
                    m.accept_token(tid)
                    t2 = pc_ns()
                    fills.append((t1 - t0) / 1000.0)
                    steps.append((t2 - t0) / 1000.0)
            return [tc, pct(fills, 0.5), pct(fills, 0.99), pct(steps, 0.5)]
        return t_init, eval_w
    def setup_llg():
        import llguidance as llg
        wrap = type("_LLGWrap", (), {"__call__": lambda _s, _x: [], "tokens": tokens, "eos_token_id": eos_id, "bos_token_id": None, "special_token_ids": [eos_id, spec_id]})()
        t0 = time.perf_counter()
        ltok, t_init = llg.LLTokenizer(llg.TokenizerWrapper(wrap)), (time.perf_counter() - t0) * 1000.0
        # Keep lb alive in eval_w closure (prevents GC/UAF); hoist lptr/lnb like AlienFSM(py) (no per-step np.ctypes.data overhead).
        lb = (ctypes.c_uint32 * ((vocab_size + 31) // 32))()
        def eval_w(w):
            lptr, lnb = ctypes.addressof(lb), ctypes.sizeof(lb)
            ts = time.perf_counter()
            spec = __import__("llguidance.gbnf_to_lark", fromlist=["gbnf_to_lark"]).gbnf_to_lark(w["spec"]) if w["kind"] == "ebnf" else w["spec"]
            m = llg.LLMatcher(ltok, llg.grammar_from({"json": "json_schema", "regex": "regex", "ebnf": "lark"}[w["kind"]], spec))
            m.unsafe_compute_mask_ptr(lptr, lnb)
            tc, trace = (time.perf_counter() - ts) * 1000.0, w["trace"]
            if not all((m.unsafe_compute_mask_ptr(lptr, lnb), m.consume_token(tid))[1] for tid in trace):
                return None
            fills, steps = [], []
            for _ in range(r30):
                m.rollback(len(trace))
                for tid in trace:
                    t0 = pc_ns()
                    m.unsafe_compute_mask_ptr(lptr, lnb)
                    t1 = pc_ns()
                    m.consume_token(tid)
                    t2 = pc_ns()
                    fills.append((t1 - t0) / 1000.0)
                    steps.append((t2 - t0) / 1000.0)
            return [tc, pct(fills, 0.5), pct(fills, 0.99), pct(steps, 0.5)]
        return t_init, eval_w
    def setup_oc():
        import outlines_core as oc
        t0, omap = time.perf_counter(), {}
        for tid, tb in enumerate(tokens):
            if tid not in (eos_id, spec_id):
                omap.setdefault(tb, []).append(tid)
        ovoc, t_init = oc.Vocabulary(eos_id, omap), (time.perf_counter() - t0) * 1000.0
        def eval_w(w):
            ts = time.perf_counter()
            guide = oc.Guide(oc.Index(oc.json_schema.build_regex_from_schema(w["spec"]) if w["kind"] == "json" else w["spec"], ovoc))
            tc, fills = (time.perf_counter() - ts) * 1000.0, []
            for _ in range(r20):
                guide.reset()
                for tid in w["trace"][:-1]:
                    t0 = pc_ns()
                    guide.get_tokens()
                    fills.append((pc_ns() - t0) / 1000.0)
                    guide.advance(tid, return_tokens=False)
            return [tc, pct(fills, 0.5), pct(fills, 0.99)]
        return t_init, eval_w
    oc_wls = [w for w in workloads if w["name"] in ("S1_simple_json", "S4_regex_uuid") and vocab_size <= 32000]
    for nm, wls, fn in (("xgrammar", workloads, setup_xg), ("llguidance", workloads, setup_llg), ("outlines_core", oc_wls, setup_oc)):
        _run_rival(nm, wls, fn, init_ms, per_wl, errs)
    if errs and not allow_missing:
        raise RuntimeError("; ".join(errs) + " (pass --allow-missing-rivals or --skip-python-rivals)")
    return init_ms, per_wl

def run_worker():
    req = json.load(sys.stdin)
    tb, offs_raw = base64.b64decode(req["token_bytes_b64"]), base64.b64decode(req["offsets_le32_b64"])
    offs = struct.unpack(f"<{len(offs_raw) // 4}i", offs_raw)
    tokens = [tb[offs[i]:offs[i + 1]] for i in range(len(offs) - 1)]
    py_res, py_backend = bench_py_alien(req["so"], tb, offs_raw, req["vocab_size"], req["eos_id"], req["spec_id"], req["workloads"], req["n_rounds"], bool(req.get("allow_ctypes_fallback", False)))
    init_ms, per_wl = bench_rivals(tokens, req["eos_id"], req["spec_id"], req["vocab_size"], req["workloads"], req["n_rounds"], bool(req.get("allow_missing_rivals", False)))
    out_wls = {w["name"]: {"alien_py_fill_p50_us": py_res[w["name"]][0], "alien_py_fill_p99_us": py_res[w["name"]][1], "alien_py_step_p50_us": py_res[w["name"]][2], **per_wl[w["name"]]} for w in req["workloads"]}
    sys.stdout.write(json.dumps({"alien_py_backend": py_backend, "vocab_init_ms": init_ms, "workloads": out_wls}, separators=(",", ":")) + "\n")

if __name__ == "__main__":
    if sys.argv[1:] == ["--worker"]:
        run_worker()
    else:
        here = os.path.dirname(os.path.abspath(__file__))
        root = os.path.abspath(os.path.join(here, "..", "..", ".."))
        arun, aln = os.path.join(root, "build", "alien-run"), os.path.join(here, "bench_all.aln")
        if os.path.isfile(arun) and os.access(arun, os.X_OK):
            args = sys.argv[1:]
            py = [] if not sys.executable or any(a == "--python" or a.startswith("--python=") for a in args) else [f"--python={sys.executable}"]
            os.execv(arun, [arun, "--lib-dir", os.path.join(root, "lib"), "--lib-dir", here, aln] + py + args)
        sys.stderr.write(f"usage: {arun} --lib-dir lib --lib-dir bench/ml/fsm {aln} [options]\n")
        sys.exit(2)
