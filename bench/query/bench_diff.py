#!/usr/bin/env python3
"""Python stdlib difflib.unified_diff comparator."""
import difflib
import os
import sys


def emit_result(payload: bytes, verify_path):
    if verify_path is not None:
        with open(verify_path, "wb") as f:
            f.write(payload)
        return
    n = len(payload)
    if n == 0:
        raise RuntimeError("empty output")
    sample = bytes(payload[(i * (n - 1)) // 63] for i in range(64)).hex()
    sys.stdout.write(f"{n}:{sample}\n")


def main():
    if len(sys.argv) < 3 or sys.argv[1] not in ("diff-5pct", "diff-20pct"):
        sys.stderr.write("usage: bench_diff.py diff-5pct|diff-20pct DIR [VERIFY_PATH]\n")
        sys.exit(1)
    tag = "diff5" if sys.argv[1] == "diff-5pct" else "diff20"
    with open(os.path.join(sys.argv[2], f"{tag}_old.txt"), "r", encoding="utf-8") as f:
        a = f.readlines()
    with open(os.path.join(sys.argv[2], f"{tag}_new.txt"), "r", encoding="utf-8") as f:
        b = f.readlines()
    lines = list(difflib.unified_diff(a, b, fromfile="a", tofile="b", n=3))
    out = "".join(lines).encode("utf-8")
    emit_result(out, sys.argv[3] if len(sys.argv) > 3 else None)


if __name__ == "__main__":
    main()
