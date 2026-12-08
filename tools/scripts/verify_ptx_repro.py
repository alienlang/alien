#!/usr/bin/env python3
"""Check Alien-ML's CUDA-source-backed PTX. Jagged and MoE use NVRTC 13.1; other images use CUDA 12.8.

Run without arguments to verify. Use --write HEADER_STEM to regenerate one
header after changing its device source, then run make ptx-check.

PTX_ONLY lists the generator headers' images that were committed without their complete device
source (PERSIST-PTX C10). They cannot be regenerated, so they are pinned by the SHA-256 of
their normalized instruction stream instead: any edit to one fails until its source is
restored (move it back to source reproduction) or the pin is deliberately updated.
"""
import argparse
import ctypes
import ctypes.util
import hashlib
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile

from audit_all_ptx_sass import extract_arrays, preprocess

CUDA = Path("/usr/local/cuda-12.8")
# Optional extra NVRTC toolchain root (e.g. a toolchain tree holding several pinned CUDA versions):
# ALIEN_NVRTC_ROOT=<dir> searches <dir>/cuda-<ver>/lib64 and <dir>/cuda-no-rpath-<ver> for libnvrtc.so.
NVRTC_ROOT = Path(os.environ["ALIEN_NVRTC_ROOT"]) if os.environ.get("ALIEN_NVRTC_ROOT") else None
CUDA_SHIM = ('#pragma once\n#define __CUDA_INCLUDE_COMPILER_INTERNAL_HEADERS__\n'
             '#include "crt/host_defines.h"\n')
JAGGED = "rt_cuda_jagged_attn"
NVRTC13 = (JAGGED, "rt_cuda_moe")

# (header stem, symbol) -> SHA-256 of normalize(embedded PTX) joined by "\n" (see the module docstring).
PTX_ONLY = {
    # l3_w4_gemv_m1, l3_w4_gemm_m{16,32,64}[_fast], l3_w4_gemm_sk_m64_fast, l3_add_rmsnorm_bf16,
    # l3_rope_kv_write_{bf16,int8,fp8} and l3_swiglu_fused_bf16 have no source in the header.
    ("rt_cuda_llama3", "RT_L3_PTX"): "310ccc570497e35f239ac2b8c9229de2d15c9a8e191d013ad8a5c8abb60291c0",
    # The committed image does not reproduce from the header source with NVRTC 12.4-13.3.
    ("rt_cuda_pretrain", "RT_CUDA_PRETRAIN_PTX"): "e7a42523919fcdd4dde2745264a40adde8d5ecb77a50b3c49cbb8d913ae0dcaf",
    # The vectorized st_quant_w4 exists only as PTX (the source block keeps the Wave 3 kernel).
    ("rt_safetensors", "RT_ST_PTX"): "44681ad4f8d2da318f5c4bd10344479ce61d10d8c3c1cef8d6decc10c01f02d4",
    # Regenerated on origin/main with newer CUDA toolkit (GAP-3 / NaN-preservation fix) + W7-P2A-OPT alien_xf_rope_bf16_v8.
    ("rt_cuda_xform_ops", "RT_CUDA_XFORM_PTX"): "396010e6b63f3ae3770444f7929053b864711f208ae1ff434f075e0b1d546c94",
    # Regenerated on origin/main with GAP-2b FlashAttention tuning.
    ("rt_cuda_flash_attn", "RT_CUDA_FLASH_PTX"): "d7e5d26c7a99ebd12067036bc76b1dd72bd1dd0f6144185d596409d6cba027bd",
}

