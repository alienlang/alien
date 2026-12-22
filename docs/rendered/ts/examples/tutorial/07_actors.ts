// [Alien pure view (ts) | 4 fns, 2 structs | 4 effectful]
// effects: spawn=1
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n

/** Reply messages sent back from the ledger actor to a caller. */
export type ReplyMsg = { tag: "TotalReply"; cents: bigint } | { tag: "Stopped" };
export function TotalReply(cents: bigint): ReplyMsg { return { tag: "TotalReply", cents }; }
export function Stopped(): ReplyMsg { return { tag: "Stopped" }; }

/** Typed actor handle that only accepts ReplyMsg values. */
export type ReplyPid = Pid<ReplyMsg>;

/** Command protocol accepted by the stateful ledger actor. */
export type LedgerMsg = { tag: "AddExpense"; cents: bigint } | { tag: "GetTotal"; replyTo: ReplyPid } | { tag: "Stop"; replyTo: ReplyPid };
export function AddExpense(cents: bigint): LedgerMsg { return { tag: "AddExpense", cents }; }
export function GetTotal(replyTo: ReplyPid): LedgerMsg { return { tag: "GetTotal", replyTo }; }
export function Stop(replyTo: ReplyPid): LedgerMsg { return { tag: "Stop", replyTo }; }

/** Typed actor handle that only accepts LedgerMsg commands. */
export type LedgerPid = Pid<LedgerMsg>;

/** Stateful actor loop holding the running total purely as a tail-recursive argument (zero locks). */
// local
/** @caps !actors */
function ledgerLoop(total: bigint): bigint {
  const __xar_msg = recv(); // recv-match
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AddExpense")) {
    const cents = __xar_msg.cents;
    return ledgerLoop((total + cents));
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "GetTotal")) {
    const caller = __xar_msg.replyTo;
    send(caller, TotalReply(total));
    return ledgerLoop(total);
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "Stop")) {
    const caller = __xar_msg.replyTo;
    send(caller, Stopped());
    return total;
  }
  return null;
}

/** Selectively receives a TotalReply from the ledger actor. */
// local
/** @caps !actors */
function awaitTotal(): bigint {
  const __xar_msg = recv(); // recv-match
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "TotalReply")) {
    const cents = __xar_msg.cents;
    return cents;
  }
  return null;
}

/** Selectively receives the synchronous Stopped confirmation before main exits. */
// local
/** @caps !actors */
function awaitStop(): string {
  const __xar_msg = recv(); // recv-match
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "Stopped")) {
    return sym("stopped");
  }
  return null;
}

/** Spawns a stateful ledger actor, sends three expenses, queries the running total, and confirms shutdown. */
/** @caps (!io !actors) */
export function main(): bigint {
  const ledger: LedgerPid = spawn(ledgerLoop, [0n]);
  const _1 = send(ledger, AddExpense(1250n));
  const _2 = send(ledger, AddExpense(480n));
  const _3 = send(ledger, AddExpense(2305n));
  const _4 = send(ledger, GetTotal(self()));
  const total = awaitTotal();
  const _5 = send(ledger, Stop(self()));
  const _6 = awaitStop();
  print(("Actor ledger total: " + al_str(total)));
  return 0n;
}

