// examples/alien_os/web/os_demo.mjs
// Zero-server browser frontend for the AlienOS WebAssembly microkernel demo.
// Runs `alien_os.wasm` (compiled via `alien --target wasm32-web -O1 --lib --wasm-strip --wasm-compact --wasm-no-eh`) directly in-browser.
//
// Security model (the page ships a strict CSP with `require-trusted-types-for 'script'`):
// - Kernel, RamFS and shell strings only ever become DOM text nodes (controls shown as `[U+XXXX]`); there is no
//   HTML-parsing sink in this file.
// - Every pointer returned by the Wasm allocator is checked as an unsigned, non-null range inside linear memory.
// - The browser owns the snapshot. A failed, malformed or trapped step never replaces it, and a trap is recovered
//   with `alien_wasm_reset` (or, if that fails, a fresh instance of the already validated module).

const TE = new TextEncoder();
const TD = new TextDecoder("utf-8", { fatal: true });

export const limits = Object.freeze({
  maxRequestBytes: 2 * 1024 * 1024,
  maxResponseBytes: 4 * 1024 * 1024,
  maxRememberedCapacity: 2 * 1024 * 1024,
  maxCommandBytes: 65536,
  maxTermEntries: 500,
  maxHistory: 200,
});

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
  "capstone-boot", "cap boot", "cap vtpm-boot", "cap vtpm-lab", "cap pq-lab", "cap pq-status", "cap pq-attack",
  "cap consent", "cap export",
  "cap ks-mint", "cap ks-seal", "cap ks-commit", "cap ks-recover", "cap neg-rollback", "cap neg-unseal",
  "cap aosw-audit", "cap aosw-neg", "cap status",
];

// Complete a partial command line to the longest unambiguous prefix of the known commands.
export function completeCommand(partial) {
  const hits = shellCommands.filter((c) => c.startsWith(partial));
  if (hits.length === 0) return partial;
  let prefix = hits[0];
  for (const h of hits) {
    while (!h.startsWith(prefix)) prefix = prefix.slice(0, -1);
  }
  return hits.length === 1 ? `${prefix} ` : prefix;
}

// A Wasm engine trap (or stack exhaustion inside Wasm); `recovered` is true once `alien_wasm_reset` succeeded.
export class WasmTrapError extends Error {
  constructor(cause, recovered) {
    super(`${cause?.name ?? "Error"}: ${cause?.message ?? String(cause)}`);
    this.name = "WasmTrapError";
    this.cause = cause;
    this.recovered = recovered;
  }
}

// Instances whose allocator or runtime can no longer be trusted; the session replaces them before the next call.
const poisoned = new WeakSet();

export function isPoisoned(exp) {
  return poisoned.has(exp);
}

// Engine traps plus stack exhaustion (V8/JSC RangeError, SpiderMonkey InternalError) surfacing from inside Wasm.
function isWasmTrap(err) {
  return err instanceof WebAssembly.RuntimeError ||
    (err instanceof RangeError && /call stack|stack size/i.test(err.message)) ||
    (err?.name === "InternalError" && /recursion/i.test(err?.message ?? ""));
}

// Validate a Wasm pointer as an unsigned, non-null start of `len` bytes inside the current linear memory.
// Returns the unsigned base; i32 pointers at or above 2 GiB arrive in JS as negative numbers.
export function checkRegion(memory, ptr, len) {
  if (!Number.isSafeInteger(len) || len < 0) throw new RangeError(`invalid wasm length ${len}`);
  if (typeof ptr !== "number" || !Number.isInteger(ptr) || ptr < -0x80000000 || ptr > 0xffffffff) {
    throw new TypeError(`invalid wasm pointer ${String(ptr)}`);
  }
  const base = ptr >>> 0;
  const size = memory.buffer.byteLength;
  if (base === 0 || base > size || len > size - base) {
    throw new RangeError(`wasm region [${base}, +${len}) outside ${size}-byte linear memory`);
  }
  return base;
}

// Re-check and view a region; always re-read `memory.buffer`, which a call that grows memory detaches.
function viewRegion(memory, base, len) {
  return new Uint8Array(memory.buffer, checkRegion(memory, base, len), len);
}

let outputCapacity = 65536;

