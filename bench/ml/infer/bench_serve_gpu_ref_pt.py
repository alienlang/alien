#!/usr/bin/env python3
"""PyTorch CUDA baseline worker for bench/ml/infer/bench_serve_gpu.aln (GPU RecSys Serving v3).

Line protocol over an AF_UNIX socket, driven by the Alien bench that interleaves its own serving-engine
rounds with this worker's rounds:

  GEN_DLRM <dir> <rows> <seed>              write a 26-table DLRM bundle (D 64, 13 dense, MLP 512-256-64 /
                                            512-256-1, one safetensors shard per table + a dense shard)
  GEN_REQ <dir> <B> <seed>                  write req_<B>.bin (application/x-alien-recsys, bag lengths 1..7)
  SETUP_DLRM <dir> <engine>                 load the bundle on the GPU: fp32 | bf16 (bf16 table, f32 sums) |
                                            int8 / int4 (row-wise q.u8 + qp.f32 written by the Alien engine)
  GEN_HSTU <dir> <V> <Dm> <H> <D> <S> <seed> write a 2-layer jagged HSTU bundle (model_type hstu_jagged)
  GEN_HREQ <dir> <B> <S> <seed>             write hreq_<B>.bin (history S/2 .. S-1 ids + one candidate)
  SETUP_HSTU <dir> <S>
  LOAD <kind> <dir> <B>                     parse a request file into pinned host tensors
  TIME <variant> <iters>                    mean us per request: H2D of the request, forward, D2H logits
  DUMP <variant> <path>                     one request, f32 logits to <path>
  HELLO                                     reply OK pid=<pid> torch=<version> gpu=<name>
  QUIT

Lifetime: the worker exits on QUIT, socket EOF, an idle read timeout (--idle-seconds), the death of
--parent-pid (checked every 0.5 s, plus PR_SET_PDEATHSIG) or the --max-seconds cap, so it can never outlive
an interrupted bench.

Variants: eager, compile (torch.compile mode="reduce-overhead", static shapes per batch). Both models
mirror the Alien plans op for op; TF32 is disabled so every GEMM is IEEE f32 on both sides.
"""

import argparse
import hashlib
import json
import os
import socket
import struct
import sys
import time

np = None  # numpy and torch are imported by main() only after the lifetime watchdog runs (see load_heavy).
torch = None
DEV = "cuda"
T_TABLES, D_EMB, N_DENSE = 26, 64, 13
BOT, TOP = (512, 256, 64), (512, 256, 1)


def write_safetensors(path, tensors):
    """Writes F32 tensors (name -> ndarray) as a safetensors file; returns its SHA-256 hex digest."""
    hdr, off, blobs = {}, 0, []
    for name in sorted(tensors):
        a = np.ascontiguousarray(tensors[name], dtype=np.float32)
        hdr[name] = {"dtype": "F32", "shape": list(a.shape), "data_offsets": [off, off + a.nbytes]}
        off += a.nbytes
        blobs.append(a.tobytes())
    hj = json.dumps(hdr, separators=(",", ":")).encode()
    hj += b" " * ((8 - len(hj) % 8) % 8)
    h = hashlib.sha256()
    with open(path, "wb") as f:
        for chunk in [struct.pack("<Q", len(hj)), hj] + blobs:
            f.write(chunk)
            h.update(chunk)
    return h.hexdigest()


def write_manifest(d, shards, cfg, model_type=None, version=1):
    m = {"format": "alien-infer-v1-sharded", "version": version, "config": cfg,
         "weights_shards": [{"file": f, "sha256": s} for f, s in shards]}
    if model_type:
        m["model_type"] = model_type
    else:
        m["arch"] = "DLRM"
    with open(os.path.join(d, "manifest.json"), "w") as f:
        json.dump(m, f)


def cached(d, key):
    """True when d already holds a bundle generated with key (reused across short bench invocations)."""
    try:
        with open(os.path.join(d, "gen.json")) as f:
            return json.load(f) == key and os.path.exists(os.path.join(d, "manifest.json"))
    except (OSError, ValueError):
        return False


def mark(d, key):
    with open(os.path.join(d, "gen.json"), "w") as f:
        json.dump(key, f)