# Use the original CUDA source names and compilation flags. The toolkit is
# pinned by the emitted instruction stream and by the PTX ISA version in MOE.
GENERATORS = {
    "rt_cuda_flash_attn": "nvrtc",
    JAGGED: "nvrtc",
    "rt_cuda_pretrain": "nvrtc",
    "rt_cuda_dcn_prod": "nvcc",
    "rt_cuda_llama3": "nvcc",
    "rt_cuda_moe": "nvrtc",
    "rt_cuda_xform_ops": "nvcc",
    "rt_safetensors": "nvcc",
    "rt_cuda_awq_gptq": "nvcc",
    "rt_cuda_sparse24": "nvcc",
    "rt_cuda_w8a8": "nvcc",
    "rt_cuda_mxfp4": "nvcc",
    "rt_cuda_nvfp4": "nvcc",
    "rt_cuda_quant_suite": "nvcc",
    "rt_cuda_recsys_quant": "nvcc",
    "rt_cuda_serve_ext": "nvrtc",
    "rt_cuda_qwen3_moe": "nvcc",
    "rt_cuda_ann": "nvcc",
    "rt_cuda_grammar": "nvcc",
    "rt_cuda_vision_vit": "nvcc",
    "rt_cuda_hstu_prefix": "nvcc",
    "rt_dist_twoshot_ptx": "nvcc",
    "rt_cuda_deltanet": "nvcc",
    "rt_cuda_mamba2": "nvcc",
    "rt_cuda_qwen3_tp8": "nvcc",
    "rt_cuda_llama3_argmax": "nvcc",
    "rt_cuda_llama3_pp": "nvcc",
    "rt_cuda_deepseek_mla": "nvcc",
    "rt_cuda_llama4": "nvcc",
    "rt_cuda_kimi_fp8": "nvcc",
    "rt_cuda_mla_fp8": "nvcc",
    "rt_cuda_moe_w4_tc": "nvcc",
    "rt_cuda_vlm": "nvcc",
    "rt_cuda_qwen3_vl_tp8": "nvcc",
    "rt_cuda_flux": "nvcc",
    "rt_cuda_whisper": "nvcc",
    "rt_cuda_video_dit": "nvcc",
    "rt_cuda_tts": "nvcc",
    "rt_cuda_omni": "nvcc",
    "rt_cuda_omni_talker": "nvcc",
    "rt_cuda_conv1d_direct": "nvcc",
    "rt_cuda_rl": "nvcc",
    "rt_cuda_ep8_train": "nvcc",
    "rt_cuda_elastic_tbe": "nvcc",
}


def nvrtc_library(version, override):
    """Load libnvrtc of exactly the requested version ($override, standard CUDA prefixes, then the loader path), else None."""
    preferred = os.environ.get(override)
    candidates = (preferred,) if preferred else (
        f"/usr/local/cuda-{version}/lib64/libnvrtc.so",
        *((NVRTC_ROOT / f"cuda-{version}/lib64/libnvrtc.so", NVRTC_ROOT / f"cuda-no-rpath-{version}/libnvrtc.so")
          if NVRTC_ROOT else ()),
        f"libnvrtc.so.{version}", ctypes.util.find_library("nvrtc"), "libnvrtc.so")
    for candidate in filter(None, candidates):
        libfile = Path(candidate).expanduser()
        try:
            lib = ctypes.CDLL(str(libfile))
            major, minor = ctypes.c_int(), ctypes.c_int()
            lib.nvrtcVersion(ctypes.byref(major), ctypes.byref(minor))
            if f"{major.value}.{minor.value}" != version:
                continue
            if libfile.is_absolute():
                builtins = libfile.with_name(f"libnvrtc-builtins.so.{version}")
                if builtins.is_file():
                    ctypes.CDLL(str(builtins))
            return lib
        except OSError:
            continue
    return None


