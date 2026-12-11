// examples/alien_os/desktop/web/desktop_wm_input.mjs -- Window Manager geometry (focus/drag/resize/
// maximize/restore/snap), hit-testing, input normalization, and keyboard/pointer routing.
// Zero DOM HTML sinks (no innerHTML/outerHTML/insertAdjacentHTML); <= 500 LOC.

export const MAX_EVENT_RING = 256;
export const TCB_STRIP_H = 40;
export const TITLE_BAR_H = 28;
export const MIN_WIN_Y = TCB_STRIP_H + TITLE_BAR_H; // 68 px -> title_y >= 40 px
export const MIN_WIN_W = 320;
export const MIN_WIN_H = 150;
export const MAX_DESKTOP_W = 1280;
export const MAX_DESKTOP_H = 800;

const MOUSE_BIT_TO_DOM_BUTTON = [0, 2, 1, 3, 4];
const SCHEME_RE = /^([a-zA-Z][a-zA-Z0-9+.-]*):/;
const BROWSER_QUICK_PAGES = ['alien://os/shell', 'alien://os/caps', 'alien://os/proofs', 'alien://os/bench'];
export const ALLOWED_BROWSER_PAGES = new Set(BROWSER_QUICK_PAGES);

// Fail-closed TabPolicy URL validator mirroring lib/browser/net_tab.aln offline policy.
export function validateBrowserUrl(rawUrl) {
  const s = String(rawUrl || '').trim();
  if (!s || s.length > 64 || /[\x00-\x20\x7f]/.test(s)) return { ok: false, code: 'ERR_POLICY', reason: 'TabPolicy: malformed URL' };
  const m = SCHEME_RE.exec(s);
  if (!m) return { ok: false, code: 'ERR_POLICY', reason: 'TabPolicy: missing scheme (alien:// required)' };
  const scheme = m[1].toLowerCase();
  if (scheme !== 'alien') return { ok: false, code: 'ERR_POLICY', reason: `TabPolicy blocked ${scheme}: scheme (offline only)` };
  const norm = s.toLowerCase();
  if (!ALLOWED_BROWSER_PAGES.has(norm)) return { ok: false, code: 'ERR_POLICY', reason: `TabPolicy: unknown page ${norm.slice(0, 24)}` };
  return { ok: true, url: norm };
}

export function navigateBrowserForShim(shim, rawUrl) {
  if (shim.halted || shim.framedRo || shim.locked) return { ok: false, code: 'ERR_STATE' };
  shim.tickHost();
  const check = validateBrowserUrl(rawUrl);
  if (!check.ok) {
    shim.browserError = check.reason; shim.browserUrlEditing = false; shim.browserUrlSelectAll = false;
    shim._commitBrowserFrames(); shim._notifyStatus(check.reason);
    return { ok: false, code: check.code, error: check.reason, url: shim.browserUrl };
  }
  shim.browserUrl = check.url; shim.browserUrlDraft = check.url; shim.browserError = '';
  shim.browserUrlEditing = false; shim.browserUrlSelectAll = false; shim.browserNavCount++;
  if (shim.browserHistory[shim.browserHistIdx] !== check.url) {
    shim.browserHistory = shim.browserHistory.slice(0, shim.browserHistIdx + 1);
    shim.browserHistory.push(check.url);
    if (shim.browserHistory.length > 64) shim.browserHistory.shift();
    shim.browserHistIdx = shim.browserHistory.length - 1;
  }
  shim._commitBrowserFrames(); shim._notifyStatus(`Browser -> ${check.url}`);
  return { ok: true, url: check.url, navCount: shim.browserNavCount };
}

export function stepBrowserHistoryForShim(shim, delta) {
  const next = shim.browserHistIdx + delta;
  if (shim.halted || shim.framedRo || shim.locked || next < 0 || next >= shim.browserHistory.length) return { ok: false, code: 'ERR_STATE' };
  shim.tickHost(); shim.browserHistIdx = next; shim.browserUrl = shim.browserHistory[next];
  shim.browserUrlDraft = shim.browserUrl; shim.browserError = ''; shim.browserUrlEditing = false; shim.browserNavCount++;
  shim._commitBrowserFrames(); return { ok: true, ...shim.getBrowserState() };
}

export function isSafeInt(v) { return typeof v === 'number' && Number.isSafeInteger(v); }

