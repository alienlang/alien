#!/usr/bin/env python3
"""Export static PyTorch models to FX IR v1 and safetensors (PyTorch + stdlib).
Commands: fixture NAME DIR, export MODULE:FACTORY DIR, bench MODULE:FACTORY REPS."""
import argparse, array, copy, ctypes, importlib, json, math, operator, os, re, stat, struct, sys, tempfile, time
from pathlib import Path
for _k in ("OMP_NUM_THREADS", "MKL_NUM_THREADS", "OPENBLAS_NUM_THREADS"):
    os.environ.setdefault(_k, "1")
import torch, torch.nn as nn, torch.nn.functional as F
ID_RE = re.compile(r"[A-Za-z_][A-Za-z0-9_]{0,95}")
DT = {torch.float32: "f32", torch.int64: "i64", torch.int32: "i32"}
ST = {"f32": ("F32", 4), "i64": ("I64", 8), "i32": ("I32", 4)}
def info_of(t):
    if not isinstance(t, torch.Tensor) or t.layout != torch.strided or t.dtype not in DT:
        raise ValueError("expected a strided f32, i32 or i64 tensor")
    sh = list(t.shape)
    if len(sh) > 8 or any(type(d) is not int or d <= 0 for d in sh) or math.prod(sh) > 16777216:
        raise ValueError(f"bad or oversized shape {sh}")
    return {"dtype": DT[t.dtype], "shape": sh}
def clean(name):
    s = re.sub(r"[^A-Za-z0-9_]", "_", str(name)) or "v"
    return ("v_" + s if s[0].isdigit() or s == "__metadata__" else s)[:90]
def open_staged(path):
    """Create a new staging file without following a link or clobbering an entry."""
    flags = os.O_WRONLY | os.O_CREAT | os.O_EXCL | getattr(os, "O_NOFOLLOW", 0)
    return os.fdopen(os.open(path, flags, 0o644), "wb")
def write_safetensors(path, tensors):
    """Write bounded little-endian safetensors without NumPy or a codec package."""
    hdr, off = {}, 0
    for k, t in tensors.items():
        if k == "__metadata__" or not ID_RE.fullmatch(k): raise ValueError(f"bad id {k!r}")
        d = info_of(t); ty, width = ST[d["dtype"]]; n = t.numel() * width
        hdr[k] = {"dtype": ty, "shape": d["shape"], "data_offsets": [off, off + n]}; off += n
        if ty == "F32" and not torch.isfinite(t).all().item(): raise ValueError(f"non-finite tensor {k}")
    raw = json.dumps(hdr, separators=(",", ":"), sort_keys=True).encode(); raw += b" " * (-len(raw) % 8)
    if len(hdr) > 1024 or len(raw) > 1048576 or off + len(raw) + 8 > 134217728:
        raise ValueError("safetensors file exceeds profile limits")
    with open_staged(path) as f:
        f.write(struct.pack("<Q", len(raw))); f.write(raw)
        for k, value in tensors.items():
            t = value.detach().cpu().resolve_neg().contiguous(); start, end = hdr[k]["data_offsets"]
            chunk = ctypes.string_at(t.data_ptr(), end - start)
            if sys.byteorder != "little":
                a = array.array("Q" if t.element_size() == 8 else "I", chunk); a.byteswap(); chunk = a.tobytes()
            f.write(chunk)
def flatten_out(v):
    if isinstance(v, dict): v = tuple(v.values())
    return [t for x in v for t in flatten_out(x)] if isinstance(v, (tuple, list)) else [v]
