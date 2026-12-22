// [Alien pure view (rust) | 4 fns, 2 structs | 4 effectful]
// effects: spawn=1

/// Reply messages sent back from the ledger actor to a caller.
#[derive(Debug, Clone, PartialEq)]
pub enum ReplyMsg {
    TotalReply(i64),
    Stopped,
}

/// Typed actor handle that only accepts ReplyMsg values.
pub type ReplyPid = Pid<ReplyMsg>;

/// Command protocol accepted by the stateful ledger actor.
#[derive(Debug, Clone, PartialEq)]
pub enum LedgerMsg {
    AddExpense(i64),
    GetTotal(ReplyPid),
    Stop(ReplyPid),
}

/// Typed actor handle that only accepts LedgerMsg commands.
pub type LedgerPid = Pid<LedgerMsg>;

/// Stateful actor loop holding the running total purely as a tail-recursive argument (zero locks).
// local
// !caps: !actors
fn ledger_loop(total: i64) -> i64 {
    let __xar_msg = recv(); // recv-match
    match __xar_msg {
        LedgerMsg::AddExpense(cents) => {
            ledger_loop((total + cents))
        }
        LedgerMsg::GetTotal(caller) => {
            send(caller, ReplyMsg::TotalReply(total));
            ledger_loop(total)
        }
        LedgerMsg::Stop(caller) => {
            send(caller, ReplyMsg::Stopped);
            total
        }
    }
}

/// Selectively receives a TotalReply from the ledger actor.
// local
// !caps: !actors
fn await_total() -> i64 {
    let __xar_msg = recv(); // recv-match
    match __xar_msg {
        ReplyMsg::TotalReply(cents) => {
            cents
        }
    }
}

/// Selectively receives the synchronous Stopped confirmation before main exits.
// local
// !caps: !actors
fn await_stop() -> Symbol {
    let __xar_msg = recv(); // recv-match
    match __xar_msg {
        ReplyMsg::Stopped => {
            sym("stopped")
        }
    }
}

/// Spawns a stateful ledger actor, sends three expenses, queries the running total, and confirms shutdown.
// !caps: (!io !actors)
pub fn main() -> i64 {
    let ledger: LedgerPid = spawn(ledger_loop, vec![0]);
    let _1 = send(ledger, LedgerMsg::AddExpense(1250));
    let _2 = send(ledger, LedgerMsg::AddExpense(480));
    let _3 = send(ledger, LedgerMsg::AddExpense(2305));
    let _4 = send(ledger, LedgerMsg::GetTotal(self_()));
    let total = await_total();
    let _5 = send(ledger, LedgerMsg::Stop(self_()));
    let _6 = await_stop();
    print(concat("Actor ledger total: ", total.to_string()));
    0
}