// Compute sticky framed_ro check per Section 10.1 item 4 (fails closed if any check throws).
export function detectFramedRo(win) {
  if (!win) return false;
  try { return win.self !== win.top || (win.opener !== null && win.opener !== undefined); } catch (_) { return true; }
}

// Strict 1:1 device-pixel view qualification (Sol M2/M10): exact 0-px DPR match and stage/viewport containment.
export function qualifyView(view) {
  if (!view || typeof view !== 'object') return false;
  const dpr = typeof view.dpr === 'number' && Number.isFinite(view.dpr) && view.dpr > 0 ? view.dpr : 1;
  const backingW = view.backingW !== undefined ? view.backingW : view.w;
  const backingH = view.backingH !== undefined ? view.backingH : view.h;
  const cssW = view.cssW !== undefined ? view.cssW : (backingW / dpr);
  const cssH = view.cssH !== undefined ? view.cssH : (backingH / dpr);
  const dprExact = Number.isFinite(backingW) && Number.isFinite(backingH) && backingW > 0 && backingH > 0 &&
    Number.isFinite(cssW) && Number.isFinite(cssH) && cssW > 0 && cssH > 0 &&
    Math.round(cssW * dpr) === backingW && Math.round(cssH * dpr) === backingH;
  return Boolean(view.visible && view.top && !view.opener && view.inViewport && view.inStage !== false && view.identityTransform && dprExact);
}

// Clamp window content geometry strictly into [0, min(viewW, 1280)) x [68, min(viewH, 800)) so title_y >= 40.
export function clampWindowBounds(x, y, w, h, viewW = MAX_DESKTOP_W, viewH = MAX_DESKTOP_H) {
  const limW = Math.max(MIN_WIN_W, Math.min(MAX_DESKTOP_W, Math.floor(viewW || MAX_DESKTOP_W)));
  const limH = Math.max(MIN_WIN_Y + MIN_WIN_H, Math.min(MAX_DESKTOP_H, Math.floor(viewH || MAX_DESKTOP_H)));
  const cw = Math.max(MIN_WIN_W, Math.min(limW, Math.round(w)));
  const ch = Math.max(MIN_WIN_H, Math.min(limH - MIN_WIN_Y, Math.round(h)));
  const cx = Math.max(0, Math.min(Math.max(0, limW - cw), Math.round(x)));
  const cy = Math.max(MIN_WIN_Y, Math.min(Math.max(MIN_WIN_Y, limH - ch), Math.round(y)));
  return { x: cx, y: cy, w: cw, h: ch, title_y: cy - TITLE_BAR_H };
}

// Compute maximized window geometry occupying [0, limW) x [40, limH) (content y=68, title_y=40).
export function computeMaximizeGeom(viewW, viewH) {
  const limW = Math.max(MIN_WIN_W, Math.min(MAX_DESKTOP_W, Math.floor(viewW || MAX_DESKTOP_W)));
  const limH = Math.max(MIN_WIN_Y + MIN_WIN_H, Math.min(MAX_DESKTOP_H, Math.floor(viewH || MAX_DESKTOP_H)));
  return clampWindowBounds(0, MIN_WIN_Y, limW, limH - MIN_WIN_Y, limW, limH);
}

// Authoritative V2 TCB snap-tiling geometry (matching lib/os_wm.aln os-wm-snap-rect).
export function computeSnapGeom(side, viewW, viewH) {
  const limW = Math.max(MIN_WIN_W, Math.min(MAX_DESKTOP_W, Math.floor(viewW || MAX_DESKTOP_W)));
  const limH = Math.max(MIN_WIN_Y + MIN_WIN_H, Math.min(MAX_DESKTOP_H, Math.floor(viewH || MAX_DESKTOP_H)));
  const workH = limH - MIN_WIN_Y;
  if (limW < 652 || workH < 128) return { x: 0, y: MIN_WIN_Y, w: limW, h: workH };
  const halfW = Math.floor(limW / 2);
  if (side === 'right') return { x: halfW + 2, y: MIN_WIN_Y + 4, w: limW - (halfW + 6), h: workH - 8 };
  return { x: 4, y: MIN_WIN_Y + 4, w: halfW - 6, h: workH - 8 };
}

