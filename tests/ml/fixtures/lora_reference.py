"""Independent PyTorch reference for m11_cuda_lora_test.aln."""

from collections import defaultdict
from pathlib import Path
import sys

import torch


DTYPES = {
    "f32": torch.float32,
    "bf16": torch.bfloat16,
    "f16": torch.float16,
    "i32": torch.int32,
}
STEPS = 6
LEARNING_RATE = 0.003
WEIGHT_DECAY = 0.02
TRAINING = (19, 37, 72, 32, 16, 0.5)
ALPHA_SGMV = -0.625
ALIGNED_SGMV = ("sgmv-aligned", "bf16", "bf16", "bf16", "bf16", 64, 16, 260, 137, 32, ALPHA_SGMV)
F32_ATOL = 1e-5
errors = defaultdict(float)
bf16_l2 = defaultdict(float)


def linear_cases():
    """Yield QLoRA linear forward/backward test case tuples."""
    # Run the range case before any eager Tensor Core call has warmed scratch.
    yield ("linear-f16-range", "f16", "f16", "f32", "f16", 16, 8, 8, 32, 8, 1.0, 0, 1)
    for rank_idx, rank in enumerate((8, 16, 32, 64)):
        for shape_idx, (m, n, k, group) in enumerate(
            ((1, 17, 40, 32), (7, 31, 72, 64), (33, 37, 136, 128), (2048, 65, 72, 32))
        ):
            for dtype in ("f32", "bf16", "f16"):
                tag = f"linear-{rank}-{m}-{dtype}"
                # Cover mixed dY and adapter types as well as homogeneous ones.
                dy_dtype = "f32" if shape_idx == 1 else dtype
                a_dtype = "bf16" if shape_idx == 2 else dtype
                b_dtype = "f16" if shape_idx == 2 else dtype
                # Symmetric S18 pack is exercised for the rank-8 f32 cases.
                pack = int(rank_idx == 0 and dtype == "f32")
                graph = int(rank == 16 and dtype == "bf16" and m == 33)
                alpha = (-0.625, 0.5, 0.375, 0.0 if rank == 8 else -0.625)[shape_idx]
                yield (tag, dtype, dy_dtype, a_dtype, b_dtype, m, n, k, group, rank, alpha, pack, graph)
    yield (
        "linear-aligned-bf16", "bf16", "bf16", "f32", "bf16",
        64, 80, 128, 128, 16, -0.5, 0, 0
    )


def sgmv_cases():
    """Yield multi-adapter SGMV forward test case tuples."""
    for rank, batch in ((8, 1), (16, 32), (32, 64), (64, 2048)):
        for types in (("f32",) * 4, ("f16",) * 4, ("bf16",) * 4, ("bf16", "f16", "f32", "bf16")):
            tag = f"sgmv-{rank}-{'-'.join(types)}"
            yield (tag, *types, batch, 16, 57, 133, rank, ALPHA_SGMV)


def write(path, name, value):
    """Write a contiguous raw little-endian tensor blob to disk."""
    raw = value.detach().cpu().contiguous().reshape(-1).view(torch.uint8)
    (path / name).write_bytes(raw.numpy().tobytes())


def read(path, name, dtype, *shape):
    """Read a raw tensor blob from disk onto CUDA with the given dtype and shape."""
    return torch.frombuffer(bytearray((path / name).read_bytes()), dtype=DTYPES[dtype]).reshape(shape).cuda()


