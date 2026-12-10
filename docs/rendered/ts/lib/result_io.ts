// [Alien pure view (ts) | 1 fns, 0 structs | 1 effectful]
// effects: sys-exec=1, io=1
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name

import * as result from "./result";

export namespace result_io {
  // export: try-result, try-read-file, try-mmap-file, try-write-file, try-sys-exec

  /** Captures runtime errors from a 0-argument thunk into Result, propagating the thunk's effects without !dyn. */
  /** @caps (!try !e) */
  export function tryResult<A>(thunk: (() => A)): Result<A, string> {
    return fromTry(
      xaTry(
        (() => {
          return thunk();
        })
      )
    );
  }

  /**
   * Reads a file into Ok string content or Err message without aborting on I/O failure (caller needs !fs-ro !try);
   * the typed bindings keep the old function's `(str) -> (Result str str)` static checks.
   */
  // macro
  export function tryReadFile(path: unknown): unknown {
    return [sym("let"), [[[sym("rio-path#"), sym("str")], path]], [sym("let"), [[[sym("rio-res#"), [sym("result"), sym("str"), sym("str")]], [sym("from-try"), [sym("xa-try"), [sym("lambda"), null, sym("->"), sym("str"), [sym("read-file"), sym("rio-path#")]]]]]], sym("rio-res#")]];
  }

  /** Reads a GC-managed mmap-file snapshot into Ok string content or Err message on failure (caller needs !fs-ro !try). */
  // macro
  export function tryMmapFile(path: unknown): unknown {
    return [sym("let"), [[[sym("rio-path#"), sym("str")], path]], [sym("let"), [[[sym("rio-res#"), [sym("result"), sym("str"), sym("str")]], [sym("from-try"), [sym("xa-try"), [sym("lambda"), null, sym("->"), sym("str"), [sym("mmap-file"), sym("rio-path#")]]]]]], sym("rio-res#")]];
  }

  /** Writes string data to a file, returning Ok t on success or Err message on I/O failure (caller needs !fs-rw !try). */
  // macro
  export function tryWriteFile(path: unknown, data: unknown): unknown {
    return [sym("let"), [[[sym("rio-path#"), sym("str")], path], [[sym("rio-data#"), sym("str")], data]], [sym("let"), [[[sym("rio-res#"), [sym("result"), sym("bool"), sym("str")]], [sym("from-try"), [sym("xa-try"), [sym("lambda"), null, sym("->"), sym("bool"), [sym("write-file"), sym("rio-path#"), sym("rio-data#")]]]]]], sym("rio-res#")]];
  }

  /**
   * Executes an external command and wraps its (exit-code stdout stderr) in Ok, even for a nonzero
   * exit status (including 127 on failed execve). Returns Err only when sys-exec raises (!exec !try).
   */
  // macro
  export function trySysExec(argv: unknown, stdinStr: unknown): unknown {
    return [sym("let"), [[[sym("rio-argv#"), [sym("list"), sym("str")]], argv], [[sym("rio-stdin#"), sym("str")], stdinStr]], [sym("let"), [[[sym("rio-res#"), [sym("result"), sym("list"), sym("str")]], [sym("from-try"), [sym("xa-try"), [sym("lambda"), null, sym("->"), sym("list"), [sym("sys-exec"), sym("rio-argv#"), sym("rio-stdin#")]]]]]], sym("rio-res#")]];
  }

}

