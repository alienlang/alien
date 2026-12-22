// examples/alienpic/playground/web/playground_editor.mjs
// Thin DOM code-editor shim backed by Pure-Alien pg_editor_core.aln (zero innerHTML).

import { buildTree, loadWasm, pgB64uDecode, pgCoreCall } from "./playground_core_bridge.mjs";

const TE = new TextEncoder(), TDF = new TextDecoder("utf-8", { fatal: true, ignoreBOM: true });
let ahCaller = null, ahLoadP = null;
/** Lazily load lib/surface/alien_h_wasm.aln once (in-flight loads deduped; a failed load may be retried). */
const loadAlienH = () => (ahLoadP ??= loadWasm("alien_h_surface", "alien_h").then((c) => { ahCaller = c; })
  .catch((e) => { ahLoadP = null; throw e; }));

const staticPresets = pgCoreCall("presets_static");
export const WAREHOUSE_PRESETS = staticPresets.wh;
export const DB_PRESETS = staticPresets.db;

/** Tokenize Alien (.aln), Alien-H (.al), or AlienQL into safe DOM nodes via Pure-Alien Wasm; returns gutter text. */
export function highlightInto(doc, codeEl, text, lang = "aln") {
  const s = String(text ?? "");
  const r = pgCoreCall("tokenize", { text: s, lang, tree: true }, Math.max(65536, s.length * 8));
  codeEl.replaceChildren(buildTree(doc, r.tree || { tag: "span" }), doc.createTextNode("\n"));
  return r.gutter || "";
}

/** Build all interactive presets showcasing Web, DB (AQL), Warehouse (AQL), and ML live editing. */
export function buildPresets(defaultUiSrc, defaultBackendSrc, defaultModelSrc = "") {
  return pgCoreCall("build_presets", { ui: defaultUiSrc, backend: defaultBackendSrc, ml: defaultModelSrc }, 262144).presets;
}

/** Call alien_h_<fn> of the lazy Pure-Alien transpiler: { ok, text } or fail-closed { ok: false, error }. */
export function alienH(fn, bytes) {
  try {
    const initCap = Math.min(1048576, 65536 + 2 * bytes.length);
    const r = ahCaller.callBytes(`alien_h_${fn}`, bytes, { initCap, hasErrSentinel: true });
    const text = r.bytes.length ? TDF.decode(r.bytes) : "";
    return r.ok ? { ok: true, text } : { ok: false, error: text ? String(JSON.parse(text).error) : r.error };
  } catch (e) { return { ok: false, error: String(e?.message || e) }; }
}

