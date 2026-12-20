// examples/alien_os/web/os_demo.mjs
// Zero-server browser frontend for the AlienOS WebAssembly microkernel demo.
// Text-only DOM rendering (no HTML-parsing sinks), bounds-checked Wasm memory, and browser-owned snapshots.

const TE = new TextEncoder(), TD = new TextDecoder("utf-8", { fatal: true });
export const limits = Object.freeze({
  maxRequestBytes: 2 * 1024 * 1024, maxResponseBytes: 4 * 1024 * 1024,
  maxRememberedCapacity: 2 * 1024 * 1024, maxCommandBytes: 65536, maxTermEntries: 500, maxHistory: 200,
});

function decodeBase64(b64) {
  const bin = atob(b64), out = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
  return out;
}

const shellCommands = [
  "help", "status", "ps", "objects", "caps", "frames", "ipc", "audit", "ls", "cat", "write", "grant",
  "check-cap", "revoke-obj", "revoke-slot", "alloc", "ipc-send", "read-frame", "uam-demo", "crash",
  "mir-demo", "tick", "reset", "apps", "run app-cat", "run app-pipe", "run app-monitor",
  "capstone-boot", "cap boot", "cap vtpm-boot", "cap vtpm-lab", "cap pq-lab", "cap pq-status", "cap pq-attack",
  "cap consent", "cap export", "cap ks-mint", "cap ks-seal", "cap ks-commit", "cap ks-recover",
  "cap neg-rollback", "cap neg-unseal", "cap aosw-audit", "cap aosw-neg", "cap status",
];

export function completeCommand(partial) {
  const hits = shellCommands.filter((c) => c.startsWith(partial));
  if (hits.length === 0) return partial;
  let prefix = hits[0];
  for (const h of hits) while (!h.startsWith(prefix)) prefix = prefix.slice(0, -1);
  return hits.length === 1 ? `${prefix} ` : prefix;
}

export class WasmTrapError extends Error {
  constructor(cause, recovered) {
    super(`${cause?.name ?? "Error"}: ${cause?.message ?? String(cause)}`);
    this.name = "WasmTrapError"; this.cause = cause; this.recovered = recovered;
  }
}

const poisoned = new WeakSet();
export const isPoisoned = (exp) => poisoned.has(exp);
const isWasmTrap = (err) => err instanceof WebAssembly.RuntimeError
  || (err instanceof RangeError && /call stack|stack size/i.test(err.message))
  || (err?.name === "InternalError" && /recursion/i.test(err?.message ?? ""));

export function checkRegion(memory, ptr, len) {
  if (!Number.isSafeInteger(len) || len < 0) throw new RangeError(`invalid wasm length ${len}`);
  if (typeof ptr !== "number" || !Number.isInteger(ptr) || ptr < -0x80000000 || ptr > 0xffffffff) throw new TypeError(`invalid wasm pointer ${String(ptr)}`);
  const base = ptr >>> 0, size = memory.buffer.byteLength;
  if (base === 0 || base > size || len > size - base) throw new RangeError(`wasm region [${base}, +${len}) outside ${size}-byte linear memory`);
  return base;
}

const viewRegion = (memory, base, len) => new Uint8Array(memory.buffer, checkRegion(memory, base, len), len);
let outputCapacity = 65536;

