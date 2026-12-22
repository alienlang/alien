// examples/alienpic/playground/web/playground_os_host.mjs
// Thin Wasm microkernel broker backed by Pure-Alien pg_os_core.aln (manifest, snapshot, shell).
// Drives stateful alien_os.wasm strictly via Section 10.2 ABI: os_k_boot / os_k_exec / os_k_read.

import { assertDisjointRegions, assertWasmRegion, compileWasmModule, readWasmCString } from "./playground_wasm_rt.mjs";
import { pgCoreCall } from "./playground_core_bridge.mjs";

const TE = new TextEncoder();
const TD = new TextDecoder();
const CTR_MAX = 4503599627370495;
const OS_MAX_RESIZE_BYTES = 4 * 1024 * 1024;
const CRASHABLE_DOMAINS = new Set(["aliendb", "aliendw", "alienml", "alienai", "alienpic-ui"]);

export const OS_R = 1, OS_W = 2, OS_X = 4, OS_S = 8, OS_V = 16, OS_G = 32, OS_K = 64, OS_I = 128;

const makeWasmImports = () => ({
  env: {
    alien_js_log: () => {},
    alien_js_time_ns: () => BigInt(Math.floor((typeof performance !== "undefined" ? performance.now() : Date.now()) * 1e6)),
  },
});

/** Build Section 10.4 AlienOS Boot Manifest via Pure-Alien pg_os_core.aln. */
export function buildPlaygroundOsManifest({ framedReadOnly = false, initialFiles = {} } = {}) {
  const r = pgCoreCall("os_manifest", { framedReadOnly: Boolean(framedReadOnly), initialFiles: initialFiles || {} }, 262144);
  if (!r?.ok || !r.manifest) throw new Error(r?.error || "ERR_OS_MANIFEST: failed to build AlienOS manifest");
  return r.manifest;
}

