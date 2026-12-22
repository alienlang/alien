// examples/alienpic/playground/web/playground_os_host.mjs
// Thin Wasm microkernel broker backed by Pure-Alien pg_os_core.aln (manifest, snapshot, shell, revocation planning).
// Drives stateful alien_os.wasm strictly via Section 10.2 ABI: os_k_boot / os_k_exec / os_k_read.

import { assertDisjointRegions, assertWasmRegion, compileWasmModule, readWasmCString } from "./playground_wasm_rt.mjs";
import { pgCoreCall } from "./playground_core_bridge.mjs";

const TE = new TextEncoder(), TD = new TextDecoder("utf-8", { ignoreBOM: true });
const CTR_MAX = 4503599627370495, OS_MAX_RESIZE_BYTES = 4 * 1024 * 1024;
const CRASHABLE_DOMAINS = new Set(["aliendb", "aliendw", "alienml", "alienai", "alienpic-ui"]);
export const OS_R = 1, OS_W = 2, OS_X = 4, OS_S = 8, OS_V = 16, OS_G = 32, OS_K = 64, OS_I = 128;

const capIdKey = (c) => (c ? `${c.owner}|${c.obj}|${Number(c.rights || 0)}|${String(c.prefix || "")}` : "");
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

function planReRevokesFailClosed(caps, revokedKeys, domFilter = "") {
  const plan = pgCoreCall("os_plan_re_revokes", { caps: caps || {}, revokedKeys, dom: domFilter }, 131072);
  if (!plan?.ok || !Array.isArray(plan.slotIds)) throw new Error(plan?.error || "ERR_REVOKE_PLAN: os_plan_re_revokes failed");
  return plan.slotIds;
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
  function applyDurableSlotRevokes(domFilter = "", expectBootId = st.bootId) {
    if (!st.opRevokedSlots.size) return;
    const snapNow = refreshSnapshot({ notify: false, strict: true });
    if (st.recoveryNestedTrap || st.bootId !== expectBootId) throw new Error("pre-slot-revoke snapshot invalidated");
    const keys = [...st.opRevokedSlots], toRevoke = planReRevokesFailClosed(snapNow.caps, keys, domFilter);
    for (const cid of toRevoke) {
      const rv = execAs("init", "cap_revoke", [cid, "slot"]);
      if (!rv.ok || st.recoveryNestedTrap || st.bootId !== expectBootId) throw new Error(`re-revoke slot ${cid} failed: ${rv.error || "ERR_REVOKE"}`);
    }
    const vSnap = refreshSnapshot({ notify: false, strict: true });
    if (st.recoveryNestedTrap || st.bootId !== expectBootId) throw new Error("post-slot-revoke verification snapshot invalidated");
    const remain = planReRevokesFailClosed(vSnap.caps, keys, domFilter);
    if (remain.length > 0) throw new Error(`revoked durable slot(s) remained valid: ${remain.join(",")}`);
  }
  function recoverFromTrap(reason) {
    if (st.inTrapRecovery) { st.recoveryNestedTrap = true; return { ok: false, recovered: false, faulted: true, bootId: st.bootId, error: `ERR_WASM_TRAP_NESTED: ${reason}`, effects: [] }; }
    st.inTrapRecovery = true; st.recoveryNestedTrap = false;
    try {
      st.exp = null; st.exp = instantiateOsExports(st.osWasmMod); st.trapRecoveryCount++; st.bootId++;
      const deferLatch = st.roLatched && (st.opRevokedObjs.size > 0 || st.opRevokedSlots.size > 0);
      const booted = callOsBoot(st.bootId, (st.roLatched && !deferLatch) ? 1 : 0, st.manifestText);
      if (!booted.ok) throw new Error(`ERR_TRAP_RECOVERY: AlienOS kernel failed re-boot: ${booted.error || reason}`);
      st.bootId = Number(booted.boot_id || st.bootId); st.principals = booted.principals || {};
      st.slotIndex = new Map(); st.cachedSnapshot = null; st.defaultSlotIds.clear(); st.ipcHistory.length = 0;
      const recSnap = refreshSnapshot({ notify: false, strict: true });
      for (const cid of Object.keys(recSnap?.caps || {})) st.defaultSlotIds.add(cid);
      if (st.recoveryNestedTrap) throw new Error(`snapshot trapped during recovery (${reason})`);
      for (const obj of [...st.opRevokedObjs]) {
        const slot = findSlot("init", obj, OS_K); if (!slot) throw new Error(`missing init revoke slot to re-revoke ${obj}`);
        const rv = execAs("init", "cap_revoke", [slot, "obj"]);
        if (!rv.ok || st.recoveryNestedTrap) throw new Error(`re-revoke ${obj} failed during recovery: ${rv.error || "trapped"}`);
      }
      applyDurableSlotRevokes("", st.bootId);
      if (deferLatch) { const lr = execAs("init", "latch_ro", []); if (!lr.ok || st.recoveryNestedTrap) throw new Error(`re-latch framed_ro failed: ${lr.error || "trapped"}`); }
      const finalSnap = refreshSnapshot({ notify: false, strict: true });
      if (st.recoveryNestedTrap) throw new Error("post-recovery snapshot trapped");
      st.kernelFaulted = false;
      try { st.onStateChange?.(finalSnap); } catch {} try { st.onBootChange?.({ bootId: st.bootId, reason: "trap_recovery" }); } catch {}
      return { ok: false, recovered: true, faulted: false, bootId: st.bootId, error: `ERR_WASM_TRAP_RECOVERED: ${reason}`, effects: [] };
    } catch (recErr) {
      haltKernel("trap_recovery_failed");
      return { ok: false, recovered: false, faulted: true, bootId: st.bootId, error: `ERR_WASM_TRAP_RECOVERY_FAILED: ${String(recErr?.message || recErr)}`, effects: [] };
    } finally { st.inTrapRecovery = false; }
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
    } catch (err) { return recoverFromTrap(String(err?.message || err)); }
  }
  const execAs = (dom, op, args = []) => {
    if (st.kernelFaulted || !st.exp) return { ok: false, recovered: false, faulted: true, error: "ERR_KERNEL_FAULTED: AlienOS kernel halted after failed trap recovery", effects: [] };
    const p = st.principals[dom]; return p ? execRaw(p, op, args) : { ok: false, error: `ERR_PRINCIPAL: unknown domain ${dom}`, effects: [] };
  };
  function drainTable(table) {
    let dom = "init", sysSlot = findSlot("init", "o_sysinfo", OS_R);
    if (!sysSlot) { dom = "kernel"; sysSlot = findSlot("kernel", "o_sysinfo", OS_R); }
    if (!sysSlot) return { ok: false, rows: [], error: "ERR_REVOKED: no sysinfo slot" };
    const rows = [];
    for (let cursor = "", guard = 0; guard++ < 128;) {
      const res = execAs(dom, "snapshot", [sysSlot, table, cursor]);
      if (!res.ok) return { ok: false, rows, error: res.error || "ERR_SNAPSHOT" };
      for (const r of (Array.isArray(res.output?.rows) ? res.output.rows : [])) rows.push(r);
      if (!res.output?.next || typeof res.output.next !== "string") break;
      cursor = res.output.next;
    }
    return { ok: true, rows };
  }
  function refreshSnapshot({ notify = true, strict = false } = {}) {
    const snapBootId = st.bootId;
    if (!findSlot("init", "o_sysinfo", OS_R) || !findSlot("kernel", "o_sysinfo", OS_R)) {
      for (let i = 1; i <= 40; i++) {
        for (const d of ["init", "kernel"]) {
          if (!findSlot(d, "o_sysinfo", OS_R)) {
            const r = execAs(d, "cap_inspect", [`c${i}`]);
            if (r.ok && r.output?.obj === "o_sysinfo" && r.output?.valid) st.slotIndex.set(`${d}:o_sysinfo`, [{ id: `c${i}`, owner: d, obj: "o_sysinfo", rights: r.output.rights, flags: 0, valid: true }]);
          }
        }
        if (findSlot("init", "o_sysinfo", OS_R) && findSlot("kernel", "o_sysinfo", OS_R)) break;
      }
    }
    const [domRes, objRes, capRes, frRes, vfsRes, audRes] = ["domains", "objects", "caps", "frames", "vfs", "audit"].map(drainTable);
    const clkRes = execAs("init", "clock_ns", []);
    if (strict && (!domRes.ok || !objRes.ok || !capRes.ok || !frRes.ok || !vfsRes.ok || !audRes.ok || !clkRes.ok || st.bootId !== snapBootId || st.kernelFaulted)) {
      throw new Error(`ERR_SNAPSHOT_INCOMPLETE: ${domRes.error || objRes.error || capRes.error || frRes.error || vfsRes.error || audRes.error || clkRes.error || "boot changed"}`);
    }
    if (st.bootId !== snapBootId || st.kernelFaulted) return st.cachedSnapshot || { boot_id: st.bootId, tick: 0, framed_ro: st.roLatched, domains: {}, objects: {}, caps: {}, frames: {}, vfs_files: [], vfs_redacted: true, ipc: [], audit: [] };
    const nextIdx = new Map();
    for (const c of capRes.rows) { const k = `${c.owner}:${c.obj}`; if (!nextIdx.has(k)) nextIdx.set(k, []); nextIdx.get(k).push(c); }
    st.slotIndex = nextIdx;
    const shellVfsSlot = findSlot("shell", "o_vfs", OS_R), sv = shellVfsSlot ? execAs("shell", "cap_inspect", [shellVfsSlot]) : { ok: false };
    const vfsRedacted = !(sv.ok && sv.output?.valid && ((sv.output?.rights || 0) & OS_R));
    const snapRes = pgCoreCall("os_snapshot", {
      bootId: st.bootId, tick: clkRes.ok ? Math.floor(Number(clkRes.output || 0) / 1000000) : 1, roLatched: st.roLatched, vfsRedacted,
      domRows: domRes.rows, objRows: objRes.rows, capRows: capRes.rows, frRows: frRes.rows, vfsRows: vfsRes.rows, audRows: audRes.rows,
      ipcHist: st.ipcHistory, opRevokedObjs: [...st.opRevokedObjs],
    }, 262144);
    if (!snapRes?.ok || !snapRes.snapshot) { if (strict) throw new Error(snapRes?.error || "ERR_OS_SNAPSHOT: failed to build AlienOS snapshot"); return st.cachedSnapshot; }
    st.cachedSnapshot = snapRes.snapshot; if (notify) st.onStateChange?.(st.cachedSnapshot); return st.cachedSnapshot;
  }
  return { callOsBoot, haltKernel, findSlot, applyDurableSlotRevokes, execRaw, execAs, refreshSnapshot };
}

