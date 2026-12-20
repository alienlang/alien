#!/usr/bin/env python3
"""
bench_whisper_v3_e2e.py -- Live End-to-End 1.55B Whisper-large-v3 Qualification & Benchmark Suite.
Runs on exclusive A100 (sm_80) and H100 (sm_90a) GPUs:
  1. Seeded 1.55B parity checks vs HuggingFace transformers WhisperForConditionalGeneration:
     - Exact 64/64 Greedy token match on precomputed mel features and raw 16 kHz PCM
     - Realized 64-token zero-EOT Beam=5 trace validation with HF cumulative-score diagnostic
  2. Gate B counterbalanced A-B-B-A paired benchmarks with block-paired bootstrap
     10,000 resamples, 95% CIs, practical-margin null H0: R <= 1.02, and Holm-Bonferroni
     (alpha = 0.05) across W1 (B=1 beam=1), W2 (B=1 beam=5), W3 (B=8 beam=1),
     and W4 (B=32 beam=1 on >= 60 GiB GPUs) against:
       - PyTorch Eager (HF WhisperForConditionalGeneration FP16 SDPA)
       - CTranslate2 (faster-whisper backend, FP16)
(Post-READY zero-allocation Gate Z is verified separately by the dedicated Gate Z binary.)
"""
import ctypes
import json
import math
import os
import random
import shutil
import signal
import statistics
import subprocess
import sys
import tempfile
import threading
import time

# Loaded inside run_suite()'s try/finally reporting boundary so even missing dependencies emit structured JSON!
np = None
torch = None

# --- Exact C11 ABI ctypes mirror ---
class AgBufSpan(ctypes.Structure):
    _fields_ = [("ptr", ctypes.c_void_p), ("bytes", ctypes.c_uint64)]

class AudioArenaPlan(ctypes.Structure):
    _fields_ = [("words", ctypes.c_uint64 * 32)]

class AgConfig(ctypes.Structure):
    _fields_ = [
        ("abi_version", ctypes.c_uint32), ("device_id", ctypes.c_uint32),
        ("max_batch", ctypes.c_uint32), ("max_beams", ctypes.c_uint32),
        ("max_prompt_tokens", ctypes.c_uint32), ("max_new_tokens", ctypes.c_uint32),
        ("max_mel_frames", ctypes.c_uint32), ("max_source_pos", ctypes.c_uint32),
        ("max_target_pos", ctypes.c_uint32), ("vocab_size", ctypes.c_uint32),
        ("option_flags", ctypes.c_uint32), ("burst_k", ctypes.c_uint32),
        ("max_device_quarantine_bytes", ctypes.c_uint64), ("reserved0", ctypes.c_uint64),
    ]

class AgModelLoadReq(ctypes.Structure):
    _fields_ = [
        ("abi_version", ctypes.c_uint32), ("load_flags", ctypes.c_uint32),
        ("safetensors_path_utf8", AgBufSpan), ("suppress_token_ids_i32", AgBufSpan),
        ("expected_model_sha256", ctypes.c_uint8 * 32),
        ("reserved0", ctypes.c_uint32), ("reserved1", ctypes.c_uint32),
    ]

class AgTranscribeReq(ctypes.Structure):
    _fields_ = [
        ("abi_version", ctypes.c_uint32), ("batch_size", ctypes.c_uint32),
        ("pcm_f32", AgBufSpan), ("pcm_sample_lens_u32", AgBufSpan),
        ("prompt_tokens_i32", AgBufSpan),
        ("prompt_len", ctypes.c_uint32), ("max_new_tokens", ctypes.c_uint32),
        ("beam_size", ctypes.c_uint32), ("decode_flags", ctypes.c_uint32),
        ("early_stopping_mode", ctypes.c_uint32), ("max_initial_timestamp_index", ctypes.c_uint32),
        ("length_penalty", ctypes.c_float), ("m_global", ctypes.c_float),
        ("total_samples", ctypes.c_uint64), ("seek_frame", ctypes.c_uint64),
        ("chunk_samples", ctypes.c_uint32), ("left_halo_samples", ctypes.c_uint32),
        ("right_halo_samples", ctypes.c_uint32), ("reserved0", ctypes.c_uint32),
    ]

class AgFeatureBenchReq(ctypes.Structure):
    _fields_ = [
        ("abi_version", ctypes.c_uint32), ("batch_size", ctypes.c_uint32),
        ("features_f16", AgBufSpan), ("prompt_tokens_i32", AgBufSpan),
        ("prompt_len", ctypes.c_uint32), ("max_new_tokens", ctypes.c_uint32),
        ("beam_size", ctypes.c_uint32), ("decode_flags", ctypes.c_uint32),
        ("early_stopping_mode", ctypes.c_uint32), ("max_initial_timestamp_index", ctypes.c_uint32),
        ("length_penalty", ctypes.c_float), ("reserved0", ctypes.c_uint32),
        ("reserved1", ctypes.c_uint64),
    ]

class AgTranscribeOut(ctypes.Structure):
    _fields_ = [
        ("abi_version", ctypes.c_uint32), ("out_flags", ctypes.c_uint32),
        ("token_ids_i32", AgBufSpan), ("token_lens_u32", AgBufSpan),
        ("row_status_i32", AgBufSpan), ("seq_scores_f32", AgBufSpan),
        ("model_gen_used", ctypes.c_uint64),
    ]

class AgError(ctypes.Structure):
    _fields_ = [
        ("abi_version", ctypes.c_uint32), ("code", ctypes.c_int32),
        ("error_class", ctypes.c_uint32), ("dma_disposition", ctypes.c_uint32),
        ("caller_ctx_restored", ctypes.c_uint32), ("cuda_error", ctypes.c_int32),
        ("detail_u64", ctypes.c_uint64), ("message", ctypes.c_char * 128),
    ]

HF_SUPPRESS_88 = [
    1, 2, 7, 8, 9, 10, 14, 25, 26, 27, 28, 29, 31, 58, 59, 60, 61, 62, 63,
    90, 91, 92, 93, 359, 503, 522, 542, 873, 893, 902, 918, 922, 931, 1350,
    1853, 1982, 2460, 2627, 3246, 3253, 3268, 3536, 3846, 3961, 4183, 4667,
    6585, 6647, 7273, 9061, 9383, 10428, 10929, 11938, 12033, 12331, 12562,
    13793, 14157, 14635, 15265, 15618, 16553, 16604, 18362, 18956, 20075,
    21675, 22520, 26130, 26161, 26435, 28279, 29464, 31650, 32302, 32470,
    36865, 42863, 47425, 49870, 50254, 50258, 50359, 50360, 50361, 50362, 50363,
]


