# [Alien pure view (python) | 38 fns, 3 structs | 24 effectful]
# effects: spawn=1
from __future__ import annotations
from dataclasses import dataclass
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_bool(x): return True if x else None  # Alien predicates return True or None (nil)
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
def al_equal(a, b):  # equal: structural (bool != int, int != float, type-exact dict keys); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    if type(a) is not type(b): return None
    if isinstance(a, (list, tuple)): return True if len(a) == len(b) and all(al_equal(x, y) is True for x, y in zip(a, b)) else None
    if isinstance(a, dict):
        if len(a) != len(b): return None
        bm = {(type(bk), bk): (bk, bv) for bk, bv in b.items()}
        for k, v in a.items():
            hit = bm.get((type(k), k))
            if hit is None or al_equal(k, hit[0]) is not True or al_equal(v, hit[1]) is not True: return None
        return True
    if hasattr(a, "__dataclass_fields__"): return True if all(al_equal(getattr(a, f), getattr(b, f)) is True for f in a.__dataclass_fields__) else None
    return True if a == b else None
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count
    return len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v)
def al_map_get_or(m, k, d):  # preserves nil values when key is present
    if not isinstance(m, dict): raise TypeError("map-get-or: expected map")
    return m[k] if k in m else d
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# module acr_ets

# export: etstable, etsshardcmd, etsshardreply, ets-new, ets-put, ets-get, ets-has, ets-del, ets-get-many, ets-put-many, ets-update-counter, ets-size, ets-keys, ets-delete-table

# Reply messages sent from a shard actor back to the calling actor.
@dataclass(frozen=True)
class AcrEts__EtsReplyOk:
    ref: int

@dataclass(frozen=True)
class AcrEts__EtsReplyVal:
    ref: int
    val: str | None

@dataclass(frozen=True)
class AcrEts__EtsReplyBool:
    ref: int
    flag: bool

@dataclass(frozen=True)
class AcrEts__EtsReplyInt:
    ref: int
    num: int

@dataclass(frozen=True)
class AcrEts__EtsReplyKeys:
    ref: int
    ks: list[str]

@dataclass(frozen=True)
class AcrEts__EtsReplyMany:
    ref: int
    entries: list[tuple[str, str]]

@dataclass(frozen=True)
class AcrEts__EtsReplyErr:
    ref: int
    reason: str

AcrEts__EtsShardReply = AcrEts__EtsReplyOk | AcrEts__EtsReplyVal | AcrEts__EtsReplyBool | AcrEts__EtsReplyInt | AcrEts__EtsReplyKeys | AcrEts__EtsReplyMany | AcrEts__EtsReplyErr

# Command messages accepted by each ETS shard actor; deadline is an absolute sys-time-ns (0 = none).
@dataclass(frozen=True)
class AcrEts__EtsCmdPut:
    key: str
    val: str
    reply_to: Pid[AcrEts__EtsShardReply]
    ref: int
    deadline: int

@dataclass(frozen=True)
class AcrEts__EtsCmdGet:
    key: str
    reply_to: Pid[AcrEts__EtsShardReply]
    ref: int
    deadline: int

@dataclass(frozen=True)
class AcrEts__EtsCmdHas:
    key: str
    reply_to: Pid[AcrEts__EtsShardReply]
    ref: int
    deadline: int

@dataclass(frozen=True)
class AcrEts__EtsCmdDel:
    key: str
    reply_to: Pid[AcrEts__EtsShardReply]
    ref: int
    deadline: int

@dataclass(frozen=True)
class AcrEts__EtsCmdUpdateCounter:
    key: str
    delta: int
    reply_to: Pid[AcrEts__EtsShardReply]
    ref: int
    deadline: int

@dataclass(frozen=True)
class AcrEts__EtsCmdSize:
    reply_to: Pid[AcrEts__EtsShardReply]
    ref: int
    deadline: int

@dataclass(frozen=True)
class AcrEts__EtsCmdKeys:
    reply_to: Pid[AcrEts__EtsShardReply]
    ref: int
    deadline: int

@dataclass(frozen=True)
class AcrEts__EtsCmdGetMany:
    keys: list[str]
    reply_to: Pid[AcrEts__EtsShardReply]
    ref: int
    deadline: int