class Exporter:
    def __init__(self, module, examples):
        self.mod, self.examples = module, list(examples)
        self.inputs, self.itensors, self.weights, self.wtensors = [], {}, [], {}
        self.nodes, self.by_id, self.ids, self.consts, self.used = [], {}, {}, {}, set()
        self.mod_state, self.constants = {}, {}
    def uniq(self, base):
        base = clean(base)
        if base not in self.used: self.used.add(base); return base
        i = 1
        while f"{base}_{i}" in self.used: i += 1
        self.used.add(f"{base}_{i}"); return f"{base}_{i}"
    def add_weight(self, i, t):
        i = self.uniq(i); d = info_of(t)
        self.wtensors[i] = t.detach().cpu(); self.weights.append({"id": i, **d})
        self.by_id[i] = d; return i
    def const(self, v):
        v = float(v)
        if not math.isfinite(v): raise ValueError("non-finite scalar constant")
        key = struct.pack("<f", v).hex()
        if key not in self.consts: self.consts[key] = self.add_weight("c_" + key, torch.tensor(v, dtype=torch.float32))
        return self.consts[key]
    def emit(self, base, op, args, shape, dtype, attrs=None):
        i = self.uniq(base); d = {"dtype": dtype, "shape": list(shape)}
        self.nodes.append({"id": i, **d, "op": op, "args": list(args), "attrs": attrs or {}}); self.by_id[i] = d; return i
    def val(self, node, captured):
        v = captured.get(node) if node in captured else node.meta.get("val")
        return v[0] if isinstance(v, (tuple, list)) else v
    def resolve(self, a, captured):
        if isinstance(a, torch.fx.Node):
            r = self.ids.get(a)
            if not isinstance(r, str): raise ValueError(f"unresolved tuple/void value {a.name}")
            return r
        if isinstance(a, torch.Tensor): return self.add_weight("literal", a)
        if type(a) in (int, float): return self.const(a)
        if a is None: return None
        raise ValueError(f"unsupported argument {a!r}")
    def norm_axis(self, a, rank):
        a = int(a); a += rank if a < 0 else 0
        if not 0 <= a < rank: raise ValueError("axis out of range")
        return a
    def axes_of(self, dims, rank):
        if dims is None: return []
        if isinstance(dims, int): dims = [dims]
        return [self.norm_axis(d, rank) for d in dims]
    def get_attr_tensor(self, target):
        value = self.mod
        for part in target.split("."): value = getattr(value, part)
        return value
def op_suffix(target):
    if isinstance(target, torch._ops.OpOverload):
        ns, name = target.name().split("::", 1)
        if ns == "aten" and not target._schema.is_mutable: return name.split(".")[0]
    name = getattr(target, "__name__", "")
    if target is operator.truediv: return "div"
    if name and any(getattr(lib, name, None) is target for lib in (torch, F, operator)): return name
    raise ValueError(f"unsupported FX target {target!r}")
def translate(exp, graph, captured, sig=None):
    specs = list(sig.input_specs) if sig is not None else []; ui = 0
    for idx, node in enumerate(graph.nodes):
        if node.op != "placeholder": break
        kind = specs[idx].kind.name if sig is not None else "USER_INPUT"
        if kind in ("PARAMETER", "BUFFER", "CONSTANT_TENSOR"):
            target = specs[idx].target
            tensor = exp.mod_state.get(target, exp.constants.get(target))
            if tensor is None: raise ValueError(f"missing weight tensor for {node.target}")
            exp.ids[node] = exp.add_weight(node.target, tensor)
        else:
            if kind != "USER_INPUT" or ui >= len(exp.examples): raise ValueError("unsupported FX placeholder")
            t = exp.examples[ui]; ui += 1; i = exp.uniq(clean(node.target)); d = info_of(t)
            exp.inputs.append({"id": i, **d}); exp.itensors[i] = t.detach().cpu(); exp.by_id[i] = d; exp.ids[node] = i
    if ui != len(exp.examples): raise ValueError("example input count does not match placeholders")
    for node in graph.nodes:
        if node.op not in ("placeholder", "output"):
            translate_node(exp, node, captured)
    out_node = [n for n in graph.nodes if n.op == "output"][0]; outs, seen = [], {}
    for v in flatten_out(out_node.args[0]):
        if not isinstance(v, torch.fx.Node): raise ValueError("non-tensor graph output")
        i = exp.resolve(v, captured)
        if i in seen:
            d = exp.by_id[i]; i = exp.emit(i + "_reshape", "reshape", [i], d["shape"], d["dtype"])
        seen[i] = True; d = exp.by_id[i]; outs.append({"id": i, **d})
    return outs
