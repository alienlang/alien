// examples/alienpic/playground/web/playground_os_ui.mjs
// Thin zero-innerHTML DOM renderer for AlienOS Chrome, Terminal & 5-Tab Kernel Inspector
// backed by Pure-Alien pg_os_ui_core.aln view-models (Profile B CSP compliant).

import { buildTree, pgCoreCall } from "./playground_core_bridge.mjs";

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
  const chrome = pgCoreCall("os_ui_static", { framedReadOnly: Boolean(framedReadOnly) });
  const trees = (kids, onAct) => (kids || []).map((n) => buildTree(doc, n, onAct));
  const onInspTab = (n) => { activeInspTab = n.arg; syncInspTabs(); renderInspector(lastSnapshot); };
  const inspTabs = trees(chrome.inspTabs, onInspTab), modeBtns = trees(chrome.wsModes, (n) => setWorkspaceMode(n.arg));
  let activeInspTab = "domains", workspaceMode = "playground", focusedDomain = null, lastSnapshot = null, histIdx = 0;
  const cmdHistory = [];

  function appendTerminalLine(cmd, out, isErr = false) {
    if (!termOut) return;
    const tr = pgCoreCall("os_ui_term_entry", { cmd: `${cmd || ""}`, text: `${out || ""}`, isErr: Boolean(isErr) });
    termOut.appendChild(buildTree(doc, tr.tree || { tag: "div" }));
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
    const model = pgCoreCall("os_ui_health", { snap, idle }), onFocus = (n) => {
      focusedDomain = n.arg; activeInspTab = "domains"; syncInspTabs();
      if (workspaceMode === "playground") setWorkspaceMode("split"); else renderInspector(lastSnapshot);
    };
    healthStrip.replaceChildren(...(model.pills || []).map((p) => buildTree(doc, p, onFocus)));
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

  async function onInspAct(n, btn) {
    if (n.act !== "restore") return handleAction(n.act, n.arg, btn);
    await runLogged("init: restore-defaults", () => onRestoreDefaults?.(), () => "Default capabilities restored.");
    refresh();
  }
  function renderInspector(snap) {
    if (!inspBody || !snap) return;
    const req = { tab: activeInspTab, snap, focused: focusedDomain || "", framedReadOnly: Boolean(framedReadOnly) };
    const { tree = { tag: "div" } } = pgCoreCall("os_ui_inspector", req, 262144);
    inspBody.replaceChildren(buildTree(doc, tree, onInspAct));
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

  $("pg-os-insp-tabs")?.append(...inspTabs);
  $("pg-ws-toggle")?.append(...modeBtns);
  $("pg-os-scenarios")?.append(...trees(chrome.scenarios, (n) => runCmdText(n.arg)), ...[rebootBtn].filter(Boolean));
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
