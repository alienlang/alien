#!/usr/bin/env python3
"""End-to-end smoke + correctness test for AlienFSM pure-.aln shared library."""
import ctypes
import json
import time
import numpy as np
import jsonschema

import os as _os
LIB_PATH = _os.environ.get("ALIEN_FSM_LIB", _os.path.join(_os.path.dirname(__file__), "..", "build", "libalien_fsm.so"))
lib = ctypes.CDLL(LIB_PATH)

# Bind C99 signatures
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
lib.alien_fsm_validate_grammar.argtypes = [ctypes.c_void_p, ctypes.c_void_p, ctypes.c_int64]
lib.alien_fsm_validate_grammar.restype = ctypes.c_int32
lib.alien_fsm_matcher_init.argtypes = [
    ctypes.c_void_p, ctypes.c_int64, ctypes.c_void_p, ctypes.c_void_p,
    ctypes.c_int64, ctypes.c_int32,
]
lib.alien_fsm_matcher_init.restype = ctypes.c_int32
lib.alien_fsm_matcher_reset.argtypes = [ctypes.c_void_p]
lib.alien_fsm_matcher_reset.restype = ctypes.c_int32
lib.alien_fsm_fill_bitmask.argtypes = [ctypes.c_void_p, ctypes.c_void_p, ctypes.c_int32]
lib.alien_fsm_fill_bitmask.restype = ctypes.c_int32
lib.alien_fsm_fill_bitmask_u32.argtypes = [ctypes.c_void_p, ctypes.c_void_p, ctypes.c_int32]
lib.alien_fsm_fill_bitmask_u32.restype = ctypes.c_int32
lib.alien_fsm_accept_token.argtypes = [ctypes.c_void_p, ctypes.c_int32]
lib.alien_fsm_accept_token.restype = ctypes.c_int32
lib.alien_fsm_rollback.argtypes = [ctypes.c_void_p, ctypes.c_int32]
lib.alien_fsm_rollback.restype = ctypes.c_int32
lib.alien_fsm_is_terminated.argtypes = [ctypes.c_void_p]
lib.alien_fsm_is_terminated.restype = ctypes.c_int32
lib.alien_fsm_verify_draft_tree.argtypes = [
    ctypes.c_void_p, ctypes.c_int32, ctypes.c_void_p, ctypes.c_void_p,
    ctypes.c_int32, ctypes.c_void_p, ctypes.c_void_p, ctypes.c_int64,
]
lib.alien_fsm_verify_draft_tree.restype = ctypes.c_int32
lib.alien_fsm_commit_tree_path.argtypes = [ctypes.c_void_p, ctypes.c_void_p, ctypes.c_int32]
lib.alien_fsm_commit_tree_path.restype = ctypes.c_int32
lib.alien_fsm_cache_hits.argtypes = [ctypes.c_void_p]
lib.alien_fsm_cache_hits.restype = ctypes.c_int64
lib.alien_fsm_cache_misses.argtypes = [ctypes.c_void_p]
lib.alien_fsm_cache_misses.restype = ctypes.c_int64


def alloc_aligned(nbytes: int, align: int = 64):
    raw = np.empty(nbytes + align, dtype=np.uint8)
    addr = raw.ctypes.data
    pad = (align - (addr % align)) % align
    view = raw[pad:pad + nbytes]
    assert view.ctypes.data % align == 0
    return raw, view