// Call one resize-idempotent export with bounds-checked input/output buffers. Throws `WasmTrapError` on a trap
// after attempting `alien_wasm_reset`; an untrustworthy allocator marks the instance poisoned instead of freeing.
export function callWasm(exp, fn, payloadBytes = null) {
  const { memory, alien_wasm_alloc: alloc, alien_wasm_free: free } = exp;
  if (!(memory instanceof WebAssembly.Memory) || typeof alloc !== "function" || typeof free !== "function" ||
      typeof fn !== "function") {
    throw new TypeError("AlienOS Wasm exports are incomplete");
  }
  const inLen = payloadBytes?.length ?? 0;
  if (inLen > limits.maxRequestBytes) throw new Error("request exceeds 2 MiB");
  const inCap = Math.max(1, inLen);
  let inPtr = 0;
  let outPtr = 0;
  let cap = outputCapacity;
  let freeOk = true;
  const take = (n, what) => {
    const p = alloc(n);
    if (!p) throw new Error(`wasm alloc OOM (${what})`);
    try {
      const base = checkRegion(memory, p, n);
      if (inPtr && base < inPtr + inCap && inPtr < base + n) throw new RangeError("wasm allocator returned overlapping buffers");
      return base;
    } catch (err) {
      freeOk = false;
      poisoned.add(exp);
      throw err;
    }
  };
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
      inPtr = take(inCap, "in");
      viewRegion(memory, inPtr, inLen).set(payloadBytes);
    }
    outPtr = take(cap, "out");
    let rc = invoke();
    if (rc <= -2) {
      const need = -rc - 1;
      if (!Number.isSafeInteger(need) || need <= cap || need > limits.maxResponseBytes) {
        throw new Error(`invalid wasm resize length ${need}`);
      }
      const old = outPtr;
      outPtr = 0;
      free(old, cap);
      cap = need;
      outPtr = take(cap, "resize");
      rc = invoke();
      if (rc !== need) throw new Error(`inconsistent wasm resize result ${rc}`);
    }
    // Both demo exports always write a non-empty JSON object; 0 means the export swallowed an internal error.
    if (!Number.isSafeInteger(rc) || rc <= 0 || rc > cap) throw new Error(`wasm error rc=${rc}`);
    outputCapacity = Math.min(limits.maxRememberedCapacity, cap);
    return TD.decode(viewRegion(memory, outPtr, rc));
  } catch (err) {
    if (!isWasmTrap(err)) throw err;
    let recovered = false;
    try {
      if (typeof exp.alien_wasm_reset === "function") {
        exp.alien_wasm_reset();
        recovered = true;
      }
    } catch {
      recovered = false;
    }
    if (!recovered) {
      freeOk = false;
      poisoned.add(exp);
    }
    throw new WasmTrapError(err, recovered);
  } finally {
    // Free each live buffer independently; a failing free poisons the instance but never skips the other buffer.
    if (freeOk) {
      for (const [p, n] of [[outPtr, cap], [inPtr, inCap]]) {
        if (!p) continue;
        try {
          free(p, n);
        } catch {
          poisoned.add(exp);
        }
      }
    }
  }
}

// Every export the demo calls, checked once per instance before first use.
export function requireExports(exp) {
  if (!(exp.memory instanceof WebAssembly.Memory)) throw new TypeError("AlienOS Wasm must export memory");
  for (const name of ["alien_wasm_alloc", "alien_wasm_free", "alien_wasm_reset", "os_boot_json", "os_step_json"]) {
    if (typeof exp[name] !== "function") throw new TypeError(`AlienOS Wasm must export ${name}`);
  }
  return exp;
}

async function instantiateChecked(module) {
  const instance = await WebAssembly.instantiate(module, {});
  const exp = requireExports(instance.exports);
  if (typeof exp.alien_lib_init === "function") {
    const irc = exp.alien_lib_init();
    if (irc !== 0) throw new Error(`alien_lib_init failed: ${irc}`);
  }
  return exp;
}

export async function loadAlienOsWasm() {
  let bytes;
  // Only a string counts: a named DOM element would otherwise shadow the global (DOM clobbering).
  const inline = typeof window !== "undefined" ? window.__ALIEN_OS_WASM_B64__ : undefined;
  if (typeof inline === "string") {
    bytes = decodeBase64(inline);
  } else {
    const res = await fetch("./alien_os.wasm");
    if (!res.ok) throw new Error(`Failed to fetch alien_os.wasm (${res.status})`);
    bytes = new Uint8Array(await res.arrayBuffer());
  }
  const module = await WebAssembly.compile(bytes);
  if (WebAssembly.Module.imports(module).length !== 0) throw new Error("AlienOS Wasm must not require imports");
  const exp = await instantiateChecked(module);
  return { exp, module, wasmBytes: bytes.length };
}

// Wrap a loaded module so a poisoned instance is replaced, losslessly, because the browser owns the snapshot.
export function createOsSession(loaded) {
  return { exp: loaded.exp, module: loaded.module, wasmBytes: loaded.wasmBytes, traps: 0, resets: 0, reinstantiations: 0 };
}

function parseResponse(raw) {
  const resp = JSON.parse(raw);
  if (resp === null || typeof resp !== "object" || Array.isArray(resp) ||
      typeof resp.ok !== "boolean" || typeof resp.output !== "string") {
    throw new Error("malformed wasm response");
  }
  if (resp.ok && (resp.state === null || typeof resp.state !== "object" || Array.isArray(resp.state))) {
    throw new Error("wasm response lacks a state");
  }
  return resp;
}

async function runStep(session, payload, state, pick) {
  try {
    if (!session.exp || poisoned.has(session.exp)) {
      session.exp = await instantiateChecked(session.module);
      session.reinstantiations++;
    }
    const resp = parseResponse(callWasm(session.exp, pick(session.exp), payload));
    return resp.ok ? { state: resp.state, output: resp.output, ok: true } : { state, output: resp.output, ok: false };
  } catch (err) {
    if (err instanceof WasmTrapError) {
      session.traps++;
      if (err.recovered) session.resets++;
      const how = err.recovered ? "recovered via alien_wasm_reset" : "instance discarded";
      return { state, output: `WASM TRAP (${how}; snapshot unchanged): ${err.message}`, ok: false };
    }
    return { state, output: `WASM ERROR: ${err.message}`, ok: false };
  }
}

// Boot a fresh snapshot; on failure `state` is null.
export function bootOsState(session) {
  return runStep(session, null, null, (exp) => exp.os_boot_json);
}

// Run one shell command against a browser-owned snapshot. Never mutates `state`; any failure returns it unchanged.
export function stepOsState(session, state, cmd) {
  if (typeof cmd !== "string") return Promise.resolve({ state, output: "ERR_ARG: command must be a string", ok: false });
  if (TE.encode(cmd).length > limits.maxCommandBytes) {
    return Promise.resolve({ state, output: "ERR_SIZE: command exceeds 65536 bytes", ok: false });
  }
  const req = state === null ? { cmd } : { state, cmd };
  return runStep(session, TE.encode(JSON.stringify(req)), state, (exp) => exp.os_step_json);
}

