"""CPython standard library comparator for the synthetic benchmark corpus."""

import base64
import csv
import hashlib
import hmac
import io
import json
import re
import sys
import unicodedata
import urllib.parse
import zlib
from pathlib import Path

PATTERNS = (rb"literalneedle", rb"status=(WARN|ERR)", rb"trace=[A-Z]{2}[0-9]{4}:done")


def execute(work, data, verify):
    if work == "json":
        return json.dumps(json.loads(data), separators=(",", ":"), sort_keys=True).encode(), 0
    if work == "regex":
        return b"".join(
            b"".join(f"{m.start()}:{m.end()}\n".encode() for m in re.finditer(pattern, data)) + b"|"
            for pattern in PATTERNS
        ), 0
    if work == "sha256":
        return hashlib.sha256(data).hexdigest().encode(), 0
    if work == "hmac":
        return hmac.digest(b"synthetic benchmark key", data, "sha256").hex().encode(), 0
    if work == "base64":
        encoded = base64.b64encode(data)
        if base64.b64decode(encoded, validate=True) != data:
            raise ValueError("base64 roundtrip mismatch")
        return encoded, 0
    if work == "deflate":
        compressor = zlib.compressobj(6, wbits=-15)
        packed = compressor.compress(data) + compressor.flush()
        return zlib.decompress(packed, wbits=-15), len(packed)
    if work == "csv":
        rows = list(csv.reader(io.StringIO(data.decode(), newline=""), strict=True))
        output = str(len(rows)) + "\n" + "".join(
            "\x1f".join(row) + "\x1f\x1e" for row in rows[::1 if verify else 128]
        )
        return output.encode(), 0
    if work == "url":
        return "".join(
            urllib.parse.urljoin(*line.split("\t")) + "\n" for line in data.decode().splitlines()
        ).encode(), 0
    if work in ("nfc", "nfc-from-nfd", "nfd"):
        return unicodedata.normalize("NFD" if work == "nfd" else "NFC", data.decode()).encode(), 0
    if work == "casefold":
        return data.decode().casefold().encode(), 0
    if work == "upper":
        return data.decode().upper().encode(), 0
    raise ValueError(f"unknown benchmark: {work}")


def main():
    work, source, *target = sys.argv[1:]
    output, compressed = execute(work, Path(source).read_bytes(), bool(target))
    if target:
        Path(target[0]).write_bytes(output)
    else:
        n = len(output)
        sample = bytes(output[i * (n - 1) // 63] for i in range(64))
        print(f"{n}:{sample.hex()} {compressed}")


if __name__ == "__main__":
    main()
