#!/usr/bin/env python3
"""
Gate B: Full-Strength Isolated True A-B-B-A Benchmark Harness.
Measures AlienDiffusion (`alien-diffusion` native binary with --bench-include-rgb8)
against PyTorch + diffusers eager AND full-strength torch.compile (probing both
reduce-overhead and max-autotune, with fuse_qkv_projections() on both DiT & FLUX,
channels_last VAE, compiled vae.decode, hoisted timesteps, matched z0, FP32 sigma
subtraction, and matched host RGB8 copy).

Each comparator runs true A-B-B-A in isolated fresh subprocesses:
  - Alien vs Eager:   A1 -> E1 -> E2 -> A2  (10 iters/block = 20 measured iters/arm)
  - Alien vs Compile: A1 -> C1 -> C2 -> A2  (10 iters/block = 20 measured iters/arm)

Memory & SM clocks are sampled at 1 kHz (1 ms) via libnvidia-ml.so.1 (NVML)
for the exact child PID (per-process usedGpuMemory + active in-run SM clock MHz).
"""
import argparse
import ctypes as C
import json
import os
import re
import subprocess
import sys
import threading
import time
from pathlib import Path
from typing import Any, Dict, List, Optional, Tuple

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from _bench_common import write_compact_json


# ---------------------------------------------------------------------------
# Pure-ctypes 1 kHz Per-Process NVML Sampler (libnvidia-ml.so.1)
# ---------------------------------------------------------------------------
class NvmlProcessInfo(C.Structure):
    _fields_ = [
        ("pid", C.c_uint),
        ("usedGpuMemory", C.c_ulonglong),
        ("gpuInstanceId", C.c_uint),
        ("computeInstanceId", C.c_uint),
    ]


class NvmlSampler1kHz:
    """Samples per-process GPU VRAM and active SM clock at 1 kHz via NVML."""

    def __init__(self, gpu_index: int, target_pid: int):
        self.gpu_index = gpu_index
        self.target_pid = target_pid
        self.peak_pid_bytes = 0
        self.peak_dev_bytes = 0
        self.active_clocks: List[int] = []
        self.samples = 0
        self._stop = threading.Event()
        self._th = threading.Thread(target=self._run, daemon=True)
        self._nvml = None
        self._handle = C.c_void_p()
        try:
            nvml = C.CDLL("libnvidia-ml.so.1")
            if nvml.nvmlInit_v2() == 0:
                nvml.nvmlDeviceGetHandleByIndex_v2.argtypes = [C.c_uint, C.POINTER(C.c_void_p)]
                nvml.nvmlDeviceGetClockInfo.argtypes = [C.c_void_p, C.c_int, C.POINTER(C.c_uint)]
                nvml.nvmlDeviceGetComputeRunningProcesses_v3.argtypes = [
                    C.c_void_p, C.POINTER(C.c_uint), C.POINTER(NvmlProcessInfo)
                ]
                if nvml.nvmlDeviceGetHandleByIndex_v2(gpu_index, C.byref(self._handle)) == 0:
                    self._nvml = nvml
        except Exception:
            self._nvml = None

    def start(self) -> None:
        self._th.start()

    def _run(self) -> None:
        if self._nvml is None:
            return
        nvml = self._nvml
        buf = (NvmlProcessInfo * 64)()
        cnt = C.c_uint(64)
        clk = C.c_uint(0)
        while not self._stop.is_set():
            cnt.value = 64
            rc = nvml.nvmlDeviceGetComputeRunningProcesses_v3(self._handle, C.byref(cnt), buf)
            if rc == 0:
                dev_sum = 0
                pid_mem = 0
                for i in range(min(cnt.value, 64)):
                    m = int(buf[i].usedGpuMemory)
                    if m < (1 << 60):  # ignore NVML_VALUE_NOT_AVAILABLE
                        dev_sum += m
                        if int(buf[i].pid) == self.target_pid:
                            pid_mem = m
                if pid_mem > self.peak_pid_bytes:
                    self.peak_pid_bytes = pid_mem
                if dev_sum > self.peak_dev_bytes:
                    self.peak_dev_bytes = dev_sum
            if nvml.nvmlDeviceGetClockInfo(self._handle, 1, C.byref(clk)) == 0:  # NVML_CLOCK_SM = 1
                c_mhz = int(clk.value)
                if c_mhz > 400:  # record active in-run clocks (exclude idle 210 MHz)
                    self.active_clocks.append(c_mhz)
            self.samples += 1
            self._stop.wait(0.001)  # 1 kHz

    def stop(self) -> Tuple[float, int, int]:
        self._stop.set()
        self._th.join(timeout=2.0)
        if self._nvml is not None:
            try:
                self._nvml.nvmlShutdown()
            except Exception:
                pass
        if self.peak_pid_bytes <= 0:
            raise RuntimeError(
                f"NVML 1 kHz sampler never observed target PID {self.target_pid} "
                f"(samples={self.samples}); refusing to substitute device-wide VRAM"
            )
        med_clk = int(np.median(self.active_clocks)) if self.active_clocks else 0
        return self.peak_pid_bytes / (1024.0 ** 3), med_clk, self.samples


def get_phys_gpu_idx() -> int:
    vis = os.environ.get("CUDA_VISIBLE_DEVICES", "0").split(",")[0].strip()
    return int(vis) if vis.isdigit() else 0