// FIFO for async tasks: each starts after the previous one settles, and a failing task never stalls later ones.
export function serialQueue(onError) {
  let tail = Promise.resolve();
  return (task) => {
    tail = tail.then(task).catch(onError);
    return tail;
  };
}

// ---------------------------------------------------------------------------
// Safe DOM construction: strings and numbers become text nodes; only builders below create elements.
// ---------------------------------------------------------------------------

const txt = (v) => (v === undefined || v === null ? "" : String(v));

// RamFS contents and frame payloads are raw data and may hold any valid UTF-8, so every displayed string shows C0/C1
// controls, U+061C, bidi marks/overrides/isolates and U+2028/9 as visible `[U+XXXX]` (tab, LF and CR stay as is).
const unsafeText = /[\u0000-\u0008\u000b\u000c\u000e-\u001f\u007f-\u009f\u061c\u200e\u200f\u2028-\u202e\u2066-\u2069]/g;

export function visibleText(v) {
  return txt(v).replace(unsafeText, (c) => `[U+${c.codePointAt(0).toString(16).toUpperCase().padStart(4, "0")}]`);
}

export function el(doc, tag, cls, ...kids) {
  const node = doc.createElement(tag);
  if (cls) node.className = cls;
  for (const k of kids) {
    if (k === null || k === undefined || k === false) continue;
    node.append(typeof k === "string" || typeof k === "number" ? doc.createTextNode(visibleText(k)) : k);
  }
  return node;
}

function table(doc, headers, rows) {
  return el(doc, "table", "",
    el(doc, "thead", "", el(doc, "tr", "", ...headers.map((h) => el(doc, "th", "", h)))),
    el(doc, "tbody", "", ...rows.map((cells) => el(doc, "tr", "", ...cells.map((c) => el(doc, "td", "", c))))));
}

const strong = (doc, v) => el(doc, "strong", "", txt(v));
const pill = (doc, cls, v) => el(doc, "span", `pill ${cls}`, txt(v));
const title = (doc, s) => el(doc, "div", "section-title", s);
const values = (o) => (o !== null && typeof o === "object" ? Object.values(o) : []);
const idNum = (x) => Number(txt(x?.id).slice(1));

function fmtRights(m) {
  const bits = [
    [1, "R"], [2, "W"], [4, "X"], [8, "S"],
    [16, "V"], [32, "G"], [64, "K"], [128, "I"],
  ];
  return bits.map(([b, ch]) => (m & b ? ch : "-")).join("") + ` (${txt(m)})`;
}

export function statsNodes(doc, st, wasmSize) {
  const stat = (k, v) => el(doc, "span", "", `${k}=`, strong(doc, v));
  return [
    stat("tick", st.tick), stat("domains", values(st.domains).length), stat("caps", values(st.caps).length),
    stat("frames", values(st.frames).length), stat("ipc_moves", Array.isArray(st.ipc) ? st.ipc.length : 0),
    stat("wasm", `${Math.round(wasmSize / 1024)} KiB`),
  ];
}

function domainNodes(doc, st) {
  const doms = values(st.domains).sort((a, b) => Number(a?.id) - Number(b?.id));
  const files = st.fs !== null && typeof st.fs === "object" ? Object.entries(st.fs).sort() : [];
  return [
    title(doc, "Hardware-Isolated Domains (MMU + IOMMU)"),
    table(doc, ["Domain", "Role", "Supervisor", "Status", "Restarts", "Heap"], doms.map((d) => [
      strong(doc, d?.name), txt(d?.role), txt(d?.supervisor), pill(doc, "pill-ok", d?.status),
      d?.restarts > 0 ? pill(doc, "pill-warn", d.restarts) : "0", `${txt(d?.heap_kb)} KiB`,
    ])),
    title(doc, "RamFS Files (Capability-Gated Object o1)"),
    table(doc, ["Path", "Content"], files.map(([p, v]) => [strong(doc, p), txt(v)])),
  ];
}

function capNodes(doc, st) {
  const objs = st.objects !== null && typeof st.objects === "object" ? st.objects : {};
  const caps = values(st.caps).sort((a, b) => idNum(a) - idNum(b));
  // Slots are ordered by creation, so every parent's flag is already known.
  const liveSlots = new Map();
  for (const c of caps) liveSlots.set(c?.id, c?.active === true && (!c?.parent || liveSlots.get(c.parent) === true));
  return [
    title(doc, "Authoritative ObjectTable (64-bit Monotonic Epochs)"),
    table(doc, ["Obj", "Kind", "Name", "Owner", "Epoch"],
      values(objs).sort((a, b) => txt(a?.id).localeCompare(txt(b?.id))).map((o) => [
        strong(doc, o?.id), txt(o?.kind), txt(o?.name), txt(o?.owner), pill(doc, "pill-info", `ep=${txt(o?.epoch)}`),
      ])),
    title(doc, "CapTable Slots (Monotonic Attenuation & Epoch Validation)"),
    table(doc, ["Cap", "Owner", "Obj", "Cap Ep", "Rights", "State"], caps.map((c) => {
      const obj = Object.hasOwn(objs, txt(c?.obj_id)) ? objs[c.obj_id] : null;
      const valid = obj?.active === true && c?.obj_epoch === obj.epoch;
      const badge = !liveSlots.get(c?.id) ? pill(doc, "pill-bad", "SLOT REVOKED")
        : !valid ? pill(doc, "pill-bad", "STALE EPOCH") : pill(doc, "pill-ok", "VALID");
      return [strong(doc, c?.id), txt(c?.owner), txt(c?.obj_id), txt(c?.obj_epoch), fmtRights(c?.rights), badge];
    })),
  ];
}

