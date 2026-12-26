"""Independent reference of gate_a.aln, which runs it: MODEL_DIR JOB, where JOB is a JSON object. Prints one JSON object.

encode: texts for the Hugging Face tokenizer. decode: id lists to turn into text. logits: file for 9 rows of raw f32
PyTorch BF16 logits, for the first encoded text and for each of 8 more tokens, with 32 greedy tokens as "gen".
awq: file for the [N, K] AutoAWQ weights of layer 0's query projection, dequantized with NumPy from the checkpoint's
FP16 scales, with [N, K] as "awq". No Alien code touches these values before the gate compares the engine with them.
"""
import json
import sys
from transformers import AutoModelForCausalLM, AutoTokenizer

mdir, job = sys.argv[1], json.loads(sys.argv[2])
tok = AutoTokenizer.from_pretrained(mdir)
out = {"ids": [tok.encode(t) for t in job.get("encode", [])], "text": [tok.decode(i) for i in job.get("decode", [])]}
if "logits" in job:
    import torch
    model, ids = AutoModelForCausalLM.from_pretrained(mdir, dtype=torch.bfloat16).to("cuda").eval(), out["ids"][0]
    with torch.no_grad():
        inp = torch.tensor([ids], device="cuda")
        first = model(inp).logits[0, -1:]
        gen = model.generate(inp, max_new_tokens=32, do_sample=False, pad_token_id=tok.eos_token_id)[0, len(ids):].tolist()
        steps = model(torch.tensor([ids + gen[:8]], device="cuda")).logits[0, len(ids):len(ids) + 8]
    torch.cat([first, steps]).float().cpu().numpy().tofile(job["logits"])
    out["gen"] = gen
if "awq" in job:
    import numpy as np
    import torch
    from safetensors import safe_open
    idx = json.load(open(f"{mdir}/model.safetensors.index.json"))["weight_map"]
    p = "model.layers.0.self_attn.q_proj"
    with safe_open(f"{mdir}/{idx[p + '.qweight']}", framework="pt") as f:
        qw = f.get_tensor(p + ".qweight").numpy().astype(np.uint32)
    with safe_open(f"{mdir}/{idx[p + '.qzeros']}", framework="pt") as f:
        qz = f.get_tensor(p + ".qzeros").numpy().astype(np.uint32)
    with safe_open(f"{mdir}/{idx[p + '.scales']}", framework="pt") as f:
        sc = f.get_tensor(p + ".scales").to(torch.float32).numpy()  # exact FP16 values in FP32
    shifts = [0, 16, 4, 20, 8, 24, 12, 28]
    K, N8 = qw.shape
    N, G = N8 * 8, qz.shape[0]
    w_q = np.zeros((K, N), dtype=np.int32)
    z_q = np.zeros((G, N), dtype=np.int32)
    for j, sh in enumerate(shifts):
        w_q[:, j::8] = ((qw >> sh) & 0xF).astype(np.int32)
        z_q[:, j::8] = ((qz >> sh) & 0xF).astype(np.int32)
    z_exp = np.repeat(z_q, 128, axis=0)
    sc_exp = np.repeat(sc, 128, axis=0)
    # Exact AutoAWQ FP16 math: (q - z) * scale_fp16 (note q==z => EXACT 0.0!)
    ((w_q - z_exp).astype(np.float32) * sc_exp).T.copy().tofile(job["awq"])  # [N, K]
    out["awq"] = [N, K]
print(json.dumps(out))