// Default initial placement per flagship app for desktop wide and mobile narrow viewports.
export function defaultWinGeom(ep, curW, curH) {
  const wide = curW >= 960;
  const w = wide ? 400 : Math.min(356, Math.max(MIN_WIN_W, curW - 32));
  const h = wide ? 256 : Math.min(240, Math.max(MIN_WIN_H, Math.floor((curH - 96) / 2)));
  if (wide) {
    if (ep === 'alien-files') return { x: 24, y: 84, w, h };
    if (ep === 'alien-pic') return { x: 448, y: 84, w, h };
    if (ep === 'alien-browser') return { x: 64, y: 380, w: 420, h };
    return { x: 516, y: 380, w: 420, h };
  }
  const y2 = Math.min(Math.max(84, curH - h - 12), 84 + h + 44);
  if (ep === 'alien-files') return { x: 20, y: 84, w, h };
  if (ep === 'alien-pic') return { x: Math.max(20, curW - w - 20), y: 84, w, h };
  if (ep === 'alien-browser') return { x: 20, y: y2, w, h };
  return { x: Math.max(20, curW - w - 20), y: y2, w, h };
}

// Atomically move+resize a window strictly within [0, min(curW, 1280)) x [68, min(curH, 800)) + SUB sync.
export function applyWindowGeometryForShim(shim, sid, tx, ty, tw, th) {
  if (shim.halted || shim.framedRo || shim.locked) return { ok: false, code: 'ERR_STATE' };
  const ws = shim.getWindows();
  if (!ws || !ws.ok || ws.overlay_mode !== 'none') return { ok: false, code: 'ERR_STATE' };
  const win = (ws.windows || []).find((w) => w.sid === sid && w.kind === 0);
  if (!win) return { ok: false, code: 'ERR_ARG', detail: 'window not found' };
  const g = clampWindowBounds(tx, ty, tw, th, shim.curW, shim.curH);
  return shim._guardKernel(() => {
    if (win.w > g.w || win.h > g.h) {
      const rs0 = shim.kernel.execHostCtrl({ op: 'host_wm_resize', sid, w: Math.min(win.w, g.w), h: Math.min(win.h, g.h), no_compose: true });
      if (!rs0 || !rs0.ok) return rs0;
    }
    const rm = shim.kernel.execHostCtrl({ op: 'host_wm_move', sid, x: g.x, y: g.y, no_compose: true });
    if (!rm || !rm.ok) return rm;
    shim.kernel.execHostCtrl({ op: 'host_wm_focus', sid, no_compose: true });
    const rr = shim.resizeWindow(sid, g.w, g.h);
    if (!rr || !rr.ok) return rr;
    return { ok: true, sid, x: rm.x, y: rm.y, title_y: rm.y - TITLE_BAR_H, w: rr.w, h: rr.h, sub_sid: rr.sub_sid || 0, sub_w: rr.sub_w || 0, sub_h: rr.sub_h || 0 };
  });
}

export function maximizeWindowForShim(shim, sid) {
  const ws = shim.getWindows();
  const win = ws?.ok ? (ws.windows || []).find((w) => w.sid === sid && w.kind === 0) : null;
  if (!win) return { ok: false, code: 'ERR_ARG' };
  if (!shim.savedWindowGeoms.has(sid)) shim.savedWindowGeoms.set(sid, { x: win.x, y: win.y, w: win.w, h: win.h, mode: 'normal' });
  const mg = computeMaximizeGeom(shim.curW, shim.curH);
  const res = applyWindowGeometryForShim(shim, sid, mg.x, mg.y, mg.w, mg.h);
  if (res && res.ok) { shim.savedWindowGeoms.get(sid).mode = 'maximized'; shim._notifyStatus(`Maximized #${sid}`); }
  return res;
}

export function restoreWindowForShim(shim, sid) {
  const saved = shim.savedWindowGeoms.get(sid);
  if (!saved) return { ok: false, code: 'ERR_STATE', detail: 'no saved geometry' };
  const res = applyWindowGeometryForShim(shim, sid, saved.x, saved.y, saved.w, saved.h);
  if (res && res.ok) { shim.savedWindowGeoms.delete(sid); shim._notifyStatus(`Restored #${sid}`); return { ...res, restored: true }; }
  return res;
}

