// examples/alienpic/playground/web/playground_os_host.mjs
// Thin Wasm microkernel broker backed by Pure-Alien pg_os_core.aln (manifest, snapshot, revocation planning) and
// pg_os_script.aln step machines (gates, CAS VFS, one-shot approvals, crash/respawn, IPC, reboot, proofs, shell).
// Drives stateful alien_os.wasm strictly via Section 10.2 ABI: os_k_boot / os_k_exec / os_k_read.

import { assertDisjointRegions, assertWasmRegion, compileWasmModule, readWasmCString } from "./playground_wasm_rt.mjs";
import { pgCoreCall, pgRunScript, pgRunScriptSync } from "./playground_core_bridge.mjs";

const TE = new TextEncoder(), TD = new TextDecoder("utf-8", { fatal: true, ignoreBOM: true });
const errText = (e) => { try { return String(e?.message || e); } catch { return "non-stringifiable error"; } };
const CTR_MAX = 4503599627370495, OS_MAX_RESIZE_BYTES = 4 * 1024 * 1024;
export const OS_R = 1, OS_W = 2, OS_X = 4, OS_S = 8, OS_V = 16, OS_G = 32, OS_K = 64, OS_I = 128;

const makeWasmImports = () => ({
  env: { alien_js_log: () => {}, alien_js_time_ns: () => BigInt(Math.floor((typeof performance !== "undefined" ? performance.now() : Date.now()) * 1e6)) },
});

/** Build Section 10.4 AlienOS Boot Manifest via Pure-Alien pg_os_core.aln. */
export function buildPlaygroundOsManifest({ framedReadOnly = false, initialFiles = {} } = {}) {
  const r = pgCoreCall("os_manifest", { framedReadOnly: Boolean(framedReadOnly), initialFiles: initialFiles || {} }, 262144);
  if (!r?.ok || !r.manifest) throw new Error(r?.error || "ERR_OS_MANIFEST: failed to build AlienOS manifest");
  return r.manifest;
}

function instantiateOsExports(osWasmMod) {
  const e = new WebAssembly.Instance(osWasmMod, makeWasmImports()).exports;
  if (typeof e.os_step_json === "function" || typeof e.os_boot_json === "function") throw new Error("ERR_ABI: live AlienOS kernel must not export legacy caller-forged os_step_json / os_boot_json");
  if (typeof e.os_k_boot !== "function" || typeof e.os_k_exec !== "function" || typeof e.os_k_read !== "function") throw new Error("ERR_ABI: AlienOS Wasm binary missing required os_k_boot / os_k_exec / os_k_read exports");
  if (!e.memory || typeof e.alien_wasm_alloc !== "function" || typeof e.alien_wasm_free !== "function") throw new Error("ERR_ABI: AlienOS Wasm binary missing required memory / allocator exports");
  return e;
}

function allocOsBytes(cur, bytes, label) {
  const n = Math.max(1, bytes.length), ptr = cur.alien_wasm_alloc(n);
  assertWasmRegion(cur.memory, ptr, n, label);
  if (bytes.length > 0) new Uint8Array(cur.memory.buffer, ptr, bytes.length).set(bytes);
  return { ptr, len: bytes.length, allocLen: n };
}

function callOsOut(cur, label, inBuf, invoke) {
  const { memory, alien_wasm_alloc: alloc, alien_wasm_free: free } = cur;
  let cap = 16384, outPtr = alloc(cap);
  assertWasmRegion(memory, outPtr, cap, `${label}.out`);
  if (inBuf?.ptr) assertDisjointRegions(inBuf.ptr, inBuf.allocLen, outPtr, cap, label);
  let rc = Number(invoke(cur, outPtr, cap));
  if (rc <= -17) {
    const nextCap = -rc - 1;
    if (!Number.isSafeInteger(nextCap) || nextCap <= cap || nextCap > OS_MAX_RESIZE_BYTES) throw new Error(`ERR_${label.toUpperCase()}: invalid resize cap=${nextCap}`);
    free(outPtr, cap); cap = nextCap; outPtr = alloc(cap);
    assertWasmRegion(memory, outPtr, cap, `${label}.resize`);
    if (inBuf?.ptr) assertDisjointRegions(inBuf.ptr, inBuf.allocLen, outPtr, cap, `${label}.resize`);
    rc = Number(invoke(cur, outPtr, cap));
  }
  if (!Number.isSafeInteger(rc) || rc <= 0 || rc > cap) {
    const d = typeof cur.alien_last_error === "function" ? readWasmCString(memory, cur.alien_last_error()) : "";
    throw new Error(`ERR_${label.toUpperCase()}: failed rc=${rc}${d ? ` (${d})` : ""}`);
  }
  assertWasmRegion(memory, outPtr, rc, `${label}.ret`);
  const parsed = JSON.parse(TD.decode(new Uint8Array(memory.buffer, outPtr, rc)));
  free(outPtr, cap); if (inBuf?.ptr) free(inBuf.ptr, inBuf.allocLen);
  return parsed;
}

