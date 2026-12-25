#!/usr/bin/env python3
"""Minimal PyTorch/Diffusers rival worker and 1 kHz NVML helper for bench_abba.aln.

All A-B-B-A orchestration, CLI validation, linear-time stats, SplitMix64 bootstrap
CI95, Alien output parsing, ldd/inode footprint accounting, page-cache prewarming,
W5 timing, and atomic JSON publication live in Pure Alien (bench_abba_core.aln + bench_abba.aln).
"""
import argparse, ctypes as C, importlib.metadata as im, json, os, re, statistics, subprocess, sys, threading, time


class NvmlProc(C.Structure):
    _fields_ = [("pid", C.c_uint), ("usedGpuMemory", C.c_ulonglong),
                ("gpuInstanceId", C.c_uint), ("computeInstanceId", C.c_uint)]


class NvmlSampler1kHz:
    """1 kHz per-process GPU VRAM and active SM clock sampler via libnvidia-ml.so.1."""

    def __init__(self, target_pid: int):
        vis = os.environ.get("CUDA_VISIBLE_DEVICES", "0").split(",")[0].strip()
        self.target_pid, self.peak_pid_bytes, self.clocks, self.samples = target_pid, 0, [], 0
        self._stop, self._nvml, self._handle = threading.Event(), None, C.c_void_p()
        try:
            nvml = C.CDLL("libnvidia-ml.so.1")
            if nvml.nvmlInit_v2() == 0:
                nvml.nvmlDeviceGetHandleByIndex_v2.argtypes = [C.c_uint, C.POINTER(C.c_void_p)]
                nvml.nvmlDeviceGetClockInfo.argtypes = [C.c_void_p, C.c_int, C.POINTER(C.c_uint)]
                nvml.nvmlDeviceGetComputeRunningProcesses_v3.argtypes = [C.c_void_p, C.POINTER(C.c_uint), C.POINTER(NvmlProc)]
                if nvml.nvmlDeviceGetHandleByIndex_v2(int(vis) if vis.isdigit() else 0, C.byref(self._handle)) == 0:
                    self._nvml = nvml
        except Exception:
            self._nvml = None
        self._th = threading.Thread(target=self._run, daemon=True)
        self._th.start()

    def _run(self) -> None:
        if self._nvml is None:
            return
        buf, cnt, clk = (NvmlProc * 64)(), C.c_uint(64), C.c_uint(0)
        while not self._stop.is_set():
            cnt.value = 64
            if self._nvml.nvmlDeviceGetComputeRunningProcesses_v3(self._handle, C.byref(cnt), buf) == 0:
                for i in range(min(cnt.value, 64)):
                    m = int(buf[i].usedGpuMemory)
                    if m < (1 << 60) and int(buf[i].pid) == self.target_pid:
                        self.peak_pid_bytes = max(self.peak_pid_bytes, m)
            if self._nvml.nvmlDeviceGetClockInfo(self._handle, 1, C.byref(clk)) == 0 and int(clk.value) > 400:
                self.clocks.append(int(clk.value))
            self.samples += 1
            self._stop.wait(0.001)

    def stop(self, strict: bool = True) -> dict:
        self._stop.set()
        self._th.join(timeout=2.0)
        if self._nvml is not None:
            try:
                self._nvml.nvmlShutdown()
            except Exception:
                pass
        if strict and self.peak_pid_bytes <= 0:
            raise RuntimeError(f"NVML 1 kHz sampler missed PID {self.target_pid} (samples={self.samples})")
        med = int(statistics.median(self.clocks)) if self.clocks else 0
        return {"nvml_peak_gib": self.peak_pid_bytes / (1024.0 ** 3), "sm_clock_mhz": med, "nvml_samples": self.samples}