def translate_node(exp, node, captured):
    target, op = node.target, node.op
    if op == "get_attr": exp.ids[node] = exp.add_weight(target, exp.get_attr_tensor(str(target))); return
    if op == "call_module": translate_module(exp, node, captured); return
    if op == "call_method":
        translate_call(exp, node, str(target), captured); return
    if op != "call_function": raise ValueError(f"unsupported node op {op} {target}")
    if target is operator.getitem:
        src, idx = node.args; r = exp.ids.get(src)
        if isinstance(r, list) and type(idx) is int and -len(r) <= idx < len(r):
            if r[idx] is None and node.users: raise ValueError("unsupported auxiliary tuple result")
            exp.ids[node] = r[idx]; return
        if isinstance(r, str): exp.ids[node] = tensor_subscript(exp, r, idx, node.name); return
        if isinstance(r, (tuple, torch.Size)) and type(idx) is int: exp.ids[node] = r[idx]; return
        raise ValueError("unsupported FX tuple projection")
    if target is getattr and node.args[1] in ("shape", "ndim"):
        exp.ids[node] = captured[node]; return
    suffix = op_suffix(target)
    if suffix in ("embedding_bag", "_embedding_bag", "_embedding_bag_forward_only"):
        translate_embedding_bag(exp, node, captured, target is F.embedding_bag); return
    if suffix in ("layer_norm", "native_layer_norm"): translate_layer_norm(exp, node, captured); return
    translate_call(exp, node, suffix, captured)
def tensor_subscript(exp, src, index, name):
    d = exp.by_id[src]; dims, out = list(d["shape"]), []
    ix = index if isinstance(index, tuple) else (index,)
    missing = len(dims) - sum(x is not None and x is not Ellipsis for x in ix)
    if missing < 0 or sum(x is Ellipsis for x in ix) > 1: raise ValueError("invalid tensor index")
    parts = [y for x in ix for y in ((slice(None),) * missing if x is Ellipsis else (x,))]; axis = 0
    for x in parts:
        if x is None: out.append(1); continue
        n = dims[axis]; scalar = type(x) is int
        if scalar: x = slice(x % n, x % n + 1) if -n <= x < n else slice(0, 0)
        if not isinstance(x, slice): raise ValueError("unsupported advanced tensor index")
        start, stop, step = x.indices(n)
        if step <= 0 or start >= stop: raise ValueError("unsupported empty or reversed slice")
        if (start, stop, step) != (0, n, 1):
            dims[axis] = len(range(start, stop, step))
            src = exp.emit(name, "slice", [src], dims, d["dtype"], {"axis": axis, "start": start, "end": stop, "step": step})
        if not scalar: out.append(dims[axis])
        axis += 1
    out += dims[axis:]
    return exp.emit(name, "reshape", [src], out, d["dtype"]) if out != dims else src
