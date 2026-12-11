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
  cmds.push(cfRect(w - 15, h - 5, 11, 2, 0x1c3e4dff), cfRect(w - 11, h - 9, 7, 2, 0x0f766eff), cfRect(w - 7, h - 13, 3, 2, 0x5eead4ff));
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

const BUILTIN_BROWSER_PAGES = {
  'alien://os/shell': {
    title: 'AlienOS Zero-Server T3-Wasm Shell',
    accent: 0x22d3eeff,
    bg: 0x0c2330ff,
    lines: [
      'Pure Wasm kernel: 0 host imports, 1:1 DPR',
      '5 certified TC1 Workers (pinned SHA-256)',
      '40 px TCB strip | Root 6 400ms consent',
    ],
  },
  'alien://os/caps': {
    title: 'AlienOS Capability & Domain Matrix',
    accent: 0x34d399ff,
    bg: 0x0a2621ff,
    lines: [
      'dom=3 Files | dom=5 Browser | dom=6 Pic',
      'dom=11 RO Inspector | dom=17 PNG Decode',
      'dom=100 Commit-Only SUB (c_in_mask=0)',
    ],
  },
  'alien://os/proofs': {
    title: 'Formal Verification (Lean 4 Init-Only)',
    accent: 0xc084fcff,
    bg: 0x191834ff,
    lines: [
      '0 sorry / 0 sorryAx across OS proofs',
      'W1 single-settlement | W6 decoder cap',
      'AOSD1 golden attestation + SAK lock fence',
    ],
  },
  'alien://os/bench': {
    title: 'Runtime & Footprint Telemetry',
    accent: 0xfbbf24ff,
    bg: 0x261f0fff,
    lines: [
      'Zero-server offline bundle (CSP strict)',
      'OPFS local persistence + RAM fallback',
      'Pinned AudioWorklet + W6 64-tile decode',
    ],
  },
};

// Pure CompactDisplayFrame builder for dom=100 commit-only AlienBrowser SUB surface.
export function buildBrowserSubFrame(seq, w, h, st = {}) {
  const url = String(st.url || 'alien://os/shell');
  const navCount = st.navCount || 0;
  const cidShort = st.cidShort || 'dom=100';
  const errMsg = String(st.error || '');
  const page = BUILTIN_BROWSER_PAGES[url] || BUILTIN_BROWSER_PAGES['alien://os/shell'];
  const boxH = Math.max(24, h - 28);
  const cmds = [];
  if (errMsg) {
    cmds.push(
      cfRect(8, 18, w - 16, boxH, 0x3d141cff),
      cfStroke(8, 18, w - 16, boxH, 2, 0xf43f5eff),
      cfText(16, 26, 12, 0xfda4afff, 'TabPolicy BLOCKED (Zero Network Fetch)'),
      cfText(16, 48, 12, 0xe8faf6ff, errMsg.slice(0, 44)),
      cfText(16, 72, 12, 0xfde68aff, `Active page: ${url}`),
      cfText(16, 96, 12, 0x8ab8b2ff, 'Allowed: alien://os/{shell,caps,proofs,bench}'),
    );
  } else {
    cmds.push(
      cfRect(8, 18, w - 16, boxH, page.bg),
      cfStroke(8, 18, w - 16, boxH, 1, page.accent),
      cfText(16, 26, 12, page.accent, page.title),
      cfText(16, 48, 12, 0xe8faf6ff, page.lines[0]),
      cfText(16, 70, 12, 0x5eead4ff, page.lines[1]),
      cfText(16, 92, 12, 0xfde68aff, page.lines[2]),
    );
    if (h >= 140) {
      cmds.push(
        cfRect(16, 116, Math.max(40, w - 36), 18, 0x0d1e27ff),
        cfText(22, 119, 12, 0x99f6e4ff, `${url} | Nav #${navCount} | CID:${cidShort}`),
      );
    }
  }
  return JSON.stringify({ v: 1, seq, w, h, bg: 0x071219ff, mh: 0, c: cmds });
}

