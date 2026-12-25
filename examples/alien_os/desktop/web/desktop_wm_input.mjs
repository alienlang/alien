// examples/alien_os/desktop/web/desktop_wm_input.mjs -- WM/input shim: DOM event normalization, view signatures and the effect
// interpreter. Hit tests and geometry are kernel ops (host_ui_*); decisions are Pure Alien reducers (desktop_ui_host.aln).
import { boundedUrl, isSafeInt, numOr, posNum, qualifyView, ui } from './desktop_core.mjs';

const MAX_EVENT_RING = 256, TITLE_BAR_H = 28, MIN_WIN_Y = 68, STATE = { ok: false, code: 'ERR_STATE' }, NO_WIN = { ok: false, code: 'ERR_ARG' };
const writable = (s) => !s.halted && !s.framedRo && !s.locked, findWin = (s, sid) => s.getWindows()?.windows?.find((w) => w.sid === sid && w.kind === 0) || null;
const saveGeom = (s, sid, w) => { if (!s.savedWindowGeoms.has(sid)) s.savedWindowGeoms.set(sid, { x: w.x, y: w.y, w: w.w, h: w.h, mode: 'normal' }); return s.savedWindowGeoms.get(sid); };

export const validateBrowserUrl = (raw) => ui('url', boundedUrl(raw, 64));

// Host methods an effect list may invoke; anything else is a programming error, never a dispatch.
const FX = new Set(('_overlayUp,_hitDown,resizeWindow,moveWindow,focusWindow,closeWindow,toggleMaximizeWindow,snapWindow,toggleLauncher,openOverlay,actOnOverlay,captureCameraSnapshot,exportCurrentPng,stopCamera,selectPicGallery,' +
  'createFilesEntry,saveSelectedFileEdit,startEditSelectedFile,deleteFilesEntryById,openFileInPicById,browserBack,browserForward,navigateBrowser,launchApp,_refreshAppFrame,_refreshPicAndInspector,_notifyStatus,_bump,_startSensor,' +
  '_stopSensor,_grantPhoto').split(','));
export function runEffects(shim, fx) {
  for (const [m, ...a] of fx || []) { if (m === 'set') { Object.assign(shim, a[0]); continue; } if (!FX.has(m)) throw new Error(`ERR_POLICY: unknown host effect ${m}`); shim[m](...a)?.catch?.(() => {}); }
}

export function navigateBrowserForShim(shim, rawUrl) {
  if (!writable(shim)) return { ...STATE }; shim.tickHost(); shim.browserUrlEditing = shim.browserUrlSelectAll = false; const r = browserNav(shim, { mode: 'nav', url: String(rawUrl || '') });
  if (!r?.ok) { shim.browserError = r?.reason || 'ERR_POLICY'; shim._commitBrowserFrames(); shim._notifyStatus(shim.browserError); return { ok: false, code: r?.code || 'ERR_POLICY', error: shim.browserError, url: shim.browserUrl }; }
  shim._commitBrowserFrames(); shim._notifyStatus(`Browser -> ${r.url}`); return { ok: true, url: r.url, navCount: r.nav_count };
}
export function stepBrowserHistoryForShim(shim, delta) {
  if (!writable(shim) || !browserNav(shim, { mode: 'step', delta })?.ok) return { ...STATE }; shim.tickHost(); shim.browserUrlEditing = false; shim._commitBrowserFrames(); return { ok: true, ...shim.getBrowserState() };
}
function browserNav(shim, req) {
  const r = shim.kernel.execHostCtrl({ op: 'host_ui_browser_nav', ...req, history: shim.browserHistory, hist_idx: shim.browserHistIdx, nav_count: shim.browserNavCount });
  if (r?.ok) Object.assign(shim, { browserUrl: r.url, browserUrlDraft: r.url, browserError: '', browserHistory: r.history, browserHistIdx: r.hist_idx, browserNavCount: r.nav_count }); return r;
}


