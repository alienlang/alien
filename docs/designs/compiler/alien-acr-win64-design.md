# Alien Concurrency Runtime on Windows x64

Status: approved (v5) after independent three-way design review. The port has since landed, so this document is the design and its history rather than a description of what works. For the current state, read the [Windows guide](../../windows.md).

## At a Glance

Windows x64 can already produce stock COFF objects. It cannot build the
[Alien Concurrency Runtime (ACR)](../../acr.md). The x64 ACR object compiler
selects a pthread runtime with Linux system calls. Opening just the command-line
check would select the wrong compiler or emit an unusable program.

Add a Windows-only ACR object route. Run preemptible actors on Windows fibers,
not one thread per actor. Keep the scheduler, mailbox, heap and supervision
rules. Use native address waits for idle workers, separate threads for blocking
files and a Winsock readiness reactor. Select these at compile time. Neither
stock Windows programs nor another ACR target should pay for the port.

## Contract and Limits

Target standalone console programs on native Windows 10 or later, AMD64,
MSVC ABI. The cross-driver form is
`alien --target x86-64-pc-windows-msvc --acr --file app.aln --out-obj app.obj`.
The native driver implies that target. Both also accept `--link-exe app.exe`
instead of `--out-obj`. The object defines `main`. Emitting bytes needs no
SDK. Linking needs Windows import libraries; running on Windows is mandatory
before release. The mechanisms and tests below are proposals, not results.

- Support local spawn, preemption, selective receive, timers, links, monitors,
  supervision, futures and structured parallelism. Include sharded
  [string ETS](../../../lib/acr_mods/acr_ets.aln) and [packed integer ETS](../../../lib/acr_mods/acr_ets_i64.aln).
  Preserve [references](../../../lib/acr_mods/acr_ref.aln), `rt_acr_make_ref`,
  `rt_acr_pid_alive`, `rt_acr_sys_time_ns`, hash seeding, mutable vector
  ownership and expiry by timed receive. No substitute process-global table.
- Support the file subset below and nonblocking [ACR networking](../../../lib/acr_mods/acr_net.aln):
  TCP supports listen, connect, accept, string write, read, peer address, owner
  CAS and close. UDP supports bind, send-to, receive-from, batch send and
  receive, and close. The reactor provides monotonic time. Include IPv4 and
  IPv6. Winsock sends the datagrams in a batch individually. Batch receive waits
  for readiness before allocating its buffer and
  drains up to 64 queued datagrams in arrival order. GRO receive returns at most
  one whole datagram. Enabling GRO returns nil, and GSO send returns
  ENOPROTOOPT (-92) so callers can fall back to batch send. Reject reuse-port
  and splice. Transfer tuples reach a dispatcher at the write
  boundary even when the value's shape is known only at runtime, so a
  half-close works and the rest answer rather than raising a type error. The
  library sends no splice or io_uring tuple there: `acr-net-uring-probe`
  returns -38, `acr-net-uring-shards` 0 and `acr-net-splice` nil.
  Sendfile came later, once a web server needed it: bounded reads on the
  dirty file lane, sent through the reactor, because TransmitFile does not
  fit a readiness reactor.
- Accept numeric addresses and the API's local `localhost` shortcut (family
  loopback), not implicit hostname lookup. Keep explicit `acr-dns-query-server`
  over UDP. Split platform discovery out of `acr-dns-resolve` behind a
  target-selected library hook before inlining. On Windows return a singleton
  for literals, loopbacks for `localhost` and nil for other names. Never read
  `/etc/hosts` or `/etc/resolv.conf` on the current drive. Keep the existing
  resolver elsewhere. Test aliases and closures of the public wrapper too.
- Preserve capability checks, results, errors, deadlines, monitor reasons and
  exit status. No Unix sockets, signals, child process control, cross-process
  futexes, shared rings, file mapping, distributed nodes, JIT, foreign callbacks
  or arbitrary native calls. No silent blocking or stock fallback.
- Keep `--lib`, static libraries, DLLs and header exports closed. A later
  library design must handle host attach, detach, repeated initialization,
  joins and unload safety. Process exit is not a library shutdown protocol.

## Compiler Routes

### Cross Driver and Direct Entry

1. [Target parsing](../../../tools/alien_cli/xa_cli_core.aln) normalizes
   `x86_64-pc-windows-msvc`, `x86-64-windows` and `win64` to the canonical
   triple. `--runtime acr` selects the same mode as `--acr`. The descriptor in
   [xa_air.aln](../../../src/air/xa_air.aln) already selects x64, Windows,
   COFF and a thread context (TC) in `r15`. Do not add another triple.
2. In [xa_cli_compile.aln](../../../tools/alien_cli/xa_cli_compile.aln),
   `xac-acr-obj-target-p` accepts Apple and Android, plus Linux x64 or Arm64
   in effective library or object mode. [xac-acr-conflict-err](../../../tools/xa_cli.aln)
   rejects Windows. `xac-acr-obj-kind` only names Mach-O or ELF64.
   `xac-obj-compile-argv` delegates to `xac-apple-acr-obj-argv`, which would
   choose Arm64 for Windows. Check the exact descriptor and standalone output
   mode separately. Name COFF in diagnostics and help.
3. Share one x64 object predicate with
   [xac-on-expected-route](../../../tools/alien_cli/xa_cli_opt_notes.aln).
   Exclude Windows from the actor-free shortcut in
   [xac-do-compile-file-ex](../../../tools/alien_cli/xa_cli_compile_b.aln).
   Even constant programs must reach the ACR compiler and report `M.route`
   as `acr-x64`, not `acr-a64` or stock.
4. The direct [xa-acr-compile-x64-obj-cli](../../../src/acr/xa_acr_compile.aln)
   uses `xa-obj-cli-parse`, defaults to Android x64 and requires `--file` and
   `--out-obj`. `xa-acr-x64-obj-td` and `xa-acr-lib-td` convert Linux x64 to
   Android x64. `xa-acr-compile-x64-obj-td-fpc-on` then checks x64 **and
   Android**. Its `xa-acr-x64-obj-emit-elf` sets `tc-r15` true and `win64` nil.
   Branch on explicit Windows before conversion, keep existing defaults
   elsewhere and validate options again before reading forms or writing output.

Allow one bundled source, default `-O1` or `-O2`, `--strict-types`, `--gc-size`,
`--fp-contract` and validated notes options on the cross route. Forward only
implemented backend options. Reject unknown, duplicate or ignored options,
including PGO, tracing, profiling, sandbox, fast/daemon modes, manifest,
`--run`, `--bin`, `--out-elf`, Apple SDK flags, `--acr-coop`, `--acr-rt-qos`,
`--acr-workers`, `--no-actor-fastpath`, `--lib-tc`, `--win64-leaf-tier2`,
`--no-typecheck`, non-all `--caps`, `--check-contracts`, `-g`, `--hidden`,
`--freestanding`, `--otel`, export options, shared runtime, function sections
and XAO. Keep the non-Linux ACR rejection in
[alien-link](../../../tools/xao_linker/xa_xao_cli.aln).

### Native Windows Package