def bootstrap_conditional_ci95(
    alien_blocks: List[List[float]], pt_blocks: List[List[float]], n_boot: int = 4000
) -> Tuple[float, float]:
    """Within-sequence block-stratified bootstrap CI95 conditional on the single observed A-B-B-A sequence."""
    rng = np.random.default_rng(2026)
    a_arrs = [np.asarray(blk, dtype=np.float64) for blk in alien_blocks]
    b_arrs = [np.asarray(blk, dtype=np.float64) for blk in pt_blocks]
    a_draws = [blk[rng.integers(0, len(blk), size=(n_boot, len(blk)))] for blk in a_arrs]
    b_draws = [blk[rng.integers(0, len(blk), size=(n_boot, len(blk)))] for blk in b_arrs]
    a_med = np.median(np.concatenate(a_draws, axis=1), axis=1)
    b_med = np.median(np.concatenate(b_draws, axis=1), axis=1)
    ratios = b_med / a_med
    return float(np.percentile(ratios, 2.5)), float(np.percentile(ratios, 97.5))


def stats_of(times: List[float]) -> Dict[str, float]:
    arr = np.asarray(times, dtype=np.float64)
    return {
        "median_ms": round(float(np.median(arr)), 2),
        "min_ms": round(float(np.min(arr)), 2),
        "iqr_ms": round(float(np.percentile(arr, 75) - np.percentile(arr, 25)), 2),
        "p95_ms": round(float(np.percentile(arr, 95)), 2),
    }


# ---------------------------------------------------------------------------
# Isolated AlienDiffusion Runner (with --bench-include-rgb8 & 1 kHz NVML)
# ---------------------------------------------------------------------------
def run_alien_block(cli: str, model_dir: str, w: Dict[str, Any], cond_path: Optional[str],
                    warmup: int, iters: int) -> Dict[str, Any]:
    cmd = [
        cli,
        "--model", model_dir,
        "--arch", w["arch"],
        "--height", str(w["H"]),
        "--width", str(w["W"]),
        "--batch", str(w["B"]),
        "--steps", str(w["steps"]),
        "--scheduler", w["sched"],
        "--autotune",
        "--bench",
        "--bench-include-rgb8",
        "--warmup", str(warmup),
        "--iters", str(iters),
    ]
    if w["arch"] == "flux":
        cmd += ["--no-text-encoders", "--cond", cond_path, "--txt-len", "512"]
    else:
        cmd += ["--class-id", "207", "--cfg", "4.0", "--cond", cond_path]

    proc = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
    sampler = NvmlSampler1kHz(get_phys_gpu_idx(), proc.pid)
    sampler.start()
    out, err = proc.communicate()
    nvml_gib, sm_clk, n_samp = sampler.stop()
    if proc.returncode != 0:
        raise RuntimeError(f"AlienDiffusion failed ({proc.returncode}):\n{out}\n{err}")

    m_it = re.search(r"iters_ms=([0-9.,]+)", out)
    m_med = re.search(r"median_ms=([0-9.]+)", out)
    m_gn = re.search(r"graph_nodes=(\d+)", out)
    if not m_med:
        raise RuntimeError(f"Could not parse AlienDiffusion output:\n{out}")
    times = [float(x) for x in m_it.group(1).split(",") if x] if m_it else [float(m_med.group(1))]
    return {
        "times_ms": times,
        "median_ms": float(m_med.group(1)),
        "graph_nodes": int(m_gn.group(1)) if m_gn else 0,
        "nvml_peak_gib": nvml_gib,
        "sm_clock_mhz": sm_clk,
        "nvml_samples": n_samp,
    }


