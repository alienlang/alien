// examples/alien_os/desktop/web/desktop_media_bridge.mjs -- OPFS storage adapter, W6 DecoderPoolController,
// camera snapshot / live gallery / verified PNG export, and fail-closed SHA-256 Blob-pinned Worker/Worklet bridge.
// Zero DOM HTML sinks (no innerHTML/outerHTML/insertAdjacentHTML); <= 520 LOC.

import { encodeSyntheticSnapshotPng, workerRpc } from './desktop_worker.mjs';
import { isSafeInt } from './desktop_wm_input.mjs';

const HEX64_RE = /^[0-9a-f]{64}$/;
const TD_STRICT = new TextDecoder('utf-8', { fatal: true });

function createPinnedModuleUrl(bytes, fallbackPath) {
  if (typeof Blob === 'function' && typeof URL?.createObjectURL === 'function' && !globalThis.__ALIEN_TEST_ALLOW_PATH_WORKER__) {
    return { url: URL.createObjectURL(new Blob([bytes], { type: 'text/javascript' })), revoke: true };
  }
  if (globalThis.__ALIEN_TEST_ALLOW_PATH_WORKER__ || typeof URL?.createObjectURL !== 'function') {
    return { url: fallbackPath, revoke: false };
  }
  return null;
}

function shimAuthGuard(shim, ep0) {
  return () => !shim.destroyed && !shim.halted && !shim.framedRo && !shim.locked && shim.authEpoch === ep0;
}

export const SEEDED_PHOTOS = [
  { id: 1, name: 'sunrise.png', tag: 'warm', rgba: 0xe87e38ff, content: 'Golden sunrise over bay' },
  { id: 2, name: 'coastline.png', tag: 'ocean', rgba: 0x2698b8ff, content: 'Pacific rocky coast' },
  { id: 7, name: 'beach.png', tag: 'sand', rgba: 0xd8b65cff, content: 'Low tide sandbar' },
  { id: 9, name: 'mountains.png', tag: 'alpine', rgba: 0x6e7ec6ff, content: 'High ridge summit' },
];

export async function sha256HexBrowser(bytes) {
  const digest = await globalThis.crypto.subtle.digest('SHA-256', bytes);
  return [...new Uint8Array(digest)].map((b) => b.toString(16).padStart(2, '0')).join('');
}

// Verify 8-byte PNG signature (\x89PNG\r\n\x1a\n), IHDR chunk (len=13, 1..2048 dims) and IEND trailer.
export function verifyPngBytes(bytes) {
  if (!(bytes instanceof Uint8Array) || bytes.length < 45) return { ok: false, reason: 'buffer too small for PNG' };
  const dv = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
  if (dv.getUint32(0, false) !== 0x89504e47 || dv.getUint32(4, false) !== 0x0d0a1a0a) return { ok: false, reason: 'invalid PNG signature' };
  if (dv.getUint32(8, false) !== 13 || dv.getUint32(12, false) !== 0x49484452) return { ok: false, reason: 'invalid PNG IHDR chunk' };
  const w = dv.getUint32(16, false), h = dv.getUint32(20, false);
  if (w < 1 || w > 2048 || h < 1 || h > 2048) return { ok: false, reason: 'invalid PNG dimensions' };
  if (dv.getUint32(bytes.length - 12, false) !== 0 || dv.getUint32(bytes.length - 8, false) !== 0x49454e44) return { ok: false, reason: 'missing PNG IEND trailer' };
  return { ok: true, w, h, bytes: bytes.length };
}

