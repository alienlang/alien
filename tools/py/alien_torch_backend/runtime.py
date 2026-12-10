"""In-process ctypes wrapper around libalien_ml_rt.so zero-copy DLPack / CUDA Graph API."""

from __future__ import annotations

import atexit
import ctypes
import hashlib
import os
import threading
from pathlib import Path
from typing import Dict, Optional, Tuple

import torch

# Alien RtDtype enum values (must match ext/ml/rt_ffi_api.h).
RT_F32 = 0
RT_F64 = 1
RT_I32 = 2
RT_U32 = 3
RT_I64 = 4
RT_U64 = 5
RT_BOOL = 6
RT_F16 = 7
RT_BF16 = 8
RT_U8 = 9

RT_DLPACK_STREAM_RESTORE = (1 << 64) - 1
RT_DLPACK_ARG_STATIC = 1
RT_DLPACK_RUN_ASYNC = 1
RT_DLPACK_RUN_NO_CGRAPH = 2

TORCH_TO_RT_DTYPE: Dict[torch.dtype, int] = {
    torch.float32: RT_F32,
    torch.float64: RT_F64,
    torch.int32: RT_I32,
    torch.int64: RT_I64,
    torch.bool: RT_BOOL,
    torch.float16: RT_F16,
    torch.bfloat16: RT_BF16,
    torch.uint8: RT_U8,
}

RT_DTYPE_NAME: Dict[int, str] = {
    RT_F32: "f32",
    RT_F64: "f64",
    RT_I32: "i32",
    RT_U32: "u32",
    RT_I64: "i64",
    RT_U64: "u64",
    RT_BOOL: "bool",
    RT_F16: "f16",
    RT_BF16: "bf16",
    RT_U8: "u8",
}

TORCH_TO_RT_NAME: Dict[torch.dtype, str] = {
    dt: RT_DTYPE_NAME[code] for dt, code in TORCH_TO_RT_DTYPE.items()
}


class RtDlPtrArg(ctypes.Structure):
    _fields_ = [
        ("dev_ptr", ctypes.c_uint64),
        ("numel", ctypes.c_int64),
        ("dtype", ctypes.c_int32),
        ("flags", ctypes.c_uint32),
    ]


class RtDlPlanStats(ctypes.Structure):
    _fields_ = [
        ("n_ops", ctypes.c_int32),
        ("cgraph_enable", ctypes.c_int32),
        ("cg_captured", ctypes.c_int32),
        ("cg_disabled", ctypes.c_int32),
        ("cg_captures", ctypes.c_uint64),
        ("cg_replays", ctypes.c_uint64),
        ("cg_in_copies", ctypes.c_uint64),
        ("cg_in_skipped", ctypes.c_uint64),
        ("cg_copy_batches", ctypes.c_uint64),
    ]


def _find_library_path() -> str:
    env_path = os.environ.get("ALIEN_ML_RT_LIB")
    if env_path and os.path.exists(env_path):
        return env_path
    here = Path(__file__).resolve()
    for parent in [here.parents[3], here.parents[2], Path.cwd()]:
        cand = parent / "ext" / "ml" / "build" / "libalien_ml_rt.so"
        if cand.exists():
            return str(cand)
    return "libalien_ml_rt.so"