function frameNodes(doc, st) {
  const frames = values(st.frames).sort((a, b) => txt(a?.id).localeCompare(txt(b?.id)));
  const ipcs = Array.isArray(st.ipc) ? st.ipc : [];
  const cls = (s) => (s === "moved" ? "pill-info" : s === "reclaimed" ? "pill-warn" : "pill-ok");
  return [
    title(doc, "Physical 4 KiB Frames (Linear Ownership & Tombstones)"),
    table(doc, ["Frame", "Owner", "State", "Moves", "Tombstone", "Label"], frames.map((f) => [
      strong(doc, f?.id), txt(f?.owner), pill(doc, cls(f?.state), f?.state), txt(f?.moves),
      f?.prev_owner ? pill(doc, "pill-bad", `${txt(f.prev_owner)} (ERR_MOVED)`) : "-", txt(f?.label),
    ])),
    title(doc, "Zero-Copy Linear IPC Ring Log"),
    ipcs.length === 0
      ? el(doc, "div", "empty-note", "No cross-domain frame transfers yet. Try clicking \"Linear IPC + UAM Trap\".")
      : table(doc, ["Seq", "Route", "Frame", "Size"], ipcs.slice().reverse().map((m) => [
        `#${txt(m?.seq)}`, `${txt(m?.src)} -> ${txt(m?.dst)}`, strong(doc, m?.frame), `${txt(m?.bytes)} B`,
      ])),
  ];
}

function auditNodes(doc, st) {
  const logs = (Array.isArray(st.audit) ? st.audit : []).slice().reverse().map(txt);
  return [
    title(doc, "Kernel Audit Trail (Newest First)"),
    ...logs.map((line) => {
      const cls = /FAULT|ERR_|TRAP|DENY|REVOKE/.test(line) ? "fault" : /IPC/.test(line) ? "ipc" : "ok";
      return el(doc, "div", `audit-item ${cls}`, line);
    }),
  ];
}

// Strictly allowlisted static ?demo=<name> deep-link presets (zero arbitrary command execution).
export const demoPresets = Object.freeze({
  "vtpm-boot": Object.freeze({
    tab: "capstone",
    cmds: Object.freeze(["cap vtpm-boot", "cap ks-mint", "cap ks-seal export.log", "cap ks-commit export.log", "cap status"]),
  }),
  "vtpm-lab": Object.freeze({
    tab: "capstone",
    cmds: Object.freeze(["cap vtpm-boot", "cap ks-mint", "cap ks-commit export.log", "cap vtpm-lab", "cap status"]),
  }),
  "pq-lab": Object.freeze({
    tab: "capstone",
    cmds: Object.freeze(["cap vtpm-boot", "cap pq-lab", "cap pq-status"]),
  }),
  "aosw-audit": Object.freeze({
    tab: "capstone",
    cmds: Object.freeze(["cap vtpm-boot", "cap ks-recover", "cap ks-mint", "cap ks-commit export.log", "cap aosw-audit"]),
  }),
  "aosw-neg": Object.freeze({
    tab: "capstone",
    cmds: Object.freeze(["cap vtpm-boot", "cap aosw-neg", "cap status"]),
  }),
  consent: Object.freeze({
    tab: "capstone",
    cmds: Object.freeze(["cap boot", "cap consent sunset 450", "cap status"]),
  }),
  export: Object.freeze({
    tab: "capstone",
    cmds: Object.freeze(["cap boot", "cap consent sunset 450", "cap export h1 10.42.0.1 alien-pic", "cap status"]),
  }),
  status: Object.freeze({
    tab: "capstone",
    cmds: Object.freeze(["cap vtpm-boot", "cap status"]),
  }),
});

// Resolve ?demo=<name> strictly against the static allowlist; unknown or prototype keys return null.
export function resolveDemoPreset(search) {
  if (typeof search !== "string" || !search) return null;
  const name = new URLSearchParams(search).get("demo");
  if (typeof name !== "string" || !Object.hasOwn(demoPresets, name)) return null;
  return demoPresets[name];
}