function setGeom(shim, sid, g, maximize = false) {
  if (!writable(shim)) return { ...STATE }; const R = Math.round;
  return shim._guardKernel(() => { const rm = shim.kernel.execHostCtrl({ op: 'host_ui_wm_set_geom', sid, x: R(g.x), y: R(g.y), w: R(g.w), h: R(g.h), vw: R(shim.curW), vh: R(shim.curH), maximize }); if (!rm?.ok) return rm;
    const rr = shim.resizeWindow(sid, rm.target_w, rm.target_h); return !rr?.ok ? rr : { ok: true, sid, x: rm.x, y: rm.y, title_y: rm.title_y, w: rr.w, h: rr.h, sub_sid: rr.sub_sid || 0, sub_w: rr.sub_w || 0, sub_h: rr.sub_h || 0 }; });
}
export function maximizeWindowForShim(shim, sid) { const w = findWin(shim, sid); if (!w) return { ...NO_WIN }; const saved = saveGeom(shim, sid, w), r = setGeom(shim, sid, { x: 0, y: MIN_WIN_Y, w: shim.curW, h: shim.curH }, true);
  if (r?.ok) { saved.mode = 'maximized'; shim._notifyStatus(`Maximized #${sid}`); } return r; }
export function restoreWindowForShim(shim, sid) { const s = shim.savedWindowGeoms.get(sid); if (!s) return { ...STATE, detail: 'no saved geometry' }; const r = setGeom(shim, sid, s); if (!r?.ok) return r;
  shim.savedWindowGeoms.delete(sid); shim._notifyStatus(`Restored #${sid}`); return { ...r, restored: true }; }
export function snapWindowForShim(shim, sid, side = 'left', ev = null) {
  shim.tickHost(); const w = findWin(shim, sid); if (!w) return { ...NO_WIN }; const r = shim.v2Shell?.snapWindow(sid, side, ev); if (!r?.ok) return r || { ...STATE }; const saved = saveGeom(shim, sid, w), br = w.dom === 5;
  const rr = br && !r.sub_sid ? shim.resizeWindow(sid, r.w, r.h) : null; if (br && r.sub_sid) shim._commitBrowserFrames?.(); saved.mode = side === 'right' ? 'snap-right' : 'snap-left'; shim._notifyStatus(`Snapped #${sid} ${side}`);
  return { ok: true, sid, x: r.x, y: r.y, title_y: r.y - TITLE_BAR_H, w: r.w, h: r.h, sub_sid: r.sub_sid || rr?.sub_sid || 0, sub_w: r.sub_w || rr?.sub_w || 0, sub_h: r.sub_h || rr?.sub_h || 0 };
}

export class InputNormalizer {
  constructor() { Object.assign(this, { viewEpoch: 1, lastViewSig: '', lastButtons: 0, heldKeys: new Set(), activeContacts: new Set(), composing: false, droppedUntrusted: 0, events: [] }); }
  _push(rec) { this.events.push(rec); if (this.events.length > MAX_EVENT_RING) this.events.splice(0, this.events.length - MAX_EVENT_RING); return rec; }
  measureView(v) { const b = (x) => +Boolean(x), bw = v.backingW ?? v.w, bh = v.backingH ?? v.h,
    sig = [b(v.visible), v.w, v.h, bw, bh, v.cssW ?? bw, v.cssH ?? bh, v.dpr, v.ox, v.oy, b(v.top), b(v.opener), b(v.inViewport), b(v.inStage !== false), b(v.identityTransform), b(v.panelOccluded)].join('|');
    if (this.lastViewSig && sig !== this.lastViewSig) this.viewEpoch++; this.lastViewSig = sig; return { viewEpoch: this.viewEpoch, sig, qualified: qualifyView(v) }; }
  onPointerEvent(ev, view, allow = false) {
    if (!allow && ev.isTrusted !== true) { this.droppedUntrusted++; return []; }
    const { viewEpoch } = this.measureView(view), pointerType = ev.pointerType || 'mouse', pointerId = isSafeInt(ev.pointerId) ? ev.pointerId : 1, t = numOr(ev.timeStamp), dpr = posNum(view.dpr, 1), px = (c,
      o) => Math.floor((numOr(c) - numOr(o)) * dpr);
    const x = px(ev.clientX, view.ox), y = px(ev.clientY, view.oy), r = ui('ptr_recs', { type: ev.type, pointerType, button: ev.button, buttons: ev.buttons, last: this.lastButtons }); this.lastButtons = r.last;
    if (r.contact === 'add') this.activeContacts.add(pointerId); else if (r.contact === 'drop') this.activeContacts.delete(pointerId);
    return r.recs.map((q) => this._push({ ...q, pointerType, pointerId, ...(q.kind === 'PTR-RETIRE' ? {} : { x, y }), viewEpoch, t }));
  }
  onKeyEvent(ev, view, allow = false) {
    if (!allow && ev.isTrusted !== true) { this.droppedUntrusted++; return null; } const { viewEpoch } = this.measureView(view), code = ev.code || '', key = ev.key || '', b = (k) => Boolean(ev[k]);
    const mods = { altKey: b('altKey'), ctrlKey: b('ctrlKey'), shiftKey: b('shiftKey'), repeat: b('repeat') }, cls = ui('key_class', { type: ev.type, code, key, ...mods }), down = ev.type === 'keydown';
    if (cls) ev.preventDefault?.(); if (down) this.heldKeys.add(code || key); else if (ev.type === 'keyup') this.heldKeys.delete(code || key);
    return this._push({ kind: cls === 'sak' ? 'SAK' : (down ? 'KEY-DOWN' : 'KEY-UP'), sakMenu: cls === 'sak_menu', code, key, ...mods, ime: ev.isComposing || this.composing || ev.keyCode === 229 ? 'ime_owned' : 'ordinary', viewEpoch,
      t: numOr(ev.timeStamp) });
  }
  onBlur(v) { const { viewEpoch } = this.measureView(v); this.heldKeys.clear(); this.activeContacts.clear(); this.lastButtons = 0; this.composing = false; return this._push({ kind: 'PTR-RETIRE', reason: 'blur', viewEpoch }); }
  onFocusRegain(v, buttons = 0) { const { viewEpoch } = this.measureView(v); this.lastButtons = buttons & 0x1f; return this._push({ kind: 'REGAIN', heldButtons: this.lastButtons, viewEpoch }); }
}

