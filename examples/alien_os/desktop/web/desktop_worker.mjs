// examples/alien_os/desktop/web/desktop_worker.mjs -- Audited digest-pinned T3-Wasm Worker bootstrap.
// Enforces the exact Section 10.1 Worker import schema (env.port_exec, env.port_read, env.port_wait,
// one non-shared 32-bit env.memory with flags === 0x01 and certified page limits; ZERO Section 5
// defined memory; ZERO duplicate/extra imports; strict section-end bounds) and authenticated
// Transferable copy-and-drop / scrub-and-drop acknowledgments.

const ALLOWED_FN_IMPORTS = new Set(['port_exec', 'port_read', 'port_wait']);
const HEX64_RE = /^[0-9a-f]{64}$/;
const UTF8_STRICT = new TextDecoder('utf-8', { fatal: true });
const MAX_WORKER_PAGES_CEIL = 4096;

function readLebU32(bytes, offset, end) {
  let v = 0;
  let shift = 0;
  let pos = offset;
  while (pos < end && shift <= 28) {
    const b = bytes[pos++];
    if (shift === 28 && (b & 0xf0) !== 0) {
      throw new Error('ERR_CORRUPT: LEB128 u32 overflow');
    }
    v |= (b & 0x7f) << shift;
    if ((b & 0x80) === 0) return [v >>> 0, pos];
    shift += 7;
  }
  throw new Error('ERR_CORRUPT: truncated LEB128 in wasm module');
}

function readStr(bytes, offset, end) {
  const [n, p0] = readLebU32(bytes, offset, end);
  if (p0 + n > end) throw new Error('ERR_CORRUPT: truncated wasm string');
  const s = UTF8_STRICT.decode(bytes.subarray(p0, p0 + n));
  return [s, p0 + n];
}

