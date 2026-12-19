#!/usr/bin/env python3
"""
Empirical AUTO `ar_cutoff_bytes` calibration for AlienServe-Scale TP=2 (design v6 Section 4.2).

Measures steady-state per-step decode latency (us/step, 2-slot pipelined CUDA-graph decode with
device-side `token_prev_out` chaining, exactly like the production scheduler) for:
  FUSED  : P2PFused graph           (transport=AUTO, ar_cutoff_bytes = max_fused_rows * H * 2, B <= 64)
  MB2    : PeerDMA mb=2 graph       (transport=DMA,  enable_mb_overlap=1; mb=2 engages for even buckets >= 32)
  SINGLE : PeerDMA single-batch     (transport=DMA,  enable_mb_overlap=0)
(transport=DMA is the AUTO route with ar_cutoff_bytes=0; the C-ABI maps ar_cutoff_bytes=0 to the default.)

Every measured step asserts the expected AsTpInfo.last_step_schedule, and the first decode step of
every (mode, B) cell is checked for bit-exact inter-rank parity.

Python is restricted to the C-ABI ctypes boundary (same policy as gate_a_oracle.py).
"""
import argparse
import ctypes
import json
import os
import statistics
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gate_a_oracle as G  # noqa: E402

BUCKETS = [1, 2, 4, 8, 12, 16, 24, 32, 48, 64, 96, 128, 192, 256]


def build_decode_desc(lib, eng, slot, rows, prev_slot_valid):
    """rows: list of dicts with seq_slot, pos, tok, blk(list). Appends block deltas when needed."""
    desc = lib.as_engine_get_desc_buf(eng, slot).contents
    G.reset_desc(desc, slot, is_pure_decode=1)
    for r, row in enumerate(rows):
        need = row["pos"] // G.AS_BLOCK_SIZE + 1
        while len(row["blk"]) < need:
            G.desc_add_delta(desc, row["seq_slot"], len(row["blk"]), row["next_pb"]())
            row["blk"].append(1)
        G.desc_add_token(desc, row["tok"], row["pos"], row["seq_slot"], r if prev_slot_valid else -1)
        G.desc_add_decode(desc, row["seq_slot"], row["pos"] + 1)
        G.desc_add_logits(desc, r, temp=0.0, top_p=1.0, top_k=0, seed=1, abs_pos=row["pos"])