def translate_call(exp, node, suffix, captured):
    args, kw = list(node.args), dict(node.kwargs)
    if suffix in ("size", "dim", "numel") and node in captured: exp.ids[node] = captured[node]; return
    if kw.get("out") is not None or kw.get("inplace", False): raise ValueError("mutating variants are unsupported")
    d = info_of(exp.val(node, captured)); rank = len(d["shape"])
    R = lambda a: exp.resolve(a, captured); first = lambda: R(args[0])
    if suffix in ("zeros", "ones", "full"):
        fill = 0 if suffix == "zeros" else 1 if suffix == "ones" else args[1] if len(args) > 1 else kw["fill_value"]
        dt = {"f32": torch.float32, "i64": torch.int64, "i32": torch.int32}[d["dtype"]]
        exp.ids[node] = exp.add_weight(node.name, torch.full(d["shape"], fill, dtype=dt)); return
    if suffix == "linear":
        a = [R(args[0]), R(args[1])]
        bias = args[2] if len(args) > 2 else kw.pop("bias", None)
        if kw: raise ValueError("unsupported linear options")
        if bias is not None: a.append(R(bias))
        exp.ids[node] = exp.emit(node.name, "linear", a, d["shape"], d["dtype"]); return
    if suffix == "addmm":
        beta = args[3] if len(args) > 3 else kw.get("beta", 1); alpha = args[4] if len(args) > 4 else kw.get("alpha", 1)
        if float(beta) != 1 or float(alpha) != 1: raise ValueError("addmm only supports alpha=beta=1")
        exp.ids[node] = exp.emit(node.name, "addmm", [R(a) for a in args[:3]], d["shape"], d["dtype"]); return
    if suffix in ("mm", "matmul", "bmm"):
        exp.ids[node] = exp.emit(node.name, "matmul" if suffix == "mm" else suffix, [R(a) for a in args[:2]], d["shape"], d["dtype"]); return
    if suffix in ("relu", "gelu", "silu", "sigmoid", "tanh", "exp"):
        if suffix == "gelu":
            ap = args[1] if len(args) > 1 else kw.get("approximate", "none")
            if ap not in (None, "none"): raise ValueError("only exact GELU is supported")
        exp.ids[node] = exp.emit(node.name, suffix, [first()], d["shape"], d["dtype"]); return
    if suffix in ("add", "sub", "mul", "div"):
        opt = "alpha" if suffix in ("add", "sub") else "rounding_mode" if suffix == "div" else ""
        default = 1 if opt == "alpha" else None
        extra = args[2] if len(args) == 3 else kw.pop(opt, default)
        if extra != default or kw or len(args) not in (2, 3): raise ValueError(f"unsupported {suffix} options")
        exp.ids[node] = exp.emit(node.name, suffix, [R(a) for a in args[:2]], d["shape"], d["dtype"]); return
    if suffix == "cat":
        ids = [R(a) for a in args[0]]; dim = args[1] if len(args) > 1 else kw.get("dim", 0)
        exp.ids[node] = exp.emit(node.name, "cat", ids, d["shape"], d["dtype"], {"axis": exp.norm_axis(dim, len(exp.by_id[ids[0]]["shape"]))}); return
    if suffix in ("split", "split_with_sizes"):
        sizes = args[1] if len(args) > 1 else kw.get("split_size_or_sections", kw.get("split_size"))
        dim, src = (args[2] if len(args) > 2 else kw.get("dim", 0)), first()
        in_shape = exp.by_id[src]["shape"]; dim = exp.norm_axis(dim, len(in_shape)); total = in_shape[dim]
        chunks = range(0, total, sizes) if type(sizes) is int and sizes > 0 else None
        widths = [min(sizes, total - start) for start in chunks] if chunks is not None else sizes
        if not isinstance(widths, (list, tuple)) or any(type(c) is not int or c < 1 for c in widths) or sum(widths) != total: raise ValueError("invalid split sizes")
        outs, start = [], 0
        for c in widths:
            sh = list(in_shape); sh[dim] = c
            outs.append(exp.emit(node.name, "slice", [src], sh, d["dtype"], {"axis": dim, "start": start, "end": start + c, "step": 1})); start += c
        exp.ids[node] = outs; return
    if suffix == "slice":
        src = first(); in_shape = exp.by_id[src]["shape"]; dim = exp.norm_axis(args[1] if len(args) > 1 else kw.get("dim", 0), len(in_shape)); n = in_shape[dim]
        start = args[2] if len(args) > 2 else kw.get("start", 0); end = args[3] if len(args) > 3 else kw.get("end", n); step = args[4] if len(args) > 4 else kw.get("step", 1)
        start = 0 if start is None else int(start); end = n if end is None else int(end)
        start += n if start < 0 else 0; end += n if end < 0 else 0; start, end = max(0, start), max(0, min(n, end))
        if int(step) <= 0: raise ValueError("slice step must be positive")
        exp.ids[node] = exp.emit(node.name, "slice", [src], d["shape"], d["dtype"], {"axis": dim, "start": start, "end": end, "step": int(step)}); return
    if suffix == "select":
        i = [slice(None)] * len(exp.by_id[first()]["shape"]); i[int(args[1])] = args[2]
        exp.ids[node] = tensor_subscript(exp, first(), tuple(i), node.name); return
    if suffix in ("view", "reshape", "squeeze", "unsqueeze", "flatten", "clone", "contiguous", "detach"):
        exp.ids[node] = exp.emit(node.name, "reshape", [first()], d["shape"], d["dtype"]); return
    if suffix == "expand":
        exp.ids[node] = exp.emit(node.name, "expand", [first()], d["shape"], d["dtype"]); return
    if suffix in ("t", "transpose", "permute"):
        in_shape = exp.by_id[first()]["shape"]; r = len(in_shape)
        if suffix == "t" and r <= 2: axes = list(range(r))[::-1]
        elif suffix == "t": raise ValueError("t() requires rank at most two")
        elif suffix == "transpose":
            axes = list(range(r)); a, b = exp.norm_axis(args[1], r), exp.norm_axis(args[2], r); axes[a], axes[b] = axes[b], axes[a]
        else:
            ax = args[1] if len(args) == 2 and isinstance(args[1], (tuple, list)) else (args[1:] or kw.get("dims"))
            axes = [exp.norm_axis(a, r) for a in ax]
        exp.ids[node] = exp.emit(node.name, "permute", [first()], d["shape"], d["dtype"], {"axes": axes}); return
    if suffix in ("sum", "mean"):
        if kw.get("dtype") not in (None, torch.float32): raise ValueError("only f32 reductions are supported")
        dims = args[1] if len(args) > 1 else kw.get("dim", None); keep = args[2] if len(args) > 2 else kw.get("keepdim", False)
        exp.ids[node] = exp.emit(node.name, suffix, [first()], d["shape"], d["dtype"], {"axes": exp.axes_of(dims, len(exp.by_id[first()]["shape"])), "keepdim": 1 if keep else 0}); return
    if suffix in ("softmax", "_softmax"):
        if kw.get("dtype") not in (None, torch.float32) or suffix == "_softmax" and len(args) > 2 and args[2]: raise ValueError("unsupported softmax dtype")
        dim = args[1] if len(args) > 1 else kw.get("dim")
        if dim is None:
            if node.target is not F.softmax:
                raise ValueError("softmax requires an explicit dimension")
            # The legacy functional API chooses its default axis by rank, not from the end.
            dim = 0 if rank in (0, 1, 3) else 1
        exp.ids[node] = exp.emit(node.name, "softmax", [first()], d["shape"], d["dtype"], {"axis": exp.norm_axis(dim, rank)}); return
    raise ValueError(f"unsupported op {suffix!r} in node {node.name}")