export function snapWindowForShim(shim, sid, side = 'left') {
  const ws = shim.getWindows();
  const win = ws?.ok ? (ws.windows || []).find((w) => w.sid === sid && w.kind === 0) : null;
  if (!win) return { ok: false, code: 'ERR_ARG' };
  if (!shim.savedWindowGeoms.has(sid)) shim.savedWindowGeoms.set(sid, { x: win.x, y: win.y, w: win.w, h: win.h, mode: 'normal' });
  if (win.dom === 5 && (win.w > 400 || win.h > 256)) {
    shim.kernel.execHostCtrl({ op: 'host_wm_resize', sid, w: Math.min(win.w, 400), h: Math.min(win.h, 256), no_compose: true });
  }
  const r = shim.v2Shell ? shim.v2Shell.snapWindow(sid, side) : null;
  if (!r || !r.ok) return r || { ok: false, code: 'ERR_STATE' };
  const rr = win.dom === 5 ? shim.resizeWindow(sid, r.w, r.h) : null;
  shim.savedWindowGeoms.get(sid).mode = side === 'right' ? 'snap-right' : 'snap-left';
  shim._notifyStatus(`Snapped #${sid} ${side}`);
  return {
    ok: true, sid, x: r.x, y: r.y, title_y: r.y - TITLE_BAR_H, w: r.w, h: r.h,
    sub_sid: rr?.sub_sid || 0, sub_w: rr?.sub_w || 0, sub_h: rr?.sub_h || 0,
  };
}

