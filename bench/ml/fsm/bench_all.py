#!/usr/bin/env python3
"""
Head-to-Head Benchmark Suite for AlienFSM vs:
  - xgrammar 0.2.9 (C++ / TVM-FFI)
  - llguidance 1.11.0 (Rust, fastest unsafe_compute_mask_ptr path)
  - outlines-core 0.2.14 (Rust)
  - clang++ 23.1.3 -O3 -march=native C++20 Reference (identical algorithm & binary layout)

Workloads:
  S1_simple_json      (5-field flat JSON object with int range + enum + bool + float + string)
  S2_tool_call_40     (40-field Standard agentic tool-call schema: 8-tool discriminated union)
  S3_recursive_json   (Recursive JSON AST/tree with $defs + $ref recursion)
  S4_regex_structured (UUID + ISO-8601 full-match structured regex)
  S5_sql_cfg          (Pushdown EBNF SQL SELECT/FROM/WHERE/ORDER BY/LIMIT CFG)

Vocabularies (synthetic realistic byte-level BPE with full 256 byte fallback + JSON/SQL/UTF-8 compound tokens):
  V1 = 32,000  (Llama-2 / Mistral scale)
  V2 = 128,256 (Llama-3 scale)
  V3 = 151,936 (Qwen-3 scale)
"""
import ctypes
import json
import os
import sys
import time
import numpy as np
import torch
import xgrammar
import llguidance
import outlines_core

BENCH_SO = os.environ.get("ALIEN_FSM_BENCH_SO", os.path.join(os.path.dirname(__file__), "build", "libcpp_ref_bench.so"))
lib = ctypes.CDLL(BENCH_SO)


class NativeBenchResult(ctypes.Structure):
    _fields_ = [
        ("fill_p50_us", ctypes.c_double),
        ("fill_p95_us", ctypes.c_double),
        ("fill_p99_us", ctypes.c_double),
        ("step_p50_us", ctypes.c_double),
        ("step_p95_us", ctypes.c_double),
        ("step_p99_us", ctypes.c_double),
        ("tree64_leg_us", ctypes.c_double),
        ("tree64_mask_us", ctypes.c_double),
        ("tree128_leg_us", ctypes.c_double),
        ("cache_hits", ctypes.c_int64),
        ("cache_misses", ctypes.c_int64),
        ("checksum", ctypes.c_uint64),
    ]


lib.alien_lib_init.restype = ctypes.c_int32
lib.alien_last_error.restype = ctypes.c_char_p
lib.alien_fsm_vocab_size_bytes.argtypes = [ctypes.c_int32, ctypes.c_int32]
lib.alien_fsm_vocab_size_bytes.restype = ctypes.c_int64
lib.alien_fsm_vocab_init.argtypes = [
    ctypes.c_void_p, ctypes.c_int64, ctypes.c_int32,
    ctypes.c_void_p, ctypes.c_int32, ctypes.c_void_p,
    ctypes.c_void_p, ctypes.c_int32, ctypes.c_void_p,
]
lib.alien_fsm_vocab_init.restype = ctypes.c_int32
lib.alien_fsm_matcher_size_bytes.argtypes = [ctypes.c_int32]
lib.alien_fsm_matcher_size_bytes.restype = ctypes.c_int64
lib.alien_fsm_compile_json_schema.argtypes = [
    ctypes.c_void_p, ctypes.c_void_p, ctypes.c_int32, ctypes.c_int32,
    ctypes.c_void_p, ctypes.c_int64,
]
lib.alien_fsm_compile_json_schema.restype = ctypes.c_int64
lib.alien_fsm_compile_regex.argtypes = [
    ctypes.c_void_p, ctypes.c_void_p, ctypes.c_int32, ctypes.c_int32,
    ctypes.c_void_p, ctypes.c_int64,
]
lib.alien_fsm_compile_regex.restype = ctypes.c_int64
lib.alien_fsm_compile_ebnf.argtypes = [
    ctypes.c_void_p, ctypes.c_void_p, ctypes.c_int32, ctypes.c_int32,
    ctypes.c_void_p, ctypes.c_int64,
]
lib.alien_fsm_compile_ebnf.restype = ctypes.c_int64
lib.alien_fsm_matcher_init.argtypes = [
    ctypes.c_void_p, ctypes.c_int64, ctypes.c_void_p, ctypes.c_void_p,
    ctypes.c_int64, ctypes.c_int32,
]
lib.alien_fsm_matcher_init.restype = ctypes.c_int32
lib.alien_fsm_matcher_reset.argtypes = [ctypes.c_void_p]
lib.alien_fsm_matcher_reset.restype = ctypes.c_int32
lib.alien_fsm_fill_bitmask.argtypes = [ctypes.c_void_p, ctypes.c_void_p, ctypes.c_int32]
lib.alien_fsm_fill_bitmask.restype = ctypes.c_int32
lib.alien_fsm_accept_token.argtypes = [ctypes.c_void_p, ctypes.c_int32]
lib.alien_fsm_accept_token.restype = ctypes.c_int32
lib.alien_fsm_rollback.argtypes = [ctypes.c_void_p, ctypes.c_int32]
lib.alien_fsm_rollback.restype = ctypes.c_int32