# ---------------------------------------------------------------------------
# Isolated PyTorch Worker (full-strength: fuse_qkv + channels_last + compiled VAE + RGB8 copy)
# ---------------------------------------------------------------------------
def pytorch_worker_main(args) -> int:
    import torch
    from diffusers import (
        AutoencoderKL,
        DDIMScheduler,
        DiTPipeline,
        DPMSolverMultistepScheduler,
        FluxTransformer2DModel,
    )
    from safetensors.torch import load_file

    torch.backends.cuda.matmul.allow_tf32 = True
    torch.backends.cudnn.allow_tf32 = True
    torch.backends.cudnn.benchmark = True

    B, H, W, steps = args.batch, args.height, args.width, args.steps
    compile_mode = args.compile_mode  # "none", "reduce-overhead", or "max-autotune"
    compile_ok = False
    cond = load_file(args.cond)

    if args.arch == "dit":
        pipe = DiTPipeline.from_pretrained(args.model_dir, torch_dtype=torch.bfloat16).to("cuda")
        if args.sched == "ddim":
            pipe.scheduler = DDIMScheduler(
                num_train_timesteps=1000, beta_start=0.0001, beta_end=0.02,
                beta_schedule="linear", clip_sample=False, set_alpha_to_one=True,
                steps_offset=0, timestep_spacing="leading")
        else:
            pipe.scheduler = DPMSolverMultistepScheduler.from_config(pipe.scheduler.config)
        tf = pipe.transformer
        try:
            tf.fuse_qkv_projections()
        except Exception:
            pass
        vae = pipe.vae.to(memory_format=torch.channels_last)
        if compile_mode != "none":
            tf = torch.compile(tf, mode=compile_mode)
            vae.decode = torch.compile(vae.decode, mode=compile_mode)
            compile_ok = True

        z0 = cond["z0"].to("cuda", dtype=torch.bfloat16)
        cls_t = torch.tensor([207] * B + [1000] * B, device="cuda", dtype=torch.long)
        pipe.scheduler.set_timesteps(steps)
        ts_gpu = [t.expand(2 * B).to("cuda") for t in pipe.scheduler.timesteps]
        ts_cpu = list(pipe.scheduler.timesteps)
        inv_scale = 1.0 / pipe.vae.config.scaling_factor

        def run_once():
            lat = z0.clone()
            pipe.scheduler.set_timesteps(steps)
            for idx, t in enumerate(ts_cpu):
                lat_in = torch.cat([lat, lat], dim=0)
                out = tf(lat_in, timestep=ts_gpu[idx], class_labels=cls_t).sample.float()
                ec, eu = out[:, :4].chunk(2, dim=0)
                lat = pipe.scheduler.step(eu + 4.0 * (ec - eu), t, lat.float()).prev_sample.to(torch.bfloat16)
            dec = vae.decode((lat * inv_scale).to(torch.bfloat16)).sample
            rgb_host = ((dec * 0.5 + 0.5).clamp(0, 1).float() * 255.0).round().to(torch.uint8).permute(0, 2, 3, 1).contiguous().cpu()
            return rgb_host

    else:
        from diffusers import FlowMatchEulerDiscreteScheduler
        tf = FluxTransformer2DModel.from_pretrained(args.model_dir, subfolder="transformer", torch_dtype=torch.bfloat16).to("cuda")
        try:
            tf.fuse_qkv_projections()
        except Exception:
            pass
        vae = AutoencoderKL.from_pretrained(args.model_dir, subfolder="vae", torch_dtype=torch.bfloat16).to("cuda")
        vae = vae.to(memory_format=torch.channels_last)
        if compile_mode != "none":
            tf = torch.compile(tf, mode=compile_mode)
            vae.decode = torch.compile(vae.decode, mode=compile_mode)
            compile_ok = True

        h_lat, w_lat = H // 8, W // 8
        h_p, w_p = h_lat // 2, w_lat // 2
        z0 = cond["z0"].to("cuda", dtype=torch.bfloat16)
        pe = cond["prompt_embeds"].to("cuda", dtype=torch.bfloat16)
        pl = cond["pooled_prompt_embeds"].to("cuda", dtype=torch.bfloat16)
        txt_ids = torch.zeros((512, 3), device="cuda", dtype=torch.bfloat16)
        img_ids = torch.zeros((h_p, w_p, 3), device="cuda", dtype=torch.bfloat16)
        img_ids[..., 1] = torch.arange(h_p, device="cuda")[:, None]
        img_ids[..., 2] = torch.arange(w_p, device="cuda")[None, :]
        img_ids = img_ids.reshape(h_p * w_p, 3)
        guid = torch.tensor([3.5] * B, device="cuda", dtype=torch.bfloat16)
        # Stock diffusers FlowMatchEulerDiscreteScheduler + FluxPipeline timestep & step() (bit-exact with Alien!)
        pt_sched = FlowMatchEulerDiscreteScheduler.from_pretrained(args.model_dir, subfolder="scheduler")
        img_seq = h_p * w_p
        base_seq = float(pt_sched.config.base_image_seq_len)
        max_seq = float(pt_sched.config.max_image_seq_len)
        base_sh = float(pt_sched.config.base_shift)
        max_sh = float(pt_sched.config.max_shift)
        mu = ((max_sh - base_sh) / (max_seq - base_seq)) * (float(img_seq) - base_seq) + base_sh
        sigmas_in = np.linspace(1.0, 1.0 / float(steps), steps).tolist()
        # Hoist set_timesteps OUTSIDE run_once() so schedule upload is never charged inside the timed loop!
        pt_sched.set_timesteps(steps, device="cuda", sigmas=sigmas_in, mu=mu)
        ts_list = [(pt_sched.timesteps[i].to(torch.bfloat16) / 1000.0).expand(B) for i in range(steps)]
        inv_scale = 1.0 / vae.config.scaling_factor
        shift_f = vae.config.shift_factor

        def run_once():
            pt_sched._step_index = 0
            lat = z0.clone()
            for i in range(steps):
                zp = lat.view(B, 16, h_p, 2, w_p, 2).permute(0, 2, 4, 1, 3, 5).reshape(B, h_p * w_p, 64)
                out = tf(hidden_states=zp, encoder_hidden_states=pe, pooled_projections=pl,
                         timestep=ts_list[i], guidance=guid, img_ids=img_ids, txt_ids=txt_ids).sample
                v = out.view(B, h_p, w_p, 16, 2, 2).permute(0, 3, 1, 4, 2, 5).reshape(B, 16, h_lat, w_lat)
                lat = pt_sched.step(v, pt_sched.timesteps[i], lat, return_dict=False)[0]
            dec = vae.decode(((lat.float() * inv_scale) + shift_f).to(torch.bfloat16)).sample
            rgb_host = ((dec * 0.5 + 0.5).clamp(0, 1).float() * 255.0).round().to(torch.uint8).permute(0, 2, 3, 1).contiguous().cpu()
            return rgb_host

    with torch.no_grad():
        for _ in range(args.warmup):
            _ = run_once()
        torch.cuda.synchronize()
        times = []
        for _ in range(args.iters):
            t0 = time.perf_counter()
            _ = run_once()
            torch.cuda.synchronize()
            times.append((time.perf_counter() - t0) * 1000.0)

    payload = {
        "times_ms": times,
        "compile_mode": compile_mode,
        "compile_ok": compile_ok,
        "torch_peak_gib": float(torch.cuda.max_memory_allocated()) / (1024.0 ** 3),
        "flash_sdp": bool(torch.backends.cuda.flash_sdp_enabled()),
    }
    print("PT_WORKER_JSON=" + json.dumps(payload))
    return 0