def measure_cell(lib, eng, B, prompt_ids, expect_sched, warmup, steps):
    """Prefill B sequences, then run `warmup + steps` pipelined decode steps; returns per-step us."""
    pb_counter = [0]

    def next_pb():
        v = pb_counter[0]
        pb_counter[0] += 1
        return v

    L = len(prompt_ids)
    rows = []
    # Chunked prefill (<= AS_MAX_TOKENS tokens per step)
    per_step = max(1, G.AS_MAX_TOKENS // L)
    first_toks = []
    for c0 in range(0, B, per_step):
        chunk = list(range(c0, min(B, c0 + per_step)))
        desc = lib.as_engine_get_desc_buf(eng, 0).contents
        G.reset_desc(desc, 0, is_pure_decode=0)
        off = 0
        for ss in chunk:
            blk = []
            for lb in range((L + G.AS_BLOCK_SIZE - 1) // G.AS_BLOCK_SIZE):
                G.desc_add_delta(desc, ss, lb, next_pb())
                blk.append(1)
            for i, t in enumerate(prompt_ids):
                G.desc_add_token(desc, int(t), i, ss, -1)
            G.desc_add_prefill(desc, ss, off, L, L)
            G.desc_add_logits(desc, off + L - 1, abs_pos=L - 1)
            off += L
            rows.append({"seq_slot": ss, "pos": L, "tok": 0, "blk": blk, "next_pb": next_pb})
        assert lib.as_engine_launch_step(eng, 0) == 0
        assert lib.as_engine_wait_step(eng, 0) == 0
        res = lib.as_engine_get_result_buf(eng, 0).contents
        first_toks += [int(res.sampled_tokens[i]) for i in range(res.num_outputs)]
    for r, t in zip(rows, first_toks):
        r["tok"] = t

    # Parity-checked first decode step (synchronous)
    build_decode_desc(lib, eng, 1, rows, prev_slot_valid=False)
    assert lib.as_engine_launch_step(eng, 1) == 0
    assert lib.as_engine_wait_step(eng, 1) == 0
    G.verify_tp_parity(lib, eng, B, B, label=f"calib_B{B}")
    info = G.get_tp_info(lib, eng)
    assert info.last_step_schedule == expect_sched, f"B={B}: sched {info.last_step_schedule} != {expect_sched}"
    for r in rows:
        r["pos"] += 1

    # Pipelined steady state: slot s+1 chains tokens from slot s on-device via token_prev_out
    if steps < 1:
        raise ValueError(f"steps must be >= 1, got {steps}")
    eff_warmup = max(1, warmup)
    total = eff_warmup + steps
    times = []
    slot = 0
    prev_valid = True  # slot 1 just completed with B outputs
    t_prev = None
    for k in range(total):
        build_decode_desc(lib, eng, slot, rows, prev_slot_valid=prev_valid)
        rc = lib.as_engine_launch_step(eng, slot)
        assert rc == 0, f"launch rc={rc}"
        assert lib.as_engine_wait_step(eng, slot ^ 1) == 0
        now = time.perf_counter()
        if k >= eff_warmup and t_prev is not None:
            times.append((now - t_prev) * 1e6)
        t_prev = now
        for r in rows:
            r["pos"] += 1
        slot ^= 1
    assert len(times) == steps, f"Expected {steps} step intervals, recorded {len(times)}"
    assert lib.as_engine_wait_step(eng, slot ^ 1) == 0
    info = G.get_tp_info(lib, eng)
    assert info.last_step_schedule == expect_sched, f"B={B}: steady sched {info.last_step_schedule} != {expect_sched}"
    for r in rows:
        assert lib.as_engine_clear_seq_slot(eng, r["seq_slot"]) == 0
    return times


def expected_sched(mode, B, max_fused_rows):
    if mode == "FUSED":
        return G.AS_TP_SCHED_FUSED if B <= max_fused_rows else None
    if mode == "MB2":
        return G.AS_TP_SCHED_DMA_MB2 if (B >= 32 and B % 2 == 0) else G.AS_TP_SCHED_DMA_SINGLE
    return G.AS_TP_SCHED_DMA_SINGLE


def run_mode(lib, mdir, mode, buckets, prompt_ids, warmup, steps, dev_ids, max_kv_blocks):
    H = json.load(open(os.path.join(mdir, "config.json")))["hidden_size"]
    if mode == "FUSED":
        cfg = G.make_tp_config(tp_size=2, transport_mode=G.AS_TP_TRANSPORT_AUTO, enable_mb_overlap=0,
                               device_ids=dev_ids, ar_cutoff_bytes=G.AS_TP_MAX_FUSED_ROWS * H * 2)
    elif mode == "MB2":
        cfg = G.make_tp_config(tp_size=2, transport_mode=G.AS_TP_TRANSPORT_DMA, enable_mb_overlap=1, device_ids=dev_ids)
    else:
        cfg = G.make_tp_config(tp_size=2, transport_mode=G.AS_TP_TRANSPORT_DMA, enable_mb_overlap=0, device_ids=dev_ids)
    minfo = G.AsModelInfo()
    tpinfo = G.make_tp_info()
    eng = lib.as_engine_create_ex(mdir.encode(), 0.90, max_kv_blocks, 1, ctypes.byref(cfg), ctypes.byref(minfo), ctypes.byref(tpinfo))
    assert eng, f"create_ex failed for mode={mode}"
    out = {}
    try:
        st = G.get_selftest_info(lib, eng)
        mfr = st["max_fused_rows"]
        if mode == "FUSED":
            assert tpinfo.ar_cutoff_bytes == mfr * H * 2, (tpinfo.ar_cutoff_bytes, mfr, H)
        for B in buckets:
            es = expected_sched(mode, B, mfr)
            if es is None:
                continue
            times = measure_cell(lib, eng, B, prompt_ids, es, warmup, steps)
            med = statistics.median(times)
            out[B] = {"us_med": round(med, 1), "us_p10": round(sorted(times)[len(times) // 10], 1),
                      "us_p90": round(sorted(times)[(len(times) * 9) // 10], 1), "sched": es, "n": len(times)}
            print(f"  {mode:6s} B={B:3d} sched={es} median={med:8.1f} us/step", flush=True)
    finally:
        lib.as_engine_destroy(eng)
    return out, {"max_fused_rows": mfr, "H": H, "kv_blocks": minfo.num_kv_blocks}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--models-dir", default=G.DEFAULT_MODELS_DIR)
    ap.add_argument("--so", default=G.DEFAULT_SO)
    ap.add_argument("--models", default="Qwen3-32B,Qwen3-32B-AWQ")
    ap.add_argument("--modes", default="FUSED,MB2,SINGLE")
    ap.add_argument("--buckets", default=",".join(str(b) for b in BUCKETS))
    ap.add_argument("--prompt-len", type=int, default=128)
    ap.add_argument("--warmup", type=int, default=10)
    ap.add_argument("--steps", type=int, default=60)
    ap.add_argument("--repeats", type=int, default=2, help="mode-order ABC..CBA repeats")
    ap.add_argument("--tp-devices", default="")
    ap.add_argument("--max-kv-blocks", type=int, default=6144)
    ap.add_argument("--out", required=True)
    args = ap.parse_args()
    if args.steps < 1:
        ap.error("--steps must be >= 1")
    if args.warmup < 0:
        ap.error("--warmup must be >= 0")

    lib = G.load_cuda_lib(args.so)
    dev_ids = G.parse_device_ids(args.tp_devices)
    buckets = [int(b) for b in args.buckets.split(",")]
    modes = args.modes.split(",")
    report = {"timestamp_utc": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
              "so_sha256": G.sha256_file(args.so), "prompt_len": args.prompt_len,
              "warmup": args.warmup, "steps": args.steps, "models": {}}
    for mname in args.models.split(","):
        mdir = os.path.join(args.models_dir, mname)
        # Deterministic synthetic prompt of exactly prompt_len token ids (common English token range)
        prompt_ids = [(1000 + 37 * i) % 30000 + 100 for i in range(args.prompt_len)]
        runs = {m: [] for m in modes}
        meta = None
        for rep in range(args.repeats):
            order = modes if rep % 2 == 0 else list(reversed(modes))
            for mode in order:
                print(f"[{mname}] repeat={rep} mode={mode}", flush=True)
                res, meta = run_mode(lib, mdir, mode, buckets, prompt_ids, args.warmup, args.steps, dev_ids, args.max_kv_blocks)
                runs[mode].append(res)
        merged = {}
        for mode in modes:
            merged[mode] = {}
            for B in buckets:
                vals = [r[B]["us_med"] for r in runs[mode] if B in r]
                if vals:
                    merged[mode][B] = {"us_med": round(statistics.median(vals), 1), "runs": vals,
                                       "sched": runs[mode][0][B]["sched"]}
        # Crossover: smallest B where best PeerDMA (mb2 or single) beats FUSED
        cross = None
        table = []
        for B in buckets:
            f = merged.get("FUSED", {}).get(B, {}).get("us_med")
            m2 = merged.get("MB2", {}).get(B, {}).get("us_med")
            sg = merged.get("SINGLE", {}).get(B, {}).get("us_med")
            dma_best = min(v for v in (m2, sg) if v is not None) if (m2 or sg) else None
            winner = None
            cands = {k: v for k, v in (("FUSED", f), ("MB2", m2), ("SINGLE", sg)) if v is not None}
            if cands:
                winner = min(cands, key=cands.get)
            table.append({"B": B, "FUSED": f, "MB2": m2, "SINGLE": sg, "winner": winner})
            if cross is None and f is not None and dma_best is not None and dma_best < f:
                cross = B
        report["models"][mname] = {"meta": meta, "merged": merged, "table": table, "first_B_dma_beats_fused": cross}
        with open(args.out, "w") as fo:
            json.dump(report, fo, indent=2)
    print(json.dumps({m: v["table"] for m, v in report["models"].items()}, indent=1))


if __name__ == "__main__":
    main()
