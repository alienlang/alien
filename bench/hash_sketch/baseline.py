"""Standalone Python baseline: native hashes, pure Python packed sketches."""
from array import array
from hashlib import sha256
from pathlib import Path
from struct import pack
from sys import argv
from time import perf_counter_ns

HALF = 500_000
MASK = (1 << 64) - 1
MUL = 0xC6A4A7935BD1E995


def murmur(key):
    k = (key * MUL) & MASK
    k = ((k ^ (k >> 47)) * MUL) & MASK
    h = ((2026 ^ (8 * MUL) ^ k) * MUL) & MASK
    h = ((h ^ (h >> 47)) * MUL) & MASK
    return h ^ (h >> 47)


def bloom(v, h, add):
    m = 9_585_088
    i, step = (h & 0xFFFFFFFF) % m, ((h >> 32) | 1) % m
    for _ in range(7):
        cell, bit = i >> 5, 1 << (i & 31)
        if add:
            v[cell] |= bit
        elif not v[cell] & bit:
            return 0
        i += step
        if i >= m:
            i -= m
    return 1


def cms(v, h, add):
    h, step = h & 0xFFFFFFFF, (h >> 32) | 1
    least = 0xFFFFFFFF
    for r in range(3):
        x = ((h ^ (h >> 16)) * 2246822507) & 0xFFFFFFFF
        x = ((x ^ (x >> 13)) * 3266489909) & 0xFFFFFFFF
        cell = r * 272 + (((x ^ (x >> 16)) * 272) >> 32)
        if add:
            v[cell] += 1
        elif v[cell] < least:
            least = v[cell]
        h = (h + step) & 0xFFFFFFFF
    return least


def hll(v, h, _):
    idx = h >> 50
    rank = 65 - (((h << 14) & MASK) | (1 << 13)).bit_length()
    if rank > v[idx]:
        v[idx] = rank


def sketch(kind):
    cells, elem, visit, combine = {
        "bloom": (299534, "I", bloom, int.__or__),
        "cms": (816, "Q", cms, int.__add__),
        "hll": (1 << 14, "B", hll, max),
    }[kind]
    start = perf_counter_ns()
    a, b = array(elem, [0]) * cells, array(elem, [0]) * cells
    for key in range(2 * HALF):
        visit(a if key < HALF else b, murmur(key), True)
    for j in range(cells):
        a[j] = combine(a[j], b[j])
    if kind == "hll":
        total = int((0.7213 / (1.0 + 1.079 / cells)) * (cells * cells) / sum(1.0 / (1 << r) for r in a))
    else:
        total = sum(visit(a, murmur(key), False) for key in range(HALF, 3 * HALF))
    ns = perf_counter_ns() - start
    return pack(f"<{cells}{elem}", *a) + pack("<Q", total), ns


def hash_bytes(kind, src):
    if kind != "sha256":
        import xxhash
        if xxhash.VERSION != "3.5.0":
            raise RuntimeError("expected xxhash 3.5.0")
    start = perf_counter_ns()
    if kind == "xxh32":
        out = pack("<I", xxhash.xxh32_intdigest(src))
    elif kind == "xxh64":
        out = pack("<Q", xxhash.xxh64_intdigest(src))
    elif kind == "sha256":
        out = sha256(src).digest()
    else:
        raise ValueError(kind)
    return out, perf_counter_ns() - start


if __name__ == "__main__":
    work, input_path, output_path = argv[1:]
    out, elapsed = sketch(work) if work in {"bloom", "cms", "hll"} else hash_bytes(work, Path(input_path).read_bytes())
    Path(output_path).write_bytes(out)
    print(elapsed)
