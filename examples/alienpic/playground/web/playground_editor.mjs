// examples/alienpic/playground/web/playground_editor.mjs
// Thin DOM code-editor shim backed by Pure-Alien pg_editor_core.aln (zero innerHTML).

import { pgCoreCall } from "./playground_core_bridge.mjs";

const staticPresets = pgCoreCall("presets_static");
export const WAREHOUSE_PRESETS = staticPresets.wh;
export const DB_PRESETS = staticPresets.db;

/** Tokenize Alien (.aln) or AlienQL (AQL) code via Pure-Alien Wasm into safe DOM nodes (zero innerHTML). */
export function highlightInto(doc, codeEl, text, _lang = "aln") {
  const { tokens = [] } = pgCoreCall("tokenize", { text: String(text ?? "") }, Math.max(65536, String(text ?? "").length * 4));
  const frag = doc.createDocumentFragment();
  for (const [cls, slice] of tokens) {
    if (cls) {
      const s = doc.createElement("span");
      s.className = cls;
      s.textContent = slice;
      frag.appendChild(s);
    } else {
      frag.appendChild(doc.createTextNode(slice));
    }
  }
  frag.appendChild(doc.createTextNode("\n"));
  codeEl.replaceChildren(frag);
}

/** Build all interactive presets showcasing Web, DB (AQL), Warehouse (AQL), and ML live editing. */
export function buildPresets(defaultUiSrc, defaultBackendSrc, defaultModelSrc = "") {
  return pgCoreCall("build_presets", { ui: defaultUiSrc, backend: defaultBackendSrc, ml: defaultModelSrc }, 262144).presets;
}

/** Wire up the code editor textarea, syntax highlight overlay, line gutter, and hotkeys. */
export function createCodeEditor({ doc, textarea, highlightEl, highlightCodeEl, gutterEl, readOnly = false, getContext = null, onInput = null, onRun, onChange }) {
  let lang = "aln";
  let timer = null;
  let isReadOnly = Boolean(readOnly);
  const applyRo = () => {
    textarea.readOnly = isReadOnly;
    textarea.setAttribute?.("aria-readonly", isReadOnly ? "true" : "false");
  };
  applyRo();
  const cancelPending = () => { if (timer !== null) { clearTimeout(timer); timer = null; } };
  const scheduleChange = () => {
    if (isReadOnly) return;
    cancelPending();
    const snapVal = textarea.value;
    const snapCtx = getContext?.();
    timer = setTimeout(() => { timer = null; onChange?.(snapVal, snapCtx); }, 350);
  };
  const render = () => {
    const val = textarea.value;
    highlightInto(doc, highlightCodeEl, val, lang);
    const lines = val.split("\n").length;
    let nums = "";
    for (let i = 1; i <= lines; i++) nums += `${i}\n`;
    gutterEl.textContent = nums;
  };
  const syncScroll = () => {
    highlightEl.scrollTop = gutterEl.scrollTop = textarea.scrollTop;
    highlightEl.scrollLeft = textarea.scrollLeft;
  };
  textarea.addEventListener("scroll", syncScroll);
  textarea.addEventListener("input", () => {
    render();
    if (!isReadOnly) onInput?.(textarea.value, getContext?.());
    scheduleChange();
  });
  textarea.addEventListener("keydown", (ev) => {
    if ((ev.ctrlKey || ev.metaKey) && ev.key === "Enter") {
      ev.preventDefault(); cancelPending(); onRun?.(textarea.value);
    } else if (ev.key === "Tab" && !isReadOnly) {
      ev.preventDefault();
      const s = textarea.selectionStart;
      textarea.value = textarea.value.slice(0, s) + "  " + textarea.value.slice(textarea.selectionEnd);
      textarea.selectionStart = textarea.selectionEnd = s + 2;
      render(); onInput?.(textarea.value, getContext?.()); scheduleChange();
    }
  });
  return {
    setValue(text, newLang = lang) { cancelPending(); lang = newLang; textarea.value = text; render(); syncScroll(); },
    setReadOnly(flag) { isReadOnly = Boolean(flag); if (isReadOnly) cancelPending(); applyRo(); },
    cancelPending,
    getValue: () => textarea.value,
  };
}