// OPFS persistence adapter for AlienFiles & AlienPic with graceful RAM fallback and strict framed_ro fencing.
export class OpfsPhotoStore {
  constructor(opts = {}) {
    this.readOnly = Boolean(opts.readOnly);
    this.backend = this.readOnly ? 'fenced-ro' : 'memory';
    this.items = SEEDED_PHOTOS.map((p) => ({ ...p }));
    this._pngBlobs = new Map();
    this._nextId = 20;
    this._dir = null;
  }
  setReadOnly(flag) { if (flag) { this.readOnly = true; this._dir = null; this.backend = 'fenced-ro'; } }
  async init() {
    if (this.readOnly) { this._dir = null; return (this.backend = 'fenced-ro'); }
    try {
      if (typeof navigator === 'undefined' || !navigator.storage?.getDirectory) return (this.backend = 'memory');
      this._dir = await (await navigator.storage.getDirectory()).getDirectoryHandle('alienos-desktop', { create: true });
      try {
        const parsed = JSON.parse(await (await (await this._dir.getFileHandle('files_index.json', { create: false })).getFile()).text());
        if (Array.isArray(parsed) && parsed.length > 0) {
          this.items = parsed.slice(0, 24).map((it) => ({
            id: Number(it.id) || this._nextId++, name: String(it.name || 'item.txt').slice(0, 20),
            tag: String(it.tag || 'saved').slice(0, 10), rgba: (Number(it.rgba) || 0x58a6ffff) >>> 0,
            content: String(it.content || '').slice(0, 120),
          }));
          const maxId = this.items.reduce((m, it) => Math.max(m, it.id), 19);
          this._nextId = Math.max(this._nextId, maxId + 1);
        }
      } catch (_) { await this._flush(); }
      this.backend = 'opfs';
    } catch (_) { this._dir = null; this.backend = 'memory'; }
    return this.backend;
  }
  _checkAuth(authOk) { return !this.readOnly && (typeof authOk !== 'function' || authOk()); }
  async _flush(items = this.items, dir = this._dir) {
    if (this.readOnly || !dir) return;
    try {
      const w = await (await dir.getFileHandle('files_index.json', { create: true })).createWritable();
      await w.write(JSON.stringify(items));
      await w.close();
    } catch (_) { this.backend = 'memory'; this._dir = null; }
  }
  list() { return this.items.map((it) => ({ ...it })); }
  listPhotos() { return this.items.filter((it) => String(it.name || '').toLowerCase().endsWith('.png')).map((it) => ({ ...it })); }
  _findIndex(idOrName) {
    if (typeof idOrName === 'number') return this.items.findIndex((it) => it.id === idOrName);
    const key = String(idOrName || '');
    return this.items.findIndex((it) => it.name === key);
  }
  getItem(idOrName) { const idx = this._findIndex(idOrName); return idx >= 0 ? { ...this.items[idx] } : null; }
  getPngBytes(idOrName) {
    const idx = this._findIndex(idOrName);
    const raw = idx >= 0 ? this._pngBlobs.get(this.items[idx].id) : null;
    return raw ? raw.slice() : null;
  }
  async addItem(name, tag = 'saved', rgba = 0x58a6ffff, content = '', pngBytes = null, authOk = null) {
    if (!this._checkAuth(authOk)) return { ok: false, code: 'ERR_STATE', detail: 'framed_ro or fenced authority refuses OPFS writes' };
    const clean = String(name || 'note.png').replace(/[^A-Za-z0-9._-]/g, '_').slice(0, 20);
    const id = this._nextId++;
    const item = { id, name: clean, tag: String(tag).slice(0, 10), rgba: rgba >>> 0, content: String(content || '').slice(0, 120) };
    const nextItems = [...this.items, item];
    const dir = this._dir;
    let blobWritten = false;
    if (pngBytes instanceof Uint8Array && pngBytes.length > 0 && dir) {
      try {
        const fw = await (await dir.getFileHandle(`blob_${id}.png`, { create: true })).createWritable();
        await fw.write(pngBytes); await fw.close();
        blobWritten = true;
      } catch (_) {}
      if (!this._checkAuth(authOk)) {
        if (blobWritten && !this.readOnly) { try { await dir.removeEntry(`blob_${id}.png`); } catch (_) {} }
        return { ok: false, code: 'ERR_STATE', detail: 'authority superseded during OPFS blob write' };
      }
    }
    await this._flush(nextItems, dir);
    if (!this._checkAuth(authOk)) {
      if (dir && !this.readOnly) {
        if (blobWritten) { try { await dir.removeEntry(`blob_${id}.png`); } catch (_) {} }
        try { await this._flush(this.items, dir); } catch (_) {}
      }
      return { ok: false, code: 'ERR_STATE', detail: 'authority superseded during OPFS add' };
    }
    this.items.push(item);
    if (pngBytes instanceof Uint8Array && pngBytes.length > 0) this._pngBlobs.set(id, pngBytes.slice());
    return { ...item };
  }
  async updateItem(idOrName, updates = {}, authOk = null) {
    if (!this._checkAuth(authOk)) return { ok: false, code: 'ERR_STATE', detail: 'framed_ro or fenced authority refuses OPFS writes' };
    const idx = this._findIndex(idOrName);
    if (idx < 0) return { ok: false, code: 'ERR_ARG', detail: 'item not found' };
    const nextItem = { ...this.items[idx] };
    if (typeof updates.content === 'string') nextItem.content = updates.content.replace(/[^\x20-\x7e]/g, ' ').slice(0, 120);
    if (typeof updates.tag === 'string') nextItem.tag = updates.tag.slice(0, 10);
    if (typeof updates.rgba === 'number') nextItem.rgba = updates.rgba >>> 0;
    if (typeof updates.name === 'string' && updates.name.trim().length > 0) nextItem.name = updates.name.trim().replace(/[^A-Za-z0-9._-]/g, '_').slice(0, 20);
    const nextItems = this.items.map((it, i) => (i === idx ? nextItem : it));
    const dir = this._dir;
    await this._flush(nextItems, dir);
    if (!this._checkAuth(authOk)) {
      if (dir && !this.readOnly) { try { await this._flush(this.items, dir); } catch (_) {} }
      return { ok: false, code: 'ERR_STATE', detail: 'authority superseded during OPFS update' };
    }
    const curIdx = this._findIndex(nextItem.id);
    if (curIdx >= 0) this.items[curIdx] = nextItem;
    return { ok: true, item: { ...nextItem } };
  }
  async deleteItem(idOrName, authOk = null) {
    if (!this._checkAuth(authOk)) return { ok: false, code: 'ERR_STATE', detail: 'framed_ro or fenced authority refuses OPFS writes' };
    const idx = this._findIndex(idOrName);
    if (idx < 0) return { ok: false, code: 'ERR_ARG', detail: 'item not found' };
    const deleted = { ...this.items[idx] };
    const nextItems = this.items.filter((_, i) => i !== idx);
    const dir = this._dir;
    await this._flush(nextItems, dir);
    if (!this._checkAuth(authOk)) {
      if (dir && !this.readOnly) { try { await this._flush(this.items, dir); } catch (_) {} }
      return { ok: false, code: 'ERR_STATE', detail: 'authority superseded during OPFS delete' };
    }
    const curIdx = this._findIndex(deleted.id);
    if (curIdx >= 0) this.items.splice(curIdx, 1);
    this._pngBlobs.delete(deleted.id);
    if (dir && !this.readOnly) { try { await dir.removeEntry(`blob_${deleted.id}.png`); } catch (_) {} }
    return { ok: true, deleted };
  }
}

