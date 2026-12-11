// examples/alien_os/desktop/web/desktop_vault_runtime.mjs -- Shared Constants, CSPRNG Helpers &
// Zero-Import In-Process Wasm Executors (Node.js E2E fallback) for AlienKey Vault Bridge.

export const TE = new TextEncoder();
export const TD = new TextDecoder();
export const HEX64_RE = /^[0-9a-f]{64}$/;
export const DEMO_PASS = 'AlienKey-Demo-2026!';
export const STORAGE_KEY_SLOT0 = 'alienkey.vault.slot0.v2';
export const STORAGE_KEY_SLOT1 = 'alienkey.vault.slot1.v2';
export const STORAGE_KEY_ANCHOR = 'alienkey.vault.anchor.v2';
export const ARM_DELAY_MS = 400;

export function monoNowMs() {
  if (globalThis.performance && typeof globalThis.performance.now === 'function') {
    return globalThis.performance.now();
  }
  return Date.now();
}

export function randomHex(nBytes = 32) {
  if (!globalThis.crypto || typeof globalThis.crypto.getRandomValues !== 'function') {
    throw new Error('ERR_RNG: Web Crypto CSPRNG unavailable (fail closed)');
  }
  const b = new Uint8Array(nBytes);
  globalThis.crypto.getRandomValues(b);
  return Array.from(b, (x) => x.toString(16).padStart(2, '0')).join('');
}

export function hexToBytes(hex) {
  if (typeof hex !== 'string' || hex.length === 0 || (hex.length & 1) !== 0) return null;
  const out = new Uint8Array(hex.length >> 1);
  for (let i = 0; i < out.length; i++) {
    const v = parseInt(hex.slice(i * 2, i * 2 + 2), 16);
    if (Number.isNaN(v)) return null;
    out[i] = v;
  }
  return out;
}

export function el(tag, cls, text) {
  const node = document.createElement(tag);
  if (cls) node.className = cls;
  if (text !== undefined && text !== null) node.textContent = String(text);
  return node;
}

