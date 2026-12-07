"""Independent PyTorch fixtures and parity checks for m11_cuda_moe_test.aln."""

import argparse
import math
from collections import defaultdict
from dataclasses import astuple, dataclass
from pathlib import Path

import torch
import torch.nn.functional as F


DTYPES = {"f32": torch.float32, "bf16": torch.bfloat16}
TOLERANCE = {"f32": 1e-4, "bf16": 1e-2}
AUX_GRAD = 0.375


@dataclass(frozen=True)
class Case:
    name: str
    dtype: str
    tokens: int
    experts: int
    topk: int
    width: int
    hidden: int
    rank: int

    def file(self, root, tensor):
        return root / f"{self.name}.{tensor}.bin"


def make_cases(mode):
    """Cover full E/K crosses, empty experts, ties, tails, and K=6/8."""
    for dtype in DTYPES:
        specs = [
            (e, k, skew, 32, 16)
            for e in (4, 8, 16, 64)
            for k in (1, 2, 4)
            for skew in (False, True)
        ]
        if mode == "ep4":
            specs += [(8, 1, False, 23, 13), (16, 2, False, 31, 15)]
        specs += [(8, 8, False, 19, 11), (64, 6, False, 19, 11)]
        if mode == "single":
            specs += [(8, 4, False, 1024, 7), (128, 8, False, 32, 16)]
        for i, (e, k, skew, width, hidden) in enumerate(specs):
            for rank in (-1,) if mode == "single" else range(4):
                tokens = (17 if skew else 2 * e + 3) if rank < 0 else (5, 11, 2, 19)[rank]
                if width == 1024 or e == 128:
                    tokens = 9
                suffix = "skew" if skew else "balanced"
                if e == 8 and k == 8:
                    suffix = "ties"
                if rank >= 0 and width == 23:
                    tokens, suffix = 0, "empty-world"
                if rank >= 0 and width == 31:
                    tokens, suffix = (0 if rank == 2 else tokens), "empty-rank"
                name = f"{dtype}.e{e}.k{k}.{suffix}.{i}.rank{rank}"
                yield Case(name, dtype, tokens, e, k, width, hidden, rank)


def save(path, tensor):
    """Use unsigned bytes so PyTorch BF16 can be written without NumPy BF16."""
    host = tensor.detach().cpu().contiguous().reshape(-1).view(torch.uint8)
    path.write_bytes(host.numpy().tobytes())


def load(path, dtype, shape):
    data = bytearray(path.read_bytes())
    if math.prod(shape) == 0:
        if data:
            raise AssertionError(f"{path} has data for an empty tensor")
        return torch.empty(shape, device="cuda", dtype=dtype)
    return torch.frombuffer(data, dtype=dtype).reshape(shape).cuda()


def inputs(root, case):
    """Read exactly the values sent to the Alien runtime, including BF16 rounding."""
    _, dtype, t, e, _, d, f, _ = astuple(case)
    wire = DTYPES[dtype]
    dims = {"x": (t, d), "logits": (t, e), "gate_up": (e, 2 * f, d), "down": (e, d, f), "dy": (t, d)}
    return [load(case.file(root, key), wire, shape) for key, shape in dims.items()]


