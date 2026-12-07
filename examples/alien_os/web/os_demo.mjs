// examples/alien_os/web/os_demo.mjs
// Zero-server browser frontend for the AlienOS WebAssembly microkernel demo.
// Runs `alien_os.wasm` (compiled via `alien --target wasm32-web -O2`) directly in-browser.

const TE = new TextEncoder();
const TD = new TextDecoder("utf-8", { fatal: true });

function decodeBase64(b64) {
  const bin = atob(b64);
  const out = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
  return out;
}

// Shell commands and SDK apps offered by Tab completion (apps run via `run <app> [args]`).
const shellCommands = [
  "help", "status", "ps", "objects", "caps", "frames", "ipc", "audit", "ls", "cat", "write", "grant",
  "check-cap", "revoke-obj", "revoke-slot", "alloc", "ipc-send", "read-frame", "uam-demo", "crash",
  "mir-demo", "tick", "reset", "apps", "run app-cat", "run app-pipe", "run app-monitor",
];

// Complete a partial command line to the longest unambiguous prefix of the known commands.
function completeCommand(partial) {
  const hits = shellCommands.filter((c) => c.startsWith(partial));
  if (hits.length === 0) return partial;
  let prefix = hits[0];
  for (const h of hits) {
    while (!h.startsWith(prefix)) prefix = prefix.slice(0, -1);
  }
  return hits.length === 1 ? `${prefix} ` : prefix;
}

let outputCapacity = 65536;
const maxRememberedCapacity = 2 * 1024 * 1024;
const maxRequestBytes = 2 * 1024 * 1024;
const maxResponseBytes = 4 * 1024 * 1024;

export function callWasm(exp, fn, payloadBytes = null) {
  const { memory, alien_wasm_alloc: alloc, alien_wasm_free: free } = exp;
  const inLen = payloadBytes?.length ?? 0;
  if (inLen > maxRequestBytes) throw new Error("request exceeds 2 MiB");
  let inPtr = 0;
  let outPtr = 0;
  let cap = outputCapacity;
  const invoke = () => {
    const rawRc = payloadBytes === null
      ? fn(outPtr, BigInt(cap))
      : fn(inPtr, BigInt(inLen), outPtr, BigInt(cap));
    if (typeof rawRc !== "bigint" && typeof rawRc !== "number") {
      throw new Error(`invalid wasm return type ${typeof rawRc}`);
    }
    return Number(rawRc);
  };
  try {
    if (payloadBytes !== null) {
      inPtr = alloc(Math.max(1, inLen));
      if (!inPtr) throw new Error("wasm alloc OOM (in)");
      new Uint8Array(memory.buffer, inPtr, inLen).set(payloadBytes);
    }
    outPtr = alloc(cap);
    if (!outPtr) throw new Error("wasm alloc OOM (out)");
    let rc = invoke();
    if (rc <= -2) {
      const need = -rc - 1;
      if (!Number.isSafeInteger(need) || need <= cap || need > maxResponseBytes) {
        throw new Error(`invalid wasm resize length ${need}`);
      }
      free(outPtr, cap);
      outPtr = 0;
      cap = need;
      outPtr = alloc(cap);
      if (!outPtr) throw new Error("wasm alloc OOM (resize)");
      rc = invoke();
      if (rc !== need) throw new Error(`inconsistent wasm resize result ${rc}`);
    }
    if (!Number.isSafeInteger(rc) || rc < 0 || rc > cap) throw new Error(`wasm error rc=${rc}`);
    outputCapacity = Math.min(maxRememberedCapacity, cap);
    return TD.decode(new Uint8Array(memory.buffer, outPtr, rc));
  } finally {
    if (outPtr) free(outPtr, cap);
    if (inPtr) free(inPtr, Math.max(1, inLen));
  }
}