function createOsKernelRuntime(st) {
  const callOsBoot = (bId, flags, manStr) => {
    const b = TE.encode(manStr), inBuf = b.length > 0 ? allocOsBytes(st.exp, b, "os.boot.in") : { ptr: 0, len: 0, allocLen: 0 };
    return callOsOut(st.exp, "boot", inBuf, (cur, op, cap) => cur.os_k_boot(BigInt(bId), BigInt(flags), inBuf.ptr, BigInt(inBuf.len), op, BigInt(cap)));
  };
  const callOsRead = (reqId) => callOsOut(st.exp, "read", null, (cur, op, cap) => cur.os_k_read(BigInt(reqId), op, BigInt(cap)));
  const haltKernel = (reason) => {
    st.exp = null; st.kernelFaulted = true; st.principals = {}; st.slotIndex = new Map(); st.defaultSlotIds.clear(); st.cachedSnapshot = null;
    try { st.onBootChange?.({ bootId: st.bootId, reason, faulted: true }); } catch {}
  };
  const findSlot = (dom, obj, reqRights = 0) => {
    for (const c of st.slotIndex.get(`${dom}:${obj}`) || []) {
      if (c.valid && Number(c.flags || 0) === 0 && ((Number(c.rights || 0) & reqRights) === reqRights)) return c.id;
    }
    return "";
  };
  /** Fresh kernel instance + re-boot for trap recovery (framed_ro re-latch deferred while op revocations replay). */
  function rewasm(reason) {
    try {
      st.exp = null; st.exp = instantiateOsExports(st.osWasmMod); st.trapRecoveryCount++; st.bootId++;
      const defer = st.roLatched && (st.opRevokedObjs.size > 0 || st.opRevokedSlots.size > 0);
      const booted = callOsBoot(st.bootId, (st.roLatched && !defer) ? 1 : 0, st.manifestText);
      const err = `ERR_TRAP_RECOVERY: AlienOS kernel failed re-boot: ${booted.error || reason}`;
      if (!booted.ok) return { ok: false, error: err };
      Object.assign(st, { bootId: Number(booted.boot_id || st.bootId), principals: booted.principals || {},
        slotIndex: new Map(), cachedSnapshot: null });
      st.defaultSlotIds.clear(); st.ipcHistory.length = 0;
      return { ok: true, defer };
    } catch (e) { return { ok: false, error: String(e?.message || e) }; }
  }
  function execRaw(principalObj, op, args = []) {
    if (st.kernelFaulted || !st.exp) return { ok: false, recovered: false, faulted: true, error: "ERR_KERNEL_FAULTED: AlienOS kernel halted after failed trap recovery", effects: [] };
    if (st.nextReqId > CTR_MAX) return { ok: false, error: "ERR_LIMIT: req_id counter exhausted", effects: [] };
    const reqId = st.nextReqId++, cur = st.exp;
    try {
      const inBuf = allocOsBytes(cur, TE.encode(JSON.stringify({ req_id: reqId, principal: principalObj, op, args })), "os.exec.in");
      const rc = Number(cur.os_k_exec(inBuf.ptr, BigInt(inBuf.len)));
      if (inBuf.ptr) cur.alien_wasm_free(inBuf.ptr, inBuf.allocLen);
      return rc < 0 ? { ok: false, preCommit: true, rc, error: `ERR_PRECOMMIT(${rc})`, effects: [] } : callOsRead(reqId);
    } catch (err) { return st.recover(String(err?.message || err)); }
  }
  const execAs = (dom, op, args = []) => {
    if (st.kernelFaulted || !st.exp) return { ok: false, recovered: false, faulted: true, error: "ERR_KERNEL_FAULTED: AlienOS kernel halted after failed trap recovery", effects: [] };
    const p = st.principals[dom]; return p ? execRaw(p, op, args) : { ok: false, error: `ERR_PRINCIPAL: unknown domain ${dom}`, effects: [] };
  };
  /** Refresh the kernel snapshot via the Pure-Alien "snapshot" script (rows accumulate here, normalized in Alien). */
  function refreshSnapshot({ notify = true, strict = false } = {}) {
    const acc = { domains: [], objects: [], caps: [], frames: [], vfs: [], audit: [] };
    const r = st.runOsWith("snapshot", { strict, boot0: st.bootId }, {
      learnSys: (d, id, rights) => void st.slotIndex.set(`${d}:o_sysinfo`,
        [{ id, owner: d, obj: "o_sysinfo", rights, flags: 0, valid: true }]),
      drain: (table, dom, slot, cursor) => {
        const res = execAs(dom, "snapshot", [slot, table, cursor]);
        if (!res.ok) return { ok: false, error: res.error || "ERR_SNAPSHOT" };
        for (const row of (Array.isArray(res.output?.rows) ? res.output.rows : [])) acc[table].push(row);
        return { ok: true, next: typeof res.output?.next === "string" ? res.output.next : "" };
      },
      index: () => { // Pure-Alien owner:obj [key, rows] pairs; any failure keeps the working index (fail closed)
        let x;
        try { x = pgCoreCall("os_slot_index", { caps: acc.caps }, 262144); } catch (e) { x = { error: errText(e) }; }
        if (!x?.ok || !Array.isArray(x.idx)) return { ok: false, error: x?.error || "ERR_SLOT_INDEX" };
        st.slotIndex = new Map(x.idx); return { ok: true };
      },
      build: (tick, vfsRedacted) => {
        const s = pgCoreCall("os_snapshot", { bootId: st.bootId, tick, roLatched: st.roLatched, vfsRedacted,
          domRows: acc.domains, objRows: acc.objects, capRows: acc.caps, frRows: acc.frames, vfsRows: acc.vfs,
          audRows: acc.audit, ipcHist: st.ipcHistory, opRevokedObjs: [...st.opRevokedObjs] }, 262144);
        if (!s?.ok || !s.snapshot) return { ok: false, error: s?.error || "ERR_OS_SNAPSHOT: snapshot build failed" };
        st.cachedSnapshot = s.snapshot; if (notify) st.onStateChange?.(st.cachedSnapshot);
        return { ok: true };
      },
    });
    if (r.ok) return st.cachedSnapshot;
    if (strict && !r.cached) throw new Error(r.throw ?? r.error); // fail closed (incomplete snapshot / script failure)
    return st.cachedSnapshot || { boot_id: st.bootId, tick: 0, framed_ro: st.roLatched, domains: {}, objects: {},
      caps: {}, frames: {}, vfs_files: [], vfs_redacted: true, ipc: [], audit: [] };
  }
  return { callOsBoot, haltKernel, findSlot, rewasm, execRaw, execAs, refreshSnapshot };
}