def gen_dlrm(d, rows, seed):
    if cached(d, ["dlrm", rows, seed]):
        return
    rng = np.random.default_rng(seed)
    os.makedirs(d, exist_ok=True)
    shards = []
    for t in range(T_TABLES):
        w = (rng.standard_normal((rows, D_EMB), dtype=np.float32) * 0.05).astype(np.float32)
        shards.append((f"t{t}.safetensors", write_safetensors(os.path.join(d, f"t{t}.safetensors"), {f"sparse.t{t}": w})))
    dense, inter = {}, D_EMB + T_TABLES * (T_TABLES + 1) // 2
    for pfx, dims, fan in (("dense_arch", BOT, N_DENSE), ("over_arch", TOP, inter)):
        for i, out in enumerate(dims):
            dense[f"dense.{pfx}.{i}.w"] = rng.standard_normal((out, fan)).astype(np.float32) * np.float32(np.sqrt(2.0 / fan))
            dense[f"dense.{pfx}.{i}.b"] = (rng.standard_normal(out) * 0.01).astype(np.float32)
            fan = out
    shards.append(("dense.safetensors", write_safetensors(os.path.join(d, "dense.safetensors"), dense)))
    cfg = {"num_dense_features": N_DENSE, "embedding_dim": D_EMB, "table_names": [f"t{t}" for t in range(T_TABLES)],
           "table_sizes": [rows] * T_TABLES, "dense_arch_layers": list(BOT), "over_arch_layers": list(TOP),
           "pooling_mode": "sum"}
    write_manifest(d, shards, cfg)
    mark(d, ["dlrm", rows, seed])


def encode_arec(dense, feats):
    """application/x-alien-recsys body: header, dense f32 rows, then per feature (B+1) offsets and ids."""
    B, nd = dense.shape
    out = [b"AREC", struct.pack("<IIII", 1, B, nd, len(feats)), dense.astype("<f4").tobytes()]
    for bags in feats:
        lens = np.array([len(x) for x in bags], dtype=np.int64)
        out.append(np.concatenate([[0], np.cumsum(lens)]).astype("<i8").tobytes())
        out.append(np.concatenate(bags).astype("<i8").tobytes() if lens.sum() else b"")
    return b"".join(out)


def decode_arec(raw):
    B, nd, ns = struct.unpack_from("<III", raw, 8)
    pos = 20
    dense = np.frombuffer(raw, "<f4", B * nd, pos).reshape(B, nd).copy()
    pos += 4 * B * nd
    feats = []
    for _ in range(ns):
        offs = np.frombuffer(raw, "<i8", B + 1, pos).copy()
        pos += 8 * (B + 1)
        ids = np.frombuffer(raw, "<i8", int(offs[-1]), pos).copy()
        pos += 8 * int(offs[-1])
        feats.append((offs, ids))
    return dense, feats


def gen_req(d, B, seed, rows):
    rng = np.random.default_rng(seed + 1000 * B)
    dense = rng.standard_normal((B, N_DENSE)).astype(np.float32)
    feats = [[rng.integers(0, rows, size=int(n)) for n in rng.integers(1, 8, size=B)] for _ in range(T_TABLES)]
    with open(os.path.join(d, f"req_{B}.bin"), "wb") as f:
        f.write(encode_arec(dense, feats))