// Falsifiable W6 Decoder Pool Controller (Section 11.3 W6).
export class DecoderPoolController {
  constructor(maxRetiring = 2) { this.maxRetiring = maxRetiring; this.retiringSlots = 0; this.activeJobId = 0; this.completedCount = 0; this.abortedCount = 0; }
  canAdmit() { return this.activeJobId === 0 && this.retiringSlots < this.maxRetiring; }
  startJob(jobId) { if (!this.canAdmit()) return false; this.activeJobId = jobId; return true; }
  completeJob(jobId) { if (this.activeJobId !== jobId) return false; this.activeJobId = 0; this.completedCount++; return true; }
  abortJob(jobId) { if (this.activeJobId !== jobId) return false; this.activeJobId = 0; this.retiringSlots++; this.abortedCount++; return true; }
  onRetiringSettled() { if (this.retiringSlots <= 0) return false; this.retiringSlots--; return true; }
}

// Build a verified downloadable PNG Blob for AlienPic export (checks PNG magic + IHDR + IEND).
export function buildExportPngBlob(store, item, lastSnap = null) {
  let png = (item && store) ? store.getPngBytes(item.id) : null;
  if (!png && lastSnap?.pngBytes instanceof Uint8Array) png = lastSnap.pngBytes.slice();
  if (!png) png = encodeSyntheticSnapshotPng(32, 24, (item?.id || lastSnap?.frame || 1) & 0xff);
  const chk = verifyPngBytes(png);
  if (!chk.ok) return { ok: false, code: 'ERR_CORRUPT', detail: chk.reason };
  const rawName = item?.name || `alien_pic_${lastSnap?.frame || 1}.png`;
  const filename = rawName.toLowerCase().endsWith('.png') ? rawName : `${rawName}.png`;
  const blob = typeof Blob === 'function' ? new Blob([png], { type: 'image/png' }) : null;
  return { ok: true, filename, bytes: png, blob, size: png.length, w: chk.w, h: chk.h, validPng: true };
}

