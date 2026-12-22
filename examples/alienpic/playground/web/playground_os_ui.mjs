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
export function formatRightsMask(mask) {
  return pgCoreCall("os_format_rights", { mask: Number(mask || 0) }).text;
}

export function createAlienOsUi({
  doc, osHost, framedReadOnly = false,
  onWorkspaceMode = null, onOpenVfsFile = null, onCrashDomain = null,
  onRevokeObj = null, onRevokeSlot = null, onRestoreDefaults = null,
  onRebootOs = null, onShellCommand = null,
} = {}) {
  const healthStrip = doc.getElementById("pg-os-health-strip");
  const tickBadge = doc.getElementById("pg-os-tick-badge");
  const termOut = doc.getElementById("pg-os-term-out");
  const termInput = doc.getElementById("pg-os-term-input");
  const termRunBtn = doc.getElementById("pg-os-term-run");
  const inspBody = doc.getElementById("pg-os-insp-body");
  const inspTabs = Array.from(doc.querySelectorAll(".pg-os-insp-tab"));
  const modeBtns = Array.from(doc.querySelectorAll(".pg-ws-mode-btn"));
  const scenarioBtns = Array.from(doc.querySelectorAll(".pg-os-scenario-btn"));
  const rebootBtn = doc.getElementById("pg-os-reboot-btn");

  let activeInspTab = "domains", workspaceMode = "playground", focusedDomain = null, lastSnapshot = null;
  const cmdHistory = [];
  let histIdx = 0;

  function appendTerminalLine(cmd, out, isErr = false) {
    if (!termOut) return;
    const entry = mk(doc, "div", "pg-os-term-entry");
    if (cmd) entry.appendChild(mk(doc, "div", "pg-os-term-cmd", `alien-os> ${cmd}`));
    const text = String(out || "");
    const { cls } = pgCoreCall("os_ui_term_class", { text, isErr: Boolean(isErr) });
    entry.appendChild(mk(doc, "pre", cls || "pg-os-term-out", text));
    termOut.appendChild(entry);
    while (termOut.children.length > 80) termOut.removeChild(termOut.firstChild);
    termOut.scrollTop = termOut.scrollHeight;
  }

  const syncInspTabs = () => {
    for (const b of inspTabs) {
      const on = b.dataset.osTab === activeInspTab;
      b.classList.toggle("pg-tab-active", on);
      b.setAttribute("aria-selected", on ? "true" : "false");
    }
  };

  function setWorkspaceMode(mode) {
    workspaceMode = (mode === "split" || mode === "os") ? mode : "playground";
    const root = doc.getElementById("pg-root") || doc.body;
    if (root) root.dataset.osMode = workspaceMode;
    for (const b of modeBtns) {
      const on = b.dataset.wsMode === workspaceMode;
      b.classList.toggle("pg-ws-active", on);
      b.setAttribute("aria-pressed", on ? "true" : "false");
    }
    onWorkspaceMode?.(workspaceMode);
    if (workspaceMode !== "playground") refresh();
  }

  function renderHealthStrip(snap) {
    if (!healthStrip || !snap) return;
    const idle = {
      alienai: Boolean(osHost?.isDomainLazyIdle?.("alienai")),
      aliendw: Boolean(osHost?.isDomainLazyIdle?.("aliendw")),
      alienml: Boolean(osHost?.isDomainLazyIdle?.("alienml")),
    };
    const model = pgCoreCall("os_ui_health", { snap, idle });
    const frag = doc.createDocumentFragment();
    for (const p of model.pills || []) {
      const btn = mk(doc, "button", p.cls);
      btn.type = "button"; btn.title = p.title;
      btn.appendChild(mk(doc, "span", "pg-os-pill-dot", p.dot));
      btn.appendChild(mk(doc, "span", "pg-os-pill-name", p.short));
      btn.appendChild(mk(doc, "span", "pg-os-pill-gen", p.gen));
      btn.addEventListener("click", () => {
        focusedDomain = p.dom; activeInspTab = "domains"; syncInspTabs();
        if (workspaceMode === "playground") setWorkspaceMode("split");
        else renderInspector(lastSnapshot);
      });
      frag.appendChild(btn);
    }
    healthStrip.replaceChildren(frag);
    if (tickBadge) tickBadge.textContent = model.badge;
  }

  async function handleAction(act, arg, btn) {
    if (act === "open_vfs" && onOpenVfsFile) { onOpenVfsFile(arg); return; }
    if (act === "cat_vfs") {
      try { const r = await onShellCommand?.(`cat ${arg}`); appendTerminalLine(`cat ${arg}`, r?.output || r?.error || "", !r?.ok); }
      catch (e) { appendTerminalLine(`cat ${arg}`, String(e?.message || e), true); }
      return;
    }
    if (act === "crash") btn.disabled = true;
    try {
      if (act === "crash") {
        const r = await onCrashDomain?.(arg);
        appendTerminalLine(`crash ${arg}`, r?.message || `Domain ${arg} crashed and respawned (gen=${r?.newGen ?? "?"})`, !r?.ok);
      } else if (act === "revoke_obj") {
        const r = await onRevokeObj?.(arg);
        appendTerminalLine(`revoke-obj ${arg}`, r?.message || r?.output || `Revoked ${arg}`, !r?.ok);
      } else if (act === "revoke_slot") {
        const r = await onRevokeSlot?.(arg);
        appendTerminalLine(`revoke-slot ${arg}`, r?.message || r?.output || `Revoked ${arg}`, !r?.ok);
      }
    } catch (e) {
      appendTerminalLine(`${act} ${arg}`, String(e?.message || e), true);
    } finally {
      if (act === "crash") btn.disabled = framedReadOnly;
      refresh();
    }
  }

  function renderInspector(snap) {
    if (!inspBody || !snap) return;
    const { blocks = [] } = pgCoreCall("os_ui_inspector", {
      tab: activeInspTab, snap, focused: focusedDomain || "", framedReadOnly: Boolean(framedReadOnly),
    }, 262144);
    const wrap = mk(doc, "div", "pg-os-tab-wrap");
    for (const blk of blocks) {
      if (blk.kind === "title") {
        wrap.appendChild(mk(doc, "div", blk.cls, blk.text));
      } else if (blk.kind === "subbar") {
        const bar = mk(doc, "div", "pg-os-subbar");
        bar.appendChild(mk(doc, "span", "pg-os-subbar-title", blk.title));
        const btn = mk(doc, "button", "pg-btn pg-btn-sm pg-btn-primary", blk.btnText);
        btn.type = "button"; btn.disabled = Boolean(blk.disabled);
        btn.addEventListener("click", async () => {
          try { const r = await onRestoreDefaults?.(); appendTerminalLine("init: restore-defaults", r?.message || "Default capabilities restored.", !r?.ok); }
          catch (e) { appendTerminalLine("init: restore-defaults", String(e?.message || e), true); }
          refresh();
        });
        bar.appendChild(btn);
        wrap.appendChild(bar);
      } else if (blk.kind === "table") {
        const tbl = mk(doc, "table", "pg-os-table"), thead = mk(doc, "thead"), htr = mk(doc, "tr");
        for (const h of blk.headers || []) htr.appendChild(mk(doc, "th", "", h));
        thead.appendChild(htr); tbl.appendChild(thead);
        const tbody = mk(doc, "tbody");
        for (const row of blk.rows || []) {
          const tr = mk(doc, "tr", row.cls || "");
          for (const cell of row.cells || []) {
            if (cell.kind === "text") tr.appendChild(mk(doc, "td", cell.cls || "", cell.text));
            else if (cell.kind === "badge") { const td = mk(doc, "td"); td.appendChild(mk(doc, "span", cell.cls, cell.text)); tr.appendChild(td); }
            else if (cell.kind === "muted") { const td = mk(doc, "td"); td.appendChild(mk(doc, "span", "pg-os-muted", cell.text)); tr.appendChild(td); }
            else if (cell.kind === "btn") {
              const td = mk(doc, "td"), btn = mk(doc, "button", cell.cls, cell.text);
              btn.type = "button"; btn.disabled = Boolean(cell.disabled);
              btn.addEventListener("click", () => handleAction(cell.act, cell.arg, btn));
              td.appendChild(btn); tr.appendChild(td);
            }
          }
          tbody.appendChild(tr);
        }
        tbl.appendChild(tbody); wrap.appendChild(tbl);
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
    lastSnapshot = snap;
    renderHealthStrip(snap);
    if (workspaceMode !== "playground") renderInspector(snap);
  }

  async function runCmdText(raw) {
    const cmd = String(raw || "").trim();
    if (!cmd) return;
    cmdHistory.push(cmd); histIdx = cmdHistory.length;
    try { const r = await onShellCommand?.(cmd); appendTerminalLine(cmd, r?.output || r?.error || "(ok)", !r?.ok); }
    catch (e) { appendTerminalLine(cmd, String(e?.message || e), true); }
    refresh();
  }

  for (const b of modeBtns) b.addEventListener("click", () => setWorkspaceMode(b.dataset.wsMode));
  for (const b of inspTabs) b.addEventListener("click", () => { activeInspTab = b.dataset.osTab || "domains"; syncInspTabs(); renderInspector(lastSnapshot); });
  for (const b of scenarioBtns) {
    if (framedReadOnly && b.dataset.mutating === "true") { b.disabled = true; b.title = "Disabled in framed read-only preview"; }
    b.addEventListener("click", () => runCmdText(b.dataset.osCmd || ""));
  }
  if (termRunBtn && termInput) {
    termRunBtn.addEventListener("click", () => { const v = termInput.value; termInput.value = ""; runCmdText(v); });
    termInput.addEventListener("keydown", (ev) => {
      if (ev.key === "Enter") { ev.preventDefault(); const v = termInput.value; termInput.value = ""; runCmdText(v); }
      else if (ev.key === "ArrowUp" && cmdHistory.length > 0) { ev.preventDefault(); histIdx = Math.max(0, histIdx - 1); termInput.value = cmdHistory[histIdx] || ""; }
      else if (ev.key === "ArrowDown" && cmdHistory.length > 0) { ev.preventDefault(); histIdx = Math.min(cmdHistory.length, histIdx + 1); termInput.value = histIdx < cmdHistory.length ? cmdHistory[histIdx] : ""; }
    });
  }
  if (rebootBtn) {
    rebootBtn.disabled = framedReadOnly;
    rebootBtn.addEventListener("click", async () => {
      try { const r = await onRebootOs?.(); appendTerminalLine("reboot", r?.message || "AlienOS rebooted cleanly.", !r?.ok); }
      catch (e) { appendTerminalLine("reboot", String(e?.message || e), true); }
      refresh();
    });
  }

  return { refresh, setWorkspaceMode, getWorkspaceMode: () => workspaceMode, appendTerminalLine, runCmdText };
}
