// examples/alien_os/desktop/web/desktop_media_bridge.mjs -- OPFS photo store, W6 DecoderPoolController,
// camera/PNG/speaker/worker bridges, V2 MediaSlotController (M-HW-STOP), 44.1->48 kHz resampler & ADSP observer.
import { encodeSyntheticSnapshotPng, workerRpc } from './desktop_worker.mjs';
import { isSafeInt } from './desktop_wm_input.mjs';
import { HEX64_RE, sha256HexBrowser } from './desktop_core.mjs';
export { sha256HexBrowser };

const TD_STRICT = new TextDecoder('utf-8', { fatal: true }), IMPORT_RE = /(?:^|[^\w$.])import(?:\s+[\w*{'"\n]|\s*\()/m, U8_SET = Uint8Array.prototype.set, ERR_STATE = Object.freeze({ ok: false, code: 'ERR_STATE' });
const isHex64 = (s) => typeof s === 'string' && HEX64_RE.test(s), closeQ = (c) => { try { c?.close(); } catch (_) {} }, revQ = (p) => { if (p?.revoke) try { URL.revokeObjectURL(p.url); } catch (_) {} };
const authGuard = (s, e0 = s.authEpoch) => () => !s.destroyed && !s.halted && !s.framedRo && !s.locked && s.authEpoch === e0;
const manDig = (m, k) => m?.[k === 'desktop_worklet.mjs' ? 'worklet_sha256' : 'worker_sha256'] || (k === 'desktop_worker.mjs' && m?.worker_script_sha256) || m?.assets_sha256?.[k] || m?.web_digests?.[k];
export function copyPrivateBytes(buf) { const src = buf instanceof Uint8Array ? buf : new Uint8Array(buf), out = new Uint8Array(new ArrayBuffer(src.byteLength)); U8_SET.call(out, src); return out; }
const createPinnedUrl = (bytes, fb = null, allow = false) => (allow && globalThis.__ALIEN_TEST_ALLOW_PATH_WORKER__ && fb) ? { url: fb, revoke: false } : (typeof Blob === 'function' &&
  typeof URL?.createObjectURL === 'function' ? (() => { try { return { url: URL.createObjectURL(new Blob([bytes], { type: 'text/javascript' })), revoke: true }; } catch (_) { return null; } })() : null);
const withPinned = async (mk, bytes, fn, ...args) => { const pin = mk(bytes, ...args); if (!pin) return null; try { return { ok: true, val: await fn(pin.url) }; } finally { revQ(pin); } };
export const SEEDED_PHOTOS = [[1, 'sunrise.png', 'warm', 0xe87e38ff, 'Golden sunrise over bay'], [2, 'coastline.png', 'ocean', 0x2698b8ff, 'Pacific rocky coast'], [7, 'beach.png', 'sand', 0xd8b65cff, 'Low tide sandbar'], [9,
  'mountains.png', 'alpine', 0x6e7ec6ff, 'High ridge summit']].map(([id, name, tag, rgba, content]) => ({ id, name, tag, rgba, content }));
export function verifyPngBytes(b) {
  if (!(b instanceof Uint8Array) || b.length < 45) return { ok: false, reason: 'buffer too small for PNG' }; const dv = new DataView(b.buffer, b.byteOffset, b.byteLength);
  if (dv.getUint32(0, false) !== 0x89504e47 || dv.getUint32(4, false) !== 0x0d0a1a0a) return { ok: false, reason: 'invalid PNG signature' };
  if (dv.getUint32(8, false) !== 13 || dv.getUint32(12, false) !== 0x49484452) return { ok: false, reason: 'invalid PNG IHDR chunk' };
  const w = dv.getUint32(16, false), h = dv.getUint32(20, false); if (w < 1 || w > 2048 || h < 1 || h > 2048) return { ok: false, reason: 'invalid PNG dimensions' };
  return (dv.getUint32(b.length - 12, false) === 0 && dv.getUint32(b.length - 8, false) === 0x49454e44) ? { ok: true, w, h, bytes: b.length } : { ok: false, reason: 'missing PNG IEND trailer' };
}
export function resolveFileTarget(items, t, fb) {
  if (t === undefined) return items[fb] || null;
  if (t && typeof t === 'object') return Object.hasOwn(t, 'id') ? (isSafeInt(t.id) ? (items.find((x) => x.id === t.id) || null) : null) : Object.hasOwn(t, 'index') ? (isSafeInt(t.index) && t.index >= 0 &&
    t.index < items.length ? items[t.index] : null) : (Object.hasOwn(t, 'name') ? (items.find((x) => x.name === String(t.name || '')) || null) : null);
  return typeof t === 'number' ? (isSafeInt(t) ? (items.find((x) => x.id === t) || null) : null) : (typeof t === 'string' ? (items.find((x) => x.name === t) || null) : null);
}

export class OpfsPhotoStore {
  constructor(o = {}) { Object.assign(this, { readOnly: Boolean(o.readOnly), backend: o.readOnly ? 'fenced-ro' : 'memory', items: SEEDED_PHOTOS.map((p) => ({ ...p })), _pngBlobs: new Map(), _nextId: 20, _dir: null }); }
  setReadOnly(f) { if (f) { this.readOnly = true; this._dir = null; this.backend = 'fenced-ro'; } }
  async init() {
    if (this.readOnly) { this._dir = null; return (this.backend = 'fenced-ro'); }
    try {
      if (typeof navigator === 'undefined' || !navigator.storage?.getDirectory) return (this.backend = 'memory');
      this._dir = await (await navigator.storage.getDirectory()).getDirectoryHandle('alienos-desktop', { create: true });
      try { const p = JSON.parse(await (await (await this._dir.getFileHandle('files_index.json', { create: false })).getFile()).text());
        if (Array.isArray(p) && p.length) { this.items = p.slice(0,
          24).map((it) => ({ id: Number(it.id) || this._nextId++, name: String(it.name || 'item.txt').slice(0, 20), tag: String(it.tag || 'saved').slice(0, 10), rgba: (Number(it.rgba) || 0x58a6ffff) >>> 0,
            content: String(it.content || '').slice(0, 120) }));
          this._nextId = Math.max(this._nextId, this.items.reduce((m, it) => Math.max(m, it.id), 19) + 1); } } catch (_) { await this._flush(); }
      this.backend = 'opfs';
    } catch (_) { this._dir = null; this.backend = 'memory'; } return this.backend;
  }
  _ok(a) { return !this.readOnly && (typeof a !== 'function' || a()); }
  async _wFile(dir, name, data) { const w = await (await dir.getFileHandle(name, { create: true })).createWritable(); await w.write(data); await w.close(); }
  async _flush(items = this.items, dir = this._dir) { if (!this.readOnly && dir) try { await this._wFile(dir, 'files_index.json', JSON.stringify(items)); } catch (_) { this.backend = 'memory'; this._dir = null; } }
  async _commit(next, dir, a, rb = null) { await this._flush(next, dir); if (this._ok(a)) return true; if (dir && !this.readOnly) { await rb?.(); try { await this._flush(this.items, dir); } catch (_) {} } return false; }
  list() { return this.items.map((it) => ({ ...it })); } listPhotos() { return this.items.filter((it) => String(it.name || '').toLowerCase().endsWith('.png')).map((it) => ({ ...it })); }
  _idx(k) { return typeof k === 'number' ? this.items.findIndex((it) => it.id === k) : this.items.findIndex((it) => it.name === String(k || '')); }
  getItem(k) { const i = this._idx(k); return i >= 0 ? { ...this.items[i] } : null; } getPngBytes(k) { const i = this._idx(k), r = i >= 0 ? this._pngBlobs.get(this.items[i].id) : null; return r ? r.slice() : null; }
  async addItem(name, tag = 'saved', rgba = 0x58a6ffff, content = '', png = null, a = null) {
    if (!this._ok(a)) return { ...ERR_STATE, detail: 'framed_ro or fenced authority refuses OPFS writes' };
    const id = this._nextId++, dir = this._dir, item = { id, name: String(name || 'note.png').replace(/[^A-Za-z0-9._-]/g, '_').slice(0, 20), tag: String(tag).slice(0, 10), rgba: rgba >>> 0, content: String(content || '').slice(0, 120) };
    let bw = false; const rm = async () => { if (bw && dir && !this.readOnly) try { await dir.removeEntry(`blob_${id}.png`); } catch (_) {} };
    if (png instanceof Uint8Array && png.length > 0 && dir) { try { await this._wFile(dir, `blob_${id}.png`, png); bw = true; } catch (_) {} if (!this._ok(a)) { await rm();
      return { ...ERR_STATE, detail: 'authority superseded during OPFS blob write' }; } }
    if (!(await this._commit([...this.items, item], dir, a, rm))) return { ...ERR_STATE, detail: 'authority superseded during OPFS add' };
    this.items.push(item); if (png instanceof Uint8Array && png.length > 0) this._pngBlobs.set(id, png.slice()); return { ...item };
  }
  async _mutKey(k, a, opName, fn) {
    if (!this._ok(a)) return { ...ERR_STATE, detail: 'framed_ro or fenced authority refuses OPFS writes' };
    const i = this._idx(k); if (i < 0) return { ok: false, code: 'ERR_ARG', detail: 'item not found' };
    const dir = this._dir, { next, apply } = fn(i, dir);
    if (!(await this._commit(next, dir, a))) return { ...ERR_STATE, detail: `authority superseded during OPFS ${opName}` }; return apply();
  }
  updateItem(k, u = {}, a = null) { return this._mutKey(k, a, 'update', (i) => { const n = { ...this.items[i] }; if (typeof u.content === 'string') n.content = u.content.replace(/[^\x20-\x7e]/g, ' ').slice(0, 120);
    if (typeof u.tag === 'string') n.tag = u.tag.slice(0, 10); if (typeof u.rgba === 'number') n.rgba = u.rgba >>> 0; if (typeof u.name === 'string' && u.name.trim()) n.name = u.name.trim().replace(/[^A-Za-z0-9._-]/g, '_').slice(0, 20);
    return { next: this.items.map((it, j) => (j === i ? n : it)), apply: () => { const ci = this._idx(n.id); if (ci >= 0) this.items[ci] = n; return { ok: true, item: { ...n } }; } }; }); }
  deleteItem(k, a = null) { return this._mutKey(k, a, 'delete', (i, dir) => { const del = { ...this.items[i] };
    return { next: this.items.filter((_, j) => j !== i), apply: async () => { const ci = this._idx(del.id); if (ci >= 0) this.items.splice(ci, 1); this._pngBlobs.delete(del.id);
      if (dir && !this.readOnly) try { await dir.removeEntry(`blob_${del.id}.png`); } catch (_) {} return { ok: true, deleted: del }; } }; }); }
}

export class DecoderPoolController {
  constructor(maxRetiring = 2) { Object.assign(this, { maxRetiring, retiringSlots: 0, activeJobId: 0, completedCount: 0, abortedCount: 0 }); }
  canAdmit() { return this.activeJobId === 0 && this.retiringSlots < this.maxRetiring; } startJob(id) { return this.canAdmit() ? ((this.activeJobId = id), true) : false; }
  completeJob(id) { return this.activeJobId === id ? ((this.activeJobId = 0), this.completedCount++, true) : false; } abortJob(id) { return this.activeJobId === id ? ((this.activeJobId = 0), this.retiringSlots++, this.abortedCount++,
    true) : false; } onRetiringSettled() { return this.retiringSlots > 0 ? (this.retiringSlots--, true) : false; }
}
export function buildExportPngBlob(store, item, lastSnap = null) {
  let png = (item && store) ? store.getPngBytes(item.id) : null; if (!png && lastSnap?.pngBytes instanceof Uint8Array) png = lastSnap.pngBytes.slice();
  if (!png) png = encodeSyntheticSnapshotPng(32, 24, (item?.id || lastSnap?.frame || 1) & 0xff);
  const chk = verifyPngBytes(png); if (!chk.ok) return { ok: false, code: 'ERR_CORRUPT', detail: chk.reason };
  const rn = item?.name || `alien_pic_${lastSnap?.frame || 1}.png`, filename = rn.toLowerCase().endsWith('.png') ? rn : `${rn}.png`;
  return { ok: true, filename, bytes: png, blob: typeof Blob === 'function' ? new Blob([png], { type: 'image/png' }) : null, size: png.length, w: chk.w, h: chk.h, validPng: true };
}
const refreshFiles = (s, msg, pic = false) => { s._refreshAppFrame('alien-files'); if (pic && s.appWindows.has('alien-pic')) s._refreshAppFrame('alien-pic'); s._notifyStatus(msg); };
const opfsBridge = async (s, fn) => { const ok = authGuard(s); if (!ok()) return { ...ERR_STATE }; const r = await fn(ok); return !ok() ? { ...ERR_STATE } : r; };
export const createFilesEntryViaBridge = (s, rawName, content = '') => opfsBridge(s,
  async (ok) => { const added = await s.opfs.addItem(String(rawName || '').trim() || `note_${s.opfs.list().length + 1}.txt`, 'user', 0x3fb950ff, content, null, ok);
  if (!ok() || !added || added.ok === false) return !ok() ? { ...ERR_STATE } : (added || { ...ERR_STATE }); s.filesInputActive = false; s.filesNewName = ''; s.selectedFileIdx = Math.max(0, s.opfs.list().length - 1);
  refreshFiles(s, `Created ${added.name} (${s.opfs.backend})`, true); return { ok: true, item: added }; });
export const saveFileEditViaBridge = (s, content, target) => opfsBridge(s, async (ok) => { const key = target !== undefined ? target : s.opfs.list()[s.selectedFileIdx]?.id; if (key === undefined) return { ok: false, code: 'ERR_ARG' };
  const r = await s.opfs.updateItem(key, { content: String(content ?? '') }, ok); if (!ok() || !r.ok) return !ok() ? { ...ERR_STATE } : r; s.filesEditActive = false; s.filesEditDraft = ''; refreshFiles(s, `Saved ${r.item.name}`);
  return r; });
export const deleteFilesEntryViaBridge = (s, target) => opfsBridge(s, async (ok) => { const found = resolveFileTarget(s.opfs.list(), target, s.selectedFileIdx); if (!found) return { ok: false, code: 'ERR_ARG' };
  const r = await s.opfs.deleteItem(found.id, ok); if (!ok() || !r.ok) return !ok() ? { ...ERR_STATE } : r; s.filesEditActive = false; s.filesEditDraft = ''; const rem = s.opfs.list().length;
  s.selectedFileIdx = rem > 0 ? Math.min(s.selectedFileIdx, rem - 1) : 0; refreshFiles(s, `Deleted ${r.deleted.name}`, true); return r; });
export function exportCurrentPngViaBridge(s) {
  if (s.halted || s.framedRo || s.locked) return { ...ERR_STATE }; const e = buildExportPngBlob(s.opfs, s._activePicItem(), s.lastSnap); if (!e.ok) return e;
  s.lastExportedPng = { filename: e.filename, size: e.size, w: e.w, h: e.h, validPng: true, bytes: e.bytes, blob: e.blob };
  if (typeof document !== 'undefined' && typeof URL?.createObjectURL === 'function' && e.blob) try { const h = URL.createObjectURL(e.blob); URL.revokeObjectURL(h); } catch (_) {} s._notifyStatus(`Exported ${e.filename} (${e.size} B PNG)`);
  return e;
}
export async function decodeFilesTilesViaBridge(s) {
  const ok = authGuard(s), dec = await s.ensureCertifiedWorker('ui-decode'), w = ok() && dec && s.workers.get('ui-decode'); if (!w) return 0;
  const items = s.opfs.list(); let n = 0;
  for (let i = 0; i < Math.min(4, items.length); i++) {
    const id = s._workerReqSeq++; if (!s.decoderPool.startJob(id)) break;
    try { const r = await workerRpc(w, { type: 'decode_tile', reqId: id, tileId: items[i].id, w: 96, h: 64 }, null, (d) => d.reqId === id && (d.type === 'tile_ok' || d.type === 'tile_err'), s.workerRpcTimeoutMs);
      if (r.type === 'tile_ok' && s.workers.get('ui-decode') === w && ok()) { s.decoderPool.completeJob(id); n++; continue; } } catch (_) {}
    if (s.decoderPool.abortJob(id)) s.decoderPool.onRetiringSettled(); s._retireWorker('ui-decode', w); break;
  }
  if (ok()) s.decodedTiles = n; return ok() ? n : 0;
}
export async function captureCameraSnapshotViaBridge(s) {
  const ep = s.authEpoch, valid = () => !s.destroyed && !s.halted && !s.framedRo && !s.locked && s.camLive && s.authEpoch === ep; if (!valid()) return { ...ERR_STATE };
  const nf = s.camFrames + 1, png = encodeSyntheticSnapshotPng(32, 24, nf); if (!verifyPngBytes(png).ok) return { ok: false, code: 'ERR_CORRUPT' };
  let rgba = 0x4b8ec4ff, pw = 32, ph = 24, viaW = false; const dec = await s.ensureCertifiedWorker('ui-decode'); if (!valid()) return { ...ERR_STATE };
  const w = dec && s.workers.get('ui-decode');
  if (w) {
    const id = s._workerReqSeq++;
    if (s.decoderPool.startJob(id)) {
      const pb = png.buffer.slice(png.byteOffset, png.byteOffset + png.byteLength); let r = null;
      try { r = await workerRpc(w, { type: 'decode_png_thumb', reqId: id, pngBuf: pb }, [pb], (d) => d.reqId === id && (d.type === 'png_ok' || d.type === 'png_err'), s.workerRpcTimeoutMs); } catch (_) {}
      if (r?.thumbBuf instanceof ArrayBuffer && r.thumbBuf.byteLength > 0) new Uint8Array(r.thumbBuf).fill(0);
      if (!valid() || s.workers.get('ui-decode') !== w) { if (s.decoderPool.abortJob(id)) s.decoderPool.onRetiringSettled(); return { ...ERR_STATE }; }
      if (r?.type === 'png_ok' && r.w === 32 && r.h === 24 && typeof r.rgba === 'number') { s.decoderPool.completeJob(id); rgba = r.rgba >>> 0; pw = r.w; ph = r.h;
        viaW = true; } else { if (s.decoderPool.abortJob(id)) s.decoderPool.onRetiringSettled(); s._retireWorker('ui-decode', w); }
    }
  }
  if (!valid() || (w && viaW && s.workers.get('ui-decode') !== w)) return { ...ERR_STATE };
  const sv = await s.opfs.addItem(`snap_${nf}.png`, 'cam', rgba, `Camera capture #${nf}`, png, valid); if (!valid() || !sv || sv.ok === false || (w && viaW && s.workers.get('ui-decode') !== w)) return { ...ERR_STATE };
  Object.assign(s, { camFrames: nf, snapRgba: rgba, snapInfo: `Snap #${nf}: PNG ${pw}x${ph} (${viaW ? 'dom=17' : 'local'})`, picSelectedItemId: sv.id || 0,
    lastSnap: { frame: nf, w: pw, h: ph, bytes: png.length, rgba, viaWorker: viaW, itemId: sv.id || 0, name: sv.name, pngBytes: png } });
  s._refreshAppFrame('alien-pic'); if (s.appWindows.has('alien-files')) s._refreshAppFrame('alien-files'); s._notifyStatus(s.snapInfo); return { ok: true, ...s.lastSnap };
}

async function fetchVerifiedBytes(fetchFn, url, sha, ok) { const r = await fetchFn(url); if (!ok()) return { stale: true }; if (!r?.ok) return { err: 'fetch_failed' }; const bytes = copyPrivateBytes(await r.arrayBuffer());
  if (!ok()) return { stale: true }; return (await sha256HexBrowser(bytes)) === sha ? (ok() ? { bytes } : { stale: true }) : (!ok() ? { stale: true } : { err: 'digest_mismatch' }); }
export async function playSpeakerChimeViaBridge(s, freqHz = 660, durationMs = 140, getAuthGen) {
  if (s.halted || s.framedRo || s.locked) return { ...ERR_STATE };
  const g0 = getAuthGen(), ok = () => !s.halted && !s.framedRo && !s.locked && getAuthGen() === g0, r = s._guardKernel(() => s.kernel.execHostCtrl({ op: 'host_audio_chime', freq_hz: freqHz, duration_ms: durationMs })); if (!r?.ok) return r;
  s.chimeCount = r.chimes || (s.chimeCount + 1); let audioState = 'headless-muted'; const Ctx = globalThis.AudioContext || globalThis.webkitAudioContext;
  if (typeof Ctx === 'function') {
    const exp = manDig(s.manifest, 'desktop_worklet.mjs');
    if (!isHex64(exp)) { s.audioWorkletVerified = false; return { ok: false, code: 'ERR_CORRUPT', detail: 'missing or malformed worklet digest', audioState: 'refused-unverified', workletVerified: false }; }
    let lc = null;
    try {
      if (!s.audioWorkletVerified || !s._workletScriptBytes || s._workletScriptSha256 !== exp) {
        const vr = await fetchVerifiedBytes(fetch, './desktop_worklet.mjs', exp, ok); if (vr.stale) return { ...ERR_STATE, detail: 'authority superseded' };
        if (vr.err) { s.audioWorkletVerified = false; s._workletScriptBytes = null; s._workletScriptSha256 = '';
          return { ok: false, code: 'ERR_CORRUPT', detail: vr.err === 'digest_mismatch' ? 'worklet digest mismatch' : 'worklet fetch failed', audioState: 'refused-unverified', workletVerified: false }; }
        s._workletScriptBytes = vr.bytes; s._workletScriptSha256 = exp; s.audioWorkletVerified = true;
      }
      if (!s.audioCtx) {
        lc = new Ctx();
        if (lc.audioWorklet?.addModule) {
          if (!(await withPinned(createPinnedUrl, s._workletScriptBytes, (u) => lc.audioWorklet.addModule(u)))) { closeQ(lc); return { ...ERR_STATE, detail: 'cannot create pinned worklet URL' }; }
          if (!ok()) { closeQ(lc); return { ...ERR_STATE, detail: 'authority superseded' }; }
          if (s.audioCtx) { closeQ(lc); lc = null; } else if (typeof globalThis.AudioWorkletNode === 'function') { const nd = new globalThis.AudioWorkletNode(lc, 'alien-chime-synth'); nd.connect(lc.destination); s.audioWorkletNode = nd; }
        }
        if (lc) { if (s.audioCtx) closeQ(lc); else s.audioCtx = lc; lc = null; }
      }
      if (s.audioCtx?.state === 'suspended' && typeof s.audioCtx.resume === 'function') { await Promise.race([s.audioCtx.resume(), new Promise((res) => setTimeout(res, 40))]);
        if (!ok()) return { ...ERR_STATE, detail: 'authority superseded' }; }
      if (s.audioWorkletNode && s.audioCtx?.state === 'running') { s.audioWorkletNode.port.postMessage({ type: 'chime', freqHz, durationMs }); audioState = 'played'; } else audioState = s.audioCtx?.state || 'suspended';
    } catch (_) { closeQ(lc); audioState = 'headless-muted'; }
  }
  if (!ok()) return { ...ERR_STATE, detail: 'authority superseded' }; s._notifyStatus(`Audio chime #${s.chimeCount} (${audioState})`); return { ...r, audioState, workletVerified: s.audioWorkletVerified };
}
export async function ensureCertifiedWorkerViaBridge(s, ep, appMeta) {
  const act = authGuard(s); if (!act() || typeof Worker === 'undefined' || !s.manifest) return null;
  if (s.workers.has(ep) && s.workerMeta.get(ep)?.booted) return s.workerMeta.get(ep); if (s._pendingBoots.has(ep)) return s._pendingBoots.get(ep);
  const meta = appMeta[ep], info = meta && s.manifest.workers?.[meta.workerKey]; if (!info || !isHex64(info.cid)) return null;
  const inc = s._workerIncSeq++, p = (async () => {
    let w = null;
    try {
      const expS = manDig(s.manifest, 'desktop_worker.mjs'); if (!isHex64(expS) || typeof fetch !== 'function') return null;
      if (!s._workerScriptVerified || !s._workerScriptBytes || s._workerScriptSha256 !== expS) { const sr = await fetchVerifiedBytes(fetch, './desktop_worker.mjs', expS, act); if (!sr.bytes) return null;
        s._workerScriptBytes = sr.bytes; s._workerScriptSha256 = expS; s._workerScriptVerified = true; }
      const wr = await fetchVerifiedBytes(fetch, `./${info.file}`, info.cid, act); if (!wr.bytes) return null;
      const wb = wr.bytes.buffer, boot = await withPinned(createPinnedUrl, s._workerScriptBytes, (u) => { w = new Worker(u, { type: 'module' });
        return workerRpc(w, { type: 'boot', wasmBytes: wb, expectedCid: info.cid, maxPages: info.max_pages, dom: meta.dom, gen: 1, ep }, [wb], (d) => d.type === 'boot_ok' || d.type === 'boot_err', s.workerRpcTimeoutMs); },
          './desktop_worker.mjs', true);
      if (!boot) return null; const br = boot.val;
      if (br.type !== 'boot_ok' || !act() || br.cid !== info.cid || !isSafeInt(br.memMin) || br.memMin < 1 || (info.min_pages !== undefined && br.memMin !== info.min_pages) || !isSafeInt(br.memMax) || br.memMax < br.memMin ||
        br.memMax !== info.max_pages) { try { w.terminate(); } catch (_) {} return null; }
      const rid = s._workerReqSeq++, sr2 = await workerRpc(w, { type: 'step', reqId: rid, w: s.curW, h: s.curH }, null, (d) => d.reqId === rid && (d.type === 'step_ok' || d.type === 'step_err'), s.workerRpcTimeoutMs);
      if (sr2.type !== 'step_ok' || !act()) { try { w.terminate(); } catch (_) {} return null; }
      s.workers.set(ep, w); const rec = { ep, dom: meta.dom, file: info.file, cid: br.cid, cidShort: br.cid.slice(0, 10), memMin: br.memMin, memMax: br.memMax, stepOut: sr2.result, booted: true, incarnation: inc, worker: w };
      s.workerMeta.set(ep, rec); return rec;
    } catch (_) { try { w?.terminate(); } catch (_) {} return null; } finally { if (s._pendingBoots.get(ep) === p) s._pendingBoots.delete(ep); }
  })();
  s._pendingBoots.set(ep, p); return p;
}
export async function refreshViaWorkerViaBridge(s, ep) {
  if (ep === 'sec-inspector') { s._refreshAppFrame(ep); return true; }
  const info = s.appWindows.get(ep), w = s.workers.get(ep); if (!info || !w || s.destroyed || s.locked || s.framedRo || s.halted) return false;
  const { cfgSeq: c0, subSid: ss0, w: sw, h: sh } = info, seq = (info.frameSeq || 1) + 1, rid = s._workerReqSeq++; let r = null;
  try { r = await workerRpc(w, { type: 'render_frame', reqId: rid, ep, seq, w: sw, h: sh, subW: ep === 'alien-browser' ? (info.subW || sw - 20) : 0, subH: ep === 'alien-browser' ? (info.subH || Math.max(60, sh - 76)) : 0,
    state: s._appState(ep) }, null, (d) => d.reqId === rid && (d.type === 'frame_ok' || d.type === 'frame_err'), s.workerRpcTimeoutMs); } catch (_) { s._retireWorker(ep, w);
    return false; }
  const vb = (b) => b instanceof ArrayBuffer && b.byteLength > 0 && b.byteLength <= 65536;
  if (!r || r.type !== 'frame_ok' || r.principal?.ep !== ep || !vb(r.frameBuf) || (r.subBuf != null && !vb(r.subBuf))) { s._retireWorker(ep, w); return false; }
  if (s.workers.get(ep) !== w || s.appWindows.get(ep) !== info || s.destroyed || s.halted || s.locked || s.framedRo || info.cfgSeq !== c0 || info.subSid !== ss0 || info.w !== sw || info.h !== sh) return false;
  try { TD_STRICT.decode(new Uint8Array(r.frameBuf)); if (r.subBuf != null) TD_STRICT.decode(new Uint8Array(r.subBuf)); } catch (_) { s._retireWorker(ep, w); return false; }
  if (Number.isSafeInteger(r.cols) && r.cols > 0) info.workerCols = r.cols;
  info.frameSeq = Math.max(info.frameSeq || 1, seq - 1); s.workerFrames++;
  s._refreshAppFrame(ep, ep === 'alien-browser' && info.subSid > 0); return true;
}

export const SLOT_IDLE = 0, SLOT_PENDING = 1, SLOT_ACTIVE = 2, SLOT_RETIRING = 3, SLOT_PERMANENTLY_HELD = 4, SENSOR_CAMERA = 3, SENSOR_MIC = 4, SENSOR_OFF_ACK_MS = 500;
export const MEDIA_CAPTURE_MODES = Object.freeze(['fixture', 'live']), MEDIA_DISPOSITION = Object.freeze({ PAUSE: 'PAUSE', TERMINAL: 'TERMINAL' });
const PAUSE_CAUSES = new Set('visibilitychange_hidden,hide,minimize,unmap,view_loss,view_epoch_bump,watchdog_gap,heartbeat_lapse,producer_replace,permit_lapse,power_lost_2'.split(',')), posId = (x) => isSafeInt(x) && x > 0,
  nnTs = (x) => isSafeInt(x) && x >= 0;
export const v2PermitValid = (p) => Boolean(p && p.permitSeqlockOk === 1 && p.permitValid === 1 && posId(p.permitBoot) && p.permitBoot === p.liveBoot && (p.reqSensor === SENSOR_CAMERA || p.reqSensor === SENSOR_MIC) &&
  p.permitSensor === p.reqSensor && posId(p.permitSess) && p.permitSess === p.liveSess && posId(p.permitSessEp) && p.permitSessEp === p.liveSessEp && posId(p.permitDispEp) && p.permitDispEp === p.liveDispEp && posId(p.permitRevGen) &&
  p.permitRevGen === p.liveRevGen && posId(p.permitPowerEp) && p.permitPowerEp === p.livePowerEp && nnTs(p.nowMs) && nnTs(p.permitExpiresMs) && p.nowMs < p.permitExpiresMs && p.viewQualified === 1);
const hwOk = (p, st) => Boolean(p && p.unlocked === 1 && p.framedRo === 0 && p.quarantined === 0 && p.slotState === st && v2PermitValid(p));
export const osUiV2HwMediaAcquireOk = (p) => hwOk(p, SLOT_IDLE), osUiV2HwMediaPendingOk = (p) => hwOk(p, SLOT_PENDING) && posId(p.reqEpoch) && p.reqEpoch === p.liveEpoch, osUiV2HwMediaActiveOk = (p) => hwOk(p, SLOT_ACTIVE) &&
  posId(p.reqEpoch) && p.reqEpoch === p.liveEpoch;
export const osUiV2HwMediaRetireCompleteOk = (p) => Boolean(p && p.slotState === SLOT_RETIRING && p.acqSettled === 1 && p.retireFailed === 0 && (p.hasTracks === 0 || p.tracksEnded === 1) && (p.hasWorklet === 0 || p.workletDrained === 1) &&
  (p.hasAudioCtx === 0 || p.ctxClosed === 1) && nnTs(p.nowMs) && nnTs(p.drainDeadlineMs) && p.nowMs <= p.drainDeadlineMs);
const sensorCons = (sid, raw) => { const c = (raw && typeof raw === 'object') ? raw : {};
  return sid === SENSOR_CAMERA ? { video: (c.video && typeof c.video === 'object') ? { ...c.video } : true, audio: false } : { audio: (c.audio && typeof c.audio === 'object') ? { ...c.audio } : true, video: false }; };
export const classifySessionDisposition = (cause, ctx = {}) => cause !== 'power_lost_4' ? (PAUSE_CAUSES.has(cause) ? MEDIA_DISPOSITION.PAUSE : MEDIA_DISPOSITION.TERMINAL) : (!ctx.duringPendingResume && ctx.cycleTuple &&
  posId(ctx.powerEp) && ctx.powerEp === ctx.cycleTuple.powerEp && posId(ctx.sessEp) && ctx.sessEp === ctx.cycleTuple.sessEp && Boolean(ctx.expiryRailOff) ? MEDIA_DISPOSITION.PAUSE : MEDIA_DISPOSITION.TERMINAL);
export class BrokerResampler441To48 {
  constructor() { this.outBuf = new Int16Array(960); this.reset(); } reset() { Object.assign(this, { posNum: 0, prevSample: 0, hasPrev: false, outLen: 0, inBlocks: 0, outBlocks: 0 }); this.outBuf.fill(0); }
  ingestBlock(blk) {
    const n = blk.length; if (n <= 0) return []; const out = [], maxP = (n - 1) * 160; this.inBlocks++;
    while (this.posNum <= maxP) { let v; if (this.posNum < 0) v = Math.round(this.prevSample + (blk[0] - this.prevSample) * ((this.posNum + 160) / 160));
      else { const i = Math.floor(this.posNum / 160), r = this.posNum - i * 160; v = r === 0 ? blk[i] : Math.round(blk[i] + (blk[i + 1] - blk[i]) * (r / 160)); } this.outBuf[this.outLen++] = v < -32768 ? -32768 : (v > 32767 ? 32767 : v);
      if (this.outLen === 960) { out.push(this.outBuf.slice()); this.outLen = 0; this.outBlocks++; } this.posNum += 147; }
    this.prevSample = blk[n - 1]; this.hasPrev = true; this.posNum -= n * 160; return out;
  }
}

export class DesktopAdspObserver {
  constructor(o = {}) { Object.assign(this, { fetchFn: o.fetchFn || ((u) => globalThis.fetch(u)), expectedProcessorSha256: o.expectedProcessorSha256 || '', expectedWasmSha256: o.expectedWasmSha256 || '', processorPath: o.processorPath ||
    './desktop_adsp_processor.mjs', wasmPath: o.wasmPath || './alien_audio_dsp.unshared.wasm', AudioWorkletNodeCtor: o.AudioWorkletNodeCtor || globalThis.AudioWorkletNode, createBlobUrl: o.createBlobUrl || createPinnedUrl,
    isMeterAllowed: o.isMeterAllowed || (() => false), onMeter: o.onMeter || null, onStatusChange: o.onStatusChange || null, readinessTimeoutMs: o.readinessTimeoutMs ?? 2000, scheduleTimer: o.scheduleTimer ||
    ((fn, ms) => setTimeout(fn, ms)), clearTimer: o.clearTimer || ((id) => clearTimeout(id)), status: 'idle', banner: '', node: null, sourceNode: null, epoch: 0, lastMeter: null, _attachGen: 0, _expectedSeq: 1, _readyTimer: null }); }
  _clrT() { if (this._readyTimer != null) { this.clearTimer(this._readyTimer); this._readyTimer = null; } } clearMeters() { this.lastMeter = null; this.onMeter?.(null); }
  _fail(reason, gen = this._attachGen) { if (gen !== this._attachGen) return { ok: false, stale: true, status: this.status, banner: this.banner, reason }; this.disconnect(false); this.status = 'unavailable';
    this.banner = 'DSP meter unavailable'; this.onStatusChange?.(this.status, this.banner, reason); return { ok: false, status: this.status, banner: this.banner, reason }; }
  disconnect(reset = true) { this._attachGen++; this._clrT(); this._expectedSeq = 1;
    if (this.node) { try { this.node.port?.postMessage({ type: 'retire',
      epoch: this.epoch }); } catch (_) {} try { this.sourceNode?.disconnect?.(this.node); } catch (_) {} try { this.node.disconnect?.(); } catch (_) {} if (this.node.port) this.node.port.onmessage = null;
      this.node.onprocessorerror = null; this.node = null; } this.sourceNode = null;
    this.clearMeters(); if (reset) { this.status = 'idle'; this.banner = ''; this.onStatusChange?.(this.status, this.banner); } }
  async attachAfterActive({ audioCtx, sourceNode = null, epoch }) {
    if (this.node || this.status === 'attaching' || this.status === 'active') this.disconnect(false);
    const gen = ++this._attachGen, ok = () => this._attachGen === gen; this._expectedSeq = 1; this.epoch = epoch; this.status = 'attaching'; this.banner = '';
    if (!this.isMeterAllowed() || !audioCtx?.audioWorklet?.addModule || typeof this.AudioWorkletNodeCtor !== 'function') return this._fail('worklet_unavailable', gen);
    if (!isHex64(this.expectedProcessorSha256) || !isHex64(this.expectedWasmSha256)) return this._fail('missing_sha256_pin', gen);
    try {
      const pr = await fetchVerifiedBytes(this.fetchFn, this.processorPath, this.expectedProcessorSha256, ok); if (pr.stale) return { ok: false, stale: true, reason: 'superseded' };
      if (pr.err || !this.isMeterAllowed()) return this._fail(pr.err ? `processor_${pr.err}` : 'superseded_during_attach', gen);
      if (IMPORT_RE.test(TD_STRICT.decode(pr.bytes))) return this._fail('processor_nonzero_imports', gen);
      const wr = await fetchVerifiedBytes(this.fetchFn, this.wasmPath, this.expectedWasmSha256, ok); if (wr.stale) return { ok: false, stale: true, reason: 'superseded' };
      if (wr.err || !this.isMeterAllowed()) return this._fail(wr.err ? `wasm_${wr.err}` : 'superseded_during_attach', gen);
      if (!(await withPinned(this.createBlobUrl, pr.bytes, (u) => audioCtx.audioWorklet.addModule(u)))) return this._fail('blob_url_unavailable', gen);
      if (!ok()) return { ok: false, stale: true, reason: 'superseded' }; if (!this.isMeterAllowed()) return this._fail('superseded_during_attach', gen);
      const nd = new this.AudioWorkletNodeCtor(audioCtx, 'alien-desktop-adsp', { processorOptions: { epoch, wasmBytes: wr.bytes }, numberOfInputs: 1, numberOfOutputs: 0 });
      this.node = nd; this.sourceNode = sourceNode; sourceNode?.connect?.(nd); nd.onprocessorerror = (ev) => { if (ok()) this._fail(ev?.message || 'processorerror', gen); };
      if (nd.port) nd.port.onmessage = ({ data: m }) => { if (!m || typeof m !== 'object' || !ok()) return;
        if (m.type === 'dsp_ready') { if (m.epoch !== epoch || this.status !== 'attaching') return; if (!this.isMeterAllowed()) return void this._fail('superseded_during_attach', gen); this._clrT(); this.status = 'active';
          this.banner = ''; this.onStatusChange?.('active', ''); } else if (m.type === 'dsp_error') this._fail(m.detail || 'dsp_error', gen);
        else if (m.type === 'meter_snapshot') { if (!this.isMeterAllowed()) return void this.clearMeters(); if (this.status !== 'active' || m.epoch !== epoch || !Number.isInteger(m.seq) || m.seq !== this._expectedSeq) return;
          this._expectedSeq++; this.lastMeter = { epoch: m.epoch, seq: m.seq, bands: Array.isArray(m.bands) ? m.bands.slice() : [] }; this.onMeter?.(this.lastMeter);
          try { nd.port.postMessage({ type: 'meter_ack', epoch: m.epoch, seq: m.seq }); } catch (_) {} } };
      this._readyTimer = this.scheduleTimer(() => { if (ok() && this.status === 'attaching') this._fail('dsp_ready_timeout', gen); }, this.readinessTimeoutMs);
      return this.status === 'unavailable' ? { ok: false, status: this.status, banner: this.banner, reason: 'dsp_ready_timeout' } : { ok: true, status: this.status, node: nd };
    } catch (e) { return !ok() ? { ok: false, stale: true, reason: 'superseded' } : this._fail(e?.message || 'attach_exception', gen); }
  }
}

export class MediaSlotController {
  constructor(sensorId, o = {}) {
    if (sensorId !== SENSOR_CAMERA && sensorId !== SENSOR_MIC) throw new Error(`invalid V1 sensorId: ${sensorId}`);
    Object.assign(this, { sensorId, mode: o.mode === 'live' ? 'live' : 'fixture', slotState: SLOT_IDLE, liveEpoch: 0, acqSettled: 1, hasTracks: 0, tracksEnded: 0, hasWorklet: 0, workletDrained: 0, hasAudioCtx: 0, ctxClosed: 0,
      retireFailed: 0, tRetireEntry: 0, tAcqSettled: 0, tDrainStart: 0, drainDeadlineMs: 0, indicatorHeld: false, quarantined: false, capGranted: o.capGranted === true, capRevoked: false, pausedResumable: false, offAckCount: 0, onCount: 0,
      nowMs: o.nowMs || (() => Date.now()), getRoot15Ok: o.getRoot15Ok || (() => true), getPermitState: o.getPermitState || (() => ({})), getUserMedia: o.getUserMedia || ((c) => globalThis.navigator.mediaDevices.getUserMedia(c)),
      createAudioContext: o.createAudioContext || ((x) => new (globalThis.AudioContext || globalThis.webkitAudioContext)(x)), addWorkletModule: o.addWorkletModule || ((ctx, u) => ctx.audioWorklet.addModule(u)),
      createWorkletNode: o.createWorkletNode || ((ctx, nm, x) => new globalThis.AudioWorkletNode(ctx, nm, x)), playVideo: o.playVideo || null, workletUrl: o.workletUrl || './desktop_worklet.mjs',
      expectedWorkletSha256: o.expectedWorkletSha256 ?? o.workletSha256, fetchFn: o.fetchFn || ((u) => globalThis.fetch(u)), createBlobUrl: o.createBlobUrl || createPinnedUrl, scheduleTimer: o.scheduleTimer ||
      ((fn, ms) => setTimeout(fn, ms)), clearTimer: o.clearTimer || ((id) => clearTimeout(id)), onAuthOn: o.onAuthOn || null, onAuthOff: o.onAuthOff || null, onQuarantine: o.onQuarantine || null, onCapRevoked: o.onCapRevoked || null,
      onPermitRevoked: o.onPermitRevoked || null, onDeliveryDisabled: o.onDeliveryDisabled || null, onPcmBlock: o.onPcmBlock || null, onCameraFrame: o.onCameraFrame || null, _cycle: null, _resampler: new BrokerResampler441To48(),
      _drainPromise: null, _drainResolve: null, _workletAckResolve: null, _retiringEpoch: 0 });
  }
  setMode(m) { if (m === 'fixture' || m === 'live') this.mode = m; return this.mode; } grantCap() { this.capGranted = true; this.capRevoked = false; }
  _gp(req = this.liveEpoch) { const s = this.getPermitState() || {};
    return { ...s, slotState: this.slotState, reqEpoch: req, liveEpoch: this.liveEpoch, reqSensor: this.sensorId, nowMs: this.nowMs(), quarantined: (s.quarantined || this.quarantined) ? 1 : 0 }; }
  _guardLoss(cy, req, exp) { const gp = this._gp(req), t = cy?.tuple; if (!this.getRoot15Ok() || gp.unlocked !== 1 || gp.framedRo !== 0 || gp.quarantined !== 0) return { cause: 'root15_lost', code: 'ERR_ROOT15_LOST' };
    if (!t || gp.liveBoot !== t.boot || gp.reqSensor !== t.sensor || gp.liveSess !== t.sess || gp.liveSessEp !== t.sessEp || gp.liveDispEp !== t.dispEp || gp.livePowerEp !== t.powerEp) return { cause: 'cycle_superseded',
      code: 'ERR_CYCLE_SUPERSEDED' };
    return (exp === SLOT_PENDING ? osUiV2HwMediaPendingOk(gp) : osUiV2HwMediaActiveOk(gp)) ? null : { cause: 'permit_lapse', code: 'ERR_PERMIT_LOST' }; }
  _stopTracks(ts, src = null) { try { src?.disconnect?.(); } catch (_) {} let all = true; for (const t of ts) { try { t.stop(); } catch (_) {} if (t.readyState !== 'ended') all = false; } return all; }
  _stopCycle(cy = this._cycle) { if (cy?.tracks.length) { const a = this._stopTracks(cy.tracks, cy.sourceNode); if (cy === this._cycle && this.hasTracks === 1) this.tracksEnded = a ? 1 : 0; } }
  canSampleOrIngest(req = this.liveEpoch) { if (this.slotState !== SLOT_ACTIVE || !this._cycle || req !== this.liveEpoch) return false; const inv = this._guardLoss(this._cycle, req, SLOT_ACTIVE);
    if (inv) { this._cycle.adspObserver?.clearMeters(); void this.handleDisposition(inv.cause); return false; } return true; }
  sampleCameraFrame(f) { if (!this.canSampleOrIngest(this.liveEpoch)) return { ok: false, code: 'ERR_NOT_ACTIVE', slotState: this.slotState }; this.onCameraFrame?.(f); return { ok: true, epoch: this.liveEpoch }; }
  ingestWorkletPcmBlock(m, nd = this._cycle?.workletNode, ep = this.liveEpoch) {
    try { nd?.port?.postMessage({ type: 'return_credit', epoch: m?.epoch }); } catch (_) {}
    if (!m || !this._cycle || ep !== this.liveEpoch || m.epoch !== ep || nd !== this._cycle.workletNode) return { ok: false, dropped: true, stale: true, slotState: this.slotState };
    if (!this.canSampleOrIngest(ep)) return { ok: false, dropped: true, slotState: this.slotState };
    const r = m.pcm, i16 = r instanceof Int16Array ? r : (r instanceof ArrayBuffer && !(r.byteLength % 2) ? new Int16Array(r) : null);
    if (!i16 || i16.length !== 960) return { ok: false, dropped: true, code: 'ERR_BAD_PCM_LEN', slotState: this.slotState };
    const out = this._cycle.audioCtx?.sampleRate === 44100 ? this._resampler.ingestBlock(i16) : [i16.slice()]; for (const b of out) this.onPcmBlock?.(b, ep); return { ok: true, emitted: out.length };
  }
  async attachLazyAdsp(obs) { if (this.slotState !== SLOT_ACTIVE || !this._cycle) return { ok: false, code: 'ERR_NOT_ACTIVE' }; if (this._cycle.adspObserver && this._cycle.adspObserver !== obs) this._cycle.adspObserver.disconnect();
    this._cycle.adspObserver = obs; return obs.attachAfterActive({ audioCtx: this._cycle.audioCtx, sourceNode: this._cycle.sourceNode, epoch: this._cycle.epoch }); }
  async start(opts = {}) {
    const mode = opts.mode ?? this.mode; if (this.slotState !== SLOT_IDLE) return { ok: false, code: 'ERR_SLOT_BUSY', slotState: this.slotState };
    if (!this.capGranted || this.capRevoked) return { ok: false, code: 'ERR_CAP_REVOKED', slotState: this.slotState };
    const p0 = this._gp(0); if (!this.getRoot15Ok() || !osUiV2HwMediaAcquireOk(p0)) return { ok: false, code: 'ERR_PERMIT', slotState: this.slotState };
    const ep = ++this.liveEpoch, cy = { epoch: ep, tuple: { boot: p0.liveBoot, sensor: this.sensorId, sess: p0.liveSess, sessEp: p0.liveSessEp, dispEp: p0.liveDispEp, powerEp: p0.livePowerEp }, tracks: [], audioCtx: null,
      workletNode: null, sourceNode: null, adspObserver: null };
    this._cycle = cy;
    Object.assign(this, { slotState: SLOT_PENDING, mode, acqSettled: 1, hasTracks: 0, tracksEnded: 0, hasWorklet: 0, workletDrained: 0, hasAudioCtx: 0, ctxClosed: 0, retireFailed: 0, indicatorHeld: true, pausedResumable: false });
    this._resampler.reset();
    const mine = () => this._cycle === cy && this.slotState === SLOT_PENDING && this.liveEpoch === ep;
    const chk = async () => { if (!mine()) return { ok: false, code: 'ERR_STALE_EPOCH', slotState: this.slotState }; const i = this._guardLoss(cy, ep, SLOT_PENDING); if (!i) return null; await this.handleDisposition(i.cause);
      return { ok: false, code: i.code, slotState: this.slotState }; };
    const fRet = async (code, detail) => { await this._beginRetire(); return detail ? { ok: false, code, detail, slotState: this.slotState } : { ok: false, code, slotState: this.slotState }; };
    const fRej = async (code, err) => { if (mine()) { const i = this._guardLoss(cy, ep, SLOT_PENDING);
      if (i) { await this.handleDisposition(i.cause);
        return { ok: false, code: i.code, detail: String(err?.message || err), slotState: this.slotState }; } await this._beginRetire(); } return { ok: false, code, detail: String(err?.message || err), slotState: this.slotState }; };
    let strm = null, fail = null;
    if (mode === 'live') {
      if (this.sensorId === SENSOR_MIC && opts.preCreateAudioCtx) { if ((fail = await chk())) return fail;
        try { cy.audioCtx = this.createAudioContext({ sampleRate: 48000 }); this.hasAudioCtx = 1; } catch (e) { return fRej('ERR_SETUP_FAILED', e); } }
      if ((fail = await chk())) return fail; this.acqSettled = 0;
      try { strm = await this.getUserMedia(sensorCons(this.sensorId, opts.constraints)); } catch (e) { if (this._cycle === cy) { this.acqSettled = 1;
        this.tAcqSettled = this.nowMs(); } if (this._cycle === cy && this.slotState === SLOT_RETIRING) { this._kickDrain(); return { ok: false, code: 'ERR_ACQ_REJECTED', slotState: this.slotState }; } return fRej('ERR_ACQ_DENIED', e); }
      const ts = Array.isArray(strm?.getTracks?.()) ? strm.getTracks() : []; if (this._cycle !== cy) { this._stopTracks(ts); return { ok: false, code: 'ERR_STALE_EPOCH', slotState: this.slotState }; }
      this.acqSettled = 1; this.tAcqSettled = this.nowMs(); if (ts.length) { cy.tracks = ts; this.hasTracks = 1; this.tracksEnded = 0; }
      if (this.slotState === SLOT_RETIRING) { this._stopCycle(cy); this._kickDrain(); return { ok: false, code: 'ERR_RETIRED_DURING_ACQ', slotState: this.slotState }; } if (!mine()) { this._stopTracks(ts);
        return { ok: false, code: 'ERR_STALE_EPOCH', slotState: this.slotState }; }
      const wk = this.sensorId === SENSOR_CAMERA ? 'video' : 'audio'; if (!ts.length || ts.some((t) => !t || t.kind !== wk)) { this._stopCycle(cy); return fRet('ERR_SENSOR_MISMATCH'); }
      for (const t of ts) t.onended = () => { if (this._cycle === cy && this.liveEpoch === ep && (this.slotState === SLOT_ACTIVE || this.slotState === SLOT_PENDING)) void this.handleDisposition('track_ended'); };
      if ((fail = await chk())) return fail;
      try {
        if (this.sensorId === SENSOR_CAMERA && this.playVideo) { await this.playVideo(strm); if ((fail = await chk())) return fail; }
        if (this.sensorId === SENSOR_MIC) {
          if (!cy.audioCtx) { if ((fail = await chk())) return fail; cy.audioCtx = this.createAudioContext({ sampleRate: 48000 }); this.hasAudioCtx = 1; }
          if (cy.audioCtx.sampleRate !== 48000 && cy.audioCtx.sampleRate !== 44100) return fRet('ERR_UNSUPPORTED_RATE');
          if (cy.audioCtx.state === 'suspended' && typeof cy.audioCtx.resume === 'function') { if ((fail = await chk())) return fail; await cy.audioCtx.resume(); if ((fail = await chk())) return fail; }
          if (!isHex64(this.expectedWorkletSha256 ?? '')) return fRet('ERR_CORRUPT', 'missing worklet sha256 pin');
          const wr = await fetchVerifiedBytes(this.fetchFn, this.workletUrl, this.expectedWorkletSha256, mine); if (wr.stale) return { ok: false, code: 'ERR_STALE_EPOCH', slotState: this.slotState };
          if ((fail = await chk())) return fail; if (wr.err) return fRet('ERR_CORRUPT', `worklet_${wr.err}`);
          if (!(await withPinned(this.createBlobUrl, wr.bytes, (u) => this.addWorkletModule(cy.audioCtx, u)))) return fRet('ERR_STATE', 'blob_url_unavailable'); if ((fail = await chk())) return fail;
          const nd = this.createWorkletNode(cy.audioCtx, 'alien-pcm-capture', { processorOptions: { epoch: ep } }); cy.workletNode = nd; this.hasWorklet = 1; this.workletDrained = 0;
          if (typeof cy.audioCtx.createMediaStreamSource === 'function' && strm) { cy.sourceNode = cy.audioCtx.createMediaStreamSource(strm); cy.sourceNode?.connect?.(nd); }
          if (nd?.port) nd.port.onmessage = ({ data: m }) => { if (!m || typeof m !== 'object') return; if (m.type === 'pcm_block') this.ingestWorkletPcmBlock(m, nd, ep);
            else if (m.type === 'retire_ack' && ep === this._retiringEpoch && m.epoch === ep) this._workletAckResolve?.(); };
        }
      } catch (e) { return fRej('ERR_SETUP_FAILED', e); }
    } else if (typeof opts.fixtureSetup === 'function') { try { await opts.fixtureSetup(); } catch (e) { return fRej('ERR_SETUP_FAILED', e); } }
    if ((fail = await chk())) return fail; if (this.acqSettled !== 1) return fRet('ERR_COMMIT_DENIED');
    this.slotState = SLOT_ACTIVE; this.onCount++; this.onAuthOn?.({ sensorId: this.sensorId, epoch: ep, mode: this.mode, nowMs: this.nowMs() }); return { ok: true, epoch: ep, slotState: this.slotState, mode: this.mode };
  }
  handleDisposition(cause, ctx = {}) {
    const c = cause === 'power_lost_4' ? { ...ctx, cycleTuple: this._cycle?.tuple || null, duringPendingResume: Boolean(ctx.duringPendingResume || this.pausedResumable || this.slotState === SLOT_PENDING) } : ctx,
      disp = classifySessionDisposition(cause, c);
    this.onPermitRevoked?.({ sensorId: this.sensorId, cause, disposition: disp }); this.onDeliveryDisabled?.({ sensorId: this.sensorId, cause, disposition: disp }); this._cycle?.adspObserver?.clearMeters();
    if (disp === MEDIA_DISPOSITION.TERMINAL) { this.capRevoked = true; this.capGranted = false; this.pausedResumable = false;
      this.onCapRevoked?.({ sensorId: this.sensorId, cause }); } else this.pausedResumable = !this.quarantined && this.slotState !== SLOT_PERMANENTLY_HELD && this.capGranted && !this.capRevoked && (this.slotState === SLOT_PENDING ||
        this.slotState === SLOT_ACTIVE || this.slotState === SLOT_RETIRING || this.pausedResumable);
    return (this.slotState === SLOT_PENDING || this.slotState === SLOT_ACTIVE) ? this._beginRetire() : Promise.resolve({ ok: true, disposition: disp, slotState: this.slotState });
  }
  _beginRetire() { if (this.slotState === SLOT_PERMANENTLY_HELD) return Promise.resolve({ ok: false, slotState: SLOT_PERMANENTLY_HELD }); if (this.slotState === SLOT_RETIRING) return this._drainPromise;
    if (this.slotState === SLOT_IDLE) return Promise.resolve({ ok: true, slotState: SLOT_IDLE }); this._retiringEpoch = this.liveEpoch; this.slotState = SLOT_RETIRING; this.tRetireEntry = this.nowMs();
    if (this._cycle?.adspObserver) { this._cycle.adspObserver.disconnect(); this._cycle.adspObserver = null; } this._resampler.reset(); this._stopCycle(this._cycle); this._drainPromise = new Promise((r) => { this._drainResolve = r; });
    if (this.acqSettled === 1) this._kickDrain(); return this._drainPromise; }
  _kickDrain() { this.liveEpoch++; this.tDrainStart = Math.max(this.tRetireEntry, this.tAcqSettled); this.drainDeadlineMs = this.tDrainStart + SENSOR_OFF_ACK_MS; void this._executeDrain(); }
  async _executeDrain() {
    let settled = false, tid = null;
    const cy = this._cycle, done = (r) => { if (!settled) { settled = true; if (tid != null) this.clearTimer(tid); const fn = this._drainResolve; this._drainResolve = this._workletAckResolve = null;
      fn?.(r); } }, held = (reason) => { if (!settled && this.slotState === SLOT_RETIRING) { try { cy?.workletNode?.disconnect?.(); } catch (_) {} Object.assign(this, { retireFailed: 1, slotState: SLOT_PERMANENTLY_HELD, quarantined: true, indicatorHeld: true, pausedResumable: false });
      this.onQuarantine?.({ sensorId: this.sensorId, reason, nowMs: this.nowMs(), drainDeadlineMs: this.drainDeadlineMs }); done({ ok: false, slotState: SLOT_PERMANENTLY_HELD, offEmitted: false, reason }); } };
    const race = new Promise((_, rej) => { tid = this.scheduleTimer(() => rej(new Error('drain_deadline')), Math.max(0, this.drainDeadlineMs - this.nowMs()) + 1); });
    try {
      if (this.hasWorklet === 1) { const ackP = new Promise((r) => { this._workletAckResolve = r; });
        try { cy?.workletNode?.port?.postMessage({ type: 'retire', epoch: this._retiringEpoch }); } catch (_) {} await Promise.race([ackP, race]); if (settled || this.nowMs() > this.drainDeadlineMs) return held('worklet_retire_timeout');
        try { cy?.workletNode?.disconnect?.(); } catch (_) {} this.workletDrained = 1; } else this.workletDrained = 1;
      if (this.hasAudioCtx === 1) { await Promise.race([cy.audioCtx.close(), race]); if (settled || this.nowMs() > this.drainDeadlineMs) return held('audio_ctx_close_timeout'); this.ctxClosed = 1; } else this.ctxClosed = 1;
    } catch (e) { return held(e?.message || 'drain_error'); }
    if (settled) return;
    if (!osUiV2HwMediaRetireCompleteOk({ slotState: this.slotState, acqSettled: this.acqSettled, hasTracks: this.hasTracks, tracksEnded: this.tracksEnded, hasWorklet: this.hasWorklet, workletDrained: this.workletDrained,
      hasAudioCtx: this.hasAudioCtx, ctxClosed: this.ctxClosed, retireFailed: this.retireFailed, nowMs: this.nowMs(), drainDeadlineMs: this.drainDeadlineMs })) return held('retire_gate_failed');
    this._cycle = null; this.slotState = SLOT_IDLE; this.indicatorHeld = false; this.offAckCount++; this.onAuthOff?.({ sensorId: this.sensorId, nowMs: this.nowMs(), offAckCount: this.offAckCount });
    done({ ok: true, slotState: SLOT_IDLE, offEmitted: true });
  }
}
