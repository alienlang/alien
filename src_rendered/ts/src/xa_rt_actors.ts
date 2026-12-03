// [Alien pure view (ts) | 261 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.

/** Execute an mmap syscall and abort via rt_io_err if it returns <= 0. */
export function xaRtActEmitMmapChkOnto(acc: unknown): unknown {
  return xaAsm(acc, syscall(), cmpRi(0n, 0n), jcc("le", "rt_io_err"));
}

/** Enforce the 64 MiB message payload cap for rt_msg_alloc and define the non-fatal rt_msg_alloc_try entry. */
export function xaRtActEmitMslabCapOnto(acc: unknown): unknown {
  return xaAsm(acc, cmpRi(7n, 67108864n), jcc("a", "rt_act_err_oob"), call("rt_msg_alloc_try"), cmpRi(0n, 0n), jcc("e", "rt_io_err"), ret(), label("rt_msg_alloc_try"), cmpRi(7n, 67108864n), jcc("a", "rt_mslab_oom"), addRi(7n, 4119n));
}

/** Execute a message-slab mmap syscall and jump to rt_mslab_oom on failure instead of aborting. */
export function xaRtActEmitMslabMmapTryOnto(acc: unknown): unknown {
  return xaAsm(acc, syscall(), cmpRi(0n, 0n), jcc("le", "rt_mslab_oom"));
}

/** Emit the normal return and rt_mslab_oom (returns 0) tail for rt_msg_alloc_try. */
export function xaRtActEmitMslabRetOomOnto(acc: unknown): unknown {
  return xaAsm(acc, ret(), label("rt_mslab_oom"), movRi(0n, 0n), ret());
}

/** Define a concurrency builtin entry label that rejects actor/network spawning inside a sandbox (TLS[320]==2). */
export function xaRtActEmitSbNospawnOnto(lbl: unknown, acc: unknown): unknown {
  return xaAsm(acc, label(lbl), movRgs(0n, 320n), cmpRi(0n, 2n), jcc("e", "rt_act_err_clone"));
}

/** Reserve stack space and call arch_prctl(ARCH_SET_GS) so a helper TCP thread owns its private TLS block. */
export function xaRtActEmitSetPrivGsOnto(subsz: unknown, acc: unknown): unknown {
  return xaAsm(acc, subRi(4n, subsz), movRr(6n, 15n), movRi(7n, 4097n), movRi(0n, 158n), syscall());
}

/** Allocate a TCP receive message buffer via rt_msg_alloc_try, rolling back pending-byte reservations on OOM. */
export function xaRtActEmitTclMsgAllocOnto(acc: unknown): unknown {
  return xaAsm(acc, call("rt_msg_alloc_try"), cmpRi(0n, 0n), jcc("e", "rt_tcl_afail"));
}

/** Pre-allocate a monitor list node outside the target actor's spinlock to prevent lock-order/alloc deadlocks. */
export function xaRtActEmitMonPreallocLockOnto(acc: unknown): unknown {
  return xaAsm(acc, call("rt_mon_alloc"), movMr(5n, -80n, 0n), movRm(8n, 5n, -64n), leaRm(7n, 8n, 48n));
}

/** Unlock a dead target actor's spinlock and return the unused pre-allocated monitor node to the freelist. */
export function xaRtActEmitMonUnlkFreeOnto(acc: unknown): unknown {
  return xaAsm(acc, call("rt_act_spin_unlock"), movRm(7n, 5n, -80n), call("rt_mon_free"));
}

/** Allocate a new peer-table entry outside rt_peer_lock, then re-lock and re-probe the hash chain against races. */
export function xaRtActEmitNcoNewAllocOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_nco_new"), leaRip(7n, "rt_peer_lock"), call("rt_act_spin_unlock"), movRi(7n, 32n), call("rt_perm_alloc"), movMr(5n, -112n, 0n), leaRip(7n, "rt_peer_lock"), call("rt_act_spin_lock"), movRm(10n, 5n, -48n), movRr(1n, 10n), andRi(1n, 255n), leaRip(8n, "xa_bss_base"), addRi(8n, 44032n), movRx64(0n, 8n, 1n), label("rt_nco_refind"), cmpRi(0n, 0n), jcc("e", "rt_nco_link"), movRm(2n, 0n, 0n), cmpRr(2n, 10n), jcc("e", "rt_nco_upd"), movRm(0n, 0n, 24n), jmp("rt_nco_refind"), label("rt_nco_link"), movRm(0n, 5n, -112n));
}

/** Install a 4 KiB PROT_NONE guard page at the bottom of a pool worker's 2 MiB stack and store its stack-limit word. */
export function xaRtActEmitPeiSaveStkOnto(acc: unknown): unknown {
  return xaAsm(acc, movMr(5n, -56n, 0n), movRr(7n, 0n), movRi(6n, 4096n), movRi(2n, 0n), movRi(0n, 10n), syscall(), cmpRi(0n, 0n), jcc("l", "rt_pei_err_unmap"), movRm(6n, 5n, -56n), movRr(8n, 6n), addRi(8n, 131072n), movRr(9n, 6n), addRi(9n, 2097136n), movMr(9n, 0n, 8n));
}

/** Install a 4 KiB PROT_NONE guard page at the bottom of a spawned actor's 2 MiB stack, unmapping on mprotect failure. */
export function xaRtActEmitSpwMprotOnto(acc: unknown): unknown {
  return xaAsm(acc, movMr(5n, -88n, 0n), movRr(7n, 0n), movRi(6n, 4096n), movRi(2n, 0n), movRi(0n, 10n), syscall(), cmpRi(0n, 0n), jcc("ge", "rt_spw_mp_ok"), movRm(7n, 5n, -88n), movRi(6n, 2097152n), movRi(0n, 11n), syscall(), jmp("rt_spw_map_fail"), label("rt_spw_mp_ok"), movRm(0n, 5n, -88n));
}

/** Store the spawned actor's stack guard floor (stack_base + 128 KiB) into TLS[65504] and active stack limit TLS[504]. */
export function xaRtActEmitChildFloorOnto(acc: unknown): unknown {
  return xaAsm(acc, movRm(8n, 14n, 64n), addRi(8n, 131072n), movGsr(65504n, 8n), movGsr(504n, 8n));
}

/** Load a pool worker's stack guard floor passed on its initial stack into TLS[65504] and TLS[504]. */
export function xaRtActEmitPwFloorOnto(acc: unknown): unknown {
  const buf = xaAsm(acc, movRm(8n, 5n, 16n));
  return xaAsm(buf, movGsr(65504n, 8n), movGsr(504n, 8n));
}

/** Emit the fast-path return and error-cleanup labels (unmap stack, unlock pool) for rt_pool_ensure_init. */
export function xaRtActEmitPeiErrsOnto(acc: unknown): unknown {
  return xaAsm(acc, ret(), label("rt_pei_err_unmap"), movRm(7n, 5n, -56n), movRi(6n, 2097152n), movRi(0n, 11n), syscall(), label("rt_pei_err_unlk"), movRm(8n, 5n, -40n), leaRm(7n, 8n, 0n), call("rt_act_spin_unlock"), jmp("rt_act_err_clone"));
}

/** Cap encoded message growth at 64 MiB before adding the 24-byte message-node header size. */
export function xaRtActEmitMresPrecapOnto(acc: unknown): unknown {
  return xaAsm(acc, cmpRi(0n, 67108864n), jcc("a", "rt_act_err_oob"), addRi(0n, 24n));
}

/** Double a message buffer's capacity during rt_menc_reserve while enforcing the 64 MiB hard ceiling. */
export function xaRtActEmitMresGrowCapOnto(acc: unknown): unknown {
  return xaAsm(acc, shlRi(8n, 1n), cmpRi(8n, 67108864n), jcc("a", "rt_act_err_oob"));
}

/** Validate the 64 MiB limit and add header+page rounding bytes before mmap'ing a zero-copy shared binary. */
export function xaRtActEmitSbinCapOnto(acc: unknown): unknown {
  return xaAsm(acc, cmpRi(6n, 67108864n), jcc("a", "rt_act_err_oob"), addRi(6n, 4128n));
}

/** Unpack the remote-wire flag (bit 62) and 32-bit payload length from a message header into TLS[464]/r9 and reset nesting depth. */
export function xaRtActEmitMdecHdrOnto(acc: unknown): unknown {
  return xaAsm(acc, movRm(9n, 7n, 16n), movRr(1n, 9n), shrRi(1n, 62n), andRi(1n, 1n), movGsr(464n, 1n), movRi(1n, 4294967295n), andRr(9n, 1n), movRi(1n, 0n), movGsr(456n, 1n), movRgs(1n, 464n));
}

/** Forbid local zero-copy shared-binary pointer tags (wire opcode 10) inside untrusted remote TCP messages. */
export function xaRtActEmitMdvChk10RemOnto(acc: unknown): unknown {
  return xaAsm(acc, jcc("ne", "rt_mdv_chk3"), movRgs(1n, 464n), cmpRi(1n, 0n), jcc("ne", "rt_act_err_msg"));
}

/** Validate that a decoded BigInt wire sign word is strictly +1 or -1. */
export function xaRtActEmitMdbSignChkOnto(acc: unknown): unknown {
  return xaAsm(acc, movRm(0n, 8n, 0n), cmpRi(0n, 1n), jcc("e", "rt_mdb_sgn_ok"), cmpRi(0n, -1n), jcc("ne", "rt_act_err_msg"), label("rt_mdb_sgn_ok"));
}

/** Validate that a decoded BigInt wire limb count is in 1..65536 before computing byte size. */
export function xaRtActEmitMdbNlimbsChkOnto(acc: unknown): unknown {
  return xaAsm(acc, movRx32(2n, 8n, 1n), cmpRi(2n, 0n), jcc("e", "rt_act_err_msg"), cmpRi(2n, 65536n), jcc("a", "rt_act_err_msg"));
}

/** Verify the decoded BigInt's most-significant limb is non-zero (canonical representation) and stays in bounds. */
export function xaRtActEmitMdbToplimbChkOnto(acc: unknown): unknown {
  return xaAsm(acc, jcc("a", "rt_act_err_msg"), movRm(8n, 5n, -72n), movRm(1n, 5n, -48n), subRi(1n, 1n), movRx32(0n, 8n, 1n), cmpRi(0n, 0n), jcc("e", "rt_act_err_msg"));
}

/** Tag a freshly decoded BigInt (tag 6) and normalize it through rt_big_norm so small values demote to fixnums. */
export function xaRtActEmitMdbNormOnto(acc: unknown): unknown {
  return xaAsm(acc, addRi(0n, 6n), movRr(7n, 0n), call("rt_big_norm"));
}

/** Increment and cap message-decoder recursion depth at 256 in TLS[456] before entering a GC-scannable frame. */
export function xaRtActEmitMdecProIncOnto(nsave: unknown, extra: unknown, acc: unknown): unknown {
  return xaAsm(acc, movRgs(11n, 456n), addRi(11n, 1n), cmpRi(11n, 256n), jcc("a", "rt_act_err_msg"), movGsr(456n, 11n), xaRtProWith(nsave, extra));
}

/** Decrement message-decoder recursion depth in TLS[456] on exit and emit the standard GC frame epilogue. */
export function xaRtActEmitMdecEpiDecOnto(lbl: unknown, acc: unknown): unknown {
  return xaAsm(acc, movRgs(11n, 456n), cmpRi(11n, 0n), jcc("le", lbl), subRi(11n, 1n), movGsr(456n, 11n), label(lbl), xaRtEpiOnto);
}

/** Verify a decoded vector's element count cannot exceed remaining payload bytes (at least 1 byte per element). */
export function xaRtActEmitMdvecCntChkOnto(acc: unknown): unknown {
  return xaAsm(acc, movRx32(2n, 8n, 1n), movRr(1n, 9n), subRr(1n, 10n), cmpRr(2n, 1n), jcc("a", "rt_act_err_msg"));
}

/** Verify a decoded map's pair count cannot exceed half the remaining payload bytes (at least 2 bytes per entry). */
export function xaRtActEmitMdmapCntChkOnto(acc: unknown): unknown {
  return xaAsm(acc, movRx32(2n, 8n, 1n), movRr(1n, 9n), subRr(1n, 10n), shrRi(1n, 1n), cmpRr(2n, 1n), jcc("a", "rt_act_err_msg"));
}

/** Unlink an exiting actor from the global PID hash table before acquiring its mailbox spinlock. */
export function xaRtActEmitAecUnlinkOnto(acc: unknown): unknown {
  return xaAsm(acc, movRr(7n, 8n), call("rt_actor_unlink"), movRm(8n, 5n, -56n), leaRm(7n, 8n, 48n));
}

/** Return a consumed monitor node to the pool and look up the watching actor's PID during exit notification. */
export function xaRtActEmitAecMonFreeLookupOnto(acc: unknown): unknown {
  return xaAsm(acc, push(7n), movRr(7n, 8n), call("rt_mon_free"), pop(7n), call("rt_actor_lookup"));
}

/** Deliver a (down pid reason) message atomically if the watcher is still alive, freeing the message if already dead. */
export function xaRtActEmitAecPushSafeOnto(acc: unknown): unknown {
  return xaAsm(acc, push(6n), call("rt_actor_send_if_alive"), pop(7n), cmpRi(0n, 0n), jcc("ne", "rt_aec_ps_ok"), call("rt_msg_free"), label("rt_aec_ps_ok"));
}

/** Atomically swap out an exiting actor's MPSC LIFO head under its spinlock so no concurrent sender can leak messages. */
export function xaRtActEmitAecDrainLockOnto(acc: unknown): unknown {
  return xaAsm(acc, leaRm(7n, 8n, 48n), call("rt_act_spin_lock"), movRm(8n, 5n, -56n), movRi(1n, 0n), lockXchgMr(8n, 16n, 1n), push(1n), leaRm(7n, 8n, 48n), call("rt_act_spin_unlock"), pop(1n));
}

/** Enqueue a message via rt_actor_send_if_alive and jump to the drop-and-free label if the recipient died. */
export function xaRtActEmitSendSafeOnto(droplbl: unknown, acc: unknown): unknown {
  return xaAsm(acc, call("rt_actor_send_if_alive"), cmpRi(0n, 0n), jcc("e", droplbl));
}

/** Prepare Linux accept4(SOCK_CLOEXEC) flags and syscall number 288 for the TCP listener loop. */
export function xaRtActEmitAccept4Onto(acc: unknown): unknown {
  const buf = xaAsm(acc, movRi(10n, 524288n));
  return xaAsm(buf, movRi(0n, 288n));
}

/** Register an accepted TCP fd in the 32-slot pre-auth handshake table (evicting idle handshakes if full). */
export function xaRtActEmitTalCapOnto(acc: unknown): unknown {
  return xaAsm(acc, movRr(3n, 0n), movRr(7n, 0n), call("rt_hs_reg"), cmpRi(0n, 0n), jcc("e", "rt_tal_nsl"));
}

/**
 * accept4 failure (rax < 0, not EINTR): only a dead listener (EBADF -9, EINVAL -22, ENOTSOCK -88) ends the accept thread.
 * Every other errno (EMFILE/ENFILE/ENOBUFS/ENOMEM/ECONNABORTED/EPROTO/EPERM/EAGAIN/...) is transient: nanosleep 50 ms
 * (timespec built on the thread stack, rsp restored) and retry, so fd exhaustion can never permanently kill the listener.
 */
export function xaRtActEmitTalErrOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_tal_err"), cmpRi(0n, -9n), jcc("e", "rt_tal_exit"), cmpRi(0n, -22n), jcc("e", "rt_tal_exit"), cmpRi(0n, -88n), jcc("e", "rt_tal_exit"), subRi(4n, 16n), movRi(0n, 0n), movMr(4n, 0n, 0n), movRi(0n, 50000000n), movMr(4n, 8n, 0n), movRr(7n, 4n), movRi(6n, 0n), movRi(0n, 35n), syscall(), addRi(4n, 16n), jmp("rt_tal_loop"));
}

/** Release a pre-auth handshake slot before closing a socket whose worker-thread setup failed. */
export function xaRtActEmitTalClfdDecOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_tal_clfd"), movRr(7n, 3n), call("rt_hs_rel"), label("rt_tal_nsl"));
}

/**
 * Remote-mailbox backpressure, accounted per connection with a process-wide safety limit.
 * Each TCP-delivered message node is charged its node size (4 KiB for small messages) from the moment a connection reader
 * accepts the frame until rt_msg_free releases it (received, dropped, or its actor exited). A reader first reserves the size
 * in its CONNECTION's counter (rt_conn_pend[idx]); if that connection would hold more than xa-rt-act-remote-conn-max of
 * undelivered bytes it undoes the reservation and waits, so one actor that never calls recv stalls only the connections
 * feeding it, never the other peers. The reservation is then added to the process-wide counter rt_remote_pend, capped at
 * xa-rt-act-remote-pend-max, except that a connection holding at most xa-rt-act-remote-conn-reserve (256 KiB) after the
 * frame is admitted while the process-wide total stays within pend-max + xa-rt-act-remote-exempt-pool (32 MiB, shared), so
 * flooders that fill the outer cap cannot starve a quiet peer (head-of-line blocking) yet the total is a hard bound.
 * A connection with nothing outstanding always gets its next frame under the per-connection cap, so a single frame larger
 * than that cap (frames are <= 16 MiB, i.e. up to 16 MiB + 4 KiB of node) is accepted whole when the connection is empty.
 * Worst-case queued remote memory, live AND orphaned (bytes of closed connections still queued stay charged globally) =
 * pend-max + exempt pool = 256 MiB + 32 MiB = 288 MiB, hard; readers beyond it wait and are dropped after 30 s. Each
 * connection stays within max(conn-max, one frame) (16 MiB + 4 KiB).
 * While blocked the reader polls its socket with an exponential back-off (1 ms doubling to 50 ms; POLLERR/POLLHUP/POLLNVAL,
 * or a peer FIN with fewer unread bytes than the frame still needs, close the connection) and gives up after
 * xa-rt-act-remote-block-ms (30 s) without making progress: the connection is closed, so a peer whose target actors do not
 * consume for that long is disconnected and its reader thread, handshake budget and counter slot are released
 * (a reader blocked behind unread data could otherwise never notice a dead peer).
 * The message node header (+16) carries (1<<62 remote marker) | (1<<61 accounted) | (slot token << 32) | payload length,
 * token = generation << 8 | slot index, so the release path credits the right counter even after the connection thread
 * exited: counters live in a static table rt_conn_pend (word = pending bytes in bits 0..39 | generation in bits 48..60 |
 * in-use flag bit 62). A connection claims any slot whose flag is clear after its handshake (bumping the generation and
 * zeroing the count) and clears the flag when its thread exits, so a slot is reusable as soon as its connection is gone
 * even if undelivered messages remain: those carry the old generation, so their release is ignored by the slot (they stay
 * charged to the global counter until freed, which keeps total memory bounded). Slot 0 (gen 0) is only a fallback.
 */
export function xaRtActRemotePendMax(): unknown {
  return 268435456n;
}

/** Per-connection undelivered remote-mailbox byte cap (16 MiB) preventing one stalled actor from blocking other peers. */
export function xaRtActRemoteConnMax(): unknown {
  return 16777216n;
}

/** Per-connection reserve threshold (256 KiB) allowed into the shared exempt pool so flooders cannot starve quiet peers. */
export function xaRtActRemoteConnReserve(): unknown {
  return 262144n;
}

/** Maximum milliseconds (30 s) a TCP connection reader waits on backpressure before disconnecting a stalled peer. */
export function xaRtActRemoteBlockMs(): unknown {
  return 30000n;
}

/** Shared global headroom (32 MiB) above remote-pend-max reserved for low-usage connections. */
export function xaRtActRemoteExemptPool(): unknown {
  return 33554432n;
}

/** Enforce the 16 MiB TCP frame limit, reserve per-connection and global backpressure quotas, and poll/backoff on stall. */
export function xaRtActEmitTclLenCapOnto(acc: unknown): unknown {
  const mx = xaRtActRemotePendMax();
  const xmx = (xaRtActRemotePendMax() + xaRtActRemoteExemptPool());
  const cmx = xaRtActRemoteConnMax();
  const rsv = xaRtActRemoteConnReserve();
  const blk = xaRtActRemoteBlockMs();
  return xaAsm(acc, movRx32(3n, 4n, 1n), cmpRi(3n, 16777216n), jcc("a", "rt_tcl_exit"), label("rt_tcl_resv"), movRr(9n, 3n), addRi(9n, 4119n), andRi(9n, -4096n), movRm(10n, 4n, 32n), andRi(10n, 255n), shlRi(10n, 3n), leaRip(8n, "rt_conn_pend"), addRr(8n, 10n), movRr(1n, 9n), lockXaddMr(8n, 0n, 1n), movRi(10n, 1099511627775n), andRr(1n, 10n), movRr(11n, 1n), addRr(1n, 9n), cmpRi(1n, cmx), jcc("le", "rt_tcl_resv_c"), cmpRi(11n, 0n), jcc("e", "rt_tcl_resv_c"), movRi(1n, 0n), subRr(1n, 9n), lockXaddMr(8n, 0n, 1n), jmp("rt_tcl_wait"), label("rt_tcl_resv_c"), movRr(2n, 1n), leaRip(10n, "rt_remote_pend"), movRr(1n, 9n), lockXaddMr(10n, 0n, 1n), addRr(1n, 9n), cmpRi(1n, mx), jcc("le", "rt_tcl_resv_ok"), cmpRi(2n, rsv), jcc("g", "rt_tcl_resv_no"), cmpRi(1n, xmx), jcc("le", "rt_tcl_resv_ok"), label("rt_tcl_resv_no"), movRi(1n, 0n), subRr(1n, 9n), lockXaddMr(10n, 0n, 1n), movRi(1n, 0n), subRr(1n, 9n), lockXaddMr(8n, 0n, 1n), label("rt_tcl_wait"), movRm(1n, 4n, 40n), cmpRi(1n, blk), jcc("ae", "rt_tcl_exit"), movRm(2n, 4n, 48n), addRr(1n, 2n), movMr(4n, 40n, 1n), movRr(1n, 2n), addRr(1n, 1n), cmpRi(1n, 50n), jcc("be", "rt_tcl_wclamp"), movRi(1n, 50n), label("rt_tcl_wclamp"), movMr(4n, 48n, 1n), subRi(4n, 16n), movRi(1n, 8192n), shlRi(1n, 32n), orRr(1n, 14n), movMr(4n, 0n, 1n), movRr(7n, 4n), movRi(6n, 1n), movRi(0n, 7n), syscall(), movRm(1n, 4n, 0n), shrRi(1n, 48n), addRi(4n, 16n), cmpRi(0n, 0n), jcc("e", "rt_tcl_resv"), jcc("g", "rt_tcl_wrdy"), cmpRi(0n, -4n), jcc("e", "rt_tcl_resv"), jmp("rt_tcl_exit"), label("rt_tcl_wrdy"), testRi(1n, 56n), jcc("ne", "rt_tcl_exit"), testRi(1n, 8192n), jcc("e", "rt_tcl_resv"), subRi(4n, 16n), movRi(0n, 0n), movMr(4n, 0n, 0n), movRr(7n, 14n), movRi(6n, 21531n), movRr(2n, 4n), movRi(0n, 16n), syscall(), movRi(8n, 0n), movRx32(1n, 4n, 8n), addRi(4n, 16n), cmpRr(1n, 3n), jcc("l", "rt_tcl_exit"), movRm(2n, 4n, 48n), movRr(7n, 4n), movRi(6n, 0n), movRi(0n, 7n), syscall(), jmp("rt_tcl_resv"), label("rt_tcl_resv_ok"), movRi(1n, 0n), movMr(4n, 40n, 1n), movRi(1n, 1n), movMr(4n, 48n, 1n));
}

/** Stamp a received TCP message header (+16) with remote (bit 62), accounted (bit 61), slot token, and payload length. */
export function xaRtActEmitTclMarkRemOnto(acc: unknown): unknown {
  return xaAsm(acc, movRi(1n, 1n), shlRi(1n, 62n), orRr(1n, 3n), movRm(2n, 4n, 32n), shlRi(2n, 32n), orRr(1n, 2n), movRi(2n, 1n), shlRi(2n, 61n), orRr(1n, 2n), movMr(0n, 16n, 1n));
}

/** Roll back pending-byte reservations on alloc failure, clear the connection slot's in-use bit, and decrement rt_tcp_conn_cnt. */
export function xaRtActEmitTclExitDecOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_tcl_afail"), movRr(9n, 3n), addRi(9n, 4119n), andRi(9n, -4096n), movRi(1n, 0n), subRr(1n, 9n), leaRip(8n, "rt_remote_pend"), lockXaddMr(8n, 0n, 1n), movRi(1n, 0n), subRr(1n, 9n), movRm(10n, 4n, 32n), andRi(10n, 255n), shlRi(10n, 3n), leaRip(8n, "rt_conn_pend"), addRr(8n, 10n), lockXaddMr(8n, 0n, 1n), label("rt_tcl_exit"), movRm(10n, 4n, 32n), andRi(10n, 255n), cmpRi(10n, 0n), jcc("e", "rt_tcl_nocl"), shlRi(10n, 3n), leaRip(8n, "rt_conn_pend"), addRr(8n, 10n), movRi(1n, 0n), movRi(9n, 1n), shlRi(9n, 62n), subRr(1n, 9n), lockXaddMr(8n, 0n, 1n), label("rt_tcl_nocl"), leaRip(8n, "rt_tcp_conn_cnt"), movRi(1n, -1n), lockXaddMr(8n, 0n, 1n), label("rt_tcl_nodec"));
}

/**
 * Registry entries are stable once published. Drop the registry lock before
 * taking the connection lock, which can be held while writing a frame.
 */
export function xaRtActEmitNcoUpdLockOnto(acc: unknown): unknown {
  return xaAsm(acc, push(0n), leaRip(7n, "rt_peer_lock"), call("rt_act_spin_unlock"), leaRm(7n, 0n, 16n), call("rt_act_spin_lock"), movRm(0n, 4n, 0n), movRm(11n, 0n, 8n));
}

/** Release an existing peer entry's stream spinlock after hot-swapping its TCP socket fd. */
export function xaRtActEmitNcoUpdUnlkOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_nco_upd_unlk"), pop(0n), leaRm(7n, 0n, 16n), call("rt_act_spin_unlock"), jmp("rt_nco_ok"));
}

/** Enforce the 1,048,576-element parallel-job cap before computing 16-byte input/output array sizing. */
export function xaRtActEmitPmapJcapOnto(acc: unknown): unknown {
  return xaAsm(acc, cmpRi(6n, 1048576n), jcc("a", "rt_act_err_oob"), shlRi(6n, 4n));
}

/** Load the base address of the global thread-pool state structure at xa_bss_base + 46592. */
export function xaRtActEmitLoadPoolOnto(reg: unknown, acc: unknown): unknown {
  return xaAsm(acc, leaRip(reg, "xa_bss_base"), addRi(reg, 46592n));
}

/** Invoke Linux futex(2) (syscall 202) with the given private wait/wake op and null/unused tail arguments. */
export function xaRtActEmitFutexOnto(op_val: unknown, acc: unknown): unknown {
  return xaAsm(acc, movRi(6n, op_val), movRi(10n, 0n), movRi(8n, 0n), movRi(9n, 0n), movRi(0n, 202n), syscall());
}

/** Return the 43 TLS offsets saved and restored when a caller thread temporarily steals work on a scratch heap. */
export function xaRtActStealGsList(): unknown {
  return [16n, 24n, 32n, 40n, 48n, 56n, 64n, 72n, 80n, 88n, 96n, 120n, 128n, 136n, 144n, 152n, 160n, 168n, 176n, 184n, 192n, 200n, 208n, 224n, 232n, 240n, 248n, 256n, 272n, 320n, 344n, 352n, 360n, 376n, 384n, 392n, 432n, 504n, 65480n, 65488n, 65496n, 312n, 65472n];
}

/** Set or clear held-lock tracking bits in TLS[432] so actor unwinds can release any held runtime spinlocks. */
export function xaRtActEmitGs432MaskOnto(is_or: unknown, imm: unknown, acc: unknown): unknown {
  const buf = xaAsm(acc, movRgs(0n, 432n));
  const buf_2 = ((is_or === 0n) ? xaAsm(buf, andRi(0n, imm)) : xaAsm(buf, orRi(0n, imm)));
  return xaAsm(buf_2, movGsr(432n, 0n));
}

/** Non-blockingly try-acquire a thread-pool level lock via lock-xchg, recording ownership in TLS[432]. */
export function xaRtActEmitPoolTrylockOnto(off: unknown, tmp: unknown, bit: unknown, busy_lbl: unknown, acc: unknown): unknown {
  return xaAsm(acc, movRi(tmp, 1n), lockXchgMr(8n, off, tmp), cmpRi(tmp, 0n), jcc("ne", busy_lbl), xaRtActEmitGs432MaskOnto(1n, bit));
}

/** Release a thread-pool level lock off r8 and clear its ownership bit in TLS[432]. */
export function xaRtActEmitPoolUnlockR8Onto(off: unknown, mask: unknown, acc: unknown): unknown {
  return xaAsm(acc, movRi(0n, 0n), movMr(8n, off, 0n), xaRtActEmitGs432MaskOnto(0n, mask));
}

/** Save or restore up to 64 active arena stack frames (TLS+63424) across a thread-pool work-steal heap swap. */
export function xaRtActEmitArenaXferOnto(is_save: unknown, pfx: unknown, acc: unknown): unknown {
  const lok = (pfx + "_aok");
  const ldone = (pfx + "_adone");
  const buf = xaAsm(acc, movRgs(1n, 65496n));
  const buf_2 = xaAsm(buf, cmpRi(1n, 0n));
  const buf_3 = xaAsm(buf_2, jcc("le", ldone));
  const buf_4 = xaAsm(buf_3, cmpRi(1n, 64n));
  const buf_5 = xaAsm(buf_4, jcc("be", lok));
  const buf_6 = xaAsm(buf_5, movRi(1n, 64n));
  const buf_7 = xaAsm(buf_6, label(lok));
  const buf_8 = xaAsm(buf_7, shlRi(1n, 2n));
  const buf_9 = ((is_save === 0n) ? xaAsm(buf_8, movRm(6n, 6n, 72n), movRgs(0n, 0n), leaRm(7n, 0n, 63424n)) : xaAsm(buf_8, push(7n), push(6n), movRm(7n, 6n, 72n), movRgs(0n, 0n), leaRm(6n, 0n, 63424n)));
  const buf_10 = xaAsm(buf_9, repMovsq());
  const buf_11 = ((is_save === 0n) ? buf_10 : xaAsm(buf_10, pop(6n), pop(7n)));
  return xaAsm(buf_11, label(ldone));
}

/** Return the 11 TLS offsets (error/catch/sandbox/stack-limit) saved and restored around inline future execution. */
export function xaRtActCatchGsList(): unknown {
  return [200n, 208n, 224n, 320n, 344n, 352n, 360n, 376n, 384n, 392n, 504n];
}

/** Unroll TLS-to-memory saves for a list of GS offsets at fixed stride from a base register. */
export function xaRtActSaveGsList(lst: unknown, base: unknown, disp: unknown, step: unknown, tmp: unknown, acc: unknown): unknown {
  if ((lst === null)) {
    return acc;
  } else {
    return xaRtActSaveGsList(tail(lst), base, (disp + step), step, tmp, xaAsm(acc, movRgs(tmp, head(lst)), movMr(base, disp, tmp)));
  }
}

/** Unroll memory-to-TLS restores for a list of GS offsets at fixed stride from a base register. */
export function xaRtActRstGsList(lst: unknown, base: unknown, disp: unknown, step: unknown, tmp: unknown, acc: unknown): unknown {
  if ((lst === null)) {
    return acc;
  } else {
    return xaRtActRstGsList(tail(lst), base, (disp + step), step, tmp, xaAsm(acc, movRm(tmp, base, disp), movGsr(head(lst), tmp)));
  }
}

/** Load a constant into a scratch register and write it to every GS offset in a list. */
export function xaRtActSetGsList(lst: unknown, reg: unknown, val: unknown, acc: unknown): unknown {
  const buf = xaAsm(acc, movRi(reg, val));
  return xaRtActSetGsLoop(lst, reg, buf);
}

/** Tail-recursively emit mov-gsr stores initializing each listed TLS slot from a register. */
export function xaRtActSetGsLoop(lst: unknown, reg: unknown, acc: unknown): unknown {
  if ((lst === null)) {
    return acc;
  } else {
    return xaRtActSetGsLoop(tail(lst), reg, xaAsm(acc, movGsr(head(lst), reg)));
  }
}

/** Clamp detected CPU affinity count minus 1 into [1, 7] pool workers (default 3 on sched_getaffinity failure). */
export function xaRtActEmitPeiNcpuClampOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_pei_cntcpuset_done"), cmpRi(0n, 1n), jcc("le", "rt_pei_nw_one"), subRi(0n, 1n), cmpRi(0n, 7n), jcc("be", "rt_pei_nw_set"), movRi(0n, 7n), jmp("rt_pei_nw_set"), label("rt_pei_nw_one"), movRi(0n, 1n), jmp("rt_pei_nw_set"), label("rt_pei_nw_fallback"), movRi(0n, 3n), label("rt_pei_nw_set"), movMr(5n, -64n, 0n), movRm(8n, 5n, -40n), movMr(8n, 16n, 0n));
}

/** Query Linux sched_getaffinity(204) and popcnt the CPU mask to size the thread pool automatically. */
export function xaRtActEmitPeiNcpuOnto(acc: unknown): unknown {
  return xaAsm(acc, leaRm(8n, 5n, -192n), movRi(9n, 0n), movRi(0n, 0n), label("rt_pei_zcpuset"), cmpRi(9n, 16n), jcc("ae", "rt_pei_zcpuset_done"), movXr64(8n, 9n, 0n), addRi(9n, 1n), jmp("rt_pei_zcpuset"), label("rt_pei_zcpuset_done"), movRi(0n, 204n), movRi(7n, 0n), movRi(6n, 128n), leaRm(2n, 5n, -192n), syscall(), cmpRi(0n, 0n), jcc("le", "rt_pei_nw_fallback"), leaRm(8n, 5n, -192n), movRi(9n, 0n), movRi(0n, 0n), label("rt_pei_cntcpuset"), cmpRi(9n, 16n), jcc("ae", "rt_pei_cntcpuset_done"), movRx64(10n, 8n, 9n), popcntRr(10n, 10n), addRr(0n, 10n), addRi(9n, 1n), jmp("rt_pei_cntcpuset"), xaRtActEmitPeiNcpuClampOnto);
}

/**
 * Task/future entry. gs:208 is reset to the caller's own innermost catch-return record (saved at rbp+sv208) instead of 0:
 * zeroing it made the task's first catch-return land on the table base and overwrite the caller's outermost record
 * (tasks run on a borrowed caller thread by pmap/pfold/future/force). When the thread already has records a barrier
 * record is pushed so (return-val ...) inside the task cannot unwind into the caller's frames; on a clean thread
 * (gs:208 == 0, pool workers, actors) no barrier is needed and return-val hits the "outside catch-return" error.
 */
export function xaRtActEmitCatchInstallOnto(catch_lbl: unknown, sv208: unknown, acc: unknown): unknown {
  return xaAsm(acc, movRm(0n, 5n, sv208), movGsr(208n, 0n), movGsr(344n, 5n), movGsr(352n, 4n), leaRip(0n, catch_lbl), movGsr(360n, 0n), movGsr(376n, 3n), movGsr(384n, 14n), movGsr(392n, 15n), movRgs(0n, 65504n), movGsr(504n, 0n), movRi(0n, 3n), movGsr(320n, 0n), movRgs(0n, 208n), cmpRi(0n, 0n), jcc("e", (catch_lbl + "_nb")), call("rt_catch_barrier_task"), label((catch_lbl + "_nb")));
}

/** Partition N elements evenly into K packed (start<<32 | end) chunk descriptors for parallel map/fold. */
export function xaRtActEmitChunkBoundsOnto(pfx: unknown, acc: unknown): unknown {
  const lp = (pfx + "_cbl");
  const ld = (pfx + "_cbd");
  return xaAsm(acc, movRi(1n, 0n), movRi(11n, 0n), label(lp), cmpRr(11n, 10n), jcc("ae", ld), movRr(0n, 11n), addRi(0n, 1n), movRi(2n, 0n), mulR(9n), divR(10n), movRr(7n, 1n), shlRi(7n, 32n), orRr(7n, 0n), movXr64(8n, 11n, 7n), movRr(1n, 0n), addRi(11n, 1n), jmp(lp), label(ld));
}

/** Emit rt_actor_send_if_alive (atomic alive-check+enqueue) and rt_actor_unlink (remove from 1024-bucket PID table). */
export function xaRtActEmitSecRtOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_actor_send_if_alive"), push(5n), movRr(5n, 4n), subRi(4n, 16n), movMr(5n, -8n, 7n), movMr(5n, -16n, 6n), leaRm(7n, 7n, 48n), call("rt_act_spin_lock"), movRm(8n, 5n, -8n), movRm(1n, 8n, 40n), cmpRi(1n, 0n), jcc("e", "rt_asia_dead"), movRr(7n, 8n), movRm(6n, 5n, -16n), call("rt_actor_push_msg"), movRm(8n, 5n, -8n), leaRm(7n, 8n, 48n), call("rt_act_spin_unlock"), movRi(0n, 1n), movRr(4n, 5n), pop(5n), ret(), label("rt_asia_dead"), leaRm(7n, 8n, 48n), call("rt_act_spin_unlock"), movRi(0n, 0n), movRr(4n, 5n), pop(5n), ret(), label("rt_actor_unlink"), push(5n), movRr(5n, 4n), subRi(4n, 16n), movMr(5n, -8n, 7n), leaRip(7n, "rt_actor_lock"), call("rt_act_spin_lock"), movRm(10n, 5n, -8n), movRm(1n, 10n, 0n), andRi(1n, 1023n), leaRip(8n, "xa_bss_base"), addRi(8n, 35840n), movRx64(0n, 8n, 1n), movRi(2n, 0n), label("rt_aul_loop"), cmpRi(0n, 0n), jcc("e", "rt_aul_done"), cmpRr(0n, 10n), jcc("e", "rt_aul_found"), movRr(2n, 0n), movRm(0n, 0n, 8n), jmp("rt_aul_loop"), label("rt_aul_found"), movRm(11n, 0n, 8n), cmpRi(2n, 0n), jcc("ne", "rt_aul_prev"), movXr64(8n, 1n, 11n), jmp("rt_aul_done"), label("rt_aul_prev"), movMr(2n, 8n, 11n), label("rt_aul_done"), leaRip(7n, "rt_actor_lock"), call("rt_act_spin_unlock"), movRr(4n, 5n), pop(5n), ret(), xaRtActEmitMonPoolOnto);
}

/** Emit lock-protected freelist allocator rt_mon_alloc / rt_mon_free for 16-byte actor monitor records. */
export function xaRtActEmitMonPoolOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_mon_alloc"), leaRip(7n, "rt_mon_fl_lock"), call("rt_act_spin_lock"), movRrip(0n, "rt_mon_freelist"), cmpRi(0n, 0n), jcc("e", "rt_ma_new"), movRm(1n, 0n, 8n), movRipr("rt_mon_freelist", 1n), leaRip(7n, "rt_mon_fl_lock"), call("rt_act_spin_unlock"), ret(), label("rt_ma_new"), leaRip(7n, "rt_mon_fl_lock"), call("rt_act_spin_unlock"), movRi(7n, 16n), jmp("rt_perm_alloc"), label("rt_mon_free"), movRr(10n, 7n), leaRip(7n, "rt_mon_fl_lock"), call("rt_act_spin_lock"), movRrip(1n, "rt_mon_freelist"), movMr(10n, 8n, 1n), movRipr("rt_mon_freelist", 10n), leaRip(7n, "rt_mon_fl_lock"), call("rt_act_spin_unlock"), ret());
}

/** Emit actor error stubs, spinlocks, rt_cpend_claim connection-slot allocator, and PID builtins (make-pid, pid?, self). */
export function xaRtActEmitLocksPidsOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_act_err_not_num"), leaRip(7n, "rt_msg_not_num"), jmp("rt_fatal"), label("rt_act_err_oob"), leaRip(7n, "rt_msg_oob"), jmp("rt_fatal"), label("rt_act_err_pid_range"), leaRip(7n, "rt_msg_pid_range"), jmp("rt_fatal"), label("rt_act_err_not_pid"), leaRip(7n, "rt_msg_not_pid"), jmp("rt_fatal"), label("rt_act_err_not_fn"), leaRip(7n, "rt_msg_not_fn"), jmp("rt_fatal"), label("rt_act_err_not_str"), leaRip(7n, "rt_msg_not_str"), jmp("rt_fatal"), label("rt_err_not_future"), leaRip(7n, "rt_msg_not_fut"), jmp("rt_fatal"), label("rt_act_err_msg"), movRgs(0n, 65512n), cmpRi(0n, 0n), jcc("ne", "rt_mdec_remote_reject"), leaRip(7n, "rt_msg_msg_err"), jmp("rt_fatal"), label("rt_act_err_clone"), leaRip(7n, "rt_msg_clone_err"), jmp("rt_fatal"), label("rt_act_err_net"), leaRip(7n, "rt_msg_net_err"), jmp("rt_fatal"), label("rt_act_ret_nil"), movRi(0n, 7n), ret(), label("rt_act_ret_t"), movRrip(0n, "rt_val_t"), ret(), label("rt_act_spin_lock"), movRi(9n, 1n), lockXchgMr(7n, 0n, 9n), cmpRi(9n, 0n), jcc("e", "rt_asl_done"), pause(), jmp("rt_act_spin_lock"), label("rt_asl_done"), ret(), label("rt_act_spin_unlock"), movRi(9n, 0n), movMr(7n, 0n, 9n), ret(), label("rt_cpend_claim"), leaRip(8n, "rt_conn_pend"), leaRip(10n, "rt_cpend_next"), movRi(1n, 1n), lockXaddMr(10n, 0n, 1n), andRi(1n, 255n), movRr(10n, 1n), cmpRi(10n, 0n), jcc("ne", "rt_cpc_s0"), movRi(10n, 1n), label("rt_cpc_s0"), movRi(2n, 0n), label("rt_cpc_loop"), cmpRi(2n, 255n), jcc("ae", "rt_cpc_shared"), movRr(7n, 10n), shlRi(7n, 3n), addRr(7n, 8n), movRm(0n, 7n, 0n), movRr(11n, 0n), shrRi(11n, 62n), testRi(11n, 1n), jcc("ne", "rt_cpc_next"), movRr(1n, 0n), shrRi(1n, 48n), addRi(1n, 1n), andRi(1n, 8191n), movRr(9n, 1n), shlRi(9n, 48n), movRi(11n, 1n), shlRi(11n, 62n), orRr(9n, 11n), lockCmpxchgMr(7n, 0n, 9n), jcc("e", "rt_cpc_got"), label("rt_cpc_next"), addRi(10n, 1n), cmpRi(10n, 256n), jcc("b", "rt_cpc_n2"), movRi(10n, 1n), label("rt_cpc_n2"), addRi(2n, 1n), jmp("rt_cpc_loop"), label("rt_cpc_got"), shlRi(1n, 8n), orRr(1n, 10n), movRr(0n, 1n), ret(), label("rt_cpc_shared"), movRi(0n, 0n), ret(), label("rt_b_make_pid"), movRi(1n, 16n), call("rt_sb_chk_cap"), testRi(7n, 7n), jcc("ne", "rt_act_err_pid_range"), testRi(6n, 7n), jcc("ne", "rt_act_err_pid_range"), sarRi(7n, 3n), sarRi(6n, 3n), movRi(0n, 4294967295n), cmpRr(7n, 0n), jcc("a", "rt_act_err_pid_range"), cmpRr(6n, 0n), jcc("a", "rt_act_err_pid_range"), shlRi(7n, 32n), movRr32(6n, 6n), orRr(7n, 6n), xaRtProWith(3n, 16n), movMr(5n, -40n, 7n), movRi(7n, 16n), call("rt_alloc"), movRi(1n, 4168n), movMr(0n, 0n, 1n), movRm(2n, 5n, -40n), movMr(0n, 8n, 2n), addRi(0n, 5n), xaRtEpiOnto, label("rt_b_pidp"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 5n), jcc("ne", "rt_act_ret_nil"), movRm(0n, 7n, -5n), andRi(0n, 248n), cmpRi(0n, 72n), jcc("e", "rt_act_ret_t"), jmp("rt_act_ret_nil"), label("rt_b_self"), movRi(1n, 32n), call("rt_sb_chk_cap"), xaRtProWith(3n, 16n), movRgs(8n, 8n), movRr32(8n, 8n), movRrip(9n, "rt_node_id"), shlRi(9n, 32n), orRr(8n, 9n), movMr(5n, -40n, 8n), movRi(7n, 16n), call("rt_alloc"), movRi(1n, 4168n), movMr(0n, 0n, 1n), movRm(2n, 5n, -40n), movMr(0n, 8n, 2n), addRi(0n, 5n), xaRtEpiOnto);
}

/** Emit rt_msg_alloc/rt_msg_free: 4 KiB 256-entry message slab cache, large mmap fallback, and generation-checked backpressure release. */
export function xaRtActEmitMsgSlabOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_msg_alloc"), xaRtActEmitMslabCapOnto, andRi(7n, -4096n), cmpRi(7n, 4096n), jcc("ne", "rt_mslab_mmap"), leaRip(8n, "xa_bss_base"), addRi(8n, 46080n), leaRm(7n, 8n, 16n), call("rt_act_spin_lock"), movRm(0n, 8n, 0n), cmpRi(0n, 0n), jcc("e", "rt_mslab_empty"), movRm(1n, 0n, 0n), movMr(8n, 0n, 1n), movRm(2n, 8n, 8n), subRi(2n, 1n), movMr(8n, 8n, 2n), leaRm(7n, 8n, 16n), call("rt_act_spin_unlock"), movRi(1n, 0n), movMr(0n, 0n, 1n), movRi(2n, 4096n), movMr(0n, 8n, 2n), movMr(0n, 16n, 1n), ret(), label("rt_mslab_empty"), leaRm(7n, 8n, 16n), call("rt_act_spin_unlock"), movRi(7n, 4096n), label("rt_mslab_mmap"), movRr(6n, 7n), movRi(0n, 9n), movRi(7n, 0n), movRi(2n, 3n), movRi(10n, 34n), movRi(8n, -1n), movRi(9n, 0n), xaRtActEmitMslabMmapTryOnto, movRi(1n, 0n), movMr(0n, 0n, 1n), movMr(0n, 8n, 6n), movMr(0n, 16n, 1n), xaRtActEmitMslabRetOomOnto, label("rt_msg_free"), cmpRi(7n, 0n), jcc("e", "rt_mfr_ret"), movRm(9n, 7n, 16n), movRr(10n, 9n), shrRi(10n, 61n), testRi(10n, 1n), jcc("e", "rt_mfr_nopend"), shrRi(9n, 32n), andRi(9n, 2097151n), movRm(11n, 7n, 8n), movRi(1n, 0n), subRr(1n, 11n), leaRip(8n, "rt_remote_pend"), lockXaddMr(8n, 0n, 1n), push(0n), movRr(10n, 9n), shrRi(10n, 8n), andRi(9n, 255n), shlRi(9n, 3n), leaRip(8n, "rt_conn_pend"), addRr(8n, 9n), label("rt_mfr_cas"), movRm(0n, 8n, 0n), movRr(1n, 0n), shrRi(1n, 48n), andRi(1n, 8191n), cmpRr(1n, 10n), jcc("ne", "rt_mfr_cdone"), movRr(1n, 0n), movRi(9n, 1099511627775n), andRr(1n, 9n), cmpRr(1n, 11n), jcc("b", "rt_mfr_cdone"), movRr(1n, 0n), subRr(1n, 11n), lockCmpxchgMr(8n, 0n, 1n), jcc("ne", "rt_mfr_cas"), label("rt_mfr_cdone"), pop(0n), label("rt_mfr_nopend"), movRm(6n, 7n, 8n), cmpRi(6n, 4096n), jcc("ne", "rt_mfr_unmap"), movRr(10n, 7n), leaRip(8n, "xa_bss_base"), addRi(8n, 46080n), leaRm(7n, 8n, 16n), call("rt_act_spin_lock"), movRm(2n, 8n, 8n), cmpRi(2n, 256n), jcc("ae", "rt_mfr_full"), movRm(1n, 8n, 0n), movMr(10n, 0n, 1n), movMr(8n, 0n, 10n), addRi(2n, 1n), movMr(8n, 8n, 2n), leaRm(7n, 8n, 16n), call("rt_act_spin_unlock"), ret(), label("rt_mfr_full"), leaRm(7n, 8n, 16n), call("rt_act_spin_unlock"), movRr(7n, 10n), movRi(6n, 4096n), label("rt_mfr_unmap"), jmp("rt_xf_blk_release"), label("rt_mfr_ret"), ret());
}

/** Reject buffer reallocation when encoding into a fixed-size buffer (isolated sandbox pipe buffer, flag bit 2). */
export function xaRtActEmitMresFixedChkOnto(acc: unknown): unknown {
  return xaAsm(acc, movRm(11n, 7n, 24n), testRi(11n, 4n), jcc("ne", "rt_act_err_msg"));
}

/** Bound stack growth during message encoding to 16 KiB when a wire-reject frame (TLS[65512]) is active. */
export function xaRtActEmitMencDepthOnto(acc: unknown): unknown {
  return xaAsm(acc, movRgs(11n, 65512n), testRr(11n, 11n), jcc("e", "rt_mev_depth_ok"), subRr(11n, 4n), cmpRi(11n, 16384n), jcc("a", "rt_act_err_msg"), label("rt_mev_depth_ok"));
}

/** Emit message-encoder buffer primitives: rt_menc_reserve (doubling mmap growth), u8/u32/u64, and bulk rt_menc_bytes. */
export function xaRtActEmitMsgEncHelpersOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_menc_reserve"), movRm(0n, 7n, 8n), addRr(0n, 6n), movRm(1n, 7n, 16n), cmpRr(0n, 1n), jcc("be", "rt_mres_ok"), xaRtActEmitMresFixedChkOnto, push(5n), movRr(5n, 4n), subRi(4n, 32n), movMr(5n, -8n, 7n), movRm(2n, 7n, 0n), movMr(5n, -16n, 2n), movRm(8n, 2n, 8n), xaRtActEmitMresPrecapOnto, label("rt_mres_grow"), xaRtActEmitMresGrowCapOnto, cmpRr(8n, 0n), jcc("b", "rt_mres_grow"), movMr(5n, -24n, 8n), movRr(6n, 8n), movRi(0n, 9n), movRi(7n, 0n), movRi(2n, 3n), movRi(10n, 34n), movRi(8n, -1n), movRi(9n, 0n), xaRtActEmitMmapChkOnto, movMr(5n, -32n, 0n), movRi(1n, 0n), movMr(0n, 0n, 1n), movRm(2n, 5n, -24n), movMr(0n, 8n, 2n), movMr(0n, 16n, 1n), leaRm(7n, 0n, 24n), movRm(6n, 5n, -16n), addRi(6n, 24n), movRm(8n, 5n, -8n), movRm(1n, 8n, 8n), call("rt_memcpy_fast"), movRm(7n, 5n, -16n), call("rt_msg_free"), movRm(7n, 5n, -8n), movRm(0n, 5n, -32n), movMr(7n, 0n, 0n), movRm(2n, 5n, -24n), subRi(2n, 24n), movMr(7n, 16n, 2n), movRr(4n, 5n), pop(5n), label("rt_mres_ok"), ret(), label("rt_menc_u8"), push(7n), push(6n), movRi(6n, 1n), call("rt_menc_reserve"), pop(6n), pop(7n), movRm(8n, 7n, 0n), movRm(9n, 7n, 8n), addRi(8n, 24n), movXr8(8n, 9n, 6n), addRi(9n, 1n), movMr(7n, 8n, 9n), ret(), label("rt_menc_u32"), push(7n), push(6n), movRi(6n, 4n), call("rt_menc_reserve"), pop(6n), pop(7n), movRm(8n, 7n, 0n), movRm(10n, 7n, 8n), addRi(8n, 24n), addRr(8n, 10n), movRi(9n, 0n), movXr32(8n, 9n, 6n), addRi(10n, 4n), movMr(7n, 8n, 10n), ret(), label("rt_menc_u64"), push(7n), push(6n), movRi(6n, 8n), call("rt_menc_reserve"), pop(6n), pop(7n), movRm(8n, 7n, 0n), movRm(10n, 7n, 8n), addRi(8n, 24n), addRr(8n, 10n), movMr(8n, 0n, 6n), addRi(10n, 8n), movMr(7n, 8n, 10n), ret(), label("rt_menc_bytes"), cmpRi(2n, 0n), jcc("le", "rt_meb_done"), push(7n), push(6n), push(2n), movRr(6n, 2n), call("rt_menc_reserve"), pop(1n), pop(6n), pop(8n), movRm(7n, 8n, 0n), movRm(9n, 8n, 8n), addRi(7n, 24n), addRr(7n, 9n), addRr(9n, 1n), movMr(8n, 8n, 9n), call("rt_memcpy_fast"), label("rt_meb_done"), ret());
}

/** Emit rt_msg_encode and rt_menc_val: top-level binary serializer handling nil, fixnum, pair, symbol, and BigInt. */
export function xaRtActEmitMsgEncodeOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_msg_encode"), push(5n), movRr(5n, 4n), subRi(4n, 48n), movMr(5n, -8n, 7n), movMr(5n, -24n, 6n), movRi(7n, 0n), call("rt_msg_alloc"), movMr(5n, -48n, 0n), movRi(1n, 0n), movMr(5n, -40n, 1n), movRm(2n, 0n, 8n), subRi(2n, 24n), movMr(5n, -32n, 2n), leaRm(7n, 5n, -48n), movRm(6n, 5n, -8n), call("rt_menc_val"), movRm(0n, 5n, -48n), movRm(1n, 5n, -40n), movMr(0n, 16n, 1n), movRr(4n, 5n), pop(5n), ret(), label("rt_menc_val"), call("rt_sb_stkchk"), xaRtActEmitMencDepthOnto, cmpRi(6n, 7n), jcc("ne", "rt_mev_chkfix"), movRi(6n, 0n), jmp("rt_menc_u8"), label("rt_mev_chkfix"), testRi(6n, 7n), jcc("ne", "rt_mev_tag"), push(7n), sarRi(6n, 3n), push(6n), movRi(6n, 1n), call("rt_menc_u8"), pop(6n), pop(7n), jmp("rt_menc_u64"), label("rt_mev_tag"), movRr(0n, 6n), andRi(0n, 7n), cmpRi(0n, 1n), jcc("e", "rt_mev_pair"), cmpRi(0n, 2n), jcc("e", "rt_mev_str"), cmpRi(0n, 3n), jcc("e", "rt_mev_sym"), cmpRi(0n, 6n), jcc("e", "rt_mev_big"), cmpRi(0n, 5n), jcc("e", "rt_mev_tag5"), cmpRi(0n, 4n), jcc("e", "rt_mev_clo"), jmp("rt_act_err_msg"), label("rt_mev_pair"), push(7n), push(6n), movRi(6n, 5n), call("rt_menc_u8"), movRm(8n, 4n, 0n), movRm(7n, 4n, 8n), movRm(6n, 8n, 7n), call("rt_menc_val"), pop(8n), pop(7n), movRm(6n, 8n, 15n), jmp("rt_menc_val"), label("rt_mev_sym"), movRm(8n, 6n, 5n), push(7n), push(8n), movRi(6n, 4n), call("rt_menc_u8"), movRm(8n, 4n, 0n), movRm(7n, 4n, 8n), movRm(6n, 8n, 6n), call("rt_menc_u32"), pop(8n), pop(7n), movRm(2n, 8n, 6n), leaRm(6n, 8n, 14n), jmp("rt_menc_bytes"), label("rt_mev_big"), push(7n), push(6n), movRi(6n, 2n), call("rt_menc_u8"), movRm(8n, 4n, 0n), movRm(7n, 4n, 8n), movRm(6n, 8n, 2n), call("rt_menc_u64"), movRm(8n, 4n, 0n), movRm(7n, 4n, 8n), movRm(6n, 8n, 10n), call("rt_menc_u32"), pop(8n), pop(7n), movRm(2n, 8n, 10n), shlRi(2n, 2n), leaRm(6n, 8n, 18n), jmp("rt_menc_bytes"));
}

/** Dispatch extended tag-5 heap subtypes (f64, typed vectors, raw structs, string slices, futures) during message encoding. */
export function xaRtActEmitMevTag5ExtOnto(acc: unknown): unknown {
  return xaAsm(acc, cmpRi(0n, 216n), jcc("e", "rt_mev_f64"), cmpRi(0n, 136n), jcc("e", "rt_mev_i64v"), cmpRi(0n, 88n), jcc("e", "rt_mev_f32v"), cmpRi(0n, 184n), jcc("e", "rt_mev_i32v"), cmpRi(0n, 248n), jcc("e", "rt_mev_u8v"), cmpRi(0n, 120n), jcc("e", "rt_mev_f64s"), cmpRi(0n, 152n), jcc("e", "rt_mev_i64s"), cmpRi(0n, 56n), jcc("e", "rt_mev_f64v"), cmpRi(0n, 200n), jcc("e", "rt_mev_slice"), cmpRi(0n, 176n), jcc("e", "rt_mev_future"), jmp("rt_act_err_msg"));
}

/** Generate a binary message encoder for a packed typed vector (f32/i32/u8/f64) writing opcode, count, and raw bytes. */
export function xaRtActEmitMevPvecOnto(lbl: unknown, opc: unknown, shift: unknown, acc: unknown): unknown {
  const buf = xaAsm(acc, label(lbl));
  const buf_2 = xaAsm(buf, push(5n));
  const buf_3 = xaAsm(buf_2, movRr(5n, 4n));
  const buf_4 = xaAsm(buf_3, subRi(4n, 32n));
  const buf_5 = xaAsm(buf_4, movMr(5n, -8n, 7n));
  const buf_6 = xaAsm(buf_5, movMr(5n, -16n, 6n));
  const buf_7 = xaAsm(buf_6, movRm(1n, 6n, 3n));
  const buf_8 = xaAsm(buf_7, movMr(5n, -24n, 1n));
  const buf_9 = xaAsm(buf_8, movRi(6n, opc));
  const buf_10 = xaAsm(buf_9, call("rt_menc_u8"));
  const buf_11 = xaAsm(buf_10, movRm(7n, 5n, -8n));
  const buf_12 = xaAsm(buf_11, movRm(6n, 5n, -24n));
  const buf_13 = xaAsm(buf_12, call("rt_menc_u32"));
  const buf_14 = xaAsm(buf_13, movRm(7n, 5n, -8n));
  const buf_15 = xaAsm(buf_14, movRm(8n, 5n, -16n));
  const buf_16 = xaAsm(buf_15, leaRm(6n, 8n, 11n));
  const buf_17 = xaAsm(buf_16, movRm(2n, 5n, -24n));
  return xaAsm(((shift > 0n) ? xaAsm(buf_17, shlRi(2n, shift)) : buf_17), call("rt_menc_bytes"), movRr(4n, 5n), pop(5n), ret());
}

/** Generate a binary message encoder for unboxed f64/i64 struct records (opcode, field count, descriptor, raw qwords). */
export function xaRtActEmitMevRawsOnto(lbl: unknown, opc: unknown, acc: unknown): unknown {
  return xaAsm(acc, label(lbl), push(5n), movRr(5n, 4n), subRi(4n, 32n), movMr(5n, -8n, 7n), movMr(5n, -16n, 6n), movRm(1n, 6n, -5n), shrRi(1n, 8n), subRi(1n, 16n), shrRi(1n, 3n), movMr(5n, -24n, 1n), movRi(6n, opc), call("rt_menc_u8"), movRm(7n, 5n, -8n), movRm(6n, 5n, -24n), call("rt_menc_u32"), movRm(7n, 5n, -8n), movRm(8n, 5n, -16n), movRm(6n, 8n, 3n), call("rt_menc_val"), movRm(7n, 5n, -8n), movRm(8n, 5n, -16n), leaRm(6n, 8n, 11n), movRm(2n, 5n, -24n), shlRi(2n, 3n), call("rt_menc_bytes"), movRr(4n, 5n), pop(5n), ret());
}

/** Emit message encoders for f64, i64/f64/f32/i32/u8 vectors, unboxed structs, and materialized string slices. */
export function xaRtActEmitMevExtraOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_mev_f64"), push(7n), movRm(8n, 6n, 3n), push(8n), movRi(6n, 11n), call("rt_menc_u8"), pop(6n), pop(7n), jmp("rt_menc_u64"), label("rt_mev_i64v"), push(5n), movRr(5n, 4n), subRi(4n, 32n), movMr(5n, -8n, 7n), movMr(5n, -16n, 6n), movRm(1n, 6n, 3n), movMr(5n, -24n, 1n), movRi(6n, 12n), call("rt_menc_u8"), movRm(7n, 5n, -8n), movRm(6n, 5n, -24n), call("rt_menc_u32"), movRm(7n, 5n, -8n), movRm(8n, 5n, -16n), leaRm(6n, 8n, 11n), movRm(2n, 5n, -24n), shlRi(2n, 3n), call("rt_menc_bytes"), movRr(4n, 5n), pop(5n), ret(), xaRtActEmitMevRawsOnto("rt_mev_f64s", 13n), xaRtActEmitMevPvecOnto("rt_mev_f32v", 16n, 2n), xaRtActEmitMevPvecOnto("rt_mev_i32v", 17n, 2n), xaRtActEmitMevPvecOnto("rt_mev_u8v", 18n, 0n), xaRtActEmitMevPvecOnto("rt_mev_f64v", 21n, 3n), xaRtActEmitMevRawsOnto("rt_mev_i64s", 14n), label("rt_mev_slice"), push(7n), push(6n), movRi(6n, 15n), call("rt_menc_u8"), movRm(8n, 4n, 0n), movRm(7n, 4n, 8n), movRm(6n, 8n, 19n), call("rt_menc_u32"), pop(8n), pop(7n), movRm(2n, 8n, 19n), movRm(9n, 8n, 11n), movRm(6n, 8n, 3n), leaRm(6n, 6n, 14n), addRr(6n, 9n), jmp("rt_menc_bytes"));
}

/** Emit message encoders for strings (zero-copy refcounted mmap for >=4 KiB local binaries), PIDs, vectors, and HAMT maps. */
export function xaRtActEmitMsgEncAggOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_mev_str"), movRm(0n, 7n, 24n), testRi(0n, 1n), jcc("ne", "rt_mev_str_copy"), movRm(1n, 6n, 6n), cmpRi(1n, 4096n), jcc("b", "rt_mev_str_copy"), movRm(2n, 6n, -2n), testRi(2n, 128n), jcc("e", "rt_mev_sbin_new"), movRi(1n, 1n), lockXaddMr(6n, -10n, 1n), push(7n), push(6n), movRi(6n, 10n), call("rt_menc_u8"), pop(6n), pop(7n), jmp("rt_menc_u64"), label("rt_mev_sbin_new"), push(5n), movRr(5n, 4n), subRi(4n, 48n), movMr(5n, -8n, 7n), movMr(5n, -16n, 6n), movMr(5n, -24n, 1n), movRr(6n, 1n), xaRtActEmitSbinCapOnto, andRi(6n, -4096n), movMr(5n, -32n, 6n), movRi(0n, 9n), movRi(7n, 0n), movRi(2n, 3n), movRi(10n, 34n), movRi(8n, -1n), movRi(9n, 0n), xaRtActEmitMmapChkOnto, movMr(5n, -40n, 0n), movRm(1n, 5n, -32n), movMr(0n, 0n, 1n), movRi(1n, 1n), movMr(0n, 8n, 1n), movRm(1n, 5n, -24n), movRr(2n, 1n), addRi(2n, 24n), andRi(2n, -8n), shlRi(2n, 8n), orRi(2n, 144n), movMr(0n, 16n, 2n), movMr(0n, 24n, 1n), leaRm(7n, 0n, 32n), movRm(6n, 5n, -16n), addRi(6n, 14n), call("rt_memcpy_fast"), movRi(2n, 0n), movMr8(7n, 0n, 2n), movRm(7n, 5n, -8n), movRi(6n, 10n), call("rt_menc_u8"), movRm(7n, 5n, -8n), movRm(6n, 5n, -40n), addRi(6n, 18n), call("rt_menc_u64"), movRr(4n, 5n), pop(5n), ret(), label("rt_mev_str_copy"), push(7n), push(6n), movRi(6n, 3n), call("rt_menc_u8"), movRm(8n, 4n, 0n), movRm(7n, 4n, 8n), movRm(6n, 8n, 6n), call("rt_menc_u32"), pop(8n), pop(7n), movRm(2n, 8n, 6n), leaRm(6n, 8n, 14n), jmp("rt_menc_bytes"), label("rt_mev_tag5"), movRm(0n, 6n, -5n), andRi(0n, 248n), cmpRi(0n, 72n), jcc("e", "rt_mev_pid"), cmpRi(0n, 104n), jcc("e", "rt_mev_vec"), cmpRi(0n, 168n), jcc("e", "rt_mev_map"), xaRtActEmitMevTag5ExtOnto, label("rt_mev_pid"), push(7n), movRm(8n, 6n, 3n), push(8n), movRi(6n, 8n), call("rt_menc_u8"), pop(6n), pop(7n), jmp("rt_menc_u64"), label("rt_mev_vec"), push(5n), movRr(5n, 4n), subRi(4n, 32n), movMr(5n, -8n, 7n), movMr(5n, -16n, 6n), movRm(1n, 6n, 3n), movMr(5n, -32n, 1n), movRi(0n, 0n), movMr(5n, -24n, 0n), movRi(6n, 6n), call("rt_menc_u8"), movRm(7n, 5n, -8n), movRm(6n, 5n, -32n), call("rt_menc_u32"), label("rt_mev_vloop"), movRm(1n, 5n, -24n), movRm(2n, 5n, -32n), cmpRr(1n, 2n), jcc("ae", "rt_mev_vdone"), movRm(8n, 5n, -16n), leaRm(8n, 8n, 11n), movRx64(6n, 8n, 1n), addRi(1n, 1n), movMr(5n, -24n, 1n), movRm(7n, 5n, -8n), call("rt_menc_val"), jmp("rt_mev_vloop"), label("rt_mev_vdone"), movRr(4n, 5n), pop(5n), ret(), label("rt_mev_map"), push(7n), push(6n), movRi(6n, 7n), call("rt_menc_u8"), movRm(8n, 4n, 0n), movRm(7n, 4n, 8n), movRm(6n, 8n, 3n), call("rt_menc_u32"), pop(8n), pop(7n), movRm(6n, 8n, 11n), jmp("rt_menc_hnode"), label("rt_menc_hnode"), cmpRi(6n, 7n), jcc("e", "rt_mhn_ret"), movRr(0n, 6n), andRi(0n, 7n), cmpRi(0n, 1n), jcc("e", "rt_mhn_pair"), cmpRi(0n, 5n), jcc("ne", "rt_mhn_ret"), push(5n), movRr(5n, 4n), subRi(4n, 32n), movMr(5n, -8n, 7n), leaRm(8n, 6n, -5n), movMr(5n, -16n, 8n), movRm(1n, 8n, 0n), shrRi(1n, 8n), movMr(5n, -32n, 1n), movRi(0n, 16n), movMr(5n, -24n, 0n), label("rt_mhn_loop"), movRm(0n, 5n, -24n), movRm(1n, 5n, -32n), cmpRr(0n, 1n), jcc("ae", "rt_mhn_done"), movRm(8n, 5n, -16n), addRr(8n, 0n), movRm(6n, 8n, 0n), addRi(0n, 8n), movMr(5n, -24n, 0n), movRm(7n, 5n, -8n), call("rt_menc_hnode"), jmp("rt_mhn_loop"), label("rt_mhn_done"), movRr(4n, 5n), pop(5n), ret(), label("rt_mhn_pair"), push(7n), movRm(8n, 6n, 15n), push(8n), movRm(6n, 6n, 7n), call("rt_menc_val"), pop(6n), pop(7n), jmp("rt_menc_val"), label("rt_mhn_ret"), ret(), xaRtActEmitMevExtraOnto);
}

/** Dispatch extended binary wire opcodes 11..21 (f64, typed vectors, raw structs, slice, future, closure) during decoding. */
export function xaRtActEmitMdvChkrestExtOnto(acc: unknown): unknown {
  return xaAsm(acc, cmpRi(0n, 11n), jcc("e", "rt_mdec_f64"), cmpRi(0n, 12n), jcc("e", "rt_mdec_i64v"), cmpRi(0n, 13n), jcc("e", "rt_mdec_f64s"), cmpRi(0n, 14n), jcc("e", "rt_mdec_i64s"), cmpRi(0n, 15n), jcc("e", "rt_mdec_slice"), cmpRi(0n, 16n), jcc("e", "rt_mdec_f32v"), cmpRi(0n, 17n), jcc("e", "rt_mdec_i32v"), cmpRi(0n, 18n), jcc("e", "rt_mdec_u8v"), cmpRi(0n, 19n), jcc("e", "rt_mdec_future"), cmpRi(0n, 20n), jcc("e", "rt_mdec_clo"), cmpRi(0n, 21n), jcc("e", "rt_mdec_f64v"), jmp("rt_act_err_msg"));
}

/** Generate a bounds-checked binary decoder allocating and copying a packed typed vector (f32/i32/u8/f64). */
export function xaRtActEmitMdecPvecOnto(lbl: unknown, donelbl: unknown, subtag: unknown, maxn: unknown, shift: unknown, acc: unknown): unknown {
  const buf = xaAsm(acc, label(lbl));
  const buf_2 = xaAsm(buf, leaRm(10n, 8n, 4n));
  const buf_3 = xaAsm(buf_2, cmpRr(10n, 9n));
  const buf_4 = xaAsm(buf_3, jcc("a", "rt_act_err_msg"));
  const buf_5 = xaAsm(buf_4, movRi(1n, 0n));
  const buf_6 = xaAsm(buf_5, movRx32(6n, 8n, 1n));
  const buf_7 = xaAsm(buf_6, cmpRi(6n, maxn));
  const buf_8 = xaAsm(buf_7, jcc("a", "rt_act_err_msg"));
  const buf_9 = xaAsm(buf_8, movRr(11n, 6n));
  return xaAsm(((shift > 0n) ? xaAsm(buf_9, shlRi(11n, shift)) : buf_9), leaRm(2n, 11n, 23n), andRi(2n, -8n), cmpRi(2n, 536870912n), jcc("a", "rt_act_err_msg"), movRr(1n, 9n), subRr(1n, 10n), cmpRr(11n, 1n), jcc("a", "rt_act_err_msg"), movRr(1n, 10n), addRr(1n, 11n), movMr(7n, 0n, 1n), xaRtProWith(3n, 32n), movMr(5n, -40n, 6n), movMr(5n, -48n, 10n), movMr(5n, -56n, 11n), movMr(5n, -64n, 2n), movRr(7n, 2n), call("rt_alloc"), movRm(2n, 5n, -64n), shlRi(2n, 8n), orRi(2n, subtag), movMr(0n, 0n, 2n), movRm(1n, 5n, -40n), movMr(0n, 8n, 1n), movMr(5n, -40n, 0n), movRm(1n, 5n, -56n), cmpRi(1n, 0n), jcc("le", donelbl), movRm(2n, 5n, -64n), addRr(2n, 0n), movRi(7n, 0n), movMr(2n, -8n, 7n), leaRm(7n, 0n, 16n), movRm(6n, 5n, -48n), call("rt_memcpy_fast"), label(donelbl), movRm(0n, 5n, -40n), addRi(0n, 5n), xaRtEpiOnto);
}

/** Generate a depth- and bounds-checked decoder for unboxed f64/i64 struct records with descriptor write barrier. */
export function xaRtActEmitMdecRawsOnto(lbl: unknown, pfx: unknown, subtag: unknown, acc: unknown): unknown {
  return xaAsm(acc, label(lbl), leaRm(10n, 8n, 4n), cmpRr(10n, 9n), jcc("a", "rt_act_err_msg"), movRi(1n, 0n), movRx32(2n, 8n, 1n), cmpRi(2n, 33554432n), jcc("a", "rt_act_err_msg"), movRr(11n, 2n), shlRi(11n, 3n), movRr(1n, 9n), subRr(1n, 10n), cmpRr(11n, 1n), jcc("a", "rt_act_err_msg"), movMr(7n, 0n, 10n), xaRtActEmitMdecProIncOnto(4n, 40n), movMr(5n, -48n, 7n), movMr(5n, -56n, 2n), call("rt_mdec_val"), movMr(5n, -40n, 0n), movRm(7n, 5n, -48n), movRm(8n, 7n, 0n), movRm(9n, 7n, 8n), cmpRr(8n, 9n), jcc("a", "rt_act_err_msg"), movRm(2n, 5n, -56n), shlRi(2n, 3n), movRr(1n, 9n), subRr(1n, 8n), cmpRr(2n, 1n), jcc("a", "rt_act_err_msg"), movRr(10n, 8n), addRr(10n, 2n), movMr(7n, 0n, 10n), movMr(5n, -72n, 8n), movMr(5n, -64n, 2n), leaRm(7n, 2n, 16n), movMr(5n, -80n, 7n), call("rt_alloc"), movRm(2n, 5n, -80n), shlRi(2n, 8n), orRi(2n, subtag), movMr(0n, 0n, 2n), movRi(1n, 7n), movMr(0n, 8n, 1n), movMr(5n, -48n, 0n), movRm(1n, 5n, -64n), cmpRi(1n, 0n), jcc("le", (pfx + "_wb")), leaRm(7n, 0n, 16n), movRm(6n, 5n, -72n), call("rt_memcpy_fast"), label((pfx + "_wb")), movRm(0n, 5n, -48n), leaRm(7n, 0n, 8n), movRm(6n, 5n, -40n), call("rt_rem_slot"), movRm(0n, 5n, -48n), addRi(0n, 5n), xaRtActEmitMdecEpiDecOnto((pfx + "_d0")));
}

/** Emit binary decoders for f64, typed vectors, unboxed structs, and string slices. */
export function xaRtActEmitMdecExtraOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_mdec_f64"), leaRm(10n, 8n, 8n), cmpRr(10n, 9n), jcc("a", "rt_act_err_msg"), movRm(11n, 8n, 0n), movMr(7n, 0n, 10n), xaRtProWith(3n, 16n), movMr(5n, -40n, 11n), movRi(7n, 16n), call("rt_alloc"), movRi(1n, 4312n), movMr(0n, 0n, 1n), movRm(2n, 5n, -40n), movMr(0n, 8n, 2n), addRi(0n, 5n), xaRtEpiOnto, label("rt_mdec_i64v"), leaRm(10n, 8n, 4n), cmpRr(10n, 9n), jcc("a", "rt_act_err_msg"), movRi(1n, 0n), movRx32(6n, 8n, 1n), cmpRi(6n, 33554432n), jcc("a", "rt_act_err_msg"), movRr(11n, 6n), shlRi(11n, 3n), movRr(1n, 9n), subRr(1n, 10n), cmpRr(11n, 1n), jcc("a", "rt_act_err_msg"), movRr(1n, 10n), addRr(1n, 11n), movMr(7n, 0n, 1n), xaRtProWith(3n, 32n), movMr(5n, -40n, 6n), movMr(5n, -48n, 10n), movMr(5n, -56n, 11n), leaRm(7n, 11n, 16n), movMr(5n, -64n, 7n), call("rt_alloc"), movRm(2n, 5n, -64n), shlRi(2n, 8n), orRi(2n, 136n), movMr(0n, 0n, 2n), movRm(1n, 5n, -40n), movMr(0n, 8n, 1n), movMr(5n, -40n, 0n), movRm(1n, 5n, -56n), cmpRi(1n, 0n), jcc("le", "rt_mdi64v_done"), leaRm(7n, 0n, 16n), movRm(6n, 5n, -48n), call("rt_memcpy_fast"), label("rt_mdi64v_done"), movRm(0n, 5n, -40n), addRi(0n, 5n), xaRtEpiOnto, xaRtActEmitMdecRawsOnto("rt_mdec_f64s", "rt_mdf64s", 120n), xaRtActEmitMdecPvecOnto("rt_mdec_f32v", "rt_mdf32v_done", 88n, 134217724n, 2n), xaRtActEmitMdecPvecOnto("rt_mdec_i32v", "rt_mdi32v_done", 184n, 134217724n, 2n), xaRtActEmitMdecPvecOnto("rt_mdec_u8v", "rt_mdu8v_done", 248n, 268435456n, 0n), xaRtActEmitMdecPvecOnto("rt_mdec_f64v", "rt_mdf64v_done", 56n, 33554430n, 3n), xaRtActEmitMdecRawsOnto("rt_mdec_i64s", "rt_mdi64s", 152n), label("rt_mdec_slice"), leaRm(10n, 8n, 4n), cmpRr(10n, 9n), jcc("a", "rt_act_err_msg"), movRi(1n, 0n), movRx32(6n, 8n, 1n), cmpRi(6n, 67108864n), jcc("a", "rt_act_err_msg"), movRr(11n, 10n), addRr(11n, 6n), cmpRr(11n, 9n), jcc("a", "rt_act_err_msg"), movMr(7n, 0n, 11n), xaRtProWith(4n, 24n), movMr(5n, -48n, 6n), movRr(7n, 10n), call("rt_str_from_buf"), movMr(5n, -40n, 0n), movRi(7n, 32n), call("rt_alloc"), movRi(1n, 8392n), movMr(0n, 0n, 1n), movRi(1n, 0n), movMr(0n, 16n, 1n), movRm(2n, 5n, -48n), movMr(0n, 24n, 2n), movMr(5n, -48n, 0n), leaRm(7n, 0n, 8n), movRm(6n, 5n, -40n), call("rt_rem_slot"), movRm(0n, 5n, -48n), addRi(0n, 5n), xaRtEpiOnto);
}

/** Enforce a 16 KiB stack-depth guard during untrusted wire decoding (when TLS[65512] is non-zero). */
export function xaRtActEmitMdecDepthOnto(acc: unknown): unknown {
  return xaAsm(acc, movRgs(8n, 65512n), testRr(8n, 8n), jcc("e", "rt_mdec_depth_ok"), subRr(8n, 4n), cmpRi(8n, 16384n), jcc("a", "rt_act_err_msg"), label("rt_mdec_depth_ok"));
}

/** Emit rt_msg_decode and rt_mdec_val: decode binary messages with trailing-byte check and clean remote-reject unwinding. */
export function xaRtActEmitMsgDecodeOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_msg_decode"), xaRtProWith(3n, 16n), leaRm(8n, 7n, 24n), xaRtActEmitMdecHdrOnto, cmpRi(1n, 0n), jcc("e", "rt_mdec_cursor"), movGsr(65512n, 5n), label("rt_mdec_cursor"), addRr(9n, 8n), movMr(5n, -48n, 8n), movMr(5n, -40n, 9n), leaRm(7n, 5n, -48n), call("rt_mdec_val"), movRgs(1n, 65512n), cmpRi(1n, 0n), jcc("e", "rt_mdec_finish"), movRm(1n, 5n, -48n), movRm(2n, 5n, -40n), cmpRr(1n, 2n), jcc("ne", "rt_mdec_remote_reject"), label("rt_mdec_finish"), movRi(2n, 1n), jmp("rt_mdec_clear"), label("rt_mdec_remote_reject"), movRgs(5n, 65512n), movRi(0n, 7n), movRi(2n, 0n), label("rt_mdec_clear"), movRi(1n, 0n), movGsr(456n, 1n), movGsr(464n, 1n), movGsr(65512n, 1n), xaRtEpiOnto, label("rt_mdec_val"), xaRtActEmitMdecDepthOnto, movRm(8n, 7n, 0n), movRm(9n, 7n, 8n), cmpRr(8n, 9n), jcc("ae", "rt_act_err_msg"), movzxRm8(0n, 8n, 0n), addRi(8n, 1n), movMr(7n, 0n, 8n), cmpRi(0n, 0n), jcc("e", "rt_act_ret_nil"), cmpRi(0n, 1n), jcc("ne", "rt_mdv_chk10"), leaRm(10n, 8n, 8n), cmpRr(10n, 9n), jcc("a", "rt_act_err_msg"), movRm(0n, 8n, 0n), movMr(7n, 0n, 10n), shlRi(0n, 3n), ret(), label("rt_mdv_chk10"), cmpRi(0n, 10n), xaRtActEmitMdvChk10RemOnto, leaRm(10n, 8n, 8n), cmpRr(10n, 9n), jcc("a", "rt_act_err_msg"), movRm(0n, 8n, 0n), movMr(7n, 0n, 10n), ret(), label("rt_mdv_chk3"), cmpRi(0n, 3n), jcc("ne", "rt_mdv_chk4"), leaRm(10n, 8n, 4n), cmpRr(10n, 9n), jcc("a", "rt_act_err_msg"), movRi(1n, 0n), movRx32(6n, 8n, 1n), movRr(11n, 10n), addRr(11n, 6n), cmpRr(11n, 9n), jcc("a", "rt_act_err_msg"), movMr(7n, 0n, 11n), movRr(7n, 10n), jmp("rt_str_from_buf"), label("rt_mdv_chk4"), cmpRi(0n, 4n), jcc("ne", "rt_mdv_chkrest"), leaRm(10n, 8n, 4n), cmpRr(10n, 9n), jcc("a", "rt_act_err_msg"), movRi(1n, 0n), movRx32(6n, 8n, 1n), movRr(11n, 10n), addRr(11n, 6n), cmpRr(11n, 9n), jcc("a", "rt_act_err_msg"), movMr(7n, 0n, 11n), movRr(7n, 10n), jmp("rt_intern_buf"), label("rt_mdv_chkrest"), cmpRi(0n, 5n), jcc("e", "rt_mdec_pair"), cmpRi(0n, 6n), jcc("e", "rt_mdec_vec"), cmpRi(0n, 7n), jcc("e", "rt_mdec_map"), cmpRi(0n, 8n), jcc("e", "rt_mdec_pid"), cmpRi(0n, 2n), jcc("e", "rt_mdec_big"), xaRtActEmitMdvChkrestExtOnto, xaRtActEmitMdecExtraOnto);
}

/** Emit binary decoders for PIDs, canonical BigInts, iterative pair/list chains, GC-barriered vectors, and HAMT maps. */
export function xaRtActEmitMsgDecAggOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_mdec_pid"), leaRm(10n, 8n, 8n), cmpRr(10n, 9n), jcc("a", "rt_act_err_msg"), movRm(11n, 8n, 0n), movMr(7n, 0n, 10n), xaRtProWith(3n, 16n), movMr(5n, -40n, 11n), movRi(7n, 16n), call("rt_alloc"), movRi(1n, 4168n), movMr(0n, 0n, 1n), movRm(2n, 5n, -40n), movMr(0n, 8n, 2n), addRi(0n, 5n), xaRtEpiOnto, label("rt_mdec_big"), leaRm(10n, 8n, 12n), cmpRr(10n, 9n), jcc("a", "rt_act_err_msg"), xaRtProWith(3n, 48n), xaRtActEmitMdbSignChkOnto, movMr(5n, -40n, 0n), movRi(1n, 2n), xaRtActEmitMdbNlimbsChkOnto, movMr(5n, -48n, 2n), movRr(11n, 2n), shlRi(11n, 2n), movMr(5n, -56n, 11n), movMr(5n, -72n, 10n), addRr(10n, 11n), cmpRr(10n, 9n), xaRtActEmitMdbToplimbChkOnto, movMr(7n, 0n, 10n), movRr(7n, 11n), addRi(7n, 31n), andRi(7n, -8n), movMr(5n, -64n, 7n), call("rt_alloc"), movRm(2n, 5n, -64n), movRr(8n, 2n), shlRi(8n, 8n), orRi(8n, 48n), movMr(0n, 0n, 8n), movRm(8n, 5n, -40n), movMr(0n, 8n, 8n), movRm(8n, 5n, -48n), movMr(0n, 16n, 8n), cmpRi(2n, 24n), jcc("be", "rt_mdb_cp"), movRr(9n, 0n), addRr(9n, 2n), movRi(8n, 0n), movMr(9n, -8n, 8n), label("rt_mdb_cp"), leaRm(7n, 0n, 24n), movRm(6n, 5n, -72n), movRm(1n, 5n, -56n), call("rt_memcpy_fast"), xaRtActEmitMdbNormOnto, xaRtEpiOnto, label("rt_mdec_pair"), xaRtActEmitMdecProIncOnto(5n, 16n), movMr(5n, -56n, 7n), label("rt_mdp_loop"), movRm(7n, 5n, -56n), call("rt_mdec_val"), movRr(7n, 0n), movRm(6n, 5n, -40n), call("rt_b_cons"), movMr(5n, -40n, 0n), movRm(7n, 5n, -56n), movRm(8n, 7n, 0n), movRm(9n, 7n, 8n), cmpRr(8n, 9n), jcc("ae", "rt_act_err_msg"), movzxRm8(0n, 8n, 0n), cmpRi(0n, 5n), jcc("ne", "rt_mdp_tail"), addRi(8n, 1n), movMr(7n, 0n, 8n), jmp("rt_mdp_loop"), label("rt_mdp_tail"), call("rt_mdec_val"), movMr(5n, -48n, 0n), label("rt_mdp_unw"), movRm(8n, 5n, -40n), cmpRi(8n, 7n), jcc("e", "rt_mdp_done"), movRm(7n, 8n, 7n), movRm(9n, 8n, 15n), movMr(5n, -40n, 9n), movRm(6n, 5n, -48n), call("rt_b_cons"), movMr(5n, -48n, 0n), jmp("rt_mdp_unw"), label("rt_mdp_done"), movRm(0n, 5n, -48n), xaRtActEmitMdecEpiDecOnto("rt_mdp_d0"), label("rt_mdec_vec"), leaRm(10n, 8n, 4n), cmpRr(10n, 9n), jcc("a", "rt_act_err_msg"), movRi(1n, 0n), xaRtActEmitMdvecCntChkOnto, movMr(7n, 0n, 10n), xaRtActEmitMdecProIncOnto(4n, 32n), movMr(5n, -48n, 7n), movMr(5n, -56n, 2n), movMr(5n, -64n, 2n), label("rt_mdvec_rd"), movRm(1n, 5n, -64n), cmpRi(1n, 0n), jcc("le", "rt_mdvec_al"), subRi(1n, 1n), movMr(5n, -64n, 1n), movRm(7n, 5n, -48n), call("rt_mdec_val"), movRr(7n, 0n), movRm(6n, 5n, -40n), call("rt_b_cons"), movMr(5n, -40n, 0n), jmp("rt_mdvec_rd"), label("rt_mdvec_al"), movRm(7n, 5n, -56n), shlRi(7n, 3n), addRi(7n, 16n), movMr(5n, -72n, 7n), call("rt_alloc"), movRm(2n, 5n, -72n), shlRi(2n, 8n), orRi(2n, 104n), movMr(0n, 0n, 2n), movRm(1n, 5n, -56n), movMr(0n, 8n, 1n), movRm(8n, 5n, -40n), leaRm(9n, 0n, 16n), label("rt_mdvec_fl"), cmpRi(1n, 0n), jcc("le", "rt_mdvec_wb"), subRi(1n, 1n), movRm(2n, 8n, 7n), movXr64(9n, 1n, 2n), movRm(8n, 8n, 15n), jmp("rt_mdvec_fl"), label("rt_mdvec_wb"), movRgs(8n, 16n), cmpRr(0n, 8n), jcc("b", "rt_mdvec_ten"), movRgs(8n, 24n), cmpRr(0n, 8n), jcc("b", "rt_mdvec_ret"), label("rt_mdvec_ten"), push(0n), movRm(1n, 0n, 8n), leaRm(8n, 0n, 16n), shlRi(1n, 3n), addRr(1n, 8n), label("rt_mdvec_wbl"), cmpRr(8n, 1n), jcc("ae", "rt_mdvec_wbp"), push(8n), push(1n), movRr(7n, 8n), movRm(6n, 8n, 0n), call("rt_rem_slot"), pop(1n), pop(8n), addRi(8n, 8n), jmp("rt_mdvec_wbl"), label("rt_mdvec_wbp"), pop(0n), label("rt_mdvec_ret"), addRi(0n, 5n), xaRtActEmitMdecEpiDecOnto("rt_mdv_d0"), label("rt_mdec_map"), leaRm(10n, 8n, 4n), cmpRr(10n, 9n), jcc("a", "rt_act_err_msg"), movRi(1n, 0n), xaRtActEmitMdmapCntChkOnto, movMr(7n, 0n, 10n), xaRtActEmitMdecProIncOnto(5n, 16n), movMr(5n, -56n, 7n), movMr(5n, -64n, 2n), movRrip(0n, "rt_val_empty_map"), movMr(5n, -40n, 0n), label("rt_mdmap_loop"), movRm(1n, 5n, -64n), cmpRi(1n, 0n), jcc("le", "rt_mdmap_done"), subRi(1n, 1n), movMr(5n, -64n, 1n), movRm(7n, 5n, -56n), call("rt_mdec_val"), movMr(5n, -48n, 0n), movRm(7n, 5n, -56n), call("rt_mdec_val"), movRr(2n, 0n), movRm(7n, 5n, -40n), movRm(6n, 5n, -48n), call("rt_b_map_put"), movMr(5n, -40n, 0n), jmp("rt_mdmap_loop"), label("rt_mdmap_done"), movRm(0n, 5n, -40n), xaRtActEmitMdecEpiDecOnto("rt_mdm_d0"));
}

/** Emit actor mailbox primitives: lazy self-registration, PID table lookup, lock-free MPSC push+futex wake, and LIFO-to-FIFO drain. */
export function xaRtActEmitMailboxOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_actor_ensure_self"), movRgs(0n, 264n), cmpRi(0n, 0n), jcc("ne", "rt_aes_ret"), push(5n), movRr(5n, 4n), subRi(4n, 16n), movRi(7n, 96n), call("rt_perm_alloc"), movMr(5n, -8n, 0n), movRi(1n, 0n), movRi(2n, 0n), label("rt_aes_zloop"), cmpRi(1n, 12n), jcc("ae", "rt_aes_zdone"), movXr64(0n, 1n, 2n), addRi(1n, 1n), jmp("rt_aes_zloop"), label("rt_aes_zdone"), movRgs(1n, 8n), movRr32(1n, 1n), movMr(0n, 0n, 1n), movRi(2n, 1n), movMr(0n, 40n, 2n), leaRip(7n, "rt_actor_lock"), call("rt_act_spin_lock"), movRm(0n, 5n, -8n), movRm(1n, 0n, 0n), andRi(1n, 1023n), leaRip(8n, "xa_bss_base"), addRi(8n, 35840n), movRx64(2n, 8n, 1n), movMr(0n, 8n, 2n), movXr64(8n, 1n, 0n), leaRip(7n, "rt_actor_lock"), call("rt_act_spin_unlock"), movRm(0n, 5n, -8n), movGsr(264n, 0n), movRr(4n, 5n), pop(5n), label("rt_aes_ret"), ret(), label("rt_actor_lookup"), movRr32(10n, 7n), leaRip(7n, "rt_actor_lock"), call("rt_act_spin_lock"), movRr(1n, 10n), andRi(1n, 1023n), leaRip(8n, "xa_bss_base"), addRi(8n, 35840n), movRx64(0n, 8n, 1n), label("rt_alk_loop"), cmpRi(0n, 0n), jcc("e", "rt_alk_done"), movRm(2n, 0n, 0n), cmpRr(2n, 10n), jcc("e", "rt_alk_done"), movRm(0n, 0n, 8n), jmp("rt_alk_loop"), label("rt_alk_done"), leaRip(7n, "rt_actor_lock"), call("rt_act_spin_unlock"), ret(), label("rt_actor_push_msg"), label("rt_apm_retry"), movRm(0n, 7n, 16n), movMr(6n, 0n, 0n), lockCmpxchgMr(7n, 16n, 6n), jcc("ne", "rt_apm_retry"), movRi(1n, 1n), lockXaddMr(7n, 32n, 1n), leaRm(7n, 7n, 32n), movRi(6n, 129n), movRi(2n, 1n), movRi(10n, 0n), movRi(8n, 0n), movRi(9n, 0n), movRi(0n, 202n), syscall(), ret(), label("rt_actor_drain_lifo"), movRi(1n, 0n), lockXchgMr(7n, 16n, 1n), cmpRi(1n, 0n), jcc("e", "rt_adl_empty"), movRi(0n, 0n), label("rt_adl_rev"), movRm(2n, 1n, 0n), movMr(1n, 0n, 0n), movRr(0n, 1n), movRr(1n, 2n), cmpRi(1n, 0n), jcc("ne", "rt_adl_rev"), movMr(7n, 24n, 0n), ret(), label("rt_adl_empty"), movRi(0n, 0n), ret());
}

/** Emit rt_act_check_no_cell (forbid mutable cells across actors) and rt_act_freeze_clo (copy closure graph to permanent heap). */
export function xaRtActEmitSpawnFreezeOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_act_check_no_cell"), call("rt_sb_stkchk"), testRi(7n, 7n), jcc("e", "rt_cnc_ok"), cmpRi(7n, 7n), jcc("e", "rt_cnc_ok"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 1n), jcc("e", "rt_cnc_pair"), cmpRi(0n, 5n), jcc("e", "rt_cnc_tag5"), cmpRi(0n, 4n), jcc("e", "rt_cnc_clo"), ret(), label("rt_cnc_pair"), push(7n), movRm(7n, 7n, 7n), call("rt_act_check_no_cell"), pop(7n), movRm(7n, 7n, 15n), jmp("rt_act_check_no_cell"), label("rt_cnc_tag5"), movRm(0n, 7n, -5n), movRr(1n, 0n), andRi(1n, 248n), cmpRi(1n, 40n), jcc("e", "rt_act_err_msg"), cmpRi(1n, 168n), jcc("ne", "rt_cnc_chkvh"), movRm(7n, 7n, 11n), jmp("rt_act_check_no_cell"), label("rt_cnc_chkvh"), cmpRi(1n, 104n), jcc("e", "rt_cnc_slots"), cmpRi(1n, 232n), jcc("ne", "rt_cnc_ok"), label("rt_cnc_slots"), shrRi(0n, 8n), leaRm(8n, 7n, -5n), push(5n), movRr(5n, 4n), subRi(4n, 32n), movMr(5n, -8n, 8n), movMr(5n, -16n, 0n), movRi(2n, 16n), movMr(5n, -24n, 2n), label("rt_cnc_sloop"), movRm(2n, 5n, -24n), movRm(1n, 5n, -16n), cmpRr(2n, 1n), jcc("ae", "rt_cnc_sdone"), movRm(8n, 5n, -8n), addRr(8n, 2n), movRm(7n, 8n, 0n), addRi(2n, 8n), movMr(5n, -24n, 2n), call("rt_act_check_no_cell"), jmp("rt_cnc_sloop"), label("rt_cnc_sdone"), movRr(4n, 5n), pop(5n), ret(), label("rt_cnc_clo"), leaRm(8n, 7n, -4n), movRm(0n, 8n, 24n), cmpRi(0n, 0n), jcc("le", "rt_cnc_ok"), shlRi(0n, 3n), addRi(0n, 40n), push(5n), movRr(5n, 4n), subRi(4n, 32n), movMr(5n, -8n, 8n), movMr(5n, -16n, 0n), movRi(2n, 40n), movMr(5n, -24n, 2n), jmp("rt_cnc_sloop"), label("rt_cnc_ok"), ret(), label("rt_act_freeze_clo"), movRr(0n, 7n), leaRm(6n, 7n, -4n), movRgs(8n, 16n), cmpRr(6n, 8n), jcc("b", "rt_fcl_chkold"), movRgs(8n, 24n), cmpRr(6n, 8n), jcc("b", "rt_fcl_do"), label("rt_fcl_chkold"), movRgs(8n, 40n), cmpRr(6n, 8n), jcc("b", "rt_fcl_ret"), movRgs(8n, 48n), cmpRr(6n, 8n), jcc("ae", "rt_fcl_ret"), label("rt_fcl_do"), call("rt_sb_stkchk"), push(5n), movRr(5n, 4n), subRi(4n, 32n), movMr(5n, -8n, 6n), movRm(1n, 6n, 24n), movMr(5n, -24n, 1n), movRr(7n, 1n), shlRi(7n, 3n), addRi(7n, 40n), push(7n), call("rt_perm_alloc"), pop(2n), movMr(5n, -16n, 0n), shlRi(2n, 8n), orRi(2n, 32n), movMr(0n, 0n, 2n), movRm(8n, 5n, -8n), movRm(1n, 8n, 8n), movMr(0n, 8n, 1n), movRm(1n, 8n, 16n), movMr(0n, 16n, 1n), movRm(1n, 5n, -24n), movMr(0n, 24n, 1n), movRi(1n, 7n), movMr(0n, 32n, 1n), movRi(1n, 0n), movMr(5n, -32n, 1n), label("rt_fcl_eloop"), movRm(1n, 5n, -32n), movRm(2n, 5n, -24n), cmpRr(1n, 2n), jcc("ae", "rt_fcl_edone"), movRm(8n, 5n, -8n), leaRm(8n, 8n, 40n), movRx64(7n, 8n, 1n), push(7n), call("rt_act_check_no_cell"), pop(7n), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 4n), jcc("e", "rt_fcl_eclo"), call("rt_freeze_val"), jmp("rt_fcl_estore"), label("rt_fcl_eclo"), call("rt_act_freeze_clo"), label("rt_fcl_estore"), movRm(9n, 5n, -16n), leaRm(9n, 9n, 40n), movRm(1n, 5n, -32n), movXr64(9n, 1n, 0n), addRi(1n, 1n), movMr(5n, -32n, 1n), jmp("rt_fcl_eloop"), label("rt_fcl_edone"), movRm(0n, 5n, -16n), addRi(0n, 4n), movRr(4n, 5n), pop(5n), label("rt_fcl_ret"), ret());
}

/**
 * Transfer only private heap objects. The temporary map has one memo slot
 * per aligned source address. Copies are appended to a contiguous heap and
 * scanned iteratively, so shared edges resolve to one copy.
 */
export function xaRtActEmitCaptureOpenOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_act_copy_capture"), movRr(0n, 7n), movRi(2n, 0n), leaRm(1n, 7n, -4n), movRgs(8n, 16n), cmpRr(1n, 8n), jcc("b", "rt_acp_test_old"), cmpRr(1n, 12n), jcc("b", "rt_acp_open"), label("rt_acp_test_old"), movRgs(8n, 40n), cmpRr(1n, 8n), jcc("b", "rt_acp_static"), movRgs(8n, 56n), cmpRr(1n, 8n), jcc("b", "rt_acp_open"), label("rt_acp_static"), ret(), label("rt_acp_open"), push(5n), movRr(5n, 4n), subRi(4n, 80n), movMr(5n, -8n, 7n), movRr(0n, 12n), movRgs(1n, 16n), subRr(0n, 1n), movMr(5n, -24n, 0n), movRgs(1n, 56n), movRgs(2n, 40n), subRr(1n, 2n), addRr(0n, 1n), addRi(0n, 4095n), andRi(0n, -4096n), movMr(5n, -16n, 0n), movRr(6n, 0n), shlRi(6n, 1n), movRi(7n, 0n), movRi(2n, 3n), movRi(10n, 34n), movRi(8n, -1n), movRi(9n, 0n), movRi(0n, 9n), syscall(), cmpRi(0n, 0n), jcc("l", "rt_acp_mmap_fail"), movMr(5n, -32n, 0n), movMr(5n, -40n, 0n), movMr(5n, -64n, 0n), movRm(1n, 5n, -16n), addRr(1n, 0n), movMr(5n, -48n, 1n), movRm(7n, 5n, -8n), call("rt_acp_value"), movMr(5n, -56n, 0n));
}

/** Iteratively Cheney-scan copied heap objects in the spawn capture buffer, rewriting internal pointers and clearing closure caches. */
export function xaRtActEmitCaptureScanOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_acp_scan"), movRm(8n, 5n, -64n), movRm(9n, 5n, -40n), cmpRr(8n, 9n), jcc("ae", "rt_acp_done"), movRm(0n, 8n, 0n), movRr(1n, 0n), shrRi(1n, 8n), addRr(1n, 8n), movMr(5n, -64n, 1n), movMr(5n, -80n, 1n), andRi(0n, 248n), cmpRi(0n, 8n), jcc("e", "rt_acp_scan8"), xaRtEmitSlot8BranchesOnto("rt_acp_scan1"), cmpRi(0n, 32n), jcc("e", "rt_acp_scan_clo"), cmpRi(0n, 104n), jcc("e", "rt_acp_scan_vec"), cmpRi(0n, 168n), jcc("e", "rt_acp_scan16"), cmpRi(0n, 232n), jcc("e", "rt_acp_scan16_all"), jmp("rt_acp_scan"), label("rt_acp_scan_clo"), movRi(0n, 7n), movMr(8n, 32n, 0n), addRi(8n, 40n), jmp("rt_acp_scan_start"), label("rt_acp_scan_vec"), movRm(1n, 8n, 8n), shlRi(1n, 3n), leaRm(0n, 8n, 16n), addRr(1n, 0n), movMr(5n, -80n, 1n), movRr(8n, 0n), jmp("rt_acp_scan_start"), label("rt_acp_scan8"), addRi(8n, 8n), jmp("rt_acp_scan_start"), label("rt_acp_scan1"), addRi(8n, 8n), jmp("rt_acp_scan_single"), label("rt_acp_scan16_all"), addRi(8n, 16n), jmp("rt_acp_scan_start"), label("rt_acp_scan16"), addRi(8n, 16n), label("rt_acp_scan_single"), leaRm(0n, 8n, 8n), movMr(5n, -80n, 0n), label("rt_acp_scan_start"), movMr(5n, -72n, 8n), label("rt_acp_slots"), movRm(8n, 5n, -72n), movRm(9n, 5n, -80n), cmpRr(8n, 9n), jcc("ae", "rt_acp_scan"), movRm(7n, 8n, 0n), call("rt_acp_value"), movRm(8n, 5n, -72n), movMr(8n, 0n, 0n), addRi(8n, 8n), movMr(5n, -72n, 8n), jmp("rt_acp_slots"));
}

/** Copy one private young/old heap object into the spawn capture buffer via memo table, rejecting cells and marking shared futures. */
export function xaRtActEmitCaptureValueOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_acp_value"), movRr(0n, 7n), movRr(1n, 7n), andRi(1n, 7n), jcc("e", "rt_acp_value_return"), cmpRi(1n, 7n), jcc("e", "rt_acp_value_return"), movRr(6n, 7n), andRi(6n, -8n), movRgs(8n, 16n), cmpRr(6n, 8n), jcc("b", "rt_acp_value_old"), cmpRr(6n, 12n), jcc("b", "rt_acp_memo"), label("rt_acp_value_old"), movRgs(8n, 40n), cmpRr(6n, 8n), jcc("b", "rt_acp_value_return"), movRgs(9n, 56n), cmpRr(6n, 9n), jcc("ae", "rt_acp_value_return"), movRm(9n, 5n, -24n), subRr(8n, 9n), label("rt_acp_memo"), movRm(9n, 5n, -48n), addRr(9n, 6n), subRr(9n, 8n), movRm(0n, 9n, 0n), testRr(0n, 0n), jcc("ne", "rt_acp_value_return"), movRm(2n, 6n, 0n), movRr(8n, 2n), andRi(8n, 248n), cmpRi(8n, 40n), jcc("e", "rt_acp_cell"), cmpRi(8n, 176n), jcc("ne", "rt_acp_nofut"), movRm(8n, 6n, 16n), cmpRi(8n, 1n), jcc("be", "rt_acp_nofut"), movRi(10n, 1n), movMr(8n, 56n, 10n), label("rt_acp_nofut"), movRm(0n, 5n, -40n), orRr(1n, 0n), movMr(9n, 0n, 1n), movRr(7n, 0n), movRr(1n, 2n), shrRi(1n, 11n), repMovsq(), movMr(5n, -40n, 7n), movRm(0n, 9n, 0n), label("rt_acp_value_return"), ret());
}

/** Trim unused pages and the memo half of the capture mmap, returning copied root and old-space bounds (or unmapping on error). */
export function xaRtActEmitCaptureCloseOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_acp_done"), movRm(7n, 5n, -40n), addRi(7n, 4095n), andRi(7n, -4096n), movMr(5n, -8n, 7n), movRm(6n, 5n, -48n), movRm(1n, 5n, -16n), addRr(6n, 1n), subRr(6n, 7n), movRi(0n, 11n), syscall(), movRm(0n, 5n, -56n), movRm(2n, 5n, -32n), movRm(8n, 5n, -40n), movRm(9n, 5n, -8n), jmp("rt_acp_return"), label("rt_acp_cell"), movRm(7n, 5n, -32n), movRm(6n, 5n, -16n), shlRi(6n, 1n), movRi(0n, 11n), syscall(), movRi(2n, 1n), jmp("rt_acp_fail"), label("rt_acp_mmap_fail"), movRi(2n, 0n), label("rt_acp_fail"), movRi(0n, 0n), label("rt_acp_return"), movRr(4n, 5n), pop(5n), ret());
}

/** Assemble the 4-part Cheney capture copier transferring an actor closure's private heap graph to the child. */
export function xaRtActEmitCopyCaptureOnto(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaRtActEmitCaptureOpenOnto(__th_1);
  const __th_3 = xaRtActEmitCaptureScanOnto(__th_2);
  const __th_4 = xaRtActEmitCaptureValueOnto(__th_3);
  return xaRtActEmitCaptureCloseOnto(__th_4);
}

/** Emit rt_xfer_pack's entry (rdi = value): build the frame, the inline buffer and memo table, and copy the root. */
export function xaRtActEmitXferPackOpenOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_xfer_pack"), push(5n), movRr(5n, 4n), subRi(4n, 5296n), movRi(0n, 0n), movMr(5n, -8n, 0n), movMr(5n, -16n, 7n), leaRm(1n, 5n, -4272n), movMr(5n, -24n, 1n), movRi(1n, 4096n), movMr(5n, -32n, 1n), movMr(5n, -40n, 0n), leaRm(1n, 5n, -5296n), movMr(5n, -48n, 1n), movRi(1n, 64n), movMr(5n, -56n, 1n), movMr(5n, -64n, 0n), movMr(5n, -72n, 0n), movMr(5n, -80n, 0n), movMr(5n, -88n, 0n), movMr(5n, -96n, 0n), movRm(8n, 5n, -48n), movRi(1n, 0n), label("rt_xf_hz"), cmpRi(1n, 64n), jcc("ae", "rt_xf_hzd"), movRr(2n, 1n), shlRi(2n, 4n), addRr(2n, 8n), movMr(2n, 0n, 0n), addRi(1n, 1n), jmp("rt_xf_hz"), label("rt_xf_hzd"), movRm(7n, 5n, -16n), call("rt_xf_val"), movMr(5n, -16n, 0n), movRm(1n, 5n, -80n), cmpRi(1n, 0n), jcc("ne", "rt_xf_fail"));
}

/** Emit the iterative Cheney scan: walk copied objects in image order and translate each pointer field in place. */
export function xaRtActEmitXferPackScanOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_xf_scan"), movRm(1n, 5n, -72n), movRm(2n, 5n, -40n), cmpRr(1n, 2n), jcc("ae", "rt_xf_done"), movRm(8n, 5n, -24n), addRi(8n, 48n), addRr(8n, 1n), movRm(0n, 8n, 0n), movRr(9n, 0n), shrRi(9n, 8n), addRr(9n, 1n), movMr(5n, -120n, 9n), andRi(0n, 248n), call("rt_xf_fields"), movMr(5n, -104n, 1n), movMr(5n, -112n, 2n), label("rt_xf_s_loop"), movRm(1n, 5n, -104n), movRm(2n, 5n, -112n), cmpRr(1n, 2n), jcc("ae", "rt_xf_s_next"), movRm(8n, 5n, -24n), addRi(8n, 48n), movRm(9n, 5n, -72n), addRr(8n, 9n), addRr(8n, 1n), movRm(7n, 8n, 0n), call("rt_xf_val"), movRm(1n, 5n, -80n), cmpRi(1n, 0n), jcc("ne", "rt_xf_fail"), movRm(8n, 5n, -24n), addRi(8n, 48n), movRm(9n, 5n, -72n), addRr(8n, 9n), movRm(1n, 5n, -104n), addRr(8n, 1n), movMr(8n, 0n, 0n), addRi(1n, 8n), movMr(5n, -104n, 1n), jmp("rt_xf_s_loop"), label("rt_xf_s_next"), movRm(1n, 5n, -120n), movMr(5n, -72n, 1n), jmp("rt_xf_scan"));
}

/**
 * Emit rt_xf_fields (r8 = object, rax = header subtag): rcx/rdx = [start, end) byte offsets of its GC pointer fields
 * (rt_gc's Cheney-scan layout) clamped to the object size, both 0 for pointer-free objects; clobbers rax only.
 */
export function xaRtActEmitXferFieldsOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_xf_fields"), movRi(1n, 0n), movRi(2n, 0n), cmpRi(0n, 8n), jcc("e", "rt_xf_fd_pair"), cmpRi(0n, 32n), jcc("e", "rt_xf_fd_clo"), cmpRi(0n, 104n), jcc("e", "rt_xf_fd_vec"), cmpRi(0n, 168n), jcc("e", "rt_xf_fd_s16"), cmpRi(0n, 232n), jcc("e", "rt_xf_fd_hn"), xaRtEmitSlot8BranchesOnto("rt_xf_fd_s8"), ret(), label("rt_xf_fd_pair"), movRi(1n, 8n), movRi(2n, 24n), jmp("rt_xf_fd_clamp"), label("rt_xf_fd_s8"), movRi(1n, 8n), movRi(2n, 16n), jmp("rt_xf_fd_clamp"), label("rt_xf_fd_s16"), movRi(1n, 16n), movRi(2n, 24n), jmp("rt_xf_fd_clamp"), label("rt_xf_fd_hn"), movRi(1n, 16n), movRm(2n, 8n, 0n), shrRi(2n, 8n), jmp("rt_xf_fd_clamp"), label("rt_xf_fd_vec"), movRi(1n, 16n), movRm(2n, 8n, 8n), shlRi(2n, 3n), addRi(2n, 16n), jmp("rt_xf_fd_clamp"), label("rt_xf_fd_clo"), movRi(1n, 32n), movRm(2n, 8n, 24n), addRi(2n, 1n), shlRi(2n, 3n), addRi(2n, 32n), label("rt_xf_fd_clamp"), movRm(0n, 8n, 0n), shrRi(0n, 8n), cmpRr(2n, 0n), jcc("be", "rt_xf_fd_ret"), movRr(2n, 0n), label("rt_xf_fd_ret"), ret());
}

/**
 * Emit rt_xf_val (rdi = value): immediates, symbols and shared binaries pass through; any other heap object is
 * looked up in the memo table and copied into the image once, returning its relocatable reference (0 + status).
 */
export function xaRtActEmitXferValOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_xf_val"), movRr(0n, 7n), movRr(1n, 7n), andRi(1n, 7n), jcc("e", "rt_xf_v_ret"), cmpRi(1n, 7n), jcc("e", "rt_xf_v_ret"), cmpRi(1n, 3n), jcc("e", "rt_xf_v_ret"), movRr(6n, 7n), andRi(6n, -8n), movRm(2n, 6n, 0n), andRi(2n, 248n), cmpRi(2n, 40n), jcc("e", "rt_xf_v_cell"), cmpRi(2n, 144n), jcc("ne", "rt_xf_v_heap"), cmpRi(1n, 2n), jcc("e", "rt_xf_v_ret"), label("rt_xf_v_heap"), movMr(5n, -128n, 7n), label("rt_xf_v_probe0"), movRm(6n, 5n, -128n), andRi(6n, -8n), movRr(9n, 6n), shrRi(9n, 3n), movRi(10n, -7046029254386353131n), imulRr(9n, 10n), shrRi(9n, 32n), movRm(10n, 5n, -56n), subRi(10n, 1n), andRr(9n, 10n), movRm(11n, 5n, -48n), label("rt_xf_v_probe"), movRr(2n, 9n), shlRi(2n, 4n), addRr(2n, 11n), movRm(0n, 2n, 0n), cmpRi(0n, 0n), jcc("e", "rt_xf_v_miss"), cmpRr(0n, 6n), jcc("e", "rt_xf_v_hit"), addRi(9n, 1n), andRr(9n, 10n), jmp("rt_xf_v_probe"), label("rt_xf_v_hit"), movRm(0n, 2n, 8n), ret(), label("rt_xf_v_miss"), movRm(0n, 5n, -64n), addRi(0n, 1n), shlRi(0n, 1n), movRm(1n, 5n, -56n), cmpRr(0n, 1n), jcc("be", "rt_xf_v_room"), call("rt_xf_htgrow"), movRm(1n, 5n, -80n), cmpRi(1n, 0n), jcc("ne", "rt_xf_v_err"), jmp("rt_xf_v_probe0"), label("rt_xf_v_cell"), movRi(1n, 1n), movMr(5n, -80n, 1n), label("rt_xf_v_err"), movRi(0n, 0n), label("rt_xf_v_ret"), ret(), xaRtActEmitXferCopyOnto);
}

/**
 * Emit the copy half of rt_xf_val: reserve image space, copy the object, record source -> reference in the memo
 * table, and mark a copied future's block shared so neither future object frees it after a force.
 */
export function xaRtActEmitXferCopyOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_xf_v_room"), movMr(5n, -136n, 2n), movRm(6n, 5n, -128n), andRi(6n, -8n), movRm(1n, 6n, 0n), testRi(1n, 7n), jcc("ne", "rt_xf_v_bad"), shrRi(1n, 8n), testRi(1n, 7n), jcc("ne", "rt_xf_v_bad"), cmpRi(1n, 16n), jcc("b", "rt_xf_v_bad"), movMr(5n, -144n, 1n), movRr(7n, 1n), call("rt_xf_reserve"), movRm(1n, 5n, -80n), cmpRi(1n, 0n), jcc("ne", "rt_xf_v_err"), movRm(7n, 5n, -24n), addRi(7n, 48n), movRm(0n, 5n, -40n), addRr(7n, 0n), movRm(6n, 5n, -128n), andRi(6n, -8n), movRm(1n, 5n, -144n), shrRi(1n, 3n), repMovsq(), movRm(0n, 5n, -40n), movRm(1n, 5n, -144n), addRr(1n, 0n), movMr(5n, -40n, 1n), movRm(1n, 5n, -128n), andRi(1n, 7n), orRr(0n, 1n), movRi(1n, -9223372036854775808n), orRr(0n, 1n), movRm(2n, 5n, -136n), movRm(6n, 5n, -128n), andRi(6n, -8n), movMr(2n, 0n, 6n), movMr(2n, 8n, 0n), movRm(1n, 5n, -64n), addRi(1n, 1n), movMr(5n, -64n, 1n), movRm(1n, 6n, 0n), andRi(1n, 248n), cmpRi(1n, 176n), jcc("ne", "rt_xf_c_ret"), movRm(1n, 6n, 16n), cmpRi(1n, 1n), jcc("be", "rt_xf_c_ret"), movRi(2n, 1n), movMr(1n, 56n, 2n), label("rt_xf_c_ret"), ret(), label("rt_xf_v_bad"), movRi(1n, 4n), movMr(5n, -80n, 1n), movRi(0n, 0n), ret());
}

/**
 * Emit rt_xf_reserve (rdi = bytes): grow the image buffer by mmap + copy + munmap (at least 64 KiB, x4 below 16 MiB
 * then x2, never past the largest image, page-rounded: few syscalls per image; a 64 KiB buffer comes from the block
 * cache), safe because image references are offsets; sets status 3 past 512 MiB of objects and status 2 when mmap
 * fails.
 */
export function xaRtActEmitXferReserveOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_xf_reserve"), movRm(0n, 5n, -40n), addRr(0n, 7n), movRr(2n, 0n), addRi(0n, 48n), movRm(1n, 5n, -32n), cmpRr(0n, 1n), jcc("be", "rt_xf_rs_ok"), cmpRi(2n, 536870912n), jcc("a", "rt_xf_rs_big"), cmpRi(1n, 16777216n), jcc("ae", "rt_xf_rs_x2"), shlRi(1n, 1n), label("rt_xf_rs_x2"), shlRi(1n, 1n), cmpRi(1n, 65536n), jcc("ae", "rt_xf_rs_fl"), movRi(1n, 65536n), label("rt_xf_rs_fl"), cmpRi(1n, 536875008n), jcc("be", "rt_xf_rs_cl"), movRi(1n, 536875008n), label("rt_xf_rs_cl"), addRi(0n, 4095n), andRi(0n, -4096n), cmpRr(1n, 0n), jcc("ae", "rt_xf_rs_cap"), movRr(1n, 0n), label("rt_xf_rs_cap"), movMr(5n, -152n, 1n), cmpRi(1n, 65536n), jcc("ne", "rt_xf_rs_mmap"), call("rt_xf_blk_get"), cmpRi(0n, 0n), jcc("ne", "rt_xf_rs_got"), movRm(1n, 5n, -152n), label("rt_xf_rs_mmap"), movRr(6n, 1n), movRi(0n, 9n), movRi(7n, 0n), movRi(2n, 3n), movRi(10n, 34n), movRi(8n, -1n), movRi(9n, 0n), syscall(), cmpRi(0n, 0n), jcc("le", "rt_xf_rs_oom"), label("rt_xf_rs_got"), movMr(5n, -160n, 0n), movRr(7n, 0n), movRm(6n, 5n, -24n), movRm(1n, 5n, -40n), addRi(1n, 48n), shrRi(1n, 3n), repMovsq(), movRm(0n, 5n, -88n), cmpRi(0n, 0n), jcc("e", "rt_xf_rs_set"), movRm(7n, 5n, -24n), movRm(6n, 5n, -32n), call("rt_xf_blk_release"), label("rt_xf_rs_set"), movRm(0n, 5n, -160n), movMr(5n, -24n, 0n), movRm(1n, 5n, -152n), movMr(5n, -32n, 1n), movRi(1n, 1n), movMr(5n, -88n, 1n), label("rt_xf_rs_ok"), ret(), label("rt_xf_rs_big"), movRi(1n, 3n), movMr(5n, -80n, 1n), ret(), label("rt_xf_rs_oom"), movRi(1n, 2n), movMr(5n, -80n, 1n), ret());
}

/**
 * Emit rt_xf_htgrow: grow the memo table (the inline 64 slots -> 4096, then x4) into a fresh zeroed mmap and reinsert
 * every entry (status 2 on failure). The new slot count lives in [rbp-152] while rehashing.
 */
export function xaRtActEmitXferHtgrowOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_xf_htgrow"), movRm(6n, 5n, -56n), shlRi(6n, 2n), cmpRi(6n, 4096n), jcc("ae", "rt_xf_hg_ncap"), movRi(6n, 4096n), label("rt_xf_hg_ncap"), movMr(5n, -152n, 6n), shlRi(6n, 4n), cmpRi(6n, 65536n), jcc("ne", "rt_xf_hg_mmap"), call("rt_xf_blk_get"), cmpRi(0n, 0n), jcc("e", "rt_xf_hg_mm64"), movRi(1n, 0n), label("rt_xf_hg_zero"), movRi(2n, 0n), movXr64(0n, 1n, 2n), addRi(1n, 1n), cmpRi(1n, 8192n), jcc("b", "rt_xf_hg_zero"), jmp("rt_xf_hg_got"), label("rt_xf_hg_mm64"), movRi(6n, 65536n), label("rt_xf_hg_mmap"), movRi(0n, 9n), movRi(7n, 0n), movRi(2n, 3n), movRi(10n, 34n), movRi(8n, -1n), movRi(9n, 0n), syscall(), cmpRi(0n, 0n), jcc("le", "rt_xf_rs_oom"), label("rt_xf_hg_got"), movMr(5n, -160n, 0n), movRi(1n, 0n), movMr(5n, -168n, 1n), label("rt_xf_hg_loop"), movRm(1n, 5n, -168n), movRm(2n, 5n, -56n), cmpRr(1n, 2n), jcc("ae", "rt_xf_hg_done"), movRm(8n, 5n, -48n), shlRi(1n, 4n), addRr(8n, 1n), movRm(6n, 8n, 0n), cmpRi(6n, 0n), jcc("e", "rt_xf_hg_next"), movRm(7n, 8n, 8n), movRr(9n, 6n), shrRi(9n, 3n), movRi(10n, -7046029254386353131n), imulRr(9n, 10n), shrRi(9n, 32n), movRm(10n, 5n, -152n), subRi(10n, 1n), andRr(9n, 10n), movRm(11n, 5n, -160n), label("rt_xf_hg_probe"), movRr(2n, 9n), shlRi(2n, 4n), addRr(2n, 11n), movRm(0n, 2n, 0n), cmpRi(0n, 0n), jcc("e", "rt_xf_hg_put"), addRi(9n, 1n), andRr(9n, 10n), jmp("rt_xf_hg_probe"), label("rt_xf_hg_put"), movMr(2n, 0n, 6n), movMr(2n, 8n, 7n), label("rt_xf_hg_next"), movRm(1n, 5n, -168n), addRi(1n, 1n), movMr(5n, -168n, 1n), jmp("rt_xf_hg_loop"), label("rt_xf_hg_done"), movRm(0n, 5n, -96n), cmpRi(0n, 0n), jcc("e", "rt_xf_hg_set"), movRm(7n, 5n, -48n), movRm(6n, 5n, -56n), shlRi(6n, 4n), call("rt_xf_blk_release"), label("rt_xf_hg_set"), movRm(0n, 5n, -160n), movMr(5n, -48n, 0n), movRm(0n, 5n, -152n), movMr(5n, -56n, 0n), movRi(0n, 1n), movMr(5n, -96n, 0n), ret());
}

/**
 * Emit rt_xfer_pack's exit: write the image header, move an inline image into a 4 KiB slab message (a mapped one is
 * handed over as is, its unused tail unmapped only when that saves at least 64 KiB), free the memo table; rax =
 * message, rdx = 0 (failure: rax = 0, rdx = status).
 */
export function xaRtActEmitXferPackCloseOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_xf_done"), movRm(8n, 5n, -24n), movRm(0n, 5n, -16n), movMr(8n, 24n, 0n), movRm(0n, 5n, -40n), movMr(8n, 32n, 0n), movRi(0n, 0n), movMr(8n, 40n, 0n), movRm(0n, 5n, -88n), cmpRi(0n, 0n), jcc("ne", "rt_xf_d_mm"), movRm(7n, 5n, -40n), addRi(7n, 24n), call("rt_msg_alloc_try"), cmpRi(0n, 0n), jcc("e", "rt_xf_d_oom"), movMr(5n, -120n, 0n), leaRm(7n, 0n, 24n), movRm(6n, 5n, -24n), addRi(6n, 24n), movRm(1n, 5n, -40n), addRi(1n, 24n), shrRi(1n, 3n), repMovsq(), movRm(0n, 5n, -120n), movRm(1n, 5n, -40n), addRi(1n, 24n), movMr(0n, 16n, 1n), jmp("rt_xf_d_ht"), label("rt_xf_d_mm"), movRm(7n, 5n, -40n), addRi(7n, 4143n), andRi(7n, -4096n), movRm(6n, 5n, -32n), movRr(0n, 6n), subRr(0n, 7n), cmpRi(0n, 65536n), jcc("l", "rt_xf_d_hdr"), movMr(5n, -32n, 7n), subRr(6n, 7n), movRm(0n, 5n, -24n), addRr(7n, 0n), movRi(0n, 11n), syscall(), label("rt_xf_d_hdr"), movRm(8n, 5n, -24n), movRi(0n, 0n), movMr(8n, 0n, 0n), movRm(1n, 5n, -32n), movMr(8n, 8n, 1n), movRm(1n, 5n, -40n), addRi(1n, 24n), movMr(8n, 16n, 1n), movMr(5n, -120n, 8n), label("rt_xf_d_ht"), movRm(0n, 5n, -96n), cmpRi(0n, 0n), jcc("e", "rt_xf_d_ret"), movRm(7n, 5n, -48n), movRm(6n, 5n, -56n), shlRi(6n, 4n), call("rt_xf_blk_release"), label("rt_xf_d_ret"), movRm(0n, 5n, -120n), movRi(2n, 0n), movRr(4n, 5n), pop(5n), ret(), label("rt_xf_d_oom"), movRi(1n, 2n), movMr(5n, -80n, 1n), label("rt_xf_fail"), movRm(0n, 5n, -88n), cmpRi(0n, 0n), jcc("e", "rt_xf_f_ht"), movRm(7n, 5n, -24n), movRm(6n, 5n, -32n), call("rt_xf_blk_release"), label("rt_xf_f_ht"), movRm(0n, 5n, -96n), cmpRi(0n, 0n), jcc("e", "rt_xf_f_ret"), movRm(7n, 5n, -48n), movRm(6n, 5n, -56n), shlRi(6n, 4n), call("rt_xf_blk_release"), label("rt_xf_f_ret"), movRi(0n, 0n), movRm(2n, 5n, -80n), movRr(4n, 5n), pop(5n), ret());
}

/**
 * Emit rt_xfer_unpack (rdi = image message, not freed): rebuild the value in the current heap with one rt_alloc
 * (the only GC point; the image is off-heap) plus a linear relocation pass. A null message (the producer ran out of
 * memory) raises the out-of-memory error.
 */
export function xaRtActEmitXferUnpackOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_xfer_unpack"), cmpRi(7n, 0n), jcc("e", "rt_gc_oom"), movRm(0n, 7n, 24n), movRm(1n, 7n, 32n), cmpRi(1n, 0n), jcc("ne", "rt_xu_go"), ret(), label("rt_xu_go"), xaRtProWith(3n, 32n), movMr(5n, -40n, 7n), movRr(7n, 1n), call("rt_alloc"), movMr(5n, -48n, 0n), movRr(7n, 0n), movRm(6n, 5n, -40n), movRm(1n, 6n, 32n), addRr(1n, 0n), movMr(5n, -56n, 1n), movRm(1n, 6n, 32n), addRi(6n, 48n), shrRi(1n, 3n), repMovsq(), movRm(8n, 5n, -48n), label("rt_xu_obj"), movRm(11n, 5n, -56n), cmpRr(8n, 11n), jcc("ae", "rt_xu_root"), movRm(0n, 8n, 0n), movRr(9n, 0n), shrRi(9n, 8n), movMr(5n, -64n, 9n), andRi(0n, 248n), call("rt_xf_fields"), label("rt_xu_f"), cmpRr(1n, 2n), jcc("ae", "rt_xu_next"), movRr(10n, 8n), addRr(10n, 1n), movRm(0n, 10n, 0n), call("rt_xu_reloc"), movMr(10n, 0n, 0n), addRi(1n, 8n), jmp("rt_xu_f"), label("rt_xu_next"), movRm(9n, 5n, -64n), addRr(8n, 9n), jmp("rt_xu_obj"), label("rt_xu_root"), movRm(7n, 5n, -40n), movRm(0n, 7n, 24n), call("rt_xu_reloc"), xaRtEpiOnto, label("rt_xu_reloc"), movRr(11n, 0n), andRi(11n, 7n), jcc("e", "rt_xu_r_ret"), cmpRi(11n, 7n), jcc("e", "rt_xu_r_ret"), cmpRi(0n, 0n), jcc("ge", "rt_xu_r_ret"), movRi(11n, 9223372036854775807n), andRr(0n, 11n), movRm(11n, 5n, -48n), addRr(0n, 11n), label("rt_xu_r_ret"), ret(), label("rt_xfer_raise"), andRi(4n, -16n), subRi(4n, 8n), cmpRi(2n, 2n), jcc("e", "rt_gc_oom"), call("rt_xfer_status_cstr"), jmp("rt_fatal"), label("rt_xfer_status_cstr"), leaRip(7n, "rt_msg_xfer_bad"), cmpRi(2n, 3n), jcc("ne", "rt_xsc_cell"), leaRip(7n, "rt_msg_xfer_big"), ret(), label("rt_xsc_cell"), cmpRi(2n, 1n), jcc("ne", "rt_xsc_ret"), leaRip(7n, "rt_msg_xfer_cell"), label("rt_xsc_ret"), ret(), label("rt_xf_blk_get"), leaRip(7n, "rt_xf_blk_lock"), call("rt_act_spin_lock"), leaRip(9n, "rt_xf_blk_head"), movRm(0n, 9n, 0n), cmpRi(0n, 0n), jcc("e", "rt_xbg_out"), movRm(7n, 0n, 0n), movMr(9n, 0n, 7n), leaRip(9n, "rt_xf_blk_cnt"), movRm(7n, 9n, 0n), subRi(7n, 1n), movMr(9n, 0n, 7n), label("rt_xbg_out"), leaRip(7n, "rt_xf_blk_lock"), jmp("rt_act_spin_unlock"), label("rt_xf_blk_put"), movRr(10n, 7n), leaRip(7n, "rt_xf_blk_lock"), call("rt_act_spin_lock"), movRi(0n, 0n), leaRip(9n, "rt_xf_blk_cnt"), movRm(7n, 9n, 0n), cmpRi(7n, 32n), jcc("ae", "rt_xbp_out"), addRi(7n, 1n), movMr(9n, 0n, 7n), leaRip(9n, "rt_xf_blk_head"), movRm(7n, 9n, 0n), movMr(10n, 0n, 7n), movMr(9n, 0n, 10n), movRi(0n, 1n), label("rt_xbp_out"), leaRip(7n, "rt_xf_blk_lock"), jmp("rt_act_spin_unlock"), label("rt_xfer_unwind_end"), push(8n), movRgs(8n, 69656n), cmpRi(8n, 0n), jcc("ne", "rt_xue_free"), pop(8n), ret(), label("rt_xue_free"), push(0n), push(1n), push(2n), push(6n), push(7n), push(9n), push(10n), push(11n), movRi(0n, 0n), movGsr(69656n, 0n), movRr(7n, 8n), call("rt_msg_free"), pop(11n), pop(10n), pop(9n), pop(7n), pop(6n), pop(2n), pop(1n), pop(0n), pop(8n), ret(), label("rt_xf_blk_release"), cmpRi(6n, 65536n), jcc("ne", "rt_xbr_unmap"), push(7n), call("rt_xf_blk_put"), pop(7n), cmpRi(0n, 0n), jcc("ne", "rt_xbr_ret"), movRi(6n, 65536n), label("rt_xbr_unmap"), movRi(0n, 11n), syscall(), label("rt_xbr_ret"), ret());
}

/** Assemble the in-process task value transfer: rt_xfer_pack (graph -> off-heap image) and rt_xfer_unpack. */
export function xaRtActEmitXferOnto(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaRtActEmitXferPackOpenOnto(__th_1);
  const __th_3 = xaRtActEmitXferPackScanOnto(__th_2);
  const __th_4 = xaRtActEmitXferPackCloseOnto(__th_3);
  const __th_5 = xaRtActEmitXferFieldsOnto(__th_4);
  const __th_6 = xaRtActEmitXferValOnto(__th_5);
  const __th_7 = xaRtActEmitXferReserveOnto(__th_6);
  const __th_8 = xaRtActEmitXferHtgrowOnto(__th_7);
  return xaRtActEmitXferUnpackOnto(__th_8);
}

/**
 * Adopt the capture mapping before decoding allocates. The child entry
 * keeps the closure in a stack root throughout argument decoding.
 */
export function xaRtActEmitAdoptCaptureOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_act_adopt_capture"), movRgs(8n, 264n), movRm(1n, 8n, 96n), testRr(1n, 1n), jcc("e", "rt_act_adopt_done"), movRgs(7n, 40n), movRgs(6n, 48n), subRr(6n, 7n), movRi(0n, 11n), syscall(), movRgs(8n, 264n), movRm(1n, 8n, 96n), movGsr(40n, 1n), movGsr(64n, 1n), movRm(1n, 8n, 104n), movGsr(56n, 1n), movRm(1n, 8n, 112n), movGsr(48n, 1n), movGsr(72n, 1n), label("rt_act_adopt_done"), movRm(7n, 8n, 80n), movRi(0n, 0n), movMr(8n, 80n, 0n), ret());
}

/** Clean up actor table entry, queued messages, 2 MiB stack, capture mapping, and encoded args if clone(2) or copy fails. */
export function xaRtActEmitSpawnFailOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_spw_clone_fail"), movRm(7n, 5n, -80n), call("rt_actor_unlink"), movRm(8n, 5n, -80n), leaRm(7n, 8n, 48n), call("rt_act_spin_lock"), movRm(8n, 5n, -80n), movRi(0n, 0n), movMr(8n, 40n, 0n), movRm(1n, 8n, 16n), movMr(8n, 16n, 0n), movMr(5n, -120n, 1n), leaRm(7n, 8n, 48n), call("rt_act_spin_unlock"), label("rt_spw_fail_mail"), movRm(7n, 5n, -120n), testRr(7n, 7n), jcc("e", "rt_spw_fail_stack"), movRm(1n, 7n, 0n), movMr(5n, -120n, 1n), call("rt_msg_free"), jmp("rt_spw_fail_mail"), label("rt_spw_fail_stack"), movRm(7n, 5n, -88n), movRi(6n, 2097152n), movRi(0n, 11n), syscall(), label("rt_spw_map_fail"), movRm(7n, 5n, -96n), testRr(7n, 7n), jcc("e", "rt_spw_fail_args"), movRm(6n, 5n, -112n), subRr(6n, 7n), movRi(0n, 11n), syscall(), label("rt_spw_fail_args"), movRm(7n, 5n, -64n), call("rt_msg_free"), jmp("rt_act_err_clone"), label("rt_spw_copy_fail"), movMr(5n, -96n, 2n), movRm(7n, 5n, -64n), call("rt_msg_free"), movRm(2n, 5n, -96n), testRr(2n, 2n), jcc("ne", "rt_act_err_msg"), jmp("rt_act_err_clone"));
}

/** Emit rt_b_spawn: copy closure captures, allocate actor struct + guarded 2 MiB stack, register PID, and clone(2) OS thread. */
export function xaRtActEmitSpawnOnto(acc: unknown): unknown {
  return xaAsm(acc, xaRtActEmitSbNospawnOnto("rt_b_spawn"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 4n), jcc("ne", "rt_act_err_not_fn"), xaRtProWith(5n, 80n), movMr(5n, -40n, 7n), movMr(5n, -48n, 6n), call("rt_enter_multicore"), call("rt_actor_ensure_self"), movRm(7n, 5n, -48n), movRi(6n, 0n), call("rt_msg_encode"), movMr(5n, -64n, 0n), movRm(7n, 5n, -40n), call("rt_act_copy_capture"), testRr(0n, 0n), jcc("e", "rt_spw_copy_fail"), movMr(5n, -56n, 0n), movMr(5n, -96n, 2n), movMr(5n, -104n, 8n), movMr(5n, -112n, 9n), movRi(0n, 1n), leaRip(1n, "rt_next_local_id"), lockXaddMr(1n, 0n, 0n), movMr(5n, -72n, 0n), movRi(7n, 120n), call("rt_perm_alloc"), movMr(5n, -80n, 0n), movRi(1n, 0n), movRi(2n, 0n), label("rt_spw_zloop"), cmpRi(1n, 15n), jcc("ae", "rt_spw_zdone"), movXr64(0n, 1n, 2n), addRi(1n, 1n), jmp("rt_spw_zloop"), label("rt_spw_zdone"), movRm(1n, 5n, -72n), movMr(0n, 0n, 1n), movRi(1n, 1n), movMr(0n, 40n, 1n), movRm(1n, 5n, -56n), movMr(0n, 80n, 1n), movRm(1n, 5n, -64n), movMr(0n, 88n, 1n), movRm(1n, 5n, -96n), movMr(0n, 96n, 1n), movRm(1n, 5n, -104n), movMr(0n, 104n, 1n), movRm(1n, 5n, -112n), movMr(0n, 112n, 1n), movRi(0n, 9n), movRi(7n, 0n), movRi(6n, 2097152n), movRi(2n, 3n), movRi(10n, 34n), movRi(8n, -1n), movRi(9n, 0n), syscall(), cmpRi(0n, 0n), jcc("l", "rt_spw_map_fail"), xaRtActEmitSpwMprotOnto, movRm(8n, 5n, -80n), movMr(8n, 64n, 0n), movRi(1n, 2097152n), movMr(8n, 72n, 1n), leaRip(7n, "rt_actor_lock"), call("rt_act_spin_lock"), movRm(0n, 5n, -80n), movRm(1n, 5n, -72n), andRi(1n, 1023n), leaRip(8n, "xa_bss_base"), addRi(8n, 35840n), movRx64(2n, 8n, 1n), movMr(0n, 8n, 2n), movXr64(8n, 1n, 0n), leaRip(7n, "rt_actor_lock"), call("rt_act_spin_unlock"), movRm(6n, 5n, -88n), addRi(6n, 2097136n), movRm(8n, 5n, -80n), movMr(6n, 0n, 8n), movRi(0n, 56n), movRi(7n, 69376n), movRi(2n, 0n), movRi(10n, 0n), movRi(8n, 0n), syscall(), cmpRi(0n, 0n), jcc("e", "rt_actor_child_entry"), jcc("l", "rt_spw_clone_fail"), movRi(7n, 16n), call("rt_alloc"), movRi(1n, 4168n), movMr(0n, 0n, 1n), movRrip(2n, "rt_node_id"), shlRi(2n, 32n), movRm(1n, 5n, -72n), movRr32(1n, 1n), orRr(2n, 1n), movMr(0n, 8n, 2n), addRi(0n, 5n), xaRtEpiOnto, xaRtActEmitSpawnFailOnto);
}

/** Emit rt_actor_catch: unlock any tracked runtime spinlocks, reset actor heap, and notify monitors with (down pid error) on crash. */
export function xaRtActEmitActorCatchOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_actor_catch"), movRi(0n, 0n), movGsr(63392n, 0n), movRgs(8n, 432n), testRi(8n, 1n), jcc("e", "rt_acx_c2"), leaRip(9n, "rt_perm_lock"), movRi(10n, 0n), movMr(9n, 0n, 10n), label("rt_acx_c2"), testRi(8n, 2n), jcc("e", "rt_acx_c4"), leaRip(9n, "rt_sym_lock"), movRi(10n, 0n), movMr(9n, 0n, 10n), label("rt_acx_c4"), testRi(8n, 4n), jcc("e", "rt_acx_c8"), leaRip(9n, "xa_bss_base"), addRi(9n, 46592n), movRi(10n, 0n), movMr(9n, 40n, 10n), label("rt_acx_c8"), testRi(8n, 8n), jcc("e", "rt_acx_cd"), leaRip(9n, "xa_bss_base"), addRi(9n, 46592n), movRi(10n, 0n), movMr(9n, 2176n, 10n), label("rt_acx_cd"), movRi(9n, 0n), movGsr(432n, 9n), movRgs(8n, 264n), movRm(4n, 8n, 64n), addRi(4n, 2097112n), leaRm(5n, 4n, 16n), movRi(0n, 1n), movMr(5n, -8n, 0n), movRi(3n, 7n), movRi(14n, 7n), movRi(15n, 7n), call("rt_pool_reset_scratch_heap"), movRi(0n, 0n), movGsr(208n, 0n), movGsr(96n, 0n), movRi(7n, 1n), jmp("rt_ace_cleanup"));
}

/** Emit rt_actor_child_entry (thread bootstrap, capture adoption, invoke, unmap+exit) and rt_actor_exit_cleanup (monitor DOWN + drain). */
export function xaRtActEmitChildExitOnto(acc: unknown): unknown {
  return xaAsm(acc, xaRtActEmitAdoptCaptureOnto, label("rt_actor_child_entry"), movRm(14n, 4n, 0n), movRi(5n, 0n), movRi(3n, 7n), movRi(15n, 7n), movRrip(7n, "rt_semi_size"), movRi(0n, 65536n), cmpRr(7n, 0n), jcc("be", "rt_ace_ssz"), movRr(7n, 0n), label("rt_ace_ssz"), movRi(6n, 1n), movRrip(2n, "rt_node_id"), shlRi(2n, 32n), movRm(0n, 14n, 0n), movRr32(0n, 0n), orRr(2n, 0n), call("rt_init_thread_tls"), movGsr(264n, 14n), xaRtActEmitChildFloorOnto, movRi(14n, 7n), push(5n), movRr(5n, 4n), movRi(0n, 1n), push(0n), call("rt_act_adopt_capture"), push(7n), movRgs(8n, 264n), movRm(7n, 8n, 88n), call("rt_msg_decode"), push(0n), movRgs(8n, 264n), movRm(7n, 8n, 88n), movRi(1n, 0n), movMr(8n, 88n, 1n), call("rt_msg_free"), pop(6n), movRm(7n, 5n, -16n), leaRip(0n, "rt_actor_catch"), movGsr(63392n, 0n), call("rt_apply_list"), movRi(0n, 0n), movGsr(63392n, 0n), movRi(7n, 0n), label("rt_ace_cleanup"), call("rt_actor_exit_cleanup"), movRgs(7n, 16n), movRgs(6n, 32n), movRi(0n, 11n), syscall(), movRgs(7n, 40n), cmpRi(7n, 0n), jcc("e", "rt_ace_frem"), movRgs(6n, 48n), subRr(6n, 7n), movRi(0n, 11n), syscall(), label("rt_ace_frem"), movRgs(7n, 120n), cmpRi(7n, 0n), jcc("e", "rt_ace_ftls"), movRgs(6n, 136n), shlRi(6n, 3n), movRi(0n, 11n), syscall(), label("rt_ace_ftls"), movRgs(8n, 264n), movRm(14n, 8n, 64n), movRm(15n, 8n, 72n), movRgs(7n, 0n), movRi(6n, xaRtTlsSize()), movRi(0n, 11n), syscall(), movRr(7n, 14n), movRr(6n, 15n), movRi(0n, 11n), syscall(), movRi(0n, 60n), movRi(7n, 0n), syscall(), xaRtActEmitActorCatchOnto, label("rt_actor_exit_cleanup"), xaRtProWith(5n, 32n), movMr(5n, -80n, 7n), movRgs(8n, 264n), movMr(5n, -56n, 8n), xaRtActEmitAecUnlinkOnto, call("rt_act_spin_lock"), movRm(8n, 5n, -56n), movRi(0n, 0n), movMr(8n, 40n, 0n), movRm(1n, 8n, 56n), movMr(8n, 56n, 0n), movMr(5n, -64n, 1n), leaRm(7n, 8n, 48n), call("rt_act_spin_unlock"), movRm(1n, 5n, -64n), cmpRi(1n, 0n), jcc("e", "rt_aec_drain"), call("rt_b_self"), movMr(5n, -40n, 0n), movRm(1n, 5n, -80n), cmpRi(1n, 0n), jcc("ne", "rt_aec_symerr"), leaRip(7n, "rt_sym_normal_cstr"), movRi(6n, 6n), jmp("rt_aec_symgo"), label("rt_aec_symerr"), leaRip(7n, "rt_sym_error_cstr"), movRi(6n, 5n), label("rt_aec_symgo"), call("rt_intern_buf"), movRr(7n, 0n), movRi(6n, 7n), call("rt_b_cons"), movRr(6n, 0n), movRm(7n, 5n, -40n), call("rt_b_cons"), movMr(5n, -48n, 0n), leaRip(7n, "rt_sym_down_cstr"), movRi(6n, 4n), call("rt_intern_buf"), movRr(7n, 0n), movRm(6n, 5n, -48n), call("rt_b_cons"), movMr(5n, -48n, 0n), label("rt_aec_mloop"), movRm(8n, 5n, -64n), cmpRi(8n, 0n), jcc("e", "rt_aec_drain"), movRm(7n, 8n, 0n), movRm(9n, 8n, 8n), movMr(5n, -64n, 9n), xaRtActEmitAecMonFreeLookupOnto, cmpRi(0n, 0n), jcc("e", "rt_aec_mloop"), movRm(1n, 0n, 40n), cmpRi(1n, 0n), jcc("e", "rt_aec_mloop"), movMr(5n, -72n, 0n), movRm(7n, 5n, -48n), movRi(6n, 0n), call("rt_msg_encode"), movRm(7n, 5n, -72n), movRr(6n, 0n), xaRtActEmitAecPushSafeOnto, jmp("rt_aec_mloop"), label("rt_aec_drain"), movRm(8n, 5n, -56n), movRm(9n, 8n, 24n), movRi(0n, 0n), movMr(8n, 24n, 0n), movMr(5n, -64n, 9n), label("rt_aec_floop"), movRm(7n, 5n, -64n), cmpRi(7n, 0n), jcc("e", "rt_aec_dhead"), movRm(9n, 7n, 0n), movMr(5n, -64n, 9n), call("rt_msg_free"), jmp("rt_aec_floop"), label("rt_aec_dhead"), movRm(8n, 5n, -56n), movRi(1n, 0n), xaRtActEmitAecDrainLockOnto, movMr(5n, -64n, 1n), label("rt_aec_hloop"), movRm(7n, 5n, -64n), cmpRi(7n, 0n), jcc("e", "rt_aec_done"), movRm(9n, 7n, 0n), movMr(5n, -64n, 9n), call("rt_msg_free"), jmp("rt_aec_hloop"), label("rt_aec_done"), xaRtEpiOnto);
}

/** Emit rt_b_send (local MPSC push or framed deadline-bounded TCP send) and rt_b_recv (stash hit, FIFO pop, or futex wait). */
export function xaRtActEmitSendRecvOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_b_send"), movRi(1n, 32n), call("rt_sb_chk_cap"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 5n), jcc("ne", "rt_act_err_not_pid"), movRm(0n, 7n, -5n), andRi(0n, 248n), cmpRi(0n, 72n), jcc("ne", "rt_act_err_not_pid"), xaRtProWith(5n, 64n), movMr(5n, -40n, 7n), movMr(5n, -48n, 6n), call("rt_enter_multicore"), call("rt_actor_ensure_self"), movRm(8n, 5n, -40n), movRm(9n, 8n, 3n), movMr(5n, -56n, 9n), movRr(10n, 9n), shrRi(10n, 32n), movRrip(11n, "rt_node_id"), cmpRr(10n, 11n), jcc("ne", "rt_snd_remote"), movRm(7n, 5n, -48n), movRi(6n, 0n), call("rt_msg_encode"), movMr(5n, -64n, 0n), movRm(7n, 5n, -56n), movRr32(7n, 7n), call("rt_actor_lookup"), cmpRi(0n, 0n), jcc("e", "rt_snd_drop"), movRm(1n, 0n, 40n), cmpRi(1n, 0n), jcc("e", "rt_snd_drop"), movRr(7n, 0n), movRm(6n, 5n, -64n), xaRtActEmitSendSafeOnto("rt_snd_drop"), movRm(0n, 5n, -48n), xaRtEpiOnto, label("rt_snd_drop"), movRm(7n, 5n, -64n), call("rt_msg_free"), movRm(0n, 5n, -48n), xaRtEpiOnto, label("rt_snd_remote"), movRr(7n, 10n), call("rt_peer_lookup"), cmpRi(0n, 0n), jcc("e", "rt_act_err_net"), movMr(5n, -72n, 0n), movRm(7n, 5n, -48n), movRi(6n, 1n), call("rt_msg_encode"), movMr(5n, -64n, 0n), movRm(1n, 0n, 16n), leaRm(8n, 5n, -88n), movRi(9n, 0n), movXr32(8n, 9n, 1n), movRm(2n, 5n, -56n), movMr(5n, -84n, 2n), call("rt_tcp_now_ns"), cmpRi(0n, 0n), jcc("l", "rt_snd_rnowait"), addRi(0n, 999999999n), movMr(5n, -104n, 0n), movRr(6n, 0n), movRm(8n, 5n, -72n), leaRm(7n, 8n, 16n), call("rt_tcp_lock_until"), cmpRi(0n, 0n), jcc("l", "rt_snd_rnowait"), movRm(8n, 5n, -72n), movRm(0n, 8n, 8n), cmpRi(0n, 0n), jcc("l", "rt_snd_rfail"), movMr(5n, -96n, 0n), movRm(7n, 5n, -96n), leaRm(6n, 5n, -88n), movRi(2n, 12n), movRm(10n, 5n, -104n), call("rt_tcp_write_until"), cmpRi(0n, 0n), jcc("l", "rt_snd_retire"), movRm(10n, 5n, -64n), movRm(2n, 10n, 16n), movRm(7n, 5n, -96n), leaRm(6n, 10n, 24n), movRm(10n, 5n, -104n), call("rt_tcp_write_until"), cmpRi(0n, 0n), jcc("l", "rt_snd_retire"), movRi(0n, 0n), jmp("rt_snd_rfinish"), label("rt_snd_retire"), movRm(8n, 5n, -72n), movRi(0n, -1n), movMr(8n, 8n, 0n), movRm(7n, 5n, -96n), movRi(0n, 3n), syscall(), label("rt_snd_rfail"), movRi(0n, -1n), label("rt_snd_rfinish"), movMr(5n, -96n, 0n), movRm(8n, 5n, -72n), leaRm(7n, 8n, 16n), call("rt_act_spin_unlock"), jmp("rt_snd_rfree"), label("rt_snd_rnowait"), movRi(0n, -1n), movMr(5n, -96n, 0n), label("rt_snd_rfree"), movRm(7n, 5n, -64n), call("rt_msg_free"), movRm(0n, 5n, -96n), cmpRi(0n, 0n), jcc("l", "rt_act_err_net"), movRm(0n, 5n, -48n), xaRtEpiOnto, label("rt_b_recv"), movRi(1n, 32n), call("rt_sb_chk_cap"), xaRtActEmitStashHitOnto("rt_rcv_nostash"), ret(), label("rt_rcv_nostash"), xaRtProWith(4n, 32n), call("rt_actor_ensure_self"), movMr(5n, -48n, 0n), label("rt_rcv_loop"), movRm(8n, 5n, -48n), movRm(0n, 8n, 24n), cmpRi(0n, 0n), jcc("ne", "rt_rcv_pop"), movRm(9n, 8n, 32n), movMr(5n, -64n, 9n), movRr(7n, 8n), call("rt_actor_drain_lifo"), cmpRi(0n, 0n), jcc("ne", "rt_rcv_pop"), movRm(8n, 5n, -48n), leaRm(7n, 8n, 32n), movRi(6n, 128n), movRm(2n, 5n, -64n), movRi(10n, 0n), movRi(8n, 0n), movRi(9n, 0n), movRi(0n, 202n), syscall(), jmp("rt_rcv_loop"), label("rt_rcv_pop"), movRm(8n, 5n, -48n), movRm(1n, 0n, 0n), movMr(8n, 24n, 1n), movMr(5n, -56n, 0n), movRr(7n, 0n), call("rt_msg_decode"), movMr(5n, -72n, 2n), movMr(5n, -40n, 0n), movRm(7n, 5n, -56n), call("rt_msg_free"), movRm(2n, 5n, -72n), cmpRi(2n, 0n), jcc("e", "rt_rcv_loop"), movRm(0n, 5n, -40n), xaRtEpiOnto);
}

/** Pop and return the head of the actor's selective-receive stash list (TLS[65480]) if non-empty. */
export function xaRtActEmitStashHitOnto(nostash_lbl: unknown, acc: unknown): unknown {
  return xaAsm(acc, movRgs(0n, 65480n), movRr(1n, 0n), andRi(1n, 7n), cmpRi(1n, 1n), jcc("ne", nostash_lbl), movRm(1n, 0n, 15n), movGsr(65480n, 1n), movRm(0n, 0n, 7n));
}

/** Read CLOCK_MONOTONIC via clock_gettime(228) and convert timespec to absolute nanoseconds in rax. */
export function xaRtActEmitRecvClockOnto(ts_off: unknown, fail_lbl: unknown, acc: unknown): unknown {
  return xaAsm(acc, movRi(0n, 228n), movRi(7n, 1n), leaRm(6n, 5n, ts_off), syscall(), testRr(0n, 0n), jcc("s", fail_lbl), movRm(0n, 5n, ts_off), movRi(1n, 1000000000n), imulRr(0n, 1n), movRm(2n, 5n, (ts_off + 8n)), addRr(0n, 2n));
}

/** Emit rt_b_recv_timeout: stash check or monotonic-deadline futex wait returning (ok . msg) or nil on timeout. */
export function xaRtActEmitRecvTimeoutMonOnto(acc: unknown): unknown {
  return xaAsm(xaAsm(acc, label("rt_b_recv_timeout"), movRi(1n, 32n)), call("rt_sb_chk_cap"), testRi(7n, 7n), jcc("ne", "rt_act_err_not_num"), sarRi(7n, 3n), xaRtProWith(4n, 72n), movMr(5n, -64n, 7n), xaRtActEmitStashHitOnto("rt_rtm_nostash"), movMr(5n, -40n, 0n), jmp("rt_rtm_wrap_ok"), label("rt_rtm_nostash"), call("rt_actor_ensure_self"), movMr(5n, -48n, 0n), movRm(2n, 5n, -64n), cmpRi(2n, 0n), jcc("le", "rt_rtm_loop"), movRi(0n, 4611686018427n), cmpRr(2n, 0n), cmovcc("g", 2n, 0n), movMr(5n, -64n, 2n), xaRtActEmitRecvClockOnto(-96n, "rt_rtm_to"), movRm(2n, 5n, -64n), movRi(1n, 1000000n), imulRr(2n, 1n), addRr(0n, 2n), movMr(5n, -72n, 0n), label("rt_rtm_loop"), movRm(8n, 5n, -48n), movRm(0n, 8n, 24n), cmpRi(0n, 0n), jcc("ne", "rt_rtm_hit"), movRm(9n, 8n, 32n), movMr(5n, -80n, 9n), movRr(7n, 8n), call("rt_actor_drain_lifo"), cmpRi(0n, 0n), jcc("ne", "rt_rtm_hit"), movRm(1n, 5n, -64n), cmpRi(1n, 0n), jcc("le", "rt_rtm_to"), xaRtActEmitRecvClockOnto(-96n, "rt_rtm_to"), movRm(8n, 5n, -72n), subRr(8n, 0n), cmpRi(8n, 0n), jcc("le", "rt_rtm_to"), movRr(0n, 8n), movRi(2n, 0n), movRi(1n, 1000000000n), divR(1n), movMr(5n, -96n, 0n), movMr(5n, -88n, 2n), movRm(8n, 5n, -48n), leaRm(7n, 8n, 32n), movRi(6n, 128n), movRm(2n, 5n, -80n), leaRm(10n, 5n, -96n), movRi(8n, 0n), movRi(9n, 0n), movRi(0n, 202n), syscall(), jmp("rt_rtm_loop"), label("rt_rtm_to"), movRi(0n, 7n), xaRtEpiOnto, label("rt_rtm_hit"), movRm(8n, 5n, -48n), movRm(1n, 0n, 0n), movMr(8n, 24n, 1n), movMr(5n, -56n, 0n), movRr(7n, 0n), call("rt_msg_decode"), movMr(5n, -104n, 2n), movMr(5n, -40n, 0n), movRm(7n, 5n, -56n), call("rt_msg_free"), movRm(2n, 5n, -104n), cmpRi(2n, 0n), jcc("e", "rt_rtm_rejected"), label("rt_rtm_wrap_ok"), leaRip(7n, "rt_sym_ok_cstr"), movRi(6n, 2n), call("rt_intern_buf"), movRr(7n, 0n), movRm(6n, 5n, -40n), call("rt_b_cons"), xaRtEpiOnto, label("rt_rtm_rejected"), movRm(1n, 5n, -64n), cmpRi(1n, 0n), jcc("le", "rt_rtm_to"), xaRtActEmitRecvClockOnto(-96n, "rt_rtm_to"), movRm(8n, 5n, -72n), cmpRr(0n, 8n), jcc("l", "rt_rtm_loop"), jmp("rt_rtm_to"), xaRtActEmitRecvMatchOnto);
}

/** Emit selective-receive stash builtins rt_b_recv_stash_take and rt_b_recv_stash_put (marking arena escape if needed). */
export function xaRtActEmitRecvMatchOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_b_recv_stash_take"), movRi(1n, 32n), call("rt_sb_chk_cap"), movRgs(0n, 65480n), movRi(1n, 7n), movGsr(65480n, 1n), ret(), label("rt_b_recv_stash_put"), movRi(1n, 32n), call("rt_sb_chk_cap"), cmpRi(7n, 7n), jcc("e", "rt_rsp_store"), movRr(8n, 7n), movRi(9n, 0n), label("rt_rsp_walk"), movRr(0n, 8n), andRi(0n, 7n), cmpRi(0n, 1n), jcc("ne", "rt_err_type"), addRi(9n, 1n), cmpRi(9n, 33554432n), jcc("a", "rt_err_type"), movRm(8n, 8n, 15n), cmpRi(8n, 7n), jcc("ne", "rt_rsp_walk"), movRgs(10n, 65496n), cmpRi(10n, 0n), jcc("e", "rt_rsp_store"), leaRm(2n, 7n, -1n), movRgs(11n, 63424n), cmpRr(2n, 11n), jcc("b", "rt_rsp_store"), cmpRr(2n, 12n), jcc("ae", "rt_rsp_store"), subRi(10n, 1n), shlRi(10n, 5n), movRgs(11n, 0n), leaRm(11n, 11n, 63424n), addRr(11n, 10n), movRm(10n, 11n, 16n), orRi(10n, 1n), movMr(11n, 16n, 10n), label("rt_rsp_store"), movGsr(65480n, 7n), movRi(0n, 7n), ret(), xaRtActEmitRecvDeadlineOnto);
}

/** Emit rt_b_recv_deadline: convert timeout ms (nil->-1 infinite, <=0->0 poll, >0->clamped monotonic ns deadline). */
export function xaRtActEmitRecvDeadlineOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_b_recv_deadline"), movRi(1n, 32n), call("rt_sb_chk_cap"), cmpRi(7n, 7n), jcc("ne", "rt_rdl_num"), movRi(0n, -8n), ret(), label("rt_rdl_num"), testRi(7n, 7n), jcc("ne", "rt_act_err_not_num"), sarRi(7n, 3n), cmpRi(7n, 0n), jcc("g", "rt_rdl_pos"), movRi(0n, 0n), ret(), label("rt_rdl_pos"), push(5n), movRr(5n, 4n), subRi(4n, 32n), movRi(8n, 1000000000n), cmpRr(7n, 8n), cmovcc("g", 7n, 8n), movRi(9n, 1000000n), imulRr(7n, 9n), movMr(5n, -16n, 7n), xaRtActEmitRecvClockOnto(-32n, "rt_rdl_fail"), movRm(2n, 5n, -16n), addRr(0n, 2n), movRi(1n, 1152921504606846975n), cmpRr(0n, 1n), cmovcc("a", 0n, 1n), shlRi(0n, 3n), movRr(4n, 5n), pop(5n), ret(), label("rt_rdl_fail"), movRi(0n, 0n), movRr(4n, 5n), pop(5n), ret(), xaRtActEmitRecvMboxRawOnto);
}

/** Emit rt_b_recv_mbox_raw: read directly from the MPSC mailbox bypassing stash with poll, infinite, or ns-deadline futex wait. */
export function xaRtActEmitRecvMboxRawOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_b_recv_mbox_raw"), movRi(1n, 32n), call("rt_sb_chk_cap"), testRi(7n, 7n), jcc("ne", "rt_act_err_not_num"), sarRi(7n, 3n), xaRtProWith(4n, 72n), movMr(5n, -64n, 7n), call("rt_actor_ensure_self"), movMr(5n, -48n, 0n), label("rt_rmr_loop"), movRm(8n, 5n, -48n), movRm(0n, 8n, 24n), cmpRi(0n, 0n), jcc("ne", "rt_rmr_hit"), movRm(9n, 8n, 32n), movMr(5n, -80n, 9n), movRr(7n, 8n), call("rt_actor_drain_lifo"), cmpRi(0n, 0n), jcc("ne", "rt_rmr_hit"), movRm(1n, 5n, -64n), cmpRi(1n, 0n), jcc("e", "rt_rmr_to"), jcc("l", "rt_rmr_wait_inf"), xaRtActEmitRecvClockOnto(-96n, "rt_rmr_to"), movRm(8n, 5n, -64n), subRr(8n, 0n), cmpRi(8n, 0n), jcc("le", "rt_rmr_to"), movRr(0n, 8n), movRi(2n, 0n), movRi(1n, 1000000000n), divR(1n), movMr(5n, -96n, 0n), movMr(5n, -88n, 2n), leaRm(10n, 5n, -96n), jmp("rt_rmr_futex"), label("rt_rmr_wait_inf"), movRi(10n, 0n), label("rt_rmr_futex"), movRm(8n, 5n, -48n), leaRm(7n, 8n, 32n), movRi(6n, 128n), movRm(2n, 5n, -80n), movRi(8n, 0n), movRi(9n, 0n), movRi(0n, 202n), syscall(), jmp("rt_rmr_loop"), label("rt_rmr_to"), movRi(0n, 7n), xaRtEpiOnto, label("rt_rmr_hit"), movRm(8n, 5n, -48n), movRm(1n, 0n, 0n), movMr(8n, 24n, 1n), movMr(5n, -56n, 0n), movRr(7n, 0n), call("rt_msg_decode"), movMr(5n, -104n, 2n), movMr(5n, -40n, 0n), movRm(7n, 5n, -56n), call("rt_msg_free"), movRm(2n, 5n, -104n), cmpRi(2n, 0n), jcc("e", "rt_rmr_rejected"), jmp("rt_rtm_wrap_ok"), label("rt_rmr_rejected"), movRm(1n, 5n, -64n), cmpRi(1n, 0n), jcc("le", "rt_rmr_loop"), xaRtActEmitRecvClockOnto(-96n, "rt_rmr_to"), movRm(8n, 5n, -64n), cmpRr(0n, 8n), jcc("l", "rt_rmr_loop"), jmp("rt_rmr_to"));
}

/** Emit rt_b_monitor: register watcher on a live local actor, or immediately enqueue (down pid noproc) if absent/remote/dead. */
export function xaRtActEmitRecvMonitorPartOnto(acc: unknown): unknown {
  return xaAsm(xaAsm(acc, label("rt_b_monitor"), movRi(1n, 32n)), call("rt_sb_chk_cap"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 5n), jcc("ne", "rt_act_err_not_pid"), movRm(0n, 7n, -5n), andRi(0n, 248n), cmpRi(0n, 72n), jcc("ne", "rt_act_err_not_pid"), xaRtProWith(5n, 32n), movMr(5n, -40n, 7n), call("rt_enter_multicore"), call("rt_actor_ensure_self"), movMr(5n, -56n, 0n), movRm(8n, 5n, -40n), movRm(9n, 8n, 3n), movMr(5n, -72n, 9n), movRr(10n, 9n), shrRi(10n, 32n), movRrip(11n, "rt_node_id"), cmpRr(10n, 11n), jcc("ne", "rt_mon_noproc"), movRr32(7n, 9n), call("rt_actor_lookup"), cmpRi(0n, 0n), jcc("e", "rt_mon_noproc"), movMr(5n, -64n, 0n), xaRtActEmitMonPreallocLockOnto, call("rt_act_spin_lock"), movRm(8n, 5n, -64n), movRm(1n, 8n, 40n), cmpRi(1n, 0n), jcc("e", "rt_mon_unlk_np"), movRm(0n, 5n, -80n), movRm(9n, 5n, -56n), movRm(1n, 9n, 0n), movMr(0n, 0n, 1n), movRm(8n, 5n, -64n), movRm(2n, 8n, 56n), movMr(0n, 8n, 2n), movMr(8n, 56n, 0n), leaRm(7n, 8n, 48n), call("rt_act_spin_unlock"), movRrip(0n, "rt_val_t"), xaRtEpiOnto, label("rt_mon_unlk_np"), leaRm(7n, 8n, 48n), xaRtActEmitMonUnlkFreeOnto, label("rt_mon_noproc"), leaRip(7n, "rt_sym_noproc_cstr"), movRi(6n, 6n), call("rt_intern_buf"), movRr(7n, 0n), movRi(6n, 7n), call("rt_b_cons"), movRr(6n, 0n), movRm(7n, 5n, -40n), call("rt_b_cons"), movMr(5n, -48n, 0n), leaRip(7n, "rt_sym_down_cstr"), movRi(6n, 4n), call("rt_intern_buf"), movRr(7n, 0n), movRm(6n, 5n, -48n), call("rt_b_cons"), movMr(5n, -48n, 0n), movRr(7n, 0n), movRi(6n, 0n), call("rt_msg_encode"), movRm(7n, 5n, -56n), movRr(6n, 0n), call("rt_actor_push_msg"), movRrip(0n, "rt_val_t"), xaRtEpiOnto);
}

/**
 * rdi=fd, rsi=bytes, rdx=count, r10=absolute monotonic deadline.
 * sendto uses MSG_DONTWAIT | MSG_NOSIGNAL. ppoll gets the remaining portion
 * of the one-second frame budget and sleeps without changing fd settings.
 */
export function xaRtActEmitTcpWriteOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_tcp_now_ns"), subRi(4n, 16n), movRi(7n, 1n), movRr(6n, 4n), movRi(0n, 228n), syscall(), cmpRi(0n, 0n), jcc("l", "rt_tcp_clock_return"), movRm(0n, 4n, 0n), movRi(1n, 1000000000n), imulRr(0n, 1n), movRm(2n, 4n, 8n), addRr(0n, 2n), label("rt_tcp_clock_return"), addRi(4n, 16n), ret(), label("rt_tcp_write_until"), push(5n), movRr(5n, 4n), subRi(4n, 64n), movMr(5n, -8n, 7n), movMr(5n, -16n, 6n), movMr(5n, -24n, 2n), movMr(5n, -32n, 10n), movRi(1n, 0n), movMr(5n, -48n, 1n), label("rt_tcp_write_retry"), movRm(0n, 5n, -24n), cmpRi(0n, 0n), jcc("e", "rt_tcp_write_ok"), call("rt_tcp_now_ns"), cmpRi(0n, 0n), jcc("l", "rt_tcp_write_fail"), movRm(1n, 5n, -32n), subRr(1n, 0n), cmpRi(1n, 0n), jcc("le", "rt_tcp_write_fail"), movMr(5n, -40n, 1n), movRm(7n, 5n, -8n), movRm(6n, 5n, -16n), movRm(2n, 5n, -24n), movRi(10n, 16448n), movRi(8n, 0n), movRi(9n, 0n), movRi(0n, 44n), syscall(), cmpRi(0n, -4n), jcc("e", "rt_tcp_write_retry"), cmpRi(0n, -11n), jcc("e", "rt_tcp_write_poll"), cmpRi(0n, 0n), jcc("le", "rt_tcp_write_fail"), movRm(1n, 5n, -16n), addRr(1n, 0n), movMr(5n, -16n, 1n), movRm(1n, 5n, -24n), subRr(1n, 0n), movMr(5n, -24n, 1n), jmp("rt_tcp_write_retry"), label("rt_tcp_write_poll"), call("rt_tcp_now_ns"), cmpRi(0n, 0n), jcc("l", "rt_tcp_write_fail"), movRm(1n, 5n, -32n), subRr(1n, 0n), cmpRi(1n, 0n), jcc("le", "rt_tcp_write_fail"), cmpRi(1n, 999999999n), jcc("le", "rt_tcp_wp_nsok"), movRi(1n, 999999999n), label("rt_tcp_wp_nsok"), movMr(5n, -40n, 1n), leaRm(7n, 5n, -56n), movRm(0n, 5n, -8n), movRi(2n, 0n), movXr32(7n, 2n, 0n), movRi(0n, 4n), movRi(2n, 1n), movXr32(7n, 2n, 0n), movRi(6n, 1n), leaRm(2n, 5n, -48n), movRi(10n, 0n), movRi(8n, 0n), movRi(0n, 271n), syscall(), cmpRi(0n, -4n), jcc("e", "rt_tcp_write_retry"), cmpRi(0n, 0n), jcc("g", "rt_tcp_write_retry"), label("rt_tcp_write_fail"), movRi(0n, -1n), jmp("rt_tcp_write_return"), label("rt_tcp_write_ok"), movRi(0n, 0n), label("rt_tcp_write_return"), movRr(4n, 5n), pop(5n), ret());
}

/**
 * rdi=stream lock, rsi=absolute frame deadline. Sleep at most one
 * millisecond between acquisition attempts and recheck time after acquiring.
 */
export function xaRtActEmitTcpLockOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_tcp_lock_until"), push(5n), movRr(5n, 4n), subRi(4n, 32n), movMr(5n, -8n, 7n), movMr(5n, -16n, 6n), movRi(0n, 0n), movMr(5n, -32n, 0n), label("rt_tcp_lock_retry"), call("rt_tcp_now_ns"), cmpRi(0n, 0n), jcc("l", "rt_tcp_lock_fail"), movRm(1n, 5n, -16n), subRr(1n, 0n), cmpRi(1n, 0n), jcc("le", "rt_tcp_lock_fail"), movRm(7n, 5n, -8n), movRi(9n, 1n), lockXchgMr(7n, 0n, 9n), testRr(9n, 9n), jcc("e", "rt_tcp_lock_acquired"), cmpRi(1n, 1000000n), jcc("be", "rt_tcp_lock_sleep"), movRi(1n, 1000000n), label("rt_tcp_lock_sleep"), movMr(5n, -24n, 1n), leaRm(7n, 5n, -32n), movRi(6n, 0n), movRi(0n, 35n), syscall(), cmpRi(0n, -4n), jcc("e", "rt_tcp_lock_retry"), testRr(0n, 0n), jcc("e", "rt_tcp_lock_retry"), jmp("rt_tcp_lock_fail"), label("rt_tcp_lock_acquired"), call("rt_tcp_now_ns"), cmpRi(0n, 0n), jcc("l", "rt_tcp_lock_expired"), movRm(1n, 5n, -16n), cmpRr(0n, 1n), jcc("ae", "rt_tcp_lock_expired"), movRi(0n, 0n), jmp("rt_tcp_lock_return"), label("rt_tcp_lock_expired"), movRm(7n, 5n, -8n), call("rt_act_spin_unlock"), label("rt_tcp_lock_fail"), movRi(0n, -1n), label("rt_tcp_lock_return"), movRr(4n, 5n), pop(5n), ret());
}

/** Emit rt_peer_lookup (256-bucket node registry), rt_read_exact (EINTR-safe loop), and rt_parse_ipv4 (localhost or dotted-quad). */
export function xaRtActEmitTcpHelpersOnto(acc: unknown): unknown {
  return xaAsm(xaRtActEmitTcpWriteOnto(xaRtActEmitTcpLockOnto(acc)), label("rt_peer_lookup"), movRr(10n, 7n), leaRip(7n, "rt_peer_lock"), call("rt_act_spin_lock"), movRr(1n, 10n), andRi(1n, 255n), leaRip(8n, "xa_bss_base"), addRi(8n, 44032n), movRx64(0n, 8n, 1n), label("rt_plk_loop"), cmpRi(0n, 0n), jcc("e", "rt_plk_done"), movRm(2n, 0n, 0n), cmpRr(2n, 10n), jcc("e", "rt_plk_done"), movRm(0n, 0n, 24n), jmp("rt_plk_loop"), label("rt_plk_done"), leaRip(7n, "rt_peer_lock"), call("rt_act_spin_unlock"), ret(), label("rt_read_exact"), label("rt_rex_loop"), cmpRi(2n, 0n), jcc("le", "rt_rex_ok"), movRi(0n, 0n), syscall(), cmpRi(0n, -4n), jcc("e", "rt_rex_loop"), cmpRi(0n, 0n), jcc("le", "rt_rex_err"), addRr(6n, 0n), subRr(2n, 0n), jmp("rt_rex_loop"), label("rt_rex_ok"), movRi(0n, 1n), ret(), label("rt_rex_err"), movRi(0n, 0n), ret(), label("rt_parse_ipv4"), cmpRi(6n, 9n), jcc("ne", "rt_pip_quad"), movzxRm8(0n, 7n, 0n), cmpRi(0n, 108n), jcc("ne", "rt_pip_quad"), movzxRm8(0n, 7n, 1n), cmpRi(0n, 111n), jcc("ne", "rt_pip_quad"), movzxRm8(0n, 7n, 2n), cmpRi(0n, 99n), jcc("ne", "rt_pip_quad"), movzxRm8(0n, 7n, 3n), cmpRi(0n, 97n), jcc("ne", "rt_pip_quad"), movzxRm8(0n, 7n, 4n), cmpRi(0n, 108n), jcc("ne", "rt_pip_quad"), movzxRm8(0n, 7n, 5n), cmpRi(0n, 104n), jcc("ne", "rt_pip_quad"), movzxRm8(0n, 7n, 6n), cmpRi(0n, 111n), jcc("ne", "rt_pip_quad"), movzxRm8(0n, 7n, 7n), cmpRi(0n, 115n), jcc("ne", "rt_pip_quad"), movzxRm8(0n, 7n, 8n), cmpRi(0n, 116n), jcc("ne", "rt_pip_quad"), movRi(0n, 16777343n), ret(), label("rt_pip_quad"), movRi(8n, 0n), movRi(1n, 0n), movRi(9n, 0n), movRi(10n, 0n), label("rt_pip_oloop"), cmpRr(9n, 6n), jcc("ae", "rt_pip_bad"), movzxRx8(2n, 7n, 9n), subRi(2n, 48n), cmpRi(2n, 0n), jcc("l", "rt_pip_bad"), cmpRi(2n, 9n), jcc("g", "rt_pip_bad"), movRr(0n, 2n), addRi(9n, 1n), label("rt_pip_dloop"), cmpRr(9n, 6n), jcc("ae", "rt_pip_odone"), movzxRx8(2n, 7n, 9n), subRi(2n, 48n), cmpRi(2n, 0n), jcc("l", "rt_pip_odone"), cmpRi(2n, 9n), jcc("g", "rt_pip_odone"), movRi(11n, 10n), imulRr(0n, 11n), addRr(0n, 2n), cmpRi(0n, 255n), jcc("g", "rt_pip_bad"), addRi(9n, 1n), jmp("rt_pip_dloop"), label("rt_pip_odone"), shlRcl(0n), orRr(8n, 0n), addRi(1n, 8n), addRi(10n, 1n), cmpRi(10n, 4n), jcc("ae", "rt_pip_fin"), cmpRr(9n, 6n), jcc("ae", "rt_pip_bad"), movzxRx8(2n, 7n, 9n), cmpRi(2n, 46n), jcc("ne", "rt_pip_bad"), addRi(9n, 1n), jmp("rt_pip_oloop"), label("rt_pip_fin"), cmpRr(9n, 6n), jcc("ne", "rt_pip_bad"), movRr(0n, 8n), ret(), label("rt_pip_bad"), movRi(0n, -1n), ret());
}

/** Configure a 30-second SO_RCVTIMEO socket timeout on newly accepted TCP peer sockets. */
export function xaRtActEmitTalRcvtimeoOnto(acc: unknown): unknown {
  return xaAsm(acc, movRi(1n, 30n), movMr(4n, 0n, 1n), movRi(1n, 0n), movMr(4n, 8n, 1n), movRr(7n, 3n), movRi(6n, 1n), movRi(2n, 20n), movRr(10n, 4n), movRi(8n, 16n), movRi(0n, 54n), syscall());
}

/** Pre-validate every incoming TCP message payload via rt_tcp_validate_val (max 1024 symbols, exact length) before mailbox delivery. */
export function xaRtActEmitTclValCallOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_tcl_deliver"), movRm(8n, 4n, 16n), leaRm(7n, 8n, 24n), movRm(6n, 8n, 16n), movRi(1n, 4294967295n), andRr(6n, 1n), addRr(6n, 7n), movRr(12n, 6n), subRi(4n, 32n), movRi(1n, 1024n), movMr(4n, 0n, 1n), movRi(1n, 262144n), movMr(4n, 8n, 1n), movRi(1n, 65536n), movMr(4n, 16n, 1n), movRr(13n, 4n), movRi(2n, 0n), call("rt_tcp_validate_val"), addRi(4n, 32n), cmpRi(0n, 0n), jcc("e", "rt_tcl_bad_pkt"), cmpRr(0n, 12n), jcc("ne", "rt_tcl_bad_pkt"));
}

/** Free a malformed TCP message buffer and tear down the offending peer connection. */
export function xaRtActEmitTclBadpktOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_tcl_bad_pkt"), movRm(7n, 4n, 16n), call("rt_msg_free"), xaRtActEmitTclExitDecOnto);
}

/** Emit rt_tcp_validate_val: structural wire validator verifying bounds, tags, and symbol/depth budgets without allocating. */
export function xaRtActEmitTvPrimOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_tcp_validate_val"), cmpRr(7n, 6n), jcc("ae", "rt_tv_err"), movRm(0n, 13n, 8n), subRi(0n, 1n), cmpRi(0n, 0n), jcc("l", "rt_tv_err"), movMr(13n, 8n, 0n), movzxRm8(0n, 7n, 0n), addRi(7n, 1n), cmpRi(0n, 0n), jcc("e", "rt_tv_ret_r7"), cmpRi(0n, 1n), jcc("e", "rt_tv_int"), cmpRi(0n, 8n), jcc("e", "rt_tv_skip8"), cmpRi(0n, 11n), jcc("e", "rt_tv_skip8"), cmpRi(0n, 3n), jcc("e", "rt_tv_str"), cmpRi(0n, 4n), jcc("e", "rt_tv_sym"), cmpRi(0n, 2n), jcc("e", "rt_tv_big"), cmpRi(0n, 5n), jcc("e", "rt_tv_pair"), cmpRi(0n, 6n), jcc("e", "rt_tv_vec"), cmpRi(0n, 7n), jcc("e", "rt_tv_map"), cmpRi(0n, 12n), jcc("e", "rt_tv_i64v"), cmpRi(0n, 13n), jcc("e", "rt_tv_raws"), cmpRi(0n, 14n), jcc("e", "rt_tv_raws"), cmpRi(0n, 15n), jcc("e", "rt_tv_slice"), cmpRi(0n, 16n), jcc("e", "rt_tv_pvec32"), cmpRi(0n, 17n), jcc("e", "rt_tv_pvec32"), cmpRi(0n, 18n), jcc("e", "rt_tv_u8v"), cmpRi(0n, 21n), jcc("e", "rt_tv_f64v"), label("rt_tv_err"), movRi(0n, 0n), ret(), label("rt_tv_ret_r7"), movRr(0n, 7n), ret(), label("rt_tv_skip8"), leaRm(10n, 7n, 8n), cmpRr(10n, 6n), jcc("a", "rt_tv_err"), movRr(0n, 10n), ret(), xaRtActEmitTvBytesOnto);
}

/** Generate a wire-validator branch for packed typed vectors checking count bounds and remaining byte length. */
export function xaRtActEmitTvPvecOnto(lbl: unknown, maxn: unknown, shift: unknown, acc: unknown): unknown {
  const buf = xaAsm(acc, label(lbl));
  const buf_2 = xaAsm(buf, leaRm(10n, 7n, 4n));
  const buf_3 = xaAsm(buf_2, cmpRr(10n, 6n));
  const buf_4 = xaAsm(buf_3, jcc("a", "rt_tv_err"));
  const buf_5 = xaAsm(buf_4, movRi(1n, 0n));
  const buf_6 = xaAsm(buf_5, movRx32(8n, 7n, 1n));
  const buf_7 = xaAsm(buf_6, cmpRi(8n, maxn));
  const buf_8 = xaAsm(buf_7, jcc("a", "rt_tv_err"));
  const buf_9 = ((shift > 0n) ? xaAsm(buf_8, shlRi(8n, shift)) : buf_8);
  return xaAsm(buf_9, jmp("rt_tv_adv_r8"));
}

/** Emit wire-validator branches for 61-bit fixnums, strings, budgeted symbols (<=4 KiB), slices, and packed vectors. */
export function xaRtActEmitTvBytesOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_tv_int"), leaRm(10n, 7n, 8n), cmpRr(10n, 6n), jcc("a", "rt_tv_err"), movRm(1n, 7n, 0n), movRr(8n, 1n), shlRi(8n, 3n), sarRi(8n, 3n), cmpRr(8n, 1n), jcc("ne", "rt_tv_err"), movRr(0n, 10n), ret(), label("rt_tv_str"), leaRm(10n, 7n, 4n), cmpRr(10n, 6n), jcc("a", "rt_tv_err"), movRi(1n, 0n), movRx32(8n, 7n, 1n), label("rt_tv_adv_r8"), movRr(1n, 6n), subRr(1n, 10n), cmpRr(8n, 1n), jcc("a", "rt_tv_err"), movRr(0n, 10n), addRr(0n, 8n), ret(), label("rt_tv_sym"), movRm(0n, 13n, 0n), cmpRi(0n, 0n), jcc("le", "rt_tv_err"), subRi(0n, 1n), movMr(13n, 0n, 0n), leaRm(10n, 7n, 4n), cmpRr(10n, 6n), jcc("a", "rt_tv_err"), movRi(1n, 0n), movRx32(8n, 7n, 1n), cmpRi(8n, 4096n), jcc("a", "rt_tv_err"), jmp("rt_tv_adv_r8"), xaRtActEmitTvPvecOnto("rt_tv_slice", 67108864n, 0n), xaRtActEmitTvPvecOnto("rt_tv_i64v", 33554432n, 3n), xaRtActEmitTvPvecOnto("rt_tv_f64v", 33554430n, 3n), xaRtActEmitTvPvecOnto("rt_tv_pvec32", 134217724n, 2n), xaRtActEmitTvPvecOnto("rt_tv_u8v", 268435456n, 0n), xaRtActEmitTvAggOnto);
}

/** Emit the wire-validator branch for canonical BigInts (sign +/-1, 1..65536 limbs, non-zero top limb). */
export function xaRtActEmitTvAggOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_tv_big"), leaRm(10n, 7n, 12n), cmpRr(10n, 6n), jcc("a", "rt_tv_err"), movRm(0n, 7n, 0n), cmpRi(0n, 1n), jcc("e", "rt_tv_big_sok"), cmpRi(0n, -1n), jcc("ne", "rt_tv_err"), label("rt_tv_big_sok"), movRi(1n, 2n), movRx32(8n, 7n, 1n), cmpRi(8n, 0n), jcc("e", "rt_tv_err"), cmpRi(8n, 65536n), jcc("a", "rt_tv_err"), movRr(9n, 8n), shlRi(9n, 2n), movRr(1n, 6n), subRr(1n, 10n), cmpRr(9n, 1n), jcc("a", "rt_tv_err"), subRi(8n, 1n), movRx32(0n, 10n, 8n), cmpRi(0n, 0n), jcc("e", "rt_tv_err"), movRr(0n, 10n), addRr(0n, 9n), ret(), xaRtActEmitTvRecOnto);
}

/** Emit the depth-bounded (<=256) iterative wire-validator branch for pair/list chains. */
export function xaRtActEmitTvRecOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_tv_pair"), cmpRi(2n, 256n), jcc("ae", "rt_tv_err"), push(5n), movRr(5n, 4n), subRi(4n, 32n), movMr(5n, -8n, 6n), addRi(2n, 1n), movMr(5n, -16n, 2n), label("rt_tv_ploop"), call("rt_tcp_validate_val"), cmpRi(0n, 0n), jcc("e", "rt_tv_pop_err"), movRr(7n, 0n), movRm(6n, 5n, -8n), cmpRr(7n, 6n), jcc("ae", "rt_tv_pop_err"), movzxRm8(0n, 7n, 0n), cmpRi(0n, 5n), jcc("ne", "rt_tv_ptail"), movRm(0n, 13n, 8n), subRi(0n, 1n), cmpRi(0n, 0n), jcc("l", "rt_tv_pop_err"), movMr(13n, 8n, 0n), addRi(7n, 1n), movRm(2n, 5n, -16n), jmp("rt_tv_ploop"), label("rt_tv_ptail"), movRm(2n, 5n, -16n), call("rt_tcp_validate_val"), movRr(4n, 5n), pop(5n), ret(), label("rt_tv_pop_err"), movRi(0n, 0n), movRr(4n, 5n), pop(5n), ret(), xaRtActEmitTvSeqOnto);
}

/** Emit depth-bounded wire-validator branches for vectors and HAMT map key-value sequences. */
export function xaRtActEmitTvSeqOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_tv_vec"), leaRm(10n, 7n, 4n), cmpRr(10n, 6n), jcc("a", "rt_tv_err"), movRi(1n, 0n), movRx32(8n, 7n, 1n), movRr(1n, 6n), subRr(1n, 10n), cmpRr(8n, 1n), jcc("a", "rt_tv_err"), movRm(1n, 13n, 8n), cmpRr(8n, 1n), jcc("a", "rt_tv_err"), jmp("rt_tv_seq"), label("rt_tv_map"), leaRm(10n, 7n, 4n), cmpRr(10n, 6n), jcc("a", "rt_tv_err"), movRi(1n, 0n), movRx32(8n, 7n, 1n), movRr(1n, 6n), subRr(1n, 10n), shrRi(1n, 1n), cmpRr(8n, 1n), jcc("a", "rt_tv_err"), movRm(1n, 13n, 16n), subRr(1n, 8n), cmpRi(1n, 0n), jcc("l", "rt_tv_err"), movMr(13n, 16n, 1n), shlRi(8n, 1n), movRm(1n, 13n, 8n), cmpRr(8n, 1n), jcc("a", "rt_tv_err"), label("rt_tv_seq"), cmpRi(2n, 256n), jcc("ae", "rt_tv_err"), push(5n), movRr(5n, 4n), subRi(4n, 32n), movMr(5n, -8n, 6n), addRi(2n, 1n), movMr(5n, -16n, 2n), movMr(5n, -24n, 8n), movRr(7n, 10n), label("rt_tv_sloop"), movRm(8n, 5n, -24n), cmpRi(8n, 0n), jcc("e", "rt_tv_sdone"), subRi(8n, 1n), movMr(5n, -24n, 8n), movRm(6n, 5n, -8n), movRm(2n, 5n, -16n), call("rt_tcp_validate_val"), cmpRi(0n, 0n), jcc("e", "rt_tv_pop_err"), movRr(7n, 0n), jmp("rt_tv_sloop"), label("rt_tv_sdone"), movRr(0n, 7n), movRr(4n, 5n), pop(5n), ret(), xaRtActEmitTvRawsOnto);
}

/** Emit the depth- and count-bounded wire-validator branch for unboxed f64/i64 struct records. */
export function xaRtActEmitTvRawsOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_tv_raws"), leaRm(10n, 7n, 4n), cmpRr(10n, 6n), jcc("a", "rt_tv_err"), movRi(1n, 0n), movRx32(8n, 7n, 1n), cmpRi(8n, 33554432n), jcc("a", "rt_tv_err"), shlRi(8n, 3n), movRr(1n, 6n), subRr(1n, 10n), cmpRr(8n, 1n), jcc("a", "rt_tv_err"), cmpRi(2n, 256n), jcc("ae", "rt_tv_err"), push(5n), movRr(5n, 4n), subRi(4n, 32n), movMr(5n, -8n, 6n), movMr(5n, -16n, 8n), movRr(7n, 10n), addRi(2n, 1n), call("rt_tcp_validate_val"), cmpRi(0n, 0n), jcc("e", "rt_tv_pop_err"), movRm(6n, 5n, -8n), cmpRr(0n, 6n), jcc("a", "rt_tv_pop_err"), movRr(1n, 6n), subRr(1n, 0n), movRm(8n, 5n, -16n), cmpRr(8n, 1n), jcc("a", "rt_tv_pop_err"), addRr(0n, 8n), movRr(4n, 5n), pop(5n), ret());
}

/**
 * ---- Authenticated, loopback-by-default TCP actor transport (security hardening) ----
 * rt_nsec_env_get: rdi = NUL-terminated "NAME=" key, rsi = key length
 *   -> rax = pointer to the value inside the process envp (0 if absent), rdx = value length.
 * Clobbers rcx, r8-r11. First match wins (getenv semantics). Used for ALIEN_NODE_COOKIE / ALIEN_NODE_BIND.
 */
export function xaRtActEmitNetEnvOnto(acc: unknown): unknown {
  return xaSysEmitGroup("nsec-env", acc);
}

/**
 * rt_nsec_cookie: -> rax = pointer to the ALIEN_NODE_COOKIE value, rdx = its length; rax = 0 if the
 *   variable is missing or its length is outside 16..256 bytes. Clobbers rcx, rdi, rsi, r8-r11.
 * rt_nsec_cookie_req: same, but raises a Lisp error (rt_fatal) when no valid cookie is configured.
 * rt_nsec_bind_addr: -> rax = IPv4 bind address (network order, as a little-endian dword) for node-listen:
 *   127.0.0.1 unless the ALIEN_NODE_BIND opt-in env var holds a valid dotted-quad (raises an error otherwise).
 */
export function xaRtActEmitNetCookieOnto(acc: unknown): unknown {
  return xaSysEmitGroup("nsec-cookie", acc);
}

/** Inline call used at the top of node-listen / node-connect: raise a Lisp error unless ALIEN_NODE_COOKIE is valid. */
export function xaRtActEmitNetCookieReqOnto(acc: unknown): unknown {
  return xaAsm(acc, call("rt_nsec_cookie_req"));
}

/**
 * node-listen: resolve the bind address up front (127.0.0.1 unless the ALIEN_NODE_BIND opt-in is set; an invalid
 * value raises before any socket exists, so no fd can leak) and keep it in [rbp-104].
 */
export function xaRtActEmitNlBindChkOnto(acc: unknown): unknown {
  const buf = xaAsm(acc, call("rt_nsec_bind_addr"));
  return xaAsm(buf, movMr(5n, -104n, 0n));
}

/** node-listen: patch the resolved sin_addr into the sockaddr_in at [rbp-96] (bytes 4..7). */
export function xaRtActEmitNlBindOnto(acc: unknown): unknown {
  return xaAsm(acc, movRm(0n, 5n, -104n), shlRi(0n, 32n), movRm(2n, 5n, -96n), orRr(2n, 0n), movMr(5n, -96n, 2n));
}

/**
 * Connection thread entry: run the mutual challenge-response handshake (rt_nsec_server_hs) BEFORE any frame is parsed
 * or any message memory is allocated; drop the connection (rt_tcl_nodec) unless it returns 1.  When the authenticated-connection
 * budget (rt_tcp_conn_cnt >= 128) is already exhausted the connection is rejected BEFORE the greeting is sent (the connector sees
 * a clean EOF -> "listener at capacity").  rt_nsec_server_hs itself releases the slot and reserves the budget atomically before
 * replying, so on success (rax=1) both are already done and rt_tcl_exit later returns the budget.
 */
export function xaRtActEmitTclHandshakeOnto(acc: unknown): unknown {
  return xaAsm(acc, leaRip(8n, "rt_tcp_conn_cnt"), movRm(0n, 8n, 0n), cmpRi(0n, 128n), jcc("ae", "rt_tcl_hsrej"), movRr(7n, 14n), call("rt_nsec_server_hs"), movRr(3n, 0n), cmpRi(0n, 1n), jcc("e", "rt_tcl_hsok"), label("rt_tcl_hsrej"), movRr(7n, 14n), call("rt_hs_rel"), jmp("rt_tcl_nodec"), label("rt_tcl_hsok"), call("rt_cpend_claim"), movMr(4n, 32n, 0n), movRi(0n, 0n), movMr(4n, 40n, 0n), movRi(0n, 1n), movMr(4n, 48n, 0n));
}

/**
 * Pre-auth handshake slots (rt_hs_slots, 32 qwords).  Slot value v = fd+1 (so fd 0 is representable and 0 is the only free marker):
 *   0        free
 *   v        handshaking (owned by the connection thread of fd)
 *   v|2^40   eviction in progress: an evictor CAS'd v -> v|E and is about to call shutdown(fd)
 *   v|2^41   evicted: shutdown(fd) is done; the victim may now clear the slot and close fd
 * Every transition is a CAS (or an xchg that only the unique owner of that state may perform).
 * The accept thread registers every new connection (rt_hs_reg(rdi=fd) -> rax=1/0, CAS 0 -> v); when all 32 slots are busy it
 * evicts a handshaking peer round-robin (CAS v -> v|E, shutdown(fd), CAS v|E -> v|D, wait for the victim to clear the slot,
 * CAS 0 -> its own v, restarting the registration if another registrar won the freed slot), so idle unauthenticated
 * sockets can never starve a legitimate connector and never consume the authenticated-connection budget (rt_tcp_conn_cnt).
 * Eviction/fd-reuse race: the victim thread never closes fd until rt_hs_rel has cleared its slot, and rt_hs_rel on seeing
 * v|E spin-yields until the evictor has published v|D (i.e. until after shutdown(fd) returned); so the evictor's shutdown
 * always hits the victim's still-open socket and can never hit a recycled fd number.
 * rt_hs_rel(rdi=fd) -> rax=1 iff the slot was released un-evicted (CAS v -> 0), 0 if it was evicted (slot is cleared) or absent.
 * The server handshake releases the slot with this CAS BEFORE it sends the server MAC, so a peer that has seen success can
 * no longer be evicted, and an evicted peer never sees success.
 */
export function xaRtActEmitHsSlotsOnto(acc: unknown): unknown {
  return xaSysEmitGroup("hs-slots", acc);
}

/** Emit the Alien-S hs-rel group releasing or completing eviction on a pre-auth TCP handshake slot. */
export function xaRtActEmitHsRelOnto(acc: unknown): unknown {
  return xaSysEmitGroup("hs-rel", acc);
}

/**
 * node-connect: right after connect() succeeds run the mutual handshake (rt_nsec_client_hs: verify the listener before
 * anything else is sent); on failure close the socket and raise a Lisp error, so no frame ever reaches an unauthenticated peer.
 */
export function xaRtActEmitNcoHandshakeOnto(acc: unknown): unknown {
  return xaAsm(acc, movRm(7n, 5n, -72n), call("rt_nsec_client_hs"), cmpRi(0n, 1n), jcc("e", "rt_nsec_nco_ok"), movRr(9n, 0n), movRm(7n, 5n, -72n), movRi(0n, 3n), syscall(), leaRip(7n, "rt_nsec_msg_auth"), leaRip(8n, "rt_nsec_msg_cap"), cmpRi(9n, 2n), cmovcc("e", 7n, 8n), leaRip(8n, "rt_nsec_msg_to"), cmpRi(9n, 3n), cmovcc("e", 7n, 8n), leaRip(8n, "rt_nsec_msg_sh"), cmpRi(9n, 4n), cmovcc("e", 7n, 8n), leaRip(8n, "rt_nsec_msg_rst"), cmpRi(9n, 5n), cmovcc("e", 7n, 8n), jmp("rt_fatal"), label("rt_nsec_nco_ok"));
}

/** Emit a list of 64-bit integer literals as consecutive .data quad words. */
export function xaRtActEmitQuadsOnto(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else {
    return xaRtActEmitQuadsOnto(tail(xs), xaAsm(acc, quadData(head(xs))));
  }
}

/** Pack an even-length list of 32-bit unsigned constants into little-endian 64-bit .data quad words. */
export function xaRtActEmitU32sOnto(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else {
    const w0 = head(xs);
    const w1 = nth(1n, xs);
    const q = ((w1 * 4294967296n) + w0);
    return xaRtActEmitU32sOnto(tail(tail(xs)), xaAsm(acc, quadData(q)));
  }
}

/** Return the 64 FIPS 180-4 SHA-256 round constants K[0..63]. */
export function xaRtActShaKList(): unknown {
  return [1116352408n, 1899447441n, 3049323471n, 3921009573n, 961987163n, 1508970993n, 2453635748n, 2870763221n, 3624381080n, 310598401n, 607225278n, 1426881987n, 1925078388n, 2162078206n, 2614888103n, 3248222580n, 3835390401n, 4022224774n, 264347078n, 604807628n, 770255983n, 1249150122n, 1555081692n, 1996064986n, 2554220882n, 2821834349n, 2952996808n, 3210313671n, 3336571891n, 3584528711n, 113926993n, 338241895n, 666307205n, 773529912n, 1294757372n, 1396182291n, 1695183700n, 1986661051n, 2177026350n, 2456956037n, 2730485921n, 2820302411n, 3259730800n, 3345764771n, 3516065817n, 3600352804n, 4094571909n, 275423344n, 430227734n, 506948616n, 659060556n, 883997877n, 958139571n, 1322822218n, 1537002063n, 1747873779n, 1955562222n, 2024104815n, 2227730452n, 2361852424n, 2428436474n, 2756734187n, 3204031479n, 3329325298n];
}

/** Return the 8 FIPS 180-4 SHA-256 initial hash state words H0[0..7]. */
export function xaRtActShaH0List(): unknown {
  return [1779033703n, 3144134277n, 1013904242n, 2773480762n, 1359893119n, 2600822924n, 528734635n, 1541459225n];
}

/**
 * Data for the mutual challenge-response handshake and SHA-256: protocol magic/version, MAC direction labels,
 * error strings, the FIPS 180-4 round constants K[0..63] and initial hash H0[0..7] (32-bit values in qword slots).
 */
export function xaRtActEmitNetDataOnto(acc: unknown): unknown {
  return xaAsm(acc, xaRtDataQ("rt_remote_pend", 0n), xaRtDataQ("rt_xf_blk_lock", 0n), xaRtDataQ("rt_xf_blk_head", 0n), xaRtDataQ("rt_xf_blk_cnt", 0n), xaRtDataCstr("rt_msg_pid_range", "make-pid expects node and local ids in 0..4294967295\n"), xaRtDataCstr("rt_nsec_magic", "ALNODE02"), xaRtDataCstr("rt_nsec_lbl_c", "ALNODE-C"), xaRtDataCstr("rt_nsec_lbl_s", "ALNODE-S"), xaRtDataCstr("rt_nsec_ck_key", "ALIEN_NODE_COOKIE="), xaRtDataCstr("rt_nsec_bind_key", "ALIEN_NODE_BIND="), xaRtDataCstr("rt_nsec_msg_ck", "node-listen/node-connect require env ALIEN_NODE_COOKIE (shared secret, 16..256 bytes)\n"), xaRtDataCstr("rt_nsec_msg_bind", "ALIEN_NODE_BIND must be a dotted-quad IPv4 address (node-listen binds 127.0.0.1 by default)\n"), xaRtDataCstr("rt_nsec_msg_cap", "node-connect: listener closed or refused the connection (listener at capacity, or not an Alien node); retry later\n"), xaRtDataCstr("rt_nsec_msg_to", "node-connect: timed out waiting for the listener's handshake greeting (not an Alien node, or listener overloaded)\n"), xaRtDataCstr("rt_nsec_msg_sh", "node-connect: truncated handshake greeting (listener closed the connection or timed out mid-greeting; not an Alien node?)\n"), xaRtDataCstr("rt_nsec_msg_rst", "node-connect: network error while reading the listener's handshake greeting (connection reset)\n"), xaRtDataCstr("rt_nsec_msg_auth", "node-connect: peer failed ALIEN_NODE_COOKIE authentication (wrong cookie, not an Alien node, or handshake timeout)\n"), xaRtDataBclo("rt_clo_sha256", "rt_b_sha256", 1n), xaRtDataBclo("rt_clo_hmac_sha256", "rt_b_hmac_sha256", 2n), label("rt_nsec_sha_h0"), xaRtActEmitQuadsOnto(xaRtActShaH0List()), label("rt_nsec_sha_k"), xaRtActEmitQuadsOnto(xaRtActShaKList()), align8(), label("rt_nsec_shani_shuf"), xaRtActEmitU32sOnto([66051n, 67438087n, 134810123n, 202182159n]), label("rt_nsec_sha_k32"), xaRtActEmitU32sOnto(xaRtActShaKList()));
}

/**
 * SHA-256 (FIPS 180-4) on 32-bit words kept zero-extended in 64-bit registers; no rotate op exists so ror = shr|shl+mask.
 * ctx = state[8 qwords] | block[64] | u64 total length | u64 buffered bytes (144 bytes, caller-provided).
 * rt_nsec_sha_init(rdi=ctx) / rt_nsec_sha_update(rdi=ctx, rsi=ptr, rdx=len) / rt_nsec_sha_final(rdi=ctx, rsi=out32)
 * / rt_nsec_sha_block(rdi=ctx, rsi=block64). Leaf-style: clobber only rax rcx rdx rsi rdi r8-r11, use the stack.
 * rt_nsec_sha_block: one SHA-256 compression (message schedule + 64 rounds), W[64] and working vars on the stack.
 * (xa-rt-act-emit-sha-block-onto continued, part 2)
 * (xa-rt-act-emit-sha-block-onto continued, part 3)
 * rt_nsec_sha_update: incremental absorb with 64-byte block buffering.
 * rt_nsec_sha_final: padding (0x80, zeros, 64-bit big-endian bit length) and big-endian digest output.
 * rt_nsec_hmac(rdi=key, rsi=keylen, rdx=msg, rcx=msglen, r8=out32): HMAC-SHA256 (RFC 2104); keys longer than the 64-byte block
 * are hashed first. rt_nsec_ct_eq(rdi=a, rsi=b, rdx=len) -> rax=1 iff equal, branch-free over all bytes (constant time).
 * (xa-rt-act-emit-hmac-onto continued, part 2)
 * rt_nsec_ct_eq: constant-time equality (XOR/OR accumulator over the full length).
 * rt_nsec_mac(rdi=&label8, rsi=&N1(32), rdx=&N2(32), rcx=out32) -> rax=1/0: out = HMAC-SHA256(ALIEN_NODE_COOKIE, label || N1 || N2).
 */
export function xaRtActEmitMacOnto(acc: unknown): unknown {
  return xaSysEmitGroup("nsec-mac", acc);
}

/**
 * rt_nsec_server_hs(rdi=fd) -> rax=1/0. Listener side of the mutual handshake (cookie never sent):
 *   S->C: "ALNODE02" | Ns(32, getrandom)        C->S: Nc(32, getrandom) | HMAC(cookie, "ALNODE-C" | Ns | Nc)
 *   S verifies in constant time, then S->C: HMAC(cookie, "ALNODE-S" | Nc | Ns).  SO_RCVTIMEO 5 s on handshake, restored to 30 s on success.
 */
export function xaRtActEmitServerHsOnto(acc: unknown): unknown {
  return xaSysEmitGroup("nsec-server-hs", acc);
}

/**
 * rt_nsec_client_hs(rdi=fd) -> rax=1/0. Connector side: verifies the listener's HMAC(cookie, "ALNODE-S" | Nc | Ns)
 * in constant time BEFORE returning success, so a fake listener learns nothing usable and cannot be mistaken for a peer.
 */
export function xaRtActEmitClientHsOnto(acc: unknown): unknown {
  return xaSysEmitGroup("nsec-client-hs", acc);
}

/**
 * Builtins (sha256 str) and (hmac-sha256 key msg): 32-byte raw digest as an immutable string (no capability required).
 * Inside xa-jit-sandbox (gs:320 == 2) they charge step fuel of 1 + len/64 (one unit per SHA-256 block) so hashing cannot hide CPU time.
 * (xa-rt-act-emit-sha-builtins-onto continued, part 2)
 * Emit one 4-round Intel SHA-NI group g (0..15) with interleaved message schedule expansion.
 * Expects rsi=block64, r8=&K32[0], xmm1=STATE0[A,B,E,F], xmm2=STATE1[C,D,G,H], xmm8=SHUF_MASK.
 */
export function xaRtActEmitShaniGroupOnto(g: unknown, acc: unknown): unknown {
  const m0 = (3n + (g & 3n));
  const m1 = (3n + ((g + 1n) & 3n));
  const m3 = (3n + ((g + 3n) & 3n));
  const koff = (g * 16n);
  const a1 = ((g < 4n) ? xaAsm(acc, movdquXm(m0, 6n, koff), pshufbXx(m0, 8n)) : acc);
  const a2 = xaAsm(a1, movdquXm(0n, 8n, koff), padddXx(0n, m0), sha256rnds2Xx(2n, 1n));
  const a3 = (((g >= 3n) && (g <= 14n)) ? xaAsm(a2, movdqaXx(7n, m0), palignrXxi(7n, m3, 4n), padddXx(m1, 7n), sha256msg2Xx(m1, m0)) : a2);
  const a4 = xaAsm(a3, pshufdXxi(0n, 0n, 14n), sha256rnds2Xx(1n, 2n));
  if (((g >= 1n) && (g <= 12n))) {
    return xaAsm(a4, sha256msg1Xx(m3, m0));
  } else {
    return a4;
  }
}

/** Tail-recursively emit all 16 4-round SHA-NI groups (rounds 0..63). */
export function xaRtActEmitShaniGroupsLoop(g: unknown, acc: unknown): unknown {
  if ((g >= 16n)) {
    return acc;
  } else {
    return xaRtActEmitShaniGroupsLoop((g + 1n), xaRtActEmitShaniGroupOnto(g, acc));
  }
}

/**
 * Emit the shared 64-round SHA-NI block compression core (saves initial STATE0/STATE1 in xmm9/xmm10 and adds back).
 * Preserves all GPRs and xmm8; clobbers xmm0, xmm3..7, xmm9..10 and updates xmm1/xmm2 in place.
 */
export function xaRtActEmitShani64roundsOnto(acc: unknown): unknown {
  const __th_1 = xaAsm(acc, movdqaXx(9n, 1n), movdqaXx(10n, 2n));
  const __th_2 = xaRtActEmitShaniGroupsLoop(0n, __th_1);
  const __th_3 = xaOp2("paddd-xx", 1n, 9n, __th_2);
  return xaOp2("paddd-xx", 2n, 10n, __th_3);
}

/**
 * Emit legacy rt_nsec_sha_block(rdi=ctx, rsi=block64): CPUID-gated SHA-NI fast path with scalar fallback.
 * Frameless leaf: clobbers only rax, rcx, r8, and xmm0..xmm10; preserves all callee-saved registers.
 */
export function xaRtActEmitShaniBlockOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_nsec_sha_block"), movRrip(0n, "rt_has_sha_ni"), cmpRi(0n, 0n), jcc("e", "rt_nsec_sha_block_scalar"), movdquXm(4n, 7n, 0n), movdquXm(5n, 7n, 16n), movdquXm(6n, 7n, 32n), movdquXm(7n, 7n, 48n), pshufdXxi(4n, 4n, 32n), pshufdXxi(6n, 6n, 32n), movdqaXx(1n, 6n), punpckhqdqXx(1n, 4n), pshufdXxi(5n, 5n, 32n), pshufdXxi(7n, 7n, 32n), movdqaXx(2n, 7n), punpckhqdqXx(2n, 5n), leaRip(8n, "rt_nsec_shani_shuf"), movdquXm(8n, 8n, 0n), leaRip(8n, "rt_nsec_sha_k32"), xaRtActEmitShani64roundsOnto, movqRx(0n, 1n), movRr(1n, 0n), shrRi(1n, 32n), movRr32(0n, 0n), movMr(7n, 32n, 1n), movMr(7n, 40n, 0n), pshufdXxi(1n, 1n, 14n), movqRx(0n, 1n), movRr(1n, 0n), shrRi(1n, 32n), movRr32(0n, 0n), movMr(7n, 0n, 1n), movMr(7n, 8n, 0n), movqRx(0n, 2n), movRr(1n, 0n), shrRi(1n, 32n), movRr32(0n, 0n), movMr(7n, 48n, 1n), movMr(7n, 56n, 0n), pshufdXxi(2n, 2n, 14n), movqRx(0n, 2n), movRr(1n, 0n), shrRi(1n, 32n), movRr32(0n, 0n), movMr(7n, 16n, 1n), movMr(7n, 24n, 0n), ret());
}

/** Emit all Alien-S cryptographic and handshake groups (SHA-256, HMAC-SHA256, server/client handshakes, handshake slots, builtins). */
export function xaRtActEmitNetCryptoOnto(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaRtActEmitShaniBlockOnto(__th_1);
  const __th_3 = xaSysEmitGroup("sha-core", __th_2);
  const __th_4 = xaRtActEmitMacOnto(__th_3);
  const __th_5 = xaRtActEmitServerHsOnto(__th_4);
  const __th_6 = xaRtActEmitClientHsOnto(__th_5);
  const __th_7 = xaRtActEmitHsSlotsOnto(__th_6);
  const __th_8 = xaRtActEmitHsRelOnto(__th_7);
  return xaSysEmitGroup("sha-builtins", __th_8);
}

/** Emit rt_b_node_listen: require cookie/bind address, open SO_REUSEADDR TCP listener, and clone the accept thread. */
export function xaRtActEmitNodeListenOnto(acc: unknown): unknown {
  return xaAsm(acc, xaRtActEmitSbNospawnOnto("rt_b_node_listen"), testRi(7n, 7n), jcc("ne", "rt_act_err_not_num"), testRi(6n, 7n), jcc("ne", "rt_act_err_not_num"), sarRi(7n, 3n), cmpRi(7n, 0n), jcc("l", "rt_act_err_oob"), sarRi(6n, 3n), cmpRi(6n, 0n), jcc("l", "rt_act_err_oob"), cmpRi(6n, 65535n), jcc("g", "rt_act_err_oob"), xaRtProWith(3n, 80n), movMr(5n, -40n, 7n), movMr(5n, -48n, 6n), xaRtActEmitNetCookieReqOnto, xaRtActEmitNlBindChkOnto, call("rt_enter_multicore"), call("rt_actor_ensure_self"), movRm(0n, 5n, -40n), movRipr("rt_node_id", 0n), movRm(1n, 5n, -48n), movRipr("rt_listen_port", 1n), shlRi(0n, 32n), movRgs(2n, 8n), movRr32(2n, 2n), orRr(0n, 2n), movGsr(8n, 0n), movRi(0n, 41n), movRi(7n, 2n), movRi(6n, 524289n), movRi(2n, 0n), syscall(), cmpRi(0n, 0n), jcc("l", "rt_act_err_net"), movMr(5n, -56n, 0n), movRi(1n, 1n), movMr(5n, -72n, 1n), movRr(7n, 0n), movRi(6n, 1n), movRi(2n, 2n), leaRm(10n, 5n, -72n), movRi(8n, 4n), movRi(0n, 54n), syscall(), movRi(0n, 0n), movMr(5n, -96n, 0n), movMr(5n, -88n, 0n), movRi(0n, 2n), movMr8(5n, -96n, 0n), movRm(1n, 5n, -48n), movRr(2n, 1n), shrRi(2n, 8n), movMr8(5n, -94n, 2n), movMr8(5n, -93n, 1n), xaRtActEmitNlBindOnto, movRm(7n, 5n, -56n), leaRm(6n, 5n, -96n), movRi(2n, 16n), movRi(0n, 49n), syscall(), cmpRi(0n, 0n), jcc("l", "rt_nli_fail"), movRm(7n, 5n, -56n), movRi(6n, 64n), movRi(0n, 50n), syscall(), cmpRi(0n, 0n), jcc("l", "rt_nli_fail"), movRm(0n, 5n, -56n), movRipr("rt_listen_fd", 0n), movRi(0n, 9n), movRi(7n, 0n), movRi(6n, xaRtTlsSize()), movRi(2n, 3n), movRi(10n, 34n), movRi(8n, -1n), movRi(9n, 0n), syscall(), cmpRi(0n, 0n), jcc("l", "rt_act_err_clone"), movMr(5n, -64n, 0n), movRr(6n, 0n), addRi(6n, 65520n), movRm(1n, 5n, -56n), movMr(6n, 0n, 1n), movMr(6n, 8n, 0n), movRi(0n, 56n), movRi(7n, 69376n), movRi(2n, 0n), movRi(10n, 0n), movRi(8n, 0n), syscall(), cmpRi(0n, 0n), jcc("e", "rt_tcp_accept_loop"), jcc("l", "rt_act_err_clone"), movRrip(0n, "rt_val_t"), xaRtEpiOnto, label("rt_nli_fail"), movRm(7n, 5n, -56n), movRi(0n, 3n), syscall(), jmp("rt_act_err_net"));
}

/** Emit rt_tcp_accept_loop and rt_tcp_conn_loop: per-connection mutual handshake, backpressure, validation, and local delivery. */
export function xaRtActEmitTcpWorkersOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_tcp_accept_loop"), movRm(14n, 4n, 0n), movRm(15n, 4n, 8n), xaRtActEmitSetPrivGsOnto(16n), label("rt_tal_loop"), movRr(7n, 14n), movRi(6n, 0n), movRi(2n, 0n), xaRtActEmitAccept4Onto, syscall(), cmpRi(0n, -4n), jcc("e", "rt_tal_loop"), cmpRi(0n, 0n), jcc("l", "rt_tal_err"), xaRtActEmitTalCapOnto, movRi(1n, 1n), movMr(4n, 0n, 1n), movRr(7n, 3n), movRi(6n, 6n), movRi(2n, 1n), movRr(10n, 4n), movRi(8n, 4n), movRi(0n, 54n), syscall(), xaRtActEmitTalRcvtimeoOnto, movRi(0n, 9n), movRi(7n, 0n), movRi(6n, xaRtTlsSize()), movRi(2n, 3n), movRi(10n, 34n), movRi(8n, -1n), movRi(9n, 0n), syscall(), cmpRi(0n, 0n), jcc("l", "rt_tal_clfd"), movRr(6n, 0n), addRi(6n, 65520n), movMr(6n, 0n, 3n), movMr(6n, 8n, 0n), movMr(4n, 8n, 0n), movRi(0n, 56n), movRi(7n, 69376n), movRi(2n, 0n), movRi(10n, 0n), movRi(8n, 0n), syscall(), cmpRi(0n, 0n), jcc("e", "rt_tcp_conn_loop"), jcc("ge", "rt_tal_loop"), movRm(7n, 4n, 8n), movRi(6n, xaRtTlsSize()), movRi(0n, 11n), syscall(), xaRtActEmitTalClfdDecOnto, movRr(7n, 3n), movRi(0n, 3n), syscall(), jmp("rt_tal_loop"), xaRtActEmitTalErrOnto, label("rt_tal_exit"), movRr(7n, 15n), movRi(6n, xaRtTlsSize()), movRi(0n, 11n), syscall(), movRi(0n, 60n), movRi(7n, 0n), syscall(), label("rt_tcp_conn_loop"), movRm(14n, 4n, 0n), movRm(15n, 4n, 8n), xaRtActEmitSetPrivGsOnto(64n), xaRtActEmitTclHandshakeOnto, label("rt_tcl_loop"), movRr(7n, 14n), movRr(6n, 4n), movRi(2n, 12n), call("rt_read_exact"), cmpRi(0n, 0n), jcc("e", "rt_tcl_exit"), movRi(1n, 0n), xaRtActEmitTclLenCapOnto, movRm(2n, 4n, 4n), movMr(4n, 24n, 2n), movRr(7n, 3n), xaRtActEmitTclMsgAllocOnto, movMr(4n, 16n, 0n), xaRtActEmitTclMarkRemOnto, cmpRi(3n, 0n), jcc("le", "rt_tcl_deliver"), movRr(7n, 14n), leaRm(6n, 0n, 24n), movRr(2n, 3n), call("rt_read_exact"), cmpRi(0n, 0n), jcc("ne", "rt_tcl_deliver"), movRm(7n, 4n, 16n), call("rt_msg_free"), jmp("rt_tcl_exit"), xaRtActEmitTclValCallOnto, movRm(8n, 4n, 24n), movRr(9n, 8n), shrRi(9n, 32n), movRrip(10n, "rt_node_id"), cmpRr(9n, 10n), jcc("ne", "rt_tcl_drop"), movRr32(7n, 8n), call("rt_actor_lookup"), cmpRi(0n, 0n), jcc("e", "rt_tcl_drop"), movRm(1n, 0n, 40n), cmpRi(1n, 0n), jcc("e", "rt_tcl_drop"), movRr(7n, 0n), movRm(6n, 4n, 16n), xaRtActEmitSendSafeOnto("rt_tcl_drop"), jmp("rt_tcl_loop"), label("rt_tcl_drop"), movRm(7n, 4n, 16n), call("rt_msg_free"), jmp("rt_tcl_loop"), xaRtActEmitTclBadpktOnto, movRr(7n, 14n), movRi(0n, 3n), syscall(), movRr(7n, 15n), movRi(6n, xaRtTlsSize()), movRi(0n, 11n), syscall(), movRi(0n, 60n), movRi(7n, 0n), syscall(), xaRtActEmitTvPrimOnto);
}

/** Emit rt_b_node_connect: connect TCP_NODELAY socket, authenticate peer via client handshake, and publish/update peer table. */
export function xaRtActEmitNodeConnectOnto(acc: unknown): unknown {
  return xaAsm(acc, xaRtActEmitSbNospawnOnto("rt_b_node_connect"), testRi(7n, 7n), jcc("ne", "rt_act_err_not_num"), testRi(2n, 7n), jcc("ne", "rt_act_err_not_num"), movRr(0n, 6n), andRi(0n, 7n), cmpRi(0n, 2n), jcc("ne", "rt_act_err_not_str"), sarRi(7n, 3n), cmpRi(7n, 0n), jcc("l", "rt_act_err_oob"), sarRi(2n, 3n), cmpRi(2n, 1n), jcc("l", "rt_act_err_oob"), cmpRi(2n, 65535n), jcc("g", "rt_act_err_oob"), xaRtProWith(4n, 80n), movMr(5n, -40n, 6n), movMr(5n, -48n, 7n), movMr(5n, -56n, 2n), xaRtActEmitNetCookieReqOnto, call("rt_enter_multicore"), call("rt_actor_ensure_self"), movRm(8n, 5n, -40n), leaRm(7n, 8n, 14n), movRm(6n, 8n, 6n), call("rt_parse_ipv4"), cmpRi(0n, 0n), jcc("l", "rt_act_err_net"), movMr(5n, -64n, 0n), movRi(0n, 41n), movRi(7n, 2n), movRi(6n, 524289n), movRi(2n, 0n), syscall(), cmpRi(0n, 0n), jcc("l", "rt_act_err_net"), movMr(5n, -72n, 0n), movRi(1n, 1n), movMr(5n, -80n, 1n), movRr(7n, 0n), movRi(6n, 6n), movRi(2n, 1n), leaRm(10n, 5n, -80n), movRi(8n, 4n), movRi(0n, 54n), syscall(), movRi(0n, 0n), movMr(5n, -104n, 0n), movMr(5n, -96n, 0n), movRi(0n, 2n), movMr8(5n, -104n, 0n), movRm(1n, 5n, -56n), movRr(2n, 1n), shrRi(2n, 8n), movMr8(5n, -102n, 2n), movMr8(5n, -101n, 1n), movRm(1n, 5n, -64n), leaRm(8n, 5n, -100n), movRi(9n, 0n), movXr32(8n, 9n, 1n), label("rt_nco_conn"), movRm(7n, 5n, -72n), leaRm(6n, 5n, -104n), movRi(2n, 16n), movRi(0n, 42n), syscall(), cmpRi(0n, -4n), jcc("e", "rt_nco_conn"), cmpRi(0n, 0n), jcc("l", "rt_nco_fail"), xaRtActEmitNcoHandshakeOnto, leaRip(7n, "rt_peer_lock"), call("rt_act_spin_lock"), movRm(10n, 5n, -48n), movRr(1n, 10n), andRi(1n, 255n), leaRip(8n, "xa_bss_base"), addRi(8n, 44032n), movRx64(0n, 8n, 1n), label("rt_nco_find"), cmpRi(0n, 0n), jcc("e", "rt_nco_new"), movRm(2n, 0n, 0n), cmpRr(2n, 10n), jcc("e", "rt_nco_upd"), movRm(0n, 0n, 24n), jmp("rt_nco_find"), label("rt_nco_upd"), xaRtActEmitNcoUpdLockOnto, movRm(2n, 5n, -72n), movMr(0n, 8n, 2n), cmpRi(11n, 0n), jcc("l", "rt_nco_upd_unlk"), movRr(7n, 11n), movRi(0n, 3n), syscall(), xaRtActEmitNcoUpdUnlkOnto, xaRtActEmitNcoNewAllocOnto, movRm(10n, 5n, -48n), movMr(0n, 0n, 10n), movRm(2n, 5n, -72n), movMr(0n, 8n, 2n), movRi(2n, 0n), movMr(0n, 16n, 2n), movRr(1n, 10n), andRi(1n, 255n), leaRip(8n, "xa_bss_base"), addRi(8n, 44032n), movRx64(2n, 8n, 1n), movMr(0n, 24n, 2n), movXr64(8n, 1n, 0n), leaRip(7n, "rt_peer_lock"), call("rt_act_spin_unlock"), label("rt_nco_ok"), movRrip(0n, "rt_val_t"), xaRtEpiOnto, label("rt_nco_fail"), movRm(7n, 5n, -72n), movRi(0n, 3n), syscall(), jmp("rt_act_err_net"));
}

/** Emit rt_pool_ensure_init: lazily spawn 1..7 thread-pool workers with guarded 2 MiB stacks under double-checked pool lock. */
export function xaRtActEmitPoolInitOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_pool_ensure_init"), leaRip(8n, "xa_bss_base"), addRi(8n, 46592n), movRm(0n, 8n, 8n), cmpRi(0n, 0n), jcc("ne", "rt_pei_fastret"), xaRtProWith(3n, 176n), leaRip(8n, "xa_bss_base"), addRi(8n, 46592n), movMr(5n, -40n, 8n), leaRm(7n, 8n, 0n), call("rt_act_spin_lock"), movRm(8n, 5n, -40n), movRm(0n, 8n, 8n), cmpRi(0n, 0n), jcc("ne", "rt_pei_unlock"), xaRtActEmitPeiNcpuOnto, movRi(0n, 0n), movMr(5n, -48n, 0n), label("rt_pei_sloop"), movRm(9n, 5n, -48n), movRm(10n, 5n, -64n), cmpRr(9n, 10n), jcc("ae", "rt_pei_sdone"), movRi(0n, 9n), movRi(7n, 0n), movRi(6n, 2097152n), movRi(2n, 3n), movRi(10n, 34n), movRi(8n, -1n), movRi(9n, 0n), syscall(), cmpRi(0n, 0n), jcc("l", "rt_pei_err_unlk"), xaRtActEmitPeiSaveStkOnto, addRi(6n, 2097136n), movRi(0n, 56n), movRi(7n, 69376n), movRi(2n, 0n), movRi(10n, 0n), movRi(8n, 0n), syscall(), cmpRi(0n, 0n), jcc("e", "rt_pool_worker_entry"), jcc("l", "rt_pei_err_unmap"), movRm(9n, 5n, -48n), addRi(9n, 1n), movMr(5n, -48n, 9n), jmp("rt_pei_sloop"), label("rt_pei_sdone"), movRm(8n, 5n, -40n), movRi(0n, 1n), movMr(8n, 8n, 0n), label("rt_pei_unlock"), movRm(8n, 5n, -40n), leaRm(7n, 8n, 0n), call("rt_act_spin_unlock"), xaRtEpiOnto, label("rt_pei_fastret"), xaRtActEmitPeiErrsOnto);
}

/** Emit local-only closure wire encoder (opcode 20, requires local flag bit 1) serializing code ptr, arity, self, and env. */
export function xaRtActEmitMsgLocalExtOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_mev_clo"), movRm(1n, 7n, 24n), testRi(1n, 2n), jcc("e", "rt_act_err_msg"), push(5n), movRr(5n, 4n), subRi(4n, 32n), movMr(5n, -8n, 7n), movMr(5n, -16n, 6n), movRm(1n, 6n, 20n), movMr(5n, -24n, 1n), movRi(1n, 0n), movMr(5n, -32n, 1n), movRi(6n, 20n), call("rt_menc_u8"), movRm(7n, 5n, -8n), movRm(8n, 5n, -16n), movRm(6n, 8n, 4n), call("rt_menc_u64"), movRm(7n, 5n, -8n), movRm(8n, 5n, -16n), movRm(6n, 8n, 12n), call("rt_menc_u64"), movRm(7n, 5n, -8n), movRm(6n, 5n, -24n), call("rt_menc_u32"), movRm(7n, 5n, -8n), movRm(8n, 5n, -16n), movRm(6n, 8n, 28n), call("rt_menc_val"), xaRtActEmitMsgLocalExt2Onto);
}

/** Finish local closure env loop and emit local future encoder (opcode 19, marking block shared to prevent premature free). */
export function xaRtActEmitMsgLocalExt2Onto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_mevcl_loop"), movRm(1n, 5n, -32n), movRm(2n, 5n, -24n), cmpRr(1n, 2n), jcc("ae", "rt_mevcl_done"), movRm(8n, 5n, -16n), leaRm(8n, 8n, 36n), movRx64(6n, 8n, 1n), addRi(1n, 1n), movMr(5n, -32n, 1n), movRm(7n, 5n, -8n), call("rt_menc_val"), jmp("rt_mevcl_loop"), label("rt_mevcl_done"), movRr(4n, 5n), pop(5n), ret(), label("rt_mev_future"), movRm(1n, 7n, 24n), testRi(1n, 2n), jcc("e", "rt_act_err_msg"), movRm(1n, 6n, 11n), cmpRi(1n, 1n), jcc("be", "rt_mevf_noblk"), movRi(2n, 1n), movMr(1n, 56n, 2n), label("rt_mevf_noblk"), push(5n), movRr(5n, 4n), subRi(4n, 16n), movMr(5n, -8n, 7n), movMr(5n, -16n, 6n), movRi(6n, 19n), call("rt_menc_u8"), movRm(7n, 5n, -8n), movRm(8n, 5n, -16n), movRm(6n, 8n, 11n), call("rt_menc_u64"), movRm(7n, 5n, -8n), movRm(8n, 5n, -16n), movRm(6n, 8n, 3n), movRr(4n, 5n), pop(5n), jmp("rt_menc_val"));
}

/** Emit local-only rt_mdec_future (opcode 19, rejected on remote wire) reconstructing a tag-5 future wrapper object. */
export function xaRtActEmitMdecLocalExtOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_mdec_future"), movRgs(0n, 65512n), cmpRi(0n, 0n), jcc("ne", "rt_act_err_msg"), leaRm(10n, 8n, 8n), cmpRr(10n, 9n), jcc("a", "rt_act_err_msg"), movRm(2n, 8n, 0n), movMr(7n, 0n, 10n), xaRtActEmitMdecProIncOnto(4n, 24n), movMr(5n, -48n, 7n), movMr(5n, -56n, 2n), call("rt_mdec_val"), movMr(5n, -40n, 0n), movRi(7n, 24n), call("rt_alloc"), movMr(5n, -64n, 0n), movRi(1n, 6320n), movMr(0n, 0n, 1n), movRm(1n, 5n, -56n), movMr(0n, 16n, 1n), leaRm(7n, 0n, 8n), movRm(6n, 5n, -40n), call("rt_rem_slot"), movRm(0n, 5n, -64n), addRi(0n, 5n), xaRtActEmitMdecEpiDecOnto("rt_mdf_d0"), xaRtActEmitMdecCloOnto);
}

/** Emit local-only rt_mdec_clo (opcode 20, rejected on remote wire) allocating a closure and restoring its self-slot. */
export function xaRtActEmitMdecCloOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_mdec_clo"), movRgs(0n, 65512n), cmpRi(0n, 0n), jcc("ne", "rt_act_err_msg"), leaRm(10n, 8n, 20n), cmpRr(10n, 9n), jcc("a", "rt_act_err_msg"), leaRm(1n, 8n, 16n), movRi(0n, 0n), movRx32(2n, 1n, 0n), cmpRi(2n, 65536n), jcc("a", "rt_act_err_msg"), movMr(7n, 0n, 10n), xaRtActEmitMdecProIncOnto(5n, 48n), movMr(5n, -56n, 7n), movMr(5n, -80n, 2n), movRm(0n, 8n, 0n), movMr(5n, -64n, 0n), movRm(0n, 8n, 8n), movMr(5n, -72n, 0n), movRi(0n, 0n), movMr(5n, -88n, 0n), call("rt_mdec_val"), movMr(5n, -48n, 0n), movRm(7n, 5n, -64n), movRm(6n, 5n, -72n), movRm(2n, 5n, -80n), movRm(1n, 5n, -48n), call("rt_alloc_clo"), movMr(5n, -40n, 0n), leaRm(7n, 0n, 28n), movRm(6n, 5n, -48n), call("rt_rem_slot"), movRi(0n, 7n), movMr(5n, -48n, 0n), xaRtActEmitMdecCloLoopOnto);
}

/** Decode captured environment slots into a reconstructed closure using rt_rem_slot write barriers. */
export function xaRtActEmitMdecCloLoopOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_mdcl_loop"), movRm(1n, 5n, -88n), movRm(2n, 5n, -80n), cmpRr(1n, 2n), jcc("ae", "rt_mdcl_done"), movRm(7n, 5n, -56n), call("rt_mdec_val"), movRr(6n, 0n), movRm(8n, 5n, -40n), leaRm(7n, 8n, 36n), movRm(1n, 5n, -88n), shlRi(1n, 3n), addRr(7n, 1n), call("rt_rem_slot"), movRm(1n, 5n, -88n), addRi(1n, 1n), movMr(5n, -88n, 1n), jmp("rt_mdcl_loop"), label("rt_mdcl_done"), movRm(0n, 5n, -40n), xaRtActEmitMdecEpiDecOnto("rt_mdcl_d0"));
}

/** Emit rt_pool_alloc_scratch_heap: allocate a 2128-byte scratch-heap descriptor sized up to 16 MiB per semispace. */
export function xaRtActEmitPoolHeapOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_pool_alloc_scratch_heap"), push(5n), movRr(5n, 4n), push(3n), subRi(4n, 24n), movRi(7n, 2128n), call("rt_perm_alloc"), movMr(5n, -16n, 0n), movRrip(7n, "rt_semi_size"), movRi(0n, 16777216n), cmpRr(7n, 0n), jcc("be", "rt_pash_sz"), movRr(7n, 0n), label("rt_pash_sz"), movMr(5n, -24n, 7n), movRm(8n, 5n, -16n), movMr(8n, 16n, 7n), movMr(8n, 64n, 7n), xaRtActEmitPoolHeapMmapsOnto);
}

/** Execute a thread-pool scratch-heap mmap syscall and abort via rt_act_err_clone on failure. */
export function xaRtActEmitPoolMmapFailchkOnto(acc: unknown): unknown {
  return xaAsm(acc, syscall(), cmpRi(0n, 0n), jcc("le", "rt_act_err_clone"));
}

/** Map young space, old space, and 16 KiB remembered set for a thread-pool work-stealing scratch heap. */
export function xaRtActEmitPoolHeapMmapsOnto(acc: unknown): unknown {
  return xaAsm(acc, movRi(0n, 9n), movRi(7n, 0n), movRm(6n, 5n, -24n), movRi(2n, 3n), movRi(10n, 34n), movRi(8n, -1n), movRi(9n, 0n), xaRtActEmitPoolMmapFailchkOnto, movRm(8n, 5n, -16n), movMr(8n, 0n, 0n), movRm(1n, 5n, -24n), addRr(0n, 1n), movMr(8n, 8n, 0n), movRi(0n, 9n), movRi(7n, 0n), movRm(6n, 5n, -24n), movRi(2n, 3n), movRi(10n, 34n), movRi(8n, -1n), movRi(9n, 0n), xaRtActEmitPoolMmapFailchkOnto, movRm(8n, 5n, -16n), movMr(8n, 24n, 0n), movMr(8n, 40n, 0n), movRm(1n, 5n, -24n), addRr(0n, 1n), movMr(8n, 32n, 0n), movRi(0n, 9n), movRi(7n, 0n), movRi(6n, 16384n), movRi(2n, 3n), movRi(10n, 34n), movRi(8n, -1n), movRi(9n, 0n), xaRtActEmitPoolMmapFailchkOnto, movRm(8n, 5n, -16n), movMr(8n, 48n, 0n), movRi(1n, 2048n), movMr(8n, 56n, 1n), leaRm(9n, 8n, 80n), movMr(8n, 72n, 9n), movRm(0n, 5n, -16n), addRi(4n, 24n), pop(3n), pop(5n), ret(), xaRtActEmitPoolStealCtlOnto);
}

/** Emit rt_pool_enter_steal and rt_pool_enter_nest_steal: lazily allocate scratch heaps for level-0/level-1 work stealing. */
export function xaRtActEmitPoolStealCtlOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_pool_enter_steal"), xaRtActEmitLoadPoolOnto(8n), movRm(6n, 8n, 56n), cmpRi(6n, 0n), jcc("ne", "rt_pes_have"), push(7n), call("rt_pool_alloc_scratch_heap"), movRr(6n, 0n), xaRtActEmitLoadPoolOnto(8n), movMr(8n, 56n, 6n), pop(7n), label("rt_pes_have"), movRi(1n, 0n), jmp("rt_pool_save_install"), label("rt_pool_enter_nest_steal"), movRgs(6n, 216n), cmpRi(6n, 0n), jcc("ne", "rt_pens_have"), push(7n), call("rt_pool_alloc_scratch_heap"), movRr(6n, 0n), movGsr(216n, 6n), pop(7n), label("rt_pens_have"), movRi(1n, 1n), xaRtActEmitPoolSaveInstallOnto);
}

/** Emit rt_pool_save_install: snapshot caller's heap/TLS/arena state and install an isolated scratch heap for pool tasks. */
export function xaRtActEmitPoolSaveInstallOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_pool_save_install"), movMr(7n, 0n, 12n), movMr(7n, 8n, 13n), xaRtActSaveGsList(xaRtActStealGsList(), 7n, 16n, 8n, 8n), movMr(7n, 360n, 6n), xaRtActEmitArenaXferOnto(1n, "rt_psi"), movRm(12n, 6n, 0n), movGsr(16n, 12n), movRm(13n, 6n, 8n), movGsr(24n, 13n), movRm(8n, 6n, 16n), movGsr(32n, 8n), movRm(8n, 6n, 24n), movGsr(40n, 8n), movGsr(64n, 8n), movRm(8n, 6n, 32n), movGsr(48n, 8n), movGsr(72n, 8n), movRm(8n, 6n, 40n), movGsr(56n, 8n), movRm(8n, 6n, 48n), movGsr(120n, 8n), movRm(8n, 6n, 56n), movGsr(136n, 8n), movRm(8n, 6n, 64n), movGsr(80n, 8n), xaRtActSetGsList([88n, 96n, 128n, 144n, 152n, 160n, 168n, 176n, 184n, 192n, 200n, 224n, 312n, 320n, 432n, 65488n, 65496n], 0n, 0n), xaRtActSetGsList([232n, 240n, 248n, 256n, 65480n], 0n, 7n), movRi(0n, 2n), movGsr(272n, 0n), movGsr(65472n, 1n), ret(), xaRtActEmitPoolExitResetOnto);
}

/** Emit rt_pool_exit_steal (restore caller heap/TLS/arena) and rt_pool_reset_scratch_heap (rewind bump pointers between tasks). */
export function xaRtActEmitPoolExitResetOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_pool_exit_steal"), movRm(6n, 7n, 360n), movRgs(8n, 16n), movMr(6n, 0n, 8n), movRgs(8n, 24n), movMr(6n, 8n, 8n), movRgs(8n, 32n), movMr(6n, 16n, 8n), movRgs(8n, 40n), movMr(6n, 24n, 8n), movMr(6n, 40n, 8n), movRgs(8n, 48n), movMr(6n, 32n, 8n), movRgs(8n, 120n), movMr(6n, 48n, 8n), movRgs(8n, 136n), movMr(6n, 56n, 8n), movRgs(8n, 80n), movMr(6n, 64n, 8n), movRm(12n, 7n, 0n), movRm(13n, 7n, 8n), xaRtActRstGsList(xaRtActStealGsList(), 7n, 16n, 8n, 8n), xaRtActEmitArenaXferOnto(0n, "rt_pxs"), ret(), label("rt_pool_reset_scratch_heap"), movRgs(12n, 16n), movRgs(13n, 24n), movRgs(0n, 40n), movGsr(56n, 0n), xaRtActSetGsList([128n, 176n, 184n, 192n, 200n, 224n, 320n, 432n, 65488n, 65496n], 0n, 0n), xaRtActSetGsList([232n, 240n, 248n, 256n, 65480n], 0n, 7n), ret());
}

/** Emit rt_pool_alloc_vec_nil: allocate a tag-5 vector of length N pre-initialized with nil (tag 7). */
export function xaRtActEmitPoolCodecOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_pool_alloc_vec_nil"), xaRtProWith(3n, 16n), movMr(5n, -40n, 7n), shlRi(7n, 3n), addRi(7n, 16n), movMr(5n, -48n, 7n), call("rt_alloc"), movRm(2n, 5n, -48n), shlRi(2n, 8n), orRi(2n, 104n), movMr(0n, 0n, 2n), movRm(1n, 5n, -40n), movMr(0n, 8n, 1n), movRi(8n, 0n), movRi(2n, 7n), leaRm(9n, 0n, 16n), label("rt_pavn_loop"), cmpRr(8n, 1n), jcc("ae", "rt_pavn_done"), movXr64(9n, 8n, 2n), addRi(8n, 1n), jmp("rt_pavn_loop"), label("rt_pavn_done"), addRi(0n, 5n), xaRtEpiOnto, xaRtActEmitPoolCodec2Onto);
}

/**
 * Emit rt_pool_zero_qwords and rt_pool_enc_out (non-immediate task results become tagged rt_xfer_pack images; a
 * failed pack raises its clear error inside the task's catch frame).
 */
export function xaRtActEmitPoolCodec2Onto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_pool_zero_qwords"), movRi(8n, 0n), movRi(9n, 0n), label("rt_pzq_loop"), cmpRr(8n, 6n), jcc("ae", "rt_pzq_done"), movXr64(7n, 8n, 9n), addRi(8n, 1n), jmp("rt_pzq_loop"), label("rt_pzq_done"), ret(), label("rt_pool_enc_out"), testRi(7n, 7n), jcc("e", "rt_peo_raw"), cmpRi(7n, 7n), jcc("e", "rt_peo_raw"), subRi(4n, 8n), call("rt_xfer_pack"), addRi(4n, 8n), cmpRi(0n, 0n), jcc("e", "rt_xfer_raise"), orRi(0n, 1n), ret(), label("rt_peo_raw"), movRr(0n, 7n), ret(), xaRtActEmitPoolCodec3Onto);
}

/** Emit rt_pool_dec_out_keep (unpack an image, keeping it for shared futures) and rt_pool_dec_out (unpack and free it). */
export function xaRtActEmitPoolCodec3Onto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_pool_dec_out_keep"), testRi(7n, 7n), jcc("e", "rt_pdok_raw"), cmpRi(7n, 7n), jcc("e", "rt_pdok_raw"), andRi(7n, -8n), jmp("rt_xfer_unpack"), label("rt_pdok_raw"), movRr(0n, 7n), ret(), label("rt_pool_dec_out"), testRi(7n, 7n), jcc("e", "rt_pdo_raw"), cmpRi(7n, 7n), jcc("e", "rt_pdo_raw"), xaRtProWith(4n, 8n), andRi(7n, -8n), movMr(5n, -48n, 7n), call("rt_xfer_unpack"), movMr(5n, -40n, 0n), movRm(7n, 5n, -48n), call("rt_msg_free"), movRm(0n, 5n, -40n), xaRtEpiOnto, label("rt_pdo_raw"), movRr(0n, 7n), ret(), xaRtActEmitPoolCollElemOnto);
}

/** Emit rt_pool_coll_elem: polymorphic element reader for pfold dispatching across vec, i64/f64/f32/i32/u8 typed vectors. */
export function xaRtActEmitPoolCollElemOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_pool_coll_elem"), movRm(0n, 7n, -5n), andRi(0n, 248n), cmpRi(0n, 104n), jcc("e", "rt_pce_vec"), cmpRi(0n, 136n), jcc("e", "rt_pce_i64v"), cmpRi(0n, 56n), jcc("e", "rt_pce_f64v"), cmpRi(0n, 88n), jcc("e", "rt_pce_f32v"), cmpRi(0n, 184n), jcc("e", "rt_pce_i32v"), leaRm(8n, 7n, 11n), movzxRx8(0n, 8n, 6n), shlRi(0n, 3n), ret(), xaRtActEmitPoolCollElem2Onto);
}

/** Emit element boxing/loading paths for vec, i64-vec, f64-vec, f32-vec, and i32-vec in rt_pool_coll_elem. */
export function xaRtActEmitPoolCollElem2Onto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_pce_vec"), leaRm(8n, 7n, 11n), movRx64(0n, 8n, 6n), ret(), label("rt_pce_i64v"), leaRm(8n, 7n, 11n), movRx64(7n, 8n, 6n), jmp("rt_i64_to_val"), label("rt_pce_f64v"), leaRm(8n, 7n, 11n), movRx64(2n, 8n, 6n), jmp("rt_f64vec_box_r2"), label("rt_pce_f32v"), leaRm(8n, 7n, 11n), shlRi(6n, 2n), addRr(8n, 6n), movssXm(0n, 8n, 0n), cvtss2sdXx(0n, 0n), jmp("rt_f64_box"), label("rt_pce_i32v"), leaRm(8n, 7n, 11n), movsxdRx32(0n, 8n, 6n), shlRi(0n, 3n), ret(), xaRtActEmitPoolCheckTrapsOnto);
}

/** Emit rt_pool_check_traps: scan parallel task outputs for lowest-index error sentinel (tag 3) to re-raise deterministically. */
export function xaRtActEmitPoolCheckTrapsOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_pool_check_traps"), movRi(9n, 0n), label("rt_pct_scan"), cmpRr(9n, 6n), jcc("ae", "rt_pct_ok"), movRx64(10n, 7n, 9n), andRi(10n, 7n), cmpRi(10n, 3n), jcc("e", "rt_pct_found"), addRi(9n, 1n), jmp("rt_pct_scan"), label("rt_pct_ok"), movRi(0n, 0n), ret(), label("rt_pct_found"), xaRtProWith(4n, 72n), movMr(5n, -48n, 7n), movMr(5n, -56n, 6n), movMr(5n, -64n, 2n), movMr(5n, -72n, 1n), movMr(5n, -80n, 8n), movMr(5n, -96n, 9n), movRx64(7n, 7n, 9n), andRi(7n, -8n), movMr(5n, -104n, 7n), xaRtActEmitPoolCheckTraps2Onto);
}

/** Clear the corresponding TLS[432] pool-lock bit when rt_pool_check_traps unlocks before re-raising a task error. */
export function xaRtActEmitPctClrbitOnto(acc: unknown): unknown {
  return xaAsm(acc, xaRtActEmitLoadPoolOnto(9n), leaRm(10n, 9n, 40n), cmpRr(8n, 10n), jcc("ne", "rt_pct_u8"), xaRtActEmitGs432MaskOnto(0n, -5n), jmp("rt_pct_unpack"), label("rt_pct_u8"), leaRm(10n, 9n, 2176n), cmpRr(8n, 10n), jcc("ne", "rt_pct_unpack"), xaRtActEmitGs432MaskOnto(0n, -9n));
}

/**
 * Free every other task result, unmap the job buffer and release the pool lock BEFORE unpacking the first trapped
 * task's packed error (kept in [rbp-104]; the unpack can raise: out of memory, or a null image whose producer ran
 * out of memory), then free that image and re-raise the error.
 */
export function xaRtActEmitPoolCheckTraps2Onto(acc: unknown): unknown {
  return xaAsm(acc, movRi(0n, 0n), movMr(5n, -88n, 0n), label("rt_pct_floop"), movRm(9n, 5n, -88n), movRm(6n, 5n, -56n), cmpRr(9n, 6n), jcc("ae", "rt_pct_fdone"), movRm(8n, 5n, -48n), movRx64(7n, 8n, 9n), addRi(9n, 1n), movMr(5n, -88n, 9n), subRi(9n, 1n), movRm(10n, 5n, -96n), cmpRr(9n, 10n), jcc("e", "rt_pct_floop"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 1n), jcc("e", "rt_pct_fdo"), cmpRi(0n, 3n), jcc("ne", "rt_pct_floop"), label("rt_pct_fdo"), andRi(7n, -8n), call("rt_msg_free"), jmp("rt_pct_floop"), label("rt_pct_fdone"), movRm(6n, 5n, -72n), cmpRi(6n, 0n), jcc("e", "rt_pct_unlk"), movRm(7n, 5n, -64n), movRi(0n, 11n), syscall(), label("rt_pct_unlk"), movRm(8n, 5n, -80n), cmpRi(8n, 0n), jcc("e", "rt_pct_unpack"), movRi(0n, 0n), movMr(8n, 0n, 0n), xaRtActEmitPctClrbitOnto, label("rt_pct_unpack"), movRm(7n, 5n, -104n), movGsr(69656n, 7n), call("rt_xfer_unpack"), movMr(5n, -40n, 0n), movRi(7n, 0n), movGsr(69656n, 7n), movRm(7n, 5n, -104n), call("rt_msg_free"), movRi(7n, 1n), leaRm(6n, 5n, -40n), call("rt_b_error"), xaRtEpiOnto, xaRtActEmitPoolPrepJobOnto);
}

/** Emit rt_pool_prep_job: use the inline BSS job buffer for <=126 tasks or fall back to mmap for larger parallel jobs. */
export function xaRtActEmitPoolPrepJobOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_pool_prep_job"), push(5n), movRr(5n, 4n), push(3n), subRi(4n, 24n), movMr(5n, -16n, 7n), movMr(5n, -24n, 6n), cmpRi(6n, 126n), jcc("a", "rt_ppj_mmap"), xaRtActEmitLoadPoolOnto(8n), leaRm(3n, 8n, 64n), leaRm(10n, 8n, 128n), movMr(3n, 32n, 10n), leaRm(11n, 8n, 1136n), movMr(3n, 40n, 11n), movRi(0n, 0n), movMr(3n, 48n, 0n), movRr(7n, 11n), call("rt_pool_zero_qwords"), jmp("rt_ppj_hdr"), xaRtActEmitPoolPrepMmapOnto);
}

/** Mmap a dynamic job descriptor plus input/output slot arrays for parallel jobs exceeding 126 tasks (capped at 1M). */
export function xaRtActEmitPoolPrepMmapOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_ppj_mmap"), cmpRi(6n, 1048576n), jcc("a", "rt_ppj_oob"), shlRi(6n, 4n), addRi(6n, 4159n), andRi(6n, -4096n), movMr(5n, -32n, 6n), movRi(0n, 9n), movRi(7n, 0n), movRi(2n, 3n), movRi(10n, 34n), movRi(8n, -1n), movRi(9n, 0n), syscall(), cmpRi(0n, 0n), jcc("l", "rt_ppj_nomem"), movRr(3n, 0n), leaRm(10n, 3n, 64n), movMr(3n, 32n, 10n), movRm(9n, 5n, -24n), shlRi(9n, 3n), addRr(9n, 10n), movMr(3n, 40n, 9n), movRm(1n, 5n, -32n), movMr(3n, 48n, 1n), xaRtActEmitPoolPrepHdrOnto);
}

/** Initialize job kind, count, atomic cursor, and error-cleanup exits for rt_pool_prep_job. */
export function xaRtActEmitPoolPrepHdrOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_ppj_hdr"), movRm(0n, 5n, -16n), movMr(3n, 0n, 0n), movRm(1n, 5n, -24n), movMr(3n, 8n, 1n), movRi(0n, 0n), movMr(3n, 16n, 0n), movMr(3n, 24n, 0n), movMr(3n, 56n, 0n), movRr(0n, 3n), addRi(4n, 24n), pop(3n), pop(5n), ret(), label("rt_ppj_oob"), xaRtActEmitLoadPoolOnto(8n), movRi(0n, 0n), movMr(8n, 40n, 0n), xaRtActEmitGs432MaskOnto(0n, -5n), jmp("rt_act_err_oob"), label("rt_ppj_nomem"), xaRtActEmitLoadPoolOnto(8n), movRi(0n, 0n), movMr(8n, 40n, 0n), xaRtActEmitGs432MaskOnto(0n, -5n), jmp("rt_act_err_clone"));
}

/** Emit pool task kind 3 (chunked pmap-vec): map closure over a [start, end) slice into a temporary chunk result vector. */
export function xaRtActEmitPetKind3Onto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_pet_kind3"), movRm(8n, 5n, -72n), movRm(9n, 5n, -80n), movRm(10n, 8n, 32n), movRx64(0n, 10n, 9n), movRr(11n, 0n), shrRi(11n, 32n), movMr(5n, -88n, 11n), movRr32(0n, 0n), movMr(5n, -96n, 0n), subRr(0n, 11n), movRr(7n, 0n), call("rt_pool_alloc_vec_nil"), movMr(5n, -64n, 0n), movRi(0n, 0n), movMr(5n, -104n, 0n), label("rt_pet3_loop"), movRm(1n, 5n, -104n), movRm(2n, 5n, -88n), addRr(1n, 2n), movRm(9n, 5n, -96n), cmpRr(1n, 9n), jcc("ae", "rt_pet3_done"), movRm(8n, 5n, -72n), movRm(10n, 8n, 24n), leaRm(10n, 10n, 11n), movRx64(0n, 10n, 1n), movMr(5n, -56n, 0n), movRm(7n, 8n, 56n), movRi(6n, 1n), leaRm(2n, 5n, -56n), call("rt_call_clo"), movRr(6n, 0n), movRm(8n, 5n, -64n), leaRm(7n, 8n, 11n), movRm(1n, 5n, -104n), shlRi(1n, 3n), addRr(7n, 1n), call("rt_rem_slot"), movRm(1n, 5n, -104n), addRi(1n, 1n), movMr(5n, -104n, 1n), jmp("rt_pet3_loop"), label("rt_pet3_done"), movRm(0n, 5n, -64n), jmp("rt_pet_ok"));
}

/** Emit pool task kind 4 (chunked pfold): initialize accumulator from identity and fold over [start, end) collection slice. */
export function xaRtActEmitPetKind4Onto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_pet_kind4"), movRm(8n, 5n, -72n), movRm(9n, 5n, -80n), movRm(10n, 8n, 32n), movRx64(0n, 10n, 9n), movRr(11n, 0n), shrRi(11n, 32n), movMr(5n, -88n, 11n), movRr32(0n, 0n), movMr(5n, -96n, 0n), movRm(10n, 8n, 24n), movRm(0n, 10n, 16n), movMr(5n, -40n, 0n), movRm(1n, 5n, -88n), movMr(5n, -104n, 1n), xaRtActEmitPetKind4LoopOnto);
}

/** Emit the inner element-read, map-closure, and combine-closure loop for chunked pfold tasks. */
export function xaRtActEmitPetKind4LoopOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_pet4_loop"), movRm(1n, 5n, -104n), movRm(9n, 5n, -96n), cmpRr(1n, 9n), jcc("ae", "rt_pet4_done"), movRm(8n, 5n, -72n), movRm(10n, 8n, 24n), movRm(7n, 10n, 0n), movRr(6n, 1n), call("rt_pool_coll_elem"), movMr(5n, -56n, 0n), movRm(8n, 5n, -72n), movRm(7n, 8n, 56n), movRi(6n, 1n), leaRm(2n, 5n, -56n), call("rt_call_clo"), movMr(5n, -48n, 0n), movRm(0n, 5n, -40n), movMr(5n, -56n, 0n), movRm(8n, 5n, -72n), movRm(10n, 8n, 24n), movRm(7n, 10n, 8n), movRi(6n, 2n), leaRm(2n, 5n, -56n), call("rt_call_clo"), movMr(5n, -40n, 0n), movRm(1n, 5n, -104n), addRi(1n, 1n), movMr(5n, -104n, 1n), jmp("rt_pet4_loop"), label("rt_pet4_done"), movRm(0n, 5n, -40n), jmp("rt_pet_ok"));
}

/** Emit rt_pool_exec_task: dispatch native AVX2 (kind 2) or Lisp tasks (kind 0/1/3/4) inside an isolated error-catching frame. */
export function xaRtActEmitPoolExecTaskOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_pool_exec_task"), movRm(0n, 7n, 0n), andRi(0n, 255n), cmpRi(0n, 2n), jcc("ne", "rt_pet_lisp"), movRm(0n, 7n, 56n), movRm(2n, 7n, 8n), movRm(7n, 7n, 32n), jmpR(0n), label("rt_pet_lisp"), xaRtProWith(7n, 56n), movMr(5n, -72n, 7n), movMr(5n, -80n, 6n), movRgs(8n, 208n), movMr(5n, -120n, 8n), xaRtActEmitCatchInstallOnto("rt_pet_catch", -120n), movRm(8n, 5n, -72n), movRm(0n, 8n, 0n), andRi(0n, 255n), cmpRi(0n, 1n), jcc("e", "rt_pet_kind1"), cmpRi(0n, 3n), jcc("e", "rt_pet_kind3"), cmpRi(0n, 4n), jcc("e", "rt_pet_kind4"), movRm(9n, 5n, -80n), movRm(10n, 8n, 32n), movRx64(0n, 10n, 9n), movMr(5n, -56n, 0n), movRm(7n, 8n, 56n), movRi(6n, 1n), leaRm(2n, 5n, -56n), call("rt_call_clo"), jmp("rt_pet_ok"), label("rt_pet_kind1"), movRm(8n, 5n, -72n), movRm(9n, 5n, -80n), movRm(10n, 8n, 32n), movRx64(7n, 10n, 9n), movRi(6n, 0n), movRr(2n, 4n), call("rt_call_clo"), jmp("rt_pet_ok"), xaRtActEmitPetKind3Onto, xaRtActEmitPetKind4Onto, xaRtActEmitPoolExecTaskEndOnto);
}

/** Publish a future's encoded result/error and terminal state (2=ok, 3=err), futex-wake all waiters, and restore caller TLS. */
export function xaRtActEmitPefPubOnto(state_val: unknown, acc: unknown): unknown {
  return xaAsm(acc, movRm(8n, 5n, -56n), movMr(8n, 40n, 0n), movRi(9n, state_val), lockXchgMr(8n, 0n, 9n), leaRm(7n, 8n, 0n), movRi(2n, 2147483647n), xaRtActEmitFutexOnto(129n), xaRtActRstGsList(xaRtActCatchGsList(), 5n, -64n, -8n, 8n), movRm(0n, 5n, -40n), xaRtEpiOnto);
}

/**
 * Pack the task result or caught error into an image (fallback error string if the error value cannot be packed, a
 * null image if even that fails), store the output slot, and reset the scratch heap.
 */
export function xaRtActEmitPoolExecTaskEndOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_pet_ok"), movRr(7n, 0n), call("rt_pool_enc_out"), jmp("rt_pet_store_fin"), label("rt_pet_catch"), movRi(1n, 0n), movGsr(200n, 1n), movGsr(224n, 1n), movMr(5n, -56n, 0n), xaRtActEmitCatchInstallOnto("rt_pet_catch2", -120n), movRm(7n, 5n, -56n), call("rt_xfer_pack"), cmpRi(0n, 0n), jcc("ne", "rt_pet_c_store"), cmpRi(2n, 2n), jcc("e", "rt_pet_catch2"), movRi(0n, 7n), movMr(5n, -56n, 0n), call("rt_xfer_status_cstr"), call("rt_str_from_cstr"), movRr(7n, 0n), call("rt_xfer_pack"), jmp("rt_pet_c_store"), label("rt_pet_catch2"), movRi(0n, 0n), label("rt_pet_c_store"), orRi(0n, 3n), label("rt_pet_store_fin"), movRm(8n, 5n, -72n), movRm(10n, 8n, 40n), movRm(9n, 5n, -80n), movXr64(10n, 9n, 0n), movRi(1n, 0n), movGsr(320n, 1n), movGsr(200n, 1n), movGsr(224n, 1n), movRgs(0n, 65504n), movGsr(504n, 0n), movRm(1n, 5n, -120n), movGsr(208n, 1n), call("rt_pool_reset_scratch_heap"), xaRtEpiOnto);
}

/**
 * Emit rt_pool_exec_future: save catch TLS, then unpack the future's packed thunk closure (rt_xfer_unpack of block+32,
 * freed once taken) or rebuild a capture-free one from the block's code pointer and arity, and call it.
 */
export function xaRtActEmitPoolExecFutOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_pool_exec_future"), xaRtProWith(5n, 112n), movMr(5n, -56n, 7n), xaRtActSaveGsList(xaRtActCatchGsList(), 5n, -64n, -8n, 8n), xaRtActEmitCatchInstallOnto("rt_pef_catch", -72n), movRm(8n, 5n, -56n), movRm(7n, 8n, 32n), cmpRi(7n, 0n), jcc("e", "rt_pef_noenv"), call("rt_xfer_unpack"), movMr(5n, -48n, 0n), movRm(8n, 5n, -56n), movRi(7n, 0n), lockXchgMr(8n, 32n, 7n), cmpRi(7n, 0n), jcc("e", "rt_pef_call"), call("rt_msg_free"), jmp("rt_pef_call"), label("rt_pef_noenv"), movRm(8n, 5n, -56n), movRm(7n, 8n, 8n), movRm(6n, 8n, 16n), movRm(2n, 8n, 24n), movRi(1n, 7n), call("rt_alloc_clo"), movMr(5n, -48n, 0n), xaRtActEmitPoolExecFut2Onto);
}

/** Invoke the reconstructed 0-arg future thunk (its closure is in the scanned slot -48). */
export function xaRtActEmitPoolExecFut2Onto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_pef_call"), movRi(0n, 7n), movMr(5n, -40n, 0n), movRm(7n, 5n, -48n), movRi(6n, 0n), movRr(2n, 4n), call("rt_call_clo"), xaRtActEmitPoolExecFutFinOnto);
}

/**
 * Pack and publish a future's result (state 2) or caught error (state 3, fallback text or null image when the error
 * value cannot be packed), freeing any unconsumed env image on error.
 */
export function xaRtActEmitPoolExecFutFinOnto(acc: unknown): unknown {
  return xaAsm(acc, movMr(5n, -40n, 0n), movRi(0n, 7n), movMr(5n, -48n, 0n), movRm(7n, 5n, -40n), call("rt_pool_enc_out"), xaRtActEmitPefPubOnto(2n), label("rt_pef_catch"), movMr(5n, -40n, 0n), movRi(0n, 7n), movMr(5n, -48n, 0n), movRm(8n, 5n, -56n), movRi(7n, 0n), lockXchgMr(8n, 32n, 7n), cmpRi(7n, 0n), jcc("e", "rt_pef_c_noenv"), call("rt_msg_free"), label("rt_pef_c_noenv"), movRi(1n, 0n), movGsr(200n, 1n), movGsr(224n, 1n), xaRtActEmitCatchInstallOnto("rt_pef_catch2", -72n), movRm(7n, 5n, -40n), call("rt_xfer_pack"), cmpRi(0n, 0n), jcc("ne", "rt_pef_c_pub"), cmpRi(2n, 2n), jcc("e", "rt_pef_catch2"), movRi(0n, 7n), movMr(5n, -40n, 0n), call("rt_xfer_status_cstr"), call("rt_str_from_cstr"), movMr(5n, -40n, 0n), movRr(7n, 0n), call("rt_xfer_pack"), jmp("rt_pef_c_pub"), label("rt_pef_catch2"), movRi(0n, 0n), label("rt_pef_c_pub"), orRi(0n, 3n), xaRtActEmitPefPubOnto(3n));
}

/** Emit rt_pool_worker_entry: initialize a dedicated pool worker thread's TLS, 16 MiB heap, stack floor, and enter work loop. */
export function xaRtActEmitPoolWorkerOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_pool_worker_entry"), movRi(5n, 0n), movRi(3n, 7n), movRi(14n, 7n), movRi(15n, 7n), pushI(0n), xaRtProWith(3n, 64n), movRrip(7n, "rt_semi_size"), movRi(0n, 16777216n), cmpRr(7n, 0n), jcc("be", "rt_pw_ssz"), movRr(7n, 0n), label("rt_pw_ssz"), movRi(6n, 2n), movRi(0n, 1n), leaRip(1n, "rt_next_local_id"), lockXaddMr(1n, 0n, 0n), movRrip(2n, "rt_node_id"), shlRi(2n, 32n), movRr32(0n, 0n), orRr(2n, 0n), call("rt_init_thread_tls"), xaRtActEmitPwFloorOnto, movRi(0n, 0n), movMr(5n, -40n, 0n), xaRtActEmitLoadPoolOnto(8n), movMr(5n, -48n, 8n), xaRtActEmitPoolWorkerLoopOnto);
}

/** Emit level-0 job claiming loop for pool workers, bumping completion count and futex-waking the coordinator when last. */
export function xaRtActEmitPoolWorkerLoopOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_pw_loop"), movRm(8n, 5n, -48n), movRm(0n, 8n, 32n), movMr(5n, -56n, 0n), movRm(10n, 8n, 2144n), movRm(11n, 5n, -40n), cmpRr(10n, 11n), jcc("e", "rt_pw_chk_nest"), movMr(5n, -40n, 10n), movRm(9n, 8n, 24n), cmpRi(9n, 0n), jcc("e", "rt_pw_l0_done"), movMr(5n, -64n, 9n), label("rt_pw_l0_steal"), movRm(8n, 5n, -64n), movRi(0n, 1n), lockXaddMr(8n, 16n, 0n), movRm(9n, 8n, 8n), cmpRr(0n, 9n), jcc("ae", "rt_pw_l0_done"), movRr(7n, 8n), movRr(6n, 0n), call("rt_pool_exec_task"), jmp("rt_pw_l0_steal"), label("rt_pw_l0_done"), movRm(8n, 5n, -48n), movRi(0n, 1n), lockXaddMr(8n, 48n, 0n), addRi(0n, 1n), movRm(9n, 8n, 16n), cmpRr(0n, 9n), jcc("b", "rt_pw_loop"), leaRm(7n, 8n, 48n), movRi(2n, 2147483647n), xaRtActEmitFutexOnto(129n), jmp("rt_pw_loop"), xaRtActEmitPoolWorkerNestOnto);
}

/** Emit level-1 nested par-run helper loop so idle workers assist nested parallel jobs while tracking active helpers. */
export function xaRtActEmitPoolWorkerNestOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_pw_chk_nest"), movRm(8n, 5n, -48n), movRm(9n, 8n, 2184n), cmpRi(9n, 0n), jcc("e", "rt_pw_chk_fut"), movRi(0n, 1n), lockXaddMr(8n, 2200n, 0n), movRm(9n, 8n, 2184n), cmpRi(9n, 0n), jcc("e", "rt_pw_nest_unhelp"), movMr(5n, -64n, 9n), label("rt_pw_l1_steal"), movRm(8n, 5n, -64n), movRi(0n, 1n), lockXaddMr(8n, 16n, 0n), movRm(9n, 8n, 8n), cmpRr(0n, 9n), jcc("ae", "rt_pw_nest_unhelp"), movRr(7n, 8n), movRr(6n, 0n), call("rt_pool_exec_task"), movRm(8n, 5n, -48n), movRm(9n, 5n, -64n), movRi(0n, 1n), lockXaddMr(8n, 2192n, 0n), addRi(0n, 1n), movRm(10n, 9n, 8n), cmpRr(0n, 10n), jcc("b", "rt_pw_l1_steal"), leaRm(7n, 8n, 2192n), movRi(2n, 2147483647n), xaRtActEmitFutexOnto(129n), jmp("rt_pw_l1_steal"), xaRtActEmitPoolWorkerUnhelpOnto);
}

/** Decrement active level-1 helper count and futex-wake the nested coordinator once the last helper exits. */
export function xaRtActEmitPoolWorkerUnhelpOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_pw_nest_unhelp"), movRm(8n, 5n, -48n), movRi(0n, -1n), lockXaddMr(8n, 2200n, 0n), cmpRi(0n, 1n), jcc("ne", "rt_pw_loop"), leaRm(7n, 8n, 2200n), movRi(2n, 2147483647n), xaRtActEmitFutexOnto(129n), jmp("rt_pw_loop"), xaRtActEmitPoolWorkerFutOnto);
}

/** Check the 256-slot future ring buffer under spinlock when no level-0 or level-1 batch jobs are active. */
export function xaRtActEmitPoolWorkerFutOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_pw_chk_fut"), movRm(8n, 5n, -48n), movRm(9n, 8n, 2528n), cmpRi(9n, 0n), jcc("e", "rt_pw_sleep"), movRm(10n, 8n, 2536n), movRm(11n, 8n, 2544n), cmpRr(10n, 11n), jcc("e", "rt_pw_sleep"), leaRm(7n, 8n, 2552n), call("rt_act_spin_lock"), movRm(8n, 5n, -48n), movRm(9n, 8n, 2528n), movRm(10n, 8n, 2536n), movRm(11n, 8n, 2544n), cmpRr(10n, 11n), jcc("ne", "rt_pw_fut_pop"), leaRm(7n, 8n, 2552n), call("rt_act_spin_unlock"), jmp("rt_pw_sleep"), xaRtActEmitPoolWorkerFut2Onto);
}

/** Pop and CAS-claim (0->1) a queued future, execute it, reset scratch heap, drop ring ref, or futex-sleep when idle. */
export function xaRtActEmitPoolWorkerFut2Onto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_pw_fut_pop"), movRr(1n, 10n), andRi(1n, 255n), movRx64(2n, 9n, 1n), addRi(10n, 1n), movMr(8n, 2536n, 10n), movMr(5n, -64n, 2n), leaRm(7n, 8n, 2552n), call("rt_act_spin_unlock"), movRm(7n, 5n, -64n), cmpRi(7n, 0n), jcc("e", "rt_pw_loop"), movRi(0n, 0n), movRi(9n, 1n), lockCmpxchgMr(7n, 0n, 9n), jcc("ne", "rt_pw_fut_lost"), call("rt_pool_exec_future"), call("rt_pool_reset_scratch_heap"), label("rt_pw_fut_lost"), movRm(7n, 5n, -64n), call("rt_fut_unref"), jmp("rt_pw_loop"), label("rt_pw_sleep"), movRm(8n, 5n, -48n), leaRm(7n, 8n, 32n), movRm(2n, 5n, -56n), xaRtActEmitFutexOnto(128n), jmp("rt_pw_loop"), xaRtActEmitPoolRunL0Onto);
}

/** Emit rt_pool_run_l0: switch caller to scratch heap, publish level-0 job, bump generation, and futex-wake pool workers. */
export function xaRtActEmitPoolRunL0Onto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_pool_run_l0"), xaRtProWith(3n, 32n), movMr(5n, -40n, 7n), movMr(5n, -48n, 6n), xaRtActEmitLoadPoolOnto(8n), movMr(5n, -56n, 8n), movRr(7n, 6n), call("rt_pool_enter_steal"), movRm(8n, 5n, -56n), movRm(9n, 5n, -40n), movRi(0n, 0n), movMr(8n, 48n, 0n), movMr(8n, 24n, 9n), movRi(0n, 1n), lockXaddMr(8n, 2144n, 0n), movRi(0n, 1n), lockXaddMr(8n, 32n, 0n), leaRm(7n, 8n, 32n), movRm(2n, 8n, 16n), xaRtActEmitFutexOnto(129n), xaRtActEmitPoolRunL0StealOnto);
}

/** Have the caller thread steal level-0 tasks alongside workers, futex-wait for all workers to finish, and restore caller heap. */
export function xaRtActEmitPoolRunL0StealOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_prl_steal"), movRm(8n, 5n, -40n), movRi(0n, 1n), lockXaddMr(8n, 16n, 0n), movRm(9n, 8n, 8n), cmpRr(0n, 9n), jcc("ae", "rt_prl_wait"), movRr(7n, 8n), movRr(6n, 0n), call("rt_pool_exec_task"), jmp("rt_prl_steal"), label("rt_prl_wait"), movRm(8n, 5n, -56n), movRm(2n, 8n, 48n), movRm(9n, 8n, 16n), cmpRr(2n, 9n), jcc("ae", "rt_prl_done"), leaRm(7n, 8n, 48n), xaRtActEmitFutexOnto(128n), jmp("rt_prl_wait"), label("rt_prl_done"), movRm(8n, 5n, -56n), movRi(0n, 0n), movMr(8n, 24n, 0n), movRm(7n, 5n, -48n), call("rt_pool_exit_steal"), xaRtEpiOnto);
}

/** Emit rt_b_pmap: validate closure and proper list, fast-path 0/1 elements, or dispatch to thread pool / sequential fallback. */
export function xaRtActEmitPmapOnto(acc: unknown): unknown {
  return xaAsm(acc, xaRtActEmitSbNospawnOnto("rt_b_pmap"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 4n), jcc("ne", "rt_act_err_not_fn"), cmpRi(6n, 7n), jcc("e", "rt_act_ret_nil"), movRr(8n, 6n), movRi(9n, 0n), label("rt_pmap_cnt"), cmpRi(8n, 7n), jcc("e", "rt_pmap_cnt_done"), movRr(0n, 8n), andRi(0n, 7n), cmpRi(0n, 1n), jcc("ne", "rt_err_pair"), addRi(9n, 1n), movRm(8n, 8n, 15n), jmp("rt_pmap_cnt"), label("rt_pmap_cnt_done"), xaRtProWith(7n, 400n), movMr(5n, -40n, 7n), movMr(5n, -48n, 6n), movMr(5n, -72n, 9n), cmpRi(9n, 1n), jcc("ne", "rt_pmap_try_pool"), movRm(8n, 5n, -48n), movRm(0n, 8n, 7n), movMr(5n, -64n, 0n), movRm(7n, 5n, -40n), movRi(6n, 1n), leaRm(2n, 5n, -64n), call("rt_call_clo_task"), movRr(7n, 0n), movRi(6n, 7n), call("rt_b_cons"), xaRtEpiOnto, xaRtActEmitPmapPoolOnto);
}

/** Acquire level-0 pool lock, stage list elements into job inputs, and fall back to sequential execution if busy or inside pool. */
export function xaRtActEmitPmapPoolOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_pmap_try_pool"), movRgs(0n, 272n), cmpRi(0n, 2n), jcc("e", "rt_pmap_seq"), call("rt_enter_multicore"), call("rt_pool_ensure_init"), xaRtActEmitLoadPoolOnto(8n), xaRtActEmitPoolTrylockOnto(40n, 9n, 4n, "rt_pmap_seq"), movRi(7n, 0n), movRm(6n, 5n, -72n), call("rt_pool_prep_job"), movMr(5n, -80n, 0n), movRm(8n, 5n, -40n), movMr(0n, 56n, 8n), movRm(8n, 5n, -48n), movRm(10n, 0n, 32n), movRi(9n, 0n), label("rt_pmap_fill"), movRm(11n, 5n, -72n), cmpRr(9n, 11n), jcc("ae", "rt_pmap_fill_done"), movRm(1n, 8n, 7n), movXr64(10n, 9n, 1n), movRm(8n, 8n, 15n), addRi(9n, 1n), jmp("rt_pmap_fill"), xaRtActEmitPmapTail2Onto);
}

/** Run level-0 pmap job, re-raise lowest-index task trap if any, and decode outputs back into a proper result list. */
export function xaRtActEmitPmapTail2Onto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_pmap_fill_done"), movRm(7n, 5n, -80n), leaRm(6n, 5n, -464n), call("rt_pool_run_l0"), movRm(2n, 5n, -80n), movRm(7n, 2n, 40n), movRm(6n, 5n, -72n), movRm(1n, 2n, 48n), movMr(5n, -88n, 1n), xaRtActEmitLoadPoolOnto(8n), leaRm(8n, 8n, 40n), call("rt_pool_check_traps"), movRi(0n, 7n), movMr(5n, -56n, 0n), movRm(0n, 5n, -72n), movMr(5n, -96n, 0n), label("rt_pmap_dec_loop"), movRm(8n, 5n, -96n), cmpRi(8n, 0n), jcc("le", "rt_pmap_dec_done"), subRi(8n, 1n), movMr(5n, -96n, 8n), movRm(10n, 5n, -80n), movRm(10n, 10n, 40n), movRx64(7n, 10n, 8n), call("rt_pool_dec_out"), movRr(7n, 0n), movRm(6n, 5n, -56n), call("rt_b_cons"), movMr(5n, -56n, 0n), jmp("rt_pmap_dec_loop"), xaRtActEmitPmapTailFinOnto);
}

/** Unmap dynamic pmap job buffer if used, release level-0 pool lock, and return the mapped list. */
export function xaRtActEmitPmapTailFinOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_pmap_dec_done"), movRm(6n, 5n, -88n), cmpRi(6n, 0n), jcc("e", "rt_pmap_unlk"), movRm(7n, 5n, -80n), movRi(0n, 11n), syscall(), label("rt_pmap_unlk"), xaRtActEmitLoadPoolOnto(8n), movRi(0n, 0n), movMr(8n, 40n, 0n), xaRtActEmitGs432MaskOnto(0n, -5n), movRm(0n, 5n, -56n), xaRtEpiOnto, xaRtActEmitPmapSeqOnto);
}

/** Emit sequential pmap fallback and rt_call_clo_task (pushes catch-return barrier when running task inline on caller). */
export function xaRtActEmitPmapSeqOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_pmap_seq"), movRi(0n, 7n), movMr(5n, -56n, 0n), label("rt_pmap_seq_loop"), movRm(8n, 5n, -48n), cmpRi(8n, 7n), jcc("e", "rt_pmap_seq_rev"), call("rt_sandbox_tick"), movRm(0n, 8n, 7n), movRm(9n, 8n, 15n), movMr(5n, -48n, 9n), movMr(5n, -64n, 0n), movRm(7n, 5n, -40n), movRi(6n, 1n), leaRm(2n, 5n, -64n), call("rt_call_clo_task"), movRr(7n, 0n), movRm(6n, 5n, -56n), call("rt_b_cons"), movMr(5n, -56n, 0n), jmp("rt_pmap_seq_loop"), label("rt_pmap_seq_rev"), movRi(0n, 7n), movMr(5n, -64n, 0n), label("rt_pmap_seq_rloop"), movRm(8n, 5n, -56n), cmpRi(8n, 7n), jcc("e", "rt_pmap_seq_done"), movRm(7n, 8n, 7n), movRm(9n, 8n, 15n), movMr(5n, -56n, 9n), movRm(6n, 5n, -64n), call("rt_b_cons"), movMr(5n, -64n, 0n), jmp("rt_pmap_seq_rloop"), label("rt_pmap_seq_done"), movRm(0n, 5n, -64n), xaRtEpiOnto, label("rt_call_clo_task"), movRgs(8n, 208n), cmpRi(8n, 0n), jcc("e", "rt_call_clo"), push(5n), push(8n), call("rt_catch_barrier_task"), call("rt_call_clo"), pop(8n), movGsr(208n, 8n), pop(5n), ret());
}

/** Emit rt_b_pmap_vec: validate closure and vector, routing >=4 elements outside sandbox/pool to small or chunked pool jobs. */
export function xaRtActEmitPmapVecOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_b_pmap_vec"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 4n), jcc("ne", "rt_act_err_not_fn"), movRr(0n, 6n), andRi(0n, 7n), cmpRi(0n, 5n), jcc("ne", "rt_err_type"), movRm(0n, 6n, -5n), andRi(0n, 248n), cmpRi(0n, 104n), jcc("ne", "rt_err_type"), movRm(9n, 6n, 3n), cmpRi(9n, 0n), jcc("ne", "rt_pv_go"), movRi(7n, 0n), jmp("rt_pool_alloc_vec_nil"), label("rt_pv_go"), xaRtProWith(7n, 432n), movMr(5n, -40n, 7n), movMr(5n, -48n, 6n), movMr(5n, -72n, 9n), movRgs(0n, 320n), cmpRi(0n, 2n), jcc("e", "rt_pv_seq"), movRgs(0n, 272n), cmpRi(0n, 2n), jcc("e", "rt_pv_seq"), cmpRi(9n, 4n), jcc("l", "rt_pv_seq"), call("rt_enter_multicore"), call("rt_pool_ensure_init"), xaRtActEmitLoadPoolOnto(8n), xaRtActEmitPoolTrylockOnto(40n, 9n, 4n, "rt_pv_seq"), movRm(9n, 5n, -72n), cmpRi(9n, 126n), jcc("a", "rt_pv_chunked"), xaRtActEmitPmapVecSmallOnto);
}

/** Run per-element level-0 pool job for vectors of 4..126 elements and allocate the output vector. */
export function xaRtActEmitPmapVecSmallOnto(acc: unknown): unknown {
  return xaAsm(acc, movRi(7n, 0n), movRm(6n, 5n, -72n), call("rt_pool_prep_job"), movMr(5n, -80n, 0n), movRm(8n, 5n, -40n), movMr(0n, 56n, 8n), movRm(8n, 5n, -48n), leaRm(8n, 8n, 11n), movRm(10n, 0n, 32n), movRm(11n, 5n, -72n), movRi(9n, 0n), label("rt_pvs_fill"), cmpRr(9n, 11n), jcc("ae", "rt_pvs_run"), movRx64(1n, 8n, 9n), movXr64(10n, 9n, 1n), addRi(9n, 1n), jmp("rt_pvs_fill"), label("rt_pvs_run"), movRm(7n, 5n, -80n), leaRm(6n, 5n, -496n), call("rt_pool_run_l0"), movRm(2n, 5n, -80n), movRm(7n, 2n, 40n), movRm(6n, 5n, -72n), movRi(1n, 0n), xaRtActEmitLoadPoolOnto(8n), leaRm(8n, 8n, 40n), call("rt_pool_check_traps"), movRm(7n, 5n, -72n), call("rt_pool_alloc_vec_nil"), movMr(5n, -56n, 0n), movRi(0n, 0n), movMr(5n, -112n, 0n), xaRtActEmitPmapVecSmallDecOnto);
}

/** Decode per-element pmap-vec outputs into the result vector via write barriers and release the level-0 lock. */
export function xaRtActEmitPmapVecSmallDecOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_pvs_decl"), movRm(9n, 5n, -112n), movRm(6n, 5n, -72n), cmpRr(9n, 6n), jcc("ae", "rt_pv_ret_unlk"), movRm(10n, 5n, -80n), movRm(10n, 10n, 40n), movRx64(7n, 10n, 9n), call("rt_pool_dec_out"), movRr(6n, 0n), movRm(8n, 5n, -56n), leaRm(7n, 8n, 11n), movRm(9n, 5n, -112n), shlRi(9n, 3n), addRr(7n, 9n), call("rt_rem_slot"), movRm(9n, 5n, -112n), addRi(9n, 1n), movMr(5n, -112n, 9n), jmp("rt_pvs_decl"), label("rt_pv_ret_unlk"), xaRtActEmitLoadPoolOnto(8n), movRi(0n, 0n), movMr(8n, 40n, 0n), xaRtActEmitGs432MaskOnto(0n, -5n), movRm(0n, 5n, -56n), xaRtEpiOnto, xaRtActEmitPmapVecChunkedOnto);
}

/** Split vectors >126 elements into 2*(workers+1) kind-3 chunks so per-element serialization overhead is amortized. */
export function xaRtActEmitPmapVecChunkedOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_pv_chunked"), xaRtActEmitLoadPoolOnto(8n), movRm(6n, 8n, 16n), addRi(6n, 1n), shlRi(6n, 1n), movMr(5n, -88n, 6n), movRi(7n, 3n), call("rt_pool_prep_job"), movMr(5n, -80n, 0n), movRm(8n, 5n, -40n), movMr(0n, 56n, 8n), movRm(8n, 5n, -48n), movMr(0n, 24n, 8n), movRm(8n, 0n, 32n), movRm(9n, 5n, -72n), movRm(10n, 5n, -88n), xaRtActEmitChunkBoundsOnto("rt_pv"), movRm(7n, 5n, -80n), leaRm(6n, 5n, -496n), call("rt_pool_run_l0"), movRm(2n, 5n, -80n), movRm(7n, 2n, 40n), movRm(6n, 5n, -88n), movRi(1n, 0n), xaRtActEmitLoadPoolOnto(8n), leaRm(8n, 8n, 40n), call("rt_pool_check_traps"), movRm(7n, 5n, -72n), call("rt_pool_alloc_vec_nil"), movMr(5n, -56n, 0n), movRi(0n, 0n), movMr(5n, -96n, 0n), movMr(5n, -112n, 0n), xaRtActEmitPmapVecChunkDecOnto);
}

/** Decode each kind-3 chunk result vector and copy its elements sequentially into the final output vector. */
export function xaRtActEmitPmapVecChunkDecOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_pvc_cloop"), movRm(9n, 5n, -112n), movRm(6n, 5n, -88n), cmpRr(9n, 6n), jcc("ae", "rt_pv_ret_unlk"), movRm(10n, 5n, -80n), movRm(10n, 10n, 40n), movRx64(7n, 10n, 9n), call("rt_pool_dec_out"), movMr(5n, -64n, 0n), movRm(1n, 0n, 3n), movMr(5n, -104n, 1n), movRi(0n, 0n), movMr(5n, -120n, 0n), label("rt_pvc_iloop"), movRm(9n, 5n, -120n), movRm(1n, 5n, -104n), cmpRr(9n, 1n), jcc("ae", "rt_pvc_idone"), movRm(8n, 5n, -64n), leaRm(8n, 8n, 11n), movRx64(6n, 8n, 9n), movRm(10n, 5n, -56n), leaRm(7n, 10n, 11n), movRm(2n, 5n, -96n), addRr(2n, 9n), shlRi(2n, 3n), addRr(7n, 2n), call("rt_rem_slot"), movRm(9n, 5n, -120n), addRi(9n, 1n), movMr(5n, -120n, 9n), jmp("rt_pvc_iloop"), xaRtActEmitPmapVecSeqOnto);
}

/** Advance chunk write offset and emit the sequential pmap-vec fallback loop. */
export function xaRtActEmitPmapVecSeqOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_pvc_idone"), movRm(1n, 5n, -96n), movRm(2n, 5n, -104n), addRr(1n, 2n), movMr(5n, -96n, 1n), movRm(9n, 5n, -112n), addRi(9n, 1n), movMr(5n, -112n, 9n), jmp("rt_pvc_cloop"), label("rt_pv_seq"), movRm(7n, 5n, -72n), call("rt_pool_alloc_vec_nil"), movMr(5n, -56n, 0n), movRi(0n, 0n), movMr(5n, -112n, 0n), label("rt_pvs_seq_loop"), movRm(9n, 5n, -112n), movRm(6n, 5n, -72n), cmpRr(9n, 6n), jcc("ae", "rt_pvs_seq_done"), call("rt_sandbox_tick"), movRm(8n, 5n, -48n), leaRm(8n, 8n, 11n), movRx64(0n, 8n, 9n), movMr(5n, -64n, 0n), movRm(7n, 5n, -40n), movRi(6n, 1n), leaRm(2n, 5n, -64n), call("rt_call_clo_task"), movRr(6n, 0n), movRm(8n, 5n, -56n), leaRm(7n, 8n, 11n), movRm(9n, 5n, -112n), shlRi(9n, 3n), addRr(7n, 9n), call("rt_rem_slot"), movRm(9n, 5n, -112n), addRi(9n, 1n), movMr(5n, -112n, 9n), jmp("rt_pvs_seq_loop"), label("rt_pvs_seq_done"), movRm(0n, 5n, -56n), xaRtEpiOnto);
}

/** Emit rt_b_pfold: validate map/combine closures and dispatch empty or cons-list inputs. */
export function xaRtActEmitPfoldOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_b_pfold"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 4n), jcc("ne", "rt_act_err_not_fn"), movRr(0n, 6n), andRi(0n, 7n), cmpRi(0n, 4n), jcc("ne", "rt_act_err_not_fn"), cmpRi(1n, 7n), jcc("ne", "rt_pf_chk_pair"), movRr(0n, 2n), ret(), label("rt_pf_chk_pair"), movRr(0n, 1n), andRi(0n, 7n), cmpRi(0n, 1n), jcc("ne", "rt_pf_chk_str"), movRr(8n, 1n), movRi(9n, 0n), label("rt_pf_lcnt"), cmpRi(8n, 7n), jcc("e", "rt_pf_lcnt_ok"), movRr(0n, 8n), andRi(0n, 7n), cmpRi(0n, 1n), jcc("ne", "rt_err_pair"), addRi(9n, 1n), movRm(8n, 8n, 15n), jmp("rt_pf_lcnt"), label("rt_pf_lcnt_ok"), movRi(10n, 1n), jmp("rt_pf_have_len"), xaRtActEmitPfoldPrepOnto);
}

/** Validate tag-5 collection inputs (vec, i64/f64/f32/i32/u8 vectors) for pfold and short-circuit empty collections. */
export function xaRtActEmitPfoldPrepOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_pf_chk_str"), label("rt_pf_chk_t5"), cmpRi(0n, 5n), jcc("ne", "rt_err_type"), movRm(0n, 1n, -5n), andRi(0n, 248n), cmpRi(0n, 104n), jcc("e", "rt_pf_t5_ok"), cmpRi(0n, 136n), jcc("e", "rt_pf_t5_ok"), cmpRi(0n, 56n), jcc("e", "rt_pf_t5_ok"), cmpRi(0n, 88n), jcc("e", "rt_pf_t5_ok"), cmpRi(0n, 184n), jcc("e", "rt_pf_t5_ok"), cmpRi(0n, 248n), jcc("ne", "rt_err_type"), label("rt_pf_t5_ok"), movRm(9n, 1n, 3n), movRi(10n, 0n), label("rt_pf_have_len"), cmpRi(9n, 0n), jcc("ne", "rt_pf_go"), movRr(0n, 2n), ret(), xaRtActEmitPfoldBodyOnto);
}

/** Choose chunk count K = clamp(len/32, 1, 4096) and dispatch pfold to pool (converting lists to vecs) or sequential chunks. */
export function xaRtActEmitPfoldBodyOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_pf_go"), xaRtProWith(11n, 432n), movMr(5n, -40n, 7n), movMr(5n, -48n, 6n), movMr(5n, -56n, 2n), movMr(5n, -64n, 1n), movMr(5n, -104n, 9n), movMr(5n, -152n, 10n), movRr(0n, 9n), shrRi(0n, 5n), cmpRi(0n, 1n), jcc("ae", "rt_pf_k1"), movRi(0n, 1n), label("rt_pf_k1"), cmpRi(0n, 4096n), jcc("be", "rt_pf_k2"), movRi(0n, 4096n), label("rt_pf_k2"), movMr(5n, -112n, 0n), movRgs(0n, 320n), cmpRi(0n, 2n), jcc("e", "rt_pf_seq"), movRgs(0n, 272n), cmpRi(0n, 2n), jcc("e", "rt_pf_seq"), movRm(0n, 5n, -112n), cmpRi(0n, 2n), jcc("l", "rt_pf_seq"), call("rt_enter_multicore"), call("rt_pool_ensure_init"), xaRtActEmitLoadPoolOnto(8n), xaRtActEmitPoolTrylockOnto(40n, 9n, 4n, "rt_pf_seq"), movRm(1n, 5n, -152n), cmpRi(1n, 0n), jcc("e", "rt_pf_mkjob"), movRm(7n, 5n, -104n), call("rt_pool_alloc_vec_nil"), movMr(5n, -72n, 0n), movRi(0n, 0n), movMr(5n, -128n, 0n), xaRtActEmitPfoldL2vOnto);
}

/** Materialize a cons list into an indexed vector so parallel pfold chunks can read disjoint ranges without locking. */
export function xaRtActEmitPfoldL2vOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_pf_l2v"), movRm(9n, 5n, -128n), movRm(1n, 5n, -104n), cmpRr(9n, 1n), jcc("ae", "rt_pf_l2v_done"), movRm(8n, 5n, -64n), movRm(6n, 8n, 7n), movRm(10n, 8n, 15n), movMr(5n, -64n, 10n), movRm(7n, 5n, -72n), leaRm(7n, 7n, 11n), shlRi(9n, 3n), addRr(7n, 9n), call("rt_rem_slot"), movRm(9n, 5n, -128n), addRi(9n, 1n), movMr(5n, -128n, 9n), jmp("rt_pf_l2v"), label("rt_pf_l2v_done"), movRm(0n, 5n, -72n), movMr(5n, -64n, 0n), movRi(0n, 7n), movMr(5n, -72n, 0n), movRi(0n, 0n), movMr(5n, -152n, 0n), xaRtActEmitPfoldParOnto);
}

/** Configure a kind-4 chunked pfold job (passing collection, combine, identity, and map closure) and execute on level-0 pool. */
export function xaRtActEmitPfoldParOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_pf_mkjob"), xaRtActEmitLoadPoolOnto(8n), movRm(6n, 5n, -112n), movRi(7n, 4n), call("rt_pool_prep_job"), movMr(5n, -120n, 0n), movRm(1n, 5n, -64n), movMr(5n, -144n, 1n), movRm(1n, 5n, -48n), movMr(5n, -136n, 1n), movRm(1n, 5n, -56n), movMr(5n, -128n, 1n), leaRm(2n, 5n, -144n), movMr(0n, 24n, 2n), movRm(1n, 5n, -40n), movMr(0n, 56n, 1n), movRm(8n, 0n, 32n), movRm(9n, 5n, -104n), movRm(10n, 5n, -112n), xaRtActEmitChunkBoundsOnto("rt_pf"), movRm(7n, 5n, -120n), leaRm(6n, 5n, -528n), call("rt_pool_run_l0"), xaRtActEmitPfoldCombineOnto);
}

/**
 * Record the first trapped chunk index, decode the partial results of the chunks before it into a temporary vector,
 * free the unread results after it and keep its packed error (raised only when the combine reaches it, like the
 * sequential fold; rt_pf_unlk unpacks it once the job is released).
 */
export function xaRtActEmitPfoldCombineOnto(acc: unknown): unknown {
  return xaAsm(acc, movRm(2n, 5n, -120n), movRm(7n, 2n, 40n), movRm(6n, 5n, -112n), movRm(1n, 2n, 48n), movMr(5n, -152n, 1n), movRi(9n, 0n), label("rt_pf_ftscan"), cmpRr(9n, 6n), jcc("ae", "rt_pf_ftdone"), movRx64(10n, 7n, 9n), andRi(10n, 7n), cmpRi(10n, 3n), jcc("e", "rt_pf_ftdone"), addRi(9n, 1n), jmp("rt_pf_ftscan"), label("rt_pf_ftdone"), movMr(5n, -136n, 9n), movRm(7n, 5n, -112n), call("rt_pool_alloc_vec_nil"), movMr(5n, -72n, 0n), movRi(0n, 0n), movMr(5n, -128n, 0n), label("rt_pf_decl"), movRm(9n, 5n, -128n), movRm(6n, 5n, -112n), cmpRr(9n, 6n), jcc("ae", "rt_pf_unlk"), movRm(10n, 5n, -120n), movRm(10n, 10n, 40n), movRx64(7n, 10n, 9n), movRm(0n, 5n, -136n), cmpRr(9n, 0n), jcc("e", "rt_pf_dkeep"), jcc("a", "rt_pf_dskip"), call("rt_pool_dec_out"), movRr(6n, 0n), movRm(8n, 5n, -72n), leaRm(7n, 8n, 11n), movRm(9n, 5n, -128n), shlRi(9n, 3n), addRr(7n, 9n), call("rt_rem_slot"), jmp("rt_pf_dnext"), label("rt_pf_dkeep"), movMr(5n, -144n, 7n), jmp("rt_pf_dnext"), label("rt_pf_dskip"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 1n), jcc("e", "rt_pf_dfree"), cmpRi(0n, 3n), jcc("ne", "rt_pf_dnext"), label("rt_pf_dfree"), andRi(7n, -8n), call("rt_msg_free"), label("rt_pf_dnext"), movRm(9n, 5n, -128n), addRi(9n, 1n), movMr(5n, -128n, 9n), jmp("rt_pf_decl"), xaRtActEmitPfoldCombine2Onto);
}

/** Release pool lock, left-combine chunk partials in deterministic order via combine closure, or re-raise first chunk trap. */
export function xaRtActEmitPfoldCombine2Onto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_pf_unlk"), movRm(6n, 5n, -152n), cmpRi(6n, 0n), jcc("e", "rt_pf_nomun"), movRm(7n, 5n, -120n), movRi(0n, 11n), syscall(), label("rt_pf_nomun"), xaRtActEmitLoadPoolOnto(8n), movRi(0n, 0n), movMr(8n, 40n, 0n), xaRtActEmitGs432MaskOnto(0n, -5n), movRi(0n, 0n), movMr(5n, -152n, 0n), movRm(0n, 5n, -136n), movRm(6n, 5n, -112n), cmpRr(0n, 6n), jcc("ae", "rt_pf_noerr"), movRm(7n, 5n, -144n), movRr(0n, 7n), andRi(0n, -8n), cmpRi(0n, 0n), jcc("e", "rt_pf_noerr"), movRgs(1n, 320n), cmpRi(1n, 2n), jcc("e", "rt_pf_uplain"), xaRtActSaveGsList(xaRtActCatchGsList(), 5n, -440n, -8n, 8n), xaRtActEmitCatchInstallOnto("rt_pf_ucatch", -448n), movRm(7n, 5n, -144n), movRr(0n, 7n), andRi(0n, -8n), movGsr(69656n, 0n), call("rt_pool_dec_out"), movMr(5n, -40n, 0n), movRi(0n, 0n), movGsr(69656n, 0n), jmp("rt_pf_urst"), label("rt_pf_ucatch"), movRi(0n, 1n), movMr(5n, -152n, 0n), label("rt_pf_urst"), xaRtActRstGsList(xaRtActCatchGsList(), 5n, -440n, -8n, 8n), jmp("rt_pf_noerr"), label("rt_pf_uplain"), movGsr(69656n, 0n), call("rt_pool_dec_out"), movMr(5n, -40n, 0n), movRi(0n, 0n), movGsr(69656n, 0n), label("rt_pf_noerr"), movRm(8n, 5n, -72n), leaRm(8n, 8n, 11n), movRm(0n, 8n, 0n), movMr(5n, -56n, 0n), movRm(0n, 5n, -136n), cmpRi(0n, 0n), jcc("ne", "rt_pf_cmb1"), movRi(9n, 0n), jmp("rt_pf_raise"), label("rt_pf_cmb1"), movRi(0n, 1n), movMr(5n, -128n, 0n), label("rt_pf_cmbl"), movRm(9n, 5n, -128n), movRm(6n, 5n, -112n), cmpRr(9n, 6n), jcc("ae", "rt_pf_ret"), movRm(0n, 5n, -136n), cmpRr(9n, 0n), jcc("e", "rt_pf_raise"), movRm(0n, 5n, -56n), movMr(5n, -96n, 0n), movRm(8n, 5n, -72n), leaRm(8n, 8n, 11n), movRx64(1n, 8n, 9n), movMr(5n, -88n, 1n), movRm(7n, 5n, -48n), movRi(6n, 2n), leaRm(2n, 5n, -96n), call("rt_call_clo_task"), movMr(5n, -56n, 0n), movRm(9n, 5n, -128n), addRi(9n, 1n), movMr(5n, -128n, 9n), jmp("rt_pf_cmbl"), label("rt_pf_ret"), movRm(0n, 5n, -56n), xaRtEpiOnto, label("rt_pf_raise"), movRm(0n, 5n, -152n), cmpRi(0n, 0n), jcc("ne", "rt_pf_raise_oom"), movRm(0n, 5n, -144n), andRi(0n, -8n), cmpRi(0n, 0n), jcc("ne", "rt_pf_raise2"), label("rt_pf_raise_oom"), call("rt_gc_oom"), label("rt_pf_raise2"), movRm(0n, 5n, -40n), movMr(5n, -80n, 0n), movRi(7n, 1n), leaRm(6n, 5n, -80n), call("rt_b_error"), xaRtActEmitPfoldSeqOnto);
}

/** Emit sequential pfold matching the exact K-chunk associative reduction order of parallel pfold. */
export function xaRtActEmitPfoldSeqOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_pf_seq"), movRi(0n, 0n), movMr(5n, -120n, 0n), movMr(5n, -128n, 0n), label("rt_pf_schunk"), movRm(0n, 5n, -120n), addRi(0n, 1n), movRm(9n, 5n, -104n), movRi(2n, 0n), mulR(9n), movRm(10n, 5n, -112n), divR(10n), movMr(5n, -136n, 0n), movRm(0n, 5n, -56n), movMr(5n, -72n, 0n), label("rt_pf_sloop"), movRm(9n, 5n, -128n), movRm(6n, 5n, -136n), cmpRr(9n, 6n), jcc("ae", "rt_pf_sdone"), call("rt_sandbox_tick"), movRm(9n, 5n, -128n), movRm(1n, 5n, -152n), cmpRi(1n, 0n), jcc("e", "rt_pf_sarr"), movRm(8n, 5n, -64n), movRm(0n, 8n, 7n), movRm(10n, 8n, 15n), movMr(5n, -64n, 10n), jmp("rt_pf_selem"), label("rt_pf_sarr"), movRm(7n, 5n, -64n), movRr(6n, 9n), call("rt_pool_coll_elem"), label("rt_pf_selem"), movMr(5n, -96n, 0n), movRm(7n, 5n, -40n), movRi(6n, 1n), leaRm(2n, 5n, -96n), call("rt_call_clo_task"), movMr(5n, -88n, 0n), movRm(0n, 5n, -72n), movMr(5n, -96n, 0n), movRm(7n, 5n, -48n), movRi(6n, 2n), leaRm(2n, 5n, -96n), call("rt_call_clo_task"), movMr(5n, -72n, 0n), movRm(9n, 5n, -128n), addRi(9n, 1n), movMr(5n, -128n, 9n), jmp("rt_pf_sloop"), label("rt_pf_sdone"), movRm(0n, 5n, -120n), cmpRi(0n, 0n), jcc("ne", "rt_pf_scomb"), movRm(0n, 5n, -72n), movMr(5n, -80n, 0n), jmp("rt_pf_snext"), label("rt_pf_scomb"), movRm(0n, 5n, -80n), movMr(5n, -96n, 0n), movRm(0n, 5n, -72n), movMr(5n, -88n, 0n), movRm(7n, 5n, -48n), movRi(6n, 2n), leaRm(2n, 5n, -96n), call("rt_call_clo_task"), movMr(5n, -80n, 0n), label("rt_pf_snext"), movRm(0n, 5n, -120n), addRi(0n, 1n), movMr(5n, -120n, 0n), movRm(6n, 5n, -112n), cmpRr(0n, 6n), jcc("b", "rt_pf_schunk"), movRm(0n, 5n, -80n), xaRtEpiOnto);
}

/** Emit rt_b_par_run: validate vector of 0-arg thunks and short-circuit empty vectors. */
export function xaRtActEmitParRunOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_b_par_run"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 5n), jcc("ne", "rt_err_type"), movRm(0n, 7n, -5n), andRi(0n, 248n), cmpRi(0n, 104n), jcc("ne", "rt_err_type"), movRm(9n, 7n, 3n), leaRm(8n, 7n, 11n), movRi(1n, 0n), label("rt_pr_vchk"), cmpRr(1n, 9n), jcc("ae", "rt_pr_vok"), movRx64(0n, 8n, 1n), andRi(0n, 7n), cmpRi(0n, 4n), jcc("ne", "rt_act_err_not_fn"), addRi(1n, 1n), jmp("rt_pr_vchk"), label("rt_pr_vok"), cmpRi(9n, 0n), jcc("ne", "rt_pr_go"), movRi(7n, 0n), jmp("rt_pool_alloc_vec_nil"), xaRtActEmitParRunDispOnto);
}

/** Dispatch par-run to sequential (sandbox/<=1 thunk), level-1 nested pool (from inside worker), or level-0 pool. */
export function xaRtActEmitParRunDispOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_pr_go"), xaRtProWith(5n, 400n), movMr(5n, -40n, 7n), movRi(0n, 7n), movMr(5n, -48n, 0n), movMr(5n, -56n, 9n), movRgs(0n, 320n), cmpRi(0n, 2n), jcc("e", "rt_pr_seq"), cmpRi(9n, 1n), jcc("le", "rt_pr_seq"), movRgs(0n, 272n), cmpRi(0n, 2n), jcc("e", "rt_pr_try_nest"), call("rt_enter_multicore"), call("rt_pool_ensure_init"), xaRtActEmitLoadPoolOnto(8n), xaRtActEmitPoolTrylockOnto(40n, 9n, 4n, "rt_pr_seq"), movRi(7n, 1n), movRm(6n, 5n, -56n), call("rt_pool_prep_job"), movMr(5n, -64n, 0n), xaRtActEmitParRunL0Onto);
}

/** Populate level-0 kind-1 thunk job inputs, run on pool, and check for trapped errors. */
export function xaRtActEmitParRunL0Onto(acc: unknown): unknown {
  return xaAsm(acc, movRm(8n, 5n, -40n), leaRm(8n, 8n, 11n), movRm(10n, 0n, 32n), movRm(11n, 5n, -56n), movRi(9n, 0n), label("rt_pr0_fill"), cmpRr(9n, 11n), jcc("ae", "rt_pr0_run"), movRx64(1n, 8n, 9n), movXr64(10n, 9n, 1n), addRi(9n, 1n), jmp("rt_pr0_fill"), label("rt_pr0_run"), movRm(7n, 5n, -64n), leaRm(6n, 5n, -448n), call("rt_pool_run_l0"), movRm(2n, 5n, -64n), movRm(7n, 2n, 40n), movRm(6n, 5n, -56n), movRm(1n, 2n, 48n), movMr(5n, -72n, 1n), xaRtActEmitLoadPoolOnto(8n), leaRm(8n, 8n, 40n), call("rt_pool_check_traps"), xaRtActEmitParRunDecOnto);
}

/** Decode level-0 par-run outputs into the result vector via rt_rem_slot write barriers. */
export function xaRtActEmitParRunDecOnto(acc: unknown): unknown {
  return xaAsm(acc, movRm(7n, 5n, -56n), call("rt_pool_alloc_vec_nil"), movMr(5n, -48n, 0n), movRi(0n, 0n), movMr(5n, -80n, 0n), label("rt_pr0_decl"), movRm(9n, 5n, -80n), movRm(6n, 5n, -56n), cmpRr(9n, 6n), jcc("ae", "rt_pr0_done"), movRm(10n, 5n, -64n), movRm(10n, 10n, 40n), movRx64(7n, 10n, 9n), call("rt_pool_dec_out"), movRr(6n, 0n), movRm(8n, 5n, -48n), leaRm(7n, 8n, 11n), movRm(9n, 5n, -80n), shlRi(9n, 3n), addRr(7n, 9n), call("rt_rem_slot"), movRm(9n, 5n, -80n), addRi(9n, 1n), movMr(5n, -80n, 9n), jmp("rt_pr0_decl"), xaRtActEmitParRunL0FinOnto);
}

/** Unmap dynamic par-run job buffer if allocated, release level-0 lock, and return result vector. */
export function xaRtActEmitParRunL0FinOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_pr0_done"), movRm(6n, 5n, -72n), cmpRi(6n, 0n), jcc("e", "rt_pr0_unlk"), movRm(7n, 5n, -64n), movRi(0n, 11n), syscall(), label("rt_pr0_unlk"), xaRtActEmitLoadPoolOnto(8n), movRi(0n, 0n), movMr(8n, 40n, 0n), xaRtActEmitGs432MaskOnto(0n, -5n), movRm(0n, 5n, -48n), xaRtEpiOnto, xaRtActEmitParRunNestOnto);
}

/** Set up a level-1 nested par-run job (<=16 thunks, non-nested depth) inside the pool's inline level-1 slot. */
export function xaRtActEmitParRunNestOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_pr_try_nest"), movRgs(0n, 65472n), cmpRi(0n, 0n), jcc("ne", "rt_pr_seq"), movRm(9n, 5n, -56n), cmpRi(9n, 16n), jcc("a", "rt_pr_seq"), xaRtActEmitLoadPoolOnto(8n), xaRtActEmitPoolTrylockOnto(2176n, 1n, 8n, "rt_pr_seq"), movRi(0n, 0n), movMr(8n, 2192n, 0n), leaRm(3n, 8n, 2208n), movMr(5n, -64n, 3n), movRi(0n, 1n), movMr(3n, 0n, 0n), movMr(3n, 8n, 9n), movRi(0n, 0n), movMr(3n, 16n, 0n), movMr(3n, 24n, 0n), leaRm(10n, 8n, 2272n), movMr(3n, 32n, 10n), leaRm(11n, 8n, 2400n), movMr(3n, 40n, 11n), movMr(3n, 48n, 0n), movMr(3n, 56n, 0n), xaRtActEmitParRunNest2Onto);
}

/** Copy level-1 thunks, swap to nested scratch heap, publish level-1 job pointer, and wake idle workers. */
export function xaRtActEmitParRunNest2Onto(acc: unknown): unknown {
  return xaAsm(acc, movRr(7n, 11n), movRr(6n, 9n), call("rt_pool_zero_qwords"), movRm(8n, 5n, -40n), leaRm(8n, 8n, 11n), movRm(3n, 5n, -64n), movRm(10n, 3n, 32n), movRm(11n, 5n, -56n), movRi(9n, 0n), label("rt_prn_fill"), cmpRr(9n, 11n), jcc("ae", "rt_prn_pub"), movRx64(1n, 8n, 9n), movXr64(10n, 9n, 1n), addRi(9n, 1n), jmp("rt_prn_fill"), label("rt_prn_pub"), leaRm(7n, 5n, -448n), call("rt_pool_enter_nest_steal"), xaRtActEmitLoadPoolOnto(8n), movRm(3n, 5n, -64n), movMr(8n, 2184n, 3n), movRi(0n, 1n), lockXaddMr(8n, 32n, 0n), leaRm(7n, 8n, 32n), movRm(2n, 8n, 16n), xaRtActEmitFutexOnto(129n), xaRtActEmitParRunNestWaitOnto);
}

/** Steal level-1 thunks locally and futex-wait until all N nested tasks complete. */
export function xaRtActEmitParRunNestWaitOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_prn_steal"), movRm(8n, 5n, -64n), movRi(0n, 1n), lockXaddMr(8n, 16n, 0n), movRm(9n, 8n, 8n), cmpRr(0n, 9n), jcc("ae", "rt_prn_wdone"), movRr(7n, 8n), movRr(6n, 0n), call("rt_pool_exec_task"), xaRtActEmitLoadPoolOnto(8n), movRi(0n, 1n), lockXaddMr(8n, 2192n, 0n), jmp("rt_prn_steal"), label("rt_prn_wdone"), xaRtActEmitLoadPoolOnto(8n), movRm(2n, 8n, 2192n), movRm(9n, 5n, -56n), cmpRr(2n, 9n), jcc("ae", "rt_prn_clr"), leaRm(7n, 8n, 2192n), xaRtActEmitFutexOnto(128n), jmp("rt_prn_wdone"), xaRtActEmitParRunNestFinOnto);
}

/** Clear level-1 job pointer, drain active helpers, restore worker heap, and check level-1 task traps. */
export function xaRtActEmitParRunNestFinOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_prn_clr"), xaRtActEmitLoadPoolOnto(8n), movRi(0n, 0n), lockXchgMr(8n, 2184n, 0n), label("rt_prn_whlp"), xaRtActEmitLoadPoolOnto(8n), movRm(2n, 8n, 2200n), cmpRi(2n, 0n), jcc("e", "rt_prn_exit"), leaRm(7n, 8n, 2200n), xaRtActEmitFutexOnto(128n), jmp("rt_prn_whlp"), label("rt_prn_exit"), leaRm(7n, 5n, -448n), call("rt_pool_exit_steal"), movRm(2n, 5n, -64n), movRm(7n, 2n, 40n), movRm(6n, 5n, -56n), movRi(1n, 0n), xaRtActEmitLoadPoolOnto(8n), leaRm(8n, 8n, 2176n), call("rt_pool_check_traps"), xaRtActEmitParRunNdecOnto);
}

/** Decode level-1 nested par-run task outputs into the result vector via write barriers. */
export function xaRtActEmitParRunNdecOnto(acc: unknown): unknown {
  return xaAsm(acc, movRm(7n, 5n, -56n), call("rt_pool_alloc_vec_nil"), movMr(5n, -48n, 0n), movRi(0n, 0n), movMr(5n, -80n, 0n), label("rt_prn_decl"), movRm(9n, 5n, -80n), movRm(6n, 5n, -56n), cmpRr(9n, 6n), jcc("ae", "rt_prn_done"), movRm(10n, 5n, -64n), movRm(10n, 10n, 40n), movRx64(7n, 10n, 9n), call("rt_pool_dec_out"), movRr(6n, 0n), movRm(8n, 5n, -48n), leaRm(7n, 8n, 11n), movRm(9n, 5n, -80n), shlRi(9n, 3n), addRr(7n, 9n), call("rt_rem_slot"), movRm(9n, 5n, -80n), addRi(9n, 1n), movMr(5n, -80n, 9n), jmp("rt_prn_decl"), xaRtActEmitParRunSeqOnto);
}

/** Release level-1 lock and emit the sequential par-run fallback executing thunks via rt_call_clo_task. */
export function xaRtActEmitParRunSeqOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_prn_done"), xaRtActEmitLoadPoolOnto(8n), movRi(0n, 0n), movMr(8n, 2176n, 0n), xaRtActEmitGs432MaskOnto(0n, -9n), movRm(0n, 5n, -48n), xaRtEpiOnto, label("rt_pr_seq"), movRm(7n, 5n, -56n), call("rt_pool_alloc_vec_nil"), movMr(5n, -48n, 0n), movRi(0n, 0n), movMr(5n, -80n, 0n), label("rt_prs_loop"), movRm(9n, 5n, -80n), movRm(6n, 5n, -56n), cmpRr(9n, 6n), jcc("ae", "rt_prs_done"), call("rt_sandbox_tick"), movRm(8n, 5n, -40n), leaRm(8n, 8n, 11n), movRx64(7n, 8n, 9n), movRi(6n, 0n), movRr(2n, 4n), call("rt_call_clo_task"), movRr(6n, 0n), movRm(8n, 5n, -48n), leaRm(7n, 8n, 11n), movRm(9n, 5n, -80n), shlRi(9n, 3n), addRr(7n, 9n), call("rt_rem_slot"), movRm(9n, 5n, -80n), addRi(9n, 1n), movMr(5n, -80n, 9n), jmp("rt_prs_loop"), label("rt_prs_done"), movRm(0n, 5n, -48n), xaRtEpiOnto);
}

/** Emit rt_b_future: validate thunk and create a deferred (state=1) future inside sandboxes or enqueue asynchronously otherwise. */
export function xaRtActEmitFuturesOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_b_future"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 4n), jcc("ne", "rt_act_err_not_fn"), movRgs(0n, 320n), cmpRi(0n, 2n), jcc("ne", "rt_fut_async"), xaRtProWith(4n, 8n), movMr(5n, -40n, 7n), movRi(7n, 24n), call("rt_alloc"), movMr(5n, -48n, 0n), movRi(1n, 6320n), movMr(0n, 0n, 1n), movRi(1n, 1n), movMr(0n, 16n, 1n), leaRm(7n, 0n, 8n), movRm(6n, 5n, -40n), call("rt_rem_slot"), movRm(0n, 5n, -48n), addRi(0n, 5n), xaRtEpiOnto, xaRtActEmitFuturesAsyncOnto);
}

/** Pack a capturing thunk closure into an rt_xfer image and initialize a refcounted (refcnt=2) 4 KiB future control block. */
export function xaRtActEmitFuturesAsyncOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_fut_async"), xaRtProWith(4n, 40n), movMr(5n, -40n, 7n), call("rt_enter_multicore"), call("rt_pool_ensure_init"), movRm(8n, 5n, -40n), movRm(9n, 8n, 20n), cmpRi(9n, 0n), jcc("g", "rt_fa_enc"), movRm(9n, 8n, 28n), cmpRi(9n, 7n), jcc("e", "rt_fa_noenv"), label("rt_fa_enc"), movRr(7n, 8n), call("rt_xfer_pack"), cmpRi(0n, 0n), jcc("e", "rt_xfer_raise"), movMr(5n, -56n, 0n), jmp("rt_fa_blk"), label("rt_fa_noenv"), movRi(0n, 0n), movMr(5n, -56n, 0n), label("rt_fa_blk"), movRi(7n, 0n), call("rt_msg_alloc"), movMr(5n, -48n, 0n), movRi(1n, 0n), movMr(0n, 0n, 1n), movMr(0n, 40n, 1n), movRm(8n, 5n, -40n), movRm(1n, 8n, 4n), movMr(0n, 8n, 1n), movRm(1n, 8n, 12n), movMr(0n, 16n, 1n), movRm(1n, 8n, 20n), movMr(0n, 24n, 1n), movRm(1n, 5n, -56n), movMr(0n, 32n, 1n), movRi(1n, 2n), movMr(0n, 48n, 1n), movRi(1n, 0n), movMr(0n, 56n, 1n), xaRtActEmitFuturesRingOnto);
}

/** Enqueue a future control block into the 256-slot thread-pool future ring and futex-wake one idle worker. */
export function xaRtActEmitFuturesRingOnto(acc: unknown): unknown {
  return xaAsm(acc, xaRtActEmitLoadPoolOnto(8n), leaRm(7n, 8n, 2552n), call("rt_act_spin_lock"), xaRtActEmitLoadPoolOnto(8n), movRm(9n, 8n, 2528n), cmpRi(9n, 0n), jcc("ne", "rt_far_have"), movRi(7n, 2048n), call("rt_perm_alloc"), xaRtActEmitLoadPoolOnto(8n), movMr(8n, 2528n, 0n), movRr(9n, 0n), label("rt_far_have"), movRm(10n, 8n, 2536n), movRm(11n, 8n, 2544n), movRr(1n, 11n), subRr(1n, 10n), cmpRi(1n, 256n), jcc("ae", "rt_far_full"), movRr(2n, 11n), andRi(2n, 255n), movRm(0n, 5n, -48n), movXr64(9n, 2n, 0n), addRi(11n, 1n), movMr(8n, 2544n, 11n), leaRm(7n, 8n, 2552n), call("rt_act_spin_unlock"), xaRtActEmitLoadPoolOnto(8n), movRi(0n, 1n), lockXaddMr(8n, 32n, 0n), leaRm(7n, 8n, 32n), movRi(2n, 1n), xaRtActEmitFutexOnto(129n), jmp("rt_fa_alloc_obj"), xaRtActEmitFuturesRing2Onto);
}

/** Fall back to a lazy (state=1) future when the ring is full (restoring slab headers before freeing), then allocate the tag-5 future. */
export function xaRtActEmitFuturesRing2Onto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_far_full"), leaRm(7n, 8n, 2552n), call("rt_act_spin_unlock"), movRm(7n, 5n, -48n), movRi(1n, 4096n), movMr(7n, 8n, 1n), movRi(1n, 0n), movMr(7n, 16n, 1n), call("rt_msg_free"), movRm(7n, 5n, -56n), call("rt_msg_free"), movRi(0n, 1n), movMr(5n, -48n, 0n), label("rt_fa_alloc_obj"), movRi(7n, 24n), call("rt_alloc"), movRi(1n, 6320n), movMr(0n, 0n, 1n), movRm(1n, 5n, -48n), movMr(0n, 16n, 1n), cmpRi(1n, 1n), jcc("e", "rt_fa_lazy_slot"), movRi(1n, 7n), movMr(0n, 8n, 1n), addRi(0n, 5n), xaRtEpiOnto, label("rt_fa_lazy_slot"), movMr(5n, -56n, 0n), leaRm(7n, 0n, 8n), movRm(6n, 5n, -40n), call("rt_rem_slot"), movRm(0n, 5n, -56n), addRi(0n, 5n), xaRtEpiOnto, xaRtActEmitForceOnto);
}

/** Emit rt_b_force: return cached value (state 0), run lazy thunk (state 1), or CAS-steal pending async future (state 0->1). */
export function xaRtActEmitForceOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_b_force"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 5n), jcc("ne", "rt_err_not_future"), movRm(0n, 7n, -5n), andRi(0n, 248n), cmpRi(0n, 176n), jcc("ne", "rt_err_not_future"), movRm(8n, 7n, 11n), cmpRi(8n, 0n), jcc("ne", "rt_bfo_chk1"), movRm(0n, 7n, 3n), ret(), label("rt_bfo_chk1"), cmpRi(8n, 1n), jcc("ne", "rt_bfo_blk"), movRm(7n, 7n, 3n), movRi(6n, 0n), movRr(2n, 4n), jmp("rt_call_clo_task"), label("rt_bfo_blk"), xaRtProWith(5n, 16n), movMr(5n, -48n, 7n), movMr(5n, -56n, 8n), movRm(0n, 8n, 0n), cmpRi(0n, 0n), jcc("ne", "rt_bfo_wait"), movRgs(1n, 320n), cmpRi(1n, 2n), jcc("e", "rt_bfo_sb_pend_err"), movRi(9n, 1n), lockCmpxchgMr(8n, 0n, 9n), jcc("ne", "rt_bfo_wait"), movRr(7n, 8n), call("rt_pool_exec_future"), jmp("rt_bfo_wait"), xaRtActEmitForceWaitOnto);
}

/** Futex-wait on a running async future (rejecting pending external futures inside sandbox) and unpack value (2) or re-raise error (3). */
export function xaRtActEmitForceWaitOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_bfo_wait"), movRm(8n, 5n, -56n), movRm(2n, 8n, 0n), cmpRi(2n, 2n), jcc("e", "rt_bfo_done2"), cmpRi(2n, 3n), jcc("e", "rt_bfo_done3"), movRgs(0n, 320n), cmpRi(0n, 2n), jcc("e", "rt_bfo_sb_pend_err"), leaRm(7n, 8n, 0n), xaRtActEmitFutexOnto(128n), jmp("rt_bfo_wait"), label("rt_bfo_sb_pend_err"), leaRip(7n, "rt_msg_sb_ext_fut"), jmp("rt_fatal"), label("rt_bfo_done2"), movRm(7n, 8n, 40n), call("rt_pool_dec_out_keep"), movMr(5n, -40n, 0n), jmp("rt_bfo_cache"), label("rt_bfo_done3"), movRm(7n, 8n, 40n), andRi(7n, -8n), call("rt_xfer_unpack"), movMr(5n, -40n, 0n), movRi(7n, 1n), leaRm(6n, 5n, -40n), call("rt_b_error"), xaRtEpiOnto, xaRtActEmitForceCacheOnto);
}

/**
 * Successful force of an unshared block (never sent to another thread; an arena is not active): cache the value in the
 * future object (state 0), free the result message and drop the owner's reference. The pool ring holds the other
 * reference until a worker pops the block, so a block is returned to the slab only when both are gone.
 */
export function xaRtActEmitForceCacheOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_bfo_cache"), movRm(8n, 5n, -56n), movRm(1n, 8n, 56n), cmpRi(1n, 0n), jcc("ne", "rt_bfo_ret"), movRgs(0n, 65496n), cmpRi(0n, 0n), jcc("ne", "rt_bfo_ret"), movRm(7n, 5n, -48n), andRi(7n, -8n), movRgs(1n, 16n), cmpRr(7n, 1n), jcc("b", "rt_bfo_cold"), cmpRr(7n, 12n), jcc("b", "rt_bfo_cown"), label("rt_bfo_cold"), movRgs(1n, 40n), cmpRr(7n, 1n), jcc("b", "rt_bfo_ret"), movRgs(1n, 56n), cmpRr(7n, 1n), jcc("ae", "rt_bfo_ret"), label("rt_bfo_cown"), movRm(7n, 5n, -48n), movRm(1n, 7n, 11n), cmpRr(1n, 8n), jcc("ne", "rt_bfo_ret"), movRr(7n, 8n), call("rt_fut_free_res"), movRm(7n, 5n, -48n), leaRm(7n, 7n, 3n), movRm(6n, 5n, -40n), call("rt_rem_slot"), movRm(7n, 5n, -48n), movRi(1n, 0n), movMr(7n, 11n, 1n), movRm(7n, 5n, -56n), call("rt_fut_unref"), label("rt_bfo_ret"), movRm(0n, 5n, -40n), xaRtEpiOnto, label("rt_fut_free_res"), movRm(0n, 7n, 40n), testRi(0n, 7n), jcc("e", "rt_ffr_none"), cmpRi(0n, 7n), jcc("e", "rt_ffr_none"), movRi(1n, 0n), movMr(7n, 40n, 1n), movRr(7n, 0n), andRi(7n, -8n), jmp("rt_msg_free"), label("rt_ffr_none"), ret(), label("rt_fut_unref"), movRi(0n, -1n), lockXaddMr(7n, 48n, 0n), cmpRi(0n, 1n), jcc("ne", "rt_fur_ret"), push(7n), call("rt_fut_free_res"), pop(7n), movRi(1n, 4096n), movMr(7n, 8n, 1n), movRi(1n, 0n), movMr(7n, 16n, 1n), jmp("rt_msg_free"), label("rt_fur_ret"), ret(), xaRtActEmitFuturepOnto);
}

/** Emit rt_b_futurep: return t iff argument is a tag-5 heap object with future subtag 176. */
export function xaRtActEmitFuturepOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_b_futurep"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 5n), jcc("ne", "rt_act_ret_nil"), movRm(0n, 7n, -5n), andRi(0n, 248n), cmpRi(0n, 176n), jcc("e", "rt_act_ret_t"), jmp("rt_act_ret_nil"));
}

/** Emit rt_pool_run_avx2: fast guard rejecting sandbox/nested-pool/<=1-chunk native AVX2 parallel dispatch. */
export function xaRtActEmitPoolAvx2Onto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_pool_run_avx2"), movRgs(0n, 320n), cmpRi(0n, 2n), jcc("e", "rt_pra_no"), movRgs(0n, 272n), cmpRi(0n, 2n), jcc("e", "rt_pra_no"), cmpRi(6n, 1n), jcc("g", "rt_pra_go"), label("rt_pra_no"), movRi(0n, 0n), ret(), xaRtActEmitPoolAvx2BodyOnto);
}

/** Ensure multicore/pool initialization and try-acquire level-0 lock for native kind-2 AVX2 chunk execution. */
export function xaRtActEmitPoolAvx2BodyOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_pra_go"), xaRtProWith(3n, 48n), movMr(5n, -40n, 7n), movMr(5n, -48n, 6n), movMr(5n, -56n, 2n), movRrip(0n, "rt_multicore_active"), cmpRi(0n, 0n), jcc("ne", "rt_pra_init"), movRgs(0n, 104n), movRgs(1n, 112n), orRr(0n, 1n), cmpRi(0n, 0n), jcc("ne", "rt_pra_init"), call("rt_enter_multicore"), label("rt_pra_init"), call("rt_pool_ensure_init"), xaRtActEmitLoadPoolOnto(8n), movMr(5n, -64n, 8n), movRm(9n, 8n, 16n), cmpRi(9n, 0n), jcc("e", "rt_pra_ret0"), xaRtActEmitPoolTrylockOnto(40n, 9n, 4n, "rt_pra_ret0"), jmp("rt_pra_pub"), label("rt_pra_ret0"), movRi(0n, 0n), xaRtEpiOnto, xaRtActEmitPoolAvx2RunOnto);
}

/** Publish a kind-2 native kernel job (function pointer + arg struct + chunk count) and futex-wake pool workers. */
export function xaRtActEmitPoolAvx2RunOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_pra_pub"), movRm(8n, 5n, -64n), leaRm(3n, 8n, 64n), movMr(5n, -72n, 3n), movRi(0n, 2n), movMr(3n, 0n, 0n), movRm(1n, 5n, -48n), movMr(3n, 8n, 1n), movRi(0n, 0n), movMr(3n, 16n, 0n), movMr(3n, 24n, 0n), movRm(1n, 5n, -56n), movMr(3n, 32n, 1n), movMr(3n, 40n, 0n), movMr(3n, 48n, 0n), movRm(1n, 5n, -40n), movMr(3n, 56n, 1n), movMr(8n, 48n, 0n), movMr(8n, 24n, 3n), movRi(0n, 1n), lockXaddMr(8n, 2144n, 0n), movRi(0n, 1n), lockXaddMr(8n, 32n, 0n), leaRm(7n, 8n, 32n), movRm(2n, 8n, 16n), xaRtActEmitFutexOnto(129n), xaRtActEmitPoolAvx2StealOnto);
}

/** Run native AVX2 chunks directly on the caller (no heap swap needed), wait for workers, and release level-0 lock. */
export function xaRtActEmitPoolAvx2StealOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_pra_steal"), movRm(8n, 5n, -72n), movRi(0n, 1n), lockXaddMr(8n, 16n, 0n), movRm(2n, 5n, -48n), cmpRr(0n, 2n), jcc("ae", "rt_pra_wait"), movRm(7n, 5n, -56n), movRr(6n, 0n), movRm(10n, 5n, -40n), callR(10n), jmp("rt_pra_steal"), label("rt_pra_wait"), movRm(8n, 5n, -64n), movRm(2n, 8n, 48n), movRm(9n, 8n, 16n), cmpRr(2n, 9n), jcc("ae", "rt_pra_done"), leaRm(7n, 8n, 48n), xaRtActEmitFutexOnto(128n), jmp("rt_pra_wait"), label("rt_pra_done"), movRm(8n, 5n, -64n), movRi(0n, 0n), movMr(8n, 24n, 0n), movMr(8n, 40n, 0n), xaRtActEmitGs432MaskOnto(0n, -5n), movRi(0n, 1n), xaRtEpiOnto);
}

/** Assemble the complete thread-pool subsystem: scratch heaps, codecs, task/future runners, pmap, pmap-vec, pfold, par-run, futures, and AVX2 pool. */
export function xaRtActEmitPoolPmapOnto(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaRtActEmitPoolHeapOnto(__th_1);
  const __th_3 = xaRtActEmitPoolCodecOnto(__th_2);
  const __th_4 = xaRtActEmitPoolExecTaskOnto(__th_3);
  const __th_5 = xaRtActEmitPoolExecFutOnto(__th_4);
  const __th_6 = xaRtActEmitPoolInitOnto(__th_5);
  const __th_7 = xaRtActEmitPoolWorkerOnto(__th_6);
  const __th_8 = xaRtActEmitPmapOnto(__th_7);
  const __th_9 = xaRtActEmitPmapVecOnto(__th_8);
  const __th_10 = xaRtActEmitPfoldOnto(__th_9);
  const __th_11 = xaRtActEmitParRunOnto(__th_10);
  const __th_12 = xaRtActEmitFuturesOnto(__th_11);
  return xaRtActEmitPoolAvx2Onto(__th_12);
}

/** Emit a NUL-terminated 8-byte-aligned ASCII string literal in .data for isolated-sandbox paths and diagnostics. */
export function xaRtActEmitIsoCstrOnto(lbl: unknown, text: unknown, acc: unknown): unknown {
  return xaAsm(acc, label(lbl), ascii(text), zeroBytes(1n), align8());
}

/** Pack one 8-byte classic BPF sock_filter instruction (code, jt, jf, k) as a little-endian .data quad. */
export function xaRtActEmitIsoBpfIns(code: unknown, jt: unknown, jf: unknown, k: unknown, acc: unknown): unknown {
  const lo = (code + ((jt * 65536n) + (jf * 16777216n)));
  const q = (lo + (k * 4294967296n));
  return xaAsm(acc, quadData(q));
}

/** Emit the 35-instruction seccomp-BPF filter restricting isolated sandbox workers to read(0), write(1), anon mmap/mprotect(no W+X)/munmap, and exit. */
export function xaRtActEmitIsoBpfOnto(acc: unknown): unknown {
  return xaAsm(acc, align8(), label("rt_iso_seccomp_bpf"), xaRtActEmitIsoBpfIns(32n, 0n, 0n, 4n), xaRtActEmitIsoBpfIns(21n, 0n, 32n, 3221225534n), xaRtActEmitIsoBpfIns(32n, 0n, 0n, 0n), xaRtActEmitIsoBpfIns(21n, 6n, 0n, 0n), xaRtActEmitIsoBpfIns(21n, 9n, 0n, 1n), xaRtActEmitIsoBpfIns(21n, 12n, 0n, 9n), xaRtActEmitIsoBpfIns(21n, 21n, 0n, 10n), xaRtActEmitIsoBpfIns(21n, 25n, 0n, 11n), xaRtActEmitIsoBpfIns(21n, 24n, 0n, 60n), xaRtActEmitIsoBpfIns(21n, 23n, 24n, 231n), xaRtActEmitIsoBpfIns(32n, 0n, 0n, 20n), xaRtActEmitIsoBpfIns(21n, 0n, 22n, 0n), xaRtActEmitIsoBpfIns(32n, 0n, 0n, 16n), xaRtActEmitIsoBpfIns(21n, 19n, 20n, 0n), xaRtActEmitIsoBpfIns(32n, 0n, 0n, 20n), xaRtActEmitIsoBpfIns(21n, 0n, 18n, 0n), xaRtActEmitIsoBpfIns(32n, 0n, 0n, 16n), xaRtActEmitIsoBpfIns(21n, 15n, 16n, 1n), xaRtActEmitIsoBpfIns(32n, 0n, 0n, 36n), xaRtActEmitIsoBpfIns(21n, 0n, 14n, 0n), xaRtActEmitIsoBpfIns(32n, 0n, 0n, 32n), xaRtActEmitIsoBpfIns(69n, 12n, 0n, 4n), xaRtActEmitIsoBpfIns(32n, 0n, 0n, 40n), xaRtActEmitIsoBpfIns(69n, 0n, 10n, 32n), xaRtActEmitIsoBpfIns(32n, 0n, 0n, 52n), xaRtActEmitIsoBpfIns(21n, 0n, 8n, 4294967295n), xaRtActEmitIsoBpfIns(32n, 0n, 0n, 48n), xaRtActEmitIsoBpfIns(21n, 5n, 6n, 4294967295n), xaRtActEmitIsoBpfIns(32n, 0n, 0n, 36n), xaRtActEmitIsoBpfIns(21n, 0n, 4n, 0n), xaRtActEmitIsoBpfIns(32n, 0n, 0n, 32n), xaRtActEmitIsoBpfIns(69n, 0n, 1n, 2n), xaRtActEmitIsoBpfIns(69n, 1n, 0n, 4n), xaRtActEmitIsoBpfIns(6n, 0n, 0n, 2147418112n), xaRtActEmitIsoBpfIns(6n, 0n, 0n, 2147483648n));
}

/** Emit .data closure, seccomp-BPF program, exec paths, and error message strings for xa-jit-sandbox-isolated. */
export function xaRtActEmitIsoRodataOnto(acc: unknown): unknown {
  return xaAsm(acc, align8(), label("rt_clo_xa_jit_sandbox_isolated"), quadData(10272n), quadLabel("rt_b_xa_jit_sandbox_isolated"), quadData(-1n), quadData(0n), quadData(7n), xaRtActEmitIsoBpfOnto, xaRtActEmitIsoCstrOnto("rt_iso_cstr_self_exe", "/proc/self/exe"), xaRtActEmitIsoCstrOnto("rt_iso_cstr_worker_flag", "--sandbox-worker"), xaRtActEmitIsoCstrOnto("rt_iso_cstr_no_tc_flag", "--no-typecheck"), xaRtActEmitIsoCstrOnto("rt_iso_cstr_dashdash", "--"), xaRtActEmitIsoCstrOnto("rt_iso_vf_call", "--call"), xaRtActEmitIsoCstrOnto("rt_iso_vf_args", "--args"), xaRtActEmitIsoCstrOnto("rt_iso_vf_arg", "--arg"), xaRtActEmitIsoCstrOnto("rt_iso_vf_intarg", "--int-arg"), xaRtActEmitIsoCstrOnto("rt_iso_vf_filearg", "--file-arg"), xaRtActEmitIsoCstrOnto("rt_iso_vf_filearg2", "--file-arg2"), xaRtActEmitIsoCstrOnto("rt_iso_vf_alnfilearg", "--aln-file-arg"), xaRtActEmitIsoCstrOnto("rt_iso_vf_alnmanifest", "--aln-manifest"), xaRtActEmitIsoCstrOnto("rt_iso_vf_out", "--out"), xaRtActEmitIsoCstrOnto("rt_iso_vf_outelf", "--out-elf"), xaRtActEmitIsoCstrOnto("rt_iso_vf_outelfhex", "--out-elf-hex"), xaRtActEmitIsoCstrOnto("rt_iso_vf_jitaln", "--jit-aln"), xaRtActEmitIsoCstrOnto("rt_iso_vf_gcsize", "--gc-size"), xaRtActEmitIsoCstrOnto("rt_iso_vf_gcthresh", "--gc-thresh"), xaRtActEmitIsoCstrOnto("rt_iso_vf_gcs", "-s"), xaRtActEmitIsoCstrOnto("rt_iso_vf_bench", "--bench"), xaRtActEmitIsoCstrOnto("rt_iso_vf_replinit", "--repl-init"), xaRtActEmitIsoCstrOnto("rt_iso_vf_replstep", "--repl-step"), xaRtActEmitIsoCstrOnto("rt_iso_vf_replreply", "--repl-reply"), xaRtActEmitIsoCstrOnto("rt_iso_vf_turnsep", "--turn-sep"), xaRtActEmitIsoCstrOnto("rt_iso_vf_scriptfile", "--script-file"), align8(), label("rt_iso_val_flags"), quadLabel("rt_iso_vf_call"), quadLabel("rt_iso_vf_args"), quadLabel("rt_iso_vf_arg"), quadLabel("rt_iso_vf_intarg"), quadLabel("rt_iso_vf_filearg"), quadLabel("rt_iso_vf_filearg2"), quadLabel("rt_iso_vf_alnfilearg"), quadLabel("rt_iso_vf_alnmanifest"), quadLabel("rt_iso_vf_out"), quadLabel("rt_iso_vf_outelf"), quadLabel("rt_iso_vf_outelfhex"), quadLabel("rt_iso_vf_jitaln"), quadLabel("rt_iso_vf_gcsize"), quadLabel("rt_iso_vf_gcthresh"), quadLabel("rt_iso_vf_gcs"), quadLabel("rt_iso_vf_bench"), quadLabel("rt_iso_vf_replinit"), quadLabel("rt_iso_vf_replstep"), quadLabel("rt_iso_vf_replreply"), quadLabel("rt_iso_vf_turnsep"), quadLabel("rt_iso_vf_scriptfile"), quadData(0n), xaRtActEmitIsoCstrOnto("rt_iso_cstr_none", "none"), xaRtActEmitIsoCstrOnto("rt_iso_msg_arity", "xa-jit-sandbox-isolated expects 6 or 7 arguments"), xaRtActEmitIsoCstrOnto("rt_iso_msg_fn", "Isolated sandbox invalid fn-name"), xaRtActEmitIsoCstrOnto("rt_iso_msg_args", "Isolated sandbox invalid args"), xaRtActEmitIsoCstrOnto("rt_iso_msg_caps", "Isolated sandbox requires caps=none"), xaRtActEmitIsoCstrOnto("rt_iso_msg_limits", "Isolated sandbox invalid limits"), xaRtActEmitIsoCstrOnto("rt_iso_msg_enc", "Isolated sandbox request encode failed"), xaRtActEmitIsoCstrOnto("rt_iso_msg_pipe", "Isolated sandbox pipe failed"), xaRtActEmitIsoCstrOnto("rt_iso_msg_fork", "Isolated sandbox fork failed"), xaRtActEmitIsoCstrOnto("rt_iso_msg_timeout", "Isolated sandbox timeout"), xaRtActEmitIsoCstrOnto("rt_iso_msg_seccomp", "Isolated sandbox seccomp violation"), xaRtActEmitIsoCstrOnto("rt_iso_msg_xcpu", "Isolated sandbox CPU limit exceeded"), xaRtActEmitIsoCstrOnto("rt_iso_msg_segv", "Isolated sandbox memory/stack fault"), xaRtActEmitIsoCstrOnto("rt_iso_msg_term", "Isolated sandbox terminated"), xaRtActEmitIsoCstrOnto("rt_iso_msg_inv_rep", "Isolated sandbox invalid reply"), xaRtActEmitIsoCstrOnto("rt_iso_msg_mal_rep", "Isolated sandbox malformed reply"), xaRtActEmitIsoCstrOnto("rt_iso_msg_rep_big", "Isolated sandbox reply too large"), xaRtActEmitIsoCstrOnto("rt_iso_msg_forms", "Isolated sandbox invalid forms"), align8());
}

/** Emit rt_iso_mk_err (build #(err msg) vector) and rt_iso_encode_into (fixed-buffer wire encoder for pipe IPC). */
export function xaRtActEmitIsoHelpersOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_iso_mk_err"), xaRtProWith(5n, 16n), movMr(5n, -56n, 7n), call("rt_cstr_len"), movRm(7n, 5n, -56n), movRr(6n, 0n), call("rt_str_from_buf"), movMr(5n, -48n, 0n), leaRip(7n, "rt_sym_err_cstr"), movRi(6n, 3n), call("rt_intern_buf"), movMr(5n, -40n, 0n), movRi(7n, 32n), call("rt_alloc"), movRi(2n, 8296n), movMr(0n, 0n, 2n), movRi(1n, 2n), movMr(0n, 8n, 1n), movRm(8n, 5n, -40n), movMr(0n, 16n, 8n), movRm(9n, 5n, -48n), movMr(0n, 24n, 9n), movRr(7n, 0n), call("rt_vec_rem_chk"), xaRtEpiOnto, label("rt_iso_encode_into"), xaRtProWith(3n, 48n), movMr(5n, -72n, 6n), movRi(8n, 0n), movMr(5n, -64n, 8n), movMr(5n, -56n, 2n), movRi(8n, 5n), movMr(5n, -48n, 8n), movGsr(65512n, 5n), movRr(6n, 7n), leaRm(7n, 5n, -72n), call("rt_menc_val"), movRi(1n, 0n), movGsr(456n, 1n), movGsr(464n, 1n), movGsr(65512n, 1n), movRm(0n, 5n, -64n), movRi(2n, 1n), xaRtEpiOnto);
}

/** Emit rt_iso_now_ms (CLOCK_MONOTONIC ms) and rt_iso_wait_reap (EINTR-safe wait4 child reaper). */
export function xaRtActEmitIsoTimeWaitOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_iso_now_ms"), push(5n), movRr(5n, 4n), subRi(4n, 16n), movRi(7n, 1n), leaRm(6n, 5n, -16n), movRi(0n, 228n), syscall(), cmpRi(0n, 0n), jcc("ge", "rt_iso_nms_ok"), movRi(0n, 0n), jmp("rt_iso_nms_done"), label("rt_iso_nms_ok"), movRm(8n, 5n, -16n), movRi(1n, 1000n), imulRr(8n, 1n), movRm(0n, 5n, -8n), movRi(2n, 0n), movRi(1n, 1000000n), divR(1n), addRr(0n, 8n), label("rt_iso_nms_done"), movRr(4n, 5n), pop(5n), ret(), label("rt_iso_wait_reap"), push(5n), movRr(5n, 4n), subRi(4n, 16n), movMr(5n, -8n, 7n), label("rt_iso_wr_loop"), movRi(0n, 0n), movMr(5n, -16n, 0n), movRm(7n, 5n, -8n), leaRm(6n, 5n, -16n), movRi(2n, 0n), movRi(10n, 0n), movRi(0n, 61n), syscall(), cmpRi(0n, -4n), jcc("e", "rt_iso_wr_loop"), leaRm(8n, 5n, -16n), movRi(9n, 0n), movRx32(0n, 8n, 9n), movRr(4n, 5n), pop(5n), ret());
}

/** Emit rt_iso_write_timed: poll(POLLOUT)+write loop with monotonic ms deadline (-2 on timeout, -1 on error). */
export function xaRtActEmitIsoWriteTimedOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_iso_write_timed"), push(5n), movRr(5n, 4n), subRi(4n, 48n), movMr(5n, -8n, 7n), movMr(5n, -16n, 6n), movMr(5n, -24n, 2n), movMr(5n, -32n, 1n), label("rt_iso_wt_loop"), movRm(0n, 5n, -24n), cmpRi(0n, 0n), jcc("le", "rt_iso_wt_ok"), call("rt_iso_now_ms"), movRm(2n, 5n, -32n), subRr(2n, 0n), cmpRi(2n, 0n), jcc("le", "rt_iso_wt_to"), movRi(0n, 0n), movMr(5n, -40n, 0n), movRm(10n, 5n, -8n), leaRm(8n, 5n, -40n), movRi(9n, 0n), movXr32(8n, 9n, 10n), movRi(0n, 4n), movMr8(5n, -36n, 0n), leaRm(7n, 5n, -40n), movRi(6n, 1n), movRi(0n, 7n), syscall(), cmpRi(0n, -4n), jcc("e", "rt_iso_wt_loop"), cmpRi(0n, 0n), jcc("e", "rt_iso_wt_to"), jcc("l", "rt_iso_wt_err"), movzxRm8(0n, 5n, -34n), testRi(0n, 56n), jcc("ne", "rt_iso_wt_err"), testRi(0n, 4n), jcc("e", "rt_iso_wt_loop"), movRm(2n, 5n, -24n), cmpRi(2n, 4096n), jcc("be", "rt_iso_wt_szok"), movRi(2n, 4096n), label("rt_iso_wt_szok"), movRm(7n, 5n, -8n), movRm(6n, 5n, -16n), movRi(0n, 1n), syscall(), cmpRi(0n, -4n), jcc("e", "rt_iso_wt_loop"), cmpRi(0n, -11n), jcc("e", "rt_iso_wt_loop"), cmpRi(0n, 0n), jcc("le", "rt_iso_wt_err"), movRm(8n, 5n, -16n), addRr(8n, 0n), movMr(5n, -16n, 8n), movRm(9n, 5n, -24n), subRr(9n, 0n), movMr(5n, -24n, 9n), jmp("rt_iso_wt_loop"), label("rt_iso_wt_ok"), movRi(0n, 0n), movRr(4n, 5n), pop(5n), ret(), label("rt_iso_wt_err"), movRi(0n, -1n), movRr(4n, 5n), pop(5n), ret(), label("rt_iso_wt_to"), movRi(0n, -2n), movRr(4n, 5n), pop(5n), ret());
}

/** Emit rt_iso_read_timed: poll(POLLIN)+read loop with monotonic ms deadline (-2 on timeout, -1 on EOF/error). */
export function xaRtActEmitIsoReadTimedOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_iso_read_timed"), push(5n), movRr(5n, 4n), subRi(4n, 48n), movMr(5n, -8n, 7n), movMr(5n, -16n, 6n), movMr(5n, -24n, 2n), movMr(5n, -32n, 1n), label("rt_iso_rdt_loop"), movRm(0n, 5n, -24n), cmpRi(0n, 0n), jcc("le", "rt_iso_rdt_ok"), call("rt_iso_now_ms"), movRm(2n, 5n, -32n), subRr(2n, 0n), cmpRi(2n, 0n), jcc("le", "rt_iso_rdt_to"), movRi(0n, 0n), movMr(5n, -40n, 0n), movRm(10n, 5n, -8n), leaRm(8n, 5n, -40n), movRi(9n, 0n), movXr32(8n, 9n, 10n), movRi(0n, 1n), movMr8(5n, -36n, 0n), leaRm(7n, 5n, -40n), movRi(6n, 1n), movRi(0n, 7n), syscall(), cmpRi(0n, -4n), jcc("e", "rt_iso_rdt_loop"), cmpRi(0n, 0n), jcc("e", "rt_iso_rdt_to"), jcc("l", "rt_iso_rdt_err"), movzxRm8(0n, 5n, -34n), testRi(0n, 1n), jcc("e", "rt_iso_rdt_err"), movRm(7n, 5n, -8n), movRm(6n, 5n, -16n), movRm(2n, 5n, -24n), movRi(0n, 0n), syscall(), cmpRi(0n, -4n), jcc("e", "rt_iso_rdt_loop"), cmpRi(0n, -11n), jcc("e", "rt_iso_rdt_loop"), cmpRi(0n, 0n), jcc("le", "rt_iso_rdt_err"), movRm(8n, 5n, -16n), addRr(8n, 0n), movMr(5n, -16n, 8n), movRm(9n, 5n, -24n), subRr(9n, 0n), movMr(5n, -24n, 9n), jmp("rt_iso_rdt_loop"), label("rt_iso_rdt_ok"), movRi(0n, 0n), movRr(4n, 5n), pop(5n), ret(), label("rt_iso_rdt_err"), movRi(0n, -1n), movRr(4n, 5n), pop(5n), ret(), label("rt_iso_rdt_to"), movRi(0n, -2n), movRr(4n, 5n), pop(5n), ret());
}

/** Validate the isolated sandbox's forms argument is nil, a pair/list, or a <=1 MiB source string. */
export function xaRtActEmitIsoPChkformsOnto(acc: unknown): unknown {
  return xaAsm(acc, movRm(8n, 5n, -40n), cmpRi(8n, 7n), jcc("e", "rt_iso_p_formsok"), movRr(0n, 8n), andRi(0n, 7n), cmpRi(0n, 1n), jcc("e", "rt_iso_p_formsok"), cmpRi(0n, 2n), jcc("ne", "rt_iso_p_eforms"), movRm(9n, 8n, 6n), cmpRi(9n, 1048576n), jcc("a", "rt_iso_p_eforms"), label("rt_iso_p_formsok"));
}

/** Emit rt_b_xa_jit_sandbox_isolated entry: reject nested sandbox calls and validate arity, forms, NUL-free fn-name, args, and caps=none. */
export function xaRtActEmitIsoParentValOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_b_xa_jit_sandbox_isolated"), movRgs(0n, 320n), cmpRi(0n, 2n), jcc("e", "rt_sb_cap_err"), cmpRi(0n, 1n), jcc("e", "rt_sb_cap_err"), xaRtProWith(11n, 144n), movMr(5n, -232n, 7n), movMr(5n, -240n, 6n), cmpRi(7n, 6n), jcc("e", "rt_iso_p_aok"), cmpRi(7n, 7n), jcc("ne", "rt_iso_p_earity"), label("rt_iso_p_aok"), movRm(0n, 6n, 0n), movMr(5n, -40n, 0n), movRm(8n, 6n, 8n), movMr(5n, -48n, 8n), movRm(0n, 6n, 16n), movMr(5n, -56n, 0n), movRm(0n, 6n, 32n), movMr(5n, -64n, 0n), movRm(0n, 6n, 40n), movMr(5n, -72n, 0n), xaRtActEmitIsoPChkformsOnto, movRm(8n, 5n, -48n), movRr(0n, 8n), andRi(0n, 7n), cmpRi(0n, 2n), jcc("ne", "rt_iso_p_efn"), movRm(9n, 8n, 6n), cmpRi(9n, 1n), jcc("l", "rt_iso_p_efn"), cmpRi(9n, 255n), jcc("g", "rt_iso_p_efn"), leaRm(10n, 8n, 14n), movRi(1n, 0n), label("rt_iso_p_fnnul"), cmpRr(1n, 9n), jcc("ae", "rt_iso_p_fnok"), movzxRx8(0n, 10n, 1n), cmpRi(0n, 0n), jcc("e", "rt_iso_p_efn"), addRi(1n, 1n), jmp("rt_iso_p_fnnul"), label("rt_iso_p_fnok"), movRm(8n, 5n, -56n), cmpRi(8n, 7n), jcc("e", "rt_iso_p_argsok"), movRr(0n, 8n), andRi(0n, 7n), cmpRi(0n, 1n), jcc("ne", "rt_iso_p_eargs"), label("rt_iso_p_argsok"), movRm(6n, 5n, -240n), movRm(8n, 6n, 24n), cmpRi(8n, 7n), jcc("e", "rt_iso_p_capsok"), movRr(0n, 8n), andRi(0n, 7n), cmpRi(0n, 2n), jcc("ne", "rt_iso_p_ecaps"), movRm(9n, 8n, 6n), cmpRi(9n, 4n), jcc("ne", "rt_iso_p_ecaps"), leaRm(10n, 8n, 14n), movRi(9n, 0n), movRx32(0n, 10n, 9n), cmpRi(0n, 1701736302n), jcc("ne", "rt_iso_p_ecaps"), label("rt_iso_p_capsok"));
}

/** Validate memory/fuel/timeout limits, pack the 5-element request vector, and wire-encode it into a 4 MiB mmap IPC buffer. */
export function xaRtActEmitIsoParentLimEncOnto(acc: unknown): unknown {
  return xaAsm(acc, movRm(8n, 5n, -64n), testRi(8n, 7n), jcc("ne", "rt_iso_p_elim"), sarRi(8n, 3n), cmpRi(8n, 1n), jcc("l", "rt_iso_p_elim"), cmpRi(8n, 67108864n), jcc("g", "rt_iso_p_elim"), movRm(8n, 5n, -72n), testRi(8n, 7n), jcc("ne", "rt_iso_p_elim"), sarRi(8n, 3n), cmpRi(8n, 1n), jcc("l", "rt_iso_p_elim"), cmpRi(8n, 1000000000n), jcc("g", "rt_iso_p_elim"), movRm(0n, 5n, -232n), cmpRi(0n, 7n), jcc("e", "rt_iso_p_chkto"), movRi(8n, 5000n), movMr(5n, -104n, 8n), jmp("rt_iso_p_took"), label("rt_iso_p_chkto"), movRm(6n, 5n, -240n), movRm(8n, 6n, 48n), testRi(8n, 7n), jcc("ne", "rt_iso_p_elim"), sarRi(8n, 3n), cmpRi(8n, 1n), jcc("l", "rt_iso_p_elim"), cmpRi(8n, 60000n), jcc("g", "rt_iso_p_elim"), movMr(5n, -104n, 8n), label("rt_iso_p_took"), movRi(7n, 56n), call("rt_alloc"), movRi(2n, 14440n), movMr(0n, 0n, 2n), movRi(1n, 5n), movMr(0n, 8n, 1n), movRm(8n, 5n, -40n), movMr(0n, 16n, 8n), movRm(8n, 5n, -48n), movMr(0n, 24n, 8n), movRm(8n, 5n, -56n), movMr(0n, 32n, 8n), movRm(8n, 5n, -64n), movMr(0n, 40n, 8n), movRm(8n, 5n, -72n), movMr(0n, 48n, 8n), movRr(7n, 0n), call("rt_vec_rem_chk"), movMr(5n, -80n, 0n), movRi(0n, 9n), movRi(7n, 0n), movRi(6n, 4198400n), movRi(2n, 3n), movRi(10n, 34n), movRi(8n, -1n), movRi(9n, 0n), syscall(), cmpRi(0n, 0n), jcc("le", "rt_iso_p_eenc0"), movMr(5n, -112n, 0n), movRm(7n, 5n, -80n), movRr(6n, 0n), movRi(2n, 4194304n), call("rt_iso_encode_into"), cmpRi(2n, 0n), jcc("e", "rt_iso_p_eenc"), cmpRi(0n, 0n), jcc("le", "rt_iso_p_eenc"), cmpRi(0n, 4194304n), jcc("a", "rt_iso_p_eenc"), movMr(5n, -120n, 0n));
}

/** Fallback loop closing fds 3..1024 in the forked worker if close_range(436) is unavailable on older kernels. */
export function xaRtActEmitIsoCrFbOnto(acc: unknown): unknown {
  return xaAsm(acc, cmpRi(0n, 0n), jcc("ge", "rt_iso_p_crok"), movRi(14n, 3n), label("rt_iso_p_crloop"), cmpRi(14n, 1024n), jcc("g", "rt_iso_p_crok"), movRr(7n, 14n), movRi(0n, 3n), syscall(), addRi(14n, 1n), jmp("rt_iso_p_crloop"), label("rt_iso_p_crok"));
}

/** Create CLOEXEC request/reply pipes, fork, remap stdin/stdout, close all other fds, and execve(/proc/self/exe, --sandbox-worker) with empty envp. */
export function xaRtActEmitIsoParentSpawnOnto(acc: unknown): unknown {
  return xaAsm(acc, leaRm(7n, 5n, -128n), movRi(6n, 524288n), movRi(0n, 293n), syscall(), cmpRi(0n, 0n), jcc("l", "rt_iso_p_epipe0"), leaRm(7n, 5n, -136n), movRi(6n, 524288n), movRi(0n, 293n), syscall(), cmpRi(0n, 0n), jcc("l", "rt_iso_p_epipe1"), movRi(0n, 57n), syscall(), cmpRi(0n, 0n), jcc("l", "rt_iso_p_efork"), jcc("g", "rt_iso_p_parent"), leaRm(8n, 5n, -128n), movRi(9n, 0n), movRx32(14n, 8n, 9n), leaRm(8n, 5n, -136n), movRi(9n, 1n), movRx32(15n, 8n, 9n), cmpRi(14n, 2n), jcc("ge", "rt_iso_p_c0ok"), movRr(7n, 14n), movRi(6n, 0n), movRi(2n, 3n), movRi(0n, 72n), syscall(), cmpRi(0n, 0n), jcc("l", "rt_iso_p_cfail"), movRr(14n, 0n), label("rt_iso_p_c0ok"), cmpRi(15n, 2n), jcc("ge", "rt_iso_p_c1ok"), movRr(7n, 15n), movRi(6n, 0n), movRi(2n, 3n), movRi(0n, 72n), syscall(), cmpRi(0n, 0n), jcc("l", "rt_iso_p_cfail"), movRr(15n, 0n), label("rt_iso_p_c1ok"), label("rt_iso_p_cd0"), movRr(7n, 14n), movRi(6n, 0n), movRi(0n, 33n), syscall(), cmpRi(0n, -4n), jcc("e", "rt_iso_p_cd0"), cmpRi(0n, 0n), jcc("l", "rt_iso_p_cfail"), label("rt_iso_p_cd1"), movRr(7n, 15n), movRi(6n, 1n), movRi(0n, 33n), syscall(), cmpRi(0n, -4n), jcc("e", "rt_iso_p_cd1"), cmpRi(0n, 0n), jcc("l", "rt_iso_p_cfail"), movRi(7n, 2n), movRi(0n, 3n), syscall(), movRr(7n, 14n), movRi(0n, 3n), syscall(), movRr(7n, 15n), movRi(0n, 3n), syscall(), movRi(7n, 3n), movRi(6n, 4294967295n), movRi(2n, 0n), movRi(0n, 436n), syscall(), xaRtActEmitIsoCrFbOnto, movRi(14n, 1n), movRi(15n, 0n), movRrip(8n, "rt_cli_argc"), movRrip(9n, "rt_cli_argv"), cmpRi(9n, 0n), jcc("e", "rt_iso_p_ntc_done"), label("rt_iso_p_ntc_lp"), cmpRr(14n, 8n), jcc("ge", "rt_iso_p_ntc_done"), movRx64(7n, 9n, 14n), cmpRi(7n, 0n), jcc("e", "rt_iso_p_ntc_done"), leaRip(6n, "rt_iso_cstr_dashdash"), call("rt_cstr_eq"), cmpRi(0n, 0n), jcc("ne", "rt_iso_p_ntc_done"), movRx64(7n, 9n, 14n), leaRip(6n, "rt_iso_cstr_no_tc_flag"), call("rt_cstr_eq"), cmpRi(0n, 0n), jcc("e", "rt_iso_p_ntc_chkval"), movRi(15n, 1n), jmp("rt_iso_p_ntc_done"), label("rt_iso_p_ntc_chkval"), leaRip(10n, "rt_iso_val_flags"), movRi(11n, 0n), label("rt_iso_p_ntc_vlp"), movRx64(6n, 10n, 11n), cmpRi(6n, 0n), jcc("e", "rt_iso_p_ntc_nx"), movRx64(7n, 9n, 14n), call("rt_cstr_eq"), cmpRi(0n, 0n), jcc("e", "rt_iso_p_ntc_vnx"), addRi(14n, 2n), jmp("rt_iso_p_ntc_lp"), label("rt_iso_p_ntc_vnx"), addRi(11n, 1n), jmp("rt_iso_p_ntc_vlp"), label("rt_iso_p_ntc_nx"), addRi(14n, 1n), jmp("rt_iso_p_ntc_lp"), label("rt_iso_p_ntc_done"), leaRip(7n, "rt_iso_cstr_self_exe"), movMr(5n, -216n, 7n), leaRip(0n, "rt_iso_cstr_worker_flag"), movMr(5n, -208n, 0n), movRi(0n, 0n), movMr(5n, -200n, 0n), movMr(5n, -192n, 0n), cmpRi(15n, 0n), jcc("e", "rt_iso_p_exec"), leaRip(0n, "rt_iso_cstr_no_tc_flag"), movMr(5n, -200n, 0n), label("rt_iso_p_exec"), movRi(0n, 0n), movMr(5n, -224n, 0n), leaRm(6n, 5n, -216n), leaRm(2n, 5n, -224n), movRi(0n, 59n), syscall(), label("rt_iso_p_cfail"), movRi(7n, 127n), movRi(0n, 231n), syscall());
}

/** Send length-prefixed request over pipe, read length-prefixed reply within timeout ms, then SIGKILL and reap the worker. */
export function xaRtActEmitIsoParentIoOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_iso_p_parent"), movMr(5n, -144n, 0n), leaRm(8n, 5n, -128n), movRi(9n, 0n), movRx32(7n, 8n, 9n), movRi(0n, 3n), syscall(), leaRm(8n, 5n, -128n), movRi(9n, 1n), movRx32(0n, 8n, 9n), movMr(5n, -168n, 0n), leaRm(8n, 5n, -136n), movRi(9n, 0n), movRx32(0n, 8n, 9n), movMr(5n, -176n, 0n), leaRm(8n, 5n, -136n), movRi(9n, 1n), movRx32(7n, 8n, 9n), movRi(0n, 3n), syscall(), call("rt_iso_now_ms"), movRm(8n, 5n, -104n), addRr(0n, 8n), movMr(5n, -152n, 0n), movRm(8n, 5n, -112n), leaRm(8n, 8n, 20n), movRi(9n, 0n), movRm(2n, 5n, -120n), movXr32(8n, 9n, 2n), movRm(7n, 5n, -168n), movRr(6n, 8n), addRi(2n, 4n), movRm(1n, 5n, -152n), call("rt_iso_write_timed"), movMr(5n, -184n, 0n), movRm(7n, 5n, -168n), movRi(0n, 3n), syscall(), movRm(0n, 5n, -184n), cmpRi(0n, -2n), jcc("e", "rt_iso_p_to_cl"), cmpRi(0n, 0n), jcc("l", "rt_iso_p_eof_cl"), movRm(7n, 5n, -176n), movRm(6n, 5n, -112n), addRi(6n, 20n), movRi(2n, 4n), movRm(1n, 5n, -152n), call("rt_iso_read_timed"), cmpRi(0n, -2n), jcc("e", "rt_iso_p_to_cl"), cmpRi(0n, 0n), jcc("l", "rt_iso_p_eof_cl"), movRm(8n, 5n, -112n), leaRm(8n, 8n, 20n), movRi(9n, 0n), movRx32(2n, 8n, 9n), cmpRi(2n, 1n), jcc("l", "rt_iso_p_badrep_cl"), movRm(9n, 5n, -64n), sarRi(9n, 3n), cmpRi(9n, 4096n), jcc("ge", "rt_iso_p_rc_lo"), movRi(9n, 4096n), label("rt_iso_p_rc_lo"), cmpRi(9n, 4194304n), jcc("be", "rt_iso_p_rc_ok"), movRi(9n, 4194304n), label("rt_iso_p_rc_ok"), cmpRr(2n, 9n), jcc("a", "rt_iso_p_badrep_cl"), movMr(5n, -120n, 2n), movRm(7n, 5n, -176n), movRm(6n, 5n, -112n), addRi(6n, 24n), movRm(1n, 5n, -152n), call("rt_iso_read_timed"), cmpRi(0n, -2n), jcc("e", "rt_iso_p_to_cl"), cmpRi(0n, 0n), jcc("l", "rt_iso_p_eof_cl"), movRm(7n, 5n, -176n), movRi(0n, 3n), syscall(), movRm(7n, 5n, -144n), movRi(6n, 9n), movRi(0n, 62n), syscall(), movRm(7n, 5n, -144n), call("rt_iso_wait_reap"));
}

/** Structurally validate and decode the worker's reply, verify it is #(ok val) or #(err msg), unmap IPC buffer, and return it. */
export function xaRtActEmitIsoParentDecOnto(acc: unknown): unknown {
  return xaAsm(acc, movMr(5n, -184n, 13n), movRm(7n, 5n, -112n), addRi(7n, 24n), movRm(6n, 5n, -120n), addRr(6n, 7n), subRi(4n, 32n), movRi(1n, 1024n), movMr(4n, 0n, 1n), movRm(1n, 5n, -64n), sarRi(1n, 6n), cmpRi(1n, 512n), jcc("ge", "rt_iso_p_nb_lo"), movRi(1n, 512n), label("rt_iso_p_nb_lo"), cmpRi(1n, 262144n), jcc("be", "rt_iso_p_nb_ok"), movRi(1n, 262144n), label("rt_iso_p_nb_ok"), movMr(4n, 8n, 1n), movRm(1n, 5n, -64n), sarRi(1n, 11n), cmpRi(1n, 64n), jcc("ge", "rt_iso_p_mb_lo"), movRi(1n, 64n), label("rt_iso_p_mb_lo"), cmpRi(1n, 65536n), jcc("be", "rt_iso_p_mb_ok"), movRi(1n, 65536n), label("rt_iso_p_mb_ok"), movMr(4n, 16n, 1n), movRr(13n, 4n), movRi(2n, 0n), call("rt_tcp_validate_val"), addRi(4n, 32n), movRm(13n, 5n, -184n), movRm(8n, 5n, -112n), addRi(8n, 24n), movRm(9n, 5n, -120n), addRr(8n, 9n), cmpRr(0n, 8n), jcc("ne", "rt_iso_p_einvrep_u"), movRm(8n, 5n, -112n), movRi(1n, 1n), shlRi(1n, 62n), movRm(9n, 5n, -120n), orRr(9n, 1n), movMr(8n, 16n, 9n), movRr(7n, 8n), call("rt_msg_decode"), movMr(5n, -88n, 0n), movMr(5n, -184n, 2n), movRm(7n, 5n, -112n), movRi(6n, 4198400n), movRi(0n, 11n), syscall(), movRm(2n, 5n, -184n), cmpRi(2n, 0n), jcc("e", "rt_iso_p_einvrep"), movRm(8n, 5n, -88n), movRr(0n, 8n), andRi(0n, 7n), cmpRi(0n, 5n), jcc("ne", "rt_iso_p_emalrep"), movRm(0n, 8n, -5n), andRi(0n, 248n), cmpRi(0n, 104n), jcc("ne", "rt_iso_p_emalrep"), movRm(0n, 8n, 3n), cmpRi(0n, 2n), jcc("ne", "rt_iso_p_emalrep"), leaRip(7n, "rt_sym_ok_cstr"), movRi(6n, 2n), call("rt_intern_buf"), movRm(8n, 5n, -88n), movRm(9n, 8n, 11n), cmpRr(9n, 0n), jcc("e", "rt_iso_p_retok"), leaRip(7n, "rt_sym_err_cstr"), movRi(6n, 3n), call("rt_intern_buf"), movRm(8n, 5n, -88n), movRm(9n, 8n, 11n), cmpRr(9n, 0n), jcc("ne", "rt_iso_p_emalrep"), label("rt_iso_p_retok"), movRm(0n, 5n, -88n), xaRtEpiOnto);
}

/** Poll wait4(WNOHANG) up to 50 ms on premature pipe EOF, SIGKILL if stuck, and classify SIGSYS/SIGXCPU/SIGSEGV signals. */
export function xaRtActEmitIsoParentReapOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_iso_p_eof_cl"), movRm(7n, 5n, -176n), movRi(0n, 3n), syscall(), movRi(0n, 10n), movMr(5n, -184n, 0n), label("rt_iso_p_wnloop"), movRi(0n, 0n), movMr(5n, -160n, 0n), movRm(7n, 5n, -144n), leaRm(6n, 5n, -160n), movRi(2n, 1n), movRi(10n, 0n), movRi(0n, 61n), syscall(), cmpRi(0n, -4n), jcc("e", "rt_iso_p_wnloop"), cmpRi(0n, 0n), jcc("g", "rt_iso_p_wngot"), jcc("l", "rt_iso_p_eterm_u"), movRm(0n, 5n, -184n), subRi(0n, 1n), cmpRi(0n, 0n), jcc("le", "rt_iso_p_wnkill"), movMr(5n, -184n, 0n), movRi(7n, 0n), movRi(6n, 0n), movRi(2n, 5n), movRi(0n, 7n), syscall(), jmp("rt_iso_p_wnloop"), label("rt_iso_p_wnkill"), movRm(7n, 5n, -144n), movRi(6n, 9n), movRi(0n, 62n), syscall(), movRm(7n, 5n, -144n), call("rt_iso_wait_reap"), jmp("rt_iso_p_wncls"), label("rt_iso_p_wngot"), leaRm(8n, 5n, -160n), movRi(9n, 0n), movRx32(0n, 8n, 9n), label("rt_iso_p_wncls"), andRi(0n, 127n), cmpRi(0n, 31n), jcc("e", "rt_iso_p_esec_u"), cmpRi(0n, 24n), jcc("e", "rt_iso_p_excpu_u"), cmpRi(0n, 11n), jcc("e", "rt_iso_p_esegv_u"), jmp("rt_iso_p_eterm_u"));
}

/** Emit timeout, invalid-reply, fork-failure, and pipe-failure cleanup paths closing fds and reaping children. */
export function xaRtActEmitIsoParentErrsOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_iso_p_to_cl"), movRm(7n, 5n, -176n), movRi(0n, 3n), syscall(), movRm(7n, 5n, -144n), movRi(6n, 9n), movRi(0n, 62n), syscall(), movRm(7n, 5n, -144n), call("rt_iso_wait_reap"), leaRip(7n, "rt_iso_msg_timeout"), jmp("rt_iso_p_unmap_err"), label("rt_iso_p_badrep_cl"), movRm(7n, 5n, -176n), movRi(0n, 3n), syscall(), movRm(7n, 5n, -144n), movRi(6n, 9n), movRi(0n, 62n), syscall(), movRm(7n, 5n, -144n), call("rt_iso_wait_reap"), label("rt_iso_p_einvrep_u"), leaRip(7n, "rt_iso_msg_inv_rep"), jmp("rt_iso_p_unmap_err"), label("rt_iso_p_efork"), leaRm(8n, 5n, -136n), movRi(9n, 0n), movRx32(7n, 8n, 9n), movRi(0n, 3n), syscall(), leaRm(8n, 5n, -136n), movRi(9n, 1n), movRx32(7n, 8n, 9n), movRi(0n, 3n), syscall(), leaRm(8n, 5n, -128n), movRi(9n, 0n), movRx32(7n, 8n, 9n), movRi(0n, 3n), syscall(), leaRm(8n, 5n, -128n), movRi(9n, 1n), movRx32(7n, 8n, 9n), movRi(0n, 3n), syscall(), leaRip(7n, "rt_iso_msg_fork"), jmp("rt_iso_p_unmap_err"), label("rt_iso_p_epipe1"), leaRm(8n, 5n, -128n), movRi(9n, 0n), movRx32(7n, 8n, 9n), movRi(0n, 3n), syscall(), leaRm(8n, 5n, -128n), movRi(9n, 1n), movRx32(7n, 8n, 9n), movRi(0n, 3n), syscall(), label("rt_iso_p_epipe0"), leaRip(7n, "rt_iso_msg_pipe"), jmp("rt_iso_p_unmap_err"), xaRtActEmitIsoParentErrs2Onto);
}

/** Map signal and validation failures to #(err msg) vectors, unmapping the 4 MiB IPC buffer when allocated. */
export function xaRtActEmitIsoParentErrs2Onto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_iso_p_esec_u"), leaRip(7n, "rt_iso_msg_seccomp"), jmp("rt_iso_p_unmap_err"), label("rt_iso_p_excpu_u"), leaRip(7n, "rt_iso_msg_xcpu"), jmp("rt_iso_p_unmap_err"), label("rt_iso_p_esegv_u"), leaRip(7n, "rt_iso_msg_segv"), jmp("rt_iso_p_unmap_err"), label("rt_iso_p_eterm_u"), leaRip(7n, "rt_iso_msg_term"), jmp("rt_iso_p_unmap_err"), label("rt_iso_p_eenc"), leaRip(7n, "rt_iso_msg_enc"), label("rt_iso_p_unmap_err"), movMr(5n, -184n, 7n), movRm(7n, 5n, -112n), movRi(6n, 4198400n), movRi(0n, 11n), syscall(), movRm(7n, 5n, -184n), jmp("rt_iso_p_reterr"), label("rt_iso_p_earity"), leaRip(7n, "rt_iso_msg_arity"), jmp("rt_iso_p_reterr"), label("rt_iso_p_efn"), leaRip(7n, "rt_iso_msg_fn"), jmp("rt_iso_p_reterr"), label("rt_iso_p_eforms"), leaRip(7n, "rt_iso_msg_forms"), jmp("rt_iso_p_reterr"), label("rt_iso_p_eargs"), leaRip(7n, "rt_iso_msg_args"), jmp("rt_iso_p_reterr"), label("rt_iso_p_ecaps"), leaRip(7n, "rt_iso_msg_caps"), jmp("rt_iso_p_reterr"), label("rt_iso_p_elim"), leaRip(7n, "rt_iso_msg_limits"), jmp("rt_iso_p_reterr"), label("rt_iso_p_eenc0"), leaRip(7n, "rt_iso_msg_enc"), jmp("rt_iso_p_reterr"), label("rt_iso_p_einvrep"), leaRip(7n, "rt_iso_msg_inv_rep"), jmp("rt_iso_p_reterr"), label("rt_iso_p_emalrep"), leaRip(7n, "rt_iso_msg_mal_rep"), label("rt_iso_p_reterr"), call("rt_iso_mk_err"), xaRtEpiOnto);
}

/** Emit rt_iso_set_rlimit: query current hard rlimit via prlimit64(302), clamp requested cap, and enforce soft=hard limit. */
export function xaRtActEmitIsoSetRlimitOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_iso_set_rlimit"), push(5n), movRr(5n, 4n), subRi(4n, 32n), movMr(5n, -24n, 7n), movMr(5n, -32n, 6n), movRr(6n, 7n), movRi(7n, 0n), movRi(2n, 0n), leaRm(10n, 5n, -16n), movRi(0n, 302n), syscall(), movRm(8n, 5n, -32n), cmpRi(0n, 0n), jcc("ne", "rt_iso_rl_set"), movRm(9n, 5n, -8n), cmpRr(9n, 8n), jcc("ae", "rt_iso_rl_set"), movRr(8n, 9n), label("rt_iso_rl_set"), movMr(5n, -16n, 8n), movMr(5n, -8n, 8n), movRi(7n, 0n), movRm(6n, 5n, -24n), leaRm(2n, 5n, -16n), movRi(10n, 0n), movRi(0n, 302n), syscall(), cmpRi(0n, 0n), jcc("l", "rt_sw_fail_125"), movRr(4n, 5n), pop(5n), ret());
}

/** Emit rt_sandbox_worker_main lockdown: enforce RLIMIT_CORE/FSIZE/MEMLOCK/NOFILE/CPU/AS, PDEATHSIG, PR_SET_DUMPABLE=0, NO_NEW_PRIVS, and seccomp-BPF. */
export function xaRtActEmitIsoWorkerLockOnto(acc: unknown): unknown {
  return xaAsm(xaRtActEmitIsoSetRlimitOnto(acc), label("rt_iso_prctl_chk"), movRi(2n, 0n), movRi(10n, 0n), movRi(8n, 0n), movRi(0n, 157n), syscall(), cmpRi(0n, 0n), jcc("l", "rt_sw_fail_124"), ret(), label("rt_sandbox_worker_main"), andRi(4n, -16n), pushI(0n), xaRtProWith(11n, 112n), movRi(7n, 4n), movRi(6n, 0n), call("rt_iso_set_rlimit"), movRi(7n, 1n), movRi(6n, 0n), call("rt_iso_set_rlimit"), movRi(7n, 6n), movRi(6n, 0n), call("rt_iso_set_rlimit"), movRi(7n, 7n), movRi(6n, 4n), call("rt_iso_set_rlimit"), movRi(7n, 0n), movRi(6n, 60n), call("rt_iso_set_rlimit"), movRi(7n, 9n), movRi(6n, 536870912n), call("rt_iso_set_rlimit"), movRi(7n, 1n), movRi(6n, 9n), call("rt_iso_prctl_chk"), movRi(7n, 4n), movRi(6n, 0n), call("rt_iso_prctl_chk"), movRi(7n, 38n), movRi(6n, 1n), call("rt_iso_prctl_chk"), movRi(0n, 35n), movMr(5n, -128n, 0n), leaRip(0n, "rt_iso_seccomp_bpf"), movMr(5n, -120n, 0n), movRi(7n, 1n), movRi(6n, 0n), leaRm(2n, 5n, -128n), movRi(0n, 317n), syscall(), cmpRi(0n, 0n), jcc("ne", "rt_sw_fail_123"));
}

/** Read, structurally validate, and decode the 5-element length-prefixed sandbox request vector from stdin (fd 0). */
export function xaRtActEmitIsoWorkerRunOnto(acc: unknown): unknown {
  return xaAsm(acc, movRi(0n, 9n), movRi(7n, 0n), movRi(6n, 4198400n), movRi(2n, 3n), movRi(10n, 34n), movRi(8n, -1n), movRi(9n, 0n), syscall(), cmpRi(0n, 0n), jcc("le", "rt_sw_fail_1"), movMr(5n, -104n, 0n), movRi(7n, 0n), leaRm(6n, 0n, 20n), movRi(2n, 4n), call("rt_read_exact"), cmpRi(0n, 0n), jcc("e", "rt_sw_fail_1"), movRm(8n, 5n, -104n), leaRm(8n, 8n, 20n), movRi(9n, 0n), movRx32(2n, 8n, 9n), cmpRi(2n, 1n), jcc("l", "rt_sw_fail_1"), cmpRi(2n, 4194304n), jcc("a", "rt_sw_fail_1"), movMr(5n, -112n, 2n), movRi(7n, 0n), movRm(6n, 5n, -104n), addRi(6n, 24n), call("rt_read_exact"), cmpRi(0n, 0n), jcc("e", "rt_sw_fail_1"), movMr(5n, -136n, 13n), movRm(7n, 5n, -104n), addRi(7n, 24n), movRm(6n, 5n, -112n), addRr(6n, 7n), subRi(4n, 32n), movRi(1n, 65536n), movMr(4n, 0n, 1n), movRi(1n, 262144n), movMr(4n, 8n, 1n), movRi(1n, 65536n), movMr(4n, 16n, 1n), movRr(13n, 4n), movRi(2n, 0n), call("rt_tcp_validate_val"), addRi(4n, 32n), movRm(13n, 5n, -136n), movRm(8n, 5n, -104n), addRi(8n, 24n), movRm(9n, 5n, -112n), addRr(8n, 9n), cmpRr(0n, 8n), jcc("ne", "rt_sw_fail_1"), movRm(8n, 5n, -104n), movRi(1n, 1n), shlRi(1n, 62n), movRm(9n, 5n, -112n), orRr(9n, 1n), movMr(8n, 16n, 9n), movRr(7n, 8n), call("rt_msg_decode"), cmpRi(2n, 0n), jcc("e", "rt_sw_fail_1"), movMr(5n, -40n, 0n), movRr(8n, 0n), andRi(0n, 7n), cmpRi(0n, 5n), jcc("ne", "rt_sw_fail_1"), movRm(0n, 8n, -5n), andRi(0n, 248n), cmpRi(0n, 104n), jcc("ne", "rt_sw_fail_1"), movRm(0n, 8n, 3n), cmpRi(0n, 5n), jcc("ne", "rt_sw_fail_1"));
}

/** Catch parse errors during isolated source-string parsing and wrap them as #(err msg) for the pipe reply. */
export function xaRtActEmitIsoWorkerPcatchOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_sw_parse_catch"), movMr(5n, -48n, 0n), leaRip(7n, "rt_sym_err_cstr"), movRi(6n, 3n), call("rt_intern_buf"), movMr(5n, -40n, 0n), movRi(7n, 32n), call("rt_alloc"), movRi(2n, 8296n), movMr(0n, 0n, 2n), movRi(1n, 2n), movMr(0n, 8n, 1n), movRm(8n, 5n, -40n), movMr(0n, 16n, 8n), movRm(9n, 5n, -48n), movMr(0n, 24n, 9n), movRr(7n, 0n), call("rt_vec_rem_chk"), jmp("rt_sw_enc_reply"));
}

/** Parse a source-string forms input inside sandbox fuel/memory/stack limits via rt_parse_lisp before invoking the JIT sandbox. */
export function xaRtActEmitIsoWorkerParseOnto(acc: unknown): unknown {
  return xaAsm(acc, movRm(7n, 5n, -96n), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 2n), jcc("ne", "rt_sw_forms_ready"), movRm(0n, 7n, 6n), cmpRi(0n, 1048576n), jcc("a", "rt_sw_fail_1"), movRm(8n, 5n, -64n), testRi(8n, 7n), jcc("ne", "rt_sw_fail_1"), sarRi(8n, 3n), cmpRi(8n, 1n), jcc("l", "rt_sw_fail_1"), cmpRi(8n, 67108864n), jcc("g", "rt_sw_fail_1"), movRm(9n, 5n, -56n), testRi(9n, 7n), jcc("ne", "rt_sw_fail_1"), sarRi(9n, 3n), cmpRi(9n, 1n), jcc("l", "rt_sw_fail_1"), cmpRi(9n, 1000000000n), jcc("g", "rt_sw_fail_1"), movGsr(344n, 5n), movGsr(352n, 4n), leaRip(0n, "rt_sw_parse_catch"), movGsr(360n, 0n), movGsr(376n, 3n), movGsr(384n, 14n), movGsr(392n, 15n), movRi(0n, 0n), movGsr(424n, 0n), movGsr(496n, 0n), movGsr(65528n, 0n), movGsr(416n, 12n), movGsr(328n, 9n), movGsr(336n, 8n), movGsr(368n, 13n), movGsr(408n, 12n), movRr(1n, 13n), subRr(1n, 12n), cmpRr(1n, 8n), jcc("be", "rt_sw_pcap_ok"), movRr(13n, 12n), addRr(13n, 8n), label("rt_sw_pcap_ok"), xaRtEmitClampFloorOnto("rt_swpf"), movRi(0n, 2n), movGsr(320n, 0n), movRm(7n, 5n, -96n), call("rt_parse_lisp"), movMr(5n, -96n, 0n), movRi(0n, 0n), movGsr(320n, 0n), movGsr(496n, 0n), movRrip(0n, "rt_main_stk_limit"), movGsr(504n, 0n), movGsr(65504n, 0n), movRi(0n, 0n), movGsr(424n, 0n), movRgs(13n, 368n), jmp("rt_sw_forms_ready"), xaRtActEmitIsoWorkerPcatchOnto, label("rt_sw_forms_ready"));
}

/** Invoke rt_b_xa_jit_sandbox with caps=none, wire-encode the reply (capping at 4 MiB), write to stdout (fd 1), and exit_group. */
export function xaRtActEmitIsoWorkerFinOnto(acc: unknown): unknown {
  return xaAsm(acc, leaRip(7n, "rt_iso_cstr_none"), movRi(6n, 4n), call("rt_str_from_buf"), movMr(5n, -72n, 0n), movRm(8n, 5n, -40n), movRm(0n, 8n, 11n), movMr(5n, -96n, 0n), movRm(0n, 8n, 19n), movMr(5n, -88n, 0n), movRm(0n, 8n, 27n), movMr(5n, -80n, 0n), movRm(0n, 8n, 35n), movMr(5n, -64n, 0n), movRm(0n, 8n, 43n), movMr(5n, -56n, 0n), movRi(0n, 7n), movMr(5n, -40n, 0n), xaRtActEmitIsoWorkerParseOnto, movRi(7n, 6n), leaRm(6n, 5n, -96n), call("rt_b_xa_jit_sandbox"), label("rt_sw_enc_reply"), movMr(5n, -40n, 0n), movRm(2n, 5n, -64n), sarRi(2n, 3n), cmpRi(2n, 4096n), jcc("ge", "rt_sw_rc_lo"), movRi(2n, 4096n), label("rt_sw_rc_lo"), cmpRi(2n, 4194304n), jcc("be", "rt_sw_rc_ok"), movRi(2n, 4194304n), label("rt_sw_rc_ok"), movMr(5n, -112n, 2n), movRr(7n, 0n), movRm(6n, 5n, -104n), call("rt_iso_encode_into"), cmpRi(2n, 0n), jcc("e", "rt_sw_rep_big"), cmpRi(0n, 0n), jcc("le", "rt_sw_rep_big"), movRm(8n, 5n, -112n), cmpRr(0n, 8n), jcc("be", "rt_sw_send"), label("rt_sw_rep_big"), leaRip(7n, "rt_iso_msg_rep_big"), call("rt_iso_mk_err"), movMr(5n, -40n, 0n), movRr(7n, 0n), movRm(6n, 5n, -104n), movRi(2n, 4096n), call("rt_iso_encode_into"), cmpRi(2n, 0n), jcc("e", "rt_sw_fail_1"), label("rt_sw_send"), movMr(5n, -112n, 0n), movRm(8n, 5n, -104n), leaRm(8n, 8n, 20n), movRi(9n, 0n), movXr32(8n, 9n, 0n), movRi(7n, 1n), movRr(6n, 8n), movRm(2n, 5n, -112n), addRi(2n, 4n), call("rt_write_all"), movRi(7n, 0n), movRi(0n, 231n), syscall(), label("rt_sw_fail_125"), movRi(7n, 125n), jmp("rt_sw_do_exit"), label("rt_sw_fail_124"), movRi(7n, 124n), jmp("rt_sw_do_exit"), label("rt_sw_fail_123"), movRi(7n, 123n), jmp("rt_sw_do_exit"), label("rt_sw_fail_1"), movRi(7n, 1n), label("rt_sw_do_exit"), movRi(0n, 231n), syscall());
}

/** Assemble the OS-process + seccomp-BPF isolated sandbox parent and worker routines. */
export function xaRtActEmitIsoSandboxOnto(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaRtActEmitIsoHelpersOnto(__th_1);
  const __th_3 = xaRtActEmitIsoTimeWaitOnto(__th_2);
  const __th_4 = xaRtActEmitIsoWriteTimedOnto(__th_3);
  const __th_5 = xaRtActEmitIsoReadTimedOnto(__th_4);
  const __th_6 = xaRtActEmitIsoParentValOnto(__th_5);
  const __th_7 = xaRtActEmitIsoParentLimEncOnto(__th_6);
  const __th_8 = xaRtActEmitIsoParentSpawnOnto(__th_7);
  const __th_9 = xaRtActEmitIsoParentIoOnto(__th_8);
  const __th_10 = xaRtActEmitIsoParentDecOnto(__th_9);
  const __th_11 = xaRtActEmitIsoParentReapOnto(__th_10);
  const __th_12 = xaRtActEmitIsoParentErrsOnto(__th_11);
  const __th_13 = xaRtActEmitIsoWorkerLockOnto(__th_12);
  const __th_14 = xaRtActEmitIsoWorkerRunOnto(__th_13);
  return xaRtActEmitIsoWorkerFinOnto(__th_14);
}

/** Top-level emitter assembling the entire multicore actors, binary codec, TCP transport, thread-pool, futures, and isolated sandbox runtime. */
export function xaRtEmitActorsAllOnto(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaRtActEmitLocksPidsOnto(__th_1);
  const __th_3 = xaRtActEmitSecRtOnto(__th_2);
  const __th_4 = xaRtActEmitMsgSlabOnto(__th_3);
  const __th_5 = xaRtActEmitMsgEncHelpersOnto(__th_4);
  const __th_6 = xaRtActEmitMsgEncodeOnto(__th_5);
  const __th_7 = xaRtActEmitMsgEncAggOnto(__th_6);
  const __th_8 = xaRtActEmitMsgLocalExtOnto(__th_7);
  const __th_9 = xaRtActEmitMsgDecodeOnto(__th_8);
  const __th_10 = xaRtActEmitMsgDecAggOnto(__th_9);
  const __th_11 = xaRtActEmitMdecLocalExtOnto(__th_10);
  const __th_12 = xaRtActEmitMailboxOnto(__th_11);
  const __th_13 = xaRtActEmitSpawnFreezeOnto(__th_12);
  const __th_14 = xaRtActEmitCopyCaptureOnto(__th_13);
  const __th_15 = xaRtActEmitXferOnto(__th_14);
  const __th_16 = xaRtActEmitSpawnOnto(__th_15);
  const __th_17 = xaRtActEmitChildExitOnto(__th_16);
  const __th_18 = xaRtActEmitSendRecvOnto(__th_17);
  const __th_19 = xaRtActEmitRecvTimeoutMonOnto(__th_18);
  const __th_20 = xaRtActEmitRecvMonitorPartOnto(__th_19);
  const __th_21 = xaRtActEmitTcpHelpersOnto(__th_20);
  const __th_22 = xaRtActEmitNetEnvOnto(__th_21);
  const __th_23 = xaRtActEmitNetCookieOnto(__th_22);
  const __th_24 = xaRtActEmitNetCryptoOnto(__th_23);
  const __th_25 = xaRtActEmitNodeListenOnto(__th_24);
  const __th_26 = xaRtActEmitTcpWorkersOnto(__th_25);
  const __th_27 = xaRtActEmitNodeConnectOnto(__th_26);
  const __th_28 = xaRtActEmitPoolPmapOnto(__th_27);
  return xaRtActEmitIsoSandboxOnto(__th_28);
}

