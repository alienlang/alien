// examples/alienpic/playground/web/playground_os_ui.mjs
// Pure-DOM, zero-innerHTML AlienOS System Chrome, Domain Health Strip, Interactive Terminal,
// and 5-tab Kernel Inspector (Domains, Caps & Objects, Linear Frames, VFS, Audit).
// Strictly CSP Profile B compliant (zero inline styles/scripts, zero innerHTML/outerHTML/insertAdjacentHTML).

function mk(doc, tag, cls = "", text = null) {
  const el = doc.createElement(tag);
  if (cls) el.className = cls;
  if (text !== null) el.textContent = String(text);
  return el;
}

const RIGHTS_BITS = [
  [1, "R"], [2, "W"], [4, "X"], [8, "S"],
  [16, "V"], [32, "G"], [64, "K"], [128, "I"],
];

export function formatRightsMask(mask) {
  const m = Number(mask || 0);
  const s = RIGHTS_BITS.map(([b, ch]) => ((m & b) ? ch : "-")).join("");
  return `${s} (${m})`;
}

const DOMAIN_PILL_ORDER = [
  { dom: "aliendb", short: "db", label: "AlienDB OLTP" },
  { dom: "aliendw", short: "dw", label: "AlienDW OLAP" },
  { dom: "alienml", short: "ml", label: "Alien-ML" },
  { dom: "alienai", short: "ai", label: "AlienAI LLM" },
  { dom: "alienpic-ui", short: "ui", label: "AlienPic UI" },
];

const CRASHABLE_DOMAINS = new Set(["aliendb", "aliendw", "alienml", "alienai", "alienpic-ui"]);

/**
 * Mount the AlienOS System Top Bar widgets (tick badge, live domain pills, workspace switcher)
 * and the interactive AlienOS Terminal + 5-tab Kernel Inspector panel.
 */
