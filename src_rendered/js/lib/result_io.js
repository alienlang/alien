// [Alien pure view (js) | 4 fns, 0 structs | 4 effectful]
// effects: sys-exec=1, io=1
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name

// module result_io

// import result

// export: try-result, try-read-file, try-mmap-file, try-write-file, try-sys-exec

/**
 * Captures runtime errors from a thunk into Result; expanded directly over xa-try so inline
 * effectful lambdas check against caller caps without creating escaping effectful closures.
 */
// macro
function result_io__tryResult(thunk) {
  return [sym("from-try"), [sym("xa-try"), thunk]];
}

/** Reads a file into Ok string content or Err message without aborting on I/O failure. */
/** @param {string} path @caps (!fs-ro !try) @returns {Result<string, string>} */
function result_io__tryReadFile(path) {
  return fromTry(xaTry((() => {
  return readFile(path);
})));
}

/** Memory-maps a file read-only into Ok string content or Err message on failure. */
/** @param {string} path @caps (!fs-ro !try) @returns {Result<string, string>} */
function result_io__tryMmapFile(path) {
  return fromTry(xaTry((() => {
  return mmapFile(path);
})));
}

/** Writes string data to a file, returning Ok t on success or Err message on I/O failure. */
/** @param {string} path @param {string} data @caps (!fs-rw !try) @returns {Result<boolean, string>} */
function result_io__tryWriteFile(path, data) {
  return fromTry(xaTry((() => {
  return writeFile(path, data);
})));
}

/** Executes an external command, returning Ok (exit-code stdout stderr) or Err on spawn/arg failure. */
/** @param {readonly string[]} argv @param {string} stdinStr @caps (!exec !try) @returns {Result<readonly unknown[], string>} */
function result_io__trySysExec(argv, stdinStr) {
  return fromTry(xaTry((() => {
  return sysExec(argv, stdinStr);
})));
}