export async function createAlienOsHost({
  osWasmBytes, framedReadOnly = false, initialFiles = {},
  onStateChange = null, onBootChange = null, onDomainCrashRequest = null, isDomainLazyIdle = null,
} = {}) {
  const osWasmMod = await compileWasmModule(osWasmBytes);

  function instantiateOsExports() {
    const e = new WebAssembly.Instance(osWasmMod, makeWasmImports()).exports;
    if (typeof e.os_step_json === "function" || typeof e.os_boot_json === "function") {
      throw new Error("ERR_ABI: live AlienOS kernel must not export legacy caller-forged os_step_json / os_boot_json");
    }
    if (typeof e.os_k_boot !== "function" || typeof e.os_k_exec !== "function" || typeof e.os_k_read !== "function") {
      throw new Error("ERR_ABI: AlienOS Wasm binary missing required os_k_boot / os_k_exec / os_k_read exports");
    }
    if (!e.memory || typeof e.alien_wasm_alloc !== "function" || typeof e.alien_wasm_free !== "function") {
      throw new Error("ERR_ABI: AlienOS Wasm binary missing required memory / allocator exports");
    }
    return e;
  }

  let exp = instantiateOsExports();
  let trapRecoveryCount = 0, inTrapRecovery = false, recoveryNestedTrap = false, kernelFaulted = false;
  const HOST_FRAMED_RO = Boolean(framedReadOnly);
  const manifest = buildPlaygroundOsManifest({ framedReadOnly: HOST_FRAMED_RO, initialFiles });
  const manifestText = JSON.stringify(manifest);

  let bootId = 1, nextReqId = 1, roLatched = HOST_FRAMED_RO;
  let principals = {}, cachedSnapshot = null, slotIndex = new Map();
  const opRevokedObjs = new Set(), opRevokedSlots = new Set(), defaultSlotIds = new Set();
  const ipcHistory = [], ipcLocks = new Map(), crashLocks = new Map();
  const capIdKey = (c) => (c ? `${c.owner}|${c.obj}|${Number(c.rights || 0)}|${String(c.prefix || "")}` : "");

  function allocBytes(cur, bytes, label) {
    const n = Math.max(1, bytes.length);
    const ptr = cur.alien_wasm_alloc(n);
    assertWasmRegion(cur.memory, ptr, n, label);
    if (bytes.length > 0) new Uint8Array(cur.memory.buffer, ptr, bytes.length).set(bytes);
    return { ptr, len: bytes.length, allocLen: n };
  }

  function callOsOut(label, inBuf, invoke) {
    const cur = exp;
    const { memory, alien_wasm_alloc: alloc, alien_wasm_free: free } = cur;
    let cap = 16384;
    let outPtr = alloc(cap);
    assertWasmRegion(memory, outPtr, cap, `${label}.out`);
    if (inBuf?.ptr) assertDisjointRegions(inBuf.ptr, inBuf.allocLen, outPtr, cap, label);
    let rc = Number(invoke(cur, outPtr, cap));
    if (rc <= -17) {
      const nextCap = -rc - 1;
      if (!Number.isSafeInteger(nextCap) || nextCap <= cap || nextCap > OS_MAX_RESIZE_BYTES) {
        throw new Error(`ERR_${label.toUpperCase()}: invalid resize cap=${nextCap}`);
      }
      free(outPtr, cap);
      cap = nextCap;
      outPtr = alloc(cap);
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
    free(outPtr, cap);
    if (inBuf?.ptr) free(inBuf.ptr, inBuf.allocLen);
    return parsed;
  }

  function callOsBoot(bId, flags, manStr) {
    const b = TE.encode(manStr);
    const inBuf = b.length > 0 ? allocBytes(exp, b, "os.boot.in") : { ptr: 0, len: 0, allocLen: 0 };
    return callOsOut("boot", inBuf, (cur, op, cap) => cur.os_k_boot(BigInt(bId), BigInt(flags), inBuf.ptr, BigInt(inBuf.len), op, BigInt(cap)));
  }

  const callOsRead = (reqId) => callOsOut("read", null, (cur, op, cap) => cur.os_k_read(BigInt(reqId), op, BigInt(cap)));

  function haltKernel(reason) {
    exp = null; kernelFaulted = true; principals = {}; slotIndex = new Map();
    defaultSlotIds.clear(); cachedSnapshot = null;
    try { onBootChange?.({ bootId, reason, faulted: true }); } catch { /* ignore */ }
  }

  function recoverFromTrap(reason) {
    if (inTrapRecovery) {
      recoveryNestedTrap = true;
      return { ok: false, recovered: false, faulted: true, bootId, error: `ERR_WASM_TRAP_NESTED: ${reason}`, effects: [] };
    }
    inTrapRecovery = true;
    recoveryNestedTrap = false;
    try {
      exp = null; exp = instantiateOsExports();
      trapRecoveryCount++; bootId++;
      const deferLatch = roLatched && (opRevokedObjs.size > 0 || opRevokedSlots.size > 0);
      const booted = callOsBoot(bootId, (roLatched && !deferLatch) ? 1 : 0, manifestText);
      if (!booted.ok) throw new Error(`ERR_TRAP_RECOVERY: AlienOS kernel failed re-boot: ${booted.error || reason}`);
      bootId = Number(booted.boot_id || bootId);
      principals = booted.principals || {};
      slotIndex = new Map(); cachedSnapshot = null; defaultSlotIds.clear(); ipcHistory.length = 0;
      const recSnap = refreshSnapshot({ notify: false, strict: true });
      for (const cid of Object.keys(recSnap?.caps || {})) defaultSlotIds.add(cid);
      if (recoveryNestedTrap) throw new Error(`snapshot trapped during recovery (${reason})`);
      for (const obj of [...opRevokedObjs]) {
        const slot = findSlot("init", obj, OS_K);
        if (!slot) throw new Error(`missing init revoke slot to re-revoke ${obj}`);
        const rv = execAs("init", "cap_revoke", [slot, "obj"]);
        if (!rv.ok || recoveryNestedTrap) throw new Error(`re-revoke ${obj} failed during recovery: ${rv.error || "trapped"}`);
      }
      if (opRevokedSlots.size > 0) {
        const snapNow = refreshSnapshot({ notify: false, strict: true });
        if (recoveryNestedTrap) throw new Error("pre-slot-revoke snapshot trapped during recovery");
        for (const key of [...opRevokedSlots]) {
          for (const mc of Object.values(snapNow.caps || {}).filter((c) => c.valid && capIdKey(c) === key)) {
            const rv = execAs("init", "cap_revoke", [mc.id, "slot"]);
            if (!rv.ok || recoveryNestedTrap) throw new Error(`re-revoke slot ${key} (${mc.id}) failed: ${rv.error || "trapped"}`);
          }
        }
        const vSnap = refreshSnapshot({ notify: false, strict: true });
        if (recoveryNestedTrap) throw new Error("post-slot-revoke verification snapshot trapped");
        for (const key of [...opRevokedSlots]) {
          if (Object.values(vSnap.caps || {}).some((c) => c.valid && capIdKey(c) === key)) {
            throw new Error(`revoked durable slot ${key} remained valid after trap recovery`);
          }
        }
      }
      if (deferLatch) {
        const lr = execAs("init", "latch_ro", []);
        if (!lr.ok || recoveryNestedTrap) throw new Error(`re-latch framed_ro failed: ${lr.error || "trapped"}`);
      }
      const finalSnap = refreshSnapshot({ notify: false, strict: true });
      if (recoveryNestedTrap) throw new Error("post-recovery snapshot trapped");
      kernelFaulted = false;
      try { onStateChange?.(finalSnap); } catch { /* ignore */ }
      try { onBootChange?.({ bootId, reason: "trap_recovery" }); } catch { /* ignore */ }
      return { ok: false, recovered: true, faulted: false, bootId, error: `ERR_WASM_TRAP_RECOVERED: ${reason}`, effects: [] };
    } catch (recErr) {
      haltKernel("trap_recovery_failed");
      return { ok: false, recovered: false, faulted: true, bootId, error: `ERR_WASM_TRAP_RECOVERY_FAILED: ${String(recErr?.message || recErr)}`, effects: [] };
    } finally {
      inTrapRecovery = false;
    }
  }

  function execRaw(principalObj, op, args = []) {
    if (kernelFaulted || !exp) return { ok: false, recovered: false, faulted: true, error: "ERR_KERNEL_FAULTED: AlienOS kernel halted after failed trap recovery", effects: [] };
    if (nextReqId > CTR_MAX) return { ok: false, error: "ERR_LIMIT: req_id counter exhausted", effects: [] };
    const reqId = nextReqId++;
    const cur = exp;
    try {
      const inBuf = allocBytes(cur, TE.encode(JSON.stringify({ req_id: reqId, principal: principalObj, op, args })), "os.exec.in");
      const rc = Number(cur.os_k_exec(inBuf.ptr, BigInt(inBuf.len)));
      if (inBuf.ptr) cur.alien_wasm_free(inBuf.ptr, inBuf.allocLen);
      return rc < 0 ? { ok: false, preCommit: true, rc, error: `ERR_PRECOMMIT(${rc})`, effects: [] } : callOsRead(reqId);
    } catch (err) {
      return recoverFromTrap(String(err?.message || err));
    }
  }

  function execAs(dom, op, args = []) {
    if (kernelFaulted || !exp) return { ok: false, recovered: false, faulted: true, error: "ERR_KERNEL_FAULTED: AlienOS kernel halted after failed trap recovery", effects: [] };
    const p = principals[dom];
    return p ? execRaw(p, op, args) : { ok: false, error: `ERR_PRINCIPAL: unknown domain ${dom}`, effects: [] };
  }

  function findSlot(dom, obj, reqRights = 0) {
    for (const c of slotIndex.get(`${dom}:${obj}`) || []) {
      if (c.valid && Number(c.flags || 0) === 0 && ((Number(c.rights || 0) & reqRights) === reqRights)) return c.id;
    }
    return "";
  }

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
    const snapBootId = bootId;
    if (!findSlot("init", "o_sysinfo", OS_R) || !findSlot("kernel", "o_sysinfo", OS_R)) {
      for (let i = 1; i <= 40; i++) {
        const cid = `c${i}`;
        for (const d of ["init", "kernel"]) {
          if (!findSlot(d, "o_sysinfo", OS_R)) {
            const r = execAs(d, "cap_inspect", [cid]);
            if (r.ok && r.output?.obj === "o_sysinfo" && r.output?.valid) {
              slotIndex.set(`${d}:o_sysinfo`, [{ id: cid, owner: d, obj: "o_sysinfo", rights: r.output.rights, flags: 0, valid: true }]);
            }
          }
        }
        if (findSlot("init", "o_sysinfo", OS_R) && findSlot("kernel", "o_sysinfo", OS_R)) break;
      }
    }
    const [domRes, objRes, capRes, frRes, vfsRes, audRes] = ["domains", "objects", "caps", "frames", "vfs", "audit"].map(drainTable);
    const clkRes = execAs("init", "clock_ns", []);
    if (strict && (!domRes.ok || !objRes.ok || !capRes.ok || !frRes.ok || !vfsRes.ok || !audRes.ok || !clkRes.ok || bootId !== snapBootId || kernelFaulted)) {
      throw new Error(`ERR_SNAPSHOT_INCOMPLETE: ${domRes.error || objRes.error || capRes.error || frRes.error || vfsRes.error || audRes.error || clkRes.error || "boot changed"}`);
    }
    if (bootId !== snapBootId || kernelFaulted) {
      return cachedSnapshot || { boot_id: bootId, tick: 0, framed_ro: roLatched, domains: {}, objects: {}, caps: {}, frames: {}, vfs_files: [], vfs_redacted: true, ipc: [], audit: [] };
    }
    const nextIdx = new Map();
    for (const c of capRes.rows) {
      const k = `${c.owner}:${c.obj}`;
      if (!nextIdx.has(k)) nextIdx.set(k, []);
      nextIdx.get(k).push(c);
    }
    slotIndex = nextIdx;
    const shellVfsSlot = findSlot("shell", "o_vfs", OS_R);
    const sv = shellVfsSlot ? execAs("shell", "cap_inspect", [shellVfsSlot]) : { ok: false };
    const vfsRedacted = !(sv.ok && sv.output?.valid && ((sv.output?.rights || 0) & OS_R));
    const snapRes = pgCoreCall("os_snapshot", {
      bootId, tick: clkRes.ok ? Math.floor(Number(clkRes.output || 0) / 1000000) : 1,
      roLatched, vfsRedacted, domRows: domRes.rows, objRows: objRes.rows, capRows: capRes.rows,
      frRows: frRes.rows, vfsRows: vfsRes.rows, audRows: audRes.rows, ipcHist: ipcHistory,
      opRevokedObjs: [...opRevokedObjs],
    }, 262144);
    if (!snapRes?.ok || !snapRes.snapshot) {
      if (strict) throw new Error(snapRes?.error || "ERR_OS_SNAPSHOT: failed to build AlienOS snapshot");
      return cachedSnapshot;
    }
    cachedSnapshot = snapRes.snapshot;
    if (notify) onStateChange?.(cachedSnapshot);
    return cachedSnapshot;
  }

  const bootResp = callOsBoot(bootId, HOST_FRAMED_RO ? 1 : 0, manifestText);
  if (!bootResp?.ok) throw new Error(`ERR_BOOT: ${bootResp?.error || "AlienOS boot failed"}`);
  principals = bootResp.principals || {};
  try {
    const s0 = refreshSnapshot({ notify: false, strict: true });
    for (const cid of Object.keys(s0?.caps || {})) defaultSlotIds.add(cid);
  } catch {
    if (!kernelFaulted && bootId > 1 && cachedSnapshot) {
      defaultSlotIds.clear();
      for (const cid of Object.keys(cachedSnapshot.caps || {})) defaultSlotIds.add(cid);
    } else {
      exp = null; kernelFaulted = true; principals = {}; slotIndex = new Map(); defaultSlotIds.clear(); cachedSnapshot = null;
    }
  }

  const resolveDom = (dom) => (dom === undefined ? "workbench" : (typeof dom === "string" && dom.length > 0 && Object.prototype.hasOwnProperty.call(principals, dom) ? dom : ""));
  function gateRead(dom, objId, path) {
    const d = resolveDom(dom);
    if (!d) return { ok: false, error: `ERR_UNKNOWN_DOMAIN: ${dom}` };
    const slot = findSlot(d, objId, OS_R);
    if (!slot) return { ok: false, error: `ERR_REVOKED: ${d} has no valid R slot on ${objId}` };
    const r = execAs(d, "fs_read", [slot, path]);
    return r.ok ? { ok: true, output: r.output } : { ok: false, error: r.error || "ERR_CAP_DENIED" };
  }
  function gateWrite(dom, objId, path, payload) {
    const d = resolveDom(dom);
    if (!d) return { ok: false, error: `ERR_UNKNOWN_DOMAIN: ${dom}` };
    const slot = findSlot(d, objId, OS_W);
    if (!slot) return { ok: false, error: `ERR_REVOKED: ${d} has no valid W slot on ${objId}` };
    const st = execAs(d, "fs_stat", [slot, path]);
    if (!st.ok) return { ok: false, error: st.error || "ERR_STAT" };
    const w = execAs(d, "fs_write", [slot, path, String(payload || "ok").slice(0, 256), bootId, Number(st.output?.rev || 1), false]);
    if (w.ok) refreshSnapshot();
    return w.ok ? { ok: true, rev: w.output } : { ok: false, error: w.error || "ERR_CAP_DENIED" };
  }

  function authorizeOneShot(objId, prefix, targetPath, payload) {
    const parent = findSlot("workbench", objId, OS_W | OS_G);
    if (!parent) return { ok: false, error: `ERR_REVOKED: workbench lacks ${objId} WG slot` };
    const derived = execAs("workbench", "cap_derive", [parent, "alienai", OS_W, 1, targetPath, prefix]);
    if (!derived.ok) return { ok: false, error: derived.error || "ERR_DERIVE" };
    const oneShotSlot = derived.output;
    const st = execAs("workbench", "fs_stat", [parent, targetPath]);
    if (!st.ok) { execAs("init", "cap_revoke", [oneShotSlot, "slot"]); refreshSnapshot(); return { ok: false, error: st.error || "ERR_STAT" }; }
    const consumed = execAs("alienai", "fs_write", [oneShotSlot, targetPath, payload, bootId, Number(st.output?.rev || 1), false]);
    if (!consumed.ok) { execAs("init", "cap_revoke", [oneShotSlot, "slot"]); refreshSnapshot(); return { ok: false, error: consumed.error || "ERR_CONSUME", oneShotSlot }; }
    refreshSnapshot();
    return { ok: true, oneShotSlot, rev: consumed.output };
  }

  const vfsRead = (dom, path) => {
    const slot = findSlot(dom, "o_vfs", OS_R);
    if (!slot) return { ok: false, error: `ERR_REVOKED: ${dom} has no valid o_vfs R slot` };
    const r = execAs(dom, "fs_read", [slot, path]);
    return r.ok ? { ok: true, content: r.output } : { ok: false, error: r.error };
  };
  const vfsStat = (dom, path) => {
    const slot = findSlot(dom, "o_vfs", OS_R) || findSlot(dom, "o_vfs", OS_W);
    if (!slot) return { ok: false, error: `ERR_REVOKED: ${dom} has no valid o_vfs slot` };
    const r = execAs(dom, "fs_stat", [slot, path]);
    return r.ok ? { ok: true, stat: r.output } : { ok: false, error: r.error };
  };
  const vfsList = (dom, dir = "/") => {
    const slot = findSlot(dom, "o_vfs", OS_R);
    if (!slot) return { ok: false, error: `ERR_REVOKED: ${dom} has no valid o_vfs R slot` };
    const r = execAs(dom, "fs_list", [slot, dir]);
    return r.ok ? { ok: true, entries: r.output } : { ok: false, error: r.error };
  };
  function vfsWrite(dom, path, content, { expectedRev = null, create = false, useBootId = null } = {}) {
    const slot = findSlot(dom, "o_vfs", OS_W);
    if (!slot) return { ok: false, error: `ERR_REVOKED: ${dom} has no valid o_vfs W slot` };
    let rev = expectedRev;
    if (rev === null && !create) {
      const st = execAs(dom, "fs_stat", [slot, path]);
      if (!st.ok) return { ok: false, error: st.error };
      rev = Number(st.output?.rev || 1);
    }
    const r = execAs(dom, "fs_write", [slot, path, String(content), useBootId ?? bootId, Number(rev ?? 0), Boolean(create)]);
    if (r.ok) refreshSnapshot();
    return r.ok ? { ok: true, rev: r.output } : { ok: false, error: r.error };
  }

  function transferLinearBuffer({ src = "workbench", dst, label = "pack", byteLen = 0, onDetachPost, onRelease, onDiscard = null }) {
    const run = (ipcLocks.get(dst) || Promise.resolve()).then(async () => {
      const txSlot = findSlot(src, "o_ipc", OS_S), rxSlot = findSlot(dst, "o_ipc", OS_V);
      if (!txSlot) throw new Error(`ERR_REVOKED: ${src} lacks o_ipc S slot`);
      if (!rxSlot) throw new Error(`ERR_REVOKED: ${dst} lacks o_ipc V slot`);
      const cleanLbl = pgCoreCall("os_sanitize_label", { label }).label;
      const allocRes = execAs(src, "mem_alloc_pages", [1, cleanLbl, `bytes=${byteLen}`]);
      if (!allocRes.ok) throw new Error(allocRes.error || "ERR_ALLOC");
      const srcHandle = allocRes.output[0], expectedFid = srcHandle.split("@")[0];
      const resv = execAs(src, "ipc_reserve_move", [txSlot, srcHandle, dst]);
      if (!resv.ok) { execAs(src, "mem_unmap", [srcHandle]); throw new Error(resv.error || "ERR_RESERVE"); }
      const xferId = resv.output, xferBootId = bootId;
      try {
        await onDetachPost(xferId, srcHandle);
      } catch (postErr) {
        if (bootId === xferBootId) {
          const ab = execAs(src, "ipc_abort_move", [xferId]);
          if (ab.ok && typeof ab.output === "string") execAs(src, "mem_unmap", [ab.output]);
          refreshSnapshot();
        }
        try { await onDiscard?.(xferId); } catch { /* ignore */ }
        throw postErr;
      }
      if (bootId !== xferBootId) { try { await onDiscard?.(xferId); } catch {} throw new Error("ERR_REBOOTED: kernel rebooted during IPC staging"); }
      const commit = execAs(src, "ipc_commit_detach", [xferId]);
      if (!commit.ok || commit.output?.outcome !== "committed") {
        try { await onDiscard?.(xferId); } catch {}
        refreshSnapshot();
        throw new Error(commit.output?.error || commit.error || "ERR_QUARANTINED");
      }
      ipcHistory.push({ seq: commit.output.seq, src, dst, chan: "o_ipc", frame: expectedFid, bytes: byteLen || 4096 });
      if (ipcHistory.length > 64) ipcHistory.shift();
      const curRx = findSlot(dst, "o_ipc", OS_V);
      const recvd = curRx ? execAs(dst, "ipc_recv", [curRx]) : { ok: false, error: "ERR_REVOKED" };
      const dstHandle = recvd.ok && typeof recvd.output === "string" ? recvd.output : null;
      if (!dstHandle || dstHandle.split("@")[0] !== expectedFid) {
        if (dstHandle) execAs(dst, "ipc_release_frame", [dstHandle]);
        try { await onDiscard?.(xferId); } catch {}
        refreshSnapshot();
        throw new Error(recvd.error || `ERR_RECV: failed to receive frame ${expectedFid}`);
      }
      try {
        return { ok: true, seq: commit.output.seq, srcHandle, dstHandle, result: await onRelease(xferId, dstHandle) };
      } finally {
        if (bootId === xferBootId) { execAs(dst, "ipc_release_frame", [dstHandle]); refreshSnapshot(); }
      }
    });
    ipcLocks.set(dst, run.catch(() => {}));
    return run;
  }

  async function crashDomain(dom, hostRespawnFn = null) {
    if (!CRASHABLE_DOMAINS.has(dom)) return { ok: false, error: `ERR_NOT_CRASHABLE: ${dom} is a protected core domain` };
    const run = (crashLocks.get(dom) || Promise.resolve()).then(async () => {
      const crashBootId = bootId;
      const begin = execAs("init", "domain_begin_crash", [dom]);
      if (!begin.ok) { refreshSnapshot(); return { ok: false, error: begin.error || "ERR_CRASH" }; }
      const newGen = Number(refreshSnapshot().domains?.[dom]?.domain_gen || (Number(principals[dom]?.gen || 1) + 1));
      if (begin.output?.outcome === "FAILED") return { ok: false, outcome: "FAILED", error: `Domain ${dom} transitioned to FAILED` };
      const runPhase = async (phase) => {
        if (!hostRespawnFn) return null;
        try { await hostRespawnFn({ phase, dom, newGen }); return null; }
        catch (e) {
          if (bootId !== crashBootId) return { ok: false, error: `ERR_REBOOTED: kernel rebooted during ${phase} callback` };
          execAs("init", "domain_fail", [dom]); refreshSnapshot();
          return { ok: false, outcome: "FAILED", error: String(e?.message || e) };
        }
      };
      const e1 = await runPhase("crash");
      if (e1) return e1;
      if (bootId !== crashBootId) return { ok: false, error: "ERR_REBOOTED: kernel rebooted before recovery" };
      const rec = execAs("init", "domain_begin_recovery", [dom]);
      refreshSnapshot();
      if (!rec.ok) return { ok: false, error: rec.error || "ERR_RECOVERY" };
      if (rec.output?.outcome === "FAILED") return { ok: false, outcome: "FAILED", error: `Domain ${dom} exhausted restart budget -> FAILED` };
      const e2 = await runPhase("recover");
      if (e2) return e2;
      if (bootId !== crashBootId) return { ok: false, error: "ERR_REBOOTED: kernel rebooted before finish_respawn" };
      const fin = execAs("init", "domain_finish_respawn", [dom]);
      if (!fin.ok) { refreshSnapshot(); return { ok: false, error: fin.error || "ERR_RESPAWN" }; }
      if (bootId !== crashBootId) return { ok: false, error: "ERR_REBOOTED: kernel rebooted during domain_finish_respawn" };
      if (opRevokedSlots.size > 0) {
        try {
          const ps = refreshSnapshot({ notify: false, strict: true });
          if (bootId !== crashBootId) throw new Error("kernel rebooted during post-respawn snapshot");
          for (const c of Object.values(ps.caps || {})) {
            if (c.valid && c.owner === dom && opRevokedSlots.has(capIdKey(c))) {
              const rv = execAs("init", "cap_revoke", [c.id, "slot"]);
              if (!rv.ok || bootId !== crashBootId) throw new Error(`re-revoke ${c.id} failed: ${rv.error || "ERR_REVOKE"}`);
            }
          }
          const vs = refreshSnapshot({ notify: false, strict: true });
          if (bootId !== crashBootId) throw new Error("kernel rebooted during post-respawn verification");
          if (Object.values(vs.caps || {}).some((c) => c.valid && c.owner === dom && opRevokedSlots.has(capIdKey(c)))) {
            throw new Error(`revoked slot remained valid on ${dom} after respawn`);
          }
        } catch (revErr) {
          if (bootId === crashBootId) { execAs("init", "domain_fail", [dom]); refreshSnapshot(); }
          return { ok: false, outcome: bootId === crashBootId ? "FAILED" : "REBOOTED", error: `ERR_RESPAWN_REVOKE: ${String(revErr?.message || revErr)}` };
        }
      }
      if (bootId !== crashBootId) return { ok: false, error: "ERR_REBOOTED: kernel rebooted before publishing respawned principal" };
      let finalSnap;
      try { finalSnap = refreshSnapshot({ notify: false, strict: true }); }
      catch (snapErr) {
        if (bootId === crashBootId && !kernelFaulted) { execAs("init", "domain_fail", [dom]); refreshSnapshot(); }
        return { ok: false, error: `ERR_RESPAWN_SNAPSHOT: ${String(snapErr?.message || snapErr)}` };
      }
      if (kernelFaulted || bootId !== crashBootId) return { ok: false, error: "ERR_REBOOTED: kernel faulted or rebooted during final respawn snapshot" };
      principals[dom] = fin.output;
      for (const c of Object.values(finalSnap?.caps || {})) {
        if (c.valid && c.owner === dom && ((Number(c.flags || 0) & 1) === 0) && manifest.default_caps.some((d) => capIdKey(d) === capIdKey(c))) {
          defaultSlotIds.add(c.id);
        }
      }
      try { onStateChange?.(finalSnap); } catch { /* ignore */ }
      return { ok: true, dom, newGen: Number(fin.output?.gen || newGen), principal: fin.output, message: `Domain ${dom} crashed, reclaimed frames, and respawned cleanly at gen=${fin.output?.gen}` };
    });
    crashLocks.set(dom, run.catch(() => {}));
    return run;
  }

  function revokeObj(oid) {
    const slot = findSlot("init", oid, OS_K);
    if (!slot) return { ok: false, error: `ERR_REVOKED: init has no valid K slot on ${oid}` };
    const r = execAs("init", "cap_revoke", [slot, "obj"]);
    if (r.ok) opRevokedObjs.add(oid);
    refreshSnapshot();
    return r.ok ? { ok: true, message: `Revoked object ${oid} (epoch bumped; all existing caps now ERR_STALE)` } : { ok: false, error: r.error };
  }

  function revokeSlot(cid) {
    const revokeBootId = bootId;
    let liveSnap;
    try { liveSnap = refreshSnapshot({ notify: false, strict: true }); }
    catch (e) { return { ok: false, error: `ERR_REVOKE_SNAPSHOT: ${String(e?.message || e)}` }; }
    if (bootId !== revokeBootId || kernelFaulted) return { ok: false, error: "ERR_REBOOTED: kernel state changed before slot revocation" };
    const beforeCap = liveSnap?.caps?.[cid] || null;
    if (!beforeCap) return { ok: false, error: `ERR_CAP_INSPECT: capability slot ${cid} not found in live kernel snapshot` };
    const idKey = capIdKey(beforeCap);
    const isDef = Boolean(beforeCap.valid && ((Number(beforeCap.flags || 0) & 1) === 0) && defaultSlotIds.has(cid) && manifest.default_caps.some((d) => capIdKey(d) === idKey));
    const r = execAs("init", "cap_revoke", [cid, "slot"]);
    if (!r.ok || bootId !== revokeBootId || kernelFaulted) { refreshSnapshot(); return { ok: false, error: r.error || "ERR_REVOKE" }; }
    let recorded = false;
    if (isDef) { defaultSlotIds.delete(cid); opRevokedSlots.add(idKey); recorded = true; }
    let afterSnap;
    try { afterSnap = refreshSnapshot({ notify: true, strict: true }); }
    catch (e) {
      if (!kernelFaulted && bootId !== revokeBootId) {
        try { afterSnap = refreshSnapshot({ notify: false, strict: true }); }
        catch (e2) { return { ok: false, error: `ERR_REVOKE_VERIFY: incomplete recovered snapshot (${String(e2?.message || e2)})` }; }
      } else return { ok: false, error: `ERR_REVOKE_VERIFY: incomplete post-revoke snapshot (${String(e?.message || e)})` };
    }
    if (kernelFaulted) return { ok: false, error: "ERR_KERNEL_FAULTED: kernel faulted while verifying slot revocation" };
    if (bootId === revokeBootId && afterSnap?.caps?.[cid]?.valid) return { ok: false, error: `ERR_REVOKE_VERIFY: revoked slot ${cid} remained valid` };
    if (bootId !== revokeBootId && recorded && Object.values(afterSnap.caps || {}).some((c) => c.valid && capIdKey(c) === idKey)) {
      return { ok: false, error: `ERR_REVOKE_VERIFY: revoked default grant ${idKey} remained valid` };
    }
    return { ok: true, message: `Revoked capability slot ${cid}` };
  }

  function restoreDefaults() {
    if (roLatched) return { ok: false, error: "ERR_FRAMED_READONLY: restore-defaults is disabled in framed read-only mode" };
    const snap = refreshSnapshot({ notify: false });
    if (opRevokedObjs.size > 0 || Object.values(snap.objects).some((o) => o.revoked_by_op)) return rebootOs();
    let minted = 0, firstErr = "";
    for (const dcap of manifest.default_caps) {
      if (dcap.owner === "init" || dcap.owner === "kernel" || findSlot(dcap.owner, dcap.obj, dcap.rights)) continue;
      const parent = findSlot("init", dcap.obj, OS_G);
      if (!parent) continue;
      const d = execAs("init", "cap_derive", [parent, dcap.owner, dcap.rights, 0, "", dcap.prefix || ""]);
      if (d.ok) { minted++; if (typeof d.output === "string" && d.output) defaultSlotIds.add(d.output); opRevokedSlots.delete(capIdKey(dcap)); }
      else if (!firstErr) firstErr = d.error || "ERR_DERIVE";
    }
    refreshSnapshot();
    if (minted === 0 && firstErr) return { ok: false, error: firstErr };
    return { ok: true, minted, message: minted > 0 ? `Restored ${minted} capability slot(s) via init.` : "All default capabilities are already valid." };
  }

  function latchRo() {
    const r = execAs("init", "latch_ro", []);
    if (r.ok) roLatched = true;
    refreshSnapshot();
    return r.ok ? { ok: true, message: "framed_ro latched irreversibly (sticky across reboots)." } : { ok: false, error: r.error };
  }

  function rebootOs() {
    const nextBootId = bootId + 1;
    const r = execAs("init", "reboot", [nextBootId]);
    if (!r.ok || kernelFaulted) return { ok: false, error: r.error || "ERR_REBOOT" };
    const targetBootId = Number(r.output?.boot_id || nextBootId);
    bootId = targetBootId; principals = r.output?.principals || {}; slotIndex = new Map();
    opRevokedObjs.clear(); opRevokedSlots.clear(); defaultSlotIds.clear(); ipcHistory.length = 0;
    let snap;
    try { snap = refreshSnapshot({ notify: false, strict: true }); }
    catch (snapErr) {
      if (kernelFaulted) return { ok: false, faulted: true, error: "ERR_KERNEL_FAULTED: kernel faulted during post-reboot snapshot" };
      if (bootId !== targetBootId) return { ok: false, recovered: true, bootId, error: "ERR_WASM_TRAP_RECOVERED: post-reboot snapshot trapped and recovered onto new boot" };
      haltKernel("reboot_faulted");
      return { ok: false, faulted: true, error: `ERR_REBOOT_SNAPSHOT: ${String(snapErr?.message || snapErr)}` };
    }
    if (kernelFaulted || !snap) {
      if (!kernelFaulted) haltKernel("reboot_faulted");
      return { ok: false, faulted: true, error: "ERR_KERNEL_FAULTED: kernel faulted during post-reboot snapshot" };
    }
    if (bootId !== targetBootId) return { ok: false, recovered: true, bootId, error: "ERR_WASM_TRAP_RECOVERED: post-reboot snapshot trapped and recovered onto new boot" };
    for (const cid of Object.keys(snap?.caps || {})) defaultSlotIds.add(cid);
    try { onStateChange?.(snap); } catch { /* ignore */ }
    try { onBootChange?.({ bootId, reason: "reboot" }); } catch { /* ignore */ }
    return { ok: true, bootId, message: `AlienOS rebooted cleanly at boot_id=${bootId} (framed_ro=${roLatched}).` };
  }

  function runUseAfterMoveDemo() {
    const tx = findSlot("workbench", "o_ipc", OS_S), rx = findSlot("aliendw", "o_ipc", OS_V);
    if (!tx || !rx) return { ok: false, output: "ERR_REVOKED: missing o_ipc S/V slots for demo" };
    const alloc = execAs("workbench", "mem_alloc_pages", [1, "uam_demo", "ALNDW1-zero-copy-payload"]);
    if (!alloc.ok) return { ok: false, output: alloc.error };
    const oldH = alloc.output[0], send = execAs("workbench", "ipc_send_move", [tx, oldH, "aliendw"]);
    if (!send.ok) return { ok: false, output: send.error };
    const trap = execAs("workbench", "frame_read", [oldH]), recvd = execAs("aliendw", "ipc_recv", [rx]);
    const dstH = recvd.ok ? recvd.output : "", dstR = dstH ? execAs("aliendw", "frame_read", [dstH]) : { ok: false, error: "ERR_RECV" };
    if (dstH) execAs("aliendw", "ipc_release_frame", [dstH]);
    refreshSnapshot();
    const lines = [
      `1. workbench alloc -> ${oldH}`, `2. ipc_send_move workbench -> aliendw (seq=${send.output})`,
      `3. sender read(${oldH}) -> ${trap.ok ? "UNEXPECTED OK" : `TRAP ${trap.error}`}`,
      `4. receiver recv -> ${dstH}, read -> ${dstR.ok ? JSON.stringify(dstR.output) : dstR.error}`,
    ];
    return { ok: !trap.ok && dstR.ok && String(trap.error || "").startsWith("ERR_MOVED"), output: lines.join("\n") };
  }

  function runAiSecurityDemo() {
    const aiR = findSlot("alienai", "o_db", OS_R), wb = findSlot("workbench", "o_db", OS_W | OS_G);
    const st0 = wb ? execAs("workbench", "fs_stat", [wb, "/dev/db/tx"]) : { ok: false };
    const rev0 = st0.ok ? Number(st0.output?.rev || 1) : 1;
    const direct = execAs("alienai", "fs_write", [aiR || "c999", "/dev/db/tx", "forged-like", bootId, rev0, false]);
    const lines = [`1. alienai direct write /dev/db/tx -> ${direct.ok ? "UNEXPECTED OK" : `DENIED (${direct.error})`}`];
    if (roLatched) { lines.push("2. framed_ro latched -> one-shot write refused (ERR_RO)."); refreshSnapshot(); return { ok: !direct.ok, output: lines.join("\n") }; }
    const d = execAs("workbench", "cap_derive", [wb, "alienai", OS_W, 1, "/dev/db/tx", "/dev/db"]);
    const os = d.ok ? d.output : "";
    const del = os ? execAs("alienai", "cap_derive", [os, "shell", OS_W, 0, "", "/dev/db"]) : { ok: false, error: "no-slot" };
    const wrong = os ? execAs("alienai", "fs_write", [os, "/dev/db/status", "hijack", bootId, 1, false]) : { ok: false, error: "no-slot" };
    const okUse = os ? execAs("alienai", "fs_write", [os, "/dev/db/tx", "confirmed-like", bootId, rev0, false]) : { ok: false, error: "no-slot" };
    if (os && !okUse.ok) execAs("init", "cap_revoke", [os, "slot"]);
    const rep = os ? execAs("alienai", "fs_write", [os, "/dev/db/tx", "replay", bootId, okUse.output || rev0, false]) : { ok: false, error: "no-slot" };
    lines.push(
      `2. workbench cap_derive ONESHOT -> ${d.ok ? os : d.error}`,
      `3. alienai delegate(${os}) -> ${del.ok ? "UNEXPECTED OK" : `DENIED (${del.error})`}`,
      `4. alienai write wrong path /dev/db/status -> ${wrong.ok ? "UNEXPECTED OK" : `DENIED (${wrong.error})`}`,
      `5. alienai authorized consume(${os}) -> ${okUse.ok ? `OK (rev=${okUse.output})` : okUse.error}`,
      `6. alienai replay(${os}) -> ${rep.ok ? "UNEXPECTED OK" : `DENIED (${rep.error})`}`,
    );
    refreshSnapshot();
    return { ok: !direct.ok && d.ok && !del.ok && !wrong.ok && okUse.ok && !rep.ok, output: lines.join("\n") };
  }

  async function execShellCommand(line) {
    const snap = refreshSnapshot({ notify: false });
    const sh = pgCoreCall("os_shell", { line: String(line || ""), snap, roLatched }, 131072);
    if (sh.done) return { ok: Boolean(sh.ok), output: sh.output || "" };
    const [cmd, a1, ...rest] = sh.argv || [];
    if (cmd === "ls") { const r = vfsList("shell", a1 || "/"); return r.ok ? { ok: true, output: (r.entries || []).join("  ") } : { ok: false, output: r.error }; }
    if (cmd === "cat") { const r = vfsRead("shell", a1); return r.ok ? { ok: true, output: r.content } : { ok: false, output: r.error }; }
    if (cmd === "stat") { const r = vfsStat("shell", a1); return r.ok ? { ok: true, output: `rev=${r.stat.rev} size=${r.stat.size}` } : { ok: false, output: r.error }; }
    if (cmd === "write") {
      const st = vfsStat("shell", a1), create = !st.ok && String(st.error || "").startsWith("ERR_ENOENT");
      const r = vfsWrite("shell", a1, rest.join(" "), { expectedRev: create ? 0 : (st.stat?.rev ?? 0), create });
      return r.ok ? { ok: true, output: `OK: wrote ${a1} (rev=${r.rev})` } : { ok: false, output: r.error };
    }
    if (cmd === "revoke-obj") { const r = revokeObj(a1); return { ok: r.ok, output: r.ok ? r.message : r.error }; }
    if (cmd === "revoke-slot") { const r = revokeSlot(a1); return { ok: r.ok, output: r.ok ? r.message : r.error }; }
    if (cmd === "restore-defaults") { const r = restoreDefaults(); return { ok: r.ok, output: r.ok ? r.message : r.error }; }
    if (cmd === "crash") {
      const r = onDomainCrashRequest ? await onDomainCrashRequest(a1) : await crashDomain(a1);
      return { ok: Boolean(r?.ok), output: r?.ok ? (r.message || `Respawned ${a1}`) : (r?.error || "ERR_CRASH") };
    }
    if (cmd === "test-uam") return runUseAfterMoveDemo();
    if (cmd === "test-ai-security") return runAiSecurityDemo();
    if (cmd === "clock") { const r = execAs("shell", "clock_ns", []); return r.ok ? { ok: true, output: `clock_ns=${r.output} (tick=${Math.floor(Number(r.output) / 1e6)})` } : { ok: false, output: r.error }; }
    if (cmd === "tick") { const r = execAs("shell", "yield", [Math.max(1, parseInt(a1 || "1", 10) || 1)]); refreshSnapshot(); return r.ok ? { ok: true, output: `tick=${r.output}` } : { ok: false, output: r.error }; }
    if (cmd === "latch-ro") { const r = latchRo(); return { ok: r.ok, output: r.ok ? r.message : r.error }; }
    if (cmd === "reboot") { const r = rebootOs(); return { ok: r.ok, output: r.ok ? r.message : r.error }; }
    return { ok: false, output: `ERR_CMD: unknown command '${cmd}'. Type 'help'.` };
  }

  return {
    getBootId: () => bootId, isFramedReadOnly: () => roLatched,
    getWasmStats: () => ({ trapRecoveryCount, kernelFaulted, memoryBytes: exp?.memory ? exp.memory.buffer.byteLength : 0 }),
    getPrincipal: (dom) => (principals[dom] ? { ...principals[dom] } : null),
    getDomainGen: (dom) => Number(principals[dom]?.gen || 1),
    getSnapshot: () => cachedSnapshot || refreshSnapshot({ notify: false }),
    refreshSnapshot, findSlot, execAs, execRaw,
    checkDbRead: (_l, d) => gateRead(d, "o_db", "/dev/db/status"),
    checkDbWrite: (l = "db_write", d) => gateWrite(d, "o_db", "/dev/db/tx", `op=${l}`),
    checkDwRead: (_l, d) => gateRead(d, "o_dw", "/dev/dw/status"),
    checkDwWrite: (l = "dw_write", d) => gateWrite(d, "o_dw", "/dev/dw/catalog", `op=${l}`),
    checkMlRead: (_l, d) => gateRead(d, "o_ml", "/dev/ml/status"),
    checkMlWrite: (l = "ml_write", d) => gateWrite(d, "o_ml", "/dev/ml/weights", `op=${l}`),
    authorizeConfirmedLike: (rec) => authorizeOneShot("o_db", "/dev/db", "/dev/db/tx", `like_post:${rec?.normalizedArgs?.post_id ?? "?"}:nonce=${String(rec?.nonce || "").slice(0, 16)}`),
    authorizeConfirmedDraft: (rec) => authorizeOneShot("o_ui", "/dev/ui", "/dev/ui/composer", `draft:${String(rec?.normalizedArgs?.world || "").slice(0, 32)}`),
    vfsRead, vfsStat, vfsList, vfsWrite, transferLinearBuffer, crashDomain,
    revokeObj, revokeSlot, restoreDefaults, latchRo, rebootOs,
    runUseAfterMoveDemo, runAiSecurityDemo, execShellCommand,
    isDomainLazyIdle: (dom) => Boolean(isDomainLazyIdle?.(dom)),
  };
}