def translate_layer_norm(exp, node, captured):
    args, kw = list(node.args), dict(node.kwargs); x = exp.resolve(args[0], captured)
    shape = list(args[1] if len(args) > 1 else kw.get("normalized_shape")); w = args[2] if len(args) > 2 else kw.get("weight"); b = args[3] if len(args) > 3 else kw.get("bias"); eps = args[4] if len(args) > 4 else kw.get("eps", 1e-5)
    a = [x, exp.add_weight("ln_ones", torch.ones(shape, dtype=torch.float32)) if w is None else exp.resolve(w, captured)]
    if b is not None: a.append(exp.resolve(b, captured))
    d = info_of(exp.val(node, captured))
    i = exp.emit(node.name, "layer_norm", a, d["shape"], d["dtype"], {"normalized_shape": [int(s) for s in shape], "eps": float(eps)})
    exp.ids[node] = [i, None, None] if isinstance(captured.get(node, node.meta.get("val")), (tuple, list)) else i
def translate_embedding_bag(exp, node, captured, functional=False):
    args, kw = list(node.args), dict(node.kwargs)
    get = lambda pos, name, default=None: args[pos] if len(args) > pos else kw.get(name, default)
    w = exp.resolve(get(1 if functional else 0, "weight"), captured)
    idx = exp.resolve(get(0 if functional else 1, "input", kw.get("indices")), captured); off = exp.resolve(get(2, "offsets"), captured)
    mode = get(5 if functional else 4, "mode", "mean" if functional else "sum")
    per = get(7 if functional else 6, "per_sample_weights"); last = get(8 if functional else 7, "include_last_offset", False)
    padding = get(9 if functional else 8, "padding_idx")
    if (padding is not None and not (padding == -1 and str(node.target).startswith("aten._embedding_bag"))) or (functional and get(3, "max_norm") is not None):
        raise ValueError("embedding_bag padding and max_norm are unsupported")
    if type(mode) is int: mode = {0: "sum", 1: "mean"}.get(mode)
    if mode not in ("sum", "mean"): raise ValueError(f"embedding_bag mode {mode!r} not supported")
    for i, nm in ((idx, "indices"), (off, "offsets")):
        if i is None or len(exp.by_id[i]["shape"]) != 1: raise ValueError(f"embedding_bag {nm} must be rank 1")
    a = [w, idx, off]
    if per is not None: a.append(exp.resolve(per, captured))
    d = info_of(exp.val(node, captured))
    i = exp.emit(node.name, "embedding_bag", a, d["shape"], d["dtype"], {"mode": mode, "last": int(last)})
    exp.ids[node] = [i, None, None, None] if isinstance(captured.get(node, node.meta.get("val")), (tuple, list)) else i
