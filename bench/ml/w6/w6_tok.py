#!/usr/bin/env python3
"""Prompt encoder / output decoder for the Wave 6 8-GPU serving benchmarks (bench/ml/w6/*.aln).

  encode --model-dir DIR --family llama3|qwen3|deepseek|llama4|kimi --out SPEC.json [--max-new N] [--needles 2048,8500]
      Applies the checkpoint's chat template (Qwen3: thinking disabled; DeepSeek-R1: the model opens its own
      <think> block, so reasoning budgets are larger) to the five standard prompts
      (coding, math, factual, reasoning, needle) and writes {"prompts": [{"id", "prompt_ids", "max_new",
      "expect"}...], "stop_ids": [...]}. Needle prompts hide a passkey at the middle of filler text padded to
      the requested token count (Llama-4: --needles 2048,10240 puts the 10K needle's passkey in the first 8192-token
      chunk and the question in the second, so only the NoPE global layers can retrieve it).
  decode --model-dir DIR --spec SPEC.json --results RESULTS.json
      Prints every generated continuation and checks each prompt's expected answer substring.
Runs outside Alien because it needs the Hugging Face tokenizer; Alien only sees token IDs. The kimi family needs no
transformers: KimiTokenizer below reads tiktoken.model and tokenizer_config.json as data (byte-level BPE with Kimi's
pre-tokenizer regex, `regex` module) and renders the checkpoint's chat template for one user message, so no code from
the checkpoint directory runs.
"""
import argparse
import base64
import json
import os
import sys

PROMPTS = [
    ("coding", "Write a Python function `is_prime(n)` that returns True if n is a prime number. "
               "Reply with only the code.", 160, "def is_prime"),
    ("math", "What is 17 * 23 + 19? Think step by step briefly, then state the final answer as a number.", 160, "410"),
    ("factual", "What is the capital city of Australia? Answer in one short sentence.", 48, "Canberra"),
    ("reasoning", "Alice is taller than Bob. Bob is taller than Carol. Is Carol taller than Alice? "
                  "Answer yes or no, then give a one-sentence reason.", 96, "No"),
]
FILLER = ("The grass is green. The sky is blue. The sun is yellow. Here we go. There and back again. ")
PASSKEY = "73914"


class KimiTokenizer:
    """tiktoken-compatible encoder / decoder for Kimi-K2 (163584 byte-level BPE ranks + 256 special IDs)."""

    PAT = "|".join([
        r"""[\p{Han}]+""",
        r"""[^\r\n\p{L}\p{N}]?[\p{Lu}\p{Lt}\p{Lm}\p{Lo}\p{M}&&[^\p{Han}]]*[\p{Ll}\p{Lm}\p{Lo}\p{M}&&[^\p{Han}]]+"""
        r"""(?i:'s|'t|'re|'ve|'m|'ll|'d)?""",
        r"""[^\r\n\p{L}\p{N}]?[\p{Lu}\p{Lt}\p{Lm}\p{Lo}\p{M}&&[^\p{Han}]]+[\p{Ll}\p{Lm}\p{Lo}\p{M}&&[^\p{Han}]]*"""
        r"""(?i:'s|'t|'re|'ve|'m|'ll|'d)?""",
        r"""\p{N}{1,3}""",
        r""" ?[^\s\p{L}\p{N}]+[\r\n]*""",
        r"""\s*[\r\n]+""",
        r"""\s+(?!\S)""",
        r"""\s+""",
    ])
    SYSTEM = "You are Kimi, an AI assistant created by Moonshot AI."

    def __init__(self, model_dir):
        import regex
        self.ranks = {}
        with open(os.path.join(model_dir, "tiktoken.model"), "rb") as f:
            for line in f:
                tok, rank = line.split()
                self.ranks[base64.b64decode(tok)] = int(rank)
        self.inv = {v: k for k, v in self.ranks.items()}
        added = json.load(open(os.path.join(model_dir, "tokenizer_config.json")))["added_tokens_decoder"]
        n = len(self.ranks)
        self.special = {added[str(i)]["content"] if str(i) in added else f"<|reserved_token_{i}|>": i
                        for i in range(n, n + 256)}
        self.special_inv = {v: k for k, v in self.special.items()}
        self.pat = regex.compile(self.PAT, flags=regex.V1)
        self.spat = regex.compile("|".join(regex.escape(t) for t in sorted(self.special, key=len, reverse=True)))
        self.eos_token_id = self.special["[EOS]"]

    def _bpe(self, piece):
        if piece in self.ranks:
            return [self.ranks[piece]]
        parts = list(range(len(piece) + 1))
        while len(parts) > 2:
            best, at = None, -1
            for i in range(len(parts) - 2):
                r = self.ranks.get(piece[parts[i]:parts[i + 2]])
                if r is not None and (best is None or r < best):
                    best, at = r, i
            if best is None:
                break
            del parts[at + 1]
        return [self.ranks[piece[parts[i]:parts[i + 1]]] for i in range(len(parts) - 1)]

    def encode(self, text):
        out, pos = [], 0
        for m in list(self.spat.finditer(text)) + [None]:
            seg = text[pos:m.start()] if m else text[pos:]
            for piece in self.pat.findall(seg):
                out.extend(self._bpe(piece.encode("utf-8")))
            if m:
                out.append(self.special[m.group(0)])
                pos = m.end()
        return out

    def decode(self, ids, skip_special_tokens=True):
        b = b"".join(self.inv[i] if i in self.inv else
                     (b"" if skip_special_tokens else self.special_inv.get(i, "").encode()) for i in ids)
        return b.decode("utf-8", errors="replace")

    def chat_ids(self, text):
        """The checkpoint chat template for one user message plus the generation prompt."""
        return self.encode(f"<|im_system|>system<|im_middle|>{self.SYSTEM}<|im_end|>"
                           f"<|im_user|>user<|im_middle|>{text}<|im_end|><|im_assistant|>assistant<|im_middle|>")

    def convert_tokens_to_ids(self, t):
        return self.special[t]