export function callWasm(exp, fn, payloadBytes = null) {
  const { memory, alien_wasm_alloc: alloc, alien_wasm_free: free } = exp;
  if (!(memory instanceof WebAssembly.Memory) || typeof alloc !== "function" || typeof free !== "function" || typeof fn !== "function") {
    throw new TypeError("AlienOS Wasm exports are incomplete");
  }
  const inLen = payloadBytes?.length ?? 0;
  if (inLen > limits.maxRequestBytes) throw new Error("request exceeds 2 MiB");
  const inCap = Math.max(1, inLen);
  let inPtr = 0, outPtr = 0, cap = outputCapacity, freeOk = true;
  const take = (n, what) => {
    const p = alloc(n);
    if (!p) throw new Error(`wasm alloc OOM (${what})`);
    try {
      const base = checkRegion(memory, p, n);
      if (inPtr && base < inPtr + inCap && inPtr < base + n) throw new RangeError("wasm allocator returned overlapping buffers");
      return base;
    } catch (err) { freeOk = false; poisoned.add(exp); throw err; }
  };
  const invoke = () => {
    const rawRc = payloadBytes === null ? fn(outPtr, BigInt(cap)) : fn(inPtr, BigInt(inLen), outPtr, BigInt(cap));
    if (typeof rawRc !== "bigint" && typeof rawRc !== "number") throw new Error(`invalid wasm return type ${typeof rawRc}`);
    return Number(rawRc);
  };
  try {
    if (payloadBytes !== null) { inPtr = take(inCap, "in"); viewRegion(memory, inPtr, inLen).set(payloadBytes); }
    outPtr = take(cap, "out");
    let rc = invoke();
    if (rc <= -2) {
      const need = -rc - 1;
      if (!Number.isSafeInteger(need) || need <= cap || need > limits.maxResponseBytes) throw new Error(`invalid wasm resize length ${need}`);
      const old = outPtr; outPtr = 0; free(old, cap); cap = need; outPtr = take(cap, "resize");
      rc = invoke();
      if (rc !== need) throw new Error(`inconsistent wasm resize result ${rc}`);
    }
    if (!Number.isSafeInteger(rc) || rc <= 0 || rc > cap) throw new Error(`wasm error rc=${rc}`);
    outputCapacity = Math.min(limits.maxRememberedCapacity, cap);
    return TD.decode(viewRegion(memory, outPtr, rc));
  } catch (err) {
    if (!isWasmTrap(err)) throw err;
    let recovered = false;
    try {
      if (typeof exp.alien_wasm_reset === "function") {
        exp.alien_wasm_reset(); recovered = true;
      }
    } catch { recovered = false; }
    if (!recovered) { freeOk = false; poisoned.add(exp); }
    throw new WasmTrapError(err, recovered);
  } finally {
    if (freeOk) {
      for (const [p, n] of [[outPtr, cap], [inPtr, inCap]]) {
        if (p) { try { free(p, n); } catch { poisoned.add(exp); } }
      }
    }
  }
}

export function requireExports(exp) {
  if (!(exp.memory instanceof WebAssembly.Memory)) throw new TypeError("AlienOS Wasm must export memory");
  for (const name of ["alien_wasm_alloc", "alien_wasm_free", "alien_wasm_reset", "os_boot_json", "os_step_json"]) {
    if (typeof exp[name] !== "function") throw new TypeError(`AlienOS Wasm must export ${name}`);
  }
  return exp;
}

async function instantiateChecked(module) {
  const exp = requireExports((await WebAssembly.instantiate(module, {})).exports);
  if (typeof exp.alien_lib_init === "function") {
    const irc = exp.alien_lib_init();
    if (irc !== 0) throw new Error(`alien_lib_init failed: ${irc}`);
  }
  return exp;
}

export async function loadAlienOsWasm() {
  const inline = typeof window !== "undefined" ? window.__ALIEN_OS_WASM_B64__ : undefined;
  let bytes;
  if (typeof inline === "string") bytes = decodeBase64(inline);
  else {
    const res = await fetch("./alien_os.wasm");
    if (!res.ok) throw new Error(`Failed to fetch alien_os.wasm (${res.status})`);
    bytes = new Uint8Array(await res.arrayBuffer());
  }
  const module = await WebAssembly.compile(bytes);
  if (WebAssembly.Module.imports(module).length !== 0) throw new Error("AlienOS Wasm must not require imports");
  return { exp: await instantiateChecked(module), module, wasmBytes: bytes.length };
}

export const createOsSession = (loaded) => ({
  exp: loaded.exp, module: loaded.module, wasmBytes: loaded.wasmBytes, traps: 0, resets: 0, reinstantiations: 0,
});