def translate_module(exp, node, captured):
    mod = exp.mod.get_submodule(str(node.target)); args = list(node.args); d = info_of(exp.val(node, captured)); R = lambda a: exp.resolve(a, captured)
    def param(name):
        t = getattr(mod, name)
        return None if t is None else exp.add_weight(f"{node.target}_{name}", t)
    if isinstance(mod, nn.Linear):
        a = [R(args[0]), param("weight")]
        if mod.bias is not None: a.append(param("bias"))
        exp.ids[node] = exp.emit(node.name, "linear", a, d["shape"], d["dtype"]); return
    if isinstance(mod, nn.LayerNorm):
        fake = type("F", (), {})(); fake.args = [args[0], list(mod.normalized_shape), mod.weight, mod.bias, mod.eps]; fake.kwargs, fake.meta, fake.name = {}, {"val": captured[node]}, node.name
        translate_layer_norm(exp, fake, {}); exp.ids[node] = exp.ids.pop(fake); return
    if isinstance(mod, (nn.ReLU, nn.GELU, nn.SiLU, nn.Sigmoid, nn.Tanh)):
        op = {"ReLU": "relu", "GELU": "gelu", "SiLU": "silu", "Sigmoid": "sigmoid", "Tanh": "tanh"}[type(mod).__name__]
        if getattr(mod, "inplace", False) or isinstance(mod, nn.GELU) and mod.approximate != "none": raise ValueError("unsupported activation variant")
        exp.ids[node] = exp.emit(node.name, op, [R(args[0])], d["shape"], d["dtype"]); return
    if isinstance(mod, nn.EmbeddingBag):
        fake = type("F", (), {})()
        fake.args = (args[0], mod.weight, args[1] if len(args) > 1 else node.kwargs.get("offsets"), mod.max_norm,
                     mod.norm_type, mod.mode, mod.scale_grad_by_freq, args[2] if len(args) > 2 else node.kwargs.get("per_sample_weights"),
                     mod.include_last_offset, mod.padding_idx)
        fake.kwargs, fake.meta, fake.name, fake.target = {}, {"val": captured[node]}, node.name, F.embedding_bag
        translate_embedding_bag(exp, fake, {}, True); exp.ids[node] = exp.ids.pop(fake); return
    raise ValueError(f"unsupported call_module {type(mod).__name__}")
def capture_shapes(gm, examples):
    out = {}
    class Rec(torch.fx.Interpreter):
        def run_node(self, n):
            r = super().run_node(n); out[n] = r; return r
    with torch.no_grad(): Rec(gm).run(*(t.clone() for t in examples)); return out
def export_graph(module, examples):
    module = copy.deepcopy(module).cpu().eval(); examples = tuple(t.detach().cpu() for t in examples)
    for t in examples: info_of(t)
    with torch.no_grad(): golden = copy.deepcopy(module)(*(t.clone() for t in examples))
    golden = flatten_out(golden)
    for t in golden: info_of(t)
    exp = Exporter(module, examples)
    try: ep = torch.export.export(module, examples)
    except Exception as exc:
        print(f"torch.export unavailable for this model ({type(exc).__name__}); trying static FX tracing", file=sys.stderr); ep = None
    if ep is not None:
        if any(spec.kind.name != "USER_OUTPUT" for spec in ep.graph_signature.output_specs): raise ValueError("model mutations are unsupported")
        exp.mod_state = dict(ep.state_dict); exp.constants = dict(ep.constants)
        outs = translate(exp, ep.graph_module.graph, {}, ep.graph_signature)
    else:
        gm = torch.fx.symbolic_trace(module); exp.mod = gm
        outs = translate(exp, gm.graph, capture_shapes(gm, examples))
    if len(outs) != len(golden) or any(info_of(t) != exp.by_id[o["id"]] for o, t in zip(outs, golden)):
        raise ValueError("graph and eager outputs disagree in count, dtype or shape")
    if len(exp.inputs) + len(exp.weights) > 1024 or len(exp.nodes) > 4096 or len(outs) > 1024:
        raise ValueError("graph exceeds profile limits")
    gold = {o["id"]: t.detach().cpu() for o, t in zip(outs, golden)}
    return {"version": 1, "inputs": exp.inputs, "weights": exp.weights, "nodes": exp.nodes, "outputs": outs}, exp.itensors, exp.wtensors, gold
