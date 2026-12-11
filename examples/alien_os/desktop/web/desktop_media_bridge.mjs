// examples/alien_os/desktop/web/desktop_media_bridge.mjs -- OPFS storage adapter, W6 DecoderPoolController,
// camera/PNG bridge, V2 MediaSlotState lifecycle (M-HW-STOP), 44.1->48 kHz broker resampler, and lazy ADSP observer.
// Zero DOM HTML sinks (no innerHTML/outerHTML/insertAdjacentHTML); <= 520 LOC.

import { encodeSyntheticSnapshotPng, workerRpc } from './desktop_worker.mjs';
import { isSafeInt } from './desktop_wm_input.mjs';

const HEX64_RE = /^[0-9a-f]{64}$/, TD_STRICT = new TextDecoder('utf-8', { fatal: true }), STATIC_OR_DYN_IMPORT_RE = /(?:^|[^\w$.])import(?:\s+[\w*{'"\n]|\s*\()/m, U8_SET = Uint8Array.prototype.set;
export function copyPrivateBytes(buf) { const src = buf instanceof Uint8Array ? buf : new Uint8Array(buf); const out = new Uint8Array(new ArrayBuffer(src.byteLength)); U8_SET.call(out, src); return out; }
function createPinnedModuleUrl(bytes, fallbackPath = null, allowTestPath = false) {
  if (allowTestPath && globalThis.__ALIEN_TEST_ALLOW_PATH_WORKER__ && fallbackPath) return { url: fallbackPath, revoke: false };
  if (typeof Blob === 'function' && typeof URL?.createObjectURL === 'function') { try { return { url: URL.createObjectURL(new Blob([bytes], { type: 'text/javascript' })), revoke: true }; } catch (_) { return null; } }
  return null;
}
const shimAuthGuard = (shim, ep0) => () => !shim.destroyed && !shim.halted && !shim.framedRo && !shim.locked && shim.authEpoch === ep0;
export const SEEDED_PHOTOS = [
  { id: 1, name: 'sunrise.png', tag: 'warm', rgba: 0xe87e38ff, content: 'Golden sunrise over bay' },
  { id: 2, name: 'coastline.png', tag: 'ocean', rgba: 0x2698b8ff, content: 'Pacific rocky coast' },
  { id: 7, name: 'beach.png', tag: 'sand', rgba: 0xd8b65cff, content: 'Low tide sandbar' },
  { id: 9, name: 'mountains.png', tag: 'alpine', rgba: 0x6e7ec6ff, content: 'High ridge summit' },
];
export async function sha256HexBrowser(bytes) { return [...new Uint8Array(await globalThis.crypto.subtle.digest('SHA-256', bytes))].map((b) => b.toString(16).padStart(2, '0')).join(''); }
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

export class OpfsPhotoStore {
  constructor(opts = {}) { Object.assign(this, { readOnly: Boolean(opts.readOnly), backend: opts.readOnly ? 'fenced-ro' : 'memory', items: SEEDED_PHOTOS.map((p) => ({ ...p })), _pngBlobs: new Map(), _nextId: 20, _dir: null }); }
  setReadOnly(flag) { if (flag) { this.readOnly = true; this._dir = null; this.backend = 'fenced-ro'; } }
  async init() {
    if (this.readOnly) { this._dir = null; return (this.backend = 'fenced-ro'); }
    try {
      if (typeof navigator === 'undefined' || !navigator.storage?.getDirectory) return (this.backend = 'memory');
      this._dir = await (await navigator.storage.getDirectory()).getDirectoryHandle('alienos-desktop', { create: true });
      try {
        const parsed = JSON.parse(await (await (await this._dir.getFileHandle('files_index.json', { create: false })).getFile()).text());
        if (Array.isArray(parsed) && parsed.length > 0) {
          this.items = parsed.slice(0, 24).map((it) => ({ id: Number(it.id) || this._nextId++, name: String(it.name || 'item.txt').slice(0, 20), tag: String(it.tag || 'saved').slice(0, 10), rgba: (Number(it.rgba) || 0x58a6ffff) >>> 0, content: String(it.content || '').slice(0, 120) }));
          this._nextId = Math.max(this._nextId, this.items.reduce((m, it) => Math.max(m, it.id), 19) + 1);
        }
      } catch (_) { await this._flush(); }
      this.backend = 'opfs';
    } catch (_) { this._dir = null; this.backend = 'memory'; }
    return this.backend;
  }
  _checkAuth(authOk) { return !this.readOnly && (typeof authOk !== 'function' || authOk()); }
  async _flush(items = this.items, dir = this._dir) {
    if (this.readOnly || !dir) return;
    try { const w = await (await dir.getFileHandle('files_index.json', { create: true })).createWritable(); await w.write(JSON.stringify(items)); await w.close(); } catch (_) { this.backend = 'memory'; this._dir = null; }
  }
  list() { return this.items.map((it) => ({ ...it })); }
  listPhotos() { return this.items.filter((it) => String(it.name || '').toLowerCase().endsWith('.png')).map((it) => ({ ...it })); }
  _findIndex(k) { return typeof k === 'number' ? this.items.findIndex((it) => it.id === k) : this.items.findIndex((it) => it.name === String(k || '')); }
  getItem(k) { const idx = this._findIndex(k); return idx >= 0 ? { ...this.items[idx] } : null; }
  getPngBytes(k) { const idx = this._findIndex(k); const raw = idx >= 0 ? this._pngBlobs.get(this.items[idx].id) : null; return raw ? raw.slice() : null; }
  async addItem(name, tag = 'saved', rgba = 0x58a6ffff, content = '', pngBytes = null, authOk = null) {
    if (!this._checkAuth(authOk)) return { ok: false, code: 'ERR_STATE', detail: 'framed_ro or fenced authority refuses OPFS writes' };
    const id = this._nextId++, dir = this._dir, item = { id, name: String(name || 'note.png').replace(/[^A-Za-z0-9._-]/g, '_').slice(0, 20), tag: String(tag).slice(0, 10), rgba: rgba >>> 0, content: String(content || '').slice(0, 120) };
    let blobWritten = false;
    if (pngBytes instanceof Uint8Array && pngBytes.length > 0 && dir) {
      try { const fw = await (await dir.getFileHandle(`blob_${id}.png`, { create: true })).createWritable(); await fw.write(pngBytes); await fw.close(); blobWritten = true; } catch (_) {}
      if (!this._checkAuth(authOk)) { if (blobWritten && !this.readOnly) { try { await dir.removeEntry(`blob_${id}.png`); } catch (_) {} } return { ok: false, code: 'ERR_STATE', detail: 'authority superseded during OPFS blob write' }; }
    }
    await this._flush([...this.items, item], dir);
    if (!this._checkAuth(authOk)) { if (dir && !this.readOnly) { if (blobWritten) { try { await dir.removeEntry(`blob_${id}.png`); } catch (_) {} } try { await this._flush(this.items, dir); } catch (_) {} } return { ok: false, code: 'ERR_STATE', detail: 'authority superseded during OPFS add' }; }
    this.items.push(item); if (pngBytes instanceof Uint8Array && pngBytes.length > 0) this._pngBlobs.set(id, pngBytes.slice());
    return { ...item };
  }
  async updateItem(k, updates = {}, authOk = null) {
    if (!this._checkAuth(authOk)) return { ok: false, code: 'ERR_STATE', detail: 'framed_ro or fenced authority refuses OPFS writes' };
    const idx = this._findIndex(k); if (idx < 0) return { ok: false, code: 'ERR_ARG', detail: 'item not found' };
    const nextItem = { ...this.items[idx] }, dir = this._dir;
    if (typeof updates.content === 'string') nextItem.content = updates.content.replace(/[^\x20-\x7e]/g, ' ').slice(0, 120);
    if (typeof updates.tag === 'string') nextItem.tag = updates.tag.slice(0, 10);
    if (typeof updates.rgba === 'number') nextItem.rgba = updates.rgba >>> 0;
    if (typeof updates.name === 'string' && updates.name.trim().length > 0) nextItem.name = updates.name.trim().replace(/[^A-Za-z0-9._-]/g, '_').slice(0, 20);
    await this._flush(this.items.map((it, i) => (i === idx ? nextItem : it)), dir);
    if (!this._checkAuth(authOk)) { if (dir && !this.readOnly) { try { await this._flush(this.items, dir); } catch (_) {} } return { ok: false, code: 'ERR_STATE', detail: 'authority superseded during OPFS update' }; }
    const curIdx = this._findIndex(nextItem.id); if (curIdx >= 0) this.items[curIdx] = nextItem;
    return { ok: true, item: { ...nextItem } };
  }
  async deleteItem(k, authOk = null) {
    if (!this._checkAuth(authOk)) return { ok: false, code: 'ERR_STATE', detail: 'framed_ro or fenced authority refuses OPFS writes' };
    const idx = this._findIndex(k); if (idx < 0) return { ok: false, code: 'ERR_ARG', detail: 'item not found' };
    const deleted = { ...this.items[idx] }, dir = this._dir;
    await this._flush(this.items.filter((_, i) => i !== idx), dir);
    if (!this._checkAuth(authOk)) { if (dir && !this.readOnly) { try { await this._flush(this.items, dir); } catch (_) {} } return { ok: false, code: 'ERR_STATE', detail: 'authority superseded during OPFS delete' }; }
    const curIdx = this._findIndex(deleted.id); if (curIdx >= 0) this.items.splice(curIdx, 1);
    this._pngBlobs.delete(deleted.id); if (dir && !this.readOnly) { try { await dir.removeEntry(`blob_${deleted.id}.png`); } catch (_) {} }
    return { ok: true, deleted };
  }
}

export class DecoderPoolController {
  constructor(maxRetiring = 2) { Object.assign(this, { maxRetiring, retiringSlots: 0, activeJobId: 0, completedCount: 0, abortedCount: 0 }); }
  canAdmit() { return this.activeJobId === 0 && this.retiringSlots < this.maxRetiring; }
  startJob(jobId) { if (!this.canAdmit()) return false; this.activeJobId = jobId; return true; }
  completeJob(jobId) { if (this.activeJobId !== jobId) return false; this.activeJobId = 0; this.completedCount++; return true; }
  abortJob(jobId) { if (this.activeJobId !== jobId) return false; this.activeJobId = 0; this.retiringSlots++; this.abortedCount++; return true; }
  onRetiringSettled() { if (this.retiringSlots <= 0) return false; this.retiringSlots--; return true; }
}

export function buildExportPngBlob(store, item, lastSnap = null) {
  let png = (item && store) ? store.getPngBytes(item.id) : null;
  if (!png && lastSnap?.pngBytes instanceof Uint8Array) png = lastSnap.pngBytes.slice();
  if (!png) png = encodeSyntheticSnapshotPng(32, 24, (item?.id || lastSnap?.frame || 1) & 0xff);
  const chk = verifyPngBytes(png); if (!chk.ok) return { ok: false, code: 'ERR_CORRUPT', detail: chk.reason };
  const rawName = item?.name || `alien_pic_${lastSnap?.frame || 1}.png`, filename = rawName.toLowerCase().endsWith('.png') ? rawName : `${rawName}.png`;
  return { ok: true, filename, bytes: png, blob: typeof Blob === 'function' ? new Blob([png], { type: 'image/png' }) : null, size: png.length, w: chk.w, h: chk.h, validPng: true };
}

export async function createFilesEntryViaBridge(shim, rawName, content = '') {
  const authOk = shimAuthGuard(shim, shim.authEpoch); if (!authOk()) return { ok: false, code: 'ERR_STATE' };
  const added = await shim.opfs.addItem(String(rawName || '').trim() || `note_${shim.opfs.list().length + 1}.txt`, 'user', 0x3fb950ff, content, null, authOk);
  if (!authOk()) return { ok: false, code: 'ERR_STATE' }; if (!added || added.ok === false) return added || { ok: false, code: 'ERR_STATE' };
  shim.filesInputActive = false; shim.filesNewName = ''; shim.selectedFileIdx = Math.max(0, shim.opfs.list().length - 1);
  shim._refreshAppFrame('alien-files'); if (shim.appWindows.has('alien-pic')) shim._refreshAppFrame('alien-pic');
  shim._notifyStatus(`Created ${added.name} (${shim.opfs.backend})`); return { ok: true, item: added };
}

export async function saveFileEditViaBridge(shim, newContent, targetIdOrName) {
  const authOk = shimAuthGuard(shim, shim.authEpoch); if (!authOk()) return { ok: false, code: 'ERR_STATE' };
  const key = targetIdOrName !== undefined ? targetIdOrName : shim.opfs.list()[shim.selectedFileIdx]?.id; if (key === undefined) return { ok: false, code: 'ERR_ARG' };
  const res = await shim.opfs.updateItem(key, { content: String(newContent ?? '') }, authOk); if (!authOk()) return { ok: false, code: 'ERR_STATE' }; if (!res.ok) return res;
  shim.filesEditActive = false; shim.filesEditDraft = ''; shim._refreshAppFrame('alien-files'); shim._notifyStatus(`Saved ${res.item.name}`); return res;
}

export async function deleteFilesEntryViaBridge(shim, target) {
  const authOk = shimAuthGuard(shim, shim.authEpoch); if (!authOk()) return { ok: false, code: 'ERR_STATE' };
  const items = shim.opfs.list(); let key;
  if (target === undefined) key = items[shim.selectedFileIdx]?.id;
  else if (target && typeof target === 'object') {
    if (Object.prototype.hasOwnProperty.call(target, 'id')) key = isSafeInt(target.id) ? target.id : undefined;
    else if (Object.prototype.hasOwnProperty.call(target, 'index')) key = (isSafeInt(target.index) && target.index >= 0 && target.index < items.length) ? items[target.index].id : undefined;
    else if (Object.prototype.hasOwnProperty.call(target, 'name')) key = String(target.name || '');
  } else if (typeof target === 'number') key = isSafeInt(target) ? target : undefined;
  else if (typeof target === 'string') key = target;
  if (key === undefined) return { ok: false, code: 'ERR_ARG' };
  const res = await shim.opfs.deleteItem(key, authOk); if (!authOk()) return { ok: false, code: 'ERR_STATE' }; if (!res.ok) return res;
  shim.filesEditActive = false; shim.filesEditDraft = '';
  const rem = shim.opfs.list().length; shim.selectedFileIdx = rem > 0 ? Math.min(shim.selectedFileIdx, rem - 1) : 0;
  shim._refreshAppFrame('alien-files'); if (shim.appWindows.has('alien-pic')) shim._refreshAppFrame('alien-pic');
  shim._notifyStatus(`Deleted ${res.deleted.name}`); return res;
}

export function exportCurrentPngViaBridge(shim) {
  if (shim.halted || shim.framedRo || shim.locked) return { ok: false, code: 'ERR_STATE' };
  const exp = buildExportPngBlob(shim.opfs, shim._activePicItem(), shim.lastSnap); if (!exp.ok) return exp;
  shim.lastExportedPng = { filename: exp.filename, size: exp.size, w: exp.w, h: exp.h, validPng: true, bytes: exp.bytes, blob: exp.blob };
  if (typeof document !== 'undefined' && typeof URL?.createObjectURL === 'function' && exp.blob) { try { const h = URL.createObjectURL(exp.blob); URL.revokeObjectURL(h); } catch (_) {} }
  shim._notifyStatus(`Exported ${exp.filename} (${exp.size} B PNG)`); return exp;
}

export async function decodeFilesTilesViaBridge(shim) {
  const stillOk = shimAuthGuard(shim, shim.authEpoch), dec = await shim.ensureCertifiedWorker('ui-decode'); if (!stillOk()) return 0;
  const w = dec && shim.workers.get('ui-decode'); if (!w) return 0;
  const items = shim.opfs.list(); let okCount = 0;
  for (let i = 0; i < Math.min(4, items.length); i++) {
    const jobId = shim._workerReqSeq++; if (!shim.decoderPool.startJob(jobId)) break;
    try {
      const res = await workerRpc(w, { type: 'decode_tile', reqId: jobId, tileId: items[i].id, w: 96, h: 64 }, null, (d) => d.reqId === jobId && (d.type === 'tile_ok' || d.type === 'tile_err'), shim.workerRpcTimeoutMs);
      if (res.type === 'tile_ok' && shim.workers.get('ui-decode') === w && stillOk()) { shim.decoderPool.completeJob(jobId); okCount++; }
      else { if (shim.decoderPool.abortJob(jobId)) shim.decoderPool.onRetiringSettled(); shim._retireWorker('ui-decode', w); break; }
    } catch (_) { if (shim.decoderPool.abortJob(jobId)) shim.decoderPool.onRetiringSettled(); shim._retireWorker('ui-decode', w); break; }
  }
  if (stillOk()) shim.decodedTiles = okCount;
  return stillOk() ? okCount : 0;
}

export async function captureCameraSnapshotViaBridge(shim) {
  if (shim.destroyed || shim.halted || shim.framedRo || shim.locked || !shim.camLive) return { ok: false, code: 'ERR_STATE' };
  const snapEpoch = shim.authEpoch, stillValid = () => !shim.destroyed && !shim.halted && !shim.framedRo && !shim.locked && shim.camLive && shim.authEpoch === snapEpoch;
  const nextFrame = shim.camFrames + 1, inW = 32, inH = 24, png = encodeSyntheticSnapshotPng(inW, inH, nextFrame);
  if (!verifyPngBytes(png).ok) return { ok: false, code: 'ERR_CORRUPT' };
  let rgba = 0x4b8ec4ff, pw = inW, ph = inH, viaWorker = false;
  const dec = await shim.ensureCertifiedWorker('ui-decode'); if (!stillValid()) return { ok: false, code: 'ERR_STATE' };
  const w = dec && shim.workers.get('ui-decode');
  if (w) {
    const jobId = shim._workerReqSeq++;
    if (shim.decoderPool.startJob(jobId)) {
      const pngBuf = png.buffer.slice(png.byteOffset, png.byteOffset + png.byteLength); let res = null;
      try { res = await workerRpc(w, { type: 'decode_png_thumb', reqId: jobId, pngBuf }, [pngBuf], (d) => d.reqId === jobId && (d.type === 'png_ok' || d.type === 'png_err'), shim.workerRpcTimeoutMs); } catch (_) { res = null; }
      const scrubRes = () => { if (res?.thumbBuf instanceof ArrayBuffer && res.thumbBuf.byteLength > 0) new Uint8Array(res.thumbBuf).fill(0); };
      if (!stillValid() || shim.workers.get('ui-decode') !== w) { scrubRes(); if (shim.decoderPool.abortJob(jobId)) shim.decoderPool.onRetiringSettled(); return { ok: false, code: 'ERR_STATE' }; }
      if (res && res.type === 'png_ok' && isSafeInt(res.w) && res.w === inW && isSafeInt(res.h) && res.h === inH && typeof res.rgba === 'number') { shim.decoderPool.completeJob(jobId); rgba = res.rgba >>> 0; pw = res.w; ph = res.h; viaWorker = true; scrubRes(); }
      else { scrubRes(); if (shim.decoderPool.abortJob(jobId)) shim.decoderPool.onRetiringSettled(); shim._retireWorker('ui-decode', w); }
    }
  }
  if (!stillValid() || (w && viaWorker && shim.workers.get('ui-decode') !== w)) return { ok: false, code: 'ERR_STATE' };
  const saved = await shim.opfs.addItem(`snap_${nextFrame}.png`, 'cam', rgba, `Camera capture #${nextFrame}`, png, stillValid);
  if (!stillValid() || !saved || saved.ok === false || (w && viaWorker && shim.workers.get('ui-decode') !== w)) return { ok: false, code: 'ERR_STATE' };
  shim.camFrames = nextFrame; shim.snapRgba = rgba; shim.snapInfo = `Snap #${shim.camFrames}: PNG ${pw}x${ph} (${viaWorker ? 'dom=17' : 'local'})`; shim.picSelectedItemId = saved.id || 0;
  shim.lastSnap = { frame: shim.camFrames, w: pw, h: ph, bytes: png.length, rgba, viaWorker, itemId: saved.id || 0, name: saved.name, pngBytes: png };
  shim._refreshAppFrame('alien-pic'); if (shim.appWindows.has('alien-files')) shim._refreshAppFrame('alien-files');
  shim._notifyStatus(shim.snapInfo); return { ok: true, ...shim.lastSnap };
}

export async function playSpeakerChimeViaBridge(shim, freqHz = 660, durationMs = 140, getAuthGen) {
  if (shim.halted || shim.framedRo || shim.locked) return { ok: false, code: 'ERR_STATE' };
  const gen0 = getAuthGen(), stillAuth = () => !shim.halted && !shim.framedRo && !shim.locked && getAuthGen() === gen0;
  const r = shim._guardKernel(() => shim.kernel.execHostCtrl({ op: 'host_audio_chime', freq_hz: freqHz, duration_ms: durationMs })); if (!r || !r.ok) return r;
  shim.chimeCount = r.chimes || (shim.chimeCount + 1); let audioState = 'headless-muted';
  const Ctx = globalThis.AudioContext || globalThis.webkitAudioContext;
  if (typeof Ctx === 'function') {
    const expected = shim.manifest?.worklet_sha256 || shim.manifest?.assets_sha256?.['desktop_worklet.mjs'] || shim.manifest?.web_digests?.['desktop_worklet.mjs'];
    if (typeof expected !== 'string' || !HEX64_RE.test(expected)) { shim.audioWorkletVerified = false; return { ok: false, code: 'ERR_CORRUPT', detail: 'missing or malformed worklet digest', audioState: 'refused-unverified', workletVerified: false }; }
    let localCtx = null;
    try {
      if (!shim.audioWorkletVerified || !shim._workletScriptBytes || shim._workletScriptSha256 !== expected) {
        const resp = await fetch('./desktop_worklet.mjs'); if (!stillAuth()) return { ok: false, code: 'ERR_STATE', detail: 'authority superseded' };
        if (!resp || !resp.ok) return { ok: false, code: 'ERR_CORRUPT', detail: 'worklet fetch failed', audioState: 'refused-unverified', workletVerified: false };
        const bytes = copyPrivateBytes(await resp.arrayBuffer()); if (!stillAuth()) return { ok: false, code: 'ERR_STATE', detail: 'authority superseded' };
        if ((await sha256HexBrowser(bytes)) !== expected) { shim.audioWorkletVerified = false; shim._workletScriptBytes = null; shim._workletScriptSha256 = ''; return { ok: false, code: 'ERR_CORRUPT', detail: 'worklet digest mismatch', audioState: 'refused-unverified', workletVerified: false }; }
        if (!stillAuth()) return { ok: false, code: 'ERR_STATE', detail: 'authority superseded' };
        shim._workletScriptBytes = bytes; shim._workletScriptSha256 = expected; shim.audioWorkletVerified = true;
      }
      if (!shim.audioCtx) {
        localCtx = new Ctx();
        if (localCtx.audioWorklet && typeof localCtx.audioWorklet.addModule === 'function') {
          const pinned = createPinnedModuleUrl(shim._workletScriptBytes);
          if (!pinned) { try { localCtx.close(); } catch (_) {} return { ok: false, code: 'ERR_STATE', detail: 'cannot create pinned worklet URL' }; }
          try { await localCtx.audioWorklet.addModule(pinned.url); } finally { if (pinned.revoke) { try { URL.revokeObjectURL(pinned.url); } catch (_) {} } }
          if (!stillAuth()) { try { localCtx.close(); } catch (_) {} return { ok: false, code: 'ERR_STATE', detail: 'authority superseded' }; }
          if (shim.audioCtx) { try { localCtx.close(); } catch (_) {} localCtx = null; }
          else if (typeof globalThis.AudioWorkletNode === 'function') { const node = new globalThis.AudioWorkletNode(localCtx, 'alien-chime-synth'); node.connect(localCtx.destination); shim.audioWorkletNode = node; }
        }
        if (localCtx) { if (shim.audioCtx) { try { localCtx.close(); } catch (_) {} } else shim.audioCtx = localCtx; localCtx = null; }
      }
      if (shim.audioCtx && shim.audioCtx.state === 'suspended' && typeof shim.audioCtx.resume === 'function') { await Promise.race([shim.audioCtx.resume(), new Promise((res) => setTimeout(res, 40))]); if (!stillAuth()) return { ok: false, code: 'ERR_STATE', detail: 'authority superseded' }; }
      if (shim.audioWorkletNode && shim.audioCtx?.state === 'running') { shim.audioWorkletNode.port.postMessage({ type: 'chime', freqHz, durationMs }); audioState = 'played'; } else audioState = shim.audioCtx?.state || 'suspended';
    } catch (_) { if (localCtx) { try { localCtx.close(); } catch (_) {} } audioState = 'headless-muted'; }
  }
  if (!stillAuth()) return { ok: false, code: 'ERR_STATE', detail: 'authority superseded' };
  shim._notifyStatus(`Audio chime #${shim.chimeCount} (${audioState})`); return { ...r, audioState, workletVerified: shim.audioWorkletVerified };
}

export async function ensureCertifiedWorkerViaBridge(shim, ep, appMeta) {
  const active = shimAuthGuard(shim, shim.authEpoch); if (!active() || typeof Worker === 'undefined' || !shim.manifest) return null;
  if (shim.workers.has(ep) && shim.workerMeta.get(ep)?.booted) return shim.workerMeta.get(ep);
  if (shim._pendingBoots.has(ep)) return shim._pendingBoots.get(ep);
  const meta = appMeta[ep], info = meta && shim.manifest.workers && shim.manifest.workers[meta.workerKey]; if (!info || typeof info.cid !== 'string' || !HEX64_RE.test(info.cid)) return null;
  const inc = shim._workerIncSeq++;
  const p = (async () => {
    let w = null;
    try {
      const expScript = shim.manifest.worker_sha256 || shim.manifest.worker_script_sha256 || shim.manifest.assets_sha256?.['desktop_worker.mjs'] || shim.manifest.web_digests?.['desktop_worker.mjs'];
      if (typeof expScript !== 'string' || !HEX64_RE.test(expScript)) return null;
      if (!shim._workerScriptVerified || !shim._workerScriptBytes || shim._workerScriptSha256 !== expScript) {
        if (typeof fetch !== 'function') return null;
        const sResp = await fetch('./desktop_worker.mjs'); if (!active() || !sResp?.ok) return null;
        const sBytes = copyPrivateBytes(await sResp.arrayBuffer()); if (!active() || (await sha256HexBrowser(sBytes)) !== expScript || !active()) return null;
        shim._workerScriptBytes = sBytes; shim._workerScriptSha256 = expScript; shim._workerScriptVerified = true;
      }
      const wResp = await fetch(`./${info.file}`); if (!active() || !wResp?.ok) return null;
      const wBytes = copyPrivateBytes(await wResp.arrayBuffer()); if (!active() || (await sha256HexBrowser(wBytes)) !== info.cid || !active()) return null;
      const wasmBytes = wBytes.buffer, pinned = createPinnedModuleUrl(shim._workerScriptBytes, './desktop_worker.mjs', true); if (!pinned) return null;
      let bootRes;
      try { w = new Worker(pinned.url, { type: 'module' }); bootRes = await workerRpc(w, { type: 'boot', wasmBytes, expectedCid: info.cid, maxPages: info.max_pages, dom: meta.dom, gen: 1, ep }, [wasmBytes], (d) => d.type === 'boot_ok' || d.type === 'boot_err', shim.workerRpcTimeoutMs); }
      finally { if (pinned.revoke) { try { URL.revokeObjectURL(pinned.url); } catch (_) {} } }
      const minOk = isSafeInt(bootRes.memMin) && bootRes.memMin >= 1 && (info.min_pages === undefined || bootRes.memMin === info.min_pages);
      const maxOk = isSafeInt(bootRes.memMax) && bootRes.memMax >= bootRes.memMin && bootRes.memMax === info.max_pages;
      if (bootRes.type !== 'boot_ok' || !active() || bootRes.cid !== info.cid || !minOk || !maxOk) { try { w.terminate(); } catch (_) {} return null; }
      const reqId = shim._workerReqSeq++, stepRes = await workerRpc(w, { type: 'step', reqId, w: shim.curW, h: shim.curH }, null, (d) => d.reqId === reqId && (d.type === 'step_ok' || d.type === 'step_err'), shim.workerRpcTimeoutMs);
      if (stepRes.type !== 'step_ok' || !active()) { try { w.terminate(); } catch (_) {} return null; }
      shim.workers.set(ep, w);
      const rec = { ep, dom: meta.dom, file: info.file, cid: bootRes.cid, cidShort: bootRes.cid.slice(0, 10), memMin: bootRes.memMin, memMax: bootRes.memMax, stepOut: stepRes.result, booted: true, incarnation: inc, worker: w };
      shim.workerMeta.set(ep, rec); return rec;
    } catch (_) { if (w) { try { w.terminate(); } catch (_) {} } return null; }
    finally { if (shim._pendingBoots.get(ep) === p) shim._pendingBoots.delete(ep); }
  })();
  shim._pendingBoots.set(ep, p); return p;
}

export async function refreshViaWorkerViaBridge(shim, ep) {
  if (ep === 'sec-inspector') { shim._refreshAppFrame(ep); return true; }
  const info = shim.appWindows.get(ep), w = shim.workers.get(ep); if (!info || !w || shim.destroyed || shim.locked || shim.framedRo || shim.halted) return false;
  const snapCfgSeq = info.cfgSeq, snapSubSid = info.subSid, snapW = info.w, snapH = info.h, seq = (info.frameSeq || 1) + 1, reqId = shim._workerReqSeq++; let res = null;
  try { res = await workerRpc(w, { type: 'render_frame', reqId, ep, seq, w: snapW, h: snapH, subW: ep === 'alien-browser' ? (info.subW || snapW - 20) : 0, subH: ep === 'alien-browser' ? (info.subH || Math.max(60, snapH - 76)) : 0, state: shim._appState(ep) }, null, (d) => d.reqId === reqId && (d.type === 'frame_ok' || d.type === 'frame_err'), shim.workerRpcTimeoutMs); }
  catch (_) { shim._retireWorker(ep, w); return false; }
  const validBuf = (b) => b instanceof ArrayBuffer && b.byteLength > 0 && b.byteLength <= 65536;
  if (!res || res.type !== 'frame_ok' || res.principal?.ep !== ep || !validBuf(res.frameBuf) || (res.subBuf != null && !validBuf(res.subBuf))) { shim._retireWorker(ep, w); return false; }
  if (shim.workers.get(ep) !== w || shim.appWindows.get(ep) !== info || shim.destroyed || shim.halted || shim.locked || shim.framedRo || info.cfgSeq !== snapCfgSeq || info.subSid !== snapSubSid || info.w !== snapW || info.h !== snapH) return false;
  let compact = '', subCompact = '';
  try { compact = TD_STRICT.decode(new Uint8Array(res.frameBuf)); if (ep === 'alien-browser' && res.subBuf && info.subSid > 0) subCompact = TD_STRICT.decode(new Uint8Array(res.subBuf)); } catch (_) { shim._retireWorker(ep, w); return false; }
  info.frameSeq = Math.max(info.frameSeq || 1, seq); shim.workerFrames++;
  shim._guardKernel(() => { if (subCompact && info.subSid > 0) shim.kernel.execHostCtrl({ op: 'host_commit_tcb_frame', sid: info.subSid, seq: info.frameSeq, compact: subCompact }); const rc = shim._appExec(ep, 'ui_commit', [info.surfaceHandle, info.frameSeq, 1, compact]); if (rc && rc.status === 'OK') shim.recomposeViewport(shim.curW, shim.curH); });
  return true;
}

// --- V2 MediaSlotState, V1 Root 15 / Permit Guards, 44.1->48 kHz Broker Resampler, & Lazy ADSP Observer ---
export const SLOT_IDLE = 0, SLOT_PENDING = 1, SLOT_ACTIVE = 2, SLOT_RETIRING = 3, SLOT_PERMANENTLY_HELD = 4, SENSOR_CAMERA = 3, SENSOR_MIC = 4, SENSOR_OFF_ACK_MS = 500;
export const MEDIA_CAPTURE_MODES = Object.freeze(['fixture', 'live']), MEDIA_DISPOSITION = Object.freeze({ PAUSE: 'PAUSE', TERMINAL: 'TERMINAL' });
const PAUSE_CAUSES = new Set(['visibilitychange_hidden', 'hide', 'minimize', 'unmap', 'view_loss', 'view_epoch_bump', 'watchdog_gap', 'heartbeat_lapse', 'producer_replace', 'permit_lapse', 'power_lost_2']), posId = (x) => isSafeInt(x) && x > 0, nonNegTs = (x) => isSafeInt(x) && x >= 0;
export const v2PermitValid = (p) => Boolean(p && p.permitSeqlockOk === 1 && p.permitValid === 1 && posId(p.permitBoot) && p.permitBoot === p.liveBoot && (p.reqSensor === SENSOR_CAMERA || p.reqSensor === SENSOR_MIC) && p.permitSensor === p.reqSensor && posId(p.permitSess) && p.permitSess === p.liveSess && posId(p.permitSessEp) && p.permitSessEp === p.liveSessEp && posId(p.permitDispEp) && p.permitDispEp === p.liveDispEp && posId(p.permitRevGen) && p.permitRevGen === p.liveRevGen && posId(p.permitPowerEp) && p.permitPowerEp === p.livePowerEp && nonNegTs(p.nowMs) && nonNegTs(p.permitExpiresMs) && p.nowMs < p.permitExpiresMs && p.viewQualified === 1);
export const osUiV2HwMediaAcquireOk = (p) => Boolean(p && p.unlocked === 1 && p.framedRo === 0 && p.quarantined === 0 && p.slotState === SLOT_IDLE && v2PermitValid(p));
export const osUiV2HwMediaPendingOk = (p) => Boolean(p && p.unlocked === 1 && p.framedRo === 0 && p.quarantined === 0 && p.slotState === SLOT_PENDING && posId(p.reqEpoch) && p.reqEpoch === p.liveEpoch && v2PermitValid(p));
export const osUiV2HwMediaActiveOk = (p) => Boolean(p && p.unlocked === 1 && p.framedRo === 0 && p.quarantined === 0 && p.slotState === SLOT_ACTIVE && posId(p.reqEpoch) && p.reqEpoch === p.liveEpoch && v2PermitValid(p));
export const osUiV2HwMediaRetireCompleteOk = (p) => Boolean(p && p.slotState === SLOT_RETIRING && p.acqSettled === 1 && p.retireFailed === 0 && (p.hasTracks === 0 || p.tracksEnded === 1) && (p.hasWorklet === 0 || p.workletDrained === 1) && (p.hasAudioCtx === 0 || p.ctxClosed === 1) && nonNegTs(p.nowMs) && nonNegTs(p.drainDeadlineMs) && p.nowMs <= p.drainDeadlineMs);
async function fetchVerifiedBytes(fetchFn, url, expectedSha, genOk) {
  const resp = await fetchFn(url); if (!genOk()) return { stale: true }; if (!resp?.ok) return { err: 'fetch_failed' };
  const bytes = copyPrivateBytes(await resp.arrayBuffer()); if (!genOk()) return { stale: true };
  const digest = await sha256HexBrowser(bytes); return !genOk() ? { stale: true } : (digest === expectedSha ? { bytes } : { err: 'digest_mismatch' });
}
const buildSensorConstraints = (sensorId, raw) => { const c = (raw && typeof raw === 'object') ? raw : {}; return sensorId === SENSOR_CAMERA ? { video: (c.video && typeof c.video === 'object') ? { ...c.video } : true, audio: false } : { audio: (c.audio && typeof c.audio === 'object') ? { ...c.audio } : true, video: false }; };
export const classifySessionDisposition = (cause, ctx = {}) => {
  if (cause !== 'power_lost_4') return PAUSE_CAUSES.has(cause) ? MEDIA_DISPOSITION.PAUSE : MEDIA_DISPOSITION.TERMINAL;
  if (ctx.duringPendingResume || !ctx.cycleTuple) return MEDIA_DISPOSITION.TERMINAL;
  const t = ctx.cycleTuple;
  return (posId(ctx.powerEp) && ctx.powerEp === t.powerEp && posId(ctx.sessEp) && ctx.sessEp === t.sessEp && Boolean(ctx.expiryRailOff)) ? MEDIA_DISPOSITION.PAUSE : MEDIA_DISPOSITION.TERMINAL;
};
export class BrokerResampler441To48 {
  constructor() { this.outBuf = new Int16Array(960); this.reset(); }
  reset() { Object.assign(this, { posNum: 0, prevSample: 0, hasPrev: false, outLen: 0, inBlocks: 0, outBlocks: 0 }); this.outBuf.fill(0); }
  ingestBlock(block) {
    const n = block.length; if (n <= 0) return [];
    const emitted = [], maxPos = (n - 1) * 160; this.inBlocks++;
    while (this.posNum <= maxPos) {
      const val = this.posNum < 0 ? Math.round(this.prevSample + (block[0] - this.prevSample) * ((this.posNum + 160) / 160)) : (() => { const idx = Math.floor(this.posNum / 160), rem = this.posNum - idx * 160; return rem === 0 ? block[idx] : Math.round(block[idx] + (block[idx + 1] - block[idx]) * (rem / 160)); })();
      this.outBuf[this.outLen++] = val < -32768 ? -32768 : (val > 32767 ? 32767 : val);
      if (this.outLen === 960) { emitted.push(this.outBuf.slice()); this.outLen = 0; this.outBlocks++; }
      this.posNum += 147;
    }
    this.prevSample = block[n - 1]; this.hasPrev = true; this.posNum -= n * 160; return emitted;
  }
}

export class DesktopAdspObserver {
  constructor(opts = {}) { Object.assign(this, { fetchFn: opts.fetchFn || ((u) => globalThis.fetch(u)), expectedProcessorSha256: opts.expectedProcessorSha256 || '', expectedWasmSha256: opts.expectedWasmSha256 || '', processorPath: opts.processorPath || './desktop_adsp_processor.mjs', wasmPath: opts.wasmPath || './alien_audio_dsp.unshared.wasm', AudioWorkletNodeCtor: opts.AudioWorkletNodeCtor || globalThis.AudioWorkletNode, createBlobUrl: opts.createBlobUrl || createPinnedModuleUrl, isMeterAllowed: opts.isMeterAllowed || (() => false), onMeter: opts.onMeter || null, onStatusChange: opts.onStatusChange || null, readinessTimeoutMs: opts.readinessTimeoutMs ?? 2000, scheduleTimer: opts.scheduleTimer || ((fn, ms) => setTimeout(fn, ms)), clearTimer: opts.clearTimer || ((id) => clearTimeout(id)), status: 'idle', banner: '', node: null, sourceNode: null, epoch: 0, lastMeter: null, _attachGen: 0, _expectedSeq: 1, _readyTimer: null }); }
  _clearReadyTimer() { if (this._readyTimer != null) { this.clearTimer(this._readyTimer); this._readyTimer = null; } }
  _fail(reason, gen = this._attachGen) { if (gen !== this._attachGen) return { ok: false, stale: true, status: this.status, banner: this.banner, reason }; this.disconnect(false); this.status = 'unavailable'; this.banner = 'DSP meter unavailable'; this.onStatusChange?.(this.status, this.banner, reason); return { ok: false, status: this.status, banner: this.banner, reason }; }
  clearMeters() { this.lastMeter = null; this.onMeter?.(null); }
  disconnect(resetStatus = true) {
    this._attachGen++; this._clearReadyTimer(); this._expectedSeq = 1;
    if (this.node) { try { this.node.port?.postMessage({ type: 'retire', epoch: this.epoch }); } catch (_) {} try { this.sourceNode?.disconnect?.(this.node); } catch (_) {} try { this.node.disconnect?.(); } catch (_) {} if (this.node.port) this.node.port.onmessage = null; this.node.onprocessorerror = null; this.node = null; }
    this.sourceNode = null; this.clearMeters();
    if (resetStatus) { this.status = 'idle'; this.banner = ''; this.onStatusChange?.(this.status, this.banner); }
  }
  async attachAfterActive({ audioCtx, sourceNode = null, epoch }) {
    if (this.node || this.status === 'attaching' || this.status === 'active') this.disconnect(false);
    const gen = ++this._attachGen, genOk = () => this._attachGen === gen; this._expectedSeq = 1; this.epoch = epoch; this.status = 'attaching'; this.banner = '';
    if (!this.isMeterAllowed() || !audioCtx?.audioWorklet?.addModule || typeof this.AudioWorkletNodeCtor !== 'function') return this._fail('worklet_unavailable', gen);
    if (!HEX64_RE.test(this.expectedProcessorSha256) || !HEX64_RE.test(this.expectedWasmSha256)) return this._fail('missing_sha256_pin', gen);
    try {
      const pr = await fetchVerifiedBytes(this.fetchFn, this.processorPath, this.expectedProcessorSha256, genOk);
      if (pr.stale) return { ok: false, stale: true, reason: 'superseded' }; if (pr.err || !this.isMeterAllowed()) return this._fail(pr.err ? `processor_${pr.err}` : 'superseded_during_attach', gen);
      if (STATIC_OR_DYN_IMPORT_RE.test(TD_STRICT.decode(pr.bytes))) return this._fail('processor_nonzero_imports', gen);
      const wr = await fetchVerifiedBytes(this.fetchFn, this.wasmPath, this.expectedWasmSha256, genOk);
      if (wr.stale) return { ok: false, stale: true, reason: 'superseded' }; if (wr.err || !this.isMeterAllowed()) return this._fail(wr.err ? `wasm_${wr.err}` : 'superseded_during_attach', gen);
      const pinned = this.createBlobUrl(pr.bytes); if (!pinned) return this._fail('blob_url_unavailable', gen);
      try { await audioCtx.audioWorklet.addModule(pinned.url); } finally { if (pinned.revoke) { try { URL.revokeObjectURL(pinned.url); } catch (_) {} } }
      if (!genOk()) return { ok: false, stale: true, reason: 'superseded' }; if (!this.isMeterAllowed()) return this._fail('superseded_during_attach', gen);
      const node = new this.AudioWorkletNodeCtor(audioCtx, 'alien-desktop-adsp', { processorOptions: { epoch, wasmBytes: wr.bytes }, numberOfInputs: 1, numberOfOutputs: 0 });
      this.node = node; this.sourceNode = sourceNode; sourceNode?.connect?.(node);
      node.onprocessorerror = (ev) => { if (genOk()) this._fail(ev?.message || 'processorerror', gen); };
      if (node.port) node.port.onmessage = (ev) => {
        const m = ev?.data; if (!m || typeof m !== 'object' || !genOk()) return;
        if (m.type === 'dsp_ready') { if (m.epoch !== epoch || this.status !== 'attaching') return; if (!this.isMeterAllowed()) { this._fail('superseded_during_attach', gen); return; } this._clearReadyTimer(); this.status = 'active'; this.banner = ''; this.onStatusChange?.('active', ''); return; }
        if (m.type === 'dsp_error') { this._fail(m.detail || 'dsp_error', gen); return; }
        if (m.type === 'meter_snapshot') {
          if (!this.isMeterAllowed()) { this.clearMeters(); return; }
          if (this.status !== 'active' || m.epoch !== epoch || !Number.isInteger(m.seq) || m.seq !== this._expectedSeq) return;
          this._expectedSeq++; this.lastMeter = { epoch: m.epoch, seq: m.seq, bands: Array.isArray(m.bands) ? m.bands.slice() : [] };
          this.onMeter?.(this.lastMeter); try { node.port.postMessage({ type: 'meter_ack', epoch: m.epoch, seq: m.seq }); } catch (_) {}
        }
      };
      this._readyTimer = this.scheduleTimer(() => { if (genOk() && this.status === 'attaching') this._fail('dsp_ready_timeout', gen); }, this.readinessTimeoutMs);
      return this.status === 'unavailable' ? { ok: false, status: this.status, banner: this.banner, reason: 'dsp_ready_timeout' } : { ok: true, status: this.status, node };
    } catch (err) { return !genOk() ? { ok: false, stale: true, reason: 'superseded' } : this._fail(err?.message || 'attach_exception', gen); }
  }
}

export class MediaSlotController {
  constructor(sensorId, opts = {}) {
    if (sensorId !== SENSOR_CAMERA && sensorId !== SENSOR_MIC) throw new Error(`invalid V1 sensorId: ${sensorId}`);
    Object.assign(this, {
      sensorId, mode: opts.mode === 'live' ? 'live' : 'fixture', slotState: SLOT_IDLE, liveEpoch: 0, acqSettled: 1, hasTracks: 0, tracksEnded: 0, hasWorklet: 0, workletDrained: 0, hasAudioCtx: 0, ctxClosed: 0, retireFailed: 0,
      tRetireEntry: 0, tAcqSettled: 0, tDrainStart: 0, drainDeadlineMs: 0, indicatorHeld: false, quarantined: false, capGranted: opts.capGranted !== false, capRevoked: false, pausedResumable: false, offAckCount: 0, onCount: 0,
      nowMs: opts.nowMs || (() => Date.now()), getRoot15Ok: opts.getRoot15Ok || (() => true), getPermitState: opts.getPermitState || (() => ({})),
      getUserMedia: opts.getUserMedia || ((c) => globalThis.navigator.mediaDevices.getUserMedia(c)), createAudioContext: opts.createAudioContext || ((o) => new (globalThis.AudioContext || globalThis.webkitAudioContext)(o)),
      addWorkletModule: opts.addWorkletModule || ((ctx, u) => ctx.audioWorklet.addModule(u)), createWorkletNode: opts.createWorkletNode || ((ctx, nm, o) => new globalThis.AudioWorkletNode(ctx, nm, o)),
      playVideo: opts.playVideo || null, workletUrl: opts.workletUrl || './desktop_worklet.mjs', expectedWorkletSha256: opts.expectedWorkletSha256 ?? opts.workletSha256,
      fetchFn: opts.fetchFn || ((u) => globalThis.fetch(u)), createBlobUrl: opts.createBlobUrl || createPinnedModuleUrl,
      scheduleTimer: opts.scheduleTimer || ((fn, ms) => setTimeout(fn, ms)), clearTimer: opts.clearTimer || ((id) => clearTimeout(id)),
      onAuthOn: opts.onAuthOn || null, onAuthOff: opts.onAuthOff || null, onQuarantine: opts.onQuarantine || null, onCapRevoked: opts.onCapRevoked || null, onPermitRevoked: opts.onPermitRevoked || null, onDeliveryDisabled: opts.onDeliveryDisabled || null, onPcmBlock: opts.onPcmBlock || null, onCameraFrame: opts.onCameraFrame || null,
      _cycle: null, _resampler: new BrokerResampler441To48(), _drainPromise: null, _drainResolve: null, _workletAckResolve: null, _retiringEpoch: 0,
    });
  }
  setMode(mode) { if (mode === 'fixture' || mode === 'live') this.mode = mode; return this.mode; }
  grantCap() { this.capGranted = true; this.capRevoked = false; }
  _guardParams(reqEpoch = this.liveEpoch) { const s = this.getPermitState() || {}; return { ...s, slotState: this.slotState, reqEpoch, liveEpoch: this.liveEpoch, reqSensor: this.sensorId, nowMs: this.nowMs(), quarantined: (s.quarantined || this.quarantined) ? 1 : 0 }; }
  _tupleMatches(cycle, gp) { const t = cycle?.tuple; return Boolean(t && gp && gp.liveBoot === t.boot && gp.reqSensor === t.sensor && gp.liveSess === t.sess && gp.liveSessEp === t.sessEp && gp.liveDispEp === t.dispEp && gp.livePowerEp === t.powerEp); }
  _classifyGuardLoss(cycle, reqEpoch, expectedState) {
    const gp = this._guardParams(reqEpoch);
    if (!this.getRoot15Ok() || gp.unlocked !== 1 || gp.framedRo !== 0 || gp.quarantined !== 0) return { cause: 'root15_lost', code: 'ERR_ROOT15_LOST' };
    if (!this._tupleMatches(cycle, gp)) return { cause: 'cycle_superseded', code: 'ERR_CYCLE_SUPERSEDED' };
    return (expectedState === SLOT_PENDING ? osUiV2HwMediaPendingOk(gp) : osUiV2HwMediaActiveOk(gp)) ? null : { cause: 'permit_lapse', code: 'ERR_PERMIT_LOST' };
  }
  _stopTracksLocal(tracks, sourceNode = null) { try { sourceNode?.disconnect?.(); } catch (_) {} let all = true; for (const t of tracks) { try { t.stop(); } catch (_) {} if (t.readyState !== 'ended') all = false; } return all; }
  _stopCycleTracksSync(cycle = this._cycle) { if (!cycle || cycle.tracks.length === 0) return; const all = this._stopTracksLocal(cycle.tracks, cycle.sourceNode); if (cycle === this._cycle && this.hasTracks === 1) this.tracksEnded = all ? 1 : 0; }
  canSampleOrIngest(reqEpoch = this.liveEpoch) {
    if (this.slotState !== SLOT_ACTIVE || !this._cycle || reqEpoch !== this.liveEpoch) return false;
    const inv = this._classifyGuardLoss(this._cycle, reqEpoch, SLOT_ACTIVE);
    if (inv) { this._cycle.adspObserver?.clearMeters(); void this.handleDisposition(inv.cause); return false; }
    return true;
  }
  sampleCameraFrame(frame) { if (!this.canSampleOrIngest(this.liveEpoch)) return { ok: false, code: 'ERR_NOT_ACTIVE', slotState: this.slotState }; this.onCameraFrame?.(frame); return { ok: true, epoch: this.liveEpoch }; }
  ingestWorkletPcmBlock(msg, origNode = this._cycle?.workletNode, origEpoch = this.liveEpoch) {
    try { origNode?.port?.postMessage({ type: 'return_credit', epoch: msg?.epoch }); } catch (_) {}
    if (!msg || !this._cycle || origEpoch !== this.liveEpoch || msg.epoch !== origEpoch || origNode !== this._cycle.workletNode) return { ok: false, dropped: true, stale: true, slotState: this.slotState };
    if (!this.canSampleOrIngest(origEpoch)) return { ok: false, dropped: true, slotState: this.slotState };
    const raw = msg.pcm, i16 = raw instanceof Int16Array ? raw : (raw instanceof ArrayBuffer && (raw.byteLength % 2) === 0 ? new Int16Array(raw) : null);
    if (!i16 || i16.length !== 960) return { ok: false, dropped: true, code: 'ERR_BAD_PCM_LEN', slotState: this.slotState };
    const out = this._cycle.audioCtx?.sampleRate === 44100 ? this._resampler.ingestBlock(i16) : [i16.slice()];
    for (const blk of out) this.onPcmBlock?.(blk, origEpoch); return { ok: true, emitted: out.length };
  }
  async attachLazyAdsp(observer) { if (this.slotState !== SLOT_ACTIVE || !this._cycle) return { ok: false, code: 'ERR_NOT_ACTIVE' }; if (this._cycle.adspObserver && this._cycle.adspObserver !== observer) this._cycle.adspObserver.disconnect(); this._cycle.adspObserver = observer; return observer.attachAfterActive({ audioCtx: this._cycle.audioCtx, sourceNode: this._cycle.sourceNode, epoch: this._cycle.epoch }); }
  async start(opts = {}) {
    const mode = opts.mode ?? this.mode;
    if (this.slotState !== SLOT_IDLE) return { ok: false, code: 'ERR_SLOT_BUSY', slotState: this.slotState };
    if (!this.capGranted || this.capRevoked) return { ok: false, code: 'ERR_CAP_REVOKED', slotState: this.slotState };
    const p0 = this._guardParams(0); if (!this.getRoot15Ok() || !osUiV2HwMediaAcquireOk(p0)) return { ok: false, code: 'ERR_PERMIT', slotState: this.slotState };
    const myEpoch = ++this.liveEpoch, cycle = { epoch: myEpoch, tuple: { boot: p0.liveBoot, sensor: this.sensorId, sess: p0.liveSess, sessEp: p0.liveSessEp, dispEp: p0.liveDispEp, powerEp: p0.livePowerEp }, tracks: [], audioCtx: null, workletNode: null, sourceNode: null, adspObserver: null };
    this._cycle = cycle;
    Object.assign(this, { slotState: SLOT_PENDING, mode, acqSettled: 1, hasTracks: 0, tracksEnded: 0, hasWorklet: 0, workletDrained: 0, hasAudioCtx: 0, ctxClosed: 0, retireFailed: 0, indicatorHeld: true, pausedResumable: false });
    this._resampler.reset();
    const stillMine = () => this._cycle === cycle && this.slotState === SLOT_PENDING && this.liveEpoch === myEpoch;
    const checkStepSync = () => { if (!stillMine()) return { ok: false, code: 'ERR_STALE_EPOCH', slotState: this.slotState, trigger: null }; const inv = this._classifyGuardLoss(cycle, myEpoch, SLOT_PENDING); return inv ? { ok: false, code: inv.code, slotState: this.slotState, trigger: inv.cause } : null; };
    const failStep = async (c) => { if (c.trigger && stillMine()) await this.handleDisposition(c.trigger); return { ok: false, code: c.code, slotState: this.slotState }; };
    const failRetire = async (code, detail) => { await this._beginRetire('setup_failure'); return detail ? { ok: false, code, detail, slotState: this.slotState } : { ok: false, code, slotState: this.slotState }; };
    const failReject = async (code, err) => { if (stillMine()) { const inv = this._classifyGuardLoss(cycle, myEpoch, SLOT_PENDING); if (inv) { await this.handleDisposition(inv.cause); return { ok: false, code: inv.code, detail: String(err?.message || err), slotState: this.slotState }; } await this._beginRetire('setup_failure'); } return { ok: false, code, detail: String(err?.message || err), slotState: this.slotState }; };
    let stream = null, cs = null;
    if (mode === 'live') {
      if (this.sensorId === SENSOR_MIC && opts.preCreateAudioCtx) { if ((cs = checkStepSync())) return failStep(cs); try { cycle.audioCtx = this.createAudioContext({ sampleRate: 48000 }); this.hasAudioCtx = 1; } catch (err) { return failReject('ERR_SETUP_FAILED', err); } }
      if ((cs = checkStepSync())) return failStep(cs);
      this.acqSettled = 0;
      try { stream = await this.getUserMedia(buildSensorConstraints(this.sensorId, opts.constraints)); } catch (err) { if (this._cycle === cycle) { this.acqSettled = 1; this.tAcqSettled = this.nowMs(); } if (this._cycle === cycle && this.slotState === SLOT_RETIRING) { this._kickDrainAfterAcqSettled(); return { ok: false, code: 'ERR_ACQ_REJECTED', slotState: this.slotState }; } return failReject('ERR_ACQ_DENIED', err); }
      const tracks = Array.isArray(stream?.getTracks?.()) ? stream.getTracks() : [];
      if (this._cycle !== cycle) { this._stopTracksLocal(tracks); return { ok: false, code: 'ERR_STALE_EPOCH', slotState: this.slotState }; }
      this.acqSettled = 1; this.tAcqSettled = this.nowMs();
      if (tracks.length > 0) { cycle.tracks = tracks; this.hasTracks = 1; this.tracksEnded = 0; }
      if (this.slotState === SLOT_RETIRING) { this._stopCycleTracksSync(cycle); this._kickDrainAfterAcqSettled(); return { ok: false, code: 'ERR_RETIRED_DURING_ACQ', slotState: this.slotState }; }
      if (!stillMine()) { this._stopTracksLocal(tracks); return { ok: false, code: 'ERR_STALE_EPOCH', slotState: this.slotState }; }
      const wantKind = this.sensorId === SENSOR_CAMERA ? 'video' : 'audio';
      if (tracks.length === 0 || tracks.some((t) => !t || t.kind !== wantKind)) { this._stopCycleTracksSync(cycle); await this._beginRetire('sensor_mismatch'); return { ok: false, code: 'ERR_SENSOR_MISMATCH', slotState: this.slotState }; }
      for (const t of tracks) t.onended = () => { if (this._cycle === cycle && this.liveEpoch === myEpoch && (this.slotState === SLOT_ACTIVE || this.slotState === SLOT_PENDING)) void this.handleDisposition('track_ended'); };
      if ((cs = checkStepSync())) return failStep(cs);
      try {
        if (this.sensorId === SENSOR_CAMERA && this.playVideo) { await this.playVideo(stream); if ((cs = checkStepSync())) return failStep(cs); }
        if (this.sensorId === SENSOR_MIC) {
          if (!cycle.audioCtx) { if ((cs = checkStepSync())) return failStep(cs); cycle.audioCtx = this.createAudioContext({ sampleRate: 48000 }); this.hasAudioCtx = 1; }
          if (cycle.audioCtx.sampleRate !== 48000 && cycle.audioCtx.sampleRate !== 44100) return failRetire('ERR_UNSUPPORTED_RATE');
          if (cycle.audioCtx.state === 'suspended' && typeof cycle.audioCtx.resume === 'function') { if ((cs = checkStepSync())) return failStep(cs); await cycle.audioCtx.resume(); if ((cs = checkStepSync())) return failStep(cs); }
          if (!HEX64_RE.test(this.expectedWorkletSha256 ?? '')) return failRetire('ERR_CORRUPT', 'missing worklet sha256 pin');
          const wr = await fetchVerifiedBytes(this.fetchFn, this.workletUrl, this.expectedWorkletSha256, stillMine);
          if (wr.stale) return { ok: false, code: 'ERR_STALE_EPOCH', slotState: this.slotState }; if ((cs = checkStepSync())) return failStep(cs); if (wr.err) return failRetire('ERR_CORRUPT', `worklet_${wr.err}`);
          const pinned = this.createBlobUrl(wr.bytes); if (!pinned) return failRetire('ERR_STATE', 'blob_url_unavailable');
          try { await this.addWorkletModule(cycle.audioCtx, pinned.url); } finally { if (pinned.revoke) { try { URL.revokeObjectURL(pinned.url); } catch (_) {} } }
          if ((cs = checkStepSync())) return failStep(cs);
          const node = this.createWorkletNode(cycle.audioCtx, 'alien-pcm-capture', { processorOptions: { epoch: myEpoch } });
          cycle.workletNode = node; this.hasWorklet = 1; this.workletDrained = 0;
          if (typeof cycle.audioCtx.createMediaStreamSource === 'function' && stream) { cycle.sourceNode = cycle.audioCtx.createMediaStreamSource(stream); cycle.sourceNode?.connect?.(node); }
          const origNode = node, origEpoch = myEpoch;
          if (origNode?.port) origNode.port.onmessage = (ev) => { const m = ev?.data; if (!m || typeof m !== 'object') return; if (m.type === 'pcm_block') this.ingestWorkletPcmBlock(m, origNode, origEpoch); else if (m.type === 'retire_ack' && origEpoch === this._retiringEpoch && m.epoch === origEpoch) this._workletAckResolve?.(); };
        }
      } catch (err) { return failReject('ERR_SETUP_FAILED', err); }
    } else if (typeof opts.fixtureSetup === 'function') { try { await opts.fixtureSetup(); } catch (err) { return failReject('ERR_SETUP_FAILED', err); } }
    if ((cs = checkStepSync())) return failStep(cs); if (this.acqSettled !== 1) return failRetire('ERR_COMMIT_DENIED');
    this.slotState = SLOT_ACTIVE; this.onCount++; this.onAuthOn?.({ sensorId: this.sensorId, epoch: myEpoch, mode: this.mode, nowMs: this.nowMs() }); return { ok: true, epoch: myEpoch, slotState: this.slotState, mode: this.mode };
  }
  handleDisposition(cause, ctx = {}) {
    const c = cause === 'power_lost_4' ? { ...ctx, cycleTuple: this._cycle?.tuple || null, duringPendingResume: Boolean(ctx.duringPendingResume || this.pausedResumable || this.slotState === SLOT_PENDING) } : ctx;
    const disp = classifySessionDisposition(cause, c);
    this.onPermitRevoked?.({ sensorId: this.sensorId, cause, disposition: disp }); this.onDeliveryDisabled?.({ sensorId: this.sensorId, cause, disposition: disp });
    this._cycle?.adspObserver?.clearMeters();
    if (disp === MEDIA_DISPOSITION.TERMINAL) { this.capRevoked = true; this.capGranted = false; this.pausedResumable = false; this.onCapRevoked?.({ sensorId: this.sensorId, cause }); }
    else this.pausedResumable = !this.quarantined && this.slotState !== SLOT_PERMANENTLY_HELD && this.capGranted && !this.capRevoked && (this.slotState === SLOT_PENDING || this.slotState === SLOT_ACTIVE || this.slotState === SLOT_RETIRING || this.pausedResumable);
    return (this.slotState === SLOT_PENDING || this.slotState === SLOT_ACTIVE) ? this._beginRetire(cause) : Promise.resolve({ ok: true, disposition: disp, slotState: this.slotState });
  }
  _beginRetire(_cause) {
    if (this.slotState === SLOT_PERMANENTLY_HELD) return Promise.resolve({ ok: false, slotState: SLOT_PERMANENTLY_HELD });
    if (this.slotState === SLOT_RETIRING) return this._drainPromise; if (this.slotState === SLOT_IDLE) return Promise.resolve({ ok: true, slotState: SLOT_IDLE });
    this._retiringEpoch = this.liveEpoch; this.slotState = SLOT_RETIRING; this.tRetireEntry = this.nowMs();
    if (this._cycle?.adspObserver) { this._cycle.adspObserver.disconnect(); this._cycle.adspObserver = null; }
    this._resampler.reset(); this._stopCycleTracksSync(this._cycle);
    this._drainPromise = new Promise((res) => { this._drainResolve = res; });
    if (this.acqSettled === 1) this._kickDrainAfterAcqSettled();
    return this._drainPromise;
  }
  _kickDrainAfterAcqSettled() { this.liveEpoch++; this.tDrainStart = Math.max(this.tRetireEntry, this.tAcqSettled); this.drainDeadlineMs = this.tDrainStart + SENSOR_OFF_ACK_MS; void this._executeDrain(); }
  async _executeDrain() {
    let settled = false, timerId = null; const cycle = this._cycle;
    const done = (res) => { if (settled) return; settled = true; if (timerId != null) this.clearTimer(timerId); const r = this._drainResolve; this._drainResolve = null; this._workletAckResolve = null; r?.(res); };
    const latchHeld = (reason) => { if (settled || this.slotState !== SLOT_RETIRING) return; try { cycle?.workletNode?.disconnect?.(); } catch (_) {} this.retireFailed = 1; this.slotState = SLOT_PERMANENTLY_HELD; this.quarantined = true; this.indicatorHeld = true; this.pausedResumable = false; this.onQuarantine?.({ sensorId: this.sensorId, reason, nowMs: this.nowMs(), drainDeadlineMs: this.drainDeadlineMs }); done({ ok: false, slotState: SLOT_PERMANENTLY_HELD, offEmitted: false, reason }); };
    const deadlineRace = new Promise((_, rej) => { timerId = this.scheduleTimer(() => rej(new Error('drain_deadline')), Math.max(0, this.drainDeadlineMs - this.nowMs()) + 1); });
    try {
      if (this.hasWorklet === 1) { const ackP = new Promise((res) => { this._workletAckResolve = res; }); try { cycle?.workletNode?.port?.postMessage({ type: 'retire', epoch: this._retiringEpoch }); } catch (_) {} await Promise.race([ackP, deadlineRace]); if (settled || this.nowMs() > this.drainDeadlineMs) { latchHeld('worklet_retire_timeout'); return; } try { cycle?.workletNode?.disconnect?.(); } catch (_) {} this.workletDrained = 1; } else this.workletDrained = 1;
      if (this.hasAudioCtx === 1) { await Promise.race([cycle.audioCtx.close(), deadlineRace]); if (settled || this.nowMs() > this.drainDeadlineMs) { latchHeld('audio_ctx_close_timeout'); return; } this.ctxClosed = 1; } else this.ctxClosed = 1;
    } catch (err) { latchHeld(err?.message || 'drain_error'); return; }
    if (settled) return;
    if (!osUiV2HwMediaRetireCompleteOk({ slotState: this.slotState, acqSettled: this.acqSettled, hasTracks: this.hasTracks, tracksEnded: this.tracksEnded, hasWorklet: this.hasWorklet, workletDrained: this.workletDrained, hasAudioCtx: this.hasAudioCtx, ctxClosed: this.ctxClosed, retireFailed: this.retireFailed, nowMs: this.nowMs(), drainDeadlineMs: this.drainDeadlineMs })) { latchHeld('retire_gate_failed'); return; }
    this._cycle = null; this.slotState = SLOT_IDLE; this.indicatorHeld = false; this.offAckCount++;
    this.onAuthOff?.({ sensorId: this.sensorId, nowMs: this.nowMs(), offAckCount: this.offAckCount }); done({ ok: true, slotState: SLOT_IDLE, offEmitted: true });
  }
}