export function createAlienOsUi({
  doc,
  osHost,
  framedReadOnly = false,
  onWorkspaceMode = null,
  onOpenVfsFile = null,
  onCrashDomain = null,
  onRevokeObj = null,
  onRevokeSlot = null,
  onRestoreDefaults = null,
  onRebootOs = null,
  onShellCommand = null,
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

  let activeInspTab = "domains";
  let workspaceMode = "playground"; // "playground" | "split" | "os"
  let focusedDomain = null;
  let lastSnapshot = null;
  const cmdHistory = [];
  let histIdx = 0;

  function appendTerminalLine(cmd, out, isErr = false) {
    if (!termOut) return;
    const entry = mk(doc, "div", "pg-os-term-entry");
    if (cmd) {
      entry.appendChild(mk(doc, "div", "pg-os-term-cmd", `alien-os> ${cmd}`));
    }
    const text = String(out || "");
    const errFlag = isErr || /\b(ERR_|TRAP|DENIED|REJECT|REFUSED)\b/.test(text);
    const okFlag = !errFlag && /\b(OK|PASS|booted|restarted|GRANT|REVOKE|RESTORE|MOVE)\b/.test(text);
    const cls = errFlag ? "pg-os-term-err" : (okFlag ? "pg-os-term-ok" : "pg-os-term-out");
    entry.appendChild(mk(doc, "pre", cls, text));
    termOut.appendChild(entry);
    while (termOut.children.length > 80) termOut.removeChild(termOut.firstChild);
    termOut.scrollTop = termOut.scrollHeight;
  }

  function setWorkspaceMode(mode) {
    const m = (mode === "split" || mode === "os") ? mode : "playground";
    workspaceMode = m;
    const root = doc.getElementById("pg-root") || doc.body;
    if (root) root.dataset.osMode = m;
    for (const b of modeBtns) {
      const on = b.dataset.wsMode === m;
      b.classList.toggle("pg-ws-active", on);
      b.setAttribute("aria-pressed", on ? "true" : "false");
    }
    onWorkspaceMode?.(m);
    if (m !== "playground") refresh();
  }

  function renderHealthStrip(snap) {
    if (!healthStrip || !snap) return;
    const doms = snap.domains || {};
    const frag = doc.createDocumentFragment();
    for (const item of DOMAIN_PILL_ORDER) {
      const d = doms[item.dom];
      const st = d?.status || "running";
      const gen = d?.domain_gen ?? 1;
      const idleLazy = (item.dom === "alienai" || item.dom === "aliendw" || item.dom === "alienml") &&
        osHost?.isDomainLazyIdle?.(item.dom);
      const pillCls = st === "failed"
        ? "pg-os-pill pg-os-pill-err"
        : (st === "quiescing" || st === "recovering")
          ? "pg-os-pill pg-os-pill-warn"
          : idleLazy
            ? "pg-os-pill pg-os-pill-idle"
            : "pg-os-pill pg-os-pill-ok";
      const btn = mk(doc, "button", pillCls);
      btn.type = "button";
      btn.title = `${item.label} (dom:${item.dom}, status=${st}, gen=${gen}, restarts=${d?.restarts ?? 0})`;
      const dot = st === "failed" ? "!" : (st === "quiescing" || st === "recovering") ? "~" : idleLazy ? "o" : "*";
      btn.appendChild(mk(doc, "span", "pg-os-pill-dot", dot));
      btn.appendChild(mk(doc, "span", "pg-os-pill-name", item.short));
      btn.appendChild(mk(doc, "span", "pg-os-pill-gen", `g${gen}`));
      btn.addEventListener("click", () => {
        focusedDomain = item.dom;
        activeInspTab = "domains";
        syncInspTabs();
        if (workspaceMode === "playground") setWorkspaceMode("split");
        else renderInspector(lastSnapshot);
      });
      frag.appendChild(btn);
    }
    healthStrip.replaceChildren(frag);
    if (tickBadge) {
      const roTag = snap.framed_ro ? " · RO" : "";
      tickBadge.textContent = `AlienOS b${snap.boot_id ?? 1} · t=${snap.tick ?? 0}${roTag}`;
    }
  }

  function renderDomainsTab(snap) {
    const wrap = mk(doc, "div", "pg-os-tab-wrap");
    const tbl = mk(doc, "table", "pg-os-table");
    const thead = mk(doc, "thead");
    const htr = mk(doc, "tr");
    for (const h of ["Domain", "Role", "Status", "Gen", "Restarts", "Action"]) {
      htr.appendChild(mk(doc, "th", "", h));
    }
    thead.appendChild(htr);
    tbl.appendChild(thead);
    const tbody = mk(doc, "tbody");
    const doms = snap.domains || {};
    const names = Object.keys(doms).sort((a, b) => Number(doms[a]?.id || 0) - Number(doms[b]?.id || 0));
    for (const nm of names) {
      const d = doms[nm];
      const tr = mk(doc, "tr", nm === focusedDomain ? "pg-os-row-focus" : "");
      tr.appendChild(mk(doc, "td", "pg-os-mono", nm));
      tr.appendChild(mk(doc, "td", "", d.role || ""));
      const stCls = d.status === "running" ? "pg-os-badge-ok" : (d.status === "failed" ? "pg-os-badge-err" : "pg-os-badge-warn");
      const stTd = mk(doc, "td");
      stTd.appendChild(mk(doc, "span", `pg-os-badge ${stCls}`, d.status || "running"));
      tr.appendChild(stTd);
      tr.appendChild(mk(doc, "td", "pg-os-mono", `g${d.domain_gen ?? 1}`));
      tr.appendChild(mk(doc, "td", "pg-os-mono", String(d.restarts ?? 0)));
      const actTd = mk(doc, "td");
      if (CRASHABLE_DOMAINS.has(nm)) {
        const btn = mk(doc, "button", "pg-btn pg-btn-sm pg-btn-danger", "Crash & Respawn");
        btn.type = "button";
        btn.disabled = framedReadOnly;
        btn.addEventListener("click", async () => {
          btn.disabled = true;
          try {
            const res = await onCrashDomain?.(nm);
            appendTerminalLine(`crash ${nm}`, res?.message || `Domain ${nm} crashed and respawned (gen=${res?.newGen ?? "?"})`, !res?.ok);
          } catch (e) {
            appendTerminalLine(`crash ${nm}`, String(e?.message || e), true);
          } finally {
            btn.disabled = framedReadOnly;
            refresh();
          }
        });
        actTd.appendChild(btn);
      } else {
        actTd.appendChild(mk(doc, "span", "pg-os-muted", "protected"));
      }
      tr.appendChild(actTd);
      tbody.appendChild(tr);
    }
    tbl.appendChild(tbody);
    wrap.appendChild(tbl);
    return wrap;
  }

  function renderCapsTab(snap) {
    const wrap = mk(doc, "div", "pg-os-tab-wrap");
    const bar = mk(doc, "div", "pg-os-subbar");
    bar.appendChild(mk(doc, "span", "pg-os-subbar-title", "Authoritative ObjectTable (checked 52-bit monotonic epochs)"));
    const restoreBtn = mk(doc, "button", "pg-btn pg-btn-sm pg-btn-primary", "Restore Defaults (init)");
    restoreBtn.type = "button";
    restoreBtn.disabled = framedReadOnly;
    restoreBtn.addEventListener("click", async () => {
      try {
        const r = await onRestoreDefaults?.();
        appendTerminalLine("init: restore-defaults", r?.message || "Default capabilities restored.", !r?.ok);
      } catch (e) {
        appendTerminalLine("init: restore-defaults", String(e?.message || e), true);
      }
      refresh();
    });
    bar.appendChild(restoreBtn);
    wrap.appendChild(bar);

    const objTbl = mk(doc, "table", "pg-os-table");
    const oHead = mk(doc, "thead");
    const oHtr = mk(doc, "tr");
    for (const h of ["Object", "Kind", "Owner", "Epoch", "Revoked?", "Action"]) oHtr.appendChild(mk(doc, "th", "", h));
    oHead.appendChild(oHtr);
    objTbl.appendChild(oHead);
    const oBody = mk(doc, "tbody");
    const objs = snap.objects || {};
    for (const oid of Object.keys(objs).sort()) {
      const o = objs[oid];
      const tr = mk(doc, "tr");
      tr.appendChild(mk(doc, "td", "pg-os-mono", oid));
      tr.appendChild(mk(doc, "td", "", o.kind || ""));
      tr.appendChild(mk(doc, "td", "pg-os-mono", o.owner || ""));
      tr.appendChild(mk(doc, "td", "pg-os-mono", String(o.epoch ?? 1)));
      tr.appendChild(mk(doc, "td", "", o.revoked_by_op ? "YES" : "no"));
      const td = mk(doc, "td");
      const rbtn = mk(doc, "button", "pg-btn pg-btn-sm pg-btn-danger", "Revoke Obj");
      rbtn.type = "button";
      rbtn.disabled = framedReadOnly;
      rbtn.addEventListener("click", async () => {
        try {
          const r = await onRevokeObj?.(oid);
          appendTerminalLine(`revoke-obj ${oid}`, r?.message || r?.output || `Revoked ${oid}`, !r?.ok);
        } catch (e) {
          appendTerminalLine(`revoke-obj ${oid}`, String(e?.message || e), true);
        }
        refresh();
      });
      td.appendChild(rbtn);
      tr.appendChild(td);
      oBody.appendChild(tr);
    }
    objTbl.appendChild(oBody);
    wrap.appendChild(objTbl);

    wrap.appendChild(mk(doc, "div", "pg-os-subbar-title pg-os-mt", "Capability Slots (generation-bound & one-shot scoped)"));
    const capTbl = mk(doc, "table", "pg-os-table");
    const cHead = mk(doc, "thead");
    const cHtr = mk(doc, "tr");
    for (const h of ["Cap", "Owner", "Obj@Ep", "Rights", "Flags", "Status", "Action"]) cHtr.appendChild(mk(doc, "th", "", h));
    cHead.appendChild(cHtr);
    capTbl.appendChild(cHead);
    const cBody = mk(doc, "tbody");
    const caps = snap.caps || {};
    const doms = snap.domains || {};
    for (const cid of Object.keys(caps).sort()) {
      const c = caps[cid];
      const o = objs[c.obj_id];
      const d = doms[c.owner];
      const valid = !!(c.active && o && o.active && Number(c.obj_epoch) === Number(o.epoch) &&
        d && Number(c.owner_gen ?? 1) === Number(d.domain_gen ?? 1));
      const tr = mk(doc, "tr");
      tr.appendChild(mk(doc, "td", "pg-os-mono", cid));
      tr.appendChild(mk(doc, "td", "pg-os-mono", `${c.owner}@g${c.owner_gen ?? 1}`));
      tr.appendChild(mk(doc, "td", "pg-os-mono", `${c.obj_id}@${c.obj_epoch}`));
      tr.appendChild(mk(doc, "td", "pg-os-mono", formatRightsMask(c.rights)));
      const flagTxt = (Number(c.flags || 0) & 1) ? `ONESHOT${c.scope ? `:${String(c.scope).slice(0, 8)}` : ""}` : "durable";
      tr.appendChild(mk(doc, "td", "pg-os-mono", flagTxt));
      const stTd = mk(doc, "td");
      stTd.appendChild(mk(doc, "span", `pg-os-badge ${valid ? "pg-os-badge-ok" : "pg-os-badge-err"}`, valid ? "VALID" : "STALE/REVOKED"));
      tr.appendChild(stTd);
      const td = mk(doc, "td");
      if (valid) {
        const sbtn = mk(doc, "button", "pg-btn pg-btn-sm", "Revoke");
        sbtn.type = "button";
        sbtn.disabled = framedReadOnly;
        sbtn.addEventListener("click", async () => {
          try {
            const r = await onRevokeSlot?.(cid);
            appendTerminalLine(`revoke-slot ${cid}`, r?.message || r?.output || `Revoked ${cid}`, !r?.ok);
          } catch (e) {
            appendTerminalLine(`revoke-slot ${cid}`, String(e?.message || e), true);
          }
          refresh();
        });
        td.appendChild(sbtn);
      } else {
        td.appendChild(mk(doc, "span", "pg-os-muted", "--"));
      }
      tr.appendChild(td);
      cBody.appendChild(tr);
    }
    capTbl.appendChild(cBody);
    wrap.appendChild(capTbl);
    return wrap;
  }

  function renderFramesTab(snap) {
    const wrap = mk(doc, "div", "pg-os-tab-wrap");
    wrap.appendChild(mk(doc, "div", "pg-os-subbar-title", "Linear IPC Frames (transferable ArrayBuffer ownership + ERR_MOVED tombstones)"));
    const tbl = mk(doc, "table", "pg-os-table");
    const thead = mk(doc, "thead");
    const htr = mk(doc, "tr");
    for (const h of ["Frame", "Handle", "Owner", "State", "Bytes", "Tombstones", "Label"]) htr.appendChild(mk(doc, "th", "", h));
    thead.appendChild(htr);
    tbl.appendChild(thead);
    const tbody = mk(doc, "tbody");
    const frames = snap.frames || {};
    for (const fid of Object.keys(frames).sort()) {
      const f = frames[fid];
      const tr = mk(doc, "tr");
      tr.appendChild(mk(doc, "td", "pg-os-mono", fid));
      tr.appendChild(mk(doc, "td", "pg-os-mono", f.handle_id || `${fid}@${f.moves ?? 0}`));
      tr.appendChild(mk(doc, "td", "pg-os-mono", f.owner || ""));
      tr.appendChild(mk(doc, "td", "", f.state || ""));
      tr.appendChild(mk(doc, "td", "pg-os-mono", String(f.byte_len ?? 4096)));
      const ts = Array.isArray(f.tombstones) ? f.tombstones.join(", ") : "";
      tr.appendChild(mk(doc, "td", "pg-os-mono", ts || "--"));
      tr.appendChild(mk(doc, "td", "", f.label || ""));
      tbody.appendChild(tr);
    }
    tbl.appendChild(tbody);
    wrap.appendChild(tbl);

    const ipc = Array.isArray(snap.ipc) ? snap.ipc : [];
    wrap.appendChild(mk(doc, "div", "pg-os-subbar-title pg-os-mt", `Recent Zero-Copy Transfers (${ipc.length})`));
    const ul = mk(doc, "ul", "pg-os-list");
    for (const rec of ipc.slice().reverse()) {
      const line = `#${rec.seq ?? "?"} ${rec.src} -> ${rec.dst} [${rec.chan || "o_ipc"}] frame=${rec.frame} (${rec.bytes ?? 4096} B)`;
      ul.appendChild(mk(doc, "li", "pg-os-mono", line));
    }
    if (ipc.length === 0) ul.appendChild(mk(doc, "li", "pg-os-muted", "No linear transfers recorded yet."));
    wrap.appendChild(ul);
    return wrap;
  }

  function renderVfsTab(snap) {
    const wrap = mk(doc, "div", "pg-os-tab-wrap");
    if (snap.vfs_redacted) {
      wrap.appendChild(mk(doc, "div", "pg-os-term-err", "VFS listing redacted: shell lacks valid o_vfs READ (1) capability. Click Restore Defaults in Caps & Objects to recover."));
      return wrap;
    }
    const tbl = mk(doc, "table", "pg-os-table");
    const thead = mk(doc, "thead");
    const htr = mk(doc, "tr");
    for (const h of ["Path", "Rev", "Bytes", "Access", "Action"]) htr.appendChild(mk(doc, "th", "", h));
    thead.appendChild(htr);
    tbl.appendChild(thead);
    const tbody = mk(doc, "tbody");
    const files = Array.isArray(snap.vfs_files) ? snap.vfs_files : [];
    for (const f of files) {
      const tr = mk(doc, "tr");
      tr.appendChild(mk(doc, "td", "pg-os-mono", f.path));
      tr.appendChild(mk(doc, "td", "pg-os-mono", `r${f.rev ?? 1}`));
      tr.appendChild(mk(doc, "td", "pg-os-mono", String(f.bytes ?? 0)));
      tr.appendChild(mk(doc, "td", "", f.readonly ? "ro (immutable)" : "rw"));
      const td = mk(doc, "td");
      const btn = mk(doc, "button", "pg-btn pg-btn-sm", f.path.startsWith("/apps/alienpic/") ? "Open in IDE" : "Cat");
      btn.type = "button";
      btn.addEventListener("click", async () => {
        if (f.path.startsWith("/apps/alienpic/") && onOpenVfsFile) {
          onOpenVfsFile(f.path);
          return;
        }
        try {
          const r = await onShellCommand?.(`cat ${f.path}`);
          appendTerminalLine(`cat ${f.path}`, r?.output || r?.error || "", !r?.ok);
        } catch (e) {
          appendTerminalLine(`cat ${f.path}`, String(e?.message || e), true);
        }
      });
      td.appendChild(btn);
      tr.appendChild(td);
      tbody.appendChild(tr);
    }
    tbl.appendChild(tbody);
    wrap.appendChild(tbl);
    return wrap;
  }

  function renderAuditTab(snap) {
    const wrap = mk(doc, "div", "pg-os-tab-wrap");
    const aud = Array.isArray(snap.audit) ? snap.audit : [];
    const ul = mk(doc, "ul", "pg-os-list");
    for (const line of aud.slice().reverse()) {
      const cls = /\b(DENY|ERR_|TRAP|FAULT|REVOKE)\b/.test(line)
        ? "pg-os-mono pg-os-term-err"
        : /\b(SUPERVISOR|IPC MOVE|GRANT|CONSUME|BOOT)\b/.test(line)
          ? "pg-os-mono pg-os-term-ok"
          : "pg-os-mono";
      ul.appendChild(mk(doc, "li", cls, line));
    }
    if (aud.length === 0) ul.appendChild(mk(doc, "li", "pg-os-muted", "Audit log empty."));
    wrap.appendChild(ul);
    return wrap;
  }

  function renderInspector(snap) {
    if (!inspBody || !snap) return;
    let node;
    if (activeInspTab === "domains") node = renderDomainsTab(snap);
    else if (activeInspTab === "caps") node = renderCapsTab(snap);
    else if (activeInspTab === "frames") node = renderFramesTab(snap);
    else if (activeInspTab === "vfs") node = renderVfsTab(snap);
    else node = renderAuditTab(snap);
    inspBody.replaceChildren(node);
  }

  function syncInspTabs() {
    for (const b of inspTabs) {
      const on = b.dataset.osTab === activeInspTab;
      b.classList.toggle("pg-tab-active", on);
      b.setAttribute("aria-selected", on ? "true" : "false");
    }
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
    cmdHistory.push(cmd);
    histIdx = cmdHistory.length;
    try {
      const res = await onShellCommand?.(cmd);
      appendTerminalLine(cmd, res?.output || res?.error || "(ok)", !res?.ok);
    } catch (e) {
      appendTerminalLine(cmd, String(e?.message || e), true);
    }
    refresh();
  }

  // Wire controls
  for (const b of modeBtns) {
    b.addEventListener("click", () => setWorkspaceMode(b.dataset.wsMode));
  }
  for (const b of inspTabs) {
    b.addEventListener("click", () => {
      activeInspTab = b.dataset.osTab || "domains";
      syncInspTabs();
      renderInspector(lastSnapshot);
    });
  }
  for (const b of scenarioBtns) {
    if (framedReadOnly && b.dataset.mutating === "true") {
      b.disabled = true;
      b.title = "Disabled in framed read-only preview";
    }
    b.addEventListener("click", () => runCmdText(b.dataset.osCmd || ""));
  }
  if (termRunBtn && termInput) {
    termRunBtn.addEventListener("click", () => {
      const v = termInput.value;
      termInput.value = "";
      runCmdText(v);
    });
    termInput.addEventListener("keydown", (ev) => {
      if (ev.key === "Enter") {
        ev.preventDefault();
        const v = termInput.value;
        termInput.value = "";
        runCmdText(v);
      } else if (ev.key === "ArrowUp" && cmdHistory.length > 0) {
        ev.preventDefault();
        histIdx = Math.max(0, histIdx - 1);
        termInput.value = cmdHistory[histIdx] || "";
      } else if (ev.key === "ArrowDown" && cmdHistory.length > 0) {
        ev.preventDefault();
        histIdx = Math.min(cmdHistory.length, histIdx + 1);
        termInput.value = histIdx < cmdHistory.length ? cmdHistory[histIdx] : "";
      }
    });
  }
  if (rebootBtn) {
    rebootBtn.disabled = framedReadOnly;
    rebootBtn.addEventListener("click", async () => {
      try {
        const r = await onRebootOs?.();
        appendTerminalLine("reboot", r?.message || "AlienOS rebooted cleanly.", !r?.ok);
      } catch (e) {
        appendTerminalLine("reboot", String(e?.message || e), true);
      }
      refresh();
    });
  }

  return {
    refresh,
    setWorkspaceMode,
    getWorkspaceMode: () => workspaceMode,
    appendTerminalLine,
    runCmdText,
  };
}