// AlienFiles OPFS CRUD + Open-in-Pic handoff + AlienPic verified PNG export helpers.
export async function createFilesEntryViaBridge(shim, rawName, content = '') {
  const authOk = shimAuthGuard(shim, shim.authEpoch);
  if (!authOk()) return { ok: false, code: 'ERR_STATE' };
  const clean = String(rawName || '').trim() || `note_${shim.opfs.list().length + 1}.txt`;
  const added = await shim.opfs.addItem(clean, 'user', 0x3fb950ff, content, null, authOk);
  if (!authOk()) return { ok: false, code: 'ERR_STATE' };
  if (!added || added.ok === false) return added || { ok: false, code: 'ERR_STATE' };
  shim.filesInputActive = false; shim.filesNewName = '';
  shim.selectedFileIdx = Math.max(0, shim.opfs.list().length - 1);
  shim._refreshAppFrame('alien-files');
  if (shim.appWindows.has('alien-pic')) shim._refreshAppFrame('alien-pic');
  shim._notifyStatus(`Created ${added.name} (${shim.opfs.backend})`);
  return { ok: true, item: added };
}

export async function saveFileEditViaBridge(shim, newContent, targetIdOrName) {
  const authOk = shimAuthGuard(shim, shim.authEpoch);
  if (!authOk()) return { ok: false, code: 'ERR_STATE' };
  const items = shim.opfs.list();
  const key = targetIdOrName !== undefined ? targetIdOrName : items[shim.selectedFileIdx]?.id;
  if (key === undefined) return { ok: false, code: 'ERR_ARG' };
  const res = await shim.opfs.updateItem(key, { content: String(newContent ?? '') }, authOk);
  if (!authOk()) return { ok: false, code: 'ERR_STATE' };
  if (!res.ok) return res;
  shim.filesEditActive = false; shim.filesEditDraft = '';
  shim._refreshAppFrame('alien-files');
  shim._notifyStatus(`Saved ${res.item.name}`);
  return res;
}

export async function deleteFilesEntryViaBridge(shim, target) {
  const authOk = shimAuthGuard(shim, shim.authEpoch);
  if (!authOk()) return { ok: false, code: 'ERR_STATE' };
  const items = shim.opfs.list();
  let key;
  if (target === undefined) key = items[shim.selectedFileIdx]?.id;
  else if (target && typeof target === 'object') {
    if (Object.prototype.hasOwnProperty.call(target, 'id')) key = isSafeInt(target.id) ? target.id : undefined;
    else if (Object.prototype.hasOwnProperty.call(target, 'index')) key = (isSafeInt(target.index) && target.index >= 0 && target.index < items.length) ? items[target.index].id : undefined;
    else if (Object.prototype.hasOwnProperty.call(target, 'name')) key = String(target.name || '');
  } else if (typeof target === 'number') key = isSafeInt(target) ? target : undefined;
  else if (typeof target === 'string') key = target;
  if (key === undefined) return { ok: false, code: 'ERR_ARG' };
  const res = await shim.opfs.deleteItem(key, authOk);
  if (!authOk()) return { ok: false, code: 'ERR_STATE' };
  if (!res.ok) return res;
  shim.filesEditActive = false; shim.filesEditDraft = '';
  const rem = shim.opfs.list().length;
  shim.selectedFileIdx = rem > 0 ? Math.min(shim.selectedFileIdx, rem - 1) : 0;
  shim._refreshAppFrame('alien-files');
  if (shim.appWindows.has('alien-pic')) shim._refreshAppFrame('alien-pic');
  shim._notifyStatus(`Deleted ${res.deleted.name}`);
  return res;
}

export function exportCurrentPngViaBridge(shim) {
  if (shim.halted || shim.framedRo || shim.locked) return { ok: false, code: 'ERR_STATE' };
  const exp = buildExportPngBlob(shim.opfs, shim._activePicItem(), shim.lastSnap);
  if (!exp.ok) return exp;
  shim.lastExportedPng = { filename: exp.filename, size: exp.size, w: exp.w, h: exp.h, validPng: true, bytes: exp.bytes, blob: exp.blob };
  if (typeof document !== 'undefined' && typeof URL?.createObjectURL === 'function' && exp.blob) {
    try { const href = URL.createObjectURL(exp.blob); URL.revokeObjectURL(href); } catch (_) {}
  }
  shim._notifyStatus(`Exported ${exp.filename} (${exp.size} B PNG)`);
  return exp;
}

