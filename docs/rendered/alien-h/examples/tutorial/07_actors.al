//! examples/tutorial/07_actors.aln -- Lesson 7: Stateful concurrency with typed actors & selective receive
//! Stock actors: build/alien --strict-types --file examples/tutorial/07_actors.aln --run main
//! Green actors: build/alien --acr --strict-types --file examples/tutorial/07_actors.aln --run main

/// Reply messages sent back from the ledger actor to a caller.
enum replymsg { totalreply(cents: i64), stopped() }

/// Typed actor handle that only accepts ReplyMsg values.
type replypid = pid<replymsg>;

/// Command protocol accepted by the stateful ledger actor.
enum ledgermsg { addexpense(cents: i64), gettotal(`reply-to`: replypid), stop(`reply-to`: replypid) }

/// Typed actor handle that only accepts LedgerMsg commands.
type ledgerpid = pid<ledgermsg>;

/// Stateful actor loop holding the running total purely as a tail-recursive argument (zero locks).
sexp("(def- ledger-loop ((total i64)) -> i64 !actors\n  (recv-match\n    ((AddExpense cents) (ledger-loop (+ total cents)))\n    ((GetTotal caller)\n     (progn\n       (send caller (TotalReply total))\n       (ledger-loop total)))\n    ((Stop caller)\n     (progn\n       (send caller (Stopped))\n       total))))")

/// Selectively receives a TotalReply from the ledger actor.
sexp("(def- await-total () -> i64 !actors\n  (recv-match\n    ((TotalReply cents) cents)))")

/// Selectively receives the synchronous Stopped confirmation before main exits.
sexp("(def- await-stop () -> sym !actors\n  (recv-match\n    ((Stopped) 'stopped)))")

/// Spawns a stateful ledger actor, sends three expenses, queries the running total, and confirms shutdown.
pub fn main() -> i64 (!io !actors) {
  let ledger: ledgerpid = spawn(`ledger-loop`, list(0));
  let _1 = send(ledger, addexpense(1250));
  let _2 = send(ledger, addexpense(480));
  let _3 = send(ledger, addexpense(2305));
  let _4 = send(ledger, gettotal(self()));
  let total = `await-total`();
  let _5 = send(ledger, stop(self()));
  let _6 = `await-stop`();
  print(cat("Actor ledger total: ", str(total)));
  0
}
