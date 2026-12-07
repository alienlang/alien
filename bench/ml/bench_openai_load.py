#!/usr/bin/env python3
"""Concurrent HTTP/1.1 + SSE load benchmark client for OpenAI-compatible servers.

Drives a live HTTP/SSE server on 127.0.0.1:<port> using pure-stdlib asyncio sockets:
  workload-a  Interactive streaming concurrency sweep (C = 1,4,8,16,32,64; ~256-tok prompt -> 128-tok stream)
  workload-b  Shared 2K system-prompt radix prefix cache test under C = 32 concurrent clients
  workload-c  Mixed structured JSON-schema + free-form concurrent stream (C = 16: 8 structured + 8 free-form)
  workload-d  Mid-stream client-kill chaos test (10 abrupt TCP RST/close mid-SSE -> verify 0 leaks via /metrics)
  sample      Captures one live SSE transcript and GET /metrics exposition snapshot
"""
import argparse
import asyncio
import json
import math
import socket
import struct
import sys
import time


def pct(xs, q):
    if not xs:
        return 0.0
    ys = sorted(xs)
    idx = min(len(ys) - 1, max(0, int(math.ceil((q / 100.0) * len(ys))) - 1))
    return ys[idx]


async def http_get(host, port, path, timeout=30.0):
    reader, writer = await asyncio.wait_for(asyncio.open_connection(host, port), timeout=timeout)
    req = (
        f"GET {path} HTTP/1.1\r\n"
        f"Host: {host}:{port}\r\n"
        f"Connection: close\r\n\r\n"
    ).encode("utf-8")
    writer.write(req)
    await writer.drain()
    raw = await asyncio.wait_for(reader.read(-1), timeout=timeout)
    writer.close()
    try:
        await writer.wait_closed()
    except Exception:
        pass
    sep = raw.find(b"\r\n\r\n")
    if sep < 0:
        return 0, "", ""
    head = raw[:sep].decode("utf-8", errors="replace")
    body = raw[sep + 4 :].decode("utf-8", errors="replace")
    status = int(head.split(" ", 2)[1]) if " " in head else 0
    return status, head, body


async def read_chunked_sse_events(reader, timeout=180.0):
    """Yields (timestamp_ns, event_line_str) for each SSE data line over chunked HTTP/1.1."""
    buf = b""
    while True:
        size_line = await asyncio.wait_for(reader.readline(), timeout=timeout)
        if not size_line:
            break
        size_str = size_line.strip().split(b";", 1)[0]
        if not size_str:
            continue
        sz = int(size_str, 16)
        if sz == 0:
            await asyncio.wait_for(reader.readline(), timeout=timeout)
            break
        chunk = await asyncio.wait_for(reader.readexactly(sz), timeout=timeout)
        await asyncio.wait_for(reader.readexactly(2), timeout=timeout)  # trailing CRLF
        now = time.perf_counter_ns()
        buf += chunk
        while b"\n\n" in buf:
            frame, buf = buf.split(b"\n\n", 1)
            for ln in frame.split(b"\n"):
                if ln.startswith(b"data: "):
                    yield now, ln[6:].decode("utf-8")