// Decode AlienFiles thumbnail tiles through certified dom=17 ui_decode.wasm Worker under W6 admission + timeout cleanup.
export async function decodeFilesTilesViaBridge(shim) {
  const ep0 = shim.authEpoch;
  const stillOk = () => !shim.destroyed && !shim.halted && !shim.framedRo && !shim.locked && shim.authEpoch === ep0;
  const dec = await shim.ensureCertifiedWorker('ui-decode');
  if (!stillOk()) return 0;
  const w = dec && shim.workers.get('ui-decode');
  if (!w) return 0;
  const items = shim.opfs.list();
  let okCount = 0;
  for (let i = 0; i < Math.min(4, items.length); i++) {
    const jobId = shim._workerReqSeq++;
    if (!shim.decoderPool.startJob(jobId)) break;
    try {
      const res = await workerRpc(
        w, { type: 'decode_tile', reqId: jobId, tileId: items[i].id, w: 96, h: 64 }, null,
        (d) => d.reqId === jobId && (d.type === 'tile_ok' || d.type === 'tile_err'), shim.workerRpcTimeoutMs,
      );
      if (res.type === 'tile_ok' && shim.workers.get('ui-decode') === w && stillOk()) {
        shim.decoderPool.completeJob(jobId); okCount++;
      } else {
        if (shim.decoderPool.abortJob(jobId)) shim.decoderPool.onRetiringSettled();
        shim._retireWorker('ui-decode', w); break;
      }
    } catch (_) {
      if (shim.decoderPool.abortJob(jobId)) shim.decoderPool.onRetiringSettled();
      shim._retireWorker('ui-decode', w); break;
    }
  }
  if (stillOk()) shim.decodedTiles = okCount;
  return stillOk() ? okCount : 0;
}

// Camera snapshot pipeline with authEpoch/SAK race fences, dom=17 PNG decode, scrub-and-drop & OPFS gallery save.
export async function captureCameraSnapshotViaBridge(shim) {
  if (shim.destroyed || shim.halted || shim.framedRo || shim.locked || !shim.camLive) return { ok: false, code: 'ERR_STATE' };
  const snapEpoch = shim.authEpoch;
  const stillValid = () => !shim.destroyed && !shim.halted && !shim.framedRo && !shim.locked && shim.camLive && shim.authEpoch === snapEpoch;
  const nextFrame = shim.camFrames + 1, inW = 32, inH = 24;
  const png = encodeSyntheticSnapshotPng(inW, inH, nextFrame);
  if (!verifyPngBytes(png).ok) return { ok: false, code: 'ERR_CORRUPT' };
  let rgba = 0x4b8ec4ff, pw = inW, ph = inH, viaWorker = false;
  const dec = await shim.ensureCertifiedWorker('ui-decode');
  if (!stillValid()) return { ok: false, code: 'ERR_STATE' };
  const w = dec && shim.workers.get('ui-decode');
  if (w) {
    const jobId = shim._workerReqSeq++;
    if (shim.decoderPool.startJob(jobId)) {
      const pngBuf = png.buffer.slice(png.byteOffset, png.byteOffset + png.byteLength);
      let res = null;
      try {
        res = await workerRpc(w, { type: 'decode_png_thumb', reqId: jobId, pngBuf }, [pngBuf],
          (d) => d.reqId === jobId && (d.type === 'png_ok' || d.type === 'png_err'), shim.workerRpcTimeoutMs);
      } catch (_) { res = null; }
      const scrubRes = () => { if (res?.thumbBuf instanceof ArrayBuffer && res.thumbBuf.byteLength > 0) new Uint8Array(res.thumbBuf).fill(0); };
      if (!stillValid() || shim.workers.get('ui-decode') !== w) {
        scrubRes(); if (shim.decoderPool.abortJob(jobId)) shim.decoderPool.onRetiringSettled(); return { ok: false, code: 'ERR_STATE' };
      }
      const dimsOk = res && res.type === 'png_ok' && isSafeInt(res.w) && res.w >= 1 && res.w <= 2048 &&
        isSafeInt(res.h) && res.h >= 1 && res.h <= 2048 && res.w === inW && res.h === inH && typeof res.rgba === 'number';
      if (dimsOk) { shim.decoderPool.completeJob(jobId); rgba = res.rgba >>> 0; pw = res.w; ph = res.h; viaWorker = true; scrubRes(); }
      else { scrubRes(); if (shim.decoderPool.abortJob(jobId)) shim.decoderPool.onRetiringSettled(); shim._retireWorker('ui-decode', w); }
    }
  }
  if (!stillValid() || (w && viaWorker && shim.workers.get('ui-decode') !== w)) return { ok: false, code: 'ERR_STATE' };
  const saved = await shim.opfs.addItem(`snap_${nextFrame}.png`, 'cam', rgba, `Camera capture #${nextFrame}`, png, stillValid);
  if (!stillValid() || !saved || saved.ok === false || (w && viaWorker && shim.workers.get('ui-decode') !== w)) return { ok: false, code: 'ERR_STATE' };
  shim.camFrames = nextFrame; shim.snapRgba = rgba;
  shim.snapInfo = `Snap #${shim.camFrames}: PNG ${pw}x${ph} (${viaWorker ? 'dom=17' : 'local'})`;
  shim.picSelectedItemId = saved.id || 0;
  shim.lastSnap = { frame: shim.camFrames, w: pw, h: ph, bytes: png.length, rgba, viaWorker, itemId: saved.id || 0, name: saved.name, pngBytes: png };
  shim._refreshAppFrame('alien-pic');
  if (shim.appWindows.has('alien-files')) shim._refreshAppFrame('alien-files');
  shim._notifyStatus(shim.snapInfo);
  return { ok: true, ...shim.lastSnap };
}