def rows_of_w4(gen, path, n, k, group, symmetric):
    """Generate packed 4-bit quantized weight rows, scales, and zeros on disk."""
    groups = (k + group - 1) // group
    codes = torch.randint(1 if symmetric else 0, 16, (n, k), generator=gen)
    scales = torch.randint(4, 28, (n, groups), generator=gen).float() / 1024
    if symmetric:
        codes[:, ::group] = 15
        zeros = torch.full_like(scales, 8.0)
    else:
        zeros = torch.randint(2, 14, (n, groups), generator=gen).float()
    shifts = torch.arange(8) * 4
    packed = (codes.reshape(n, k // 8, 8) << shifts).sum(-1).to(torch.int32)
    write(path, "packed", packed)
    write(path, "scales", scales)
    write(path, "zeros", zeros)
    if symmetric:
        group_by_k = torch.arange(k) // group
        write(path, "weight", (codes.float() - zeros[:, group_by_k]) * scales[:, group_by_k])


def random_tensor(gen, path, name, dtype, shape, amplitude):
    """Sample a scaled Gaussian tensor in dtype, save it, and return it."""
    value = (torch.randn(shape, generator=gen) * amplitude).to(DTYPES[dtype])
    write(path, name, value)
    return value


def generate_linear(gen, root, case):
    """Materialize deterministic binary fixture inputs for one QLoRA linear case."""
    tag, dt, dy_dt, a_dt, b_dt, m, n, k, group, rank, _, pack, graph = case
    path = root / tag
    path.mkdir()
    rows_of_w4(gen, path, n, k, group, pack)
    x = random_tensor(gen, path, "x", dt, (m, k), 0.34)
    dy = random_tensor(gen, path, "dy", dy_dt, (m, n), 0.13)
    a = random_tensor(gen, path, "a", a_dt, (rank, k), 0.14)
    b = random_tensor(gen, path, "b", b_dt, (n, rank), 0.09)
    if tag == "linear-f16-range":
        # A is finite in both formats, but the exact FP32 H cannot fit in FP16.
        x.zero_()
        dy.zero_()
        a.zero_()
        b.zero_()
        x[:, 0] = 2.0
        dy[:, 0] = 0.25
        a[0, 0] = 60016.0
        b[0, 0] = 2.0 ** -10
        for name, value in (("x", x), ("dy", dy), ("a", a), ("b", b)):
            write(path, name, value)
        write(path, "scales", torch.zeros(n, 1))
    if graph:
        write(path, "x2", -x)
        write(path, "dy2", dy * 0.5)


def generate_sgmv(gen, root, case):
    """Materialize deterministic binary fixture inputs for one SGMV case."""
    tag, x_dt, a_dt, b_dt, out_dt, batch, adapters, k, n, rank, _ = case
    path = root / tag
    path.mkdir()
    random_tensor(gen, path, "x", x_dt, (batch, k), 0.34)
    random_tensor(gen, path, "a", a_dt, (adapters, rank, k), 0.14)
    random_tensor(gen, path, "b", b_dt, (adapters, n, rank), 0.09)
    base = random_tensor(gen, path, "base", out_dt, (batch, n), 0.13)
    ids = torch.randperm(batch, generator=gen).to(torch.int32) % adapters
    if batch > 1:
        ids[::17] = -1
        ids[1::23] = adapters
        ids[2::29] = -(1 << 31)
        base[(ids < 0) | (ids >= adapters), 0] = -0.0
        write(path, "base", base)
    write(path, "ids", ids)
    if batch == 32:
        write(path, "ids2", torch.roll(ids, shifts=3))


def write_manifest(root, name, cases):
    """Write an S-expression manifest of test case tuples for the Alien test runner."""
    fields = ("(" + " ".join(str(v) for v in case) + ")" for case in cases)
    (root / name).write_text("(" + "\n".join(fields) + ")\n")


def generate(root):
    """Generate all linear, SGMV, and training binary fixtures under root."""
    gen = torch.Generator().manual_seed(827411)
    write_manifest(root, "linear.aln", linear_cases())
    sgmv = tuple(sgmv_cases())
    write_manifest(root, "sgmv.aln", (*sgmv, ALIGNED_SGMV))
    for case in linear_cases():
        case_gen = torch.Generator().manual_seed(827413) if case[0] == "linear-f16-range" else gen
        generate_linear(case_gen, root, case)
    for case in sgmv:
        generate_sgmv(gen, root, case)
    m, n, k, group, rank, alpha = TRAINING
    generate_linear(gen, root, ("train", "f32", "f32", "f32", "f32", m, n, k, group, rank, alpha, 0, 0))
    random_tensor(gen, root / "train", "target", "f32", (m, n), 0.16)
    generate_sgmv(torch.Generator().manual_seed(827412), root, ALIGNED_SGMV)


def dequant(path, n, k, group):
    """Dequantize packed W4 weights, scales, and zeros into an FP32 CUDA matrix."""
    packed = read(path, "packed", "i32", n, k // 8).to(torch.int64)
    shifts = torch.arange(8, device="cuda") * 4
    codes = (packed[..., None] >> shifts & 15).reshape(n, k).float()
    groups = (k + group - 1) // group
    g = torch.arange(k, device="cuda") // group
    return (codes - read(path, "zeros", "f32", n, groups)[:, g]) * read(path, "scales", "f32", n, groups)[:, g]


def check(label, actual, expected, atol, rtol=0.0, table=None):
    """Assert FP64 close parity between actual and expected and record max error."""
    actual = actual.double()
    expected = expected.double()
    max_error = (actual - expected).abs().max().item()
    if table:
        errors[table] = max(errors[table], max_error)
    torch.testing.assert_close(actual, expected, atol=atol, rtol=rtol, msg=lambda msg: label + "\n" + msg)


def check_native_bf16(label, actual, expected, table):
    """Verify relative L2 parity against native BF16 reference contraction."""
    # Native BF16 rounds between contractions. Keep elementwise rounding and
    # absolute-error gates on the reference with the same accumulation semantics.
    diff = actual.float() - expected.float()
    key = (*table, "BF16")
    errors[key] = max(errors[key], diff.abs().max().item())
    l2_error = torch.linalg.vector_norm(diff).item()
    l2_ref = torch.linalg.vector_norm(expected.float()).item()
    if l2_error > 0.012 * l2_ref:
        raise AssertionError(f"{label}/BF16 L2 error={l2_error / l2_ref if l2_ref else float('inf'):.5%}")
    bf16_l2[table] = max(bf16_l2[table], l2_error / l2_ref if l2_ref else 0.0)


def project(x, a, b, weight, alpha):
    """Compute base linear projection plus scaled LoRA low-rank update."""
    return x @ weight.T + alpha * ((x @ a.T) @ b.T)


def vjp(x, dy, a, b, weight, alpha, compute_dtype):
    """Compute QLoRA forward output and autograd gradients for x, A, and B."""
    # PyTorch autograd independently computes all three cotangents.
    x, a, b = (v.to(compute_dtype).detach().requires_grad_() for v in (x, a, b))
    y = project(x, a, b, weight.to(compute_dtype), alpha)
    return (y.detach(), *torch.autograd.grad(y, (x, a, b), dy.to(compute_dtype)))


def tc_activations(x, dy, a, b, weight, alpha):
    """Independently model the two output stores and rank-operand rounding."""
    dtype = x.dtype
    w = weight.to(dtype).double()
    h = (x.double() @ a.double().T).float().to(dtype).double()
    g = (dy.double() @ b.double()).float().to(dtype).double()
    y_base = (x.double() @ w.T).float().to(dtype).double()
    dx_base = (dy.double() @ w).float().to(dtype).double()
    a = a.to(dtype).double()
    b = b.to(dtype).double()
    y_update = alpha * (h @ b.T)
    dx_update = alpha * (g @ a)
    y_magnitude = abs(alpha) * (h.abs() @ b.abs().T)
    dx_magnitude = abs(alpha) * (g.abs() @ a.abs())
    return (
        ((y_base + y_update).float().to(dtype), y_base, y_magnitude),
        ((dx_base + dx_update).float().to(dtype), dx_base, dx_magnitude),
    )


def validate_linear(root, case):
    """Validate QLoRA linear forward and backward outputs against PyTorch."""
    tag, dt, dy_dt, a_dt, b_dt, m, n, k, group, rank, alpha, _, graph = case
    path = root / tag
    weight = dequant(path, n, k, group)
    a = read(path, "a", a_dt, rank, k)
    b = read(path, "b", b_dt, n, rank)
    for suffix in ("", "2") if graph else ("",):
        x = read(path, "x" + suffix, dt, m, k)
        dy = read(path, "dy" + suffix, dy_dt, m, n)
        values = (
            ("y", dt, m, n), ("dx", dt, m, k),
            ("da", "f32", rank, k), ("db", "f32", n, rank),
        )
        fp32 = vjp(x, dy, a, b, weight, alpha, torch.float32)
        fp64 = vjp(x, dy, a, b, weight, alpha, torch.float64)
        tc = m >= 16 and dt != "f32" and dt == dy_dt and tag != "linear-f16-range"
        tc_refs = tc_activations(x, dy, a, b, weight, alpha) if tc else None
        for i, ((name, out_dt, d0, d1), ref32, ref64) in enumerate(zip(values, fp32, fp64)):
            have = read(path, name + suffix + ".out", out_dt, d0, d1)
            # The exact products are FP32-accumulated and the final result is rounded
            # once. Permit a half/bfloat rounding boundary to contribute one ULP.
            relative = {"f32": 6e-6, "f16": 9.8e-4, "bf16": 7.85e-3}[out_dt]
            atol = F32_ATOL if out_dt == "f32" else 2e-7
            for ref, precision in ((ref32, "FP32"), (ref64, "FP64")):
                key = ("QLoRA " + dt, name, precision)
                rounded = ref.to(DTYPES[out_dt])
                if tc_refs is not None and i < 2:
                    staged, base, update_magnitude = tc_refs[i]
                    errors[key] = max(errors[key], (have.double() - rounded.double()).abs().max().item())
                    if precision == "FP64":
                        # Accumulation can move the base or a rank operand
                        # across a storage rounding boundary. Bound the rank
                        # rounding error before cancellation in the update.
                        allowed = atol + relative * (base.abs() + update_magnitude)
                        scaled = (have.double() - staged.double()).abs() / allowed
                        check(f"{tag}/{name}{suffix}/Tensor Core stages", scaled.clamp_min(1),
                              torch.ones_like(scaled), 0.0)
                else:
                    check(f"{tag}/{name}{suffix}/{precision}", have, rounded, atol, relative, key)
        if dt == "bf16":
            native = vjp(x, dy, a, b, weight, alpha, torch.bfloat16)
            for (name, out_dt, d0, d1), ref in zip(values, native):
                have = read(path, name + suffix + ".out", out_dt, d0, d1)
                check_native_bf16(f"{tag}/{name}{suffix}", have, ref, ("QLoRA bf16", name))


def sgmv_reference(x, a, b, ids, base, dtype):
    """Compute reference batched multi-adapter SGMV outputs and legal-ID mask."""
    legal = (ids >= 0) & (ids < a.shape[0])
    valid = ids.clamp(0, a.shape[0] - 1).long()
    h = (a[valid].to(dtype) @ x.to(dtype).unsqueeze(-1)).squeeze(-1)
    h = torch.where(legal.unsqueeze(1), h, 0.0)
    update = (b[valid].to(dtype) @ h.unsqueeze(-1)).squeeze(-1)
    return h, base.to(dtype) + ALPHA_SGMV * update, legal


def validate_sgmv(root, case):
    """Validate SGMV intermediate and output tensors plus invalid-ID preservation."""
    tag, x_dt, a_dt, b_dt, out_dt, batch, adapters, k, n, rank, _ = case
    path = root / tag
    x = read(path, "x", x_dt, batch, k)
    a = read(path, "a", a_dt, adapters, rank, k)
    b = read(path, "b", b_dt, adapters, n, rank)
    base = read(path, "base", out_dt, batch, n)
    int_dtype = torch.int32 if out_dt == "f32" else torch.int16
    y_relative = {"f32": 6e-6, "f16": 9.8e-4, "bf16": 7.85e-3}[out_dt]
    table = "SGMV " + out_dt
    for suffix in ("", "2", "0") if batch == 32 else ("",):
        ids = read(path, "ids" + (suffix if suffix == "2" else ""), "i32", batch)
        use_base = torch.zeros_like(base) if suffix == "0" else base
        h = read(path, "h" + suffix + ".out", "f32", batch, rank)
        y = read(path, "y" + suffix + ".out", out_dt, batch, n)
        for dtype, precision in ((torch.float64, "FP64"), (torch.float32, "FP32")):
            ref_h, ref_y, legal = sgmv_reference(x, a, b, ids, use_base, dtype)
            check(f"{tag}/H{suffix}/{precision}", h, ref_h, 2e-6, 6e-6, (table, "h", precision))
            check(f"{tag}/Y{suffix}/{precision}", y, ref_y.to(DTYPES[out_dt]), 1e-7, y_relative,
                  (table, "y", precision))
        if not (h[~legal].view(torch.int32) == 0).all():
            raise AssertionError(f"{tag}/H{suffix} invalid IDs must write positive zero")
        if not torch.equal(y[~legal].view(int_dtype), use_base[~legal].view(int_dtype)):
            raise AssertionError(f"{tag}/Y{suffix} invalid IDs must copy the base bit for bit")
        if x_dt == a_dt == b_dt == out_dt == "bf16" and legal.any():
            ref_h, ref_y, _ = sgmv_reference(x, a, b, ids, use_base, torch.bfloat16)
            check_native_bf16(f"{tag}/H{suffix}", h[legal], ref_h[legal], (table, "h"))
            check_native_bf16(f"{tag}/Y{suffix}", y[legal], ref_y[legal], (table, "y"))


def validate_training(root):
    """Validate 6-step AdamW QLoRA training losses and final adapters against PyTorch."""
    path = root / "train"
    m, n, k, group, rank, alpha = TRAINING
    x = read(path, "x", "f32", m, k)
    a = read(path, "a", "f32", rank, k).requires_grad_()
    b = read(path, "b", "f32", n, rank).requires_grad_()
    target = read(path, "target", "f32", m, n)
    w = dequant(path, n, k, group)
    optim = torch.optim.AdamW((a, b), lr=LEARNING_RATE, weight_decay=WEIGHT_DECAY)
    losses = []
    for step in range(STEPS):
        optim.zero_grad(set_to_none=True)
        loss = (project(x, a, b, w, alpha) - target).square().mean()
        loss.backward()
        optim.step()
        actual = read(path, f"loss-{step}.out", "f32", 1)
        check(f"S9 training loss {step}", actual[0], loss, 2e-7, 3e-6, ("S9 AdamW", "loss", "FP32"))
        losses.append(actual.item())
    if not losses[-1] < losses[0]:
        raise AssertionError(f"Loss did not improve: {losses}")
    for name, param in (("a", a), ("b", b)):
        check(f"S9 training final {name}", read(path, name + ".out", "f32", *param.shape), param,
              1e-6, 1e-5, ("S9 AdamW", name, "FP32"))
    print("Training loss", " ".join(f"{value:.8f}" for value in losses), flush=True)


def validate(root):
    """Run all QLoRA linear, SGMV, and AdamW parity checks under root."""
    torch.backends.cuda.matmul.allow_tf32 = False
    torch.backends.cudnn.allow_tf32 = False
    torch.backends.cuda.matmul.allow_fp16_reduced_precision_reduction = False
    torch.backends.cuda.matmul.allow_bf16_reduced_precision_reduction = False
    print(f"Reference PyTorch {torch.__version__}, {torch.cuda.get_device_name()}, TF32 disabled", flush=True)
    for case in linear_cases():
        validate_linear(root, case)
    for case in (*sgmv_cases(), ALIGNED_SGMV):
        validate_sgmv(root, case)
    validate_training(root)
    for (op, target, precision), error in sorted(errors.items()):
        print(f"MAX_ABS {op} {target} {precision} {error:.9g}")
    for (op, target), error in sorted(bf16_l2.items()):
        print(f"MAX_REL_L2 {op} {target} BF16 {error:.9g}")
    print("LORA_PYTORCH_PARITY_PASSED")


if __name__ == "__main__":
    mode, folder = sys.argv[1:]
    {"generate": generate, "validate": validate}[mode](Path(folder))