// Live client-side AOSW1 audit summary matching `collect-aosw-findings` in os_capstone_demo.aln.
export function evaluateAoswAudit(st) {
  const cs = st?.capstone;
  if (!cs || typeof cs !== "object" || cs.booted !== 1) {
    return { status: "NOT_BOOTED", findings: ["Capstone not booted"] };
  }
  const v21 = cs.v21 && typeof cs.v21 === "object" ? cs.v21 : null;
  const findings = [];
  const svn = Number(cs.svn ?? 0);
  const floor = Number(cs.floor ?? 0);
  const effSvn = v21 ? Number(v21.nv_ctr_svn ?? 0) - Number(v21.svn_base ?? 0) : svn;
  const s6 = v21?.vtpm_stage === "S6" && v21?.pcr12_closed === 1;
  if (svn < floor || effSvn < floor) findings.push("ERR_WOS_LAUNCH: svn/eff_svn below floor");
  if (!s6) findings.push(`ERR_WOS_LAUNCH: vTPM not S6/PCR12 closed (stage=${txt(v21?.vtpm_stage ?? "none")})`);

  // Check real microkernel CapTable + ObjectTable epochs for untrusted sandbox privilege escalation.
  const objs = st?.objects && typeof st.objects === "object" ? st.objects : {};
  const caps = values(st?.caps).sort((a, b) => idNum(a) - idNum(b));
  const liveSlots = new Map();
  for (const c of caps) {
    const alive = c?.active === true && (!c?.parent || liveSlots.get(c.parent) === true);
    liveSlots.set(c?.id, alive);
    if (!alive || c?.owner !== "sandbox") continue;
    const obj = Object.hasOwn(objs, txt(c?.obj_id)) ? objs[c.obj_id] : null;
    const valid = obj?.active === true && c?.obj_epoch === obj.epoch;
    if (valid && (Number(c?.rights ?? 0) & 254) !== 0) {
      findings.push(`ERR_WOS_CONTAIN: sandbox holds privileged cap ${txt(c?.id)}`);
      break;
    }
  }
  if (v21) {
    const kn = Number(v21.ks_next ?? 1);
    const ksOk = kn === 1 ? v21.ks_cap === "" : v21.ks_cap === `ks${kn - 1}`;
    if (!ksOk) findings.push("ERR_WOS_CONTAIN: KeystoreCap mismatch");
  }
  if (Number(cs.dom_hwm ?? 1) > 1 || Number(cs.dom_sinks ?? 0) !== 23) {
    findings.push(`ERR_WOS_FLOW: alien-pic dom_hwm=${txt(cs.dom_hwm)} sinks=${txt(cs.dom_sinks)}`);
  }
  if (s6) {
    const fgen = Number(v21.fresh_gen ?? 0);
    const wctr = Number(v21.write_ctr ?? 0);
    const blks = Array.isArray(v21.sealed_blocks) ? v21.sealed_blocks.length : -1;
    const expBlks = Math.min(20, Math.max(0, fgen - 1));
    if (fgen < 1 || v21.cow_phase !== "IDLE" || wctr !== fgen + 2 || Number(v21.hw_frozen ?? 0) !== 0 || blks !== expBlks) {
      findings.push(`ERR_WOS_EPOCH: V2.1 freshness/CoW incoherent (phase=${txt(v21.cow_phase)}, hw_frozen=${txt(v21.hw_frozen ?? 0)})`);
    }
  }
  for (const d of values(st?.domains)) {
    if (d?.status !== "running") {
      findings.push(`ERR_WOS_DOMAIN: domain ${txt(d?.name)} status=${txt(d?.status)}`);
      break;
    }
  }
  return { status: findings.length === 0 ? "PASS" : "FAIL", findings };
}

function vtpmLabCard(doc, st, onRunCmds) {
  const cs = st?.capstone && typeof st.capstone === "object" ? st.capstone : null;
  const v21 = cs?.v21 && typeof cs.v21 === "object" ? cs.v21 : null;
  const s6 = cs?.booted === 1 && v21?.vtpm_stage === "S6" && v21?.pcr12_closed === 1;
  const frozen = Number(v21?.hw_frozen ?? 0) === 1;
  const lr = v21?.lab_results && typeof v21.lab_results === "object" ? v21.lab_results : null;
  const hitPcr12 = lr?.pcr12 === "blocked";
  const hitReplay = lr?.replay === "blocked";
  const hitDown = lr?.downgrade === "blocked";
  const blockedCount = (hitPcr12 ? 1 : 0) + (hitReplay ? 1 : 0) + (hitDown ? 1 : 0);
  const badge = (hit, code) =>
    hit ? pill(doc, "pill-ok", `BLOCKED · ${code}`) : pill(doc, s6 ? "pill-info" : "pill-warn", s6 ? "READY" : "NEEDS S6");
  const labBtn = (label, sub) => {
    const b = el(doc, "button", "vtpm-lab-btn", label);
    b.type = "button";
    if (typeof onRunCmds === "function" && typeof b.addEventListener === "function") {
      b.addEventListener("click", () => {
        const prefix = s6 ? [] : ["cap vtpm-boot", "cap ks-mint", "cap ks-commit export.log"];
        onRunCmds([...prefix, sub ? `cap vtpm-lab ${sub}` : "cap vtpm-lab"]);
      });
    }
    return b;
  };
  return el(doc, "section", "vtpm-lab-card",
    el(doc, "div", "vtpm-lab-head",
      strong(doc, "V2.1 vTPM CRB + AOSKBLK1 Attack Lab"),
      pill(doc, frozen ? "pill-bad" : blockedCount === 3 ? "pill-ok" : "pill-info",
        frozen ? `${blockedCount}/3 blocked · hw_frozen=1` : `${blockedCount}/3 blocked`)),
    el(doc, "div", "vtpm-lab-rows",
      el(doc, "div", "vtpm-lab-row",
        el(doc, "span", "", "PCR 12 Close-Before-Init (TPM2_Startup + TPM2_Unseal)"),
        badge(hitPcr12, "TPM_RC_POLICY_FAIL")),
      el(doc, "div", "vtpm-lab-row",
        el(doc, "span", "", "NEG-11b AOSKBLK1 Replay (stale wctr/Merkle)"),
        badge(hitReplay, frozen ? "AOS_EAOSK_STALE · hw_frozen=1" : "AOS_EAOSK_STALE")),
      el(doc, "div", "vtpm-lab-row",
        el(doc, "span", "", "NEG-10a V1<->V2.1 Downgrade"),
        badge(hitDown, "ERR_TPM_FAULT / ERR_CORRUPT"))),
    el(doc, "div", "vtpm-lab-actions",
      labBtn("Run All 3 Attacks", ""),
      labBtn("PCR 12 Unseal", "pcr12"),
      labBtn("NEG-11b Replay", "replay"),
      labBtn("NEG-10a Downgrade", "downgrade")));
}

