// examples/alien_os/web/os_demo.mjs -- Thin browser frontend for AlienOS Wasm microkernel demo.
// Text-only DOM rendering (no HTML-parsing sinks), bounds-checked Wasm memory, Pure-Alien view-model & audit.
const TE = new TextEncoder(), TD = new TextDecoder("utf-8", { fatal: true });
export const limits = Object.freeze({ maxRequestBytes: 2 * 1024 * 1024, maxResponseBytes: 4 * 1024 * 1024, maxRememberedCapacity: 2 * 1024 * 1024, maxCommandBytes: 65536, maxTermEntries: 500, maxHistory: 200 });
const decodeB64 = (b) => { const s = atob(b), u = new Uint8Array(s.length); for (let i = 0; i < s.length; i++) u[i] = s.charCodeAt(i); return u; };
export class WasmTrapError extends Error {
  constructor(cause, recovered) { super(`${cause?.name ?? "Error"}: ${cause?.message ?? String(cause)}`); this.name = "WasmTrapError"; this.cause = cause; this.recovered = recovered; }
}
const poisoned = new WeakSet(), isTrap = (e) => e instanceof WebAssembly.RuntimeError || (e instanceof RangeError && /call stack|stack size/i.test(e.message)) || (e?.name === "InternalError" && /recursion/i.test(e?.message ?? ""));
export const isPoisoned = (exp) => poisoned.has(exp);
let activeExp = null, outputCapacity = 65536;
export function checkRegion(memory, ptr, len) {
  if (!Number.isSafeInteger(len) || len < 0) throw new RangeError(`invalid wasm length ${len}`);
  if (typeof ptr !== "number" || !Number.isInteger(ptr) || ptr < -0x80000000 || ptr > 0xffffffff) throw new TypeError(`invalid wasm pointer ${String(ptr)}`);
  const base = ptr >>> 0, size = memory.buffer.byteLength;
  if (base === 0 || base > size || len > size - base) throw new RangeError(`wasm region [${base}, +${len}) outside ${size}-byte linear memory`);
  return base;
}
const viewRegion = (m, b, l) => new Uint8Array(m.buffer, checkRegion(m, b, l), l);
export function callWasm(exp, fn, payloadBytes = null) {
  const { memory, alien_wasm_alloc: alloc, alien_wasm_free: free } = exp;
  if (!(memory instanceof WebAssembly.Memory) || typeof alloc !== "function" || typeof free !== "function" || typeof fn !== "function") throw new TypeError("AlienOS Wasm exports are incomplete");
  const inLen = payloadBytes?.length ?? 0; if (inLen > limits.maxRequestBytes) throw new Error("request exceeds 2 MiB");
  const inCap = Math.max(1, inLen); let inPtr = 0, outPtr = 0, cap = outputCapacity, freeOk = true;
  const take = (n, what) => {
    const p = alloc(n); if (!p) throw new Error(`wasm alloc OOM (${what})`);
    try { const base = checkRegion(memory, p, n); if (inPtr && base < inPtr + inCap && inPtr < base + n) throw new RangeError("wasm allocator returned overlapping buffers"); return base; }
    catch (err) { freeOk = false; poisoned.add(exp); throw err; }
  };
  const invoke = () => { const rawRc = payloadBytes === null ? fn(outPtr, BigInt(cap)) : fn(inPtr, BigInt(inLen), outPtr, BigInt(cap));
    if (typeof rawRc !== "bigint" && typeof rawRc !== "number") throw new Error(`invalid wasm return type ${typeof rawRc}`); return Number(rawRc); };
  try {
    if (payloadBytes !== null) { inPtr = take(inCap, "in"); viewRegion(memory, inPtr, inLen).set(payloadBytes); }
    outPtr = take(cap, "out"); let rc = invoke();
    if (rc <= -2) {
      const need = -rc - 1; if (!Number.isSafeInteger(need) || need <= cap || need > limits.maxResponseBytes) throw new Error(`invalid wasm resize length ${need}`);
      const old = outPtr; outPtr = 0; free(old, cap); cap = need; outPtr = take(cap, "resize"); rc = invoke();
      if (rc !== need) throw new Error(`inconsistent wasm resize result ${rc}`);
    }
    if (!Number.isSafeInteger(rc) || rc <= 0 || rc > cap) throw new Error(`wasm error rc=${rc}`);
    outputCapacity = Math.min(limits.maxRememberedCapacity, cap); return TD.decode(viewRegion(memory, outPtr, rc));
  } catch (err) {
    if (!isTrap(err)) throw err;
    let recovered = false;
    try { if (typeof exp.alien_wasm_reset === "function") { exp.alien_wasm_reset(); recovered = true; } } catch { recovered = false; } if (!recovered) { freeOk = false; poisoned.add(exp); } throw new WasmTrapError(err, recovered);
  } finally {
    if (freeOk) for (const [p, n] of [[outPtr, cap], [inPtr, inCap]]) if (p) { try { free(p, n); } catch { poisoned.add(exp); } }
  }
}
export function requireExports(exp) {
  if (!(exp.memory instanceof WebAssembly.Memory)) throw new TypeError("AlienOS Wasm must export memory");
  for (const name of ["alien_wasm_alloc", "alien_wasm_free", "alien_wasm_reset", "os_boot_json", "os_step_json"]) if (typeof exp[name] !== "function") throw new TypeError(`AlienOS Wasm must export ${name}`);
  return exp;
}
async function instantiateChecked(mod) {
  const exp = requireExports((await WebAssembly.instantiate(mod, {})).exports);
  if (typeof exp.alien_lib_init === "function") { const irc = exp.alien_lib_init(); if (irc !== 0) throw new Error(`alien_lib_init failed: ${irc}`); }
  return (activeExp = exp);
}
export async function loadAlienOsWasm() {
  const inline = typeof window !== "undefined" ? window.__ALIEN_OS_WASM_B64__ : undefined;
  let bytes; if (typeof inline === "string") bytes = decodeB64(inline);
  else { const res = await fetch("./alien_os.wasm"); if (!res.ok) throw new Error(`Failed to fetch alien_os.wasm (${res.status})`); bytes = new Uint8Array(await res.arrayBuffer()); }
  const module = await WebAssembly.compile(bytes);
  if (WebAssembly.Module.imports(module).length !== 0) throw new Error("AlienOS Wasm must not require imports");
  return { exp: await instantiateChecked(module), module, wasmBytes: bytes.length };
}
export const createOsSession = (l) => ({ exp: l.exp, module: l.module, wasmBytes: l.wasmBytes, traps: 0, resets: 0, reinstantiations: 0 });
const parseResp = (raw) => {
  const r = JSON.parse(raw);
  if (!r || typeof r !== "object" || Array.isArray(r) || typeof r.ok !== "boolean" || typeof r.output !== "string") throw new Error("malformed wasm response");
  if (r.ok && (!r.state || typeof r.state !== "object" || Array.isArray(r.state))) throw new Error("wasm response lacks a state");
  return r;
};
async function runStep(session, payload, state, pick) {
  try {
    if (!session.exp || poisoned.has(session.exp)) { session.exp = await instantiateChecked(session.module); session.reinstantiations++; }
    const r = parseResp(callWasm(session.exp, pick(session.exp), payload));
    return r.ok ? { state: r.state, output: r.output, ok: true } : { state, output: r.output, ok: false };
  } catch (err) {
    if (err instanceof WasmTrapError) { session.traps++; if (err.recovered) session.resets++;
      return { state, output: `WASM TRAP (${err.recovered ? "recovered via alien_wasm_reset" : "instance discarded"}; snapshot unchanged): ${err.message}`, ok: false }; }
    return { state, output: `WASM ERROR: ${err.message}`, ok: false };
  }
}
export const bootOsState = (session) => runStep(session, null, null, (e) => e.os_boot_json);
export function stepOsState(session, state, cmd) {
  if (typeof cmd !== "string") return Promise.resolve({ state, output: "ERR_ARG: command must be a string", ok: false });
  if (TE.encode(cmd).length > limits.maxCommandBytes) return Promise.resolve({ state, output: "ERR_SIZE: command exceeds 65536 bytes", ok: false });
  const req = state === null ? { cmd } : { state, cmd };
  return runStep(session, TE.encode(JSON.stringify(req)), state, (e) => e.os_step_json);
}
export function serialQueue(onError) { let tail = Promise.resolve(); return (task) => (tail = tail.then(task).catch(onError)); }
const isObj = (x) => x !== null && typeof x === "object", txt = (v) => (v == null ? "" : String(v)), vals = (o) => (isObj(o) ? Object.values(o) : []);
const unsafeText = /[\u0000-\u0008\u000b\u000c\u000e-\u001f\u007f-\u009f\u061c\u200e\u200f\u2028-\u202e\u2066-\u2069]/g;
export const visibleText = (v) => txt(v).replace(unsafeText, (c) => `[U+${c.codePointAt(0).toString(16).toUpperCase().padStart(4, "0")}]`);
export function el(doc, tag, cls, ...kids) {
  const n = doc.createElement(tag); if (cls) n.className = cls;
  for (const k of kids) if (k !== null && k !== undefined && k !== false) n.append(typeof k === "string" || typeof k === "number" ? doc.createTextNode(visibleText(k)) : k);
  return n;
}
const callUi = (fn, payload) => JSON.parse(callWasm(activeExp, activeExp[fn], TE.encode(payload)));
export const completeCommand = (partial) => (activeExp?.os_complete_json ? callUi("os_complete_json", txt(partial)) : txt(partial));
export const evaluateAoswAudit = (st) => (activeExp?.os_audit_json && isObj(st) ? callUi("os_audit_json", JSON.stringify(st)) : { status: "NOT_BOOTED", findings: ["Capstone not booted"] });
export const demoPresets = Object.freeze(Object.fromEntries([
  ["vtpm-boot", "cap vtpm-boot", "cap ks-mint", "cap ks-seal export.log", "cap ks-commit export.log", "cap status"],
  ["vtpm-lab", "cap vtpm-boot", "cap ks-mint", "cap ks-commit export.log", "cap vtpm-lab", "cap status"],
  ["pq-lab", "cap vtpm-boot", "cap pq-lab", "cap pq-status"], ["status", "cap vtpm-boot", "cap status"],
  ["aosw-audit", "cap vtpm-boot", "cap ks-recover", "cap ks-mint", "cap ks-commit export.log", "cap aosw-audit"],
  ["aosw-neg", "cap vtpm-boot", "cap aosw-neg", "cap status"], ["consent", "cap boot", "cap consent sunset 450", "cap status"],
  ["export", "cap boot", "cap consent sunset 450", "cap export h1 10.42.0.1 alien-pic", "cap status"],
].map(([k, ...c]) => [k, Object.freeze({ tab: "capstone", cmds: Object.freeze(c) })])));
export const resolveDemoPreset = (s) => { if (typeof s !== "string" || !s) return null; const n = new URLSearchParams(s).get("demo"); return typeof n === "string" && Object.hasOwn(demoPresets, n) ? demoPresets[n] : null; };
export const statsNodes = (doc, st, ws) => [["tick", st.tick], ["domains", vals(st.domains).length], ["caps", vals(st.caps).length], ["frames", vals(st.frames).length], ["ipc_moves", Array.isArray(st.ipc) ? st.ipc.length : 0], ["wasm",
  `${Math.round(ws / 1024)} KiB`]].map(([k, v]) => el(doc, "span", "", `${k}=`, el(doc, "strong", "", txt(v))));