@dataclass(frozen=True)
class AcrEts__EtsCmdPutMany:
    entries: list[tuple[str, str]]
    reply_to: Pid[AcrEts__EtsShardReply]
    ref: int
    deadline: int

@dataclass(frozen=True)
class AcrEts__EtsCmdStop:
    pass

AcrEts__EtsShardCmd = AcrEts__EtsCmdPut | AcrEts__EtsCmdGet | AcrEts__EtsCmdHas | AcrEts__EtsCmdDel | AcrEts__EtsCmdUpdateCounter | AcrEts__EtsCmdSize | AcrEts__EtsCmdKeys | AcrEts__EtsCmdGetMany | AcrEts__EtsCmdPutMany | AcrEts__EtsCmdStop

# Sharded ETS table handle holding the list of typed shard actor pids.
@dataclass(frozen=True)
class AcrEts__EtsTable:
    shards: list[Pid[AcrEts__EtsShardCmd]]
    n_shards: int

# Accumulate a DJB2-style hash one byte at a time for string keys.
# local
def acr_ets__hash_bytes_loop(s: str, i: int, n: int, h: int) -> int:
    if (i >= n):
        return h
    else:
        return acr_ets__hash_bytes_loop(s, al_wrap((i + 1)), n, (al_wrap((al_wrap((al_wrap((h << 5)) + h)) + al_at(s, i))) & 2147483647))

# Deterministic non-negative shard index for a string key.
# local
def acr_ets__ets_hash_key(key: str, n_shards: int) -> int:
    return (acr_ets__hash_bytes_loop(key, 0, al_len(key), 5381) % n_shards)

# Largest 61-bit fixnum; counters never leave the fixnum range so shard arithmetic cannot trap.
# local
def acr_ets__ets_fx_max() -> int:
    return 1152921504606846975

# Smallest 61-bit fixnum.
# local
def acr_ets__ets_fx_min() -> int:
    return -1152921504606846976

