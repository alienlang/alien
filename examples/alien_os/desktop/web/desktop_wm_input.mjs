// examples/alien_os/desktop/web/desktop_wm_input.mjs -- Thin WM/Input shim backed by Pure-Alien
// Wasm32 kernel ops (host_ui_validate_url, host_ui_wm_geom, host_ui_wm_set_geom, host_ui_hit_test).

export const MAX_EVENT_RING = 256, TCB_STRIP_H = 40, TITLE_BAR_H = 28, MIN_WIN_Y = 68, MIN_WIN_W = 320, MIN_WIN_H = 150, MAX_DESKTOP_W = 1280, MAX_DESKTOP_H = 800;
const MOUSE_BIT_TO_DOM_BUTTON = [0, 2, 1, 3, 4], SCHEME_RE = /^([a-zA-Z][a-zA-Z0-9+.-]*):/;
export const ALLOWED_BROWSER_PAGES = new Set(['alien://os/shell', 'alien://os/caps', 'alien://os/proofs', 'alien://os/bench']);

const numOr = (v, fb = 0) => (typeof v === 'number' && Number.isFinite(v) ? v : fb), posNum = (v, fb = 1) => (typeof v === 'number' && Number.isFinite(v) && v > 0 ? v : fb);
const writable = (s) => !s.halted && !s.framedRo && !s.locked, findWin = (s, sid) => s.getWindows()?.windows?.find((w) => w.sid === sid && w.kind === 0) || null;
const saveGeom = (s, sid, w) => { if (!s.savedWindowGeoms.has(sid)) s.savedWindowGeoms.set(sid, { x: w.x, y: w.y, w: w.w, h: w.h, mode: 'normal' }); };
const clampLim = (vw, vh) => [Math.max(MIN_WIN_W, Math.min(MAX_DESKTOP_W, Math.floor(vw || MAX_DESKTOP_W))), Math.max(MIN_WIN_Y + MIN_WIN_H, Math.min(MAX_DESKTOP_H, Math.floor(vh || MAX_DESKTOP_H)))];

export const isSafeInt = (v) => typeof v === 'number' && Number.isSafeInteger(v);
export function detectFramedRo(win) { if (!win) return false; try { return win.self !== win.top || (win.opener !== null && win.opener !== undefined); } catch (_) { return true; } }

export function validateBrowserUrl(rawUrl) {
  const s = String(rawUrl || '').trim(), m = SCHEME_RE.exec(s), norm = s.toLowerCase();
  if (!s || s.length > 64 || /[\x00-\x20\x7f]/.test(s)) return { ok: false, code: 'ERR_POLICY', reason: 'TabPolicy: malformed URL' };
  if (!m) return { ok: false, code: 'ERR_POLICY', reason: 'TabPolicy: missing scheme (alien:// required)' };
  if (m[1].toLowerCase() !== 'alien') return { ok: false, code: 'ERR_POLICY', reason: `TabPolicy blocked ${m[1].toLowerCase()}: scheme (offline only)` };
  return ALLOWED_BROWSER_PAGES.has(norm) ? { ok: true, url: norm } : { ok: false, code: 'ERR_POLICY', reason: `TabPolicy: unknown page ${norm.slice(0, 24)}` };
}

export function navigateBrowserForShim(shim, rawUrl) {
  if (!writable(shim)) return { ok: false, code: 'ERR_STATE' };
  shim.tickHost(); shim.browserUrlEditing = shim.browserUrlSelectAll = false;
  const r = shim.kernel.execHostCtrl({ op: 'host_ui_browser_nav', mode: 'nav', url: String(rawUrl || ''), history: shim.browserHistory, hist_idx: shim.browserHistIdx, nav_count: shim.browserNavCount });
  if (!r?.ok) { shim.browserError = r?.reason || 'ERR_POLICY'; shim._commitBrowserFrames(); shim._notifyStatus(shim.browserError);
    return { ok: false, code: r?.code || 'ERR_POLICY', error: shim.browserError, url: shim.browserUrl }; }
  Object.assign(shim, { browserUrl: r.url, browserUrlDraft: r.url, browserError: '', browserHistory: r.history, browserHistIdx: r.hist_idx, browserNavCount: r.nav_count });
  shim._commitBrowserFrames(); shim._notifyStatus(`Browser -> ${r.url}`); return { ok: true, url: r.url, navCount: r.nav_count };
}