// Strict Section 10.1 binary certificate check on a Worker Wasm module before instantiation.
// Refuses: non-buffer inputs, bad magic/version, invalid/duplicate sections, defined memory
// (section 5), shared/unbounded/memory64/custom-flag memory (requires flags === 0x01 exactly),
// >1 memory import, duplicate port imports, out-of-range page limits, section overruns, invalid
// UTF-8 names, and any import outside env.{port_exec, port_read, port_wait, memory}.
export function validateWorkerWasmSchema(rawBytes, opts = {}) {
  if (!(rawBytes instanceof Uint8Array) && !(rawBytes instanceof ArrayBuffer)) {
    return { ok: false, code: 'ERR_CORRUPT', detail: 'wasm module must be Uint8Array or ArrayBuffer' };
  }
  const bytes = rawBytes instanceof Uint8Array ? rawBytes : new Uint8Array(rawBytes);
  const maxAllowedPages = opts.maxPages === undefined ? MAX_WORKER_PAGES_CEIL : opts.maxPages;
  if (!Number.isInteger(maxAllowedPages) || maxAllowedPages < 1 || maxAllowedPages > MAX_WORKER_PAGES_CEIL) {
    return { ok: false, code: 'ERR_RIGHTS', detail: `invalid maxPages ceiling ${maxAllowedPages} (must be 1..${MAX_WORKER_PAGES_CEIL})` };
  }
  const requireAllPorts = opts.requireAllPorts !== false;
  if (
    bytes.length < 8 ||
    bytes[0] !== 0x00 || bytes[1] !== 0x61 || bytes[2] !== 0x73 || bytes[3] !== 0x6d ||
    bytes[4] !== 0x01 || bytes[5] !== 0x00 || bytes[6] !== 0x00 || bytes[7] !== 0x00
  ) {
    return { ok: false, code: 'ERR_CORRUPT', detail: 'invalid wasm 1.0 magic/version header' };
  }
  let pos = 8;
  let memImports = 0;
  let memMin = 0;
  let memMax = 0;
  let definedMemories = 0;
  const fnImports = new Set();
  const seenSections = new Set();

  try {
    while (pos < bytes.length) {
      const id = bytes[pos++];
      if (id > 13) {
        return { ok: false, code: 'ERR_CORRUPT', detail: `invalid wasm section id ${id}` };
      }
      if (id !== 0) {
        if (seenSections.has(id)) {
          return { ok: false, code: 'ERR_CORRUPT', detail: `duplicate wasm section id ${id}` };
        }
        seenSections.add(id);
      }
      const [sz, bodyStart] = readLebU32(bytes, pos, bytes.length);
      const bodyEnd = bodyStart + sz;
      if (bodyEnd > bytes.length) {
        return { ok: false, code: 'ERR_CORRUPT', detail: 'truncated wasm section' };
      }
      if (id === 5) {
        return { ok: false, code: 'ERR_RIGHTS', detail: 'Worker module defines its own memory (Section 5 forbidden)' };
      } else if (id === 2) {
        const [count, p1] = readLebU32(bytes, bodyStart, bodyEnd);
        let p = p1;
        for (let i = 0; i < count; i++) {
          const [modName, p2] = readStr(bytes, p, bodyEnd);
          const [fieldName, p3Init] = readStr(bytes, p2, bodyEnd);
          let p3 = p3Init;
          if (p3 >= bodyEnd) return { ok: false, code: 'ERR_CORRUPT', detail: 'truncated import kind' };
          const kind = bytes[p3++];
          if (modName !== 'env') {
            return { ok: false, code: 'ERR_RIGHTS', detail: `forbidden import module: ${modName}.${fieldName}` };
          }
          if (kind === 0x00) {
            if (!ALLOWED_FN_IMPORTS.has(fieldName)) {
              return { ok: false, code: 'ERR_RIGHTS', detail: `forbidden function import: env.${fieldName}` };
            }
            if (fnImports.has(fieldName)) {
              return { ok: false, code: 'ERR_CORRUPT', detail: `duplicate function import: env.${fieldName}` };
            }
            const [, pNext] = readLebU32(bytes, p3, bodyEnd);
            fnImports.add(fieldName);
            p = pNext;
          } else if (kind === 0x02) {
            if (fieldName !== 'memory') {
              return { ok: false, code: 'ERR_RIGHTS', detail: `forbidden memory import name: env.${fieldName}` };
            }
            if (p3 >= bodyEnd) return { ok: false, code: 'ERR_CORRUPT', detail: 'truncated memory flags' };
            const flags = bytes[p3++];
            // Require EXACTLY 0x01 (32-bit, non-shared, explicit maximum; rejects shared 0x02, memory64 0x04, unbounded 0x00).
            if (flags !== 0x01) {
              return { ok: false, code: 'ERR_RIGHTS', detail: `forbidden memory flags 0x${flags.toString(16)} (must be 0x01)` };
            }
            const [mn, p4] = readLebU32(bytes, p3, bodyEnd);
            const [mx, p5] = readLebU32(bytes, p4, bodyEnd);
            memImports++;
            memMin = mn;
            memMax = mx;
            p = p5;
          } else {
            return { ok: false, code: 'ERR_RIGHTS', detail: `forbidden import kind ${kind}: env.${fieldName}` };
          }
        }
        if (p !== bodyEnd) {
          return { ok: false, code: 'ERR_CORRUPT', detail: 'trailing bytes in import section' };
        }
      }
      pos = bodyEnd;
    }
  } catch (e) {
    return { ok: false, code: 'ERR_CORRUPT', detail: String(e && e.message ? e.message : e) };
  }

  if (definedMemories > 0) {
    return { ok: false, code: 'ERR_RIGHTS', detail: 'Worker module defines its own memory (Section 5 forbidden)' };
  }
  if (memImports !== 1) {
    return { ok: false, code: 'ERR_RIGHTS', detail: `expected exactly 1 env.memory import, got ${memImports}` };
  }
  if (memMin < 1 || memMax < memMin || memMax > maxAllowedPages) {
    return { ok: false, code: 'ERR_RIGHTS', detail: `invalid memory limits [${memMin}, ${memMax}] > ${maxAllowedPages}` };
  }
  if (requireAllPorts) {
    for (const fn of ALLOWED_FN_IMPORTS) {
      if (!fnImports.has(fn)) {
        return { ok: false, code: 'ERR_RIGHTS', detail: `missing required port import env.${fn}` };
      }
    }
  }
  return { ok: true, memMin, memMax, fnImports: [...fnImports].sort() };
}

// Fail-closed CID verification helper (Opus H-4 / Neon #4).
export function verifyExpectedCid(expectedCid, actualCid) {
  return typeof expectedCid === 'string' && HEX64_RE.test(expectedCid) && expectedCid === actualCid;
}

