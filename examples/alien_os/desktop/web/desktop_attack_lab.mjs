// examples/alien_os/desktop/web/desktop_attack_lab.mjs -- Thin SecInspector Attack Lab UI shim.
// Runs all 5 adversarial scenarios in Pure-Alien Wasm32 (host_run_attack_scenario) on a disposable isolated kernel.

import { domEl, clearChildren } from './desktop_core.mjs';

export const ATTACK_SCENARIOS = Object.freeze([
  { id: 'spoof-tcb-strip', label: '1. Spoof TCB Strip Paint', target: 'dom=6 -> Layer 0/2 [0,1280)x[0,40)', summary: 'Untrusted AlienPic attempts privileged TCB strip surface creation and forged TCB frame commit.' },
  { id: 'rogue-camera-snap', label: '2. Rogue Camera Snap (No Consent)', target: 'dom=6 -> ui_media_place / ui_media_recv', summary: 'Untrusted AlienPic attempts camera capture without a user-granted CameraCap or shutter token.' },
  { id: 'cross-domain-exfil', label: '3. Cross-Domain File Exfil (dom=6 -> dom=4)', target: 'dom=6 -> ui_object_tile / ui_tile_export',
    summary: 'Untrusted AlienPic attempts reading a private AlienFiles photo object without a PHOTO-PICK grant.' },
  { id: 'receipt-replay', label: '4. Revoked-Grant / Receipt Replay (P8)', target: 'dom=6 -> ONESHOT burn + gesture replay', summary: 'Consumes a real single-use ONESHOT receipt and gesture token, then replays both burned handles.' },
  { id: 'hostile-nav', label: '5. Hostile javascript: / file: Navigation', target: 'dom=5 -> TabPolicy + net_flow_export',
    summary: 'Attempts hostile javascript:, data:, and file: navigation plus covert net_flow_export from AlienBrowser.' },
]);

export async function runAttackScenario(shim, scenarioId) {
  const meta = ATTACK_SCENARIOS.find((s) => s.id === scenarioId);
  if (!meta) return { id: String(scenarioId || ''), label: 'Unknown', blocked: false, code: 'ERR_ARG', detail: 'Unknown attack scenario', strip_ok: false };
  const err = !shim?.kernel ? ['ERR_STATE', 'Desktop kernel not booted'] : shim.halted ? ['ERR_STATE', 'Desktop kernel halted'] : shim.framedRo ? ['ERR_STATE', 'Framed read-only mode active'] : shim.locked ? ['ERR_LOCKED',
    'Unlock desktop first to run live attacks'] : null;
  if (err) return { id: meta.id, label: meta.label, blocked: false, code: err[0], detail: err[1], strip_ok: false };
  const urlBefore = shim.browserUrl, iso = await shim.kernel.cloneIsolated();
  if (!iso.boot(99, { w: 512, h: 300, now_ms: 1000, framed_ro: false, fs_mode: 'demo_fixture' })?.ok) throw new Error('ERR_STATE: isolated attack kernel boot failed');
  const res = iso.execHostCtrl({ op: 'host_run_attack_scenario', scenario_id: meta.id, browser_url: urlBefore });
  return { id: meta.id, label: meta.label, ...res, ...(meta.id === 'hostile-nav' ? { url_preserved: shim.browserUrl === urlBefore } : {}) };
}

export async function runAllAttackScenarios(shim) {
  const results = []; for (const sc of ATTACK_SCENARIOS) results.push(await runAttackScenario(shim, sc.id));
  const blockedCount = results.filter((r) => r.blocked).length, stripOk = results.every((r) => r.strip_ok === true), allBlocked = blockedCount === ATTACK_SCENARIOS.length && stripOk;
  return { total: ATTACK_SCENARIOS.length, blockedCount, allBlocked, stripOk,
    summary: allBlocked ? `${blockedCount}/${ATTACK_SCENARIOS.length} Blocked by Proven Kernel | TCB Strip Intact` : `${blockedCount}/${ATTACK_SCENARIOS.length} Blocked | ${stripOk ? 'TCB Strip Intact' : 'Unlock desktop to run'}`,
    results };
}

export function mountAttackLabPanel(el, shim, opts = {}) {
  if (!el || typeof document === 'undefined') return null;
  clearChildren(el); const doc = el.ownerDocument || document, trusted = (fn) => (ev) => { if (ev.isTrusted !== true) { shim.input.droppedUntrusted++; return; } fn(ev); };
  const sum = domEl(doc, 'div', { id: 'attack-lab-summary', cls: 'lab-summary-banner', 'aria-live': 'polite', text: 'Ready: click any attack below or Run All 5 Attacks.' }), rows = new Map();
  const upd = (r) => { const w = rows.get(r.id); if (!w) return; w.badge.textContent = r.blocked ? `BLOCKED (${r.code})` : `STATUS (${r.code})`; w.badge.className = r.blocked ? 'lab-badge lab-badge-pass' : 'lab-badge lab-badge-warn';
    w.detail.textContent = `${r.detail} | ${r.strip_ok ? 'TCB Strip: INTACT' : 'TCB Strip: UNVERIFIED'}`; };
  const setSum = (t, ok) => { sum.textContent = t; sum.className = ok ? 'lab-summary-banner lab-summary-pass' : 'lab-summary-banner lab-summary-warn'; };
  const execOne = async (id, n = false) => { const r = await runAttackScenario(shim, id); upd(r); setSum(r.blocked ? `${r.label}: BLOCKED (${r.code}) | TCB Strip Intact` : `${r.label}: ${r.detail}`, r.blocked); if (n) opts.onResult?.(r);
    return r; };
  const execAll = async (n = false) => { const rep = await runAllAttackScenarios(shim); rep.results.forEach(upd); setSum(rep.summary, rep.allBlocked); if (n) opts.onResult?.(rep); return rep; };
  const list = domEl(doc, 'div', 'lab-scenario-list',
    ...ATTACK_SCENARIOS.map((sc) => { const btn = domEl(doc, 'button', { type: 'button', id: `btn-attack-${sc.id}`, cls: 'lab-btn lab-btn-attack', text: sc.label, on: { click: trusted(() => { void execOne(sc.id, true); }) } }),
      badge = domEl(doc, 'span', { cls: 'lab-badge lab-badge-idle', text: 'IDLE' }), detail = domEl(doc, 'div', { cls: 'lab-scenario-detail', text: `${sc.target}: ${sc.summary}` }), card = domEl(doc, 'div', 'lab-scenario-card',
      domEl(doc, 'div', 'lab-scenario-top', btn, badge), detail);
    rows.set(sc.id, { card, btn, badge, detail }); return card; }));
  for (const n of [domEl(doc, 'div', 'lab-panel-header', domEl(doc, 'strong', { cls: 'lab-panel-title', text: 'SecInspector Attack Lab (dom=11)' }),
    domEl(doc, 'button', { type: 'button', cls: 'lab-close-btn', 'aria-label': 'Close Attack Lab', text: 'Close', on: { click: trusted(() => { el.hidden = true; opts.onClose?.(); }) } })), domEl(doc, 'p',
    { cls: 'lab-panel-desc', text: 'Run live adversarial attacks against an isolated disposable Wasm32 kernel instance. Live session state is never mutated.' }), sum, domEl(doc, 'button',
    { id: 'btn-attack-run-all', type: 'button', cls: 'lab-btn lab-btn-primary', text: 'Run All 5 Attacks', on: { click: trusted(() => { void execAll(true); }) } }), list]) el.appendChild(n);
  return { runScenario: (id) => execOne(id), runAll: () => execAll() };
}