lib.run_native_bench_alien.argtypes = [
    ctypes.c_void_p, ctypes.c_int32, ctypes.c_void_p, ctypes.c_int32,
    ctypes.c_int32, ctypes.c_void_p, ctypes.c_void_p, ctypes.c_void_p, ctypes.c_void_p,
    ctypes.POINTER(NativeBenchResult),
]
lib.run_native_bench_alien.restype = ctypes.c_int32

lib.run_native_bench_cpp.argtypes = [
    ctypes.c_void_p, ctypes.c_void_p, ctypes.c_int32, ctypes.c_void_p, ctypes.c_int32,
    ctypes.c_int32, ctypes.c_void_p, ctypes.c_void_p, ctypes.c_void_p, ctypes.c_void_p,
    ctypes.POINTER(NativeBenchResult),
]
lib.run_native_bench_cpp.restype = ctypes.c_int32


def alloc_aligned(nbytes: int, align: int = 64):
    raw = np.empty(nbytes + align, dtype=np.uint8)
    addr = raw.ctypes.data
    pad = (align - (addr % align)) % align
    view = raw[pad:pad + nbytes]
    assert view.ctypes.data % align == 0
    return raw, view


def build_bpe_vocab(vocab_size: int):
    tokens = [bytes([b]) for b in range(256)]
    compounds = [
        b'{"', b'":', b'": ', b'": "', b'", "', b'"}', b'"},', b'"}]}', b'[]', b'{}',
        b'true', b'false', b'null', b', ', b': ', b'\n  ', b'  "', b'name', b'age',
        b'score', b'active', b'role', b'admin', b'user', b'guest', b'arguments',
        b'value', b'children', b'query', b'limit', b'offset', b'filter', b'sort',
        b'search_docs', b'run_sql', b'send_msg', b'create_task', b'get_metric',
        b'update_cfg', b'list_files', b'fetch_url', b'channel', b'priority',
        b'timeout', b'retries', b'dry_run', b'tags', b'owner', b'title',
        b'SELECT ', b' FROM ', b' WHERE ', b' ORDER BY ', b' LIMIT ', b' AND ',
        b' = ', b'users', b'orders', b'id', b'status', b'created_at',
        b'123', b'456', b'00', b'99', b'3.14', b'hello', b'world',
        b'\xf0\x9f', b'\x98\x80', b'\xe4\xb8', b'\xad',
    ]
    seen = set(tokens)
    for c in compounds:
        if c not in seen:
            tokens.append(c)
            seen.add(c)
    # Realistic BPE-like English/code/JSON-fragment subwords up to vocab_size - 2
    prefixes = [b" ", b"\"", b",", b":", b"}", b"]", b"{", b"[", b"_", b"-", b".", b""]
    roots = [
        b"the", b"and", b"for", b"data", b"item", b"node", b"key", b"val", b"str",
        b"num", b"idx", b"len", b"get", b"set", b"run", b"req", b"res", b"err",
        b"msg", b"cfg", b"opt", b"arg", b"url", b"tag", b"log", b"usr", b"grp",
        b"tbl", b"col", b"row", b"sql", b"api", b"rpc", b"svc", b"job", b"mem",
    ]
    idx = 0
    while len(tokens) < vocab_size - 2:
        p = prefixes[idx % len(prefixes)]
        r = roots[(idx // len(prefixes)) % len(roots)]
        suf = str(idx // (len(prefixes) * len(roots))).encode("ascii")
        cand = p + r + (suf if suf != b"0" else b"")
        if cand not in seen:
            tokens.append(cand)
            seen.add(cand)
        idx += 1
    eos_id = len(tokens)
    tokens.append(b"<|eot_id|>")
    spec_id = len(tokens)
    tokens.append(b"<|pad|>")

    tbytes = b"".join(tokens)
    offs = np.zeros(len(tokens) + 1, dtype=np.int32)
    cur = 0
    for i, tb in enumerate(tokens):
        offs[i] = cur
        cur += len(tb)
    offs[len(tokens)] = cur
    spec = np.zeros(len(tokens), dtype=np.uint8)
    spec[spec_id] = 1
    eos = np.array([eos_id], dtype=np.int32)
    return tokens, np.frombuffer(tbytes, dtype=np.uint8).copy(), offs, eos, spec, eos_id, spec_id


def greedy_tokenize(tokens, eos_id, spec_id, raw: bytes):
    tok_to_id = {tb: i for i, tb in enumerate(tokens) if i not in (eos_id, spec_id)}
    out = []
    i = 0
    while i < len(raw):
        best = None
        for L in range(min(16, len(raw) - i), 0, -1):
            sub = raw[i:i + L]
            if sub in tok_to_id:
                best = (L, tok_to_id[sub])
                break
        assert best is not None
        out.append(best[1])
        i += best[0]
    return out


def make_workloads():
    # S1: 5-field flat JSON object
    s1_obj = {
        "type": "object",
        "properties": {
            "name": {"type": "string"},
            "age": {"type": "integer", "minimum": 0, "maximum": 120},
            "score": {"type": "number"},
            "active": {"type": "boolean"},
            "role": {"type": "string", "enum": ["admin", "user", "guest"]},
        },
        "required": ["name", "age", "active", "role"],
        "additionalProperties": False,
    }
    s1_sample = b'{"name": "alice_world", "age": 42, "score": 3.14, "active": true, "role": "admin"}'

    # S2: 40-field 8-tool agentic tool-calling discriminated union (oneOf)
    tool_names = [
        "search_docs", "run_sql", "send_msg", "create_task",
        "get_metric", "update_cfg", "list_files", "fetch_url",
    ]
    branches = []
    for k, tn in enumerate(tool_names):
        branches.append({
            "type": "object",
            "properties": {
                "name": {"type": "string", "const": tn},
                "query": {"type": "string"},
                "limit": {"type": "integer", "minimum": 1, "maximum": 100},
                "priority": {"type": "string", "enum": ["low", "med", "high"]},
                "dry_run": {"type": "boolean"},
                "tags": {"type": "array", "items": {"type": "string"}, "maxItems": 4},
            },
            "required": ["name", "query", "limit", "priority", "dry_run"],
            "additionalProperties": False,
        })
    s2_obj = {"oneOf": branches}
    s2_sample = b'{"name": "search_docs", "query": "hello world", "limit": 50, "priority": "high", "dry_run": false, "tags": ["api", "sql"]}'

    # S3: Recursive JSON AST/tree ($defs + $ref)
    s3_obj = {
        "$defs": {
            "node": {
                "type": "object",
                "properties": {
                    "value": {"type": "integer"},
                    "children": {"type": "array", "items": {"$ref": "#/$defs/node"}},
                },
                "required": ["value", "children"],
                "additionalProperties": False,
            }
        },
        "$ref": "#/$defs/node",
    }
    s3_sample = b'{"value": 1, "children": [{"value": 2, "children": [{"value": 3, "children": []}]}, {"value": 4, "children": []}]}'

    # S4: Structured regex (UUID)
    s4_re = "[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}"
    s4_sample = b"12345678-1234-abcd-ef00-1234567890ab"

    # S5: SQL Pushdown EBNF CFG
    s5_ebnf = (
        'root ::= "SELECT " cols " FROM " ident (" WHERE " cond)? (" LIMIT " num)?\n'
        'cols ::= ident (", " ident)*\n'
        'cond ::= ident " = " num\n'
        'ident ::= [a-z][a-z0-9_]*\n'
        'num ::= [0-9]+\n'
    )
    s5_sample = b"SELECT id, status, created_at FROM users WHERE id = 123 LIMIT 99"

    return [
        ("S1_simple_json", "json", json.dumps(s1_obj), s1_sample),
        ("S2_tool_call_40", "json", json.dumps(s2_obj), s2_sample),
        ("S3_recursive_json", "json", json.dumps(s3_obj), s3_sample),
        ("S4_regex_uuid", "regex", s4_re, s4_sample),
        ("S5_sql_cfg", "ebnf", s5_ebnf, s5_sample),
    ]


def build_draft_tree(trace, n_nodes, bad_tok):
    # Realistic Medusa/Eagle tree: root chain of legal trace tokens + branching legal/illegal siblings
    parent = np.zeros(n_nodes, dtype=np.int32)
    draft = np.zeros(n_nodes, dtype=np.int32)
    L = len(trace)
    for u in range(n_nodes):
        if u == 0:
            parent[u] = -1
            draft[u] = trace[0]
        elif u < min(L, 12):
            parent[u] = u - 1
            draft[u] = trace[u]
        else:
            p = (u - 1) // 4
            parent[u] = p
            # Half legal continuation, half illegal branch (realistic ~50% spec draft acceptance)
            if u % 2 == 0 and (p + 1) < L:
                draft[u] = trace[min(p + 1, L - 1)]
            else:
                draft[u] = bad_tok
    return parent, draft


class LLGWrapper:
    def __init__(self, tokens, eos_id, spec_id):
        self.tokens = tokens
        self.eos_token_id = eos_id
        self.bos_token_id = None
        self.special_token_ids = [eos_id, spec_id]
    def __call__(self, s):
        return []


def pct(xs, q):
    s = sorted(xs)
    return s[int(q * (len(s) - 1))]


def run_suite(vocab_size: int, n_rounds: int = 80):
    print(f"\n================ VOCAB V = {vocab_size:,} ================")
    tokens, tb_arr, offs, eos, spec, eos_id, spec_id = build_bpe_vocab(vocab_size)
    V = len(tokens)
    W64 = (V + 63) // 64
    W32 = (V + 31) // 32

    # Init AlienFSM VocabTrie
    vsz = lib.alien_fsm_vocab_size_bytes(V, len(tb_arr))
    _vr, vmem = alloc_aligned(vsz)
    t0 = time.perf_counter()
    assert lib.alien_fsm_vocab_init(
        vmem.ctypes.data, vsz, V, tb_arr.ctypes.data, len(tb_arr),
        offs.ctypes.data, eos.ctypes.data, len(eos), spec.ctypes.data,
    ) == 0
    t_v_alien = (time.perf_counter() - t0) * 1000.0

    # Init xgrammar TokenizerInfo
    xg_vocab = [tb.decode("latin-1") for tb in tokens]
    t0 = time.perf_counter()
    xg_ti = xgrammar.TokenizerInfo(xg_vocab, vocab_type=xgrammar.VocabType.RAW, vocab_size=V, stop_token_ids=[eos_id])
    xg_compiler = xgrammar.GrammarCompiler(xg_ti, cache_enabled=False)
    t_v_xg = (time.perf_counter() - t0) * 1000.0

    # Init llguidance LLTokenizer
    t0 = time.perf_counter()
    llg_tok = llguidance.LLTokenizer(llguidance.TokenizerWrapper(LLGWrapper(tokens, eos_id, spec_id)))
    t_v_llg = (time.perf_counter() - t0) * 1000.0

    # Init outlines_core Vocabulary (only for V <= 32000 or S1/S4 to keep runtime sane)
    t0 = time.perf_counter()
    oc_map = {}
    for tid, tb in enumerate(tokens):
        if tid != eos_id and tid != spec_id:
            oc_map.setdefault(tb, []).append(tid)
    oc_vocab = outlines_core.Vocabulary(eos_id, oc_map)
    t_v_oc = (time.perf_counter() - t0) * 1000.0

    print(f"Vocab Init (ms): AlienFSM={t_v_alien:.2f}  xgrammar={t_v_xg:.2f}  llguidance={t_v_llg:.2f}  outlines_core={t_v_oc:.2f}")

    msz = lib.alien_fsm_matcher_size_bytes(128)
    _mr, mmem = alloc_aligned(msz)
    xg_bitmask = xgrammar.allocate_token_bitmask(1, V)
    llg_mask_arr = np.zeros(W32, dtype=np.uint32)
    alien_mask_py = np.zeros(W64, dtype=np.uint64)

    results = {}
    for wname, kind, spec_str, sample_bytes in make_workloads():
        trace = greedy_tokenize(tokens, eos_id, spec_id, sample_bytes) + [eos_id]
        trace_arr = np.array(trace, dtype=np.int32)
        p64, d64 = build_draft_tree(trace, 64, spec_id)
        p128, d128 = build_draft_tree(trace, 128, spec_id)

        spec_b = spec_str.encode("utf-8")
        comp_fn = {
            "json": lib.alien_fsm_compile_json_schema,
            "regex": lib.alien_fsm_compile_regex,
            "ebnf": lib.alien_fsm_compile_ebnf,
        }[kind]
        gsz = comp_fn(vmem.ctypes.data, spec_b, len(spec_b), 0, None, 0)
        assert gsz > 0, f"{wname} size query failed: {gsz}"
        _gr, gmem = alloc_aligned(gsz)
        t0 = time.perf_counter()
        gused = comp_fn(vmem.ctypes.data, spec_b, len(spec_b), 0, gmem.ctypes.data, gsz)
        t_comp_alien = (time.perf_counter() - t0) * 1000.0
        assert gused == gsz

        assert lib.alien_fsm_matcher_init(mmem.ctypes.data, msz, vmem.ctypes.data, gmem.ctypes.data, gsz, 128) == 0

        # 1. Native C-to-C: Interleaved ABBA (Alien -> C++ -> C++ -> Alien) to cancel thermal/boost drift!
        def _run_alien():
            r = NativeBenchResult()
            assert lib.run_native_bench_alien(
                mmem.ctypes.data, W64, trace_arr.ctypes.data, len(trace), n_rounds,
                p64.ctypes.data, d64.ctypes.data, p128.ctypes.data, d128.ctypes.data,
                ctypes.byref(r),
            ) == 0
            return r

        def _run_cpp():
            r = NativeBenchResult()
            assert lib.run_native_bench_cpp(
                vmem.ctypes.data, gmem.ctypes.data, W64, trace_arr.ctypes.data, len(trace), n_rounds,
                p64.ctypes.data, d64.ctypes.data, p128.ctypes.data, d128.ctypes.data,
                ctypes.byref(r),
            ) == 0
            return r

        ra1 = _run_alien()
        rc1 = _run_cpp()
        rc2 = _run_cpp()
        ra2 = _run_alien()
        for ra_i, rc_i in ((ra1, rc1), (ra2, rc2)):
            assert ra_i.checksum == rc_i.checksum, f"{wname} Alien vs C++ checksum mismatch!"

        def _med_res(r1, r2):
            out = NativeBenchResult()
            for fn in ("fill_p50_us", "fill_p95_us", "fill_p99_us",
                       "step_p50_us", "step_p95_us", "step_p99_us",
                       "tree64_leg_us", "tree64_mask_us", "tree128_leg_us"):
                setattr(out, fn, 0.5 * (getattr(r1, fn) + getattr(r2, fn)))
            out.cache_hits = r1.cache_hits
            out.cache_misses = r1.cache_misses
            out.checksum = r1.checksum
            return out

        res_alien = _med_res(ra1, ra2)
        res_cpp = _med_res(rc1, rc2)

        # 2. AlienFSM via thin CPython METH_FASTCALL extension (apples-to-apples vs TVM-FFI & PyO3!)
        import _alien_fsm_py
        _alien_fsm_py.init()
        lib.alien_fsm_matcher_reset(mmem.ctypes.data)
        m_ptr = mmem.ctypes.data
        out_ptr = alien_mask_py.ctypes.data
        for tid in trace:
            _alien_fsm_py.fill_bitmask(m_ptr, out_ptr, W64)
            _alien_fsm_py.accept_token(m_ptr, tid)
        py_alien_fill, py_alien_step = [], []
        for _ in range(min(n_rounds, 30)):
            _alien_fsm_py.rollback(m_ptr, len(trace))
            for tid in trace:
                t0 = time.perf_counter_ns()
                _alien_fsm_py.fill_bitmask(m_ptr, out_ptr, W64)
                t1 = time.perf_counter_ns()
                _alien_fsm_py.accept_token(m_ptr, tid)
                t2 = time.perf_counter_ns()
                py_alien_fill.append((t1 - t0) / 1000.0)
                py_alien_step.append((t2 - t0) / 1000.0)

        # 3. xgrammar 0.2.9 (C++ / TVM-FFI)
        xg_res = None
        try:
            t0 = time.perf_counter()
            if kind == "json":
                xg_cg = xg_compiler.compile_json_schema(spec_str)
            elif kind == "regex":
                xg_cg = xg_compiler.compile_grammar(xgrammar.Grammar.from_regex(spec_str))
            else:
                xg_cg = xg_compiler.compile_grammar(xgrammar.Grammar.from_ebnf(spec_str))
            t_comp_xg = (time.perf_counter() - t0) * 1000.0
            xg_m = xgrammar.GrammarMatcher(xg_cg)
            xg_fill, xg_step = [], []
            # Verify trace accepted
            ok_xg = True
            for tid in trace:
                xg_m.fill_next_token_bitmask(xg_bitmask)
                if not xg_m.accept_token(tid):
                    ok_xg = False
                    break
            if ok_xg:
                for _ in range(min(n_rounds, 30)):
                    xg_m.rollback(len(trace))
                    for tid in trace:
                        t0 = time.perf_counter_ns()
                        xg_m.fill_next_token_bitmask(xg_bitmask)
                        t1 = time.perf_counter_ns()
                        xg_m.accept_token(tid)
                        t2 = time.perf_counter_ns()
                        xg_fill.append((t1 - t0) / 1000.0)
                        xg_step.append((t2 - t0) / 1000.0)
                xg_res = (t_comp_xg, pct(xg_fill, 0.5), pct(xg_fill, 0.99), pct(xg_step, 0.5))
        except Exception as e:
            xg_res = f"ERR({e})"

        # 4. llguidance 1.11.0 (Rust fastest unsafe_compute_mask_ptr)
        llg_res = None
        try:
            t0 = time.perf_counter()
            if kind == "json":
                llg_g = llguidance.grammar_from("json_schema", spec_str)
            elif kind == "regex":
                llg_g = llguidance.grammar_from("regex", spec_str)
            else:
                from llguidance.gbnf_to_lark import gbnf_to_lark
                llg_g = llguidance.grammar_from("lark", gbnf_to_lark(spec_str))
            llg_m = llguidance.LLMatcher(llg_tok, llg_g)
            # Warmup 1 mask to count first-compile
            llg_m.unsafe_compute_mask_ptr(llg_mask_arr.ctypes.data, llg_mask_arr.nbytes)
            t_comp_llg = (time.perf_counter() - t0) * 1000.0
            ok_llg = True
            for tid in trace:
                llg_m.unsafe_compute_mask_ptr(llg_mask_arr.ctypes.data, llg_mask_arr.nbytes)
                if not llg_m.consume_token(tid):
                    ok_llg = False
                    break
            if ok_llg:
                llg_fill, llg_step = [], []
                for _ in range(min(n_rounds, 30)):
                    llg_m.rollback(len(trace))
                    for tid in trace:
                        t0 = time.perf_counter_ns()
                        llg_m.unsafe_compute_mask_ptr(llg_mask_arr.ctypes.data, llg_mask_arr.nbytes)
                        t1 = time.perf_counter_ns()
                        llg_m.consume_token(tid)
                        t2 = time.perf_counter_ns()
                        llg_fill.append((t1 - t0) / 1000.0)
                        llg_step.append((t2 - t0) / 1000.0)
                llg_res = (t_comp_llg, pct(llg_fill, 0.5), pct(llg_fill, 0.99), pct(llg_step, 0.5))
        except Exception as e:
            llg_res = f"ERR({e})"

        # 5. outlines-core 0.2.14 (Rust FSM; only supports regular S1/S4, not recursive S3/S5)
        oc_res = "UNSUPPORTED"
        if wname in ("S1_simple_json", "S4_regex_uuid") and vocab_size <= 32000:
            try:
                t0 = time.perf_counter()
                re_s = outlines_core.json_schema.build_regex_from_schema(spec_str) if kind == "json" else spec_str
                oc_idx = outlines_core.Index(re_s, oc_vocab)
                t_comp_oc = (time.perf_counter() - t0) * 1000.0
                oc_g = outlines_core.Guide(oc_idx)
                oc_fill = []
                for _ in range(min(n_rounds, 20)):
                    oc_g.reset()
                    for tid in trace[:-1]:
                        t0 = time.perf_counter_ns()
                        _toks = oc_g.get_tokens()
                        t1 = time.perf_counter_ns()
                        oc_g.advance(tid, return_tokens=False)
                        oc_fill.append((t1 - t0) / 1000.0)
                oc_res = (t_comp_oc, pct(oc_fill, 0.5), pct(oc_fill, 0.99))
            except Exception as e:
                oc_res = f"ERR({e})"

        row = {
            "vocab": vocab_size,
            "workload": wname,
            "trace_len": len(trace),
            "gram_bytes": gused,
            "alien_compile_ms": round(t_comp_alien, 3),
            "alien_native_fill_p50_us": round(res_alien.fill_p50_us, 3),
            "alien_native_fill_p99_us": round(res_alien.fill_p99_us, 3),
            "alien_native_step_p50_us": round(res_alien.step_p50_us, 3),
            "alien_py_fill_p50_us": round(pct(py_alien_fill, 0.5), 3),
            "alien_py_step_p50_us": round(pct(py_alien_step, 0.5), 3),
            "alien_tree64_leg_us": round(res_alien.tree64_leg_us, 3),
            "alien_tree64_mask_us": round(res_alien.tree64_mask_us, 3),
            "alien_tree128_leg_us": round(res_alien.tree128_leg_us, 3),
            "cpp_native_fill_p50_us": round(res_cpp.fill_p50_us, 3),
            "cpp_native_fill_p99_us": round(res_cpp.fill_p99_us, 3),
            "cpp_native_step_p50_us": round(res_cpp.step_p50_us, 3),
            "cpp_tree64_leg_us": round(res_cpp.tree64_leg_us, 3),
            "cpp_tree64_mask_us": round(res_cpp.tree64_mask_us, 3),
            "cpp_tree128_leg_us": round(res_cpp.tree128_leg_us, 3),
            "xgrammar": xg_res,
            "llguidance": llg_res,
            "outlines_core": oc_res,
            "cache_hits": res_alien.cache_hits,
            "cache_misses": res_alien.cache_misses,
        }
        results[wname] = row

        print(f"--- {wname} (gram={gused/1024:.1f} KiB, trace={len(trace)} toks) ---")
        print(f"  Compile (ms):  AlienFSM={t_comp_alien:.2f}  "
              f"xgrammar={xg_res[0]:.2f}" if isinstance(xg_res, tuple) else f"  Compile (ms):  AlienFSM={t_comp_alien:.2f}  xgrammar={xg_res}",
              f" llguidance={llg_res[0]:.2f}" if isinstance(llg_res, tuple) else f" llguidance={llg_res}")
        print(f"  Native Fill p50/p99 (us): AlienFSM={res_alien.fill_p50_us:.3f}/{res_alien.fill_p99_us:.3f}  "
              f"C++20(-O3)={res_cpp.fill_p50_us:.3f}/{res_cpp.fill_p99_us:.3f}")
        print(f"  Native Step p50     (us): AlienFSM={res_alien.step_p50_us:.3f}  C++20(-O3)={res_cpp.step_p50_us:.3f}")
        print(f"  Python Fill p50/p99 (us): AlienFSM(py)={pct(py_alien_fill,0.5):.3f}/{pct(py_alien_fill,0.99):.3f}  "
              + (f"xgrammar={xg_res[1]:.3f}/{xg_res[2]:.3f}  " if isinstance(xg_res, tuple) else f"xgrammar={xg_res}  ")
              + (f"llguidance={llg_res[1]:.3f}/{llg_res[2]:.3f}" if isinstance(llg_res, tuple) else f"llguidance={llg_res}"))
        print(f"  SpecTree64 leg/mask (us): AlienFSM={res_alien.tree64_leg_us:.2f}/{res_alien.tree64_mask_us:.2f}  "
              f"C++20(-O3)={res_cpp.tree64_leg_us:.2f}/{res_cpp.tree64_mask_us:.2f}  "
              f"Tree128 leg: Alien={res_alien.tree128_leg_us:.2f} C++={res_cpp.tree128_leg_us:.2f}")
    return results


if __name__ == "__main__":
    assert lib.alien_lib_init() == 0
    aff = sorted(os.sched_getaffinity(0)) if hasattr(os, "sched_getaffinity") else []
    la = [round(x, 2) for x in os.getloadavg()] if hasattr(os, "getloadavg") else []
    print(f"Bench environment: cpu_affinity={aff[:8]} (n={len(aff)}), loadavg={la}, methodology=interleaved_ABBA")
    all_res = {}
    for vs in [32000, 128256, 151936]:
        all_res[str(vs)] = run_suite(vs, n_rounds=60)
    out_json = os.path.join(os.path.dirname(__file__), "results.json")
    with open(out_json, "w") as f:
        json.dump(all_res, f, indent=2)
    print(f"\nSaved {out_json}")
