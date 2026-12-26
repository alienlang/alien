#!/usr/bin/env python3
"""HuggingFace reference worker of gate_a_parity.aln: gate_a_parity.py tokenize|text|vision <model dir> <work dir>.

tokenize: texts.txt -> tokens.txt. text: seqs.txt, or vision: rgb.bin (384x384 RGB) -> fp32.bin and bf16.bin, which hold
L2-normalized float32 rows.
"""

import sys
from pathlib import Path

import numpy as np
import torch
import torch.nn.functional as F
from transformers import AutoModel, AutoTokenizer, SiglipVisionModel

mode, mdir, work = sys.argv[1], sys.argv[2], Path(sys.argv[3])
if mode not in ("tokenize", "text", "vision"):
    sys.exit(f"unknown mode: {mode}")
if mode == "tokenize":
    tok = AutoTokenizer.from_pretrained(mdir)
    ids = [tok.encode(t, add_special_tokens=False) for t in (work / "texts.txt").read_text().splitlines()]
    (work / "tokens.txt").write_text("".join(" ".join(map(str, s)) + "\n" for s in ids))
    sys.exit()

for name, dtype in (("fp32", torch.float32), ("bf16", torch.bfloat16)):
    with torch.no_grad():
        if mode == "text":
            # One sequence at a time, so that there is no padding.
            model = AutoModel.from_pretrained(mdir, torch_dtype=dtype).cuda().eval()
            seqs = [[int(i) for i in line.split()] for line in (work / "seqs.txt").read_text().splitlines()]
            inps = [torch.tensor([s], dtype=torch.long, device="cuda") for s in seqs]
            h = torch.stack([model(input_ids=inp).last_hidden_state[0, -1].float() for inp in inps])
        else:
            model = SiglipVisionModel.from_pretrained(mdir, torch_dtype=dtype).cuda().eval()
            rgb = torch.from_numpy(np.fromfile(work / "rgb.bin", dtype=np.uint8).reshape(-1, 384, 384, 3))
            pixels = (rgb.permute(0, 3, 1, 2).float() / 255.0 - 0.5) / 0.5
            h = model(pixel_values=pixels.to(dtype).cuda()).pooler_output.float()
        F.normalize(h, p=2, dim=-1).cpu().numpy().tofile(work / f"{name}.bin")
    del model
    torch.cuda.empty_cache()