export async function loadAlienOsWasm() {
  let bytes;
  if (typeof window !== "undefined" && window.__ALIEN_OS_WASM_B64__) {
    bytes = decodeBase64(window.__ALIEN_OS_WASM_B64__);
  } else {
    const res = await fetch("./alien_os.wasm");
    if (!res.ok) throw new Error(`Failed to fetch alien_os.wasm (${res.status})`);
    bytes = new Uint8Array(await res.arrayBuffer());
  }
  const mod = await WebAssembly.compile(bytes);
  if (WebAssembly.Module.imports(mod).length !== 0) throw new Error("AlienOS Wasm must not require imports");
  const instance = await WebAssembly.instantiate(mod);
  const exp = instance.exports;
  if (typeof exp.alien_lib_init === "function") {
    const irc = exp.alien_lib_init();
    if (irc !== 0) throw new Error(`alien_lib_init failed: ${irc}`);
  }
  return { exp, wasmBytes: bytes.length };
}

function esc(s) {
  return String(s).replace(/[&<>"]/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" }[c]));
}

function fmtRights(m) {
  const bits = [
    [1, "R"], [2, "W"], [4, "X"], [8, "S"],
    [16, "V"], [32, "G"], [64, "K"], [128, "I"],
  ];
  return bits.map(([b, ch]) => (m & b ? ch : "-")).join("") + ` (${m})`;
}