async def stream_chat_request(host, port, payload, timeout=180.0, record_raw=False):
    body_bytes = json.dumps(payload, separators=(",", ":")).encode("utf-8")
    req_bytes = (
        f"POST /v1/chat/completions HTTP/1.1\r\n"
        f"Host: {host}:{port}\r\n"
        f"Content-Type: application/json\r\n"
        f"Content-Length: {len(body_bytes)}\r\n"
        f"Connection: close\r\n\r\n"
    ).encode("utf-8") + body_bytes

    t_start = time.perf_counter_ns()
    reader, writer = await asyncio.wait_for(asyncio.open_connection(host, port), timeout=30.0)
    writer.write(req_bytes)
    await writer.drain()

    status_line = await asyncio.wait_for(reader.readline(), timeout=timeout)
    status = int(status_line.decode("utf-8", errors="replace").split(" ", 2)[1])
    headers = {}
    while True:
        hline = await asyncio.wait_for(reader.readline(), timeout=timeout)
        if hline in (b"\r\n", b"\n", b""):
            break
        k, _, v = hline.decode("utf-8", errors="replace").partition(":")
        headers[k.strip().lower()] = v.strip()

    if status != 200:
        err_body = await asyncio.wait_for(reader.read(-1), timeout=30.0)
        writer.close()
        return {"ok": False, "status": status, "error": err_body.decode("utf-8", errors="replace")}

    t_first = None
    t_prev = None
    itls_ms = []
    chunks_text = []
    raw_events = []
    usage = None
    saw_done = False

    if "chunked" in headers.get("transfer-encoding", "").lower():
        async for ts, ev in read_chunked_sse_events(reader, timeout=timeout):
            if record_raw and len(raw_events) < 25:
                raw_events.append(ev)
            if ev == "[DONE]":
                saw_done = True
                break
            obj = json.loads(ev)
            if "usage" in obj and obj["usage"]:
                usage = obj["usage"]
            choices = obj.get("choices", [])
            if choices:
                delta = choices[0].get("delta", {})
                content = delta.get("content", "")
                if content:
                    if t_first is None:
                        t_first = ts
                    else:
                        itls_ms.append((ts - t_prev) / 1e6)
                    t_prev = ts
                    chunks_text.append(content)
    else:
        raw = await asyncio.wait_for(reader.read(-1), timeout=timeout)
        ts = time.perf_counter_ns()
        t_first = ts
        obj = json.loads(raw.decode("utf-8"))
        usage = obj.get("usage")
        chunks_text.append(obj["choices"][0]["message"]["content"])
        saw_done = True

    t_end = time.perf_counter_ns()
    writer.close()
    try:
        await writer.wait_closed()
    except Exception:
        pass

    ttft_ms = ((t_first - t_start) / 1e6) if t_first is not None else ((t_end - t_start) / 1e6)
    ptoks = int(usage.get("prompt_tokens", 0)) if usage else 0
    ctoks = int(usage.get("completion_tokens", len(chunks_text))) if usage else len(chunks_text)
    cached = int(usage.get("cached_tokens", 0)) if usage else 0
    return {
        "ok": saw_done,
        "status": status,
        "ttft_ms": ttft_ms,
        "itls_ms": itls_ms,
        "e2e_ms": (t_end - t_start) / 1e6,
        "prompt_tokens": ptoks,
        "completion_tokens": ctoks,
        "cached_tokens": cached,
        "text": "".join(chunks_text),
        "raw_events": raw_events,
    }


def make_unique_256tok_prompt(req_idx):
    base = (
        "You are writing a graduate-level systems engineering textbook chapter. "
        "A distributed ML inference cluster must serve thousands of concurrent streaming users under strict tail-latency SLOs. "
        "The system combines a non-blocking HTTP/1.1 Server-Sent Events frontend, a byte-level BPE tokenizer, "
        "a continuous batching scheduler with chunked prefill and decode-first priority, a refcounted radix-tree KV prefix cache "
        "aligned to 16-token pages, quantized W4A16 GEMM tensor-core kernels, CUDA Graph replay per token bucket, "
        "and on-GPU finite-state-machine constrained JSON decoding. "
        "Provide a comprehensive, numbered 6-part technical exposition explaining: "
        "(1) event-loop backpressure and SIGPIPE-safe disconnect cleanup, "
        "(2) decode-first scheduling protecting inter-token latency during large prefills, "
        "(3) radix tree reference counting and LRU leaf eviction, "
        "(4) CUDA Graph capture constraints and bucket padding trade-offs, "
        "(5) W4A16 memory-bandwidth roofline gains during decode versus tiled prefill, "
        "(6) zero-sync GPU logit bitmasking for structured JSON output. "
        "Write in full paragraphs with concrete engineering details."
    )
    return f"[Case Study #{req_idx + 1000}] Focus on angle #{req_idx}. {base}"


def make_shared_2k_system_prompt():
    base = (
        "You are an expert systems performance architect reviewing production ML serving infrastructure. "
        "Follow these engineering principles strictly across every answer: "
        "1) Ground every claim in hardware roofline bounds (memory bandwidth in GB/s, tensor core TFLOP/s, arithmetic intensity). "
        "2) Distinguish time-to-first-token (TTFT, compute-bound prefill) from inter-token latency (ITL/TPOT, memory-bandwidth-bound decode). "
        "3) Account for paged KV cache fragmentation, block alignment to 16-token pages, radix prefix tree reference counts, and LRU eviction. "
        "4) Evaluate continuous batching scheduler fairness, decode-first priority, chunked prefill token budgets, and preemption recovery. "
        "5) Verify CUDA Graph capture boundaries, zero host synchronization on the hot decode loop, and batch-invariant numerical reproducibility. "
        "6) Enforce strict HTTP/1.1 framing validation, bounded Content-Length limits, SIGPIPE-safe disconnect handling, and UTF-8 streaming integrity. "
    )
    return "\n".join(f"[Policy Section {i:02d}] {base}" for i in range(12))