export function stepBrowserHistoryForShim(shim, delta) {
  if (!writable(shim)) return { ok: false, code: 'ERR_STATE' };
  const r = shim.kernel.execHostCtrl({ op: 'host_ui_browser_nav', mode: 'step', delta, history: shim.browserHistory, hist_idx: shim.browserHistIdx, nav_count: shim.browserNavCount });
  if (!r?.ok) return { ok: false, code: 'ERR_STATE' };
  shim.tickHost(); Object.assign(shim, { browserHistIdx: r.hist_idx, browserUrl: r.url, browserUrlDraft: r.url, browserError: '', browserUrlEditing: false, browserNavCount: r.nav_count });
  shim._commitBrowserFrames(); return { ok: true, ...shim.getBrowserState() };
}

export function qualifyView(v) {
  if (!v || typeof v !== 'object') return false;
  const dpr = posNum(v.dpr, 1), bw = v.backingW ?? v.w, bh = v.backingH ?? v.h, cw = v.cssW ?? (bw / dpr), ch = v.cssH ?? (bh / dpr);
  return Boolean(v.visible && v.top && !v.opener && v.inViewport && v.inStage !== false && v.identityTransform && v.panelOccluded !== true && posNum(bw, 0) > 0 && posNum(bh, 0) > 0 && posNum(cw, 0) > 0 && posNum(ch, 0) > 0 &&
    Math.round(cw * dpr) === bw && Math.round(ch * dpr) === bh);
}

export function clampWindowBounds(x, y, w, h, vw = MAX_DESKTOP_W, vh = MAX_DESKTOP_H) {
  const [lw, lh] = clampLim(vw, vh), cw = Math.max(MIN_WIN_W, Math.min(lw, Math.round(w))), ch = Math.max(MIN_WIN_H, Math.min(lh - MIN_WIN_Y, Math.round(h))), cy = Math.max(MIN_WIN_Y, Math.min(Math.max(MIN_WIN_Y, lh - ch), Math.round(y)));
  return { x: Math.max(0, Math.min(Math.max(0, lw - cw), Math.round(x))), y: cy, w: cw, h: ch, title_y: cy - TITLE_BAR_H };
}
export function computeMaximizeGeom(vw, vh) { const [lw, lh] = clampLim(vw, vh); return clampWindowBounds(0, MIN_WIN_Y, lw, lh - MIN_WIN_Y, lw, lh); }
export function defaultWinGeom(ep, curW, curH, kernel) { return kernel.execHostCtrl({ op: 'host_ui_wm_geom', kind: 'default', ep, w: Math.round(curW), h: Math.round(curH) }); }

export function applyWindowGeometryForShim(shim, sid, tx, ty, tw, th, maximize = false) {
  if (!writable(shim)) return { ok: false, code: 'ERR_STATE' };
  return shim._guardKernel(() => { const rm = shim.kernel.execHostCtrl({ op: 'host_ui_wm_set_geom', sid, x: Math.round(tx), y: Math.round(ty), w: Math.round(tw), h: Math.round(th), vw: Math.round(shim.curW), vh: Math.round(shim.curH),
    maximize });
    if (!rm?.ok) return rm; const rr = shim.resizeWindow(sid, rm.target_w, rm.target_h);
    return !rr?.ok ? rr : { ok: true, sid, x: rm.x, y: rm.y, title_y: rm.title_y, w: rr.w, h: rr.h, sub_sid: rr.sub_sid || 0, sub_w: rr.sub_w || 0, sub_h: rr.sub_h || 0 }; });
}
export function maximizeWindowForShim(shim, sid) { const w = findWin(shim, sid); if (!w) return { ok: false, code: 'ERR_ARG' }; saveGeom(shim, sid, w);
  const r = applyWindowGeometryForShim(shim, sid, 0, MIN_WIN_Y, shim.curW, shim.curH, true); if (r?.ok) { shim.savedWindowGeoms.get(sid).mode = 'maximized'; shim._notifyStatus(`Maximized #${sid}`); } return r; }
