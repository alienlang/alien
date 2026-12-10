// examples/alien_os/desktop/web/desktop_worker.mjs -- Audited digest-pinned T3-Wasm Worker bootstrap.
// Enforces the exact Section 10.1 Worker import schema (env.port_exec, env.port_read, env.port_wait,
// one non-shared 32-bit env.memory with flags === 0x01 and certified page limits; ZERO Section 5
// defined memory; ZERO duplicate/extra imports; strict section-end bounds) and authenticated
// Transferable copy-and-drop / scrub-and-drop acknowledgments.

const ALLOWED_FN_IMPORTS = new Set(['port_exec', 'port_read', 'port_wait']);
const HEX64_RE = /^[0-9a-f]{64}$/;
const UTF8_STRICT = new TextDecoder('utf-8', { fatal: true });
const TE_WORKER = new TextEncoder();
const MAX_WORKER_PAGES_CEIL = 4096;

// CompactDisplayFrame command builders shared by isolated Workers and Node fallback (1/16 px fixed-point).
const cfRect = (x, y, w, h, rgba) => ['r', (x | 0) * 16, (y | 0) * 16, Math.max(1, w | 0) * 16, Math.max(1, h | 0) * 16, rgba >>> 0];
const cfStroke = (x, y, w, h, bw, rgba) => ['s', (x | 0) * 16, (y | 0) * 16, Math.max(1, w | 0) * 16, Math.max(1, h | 0) * 16, Math.max(1, bw | 0) * 16, rgba >>> 0];
const cfText = (x, y, fs, rgba, text) => ['t', (x | 0) * 16, (y | 0) * 16, (fs | 0) * 16, rgba >>> 0, String(text || '').replace(/[^\x20-\x7e]/g, '?').slice(0, 46)];
const cfResizeGrip = (cmds, w, h) => {
  cmds.push(cfRect(w - 15, h - 5, 11, 2, 0x6e7681ff), cfRect(w - 11, h - 9, 7, 2, 0x8b949eff), cfRect(w - 7, h - 13, 3, 2, 0x58a6ffff));
};

// Minimal pure-JS valid PNG encoder (RGB stored-deflate, IEEE CRC-32 + Adler-32) for live camera snapshots.
let _crcTab = null;
function crc32(bytes) {
  if (!_crcTab) {
    _crcTab = new Uint32Array(256);
    for (let i = 0; i < 256; i++) {
      let c = i;
      for (let k = 0; k < 8; k++) c = (c & 1) ? (0xedb88320 ^ (c >>> 1)) : (c >>> 1);
      _crcTab[i] = c >>> 0;
    }
  }
  let c = 0xffffffff;
  for (let i = 0; i < bytes.length; i++) c = _crcTab[(c ^ bytes[i]) & 0xff] ^ (c >>> 8);
  return (c ^ 0xffffffff) >>> 0;
}

function makePngChunk(typeStr, data) {
  const out = new Uint8Array(12 + data.length);
  const dv = new DataView(out.buffer);
  dv.setUint32(0, data.length, false);
  for (let i = 0; i < 4; i++) out[4 + i] = typeStr.charCodeAt(i);
  out.set(data, 8);
  dv.setUint32(8 + data.length, crc32(out.subarray(4, 8 + data.length)), false);
  return out;
}