def pytorch_worker_main(args) -> int:
    import numpy as np, torch
    from diffusers import (
        AutoencoderKL, DDIMScheduler, DiTPipeline,
        DPMSolverMultistepScheduler, FlowMatchEulerDiscreteScheduler, FluxTransformer2DModel,
    )
    from safetensors.torch import load_file

    def prep(tf, vae):
        try:
            tf.fuse_qkv_projections()
        except Exception:
            pass
        vae = vae.to(memory_format=torch.channels_last)
        if args.compile_mode != "none":
            tf = torch.compile(tf, mode=args.compile_mode)
            vae.decode = torch.compile(vae.decode, mode=args.compile_mode)
        return tf, vae, args.compile_mode != "none"

    def decode_rgb8(vae, lat_in):
        dec = vae.decode(lat_in.to(torch.bfloat16)).sample
        return ((dec * 0.5 + 0.5).clamp(0, 1).float() * 255.0).round().to(torch.uint8).permute(0, 2, 3, 1).contiguous().cpu()

    torch.backends.cuda.matmul.allow_tf32 = torch.backends.cudnn.allow_tf32 = torch.backends.cudnn.benchmark = True
    B, H, W, steps = args.batch, args.height, args.width, args.steps
    cond = load_file(args.cond)

    if args.arch == "dit":
        pipe = DiTPipeline.from_pretrained(args.model_dir, torch_dtype=torch.bfloat16).to("cuda")
        pipe.scheduler = (
            DDIMScheduler(num_train_timesteps=1000, beta_start=0.0001, beta_end=0.02, beta_schedule="linear",
                          clip_sample=False, set_alpha_to_one=True, steps_offset=0, timestep_spacing="leading")
            if args.sched == "ddim" else DPMSolverMultistepScheduler.from_config(pipe.scheduler.config)
        )
        tf, vae, compile_ok = prep(pipe.transformer, pipe.vae)
        z0 = cond["z0"].to("cuda", dtype=torch.bfloat16)
        cls_t = torch.tensor([207] * B + [1000] * B, device="cuda", dtype=torch.long)
        pipe.scheduler.set_timesteps(steps)
        ts_gpu = [t.expand(2 * B).to("cuda") for t in pipe.scheduler.timesteps]
        ts_cpu, inv_scale = list(pipe.scheduler.timesteps), 1.0 / pipe.vae.config.scaling_factor

        def run_once():
            lat = z0.clone()
            pipe.scheduler.set_timesteps(steps)
            for idx, t in enumerate(ts_cpu):
                out = tf(torch.cat([lat, lat], dim=0), timestep=ts_gpu[idx], class_labels=cls_t).sample.float()
                ec, eu = out[:, :4].chunk(2, dim=0)
                lat = pipe.scheduler.step(eu + 4.0 * (ec - eu), t, lat.float()).prev_sample.to(torch.bfloat16)
            return decode_rgb8(vae, lat * inv_scale)
    else:
        tf = FluxTransformer2DModel.from_pretrained(args.model_dir, subfolder="transformer", torch_dtype=torch.bfloat16).to("cuda")
        vae = AutoencoderKL.from_pretrained(args.model_dir, subfolder="vae", torch_dtype=torch.bfloat16).to("cuda")
        tf, vae, compile_ok = prep(tf, vae)
        h_lat, w_lat = H // 8, W // 8
        h_p, w_p = h_lat // 2, w_lat // 2
        z0 = cond["z0"].to("cuda", dtype=torch.bfloat16)
        pe, pl = cond["prompt_embeds"].to("cuda", dtype=torch.bfloat16), cond["pooled_prompt_embeds"].to("cuda", dtype=torch.bfloat16)
        txt_ids = torch.zeros((512, 3), device="cuda", dtype=torch.bfloat16)
        img_ids = torch.zeros((h_p, w_p, 3), device="cuda", dtype=torch.bfloat16)
        img_ids[..., 1], img_ids[..., 2] = torch.arange(h_p, device="cuda")[:, None], torch.arange(w_p, device="cuda")[None, :]
        img_ids, guid = img_ids.reshape(h_p * w_p, 3), torch.tensor([3.5] * B, device="cuda", dtype=torch.bfloat16)
        sched = FlowMatchEulerDiscreteScheduler.from_pretrained(args.model_dir, subfolder="scheduler")
        c = sched.config
        mu = ((float(c.max_shift) - float(c.base_shift)) / (float(c.max_image_seq_len) - float(c.base_image_seq_len))) * (
            float(h_p * w_p) - float(c.base_image_seq_len)) + float(c.base_shift)
        sched.set_timesteps(steps, device="cuda", sigmas=np.linspace(1.0, 1.0 / float(steps), steps).tolist(), mu=mu)
        ts_list = [(sched.timesteps[i].to(torch.bfloat16) / 1000.0).expand(B) for i in range(steps)]
        inv_scale, shift_f = 1.0 / vae.config.scaling_factor, vae.config.shift_factor

        def run_once():
            sched._step_index = 0
            lat = z0.clone()
            for i in range(steps):
                zp = lat.view(B, 16, h_p, 2, w_p, 2).permute(0, 2, 4, 1, 3, 5).reshape(B, h_p * w_p, 64)
                out = tf(hidden_states=zp, encoder_hidden_states=pe, pooled_projections=pl,
                         timestep=ts_list[i], guidance=guid, img_ids=img_ids, txt_ids=txt_ids).sample
                v = out.view(B, h_p, w_p, 16, 2, 2).permute(0, 3, 1, 4, 2, 5).reshape(B, 16, h_lat, w_lat)
                lat = sched.step(v, sched.timesteps[i], lat, return_dict=False)[0]
            return decode_rgb8(vae, (lat.float() * inv_scale) + shift_f)

    with torch.no_grad():
        for _ in range(args.warmup):
            run_once()
        torch.cuda.synchronize()
        times = []
        for _ in range(args.iters):
            t0 = time.perf_counter()
            run_once()
            torch.cuda.synchronize()
            times.append((time.perf_counter() - t0) * 1000.0)
    print("PT_WORKER_JSON=" + json.dumps({
        "times_ms": times, "compile_mode": args.compile_mode, "compile_ok": compile_ok,
        "torch_peak_gib": float(torch.cuda.max_memory_allocated()) / (1024.0 ** 3),
        "flash_sdp": bool(torch.backends.cuda.flash_sdp_enabled()),
    }))
    return 0