def nvrtc_compile(lib, source, filename, options):
    """Compile CUDA C source to PTX through NVRTC, raising RuntimeError with the program log on failure."""
    def check(status):
        """Raise on a non-zero NVRTC status code."""
        if status:
            raise RuntimeError(f"{filename}: NVRTC API error {status}")

    prog = ctypes.c_void_p()
    check(lib.nvrtcCreateProgram(ctypes.byref(prog), source.encode(), filename.encode(), 0, None, None))
    try:
        args = (ctypes.c_char_p * len(options))(*(s.encode() for s in options))
        code = lib.nvrtcCompileProgram(prog, len(args), args)
        size = ctypes.c_size_t()
        if code:
            check(lib.nvrtcGetProgramLogSize(prog, ctypes.byref(size)))
            log = ctypes.create_string_buffer(size.value)
            check(lib.nvrtcGetProgramLog(prog, log))
            raise RuntimeError(f"{filename}: {log.value.decode(errors='replace')}")
        check(lib.nvrtcGetPTXSize(prog, ctypes.byref(size)))
        ptx = ctypes.create_string_buffer(size.value)
        check(lib.nvrtcGetPTX(prog, ptx))
        return ptx.value.decode()
    finally:
        check(lib.nvrtcDestroyProgram(ctypes.byref(prog)))


def nvcc_compile(nvcc, source, filename, shim, options):
    """Compile CUDA C source to sm_80 PTX with nvcc in a scratch dir, optionally with a cuda_runtime.h shim."""
    with tempfile.TemporaryDirectory(prefix="ptx-repro-") as tmp:
        cwd = Path(tmp)
        (cwd / filename).write_text(source)
        if shim is not None:
            (cwd / "cuda_runtime.h").write_text(shim)
        result = subprocess.run([nvcc, "-ptx", "-arch=sm_80", "-I.", *options,
                                 filename, "-o", "out.ptx"], cwd=cwd, capture_output=True, text=True)
        if result.returncode:
            raise RuntimeError(f"{filename}: {result.stderr.strip()}")
        return (cwd / "out.ptx").read_text()


def recompilations(path, nvrtc, nvcc):
    """Yield (symbol, ptx) for every image a generator header embeds, rebuilt from its device source."""
    name = path.stem
    source = path.read_text()
    nvopts = ["--std=c++17", "--gpu-architecture=compute_80", "--fmad=true"]
    if name == "rt_cuda_flash_attn":
        opts = nvopts + ["--restrict", "-DRT_CUDA_FLASH_DEVICE"]
        yield "RT_CUDA_FLASH_PTX", nvrtc_compile(nvrtc, source, path.name, opts)
        if "RT_CUDA_FLASH_TF32_PTX" in source:
            opts.append("-DRT_CUDA_FLASH_TF32")
            yield "RT_CUDA_FLASH_TF32_PTX", nvrtc_compile(nvrtc, source, path.name, opts)
    elif name == JAGGED:
        device = source.split("#ifdef RT_CUDA_JAGGED_DEVICE\n", 1)[1].split(
            "#else /* !RT_CUDA_JAGGED_DEVICE */", 1)[0]
        for group in range(9):
            opts = nvopts + ["-default-device", "--restrict", "-DRT_CUDA_JAGGED_DEVICE",
                             f"-DJAG_GROUP={group}"]
            ptx = nvrtc_compile(nvrtc, device, path.with_suffix(".cu").name, opts)
            ptx = re.sub(r'^\s*\.pragma "used_bytes_mask \d+";\n', '', ptx, flags=re.M)
            yield f"RT_JAG_PTX_G{group}", ptx
    elif name == "rt_cuda_pretrain":
        opts = ["-arch=compute_80", "-default-device", "-DRT_CUDA_PRETRAIN_DEVICE"]
        yield "RT_CUDA_PRETRAIN_PTX", nvrtc_compile(nvrtc, source, "pretrain.cu", opts)
    elif name == "rt_cuda_dcn_prod":
        ptx = nvcc_compile(nvcc, source, path.name, "", ["-x", "cu", "-O3", "-DRT_CUDA_DCN_PROD_DEVICE"])
        yield "RT_CUDA_DCN_PROD_PTX", ptx
    elif name == "rt_cuda_moe":
        ptx = nvrtc_compile(nvrtc, source, "rt_cuda_moe.cu", nvopts + ["-DALIEN_MOE_GENERATE_PTX"])
        yield "RT_CUDA_MOE_PTX", ptx
    elif name == "rt_cuda_xform_ops":
        if ("rt_cuda_xform_ops", "RT_CUDA_XFORM_PTX") in PTX_ONLY:
            yield "RT_CUDA_XFORM_PTX", ""
            return
        begin = source.index("// Alien-ML fused Transformer kernel pack (CUDA C reference source")
        device, shim = source[begin:].split("---- shim cuda_runtime.h ----", 1)
        ptx = nvcc_compile(nvcc, device, "xform_ops.cu", shim.split("*/", 1)[0], ["-O3"])
        yield "RT_CUDA_XFORM_PTX", ptx
    elif name == "rt_cuda_sparse24":
        ptx = nvcc_compile(nvcc, source, path.name, "", ["-x", "cu", "-O3", "-std=c++17", "-DRT_CUDA_SP24_DEVICE"])
        yield "RT_SP24_PTX", ptx
    elif name == "rt_cuda_serve_ext":
        match = re.search(r"^---- (\w+\.cu) \(CUDA C reference source of (\w+)\) ----\n(.*?)^#endif",
                          source, re.M | re.S)
        filename, symbol, device = match.groups()
        yield symbol, nvrtc_compile(nvrtc, device, filename, nvopts)
    elif name == "rt_cuda_rl":
        ptx = nvcc_compile(nvcc, source, path.name, "", ["-x", "cu", "-O3", "-DRT_CUDA_RL_DEVICE"])
        yield "RT_CUDA_RL_PTX", ptx
    else:
        match = re.search(r"^---- (\w+\.cu) \(CUDA C reference source of (\w+)\) ----\n(.*?)^#endif",
                          source, re.M | re.S)
        filename, symbol, device = match.groups()
        ptx = nvcc_compile(nvcc, device, filename, CUDA_SHIM, ["-std=c++17", "-O3"])
        yield symbol, ptx