// Section 10.1 item 1 input normalizer with canvas-local device-pixel mapping, isTrusted filter, SAK chords & 256 ring.
export class InputNormalizer {
  constructor() {
    this.viewEpoch = 1; this.lastViewSig = ''; this.lastButtons = 0;
    this.heldKeys = new Set(); this.activeContacts = new Set();
    this.composing = false; this.droppedUntrusted = 0; this.events = [];
  }
  _pushEvent(rec) { this.events.push(rec); if (this.events.length > MAX_EVENT_RING) this.events.splice(0, this.events.length - MAX_EVENT_RING); }
  measureView(view) {
    const bw = view.backingW !== undefined ? view.backingW : view.w, bh = view.backingH !== undefined ? view.backingH : view.h;
    const cw = view.cssW !== undefined ? view.cssW : bw, ch = view.cssH !== undefined ? view.cssH : bh;
    const sig = `${view.visible ? 1 : 0}|${view.w}x${view.h}|${bw}x${bh}|${cw}x${ch}|${view.dpr}|${view.ox},${view.oy}|${view.top ? 1 : 0}|${view.opener ? 1 : 0}|${view.inViewport ? 1 : 0}|${view.inStage !== false ? 1 : 0}|${view.identityTransform ? 1 : 0}`;
    if (this.lastViewSig && sig !== this.lastViewSig) this.viewEpoch++;
    this.lastViewSig = sig;
    return { viewEpoch: this.viewEpoch, sig, qualified: qualifyView(view) };
  }
  onPointerEvent(ev, view, allowTestInject = false) {
    if (!allowTestInject && ev.isTrusted !== true) { this.droppedUntrusted++; return []; }
    const vm = this.measureView(view), out = [];
    const t = typeof ev.timeStamp === 'number' && Number.isFinite(ev.timeStamp) ? ev.timeStamp : 0;
    const ptype = ev.pointerType || 'mouse', pid = isSafeInt(ev.pointerId) ? ev.pointerId : 1;
    const dpr = typeof view.dpr === 'number' && Number.isFinite(view.dpr) && view.dpr > 0 ? view.dpr : 1;
    const ox = typeof view.ox === 'number' && Number.isFinite(view.ox) ? view.ox : 0;
    const oy = typeof view.oy === 'number' && Number.isFinite(view.oy) ? view.oy : 0;
    const rawX = typeof ev.clientX === 'number' && Number.isFinite(ev.clientX) ? ev.clientX : 0;
    const rawY = typeof ev.clientY === 'number' && Number.isFinite(ev.clientY) ? ev.clientY : 0;
    const localX = Math.floor((rawX - ox) * dpr), localY = Math.floor((rawY - oy) * dpr);
    if (ev.type === 'pointercancel' || ev.type === 'lostpointercapture') {
      this.activeContacts.delete(pid); if (ptype === 'mouse') this.lastButtons = 0;
      const rec = { kind: 'PTR-RETIRE', pointerType: ptype, pointerId: pid, viewEpoch: vm.viewEpoch, t };
      this._pushEvent(rec); return [rec];
    }
    if (ptype === 'mouse' && typeof ev.buttons === 'number') {
      const prev = this.lastButtons, cur = ev.buttons & 0x1f, diff = prev ^ cur;
      for (let bit = 0; bit < 5; bit++) {
        if ((diff & (1 << bit)) !== 0) {
          out.push({ kind: (cur & (1 << bit)) !== 0 ? 'PTR-DOWN' : 'PTR-UP', pointerType: ptype, pointerId: pid, button: MOUSE_BIT_TO_DOM_BUTTON[bit], x: localX, y: localY, viewEpoch: vm.viewEpoch, t });
        }
      }
      this.lastButtons = cur;
      if (diff === 0 && ev.type === 'pointermove') out.push({ kind: 'PTR-MOVE', pointerType: ptype, pointerId: pid, x: localX, y: localY, viewEpoch: vm.viewEpoch, t });
    } else {
      const kind = ev.type === 'pointerdown' ? 'PTR-DOWN' : ev.type === 'pointerup' ? 'PTR-UP' : 'PTR-MOVE';
      if (kind === 'PTR-DOWN') this.activeContacts.add(pid);
      if (kind === 'PTR-UP') this.activeContacts.delete(pid);
      const btn = kind === 'PTR-MOVE' ? (typeof ev.button === 'number' ? ev.button : -1) : (typeof ev.button === 'number' ? ev.button : 0);
      out.push({ kind, pointerType: ptype, pointerId: pid, button: btn, x: localX, y: localY, viewEpoch: vm.viewEpoch, t });
    }
    for (const r of out) this._pushEvent(r);
    return out;
  }
  onKeyEvent(ev, view, allowTestInject = false) {
    if (!allowTestInject && ev.isTrusted !== true) { this.droppedUntrusted++; return null; }
    const vm = this.measureView(view);
    const ime = ev.isComposing || this.composing || ev.keyCode === 229 ? 'ime_owned' : 'ordinary';
    const sakChord = Boolean(ev.ctrlKey && ev.altKey && (ev.code === 'KeyL' || ev.key === 'l' || ev.key === 'L' || ev.code === 'Delete' || ev.key === 'Delete' || (ev.shiftKey && (ev.code === 'Escape' || ev.key === 'Escape'))));
    const sakMenuChord = Boolean(ev.ctrlKey && ev.altKey && !ev.shiftKey && (ev.code === 'KeyS' || ev.key === 's' || ev.key === 'S'));
    const isSak = ev.type === 'keydown' && !ev.repeat && sakChord;
    const isSakMenu = ev.type === 'keydown' && !ev.repeat && sakMenuChord;
    if ((isSak || isSakMenu) && typeof ev.preventDefault === 'function') ev.preventDefault();
    if (ev.type === 'keydown') this.heldKeys.add(ev.code || ev.key);
    if (ev.type === 'keyup') this.heldKeys.delete(ev.code || ev.key);
    const rec = {
      kind: isSak ? 'SAK' : (ev.type === 'keydown' ? 'KEY-DOWN' : 'KEY-UP'), sakMenu: isSakMenu,
      code: ev.code || '', key: ev.key || '', altKey: Boolean(ev.altKey), ctrlKey: Boolean(ev.ctrlKey), shiftKey: Boolean(ev.shiftKey),
      repeat: Boolean(ev.repeat), ime, viewEpoch: vm.viewEpoch, t: typeof ev.timeStamp === 'number' ? ev.timeStamp : 0,
    };
    this._pushEvent(rec); return rec;
  }
  onBlur(view) {
    const vm = this.measureView(view);
    this.heldKeys.clear(); this.activeContacts.clear(); this.lastButtons = 0; this.composing = false;
    const rec = { kind: 'PTR-RETIRE', reason: 'blur', viewEpoch: vm.viewEpoch };
    this._pushEvent(rec); return rec;
  }
  onFocusRegain(view, buttons = 0) {
    const vm = this.measureView(view); this.lastButtons = buttons & 0x1f;
    const rec = { kind: 'REGAIN', heldButtons: this.lastButtons, viewEpoch: vm.viewEpoch };
    this._pushEvent(rec); return rec;
  }
}

export function hitTestOverlay(ws, x, y) {
  if (ws.overlay_mode === 'launcher' && Array.isArray(ws.launcher_tiles)) {
    for (const t of ws.launcher_tiles) {
      if (x >= t.x && x < t.x + t.w && y >= t.y && y < t.y + t.h) return { kind: 'launcher_tile', id: t.id, positive: true };
    }
    return { kind: 'cancel', id: 'backdrop', positive: false };
  }
  const r = ws.overlay_rect;
  if (r && x >= r.ok_x && x < r.ok_x + r.ok_w && y >= r.ok_y && y < r.ok_y + r.ok_h) return { kind: 'allow', id: 'ok', positive: true };
  if (r && x >= r.cancel_x && x < r.cancel_x + r.cancel_w && y >= r.cancel_y && y < r.cancel_y + r.cancel_h) return { kind: 'cancel', id: 'cancel', positive: false };
  return null;
}