export function restoreWindowForShim(shim, sid) { const s = shim.savedWindowGeoms.get(sid); if (!s) return { ok: false, code: 'ERR_STATE', detail: 'no saved geometry' }; const r = applyWindowGeometryForShim(shim, sid, s.x, s.y, s.w, s.h);
  if (r?.ok) { shim.savedWindowGeoms.delete(sid); shim._notifyStatus(`Restored #${sid}`); return { ...r, restored: true }; } return r; }
export function snapWindowForShim(shim, sid, side = 'left', ev = null) {
  shim.tickHost(); const w = findWin(shim, sid); if (!w) return { ok: false, code: 'ERR_ARG' };
  const r = shim.v2Shell?.snapWindow(sid, side, ev); if (!r?.ok) return r || { ok: false, code: 'ERR_STATE' };
  saveGeom(shim, sid, w); const rr = (w.dom === 5 && !r.sub_sid) ? shim.resizeWindow(sid, r.w, r.h) : null; if (w.dom === 5 && r.sub_sid) shim._commitBrowserFrames?.();
  shim.savedWindowGeoms.get(sid).mode = side === 'right' ? 'snap-right' : 'snap-left'; shim._notifyStatus(`Snapped #${sid} ${side}`);
  return { ok: true, sid, x: r.x, y: r.y, title_y: r.y - TITLE_BAR_H, w: r.w, h: r.h, sub_sid: r.sub_sid || rr?.sub_sid || 0, sub_w: r.sub_w || rr?.sub_w || 0, sub_h: r.sub_h || rr?.sub_h || 0 };
}