function parseResponse(raw) {
  const resp = JSON.parse(raw);
  if (!resp || typeof resp !== "object" || Array.isArray(resp) || typeof resp.ok !== "boolean" || typeof resp.output !== "string") {
    throw new Error("malformed wasm response");
  }
  if (resp.ok && (!resp.state || typeof resp.state !== "object" || Array.isArray(resp.state))) throw new Error("wasm response lacks a state");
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

export const bootOsState = (session) => runStep(session, null, null, (exp) => exp.os_boot_json);

export function stepOsState(session, state, cmd) {
  if (typeof cmd !== "string") return Promise.resolve({ state, output: "ERR_ARG: command must be a string", ok: false });
  if (TE.encode(cmd).length > limits.maxCommandBytes) return Promise.resolve({ state, output: "ERR_SIZE: command exceeds 65536 bytes", ok: false });
  const req = state === null ? { cmd } : { state, cmd };
  return runStep(session, TE.encode(JSON.stringify(req)), state, (exp) => exp.os_step_json);
}

export function serialQueue(onError) {
  let tail = Promise.resolve();
  return (task) => (tail = tail.then(task).catch(onError));
}

// Safe text-only DOM construction (controls/bidi rendered as visible [U+XXXX]).
const isObj = (x) => x !== null && typeof x === "object";
const txt = (v) => (v === undefined || v === null ? "" : String(v));
const unsafeText = /[\u0000-\u0008\u000b\u000c\u000e-\u001f\u007f-\u009f\u061c\u200e\u200f\u2028-\u202e\u2066-\u2069]/g;
export const visibleText = (v) => txt(v).replace(unsafeText, (c) => `[U+${c.codePointAt(0).toString(16).toUpperCase().padStart(4, "0")}]`);

export function el(doc, tag, cls, ...kids) {
  const node = doc.createElement(tag);
  if (cls) node.className = cls;
  for (const k of kids) {
    if (k === null || k === undefined || k === false) continue;
    node.append(typeof k === "string" || typeof k === "number" ? doc.createTextNode(visibleText(k)) : k);
  }
  return node;
}

const table = (doc, headers, rows) => el(doc, "table", "",
  el(doc, "thead", "", el(doc, "tr", "", ...headers.map((h) => el(doc, "th", "", h)))),
  el(doc, "tbody", "", ...rows.map((cells) => el(doc, "tr", "", ...cells.map((c) => el(doc, "td", "", c))))));
const strong = (doc, v) => el(doc, "strong", "", txt(v));
const pill = (doc, cls, v) => el(doc, "span", `pill ${cls}`, txt(v));
const title = (doc, s) => el(doc, "div", "section-title", s);
const tableSection = (doc, heading, headers, rows) => [title(doc, heading), table(doc, headers, rows)];
const values = (o) => (isObj(o) ? Object.values(o) : []);
const byId = (a, b) => txt(a?.id).localeCompare(txt(b?.id));
const idNum = (x) => Number(txt(x?.id).slice(1));
const fmtRights = (m) => [..."RWXSVGKI"].map((ch, i) => (m & (1 << i) ? ch : "-")).join("") + ` (${txt(m)})`;
const listOrEmpty = (doc, items, cls, emptyMsg) => (items.length === 0
  ? el(doc, "div", "empty-note", emptyMsg)
  : el(doc, "div", "", ...items.map((line) => el(doc, "div", `audit-item ${cls}`, line))));
const labRow = (doc, label, badgeNode, extraCls = "") =>
  el(doc, "div", extraCls ? `vtpm-lab-row ${extraCls}` : "vtpm-lab-row", el(doc, "span", "", label), badgeNode);
const renderLabCard = (doc, cls, heading, badgePill, note, rows, actions) => el(doc, "section", cls,
  el(doc, "div", "vtpm-lab-head", strong(doc, heading), badgePill),
  note ? el(doc, "div", "empty-note", note) : null,
  el(doc, "div", "vtpm-lab-rows", ...rows),
  el(doc, "div", "vtpm-lab-actions", ...actions));

function actionBtn(doc, cls, label, onRunCmds, getCmds) {
  const b = el(doc, "button", cls, label);
  b.type = "button";
  if (typeof onRunCmds === "function" && typeof b.addEventListener === "function") {
    b.addEventListener("click", () => onRunCmds(typeof getCmds === "function" ? getCmds() : getCmds));
  }
  return b;
}

function computeLiveSlots(caps) {
  const live = new Map();
  for (const c of caps) live.set(c?.id, c?.active === true && (!c?.parent || live.get(c.parent) === true));
  return live;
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
  const files = st.fs && typeof st.fs === "object" ? Object.entries(st.fs).sort() : [];
  return [
    ...tableSection(doc, "Hardware-Isolated Domains (MMU + IOMMU)", ["Domain", "Role", "Supervisor", "Status", "Restarts", "Heap"], doms.map((d) => [
      strong(doc, d?.name), txt(d?.role), txt(d?.supervisor), pill(doc, "pill-ok", d?.status),
      d?.restarts > 0 ? pill(doc, "pill-warn", d.restarts) : "0", `${txt(d?.heap_kb)} KiB`,
    ])),
    ...tableSection(doc, "RamFS Files (Capability-Gated Object o1)", ["Path", "Content"], files.map(([p, v]) => [strong(doc, p), txt(v)])),
  ];
}

function capNodes(doc, st) {
  const objs = st.objects && typeof st.objects === "object" ? st.objects : {};
  const caps = values(st.caps).sort((a, b) => idNum(a) - idNum(b));
  const liveSlots = computeLiveSlots(caps);
  return [
    ...tableSection(doc, "Authoritative ObjectTable (64-bit Monotonic Epochs)", ["Obj", "Kind", "Name", "Owner", "Epoch"],
      values(objs).sort(byId).map((o) => [strong(doc, o?.id), txt(o?.kind), txt(o?.name), txt(o?.owner), pill(doc, "pill-info", `ep=${txt(o?.epoch)}`)])),
    ...tableSection(doc, "CapTable Slots (Monotonic Attenuation & Epoch Validation)", ["Cap", "Owner", "Obj", "Cap Ep", "Rights", "State"], caps.map((c) => {
      const obj = Object.hasOwn(objs, txt(c?.obj_id)) ? objs[c.obj_id] : null;
      const valid = obj?.active === true && c?.obj_epoch === obj.epoch;
      const badge = !liveSlots.get(c?.id) ? pill(doc, "pill-bad", "SLOT REVOKED")
        : !valid ? pill(doc, "pill-bad", "STALE EPOCH") : pill(doc, "pill-ok", "VALID");
      return [strong(doc, c?.id), txt(c?.owner), txt(c?.obj_id), txt(c?.obj_epoch), fmtRights(c?.rights), badge];
    })),
  ];
}

function frameNodes(doc, st) {
  const frames = values(st.frames).sort(byId), ipcs = Array.isArray(st.ipc) ? st.ipc : [];
  const cls = (s) => (s === "moved" ? "pill-info" : s === "reclaimed" ? "pill-warn" : "pill-ok");
  return [
    ...tableSection(doc, "Physical 4 KiB Frames (Linear Ownership & Tombstones)", ["Frame", "Owner", "State", "Moves", "Tombstone", "Label"], frames.map((f) => [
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
    ...logs.map((line) => el(doc, "div", `audit-item ${/FAULT|ERR_|TRAP|DENY|REVOKE/.test(line) ? "fault" : /IPC/.test(line) ? "ipc" : "ok"}`, line)),
  ];
}

const mkPreset = (tab, ...cmds) => Object.freeze({ tab, cmds: Object.freeze(cmds) });

export const demoPresets = Object.freeze({
  "vtpm-boot": mkPreset("capstone", "cap vtpm-boot", "cap ks-mint", "cap ks-seal export.log", "cap ks-commit export.log", "cap status"),
  "vtpm-lab": mkPreset("capstone", "cap vtpm-boot", "cap ks-mint", "cap ks-commit export.log", "cap vtpm-lab", "cap status"),
  "pq-lab": mkPreset("capstone", "cap vtpm-boot", "cap pq-lab", "cap pq-status"),
  "aosw-audit": mkPreset("capstone", "cap vtpm-boot", "cap ks-recover", "cap ks-mint", "cap ks-commit export.log", "cap aosw-audit"),
  "aosw-neg": mkPreset("capstone", "cap vtpm-boot", "cap aosw-neg", "cap status"),
  consent: mkPreset("capstone", "cap boot", "cap consent sunset 450", "cap status"),
  export: mkPreset("capstone", "cap boot", "cap consent sunset 450", "cap export h1 10.42.0.1 alien-pic", "cap status"),
  status: mkPreset("capstone", "cap vtpm-boot", "cap status"),
});

export function resolveDemoPreset(search) {
  if (typeof search !== "string" || !search) return null;
  const name = new URLSearchParams(search).get("demo");
  return typeof name === "string" && Object.hasOwn(demoPresets, name) ? demoPresets[name] : null;
}

export function evaluateAoswAudit(st) {
  const cs = st?.capstone;
  if (!isObj(cs) || cs.booted !== 1) return { status: "NOT_BOOTED", findings: ["Capstone not booted"] };
  const v21 = isObj(cs.v21) ? cs.v21 : null, findings = [];
  const svn = Number(cs.svn ?? 0), floor = Number(cs.floor ?? 0);
  const effSvn = v21 ? Number(v21.nv_ctr_svn ?? 0) - Number(v21.svn_base ?? 0) : svn;
  const s6 = v21?.vtpm_stage === "S6" && v21?.pcr12_closed === 1;
  if (svn < floor || effSvn < floor) findings.push("ERR_WOS_LAUNCH: svn/eff_svn below floor");
  if (!s6) findings.push(`ERR_WOS_LAUNCH: vTPM not S6/PCR12 closed (stage=${txt(v21?.vtpm_stage ?? "none")})`);
  const objs = isObj(st?.objects) ? st.objects : {}, caps = values(st?.caps).sort((a, b) => idNum(a) - idNum(b));
  const liveSlots = computeLiveSlots(caps);
  for (const c of caps) {
    if (!liveSlots.get(c?.id) || c?.owner !== "sandbox") continue;
    const obj = Object.hasOwn(objs, txt(c?.obj_id)) ? objs[c.obj_id] : null;
    if (obj?.active === true && c?.obj_epoch === obj.epoch && (Number(c?.rights ?? 0) & 254) !== 0) {
      findings.push(`ERR_WOS_CONTAIN: sandbox holds privileged cap ${txt(c?.id)}`); break;
    }
  }
  if (v21) { const kn = Number(v21.ks_next ?? 1); if (kn === 1 ? v21.ks_cap !== "" : v21.ks_cap !== `ks${kn - 1}`) findings.push("ERR_WOS_CONTAIN: KeystoreCap mismatch"); }
  if (Number(cs.dom_hwm ?? 1) > 1 || Number(cs.dom_sinks ?? 0) !== 23) findings.push(`ERR_WOS_FLOW: alien-pic dom_hwm=${txt(cs.dom_hwm)} sinks=${txt(cs.dom_sinks)}`);
  if (s6) {
    const fgen = Number(v21.fresh_gen ?? 0), wctr = Number(v21.write_ctr ?? 0), blks = Array.isArray(v21.sealed_blocks) ? v21.sealed_blocks.length : -1;
    if (fgen < 1 || v21.cow_phase !== "IDLE" || wctr !== fgen + 2 || Number(v21.hw_frozen ?? 0) !== 0 || blks !== Math.min(20, Math.max(0, fgen - 1))) {
      findings.push(`ERR_WOS_EPOCH: V2.1 freshness/CoW incoherent (phase=${txt(v21.cow_phase)}, hw_frozen=${txt(v21.hw_frozen ?? 0)})`);
    }
  }
  for (const d of values(st?.domains)) if (d?.status !== "running") { findings.push(`ERR_WOS_DOMAIN: domain ${txt(d?.name)} status=${txt(d?.status)}`); break; }
  return { status: findings.length === 0 ? "PASS" : "FAIL", findings };
}

function vtpmLabCard(doc, st, onRunCmds) {
  const cs = isObj(st?.capstone) ? st.capstone : null, v21 = isObj(cs?.v21) ? cs.v21 : null;
  const s6 = cs?.booted === 1 && v21?.vtpm_stage === "S6" && v21?.pcr12_closed === 1, frozen = Number(v21?.hw_frozen ?? 0) === 1;
  const lr = isObj(v21?.lab_results) ? v21.lab_results : null;
  const specs = [
    ["pcr12", "PCR 12 Close-Before-Init (TPM2_Startup + TPM2_Unseal)", "TPM_RC_POLICY_FAIL", "PCR 12 Unseal"],
    ["replay", "NEG-11b AOSKBLK1 Replay (stale wctr/Merkle)", frozen ? "AOS_EAOSK_STALE · hw_frozen=1" : "AOS_EAOSK_STALE", "NEG-11b Replay"],
    ["downgrade", "NEG-10a V1<->V2.1 Downgrade", "ERR_TPM_FAULT / ERR_CORRUPT", "NEG-10a Downgrade"],
  ];
  const n = specs.filter(([k]) => lr?.[k] === "blocked").length;
  const labBtn = (label, sub) => actionBtn(doc, "vtpm-lab-btn", label, onRunCmds, () => [
    ...(s6 ? [] : ["cap vtpm-boot", "cap ks-mint", "cap ks-commit export.log"]), sub ? `cap vtpm-lab ${sub}` : "cap vtpm-lab",
  ]);
  return renderLabCard(doc, "vtpm-lab-card", "V2.1 vTPM CRB + AOSKBLK1 Attack Lab",
    pill(doc, frozen ? "pill-bad" : n === 3 ? "pill-ok" : "pill-info", frozen ? `${n}/3 blocked · hw_frozen=1` : `${n}/3 blocked`),
    null,
    specs.map(([k, label, code]) => labRow(doc, label, lr?.[k] === "blocked" ? pill(doc, "pill-ok", `BLOCKED · ${code}`) : pill(doc, s6 ? "pill-info" : "pill-warn", s6 ? "READY" : "NEEDS S6"))),
    [labBtn("Run All 3 Attacks", ""), ...specs.map(([k, , , btnLabel]) => labBtn(btnLabel, k))]);
}

const PQ_ATTACK_SPEC = [
  ["neg13-ed-flip", "NEG-13 Ed25519 Leg Tampered (sim)", "ERR_SIG", "Ed25519 Flip"],
  ["neg13-pq-flip", "NEG-13 ML-DSA-65 3,309B 1-bit Flip (sim)", "ERR_PQ_SIG", "ML-DSA Flip"],
  ["neg13-bad-ctx", "NEG-13 Wrong FIPS 204 ctx=AOSTS2 (sim)", "ERR_PQ_SIG", "Bad Context"],
  ["neg13-wrong-role", "NEG-13 Platform-Role Key Only (sim)", "ERR_SIG", "Wrong Role"],
  ["neg13-dup-vv", "NEG-13 Duplicate key_id (valid+valid)", "ERR_CORRUPT", "Dup V+V"],
  ["neg13-dup-vi", "NEG-13 Duplicate key_id (valid+invalid)", "ERR_CORRUPT", "Dup V+I"],
];

const quickLabPills = (doc, onRunCmds) => el(doc, "div", "lab-quick-pills",
  actionBtn(doc, "lab-pill-btn danger", "vTPM Lab", onRunCmds, ["cap vtpm-boot", "cap ks-recover", "cap ks-mint", "cap ks-commit export.log", "cap vtpm-lab", "cap status"]),
  actionBtn(doc, "lab-pill-btn danger", "PQ Lab", onRunCmds, ["cap vtpm-boot", "cap pq-lab", "cap pq-status"]),
  actionBtn(doc, "lab-pill-btn", "AOSW1", onRunCmds, ["cap vtpm-boot", "cap ks-recover", "cap ks-mint", "cap ks-commit export.log", "cap aosw-audit"]));

function pqLabCard(doc, st, onRunCmds) {
  const cs = isObj(st?.capstone) ? st.capstone : null, booted = cs?.booted === 1;
  const pq = isObj(cs?.pq_lab) ? cs.pq_lab : null, cases = isObj(pq?.cases) ? pq.cases : null;
  const pcr13 = Number(pq?.pcr13_pq ?? 0), pqSvn = Number(pq?.svn ?? 0);
  const n = PQ_ATTACK_SPEC.filter(([k, , want]) => cases?.[k] === want).length;
  const pqBtn = (label, cmd) => actionBtn(doc, "pq-lab-btn", label, onRunCmds, () => (booted ? [cmd] : ["cap vtpm-boot", cmd]));
  const idlePill = () => pill(doc, booted ? "pill-info" : "pill-warn", booted ? "READY" : "NEEDS BOOT");
  return renderLabCard(doc, "pq-lab-card", "C-PQ1 Hybrid NEG-13 Attack Lab (Sim Leg Verdicts)",
    pill(doc, n === 6 && pcr13 === 1 ? "pill-ok" : "pill-info", `${n}/6 attacks blocked · PCR13 pq=${pcr13}`),
    "Deterministic §2.5 C-PQ1 state-machine leg-verdict simulation (live ML-DSA-65 crypto runs in make test-os-capstone-pq on KVM and make test-os-unified-a64 on qemu-aarch64).",
    [
      labRow(doc, "valid-hybrid (Ed25519 + ML-DSA-65 sim legs, ctx=AOSTS1)",
        cases?.["valid-hybrid"] === "admit" ? pill(doc, "pill-ok", `ADMIT · svn=${pqSvn}`) : idlePill(), "pq-lab-row-ok"),
      ...PQ_ATTACK_SPEC.map(([k, label, want]) => labRow(doc, label, cases?.[k] === want ? pill(doc, "pill-ok", `BLOCKED · ${cases[k]}`) : idlePill())),
    ],
    [pqBtn("Run All 7 PQ Cases", "cap pq-lab"), pqBtn("Valid Hybrid", "cap pq-attack valid-hybrid"),
      ...PQ_ATTACK_SPEC.map(([k, , , btnLabel]) => pqBtn(btnLabel, `cap pq-attack ${k}`))]);
}

function capstoneNodes(doc, st, onRunCmds) {
  const cs = st.capstone;
  if (!cs || typeof cs !== "object") {
    return [
      quickLabPills(doc, onRunCmds), vtpmLabCard(doc, st, onRunCmds), pqLabCard(doc, st, onRunCmds),
      title(doc, "Capstone V2 & V2.1 Vertical Slice"),
      el(doc, "div", "empty-note", "Not booted yet. Tap a lab pill above or type 'cap vtpm-boot'."),
    ];
  }
  const v21 = cs.v21 && typeof cs.v21 === "object" ? cs.v21 : null;
  const pqCases = cs.pq_lab?.cases && typeof cs.pq_lab.cases === "object" ? cs.pq_lab.cases : null;
  const pqActive = pqCases !== null && Object.values(pqCases).some((v) => typeof v === "string" && v !== "");
  const labCards = pqActive ? [pqLabCard(doc, st, onRunCmds), vtpmLabCard(doc, st, onRunCmds)]
    : [vtpmLabCard(doc, st, onRunCmds), pqLabCard(doc, st, onRunCmds)];
  const hs = values(cs.handles).sort(byId);
  const rev = (a) => (Array.isArray(a) ? a : []).slice().reverse().map(txt);
  const exps = rev(cs.exports), dens = rev(cs.denials), blks = rev(v21?.sealed_blocks);
  const wosDenials = dens.filter((d) => d.includes("ERR_WOS_")).length, s6 = v21?.vtpm_stage === "S6";
  const effSvn = v21 ? Number(v21.nv_ctr_svn ?? 2) - Number(v21.svn_base ?? 0) : Number(cs.svn ?? 2);
  const audit = evaluateAoswAudit(st);
  const auditPill = audit.status === "PASS" ? pill(doc, "pill-ok", "6/6 PASS (20 roots)")
    : audit.status === "NOT_BOOTED" ? pill(doc, "pill-warn", "NOT BOOTED") : pill(doc, "pill-bad", `FAIL (${audit.findings.length})`);
  return [
    quickLabPills(doc, onRunCmds), ...labCards,
    ...tableSection(doc, "Whole-OS Proven Access (AOSW1 / AOSWS1 · Live State Audit)", ["Audit", "Containment", "Provenance", "Epoch (AOSWS1)", "WOS Denials"], [[
      auditPill, pill(doc, "pill-info", s6 ? "init KS / NoPriv" : "NoPriv"),
      pill(doc, cs.dom_hwm > 1 ? "pill-bad" : "pill-ok", `hwm=${txt(cs.dom_hwm)}`),
      strong(doc, s6 ? `gen=${txt(v21.fresh_gen)} (S6)` : "pre-S6"),
      wosDenials > 0 ? pill(doc, "pill-warn", `${wosDenials} ERR_WOS`) : pill(doc, "pill-ok", "0"),
    ]]),
    ...(audit.status === "FAIL" ? [el(doc, "div", "", ...audit.findings.map((f) => el(doc, "div", "audit-item fault", f)))] : []),
    ...tableSection(doc, "Stage-1 FloorPort & Domain Provenance (alien-pic)", ["SVN", "FloorPort", "Space Epoch", "dom_hwm", "sinks", "CoW Logs"], [[
      pill(doc, cs.booted === 1 ? "pill-ok" : "pill-warn", cs.booted === 1 ? `svn=${txt(cs.svn)}` : "pre-boot"),
      pill(doc, "pill-ok", `1 -> ${txt(cs.floor)}`), pill(doc, "pill-info", `Space-${txt(cs.space_epoch)}`),
      pill(doc, cs.dom_hwm > 1 ? "pill-bad" : "pill-ok", `hwm=${txt(cs.dom_hwm)}`), txt(cs.dom_sinks), strong(doc, txt(cs.cow_count)),
    ]]),
    ...(v21 ? [
      ...tableSection(doc, "Capstone V2.1: vTPM 2.0 (0xd0005000) & KeystoreCap (OBJ_KEYSTORE=14)", ["vTPM Stage", "PCR 12/13", "Marker SVN", "KeystoreCap", "TPM_H_FRESH", "CoW Phase"], [[
        pill(doc, s6 ? "pill-ok" : "pill-warn", txt(v21.vtpm_stage)),
        pill(doc, v21.pcr12_closed === 1 ? "pill-ok" : "pill-warn", v21.pcr12_closed === 1 ? "CLOSED" : "OPEN"),
        pill(doc, "pill-info", `eff=${txt(effSvn)}`),
        v21.ks_cap ? pill(doc, "pill-ok", `${txt(v21.ks_cap)} (R3)`) : el(doc, "span", "empty-note", "(none)"),
        strong(doc, `gen=${txt(v21.fresh_gen)} / w=${txt(v21.write_ctr)}`),
        Number(v21.hw_frozen ?? 0) === 1 ? pill(doc, "pill-bad", "FROZEN (hw_frozen=1)")
          : pill(doc, v21.cow_phase === "SEALED" ? "pill-warn" : "pill-info", txt(v21.cow_phase)),
      ]]),
      title(doc, "Region-3 AOSKBLK1 Encrypted CoW Sectors (AES-256-GCM-SIV)"),
      listOrEmpty(doc, blks, "ipc", "No AOSKBLK1 blocks committed yet. Run 'cap vtpm-boot', 'cap ks-mint', 'cap ks-commit'."),
    ] : []),
    title(doc, "One-Shot Owner-Bound Cap32 Handles (AOSD1)"),
    hs.length === 0
      ? el(doc, "div", "empty-note", "No Cap32 handles minted yet. Run 'cap consent sunset 450' (simulated 400 ms Root-11 quiet interval).")
      : table(doc, ["Handle", "File", "Class", "Owner", "Gen/Ep", "State"], hs.map((h) => [
        strong(doc, h?.id), txt(h?.file), pill(doc, h?.cls > 1 ? "pill-bad" : "pill-ok", `cls=${txt(h?.cls)}`),
        txt(h?.owner), `${txt(h?.gen)}/${txt(h?.epoch)}`, pill(doc, h?.state === "live" ? "pill-ok" : "pill-warn", txt(h?.state)),
      ])),
    title(doc, "Space-3 CoW export.log (AOSRCPT1 Receipts)"),
    listOrEmpty(doc, exps, "ok", "No LAN exports persisted yet."),
    title(doc, "Denial Audit Trail (AOSD1 / AOSN1 / NEG-11 / NEG-12)"),
    listOrEmpty(doc, dens, "fault", "Zero denials recorded."),
  ];
}

const TAB_RENDERERS = { domains: domainNodes, capstone: capstoneNodes, caps: capNodes, frames: frameNodes };
export const inspectorNodes = (doc, st, tab, onRunCmds = null) =>
  (st === null || typeof st !== "object" ? [] : (Object.hasOwn(TAB_RENDERERS, tab) ? TAB_RENDERERS[tab] : auditNodes)(doc, st, onRunCmds));

async function main() {
  const byIdEl = (id) => document.getElementById(id);
  const termOut = byIdEl("term-output"), cmdInput = byIdEl("cmd-input"), cmdSend = byIdEl("cmd-send");
  const statsBar = byIdEl("stats-bar"), inspBody = byIdEl("inspector-body");
  let activeTab = "domains", osState = null, session = null, histIdx = 0;
  const history = [];

  function appendEntry(cmd, out) {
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
    inspBody.replaceChildren(...inspectorNodes(document, osState, activeTab, (cmds) => { Promise.all(cmds.map(runCmd)); }));
  }

  const enqueue = serialQueue((err) => appendEntry("", `UI ERROR: ${err.message}`));
  const runCmd = (cmd) => enqueue(async () => {
    if (!session) return;
    const r = await stepOsState(session, osState, cmd);
    osState = r.state; appendEntry(cmd, r.output); render();
  });

  document.querySelectorAll(".tabs button").forEach((btn) => btn.addEventListener("click", () => {
    document.querySelectorAll(".tabs button").forEach((b) => b.classList.remove("active"));
    btn.classList.add("active"); activeTab = btn.dataset.tab; render();
  }));

  document.querySelectorAll(".scenarios button").forEach((btn) => btn.addEventListener("click", async () => {
    await Promise.all((btn.dataset.cmds || "").split(";;").map((s) => s.trim()).filter(Boolean).map(runCmd));
    if (btn.dataset.tab) document.querySelector(`.tabs button[data-tab="${btn.dataset.tab}"]`)?.click();
  }));

  function submitInput() {
    const v = cmdInput.value.trim();
    cmdInput.value = "";
    if (!v) return;
    history.push(v);
    if (history.length > limits.maxHistory) history.shift();
    histIdx = history.length; runCmd(v);
  }
  cmdSend?.addEventListener("click", submitInput);
  cmdInput.addEventListener("keydown", (ev) => {
    if (ev.key === "Enter") submitInput();
    else if (ev.key === "Tab") { cmdInput.value = completeCommand(cmdInput.value.trimStart()); ev.preventDefault(); }
    else if (ev.key === "ArrowUp") { if (histIdx > 0) cmdInput.value = history[--histIdx]; ev.preventDefault(); }
    else if (ev.key === "ArrowDown") { cmdInput.value = histIdx < history.length - 1 ? history[++histIdx] : (histIdx = history.length, ""); ev.preventDefault(); }
  });
  try {
    session = createOsSession(await loadAlienOsWasm());
    const boot = await bootOsState(session);
    if (!boot.ok) throw new Error(boot.output);
    osState = boot.state; appendEntry("", boot.output); render();
    const preset = typeof window !== "undefined" ? resolveDemoPreset(window.location?.search ?? "") : null;
    if (preset) { document.querySelector(`.tabs button[data-tab="${preset.tab}"]`)?.click(); await Promise.all(preset.cmds.map(runCmd)); }
    if (typeof window !== "undefined" && window.matchMedia?.("(pointer: fine)")?.matches) cmdInput.focus();
  } catch (err) { appendEntry("", `BOOT ERROR: ${err.message}`); }
}

if (typeof document !== "undefined") main();
