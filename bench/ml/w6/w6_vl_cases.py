#!/usr/bin/env python3
"""Image cases, prompt encoder and answer checker for bench/ml/w6/bench_qwen3_vl_235b_tp8.aln.

  render --model-dir DIR --out-dir DIR [--max-new N]
      Renders the five Wave 5 visual test images (OCR passkey card 448x448, labeled bar chart 512x448, shapes and
      counting 448x448, Python code screenshot 640x384, 3x3 data table 768x512; bench/ml/bench_qwen3_vl_pt.py) plus a
      sixth multi-step diagram-reasoning image (768x512 zig-zag flowchart with a disconnected distractor box), writes
      each as <name>.png and raw <name>.rgb (H x W x 3 u8, row-major) and writes cases.json:
      {"cases": [{"id", "rgb", "png", "width", "height", "question", "prompt_ids", "max_new", "expect"}...],
       "stop_ids": [...]}. Prompts follow the checkpoint's chat template with one image: (H / 32) x (W / 32)
      <|image_pad|> tokens between <|vision_start|> and <|vision_end|>, then the question.
  decode --model-dir DIR --cases cases.json --results RESULTS.json
      Prints every generated answer and checks it: each "expect" group lists alternatives (case-insensitive
      substrings), and every group must match. Prints W6_VL_ANSWERS PASS when all cases pass.
Runs outside Alien (PIL, NumPy and the Hugging Face tokenizer); Alien only sees RGB bytes and token IDs.
"""
import argparse
import json
import os
import sys

import numpy as np
from PIL import Image, ImageDraw
from transformers import AutoTokenizer

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from bench_qwen3_vl_pt import _load_font, generate_test_images  # noqa: E402  (the Wave 5 renderer)

EXPECT = {
    "ocr_passkey": [["ORION-8472"], ["NORDIC-9"]],
    "bar_chart": [["Delta"], ["85"]],
    "shapes_count": [["3 red", "three red"], ["2 blue", "two blue"], ["1 green", "one green"]],
    "code_snippet": [["52"]],
    "data_table": [["15"], ["25"], ["30"], ["70"]],
    "flowchart_math": [["144"]],
}


def _arrow(d, a, b, col=(40, 40, 40)):
    """Line a -> b with a filled head at b."""
    d.line([a, b], fill=col, width=5)
    (x0, y0), (x1, y1) = a, b
    vx, vy = x1 - x0, y1 - y0
    n = max((vx * vx + vy * vy) ** 0.5, 1.0)
    ux, uy = vx / n, vy / n
    px, py = -uy, ux
    tip = (x1, y1)
    d.polygon([tip, (x1 - 22 * ux + 11 * px, y1 - 22 * uy + 11 * py), (x1 - 22 * ux - 11 * px, y1 - 22 * uy - 11 * py)],
              fill=col)


def flowchart_image():
    """768 x 512 zig-zag flowchart: START 7 -> x 6 -> + 18 -> / 4 -> - 3 -> square -> END (= 144), plus a
    disconnected 'x 100' box that must be ignored."""
    img = Image.new("RGB", (768, 512), (250, 250, 247))
    d = ImageDraw.Draw(img)
    d.text((170, 18), "Signal Processing Pipeline", fill=(25, 35, 70), font=_load_font(True, False, 32))
    f = _load_font(True, False, 30)
    boxes = {  # name: (x0, y0, x1, y1, label, fill)
        "start": (40, 90, 200, 170, "START: 7", (205, 235, 205)),
        "mul": (300, 90, 460, 170, "x 6", (210, 225, 250)),
        "add": (560, 90, 720, 170, "+ 18", (210, 225, 250)),
        "div": (560, 300, 720, 380, "÷ 4", (210, 225, 250)),
        "sub": (300, 300, 460, 380, "- 3", (210, 225, 250)),
        "sq": (40, 300, 200, 380, "square", (210, 225, 250)),
        "end": (40, 430, 200, 495, "END = ?", (250, 220, 200)),
        "decoy": (330, 205, 430, 260, "x 100", (235, 235, 235)),
    }
    for name, (x0, y0, x1, y1, label, fill) in boxes.items():
        dashed = name == "decoy"
        d.rounded_rectangle([x0, y0, x1, y1], radius=14, fill=fill, outline=(150, 150, 150) if dashed else (30, 30, 30),
                            width=2 if dashed else 4)
        tw = d.textlength(label, font=f)
        d.text(((x0 + x1 - tw) / 2, (y0 + y1) / 2 - 17), label, fill=(15, 15, 15), font=f)
    _arrow(d, (200, 130), (298, 130))
    _arrow(d, (460, 130), (558, 130))
    _arrow(d, (640, 170), (640, 298))
    _arrow(d, (560, 340), (462, 340))
    _arrow(d, (300, 340), (202, 340))
    _arrow(d, (120, 380), (120, 428))
    question = ("Follow the arrows from START through every connected box in order, applying each operation to the "
                "running value (ignore any box that no arrow reaches). What number arrives at END? Show each "
                "intermediate value briefly, then give the final number.")
    return img, question


