#!/usr/bin/env python3
"""Dependency-free Harmony BPE tokenizer for gpt-oss models.

Reads a HuggingFace tokenizer.json (byte-level BPE + OpenAI Harmony split regex) and provides:
  encode <tokenizer.json> <prompts.txt> <out.txt> [--harmony] [--reasoning low|medium|high]
      one prompt per line (\\n escapes allowed) -> one comma-separated id list per line;
      --harmony wraps each prompt in the standard Harmony chat template.
  decode <tokenizer.json> <ids.txt>
      one comma-separated id list per line -> decoded text (special tokens rendered verbatim).
"""
import json
import re
import sys

try:
    import regex as _re  # type: ignore

    PAT = _re.compile(
        r"[^\r\n\p{L}\p{N}]?[\p{Lu}\p{Lt}\p{Lm}\p{Lo}\p{M}]*[\p{Ll}\p{Lm}\p{Lo}\p{M}]+(?i:'s|'t|'re|'ve|'m|'ll|'d)?"
        r"|[^\r\n\p{L}\p{N}]?[\p{Lu}\p{Lt}\p{Lm}\p{Lo}\p{M}]+[\p{Ll}\p{Lm}\p{Lo}\p{M}]*(?i:'s|'t|'re|'ve|'m|'ll|'d)?"
        r"|\p{N}{1,3}| ?[^\s\p{L}\p{N}]+[\r\n/]*|\s*[\r\n]+|\s+(?!\S)|\s+"
    )
except ImportError:
    PAT = re.compile(
        r"[^\r\nA-Za-z0-9]?[A-Z]*[a-z]+(?:'[sStTmMdD]|'[rR][eE]|'[vV][eE]|'[lL][lL])?"
        r"|[^\r\nA-Za-z0-9]?[A-Z]+[a-z]*(?:'[sStTmMdD]|'[rR][eE]|'[vV][eE]|'[lL][lL])?"
        r"|[0-9]{1,3}| ?[^\sA-Za-z0-9]+[\r\n/]*|\s*[\r\n]+|\s+(?!\S)|\s+"
    )


def bytes_to_unicode():
    bs = (
        list(range(ord("!"), ord("~") + 1))
        + list(range(ord("\xa1"), ord("\xac") + 1))
        + list(range(ord("\xae"), ord("\xff") + 1))
    )
    cs = bs[:]
    n = 0
    for b in range(256):
        if b not in bs:
            bs.append(b)
            cs.append(256 + n)
            n += 1
    return dict(zip(bs, [chr(c) for c in cs]))


class HarmonyTokenizer:
    def __init__(self, path):
        with open(path, encoding="utf-8") as fp:
            t = json.load(fp)
        self.vocab = t["model"]["vocab"]
        merges = t["model"]["merges"]
        self.ranks = {}
        for i, m in enumerate(merges):
            a, b = m.split(" ", 1) if isinstance(m, str) else (m[0], m[1])
            self.ranks[(a, b)] = i
        self.special = {a["content"]: a["id"] for a in t["added_tokens"]}
        self.inv = {v: k for k, v in self.vocab.items()}
        self.inv_special = {v: k for k, v in self.special.items()}
        self.b2u = bytes_to_unicode()
        self.u2b = {v: k for k, v in self.b2u.items()}
        self.cache = {}
        # Longest-first special token matcher
        spec_sorted = sorted(self.special.keys(), key=len, reverse=True)
        self.spec_re = re.compile("|".join(re.escape(s) for s in spec_sorted)) if spec_sorted else None

    def bpe(self, word):
        if word in self.cache:
            return self.cache[word]
        parts = list(word)
        while len(parts) > 1:
            best_rank = None
            best_i = -1
            for i in range(len(parts) - 1):
                r = self.ranks.get((parts[i], parts[i + 1]))
                if r is not None and (best_rank is None or r < best_rank):
                    best_rank = r
                    best_i = i
            if best_i < 0:
                break
            a, b = parts[best_i], parts[best_i + 1]
            merged = a + b
            out = []
            i = 0
            while i < len(parts):
                if i + 1 < len(parts) and parts[i] == a and parts[i + 1] == b:
                    out.append(merged)
                    i += 2
                else:
                    out.append(parts[i])
                    i += 1
            parts = out
        self.cache[word] = parts
        return parts

    def encode_plain(self, text):
        ids = []
        for piece in PAT.findall(text):
            u = "".join(self.b2u[b] for b in piece.encode("utf-8"))
            for tok in self.bpe(u):
                ids.append(self.vocab[tok])
        return ids

    def encode(self, text):
        if not self.spec_re:
            return self.encode_plain(text)
        ids = []
        pos = 0
        for m in self.spec_re.finditer(text):
            if m.start() > pos:
                ids.extend(self.encode_plain(text[pos : m.start()]))
            ids.append(self.special[m.group(0)])
            pos = m.end()
        if pos < len(text):
            ids.extend(self.encode_plain(text[pos:]))
        return ids

    def decode(self, ids):
        chunks = []
        buf = bytearray()
        for tid in ids:
            if tid in self.inv_special:
                if buf:
                    chunks.append(buf.decode("utf-8", errors="replace"))
                    buf.clear()
                chunks.append(self.inv_special[tid])
            elif tid in self.inv:
                for ch in self.inv[tid]:
                    buf.append(self.u2b[ch])
        if buf:
            chunks.append(buf.decode("utf-8", errors="replace"))
        return "".join(chunks)

    @staticmethod
    def format_harmony(user_prompt, reasoning="low", date_str="2026-12-05"):
        sys_msg = (
            "You are ChatGPT, a large language model trained by OpenAI.\n"
            "Knowledge cutoff: 2024-06\n"
            f"Current date: {date_str}\n\n"
            f"Reasoning: {reasoning}\n\n"
            "# Valid channels: analysis, commentary, final. Channel must be included for every message."
        )
        return (
            f"<|start|>system<|message|>{sys_msg}<|end|>"
            f"<|start|>user<|message|>{user_prompt}<|end|>"
            "<|start|>assistant"
        )


def main():
    args = sys.argv[1:]
    if len(args) < 3:
        sys.exit("usage: gpt_oss_tokenize.py encode <tok.json> <in.txt> <out.txt> [--harmony] [--reasoning low|medium|high]\n"
                 "       gpt_oss_tokenize.py decode <tok.json> <ids.txt>")
    mode = args[0]
    tok = HarmonyTokenizer(args[1])
    if mode == "encode":
        in_path, out_path = args[2], args[3]
        harmony = "--harmony" in args[4:]
        reasoning = "low"
        if "--reasoning" in args[4:]:
            ri = args.index("--reasoning")
            if ri + 1 < len(args):
                reasoning = args[ri + 1]
        lines = []
        with open(in_path, encoding="utf-8") as fp:
            for raw in fp:
                raw = raw.rstrip("\r\n")
                if not raw:
                    continue
                txt = raw.replace("\\n", "\n")
                if harmony:
                    txt = tok.format_harmony(txt, reasoning=reasoning)
                ids = tok.encode(txt)
                lines.append(",".join(str(x) for x in ids))
        with open(out_path, "w", encoding="utf-8") as fp:
            fp.write("\n".join(lines) + "\n")
    elif mode == "decode":
        with open(args[2], encoding="utf-8") as fp:
            for raw in fp:
                raw = raw.strip()
                if not raw:
                    print("")
                    continue
                ids = [int(x) for x in raw.split(",") if x.strip()]
                print(tok.decode(ids))
    else:
        sys.exit(f"unknown mode: {mode}")


if __name__ == "__main__":
    main()