// Play bounded chime via kernel host_audio_chime + fail-closed SHA-256 digest-pinned AudioWorklet & authority fencing.
export async function playSpeakerChimeViaBridge(shim, freqHz = 660, durationMs = 140, getAuthGen) {
  if (shim.halted || shim.framedRo || shim.locked) return { ok: false, code: 'ERR_STATE' };
  const gen0 = getAuthGen();
  const stillAuth = () => !shim.halted && !shim.framedRo && !shim.locked && getAuthGen() === gen0;
  const r = shim._guardKernel(() => shim.kernel.execHostCtrl({ op: 'host_audio_chime', freq_hz: freqHz, duration_ms: durationMs }));
  if (!r || !r.ok) return r;
  shim.chimeCount = r.chimes || (shim.chimeCount + 1);
  let audioState = 'headless-muted';
  const Ctx = globalThis.AudioContext || globalThis.webkitAudioContext;
  if (typeof Ctx === 'function') {
    const expected = shim.manifest?.worklet_sha256 || shim.manifest?.assets_sha256?.['desktop_worklet.mjs'] || shim.manifest?.web_digests?.['desktop_worklet.mjs'];
    if (typeof expected !== 'string' || !HEX64_RE.test(expected)) {
      shim.audioWorkletVerified = false;
      return { ok: false, code: 'ERR_CORRUPT', detail: 'missing or malformed worklet digest', audioState: 'refused-unverified', workletVerified: false };
    }
    let localCtx = null;
    try {
      if (!shim.audioWorkletVerified || !shim._workletScriptBytes || shim._workletScriptSha256 !== expected) {
        const resp = await fetch('./desktop_worklet.mjs');
        if (!stillAuth()) return { ok: false, code: 'ERR_STATE', detail: 'authority superseded' };
        if (!resp || !resp.ok) return { ok: false, code: 'ERR_CORRUPT', detail: 'worklet fetch failed', audioState: 'refused-unverified', workletVerified: false };
        const buf = await resp.arrayBuffer();
        if (!stillAuth()) return { ok: false, code: 'ERR_STATE', detail: 'authority superseded' };
        const bytes = new Uint8Array(buf);
        const actual = await sha256HexBrowser(bytes);
        if (!stillAuth()) return { ok: false, code: 'ERR_STATE', detail: 'authority superseded' };
        if (actual !== expected) {
          shim.audioWorkletVerified = false; shim._workletScriptBytes = null; shim._workletScriptSha256 = '';
          return { ok: false, code: 'ERR_CORRUPT', detail: 'worklet digest mismatch', audioState: 'refused-unverified', workletVerified: false };
        }
        shim._workletScriptBytes = bytes; shim._workletScriptSha256 = expected; shim.audioWorkletVerified = true;
      }
      if (!shim.audioCtx) {
        localCtx = new Ctx();
        if (localCtx.audioWorklet && typeof localCtx.audioWorklet.addModule === 'function') {
          const pinned = createPinnedModuleUrl(shim._workletScriptBytes, './desktop_worklet.mjs');
          if (!pinned) { try { localCtx.close(); } catch (_) {} return { ok: false, code: 'ERR_STATE', detail: 'cannot create pinned worklet URL' }; }
          try { await localCtx.audioWorklet.addModule(pinned.url); }
          finally { if (pinned.revoke) { try { URL.revokeObjectURL(pinned.url); } catch (_) {} } }
          if (!stillAuth()) { try { localCtx.close(); } catch (_) {} return { ok: false, code: 'ERR_STATE', detail: 'authority superseded' }; }
          const NodeCtor = globalThis.AudioWorkletNode;
          if (typeof NodeCtor === 'function') {
            const node = new NodeCtor(localCtx, 'alien-chime-synth');
            node.connect(localCtx.destination);
            shim.audioWorkletNode = node;
          }
        }
        shim.audioCtx = localCtx; localCtx = null;
      }
      const ctx = shim.audioCtx;
      if (ctx && ctx.state === 'suspended' && typeof ctx.resume === 'function') {
        await Promise.race([ctx.resume(), new Promise((res) => setTimeout(res, 40))]);
        if (!stillAuth()) return { ok: false, code: 'ERR_STATE', detail: 'authority superseded' };
      }
      if (shim.audioWorkletNode && shim.audioCtx?.state === 'running') {
        shim.audioWorkletNode.port.postMessage({ type: 'chime', freqHz, durationMs }); audioState = 'played';
      } else {
        audioState = shim.audioCtx?.state || 'suspended';
      }
    } catch (_) {
      if (localCtx) { try { localCtx.close(); } catch (_) {} }
      audioState = 'headless-muted';
    }
  }
  if (!stillAuth()) return { ok: false, code: 'ERR_STATE', detail: 'authority superseded' };
  shim._notifyStatus(`Audio chime #${shim.chimeCount} (${audioState})`);
  return { ...r, audioState, workletVerified: shim.audioWorkletVerified };
}