/** Drive Pure-Alien pg_os_script step machines: the host runs each requested slot/exec/host step. */
function createOsScripts(st, rt) {
  const snapStrict = (notify) => {
    try { return { ok: true, snap: rt.refreshSnapshot({ notify: Boolean(notify), strict: true }) }; }
    catch (e) { return { ok: false, error: String(e?.message || e) }; }
  };
  const publish = (reason, b = st.bootId, f = st.kernelFaulted) => { // a reentrant reboot/fault drops a stale event
    try { st.onStateChange?.(st.cachedSnapshot); } catch {}
    if (reason && st.bootId === b && st.kernelFaulted === f) try { st.onBootChange?.({ bootId: b, reason }); } catch {}
  };
  const exec = rt.execAs;
  const host = {
    slot: rt.findSlot, exec, run: (n, a) => runOs(n, a), refresh: () => void rt.refreshSnapshot(),
    snap: (notify) => rt.refreshSnapshot({ notify: Boolean(notify) }), snapStrict, publish, bootPublish: publish,
    revObjs: () => st.opRevokedObjs.size, gen: (d) => Number(st.principals[d]?.gen || 1),
    addDefSlots: (ids) => { for (const c of ids) st.defaultSlotIds.add(c); },
    isDefSlot: (c) => st.defaultSlotIds.has(c),
    principal: (d, p, ids = []) => { st.principals[d] = p; for (const c of ids) st.defaultSlotIds.add(c); },
    halt: (why) => rt.haltKernel(why),
    rewasm: rt.rewasm, revKeys: () => [...st.opRevokedSlots], unfault: () => void (st.kernelFaulted = false),
    execReboot: (next) => { // kernel reboot ack + host boot/principal/cache/durable-bookkeeping reset in ONE step
      const r = exec("init", "reboot", [next]);
      if (!r.ok || st.kernelFaulted) return { ok: false, error: r.error || "ERR_REBOOT" };
      const target = Number(r.output?.boot_id || next);
      Object.assign(st, { bootId: target, principals: r.output?.principals || {}, slotIndex: new Map(),
        cachedSnapshot: null });
      st.ipcHistory.length = 0;
      for (const set of [st.opRevokedObjs, st.opRevokedSlots, st.defaultSlotIds]) set.clear();
      return { ok: true, target };
    },
    // Kernel acknowledgments and their durable host bookkeeping commit atomically in one host step.
    execRevokeObj: (slot, oid) => {
      const r = exec("init", "cap_revoke", [slot, "obj"]);
      if (r.ok) st.opRevokedObjs.add(oid);
      return r;
    },
    execLatch: () => { const r = exec("init", "latch_ro", []); if (r.ok) st.roLatched = true; return r; },
    mintAll: (items) => { // batched restore-defaults minting (each derive ack + bookkeeping committed together)
      let minted = 0, firstErr = "";
      for (const { obj, owner, rights, prefix, key } of items) {
        const parent = rt.findSlot("init", obj, OS_G);
        if (!parent) continue;
        const d = exec("init", "cap_derive", [parent, owner, rights, 0, "", prefix || ""]);
        if (!d.ok) { firstErr ||= d.error || "ERR_DERIVE"; continue; }
        minted++; st.opRevokedSlots.delete(key);
        if (typeof d.output === "string" && d.output) st.defaultSlotIds.add(d.output);
      }
      return { minted, firstErr };
    },
    execRevokeSlot: (cid, key, isDef, boot0) => {
      const r = exec("init", "cap_revoke", [cid, "slot"]);
      if (r.ok && isDef && st.bootId === boot0 && !st.kernelFaulted) {
        st.defaultSlotIds.delete(cid); st.opRevokedSlots.add(key);
      }
      return r;
    },
    revokeSlots: (ids, expect) => { // batched durable re-revocation of planned slot ids (O(n) bridge work)
      for (const cid of ids) {
        const rv = exec("init", "cap_revoke", [cid, "slot"]);
        if (!rv.ok || st.recoveryNestedTrap || st.bootId !== expect) {
          return { ok: false, cid, error: rv.error || "ERR_REVOKE" };
        }
      }
      return { ok: true };
    },
    revokeObjs: () => { // batched trap-recovery replay of durable op_revoked object epochs
      for (const obj of [...st.opRevokedObjs]) {
        const slot = rt.findSlot("init", obj, OS_K);
        if (!slot) return { ok: false, missing: true, obj };
        const rv = exec("init", "cap_revoke", [slot, "obj"]);
        if (!rv.ok || st.recoveryNestedTrap) return { ok: false, obj, error: rv.error || "trapped" };
      }
      return { ok: true };
    },
    ownHead: (d, rx, fid) => { // our committed frame must be the ONLY frame queued for d: never pop a foreign head
      const w = exec(d, "ipc_wait", [rx]), fr = rt.refreshSnapshot({ notify: false }).frames?.[fid];
      const ok = w.ok && w.output === 1 && fr?.state === "queued" && fr.owner === d;
      return ok ? { ok } : { ok: false, error: w.ok ? `${w.output} frame(s) queued` : w.error || "ERR_WAIT" };
    },
    revokeSlot: (cid) => runOs("revoke_slot", { cid }), reboot: () => rebootOs(),
    crash: (d) => (st.onDomainCrashRequest ? st.onDomainCrashRequest(d) : crashDomain(d)),
  };
  const live = () => ({ bootId: st.bootId, roLatched: st.roLatched, faulted: st.kernelFaulted,
    nested: st.recoveryNestedTrap });
  const runOs = (name, args = {}) => pgRunScriptSync("os_script", name, args, host, live, pgCoreCall);
  const runOsAsync = (name, args = {}, local = {}) =>
    pgRunScript("os_script", name, args, { ...host, ...local }, live, pgCoreCall);
  /** Serialize per key: chain run() after the previous holder of locks[key] settles. */
  const locked = (locks, key, run) => {
    const p = (locks.get(key) || Promise.resolve()).then(run); locks.set(key, p.catch(() => {})); return p;
  };
  /** Supervised crash/respawn; a mid-flight script failure fails the domain (never left half-recovered). */
  function crashDomain(dom, respawn = null) {
    return locked(st.crashLocks, dom, async () => {
      const boot0 = st.bootId;
      let begun = false, settled = false, r;
      try {
        r = await runOsAsync("crash_dom", { dom }, {
          exec: (d, op, a) => {
            const x = exec(d, op, a);
            if (x.ok && op === "domain_begin_crash") begun = true;
            if (x.ok && op === "domain_fail") settled = true;
            return x;
          },
          principal: (d, p, ids) => { host.principal(d, p, ids); settled = true; }, // + default slots, atomically
          phase: async (phase, newGen) => {
            try { await respawn?.({ phase, dom, newGen }); return ""; }
            catch (e) { return errText(e) || "ERR_RESPAWN"; }
          },
        });
        if (st.bootId !== boot0 || st.kernelFaulted) return { ...r, ok: false, outcome: "REBOOTED" }; // incl. observers
        if (r.ok === true || !begun) return r;
      } catch (e) { r = { error: `ERR_CRASH_SCRIPT: ${errText(e)}` }; }
      if (begun && !settled && st.bootId === boot0 && !st.kernelFaulted) {
        settled = exec("init", "domain_fail", [dom]).ok;
      }
      if (st.bootId !== boot0 || st.kernelFaulted) return { ...r, ok: false, outcome: "REBOOTED" };
      let state = ""; // verified from a strict, non-notifying read; observers are notified independently
      try { state = String(rt.refreshSnapshot({ notify: false, strict: true }).domains?.[dom]?.state || ""); } catch {}
      try { st.onStateChange?.(st.cachedSnapshot); } catch {}
      if (st.bootId !== boot0 || st.kernelFaulted) return { ...r, ok: false, outcome: "REBOOTED" };
      // report FAILED only when the kernel actually shows the domain FAILED; otherwise the transition is unsettled
      return { ok: false, outcome: state === "FAILED" ? "FAILED" : "UNSETTLED", domainState: state,
        error: r.error || "ERR_CRASH" };
    });
  }
  /** 2-phase linear IPC; any mid-flight failure aborts/unmaps, releases, and discards before refreshing. */
  function transferLinearBuffer({ src = "workbench", dst, label = "pack", byteLen = 0, onDetachPost, onRelease,
    onDiscard = null }) {
    let err = null, hasErr = false, result, allocH = null, xid = null, xboot = 0, dstH = null, abortH = null;
    const done = { abort: false, unmap: false, commit: false, release: false, hostRelease: false, discard: false };
    const trap = async (f) => { try { await f(); return ""; } catch (e) { err = e; hasErr = true; return "ERR"; } };
    let discardErr = null, discardFailed = false; // a host discard counts only once onDiscard resolves
    const discard = async (id) => {
      try { await onDiscard?.(id); done.discard = true; } catch (e) { discardFailed = true; discardErr = e; }
    };
    const local = {
      exec: (d, op, a) => { // flags record kernel ACKNOWLEDGEMENTS, never mere attempts
        const x = exec(d, op, a);
        if (x.ok && op === "mem_alloc_pages") { allocH = x.output?.[0] ?? null; xboot = st.bootId; }
        if (x.ok && op === "ipc_reserve_move") { xid = x.output; xboot = st.bootId; }
        if (x.ok && op === "ipc_abort_move") { done.abort = true; if (typeof x.output === "string") abortH = x.output; }
        if (x.ok && op === "mem_unmap") done.unmap = true;
        if (x.ok && op === "ipc_commit_detach" && x.output?.outcome === "committed") done.commit = true;
        if (x.ok && op === "ipc_recv" && typeof x.output === "string" && fidOf(x.output) === xfid()) dstH = x.output;
        if (x.ok && op === "ipc_release_frame") done.release = true;
        return x;
      },
      post: (id, h) => trap(() => onDetachPost(id, h)), discard,
      release: (id, h) => trap(async () => { result = await onRelease(id, h); done.hostRelease = true; }),
      ipcHist: (e) => { st.ipcHistory.push(e); if (st.ipcHistory.length > 64) st.ipcHistory.shift(); },
    };
    const fidOf = (h) => String(h || "").replace(/^x:/, "").split("@")[0];
    const cleanup = async (force) => { // idempotent; reclaims only this transfer's frame; discards BEFORE refreshing
      const sameBoot = () => !st.kernelFaulted && (xboot === 0 || st.bootId === xboot); // re-read after every await
      let acted = force;
      const op = (d, name, args) => { acted = true; return local.exec(d, name, args); };
      if (sameBoot() && xid === null && allocH && !done.unmap) op(src, "mem_unmap", [allocH]);
      if (sameBoot() && xid !== null && !done.commit && !done.abort) op(src, "ipc_abort_move", [xid]);
      if (sameBoot() && abortH && !done.unmap) op(src, "mem_unmap", [abortH]);
      if (sameBoot() && done.commit && dstH === null) { // reclaim ONLY if this transfer's frame is the sole queued one
        const rx = rt.findSlot(dst, "o_ipc", OS_V);
        if (rx && host.ownHead(dst, rx, xfid()).ok) op(dst, "ipc_recv", [rx]);
        if (dstH !== null && fidOf(dstH) !== xfid()) dstH = null; // never release a foreign frame
      }
      if (sameBoot() && dstH !== null && !done.release) op(dst, "ipc_release_frame", [dstH]);
      if (xid !== null && !done.discard && !done.hostRelease) { acted = true; await discard(xid); }
      if (acted && sameBoot()) try { rt.refreshSnapshot(); } catch {} // never touch a boot that replaced ours
      const hd = discardFailed && !done.discard ? [`host discard failed (${errText(discardErr)})`] : [];
      if (!sameBoot()) return hd;
      let frames; // custody = this transfer's frames the kernel still holds live (not free / reclaimed)
      try { frames = rt.refreshSnapshot({ notify: false, strict: true }).frames || {}; }
      catch (e) { return [...hd, `custody unverified (${errText(e)})`]; }
      return [...hd, ...[...new Set([fidOf(allocH), xfid(), fidOf(dstH)])].filter((f) => f && frames[f]
        && frames[f].state !== "free" && frames[f].state !== "reclaimed").map((f) => `frame ${f} ${frames[f].state}`)];
    };
    const xfid = () => fidOf(xid);
    const fail = (custody, e) => (custody.length ? new Error(`ERR_IPC_CUSTODY: ${custody.join(", ")} outstanding; ${
      errText(e)}`, { cause: e }) : e);
    return locked(st.ipcLocks, dst, async () => {
      let r;
      try { r = await runOsAsync("xfer", { src, dst, label: String(label), byteLen: Number(byteLen) || 0 }, local); }
      catch (e) { throw fail(await cleanup(true), hasErr ? err : e); }
      if (r.ok === true && !r.rethrow) return { ...r, result };
      throw fail(await cleanup(Boolean(r.scriptFailed)), hasErr ? err : new Error(r.error || "ERR_IPC"));
    });
  }
  /** Explicit reboot; a failure after the kernel acknowledged resyncs (or halts) so the host never lags the kernel. */
  function rebootOs() {
    let acked = false, ackBoot = 0;
    const fin = (r) => {
      if (!acked || r?.ok === true || r?.recovered === true || st.kernelFaulted) return r;
      const moved = () => !st.kernelFaulted && st.bootId !== ackBoot; // a resync trap recovered onto a newer boot
      try {
        const snap = rt.refreshSnapshot({ notify: false, strict: true });
        if (!st.kernelFaulted && !moved()) {
          for (const cid of Object.keys(snap.caps || {})) st.defaultSlotIds.add(cid); publish("reboot");
        }
      } catch { if (!st.kernelFaulted && !moved()) rt.haltKernel("reboot_faulted"); } // a halted kernel stays quiet
      const error = r?.error || "ERR_REBOOT";
      return moved() ? { ok: false, recovered: true, bootId: st.bootId, error }
        : { ok: false, faulted: st.kernelFaulted, bootId: st.bootId, error };
    };
    try {
      return fin(st.runOsWith("reboot", {}, {
        execReboot: (next) => {
          const x = host.execReboot(next);
          acked = x.ok === true; ackBoot = st.bootId;
          return x;
        },
      }));
    } catch (e) { return fin({ ok: false, error: `ERR_REBOOT: ${errText(e)}` }); }
  }
  /** Trap recovery via Pure-Alien "recover"; success is trusted only when local recovery progress confirms it. */
  function recoverFromTrap(reason) {
    if (st.inTrapRecovery) {
      st.recoveryNestedTrap = true;
      return { ok: false, recovered: false, faulted: true, bootId: st.bootId, error: `ERR_WASM_TRAP_NESTED: ${reason}`,
        effects: [] };
    }
    st.inTrapRecovery = true; st.recoveryNestedTrap = false;
    const prog = { booted: false, defer: false, objs: false, slots: false, latched: false, unfaulted: false };
    const failed = (why) => {
      rt.haltKernel("trap_recovery_failed");
      return { ok: false, recovered: false, faulted: true, bootId: st.bootId,
        error: `ERR_WASM_TRAP_RECOVERY_FAILED: ${why}`, effects: [] };
    };
    try {
      const r = st.runOsWith("recover", { reason }, {
        rewasm: (why) => {
          const x = rt.rewasm(why);
          prog.booted = x.ok === true; prog.defer = Boolean(x.defer);
          return x;
        },
        revokeObjs: () => { const x = host.revokeObjs(); prog.objs = x.ok === true; return x; },
        run: (n, a) => { const x = runOs(n, a); if (n === "durable") prog.slots = x?.ok === true; return x; },
        exec: (d, op, a) => { const x = exec(d, op, a); if (op === "latch_ro" && x.ok) prog.latched = true; return x; },
        unfault: () => { prog.unfaulted = true; st.kernelFaulted = false; },
      });
      const complete = prog.booted && prog.objs && prog.slots && (!prog.defer || prog.latched) && prog.unfaulted
        && !st.kernelFaulted && !st.recoveryNestedTrap;
      if (r?.recovered === true && complete) return r;
      if (r?.faulted === true && st.kernelFaulted) return r;
      return failed(r?.error && r.recovered !== true ? r.error : "recovery incomplete");
    } catch (recErr) { return failed(String(recErr?.message || recErr)); } finally { st.inTrapRecovery = false; }
  }
  st.recover = recoverFromTrap;
  /** Read-only live probe of domain dom's o_db write authority (never consumes or writes anything). */
  const probeDbWrite = (dom = "workbench") => {
    const boot0 = st.bootId, slot = rt.findSlot(dom, "o_db", OS_W);
    if (!slot || st.roLatched || st.kernelFaulted) return false;
    if (exec(dom, "fs_stat", [slot, "/dev/db/tx"]).ok !== true) return false;
    const w = exec(dom, "fs_write", []); // ERR_ARG iff admitted by the live, unlatched kernel (else ERR_RO)
    return !w.ok && String(w.error || "").startsWith("ERR_ARG") && !st.kernelFaulted && !st.roLatched
      && st.bootId === boot0; // traps, precommit refusals, and principal errors never fail open
  };
  st.runOs = runOs;
  st.runOsWith = (name, args, local) =>
    pgRunScriptSync("os_script", name, args, { ...host, ...local }, live, pgCoreCall);
  return { runOs, runOsAsync, crashDomain, transferLinearBuffer, rebootOs, probeDbWrite };
}