STRUCTURED_SCHEMA = {
    "type": "object",
    "required": ["service", "severity", "latency_ms", "healthy", "owner"],
    "properties": {
        "service": {"enum": ["gateway", "scheduler", "kv_cache", "tokenizer"]},
        "severity": {"enum": ["low", "medium", "high", "critical"]},
        "latency_ms": {"type": "integer", "minimum": 1},
        "healthy": {"type": "boolean"},
        "owner": {"type": "string", "minLength": 2, "maxLength": 16},
    },
}


def validate_structured_json(text):
    try:
        obj = json.loads(text)
    except Exception:
        return False
    if not isinstance(obj, dict):
        return False
    if set(obj.keys()) != {"service", "severity", "latency_ms", "healthy", "owner"}:
        return False
    if obj["service"] not in ("gateway", "scheduler", "kv_cache", "tokenizer"):
        return False
    if obj["severity"] not in ("low", "medium", "high", "critical"):
        return False
    if not isinstance(obj["latency_ms"], int) or isinstance(obj["latency_ms"], bool) or obj["latency_ms"] < 1:
        return False
    if not isinstance(obj["healthy"], bool):
        return False
    if not isinstance(obj["owner"], str) or not (2 <= len(obj["owner"]) <= 16):
        return False
    return True


async def run_workload_a(host, port, model, concurrencies, max_tokens):
    # Warmup 1 short request
    await stream_chat_request(
        host, port,
        {"model": model, "messages": [{"role": "user", "content": "Warmup ping."}],
         "max_tokens": 8, "temperature": 0.0, "stream": True},
    )
    results = []
    for c in concurrencies:
        payloads = [
            {
                "model": model,
                "messages": [{"role": "user", "content": make_unique_256tok_prompt(c * 1000 + i)}],
                "max_tokens": max_tokens,
                "temperature": 0.0,
                "seed": i,
                "stream": True,
                "ignore_eos": True,
            }
            for i in range(c)
        ]
        t0 = time.perf_counter_ns()
        res = await asyncio.gather(*(stream_chat_request(host, port, p) for p in payloads))
        wall_s = (time.perf_counter_ns() - t0) / 1e9
        ok_res = [r for r in res if r.get("ok")]
        ttfts = [r["ttft_ms"] for r in ok_res]
        itls = [x for r in ok_res for x in r["itls_ms"]]
        tot_out = sum(r["completion_tokens"] for r in ok_res)
        tot_in = sum(r["prompt_tokens"] for r in ok_res)
        row = {
            "concurrency": c,
            "ok": len(ok_res),
            "total": c,
            "wall_s": round(wall_s, 4),
            "avg_prompt_tokens": round(tot_in / max(1, len(ok_res)), 1),
            "avg_completion_tokens": round(tot_out / max(1, len(ok_res)), 1),
            "ttft_p50_ms": round(pct(ttfts, 50), 2),
            "ttft_p95_ms": round(pct(ttfts, 95), 2),
            "ttft_p99_ms": round(pct(ttfts, 99), 2),
            "itl_p50_ms": round(pct(itls, 50), 2),
            "itl_p95_ms": round(pct(itls, 95), 2),
            "itl_p99_ms": round(pct(itls, 99), 2),
            "output_tok_s": round(tot_out / max(1e-6, wall_s), 1),
            "total_tok_s": round((tot_in + tot_out) / max(1e-6, wall_s), 1),
        }
        results.append(row)
        print(
            f"  [Workload A] C={c:2d} ok={row['ok']}/{c} wall={row['wall_s']:.2f}s "
            f"TTFT p50/p95/p99={row['ttft_p50_ms']:.1f}/{row['ttft_p95_ms']:.1f}/{row['ttft_p99_ms']:.1f} ms "
            f"ITL p50/p95/p99={row['itl_p50_ms']:.2f}/{row['itl_p95_ms']:.2f}/{row['itl_p99_ms']:.2f} ms "
            f"out={row['output_tok_s']:.1f} tok/s total={row['total_tok_s']:.1f} tok/s",
            flush=True,
        )
    return results