function createOsVfsAndGates(st, rt) {
  const { findSlot, execAs, refreshSnapshot } = rt;
  const resolveDom = (dom) => (dom === undefined ? "workbench" : (typeof dom === "string" && dom.length > 0 && Object.prototype.hasOwnProperty.call(st.principals, dom) ? dom : ""));
  const gateRead = (dom, objId, path) => {
    const d = resolveDom(dom); if (!d) return { ok: false, error: `ERR_UNKNOWN_DOMAIN: ${dom}` };
    const slot = findSlot(d, objId, OS_R); if (!slot) return { ok: false, error: `ERR_REVOKED: ${d} has no valid R slot on ${objId}` };
    const r = execAs(d, "fs_read", [slot, path]); return r.ok ? { ok: true, output: r.output } : { ok: false, error: r.error || "ERR_CAP_DENIED" };
  };
  const gateWrite = (dom, objId, path, payload) => {
    const d = resolveDom(dom); if (!d) return { ok: false, error: `ERR_UNKNOWN_DOMAIN: ${dom}` };
    const slot = findSlot(d, objId, OS_W); if (!slot) return { ok: false, error: `ERR_REVOKED: ${d} has no valid W slot on ${objId}` };
    const s = execAs(d, "fs_stat", [slot, path]); if (!s.ok) return { ok: false, error: s.error || "ERR_STAT" };
    const w = execAs(d, "fs_write", [slot, path, String(payload || "ok").slice(0, 256), st.bootId, Number(s.output?.rev || 1), false]);
    if (w.ok) refreshSnapshot(); return w.ok ? { ok: true, rev: w.output } : { ok: false, error: w.error || "ERR_CAP_DENIED" };
  };
  const authorizeOneShot = (objId, prefix, targetPath, payload) => {
    const parent = findSlot("workbench", objId, OS_W | OS_G); if (!parent) return { ok: false, error: `ERR_REVOKED: workbench lacks ${objId} WG slot` };
    const derived = execAs("workbench", "cap_derive", [parent, "alienai", OS_W, 1, targetPath, prefix]); if (!derived.ok) return { ok: false, error: derived.error || "ERR_DERIVE" };
    const oneShotSlot = derived.output, s = execAs("workbench", "fs_stat", [parent, targetPath]);
    if (!s.ok) { execAs("init", "cap_revoke", [oneShotSlot, "slot"]); refreshSnapshot(); return { ok: false, error: s.error || "ERR_STAT" }; }
    const consumed = execAs("alienai", "fs_write", [oneShotSlot, targetPath, payload, st.bootId, Number(s.output?.rev || 1), false]);
    if (!consumed.ok) { execAs("init", "cap_revoke", [oneShotSlot, "slot"]); refreshSnapshot(); return { ok: false, error: consumed.error || "ERR_CONSUME", oneShotSlot }; }
    refreshSnapshot(); return { ok: true, oneShotSlot, rev: consumed.output };
  };
  const vfsOp = (dom, op, args, key, rights = OS_R) => {
    const slot = rights === 0 ? (findSlot(dom, "o_vfs", OS_R) || findSlot(dom, "o_vfs", OS_W)) : findSlot(dom, "o_vfs", rights);
    if (!slot) return { ok: false, error: `ERR_REVOKED: ${dom} has no valid o_vfs slot` };
    const r = execAs(dom, op, [slot, ...args]); return r.ok ? { ok: true, [key]: r.output } : { ok: false, error: r.error };
  };
  const vfsWrite = (dom, path, content, { expectedRev = null, create = false, useBootId = null } = {}) => {
    const slot = findSlot(dom, "o_vfs", OS_W); if (!slot) return { ok: false, error: `ERR_REVOKED: ${dom} has no valid o_vfs W slot` };
    let rev = expectedRev;
    if (rev === null && !create) { const s = execAs(dom, "fs_stat", [slot, path]); if (!s.ok) return { ok: false, error: s.error }; rev = Number(s.output?.rev || 1); }
    const r = execAs(dom, "fs_write", [slot, path, String(content), useBootId ?? st.bootId, Number(rev ?? 0), Boolean(create)]);
    if (r.ok) refreshSnapshot(); return r.ok ? { ok: true, rev: r.output } : { ok: false, error: r.error };
  };
  const transferLinearBuffer = ({ src = "workbench", dst, label = "pack", byteLen = 0, onDetachPost, onRelease, onDiscard = null }) => {
    const run = (st.ipcLocks.get(dst) || Promise.resolve()).then(async () => {
      const txSlot = findSlot(src, "o_ipc", OS_S), rxSlot = findSlot(dst, "o_ipc", OS_V);
      if (!txSlot) throw new Error(`ERR_REVOKED: ${src} lacks o_ipc S slot`);
      if (!rxSlot) throw new Error(`ERR_REVOKED: ${dst} lacks o_ipc V slot`);
      const allocRes = execAs(src, "mem_alloc_pages", [1, pgCoreCall("os_sanitize_label", { label }).label, `bytes=${byteLen}`]);
      if (!allocRes.ok) throw new Error(allocRes.error || "ERR_ALLOC");
      const srcHandle = allocRes.output[0], expectedFid = srcHandle.split("@")[0];
      const resv = execAs(src, "ipc_reserve_move", [txSlot, srcHandle, dst]);
      if (!resv.ok) { execAs(src, "mem_unmap", [srcHandle]); throw new Error(resv.error || "ERR_RESERVE"); }
      const xferId = resv.output, xferBootId = st.bootId;
      try { await onDetachPost(xferId, srcHandle); }
      catch (postErr) {
        if (st.bootId === xferBootId) { const ab = execAs(src, "ipc_abort_move", [xferId]); if (ab.ok && typeof ab.output === "string") execAs(src, "mem_unmap", [ab.output]); refreshSnapshot(); }
        try { await onDiscard?.(xferId); } catch {} throw postErr;
      }
      if (st.bootId !== xferBootId) { try { await onDiscard?.(xferId); } catch {} throw new Error("ERR_REBOOTED: kernel rebooted during IPC staging"); }
      const commit = execAs(src, "ipc_commit_detach", [xferId]);
      if (!commit.ok || commit.output?.outcome !== "committed") { try { await onDiscard?.(xferId); } catch {} refreshSnapshot(); throw new Error(commit.output?.error || commit.error || "ERR_QUARANTINED"); }
      st.ipcHistory.push({ seq: commit.output.seq, src, dst, chan: "o_ipc", frame: expectedFid, bytes: byteLen || 4096 });
      if (st.ipcHistory.length > 64) st.ipcHistory.shift();
      const curRx = findSlot(dst, "o_ipc", OS_V), recvd = curRx ? execAs(dst, "ipc_recv", [curRx]) : { ok: false, error: "ERR_REVOKED" };
      const dstHandle = recvd.ok && typeof recvd.output === "string" ? recvd.output : null;
      if (!dstHandle || dstHandle.split("@")[0] !== expectedFid) {
        if (dstHandle) execAs(dst, "ipc_release_frame", [dstHandle]); try { await onDiscard?.(xferId); } catch {} refreshSnapshot();
        throw new Error(recvd.error || `ERR_RECV: failed to receive frame ${expectedFid}`);
      }
      try { return { ok: true, seq: commit.output.seq, srcHandle, dstHandle, result: await onRelease(xferId, dstHandle) }; }
      finally { if (st.bootId === xferBootId) { execAs(dst, "ipc_release_frame", [dstHandle]); refreshSnapshot(); } }
    });
    st.ipcLocks.set(dst, run.catch(() => {})); return run;
  };
  return {
    gateRead, gateWrite, authorizeOneShot, transferLinearBuffer, vfsWrite,
    vfsRead: (dom, path) => vfsOp(dom, "fs_read", [path], "content", OS_R),
    vfsStat: (dom, path) => vfsOp(dom, "fs_stat", [path], "stat", 0),
    vfsList: (dom, dir = "/") => vfsOp(dom, "fs_list", [dir], "entries", OS_R),
  };
}

