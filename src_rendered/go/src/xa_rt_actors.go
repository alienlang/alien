// [Alien pure view (go) | 261 fns, 0 structs | 0 effectful]
package alien

// Alien semantics helpers used below
type AlPair struct {
	Head any
	Tail any
}

func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }

// Execute an mmap syscall and abort via rt_io_err if it returns <= 0.
func xaRtActEmitMmapChkOnto(acc any) any {
	return xaAsm(acc, syscall(), cmpRi(0, 0), jcc("le", "rt_io_err"))
}

// Enforce the 64 MiB message payload cap for rt_msg_alloc and define the non-fatal rt_msg_alloc_try entry.
func xaRtActEmitMslabCapOnto(acc any) any {
	return xaAsm(acc, cmpRi(7, 67108864), jcc("a", "rt_act_err_oob"), call("rt_msg_alloc_try"), cmpRi(0, 0), jcc("e", "rt_io_err"), ret(), label("rt_msg_alloc_try"), cmpRi(7, 67108864), jcc("a", "rt_mslab_oom"), addRi(7, 4119))
}

// Execute a message-slab mmap syscall and jump to rt_mslab_oom on failure instead of aborting.
func xaRtActEmitMslabMmapTryOnto(acc any) any {
	return xaAsm(acc, syscall(), cmpRi(0, 0), jcc("le", "rt_mslab_oom"))
}

// Emit the normal return and rt_mslab_oom (returns 0) tail for rt_msg_alloc_try.
func xaRtActEmitMslabRetOomOnto(acc any) any {
	return xaAsm(acc, ret(), label("rt_mslab_oom"), movRi(0, 0), ret())
}

// Define a concurrency builtin entry label that rejects actor/network spawning inside a sandbox (TLS[320]==2).
func xaRtActEmitSbNospawnOnto(lbl any, acc any) any {
	return xaAsm(acc, label(lbl), movRgs(0, 320), cmpRi(0, 2), jcc("e", "rt_act_err_clone"))
}

// Reserve stack space and call arch_prctl(ARCH_SET_GS) so a helper TCP thread owns its private TLS block.
func xaRtActEmitSetPrivGsOnto(subsz any, acc any) any {
	return xaAsm(acc, subRi(4, subsz), movRr(6, 15), movRi(7, 4097), movRi(0, 158), syscall())
}

// Allocate a TCP receive message buffer via rt_msg_alloc_try, rolling back pending-byte reservations on OOM.
func xaRtActEmitTclMsgAllocOnto(acc any) any {
	return xaAsm(acc, call("rt_msg_alloc_try"), cmpRi(0, 0), jcc("e", "rt_tcl_afail"))
}

// Pre-allocate a monitor list node outside the target actor's spinlock to prevent lock-order/alloc deadlocks.
func xaRtActEmitMonPreallocLockOnto(acc any) any {
	return xaAsm(acc, call("rt_mon_alloc"), movMr(5, -80, 0), movRm(8, 5, -64), leaRm(7, 8, 48))
}

// Unlock a dead target actor's spinlock and return the unused pre-allocated monitor node to the freelist.
func xaRtActEmitMonUnlkFreeOnto(acc any) any {
	return xaAsm(acc, call("rt_act_spin_unlock"), movRm(7, 5, -80), call("rt_mon_free"))
}

// Allocate a new peer-table entry outside rt_peer_lock, then re-lock and re-probe the hash chain against races.
func xaRtActEmitNcoNewAllocOnto(acc any) any {
	return xaAsm(acc, label("rt_nco_new"), leaRip(7, "rt_peer_lock"), call("rt_act_spin_unlock"), movRi(7, 32), call("rt_perm_alloc"), movMr(5, -112, 0), leaRip(7, "rt_peer_lock"), call("rt_act_spin_lock"), movRm(10, 5, -48), movRr(1, 10), andRi(1, 255), leaRip(8, "xa_bss_base"), addRi(8, 44032), movRx64(0, 8, 1), label("rt_nco_refind"), cmpRi(0, 0), jcc("e", "rt_nco_link"), movRm(2, 0, 0), cmpRr(2, 10), jcc("e", "rt_nco_upd"), movRm(0, 0, 24), jmp("rt_nco_refind"), label("rt_nco_link"), movRm(0, 5, -112))
}

// Install a 4 KiB PROT_NONE guard page at the bottom of a pool worker's 2 MiB stack and store its stack-limit word.
func xaRtActEmitPeiSaveStkOnto(acc any) any {
	return xaAsm(acc, movMr(5, -56, 0), movRr(7, 0), movRi(6, 4096), movRi(2, 0), movRi(0, 10), syscall(), cmpRi(0, 0), jcc("l", "rt_pei_err_unmap"), movRm(6, 5, -56), movRr(8, 6), addRi(8, 131072), movRr(9, 6), addRi(9, 2097136), movMr(9, 0, 8))
}

// Install a 4 KiB PROT_NONE guard page at the bottom of a spawned actor's 2 MiB stack, unmapping on mprotect failure.
func xaRtActEmitSpwMprotOnto(acc any) any {
	return xaAsm(acc, movMr(5, -88, 0), movRr(7, 0), movRi(6, 4096), movRi(2, 0), movRi(0, 10), syscall(), cmpRi(0, 0), jcc("ge", "rt_spw_mp_ok"), movRm(7, 5, -88), movRi(6, 2097152), movRi(0, 11), syscall(), jmp("rt_spw_map_fail"), label("rt_spw_mp_ok"), movRm(0, 5, -88))
}

// Store the spawned actor's stack guard floor (stack_base + 128 KiB) into TLS[65504] and active stack limit TLS[504].
func xaRtActEmitChildFloorOnto(acc any) any {
	return xaAsm(acc, movRm(8, 14, 64), addRi(8, 131072), movGsr(65504, 8), movGsr(504, 8))
}

// Load a pool worker's stack guard floor passed on its initial stack into TLS[65504] and TLS[504].
func xaRtActEmitPwFloorOnto(acc any) any {
	buf := xaAsm(acc, movRm(8, 5, 16))
	return xaAsm(buf, movGsr(65504, 8), movGsr(504, 8))
}

// Emit the fast-path return and error-cleanup labels (unmap stack, unlock pool) for rt_pool_ensure_init.
func xaRtActEmitPeiErrsOnto(acc any) any {
	return xaAsm(acc, ret(), label("rt_pei_err_unmap"), movRm(7, 5, -56), movRi(6, 2097152), movRi(0, 11), syscall(), label("rt_pei_err_unlk"), movRm(8, 5, -40), leaRm(7, 8, 0), call("rt_act_spin_unlock"), jmp("rt_act_err_clone"))
}

// Cap encoded message growth at 64 MiB before adding the 24-byte message-node header size.
func xaRtActEmitMresPrecapOnto(acc any) any {
	return xaAsm(acc, cmpRi(0, 67108864), jcc("a", "rt_act_err_oob"), addRi(0, 24))
}

// Double a message buffer's capacity during rt_menc_reserve while enforcing the 64 MiB hard ceiling.
func xaRtActEmitMresGrowCapOnto(acc any) any {
	return xaAsm(acc, shlRi(8, 1), cmpRi(8, 67108864), jcc("a", "rt_act_err_oob"))
}

// Validate the 64 MiB limit and add header+page rounding bytes before mmap'ing a zero-copy shared binary.
func xaRtActEmitSbinCapOnto(acc any) any {
	return xaAsm(acc, cmpRi(6, 67108864), jcc("a", "rt_act_err_oob"), addRi(6, 4128))
}

// Unpack the remote-wire flag (bit 62) and 32-bit payload length from a message header into TLS[464]/r9 and reset nesting depth.
func xaRtActEmitMdecHdrOnto(acc any) any {
	return xaAsm(acc, movRm(9, 7, 16), movRr(1, 9), shrRi(1, 62), andRi(1, 1), movGsr(464, 1), movRi(1, 4294967295), andRr(9, 1), movRi(1, 0), movGsr(456, 1), movRgs(1, 464))
}

// Forbid local zero-copy shared-binary pointer tags (wire opcode 10) inside untrusted remote TCP messages.
func xaRtActEmitMdvChk10RemOnto(acc any) any {
	return xaAsm(acc, jcc("ne", "rt_mdv_chk3"), movRgs(1, 464), cmpRi(1, 0), jcc("ne", "rt_act_err_msg"))
}

// Validate that a decoded BigInt wire sign word is strictly +1 or -1.
func xaRtActEmitMdbSignChkOnto(acc any) any {
	return xaAsm(acc, movRm(0, 8, 0), cmpRi(0, 1), jcc("e", "rt_mdb_sgn_ok"), cmpRi(0, -1), jcc("ne", "rt_act_err_msg"), label("rt_mdb_sgn_ok"))
}

// Validate that a decoded BigInt wire limb count is in 1..65536 before computing byte size.
func xaRtActEmitMdbNlimbsChkOnto(acc any) any {
	return xaAsm(acc, movRx32(2, 8, 1), cmpRi(2, 0), jcc("e", "rt_act_err_msg"), cmpRi(2, 65536), jcc("a", "rt_act_err_msg"))
}

// Verify the decoded BigInt's most-significant limb is non-zero (canonical representation) and stays in bounds.
func xaRtActEmitMdbToplimbChkOnto(acc any) any {
	return xaAsm(acc, jcc("a", "rt_act_err_msg"), movRm(8, 5, -72), movRm(1, 5, -48), subRi(1, 1), movRx32(0, 8, 1), cmpRi(0, 0), jcc("e", "rt_act_err_msg"))
}

// Tag a freshly decoded BigInt (tag 6) and normalize it through rt_big_norm so small values demote to fixnums.
func xaRtActEmitMdbNormOnto(acc any) any {
	return xaAsm(acc, addRi(0, 6), movRr(7, 0), call("rt_big_norm"))
}

// Increment and cap message-decoder recursion depth at 256 in TLS[456] before entering a GC-scannable frame.
func xaRtActEmitMdecProIncOnto(nsave any, extra any, acc any) any {
	return xaAsm(acc, movRgs(11, 456), addRi(11, 1), cmpRi(11, 256), jcc("a", "rt_act_err_msg"), movGsr(456, 11), xaRtProWith(nsave, extra))
}

// Decrement message-decoder recursion depth in TLS[456] on exit and emit the standard GC frame epilogue.
func xaRtActEmitMdecEpiDecOnto(lbl any, acc any) any {
	return xaAsm(acc, movRgs(11, 456), cmpRi(11, 0), jcc("le", lbl), subRi(11, 1), movGsr(456, 11), label(lbl), xaRtEpiOnto)
}

// Verify a decoded vector's element count cannot exceed remaining payload bytes (at least 1 byte per element).
func xaRtActEmitMdvecCntChkOnto(acc any) any {
	return xaAsm(acc, movRx32(2, 8, 1), movRr(1, 9), subRr(1, 10), cmpRr(2, 1), jcc("a", "rt_act_err_msg"))
}

// Verify a decoded map's pair count cannot exceed half the remaining payload bytes (at least 2 bytes per entry).
func xaRtActEmitMdmapCntChkOnto(acc any) any {
	return xaAsm(acc, movRx32(2, 8, 1), movRr(1, 9), subRr(1, 10), shrRi(1, 1), cmpRr(2, 1), jcc("a", "rt_act_err_msg"))
}

// Unlink an exiting actor from the global PID hash table before acquiring its mailbox spinlock.
func xaRtActEmitAecUnlinkOnto(acc any) any {
	return xaAsm(acc, movRr(7, 8), call("rt_actor_unlink"), movRm(8, 5, -56), leaRm(7, 8, 48))
}

// Return a consumed monitor node to the pool and look up the watching actor's PID during exit notification.
func xaRtActEmitAecMonFreeLookupOnto(acc any) any {
	return xaAsm(acc, push(7), movRr(7, 8), call("rt_mon_free"), pop(7), call("rt_actor_lookup"))
}

// Deliver a (down pid reason) message atomically if the watcher is still alive, freeing the message if already dead.
func xaRtActEmitAecPushSafeOnto(acc any) any {
	return xaAsm(acc, push(6), call("rt_actor_send_if_alive"), pop(7), cmpRi(0, 0), jcc("ne", "rt_aec_ps_ok"), call("rt_msg_free"), label("rt_aec_ps_ok"))
}

// Atomically swap out an exiting actor's MPSC LIFO head under its spinlock so no concurrent sender can leak messages.
func xaRtActEmitAecDrainLockOnto(acc any) any {
	return xaAsm(acc, leaRm(7, 8, 48), call("rt_act_spin_lock"), movRm(8, 5, -56), movRi(1, 0), lockXchgMr(8, 16, 1), push(1), leaRm(7, 8, 48), call("rt_act_spin_unlock"), pop(1))
}

// Enqueue a message via rt_actor_send_if_alive and jump to the drop-and-free label if the recipient died.
func xaRtActEmitSendSafeOnto(droplbl any, acc any) any {
	return xaAsm(acc, call("rt_actor_send_if_alive"), cmpRi(0, 0), jcc("e", droplbl))
}

// Prepare Linux accept4(SOCK_CLOEXEC) flags and syscall number 288 for the TCP listener loop.
func xaRtActEmitAccept4Onto(acc any) any {
	buf := xaAsm(acc, movRi(10, 524288))
	return xaAsm(buf, movRi(0, 288))
}

// Register an accepted TCP fd in the 32-slot pre-auth handshake table (evicting idle handshakes if full).
func xaRtActEmitTalCapOnto(acc any) any {
	return xaAsm(acc, movRr(3, 0), movRr(7, 0), call("rt_hs_reg"), cmpRi(0, 0), jcc("e", "rt_tal_nsl"))
}

// accept4 failure (rax < 0, not EINTR): only a dead listener (EBADF -9, EINVAL -22, ENOTSOCK -88) ends the accept thread.
// Every other errno (EMFILE/ENFILE/ENOBUFS/ENOMEM/ECONNABORTED/EPROTO/EPERM/EAGAIN/...) is transient: nanosleep 50 ms
// (timespec built on the thread stack, rsp restored) and retry, so fd exhaustion can never permanently kill the listener.
func xaRtActEmitTalErrOnto(acc any) any {
	return xaAsm(acc, label("rt_tal_err"), cmpRi(0, -9), jcc("e", "rt_tal_exit"), cmpRi(0, -22), jcc("e", "rt_tal_exit"), cmpRi(0, -88), jcc("e", "rt_tal_exit"), subRi(4, 16), movRi(0, 0), movMr(4, 0, 0), movRi(0, 50000000), movMr(4, 8, 0), movRr(7, 4), movRi(6, 0), movRi(0, 35), syscall(), addRi(4, 16), jmp("rt_tal_loop"))
}

// Release a pre-auth handshake slot before closing a socket whose worker-thread setup failed.
func xaRtActEmitTalClfdDecOnto(acc any) any {
	return xaAsm(acc, label("rt_tal_clfd"), movRr(7, 3), call("rt_hs_rel"), label("rt_tal_nsl"))
}

// Remote-mailbox backpressure, accounted per connection with a process-wide safety limit.
// Each TCP-delivered message node is charged its node size (4 KiB for small messages) from the moment a connection reader
// accepts the frame until rt_msg_free releases it (received, dropped, or its actor exited). A reader first reserves the size
// in its CONNECTION's counter (rt_conn_pend[idx]); if that connection would hold more than xa-rt-act-remote-conn-max of
// undelivered bytes it undoes the reservation and waits, so one actor that never calls recv stalls only the connections
// feeding it, never the other peers. The reservation is then added to the process-wide counter rt_remote_pend, capped at
// xa-rt-act-remote-pend-max, except that a connection holding at most xa-rt-act-remote-conn-reserve (256 KiB) after the
// frame is admitted while the process-wide total stays within pend-max + xa-rt-act-remote-exempt-pool (32 MiB, shared), so
// flooders that fill the outer cap cannot starve a quiet peer (head-of-line blocking) yet the total is a hard bound.
// A connection with nothing outstanding always gets its next frame under the per-connection cap, so a single frame larger
// than that cap (frames are <= 16 MiB, i.e. up to 16 MiB + 4 KiB of node) is accepted whole when the connection is empty.
// Worst-case queued remote memory, live AND orphaned (bytes of closed connections still queued stay charged globally) =
// pend-max + exempt pool = 256 MiB + 32 MiB = 288 MiB, hard; readers beyond it wait and are dropped after 30 s. Each
// connection stays within max(conn-max, one frame) (16 MiB + 4 KiB).
// While blocked the reader polls its socket with an exponential back-off (1 ms doubling to 50 ms; POLLERR/POLLHUP/POLLNVAL,
// or a peer FIN with fewer unread bytes than the frame still needs, close the connection) and gives up after
// xa-rt-act-remote-block-ms (30 s) without making progress: the connection is closed, so a peer whose target actors do not
// consume for that long is disconnected and its reader thread, handshake budget and counter slot are released
// (a reader blocked behind unread data could otherwise never notice a dead peer).
// The message node header (+16) carries (1<<62 remote marker) | (1<<61 accounted) | (slot token << 32) | payload length,
// token = generation << 8 | slot index, so the release path credits the right counter even after the connection thread
// exited: counters live in a static table rt_conn_pend (word = pending bytes in bits 0..39 | generation in bits 48..60 |
// in-use flag bit 62). A connection claims any slot whose flag is clear after its handshake (bumping the generation and
// zeroing the count) and clears the flag when its thread exits, so a slot is reusable as soon as its connection is gone
// even if undelivered messages remain: those carry the old generation, so their release is ignored by the slot (they stay
// charged to the global counter until freed, which keeps total memory bounded). Slot 0 (gen 0) is only a fallback.
func xaRtActRemotePendMax() any {
	return 268435456
}

// Per-connection undelivered remote-mailbox byte cap (16 MiB) preventing one stalled actor from blocking other peers.
func xaRtActRemoteConnMax() any {
	return 16777216
}

// Per-connection reserve threshold (256 KiB) allowed into the shared exempt pool so flooders cannot starve quiet peers.
func xaRtActRemoteConnReserve() any {
	return 262144
}

// Maximum milliseconds (30 s) a TCP connection reader waits on backpressure before disconnecting a stalled peer.
func xaRtActRemoteBlockMs() any {
	return 30000
}

// Shared global headroom (32 MiB) above remote-pend-max reserved for low-usage connections.
func xaRtActRemoteExemptPool() any {
	return 33554432
}

// Enforce the 16 MiB TCP frame limit, reserve per-connection and global backpressure quotas, and poll/backoff on stall.
func xaRtActEmitTclLenCapOnto(acc any) any {
	mx := xaRtActRemotePendMax()
	xmx := (xaRtActRemotePendMax() + xaRtActRemoteExemptPool())
	cmx := xaRtActRemoteConnMax()
	rsv := xaRtActRemoteConnReserve()
	blk := xaRtActRemoteBlockMs()
	return xaAsm(acc, movRx32(3, 4, 1), cmpRi(3, 16777216), jcc("a", "rt_tcl_exit"), label("rt_tcl_resv"), movRr(9, 3), addRi(9, 4119), andRi(9, -4096), movRm(10, 4, 32), andRi(10, 255), shlRi(10, 3), leaRip(8, "rt_conn_pend"), addRr(8, 10), movRr(1, 9), lockXaddMr(8, 0, 1), movRi(10, 1099511627775), andRr(1, 10), movRr(11, 1), addRr(1, 9), cmpRi(1, cmx), jcc("le", "rt_tcl_resv_c"), cmpRi(11, 0), jcc("e", "rt_tcl_resv_c"), movRi(1, 0), subRr(1, 9), lockXaddMr(8, 0, 1), jmp("rt_tcl_wait"), label("rt_tcl_resv_c"), movRr(2, 1), leaRip(10, "rt_remote_pend"), movRr(1, 9), lockXaddMr(10, 0, 1), addRr(1, 9), cmpRi(1, mx), jcc("le", "rt_tcl_resv_ok"), cmpRi(2, rsv), jcc("g", "rt_tcl_resv_no"), cmpRi(1, xmx), jcc("le", "rt_tcl_resv_ok"), label("rt_tcl_resv_no"), movRi(1, 0), subRr(1, 9), lockXaddMr(10, 0, 1), movRi(1, 0), subRr(1, 9), lockXaddMr(8, 0, 1), label("rt_tcl_wait"), movRm(1, 4, 40), cmpRi(1, blk), jcc("ae", "rt_tcl_exit"), movRm(2, 4, 48), addRr(1, 2), movMr(4, 40, 1), movRr(1, 2), addRr(1, 1), cmpRi(1, 50), jcc("be", "rt_tcl_wclamp"), movRi(1, 50), label("rt_tcl_wclamp"), movMr(4, 48, 1), subRi(4, 16), movRi(1, 8192), shlRi(1, 32), orRr(1, 14), movMr(4, 0, 1), movRr(7, 4), movRi(6, 1), movRi(0, 7), syscall(), movRm(1, 4, 0), shrRi(1, 48), addRi(4, 16), cmpRi(0, 0), jcc("e", "rt_tcl_resv"), jcc("g", "rt_tcl_wrdy"), cmpRi(0, -4), jcc("e", "rt_tcl_resv"), jmp("rt_tcl_exit"), label("rt_tcl_wrdy"), testRi(1, 56), jcc("ne", "rt_tcl_exit"), testRi(1, 8192), jcc("e", "rt_tcl_resv"), subRi(4, 16), movRi(0, 0), movMr(4, 0, 0), movRr(7, 14), movRi(6, 21531), movRr(2, 4), movRi(0, 16), syscall(), movRi(8, 0), movRx32(1, 4, 8), addRi(4, 16), cmpRr(1, 3), jcc("l", "rt_tcl_exit"), movRm(2, 4, 48), movRr(7, 4), movRi(6, 0), movRi(0, 7), syscall(), jmp("rt_tcl_resv"), label("rt_tcl_resv_ok"), movRi(1, 0), movMr(4, 40, 1), movRi(1, 1), movMr(4, 48, 1))
}

// Stamp a received TCP message header (+16) with remote (bit 62), accounted (bit 61), slot token, and payload length.
func xaRtActEmitTclMarkRemOnto(acc any) any {
	return xaAsm(acc, movRi(1, 1), shlRi(1, 62), orRr(1, 3), movRm(2, 4, 32), shlRi(2, 32), orRr(1, 2), movRi(2, 1), shlRi(2, 61), orRr(1, 2), movMr(0, 16, 1))
}

// Roll back pending-byte reservations on alloc failure, clear the connection slot's in-use bit, and decrement rt_tcp_conn_cnt.
func xaRtActEmitTclExitDecOnto(acc any) any {
	return xaAsm(acc, label("rt_tcl_afail"), movRr(9, 3), addRi(9, 4119), andRi(9, -4096), movRi(1, 0), subRr(1, 9), leaRip(8, "rt_remote_pend"), lockXaddMr(8, 0, 1), movRi(1, 0), subRr(1, 9), movRm(10, 4, 32), andRi(10, 255), shlRi(10, 3), leaRip(8, "rt_conn_pend"), addRr(8, 10), lockXaddMr(8, 0, 1), label("rt_tcl_exit"), movRm(10, 4, 32), andRi(10, 255), cmpRi(10, 0), jcc("e", "rt_tcl_nocl"), shlRi(10, 3), leaRip(8, "rt_conn_pend"), addRr(8, 10), movRi(1, 0), movRi(9, 1), shlRi(9, 62), subRr(1, 9), lockXaddMr(8, 0, 1), label("rt_tcl_nocl"), leaRip(8, "rt_tcp_conn_cnt"), movRi(1, -1), lockXaddMr(8, 0, 1), label("rt_tcl_nodec"))
}

// Registry entries are stable once published. Drop the registry lock before
// taking the connection lock, which can be held while writing a frame.
func xaRtActEmitNcoUpdLockOnto(acc any) any {
	return xaAsm(acc, push(0), leaRip(7, "rt_peer_lock"), call("rt_act_spin_unlock"), leaRm(7, 0, 16), call("rt_act_spin_lock"), movRm(0, 4, 0), movRm(11, 0, 8))
}

// Release an existing peer entry's stream spinlock after hot-swapping its TCP socket fd.
func xaRtActEmitNcoUpdUnlkOnto(acc any) any {
	return xaAsm(acc, label("rt_nco_upd_unlk"), pop(0), leaRm(7, 0, 16), call("rt_act_spin_unlock"), jmp("rt_nco_ok"))
}

// Enforce the 1,048,576-element parallel-job cap before computing 16-byte input/output array sizing.
func xaRtActEmitPmapJcapOnto(acc any) any {
	return xaAsm(acc, cmpRi(6, 1048576), jcc("a", "rt_act_err_oob"), shlRi(6, 4))
}

// Load the base address of the global thread-pool state structure at xa_bss_base + 46592.
func xaRtActEmitLoadPoolOnto(reg any, acc any) any {
	return xaAsm(acc, leaRip(reg, "xa_bss_base"), addRi(reg, 46592))
}

// Invoke Linux futex(2) (syscall 202) with the given private wait/wake op and null/unused tail arguments.
func xaRtActEmitFutexOnto(op_val any, acc any) any {
	return xaAsm(acc, movRi(6, op_val), movRi(10, 0), movRi(8, 0), movRi(9, 0), movRi(0, 202), syscall())
}

// Return the 43 TLS offsets saved and restored when a caller thread temporarily steals work on a scratch heap.
func xaRtActStealGsList() any {
	return []any{16, 24, 32, 40, 48, 56, 64, 72, 80, 88, 96, 120, 128, 136, 144, 152, 160, 168, 176, 184, 192, 200, 208, 224, 232, 240, 248, 256, 272, 320, 344, 352, 360, 376, 384, 392, 432, 504, 65480, 65488, 65496, 312, 65472}
}

// Set or clear held-lock tracking bits in TLS[432] so actor unwinds can release any held runtime spinlocks.
func xaRtActEmitGs432MaskOnto(is_or any, imm any, acc any) any {
	buf := xaAsm(acc, movRgs(0, 432))
	buf_2 := func() any { if (is_or == 0) { return xaAsm(buf, andRi(0, imm)) }; return xaAsm(buf, orRi(0, imm)) }()
	return xaAsm(buf_2, movGsr(432, 0))
}

// Non-blockingly try-acquire a thread-pool level lock via lock-xchg, recording ownership in TLS[432].
func xaRtActEmitPoolTrylockOnto(off any, tmp any, bit any, busy_lbl any, acc any) any {
	return xaAsm(acc, movRi(tmp, 1), lockXchgMr(8, off, tmp), cmpRi(tmp, 0), jcc("ne", busy_lbl), xaRtActEmitGs432MaskOnto(1, bit))
}

// Release a thread-pool level lock off r8 and clear its ownership bit in TLS[432].
func xaRtActEmitPoolUnlockR8Onto(off any, mask any, acc any) any {
	return xaAsm(acc, movRi(0, 0), movMr(8, off, 0), xaRtActEmitGs432MaskOnto(0, mask))
}

// Save or restore up to 64 active arena stack frames (TLS+63424) across a thread-pool work-steal heap swap.
func xaRtActEmitArenaXferOnto(is_save any, pfx any, acc any) any {
	lok := alCat(pfx, "_aok")
	ldone := alCat(pfx, "_adone")
	buf := xaAsm(acc, movRgs(1, 65496))
	buf_2 := xaAsm(buf, cmpRi(1, 0))
	buf_3 := xaAsm(buf_2, jcc("le", ldone))
	buf_4 := xaAsm(buf_3, cmpRi(1, 64))
	buf_5 := xaAsm(buf_4, jcc("be", lok))
	buf_6 := xaAsm(buf_5, movRi(1, 64))
	buf_7 := xaAsm(buf_6, label(lok))
	buf_8 := xaAsm(buf_7, shlRi(1, 2))
	buf_9 := func() any { if (is_save == 0) { return xaAsm(buf_8, movRm(6, 6, 72), movRgs(0, 0), leaRm(7, 0, 63424)) }; return xaAsm(buf_8, push(7), push(6), movRm(7, 6, 72), movRgs(0, 0), leaRm(6, 0, 63424)) }()
	buf_10 := xaAsm(buf_9, repMovsq())
	buf_11 := func() any { if (is_save == 0) { return buf_10 }; return xaAsm(buf_10, pop(6), pop(7)) }()
	return xaAsm(buf_11, label(ldone))
}

// Return the 11 TLS offsets (error/catch/sandbox/stack-limit) saved and restored around inline future execution.
func xaRtActCatchGsList() any {
	return []any{200, 208, 224, 320, 344, 352, 360, 376, 384, 392, 504}
}

// Unroll TLS-to-memory saves for a list of GS offsets at fixed stride from a base register.
func xaRtActSaveGsList(lst any, base any, disp any, step any, tmp any, acc any) any {
	if (lst == nil) {
		return acc
	} else {
		return xaRtActSaveGsList(alTail(lst), base, (disp + step), step, tmp, xaAsm(acc, movRgs(tmp, alHead(lst)), movMr(base, disp, tmp)))
	}
}

// Unroll memory-to-TLS restores for a list of GS offsets at fixed stride from a base register.
func xaRtActRstGsList(lst any, base any, disp any, step any, tmp any, acc any) any {
	if (lst == nil) {
		return acc
	} else {
		return xaRtActRstGsList(alTail(lst), base, (disp + step), step, tmp, xaAsm(acc, movRm(tmp, base, disp), movGsr(alHead(lst), tmp)))
	}
}

// Load a constant into a scratch register and write it to every GS offset in a list.
func xaRtActSetGsList(lst any, reg any, val any, acc any) any {
	buf := xaAsm(acc, movRi(reg, val))
	return xaRtActSetGsLoop(lst, reg, buf)
}

// Tail-recursively emit mov-gsr stores initializing each listed TLS slot from a register.
func xaRtActSetGsLoop(lst any, reg any, acc any) any {
	if (lst == nil) {
		return acc
	} else {
		return xaRtActSetGsLoop(alTail(lst), reg, xaAsm(acc, movGsr(alHead(lst), reg)))
	}
}

// Clamp detected CPU affinity count minus 1 into [1, 7] pool workers (default 3 on sched_getaffinity failure).
func xaRtActEmitPeiNcpuClampOnto(acc any) any {
	return xaAsm(acc, label("rt_pei_cntcpuset_done"), cmpRi(0, 1), jcc("le", "rt_pei_nw_one"), subRi(0, 1), cmpRi(0, 7), jcc("be", "rt_pei_nw_set"), movRi(0, 7), jmp("rt_pei_nw_set"), label("rt_pei_nw_one"), movRi(0, 1), jmp("rt_pei_nw_set"), label("rt_pei_nw_fallback"), movRi(0, 3), label("rt_pei_nw_set"), movMr(5, -64, 0), movRm(8, 5, -40), movMr(8, 16, 0))
}

// Query Linux sched_getaffinity(204) and popcnt the CPU mask to size the thread pool automatically.
func xaRtActEmitPeiNcpuOnto(acc any) any {
	return xaAsm(acc, leaRm(8, 5, -192), movRi(9, 0), movRi(0, 0), label("rt_pei_zcpuset"), cmpRi(9, 16), jcc("ae", "rt_pei_zcpuset_done"), movXr64(8, 9, 0), addRi(9, 1), jmp("rt_pei_zcpuset"), label("rt_pei_zcpuset_done"), movRi(0, 204), movRi(7, 0), movRi(6, 128), leaRm(2, 5, -192), syscall(), cmpRi(0, 0), jcc("le", "rt_pei_nw_fallback"), leaRm(8, 5, -192), movRi(9, 0), movRi(0, 0), label("rt_pei_cntcpuset"), cmpRi(9, 16), jcc("ae", "rt_pei_cntcpuset_done"), movRx64(10, 8, 9), popcntRr(10, 10), addRr(0, 10), addRi(9, 1), jmp("rt_pei_cntcpuset"), xaRtActEmitPeiNcpuClampOnto)
}

// Task/future entry. gs:208 is reset to the caller's own innermost catch-return record (saved at rbp+sv208) instead of 0:
// zeroing it made the task's first catch-return land on the table base and overwrite the caller's outermost record
// (tasks run on a borrowed caller thread by pmap/pfold/future/force). When the thread already has records a barrier
// record is pushed so (return-val ...) inside the task cannot unwind into the caller's frames; on a clean thread
// (gs:208 == 0, pool workers, actors) no barrier is needed and return-val hits the "outside catch-return" error.
func xaRtActEmitCatchInstallOnto(catch_lbl any, sv208 any, acc any) any {
	return xaAsm(acc, movRm(0, 5, sv208), movGsr(208, 0), movGsr(344, 5), movGsr(352, 4), leaRip(0, catch_lbl), movGsr(360, 0), movGsr(376, 3), movGsr(384, 14), movGsr(392, 15), movRgs(0, 65504), movGsr(504, 0), movRi(0, 3), movGsr(320, 0), movRgs(0, 208), cmpRi(0, 0), jcc("e", alCat(catch_lbl, "_nb")), call("rt_catch_barrier_task"), label(alCat(catch_lbl, "_nb")))
}

// Partition N elements evenly into K packed (start<<32 | end) chunk descriptors for parallel map/fold.
func xaRtActEmitChunkBoundsOnto(pfx any, acc any) any {
	lp := alCat(pfx, "_cbl")
	ld := alCat(pfx, "_cbd")
	return xaAsm(acc, movRi(1, 0), movRi(11, 0), label(lp), cmpRr(11, 10), jcc("ae", ld), movRr(0, 11), addRi(0, 1), movRi(2, 0), mulR(9), divR(10), movRr(7, 1), shlRi(7, 32), orRr(7, 0), movXr64(8, 11, 7), movRr(1, 0), addRi(11, 1), jmp(lp), label(ld))
}

// Emit rt_actor_send_if_alive (atomic alive-check+enqueue) and rt_actor_unlink (remove from 1024-bucket PID table).
func xaRtActEmitSecRtOnto(acc any) any {
	return xaAsm(acc, label("rt_actor_send_if_alive"), push(5), movRr(5, 4), subRi(4, 16), movMr(5, -8, 7), movMr(5, -16, 6), leaRm(7, 7, 48), call("rt_act_spin_lock"), movRm(8, 5, -8), movRm(1, 8, 40), cmpRi(1, 0), jcc("e", "rt_asia_dead"), movRr(7, 8), movRm(6, 5, -16), call("rt_actor_push_msg"), movRm(8, 5, -8), leaRm(7, 8, 48), call("rt_act_spin_unlock"), movRi(0, 1), movRr(4, 5), pop(5), ret(), label("rt_asia_dead"), leaRm(7, 8, 48), call("rt_act_spin_unlock"), movRi(0, 0), movRr(4, 5), pop(5), ret(), label("rt_actor_unlink"), push(5), movRr(5, 4), subRi(4, 16), movMr(5, -8, 7), leaRip(7, "rt_actor_lock"), call("rt_act_spin_lock"), movRm(10, 5, -8), movRm(1, 10, 0), andRi(1, 1023), leaRip(8, "xa_bss_base"), addRi(8, 35840), movRx64(0, 8, 1), movRi(2, 0), label("rt_aul_loop"), cmpRi(0, 0), jcc("e", "rt_aul_done"), cmpRr(0, 10), jcc("e", "rt_aul_found"), movRr(2, 0), movRm(0, 0, 8), jmp("rt_aul_loop"), label("rt_aul_found"), movRm(11, 0, 8), cmpRi(2, 0), jcc("ne", "rt_aul_prev"), movXr64(8, 1, 11), jmp("rt_aul_done"), label("rt_aul_prev"), movMr(2, 8, 11), label("rt_aul_done"), leaRip(7, "rt_actor_lock"), call("rt_act_spin_unlock"), movRr(4, 5), pop(5), ret(), xaRtActEmitMonPoolOnto)
}

// Emit lock-protected freelist allocator rt_mon_alloc / rt_mon_free for 16-byte actor monitor records.
func xaRtActEmitMonPoolOnto(acc any) any {
	return xaAsm(acc, label("rt_mon_alloc"), leaRip(7, "rt_mon_fl_lock"), call("rt_act_spin_lock"), movRrip(0, "rt_mon_freelist"), cmpRi(0, 0), jcc("e", "rt_ma_new"), movRm(1, 0, 8), movRipr("rt_mon_freelist", 1), leaRip(7, "rt_mon_fl_lock"), call("rt_act_spin_unlock"), ret(), label("rt_ma_new"), leaRip(7, "rt_mon_fl_lock"), call("rt_act_spin_unlock"), movRi(7, 16), jmp("rt_perm_alloc"), label("rt_mon_free"), movRr(10, 7), leaRip(7, "rt_mon_fl_lock"), call("rt_act_spin_lock"), movRrip(1, "rt_mon_freelist"), movMr(10, 8, 1), movRipr("rt_mon_freelist", 10), leaRip(7, "rt_mon_fl_lock"), call("rt_act_spin_unlock"), ret())
}

// Emit actor error stubs, spinlocks, rt_cpend_claim connection-slot allocator, and PID builtins (make-pid, pid?, self).
func xaRtActEmitLocksPidsOnto(acc any) any {
	return xaAsm(acc, label("rt_act_err_not_num"), leaRip(7, "rt_msg_not_num"), jmp("rt_fatal"), label("rt_act_err_oob"), leaRip(7, "rt_msg_oob"), jmp("rt_fatal"), label("rt_act_err_pid_range"), leaRip(7, "rt_msg_pid_range"), jmp("rt_fatal"), label("rt_act_err_not_pid"), leaRip(7, "rt_msg_not_pid"), jmp("rt_fatal"), label("rt_act_err_not_fn"), leaRip(7, "rt_msg_not_fn"), jmp("rt_fatal"), label("rt_act_err_not_str"), leaRip(7, "rt_msg_not_str"), jmp("rt_fatal"), label("rt_err_not_future"), leaRip(7, "rt_msg_not_fut"), jmp("rt_fatal"), label("rt_act_err_msg"), movRgs(0, 65512), cmpRi(0, 0), jcc("ne", "rt_mdec_remote_reject"), leaRip(7, "rt_msg_msg_err"), jmp("rt_fatal"), label("rt_act_err_clone"), leaRip(7, "rt_msg_clone_err"), jmp("rt_fatal"), label("rt_act_err_net"), leaRip(7, "rt_msg_net_err"), jmp("rt_fatal"), label("rt_act_ret_nil"), movRi(0, 7), ret(), label("rt_act_ret_t"), movRrip(0, "rt_val_t"), ret(), label("rt_act_spin_lock"), movRi(9, 1), lockXchgMr(7, 0, 9), cmpRi(9, 0), jcc("e", "rt_asl_done"), pause(), jmp("rt_act_spin_lock"), label("rt_asl_done"), ret(), label("rt_act_spin_unlock"), movRi(9, 0), movMr(7, 0, 9), ret(), label("rt_cpend_claim"), leaRip(8, "rt_conn_pend"), leaRip(10, "rt_cpend_next"), movRi(1, 1), lockXaddMr(10, 0, 1), andRi(1, 255), movRr(10, 1), cmpRi(10, 0), jcc("ne", "rt_cpc_s0"), movRi(10, 1), label("rt_cpc_s0"), movRi(2, 0), label("rt_cpc_loop"), cmpRi(2, 255), jcc("ae", "rt_cpc_shared"), movRr(7, 10), shlRi(7, 3), addRr(7, 8), movRm(0, 7, 0), movRr(11, 0), shrRi(11, 62), testRi(11, 1), jcc("ne", "rt_cpc_next"), movRr(1, 0), shrRi(1, 48), addRi(1, 1), andRi(1, 8191), movRr(9, 1), shlRi(9, 48), movRi(11, 1), shlRi(11, 62), orRr(9, 11), lockCmpxchgMr(7, 0, 9), jcc("e", "rt_cpc_got"), label("rt_cpc_next"), addRi(10, 1), cmpRi(10, 256), jcc("b", "rt_cpc_n2"), movRi(10, 1), label("rt_cpc_n2"), addRi(2, 1), jmp("rt_cpc_loop"), label("rt_cpc_got"), shlRi(1, 8), orRr(1, 10), movRr(0, 1), ret(), label("rt_cpc_shared"), movRi(0, 0), ret(), label("rt_b_make_pid"), movRi(1, 16), call("rt_sb_chk_cap"), testRi(7, 7), jcc("ne", "rt_act_err_pid_range"), testRi(6, 7), jcc("ne", "rt_act_err_pid_range"), sarRi(7, 3), sarRi(6, 3), movRi(0, 4294967295), cmpRr(7, 0), jcc("a", "rt_act_err_pid_range"), cmpRr(6, 0), jcc("a", "rt_act_err_pid_range"), shlRi(7, 32), movRr32(6, 6), orRr(7, 6), xaRtProWith(3, 16), movMr(5, -40, 7), movRi(7, 16), call("rt_alloc"), movRi(1, 4168), movMr(0, 0, 1), movRm(2, 5, -40), movMr(0, 8, 2), addRi(0, 5), xaRtEpiOnto, label("rt_b_pidp"), movRr(0, 7), andRi(0, 7), cmpRi(0, 5), jcc("ne", "rt_act_ret_nil"), movRm(0, 7, -5), andRi(0, 248), cmpRi(0, 72), jcc("e", "rt_act_ret_t"), jmp("rt_act_ret_nil"), label("rt_b_self"), movRi(1, 32), call("rt_sb_chk_cap"), xaRtProWith(3, 16), movRgs(8, 8), movRr32(8, 8), movRrip(9, "rt_node_id"), shlRi(9, 32), orRr(8, 9), movMr(5, -40, 8), movRi(7, 16), call("rt_alloc"), movRi(1, 4168), movMr(0, 0, 1), movRm(2, 5, -40), movMr(0, 8, 2), addRi(0, 5), xaRtEpiOnto)
}

// Emit rt_msg_alloc/rt_msg_free: 4 KiB 256-entry message slab cache, large mmap fallback, and generation-checked backpressure release.
func xaRtActEmitMsgSlabOnto(acc any) any {
	return xaAsm(acc, label("rt_msg_alloc"), xaRtActEmitMslabCapOnto, andRi(7, -4096), cmpRi(7, 4096), jcc("ne", "rt_mslab_mmap"), leaRip(8, "xa_bss_base"), addRi(8, 46080), leaRm(7, 8, 16), call("rt_act_spin_lock"), movRm(0, 8, 0), cmpRi(0, 0), jcc("e", "rt_mslab_empty"), movRm(1, 0, 0), movMr(8, 0, 1), movRm(2, 8, 8), subRi(2, 1), movMr(8, 8, 2), leaRm(7, 8, 16), call("rt_act_spin_unlock"), movRi(1, 0), movMr(0, 0, 1), movRi(2, 4096), movMr(0, 8, 2), movMr(0, 16, 1), ret(), label("rt_mslab_empty"), leaRm(7, 8, 16), call("rt_act_spin_unlock"), movRi(7, 4096), label("rt_mslab_mmap"), movRr(6, 7), movRi(0, 9), movRi(7, 0), movRi(2, 3), movRi(10, 34), movRi(8, -1), movRi(9, 0), xaRtActEmitMslabMmapTryOnto, movRi(1, 0), movMr(0, 0, 1), movMr(0, 8, 6), movMr(0, 16, 1), xaRtActEmitMslabRetOomOnto, label("rt_msg_free"), cmpRi(7, 0), jcc("e", "rt_mfr_ret"), movRm(9, 7, 16), movRr(10, 9), shrRi(10, 61), testRi(10, 1), jcc("e", "rt_mfr_nopend"), shrRi(9, 32), andRi(9, 2097151), movRm(11, 7, 8), movRi(1, 0), subRr(1, 11), leaRip(8, "rt_remote_pend"), lockXaddMr(8, 0, 1), push(0), movRr(10, 9), shrRi(10, 8), andRi(9, 255), shlRi(9, 3), leaRip(8, "rt_conn_pend"), addRr(8, 9), label("rt_mfr_cas"), movRm(0, 8, 0), movRr(1, 0), shrRi(1, 48), andRi(1, 8191), cmpRr(1, 10), jcc("ne", "rt_mfr_cdone"), movRr(1, 0), movRi(9, 1099511627775), andRr(1, 9), cmpRr(1, 11), jcc("b", "rt_mfr_cdone"), movRr(1, 0), subRr(1, 11), lockCmpxchgMr(8, 0, 1), jcc("ne", "rt_mfr_cas"), label("rt_mfr_cdone"), pop(0), label("rt_mfr_nopend"), movRm(6, 7, 8), cmpRi(6, 4096), jcc("ne", "rt_mfr_unmap"), movRr(10, 7), leaRip(8, "xa_bss_base"), addRi(8, 46080), leaRm(7, 8, 16), call("rt_act_spin_lock"), movRm(2, 8, 8), cmpRi(2, 256), jcc("ae", "rt_mfr_full"), movRm(1, 8, 0), movMr(10, 0, 1), movMr(8, 0, 10), addRi(2, 1), movMr(8, 8, 2), leaRm(7, 8, 16), call("rt_act_spin_unlock"), ret(), label("rt_mfr_full"), leaRm(7, 8, 16), call("rt_act_spin_unlock"), movRr(7, 10), movRi(6, 4096), label("rt_mfr_unmap"), jmp("rt_xf_blk_release"), label("rt_mfr_ret"), ret())
}

// Reject buffer reallocation when encoding into a fixed-size buffer (isolated sandbox pipe buffer, flag bit 2).
func xaRtActEmitMresFixedChkOnto(acc any) any {
	return xaAsm(acc, movRm(11, 7, 24), testRi(11, 4), jcc("ne", "rt_act_err_msg"))
}

// Bound stack growth during message encoding to 16 KiB when a wire-reject frame (TLS[65512]) is active.
func xaRtActEmitMencDepthOnto(acc any) any {
	return xaAsm(acc, movRgs(11, 65512), testRr(11, 11), jcc("e", "rt_mev_depth_ok"), subRr(11, 4), cmpRi(11, 16384), jcc("a", "rt_act_err_msg"), label("rt_mev_depth_ok"))
}

// Emit message-encoder buffer primitives: rt_menc_reserve (doubling mmap growth), u8/u32/u64, and bulk rt_menc_bytes.
func xaRtActEmitMsgEncHelpersOnto(acc any) any {
	return xaAsm(acc, label("rt_menc_reserve"), movRm(0, 7, 8), addRr(0, 6), movRm(1, 7, 16), cmpRr(0, 1), jcc("be", "rt_mres_ok"), xaRtActEmitMresFixedChkOnto, push(5), movRr(5, 4), subRi(4, 32), movMr(5, -8, 7), movRm(2, 7, 0), movMr(5, -16, 2), movRm(8, 2, 8), xaRtActEmitMresPrecapOnto, label("rt_mres_grow"), xaRtActEmitMresGrowCapOnto, cmpRr(8, 0), jcc("b", "rt_mres_grow"), movMr(5, -24, 8), movRr(6, 8), movRi(0, 9), movRi(7, 0), movRi(2, 3), movRi(10, 34), movRi(8, -1), movRi(9, 0), xaRtActEmitMmapChkOnto, movMr(5, -32, 0), movRi(1, 0), movMr(0, 0, 1), movRm(2, 5, -24), movMr(0, 8, 2), movMr(0, 16, 1), leaRm(7, 0, 24), movRm(6, 5, -16), addRi(6, 24), movRm(8, 5, -8), movRm(1, 8, 8), call("rt_memcpy_fast"), movRm(7, 5, -16), call("rt_msg_free"), movRm(7, 5, -8), movRm(0, 5, -32), movMr(7, 0, 0), movRm(2, 5, -24), subRi(2, 24), movMr(7, 16, 2), movRr(4, 5), pop(5), label("rt_mres_ok"), ret(), label("rt_menc_u8"), push(7), push(6), movRi(6, 1), call("rt_menc_reserve"), pop(6), pop(7), movRm(8, 7, 0), movRm(9, 7, 8), addRi(8, 24), movXr8(8, 9, 6), addRi(9, 1), movMr(7, 8, 9), ret(), label("rt_menc_u32"), push(7), push(6), movRi(6, 4), call("rt_menc_reserve"), pop(6), pop(7), movRm(8, 7, 0), movRm(10, 7, 8), addRi(8, 24), addRr(8, 10), movRi(9, 0), movXr32(8, 9, 6), addRi(10, 4), movMr(7, 8, 10), ret(), label("rt_menc_u64"), push(7), push(6), movRi(6, 8), call("rt_menc_reserve"), pop(6), pop(7), movRm(8, 7, 0), movRm(10, 7, 8), addRi(8, 24), addRr(8, 10), movMr(8, 0, 6), addRi(10, 8), movMr(7, 8, 10), ret(), label("rt_menc_bytes"), cmpRi(2, 0), jcc("le", "rt_meb_done"), push(7), push(6), push(2), movRr(6, 2), call("rt_menc_reserve"), pop(1), pop(6), pop(8), movRm(7, 8, 0), movRm(9, 8, 8), addRi(7, 24), addRr(7, 9), addRr(9, 1), movMr(8, 8, 9), call("rt_memcpy_fast"), label("rt_meb_done"), ret())
}

// Emit rt_msg_encode and rt_menc_val: top-level binary serializer handling nil, fixnum, pair, symbol, and BigInt.
func xaRtActEmitMsgEncodeOnto(acc any) any {
	return xaAsm(acc, label("rt_msg_encode"), push(5), movRr(5, 4), subRi(4, 48), movMr(5, -8, 7), movMr(5, -24, 6), movRi(7, 0), call("rt_msg_alloc"), movMr(5, -48, 0), movRi(1, 0), movMr(5, -40, 1), movRm(2, 0, 8), subRi(2, 24), movMr(5, -32, 2), leaRm(7, 5, -48), movRm(6, 5, -8), call("rt_menc_val"), movRm(0, 5, -48), movRm(1, 5, -40), movMr(0, 16, 1), movRr(4, 5), pop(5), ret(), label("rt_menc_val"), call("rt_sb_stkchk"), xaRtActEmitMencDepthOnto, cmpRi(6, 7), jcc("ne", "rt_mev_chkfix"), movRi(6, 0), jmp("rt_menc_u8"), label("rt_mev_chkfix"), testRi(6, 7), jcc("ne", "rt_mev_tag"), push(7), sarRi(6, 3), push(6), movRi(6, 1), call("rt_menc_u8"), pop(6), pop(7), jmp("rt_menc_u64"), label("rt_mev_tag"), movRr(0, 6), andRi(0, 7), cmpRi(0, 1), jcc("e", "rt_mev_pair"), cmpRi(0, 2), jcc("e", "rt_mev_str"), cmpRi(0, 3), jcc("e", "rt_mev_sym"), cmpRi(0, 6), jcc("e", "rt_mev_big"), cmpRi(0, 5), jcc("e", "rt_mev_tag5"), cmpRi(0, 4), jcc("e", "rt_mev_clo"), jmp("rt_act_err_msg"), label("rt_mev_pair"), push(7), push(6), movRi(6, 5), call("rt_menc_u8"), movRm(8, 4, 0), movRm(7, 4, 8), movRm(6, 8, 7), call("rt_menc_val"), pop(8), pop(7), movRm(6, 8, 15), jmp("rt_menc_val"), label("rt_mev_sym"), movRm(8, 6, 5), push(7), push(8), movRi(6, 4), call("rt_menc_u8"), movRm(8, 4, 0), movRm(7, 4, 8), movRm(6, 8, 6), call("rt_menc_u32"), pop(8), pop(7), movRm(2, 8, 6), leaRm(6, 8, 14), jmp("rt_menc_bytes"), label("rt_mev_big"), push(7), push(6), movRi(6, 2), call("rt_menc_u8"), movRm(8, 4, 0), movRm(7, 4, 8), movRm(6, 8, 2), call("rt_menc_u64"), movRm(8, 4, 0), movRm(7, 4, 8), movRm(6, 8, 10), call("rt_menc_u32"), pop(8), pop(7), movRm(2, 8, 10), shlRi(2, 2), leaRm(6, 8, 18), jmp("rt_menc_bytes"))
}

// Dispatch extended tag-5 heap subtypes (f64, typed vectors, raw structs, string slices, futures) during message encoding.
func xaRtActEmitMevTag5ExtOnto(acc any) any {
	return xaAsm(acc, cmpRi(0, 216), jcc("e", "rt_mev_f64"), cmpRi(0, 136), jcc("e", "rt_mev_i64v"), cmpRi(0, 88), jcc("e", "rt_mev_f32v"), cmpRi(0, 184), jcc("e", "rt_mev_i32v"), cmpRi(0, 248), jcc("e", "rt_mev_u8v"), cmpRi(0, 120), jcc("e", "rt_mev_f64s"), cmpRi(0, 152), jcc("e", "rt_mev_i64s"), cmpRi(0, 56), jcc("e", "rt_mev_f64v"), cmpRi(0, 200), jcc("e", "rt_mev_slice"), cmpRi(0, 176), jcc("e", "rt_mev_future"), jmp("rt_act_err_msg"))
}

// Generate a binary message encoder for a packed typed vector (f32/i32/u8/f64) writing opcode, count, and raw bytes.
func xaRtActEmitMevPvecOnto(lbl any, opc any, shift any, acc any) any {
	buf := xaAsm(acc, label(lbl))
	buf_2 := xaAsm(buf, push(5))
	buf_3 := xaAsm(buf_2, movRr(5, 4))
	buf_4 := xaAsm(buf_3, subRi(4, 32))
	buf_5 := xaAsm(buf_4, movMr(5, -8, 7))
	buf_6 := xaAsm(buf_5, movMr(5, -16, 6))
	buf_7 := xaAsm(buf_6, movRm(1, 6, 3))
	buf_8 := xaAsm(buf_7, movMr(5, -24, 1))
	buf_9 := xaAsm(buf_8, movRi(6, opc))
	buf_10 := xaAsm(buf_9, call("rt_menc_u8"))
	buf_11 := xaAsm(buf_10, movRm(7, 5, -8))
	buf_12 := xaAsm(buf_11, movRm(6, 5, -24))
	buf_13 := xaAsm(buf_12, call("rt_menc_u32"))
	buf_14 := xaAsm(buf_13, movRm(7, 5, -8))
	buf_15 := xaAsm(buf_14, movRm(8, 5, -16))
	buf_16 := xaAsm(buf_15, leaRm(6, 8, 11))
	buf_17 := xaAsm(buf_16, movRm(2, 5, -24))
	return xaAsm(func() any { if (shift > 0) { return xaAsm(buf_17, shlRi(2, shift)) }; return buf_17 }(), call("rt_menc_bytes"), movRr(4, 5), pop(5), ret())
}

// Generate a binary message encoder for unboxed f64/i64 struct records (opcode, field count, descriptor, raw qwords).
func xaRtActEmitMevRawsOnto(lbl any, opc any, acc any) any {
	return xaAsm(acc, label(lbl), push(5), movRr(5, 4), subRi(4, 32), movMr(5, -8, 7), movMr(5, -16, 6), movRm(1, 6, -5), shrRi(1, 8), subRi(1, 16), shrRi(1, 3), movMr(5, -24, 1), movRi(6, opc), call("rt_menc_u8"), movRm(7, 5, -8), movRm(6, 5, -24), call("rt_menc_u32"), movRm(7, 5, -8), movRm(8, 5, -16), movRm(6, 8, 3), call("rt_menc_val"), movRm(7, 5, -8), movRm(8, 5, -16), leaRm(6, 8, 11), movRm(2, 5, -24), shlRi(2, 3), call("rt_menc_bytes"), movRr(4, 5), pop(5), ret())
}

// Emit message encoders for f64, i64/f64/f32/i32/u8 vectors, unboxed structs, and materialized string slices.
func xaRtActEmitMevExtraOnto(acc any) any {
	return xaAsm(acc, label("rt_mev_f64"), push(7), movRm(8, 6, 3), push(8), movRi(6, 11), call("rt_menc_u8"), pop(6), pop(7), jmp("rt_menc_u64"), label("rt_mev_i64v"), push(5), movRr(5, 4), subRi(4, 32), movMr(5, -8, 7), movMr(5, -16, 6), movRm(1, 6, 3), movMr(5, -24, 1), movRi(6, 12), call("rt_menc_u8"), movRm(7, 5, -8), movRm(6, 5, -24), call("rt_menc_u32"), movRm(7, 5, -8), movRm(8, 5, -16), leaRm(6, 8, 11), movRm(2, 5, -24), shlRi(2, 3), call("rt_menc_bytes"), movRr(4, 5), pop(5), ret(), xaRtActEmitMevRawsOnto("rt_mev_f64s", 13), xaRtActEmitMevPvecOnto("rt_mev_f32v", 16, 2), xaRtActEmitMevPvecOnto("rt_mev_i32v", 17, 2), xaRtActEmitMevPvecOnto("rt_mev_u8v", 18, 0), xaRtActEmitMevPvecOnto("rt_mev_f64v", 21, 3), xaRtActEmitMevRawsOnto("rt_mev_i64s", 14), label("rt_mev_slice"), push(7), push(6), movRi(6, 15), call("rt_menc_u8"), movRm(8, 4, 0), movRm(7, 4, 8), movRm(6, 8, 19), call("rt_menc_u32"), pop(8), pop(7), movRm(2, 8, 19), movRm(9, 8, 11), movRm(6, 8, 3), leaRm(6, 6, 14), addRr(6, 9), jmp("rt_menc_bytes"))
}

// Emit message encoders for strings (zero-copy refcounted mmap for >=4 KiB local binaries), PIDs, vectors, and HAMT maps.
func xaRtActEmitMsgEncAggOnto(acc any) any {
	return xaAsm(acc, label("rt_mev_str"), movRm(0, 7, 24), testRi(0, 1), jcc("ne", "rt_mev_str_copy"), movRm(1, 6, 6), cmpRi(1, 4096), jcc("b", "rt_mev_str_copy"), movRm(2, 6, -2), testRi(2, 128), jcc("e", "rt_mev_sbin_new"), movRi(1, 1), lockXaddMr(6, -10, 1), push(7), push(6), movRi(6, 10), call("rt_menc_u8"), pop(6), pop(7), jmp("rt_menc_u64"), label("rt_mev_sbin_new"), push(5), movRr(5, 4), subRi(4, 48), movMr(5, -8, 7), movMr(5, -16, 6), movMr(5, -24, 1), movRr(6, 1), xaRtActEmitSbinCapOnto, andRi(6, -4096), movMr(5, -32, 6), movRi(0, 9), movRi(7, 0), movRi(2, 3), movRi(10, 34), movRi(8, -1), movRi(9, 0), xaRtActEmitMmapChkOnto, movMr(5, -40, 0), movRm(1, 5, -32), movMr(0, 0, 1), movRi(1, 1), movMr(0, 8, 1), movRm(1, 5, -24), movRr(2, 1), addRi(2, 24), andRi(2, -8), shlRi(2, 8), orRi(2, 144), movMr(0, 16, 2), movMr(0, 24, 1), leaRm(7, 0, 32), movRm(6, 5, -16), addRi(6, 14), call("rt_memcpy_fast"), movRi(2, 0), movMr8(7, 0, 2), movRm(7, 5, -8), movRi(6, 10), call("rt_menc_u8"), movRm(7, 5, -8), movRm(6, 5, -40), addRi(6, 18), call("rt_menc_u64"), movRr(4, 5), pop(5), ret(), label("rt_mev_str_copy"), push(7), push(6), movRi(6, 3), call("rt_menc_u8"), movRm(8, 4, 0), movRm(7, 4, 8), movRm(6, 8, 6), call("rt_menc_u32"), pop(8), pop(7), movRm(2, 8, 6), leaRm(6, 8, 14), jmp("rt_menc_bytes"), label("rt_mev_tag5"), movRm(0, 6, -5), andRi(0, 248), cmpRi(0, 72), jcc("e", "rt_mev_pid"), cmpRi(0, 104), jcc("e", "rt_mev_vec"), cmpRi(0, 168), jcc("e", "rt_mev_map"), xaRtActEmitMevTag5ExtOnto, label("rt_mev_pid"), push(7), movRm(8, 6, 3), push(8), movRi(6, 8), call("rt_menc_u8"), pop(6), pop(7), jmp("rt_menc_u64"), label("rt_mev_vec"), push(5), movRr(5, 4), subRi(4, 32), movMr(5, -8, 7), movMr(5, -16, 6), movRm(1, 6, 3), movMr(5, -32, 1), movRi(0, 0), movMr(5, -24, 0), movRi(6, 6), call("rt_menc_u8"), movRm(7, 5, -8), movRm(6, 5, -32), call("rt_menc_u32"), label("rt_mev_vloop"), movRm(1, 5, -24), movRm(2, 5, -32), cmpRr(1, 2), jcc("ae", "rt_mev_vdone"), movRm(8, 5, -16), leaRm(8, 8, 11), movRx64(6, 8, 1), addRi(1, 1), movMr(5, -24, 1), movRm(7, 5, -8), call("rt_menc_val"), jmp("rt_mev_vloop"), label("rt_mev_vdone"), movRr(4, 5), pop(5), ret(), label("rt_mev_map"), push(7), push(6), movRi(6, 7), call("rt_menc_u8"), movRm(8, 4, 0), movRm(7, 4, 8), movRm(6, 8, 3), call("rt_menc_u32"), pop(8), pop(7), movRm(6, 8, 11), jmp("rt_menc_hnode"), label("rt_menc_hnode"), cmpRi(6, 7), jcc("e", "rt_mhn_ret"), movRr(0, 6), andRi(0, 7), cmpRi(0, 1), jcc("e", "rt_mhn_pair"), cmpRi(0, 5), jcc("ne", "rt_mhn_ret"), push(5), movRr(5, 4), subRi(4, 32), movMr(5, -8, 7), leaRm(8, 6, -5), movMr(5, -16, 8), movRm(1, 8, 0), shrRi(1, 8), movMr(5, -32, 1), movRi(0, 16), movMr(5, -24, 0), label("rt_mhn_loop"), movRm(0, 5, -24), movRm(1, 5, -32), cmpRr(0, 1), jcc("ae", "rt_mhn_done"), movRm(8, 5, -16), addRr(8, 0), movRm(6, 8, 0), addRi(0, 8), movMr(5, -24, 0), movRm(7, 5, -8), call("rt_menc_hnode"), jmp("rt_mhn_loop"), label("rt_mhn_done"), movRr(4, 5), pop(5), ret(), label("rt_mhn_pair"), push(7), movRm(8, 6, 15), push(8), movRm(6, 6, 7), call("rt_menc_val"), pop(6), pop(7), jmp("rt_menc_val"), label("rt_mhn_ret"), ret(), xaRtActEmitMevExtraOnto)
}

// Dispatch extended binary wire opcodes 11..21 (f64, typed vectors, raw structs, slice, future, closure) during decoding.
func xaRtActEmitMdvChkrestExtOnto(acc any) any {
	return xaAsm(acc, cmpRi(0, 11), jcc("e", "rt_mdec_f64"), cmpRi(0, 12), jcc("e", "rt_mdec_i64v"), cmpRi(0, 13), jcc("e", "rt_mdec_f64s"), cmpRi(0, 14), jcc("e", "rt_mdec_i64s"), cmpRi(0, 15), jcc("e", "rt_mdec_slice"), cmpRi(0, 16), jcc("e", "rt_mdec_f32v"), cmpRi(0, 17), jcc("e", "rt_mdec_i32v"), cmpRi(0, 18), jcc("e", "rt_mdec_u8v"), cmpRi(0, 19), jcc("e", "rt_mdec_future"), cmpRi(0, 20), jcc("e", "rt_mdec_clo"), cmpRi(0, 21), jcc("e", "rt_mdec_f64v"), jmp("rt_act_err_msg"))
}

// Generate a bounds-checked binary decoder allocating and copying a packed typed vector (f32/i32/u8/f64).
func xaRtActEmitMdecPvecOnto(lbl any, donelbl any, subtag any, maxn any, shift any, acc any) any {
	buf := xaAsm(acc, label(lbl))
	buf_2 := xaAsm(buf, leaRm(10, 8, 4))
	buf_3 := xaAsm(buf_2, cmpRr(10, 9))
	buf_4 := xaAsm(buf_3, jcc("a", "rt_act_err_msg"))
	buf_5 := xaAsm(buf_4, movRi(1, 0))
	buf_6 := xaAsm(buf_5, movRx32(6, 8, 1))
	buf_7 := xaAsm(buf_6, cmpRi(6, maxn))
	buf_8 := xaAsm(buf_7, jcc("a", "rt_act_err_msg"))
	buf_9 := xaAsm(buf_8, movRr(11, 6))
	return xaAsm(func() any { if (shift > 0) { return xaAsm(buf_9, shlRi(11, shift)) }; return buf_9 }(), leaRm(2, 11, 23), andRi(2, -8), cmpRi(2, 536870912), jcc("a", "rt_act_err_msg"), movRr(1, 9), subRr(1, 10), cmpRr(11, 1), jcc("a", "rt_act_err_msg"), movRr(1, 10), addRr(1, 11), movMr(7, 0, 1), xaRtProWith(3, 32), movMr(5, -40, 6), movMr(5, -48, 10), movMr(5, -56, 11), movMr(5, -64, 2), movRr(7, 2), call("rt_alloc"), movRm(2, 5, -64), shlRi(2, 8), orRi(2, subtag), movMr(0, 0, 2), movRm(1, 5, -40), movMr(0, 8, 1), movMr(5, -40, 0), movRm(1, 5, -56), cmpRi(1, 0), jcc("le", donelbl), movRm(2, 5, -64), addRr(2, 0), movRi(7, 0), movMr(2, -8, 7), leaRm(7, 0, 16), movRm(6, 5, -48), call("rt_memcpy_fast"), label(donelbl), movRm(0, 5, -40), addRi(0, 5), xaRtEpiOnto)
}

// Generate a depth- and bounds-checked decoder for unboxed f64/i64 struct records with descriptor write barrier.
func xaRtActEmitMdecRawsOnto(lbl any, pfx any, subtag any, acc any) any {
	return xaAsm(acc, label(lbl), leaRm(10, 8, 4), cmpRr(10, 9), jcc("a", "rt_act_err_msg"), movRi(1, 0), movRx32(2, 8, 1), cmpRi(2, 33554432), jcc("a", "rt_act_err_msg"), movRr(11, 2), shlRi(11, 3), movRr(1, 9), subRr(1, 10), cmpRr(11, 1), jcc("a", "rt_act_err_msg"), movMr(7, 0, 10), xaRtActEmitMdecProIncOnto(4, 40), movMr(5, -48, 7), movMr(5, -56, 2), call("rt_mdec_val"), movMr(5, -40, 0), movRm(7, 5, -48), movRm(8, 7, 0), movRm(9, 7, 8), cmpRr(8, 9), jcc("a", "rt_act_err_msg"), movRm(2, 5, -56), shlRi(2, 3), movRr(1, 9), subRr(1, 8), cmpRr(2, 1), jcc("a", "rt_act_err_msg"), movRr(10, 8), addRr(10, 2), movMr(7, 0, 10), movMr(5, -72, 8), movMr(5, -64, 2), leaRm(7, 2, 16), movMr(5, -80, 7), call("rt_alloc"), movRm(2, 5, -80), shlRi(2, 8), orRi(2, subtag), movMr(0, 0, 2), movRi(1, 7), movMr(0, 8, 1), movMr(5, -48, 0), movRm(1, 5, -64), cmpRi(1, 0), jcc("le", alCat(pfx, "_wb")), leaRm(7, 0, 16), movRm(6, 5, -72), call("rt_memcpy_fast"), label(alCat(pfx, "_wb")), movRm(0, 5, -48), leaRm(7, 0, 8), movRm(6, 5, -40), call("rt_rem_slot"), movRm(0, 5, -48), addRi(0, 5), xaRtActEmitMdecEpiDecOnto(alCat(pfx, "_d0")))
}

// Emit binary decoders for f64, typed vectors, unboxed structs, and string slices.
func xaRtActEmitMdecExtraOnto(acc any) any {
	return xaAsm(acc, label("rt_mdec_f64"), leaRm(10, 8, 8), cmpRr(10, 9), jcc("a", "rt_act_err_msg"), movRm(11, 8, 0), movMr(7, 0, 10), xaRtProWith(3, 16), movMr(5, -40, 11), movRi(7, 16), call("rt_alloc"), movRi(1, 4312), movMr(0, 0, 1), movRm(2, 5, -40), movMr(0, 8, 2), addRi(0, 5), xaRtEpiOnto, label("rt_mdec_i64v"), leaRm(10, 8, 4), cmpRr(10, 9), jcc("a", "rt_act_err_msg"), movRi(1, 0), movRx32(6, 8, 1), cmpRi(6, 33554432), jcc("a", "rt_act_err_msg"), movRr(11, 6), shlRi(11, 3), movRr(1, 9), subRr(1, 10), cmpRr(11, 1), jcc("a", "rt_act_err_msg"), movRr(1, 10), addRr(1, 11), movMr(7, 0, 1), xaRtProWith(3, 32), movMr(5, -40, 6), movMr(5, -48, 10), movMr(5, -56, 11), leaRm(7, 11, 16), movMr(5, -64, 7), call("rt_alloc"), movRm(2, 5, -64), shlRi(2, 8), orRi(2, 136), movMr(0, 0, 2), movRm(1, 5, -40), movMr(0, 8, 1), movMr(5, -40, 0), movRm(1, 5, -56), cmpRi(1, 0), jcc("le", "rt_mdi64v_done"), leaRm(7, 0, 16), movRm(6, 5, -48), call("rt_memcpy_fast"), label("rt_mdi64v_done"), movRm(0, 5, -40), addRi(0, 5), xaRtEpiOnto, xaRtActEmitMdecRawsOnto("rt_mdec_f64s", "rt_mdf64s", 120), xaRtActEmitMdecPvecOnto("rt_mdec_f32v", "rt_mdf32v_done", 88, 134217724, 2), xaRtActEmitMdecPvecOnto("rt_mdec_i32v", "rt_mdi32v_done", 184, 134217724, 2), xaRtActEmitMdecPvecOnto("rt_mdec_u8v", "rt_mdu8v_done", 248, 268435456, 0), xaRtActEmitMdecPvecOnto("rt_mdec_f64v", "rt_mdf64v_done", 56, 33554430, 3), xaRtActEmitMdecRawsOnto("rt_mdec_i64s", "rt_mdi64s", 152), label("rt_mdec_slice"), leaRm(10, 8, 4), cmpRr(10, 9), jcc("a", "rt_act_err_msg"), movRi(1, 0), movRx32(6, 8, 1), cmpRi(6, 67108864), jcc("a", "rt_act_err_msg"), movRr(11, 10), addRr(11, 6), cmpRr(11, 9), jcc("a", "rt_act_err_msg"), movMr(7, 0, 11), xaRtProWith(4, 24), movMr(5, -48, 6), movRr(7, 10), call("rt_str_from_buf"), movMr(5, -40, 0), movRi(7, 32), call("rt_alloc"), movRi(1, 8392), movMr(0, 0, 1), movRi(1, 0), movMr(0, 16, 1), movRm(2, 5, -48), movMr(0, 24, 2), movMr(5, -48, 0), leaRm(7, 0, 8), movRm(6, 5, -40), call("rt_rem_slot"), movRm(0, 5, -48), addRi(0, 5), xaRtEpiOnto)
}

// Enforce a 16 KiB stack-depth guard during untrusted wire decoding (when TLS[65512] is non-zero).
func xaRtActEmitMdecDepthOnto(acc any) any {
	return xaAsm(acc, movRgs(8, 65512), testRr(8, 8), jcc("e", "rt_mdec_depth_ok"), subRr(8, 4), cmpRi(8, 16384), jcc("a", "rt_act_err_msg"), label("rt_mdec_depth_ok"))
}

// Emit rt_msg_decode and rt_mdec_val: decode binary messages with trailing-byte check and clean remote-reject unwinding.
func xaRtActEmitMsgDecodeOnto(acc any) any {
	return xaAsm(acc, label("rt_msg_decode"), xaRtProWith(3, 16), leaRm(8, 7, 24), xaRtActEmitMdecHdrOnto, cmpRi(1, 0), jcc("e", "rt_mdec_cursor"), movGsr(65512, 5), label("rt_mdec_cursor"), addRr(9, 8), movMr(5, -48, 8), movMr(5, -40, 9), leaRm(7, 5, -48), call("rt_mdec_val"), movRgs(1, 65512), cmpRi(1, 0), jcc("e", "rt_mdec_finish"), movRm(1, 5, -48), movRm(2, 5, -40), cmpRr(1, 2), jcc("ne", "rt_mdec_remote_reject"), label("rt_mdec_finish"), movRi(2, 1), jmp("rt_mdec_clear"), label("rt_mdec_remote_reject"), movRgs(5, 65512), movRi(0, 7), movRi(2, 0), label("rt_mdec_clear"), movRi(1, 0), movGsr(456, 1), movGsr(464, 1), movGsr(65512, 1), xaRtEpiOnto, label("rt_mdec_val"), xaRtActEmitMdecDepthOnto, movRm(8, 7, 0), movRm(9, 7, 8), cmpRr(8, 9), jcc("ae", "rt_act_err_msg"), movzxRm8(0, 8, 0), addRi(8, 1), movMr(7, 0, 8), cmpRi(0, 0), jcc("e", "rt_act_ret_nil"), cmpRi(0, 1), jcc("ne", "rt_mdv_chk10"), leaRm(10, 8, 8), cmpRr(10, 9), jcc("a", "rt_act_err_msg"), movRm(0, 8, 0), movMr(7, 0, 10), shlRi(0, 3), ret(), label("rt_mdv_chk10"), cmpRi(0, 10), xaRtActEmitMdvChk10RemOnto, leaRm(10, 8, 8), cmpRr(10, 9), jcc("a", "rt_act_err_msg"), movRm(0, 8, 0), movMr(7, 0, 10), ret(), label("rt_mdv_chk3"), cmpRi(0, 3), jcc("ne", "rt_mdv_chk4"), leaRm(10, 8, 4), cmpRr(10, 9), jcc("a", "rt_act_err_msg"), movRi(1, 0), movRx32(6, 8, 1), movRr(11, 10), addRr(11, 6), cmpRr(11, 9), jcc("a", "rt_act_err_msg"), movMr(7, 0, 11), movRr(7, 10), jmp("rt_str_from_buf"), label("rt_mdv_chk4"), cmpRi(0, 4), jcc("ne", "rt_mdv_chkrest"), leaRm(10, 8, 4), cmpRr(10, 9), jcc("a", "rt_act_err_msg"), movRi(1, 0), movRx32(6, 8, 1), movRr(11, 10), addRr(11, 6), cmpRr(11, 9), jcc("a", "rt_act_err_msg"), movMr(7, 0, 11), movRr(7, 10), jmp("rt_intern_buf"), label("rt_mdv_chkrest"), cmpRi(0, 5), jcc("e", "rt_mdec_pair"), cmpRi(0, 6), jcc("e", "rt_mdec_vec"), cmpRi(0, 7), jcc("e", "rt_mdec_map"), cmpRi(0, 8), jcc("e", "rt_mdec_pid"), cmpRi(0, 2), jcc("e", "rt_mdec_big"), xaRtActEmitMdvChkrestExtOnto, xaRtActEmitMdecExtraOnto)
}

// Emit binary decoders for PIDs, canonical BigInts, iterative pair/list chains, GC-barriered vectors, and HAMT maps.
func xaRtActEmitMsgDecAggOnto(acc any) any {
	return xaAsm(acc, label("rt_mdec_pid"), leaRm(10, 8, 8), cmpRr(10, 9), jcc("a", "rt_act_err_msg"), movRm(11, 8, 0), movMr(7, 0, 10), xaRtProWith(3, 16), movMr(5, -40, 11), movRi(7, 16), call("rt_alloc"), movRi(1, 4168), movMr(0, 0, 1), movRm(2, 5, -40), movMr(0, 8, 2), addRi(0, 5), xaRtEpiOnto, label("rt_mdec_big"), leaRm(10, 8, 12), cmpRr(10, 9), jcc("a", "rt_act_err_msg"), xaRtProWith(3, 48), xaRtActEmitMdbSignChkOnto, movMr(5, -40, 0), movRi(1, 2), xaRtActEmitMdbNlimbsChkOnto, movMr(5, -48, 2), movRr(11, 2), shlRi(11, 2), movMr(5, -56, 11), movMr(5, -72, 10), addRr(10, 11), cmpRr(10, 9), xaRtActEmitMdbToplimbChkOnto, movMr(7, 0, 10), movRr(7, 11), addRi(7, 31), andRi(7, -8), movMr(5, -64, 7), call("rt_alloc"), movRm(2, 5, -64), movRr(8, 2), shlRi(8, 8), orRi(8, 48), movMr(0, 0, 8), movRm(8, 5, -40), movMr(0, 8, 8), movRm(8, 5, -48), movMr(0, 16, 8), cmpRi(2, 24), jcc("be", "rt_mdb_cp"), movRr(9, 0), addRr(9, 2), movRi(8, 0), movMr(9, -8, 8), label("rt_mdb_cp"), leaRm(7, 0, 24), movRm(6, 5, -72), movRm(1, 5, -56), call("rt_memcpy_fast"), xaRtActEmitMdbNormOnto, xaRtEpiOnto, label("rt_mdec_pair"), xaRtActEmitMdecProIncOnto(5, 16), movMr(5, -56, 7), label("rt_mdp_loop"), movRm(7, 5, -56), call("rt_mdec_val"), movRr(7, 0), movRm(6, 5, -40), call("rt_b_cons"), movMr(5, -40, 0), movRm(7, 5, -56), movRm(8, 7, 0), movRm(9, 7, 8), cmpRr(8, 9), jcc("ae", "rt_act_err_msg"), movzxRm8(0, 8, 0), cmpRi(0, 5), jcc("ne", "rt_mdp_tail"), addRi(8, 1), movMr(7, 0, 8), jmp("rt_mdp_loop"), label("rt_mdp_tail"), call("rt_mdec_val"), movMr(5, -48, 0), label("rt_mdp_unw"), movRm(8, 5, -40), cmpRi(8, 7), jcc("e", "rt_mdp_done"), movRm(7, 8, 7), movRm(9, 8, 15), movMr(5, -40, 9), movRm(6, 5, -48), call("rt_b_cons"), movMr(5, -48, 0), jmp("rt_mdp_unw"), label("rt_mdp_done"), movRm(0, 5, -48), xaRtActEmitMdecEpiDecOnto("rt_mdp_d0"), label("rt_mdec_vec"), leaRm(10, 8, 4), cmpRr(10, 9), jcc("a", "rt_act_err_msg"), movRi(1, 0), xaRtActEmitMdvecCntChkOnto, movMr(7, 0, 10), xaRtActEmitMdecProIncOnto(4, 32), movMr(5, -48, 7), movMr(5, -56, 2), movMr(5, -64, 2), label("rt_mdvec_rd"), movRm(1, 5, -64), cmpRi(1, 0), jcc("le", "rt_mdvec_al"), subRi(1, 1), movMr(5, -64, 1), movRm(7, 5, -48), call("rt_mdec_val"), movRr(7, 0), movRm(6, 5, -40), call("rt_b_cons"), movMr(5, -40, 0), jmp("rt_mdvec_rd"), label("rt_mdvec_al"), movRm(7, 5, -56), shlRi(7, 3), addRi(7, 16), movMr(5, -72, 7), call("rt_alloc"), movRm(2, 5, -72), shlRi(2, 8), orRi(2, 104), movMr(0, 0, 2), movRm(1, 5, -56), movMr(0, 8, 1), movRm(8, 5, -40), leaRm(9, 0, 16), label("rt_mdvec_fl"), cmpRi(1, 0), jcc("le", "rt_mdvec_wb"), subRi(1, 1), movRm(2, 8, 7), movXr64(9, 1, 2), movRm(8, 8, 15), jmp("rt_mdvec_fl"), label("rt_mdvec_wb"), movRgs(8, 16), cmpRr(0, 8), jcc("b", "rt_mdvec_ten"), movRgs(8, 24), cmpRr(0, 8), jcc("b", "rt_mdvec_ret"), label("rt_mdvec_ten"), push(0), movRm(1, 0, 8), leaRm(8, 0, 16), shlRi(1, 3), addRr(1, 8), label("rt_mdvec_wbl"), cmpRr(8, 1), jcc("ae", "rt_mdvec_wbp"), push(8), push(1), movRr(7, 8), movRm(6, 8, 0), call("rt_rem_slot"), pop(1), pop(8), addRi(8, 8), jmp("rt_mdvec_wbl"), label("rt_mdvec_wbp"), pop(0), label("rt_mdvec_ret"), addRi(0, 5), xaRtActEmitMdecEpiDecOnto("rt_mdv_d0"), label("rt_mdec_map"), leaRm(10, 8, 4), cmpRr(10, 9), jcc("a", "rt_act_err_msg"), movRi(1, 0), xaRtActEmitMdmapCntChkOnto, movMr(7, 0, 10), xaRtActEmitMdecProIncOnto(5, 16), movMr(5, -56, 7), movMr(5, -64, 2), movRrip(0, "rt_val_empty_map"), movMr(5, -40, 0), label("rt_mdmap_loop"), movRm(1, 5, -64), cmpRi(1, 0), jcc("le", "rt_mdmap_done"), subRi(1, 1), movMr(5, -64, 1), movRm(7, 5, -56), call("rt_mdec_val"), movMr(5, -48, 0), movRm(7, 5, -56), call("rt_mdec_val"), movRr(2, 0), movRm(7, 5, -40), movRm(6, 5, -48), call("rt_b_map_put"), movMr(5, -40, 0), jmp("rt_mdmap_loop"), label("rt_mdmap_done"), movRm(0, 5, -40), xaRtActEmitMdecEpiDecOnto("rt_mdm_d0"))
}

// Emit actor mailbox primitives: lazy self-registration, PID table lookup, lock-free MPSC push+futex wake, and LIFO-to-FIFO drain.
func xaRtActEmitMailboxOnto(acc any) any {
	return xaAsm(acc, label("rt_actor_ensure_self"), movRgs(0, 264), cmpRi(0, 0), jcc("ne", "rt_aes_ret"), push(5), movRr(5, 4), subRi(4, 16), movRi(7, 96), call("rt_perm_alloc"), movMr(5, -8, 0), movRi(1, 0), movRi(2, 0), label("rt_aes_zloop"), cmpRi(1, 12), jcc("ae", "rt_aes_zdone"), movXr64(0, 1, 2), addRi(1, 1), jmp("rt_aes_zloop"), label("rt_aes_zdone"), movRgs(1, 8), movRr32(1, 1), movMr(0, 0, 1), movRi(2, 1), movMr(0, 40, 2), leaRip(7, "rt_actor_lock"), call("rt_act_spin_lock"), movRm(0, 5, -8), movRm(1, 0, 0), andRi(1, 1023), leaRip(8, "xa_bss_base"), addRi(8, 35840), movRx64(2, 8, 1), movMr(0, 8, 2), movXr64(8, 1, 0), leaRip(7, "rt_actor_lock"), call("rt_act_spin_unlock"), movRm(0, 5, -8), movGsr(264, 0), movRr(4, 5), pop(5), label("rt_aes_ret"), ret(), label("rt_actor_lookup"), movRr32(10, 7), leaRip(7, "rt_actor_lock"), call("rt_act_spin_lock"), movRr(1, 10), andRi(1, 1023), leaRip(8, "xa_bss_base"), addRi(8, 35840), movRx64(0, 8, 1), label("rt_alk_loop"), cmpRi(0, 0), jcc("e", "rt_alk_done"), movRm(2, 0, 0), cmpRr(2, 10), jcc("e", "rt_alk_done"), movRm(0, 0, 8), jmp("rt_alk_loop"), label("rt_alk_done"), leaRip(7, "rt_actor_lock"), call("rt_act_spin_unlock"), ret(), label("rt_actor_push_msg"), label("rt_apm_retry"), movRm(0, 7, 16), movMr(6, 0, 0), lockCmpxchgMr(7, 16, 6), jcc("ne", "rt_apm_retry"), movRi(1, 1), lockXaddMr(7, 32, 1), leaRm(7, 7, 32), movRi(6, 129), movRi(2, 1), movRi(10, 0), movRi(8, 0), movRi(9, 0), movRi(0, 202), syscall(), ret(), label("rt_actor_drain_lifo"), movRi(1, 0), lockXchgMr(7, 16, 1), cmpRi(1, 0), jcc("e", "rt_adl_empty"), movRi(0, 0), label("rt_adl_rev"), movRm(2, 1, 0), movMr(1, 0, 0), movRr(0, 1), movRr(1, 2), cmpRi(1, 0), jcc("ne", "rt_adl_rev"), movMr(7, 24, 0), ret(), label("rt_adl_empty"), movRi(0, 0), ret())
}

// Emit rt_act_check_no_cell (forbid mutable cells across actors) and rt_act_freeze_clo (copy closure graph to permanent heap).
func xaRtActEmitSpawnFreezeOnto(acc any) any {
	return xaAsm(acc, label("rt_act_check_no_cell"), call("rt_sb_stkchk"), testRi(7, 7), jcc("e", "rt_cnc_ok"), cmpRi(7, 7), jcc("e", "rt_cnc_ok"), movRr(0, 7), andRi(0, 7), cmpRi(0, 1), jcc("e", "rt_cnc_pair"), cmpRi(0, 5), jcc("e", "rt_cnc_tag5"), cmpRi(0, 4), jcc("e", "rt_cnc_clo"), ret(), label("rt_cnc_pair"), push(7), movRm(7, 7, 7), call("rt_act_check_no_cell"), pop(7), movRm(7, 7, 15), jmp("rt_act_check_no_cell"), label("rt_cnc_tag5"), movRm(0, 7, -5), movRr(1, 0), andRi(1, 248), cmpRi(1, 40), jcc("e", "rt_act_err_msg"), cmpRi(1, 168), jcc("ne", "rt_cnc_chkvh"), movRm(7, 7, 11), jmp("rt_act_check_no_cell"), label("rt_cnc_chkvh"), cmpRi(1, 104), jcc("e", "rt_cnc_slots"), cmpRi(1, 232), jcc("ne", "rt_cnc_ok"), label("rt_cnc_slots"), shrRi(0, 8), leaRm(8, 7, -5), push(5), movRr(5, 4), subRi(4, 32), movMr(5, -8, 8), movMr(5, -16, 0), movRi(2, 16), movMr(5, -24, 2), label("rt_cnc_sloop"), movRm(2, 5, -24), movRm(1, 5, -16), cmpRr(2, 1), jcc("ae", "rt_cnc_sdone"), movRm(8, 5, -8), addRr(8, 2), movRm(7, 8, 0), addRi(2, 8), movMr(5, -24, 2), call("rt_act_check_no_cell"), jmp("rt_cnc_sloop"), label("rt_cnc_sdone"), movRr(4, 5), pop(5), ret(), label("rt_cnc_clo"), leaRm(8, 7, -4), movRm(0, 8, 24), cmpRi(0, 0), jcc("le", "rt_cnc_ok"), shlRi(0, 3), addRi(0, 40), push(5), movRr(5, 4), subRi(4, 32), movMr(5, -8, 8), movMr(5, -16, 0), movRi(2, 40), movMr(5, -24, 2), jmp("rt_cnc_sloop"), label("rt_cnc_ok"), ret(), label("rt_act_freeze_clo"), movRr(0, 7), leaRm(6, 7, -4), movRgs(8, 16), cmpRr(6, 8), jcc("b", "rt_fcl_chkold"), movRgs(8, 24), cmpRr(6, 8), jcc("b", "rt_fcl_do"), label("rt_fcl_chkold"), movRgs(8, 40), cmpRr(6, 8), jcc("b", "rt_fcl_ret"), movRgs(8, 48), cmpRr(6, 8), jcc("ae", "rt_fcl_ret"), label("rt_fcl_do"), call("rt_sb_stkchk"), push(5), movRr(5, 4), subRi(4, 32), movMr(5, -8, 6), movRm(1, 6, 24), movMr(5, -24, 1), movRr(7, 1), shlRi(7, 3), addRi(7, 40), push(7), call("rt_perm_alloc"), pop(2), movMr(5, -16, 0), shlRi(2, 8), orRi(2, 32), movMr(0, 0, 2), movRm(8, 5, -8), movRm(1, 8, 8), movMr(0, 8, 1), movRm(1, 8, 16), movMr(0, 16, 1), movRm(1, 5, -24), movMr(0, 24, 1), movRi(1, 7), movMr(0, 32, 1), movRi(1, 0), movMr(5, -32, 1), label("rt_fcl_eloop"), movRm(1, 5, -32), movRm(2, 5, -24), cmpRr(1, 2), jcc("ae", "rt_fcl_edone"), movRm(8, 5, -8), leaRm(8, 8, 40), movRx64(7, 8, 1), push(7), call("rt_act_check_no_cell"), pop(7), movRr(0, 7), andRi(0, 7), cmpRi(0, 4), jcc("e", "rt_fcl_eclo"), call("rt_freeze_val"), jmp("rt_fcl_estore"), label("rt_fcl_eclo"), call("rt_act_freeze_clo"), label("rt_fcl_estore"), movRm(9, 5, -16), leaRm(9, 9, 40), movRm(1, 5, -32), movXr64(9, 1, 0), addRi(1, 1), movMr(5, -32, 1), jmp("rt_fcl_eloop"), label("rt_fcl_edone"), movRm(0, 5, -16), addRi(0, 4), movRr(4, 5), pop(5), label("rt_fcl_ret"), ret())
}

// Transfer only private heap objects. The temporary map has one memo slot
// per aligned source address. Copies are appended to a contiguous heap and
// scanned iteratively, so shared edges resolve to one copy.
func xaRtActEmitCaptureOpenOnto(acc any) any {
	return xaAsm(acc, label("rt_act_copy_capture"), movRr(0, 7), movRi(2, 0), leaRm(1, 7, -4), movRgs(8, 16), cmpRr(1, 8), jcc("b", "rt_acp_test_old"), cmpRr(1, 12), jcc("b", "rt_acp_open"), label("rt_acp_test_old"), movRgs(8, 40), cmpRr(1, 8), jcc("b", "rt_acp_static"), movRgs(8, 56), cmpRr(1, 8), jcc("b", "rt_acp_open"), label("rt_acp_static"), ret(), label("rt_acp_open"), push(5), movRr(5, 4), subRi(4, 80), movMr(5, -8, 7), movRr(0, 12), movRgs(1, 16), subRr(0, 1), movMr(5, -24, 0), movRgs(1, 56), movRgs(2, 40), subRr(1, 2), addRr(0, 1), addRi(0, 4095), andRi(0, -4096), movMr(5, -16, 0), movRr(6, 0), shlRi(6, 1), movRi(7, 0), movRi(2, 3), movRi(10, 34), movRi(8, -1), movRi(9, 0), movRi(0, 9), syscall(), cmpRi(0, 0), jcc("l", "rt_acp_mmap_fail"), movMr(5, -32, 0), movMr(5, -40, 0), movMr(5, -64, 0), movRm(1, 5, -16), addRr(1, 0), movMr(5, -48, 1), movRm(7, 5, -8), call("rt_acp_value"), movMr(5, -56, 0))
}

// Iteratively Cheney-scan copied heap objects in the spawn capture buffer, rewriting internal pointers and clearing closure caches.
func xaRtActEmitCaptureScanOnto(acc any) any {
	return xaAsm(acc, label("rt_acp_scan"), movRm(8, 5, -64), movRm(9, 5, -40), cmpRr(8, 9), jcc("ae", "rt_acp_done"), movRm(0, 8, 0), movRr(1, 0), shrRi(1, 8), addRr(1, 8), movMr(5, -64, 1), movMr(5, -80, 1), andRi(0, 248), cmpRi(0, 8), jcc("e", "rt_acp_scan8"), xaRtEmitSlot8BranchesOnto("rt_acp_scan1"), cmpRi(0, 32), jcc("e", "rt_acp_scan_clo"), cmpRi(0, 104), jcc("e", "rt_acp_scan_vec"), cmpRi(0, 168), jcc("e", "rt_acp_scan16"), cmpRi(0, 232), jcc("e", "rt_acp_scan16_all"), jmp("rt_acp_scan"), label("rt_acp_scan_clo"), movRi(0, 7), movMr(8, 32, 0), addRi(8, 40), jmp("rt_acp_scan_start"), label("rt_acp_scan_vec"), movRm(1, 8, 8), shlRi(1, 3), leaRm(0, 8, 16), addRr(1, 0), movMr(5, -80, 1), movRr(8, 0), jmp("rt_acp_scan_start"), label("rt_acp_scan8"), addRi(8, 8), jmp("rt_acp_scan_start"), label("rt_acp_scan1"), addRi(8, 8), jmp("rt_acp_scan_single"), label("rt_acp_scan16_all"), addRi(8, 16), jmp("rt_acp_scan_start"), label("rt_acp_scan16"), addRi(8, 16), label("rt_acp_scan_single"), leaRm(0, 8, 8), movMr(5, -80, 0), label("rt_acp_scan_start"), movMr(5, -72, 8), label("rt_acp_slots"), movRm(8, 5, -72), movRm(9, 5, -80), cmpRr(8, 9), jcc("ae", "rt_acp_scan"), movRm(7, 8, 0), call("rt_acp_value"), movRm(8, 5, -72), movMr(8, 0, 0), addRi(8, 8), movMr(5, -72, 8), jmp("rt_acp_slots"))
}

// Copy one private young/old heap object into the spawn capture buffer via memo table, rejecting cells and marking shared futures.
func xaRtActEmitCaptureValueOnto(acc any) any {
	return xaAsm(acc, label("rt_acp_value"), movRr(0, 7), movRr(1, 7), andRi(1, 7), jcc("e", "rt_acp_value_return"), cmpRi(1, 7), jcc("e", "rt_acp_value_return"), movRr(6, 7), andRi(6, -8), movRgs(8, 16), cmpRr(6, 8), jcc("b", "rt_acp_value_old"), cmpRr(6, 12), jcc("b", "rt_acp_memo"), label("rt_acp_value_old"), movRgs(8, 40), cmpRr(6, 8), jcc("b", "rt_acp_value_return"), movRgs(9, 56), cmpRr(6, 9), jcc("ae", "rt_acp_value_return"), movRm(9, 5, -24), subRr(8, 9), label("rt_acp_memo"), movRm(9, 5, -48), addRr(9, 6), subRr(9, 8), movRm(0, 9, 0), testRr(0, 0), jcc("ne", "rt_acp_value_return"), movRm(2, 6, 0), movRr(8, 2), andRi(8, 248), cmpRi(8, 40), jcc("e", "rt_acp_cell"), cmpRi(8, 176), jcc("ne", "rt_acp_nofut"), movRm(8, 6, 16), cmpRi(8, 1), jcc("be", "rt_acp_nofut"), movRi(10, 1), movMr(8, 56, 10), label("rt_acp_nofut"), movRm(0, 5, -40), orRr(1, 0), movMr(9, 0, 1), movRr(7, 0), movRr(1, 2), shrRi(1, 11), repMovsq(), movMr(5, -40, 7), movRm(0, 9, 0), label("rt_acp_value_return"), ret())
}

// Trim unused pages and the memo half of the capture mmap, returning copied root and old-space bounds (or unmapping on error).
func xaRtActEmitCaptureCloseOnto(acc any) any {
	return xaAsm(acc, label("rt_acp_done"), movRm(7, 5, -40), addRi(7, 4095), andRi(7, -4096), movMr(5, -8, 7), movRm(6, 5, -48), movRm(1, 5, -16), addRr(6, 1), subRr(6, 7), movRi(0, 11), syscall(), movRm(0, 5, -56), movRm(2, 5, -32), movRm(8, 5, -40), movRm(9, 5, -8), jmp("rt_acp_return"), label("rt_acp_cell"), movRm(7, 5, -32), movRm(6, 5, -16), shlRi(6, 1), movRi(0, 11), syscall(), movRi(2, 1), jmp("rt_acp_fail"), label("rt_acp_mmap_fail"), movRi(2, 0), label("rt_acp_fail"), movRi(0, 0), label("rt_acp_return"), movRr(4, 5), pop(5), ret())
}

// Assemble the 4-part Cheney capture copier transferring an actor closure's private heap graph to the child.
func xaRtActEmitCopyCaptureOnto(acc any) any {
	__th_1 := acc
	__th_2 := xaRtActEmitCaptureOpenOnto(__th_1)
	__th_3 := xaRtActEmitCaptureScanOnto(__th_2)
	__th_4 := xaRtActEmitCaptureValueOnto(__th_3)
	return xaRtActEmitCaptureCloseOnto(__th_4)
}

// Emit rt_xfer_pack's entry (rdi = value): build the frame, the inline buffer and memo table, and copy the root.
func xaRtActEmitXferPackOpenOnto(acc any) any {
	return xaAsm(acc, label("rt_xfer_pack"), push(5), movRr(5, 4), subRi(4, 5296), movRi(0, 0), movMr(5, -8, 0), movMr(5, -16, 7), leaRm(1, 5, -4272), movMr(5, -24, 1), movRi(1, 4096), movMr(5, -32, 1), movMr(5, -40, 0), leaRm(1, 5, -5296), movMr(5, -48, 1), movRi(1, 64), movMr(5, -56, 1), movMr(5, -64, 0), movMr(5, -72, 0), movMr(5, -80, 0), movMr(5, -88, 0), movMr(5, -96, 0), movRm(8, 5, -48), movRi(1, 0), label("rt_xf_hz"), cmpRi(1, 64), jcc("ae", "rt_xf_hzd"), movRr(2, 1), shlRi(2, 4), addRr(2, 8), movMr(2, 0, 0), addRi(1, 1), jmp("rt_xf_hz"), label("rt_xf_hzd"), movRm(7, 5, -16), call("rt_xf_val"), movMr(5, -16, 0), movRm(1, 5, -80), cmpRi(1, 0), jcc("ne", "rt_xf_fail"))
}

// Emit the iterative Cheney scan: walk copied objects in image order and translate each pointer field in place.
func xaRtActEmitXferPackScanOnto(acc any) any {
	return xaAsm(acc, label("rt_xf_scan"), movRm(1, 5, -72), movRm(2, 5, -40), cmpRr(1, 2), jcc("ae", "rt_xf_done"), movRm(8, 5, -24), addRi(8, 48), addRr(8, 1), movRm(0, 8, 0), movRr(9, 0), shrRi(9, 8), addRr(9, 1), movMr(5, -120, 9), andRi(0, 248), call("rt_xf_fields"), movMr(5, -104, 1), movMr(5, -112, 2), label("rt_xf_s_loop"), movRm(1, 5, -104), movRm(2, 5, -112), cmpRr(1, 2), jcc("ae", "rt_xf_s_next"), movRm(8, 5, -24), addRi(8, 48), movRm(9, 5, -72), addRr(8, 9), addRr(8, 1), movRm(7, 8, 0), call("rt_xf_val"), movRm(1, 5, -80), cmpRi(1, 0), jcc("ne", "rt_xf_fail"), movRm(8, 5, -24), addRi(8, 48), movRm(9, 5, -72), addRr(8, 9), movRm(1, 5, -104), addRr(8, 1), movMr(8, 0, 0), addRi(1, 8), movMr(5, -104, 1), jmp("rt_xf_s_loop"), label("rt_xf_s_next"), movRm(1, 5, -120), movMr(5, -72, 1), jmp("rt_xf_scan"))
}

// Emit rt_xf_fields (r8 = object, rax = header subtag): rcx/rdx = [start, end) byte offsets of its GC pointer fields
// (rt_gc's Cheney-scan layout) clamped to the object size, both 0 for pointer-free objects; clobbers rax only.
func xaRtActEmitXferFieldsOnto(acc any) any {
	return xaAsm(acc, label("rt_xf_fields"), movRi(1, 0), movRi(2, 0), cmpRi(0, 8), jcc("e", "rt_xf_fd_pair"), cmpRi(0, 32), jcc("e", "rt_xf_fd_clo"), cmpRi(0, 104), jcc("e", "rt_xf_fd_vec"), cmpRi(0, 168), jcc("e", "rt_xf_fd_s16"), cmpRi(0, 232), jcc("e", "rt_xf_fd_hn"), xaRtEmitSlot8BranchesOnto("rt_xf_fd_s8"), ret(), label("rt_xf_fd_pair"), movRi(1, 8), movRi(2, 24), jmp("rt_xf_fd_clamp"), label("rt_xf_fd_s8"), movRi(1, 8), movRi(2, 16), jmp("rt_xf_fd_clamp"), label("rt_xf_fd_s16"), movRi(1, 16), movRi(2, 24), jmp("rt_xf_fd_clamp"), label("rt_xf_fd_hn"), movRi(1, 16), movRm(2, 8, 0), shrRi(2, 8), jmp("rt_xf_fd_clamp"), label("rt_xf_fd_vec"), movRi(1, 16), movRm(2, 8, 8), shlRi(2, 3), addRi(2, 16), jmp("rt_xf_fd_clamp"), label("rt_xf_fd_clo"), movRi(1, 32), movRm(2, 8, 24), addRi(2, 1), shlRi(2, 3), addRi(2, 32), label("rt_xf_fd_clamp"), movRm(0, 8, 0), shrRi(0, 8), cmpRr(2, 0), jcc("be", "rt_xf_fd_ret"), movRr(2, 0), label("rt_xf_fd_ret"), ret())
}

// Emit rt_xf_val (rdi = value): immediates, symbols and shared binaries pass through; any other heap object is
// looked up in the memo table and copied into the image once, returning its relocatable reference (0 + status).
func xaRtActEmitXferValOnto(acc any) any {
	return xaAsm(acc, label("rt_xf_val"), movRr(0, 7), movRr(1, 7), andRi(1, 7), jcc("e", "rt_xf_v_ret"), cmpRi(1, 7), jcc("e", "rt_xf_v_ret"), cmpRi(1, 3), jcc("e", "rt_xf_v_ret"), movRr(6, 7), andRi(6, -8), movRm(2, 6, 0), andRi(2, 248), cmpRi(2, 40), jcc("e", "rt_xf_v_cell"), cmpRi(2, 144), jcc("ne", "rt_xf_v_heap"), cmpRi(1, 2), jcc("e", "rt_xf_v_ret"), label("rt_xf_v_heap"), movMr(5, -128, 7), label("rt_xf_v_probe0"), movRm(6, 5, -128), andRi(6, -8), movRr(9, 6), shrRi(9, 3), movRi(10, -7046029254386353131), imulRr(9, 10), shrRi(9, 32), movRm(10, 5, -56), subRi(10, 1), andRr(9, 10), movRm(11, 5, -48), label("rt_xf_v_probe"), movRr(2, 9), shlRi(2, 4), addRr(2, 11), movRm(0, 2, 0), cmpRi(0, 0), jcc("e", "rt_xf_v_miss"), cmpRr(0, 6), jcc("e", "rt_xf_v_hit"), addRi(9, 1), andRr(9, 10), jmp("rt_xf_v_probe"), label("rt_xf_v_hit"), movRm(0, 2, 8), ret(), label("rt_xf_v_miss"), movRm(0, 5, -64), addRi(0, 1), shlRi(0, 1), movRm(1, 5, -56), cmpRr(0, 1), jcc("be", "rt_xf_v_room"), call("rt_xf_htgrow"), movRm(1, 5, -80), cmpRi(1, 0), jcc("ne", "rt_xf_v_err"), jmp("rt_xf_v_probe0"), label("rt_xf_v_cell"), movRi(1, 1), movMr(5, -80, 1), label("rt_xf_v_err"), movRi(0, 0), label("rt_xf_v_ret"), ret(), xaRtActEmitXferCopyOnto)
}

// Emit the copy half of rt_xf_val: reserve image space, copy the object, record source -> reference in the memo
// table, and mark a copied future's block shared so neither future object frees it after a force.
func xaRtActEmitXferCopyOnto(acc any) any {
	return xaAsm(acc, label("rt_xf_v_room"), movMr(5, -136, 2), movRm(6, 5, -128), andRi(6, -8), movRm(1, 6, 0), testRi(1, 7), jcc("ne", "rt_xf_v_bad"), shrRi(1, 8), testRi(1, 7), jcc("ne", "rt_xf_v_bad"), cmpRi(1, 16), jcc("b", "rt_xf_v_bad"), movMr(5, -144, 1), movRr(7, 1), call("rt_xf_reserve"), movRm(1, 5, -80), cmpRi(1, 0), jcc("ne", "rt_xf_v_err"), movRm(7, 5, -24), addRi(7, 48), movRm(0, 5, -40), addRr(7, 0), movRm(6, 5, -128), andRi(6, -8), movRm(1, 5, -144), shrRi(1, 3), repMovsq(), movRm(0, 5, -40), movRm(1, 5, -144), addRr(1, 0), movMr(5, -40, 1), movRm(1, 5, -128), andRi(1, 7), orRr(0, 1), movRi(1, -9223372036854775808), orRr(0, 1), movRm(2, 5, -136), movRm(6, 5, -128), andRi(6, -8), movMr(2, 0, 6), movMr(2, 8, 0), movRm(1, 5, -64), addRi(1, 1), movMr(5, -64, 1), movRm(1, 6, 0), andRi(1, 248), cmpRi(1, 176), jcc("ne", "rt_xf_c_ret"), movRm(1, 6, 16), cmpRi(1, 1), jcc("be", "rt_xf_c_ret"), movRi(2, 1), movMr(1, 56, 2), label("rt_xf_c_ret"), ret(), label("rt_xf_v_bad"), movRi(1, 4), movMr(5, -80, 1), movRi(0, 0), ret())
}

// Emit rt_xf_reserve (rdi = bytes): grow the image buffer by mmap + copy + munmap (at least 64 KiB, x4 below 16 MiB
// then x2, never past the largest image, page-rounded: few syscalls per image; a 64 KiB buffer comes from the block
// cache), safe because image references are offsets; sets status 3 past 512 MiB of objects and status 2 when mmap
// fails.
func xaRtActEmitXferReserveOnto(acc any) any {
	return xaAsm(acc, label("rt_xf_reserve"), movRm(0, 5, -40), addRr(0, 7), movRr(2, 0), addRi(0, 48), movRm(1, 5, -32), cmpRr(0, 1), jcc("be", "rt_xf_rs_ok"), cmpRi(2, 536870912), jcc("a", "rt_xf_rs_big"), cmpRi(1, 16777216), jcc("ae", "rt_xf_rs_x2"), shlRi(1, 1), label("rt_xf_rs_x2"), shlRi(1, 1), cmpRi(1, 65536), jcc("ae", "rt_xf_rs_fl"), movRi(1, 65536), label("rt_xf_rs_fl"), cmpRi(1, 536875008), jcc("be", "rt_xf_rs_cl"), movRi(1, 536875008), label("rt_xf_rs_cl"), addRi(0, 4095), andRi(0, -4096), cmpRr(1, 0), jcc("ae", "rt_xf_rs_cap"), movRr(1, 0), label("rt_xf_rs_cap"), movMr(5, -152, 1), cmpRi(1, 65536), jcc("ne", "rt_xf_rs_mmap"), call("rt_xf_blk_get"), cmpRi(0, 0), jcc("ne", "rt_xf_rs_got"), movRm(1, 5, -152), label("rt_xf_rs_mmap"), movRr(6, 1), movRi(0, 9), movRi(7, 0), movRi(2, 3), movRi(10, 34), movRi(8, -1), movRi(9, 0), syscall(), cmpRi(0, 0), jcc("le", "rt_xf_rs_oom"), label("rt_xf_rs_got"), movMr(5, -160, 0), movRr(7, 0), movRm(6, 5, -24), movRm(1, 5, -40), addRi(1, 48), shrRi(1, 3), repMovsq(), movRm(0, 5, -88), cmpRi(0, 0), jcc("e", "rt_xf_rs_set"), movRm(7, 5, -24), movRm(6, 5, -32), call("rt_xf_blk_release"), label("rt_xf_rs_set"), movRm(0, 5, -160), movMr(5, -24, 0), movRm(1, 5, -152), movMr(5, -32, 1), movRi(1, 1), movMr(5, -88, 1), label("rt_xf_rs_ok"), ret(), label("rt_xf_rs_big"), movRi(1, 3), movMr(5, -80, 1), ret(), label("rt_xf_rs_oom"), movRi(1, 2), movMr(5, -80, 1), ret())
}

// Emit rt_xf_htgrow: grow the memo table (the inline 64 slots -> 4096, then x4) into a fresh zeroed mmap and reinsert
// every entry (status 2 on failure). The new slot count lives in [rbp-152] while rehashing.
func xaRtActEmitXferHtgrowOnto(acc any) any {
	return xaAsm(acc, label("rt_xf_htgrow"), movRm(6, 5, -56), shlRi(6, 2), cmpRi(6, 4096), jcc("ae", "rt_xf_hg_ncap"), movRi(6, 4096), label("rt_xf_hg_ncap"), movMr(5, -152, 6), shlRi(6, 4), cmpRi(6, 65536), jcc("ne", "rt_xf_hg_mmap"), call("rt_xf_blk_get"), cmpRi(0, 0), jcc("e", "rt_xf_hg_mm64"), movRi(1, 0), label("rt_xf_hg_zero"), movRi(2, 0), movXr64(0, 1, 2), addRi(1, 1), cmpRi(1, 8192), jcc("b", "rt_xf_hg_zero"), jmp("rt_xf_hg_got"), label("rt_xf_hg_mm64"), movRi(6, 65536), label("rt_xf_hg_mmap"), movRi(0, 9), movRi(7, 0), movRi(2, 3), movRi(10, 34), movRi(8, -1), movRi(9, 0), syscall(), cmpRi(0, 0), jcc("le", "rt_xf_rs_oom"), label("rt_xf_hg_got"), movMr(5, -160, 0), movRi(1, 0), movMr(5, -168, 1), label("rt_xf_hg_loop"), movRm(1, 5, -168), movRm(2, 5, -56), cmpRr(1, 2), jcc("ae", "rt_xf_hg_done"), movRm(8, 5, -48), shlRi(1, 4), addRr(8, 1), movRm(6, 8, 0), cmpRi(6, 0), jcc("e", "rt_xf_hg_next"), movRm(7, 8, 8), movRr(9, 6), shrRi(9, 3), movRi(10, -7046029254386353131), imulRr(9, 10), shrRi(9, 32), movRm(10, 5, -152), subRi(10, 1), andRr(9, 10), movRm(11, 5, -160), label("rt_xf_hg_probe"), movRr(2, 9), shlRi(2, 4), addRr(2, 11), movRm(0, 2, 0), cmpRi(0, 0), jcc("e", "rt_xf_hg_put"), addRi(9, 1), andRr(9, 10), jmp("rt_xf_hg_probe"), label("rt_xf_hg_put"), movMr(2, 0, 6), movMr(2, 8, 7), label("rt_xf_hg_next"), movRm(1, 5, -168), addRi(1, 1), movMr(5, -168, 1), jmp("rt_xf_hg_loop"), label("rt_xf_hg_done"), movRm(0, 5, -96), cmpRi(0, 0), jcc("e", "rt_xf_hg_set"), movRm(7, 5, -48), movRm(6, 5, -56), shlRi(6, 4), call("rt_xf_blk_release"), label("rt_xf_hg_set"), movRm(0, 5, -160), movMr(5, -48, 0), movRm(0, 5, -152), movMr(5, -56, 0), movRi(0, 1), movMr(5, -96, 0), ret())
}

// Emit rt_xfer_pack's exit: write the image header, move an inline image into a 4 KiB slab message (a mapped one is
// handed over as is, its unused tail unmapped only when that saves at least 64 KiB), free the memo table; rax =
// message, rdx = 0 (failure: rax = 0, rdx = status).
func xaRtActEmitXferPackCloseOnto(acc any) any {
	return xaAsm(acc, label("rt_xf_done"), movRm(8, 5, -24), movRm(0, 5, -16), movMr(8, 24, 0), movRm(0, 5, -40), movMr(8, 32, 0), movRi(0, 0), movMr(8, 40, 0), movRm(0, 5, -88), cmpRi(0, 0), jcc("ne", "rt_xf_d_mm"), movRm(7, 5, -40), addRi(7, 24), call("rt_msg_alloc_try"), cmpRi(0, 0), jcc("e", "rt_xf_d_oom"), movMr(5, -120, 0), leaRm(7, 0, 24), movRm(6, 5, -24), addRi(6, 24), movRm(1, 5, -40), addRi(1, 24), shrRi(1, 3), repMovsq(), movRm(0, 5, -120), movRm(1, 5, -40), addRi(1, 24), movMr(0, 16, 1), jmp("rt_xf_d_ht"), label("rt_xf_d_mm"), movRm(7, 5, -40), addRi(7, 4143), andRi(7, -4096), movRm(6, 5, -32), movRr(0, 6), subRr(0, 7), cmpRi(0, 65536), jcc("l", "rt_xf_d_hdr"), movMr(5, -32, 7), subRr(6, 7), movRm(0, 5, -24), addRr(7, 0), movRi(0, 11), syscall(), label("rt_xf_d_hdr"), movRm(8, 5, -24), movRi(0, 0), movMr(8, 0, 0), movRm(1, 5, -32), movMr(8, 8, 1), movRm(1, 5, -40), addRi(1, 24), movMr(8, 16, 1), movMr(5, -120, 8), label("rt_xf_d_ht"), movRm(0, 5, -96), cmpRi(0, 0), jcc("e", "rt_xf_d_ret"), movRm(7, 5, -48), movRm(6, 5, -56), shlRi(6, 4), call("rt_xf_blk_release"), label("rt_xf_d_ret"), movRm(0, 5, -120), movRi(2, 0), movRr(4, 5), pop(5), ret(), label("rt_xf_d_oom"), movRi(1, 2), movMr(5, -80, 1), label("rt_xf_fail"), movRm(0, 5, -88), cmpRi(0, 0), jcc("e", "rt_xf_f_ht"), movRm(7, 5, -24), movRm(6, 5, -32), call("rt_xf_blk_release"), label("rt_xf_f_ht"), movRm(0, 5, -96), cmpRi(0, 0), jcc("e", "rt_xf_f_ret"), movRm(7, 5, -48), movRm(6, 5, -56), shlRi(6, 4), call("rt_xf_blk_release"), label("rt_xf_f_ret"), movRi(0, 0), movRm(2, 5, -80), movRr(4, 5), pop(5), ret())
}

// Emit rt_xfer_unpack (rdi = image message, not freed): rebuild the value in the current heap with one rt_alloc
// (the only GC point; the image is off-heap) plus a linear relocation pass. A null message (the producer ran out of
// memory) raises the out-of-memory error.
func xaRtActEmitXferUnpackOnto(acc any) any {
	return xaAsm(acc, label("rt_xfer_unpack"), cmpRi(7, 0), jcc("e", "rt_gc_oom"), movRm(0, 7, 24), movRm(1, 7, 32), cmpRi(1, 0), jcc("ne", "rt_xu_go"), ret(), label("rt_xu_go"), xaRtProWith(3, 32), movMr(5, -40, 7), movRr(7, 1), call("rt_alloc"), movMr(5, -48, 0), movRr(7, 0), movRm(6, 5, -40), movRm(1, 6, 32), addRr(1, 0), movMr(5, -56, 1), movRm(1, 6, 32), addRi(6, 48), shrRi(1, 3), repMovsq(), movRm(8, 5, -48), label("rt_xu_obj"), movRm(11, 5, -56), cmpRr(8, 11), jcc("ae", "rt_xu_root"), movRm(0, 8, 0), movRr(9, 0), shrRi(9, 8), movMr(5, -64, 9), andRi(0, 248), call("rt_xf_fields"), label("rt_xu_f"), cmpRr(1, 2), jcc("ae", "rt_xu_next"), movRr(10, 8), addRr(10, 1), movRm(0, 10, 0), call("rt_xu_reloc"), movMr(10, 0, 0), addRi(1, 8), jmp("rt_xu_f"), label("rt_xu_next"), movRm(9, 5, -64), addRr(8, 9), jmp("rt_xu_obj"), label("rt_xu_root"), movRm(7, 5, -40), movRm(0, 7, 24), call("rt_xu_reloc"), xaRtEpiOnto, label("rt_xu_reloc"), movRr(11, 0), andRi(11, 7), jcc("e", "rt_xu_r_ret"), cmpRi(11, 7), jcc("e", "rt_xu_r_ret"), cmpRi(0, 0), jcc("ge", "rt_xu_r_ret"), movRi(11, 9223372036854775807), andRr(0, 11), movRm(11, 5, -48), addRr(0, 11), label("rt_xu_r_ret"), ret(), label("rt_xfer_raise"), andRi(4, -16), subRi(4, 8), cmpRi(2, 2), jcc("e", "rt_gc_oom"), call("rt_xfer_status_cstr"), jmp("rt_fatal"), label("rt_xfer_status_cstr"), leaRip(7, "rt_msg_xfer_bad"), cmpRi(2, 3), jcc("ne", "rt_xsc_cell"), leaRip(7, "rt_msg_xfer_big"), ret(), label("rt_xsc_cell"), cmpRi(2, 1), jcc("ne", "rt_xsc_ret"), leaRip(7, "rt_msg_xfer_cell"), label("rt_xsc_ret"), ret(), label("rt_xf_blk_get"), leaRip(7, "rt_xf_blk_lock"), call("rt_act_spin_lock"), leaRip(9, "rt_xf_blk_head"), movRm(0, 9, 0), cmpRi(0, 0), jcc("e", "rt_xbg_out"), movRm(7, 0, 0), movMr(9, 0, 7), leaRip(9, "rt_xf_blk_cnt"), movRm(7, 9, 0), subRi(7, 1), movMr(9, 0, 7), label("rt_xbg_out"), leaRip(7, "rt_xf_blk_lock"), jmp("rt_act_spin_unlock"), label("rt_xf_blk_put"), movRr(10, 7), leaRip(7, "rt_xf_blk_lock"), call("rt_act_spin_lock"), movRi(0, 0), leaRip(9, "rt_xf_blk_cnt"), movRm(7, 9, 0), cmpRi(7, 32), jcc("ae", "rt_xbp_out"), addRi(7, 1), movMr(9, 0, 7), leaRip(9, "rt_xf_blk_head"), movRm(7, 9, 0), movMr(10, 0, 7), movMr(9, 0, 10), movRi(0, 1), label("rt_xbp_out"), leaRip(7, "rt_xf_blk_lock"), jmp("rt_act_spin_unlock"), label("rt_xfer_unwind_end"), push(8), movRgs(8, 69656), cmpRi(8, 0), jcc("ne", "rt_xue_free"), pop(8), ret(), label("rt_xue_free"), push(0), push(1), push(2), push(6), push(7), push(9), push(10), push(11), movRi(0, 0), movGsr(69656, 0), movRr(7, 8), call("rt_msg_free"), pop(11), pop(10), pop(9), pop(7), pop(6), pop(2), pop(1), pop(0), pop(8), ret(), label("rt_xf_blk_release"), cmpRi(6, 65536), jcc("ne", "rt_xbr_unmap"), push(7), call("rt_xf_blk_put"), pop(7), cmpRi(0, 0), jcc("ne", "rt_xbr_ret"), movRi(6, 65536), label("rt_xbr_unmap"), movRi(0, 11), syscall(), label("rt_xbr_ret"), ret())
}

// Assemble the in-process task value transfer: rt_xfer_pack (graph -> off-heap image) and rt_xfer_unpack.
func xaRtActEmitXferOnto(acc any) any {
	__th_1 := acc
	__th_2 := xaRtActEmitXferPackOpenOnto(__th_1)
	__th_3 := xaRtActEmitXferPackScanOnto(__th_2)
	__th_4 := xaRtActEmitXferPackCloseOnto(__th_3)
	__th_5 := xaRtActEmitXferFieldsOnto(__th_4)
	__th_6 := xaRtActEmitXferValOnto(__th_5)
	__th_7 := xaRtActEmitXferReserveOnto(__th_6)
	__th_8 := xaRtActEmitXferHtgrowOnto(__th_7)
	return xaRtActEmitXferUnpackOnto(__th_8)
}

// Adopt the capture mapping before decoding allocates. The child entry
// keeps the closure in a stack root throughout argument decoding.
func xaRtActEmitAdoptCaptureOnto(acc any) any {
	return xaAsm(acc, label("rt_act_adopt_capture"), movRgs(8, 264), movRm(1, 8, 96), testRr(1, 1), jcc("e", "rt_act_adopt_done"), movRgs(7, 40), movRgs(6, 48), subRr(6, 7), movRi(0, 11), syscall(), movRgs(8, 264), movRm(1, 8, 96), movGsr(40, 1), movGsr(64, 1), movRm(1, 8, 104), movGsr(56, 1), movRm(1, 8, 112), movGsr(48, 1), movGsr(72, 1), label("rt_act_adopt_done"), movRm(7, 8, 80), movRi(0, 0), movMr(8, 80, 0), ret())
}

// Clean up actor table entry, queued messages, 2 MiB stack, capture mapping, and encoded args if clone(2) or copy fails.
func xaRtActEmitSpawnFailOnto(acc any) any {
	return xaAsm(acc, label("rt_spw_clone_fail"), movRm(7, 5, -80), call("rt_actor_unlink"), movRm(8, 5, -80), leaRm(7, 8, 48), call("rt_act_spin_lock"), movRm(8, 5, -80), movRi(0, 0), movMr(8, 40, 0), movRm(1, 8, 16), movMr(8, 16, 0), movMr(5, -120, 1), leaRm(7, 8, 48), call("rt_act_spin_unlock"), label("rt_spw_fail_mail"), movRm(7, 5, -120), testRr(7, 7), jcc("e", "rt_spw_fail_stack"), movRm(1, 7, 0), movMr(5, -120, 1), call("rt_msg_free"), jmp("rt_spw_fail_mail"), label("rt_spw_fail_stack"), movRm(7, 5, -88), movRi(6, 2097152), movRi(0, 11), syscall(), label("rt_spw_map_fail"), movRm(7, 5, -96), testRr(7, 7), jcc("e", "rt_spw_fail_args"), movRm(6, 5, -112), subRr(6, 7), movRi(0, 11), syscall(), label("rt_spw_fail_args"), movRm(7, 5, -64), call("rt_msg_free"), jmp("rt_act_err_clone"), label("rt_spw_copy_fail"), movMr(5, -96, 2), movRm(7, 5, -64), call("rt_msg_free"), movRm(2, 5, -96), testRr(2, 2), jcc("ne", "rt_act_err_msg"), jmp("rt_act_err_clone"))
}

// Emit rt_b_spawn: copy closure captures, allocate actor struct + guarded 2 MiB stack, register PID, and clone(2) OS thread.
func xaRtActEmitSpawnOnto(acc any) any {
	return xaAsm(acc, xaRtActEmitSbNospawnOnto("rt_b_spawn"), movRr(0, 7), andRi(0, 7), cmpRi(0, 4), jcc("ne", "rt_act_err_not_fn"), xaRtProWith(5, 80), movMr(5, -40, 7), movMr(5, -48, 6), call("rt_enter_multicore"), call("rt_actor_ensure_self"), movRm(7, 5, -48), movRi(6, 0), call("rt_msg_encode"), movMr(5, -64, 0), movRm(7, 5, -40), call("rt_act_copy_capture"), testRr(0, 0), jcc("e", "rt_spw_copy_fail"), movMr(5, -56, 0), movMr(5, -96, 2), movMr(5, -104, 8), movMr(5, -112, 9), movRi(0, 1), leaRip(1, "rt_next_local_id"), lockXaddMr(1, 0, 0), movMr(5, -72, 0), movRi(7, 120), call("rt_perm_alloc"), movMr(5, -80, 0), movRi(1, 0), movRi(2, 0), label("rt_spw_zloop"), cmpRi(1, 15), jcc("ae", "rt_spw_zdone"), movXr64(0, 1, 2), addRi(1, 1), jmp("rt_spw_zloop"), label("rt_spw_zdone"), movRm(1, 5, -72), movMr(0, 0, 1), movRi(1, 1), movMr(0, 40, 1), movRm(1, 5, -56), movMr(0, 80, 1), movRm(1, 5, -64), movMr(0, 88, 1), movRm(1, 5, -96), movMr(0, 96, 1), movRm(1, 5, -104), movMr(0, 104, 1), movRm(1, 5, -112), movMr(0, 112, 1), movRi(0, 9), movRi(7, 0), movRi(6, 2097152), movRi(2, 3), movRi(10, 34), movRi(8, -1), movRi(9, 0), syscall(), cmpRi(0, 0), jcc("l", "rt_spw_map_fail"), xaRtActEmitSpwMprotOnto, movRm(8, 5, -80), movMr(8, 64, 0), movRi(1, 2097152), movMr(8, 72, 1), leaRip(7, "rt_actor_lock"), call("rt_act_spin_lock"), movRm(0, 5, -80), movRm(1, 5, -72), andRi(1, 1023), leaRip(8, "xa_bss_base"), addRi(8, 35840), movRx64(2, 8, 1), movMr(0, 8, 2), movXr64(8, 1, 0), leaRip(7, "rt_actor_lock"), call("rt_act_spin_unlock"), movRm(6, 5, -88), addRi(6, 2097136), movRm(8, 5, -80), movMr(6, 0, 8), movRi(0, 56), movRi(7, 69376), movRi(2, 0), movRi(10, 0), movRi(8, 0), syscall(), cmpRi(0, 0), jcc("e", "rt_actor_child_entry"), jcc("l", "rt_spw_clone_fail"), movRi(7, 16), call("rt_alloc"), movRi(1, 4168), movMr(0, 0, 1), movRrip(2, "rt_node_id"), shlRi(2, 32), movRm(1, 5, -72), movRr32(1, 1), orRr(2, 1), movMr(0, 8, 2), addRi(0, 5), xaRtEpiOnto, xaRtActEmitSpawnFailOnto)
}

// Emit rt_actor_catch: unlock any tracked runtime spinlocks, reset actor heap, and notify monitors with (down pid error) on crash.
func xaRtActEmitActorCatchOnto(acc any) any {
	return xaAsm(acc, label("rt_actor_catch"), movRi(0, 0), movGsr(63392, 0), movRgs(8, 432), testRi(8, 1), jcc("e", "rt_acx_c2"), leaRip(9, "rt_perm_lock"), movRi(10, 0), movMr(9, 0, 10), label("rt_acx_c2"), testRi(8, 2), jcc("e", "rt_acx_c4"), leaRip(9, "rt_sym_lock"), movRi(10, 0), movMr(9, 0, 10), label("rt_acx_c4"), testRi(8, 4), jcc("e", "rt_acx_c8"), leaRip(9, "xa_bss_base"), addRi(9, 46592), movRi(10, 0), movMr(9, 40, 10), label("rt_acx_c8"), testRi(8, 8), jcc("e", "rt_acx_cd"), leaRip(9, "xa_bss_base"), addRi(9, 46592), movRi(10, 0), movMr(9, 2176, 10), label("rt_acx_cd"), movRi(9, 0), movGsr(432, 9), movRgs(8, 264), movRm(4, 8, 64), addRi(4, 2097112), leaRm(5, 4, 16), movRi(0, 1), movMr(5, -8, 0), movRi(3, 7), movRi(14, 7), movRi(15, 7), call("rt_pool_reset_scratch_heap"), movRi(0, 0), movGsr(208, 0), movGsr(96, 0), movRi(7, 1), jmp("rt_ace_cleanup"))
}

// Emit rt_actor_child_entry (thread bootstrap, capture adoption, invoke, unmap+exit) and rt_actor_exit_cleanup (monitor DOWN + drain).
func xaRtActEmitChildExitOnto(acc any) any {
	return xaAsm(acc, xaRtActEmitAdoptCaptureOnto, label("rt_actor_child_entry"), movRm(14, 4, 0), movRi(5, 0), movRi(3, 7), movRi(15, 7), movRrip(7, "rt_semi_size"), movRi(0, 65536), cmpRr(7, 0), jcc("be", "rt_ace_ssz"), movRr(7, 0), label("rt_ace_ssz"), movRi(6, 1), movRrip(2, "rt_node_id"), shlRi(2, 32), movRm(0, 14, 0), movRr32(0, 0), orRr(2, 0), call("rt_init_thread_tls"), movGsr(264, 14), xaRtActEmitChildFloorOnto, movRi(14, 7), push(5), movRr(5, 4), movRi(0, 1), push(0), call("rt_act_adopt_capture"), push(7), movRgs(8, 264), movRm(7, 8, 88), call("rt_msg_decode"), push(0), movRgs(8, 264), movRm(7, 8, 88), movRi(1, 0), movMr(8, 88, 1), call("rt_msg_free"), pop(6), movRm(7, 5, -16), leaRip(0, "rt_actor_catch"), movGsr(63392, 0), call("rt_apply_list"), movRi(0, 0), movGsr(63392, 0), movRi(7, 0), label("rt_ace_cleanup"), call("rt_actor_exit_cleanup"), movRgs(7, 16), movRgs(6, 32), movRi(0, 11), syscall(), movRgs(7, 40), cmpRi(7, 0), jcc("e", "rt_ace_frem"), movRgs(6, 48), subRr(6, 7), movRi(0, 11), syscall(), label("rt_ace_frem"), movRgs(7, 120), cmpRi(7, 0), jcc("e", "rt_ace_ftls"), movRgs(6, 136), shlRi(6, 3), movRi(0, 11), syscall(), label("rt_ace_ftls"), movRgs(8, 264), movRm(14, 8, 64), movRm(15, 8, 72), movRgs(7, 0), movRi(6, xaRtTlsSize()), movRi(0, 11), syscall(), movRr(7, 14), movRr(6, 15), movRi(0, 11), syscall(), movRi(0, 60), movRi(7, 0), syscall(), xaRtActEmitActorCatchOnto, label("rt_actor_exit_cleanup"), xaRtProWith(5, 32), movMr(5, -80, 7), movRgs(8, 264), movMr(5, -56, 8), xaRtActEmitAecUnlinkOnto, call("rt_act_spin_lock"), movRm(8, 5, -56), movRi(0, 0), movMr(8, 40, 0), movRm(1, 8, 56), movMr(8, 56, 0), movMr(5, -64, 1), leaRm(7, 8, 48), call("rt_act_spin_unlock"), movRm(1, 5, -64), cmpRi(1, 0), jcc("e", "rt_aec_drain"), call("rt_b_self"), movMr(5, -40, 0), movRm(1, 5, -80), cmpRi(1, 0), jcc("ne", "rt_aec_symerr"), leaRip(7, "rt_sym_normal_cstr"), movRi(6, 6), jmp("rt_aec_symgo"), label("rt_aec_symerr"), leaRip(7, "rt_sym_error_cstr"), movRi(6, 5), label("rt_aec_symgo"), call("rt_intern_buf"), movRr(7, 0), movRi(6, 7), call("rt_b_cons"), movRr(6, 0), movRm(7, 5, -40), call("rt_b_cons"), movMr(5, -48, 0), leaRip(7, "rt_sym_down_cstr"), movRi(6, 4), call("rt_intern_buf"), movRr(7, 0), movRm(6, 5, -48), call("rt_b_cons"), movMr(5, -48, 0), label("rt_aec_mloop"), movRm(8, 5, -64), cmpRi(8, 0), jcc("e", "rt_aec_drain"), movRm(7, 8, 0), movRm(9, 8, 8), movMr(5, -64, 9), xaRtActEmitAecMonFreeLookupOnto, cmpRi(0, 0), jcc("e", "rt_aec_mloop"), movRm(1, 0, 40), cmpRi(1, 0), jcc("e", "rt_aec_mloop"), movMr(5, -72, 0), movRm(7, 5, -48), movRi(6, 0), call("rt_msg_encode"), movRm(7, 5, -72), movRr(6, 0), xaRtActEmitAecPushSafeOnto, jmp("rt_aec_mloop"), label("rt_aec_drain"), movRm(8, 5, -56), movRm(9, 8, 24), movRi(0, 0), movMr(8, 24, 0), movMr(5, -64, 9), label("rt_aec_floop"), movRm(7, 5, -64), cmpRi(7, 0), jcc("e", "rt_aec_dhead"), movRm(9, 7, 0), movMr(5, -64, 9), call("rt_msg_free"), jmp("rt_aec_floop"), label("rt_aec_dhead"), movRm(8, 5, -56), movRi(1, 0), xaRtActEmitAecDrainLockOnto, movMr(5, -64, 1), label("rt_aec_hloop"), movRm(7, 5, -64), cmpRi(7, 0), jcc("e", "rt_aec_done"), movRm(9, 7, 0), movMr(5, -64, 9), call("rt_msg_free"), jmp("rt_aec_hloop"), label("rt_aec_done"), xaRtEpiOnto)
}

// Emit rt_b_send (local MPSC push or framed deadline-bounded TCP send) and rt_b_recv (stash hit, FIFO pop, or futex wait).
func xaRtActEmitSendRecvOnto(acc any) any {
	return xaAsm(acc, label("rt_b_send"), movRi(1, 32), call("rt_sb_chk_cap"), movRr(0, 7), andRi(0, 7), cmpRi(0, 5), jcc("ne", "rt_act_err_not_pid"), movRm(0, 7, -5), andRi(0, 248), cmpRi(0, 72), jcc("ne", "rt_act_err_not_pid"), xaRtProWith(5, 64), movMr(5, -40, 7), movMr(5, -48, 6), call("rt_enter_multicore"), call("rt_actor_ensure_self"), movRm(8, 5, -40), movRm(9, 8, 3), movMr(5, -56, 9), movRr(10, 9), shrRi(10, 32), movRrip(11, "rt_node_id"), cmpRr(10, 11), jcc("ne", "rt_snd_remote"), movRm(7, 5, -48), movRi(6, 0), call("rt_msg_encode"), movMr(5, -64, 0), movRm(7, 5, -56), movRr32(7, 7), call("rt_actor_lookup"), cmpRi(0, 0), jcc("e", "rt_snd_drop"), movRm(1, 0, 40), cmpRi(1, 0), jcc("e", "rt_snd_drop"), movRr(7, 0), movRm(6, 5, -64), xaRtActEmitSendSafeOnto("rt_snd_drop"), movRm(0, 5, -48), xaRtEpiOnto, label("rt_snd_drop"), movRm(7, 5, -64), call("rt_msg_free"), movRm(0, 5, -48), xaRtEpiOnto, label("rt_snd_remote"), movRr(7, 10), call("rt_peer_lookup"), cmpRi(0, 0), jcc("e", "rt_act_err_net"), movMr(5, -72, 0), movRm(7, 5, -48), movRi(6, 1), call("rt_msg_encode"), movMr(5, -64, 0), movRm(1, 0, 16), leaRm(8, 5, -88), movRi(9, 0), movXr32(8, 9, 1), movRm(2, 5, -56), movMr(5, -84, 2), call("rt_tcp_now_ns"), cmpRi(0, 0), jcc("l", "rt_snd_rnowait"), addRi(0, 999999999), movMr(5, -104, 0), movRr(6, 0), movRm(8, 5, -72), leaRm(7, 8, 16), call("rt_tcp_lock_until"), cmpRi(0, 0), jcc("l", "rt_snd_rnowait"), movRm(8, 5, -72), movRm(0, 8, 8), cmpRi(0, 0), jcc("l", "rt_snd_rfail"), movMr(5, -96, 0), movRm(7, 5, -96), leaRm(6, 5, -88), movRi(2, 12), movRm(10, 5, -104), call("rt_tcp_write_until"), cmpRi(0, 0), jcc("l", "rt_snd_retire"), movRm(10, 5, -64), movRm(2, 10, 16), movRm(7, 5, -96), leaRm(6, 10, 24), movRm(10, 5, -104), call("rt_tcp_write_until"), cmpRi(0, 0), jcc("l", "rt_snd_retire"), movRi(0, 0), jmp("rt_snd_rfinish"), label("rt_snd_retire"), movRm(8, 5, -72), movRi(0, -1), movMr(8, 8, 0), movRm(7, 5, -96), movRi(0, 3), syscall(), label("rt_snd_rfail"), movRi(0, -1), label("rt_snd_rfinish"), movMr(5, -96, 0), movRm(8, 5, -72), leaRm(7, 8, 16), call("rt_act_spin_unlock"), jmp("rt_snd_rfree"), label("rt_snd_rnowait"), movRi(0, -1), movMr(5, -96, 0), label("rt_snd_rfree"), movRm(7, 5, -64), call("rt_msg_free"), movRm(0, 5, -96), cmpRi(0, 0), jcc("l", "rt_act_err_net"), movRm(0, 5, -48), xaRtEpiOnto, label("rt_b_recv"), movRi(1, 32), call("rt_sb_chk_cap"), xaRtActEmitStashHitOnto("rt_rcv_nostash"), ret(), label("rt_rcv_nostash"), xaRtProWith(4, 32), call("rt_actor_ensure_self"), movMr(5, -48, 0), label("rt_rcv_loop"), movRm(8, 5, -48), movRm(0, 8, 24), cmpRi(0, 0), jcc("ne", "rt_rcv_pop"), movRm(9, 8, 32), movMr(5, -64, 9), movRr(7, 8), call("rt_actor_drain_lifo"), cmpRi(0, 0), jcc("ne", "rt_rcv_pop"), movRm(8, 5, -48), leaRm(7, 8, 32), movRi(6, 128), movRm(2, 5, -64), movRi(10, 0), movRi(8, 0), movRi(9, 0), movRi(0, 202), syscall(), jmp("rt_rcv_loop"), label("rt_rcv_pop"), movRm(8, 5, -48), movRm(1, 0, 0), movMr(8, 24, 1), movMr(5, -56, 0), movRr(7, 0), call("rt_msg_decode"), movMr(5, -72, 2), movMr(5, -40, 0), movRm(7, 5, -56), call("rt_msg_free"), movRm(2, 5, -72), cmpRi(2, 0), jcc("e", "rt_rcv_loop"), movRm(0, 5, -40), xaRtEpiOnto)
}

// Pop and return the head of the actor's selective-receive stash list (TLS[65480]) if non-empty.
func xaRtActEmitStashHitOnto(nostash_lbl any, acc any) any {
	return xaAsm(acc, movRgs(0, 65480), movRr(1, 0), andRi(1, 7), cmpRi(1, 1), jcc("ne", nostash_lbl), movRm(1, 0, 15), movGsr(65480, 1), movRm(0, 0, 7))
}

// Read CLOCK_MONOTONIC via clock_gettime(228) and convert timespec to absolute nanoseconds in rax.
func xaRtActEmitRecvClockOnto(ts_off any, fail_lbl any, acc any) any {
	return xaAsm(acc, movRi(0, 228), movRi(7, 1), leaRm(6, 5, ts_off), syscall(), testRr(0, 0), jcc("s", fail_lbl), movRm(0, 5, ts_off), movRi(1, 1000000000), imulRr(0, 1), movRm(2, 5, (ts_off + 8)), addRr(0, 2))
}

// Emit rt_b_recv_timeout: stash check or monotonic-deadline futex wait returning (ok . msg) or nil on timeout.
func xaRtActEmitRecvTimeoutMonOnto(acc any) any {
	return xaAsm(xaAsm(acc, label("rt_b_recv_timeout"), movRi(1, 32)), call("rt_sb_chk_cap"), testRi(7, 7), jcc("ne", "rt_act_err_not_num"), sarRi(7, 3), xaRtProWith(4, 72), movMr(5, -64, 7), xaRtActEmitStashHitOnto("rt_rtm_nostash"), movMr(5, -40, 0), jmp("rt_rtm_wrap_ok"), label("rt_rtm_nostash"), call("rt_actor_ensure_self"), movMr(5, -48, 0), movRm(2, 5, -64), cmpRi(2, 0), jcc("le", "rt_rtm_loop"), movRi(0, 4611686018427), cmpRr(2, 0), cmovcc("g", 2, 0), movMr(5, -64, 2), xaRtActEmitRecvClockOnto(-96, "rt_rtm_to"), movRm(2, 5, -64), movRi(1, 1000000), imulRr(2, 1), addRr(0, 2), movMr(5, -72, 0), label("rt_rtm_loop"), movRm(8, 5, -48), movRm(0, 8, 24), cmpRi(0, 0), jcc("ne", "rt_rtm_hit"), movRm(9, 8, 32), movMr(5, -80, 9), movRr(7, 8), call("rt_actor_drain_lifo"), cmpRi(0, 0), jcc("ne", "rt_rtm_hit"), movRm(1, 5, -64), cmpRi(1, 0), jcc("le", "rt_rtm_to"), xaRtActEmitRecvClockOnto(-96, "rt_rtm_to"), movRm(8, 5, -72), subRr(8, 0), cmpRi(8, 0), jcc("le", "rt_rtm_to"), movRr(0, 8), movRi(2, 0), movRi(1, 1000000000), divR(1), movMr(5, -96, 0), movMr(5, -88, 2), movRm(8, 5, -48), leaRm(7, 8, 32), movRi(6, 128), movRm(2, 5, -80), leaRm(10, 5, -96), movRi(8, 0), movRi(9, 0), movRi(0, 202), syscall(), jmp("rt_rtm_loop"), label("rt_rtm_to"), movRi(0, 7), xaRtEpiOnto, label("rt_rtm_hit"), movRm(8, 5, -48), movRm(1, 0, 0), movMr(8, 24, 1), movMr(5, -56, 0), movRr(7, 0), call("rt_msg_decode"), movMr(5, -104, 2), movMr(5, -40, 0), movRm(7, 5, -56), call("rt_msg_free"), movRm(2, 5, -104), cmpRi(2, 0), jcc("e", "rt_rtm_rejected"), label("rt_rtm_wrap_ok"), leaRip(7, "rt_sym_ok_cstr"), movRi(6, 2), call("rt_intern_buf"), movRr(7, 0), movRm(6, 5, -40), call("rt_b_cons"), xaRtEpiOnto, label("rt_rtm_rejected"), movRm(1, 5, -64), cmpRi(1, 0), jcc("le", "rt_rtm_to"), xaRtActEmitRecvClockOnto(-96, "rt_rtm_to"), movRm(8, 5, -72), cmpRr(0, 8), jcc("l", "rt_rtm_loop"), jmp("rt_rtm_to"), xaRtActEmitRecvMatchOnto)
}

// Emit selective-receive stash builtins rt_b_recv_stash_take and rt_b_recv_stash_put (marking arena escape if needed).
func xaRtActEmitRecvMatchOnto(acc any) any {
	return xaAsm(acc, label("rt_b_recv_stash_take"), movRi(1, 32), call("rt_sb_chk_cap"), movRgs(0, 65480), movRi(1, 7), movGsr(65480, 1), ret(), label("rt_b_recv_stash_put"), movRi(1, 32), call("rt_sb_chk_cap"), cmpRi(7, 7), jcc("e", "rt_rsp_store"), movRr(8, 7), movRi(9, 0), label("rt_rsp_walk"), movRr(0, 8), andRi(0, 7), cmpRi(0, 1), jcc("ne", "rt_err_type"), addRi(9, 1), cmpRi(9, 33554432), jcc("a", "rt_err_type"), movRm(8, 8, 15), cmpRi(8, 7), jcc("ne", "rt_rsp_walk"), movRgs(10, 65496), cmpRi(10, 0), jcc("e", "rt_rsp_store"), leaRm(2, 7, -1), movRgs(11, 63424), cmpRr(2, 11), jcc("b", "rt_rsp_store"), cmpRr(2, 12), jcc("ae", "rt_rsp_store"), subRi(10, 1), shlRi(10, 5), movRgs(11, 0), leaRm(11, 11, 63424), addRr(11, 10), movRm(10, 11, 16), orRi(10, 1), movMr(11, 16, 10), label("rt_rsp_store"), movGsr(65480, 7), movRi(0, 7), ret(), xaRtActEmitRecvDeadlineOnto)
}

// Emit rt_b_recv_deadline: convert timeout ms (nil->-1 infinite, <=0->0 poll, >0->clamped monotonic ns deadline).
func xaRtActEmitRecvDeadlineOnto(acc any) any {
	return xaAsm(acc, label("rt_b_recv_deadline"), movRi(1, 32), call("rt_sb_chk_cap"), cmpRi(7, 7), jcc("ne", "rt_rdl_num"), movRi(0, -8), ret(), label("rt_rdl_num"), testRi(7, 7), jcc("ne", "rt_act_err_not_num"), sarRi(7, 3), cmpRi(7, 0), jcc("g", "rt_rdl_pos"), movRi(0, 0), ret(), label("rt_rdl_pos"), push(5), movRr(5, 4), subRi(4, 32), movRi(8, 1000000000), cmpRr(7, 8), cmovcc("g", 7, 8), movRi(9, 1000000), imulRr(7, 9), movMr(5, -16, 7), xaRtActEmitRecvClockOnto(-32, "rt_rdl_fail"), movRm(2, 5, -16), addRr(0, 2), movRi(1, 1152921504606846975), cmpRr(0, 1), cmovcc("a", 0, 1), shlRi(0, 3), movRr(4, 5), pop(5), ret(), label("rt_rdl_fail"), movRi(0, 0), movRr(4, 5), pop(5), ret(), xaRtActEmitRecvMboxRawOnto)
}

// Emit rt_b_recv_mbox_raw: read directly from the MPSC mailbox bypassing stash with poll, infinite, or ns-deadline futex wait.
func xaRtActEmitRecvMboxRawOnto(acc any) any {
	return xaAsm(acc, label("rt_b_recv_mbox_raw"), movRi(1, 32), call("rt_sb_chk_cap"), testRi(7, 7), jcc("ne", "rt_act_err_not_num"), sarRi(7, 3), xaRtProWith(4, 72), movMr(5, -64, 7), call("rt_actor_ensure_self"), movMr(5, -48, 0), label("rt_rmr_loop"), movRm(8, 5, -48), movRm(0, 8, 24), cmpRi(0, 0), jcc("ne", "rt_rmr_hit"), movRm(9, 8, 32), movMr(5, -80, 9), movRr(7, 8), call("rt_actor_drain_lifo"), cmpRi(0, 0), jcc("ne", "rt_rmr_hit"), movRm(1, 5, -64), cmpRi(1, 0), jcc("e", "rt_rmr_to"), jcc("l", "rt_rmr_wait_inf"), xaRtActEmitRecvClockOnto(-96, "rt_rmr_to"), movRm(8, 5, -64), subRr(8, 0), cmpRi(8, 0), jcc("le", "rt_rmr_to"), movRr(0, 8), movRi(2, 0), movRi(1, 1000000000), divR(1), movMr(5, -96, 0), movMr(5, -88, 2), leaRm(10, 5, -96), jmp("rt_rmr_futex"), label("rt_rmr_wait_inf"), movRi(10, 0), label("rt_rmr_futex"), movRm(8, 5, -48), leaRm(7, 8, 32), movRi(6, 128), movRm(2, 5, -80), movRi(8, 0), movRi(9, 0), movRi(0, 202), syscall(), jmp("rt_rmr_loop"), label("rt_rmr_to"), movRi(0, 7), xaRtEpiOnto, label("rt_rmr_hit"), movRm(8, 5, -48), movRm(1, 0, 0), movMr(8, 24, 1), movMr(5, -56, 0), movRr(7, 0), call("rt_msg_decode"), movMr(5, -104, 2), movMr(5, -40, 0), movRm(7, 5, -56), call("rt_msg_free"), movRm(2, 5, -104), cmpRi(2, 0), jcc("e", "rt_rmr_rejected"), jmp("rt_rtm_wrap_ok"), label("rt_rmr_rejected"), movRm(1, 5, -64), cmpRi(1, 0), jcc("le", "rt_rmr_loop"), xaRtActEmitRecvClockOnto(-96, "rt_rmr_to"), movRm(8, 5, -64), cmpRr(0, 8), jcc("l", "rt_rmr_loop"), jmp("rt_rmr_to"))
}

// Emit rt_b_monitor: register watcher on a live local actor, or immediately enqueue (down pid noproc) if absent/remote/dead.
func xaRtActEmitRecvMonitorPartOnto(acc any) any {
	return xaAsm(xaAsm(acc, label("rt_b_monitor"), movRi(1, 32)), call("rt_sb_chk_cap"), movRr(0, 7), andRi(0, 7), cmpRi(0, 5), jcc("ne", "rt_act_err_not_pid"), movRm(0, 7, -5), andRi(0, 248), cmpRi(0, 72), jcc("ne", "rt_act_err_not_pid"), xaRtProWith(5, 32), movMr(5, -40, 7), call("rt_enter_multicore"), call("rt_actor_ensure_self"), movMr(5, -56, 0), movRm(8, 5, -40), movRm(9, 8, 3), movMr(5, -72, 9), movRr(10, 9), shrRi(10, 32), movRrip(11, "rt_node_id"), cmpRr(10, 11), jcc("ne", "rt_mon_noproc"), movRr32(7, 9), call("rt_actor_lookup"), cmpRi(0, 0), jcc("e", "rt_mon_noproc"), movMr(5, -64, 0), xaRtActEmitMonPreallocLockOnto, call("rt_act_spin_lock"), movRm(8, 5, -64), movRm(1, 8, 40), cmpRi(1, 0), jcc("e", "rt_mon_unlk_np"), movRm(0, 5, -80), movRm(9, 5, -56), movRm(1, 9, 0), movMr(0, 0, 1), movRm(8, 5, -64), movRm(2, 8, 56), movMr(0, 8, 2), movMr(8, 56, 0), leaRm(7, 8, 48), call("rt_act_spin_unlock"), movRrip(0, "rt_val_t"), xaRtEpiOnto, label("rt_mon_unlk_np"), leaRm(7, 8, 48), xaRtActEmitMonUnlkFreeOnto, label("rt_mon_noproc"), leaRip(7, "rt_sym_noproc_cstr"), movRi(6, 6), call("rt_intern_buf"), movRr(7, 0), movRi(6, 7), call("rt_b_cons"), movRr(6, 0), movRm(7, 5, -40), call("rt_b_cons"), movMr(5, -48, 0), leaRip(7, "rt_sym_down_cstr"), movRi(6, 4), call("rt_intern_buf"), movRr(7, 0), movRm(6, 5, -48), call("rt_b_cons"), movMr(5, -48, 0), movRr(7, 0), movRi(6, 0), call("rt_msg_encode"), movRm(7, 5, -56), movRr(6, 0), call("rt_actor_push_msg"), movRrip(0, "rt_val_t"), xaRtEpiOnto)
}

// rdi=fd, rsi=bytes, rdx=count, r10=absolute monotonic deadline.
// sendto uses MSG_DONTWAIT | MSG_NOSIGNAL. ppoll gets the remaining portion
// of the one-second frame budget and sleeps without changing fd settings.
func xaRtActEmitTcpWriteOnto(acc any) any {
	return xaAsm(acc, label("rt_tcp_now_ns"), subRi(4, 16), movRi(7, 1), movRr(6, 4), movRi(0, 228), syscall(), cmpRi(0, 0), jcc("l", "rt_tcp_clock_return"), movRm(0, 4, 0), movRi(1, 1000000000), imulRr(0, 1), movRm(2, 4, 8), addRr(0, 2), label("rt_tcp_clock_return"), addRi(4, 16), ret(), label("rt_tcp_write_until"), push(5), movRr(5, 4), subRi(4, 64), movMr(5, -8, 7), movMr(5, -16, 6), movMr(5, -24, 2), movMr(5, -32, 10), movRi(1, 0), movMr(5, -48, 1), label("rt_tcp_write_retry"), movRm(0, 5, -24), cmpRi(0, 0), jcc("e", "rt_tcp_write_ok"), call("rt_tcp_now_ns"), cmpRi(0, 0), jcc("l", "rt_tcp_write_fail"), movRm(1, 5, -32), subRr(1, 0), cmpRi(1, 0), jcc("le", "rt_tcp_write_fail"), movMr(5, -40, 1), movRm(7, 5, -8), movRm(6, 5, -16), movRm(2, 5, -24), movRi(10, 16448), movRi(8, 0), movRi(9, 0), movRi(0, 44), syscall(), cmpRi(0, -4), jcc("e", "rt_tcp_write_retry"), cmpRi(0, -11), jcc("e", "rt_tcp_write_poll"), cmpRi(0, 0), jcc("le", "rt_tcp_write_fail"), movRm(1, 5, -16), addRr(1, 0), movMr(5, -16, 1), movRm(1, 5, -24), subRr(1, 0), movMr(5, -24, 1), jmp("rt_tcp_write_retry"), label("rt_tcp_write_poll"), call("rt_tcp_now_ns"), cmpRi(0, 0), jcc("l", "rt_tcp_write_fail"), movRm(1, 5, -32), subRr(1, 0), cmpRi(1, 0), jcc("le", "rt_tcp_write_fail"), cmpRi(1, 999999999), jcc("le", "rt_tcp_wp_nsok"), movRi(1, 999999999), label("rt_tcp_wp_nsok"), movMr(5, -40, 1), leaRm(7, 5, -56), movRm(0, 5, -8), movRi(2, 0), movXr32(7, 2, 0), movRi(0, 4), movRi(2, 1), movXr32(7, 2, 0), movRi(6, 1), leaRm(2, 5, -48), movRi(10, 0), movRi(8, 0), movRi(0, 271), syscall(), cmpRi(0, -4), jcc("e", "rt_tcp_write_retry"), cmpRi(0, 0), jcc("g", "rt_tcp_write_retry"), label("rt_tcp_write_fail"), movRi(0, -1), jmp("rt_tcp_write_return"), label("rt_tcp_write_ok"), movRi(0, 0), label("rt_tcp_write_return"), movRr(4, 5), pop(5), ret())
}

// rdi=stream lock, rsi=absolute frame deadline. Sleep at most one
// millisecond between acquisition attempts and recheck time after acquiring.
func xaRtActEmitTcpLockOnto(acc any) any {
	return xaAsm(acc, label("rt_tcp_lock_until"), push(5), movRr(5, 4), subRi(4, 32), movMr(5, -8, 7), movMr(5, -16, 6), movRi(0, 0), movMr(5, -32, 0), label("rt_tcp_lock_retry"), call("rt_tcp_now_ns"), cmpRi(0, 0), jcc("l", "rt_tcp_lock_fail"), movRm(1, 5, -16), subRr(1, 0), cmpRi(1, 0), jcc("le", "rt_tcp_lock_fail"), movRm(7, 5, -8), movRi(9, 1), lockXchgMr(7, 0, 9), testRr(9, 9), jcc("e", "rt_tcp_lock_acquired"), cmpRi(1, 1000000), jcc("be", "rt_tcp_lock_sleep"), movRi(1, 1000000), label("rt_tcp_lock_sleep"), movMr(5, -24, 1), leaRm(7, 5, -32), movRi(6, 0), movRi(0, 35), syscall(), cmpRi(0, -4), jcc("e", "rt_tcp_lock_retry"), testRr(0, 0), jcc("e", "rt_tcp_lock_retry"), jmp("rt_tcp_lock_fail"), label("rt_tcp_lock_acquired"), call("rt_tcp_now_ns"), cmpRi(0, 0), jcc("l", "rt_tcp_lock_expired"), movRm(1, 5, -16), cmpRr(0, 1), jcc("ae", "rt_tcp_lock_expired"), movRi(0, 0), jmp("rt_tcp_lock_return"), label("rt_tcp_lock_expired"), movRm(7, 5, -8), call("rt_act_spin_unlock"), label("rt_tcp_lock_fail"), movRi(0, -1), label("rt_tcp_lock_return"), movRr(4, 5), pop(5), ret())
}

// Emit rt_peer_lookup (256-bucket node registry), rt_read_exact (EINTR-safe loop), and rt_parse_ipv4 (localhost or dotted-quad).
func xaRtActEmitTcpHelpersOnto(acc any) any {
	return xaAsm(xaRtActEmitTcpWriteOnto(xaRtActEmitTcpLockOnto(acc)), label("rt_peer_lookup"), movRr(10, 7), leaRip(7, "rt_peer_lock"), call("rt_act_spin_lock"), movRr(1, 10), andRi(1, 255), leaRip(8, "xa_bss_base"), addRi(8, 44032), movRx64(0, 8, 1), label("rt_plk_loop"), cmpRi(0, 0), jcc("e", "rt_plk_done"), movRm(2, 0, 0), cmpRr(2, 10), jcc("e", "rt_plk_done"), movRm(0, 0, 24), jmp("rt_plk_loop"), label("rt_plk_done"), leaRip(7, "rt_peer_lock"), call("rt_act_spin_unlock"), ret(), label("rt_read_exact"), label("rt_rex_loop"), cmpRi(2, 0), jcc("le", "rt_rex_ok"), movRi(0, 0), syscall(), cmpRi(0, -4), jcc("e", "rt_rex_loop"), cmpRi(0, 0), jcc("le", "rt_rex_err"), addRr(6, 0), subRr(2, 0), jmp("rt_rex_loop"), label("rt_rex_ok"), movRi(0, 1), ret(), label("rt_rex_err"), movRi(0, 0), ret(), label("rt_parse_ipv4"), cmpRi(6, 9), jcc("ne", "rt_pip_quad"), movzxRm8(0, 7, 0), cmpRi(0, 108), jcc("ne", "rt_pip_quad"), movzxRm8(0, 7, 1), cmpRi(0, 111), jcc("ne", "rt_pip_quad"), movzxRm8(0, 7, 2), cmpRi(0, 99), jcc("ne", "rt_pip_quad"), movzxRm8(0, 7, 3), cmpRi(0, 97), jcc("ne", "rt_pip_quad"), movzxRm8(0, 7, 4), cmpRi(0, 108), jcc("ne", "rt_pip_quad"), movzxRm8(0, 7, 5), cmpRi(0, 104), jcc("ne", "rt_pip_quad"), movzxRm8(0, 7, 6), cmpRi(0, 111), jcc("ne", "rt_pip_quad"), movzxRm8(0, 7, 7), cmpRi(0, 115), jcc("ne", "rt_pip_quad"), movzxRm8(0, 7, 8), cmpRi(0, 116), jcc("ne", "rt_pip_quad"), movRi(0, 16777343), ret(), label("rt_pip_quad"), movRi(8, 0), movRi(1, 0), movRi(9, 0), movRi(10, 0), label("rt_pip_oloop"), cmpRr(9, 6), jcc("ae", "rt_pip_bad"), movzxRx8(2, 7, 9), subRi(2, 48), cmpRi(2, 0), jcc("l", "rt_pip_bad"), cmpRi(2, 9), jcc("g", "rt_pip_bad"), movRr(0, 2), addRi(9, 1), label("rt_pip_dloop"), cmpRr(9, 6), jcc("ae", "rt_pip_odone"), movzxRx8(2, 7, 9), subRi(2, 48), cmpRi(2, 0), jcc("l", "rt_pip_odone"), cmpRi(2, 9), jcc("g", "rt_pip_odone"), movRi(11, 10), imulRr(0, 11), addRr(0, 2), cmpRi(0, 255), jcc("g", "rt_pip_bad"), addRi(9, 1), jmp("rt_pip_dloop"), label("rt_pip_odone"), shlRcl(0), orRr(8, 0), addRi(1, 8), addRi(10, 1), cmpRi(10, 4), jcc("ae", "rt_pip_fin"), cmpRr(9, 6), jcc("ae", "rt_pip_bad"), movzxRx8(2, 7, 9), cmpRi(2, 46), jcc("ne", "rt_pip_bad"), addRi(9, 1), jmp("rt_pip_oloop"), label("rt_pip_fin"), cmpRr(9, 6), jcc("ne", "rt_pip_bad"), movRr(0, 8), ret(), label("rt_pip_bad"), movRi(0, -1), ret())
}

// Configure a 30-second SO_RCVTIMEO socket timeout on newly accepted TCP peer sockets.
func xaRtActEmitTalRcvtimeoOnto(acc any) any {
	return xaAsm(acc, movRi(1, 30), movMr(4, 0, 1), movRi(1, 0), movMr(4, 8, 1), movRr(7, 3), movRi(6, 1), movRi(2, 20), movRr(10, 4), movRi(8, 16), movRi(0, 54), syscall())
}

// Pre-validate every incoming TCP message payload via rt_tcp_validate_val (max 1024 symbols, exact length) before mailbox delivery.
func xaRtActEmitTclValCallOnto(acc any) any {
	return xaAsm(acc, label("rt_tcl_deliver"), movRm(8, 4, 16), leaRm(7, 8, 24), movRm(6, 8, 16), movRi(1, 4294967295), andRr(6, 1), addRr(6, 7), movRr(12, 6), subRi(4, 32), movRi(1, 1024), movMr(4, 0, 1), movRi(1, 262144), movMr(4, 8, 1), movRi(1, 65536), movMr(4, 16, 1), movRr(13, 4), movRi(2, 0), call("rt_tcp_validate_val"), addRi(4, 32), cmpRi(0, 0), jcc("e", "rt_tcl_bad_pkt"), cmpRr(0, 12), jcc("ne", "rt_tcl_bad_pkt"))
}

// Free a malformed TCP message buffer and tear down the offending peer connection.
func xaRtActEmitTclBadpktOnto(acc any) any {
	return xaAsm(acc, label("rt_tcl_bad_pkt"), movRm(7, 4, 16), call("rt_msg_free"), xaRtActEmitTclExitDecOnto)
}

// Emit rt_tcp_validate_val: structural wire validator verifying bounds, tags, and symbol/depth budgets without allocating.
func xaRtActEmitTvPrimOnto(acc any) any {
	return xaAsm(acc, label("rt_tcp_validate_val"), cmpRr(7, 6), jcc("ae", "rt_tv_err"), movRm(0, 13, 8), subRi(0, 1), cmpRi(0, 0), jcc("l", "rt_tv_err"), movMr(13, 8, 0), movzxRm8(0, 7, 0), addRi(7, 1), cmpRi(0, 0), jcc("e", "rt_tv_ret_r7"), cmpRi(0, 1), jcc("e", "rt_tv_int"), cmpRi(0, 8), jcc("e", "rt_tv_skip8"), cmpRi(0, 11), jcc("e", "rt_tv_skip8"), cmpRi(0, 3), jcc("e", "rt_tv_str"), cmpRi(0, 4), jcc("e", "rt_tv_sym"), cmpRi(0, 2), jcc("e", "rt_tv_big"), cmpRi(0, 5), jcc("e", "rt_tv_pair"), cmpRi(0, 6), jcc("e", "rt_tv_vec"), cmpRi(0, 7), jcc("e", "rt_tv_map"), cmpRi(0, 12), jcc("e", "rt_tv_i64v"), cmpRi(0, 13), jcc("e", "rt_tv_raws"), cmpRi(0, 14), jcc("e", "rt_tv_raws"), cmpRi(0, 15), jcc("e", "rt_tv_slice"), cmpRi(0, 16), jcc("e", "rt_tv_pvec32"), cmpRi(0, 17), jcc("e", "rt_tv_pvec32"), cmpRi(0, 18), jcc("e", "rt_tv_u8v"), cmpRi(0, 21), jcc("e", "rt_tv_f64v"), label("rt_tv_err"), movRi(0, 0), ret(), label("rt_tv_ret_r7"), movRr(0, 7), ret(), label("rt_tv_skip8"), leaRm(10, 7, 8), cmpRr(10, 6), jcc("a", "rt_tv_err"), movRr(0, 10), ret(), xaRtActEmitTvBytesOnto)
}

// Generate a wire-validator branch for packed typed vectors checking count bounds and remaining byte length.
func xaRtActEmitTvPvecOnto(lbl any, maxn any, shift any, acc any) any {
	buf := xaAsm(acc, label(lbl))
	buf_2 := xaAsm(buf, leaRm(10, 7, 4))
	buf_3 := xaAsm(buf_2, cmpRr(10, 6))
	buf_4 := xaAsm(buf_3, jcc("a", "rt_tv_err"))
	buf_5 := xaAsm(buf_4, movRi(1, 0))
	buf_6 := xaAsm(buf_5, movRx32(8, 7, 1))
	buf_7 := xaAsm(buf_6, cmpRi(8, maxn))
	buf_8 := xaAsm(buf_7, jcc("a", "rt_tv_err"))
	buf_9 := func() any { if (shift > 0) { return xaAsm(buf_8, shlRi(8, shift)) }; return buf_8 }()
	return xaAsm(buf_9, jmp("rt_tv_adv_r8"))
}

// Emit wire-validator branches for 61-bit fixnums, strings, budgeted symbols (<=4 KiB), slices, and packed vectors.
func xaRtActEmitTvBytesOnto(acc any) any {
	return xaAsm(acc, label("rt_tv_int"), leaRm(10, 7, 8), cmpRr(10, 6), jcc("a", "rt_tv_err"), movRm(1, 7, 0), movRr(8, 1), shlRi(8, 3), sarRi(8, 3), cmpRr(8, 1), jcc("ne", "rt_tv_err"), movRr(0, 10), ret(), label("rt_tv_str"), leaRm(10, 7, 4), cmpRr(10, 6), jcc("a", "rt_tv_err"), movRi(1, 0), movRx32(8, 7, 1), label("rt_tv_adv_r8"), movRr(1, 6), subRr(1, 10), cmpRr(8, 1), jcc("a", "rt_tv_err"), movRr(0, 10), addRr(0, 8), ret(), label("rt_tv_sym"), movRm(0, 13, 0), cmpRi(0, 0), jcc("le", "rt_tv_err"), subRi(0, 1), movMr(13, 0, 0), leaRm(10, 7, 4), cmpRr(10, 6), jcc("a", "rt_tv_err"), movRi(1, 0), movRx32(8, 7, 1), cmpRi(8, 4096), jcc("a", "rt_tv_err"), jmp("rt_tv_adv_r8"), xaRtActEmitTvPvecOnto("rt_tv_slice", 67108864, 0), xaRtActEmitTvPvecOnto("rt_tv_i64v", 33554432, 3), xaRtActEmitTvPvecOnto("rt_tv_f64v", 33554430, 3), xaRtActEmitTvPvecOnto("rt_tv_pvec32", 134217724, 2), xaRtActEmitTvPvecOnto("rt_tv_u8v", 268435456, 0), xaRtActEmitTvAggOnto)
}

// Emit the wire-validator branch for canonical BigInts (sign +/-1, 1..65536 limbs, non-zero top limb).
func xaRtActEmitTvAggOnto(acc any) any {
	return xaAsm(acc, label("rt_tv_big"), leaRm(10, 7, 12), cmpRr(10, 6), jcc("a", "rt_tv_err"), movRm(0, 7, 0), cmpRi(0, 1), jcc("e", "rt_tv_big_sok"), cmpRi(0, -1), jcc("ne", "rt_tv_err"), label("rt_tv_big_sok"), movRi(1, 2), movRx32(8, 7, 1), cmpRi(8, 0), jcc("e", "rt_tv_err"), cmpRi(8, 65536), jcc("a", "rt_tv_err"), movRr(9, 8), shlRi(9, 2), movRr(1, 6), subRr(1, 10), cmpRr(9, 1), jcc("a", "rt_tv_err"), subRi(8, 1), movRx32(0, 10, 8), cmpRi(0, 0), jcc("e", "rt_tv_err"), movRr(0, 10), addRr(0, 9), ret(), xaRtActEmitTvRecOnto)
}

// Emit the depth-bounded (<=256) iterative wire-validator branch for pair/list chains.
func xaRtActEmitTvRecOnto(acc any) any {
	return xaAsm(acc, label("rt_tv_pair"), cmpRi(2, 256), jcc("ae", "rt_tv_err"), push(5), movRr(5, 4), subRi(4, 32), movMr(5, -8, 6), addRi(2, 1), movMr(5, -16, 2), label("rt_tv_ploop"), call("rt_tcp_validate_val"), cmpRi(0, 0), jcc("e", "rt_tv_pop_err"), movRr(7, 0), movRm(6, 5, -8), cmpRr(7, 6), jcc("ae", "rt_tv_pop_err"), movzxRm8(0, 7, 0), cmpRi(0, 5), jcc("ne", "rt_tv_ptail"), movRm(0, 13, 8), subRi(0, 1), cmpRi(0, 0), jcc("l", "rt_tv_pop_err"), movMr(13, 8, 0), addRi(7, 1), movRm(2, 5, -16), jmp("rt_tv_ploop"), label("rt_tv_ptail"), movRm(2, 5, -16), call("rt_tcp_validate_val"), movRr(4, 5), pop(5), ret(), label("rt_tv_pop_err"), movRi(0, 0), movRr(4, 5), pop(5), ret(), xaRtActEmitTvSeqOnto)
}

// Emit depth-bounded wire-validator branches for vectors and HAMT map key-value sequences.
func xaRtActEmitTvSeqOnto(acc any) any {
	return xaAsm(acc, label("rt_tv_vec"), leaRm(10, 7, 4), cmpRr(10, 6), jcc("a", "rt_tv_err"), movRi(1, 0), movRx32(8, 7, 1), movRr(1, 6), subRr(1, 10), cmpRr(8, 1), jcc("a", "rt_tv_err"), movRm(1, 13, 8), cmpRr(8, 1), jcc("a", "rt_tv_err"), jmp("rt_tv_seq"), label("rt_tv_map"), leaRm(10, 7, 4), cmpRr(10, 6), jcc("a", "rt_tv_err"), movRi(1, 0), movRx32(8, 7, 1), movRr(1, 6), subRr(1, 10), shrRi(1, 1), cmpRr(8, 1), jcc("a", "rt_tv_err"), movRm(1, 13, 16), subRr(1, 8), cmpRi(1, 0), jcc("l", "rt_tv_err"), movMr(13, 16, 1), shlRi(8, 1), movRm(1, 13, 8), cmpRr(8, 1), jcc("a", "rt_tv_err"), label("rt_tv_seq"), cmpRi(2, 256), jcc("ae", "rt_tv_err"), push(5), movRr(5, 4), subRi(4, 32), movMr(5, -8, 6), addRi(2, 1), movMr(5, -16, 2), movMr(5, -24, 8), movRr(7, 10), label("rt_tv_sloop"), movRm(8, 5, -24), cmpRi(8, 0), jcc("e", "rt_tv_sdone"), subRi(8, 1), movMr(5, -24, 8), movRm(6, 5, -8), movRm(2, 5, -16), call("rt_tcp_validate_val"), cmpRi(0, 0), jcc("e", "rt_tv_pop_err"), movRr(7, 0), jmp("rt_tv_sloop"), label("rt_tv_sdone"), movRr(0, 7), movRr(4, 5), pop(5), ret(), xaRtActEmitTvRawsOnto)
}

// Emit the depth- and count-bounded wire-validator branch for unboxed f64/i64 struct records.
func xaRtActEmitTvRawsOnto(acc any) any {
	return xaAsm(acc, label("rt_tv_raws"), leaRm(10, 7, 4), cmpRr(10, 6), jcc("a", "rt_tv_err"), movRi(1, 0), movRx32(8, 7, 1), cmpRi(8, 33554432), jcc("a", "rt_tv_err"), shlRi(8, 3), movRr(1, 6), subRr(1, 10), cmpRr(8, 1), jcc("a", "rt_tv_err"), cmpRi(2, 256), jcc("ae", "rt_tv_err"), push(5), movRr(5, 4), subRi(4, 32), movMr(5, -8, 6), movMr(5, -16, 8), movRr(7, 10), addRi(2, 1), call("rt_tcp_validate_val"), cmpRi(0, 0), jcc("e", "rt_tv_pop_err"), movRm(6, 5, -8), cmpRr(0, 6), jcc("a", "rt_tv_pop_err"), movRr(1, 6), subRr(1, 0), movRm(8, 5, -16), cmpRr(8, 1), jcc("a", "rt_tv_pop_err"), addRr(0, 8), movRr(4, 5), pop(5), ret())
}

// ---- Authenticated, loopback-by-default TCP actor transport (security hardening) ----
// rt_nsec_env_get: rdi = NUL-terminated "NAME=" key, rsi = key length
//   -> rax = pointer to the value inside the process envp (0 if absent), rdx = value length.
// Clobbers rcx, r8-r11. First match wins (getenv semantics). Used for ALIEN_NODE_COOKIE / ALIEN_NODE_BIND.
func xaRtActEmitNetEnvOnto(acc any) any {
	return xaSysEmitGroup("nsec-env", acc)
}

// rt_nsec_cookie: -> rax = pointer to the ALIEN_NODE_COOKIE value, rdx = its length; rax = 0 if the
//   variable is missing or its length is outside 16..256 bytes. Clobbers rcx, rdi, rsi, r8-r11.
// rt_nsec_cookie_req: same, but raises a Lisp error (rt_fatal) when no valid cookie is configured.
// rt_nsec_bind_addr: -> rax = IPv4 bind address (network order, as a little-endian dword) for node-listen:
//   127.0.0.1 unless the ALIEN_NODE_BIND opt-in env var holds a valid dotted-quad (raises an error otherwise).
func xaRtActEmitNetCookieOnto(acc any) any {
	return xaSysEmitGroup("nsec-cookie", acc)
}

// Inline call used at the top of node-listen / node-connect: raise a Lisp error unless ALIEN_NODE_COOKIE is valid.
func xaRtActEmitNetCookieReqOnto(acc any) any {
	return xaAsm(acc, call("rt_nsec_cookie_req"))
}

// node-listen: resolve the bind address up front (127.0.0.1 unless the ALIEN_NODE_BIND opt-in is set; an invalid
// value raises before any socket exists, so no fd can leak) and keep it in [rbp-104].
func xaRtActEmitNlBindChkOnto(acc any) any {
	buf := xaAsm(acc, call("rt_nsec_bind_addr"))
	return xaAsm(buf, movMr(5, -104, 0))
}

// node-listen: patch the resolved sin_addr into the sockaddr_in at [rbp-96] (bytes 4..7).
func xaRtActEmitNlBindOnto(acc any) any {
	return xaAsm(acc, movRm(0, 5, -104), shlRi(0, 32), movRm(2, 5, -96), orRr(2, 0), movMr(5, -96, 2))
}

// Connection thread entry: run the mutual challenge-response handshake (rt_nsec_server_hs) BEFORE any frame is parsed
// or any message memory is allocated; drop the connection (rt_tcl_nodec) unless it returns 1.  When the authenticated-connection
// budget (rt_tcp_conn_cnt >= 128) is already exhausted the connection is rejected BEFORE the greeting is sent (the connector sees
// a clean EOF -> "listener at capacity").  rt_nsec_server_hs itself releases the slot and reserves the budget atomically before
// replying, so on success (rax=1) both are already done and rt_tcl_exit later returns the budget.
func xaRtActEmitTclHandshakeOnto(acc any) any {
	return xaAsm(acc, leaRip(8, "rt_tcp_conn_cnt"), movRm(0, 8, 0), cmpRi(0, 128), jcc("ae", "rt_tcl_hsrej"), movRr(7, 14), call("rt_nsec_server_hs"), movRr(3, 0), cmpRi(0, 1), jcc("e", "rt_tcl_hsok"), label("rt_tcl_hsrej"), movRr(7, 14), call("rt_hs_rel"), jmp("rt_tcl_nodec"), label("rt_tcl_hsok"), call("rt_cpend_claim"), movMr(4, 32, 0), movRi(0, 0), movMr(4, 40, 0), movRi(0, 1), movMr(4, 48, 0))
}

// Pre-auth handshake slots (rt_hs_slots, 32 qwords).  Slot value v = fd+1 (so fd 0 is representable and 0 is the only free marker):
//   0        free
//   v        handshaking (owned by the connection thread of fd)
//   v|2^40   eviction in progress: an evictor CAS'd v -> v|E and is about to call shutdown(fd)
//   v|2^41   evicted: shutdown(fd) is done; the victim may now clear the slot and close fd
// Every transition is a CAS (or an xchg that only the unique owner of that state may perform).
// The accept thread registers every new connection (rt_hs_reg(rdi=fd) -> rax=1/0, CAS 0 -> v); when all 32 slots are busy it
// evicts a handshaking peer round-robin (CAS v -> v|E, shutdown(fd), CAS v|E -> v|D, wait for the victim to clear the slot,
// CAS 0 -> its own v, restarting the registration if another registrar won the freed slot), so idle unauthenticated
// sockets can never starve a legitimate connector and never consume the authenticated-connection budget (rt_tcp_conn_cnt).
// Eviction/fd-reuse race: the victim thread never closes fd until rt_hs_rel has cleared its slot, and rt_hs_rel on seeing
// v|E spin-yields until the evictor has published v|D (i.e. until after shutdown(fd) returned); so the evictor's shutdown
// always hits the victim's still-open socket and can never hit a recycled fd number.
// rt_hs_rel(rdi=fd) -> rax=1 iff the slot was released un-evicted (CAS v -> 0), 0 if it was evicted (slot is cleared) or absent.
// The server handshake releases the slot with this CAS BEFORE it sends the server MAC, so a peer that has seen success can
// no longer be evicted, and an evicted peer never sees success.
func xaRtActEmitHsSlotsOnto(acc any) any {
	return xaSysEmitGroup("hs-slots", acc)
}

// Emit the Alien-S hs-rel group releasing or completing eviction on a pre-auth TCP handshake slot.
func xaRtActEmitHsRelOnto(acc any) any {
	return xaSysEmitGroup("hs-rel", acc)
}

// node-connect: right after connect() succeeds run the mutual handshake (rt_nsec_client_hs: verify the listener before
// anything else is sent); on failure close the socket and raise a Lisp error, so no frame ever reaches an unauthenticated peer.
func xaRtActEmitNcoHandshakeOnto(acc any) any {
	return xaAsm(acc, movRm(7, 5, -72), call("rt_nsec_client_hs"), cmpRi(0, 1), jcc("e", "rt_nsec_nco_ok"), movRr(9, 0), movRm(7, 5, -72), movRi(0, 3), syscall(), leaRip(7, "rt_nsec_msg_auth"), leaRip(8, "rt_nsec_msg_cap"), cmpRi(9, 2), cmovcc("e", 7, 8), leaRip(8, "rt_nsec_msg_to"), cmpRi(9, 3), cmovcc("e", 7, 8), leaRip(8, "rt_nsec_msg_sh"), cmpRi(9, 4), cmovcc("e", 7, 8), leaRip(8, "rt_nsec_msg_rst"), cmpRi(9, 5), cmovcc("e", 7, 8), jmp("rt_fatal"), label("rt_nsec_nco_ok"))
}

// Emit a list of 64-bit integer literals as consecutive .data quad words.
func xaRtActEmitQuadsOnto(xs any, acc any) any {
	if (xs == nil) {
		return acc
	} else {
		return xaRtActEmitQuadsOnto(alTail(xs), xaAsm(acc, quadData(alHead(xs))))
	}
}

// Pack an even-length list of 32-bit unsigned constants into little-endian 64-bit .data quad words.
func xaRtActEmitU32sOnto(xs any, acc any) any {
	if (xs == nil) {
		return acc
	} else {
		w0 := alHead(xs)
		w1 := nth(1, xs)
		q := ((w1 * 4294967296) + w0)
		return xaRtActEmitU32sOnto(alTail(alTail(xs)), xaAsm(acc, quadData(q)))
	}
}

// Return the 64 FIPS 180-4 SHA-256 round constants K[0..63].
func xaRtActShaKList() any {
	return []any{1116352408, 1899447441, 3049323471, 3921009573, 961987163, 1508970993, 2453635748, 2870763221, 3624381080, 310598401, 607225278, 1426881987, 1925078388, 2162078206, 2614888103, 3248222580, 3835390401, 4022224774, 264347078, 604807628, 770255983, 1249150122, 1555081692, 1996064986, 2554220882, 2821834349, 2952996808, 3210313671, 3336571891, 3584528711, 113926993, 338241895, 666307205, 773529912, 1294757372, 1396182291, 1695183700, 1986661051, 2177026350, 2456956037, 2730485921, 2820302411, 3259730800, 3345764771, 3516065817, 3600352804, 4094571909, 275423344, 430227734, 506948616, 659060556, 883997877, 958139571, 1322822218, 1537002063, 1747873779, 1955562222, 2024104815, 2227730452, 2361852424, 2428436474, 2756734187, 3204031479, 3329325298}
}

// Return the 8 FIPS 180-4 SHA-256 initial hash state words H0[0..7].
func xaRtActShaH0List() any {
	return []any{1779033703, 3144134277, 1013904242, 2773480762, 1359893119, 2600822924, 528734635, 1541459225}
}

// Data for the mutual challenge-response handshake and SHA-256: protocol magic/version, MAC direction labels,
// error strings, the FIPS 180-4 round constants K[0..63] and initial hash H0[0..7] (32-bit values in qword slots).
func xaRtActEmitNetDataOnto(acc any) any {
	return xaAsm(acc, xaRtDataQ("rt_remote_pend", 0), xaRtDataQ("rt_xf_blk_lock", 0), xaRtDataQ("rt_xf_blk_head", 0), xaRtDataQ("rt_xf_blk_cnt", 0), xaRtDataCstr("rt_msg_pid_range", "make-pid expects node and local ids in 0..4294967295\n"), xaRtDataCstr("rt_nsec_magic", "ALNODE02"), xaRtDataCstr("rt_nsec_lbl_c", "ALNODE-C"), xaRtDataCstr("rt_nsec_lbl_s", "ALNODE-S"), xaRtDataCstr("rt_nsec_ck_key", "ALIEN_NODE_COOKIE="), xaRtDataCstr("rt_nsec_bind_key", "ALIEN_NODE_BIND="), xaRtDataCstr("rt_nsec_msg_ck", "node-listen/node-connect require env ALIEN_NODE_COOKIE (shared secret, 16..256 bytes)\n"), xaRtDataCstr("rt_nsec_msg_bind", "ALIEN_NODE_BIND must be a dotted-quad IPv4 address (node-listen binds 127.0.0.1 by default)\n"), xaRtDataCstr("rt_nsec_msg_cap", "node-connect: listener closed or refused the connection (listener at capacity, or not an Alien node); retry later\n"), xaRtDataCstr("rt_nsec_msg_to", "node-connect: timed out waiting for the listener's handshake greeting (not an Alien node, or listener overloaded)\n"), xaRtDataCstr("rt_nsec_msg_sh", "node-connect: truncated handshake greeting (listener closed the connection or timed out mid-greeting; not an Alien node?)\n"), xaRtDataCstr("rt_nsec_msg_rst", "node-connect: network error while reading the listener's handshake greeting (connection reset)\n"), xaRtDataCstr("rt_nsec_msg_auth", "node-connect: peer failed ALIEN_NODE_COOKIE authentication (wrong cookie, not an Alien node, or handshake timeout)\n"), xaRtDataBclo("rt_clo_sha256", "rt_b_sha256", 1), xaRtDataBclo("rt_clo_hmac_sha256", "rt_b_hmac_sha256", 2), label("rt_nsec_sha_h0"), xaRtActEmitQuadsOnto(xaRtActShaH0List()), label("rt_nsec_sha_k"), xaRtActEmitQuadsOnto(xaRtActShaKList()), align8(), label("rt_nsec_shani_shuf"), xaRtActEmitU32sOnto([]any{66051, 67438087, 134810123, 202182159}), label("rt_nsec_sha_k32"), xaRtActEmitU32sOnto(xaRtActShaKList()))
}

// SHA-256 (FIPS 180-4) on 32-bit words kept zero-extended in 64-bit registers; no rotate op exists so ror = shr|shl+mask.
// ctx = state[8 qwords] | block[64] | u64 total length | u64 buffered bytes (144 bytes, caller-provided).
// rt_nsec_sha_init(rdi=ctx) / rt_nsec_sha_update(rdi=ctx, rsi=ptr, rdx=len) / rt_nsec_sha_final(rdi=ctx, rsi=out32)
// / rt_nsec_sha_block(rdi=ctx, rsi=block64). Leaf-style: clobber only rax rcx rdx rsi rdi r8-r11, use the stack.
// rt_nsec_sha_block: one SHA-256 compression (message schedule + 64 rounds), W[64] and working vars on the stack.
// (xa-rt-act-emit-sha-block-onto continued, part 2)
// (xa-rt-act-emit-sha-block-onto continued, part 3)
// rt_nsec_sha_update: incremental absorb with 64-byte block buffering.
// rt_nsec_sha_final: padding (0x80, zeros, 64-bit big-endian bit length) and big-endian digest output.
// rt_nsec_hmac(rdi=key, rsi=keylen, rdx=msg, rcx=msglen, r8=out32): HMAC-SHA256 (RFC 2104); keys longer than the 64-byte block
// are hashed first. rt_nsec_ct_eq(rdi=a, rsi=b, rdx=len) -> rax=1 iff equal, branch-free over all bytes (constant time).
// (xa-rt-act-emit-hmac-onto continued, part 2)
// rt_nsec_ct_eq: constant-time equality (XOR/OR accumulator over the full length).
// rt_nsec_mac(rdi=&label8, rsi=&N1(32), rdx=&N2(32), rcx=out32) -> rax=1/0: out = HMAC-SHA256(ALIEN_NODE_COOKIE, label || N1 || N2).
func xaRtActEmitMacOnto(acc any) any {
	return xaSysEmitGroup("nsec-mac", acc)
}

// rt_nsec_server_hs(rdi=fd) -> rax=1/0. Listener side of the mutual handshake (cookie never sent):
//   S->C: "ALNODE02" | Ns(32, getrandom)        C->S: Nc(32, getrandom) | HMAC(cookie, "ALNODE-C" | Ns | Nc)
//   S verifies in constant time, then S->C: HMAC(cookie, "ALNODE-S" | Nc | Ns).  SO_RCVTIMEO 5 s on handshake, restored to 30 s on success.
func xaRtActEmitServerHsOnto(acc any) any {
	return xaSysEmitGroup("nsec-server-hs", acc)
}

// rt_nsec_client_hs(rdi=fd) -> rax=1/0. Connector side: verifies the listener's HMAC(cookie, "ALNODE-S" | Nc | Ns)
// in constant time BEFORE returning success, so a fake listener learns nothing usable and cannot be mistaken for a peer.
func xaRtActEmitClientHsOnto(acc any) any {
	return xaSysEmitGroup("nsec-client-hs", acc)
}

// Builtins (sha256 str) and (hmac-sha256 key msg): 32-byte raw digest as an immutable string (no capability required).
// Inside xa-jit-sandbox (gs:320 == 2) they charge step fuel of 1 + len/64 (one unit per SHA-256 block) so hashing cannot hide CPU time.
// (xa-rt-act-emit-sha-builtins-onto continued, part 2)
// Emit one 4-round Intel SHA-NI group g (0..15) with interleaved message schedule expansion.
// Expects rsi=block64, r8=&K32[0], xmm1=STATE0[A,B,E,F], xmm2=STATE1[C,D,G,H], xmm8=SHUF_MASK.
func xaRtActEmitShaniGroupOnto(g any, acc any) any {
	m0 := (3 + (g & 3))
	m1 := (3 + ((g + 1) & 3))
	m3 := (3 + ((g + 3) & 3))
	koff := (g * 16)
	a1 := func() any { if (g < 4) { return xaAsm(acc, movdquXm(m0, 6, koff), pshufbXx(m0, 8)) }; return acc }()
	a2 := xaAsm(a1, movdquXm(0, 8, koff), padddXx(0, m0), sha256rnds2Xx(2, 1))
	a3 := func() any { if ((g >= 3) && (g <= 14)) { return xaAsm(a2, movdqaXx(7, m0), palignrXxi(7, m3, 4), padddXx(m1, 7), sha256msg2Xx(m1, m0)) }; return a2 }()
	a4 := xaAsm(a3, pshufdXxi(0, 0, 14), sha256rnds2Xx(1, 2))
	if ((g >= 1) && (g <= 12)) {
		return xaAsm(a4, sha256msg1Xx(m3, m0))
	} else {
		return a4
	}
}

// Tail-recursively emit all 16 4-round SHA-NI groups (rounds 0..63).
func xaRtActEmitShaniGroupsLoop(g any, acc any) any {
	if (g >= 16) {
		return acc
	} else {
		return xaRtActEmitShaniGroupsLoop((g + 1), xaRtActEmitShaniGroupOnto(g, acc))
	}
}

// Emit the shared 64-round SHA-NI block compression core (saves initial STATE0/STATE1 in xmm9/xmm10 and adds back).
// Preserves all GPRs and xmm8; clobbers xmm0, xmm3..7, xmm9..10 and updates xmm1/xmm2 in place.
func xaRtActEmitShani64roundsOnto(acc any) any {
	__th_1 := xaAsm(acc, movdqaXx(9, 1), movdqaXx(10, 2))
	__th_2 := xaRtActEmitShaniGroupsLoop(0, __th_1)
	__th_3 := xaOp2("paddd-xx", 1, 9, __th_2)
	return xaOp2("paddd-xx", 2, 10, __th_3)
}

// Emit legacy rt_nsec_sha_block(rdi=ctx, rsi=block64): CPUID-gated SHA-NI fast path with scalar fallback.
// Frameless leaf: clobbers only rax, rcx, r8, and xmm0..xmm10; preserves all callee-saved registers.
func xaRtActEmitShaniBlockOnto(acc any) any {
	return xaAsm(acc, label("rt_nsec_sha_block"), movRrip(0, "rt_has_sha_ni"), cmpRi(0, 0), jcc("e", "rt_nsec_sha_block_scalar"), movdquXm(4, 7, 0), movdquXm(5, 7, 16), movdquXm(6, 7, 32), movdquXm(7, 7, 48), pshufdXxi(4, 4, 32), pshufdXxi(6, 6, 32), movdqaXx(1, 6), punpckhqdqXx(1, 4), pshufdXxi(5, 5, 32), pshufdXxi(7, 7, 32), movdqaXx(2, 7), punpckhqdqXx(2, 5), leaRip(8, "rt_nsec_shani_shuf"), movdquXm(8, 8, 0), leaRip(8, "rt_nsec_sha_k32"), xaRtActEmitShani64roundsOnto, movqRx(0, 1), movRr(1, 0), shrRi(1, 32), movRr32(0, 0), movMr(7, 32, 1), movMr(7, 40, 0), pshufdXxi(1, 1, 14), movqRx(0, 1), movRr(1, 0), shrRi(1, 32), movRr32(0, 0), movMr(7, 0, 1), movMr(7, 8, 0), movqRx(0, 2), movRr(1, 0), shrRi(1, 32), movRr32(0, 0), movMr(7, 48, 1), movMr(7, 56, 0), pshufdXxi(2, 2, 14), movqRx(0, 2), movRr(1, 0), shrRi(1, 32), movRr32(0, 0), movMr(7, 16, 1), movMr(7, 24, 0), ret())
}

// Emit all Alien-S cryptographic and handshake groups (SHA-256, HMAC-SHA256, server/client handshakes, handshake slots, builtins).
func xaRtActEmitNetCryptoOnto(acc any) any {
	__th_1 := acc
	__th_2 := xaRtActEmitShaniBlockOnto(__th_1)
	__th_3 := xaSysEmitGroup("sha-core", __th_2)
	__th_4 := xaRtActEmitMacOnto(__th_3)
	__th_5 := xaRtActEmitServerHsOnto(__th_4)
	__th_6 := xaRtActEmitClientHsOnto(__th_5)
	__th_7 := xaRtActEmitHsSlotsOnto(__th_6)
	__th_8 := xaRtActEmitHsRelOnto(__th_7)
	return xaSysEmitGroup("sha-builtins", __th_8)
}

// Emit rt_b_node_listen: require cookie/bind address, open SO_REUSEADDR TCP listener, and clone the accept thread.
func xaRtActEmitNodeListenOnto(acc any) any {
	return xaAsm(acc, xaRtActEmitSbNospawnOnto("rt_b_node_listen"), testRi(7, 7), jcc("ne", "rt_act_err_not_num"), testRi(6, 7), jcc("ne", "rt_act_err_not_num"), sarRi(7, 3), cmpRi(7, 0), jcc("l", "rt_act_err_oob"), sarRi(6, 3), cmpRi(6, 0), jcc("l", "rt_act_err_oob"), cmpRi(6, 65535), jcc("g", "rt_act_err_oob"), xaRtProWith(3, 80), movMr(5, -40, 7), movMr(5, -48, 6), xaRtActEmitNetCookieReqOnto, xaRtActEmitNlBindChkOnto, call("rt_enter_multicore"), call("rt_actor_ensure_self"), movRm(0, 5, -40), movRipr("rt_node_id", 0), movRm(1, 5, -48), movRipr("rt_listen_port", 1), shlRi(0, 32), movRgs(2, 8), movRr32(2, 2), orRr(0, 2), movGsr(8, 0), movRi(0, 41), movRi(7, 2), movRi(6, 524289), movRi(2, 0), syscall(), cmpRi(0, 0), jcc("l", "rt_act_err_net"), movMr(5, -56, 0), movRi(1, 1), movMr(5, -72, 1), movRr(7, 0), movRi(6, 1), movRi(2, 2), leaRm(10, 5, -72), movRi(8, 4), movRi(0, 54), syscall(), movRi(0, 0), movMr(5, -96, 0), movMr(5, -88, 0), movRi(0, 2), movMr8(5, -96, 0), movRm(1, 5, -48), movRr(2, 1), shrRi(2, 8), movMr8(5, -94, 2), movMr8(5, -93, 1), xaRtActEmitNlBindOnto, movRm(7, 5, -56), leaRm(6, 5, -96), movRi(2, 16), movRi(0, 49), syscall(), cmpRi(0, 0), jcc("l", "rt_nli_fail"), movRm(7, 5, -56), movRi(6, 64), movRi(0, 50), syscall(), cmpRi(0, 0), jcc("l", "rt_nli_fail"), movRm(0, 5, -56), movRipr("rt_listen_fd", 0), movRi(0, 9), movRi(7, 0), movRi(6, xaRtTlsSize()), movRi(2, 3), movRi(10, 34), movRi(8, -1), movRi(9, 0), syscall(), cmpRi(0, 0), jcc("l", "rt_act_err_clone"), movMr(5, -64, 0), movRr(6, 0), addRi(6, 65520), movRm(1, 5, -56), movMr(6, 0, 1), movMr(6, 8, 0), movRi(0, 56), movRi(7, 69376), movRi(2, 0), movRi(10, 0), movRi(8, 0), syscall(), cmpRi(0, 0), jcc("e", "rt_tcp_accept_loop"), jcc("l", "rt_act_err_clone"), movRrip(0, "rt_val_t"), xaRtEpiOnto, label("rt_nli_fail"), movRm(7, 5, -56), movRi(0, 3), syscall(), jmp("rt_act_err_net"))
}

// Emit rt_tcp_accept_loop and rt_tcp_conn_loop: per-connection mutual handshake, backpressure, validation, and local delivery.
func xaRtActEmitTcpWorkersOnto(acc any) any {
	return xaAsm(acc, label("rt_tcp_accept_loop"), movRm(14, 4, 0), movRm(15, 4, 8), xaRtActEmitSetPrivGsOnto(16), label("rt_tal_loop"), movRr(7, 14), movRi(6, 0), movRi(2, 0), xaRtActEmitAccept4Onto, syscall(), cmpRi(0, -4), jcc("e", "rt_tal_loop"), cmpRi(0, 0), jcc("l", "rt_tal_err"), xaRtActEmitTalCapOnto, movRi(1, 1), movMr(4, 0, 1), movRr(7, 3), movRi(6, 6), movRi(2, 1), movRr(10, 4), movRi(8, 4), movRi(0, 54), syscall(), xaRtActEmitTalRcvtimeoOnto, movRi(0, 9), movRi(7, 0), movRi(6, xaRtTlsSize()), movRi(2, 3), movRi(10, 34), movRi(8, -1), movRi(9, 0), syscall(), cmpRi(0, 0), jcc("l", "rt_tal_clfd"), movRr(6, 0), addRi(6, 65520), movMr(6, 0, 3), movMr(6, 8, 0), movMr(4, 8, 0), movRi(0, 56), movRi(7, 69376), movRi(2, 0), movRi(10, 0), movRi(8, 0), syscall(), cmpRi(0, 0), jcc("e", "rt_tcp_conn_loop"), jcc("ge", "rt_tal_loop"), movRm(7, 4, 8), movRi(6, xaRtTlsSize()), movRi(0, 11), syscall(), xaRtActEmitTalClfdDecOnto, movRr(7, 3), movRi(0, 3), syscall(), jmp("rt_tal_loop"), xaRtActEmitTalErrOnto, label("rt_tal_exit"), movRr(7, 15), movRi(6, xaRtTlsSize()), movRi(0, 11), syscall(), movRi(0, 60), movRi(7, 0), syscall(), label("rt_tcp_conn_loop"), movRm(14, 4, 0), movRm(15, 4, 8), xaRtActEmitSetPrivGsOnto(64), xaRtActEmitTclHandshakeOnto, label("rt_tcl_loop"), movRr(7, 14), movRr(6, 4), movRi(2, 12), call("rt_read_exact"), cmpRi(0, 0), jcc("e", "rt_tcl_exit"), movRi(1, 0), xaRtActEmitTclLenCapOnto, movRm(2, 4, 4), movMr(4, 24, 2), movRr(7, 3), xaRtActEmitTclMsgAllocOnto, movMr(4, 16, 0), xaRtActEmitTclMarkRemOnto, cmpRi(3, 0), jcc("le", "rt_tcl_deliver"), movRr(7, 14), leaRm(6, 0, 24), movRr(2, 3), call("rt_read_exact"), cmpRi(0, 0), jcc("ne", "rt_tcl_deliver"), movRm(7, 4, 16), call("rt_msg_free"), jmp("rt_tcl_exit"), xaRtActEmitTclValCallOnto, movRm(8, 4, 24), movRr(9, 8), shrRi(9, 32), movRrip(10, "rt_node_id"), cmpRr(9, 10), jcc("ne", "rt_tcl_drop"), movRr32(7, 8), call("rt_actor_lookup"), cmpRi(0, 0), jcc("e", "rt_tcl_drop"), movRm(1, 0, 40), cmpRi(1, 0), jcc("e", "rt_tcl_drop"), movRr(7, 0), movRm(6, 4, 16), xaRtActEmitSendSafeOnto("rt_tcl_drop"), jmp("rt_tcl_loop"), label("rt_tcl_drop"), movRm(7, 4, 16), call("rt_msg_free"), jmp("rt_tcl_loop"), xaRtActEmitTclBadpktOnto, movRr(7, 14), movRi(0, 3), syscall(), movRr(7, 15), movRi(6, xaRtTlsSize()), movRi(0, 11), syscall(), movRi(0, 60), movRi(7, 0), syscall(), xaRtActEmitTvPrimOnto)
}

// Emit rt_b_node_connect: connect TCP_NODELAY socket, authenticate peer via client handshake, and publish/update peer table.
func xaRtActEmitNodeConnectOnto(acc any) any {
	return xaAsm(acc, xaRtActEmitSbNospawnOnto("rt_b_node_connect"), testRi(7, 7), jcc("ne", "rt_act_err_not_num"), testRi(2, 7), jcc("ne", "rt_act_err_not_num"), movRr(0, 6), andRi(0, 7), cmpRi(0, 2), jcc("ne", "rt_act_err_not_str"), sarRi(7, 3), cmpRi(7, 0), jcc("l", "rt_act_err_oob"), sarRi(2, 3), cmpRi(2, 1), jcc("l", "rt_act_err_oob"), cmpRi(2, 65535), jcc("g", "rt_act_err_oob"), xaRtProWith(4, 80), movMr(5, -40, 6), movMr(5, -48, 7), movMr(5, -56, 2), xaRtActEmitNetCookieReqOnto, call("rt_enter_multicore"), call("rt_actor_ensure_self"), movRm(8, 5, -40), leaRm(7, 8, 14), movRm(6, 8, 6), call("rt_parse_ipv4"), cmpRi(0, 0), jcc("l", "rt_act_err_net"), movMr(5, -64, 0), movRi(0, 41), movRi(7, 2), movRi(6, 524289), movRi(2, 0), syscall(), cmpRi(0, 0), jcc("l", "rt_act_err_net"), movMr(5, -72, 0), movRi(1, 1), movMr(5, -80, 1), movRr(7, 0), movRi(6, 6), movRi(2, 1), leaRm(10, 5, -80), movRi(8, 4), movRi(0, 54), syscall(), movRi(0, 0), movMr(5, -104, 0), movMr(5, -96, 0), movRi(0, 2), movMr8(5, -104, 0), movRm(1, 5, -56), movRr(2, 1), shrRi(2, 8), movMr8(5, -102, 2), movMr8(5, -101, 1), movRm(1, 5, -64), leaRm(8, 5, -100), movRi(9, 0), movXr32(8, 9, 1), label("rt_nco_conn"), movRm(7, 5, -72), leaRm(6, 5, -104), movRi(2, 16), movRi(0, 42), syscall(), cmpRi(0, -4), jcc("e", "rt_nco_conn"), cmpRi(0, 0), jcc("l", "rt_nco_fail"), xaRtActEmitNcoHandshakeOnto, leaRip(7, "rt_peer_lock"), call("rt_act_spin_lock"), movRm(10, 5, -48), movRr(1, 10), andRi(1, 255), leaRip(8, "xa_bss_base"), addRi(8, 44032), movRx64(0, 8, 1), label("rt_nco_find"), cmpRi(0, 0), jcc("e", "rt_nco_new"), movRm(2, 0, 0), cmpRr(2, 10), jcc("e", "rt_nco_upd"), movRm(0, 0, 24), jmp("rt_nco_find"), label("rt_nco_upd"), xaRtActEmitNcoUpdLockOnto, movRm(2, 5, -72), movMr(0, 8, 2), cmpRi(11, 0), jcc("l", "rt_nco_upd_unlk"), movRr(7, 11), movRi(0, 3), syscall(), xaRtActEmitNcoUpdUnlkOnto, xaRtActEmitNcoNewAllocOnto, movRm(10, 5, -48), movMr(0, 0, 10), movRm(2, 5, -72), movMr(0, 8, 2), movRi(2, 0), movMr(0, 16, 2), movRr(1, 10), andRi(1, 255), leaRip(8, "xa_bss_base"), addRi(8, 44032), movRx64(2, 8, 1), movMr(0, 24, 2), movXr64(8, 1, 0), leaRip(7, "rt_peer_lock"), call("rt_act_spin_unlock"), label("rt_nco_ok"), movRrip(0, "rt_val_t"), xaRtEpiOnto, label("rt_nco_fail"), movRm(7, 5, -72), movRi(0, 3), syscall(), jmp("rt_act_err_net"))
}

// Emit rt_pool_ensure_init: lazily spawn 1..7 thread-pool workers with guarded 2 MiB stacks under double-checked pool lock.
func xaRtActEmitPoolInitOnto(acc any) any {
	return xaAsm(acc, label("rt_pool_ensure_init"), leaRip(8, "xa_bss_base"), addRi(8, 46592), movRm(0, 8, 8), cmpRi(0, 0), jcc("ne", "rt_pei_fastret"), xaRtProWith(3, 176), leaRip(8, "xa_bss_base"), addRi(8, 46592), movMr(5, -40, 8), leaRm(7, 8, 0), call("rt_act_spin_lock"), movRm(8, 5, -40), movRm(0, 8, 8), cmpRi(0, 0), jcc("ne", "rt_pei_unlock"), xaRtActEmitPeiNcpuOnto, movRi(0, 0), movMr(5, -48, 0), label("rt_pei_sloop"), movRm(9, 5, -48), movRm(10, 5, -64), cmpRr(9, 10), jcc("ae", "rt_pei_sdone"), movRi(0, 9), movRi(7, 0), movRi(6, 2097152), movRi(2, 3), movRi(10, 34), movRi(8, -1), movRi(9, 0), syscall(), cmpRi(0, 0), jcc("l", "rt_pei_err_unlk"), xaRtActEmitPeiSaveStkOnto, addRi(6, 2097136), movRi(0, 56), movRi(7, 69376), movRi(2, 0), movRi(10, 0), movRi(8, 0), syscall(), cmpRi(0, 0), jcc("e", "rt_pool_worker_entry"), jcc("l", "rt_pei_err_unmap"), movRm(9, 5, -48), addRi(9, 1), movMr(5, -48, 9), jmp("rt_pei_sloop"), label("rt_pei_sdone"), movRm(8, 5, -40), movRi(0, 1), movMr(8, 8, 0), label("rt_pei_unlock"), movRm(8, 5, -40), leaRm(7, 8, 0), call("rt_act_spin_unlock"), xaRtEpiOnto, label("rt_pei_fastret"), xaRtActEmitPeiErrsOnto)
}

// Emit local-only closure wire encoder (opcode 20, requires local flag bit 1) serializing code ptr, arity, self, and env.
func xaRtActEmitMsgLocalExtOnto(acc any) any {
	return xaAsm(acc, label("rt_mev_clo"), movRm(1, 7, 24), testRi(1, 2), jcc("e", "rt_act_err_msg"), push(5), movRr(5, 4), subRi(4, 32), movMr(5, -8, 7), movMr(5, -16, 6), movRm(1, 6, 20), movMr(5, -24, 1), movRi(1, 0), movMr(5, -32, 1), movRi(6, 20), call("rt_menc_u8"), movRm(7, 5, -8), movRm(8, 5, -16), movRm(6, 8, 4), call("rt_menc_u64"), movRm(7, 5, -8), movRm(8, 5, -16), movRm(6, 8, 12), call("rt_menc_u64"), movRm(7, 5, -8), movRm(6, 5, -24), call("rt_menc_u32"), movRm(7, 5, -8), movRm(8, 5, -16), movRm(6, 8, 28), call("rt_menc_val"), xaRtActEmitMsgLocalExt2Onto)
}

// Finish local closure env loop and emit local future encoder (opcode 19, marking block shared to prevent premature free).
func xaRtActEmitMsgLocalExt2Onto(acc any) any {
	return xaAsm(acc, label("rt_mevcl_loop"), movRm(1, 5, -32), movRm(2, 5, -24), cmpRr(1, 2), jcc("ae", "rt_mevcl_done"), movRm(8, 5, -16), leaRm(8, 8, 36), movRx64(6, 8, 1), addRi(1, 1), movMr(5, -32, 1), movRm(7, 5, -8), call("rt_menc_val"), jmp("rt_mevcl_loop"), label("rt_mevcl_done"), movRr(4, 5), pop(5), ret(), label("rt_mev_future"), movRm(1, 7, 24), testRi(1, 2), jcc("e", "rt_act_err_msg"), movRm(1, 6, 11), cmpRi(1, 1), jcc("be", "rt_mevf_noblk"), movRi(2, 1), movMr(1, 56, 2), label("rt_mevf_noblk"), push(5), movRr(5, 4), subRi(4, 16), movMr(5, -8, 7), movMr(5, -16, 6), movRi(6, 19), call("rt_menc_u8"), movRm(7, 5, -8), movRm(8, 5, -16), movRm(6, 8, 11), call("rt_menc_u64"), movRm(7, 5, -8), movRm(8, 5, -16), movRm(6, 8, 3), movRr(4, 5), pop(5), jmp("rt_menc_val"))
}

// Emit local-only rt_mdec_future (opcode 19, rejected on remote wire) reconstructing a tag-5 future wrapper object.
func xaRtActEmitMdecLocalExtOnto(acc any) any {
	return xaAsm(acc, label("rt_mdec_future"), movRgs(0, 65512), cmpRi(0, 0), jcc("ne", "rt_act_err_msg"), leaRm(10, 8, 8), cmpRr(10, 9), jcc("a", "rt_act_err_msg"), movRm(2, 8, 0), movMr(7, 0, 10), xaRtActEmitMdecProIncOnto(4, 24), movMr(5, -48, 7), movMr(5, -56, 2), call("rt_mdec_val"), movMr(5, -40, 0), movRi(7, 24), call("rt_alloc"), movMr(5, -64, 0), movRi(1, 6320), movMr(0, 0, 1), movRm(1, 5, -56), movMr(0, 16, 1), leaRm(7, 0, 8), movRm(6, 5, -40), call("rt_rem_slot"), movRm(0, 5, -64), addRi(0, 5), xaRtActEmitMdecEpiDecOnto("rt_mdf_d0"), xaRtActEmitMdecCloOnto)
}

// Emit local-only rt_mdec_clo (opcode 20, rejected on remote wire) allocating a closure and restoring its self-slot.
func xaRtActEmitMdecCloOnto(acc any) any {
	return xaAsm(acc, label("rt_mdec_clo"), movRgs(0, 65512), cmpRi(0, 0), jcc("ne", "rt_act_err_msg"), leaRm(10, 8, 20), cmpRr(10, 9), jcc("a", "rt_act_err_msg"), leaRm(1, 8, 16), movRi(0, 0), movRx32(2, 1, 0), cmpRi(2, 65536), jcc("a", "rt_act_err_msg"), movMr(7, 0, 10), xaRtActEmitMdecProIncOnto(5, 48), movMr(5, -56, 7), movMr(5, -80, 2), movRm(0, 8, 0), movMr(5, -64, 0), movRm(0, 8, 8), movMr(5, -72, 0), movRi(0, 0), movMr(5, -88, 0), call("rt_mdec_val"), movMr(5, -48, 0), movRm(7, 5, -64), movRm(6, 5, -72), movRm(2, 5, -80), movRm(1, 5, -48), call("rt_alloc_clo"), movMr(5, -40, 0), leaRm(7, 0, 28), movRm(6, 5, -48), call("rt_rem_slot"), movRi(0, 7), movMr(5, -48, 0), xaRtActEmitMdecCloLoopOnto)
}

// Decode captured environment slots into a reconstructed closure using rt_rem_slot write barriers.
func xaRtActEmitMdecCloLoopOnto(acc any) any {
	return xaAsm(acc, label("rt_mdcl_loop"), movRm(1, 5, -88), movRm(2, 5, -80), cmpRr(1, 2), jcc("ae", "rt_mdcl_done"), movRm(7, 5, -56), call("rt_mdec_val"), movRr(6, 0), movRm(8, 5, -40), leaRm(7, 8, 36), movRm(1, 5, -88), shlRi(1, 3), addRr(7, 1), call("rt_rem_slot"), movRm(1, 5, -88), addRi(1, 1), movMr(5, -88, 1), jmp("rt_mdcl_loop"), label("rt_mdcl_done"), movRm(0, 5, -40), xaRtActEmitMdecEpiDecOnto("rt_mdcl_d0"))
}

// Emit rt_pool_alloc_scratch_heap: allocate a 2128-byte scratch-heap descriptor sized up to 16 MiB per semispace.
func xaRtActEmitPoolHeapOnto(acc any) any {
	return xaAsm(acc, label("rt_pool_alloc_scratch_heap"), push(5), movRr(5, 4), push(3), subRi(4, 24), movRi(7, 2128), call("rt_perm_alloc"), movMr(5, -16, 0), movRrip(7, "rt_semi_size"), movRi(0, 16777216), cmpRr(7, 0), jcc("be", "rt_pash_sz"), movRr(7, 0), label("rt_pash_sz"), movMr(5, -24, 7), movRm(8, 5, -16), movMr(8, 16, 7), movMr(8, 64, 7), xaRtActEmitPoolHeapMmapsOnto)
}

// Execute a thread-pool scratch-heap mmap syscall and abort via rt_act_err_clone on failure.
func xaRtActEmitPoolMmapFailchkOnto(acc any) any {
	return xaAsm(acc, syscall(), cmpRi(0, 0), jcc("le", "rt_act_err_clone"))
}

// Map young space, old space, and 16 KiB remembered set for a thread-pool work-stealing scratch heap.
func xaRtActEmitPoolHeapMmapsOnto(acc any) any {
	return xaAsm(acc, movRi(0, 9), movRi(7, 0), movRm(6, 5, -24), movRi(2, 3), movRi(10, 34), movRi(8, -1), movRi(9, 0), xaRtActEmitPoolMmapFailchkOnto, movRm(8, 5, -16), movMr(8, 0, 0), movRm(1, 5, -24), addRr(0, 1), movMr(8, 8, 0), movRi(0, 9), movRi(7, 0), movRm(6, 5, -24), movRi(2, 3), movRi(10, 34), movRi(8, -1), movRi(9, 0), xaRtActEmitPoolMmapFailchkOnto, movRm(8, 5, -16), movMr(8, 24, 0), movMr(8, 40, 0), movRm(1, 5, -24), addRr(0, 1), movMr(8, 32, 0), movRi(0, 9), movRi(7, 0), movRi(6, 16384), movRi(2, 3), movRi(10, 34), movRi(8, -1), movRi(9, 0), xaRtActEmitPoolMmapFailchkOnto, movRm(8, 5, -16), movMr(8, 48, 0), movRi(1, 2048), movMr(8, 56, 1), leaRm(9, 8, 80), movMr(8, 72, 9), movRm(0, 5, -16), addRi(4, 24), pop(3), pop(5), ret(), xaRtActEmitPoolStealCtlOnto)
}

// Emit rt_pool_enter_steal and rt_pool_enter_nest_steal: lazily allocate scratch heaps for level-0/level-1 work stealing.
func xaRtActEmitPoolStealCtlOnto(acc any) any {
	return xaAsm(acc, label("rt_pool_enter_steal"), xaRtActEmitLoadPoolOnto(8), movRm(6, 8, 56), cmpRi(6, 0), jcc("ne", "rt_pes_have"), push(7), call("rt_pool_alloc_scratch_heap"), movRr(6, 0), xaRtActEmitLoadPoolOnto(8), movMr(8, 56, 6), pop(7), label("rt_pes_have"), movRi(1, 0), jmp("rt_pool_save_install"), label("rt_pool_enter_nest_steal"), movRgs(6, 216), cmpRi(6, 0), jcc("ne", "rt_pens_have"), push(7), call("rt_pool_alloc_scratch_heap"), movRr(6, 0), movGsr(216, 6), pop(7), label("rt_pens_have"), movRi(1, 1), xaRtActEmitPoolSaveInstallOnto)
}

// Emit rt_pool_save_install: snapshot caller's heap/TLS/arena state and install an isolated scratch heap for pool tasks.
func xaRtActEmitPoolSaveInstallOnto(acc any) any {
	return xaAsm(acc, label("rt_pool_save_install"), movMr(7, 0, 12), movMr(7, 8, 13), xaRtActSaveGsList(xaRtActStealGsList(), 7, 16, 8, 8), movMr(7, 360, 6), xaRtActEmitArenaXferOnto(1, "rt_psi"), movRm(12, 6, 0), movGsr(16, 12), movRm(13, 6, 8), movGsr(24, 13), movRm(8, 6, 16), movGsr(32, 8), movRm(8, 6, 24), movGsr(40, 8), movGsr(64, 8), movRm(8, 6, 32), movGsr(48, 8), movGsr(72, 8), movRm(8, 6, 40), movGsr(56, 8), movRm(8, 6, 48), movGsr(120, 8), movRm(8, 6, 56), movGsr(136, 8), movRm(8, 6, 64), movGsr(80, 8), xaRtActSetGsList([]any{88, 96, 128, 144, 152, 160, 168, 176, 184, 192, 200, 224, 312, 320, 432, 65488, 65496}, 0, 0), xaRtActSetGsList([]any{232, 240, 248, 256, 65480}, 0, 7), movRi(0, 2), movGsr(272, 0), movGsr(65472, 1), ret(), xaRtActEmitPoolExitResetOnto)
}

// Emit rt_pool_exit_steal (restore caller heap/TLS/arena) and rt_pool_reset_scratch_heap (rewind bump pointers between tasks).
func xaRtActEmitPoolExitResetOnto(acc any) any {
	return xaAsm(acc, label("rt_pool_exit_steal"), movRm(6, 7, 360), movRgs(8, 16), movMr(6, 0, 8), movRgs(8, 24), movMr(6, 8, 8), movRgs(8, 32), movMr(6, 16, 8), movRgs(8, 40), movMr(6, 24, 8), movMr(6, 40, 8), movRgs(8, 48), movMr(6, 32, 8), movRgs(8, 120), movMr(6, 48, 8), movRgs(8, 136), movMr(6, 56, 8), movRgs(8, 80), movMr(6, 64, 8), movRm(12, 7, 0), movRm(13, 7, 8), xaRtActRstGsList(xaRtActStealGsList(), 7, 16, 8, 8), xaRtActEmitArenaXferOnto(0, "rt_pxs"), ret(), label("rt_pool_reset_scratch_heap"), movRgs(12, 16), movRgs(13, 24), movRgs(0, 40), movGsr(56, 0), xaRtActSetGsList([]any{128, 176, 184, 192, 200, 224, 320, 432, 65488, 65496}, 0, 0), xaRtActSetGsList([]any{232, 240, 248, 256, 65480}, 0, 7), ret())
}

// Emit rt_pool_alloc_vec_nil: allocate a tag-5 vector of length N pre-initialized with nil (tag 7).
func xaRtActEmitPoolCodecOnto(acc any) any {
	return xaAsm(acc, label("rt_pool_alloc_vec_nil"), xaRtProWith(3, 16), movMr(5, -40, 7), shlRi(7, 3), addRi(7, 16), movMr(5, -48, 7), call("rt_alloc"), movRm(2, 5, -48), shlRi(2, 8), orRi(2, 104), movMr(0, 0, 2), movRm(1, 5, -40), movMr(0, 8, 1), movRi(8, 0), movRi(2, 7), leaRm(9, 0, 16), label("rt_pavn_loop"), cmpRr(8, 1), jcc("ae", "rt_pavn_done"), movXr64(9, 8, 2), addRi(8, 1), jmp("rt_pavn_loop"), label("rt_pavn_done"), addRi(0, 5), xaRtEpiOnto, xaRtActEmitPoolCodec2Onto)
}

// Emit rt_pool_zero_qwords and rt_pool_enc_out (non-immediate task results become tagged rt_xfer_pack images; a
// failed pack raises its clear error inside the task's catch frame).
func xaRtActEmitPoolCodec2Onto(acc any) any {
	return xaAsm(acc, label("rt_pool_zero_qwords"), movRi(8, 0), movRi(9, 0), label("rt_pzq_loop"), cmpRr(8, 6), jcc("ae", "rt_pzq_done"), movXr64(7, 8, 9), addRi(8, 1), jmp("rt_pzq_loop"), label("rt_pzq_done"), ret(), label("rt_pool_enc_out"), testRi(7, 7), jcc("e", "rt_peo_raw"), cmpRi(7, 7), jcc("e", "rt_peo_raw"), subRi(4, 8), call("rt_xfer_pack"), addRi(4, 8), cmpRi(0, 0), jcc("e", "rt_xfer_raise"), orRi(0, 1), ret(), label("rt_peo_raw"), movRr(0, 7), ret(), xaRtActEmitPoolCodec3Onto)
}

// Emit rt_pool_dec_out_keep (unpack an image, keeping it for shared futures) and rt_pool_dec_out (unpack and free it).
func xaRtActEmitPoolCodec3Onto(acc any) any {
	return xaAsm(acc, label("rt_pool_dec_out_keep"), testRi(7, 7), jcc("e", "rt_pdok_raw"), cmpRi(7, 7), jcc("e", "rt_pdok_raw"), andRi(7, -8), jmp("rt_xfer_unpack"), label("rt_pdok_raw"), movRr(0, 7), ret(), label("rt_pool_dec_out"), testRi(7, 7), jcc("e", "rt_pdo_raw"), cmpRi(7, 7), jcc("e", "rt_pdo_raw"), xaRtProWith(4, 8), andRi(7, -8), movMr(5, -48, 7), call("rt_xfer_unpack"), movMr(5, -40, 0), movRm(7, 5, -48), call("rt_msg_free"), movRm(0, 5, -40), xaRtEpiOnto, label("rt_pdo_raw"), movRr(0, 7), ret(), xaRtActEmitPoolCollElemOnto)
}

// Emit rt_pool_coll_elem: polymorphic element reader for pfold dispatching across vec, i64/f64/f32/i32/u8 typed vectors.
func xaRtActEmitPoolCollElemOnto(acc any) any {
	return xaAsm(acc, label("rt_pool_coll_elem"), movRm(0, 7, -5), andRi(0, 248), cmpRi(0, 104), jcc("e", "rt_pce_vec"), cmpRi(0, 136), jcc("e", "rt_pce_i64v"), cmpRi(0, 56), jcc("e", "rt_pce_f64v"), cmpRi(0, 88), jcc("e", "rt_pce_f32v"), cmpRi(0, 184), jcc("e", "rt_pce_i32v"), leaRm(8, 7, 11), movzxRx8(0, 8, 6), shlRi(0, 3), ret(), xaRtActEmitPoolCollElem2Onto)
}

// Emit element boxing/loading paths for vec, i64-vec, f64-vec, f32-vec, and i32-vec in rt_pool_coll_elem.
func xaRtActEmitPoolCollElem2Onto(acc any) any {
	return xaAsm(acc, label("rt_pce_vec"), leaRm(8, 7, 11), movRx64(0, 8, 6), ret(), label("rt_pce_i64v"), leaRm(8, 7, 11), movRx64(7, 8, 6), jmp("rt_i64_to_val"), label("rt_pce_f64v"), leaRm(8, 7, 11), movRx64(2, 8, 6), jmp("rt_f64vec_box_r2"), label("rt_pce_f32v"), leaRm(8, 7, 11), shlRi(6, 2), addRr(8, 6), movssXm(0, 8, 0), cvtss2sdXx(0, 0), jmp("rt_f64_box"), label("rt_pce_i32v"), leaRm(8, 7, 11), movsxdRx32(0, 8, 6), shlRi(0, 3), ret(), xaRtActEmitPoolCheckTrapsOnto)
}

// Emit rt_pool_check_traps: scan parallel task outputs for lowest-index error sentinel (tag 3) to re-raise deterministically.
func xaRtActEmitPoolCheckTrapsOnto(acc any) any {
	return xaAsm(acc, label("rt_pool_check_traps"), movRi(9, 0), label("rt_pct_scan"), cmpRr(9, 6), jcc("ae", "rt_pct_ok"), movRx64(10, 7, 9), andRi(10, 7), cmpRi(10, 3), jcc("e", "rt_pct_found"), addRi(9, 1), jmp("rt_pct_scan"), label("rt_pct_ok"), movRi(0, 0), ret(), label("rt_pct_found"), xaRtProWith(4, 72), movMr(5, -48, 7), movMr(5, -56, 6), movMr(5, -64, 2), movMr(5, -72, 1), movMr(5, -80, 8), movMr(5, -96, 9), movRx64(7, 7, 9), andRi(7, -8), movMr(5, -104, 7), xaRtActEmitPoolCheckTraps2Onto)
}

// Clear the corresponding TLS[432] pool-lock bit when rt_pool_check_traps unlocks before re-raising a task error.
func xaRtActEmitPctClrbitOnto(acc any) any {
	return xaAsm(acc, xaRtActEmitLoadPoolOnto(9), leaRm(10, 9, 40), cmpRr(8, 10), jcc("ne", "rt_pct_u8"), xaRtActEmitGs432MaskOnto(0, -5), jmp("rt_pct_unpack"), label("rt_pct_u8"), leaRm(10, 9, 2176), cmpRr(8, 10), jcc("ne", "rt_pct_unpack"), xaRtActEmitGs432MaskOnto(0, -9))
}

// Free every other task result, unmap the job buffer and release the pool lock BEFORE unpacking the first trapped
// task's packed error (kept in [rbp-104]; the unpack can raise: out of memory, or a null image whose producer ran
// out of memory), then free that image and re-raise the error.
func xaRtActEmitPoolCheckTraps2Onto(acc any) any {
	return xaAsm(acc, movRi(0, 0), movMr(5, -88, 0), label("rt_pct_floop"), movRm(9, 5, -88), movRm(6, 5, -56), cmpRr(9, 6), jcc("ae", "rt_pct_fdone"), movRm(8, 5, -48), movRx64(7, 8, 9), addRi(9, 1), movMr(5, -88, 9), subRi(9, 1), movRm(10, 5, -96), cmpRr(9, 10), jcc("e", "rt_pct_floop"), movRr(0, 7), andRi(0, 7), cmpRi(0, 1), jcc("e", "rt_pct_fdo"), cmpRi(0, 3), jcc("ne", "rt_pct_floop"), label("rt_pct_fdo"), andRi(7, -8), call("rt_msg_free"), jmp("rt_pct_floop"), label("rt_pct_fdone"), movRm(6, 5, -72), cmpRi(6, 0), jcc("e", "rt_pct_unlk"), movRm(7, 5, -64), movRi(0, 11), syscall(), label("rt_pct_unlk"), movRm(8, 5, -80), cmpRi(8, 0), jcc("e", "rt_pct_unpack"), movRi(0, 0), movMr(8, 0, 0), xaRtActEmitPctClrbitOnto, label("rt_pct_unpack"), movRm(7, 5, -104), movGsr(69656, 7), call("rt_xfer_unpack"), movMr(5, -40, 0), movRi(7, 0), movGsr(69656, 7), movRm(7, 5, -104), call("rt_msg_free"), movRi(7, 1), leaRm(6, 5, -40), call("rt_b_error"), xaRtEpiOnto, xaRtActEmitPoolPrepJobOnto)
}

// Emit rt_pool_prep_job: use the inline BSS job buffer for <=126 tasks or fall back to mmap for larger parallel jobs.
func xaRtActEmitPoolPrepJobOnto(acc any) any {
	return xaAsm(acc, label("rt_pool_prep_job"), push(5), movRr(5, 4), push(3), subRi(4, 24), movMr(5, -16, 7), movMr(5, -24, 6), cmpRi(6, 126), jcc("a", "rt_ppj_mmap"), xaRtActEmitLoadPoolOnto(8), leaRm(3, 8, 64), leaRm(10, 8, 128), movMr(3, 32, 10), leaRm(11, 8, 1136), movMr(3, 40, 11), movRi(0, 0), movMr(3, 48, 0), movRr(7, 11), call("rt_pool_zero_qwords"), jmp("rt_ppj_hdr"), xaRtActEmitPoolPrepMmapOnto)
}

// Mmap a dynamic job descriptor plus input/output slot arrays for parallel jobs exceeding 126 tasks (capped at 1M).
func xaRtActEmitPoolPrepMmapOnto(acc any) any {
	return xaAsm(acc, label("rt_ppj_mmap"), cmpRi(6, 1048576), jcc("a", "rt_ppj_oob"), shlRi(6, 4), addRi(6, 4159), andRi(6, -4096), movMr(5, -32, 6), movRi(0, 9), movRi(7, 0), movRi(2, 3), movRi(10, 34), movRi(8, -1), movRi(9, 0), syscall(), cmpRi(0, 0), jcc("l", "rt_ppj_nomem"), movRr(3, 0), leaRm(10, 3, 64), movMr(3, 32, 10), movRm(9, 5, -24), shlRi(9, 3), addRr(9, 10), movMr(3, 40, 9), movRm(1, 5, -32), movMr(3, 48, 1), xaRtActEmitPoolPrepHdrOnto)
}

// Initialize job kind, count, atomic cursor, and error-cleanup exits for rt_pool_prep_job.
func xaRtActEmitPoolPrepHdrOnto(acc any) any {
	return xaAsm(acc, label("rt_ppj_hdr"), movRm(0, 5, -16), movMr(3, 0, 0), movRm(1, 5, -24), movMr(3, 8, 1), movRi(0, 0), movMr(3, 16, 0), movMr(3, 24, 0), movMr(3, 56, 0), movRr(0, 3), addRi(4, 24), pop(3), pop(5), ret(), label("rt_ppj_oob"), xaRtActEmitLoadPoolOnto(8), movRi(0, 0), movMr(8, 40, 0), xaRtActEmitGs432MaskOnto(0, -5), jmp("rt_act_err_oob"), label("rt_ppj_nomem"), xaRtActEmitLoadPoolOnto(8), movRi(0, 0), movMr(8, 40, 0), xaRtActEmitGs432MaskOnto(0, -5), jmp("rt_act_err_clone"))
}

// Emit pool task kind 3 (chunked pmap-vec): map closure over a [start, end) slice into a temporary chunk result vector.
func xaRtActEmitPetKind3Onto(acc any) any {
	return xaAsm(acc, label("rt_pet_kind3"), movRm(8, 5, -72), movRm(9, 5, -80), movRm(10, 8, 32), movRx64(0, 10, 9), movRr(11, 0), shrRi(11, 32), movMr(5, -88, 11), movRr32(0, 0), movMr(5, -96, 0), subRr(0, 11), movRr(7, 0), call("rt_pool_alloc_vec_nil"), movMr(5, -64, 0), movRi(0, 0), movMr(5, -104, 0), label("rt_pet3_loop"), movRm(1, 5, -104), movRm(2, 5, -88), addRr(1, 2), movRm(9, 5, -96), cmpRr(1, 9), jcc("ae", "rt_pet3_done"), movRm(8, 5, -72), movRm(10, 8, 24), leaRm(10, 10, 11), movRx64(0, 10, 1), movMr(5, -56, 0), movRm(7, 8, 56), movRi(6, 1), leaRm(2, 5, -56), call("rt_call_clo"), movRr(6, 0), movRm(8, 5, -64), leaRm(7, 8, 11), movRm(1, 5, -104), shlRi(1, 3), addRr(7, 1), call("rt_rem_slot"), movRm(1, 5, -104), addRi(1, 1), movMr(5, -104, 1), jmp("rt_pet3_loop"), label("rt_pet3_done"), movRm(0, 5, -64), jmp("rt_pet_ok"))
}

// Emit pool task kind 4 (chunked pfold): initialize accumulator from identity and fold over [start, end) collection slice.
func xaRtActEmitPetKind4Onto(acc any) any {
	return xaAsm(acc, label("rt_pet_kind4"), movRm(8, 5, -72), movRm(9, 5, -80), movRm(10, 8, 32), movRx64(0, 10, 9), movRr(11, 0), shrRi(11, 32), movMr(5, -88, 11), movRr32(0, 0), movMr(5, -96, 0), movRm(10, 8, 24), movRm(0, 10, 16), movMr(5, -40, 0), movRm(1, 5, -88), movMr(5, -104, 1), xaRtActEmitPetKind4LoopOnto)
}

// Emit the inner element-read, map-closure, and combine-closure loop for chunked pfold tasks.
func xaRtActEmitPetKind4LoopOnto(acc any) any {
	return xaAsm(acc, label("rt_pet4_loop"), movRm(1, 5, -104), movRm(9, 5, -96), cmpRr(1, 9), jcc("ae", "rt_pet4_done"), movRm(8, 5, -72), movRm(10, 8, 24), movRm(7, 10, 0), movRr(6, 1), call("rt_pool_coll_elem"), movMr(5, -56, 0), movRm(8, 5, -72), movRm(7, 8, 56), movRi(6, 1), leaRm(2, 5, -56), call("rt_call_clo"), movMr(5, -48, 0), movRm(0, 5, -40), movMr(5, -56, 0), movRm(8, 5, -72), movRm(10, 8, 24), movRm(7, 10, 8), movRi(6, 2), leaRm(2, 5, -56), call("rt_call_clo"), movMr(5, -40, 0), movRm(1, 5, -104), addRi(1, 1), movMr(5, -104, 1), jmp("rt_pet4_loop"), label("rt_pet4_done"), movRm(0, 5, -40), jmp("rt_pet_ok"))
}

// Emit rt_pool_exec_task: dispatch native AVX2 (kind 2) or Lisp tasks (kind 0/1/3/4) inside an isolated error-catching frame.
func xaRtActEmitPoolExecTaskOnto(acc any) any {
	return xaAsm(acc, label("rt_pool_exec_task"), movRm(0, 7, 0), andRi(0, 255), cmpRi(0, 2), jcc("ne", "rt_pet_lisp"), movRm(0, 7, 56), movRm(2, 7, 8), movRm(7, 7, 32), jmpR(0), label("rt_pet_lisp"), xaRtProWith(7, 56), movMr(5, -72, 7), movMr(5, -80, 6), movRgs(8, 208), movMr(5, -120, 8), xaRtActEmitCatchInstallOnto("rt_pet_catch", -120), movRm(8, 5, -72), movRm(0, 8, 0), andRi(0, 255), cmpRi(0, 1), jcc("e", "rt_pet_kind1"), cmpRi(0, 3), jcc("e", "rt_pet_kind3"), cmpRi(0, 4), jcc("e", "rt_pet_kind4"), movRm(9, 5, -80), movRm(10, 8, 32), movRx64(0, 10, 9), movMr(5, -56, 0), movRm(7, 8, 56), movRi(6, 1), leaRm(2, 5, -56), call("rt_call_clo"), jmp("rt_pet_ok"), label("rt_pet_kind1"), movRm(8, 5, -72), movRm(9, 5, -80), movRm(10, 8, 32), movRx64(7, 10, 9), movRi(6, 0), movRr(2, 4), call("rt_call_clo"), jmp("rt_pet_ok"), xaRtActEmitPetKind3Onto, xaRtActEmitPetKind4Onto, xaRtActEmitPoolExecTaskEndOnto)
}

// Publish a future's encoded result/error and terminal state (2=ok, 3=err), futex-wake all waiters, and restore caller TLS.
func xaRtActEmitPefPubOnto(state_val any, acc any) any {
	return xaAsm(acc, movRm(8, 5, -56), movMr(8, 40, 0), movRi(9, state_val), lockXchgMr(8, 0, 9), leaRm(7, 8, 0), movRi(2, 2147483647), xaRtActEmitFutexOnto(129), xaRtActRstGsList(xaRtActCatchGsList(), 5, -64, -8, 8), movRm(0, 5, -40), xaRtEpiOnto)
}

// Pack the task result or caught error into an image (fallback error string if the error value cannot be packed, a
// null image if even that fails), store the output slot, and reset the scratch heap.
func xaRtActEmitPoolExecTaskEndOnto(acc any) any {
	return xaAsm(acc, label("rt_pet_ok"), movRr(7, 0), call("rt_pool_enc_out"), jmp("rt_pet_store_fin"), label("rt_pet_catch"), movRi(1, 0), movGsr(200, 1), movGsr(224, 1), movMr(5, -56, 0), xaRtActEmitCatchInstallOnto("rt_pet_catch2", -120), movRm(7, 5, -56), call("rt_xfer_pack"), cmpRi(0, 0), jcc("ne", "rt_pet_c_store"), cmpRi(2, 2), jcc("e", "rt_pet_catch2"), movRi(0, 7), movMr(5, -56, 0), call("rt_xfer_status_cstr"), call("rt_str_from_cstr"), movRr(7, 0), call("rt_xfer_pack"), jmp("rt_pet_c_store"), label("rt_pet_catch2"), movRi(0, 0), label("rt_pet_c_store"), orRi(0, 3), label("rt_pet_store_fin"), movRm(8, 5, -72), movRm(10, 8, 40), movRm(9, 5, -80), movXr64(10, 9, 0), movRi(1, 0), movGsr(320, 1), movGsr(200, 1), movGsr(224, 1), movRgs(0, 65504), movGsr(504, 0), movRm(1, 5, -120), movGsr(208, 1), call("rt_pool_reset_scratch_heap"), xaRtEpiOnto)
}

// Emit rt_pool_exec_future: save catch TLS, then unpack the future's packed thunk closure (rt_xfer_unpack of block+32,
// freed once taken) or rebuild a capture-free one from the block's code pointer and arity, and call it.
func xaRtActEmitPoolExecFutOnto(acc any) any {
	return xaAsm(acc, label("rt_pool_exec_future"), xaRtProWith(5, 112), movMr(5, -56, 7), xaRtActSaveGsList(xaRtActCatchGsList(), 5, -64, -8, 8), xaRtActEmitCatchInstallOnto("rt_pef_catch", -72), movRm(8, 5, -56), movRm(7, 8, 32), cmpRi(7, 0), jcc("e", "rt_pef_noenv"), call("rt_xfer_unpack"), movMr(5, -48, 0), movRm(8, 5, -56), movRi(7, 0), lockXchgMr(8, 32, 7), cmpRi(7, 0), jcc("e", "rt_pef_call"), call("rt_msg_free"), jmp("rt_pef_call"), label("rt_pef_noenv"), movRm(8, 5, -56), movRm(7, 8, 8), movRm(6, 8, 16), movRm(2, 8, 24), movRi(1, 7), call("rt_alloc_clo"), movMr(5, -48, 0), xaRtActEmitPoolExecFut2Onto)
}

// Invoke the reconstructed 0-arg future thunk (its closure is in the scanned slot -48).
func xaRtActEmitPoolExecFut2Onto(acc any) any {
	return xaAsm(acc, label("rt_pef_call"), movRi(0, 7), movMr(5, -40, 0), movRm(7, 5, -48), movRi(6, 0), movRr(2, 4), call("rt_call_clo"), xaRtActEmitPoolExecFutFinOnto)
}

// Pack and publish a future's result (state 2) or caught error (state 3, fallback text or null image when the error
// value cannot be packed), freeing any unconsumed env image on error.
func xaRtActEmitPoolExecFutFinOnto(acc any) any {
	return xaAsm(acc, movMr(5, -40, 0), movRi(0, 7), movMr(5, -48, 0), movRm(7, 5, -40), call("rt_pool_enc_out"), xaRtActEmitPefPubOnto(2), label("rt_pef_catch"), movMr(5, -40, 0), movRi(0, 7), movMr(5, -48, 0), movRm(8, 5, -56), movRi(7, 0), lockXchgMr(8, 32, 7), cmpRi(7, 0), jcc("e", "rt_pef_c_noenv"), call("rt_msg_free"), label("rt_pef_c_noenv"), movRi(1, 0), movGsr(200, 1), movGsr(224, 1), xaRtActEmitCatchInstallOnto("rt_pef_catch2", -72), movRm(7, 5, -40), call("rt_xfer_pack"), cmpRi(0, 0), jcc("ne", "rt_pef_c_pub"), cmpRi(2, 2), jcc("e", "rt_pef_catch2"), movRi(0, 7), movMr(5, -40, 0), call("rt_xfer_status_cstr"), call("rt_str_from_cstr"), movMr(5, -40, 0), movRr(7, 0), call("rt_xfer_pack"), jmp("rt_pef_c_pub"), label("rt_pef_catch2"), movRi(0, 0), label("rt_pef_c_pub"), orRi(0, 3), xaRtActEmitPefPubOnto(3))
}

// Emit rt_pool_worker_entry: initialize a dedicated pool worker thread's TLS, 16 MiB heap, stack floor, and enter work loop.
func xaRtActEmitPoolWorkerOnto(acc any) any {
	return xaAsm(acc, label("rt_pool_worker_entry"), movRi(5, 0), movRi(3, 7), movRi(14, 7), movRi(15, 7), pushI(0), xaRtProWith(3, 64), movRrip(7, "rt_semi_size"), movRi(0, 16777216), cmpRr(7, 0), jcc("be", "rt_pw_ssz"), movRr(7, 0), label("rt_pw_ssz"), movRi(6, 2), movRi(0, 1), leaRip(1, "rt_next_local_id"), lockXaddMr(1, 0, 0), movRrip(2, "rt_node_id"), shlRi(2, 32), movRr32(0, 0), orRr(2, 0), call("rt_init_thread_tls"), xaRtActEmitPwFloorOnto, movRi(0, 0), movMr(5, -40, 0), xaRtActEmitLoadPoolOnto(8), movMr(5, -48, 8), xaRtActEmitPoolWorkerLoopOnto)
}

// Emit level-0 job claiming loop for pool workers, bumping completion count and futex-waking the coordinator when last.
func xaRtActEmitPoolWorkerLoopOnto(acc any) any {
	return xaAsm(acc, label("rt_pw_loop"), movRm(8, 5, -48), movRm(0, 8, 32), movMr(5, -56, 0), movRm(10, 8, 2144), movRm(11, 5, -40), cmpRr(10, 11), jcc("e", "rt_pw_chk_nest"), movMr(5, -40, 10), movRm(9, 8, 24), cmpRi(9, 0), jcc("e", "rt_pw_l0_done"), movMr(5, -64, 9), label("rt_pw_l0_steal"), movRm(8, 5, -64), movRi(0, 1), lockXaddMr(8, 16, 0), movRm(9, 8, 8), cmpRr(0, 9), jcc("ae", "rt_pw_l0_done"), movRr(7, 8), movRr(6, 0), call("rt_pool_exec_task"), jmp("rt_pw_l0_steal"), label("rt_pw_l0_done"), movRm(8, 5, -48), movRi(0, 1), lockXaddMr(8, 48, 0), addRi(0, 1), movRm(9, 8, 16), cmpRr(0, 9), jcc("b", "rt_pw_loop"), leaRm(7, 8, 48), movRi(2, 2147483647), xaRtActEmitFutexOnto(129), jmp("rt_pw_loop"), xaRtActEmitPoolWorkerNestOnto)
}

// Emit level-1 nested par-run helper loop so idle workers assist nested parallel jobs while tracking active helpers.
func xaRtActEmitPoolWorkerNestOnto(acc any) any {
	return xaAsm(acc, label("rt_pw_chk_nest"), movRm(8, 5, -48), movRm(9, 8, 2184), cmpRi(9, 0), jcc("e", "rt_pw_chk_fut"), movRi(0, 1), lockXaddMr(8, 2200, 0), movRm(9, 8, 2184), cmpRi(9, 0), jcc("e", "rt_pw_nest_unhelp"), movMr(5, -64, 9), label("rt_pw_l1_steal"), movRm(8, 5, -64), movRi(0, 1), lockXaddMr(8, 16, 0), movRm(9, 8, 8), cmpRr(0, 9), jcc("ae", "rt_pw_nest_unhelp"), movRr(7, 8), movRr(6, 0), call("rt_pool_exec_task"), movRm(8, 5, -48), movRm(9, 5, -64), movRi(0, 1), lockXaddMr(8, 2192, 0), addRi(0, 1), movRm(10, 9, 8), cmpRr(0, 10), jcc("b", "rt_pw_l1_steal"), leaRm(7, 8, 2192), movRi(2, 2147483647), xaRtActEmitFutexOnto(129), jmp("rt_pw_l1_steal"), xaRtActEmitPoolWorkerUnhelpOnto)
}

// Decrement active level-1 helper count and futex-wake the nested coordinator once the last helper exits.
func xaRtActEmitPoolWorkerUnhelpOnto(acc any) any {
	return xaAsm(acc, label("rt_pw_nest_unhelp"), movRm(8, 5, -48), movRi(0, -1), lockXaddMr(8, 2200, 0), cmpRi(0, 1), jcc("ne", "rt_pw_loop"), leaRm(7, 8, 2200), movRi(2, 2147483647), xaRtActEmitFutexOnto(129), jmp("rt_pw_loop"), xaRtActEmitPoolWorkerFutOnto)
}

// Check the 256-slot future ring buffer under spinlock when no level-0 or level-1 batch jobs are active.
func xaRtActEmitPoolWorkerFutOnto(acc any) any {
	return xaAsm(acc, label("rt_pw_chk_fut"), movRm(8, 5, -48), movRm(9, 8, 2528), cmpRi(9, 0), jcc("e", "rt_pw_sleep"), movRm(10, 8, 2536), movRm(11, 8, 2544), cmpRr(10, 11), jcc("e", "rt_pw_sleep"), leaRm(7, 8, 2552), call("rt_act_spin_lock"), movRm(8, 5, -48), movRm(9, 8, 2528), movRm(10, 8, 2536), movRm(11, 8, 2544), cmpRr(10, 11), jcc("ne", "rt_pw_fut_pop"), leaRm(7, 8, 2552), call("rt_act_spin_unlock"), jmp("rt_pw_sleep"), xaRtActEmitPoolWorkerFut2Onto)
}

// Pop and CAS-claim (0->1) a queued future, execute it, reset scratch heap, drop ring ref, or futex-sleep when idle.
func xaRtActEmitPoolWorkerFut2Onto(acc any) any {
	return xaAsm(acc, label("rt_pw_fut_pop"), movRr(1, 10), andRi(1, 255), movRx64(2, 9, 1), addRi(10, 1), movMr(8, 2536, 10), movMr(5, -64, 2), leaRm(7, 8, 2552), call("rt_act_spin_unlock"), movRm(7, 5, -64), cmpRi(7, 0), jcc("e", "rt_pw_loop"), movRi(0, 0), movRi(9, 1), lockCmpxchgMr(7, 0, 9), jcc("ne", "rt_pw_fut_lost"), call("rt_pool_exec_future"), call("rt_pool_reset_scratch_heap"), label("rt_pw_fut_lost"), movRm(7, 5, -64), call("rt_fut_unref"), jmp("rt_pw_loop"), label("rt_pw_sleep"), movRm(8, 5, -48), leaRm(7, 8, 32), movRm(2, 5, -56), xaRtActEmitFutexOnto(128), jmp("rt_pw_loop"), xaRtActEmitPoolRunL0Onto)
}

// Emit rt_pool_run_l0: switch caller to scratch heap, publish level-0 job, bump generation, and futex-wake pool workers.
func xaRtActEmitPoolRunL0Onto(acc any) any {
	return xaAsm(acc, label("rt_pool_run_l0"), xaRtProWith(3, 32), movMr(5, -40, 7), movMr(5, -48, 6), xaRtActEmitLoadPoolOnto(8), movMr(5, -56, 8), movRr(7, 6), call("rt_pool_enter_steal"), movRm(8, 5, -56), movRm(9, 5, -40), movRi(0, 0), movMr(8, 48, 0), movMr(8, 24, 9), movRi(0, 1), lockXaddMr(8, 2144, 0), movRi(0, 1), lockXaddMr(8, 32, 0), leaRm(7, 8, 32), movRm(2, 8, 16), xaRtActEmitFutexOnto(129), xaRtActEmitPoolRunL0StealOnto)
}

// Have the caller thread steal level-0 tasks alongside workers, futex-wait for all workers to finish, and restore caller heap.
func xaRtActEmitPoolRunL0StealOnto(acc any) any {
	return xaAsm(acc, label("rt_prl_steal"), movRm(8, 5, -40), movRi(0, 1), lockXaddMr(8, 16, 0), movRm(9, 8, 8), cmpRr(0, 9), jcc("ae", "rt_prl_wait"), movRr(7, 8), movRr(6, 0), call("rt_pool_exec_task"), jmp("rt_prl_steal"), label("rt_prl_wait"), movRm(8, 5, -56), movRm(2, 8, 48), movRm(9, 8, 16), cmpRr(2, 9), jcc("ae", "rt_prl_done"), leaRm(7, 8, 48), xaRtActEmitFutexOnto(128), jmp("rt_prl_wait"), label("rt_prl_done"), movRm(8, 5, -56), movRi(0, 0), movMr(8, 24, 0), movRm(7, 5, -48), call("rt_pool_exit_steal"), xaRtEpiOnto)
}

// Emit rt_b_pmap: validate closure and proper list, fast-path 0/1 elements, or dispatch to thread pool / sequential fallback.
func xaRtActEmitPmapOnto(acc any) any {
	return xaAsm(acc, xaRtActEmitSbNospawnOnto("rt_b_pmap"), movRr(0, 7), andRi(0, 7), cmpRi(0, 4), jcc("ne", "rt_act_err_not_fn"), cmpRi(6, 7), jcc("e", "rt_act_ret_nil"), movRr(8, 6), movRi(9, 0), label("rt_pmap_cnt"), cmpRi(8, 7), jcc("e", "rt_pmap_cnt_done"), movRr(0, 8), andRi(0, 7), cmpRi(0, 1), jcc("ne", "rt_err_pair"), addRi(9, 1), movRm(8, 8, 15), jmp("rt_pmap_cnt"), label("rt_pmap_cnt_done"), xaRtProWith(7, 400), movMr(5, -40, 7), movMr(5, -48, 6), movMr(5, -72, 9), cmpRi(9, 1), jcc("ne", "rt_pmap_try_pool"), movRm(8, 5, -48), movRm(0, 8, 7), movMr(5, -64, 0), movRm(7, 5, -40), movRi(6, 1), leaRm(2, 5, -64), call("rt_call_clo_task"), movRr(7, 0), movRi(6, 7), call("rt_b_cons"), xaRtEpiOnto, xaRtActEmitPmapPoolOnto)
}

// Acquire level-0 pool lock, stage list elements into job inputs, and fall back to sequential execution if busy or inside pool.
func xaRtActEmitPmapPoolOnto(acc any) any {
	return xaAsm(acc, label("rt_pmap_try_pool"), movRgs(0, 272), cmpRi(0, 2), jcc("e", "rt_pmap_seq"), call("rt_enter_multicore"), call("rt_pool_ensure_init"), xaRtActEmitLoadPoolOnto(8), xaRtActEmitPoolTrylockOnto(40, 9, 4, "rt_pmap_seq"), movRi(7, 0), movRm(6, 5, -72), call("rt_pool_prep_job"), movMr(5, -80, 0), movRm(8, 5, -40), movMr(0, 56, 8), movRm(8, 5, -48), movRm(10, 0, 32), movRi(9, 0), label("rt_pmap_fill"), movRm(11, 5, -72), cmpRr(9, 11), jcc("ae", "rt_pmap_fill_done"), movRm(1, 8, 7), movXr64(10, 9, 1), movRm(8, 8, 15), addRi(9, 1), jmp("rt_pmap_fill"), xaRtActEmitPmapTail2Onto)
}

// Run level-0 pmap job, re-raise lowest-index task trap if any, and decode outputs back into a proper result list.
func xaRtActEmitPmapTail2Onto(acc any) any {
	return xaAsm(acc, label("rt_pmap_fill_done"), movRm(7, 5, -80), leaRm(6, 5, -464), call("rt_pool_run_l0"), movRm(2, 5, -80), movRm(7, 2, 40), movRm(6, 5, -72), movRm(1, 2, 48), movMr(5, -88, 1), xaRtActEmitLoadPoolOnto(8), leaRm(8, 8, 40), call("rt_pool_check_traps"), movRi(0, 7), movMr(5, -56, 0), movRm(0, 5, -72), movMr(5, -96, 0), label("rt_pmap_dec_loop"), movRm(8, 5, -96), cmpRi(8, 0), jcc("le", "rt_pmap_dec_done"), subRi(8, 1), movMr(5, -96, 8), movRm(10, 5, -80), movRm(10, 10, 40), movRx64(7, 10, 8), call("rt_pool_dec_out"), movRr(7, 0), movRm(6, 5, -56), call("rt_b_cons"), movMr(5, -56, 0), jmp("rt_pmap_dec_loop"), xaRtActEmitPmapTailFinOnto)
}

// Unmap dynamic pmap job buffer if used, release level-0 pool lock, and return the mapped list.
func xaRtActEmitPmapTailFinOnto(acc any) any {
	return xaAsm(acc, label("rt_pmap_dec_done"), movRm(6, 5, -88), cmpRi(6, 0), jcc("e", "rt_pmap_unlk"), movRm(7, 5, -80), movRi(0, 11), syscall(), label("rt_pmap_unlk"), xaRtActEmitLoadPoolOnto(8), movRi(0, 0), movMr(8, 40, 0), xaRtActEmitGs432MaskOnto(0, -5), movRm(0, 5, -56), xaRtEpiOnto, xaRtActEmitPmapSeqOnto)
}

// Emit sequential pmap fallback and rt_call_clo_task (pushes catch-return barrier when running task inline on caller).
func xaRtActEmitPmapSeqOnto(acc any) any {
	return xaAsm(acc, label("rt_pmap_seq"), movRi(0, 7), movMr(5, -56, 0), label("rt_pmap_seq_loop"), movRm(8, 5, -48), cmpRi(8, 7), jcc("e", "rt_pmap_seq_rev"), call("rt_sandbox_tick"), movRm(0, 8, 7), movRm(9, 8, 15), movMr(5, -48, 9), movMr(5, -64, 0), movRm(7, 5, -40), movRi(6, 1), leaRm(2, 5, -64), call("rt_call_clo_task"), movRr(7, 0), movRm(6, 5, -56), call("rt_b_cons"), movMr(5, -56, 0), jmp("rt_pmap_seq_loop"), label("rt_pmap_seq_rev"), movRi(0, 7), movMr(5, -64, 0), label("rt_pmap_seq_rloop"), movRm(8, 5, -56), cmpRi(8, 7), jcc("e", "rt_pmap_seq_done"), movRm(7, 8, 7), movRm(9, 8, 15), movMr(5, -56, 9), movRm(6, 5, -64), call("rt_b_cons"), movMr(5, -64, 0), jmp("rt_pmap_seq_rloop"), label("rt_pmap_seq_done"), movRm(0, 5, -64), xaRtEpiOnto, label("rt_call_clo_task"), movRgs(8, 208), cmpRi(8, 0), jcc("e", "rt_call_clo"), push(5), push(8), call("rt_catch_barrier_task"), call("rt_call_clo"), pop(8), movGsr(208, 8), pop(5), ret())
}

// Emit rt_b_pmap_vec: validate closure and vector, routing >=4 elements outside sandbox/pool to small or chunked pool jobs.
func xaRtActEmitPmapVecOnto(acc any) any {
	return xaAsm(acc, label("rt_b_pmap_vec"), movRr(0, 7), andRi(0, 7), cmpRi(0, 4), jcc("ne", "rt_act_err_not_fn"), movRr(0, 6), andRi(0, 7), cmpRi(0, 5), jcc("ne", "rt_err_type"), movRm(0, 6, -5), andRi(0, 248), cmpRi(0, 104), jcc("ne", "rt_err_type"), movRm(9, 6, 3), cmpRi(9, 0), jcc("ne", "rt_pv_go"), movRi(7, 0), jmp("rt_pool_alloc_vec_nil"), label("rt_pv_go"), xaRtProWith(7, 432), movMr(5, -40, 7), movMr(5, -48, 6), movMr(5, -72, 9), movRgs(0, 320), cmpRi(0, 2), jcc("e", "rt_pv_seq"), movRgs(0, 272), cmpRi(0, 2), jcc("e", "rt_pv_seq"), cmpRi(9, 4), jcc("l", "rt_pv_seq"), call("rt_enter_multicore"), call("rt_pool_ensure_init"), xaRtActEmitLoadPoolOnto(8), xaRtActEmitPoolTrylockOnto(40, 9, 4, "rt_pv_seq"), movRm(9, 5, -72), cmpRi(9, 126), jcc("a", "rt_pv_chunked"), xaRtActEmitPmapVecSmallOnto)
}

// Run per-element level-0 pool job for vectors of 4..126 elements and allocate the output vector.
func xaRtActEmitPmapVecSmallOnto(acc any) any {
	return xaAsm(acc, movRi(7, 0), movRm(6, 5, -72), call("rt_pool_prep_job"), movMr(5, -80, 0), movRm(8, 5, -40), movMr(0, 56, 8), movRm(8, 5, -48), leaRm(8, 8, 11), movRm(10, 0, 32), movRm(11, 5, -72), movRi(9, 0), label("rt_pvs_fill"), cmpRr(9, 11), jcc("ae", "rt_pvs_run"), movRx64(1, 8, 9), movXr64(10, 9, 1), addRi(9, 1), jmp("rt_pvs_fill"), label("rt_pvs_run"), movRm(7, 5, -80), leaRm(6, 5, -496), call("rt_pool_run_l0"), movRm(2, 5, -80), movRm(7, 2, 40), movRm(6, 5, -72), movRi(1, 0), xaRtActEmitLoadPoolOnto(8), leaRm(8, 8, 40), call("rt_pool_check_traps"), movRm(7, 5, -72), call("rt_pool_alloc_vec_nil"), movMr(5, -56, 0), movRi(0, 0), movMr(5, -112, 0), xaRtActEmitPmapVecSmallDecOnto)
}

// Decode per-element pmap-vec outputs into the result vector via write barriers and release the level-0 lock.
func xaRtActEmitPmapVecSmallDecOnto(acc any) any {
	return xaAsm(acc, label("rt_pvs_decl"), movRm(9, 5, -112), movRm(6, 5, -72), cmpRr(9, 6), jcc("ae", "rt_pv_ret_unlk"), movRm(10, 5, -80), movRm(10, 10, 40), movRx64(7, 10, 9), call("rt_pool_dec_out"), movRr(6, 0), movRm(8, 5, -56), leaRm(7, 8, 11), movRm(9, 5, -112), shlRi(9, 3), addRr(7, 9), call("rt_rem_slot"), movRm(9, 5, -112), addRi(9, 1), movMr(5, -112, 9), jmp("rt_pvs_decl"), label("rt_pv_ret_unlk"), xaRtActEmitLoadPoolOnto(8), movRi(0, 0), movMr(8, 40, 0), xaRtActEmitGs432MaskOnto(0, -5), movRm(0, 5, -56), xaRtEpiOnto, xaRtActEmitPmapVecChunkedOnto)
}

// Split vectors >126 elements into 2*(workers+1) kind-3 chunks so per-element serialization overhead is amortized.
func xaRtActEmitPmapVecChunkedOnto(acc any) any {
	return xaAsm(acc, label("rt_pv_chunked"), xaRtActEmitLoadPoolOnto(8), movRm(6, 8, 16), addRi(6, 1), shlRi(6, 1), movMr(5, -88, 6), movRi(7, 3), call("rt_pool_prep_job"), movMr(5, -80, 0), movRm(8, 5, -40), movMr(0, 56, 8), movRm(8, 5, -48), movMr(0, 24, 8), movRm(8, 0, 32), movRm(9, 5, -72), movRm(10, 5, -88), xaRtActEmitChunkBoundsOnto("rt_pv"), movRm(7, 5, -80), leaRm(6, 5, -496), call("rt_pool_run_l0"), movRm(2, 5, -80), movRm(7, 2, 40), movRm(6, 5, -88), movRi(1, 0), xaRtActEmitLoadPoolOnto(8), leaRm(8, 8, 40), call("rt_pool_check_traps"), movRm(7, 5, -72), call("rt_pool_alloc_vec_nil"), movMr(5, -56, 0), movRi(0, 0), movMr(5, -96, 0), movMr(5, -112, 0), xaRtActEmitPmapVecChunkDecOnto)
}

// Decode each kind-3 chunk result vector and copy its elements sequentially into the final output vector.
func xaRtActEmitPmapVecChunkDecOnto(acc any) any {
	return xaAsm(acc, label("rt_pvc_cloop"), movRm(9, 5, -112), movRm(6, 5, -88), cmpRr(9, 6), jcc("ae", "rt_pv_ret_unlk"), movRm(10, 5, -80), movRm(10, 10, 40), movRx64(7, 10, 9), call("rt_pool_dec_out"), movMr(5, -64, 0), movRm(1, 0, 3), movMr(5, -104, 1), movRi(0, 0), movMr(5, -120, 0), label("rt_pvc_iloop"), movRm(9, 5, -120), movRm(1, 5, -104), cmpRr(9, 1), jcc("ae", "rt_pvc_idone"), movRm(8, 5, -64), leaRm(8, 8, 11), movRx64(6, 8, 9), movRm(10, 5, -56), leaRm(7, 10, 11), movRm(2, 5, -96), addRr(2, 9), shlRi(2, 3), addRr(7, 2), call("rt_rem_slot"), movRm(9, 5, -120), addRi(9, 1), movMr(5, -120, 9), jmp("rt_pvc_iloop"), xaRtActEmitPmapVecSeqOnto)
}

// Advance chunk write offset and emit the sequential pmap-vec fallback loop.
func xaRtActEmitPmapVecSeqOnto(acc any) any {
	return xaAsm(acc, label("rt_pvc_idone"), movRm(1, 5, -96), movRm(2, 5, -104), addRr(1, 2), movMr(5, -96, 1), movRm(9, 5, -112), addRi(9, 1), movMr(5, -112, 9), jmp("rt_pvc_cloop"), label("rt_pv_seq"), movRm(7, 5, -72), call("rt_pool_alloc_vec_nil"), movMr(5, -56, 0), movRi(0, 0), movMr(5, -112, 0), label("rt_pvs_seq_loop"), movRm(9, 5, -112), movRm(6, 5, -72), cmpRr(9, 6), jcc("ae", "rt_pvs_seq_done"), call("rt_sandbox_tick"), movRm(8, 5, -48), leaRm(8, 8, 11), movRx64(0, 8, 9), movMr(5, -64, 0), movRm(7, 5, -40), movRi(6, 1), leaRm(2, 5, -64), call("rt_call_clo_task"), movRr(6, 0), movRm(8, 5, -56), leaRm(7, 8, 11), movRm(9, 5, -112), shlRi(9, 3), addRr(7, 9), call("rt_rem_slot"), movRm(9, 5, -112), addRi(9, 1), movMr(5, -112, 9), jmp("rt_pvs_seq_loop"), label("rt_pvs_seq_done"), movRm(0, 5, -56), xaRtEpiOnto)
}

// Emit rt_b_pfold: validate map/combine closures and dispatch empty or cons-list inputs.
func xaRtActEmitPfoldOnto(acc any) any {
	return xaAsm(acc, label("rt_b_pfold"), movRr(0, 7), andRi(0, 7), cmpRi(0, 4), jcc("ne", "rt_act_err_not_fn"), movRr(0, 6), andRi(0, 7), cmpRi(0, 4), jcc("ne", "rt_act_err_not_fn"), cmpRi(1, 7), jcc("ne", "rt_pf_chk_pair"), movRr(0, 2), ret(), label("rt_pf_chk_pair"), movRr(0, 1), andRi(0, 7), cmpRi(0, 1), jcc("ne", "rt_pf_chk_str"), movRr(8, 1), movRi(9, 0), label("rt_pf_lcnt"), cmpRi(8, 7), jcc("e", "rt_pf_lcnt_ok"), movRr(0, 8), andRi(0, 7), cmpRi(0, 1), jcc("ne", "rt_err_pair"), addRi(9, 1), movRm(8, 8, 15), jmp("rt_pf_lcnt"), label("rt_pf_lcnt_ok"), movRi(10, 1), jmp("rt_pf_have_len"), xaRtActEmitPfoldPrepOnto)
}

// Validate tag-5 collection inputs (vec, i64/f64/f32/i32/u8 vectors) for pfold and short-circuit empty collections.
func xaRtActEmitPfoldPrepOnto(acc any) any {
	return xaAsm(acc, label("rt_pf_chk_str"), label("rt_pf_chk_t5"), cmpRi(0, 5), jcc("ne", "rt_err_type"), movRm(0, 1, -5), andRi(0, 248), cmpRi(0, 104), jcc("e", "rt_pf_t5_ok"), cmpRi(0, 136), jcc("e", "rt_pf_t5_ok"), cmpRi(0, 56), jcc("e", "rt_pf_t5_ok"), cmpRi(0, 88), jcc("e", "rt_pf_t5_ok"), cmpRi(0, 184), jcc("e", "rt_pf_t5_ok"), cmpRi(0, 248), jcc("ne", "rt_err_type"), label("rt_pf_t5_ok"), movRm(9, 1, 3), movRi(10, 0), label("rt_pf_have_len"), cmpRi(9, 0), jcc("ne", "rt_pf_go"), movRr(0, 2), ret(), xaRtActEmitPfoldBodyOnto)
}

// Choose chunk count K = clamp(len/32, 1, 4096) and dispatch pfold to pool (converting lists to vecs) or sequential chunks.
func xaRtActEmitPfoldBodyOnto(acc any) any {
	return xaAsm(acc, label("rt_pf_go"), xaRtProWith(11, 432), movMr(5, -40, 7), movMr(5, -48, 6), movMr(5, -56, 2), movMr(5, -64, 1), movMr(5, -104, 9), movMr(5, -152, 10), movRr(0, 9), shrRi(0, 5), cmpRi(0, 1), jcc("ae", "rt_pf_k1"), movRi(0, 1), label("rt_pf_k1"), cmpRi(0, 4096), jcc("be", "rt_pf_k2"), movRi(0, 4096), label("rt_pf_k2"), movMr(5, -112, 0), movRgs(0, 320), cmpRi(0, 2), jcc("e", "rt_pf_seq"), movRgs(0, 272), cmpRi(0, 2), jcc("e", "rt_pf_seq"), movRm(0, 5, -112), cmpRi(0, 2), jcc("l", "rt_pf_seq"), call("rt_enter_multicore"), call("rt_pool_ensure_init"), xaRtActEmitLoadPoolOnto(8), xaRtActEmitPoolTrylockOnto(40, 9, 4, "rt_pf_seq"), movRm(1, 5, -152), cmpRi(1, 0), jcc("e", "rt_pf_mkjob"), movRm(7, 5, -104), call("rt_pool_alloc_vec_nil"), movMr(5, -72, 0), movRi(0, 0), movMr(5, -128, 0), xaRtActEmitPfoldL2vOnto)
}

// Materialize a cons list into an indexed vector so parallel pfold chunks can read disjoint ranges without locking.
func xaRtActEmitPfoldL2vOnto(acc any) any {
	return xaAsm(acc, label("rt_pf_l2v"), movRm(9, 5, -128), movRm(1, 5, -104), cmpRr(9, 1), jcc("ae", "rt_pf_l2v_done"), movRm(8, 5, -64), movRm(6, 8, 7), movRm(10, 8, 15), movMr(5, -64, 10), movRm(7, 5, -72), leaRm(7, 7, 11), shlRi(9, 3), addRr(7, 9), call("rt_rem_slot"), movRm(9, 5, -128), addRi(9, 1), movMr(5, -128, 9), jmp("rt_pf_l2v"), label("rt_pf_l2v_done"), movRm(0, 5, -72), movMr(5, -64, 0), movRi(0, 7), movMr(5, -72, 0), movRi(0, 0), movMr(5, -152, 0), xaRtActEmitPfoldParOnto)
}

// Configure a kind-4 chunked pfold job (passing collection, combine, identity, and map closure) and execute on level-0 pool.
func xaRtActEmitPfoldParOnto(acc any) any {
	return xaAsm(acc, label("rt_pf_mkjob"), xaRtActEmitLoadPoolOnto(8), movRm(6, 5, -112), movRi(7, 4), call("rt_pool_prep_job"), movMr(5, -120, 0), movRm(1, 5, -64), movMr(5, -144, 1), movRm(1, 5, -48), movMr(5, -136, 1), movRm(1, 5, -56), movMr(5, -128, 1), leaRm(2, 5, -144), movMr(0, 24, 2), movRm(1, 5, -40), movMr(0, 56, 1), movRm(8, 0, 32), movRm(9, 5, -104), movRm(10, 5, -112), xaRtActEmitChunkBoundsOnto("rt_pf"), movRm(7, 5, -120), leaRm(6, 5, -528), call("rt_pool_run_l0"), xaRtActEmitPfoldCombineOnto)
}

// Record the first trapped chunk index, decode the partial results of the chunks before it into a temporary vector,
// free the unread results after it and keep its packed error (raised only when the combine reaches it, like the
// sequential fold; rt_pf_unlk unpacks it once the job is released).
func xaRtActEmitPfoldCombineOnto(acc any) any {
	return xaAsm(acc, movRm(2, 5, -120), movRm(7, 2, 40), movRm(6, 5, -112), movRm(1, 2, 48), movMr(5, -152, 1), movRi(9, 0), label("rt_pf_ftscan"), cmpRr(9, 6), jcc("ae", "rt_pf_ftdone"), movRx64(10, 7, 9), andRi(10, 7), cmpRi(10, 3), jcc("e", "rt_pf_ftdone"), addRi(9, 1), jmp("rt_pf_ftscan"), label("rt_pf_ftdone"), movMr(5, -136, 9), movRm(7, 5, -112), call("rt_pool_alloc_vec_nil"), movMr(5, -72, 0), movRi(0, 0), movMr(5, -128, 0), label("rt_pf_decl"), movRm(9, 5, -128), movRm(6, 5, -112), cmpRr(9, 6), jcc("ae", "rt_pf_unlk"), movRm(10, 5, -120), movRm(10, 10, 40), movRx64(7, 10, 9), movRm(0, 5, -136), cmpRr(9, 0), jcc("e", "rt_pf_dkeep"), jcc("a", "rt_pf_dskip"), call("rt_pool_dec_out"), movRr(6, 0), movRm(8, 5, -72), leaRm(7, 8, 11), movRm(9, 5, -128), shlRi(9, 3), addRr(7, 9), call("rt_rem_slot"), jmp("rt_pf_dnext"), label("rt_pf_dkeep"), movMr(5, -144, 7), jmp("rt_pf_dnext"), label("rt_pf_dskip"), movRr(0, 7), andRi(0, 7), cmpRi(0, 1), jcc("e", "rt_pf_dfree"), cmpRi(0, 3), jcc("ne", "rt_pf_dnext"), label("rt_pf_dfree"), andRi(7, -8), call("rt_msg_free"), label("rt_pf_dnext"), movRm(9, 5, -128), addRi(9, 1), movMr(5, -128, 9), jmp("rt_pf_decl"), xaRtActEmitPfoldCombine2Onto)
}

// Release pool lock, left-combine chunk partials in deterministic order via combine closure, or re-raise first chunk trap.
func xaRtActEmitPfoldCombine2Onto(acc any) any {
	return xaAsm(acc, label("rt_pf_unlk"), movRm(6, 5, -152), cmpRi(6, 0), jcc("e", "rt_pf_nomun"), movRm(7, 5, -120), movRi(0, 11), syscall(), label("rt_pf_nomun"), xaRtActEmitLoadPoolOnto(8), movRi(0, 0), movMr(8, 40, 0), xaRtActEmitGs432MaskOnto(0, -5), movRi(0, 0), movMr(5, -152, 0), movRm(0, 5, -136), movRm(6, 5, -112), cmpRr(0, 6), jcc("ae", "rt_pf_noerr"), movRm(7, 5, -144), movRr(0, 7), andRi(0, -8), cmpRi(0, 0), jcc("e", "rt_pf_noerr"), movRgs(1, 320), cmpRi(1, 2), jcc("e", "rt_pf_uplain"), xaRtActSaveGsList(xaRtActCatchGsList(), 5, -440, -8, 8), xaRtActEmitCatchInstallOnto("rt_pf_ucatch", -448), movRm(7, 5, -144), movRr(0, 7), andRi(0, -8), movGsr(69656, 0), call("rt_pool_dec_out"), movMr(5, -40, 0), movRi(0, 0), movGsr(69656, 0), jmp("rt_pf_urst"), label("rt_pf_ucatch"), movRi(0, 1), movMr(5, -152, 0), label("rt_pf_urst"), xaRtActRstGsList(xaRtActCatchGsList(), 5, -440, -8, 8), jmp("rt_pf_noerr"), label("rt_pf_uplain"), movGsr(69656, 0), call("rt_pool_dec_out"), movMr(5, -40, 0), movRi(0, 0), movGsr(69656, 0), label("rt_pf_noerr"), movRm(8, 5, -72), leaRm(8, 8, 11), movRm(0, 8, 0), movMr(5, -56, 0), movRm(0, 5, -136), cmpRi(0, 0), jcc("ne", "rt_pf_cmb1"), movRi(9, 0), jmp("rt_pf_raise"), label("rt_pf_cmb1"), movRi(0, 1), movMr(5, -128, 0), label("rt_pf_cmbl"), movRm(9, 5, -128), movRm(6, 5, -112), cmpRr(9, 6), jcc("ae", "rt_pf_ret"), movRm(0, 5, -136), cmpRr(9, 0), jcc("e", "rt_pf_raise"), movRm(0, 5, -56), movMr(5, -96, 0), movRm(8, 5, -72), leaRm(8, 8, 11), movRx64(1, 8, 9), movMr(5, -88, 1), movRm(7, 5, -48), movRi(6, 2), leaRm(2, 5, -96), call("rt_call_clo_task"), movMr(5, -56, 0), movRm(9, 5, -128), addRi(9, 1), movMr(5, -128, 9), jmp("rt_pf_cmbl"), label("rt_pf_ret"), movRm(0, 5, -56), xaRtEpiOnto, label("rt_pf_raise"), movRm(0, 5, -152), cmpRi(0, 0), jcc("ne", "rt_pf_raise_oom"), movRm(0, 5, -144), andRi(0, -8), cmpRi(0, 0), jcc("ne", "rt_pf_raise2"), label("rt_pf_raise_oom"), call("rt_gc_oom"), label("rt_pf_raise2"), movRm(0, 5, -40), movMr(5, -80, 0), movRi(7, 1), leaRm(6, 5, -80), call("rt_b_error"), xaRtActEmitPfoldSeqOnto)
}

// Emit sequential pfold matching the exact K-chunk associative reduction order of parallel pfold.
func xaRtActEmitPfoldSeqOnto(acc any) any {
	return xaAsm(acc, label("rt_pf_seq"), movRi(0, 0), movMr(5, -120, 0), movMr(5, -128, 0), label("rt_pf_schunk"), movRm(0, 5, -120), addRi(0, 1), movRm(9, 5, -104), movRi(2, 0), mulR(9), movRm(10, 5, -112), divR(10), movMr(5, -136, 0), movRm(0, 5, -56), movMr(5, -72, 0), label("rt_pf_sloop"), movRm(9, 5, -128), movRm(6, 5, -136), cmpRr(9, 6), jcc("ae", "rt_pf_sdone"), call("rt_sandbox_tick"), movRm(9, 5, -128), movRm(1, 5, -152), cmpRi(1, 0), jcc("e", "rt_pf_sarr"), movRm(8, 5, -64), movRm(0, 8, 7), movRm(10, 8, 15), movMr(5, -64, 10), jmp("rt_pf_selem"), label("rt_pf_sarr"), movRm(7, 5, -64), movRr(6, 9), call("rt_pool_coll_elem"), label("rt_pf_selem"), movMr(5, -96, 0), movRm(7, 5, -40), movRi(6, 1), leaRm(2, 5, -96), call("rt_call_clo_task"), movMr(5, -88, 0), movRm(0, 5, -72), movMr(5, -96, 0), movRm(7, 5, -48), movRi(6, 2), leaRm(2, 5, -96), call("rt_call_clo_task"), movMr(5, -72, 0), movRm(9, 5, -128), addRi(9, 1), movMr(5, -128, 9), jmp("rt_pf_sloop"), label("rt_pf_sdone"), movRm(0, 5, -120), cmpRi(0, 0), jcc("ne", "rt_pf_scomb"), movRm(0, 5, -72), movMr(5, -80, 0), jmp("rt_pf_snext"), label("rt_pf_scomb"), movRm(0, 5, -80), movMr(5, -96, 0), movRm(0, 5, -72), movMr(5, -88, 0), movRm(7, 5, -48), movRi(6, 2), leaRm(2, 5, -96), call("rt_call_clo_task"), movMr(5, -80, 0), label("rt_pf_snext"), movRm(0, 5, -120), addRi(0, 1), movMr(5, -120, 0), movRm(6, 5, -112), cmpRr(0, 6), jcc("b", "rt_pf_schunk"), movRm(0, 5, -80), xaRtEpiOnto)
}

// Emit rt_b_par_run: validate vector of 0-arg thunks and short-circuit empty vectors.
func xaRtActEmitParRunOnto(acc any) any {
	return xaAsm(acc, label("rt_b_par_run"), movRr(0, 7), andRi(0, 7), cmpRi(0, 5), jcc("ne", "rt_err_type"), movRm(0, 7, -5), andRi(0, 248), cmpRi(0, 104), jcc("ne", "rt_err_type"), movRm(9, 7, 3), leaRm(8, 7, 11), movRi(1, 0), label("rt_pr_vchk"), cmpRr(1, 9), jcc("ae", "rt_pr_vok"), movRx64(0, 8, 1), andRi(0, 7), cmpRi(0, 4), jcc("ne", "rt_act_err_not_fn"), addRi(1, 1), jmp("rt_pr_vchk"), label("rt_pr_vok"), cmpRi(9, 0), jcc("ne", "rt_pr_go"), movRi(7, 0), jmp("rt_pool_alloc_vec_nil"), xaRtActEmitParRunDispOnto)
}

// Dispatch par-run to sequential (sandbox/<=1 thunk), level-1 nested pool (from inside worker), or level-0 pool.
func xaRtActEmitParRunDispOnto(acc any) any {
	return xaAsm(acc, label("rt_pr_go"), xaRtProWith(5, 400), movMr(5, -40, 7), movRi(0, 7), movMr(5, -48, 0), movMr(5, -56, 9), movRgs(0, 320), cmpRi(0, 2), jcc("e", "rt_pr_seq"), cmpRi(9, 1), jcc("le", "rt_pr_seq"), movRgs(0, 272), cmpRi(0, 2), jcc("e", "rt_pr_try_nest"), call("rt_enter_multicore"), call("rt_pool_ensure_init"), xaRtActEmitLoadPoolOnto(8), xaRtActEmitPoolTrylockOnto(40, 9, 4, "rt_pr_seq"), movRi(7, 1), movRm(6, 5, -56), call("rt_pool_prep_job"), movMr(5, -64, 0), xaRtActEmitParRunL0Onto)
}

// Populate level-0 kind-1 thunk job inputs, run on pool, and check for trapped errors.
func xaRtActEmitParRunL0Onto(acc any) any {
	return xaAsm(acc, movRm(8, 5, -40), leaRm(8, 8, 11), movRm(10, 0, 32), movRm(11, 5, -56), movRi(9, 0), label("rt_pr0_fill"), cmpRr(9, 11), jcc("ae", "rt_pr0_run"), movRx64(1, 8, 9), movXr64(10, 9, 1), addRi(9, 1), jmp("rt_pr0_fill"), label("rt_pr0_run"), movRm(7, 5, -64), leaRm(6, 5, -448), call("rt_pool_run_l0"), movRm(2, 5, -64), movRm(7, 2, 40), movRm(6, 5, -56), movRm(1, 2, 48), movMr(5, -72, 1), xaRtActEmitLoadPoolOnto(8), leaRm(8, 8, 40), call("rt_pool_check_traps"), xaRtActEmitParRunDecOnto)
}

// Decode level-0 par-run outputs into the result vector via rt_rem_slot write barriers.
func xaRtActEmitParRunDecOnto(acc any) any {
	return xaAsm(acc, movRm(7, 5, -56), call("rt_pool_alloc_vec_nil"), movMr(5, -48, 0), movRi(0, 0), movMr(5, -80, 0), label("rt_pr0_decl"), movRm(9, 5, -80), movRm(6, 5, -56), cmpRr(9, 6), jcc("ae", "rt_pr0_done"), movRm(10, 5, -64), movRm(10, 10, 40), movRx64(7, 10, 9), call("rt_pool_dec_out"), movRr(6, 0), movRm(8, 5, -48), leaRm(7, 8, 11), movRm(9, 5, -80), shlRi(9, 3), addRr(7, 9), call("rt_rem_slot"), movRm(9, 5, -80), addRi(9, 1), movMr(5, -80, 9), jmp("rt_pr0_decl"), xaRtActEmitParRunL0FinOnto)
}

// Unmap dynamic par-run job buffer if allocated, release level-0 lock, and return result vector.
func xaRtActEmitParRunL0FinOnto(acc any) any {
	return xaAsm(acc, label("rt_pr0_done"), movRm(6, 5, -72), cmpRi(6, 0), jcc("e", "rt_pr0_unlk"), movRm(7, 5, -64), movRi(0, 11), syscall(), label("rt_pr0_unlk"), xaRtActEmitLoadPoolOnto(8), movRi(0, 0), movMr(8, 40, 0), xaRtActEmitGs432MaskOnto(0, -5), movRm(0, 5, -48), xaRtEpiOnto, xaRtActEmitParRunNestOnto)
}

// Set up a level-1 nested par-run job (<=16 thunks, non-nested depth) inside the pool's inline level-1 slot.
func xaRtActEmitParRunNestOnto(acc any) any {
	return xaAsm(acc, label("rt_pr_try_nest"), movRgs(0, 65472), cmpRi(0, 0), jcc("ne", "rt_pr_seq"), movRm(9, 5, -56), cmpRi(9, 16), jcc("a", "rt_pr_seq"), xaRtActEmitLoadPoolOnto(8), xaRtActEmitPoolTrylockOnto(2176, 1, 8, "rt_pr_seq"), movRi(0, 0), movMr(8, 2192, 0), leaRm(3, 8, 2208), movMr(5, -64, 3), movRi(0, 1), movMr(3, 0, 0), movMr(3, 8, 9), movRi(0, 0), movMr(3, 16, 0), movMr(3, 24, 0), leaRm(10, 8, 2272), movMr(3, 32, 10), leaRm(11, 8, 2400), movMr(3, 40, 11), movMr(3, 48, 0), movMr(3, 56, 0), xaRtActEmitParRunNest2Onto)
}

// Copy level-1 thunks, swap to nested scratch heap, publish level-1 job pointer, and wake idle workers.
func xaRtActEmitParRunNest2Onto(acc any) any {
	return xaAsm(acc, movRr(7, 11), movRr(6, 9), call("rt_pool_zero_qwords"), movRm(8, 5, -40), leaRm(8, 8, 11), movRm(3, 5, -64), movRm(10, 3, 32), movRm(11, 5, -56), movRi(9, 0), label("rt_prn_fill"), cmpRr(9, 11), jcc("ae", "rt_prn_pub"), movRx64(1, 8, 9), movXr64(10, 9, 1), addRi(9, 1), jmp("rt_prn_fill"), label("rt_prn_pub"), leaRm(7, 5, -448), call("rt_pool_enter_nest_steal"), xaRtActEmitLoadPoolOnto(8), movRm(3, 5, -64), movMr(8, 2184, 3), movRi(0, 1), lockXaddMr(8, 32, 0), leaRm(7, 8, 32), movRm(2, 8, 16), xaRtActEmitFutexOnto(129), xaRtActEmitParRunNestWaitOnto)
}

// Steal level-1 thunks locally and futex-wait until all N nested tasks complete.
func xaRtActEmitParRunNestWaitOnto(acc any) any {
	return xaAsm(acc, label("rt_prn_steal"), movRm(8, 5, -64), movRi(0, 1), lockXaddMr(8, 16, 0), movRm(9, 8, 8), cmpRr(0, 9), jcc("ae", "rt_prn_wdone"), movRr(7, 8), movRr(6, 0), call("rt_pool_exec_task"), xaRtActEmitLoadPoolOnto(8), movRi(0, 1), lockXaddMr(8, 2192, 0), jmp("rt_prn_steal"), label("rt_prn_wdone"), xaRtActEmitLoadPoolOnto(8), movRm(2, 8, 2192), movRm(9, 5, -56), cmpRr(2, 9), jcc("ae", "rt_prn_clr"), leaRm(7, 8, 2192), xaRtActEmitFutexOnto(128), jmp("rt_prn_wdone"), xaRtActEmitParRunNestFinOnto)
}

// Clear level-1 job pointer, drain active helpers, restore worker heap, and check level-1 task traps.
func xaRtActEmitParRunNestFinOnto(acc any) any {
	return xaAsm(acc, label("rt_prn_clr"), xaRtActEmitLoadPoolOnto(8), movRi(0, 0), lockXchgMr(8, 2184, 0), label("rt_prn_whlp"), xaRtActEmitLoadPoolOnto(8), movRm(2, 8, 2200), cmpRi(2, 0), jcc("e", "rt_prn_exit"), leaRm(7, 8, 2200), xaRtActEmitFutexOnto(128), jmp("rt_prn_whlp"), label("rt_prn_exit"), leaRm(7, 5, -448), call("rt_pool_exit_steal"), movRm(2, 5, -64), movRm(7, 2, 40), movRm(6, 5, -56), movRi(1, 0), xaRtActEmitLoadPoolOnto(8), leaRm(8, 8, 2176), call("rt_pool_check_traps"), xaRtActEmitParRunNdecOnto)
}

// Decode level-1 nested par-run task outputs into the result vector via write barriers.
func xaRtActEmitParRunNdecOnto(acc any) any {
	return xaAsm(acc, movRm(7, 5, -56), call("rt_pool_alloc_vec_nil"), movMr(5, -48, 0), movRi(0, 0), movMr(5, -80, 0), label("rt_prn_decl"), movRm(9, 5, -80), movRm(6, 5, -56), cmpRr(9, 6), jcc("ae", "rt_prn_done"), movRm(10, 5, -64), movRm(10, 10, 40), movRx64(7, 10, 9), call("rt_pool_dec_out"), movRr(6, 0), movRm(8, 5, -48), leaRm(7, 8, 11), movRm(9, 5, -80), shlRi(9, 3), addRr(7, 9), call("rt_rem_slot"), movRm(9, 5, -80), addRi(9, 1), movMr(5, -80, 9), jmp("rt_prn_decl"), xaRtActEmitParRunSeqOnto)
}

// Release level-1 lock and emit the sequential par-run fallback executing thunks via rt_call_clo_task.
func xaRtActEmitParRunSeqOnto(acc any) any {
	return xaAsm(acc, label("rt_prn_done"), xaRtActEmitLoadPoolOnto(8), movRi(0, 0), movMr(8, 2176, 0), xaRtActEmitGs432MaskOnto(0, -9), movRm(0, 5, -48), xaRtEpiOnto, label("rt_pr_seq"), movRm(7, 5, -56), call("rt_pool_alloc_vec_nil"), movMr(5, -48, 0), movRi(0, 0), movMr(5, -80, 0), label("rt_prs_loop"), movRm(9, 5, -80), movRm(6, 5, -56), cmpRr(9, 6), jcc("ae", "rt_prs_done"), call("rt_sandbox_tick"), movRm(8, 5, -40), leaRm(8, 8, 11), movRx64(7, 8, 9), movRi(6, 0), movRr(2, 4), call("rt_call_clo_task"), movRr(6, 0), movRm(8, 5, -48), leaRm(7, 8, 11), movRm(9, 5, -80), shlRi(9, 3), addRr(7, 9), call("rt_rem_slot"), movRm(9, 5, -80), addRi(9, 1), movMr(5, -80, 9), jmp("rt_prs_loop"), label("rt_prs_done"), movRm(0, 5, -48), xaRtEpiOnto)
}

// Emit rt_b_future: validate thunk and create a deferred (state=1) future inside sandboxes or enqueue asynchronously otherwise.
func xaRtActEmitFuturesOnto(acc any) any {
	return xaAsm(acc, label("rt_b_future"), movRr(0, 7), andRi(0, 7), cmpRi(0, 4), jcc("ne", "rt_act_err_not_fn"), movRgs(0, 320), cmpRi(0, 2), jcc("ne", "rt_fut_async"), xaRtProWith(4, 8), movMr(5, -40, 7), movRi(7, 24), call("rt_alloc"), movMr(5, -48, 0), movRi(1, 6320), movMr(0, 0, 1), movRi(1, 1), movMr(0, 16, 1), leaRm(7, 0, 8), movRm(6, 5, -40), call("rt_rem_slot"), movRm(0, 5, -48), addRi(0, 5), xaRtEpiOnto, xaRtActEmitFuturesAsyncOnto)
}

// Pack a capturing thunk closure into an rt_xfer image and initialize a refcounted (refcnt=2) 4 KiB future control block.
func xaRtActEmitFuturesAsyncOnto(acc any) any {
	return xaAsm(acc, label("rt_fut_async"), xaRtProWith(4, 40), movMr(5, -40, 7), call("rt_enter_multicore"), call("rt_pool_ensure_init"), movRm(8, 5, -40), movRm(9, 8, 20), cmpRi(9, 0), jcc("g", "rt_fa_enc"), movRm(9, 8, 28), cmpRi(9, 7), jcc("e", "rt_fa_noenv"), label("rt_fa_enc"), movRr(7, 8), call("rt_xfer_pack"), cmpRi(0, 0), jcc("e", "rt_xfer_raise"), movMr(5, -56, 0), jmp("rt_fa_blk"), label("rt_fa_noenv"), movRi(0, 0), movMr(5, -56, 0), label("rt_fa_blk"), movRi(7, 0), call("rt_msg_alloc"), movMr(5, -48, 0), movRi(1, 0), movMr(0, 0, 1), movMr(0, 40, 1), movRm(8, 5, -40), movRm(1, 8, 4), movMr(0, 8, 1), movRm(1, 8, 12), movMr(0, 16, 1), movRm(1, 8, 20), movMr(0, 24, 1), movRm(1, 5, -56), movMr(0, 32, 1), movRi(1, 2), movMr(0, 48, 1), movRi(1, 0), movMr(0, 56, 1), xaRtActEmitFuturesRingOnto)
}

// Enqueue a future control block into the 256-slot thread-pool future ring and futex-wake one idle worker.
func xaRtActEmitFuturesRingOnto(acc any) any {
	return xaAsm(acc, xaRtActEmitLoadPoolOnto(8), leaRm(7, 8, 2552), call("rt_act_spin_lock"), xaRtActEmitLoadPoolOnto(8), movRm(9, 8, 2528), cmpRi(9, 0), jcc("ne", "rt_far_have"), movRi(7, 2048), call("rt_perm_alloc"), xaRtActEmitLoadPoolOnto(8), movMr(8, 2528, 0), movRr(9, 0), label("rt_far_have"), movRm(10, 8, 2536), movRm(11, 8, 2544), movRr(1, 11), subRr(1, 10), cmpRi(1, 256), jcc("ae", "rt_far_full"), movRr(2, 11), andRi(2, 255), movRm(0, 5, -48), movXr64(9, 2, 0), addRi(11, 1), movMr(8, 2544, 11), leaRm(7, 8, 2552), call("rt_act_spin_unlock"), xaRtActEmitLoadPoolOnto(8), movRi(0, 1), lockXaddMr(8, 32, 0), leaRm(7, 8, 32), movRi(2, 1), xaRtActEmitFutexOnto(129), jmp("rt_fa_alloc_obj"), xaRtActEmitFuturesRing2Onto)
}

// Fall back to a lazy (state=1) future when the ring is full (restoring slab headers before freeing), then allocate the tag-5 future.
func xaRtActEmitFuturesRing2Onto(acc any) any {
	return xaAsm(acc, label("rt_far_full"), leaRm(7, 8, 2552), call("rt_act_spin_unlock"), movRm(7, 5, -48), movRi(1, 4096), movMr(7, 8, 1), movRi(1, 0), movMr(7, 16, 1), call("rt_msg_free"), movRm(7, 5, -56), call("rt_msg_free"), movRi(0, 1), movMr(5, -48, 0), label("rt_fa_alloc_obj"), movRi(7, 24), call("rt_alloc"), movRi(1, 6320), movMr(0, 0, 1), movRm(1, 5, -48), movMr(0, 16, 1), cmpRi(1, 1), jcc("e", "rt_fa_lazy_slot"), movRi(1, 7), movMr(0, 8, 1), addRi(0, 5), xaRtEpiOnto, label("rt_fa_lazy_slot"), movMr(5, -56, 0), leaRm(7, 0, 8), movRm(6, 5, -40), call("rt_rem_slot"), movRm(0, 5, -56), addRi(0, 5), xaRtEpiOnto, xaRtActEmitForceOnto)
}

// Emit rt_b_force: return cached value (state 0), run lazy thunk (state 1), or CAS-steal pending async future (state 0->1).
func xaRtActEmitForceOnto(acc any) any {
	return xaAsm(acc, label("rt_b_force"), movRr(0, 7), andRi(0, 7), cmpRi(0, 5), jcc("ne", "rt_err_not_future"), movRm(0, 7, -5), andRi(0, 248), cmpRi(0, 176), jcc("ne", "rt_err_not_future"), movRm(8, 7, 11), cmpRi(8, 0), jcc("ne", "rt_bfo_chk1"), movRm(0, 7, 3), ret(), label("rt_bfo_chk1"), cmpRi(8, 1), jcc("ne", "rt_bfo_blk"), movRm(7, 7, 3), movRi(6, 0), movRr(2, 4), jmp("rt_call_clo_task"), label("rt_bfo_blk"), xaRtProWith(5, 16), movMr(5, -48, 7), movMr(5, -56, 8), movRm(0, 8, 0), cmpRi(0, 0), jcc("ne", "rt_bfo_wait"), movRgs(1, 320), cmpRi(1, 2), jcc("e", "rt_bfo_sb_pend_err"), movRi(9, 1), lockCmpxchgMr(8, 0, 9), jcc("ne", "rt_bfo_wait"), movRr(7, 8), call("rt_pool_exec_future"), jmp("rt_bfo_wait"), xaRtActEmitForceWaitOnto)
}

// Futex-wait on a running async future (rejecting pending external futures inside sandbox) and unpack value (2) or re-raise error (3).
func xaRtActEmitForceWaitOnto(acc any) any {
	return xaAsm(acc, label("rt_bfo_wait"), movRm(8, 5, -56), movRm(2, 8, 0), cmpRi(2, 2), jcc("e", "rt_bfo_done2"), cmpRi(2, 3), jcc("e", "rt_bfo_done3"), movRgs(0, 320), cmpRi(0, 2), jcc("e", "rt_bfo_sb_pend_err"), leaRm(7, 8, 0), xaRtActEmitFutexOnto(128), jmp("rt_bfo_wait"), label("rt_bfo_sb_pend_err"), leaRip(7, "rt_msg_sb_ext_fut"), jmp("rt_fatal"), label("rt_bfo_done2"), movRm(7, 8, 40), call("rt_pool_dec_out_keep"), movMr(5, -40, 0), jmp("rt_bfo_cache"), label("rt_bfo_done3"), movRm(7, 8, 40), andRi(7, -8), call("rt_xfer_unpack"), movMr(5, -40, 0), movRi(7, 1), leaRm(6, 5, -40), call("rt_b_error"), xaRtEpiOnto, xaRtActEmitForceCacheOnto)
}

// Successful force of an unshared block (never sent to another thread; an arena is not active): cache the value in the
// future object (state 0), free the result message and drop the owner's reference. The pool ring holds the other
// reference until a worker pops the block, so a block is returned to the slab only when both are gone.
func xaRtActEmitForceCacheOnto(acc any) any {
	return xaAsm(acc, label("rt_bfo_cache"), movRm(8, 5, -56), movRm(1, 8, 56), cmpRi(1, 0), jcc("ne", "rt_bfo_ret"), movRgs(0, 65496), cmpRi(0, 0), jcc("ne", "rt_bfo_ret"), movRm(7, 5, -48), andRi(7, -8), movRgs(1, 16), cmpRr(7, 1), jcc("b", "rt_bfo_cold"), cmpRr(7, 12), jcc("b", "rt_bfo_cown"), label("rt_bfo_cold"), movRgs(1, 40), cmpRr(7, 1), jcc("b", "rt_bfo_ret"), movRgs(1, 56), cmpRr(7, 1), jcc("ae", "rt_bfo_ret"), label("rt_bfo_cown"), movRm(7, 5, -48), movRm(1, 7, 11), cmpRr(1, 8), jcc("ne", "rt_bfo_ret"), movRr(7, 8), call("rt_fut_free_res"), movRm(7, 5, -48), leaRm(7, 7, 3), movRm(6, 5, -40), call("rt_rem_slot"), movRm(7, 5, -48), movRi(1, 0), movMr(7, 11, 1), movRm(7, 5, -56), call("rt_fut_unref"), label("rt_bfo_ret"), movRm(0, 5, -40), xaRtEpiOnto, label("rt_fut_free_res"), movRm(0, 7, 40), testRi(0, 7), jcc("e", "rt_ffr_none"), cmpRi(0, 7), jcc("e", "rt_ffr_none"), movRi(1, 0), movMr(7, 40, 1), movRr(7, 0), andRi(7, -8), jmp("rt_msg_free"), label("rt_ffr_none"), ret(), label("rt_fut_unref"), movRi(0, -1), lockXaddMr(7, 48, 0), cmpRi(0, 1), jcc("ne", "rt_fur_ret"), push(7), call("rt_fut_free_res"), pop(7), movRi(1, 4096), movMr(7, 8, 1), movRi(1, 0), movMr(7, 16, 1), jmp("rt_msg_free"), label("rt_fur_ret"), ret(), xaRtActEmitFuturepOnto)
}

// Emit rt_b_futurep: return t iff argument is a tag-5 heap object with future subtag 176.
func xaRtActEmitFuturepOnto(acc any) any {
	return xaAsm(acc, label("rt_b_futurep"), movRr(0, 7), andRi(0, 7), cmpRi(0, 5), jcc("ne", "rt_act_ret_nil"), movRm(0, 7, -5), andRi(0, 248), cmpRi(0, 176), jcc("e", "rt_act_ret_t"), jmp("rt_act_ret_nil"))
}

// Emit rt_pool_run_avx2: fast guard rejecting sandbox/nested-pool/<=1-chunk native AVX2 parallel dispatch.
func xaRtActEmitPoolAvx2Onto(acc any) any {
	return xaAsm(acc, label("rt_pool_run_avx2"), movRgs(0, 320), cmpRi(0, 2), jcc("e", "rt_pra_no"), movRgs(0, 272), cmpRi(0, 2), jcc("e", "rt_pra_no"), cmpRi(6, 1), jcc("g", "rt_pra_go"), label("rt_pra_no"), movRi(0, 0), ret(), xaRtActEmitPoolAvx2BodyOnto)
}

// Ensure multicore/pool initialization and try-acquire level-0 lock for native kind-2 AVX2 chunk execution.
func xaRtActEmitPoolAvx2BodyOnto(acc any) any {
	return xaAsm(acc, label("rt_pra_go"), xaRtProWith(3, 48), movMr(5, -40, 7), movMr(5, -48, 6), movMr(5, -56, 2), movRrip(0, "rt_multicore_active"), cmpRi(0, 0), jcc("ne", "rt_pra_init"), movRgs(0, 104), movRgs(1, 112), orRr(0, 1), cmpRi(0, 0), jcc("ne", "rt_pra_init"), call("rt_enter_multicore"), label("rt_pra_init"), call("rt_pool_ensure_init"), xaRtActEmitLoadPoolOnto(8), movMr(5, -64, 8), movRm(9, 8, 16), cmpRi(9, 0), jcc("e", "rt_pra_ret0"), xaRtActEmitPoolTrylockOnto(40, 9, 4, "rt_pra_ret0"), jmp("rt_pra_pub"), label("rt_pra_ret0"), movRi(0, 0), xaRtEpiOnto, xaRtActEmitPoolAvx2RunOnto)
}

// Publish a kind-2 native kernel job (function pointer + arg struct + chunk count) and futex-wake pool workers.
func xaRtActEmitPoolAvx2RunOnto(acc any) any {
	return xaAsm(acc, label("rt_pra_pub"), movRm(8, 5, -64), leaRm(3, 8, 64), movMr(5, -72, 3), movRi(0, 2), movMr(3, 0, 0), movRm(1, 5, -48), movMr(3, 8, 1), movRi(0, 0), movMr(3, 16, 0), movMr(3, 24, 0), movRm(1, 5, -56), movMr(3, 32, 1), movMr(3, 40, 0), movMr(3, 48, 0), movRm(1, 5, -40), movMr(3, 56, 1), movMr(8, 48, 0), movMr(8, 24, 3), movRi(0, 1), lockXaddMr(8, 2144, 0), movRi(0, 1), lockXaddMr(8, 32, 0), leaRm(7, 8, 32), movRm(2, 8, 16), xaRtActEmitFutexOnto(129), xaRtActEmitPoolAvx2StealOnto)
}

// Run native AVX2 chunks directly on the caller (no heap swap needed), wait for workers, and release level-0 lock.
func xaRtActEmitPoolAvx2StealOnto(acc any) any {
	return xaAsm(acc, label("rt_pra_steal"), movRm(8, 5, -72), movRi(0, 1), lockXaddMr(8, 16, 0), movRm(2, 5, -48), cmpRr(0, 2), jcc("ae", "rt_pra_wait"), movRm(7, 5, -56), movRr(6, 0), movRm(10, 5, -40), callR(10), jmp("rt_pra_steal"), label("rt_pra_wait"), movRm(8, 5, -64), movRm(2, 8, 48), movRm(9, 8, 16), cmpRr(2, 9), jcc("ae", "rt_pra_done"), leaRm(7, 8, 48), xaRtActEmitFutexOnto(128), jmp("rt_pra_wait"), label("rt_pra_done"), movRm(8, 5, -64), movRi(0, 0), movMr(8, 24, 0), movMr(8, 40, 0), xaRtActEmitGs432MaskOnto(0, -5), movRi(0, 1), xaRtEpiOnto)
}

// Assemble the complete thread-pool subsystem: scratch heaps, codecs, task/future runners, pmap, pmap-vec, pfold, par-run, futures, and AVX2 pool.
func xaRtActEmitPoolPmapOnto(acc any) any {
	__th_1 := acc
	__th_2 := xaRtActEmitPoolHeapOnto(__th_1)
	__th_3 := xaRtActEmitPoolCodecOnto(__th_2)
	__th_4 := xaRtActEmitPoolExecTaskOnto(__th_3)
	__th_5 := xaRtActEmitPoolExecFutOnto(__th_4)
	__th_6 := xaRtActEmitPoolInitOnto(__th_5)
	__th_7 := xaRtActEmitPoolWorkerOnto(__th_6)
	__th_8 := xaRtActEmitPmapOnto(__th_7)
	__th_9 := xaRtActEmitPmapVecOnto(__th_8)
	__th_10 := xaRtActEmitPfoldOnto(__th_9)
	__th_11 := xaRtActEmitParRunOnto(__th_10)
	__th_12 := xaRtActEmitFuturesOnto(__th_11)
	return xaRtActEmitPoolAvx2Onto(__th_12)
}

// Emit a NUL-terminated 8-byte-aligned ASCII string literal in .data for isolated-sandbox paths and diagnostics.
func xaRtActEmitIsoCstrOnto(lbl any, text any, acc any) any {
	return xaAsm(acc, label(lbl), ascii(text), zeroBytes(1), align8())
}

// Pack one 8-byte classic BPF sock_filter instruction (code, jt, jf, k) as a little-endian .data quad.
func xaRtActEmitIsoBpfIns(code any, jt any, jf any, k any, acc any) any {
	lo := (code + ((jt * 65536) + (jf * 16777216)))
	q := (lo + (k * 4294967296))
	return xaAsm(acc, quadData(q))
}

// Emit the 35-instruction seccomp-BPF filter restricting isolated sandbox workers to read(0), write(1), anon mmap/mprotect(no W+X)/munmap, and exit.
func xaRtActEmitIsoBpfOnto(acc any) any {
	return xaAsm(acc, align8(), label("rt_iso_seccomp_bpf"), xaRtActEmitIsoBpfIns(32, 0, 0, 4), xaRtActEmitIsoBpfIns(21, 0, 32, 3221225534), xaRtActEmitIsoBpfIns(32, 0, 0, 0), xaRtActEmitIsoBpfIns(21, 6, 0, 0), xaRtActEmitIsoBpfIns(21, 9, 0, 1), xaRtActEmitIsoBpfIns(21, 12, 0, 9), xaRtActEmitIsoBpfIns(21, 21, 0, 10), xaRtActEmitIsoBpfIns(21, 25, 0, 11), xaRtActEmitIsoBpfIns(21, 24, 0, 60), xaRtActEmitIsoBpfIns(21, 23, 24, 231), xaRtActEmitIsoBpfIns(32, 0, 0, 20), xaRtActEmitIsoBpfIns(21, 0, 22, 0), xaRtActEmitIsoBpfIns(32, 0, 0, 16), xaRtActEmitIsoBpfIns(21, 19, 20, 0), xaRtActEmitIsoBpfIns(32, 0, 0, 20), xaRtActEmitIsoBpfIns(21, 0, 18, 0), xaRtActEmitIsoBpfIns(32, 0, 0, 16), xaRtActEmitIsoBpfIns(21, 15, 16, 1), xaRtActEmitIsoBpfIns(32, 0, 0, 36), xaRtActEmitIsoBpfIns(21, 0, 14, 0), xaRtActEmitIsoBpfIns(32, 0, 0, 32), xaRtActEmitIsoBpfIns(69, 12, 0, 4), xaRtActEmitIsoBpfIns(32, 0, 0, 40), xaRtActEmitIsoBpfIns(69, 0, 10, 32), xaRtActEmitIsoBpfIns(32, 0, 0, 52), xaRtActEmitIsoBpfIns(21, 0, 8, 4294967295), xaRtActEmitIsoBpfIns(32, 0, 0, 48), xaRtActEmitIsoBpfIns(21, 5, 6, 4294967295), xaRtActEmitIsoBpfIns(32, 0, 0, 36), xaRtActEmitIsoBpfIns(21, 0, 4, 0), xaRtActEmitIsoBpfIns(32, 0, 0, 32), xaRtActEmitIsoBpfIns(69, 0, 1, 2), xaRtActEmitIsoBpfIns(69, 1, 0, 4), xaRtActEmitIsoBpfIns(6, 0, 0, 2147418112), xaRtActEmitIsoBpfIns(6, 0, 0, 2147483648))
}

// Emit .data closure, seccomp-BPF program, exec paths, and error message strings for xa-jit-sandbox-isolated.
func xaRtActEmitIsoRodataOnto(acc any) any {
	return xaAsm(acc, align8(), label("rt_clo_xa_jit_sandbox_isolated"), quadData(10272), quadLabel("rt_b_xa_jit_sandbox_isolated"), quadData(-1), quadData(0), quadData(7), xaRtActEmitIsoBpfOnto, xaRtActEmitIsoCstrOnto("rt_iso_cstr_self_exe", "/proc/self/exe"), xaRtActEmitIsoCstrOnto("rt_iso_cstr_worker_flag", "--sandbox-worker"), xaRtActEmitIsoCstrOnto("rt_iso_cstr_no_tc_flag", "--no-typecheck"), xaRtActEmitIsoCstrOnto("rt_iso_cstr_dashdash", "--"), xaRtActEmitIsoCstrOnto("rt_iso_vf_call", "--call"), xaRtActEmitIsoCstrOnto("rt_iso_vf_args", "--args"), xaRtActEmitIsoCstrOnto("rt_iso_vf_arg", "--arg"), xaRtActEmitIsoCstrOnto("rt_iso_vf_intarg", "--int-arg"), xaRtActEmitIsoCstrOnto("rt_iso_vf_filearg", "--file-arg"), xaRtActEmitIsoCstrOnto("rt_iso_vf_filearg2", "--file-arg2"), xaRtActEmitIsoCstrOnto("rt_iso_vf_alnfilearg", "--aln-file-arg"), xaRtActEmitIsoCstrOnto("rt_iso_vf_alnmanifest", "--aln-manifest"), xaRtActEmitIsoCstrOnto("rt_iso_vf_out", "--out"), xaRtActEmitIsoCstrOnto("rt_iso_vf_outelf", "--out-elf"), xaRtActEmitIsoCstrOnto("rt_iso_vf_outelfhex", "--out-elf-hex"), xaRtActEmitIsoCstrOnto("rt_iso_vf_jitaln", "--jit-aln"), xaRtActEmitIsoCstrOnto("rt_iso_vf_gcsize", "--gc-size"), xaRtActEmitIsoCstrOnto("rt_iso_vf_gcthresh", "--gc-thresh"), xaRtActEmitIsoCstrOnto("rt_iso_vf_gcs", "-s"), xaRtActEmitIsoCstrOnto("rt_iso_vf_bench", "--bench"), xaRtActEmitIsoCstrOnto("rt_iso_vf_replinit", "--repl-init"), xaRtActEmitIsoCstrOnto("rt_iso_vf_replstep", "--repl-step"), xaRtActEmitIsoCstrOnto("rt_iso_vf_replreply", "--repl-reply"), xaRtActEmitIsoCstrOnto("rt_iso_vf_turnsep", "--turn-sep"), xaRtActEmitIsoCstrOnto("rt_iso_vf_scriptfile", "--script-file"), align8(), label("rt_iso_val_flags"), quadLabel("rt_iso_vf_call"), quadLabel("rt_iso_vf_args"), quadLabel("rt_iso_vf_arg"), quadLabel("rt_iso_vf_intarg"), quadLabel("rt_iso_vf_filearg"), quadLabel("rt_iso_vf_filearg2"), quadLabel("rt_iso_vf_alnfilearg"), quadLabel("rt_iso_vf_alnmanifest"), quadLabel("rt_iso_vf_out"), quadLabel("rt_iso_vf_outelf"), quadLabel("rt_iso_vf_outelfhex"), quadLabel("rt_iso_vf_jitaln"), quadLabel("rt_iso_vf_gcsize"), quadLabel("rt_iso_vf_gcthresh"), quadLabel("rt_iso_vf_gcs"), quadLabel("rt_iso_vf_bench"), quadLabel("rt_iso_vf_replinit"), quadLabel("rt_iso_vf_replstep"), quadLabel("rt_iso_vf_replreply"), quadLabel("rt_iso_vf_turnsep"), quadLabel("rt_iso_vf_scriptfile"), quadData(0), xaRtActEmitIsoCstrOnto("rt_iso_cstr_none", "none"), xaRtActEmitIsoCstrOnto("rt_iso_msg_arity", "xa-jit-sandbox-isolated expects 6 or 7 arguments"), xaRtActEmitIsoCstrOnto("rt_iso_msg_fn", "Isolated sandbox invalid fn-name"), xaRtActEmitIsoCstrOnto("rt_iso_msg_args", "Isolated sandbox invalid args"), xaRtActEmitIsoCstrOnto("rt_iso_msg_caps", "Isolated sandbox requires caps=none"), xaRtActEmitIsoCstrOnto("rt_iso_msg_limits", "Isolated sandbox invalid limits"), xaRtActEmitIsoCstrOnto("rt_iso_msg_enc", "Isolated sandbox request encode failed"), xaRtActEmitIsoCstrOnto("rt_iso_msg_pipe", "Isolated sandbox pipe failed"), xaRtActEmitIsoCstrOnto("rt_iso_msg_fork", "Isolated sandbox fork failed"), xaRtActEmitIsoCstrOnto("rt_iso_msg_timeout", "Isolated sandbox timeout"), xaRtActEmitIsoCstrOnto("rt_iso_msg_seccomp", "Isolated sandbox seccomp violation"), xaRtActEmitIsoCstrOnto("rt_iso_msg_xcpu", "Isolated sandbox CPU limit exceeded"), xaRtActEmitIsoCstrOnto("rt_iso_msg_segv", "Isolated sandbox memory/stack fault"), xaRtActEmitIsoCstrOnto("rt_iso_msg_term", "Isolated sandbox terminated"), xaRtActEmitIsoCstrOnto("rt_iso_msg_inv_rep", "Isolated sandbox invalid reply"), xaRtActEmitIsoCstrOnto("rt_iso_msg_mal_rep", "Isolated sandbox malformed reply"), xaRtActEmitIsoCstrOnto("rt_iso_msg_rep_big", "Isolated sandbox reply too large"), xaRtActEmitIsoCstrOnto("rt_iso_msg_forms", "Isolated sandbox invalid forms"), align8())
}

// Emit rt_iso_mk_err (build #(err msg) vector) and rt_iso_encode_into (fixed-buffer wire encoder for pipe IPC).
func xaRtActEmitIsoHelpersOnto(acc any) any {
	return xaAsm(acc, label("rt_iso_mk_err"), xaRtProWith(5, 16), movMr(5, -56, 7), call("rt_cstr_len"), movRm(7, 5, -56), movRr(6, 0), call("rt_str_from_buf"), movMr(5, -48, 0), leaRip(7, "rt_sym_err_cstr"), movRi(6, 3), call("rt_intern_buf"), movMr(5, -40, 0), movRi(7, 32), call("rt_alloc"), movRi(2, 8296), movMr(0, 0, 2), movRi(1, 2), movMr(0, 8, 1), movRm(8, 5, -40), movMr(0, 16, 8), movRm(9, 5, -48), movMr(0, 24, 9), movRr(7, 0), call("rt_vec_rem_chk"), xaRtEpiOnto, label("rt_iso_encode_into"), xaRtProWith(3, 48), movMr(5, -72, 6), movRi(8, 0), movMr(5, -64, 8), movMr(5, -56, 2), movRi(8, 5), movMr(5, -48, 8), movGsr(65512, 5), movRr(6, 7), leaRm(7, 5, -72), call("rt_menc_val"), movRi(1, 0), movGsr(456, 1), movGsr(464, 1), movGsr(65512, 1), movRm(0, 5, -64), movRi(2, 1), xaRtEpiOnto)
}

// Emit rt_iso_now_ms (CLOCK_MONOTONIC ms) and rt_iso_wait_reap (EINTR-safe wait4 child reaper).
func xaRtActEmitIsoTimeWaitOnto(acc any) any {
	return xaAsm(acc, label("rt_iso_now_ms"), push(5), movRr(5, 4), subRi(4, 16), movRi(7, 1), leaRm(6, 5, -16), movRi(0, 228), syscall(), cmpRi(0, 0), jcc("ge", "rt_iso_nms_ok"), movRi(0, 0), jmp("rt_iso_nms_done"), label("rt_iso_nms_ok"), movRm(8, 5, -16), movRi(1, 1000), imulRr(8, 1), movRm(0, 5, -8), movRi(2, 0), movRi(1, 1000000), divR(1), addRr(0, 8), label("rt_iso_nms_done"), movRr(4, 5), pop(5), ret(), label("rt_iso_wait_reap"), push(5), movRr(5, 4), subRi(4, 16), movMr(5, -8, 7), label("rt_iso_wr_loop"), movRi(0, 0), movMr(5, -16, 0), movRm(7, 5, -8), leaRm(6, 5, -16), movRi(2, 0), movRi(10, 0), movRi(0, 61), syscall(), cmpRi(0, -4), jcc("e", "rt_iso_wr_loop"), leaRm(8, 5, -16), movRi(9, 0), movRx32(0, 8, 9), movRr(4, 5), pop(5), ret())
}

// Emit rt_iso_write_timed: poll(POLLOUT)+write loop with monotonic ms deadline (-2 on timeout, -1 on error).
func xaRtActEmitIsoWriteTimedOnto(acc any) any {
	return xaAsm(acc, label("rt_iso_write_timed"), push(5), movRr(5, 4), subRi(4, 48), movMr(5, -8, 7), movMr(5, -16, 6), movMr(5, -24, 2), movMr(5, -32, 1), label("rt_iso_wt_loop"), movRm(0, 5, -24), cmpRi(0, 0), jcc("le", "rt_iso_wt_ok"), call("rt_iso_now_ms"), movRm(2, 5, -32), subRr(2, 0), cmpRi(2, 0), jcc("le", "rt_iso_wt_to"), movRi(0, 0), movMr(5, -40, 0), movRm(10, 5, -8), leaRm(8, 5, -40), movRi(9, 0), movXr32(8, 9, 10), movRi(0, 4), movMr8(5, -36, 0), leaRm(7, 5, -40), movRi(6, 1), movRi(0, 7), syscall(), cmpRi(0, -4), jcc("e", "rt_iso_wt_loop"), cmpRi(0, 0), jcc("e", "rt_iso_wt_to"), jcc("l", "rt_iso_wt_err"), movzxRm8(0, 5, -34), testRi(0, 56), jcc("ne", "rt_iso_wt_err"), testRi(0, 4), jcc("e", "rt_iso_wt_loop"), movRm(2, 5, -24), cmpRi(2, 4096), jcc("be", "rt_iso_wt_szok"), movRi(2, 4096), label("rt_iso_wt_szok"), movRm(7, 5, -8), movRm(6, 5, -16), movRi(0, 1), syscall(), cmpRi(0, -4), jcc("e", "rt_iso_wt_loop"), cmpRi(0, -11), jcc("e", "rt_iso_wt_loop"), cmpRi(0, 0), jcc("le", "rt_iso_wt_err"), movRm(8, 5, -16), addRr(8, 0), movMr(5, -16, 8), movRm(9, 5, -24), subRr(9, 0), movMr(5, -24, 9), jmp("rt_iso_wt_loop"), label("rt_iso_wt_ok"), movRi(0, 0), movRr(4, 5), pop(5), ret(), label("rt_iso_wt_err"), movRi(0, -1), movRr(4, 5), pop(5), ret(), label("rt_iso_wt_to"), movRi(0, -2), movRr(4, 5), pop(5), ret())
}

// Emit rt_iso_read_timed: poll(POLLIN)+read loop with monotonic ms deadline (-2 on timeout, -1 on EOF/error).
func xaRtActEmitIsoReadTimedOnto(acc any) any {
	return xaAsm(acc, label("rt_iso_read_timed"), push(5), movRr(5, 4), subRi(4, 48), movMr(5, -8, 7), movMr(5, -16, 6), movMr(5, -24, 2), movMr(5, -32, 1), label("rt_iso_rdt_loop"), movRm(0, 5, -24), cmpRi(0, 0), jcc("le", "rt_iso_rdt_ok"), call("rt_iso_now_ms"), movRm(2, 5, -32), subRr(2, 0), cmpRi(2, 0), jcc("le", "rt_iso_rdt_to"), movRi(0, 0), movMr(5, -40, 0), movRm(10, 5, -8), leaRm(8, 5, -40), movRi(9, 0), movXr32(8, 9, 10), movRi(0, 1), movMr8(5, -36, 0), leaRm(7, 5, -40), movRi(6, 1), movRi(0, 7), syscall(), cmpRi(0, -4), jcc("e", "rt_iso_rdt_loop"), cmpRi(0, 0), jcc("e", "rt_iso_rdt_to"), jcc("l", "rt_iso_rdt_err"), movzxRm8(0, 5, -34), testRi(0, 1), jcc("e", "rt_iso_rdt_err"), movRm(7, 5, -8), movRm(6, 5, -16), movRm(2, 5, -24), movRi(0, 0), syscall(), cmpRi(0, -4), jcc("e", "rt_iso_rdt_loop"), cmpRi(0, -11), jcc("e", "rt_iso_rdt_loop"), cmpRi(0, 0), jcc("le", "rt_iso_rdt_err"), movRm(8, 5, -16), addRr(8, 0), movMr(5, -16, 8), movRm(9, 5, -24), subRr(9, 0), movMr(5, -24, 9), jmp("rt_iso_rdt_loop"), label("rt_iso_rdt_ok"), movRi(0, 0), movRr(4, 5), pop(5), ret(), label("rt_iso_rdt_err"), movRi(0, -1), movRr(4, 5), pop(5), ret(), label("rt_iso_rdt_to"), movRi(0, -2), movRr(4, 5), pop(5), ret())
}

// Validate the isolated sandbox's forms argument is nil, a pair/list, or a <=1 MiB source string.
func xaRtActEmitIsoPChkformsOnto(acc any) any {
	return xaAsm(acc, movRm(8, 5, -40), cmpRi(8, 7), jcc("e", "rt_iso_p_formsok"), movRr(0, 8), andRi(0, 7), cmpRi(0, 1), jcc("e", "rt_iso_p_formsok"), cmpRi(0, 2), jcc("ne", "rt_iso_p_eforms"), movRm(9, 8, 6), cmpRi(9, 1048576), jcc("a", "rt_iso_p_eforms"), label("rt_iso_p_formsok"))
}

// Emit rt_b_xa_jit_sandbox_isolated entry: reject nested sandbox calls and validate arity, forms, NUL-free fn-name, args, and caps=none.
func xaRtActEmitIsoParentValOnto(acc any) any {
	return xaAsm(acc, label("rt_b_xa_jit_sandbox_isolated"), movRgs(0, 320), cmpRi(0, 2), jcc("e", "rt_sb_cap_err"), cmpRi(0, 1), jcc("e", "rt_sb_cap_err"), xaRtProWith(11, 144), movMr(5, -232, 7), movMr(5, -240, 6), cmpRi(7, 6), jcc("e", "rt_iso_p_aok"), cmpRi(7, 7), jcc("ne", "rt_iso_p_earity"), label("rt_iso_p_aok"), movRm(0, 6, 0), movMr(5, -40, 0), movRm(8, 6, 8), movMr(5, -48, 8), movRm(0, 6, 16), movMr(5, -56, 0), movRm(0, 6, 32), movMr(5, -64, 0), movRm(0, 6, 40), movMr(5, -72, 0), xaRtActEmitIsoPChkformsOnto, movRm(8, 5, -48), movRr(0, 8), andRi(0, 7), cmpRi(0, 2), jcc("ne", "rt_iso_p_efn"), movRm(9, 8, 6), cmpRi(9, 1), jcc("l", "rt_iso_p_efn"), cmpRi(9, 255), jcc("g", "rt_iso_p_efn"), leaRm(10, 8, 14), movRi(1, 0), label("rt_iso_p_fnnul"), cmpRr(1, 9), jcc("ae", "rt_iso_p_fnok"), movzxRx8(0, 10, 1), cmpRi(0, 0), jcc("e", "rt_iso_p_efn"), addRi(1, 1), jmp("rt_iso_p_fnnul"), label("rt_iso_p_fnok"), movRm(8, 5, -56), cmpRi(8, 7), jcc("e", "rt_iso_p_argsok"), movRr(0, 8), andRi(0, 7), cmpRi(0, 1), jcc("ne", "rt_iso_p_eargs"), label("rt_iso_p_argsok"), movRm(6, 5, -240), movRm(8, 6, 24), cmpRi(8, 7), jcc("e", "rt_iso_p_capsok"), movRr(0, 8), andRi(0, 7), cmpRi(0, 2), jcc("ne", "rt_iso_p_ecaps"), movRm(9, 8, 6), cmpRi(9, 4), jcc("ne", "rt_iso_p_ecaps"), leaRm(10, 8, 14), movRi(9, 0), movRx32(0, 10, 9), cmpRi(0, 1701736302), jcc("ne", "rt_iso_p_ecaps"), label("rt_iso_p_capsok"))
}

// Validate memory/fuel/timeout limits, pack the 5-element request vector, and wire-encode it into a 4 MiB mmap IPC buffer.
func xaRtActEmitIsoParentLimEncOnto(acc any) any {
	return xaAsm(acc, movRm(8, 5, -64), testRi(8, 7), jcc("ne", "rt_iso_p_elim"), sarRi(8, 3), cmpRi(8, 1), jcc("l", "rt_iso_p_elim"), cmpRi(8, 67108864), jcc("g", "rt_iso_p_elim"), movRm(8, 5, -72), testRi(8, 7), jcc("ne", "rt_iso_p_elim"), sarRi(8, 3), cmpRi(8, 1), jcc("l", "rt_iso_p_elim"), cmpRi(8, 1000000000), jcc("g", "rt_iso_p_elim"), movRm(0, 5, -232), cmpRi(0, 7), jcc("e", "rt_iso_p_chkto"), movRi(8, 5000), movMr(5, -104, 8), jmp("rt_iso_p_took"), label("rt_iso_p_chkto"), movRm(6, 5, -240), movRm(8, 6, 48), testRi(8, 7), jcc("ne", "rt_iso_p_elim"), sarRi(8, 3), cmpRi(8, 1), jcc("l", "rt_iso_p_elim"), cmpRi(8, 60000), jcc("g", "rt_iso_p_elim"), movMr(5, -104, 8), label("rt_iso_p_took"), movRi(7, 56), call("rt_alloc"), movRi(2, 14440), movMr(0, 0, 2), movRi(1, 5), movMr(0, 8, 1), movRm(8, 5, -40), movMr(0, 16, 8), movRm(8, 5, -48), movMr(0, 24, 8), movRm(8, 5, -56), movMr(0, 32, 8), movRm(8, 5, -64), movMr(0, 40, 8), movRm(8, 5, -72), movMr(0, 48, 8), movRr(7, 0), call("rt_vec_rem_chk"), movMr(5, -80, 0), movRi(0, 9), movRi(7, 0), movRi(6, 4198400), movRi(2, 3), movRi(10, 34), movRi(8, -1), movRi(9, 0), syscall(), cmpRi(0, 0), jcc("le", "rt_iso_p_eenc0"), movMr(5, -112, 0), movRm(7, 5, -80), movRr(6, 0), movRi(2, 4194304), call("rt_iso_encode_into"), cmpRi(2, 0), jcc("e", "rt_iso_p_eenc"), cmpRi(0, 0), jcc("le", "rt_iso_p_eenc"), cmpRi(0, 4194304), jcc("a", "rt_iso_p_eenc"), movMr(5, -120, 0))
}

// Fallback loop closing fds 3..1024 in the forked worker if close_range(436) is unavailable on older kernels.
func xaRtActEmitIsoCrFbOnto(acc any) any {
	return xaAsm(acc, cmpRi(0, 0), jcc("ge", "rt_iso_p_crok"), movRi(14, 3), label("rt_iso_p_crloop"), cmpRi(14, 1024), jcc("g", "rt_iso_p_crok"), movRr(7, 14), movRi(0, 3), syscall(), addRi(14, 1), jmp("rt_iso_p_crloop"), label("rt_iso_p_crok"))
}

// Create CLOEXEC request/reply pipes, fork, remap stdin/stdout, close all other fds, and execve(/proc/self/exe, --sandbox-worker) with empty envp.
func xaRtActEmitIsoParentSpawnOnto(acc any) any {
	return xaAsm(acc, leaRm(7, 5, -128), movRi(6, 524288), movRi(0, 293), syscall(), cmpRi(0, 0), jcc("l", "rt_iso_p_epipe0"), leaRm(7, 5, -136), movRi(6, 524288), movRi(0, 293), syscall(), cmpRi(0, 0), jcc("l", "rt_iso_p_epipe1"), movRi(0, 57), syscall(), cmpRi(0, 0), jcc("l", "rt_iso_p_efork"), jcc("g", "rt_iso_p_parent"), leaRm(8, 5, -128), movRi(9, 0), movRx32(14, 8, 9), leaRm(8, 5, -136), movRi(9, 1), movRx32(15, 8, 9), cmpRi(14, 2), jcc("ge", "rt_iso_p_c0ok"), movRr(7, 14), movRi(6, 0), movRi(2, 3), movRi(0, 72), syscall(), cmpRi(0, 0), jcc("l", "rt_iso_p_cfail"), movRr(14, 0), label("rt_iso_p_c0ok"), cmpRi(15, 2), jcc("ge", "rt_iso_p_c1ok"), movRr(7, 15), movRi(6, 0), movRi(2, 3), movRi(0, 72), syscall(), cmpRi(0, 0), jcc("l", "rt_iso_p_cfail"), movRr(15, 0), label("rt_iso_p_c1ok"), label("rt_iso_p_cd0"), movRr(7, 14), movRi(6, 0), movRi(0, 33), syscall(), cmpRi(0, -4), jcc("e", "rt_iso_p_cd0"), cmpRi(0, 0), jcc("l", "rt_iso_p_cfail"), label("rt_iso_p_cd1"), movRr(7, 15), movRi(6, 1), movRi(0, 33), syscall(), cmpRi(0, -4), jcc("e", "rt_iso_p_cd1"), cmpRi(0, 0), jcc("l", "rt_iso_p_cfail"), movRi(7, 2), movRi(0, 3), syscall(), movRr(7, 14), movRi(0, 3), syscall(), movRr(7, 15), movRi(0, 3), syscall(), movRi(7, 3), movRi(6, 4294967295), movRi(2, 0), movRi(0, 436), syscall(), xaRtActEmitIsoCrFbOnto, movRi(14, 1), movRi(15, 0), movRrip(8, "rt_cli_argc"), movRrip(9, "rt_cli_argv"), cmpRi(9, 0), jcc("e", "rt_iso_p_ntc_done"), label("rt_iso_p_ntc_lp"), cmpRr(14, 8), jcc("ge", "rt_iso_p_ntc_done"), movRx64(7, 9, 14), cmpRi(7, 0), jcc("e", "rt_iso_p_ntc_done"), leaRip(6, "rt_iso_cstr_dashdash"), call("rt_cstr_eq"), cmpRi(0, 0), jcc("ne", "rt_iso_p_ntc_done"), movRx64(7, 9, 14), leaRip(6, "rt_iso_cstr_no_tc_flag"), call("rt_cstr_eq"), cmpRi(0, 0), jcc("e", "rt_iso_p_ntc_chkval"), movRi(15, 1), jmp("rt_iso_p_ntc_done"), label("rt_iso_p_ntc_chkval"), leaRip(10, "rt_iso_val_flags"), movRi(11, 0), label("rt_iso_p_ntc_vlp"), movRx64(6, 10, 11), cmpRi(6, 0), jcc("e", "rt_iso_p_ntc_nx"), movRx64(7, 9, 14), call("rt_cstr_eq"), cmpRi(0, 0), jcc("e", "rt_iso_p_ntc_vnx"), addRi(14, 2), jmp("rt_iso_p_ntc_lp"), label("rt_iso_p_ntc_vnx"), addRi(11, 1), jmp("rt_iso_p_ntc_vlp"), label("rt_iso_p_ntc_nx"), addRi(14, 1), jmp("rt_iso_p_ntc_lp"), label("rt_iso_p_ntc_done"), leaRip(7, "rt_iso_cstr_self_exe"), movMr(5, -216, 7), leaRip(0, "rt_iso_cstr_worker_flag"), movMr(5, -208, 0), movRi(0, 0), movMr(5, -200, 0), movMr(5, -192, 0), cmpRi(15, 0), jcc("e", "rt_iso_p_exec"), leaRip(0, "rt_iso_cstr_no_tc_flag"), movMr(5, -200, 0), label("rt_iso_p_exec"), movRi(0, 0), movMr(5, -224, 0), leaRm(6, 5, -216), leaRm(2, 5, -224), movRi(0, 59), syscall(), label("rt_iso_p_cfail"), movRi(7, 127), movRi(0, 231), syscall())
}

// Send length-prefixed request over pipe, read length-prefixed reply within timeout ms, then SIGKILL and reap the worker.
func xaRtActEmitIsoParentIoOnto(acc any) any {
	return xaAsm(acc, label("rt_iso_p_parent"), movMr(5, -144, 0), leaRm(8, 5, -128), movRi(9, 0), movRx32(7, 8, 9), movRi(0, 3), syscall(), leaRm(8, 5, -128), movRi(9, 1), movRx32(0, 8, 9), movMr(5, -168, 0), leaRm(8, 5, -136), movRi(9, 0), movRx32(0, 8, 9), movMr(5, -176, 0), leaRm(8, 5, -136), movRi(9, 1), movRx32(7, 8, 9), movRi(0, 3), syscall(), call("rt_iso_now_ms"), movRm(8, 5, -104), addRr(0, 8), movMr(5, -152, 0), movRm(8, 5, -112), leaRm(8, 8, 20), movRi(9, 0), movRm(2, 5, -120), movXr32(8, 9, 2), movRm(7, 5, -168), movRr(6, 8), addRi(2, 4), movRm(1, 5, -152), call("rt_iso_write_timed"), movMr(5, -184, 0), movRm(7, 5, -168), movRi(0, 3), syscall(), movRm(0, 5, -184), cmpRi(0, -2), jcc("e", "rt_iso_p_to_cl"), cmpRi(0, 0), jcc("l", "rt_iso_p_eof_cl"), movRm(7, 5, -176), movRm(6, 5, -112), addRi(6, 20), movRi(2, 4), movRm(1, 5, -152), call("rt_iso_read_timed"), cmpRi(0, -2), jcc("e", "rt_iso_p_to_cl"), cmpRi(0, 0), jcc("l", "rt_iso_p_eof_cl"), movRm(8, 5, -112), leaRm(8, 8, 20), movRi(9, 0), movRx32(2, 8, 9), cmpRi(2, 1), jcc("l", "rt_iso_p_badrep_cl"), movRm(9, 5, -64), sarRi(9, 3), cmpRi(9, 4096), jcc("ge", "rt_iso_p_rc_lo"), movRi(9, 4096), label("rt_iso_p_rc_lo"), cmpRi(9, 4194304), jcc("be", "rt_iso_p_rc_ok"), movRi(9, 4194304), label("rt_iso_p_rc_ok"), cmpRr(2, 9), jcc("a", "rt_iso_p_badrep_cl"), movMr(5, -120, 2), movRm(7, 5, -176), movRm(6, 5, -112), addRi(6, 24), movRm(1, 5, -152), call("rt_iso_read_timed"), cmpRi(0, -2), jcc("e", "rt_iso_p_to_cl"), cmpRi(0, 0), jcc("l", "rt_iso_p_eof_cl"), movRm(7, 5, -176), movRi(0, 3), syscall(), movRm(7, 5, -144), movRi(6, 9), movRi(0, 62), syscall(), movRm(7, 5, -144), call("rt_iso_wait_reap"))
}

// Structurally validate and decode the worker's reply, verify it is #(ok val) or #(err msg), unmap IPC buffer, and return it.
func xaRtActEmitIsoParentDecOnto(acc any) any {
	return xaAsm(acc, movMr(5, -184, 13), movRm(7, 5, -112), addRi(7, 24), movRm(6, 5, -120), addRr(6, 7), subRi(4, 32), movRi(1, 1024), movMr(4, 0, 1), movRm(1, 5, -64), sarRi(1, 6), cmpRi(1, 512), jcc("ge", "rt_iso_p_nb_lo"), movRi(1, 512), label("rt_iso_p_nb_lo"), cmpRi(1, 262144), jcc("be", "rt_iso_p_nb_ok"), movRi(1, 262144), label("rt_iso_p_nb_ok"), movMr(4, 8, 1), movRm(1, 5, -64), sarRi(1, 11), cmpRi(1, 64), jcc("ge", "rt_iso_p_mb_lo"), movRi(1, 64), label("rt_iso_p_mb_lo"), cmpRi(1, 65536), jcc("be", "rt_iso_p_mb_ok"), movRi(1, 65536), label("rt_iso_p_mb_ok"), movMr(4, 16, 1), movRr(13, 4), movRi(2, 0), call("rt_tcp_validate_val"), addRi(4, 32), movRm(13, 5, -184), movRm(8, 5, -112), addRi(8, 24), movRm(9, 5, -120), addRr(8, 9), cmpRr(0, 8), jcc("ne", "rt_iso_p_einvrep_u"), movRm(8, 5, -112), movRi(1, 1), shlRi(1, 62), movRm(9, 5, -120), orRr(9, 1), movMr(8, 16, 9), movRr(7, 8), call("rt_msg_decode"), movMr(5, -88, 0), movMr(5, -184, 2), movRm(7, 5, -112), movRi(6, 4198400), movRi(0, 11), syscall(), movRm(2, 5, -184), cmpRi(2, 0), jcc("e", "rt_iso_p_einvrep"), movRm(8, 5, -88), movRr(0, 8), andRi(0, 7), cmpRi(0, 5), jcc("ne", "rt_iso_p_emalrep"), movRm(0, 8, -5), andRi(0, 248), cmpRi(0, 104), jcc("ne", "rt_iso_p_emalrep"), movRm(0, 8, 3), cmpRi(0, 2), jcc("ne", "rt_iso_p_emalrep"), leaRip(7, "rt_sym_ok_cstr"), movRi(6, 2), call("rt_intern_buf"), movRm(8, 5, -88), movRm(9, 8, 11), cmpRr(9, 0), jcc("e", "rt_iso_p_retok"), leaRip(7, "rt_sym_err_cstr"), movRi(6, 3), call("rt_intern_buf"), movRm(8, 5, -88), movRm(9, 8, 11), cmpRr(9, 0), jcc("ne", "rt_iso_p_emalrep"), label("rt_iso_p_retok"), movRm(0, 5, -88), xaRtEpiOnto)
}

// Poll wait4(WNOHANG) up to 50 ms on premature pipe EOF, SIGKILL if stuck, and classify SIGSYS/SIGXCPU/SIGSEGV signals.
func xaRtActEmitIsoParentReapOnto(acc any) any {
	return xaAsm(acc, label("rt_iso_p_eof_cl"), movRm(7, 5, -176), movRi(0, 3), syscall(), movRi(0, 10), movMr(5, -184, 0), label("rt_iso_p_wnloop"), movRi(0, 0), movMr(5, -160, 0), movRm(7, 5, -144), leaRm(6, 5, -160), movRi(2, 1), movRi(10, 0), movRi(0, 61), syscall(), cmpRi(0, -4), jcc("e", "rt_iso_p_wnloop"), cmpRi(0, 0), jcc("g", "rt_iso_p_wngot"), jcc("l", "rt_iso_p_eterm_u"), movRm(0, 5, -184), subRi(0, 1), cmpRi(0, 0), jcc("le", "rt_iso_p_wnkill"), movMr(5, -184, 0), movRi(7, 0), movRi(6, 0), movRi(2, 5), movRi(0, 7), syscall(), jmp("rt_iso_p_wnloop"), label("rt_iso_p_wnkill"), movRm(7, 5, -144), movRi(6, 9), movRi(0, 62), syscall(), movRm(7, 5, -144), call("rt_iso_wait_reap"), jmp("rt_iso_p_wncls"), label("rt_iso_p_wngot"), leaRm(8, 5, -160), movRi(9, 0), movRx32(0, 8, 9), label("rt_iso_p_wncls"), andRi(0, 127), cmpRi(0, 31), jcc("e", "rt_iso_p_esec_u"), cmpRi(0, 24), jcc("e", "rt_iso_p_excpu_u"), cmpRi(0, 11), jcc("e", "rt_iso_p_esegv_u"), jmp("rt_iso_p_eterm_u"))
}

// Emit timeout, invalid-reply, fork-failure, and pipe-failure cleanup paths closing fds and reaping children.
func xaRtActEmitIsoParentErrsOnto(acc any) any {
	return xaAsm(acc, label("rt_iso_p_to_cl"), movRm(7, 5, -176), movRi(0, 3), syscall(), movRm(7, 5, -144), movRi(6, 9), movRi(0, 62), syscall(), movRm(7, 5, -144), call("rt_iso_wait_reap"), leaRip(7, "rt_iso_msg_timeout"), jmp("rt_iso_p_unmap_err"), label("rt_iso_p_badrep_cl"), movRm(7, 5, -176), movRi(0, 3), syscall(), movRm(7, 5, -144), movRi(6, 9), movRi(0, 62), syscall(), movRm(7, 5, -144), call("rt_iso_wait_reap"), label("rt_iso_p_einvrep_u"), leaRip(7, "rt_iso_msg_inv_rep"), jmp("rt_iso_p_unmap_err"), label("rt_iso_p_efork"), leaRm(8, 5, -136), movRi(9, 0), movRx32(7, 8, 9), movRi(0, 3), syscall(), leaRm(8, 5, -136), movRi(9, 1), movRx32(7, 8, 9), movRi(0, 3), syscall(), leaRm(8, 5, -128), movRi(9, 0), movRx32(7, 8, 9), movRi(0, 3), syscall(), leaRm(8, 5, -128), movRi(9, 1), movRx32(7, 8, 9), movRi(0, 3), syscall(), leaRip(7, "rt_iso_msg_fork"), jmp("rt_iso_p_unmap_err"), label("rt_iso_p_epipe1"), leaRm(8, 5, -128), movRi(9, 0), movRx32(7, 8, 9), movRi(0, 3), syscall(), leaRm(8, 5, -128), movRi(9, 1), movRx32(7, 8, 9), movRi(0, 3), syscall(), label("rt_iso_p_epipe0"), leaRip(7, "rt_iso_msg_pipe"), jmp("rt_iso_p_unmap_err"), xaRtActEmitIsoParentErrs2Onto)
}

// Map signal and validation failures to #(err msg) vectors, unmapping the 4 MiB IPC buffer when allocated.
func xaRtActEmitIsoParentErrs2Onto(acc any) any {
	return xaAsm(acc, label("rt_iso_p_esec_u"), leaRip(7, "rt_iso_msg_seccomp"), jmp("rt_iso_p_unmap_err"), label("rt_iso_p_excpu_u"), leaRip(7, "rt_iso_msg_xcpu"), jmp("rt_iso_p_unmap_err"), label("rt_iso_p_esegv_u"), leaRip(7, "rt_iso_msg_segv"), jmp("rt_iso_p_unmap_err"), label("rt_iso_p_eterm_u"), leaRip(7, "rt_iso_msg_term"), jmp("rt_iso_p_unmap_err"), label("rt_iso_p_eenc"), leaRip(7, "rt_iso_msg_enc"), label("rt_iso_p_unmap_err"), movMr(5, -184, 7), movRm(7, 5, -112), movRi(6, 4198400), movRi(0, 11), syscall(), movRm(7, 5, -184), jmp("rt_iso_p_reterr"), label("rt_iso_p_earity"), leaRip(7, "rt_iso_msg_arity"), jmp("rt_iso_p_reterr"), label("rt_iso_p_efn"), leaRip(7, "rt_iso_msg_fn"), jmp("rt_iso_p_reterr"), label("rt_iso_p_eforms"), leaRip(7, "rt_iso_msg_forms"), jmp("rt_iso_p_reterr"), label("rt_iso_p_eargs"), leaRip(7, "rt_iso_msg_args"), jmp("rt_iso_p_reterr"), label("rt_iso_p_ecaps"), leaRip(7, "rt_iso_msg_caps"), jmp("rt_iso_p_reterr"), label("rt_iso_p_elim"), leaRip(7, "rt_iso_msg_limits"), jmp("rt_iso_p_reterr"), label("rt_iso_p_eenc0"), leaRip(7, "rt_iso_msg_enc"), jmp("rt_iso_p_reterr"), label("rt_iso_p_einvrep"), leaRip(7, "rt_iso_msg_inv_rep"), jmp("rt_iso_p_reterr"), label("rt_iso_p_emalrep"), leaRip(7, "rt_iso_msg_mal_rep"), label("rt_iso_p_reterr"), call("rt_iso_mk_err"), xaRtEpiOnto)
}

// Emit rt_iso_set_rlimit: query current hard rlimit via prlimit64(302), clamp requested cap, and enforce soft=hard limit.
func xaRtActEmitIsoSetRlimitOnto(acc any) any {
	return xaAsm(acc, label("rt_iso_set_rlimit"), push(5), movRr(5, 4), subRi(4, 32), movMr(5, -24, 7), movMr(5, -32, 6), movRr(6, 7), movRi(7, 0), movRi(2, 0), leaRm(10, 5, -16), movRi(0, 302), syscall(), movRm(8, 5, -32), cmpRi(0, 0), jcc("ne", "rt_iso_rl_set"), movRm(9, 5, -8), cmpRr(9, 8), jcc("ae", "rt_iso_rl_set"), movRr(8, 9), label("rt_iso_rl_set"), movMr(5, -16, 8), movMr(5, -8, 8), movRi(7, 0), movRm(6, 5, -24), leaRm(2, 5, -16), movRi(10, 0), movRi(0, 302), syscall(), cmpRi(0, 0), jcc("l", "rt_sw_fail_125"), movRr(4, 5), pop(5), ret())
}

// Emit rt_sandbox_worker_main lockdown: enforce RLIMIT_CORE/FSIZE/MEMLOCK/NOFILE/CPU/AS, PDEATHSIG, PR_SET_DUMPABLE=0, NO_NEW_PRIVS, and seccomp-BPF.
func xaRtActEmitIsoWorkerLockOnto(acc any) any {
	return xaAsm(xaRtActEmitIsoSetRlimitOnto(acc), label("rt_iso_prctl_chk"), movRi(2, 0), movRi(10, 0), movRi(8, 0), movRi(0, 157), syscall(), cmpRi(0, 0), jcc("l", "rt_sw_fail_124"), ret(), label("rt_sandbox_worker_main"), andRi(4, -16), pushI(0), xaRtProWith(11, 112), movRi(7, 4), movRi(6, 0), call("rt_iso_set_rlimit"), movRi(7, 1), movRi(6, 0), call("rt_iso_set_rlimit"), movRi(7, 6), movRi(6, 0), call("rt_iso_set_rlimit"), movRi(7, 7), movRi(6, 4), call("rt_iso_set_rlimit"), movRi(7, 0), movRi(6, 60), call("rt_iso_set_rlimit"), movRi(7, 9), movRi(6, 536870912), call("rt_iso_set_rlimit"), movRi(7, 1), movRi(6, 9), call("rt_iso_prctl_chk"), movRi(7, 4), movRi(6, 0), call("rt_iso_prctl_chk"), movRi(7, 38), movRi(6, 1), call("rt_iso_prctl_chk"), movRi(0, 35), movMr(5, -128, 0), leaRip(0, "rt_iso_seccomp_bpf"), movMr(5, -120, 0), movRi(7, 1), movRi(6, 0), leaRm(2, 5, -128), movRi(0, 317), syscall(), cmpRi(0, 0), jcc("ne", "rt_sw_fail_123"))
}

// Read, structurally validate, and decode the 5-element length-prefixed sandbox request vector from stdin (fd 0).
func xaRtActEmitIsoWorkerRunOnto(acc any) any {
	return xaAsm(acc, movRi(0, 9), movRi(7, 0), movRi(6, 4198400), movRi(2, 3), movRi(10, 34), movRi(8, -1), movRi(9, 0), syscall(), cmpRi(0, 0), jcc("le", "rt_sw_fail_1"), movMr(5, -104, 0), movRi(7, 0), leaRm(6, 0, 20), movRi(2, 4), call("rt_read_exact"), cmpRi(0, 0), jcc("e", "rt_sw_fail_1"), movRm(8, 5, -104), leaRm(8, 8, 20), movRi(9, 0), movRx32(2, 8, 9), cmpRi(2, 1), jcc("l", "rt_sw_fail_1"), cmpRi(2, 4194304), jcc("a", "rt_sw_fail_1"), movMr(5, -112, 2), movRi(7, 0), movRm(6, 5, -104), addRi(6, 24), call("rt_read_exact"), cmpRi(0, 0), jcc("e", "rt_sw_fail_1"), movMr(5, -136, 13), movRm(7, 5, -104), addRi(7, 24), movRm(6, 5, -112), addRr(6, 7), subRi(4, 32), movRi(1, 65536), movMr(4, 0, 1), movRi(1, 262144), movMr(4, 8, 1), movRi(1, 65536), movMr(4, 16, 1), movRr(13, 4), movRi(2, 0), call("rt_tcp_validate_val"), addRi(4, 32), movRm(13, 5, -136), movRm(8, 5, -104), addRi(8, 24), movRm(9, 5, -112), addRr(8, 9), cmpRr(0, 8), jcc("ne", "rt_sw_fail_1"), movRm(8, 5, -104), movRi(1, 1), shlRi(1, 62), movRm(9, 5, -112), orRr(9, 1), movMr(8, 16, 9), movRr(7, 8), call("rt_msg_decode"), cmpRi(2, 0), jcc("e", "rt_sw_fail_1"), movMr(5, -40, 0), movRr(8, 0), andRi(0, 7), cmpRi(0, 5), jcc("ne", "rt_sw_fail_1"), movRm(0, 8, -5), andRi(0, 248), cmpRi(0, 104), jcc("ne", "rt_sw_fail_1"), movRm(0, 8, 3), cmpRi(0, 5), jcc("ne", "rt_sw_fail_1"))
}

// Catch parse errors during isolated source-string parsing and wrap them as #(err msg) for the pipe reply.
func xaRtActEmitIsoWorkerPcatchOnto(acc any) any {
	return xaAsm(acc, label("rt_sw_parse_catch"), movMr(5, -48, 0), leaRip(7, "rt_sym_err_cstr"), movRi(6, 3), call("rt_intern_buf"), movMr(5, -40, 0), movRi(7, 32), call("rt_alloc"), movRi(2, 8296), movMr(0, 0, 2), movRi(1, 2), movMr(0, 8, 1), movRm(8, 5, -40), movMr(0, 16, 8), movRm(9, 5, -48), movMr(0, 24, 9), movRr(7, 0), call("rt_vec_rem_chk"), jmp("rt_sw_enc_reply"))
}

// Parse a source-string forms input inside sandbox fuel/memory/stack limits via rt_parse_lisp before invoking the JIT sandbox.
func xaRtActEmitIsoWorkerParseOnto(acc any) any {
	return xaAsm(acc, movRm(7, 5, -96), movRr(0, 7), andRi(0, 7), cmpRi(0, 2), jcc("ne", "rt_sw_forms_ready"), movRm(0, 7, 6), cmpRi(0, 1048576), jcc("a", "rt_sw_fail_1"), movRm(8, 5, -64), testRi(8, 7), jcc("ne", "rt_sw_fail_1"), sarRi(8, 3), cmpRi(8, 1), jcc("l", "rt_sw_fail_1"), cmpRi(8, 67108864), jcc("g", "rt_sw_fail_1"), movRm(9, 5, -56), testRi(9, 7), jcc("ne", "rt_sw_fail_1"), sarRi(9, 3), cmpRi(9, 1), jcc("l", "rt_sw_fail_1"), cmpRi(9, 1000000000), jcc("g", "rt_sw_fail_1"), movGsr(344, 5), movGsr(352, 4), leaRip(0, "rt_sw_parse_catch"), movGsr(360, 0), movGsr(376, 3), movGsr(384, 14), movGsr(392, 15), movRi(0, 0), movGsr(424, 0), movGsr(496, 0), movGsr(65528, 0), movGsr(416, 12), movGsr(328, 9), movGsr(336, 8), movGsr(368, 13), movGsr(408, 12), movRr(1, 13), subRr(1, 12), cmpRr(1, 8), jcc("be", "rt_sw_pcap_ok"), movRr(13, 12), addRr(13, 8), label("rt_sw_pcap_ok"), xaRtEmitClampFloorOnto("rt_swpf"), movRi(0, 2), movGsr(320, 0), movRm(7, 5, -96), call("rt_parse_lisp"), movMr(5, -96, 0), movRi(0, 0), movGsr(320, 0), movGsr(496, 0), movRrip(0, "rt_main_stk_limit"), movGsr(504, 0), movGsr(65504, 0), movRi(0, 0), movGsr(424, 0), movRgs(13, 368), jmp("rt_sw_forms_ready"), xaRtActEmitIsoWorkerPcatchOnto, label("rt_sw_forms_ready"))
}

// Invoke rt_b_xa_jit_sandbox with caps=none, wire-encode the reply (capping at 4 MiB), write to stdout (fd 1), and exit_group.
func xaRtActEmitIsoWorkerFinOnto(acc any) any {
	return xaAsm(acc, leaRip(7, "rt_iso_cstr_none"), movRi(6, 4), call("rt_str_from_buf"), movMr(5, -72, 0), movRm(8, 5, -40), movRm(0, 8, 11), movMr(5, -96, 0), movRm(0, 8, 19), movMr(5, -88, 0), movRm(0, 8, 27), movMr(5, -80, 0), movRm(0, 8, 35), movMr(5, -64, 0), movRm(0, 8, 43), movMr(5, -56, 0), movRi(0, 7), movMr(5, -40, 0), xaRtActEmitIsoWorkerParseOnto, movRi(7, 6), leaRm(6, 5, -96), call("rt_b_xa_jit_sandbox"), label("rt_sw_enc_reply"), movMr(5, -40, 0), movRm(2, 5, -64), sarRi(2, 3), cmpRi(2, 4096), jcc("ge", "rt_sw_rc_lo"), movRi(2, 4096), label("rt_sw_rc_lo"), cmpRi(2, 4194304), jcc("be", "rt_sw_rc_ok"), movRi(2, 4194304), label("rt_sw_rc_ok"), movMr(5, -112, 2), movRr(7, 0), movRm(6, 5, -104), call("rt_iso_encode_into"), cmpRi(2, 0), jcc("e", "rt_sw_rep_big"), cmpRi(0, 0), jcc("le", "rt_sw_rep_big"), movRm(8, 5, -112), cmpRr(0, 8), jcc("be", "rt_sw_send"), label("rt_sw_rep_big"), leaRip(7, "rt_iso_msg_rep_big"), call("rt_iso_mk_err"), movMr(5, -40, 0), movRr(7, 0), movRm(6, 5, -104), movRi(2, 4096), call("rt_iso_encode_into"), cmpRi(2, 0), jcc("e", "rt_sw_fail_1"), label("rt_sw_send"), movMr(5, -112, 0), movRm(8, 5, -104), leaRm(8, 8, 20), movRi(9, 0), movXr32(8, 9, 0), movRi(7, 1), movRr(6, 8), movRm(2, 5, -112), addRi(2, 4), call("rt_write_all"), movRi(7, 0), movRi(0, 231), syscall(), label("rt_sw_fail_125"), movRi(7, 125), jmp("rt_sw_do_exit"), label("rt_sw_fail_124"), movRi(7, 124), jmp("rt_sw_do_exit"), label("rt_sw_fail_123"), movRi(7, 123), jmp("rt_sw_do_exit"), label("rt_sw_fail_1"), movRi(7, 1), label("rt_sw_do_exit"), movRi(0, 231), syscall())
}

// Assemble the OS-process + seccomp-BPF isolated sandbox parent and worker routines.
func xaRtActEmitIsoSandboxOnto(acc any) any {
	__th_1 := acc
	__th_2 := xaRtActEmitIsoHelpersOnto(__th_1)
	__th_3 := xaRtActEmitIsoTimeWaitOnto(__th_2)
	__th_4 := xaRtActEmitIsoWriteTimedOnto(__th_3)
	__th_5 := xaRtActEmitIsoReadTimedOnto(__th_4)
	__th_6 := xaRtActEmitIsoParentValOnto(__th_5)
	__th_7 := xaRtActEmitIsoParentLimEncOnto(__th_6)
	__th_8 := xaRtActEmitIsoParentSpawnOnto(__th_7)
	__th_9 := xaRtActEmitIsoParentIoOnto(__th_8)
	__th_10 := xaRtActEmitIsoParentDecOnto(__th_9)
	__th_11 := xaRtActEmitIsoParentReapOnto(__th_10)
	__th_12 := xaRtActEmitIsoParentErrsOnto(__th_11)
	__th_13 := xaRtActEmitIsoWorkerLockOnto(__th_12)
	__th_14 := xaRtActEmitIsoWorkerRunOnto(__th_13)
	return xaRtActEmitIsoWorkerFinOnto(__th_14)
}

// Top-level emitter assembling the entire multicore actors, binary codec, TCP transport, thread-pool, futures, and isolated sandbox runtime.
func xaRtEmitActorsAllOnto(acc any) any {
	__th_1 := acc
	__th_2 := xaRtActEmitLocksPidsOnto(__th_1)
	__th_3 := xaRtActEmitSecRtOnto(__th_2)
	__th_4 := xaRtActEmitMsgSlabOnto(__th_3)
	__th_5 := xaRtActEmitMsgEncHelpersOnto(__th_4)
	__th_6 := xaRtActEmitMsgEncodeOnto(__th_5)
	__th_7 := xaRtActEmitMsgEncAggOnto(__th_6)
	__th_8 := xaRtActEmitMsgLocalExtOnto(__th_7)
	__th_9 := xaRtActEmitMsgDecodeOnto(__th_8)
	__th_10 := xaRtActEmitMsgDecAggOnto(__th_9)
	__th_11 := xaRtActEmitMdecLocalExtOnto(__th_10)
	__th_12 := xaRtActEmitMailboxOnto(__th_11)
	__th_13 := xaRtActEmitSpawnFreezeOnto(__th_12)
	__th_14 := xaRtActEmitCopyCaptureOnto(__th_13)
	__th_15 := xaRtActEmitXferOnto(__th_14)
	__th_16 := xaRtActEmitSpawnOnto(__th_15)
	__th_17 := xaRtActEmitChildExitOnto(__th_16)
	__th_18 := xaRtActEmitSendRecvOnto(__th_17)
	__th_19 := xaRtActEmitRecvTimeoutMonOnto(__th_18)
	__th_20 := xaRtActEmitRecvMonitorPartOnto(__th_19)
	__th_21 := xaRtActEmitTcpHelpersOnto(__th_20)
	__th_22 := xaRtActEmitNetEnvOnto(__th_21)
	__th_23 := xaRtActEmitNetCookieOnto(__th_22)
	__th_24 := xaRtActEmitNetCryptoOnto(__th_23)
	__th_25 := xaRtActEmitNodeListenOnto(__th_24)
	__th_26 := xaRtActEmitTcpWorkersOnto(__th_25)
	__th_27 := xaRtActEmitNodeConnectOnto(__th_26)
	__th_28 := xaRtActEmitPoolPmapOnto(__th_27)
	return xaRtActEmitIsoSandboxOnto(__th_28)
}