const PQ_ATTACK_SPEC = [
  ["neg13-ed-flip", "NEG-13 Ed25519 Leg Tampered (sim)", "ERR_SIG", "Ed25519 Flip"],
  ["neg13-pq-flip", "NEG-13 ML-DSA-65 3,309B 1-bit Flip (sim)", "ERR_PQ_SIG", "ML-DSA Flip"],
  ["neg13-bad-ctx", "NEG-13 Wrong FIPS 204 ctx=AOSTS2 (sim)", "ERR_PQ_SIG", "Bad Context"],
  ["neg13-wrong-role", "NEG-13 Platform-Role Key Only (sim)", "ERR_SIG", "Wrong Role"],
  ["neg13-dup-vv", "NEG-13 Duplicate key_id (valid+valid)", "ERR_CORRUPT", "Dup V+V"],
  ["neg13-dup-vi", "NEG-13 Duplicate key_id (valid+invalid)", "ERR_CORRUPT", "Dup V+I"],
];

function quickLabPills(doc, onRunCmds) {
  const mk = (label, danger, cmds) => {
    const b = el(doc, "button", danger ? "lab-pill-btn danger" : "lab-pill-btn", label);
    b.type = "button";
    if (typeof onRunCmds === "function" && typeof b.addEventListener === "function") {
      b.addEventListener("click", () => onRunCmds(cmds));
    }
    return b;
  };
  return el(doc, "div", "lab-quick-pills",
    mk("vTPM Lab", true, ["cap vtpm-boot", "cap ks-recover", "cap ks-mint", "cap ks-commit export.log", "cap vtpm-lab", "cap status"]),
    mk("PQ Lab", true, ["cap vtpm-boot", "cap pq-lab", "cap pq-status"]),
    mk("AOSW1", false, ["cap vtpm-boot", "cap ks-recover", "cap ks-mint", "cap ks-commit export.log", "cap aosw-audit"]));
}

function pqLabCard(doc, st, onRunCmds) {
  const cs = st?.capstone && typeof st.capstone === "object" ? st.capstone : null;
  const booted = cs?.booted === 1;
  const pq = cs?.pq_lab && typeof cs.pq_lab === "object" ? cs.pq_lab : null;
  const cases = pq?.cases && typeof pq.cases === "object" ? pq.cases : null;
  const pcr13 = Number(pq?.pcr13_pq ?? 0);
  const pqSvn = Number(pq?.svn ?? 0);
  const validAdmit = cases?.["valid-hybrid"] === "admit";
  let blockedCount = 0;
  for (const [k, , wantCode] of PQ_ATTACK_SPEC) {
    if (cases?.[k] === wantCode) blockedCount++;
  }
  const pqBtn = (label, cmd) => {
    const b = el(doc, "button", "pq-lab-btn", label);
    b.type = "button";
    if (typeof onRunCmds === "function" && typeof b.addEventListener === "function") {
      b.addEventListener("click", () => onRunCmds(booted ? [cmd] : ["cap vtpm-boot", cmd]));
    }
    return b;
  };
  const badgeCls = blockedCount === 6 && pcr13 === 1 ? "pill-ok" : "pill-info";
  const idlePill = () => pill(doc, booted ? "pill-info" : "pill-warn", booted ? "READY" : "NEEDS BOOT");
  const rows = [
    el(doc, "div", "vtpm-lab-row pq-lab-row-ok",
      el(doc, "span", "", "valid-hybrid (Ed25519 + ML-DSA-65 sim legs, ctx=AOSTS1)"),
      validAdmit ? pill(doc, "pill-ok", `ADMIT · svn=${pqSvn}`) : idlePill()),
    ...PQ_ATTACK_SPEC.map(([k, label, wantCode]) => {
      const got = typeof cases?.[k] === "string" ? cases[k] : "";
      return el(doc, "div", "vtpm-lab-row",
        el(doc, "span", "", label),
        got === wantCode ? pill(doc, "pill-ok", `BLOCKED · ${got}`) : idlePill());
    }),
  ];
  return el(doc, "section", "pq-lab-card",
    el(doc, "div", "vtpm-lab-head",
      strong(doc, "C-PQ1 Hybrid NEG-13 Attack Lab (Sim Leg Verdicts)"),
      pill(doc, badgeCls, `${blockedCount}/6 attacks blocked · PCR13 pq=${pcr13}`)),
    el(doc, "div", "empty-note", "Deterministic §2.5 C-PQ1 state-machine leg-verdict simulation (live ML-DSA-65 crypto runs in make test-os-capstone-pq on KVM and make test-os-unified-a64 on qemu-aarch64)."),
    el(doc, "div", "vtpm-lab-rows", ...rows),
    el(doc, "div", "vtpm-lab-actions",
      pqBtn("Run All 7 PQ Cases", "cap pq-lab"),
      pqBtn("Valid Hybrid", "cap pq-attack valid-hybrid"),
      ...PQ_ATTACK_SPEC.map(([k, , , btnLabel]) => pqBtn(btnLabel, `cap pq-attack ${k}`))));
}