function createOsLifecycleOps(st, rt) {
  const { findSlot, execAs, refreshSnapshot, applyDurableSlotRevokes, haltKernel } = rt;
  function crashDomain(dom, hostRespawnFn = null) {
    if (!CRASHABLE_DOMAINS.has(dom)) return Promise.resolve({ ok: false, error: `ERR_NOT_CRASHABLE: ${dom} is a protected core domain` });
    const run = (st.crashLocks.get(dom) || Promise.resolve()).then(async () => {
      const crashBootId = st.bootId, begin = execAs("init", "domain_begin_crash", [dom]);
      if (!begin.ok) { refreshSnapshot(); return { ok: false, error: begin.error || "ERR_CRASH" }; }
      const newGen = Number(refreshSnapshot().domains?.[dom]?.domain_gen || (Number(st.principals[dom]?.gen || 1) + 1));
      if (begin.output?.outcome === "FAILED") return { ok: false, outcome: "FAILED", error: `Domain ${dom} transitioned to FAILED` };
      const runPhase = async (phase) => {
        if (!hostRespawnFn) return null;
        try { await hostRespawnFn({ phase, dom, newGen }); return null; }
        catch (e) { if (st.bootId !== crashBootId) return { ok: false, error: `ERR_REBOOTED: kernel rebooted during ${phase} callback` }; execAs("init", "domain_fail", [dom]); refreshSnapshot(); return { ok: false, outcome: "FAILED", error: String(e?.message || e) }; }
      };
      const e1 = await runPhase("crash"); if (e1) return e1;
      if (st.bootId !== crashBootId) return { ok: false, error: "ERR_REBOOTED: kernel rebooted before recovery" };
      const rec = execAs("init", "domain_begin_recovery", [dom]); refreshSnapshot();
      if (!rec.ok) return { ok: false, error: rec.error || "ERR_RECOVERY" };
      if (rec.output?.outcome === "FAILED") return { ok: false, outcome: "FAILED", error: `Domain ${dom} exhausted restart budget -> FAILED` };
      const e2 = await runPhase("recover"); if (e2) return e2;
      if (st.bootId !== crashBootId) return { ok: false, error: "ERR_REBOOTED: kernel rebooted before finish_respawn" };
      const fin = execAs("init", "domain_finish_respawn", [dom]);
      if (!fin.ok) { refreshSnapshot(); return { ok: false, error: fin.error || "ERR_RESPAWN" }; }
      if (st.bootId !== crashBootId) return { ok: false, error: "ERR_REBOOTED: kernel rebooted during domain_finish_respawn" };
      try { applyDurableSlotRevokes(dom, crashBootId); }
      catch (revErr) { if (st.bootId === crashBootId) { execAs("init", "domain_fail", [dom]); refreshSnapshot(); } return { ok: false, outcome: st.bootId === crashBootId ? "FAILED" : "REBOOTED", error: `ERR_RESPAWN_REVOKE: ${String(revErr?.message || revErr)}` }; }
      if (st.bootId !== crashBootId) return { ok: false, error: "ERR_REBOOTED: kernel rebooted before publishing respawned principal" };
      let finalSnap;
      try { finalSnap = refreshSnapshot({ notify: false, strict: true }); }
      catch (snapErr) { if (st.bootId === crashBootId && !st.kernelFaulted) { execAs("init", "domain_fail", [dom]); refreshSnapshot(); } return { ok: false, error: `ERR_RESPAWN_SNAPSHOT: ${String(snapErr?.message || snapErr)}` }; }
      if (st.kernelFaulted || st.bootId !== crashBootId) return { ok: false, error: "ERR_REBOOTED: kernel faulted or rebooted during final respawn snapshot" };
      st.principals[dom] = fin.output;
      for (const c of Object.values(finalSnap?.caps || {})) if (c.valid && c.owner === dom && ((Number(c.flags || 0) & 1) === 0) && st.defaultCapKeys.has(capIdKey(c))) st.defaultSlotIds.add(c.id);
      try { st.onStateChange?.(finalSnap); } catch {}
      return { ok: true, dom, newGen: Number(fin.output?.gen || newGen), principal: fin.output, message: `Domain ${dom} crashed, reclaimed frames, and respawned cleanly at gen=${fin.output?.gen}` };
    });
    st.crashLocks.set(dom, run.catch(() => {})); return run;
  }
  function revokeObj(oid) {
    const slot = findSlot("init", oid, OS_K); if (!slot) return { ok: false, error: `ERR_REVOKED: init has no valid K slot on ${oid}` };
    const r = execAs("init", "cap_revoke", [slot, "obj"]); if (r.ok) st.opRevokedObjs.add(oid); refreshSnapshot();
    return r.ok ? { ok: true, message: `Revoked object ${oid} (epoch bumped; all existing caps now ERR_STALE)` } : { ok: false, error: r.error };
  }
  function revokeSlot(cid) {
    const revokeBootId = st.bootId; let liveSnap;
    try { liveSnap = refreshSnapshot({ notify: false, strict: true }); } catch (e) { return { ok: false, error: `ERR_REVOKE_SNAPSHOT: ${String(e?.message || e)}` }; }
    if (st.bootId !== revokeBootId || st.kernelFaulted) return { ok: false, error: "ERR_REBOOTED: kernel state changed before slot revocation" };
    const beforeCap = liveSnap?.caps?.[cid] || null;
    if (!beforeCap) return { ok: false, error: `ERR_CAP_INSPECT: capability slot ${cid} not found in live kernel snapshot` };
    const idKey = capIdKey(beforeCap), isDef = Boolean(beforeCap.valid && ((Number(beforeCap.flags || 0) & 1) === 0) && st.defaultSlotIds.has(cid) && st.defaultCapKeys.has(idKey));
    const r = execAs("init", "cap_revoke", [cid, "slot"]);
    if (!r.ok || st.bootId !== revokeBootId || st.kernelFaulted) { refreshSnapshot(); return { ok: false, error: r.error || "ERR_REVOKE" }; }
    if (isDef) { st.defaultSlotIds.delete(cid); st.opRevokedSlots.add(idKey); }
    let afterSnap;
    try { afterSnap = refreshSnapshot({ notify: true, strict: true }); }
    catch (e) {
      if (!st.kernelFaulted && st.bootId !== revokeBootId) { try { afterSnap = refreshSnapshot({ notify: false, strict: true }); } catch (e2) { return { ok: false, error: `ERR_REVOKE_VERIFY: incomplete recovered snapshot (${String(e2?.message || e2)})` }; } }
      else return { ok: false, error: `ERR_REVOKE_VERIFY: incomplete post-revoke snapshot (${String(e?.message || e)})` };
    }
    if (st.kernelFaulted) return { ok: false, error: "ERR_KERNEL_FAULTED: kernel faulted while verifying slot revocation" };
    if (st.bootId === revokeBootId && afterSnap?.caps?.[cid]?.valid) return { ok: false, error: `ERR_REVOKE_VERIFY: revoked slot ${cid} remained valid` };
    if (st.bootId !== revokeBootId && isDef) {
      const rem = pgCoreCall("os_plan_re_revokes", { caps: afterSnap.caps || {}, revokedKeys: [idKey], dom: "" }, 131072);
      if (!rem?.ok || !Array.isArray(rem.slotIds) || rem.slotIds.length > 0) {
        return { ok: false, error: `ERR_REVOKE_VERIFY: revoked default grant ${idKey} verification failed (${rem?.error || "remained valid"})` };
      }
    }
    return { ok: true, message: `Revoked capability slot ${cid}` };
  }
  function rebootOs() {
    const nextBootId = st.bootId + 1, r = execAs("init", "reboot", [nextBootId]);
    if (!r.ok || st.kernelFaulted) return { ok: false, error: r.error || "ERR_REBOOT" };
    const targetBootId = Number(r.output?.boot_id || nextBootId);
    st.bootId = targetBootId; st.principals = r.output?.principals || {}; st.slotIndex = new Map();
    st.opRevokedObjs.clear(); st.opRevokedSlots.clear(); st.defaultSlotIds.clear(); st.ipcHistory.length = 0;
    let snap;
    try { snap = refreshSnapshot({ notify: false, strict: true }); }
    catch (snapErr) {
      if (st.kernelFaulted) return { ok: false, faulted: true, error: "ERR_KERNEL_FAULTED: kernel faulted during post-reboot snapshot" };
      if (st.bootId !== targetBootId) return { ok: false, recovered: true, bootId: st.bootId, error: "ERR_WASM_TRAP_RECOVERED: post-reboot snapshot trapped and recovered onto new boot" };
      haltKernel("reboot_faulted"); return { ok: false, faulted: true, error: `ERR_REBOOT_SNAPSHOT: ${String(snapErr?.message || snapErr)}` };
    }
    if (st.kernelFaulted || !snap) { if (!st.kernelFaulted) haltKernel("reboot_faulted"); return { ok: false, faulted: true, error: "ERR_KERNEL_FAULTED: kernel faulted during post-reboot snapshot" }; }
    if (st.bootId !== targetBootId) return { ok: false, recovered: true, bootId: st.bootId, error: "ERR_WASM_TRAP_RECOVERED: post-reboot snapshot trapped and recovered onto new boot" };
    for (const cid of Object.keys(snap?.caps || {})) st.defaultSlotIds.add(cid);
    try { st.onStateChange?.(snap); } catch {} try { st.onBootChange?.({ bootId: st.bootId, reason: "reboot" }); } catch {}
    return { ok: true, bootId: st.bootId, message: `AlienOS rebooted cleanly at boot_id=${st.bootId} (framed_ro=${st.roLatched}).` };
  }
  function restoreDefaults() {
    if (st.roLatched) return { ok: false, error: "ERR_FRAMED_READONLY: restore-defaults is disabled in framed read-only mode" };
    const snap = refreshSnapshot({ notify: false });
    if (st.opRevokedObjs.size > 0 || Object.values(snap.objects).some((o) => o.revoked_by_op)) return rebootOs();
    const plan = pgCoreCall("os_plan_restore", { defaultCaps: st.manifest.default_caps, liveCaps: snap.caps || {} }, 131072);
    if (!plan?.ok || !Array.isArray(plan.toMint)) return { ok: false, error: plan?.error || "restore_plan_failed" };
    let minted = 0, firstErr = "";
    for (const dcap of plan.toMint) {
      const parent = findSlot("init", dcap.obj, OS_G); if (!parent) continue;
      const d = execAs("init", "cap_derive", [parent, dcap.owner, dcap.rights, 0, "", dcap.prefix || ""]);
      if (d.ok) { minted++; if (typeof d.output === "string" && d.output) st.defaultSlotIds.add(d.output); st.opRevokedSlots.delete(dcap.key); }
      else if (!firstErr) firstErr = d.error || "ERR_DERIVE";
    }
    refreshSnapshot();
    if (minted === 0 && firstErr) return { ok: false, error: firstErr };
    return { ok: true, minted, message: minted > 0 ? `Restored ${minted} capability slot(s) via init.` : "All default capabilities are already valid." };
  }
  function latchRo() {
    const r = execAs("init", "latch_ro", []); if (r.ok) st.roLatched = true; refreshSnapshot();
    return r.ok ? { ok: true, message: "framed_ro latched irreversibly (sticky across reboots)." } : { ok: false, error: r.error };
  }
  return { crashDomain, revokeObj, revokeSlot, restoreDefaults, latchRo, rebootOs };
}

