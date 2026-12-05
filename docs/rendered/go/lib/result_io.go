// [Alien pure view (go) | 1 fns, 0 structs | 1 effectful]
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

// Captures runtime errors from a 0-argument thunk into Result, propagating the thunk's effects without !dyn.
// !caps: (!try !e)
func tryResult[A any](thunk func() A) Result[A, string] {
	return fromTry(
		xaTry(
			func() any {
				return thunk()
			},
		),
	)
}

// Reads a file into Ok string content or Err message without aborting on I/O failure (caller needs !fs-ro !try);
// the typed bindings keep the old function's `(str) -> (Result str str)` static checks.
// macro
func tryReadFile(path any) any {
	return alQuasiquote(alList(alSym("let"), alList(alList(alList(alSym("rio-path#"), alSym("str")), alUnquote(path))), alList(alSym("let"), alList(alList(alList(alSym("rio-res#"), alList(alSym("result"), alSym("str"), alSym("str"))), alList(alSym("from-try"), alList(alSym("xa-try"), alList(alSym("lambda"), nil, alSym("->"), alSym("str"), alList(alSym("read-file"), alSym("rio-path#"))))))), alSym("rio-res#"))))
}

// Reads a GC-managed mmap-file snapshot into Ok string content or Err message on failure (caller needs !fs-ro !try).
// macro
func tryMmapFile(path any) any {
	return alQuasiquote(alList(alSym("let"), alList(alList(alList(alSym("rio-path#"), alSym("str")), alUnquote(path))), alList(alSym("let"), alList(alList(alList(alSym("rio-res#"), alList(alSym("result"), alSym("str"), alSym("str"))), alList(alSym("from-try"), alList(alSym("xa-try"), alList(alSym("lambda"), nil, alSym("->"), alSym("str"), alList(alSym("mmap-file"), alSym("rio-path#"))))))), alSym("rio-res#"))))
}

// Writes string data to a file, returning Ok t on success or Err message on I/O failure (caller needs !fs-rw !try).
// macro
func tryWriteFile(path any, data any) any {
	return alQuasiquote(alList(alSym("let"), alList(alList(alList(alSym("rio-path#"), alSym("str")), alUnquote(path)), alList(alList(alSym("rio-data#"), alSym("str")), alUnquote(data))), alList(alSym("let"), alList(alList(alList(alSym("rio-res#"), alList(alSym("result"), alSym("bool"), alSym("str"))), alList(alSym("from-try"), alList(alSym("xa-try"), alList(alSym("lambda"), nil, alSym("->"), alSym("bool"), alList(alSym("write-file"), alSym("rio-path#"), alSym("rio-data#"))))))), alSym("rio-res#"))))
}

// Executes an external command and wraps its (exit-code stdout stderr) in Ok, even for a nonzero
// exit status (including 127 on failed execve). Returns Err only when sys-exec raises (!exec !try).
// macro
func trySysExec(argv any, stdinStr any) any {
	return alQuasiquote(alList(alSym("let"), alList(alList(alList(alSym("rio-argv#"), alList(alSym("list"), alSym("str"))), alUnquote(argv)), alList(alList(alSym("rio-stdin#"), alSym("str")), alUnquote(stdinStr))), alList(alSym("let"), alList(alList(alList(alSym("rio-res#"), alList(alSym("result"), alSym("list"), alSym("str"))), alList(alSym("from-try"), alList(alSym("xa-try"), alList(alSym("lambda"), nil, alSym("->"), alSym("list"), alList(alSym("sys-exec"), alSym("rio-argv#"), alSym("rio-stdin#"))))))), alSym("rio-res#"))))
}