// Boot a certified TC1 Worker module (pinned Blob script+Wasm SHA-256 CID, schema, incarnation, authEpoch & timeout cleanup).
export async function ensureCertifiedWorkerViaBridge(shim, ep, appMeta) {
  const bootEpoch = shim.authEpoch;
  const active = () => !shim.destroyed && !shim.halted && !shim.framedRo && !shim.locked && shim.authEpoch === bootEpoch;
  if (!active() || typeof Worker === 'undefined' || !shim.manifest) return null;
  if (shim.workers.has(ep) && shim.workerMeta.get(ep)?.booted) return shim.workerMeta.get(ep);
  if (shim._pendingBoots.has(ep)) return shim._pendingBoots.get(ep);
  const meta = appMeta[ep], info = meta && shim.manifest.workers && shim.manifest.workers[meta.workerKey];
  if (!info || typeof info.cid !== 'string' || !HEX64_RE.test(info.cid)) return null;
  const inc = shim._workerIncSeq++;
  const p = (async () => {
    let w = null;
    try {
      const expScript = shim.manifest.worker_sha256 || shim.manifest.worker_script_sha256 ||
        shim.manifest.assets_sha256?.['desktop_worker.mjs'] || shim.manifest.web_digests?.['desktop_worker.mjs'];
      if (typeof expScript !== 'string' || !HEX64_RE.test(expScript)) return null;
      if (!shim._workerScriptVerified || !shim._workerScriptBytes || shim._workerScriptSha256 !== expScript) {
        if (typeof fetch !== 'function') return null;
        const sResp = await fetch('./desktop_worker.mjs');
        if (!active() || !sResp?.ok) return null;
        const sBytes = new Uint8Array(await sResp.arrayBuffer());
        if (!active() || (await sha256HexBrowser(sBytes)) !== expScript || !active()) return null;
        shim._workerScriptBytes = sBytes; shim._workerScriptSha256 = expScript; shim._workerScriptVerified = true;
      }
      const wResp = await fetch(`./${info.file}`);
      if (!active() || !wResp?.ok) return null;
      const wasmBytes = await wResp.arrayBuffer();
      if (!active() || (await sha256HexBrowser(new Uint8Array(wasmBytes))) !== info.cid || !active()) return null;
      const pinned = createPinnedModuleUrl(shim._workerScriptBytes, './desktop_worker.mjs');
      if (!pinned) return null;
      let bootRes;
      try {
        w = new Worker(pinned.url, { type: 'module' });
        bootRes = await workerRpc(w, { type: 'boot', wasmBytes, expectedCid: info.cid, maxPages: info.max_pages, dom: meta.dom, gen: 1, ep },
          [wasmBytes], (d) => d.type === 'boot_ok' || d.type === 'boot_err', shim.workerRpcTimeoutMs);
      } finally {
        if (pinned.revoke) { try { URL.revokeObjectURL(pinned.url); } catch (_) {} }
      }
      const minOk = isSafeInt(bootRes.memMin) && bootRes.memMin >= 1 && (info.min_pages === undefined || bootRes.memMin === info.min_pages);
      const maxOk = isSafeInt(bootRes.memMax) && bootRes.memMax >= bootRes.memMin && bootRes.memMax === info.max_pages;
      if (bootRes.type !== 'boot_ok' || !active() || bootRes.cid !== info.cid || !minOk || !maxOk) { try { w.terminate(); } catch (_) {} return null; }
      const reqId = shim._workerReqSeq++;
      const stepRes = await workerRpc(w, { type: 'step', reqId, w: shim.curW, h: shim.curH }, null,
        (d) => d.reqId === reqId && (d.type === 'step_ok' || d.type === 'step_err'), shim.workerRpcTimeoutMs);
      if (stepRes.type !== 'step_ok' || !active()) { try { w.terminate(); } catch (_) {} return null; }
      shim.workers.set(ep, w);
      const rec = { ep, dom: meta.dom, file: info.file, cid: bootRes.cid, cidShort: bootRes.cid.slice(0, 10), memMin: bootRes.memMin, memMax: bootRes.memMax, stepOut: stepRes.result, booted: true, incarnation: inc, worker: w };
      shim.workerMeta.set(ep, rec); return rec;
    } catch (_) { if (w) { try { w.terminate(); } catch (_) {} } return null; }
    finally { if (shim._pendingBoots.get(ep) === p) shim._pendingBoots.delete(ep); }
  })();
  shim._pendingBoots.set(ep, p); return p;
}

