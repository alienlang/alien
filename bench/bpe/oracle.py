"""Live Rust-backed tiktoken oracle and Python benchmark arm."""

import base64
import concurrent.futures
import hashlib
import io
import json
import random
import struct
import sys
import time
from pathlib import Path


PATTERN = r"'(?i:[sdmt]|ll|ve|re)|[^\r\n\p{L}\p{N}]?+\p{L}++|\p{N}{1,3}+| ?[^\s\p{L}\p{N}]++[\r\n]*+|\s++$|\s*[\r\n]|\s+(?!\S)|\s"


def u32(*values):
    return struct.pack(f"<{len(values)}I", *values)


def framed(value):
    return u32(len(value)) + value


def rank_bytes(ranks):
    return b"".join(base64.b64encode(b) + b" " + str(i).encode() + b"\n" for b, i in ranks.items())


def examples():
    atoms = ["", " ", "  \t", "\r\n", "\n ", "\t", "\v\f", "\r    \n  ", "\x00", "\u0085",
             "\u2028", "\u2029", "\u00a0", "\u3000", "/\r\n/", "=>{}", "\\n", "Éléphant", "É ÁB",
             "OPENai", "CamelCase", "a'RE", "a'll", "'ſ", "i'M", "she'd", "AB字CD", "éABC", "́AB",
             "123456789", "١٢٣４５𝟞²", "Ⅷ", "中文、漢字", "한국어", "العَرَبِيَّةُ", "नमस्ते",
             "👨‍👩‍👧‍👦", "a🙂b", "🇺🇳", "ǅXYz", "日本語API", 'fn x(x) { return "hi"; }', " \r\n / "]
    rng = random.Random(0x425045)
    return atoms + ["".join(rng.choices(atoms, k=rng.randrange(1, 20))) for _ in range(1536)]


def fixture_case(out, enc, s, special, pattern):
    text = s.encode()
    ids = enc.encode(s, allowed_special="all", disallowed_special=()) if special else enc.encode_ordinary(s)
    spans = [] if special else [len(m.group().encode()) for m in pattern.finditer(s)]
    assert special or sum(spans) == len(text)
    out.write(u32(int(special), len(text), len(ids), len(spans)))
    out.write(text + u32(*ids) + u32(*spans))


def fixtures(path):
    import regex
    import tiktoken

    cl = tiktoken.get_encoding("cl100k_base")
    subset = tiktoken.Encoding(name="cl32k", pat_str=cl._pat_str,
                              mergeable_ranks={k: v for k, v in cl._mergeable_ranks.items() if v < 32768},
                              special_tokens=cl._special_tokens)
    syn = tiktoken.Encoding(name="synthetic", pat_str=PATTERN,
                            mergeable_ranks={bytes([i]): i for i in range(256)} |
                            {b"aa": 256, b"aaa": 257, b"aaaa": 258, b"ab": 259, b" ba": 260},
                            special_tokens={"<|test|>": 301})
    encs = [(0, tiktoken.get_encoding("gpt2")), (1, cl), (2, tiktoken.get_encoding("o200k_base")),
            (1, subset), (1, syn)]
    cases = examples()
    with open(path, "wb") as out:
        out.write(b"BPEORC1\n" + u32(len(encs)))
        for profile, enc in encs:
            rx = regex.compile(enc._pat_str)
            ranks = rank_bytes(enc._mergeable_ranks)
            names = enc._special_tokens
            extra = list(names) + ["pre" + x + "后" for x in names] + ["".join(names)]
            ordinary = cases + extra + (["a" * 65536] if enc.name == "synthetic" else [])
            out.write(u32(profile, len(ranks), len(names), len(ordinary) + len(extra)))
            out.write(ranks)
            for name, ident in names.items():
                out.write(u32(ident) + framed(name.encode()))
            for s in ordinary:
                fixture_case(out, enc, s, False, rx)
            for s in extra:
                fixture_case(out, enc, s, True, rx)
    print(f"tiktoken {tiktoken.__version__}: {len(encs)} rank tables, {len(cases)} ordinary samples per table")