# Accumulate a decimal magnitude with fixnum-only arithmetic, checking acc*10+d <= max before each step;
# nil on a non-digit byte or when the magnitude would exceed the largest fixnum.
# local
def acr_ets__ets_parse_digits(s: str, i: int, n: int, acc: int) -> int | None:
    if (i >= n):
        return acc
    else:
        b = al_at(s, i)
        if ((b < 48) or (b > 57)):
            return None
        else:
            d = al_wrap((b - 48))
            if (acc > al_wrap((al_wrap((acr_ets__ets_fx_max() - d)) // 10))):
                return None
            else:
                return acr_ets__ets_parse_digits(s, al_wrap((i + 1)), n, al_wrap((al_wrap((acc * 10)) + d)))

# Parse an optionally negative decimal string into a fixnum; nil when malformed or out of fixnum range.
# The one magnitude above the largest fixnum, the smallest fixnum itself, is matched exactly.
# local
def acr_ets__ets_parse_fixnum(s: str) -> int | None:
    n = al_len(s)
    neg = (al_bool((n > 0)) and al_bool(al_num_eq(al_at(s, 0), 45)))
    start = (1 if al_truthy(neg) else 0)
    if (start >= n):
        return None
    elif al_equal(s, "-1152921504606846976"):
        return acr_ets__ets_fx_min()
    else:
        mag = acr_ets__ets_parse_digits(s, start, n, 0)
        if (mag is None):
            return None
        elif al_truthy(neg):
            return al_wrap((0 - mag))
        else:
            return mag

# Add delta to the counter text, returning the new fixnum or a failure symbol ('badarg / 'overflow);
# the range check runs before the addition so fixnum arithmetic never wraps.
# local
def acr_ets__ets_counter_add(cur_text: str | None, delta: int) -> int | str:
    cur = (0 if (cur_text is None) else acr_ets__ets_parse_fixnum(cur_text))
    if (cur is None):
        return sym("badarg")
    elif ((delta > 0) and (cur > al_wrap((acr_ets__ets_fx_max() - delta)))):
        return sym("overflow")
    elif ((delta < 0) and (cur < al_wrap((acr_ets__ets_fx_min() - delta)))):
        return sym("overflow")
    else:
        return al_wrap((cur + delta))

# True when a request deadline has passed, so the shard drops it without applying it.
# local
# !caps: !io
def acr_ets__ets_expired_p(deadline: int) -> bool:
    return (al_bool((deadline > 0)) and al_bool((sys_time_ns() > deadline)))

# Collect only present keys without a separate membership probe.
# local
def acr_ets__ets_read_entries(data: dict[str, str], keys: list[str], acc: list[tuple[str, str]]) -> list[tuple[str, str]]:
    if (keys is None):
        return acc
    else:
        key = head(keys)
        value = al_map_get_or(data, key, None)
        return acr_ets__ets_read_entries(data, tail(keys), (acc if (value is None) else cons(cons(key, value), acc)))

# Apply writes in list order so later duplicate keys win.
# local
def acr_ets__ets_write_entries(data: dict[str, str], entries: list[tuple[str, str]]) -> dict[str, str]:
    if (entries is None):
        return data
    else:
        entry = head(entries)
        return acr_ets__ets_write_entries(map_put(data, head(entry), tail(entry)), tail(entries))

# Shard actor recv-match TCO loop managing one partition of the key-value table.
# local
# !caps: (!io !actors)
def acr_ets__ets_shard_loop(data: dict[str, str]) -> str:
    __xar_msg = recv()  # recv-match
    match __xar_msg:
        case AcrEts__EtsCmdPut(key, val, from_, ref, dl):
            if al_truthy(acr_ets__ets_expired_p(dl)):
                return acr_ets__ets_shard_loop(data)
            else:
                send(from_, AcrEts__EtsReplyOk(ref))
                return acr_ets__ets_shard_loop(map_put(data, key, val))
        case AcrEts__EtsCmdGet(key, from_, ref, dl):
            if al_truthy(acr_ets__ets_expired_p(dl)):
                None
            else:
                send(from_, AcrEts__EtsReplyVal(ref, al_map_get_or(data, key, None)))
            return acr_ets__ets_shard_loop(data)
        case AcrEts__EtsCmdHas(key, from_, ref, dl):
            if al_truthy(acr_ets__ets_expired_p(dl)):
                None
            else:
                send(from_, AcrEts__EtsReplyBool(ref, al_bool((key in data))))
            return acr_ets__ets_shard_loop(data)
        case AcrEts__EtsCmdDel(key, from_, ref, dl):
            if al_truthy(acr_ets__ets_expired_p(dl)):
                return acr_ets__ets_shard_loop(data)
            else:
                data1 = (map_del(data, key) if (key in data) else data)
                send(from_, AcrEts__EtsReplyOk(ref))
                return acr_ets__ets_shard_loop(data1)
        case AcrEts__EtsCmdUpdateCounter(key, delta, from_, ref, dl):
            if al_truthy(acr_ets__ets_expired_p(dl)):
                return acr_ets__ets_shard_loop(data)
            else:
                res = acr_ets__ets_counter_add(al_map_get_or(data, key, None), delta)
                if symbolp(res):
                    send(from_, AcrEts__EtsReplyErr(ref, res))
                    return acr_ets__ets_shard_loop(data)
                else:
                    new_val: int = res
                    send(from_, AcrEts__EtsReplyInt(ref, new_val))
                    return acr_ets__ets_shard_loop(map_put(data, key, str(new_val)))
        case AcrEts__EtsCmdSize(from_, ref, dl):
            if al_truthy(acr_ets__ets_expired_p(dl)):
                None
            else:
                send(from_, AcrEts__EtsReplyInt(ref, al_len(data)))
            return acr_ets__ets_shard_loop(data)
        case AcrEts__EtsCmdKeys(from_, ref, dl):
            if al_truthy(acr_ets__ets_expired_p(dl)):
                None
            else:
                send(from_, AcrEts__EtsReplyKeys(ref, map_keys(data)))
            return acr_ets__ets_shard_loop(data)
        case AcrEts__EtsCmdGetMany(keys, from_, ref, dl):
            if al_truthy(acr_ets__ets_expired_p(dl)):
                None
            else:
                send(from_, AcrEts__EtsReplyMany(ref, acr_ets__ets_read_entries(data, keys, None)))
            return acr_ets__ets_shard_loop(data)
        case AcrEts__EtsCmdPutMany(entries, from_, ref, dl):
            if al_truthy(acr_ets__ets_expired_p(dl)):
                return acr_ets__ets_shard_loop(data)
            else:
                data1 = acr_ets__ets_write_entries(data, entries)
                send(from_, AcrEts__EtsReplyOk(ref))
                return acr_ets__ets_shard_loop(data1)
        case AcrEts__EtsCmdStop():
            return sym("stopped")
        case _:
            return acr_ets__ets_shard_loop(data)

# Spawn n shard actors and collect their typed pids.
# local
# !caps: (!io !actors)
def acr_ets__ets_spawn_shards(n: int, acc: list[Pid[AcrEts__EtsShardCmd]]) -> list[Pid[AcrEts__EtsShardCmd]]:
    if (n <= 0):
        return acc
    else:
        p: Pid[AcrEts__EtsShardCmd] = spawn((lambda : acr_ets__ets_shard_loop({})), None)
        return acr_ets__ets_spawn_shards(al_wrap((n - 1)), cons(p, acc))

# Create a new sharded ETS table with at least 1 actor shard.
# !caps: (!io !actors)
def acr_ets__ets_new(n_shards: int) -> AcrEts__EtsTable:
    n = (1 if (n_shards < 1) else n_shards)
    pids = acr_ets__ets_spawn_shards(n, None)
    return acr_ets__make_etstable(pids, n)

# Route a key to its shard actor pid.
# local
def acr_ets__ets_shard_for(tbl: AcrEts__EtsTable, key: str) -> Pid[AcrEts__EtsShardCmd]:
    return nth(acr_ets__ets_hash_key(key, acr_ets__etstable_n_shards(tbl)), acr_ets__etstable_shards(tbl))

# Milliseconds a request may wait in a shard queue before it is dropped unapplied.
# local
def acr_ets__ets_timeout_ms() -> int:
    return 10000

# Absolute deadline for a new request.
# local
# !caps: !io
def acr_ets__ets_deadline() -> int:
    return al_wrap((sys_time_ns() + al_wrap((acr_ets__ets_timeout_ms() * 1000000))))

# Caller wait: the request deadline plus a grace period for a reply sent just before it.
# local
def acr_ets__ets_wait_ms() -> int:
    return al_wrap((acr_ets__ets_timeout_ms() + 2000))

# Discard replies left over from earlier timed-out calls; calls are synchronous, so none are current.
# local
# !caps: !actors
def acr_ets__ets_flush_stale() -> bool:
    __xar_msg = recv_timeout(0)  # recv-match
    if __xar_msg is None:
        return True
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case AcrEts__EtsReplyOk(_):
                return acr_ets__ets_flush_stale()
            case AcrEts__EtsReplyVal(_, _):
                return acr_ets__ets_flush_stale()
            case AcrEts__EtsReplyBool(_, _):
                return acr_ets__ets_flush_stale()
            case AcrEts__EtsReplyInt(_, _):
                return acr_ets__ets_flush_stale()
            case AcrEts__EtsReplyKeys(_, _):
                return acr_ets__ets_flush_stale()
            case AcrEts__EtsReplyMany(_, _):
                return acr_ets__ets_flush_stale()
            case AcrEts__EtsReplyErr(_, _):
                return acr_ets__ets_flush_stale()

# Insert or update a key-value pair in the sharded ETS table.
# !caps: (!io !actors)
def acr_ets__ets_put(tbl: AcrEts__EtsTable, key: str, val: str) -> bool:
    acr_ets__ets_flush_stale()
    me: Pid[AcrEts__EtsShardReply] = self()
    ref = sys_time_ns()
    send(
        acr_ets__ets_shard_for(tbl, key),
        AcrEts__EtsCmdPut(key, val, me, ref, acr_ets__ets_deadline())
    )
    __xar_msg = recv_timeout(acr_ets__ets_wait_ms())  # recv-match
    if __xar_msg is None:
        return None
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case AcrEts__EtsReplyOk(r2) if al_num_eq(r2, ref):
                return True

# Retrieve the value for a key, or nil if absent.
# !caps: (!io !actors)
def acr_ets__ets_get(tbl: AcrEts__EtsTable, key: str) -> str | None:
    acr_ets__ets_flush_stale()
    me: Pid[AcrEts__EtsShardReply] = self()
    ref = sys_time_ns()
    send(acr_ets__ets_shard_for(tbl, key), AcrEts__EtsCmdGet(key, me, ref, acr_ets__ets_deadline()))
    __xar_msg = recv_timeout(acr_ets__ets_wait_ms())  # recv-match
    if __xar_msg is None:
        return None
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case AcrEts__EtsReplyVal(r2, val) if al_num_eq(r2, ref):
                return val

# Check whether a key exists in the sharded ETS table.
# !caps: (!io !actors)
def acr_ets__ets_has(tbl: AcrEts__EtsTable, key: str) -> bool:
    acr_ets__ets_flush_stale()
    me: Pid[AcrEts__EtsShardReply] = self()
    ref = sys_time_ns()
    send(acr_ets__ets_shard_for(tbl, key), AcrEts__EtsCmdHas(key, me, ref, acr_ets__ets_deadline()))
    __xar_msg = recv_timeout(acr_ets__ets_wait_ms())  # recv-match
    if __xar_msg is None:
        return None
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case AcrEts__EtsReplyBool(r2, flag) if al_num_eq(r2, ref):
                return flag

# Delete a key from the sharded ETS table.
# !caps: (!io !actors)
def acr_ets__ets_del(tbl: AcrEts__EtsTable, key: str) -> bool:
    acr_ets__ets_flush_stale()
    me: Pid[AcrEts__EtsShardReply] = self()
    ref = sys_time_ns()
    send(acr_ets__ets_shard_for(tbl, key), AcrEts__EtsCmdDel(key, me, ref, acr_ets__ets_deadline()))
    __xar_msg = recv_timeout(acr_ets__ets_wait_ms())  # recv-match
    if __xar_msg is None:
        return None
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case AcrEts__EtsReplyOk(r2) if al_num_eq(r2, ref):
                return True

# Atomically add delta to a decimal counter key, returning the new value, or nil when the stored
# value is not a decimal fixnum, the result would leave the fixnum range, or the call timed out.
# !caps: (!io !actors)
def acr_ets__ets_update_counter(tbl: AcrEts__EtsTable, key: str, delta: int) -> int | None:
    acr_ets__ets_flush_stale()
    me: Pid[AcrEts__EtsShardReply] = self()
    ref = sys_time_ns()
    send(
        acr_ets__ets_shard_for(tbl, key),
        AcrEts__EtsCmdUpdateCounter(key, delta, me, ref, acr_ets__ets_deadline())
    )
    __xar_msg = recv_timeout(acr_ets__ets_wait_ms())  # recv-match
    if __xar_msg is None:
        return None
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case AcrEts__EtsReplyInt(r2, val) if al_num_eq(r2, ref):
                return val
            case AcrEts__EtsReplyErr(r2, _) if al_num_eq(r2, ref):
                return None

# Group keys by shard; a read does not need to preserve input order.
# local
def acr_ets__ets_group_keys(keys: list[str], n: int, groups: dict[int, list[str]]) -> dict[int, list[str]]:
    if (keys is None):
        return groups
    else:
        key = head(keys)
        idx = acr_ets__ets_hash_key(key, n)
        return acr_ets__ets_group_keys(tail(keys), n, map_put(groups, idx, cons(key, al_map_get_or(groups, idx, None))))

# Accumulate writes in reverse input order. Reverse each group before sending.
# local
def acr_ets__ets_group_entries(entries: list[tuple[str, str]], n: int, groups: dict[int, list[tuple[str, str]]]) -> dict[int, list[tuple[str, str]]]:
    if (entries is None):
        return groups
    else:
        entry = head(entries)
        idx = acr_ets__ets_hash_key(head(entry), n)
        return acr_ets__ets_group_entries(tail(entries), n, map_put(groups, idx, cons(entry, al_map_get_or(groups, idx, None))))

# Bound each wait against the same batch deadline with the scalar reply grace period.
# local
# !caps: !io
def acr_ets__ets_batch_wait(deadline: int) -> int:
    left = al_wrap((al_wrap((deadline + 2000000000)) - sys_time_ns()))
    if (left <= 0):
        return 0
    else:
        return al_wrap((al_wrap((left // 1000000)) + 1))

# Send one read batch per populated shard before awaiting any responses.
# local
# !caps: !actors
def acr_ets__ets_send_reads(shards: list[Pid[AcrEts__EtsShardCmd]], idx: int, groups: dict[int, list[str]], me: Pid[AcrEts__EtsShardReply], ref: int, deadline: int) -> bool:
    if (shards is None):
        return True
    else:
        keys = al_map_get_or(groups, idx, None)
        if (keys is None):
            None
        else:
            send(head(shards), AcrEts__EtsCmdGetMany(keys, me, ref, deadline))
        return acr_ets__ets_send_reads(tail(shards), al_wrap((idx + 1)), groups, me, ref, deadline)

# Send each populated shard one ordered write batch.
# local
# !caps: !actors
def acr_ets__ets_send_writes(shards: list[Pid[AcrEts__EtsShardCmd]], idx: int, groups: dict[int, list[tuple[str, str]]], me: Pid[AcrEts__EtsShardReply], ref: int, deadline: int) -> bool:
    if (shards is None):
        return True
    else:
        entries = al_map_get_or(groups, idx, None)
        if (entries is None):
            None
        else:
            send(head(shards), AcrEts__EtsCmdPutMany(reverse(entries), me, ref, deadline))
        return acr_ets__ets_send_writes(tail(shards), al_wrap((idx + 1)), groups, me, ref, deadline)

# Merge shard replies as they arrive, discarding partial read results on timeout.
# local
# !caps: (!io !actors)
def acr_ets__ets_await_reads(n: int, ref: int, deadline: int, acc: dict[str, str]) -> dict[str, str] | None:
    if al_num_eq(n, 0):
        return acc
    else:
        __xar_msg = recv_timeout(acr_ets__ets_batch_wait(deadline))  # recv-match
        if __xar_msg is None:
            return None
        else:
            __xar_m = __xar_msg[1]
            match __xar_m:
                case AcrEts__EtsReplyMany(r2, entries) if al_num_eq(r2, ref):
                    return acr_ets__ets_await_reads(al_wrap((n - 1)), ref, deadline, acr_ets__ets_write_entries(acc, entries))

# Acknowledge success only after every destination shard completes its batch.
# local
# !caps: (!io !actors)
def acr_ets__ets_await_writes(n: int, ref: int, deadline: int) -> bool:
    if al_num_eq(n, 0):
        return True
    else:
        __xar_msg = recv_timeout(acr_ets__ets_batch_wait(deadline))  # recv-match
        if __xar_msg is None:
            return None
        else:
            __xar_m = __xar_msg[1]
            match __xar_m:
                case AcrEts__EtsReplyOk(r2) if al_num_eq(r2, ref):
                    return acr_ets__ets_await_writes(al_wrap((n - 1)), ref, deadline)

# Read one snapshot per occupied shard, omitting missing keys. Return nil on reply timeout.
# !caps: (!io !actors)
def acr_ets__ets_get_many(tbl: AcrEts__EtsTable, keys: list[str]) -> dict[str, str] | None:
    if (keys is None):
        return {}
    else:
        groups = acr_ets__ets_group_keys(keys, acr_ets__etstable_n_shards(tbl), {})
        _flushed = acr_ets__ets_flush_stale()
        ref = sys_time_ns()
        deadline = al_wrap((ref + al_wrap((acr_ets__ets_timeout_ms() * 1000000))))
        acr_ets__ets_send_reads(acr_ets__etstable_shards(tbl), 0, groups, self(), ref, deadline)
        return acr_ets__ets_await_reads(al_len(groups), ref, deadline, {})

# Write independently across shards; last duplicate wins. Failure may leave partial writes.
# !caps: (!io !actors)
def acr_ets__ets_put_many(tbl: AcrEts__EtsTable, entries: list[tuple[str, str]]) -> bool:
    if (entries is None):
        return True
    else:
        groups = acr_ets__ets_group_entries(entries, acr_ets__etstable_n_shards(tbl), {})
        _flushed = acr_ets__ets_flush_stale()
        ref = sys_time_ns()
        deadline = al_wrap((ref + al_wrap((acr_ets__ets_timeout_ms() * 1000000))))
        acr_ets__ets_send_writes(acr_ets__etstable_shards(tbl), 0, groups, self(), ref, deadline)
        return acr_ets__ets_await_writes(al_len(groups), ref, deadline)

# Accumulate shard sizes by querying each shard sequentially.
# local
# !caps: (!io !actors)
def acr_ets__ets_size_loop(tbl: AcrEts__EtsTable, i: int, n: int, acc: int) -> int:
    if (i >= n):
        return acc
    else:
        shard = nth(i, acr_ets__etstable_shards(tbl))
        me: Pid[AcrEts__EtsShardReply] = self()
        ref = sys_time_ns()
        _s = send(shard, AcrEts__EtsCmdSize(me, ref, acr_ets__ets_deadline()))
        sz = (
            lambda __xar_msg:
                (
                    0
                    if (__xar_msg is None)
                    else (
                        lambda __xar_m:
                            (
                                (lambda r2, val: val)(__xar_m.ref, __xar_m.num)
                                if (isinstance(__xar_m, AcrEts__EtsReplyInt) and (lambda r2, val: al_num_eq(r2, ref))(__xar_m.ref, __xar_m.num))
                                else None
                            )
                    )(__xar_msg[1])
                )
        )(recv_timeout(acr_ets__ets_wait_ms()))
        return acr_ets__ets_size_loop(tbl, al_wrap((i + 1)), n, al_wrap((acc + sz)))

# Return the total number of entries across all shards (not an atomic cross-shard snapshot).
# !caps: (!io !actors)
def acr_ets__ets_size(tbl: AcrEts__EtsTable) -> int:
    acr_ets__ets_flush_stale()
    return acr_ets__ets_size_loop(tbl, 0, acr_ets__etstable_n_shards(tbl), 0)

# Accumulate keys from each shard sequentially.
# local
# !caps: (!io !actors)
def acr_ets__ets_keys_loop(tbl: AcrEts__EtsTable, i: int, n: int, acc: list[str]) -> list[str]:
    if (i >= n):
        return acc
    else:
        shard = nth(i, acr_ets__etstable_shards(tbl))
        me: Pid[AcrEts__EtsShardReply] = self()
        ref = sys_time_ns()
        _s = send(shard, AcrEts__EtsCmdKeys(me, ref, acr_ets__ets_deadline()))
        ks = (
            lambda __xar_msg:
                (
                    None
                    if (__xar_msg is None)
                    else (
                        lambda __xar_m:
                            (
                                (lambda r2, val: val)(__xar_m.ref, __xar_m.ks)
                                if (isinstance(__xar_m, AcrEts__EtsReplyKeys) and (lambda r2, val: al_num_eq(r2, ref))(__xar_m.ref, __xar_m.ks))
                                else None
                            )
                    )(__xar_msg[1])
                )
        )(recv_timeout(acr_ets__ets_wait_ms()))
        return acr_ets__ets_keys_loop(tbl, al_wrap((i + 1)), n, append(acc, ks))

# Return all keys across all shards as a single flat list (not an atomic cross-shard snapshot).
# !caps: (!io !actors)
def acr_ets__ets_keys(tbl: AcrEts__EtsTable) -> list[str]:
    acr_ets__ets_flush_stale()
    return acr_ets__ets_keys_loop(tbl, 0, acr_ets__etstable_n_shards(tbl), None)

# Send stop signal to each shard actor in the list.
# local
# !caps: !actors
def acr_ets__ets_delete_shards(shards: list[Pid[AcrEts__EtsShardCmd]]) -> bool:
    if (shards is None):
        return True
    else:
        send(head(shards), AcrEts__EtsCmdStop())
        return acr_ets__ets_delete_shards(tail(shards))

# Delete the entire ETS table by asking every shard actor to stop (asynchronous; no exit barrier).
# !caps: !actors
def acr_ets__ets_delete_table(tbl: AcrEts__EtsTable) -> bool:
    return acr_ets__ets_delete_shards(acr_ets__etstable_shards(tbl))