/** Wire up the code editor, highlight overlay, gutter, hotkeys, and lossless S-expr (.aln) / Alien-H (.al) toggle. */
export function createCodeEditor({
  doc, textarea, highlightEl, highlightCodeEl, gutterEl, readOnly = false, getContext = null,
  onInput = null, onRun, onChange, onStatus = null,
}) {
  let lang = "aln", timer = null, isReadOnly = Boolean(readOnly), syn = "aln", view = "aln", orig = null, pair = null;
  let good = "", bufTab = null, synSeq = 0;
  const drafts = new Map(); // invalid .al tab drafts kept across tab navigation
  const ah = (kind, p = {}) => pgCoreCall("ah_msg", { kind, tab: getContext?.() || "ui", ...p });
  const applyRo = () => { textarea.readOnly = isReadOnly; textarea.setAttribute?.("aria-readonly", isReadOnly ? "true" : "false"); };
  applyRo();
  const conv = (al) => { // cached .al -> { al, aln, map } (ALMAP1) or { err }; malformed success output fails closed
    if (pair?.al === al) return pair;
    const r = alienH("to_aln_with_map", TE.encode(al));
    try {
      const j = r.ok ? JSON.parse(r.text) : null;
      if (typeof j?.aln === "string" && typeof j.map === "string") return (pair = { al, aln: j.aln, map: j.map });
    } catch {}
    return { err: r.ok ? "malformed Alien-H transpiler output" : r.error };
  };
  const toAln = (al) => { // .al -> .aln (byte-exact when unedited); on error reports and throws, buffer untouched
    const c = orig?.al === al ? orig : conv(al), m = c.aln === undefined ? ah("syntax", { err: c.err }).text : "";
    if (m) { onStatus?.("err", m); throw new Error(m); }
    return (good = c.aln);
  };
  const snapOf = (al, aln, tab) => { // immutable ALMAP1 snapshot for one compile request (null unless exact)
    const c = conv(al);
    return c.map && c.aln === aln ? Object.freeze({ al, aln, map: c.map, tab }) : null;
  };
  const getValue = () => (view === "al" ? toAln(textarea.value) : textarea.value);
  const getCompileInput = () => { // non-throwing { ok, value, mapSnap } (mapSnap only when ALMAP1 maps exactly value)
    try {
      const value = getValue();
      return { ok: true, value, mapSnap: view === "al" ? snapOf(textarea.value, value, getContext?.() || "ui") : null };
    } catch (error) { return { ok: false, error, mapSnap: null }; }
  };
  const cancelPending = () => { if (timer !== null) { clearTimeout(timer); timer = null; } };
  const fire = (val, ctx) => { // debounced commit of canonical .aln (tabRev was already bumped once on input)
    const v = view === "al" ? toAln(val) : val;
    onChange?.(v, ctx, view === "al" ? snapOf(val, v, ctx) : null);
  };
  const scheduleChange = () => {
    if (isReadOnly) return;
    cancelPending();
    const snapVal = textarea.value, snapCtx = getContext?.();
    timer = setTimeout(() => { timer = null; try { fire(snapVal, snapCtx); } catch {} }, 350);
  };
  const render = () => { gutterEl.textContent = highlightInto(doc, highlightCodeEl, textarea.value, view); };
  const syncScroll = () => { highlightEl.scrollTop = gutterEl.scrollTop = textarea.scrollTop; highlightEl.scrollLeft = textarea.scrollLeft; };
  const edited = () => { // Alien-H input bumps the tab revision now (last good .aln); the new .aln commits on debounce
    render();
    if (!isReadOnly) onInput?.(view === "al" ? good : textarea.value, getContext?.());
    scheduleChange();
  };
  textarea.addEventListener("scroll", syncScroll);
  textarea.addEventListener("input", edited);
  textarea.addEventListener("keydown", (ev) => {
    if ((ev.ctrlKey || ev.metaKey) && ev.key === "Enter") {
      ev.preventDefault(); cancelPending();
      const v = getCompileInput();
      if (v.ok) onRun?.(v.value, v.mapSnap);
    } else if (ev.key === "Tab" && !isReadOnly) {
      ev.preventDefault();
      const s = textarea.selectionStart;
      textarea.value = textarea.value.slice(0, s) + "  " + textarea.value.slice(textarea.selectionEnd);
      textarea.selectionStart = textarea.selectionEnd = s + 2;
      edited();
    }
  });
  function saveDraft() { // keep the departing tab's invalid Alien-H buffer as a draft (navigation, cross-tab open)
    const old = textarea.value;
    if (view === "al" && old !== orig?.al && conv(old).err !== undefined) drafts.set(bufTab, { al: old, aln: good });
  }
  /** Show canonical .aln text (as .al in Alien-H); nav marks tab navigation, else an explicit file replacement. */
  function setValue(text, newLang = lang, { nav = false } = {}) {
    const next = getContext?.() || "ui";
    cancelPending();
    if (nav && next !== bufTab) saveDraft();
    if (!nav) drafts.delete(next);
    lang = newLang; view = "aln"; orig = pair = null; good = text; bufTab = next;
    const r = syn === "al" && lang === "aln" && ah("tab").al ? alienH("from_aln", TE.encode(text)) : null;
    if (r?.ok) { view = "al"; orig = { al: r.text, aln: text }; }
    else if (r) { syn = "aln"; syncSyn(); onStatus?.("err", ah("from_fail", { err: r.error }).text); }
    const d = orig && nav && drafts.get(next)?.aln === text ? drafts.get(next) : null;
    if (d) drafts.delete(next);
    textarea.value = d ? d.al : orig ? orig.al : text;
    render(); syncScroll();
  }
  const synHost = doc.getElementById?.("pg-syntax-toggle"), onSyn = (n) => setSyntax(n.arg).catch(() => {});
  const syncSyn = () => synHost?.replaceChildren(...ah("toggle", { syn }).kids.map((n) => buildTree(doc, n, onSyn)));
  async function setSyntax(next, quiet = false) { // invalid .al stays put; unconvertible .aln stays S-expr
    const seq = ++synSeq; next = next === "al" ? "al" : "aln";
    if (next === syn) { syncSyn(); return true; }
    if (next === "al") {
      try { await loadAlienH(); } catch (e) {
        if (seq === synSeq) onStatus?.("err", ah("load_fail", { err: `${e}` }).text);
        return false;
      }
      if (seq !== synSeq) return false;
    }
    const cur = getValue();
    if (timer !== null) { cancelPending(); fire(textarea.value, getContext?.()); } // publish a pending edit
    syn = next;
    setValue(cur, lang, { nav: true });
    if (syn === next && !quiet) onStatus?.("ok", ah("ok", { syn }).text);
    syncSyn();
    return syn === next;
  }
  syncSyn();
  /** Remap a compile error via that compile request's immutable ALMAP1 snapshot ms (null: unmapped; never throws). */
  function mapDiag(msg, ms) {
    if (!ms) return msg;
    try {
      const st = ah("stock", { msg, tab: ms.tab });
      const pk = st?.hit ? ah("pack", { map: ms.map, gen: ms.aln, src: ms.al, diag: st.text }) : null;
      const r = pk?.b64u ? alienH("map_errors", pgB64uDecode(pk.b64u, 1 << 26)) : null;
      return r?.ok ? ah("fmt", { msg, json: r.text, tab: ms.tab }).text : msg;
    } catch { return msg; }
  }
  return {
    setValue, setSyntax, mapDiag, getValue, getCompileInput, tryGetValue: getCompileInput, cancelPending,
    getSyntax: () => syn, clearDrafts: () => { cancelPending(); drafts.clear(); }, saveDraft,
    setReadOnly(flag) { isReadOnly = Boolean(flag); if (isReadOnly) cancelPending(); applyRo(); },
  };
}