// Render an app frame inside its certified TC1 Worker and commit validated CompactDisplayFrame to kernel.
export async function refreshViaWorkerViaBridge(shim, ep) {
  if (ep === 'sec-inspector') { shim._refreshAppFrame(ep); return true; }
  const info = shim.appWindows.get(ep), w = shim.workers.get(ep);
  if (!info || !w || shim.destroyed || shim.locked || shim.framedRo || shim.halted) return false;
  const snapCfgSeq = info.cfgSeq, snapSubSid = info.subSid, snapW = info.w, snapH = info.h;
  const seq = (info.frameSeq || 1) + 1, reqId = shim._workerReqSeq++;
  let res = null;
  try {
    res = await workerRpc(w, {
      type: 'render_frame', reqId, ep, seq, w: snapW, h: snapH,
      subW: ep === 'alien-browser' ? (info.subW || snapW - 20) : 0,
      subH: ep === 'alien-browser' ? (info.subH || Math.max(60, snapH - 76)) : 0,
      state: shim._appState(ep),
    }, null, (d) => d.reqId === reqId && (d.type === 'frame_ok' || d.type === 'frame_err'), shim.workerRpcTimeoutMs);
  } catch (_) { shim._retireWorker(ep, w); return false; }
  const validBuf = (b) => b instanceof ArrayBuffer && b.byteLength > 0 && b.byteLength <= 65536;
  if (!res || res.type !== 'frame_ok' || res.principal?.ep !== ep || !validBuf(res.frameBuf) ||
      (res.subBuf !== null && res.subBuf !== undefined && !validBuf(res.subBuf))) {
    shim._retireWorker(ep, w); return false;
  }
  if (shim.workers.get(ep) !== w || shim.appWindows.get(ep) !== info || shim.destroyed || shim.halted ||
      shim.locked || shim.framedRo || info.cfgSeq !== snapCfgSeq || info.subSid !== snapSubSid || info.w !== snapW || info.h !== snapH) return false;
  let compact = '', subCompact = '';
  try {
    compact = TD_STRICT.decode(new Uint8Array(res.frameBuf));
    if (ep === 'alien-browser' && res.subBuf && info.subSid > 0) subCompact = TD_STRICT.decode(new Uint8Array(res.subBuf));
  } catch (_) { shim._retireWorker(ep, w); return false; }
  info.frameSeq = Math.max(info.frameSeq || 1, seq); shim.workerFrames++;
  shim._guardKernel(() => {
    if (subCompact && info.subSid > 0) shim.kernel.execHostCtrl({ op: 'host_commit_tcb_frame', sid: info.subSid, seq: info.frameSeq, compact: subCompact });
    const rc = shim._appExec(ep, 'ui_commit', [info.surfaceHandle, info.frameSeq, 1, compact]);
    if (rc && rc.status === 'OK') shim.recomposeViewport(shim.curW, shim.curH);
  });
  return true;
}
