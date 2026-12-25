// examples/alien_browser/web/browser_v18_guards.mjs
// Pure V17/V18 security, atomic presentation, input-dispatch, BiDi-stripping, and Wasm ceiling guards.

import { sh, viaShell } from "./browser_wasm_host.mjs?v=18.4";

export const stripChromeBidi = (s) => (typeof s === "string" ? s.replace(/\p{Bidi_Control}/gu, "") : "");

export const validFrameId = (fid) => Number.isSafeInteger(fid) && fid > 0 && fid <= 2147483647;
// Navigating, then Stop, does not replace the document.
export const watchLoad = (state, doc, gen = doc.loadGen) => () => state.doc === doc && doc.loadGen === gen;
export const canDispatchPageInput = (st) => Boolean(st?.hasFrame && st.frameInteractive === true && validFrameId(st.presentedFrameId) &&
  !st.blitInFlight && !st.resizeInFlight && !st.nav && !st.navPending && !st.modalOpen);

// Accept a Wasm v1 binary only with 0 imported memories and one 32-bit memory bounded by maxPages (optionally no-EH).
export function validateWasmMemoryCeiling(buf, maxPages = 1024, requireNoEh = true) {
  const fn = "browser_shell_wasm_ceiling", w = viaShell(null, fn);
  try { return Boolean(buf) && w.callStrRc(fn, [buf instanceof Uint8Array ? buf : new Uint8Array(buf)], [maxPages, requireNoEh]) === 1; } catch { return false; }
}

export function atomicHostCommitFrame(wasmInst, fid, blitFn) {
  const e = wasmInst?.e;
  if (!validFrameId(fid) || typeof blitFn !== "function" ||
      typeof e?.browser_web_prepare_commit_frame !== "function" ||
      typeof e.browser_web_finalize_commit_frame !== "function" ||
      typeof e.browser_web_abort_frame !== "function") return false;
  const bid = BigInt(fid), abort = () => { try { e.browser_web_abort_frame(bid); } catch {} return false; };
  try {
    if (Number(e.browser_web_prepare_commit_frame(bid)) !== 1) return abort();
    blitFn();
    return Number(e.browser_web_finalize_commit_frame(bid)) === 1 ? true : abort();
  } catch { return abort(); }
}

// Map a client point to backing-store (ix, iy) and page (x, y) pixels; inside also requires every clip rect. JSON would turn NaN into 0.
export function localDevPointFromRect(x, y, rect, bw, bh, zoom = 1, clips = []) {
  const finite = [x, y, rect?.left, rect?.top, rect?.width, rect?.height].every(Number.isFinite) &&
    Array.isArray(clips) && clips.every((c) => c && [c.left, c.top, c.right, c.bottom].every(Number.isFinite));
  return (finite && sh("devPoint", { x, y, rect, bw, bh, zoom, clips })) || { inside: false, ix: 0, iy: 0, x: 0, y: 0 };
}

export function v17SameOriginHttpsBarrier(docUrl, actionUrl, tupleMatch = true) {
  if (!tupleMatch) return false;
  try {
    const du = new URL(docUrl), au = new URL(actionUrl || docUrl, du);
    return du.protocol === "https:" && au.protocol === "https:" && du.origin === au.origin;
  } catch { return false; }
}

export function v17CheckClickToken(token, nowMs, curNavSeq, curInc) {
  if (!token || token.consumed) return false;
  const now = Number(nowMs), dl = Number(token.deadlineMs);
  if (!Number.isFinite(now) || !Number.isFinite(dl) || now > dl || token.navSeq !== curNavSeq || token.inc !== curInc) return false;
  return (token.consumed = true);
}