def load_tokenizer(model_dir, family):
    if family == "kimi":
        return KimiTokenizer(model_dir)
    from transformers import AutoTokenizer
    return AutoTokenizer.from_pretrained(model_dir)


def chat(tok, family, text):
    if family == "kimi":
        return tok.chat_ids(text)
    msgs = [{"role": "user", "content": text}]
    kw = {"enable_thinking": False} if family == "qwen3" else {}
    return tok.apply_chat_template(msgs, add_generation_prompt=True, tokenize=True, **kw)


def needle_prompt(tok, family, target):
    question = ("There is a secret passkey hidden in the following text. Read it and remember it.\n\n")
    tail = "\n\nWhat is the secret passkey? Answer with just the number."
    needle = f" The secret passkey is {PASSKEY}. Remember it. {PASSKEY} is the passkey. "
    reps = 1
    while True:
        half = FILLER * reps
        ids = chat(tok, family, question + half + needle + half + tail)
        if len(ids) >= target:
            return ids
        reps = max(reps + 1, int(reps * target / max(len(ids), 1)))


# DeepSeek-R1's coding prompt asks for a prime sieve.
R1_CODING = ("coding", "Write a clean Python function `sieve(n)` that returns the list of all primes <= n using the "
                       "Sieve of Eratosthenes. Reply with only the code.", 160, "def sieve")
# DeepSeek-R1 reasons in <think> ... </think> before answering: per-prompt decode budgets.
R1_BUDGET = {"coding": 2048, "math": 1536, "factual": 768, "reasoning": 1024, "needle": 768}
# Kimi-K2-Instruct answers directly (no thinking block); room for a commented sieve and a worked sum.
KIMI_BUDGET = {"coding": 384, "math": 384, "factual": 64, "reasoning": 160, "needle": 32}


def encode(args):
    tok = load_tokenizer(args.model_dir, args.family)
    table = {"deepseek": R1_BUDGET, "kimi": KIMI_BUDGET}.get(args.family)
    budget = lambda pid, n: table.get(pid, n) if table else min(args.max_new, n)
    sieve = args.family in ("deepseek", "kimi")
    prompts = [{"id": pid, "prompt_ids": chat(tok, args.family, text), "max_new": budget(pid, n), "expect": exp}
               for pid, text, n, exp in ([R1_CODING] + PROMPTS[1:] if sieve else PROMPTS)]
    for n in [int(x) for x in args.needles.split(",") if x]:
        prompts.append({"id": f"needle_{n}", "prompt_ids": needle_prompt(tok, args.family, n),
                        "max_new": table["needle"] if table else 16, "expect": PASSKEY})
    if args.family == "llama3":
        stop = [128001, 128008, 128009]
    elif args.family == "llama4":
        stop = [200001, 200007, 200008]
    elif args.family == "deepseek":
        stop = [tok.eos_token_id]
    elif args.family == "kimi":
        stop = [tok.convert_tokens_to_ids("<|im_end|>"), tok.eos_token_id]
    else:
        stop = [tok.convert_tokens_to_ids("<|im_end|>"), tok.convert_tokens_to_ids("<|endoftext|>")]
    with open(args.out, "w", encoding="ascii") as f:
        json.dump({"prompts": prompts, "stop_ids": stop}, f)
    for p in prompts:
        print(f"{p['id']}: {len(p['prompt_ids'])} prompt tokens, max_new {p['max_new']}")


def decode(args):
    tok = load_tokenizer(args.model_dir, args.family)
    spec = {p["id"]: p for p in json.load(open(args.spec, encoding="ascii"))["prompts"]}
    res = json.load(open(args.results, encoding="ascii"))
    ok_all = True
    for r in res["results"]:
        text = tok.decode(r["gen_ids"], skip_special_tokens=True)
        if args.answer_only and "</think>" in text:
            text = text.split("</think>", 1)[1]
        exp = spec[r["id"]]["expect"]
        ok = exp in text
        ok_all &= ok
        print(f"=== [{r['id']}] prompt_tokens={r['prompt_len']} gen_tokens={len(r['gen_ids'])} "
              f"expect={exp!r} {'PASS' if ok else 'MISS'}")
        print(tok.decode(r["gen_ids"], skip_special_tokens=True).strip() if args.answer_only else text.strip())
    print("W6_GENERATION_ANSWERS " + ("PASS" if ok_all else "PARTIAL"))
    return 0


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)
    e = sub.add_parser("encode")
    e.add_argument("--model-dir", required=True)
    e.add_argument("--family", choices=["llama3", "qwen3", "deepseek", "llama4", "kimi"], required=True)
    e.add_argument("--out", required=True)
    e.add_argument("--max-new", type=int, default=160)
    e.add_argument("--needles", default="2048")
    d = sub.add_parser("decode")
    d.add_argument("--model-dir", required=True)
    d.add_argument("--spec", required=True)
    d.add_argument("--results", required=True)
    d.add_argument("--family", choices=["llama3", "qwen3", "deepseek", "kimi"], default="")
    d.add_argument("--answer-only", action="store_true",
                   help="check the expected substring after </think> (reasoning models); prints the full text")
    args = ap.parse_args()
    return encode(args) if args.cmd == "encode" else decode(args)


if __name__ == "__main__":
    sys.exit(main())