def paired_bootstrap_ratio(t_base, t_alien, n_boot=10000, seed=42):
    rng = np.random.default_rng(seed)
    tb = np.asarray(t_base, dtype=np.float64)
    ta = np.asarray(t_alien, dtype=np.float64)
    n = len(tb)
    # Unified estimand: median of paired block ratios r_i = base_i / alien_i (ABBA block pairs).
    # - Point estimate: median(r_i)
    # - 95% CI: 10,000-resample block-paired bootstrap of median(r_i)
    # - Calibrated distribution-free exact one-sided paired sign test for H0: median(r_i) <= 1.02
    #   (zero symmetry assumption: P(Binomial(n, 0.5) >= k) where k = #{i : r_i > 1.02}).
    pair_ratios = tb / ta
    idx = rng.integers(0, n, size=(n_boot, n))
    boot_med_ratios = np.median(pair_ratios[idx], axis=1)
    ci_lo, ci_hi = np.percentile(boot_med_ratios, [2.5, 97.5])
    k_gt = int(np.sum(pair_ratios > 1.02))
    p_null_102 = sum(math.comb(n, j) for j in range(k_gt, n + 1)) * (0.5 ** n)
    p95_b = np.percentile(tb[idx], 95, axis=1)
    p95_a = np.percentile(ta[idx], 95, axis=1)
    p95_ratios = p95_b / p95_a
    p95_lo, p95_hi = np.percentile(p95_ratios, [2.5, 97.5])
    return {
        "n_blocks": n,
        "block_design": "4_call_ABBA_block_mean_pair",
        "base_med_ms": float(np.median(tb)),
        "alien_med_ms": float(np.median(ta)),
        "ratio_med": float(np.median(pair_ratios)),
        "ci95_med": [float(ci_lo), float(ci_hi)],
        "p_val_vs_102": float(p_null_102),
        "p_val_method": "exact_one_sided_paired_sign_test_median_ratio_gt_1.02",
        "base_p95_ms": float(np.percentile(tb, 95)),
        "alien_p95_ms": float(np.percentile(ta, 95)),
        "ratio_p95": float(np.percentile(tb, 95) / np.percentile(ta, 95)),
        "ci95_p95": [float(p95_lo), float(p95_hi)],
    }


def make_synthetic_speech_pcm(n_samples, seed=0):
    rng = np.random.default_rng(seed)
    t = np.arange(n_samples, dtype=np.float32) / 16000.0
    sig = (0.25 * np.sin(2.0 * math.pi * 220.0 * t) +
           0.18 * np.sin(2.0 * math.pi * 660.0 * t + 0.5) +
           0.12 * np.sin(2.0 * math.pi * 1760.0 * t + 1.1) +
           0.05 * rng.standard_normal(n_samples).astype(np.float32))
    return np.ascontiguousarray(sig, dtype=np.float32)


def build_whisper_v3_checkpoint(tmp_dir):
    """Build an exact 1.55B Whisper-large-v3 FP16 model + safetensors file shared across all engines."""
    from transformers import WhisperConfig, WhisperForConditionalGeneration
    from safetensors.torch import save_file

    cfg = WhisperConfig(
        vocab_size=51866,
        num_mel_bins=128,
        encoder_layers=32,
        encoder_attention_heads=20,
        encoder_ffn_dim=5120,
        decoder_layers=32,
        decoder_attention_heads=20,
        decoder_ffn_dim=5120,
        d_model=1280,
        max_source_positions=1500,
        max_target_positions=448,
        activation_function="gelu",
        pad_token_id=50257,
        bos_token_id=50257,
        eos_token_id=50257,
        decoder_start_token_id=50258,
        suppress_tokens=HF_SUPPRESS_88,
        begin_suppress_tokens=[220, 50257],
    )
    torch.manual_seed(12345)
    model = WhisperForConditionalGeneration(cfg).to(dtype=torch.float16)
    model.eval()

    # Save exact 1,259-tensor F16 Safetensors (matching openai/whisper-large-v3 schema!)
    sd = {k: v.contiguous().cpu() for k, v in model.state_dict().items() if k != "proj_out.weight"}
    st_path = os.path.join(tmp_dir, "model.safetensors")
    save_file(sd, st_path)
    return cfg, model.cuda(), st_path


