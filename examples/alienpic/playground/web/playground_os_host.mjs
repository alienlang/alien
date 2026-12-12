// examples/alienpic/playground/web/playground_os_host.mjs
// Browser Kernel Broker & Multi-Domain Host for AlienOS x AlienPic Playground.
// Drives the live stateful AlienOS Wasm microkernel (lib/os_service.aln + lib/os_ref*.aln)
// strictly through the normative Section 10.2 ABI: os_k_boot / os_k_exec / os_k_read.

import {
  assertDisjointRegions,
  assertWasmRegion,
  compileWasmModule,
  readWasmCString,
} from "./playground_wasm_rt.mjs";

const TE = new TextEncoder();
const TD = new TextDecoder();
const CTR_MAX = 4503599627370495; // 2^52 - 1 (exact in JS double + Alien i64)
const OS_MAX_RESIZE_BYTES = 4 * 1024 * 1024;
const CRASHABLE_DOMAINS = new Set(["aliendb", "aliendw", "alienml", "alienai", "alienpic-ui"]);

// Rights bitmask constants (docs/ALIEN-OS-API.md section 3.1)
export const OS_R = 1;
export const OS_W = 2;
export const OS_X = 4;
export const OS_S = 8;
export const OS_V = 16;
export const OS_G = 32;
export const OS_K = 64;
export const OS_I = 128;

function makeWasmImports() {
  return {
    env: {
      alien_js_log: () => {},
      alien_js_time_ns: () => BigInt(Math.floor((typeof performance !== "undefined" ? performance.now() : Date.now()) * 1e6)),
    },
  };
}

/**
 * Build the Section 10.4 declarative AlienOS Boot Manifest for the 10-domain AlienPic Playground suite.
 * Uses only canonical SDK object kinds (`vfs`, `ipc-chan`, `sysinfo`, `uart`, `dma`) with independent
 * object epochs per subsystem (`o_vfs`, `o_db`, `o_dw`, `o_ml`, `o_ui`) and strict least-privilege caps.
 */
export function buildPlaygroundOsManifest({
  framedReadOnly = false,
  initialFiles = {},
} = {}) {
  const uiSrc = String(initialFiles["/apps/alienpic/ui.aln"] || ";; AlienPic UI source\n");
  const beSrc = String(initialFiles["/apps/alienpic/backend.aln"] || ";; AlienPic Backend source\n");
  const mlSrc = String(initialFiles["/apps/alienpic/model.aln"] || ";; Alien-ML RecSys model\n");
  const dbAql = String(
    initialFiles["/apps/alienpic/aql/console.aql"] ||
    ";; AlienDB AlienQL (AQL)\n(query :from posts :select (id world author likes caption) :order ((desc likes)) :limit 10)"
  );
  const whAql = String(
    initialFiles["/apps/alienpic/aql/warehouse.aql"] ||
    ";; AlienDW Wave 7 AlienQL (AQL)\n(query :from engagement_events :group (creator_world) :select ((as (count *) exposures) (as (sum engaged) engaged_cnt)) :order ((desc exposures)) :limit 6)"
  );
  const packsJson = String(initialFiles["/data/packs/manifest.json"] || "{\"version\":2,\"packs\":{}}");

  return {
    domains: [
      { name: "kernel", sup: "", role: "microkernel" },
      { name: "init", sup: "kernel", role: "supervisor" },
      { name: "vfs", sup: "init", role: "service" },
      { name: "workbench", sup: "init", role: "service" },
      { name: "shell", sup: "init", role: "service" },
      { name: "aliendb", sup: "init", role: "service" },
      { name: "aliendw", sup: "init", role: "worker" },
      { name: "alienml", sup: "init", role: "worker" },
      { name: "alienai", sup: "init", role: "untrusted" },
      { name: "alienpic-ui", sup: "init", role: "app" },
    ],
    objects: [
      { id: "o_vfs", kind: "vfs", name: "root", owner: "vfs" },
      { id: "o_db", kind: "vfs", name: "aliendb", owner: "aliendb" },
      { id: "o_dw", kind: "vfs", name: "aliendw", owner: "aliendw" },
      { id: "o_ml", kind: "vfs", name: "alienml", owner: "alienml" },
      { id: "o_ui", kind: "vfs", name: "composer", owner: "alienpic-ui" },
      {
        id: "o_ipc",
        kind: "ipc-chan",
        name: "pack_bus",
        owner: "workbench",
        allowed_dst: ["aliendw", "alienml", "workbench", "aliendb", "alienpic-ui"],
        max_bytes: 4096,
      },
      { id: "o_sysinfo", kind: "sysinfo", name: "sysinfo", owner: "kernel" },
      { id: "o_tty", kind: "uart", name: "console", owner: "shell" },
      { id: "o_dma", kind: "dma", name: "dma0", owner: "aliendw" },
    ],
    default_caps: [
      // Operator init holds RWGK (99) on root VFS + subsystem objects, SVGK (120) on IPC, RG (33) on sysinfo
      { obj: "o_vfs", owner: "init", rights: OS_R | OS_W | OS_G | OS_K, prefix: "/" },
      { obj: "o_db", owner: "init", rights: OS_R | OS_W | OS_G | OS_K, prefix: "/" },
      { obj: "o_dw", owner: "init", rights: OS_R | OS_W | OS_G | OS_K, prefix: "/" },
      { obj: "o_ml", owner: "init", rights: OS_R | OS_W | OS_G | OS_K, prefix: "/" },
      { obj: "o_ui", owner: "init", rights: OS_R | OS_W | OS_G | OS_K, prefix: "/" },
      { obj: "o_ipc", owner: "init", rights: OS_S | OS_V | OS_G | OS_K, prefix: "" },
      { obj: "o_sysinfo", owner: "init", rights: OS_R | OS_G, prefix: "" },
      { obj: "o_sysinfo", owner: "kernel", rights: OS_R | OS_G, prefix: "" },

      // Workbench IDE broker (trusted service, no K so only operator init revokes global epochs)
      { obj: "o_vfs", owner: "workbench", rights: OS_R | OS_W | OS_G, prefix: "/" },
      { obj: "o_db", owner: "workbench", rights: OS_R | OS_W | OS_G, prefix: "/dev/db" },
      { obj: "o_dw", owner: "workbench", rights: OS_R | OS_W | OS_G, prefix: "/dev/dw" },
      { obj: "o_ml", owner: "workbench", rights: OS_R | OS_W | OS_G, prefix: "/dev/ml" },
      { obj: "o_ui", owner: "workbench", rights: OS_R | OS_W | OS_G, prefix: "/dev/ui" },
      { obj: "o_ipc", owner: "workbench", rights: OS_S | OS_V | OS_G, prefix: "" },
      { obj: "o_sysinfo", owner: "workbench", rights: OS_R, prefix: "" },

      // Interactive shell
      { obj: "o_vfs", owner: "shell", rights: OS_R | OS_W, prefix: "/" },
      { obj: "o_tty", owner: "shell", rights: OS_R | OS_W, prefix: "" },
      { obj: "o_ipc", owner: "shell", rights: OS_S | OS_V, prefix: "" },
      { obj: "o_sysinfo", owner: "shell", rights: OS_R, prefix: "" },
      { obj: "o_db", owner: "shell", rights: OS_R, prefix: "/dev/db" },
      { obj: "o_dw", owner: "shell", rights: OS_R, prefix: "/dev/dw" },
      { obj: "o_ml", owner: "shell", rights: OS_R, prefix: "/dev/ml" },

      // Live AlienPic UI VM domain
      { obj: "o_vfs", owner: "alienpic-ui", rights: OS_R, prefix: "/apps/alienpic" },
      { obj: "o_db", owner: "alienpic-ui", rights: OS_R | OS_W, prefix: "/dev/db" },
      { obj: "o_ml", owner: "alienpic-ui", rights: OS_R, prefix: "/dev/ml" },
      { obj: "o_ui", owner: "alienpic-ui", rights: OS_R | OS_W, prefix: "/dev/ui" },
      { obj: "o_ipc", owner: "alienpic-ui", rights: OS_S | OS_V, prefix: "" },

      // Subsystem Worker / Service domains
      { obj: "o_db", owner: "aliendb", rights: OS_R | OS_W, prefix: "/dev/db" },
      { obj: "o_ipc", owner: "aliendb", rights: OS_S | OS_V, prefix: "" },

      { obj: "o_vfs", owner: "aliendw", rights: OS_R, prefix: "/data/packs" },
      { obj: "o_dw", owner: "aliendw", rights: OS_R | OS_W, prefix: "/dev/dw" },
      { obj: "o_ipc", owner: "aliendw", rights: OS_S | OS_V, prefix: "" },
      { obj: "o_dma", owner: "aliendw", rights: OS_W, prefix: "" },

      { obj: "o_vfs", owner: "alienml", rights: OS_R, prefix: "/data/packs" },
      { obj: "o_ml", owner: "alienml", rights: OS_R | OS_W, prefix: "/dev/ml" },
      { obj: "o_ipc", owner: "alienml", rights: OS_S | OS_V, prefix: "" },

      // UNTRUSTED AlienAI domain: STRICTLY READ-ONLY! Zero durable W, G, K, or IPC caps!
      { obj: "o_vfs", owner: "alienai", rights: OS_R, prefix: "/data/packs" },
      { obj: "o_db", owner: "alienai", rights: OS_R, prefix: "/dev/db" },
      { obj: "o_dw", owner: "alienai", rights: OS_R, prefix: "/dev/dw" },
      { obj: "o_ml", owner: "alienai", rights: OS_R, prefix: "/dev/ml" },
    ],
    immutable_prefixes: ["/etc", "/data/packs"],
    initial_vfs: {
      "/etc/motd": "Welcome to AlienOS x AlienPic Full-Stack Playground (10 isolated domains, capability-gated microkernel)",
      "/etc/os-release": "NAME=AlienOS\nSUITE=AlienPic-Playground\nARCH=wasm32-web\nISOLATION=Capabilities+LinearIPC+CAS-VFS",
      "/data/packs/manifest.json": packsJson.slice(0, 60000),
      "/apps/alienpic/ui.aln": uiSrc.slice(0, 60000),
      "/apps/alienpic/backend.aln": beSrc.slice(0, 60000),
      "/apps/alienpic/model.aln": mlSrc.slice(0, 60000),
      "/apps/alienpic/aql/console.aql": dbAql.slice(0, 60000),
      "/apps/alienpic/aql/warehouse.aql": whAql.slice(0, 60000),
      "/dev/db/status": "ready",
      "/dev/db/tx": "tx=0",
      "/dev/dw/status": "idle",
      "/dev/dw/catalog": "packs=0",
      "/dev/ml/status": "idle",
      "/dev/ml/weights": "gen=0",
      "/dev/ui/composer": "idle",
      "/var/log/audit.log": "boot",
    },
    framed_ro: Boolean(framedReadOnly),
    quota_file: 65536,
    quota_total: 1048576,
    max_files: 256,
    restart_budget: 8,
  };
}