export class InputNormalizer {
  constructor() { Object.assign(this, { viewEpoch: 1, lastViewSig: '', lastButtons: 0, heldKeys: new Set(), activeContacts: new Set(), composing: false, droppedUntrusted: 0, events: [] }); }
  _push(rec) { this.events.push(rec); if (this.events.length > MAX_EVENT_RING) this.events.splice(0, this.events.length - MAX_EVENT_RING); return rec; }
  measureView(v) { const bw = v.backingW ?? v.w, bh = v.backingH ?? v.h,
    sig = `${+Boolean(v.visible)}|${v.w}x${v.h}|${bw}x${bh}|${v.cssW ?? bw}x${v.cssH ?? bh}|${v.dpr}|${v.ox},${v.oy}|` +
      `${+Boolean(v.top)}|${+Boolean(v.opener)}|${+Boolean(v.inViewport)}|${+(v.inStage !== false)}|${+Boolean(v.identityTransform)}|${+Boolean(v.panelOccluded)}`;
    if (this.lastViewSig && sig !== this.lastViewSig) this.viewEpoch++; this.lastViewSig = sig; return { viewEpoch: this.viewEpoch, sig, qualified: qualifyView(v) }; }
  onPointerEvent(ev, view, allow = false) {
    if (!allow && ev.isTrusted !== true) { this.droppedUntrusted++; return []; }
    const vm = this.measureView(view), out = [], t = numOr(ev.timeStamp), pt = ev.pointerType || 'mouse', pid = isSafeInt(ev.pointerId) ? ev.pointerId : 1, dpr = posNum(view.dpr, 1),
      x = Math.floor((numOr(ev.clientX) - numOr(view.ox)) * dpr), y = Math.floor((numOr(ev.clientY) - numOr(view.oy)) * dpr);
    if (ev.type === 'pointercancel' || ev.type === 'lostpointercapture') { this.activeContacts.delete(pid); if (pt === 'mouse') this.lastButtons = 0;
      return [this._push({ kind: 'PTR-RETIRE', pointerType: pt, pointerId: pid, viewEpoch: vm.viewEpoch, t })]; }
    if (pt === 'mouse' && typeof ev.buttons === 'number') {
      const cur = ev.buttons & 0x1f, diff = this.lastButtons ^ cur;
      for (let b = 0; b < 5; b++) if (diff & (1 << b)) out.push({ kind: (cur & (1 << b)) ? 'PTR-DOWN' : 'PTR-UP', pointerType: pt, pointerId: pid, button: MOUSE_BIT_TO_DOM_BUTTON[b], x, y, viewEpoch: vm.viewEpoch, t });
      this.lastButtons = cur; if (diff === 0 && ev.type === 'pointermove') out.push({ kind: 'PTR-MOVE', pointerType: pt, pointerId: pid, x, y, viewEpoch: vm.viewEpoch, t });
    } else { const kind = ev.type === 'pointerdown' ? 'PTR-DOWN' : ev.type === 'pointerup' ? 'PTR-UP' : 'PTR-MOVE'; if (kind === 'PTR-DOWN') this.activeContacts.add(pid); else if (kind === 'PTR-UP') this.activeContacts.delete(pid);
    out.push({ kind, pointerType: pt, pointerId: pid, button: typeof ev.button === 'number' ? ev.button : (kind === 'PTR-MOVE' ? -1 : 0), x, y, viewEpoch: vm.viewEpoch, t }); }
    out.forEach((r) => this._push(r)); return out;
  }
  onKeyEvent(ev, view, allow = false) {
    if (!allow && ev.isTrusted !== true) { this.droppedUntrusted++; return null; }
    const vm = this.measureView(view), ime = ev.isComposing || this.composing || ev.keyCode === 229 ? 'ime_owned' : 'ordinary', fresh = ev.type === 'keydown' && !ev.repeat, k = ev.key || '', c = ev.code || '';
    const isSak = fresh && Boolean(ev.ctrlKey && ev.altKey && (c === 'KeyL' || k === 'l' || k === 'L' || c === 'Delete' || k === 'Delete' || (ev.shiftKey && (c === 'Escape' || k === 'Escape')))), isSakMenu = fresh &&
      Boolean(ev.ctrlKey && ev.altKey && !ev.shiftKey && (c === 'KeyS' || k === 's' || k === 'S'));
    if (isSak || isSakMenu) ev.preventDefault?.(); if (ev.type === 'keydown') this.heldKeys.add(c || k); else if (ev.type === 'keyup') this.heldKeys.delete(c || k);
    return this._push({ kind: isSak ? 'SAK' : (ev.type === 'keydown' ? 'KEY-DOWN' : 'KEY-UP'), sakMenu: isSakMenu, code: c, key: k, altKey: Boolean(ev.altKey), ctrlKey: Boolean(ev.ctrlKey), shiftKey: Boolean(ev.shiftKey),
      repeat: Boolean(ev.repeat), ime, viewEpoch: vm.viewEpoch, t: numOr(ev.timeStamp) });
  }
  onBlur(v) { const vm = this.measureView(v); this.heldKeys.clear(); this.activeContacts.clear(); this.lastButtons = 0; this.composing = false; return this._push({ kind: 'PTR-RETIRE', reason: 'blur', viewEpoch: vm.viewEpoch }); }
  onFocusRegain(v, buttons = 0) { const vm = this.measureView(v); this.lastButtons = buttons & 0x1f; return this._push({ kind: 'REGAIN', heldButtons: this.lastButtons, viewEpoch: vm.viewEpoch }); }
}

