"""Generic OSS PyTorch torch.compile(backend="alien") integration for Alien-ML."""

from __future__ import annotations

import torch

from .compiler import AlienBackendConfig, alien_backend, compile_static, get_stats, reset_stats
from .runtime import AlienDeviceSession, get_session

_REGISTERED = False


def register_backend(name: str = "alien") -> None:
    """Registers the Alien Core-ATen FX compiler with torch.compile."""
    global _REGISTERED
    if _REGISTERED and name == "alien":
        return
    try:
        torch._dynamo.register_backend(name=name, compiler_fn=alien_backend)
    except Exception:
        # Already registered in this process.
        pass
    if name == "alien":
        _REGISTERED = True


register_backend()

__all__ = [
    "AlienBackendConfig",
    "AlienDeviceSession",
    "alien_backend",
    "compile_static",
    "get_session",
    "get_stats",
    "register_backend",
    "reset_stats",
]