function handleAppContentClick(shim, w, ws, rx, ry) {
  if (w.dom === 6) {
    if (ry >= w.h - 42) {
      if (shim.camLive) {
        const q = Math.floor(w.w / 4);
        if (rx < q) shim.openOverlay('consent_photo', 0);
        else if (rx < q * 2) shim.captureCameraSnapshot().catch(() => {});
        else if (rx < q * 3) shim.exportCurrentPng();
        else shim.stopCamera();
      } else {
        const third = Math.floor(w.w / 3);
        if (rx < third) shim.openOverlay('consent_photo', 0);
        else if (rx < third * 2) shim.openOverlay('consent_cam', 0);
        else shim.exportCurrentPng();
      }
    } else if (ry >= w.h - 68 && ry < w.h - 42) {
      const photos = shim.getPicGallery();
      if (photos.length > 0) {
        const show = Math.min(4, photos.length);
        shim.selectPicGallery(Math.min(show - 1, Math.max(0, Math.floor(((rx - 10) * show) / Math.max(1, w.w - 20)))));
      }
    }
    return;
  }
  if (w.dom === 11) {
    if (ry >= w.h - 42 && Array.isArray(ws.grants) && ws.grants.length > 0) shim.openOverlay('consent_revoke', ws.grants[ws.grants.length - 1].ref_id);
    return;
  }
  if (w.dom === 3) {
    if (rx >= w.w - 80 && ry >= 8 && ry < 42) {
      if (shim.filesInputActive && shim.filesNewName.trim().length > 0) shim.createFilesEntry(shim.filesNewName).catch(() => {});
      else { shim.filesEditActive = false; shim.filesInputActive = !shim.filesInputActive; shim._refreshAppFrame('alien-files'); }
    } else if (ry >= w.h - 58 && ry < w.h - 32) {
      const third = Math.floor(w.w / 3);
      if (rx < third) {
        if (shim.filesEditActive) shim.saveSelectedFileEdit(shim.filesEditDraft).catch(() => {});
        else shim.startEditSelectedFile();
      } else if (rx < third * 2) {
        const item = shim.opfs.list()[shim.selectedFileIdx];
        if (item) shim.deleteFilesEntryById(item.id).catch(() => {});
      } else {
        const item = shim.opfs.list()[shim.selectedFileIdx];
        if (item) shim.openFileInPicById(item.id);
      }
    } else if (ry >= 48 && ry < w.h - 58) {
      const len = shim.opfs.list().length, halfY = 48 + Math.floor(Math.max(24, w.h - 110) / 2);
      shim.selectedFileIdx = Math.min(Math.max(0, len - 1), (ry < halfY ? 0 : 2) + (rx < Math.floor(w.w / 2) ? 0 : 1));
      shim._refreshAppFrame('alien-files');
    }
    return;
  }
  if (w.dom === 5) {
    if (ry >= 8 && ry < 46) {
      const urlW = Math.max(96, w.w - 200);
      if (rx >= 10 && rx < 36) shim.browserBack();
      else if (rx >= 36 && rx < 62) shim.browserForward();
      else if (rx >= 68 + urlW && rx < 104 + urlW) shim.navigateBrowser(shim.browserUrlDraft);
      else if (rx >= 62 && rx < 68 + urlW) { shim.browserUrlEditing = true; shim.browserUrlSelectAll = true; shim._refreshAppFrame('alien-browser'); }
    } else if (ry >= w.h - 26) {
      const idx = Math.min(BROWSER_QUICK_PAGES.length - 1, Math.max(0, Math.floor((rx * BROWSER_QUICK_PAGES.length) / Math.max(1, w.w))));
      shim.navigateBrowser(BROWSER_QUICK_PAGES[idx]);
    }
  }
}