export function handleCanvasPointerForShim(shim, rec) {
  if (!rec || !writable(shim)) return;
  shim.v2Shell?.routePointer?.(rec, 0, 1); const x = Math.round(rec.x ?? 0), y = Math.round(rec.y ?? 0);
  if (rec.kind === 'PTR-RETIRE') return void (shim.dragState = shim.resizeState = shim.overlayPress = null);
  if (rec.kind === 'PTR-UP') {
    const btn = rec.pointerType === 'mouse' ? (rec.button ?? 0) : 0, p = shim.overlayPress; shim.overlayPress = null;
    if (shim.dragState?.pointerId === rec.pointerId && (shim.dragState.button ?? 0) === btn) shim.dragState = null;
    if (shim.resizeState?.pointerId === rec.pointerId && (shim.resizeState.button ?? 0) === btn) shim.resizeState = null;
    if (p && p.pointerId === rec.pointerId && (rec.button ?? 0) === 0 && (rec.viewEpoch ||
      shim.input.viewEpoch) === p.viewEpoch) { const h = shim.kernel.execHostCtrl({ op: 'host_ui_hit_test', mode: 'overlay_up', x, y, press_mode: p.mode })?.hit;
      if (h && h.kind === p.kind && h.id === p.id) shim.actOnOverlay(h.kind === 'launcher_tile' ? 'launch' : 'allow', h.kind === 'launcher_tile' ? h.id : ''); }
    return;
  }
  if (rec.kind === 'PTR-MOVE') {
    const s = shim.resizeState?.pointerId === rec.pointerId ? shim.resizeState : null, d = !s && shim.dragState?.pointerId === rec.pointerId ? shim.dragState : null;
    if (s) { const nw = Math.max(MIN_WIN_W, s.origW + x - s.startX), nh = Math.max(MIN_WIN_H, s.origH + y - s.startY);
      if (Math.abs(nw - s.lastW) >= 4 || Math.abs(nh - s.lastH) >= 4) { s.lastW = nw; s.lastH = nh; shim.resizeWindow(s.sid, nw, nh); } }
    else if (d) { const nx = d.origX + x - d.startX, ny = d.origY + y - d.startY; if (Math.abs(nx - d.lastX) >= 4 || Math.abs(ny - d.lastY) >= 4) { d.lastX = nx; d.lastY = ny; shim.moveWindow(d.sid, nx, ny); } }
    return;
  }
  if (rec.kind !== 'PTR-DOWN') return;
  const h = shim.kernel.execHostCtrl({ op: 'host_ui_hit_test', mode: 'down', x, y, cam_live: shim.camLive, gallery_len: shim.getPicGallery().length, files_len: shim.opfs.list().length });
  if (!h?.ok || h.act === 'none') return;
  if (h.act === 'toggle_launcher') return void shim.toggleLauncher(); if (h.act === 'open_sak_menu') return void shim.openOverlay('sak_menu', 0);
  if (h.act === 'overlay') { const oh = h.hit; if (!oh) return void (shim.overlayPress = null);
    if (!oh.positive) { shim.overlayPress = null;
      return void shim.actOnOverlay('cancel', ''); } if ((rec.button ?? 0) === 0) shim.overlayPress = { pointerId: rec.pointerId, mode: h.overlay_mode, kind: oh.kind, id: oh.id, viewEpoch: rec.viewEpoch || shim.input.viewEpoch };
    return; }
  if (h.act === 'close') return void shim.closeWindow(h.sid); if (h.act === 'toggle_max') return void shim.toggleMaximizeWindow(h.sid);
  shim.focusWindow(h.sid);
  if (h.act === 'drag') return void (shim.dragState = { sid: h.sid, pointerId: rec.pointerId, button: rec.pointerType === 'mouse' ? (rec.button ?? 0) : 0, startX: x, startY: y, origX: h.wx, origY: h.wy, lastX: h.wx, lastY: h.wy });
  if (h.act === 'resize') return void (shim.resizeState = { sid: h.sid, pointerId: rec.pointerId, startX: x, startY: y, origW: h.ww, origH: h.wh, lastW: h.ww, lastH: h.wh });
  const item = shim.opfs.list()[shim.selectedFileIdx];
  ({
    pic_btn: () => (shim.camLive ? [() => shim.openOverlay('consent_photo', 0), () => shim.captureCameraSnapshot().catch(() => {}), () => shim.exportCurrentPng(), () => shim.stopCamera()] : [() => shim.openOverlay('consent_photo', 0),
      () => shim.openOverlay('consent_cam', 0), () => shim.exportCurrentPng()])[h.idx]?.(),
    pic_gal: () => shim.selectPicGallery(h.idx), insp_revoke: () => shim.openOverlay('consent_revoke', h.ref_id),
    files_new: () => (shim.filesInputActive && shim.filesNewName.trim() ? shim.createFilesEntry(shim.filesNewName).catch(() => {}) : (shim.filesEditActive = false, shim.filesInputActive = !shim.filesInputActive,
      shim._refreshAppFrame('alien-files'))),
    files_bar: () => (h.idx === 0 ? (shim.filesEditActive ? shim.saveSelectedFileEdit(shim.filesEditDraft).catch(() => {}) : shim.startEditSelectedFile()) : h.idx === 1 ? (item &&
      shim.deleteFilesEntryById(item.id).catch(() => {})) : (item && shim.openFileInPicById(item.id))),
    files_sel: () => { shim.selectedFileIdx = h.idx; shim._refreshAppFrame('alien-files'); },
    browser_back: () => shim.browserBack(), browser_fwd: () => shim.browserForward(), browser_go: () => shim.navigateBrowser(shim.browserUrlDraft),
    browser_edit: () => { shim.browserUrlEditing = shim.browserUrlSelectAll = true; shim._refreshAppFrame('alien-browser'); }, browser_quick: () => shim.navigateBrowser(h.url),
  })[h.act]?.();
}