def rows(path):
    with Path(path).open("rb") as file:
        while size := file.read(4):
            yield file.read(struct.unpack("<I", size)[0]).decode()


def make_corpus(directory):
    import tiktoken

    directory = Path(directory)
    enc = tiktoken.get_encoding("cl100k_base")
    (directory / "cl100k.tiktoken").write_bytes(rank_bytes(enc._mergeable_ranks))
    with (directory / "corpus.bin").open("wb") as file:
        for block in range(64):
            out = io.BytesIO()
            n = 0
            while out.tell() < 65536:
                stamp = hashlib.blake2s(f"{block}:{n}".encode(), digest_size=8).hexdigest().translate(str.maketrans("0123456789abcdef", "abcdefghijklmnop"))
                text = (
                    f"def parse_{block}_{n}(row: dict[str, object], trace_{stamp}=None) -> int:\n"
                    f"    return sum(len(str(v)) for v in row.values() if v is not None) + {block * n + n}\n"
                    f"After measuring batch {block}, we checked that result {n} was stable across the two runs.\n"
                    + json.dumps({"code": 200, "key": f"entry_{n}", "payload": "中文 / café / مرحبا 🙂"}, ensure_ascii=False)
                    + "\nDEBUG: I'm ready; HTTPServer parsed JSON\r\n 123456789 /\r\n/\n\n"
                ).encode()
                out.write(text)
                n += 1
            block_bytes = out.getvalue()[:65536].decode("utf-8", "ignore").encode().ljust(65536, b" ")
            file.write(framed(block_bytes))
    (directory / "training.txt").write_bytes(b"".join(s.encode() for s in list(rows(directory / "corpus.bin"))[:16]))


def bench(directory, cores, action):
    import array
    import tiktoken

    directory = Path(directory)
    strings = list(rows(directory / "corpus.bin"))
    with (directory / "cl100k.tiktoken").open("rb") as file:
        ranks = {base64.b64decode(k): int(v) for line in file for k, v in [line.split()]}
    enc = tiktoken.Encoding(name="bench", pat_str=PATTERN, mergeable_ranks=ranks, special_tokens={})
    if action in ("decode", "verify-decode"):
        ids = enc.encode_ordinary(strings[0])
        ids = (ids * ((1000000 + len(ids) - 1) // len(ids)))[:1000000]
        t0 = time.perf_counter_ns()
        text = enc.decode_bytes(ids)
        elapsed = time.perf_counter_ns() - t0
        if action == "verify-decode":
            (directory / "python-decode-1.ids").write_bytes(text)
        else:
            print(f"{len(text) * 1000 / elapsed:.6f}")
        return
    with concurrent.futures.ThreadPoolExecutor(cores) as pool:
        # Make all workers ready before timing; otherwise lazy pool startup favours the single-core arm.
        if cores > 1:
            import threading
            barrier = threading.Barrier(cores)
            list(pool.map(lambda _: barrier.wait(), range(cores)))
        t0 = time.perf_counter_ns()
        ids = [enc.encode_ordinary(s) for s in strings] if cores == 1 else list(pool.map(enc.encode_ordinary, strings))
        elapsed = time.perf_counter_ns() - t0
    if action == "verify":
        with (directory / f"python-{cores}.ids").open("wb") as f:
            for row in ids:
                packed = array.array("I", row)
                if sys.byteorder != "little":
                    packed.byteswap()
                f.write(packed.tobytes())
    else:
        print(f"{4194304 * 1000 / elapsed:.6f}")


def main():
    action, path, *args = sys.argv[1:]
    if action == "fixtures":
        fixtures(path)
    elif action == "corpus":
        make_corpus(path)
    elif action == "bench":
        bench(path, int(args[0]), args[1])
    else:
        raise SystemExit(f"unknown action: {action}")


if __name__ == "__main__":
    main()
