// [Alien pure view (go) | 4 fns, 0 structs | 4 effectful]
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

// Reads a file into Ok string content or Err message without aborting on I/O failure.
// !caps: (!fs-ro !try)
func tryReadFile(path string) Result[string, string] {
	return fromTry(xaTry(func() any {
	return readFile(path)
}))
}

// Memory-maps a file read-only into Ok string content or Err message on failure.
// !caps: (!fs-ro !try)
func tryMmapFile(path string) Result[string, string] {
	return fromTry(xaTry(func() any {
	return mmapFile(path)
}))
}

// Writes string data to a file, returning Ok t on success or Err message on I/O failure.
// !caps: (!fs-rw !try)
func tryWriteFile(path string, data string) Result[bool, string] {
	return fromTry(xaTry(func() any {
	return writeFile(path, data)
}))
}

// Executes an external command, returning Ok (exit-code stdout stderr) or Err on spawn/arg failure.
// !caps: (!exec !try)
func trySysExec(argv []string, stdinStr string) Result[[]any, string] {
	return fromTry(xaTry(func() any {
	return sysExec(argv, stdinStr)
}))
}