function createOsDemosAndShell(st, rt, vfs, life) {
  const { findSlot, execAs, refreshSnapshot } = rt;
  function runUseAfterMoveDemo() {
    const tx = findSlot("workbench", "o_ipc", OS_S), rx = findSlot("aliendw", "o_ipc", OS_V);
    if (!tx || !rx) return { ok: false, output: "ERR_REVOKED: missing o_ipc S/V slots for demo" };
    const alloc = execAs("workbench", "mem_alloc_pages", [1, "uam_demo", "ALNDW1-zero-copy-payload"]); if (!alloc.ok) return { ok: false, output: alloc.error };
    const oldH = alloc.output[0], send = execAs("workbench", "ipc_send_move", [tx, oldH, "aliendw"]); if (!send.ok) return { ok: false, output: send.error };
    const trap = execAs("workbench", "frame_read", [oldH]), recvd = execAs("aliendw", "ipc_recv", [rx]);
    const dstH = recvd.ok ? recvd.output : "", dstR = dstH ? execAs("aliendw", "frame_read", [dstH]) : { ok: false, error: "ERR_RECV" };
    if (dstH) execAs("aliendw", "ipc_release_frame", [dstH]); refreshSnapshot();
    return pgCoreCall("os_uam_report", { oldH, seq: Number(send.output || 0), trapOk: Boolean(trap.ok), trapErr: String(trap.error || ""), dstH, dstOk: Boolean(dstR.ok), dstOut: dstR.output ?? null, dstErr: String(dstR.error || "") });
  }
  function runAiSecurityDemo() {
    const aiR = findSlot("alienai", "o_db", OS_R), wb = findSlot("workbench", "o_db", OS_W | OS_G);
    const st0 = wb ? execAs("workbench", "fs_stat", [wb, "/dev/db/tx"]) : { ok: false }, rev0 = st0.ok ? Number(st0.output?.rev || 1) : 1;
    const direct = execAs("alienai", "fs_write", [aiR || "c999", "/dev/db/tx", "forged-like", st.bootId, rev0, false]);
    if (st.roLatched) { refreshSnapshot(); return pgCoreCall("os_ai_sec_report", { roLatched: true, directOk: Boolean(direct.ok), directErr: String(direct.error || "") }); }
    const d = execAs("workbench", "cap_derive", [wb, "alienai", OS_W, 1, "/dev/db/tx", "/dev/db"]), os = d.ok ? d.output : "";
    const del = os ? execAs("alienai", "cap_derive", [os, "shell", OS_W, 0, "", "/dev/db"]) : { ok: false, error: "no-slot" };
    const wrong = os ? execAs("alienai", "fs_write", [os, "/dev/db/status", "hijack", st.bootId, 1, false]) : { ok: false, error: "no-slot" };
    const okUse = os ? execAs("alienai", "fs_write", [os, "/dev/db/tx", "confirmed-like", st.bootId, rev0, false]) : { ok: false, error: "no-slot" };
    if (os && !okUse.ok) execAs("init", "cap_revoke", [os, "slot"]);
    const rep = os ? execAs("alienai", "fs_write", [os, "/dev/db/tx", "replay", st.bootId, okUse.output || rev0, false]) : { ok: false, error: "no-slot" };
    refreshSnapshot();
    return pgCoreCall("os_ai_sec_report", {
      roLatched: false, directOk: Boolean(direct.ok), directErr: String(direct.error || ""), deriveOk: Boolean(d.ok), osSlot: os, deriveErr: String(d.error || ""),
      delOk: Boolean(del.ok), delErr: String(del.error || ""), wrongOk: Boolean(wrong.ok), wrongErr: String(wrong.error || ""),
      useOk: Boolean(okUse.ok), useOut: Number(okUse.output || 0), useErr: String(okUse.error || ""), repOk: Boolean(rep.ok), repErr: String(rep.error || ""),
    });
  }
  async function execShellCommand(line) {
    const sh = pgCoreCall("os_shell", { line: String(line || ""), snap: refreshSnapshot({ notify: false }), roLatched: st.roLatched }, 131072);
    if (sh.done) return { ok: Boolean(sh.ok), output: sh.output || "" };
    const [cmd, a1, ...rest] = sh.argv || [];
    const fmt = (r, val) => pgCoreCall("os_shell_fmt", { cmd, a1: String(a1 || ""), resOk: Boolean(r?.ok), resVal: val ?? null, resErr: String(r?.error || "") });
    if (cmd === "ls") { const r = vfs.vfsList("shell", a1 || "/"); return fmt(r, r.entries); }
    if (cmd === "cat") { const r = vfs.vfsRead("shell", a1); return fmt(r, r.content); }
    if (cmd === "stat") { const r = vfs.vfsStat("shell", a1); return fmt(r, r.stat); }
    if (cmd === "write") { const s = vfs.vfsStat("shell", a1), create = !s.ok && String(s.error || "").startsWith("ERR_ENOENT"), r = vfs.vfsWrite("shell", a1, rest.join(" "), { expectedRev: create ? 0 : (s.stat?.rev ?? 0), create }); return fmt(r, r.rev); }
    if (cmd === "revoke-obj") { const r = life.revokeObj(a1); return fmt(r, r.message); }
    if (cmd === "revoke-slot") { const r = life.revokeSlot(a1); return fmt(r, r.message); }
    if (cmd === "restore-defaults") { const r = life.restoreDefaults(); return fmt(r, r.message); }
    if (cmd === "crash") { const r = st.onDomainCrashRequest ? await st.onDomainCrashRequest(a1) : await life.crashDomain(a1); return fmt(r, r?.message); }
    if (cmd === "test-uam") return runUseAfterMoveDemo();
    if (cmd === "test-ai-security") return runAiSecurityDemo();
    if (cmd === "clock") { const r = execAs("shell", "clock_ns", []); return fmt(r, r.output); }
    if (cmd === "tick") { const r = execAs("shell", "yield", [Math.max(1, parseInt(a1 || "1", 10) || 1)]); refreshSnapshot(); return fmt(r, r.output); }
    if (cmd === "latch-ro") { const r = life.latchRo(); return fmt(r, r.message); }
    if (cmd === "reboot") { const r = life.rebootOs(); return fmt(r, r.message); }
    return { ok: false, output: `ERR_CMD: unknown command '${cmd}'. Type 'help'.` };
  }
  return { runUseAfterMoveDemo, runAiSecurityDemo, execShellCommand };
}

