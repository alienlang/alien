// examples/alien_browser/web/browser_v18_guards.mjs
// Pure V17/V18 security, atomic presentation, input-dispatch, BiDi-stripping, and Wasm ceiling guards.
// Extracted from browser_demo.mjs (Diet Wave 9) for clean modular maintenance with zero runtime overhead.

const V18_BIDI_CTL_RE = /[\u061C\u200E\u200F\u202A-\u202E\u2066-\u2069]/g;

// Complete Unicode Bidi_Control stripper for trusted chrome text (Contract #86 / Trojan Source defense).
export function stripChromeBidi(s) {
  return typeof s === "string" ? s.replace(V18_BIDI_CTL_RE, "") : "";
}

// V18 page-input dispatch barrier (Contract #90): blocks input while host blit, resize, nav, or modal is active.
export function canDispatchPageInput(state) {
  if (!state) return false;
  return Boolean(
    state.hasFrame &&
    state.frameInteractive !== false &&
    (state.presentedFrameId | 0) > 0 &&
    !state.blitInFlight &&
    !state.resizeInFlight &&
    !state.nav &&
    !state.navPending &&
    !state.modalOpen
  );
}

// Validate Wasm binary memory ceiling: requires EXACTLY 1 declared memory with max <= maxPages and optional no-EH.
export function validateWasmMemoryCeiling(buf, maxPages = 1024, requireNoEh = true) {
  if (!buf || buf.byteLength < 8) return false;
  const b = buf instanceof Uint8Array ? buf : new Uint8Array(buf);
  let p = 8, memCount = 0, memMax = -1, hasTag = false;
  const u = () => { let r = 0, s = 0; while (p < b.length) { const c = b[p++]; r |= (c & 127) << s; if (!(c & 128)) return r; s += 7; } return -1; };
  while (p < b.length) {
    const id = b[p++], sz = u();
    if (sz < 0 || p + sz > b.length) return false;
    const end = p + sz;
    if (id === 13) hasTag = true;
    if (id === 5) {
      const cnt = u();
      memCount += cnt;
      if (cnt === 1) { const fl = u(); u(); if (fl & 1) memMax = u(); }
    }
    p = end;
  }
  return memCount === 1 && memMax > 0 && memMax <= maxPages && (!requireNoEh || !hasTag);
}

// Two-phase atomic host+renderer PresentedFrame commit helper (Contract #90):
// prepare_commit_frame(fid) -> host blitFn() -> finalize_commit_frame(fid); aborts & fails closed on any error.
export function atomicHostCommitFrame(wasmInst, fid, blitFn) {
  const id = fid | 0;
  const e = wasmInst && wasmInst.e;
  const hasPrep = Boolean(e && typeof e.browser_web_prepare_commit_frame === "function");
  const hasFin = Boolean(e && typeof e.browser_web_finalize_commit_frame === "function");
  const hasAbort = Boolean(e && typeof e.browser_web_abort_frame === "function");
  if (hasPrep && id > 0) {
    let ok = 0;
    try { ok = Number(e.browser_web_prepare_commit_frame(BigInt(id))); } catch { ok = 0; }
    if (ok !== 1) {
      if (hasAbort) { try { e.browser_web_abort_frame(BigInt(id)); } catch {} }
      return false;
    }
  }
  try {
    blitFn();
  } catch {
    if (hasAbort && id > 0) { try { e.browser_web_abort_frame(BigInt(id)); } catch {} }
    return false;
  }
  if (hasFin && id > 0) {
    let ok = 0;
    try { ok = Number(e.browser_web_finalize_commit_frame(BigInt(id))); } catch { ok = 0; }
    if (ok !== 1) {
      if (hasAbort) { try { e.browser_web_abort_frame(BigInt(id)); } catch {} }
      return false;
    }
  }
  return true;
}

// V17 device-pixel inverse mapping with ancestor-clipped viewport bounds (§12.2.1).
export function localDevPointFromRect(clientX, clientY, rect, backingW, backingH, zoom = 1) {
  const rawW = Number(rect && rect.width);
  const rawH = Number(rect && rect.height);
  const rw = rawW > 0 ? rawW : 1;
  const rh = rawH > 0 ? rawH : 1;
  const bw = Math.max(1, backingW | 0);
  const bh = Math.max(1, backingH | 0);
  const rx = (clientX - (Number(rect && rect.left) || 0));
  const ry = (clientY - (Number(rect && rect.top) || 0));
  const inside = rawW > 0 && rawH > 0 && rx >= 0 && rx < rw && ry >= 0 && ry < rh;
  const ix = Math.max(0, Math.min(bw - 1, Math.floor((rx * bw) / rw)));
  const iy = Math.max(0, Math.min(bh - 1, Math.floor((ry * bh) / rh)));
  const z = Number(zoom) > 0 ? Number(zoom) : 1;
  return { ix, iy, x: Math.floor(rx / z), y: Math.floor(ry / z), inside };
}

// V17 same-origin HTTPS form-submit / autofill barrier (§12.4.2 / Contract #78).
export function v17SameOriginHttpsBarrier(docUrl, actionUrl, tupleMatch = true) {
  if (!tupleMatch) return false;
  try {
    const du = new URL(docUrl);
    const au = new URL(actionUrl || docUrl, du);
    return du.protocol === "https:" && au.protocol === "https:" && du.origin === au.origin;
  } catch {
    return false;
  }
}

// V17 one-shot click token admission gate (§12.2.4).
export function v17CheckClickToken(token, nowMs, curNavSeq, curInc) {
  if (!token || token.consumed) return false;
  const now = Number(nowMs);
  const dl = Number(token.deadlineMs);
  if (!Number.isFinite(now) || !Number.isFinite(dl) || now > dl) return false;
  if (token.navSeq !== curNavSeq || token.inc !== curInc) return false;
  token.consumed = true;
  return true;
}
