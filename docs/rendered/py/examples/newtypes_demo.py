# [Alien pure view (python) | 18 fns, 0 structs | 0 effectful]
from __future__ import annotations
from typing import Protocol
from typing import Any, NewType
# Alien semantics helpers used below
def al_len(v):  # len: nil -> 0, strings are byte strings (UTF-8 length), vectors/lists by element count
    return 0 if v is None else (len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v))
def al_vec_get_or(v, i, d):  # negative i counts from the end; out of range returns default
    if not isinstance(v, list): raise TypeError("vec-get-or: expected vec")
    if type(i) is not int: raise TypeError("index must be an integer")
    k = i + len(v) if i < 0 else i
    return v[k] if 0 <= k < len(v) else d

UserId = NewType("UserId", int)

Port = NewType("Port", int)

Buf = NewType("Buf", list[int])

# Pure numeric weight trait implemented separately for UserId, its base i64, and Port.
# Alien trait Weight: statically monomorphized, zero runtime dispatch.
class Weight[A](Protocol):
    def weight_of(self, x: A) -> int: ...

def weight_userid_weight_of(x: UserId) -> int:
    v = x
    if ((v >= 0) and (v < 1000000)):
        return (v + 10)
    else:
        return 10

# Alien impl (Weight userid)
class Weight_userid:
    weight_of = staticmethod(weight_userid_weight_of)

def weight_i64_weight_of(x: int) -> int:
    if ((x >= 0) and (x < 1000000)):
        return (x + 100)
    else:
        return 100

# Alien impl (Weight i64)
class Weight_i64:
    weight_of = staticmethod(weight_i64_weight_of)

def weight_port_weight_of(x: Port) -> int:
    return x

# Alien impl (Weight port)
class Weight_port:
    weight_of = staticmethod(weight_port_weight_of)

# Alien resolves this trait method statically; this view forwards to the impls.
def weight_of(x):
    if isinstance(x, UserId):
        return weight_userid_weight_of(x)
    if isinstance(x, int) and not isinstance(x, bool):
        return weight_i64_weight_of(x)
    return weight_port_weight_of(x)

# Reads the validated numeric port out of a Port newtype, statically guaranteed in 1..65535.
def port_number(p: Port) -> int:
    result = p
    assert ((result >= 1) and (result <= 65535)), "ensures"
    return result

# Increments a port below 65535 while preserving the Port refinement contract.
def bump_port(p: Port) -> Port:
    assert (p < 65535), "requires"
    return Port((p + 1))

# Sums two closed-world (dyn Weight) values, verified against every packed Weight instance.
def sum_dyn_weights(a: Weight, b: Weight) -> int:
    result = (weight_of(a) + weight_of(b))
    assert ((result >= 2) and (result <= 2100000)), "ensures"
    return result

# Reads the length of a borrowed &Buf through borrow projection without consuming ownership.
# local
def buf_len(b: Buf) -> int:
    return al_len(b)

# Reads slot 0 of a borrowed &Buf safely without consuming the caller's unique handle.
# local
def buf_head(b: Buf) -> int:
    return al_vec_get_or(b, 0, 0)

# Updates slot 0 of an affine Buf in place via FBIP and returns the updated Buf handle.
# local
def buf_set_head(b: Buf, v: int) -> Buf:
    if (al_len(b) > 0):
        return Buf(vec_set(b, 0, v))
    else:
        return b

# Borrows an affine Buf twice, updates slot 0 in place via FBIP, and sums len, old, and new heads.
def buf_roundtrip(b: Buf, v: int) -> int:
    n = buf_len(b)
    before = buf_head(b)
    b2 = buf_set_head(b, v)
    after = buf_head(b2)
    if ((n >= 0) and
        (n <= 1000000) and
        (before >= -1000000) and
        (before <= 1000000) and
        (after >= -1000000) and
        (after <= 1000000)):
        return (n + (before + after))
    else:
        return 0

# Closed-world pack driver supplying concrete UserId and Port pack sites for sum-dyn-weights.
def pack_and_sum_dyn(u: UserId, p: Port) -> int:
    return sum_dyn_weights(u, p)

# Verifiable refined Port entry proving bump-port produces a valid port in 1..65535.
def verify_port_demo() -> int:
    result = port_number(bump_port(Port(8080)))
    assert ((result >= 1) and (result <= 65535)), "ensures"
    return result

# Affine Buf demo entry exercising &Buf borrow projection and post-borrow FBIP update (native-verified).
def verify_buf_demo() -> int:
    return buf_roundtrip(Buf([10, 20, 30]), 50)

Meters = NewType("Meters", float)

# Adds two distances using unboxed f64 parameters and return without allocating any wrapper.
# local
def add_meters(a: Meters, b: Meters) -> Meters:
    return Meters((a + b))

# Scales a distance by a constant factor while preserving the nominal Meters type.
# local
def scale_meters(m: Meters, k: float) -> Meters:
    return Meters((m * k))

# Computes the scaled distance in meters as an integer, shared by eval-demo and main.
# local
def demo_meters() -> int:
    return f64_to_int(scale_meters(add_meters(Meters(1.5), Meters(2.5)), 3.0))

# Runs the UserId, unboxed Meters, refined Port, and affine Buf subset (matches alien-eval identically).
def eval_demo() -> list[int]:
    uid = UserId(7)
    uid2 = UserId(12)
    return [uid2, demo_meters(), verify_port_demo(), verify_buf_demo()]

# Runs all nominal, unboxed f64, refined, coexisting trait/dyn, and affine/borrow newtype demos.
def main() -> list[int]:
    uid = UserId(7)
    uid2 = UserId(12)
    return [
        uid2,
        demo_meters(),
        verify_port_demo(),
        weight_of(uid),
        weight_of(7),
        pack_and_sum_dyn(uid, Port(8081)),
        verify_buf_demo()
    ]