const ptrState = (s) => ({ drag: s.dragState, resize: s.resizeState, press: s.overlayPress, camLive: s.camLive, selId: s.opfs.list()[s.selectedFileIdx]?.id, filesInput: s.filesInputActive, newName: s.filesNewName.trim(),
  filesEdit: s.filesEditActive,
  editDraft: s.filesEditDraft, urlDraft: s.browserUrlDraft });
export function handleCanvasPointerForShim(shim, rec) {
  if (!rec || !writable(shim)) return; shim.v2Shell?.routePointer?.(rec, 0, 1);
  runEffects(shim, ui('ptr', { s: ptrState(shim), rec: { ...rec, t: undefined, x: Math.round(rec.x ?? 0), y: Math.round(rec.y ?? 0), viewEpoch: rec.viewEpoch || shim.input.viewEpoch } }));
}
export const hitDownForShim = (shim, rec) => runEffects(shim, ui('hit', { s: ptrState(shim), rec,
  h: shim.kernel.execHostCtrl({ op: 'host_ui_hit_test', mode: 'down', x: rec.x, y: rec.y, cam_live: shim.camLive, gallery_len: shim.getPicGallery().length, files_len: shim.opfs.list().length }) }));
export const overlayUpForShim = (shim, x, y, p) => runEffects(shim, ui('overlay_up', { p, h: shim.kernel.execHostCtrl({ op: 'host_ui_hit_test', mode: 'overlay_up', x, y, press_mode: p.mode })?.hit }));

export function handleRoutedKeyForShim(shim, rec, fwdRes) {
  if (!rec || rec.kind !== 'KEY-DOWN' || rec.ime === 'ime_owned' || shim.destroyed || !writable(shim)) return false; const res = fwdRes?.status === 'OK' ? fwdRes.result : null;
  const r = shim.kernel.execHostCtrl({ op: 'host_ui_route_key', key: String(rec.key || ''), code: String(rec.code || ''), alt: Boolean(rec.altKey), ctrl: Boolean(rec.ctrlKey), repeat: Boolean(rec.repeat), routed: Boolean(res?.routed),
    focused_dom: Number(res?.focused_dom || 0), browser_draft: shim.browserUrlDraft, browser_sel: shim.browserUrlSelectAll, files_in_act: shim.filesInputActive, files_new: shim.filesNewName, files_ed_act: shim.filesEditActive,
      files_ed_draft: shim.filesEditDraft });
  if (!r?.handled) return false; runEffects(shim, ui('key', { r, url: shim.browserUrl })); return true;
}
