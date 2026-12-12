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
  const fid = state.presentedFrameId;
  return Boolean(
    state.hasFrame &&
    state.frameInteractive === true &&
    Number.isSafeInteger(fid) &&
    fid > 0 &&
    fid <= 2147483647 &&
    !state.blitInFlight &&
    !state.resizeInFlight &&
    !state.nav &&
    !state.navPending &&
    !state.modalOpen
  );
}

// Validate Wasm binary memory ceiling: requires `\0asm` v1 magic, ZERO imported memories,
// EXACTLY 1 declared bounded 32-bit memory (`fl === 1`, no memory64/shared) with 0 <= min <= max <= maxPages,
// safe non-wrapping 5-byte LEB128 bounded by section end, and optional no-EH (`id === 13`).
export function validateWasmMemoryCeiling(buf, maxPages = 1024, requireNoEh = true) {
  if (!buf || buf.byteLength < 8) return false;
  const b = buf instanceof Uint8Array ? buf : new Uint8Array(buf);
  if (b[0] !== 0x00 || b[1] !== 0x61 || b[2] !== 0x73 || b[3] !== 0x6d ||
      b[4] !== 0x01 || b[5] !== 0x00 || b[6] !== 0x00 || b[7] !== 0x00) return false;
  let p = 8, memCount = 0, memMax = -1, hasTag = false, seenImpSec = false, seenMemSec = false;
  const u = (lim) => {
    let r = 0, mult = 1;
    for (let i = 0; i < 5; i++) {
      if (p >= lim) return -1;
      const c = b[p++];
      if (i === 4 && (c & 0xf0) !== 0) return -1;
      r += (c & 127) * mult;
      if (!(c & 128)) return r;
      mult *= 128;
    }
    return -1;
  };
  while (p < b.length) {
    const id = b[p++];
    const sz = u(b.length);
    if (sz < 0 || p + sz > b.length) return false;
    const end = p + sz;
    if (id === 13) hasTag = true;
    if (id === 2) {
      if (seenImpSec) return false;
      seenImpSec = true;
      const cnt = u(end);
      if (cnt < 0) return false;
      for (let i = 0; i < cnt; i++) {
        const ml = u(end);
        if (ml < 0 || p + ml > end) return false;
        p += ml;
        const nl = u(end);
        if (nl < 0 || p + nl > end) return false;
        p += nl;
        if (p >= end) return false;
        const kind = b[p++];
        if (kind === 2) return false; // imported memory bypass forbidden
        if (kind === 0) { if (u(end) < 0) return false; }
        else if (kind === 1) { if (p >= end) return false; p++; const fl = u(end); if ((fl !== 0 && fl !== 1) || u(end) < 0) return false; if (fl & 1) { if (u(end) < 0) return false; } }
        else if (kind === 3) { if (p + 2 > end) return false; p += 2; }
        else if (kind === 4) { hasTag = true; if (p >= end) return false; p++; if (u(end) < 0) return false; }
        else return false;
      }
      if (p !== end) return false;
    }
    if (id === 5) {
      if (seenMemSec) return false;
      seenMemSec = true;
      const cnt = u(end);
      if (cnt !== 1) return false;
      memCount += cnt;
      const fl = u(end);
      if (fl !== 1) return false; // require bounded 32-bit memory (max present, no memory64/shared)
      const memMin = u(end);
      memMax = u(end);
      if (memMin < 0 || memMax < 0 || memMin > memMax || p !== end) return false;
    }
    p = end;
  }
  return memCount === 1 && memMax > 0 && memMax <= maxPages && (!requireNoEh || !hasTag);
}

// Two-phase atomic host+renderer PresentedFrame commit helper (Contract #90):
// Fail-closed: requires positive safe-integer fid and ALL 3 fence exports (prepare, finalize, abort).
export function atomicHostCommitFrame(wasmInst, fid, blitFn) {
  if (!Number.isSafeInteger(fid) || fid <= 0 || fid > 2147483647) return false;
  const e = wasmInst && wasmInst.e;
  if (!e ||
      typeof e.browser_web_prepare_commit_frame !== "function" ||
      typeof e.browser_web_finalize_commit_frame !== "function" ||
      typeof e.browser_web_abort_frame !== "function" ||
      typeof blitFn !== "function") {
    return false;
  }
  const bid = BigInt(fid);
  let ok = 0;
  try { ok = Number(e.browser_web_prepare_commit_frame(bid)); } catch { ok = 0; }
  if (ok !== 1) {
    try { e.browser_web_abort_frame(bid); } catch {}
    return false;
  }
  try {
    blitFn();
  } catch {
    try { e.browser_web_abort_frame(bid); } catch {}
    return false;
  }
  ok = 0;
  try { ok = Number(e.browser_web_finalize_commit_frame(bid)); } catch { ok = 0; }
  if (ok !== 1) {
    try { e.browser_web_abort_frame(bid); } catch {}
    return false;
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