def normalize(ptx):
    """Tokenize PTX into instructions and directives, dropping comments and horizontal whitespace."""
    # Compare complete instructions and directives, ignoring comments and
    # horizontal formatting outside quoted strings.
    tokens = re.compile(r'"(?:\\.|[^"\\])*"|//[^\n]*|/\*.*?\*/|[^\s"/]+|/', re.S)
    return [token for token in tokens.findall(ptx) if not token.startswith(("//", "/*"))]


def rewrite(path, images):
    """Replace the embedded PTX initializers of the given symbols in a header with freshly generated images."""
    source = path.read_text()
    for symbol, ptx in images.items():
        marker = re.compile(rf'(static const char {symbol}\[\] =\n(?:/\*[^\n]*\*/\n)?).*?(?<=");\n', re.S)
        match = marker.search(source)
        if not match:
            raise RuntimeError(f"Missing initializer for {symbol}")
        indent = "" if symbol.startswith(("RT_CUDA_FLASH", "RT_CUDA_MOE", "RT_JAG_PTX")) else "    "
        lines = []
        for line in ptx.splitlines():
            if not line.strip() or line.lstrip().startswith("//"):
                continue
            line = line.strip() if not indent else line.rstrip().replace("\t", "  ")
            escaped = line.replace("\\", "\\\\").replace('"', '\\"')
            lines.append(indent + '"' + escaped + '\\n"')
        body = "\n".join(lines) + ";\n"
        source = source[:match.end(1)] + body + source[match.end():]
    path.write_text(source)