/** Non-finite fence numbers stay non-null strings so the Pure-Alien fence check rejects them (never a default). */
const fence = (x) => (typeof x === "number" && !Number.isFinite(x) ? String(x) : x);

function createOsVfsAndGates(st, { runOs }) {
  const resolveDom = (dom) => (dom === undefined ? "workbench" : (typeof dom === "string" && dom.length > 0
    && Object.prototype.hasOwnProperty.call(st.principals, dom) ? dom : ""));
  const gate = (name, dom, obj, path, payload = "") =>
    runOs(name, { dom: resolveDom(dom), raw: String(dom), obj, path, payload });
  const vfsOp = (dom, op, args, key, rights) => runOs("vfs_op", { dom, op, args, key, rights });
  return {
    gateRead: (dom, obj, path) => gate("gate_read", dom, obj, path),
    gateWrite: (dom, obj, path, payload) => gate("gate_write", dom, obj, path, String(payload || "ok")),
    authorizeOneShot: (obj, prefix, target, payload) => runOs("one_shot", { obj, prefix, target, payload }),
    vfsWrite: (dom, path, content, { expectedRev = null, create = false, useBootId = null } = {}) =>
      runOs("vfs_write", { dom, path, content: String(content), expectedRev: fence(expectedRev),
        create: Boolean(create), useBootId: fence(useBootId) }),
    vfsRead: (dom, path) => vfsOp(dom, "fs_read", [path], "content", OS_R),
    vfsStat: (dom, path) => vfsOp(dom, "fs_stat", [path], "stat", 0),
    vfsList: (dom, dir = "/") => vfsOp(dom, "fs_list", [dir], "entries", OS_R),
  };
}