// Direct in-process zero-import executor used ONLY when Web Worker is unavailable (Node.js E2E).
export function createInProcVaultExec(wasmModule) {
  const inst = new WebAssembly.Instance(wasmModule, {});
  const e = inst.exports;
  if (typeof e.alien_lib_init === 'function') e.alien_lib_init();
  let lastNow = 0;
  let dead = false;
  const nextNow = () => { const n = Math.floor(Date.now()); lastNow = n > lastNow ? n : (lastNow + 1); return BigInt(lastNow); };
  const zeroFree = (p, len) => {
    try { if (len > 0 && p > 0) new Uint8Array(e.memory.buffer, p, len).fill(0); } catch (_) {}
    try { if (p > 0) e.alien_wasm_free(p); } catch (_) {}
  };
  const allocStr = (s) => {
    const bytes = TE.encode(s);
    const allocLen = bytes.length || 1;
    const p = Number(e.alien_wasm_alloc(allocLen));
    if (p <= 0) throw new Error('ERR_NOMEM: vaultd alloc failed');
    if (bytes.length > 0) new Uint8Array(e.memory.buffer, p, bytes.length).set(bytes);
    return { p, len: bytes.length, allocLen };
  };
  const callJson = (fn, cap0 = 65536) => {
    let cap = cap0;
    for (let t = 0; t < 6; t++) {
      const p = Number(e.alien_wasm_alloc(cap));
      if (p <= 0) throw new Error('ERR_NOMEM: vaultd out alloc failed');
      let r = -1;
      let out = null;
      try {
        r = Number(fn(p, cap));
        if (r >= 0) out = JSON.parse(TD.decode(new Uint8Array(e.memory.buffer, p, r).slice()));
      } finally {
        zeroFree(p, cap);
      }
      if (out !== null) return out;
      if (r < -1) { cap = -r + 128; continue; }
      throw new Error(`ERR_STATE: vaultd wasm rc=${r}`);
    }
    throw new Error('ERR_SIZE: vaultd buffer exceeded');
  };
  const withA = (ss, fn) => {
    const hs = [];
    try { for (const s of ss) hs.push(allocStr(s)); return fn(hs); } finally {
      for (const h of hs) zeroFree(h.p, h.allocLen);
    }
  };
  const run = (msg) => {
    if (msg.op === 'WIPE_AND_ACK') {
      const ack = typeof e.vlt_wasm_wipe_ack === 'function' ? Number(e.vlt_wasm_wipe_ack()) === 1 : true;
      try { if (typeof e.alien_wasm_reset === 'function') e.alien_wasm_reset(); } catch (_) {}
      dead = true;
      return { ok: true, op: 'WIPE_AND_ACK', acked: ack };
    }
    if (dead) return { ok: false, error: 'ERR_STATE: vaultd wiped' };
    const prod = BigInt(msg.prodKdf ? 1 : 0);
    const now = nextNow();
    try {
      if (msg.op === 'INIT_DEMO') {
        return withA([msg.pass, msg.seedHex], ([ap, as]) =>
          callJson((op, oc) => e.vlt_wasm_init_demo(ap.p, BigInt(ap.len), as.p, BigInt(as.len), prod, op, BigInt(oc))));
      }
      if (msg.op === 'UNLOCK_LIST') {
        return withA([msg.vaultHex, msg.expectedAnchorSha256 || '', msg.pass, msg.seedHex], ([ah, aa, ap, as]) =>
          callJson((op, oc) => e.vlt_wasm_unlock_list(
            ah.p, BigInt(ah.len), aa.p, BigInt(aa.len), ap.p, BigInt(ap.len), as.p, BigInt(as.len), prod, op, BigInt(oc))));
      }
      if (msg.op === 'ISSUE_REVEAL_RECEIPT') {
        return callJson((op, oc) => e.vlt_wasm_issue_reveal_receipt(BigInt(msg.entryId || 0), now, op, BigInt(oc)), 4096);
      }
      if (msg.op === 'REVEAL_OR_TOTP') {
        const cdom = Number.isInteger(msg.callerDom) ? msg.callerDom : 0;
        const rid = Number.isInteger(msg.receiptId) ? msg.receiptId : 0;
        return callJson((op, oc) => e.vlt_wasm_reveal_or_totp(BigInt(cdom), BigInt(msg.entryId || 0), BigInt(rid), now, op, BigInt(oc)), 16384);
      }
      if (msg.op === 'MINT_LEASE') {
        const adom = Number.isInteger(msg.agentDom) ? msg.agentDom : 0;
        return callJson((op, oc) => e.vlt_wasm_mint_lease(
          BigInt(adom), BigInt(msg.entryId || 0), BigInt(msg.authMode || 0), BigInt(msg.scopeTier || 1), now, op, BigInt(oc)), 4096);
      }
      if (msg.op === 'REVOKE_LEASE') {
        return callJson((op, oc) => e.vlt_wasm_revoke_lease(BigInt(msg.leaseId || 0), op, BigInt(oc)), 4096);
      }
      if (msg.op === 'BLIND_EXEC') {
        const adom = Number.isInteger(msg.agentDom) ? msg.agentDom : 0;
        const tf = msg.topFrame === 1 ? 1 : 0;
        return withA([msg.chalHex || '', msg.seedHex], ([ac, as]) =>
          callJson((op, oc) => e.vlt_wasm_blind_exec(
            BigInt(msg.leaseId || 0), BigInt(adom), BigInt(msg.entryId || 0), BigInt(msg.authMode || 0),
            BigInt(tf), ac.p, BigInt(ac.len), as.p, BigInt(as.len), now, op, BigInt(oc))));
      }
      return { ok: false, error: `ERR_NOSYS: ${msg.op}` };
    } catch (err) {
      try { e.vlt_wasm_wipe_ack(); } catch (_) {}
      try { if (typeof e.alien_wasm_reset === 'function') e.alien_wasm_reset(); } catch (_) {}
      dead = true;
      return { ok: false, error: `ERR_TRAP: ${String(err && err.message ? err.message : err)}` };
    }
  };
  return { run, terminate: () => { dead = true; } };
}