async def run_workload_b(host, port, model, concurrency, max_tokens, warm_prime):
    sys_prompt = make_shared_2k_system_prompt()
    if warm_prime:
        await stream_chat_request(
            host, port,
            {
                "model": model,
                "messages": [
                    {"role": "system", "content": sys_prompt},
                    {"role": "user", "content": "Prime the shared prefix cache with a brief acknowledgment."},
                ],
                "max_tokens": 4,
                "temperature": 0.0,
                "stream": True,
            },
        )
    payloads = [
        {
            "model": model,
            "messages": [
                {"role": "system", "content": sys_prompt},
                {"role": "user", "content": f"Question #{i}: Explain bottleneck #{i % 6} in two sentences."},
            ],
            "max_tokens": max_tokens,
            "temperature": 0.0,
            "seed": i,
            "stream": True,
        }
        for i in range(concurrency)
    ]
    t0 = time.perf_counter_ns()
    res = await asyncio.gather(*(stream_chat_request(host, port, p) for p in payloads))
    wall_s = (time.perf_counter_ns() - t0) / 1e9
    ok_res = [r for r in res if r.get("ok")]
    ttfts = [r["ttft_ms"] for r in ok_res]
    itls = [x for r in ok_res for x in r["itls_ms"]]
    tot_in = sum(r["prompt_tokens"] for r in ok_res)
    tot_cached = sum(r["cached_tokens"] for r in ok_res)
    tot_out = sum(r["completion_tokens"] for r in ok_res)
    hit_rate = (100.0 * tot_cached / max(1, tot_in))
    out = {
        "mode": "warm" if warm_prime else "cold",
        "concurrency": concurrency,
        "ok": len(ok_res),
        "wall_s": round(wall_s, 4),
        "avg_prompt_tokens": round(tot_in / max(1, len(ok_res)), 1),
        "avg_cached_tokens": round(tot_cached / max(1, len(ok_res)), 1),
        "prefix_cache_hit_pct": round(hit_rate, 2),
        "ttft_p50_ms": round(pct(ttfts, 50), 2),
        "ttft_p95_ms": round(pct(ttfts, 95), 2),
        "ttft_p99_ms": round(pct(ttfts, 99), 2),
        "itl_p50_ms": round(pct(itls, 50), 2),
        "output_tok_s": round(tot_out / max(1e-6, wall_s), 1),
    }
    print(
        f"  [Workload B {out['mode']}] C={concurrency} prompt={out['avg_prompt_tokens']} "
        f"cached={out['avg_cached_tokens']} ({out['prefix_cache_hit_pct']:.1f}%) "
        f"TTFT p50/p99={out['ttft_p50_ms']:.1f}/{out['ttft_p99_ms']:.1f} ms "
        f"ITL p50={out['itl_p50_ms']:.2f} ms",
        flush=True,
    )
    return out