def _bind_library(lib: ctypes.CDLL) -> ctypes.CDLL:
    lib.alien_ml_ffi_gpu_create.argtypes = [ctypes.c_char_p, ctypes.c_int32, ctypes.c_int32]
    lib.alien_ml_ffi_gpu_create.restype = ctypes.c_void_p
    lib.alien_ml_ffi_destroy.argtypes = [ctypes.c_void_p]
    lib.alien_ml_ffi_destroy.restype = ctypes.c_int32
    lib.alien_ml_ffi_last_error.argtypes = []
    lib.alien_ml_ffi_last_error.restype = ctypes.c_char_p
    lib.alien_ml_ffi_exec_cmd.argtypes = [
        ctypes.c_void_p, ctypes.c_char_p, ctypes.c_uint64, ctypes.c_char_p, ctypes.c_uint64
    ]
    lib.alien_ml_ffi_exec_cmd.restype = ctypes.c_int64
    lib.alien_ml_ffi_free.argtypes = [ctypes.c_void_p, ctypes.c_uint64]
    lib.alien_ml_ffi_free.restype = ctypes.c_int32
    lib.alien_ml_dlpack_abi_version.argtypes = []
    lib.alien_ml_dlpack_abi_version.restype = ctypes.c_uint32
    lib.alien_ml_dlpack_set_stream.argtypes = [ctypes.c_void_p, ctypes.c_uint64]
    lib.alien_ml_dlpack_set_stream.restype = ctypes.c_int32
    lib.alien_ml_dlpack_get_stream.argtypes = [ctypes.c_void_p, ctypes.POINTER(ctypes.c_uint64)]
    lib.alien_ml_dlpack_get_stream.restype = ctypes.c_int32
    lib.alien_ml_dlpack_wrap_cuda.argtypes = [
        ctypes.c_void_p, ctypes.c_int32, ctypes.c_uint64, ctypes.c_int64, ctypes.POINTER(ctypes.c_uint64)
    ]
    lib.alien_ml_dlpack_wrap_cuda.restype = ctypes.c_int32
    lib.alien_ml_dlpack_rebind_cuda.argtypes = [
        ctypes.c_void_p, ctypes.c_uint64, ctypes.c_uint64, ctypes.c_int64
    ]
    lib.alien_ml_dlpack_rebind_cuda.restype = ctypes.c_int32
    lib.alien_ml_dlpack_plan_run_ptrs.argtypes = [
        ctypes.c_void_p, ctypes.c_int64, ctypes.c_uint64,
        ctypes.c_int32, ctypes.POINTER(RtDlPtrArg),
        ctypes.c_int32, ctypes.POINTER(RtDlPtrArg),
        ctypes.c_uint32,
    ]
    lib.alien_ml_dlpack_plan_run_ptrs.restype = ctypes.c_int32
    lib.alien_ml_dlpack_plan_stats.argtypes = [
        ctypes.c_void_p, ctypes.c_int64, ctypes.POINTER(RtDlPlanStats)
    ]
    lib.alien_ml_dlpack_plan_stats.restype = ctypes.c_int32
    lib.alien_ml_dlpack_load_ptx.argtypes = [
        ctypes.c_void_p, ctypes.c_char_p,
        ctypes.c_uint32, ctypes.c_uint32, ctypes.c_uint32, ctypes.c_uint32,
        ctypes.c_char_p, ctypes.c_uint64, ctypes.POINTER(ctypes.c_int32),
    ]
    lib.alien_ml_dlpack_load_ptx.restype = ctypes.c_int32
    return lib