function capstoneNodes(doc, st, onRunCmds) {
  const cs = st.capstone;
  if (!cs || typeof cs !== "object") {
    return [
      quickLabPills(doc, onRunCmds),
      vtpmLabCard(doc, st, onRunCmds),
      pqLabCard(doc, st, onRunCmds),
      title(doc, "Capstone V2 & V2.1 Vertical Slice"),
      el(doc, "div", "empty-note", "Not booted yet. Tap a lab pill above or type 'cap vtpm-boot'."),
    ];
  }
  const v21 = cs.v21 && typeof cs.v21 === "object" ? cs.v21 : null;
  const pqCases = cs.pq_lab?.cases && typeof cs.pq_lab.cases === "object" ? cs.pq_lab.cases : null;
  const pqActive = pqCases !== null && Object.values(pqCases).some((v) => typeof v === "string" && v !== "");
  const labCards = pqActive ? [pqLabCard(doc, st, onRunCmds), vtpmLabCard(doc, st, onRunCmds)]
    : [vtpmLabCard(doc, st, onRunCmds), pqLabCard(doc, st, onRunCmds)];
  const hs = values(cs.handles).sort((a, b) => txt(a?.id).localeCompare(txt(b?.id)));
  const exps = (Array.isArray(cs.exports) ? cs.exports : []).slice().reverse().map(txt);
  const dens = (Array.isArray(cs.denials) ? cs.denials : []).slice().reverse().map(txt);
  const blks = (v21 && Array.isArray(v21.sealed_blocks) ? v21.sealed_blocks : []).slice().reverse().map(txt);
  const wosDenials = dens.filter((d) => d.includes("ERR_WOS_")).length;
  const s6 = v21?.vtpm_stage === "S6";
  const effSvn = v21 ? Number(v21.nv_ctr_svn ?? 2) - Number(v21.svn_base ?? 0) : Number(cs.svn ?? 2);
  const audit = evaluateAoswAudit(st);
  const auditPill = audit.status === "PASS"
    ? pill(doc, "pill-ok", "6/6 PASS (20 roots)")
    : audit.status === "NOT_BOOTED"
      ? pill(doc, "pill-warn", "NOT BOOTED")
      : pill(doc, "pill-bad", `FAIL (${audit.findings.length})`);
  return [
    quickLabPills(doc, onRunCmds),
    ...labCards,
    title(doc, "Whole-OS Proven Access (AOSW1 / AOSWS1 · Live State Audit)"),
    table(doc, ["Audit", "Containment", "Provenance", "Epoch (AOSWS1)", "WOS Denials"], [[
      auditPill,
      pill(doc, "pill-info", s6 ? "init KS / NoPriv" : "NoPriv"),
      pill(doc, cs.dom_hwm > 1 ? "pill-bad" : "pill-ok", `hwm=${txt(cs.dom_hwm)}`),
      strong(doc, s6 ? `gen=${txt(v21.fresh_gen)} (S6)` : "pre-S6"),
      wosDenials > 0 ? pill(doc, "pill-warn", `${wosDenials} ERR_WOS`) : pill(doc, "pill-ok", "0"),
    ]]),
    ...(audit.status === "FAIL"
      ? [el(doc, "div", "", ...audit.findings.map((f) => el(doc, "div", "audit-item fault", f)))]
      : []),
    title(doc, "Stage-1 FloorPort & Domain Provenance (alien-pic)"),
    table(doc, ["SVN", "FloorPort", "Space Epoch", "dom_hwm", "sinks", "CoW Logs"], [[
      pill(doc, cs.booted === 1 ? "pill-ok" : "pill-warn", cs.booted === 1 ? `svn=${txt(cs.svn)}` : "pre-boot"),
      pill(doc, "pill-ok", `1 -> ${txt(cs.floor)}`),
      pill(doc, "pill-info", `Space-${txt(cs.space_epoch)}`),
      pill(doc, cs.dom_hwm > 1 ? "pill-bad" : "pill-ok", `hwm=${txt(cs.dom_hwm)}`),
      txt(cs.dom_sinks),
      strong(doc, txt(cs.cow_count)),
    ]]),
    ...(v21 ? [
      title(doc, "Capstone V2.1: vTPM 2.0 (0xd0005000) & KeystoreCap (OBJ_KEYSTORE=14)"),
      table(doc, ["vTPM Stage", "PCR 12/13", "Marker SVN", "KeystoreCap", "TPM_H_FRESH", "CoW Phase"], [[
        pill(doc, s6 ? "pill-ok" : "pill-warn", txt(v21.vtpm_stage)),
        pill(doc, v21.pcr12_closed === 1 ? "pill-ok" : "pill-warn", v21.pcr12_closed === 1 ? "CLOSED" : "OPEN"),
        pill(doc, "pill-info", `eff=${txt(effSvn)}`),
        v21.ks_cap ? pill(doc, "pill-ok", `${txt(v21.ks_cap)} (R3)`) : el(doc, "span", "empty-note", "(none)"),
        strong(doc, `gen=${txt(v21.fresh_gen)} / w=${txt(v21.write_ctr)}`),
        Number(v21.hw_frozen ?? 0) === 1
          ? pill(doc, "pill-bad", "FROZEN (hw_frozen=1)")
          : pill(doc, v21.cow_phase === "SEALED" ? "pill-warn" : "pill-info", txt(v21.cow_phase)),
      ]]),
      title(doc, "Region-3 AOSKBLK1 Encrypted CoW Sectors (AES-256-GCM-SIV)"),
      blks.length === 0
        ? el(doc, "div", "empty-note", "No AOSKBLK1 blocks committed yet. Run 'cap vtpm-boot', 'cap ks-mint', 'cap ks-commit'.")
        : el(doc, "div", "", ...blks.map((line) => el(doc, "div", "audit-item ipc", line))),
    ] : []),
    title(doc, "One-Shot Owner-Bound Cap32 Handles (AOSD1)"),
    hs.length === 0
      ? el(doc, "div", "empty-note", "No Cap32 handles minted yet. Run 'cap consent sunset 450' (simulated 400 ms Root-11 quiet interval).")
      : table(doc, ["Handle", "File", "Class", "Owner", "Gen/Ep", "State"], hs.map((h) => [
        strong(doc, h?.id), txt(h?.file), pill(doc, h?.cls > 1 ? "pill-bad" : "pill-ok", `cls=${txt(h?.cls)}`),
        txt(h?.owner), `${txt(h?.gen)}/${txt(h?.epoch)}`,
        pill(doc, h?.state === "live" ? "pill-ok" : "pill-warn", txt(h?.state)),
      ])),
    title(doc, "Space-3 CoW export.log (AOSRCPT1 Receipts)"),
    exps.length === 0
      ? el(doc, "div", "empty-note", "No LAN exports persisted yet.")
      : el(doc, "div", "", ...exps.map((line) => el(doc, "div", "audit-item ok", line))),
    title(doc, "Denial Audit Trail (AOSD1 / AOSN1 / NEG-11 / NEG-12)"),
    dens.length === 0
      ? el(doc, "div", "empty-note", "Zero denials recorded.")
      : el(doc, "div", "", ...dens.map((line) => el(doc, "div", "audit-item fault", line))),
  ];
}