class Dlrm:
    def __init__(self, d, engine):
        with open(os.path.join(d, "manifest.json")) as f:
            self.cfg = json.load(f)["config"]
        self.rows = self.cfg["table_sizes"][0]
        tensors = {}
        for t in range(T_TABLES):
            tensors.update(read_safetensors(os.path.join(d, f"t{t}.safetensors")))
        tensors.update(read_safetensors(os.path.join(d, "dense.safetensors")))
        W = np.concatenate([tensors[f"sparse.t{t}"] for t in range(T_TABLES)], 0)
        self.engine = engine
        if engine in ("int8", "int4"):
            q = np.fromfile(os.path.join(d, f"q_{engine}.u8"), np.uint8)
            self.q = torch.from_numpy(q.reshape(W.shape[0], -1)).to(DEV)
            self.qp = torch.from_numpy(np.fromfile(os.path.join(d, f"qp_{engine}.f32"), np.float32).reshape(-1, 2)).to(DEV)
        elif engine == "bf16":
            self.W = torch.from_numpy(W).to(DEV).to(torch.bfloat16)
        else:
            self.W = torch.from_numpy(W).to(DEV)
        self.mlp = [(torch.from_numpy(tensors[f"dense.{p}.{i}.w"]).to(DEV), torch.from_numpy(tensors[f"dense.{p}.{i}.b"]).to(DEV))
                    for p, n in (("dense_arch", 3), ("over_arch", 3)) for i in range(n)]
        self.li, self.lj = torch.triu_indices(T_TABLES + 1, T_TABLES + 1, offset=1, device=DEV)
        self.compiled = None

    def load(self, raw):
        dense, feats = decode_arec(raw)
        B = dense.shape[0]
        # Rows of request item b / table t in [b][t] order, as global ids into the concatenated table.
        lens = np.stack([np.diff(o) for o, _ in feats], 1)  # [B, T]
        gid = []
        for b in range(B):
            for t, (o, ids) in enumerate(feats):
                gid.append(ids[o[b]:o[b + 1]] + t * self.rows)
        gid = np.concatenate(gid).astype(np.int64)
        seg = np.repeat(np.arange(B * T_TABLES), lens.reshape(-1)).astype(np.int64)
        self.B = B
        self.host = [torch.from_numpy(x).pin_memory() for x in (dense, gid, seg)]

    def pooled(self, gid, seg):
        if self.engine in ("int8", "int4"):
            rows = self.q[gid]
            if self.engine == "int8":
                qf = rows.float()
            else:
                qf = torch.stack([(rows & 15).float(), (rows >> 4).float()], 2).reshape(rows.shape[0], -1)[:, :D_EMB]
            p = self.qp[gid]
            vals = qf * p[:, 0:1] + p[:, 1:2]
        else:
            vals = self.W[gid].float()
        out = torch.zeros(self.B * T_TABLES, D_EMB, device=DEV).index_add_(0, seg, vals)
        return out.view(self.B, T_TABLES, D_EMB)

    def forward(self, x, gid, seg):
        e = self.pooled(gid, seg)
        h = x
        for w, b in self.mlp[:3]:
            h = torch.relu(h @ w.T + b)
        allv = torch.cat([h.unsqueeze(1), e], 1)
        z = torch.bmm(allv, allv.transpose(1, 2))[:, self.li, self.lj]
        h = torch.cat([h, z], 1)
        for i, (w, b) in enumerate(self.mlp[3:]):
            h = h @ w.T + b
            if i < 2:
                h = torch.relu(h)
        return h.reshape(-1)


class Hstu:
    def __init__(self, d, S):
        with open(os.path.join(d, "manifest.json")) as f:
            self.cfg = json.load(f)["config"]
        t = read_safetensors(os.path.join(d, "w.safetensors"))
        g = lambda k: torch.from_numpy(t[k]).to(DEV)
        self.emb = g("sparse.item")
        self.layers = [[g(f"dense.hstu.{l}.{k}") for k in ("wq", "wk", "wv", "wu", "wo")] for l in range(2)]
        self.wh, self.bh = g("dense.head.w"), g("dense.head.b")
        self.H, self.D, self.S = self.cfg["num_heads"], self.cfg["head_dim"], S
        self.compiled = None

    def load(self, raw):
        _, feats = decode_arec(raw)
        (ho, hid), (_co, cid) = feats
        B = len(ho) - 1
        toks, lens = [], []
        for b in range(B):
            toks.append(np.concatenate([hid[ho[b]:ho[b + 1]], cid[b:b + 1]]))
            lens.append(len(toks[-1]))
        lens = np.array(lens)
        ids = np.concatenate(toks).astype(np.int64)
        bidx = np.repeat(np.arange(B), lens)
        pos = np.concatenate([np.arange(n) for n in lens])
        last = (np.cumsum(lens) - 1).astype(np.int64)
        self.B = B
        self.host = [torch.from_numpy(x).pin_memory() for x in (ids, (bidx * self.S + pos).astype(np.int64), last)]
        valid = np.zeros((B, self.S), bool)
        valid.reshape(-1)[bidx * self.S + pos] = True
        self.valid_host = torch.from_numpy(valid).pin_memory()

    def forward(self, ids, flat, last, valid):
        B, S, H, D = self.B, self.S, self.H, self.D
        HD = H * D
        mask = valid[:, None, :, None] & valid[:, None, None, :] & torch.tril(torch.ones(S, S, dtype=torch.bool, device=DEV))
        x = self.emb[ids]
        for wq, wk, wv, wu, wo in self.layers:
            q, k, v, u = x @ wq, x @ wk, x @ wv, x @ wu

            def pad(t):
                o = torch.zeros(B * S, HD, device=DEV)
                o[flat] = t
                return o.view(B, S, H, D).transpose(1, 2)

            s = torch.matmul(pad(q), pad(k).transpose(-1, -2)) * (1.0 / D ** 0.5)
            w = (torch.nn.functional.silu(s) * (1.0 / S)).masked_fill(~mask, 0.0)
            a = torch.matmul(w, pad(v)).transpose(1, 2).reshape(B * S, HD)[flat]
            x = (a * u) @ wo + x
        return (x @ self.wh + self.bh).reshape(-1)[last]