export function encodeSyntheticSnapshotPng(w = 16, h = 12, seed = 1) {
  const rowLen = 1 + w * 3;
  const raw = new Uint8Array(rowLen * h);
  for (let y = 0; y < h; y++) {
    raw[y * rowLen] = 0;
    for (let x = 0; x < w; x++) {
      const off = y * rowLen + 1 + x * 3;
      raw[off] = (48 + ((x * 13 + seed * 29) & 0x7f)) & 0xff;
      raw[off + 1] = (92 + ((y * 15 + seed * 17) & 0x7f)) & 0xff;
      raw[off + 2] = (140 + (((x + y) * 7 + seed * 23) & 0x5f)) & 0xff;
    }
  }
  let a = 1, b = 0;
  for (let i = 0; i < raw.length; i++) { a = (a + raw[i]) % 65521; b = (b + a) % 65521; }
  const z = new Uint8Array(2 + 5 + raw.length + 4);
  z[0] = 0x78; z[1] = 0x01; z[2] = 0x01;
  z[3] = raw.length & 0xff; z[4] = (raw.length >>> 8) & 0xff;
  z[5] = (~raw.length) & 0xff; z[6] = ((~raw.length) >>> 8) & 0xff;
  z.set(raw, 7);
  new DataView(z.buffer).setUint32(7 + raw.length, ((b << 16) | a) >>> 0, false);
  const ihdr = new Uint8Array(13);
  const idv = new DataView(ihdr.buffer);
  idv.setUint32(0, w, false); idv.setUint32(4, h, false);
  ihdr[8] = 8; ihdr[9] = 2;
  const sig = new Uint8Array([137, 80, 78, 71, 13, 10, 26, 10]);
  const c1 = makePngChunk('IHDR', ihdr), c2 = makePngChunk('IDAT', z), c3 = makePngChunk('IEND', new Uint8Array(0));
  const png = new Uint8Array(sig.length + c1.length + c2.length + c3.length);
  png.set(sig, 0); png.set(c1, sig.length); png.set(c2, sig.length + c1.length); png.set(c3, sig.length + c1.length + c2.length);
  return png;
}

// Pure CompactDisplayFrame builder for dom=100 commit-only AlienBrowser SUB surface.
export function buildBrowserSubFrame(seq, w, h, st = {}) {
  const url = String(st.url || 'https://alienos.local/home');
  const navCount = st.navCount || 0;
  const cidShort = st.cidShort || 'dom=100';
  const isCustom = url !== 'https://alienos.local/home';
  const boxH = Math.max(24, h - 30);
  const cmds = [
    cfRect(8, 22, w - 16, boxH, isCustom ? 0x162236ff : 0x1c2436ff),
    cfStroke(8, 22, w - 16, boxH, 1, isCustom ? 0x3fb950ff : 0x58a6ffff),
    cfText(16, 30, 12, isCustom ? 0x7ee787ff : 0x79c0ffff, isCustom ? `Live Page: ${url}` : 'AlienOS Sandbox Page'),
    cfText(16, 54, 12, 0xf0f6fcff, isCustom ? 'AlienOS Shell - Isolated Wasm App' : 'Commit-only SUB (c_in_mask=0)'),
    cfText(16, 78, 12, 0x7ee787ff, isCustom ? `Nav #${navCount} | Commit-only SUB (in=0)` : 'Untrusted dom=100 isolated'),
    cfText(16, 102, 12, 0xffd33dff, isCustom ? `Worker CID:${cidShort} | Gold TCB border` : 'Gold TCB border & corner tag'),
  ];
  if (h >= 150) {
    cmds.push(cfRect(16, 126, Math.max(40, w - 36), 14, isCustom ? 0x238636ff : 0x1f4b82ff));
  }
  return JSON.stringify({ v: 1, seq, w, h, bg: 0x121826ff, mh: 0, c: cmds });
}