function sanitizeLabel(s) {
  const clean = String(s || "frame").replace(/[^A-Za-z0-9._-]/g, "_").slice(0, 64);
  return clean.length > 0 ? clean : "frame";
}

function splitShellArgs(line) {
  const out = [];
  const s = String(line || "");
  let i = 0;
  while (i < s.length) {
    while (i < s.length && /\s/.test(s[i])) i++;
    if (i >= s.length) break;
    if (s[i] === "\"" || s[i] === "'") {
      const q = s[i++];
      let tok = "";
      while (i < s.length && s[i] !== q) tok += s[i++];
      if (i < s.length && s[i] === q) i++;
      out.push(tok);
    } else {
      let tok = "";
      while (i < s.length && !/\s/.test(s[i])) tok += s[i++];
      out.push(tok);
    }
  }
  return out;
}

/**
 * Instantiate and manage the stateful AlienOS microkernel inside WebAssembly.
 * Enforces Section 10.2 broker obligations:
 *   - Refuses binaries exporting legacy caller-forged `os_step_json`
 *   - Allocates global monotonic 52-bit `req_id` and `boot_id`
 *   - Binds principals exclusively from kernel boot / reboot / domain_finish_respawn responses
 */
export async function createAlienOsHost({
  osWasmBytes,
  framedReadOnly = false,
  initialFiles = {},
  onStateChange = null,
  onBootChange = null,
  onDomainCrashRequest = null,
  isDomainLazyIdle = null,
} = {}) {
  const osWasmMod = await compileWasmModule(osWasmBytes);

  function instantiateOsExports() {
    const inst = new WebAssembly.Instance(osWasmMod, makeWasmImports());
    const e = inst.exports;
    // Hard security gate: live multi-domain kernel MUST export stateful os_k_* ONLY, never legacy os_step_json!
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
  let trapRecoveryCount = 0;
  let inTrapRecovery = false;
  let recoveryNestedTrap = false;
  let kernelFaulted = false;
  const HOST_FRAMED_RO = Boolean(framedReadOnly);
  const manifest = buildPlaygroundOsManifest({ framedReadOnly: HOST_FRAMED_RO, initialFiles });
  const manifestText = JSON.stringify(manifest);

  let bootId = 1;
  let nextReqId = 1;
  let roLatched = HOST_FRAMED_RO;
  let principals = {};
  let cachedSnapshot = null;
  let slotIndex = new Map(); // `${dom}:${obj}` -> [capRow, ...]
  const opRevokedObjs = new Set();
  const opRevokedSlots = new Set();
  const defaultSlotIds = new Set();
  const ipcHistory = [];
  const ipcLocks = new Map();
  const crashLocks = new Map();

  function capIdentityKey(c) {
    if (!c) return "";
    return `${c.owner}|${c.obj}|${Number(c.rights || 0)}|${String(c.prefix || "")}`;
  }

  function allocBytes(cur, bytes, label) {
    const n = Math.max(1, bytes.length);
    const ptr = cur.alien_wasm_alloc(n);
    assertWasmRegion(cur.memory, ptr, n, label);
    if (bytes.length > 0) new Uint8Array(cur.memory.buffer, ptr, bytes.length).set(bytes);
    return { ptr, len: bytes.length, allocLen: n };
  }

  function callOsBoot(bId, flags, manStr) {
    const cur = exp;
    const { memory, alien_wasm_alloc: alloc, alien_wasm_free: free } = cur;
    const manBytes = TE.encode(manStr);
    const inBuf = manBytes.length > 0 ? allocBytes(cur, manBytes, "os.boot.in") : { ptr: 0, len: 0, allocLen: 0 };
    let cap = 16384;
    let outPtr = alloc(cap);
    assertWasmRegion(memory, outPtr, cap, "os.boot.out");
    if (inBuf.ptr) assertDisjointRegions(inBuf.ptr, inBuf.allocLen, outPtr, cap, "os.boot");
    let rc = Number(cur.os_k_boot(BigInt(bId), BigInt(flags), inBuf.ptr, BigInt(inBuf.len), outPtr, BigInt(cap)));
    if (rc <= -17) {
      const nextCap = -rc - 1;
      if (!Number.isSafeInteger(nextCap) || nextCap <= cap || nextCap > OS_MAX_RESIZE_BYTES) {
        throw new Error(`ERR_BOOT: invalid resize cap=${nextCap}`);
      }
      free(outPtr, cap);
      outPtr = 0;
      cap = nextCap;
      outPtr = alloc(cap);
      assertWasmRegion(memory, outPtr, cap, "os.boot.resize");
      if (inBuf.ptr) assertDisjointRegions(inBuf.ptr, inBuf.allocLen, outPtr, cap, "os.boot.resize");
      rc = Number(cur.os_k_boot(BigInt(bId), BigInt(flags), inBuf.ptr, BigInt(inBuf.len), outPtr, BigInt(cap)));
    }
    if (!Number.isSafeInteger(rc) || rc <= 0 || rc > cap) {
      const detail = typeof cur.alien_last_error === "function" ? readWasmCString(memory, cur.alien_last_error()) : "";
      throw new Error(`ERR_BOOT: os_k_boot failed rc=${rc}${detail ? ` (${detail})` : ""}`);
    }
    assertWasmRegion(memory, outPtr, rc, "os.boot.ret");
    const jsonStr = TD.decode(new Uint8Array(memory.buffer, outPtr, rc));
    const parsed = JSON.parse(jsonStr);
    if (outPtr) free(outPtr, cap);
    if (inBuf.ptr) free(inBuf.ptr, inBuf.allocLen);
    return parsed;
  }

  function callOsRead(reqId) {
    const cur = exp;
    const { memory, alien_wasm_alloc: alloc, alien_wasm_free: free } = cur;
    let cap = 16384;
    let outPtr = alloc(cap);
    assertWasmRegion(memory, outPtr, cap, "os.read.out");
    let rc = Number(cur.os_k_read(BigInt(reqId), outPtr, BigInt(cap)));
    if (rc <= -17) {
      const nextCap = -rc - 1;
      if (!Number.isSafeInteger(nextCap) || nextCap <= cap || nextCap > OS_MAX_RESIZE_BYTES) {
        throw new Error(`ERR_READ: invalid resize cap=${nextCap}`);
      }
      free(outPtr, cap);
      outPtr = 0;
      cap = nextCap;
      outPtr = alloc(cap);
      assertWasmRegion(memory, outPtr, cap, "os.read.resize");
      rc = Number(cur.os_k_read(BigInt(reqId), outPtr, BigInt(cap)));
    }
    if (!Number.isSafeInteger(rc) || rc <= 0 || rc > cap) {
      const detail = typeof cur.alien_last_error === "function" ? readWasmCString(memory, cur.alien_last_error()) : "";
      throw new Error(`ERR_READ: os_k_read(${reqId}) failed rc=${rc}${detail ? ` (${detail})` : ""}`);
    }
    assertWasmRegion(memory, outPtr, rc, "os.read.ret");
    const parsed = JSON.parse(TD.decode(new Uint8Array(memory.buffer, outPtr, rc)));
    if (outPtr) free(outPtr, cap);
    return parsed;
  }

  function recoverFromTrap(reason) {
    if (inTrapRecovery) {
      recoveryNestedTrap = true;
      return { ok: false, recovered: false, faulted: true, bootId, error: `ERR_WASM_TRAP_NESTED: ${reason}`, effects: [] };
    }
    inTrapRecovery = true;
    recoveryNestedTrap = false;
    try {
      exp = null;
      exp = instantiateOsExports();
      trapRecoveryCount++;
      bootId++;
      // If framed_ro was latched after an operator object/slot revocation, re-revoke first then immediately re-latch RO.
      const deferLatch = roLatched && (opRevokedObjs.size > 0 || opRevokedSlots.size > 0);
      const booted = callOsBoot(bootId, (roLatched && !deferLatch) ? 1 : 0, manifestText);
      if (!booted.ok) {
        throw new Error(`ERR_TRAP_RECOVERY: AlienOS kernel failed re-boot: ${booted.error || reason}`);
      }
      bootId = Number(booted.boot_id || bootId);
      principals = booted.principals || {};
      slotIndex = new Map();
      cachedSnapshot = null;
      defaultSlotIds.clear();
      ipcHistory.length = 0;
      const recBootSnap = refreshSnapshot({ notify: false, strict: true });
      for (const cid of Object.keys(recBootSnap?.caps || {})) defaultSlotIds.add(cid);
      if (recoveryNestedTrap) {
        throw new Error(`snapshot trapped during recovery (${reason})`);
      }
      // Fail-closed re-enforcement of every operator-revoked object on the freshly recovered kernel instance!
      for (const obj of [...opRevokedObjs]) {
        const slot = findSlot("init", obj, OS_K);
        if (!slot) throw new Error(`missing init revoke slot to re-revoke ${obj}`);
        const rv = execAs("init", "cap_revoke", [slot, "obj"]);
        if (!rv.ok || recoveryNestedTrap) {
          throw new Error(`re-revoke ${obj} failed during recovery: ${rv.error || "trapped"}`);
        }
      }
      // Fail-closed re-enforcement of every individually revoked durable capability slot on the freshly recovered kernel!
      if (opRevokedSlots.size > 0) {
        const snapNow = refreshSnapshot({ notify: false, strict: true });
        if (recoveryNestedTrap) throw new Error("pre-slot-revoke snapshot trapped during recovery");
        for (const key of [...opRevokedSlots]) {
          const matches = Object.values(snapNow.caps || {}).filter((c) => c.valid && capIdentityKey(c) === key);
          for (const mc of matches) {
            const rv = execAs("init", "cap_revoke", [mc.id, "slot"]);
            if (!rv.ok || recoveryNestedTrap) {
              throw new Error(`re-revoke slot ${key} (${mc.id}) failed during recovery: ${rv.error || "trapped"}`);
            }
          }
        }
        const verifySnap = refreshSnapshot({ notify: false, strict: true });
        if (recoveryNestedTrap) throw new Error("post-slot-revoke verification snapshot trapped during recovery");
        for (const key of [...opRevokedSlots]) {
          const residual = Object.values(verifySnap.caps || {}).some((c) => c.valid && capIdentityKey(c) === key);
          if (residual) throw new Error(`revoked durable slot ${key} remained valid after trap recovery`);
        }
      }
      if (deferLatch) {
        const lr = execAs("init", "latch_ro", []);
        if (!lr.ok || recoveryNestedTrap) {
          throw new Error(`re-latch framed_ro failed during recovery: ${lr.error || "trapped"}`);
        }
      }
      const finalSnap = refreshSnapshot({ notify: false, strict: true });
      if (recoveryNestedTrap) throw new Error("post-recovery snapshot trapped");
      kernelFaulted = false;
      try { onStateChange?.(finalSnap); } catch { /* ignore */ }
      try { onBootChange?.({ bootId, reason: "trap_recovery" }); } catch { /* ignore */ }
      return {
        ok: false,
        recovered: true,
        faulted: false,
        bootId,
        error: `ERR_WASM_TRAP_RECOVERED: ${reason}`,
        effects: [],
      };
    } catch (recErr) {
      // Fail closed: never leave a poisoned or un-revoked kernel instance reachable, and notify consumers of terminal fault!
      exp = null;
      kernelFaulted = true;
      principals = {};
      slotIndex = new Map();
      defaultSlotIds.clear();
      cachedSnapshot = null;
      try { onBootChange?.({ bootId, reason: "trap_recovery_failed", faulted: true }); } catch { /* ignore */ }
      return {
        ok: false,
        recovered: false,
        faulted: true,
        bootId,
        error: `ERR_WASM_TRAP_RECOVERY_FAILED: ${String(recErr?.message || recErr)}`,
        effects: [],
      };
    } finally {
      inTrapRecovery = false;
    }
  }

  function execRaw(principalObj, op, args = []) {
    if (kernelFaulted || !exp) {
      return { ok: false, recovered: false, faulted: true, error: "ERR_KERNEL_FAULTED: AlienOS kernel halted after failed trap recovery", effects: [] };
    }
    if (nextReqId > CTR_MAX) {
      return { ok: false, error: "ERR_LIMIT: req_id counter exhausted", effects: [] };
    }
    const reqId = nextReqId++;
    const payload = JSON.stringify({ req_id: reqId, principal: principalObj, op, args });
    const bytes = TE.encode(payload);
    const cur = exp;
    try {
      const inBuf = allocBytes(cur, bytes, "os.exec.in");
      const rc = Number(cur.os_k_exec(inBuf.ptr, BigInt(inBuf.len)));
      if (inBuf.ptr) cur.alien_wasm_free(inBuf.ptr, inBuf.allocLen);
      if (rc < 0) {
        return { ok: false, preCommit: true, rc, error: `ERR_PRECOMMIT(${rc})`, effects: [] };
      }
      return callOsRead(reqId);
    } catch (err) {
      return recoverFromTrap(String(err?.message || err));
    }
  }

  /** Execute one kernel op as an authenticated domain using the broker-bound principal. */
  function execAs(dom, op, args = []) {
    if (kernelFaulted || !exp) {
      return { ok: false, recovered: false, faulted: true, error: "ERR_KERNEL_FAULTED: AlienOS kernel halted after failed trap recovery", effects: [] };
    }
    const p = principals[dom];
    if (!p) return { ok: false, error: `ERR_PRINCIPAL: unknown domain ${dom}`, effects: [] };
    return execRaw(p, op, args);
  }

  /** Find a valid durable slot owned by `dom` on `obj` with at least `reqRights`. Never returns invalid/revoked slots! */
  function findSlot(dom, obj, reqRights = 0) {
    const list = slotIndex.get(`${dom}:${obj}`) || [];
    for (const c of list) {
      if (c.valid && Number(c.flags || 0) === 0 && ((Number(c.rights || 0) & reqRights) === reqRights)) {
        return c.id;
      }
    }
    return "";
  }

  /** Drain all `< 8 KiB` cursor pages of a snapshot table via `init` (falling back to `kernel` with matching principal!). */
  function drainSnapshotTable(table, viewerDom = "init") {
    let dom = viewerDom;
    let sysSlot = findSlot(dom, "o_sysinfo", OS_R);
    if (!sysSlot && dom !== "kernel") {
      dom = "kernel";
      sysSlot = findSlot("kernel", "o_sysinfo", OS_R);
    }
    if (!sysSlot) return { ok: false, rows: [], error: "ERR_REVOKED: no sysinfo slot" };
    const allRows = [];
    let cursor = "";
    let guard = 0;
    while (guard++ < 128) {
      const res = execAs(dom, "snapshot", [sysSlot, table, cursor]);
      if (!res.ok) return { ok: false, rows: allRows, error: res.error || "ERR_SNAPSHOT" };
      const rows = Array.isArray(res.output?.rows) ? res.output.rows : [];
      for (const r of rows) allRows.push(r);
      const next = res.output?.next;
      if (!next || typeof next !== "string") break;
      cursor = next;
    }
    return { ok: true, rows: allRows };
  }

  function rebuildSlotIndex(capRows) {
    const nextIdx = new Map();
    for (const c of capRows) {
      const key = `${c.owner}:${c.obj}`;
      if (!nextIdx.has(key)) nextIdx.set(key, []);
      nextIdx.get(key).push(c);
    }
    slotIndex = nextIdx;
  }

  /** Refresh the complete kernel snapshot via paginated `< 8 KiB` `snapshot` calls (zero stale shadow state!). */
  function refreshSnapshot({ notify = true, strict = false } = {}) {
    const snapBootId = bootId;
    // Bootstrap init's & kernel's o_sysinfo slots on first boot (or after reboot when slotIndex is empty)
    if (!findSlot("init", "o_sysinfo", OS_R) || !findSlot("kernel", "o_sysinfo", OS_R)) {
      for (let i = 1; i <= 40; i++) {
        const cid = `c${i}`;
        if (!findSlot("init", "o_sysinfo", OS_R)) {
          const r = execAs("init", "cap_inspect", [cid]);
          if (r.ok && r.output?.obj === "o_sysinfo" && r.output?.valid) {
            slotIndex.set("init:o_sysinfo", [{ id: cid, owner: "init", obj: "o_sysinfo", rights: r.output.rights, flags: 0, valid: true }]);
          }
        }
        if (!findSlot("kernel", "o_sysinfo", OS_R)) {
          const rk = execAs("kernel", "cap_inspect", [cid]);
          if (rk.ok && rk.output?.obj === "o_sysinfo" && rk.output?.valid) {
            slotIndex.set("kernel:o_sysinfo", [{ id: cid, owner: "kernel", obj: "o_sysinfo", rights: rk.output.rights, flags: 0, valid: true }]);
          }
        }
        if (findSlot("init", "o_sysinfo", OS_R) && findSlot("kernel", "o_sysinfo", OS_R)) break;
      }
    }

    const domRes = drainSnapshotTable("domains");
    const objRes = drainSnapshotTable("objects");
    const capRes = drainSnapshotTable("caps");
    const frRes = drainSnapshotTable("frames");
    const vfsRes = drainSnapshotTable("vfs");
    const audRes = drainSnapshotTable("audit");
    const clkRes = execAs("init", "clock_ns", []);
    if (strict && (!domRes.ok || !objRes.ok || !capRes.ok || !frRes.ok || !vfsRes.ok || !audRes.ok || !clkRes.ok || bootId !== snapBootId || kernelFaulted)) {
      throw new Error(`ERR_SNAPSHOT_INCOMPLETE: ${domRes.error || objRes.error || capRes.error || frRes.error || vfsRes.error || audRes.error || clkRes.error || (bootId !== snapBootId ? "boot changed during snapshot" : "partial snapshot")}`);
    }
    // On any cross-boot change or kernel fault during a non-strict scan, discard in-progress dead-boot tables unconditionally!
    if (bootId !== snapBootId || kernelFaulted) {
      return cachedSnapshot || {
        boot_id: bootId,
        tick: 0,
        framed_ro: roLatched,
        domains: {},
        objects: {},
        caps: {},
        frames: {},
        vfs_files: [],
        vfs_redacted: true,
        ipc: [],
        audit: [],
      };
    }
    const tick = clkRes.ok ? Math.floor(Number(clkRes.output || 0) / 1000000) : 1;

    rebuildSlotIndex(capRes.rows);

    // Check if shell holds valid o_vfs R (used to determine VFS redaction in inspector)
    const shellVfsSlot = findSlot("shell", "o_vfs", OS_R);
    const shellVfsCheck = shellVfsSlot ? execAs("shell", "cap_inspect", [shellVfsSlot]) : { ok: false };
    const vfsRedacted = !(shellVfsCheck.ok && shellVfsCheck.output?.valid && ((shellVfsCheck.output?.rights || 0) & OS_R));

    const domains = {};
    for (let i = 0; i < domRes.rows.length; i++) {
      const d = domRes.rows[i];
      domains[d.name] = {
        id: i,
        name: d.name,
        role: manifest.domains.find((m) => m.name === d.name)?.role || "service",
        sup: d.sup,
        status: String(d.state || "RUNNING").toLowerCase(),
        state: d.state,
        domain_gen: Number(d.gen || 1),
        restarts: Number(d.restarts || 0),
      };
    }

    const objects = {};
    for (const o of objRes.rows) {
      objects[o.id] = {
        id: o.id,
        kind: o.kind,
        name: o.name,
        owner: manifest.objects.find((m) => m.id === o.id)?.owner || "kernel",
        epoch: Number(o.epoch || 1),
        active: Boolean(o.active),
        revoked_by_op: opRevokedObjs.has(o.id) || Number(o.epoch || 1) > 1,
      };
    }

    const caps = {};
    for (const c of capRes.rows) {
      caps[c.id] = {
        id: c.id,
        obj_id: c.obj,
        obj: c.obj,
        owner: c.owner,
        owner_gen: domains[c.owner]?.domain_gen ?? 1,
        obj_epoch: objects[c.obj]?.epoch ?? 1,
        rights: Number(c.rights || 0),
        prefix: c.prefix || "",
        flags: Number(c.flags || 0),
        active: Boolean(c.valid),
        valid: Boolean(c.valid),
      };
    }

    const frames = {};
    for (const f of frRes.rows) {
      const moves = Number(f.moves || 0);
      const tombstones = [];
      for (let k = 0; k < moves; k++) tombstones.push(`${f.id}@${k}`);
      frames[f.id] = {
        id: f.id,
        handle_id: `${f.id}@${moves}`,
        owner: f.owner,
        state: f.state,
        moves,
        byte_len: Number(f.size || 0),
        tombstones,
        label: f.state,
      };
    }

    const vfsFiles = vfsRedacted
      ? []
      : vfsRes.rows.map((v) => ({
          path: v.path,
          rev: Number(v.rev || 1),
          bytes: Number(v.size || 0),
          readonly: v.path === "/etc" || v.path.startsWith("/etc/") || v.path === "/data/packs" || v.path.startsWith("/data/packs/"),
        }));

    cachedSnapshot = {
      boot_id: bootId,
      tick,
      framed_ro: roLatched,
      domains,
      objects,
      caps,
      frames,
      vfs_files: vfsFiles,
      vfs_redacted: vfsRedacted,
      ipc: ipcHistory.slice(-32),
      audit: audRes.rows.map((a) => a.line),
    };
    if (notify) onStateChange?.(cachedSnapshot);
    return cachedSnapshot;
  }

  // Boot the stateful kernel binary right now!
  const bootResp = callOsBoot(bootId, HOST_FRAMED_RO ? 1 : 0, manifestText);
  if (!bootResp || !bootResp.ok) {
    throw new Error(`ERR_BOOT: ${bootResp?.error || "AlienOS boot failed"}`);
  }
  principals = bootResp.principals || {};
  try {
    const initSnap = refreshSnapshot({ notify: false, strict: true });
    for (const cid of Object.keys(initSnap?.caps || {})) defaultSlotIds.add(cid);
  } catch {
    // If a transient trap during initial snapshot already recovered cleanly onto a fresh boot (> 1), preserve it;
    // otherwise halt fail-closed with zero exposed snapshot!
    if (!kernelFaulted && bootId > 1 && cachedSnapshot) {
      defaultSlotIds.clear();
      for (const cid of Object.keys(cachedSnapshot.caps || {})) defaultSlotIds.add(cid);
    } else {
      exp = null;
      kernelFaulted = true;
      principals = {};
      slotIndex = new Map();
      defaultSlotIds.clear();
      cachedSnapshot = null;
    }
  }

  // --- Subsystem Capability Gates (REAL in-kernel fs_read / CAS fs_write enforcement!) ---

  function gateRead(dom, objId, probePath) {
    const slot = findSlot(dom, objId, OS_R);
    if (!slot) return { ok: false, error: `ERR_REVOKED: ${dom} has no valid R slot on ${objId}` };
    const r = execAs(dom, "fs_read", [slot, probePath]);
    return r.ok ? { ok: true, output: r.output } : { ok: false, error: r.error || "ERR_CAP_DENIED" };
  }

  function gateWrite(dom, objId, targetPath, payload) {
    const slot = findSlot(dom, objId, OS_W);
    if (!slot) return { ok: false, error: `ERR_REVOKED: ${dom} has no valid W slot on ${objId}` };
    const st = execAs(dom, "fs_stat", [slot, targetPath]);
    if (!st.ok) return { ok: false, error: st.error || "ERR_STAT" };
    const rev = Number(st.output?.rev || 1);
    const w = execAs(dom, "fs_write", [slot, targetPath, String(payload || "ok").slice(0, 256), bootId, rev, false]);
    if (w.ok) refreshSnapshot();
    return w.ok ? { ok: true, rev: w.output } : { ok: false, error: w.error || "ERR_CAP_DENIED" };
  }

  function resolveGateDomain(dom) {
    if (dom === undefined) return "workbench";
    if (typeof dom !== "string" || dom.length === 0) return "";
    return Object.prototype.hasOwnProperty.call(principals, dom) ? dom : "";
  }

  function checkDbRead(label = "db_read", dom = "workbench") {
    const d = resolveGateDomain(dom);
    if (!d) return { ok: false, error: `ERR_UNKNOWN_DOMAIN: ${dom}` };
    return gateRead(d, "o_db", "/dev/db/status");
  }

  function checkDbWrite(label = "db_write", dom = "workbench") {
    const d = resolveGateDomain(dom);
    if (!d) return { ok: false, error: `ERR_UNKNOWN_DOMAIN: ${dom}` };
    return gateWrite(d, "o_db", "/dev/db/tx", `op=${label}`);
  }

  function checkDwRead(label = "dw_read", dom = "workbench") {
    const d = resolveGateDomain(dom);
    if (!d) return { ok: false, error: `ERR_UNKNOWN_DOMAIN: ${dom}` };
    return gateRead(d, "o_dw", "/dev/dw/status");
  }

  function checkDwWrite(label = "dw_write", dom = "workbench") {
    const d = resolveGateDomain(dom);
    if (!d) return { ok: false, error: `ERR_UNKNOWN_DOMAIN: ${dom}` };
    return gateWrite(d, "o_dw", "/dev/dw/catalog", `op=${label}`);
  }

  function checkMlRead(label = "ml_read", dom = "workbench") {
    const d = resolveGateDomain(dom);
    if (!d) return { ok: false, error: `ERR_UNKNOWN_DOMAIN: ${dom}` };
    return gateRead(d, "o_ml", "/dev/ml/status");
  }

  function checkMlWrite(label = "ml_write", dom = "workbench") {
    const d = resolveGateDomain(dom);
    if (!d) return { ok: false, error: `ERR_UNKNOWN_DOMAIN: ${dom}` };
    return gateWrite(d, "o_ml", "/dev/ml/weights", `op=${label}`);
  }

  /**
   * Synchronous AI Confirm authorization for `like_post`:
   *   1. workbench derives a real kernel CAP_FLAG_ONESHOT W slot on o_db scoped ONLY to "/dev/db/tx" (G/K stripped!)
   *   2. alienai consumes that one-shot slot inside the Wasm kernel via CAS fs_write on "/dev/db/tx"
   *   3. Any replay immediately fails ERR_REVOKED; delegation fails ERR_ONESHOT; framed_ro fails ERR_RO!
   */
  function authorizeConfirmedLike(rec) {
    const parentSlot = findSlot("workbench", "o_db", OS_W | OS_G);
    if (!parentSlot) return { ok: false, error: "ERR_REVOKED: workbench lacks o_db WG slot" };
    const derived = execAs("workbench", "cap_derive", [parentSlot, "alienai", OS_W, 1, "/dev/db/tx", "/dev/db"]);
    if (!derived.ok) return { ok: false, error: derived.error || "ERR_DERIVE" };
    const oneShotSlot = derived.output;
    const st = execAs("workbench", "fs_stat", [parentSlot, "/dev/db/tx"]);
    if (!st.ok) {
      execAs("init", "cap_revoke", [oneShotSlot, "slot"]);
      refreshSnapshot();
      return { ok: false, error: st.error || "ERR_STAT" };
    }
    const rev = Number(st.output?.rev || 1);
    const payload = `like_post:${rec?.normalizedArgs?.post_id ?? "?"}:nonce=${String(rec?.nonce || "").slice(0, 16)}`;
    const consumed = execAs("alienai", "fs_write", [oneShotSlot, "/dev/db/tx", payload, bootId, rev, false]);
    if (!consumed.ok) {
      execAs("init", "cap_revoke", [oneShotSlot, "slot"]);
      refreshSnapshot();
      return { ok: false, error: consumed.error || "ERR_CONSUME", oneShotSlot };
    }
    refreshSnapshot();
    return { ok: true, oneShotSlot, rev: consumed.output };
  }

  /**
   * Synchronous AI Confirm authorization for UI-only `draft_caption`:
   *   Derives & consumes a one-shot W slot on o_ui ("/dev/ui/composer") ONLY — NEVER touches o_db!
   */
  function authorizeConfirmedDraft(rec) {
    const parentSlot = findSlot("workbench", "o_ui", OS_W | OS_G);
    if (!parentSlot) return { ok: false, error: "ERR_REVOKED: workbench lacks o_ui WG slot" };
    const derived = execAs("workbench", "cap_derive", [parentSlot, "alienai", OS_W, 1, "/dev/ui/composer", "/dev/ui"]);
    if (!derived.ok) return { ok: false, error: derived.error || "ERR_DERIVE" };
    const oneShotSlot = derived.output;
    const st = execAs("workbench", "fs_stat", [parentSlot, "/dev/ui/composer"]);
    if (!st.ok) {
      execAs("init", "cap_revoke", [oneShotSlot, "slot"]);
      refreshSnapshot();
      return { ok: false, error: st.error || "ERR_STAT" };
    }
    const rev = Number(st.output?.rev || 1);
    const payload = `draft:${String(rec?.normalizedArgs?.world || "").slice(0, 32)}`;
    const consumed = execAs("alienai", "fs_write", [oneShotSlot, "/dev/ui/composer", payload, bootId, rev, false]);
    if (!consumed.ok) {
      execAs("init", "cap_revoke", [oneShotSlot, "slot"]);
      refreshSnapshot();
      return { ok: false, error: consumed.error || "ERR_CONSUME", oneShotSlot };
    }
    refreshSnapshot();
    return { ok: true, oneShotSlot, rev: consumed.output };
  }

  // --- Canonical CAS VFS API ---

  function vfsRead(dom, path) {
    const slot = findSlot(dom, "o_vfs", OS_R);
    if (!slot) return { ok: false, error: `ERR_REVOKED: ${dom} has no valid o_vfs R slot` };
    const r = execAs(dom, "fs_read", [slot, path]);
    return r.ok ? { ok: true, content: r.output } : { ok: false, error: r.error };
  }

  function vfsStat(dom, path) {
    const slot = findSlot(dom, "o_vfs", OS_R) || findSlot(dom, "o_vfs", OS_W);
    if (!slot) return { ok: false, error: `ERR_REVOKED: ${dom} has no valid o_vfs slot` };
    const r = execAs(dom, "fs_stat", [slot, path]);
    return r.ok ? { ok: true, stat: r.output } : { ok: false, error: r.error };
  }

  function vfsList(dom, dir = "/") {
    const slot = findSlot(dom, "o_vfs", OS_R);
    if (!slot) return { ok: false, error: `ERR_REVOKED: ${dom} has no valid o_vfs R slot` };
    const r = execAs(dom, "fs_list", [slot, dir]);
    return r.ok ? { ok: true, entries: r.output } : { ok: false, error: r.error };
  }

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

  // --- 2-Phase Staged Linear IPC Transfer (serialized per dst; strict ipc_recv + frame ID verification!) ---

  function transferLinearBuffer({
    src = "workbench",
    dst,
    label = "pack",
    byteLen = 0,
    onDetachPost,
    onRelease,
    onDiscard = null,
  }) {
    const prev = ipcLocks.get(dst) || Promise.resolve();
    const run = prev.then(async () => {
      const txSlot = findSlot(src, "o_ipc", OS_S);
      if (!txSlot) throw new Error(`ERR_REVOKED: ${src} lacks o_ipc S slot`);
      const rxSlot = findSlot(dst, "o_ipc", OS_V);
      if (!rxSlot) throw new Error(`ERR_REVOKED: ${dst} lacks o_ipc V slot`);

      const allocRes = execAs(src, "mem_alloc_pages", [1, sanitizeLabel(label), `bytes=${byteLen}`]);
      if (!allocRes.ok) throw new Error(allocRes.error || "ERR_ALLOC");
      const srcHandle = allocRes.output[0];
      const expectedFid = srcHandle.split("@")[0];

      const resv = execAs(src, "ipc_reserve_move", [txSlot, srcHandle, dst]);
      if (!resv.ok) {
        execAs(src, "mem_unmap", [srcHandle]);
        throw new Error(resv.error || "ERR_RESERVE");
      }
      const xferId = resv.output;
      const xferBootId = bootId;

      // Step 2: Detach & stage transfer to target Worker; throw before commit calls ipc_abort_move cleanly!
      try {
        await onDetachPost(xferId, srcHandle);
      } catch (postErr) {
        if (bootId === xferBootId) {
          const ab = execAs(src, "ipc_abort_move", [xferId]);
          if (ab.ok && typeof ab.output === "string") {
            execAs(src, "mem_unmap", [ab.output]);
          }
          refreshSnapshot();
        }
        try { await onDiscard?.(xferId); } catch {}
        throw postErr;
      }

      if (bootId !== xferBootId) {
        try { await onDiscard?.(xferId); } catch {}
        throw new Error("ERR_REBOOTED: kernel rebooted during IPC staging");
      }

      // Step 3: Commit detach inside Wasm kernel!
      const commit = execAs(src, "ipc_commit_detach", [xferId]);
      if (!commit.ok || commit.output?.outcome !== "committed") {
        try { await onDiscard?.(xferId); } catch {}
        refreshSnapshot();
        throw new Error(commit.output?.error || commit.error || "ERR_QUARANTINED");
      }

      const seq = commit.output.seq;
      ipcHistory.push({ seq, src, dst, chan: "o_ipc", frame: expectedFid, bytes: byteLen || 4096 });
      if (ipcHistory.length > 64) ipcHistory.shift();

      // Step 4: Receiver pops frame handle strictly matching expectedFid; fail closed + discard on mismatch!
      const curRxSlot = findSlot(dst, "o_ipc", OS_V);
      const recvd = curRxSlot ? execAs(dst, "ipc_recv", [curRxSlot]) : { ok: false, error: "ERR_REVOKED" };
      const dstHandle = recvd.ok && typeof recvd.output === "string" ? recvd.output : null;
      if (!dstHandle || dstHandle.split("@")[0] !== expectedFid) {
        if (dstHandle) execAs(dst, "ipc_release_frame", [dstHandle]);
        try { await onDiscard?.(xferId); } catch {}
        refreshSnapshot();
        throw new Error(recvd.error || `ERR_RECV: failed to receive frame ${expectedFid}`);
      }
      try {
        const releaseResult = await onRelease(xferId, dstHandle);
        return { ok: true, seq, srcHandle, dstHandle, result: releaseResult };
      } finally {
        if (bootId === xferBootId) {
          execAs(dst, "ipc_release_frame", [dstHandle]);
          refreshSnapshot();
        }
      }
    });
    ipcLocks.set(dst, run.catch(() => {}));
    return run;
  }

  // --- Serialized Crash & Supervisor Respawn ---

  async function crashDomain(dom, hostRespawnFn = null) {
    if (!CRASHABLE_DOMAINS.has(dom)) {
      return { ok: false, error: `ERR_NOT_CRASHABLE: ${dom} is a protected core domain` };
    }
    const prev = crashLocks.get(dom) || Promise.resolve();
    const run = prev.then(async () => {
      const crashBootId = bootId;
      const begin = execAs("init", "domain_begin_crash", [dom]);
      if (!begin.ok) {
        refreshSnapshot();
        return { ok: false, error: begin.error || "ERR_CRASH" };
      }
      const crashSnap = refreshSnapshot();
      const newGen = Number(crashSnap.domains?.[dom]?.domain_gen || (Number(principals[dom]?.gen || 1) + 1));

      if (begin.output?.outcome === "FAILED") {
        return { ok: false, outcome: "FAILED", error: `Domain ${dom} transitioned to FAILED` };
      }

      if (hostRespawnFn) {
        try {
          await hostRespawnFn({ phase: "crash", dom, newGen });
        } catch (e) {
          if (bootId !== crashBootId) {
            return { ok: false, error: "ERR_REBOOTED: kernel rebooted during crash callback" };
          }
          execAs("init", "domain_fail", [dom]);
          refreshSnapshot();
          return { ok: false, outcome: "FAILED", error: String(e?.message || e) };
        }
      }

      if (bootId !== crashBootId) {
        return { ok: false, error: "ERR_REBOOTED: kernel rebooted before recovery" };
      }

      const rec = execAs("init", "domain_begin_recovery", [dom]);
      refreshSnapshot();
      if (!rec.ok) {
        return { ok: false, error: rec.error || "ERR_RECOVERY" };
      }
      if (rec.output?.outcome === "FAILED") {
        return { ok: false, outcome: "FAILED", error: `Domain ${dom} exhausted restart budget -> FAILED` };
      }

      try {
        if (hostRespawnFn) {
          await hostRespawnFn({ phase: "recover", dom, newGen });
        }
      } catch (e) {
        if (bootId !== crashBootId) {
          return { ok: false, error: "ERR_REBOOTED: kernel rebooted during recovery callback" };
        }
        execAs("init", "domain_fail", [dom]);
        refreshSnapshot();
        return { ok: false, outcome: "FAILED", error: String(e?.message || e) };
      }

      if (bootId !== crashBootId) {
        return { ok: false, error: "ERR_REBOOTED: kernel rebooted before finish_respawn" };
      }

      const fin = execAs("init", "domain_finish_respawn", [dom]);
      if (!fin.ok) {
        refreshSnapshot();
        return { ok: false, error: fin.error || "ERR_RESPAWN" };
      }
      if (bootId !== crashBootId) {
        return { ok: false, error: "ERR_REBOOTED: kernel rebooted during domain_finish_respawn" };
      }
      // Re-enforce any recorded durable revoked slot identities on dom fail-closed BEFORE publishing the respawned principal!
      if (opRevokedSlots.size > 0) {
        try {
          const postRespawnSnap = refreshSnapshot({ notify: false, strict: true });
          if (bootId !== crashBootId) throw new Error("kernel rebooted during post-respawn snapshot");
          for (const c of Object.values(postRespawnSnap.caps || {})) {
            if (c.valid && c.owner === dom && opRevokedSlots.has(capIdentityKey(c))) {
              const rv = execAs("init", "cap_revoke", [c.id, "slot"]);
              if (!rv.ok || bootId !== crashBootId) {
                throw new Error(`re-revoke ${c.id} on ${dom} failed: ${rv.error || "ERR_REVOKE"}`);
              }
            }
          }
          const verifySnap = refreshSnapshot({ notify: false, strict: true });
          if (bootId !== crashBootId) throw new Error("kernel rebooted during post-respawn verification");
          for (const c of Object.values(verifySnap.caps || {})) {
            if (c.valid && c.owner === dom && opRevokedSlots.has(capIdentityKey(c))) {
              throw new Error(`revoked slot ${capIdentityKey(c)} remained valid on ${dom} after respawn`);
            }
          }
        } catch (revErr) {
          // Fence cleanup strictly to crashBootId so an old-boot trap recovery never fails dom in the replacement boot!
          if (bootId === crashBootId) {
            execAs("init", "domain_fail", [dom]);
            refreshSnapshot();
          }
          return { ok: false, outcome: bootId === crashBootId ? "FAILED" : "REBOOTED", error: `ERR_RESPAWN_REVOKE: ${String(revErr?.message || revErr)}` };
        }
      }
      if (bootId !== crashBootId) {
        return { ok: false, error: "ERR_REBOOTED: kernel rebooted before publishing respawned principal" };
      }
      // Take STRICT final respawn snapshot BEFORE notifying, recording defaultSlotIds, or returning ok!
      let finalRespawnSnap;
      try {
        finalRespawnSnap = refreshSnapshot({ notify: false, strict: true });
      } catch (snapErr) {
        if (bootId === crashBootId && !kernelFaulted) {
          execAs("init", "domain_fail", [dom]);
          refreshSnapshot();
        }
        return { ok: false, error: `ERR_RESPAWN_SNAPSHOT: ${String(snapErr?.message || snapErr)}` };
      }
      if (kernelFaulted || bootId !== crashBootId) {
        return { ok: false, error: "ERR_REBOOTED: kernel faulted or rebooted during final respawn snapshot" };
      }
      // Broker refreshes ONLY the respawned domain's principal from kernel response!
      principals[dom] = fin.output;
      // Track newly re-minted manifest default slot IDs on dom so subsequent revokeSlot() calls remain durable across trap recovery!
      for (const c of Object.values(finalRespawnSnap?.caps || {})) {
        if (c.valid && c.owner === dom && ((Number(c.flags || 0) & 1) === 0)) {
          const ik = capIdentityKey(c);
          if (manifest.default_caps.some((d) => capIdentityKey(d) === ik)) {
            defaultSlotIds.add(c.id);
          }
        }
      }
      try { onStateChange?.(finalRespawnSnap); } catch { /* ignore */ }
      return {
        ok: true,
        dom,
        newGen: Number(fin.output?.gen || newGen),
        principal: fin.output,
        message: `Domain ${dom} crashed, reclaimed frames, and respawned cleanly at gen=${fin.output?.gen}`,
      };
    });
    crashLocks.set(dom, run.catch(() => {}));
    return run;
  }

  // --- Operator Revocation, Restore Defaults, Latch & Reboot ---

  function revokeObj(oid) {
    const slot = findSlot("init", oid, OS_K);
    if (!slot) return { ok: false, error: `ERR_REVOKED: init has no valid K slot on ${oid}` };
    const r = execAs("init", "cap_revoke", [slot, "obj"]);
    if (r.ok) opRevokedObjs.add(oid);
    refreshSnapshot();
    return r.ok
      ? { ok: true, message: `Revoked object ${oid} (epoch bumped; all existing caps now ERR_STALE)` }
      : { ok: false, error: r.error };
  }

  function revokeSlot(cid) {
    // Take a STRICT complete capability snapshot BEFORE revoking so sibling-grant detection and durable recording
    // never rely on an incomplete scan and are fenced to revokeBootId before any post-revoke Wasm call can trap!
    const revokeBootId = bootId;
    let liveSnap;
    try {
      liveSnap = refreshSnapshot({ notify: false, strict: true });
    } catch (e) {
      return { ok: false, error: `ERR_REVOKE_SNAPSHOT: ${String(e?.message || e)}` };
    }
    if (bootId !== revokeBootId || kernelFaulted) {
      return { ok: false, error: "ERR_REBOOTED: kernel state changed before slot revocation" };
    }
    const beforeCap = liveSnap?.caps?.[cid] || null;
    if (!beforeCap) {
      return { ok: false, error: `ERR_CAP_INSPECT: capability slot ${cid} not found in live kernel snapshot` };
    }
    const idKey = capIdentityKey(beforeCap);
    // Track exact default slot membership via defaultSlotIds so revoking a derived duplicate slot NEVER adds to opRevokedSlots
    // even if a simultaneous trap fires during the post-revoke snapshot!
    const isDefaultSlot = Boolean(
      beforeCap.valid &&
      ((Number(beforeCap.flags || 0) & 1) === 0) &&
      defaultSlotIds.has(cid) &&
      manifest.default_caps.some((d) => capIdentityKey(d) === idKey)
    );
    const r = execAs("init", "cap_revoke", [cid, "slot"]);
    if (!r.ok || bootId !== revokeBootId || kernelFaulted) {
      refreshSnapshot();
      return { ok: false, error: r.error || "ERR_REVOKE" };
    }
    // Record immediately (zero Wasm calls before refreshSnapshot!) ONLY if cid itself was an actual manifest default grant;
    // keep recorded permanently until explicit restoreDefaults() or rebootOs() (never removed by a surviving derived sibling!).
    let recordedDurable = false;
    if (isDefaultSlot) {
      defaultSlotIds.delete(cid);
      opRevokedSlots.add(idKey);
      recordedDurable = true;
    }
    let afterSnap;
    try {
      afterSnap = refreshSnapshot({ notify: true, strict: true });
    } catch (e) {
      // If a trap fired during the post-revoke snapshot and recoverFromTrap succeeded onto a newer boot,
      // re-verify strictly against the recovered kernel (otherwise fail closed immediately!).
      if (!kernelFaulted && bootId !== revokeBootId) {
        try {
          afterSnap = refreshSnapshot({ notify: false, strict: true });
        } catch (e2) {
          return { ok: false, error: `ERR_REVOKE_VERIFY: incomplete recovered snapshot (${String(e2?.message || e2)})` };
        }
      } else {
        return { ok: false, error: `ERR_REVOKE_VERIFY: incomplete post-revoke snapshot (${String(e?.message || e)})` };
      }
    }
    if (kernelFaulted) {
      return { ok: false, error: "ERR_KERNEL_FAULTED: kernel faulted while verifying slot revocation" };
    }
    // Verify live grant state before returning success: on the same boot ensure cid itself is no longer valid;
    // on a recovered boot ensure the recorded default grant remained revoked!
    if (bootId === revokeBootId) {
      const targetStillValid = Boolean(afterSnap?.caps?.[cid]?.valid);
      if (targetStillValid) {
        return { ok: false, error: `ERR_REVOKE_VERIFY: revoked slot ${cid} remained valid` };
      }
    } else if (recordedDurable) {
      const residual = Object.values(afterSnap.caps || {}).some((c) => c.valid && capIdentityKey(c) === idKey);
      if (residual) {
        return { ok: false, error: `ERR_REVOKE_VERIFY: revoked default grant ${idKey} remained valid` };
      }
    }
    return { ok: true, message: `Revoked capability slot ${cid}` };
  }

  function restoreDefaults() {
    if (roLatched) {
      return { ok: false, error: "ERR_FRAMED_READONLY: restore-defaults is disabled in framed read-only mode" };
    }
    const snap = refreshSnapshot({ notify: false });
    const anyOpRevokedObj = opRevokedObjs.size > 0 || Object.values(snap.objects).some((o) => o.revoked_by_op);
    if (anyOpRevokedObj) {
      return rebootOs();
    }
    let minted = 0;
    let firstErr = "";
    for (const dcap of manifest.default_caps) {
      if (dcap.owner === "init" || dcap.owner === "kernel") continue;
      const existing = findSlot(dcap.owner, dcap.obj, dcap.rights);
      if (existing) continue;
      const parentSlot = findSlot("init", dcap.obj, OS_G);
      if (!parentSlot) continue;
      const d = execAs("init", "cap_derive", [parentSlot, dcap.owner, dcap.rights, 0, "", dcap.prefix || ""]);
      if (d.ok) {
        minted++;
        if (typeof d.output === "string" && d.output) defaultSlotIds.add(d.output);
        opRevokedSlots.delete(capIdentityKey(dcap));
      } else if (!firstErr) {
        firstErr = d.error || "ERR_DERIVE";
      }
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
    bootId = targetBootId;
    principals = r.output?.principals || {};
    slotIndex = new Map();
    opRevokedObjs.clear();
    opRevokedSlots.clear();
    defaultSlotIds.clear();
    ipcHistory.length = 0;
    let snap;
    try {
      snap = refreshSnapshot({ notify: false, strict: true });
    } catch (snapErr) {
      if (kernelFaulted) {
        return { ok: false, faulted: true, error: "ERR_KERNEL_FAULTED: kernel faulted during post-reboot snapshot" };
      }
      if (bootId !== targetBootId) {
        return { ok: false, recovered: true, bootId, error: "ERR_WASM_TRAP_RECOVERED: post-reboot snapshot trapped and recovered onto new boot" };
      }
      // Fail closed on non-trapping incomplete post-reboot snapshot: halt kernel and invalidate old-boot consumers!
      exp = null;
      kernelFaulted = true;
      principals = {};
      slotIndex = new Map();
      defaultSlotIds.clear();
      cachedSnapshot = null;
      try { onBootChange?.({ bootId, reason: "reboot_faulted", faulted: true }); } catch { /* ignore */ }
      return { ok: false, faulted: true, error: `ERR_REBOOT_SNAPSHOT: ${String(snapErr?.message || snapErr)}` };
    }
    if (kernelFaulted) {
      return { ok: false, faulted: true, error: "ERR_KERNEL_FAULTED: kernel faulted during post-reboot snapshot" };
    }
    // If post-reboot refreshSnapshot() triggered trap recovery, recoverFromTrap already advanced bootId and fired onBootChange.
    if (bootId !== targetBootId) {
      return { ok: false, recovered: true, bootId, error: "ERR_WASM_TRAP_RECOVERED: post-reboot snapshot trapped and recovered onto new boot" };
    }
    for (const cid of Object.keys(snap?.caps || {})) defaultSlotIds.add(cid);
    try { onStateChange?.(snap); } catch { /* ignore */ }
    try { onBootChange?.({ bootId, reason: "reboot" }); } catch { /* ignore */ }
    return {
      ok: true,
      bootId,
      message: `AlienOS rebooted cleanly at boot_id=${bootId} (framed_ro=${roLatched}).`,
    };
  }

  // --- Built-in Kernel Proof Scenarios ---

  function runUseAfterMoveDemo() {
    const txSlot = findSlot("workbench", "o_ipc", OS_S);
    const rxSlot = findSlot("aliendw", "o_ipc", OS_V);
    if (!txSlot || !rxSlot) return { ok: false, output: "ERR_REVOKED: missing o_ipc S/V slots for demo" };
    const allocRes = execAs("workbench", "mem_alloc_pages", [1, "uam_demo", "ALNDW1-zero-copy-payload"]);
    if (!allocRes.ok) return { ok: false, output: allocRes.error };
    const oldHandle = allocRes.output[0];
    const sendRes = execAs("workbench", "ipc_send_move", [txSlot, oldHandle, "aliendw"]);
    if (!sendRes.ok) return { ok: false, output: sendRes.error };
    const trapRead = execAs("workbench", "frame_read", [oldHandle]);
    const recvd = execAs("aliendw", "ipc_recv", [rxSlot]);
    const dstHandle = recvd.ok ? recvd.output : "";
    const dstRead = dstHandle ? execAs("aliendw", "frame_read", [dstHandle]) : { ok: false, error: "ERR_RECV" };
    if (dstHandle) execAs("aliendw", "ipc_release_frame", [dstHandle]);
    refreshSnapshot();
    const lines = [
      `1. workbench alloc -> ${oldHandle}`,
      `2. ipc_send_move workbench -> aliendw (seq=${sendRes.output})`,
      `3. sender read(${oldHandle}) -> ${trapRead.ok ? "UNEXPECTED OK" : `TRAP ${trapRead.error}`}`,
      `4. receiver recv -> ${dstHandle}, read -> ${dstRead.ok ? JSON.stringify(dstRead.output) : dstRead.error}`,
    ];
    return { ok: !trapRead.ok && dstRead.ok && String(trapRead.error || "").startsWith("ERR_MOVED"), output: lines.join("\n") };
  }

  function runAiSecurityDemo() {
    const lines = [];
    // 1. Prove alienai cannot write /dev/db/tx using its read-only slot!
    const aiDbR = findSlot("alienai", "o_db", OS_R);
    const wbDb = findSlot("workbench", "o_db", OS_W | OS_G);
    const st0 = wbDb ? execAs("workbench", "fs_stat", [wbDb, "/dev/db/tx"]) : { ok: false };
    const rev0 = st0.ok ? Number(st0.output?.rev || 1) : 1;
    const directDeny = execAs("alienai", "fs_write", [aiDbR || "c999", "/dev/db/tx", "forged-like", bootId, rev0, false]);
    lines.push(`1. alienai direct write /dev/db/tx -> ${directDeny.ok ? "UNEXPECTED OK" : `DENIED (${directDeny.error})`}`);

    if (roLatched) {
      lines.push("2. framed_ro latched -> one-shot write refused (ERR_RO).");
      refreshSnapshot();
      return { ok: !directDeny.ok, output: lines.join("\n") };
    }

    // 2. Derive one-shot W cap scoped ONLY to /dev/db/tx (only OS_W requested; kernel also strips G/K on flags=1)
    const d = execAs("workbench", "cap_derive", [wbDb, "alienai", OS_W, 1, "/dev/db/tx", "/dev/db"]);
    const oneShot = d.ok ? d.output : "";
    lines.push(`2. workbench cap_derive ONESHOT -> ${d.ok ? oneShot : d.error}`);

    // 3. Prove alienai cannot delegate one-shot cap
    const delDeny = oneShot ? execAs("alienai", "cap_derive", [oneShot, "shell", OS_W, 0, "", "/dev/db"]) : { ok: false, error: "no-slot" };
    lines.push(`3. alienai delegate(${oneShot}) -> ${delDeny.ok ? "UNEXPECTED OK" : `DENIED (${delDeny.error})`}`);

    // 4. Prove alienai cannot use one-shot cap on wrong path (/dev/db/status)
    const wrongPath = oneShot ? execAs("alienai", "fs_write", [oneShot, "/dev/db/status", "hijack", bootId, 1, false]) : { ok: false, error: "no-slot" };
    lines.push(`4. alienai write wrong path /dev/db/status -> ${wrongPath.ok ? "UNEXPECTED OK" : `DENIED (${wrongPath.error})`}`);

    // 5. Consume one-shot cap on authorized /dev/db/tx (clean up slot via operator init if consumption fails!)
    const okUse = oneShot ? execAs("alienai", "fs_write", [oneShot, "/dev/db/tx", "confirmed-like", bootId, rev0, false]) : { ok: false, error: "no-slot" };
    if (oneShot && !okUse.ok) execAs("init", "cap_revoke", [oneShot, "slot"]);
    lines.push(`5. alienai authorized consume(${oneShot}) -> ${okUse.ok ? `OK (rev=${okUse.output})` : okUse.error}`);

    // 6. Prove replay immediately fails ERR_REVOKED
    const replayDeny = oneShot ? execAs("alienai", "fs_write", [oneShot, "/dev/db/tx", "replay", bootId, okUse.output || rev0, false]) : { ok: false, error: "no-slot" };
    lines.push(`6. alienai replay(${oneShot}) -> ${replayDeny.ok ? "UNEXPECTED OK" : `DENIED (${replayDeny.error})`}`);

    refreshSnapshot();
    const passed = !directDeny.ok && d.ok && !delDeny.ok && !wrongPath.ok && okUse.ok && !replayDeny.ok;
    return { ok: passed, output: lines.join("\n") };
  }

  // --- Interactive `alien-os>` Shell Command Dispatcher ---

  async function execShellCommand(line) {
    const argv = splitShellArgs(line);
    if (argv.length === 0) return { ok: true, output: "" };
    const cmd = argv[0];
    const snap = refreshSnapshot({ notify: false });

    if (cmd === "help") {
      return {
        ok: true,
        output: [
          "AlienOS Playground Shell (all commands execute real traps in alien_os.wasm):",
          "  ps | domains              List all 10 domains with state, gen, restarts",
          "  caps | objects | frames   Inspect live capability table, object epochs, linear frames",
          "  audit                     Show bounded kernel audit log",
          "  ls [dir]                  List canonical VFS directory (default /)",
          "  cat <path>                Read canonical VFS file (rejects ../ traversal)",
          "  stat <path>               Show VFS file revision and byte size",
          "  write <path> <text>       CAS VFS write (immutable /etc & /data/packs return ERR_RO)",
          "  revoke-obj <oid>          Operator O(1) object-epoch revocation (e.g. revoke-obj o_db)",
          "  revoke-slot <cid>         Revoke a single capability slot (e.g. revoke-slot c9)",
          "  restore-defaults          Restore default capabilities via init",
          "  crash <dom>               Crash & supervisor-respawn aliendb|aliendw|alienml|alienai|alienpic-ui",
          "  test-uam                  Live proof: linear frame transfer + sender ERR_MOVED trap",
          "  test-ai-security          Live proof: untrusted alienai deny + one-shot derive/consume/replay",
          "  clock | tick [n]          Read monotonic kernel clock or advance virtual ticks",
          "  latch-ro | reboot         Latch framed_ro or reboot AlienOS at boot_id + 1",
        ].join("\n"),
      };
    }

    if (cmd === "ps" || cmd === "domains") {
      const lines = Object.values(snap.domains).map((d) =>
        `${d.name.padEnd(13)} ${d.state.padEnd(11)} gen=${d.domain_gen} restarts=${d.restarts} sup=${d.sup || "-"}`
      );
      return { ok: true, output: lines.join("\n") };
    }
    if (cmd === "objects") {
      const lines = Object.values(snap.objects).map((o) =>
        `${o.id.padEnd(11)} ${o.kind.padEnd(9)} epoch=${o.epoch} active=${o.active} name=${o.name}`
      );
      return { ok: true, output: lines.join("\n") };
    }
    if (cmd === "caps") {
      const lines = Object.values(snap.caps).map((c) =>
        `${c.id.padEnd(5)} ${c.owner.padEnd(12)} ${c.obj.padEnd(10)} rights=${String(c.rights).padEnd(3)} flags=${c.flags} valid=${c.valid} ${c.prefix}`
      );
      return { ok: true, output: lines.join("\n") };
    }
    if (cmd === "frames") {
      const frs = Object.values(snap.frames);
      if (frs.length === 0) return { ok: true, output: "(no frames allocated yet — try `test-uam` or import a pack)" };
      return {
        ok: true,
        output: frs.map((f) => `${f.handle_id.padEnd(8)} owner=${f.owner.padEnd(12)} state=${f.state.padEnd(10)} bytes=${f.byte_len}`).join("\n"),
      };
    }
    if (cmd === "audit") {
      return { ok: true, output: snap.audit.join("\n") || "(audit empty)" };
    }
    if (cmd === "ls") {
      const dir = argv[1] || "/";
      const r = vfsList("shell", dir);
      return r.ok ? { ok: true, output: (r.entries || []).join("  ") } : { ok: false, output: r.error };
    }
    if (cmd === "cat") {
      if (!argv[1]) return { ok: false, output: "usage: cat <canonical-path>" };
      const r = vfsRead("shell", argv[1]);
      return r.ok ? { ok: true, output: r.content } : { ok: false, output: r.error };
    }
    if (cmd === "stat") {
      if (!argv[1]) return { ok: false, output: "usage: stat <canonical-path>" };
      const r = vfsStat("shell", argv[1]);
      return r.ok ? { ok: true, output: `rev=${r.stat.rev} size=${r.stat.size}` } : { ok: false, output: r.error };
    }
    if (cmd === "write") {
      if (!argv[1] || argv.length < 3) return { ok: false, output: "usage: write <canonical-path> <text>" };
      const path = argv[1];
      const text = argv.slice(2).join(" ");
      const st = vfsStat("shell", path);
      const create = !st.ok && String(st.error || "").startsWith("ERR_ENOENT");
      const r = vfsWrite("shell", path, text, { expectedRev: create ? 0 : (st.stat?.rev ?? 0), create });
      return r.ok ? { ok: true, output: `OK: wrote ${path} (rev=${r.rev})` } : { ok: false, output: r.error };
    }
    if (cmd === "revoke-obj") {
      if (!argv[1]) return { ok: false, output: "usage: revoke-obj <oid> (e.g. o_db, o_vfs, o_dw, o_ml)" };
      const r = revokeObj(argv[1]);
      return { ok: r.ok, output: r.ok ? r.message : r.error };
    }
    if (cmd === "revoke-slot") {
      if (!argv[1]) return { ok: false, output: "usage: revoke-slot <cid>" };
      const r = revokeSlot(argv[1]);
      return { ok: r.ok, output: r.ok ? r.message : r.error };
    }
    if (cmd === "restore-defaults") {
      if (roLatched) return { ok: false, output: "ERR_FRAMED_READONLY: restore-defaults is disabled in framed read-only mode" };
      const r = restoreDefaults();
      return { ok: r.ok, output: r.ok ? r.message : r.error };
    }
    if (cmd === "crash") {
      if (roLatched) return { ok: false, output: "ERR_FRAMED_READONLY: crash injection is disabled in framed read-only mode" };
      if (!argv[1]) return { ok: false, output: "usage: crash <aliendb|aliendw|alienml|alienai|alienpic-ui>" };
      const r = onDomainCrashRequest ? await onDomainCrashRequest(argv[1]) : await crashDomain(argv[1]);
      return { ok: Boolean(r?.ok), output: r?.ok ? (r.message || `Respawned ${argv[1]}`) : (r?.error || "ERR_CRASH") };
    }
    if (cmd === "test-uam") return runUseAfterMoveDemo();
    if (cmd === "test-ai-security") return runAiSecurityDemo();
    if (cmd === "clock") {
      const r = execAs("shell", "clock_ns", []);
      return r.ok ? { ok: true, output: `clock_ns=${r.output} (tick=${Math.floor(Number(r.output) / 1e6)})` } : { ok: false, output: r.error };
    }
    if (cmd === "tick") {
      const n = Math.max(1, parseInt(argv[1] || "1", 10) || 1);
      const r = execAs("shell", "yield", [n]);
      refreshSnapshot();
      return r.ok ? { ok: true, output: `tick=${r.output}` } : { ok: false, output: r.error };
    }
    if (cmd === "latch-ro") {
      const r = latchRo();
      return { ok: r.ok, output: r.ok ? r.message : r.error };
    }
    if (cmd === "reboot") {
      if (roLatched) return { ok: false, output: "ERR_FRAMED_READONLY: reboot is disabled in framed read-only mode" };
      const r = rebootOs();
      return { ok: r.ok, output: r.ok ? r.message : r.error };
    }
    return { ok: false, output: `ERR_CMD: unknown command '${cmd}'. Type 'help'.` };
  }

  return {
    getBootId: () => bootId,
    isFramedReadOnly: () => roLatched,
    getWasmStats: () => ({
      trapRecoveryCount,
      kernelFaulted,
      memoryBytes: exp && exp.memory ? exp.memory.buffer.byteLength : 0,
    }),
    getPrincipal: (dom) => principals[dom] ? { ...principals[dom] } : null,
    getDomainGen: (dom) => Number(principals[dom]?.gen || 1),
    getSnapshot: () => cachedSnapshot || refreshSnapshot({ notify: false }),
    refreshSnapshot,
    findSlot,
    execAs,
    execRaw,
    checkDbRead,
    checkDbWrite,
    checkDwRead,
    checkDwWrite,
    checkMlRead,
    checkMlWrite,
    authorizeConfirmedLike,
    authorizeConfirmedDraft,
    vfsRead,
    vfsStat,
    vfsList,
    vfsWrite,
    transferLinearBuffer,
    crashDomain,
    revokeObj,
    revokeSlot,
    restoreDefaults,
    latchRo,
    rebootOs,
    runUseAfterMoveDemo,
    runAiSecurityDemo,
    execShellCommand,
    isDomainLazyIdle: (dom) => Boolean(isDomainLazyIdle?.(dom)),
  };
}