export async function createAlienOsHost({
  osWasmBytes, framedReadOnly = false, initialFiles = {},
  onStateChange = null, onBootChange = null, onDomainCrashRequest = null, isDomainLazyIdle = null,
} = {}) {
  const osWasmMod = await compileWasmModule(osWasmBytes), HOST_FRAMED_RO = Boolean(framedReadOnly);
  const manifest = buildPlaygroundOsManifest({ framedReadOnly: HOST_FRAMED_RO, initialFiles });
  const st = {
    osWasmMod, exp: instantiateOsExports(osWasmMod), trapRecoveryCount: 0, inTrapRecovery: false, recoveryNestedTrap: false, kernelFaulted: false,
    manifest, manifestText: JSON.stringify(manifest),
    bootId: 1, nextReqId: 1, roLatched: HOST_FRAMED_RO, principals: {}, cachedSnapshot: null, slotIndex: new Map(),
    opRevokedObjs: new Set(), opRevokedSlots: new Set(), defaultSlotIds: new Set(), ipcHistory: [], ipcLocks: new Map(), crashLocks: new Map(),
    onStateChange, onBootChange, onDomainCrashRequest,
  };
  const rt = createOsKernelRuntime(st), scripts = createOsScripts(st, rt), { runOs } = scripts;
  const vfs = createOsVfsAndGates(st, scripts), demos = {
    revokeObj: (oid) => runOs("revoke_obj", { oid }), restoreDefaults: () => runOs("restore"),
    latchRo: () => runOs("latch_ro"), revokeSlot: (cid) => runOs("revoke_slot", { cid }),
    rebootOs: scripts.rebootOs, probeDbWrite: scripts.probeDbWrite,
    runUseAfterMoveDemo: () => runOs("uam"), runAiSecurityDemo: () => runOs("ai_sec"),
    crashDomain: scripts.crashDomain, transferLinearBuffer: scripts.transferLinearBuffer,
    execShellCommand: (line) => scripts.runOsAsync("shell", { line: String(line || "") }),
  };
  const bootResp = rt.callOsBoot(st.bootId, HOST_FRAMED_RO ? 1 : 0, st.manifestText);
  if (!bootResp?.ok) throw new Error(`ERR_BOOT: ${bootResp?.error || "AlienOS boot failed"}`);
  st.principals = bootResp.principals || {};
  try { for (const cid of Object.keys(rt.refreshSnapshot({ notify: false, strict: true })?.caps || {})) st.defaultSlotIds.add(cid); }
  catch {
    if (!st.kernelFaulted && st.bootId > 1 && st.cachedSnapshot) { st.defaultSlotIds.clear(); for (const cid of Object.keys(st.cachedSnapshot.caps || {})) st.defaultSlotIds.add(cid); }
    else { st.exp = null; st.kernelFaulted = true; st.principals = {}; st.slotIndex = new Map(); st.defaultSlotIds.clear(); st.cachedSnapshot = null; }
  }
  return {
    getBootId: () => st.bootId, isFramedReadOnly: () => st.roLatched,
    getWasmStats: () => ({ trapRecoveryCount: st.trapRecoveryCount, kernelFaulted: st.kernelFaulted, memoryBytes: st.exp?.memory ? st.exp.memory.buffer.byteLength : 0 }),
    getPrincipal: (dom) => (st.principals[dom] ? { ...st.principals[dom] } : null),
    getDomainGen: (dom) => Number(st.principals[dom]?.gen || 1),
    getSnapshot: () => st.cachedSnapshot || rt.refreshSnapshot({ notify: false }),
    refreshSnapshot: rt.refreshSnapshot, findSlot: rt.findSlot, execAs: rt.execAs, execRaw: rt.execRaw,
    checkDbRead: (_l, d) => vfs.gateRead(d, "o_db", "/dev/db/status"), checkDbWrite: (l = "db_write", d) => vfs.gateWrite(d, "o_db", "/dev/db/tx", `op=${l}`),
    checkDwRead: (_l, d) => vfs.gateRead(d, "o_dw", "/dev/dw/status"), checkDwWrite: (l = "dw_write", d) => vfs.gateWrite(d, "o_dw", "/dev/dw/catalog", `op=${l}`),
    checkMlRead: (_l, d) => vfs.gateRead(d, "o_ml", "/dev/ml/status"), checkMlWrite: (l = "ml_write", d) => vfs.gateWrite(d, "o_ml", "/dev/ml/weights", `op=${l}`),
    authorizeConfirmedLike: (rec) => vfs.authorizeOneShot("o_db", "/dev/db", "/dev/db/tx", `like_post:${rec?.normalizedArgs?.post_id ?? "?"}:nonce=${String(rec?.nonce || "").slice(0, 16)}`),
    authorizeConfirmedDraft: (rec) => vfs.authorizeOneShot("o_ui", "/dev/ui", "/dev/ui/composer", `draft:${String(rec?.normalizedArgs?.world || "").slice(0, 32)}`),
    ...vfs, ...demos, isDomainLazyIdle: (dom) => Boolean(isDomainLazyIdle?.(dom)),
  };
}