def prepare(root, mode):
    manifest = []
    for case in make_cases(mode):
        name, dtype, t, e, k, d, f, rank = astuple(case)
        manifest.append(" ".join(map(str, astuple(case))))
        # Token inputs differ by rank. Expert weights are identical across ranks.
        base = e * 100_003 + k * 131 + d * 53 + f
        g = torch.Generator().manual_seed(base + 1_009 * (rank + 1))
        gw = torch.Generator().manual_seed(base + 997)
        x = torch.randn((t, d), generator=g) * 0.45
        dy = torch.randn((t, d), generator=g) * 0.3
        gate_up = torch.randn((e, 2 * f, d), generator=gw) * (0.7 / math.sqrt(d))
        down = torch.randn((e, d, f), generator=gw) * (0.65 / math.sqrt(f))
        # Use exact BF16 spacings. Ensure every expert is visited in balanced single-GPU cases.
        token = torch.arange(t)[:, None] + max(rank, 0) * 17
        expert = torch.arange(e)[None, :]
        order = (expert - token) % e
        logits = 4 - order.float() / 16
        if ".skew." in name:
            # K=1 routes every token on every rank to the last rank's last expert.
            logits = (expert + 1).float().expand(t, e) / 16
        elif ".ties." in name:
            logits = torch.zeros((t, e))
        else:
            # Seed softmax/aux against nonuniform probabilities while preserving selected order.
            logits = logits - ((order >= k) * ((token % 5).float() / 4))
        wire = DTYPES[dtype]
        for key, value in (("x", x), ("logits", logits), ("gate_up", gate_up), ("down", down), ("dy", dy)):
            save(case.file(root, key), value.to(wire))
        if rank >= 0:
            lo, hi = rank * (e // 4), (rank + 1) * (e // 4)
            save(case.file(root, "gate_up_local"), gate_up[lo:hi].to(wire))
            save(case.file(root, "down_local"), down[lo:hi].to(wire))
    (root / "manifest.txt").write_text("\n".join(manifest) + "\n")
    print(f"MOE_FIXTURES_READY mode={mode} rows={len(manifest)}")


def expert_gradients(case, x, gate_up, down, indices, counts, dslots):
    """Backpropagate independently per expert through its ordinary PyTorch MLP."""
    order = indices.flatten().argsort(stable=True)
    counts = counts.tolist()
    x_parts = x[order].split(counts)
    dparts = dslots[order].split(counts)
    dslot_x = torch.zeros_like(x)
    dgate_up = torch.zeros_like(gate_up)
    ddown = torch.zeros_like(down)
    start = 0
    for expert, (n, part, grads) in enumerate(zip(counts, x_parts, dparts)):
        if n == 0:
            continue
        part.requires_grad_()
        gu = gate_up[expert].detach().requires_grad_()
        dd = down[expert].detach().requires_grad_()
        gate, up = F.linear(part, gu).chunk(2, dim=-1)
        output = F.linear(F.silu(gate) * up, dd)
        dx, dg, dw = torch.autograd.grad(output, (part, gu, dd), grads)
        dslot_x[order[start : start + n]] = dx
        dgate_up[expert] = dg
        ddown[expert] = dw
        start += n
    acc_dtype = torch.float64 if x.dtype == torch.float64 else torch.float32
    dx = dslot_x.reshape(case.tokens, case.topk, case.width).sum(dim=1, dtype=acc_dtype).to(x.dtype)
    return {"dslot_x": dslot_x, "dx": dx, "dgate_up": dgate_up, "ddown": ddown}


def reference(case, values, expert_dtype, backward=True):
    """Compute token-order expert outputs and gradients by PyTorch autograd."""
    t, e, k, d = case.tokens, case.experts, case.topk, case.width
    x, logits, gate_up, down, dy = (arg.to(expert_dtype) for arg in values)
    route_dtype = torch.float64 if expert_dtype == torch.float64 else torch.float32
    logits = logits.to(route_dtype).requires_grad_()
    indices = torch.argsort(logits, descending=True, stable=True)[:, :k]
    probs = logits.softmax(dim=-1)
    weights = logits.gather(1, indices).softmax(dim=-1)
    ids = indices.reshape(-1)
    counts = torch.bincount(ids, minlength=e)
    offsets = torch.cat((counts.new_zeros(1), counts.cumsum(dim=0)))
    aux = e * (probs.mean(dim=0) * (counts.to(route_dtype) / (t * k))).sum()
    perm = x.repeat_interleave(k, dim=0)
    gate, up = torch.bmm(gate_up[ids], perm.unsqueeze(2)).squeeze(2).chunk(2, dim=-1)
    active = F.silu(gate) * up
    sorted_out = torch.bmm(down[ids], active.unsqueeze(2)).squeeze(2)
    slot_out = sorted_out.detach().requires_grad_()
    y = (slot_out.to(route_dtype).reshape(t, k, d) * weights.unsqueeze(2)).sum(dim=1).to(expert_dtype)
    result = {
        "indices": indices, "weights": weights, "probs": probs, "counts": counts, "offsets": offsets,
        "aux": aux.reshape(1), "perm": perm, "sorted": slot_out, "out": y,
    }
    if backward:
        loss = (y.to(route_dtype) * dy.to(route_dtype)).sum() + AUX_GRAD * aux
        dsorted, dweights, dlogits = torch.autograd.grad(loss, (slot_out, weights, logits))
        result.update(dsorted=dsorted, dweights=dweights, dlogits=dlogits)
        result.update(expert_gradients(case, perm, gate_up, down, indices, counts, dsorted))
    return result


def check_close(case, label, got, want, tolerance, maxima):
    err = (got.double() - want.double()).abs().max().item() if got.numel() else 0.0
    if not math.isfinite(err) or err > tolerance:
        raise AssertionError(f"{case.name} {label} max_abs={err:.9g} exceeds {tolerance}")
    key = (case.dtype, case.experts, case.topk, label)
    maxima[key] = max(maxima[key], err)


def check_single(root, case, maxima):
    values = inputs(root, case)
    wire = DTYPES[case.dtype]
    t, e, k, d = case.tokens, case.experts, case.topk, case.width
    refs = [reference(case, values, torch.float64), reference(case, values, torch.float32)]
    if wire == torch.bfloat16:
        refs.append(reference(case, values, torch.bfloat16))
    ref = refs[0]
    mapping = load(case.file(root, "mapping"), torch.int32, (t * k,)).long()
    if not torch.equal(mapping.sort().values, torch.arange(t * k, device=mapping.device)):
        raise AssertionError(f"{case.name} mapping must be a permutation of [0, T*K)")
    ids_in_slab_order = ref["indices"].flatten()[mapping.argsort()]
    expected_slabs = torch.arange(e, device=mapping.device).repeat_interleave(ref["counts"])
    if not torch.equal(ids_in_slab_order, expected_slabs):
        raise AssertionError(f"{case.name} mapping does not group token slots in expert slabs")
    for key in ("indices", "counts", "offsets"):
        actual = load(case.file(root, key), torch.int32, ref[key].shape)
        if not torch.equal(actual.long(), ref[key]):
            raise AssertionError(f"{case.name} {key} differs from the PyTorch reference")
    if ".skew." in case.name and (ref["counts"].count_nonzero().item() != k):
        raise AssertionError(f"{case.name} expected exactly K nonempty experts")
    routing = ("weights", "probs", "aux", "dweights", "dlogits")
    activations = ("perm", "sorted", "out", "dsorted", "dslot_x", "dx")
    expert_weights = ("dgate_up", "ddown")
    for key in routing + activations + expert_weights:
        dt = torch.float32 if key in routing else wire
        actual = load(case.file(root, key), dt, ref[key].shape)
        if key in ("perm", "sorted", "dsorted", "dslot_x"):
            actual = actual[mapping]
        if key in expert_weights and actual[ref["counts"] == 0].count_nonzero().item() != 0:
            raise AssertionError(f"{case.name} {key} must be zero for every unused expert")
        for target, golden in zip(("fp64", "fp32", "bf16"), refs):
            # The router and permutation never take BF16 arithmetic roundoff.
            tolerance = 1e-4 if key in ("weights", "probs", "aux") else TOLERANCE[case.dtype]
            if key == "perm":
                tolerance = 0.0
            check_close(case, f"{key}/{target}", actual, golden[key], tolerance, maxima)
    composed = load(case.file(root, "composed"), wire, (t, d))
    primitive = load(case.file(root, "out"), wire, (t, d))
    check_close(case, "composed/out", composed, primitive, TOLERANCE[case.dtype], maxima)


def check_ep(root, case, maxima):
    wire = DTYPES[case.dtype]
    shape = case.tokens, case.width
    unsharded = load(case.file(root, "unsharded"), wire, shape)
    ep = load(case.file(root, "ep"), wire, shape)
    limit = TOLERANCE[case.dtype]
    check_close(case, "ep/unsharded", ep, unsharded, limit, maxima)
    if case.tokens == 0:
        return
    values = inputs(root, case)
    for dt, label in ((torch.float64, "ep/fp64"), (wire, f"ep/{case.dtype}")):
        want = reference(case, values, dt, backward=False)["out"]
        check_close(case, label, ep, want, limit, maxima)


def check(root, mode):
    if not torch.cuda.is_available():
        raise RuntimeError("PyTorch CUDA is required for the MoE parity gate")
    torch.backends.cuda.matmul.allow_tf32 = False
    torch.backends.cudnn.allow_tf32 = False
    maxima = defaultdict(float)
    totals = defaultdict(int)
    for case in make_cases(mode):
        (check_single if mode == "single" else check_ep)(root, case, maxima)
        totals[(case.dtype, case.experts, case.topk)] += 1
    for (dtype, e, k), count in sorted(totals.items()):
        cols = [
            f"{label}={value:.8g}"
            for (actual_dtype, experts, topk, label), value in sorted(maxima.items())
            if (dtype, e, k) == (actual_dtype, experts, topk)
        ]
        print(f"MOE_PARITY mode={mode} dtype={dtype} E={e} K={k} cases={count} {' '.join(cols)}")
    for dt in DTYPES:
        mx = max(value for (dtype, _, _, _), value in maxima.items() if dtype == dt)
        print(f"MOE_PARITY_MAX mode={mode} dtype={dt} max_abs={mx:.8g}")
    print(f"MOE_TORCH_{mode.upper()}_PASS torch={torch.__version__} tf32=off rows={sum(totals.values())}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=("prepare", "check"))
    parser.add_argument("mode", choices=("single", "ep4"))
    parser.add_argument("path", type=Path)
    args = parser.parse_args()
    torch.set_num_threads(1)
    (prepare if args.action == "prepare" else check)(args.path, args.mode)