class AlienAudioEngine:
    def __init__(self, so_path, max_batch, max_beams, max_new=64, burst_k=4):
        self.lib = ctypes.CDLL(so_path)
        self.lib.ag_plan_compute.argtypes = [ctypes.POINTER(AgConfig), ctypes.POINTER(AudioArenaPlan), ctypes.POINTER(AgError)]
        self.lib.ag_plan_compute.restype = ctypes.c_int32
        self.lib.ag_engine_create.argtypes = [ctypes.POINTER(AgConfig), ctypes.POINTER(AudioArenaPlan), ctypes.POINTER(ctypes.c_void_p), ctypes.POINTER(AgError)]
        self.lib.ag_engine_create.restype = ctypes.c_int32
        self.lib.ag_engine_destroy.argtypes = [ctypes.c_void_p, ctypes.POINTER(AgError)]
        self.lib.ag_engine_destroy.restype = ctypes.c_int32
        self.lib.ag_engine_load_model.argtypes = [ctypes.c_void_p, ctypes.POINTER(AgModelLoadReq), ctypes.POINTER(AgError)]
        self.lib.ag_engine_load_model.restype = ctypes.c_int32
        self.lib.ag_engine_transcribe.argtypes = [ctypes.c_void_p, ctypes.POINTER(AgTranscribeReq), ctypes.POINTER(AgTranscribeOut), ctypes.POINTER(AgError)]
        self.lib.ag_engine_transcribe.restype = ctypes.c_int32
        self.lib.ag_engine_transcribe_features_bench.argtypes = [ctypes.c_void_p, ctypes.POINTER(AgFeatureBenchReq), ctypes.POINTER(AgTranscribeOut), ctypes.POINTER(AgError)]
        self.lib.ag_engine_transcribe_features_bench.restype = ctypes.c_int32

        self.cfg = AgConfig(1, 0, max_batch, max_beams, 224, max_new, 3000, 1500, 448, 51866, 0, burst_k, 0, 0)
        self.plan = AudioArenaPlan()
        self.err = AgError()
        self.eng = ctypes.c_void_p(0)

    def open(self):
        # Called AFTER the caller stores this AlienAudioEngine in eng / eng32 so even an interrupt
        # right after native ag_engine_create writes self.eng is still cleaned up in finally:!
        rc = self.lib.ag_plan_compute(ctypes.byref(self.cfg), ctypes.byref(self.plan), ctypes.byref(self.err))
        if rc != 0:
            raise RuntimeError(f"plan failed: {rc} {self.err.message}")
        rc = self.lib.ag_engine_create(ctypes.byref(self.cfg), ctypes.byref(self.plan), ctypes.byref(self.eng), ctypes.byref(self.err))
        if rc != 0:
            raise RuntimeError(f"create failed: {rc} {self.err.message}")

    def load_model(self, st_path):
        pb = st_path.encode("utf-8")
        sup_arr = np.asarray(HF_SUPPRESS_88, dtype=np.int32)
        lreq = AgModelLoadReq()
        lreq.abi_version = 1
        lreq.load_flags = 0
        lreq.safetensors_path_utf8 = AgBufSpan(ctypes.cast(ctypes.c_char_p(pb), ctypes.c_void_p), len(pb))
        lreq.suppress_token_ids_i32 = AgBufSpan(sup_arr.ctypes.data, sup_arr.nbytes)
        rc = self.lib.ag_engine_load_model(self.eng, ctypes.byref(lreq), ctypes.byref(self.err))
        if rc != 0:
            raise RuntimeError(f"load failed: {rc} {self.err.message}")

    def transcribe_pcm(self, pcm_list, prompt_ids, max_new, beam=1, dec_flags=2):
        B = len(pcm_list)
        packed = np.ascontiguousarray(np.concatenate(pcm_list), dtype=np.float32)
        lens = np.asarray([len(x) for x in pcm_list], dtype=np.uint32)
        prm = np.ascontiguousarray(np.tile(np.asarray(prompt_ids, dtype=np.int32), (B, 1)), dtype=np.int32)
        toks = np.zeros((B, max_new), dtype=np.int32)
        tlens = np.zeros(B, dtype=np.uint32)
        rstat = np.zeros(B, dtype=np.int32)
        scores = np.zeros(B, dtype=np.float32)
        req = AgTranscribeReq()
        req.abi_version = 1
        req.batch_size = B
        req.pcm_f32 = AgBufSpan(packed.ctypes.data, packed.nbytes)
        req.pcm_sample_lens_u32 = AgBufSpan(lens.ctypes.data, lens.nbytes)
        req.prompt_tokens_i32 = AgBufSpan(prm.ctypes.data, prm.nbytes)
        req.prompt_len = len(prompt_ids)
        req.max_new_tokens = max_new
        req.beam_size = beam
        req.decode_flags = dec_flags
        req.early_stopping_mode = 0
        req.max_initial_timestamp_index = 50
        req.length_penalty = 1.0
        out = AgTranscribeOut()
        out.abi_version = 1
        out.token_ids_i32 = AgBufSpan(toks.ctypes.data, toks.nbytes)
        out.token_lens_u32 = AgBufSpan(tlens.ctypes.data, tlens.nbytes)
        out.row_status_i32 = AgBufSpan(rstat.ctypes.data, rstat.nbytes)
        out.seq_scores_f32 = AgBufSpan(scores.ctypes.data, scores.nbytes)
        rc = self.lib.ag_engine_transcribe(self.eng, ctypes.byref(req), ctypes.byref(out), ctypes.byref(self.err))
        if rc != 0 or any(int(s) != 0 for s in rstat):
            raise RuntimeError(f"transcribe failed: rc={rc} rstat={rstat.tolist()} {self.err.message}")
        return [toks[b, :tlens[b]].tolist() for b in range(B)]

    def transcribe_features(self, feat_f16_np, prompt_ids, max_new, beam=1, dec_flags=2):
        B = feat_f16_np.shape[0]
        feat_c = np.ascontiguousarray(feat_f16_np, dtype=np.float16)
        prm = np.ascontiguousarray(np.tile(np.asarray(prompt_ids, dtype=np.int32), (B, 1)), dtype=np.int32)
        toks = np.zeros((B, max_new), dtype=np.int32)
        tlens = np.zeros(B, dtype=np.uint32)
        rstat = np.zeros(B, dtype=np.int32)
        scores = np.zeros(B, dtype=np.float32)
        req = AgFeatureBenchReq()
        req.abi_version = 1
        req.batch_size = B
        req.features_f16 = AgBufSpan(feat_c.ctypes.data, feat_c.nbytes)
        req.prompt_tokens_i32 = AgBufSpan(prm.ctypes.data, prm.nbytes)
        req.prompt_len = len(prompt_ids)
        req.max_new_tokens = max_new
        req.beam_size = beam
        req.decode_flags = dec_flags
        req.early_stopping_mode = 0
        req.max_initial_timestamp_index = 50
        req.length_penalty = 1.0
        out = AgTranscribeOut()
        out.abi_version = 1
        out.token_ids_i32 = AgBufSpan(toks.ctypes.data, toks.nbytes)
        out.token_lens_u32 = AgBufSpan(tlens.ctypes.data, tlens.nbytes)
        out.row_status_i32 = AgBufSpan(rstat.ctypes.data, rstat.nbytes)
        out.seq_scores_f32 = AgBufSpan(scores.ctypes.data, scores.nbytes)
        rc = self.lib.ag_engine_transcribe_features_bench(self.eng, ctypes.byref(req), ctypes.byref(out), ctypes.byref(self.err))
        if rc != 0 or any(int(s) != 0 for s in rstat):
            raise RuntimeError(f"feature bench failed: rc={rc} rstat={rstat.tolist()} {self.err.message}")
        return [toks[b, :tlens[b]].tolist() for b in range(B)]

    def close(self):
        # Atomically transfer ownership of self.eng and invoke native ag_engine_destroy with SIGINT
        # deferred on the main thread so a KeyboardInterrupt can NEVER strand the handle between
        # clearing self.eng and calling native destroy (nor cause double-destroy in finally:)!
        if not (self.eng and self.eng.value):
            return
        in_main = (threading.current_thread() is threading.main_thread())
        got_sig = [False]
        old_sig = None
        if in_main:
            def _defer_sigint(signum, frame):
                got_sig[0] = True
            old_sig = signal.signal(signal.SIGINT, _defer_sigint)
        rc = 0
        try:
            h = self.eng
            if h and h.value:
                self.eng = ctypes.c_void_p(0)
                rc = self.lib.ag_engine_destroy(h, ctypes.byref(self.err))
        finally:
            if in_main and old_sig is not None:
                signal.signal(signal.SIGINT, old_sig)
        if got_sig[0]:
            if rc != 0:
                err = RuntimeError(f"ag_engine_destroy failed: rc={rc} {self.err.message}")
                try:
                    print(f"[ENGINE_ERR] {err} (during SIGINT)", file=sys.stderr, flush=True)
                except Exception:
                    pass
                raise KeyboardInterrupt("SIGINT received during ag_engine_destroy") from err
            raise KeyboardInterrupt("SIGINT received during ag_engine_destroy")
        if rc != 0:
            raise RuntimeError(f"ag_engine_destroy failed: rc={rc} {self.err.message}")