export function handleCanvasPointerForShim(shim, rec) {
  if (!rec || shim.halted || shim.framedRo || shim.locked) return;
  const x = rec.x ?? 0, y = rec.y ?? 0;
  if (rec.kind === 'PTR-RETIRE') { shim.dragState = null; shim.resizeState = null; shim.overlayPress = null; return; }
  if (rec.kind === 'PTR-UP') {
    const upBtn = rec.pointerType === 'mouse' ? (rec.button ?? 0) : 0;
    if (shim.dragState && shim.dragState.pointerId === rec.pointerId && (shim.dragState.button ?? 0) === upBtn) shim.dragState = null;
    if (shim.resizeState && shim.resizeState.pointerId === rec.pointerId && (shim.resizeState.button ?? 0) === upBtn) shim.resizeState = null;
    const press = shim.overlayPress; shim.overlayPress = null;
    if (press && press.pointerId === rec.pointerId && (rec.button ?? 0) === 0 && (rec.viewEpoch || shim.input.viewEpoch) === press.viewEpoch) {
      const ws = shim.getWindows();
      if (ws && ws.ok && ws.overlay_mode === press.mode) {
        const hit = hitTestOverlay(ws, x, y);
        if (hit && hit.kind === press.kind && hit.id === press.id) {
          if (hit.kind === 'launcher_tile') shim.actOnOverlay('launch', hit.id);
          else if (hit.kind === 'allow') shim.actOnOverlay('allow', '');
        }
      }
    }
    return;
  }
  if (rec.kind === 'PTR-MOVE') {
    if (shim.resizeState && shim.resizeState.pointerId === rec.pointerId) {
      const nw = Math.max(MIN_WIN_W, shim.resizeState.origW + (x - shim.resizeState.startX));
      const nh = Math.max(MIN_WIN_H, shim.resizeState.origH + (y - shim.resizeState.startY));
      if (Math.abs(nw - shim.resizeState.lastW) >= 4 || Math.abs(nh - shim.resizeState.lastH) >= 4) {
        shim.resizeState.lastW = nw; shim.resizeState.lastH = nh; shim.resizeWindow(shim.resizeState.sid, nw, nh);
      }
      return;
    }
    if (shim.dragState && shim.dragState.pointerId === rec.pointerId) {
      const nx = shim.dragState.origX + (x - shim.dragState.startX), ny = shim.dragState.origY + (y - shim.dragState.startY);
      if (Math.abs(nx - shim.dragState.lastX) >= 4 || Math.abs(ny - shim.dragState.lastY) >= 4) {
        shim.dragState.lastX = nx; shim.dragState.lastY = ny; shim.moveWindow(shim.dragState.sid, nx, ny);
      }
    }
    return;
  }
  if (rec.kind !== 'PTR-DOWN') return;
  const ws = shim.getWindows();
  if (!ws || !ws.ok) return;
  if (y < TCB_STRIP_H) {
    if (x >= 0 && x < 40) shim.toggleLauncher();
    else if (ws.cam_live && x >= ws.w - 472 && x < ws.w - 336) shim.openOverlay('sak_menu', 0);
    else if (ws.mic_live && x >= ws.w - 336 && x < ws.w - 200) shim.openOverlay('sak_menu', 0);
    return;
  }
  if (ws.overlay_mode && ws.overlay_mode !== 'none') {
    const hit = hitTestOverlay(ws, x, y);
    if (!hit) { shim.overlayPress = null; return; }
    if (!hit.positive) { shim.overlayPress = null; shim.actOnOverlay('cancel', ''); return; }
    if ((rec.button ?? 0) === 0) shim.overlayPress = { pointerId: rec.pointerId, mode: ws.overlay_mode, kind: hit.kind, id: hit.id, viewEpoch: rec.viewEpoch || shim.input.viewEpoch };
    return;
  }
  const wins = Array.isArray(ws.windows) ? ws.windows : [];
  for (let i = wins.length - 1; i >= 0; i--) {
    const w = wins[i];
    if (w.kind !== 0) continue;
    if (x >= w.x + w.w - 28 && x < w.x + w.w - 4 && y >= w.title_y + 2 && y < w.title_y + 26) { shim.closeWindow(w.sid); return; }
    if (x >= w.x + w.w - 54 && x < w.x + w.w - 30 && y >= w.title_y + 2 && y < w.title_y + 26) { shim.toggleMaximizeWindow(w.sid); return; }
    if (x >= w.x && x < w.x + w.w && y >= w.title_y && y < w.y) {
      shim.focusWindow(w.sid);
      const dBtn = rec.pointerType === 'mouse' ? (rec.button ?? 0) : 0;
      shim.dragState = { sid: w.sid, pointerId: rec.pointerId, button: dBtn, startX: x, startY: y, origX: w.x, origY: w.y, lastX: w.x, lastY: w.y };
      return;
    }
    if (x >= w.x && x < w.x + w.w && y >= w.y && y < w.y + w.h) {
      shim.focusWindow(w.sid);
      const rx = x - w.x, ry = y - w.y;
      if (rx >= w.w - 16 && ry >= w.h - 16) {
        shim.resizeState = { sid: w.sid, pointerId: rec.pointerId, startX: x, startY: y, origW: w.w, origH: w.h, lastW: w.w, lastH: w.h };
        return;
      }
      handleAppContentClick(shim, w, ws, rx, ry);
      return;
    }
  }
}