async function main() {
  const termOut = document.getElementById("term-output");
  const cmdInput = document.getElementById("cmd-input");
  const statsBar = document.getElementById("stats-bar");
  const inspBody = document.getElementById("inspector-body");
  let activeTab = "domains";
  let osState = null;
  let wasmExp = null;
  let wasmSize = 0;
  const history = [];
  let histIdx = 0;

  function appendEntry(cmd, out) {
    const div = document.createElement("div");
    div.className = "entry";
    if (cmd) {
      const c = document.createElement("div");
      c.className = "entry-cmd";
      c.textContent = `alien-os> ${cmd}`;
      div.appendChild(c);
    }
    const o = document.createElement("div");
    // SDK app runs report "[exit 0]" even when their output proves expected denials.
    const appOk = /\[exit 0\]/.test(out);
    const isErr = !appOk && /ERR_|TRAP|DENIED|REJECT|REFUSED|\[exit [1-9]/.test(out);
    const isOk = appOk || /OK|PASS|booted|rebooted/.test(out);
    o.className = isErr ? "entry-err" : isOk ? "entry-ok" : "entry-out";
    o.textContent = out;
    div.appendChild(o);
    termOut.appendChild(div);
    termOut.scrollTop = termOut.scrollHeight;
  }

  function renderStats() {
    if (!osState) return;
    const nd = Object.keys(osState.domains || {}).length;
    const nc = Object.keys(osState.caps || {}).length;
    const nf = Object.keys(osState.frames || {}).length;
    const ni = (osState.ipc || []).length;
    statsBar.innerHTML =
      `<span>tick=<strong>${esc(osState.tick)}</strong></span>` +
      `<span>domains=<strong>${nd}</strong></span>` +
      `<span>caps=<strong>${nc}</strong></span>` +
      `<span>frames=<strong>${nf}</strong></span>` +
      `<span>ipc_moves=<strong>${ni}</strong></span>` +
      `<span>wasm=<strong>${Math.round(wasmSize / 1024)} KiB</strong></span>`;
  }

  function renderInspector() {
    if (!osState) return;
    if (activeTab === "domains") {
      const doms = Object.values(osState.domains || {}).sort((a, b) => a.id - b.id);
      inspBody.innerHTML =
        `<div class="section-title">Hardware-Isolated Domains (MMU + IOMMU)</div>` +
        `<table><thead><tr><th>Domain</th><th>Role</th><th>Supervisor</th><th>Status</th><th>Restarts</th><th>Heap</th></tr></thead><tbody>` +
        doms.map((d) =>
          `<tr><td><strong>${esc(d.name)}</strong></td><td>${esc(d.role)}</td><td>${esc(d.supervisor)}</td>` +
          `<td><span class="pill pill-ok">${esc(d.status)}</span></td>` +
          `<td>${d.restarts > 0 ? `<span class="pill pill-warn">${esc(d.restarts)}</span>` : "0"}</td>` +
          `<td>${esc(d.heap_kb)} KiB</td></tr>`
        ).join("") +
        `</tbody></table>` +
        `<div class="section-title">RamFS Files (Capability-Gated Object o1)</div>` +
        `<table><thead><tr><th>Path</th><th>Content</th></tr></thead><tbody>` +
        Object.entries(osState.fs || {}).sort().map(([p, v]) =>
          `<tr><td><strong>${esc(p)}</strong></td><td>${esc(v)}</td></tr>`
        ).join("") +
        `</tbody></table>`;
    } else if (activeTab === "caps") {
      const objs = osState.objects || {};
      const caps = Object.values(osState.caps || {}).sort((a, b) => Number(a.id.slice(1)) - Number(b.id.slice(1)));
      // Slots are ordered by creation, so every parent's flag is already known.
      const liveSlots = new Map();
      for (const c of caps) liveSlots.set(c.id, c.active && (!c.parent || liveSlots.get(c.parent)));
      inspBody.innerHTML =
        `<div class="section-title">Authoritative ObjectTable (64-bit Monotonic Epochs)</div>` +
        `<table><thead><tr><th>Obj</th><th>Kind</th><th>Name</th><th>Owner</th><th>Epoch</th></tr></thead><tbody>` +
        Object.values(objs).sort((a, b) => a.id.localeCompare(b.id)).map((o) =>
          `<tr><td><strong>${esc(o.id)}</strong></td><td>${esc(o.kind)}</td><td>${esc(o.name)}</td>` +
          `<td>${esc(o.owner)}</td><td><span class="pill pill-info">ep=${esc(o.epoch)}</span></td></tr>`
        ).join("") +
        `</tbody></table>` +
        `<div class="section-title">CapTable Slots (Monotonic Attenuation & Epoch Validation)</div>` +
        `<table><thead><tr><th>Cap</th><th>Owner</th><th>Obj</th><th>Cap Ep</th><th>Rights</th><th>State</th></tr></thead><tbody>` +
        caps.map((c) => {
          const obj = objs[c.obj_id];
          const slotLive = liveSlots.get(c.id);
          const valid = obj?.active && c.obj_epoch === obj.epoch;
          const badge = !slotLive
            ? `<span class="pill pill-bad">SLOT REVOKED</span>`
            : !valid
              ? `<span class="pill pill-bad">STALE EPOCH</span>`
              : `<span class="pill pill-ok">VALID</span>`;
          return `<tr><td><strong>${esc(c.id)}</strong></td><td>${esc(c.owner)}</td><td>${esc(c.obj_id)}</td>` +
            `<td>${esc(c.obj_epoch)}</td><td>${esc(fmtRights(c.rights))}</td><td>${badge}</td></tr>`;
        }).join("") +
        `</tbody></table>`;
    } else if (activeTab === "frames") {
      const frames = Object.values(osState.frames || {}).sort((a, b) => a.id.localeCompare(b.id));
      const ipcs = osState.ipc || [];
      inspBody.innerHTML =
        `<div class="section-title">Physical 4 KiB Frames (Linear Ownership & Tombstones)</div>` +
        `<table><thead><tr><th>Frame</th><th>Owner</th><th>State</th><th>Moves</th><th>Tombstone</th><th>Label</th></tr></thead><tbody>` +
        frames.map((f) => {
          const cls = f.state === "moved" ? "pill-info" : f.state === "reclaimed" ? "pill-warn" : "pill-ok";
          return `<tr><td><strong>${esc(f.id)}</strong></td><td>${esc(f.owner)}</td>` +
            `<td><span class="pill ${cls}">${esc(f.state)}</span></td><td>${esc(f.moves)}</td>` +
            `<td>${f.prev_owner ? `<span class="pill pill-bad">${esc(f.prev_owner)} (ERR_MOVED)</span>` : "-"}</td>` +
            `<td>${esc(f.label)}</td></tr>`;
        }).join("") +
        `</tbody></table>` +
        `<div class="section-title">Zero-Copy Linear IPC Ring Log</div>` +
        (ipcs.length === 0
          ? `<div style="color:var(--muted)">No cross-domain frame transfers yet. Try clicking "Linear IPC + UAM Trap".</div>`
          : `<table><thead><tr><th>Seq</th><th>Route</th><th>Frame</th><th>Size</th></tr></thead><tbody>` +
            ipcs.slice().reverse().map((m) =>
              `<tr><td>#${esc(m.seq)}</td><td>${esc(m.src)} -&gt; ${esc(m.dst)}</td><td><strong>${esc(m.frame)}</strong></td><td>${esc(m.bytes)} B</td></tr>`
            ).join("") +
            `</tbody></table>`);
    } else {
      const logs = (osState.audit || []).slice().reverse();
      inspBody.innerHTML =
        `<div class="section-title">Kernel Audit Trail (Newest First)</div>` +
        logs.map((line) => {
          const cls = /FAULT|ERR_|TRAP|DENY|REVOKE/.test(line) ? "fault" : /IPC/.test(line) ? "ipc" : "ok";
          return `<div class="audit-item ${cls}">${esc(line)}</div>`;
        }).join("");
    }
  }

  function runCmd(cmd) {
    if (!wasmExp || !osState) return;
    try {
      const req = TE.encode(JSON.stringify(cmd === "reset" ? { cmd } : { state: osState, cmd }));
      const raw = callWasm(wasmExp, wasmExp.os_step_json, req);
      const resp = JSON.parse(raw);
      if (resp.ok === true && resp.state) osState = resp.state;
      appendEntry(cmd, resp.output || "");
      renderStats();
      renderInspector();
    } catch (err) {
      appendEntry(cmd, `WASM ERROR: ${err.message}`);
    }
  }

  document.querySelectorAll(".tabs button").forEach((btn) => {
    btn.addEventListener("click", () => {
      document.querySelectorAll(".tabs button").forEach((b) => b.classList.remove("active"));
      btn.classList.add("active");
      activeTab = btn.dataset.tab;
      renderInspector();
    });
  });

  document.querySelectorAll(".scenarios button").forEach((btn) => {
    btn.addEventListener("click", () => {
      const cmds = (btn.dataset.cmds || "").split(";;").map((s) => s.trim()).filter(Boolean);
      const tab = btn.dataset.tab;
      for (const c of cmds) runCmd(c);
      if (tab) {
        const tb = document.querySelector(`.tabs button[data-tab="${tab}"]`);
        if (tb) tb.click();
      }
    });
  });

  cmdInput.addEventListener("keydown", (ev) => {
    if (ev.key === "Enter") {
      const v = cmdInput.value.trim();
      cmdInput.value = "";
      if (!v) return;
      history.push(v);
      histIdx = history.length;
      runCmd(v);
    } else if (ev.key === "Tab") {
      cmdInput.value = completeCommand(cmdInput.value.trimStart());
      ev.preventDefault();
    } else if (ev.key === "ArrowUp") {
      if (histIdx > 0) { histIdx--; cmdInput.value = history[histIdx]; }
      ev.preventDefault();
    } else if (ev.key === "ArrowDown") {
      if (histIdx < history.length - 1) { histIdx++; cmdInput.value = history[histIdx]; }
      else { histIdx = history.length; cmdInput.value = ""; }
      ev.preventDefault();
    }
  });

  try {
    const loaded = await loadAlienOsWasm();
    wasmExp = loaded.exp;
    wasmSize = loaded.wasmBytes;
    const bootRaw = callWasm(wasmExp, wasmExp.os_boot_json, null);
    const boot = JSON.parse(bootRaw);
    if (boot.ok !== true || !boot.state) throw new Error("missing boot snapshot");
    osState = boot.state;
    appendEntry("", boot.output);
    renderStats();
    renderInspector();
    cmdInput.focus();
  } catch (err) {
    appendEntry("", `BOOT ERROR: ${err.message}`);
  }
}

if (typeof document !== "undefined") main();