const mkBtn = (d, onRun, [cls, lbl, cmds]) => { const b = el(d, "button", cls, lbl); b.type = "button"; if (typeof onRun === "function" && typeof b.addEventListener === "function") b.addEventListener("click", () => onRun(cmds));
  return b; };
const mkCell = (d, c) => (!Array.isArray(c) ? txt(c) : c[0] === "b" ? el(d, "strong", "", c[1]) : c[0] === "p" ? el(d, "span", `pill ${c[1]}`, c[2]) : el(d, "span", "empty-note", c[1]));
const VM = {
  T: (d, _, a) => el(d, "div", "section-title", a), N: (d, _, a) => el(d, "div", "empty-note", a), A: (d, _, a, b) => el(d, "div", `audit-item ${a}`, b),
  G: (d, _, a, b) => el(d, "table", "", el(d, "thead", "", el(d, "tr", "", ...a.map((h) => el(d, "th", "", h)))), el(d, "tbody", "", ...b.map((r) => el(d, "tr", "", ...r.map((x) => el(d, "td", "", mkCell(d, x))))))),
  L: (d, _, a, b, c) => (!b.length ? el(d, "div", "empty-note", c) : el(d, "div", "", ...b.map((ln) => el(d, "div", `audit-item ${a}`, ln)))),
  Q: (d, r, a) => el(d, "div", "lab-quick-pills", ...a.map((x) => mkBtn(d, r, x))),
  C: (d, r, a, b, c, nt, rows, bs) => el(d, "section", a, el(d, "div", "vtpm-lab-head", el(d, "strong", "", b), el(d, "span", `pill ${c[0]}`, c[1])), nt ? el(d, "div", "empty-note", nt) : null, el(d, "div", "vtpm-lab-rows",
    ...rows.map(([l, p, ec]) => el(d, "div", ec ? `vtpm-lab-row ${ec}` : "vtpm-lab-row", el(d, "span", "", l), el(d, "span", `pill ${p[0]}`, p[1])))), el(d, "div", "vtpm-lab-actions", ...bs.map((x) => mkBtn(d, r, x)))),
};
export const inspectorNodes = (doc, st, tab, onRun = null) => (!isObj(st) || !activeExp?.os_inspect_json ? [] : callUi("os_inspect_json", JSON.stringify({ tab: txt(tab), state: st })).map(([k, ...a]) => VM[k](doc, onRun, ...a)));
async function main() {
  const byId = (id) => document.getElementById(id), [termOut, cmdInput, statsBar, inspBody] = ["term-output", "cmd-input", "stats-bar", "inspector-body"].map(byId);
  let activeTab = "domains", osState = null, session = null, histIdx = 0; const history = [];
  const appendEntry = (cmd, out) => { const appOk = /\[exit 0\]/.test(out), isErr = !appOk && /ERR_|TRAP|DENIED|REJECT|REFUSED|AUDIT FAIL|\[exit [1-9]/.test(out), isOk = !isErr && (appOk || /OK|PASS|booted|rebooted/.test(out));
    termOut.append(el(document, "div", "entry", cmd ? el(document, "div", "entry-cmd", `alien-os> ${cmd}`) : null, el(document, "div", isErr ? "entry-err" : isOk ? "entry-ok" : "entry-out", out)));
    while (termOut.childElementCount > limits.maxTermEntries) termOut.firstElementChild.remove(); termOut.scrollTop = termOut.scrollHeight; };
  const render = () => { if (!osState || !session) return; statsBar.replaceChildren(...statsNodes(document, osState, session.wasmBytes));
    inspBody.replaceChildren(...inspectorNodes(document, osState, activeTab, (cmds) => { Promise.all(cmds.map(runCmd)); })); };
  const enqueue = serialQueue((err) => appendEntry("", `UI ERROR: ${err.message}`)), runCmd = (cmd) => enqueue(async () => { if (!session) return; const r = await stepOsState(session, osState, cmd); osState = r.state;
    appendEntry(cmd, r.output); render(); });
  document.querySelectorAll(".tabs button").forEach((b) => b.addEventListener("click", () => { document.querySelectorAll(".tabs button").forEach((x) => x.classList.remove("active")); b.classList.add("active"); activeTab = b.dataset.tab;
    render(); }));
  document.querySelectorAll(".scenarios button").forEach((b) => b.addEventListener("click", async () => { await Promise.all((b.dataset.cmds || "").split(";;").map((s) => s.trim()).filter(Boolean).map(runCmd));
    if (b.dataset.tab) document.querySelector(`.tabs button[data-tab="${b.dataset.tab}"]`)?.click(); }));
  const submit = () => { const v = cmdInput.value.trim(); cmdInput.value = ""; if (!v) return; history.push(v); if (history.length > limits.maxHistory) history.shift(); histIdx = history.length; runCmd(v); };
  byId("cmd-send")?.addEventListener("click", submit);
  cmdInput.addEventListener("keydown", (ev) => { if (ev.key === "Enter") submit();
    else if (ev.key === "Tab") { cmdInput.value = completeCommand(cmdInput.value.trimStart()); ev.preventDefault(); } else if (ev.key === "ArrowUp") { if (histIdx > 0) cmdInput.value = history[--histIdx];
      ev.preventDefault(); } else if (ev.key === "ArrowDown") { cmdInput.value = histIdx < history.length - 1 ? history[++histIdx] : (histIdx = history.length, ""); ev.preventDefault(); } });
  try {
    session = createOsSession(await loadAlienOsWasm()); const boot = await bootOsState(session); if (!boot.ok) throw new Error(boot.output);
    osState = boot.state; appendEntry("", boot.output); render();
    const preset = typeof window !== "undefined" ? resolveDemoPreset(window.location?.search ?? "") : null;
    if (preset) { document.querySelector(`.tabs button[data-tab="${preset.tab}"]`)?.click(); await Promise.all(preset.cmds.map(runCmd)); }
    if (typeof window !== "undefined" && window.matchMedia?.("(pointer: fine)")?.matches) cmdInput.focus();
  } catch (err) { appendEntry("", `BOOT ERROR: ${err.message}`); }
}
if (typeof document !== "undefined") main();