def check_destination(path):
    """Allow new or regular-file members, but reject symlinks including dangling ones."""
    try:
        mode = path.lstat().st_mode
    except FileNotFoundError:
        return
    if not stat.S_ISREG(mode):
        raise ValueError(f"refusing to replace non-regular bundle member: {path}")
def write_package(graph, inputs, weights, gold, outdir):
    raw = (json.dumps(graph, separators=(",", ":"), allow_nan=False) + "\n").encode("utf-8")
    if len(raw) > 4194304: raise ValueError("graph JSON exceeds profile limit")
    out = Path(outdir)
    out.mkdir(parents=True, exist_ok=True)
    if not stat.S_ISDIR(out.lstat().st_mode):
        raise ValueError(f"bundle output must be a directory, not a symlink: {out}")
    members = (("inputs.safetensors", inputs), ("weights.safetensors", weights), ("golden.safetensors", gold))
    names = [name for name, _ in members] + ["fx_graph.json"]
    for name in names:
        check_destination(out / name)
    # Stage the entire bundle before publishing. Each rename is atomic; the graph is published last.
    # Like the importer, this assumes a caller-owned directory that is not concurrently replaced.
    with tempfile.TemporaryDirectory(prefix=".fx-export-", dir=out) as staging:
        stage = Path(staging)
        for name, tensors in members:
            write_safetensors(stage / name, tensors)
        with open_staged(stage / "fx_graph.json") as f:
            f.write(raw)
        for name in names:
            check_destination(out / name)
        for name in names:
            os.replace(stage / name, out / name)
    return out
def load_factory(spec):
    if ":" not in spec: raise ValueError("factory spec must be package.module:factory")
    mod_name, name = spec.rsplit(":", 1); fn = getattr(importlib.import_module(mod_name), name); module, examples = fn()
    if not isinstance(examples, (tuple, list)): raise ValueError("factory must return (module, tuple(example_inputs))")
    return module, tuple(examples)
class SwishModel(nn.Module):
    """Swish plus LayerNorm plus a low-rank DCNv2 cross."""
    def __init__(self, d=16, r=4):
        super().__init__(); self.ln = nn.LayerNorm(d); self.down = nn.Linear(d, r, bias=False); self.up = nn.Linear(r, d); self.head = nn.Linear(d, 4)
    def forward(self, x):
        h = F.silu(self.ln(x * torch.sigmoid(x))); return self.head(x * self.up(self.down(h)) + h)
class DenseModel(nn.Module):
    """MMoE: shared experts, task-specific softmax gates, two task towers."""
    def __init__(self, d=16, e=3):
        super().__init__(); self.experts = nn.ModuleList([nn.Linear(d, d) for _ in range(e)]); self.gate_a = nn.Linear(d, e); self.gate_b = nn.Linear(d, e); self.tower_a = nn.Linear(d, 4); self.tower_b = nn.Linear(d, 4)
    def _mix(self, x, gate):
        weights = torch.softmax(gate(x), dim=-1).split(1, dim=-1); out = None
        for k, expert in enumerate(self.experts):
            w = F.gelu(expert(x)) * weights[k]; out = w if out is None else out + w
        return out
    def forward(self, x): return self.tower_a(F.gelu(self._mix(x, self.gate_a))), self.tower_b(F.gelu(self._mix(x, self.gate_b)))
class SparseModel(nn.Module):
    """EmbeddingBag (rank-1 jagged) plus a residual MLP."""
    def __init__(self, v1=24, v2=20, d=16):
        super().__init__(); self.t1 = nn.Parameter(torch.randn(v1, d) * 0.1); self.t2 = nn.Parameter(torch.randn(v2, d) * 0.1); self.mlp1 = nn.Linear(40, 40); self.mlp2 = nn.Linear(40, 40)
    def forward(self, idx1, off1, idx2, off2, w2, dense):
        e1 = F.embedding_bag(idx1, self.t1, off1, mode="mean", include_last_offset=True)
        e2 = F.embedding_bag(idx2, self.t2, off2, mode="sum", per_sample_weights=w2)
        h = torch.cat([e1, e2, dense], dim=1); return self.mlp2(F.gelu(self.mlp1(h))) + h