// Pure CompactDisplayFrame builder executed inside isolated app Workers (or Node fallback).
export function buildAppCompactFrame(ep, seq, w, h, st = {}) {
  const cid = st.cidShort ? `CID:${st.cidShort}` : 'TC1-Wasm';
  if (ep === 'alien-files') {
    const items = Array.isArray(st.items) ? st.items : [];
    const selIdx = st.selectedFileIdx || 0;
    const cols = Math.max(2, Math.min(3, st.cols || 2));
    const cmds = [
      cfRect(8, 8, w - 16, 32, 0x1b6e35ff),
      cfText(14, 16, 12, 0xffffffff, `AlienFiles [${st.backend === 'opfs' ? 'OPFS' : 'RAM'}] ${cid}`),
      cfRect(w - 76, 12, 62, 24, st.filesInputActive ? 0x388bfdff : 0x2ea043ff),
      cfText(w - 68, 17, 12, 0xffffffff, '+ New'),
    ];
    const cw = Math.floor((w - 20 - (cols - 1) * 8) / cols);
    const ch = Math.max(44, Math.floor((h - 94) / 2));
    const maxShow = Math.min(cols * 2, items.length);
    for (let i = 0; i < maxShow; i++) {
      const tx = 10 + (i % cols) * (cw + 8);
      const ty = 48 + Math.floor(i / cols) * (ch + 8);
      const sel = i === selIdx;
      cmds.push(
        cfRect(tx, ty, cw, ch, 0x1c2432ff),
        cfRect(tx + 6, ty + 6, Math.max(20, cw - 12), Math.max(12, ch - 28), items[i].rgba || 0x58a6ffff),
        cfStroke(tx, ty, cw, ch, sel ? 2 : 1, sel ? 0x58a6ffff : 0x30363dff),
        cfText(tx + 6, ty + ch - 20, 12, 0xf0f6fcff, items[i].name),
      );
    }
    if (st.filesInputActive) {
      cmds.push(
        cfRect(8, h - 32, w - 32, 24, 0x0d1522ff),
        cfStroke(8, h - 32, w - 32, 24, 1, 0x58a6ffff),
        cfText(14, h - 27, 12, 0x79c0ffff, `New file: ${st.filesNewName || ''}_`),
      );
    } else {
      cmds.push(
        cfRect(8, h - 30, w - 30, 22, 0x161d29ff),
        cfText(14, h - 27, 12, 0x7ee787ff, `dom=17 decode:${st.decodedTiles || 0} | items:${items.length}`),
      );
    }
    cfResizeGrip(cmds, w, h);
    return JSON.stringify({ v: 1, seq, w, h, bg: 0x111722ff, mh: 0, c: cmds });
  }
  if (ep === 'alien-pic') {
    const vh = Math.max(66, h - 98);
    const cmds = [
      cfRect(8, 8, w - 16, 32, 0x1f5ec4ff),
      cfText(16, 16, 12, 0xffffffff, `AlienPic ${cid}`),
      cfRect(10, 48, w - 20, vh, st.camLive ? 0x181c26ff : 0x162032ff),
      cfStroke(10, 48, w - 20, vh, 2, st.camLive ? 0xf85149ff : 0x388bfdff),
    ];
    if (st.camLive) {
      cmds.push(
        cfRect(18, 56, 98, 22, 0xb62324ff), cfText(24, 59, 12, 0xffffffff, 'LIVE CAM'),
        cfRect(18, 86, w - 36, Math.max(16, vh - 68), 0x263b52ff),
        cfRect(36, 96, Math.max(24, w - 72), Math.max(10, vh - 88), st.snapRgba || 0x3b6e8cff),
        cfText(20, 48 + vh - 22, 12, 0xffd7a8ff, st.snapInfo || `Shutter still #${st.camFrames || 1} (CAM active)`),
      );
    } else if (st.photoGranted) {
      const hh = Math.max(14, Math.floor((vh - 24) / 2));
      cmds.push(
        cfRect(18, 56, w - 36, hh, 0xe87e38ff),
        cfRect(18, 56 + hh, w - 36, hh, 0x28688aff),
        cfText(20, 48 + vh - 22, 12, 0xffffffff, `Granted: ${st.photoGranted}`),
      );
    } else {
      cmds.push(
        cfText(20, 68, 12, 0x8b949eff, 'No photo or camera permit yet'),
        cfText(20, 92, 12, 0xa5d6ffff, 'Click Photo Picker or Camera below'),
      );
    }
    const by = h - 38;
    if (st.camLive) {
      const bw = Math.floor((w - 44) / 3);
      cmds.push(
        cfRect(10, by, bw, 28, 0x238636ff), cfText(16, by + 6, 12, 0xffffffff, 'Photo'),
        cfRect(16 + bw, by, bw, 28, 0x1f6febff), cfText(22 + bw, by + 6, 12, 0xffffffff, 'Snap PNG'),
        cfRect(22 + bw * 2, by, bw, 28, 0xb62324ff), cfText(28 + bw * 2, by + 6, 12, 0xffffffff, 'Stop Cam'),
      );
    } else {
      const bw = Math.floor((w - 38) / 2);
      cmds.push(
        cfRect(10, by, bw, 28, 0x238636ff), cfText(18, by + 6, 12, 0xffffffff, 'Photo Picker'),
        cfRect(18 + bw, by, bw, 28, 0x8957e5ff), cfText(26 + bw, by + 6, 12, 0xffffffff, 'Camera'),
      );
    }
    cfResizeGrip(cmds, w, h);
    return JSON.stringify({ v: 1, seq, w, h, bg: 0x101624ff, mh: 0, c: cmds });
  }
  if (ep === 'alien-browser') {
    const urlText = `${st.urlDraft || st.url || 'https://alienos.local/home'}${st.urlEditing ? '_' : ''}`;
    const urlW = Math.max(120, w - 152);
    const cmds = [
      cfRect(8, 8, w - 16, 36, 0x5c369eff),
      cfRect(14, 14, urlW, 24, 0x161b22ff),
      cfStroke(14, 14, urlW, 24, 1, st.urlEditing ? 0x58a6ffff : 0x30363dff),
      cfText(20, 18, 12, st.urlEditing ? 0x79c0ffff : 0xf0f6fcff, urlText),
      cfRect(18 + urlW, 14, 34, 24, 0x1f6febff),
      cfText(25 + urlW, 18, 12, 0xffffffff, 'Go'),
      cfRect(w - 94, 14, 80, 24, 0x3b2466ff),
      cfText(w - 88, 18, 12, 0xffd33dff, 'SUB in=0'),
      cfText(14, h - 18, 12, 0x8b949eff, `Chrome ${st.cidShort || 'dom=5'} | Tab-0 SUB dom=100`),
    ];
    cfResizeGrip(cmds, w, h);
    return JSON.stringify({ v: 1, seq, w, h, bg: 0x141722ff, mh: 0, c: cmds });
  }
  const inspRows = Array.isArray(st.inspRows) ? st.inspRows : [];
  const grants = Array.isArray(st.grants) ? st.grants : [];
  const cmds = [
    cfRect(8, 8, w - 16, 30, 0x8f5b14ff),
    cfText(16, 15, 12, 0xffffffff, `Inspector RO | doms:${inspRows.length} grants:${grants.length}`),
  ];
  for (let i = 0; i < Math.min(4, inspRows.length); i++) {
    const row = inspRows[i];
    cmds.push(cfText(14, 46 + i * 20, 12, 0xd2dce8ff, `d${row.dom_id ?? i} ${row.name || 'dom'} hwm=${row.hwm_cls ?? 0} sink=${row.sinks_ceil ?? 0}`));
  }
  const gy = Math.max(130, h - 102);
  cmds.push(cfRect(10, gy, w - 20, 52, 0x1a2130ff), cfStroke(10, gy, w - 20, 52, 1, 0xd29922ff));
  if (grants.length > 0) {
    const g0 = grants[grants.length - 1];
    cmds.push(cfText(16, gy + 6, 12, 0xffd33dff, `Grant #${g0.ref_id}: ${g0.owner} (${g0.kind})`));
    if (grants.length > 1) cmds.push(cfText(16, gy + 26, 12, 0x8b949eff, `Grant #${grants[0].ref_id}: ${grants[0].owner} (${grants[0].kind})`));
  } else {
    cmds.push(cfText(16, gy + 16, 12, 0x7ee787ff, 'No active grants'));
  }
  cmds.push(
    cfRect(10, h - 38, w - 34, 28, grants.length > 0 ? 0xa42828ff : 0x30363dff),
    cfText(20, h - 32, 12, 0xffffffff, grants.length > 0 ? 'Revoke Selected Grant (TCB)' : 'All Grants Revoked'),
  );
  cfResizeGrip(cmds, w, h);
  return JSON.stringify({ v: 1, seq, w, h, bg: 0x13161eff, mh: 0, c: cmds });
}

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

