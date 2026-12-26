// examples/alienpic/playground/web/playground_os_ui.mjs
// Thin zero-innerHTML AlienOS Chrome, Terminal & 5-Tab Kernel Inspector over Pure-Alien pg_os_ui_core.aln (CSP).

import { applyUi, buildTree, pgCoreCall, pgRunScript } from "./playground_core_bridge.mjs";

/** Format an 8-bit AlienOS rights mask (Pure-Alien pg_os_core). */
export function formatRightsMask(mask) { return pgCoreCall("os_format_rights", { mask: Number(mask || 0) }).text; }

export function createAlienOsUi({
  doc, osHost, framedReadOnly = false,
  onWorkspaceMode = null, onOpenVfsFile = null, onCrashDomain = null,
  onRevokeObj = null, onRevokeSlot = null, onRestoreDefaults = null,
  onRebootOs = null, onShellCommand = null,
} = {}) {
  const $ = (id) => doc.getElementById(id), ro = Boolean(framedReadOnly), cmdHistory = [];
  const termOut = $("pg-os-term-out"), termInput = $("pg-os-term-input"), termRunBtn = $("pg-os-term-run");
  let st = {}, snap = null, histIdx = 0; // st: the Pure-Alien chrome state {tab, mode, focus}

  /** Reduce one chrome event in Pure Alien ("os_ui_ev"): adopt the next state and patch what changed. */
  function ev(type, arg = "") {
    const idle = Object.fromEntries(["alienai", "aliendw", "alienml"].map((d) => [d, Boolean(osHost?.isDomainLazyIdle?.(d))]));
    const r = pgCoreCall("os_ui_ev", { type, arg, st, snap, idle, ro }, 262144);
    if (r?.ok) { st = r.st; applyUi(doc, r.ops, onAct); } // a failed core call keeps the last chrome state
  }
  const acts = { __proto__: null, tab: (n) => ev("tab", n.arg), mode: (n) => setWorkspaceMode(n.arg), run: (n) => runCmdText(n.arg),
    focus: (n) => { ev("focus", n.arg); if (st.mode === "playground") setWorkspaceMode("split"); } };
  const onAct = (n, btn) => (acts[n.act] ? acts[n.act](n) : runAct(n.act, n.arg, btn));
  function setWorkspaceMode(mode) {
    ev("mode", mode); onWorkspaceMode?.(st.mode);
    if (st.mode !== "playground") refresh();
  }
  function refresh(snapOverride = null) {
    const next = snapOverride || osHost?.getSnapshot?.() || null;
    if (next) { snap = next; ev("refresh"); }
  }

  function appendTerminalLine(cmd, out, isErr = false) {
    if (!termOut) return;
    const tr = pgCoreCall("os_ui_term_entry", { cmd: `${cmd || ""}`, text: `${out || ""}`, isErr: Boolean(isErr) });
    termOut.appendChild(buildTree(doc, tr.tree || { tag: "div" }));
    while (termOut.children.length > 80) termOut.removeChild(termOut.firstChild);
    termOut.scrollTop = termOut.scrollHeight;
  }

  /** Run a Pure-Alien "os_ui_act" operator action: terminal-log its message/output/error, then refresh. */
  async function runAct(act, arg = "", btn = null) {
    const calls = { crash: onCrashDomain, revokeObj: onRevokeObj, revokeSlot: onRevokeSlot, restore: onRestoreDefaults,
      reboot: onRebootOs, shell: onShellCommand };
    let ok = false;
    try {
      const r = await pgRunScript("app_script", "os_ui_act", { act, arg }, {
        open: (p) => onOpenVfsFile?.(p), refresh: () => refresh(), term: (l, t, e) => appendTerminalLine(l, t, e),
        btn: (on) => { if (btn) btn.disabled = on || ro; },
        call: async (kind, ...a) => {
          try { return { r: (await calls[kind]?.(...a)) ?? null }; }
          catch (e) { return { thrown: String(e?.message || e) }; }
        },
      });
      if (r.scriptFailed) appendTerminalLine(act, r.error, true); else ok = true;
    } finally { // a failed continuation never skips the button restore or the UI refresh
      if (btn && act === "crash") btn.disabled = ro;
      if (!ok && act !== "open_vfs") refresh();
    }
  }
  async function runCmdText(raw) {
    const cmd = String(raw || "").trim(); if (!cmd) return;
    cmdHistory.push(cmd); histIdx = cmdHistory.length;
    await runAct("shell", cmd);
  }

  applyUi(doc, pgCoreCall("os_ui_static", { framedReadOnly: ro }).ops, onAct);
  $("pg-os-reboot-btn")?.addEventListener("click", () => runAct("reboot"));
  if (termRunBtn && termInput) {
    const submit = () => { const v = termInput.value; termInput.value = ""; runCmdText(v); };
    termRunBtn.addEventListener("click", submit);
    termInput.addEventListener("keydown", (ev) => {
      if (ev.key === "Enter") { ev.preventDefault(); submit(); }
      else if (ev.key === "ArrowUp" && cmdHistory.length) { ev.preventDefault(); histIdx = Math.max(0, histIdx - 1); termInput.value = cmdHistory[histIdx] || ""; }
      else if (ev.key === "ArrowDown" && cmdHistory.length) { ev.preventDefault(); histIdx = Math.min(cmdHistory.length, histIdx + 1); termInput.value = histIdx < cmdHistory.length ? cmdHistory[histIdx] : ""; }
    });
  }
  return { refresh, setWorkspaceMode, appendTerminalLine, runCmdText };
}