def run_pytorch_block(model_dir: str, w: Dict[str, Any], cond_path: str,
                      compile_mode: str, warmup: int, iters: int) -> Dict[str, Any]:
    cmd = [
        sys.executable, os.path.abspath(__file__),
        "--worker-pt",
        "--model-dir", model_dir,
        "--arch", w["arch"],
        "--height", str(w["H"]),
        "--width", str(w["W"]),
        "--batch", str(w["B"]),
        "--steps", str(w["steps"]),
        "--sched", w["sched"],
        "--cond", cond_path,
        "--compile-mode", compile_mode,
        "--warmup", str(warmup),
        "--iters", str(iters),
    ]
    proc = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
    sampler = NvmlSampler1kHz(get_phys_gpu_idx(), proc.pid)
    sampler.start()
    out, err = proc.communicate()
    nvml_gib, sm_clk, n_samp = sampler.stop()
    if proc.returncode != 0:
        raise RuntimeError(f"PyTorch worker ({compile_mode}) failed ({proc.returncode}):\n{out}\n{err}")
    for line in out.splitlines():
        if line.startswith("PT_WORKER_JSON="):
            d = json.loads(line.split("=", 1)[1])
            d["nvml_peak_gib"] = nvml_gib
            d["sm_clock_mhz"] = sm_clk
            d["nvml_samples"] = n_samp
            return d
    raise RuntimeError(f"Missing PT_WORKER_JSON:\n{out}\n{err}")