async def run_workload_c(host, port, model, concurrency=16, max_tokens=96):
    # Pre-compile schema once so steady-state mixed batching measures pure GPU decode impact
    await stream_chat_request(
        host, port,
        {
            "model": model,
            "messages": [{"role": "user", "content": "Emit a health status JSON object for gateway."}],
            "max_tokens": 64,
            "temperature": 0.7,
            "top_p": 0.95,
            "seed": 1,
            "stream": True,
            "response_format": {"type": "json_schema", "json_schema": {"name": "svc_status", "schema": STRUCTURED_SCHEMA}},
        },
    )

    # 1. All free-form baseline at C=16
    ff_only_payloads = [
        {
            "model": model,
            "messages": [{"role": "user", "content": f"Baseline C={concurrency} peer #{i}: summarize paged KV attention briefly."}],
            "max_tokens": max_tokens,
            "temperature": 0.7,
            "top_p": 0.95,
            "seed": 100 + i,
            "stream": True,
        }
        for i in range(concurrency)
    ]
    base_res = await asyncio.gather(*(stream_chat_request(host, port, p) for p in ff_only_payloads))
    base_itls = [x for r in base_res if r.get("ok") for x in r["itls_ms"]]

    # 2. Mixed batch: half strict JSON schema, half free-form
    half = concurrency // 2
    mixed_payloads = []
    for i in range(half):
        mixed_payloads.append(
            {
                "model": model,
                "messages": [{"role": "user", "content": f"Incident #{i}: output JSON status for the scheduler service."}],
                "max_tokens": max_tokens,
                "temperature": 0.7,
                "top_p": 0.95,
                "seed": 200 + i,
                "stream": True,
                "response_format": {"type": "json_schema", "json_schema": {"name": "svc_status", "schema": STRUCTURED_SCHEMA}},
            }
        )
    for i in range(concurrency - half):
        mixed_payloads.append(
            {
                "model": model,
                "messages": [{"role": "user", "content": f"Mixed batch free-form peer #{i}: explain continuous batching briefly."}],
                "max_tokens": max_tokens,
                "temperature": 0.7,
                "top_p": 0.95,
                "seed": 300 + i,
                "stream": True,
            }
        )

    mixed_res = await asyncio.gather(*(stream_chat_request(host, port, p) for p in mixed_payloads))
    struct_res = mixed_res[:half]
    ff_res = mixed_res[half:]
    valid_cnt = sum(1 for r in struct_res if r.get("ok") and validate_structured_json(r["text"]))
    ff_itls = [x for r in ff_res if r.get("ok") for x in r["itls_ms"]]
    st_itls = [x for r in struct_res if r.get("ok") for x in r["itls_ms"]]
    base_p50 = pct(base_itls, 50)
    ff_p50 = pct(ff_itls, 50)
    impact_pct = ((ff_p50 - base_p50) / max(1e-6, base_p50)) * 100.0
    out = {
        "concurrency": concurrency,
        "structured_count": half,
        "structured_valid_json": valid_cnt,
        "structured_valid_pct": round(100.0 * valid_cnt / max(1, half), 2),
        "baseline_freeform_itl_p50_ms": round(base_p50, 2),
        "mixed_freeform_itl_p50_ms": round(ff_p50, 2),
        "mixed_structured_itl_p50_ms": round(pct(st_itls, 50), 2),
        "freeform_latency_impact_pct": round(impact_pct, 2),
        "sample_structured_outputs": [r.get("text", r.get("error", "")) for r in struct_res[:3]],
    }
    print(
        f"  [Workload C] C={concurrency} structured_valid={valid_cnt}/{half} ({out['structured_valid_pct']:.1f}%) "
        f"freeform ITL p50: {base_p50:.2f} ms -> {ff_p50:.2f} ms ({impact_pct:+.2f}%)",
        flush=True,
    )
    return out


async def abort_one_midstream(host, port, model, idx):
    payload = {
        "model": model,
        "messages": [{"role": "user", "content": f"Chaos client #{idx}: write a long essay on compilers and GPUs."}],
        "max_tokens": 128,
        "temperature": 0.0,
        "stream": True,
    }
    body_bytes = json.dumps(payload).encode("utf-8")
    req_bytes = (
        f"POST /v1/chat/completions HTTP/1.1\r\n"
        f"Host: {host}:{port}\r\n"
        f"Content-Type: application/json\r\n"
        f"Content-Length: {len(body_bytes)}\r\n"
        f"Connection: close\r\n\r\n"
    ).encode("utf-8") + body_bytes
    reader, writer = await asyncio.open_connection(host, port)
    writer.write(req_bytes)
    await writer.drain()
    # Read HTTP headers + first ~400 bytes of SSE chunks, then abruptly send TCP RST!
    await asyncio.wait_for(reader.read(512), timeout=30.0)
    sock = writer.get_extra_info("socket")
    if sock is not None:
        try:
            sock.setsockopt(socket.SOL_SOCKET, socket.SO_LINGER, struct.pack("ii", 1, 0))
        except Exception:
            pass
    writer.transport.abort()
    return True


def parse_prom_metric(text, name):
    for ln in text.splitlines():
        if ln.startswith(name + " "):
            try:
                return float(ln.split(" ", 1)[1].strip())
            except Exception:
                return -1.0
    return -1.0


