// [Alien pure view (js) | 45 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x) => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x) => (x ? true : null); // Alien predicates return true or null (nil)
const al_or = (a, b) => (al_truthy(a) ? a : b()); // Alien `or`: first non-nil operand
const al_eq = (a, b) => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
function al_equal(a, b) { // equal: structural (NaN != NaN even in shared containers); returns true or null
  if (a === null || typeof a !== "object") return a === b ? true : null;
  if (b === null || typeof b !== "object") return null;
  if (Array.isArray(a) !== Array.isArray(b)) return null;
  if (a instanceof Map && b instanceof Map) return (a.size === b.size && [...a].every(([k, v]) => b.has(k) && al_equal(k, k) === true && al_equal(v, b.get(k)) === true)) ? true : null;
  if (a.constructor !== b.constructor) return null;
  const ka = Object.keys(a), kb = Object.keys(b);
  return (ka.length === kb.length && ka.every((k) => Object.prototype.hasOwnProperty.call(b, k) && al_equal(a[k], b[k]) === true)) ? true : null;
}
function al_bytes(s) { // UTF-8 bytes of a string; a lone surrogate U+DC80..U+DCFF stands for the raw byte 0x80..0xFF
  const out = [];
  for (const ch of s) {
    const c = ch.codePointAt(0);
    if (c >= 0xDC80 && c <= 0xDCFF) out.push(c - 0xDC00);
    else for (const b of new TextEncoder().encode(ch)) out.push(b);
  }
  return Uint8Array.from(out);
}
function al_idx(i) { // integer index (BigInt) -> JS Number for array/string access; a float index is an error as in Alien
  if (typeof i !== "bigint") throw new TypeError("index must be an integer");
  return Number(i);
}
function al_at(v, i) { // at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
  if (v === null) return null;
  const b = typeof v === "string" ? al_bytes(v) : v; // strings are byte strings (UTF-8)
  const k = i < 0 ? b.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= b.length) throw new Error("Index out of bounds");
  return (b instanceof Uint8Array || b instanceof Int32Array) ? BigInt(b[k]) : b[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
function al_map_get_or(m, k, d) { // preserves nil values when key is present
  if (!(m instanceof Map)) throw new TypeError("map-get-or: expected map");
  return m.has(k) ? m.get(k) : d;
}
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Removes binding names declared by `let`/`let*`/`let-mv` from `scope` when scanning shadowed inner bodies. */
// local
/** @param {readonly unknown[]} bs @param {ReadonlyMap<string, bigint>} scope @returns {ReadonlyMap<string, bigint>} */
function xalAsDropBindNames(bs, scope) {
  if ((bs === null)) {
    return scope;
  } else {
    const b = head(bs);
    return xalAsDropBindNames(tail(bs), (
      (pairp(b) && symbolp(head(b)))
        ? (() => {
          const nm = symbolToString(head(b));
          if (scope.has(nm)) {
            return mapDel(scope, nm);
          } else {
            return scope;
          }
        })()
        : scope
    ));
  }
}

/** Collects ordered distinct outer lexical `lid`s assigned by `set!` in a statement list, respecting shadowing. */
// local
/** @param {readonly unknown[]} stmts @param {ReadonlyMap<string, bigint>} scope @param {ReadonlyMap<bigint, boolean>} seen @param {readonly bigint[]} acc @returns {[readonly bigint[], ReadonlyMap<bigint, boolean>]} */
function xalAsAssignedLidsLoop(stmts, scope, seen, acc) {
  if ((stmts === null)) {
    return cons(acc, seen);
  } else {
    const s = head(stmts);
    const rest = tail(stmts);
    if ((!(pairp(s) && symbolp(head(s))))) {
      return xalAsAssignedLidsLoop(rest, scope, seen, acc);
    } else {
      const op = head(s);
      if (al_eq(op, sym("set!"))) {
        const nm = symbolToString(nth(1n, s));
        const lid = al_map_get_or(scope, nm, -1n);
        if (((lid >= 0n) && (!seen.has(lid)))) {
          return xalAsAssignedLidsLoop(rest, scope, mapPut(seen, lid, true), cons(lid, acc));
        } else {
          return xalAsAssignedLidsLoop(rest, scope, seen, acc);
        }
      } else if ((al_eq(op, sym("let")) || al_eq(op, sym("let*")))) {
        const sc1 = xalAsDropBindNames(nth(1n, s), scope);
        const r1 = xalAsAssignedLidsLoop(tail(tail(s)), sc1, seen, acc);
        return xalAsAssignedLidsLoop(rest, scope, tail(r1), head(r1));
      } else if (al_eq(op, sym("let-mv"))) {
        const sc1 = xalAsDropBindNames(nth(1n, s), scope);
        const r1 = xalAsAssignedLidsLoop(tail(tail(tail(s))), sc1, seen, acc);
        return xalAsAssignedLidsLoop(rest, scope, tail(r1), head(r1));
      } else if (al_eq(op, sym("if"))) {
        const r1 = xalAsAssignedLidsLoop([nth(2n, s)], scope, seen, acc);
        const r2 = (
          (xalProperListLen(s) === 4n)
            ? xalAsAssignedLidsLoop([nth(3n, s)], scope, tail(r1), head(r1))
            : r1
        );
        return xalAsAssignedLidsLoop(rest, scope, tail(r2), head(r2));
      } else if (al_eq(op, sym("while"))) {
        const r1 = xalAsAssignedLidsLoop(tail(tail(s)), scope, seen, acc);
        return xalAsAssignedLidsLoop(rest, scope, tail(r1), head(r1));
      } else if (al_eq(op, sym("progn"))) {
        const r1 = xalAsAssignedLidsLoop(tail(s), scope, seen, acc);
        return xalAsAssignedLidsLoop(rest, scope, tail(r1), head(r1));
      } else {
        return xalAsAssignedLidsLoop(rest, scope, seen, acc);
      }
    }
  }
}

/** Returns ordered list of outer lexical `lid`s assigned by `set!` in `stmts`. */
// local
/** @param {readonly unknown[]} stmts @param {ReadonlyMap<string, bigint>} scope @returns {readonly bigint[]} */
function xalAsAssignedLids(stmts, scope) {
  return reverse(head(xalAsAssignedLidsLoop(stmts, scope, new Map(), null)));
}

/** Returns true if `stmts` contains a `(break)` outside any nested `(while ...)`. */
// local
/** @param {readonly unknown[]} stmts @returns {boolean} */
function xalAsHasBreakP(stmts) {
  if ((stmts === null)) {
    return null;
  } else {
    const s = head(stmts);
    if ((!(pairp(s) && symbolp(head(s))))) {
      return xalAsHasBreakP(tail(stmts));
    } else {
      const op = head(s);
      if (al_eq(op, sym("break"))) {
        return true;
      } else if (al_eq(op, sym("while"))) {
        return xalAsHasBreakP(tail(stmts));
      } else if ((al_eq(op, sym("let")) || al_eq(op, sym("let*")))) {
        return al_or(xalAsHasBreakP(tail(tail(s))), () => xalAsHasBreakP(tail(stmts)));
      } else if (al_eq(op, sym("let-mv"))) {
        return al_or(xalAsHasBreakP(tail(tail(tail(s)))), () => xalAsHasBreakP(tail(stmts)));
      } else if (al_eq(op, sym("if"))) {
        return al_or(
          xalAsHasBreakP([nth(2n, s)]),
          () => al_or(
            ((xalProperListLen(s) === 4n) ? xalAsHasBreakP([nth(3n, s)]) : null),
            () => xalAsHasBreakP(tail(stmts))
          )
        );
      } else if (al_eq(op, sym("progn"))) {
        return al_or(xalAsHasBreakP(tail(s)), () => xalAsHasBreakP(tail(stmts)));
      } else {
        return xalAsHasBreakP(tail(stmts));
      }
    }
  }
}

/** Returns true if `stmt` definitely exits via `return` or `break` on all control-flow paths. */
// local
/** @param {unknown} s @returns {boolean} */
function xalAsStmtExitsP(s) {
  if ((!(pairp(s) && symbolp(head(s))))) {
    return null;
  } else {
    const op = head(s);
    if ((al_eq(op, sym("return")) || al_eq(op, sym("break")))) {
      return true;
    } else if ((al_eq(op, sym("if")) && (xalProperListLen(s) === 4n))) {
      return (al_truthy(xalAsStmtExitsP(nth(2n, s))) ? xalAsStmtExitsP(nth(3n, s)) : null);
    } else if ((al_eq(op, sym("let")) || al_eq(op, sym("let*")))) {
      return xalAsStmtsExitP(tail(tail(s)));
    } else if (al_eq(op, sym("let-mv"))) {
      return xalAsStmtsExitP(tail(tail(tail(s))));
    } else if (al_eq(op, sym("progn"))) {
      return xalAsStmtsExitP(tail(s));
    } else {
      return null;
    }
  }
}

/** Returns true if any statement in `stmts` definitely exits before falling through. */
// local
/** @param {readonly unknown[]} stmts @returns {boolean} */
function xalAsStmtsExitP(stmts) {
  if ((stmts === null)) {
    return null;
  } else {
    return al_or(xalAsStmtExitsP(head(stmts)), () => xalAsStmtsExitP(tail(stmts)));
  }
}

/** Returns true if any expression or statement in worklist `wl` invokes an `io-active-p` op or `uses-io` callee. */
// local
/** @param {readonly unknown[]} wl @param {readonly unknown[]} ectx @returns {boolean} */
function xalAsUsesOracleP(wl, ectx) {
  if ((wl === null)) {
    return null;
  } else {
    const x = head(wl);
    const rest = tail(wl);
    if ((!(pairp(x) && al_truthy(xalProperListP(x)) && symbolp(head(x))))) {
      return xalAsUsesOracleP(rest, ectx);
    } else {
      const op = head(x);
      if (al_truthy(xalAsIoActiveP(op, al_at(ectx, 3n), al_at(ectx, 4n)))) {
        return true;
      } else if (al_eq(op, sym("call-leaf"))) {
        const cal = ((al_at(ectx, 2n)).get(symbolToString(nth(1n, x))) ?? null);
        if (al_truthy(al_at(cal, 4n))) {
          return true;
        } else {
          return xalAsUsesOracleP(xalAppendFast(tail(tail(x)), rest), ectx);
        }
      } else if ((al_eq(op, sym("let")) || al_eq(op, sym("let*")))) {
        return xalAsUsesOracleP(xalAsPushLetInits(nth(1n, x), xalAppendFast(tail(tail(x)), rest)), ectx);
      } else if (al_eq(op, sym("let-mv"))) {
        return true;
      } else {
        return xalAsUsesOracleP(xalAppendFast(tail(x), rest), ectx);
      }
    }
  }
}

/** Builds a membership map `lid -> t` for a list of `lid`s. */
// local
/** @param {readonly bigint[]} lids @param {ReadonlyMap<bigint, boolean>} acc @returns {ReadonlyMap<bigint, boolean>} */
function xalAsLidSet(lids, acc) {
  if ((lids === null)) {
    return acc;
  } else {
    return xalAsLidSet(tail(lids), mapPut(acc, head(lids), true));
  }
}

/** Collects all symbol names occurring anywhere inside forms `wl` into a set for conservative outer-ref filtering. */
// local
/** @param {readonly unknown[]} wl @param {ReadonlyMap<string, boolean>} acc @returns {ReadonlyMap<string, boolean>} */
function xalAsCollectSyms(wl, acc) {
  if ((wl === null)) {
    return acc;
  } else {
    const x = head(wl);
    const rest = tail(wl);
    if (symbolp(x)) {
      return xalAsCollectSyms(rest, mapPut(acc, symbolToString(x), true));
    } else if (pairp(x)) {
      return xalAsCollectSyms(cons(head(x), cons(tail(x), rest)), acc);
    } else {
      return xalAsCollectSyms(rest, acc);
    }
  }
}

/** Collects outer read-only scalar `(cons 'scalar lid)` and slice `(cons 'slice snm)` bindings referenced by a loop. */
// local
/** @param {ReadonlyMap<string, bigint>} scope @param {ReadonlyMap<string, string>} roSlices @param {ReadonlyMap<bigint, boolean>} mutSet @param {ReadonlyMap<string, boolean>} syms @returns {readonly [string, unknown][]} */
function xalAsLoopOuterRefs(scope, roSlices, mutSet, syms) {
  const sks = mapKeys(scope);
  const scRefs = xalAsFilterScRefs(sks, scope, mutSet, syms, new Map(), null);
  const slRefs = xalAsFilterSlRefs(mapKeys(roSlices), syms, null);
  return xalAppendFast(scRefs, slRefs);
}

/** Filters outer read-only scalar `lid`s referenced in `syms`. */
// local
/** @param {readonly string[]} ks @param {ReadonlyMap<string, bigint>} scope @param {ReadonlyMap<bigint, boolean>} mutSet @param {ReadonlyMap<string, boolean>} syms @param {ReadonlyMap<bigint, boolean>} seen @param {readonly [string, unknown][]} acc @returns {readonly [string, unknown][]} */
function xalAsFilterScRefs(ks, scope, mutSet, syms, seen, acc) {
  if ((ks === null)) {
    return reverse(acc);
  } else {
    const nm = head(ks);
    const lid = (scope.get(nm) ?? null);
    if ((syms.has(nm) && (!mutSet.has(lid)) && (!seen.has(lid)))) {
      return xalAsFilterScRefs(tail(ks), scope, mutSet, syms, mapPut(seen, lid, true), cons(cons(sym("scalar"), lid), acc));
    } else {
      return xalAsFilterScRefs(tail(ks), scope, mutSet, syms, seen, acc);
    }
  }
}

/** Filters outer read-only slice names referenced in `syms`. */
// local
/** @param {readonly string[]} ks @param {ReadonlyMap<string, boolean>} syms @param {readonly [string, unknown][]} acc @returns {readonly [string, unknown][]} */
function xalAsFilterSlRefs(ks, syms, acc) {
  if ((ks === null)) {
    return reverse(acc);
  } else {
    const nm = head(ks);
    return xalAsFilterSlRefs(tail(ks), syms, (syms.has(nm) ? cons(cons(sym("slice"), nm), acc) : acc));
  }
}

/** Collects current Lean variable strings for a list of `lid`s from `est.vals`. */
// local
/** @param {readonly bigint[]} lids @param {ReadonlyMap<bigint, string>} vals @param {readonly string[]} acc @returns {readonly string[]} */
function xalAsLidVars(lids, vals, acc) {
  if ((lids === null)) {
    return reverse(acc);
  } else {
    return xalAsLidVars(tail(lids), vals, cons((vals.get(head(lids)) ?? null), acc));
  }
}

/** Builds a list of `"Word"` type strings matching the length of `lids`. */
// local
/** @param {readonly bigint[]} lids @param {readonly string[]} acc @returns {readonly string[]} */
function xalAsWordTypes(lids, acc) {
  if ((lids === null)) {
    return acc;
  } else {
    return xalAsWordTypes(tail(lids), cons("Word", acc));
  }
}

/** Allocates fresh Lean variable names for every `lid` in `lids`, returning `(vec vars-list new-vals est')`. */
// local
/** @param {readonly bigint[]} lids @param {ReadonlyMap<bigint, string>} vals @param {readonly unknown[]} est @param {readonly string[]} acc @returns {readonly unknown[]} */
function xalAsFreshLids(lids, vals, est, acc) {
  if ((lids === null)) {
    return [reverse(acc), vals, est];
  } else {
    const fv = xalAsFreshVar("lv", est);
    return xalAsFreshLids(tail(lids), mapPut(vals, head(lids), head(fv)), tail(fv), cons(head(fv), acc));
  }
}

/** Emits a return expression `v` with MutState `ms` in the active control-flow `mode`. */
// local
/** @param {string} v @param {string} ms @param {readonly unknown[]} mode @returns {string} */
function xalAsEmitRetVal(v, ms, mode) {
  const k = al_at(mode, 0n);
  if (al_eq(k, sym("fn"))) {
    return ("SRes.ok " + v + " " + ms);
  } else if (al_eq(k, sym("loop"))) {
    return ("SRes.ok (Flow.ret " + v + ") " + ms);
  } else if (al_eq(k, sym("join-brk"))) {
    return ("SRes.ok (Flow.ret (Flow.ret " + v + ")) " + ms);
  } else {
    return ("SRes.ok (Flow.ret " + v + ") " + ms);
  }
}

/** Emits a break exit with loop state `ls` and MutState `ms` in the active control-flow `mode`. */
// local
/** @param {string} ls @param {string} ms @param {readonly unknown[]} mode @returns {string} */
function xalAsEmitBreakVal(ls, ms, mode) {
  if (al_eq(al_at(mode, 0n), sym("join-brk"))) {
    return ("SRes.ok (Flow.ret (Flow.next " + ls + ")) " + ms);
  } else {
    return ("SRes.ok (Flow.next " + ls + ") " + ms);
  }
}

/** Emits the fallthrough exit at the end of a statement sequence for the active `mode`. */
// local
/** @param {readonly unknown[]} ectx @param {readonly unknown[]} est @param {readonly unknown[]} mode @returns {[string, readonly unknown[]]} */
function xalAsEmitFallthrough(ectx, est, mode) {
  const k = al_at(mode, 0n);
  const ms = xalAsPackMs(al_at(ectx, 5n), al_at(est, 4n));
  if (al_eq(k, sym("loop"))) {
    const lfn = al_at(mode, 1n);
    const fvar = al_at(mode, 2n);
    const useIo = al_at(mode, 3n);
    const invArgs = al_at(mode, 4n);
    const mlids = al_at(mode, 5n);
    const mvars = xalAsLidVars(mlids, al_at(est, 3n), null);
    const msvars = xalAsLiveVars(al_at(ectx, 5n), al_at(est, 4n), null);
    const a0 = (al_truthy(useIo) ? cons(fvar, cons("oracle", invArgs)) : cons(fvar, invArgs));
    const allArgs = xalAppendFast(a0, xalAppendFast(mvars, msvars));
    return cons((lfn + " " + xalJoin(allArgs, " ")), est);
  } else if ((al_eq(k, sym("join")) || al_eq(k, sym("join-brk")))) {
    const jv = xalAsTupleVal(xalAsLidVars(al_at(mode, 1n), al_at(est, 3n), null));
    return cons(("SRes.ok (Flow.next " + jv + ") " + ms), est);
  } else {
    return cons(("SRes.trap " + ms), est);
  }
}

/** Evaluates parallel `let` initializers in `outer-est`, then binds all fresh `lid`s simultaneously. */
// local
/** @param {readonly unknown[]} bs @param {readonly unknown[]} ectx @param {ReadonlyMap<string, bigint>} outerScope @param {readonly unknown[]} est @param {readonly (readonly unknown[])[]} steps @param {readonly [string, string][]} inits @returns {readonly unknown[]} */
function xalAsEmitLetInits(bs, ectx, outerScope, est, steps, inits) {
  if ((bs === null)) {
    return [reverse(inits), est, steps];
  } else {
    const b = head(bs);
    const nm = symbolToString(head(b));
    const r = xalAsEmitExpr(nth(2n, b), ectx, xalAsReplaceScope(est, outerScope), steps);
    const fv = xalAsFreshVar(xalAsVarBase(nm), al_at(r, 1n));
    const step = [sym("let-val"), head(fv), "Word", al_at(r, 0n)];
    return xalAsEmitLetInits(tail(bs), ectx, outerScope, tail(fv), cons(step, al_at(r, 2n)), cons(cons(nm, head(fv)), inits));
  }
}

/** Applies collected `(src-nm . lean-var)` pairs to `est` to create the body scope of parallel `let`. */
// local
/** @param {readonly [string, string][]} inits @param {readonly unknown[]} est @returns {readonly unknown[]} */
function xalAsApplyLetBinds(inits, est) {
  if ((inits === null)) {
    return est;
  } else {
    return xalAsApplyLetBinds(tail(inits), xalAsBindScalar(est, head(head(inits)), tail(head(inits))));
  }
}

/** Evaluates sequential `let*` bindings left-to-right, extending `est` after each binding. */
// local
/** @param {readonly unknown[]} bs @param {readonly unknown[]} ectx @param {readonly unknown[]} est @param {readonly (readonly unknown[])[]} steps @returns {[readonly unknown[], readonly (readonly unknown[])[]]} */
function xalAsEmitLetstarBinds(bs, ectx, est, steps) {
  if ((bs === null)) {
    return cons(est, steps);
  } else {
    const b = head(bs);
    const nm = symbolToString(head(b));
    const r = xalAsEmitExpr(nth(2n, b), ectx, est, steps);
    const fv = xalAsFreshVar(xalAsVarBase(nm), al_at(r, 1n));
    const e2 = xalAsBindScalar(tail(fv), nm, head(fv));
    const step = [sym("let-val"), head(fv), "Word", al_at(r, 0n)];
    return xalAsEmitLetstarBinds(tail(bs), ectx, e2, cons(step, al_at(r, 2n)));
  }
}

/** Emits a `let-mv` multi-value ISA binding step (`x64-cpuid`, `x64-rdrand`, `x64-rdseed`, `a64-rndr`, `a64-rndrrs`). */
// local
/** @param {readonly unknown[]} bs @param {readonly unknown[]} mve @param {readonly unknown[]} ectx @param {readonly unknown[]} est @param {readonly (readonly unknown[])[]} steps @returns {[readonly unknown[], readonly (readonly unknown[])[]]} */
function xalAsEmitLetMv(bs, mve, ectx, est, steps) {
  const op = head(mve);
  const ar = xalAsEmitExprList(tail(mve), ectx, est, steps, null);
  const avals = al_at(ar, 0n);
  const e1 = al_at(ar, 1n);
  const st1 = al_at(ar, 2n);
  const ioCur = ((al_at(e1, 4n)).get("io") ?? null);
  const opS = (al_eq(op, sym("x64-cpuid")) ? ("(IoOp.x64Cpuid " + nth(0n, avals) + " " + nth(1n, avals) + ")") : (al_eq(op, sym("x64-rdrand")) ? "IoOp.x64Rdrand" : (al_eq(op, sym("x64-rdseed")) ? "IoOp.x64Rdseed" : (al_eq(op, sym("a64-rndr")) ? "IoOp.a64Rndr" : "IoOp.a64Rndrrs"))));
  const helper = (al_eq(op, sym("x64-cpuid")) ? "sIsaQuad" : "sIsaPair");
  const br = xalAsAllocMvVars(bs, e1, null);
  const bvars = head(br);
  const e2 = tail(br);
  const nio = xalAsFreshVar("io", e2);
  const e3 = xalAsSetLive(tail(nio), "io", head(nio));
  const rhs = (helper + " oracle " + opS + " " + ioCur);
  const tupVar = xalAsFreshVar("mv", e3);
  const e4 = tail(tupVar);
  const sCall = [sym("let-tuple"), [head(tupVar), head(nio)], rhs];
  const sUnp = [sym("let-tuple"), bvars, head(tupVar)];
  return cons(e4, cons(sUnp, cons(sCall, st1)));
}

/** Allocates fresh Lean vars and binds `lid`s for `(let-mv ((nm i64) ...) ...)`. */
// local
/** @param {readonly unknown[]} bs @param {readonly unknown[]} est @param {readonly string[]} acc @returns {[readonly string[], readonly unknown[]]} */
function xalAsAllocMvVars(bs, est, acc) {
  if ((bs === null)) {
    return cons(reverse(acc), est);
  } else {
    const nm = symbolToString(head(head(bs)));
    const fv = xalAsFreshVar(xalAsVarBase(nm), est);
    const e1 = xalAsBindScalar(tail(fv), nm, head(fv));
    return xalAsAllocMvVars(tail(bs), e1, cons(head(fv), acc));
  }
}

/** Emits a list of `i64` argument expressions left-to-right, returning `(vec vals-list est' steps')`. */
// local
/** @param {readonly unknown[]} xs @param {readonly unknown[]} ectx @param {readonly unknown[]} est @param {readonly (readonly unknown[])[]} steps @param {readonly string[]} acc @returns {readonly unknown[]} */
function xalAsEmitExprList(xs, ectx, est, steps, acc) {
  if ((xs === null)) {
    return [reverse(acc), est, steps];
  } else {
    const r = xalAsEmitExpr(head(xs), ectx, est, steps);
    return xalAsEmitExprList(tail(xs), ectx, al_at(r, 1n), al_at(r, 2n), cons(al_at(r, 0n), acc));
  }
}

/** Emits a void ISA statement (`a64-msr!`, `x64-out*!`, `x64-wrmsr!`, cache maintenance, AArch64 barriers). */
// local
/** @param {readonly unknown[]} s @param {string} op @param {readonly unknown[]} ectx @param {readonly unknown[]} est @param {readonly (readonly unknown[])[]} steps @returns {[readonly unknown[], readonly (readonly unknown[])[]]} */
function xalAsEmitIsaStmt(s, op, ectx, est, steps) {
  const r = (al_eq(op, sym("a64-msr!")) ? (() => {
    const si = xalAsSysregInfo(symbolToString(nth(1n, s)));
    const sr = ((si === null) ? "" : head(si));
    const rv = xalAsEmitExpr(nth(2n, s), ectx, est, steps);
    return [("(IoOp.a64Msr \"" + sr + "\" " + al_at(rv, 0n) + ")"), al_at(rv, 1n), al_at(rv, 2n)];
  })() : ((al_eq(op, sym("x64-out8!")) ||
    al_eq(op, sym("x64-out16!")) ||
    al_eq(op, sym("x64-out32!")) ||
    al_eq(op, sym("x64-wrmsr!"))) ? (() => {
    const r1 = xalAsEmitExpr(nth(1n, s), ectx, est, steps);
    const r2 = xalAsEmitExpr(nth(2n, s), ectx, al_at(r1, 1n), al_at(r1, 2n));
    const ops = (al_eq(op, sym("x64-out8!")) ? ("(IoOp.x64Out 1 " + al_at(r1, 0n) + " " + al_at(r2, 0n) + ")") : (al_eq(op, sym("x64-out16!")) ? ("(IoOp.x64Out 2 " + al_at(r1, 0n) + " " + al_at(r2, 0n) + ")") : (al_eq(op, sym("x64-out32!")) ? ("(IoOp.x64Out 4 " + al_at(r1, 0n) + " " + al_at(r2, 0n) + ")") : ("(IoOp.x64Wrmsr " + al_at(r1, 0n) + " " + al_at(r2, 0n) + ")"))));
    return [ops, al_at(r2, 1n), al_at(r2, 2n)];
  })() : ((al_eq(op, sym("a64-dc-cvac")) ||
    al_eq(op, sym("a64-dc-civac")) ||
    al_eq(op, sym("a64-ic-ivau"))) ? (() => {
    const r1 = xalAsEmitExpr(nth(1n, s), ectx, est, steps);
    const ctor = (al_eq(op, sym("a64-dc-cvac")) ? "IoOp.a64DcCvac" : (al_eq(op, sym("a64-dc-civac")) ? "IoOp.a64DcCivac" : "IoOp.a64IcIvau"));
    return [("(" + ctor + " " + al_at(r1, 0n) + ")"), al_at(r1, 1n), al_at(r1, 2n)];
  })() : (() => {
    const ctor = (al_eq(op, sym("a64-dsb-sy")) ? "IoOp.a64DsbSy" : (al_eq(op, sym("a64-dsb-ish")) ? "IoOp.a64DsbIsh" : (al_eq(op, sym("a64-dsb-ishst")) ? "IoOp.a64DsbIshst" : "IoOp.a64Isb")));
    return [ctor, est, steps];
  })())));
  const e1 = al_at(r, 1n);
  const st1 = al_at(r, 2n);
  const ioCur = ((al_at(e1, 4n)).get("io") ?? null);
  const nio = xalAsFreshVar("io", e1);
  const e2 = xalAsSetLive(tail(nio), "io", head(nio));
  const step = [sym("let-val"), head(nio), "IoEnv σ", ("sIsaVoid oracle " + al_at(r, 0n) + " " + ioCur)];
  return cons(e2, cons(step, st1));
}

/** Emits a memory-write, MMIO-write, atomic, or fence statement, returning `(cons est' steps')`. */
// local
/** @param {readonly unknown[]} s @param {string} op @param {readonly unknown[]} ectx @param {readonly unknown[]} est @param {readonly (readonly unknown[])[]} steps @returns {[readonly unknown[], readonly (readonly unknown[])[]]} */
function xalAsEmitMemStmt(s, op, ectx, est, steps) {
  if ((al_eq(op, sym("put!")) ||
    al_eq(op, sym("put-u16!")) ||
    al_eq(op, sym("put-u32!")) ||
    al_eq(op, sym("put-u64!")))) {
    const w = (al_eq(op, sym("put!")) ? 1n : (al_eq(op, sym("put-u16!")) ? 2n : (al_eq(op, sym("put-u32!")) ? 4n : 8n)));
    const snm = symbolToString(nth(1n, s));
    const ri = xalAsEmitExpr(nth(2n, s), ectx, est, steps);
    const rv = xalAsEmitExpr(nth(3n, s), ectx, al_at(ri, 1n), al_at(ri, 2n));
    const e1 = al_at(rv, 1n);
    const svar = xalAsSliceCurVar(snm, ectx, e1);
    const ms = xalAsPackMs(al_at(ectx, 5n), al_at(e1, 4n));
    const ns = xalAsFreshVar(xalAsVarBase(snm), e1);
    const e2 = xalAsSetLive(tail(ns), snm, head(ns));
    const step = [
      sym("opt-val"),
      head(ns),
      ("Slice.store " + al_str(w) + " " + svar + " " + al_at(ri, 0n) + " " + al_at(rv, 0n)),
      ms
    ];
    return cons(e2, cons(step, al_at(rv, 2n)));
  } else if (al_eq(op, sym("field-put!"))) {
    const srec = ((al_at(ectx, 1n)).get(symbolToString(nth(1n, s))) ?? null);
    const frec = ((al_at(srec, 5n)).get(symbolToString(nth(2n, s))) ?? null);
    const snm = symbolToString(nth(3n, s));
    const ri = xalAsEmitExpr(nth(4n, s), ectx, est, steps);
    const rv = xalAsEmitExpr(nth(5n, s), ectx, al_at(ri, 1n), al_at(ri, 2n));
    const e1 = al_at(rv, 1n);
    const svar = xalAsSliceCurVar(snm, ectx, e1);
    const ms = xalAsPackMs(al_at(ectx, 5n), al_at(e1, 4n));
    const ns = xalAsFreshVar(xalAsVarBase(snm), e1);
    const e2 = xalAsSetLive(tail(ns), snm, head(ns));
    const expr = ("Slice.fieldStore " + al_str(al_at(frec, 1n)) + " " + al_str(al_at(frec, 2n)) + " " + svar + " " + al_at(ri, 0n) + " " + al_at(rv, 0n));
    const step = [sym("opt-val"), head(ns), expr, ms];
    return cons(e2, cons(step, al_at(rv, 2n)));
  } else if ((al_eq(op, sym("mmio-put-u8!")) ||
    al_eq(op, sym("mmio-put-u16!")) ||
    al_eq(op, sym("mmio-put-u32!")) ||
    al_eq(op, sym("mmio-put-u64!")))) {
    const w = (al_eq(op, sym("mmio-put-u8!")) ? 1n : (al_eq(op, sym("mmio-put-u16!")) ? 2n : (al_eq(op, sym("mmio-put-u32!")) ? 4n : 8n)));
    const snm = symbolToString(nth(1n, s));
    const ri = xalAsEmitExpr(nth(2n, s), ectx, est, steps);
    const rv = xalAsEmitExpr(nth(3n, s), ectx, al_at(ri, 1n), al_at(ri, 2n));
    const e1 = al_at(rv, 1n);
    const svar = xalAsSliceCurVar(snm, ectx, e1);
    const ms = xalAsPackMs(al_at(ectx, 5n), al_at(e1, 4n));
    if (al_equal(al_at(ectx, 3n), "trace")) {
      const ioCur = ((al_at(e1, 4n)).get("io") ?? null);
      const nio = xalAsFreshVar("io", e1);
      const e2 = xalAsSetLive(tail(nio), "io", head(nio));
      const expr = ("Slice.mmioStore " + al_str(w) + " oracle " + svar + " " + al_at(ri, 0n) + " " + al_at(rv, 0n) + " " + ioCur);
      const step = [sym("opt-val"), head(nio), expr, ms];
      return cons(e2, cons(step, al_at(rv, 2n)));
    } else {
      const ns = xalAsFreshVar(xalAsVarBase(snm), e1);
      const e2 = xalAsSetLive(tail(ns), snm, head(ns));
      const expr = ("Slice.mmioStoreRam " + al_str(w) + " " + svar + " " + al_at(ri, 0n) + " " + al_at(rv, 0n));
      const step = [sym("opt-val"), head(ns), expr, ms];
      return cons(e2, cons(step, al_at(rv, 2n)));
    }
  } else if (al_eq(op, sym("atomic-store-rel-u64!"))) {
    const snm = symbolToString(nth(1n, s));
    const ri = xalAsEmitExpr(nth(2n, s), ectx, est, steps);
    const rv = xalAsEmitExpr(nth(3n, s), ectx, al_at(ri, 1n), al_at(ri, 2n));
    const e1 = al_at(rv, 1n);
    const svar = xalAsSliceCurVar(snm, ectx, e1);
    const ms = xalAsPackMs(al_at(ectx, 5n), al_at(e1, 4n));
    const ns = xalAsFreshVar(xalAsVarBase(snm), e1);
    const e2 = xalAsSetLive(tail(ns), snm, head(ns));
    const step = [
      sym("opt-val"),
      head(ns),
      ("Slice.atomicStoreRel " + svar + " " + al_at(ri, 0n) + " " + al_at(rv, 0n)),
      ms
    ];
    return cons(e2, cons(step, al_at(rv, 2n)));
  } else if ((al_eq(op, sym("atomic-xadd-u64!")) || al_eq(op, sym("atomic-cas-u64!")))) {
    const r = xalAsEmitExpr(s, ectx, est, steps);
    return cons(al_at(r, 1n), al_at(r, 2n));
  } else if ((al_eq(op, sym("fence-acq")) || al_eq(op, sym("fence-rel")) || al_eq(op, sym("fence-seq")))) {
    if (al_truthy(xalAsIoActiveP(op, al_at(ectx, 3n), al_at(ectx, 4n)))) {
      const kind = (al_eq(op, sym("fence-acq")) ? "FenceKind.acq" : (al_eq(op, sym("fence-rel")) ? "FenceKind.rel" : "FenceKind.seq"));
      const ioCur = ((al_at(est, 4n)).get("io") ?? null);
      const nio = xalAsFreshVar("io", est);
      const e2 = xalAsSetLive(tail(nio), "io", head(nio));
      const step = [sym("let-val"), head(nio), "IoEnv σ", ("sFence oracle " + kind + " " + ioCur)];
      return cons(e2, cons(step, steps));
    } else {
      return cons(est, steps);
    }
  } else {
    return xalAsEmitIsaStmt(s, op, ectx, est, steps);
  }
}

/** Formats a single Lean parameter binding `(nm : Ty)`, prefixing `_` when unused in `body`. */
// local
/** @param {string} nm @param {string} ty @param {string} body @returns {string} */
function xalAsFmtParam(nm, ty, body) {
  const pnm = (al_truthy(xalAsIdentUsedP(nm, body)) ? nm : ("_" + nm));
  return ("(" + pnm + " : " + ty + ")");
}

/** Builds the parameter declarations and caller argument list for a `while` loop helper. */
// local
/** @param {readonly [string, unknown][]} refs @param {readonly unknown[]} ectx @param {readonly unknown[]} callerEst @param {ReadonlyMap<bigint, string>} loopVals @param {ReadonlyMap<string, string>} loopRo @param {readonly unknown[]} est @param {readonly [string, string][]} pDecls @param {readonly string[]} cArgs @returns {readonly unknown[]} */
function xalAsSetupLoopOuter(refs, ectx, callerEst, loopVals, loopRo, est, pDecls, cArgs) {
  if ((refs === null)) {
    return [reverse(pDecls), reverse(cArgs), loopVals, loopRo, est];
  } else {
    const rf = head(refs);
    const k = head(rf);
    const id = tail(rf);
    if (al_eq(k, sym("scalar"))) {
      const fv = xalAsFreshVar("lp", est);
      const cval = ((al_at(callerEst, 3n)).get(id) ?? null);
      return xalAsSetupLoopOuter(tail(refs), ectx, callerEst, mapPut(loopVals, id, head(fv)), loopRo, tail(fv), cons(cons(head(fv), "Word"), pDecls), cons(cval, cArgs));
    } else {
      const fv = xalAsFreshVar(xalAsVarBase(id), est);
      const cval = ((al_at(ectx, 8n)).get(id) ?? null);
      return xalAsSetupLoopOuter(tail(refs), ectx, callerEst, loopVals, mapPut(loopRo, id, head(fv)), tail(fv), cons(cons(head(fv), "Slice"), pDecls), cons(cval, cArgs));
    }
  }
}

/** Builds mutable scalar parameter declarations for a `while` loop helper. */
// local
/** @param {readonly bigint[]} mlids @param {readonly unknown[]} callerEst @param {ReadonlyMap<bigint, string>} loopVals @param {readonly unknown[]} est @param {readonly [string, string][]} pDecls @param {readonly string[]} cArgs @returns {readonly unknown[]} */
function xalAsSetupLoopMut(mlids, callerEst, loopVals, est, pDecls, cArgs) {
  if ((mlids === null)) {
    return [reverse(pDecls), reverse(cArgs), loopVals, est];
  } else {
    const lid = head(mlids);
    const fv = xalAsFreshVar("lm", est);
    const cval = ((al_at(callerEst, 3n)).get(lid) ?? null);
    return xalAsSetupLoopMut(tail(mlids), callerEst, mapPut(loopVals, lid, head(fv)), tail(fv), cons(cons(head(fv), "Word"), pDecls), cons(cval, cArgs));
  }
}

/** Builds MutState slot parameter declarations for a `while` loop helper. */
// local
/** @param {readonly [string, string][]} mslots @param {readonly unknown[]} callerEst @param {ReadonlyMap<string, string>} loopLive @param {readonly unknown[]} est @param {readonly [string, string][]} pDecls @param {readonly string[]} cArgs @returns {readonly unknown[]} */
function xalAsSetupLoopMs(mslots, callerEst, loopLive, est, pDecls, cArgs) {
  if ((mslots === null)) {
    return [reverse(pDecls), reverse(cArgs), loopLive, est];
  } else {
    const sl = head(mslots);
    const k = head(sl);
    const isIo = al_eq(tail(sl), sym("io"));
    const fv = xalAsFreshVar((al_truthy(isIo) ? "io" : xalAsVarBase(k)), est);
    const cval = ((al_at(callerEst, 4n)).get(k) ?? null);
    return xalAsSetupLoopMs(tail(mslots), callerEst, mapPut(loopLive, k, head(fv)), tail(fv), cons(cons(head(fv), (al_truthy(isIo) ? "IoEnv σ" : "Slice")), pDecls), cons(cval, cArgs));
  }
}

/** Formats `(name . type)` parameter list into Lean signature arguments, blanking unused ones. */
// local
/** @param {readonly [string, string][]} ps @param {string} body @param {readonly string[]} acc @returns {readonly string[]} */
function xalAsFmtParamList(ps, body, acc) {
  if ((ps === null)) {
    return reverse(acc);
  } else {
    return xalAsFmtParamList(tail(ps), body, cons(xalAsFmtParam(head(head(ps)), tail(head(ps)), body), acc));
  }
}

/** Extracts just the Lean parameter name strings from a `(name . type)` list. */
// local
/** @param {readonly [string, string][]} ps @param {readonly string[]} acc @returns {readonly string[]} */
function xalAsParamNames(ps, acc) {
  if ((ps === null)) {
    return reverse(acc);
  } else {
    return xalAsParamNames(tail(ps), cons(head(head(ps)), acc));
  }
}

/** Emits a `(while cond body...)` loop as an exported `<fn>_loop_<k> (fuel : Nat)` helper plus caller match. */
// local
/** @param {readonly unknown[]} s @param {readonly unknown[]} rest @param {readonly unknown[]} ectx @param {readonly unknown[]} est @param {readonly unknown[]} mode @returns {[string, readonly unknown[]]} */
function xalAsEmitWhile(s, rest, ectx, est, mode) {
  const condE = nth(1n, s);
  const body = tail(tail(s));
  const mlids = xalAsAssignedLids(body, al_at(est, 2n));
  const syms = xalAsCollectSyms(cons(condE, body), new Map());
  const orefs = xalAsLoopOuterRefs(al_at(est, 2n), al_at(ectx, 8n), xalAsLidSet(mlids, new Map()), syms);
  const loopIo = (al_truthy(al_at(ectx, 6n)) ? xalAsUsesOracleP(cons(condE, body), ectx) : null);
  const k = al_at(est, 6n);
  const lfn = (al_at(ectx, 0n) + "_loop_" + al_str(k));
  const e0 = [
    al_at(est, 0n),
    al_at(est, 1n),
    al_at(est, 2n),
    al_at(est, 3n),
    al_at(est, 4n),
    al_at(est, 5n),
    al_wrap((k + 1n))
  ];
  const fvr = xalAsFreshVar("f", e0);
  const fvar = head(fvr);
  const outr = xalAsSetupLoopOuter(orefs, ectx, est, new Map(), new Map(), tail(fvr), null, null);
  const mutr = xalAsSetupLoopMut(mlids, est, al_at(outr, 2n), al_at(outr, 4n), null, null);
  const msr = xalAsSetupLoopMs(al_at(ectx, 5n), est, new Map(), al_at(mutr, 3n), null, null);
  const lEctx = [
    al_at(ectx, 0n),
    al_at(ectx, 1n),
    al_at(ectx, 2n),
    al_at(ectx, 3n),
    al_at(ectx, 4n),
    al_at(ectx, 5n),
    al_at(ectx, 6n),
    al_at(ectx, 7n),
    al_at(outr, 3n),
    al_at(ectx, 9n)
  ];
  const lEst0 = [
    al_at(al_at(msr, 3n), 0n),
    al_at(al_at(msr, 3n), 1n),
    al_at(est, 2n),
    al_at(mutr, 2n),
    al_at(msr, 2n),
    al_at(al_at(msr, 3n), 5n),
    al_at(al_at(msr, 3n), 6n)
  ];
  const lMode = [
    sym("loop"),
    (al_at(ectx, 9n) + "." + lfn),
    fvar,
    loopIo,
    xalAsParamNames(al_at(outr, 0n), null),
    mlids
  ];
  const rc = xalAsEmitExpr(condE, lEctx, lEst0, null);
  const estC = al_at(rc, 1n);
  const rb = xalAsEmitStmts(body, lEctx, estC, lMode);
  const estB = tail(rb);
  const exitLs = xalAsTupleVal(xalAsLidVars(mlids, al_at(estC, 3n), null));
  const exitMs = xalAsPackMs(al_at(ectx, 5n), al_at(estC, 4n));
  const stepBody = xalAsWrapSteps(
    al_at(rc, 2n),
    ("if !(" + al_at(rc, 0n) + ") then\n" + "  SRes.ok (Flow.next " + exitLs + ") " + exitMs + "\n" + "else\n" + xalAsIndent(head(rb), "  "))
  );
  const fPat = (al_truthy(xalAsIdentUsedP(fvar, stepBody)) ? fvar : "_");
  const zeroMs = xalAsPackMs(al_at(ectx, 5n), al_at(lEst0, 4n));
  const lBody = ("match fuel with\n" + "| 0 => SRes.outOfFuel " + zeroMs + "\n" + "| " + fPat + " + 1 =>\n" + xalAsIndent(stepBody, "  "));
  const allPdecls = xalAppendFast(al_at(outr, 0n), xalAppendFast(al_at(mutr, 0n), al_at(msr, 0n)));
  const sigParts = xalAppendFast(
    xalAppendFast(
      (al_truthy(al_at(ectx, 6n)) ? ["{σ : Type}"] : null),
      cons("(fuel : Nat)", (al_truthy(loopIo) ? ["(oracle : σ → IoOp → IoReply × σ)"] : null))
    ),
    xalAsFmtParamList(allPdecls, lBody, null)
  );
  const lTy = xalAsTupleType(xalAsWordTypes(mlids, null));
  const ldef = ("def " + lfn + " " + xalJoin(sigParts, " ") + " : SRes (Flow Word (" + lTy + ")) (" + al_at(ectx, 7n) + ") :=\n" + xalAsIndent(lBody, "  "));
  const estAfterDef = [
    al_at(estB, 0n),
    al_at(estB, 1n),
    al_at(est, 2n),
    al_at(est, 3n),
    al_at(est, 4n),
    cons(ldef, al_at(estB, 5n)),
    al_at(estB, 6n)
  ];
  const callArgs = xalAppendFast(
    cons("defaultFuel", (al_truthy(loopIo) ? ["oracle"] : null)),
    xalAppendFast(al_at(outr, 1n), xalAppendFast(al_at(mutr, 1n), al_at(msr, 1n)))
  );
  const callS = (al_at(ectx, 9n) + "." + lfn + " " + xalJoin(callArgs, " "));
  const fl = xalAsFreshLids(mlids, al_at(estAfterDef, 3n), estAfterDef, null);
  const fm = xalAsFreshSlots(al_at(ectx, 5n), al_at(al_at(fl, 2n), 4n), al_at(fl, 2n), null);
  const eNext = [
    al_at(al_at(fm, 2n), 0n),
    al_at(al_at(fm, 2n), 1n),
    al_at(est, 2n),
    al_at(fl, 1n),
    al_at(fm, 1n),
    al_at(al_at(fm, 2n), 5n),
    al_at(al_at(fm, 2n), 6n)
  ];
  const rr = xalAsEmitStmts(rest, ectx, eNext, mode);
  const retArm = xalAsEmitRetVal("rv_w", "ms_w", mode);
  const matchS = ("match " + callS + " with\n" + "| SRes.trap ms_t => SRes.trap ms_t\n" + "| SRes.outOfFuel ms_o => SRes.outOfFuel ms_o\n" + "| SRes.ok (Flow.ret rv_w) ms_w => " + retArm + "\n" + "| SRes.ok (Flow.next " + xalAsTuplePat(al_at(fl, 0n), head(rr)) + ") " + xalAsTuplePat(al_at(fm, 0n), head(rr)) + " =>\n" + xalAsIndent(head(rr), "  "));
  return cons(matchS, tail(rr));
}

/** Emits an `(if cond then [else])` statement followed by `rest`, avoiding Flow joins on single-fallthrough guards. */
// local
/** @param {readonly unknown[]} s @param {readonly unknown[]} rest @param {readonly unknown[]} ectx @param {readonly unknown[]} est @param {readonly unknown[]} mode @returns {[string, readonly unknown[]]} */
function xalAsEmitIfStmt(s, rest, ectx, est, mode) {
  const hasElse = al_bool((xalProperListLen(s) === 4n));
  const rc = xalAsEmitExpr(nth(1n, s), ectx, est, null);
  const cv = al_at(rc, 0n);
  const e1 = al_at(rc, 1n);
  const stc = al_at(rc, 2n);
  const tArm = nth(2n, s);
  const eArm = (al_truthy(hasElse) ? nth(3n, s) : null);
  const tExits = xalAsStmtExitsP(tArm);
  const eExits = (al_truthy(hasElse) ? xalAsStmtExitsP(eArm) : null);
  if (((rest === null) || (al_truthy(tExits) && al_truthy(eExits)))) {
    const rt = xalAsEmitStmts([tArm], ectx, e1, mode);
    const et = tail(rt);
    const e1b = [
      al_at(et, 0n),
      al_at(et, 1n),
      al_at(e1, 2n),
      al_at(e1, 3n),
      al_at(e1, 4n),
      al_at(et, 5n),
      al_at(et, 6n)
    ];
    const re = xalAsEmitStmts((al_truthy(hasElse) ? [eArm] : null), ectx, e1b, mode);
    return cons(
      xalAsWrapSteps(
        stc,
        ("if " + cv + " then\n" + xalAsIndent(head(rt), "  ") + "\nelse\n" + xalAsIndent(head(re), "  "))
      ),
      tail(re)
    );
  } else if (al_truthy(tExits)) {
    const rt = xalAsEmitStmts([tArm], ectx, e1, mode);
    const et = tail(rt);
    const e1b = [
      al_at(et, 0n),
      al_at(et, 1n),
      al_at(e1, 2n),
      al_at(e1, 3n),
      al_at(e1, 4n),
      al_at(et, 5n),
      al_at(et, 6n)
    ];
    const re = xalAsEmitStmts((al_truthy(hasElse) ? cons(eArm, rest) : rest), ectx, e1b, mode);
    return cons(
      xalAsWrapSteps(
        stc,
        ("if " + cv + " then\n" + xalAsIndent(head(rt), "  ") + "\nelse\n" + xalAsIndent(head(re), "  "))
      ),
      tail(re)
    );
  } else if (al_truthy(eExits)) {
    const rt = xalAsEmitStmts(cons(tArm, rest), ectx, e1, mode);
    const et = tail(rt);
    const e1b = [
      al_at(et, 0n),
      al_at(et, 1n),
      al_at(e1, 2n),
      al_at(e1, 3n),
      al_at(e1, 4n),
      al_at(et, 5n),
      al_at(et, 6n)
    ];
    const re = xalAsEmitStmts([eArm], ectx, e1b, mode);
    return cons(
      xalAsWrapSteps(
        stc,
        ("if " + cv + " then\n" + xalAsIndent(head(rt), "  ") + "\nelse\n" + xalAsIndent(head(re), "  "))
      ),
      tail(re)
    );
  } else {
    return xalAsEmitIfJoin(cv, stc, tArm, eArm, hasElse, rest, ectx, e1, mode);
  }
}

/** Emits a two-way falling-through `if` statement joined cleanly via `SRes (Flow ... JoinState) MutState`. */
// local
/** @param {string} cv @param {readonly (readonly unknown[])[]} stc @param {unknown} tArm @param {unknown} eArm @param {boolean} hasElse @param {readonly unknown[]} rest @param {readonly unknown[]} ectx @param {readonly unknown[]} e1 @param {readonly unknown[]} mode @returns {[string, readonly unknown[]]} */
function xalAsEmitIfJoin(cv, stc, tArm, eArm, hasElse, rest, ectx, e1, mode) {
  const both = (al_truthy(hasElse) ? [tArm, eArm] : [tArm]);
  const jlids = xalAsAssignedLids(both, al_at(e1, 2n));
  const inLoop = (al_eq(al_at(mode, 0n), sym("loop")) || al_eq(al_at(mode, 0n), sym("join-brk")));
  const hasBrk = (al_truthy(inLoop) ? xalAsHasBreakP(both) : null);
  const loopMlids = (al_eq(al_at(mode, 0n), sym("loop")) ? al_at(mode, 5n) : (al_eq(al_at(mode, 0n), sym("join-brk")) ? al_at(mode, 2n) : null));
  const jmode = (al_truthy(hasBrk) ? [sym("join-brk"), jlids, loopMlids] : [sym("join"), jlids]);
  const rt = xalAsEmitStmts([tArm], ectx, e1, jmode);
  const et = tail(rt);
  const e1b = [
    al_at(et, 0n),
    al_at(et, 1n),
    al_at(e1, 2n),
    al_at(e1, 3n),
    al_at(e1, 4n),
    al_at(et, 5n),
    al_at(et, 6n)
  ];
  const re = xalAsEmitStmts((al_truthy(hasElse) ? [eArm] : null), ectx, e1b, jmode);
  const ee = tail(re);
  const eJoin = [
    al_at(ee, 0n),
    al_at(ee, 1n),
    al_at(e1, 2n),
    al_at(e1, 3n),
    al_at(e1, 4n),
    al_at(ee, 5n),
    al_at(ee, 6n)
  ];
  const fl = xalAsFreshLids(jlids, al_at(eJoin, 3n), eJoin, null);
  const fm = xalAsFreshSlots(al_at(ectx, 5n), al_at(al_at(fl, 2n), 4n), al_at(fl, 2n), null);
  const eNext = [
    al_at(al_at(fm, 2n), 0n),
    al_at(al_at(fm, 2n), 1n),
    al_at(e1, 2n),
    al_at(fl, 1n),
    al_at(fm, 1n),
    al_at(al_at(fm, 2n), 5n),
    al_at(al_at(fm, 2n), 6n)
  ];
  const rr = xalAsEmitStmts(rest, ectx, eNext, mode);
  const ifExpr = ("(if " + cv + " then\n" + xalAsIndent(head(rt), "  ") + "\nelse\n" + xalAsIndent(head(re), "  ") + ")");
  const arms = (
    al_truthy(hasBrk)
      ? ("| SRes.ok (Flow.ret (Flow.ret rv_j)) ms_j => " + xalAsEmitRetVal("rv_j", "ms_j", mode) + "\n" + "| SRes.ok (Flow.ret (Flow.next ls_j)) ms_j => " + xalAsEmitBreakVal("ls_j", "ms_j", mode) + "\n")
      : ("| SRes.ok (Flow.ret rv_j) ms_j => " + xalAsEmitRetVal("rv_j", "ms_j", mode) + "\n")
  );
  const matchS = ("match " + ifExpr + " with\n" + "| SRes.trap ms_t => SRes.trap ms_t\n" + "| SRes.outOfFuel ms_o => SRes.outOfFuel ms_o\n" + arms + "| SRes.ok (Flow.next " + xalAsTuplePat(al_at(fl, 0n), head(rr)) + ") " + xalAsTuplePat(al_at(fm, 0n), head(rr)) + " =>\n" + xalAsIndent(head(rr), "  "));
  return cons(xalAsWrapSteps(stc, matchS), tail(rr));
}

/** Emits a Typed Alien-S statement sequence in `mode`, returning `(cons lean-expr-str est')`. */
/** @param {readonly unknown[]} stmts @param {readonly unknown[]} ectx @param {readonly unknown[]} est @param {readonly unknown[]} mode @returns {[string, readonly unknown[]]} */
function xalAsEmitStmts(stmts, ectx, est, mode) {
  if ((stmts === null)) {
    return xalAsEmitFallthrough(ectx, est, mode);
  } else {
    const s = head(stmts);
    const rest = tail(stmts);
    const op = head(s);
    if (al_eq(op, sym("xa-as-restore-scope"))) {
      return xalAsEmitStmts(rest, ectx, xalAsReplaceScope(est, nth(1n, s)), mode);
    } else if (al_eq(op, sym("return"))) {
      const r = xalAsEmitExpr(nth(1n, s), ectx, est, null);
      const e1 = al_at(r, 1n);
      const ms = xalAsPackMs(al_at(ectx, 5n), al_at(e1, 4n));
      return cons(xalAsWrapSteps(al_at(r, 2n), xalAsEmitRetVal(al_at(r, 0n), ms, mode)), e1);
    } else if (al_eq(op, sym("break"))) {
      const mlids = (al_eq(al_at(mode, 0n), sym("loop")) ? al_at(mode, 5n) : al_at(mode, 2n));
      const ls = xalAsTupleVal(xalAsLidVars(mlids, al_at(est, 3n), null));
      const ms = xalAsPackMs(al_at(ectx, 5n), al_at(est, 4n));
      return cons(xalAsEmitBreakVal(ls, ms, mode), est);
    } else if (al_eq(op, sym("set!"))) {
      const nm = symbolToString(nth(1n, s));
      const lid = ((al_at(est, 2n)).get(nm) ?? null);
      const r = xalAsEmitExpr(nth(2n, s), ectx, est, null);
      const fv = xalAsFreshVar(xalAsVarBase(nm), al_at(r, 1n));
      const e2 = xalAsSetVal(tail(fv), lid, head(fv));
      const rr = xalAsEmitStmts(rest, ectx, e2, mode);
      const step = [sym("let-val"), head(fv), "Word", al_at(r, 0n)];
      return cons(xalAsWrapSteps(cons(step, al_at(r, 2n)), head(rr)), tail(rr));
    } else if (al_eq(op, sym("progn"))) {
      return xalAsEmitStmts(xalAppendFast(tail(s), rest), ectx, est, mode);
    } else if (al_eq(op, sym("let"))) {
      const saved = al_at(est, 2n);
      const ir = xalAsEmitLetInits(nth(1n, s), ectx, saved, est, null, null);
      const e1 = xalAsApplyLetBinds(al_at(ir, 0n), al_at(ir, 1n));
      const rr = xalAsEmitStmts(xalAppendFast(tail(tail(s)), cons([sym("xa-as-restore-scope"), saved], rest)), ectx, e1, mode);
      return cons(xalAsWrapSteps(al_at(ir, 2n), head(rr)), tail(rr));
    } else if (al_eq(op, sym("let*"))) {
      const saved = al_at(est, 2n);
      const br = xalAsEmitLetstarBinds(nth(1n, s), ectx, est, null);
      const rr = xalAsEmitStmts(xalAppendFast(tail(tail(s)), cons([sym("xa-as-restore-scope"), saved], rest)), ectx, head(br), mode);
      return cons(xalAsWrapSteps(tail(br), head(rr)), tail(rr));
    } else if (al_eq(op, sym("let-mv"))) {
      const saved = al_at(est, 2n);
      const br = xalAsEmitLetMv(nth(1n, s), nth(2n, s), ectx, est, null);
      const rr = xalAsEmitStmts(xalAppendFast(tail(tail(tail(s))), cons([sym("xa-as-restore-scope"), saved], rest)), ectx, head(br), mode);
      return cons(xalAsWrapSteps(tail(br), head(rr)), tail(rr));
    } else if (al_eq(op, sym("if"))) {
      return xalAsEmitIfStmt(s, rest, ectx, est, mode);
    } else if (al_eq(op, sym("while"))) {
      return xalAsEmitWhile(s, rest, ectx, est, mode);
    } else {
      const mr = xalAsEmitMemStmt(s, op, ectx, est, null);
      const rr = xalAsEmitStmts(rest, ectx, head(mr), mode);
      return cons(xalAsWrapSteps(tail(mr), head(rr)), tail(rr));
    }
  }
}

/** Seeds initial emitter state `(scope vals live ro-slices param-decls)` from a leaf's parameter list. */
// local
/** @param {readonly (readonly unknown[])[]} params @param {ReadonlyMap<string, boolean>} msSet @param {readonly unknown[]} est @param {ReadonlyMap<string, string>} ro @param {readonly [string, string][]} pdecls @returns {readonly unknown[]} */
function xalAsSeedLeafParams(params, msSet, est, ro, pdecls) {
  if ((params === null)) {
    return [est, ro, reverse(pdecls)];
  } else {
    const p = head(params);
    const nm = al_at(p, 0n);
    const k = al_at(p, 1n);
    const lnm = xalAsVarBase(nm);
    if (al_eq(k, sym("i64"))) {
      return xalAsSeedLeafParams(tail(params), msSet, xalAsBindScalar(est, nm, lnm), ro, cons(cons(lnm, "Word"), pdecls));
    } else if (msSet.has(nm)) {
      return xalAsSeedLeafParams(tail(params), msSet, xalAsSetLive(est, nm, lnm), ro, cons(cons(lnm, "Slice"), pdecls));
    } else {
      return xalAsSeedLeafParams(tail(params), msSet, est, mapPut(ro, nm, lnm), cons(cons(lnm, "Slice"), pdecls));
    }
  }
}

/** Builds a membership map `slot-key -> t` from `mslots`. */
// local
/** @param {readonly [string, string][]} mslots @param {ReadonlyMap<string, boolean>} acc @returns {ReadonlyMap<string, boolean>} */
function xalAsMslotSet(mslots, acc) {
  if ((mslots === null)) {
    return acc;
  } else {
    return xalAsMslotSet(tail(mslots), mapPut(acc, head(head(mslots)), true));
  }
}

/** Emits all `<fn>_loop_<k>` helpers and the top-level Lean `def` for one analyzed leaf record. */
// local
/** @param {readonly unknown[]} lrec @param {ReadonlyMap<string, readonly unknown[]>} smap @param {ReadonlyMap<string, readonly unknown[]>} lmap @param {string} mmioModel @param {(string | null)} isaOracle @param {string} modName @returns {string} */
function xalAsEmitLeaf(lrec, smap, lmap, mmioModel, isaOracle, modName) {
  const nm = al_at(lrec, 0n);
  const params = al_at(lrec, 1n);
  const isrP = al_at(lrec, 2n);
  const body = al_at(lrec, 3n);
  const usesIo = al_at(lrec, 4n);
  const mslots = al_at(lrec, 6n);
  const fnId = xalAsFnIdent(nm);
  const msTy = xalAsTupleType(xalAsMslotsTypes(mslots, null));
  const est0 = [
    0n,
    0n,
    new Map(),
    new Map(),
    (al_truthy(usesIo) ? mapPut(new Map(), "io", "io") : new Map()),
    null,
    0n
  ];
  const seed = xalAsSeedLeafParams(params, xalAsMslotSet(mslots, new Map()), est0, new Map(), null);
  const ectx = [fnId, smap, lmap, mmioModel, isaOracle, mslots, usesIo, msTy, al_at(seed, 1n), modName];
  const rr = xalAsEmitStmts(body, ectx, al_at(seed, 0n), [sym("fn")]);
  const bodyS = head(rr);
  const loops = reverse(al_at(tail(rr), 5n));
  const pBase = xalAsFmtParamList(al_at(seed, 2n), bodyS, null);
  const pIo = (
    al_truthy(usesIo)
      ? [
        xalAsFmtParam("oracle", "σ → IoOp → IoReply × σ", bodyS),
        xalAsFmtParam("io", "IoEnv σ", bodyS)
      ]
      : null
  );
  const pAll = xalAppendFast((al_truthy(usesIo) ? ["{σ : Type}"] : null), xalAppendFast(pBase, pIo));
  const sigArgs = ((pAll === null) ? "" : (" " + xalJoin(pAll, " ")));
  const isrHdr = (al_truthy(isrP) ? "-- (attrs isr)\n" : "");
  const fdef = (isrHdr + "def " + fnId + sigArgs + " : SRes Word (" + msTy + ") :=\n" + xalAsIndent(bodyS, "  "));
  const blocks = xalAppendFast(loops, [fdef]);
  return xalJoin(blocks, "\n\n");
}

/** Emits `sizeof` and per-field `off_<field>` Lean `Word` constants for one `struct-layout`. */
// local
/** @param {readonly unknown[]} srec @returns {string} */
function xalAsEmitStructConsts(srec) {
  const snm = xalAsFnIdent(al_at(srec, 0n));
  const sz = al_at(srec, 1n);
  const flist = al_at(srec, 4n);
  const hdr = ("def " + snm + "_sizeof : Word := " + xalAsEmitLit(sz));
  const fdefs = xalAsEmitFieldConsts(snm, flist, null);
  return xalJoin(cons(hdr, fdefs), "\n");
}

/** Emits `def <Struct>_off_<field> : Word := ...` lines for all fields of a struct. */
// local
/** @param {string} snm @param {readonly (readonly unknown[])[]} flist @param {readonly string[]} acc @returns {readonly string[]} */
function xalAsEmitFieldConsts(snm, flist, acc) {
  if ((flist === null)) {
    return reverse(acc);
  } else {
    const f = head(flist);
    const fid = xalAsFnIdent(al_at(f, 0n));
    return xalAsEmitFieldConsts(snm, tail(flist), cons(("def " + snm + "_off_" + fid + " : Word := " + xalAsEmitLit(al_at(f, 1n))), acc));
  }
}

/** Emits Lean code for all structs in `slist`. */
// local
/** @param {readonly (readonly unknown[])[]} slist @param {readonly string[]} acc @returns {readonly string[]} */
function xalAsEmitStructs(slist, acc) {
  if ((slist === null)) {
    return reverse(acc);
  } else {
    return xalAsEmitStructs(tail(slist), cons(xalAsEmitStructConsts(head(slist)), acc));
  }
}

/** Emits Lean code for all leaves in topological order. */
// local
/** @param {readonly (readonly unknown[])[]} leaves @param {ReadonlyMap<string, readonly unknown[]>} smap @param {ReadonlyMap<string, readonly unknown[]>} lmap @param {string} mmioModel @param {(string | null)} isaOracle @param {string} modName @param {readonly string[]} acc @returns {readonly string[]} */
function xalAsEmitLeaves(leaves, smap, lmap, mmioModel, isaOracle, modName, acc) {
  if ((leaves === null)) {
    return reverse(acc);
  } else {
    return xalAsEmitLeaves(tail(leaves), smap, lmap, mmioModel, isaOracle, modName, cons(xalAsEmitLeaf(head(leaves), smap, lmap, mmioModel, isaOracle, modName), acc));
  }
}

/** Counts ISR and privileged leaves in an analyzed leaf list for `--stats`. */
// local
/** @param {readonly (readonly unknown[])[]} leaves @param {bigint} isr @param {bigint} priv @returns {[bigint, bigint]} */
function xalAsCountLeafFlags(leaves, isr, priv) {
  if ((leaves === null)) {
    return cons(isr, priv);
  } else {
    const l = head(leaves);
    return xalAsCountLeafFlags(tail(leaves), (al_truthy(al_at(l, 2n)) ? al_wrap((isr + 1n)) : isr), (al_truthy(al_at(l, 7n)) ? al_wrap((priv + 1n)) : priv));
  }
}

/** Translates an analyzed Typed Alien-S module into complete Lean 4 source and returns `(vec lean-str stats-vec)`. */
/** @param {readonly unknown[]} amod @param {ReadonlyMap<string, unknown>} cfg @returns {readonly unknown[]} */
function xalAsEmitModule(amod, cfg) {
  const slist = al_at(amod, 0n);
  const smap = al_at(amod, 1n);
  const leaves = al_at(amod, 2n);
  const lmap = al_at(amod, 3n);
  const usesUnchk = al_at(amod, 4n);
  const modName = al_map_get_or(cfg, "module", "AlienSExtracted");
  const importPre = al_map_get_or(cfg, "import-prelude", null);
  const preMod = al_map_get_or(cfg, "prelude-module", "AlienSModel");
  const mmioModel = al_map_get_or(cfg, "mmio-model", "trace");
  const isaOracle = al_map_get_or(cfg, "isa-oracle", null);
  const hdr = ("-- Generated by alien-lean --alien-s (AlienSModel v1, Init-only Lean 4.36.0)\n" + "-- mmio_model=" + mmioModel + " isa_oracle=" + ((isaOracle === null) ? "none" : isaOracle) + "\n" + (
    al_truthy(usesUnchk)
      ? "-- PROVENANCE: --model-unchecked-as-checked enabled; at-unchecked modeled as checked Slice.load 1.\n"
      : ""
  ) + "\n" + (
    al_truthy(importPre)
      ? ("import " + preMod + "\n\nnamespace " + modName + "\n\nopen " + preMod + "\n\n")
      : ("namespace " + modName + "\n\n" + xalAsPreludeBody() + "\n")
  ));
  const sParts = xalAsEmitStructs(slist, null);
  const lParts = xalAsEmitLeaves(leaves, smap, lmap, mmioModel, isaOracle, modName, null);
  const allParts = xalAppendFast(sParts, lParts);
  const body = xalJoin(allParts, "\n\n");
  const out = (hdr + body + "\n\nend " + modName + "\n");
  const fcnt = xalAsCountLeafFlags(leaves, 0n, 0n);
  const stats = [xalProperListLen(slist), xalProperListLen(leaves), head(fcnt), tail(fcnt), xalCountLines(out)];
  return [out, stats];
}