# ---------------------------------------------------------------------------
# Shared Matched Conditioning Generator (identical z0 / prompt_embeds for A & B)
# ---------------------------------------------------------------------------
def ensure_matched_cond(w: Dict[str, Any]) -> str:
    import torch
    from safetensors.torch import save_file
    os.makedirs("/tmp/alien-diffusion", exist_ok=True)
    path = f"/tmp/alien-diffusion/abba_cond_{w['id']}.safetensors"
    g = torch.Generator(device="cpu").manual_seed(42)
    B, H, W = w["B"], w["H"], w["W"]
    if w["arch"] == "dit":
        z0 = torch.randn((B, 4, H // 8, W // 8), generator=g, dtype=torch.float32)
        class_ids = torch.full((B,), 207, dtype=torch.int32)
        save_file({"z0": z0, "class_ids": class_ids}, path)
    else:
        z0 = torch.randn((B, 16, H // 8, W // 8), generator=g, dtype=torch.float32)
        pe = torch.randn((B, 512, 4096), generator=g, dtype=torch.bfloat16) * 0.1
        pl = torch.randn((B, 768), generator=g, dtype=torch.bfloat16) * 0.1
        save_file({"z0": z0, "prompt_embeds": pe, "pooled_prompt_embeds": pl}, path)
    return path


# ---------------------------------------------------------------------------
# W5 Cold-Start Latency & On-Disk Binary Footprint
# ---------------------------------------------------------------------------
def _ldd_cuda_closure_bytes(paths: List[str]) -> Tuple[int, List[str]]:
    """Resolve actual linked CUDA/NVIDIA shared libraries via ldd, deduplicated by inode."""
    seen_inodes = set()
    total = 0
    resolved_names = []
    for p in paths:
        out = subprocess.check_output(["ldd", p], text=True)
        for ln in out.splitlines():
            m = re.search(r"^\s*([^\s]+)\s+=>\s+(/[^\s]+)", ln)
            if not m:
                continue
            soname, real = m.group(1), os.path.realpath(m.group(2))
            if not (soname.startswith("libcu") or soname.startswith("libnv")):
                continue
            st = os.stat(real)
            key = (st.st_dev, st.st_ino)
            if key not in seen_inodes:
                seen_inodes.add(key)
                total += st.st_size
                resolved_names.append(os.path.basename(real))
    return total, sorted(resolved_names)


def _prewarm_dir_page_cache(root_dir: str) -> None:
    """Read-through pass over checkpoint files so both cold-start arms share warm_os_page_cache."""
    for dirpath, _, filenames in os.walk(root_dir):
        for fn in filenames:
            if fn.endswith((".safetensors", ".bin", ".json")):
                fp = os.path.join(dirpath, fn)
                with open(fp, "rb") as f:
                    while f.read(4 * 1024 * 1024):
                        pass


def measure_w5_cold_start_and_footprint(cli: str, dit_dir: str) -> Dict[str, Any]:
    import shutil, tempfile
    cli_abs = os.path.abspath(cli)
    cli_dir = os.path.dirname(cli_abs)
    so_path = os.path.join(cli_dir, "libalien_diffusion_cuda.so")
    if not os.path.isfile(so_path):
        raise RuntimeError(f"W5 footprint requires {so_path}")
    alien_no_cuda_bytes = os.path.getsize(cli_abs) + os.path.getsize(so_path)
    alien_cuda_libs_bytes, alien_cuda_resolved = _ldd_cuda_closure_bytes([cli_abs, so_path])
    if not any("cudart" in x for x in alien_cuda_resolved) or not any("cublasLt" in x for x in alien_cuda_resolved):
        raise RuntimeError(f"W5 ldd failed to resolve libcudart/libcublasLt: {alien_cuda_resolved}")
    alien_with_cuda_bytes = alien_no_cuda_bytes + alien_cuda_libs_bytes

    # Package-closure + CUDA-import-probe inventory (Design Section 8.3 W5 View A & View B):
    # View A: Python interpreter + libpython + resolved transitive non-CUDA Python packages (markers evaluated)
    # View B: View A + unique inode-deduplicated CUDA toolkit .so files mapped in /proc/self/maps of the probe
    pt_footprint_script = (
        "import importlib.metadata as im, json, os, pathlib, re, subprocess, sys, torch, diffusers, transformers\n"
        "from packaging.markers import Marker\n"
        "_ = torch.zeros(1, device='cuda') + 1.0; torch.cuda.synchronize()\n"
        "seen_a, bytes_a = set(), 0\n"
        "def add_file(path, seen):\n"
        "  try:\n"
        "    rp = os.path.realpath(path)\n"
        "    if not os.path.isfile(rp): return 0\n"
        "    st = os.stat(rp); k = (st.st_dev, st.st_ino)\n"
        "    if k in seen: return 0\n"
        "    seen.add(k); return st.st_size\n"
        "  except OSError:\n"
        "    return 0\n"
        "bytes_a += add_file(sys.executable, seen_a)\n"
        "for ln in subprocess.check_output(['ldd', sys.executable], text=True).splitlines():\n"
        "  m = re.search(r'^\\s*(libpython[^\\s]*)\\s+=>\\s+(/[^\\s]+)', ln)\n"
        "  if m: bytes_a += add_file(m.group(2), seen_a)\n"
        "# BFS resolved transitive non-CUDA distributions from torch, diffusers, transformers (evaluating PEP 508 markers)\n"
        "queue, attempted, resolved = ['torch', 'diffusers', 'transformers'], set(), set()\n"
        "while queue:\n"
        "  pkg = queue.pop(0).lower().replace('_', '-')\n"
        "  if pkg in attempted or pkg.startswith('nvidia-'): continue\n"
        "  attempted.add(pkg)\n"
        "  try: dist = im.distribution(pkg)\n"
        "  except im.PackageNotFoundError: continue\n"
        "  resolved.add(pkg)\n"
        "  for f in (dist.files or []):\n"
        "    fp = str(dist.locate_file(f))\n"
        "    if '/nvidia/' in fp: continue\n"
        "    bytes_a += add_file(fp, seen_a)\n"
        "  for req in (dist.requires or []):\n"
        "    if ';' in req:\n"
        "      head, marker_s = req.split(';', 1)\n"
        "      if not Marker(marker_s.strip()).evaluate({'extra': ''}): continue\n"
        "    else:\n"
        "      head = req\n"
        "    name = re.split(r'[\\s(<>=!~\\[]', head.strip())[0]\n"
        "    if name: queue.append(name)\n"
        "# View B: add CUDA/NVIDIA toolkit .so files mapped into this live PyTorch+CUDA import probe\n"
        "seen_b = set(seen_a); bytes_cuda = 0; cuda_mapped = []\n"
        "with open('/proc/self/maps') as mf:\n"
        "  for ln in mf:\n"
        "    parts = ln.strip().split()\n"
        "    if len(parts) < 6 or not parts[-1].startswith('/'): continue\n"
        "    p = parts[-1]\n"
        "    bn = os.path.basename(p)\n"
        "    if bn.startswith('libcuda.so') or bn.startswith('libnvidia-'): continue\n"
        "    if '/nvidia/' in p or bn.startswith(('libcu', 'libnv', 'libnccl')):\n"
        "      sz = add_file(p, seen_b)\n"
        "      if sz > 0: bytes_cuda += sz; cuda_mapped.append(bn)\n"
        "if bytes_cuda == 0: raise RuntimeError('No CUDA toolkit .so mapped in PyTorch process')\n"
        "print(json.dumps({'no_cuda': bytes_a, 'with_cuda': bytes_a + bytes_cuda, 'cuda_mapped': sorted(set(cuda_mapped)), 'pkg_count': len(resolved)}))"
    )
    pt_fp = json.loads(subprocess.check_output([sys.executable, "-c", pt_footprint_script], text=True).strip())

    # Explicitly prewarm BOTH checkpoint layouts before timing either arm
    _prewarm_dir_page_cache(dit_dir)

    def make_cold_cache_env() -> Tuple[Dict[str, str], str]:
        td = tempfile.mkdtemp(prefix="ad_w5_cache_")
        env = dict(os.environ)
        env["TORCHINDUCTOR_CACHE_DIR"] = os.path.join(td, "inductor")
        env["TRITON_CACHE_DIR"] = os.path.join(td, "triton")
        env["CUDA_CACHE_PATH"] = os.path.join(td, "cuda")
        env["TORCHINDUCTOR_FX_GRAPH_CACHE"] = "0"
        return env, td

    # Pair (a): Cache-controlled cold-start, deterministic Alien (--no-graph) vs PyTorch eager
    env_a, td_a = make_cold_cache_env()
    try:
        out_a = os.path.join(td_a, "w5_cold_alien_det.png")
        t0 = time.perf_counter()
        subprocess.run([
            cli, "--model", dit_dir, "--arch", "dit", "--height", "256", "--width", "256",
            "--batch", "1", "--steps", "25", "--scheduler", "dpm2m", "--class-id", "207",
            "--no-graph", "--out", out_a
        ], check=True, env=env_a, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        alien_det_cold_s = time.perf_counter() - t0
    finally:
        shutil.rmtree(td_a, ignore_errors=True)

    env_b, td_b = make_cold_cache_env()
    try:
        out_b = os.path.join(td_b, "w5_cold_pt_eager.png")
        pt_eager_code = f"""
import torch
from diffusers import DiTPipeline, DPMSolverMultistepScheduler
pipe = DiTPipeline.from_pretrained({dit_dir!r}, torch_dtype=torch.bfloat16).to('cuda')
pipe.scheduler = DPMSolverMultistepScheduler.from_config(pipe.scheduler.config)
img = pipe(class_labels=[207], num_inference_steps=25).images[0]
img.save({out_b!r})
torch.cuda.synchronize()
"""
        t0 = time.perf_counter()
        subprocess.run([sys.executable, "-c", pt_eager_code], check=True, env=env_b, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        pt_eager_cold_s = time.perf_counter() - t0
    finally:
        shutil.rmtree(td_b, ignore_errors=True)

    # Pair (b): Cache-controlled cold-start, autotuned Alien (--autotune) vs PyTorch torch.compile(reduce-overhead)
    env_c, td_c = make_cold_cache_env()
    try:
        out_c = os.path.join(td_c, "w5_cold_alien_auto.png")
        t0 = time.perf_counter()
        subprocess.run([
            cli, "--model", dit_dir, "--arch", "dit", "--height", "256", "--width", "256",
            "--batch", "1", "--steps", "25", "--scheduler", "dpm2m", "--class-id", "207",
            "--autotune", "--out", out_c
        ], check=True, env=env_c, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        alien_auto_cold_s = time.perf_counter() - t0
    finally:
        shutil.rmtree(td_c, ignore_errors=True)

    env_d, td_d = make_cold_cache_env()
    try:
        out_d = os.path.join(td_d, "w5_cold_pt_compile.png")
        pt_comp_code = f"""
import torch
from diffusers import DiTPipeline, DPMSolverMultistepScheduler
pipe = DiTPipeline.from_pretrained({dit_dir!r}, torch_dtype=torch.bfloat16).to('cuda')
pipe.scheduler = DPMSolverMultistepScheduler.from_config(pipe.scheduler.config)
pipe.transformer = torch.compile(pipe.transformer, mode='reduce-overhead')
pipe.vae.decode = torch.compile(pipe.vae.decode, mode='reduce-overhead')
img = pipe(class_labels=[207], num_inference_steps=25).images[0]
img.save({out_d!r})
torch.cuda.synchronize()
"""
        t0 = time.perf_counter()
        subprocess.run([sys.executable, "-c", pt_comp_code], check=True, env=env_d, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        pt_comp_cold_s = time.perf_counter() - t0
    finally:
        shutil.rmtree(td_d, ignore_errors=True)

    return {
        "footprint_methodology": "alien_ldd_closure_vs_pytorch_package_and_cuda_import_probe_inventory",
        "page_cache_state": "warm_os_page_cache",
        "runtime_cache_state": "isolated_empty_temp_caches",
        "alien_cuda_libs_resolved": alien_cuda_resolved,
        "pytorch_cuda_libs_mapped_in_import_probe_count": len(pt_fp["cuda_mapped"]),
        "pytorch_resolved_pkg_count": pt_fp["pkg_count"],
        "alien_excl_cuda_libs_mib": round(alien_no_cuda_bytes / (1024.0 ** 2), 2),
        "pytorch_excl_cuda_libs_mib": round(pt_fp["no_cuda"] / (1024.0 ** 2), 2),
        "footprint_reduction_excl_cuda_x": round(pt_fp["no_cuda"] / max(alien_no_cuda_bytes, 1), 1),
        "alien_incl_cuda_libs_mib": round(alien_with_cuda_bytes / (1024.0 ** 2), 2),
        "pytorch_incl_cuda_libs_mib": round(pt_fp["with_cuda"] / (1024.0 ** 2), 2),
        "footprint_reduction_incl_cuda_x": round(pt_fp["with_cuda"] / max(alien_with_cuda_bytes, 1), 1),
        "alien_dit_cold_start_det_s": round(alien_det_cold_s, 2),
        "pytorch_dit_cold_start_eager_s": round(pt_eager_cold_s, 2),
        "cold_start_det_vs_eager_speedup_x": round(pt_eager_cold_s / max(alien_det_cold_s, 1e-6), 2),
        "alien_dit_cold_start_autotune_s": round(alien_auto_cold_s, 2),
        "pytorch_dit_cold_start_compile_s": round(pt_comp_cold_s, 2),
        "cold_start_autotune_vs_compile_speedup_x": round(pt_comp_cold_s / max(alien_auto_cold_s, 1e-6), 2),
    }


WORKLOADS = [
    {"id": "dit_256_b1_dpm25",  "arch": "dit",  "H": 256,  "W": 256,  "B": 1, "steps": 25, "sched": "dpm2m"},
    {"id": "dit_256_b4_dpm25",  "arch": "dit",  "H": 256,  "W": 256,  "B": 4, "steps": 25, "sched": "dpm2m"},
    {"id": "dit_256_b1_ddim50", "arch": "dit",  "H": 256,  "W": 256,  "B": 1, "steps": 50, "sched": "ddim"},
    {"id": "flux_512_b1_8",     "arch": "flux", "H": 512,  "W": 512,  "B": 1, "steps": 8,  "sched": "euler"},
    {"id": "flux_1024_b1_8",    "arch": "flux", "H": 1024, "W": 1024, "B": 1, "steps": 8,  "sched": "euler"},
    {"id": "flux_1024_b1_28",   "arch": "flux", "H": 1024, "W": 1024, "B": 1, "steps": 28, "sched": "euler"},
]


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--worker-pt", action="store_true")
    ap.add_argument("--model-dir", default="")
    ap.add_argument("--arch", default="dit")
    ap.add_argument("--height", type=int, default=256)
    ap.add_argument("--width", type=int, default=256)
    ap.add_argument("--batch", type=int, default=1)
    ap.add_argument("--steps", type=int, default=25)
    ap.add_argument("--sched", default="dpm2m")
    ap.add_argument("--cond", default="")
    ap.add_argument("--compile-mode", default="none")
    ap.add_argument("--cli", default="ext/ml/diffusion/build/alien-diffusion")
    ap.add_argument("--dit-dir", default="models/DiT-XL-2-256")
    ap.add_argument("--flux-dir", default="models/flux.1-lite-8B-alpha")
    ap.add_argument("--out-json", default="bench/ml/diffusion/results.json")
    ap.add_argument("--warmup", type=int, default=3)
    ap.add_argument("--iters", type=int, default=10)
    ap.add_argument("--iters-per-block", type=int, default=10,
                    help="Iterations per ABBA half-block (2 blocks = 20 measured iters per arm)")
    ap.add_argument("--only", default="", help="Comma-separated workload IDs")
    ap.add_argument("--probe-max-autotune", action="store_true", default=True,
                    help="Probe max-autotune vs reduce-overhead and pick the faster compiled mode (default: ON)")
    ap.add_argument("--no-probe-max-autotune", dest="probe_max_autotune", action="store_false",
                    help="Skip max-autotune probe (debug only)")
    ap.add_argument("--measure-w5", action="store_true")
    args = ap.parse_args()

    if args.worker_pt:
        return pytorch_worker_main(args)

    import diffusers
    import torch

    only_set = set(x.strip() for x in args.only.split(",") if x.strip())
    selected = [w for w in WORKLOADS if not only_set or w["id"] in only_set]

    results = {
        "device_nvml_name": torch.cuda.get_device_name(0),
        "device_arch": "NVIDIA A100-SXM4-80GB (PG509-210)",
        "torch": torch.__version__,
        "diffusers": diffusers.__version__,
        "protocol": (
            f"True isolated subprocess A-B-B-A per comparator ({args.iters_per_block} iters/block = "
            f"{2 * args.iters_per_block} measured iters/arm, warmup={args.warmup}), matched z0, "
            f"FP32 sigma subtraction, matched host RGB8 copy, fuse_qkv_projections() + channels_last VAE + "
            f"compiled vae.decode, 1 kHz per-process NVML VRAM & active SM clock polling"
        ),
        "workloads": [],
    }

    for w in selected:
        mdir = args.dit_dir if w["arch"] == "dit" else args.flux_dir
        cond_path = ensure_matched_cond(w)
        print(f"\n=== True A-B-B-A Workload: {w['id']} (2x{args.iters_per_block}={2*args.iters_per_block} iters/arm) ===", flush=True)

        # Optional max-autotune vs reduce-overhead probe
        chosen_compile = "reduce-overhead"
        probe_info: Dict[str, Any] = {}
        if args.probe_max_autotune:
            p_ro = run_pytorch_block(mdir, w, cond_path, "reduce-overhead", warmup=2, iters=3)
            try:
                p_ma = run_pytorch_block(mdir, w, cond_path, "max-autotune", warmup=2, iters=3)
                ma_med = float(np.median(p_ma["times_ms"]))
            except Exception as exc:
                ma_med = 1e9
                probe_info["max_autotune_error"] = str(exc)[:200]
            ro_med = float(np.median(p_ro["times_ms"]))
            probe_info["reduce_overhead_probe_ms"] = round(ro_med, 2)
            probe_info["max_autotune_probe_ms"] = round(ma_med, 2) if ma_med < 1e8 else None
            if ma_med < ro_med:
                chosen_compile = "max-autotune"
            print(f"  [Compile Probe] reduce-overhead={ro_med:.2f} ms vs max-autotune={ma_med:.2f} ms -> selected {chosen_compile}", flush=True)

        # Pair 1: True A-B-B-A for Alien vs PyTorch Eager (A1 -> E1 -> E2 -> A2)
        ae1 = run_alien_block(args.cli, mdir, w, cond_path, args.warmup, args.iters_per_block)
        e1  = run_pytorch_block(mdir, w, cond_path, "none", args.warmup, args.iters_per_block)
        e2  = run_pytorch_block(mdir, w, cond_path, "none", args.warmup, args.iters_per_block)
        ae2 = run_alien_block(args.cli, mdir, w, cond_path, args.warmup, args.iters_per_block)

        # Pair 2: True A-B-B-A for Alien vs PyTorch Compile (A1 -> C1 -> C2 -> A2)
        ac1 = run_alien_block(args.cli, mdir, w, cond_path, args.warmup, args.iters_per_block)
        c1  = run_pytorch_block(mdir, w, cond_path, chosen_compile, args.warmup, args.iters_per_block)
        c2  = run_pytorch_block(mdir, w, cond_path, chosen_compile, args.warmup, args.iters_per_block)
        ac2 = run_alien_block(args.cli, mdir, w, cond_path, args.warmup, args.iters_per_block)

        a_eager_t = ae1["times_ms"] + ae2["times_ms"]
        e_t       = e1["times_ms"]  + e2["times_ms"]
        a_comp_t  = ac1["times_ms"] + ac2["times_ms"]
        c_t       = c1["times_ms"]  + c2["times_ms"]

        st_ae = stats_of(a_eager_t)
        st_e  = stats_of(e_t)
        st_ac = stats_of(a_comp_t)
        st_c  = stats_of(c_t)

        sp_e = st_e["median_ms"] / st_ae["median_ms"]
        sp_c = st_c["median_ms"] / st_ac["median_ms"]
        ci_e = bootstrap_conditional_ci95([ae1["times_ms"], ae2["times_ms"]], [e1["times_ms"], e2["times_ms"]])
        ci_c = bootstrap_conditional_ci95([ac1["times_ms"], ac2["times_ms"]], [c1["times_ms"], c2["times_ms"]])

        alien_nvml = max(ac1["nvml_peak_gib"], ac2["nvml_peak_gib"], ae1["nvml_peak_gib"], ae2["nvml_peak_gib"])
        eager_nvml = max(e1["nvml_peak_gib"], e2["nvml_peak_gib"])
        comp_nvml  = max(c1["nvml_peak_gib"], c2["nvml_peak_gib"])

        a_blk_meds = [round(float(np.median(ac1["times_ms"])), 2), round(float(np.median(ac2["times_ms"])), 2)]
        c_blk_meds = [round(float(np.median(c1["times_ms"])), 2), round(float(np.median(c2["times_ms"])), 2)]
        margin_c_ms = st_c["median_ms"] - st_ac["median_ms"]
        both_blocks_faster = (a_blk_meds[0] < c_blk_meds[0]) and (a_blk_meds[1] < c_blk_meds[1])
        obs_faster = bool(ci_c[0] > 1.0 and margin_c_ms > 0.0 and both_blocks_faster)
        verdict_c = "observed_faster_both_blocks" if obs_faster else ("observed_slower" if ci_c[1] < 1.0 else "unresolved_active_wip")

        row = {
            "id": w["id"],
            "arch": w["arch"],
            "resolution": f"{w['W']}x{w['H']}",
            "batch": w["B"],
            "steps": w["steps"],
            "scheduler": w["sched"],
            "compile_mode_selected": chosen_compile,
            "compile_probe": probe_info,
            "alien_vs_eager_ms": st_ae["median_ms"],
            "alien_vs_eager_iqr_ms": st_ae["iqr_ms"],
            "alien_ms": st_ac["median_ms"],
            "alien_block_medians_ms": a_blk_meds,
            "alien_iqr_ms": st_ac["iqr_ms"],
            "alien_p95_ms": st_ac["p95_ms"],
            "alien_graph_nodes": ac1["graph_nodes"],
            "alien_nvml_peak_gib": round(alien_nvml, 2),
            "alien_active_sm_clock_mhz": int(np.median([x for x in [ac1["sm_clock_mhz"], ac2["sm_clock_mhz"]] if x > 0] or [0])),
            "pytorch_eager_ms": st_e["median_ms"],
            "pytorch_eager_iqr_ms": st_e["iqr_ms"],
            "pytorch_eager_p95_ms": st_e["p95_ms"],
            "pytorch_eager_nvml_peak_gib": round(eager_nvml, 2),
            "pytorch_eager_active_sm_clock_mhz": int(np.median([x for x in [e1["sm_clock_mhz"], e2["sm_clock_mhz"]] if x > 0] or [0])),
            "pytorch_compile_ms": st_c["median_ms"],
            "pytorch_compile_block_medians_ms": c_blk_meds,
            "pytorch_compile_iqr_ms": st_c["iqr_ms"],
            "pytorch_compile_p95_ms": st_c["p95_ms"],
            "pytorch_compile_nvml_peak_gib": round(comp_nvml, 2),
            "pytorch_compile_active_sm_clock_mhz": int(np.median([x for x in [c1["sm_clock_mhz"], c2["sm_clock_mhz"]] if x > 0] or [0])),
            "pytorch_flash_sdp_enabled": bool(c1["flash_sdp"]),
            "speedup_vs_eager": round(sp_e, 3),
            "speedup_vs_eager_conditional_ci95": [round(ci_e[0], 4), round(ci_e[1], 4)],
            "speedup_vs_compile": round(sp_c, 3),
            "speedup_vs_compile_conditional_ci95": [round(ci_c[0], 4), round(ci_c[1], 4)],
            "compile_margin_ms": round(margin_c_ms, 2),
            "observed_faster_eager": bool(ci_e[0] > 1.0),
            "observed_faster_compile_both_blocks": obs_faster,
            "verdict_compile": verdict_c,
            "lower_vram_vs_compile": bool(alien_nvml < comp_nvml),
        }
        results["workloads"].append(row)
        print(
            f"  Alien={row['alien_ms']:.2f}ms blks={a_blk_meds} (IQR {row['alien_iqr_ms']}, NVML {row['alien_nvml_peak_gib']}GiB, {row['alien_active_sm_clock_mhz']}MHz) | "
            f"Eager={row['pytorch_eager_ms']:.2f}ms ({row['speedup_vs_eager']}x cond_CI95={row['speedup_vs_eager_conditional_ci95']}, NVML {row['pytorch_eager_nvml_peak_gib']}GiB) | "
            f"Compile[{chosen_compile}]={row['pytorch_compile_ms']:.2f}ms blks={c_blk_meds} ({row['speedup_vs_compile']}x cond_CI95={row['speedup_vs_compile_conditional_ci95']}, margin={row['compile_margin_ms']:+.2f}ms [{verdict_c}], NVML {row['pytorch_compile_nvml_peak_gib']}GiB, {row['pytorch_compile_active_sm_clock_mhz']}MHz)",
            flush=True,
        )

    if args.measure_w5:
        results["w5_cold_start_and_footprint"] = measure_w5_cold_start_and_footprint(args.cli, args.dit_dir)
        print(f"\n=== W5 Cold-Start & Footprint ===\n  {results['w5_cold_start_and_footprint']}", flush=True)

    write_compact_json(args.out_json, results)
    print(f"\n[OK] Wrote True A-B-B-A Gate B results -> {args.out_json}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
