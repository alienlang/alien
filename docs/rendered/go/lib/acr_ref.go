// [Alien pure view (go) | 2 fns, 0 structs | 2 effectful]
package acr_ref

// Process-local request references for code that uses the ACR actor runtime.
// module acr_ref

// export: acr-make-ref

// ACR rewrites this effectful stub. Stock builds return nil without needing a new builtin.
// local
// !caps: !actors
func __acr_rt_make_ref() *int64 {
	self()
	return nil
}

// Allocate a positive reference unique to this process, or nil on the stock runtime.
// !caps: !actors
func acrMakeRef() *int64 {
	return __acr_rt_make_ref()
}

