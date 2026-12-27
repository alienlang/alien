# [Alien pure view (python) | 4 fns, 2 structs | 4 effectful]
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
def al_str(x): return "nil" if x is None or x is False else ("t" if x is True else str(x))  # str: nil and t keep their Alien spelling, never None or True

# Reply messages sent back from the ledger actor to a caller.
@dataclass(frozen=True)
class TotalReply:
    cents: int

@dataclass(frozen=True)
class Stopped:
    pass

ReplyMsg = TotalReply | Stopped

# Typed actor handle that only accepts ReplyMsg values.
type ReplyPid = Pid[ReplyMsg]

# Command protocol accepted by the stateful ledger actor.
@dataclass(frozen=True)
class AddExpense:
    cents: int

@dataclass(frozen=True)
class GetTotal:
    reply_to: ReplyPid

@dataclass(frozen=True)
class Stop:
    reply_to: ReplyPid

LedgerMsg = AddExpense | GetTotal | Stop

# Typed actor handle that only accepts LedgerMsg commands.
type LedgerPid = Pid[LedgerMsg]

# Stateful actor loop holding the running total purely as a tail-recursive argument (zero locks).
# local
# !caps: !actors
def ledger_loop(total: int) -> int:
    __xar_msg = recv()  # recv-match
    match __xar_msg:
        case AddExpense(cents):
            return ledger_loop((total + cents))
        case GetTotal(caller):
            send(caller, TotalReply(total))
            return ledger_loop(total)
        case Stop(caller):
            send(caller, Stopped())
            return total

# Selectively receives a TotalReply from the ledger actor.
# local
# !caps: !actors
def await_total() -> int:
    __xar_msg = recv()  # recv-match
    match __xar_msg:
        case TotalReply(cents):
            return cents

# Selectively receives the synchronous Stopped confirmation before main exits.
# local
# !caps: !actors
def await_stop() -> str:
    __xar_msg = recv()  # recv-match
    match __xar_msg:
        case Stopped():
            return sym("stopped")

# Spawns a stateful ledger actor, sends three expenses, queries the running total, and confirms shutdown.
# !caps: (!io !actors)
def main() -> int:
    ledger: LedgerPid = spawn(ledger_loop, [0])
    _1 = send(ledger, AddExpense(1250))
    _2 = send(ledger, AddExpense(480))
    _3 = send(ledger, AddExpense(2305))
    _4 = send(ledger, GetTotal(self()))
    total = await_total()
    _5 = send(ledger, Stop(self()))
    _6 = await_stop()
    print(("Actor ledger total: " + al_str(total)))
    return 0