async def run_workload_d(host, port, model, kill_count=10):
    _, _, m_before = await http_get(host, port, "/metrics")
    ab_before = parse_prom_metric(m_before, "alien_requests_aborted_total")
    await asyncio.gather(*(abort_one_midstream(host, port, model, i) for i in range(kill_count)))
    await asyncio.sleep(1.0)
    st_h, _, body_h = await http_get(host, port, "/health")
    st_m, _, m_after = await http_get(host, port, "/metrics")
    # Also verify a normal completion succeeds immediately after chaos
    sanity = await stream_chat_request(
        host, port,
        {"model": model, "messages": [{"role": "user", "content": "Say OK."}],
         "max_tokens": 8, "temperature": 0.0, "stream": True},
    )
    await asyncio.sleep(0.2)
    _, _, m_final = await http_get(host, port, "/metrics")
    active = parse_prom_metric(m_final, "alien_active_requests")
    waiting = parse_prom_metric(m_final, "alien_waiting_requests")
    ab_after = parse_prom_metric(m_final, "alien_requests_aborted_total")
    out = {
        "killed_clients": kill_count,
        "health_status": st_h,
        "metrics_status": st_m,
        "post_chaos_completion_ok": bool(sanity.get("ok")),
        "active_requests_after": int(active),
        "waiting_requests_after": int(waiting),
        "aborted_delta": int(ab_after - ab_before) if ab_before >= 0 and ab_after >= 0 else -1,
        "health_body": body_h,
    }
    print(
        f"  [Workload D] killed={kill_count} health={st_h} sanity_ok={out['post_chaos_completion_ok']} "
        f"active_after={out['active_requests_after']} waiting_after={out['waiting_requests_after']} "
        f"aborted_delta={out['aborted_delta']}",
        flush=True,
    )
    return out


async def run_sample(host, port, model):
    r = await stream_chat_request(
        host, port,
        {
            "model": model,
            "messages": [{"role": "user", "content": "In one concise sentence, what is continuous batching in LLM serving?"}],
            "max_tokens": 48,
            "temperature": 0.0,
            "stream": True,
        },
        record_raw=True,
    )
    _, _, metrics_txt = await http_get(host, port, "/metrics")
    _, _, models_txt = await http_get(host, port, "/v1/models")
    return {"sample_response": r, "metrics_text": metrics_txt, "models_text": models_txt}


async def main_async(args):
    out = {"host": args.host, "port": args.port, "model": args.model}
    if args.mode in ("all", "workload-a"):
        cs = [int(x) for x in args.concurrencies.split(",") if x.strip()]
        out["workload_a"] = await run_workload_a(args.host, args.port, args.model, cs, args.max_tokens)
    if args.mode in ("all", "workload-b-warm"):
        out["workload_b_warm"] = await run_workload_b(args.host, args.port, args.model, args.b_concurrency, args.b_max_tokens, True)
    if args.mode == "workload-b-cold":
        out["workload_b_cold"] = await run_workload_b(args.host, args.port, args.model, args.b_concurrency, args.b_max_tokens, False)
    if args.mode in ("all", "workload-c"):
        out["workload_c"] = await run_workload_c(args.host, args.port, args.model, 16, 96)
    if args.mode in ("all", "workload-d"):
        out["workload_d"] = await run_workload_d(args.host, args.port, args.model, 10)
    if args.mode in ("all", "sample"):
        out["sample"] = await run_sample(args.host, args.port, args.model)

    if args.out_json:
        with open(args.out_json, "w", encoding="utf-8") as f:
            json.dump(out, f, indent=2)
    print("BENCH_LOAD_DONE", flush=True)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--host", default="127.0.0.1")
    ap.add_argument("--port", type=int, required=True)
    ap.add_argument("--model", default="Llama-3.1-8B-Instruct")
    ap.add_argument("--mode", default="all",
                    choices=["all", "workload-a", "workload-b-warm", "workload-b-cold", "workload-c", "workload-d", "sample"])
    ap.add_argument("--concurrencies", default="1,4,8,16,32,64")
    ap.add_argument("--max-tokens", type=int, default=128)
    ap.add_argument("--b-concurrency", type=int, default=32)
    ap.add_argument("--b-max-tokens", type=int, default=64)
    ap.add_argument("--out-json", default="")
    args = ap.parse_args()
    asyncio.run(main_async(args))


if __name__ == "__main__":
    main()