def w5_pt_footprint_main() -> int:
    import diffusers, torch, transformers  # noqa: F401
    from packaging.markers import Marker
    _ = torch.zeros(1, device="cuda") + 1.0
    torch.cuda.synchronize()
    queue, attempted, resolved, pkg_files = ["torch", "diffusers", "transformers"], set(), set(), []
    while queue:
        pkg = queue.pop(0).lower().replace("_", "-")
        if pkg in attempted or pkg.startswith("nvidia-"):
            continue
        attempted.add(pkg)
        try:
            dist = im.distribution(pkg)
        except im.PackageNotFoundError:
            continue
        resolved.add(pkg)
        pkg_files.extend(p for f in (dist.files or []) if "/nvidia/" not in (p := str(dist.locate_file(f))))
        for req in (dist.requires or []):
            head, ms = req.split(";", 1) if ";" in req else (req, "")
            if not ms or Marker(ms.strip()).evaluate({"extra": ""}):
                name = re.split(r"[\s(<>=!~\[]", head.strip())[0]
                if name:
                    queue.append(name)
    with open("/proc/self/maps", encoding="utf-8") as mf:
        cuda_files = sorted({
            parts[-1] for ln in mf for parts in (ln.strip().split(),)
            if len(parts) >= 6 and parts[-1].startswith("/")
            and not os.path.basename(parts[-1]).startswith(("libcuda.so", "libnvidia-"))
            and ("/nvidia/" in parts[-1] or os.path.basename(parts[-1]).startswith(("libcu", "libnv", "libnccl")))
        })
    print("PT_W5_PATHS_JSON=" + json.dumps({"exe": sys.executable, "pkg_files": pkg_files, "cuda_files": cuda_files, "pkg_count": len(resolved)}))
    return 0