export function runInProcV2Lab(v2WasmModule, demoKind, seedHex, extra = {}) {
  const fnName = demoKind === 'rk1' ? 'vlt_v2_wasm_rk1_backup_demo'
    : (demoKind === 'hw_uv1' ? 'vlt_v2_wasm_hw_uv1_demo'
      : (demoKind === 'sync_relay' ? 'vlt_v2_wasm_sync_relay_demo'
        : (demoKind === 'pq_hybrid' ? 'vlt_v2_wasm_pq_hybrid_demo' : '')));
  const isCustom = demoKind === 'import_user' || demoKind === 'backup_export';
  if (!fnName && !isCustom) {
    return { ok: false, error: `ERR_NOSYS: unknown v2 demo ${String(demoKind)}` };
  }
  let ex = null;
  const outCap = 131072;
  let op2 = 0;
  const hs = [];
  const allocS = (s) => {
    const b = TE.encode(String(s || ''));
    const al = b.length || 1;
    const p = Number(ex.alien_wasm_alloc(al));
    if (p <= 0) throw new Error('ERR_NOMEM: vaultd_v2 alloc failed');
    if (b.length > 0) new Uint8Array(ex.memory.buffer, p, b.length).set(b);
    const h = { p, len: b.length, al, b };
    hs.push(h);
    return h;
  };
  try {
    const inst = new WebAssembly.Instance(v2WasmModule, {});
    ex = inst.exports;
    if (typeof ex.alien_lib_init === 'function') ex.alien_lib_init();
    if (typeof ex.alien_wasm_alloc !== 'function' || typeof ex.alien_wasm_free !== 'function' || !ex.memory) {
      return { ok: false, error: 'ERR_CORRUPT: vaultd_v2.wasm missing allocator/memory exports' };
    }
    op2 = Number(ex.alien_wasm_alloc(outCap));
    if (op2 <= 0) return { ok: false, error: 'ERR_NOMEM: vaultd_v2 alloc failed' };
    let n2 = -1;
    if (demoKind === 'import_user' && typeof ex.vlt_v2_wasm_import_user === 'function') {
      const af = allocS(extra.importFormat || 'csv');
      const at = allocS(extra.importText || '');
      n2 = Number(ex.vlt_v2_wasm_import_user(af.p, BigInt(af.len), at.p, BigInt(at.len), op2, BigInt(outCap)));
    } else if (demoKind === 'backup_export' && typeof ex.vlt_v2_wasm_backup_export_restore === 'function') {
      const ap = allocS(extra.backupPass || 'BackupPass#2026');
      const as = allocS(seedHex);
      const ac = allocS(extra.importText || '');
      n2 = Number(ex.vlt_v2_wasm_backup_export_restore(ap.p, BigInt(ap.len), as.p, BigInt(as.len), ac.p, BigInt(ac.len), op2, BigInt(outCap)));
    } else if (fnName && typeof ex[fnName] === 'function') {
      const as = allocS(seedHex);
      n2 = Number(ex[fnName](as.p, BigInt(as.len), op2, BigInt(outCap)));
    } else {
      return { ok: false, error: `ERR_CORRUPT: vaultd_v2.wasm missing required export ${fnName || demoKind}` };
    }
    return (n2 >= 0 && n2 <= outCap)
      ? JSON.parse(TD.decode(new Uint8Array(ex.memory.buffer, op2, n2).slice()))
      : { ok: false, error: `ERR_STATE: vaultd_v2 rc=${n2}` };
  } catch (err) {
    return { ok: false, error: `ERR_TRAP: ${String(err?.message || err)}` };
  } finally {
    for (const h of hs) {
      try { h.b.fill(0); } catch (_) {}
      if (ex && ex.memory) {
        try { if (h.p > 0) new Uint8Array(ex.memory.buffer, h.p, h.al).fill(0); } catch (_) {}
        try { if (h.p > 0 && typeof ex.alien_wasm_free === 'function') ex.alien_wasm_free(h.p); } catch (_) {}
      }
    }
    if (ex && ex.memory) {
      try { if (op2 > 0) new Uint8Array(ex.memory.buffer, op2, outCap).fill(0); } catch (_) {}
      try { if (op2 > 0 && typeof ex.alien_wasm_free === 'function') ex.alien_wasm_free(op2); } catch (_) {}
      try { if (typeof ex.alien_wasm_reset === 'function') ex.alien_wasm_reset(); } catch (_) {}
      try { new Uint8Array(ex.memory.buffer).fill(0); } catch (_) {}
    }
  }
}
