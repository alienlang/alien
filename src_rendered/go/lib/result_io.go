// [Alien pure view (go) | 0 fns, 0 structs | 0 effectful]
// effects: sys-exec=1, io=1
package result_io

// Alien semantics helpers used below
type AlSym string

func alSym(s string) AlSym { return AlSym(s) }
func alList(xs ...any) []any { return xs }
func alQuasiquote(x any) any { return x }
func alUnquote(x any) any { return x }

// module result_io

// import result

// export: try-result, try-read-file, try-mmap-file, try-write-file, try-sys-exec

// Captures runtime errors from a thunk into Result; expanded directly over xa-try so inline
// effectful lambdas check against caller caps without creating escaping effectful closures.
// macro
func tryResult(thunk any) any {
	return alQuasiquote(alList(alSym("from-try"), alList(alSym("xa-try"), alUnquote(thunk))))
}

// Reads a file into Ok string content or Err message without aborting on I/O failure (caller needs !fs-ro !try);
// the typed bindings keep the old function's `(str) -> (Result str str)` static checks.
// macro
func tryReadFile(path any) any {
	return alQuasiquote(alList(alSym("let"), alList(alList(alList(alSym("rio-path#"), alSym("str")), alUnquote(path))), alList(alSym("let"), alList(alList(alList(alSym("rio-res#"), alList(alSym("result"), alSym("str"), alSym("str"))), alList(alSym("from-try"), alList(alSym("xa-try"), alList(alSym("lambda"), nil, alList(alSym("read-file"), alSym("rio-path#"))))))), alSym("rio-res#"))))
}

// Memory-maps a file read-only into Ok string content or Err message on failure (caller needs !fs-ro !try).
// macro
func tryMmapFile(path any) any {
	return alQuasiquote(alList(alSym("let"), alList(alList(alList(alSym("rio-path#"), alSym("str")), alUnquote(path))), alList(alSym("let"), alList(alList(alList(alSym("rio-res#"), alList(alSym("result"), alSym("str"), alSym("str"))), alList(alSym("from-try"), alList(alSym("xa-try"), alList(alSym("lambda"), nil, alList(alSym("mmap-file"), alSym("rio-path#"))))))), alSym("rio-res#"))))
}

// Writes string data to a file, returning Ok t on success or Err message on I/O failure (caller needs !fs-rw !try).
// macro
func tryWriteFile(path any, data any) any {
	return alQuasiquote(alList(alSym("let"), alList(alList(alList(alSym("rio-path#"), alSym("str")), alUnquote(path)), alList(alList(alSym("rio-data#"), alSym("str")), alUnquote(data))), alList(alSym("let"), alList(alList(alList(alSym("rio-res#"), alList(alSym("result"), alSym("bool"), alSym("str"))), alList(alSym("from-try"), alList(alSym("xa-try"), alList(alSym("lambda"), nil, alList(alSym("write-file"), alSym("rio-path#"), alSym("rio-data#"))))))), alSym("rio-res#"))))
}

// Executes an external command, returning Ok (exit-code stdout stderr) or Err on spawn/arg failure
// (caller needs !exec !try).
// macro
func trySysExec(argv any, stdinStr any) any {
	return alQuasiquote(alList(alSym("let"), alList(alList(alList(alSym("rio-argv#"), alList(alSym("list"), alSym("str"))), alUnquote(argv)), alList(alList(alSym("rio-stdin#"), alSym("str")), alUnquote(stdinStr))), alList(alSym("let"), alList(alList(alList(alSym("rio-res#"), alList(alSym("result"), alSym("list"), alSym("str"))), alList(alSym("from-try"), alList(alSym("xa-try"), alList(alSym("lambda"), nil, alList(alSym("sys-exec"), alSym("rio-argv#"), alSym("rio-stdin#"))))))), alSym("rio-res#"))))
}