def read_safetensors(path):
    with open(path, "rb") as f:
        raw = f.read()
    n = struct.unpack_from("<Q", raw, 0)[0]
    hdr = json.loads(raw[8:8 + n])
    out = {}
    for k, v in hdr.items():
        if k == "__metadata__":
            continue
        a, b = v["data_offsets"]
        out[k] = np.frombuffer(raw, np.float32, (b - a) // 4, 8 + n + a).reshape(v["shape"]).copy()
    return out


def gen_hstu(d, V, Dm, H, D, S, seed):
    if cached(d, ["hstu", V, Dm, H, D, S, seed]):
        return
    rng = np.random.default_rng(seed)
    os.makedirs(d, exist_ok=True)
    HD = H * D
    t = {"sparse.item": (rng.standard_normal((V, Dm)) * 0.5).astype(np.float32),
         "dense.head.w": (rng.standard_normal((Dm, 1)) / np.sqrt(Dm)).astype(np.float32),
         "dense.head.b": np.zeros(1, np.float32)}
    for l in range(2):
        for k in ("wq", "wk", "wv", "wu"):
            t[f"dense.hstu.{l}.{k}"] = (rng.standard_normal((Dm, HD)) / np.sqrt(Dm)).astype(np.float32)
        t[f"dense.hstu.{l}.wo"] = (rng.standard_normal((HD, Dm)) / np.sqrt(HD)).astype(np.float32)
    sha = write_safetensors(os.path.join(d, "w.safetensors"), t)
    cfg = {"item_vocab": V, "d_model": Dm, "num_heads": H, "head_dim": D, "num_layers": 2, "max_seq_len": S,
           "num_dense_features": 1}
    write_manifest(d, [("w.safetensors", sha)], cfg, model_type="hstu_jagged")
    mark(d, ["hstu", V, Dm, H, D, S, seed])


def gen_hreq(d, B, S, seed, V):
    rng = np.random.default_rng(seed + 77 * B)
    hist = [rng.integers(0, V, size=int(n)) for n in rng.integers(max(1, S // 2), S, size=B)]
    cand = [rng.integers(0, V, size=1) for _ in range(B)]
    with open(os.path.join(d, f"hreq_{B}.bin"), "wb") as f:
        f.write(encode_arec(np.zeros((B, 1), np.float32), [hist, cand]))


def run_variant(m, variant):
    with torch.no_grad():
        dev = [h.to(DEV, non_blocking=True) for h in m.host]
        if isinstance(m, Hstu):
            dev.append(m.valid_host.to(DEV, non_blocking=True))
        if variant == "eager":
            out = m.forward(*dev)
        else:
            if m.compiled is None:
                m.compiled = torch.compile(m.forward, mode="reduce-overhead", dynamic=False)
            out = m.compiled(*dev).clone()
        return out.cpu()


class _Gone(Exception):
    """The driving Alien bench closed the socket, timed out or died."""


def start_watchdog(parent_pid, max_seconds):
    """Exits the worker (os._exit) when the parent bench process dies or the hard lifetime cap expires, so an
    interrupted or crashed bench can never leave this worker (and its CUDA context) running as an orphan."""
    import signal
    import threading
    try:  # Linux: SIGTERM when the parent thread exits; re-check for the race where it already died.
        import ctypes
        ctypes.CDLL(None, use_errno=True).prctl(1, signal.SIGTERM, 0, 0, 0)  # PR_SET_PDEATHSIG
    except Exception:
        pass
    deadline = time.monotonic() + max_seconds

    def alive(pid):
        try:
            with open(f"/proc/{pid}/stat") as f:
                return f.read().rsplit(")", 1)[1].split()[0] not in ("Z", "X")
        except (OSError, IndexError):
            return False

    def loop():
        while True:
            if parent_pid > 0 and not alive(parent_pid):
                print(f"bench_serve_gpu_ref_pt: parent {parent_pid} is gone; exiting", file=sys.stderr, flush=True)
                os._exit(3)
            if time.monotonic() > deadline:
                print(f"bench_serve_gpu_ref_pt: lifetime cap {max_seconds}s reached; exiting", file=sys.stderr, flush=True)
                os._exit(4)
            time.sleep(0.5)

    threading.Thread(target=loop, daemon=True).start()


def load_heavy():
    """Imports numpy and torch (slow: seconds on a cold cache) once the watchdog already guards the process."""
    global np, torch
    import numpy as _np
    import torch as _torch
    np, torch = _np, _torch
    torch.backends.cuda.matmul.allow_tf32 = False
    torch.backends.cudnn.allow_tf32 = False


def handle(st, tok):
    """Runs one command; returns the reply line."""
    cmd = tok[0]
    if cmd == "HELLO":
        return f"OK pid={os.getpid()} torch={torch.__version__} gpu={torch.cuda.get_device_name(0).replace(' ', '_')}"
    if cmd == "GEN_DLRM":
        gen_dlrm(tok[1], int(tok[2]), int(tok[3]))
        st["rows"] = int(tok[2])
    elif cmd == "GEN_REQ":
        gen_req(tok[1], int(tok[2]), int(tok[3]), st["rows"])
    elif cmd == "SETUP_DLRM":
        st["m"] = Dlrm(tok[1], tok[2])
    elif cmd == "GEN_HSTU":
        gen_hstu(tok[1], *[int(x) for x in tok[2:8]])
        st["V"] = int(tok[2])
    elif cmd == "GEN_HREQ":
        gen_hreq(tok[1], int(tok[2]), int(tok[3]), int(tok[4]), st["V"])
    elif cmd == "SETUP_HSTU":
        st["m"] = Hstu(tok[1], int(tok[2]))
    elif cmd == "LOAD":
        name = ("req_" if tok[1] == "dlrm" else "hreq_") + tok[3] + ".bin"
        with open(os.path.join(tok[2], name), "rb") as f:
            st["m"].load(f.read())
        st["m"].compiled = None
    elif cmd == "TIME":
        m, variant, iters = st["m"], tok[1], int(tok[2])
        torch.cuda.synchronize()
        t0 = time.perf_counter()
        for _ in range(iters):
            run_variant(m, variant)
        return f"OK {1e6 * (time.perf_counter() - t0) / iters:.3f}"
    elif cmd == "DUMP":
        run_variant(st["m"], tok[1]).numpy().astype(np.float32).tofile(tok[2])
    else:
        return f"ERR unknown command {cmd}"
    return "OK"


def serve(sock_path, idle_seconds):
    """Serves one bench connection; returns on QUIT, EOF, idle timeout or a broken socket."""
    if os.path.exists(sock_path):
        os.unlink(sock_path)
    srv = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    srv.bind(sock_path)
    srv.listen(1)
    srv.settimeout(idle_seconds)
    print(f"READY {sock_path} pid={os.getpid()} torch={torch.__version__}", file=sys.stderr, flush=True)
    try:
        conn, _ = srv.accept()
    except OSError:
        srv.close()
        return
    conn.settimeout(idle_seconds)
    rf, wf = conn.makefile("r", encoding="utf-8"), conn.makefile("w", encoding="utf-8")
    st = {"rows": 0, "V": 0}

    def reply(s):
        try:
            wf.write(s + "\n")
            wf.flush()
        except OSError as ex:
            raise _Gone() from ex

    try:
        while True:
            try:
                line = rf.readline()
            except OSError as ex:  # idle timeout or reset
                raise _Gone() from ex
            if not line:
                break  # EOF: the bench closed the socket (or exited)
            tok = line.split()
            if not tok:
                continue
            if tok[0] == "QUIT":
                reply("OK")
                break
            try:
                out = handle(st, tok)
            except Exception as ex:  # report and keep serving
                out = f"ERR {type(ex).__name__}: {str(ex)[:300]}"
            reply(out)
    except _Gone:
        print("bench_serve_gpu_ref_pt: bench connection lost; exiting", file=sys.stderr, flush=True)
    finally:
        for c in (rf, wf, conn, srv):
            try:
                c.close()
            except OSError:
                pass


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--worker", required=True, help="AF_UNIX socket path to serve")
    ap.add_argument("--parent-pid", type=int, default=0, help="exit when this process dies (0: off)")
    ap.add_argument("--max-seconds", type=float, default=600.0, help="hard lifetime cap")
    ap.add_argument("--idle-seconds", type=float, default=300.0, help="accept / per-command read timeout")
    a = ap.parse_args()
    start_watchdog(a.parent_pid, a.max_seconds)  # before the heavy imports: a stalled import still dies with its parent
    load_heavy()
    serve(a.worker, a.idle_seconds)
    sys.stdout.flush()
    sys.stderr.flush()
    os._exit(0)  # skip interpreter / wrapper atexit teardown so the bench sees a prompt clean exit


if __name__ == "__main__":
    main()