class DotModel(nn.Module):
    """Multi-head BMM dot interaction with a sigmoid gate."""
    def __init__(self, d=32, heads=4):
        super().__init__(); self.q = nn.Linear(d, d, bias=False); self.k = nn.Linear(d, d, bias=False); self.v = nn.Linear(d, d, bias=False); self.out = nn.Linear(d, 8); self.score = nn.Linear(heads * heads, 4); self.heads = heads
    def forward(self, x):
        b = x.shape[0]; q = self.q(x).reshape(b, self.heads, -1); k = self.k(x).reshape(b, self.heads, -1).permute(0, 2, 1)
        s = torch.sigmoid(torch.bmm(q, k)); h = torch.bmm(s, self.v(x).reshape(b, self.heads, -1)).reshape(b, -1)
        cal = torch.addmm(self.score.bias, s.reshape(b, -1), self.score.weight.t())
        return self.out(h), cal + 0.1 * s.mean(dim=2).sum(dim=1, keepdim=True)
def swish_model(): torch.manual_seed(0); return SwishModel(), (torch.randn(3, 16),)
def dense_model(): torch.manual_seed(0); return DenseModel(), (torch.randn(3, 16),)
def sparse_model():
    torch.manual_seed(0); m = SparseModel()
    return m, (torch.tensor([1, 3, 0, 2, 5, 4], dtype=torch.int64), torch.tensor([0, 2, 5, 6], dtype=torch.int64), torch.tensor([0, 2, 1, 3], dtype=torch.int64), torch.tensor([0, 1, 4], dtype=torch.int64), torch.tensor([0.5, 1.0, 2.0, 0.25]), torch.randn(3, 8))
def dot_model(): torch.manual_seed(0); return DotModel(), (torch.randn(3, 32),)
class LargeLinearModel(nn.Module):
    """Amplify FP32 rounding differences, including where the dot product nearly cancels."""
    def __init__(self):
        super().__init__()
        self.linear = nn.Linear(64, 8)
    def forward(self, x):
        return self.linear(x) * 1000.0
def large_linear_model():
    torch.manual_seed(1)
    return LargeLinearModel(), (torch.randn(4, 64),)
def wide_linear_model(k, scale, seed):
    """Reproduce FP32 cancellation at standard hidden widths with batch 8."""
    torch.manual_seed(seed)
    return nn.Sequential(nn.Linear(k, 256)), (torch.randn(8, k) * scale,)
FIXTURES = {"swish": swish_model, "dense": dense_model, "sparse": sparse_model, "dot": dot_model,
            "large_linear": large_linear_model,
            "wide_linear_4096": lambda: wide_linear_model(4096, 1000, 3),
            "wide_linear_8192": lambda: wide_linear_model(8192, 100, 11)}
def main(argv=None):
    p = argparse.ArgumentParser(prog="export_fx_graph.py"); sub = p.add_subparsers(dest="cmd", required=True)
    f = sub.add_parser("fixture"); f.add_argument("name", choices=list(FIXTURES)); f.add_argument("dir")
    e = sub.add_parser("export"); e.add_argument("spec"); e.add_argument("dir")
    b = sub.add_parser("bench"); b.add_argument("spec"); b.add_argument("reps", type=int); a = p.parse_args(argv)
    if a.cmd == "bench":
        module, examples = load_factory(a.spec)
        if not 1 <= a.reps <= 100000: raise ValueError("REPS must be in [1, 100000]")
        module.cpu().eval(); examples = tuple(x.cpu() for x in examples)
        with torch.inference_mode():
            for _ in range(min(10, a.reps)): module(*examples)
            t0 = time.perf_counter_ns()
            for _ in range(a.reps): module(*examples)
            print((time.perf_counter_ns() - t0) // a.reps)
        return 0
    module, examples = FIXTURES[a.name]() if a.cmd == "fixture" else load_factory(a.spec)
    graph, inputs, weights, gold = export_graph(module, examples); out = write_package(graph, inputs, weights, gold, a.dir)
    print(f"wrote {out}/fx_graph.json inputs={len(inputs)} weights={len(weights)} nodes={len(graph['nodes'])} outputs={[o['id'] for o in graph['outputs']]}"); return 0
if __name__ == "__main__": sys.exit(main())