def main() -> int:
    ap = argparse.ArgumentParser(description="PyTorch/Diffusers rival worker for bench_abba.aln")
    ap.add_argument("--worker-pt", "--pytorch-worker", dest="worker_pt", action="store_true")
    for flag in ("--worker-info", "--make-cond", "--w5-pt-footprint", "--w5-pt-cold", "--nvml-sample"):
        ap.add_argument(flag, action="store_true")
    for flag, dflt in (("--model-dir", ""), ("--arch", "dit"), ("--sched", "dpm2m"), ("--cond", ""), ("--compile-mode", "none"), ("--out-png", "")):
        ap.add_argument(flag, default=dflt)
    for flag, dflt in (("--height", 256), ("--width", 256), ("--batch", 1), ("--steps", 25), ("--warmup", 3), ("--iters", 10)):
        ap.add_argument(flag, type=int, default=dflt)
    args, extra = ap.parse_known_args()
    if args.nvml_sample:
        cmd = extra[1:] if extra and extra[0] == "--" else extra
        if not cmd:
            raise RuntimeError("--nvml-sample requires a target command")
        proc = subprocess.Popen(cmd)
        sampler = NvmlSampler1kHz(proc.pid)
        rc = proc.wait()
        if rc != 0:
            sampler.stop(strict=False)
            return rc
        print("\nNVML_SAMPLE_JSON=" + json.dumps(sampler.stop()), flush=True)
        return 0
    if extra:
        ap.error(f"unrecognized arguments: {' '.join(extra)}")
    if args.worker_pt:
        return pytorch_worker_main(args)
    if args.w5_pt_footprint:
        return w5_pt_footprint_main()
    if args.worker_info:
        import diffusers, torch
        print("PT_INFO_JSON=" + json.dumps({"device_nvml_name": torch.cuda.get_device_name(0), "torch": torch.__version__, "diffusers": diffusers.__version__}))
        return 0
    if args.make_cond:
        import torch
        from safetensors.torch import save_file
        g, B, H, W = torch.Generator(device="cpu").manual_seed(42), args.batch, args.height, args.width
        save_file({"z0": torch.randn((B, 4, H // 8, W // 8), generator=g, dtype=torch.float32), "class_ids": torch.full((B,), 207, dtype=torch.int32)} if args.arch == "dit" else
                  {"z0": torch.randn((B, 16, H // 8, W // 8), generator=g, dtype=torch.float32), "prompt_embeds": torch.randn((B, 512, 4096), generator=g, dtype=torch.bfloat16) * 0.1,
                   "pooled_prompt_embeds": torch.randn((B, 768), generator=g, dtype=torch.bfloat16) * 0.1}, args.cond)
        return 0
    if args.w5_pt_cold:
        import torch
        from diffusers import DiTPipeline, DPMSolverMultistepScheduler
        pipe = DiTPipeline.from_pretrained(args.model_dir, torch_dtype=torch.bfloat16).to("cuda")
        pipe.scheduler = DPMSolverMultistepScheduler.from_config(pipe.scheduler.config)
        if args.compile_mode != "none":
            pipe.transformer, pipe.vae.decode = torch.compile(pipe.transformer, mode=args.compile_mode), torch.compile(pipe.vae.decode, mode=args.compile_mode)
        pipe(class_labels=[207], num_inference_steps=25).images[0].save(args.out_png)
        torch.cuda.synchronize()
        return 0
    sys.stderr.write("Use Pure Alien runner: bench/ml/diffusion/bench_abba.aln\n")
    return 2


if __name__ == "__main__":
    raise SystemExit(main())