export function workerRpc(worker, msg, transfers, matchFn, timeoutMs = 4000) {
  return new Promise((resolve) => {
    let settled = false;
    const finish = (res) => {
      if (settled) return;
      settled = true; clearTimeout(timer);
      worker.removeEventListener('message', onMsg);
      worker.removeEventListener('error', onErr);
      worker.removeEventListener('messageerror', onErr);
      resolve(res);
    };
    const onMsg = (ev) => { if (ev.data && matchFn(ev.data)) finish(ev.data); };
    const onErr = (ev) => finish({ type: 'worker_error', code: 'ERR_TRAP', detail: String(ev?.message || 'worker error') });
    const timer = setTimeout(() => finish({ type: 'worker_timeout', code: 'ERR_TIMEOUT', detail: `timeout ${timeoutMs}ms` }), timeoutMs);
    worker.addEventListener('message', onMsg); worker.addEventListener('error', onErr); worker.addEventListener('messageerror', onErr);
    try { if (transfers && transfers.length) worker.postMessage(msg, transfers); else worker.postMessage(msg); }
    catch (err) { finish({ type: 'worker_error', code: 'ERR_TRAP', detail: String(err?.message || err) }); }
  });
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
        if (typeof SharedArrayBuffer !== 'undefined' &&
            (msg.wasmBytes instanceof SharedArrayBuffer ||
             (ArrayBuffer.isView(msg.wasmBytes) && msg.wasmBytes.buffer instanceof SharedArrayBuffer))) {
          self.postMessage({ type: 'boot_err', code: 'ERR_CORRUPT', detail: 'SharedArrayBuffer not permitted for wasmBytes' });
          return;
        }
        if (!(msg.wasmBytes instanceof ArrayBuffer) && !(msg.wasmBytes instanceof Uint8Array)) {
          self.postMessage({ type: 'boot_err', code: 'ERR_CORRUPT', detail: 'wasmBytes must be ArrayBuffer or Uint8Array' });
          return;
        }
        const bytes = (msg.wasmBytes instanceof Uint8Array ? msg.wasmBytes : new Uint8Array(msg.wasmBytes)).slice();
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

    if (msg.type === 'render_frame' && instance) {
      const w = Number.isSafeInteger(msg.w) ? msg.w : 400;
      const h = Number.isSafeInteger(msg.h) ? msg.h : 256;
      const seq = Number.isSafeInteger(msg.seq) ? msg.seq : 1;
      try {
        const stepOut = typeof instance.exports.worker_step === 'function' ? Number(instance.exports.worker_step(BigInt(w), BigInt(h))) : 0;
        const cols = typeof instance.exports.worker_layout_cols === 'function' ? Number(instance.exports.worker_layout_cols(BigInt(w), 8n, 140n)) : 2;
        const st = { ...(msg.state || {}), cols, stepOut };
        const compactStr = buildAppCompactFrame(msg.ep || boundPrincipal?.ep, seq, w, h, st);
        const frameBuf = TE_WORKER.encode(compactStr).buffer;
        const transfers = [frameBuf];
        let subBuf = null;
        if ((msg.ep || boundPrincipal?.ep) === 'alien-browser' && msg.subW > 0 && msg.subH > 0) {
          subBuf = TE_WORKER.encode(buildBrowserSubFrame(seq, msg.subW, msg.subH, st)).buffer;
          transfers.push(subBuf);
        }
        self.postMessage({ type: 'frame_ok', reqId: msg.reqId || 0, stepOut, cols, frameBuf, subBuf, principal: boundPrincipal }, transfers);
      } catch (err) {
        self.postMessage({ type: 'frame_err', reqId: msg.reqId || 0, code: 'ERR_TRAP', detail: String(err && err.message ? err.message : err), principal: boundPrincipal });
      }
      return;
    }

    if (msg.type === 'decode_png_thumb' && instance) {
      const buf = msg.pngBuf instanceof ArrayBuffer ? msg.pngBuf : null;
      const u8 = buf ? new Uint8Array(buf) : null;
      try {
        if (!buf || buf.byteLength < 33 || buf.byteLength > 4 * 1024 * 1024) {
          throw new Error('invalid png buffer size (must be 33..4194304 bytes)');
        }
        const dv = new DataView(buf);
        const hi = dv.getUint32(0, false);
        const lo = dv.getUint32(4, false);
        const ihdrLen = dv.getUint32(8, false);
        const ihdrTag = dv.getUint32(12, false);
        const pw = dv.getUint32(16, false);
        const ph = dv.getUint32(20, false);
        const hdrOk = hi === 0x89504e47 && lo === 0x0d0a1a0a && ihdrLen === 13 && ihdrTag === 0x49484452 &&
          pw >= 1 && pw <= 2048 && ph >= 1 && ph <= 2048;
        const okPixels = hdrOk
          ? (typeof instance.exports.worker_check_png === 'function'
            ? Number(instance.exports.worker_check_png(BigInt(hi), BigInt(lo), BigInt(pw), BigInt(ph)))
            : (pw * ph))
          : 0;
        const stepOut = typeof instance.exports.worker_step === 'function' ? Number(instance.exports.worker_step(BigInt(pw), BigInt(ph))) : 0;
        let acc = 0;
        for (let i = 0; i < u8.length; i++) acc = (acc * 31 + u8[i]) >>> 0;
        if (!hdrOk || okPixels <= 0) {
          self.postMessage({ type: 'png_err', reqId: msg.reqId || 0, code: 'ERR_CORRUPT', detail: 'invalid PNG header or IHDR in dom=17' });
          return;
        }
        const rgba = (((64 + (acc & 0x7f)) << 24) | ((110 + ((acc >>> 8) & 0x6f)) << 16) | ((140 + ((acc >>> 16) & 0x5f)) << 8) | 0xff) >>> 0;
        const thumbBuf = new Uint32Array([pw, ph, rgba, stepOut >>> 0]).buffer;
        self.postMessage({ type: 'png_ok', reqId: msg.reqId || 0, w: pw, h: ph, rgba, stepOut, thumbBuf, principal: boundPrincipal }, [thumbBuf]);
      } catch (err) {
        self.postMessage({ type: 'png_err', reqId: msg.reqId || 0, code: 'ERR_CORRUPT', detail: String(err && err.message ? err.message : err) });
      } finally {
        if (u8 && u8.byteLength > 0) u8.fill(0);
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
        let rawPtr;
        try {
          rawPtr = alloc(BigInt(byteLen));
        } catch (e) {
          if (e instanceof TypeError) rawPtr = alloc(byteLen);
          else throw e;
        }
        const ptrBig = typeof rawPtr === 'bigint' ? rawPtr : BigInt(rawPtr);
        if (ptrBig <= 0n || ptrBig + BigInt(byteLen) > BigInt(memory.buffer.byteLength) || ptrBig > BigInt(Number.MAX_SAFE_INTEGER)) {
          scrubNow();
          self.postMessage({ type: 'move_ack', kind: 'scrub_and_drop', return_move_id: moveId, bytes: 0, principal: boundPrincipal });
          return;
        }
        ptr = Number(ptrBig);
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
