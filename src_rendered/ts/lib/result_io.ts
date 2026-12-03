// [Alien pure view (ts) | 4 fns, 0 structs | 4 effectful]
// effects: sys-exec=1, io=1
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name

import * as result from "./result";

export namespace result_io {
  // export: try-result, try-read-file, try-mmap-file, try-write-file, try-sys-exec

  /**
   * Captures runtime errors from a thunk into Result; expanded directly over xa-try so inline
   * effectful lambdas check against caller caps without creating escaping effectful closures.
   */
  // macro
  export function tryResult(thunk: unknown): unknown {
    return [sym("from-try"), [sym("xa-try"), thunk]];
  }

  /** Reads a file into Ok string content or Err message without aborting on I/O failure. */
  /** @caps (!fs-ro !try) */
  export function tryReadFile(path: string): Result<string, string> {
    return fromTry(xaTry((() => {
    return readFile(path);
  })));
  }

  /** Memory-maps a file read-only into Ok string content or Err message on failure. */
  /** @caps (!fs-ro !try) */
  export function tryMmapFile(path: string): Result<string, string> {
    return fromTry(xaTry((() => {
    return mmapFile(path);
  })));
  }

  /** Writes string data to a file, returning Ok t on success or Err message on I/O failure. */
  /** @caps (!fs-rw !try) */
  export function tryWriteFile(path: string, data: string): Result<boolean, string> {
    return fromTry(xaTry((() => {
    return writeFile(path, data);
  })));
  }

  /** Executes an external command, returning Ok (exit-code stdout stderr) or Err on spawn/arg failure. */
  /** @caps (!exec !try) */
  export function trySysExec(argv: readonly string[], stdinStr: string): Result<readonly unknown[], string> {
    return fromTry(xaTry((() => {
    return sysExec(argv, stdinStr);
  })));
  }

}