export function handleRoutedKeyForShim(shim, rec, fwdRes) {
  if (!rec || rec.kind !== 'KEY-DOWN' || rec.ime === 'ime_owned' || shim.destroyed || shim.halted || shim.framedRo || shim.locked) return false;
  const key = String(rec.key || ''), code = String(rec.code || '');
  if (rec.altKey && !rec.ctrlKey && !rec.repeat) {
    const ws = shim.getWindows();
    const fsid = ws && ws.ok && ws.overlay_mode === 'none' ? ws.focused_sid : 0;
    if (fsid > 0) {
      if (code === 'ArrowUp' || key === 'ArrowUp') { shim.toggleMaximizeWindow(fsid); return true; }
      if (code === 'ArrowLeft' || key === 'ArrowLeft') { shim.snapWindow(fsid, 'left'); return true; }
      if (code === 'ArrowRight' || key === 'ArrowRight') { shim.snapWindow(fsid, 'right'); return true; }
    }
  }
  const res = fwdRes?.status === 'OK' ? fwdRes.result : null;
  if (!res || res.routed !== true) return false;
  if (res.focused_dom === 5) {
    if (key === 'Enter') { shim.navigateBrowser(shim.browserUrlDraft); return true; }
    if (key === 'Backspace') {
      shim.browserUrlEditing = true;
      shim.browserUrlDraft = shim.browserUrlSelectAll ? '' : shim.browserUrlDraft.slice(0, -1);
      shim.browserUrlSelectAll = false; shim._refreshAppFrame('alien-browser'); return true;
    }
    if (key === 'Escape') { shim.browserUrlEditing = false; shim.browserUrlSelectAll = false; shim.browserUrlDraft = shim.browserUrl; shim._refreshAppFrame('alien-browser'); return true; }
    if (key.length === 1 && key.charCodeAt(0) >= 32 && key.charCodeAt(0) <= 126) {
      shim.browserUrlEditing = true;
      if (shim.browserUrlSelectAll) { shim.browserUrlDraft = key; shim.browserUrlSelectAll = false; }
      else if (shim.browserUrlDraft.length < 44) shim.browserUrlDraft += key;
      shim._refreshAppFrame('alien-browser'); return true;
    }
  } else if (res.focused_dom === 3 && shim.filesInputActive) {
    if (key === 'Enter') { shim.createFilesEntry(shim.filesNewName); return true; }
    if (key === 'Backspace') { shim.filesNewName = shim.filesNewName.slice(0, -1); shim._refreshAppFrame('alien-files'); return true; }
    if (key === 'Escape') { shim.filesInputActive = false; shim.filesNewName = ''; shim._refreshAppFrame('alien-files'); return true; }
    if (key.length === 1 && key.charCodeAt(0) >= 32 && key.charCodeAt(0) <= 126 && shim.filesNewName.length < 20) {
      shim.filesNewName += key; shim._refreshAppFrame('alien-files'); return true;
    }
  } else if (res.focused_dom === 3 && shim.filesEditActive) {
    if (key === 'Enter') { shim.saveSelectedFileEdit(shim.filesEditDraft); return true; }
    if (key === 'Backspace') { shim.filesEditDraft = shim.filesEditDraft.slice(0, -1); shim._refreshAppFrame('alien-files'); return true; }
    if (key === 'Escape') { shim.filesEditActive = false; shim.filesEditDraft = ''; shim._refreshAppFrame('alien-files'); return true; }
    if (key.length === 1 && key.charCodeAt(0) >= 32 && key.charCodeAt(0) <= 126 && shim.filesEditDraft.length < 40) {
      shim.filesEditDraft += key; shim._refreshAppFrame('alien-files'); return true;
    }
  }
  return false;
}