The separate Windows host reaches the compiler without the POSIX driver. Its
sources are in `tools/cli/`; the [host guide](../../multi-target.md#native-windows-x64-host-build)
covers the build and use. [xa_windows_cli.aln](../../../tools/cli/xa_windows_cli.aln)
and [xa_windows_run.aln](../../../tools/cli/xa_windows_run.aln) call `xawd-main`
with different run flags. [xa_windows_driver.aln](../../../tools/cli/xa_windows_driver.aln)
bundles imports and calls the adjacent compiler with `--call <entry> --`.
[xa_windows_compiler.aln](../../../tools/cli/xa_windows_compiler.aln) accepts
only the stock and actor object entries. Both ends keep this contract:

- In `xawd-parse` and help, allow one `--acr` or `--runtime acr` only for
  `alien.exe`, with `--file`, repeatable `--lib-dir`, `-O1` or `-O2` and one
  `--out-obj` or `--link-exe`. Retain the output **kind** until validation:
  `--bin` aliases linking for stock, not for ACR. Reject other flags, including
  explicit targets on this implicit-target driver. Do not change script
  arguments after `--`, `alien-run.exe` or the formatter.
- Keep `xawd-bundle` checks and import order. In `xawd-build` change only the
  selected compiler call for ACR: `--call xa-acr-compile-x64-obj-cli --`,
  canonical explicit target, staged file and object and selected optimization.
  Add precisely this second dispatch to the compiler host. Require the Windows
  target and this argument subset there too, never the Android default. Turn
  the returned object path into success status, not an integer result. Keep
  usage errors separate from compiler errors and preserve child status.
- Rebuild the host from the assembled compiler via
  [prepare_windows_host.aln](../../../tools/scripts/prepare_windows_host.aln). Retain the ACR entry transitively,
  typecheck without `!jit` and keep sandbox-dependent macro expansion and
  daemon evaluation unavailable. Do not add an arbitrary `--call` dispatcher.
  Preserve [xa_windows_host.aln](../../../tools/cli/xa_windows_host.aln) image-relative tools, absolute linker lookup,
  wide argument quoting, private staging, output identity checks, publication
  only on success and cleanup on failure. No shell or recursive CLI invocation.
- `xawd-link` uses `link.exe /subsystem:console /entry:main /nodefaultlib`.
  Keep this CRT-free path distinct from `xac-build-win-link-argv` with console
  CRT and `libcmt.lib` (`link.exe` or `lld-link`). Both use `kernel32.lib`,
  `ws2_32.lib` and `bcrypt.lib`. Add `Synchronization.lib` and `/CETCOMPAT`
  for ACR only. Document both recipes for external links. The ACR entry must
  take argv from the Windows PAL, need no CRT state and explicitly exit with
  the program status in either case. Never mark stock binaries CET-compatible
  on the strength of these tests.

## Build a Windows Manifest, Not a Patched ELF Image

- Keep `xa-air-m4b-stage1-user-mt-fpc-on` on the real target. Reuse
  [xa-acr-audit-and-rewrite-mod](../../../src/acr/xa_acr_pass.aln) for hook
  identity, arity, value types, capabilities, closure restrictions and polls
  after closure setup and on loops. For Windows eligibility trace from the
  standalone entry and live initializers through calls, tails, code addresses,
  closure constructors and referenced data to a fixed point. Indirect calls
  range over this closed set of address-taken functions and builtin closures.
  Reject any live forbidden target, not unused helpers in `acr_net`. No
  untracked code pointers or foreign producers are allowed.
- Seal every hook stub in the preemptive Windows build, and only there. As soon
  as the expanded program is scanned, `xa-acr-seal-source` replaces the portable
  bodies by a receive, whose result and effects are unknown. That is before type
  inference, the `-O2` source optimizer and call lowering, so none of them can
  inline a body, split its function or take a fact from it. The declared result
  type of a stub goes too: a routine returns what it returns, and the callers
  test it. The parameters stay boxed, whatever their types.
  `xa-acr-p-seal-hooks` then puts the runtime call into each stub before AIR
  optimization, so a hook without a call left was called in dead code only, and
  the program is accepted.
- Refuse a malformed stub (wrong capability, number of parameters or results, or
  a float result) that the entry or a top-level form reaches in the scanned
  program, at `-O1` and `-O2` alike and also in dead code. The functions that the
  optimizer leaves behind cannot tell. Count the results of a stub and of all
  functions that it reaches before any body goes, since a stub returns what its
  last call returns, and look through newtypes. Update only the callers of a
  function whose count changed, so the time stays in proportion to the program.
  A malformed stub that is not reached stays an ordinary function, which the
  object leaves out.
  `alien --emit-air --acr --target win64` prints the sealed module.
- Select portable forms and Windows replacements before
  `xa-acr-prepare-manifest-td`. The [optional runtime driver](../../../src/acr/xa_acr_driver.aln)
  checks more than live code. Reconcile passive references, signatures, data,
  assembly and open-world roots as a group. Verify privileged AIR, bridge
  calls and relocations before shaking. Root callbacks escaping to Windows.
- Do not reuse `xa-acr-c-full-manifest-r15` unchanged. Its switch prefetch
  patch expects a particular prologue. `xa-acr-rt-asm-ir-r15` still includes
  raw `mremap` and `madvise`. Remove the Android pthread swap, Linux startup,
  signal, epoll and io_uring paths and data, even dormant stubs. Preserve
  fatal exit codes 124/125 via the Windows exit path.
- Share `xa-acr-x64-obj-compile-user` with the [Win64 allocator](../../../src/air/xa_air_ra.aln).
  Inline the `r15` decrement after peepholes. Run `xa-acr-c-verify-user-ir`
  with exact jump-table edges, entry and landing roots and `r15` encoding.
  Reject poll-free cycles and bypasses. Compute `acr_max_frame` from final
  frames including spills, minimum 4096 bytes. A probe is not a poll.
- Follow [xa-obj-finish-x64-live](../../../src/comp/xa_comp_mod_lib_rt.aln)
  for main, quotes, `xa-obj-coff-init-program-ir-qs`, closures, PAL data and
  BSS. Start from [xa-obj-x64-tramps-shaken](../../../src/xa_comp_mod_obj.aln)
  with `win64-p` and `tc-r15-p` true, substituting the unwind paths below.
  Never append the ACR SysV hardware leaves. Check register saves and feature
  dispatch for every retained leaf, including `rt_sha256_blocks_shani`,
  `rt_x64_u8_copy_avx512` and `rt_crc32c_hw`. Wrap unsafe leaves to preserve
  Win64 nonvolatiles or use portable code.
- Apply `xa-acr-c-gc-run-gate-x64` exactly once to route `rt_gc_entry` to the
  Windows variant of `rt_acr_gc_run`. Root it before shaking and inspect the
  resolved call. Reject duplicate labels, extern collisions, invalid debug
  scope and imports outside the allowlist. Emit `xa-emit-x64-obj-bundle-opts`
  with the original target, `tc-r15` and `win64` true, then `xa-obj-coff-emit`.
  Keep [encoder](../../../src/ir/xa_ir_asm_enc.aln) bans on syscall (53) and
  GS-base operations (177/178). Audit literal instruction bytes too.

Before emitting a standalone entry, apply the same post-expansion arity
check as the stock Windows object compiler to the selected `xa-cli-main`,
then `main` if absent. Never call an entry that expects arguments. Cover
both names, generated definitions and both optimization levels through the
cross CLI, native package and direct ACR compiler in wave 5.

## Context, Stack and Thread Information Block

The [existing switch](../../../src/acr/xa_acr_x64_switch.aln) uses a 56-byte
saved frame and a 72-byte synthetic first frame. Changing `rsp` and `r15`
alone leaves Windows describing the previous stack. The thread information
block (TIB) holds `StackBase` at `GS:[8]` and a moving `StackLimit` at
`GS:[16]`. Neither is an allocation handle. Writing them would not transfer
guards, fiber-local data or hardware shadow-stack state.

Use `ConvertThreadToFiberEx` on each new scheduler thread and `CreateFiberEx`
per actor, both with `FIBER_FLAG_FLOAT_SWITCH`. Only `SwitchToFiber` switches
contexts. Never write GS, copy the TEB, synthesize a return address or suspend
a thread asynchronously. Keep `rt_acr_ctx_switch(out, in, tc)`. On Windows
`act+24` and `worker+40` hold stable fiber handles, not stack pointers.
Check outgoing slot and incoming TC ownership. Leave `r15` pointing at the
outgoing TC until Windows saves it. A resumed fiber recovers its own `r15`.

Alien arguments start in `rdi,rsi,rdx,rcx,r8,r9`. A native entry receives its
first argument in `rcx`. Save external nonvolatiles (`rbx,rbp,rdi,rsi,r12-r15`
and low 128 bits of `xmm6-15`) and FP control state, so Alien code may use
every XMM register. External calls use `rcx,rdx,r8,r9`, stack arguments
after 32 bytes of home space, 16-byte pre-call alignment and no red zone.
Narrow Win32 results before testing sign or zero.

Use fixed `nofp` bridges: push saved GPRs, subtract one fixed frame and save
XMM lanes with recognized `movaps` or `movups` stores relative to `rsp`.
Do not rely on GPR stores the [COFF writer](../../../src/obj/xa_obj_coff.aln)
cannot describe. Finish all saves before body instructions. Check prologue
size (at most 255 bytes) **after** probe expansion, and match `.pdata` and
`.xdata` to actual nonleaf ranges, continuations and legal epilogues. Reject
unrepresentable frames, never truncate metadata.

In the actor callback save native `rbp` before zeroing it as the GC frame-chain
terminator. No `SET_FPREG` on that bridge. Set `rbx,r14` to nil (7), `r12,r13`
to heap cursor and limit and `r15` to the TC at `act+32`. After stack validation
call `rt_acr_actor_entry`. All exits hand back. Never return from a fiber start
routine: that exits its thread. Only the scheduler deletes an inactive actor
fiber. Convert the scheduler fiber back on its own thread at final exit.

### Nonlocal Control Flow Under CET

A fiber switch is not an unwind. For this target use **ordinary returns** to
propagate Alien escapes, including on native main. Each outstanding machine
call must execute its matching `ret` before an older frame resumes. Do not use
[rt_sb_longjmp or rt_unwind_return](../../../src/xa_comp_mod_tramp.aln), the
[inline multi-value catch return](../../../src/be/x64/xa_be_x64_term.aln) or
[cleanup rethrow jumps](../../../src/comp/xa_comp_mod_xis.aln) that restore an
older `rsp` and jump. Unwind metadata alone cannot pop a CET shadow stack.

- Before optimization give potentially escaping Alien calls a second, cold
  successor. Use a per-TC pending tag (error, return, forced exit), handler
  identity and preallocated GC-scanned payload slots for the message or all
  return values and count. Include them in root updates. Trap producers now
  return pending instead of being assumed `noreturn`. Cover runtime AIR,
  indirect calls, polls, guard faults and handwritten trampolines, not just
  user calls. Exempt only proven nonescaping calls and true process exits.
- Test the tag before using a result, applying a tail guard or running user
  code. Restore this frame's saves, roots, temporary resources and arena
  watermark on the cold edge. Return pending through its own epilogue unless
  it owns the next handler. True tail jumps discard no return address and
  require no local handler or cleanup obligation. Preserve the constant-stack
  [tail guard](../../../src/air/rt/xa_air_rt_link_b.aln) on normal returns.
- Dispatch locally by handler ID, including escapes in the handler's own
  frame. Preserve the [task and cleanup barriers](../../language-guide.md#conditionals-branching--non-local-return-catch-return).
  Pop a handler before running it. Save pending values in rooted frame slots,
  clear the tag for cleanup, drain defers once in LIFO order and resume or
  supersede the escape on cleanup failure. Reload moved roots and the current
  heap registers. Only the matching catch consumes a return or `xa-try` error;
  a forced exit stays terminal even if cleanup traps. Apply the bounded
  forced-cleanup rule below. Replace `rt_acr_actor_catch`'s saved-context path
  with local lock and resource cleanup and error handback. No escape crosses
  a native callback, fiber or thread. Native faults are not Alien errors.
- Verify the final call graph and cold successors, including formerly terminal
  branches to shared error labels. Reject missing checks, cross-frame jumps,
  unmatched stack adjustments and unrooted values. Measure the added branches
  on Windows ACR only. A failure here blocks release, not CET enforcement.

For Windows ACR, derive terminal edges from the selected escape ABI. In
`xa-acr-verify-post-ra-cfg-norm` retain real fallthrough, pending-tag branches,
local catch targets and slow-poll continuations even for labels that the stock
`rt_err_*` and trap lists call terminal. Normalize returning trap jumps into
calls with explicit successors. Exempt only transfers that cannot return or
resume. Wave 1 rejects a poll-free cycle whose sole back edge traverses a
returning error producer and catch, and accepts it with a poll inserted.
Apply the same classification to `xa-be-x64-noreturn-rt-p` and
`xa-be-x64-tc-ovf-noreturn-p`, including sibling MIR, peephole, GC liveness
and cold-folding predicates. Keep a value live across that returning call
and verify its value in the catch.

The native main bridge checks the pending tag on return from `xa_init_program`
before freezing or entering user code, and again after user entry. An uncaught
error or stray nonlocal return saves status 1 without decoding `rax` and
starts the five-second shutdown deadline **before** attempting any diagnostic.
Always attempt `LispError: ...` (bad return for a stray return), including
before lazy runtime startup. Hand one dedicated native writer a pre-reserved
64 KiB process-owned buffer, truncating longer diagnostics at a UTF-8 boundary
with a marker. It writes to stderr, handling short writes, with no GC or
recursive error path. Main waits for writer completion and any runtime drain
within the same deadline. Thread creation or write failure loses the message,
not the saved status. A stalled writer takes the process timeout path even if
there is no scheduler. Never release its storage while it is active.

Waves 2 to 4 compare exact stderr and status 1 for initializer and entry errors
before first I/O, after dirty I/O and with live actors, with and without defers.
Repeat initialization and live-actor failure with a full unread stderr pipe;
require child exit with status 1 within the bound plus scheduling tolerance.

### Stack Budget and Heap Ownership

- Keep `ALIEN_ACR_STACK_KB` (64 to 2048, default 256) as usable bytes `U`
  after conversion. Reserve headroom `H` of 256 KiB plus page-rounded
  `acr_max_frame`. Request `U + H + 64 KiB` committed, rounded up to 64 KiB,
  plus 64 KiB reserve for guard and growth. Check all arithmetic. At default
  stack and minimum frame the requested commit is 640 KiB per actor.
- Keep `ALIEN_ACR_MAX_LIVE` (default 100000) as a count ceiling, not a capacity
  promise. Also charge the full stack reservation against a Windows process
  budget of 4 GiB before creation, refund on rollback or deletion. At 704 KiB
  reserved per default actor this admits at most 5,957 actors. This bounds
  stack commitments, not total memory. The OS may refuse earlier. Report
  `ACR max live actors limit exceeded` for count exhaustion and
  `ACR actor spawn error` for stack budget or allocation failure.
- In the callback anchor `rsp` inside `GetCurrentThreadStackLimits`. Verify
  with `VirtualQuery` that `U + H` plus a page below the anchor is committed,
  writable and unguarded. Set `TC+504` to `anchor - U`. Retain frame-sized
  guards and page probes (opcode 182). Raise the Alien error before exhausting
  headroom, not after an access violation. Recheck TIB bounds on migration in
  tests, not on every switch.
- Keep `act+40/+48` exclusively stack bounds: low validated address and span
  to the anchor, zero before validation. The [shared equality floor](../../../src/air/rt/xa_air_rt_w1_data_poly.aln)
  at `act+40 + 20480` must stay inside validated headroom. Audit every shared
  and optional reader. Never derive a heap pointer from these fields.
- The [existing non-slab nursery](../../../src/acr/xa_acr_runtime_core.aln)
  starts at `tc + 123008`; the slab layout uses `stk + ssz + 3456`. Use
  neither on Windows. Give each actor a Windows-only ownership record with
  independent reservations for the 131072-byte TC, base nursery and remembered
  set. Record actual bases and sizes separately from active views, including
  grown replacements and old/alternate generations. No interior frees.
- Set `acr_slab_enabled = 0`. Remove [slab arena borrowing](../../../src/air/rt/xa_air_rt_w1_sys_gc_b.aln),
  stack and old-generation pooling, partial unmaps, page discard, snapshots,
  delta restore, detach and TC relocation. Copy linear messages with ownership
  transfer and failure cleanup. Use the record in `rt_acr_init_tc`, growth,
  unspill, remembered-set replacement, `rt_acr_old_free`, actor finish, reap,
  `rt_acr_free_actor_region` and both spawn rollback paths. Swap nurseries
  only when empty with no pending remembered entries. Copy live remembered
  entries before replacing their buffer. Keep base buffers for restoration.
  Release retired reservations once via `VirtualFree(base, 0, MEM_RELEASE)`.

## Scheduling and Lifetime

Keep [M:N scheduling](../../../src/acr/xa_acr_runtime_sched.aln). Native main
stays on its own stack. Workers retain scheduler TC at `+48`, current actor at
`+88`, local queues, remote injection, work stealing and receive heap at `+24`.
Keep the actor TC budget at 122880, actor at 122888, worker at 122896,
suppression and pending preemption at 122904 and 122912, try state at 122920,
handback reason at 122928 and deadline at 122936. Reasons 1, 2/6, 3/4 and 5
mean preemption, receive park, termination and I/O park respectively.

An actor cannot become runnable until its old scheduler regains control.
Claim once, install the new worker and running state, then resume. Reload the
worker after every switch. Never migrate a cached scheduler handle, thread-local
pointer, thread-affine resource, unread last error or outstanding native call
other than the switch itself.

### Handback and Cancellation

- Select handback **before** direct-handoff mutations. Cover send in
  `xa_acr_runtime.aln`, receive and park in `xa_acr_runtime_sched.aln`,
  inline park in `xa_acr_compile.aln` and I/O in `xa_acr_links.aln`. Omit node
  backoff and the `worker+96` deferred unlock. Record intent while running.
  Never switch with mailbox, worker or subsystem locks held.
- Producers record sticky wakes under the mailbox lock. After handback take
  mailbox then current worker lock. Recheck mail, forced exit, completion and
  deadline. Enqueue once or commit the park. Preserve `act+16` states 0 ready,
  1 running, 4 mail and 5 I/O. Change timer membership (`+128/+136/+144`)
  with the state. Selective receive keeps stash order and the first deadline.
- Give the actor a direct, Windows-only active-wait slot. Before publishing
  a dirty request, future waiter, network operation or close waiter, check
  `act+192` under the mailbox lock. If marked, abort without parking, except
  for cleanup operations admitted under the bounded rule below. Otherwise
  install a retained operation with a unique identity. [Force exit](../../../src/acr/xa_acr_links.aln)
  sets the persistent mark and pins that operation under the same lock, then
  drops the mailbox lock **before** taking any subsystem lock. No scan of
  actors or sockets. Keep the operation and its lock owner alive through the
  last canceller, independently of any stack attachment.
- Under the subsystem lock cancellation either prevents enqueue or removes
  the registered wait. Registration checks cancelled state there, including
  on every retry. Serialize submission failure, cancellation and completion:
  exactly one wins. Pin the actor, unlink before release-publishing done and
  wake outside locks. `act+216` is only a hint. Acquire the operation's own
  done word and clear the matching slot under the mailbox lock before unwind
  or stack reuse. Until then suppress escape, not scheduling. No callback or
  retained operation may follow a detached stack pointer.

### Publication, Futures and Death

- Before publication, reserve all resources and install link halves. On
  failure undo links, table entries, argument ownership, counts, reservations
  and references synchronously. Keep the [parallel spawn](../../../src/acr/xa_acr_par.aln)
  rollback, weak unregistration and local thunk fallback for capacity failure.
- Publication commits the PID or worker. A failed first-entry check uses a
  minimal no-allocation callback path: set `TC+122928 = 4`, switch back and
  let the scheduler run `rt_acr_reap_actor(w, act, 1)` with unentered-state
  cleanup, including `act+112` (distinguish inline tags from allocations).
  Never enter user code or pretend spawn failed synchronously.
- Before publishing a future worker retain its cell and reserve a decodable
  failure result independent of its stack. Normal completion, error, kill
  and failed entry share one terminal routine. Under the cell lock only the
  pending state can publish encoded result and state 1 or 2 and detach all
  waiters. Clear worker ownership once, wake each waiter and release the
  worker reference once. Free unused encodings. Hold a cell pin for each
  active wait, including during cancellation. A killed `force` can unlink
  its own doubly linked waiter under the same lock or await the detaching
  winner's done store. Never abandon a stack node or wait for a dead producer.
- On final handback mark dead under the mailbox lock, detach pending mail,
  timers and registrations, unlink from lookup and settle live accounting
  once. Propagate EXIT and DOWN and release reciprocal link and monitor pins
  while retaining the scheduler reference. **Do not wait for descriptor
  references to reach zero before notification.** Call `DeleteFiber` once
  and free TC/heap only after stack and TC borrows drain. Release the scheduler
  pin last among these duties. Recycle the descriptor only at `+208 == 0`.

### Native Threads and Standalone Exit

The [stock Windows PAL](../../../src/xa_air_rt_pal_win.aln) uses hashed SRW
wait buckets and runs each spawned actor on a native thread. The stock reaper
joins and closes the thread handle returned by `rt_pal_thread_handle`. Select
the ACR overlay for the green-actor scheduler. Never mix wait families on one
address.

- Use `CreateThread` bridges for schedulers, dirty workers and reactor. Keep a
  startup record with role, argument, separate initialized TC, ready/failed
  word, stop flag and joinable handle. Parent and child retain it through the
  handshake even if the child runs first. Install `r15`, roots and stack limit
  before Alien calls. Only schedulers convert to fibers. No CRT TLS. Publish
  only complete arrays. On partial startup signal stop, join started threads
  from another thread with `WaitForSingleObject`, `CloseHandle` once and roll
  back in reverse order. Never free state after an uncertain join.
- Use native processor counts and existing clamps. Read bounded names without
  trailing `=` via `GetEnvironmentVariableA`, not Linux `rt_cli_envp`. Preserve
  defaults, seed, budget and invalid-value handling. Omit FSGSBASE, `/proc`
  and affinity probes. Make `rt_acr_vdso_init` inert, omit `rt_acr_auxv_ehdr`
  and validate 4096-byte pages for `rt_acr_probe_pagesz`.
- On standalone main completion save the wrapper's exit code and atomically
  close admission against spawn commits, lazy startup and new I/O. Signal a
  coordinator started before the first worker. It pins remaining green actors
  in one table pass, force-exits them, wakes timers, cancels waits and closes
  sockets. Keep schedulers running through terminal handbacks, including CPU
  loops, listeners, supervisors and ETS shards. Flush live-count credits.
- Once actors are gone, drain native requests, callbacks and tokens, stop
  reactor and dirty pool, then schedulers. Join before releasing shared state.
  Start the coordinator before the first scheduler, dirty or reactor thread.
  Exit directly only if neither runtime nor diagnostic writer started.
  Otherwise main waits for completion
  for **at most five seconds total** without joining or draining on main.
  Use `ExitProcess` with the saved status only after quiescence. On timeout
  call `TerminateProcess(GetCurrentProcess(), saved_status)` to avoid running
  DLL detach against locks held by stopped threads. On unexpected API failure
  fail fast rather than returning to a host or freeing reachable state. No
  `TerminateThread`. Wave 3 observes actual child exit, deadline and status
  from another process with a deliberately stalled worker.
  Startup failure before a user result remains a startup error.

### Address Waits and Time

[System-call lowering](../../../src/air/rt/xa_air_rt.aln) maps futex to
`rt_pal_sys_futex`. Stock Windows masks flags and handles commands 0 and 1.
The idle worker also uses 137 (`WAIT_BITSET_PRIVATE`, all bits, absolute
monotonic deadline). Reject other masks and unknown flags. Commands 0/128 take
relative intervals, 1/129 wake. Validate timespecs and convert relative waits
to one absolute deadline, never restart the interval on retry.

- Compare aligned, stable process-local words with `WaitOnAddress`: eight
  bytes for full ACR sequence snapshots, four for genuine DWORD sites. Audit
  width at callers. Keep storage alive through the last wake. Release-publish
  state and increment sequence before `WakeByAddressSingle` or
  `WakeByAddressAll`. Wake none for zero, one for one, all for broadcast;
  allow extra predicate rechecks for larger counts. Remove count dependencies
  or reject them. The APIs report no waiter count.
- For `worker+32` advertise sleep (`+176` and bitmap), fence and recheck
  deque, overflow FIFO, remote work, stealing, earliest timer, sequence and
  stop before sleep. Clear advertisement and recheck after return. Apply the
  same loop to startup (`+64`), dirty queues and main mail and I/O waits
  (`act+152/+216`). A wake before wait must change the compared word or leave
  a consumable predicate, never just signal.
- Initialize and publish validated QPC frequency once before any clock use,
  including main before lazy worker startup. No guessed frequency. Share
  `rt_pal_clock_ns` and `rt_acr_now_ns` using checked quotient and remainder.
  `rt_acr_wall_sec` instead converts `GetSystemTimePreciseAsFileTime` from
  100 ns units since 1601 to Unix seconds, checking epoch and range.
- Saturate deadline arithmetic. Round positive remaining nanoseconds up to
  milliseconds, cap at `0xfffffffe` and reserve `INFINITE` for no deadline.
  A pre-call mismatch skips waiting. Every successful return requires an
  acquire predicate reload, not a guess about why it woke. Capture last error
  immediately on failure. Recheck QPC on `ERROR_TIMEOUT`; fail a broken wait
  backend rather than spinning. Sub-millisecond naps are not timing promises.

### Forced Cleanup

Preserve ordinary error and return cleanup. A forced exit enters a distinct
terminal drain. Pop each registered defer before invoking it, in LIFO order.
Freeze only the outer pending list at delivery. Each outer defer gets 4,096
inline reduction decrements, not slow polls. Helpers may register and drain
nested defers normally in their own scopes, sharing that allowance. On
exhaustion stop the current outer defer and its remaining nested user code,
without entering a user handler or granting another allowance to nested work.
Mandatory runtime releases still drain. Continue with the next frozen outer
defer. Do not guarantee a side effect that user code never reached.
Use time only to bound parks: one deadline 100 ms from entry into forced
mode, clamped to shutdown, including scheduler delays. Expiry prevents
further parks, not the next defer's CPU allowance. No new actor, future,
receive or ordinary network wait is admitted. A kill during normal cleanup
converts its current and remaining work to this mode without replay.

Permit unlink through a bounded slow-lane cleanup slot, never a fast worker,
with an explicit cleanup token under the publication lock, until admission
closes or the deadline passes. A second kill never renews the token. Timeout
or closed admission detaches or refuses the user job. Do not promise external
side effects after timeout. A file or socket close commits by transferring
its release obligation to the subsystem, even after admission closes. While
admission is open a cleanup token permits a bounded close wait. Only actual
native completion returns success to the defer, before EXIT and DOWN. On
failure return the ordinary failure result. On expiry or closed admission,
detach and return nil for sockets or negative errno for `fd-close`. Refused
or expired unlink returns nil. Continue the **same** defer within its poll
allowance: subsequent closes still commit, even with no time to wait. The
subsystem must drain every committed obligation independently of
user code. In this case DOWN need not imply the port is free; document this
exception, the forced-exit budget and the standalone shutdown bound.

In waves 3 to 5 kill an actor looping in a defer, attempting another wait,
unlinking a file, closing a file and closing a listener. Require abnormal DOWN,
sibling progress, no stranded handle, unlink on an unstalled admitted job and
rebind after close acknowledgment with no accepted connection still live.
Test a nested helper defer on normal and exhausted paths. In one defer
stall the first of two closes, require non-success and verify both releases.
Test a one-worker kill storm with an inner loop and outer close, close then
unlink in one defer, and one-for-all restart on DOWN after a delayed but
in-budget listener close. Stall an admitted unlink and a contended close
separately after dispatch. Arm an independent deadline wake before parking;
without a second kill, require DOWN within 100 ms plus 150 ms scheduling
slack on an otherwise idle worker. Verify late completion touches no detached
state, releases the handle once and did not announce premature success.

## Blocking Files and the Dirty Pool

Use a positive allowlist for calls, tails and closures. Audit the final call
graph through [shared I/O](../../../src/air/rt/xa_air_rt_w1_sys_io.aln),
[descriptor routines](../../../src/air/rt/xa_air_rt_w1_fd.aln) and PAL imports.
No synchronous file or console call may run on a scheduler, including via
printing, error reporting or an unrewritten builtin. Format on the actor,
copy bytes before parking and keep emergency fatal paths independent of I/O.

- Offload [dirty operations](../../../src/acr/xa_acr_dirty_io_pool.aln) 1-4
  (read, write, append, bytes-write), 5-8 (stat, mkdir, rename, unlink),
  10 (`sys-lstat`, open the final reparse point rather than following it),
  11 (`sys-readlink`), 12-14 (cwd, readdir, stdin `read-line`), 15-19
  (processes) and 24 (`fd-fdatasync` and `fd-fsync` via `FlushFileBuffers`). `sys-readdir-result` and `sys-rename-noreplace` share
  operations 13 and 7 and report `-errno`. Stat, rename, unlink, flush, listings
  and the resolution of `.` and `..` use the stock Win32 routines. The last looks
  at the disk, so it runs on the worker too. A flush of descriptors 0-2 also goes
  to the stock routine, since they are not in the descriptor table.
  Reject 20 (shared
  rings), 21-22 (Unix streams), 23 (flock), 25 (directory sync) and unknown
  jobs. There is no operation 9 in this dispatch.
- Also offload `print`, `print-err`, `write-stdout`, regular `fd-open`,
  `fd-close`, `sys-fd-read-bytes` and `sys-fd-write-bytes`. Retain the
  [Win64 flag and error checks](../../api-reference.md) and allow standard
  output/error writes through pinned standard handles. Reject raw stdin reads,
  arbitrary inherited descriptors and all other file, console, `fd-*` and
  `sys-fd-*` builtins including raw pointer forms. Reject
  dynamic wrong-kind handles, device paths and unsupported modes before use.
- Serialize `read-line` requests via a separate stdin slot on the slow lane.
  Each worker duplicates `GetStdHandle(-10)` and uses `ReadFile` without
  reading ahead. Accept the bytes that arrive with `ERROR_MORE_DATA`. Retry a
  zero-byte read only on a pipe, after a 1 ms sleep and a cancellation check;
  elsewhere it is end of file. A missing or unreadable handle also reads as
  end of file. Readers waiting for the slot do not count toward the lane
  limit, but a running read holds one place for the reader it may promote.
  Strip LF or CRLF; return the final unterminated line without a trailing CR,
  as on Linux, then `nil`. Limit a line to 16 MiB and fail future reads if a
  partial line cannot be completed. A queued request can retract without
  consuming input. An in-flight request can finish and discard one line after
  the actor detaches.
  Its duplicate and buffer remain worker-owned, and the next reader waits
  for the line boundary. Kill does not interrupt `ReadFile`; the pending
  native read still counts toward the bounded dirty-worker shutdown join.
- Validate UTF-8, lengths and embedded NULs. Use wide APIs including
  `CreateFileW`, not the active code page. Translate metadata to Alien fields,
  distinguish absent paths from errors and preserve EOF, partial writes,
  zero-progress errors, sharing failures and native append access. Check
  opened handle kind. No regular-file operations on sockets, pipes or devices.
- Use a typed generation table separate from sockets. Validate and pin the
  handle under the same lock as close invalidation. Serialize shared offsets
  on dirty threads. Close rejects new borrows, defers native close until the
  last borrower and parks for completion without occupying a worker waiting
  for those borrows. Reserve close work before invalidation so a full queue
  cannot strand it. Retire exhausted generations. Dispose of unclaimed open
  results on cancellation.

Keep lazy bounded FIFO lanes, default two workers each, configurable from
one to 16, total ceilings 32 fast and 64 slow. Replace the Unix operation
split: reserve fast workers **only** for stat, lstat and cwd. All data,
console, directory enumeration, mutations, open, close and sync go slow.
Count every native call as potentially blocking, including detached jobs.
Grow within limits. Bound queues and reject excess with an I/O error; if no
worker starts fail submission. Growth failure cannot divert slow jobs to the
reserve. A blocked metadata call can stall its own lane. There is no promise
of progress through a stalled filesystem.

The [128-byte job](../../../src/acr/xa_acr_dirty_io.aln) stays on the parked
stack at `TC+122984` by reference. Replace the child-PID cancellation path.
Queue a separate refcounted request owning copied paths, input, output and
handle pins. No moving heap or stack buffers, including scratch. Retain
submitter, queue/worker and temporary canceller references separately.

Apply the active-wait protocol. Under the request lock completion or cancel
alone detaches the job, transfers result ownership at `+56` and error at
`+88`, release-stores done at `+120` last and never touches the job again.
Retract failed submissions. Skip cancelled queued jobs except committed
closes, which must still run. In flight, detach only: no thread-handle
cancellation or assumption that a write is undone.
A late worker disposes of its own result, releases pins and returns capacity.
Pool teardown waits for actual returns subject to the standalone exit rule.

## Winsock Readiness and Deadlines

Use one lazy reactor, an indexed deadline heap and a ready queue. Use
`WSAEventSelect` and one thread-pool wait per socket. This avoids the stock
64-entry poll limit, idle descriptor scans and overlapped receives consuming
bytes after timeout.

### Registration and Delivery

1. Check `WSAStartup` for 2.2 once. Keep full-width `SOCKET` values in stable
   records, not unpinned stock fd slots. Preserve the low 20-bit slot and
   generation validation of `rt_acr_tcp_fd_get`, `take` and `put`. Keep file
   and socket handle spaces disjoint. Reject stale and wrong-kind handles.
   Retire rather than wrap a generation. Independently pin native attempts,
   wait registrations and queued tokens.
2. Set nonblocking mode with checked `ioctlsocket`. Replace an accepted
   socket's inherited event association before publication. Install a stable
   mask before the first relevant call, including before connect. Select
   `FD_ACCEPT`, `FD_READ`, `FD_WRITE`, `FD_CONNECT` and `FD_CLOSE` by role.
   Arm a one-shot `CreateThreadpoolWait` with `SetThreadpoolWait`.
3. The callback has no TC. It appends one preallocated generation-tagged token
   under the queue lock, setting a queued bit before signaling the reactor's
   auto-reset event. Reject stale generations before touching a new slot. No
   user code, allocation or waiting on the reactor. Signal failure is fatal.
   Drain bounded batches between deadline checks. Never sleep with queued
   work. Signal on an earlier minimum, close or stop too.
4. Only the reactor consumes and resets the event with `WSAEnumNetworkEvents`.
   Latch per-event errors, connect and close results. Under the reactor lock
   advance directional epochs, retain readiness and select waiters. Clear the
   queued bit before rearming unless closing. No separate reset or changing
   masks on retry. Fail affected waits on enumeration or registration errors.
5. Preserve [waiter fields](../../../src/acr/xa_acr_reactor.aln): 152 bytes,
   deadline at `+32`, actor at `+40`, result and done at `+48/+56`, close keys
   at `+64/+80`, heap index at `+88`. Keep extra Windows links and state in
   the retained operation. Under the reactor lock arbitrate readiness,
   timeout, cancellation and close. Unlink from FIFO and heap before done.
   Wake via `rt_acr_wake_from_io` outside the lock. Never queue a bare stack
   address. Heap insert/remove cost O(log n), minimum and FIFO unlink O(1).

### A Readiness Credit Survives Its Waiter

Serialize attempts per direction. Give an idle direction one initial credit.
Under the reactor lock the FIFO head claims a turn, snapshots the epoch and
pins the socket. Drop the lock for one nonblocking call. Check generation,
mark and original QPC deadline before each retry. Timeout zero means no
waiting, not one system call. A zero-timeout datagram send or receive, TCP
read or accept bypasses the queue: pin an open generation, issue one nonblocking
attempt even without credit or with a selected waiter, then release the pin.
Do not clear credit or revoke a turn; selected waiters must still retry.
Test concurrent UDP writers, readers and acceptors while a selected waiter
has not resumed. Serialized TCP writes instead return nil immediately on
turn contention. Once granted a turn, try even without a credit. Test both
TCP directions with queued but unprocessed events. A zero-timeout TCP write
retains its turn across positive short
sends, checking cancellation and polling between attempts. Return success only
on complete delivery, nil on would-block or zero progress, preserving bytes
already sent. Never enqueue or park on that path. A successful in-flight
operation cannot be undone by a later cancellation.

An event grants a sticky credit to the **direction**, not to a waiter. A
selection completes one park, not the operation. Keep the active slot. When
unlinking the waiter, transfer its finite deadline to the retained turn in
the same heap. Expiry can revoke the turn before the actor resumes. Validate
the turn under lock before committing to a call. Only `WSAEWOULDBLOCK` with
unchanged epoch can clear credit and commit the wait. If the epoch changed,
retry. Recheck open state, deadline and cancellation under the same lock.

On success, partial progress (except the retained turn above), timeout, kill, failed retry or abandonment,
release the turn and pass remaining credit to the next live waiter even if
the selected actor never ran. Retain it if the queue is empty. A terminal
directional result wakes all affected waiters. Keep selected turns cancellable
by identity until consumed; never grant a second turn during an actual call.
Use a fresh done word per park attempt. Recheck under lock before parking.
`FD_WRITE` need not recur until a send blocks. Readers and acceptors also
need an actual call to re-enable notification.

Logical close invalidates the generation first, revokes credits and completes
pending waits. The reactor disarms the wait, drains callbacks outside locks
with `WaitForThreadpoolWaitCallbacks`, closes the wait and discards stale
tokens. Await native borrows by notification, never block the reactor waiting
for an actor. Disable positive linger. Only after `closesocket` and event
release acknowledge success and allow slot reuse. Park the closer even for
uncontended teardown if necessary. Cancellation detaches the closer, not
the close. On native failure report failure and quarantine unresolved state.
Reverse partial registration likewise. Balance `WSACleanup` after final drain.

Treat every listen, bind, connect and accept result as provisional through
handoff. Root and preallocate result containers where possible. The request
owns the native socket, table slot, event and callback until the rooted result
is committed to its caller under the cancellation lock. Before that point any
boxing failure, forced exit or abandonment transfers ownership exactly once
to reactor teardown, without parking a dying actor. After it, cleanup follows
normal handle ownership. In wave 5 inject failure after registration, after
publication and before return for each operation; verify handle counts, slot
and callback drainage and immediate UDP rebind. Also force short/short,
short/would-block and zero-progress sends and compare exact peer bytes.

The explicit `acr-dns-query-server` helper owns its private UDP socket after
bind. Transfer directly from provisional ownership to a runtime release
obligation before the next poll or allocation. Claim close exactly once on
normal return, error or cancellation, including exhausted cleanup, handing
unclaimed releases to the reactor. This is not automatic ownership of ordinary
user handles. In wave 5 cancel repeatedly after bind and during receive and
verify no growth in sockets, callbacks or table slots.

### Address and Packet Semantics

- Translate `AF_INET6` (23, not 10), lengths and byte order explicitly. Set
  `SO_EXCLUSIVEADDRUSE` before TCP and UDP bind, never `SO_REUSEADDR`. Treat
  address-in-use and access-denied conflicts as bind failures. Windows may
  refuse listener restart while an accepted connection remains active. In
  wave 5 test rebind before and after that connection closes; never silently
  weaken exclusivity. Windows has no safe `SO_REUSEPORT`: the reuseport
  listeners bind exclusively too, so a group gets one listener and every
  further one fails with nil. A zero-byte stream read reports whether any
  handle is open, which accept loops use on idle listeners.
  Clear `IPV6_V6ONLY` for IPv6 TCP listeners, outgoing
  connects and UDP binds. Test a mapped IPv4 destination. Wildcard `::`
  accepts IPv4-mapped peers; retain the documented mapped address formatting.
  Fail setup if required options fail.
- [Connect](../../../src/acr/xa_acr_reactor_net.aln) accepts `-115`, `-114`
  and `-4`, not `-11`. Treat Windows `WSAEWOULDBLOCK` (10035, `-11`) as
  pending for nonblocking connect. Require immediate success or successful
  `FD_CONNECT` and checked `SO_ERROR` on the same generation. Never erase
  the event error by reading socket error. Refusal, timeout or close publishes
  no stream. Read buffered data before FIN (empty string); local close and
  timeout return nil. Write all bytes with one deadline across partial sends.
- Disable `SIO_UDP_CONNRESET` at bind or fail setup. Retry `WSAENETRESET`
  (10052) within the original deadline, polling and checking cancellation;
  never extend a timeout. Inject that error before a valid packet in wave 5.
  A departed peer must not end a later receive. Receive a whole ordinary UDP packet into a reusable
  65536-byte request-owned native buffer, even for a zero bound. Return the first
  `min(bound, length)` bytes plus sender address and port, discarding the rest.
  Empty packets are successful. Do not use a short Winsock buffer and confuse
  `WSAEMSGSIZE` with timeout. Exclude jumbo datagrams and report unexpected
  oversized packets as errors. Drop native borrows before GC-capable boxing.

## Implementation Waves and Evidence

Follow the [design review process](../../design-review.md) before code. Use
Stage-0-compatible `.aln` builders, target-selected AIR and checked x64 IR.
No foreign runtime shim. Update `COMPILER_MODULES`, `xat-compiler-modules`,
`xac-compiler-modules`, `xrt-compiler-modules`, `tests/air/run_air_m5b_selftest.aln`,
`tests/alien_s/run_alien_s_num_selftest.aln` and module counts together.

The [existing proofs](../../../bench/verify/acr/README.md), including direct
handoff, slab detachment and dirty offload, are regression checks, **not**
proofs of Windows behavior. No new Lean model is planned. The guarantees here
depend on emitted instructions, OS callbacks and live ownership transitions.
Use deterministic barriers and fault injection in the production paths below,
not a second scheduler. Require negative controls to fail. Any later proof must
[bind to production](../../agents/proof-authoring.md) and catch semantic mutations.

1. **Compiler and ABI.** Add a test-only `.aln` harness linked to the internal
   Windows builder, absent from release dispatch and unreachable via flags or
   environment. Use it through wave 4. Keep public and direct rejects tested.
   Wire `tests/multi_target/platforms/win64_acr_coff_test.aln` into `make test-mt` and
   the Linux `core-and-mt` job in [multi-target CI](../../../.github/workflows/multi-target.yml).
   Check live versus dead hooks, `t08_reject_*`, relocations, callbacks, GC
   roots and call target, probes, imports and forbidden bytes. Corrupt unwind
   offsets and remove an escape check: verification must reject both. Validate
   SDK signatures, layouts, constants and import libraries against real headers
   and link both ways before relying on them.
2. **Fibers and waits.** Start a native `tests/acr/win64/win64_acr_live.aln` runner
   and proposed `windows-acr` CI job using staged COFF and the Windows SDK.
   Cross-build the runner as a stock Windows host with native process and
   timeout handling, not POSIX `sys-exec`. Wire each case as introduced.
   `win64_fiber_abi.aln` forces migration with GPR/XMM sentinels, MXCSR,
   x87, TIB bounds, stack walks, GC,
   nested catches, multi-value return, trapping cleanup and ordinary returns
   afterward. Require a native run with hardware shadow stacks verified active
   in strict mode, not just a linker flag. Inject first-entry failure.
   `win64_wait_races.aln` forces wake before handback, during park and after
   enqueue, spurious returns, low-word rollover, earlier timers, clock failure,
   startup rollback and stop. A lost wake or duplicate runnable must fail.
   A test-only builder (`tests/acr/win64/win64_acr_build.aln --inject <name>`)
   rewrites call targets in the verified units to add these faults, a software
   shadow stack per TC and switch sentinels. `win64_fault_paths.aln` checks
   first-entry, fiber, thread and clock failure, stack guards after errors and
   the heap ledger. The software shadow stack covers compiled routines, not
   runtime assembly, so it does not replace the strict hardware run.
3. **Actors and ETS.** Run `t01_basic_ping_pong.aln`, `t02_cpu_hog_fairness.aln`,
   `t03_forced_budget1_stress.aln`, `t04_recv_match_timers.aln`,
   `t05_monitor_crash_isolation.aln`, `t06_first_class_bclos.aln`,
   `t07_multicore_mn_scale.aln`, `t09_work_stealing.aln`,
   `t12_links_supervisor.aln` and `t15_acr_par_future.aln`. With one worker
   and a CPU hog, a 20 ms empty receive must not expire early and must return
   within 250 ms on a dedicated host. Ignore elapsed fields for equality;
   a printed PASS or zero speedup threshold alone is insufficient. Record
   worker IDs and successful steals. With two and eight workers check distinct
   execution and stolen checksums. Repeat with budget one and 64 KiB nursery.
   - Check FIFO/stash order, trapped and cascading exits, one DOWN per monitor
     and local spawn-link, kill storm and watcher churn in `t76_acr_wave2_lifecycle.aln`.
     Check rollback and thunk fallback before publication. After publication,
     fail first entry with multiple `force` waiters and exercise `par-let`,
     `pmap` and `pfold`. Require terminal errors, not hangs.
   - Run OTP/ETS cases of `t33_acr_otp_ets_wss.aln` and `t74_acr_ets_packed.aln`:
     concurrent updates, TTL refresh and expiry, stale replies and dead shards
     under GC and migration. Exercise hardware and portable hash paths.
   - Include `t15_small_stack_deep_equal.aln` with heap on both sides of the
     stack, `t16_guard_headroom.aln`, `t27_large_frame_stack_guard.aln` and
     portable `t44_acr_linear_send.aln` cases. Count each reserve and release
     across growth, unspill, replaced remembered sets, allocation failure,
     forced exit and admission exhaustion. Fail on interior or duplicate frees.
4. **Blocking files.** `win64_dirty_cancel.aln` ports applicable assertions
   from `t11_dirty_io_nonblocking.aln`, `t13_lifecycle.aln`,
   and `t54_acr_dio_hol_isolation.aln`. Adapt the kill-and-DOWN check to a
   blocked file here; run the actual TCP `t14_kill_during_io.aln` in wave 5. Block data
   calls and redirected output with one scheduler: ping and local stat must
   progress. Saturate metadata separately, force growth failure, check bounded
   rejection, scheduler progress and recovery. Cover Unicode, bytes, errors,
   closures, close/reuse, late completion and handle counts. Poison detached
   jobs and detect premature request release. Share a race fixture with the
   future and socket suites in their respective waves: kill before publication,
   between publication and enqueue and before handback. Removing the mark
   check must expose the missed cancellation.
5. **Network and release.** `win64_winsock_reactor.aln` ports loopback cases
   from `t13_tcp_epoll_reactor.aln`, `t17_acr_net_udp_dns_v6.aln` and
   `t61_acr_darwin_kqueue.aln`, plus immediate UDP rebind after timed receive
   and close from `t_r16_iouring_shutwr_udp_rebind.aln`. Cover more than 64
   sockets, refusal, FIN, backpressure, bind conflicts, IPv4 into `::`, DNS
   path denial, both families' empty and truncated packets, zero bound, next
   packet and closed-port ICMP followed by valid data. Kill or expire the
   selected writer, reader and acceptor with a sibling queued and no new edge.
   Inject stale tokens after reuse and delayed borrows at close. Detect any
   stale delivery, timer starvation, leaked registration or hang.
   - `win64_port_sharing.aln` publishes a loopback and a wildcard listener, and
     the runner tries to take both ports with `SO_REUSEADDR`. A control first
     checks that this can take over a listener that set `SO_REUSEADDR` too.
     Enhanced socket security doesn't share the exact address of a plain
     listener, so a plain victim would fail on real Windows as well and prove
     nothing. Wine 11.22 refuses even the reuse pair, so on Wine alone the
     case may report a skip for the takeover. The hosted workflow passes `--require-takeover`, which
     turns that skip into a failure.
   - Wine 11.22 has two defects that can hang the 140-client case, or another
     program that uses `WSAEventSelect` for `accept` or thread-pool waits with
     sockets. They failed about 1 in 12 runs of that case.
     - A listener goes deaf, because a failed nonblocking `accept` does not
       re-enable `FD_ACCEPT`. Wine's `accept_socket` (`server/sock.c`) returns
       without clearing the bit in `reported_events`, which `recv_socket` does
       clear. The connection stays in the backlog, so its client times out in a
       read.
     - A call loses its result while older sockets are torn down: `TpSetWait`
       closes a duplicated handle that its wait thread may still use, a socket
       call reuses the value for its own wait, and the wait thread consumes it.
       That call or the next one then fails with error 6 or 10038, or an `accept`
       reports would-block although Wine's server has taken the connection.

     Plain C programs show both. With both fixed in Wine the same binaries passed
     1,200 of 1,200 runs, and 1,100 without the fixes. Neither is worked around here:
     Winsock documents the opposite for `accept`. Treat a lost connect or accept
     there as inconclusive, not as a pass. Tests of something else can follow a
     short timed accept with a zero-timeout one, which calls `accept` itself.
     `win64_multi_socket_parity_test.aln` does, and checks the reads of one actor
     that holds many sockets.
   - Wine 11.22 also reports a short nonblocking `send` as complete and queues the
     rest inside the process, so a process that closes the socket and exits can
     lose up to one write. The half-close case ends with a one-byte write, which
     cannot be short and is accepted only once that queue is empty.
   - Test candidate public gates together: aliases, runtime spellings, actual
     argv, notes, constant programs, direct success and rejects. Rebuild the
     Windows hosts and extend the relocated package check in `release.yml`.
     Exercise `alien.exe` and `alien-compiler.exe`, installed library imports,
     paths with spaces, output aliases, unsupported `--call`, nonzero child
     status and no partial publication.
     Repeat main exit with CPU loops, parked servers, ETS and stuck dirty I/O.
   - Check per-case timeout, exact output and exit code, default and `-O2`,
     both linker recipes, idle CPU and handle baselines. Record SDK, linker,
     OS, CPU, mitigation status, workers and seeds. Surface every `[SKIP]`.
     Require Linux and native jobs in CI. If hosted runners lack strict CET,
     require a separate recorded native hardware run before enablement and
     every release. Missing evidence, Wine or a cross-link cannot pass that
     gate. Only then ship all routes and update help and support docs.

## Isolation, Cost and Rollback

No runtime OS tests, larger shared records, extra polls, imports or probes in
other outputs. Do not construct the manifest or rescan unrelated user IR.
Compare deterministic stock Windows, Linux x64 and Arm64, Android, Apple and
Wasm bytes and applicable imports against a matched base. Investigate every
difference. Keep `win64_coff_test.aln` checks for stock SRW waits and unavailable
thread spawn, `ws5b_cli_test.aln`, `elf_stream_and_acr_android_r16_test.aln`
and `p7_alien_link_dbg_parity_test.aln`.

Run `make test-mt`, `make test-acr`, `make test-acr-a64`, `make verify-acr`,
Phase 0, template checks, Stage-2 == Stage-3 and the [compiler gates](../../agents/compiler.md).
Apply the [tradeoff framework](../../tradeoff-framework.md) to compiler time
and size. Measure stack commit separately from working set, spawn capacity,
switch and escape costs, throughput, tail latency, dirty cancellation and
callback load under churn. No performance equivalence is assumed. If safety,
semantics or isolation fails, keep or restore cross, native and direct ACR
rejections. Never redirect `--acr` to stock Windows or change a working backend.