def run_suite(so_path):
    global np, torch
    # Initialize the structured JSON report BEFORE ANY arg check, dependency import, CUDA query, or tempdir setup
    # so EVERY failure path unconditionally emits JSON_RESULTS_BEGIN ... JSON_RESULTS_END!
    results = {
        "gpu": None,
        "sm": None,
        "fa3_sm90a_active": False,
        "sm_count": None,
        "vram_gib": None,
        "versions": {
            "torch": None,
            "cuda": None,
            "transformers": None,
            "ctranslate2": None,
        },
        "parity": {"suite_kind": "seeded_1.55B_regression_not_formal_heldout_gate_a_b"},
        "workloads": {},
        "protocol": {
            "feature_boundary": "identical precomputed [B, 128, 3000] mel features across HF, CT2, and Alien",
            "residency_boundary": (
                "HF starts from GPU-resident FP16 input_features and returns GPU tensors; "
                "CT2 starts from FP32 StorageView(al_f.astype(np.float32)); "
                "Alien starts from host NumPy FP16 features, stages and uploads H2D, "
                "runs GPU inference, copies D2H, and builds Python token lists inside the timer "
                "(asymmetry conservatively favors HF)"
            ),
            "blocks": "4-call counterbalanced ABBA/BAAB blocks with per-call realized 64-token/zero-EOT validation outside timer",
            "estimator": "median of paired block ratios (base_blk / alien_blk), 10000-resample block-paired bootstrap 95% CI, exact one-sided paired sign test H0: median(r_i) <= 1.02 with Holm-Bonferroni adjustment",
        },
    }
    stage_errors = []
    parity_failures = []
    suite_completed = False
    interrupt_exc = None
    use_torch_compile = (os.environ.get("AG_BENCH_TORCH_COMPILE", "0") == "1")
    total_vram_gib = 0.0
    eng = None
    eng32 = None

    try:
      if not so_path:
          raise ValueError("Usage: bench_whisper_v3_e2e.py <path/to/libalien_audio_gpu.so>")
      import numpy as _np
      import torch as _torch
      np = _np
      torch = _torch
      results["versions"]["torch"] = torch.__version__.split("+")[0]
      results["versions"]["cuda"] = torch.version.cuda
      from transformers import WhisperFeatureExtractor
      import transformers
      results["versions"]["transformers"] = transformers.__version__
      gpu_name = torch.cuda.get_device_name(0)
      cc = torch.cuda.get_device_capability(0)
      props = torch.cuda.get_device_properties(0)
      total_vram_gib = props.total_memory / (1024.0 ** 3)
      vram_gib = round(total_vram_gib, 1)
      clean_gpu = gpu_name.split("-PG")[0].strip()
      if "A100" in clean_gpu and "GB" not in clean_gpu:
          clean_gpu = f"{clean_gpu} ({int(round(vram_gib))}GB)"
      sm_label = "sm_90a" if cc == (9, 0) else f"sm_{cc[0]}{cc[1]}"
      ct2_ver = None
      try:
          import ctranslate2 as _ct2_v
          ct2_ver = _ct2_v.__version__
      except Exception:
          ct2_ver = None
      results["gpu"] = clean_gpu
      results["sm"] = sm_label
      results["fa3_sm90a_active"] = bool(cc == (9, 0))
      results["sm_count"] = int(props.multi_processor_count)
      results["vram_gib"] = vram_gib
      results["versions"]["ctranslate2"] = ct2_ver
      print(f"=== AlienAudio-GPU E2E 1.55B Qualification: {gpu_name} (sm_{cc[0]}{cc[1]}) ===", flush=True)

      with tempfile.TemporaryDirectory() as td:
        t0 = time.perf_counter()
        cfg, hf_model, st_path = build_whisper_v3_checkpoint(td)
        print(f"Built shared 1.55B Whisper-large-v3 checkpoint in {time.perf_counter() - t0:.2f}s", flush=True)

        fe = WhisperFeatureExtractor(feature_size=128, sampling_rate=16000, hop_length=160, chunk_length=30, n_fft=400)
        prompt = [50258, 50259, 50360, 50364]
        pcm_30s = make_synthetic_speech_pcm(480000, seed=7)
        hf_feat = fe(pcm_30s, sampling_rate=16000, return_tensors="pt").input_features.to("cuda", torch.float16)

        # --- 1. Gate A: Exact 1.55B Token Parity (Fixed 64 tokens, Greedy & Beam=5, End-to-End PCM!) ---
        eng = AlienAudioEngine(so_path, max_batch=8, max_beams=5, max_new=64, burst_k=4)
        eng.open()
        eng.load_model(st_path)
        sup_fixed64 = HF_SUPPRESS_88 + [50257]
        dec_inp = torch.tensor([prompt], dtype=torch.long, device="cuda")

        with torch.no_grad():
            raw_out = hf_model(hf_feat, decoder_input_ids=dec_inp)
            raw_logits = raw_out.logits[0, -1].float().clone()
            for tid in sup_fixed64 + [220, 50257]:
                raw_logits[tid] = -1e30
            raw_logits[50365:] = -1e30
            print(f"[DIAG] Direct hf_model.forward() step-0 argmax={int(raw_logits.argmax())} top5={raw_logits.topk(5).indices.tolist()}", flush=True)
            hf_g64_full = hf_model.generate(
                hf_feat, decoder_input_ids=dec_inp, max_new_tokens=64, num_beams=1,
                do_sample=False, suppress_tokens=sup_fixed64, begin_suppress_tokens=[220, 50257],
                use_cache=True,
            )[0].cpu().tolist()
            hf_g64 = hf_g64_full[len(prompt):] if len(hf_g64_full) == 64 + len(prompt) else hf_g64_full
            hf_b5_full = hf_model.generate(
                hf_feat, decoder_input_ids=dec_inp, max_new_tokens=64, num_beams=5,
                early_stopping=False, length_penalty=1.0,
                do_sample=False, suppress_tokens=sup_fixed64, begin_suppress_tokens=[220, 50257],
                use_cache=True,
            )[0].cpu().tolist()
            hf_b5 = hf_b5_full[len(prompt):] if len(hf_b5_full) == 64 + len(prompt) else hf_b5_full

        # Alien from identical features AND from raw 30s PCM!
        al_feat_g64 = eng.transcribe_features(hf_feat.cpu().numpy(), prompt, 64, beam=1, dec_flags=2 | 4)[0]
        al_pcm_g64 = eng.transcribe_pcm([pcm_30s], prompt, 64, beam=1, dec_flags=2 | 4)[0]
        al_feat_b5 = eng.transcribe_features(hf_feat.cpu().numpy(), prompt, 64, beam=5, dec_flags=2 | 4)[0]

        g_feat_match = (
            sum(1 for a, b in zip(hf_g64, al_feat_g64) if a == b)
            if len(hf_g64) == 64 and len(al_feat_g64) == 64
            else 0
        )
        g_pcm_match = (
            sum(1 for a, b in zip(hf_g64, al_pcm_g64) if a == b)
            if len(hf_g64) == 64 and len(al_pcm_g64) == 64
            else 0
        )
        b5_match = (
            sum(1 for a, b in zip(hf_b5, al_feat_b5) if a == b)
            if len(hf_b5) == 64 and len(al_feat_b5) == 64
            else 0
        )
        print(f"[GATE_A] Greedy-64 (features) exact match: {g_feat_match}/64 (lens hf={len(hf_g64)} al={len(al_feat_g64)})", flush=True)
        print(f"[GATE_A] Greedy-64 (raw PCM)  exact match: {g_pcm_match}/64 (lens hf={len(hf_g64)} al={len(al_pcm_g64)})", flush=True)
        print(f"[GATE_A] Beam5-64  (features) exact match: {b5_match}/64 (lens hf={len(hf_b5)} al={len(al_feat_b5)})", flush=True)
        print(f"  HF_g[:12]       = {hf_g64[:12]}", flush=True)
        print(f"  Alien_g[:12]    = {al_feat_g64[:12]}", flush=True)
        print(f"  HF_b5[:12]      = {hf_b5[:12]}", flush=True)
        print(f"  Alien_b5[:12]   = {al_feat_b5[:12]}", flush=True)

        # --- 1b. Optional CTranslate2 (faster-whisper backend) model conversion & parity + Gate B ---
        ct2_model = None
        try:
            import ctranslate2
            print(f"CTranslate2 version={ctranslate2.__version__} available! Converting shared 1.55B model...", flush=True)
            hf_dir = os.path.join(td, "hf_model")
            ct2_dir = os.path.join(td, "ct2_model")
            os.makedirs(hf_dir, exist_ok=True)
            hf_model.save_pretrained(hf_dir, safe_serialization=True)
            # Minimal tokenizer/config files for CT2 WhisperConverter
            with open(os.path.join(hf_dir, "vocab.json"), "w") as vf:
                json.dump({f"t{i}": i for i in range(50257)}, vf)
            with open(os.path.join(hf_dir, "added_tokens.json"), "w") as af:
                added = {
                    "<|endoftext|>": 50257, "<|startoftranscript|>": 50258,
                    "<|en|>": 50259, "<|transcribe|>": 50360,
                    "<|nospeech|>": 50363, "<|notimestamps|>": 50364,
                }
                for ti in range(1501):
                    added[f"<|{ti * 0.02:.2f}|>"] = 50365 + ti
                json.dump(added, af)
            with open(os.path.join(hf_dir, "merges.txt"), "w") as mf:
                mf.write("#version: 0.2\n")
            with open(os.path.join(hf_dir, "tokenizer_config.json"), "w") as tf:
                json.dump({"tokenizer_class": "WhisperTokenizer", "bos_token": "<|endoftext|>",
                           "eos_token": "<|endoftext|>", "unk_token": "<|endoftext|>",
                           "pad_token": "<|endoftext|>"}, tf)
            with open(os.path.join(hf_dir, "special_tokens_map.json"), "w") as sf:
                json.dump({"bos_token": "<|endoftext|>", "eos_token": "<|endoftext|>",
                           "unk_token": "<|endoftext|>", "pad_token": "<|endoftext|>"}, sf)
            with open(os.path.join(hf_dir, "preprocessor_config.json"), "w") as pf:
                json.dump({"feature_size": 128, "sampling_rate": 16000, "hop_length": 160,
                           "chunk_length": 30, "n_fft": 400}, pf)
            conv = ctranslate2.converters.TransformersConverter(hf_dir, load_as_float16=True)
            conv.convert(ct2_dir, quantization="float16", force=True)
            ct2_fa = True
            try:
                ct2_model = ctranslate2.models.Whisper(ct2_dir, device="cuda", compute_type="float16", flash_attention=True)
                _sv = ctranslate2.StorageView.from_array(np.ascontiguousarray(hf_feat.cpu().numpy(), dtype=np.float32))
                ct2_model.generate(_sv, [prompt], beam_size=1, max_length=16, suppress_blank=True, suppress_tokens=sup_fixed64)
            except RuntimeError:
                ct2_fa = False
                ct2_model = ctranslate2.models.Whisper(ct2_dir, device="cuda", compute_type="float16", flash_attention=False)
            print(f"CTranslate2 1.55B Whisper FP16 (flash_attention={ct2_fa}) ready!", flush=True)
        except Exception as e:
            print(f"CTranslate2 setup note: {e}", flush=True)

        # --- 2. Gate B: Counterbalanced A-B-B-A Paired Benchmarks (W1, W2, W3) ---
        results["parity"]["greedy_feat_64"] = g_feat_match
        results["parity"]["greedy_pcm_64"] = g_pcm_match
        results["parity"]["beam5_feat_64"] = b5_match

        def assert_len64(label, out_obj, expected_rows, kind):
            if kind == "hf":
                if out_obj.ndim != 2 or out_obj.shape[0] != expected_rows or out_obj.shape[1] not in (64, len(prompt) + 64):
                    raise RuntimeError(
                        f"{label} HF realized shape {tuple(out_obj.shape)} not in [({expected_rows}, 64), ({expected_rows}, {len(prompt) + 64})]"
                    )
                gen = out_obj[:, -64:]
                if bool((gen == 50257).any().item()):
                    raise RuntimeError(f"{label} HF emitted EOT 50257 inside 64-token fixed trace")
            elif kind == "ct2":
                lens = [len(r.sequences_ids[0]) for r in out_obj]
                if len(out_obj) != expected_rows or any(l != 64 for l in lens):
                    raise RuntimeError(f"{label} CT2 realized lengths {lens} != [64]*{expected_rows}")
                if any(50257 in r.sequences_ids[0] for r in out_obj):
                    raise RuntimeError(f"{label} CT2 emitted EOT 50257 inside 64-token fixed trace")
            elif kind == "alien":
                lens = [len(row) for row in out_obj]
                if len(out_obj) != expected_rows or any(l != 64 for l in lens):
                    raise RuntimeError(f"{label} Alien realized lengths {lens} != [64]*{expected_rows}")
                if any(50257 in row for row in out_obj):
                    raise RuntimeError(f"{label} Alien emitted EOT 50257 inside 64-token fixed trace")

        def bench_abba(name, fn_base, fn_alien, n_blocks=20, warmup=4,
                       expected_rows=1, base_kind="hf", alien_kind="alien"):
            # True 4-call counterbalanced ABBA blocks (A-B-B-A or B-A-A-B); EVERY timed output is validated OUTSIDE the timer!
            for _ in range(warmup):
                assert_len64(name, fn_base(), expected_rows, base_kind); torch.cuda.synchronize()
                assert_len64(name, fn_alien(), expected_rows, alien_kind); torch.cuda.synchronize()
            tb, ta = [], []
            for blk in range(n_blocks):
                order = ("A", "B", "B", "A") if (blk % 2 == 0) else ("B", "A", "A", "B")
                b_pair, a_pair = [], []
                for who in order:
                    torch.cuda.synchronize()
                    t_s = time.perf_counter()
                    out_obj = fn_base() if who == "B" else fn_alien()
                    torch.cuda.synchronize()
                    dt = (time.perf_counter() - t_s) * 1000.0
                    # Validate realized 64-token & zero-EOT trace on EVERY measured call outside the timer!
                    assert_len64(name, out_obj, expected_rows, base_kind if who == "B" else alien_kind)
                    if who == "B": b_pair.append(dt)
                    else: a_pair.append(dt)
                tb.append(0.5 * (b_pair[0] + b_pair[1]))
                ta.append(0.5 * (a_pair[0] + a_pair[1]))
            stats = paired_bootstrap_ratio(tb, ta)
            print(f"[GATE_B] {name:32s} | base={stats['base_med_ms']:7.2f} ms | alien={stats['alien_med_ms']:7.2f} ms | speedup={stats['ratio_med']:.2f}x CI95=[{stats['ci95_med'][0]:.2f}x, {stats['ci95_med'][1]:.2f}x] p(<=1.02)={stats['p_val_vs_102']:.6f}", flush=True)
            results["workloads"][name] = stats

        # Phase timing breakdown (T_1 = Enc+CrossKV+Prefill, T_64 - T_1 = 63 decode steps)
        hf_f1 = hf_feat
        hf_p1 = dec_inp
        al_f1 = hf_feat.cpu().numpy()
        print(f"  HF_beam5[:15]   = {hf_b5[:15]}", flush=True)
        print(f"  Alien_beam5[:15]= {al_feat_b5[:15]}", flush=True)
        for _ in range(3):
            p1_out = eng.transcribe_features(al_f1, prompt, 1, beam=1, dec_flags=2 | 4)
            p64_out = eng.transcribe_features(al_f1, prompt, 64, beam=1, dec_flags=2 | 4)
        if len(p1_out) != 1 or len(p1_out[0]) != 1:
            raise RuntimeError(f"PROFILE_W1 1-token trace realized length {[len(r) for r in p1_out]} != [1]")
        assert_len64("PROFILE_W1", p64_out, 1, "alien")
        torch.cuda.synchronize(); t_s = time.perf_counter()
        p1_out = eng.transcribe_features(al_f1, prompt, 1, beam=1, dec_flags=2 | 4)
        torch.cuda.synchronize(); t_enc_pfx = (time.perf_counter() - t_s) * 1000.0
        torch.cuda.synchronize(); t_s = time.perf_counter()
        p64_out = eng.transcribe_features(al_f1, prompt, 64, beam=1, dec_flags=2 | 4)
        torch.cuda.synchronize(); t_full64 = (time.perf_counter() - t_s) * 1000.0
        if len(p1_out) != 1 or len(p1_out[0]) != 1:
            raise RuntimeError(f"PROFILE_W1 timed 1-token trace length {[len(r) for r in p1_out]} != [1]")
        assert_len64("PROFILE_W1_timed", p64_out, 1, "alien")
        print(f"[PROFILE_W1] Enc+CrossKV+Prefill={t_enc_pfx:.2f} ms | 63_decode_steps={t_full64 - t_enc_pfx:.2f} ms ({(t_full64 - t_enc_pfx)/63.0:.3f} ms/tok)", flush=True)

        def run_wk_safe(name, base_fn, alien_fn, **kw):
            try:
                bench_abba(name, base_fn, alien_fn, **kw)
            except Exception as exc:
                print(f"[GATE_B_ERR] {name}: {exc}", flush=True)
                stage_errors.append(f"{name}: {exc}")
                results["workloads"][name] = {
                    "gate_b_pass": False,
                    "error": str(exc),
                    "p_val_vs_102": 1.0,
                }

        # W1: 30s B=1 beam=1 fixed_tokens=64 (feature-matched boundary across HF, CT2, and Alien)
        run_wk_safe(
            "W1_B1_beam1_64tok_vs_HF_eager",
            lambda: hf_model.generate(hf_f1, decoder_input_ids=hf_p1, max_new_tokens=64, num_beams=1, do_sample=False, suppress_tokens=sup_fixed64, begin_suppress_tokens=[220, 50257], use_cache=True),
            lambda: eng.transcribe_features(al_f1, prompt, 64, beam=1, dec_flags=2 | 4),
            n_blocks=24,
        )

        # W2: 30s B=1 beam=5 fixed_tokens=64 (feature-matched boundary across HF, CT2, and Alien)
        run_wk_safe(
            "W2_B1_beam5_64tok_vs_HF_eager",
            lambda: hf_model.generate(hf_f1, decoder_input_ids=hf_p1, max_new_tokens=64, num_beams=5, early_stopping=False, do_sample=False, suppress_tokens=sup_fixed64, begin_suppress_tokens=[220, 50257], use_cache=True),
            lambda: eng.transcribe_features(al_f1, prompt, 64, beam=5, dec_flags=2 | 4),
            n_blocks=20,
        )

        # W3: 30s B=8 beam=1 fixed_tokens=64 (feature-matched boundary across HF, CT2, and Alien)
        hf_f8 = hf_feat.repeat(8, 1, 1).contiguous()
        hf_p8 = dec_inp.repeat(8, 1).contiguous()
        al_f8 = hf_f8.cpu().numpy()
        run_wk_safe(
            "W3_B8_beam1_64tok_vs_HF_eager",
            lambda: hf_model.generate(hf_f8, decoder_input_ids=hf_p8, max_new_tokens=64, num_beams=1, do_sample=False, suppress_tokens=sup_fixed64, begin_suppress_tokens=[220, 50257], use_cache=True),
            lambda: eng.transcribe_features(al_f8, prompt, 64, beam=1, dec_flags=2 | 4),
            n_blocks=20,
            expected_rows=8,
        )

        # Optional torch.compile static-cache baseline (declared up front via AG_BENCH_TORCH_COMPILE=1)
        if use_torch_compile:
            try:
                hf_c = torch.compile(hf_model, mode="reduce-overhead")
                run_wk_safe(
                    "W1_B1_beam1_64tok_vs_torch_compile",
                    lambda: hf_c.generate(hf_f1, decoder_input_ids=hf_p1, max_new_tokens=64, num_beams=1, do_sample=False, suppress_tokens=sup_fixed64, begin_suppress_tokens=[220, 50257], use_cache=True, cache_implementation="static"),
                    lambda: eng.transcribe_features(al_f1, prompt, 64, beam=1, dec_flags=2 | 4),
                    n_blocks=16,
                    warmup=2,
                )
            except Exception as e:
                print(f"[GATE_B_ERR] torch.compile baseline: {e}", flush=True)
                stage_errors.append(f"torch.compile baseline failed: {e}")
                if "W1_B1_beam1_64tok_vs_torch_compile" not in results["workloads"]:
                    results["workloads"]["W1_B1_beam1_64tok_vs_torch_compile"] = {
                        "gate_b_pass": False,
                        "error": f"torch.compile failed: {e}",
                        "p_val_vs_102": 1.0,
                    }

        # CTranslate2 (faster-whisper backend) head-to-head on identical features (max_length = max(128, start_step+64) = 128!)
        if ct2_model is not None:
            import ctranslate2
            sv1 = ctranslate2.StorageView.from_array(np.ascontiguousarray(al_f1, dtype=np.float32))
            sv8 = ctranslate2.StorageView.from_array(np.ascontiguousarray(al_f8, dtype=np.float32))
            # Verify CT2 emits exact 64 non-EOT tokens (R7-01)!
            ct2_probe = ct2_model.generate(sv1, [prompt], beam_size=1, max_length=128, suppress_blank=True, suppress_tokens=sup_fixed64)
            ct2_len = len(ct2_probe[0].sequences_ids[0])
            ct2_match = sum(1 for a, b in zip(hf_g64, ct2_probe[0].sequences_ids[0]) if a == b)
            print(f"[GATE_A] CT2 fixed64 len={ct2_len}, match_vs_HF={ct2_match}/64", flush=True)
            results["parity"]["ct2_fixed64_len"] = ct2_len
            results["parity"]["ct2_greedy_match_64"] = ct2_match
            if ct2_len == 64:
                run_wk_safe(
                    "W1_B1_beam1_64tok_vs_CT2",
                    lambda: ct2_model.generate(sv1, [prompt], beam_size=1, max_length=128, suppress_blank=True, suppress_tokens=sup_fixed64),
                    lambda: eng.transcribe_features(al_f1, prompt, 64, beam=1, dec_flags=2 | 4),
                    n_blocks=24,
                    expected_rows=1,
                    base_kind="ct2",
                )
                run_wk_safe(
                    "W2_B1_beam5_64tok_vs_CT2",
                    lambda: ct2_model.generate(sv1, [prompt], beam_size=5, max_length=128, suppress_blank=True, suppress_tokens=sup_fixed64),
                    lambda: eng.transcribe_features(al_f1, prompt, 64, beam=5, dec_flags=2 | 4),
                    n_blocks=20,
                    expected_rows=1,
                    base_kind="ct2",
                )
                run_wk_safe(
                    "W3_B8_beam1_64tok_vs_CT2",
                    lambda: ct2_model.generate(sv8, [prompt] * 8, beam_size=1, max_length=128, suppress_blank=True, suppress_tokens=sup_fixed64),
                    lambda: eng.transcribe_features(al_f8, prompt, 64, beam=1, dec_flags=2 | 4),
                    n_blocks=20,
                    expected_rows=8,
                    base_kind="ct2",
                )

        # Also check W4 (B=32, beam=1, 64 tokens) when GPU has >= 60 GiB VRAM (e.g. 80-95 GB H100/A100-80G)
        eng.close()
        eng = None
        if total_vram_gib >= 60.0:
          try:
            eng32 = AlienAudioEngine(so_path, max_batch=32, max_beams=1, max_new=64, burst_k=4)
            eng32.open()
            eng32.load_model(st_path)
            hf_f32 = hf_feat.repeat(32, 1, 1).contiguous()
            hf_p32 = dec_inp.repeat(32, 1).contiguous()
            al_f32 = hf_f32.cpu().numpy()
            run_wk_safe(
                "W4_B32_beam1_64tok_vs_HF_eager",
                lambda: hf_model.generate(hf_f32, decoder_input_ids=hf_p32, max_new_tokens=64, num_beams=1, do_sample=False, suppress_tokens=sup_fixed64, begin_suppress_tokens=[220, 50257], use_cache=True),
                lambda: eng32.transcribe_features(al_f32, prompt, 64, beam=1, dec_flags=2 | 4),
                n_blocks=10,
                warmup=2,
                expected_rows=32,
            )
            if ct2_model is not None:
                import ctranslate2
                sv32 = ctranslate2.StorageView.from_array(np.ascontiguousarray(al_f32, dtype=np.float32))
                run_wk_safe(
                    "W4_B32_beam1_64tok_vs_CT2",
                    lambda: ct2_model.generate(sv32, [prompt] * 32, beam_size=1, max_length=128, suppress_blank=True, suppress_tokens=sup_fixed64),
                    lambda: eng32.transcribe_features(al_f32, prompt, 64, beam=1, dec_flags=2 | 4),
                    n_blocks=10,
                    warmup=2,
                    expected_rows=32,
                    base_kind="ct2",
                )
            eng32.close()
            eng32 = None
          except Exception as e:
            print(f"[GATE_B_ERR] W4_B32: {e}", flush=True)
            stage_errors.append(f"W4_B32 error: {e}")
            for w4k in ("W4_B32_beam1_64tok_vs_HF_eager", "W4_B32_beam1_64tok_vs_CT2"):
                if w4k not in results["workloads"]:
                    results["workloads"][w4k] = {"gate_b_pass": False, "error": f"W4 failed: {e}", "p_val_vs_102": 1.0}
        else:
            print(f"W4_B32 skipped on {total_vram_gib:.1f} GiB GPU (needs >= 60 GiB to host HF + CT2 + Alien B=32 concurrently)", flush=True)

        first_b5_diff = (
            next((i for i, (a, b) in enumerate(zip(hf_b5, al_feat_b5)) if a != b), 64)
            if len(hf_b5) == 64 and len(al_feat_b5) == 64
            else min(len(hf_b5), len(al_feat_b5))
        )
        results["parity"]["beam5_first_diff_step"] = first_b5_diff
        b5_margin = 0.0
        b5_cum_score_gap = 0.0
        if b5_match < 64 and len(hf_b5) == 64 and len(al_feat_b5) == 64:
            # Design Section 7.1: compare exact HF cumulative 64-token beam scores AND divergence-step margin
            # using the exact HuggingFace LogitsProcessorList applied by hf_model.generate.
            from transformers.generation.logits_process import (
                LogitsProcessorList,
                SuppressTokensAtBeginLogitsProcessor,
                SuppressTokensLogitsProcessor,
            )
            hf_b5_procs = LogitsProcessorList([
                SuppressTokensLogitsProcessor(sup_fixed64, device="cuda"),
                SuppressTokensAtBeginLogitsProcessor([220, 50257], begin_index=len(prompt), device="cuda"),
            ])

            def hf_seq_cum_score(seq_toks):
                full_ids = torch.tensor([prompt + seq_toks[:-1]], dtype=torch.long, device="cuda")
                with torch.no_grad():
                    logits = hf_model(hf_feat, decoder_input_ids=full_ids).logits[0, len(prompt) - 1 :].float()
                    step_lps = []
                    lp_at_diff = None
                    for step_i, tok in enumerate(seq_toks):
                        pfx_ids = full_ids[:, : len(prompt) + step_i]
                        # HF GenerationMixin._beam_search normalizes FIRST via log_softmax,
                        # THEN applies logits_processor without renormalization.
                        lp_raw = torch.log_softmax(logits[step_i : step_i + 1], dim=-1)
                        lp_i = hf_b5_procs(pfx_ids, lp_raw)[0]
                        if step_i == first_b5_diff:
                            lp_at_diff = lp_i
                        step_lps.append(float(lp_i[tok].item()))
                    return float(sum(step_lps)), lp_at_diff

            sc_hf, lp_diff = hf_seq_cum_score(hf_b5)
            sc_al, _ = hf_seq_cum_score(al_feat_b5)
            b5_cum_score_delta = sc_al - sc_hf
            b5_cum_score_gap = abs(b5_cum_score_delta)
            b5_margin = float(abs(lp_diff[hf_b5[first_b5_diff]].item() - lp_diff[al_feat_b5[first_b5_diff]].item()))
            print(f"[SEEDED_PARITY] Beam5 step-{first_b5_diff} HF cumulative-score diagnostic: "
                  f"sc_hf={sc_hf:.6f} sc_al={sc_al:.6f} delta(al-hf)={b5_cum_score_delta:+.6f} "
                  f"step_margin={b5_margin:.6f} (hf={hf_b5[first_b5_diff]} al={al_feat_b5[first_b5_diff]})", flush=True)
        else:
            b5_cum_score_delta = 0.0
        results["parity"]["beam5_cum_score_delta_al_minus_hf"] = round(b5_cum_score_delta, 6)
        results["parity"]["beam5_cum_score_gap"] = round(b5_cum_score_gap, 6)
        results["parity"]["beam5_diff_step_margin"] = round(b5_margin, 6)
        results["parity"]["suite_kind"] = "seeded_1.55B_regression_not_formal_heldout_gate_a_b"

        # Collect parity failures inside try; structured JSON is ALWAYS emitted in finally!
        if not (len(hf_g64) == 64 and len(al_feat_g64) == 64 and g_feat_match == 64):
            parity_failures.append(
                f"Seeded greedy feature parity failed: {g_feat_match}/64 (lens hf={len(hf_g64)} al={len(al_feat_g64)})"
            )
        if not (len(hf_g64) == 64 and len(al_pcm_g64) == 64 and g_pcm_match == 64):
            parity_failures.append(
                f"Seeded greedy PCM parity failed: {g_pcm_match}/64 (lens hf={len(hf_g64)} al={len(al_pcm_g64)})"
            )
        if not (len(hf_b5) == 64 and len(al_feat_b5) == 64 and 50257 not in hf_b5 and 50257 not in al_feat_b5):
            parity_failures.append(
                f"Seeded beam5 realized trace check failed: lens hf={len(hf_b5)} al={len(al_feat_b5)}"
            )
        suite_completed = True
    except BaseException as exc:
        print(f"[SUITE_STAGE_ERR] {type(exc).__name__}: {exc}", flush=True)
        stage_errors.append(f"{type(exc).__name__}: {exc}")
        if not isinstance(exc, Exception):
            interrupt_exc = exc
    finally:
        if eng is not None:
            try: eng.close()
            except BaseException as e:
                print(f"[TEARDOWN_ERR] eng.close: {type(e).__name__}: {e}", flush=True)
                stage_errors.append(f"eng.close failed: {type(e).__name__}: {e}")
                if not isinstance(e, Exception) and interrupt_exc is None:
                    interrupt_exc = e
        if eng32 is not None:
            try: eng32.close()
            except BaseException as e:
                print(f"[TEARDOWN_ERR] eng32.close: {type(e).__name__}: {e}", flush=True)
                stage_errors.append(f"eng32.close failed: {type(e).__name__}: {e}")
                if not isinstance(e, Exception) and interrupt_exc is None:
                    interrupt_exc = e

        required_workloads = [
            "W1_B1_beam1_64tok_vs_HF_eager",
            "W2_B1_beam5_64tok_vs_HF_eager",
            "W3_B8_beam1_64tok_vs_HF_eager",
            "W1_B1_beam1_64tok_vs_CT2",
            "W2_B1_beam5_64tok_vs_CT2",
            "W3_B8_beam1_64tok_vs_CT2",
        ]
        if use_torch_compile:
            required_workloads.append("W1_B1_beam1_64tok_vs_torch_compile")
        if total_vram_gib >= 60.0:
            required_workloads += [
                "W4_B32_beam1_64tok_vs_HF_eager",
                "W4_B32_beam1_64tok_vs_CT2",
            ]
        # Compute Holm-Bonferroni adjusted p-values over the FULL declared family (treating any
        # missing mandatory workloads as p = 1.0 so partial reports never under-adjust p_adj!).
        wk_items = sorted(results["workloads"].items(), key=lambda kv: kv[1].get("p_val_vs_102", 1.0))
        missing_wks = [w for w in required_workloads if w not in results["workloads"]]
        m_wk = len(wk_items) + len(missing_wks)
        hb_f = {}
        running_max_f = 0.0
        for idx, (wk, stats) in enumerate(wk_items):
            adj = min(1.0, stats.get("p_val_vs_102", 1.0) * (m_wk - idx))
            running_max_f = max(running_max_f, adj)
            hb_f[wk] = float(running_max_f)
        results["holm_bonferroni_p_adj"] = hb_f

        suite_clean = (suite_completed and len(stage_errors) == 0 and len(parity_failures) == 0 and len(missing_wks) == 0)
        gate_b_failures = []
        for wk_name, wk_stats in results["workloads"].items():
            if "error" in wk_stats:
                wk_stats["gate_b_pass"] = False
                gate_b_failures.append(f"{wk_name}: error={wk_stats['error']}")
                continue
            p_adj = hb_f.get(wk_name, 1.0)
            ci_lo = wk_stats["ci95_med"][0]
            stat_ok = bool(ci_lo > 1.02 and wk_stats["ratio_med"] > 1.02 and p_adj < 0.05)
            ok = bool(suite_clean and stat_ok)
            wk_stats["gate_b_pass"] = ok
            if not stat_ok:
                gate_b_failures.append(
                    f"{wk_name}: ratio_med={wk_stats['ratio_med']:.3f}, ci95_lo={ci_lo:.3f}, p_adj={p_adj:.4e}"
                )
        results["gate_b_status"] = {
            "pass": (suite_completed and len(stage_errors) == 0 and len(parity_failures) == 0 and len(missing_wks) == 0 and len(gate_b_failures) == 0),
            "suite_completed": suite_completed,
            "stage_errors": stage_errors,
            "parity_failures": parity_failures,
            "missing_workloads": missing_wks,
            "failures": gate_b_failures,
        }

        # ALWAYS emit the complete structured JSON report BEFORE enforcing exit status!
        print("JSON_RESULTS_BEGIN", flush=True)
        print(json.dumps(results, indent=2), flush=True)
        print("JSON_RESULTS_END", flush=True)

    if interrupt_exc is not None:
        raise interrupt_exc
    if not suite_completed and not stage_errors:
        raise RuntimeError("Suite did not reach completion")
    if stage_errors:
        raise RuntimeError("Suite stage errors: " + "; ".join(stage_errors))
    if parity_failures:
        raise RuntimeError("Parity checks failed: " + "; ".join(parity_failures))
    if missing_wks:
        raise RuntimeError(f"Gate B incomplete: missing mandatory workloads {missing_wks}")
    if gate_b_failures:
        raise RuntimeError("Gate B failed: " + "; ".join(gate_b_failures))


if __name__ == "__main__":
    run_suite(sys.argv[1] if len(sys.argv) > 1 else None)