def build_realistic_vocab(vocab_size: int = 4096):
    tokens = []
    # 0..255: single bytes (covers all raw UTF-8 split bytes!)
    for b in range(256):
        tokens.append(bytes([b]))
    # Common compound JSON, SQL, and UTF-8 tokens
    compounds = [
        b'{"', b'":', b'": ', b'": "', b'", "', b'"}', b'"},', b'"}]}', b'[]', b'{}',
        b'true', b'false', b'null', b', ', b': ', b'\n  ', b'  "', b'name', b'age',
        b'score', b'active', b'role', b'admin', b'user', b'guest', b'arguments',
        b'value', b'children', b'SELECT ', b' FROM ', b' WHERE ', b' ORDER BY ',
        b' LIMIT ', b' AND ', b' OR ', b' = ', b' > ', b' < ', b'users', b'orders',
        b'id', b'status', b'created_at', b'123', b'456', b'00', b'99', b'3.14',
        # Split multi-byte UTF-8 emoji U+1F600 = F0 9F 98 80
        b'\xf0\x9f', b'\x98\x80', b'\x98\x80"', b'\xf0\x9f\x98\x80',
        # 3-byte CJK U+4E2D = E4 B8 AD
        b'\xe4\xb8', b'\xad', b'\xad", ',
        # Invalid UTF-8 sequences (overlong, surrogate, >10FFFF)
        b'\xc0\xaf', b'\xed\xa0\x80', b'\xf4\x90\x80\x80', b'\x80',
        # Special tokens
        b'<|eot_id|>', b'<|begin_of_text|>',
    ]
    for c in compounds:
        tokens.append(c)
    # Pad up to vocab_size with realistic BPE word pieces
    i = 0
    while len(tokens) < vocab_size - 2:
        tokens.append(f"tok{i}".encode("ascii"))
        i += 1
    eos_id = len(tokens)
    tokens.append(b"<|end|>")
    spec_id = len(tokens)
    tokens.append(b"<|pad|>")

    tbytes = b"".join(tokens)
    offs = np.zeros(len(tokens) + 1, dtype=np.int32)
    cur = 0
    for idx, tb in enumerate(tokens):
        offs[idx] = cur
        cur += len(tb)
    offs[len(tokens)] = cur
    spec = np.zeros(len(tokens), dtype=np.uint8)
    spec[spec_id] = 1
    eos = np.array([eos_id], dtype=np.int32)
    return tokens, np.frombuffer(tbytes, dtype=np.uint8).copy(), offs, eos, spec, eos_id, spec_id


def check_bit(mask_u64, tok):
    return int((int(mask_u64[tok >> 6]) >> (tok & 63)) & 1)