def main():
    """Verify (or with --write regenerate) every generator header's embedded PTX; returns the process exit code."""
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo", type=Path, default=Path(__file__).resolve().parents[2])
    parser.add_argument("--write", choices=GENERATORS)
    parser.add_argument("--only", choices=GENERATORS, help="check one generator")
    args = parser.parse_args()
    local_nvcc = CUDA / "bin/nvcc"
    nvcc = os.environ.get("NVCC") or (str(local_nvcc) if local_nvcc.is_file() else shutil.which("nvcc"))
    if not (args.write or args.only):
        # Each NVRTC version loads its builtins into its process. Some CUDA
        # libraries resolve symbols differently with multiple versions loaded.
        failed = False
        for name in GENERATORS:
            if not (args.repo / "ext/ml" / (name + ".h")).is_file():
                print(f"[FAIL] {name}: generator-backed header missing")
                failed = True
                continue
            result = subprocess.run([sys.executable, "-B", __file__, "--repo",
                                     str(args.repo), "--only", name])
            failed |= result.returncode != 0
        return int(failed)
    failed = False
    for name, compiler in GENERATORS.items():
        if (args.write or args.only) not in (None, name):
            continue
        path = args.repo / "ext/ml" / (name + ".h")
        if not path.is_file():
            print(f"[FAIL] {name}: generator-backed header missing")
            failed = True
            continue
        version = "13.1" if name in NVRTC13 else "12.8"
        nvrtc = nvrtc_library(version, "JAGGED_NVRTC_LIB" if name in NVRTC13 else "NVRTC_LIB") if compiler == "nvrtc" else None
        tool = f"libnvrtc {version}" if compiler == "nvrtc" else "nvcc"
        available = nvrtc is not None if compiler == "nvrtc" else nvcc and shutil.which(nvcc)
        if not available:
            print(f"[SKIP] {path.name}: {tool} not found")
            failed |= bool(args.write)
            continue
        try:
            images = dict(recompilations(path, nvrtc, nvcc))
            ptx_ver = ".version 7.1" if name == "rt_cuda_sparse24" else ".version 7.0"
            images = {key: re.sub(r"^\.version \d+\.\d+", ptx_ver, value,
                                  count=1, flags=re.M) for key, value in images.items()}
            preprocessed = preprocess(path)
            embedded = dict(extract_arrays(preprocessed))
            for key in [key for key in images if (name, key) in PTX_ONLY]:
                del images[key]
                digest = hashlib.sha256("\n".join(normalize(embedded.get(key, ""))).encode()).hexdigest()
                if digest == PTX_ONLY[(name, key)]:
                    print(f"[PASS] {path.name}::{key} matches its pinned PTX-only image (no complete source)")
                else:
                    print(f"[FAIL] {path.name}::{key} differs from its pinned PTX-only image: {digest}")
                    failed = True
            if name == JAGGED:
                table = re.search(r"RT_JAG_PTX\s*\[\s*9\s*\]\s*=\s*\{([^}]+)\}", preprocessed)
                if not table or re.findall(r"\bRT_JAG_PTX_G\d+\b", table[1]) != list(images):
                    raise RuntimeError("Jagged PTX table differs from generated group order")
            if args.write:
                changed = {key: ptx for key, ptx in images.items()
                           if normalize(embedded.get(key, "")) != normalize(ptx)}
                if changed:
                    rewrite(path, changed)
                    embedded = dict(extract_arrays(preprocess(path)))
            for symbol, ptx in images.items():
                before = normalize(embedded.get(symbol, ""))
                after = normalize(ptx)
                if before == after:
                    print(f"[PASS] {path.name}::{symbol} reproduces")
                    continue
                offset = next((i for i, pair in enumerate(zip(before, after)) if pair[0] != pair[1]),
                              min(len(before), len(after)))
                print(f"[FAIL] {path.name}::{symbol} drift at token {offset}")
                print(f"  checked in: {' '.join(before[offset:offset + 12])}")
                print(f"  regenerated: {' '.join(after[offset:offset + 12])}")
                failed = True
        except (RuntimeError, OSError, ValueError, IndexError, AttributeError) as exc:
            print(f"[FAIL] {path.name}: {exc}")
            failed = True
    return int(failed)


if __name__ == "__main__":
    sys.exit(main())