export function handleRoutedKeyForShim(shim, rec, fwdRes) {
  if (!rec || rec.kind !== 'KEY-DOWN' || rec.ime === 'ime_owned' || shim.destroyed || !writable(shim)) return false;
  const res = fwdRes?.status === 'OK' ? fwdRes.result : null;
  const r = shim.kernel.execHostCtrl({ op: 'host_ui_route_key', key: String(rec.key || ''), code: String(rec.code || ''), alt: Boolean(rec.altKey), ctrl: Boolean(rec.ctrlKey), repeat: Boolean(rec.repeat),
    routed: Boolean(res?.routed), focused_dom: Number(res?.focused_dom || 0), browser_draft: shim.browserUrlDraft, browser_sel: shim.browserUrlSelectAll, files_in_act: shim.filesInputActive,
    files_new: shim.filesNewName, files_ed_act: shim.filesEditActive, files_ed_draft: shim.filesEditDraft });
  if (!r?.handled) return false;
  ({
    wm_max: () => shim.toggleMaximizeWindow(r.sid), wm_snap_left: () => shim.snapWindow(r.sid, 'left'), wm_snap_right: () => shim.snapWindow(r.sid, 'right'),
    nav: () => shim.navigateBrowser(r.val), cancel_browser: () => { shim.browserUrlEditing = shim.browserUrlSelectAll = false; shim.browserUrlDraft = shim.browserUrl; shim._refreshAppFrame('alien-browser'); },
    edit_browser: () => { shim.browserUrlEditing = true; shim.browserUrlSelectAll = false; shim.browserUrlDraft = r.val; shim._refreshAppFrame('alien-browser'); },
    create_file: () => shim.createFilesEntry(r.val), cancel_files_in: () => { shim.filesInputActive = false; shim.filesNewName = ''; shim._refreshAppFrame('alien-files'); },
    edit_files_in: () => { shim.filesNewName = r.val; shim._refreshAppFrame('alien-files'); }, save_edit: () => shim.saveSelectedFileEdit(r.val),
    cancel_files_ed: () => { shim.filesEditActive = false; shim.filesEditDraft = ''; shim._refreshAppFrame('alien-files'); },
    edit_files_ed: () => { shim.filesEditDraft = r.val; shim._refreshAppFrame('alien-files'); },
  })[r.act]?.();
  return true;
}
