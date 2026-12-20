// examples/alien_browser/web/browser_v18_guards.mjs
// Pure V17/V18 security, atomic presentation, input-dispatch, BiDi-stripping, and Wasm ceiling guards.

const V18_BIDI_CTL_RE = /[\u061C\u200E\u200F\u202A-\u202E\u2066-\u2069]/g;

export const stripChromeBidi = (s) => (typeof s === "string" ? s.replace(V18_BIDI_CTL_RE, "") : "");

// V18 page-input dispatch barrier (Contract #90): blocks input during blit, resize, nav, or modal.
export function canDispatchPageInput(st) {
  const fid = st?.presentedFrameId;
  return Boolean(st?.hasFrame && st.frameInteractive === true && Number.isSafeInteger(fid) && fid > 0 && fid <= 2147483647 &&
    !st.blitInFlight && !st.resizeInFlight && !st.nav && !st.navPending && !st.modalOpen);
}

// Validate Wasm binary memory ceiling: \0asm v1, 0 imported memories, 1 bounded 32-bit memory (<= maxPages), optional no-EH.
export function validateWasmMemoryCeiling(buf, maxPages = 1024, requireNoEh = true) {
  if (!buf || buf.byteLength < 8) return false;
  const b = buf instanceof Uint8Array ? buf : new Uint8Array(buf);
  if (b[0] !== 0 || b[1] !== 97 || b[2] !== 115 || b[3] !== 109 || b[4] !== 1 || b[5] | b[6] | b[7]) return false;
  let p = 8, memCount = 0, memMax = -1, hasTag = false, seenImp = false, seenMem = false;
  const u = (lim) => {
    let r = 0, m = 1;
    for (let i = 0; i < 5; i++) {
      if (p >= lim) return -1;
      const c = b[p++];
      if (i === 4 && (c & 0xf0)) return -1;
      r += (c & 127) * m;
      if (!(c & 128)) return r;
      m *= 128;
    }
    return -1;
  };
  while (p < b.length) {
    const id = b[p++], sz = u(b.length);
    if (sz < 0 || p + sz > b.length) return false;
    const end = p + sz;
    if (id === 13) hasTag = true;
    else if (id === 2) {
      if (seenImp) return false;
      seenImp = true;
      const cnt = u(end);
      if (cnt < 0) return false;
      for (let i = 0; i < cnt; i++) {
        const ml = u(end); if (ml < 0 || p + ml > end) return false; p += ml;
        const nl = u(end); if (nl < 0 || p + nl > end) return false; p += nl;
        if (p >= end) return false;
        const kind = b[p++];
        if (kind === 0) { if (u(end) < 0) return false; }
        else if (kind === 1) { if (p >= end) return false; p++; const fl = u(end); if ((fl !== 0 && fl !== 1) || u(end) < 0 || ((fl & 1) && u(end) < 0)) return false; }
        else if (kind === 3) { if (p + 2 > end) return false; p += 2; }
        else if (kind === 4) { hasTag = true; if (p >= end) return false; p++; if (u(end) < 0) return false; }
        else return false; // kind === 2 (imported memory) or unknown rejected
      }
      if (p !== end) return false;
    } else if (id === 5) {
      if (seenMem) return false;
      seenMem = true;
      const cnt = u(end);
      if (cnt !== 1) return false;
      memCount += cnt;
      if (u(end) !== 1) return false; // require bounded 32-bit memory (max present, no memory64/shared)
      const memMin = u(end);
      memMax = u(end);
      if (memMin < 0 || memMax < 0 || memMin > memMax || p !== end) return false;
    }
    p = end;
  }
  return memCount === 1 && memMax > 0 && memMax <= maxPages && (!requireNoEh || !hasTag);
}

// Two-phase atomic host+renderer PresentedFrame commit helper (Contract #90, fail-closed).
export function atomicHostCommitFrame(wasmInst, fid, blitFn) {
  const e = wasmInst?.e;
  if (!Number.isSafeInteger(fid) || fid <= 0 || fid > 2147483647 || typeof blitFn !== "function" ||
      typeof e?.browser_web_prepare_commit_frame !== "function" ||
      typeof e?.browser_web_finalize_commit_frame !== "function" ||
      typeof e?.browser_web_abort_frame !== "function") return false;
  const bid = BigInt(fid);
  const abort = () => { try { e.browser_web_abort_frame(bid); } catch {} return false; };
  try { if (Number(e.browser_web_prepare_commit_frame(bid)) !== 1) return abort(); } catch { return abort(); }
  try { blitFn(); } catch { return abort(); }
  try { return Number(e.browser_web_finalize_commit_frame(bid)) === 1 ? true : abort(); } catch { return abort(); }
}

// V17 device-pixel inverse mapping with ancestor-clipped viewport bounds.
export function localDevPointFromRect(clientX, clientY, rect, backingW, backingH, zoom = 1) {
  const rawW = Number(rect?.width), rawH = Number(rect?.height);
  const rw = rawW > 0 ? rawW : 1, rh = rawH > 0 ? rawH : 1;
  const bw = Math.max(1, backingW | 0), bh = Math.max(1, backingH | 0);
  const rx = clientX - (Number(rect?.left) || 0), ry = clientY - (Number(rect?.top) || 0);
  const z = Number(zoom) > 0 ? Number(zoom) : 1;
  return {
    ix: Math.max(0, Math.min(bw - 1, Math.floor((rx * bw) / rw))),
    iy: Math.max(0, Math.min(bh - 1, Math.floor((ry * bh) / rh))),
    x: Math.floor(rx / z), y: Math.floor(ry / z),
    inside: rawW > 0 && rawH > 0 && rx >= 0 && rx < rw && ry >= 0 && ry < rh,
  };
}

// V17 same-origin HTTPS form-submit / autofill barrier (Contract #78).
export function v17SameOriginHttpsBarrier(docUrl, actionUrl, tupleMatch = true) {
  if (!tupleMatch) return false;
  try {
    const du = new URL(docUrl), au = new URL(actionUrl || docUrl, du);
    return du.protocol === "https:" && au.protocol === "https:" && du.origin === au.origin;
  } catch { return false; }
}

// V17 one-shot click token admission gate.
export function v17CheckClickToken(token, nowMs, curNavSeq, curInc) {
  if (!token || token.consumed) return false;
  const now = Number(nowMs), dl = Number(token.deadlineMs);
  if (!Number.isFinite(now) || !Number.isFinite(dl) || now > dl || token.navSeq !== curNavSeq || token.inc !== curInc) return false;
  token.consumed = true;
  return true;
}