// Build the inspector pane for `tab` from untrusted snapshot fields without any HTML parsing.
export function inspectorNodes(doc, st, tab, onRunCmds = null) {
  if (st === null || typeof st !== "object") return [];
  if (tab === "domains") return domainNodes(doc, st);
  if (tab === "capstone") return capstoneNodes(doc, st, onRunCmds);
  if (tab === "caps") return capNodes(doc, st);
  if (tab === "frames") return frameNodes(doc, st);
  return auditNodes(doc, st);
}

async function main() {
  const termOut = document.getElementById("term-output");
  const cmdInput = document.getElementById("cmd-input");
  const cmdSend = document.getElementById("cmd-send");
  const statsBar = document.getElementById("stats-bar");
  const inspBody = document.getElementById("inspector-body");
  let activeTab = "domains";
  let osState = null;
  let session = null;
  const history = [];
  let histIdx = 0;

  function appendEntry(cmd, out) {
    // SDK app runs report "[exit 0]" even when their output proves expected denials.
    const appOk = /\[exit 0\]/.test(out);
    const isErr = !appOk && /ERR_|TRAP|DENIED|REJECT|REFUSED|AUDIT FAIL|\[exit [1-9]/.test(out);
    const isOk = !isErr && (appOk || /OK|PASS|booted|rebooted/.test(out));
    termOut.append(el(document, "div", "entry",
      cmd ? el(document, "div", "entry-cmd", `alien-os> ${cmd}`) : null,
      el(document, "div", isErr ? "entry-err" : isOk ? "entry-ok" : "entry-out", out)));
    while (termOut.childElementCount > limits.maxTermEntries) termOut.firstElementChild.remove();
    termOut.scrollTop = termOut.scrollHeight;
  }

  function render() {
    if (!osState || !session) return;
    statsBar.replaceChildren(...statsNodes(document, osState, session.wasmBytes));
    inspBody.replaceChildren(...inspectorNodes(document, osState, activeTab, (cmds) => {
      Promise.all(cmds.map((c) => runCmd(c)));
    }));
  }

  // Serialize commands so scenario buttons and typed input never interleave snapshot updates.
  const enqueue = serialQueue((err) => appendEntry("", `UI ERROR: ${err.message}`));
  function runCmd(cmd) {
    return enqueue(async () => {
      if (!session) return;
      const r = await stepOsState(session, osState, cmd);
      osState = r.state;
      appendEntry(cmd, r.output);
      render();
    });
  }

  document.querySelectorAll(".tabs button").forEach((btn) => {
    btn.addEventListener("click", () => {
      document.querySelectorAll(".tabs button").forEach((b) => b.classList.remove("active"));
      btn.classList.add("active");
      activeTab = btn.dataset.tab;
      render();
    });
  });

  document.querySelectorAll(".scenarios button").forEach((btn) => {
    btn.addEventListener("click", async () => {
      const cmds = (btn.dataset.cmds || "").split(";;").map((s) => s.trim()).filter(Boolean);
      // Enqueue the whole scenario synchronously so other clicks or typed commands cannot land in the middle.
      await Promise.all(cmds.map((c) => runCmd(c)));
      const tb = btn.dataset.tab ? document.querySelector(`.tabs button[data-tab="${btn.dataset.tab}"]`) : null;
      if (tb) tb.click();
    });
  });

  function submitInput() {
    const v = cmdInput.value.trim();
    cmdInput.value = "";
    if (!v) return;
    history.push(v);
    if (history.length > limits.maxHistory) history.shift();
    histIdx = history.length;
    runCmd(v);
  }

  if (cmdSend) {
    cmdSend.addEventListener("click", submitInput);
  }

  cmdInput.addEventListener("keydown", (ev) => {
    if (ev.key === "Enter") {
      submitInput();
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
    session = createOsSession(await loadAlienOsWasm());
    const boot = await bootOsState(session);
    if (!boot.ok) throw new Error(boot.output);
    osState = boot.state;
    appendEntry("", boot.output);
    render();
    const preset = typeof window !== "undefined" ? resolveDemoPreset(window.location?.search ?? "") : null;
    if (preset) {
      const tb = document.querySelector(`.tabs button[data-tab="${preset.tab}"]`);
      if (tb) tb.click();
      await Promise.all(preset.cmds.map((c) => runCmd(c)));
    }
    if (typeof window !== "undefined" && window.matchMedia?.("(pointer: fine)")?.matches) cmdInput.focus();
  } catch (err) {
    appendEntry("", `BOOT ERROR: ${err.message}`);
  }
}

if (typeof document !== "undefined") main();
