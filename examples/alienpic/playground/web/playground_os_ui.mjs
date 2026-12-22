// examples/alienpic/playground/web/playground_os_ui.mjs
// Thin zero-innerHTML DOM renderer for AlienOS Chrome, Terminal & 5-Tab Kernel Inspector
// backed by Pure-Alien pg_os_ui_core.aln view-models (Profile B CSP compliant).

import { pgCoreCall } from "./playground_core_bridge.mjs";

const mk = (doc, tag, cls = "", text = null) => {
  const el = doc.createElement(tag);
  if (cls) el.className = cls;
  if (text !== null) el.textContent = String(text);
  return el;
};

/** Format 8-bit AlienOS rights mask via Pure-Alien pg_os_core.aln. */
export function formatRightsMask(mask) { return pgCoreCall("os_format_rights", { mask: Number(mask || 0) }).text; }

export function createAlienOsUi({
  doc, osHost, framedReadOnly = false,
  onWorkspaceMode = null, onOpenVfsFile = null, onCrashDomain = null,
  onRevokeObj = null, onRevokeSlot = null, onRestoreDefaults = null,
  onRebootOs = null, onShellCommand = null,
} = {}) {
  const $ = (id) => doc.getElementById(id);
  const healthStrip = $("pg-os-health-strip"), tickBadge = $("pg-os-tick-badge");
  const termOut = $("pg-os-term-out"), termInput = $("pg-os-term-input"), termRunBtn = $("pg-os-term-run");
  const inspBody = $("pg-os-insp-body"), rebootBtn = $("pg-os-reboot-btn");
  const inspTabs = Array.from(doc.querySelectorAll(".pg-os-insp-tab"));
  const modeBtns = Array.from(doc.querySelectorAll(".pg-ws-mode-btn"));
  let activeInspTab = "domains", workspaceMode = "playground", focusedDomain = null, lastSnapshot = null, histIdx = 0;
  const cmdHistory = [];

  function appendTerminalLine(cmd, out, isErr = false) {
    if (!termOut) return;
    const entry = mk(doc, "div", "pg-os-term-entry"), text = String(out || "");
    if (cmd) entry.appendChild(mk(doc, "div", "pg-os-term-cmd", `alien-os> ${cmd}`));
    entry.appendChild(mk(doc, "pre", pgCoreCall("os_ui_term_class", { text, isErr: Boolean(isErr) }).cls || "pg-os-term-out", text));
    termOut.appendChild(entry);
    while (termOut.children.length > 80) termOut.removeChild(termOut.firstChild);
    termOut.scrollTop = termOut.scrollHeight;
  }

  const syncInspTabs = () => inspTabs.forEach((b) => { const on = b.dataset.osTab === activeInspTab; b.classList.toggle("pg-tab-active", on); b.setAttribute("aria-selected", on ? "true" : "false"); });

  function setWorkspaceMode(mode) {
    workspaceMode = (mode === "split" || mode === "os") ? mode : "playground";
    const root = $("pg-root") || doc.body;
    if (root) root.dataset.osMode = workspaceMode;
    modeBtns.forEach((b) => { const on = b.dataset.wsMode === workspaceMode; b.classList.toggle("pg-ws-active", on); b.setAttribute("aria-pressed", on ? "true" : "false"); });
    onWorkspaceMode?.(workspaceMode);
    if (workspaceMode !== "playground") refresh();
  }

  function renderHealthStrip(snap) {
    if (!healthStrip || !snap) return;
    const idle = { alienai: Boolean(osHost?.isDomainLazyIdle?.("alienai")), aliendw: Boolean(osHost?.isDomainLazyIdle?.("aliendw")), alienml: Boolean(osHost?.isDomainLazyIdle?.("alienml")) };
    const model = pgCoreCall("os_ui_health", { snap, idle }), frag = doc.createDocumentFragment();
    for (const p of model.pills || []) {
      const btn = mk(doc, "button", p.cls); btn.type = "button"; btn.title = p.title;
      btn.append(mk(doc, "span", "pg-os-pill-dot", p.dot), mk(doc, "span", "pg-os-pill-name", p.short), mk(doc, "span", "pg-os-pill-gen", p.gen));
      btn.addEventListener("click", () => {
        focusedDomain = p.dom; activeInspTab = "domains"; syncInspTabs();
        if (workspaceMode === "playground") setWorkspaceMode("split"); else renderInspector(lastSnapshot);
      });
      frag.appendChild(btn);
    }
    healthStrip.replaceChildren(frag);
    if (tickBadge) tickBadge.textContent = model.badge;
  }

  async function runLogged(label, fn, fallback) {
    try { const r = await fn(); appendTerminalLine(label, r?.message || r?.output || r?.error || fallback(r), !r?.ok); }
    catch (e) { appendTerminalLine(label, String(e?.message || e), true); }
  }

  async function handleAction(act, arg, btn) {
    if (act === "open_vfs") { onOpenVfsFile?.(arg); return; }
    if (act === "cat_vfs") { await runLogged(`cat ${arg}`, () => onShellCommand?.(`cat ${arg}`), () => ""); return; }
    if (act === "crash") btn.disabled = true;
    const acts = {
      crash: [`crash ${arg}`, () => onCrashDomain?.(arg), (r) => `Domain ${arg} crashed and respawned (gen=${r?.newGen ?? "?"})`],
      revoke_obj: [`revoke-obj ${arg}`, () => onRevokeObj?.(arg), () => `Revoked ${arg}`],
      revoke_slot: [`revoke-slot ${arg}`, () => onRevokeSlot?.(arg), () => `Revoked ${arg}`],
    };
    try { if (acts[act]) await runLogged(...acts[act]); }
    finally { if (act === "crash") btn.disabled = framedReadOnly; refresh(); }
  }

  function renderInspector(snap) {
    if (!inspBody || !snap) return;
    const { blocks = [] } = pgCoreCall("os_ui_inspector", { tab: activeInspTab, snap, focused: focusedDomain || "", framedReadOnly: Boolean(framedReadOnly) }, 262144);
    const wrap = mk(doc, "div", "pg-os-tab-wrap");
    for (const blk of blocks) {
      if (blk.kind === "title") wrap.appendChild(mk(doc, "div", blk.cls, blk.text));
      else if (blk.kind === "subbar") {
        const bar = mk(doc, "div", "pg-os-subbar"), btn = mk(doc, "button", "pg-btn pg-btn-sm pg-btn-primary", blk.btnText);
        btn.type = "button"; btn.disabled = Boolean(blk.disabled);
        btn.addEventListener("click", async () => { await runLogged("init: restore-defaults", () => onRestoreDefaults?.(), () => "Default capabilities restored."); refresh(); });
        bar.append(mk(doc, "span", "pg-os-subbar-title", blk.title), btn); wrap.appendChild(bar);
      } else if (blk.kind === "table") {
        const tbl = mk(doc, "table", "pg-os-table"), thead = mk(doc, "thead"), htr = mk(doc, "tr"), tbody = mk(doc, "tbody");
        for (const h of blk.headers || []) htr.appendChild(mk(doc, "th", "", h));
        thead.appendChild(htr);
        for (const row of blk.rows || []) {
          const tr = mk(doc, "tr", row.cls || "");
          for (const cell of row.cells || []) {
            if (cell.kind === "text") tr.appendChild(mk(doc, "td", cell.cls || "", cell.text));
            else if (cell.kind === "badge" || cell.kind === "muted") { const td = mk(doc, "td"); td.appendChild(mk(doc, "span", cell.kind === "badge" ? cell.cls : "pg-os-muted", cell.text)); tr.appendChild(td); }
            else if (cell.kind === "btn") {
              const td = mk(doc, "td"), btn = mk(doc, "button", cell.cls, cell.text);
              btn.type = "button"; btn.disabled = Boolean(cell.disabled);
              btn.addEventListener("click", () => handleAction(cell.act, cell.arg, btn));
              td.appendChild(btn); tr.appendChild(td);
            }
          }
          tbody.appendChild(tr);
        }
        tbl.append(thead, tbody); wrap.appendChild(tbl);
      } else if (blk.kind === "list") {
        const ul = mk(doc, "ul", "pg-os-list");
        for (const it of blk.items || []) ul.appendChild(mk(doc, "li", it.cls || "", it.text));
        wrap.appendChild(ul);
      }
    }
    inspBody.replaceChildren(wrap);
  }

  function refresh(snapOverride = null) {
    const snap = snapOverride || osHost?.getSnapshot?.() || null;
    if (!snap) return;
    lastSnapshot = snap; renderHealthStrip(snap);
    if (workspaceMode !== "playground") renderInspector(snap);
  }

  async function runCmdText(raw) {
    const cmd = String(raw || "").trim(); if (!cmd) return;
    cmdHistory.push(cmd); histIdx = cmdHistory.length;
    await runLogged(cmd, () => onShellCommand?.(cmd), () => "(ok)");
    refresh();
  }

  modeBtns.forEach((b) => b.addEventListener("click", () => setWorkspaceMode(b.dataset.wsMode)));
  inspTabs.forEach((b) => b.addEventListener("click", () => { activeInspTab = b.dataset.osTab || "domains"; syncInspTabs(); renderInspector(lastSnapshot); }));
  for (const b of doc.querySelectorAll(".pg-os-scenario-btn")) {
    if (framedReadOnly && b.dataset.mutating === "true") { b.disabled = true; b.title = "Disabled in framed read-only preview"; }
    b.addEventListener("click", () => runCmdText(b.dataset.osCmd || ""));
  }
  if (termRunBtn && termInput) {
    const submit = () => { const v = termInput.value; termInput.value = ""; runCmdText(v); };
    termRunBtn.addEventListener("click", submit);
    termInput.addEventListener("keydown", (ev) => {
      if (ev.key === "Enter") { ev.preventDefault(); submit(); }
      else if (ev.key === "ArrowUp" && cmdHistory.length) { ev.preventDefault(); histIdx = Math.max(0, histIdx - 1); termInput.value = cmdHistory[histIdx] || ""; }
      else if (ev.key === "ArrowDown" && cmdHistory.length) { ev.preventDefault(); histIdx = Math.min(cmdHistory.length, histIdx + 1); termInput.value = histIdx < cmdHistory.length ? cmdHistory[histIdx] : ""; }
    });
  }
  if (rebootBtn) {
    rebootBtn.disabled = framedReadOnly;
    rebootBtn.addEventListener("click", async () => { await runLogged("reboot", () => onRebootOs?.(), () => "AlienOS rebooted cleanly."); refresh(); });
  }
  return { refresh, setWorkspaceMode, getWorkspaceMode: () => workspaceMode, appendTerminalLine, runCmdText };
}