class AlienDeviceSession:
    """One per-device in-process libalien_ml_rt.so handle with PTX & plan caches."""

    def __init__(self, lib: ctypes.CDLL, backend: str, device_id: int) -> None:
        self.lib = lib
        self.backend = backend
        self.device_id = device_id
        self._lock = threading.Lock()
        self._resp = ctypes.create_string_buffer(8192)
        if backend == "cuda":
            # Ensure PyTorch's CUDA primary context is initialized on this device first.
            torch.cuda.init()
            with torch.cuda.device(device_id):
                _ = torch.cuda.current_stream(device_id)
        self.handle = lib.alien_ml_ffi_gpu_create(backend.encode("ascii"), device_id, 0)
        if not self.handle:
            err = lib.alien_ml_ffi_last_error()
            raise RuntimeError(f"alien_ml_ffi_gpu_create({backend}, {device_id}) failed: {err}")
        self._ptx_cache: Dict[Tuple[str, int, int, int, int], int] = {}
        self._plan_ids: list[int] = []
        self._tf32_state: Optional[bool] = None
        if backend == "cuda":
            self.sync_tf32(bool(torch.backends.cuda.matmul.allow_tf32))

    def last_error(self) -> str:
        raw = self.lib.alien_ml_ffi_last_error()
        return raw.decode("utf-8", errors="replace") if raw else ""

    def exec_cmd(self, cmd: str) -> str:
        data = cmd.encode("utf-8")
        n = self.lib.alien_ml_ffi_exec_cmd(self.handle, data, len(data), self._resp, len(self._resp))
        if n < 0:
            raise RuntimeError(f"alien_ml_ffi_exec_cmd failed (rc={n}): {self.last_error()}")
        reply = self._resp.raw[:n].decode("utf-8", errors="replace").strip()
        if reply.startswith("ERR"):
            raise RuntimeError(f"Alien runtime error: {reply}")
        return reply

    def sync_tf32(self, enabled: bool) -> None:
        if self._tf32_state is enabled or self.backend != "cuda":
            return
        with self._lock:
            if self._tf32_state is enabled:
                return
            self.exec_cmd(f"SET_TF32 {1 if enabled else 0}")
            self._tf32_state = enabled

    def load_ptx(self, name: str, bx: int, by: int, bz: int, smem_bytes: int, ptx: str) -> int:
        key = (hashlib.sha256(ptx.encode("utf-8")).hexdigest(), bx, by, bz, smem_bytes)
        kid = self._ptx_cache.get(key)
        if kid is not None:
            return kid
        with self._lock:
            kid = self._ptx_cache.get(key)
            if kid is not None:
                return kid
            ptx_bytes = ptx.encode("utf-8")
            out_kid = ctypes.c_int32(0)
            rc = self.lib.alien_ml_dlpack_load_ptx(
                self.handle,
                name.encode("ascii"),
                bx, by, bz, smem_bytes,
                ptx_bytes, len(ptx_bytes),
                ctypes.byref(out_kid),
            )
            if rc != 0:
                raise RuntimeError(
                    f"alien_ml_dlpack_load_ptx({name}) failed rc={rc}: {self.last_error()}\nPTX:\n{ptx[:1200]}"
                )
            self._ptx_cache[key] = int(out_kid.value)
            return int(out_kid.value)

    def create_plan(self, plan_inline: str) -> int:
        with self._lock:
            reply = self.exec_cmd(f"PLAN_CREATE_INLINE {plan_inline}")
            plan_id = int(reply.split()[-1])
            self._plan_ids.append(plan_id)
            return plan_id

    def free_plan(self, plan_id: int) -> None:
        with self._lock:
            if not self.handle:
                return
            if plan_id in self._plan_ids:
                try:
                    self.exec_cmd(f"PLAN_FREE {plan_id}")
                except RuntimeError:
                    pass
                self._plan_ids.remove(plan_id)

    def run_plan_ptrs(
        self,
        plan_id: int,
        cu_stream: int,
        in_args: ctypes.Array,
        n_in: int,
        out_args: ctypes.Array,
        n_out: int,
        flags: int = RT_DLPACK_RUN_ASYNC,
    ) -> None:
        rc = self.lib.alien_ml_dlpack_plan_run_ptrs(
            self.handle, plan_id, cu_stream, n_in, in_args, n_out, out_args, flags
        )
        if rc != 0:
            raise RuntimeError(f"alien_ml_dlpack_plan_run_ptrs(plan={plan_id}) failed rc={rc}: {self.last_error()}")

    def plan_stats(self, plan_id: int) -> Dict[str, int]:
        st = RtDlPlanStats()
        rc = self.lib.alien_ml_dlpack_plan_stats(self.handle, plan_id, ctypes.byref(st))
        if rc != 0:
            raise RuntimeError(f"alien_ml_dlpack_plan_stats failed rc={rc}: {self.last_error()}")
        return {
            "n_ops": int(st.n_ops),
            "cgraph_enable": int(st.cgraph_enable),
            "cg_captured": int(st.cg_captured),
            "cg_disabled": int(st.cg_disabled),
            "cg_captures": int(st.cg_captures),
            "cg_replays": int(st.cg_replays),
            "cg_in_copies": int(st.cg_in_copies),
            "cg_in_skipped": int(st.cg_in_skipped),
            "cg_copy_batches": int(st.cg_copy_batches),
        }

    def destroy(self) -> None:
        with self._lock:
            if not self.handle:
                return
            h = self.handle
            self.handle = None
            self._ptx_cache.clear()
            self._plan_ids.clear()
        try:
            self.lib.alien_ml_ffi_destroy(h)
        except Exception:
            pass


class AlienRuntimeManager:
    def __init__(self) -> None:
        self._lock = threading.Lock()
        self._lib: Optional[ctypes.CDLL] = None
        self._sessions: Dict[Tuple[str, int], AlienDeviceSession] = {}

    def _get_lib(self) -> ctypes.CDLL:
        if self._lib is None:
            path = _find_library_path()
            self._lib = _bind_library(ctypes.CDLL(path))
        return self._lib

    def get_session(self, device: torch.device) -> AlienDeviceSession:
        backend = "cuda" if device.type == "cuda" else "cpu"
        dev_id = int(device.index if device.index is not None else (torch.cuda.current_device() if backend == "cuda" else 0))
        key = (backend, dev_id)
        sess = self._sessions.get(key)
        if sess is not None and sess.handle:
            return sess
        with self._lock:
            sess = self._sessions.get(key)
            if sess is not None and sess.handle:
                return sess
            sess = AlienDeviceSession(self._get_lib(), backend, dev_id)
            self._sessions[key] = sess
            return sess

    def shutdown_all(self) -> None:
        with self._lock:
            for sess in list(self._sessions.values()):
                sess.destroy()
            self._sessions.clear()


_MANAGER = AlienRuntimeManager()
atexit.register(_MANAGER.shutdown_all)


def get_session(device: torch.device) -> AlienDeviceSession:
    return _MANAGER.get_session(device)