def chat_ids(tok, question, n_img):
    """Chat-template prompt with one image of n_img merged visual tokens."""
    text = ("<|im_start|>user\n<|vision_start|>" + "<|image_pad|>" * n_img + "<|vision_end|>" + question +
            "<|im_end|>\n<|im_start|>assistant\n")
    ids = tok.encode(text, add_special_tokens=False)
    pad = tok.convert_tokens_to_ids("<|image_pad|>")
    if ids.count(pad) != n_img:
        raise SystemExit(f"tokenizer produced {ids.count(pad)} image pads, expected {n_img}")
    return ids


def render(args):
    os.makedirs(args.out_dir, exist_ok=True)
    tok = AutoTokenizer.from_pretrained(args.model_dir)
    base = generate_test_images(args.out_dir)   # writes img_<i>_<name>.png / .rgb
    items = [(m["name"], m["question"], m["png"], m["rgb"], m["width"], m["height"]) for m in base]
    img, question = flowchart_image()
    png = os.path.join(args.out_dir, "img_5_flowchart_math.png")
    rgb = os.path.join(args.out_dir, "img_5_flowchart_math.rgb")
    img.save(png)
    with open(rgb, "wb") as fh:
        fh.write(np.asarray(img, dtype=np.uint8).tobytes())
    items.append(("flowchart_math", question, png, rgb, 768, 512))
    cases = []
    for name, q, png, rgb, w, h in items:
        if w % 32 or h % 32:
            raise SystemExit(f"{name}: {w}x{h} is not a multiple of 32")
        if os.path.getsize(rgb) != w * h * 3:
            raise SystemExit(f"{name}: raw RGB size mismatch")
        cases.append({"id": name, "rgb": os.path.abspath(rgb), "png": os.path.abspath(png), "width": w, "height": h,
                      "question": q, "prompt_ids": chat_ids(tok, q, (h // 32) * (w // 32)), "max_new": args.max_new,
                      "expect": EXPECT[name]})
    stops = [tok.convert_tokens_to_ids("<|im_end|>"), tok.convert_tokens_to_ids("<|endoftext|>")]
    with open(os.path.join(args.out_dir, "cases.json"), "w") as fh:
        json.dump({"cases": cases, "stop_ids": stops}, fh)
    for c in cases:
        print(f"{c['id']}: {c['width']}x{c['height']} prompt_tokens={len(c['prompt_ids'])}")


def check(text, groups):
    low = text.lower()
    return all(any(alt.lower() in low for alt in g) for g in groups)


def decode(args):
    tok = AutoTokenizer.from_pretrained(args.model_dir)
    cases = {c["id"]: c for c in json.load(open(args.cases))["cases"]}
    res = json.load(open(args.results))
    ok_all = True
    for r in res["results"]:
        c = cases[r["id"]]
        text = tok.decode(r["gen_ids"], skip_special_tokens=True).strip()
        ok = check(text, c["expect"])
        ok_all &= ok
        print(f"=== [{r['id']}] {c['width']}x{c['height']} prompt_tokens={r['prompt_len']} gen_tokens={len(r['gen_ids'])} "
              f"expect={c['expect']} {'PASS' if ok else 'FAIL'}")
        print(f"Q: {c['question']}")
        print(text)
    print("W6_VL_ANSWERS " + ("PASS" if ok_all and len(res["results"]) == len(cases) else "FAIL"))
    return 0 if ok_all else 1


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)
    r = sub.add_parser("render")
    r.add_argument("--model-dir", required=True)
    r.add_argument("--out-dir", required=True)
    r.add_argument("--max-new", type=int, default=160)
    d = sub.add_parser("decode")
    d.add_argument("--model-dir", required=True)
    d.add_argument("--cases", required=True)
    d.add_argument("--results", required=True)
    args = ap.parse_args()
    return render(args) or 0 if args.cmd == "render" else decode(args)


if __name__ == "__main__":
    sys.exit(main())