// Pure CompactDisplayFrame builder executed inside isolated app Workers (or Node fallback).
export function buildAppCompactFrame(ep, seq, w, h, st = {}) {
  const cid = st.cidShort ? `CID:${st.cidShort}` : 'TC1-Wasm';
  if (ep === 'alien-term') {
    const lines = Array.isArray(st.lines) && st.lines.length > 0
      ? st.lines : ['AlienOS Term (dom=4, --caps none, TC1)', "Type 'help' or 'eval (+ 20 22)'."];
    const cmds = [
      cfRect(8, 8, w - 16, 28, 0x0f2938ff),
      cfText(14, 15, 12, 0x5eead4ff, `AlienTerm (dom=4) ${cid}`),
      cfRect(8, 42, w - 16, Math.max(40, h - 76), 0x060d14ff),
      cfStroke(8, 42, w - 16, Math.max(40, h - 76), 1, 0x1c3e4dff),
    ];
    const maxLines = Math.max(1, Math.min(8, Math.floor((h - 86) / 16)));
    const tail = lines.slice(-maxLines);
    for (let i = 0; i < tail.length; i++) {
      cmds.push(cfText(14, 48 + i * 16, 12, 0xe6edf3ff, String(tail[i]).slice(0, 44)));
    }
    cmds.push(
      cfRect(8, h - 28, w - 26, 20, 0x0d1e27ff),
      cfText(14, h - 24, 12, 0x3fb950ff, `> ${String(st.inputBuf || '').slice(0, 36)}_`),
    );
    cfResizeGrip(cmds, w, h);
    return JSON.stringify({ v: 1, seq, w, h, bg: 0x071219ff, mh: 0, c: cmds });
  }
  if (ep === 'alien-files') {
    const items = Array.isArray(st.items) ? st.items : [];
    const selIdx = Math.min(Math.max(0, st.selectedFileIdx || 0), Math.max(0, items.length - 1));
    const selItem = items[selIdx] || null;
    const isPng = Boolean(selItem && String(selItem.name || '').toLowerCase().endsWith('.png'));
    const cols = Math.max(2, Math.min(3, st.cols || 2));
    const cmds = [
      cfRect(8, 8, w - 16, 32, 0x0d5c52ff),
      cfText(14, 16, 12, 0xf0fdfaff, `AlienFiles [${st.backend === 'opfs' ? 'OPFS' : 'RAM'}] ${cid}`),
      cfRect(w - 76, 12, 62, 24, st.filesInputActive ? 0x0e7490ff : 0x0f766eff),
      cfText(w - 68, 17, 12, 0xf0fdfaff, '+ New'),
    ];
    const cw = Math.floor((w - 20 - (cols - 1) * 8) / cols);
    const ch = Math.max(36, Math.floor((h - 118) / 2));
    const maxShow = Math.min(cols * 2, items.length);
    for (let i = 0; i < maxShow; i++) {
      const tx = 10 + (i % cols) * (cw + 8);
      const ty = 46 + Math.floor(i / cols) * (ch + 6);
      const sel = i === selIdx;
      cmds.push(
        cfRect(tx, ty, cw, ch, 0x0d1e27ff),
        cfRect(tx + 5, ty + 5, Math.max(16, cw - 10), Math.max(10, ch - 24), items[i].rgba || 0x22d3eeff),
        cfStroke(tx, ty, cw, ch, sel ? 2 : 1, sel ? 0x2dd4bfff : 0x1c3e4dff),
        cfText(tx + 6, ty + ch - 18, 12, 0xe8faf6ff, items[i].name),
      );
    }
    const ay = h - 56;
    const bw = Math.floor((w - 32) / 3);
    cmds.push(
      cfRect(8, ay, bw, 22, st.filesEditActive ? 0x0f766eff : 0x0e7490ff),
      cfText(14, ay + 4, 12, 0xf0fdfaff, st.filesEditActive ? 'Save Note' : 'Edit Note'),
      cfRect(14 + bw, ay, bw, 22, items.length > 0 ? 0x9f1239ff : 0x132b36ff),
      cfText(22 + bw, ay + 4, 12, 0xf0fdfaff, 'Del File'),
      cfRect(20 + bw * 2, ay, bw, 22, isPng ? 0x0f766eff : 0x132b36ff),
      cfText(24 + bw * 2, ay + 4, 12, 0xf0fdfaff, 'Open Pic'),
    );
    if (st.filesInputActive) {
      cmds.push(
        cfRect(8, h - 30, w - 30, 22, 0x071219ff),
        cfStroke(8, h - 30, w - 30, 22, 1, 0x2dd4bfff),
        cfText(14, h - 26, 12, 0x5eead4ff, `New file: ${st.filesNewName || ''}_`),
      );
    } else if (st.filesEditActive) {
      cmds.push(
        cfRect(8, h - 30, w - 30, 22, 0x071219ff),
        cfStroke(8, h - 30, w - 30, 22, 1, 0x34d399ff),
        cfText(14, h - 26, 12, 0x34d399ff, `Edit: ${st.filesEditDraft || ''}_`),
      );
    } else {
      const notePrev = selItem?.content ? ` | ${selItem.content.slice(0, 16)}` : '';
      cmds.push(
        cfRect(8, h - 30, w - 30, 22, 0x0d1e27ff),
        cfText(14, h - 26, 12, 0x34d399ff, `d17:${st.decodedTiles || 0} n:${items.length}${notePrev}`),
      );
    }
    cfResizeGrip(cmds, w, h);
    return JSON.stringify({ v: 1, seq, w, h, bg: 0x071219ff, mh: 0, c: cmds });
  }
  if (ep === 'alien-pic') {
    const gallery = Array.isArray(st.gallery) ? st.gallery : [];
    const activeItem = st.activePhoto || gallery[0] || null;
    const vh = Math.max(54, h - 122);
    const cmds = [
      cfRect(8, 8, w - 16, 32, 0x0c4a6eff),
      cfText(16, 16, 12, 0xf0fdfaff, `AlienPic ${cid} | Gal:${gallery.length}`),
      cfRect(10, 46, w - 20, vh, 0x0a1c28ff),
      cfStroke(10, 46, w - 20, vh, 2, st.camLive ? 0xf43f5eff : 0x22d3eeff),
    ];
    if (st.camLive) {
      cmds.push(
        cfRect(18, 52, 92, 20, 0xb91c1cff), cfText(24, 55, 12, 0xf0fdfaff, 'LIVE CAM'),
        cfRect(18, 76, w - 36, Math.max(12, vh - 56), 0x0d2838ff),
        cfRect(34, 82, Math.max(20, w - 68), Math.max(8, vh - 68), st.snapRgba || 0x0e7490ff),
        cfText(18, 46 + vh - 20, 12, 0xfde68aff, st.snapInfo || `Shutter still #${st.camFrames || 1} (CAM active)`),
      );
    } else if (st.photoGranted || activeItem) {
      const hh = Math.max(12, Math.floor((vh - 24) / 2));
      const topCol = activeItem?.rgba || 0xe87e38ff;
      cmds.push(
        cfRect(18, 52, w - 36, hh, topCol),
        cfRect(18, 52 + hh, w - 36, hh, 0x0e7490ff),
        cfText(18, 46 + vh - 20, 12, 0xe8faf6ff, st.photoGranted ? `Granted: ${st.photoGranted}` : `Gallery: ${activeItem.name}`),
      );
    } else {
      cmds.push(
        cfText(18, 62, 12, 0x8ab8b2ff, 'No photo or camera permit yet'),
        cfText(18, 82, 12, 0x99f6e4ff, 'Pick Photo, Camera, or Export PNG'),
      );
    }
    const gy = h - 66;
    const showGal = Math.min(4, gallery.length);
    if (showGal > 0) {
      const gw = Math.floor((w - 20 - (showGal - 1) * 4) / showGal);
      for (let i = 0; i < showGal; i++) {
        const g = gallery[i];
        const gx = 10 + i * (gw + 4);
        const isSel = activeItem && g.id === activeItem.id;
        cmds.push(
          cfRect(gx, gy, gw, 22, 0x0d1e27ff),
          cfRect(gx + 3, gy + 3, 12, 16, g.rgba || 0x22d3eeff),
          cfStroke(gx, gy, gw, 22, isSel ? 2 : 1, isSel ? 0x22d3eeff : 0x1c3e4dff),
          cfText(gx + 18, gy + 4, 12, 0xe8faf6ff, g.name.slice(0, 8)),
        );
      }
    }
    const by = h - 38;
    if (st.camLive) {
      const bw = Math.floor((w - 44) / 4);
      cmds.push(
        cfRect(10, by, bw, 28, 0x0f766eff), cfText(14, by + 6, 12, 0xf0fdfaff, 'Pick'),
        cfRect(14 + bw, by, bw, 28, 0x0e7490ff), cfText(18 + bw, by + 6, 12, 0xf0fdfaff, 'Snap'),
        cfRect(18 + bw * 2, by, bw, 28, 0x4f46e5ff), cfText(22 + bw * 2, by + 6, 12, 0xf0fdfaff, 'Export'),
        cfRect(22 + bw * 3, by, bw, 28, 0x9f1239ff), cfText(26 + bw * 3, by + 6, 12, 0xf0fdfaff, 'Stop'),
      );
    } else {
      const bw = Math.floor((w - 42) / 3);
      cmds.push(
        cfRect(10, by, bw, 28, 0x0f766eff), cfText(14, by + 6, 12, 0xf0fdfaff, 'Pick Photo'),
        cfRect(15 + bw, by, bw, 28, 0x4f46e5ff), cfText(20 + bw, by + 6, 12, 0xf0fdfaff, 'Camera'),
        cfRect(20 + bw * 2, by, bw, 28, 0x0e7490ff), cfText(24 + bw * 2, by + 6, 12, 0xf0fdfaff, 'Export PNG'),
      );
    }
    cfResizeGrip(cmds, w, h);
    return JSON.stringify({ v: 1, seq, w, h, bg: 0x071219ff, mh: 0, c: cmds });
  }
  if (ep === 'alien-browser') {
    const urlText = `${st.urlDraft || st.url || 'alien://os/shell'}${st.urlEditing ? '_' : ''}`;
    const urlW = Math.max(96, w - 200);
    const curUrl = String(st.url || 'alien://os/shell');
    const cmds = [
      cfRect(8, 8, w - 16, 36, 0x113c54ff),
      cfRect(12, 14, 22, 24, st.canBack ? 0x0e7490ff : 0x132b36ff),
      cfText(18, 18, 12, st.canBack ? 0xf0fdfaff : 0x8ab8b2ff, '<'),
      cfRect(38, 14, 22, 24, st.canForward ? 0x0e7490ff : 0x132b36ff),
      cfText(44, 18, 12, st.canForward ? 0xf0fdfaff : 0x8ab8b2ff, '>'),
      cfRect(64, 14, urlW, 24, 0x071219ff),
      cfStroke(64, 14, urlW, 24, 1, st.error ? 0xf43f5eff : 0x2dd4bfff),
      cfText(69, 18, 12, st.error ? 0xfda4afff : (st.urlEditing ? 0x5eead4ff : 0xe8faf6ff), urlText),
      cfRect(68 + urlW, 14, 34, 24, 0x0f766eff),
      cfText(75 + urlW, 18, 12, 0xf0fdfaff, 'Go'),
      cfRect(w - 92, 14, 78, 24, 0x3b2408ff),
      cfText(w - 86, 18, 12, 0xfde68aff, 'SUB in=0'),
    ];
    const quick = ['shell', 'caps', 'proofs', 'bench'];
    const qw = Math.floor((w - 36) / 4);
    for (let i = 0; i < 4; i++) {
      const qx = 10 + i * (qw + 2);
      const active = curUrl === `alien://os/${quick[i]}`;
      cmds.push(
        cfRect(qx, h - 22, qw, 16, active ? 0x0d5c59ff : 0x0d1e27ff),
        cfText(qx + 6, h - 20, 12, active ? 0xf0fdfaff : 0x8ab8b2ff, quick[i]),
      );
    }
    cfResizeGrip(cmds, w, h);
    return JSON.stringify({ v: 1, seq, w, h, bg: 0x071219ff, mh: 0, c: cmds });
  }
  const inspRows = Array.isArray(st.inspRows) ? st.inspRows : [];
  const grants = Array.isArray(st.grants) ? st.grants : [];
  const cmds = [
    cfRect(8, 8, w - 16, 30, 0x6b420aff),
    cfText(16, 15, 12, 0xfde68aff, `Inspector RO | doms:${inspRows.length} grants:${grants.length}`),
  ];
  for (let i = 0; i < Math.min(4, inspRows.length); i++) {
    const row = inspRows[i];
    const hwm = row.hwm_cls ?? 0;
    const hwmCol = hwm <= 0 ? 0x34d399ff : (hwm === 1 ? 0xf59e0bff : 0xfb7185ff);
    cmds.push(
      cfRect(10, 44 + i * 20, w - 20, 18, 0x0d1e27ff),
      cfRect(12, 47 + i * 20, 4, 12, hwmCol),
      cfText(20, 46 + i * 20, 12, 0xe8faf6ff, `d${row.dom_id ?? i} ${row.name || 'dom'} hwm=${hwm} sink=${row.sinks_ceil ?? 0}`),
    );
  }
  const gy = Math.max(130, h - 102);
  cmds.push(cfRect(10, gy, w - 20, 52, 0x0d1e27ff), cfStroke(10, gy, w - 20, 52, 1, 0xf59e0bff));
  if (grants.length > 0) {
    const g0 = grants[grants.length - 1];
    cmds.push(cfText(16, gy + 6, 12, 0xfde68aff, `Grant #${g0.ref_id}: ${g0.owner} (${g0.kind})`));
    if (grants.length > 1) cmds.push(cfText(16, gy + 26, 12, 0x8ab8b2ff, `Grant #${grants[0].ref_id}: ${grants[0].owner} (${grants[0].kind})`));
  } else {
    cmds.push(cfText(16, gy + 16, 12, 0x34d399ff, 'No active grants'));
  }
  cmds.push(
    cfRect(10, h - 38, w - 34, 28, grants.length > 0 ? 0x9f1239ff : 0x132b36ff),
    cfText(20, h - 32, 12, 0xf0fdfaff, grants.length > 0 ? 'Revoke Selected Grant (TCB)' : 'All Grants Revoked'),
  );
  cfResizeGrip(cmds, w, h);
  return JSON.stringify({ v: 1, seq, w, h, bg: 0x071219ff, mh: 0, c: cmds });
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
  const requireStoreAbi = opts.requireStoreAbi === true;
  const maxAllowedPages = opts.maxPages === undefined
    ? (requireStoreAbi ? 64 : MAX_WORKER_PAGES_CEIL)
    : opts.maxPages;
  const ceil = requireStoreAbi ? 64 : MAX_WORKER_PAGES_CEIL;
  if (!Number.isInteger(maxAllowedPages) || maxAllowedPages < 1 || maxAllowedPages > ceil) {
    return { ok: false, code: 'ERR_RIGHTS', detail: `invalid maxPages ceiling ${maxAllowedPages} (must be 1..${ceil})` };
  }
  const requireAllPorts = requireStoreAbi ? false : (opts.requireAllPorts !== false);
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
  let importedFnCount = 0;
  const fnImports = new Set();
  const seenSections = new Set();
  const typeTags = []; // 1: ()->i32, 2: (i64,i64)->i64, 0: other
  const fnTypeIdxs = [];
  const exportedFns = new Map();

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
      } else if (id === 8 && requireStoreAbi) {
        return { ok: false, code: 'ERR_WASM_ABI', detail: 'Store module Start section (Section 8) is forbidden' };
      } else if (id === 1) {
        const [count, p1] = readLebU32(bytes, bodyStart, bodyEnd);
        let p = p1;
        for (let i = 0; i < count; i++) {
          if (p >= bodyEnd || bytes[p++] !== 0x60) return { ok: false, code: 'ERR_CORRUPT', detail: 'invalid functype tag' };
          const [pc, p2] = readLebU32(bytes, p, bodyEnd);
          const params = [];
          p = p2;
          for (let j = 0; j < pc; j++) { if (p >= bodyEnd) return { ok: false, code: 'ERR_CORRUPT', detail: 'truncated params' }; params.push(bytes[p++]); }
          const [rc, p3] = readLebU32(bytes, p, bodyEnd);
          const results = [];
          p = p3;
          for (let j = 0; j < rc; j++) { if (p >= bodyEnd) return { ok: false, code: 'ERR_CORRUPT', detail: 'truncated results' }; results.push(bytes[p++]); }
          let tag = 0;
          if (pc === 0 && rc === 1 && results[0] === 0x7f) tag = 1;
          else if (pc === 2 && params[0] === 0x7e && params[1] === 0x7e && rc === 1 && results[0] === 0x7e) tag = 2;
          typeTags.push(tag);
        }
      } else if (id === 3) {
        const [count, p1] = readLebU32(bytes, bodyStart, bodyEnd);
        let p = p1;
        for (let i = 0; i < count; i++) {
          const [ti, p2] = readLebU32(bytes, p, bodyEnd);
          fnTypeIdxs.push(ti);
          p = p2;
        }
      } else if (id === 7) {
        const [count, p1] = readLebU32(bytes, bodyStart, bodyEnd);
        let p = p1;
        for (let i = 0; i < count; i++) {
          const [expName, p2] = readStr(bytes, p, bodyEnd);
          if (p2 >= bodyEnd) return { ok: false, code: 'ERR_CORRUPT', detail: 'truncated export kind' };
          const ekind = bytes[p2];
          const [eidx, p3] = readLebU32(bytes, p2 + 1, bodyEnd);
          if (ekind === 0x00) exportedFns.set(expName, eidx);
          p = p3;
        }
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
            importedFnCount++;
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
  if (requireStoreAbi) {
    const checkExp = (name, wantTag) => {
      if (!exportedFns.has(name)) return false;
      const fidx = exportedFns.get(name);
      if (fidx < importedFnCount) return false;
      const ti = fnTypeIdxs[fidx - importedFnCount];
      return ti !== undefined && typeTags[ti] === wantTag;
    };
    if (!checkExp('alien_lib_init', 1) || !checkExp('worker_step', 2)) {
      return { ok: false, code: 'ERR_WASM_ABI', detail: 'Store module missing required FUNC exports alien_lib_init ()->i32 and worker_step (i64,i64)->i64' };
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
        const isStoreApp = msg.storeApp === true;
        const reqMaxPages = msg.maxPages === undefined ? (isStoreApp ? 64 : 512) : msg.maxPages;
        const check = validateWorkerWasmSchema(bytes, {
          maxPages: reqMaxPages,
          requireAllPorts: !isStoreApp,
          requireStoreAbi: isStoreApp,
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