def main():
    assert lib.alien_lib_init() == 0
    tokens, tb_arr, offs, eos, spec, eos_id, spec_id = build_realistic_vocab(4096)
    V = len(tokens)
    W64 = (V + 63) // 64

    vsz = lib.alien_fsm_vocab_size_bytes(V, len(tb_arr))
    print(f"Vocab V={V}, tot_bytes={len(tb_arr)}, arena={vsz} B")
    _vr, vmem = alloc_aligned(vsz)
    t0 = time.perf_counter()
    rc = lib.alien_fsm_vocab_init(
        vmem.ctypes.data, vsz, V, tb_arr.ctypes.data, len(tb_arr),
        offs.ctypes.data, eos.ctypes.data, len(eos), spec.ctypes.data,
    )
    t1 = time.perf_counter()
    assert rc == 0, f"vocab_init failed: {rc}, err={lib.alien_last_error()}"
    print(f"vocab_init OK in {(t1 - t0)*1000:.2f} ms")

    # 1. Test S1_simple_json
    s1 = json.dumps({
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
    }).encode("utf-8")

    gsz = lib.alien_fsm_compile_json_schema(vmem.ctypes.data, s1, len(s1), 0, None, 0)
    assert gsz > 0, f"S1 size query failed: {gsz}, err={lib.alien_last_error()}"
    _gr, gmem = alloc_aligned(gsz)
    t0 = time.perf_counter()
    gused = lib.alien_fsm_compile_json_schema(vmem.ctypes.data, s1, len(s1), 0, gmem.ctypes.data, gsz)
    t1 = time.perf_counter()
    assert gused == gsz, f"S1 compile mismatch: {gused} vs {gsz}"
    print(f"S1_simple_json compiled ({gused} B) in {(t1 - t0)*1000:.2f} ms")

    msz = lib.alien_fsm_matcher_size_bytes(128)
    _mr, mmem = alloc_aligned(msz)
    rc = lib.alien_fsm_matcher_init(mmem.ctypes.data, msz, vmem.ctypes.data, gmem.ctypes.data, gsz, 128)
    assert rc == 0, f"matcher_init failed: {rc}"

    tok_to_id = {tb: i for i, tb in enumerate(tokens)}
    mask = np.zeros(W64, dtype=np.uint64)

    # Drive a full valid JSON object with split multi-byte UTF-8 emoji inside "name"!
    seq = [
        b'{"', b'name', b'": "', b'\xf0\x9f', b'\x98\x80"', b', "', b'age', b'": ', b'4', b'2',
        b', "', b'active', b'": ', b'true', b', "', b'role', b'": "', b'admin', b'"}',
    ]
    # Note: let's encode using available tokens
    def tokenize_greedy(raw: bytes):
        out = []
        i = 0
        while i < len(raw):
            best = None
            for L in range(min(16, len(raw) - i), 0, -1):
                sub = raw[i:i+L]
                if sub in tok_to_id and tok_to_id[sub] not in (eos_id, spec_id):
                    best = (L, tok_to_id[sub])
                    break
            assert best is not None
            out.append(best[1])
            i += best[0]
        return out

    sample_json = b'{"name": "\xf0\x9f\x98\x80\xe4\xb8\xad", "age": 42, "active": true, "role": "admin"}'
    tids = tokenize_greedy(sample_json) + [eos_id]
    print(f"Driving {len(tids)} tokens (including split UTF-8 emoji + CJK)...")
    for step, tid in enumerate(tids):
        rc = lib.alien_fsm_fill_bitmask(mmem.ctypes.data, mask.ctypes.data, W64)
        assert rc == 0, f"step {step} fill_bitmask rc={rc}"
        assert check_bit(mask, tid) == 1, f"step {step} legal token {tokens[tid]!r} masked out!"
        # Verify invalid UTF-8 tokens are ALWAYS masked out!
        for bad in (b'\xc0\xaf', b'\xed\xa0\x80', b'\xf4\x90\x80\x80'):
            assert check_bit(mask, tok_to_id[bad]) == 0, f"invalid UTF-8 {bad!r} allowed at step {step}!"
        assert check_bit(mask, spec_id) == 0, "special token allowed!"
        rc2 = lib.alien_fsm_accept_token(mmem.ctypes.data, tid)
        assert rc2 == 0, f"step {step} accept_token failed: {rc2}"

    assert lib.alien_fsm_is_terminated(mmem.ctypes.data) == 1
    assert lib.alien_fsm_fill_bitmask(mmem.ctypes.data, mask.ctypes.data, W64) == 1
    assert int(mask.sum()) == 0
    jsonschema.validate(json.loads(sample_json.decode("utf-8")), json.loads(s1.decode("utf-8")))
    print("S1_simple_json + UTF-8 split tokens + EOS termination: PASS!")

    # Test Rollback + Speculative Draft Tree!
    assert lib.alien_fsm_rollback(mmem.ctypes.data, 3) == 0
    assert lib.alien_fsm_is_terminated(mmem.ctypes.data) == 0
    # Build a 5-node draft tree from current state (before `"admin"}` + EOS)
    rem_toks = tids[-3:]  # last 3 tokens
    parent = np.array([-1, 0, 1, -1, 3], dtype=np.int32)
    draft = np.array([rem_toks[0], rem_toks[1], rem_toks[2], tok_to_id[b'false'], rem_toks[1]], dtype=np.int32)
    out_legal = np.full(5, 99, dtype=np.uint8)  # dirty buffer test!
    out_masks = np.zeros(5 * W64, dtype=np.uint64)
    rc = lib.alien_fsm_verify_draft_tree(
        mmem.ctypes.data, 5, parent.ctypes.data, draft.ctypes.data,
        1, out_legal.ctypes.data, out_masks.ctypes.data, 5 * W64,
    )
    assert rc == 0, f"verify_draft_tree failed: {rc}"
    assert list(out_legal) == [1, 1, 1, 0, 0], f"unexpected tree legal: {list(out_legal)}"
    assert lib.alien_fsm_is_terminated(mmem.ctypes.data) == 0  # restored!

    # Test atomic commit_tree_path failure (zero mutation!) then success!
    bad_path = np.array([rem_toks[0], tok_to_id[b'false']], dtype=np.int32)
    assert lib.alien_fsm_commit_tree_path(mmem.ctypes.data, bad_path.ctypes.data, 2) == -2
    good_path = np.array(rem_toks, dtype=np.int32)
    assert lib.alien_fsm_commit_tree_path(mmem.ctypes.data, good_path.ctypes.data, len(rem_toks)) == 0
    assert lib.alien_fsm_is_terminated(mmem.ctypes.data) == 1
    print("Rollback + Speculative Draft-Tree + Atomic Commit: PASS!")

    # 2. Test S3_recursive_json ($defs + $ref recursion!)
    s3 = json.dumps({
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
    }).encode("utf-8")
    gsz3 = lib.alien_fsm_compile_json_schema(vmem.ctypes.data, s3, len(s3), 0, None, 0)
    assert gsz3 > 0, f"S3 compile size failed: {gsz3}"
    _gr3, gmem3 = alloc_aligned(gsz3)
    assert lib.alien_fsm_compile_json_schema(vmem.ctypes.data, s3, len(s3), 0, gmem3.ctypes.data, gsz3) == gsz3
    assert lib.alien_fsm_matcher_init(mmem.ctypes.data, msz, vmem.ctypes.data, gmem3.ctypes.data, gsz3, 128) == 0
    tree_json = b'{"value": 1, "children": [{"value": 2, "children": [{"value": 3, "children": []}]}]}'
    for tid in tokenize_greedy(tree_json) + [eos_id]:
        assert lib.alien_fsm_fill_bitmask(mmem.ctypes.data, mask.ctypes.data, W64) == 0
        assert check_bit(mask, tid) == 1
        assert lib.alien_fsm_accept_token(mmem.ctypes.data, tid) == 0
    assert lib.alien_fsm_is_terminated(mmem.ctypes.data) == 1
    print("S3_recursive_json ($defs + $ref recursion): PASS!")

    # 3. Test S4_regex_structured
    re_pat = b"[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}"
    gsz4 = lib.alien_fsm_compile_regex(vmem.ctypes.data, re_pat, len(re_pat), 0, None, 0)
    assert gsz4 > 0, f"S4 regex failed: {gsz4}"
    _gr4, gmem4 = alloc_aligned(gsz4)
    assert lib.alien_fsm_compile_regex(vmem.ctypes.data, re_pat, len(re_pat), 0, gmem4.ctypes.data, gsz4) == gsz4
    assert lib.alien_fsm_matcher_init(mmem.ctypes.data, msz, vmem.ctypes.data, gmem4.ctypes.data, gsz4, 128) == 0
    uuid_s = b"12345678-1234-abcd-ef00-1234567890ab"
    for tid in tokenize_greedy(uuid_s) + [eos_id]:
        assert lib.alien_fsm_fill_bitmask(mmem.ctypes.data, mask.ctypes.data, W64) == 0
        assert check_bit(mask, tid) == 1
        assert lib.alien_fsm_accept_token(mmem.ctypes.data, tid) == 0
    assert lib.alien_fsm_is_terminated(mmem.ctypes.data) == 1
    print("S4_regex_structured (UUID full-match DFA): PASS!")

    # 4. Test S5_sql_cfg (EBNF Pushdown CFG!)
    sql_ebnf = b"""
root ::= "SELECT " cols " FROM " ident (" WHERE " cond)? (" LIMIT " num)?
cols ::= ident (", " ident)*
cond ::= ident " = " num
ident ::= [a-z][a-z0-9_]*
num ::= [0-9]+
"""
    gsz5 = lib.alien_fsm_compile_ebnf(vmem.ctypes.data, sql_ebnf, len(sql_ebnf), 0, None, 0)
    assert gsz5 > 0, f"S5 EBNF failed: {gsz5}"
    _gr5, gmem5 = alloc_aligned(gsz5)
    assert lib.alien_fsm_compile_ebnf(vmem.ctypes.data, sql_ebnf, len(sql_ebnf), 0, gmem5.ctypes.data, gsz5) == gsz5
    assert lib.alien_fsm_matcher_init(mmem.ctypes.data, msz, vmem.ctypes.data, gmem5.ctypes.data, gsz5, 128) == 0
    sql_q = b"SELECT id, status FROM users WHERE id = 123 LIMIT 99"
    for tid in tokenize_greedy(sql_q) + [eos_id]:
        assert lib.alien_fsm_fill_bitmask(mmem.ctypes.data, mask.ctypes.data, W64) == 0
        assert check_bit(mask, tid) == 1
        assert lib.alien_fsm_accept_token(mmem.ctypes.data, tid) == 0
    assert lib.alien_fsm_is_terminated(mmem.ctypes.data) == 1
    print("S5_sql_cfg (Pushdown EBNF SQL CFG): PASS!")

    # 5. Regression: sp == 512 (MAX_STACK_DEPTH) must not wrap to 0 via 511 mask
    msz512 = lib.alien_fsm_matcher_size_bytes(512)
    assert 0 < msz512 <= 16777215
    _mr512, mmem512 = alloc_aligned(msz512)

    # 5a. Deep nesting to sp == 512: EOS must be rejected (-2 ERR_ILLEGAL) and matcher not terminated
    g512a_ebnf = b'root ::= "(" root ")" | "a"\n'
    gsz512a = lib.alien_fsm_compile_ebnf(vmem.ctypes.data, g512a_ebnf, len(g512a_ebnf), 0, None, 0)
    assert gsz512a > 0
    _gr512a, gmem512a = alloc_aligned(gsz512a)
    assert lib.alien_fsm_compile_ebnf(vmem.ctypes.data, g512a_ebnf, len(g512a_ebnf), 0, gmem512a.ctypes.data, gsz512a) == gsz512a
    assert lib.alien_fsm_matcher_init(mmem512.ctypes.data, msz512, vmem.ctypes.data, gmem512a.ctypes.data, gsz512a, 512) == 0
    tok_lp = ord("(")
    tok_rp = ord(")")
    tok_lb = ord("[")
    tok_a = ord("a")
    tok_b = ord("b")
    for _ in range(511):
        assert lib.alien_fsm_accept_token(mmem512.ctypes.data, tok_lp) == 0
    assert lib.alien_fsm_accept_token(mmem512.ctypes.data, tok_a) == 0
    assert lib.alien_fsm_fill_bitmask(mmem512.ctypes.data, mask.ctypes.data, W64) == 0
    assert check_bit(mask, eos_id) == 0, "EOS bit must be 0 at sp==512"
    assert lib.alien_fsm_accept_token(mmem512.ctypes.data, eos_id) == -2, "EOS must return ERR_ILLEGAL at sp==512"
    assert lib.alien_fsm_is_terminated(mmem512.ctypes.data) == 0

    # 5b. sp == 512 rollback must preserve eof_ok (EOS bit stays 0 after pop + rollback)
    g512b_ebnf = b'root ::= "(" root ")" root? | "[" root | "a"\n'
    gsz512b = lib.alien_fsm_compile_ebnf(vmem.ctypes.data, g512b_ebnf, len(g512b_ebnf), 0, None, 0)
    assert gsz512b > 0
    _gr512b, gmem512b = alloc_aligned(gsz512b)
    assert lib.alien_fsm_compile_ebnf(vmem.ctypes.data, g512b_ebnf, len(g512b_ebnf), 0, gmem512b.ctypes.data, gsz512b) == gsz512b
    assert lib.alien_fsm_matcher_init(mmem512.ctypes.data, msz512, vmem.ctypes.data, gmem512b.ctypes.data, gsz512b, 512) == 0
    for _ in range(510):
        assert lib.alien_fsm_accept_token(mmem512.ctypes.data, tok_lb) == 0
    assert lib.alien_fsm_accept_token(mmem512.ctypes.data, tok_lp) == 0
    assert lib.alien_fsm_accept_token(mmem512.ctypes.data, tok_a) == 0
    mask_before = np.zeros(W64, dtype=np.uint64)
    assert lib.alien_fsm_fill_bitmask(mmem512.ctypes.data, mask_before.ctypes.data, W64) == 0
    assert check_bit(mask_before, eos_id) == 0
    assert lib.alien_fsm_accept_token(mmem512.ctypes.data, tok_rp) == 0
    assert lib.alien_fsm_accept_token(mmem512.ctypes.data, tok_lb) == 0
    assert lib.alien_fsm_rollback(mmem512.ctypes.data, 2) == 0
    mask_after = np.zeros(W64, dtype=np.uint64)
    assert lib.alien_fsm_fill_bitmask(mmem512.ctypes.data, mask_after.ctypes.data, W64) == 0
    assert np.array_equal(mask_before, mask_after), "rollback from sp==512 corrupted bitmask/eof_ok"
    assert check_bit(mask_after, eos_id) == 0
    print("sp == 512 EOS rejection & rollback eof_ok preservation: PASS!")

    # 6. Regression: oversized GrammarMem / VocabMem offsets fail closed (no 28-/29-bit truncation)
    assert lib.alien_fsm_vocab_size_bytes(V, 268435456) == -1
    bad_g = gmem512a.copy()
    _bg_raw, bad_g_al = alloc_aligned(len(bad_g))
    bad_g_al[:] = bad_g
    bad_g_i64 = bad_g_al.view(np.int64)
    # GH_TOTAL_BYTES = offset 16 (index 2) > 536870911
    orig_tot = int(bad_g_i64[2])
    bad_g_i64[2] = 536870912
    assert lib.alien_fsm_validate_grammar(vmem.ctypes.data, bad_g_al.ctypes.data, 600 * 1024 * 1024) == -6
    assert lib.alien_fsm_matcher_init(mmem512.ctypes.data, msz512, vmem.ctypes.data, bad_g_al.ctypes.data, 600 * 1024 * 1024, 128) == -6
    bad_g_i64[2] = orig_tot
    # GH_LEN_DENSE_POOL = offset 200 (index 25) > 268435455
    orig_dn = int(bad_g_i64[25])
    bad_g_i64[25] = 268435456
    assert lib.alien_fsm_validate_grammar(vmem.ctypes.data, bad_g_al.ctypes.data, 600 * 1024 * 1024) == -6
    bad_g_i64[25] = orig_dn
    # GH_LEN_SPARSE_POOL = offset 192 (index 24) > 16777215
    orig_sp = int(bad_g_i64[24])
    bad_g_i64[24] = 16777216
    assert lib.alien_fsm_validate_grammar(vmem.ctypes.data, bad_g_al.ctypes.data, 600 * 1024 * 1024) == -6
    bad_g_i64[24] = orig_sp
    # VH_TOTAL_BYTES = offset 16 (index 2) > 536870911
    _bv_raw, bad_v_al = alloc_aligned(len(vmem))
    bad_v_al[:] = vmem
    bad_v_i64 = bad_v_al.view(np.int64)
    bad_v_i64[2] = 536870912
    assert lib.alien_fsm_validate_grammar(bad_v_al.ctypes.data, gmem512a.ctypes.data, gsz512a) < 0
    assert lib.alien_fsm_matcher_init(mmem512.ctypes.data, msz512, bad_v_al.ctypes.data, gmem512a.ctypes.data, gsz512a, 128) < 0
    print("Oversized GrammarMem / VocabMem offset fail-closed checks: PASS!")

    # 7. Regression: O(1) eof_ok in deep-stack draft-tree DFS (sp=511 + 255 EOS children, both emit_masks=0 and 1)
    gdeep_ebnf = b'root ::= "a" root | "b"\n'
    gsz_d = lib.alien_fsm_compile_ebnf(vmem.ctypes.data, gdeep_ebnf, len(gdeep_ebnf), 0, None, 0)
    assert gsz_d > 0
    _gr_d, gmem_d = alloc_aligned(gsz_d)
    assert lib.alien_fsm_compile_ebnf(vmem.ctypes.data, gdeep_ebnf, len(gdeep_ebnf), 0, gmem_d.ctypes.data, gsz_d) == gsz_d
    assert lib.alien_fsm_matcher_init(mmem512.ctypes.data, msz512, vmem.ctypes.data, gmem_d.ctypes.data, gsz_d, 512) == 0
    for _ in range(511):
        assert lib.alien_fsm_accept_token(mmem512.ctypes.data, tok_a) == 0
    n_deep = 256
    par_d = np.zeros(n_deep, dtype=np.int32)
    par_d[0] = -1
    tok_d = np.full(n_deep, eos_id, dtype=np.int32)
    tok_d[0] = tok_b
    leg0 = np.zeros(n_deep, dtype=np.uint8)
    leg1 = np.zeros(n_deep, dtype=np.uint8)
    masks_d = np.zeros((n_deep, W64), dtype=np.uint64)
    assert lib.alien_fsm_verify_draft_tree(mmem512.ctypes.data, n_deep, par_d.ctypes.data, tok_d.ctypes.data, 0, leg0.ctypes.data, None, 0) == 0
    assert lib.alien_fsm_verify_draft_tree(mmem512.ctypes.data, n_deep, par_d.ctypes.data, tok_d.ctypes.data, 1, leg1.ctypes.data, masks_d.ctypes.data, n_deep * W64) == 0
    assert np.all(leg0 == 1) and np.all(leg1 == 1), "deep-stack EOS tree legality mismatch"
    assert check_bit(masks_d[0], eos_id) == 1, "node 0 ('b') must allow EOS"
    assert np.all(masks_d[1:] == 0), "EOS child nodes must emit all-zero bitmasks"
    # Verify matcher state & eof_ok are untouched after verify_draft_tree
    assert lib.alien_fsm_accept_token(mmem512.ctypes.data, tok_b) == 0
    assert lib.alien_fsm_accept_token(mmem512.ctypes.data, eos_id) == 0
    assert lib.alien_fsm_is_terminated(mmem512.ctypes.data) == 1
    print("Deep-stack O(1) eof_ok draft-tree DFS (sp=511, 255 EOS children, emit_masks=0/1): PASS!")
    print("ALL END-TO-END SMOKE TESTS PASSED 100%!")


if __name__ == "__main__":
    main()