export async function createAlienOsHost({
  osWasmBytes, framedReadOnly = false, initialFiles = {},
  onStateChange = null, onBootChange = null, onDomainCrashRequest = null, isDomainLazyIdle = null,
} = {}) {
  const osWasmMod = await compileWasmModule(osWasmBytes), HOST_FRAMED_RO = Boolean(framedReadOnly);
  const manifest = buildPlaygroundOsManifest({ framedReadOnly: HOST_FRAMED_RO, initialFiles });
  const st = {
    osWasmMod, exp: instantiateOsExports(osWasmMod), trapRecoveryCount: 0, inTrapRecovery: false, recoveryNestedTrap: false, kernelFaulted: false,
    manifest, manifestText: JSON.stringify(manifest), defaultCapKeys: new Set((manifest.default_caps || []).map(capIdKey)),
    bootId: 1, nextReqId: 1, roLatched: HOST_FRAMED_RO, principals: {}, cachedSnapshot: null, slotIndex: new Map(),
    opRevokedObjs: new Set(), opRevokedSlots: new Set(), defaultSlotIds: new Set(), ipcHistory: [], ipcLocks: new Map(), crashLocks: new Map(),
    onStateChange, onBootChange, onDomainCrashRequest,
  };
  const rt = createOsKernelRuntime(st), vfs = createOsVfsAndGates(st, rt), life = createOsLifecycleOps(st, rt), demos = createOsDemosAndShell(st, rt, vfs, life);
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
    ...vfs, ...life, ...demos, isDomainLazyIdle: (dom) => Boolean(isDomainLazyIdle?.(dom)),
  };
}