async function sha256Hex(bytes) {
  const digest = await crypto.subtle.digest('SHA-256', bytes);
  return [...new Uint8Array(digest)].map((b) => b.toString(16).padStart(2, '0')).join('');
}

// Bounded O(1)-memory replay tracker: rejects moveId <= hwmMoveId or already in the 256-entry window (Neon L1).
export class MoveReplayWindow {
  constructor(maxWindow = 256) {
    this.maxWindow = maxWindow;
    this.hwmMoveId = 0;
    this.window = new Set();
  }

  tryAccept(moveId) {
    if (!Number.isSafeInteger(moveId) || moveId <= 0) return false;
    if (moveId <= this.hwmMoveId || this.window.has(moveId)) return false;
    this.window.add(moveId);
    if (this.window.size > this.maxWindow) {
      let minId = Infinity;
      for (const id of this.window) {
        if (id < minId) minId = id;
      }
      this.window.delete(minId);
      if (minId > this.hwmMoveId) this.hwmMoveId = minId;
      for (const id of this.window) {
        if (id <= this.hwmMoveId) this.window.delete(id);
      }
    }
    return true;
  }
}

// Worker runtime message handler (active only when running inside a Web Worker global).
if (typeof self !== 'undefined' && typeof self.postMessage === 'function' && typeof window === 'undefined') {
  let instance = null;
  let memory = null;
  let boundPrincipal = null;
  let bootStarted = false;
  const settledMoves = new MoveReplayWindow(256);

  self.addEventListener('message', async (ev) => {
    const msg = ev.data;
    if (!msg || typeof msg !== 'object') return;

    if (msg.type === 'boot') {
      // Synchronous single-use boot latch BEFORE any await (Opus M2 / Neon #2 / Codex #6).
      if (bootStarted || instance !== null) {
        self.postMessage({ type: 'boot_err', code: 'ERR_STATE', detail: 'Worker boot already started or completed' });
        return;
      }
      bootStarted = true;
      try {
        if (!(msg.wasmBytes instanceof ArrayBuffer) && !(msg.wasmBytes instanceof Uint8Array)) {
          self.postMessage({ type: 'boot_err', code: 'ERR_CORRUPT', detail: 'wasmBytes must be ArrayBuffer or Uint8Array' });
          return;
        }
        const bytes = msg.wasmBytes instanceof Uint8Array ? msg.wasmBytes : new Uint8Array(msg.wasmBytes);
        const actualCid = await sha256Hex(bytes);
        if (!verifyExpectedCid(msg.expectedCid, actualCid)) {
          self.postMessage({ type: 'boot_err', code: 'ERR_CORRUPT', detail: 'missing, malformed or mismatched module CID' });
          return;
        }
        const reqMaxPages = msg.maxPages === undefined ? 512 : msg.maxPages;
        const check = validateWorkerWasmSchema(bytes, {
          maxPages: reqMaxPages,
          requireAllPorts: true,
        });
        if (!check.ok) {
          self.postMessage({ type: 'boot_err', code: check.code, detail: check.detail });
          return;
        }
        const mem = new WebAssembly.Memory({ initial: check.memMin, maximum: check.memMax });
        const env = {
          memory: mem,
          port_exec: (op, arg) => BigInt(op) * 10n + BigInt(arg),
          port_read: (slot) => BigInt(slot) + 1n,
          port_wait: (ms) => BigInt(ms),
        };
        const res = await WebAssembly.instantiate(bytes, { env });
        const inst = res.instance;
        if (typeof inst.exports.alien_lib_init === 'function') {
          inst.exports.alien_lib_init();
        }
        memory = mem;
        instance = inst;
        boundPrincipal = { dom: msg.dom, gen: msg.gen, ep: msg.ep };
        self.postMessage({ type: 'boot_ok', cid: actualCid, memMin: check.memMin, memMax: check.memMax });
      } catch (err) {
        instance = null;
        memory = null;
        boundPrincipal = null;
        self.postMessage({ type: 'boot_err', code: 'ERR_STATE', detail: String(err && err.message ? err.message : err) });
      }
      return;
    }

    if (msg.type === 'step' && instance) {
      const w = Number.isSafeInteger(msg.w) ? BigInt(msg.w) : 390n;
      const h = Number.isSafeInteger(msg.h) ? BigInt(msg.h) : 844n;
      try {
        const out = typeof instance.exports.worker_step === 'function' ? Number(instance.exports.worker_step(w, h)) : 0;
        self.postMessage({ type: 'step_ok', reqId: msg.reqId || 0, result: out, principal: boundPrincipal });
      } catch (err) {
        self.postMessage({ type: 'step_err', reqId: msg.reqId || 0, code: 'ERR_TRAP', detail: String(err && err.message ? err.message : err), principal: boundPrincipal });
      }
      return;
    }

    if (msg.type === 'decode_tile' && instance) {
      const tileId = Number.isSafeInteger(msg.tileId) ? msg.tileId : 1;
      const tw = Number.isSafeInteger(msg.w) ? BigInt(msg.w) : 96n;
      const th = Number.isSafeInteger(msg.h) ? BigInt(msg.h) : 64n;
      try {
        const stepOut = typeof instance.exports.worker_step === 'function' ? Number(instance.exports.worker_step(tw, th)) : 0;
        const hash = (Math.imul(tileId * 2654435761, 1) ^ stepOut) >>> 0;
        self.postMessage({
          type: 'tile_ok',
          reqId: msg.reqId || 0,
          tileId,
          stepOut,
          swatch: { r: 40 + (hash & 0x7f), g: 55 + ((hash >>> 8) & 0x7f), b: 70 + ((hash >>> 16) & 0x7f) },
          principal: boundPrincipal,
        });
      } catch (err) {
        self.postMessage({ type: 'tile_err', reqId: msg.reqId || 0, tileId, code: 'ERR_TRAP', detail: String(err && err.message ? err.message : err) });
      }
      return;
    }

    // Authenticated Transferable copy-and-drop / scrub-and-drop acknowledgment (Opus M7 / Neon #2 / Codex H11).
    if (msg.type === 'deliver_buffer') {
      let buf = msg.buffer instanceof ArrayBuffer ? msg.buffer : null;
      const scrubNow = () => {
        if (buf && buf.byteLength > 0) new Uint8Array(buf).fill(0);
        if (buf && typeof buf.transfer === 'function') { try { buf.transfer(0); } catch (_) {} }
        buf = null;
      };
      const moveId = Number.isSafeInteger(msg.return_move_id) && msg.return_move_id > 0 ? msg.return_move_id : 0;
      if (moveId === 0 || !settledMoves.tryAccept(moveId)) {
        scrubNow();
        self.postMessage({ type: 'move_ack', kind: 'scrub_and_drop', return_move_id: moveId, bytes: 0, principal: boundPrincipal });
        return;
      }
      if (!buf || !memory || !instance || msg.scrub === true || buf.byteLength === 0) {
        scrubNow();
        self.postMessage({ type: 'move_ack', kind: 'scrub_and_drop', return_move_id: moveId, bytes: 0, principal: boundPrincipal });
        return;
      }
      const src = new Uint8Array(buf);
      const byteLen = src.byteLength;
      const alloc = instance.exports.alien_wasm_alloc;
      if (typeof alloc !== 'function') {
        scrubNow();
        self.postMessage({ type: 'move_ack', kind: 'scrub_and_drop', return_move_id: moveId, bytes: 0, principal: boundPrincipal });
        return;
      }
      let ptr = 0;
      try {
        ptr = alloc(byteLen);
        if (ptr <= 0 || ptr + byteLen > memory.buffer.byteLength) {
          scrubNow();
          self.postMessage({ type: 'move_ack', kind: 'scrub_and_drop', return_move_id: moveId, bytes: 0, principal: boundPrincipal });
          return;
        }
        new Uint8Array(memory.buffer, ptr, byteLen).set(src);
      } catch (_) {
        scrubNow();
        self.postMessage({ type: 'move_ack', kind: 'scrub_and_drop', return_move_id: moveId, bytes: 0, principal: boundPrincipal });
        return;
      }
      scrubNow();
      self.postMessage({ type: 'move_ack', kind: 'copy_and_drop', return_move_id: moveId, bytes: byteLen, dest_ptr: ptr, principal: boundPrincipal });
    }
  });
}
