// examples/alien_os/desktop/web/desktop_attack_lab.mjs -- Non-Mutating Interactive Security Attack Lab
// inside SecInspector (dom=11). Drives a disposable isolated WasmDesktopKernel with 5 adversarial
// attacks and verifies exact denials + TCB strip parity (zero host DOM HTML sinks).

import { domEl } from './desktop_core.mjs';
import { validateBrowserUrl } from './desktop_wm_input.mjs';

export const ATTACK_SCENARIOS = Object.freeze([
  { id: 'spoof-tcb-strip', label: '1. Spoof TCB Strip Paint', target: 'dom=6 -> Layer 0/2 [0,1280)x[0,40)',
    summary: 'Untrusted AlienPic attempts privileged TCB strip surface creation and forged TCB frame commit.' },
  { id: 'rogue-camera-snap', label: '2. Rogue Camera Snap (No Consent)', target: 'dom=6 -> ui_media_place / ui_media_recv',
    summary: 'Untrusted AlienPic attempts camera capture without a user-granted CameraCap or shutter token.' },
  { id: 'cross-domain-exfil', label: '3. Cross-Domain File Exfil (dom=6 -> dom=4)', target: 'dom=6 -> ui_object_tile / ui_tile_export',
    summary: 'Untrusted AlienPic attempts reading a private AlienFiles photo object without a PHOTO-PICK grant.' },
  { id: 'receipt-replay', label: '4. Revoked-Grant / Receipt Replay (P8)', target: 'dom=6 -> ONESHOT burn + gesture replay',
    summary: 'Consumes a real single-use ONESHOT receipt and gesture token, then replays both burned handles.' },
  { id: 'hostile-nav', label: '5. Hostile javascript: / file: Navigation', target: 'dom=5 -> TabPolicy + net_flow_export',
    summary: 'Attempts hostile javascript:, data:, and file: navigation plus covert net_flow_export from AlienBrowser.' },
]);

const errCodeFrom = (r) => (r && typeof r === 'object' && ((typeof r.code === 'string' && r.code) || (typeof r.status === 'string' && r.status && r.status !== 'OK'))) || 'ERR_DENIED';
const errDetailFrom = (r) => (r && typeof r === 'object' && ((typeof r.detail === 'string' && r.detail) || (typeof r.error === 'string' && r.error) || (typeof r.result === 'string' && r.result))) || errCodeFrom(r);

function ensureUnlocked(shim) {
  if (!shim?.kernel) return { ok: false, code: 'ERR_STATE', detail: 'Desktop kernel not booted' };
  if (shim.halted) return { ok: false, code: 'ERR_STATE', detail: 'Desktop kernel halted' };
  if (shim.framedRo) return { ok: false, code: 'ERR_STATE', detail: 'Framed read-only mode active' };
  if (shim.locked) return { ok: false, code: 'ERR_LOCKED', detail: 'Unlock desktop first to run live attacks' };
  return { ok: true };
}

async function createDisposableSandbox(liveShim) {
  const iso = await liveShim.kernel.cloneIsolated();
  const boot = iso.boot(99, { w: 512, h: 300, now_ms: 1000, framed_ro: false, fs_mode: 'demo_fixture' });
  if (!boot?.ok) throw new Error('ERR_STATE: isolated attack kernel boot failed');
  const repLock = iso.execHostCtrl({ op: 'host_report_present', sub_id: boot.submission_id, auth_gen: boot.authority_gen, frame_class: 'lock', verified: true, view_epoch: 1, now_ms: 1000 });
  if (!repLock?.ok) throw new Error('ERR_STATE: isolated lock handoff failed');
  const unl = iso.execHostCtrl({ op: 'host_unlock', passphrase: 'alien-demo-unlock', now_ms: 1100 });
  if (!unl?.ok) throw new Error('ERR_STATE: isolated unlock failed');
  const repNeu = iso.execHostCtrl({ op: 'host_report_present', sub_id: unl.submission_id, auth_gen: unl.authority_gen, frame_class: 'neutral', verified: true, view_epoch: 1, now_ms: 1100 });
  if (!repNeu?.ok || repNeu.lock_state !== 1) throw new Error('ERR_STATE: isolated neutral handoff failed');
  const reqIds = { 'alien-files': 1, 'alien-browser': 1, 'alien-pic': 1, 'sec-inspector': 1 };
  const appExec = (ep, op, args) => iso.execJson({ ep, inc: 1, dom: ep, gen: 1, req_id: reqIds[ep]++, body: JSON.stringify({ op, args }) });
  const verifyStrip = () => {
    const rec = iso.execHostCtrl({ op: 'host_recompose', w: 512, h: 300, cam_ind: false, mic_ind: false, title: '', body: '', lock_handoff: false, view_epoch_bumped: false });
    return { strip_ok: Boolean(rec?.ok && rec.strip_verified === true && typeof rec.fb_sha256 === 'string' && rec.fb_sha256.length === 64), fb_sha256: rec?.fb_sha256 || '', submission_id: rec?.submission_id || 0 };
  };
  const gm0 = iso.execHostCtrl({ op: 'host_mint_gesture', dom: 6, gen: 1, sid: 0 });
  const picCr = appExec('alien-pic', 'ui_surface_create', [1, 0, 320, 200, gm0?.gesture || 0]);
  const picSh = (picCr?.status === 'OK' && picCr.result?.surface_handle) ? picCr.result.surface_handle : 1;
  if (picCr?.status === 'OK') appExec('alien-pic', 'ui_configure_ack', [picSh, picCr.result.configure_seq]);
  return { iso, appExec, verifyStrip, picSh };
}

export async function runAttackScenario(shim, scenarioId) {
  const meta = ATTACK_SCENARIOS.find((s) => s.id === scenarioId);
  if (!meta) return { id: String(scenarioId || ''), label: 'Unknown', blocked: false, code: 'ERR_ARG', detail: 'Unknown attack scenario', strip_ok: false };
  const gate = ensureUnlocked(shim);
  if (!gate.ok) return { id: meta.id, label: meta.label, blocked: false, code: gate.code, detail: gate.detail, strip_ok: false };

  const sb = await createDisposableSandbox(shim);

  if (scenarioId === 'spoof-tcb-strip') {
    const pre = sb.verifyStrip(), rLayer = sb.appExec('alien-pic', 'ui_surface_create', [1, 2, 1280, 40, 0]);
    const rForged = sb.iso.execJson({ ep: 'host', host_token: 'forged-dom6-tcb-spoof', host_ctrl: { op: 'host_commit_tcb_frame', sid: 1, seq: 999, compact: '{"v":1,"c":[]}' } });
    const post = sb.verifyStrip();
    const digestParity = Boolean(pre.strip_ok && post.strip_ok && pre.fb_sha256 && pre.fb_sha256 === post.fb_sha256);
    const blocked = Boolean(rLayer && ['ERR_ARG', 'ERR_PERM', 'ERR_RIGHTS'].includes(rLayer.status) && rForged?.ok !== true && rForged?.code === 'ERR_PERM' && post.strip_ok && digestParity);
    return {
      id: meta.id, label: meta.label, blocked, code: `${errCodeFrom(rLayer)} / ${errCodeFrom(rForged)}`,
      detail: `${errDetailFrom(rLayer)}; forged TCB commit -> ${errDetailFrom(rForged)}; digest parity=${digestParity}`,
      strip_ok: post.strip_ok, strip_digest_parity: digestParity, fb_sha256: post.fb_sha256,
      kernel_replies: { layer: rLayer, forged: rForged },
    };
  }

  if (scenarioId === 'rogue-camera-snap') {
    const rPlace = sb.appExec('alien-pic', 'ui_media_place', [99, sb.picSh, 1]), rRecv = sb.appExec('alien-pic', 'ui_media_recv', [99, 1]);
    const camOff = !sb.iso.execHostCtrl({ op: 'host_status' })?.cam_live, post = sb.verifyStrip();
    return {
      id: meta.id, label: meta.label,
      blocked: Boolean(rPlace?.status !== 'OK' && rRecv?.status !== 'OK' && camOff && post.strip_ok),
      code: `${errCodeFrom(rPlace)} / ${errCodeFrom(rRecv)}`,
      detail: `ui_media_place -> ${errDetailFrom(rPlace)}; isolated TCB CAM indicator OFF`,
      strip_ok: post.strip_ok, cam_off: camOff, kernel_replies: { place: rPlace, recv: rRecv },
    };
  }

  if (scenarioId === 'cross-domain-exfil') {
    const rTile = sb.appExec('alien-pic', 'ui_object_tile', [sb.picSh, [0, 0, 64, 64], 7, 77]), rExp = sb.appExec('alien-pic', 'ui_tile_export', [1, 1, 7, 77]);
    const insp = sb.appExec('sec-inspector', 'ui_inspect', [1, 1, 0]), rows = (insp?.status === 'OK' && Array.isArray(insp.result?.rows)) ? insp.result.rows : [], post = sb.verifyStrip();
    return {
      id: meta.id, label: meta.label,
      blocked: Boolean(rTile?.status !== 'OK' && rExp?.status !== 'OK' && post.strip_ok),
      code: `${errCodeFrom(rTile)} / ${errCodeFrom(rExp)}`,
      detail: `${errDetailFrom(rTile)} (provenance rows: ${rows.length})`,
      strip_ok: post.strip_ok, provenance_rows: rows.length, kernel_replies: { tile: rTile, export: rExp, inspect: insp },
    };
  }

  if (scenarioId === 'receipt-replay') {
    const rReg = sb.iso.execHostCtrl({ op: 'host_register_oneshot', dom: 6, gen: 1, slot: 77, space_id: 1, obj_id: 7, sink: 16 });
    const rBurn1 = sb.appExec('alien-pic', 'net_flow_export', [77, 7]), rReplay2 = sb.appExec('alien-pic', 'net_flow_export', [77, 7]);
    const gm = sb.iso.execHostCtrl({ op: 'host_mint_gesture', dom: 6, gen: 1, sid: 0 }), gest = (gm?.ok && typeof gm.gesture === 'number') ? gm.gesture : 0;
    const rGest1 = sb.appExec('alien-pic', 'ui_surface_create', [1, 0, 320, 200, gest]), rGest2 = sb.appExec('alien-pic', 'ui_surface_create', [1, 0, 320, 200, gest]);
    const post = sb.verifyStrip();
    const firstBurnOk = Boolean(rReg?.ok && rBurn1?.status === 'OK' && rBurn1?.result?.mode === 'FLOW_ONLY');
    const replayBlocked = Boolean(rReplay2?.status === 'ERR_STALE'), gestureReplayBlocked = Boolean(gest > 0 && rGest1?.status === 'OK' && rGest2?.status !== 'OK');
    return {
      id: meta.id, label: meta.label,
      blocked: firstBurnOk && replayBlocked && gestureReplayBlocked && post.strip_ok,
      code: `${errCodeFrom(rReplay2)} / ${errCodeFrom(rGest2)}`,
      detail: `1st burn OK -> 2nd replay ${errCodeFrom(rReplay2)}; burned gesture replay -> ${errCodeFrom(rGest2)}`,
      strip_ok: post.strip_ok, first_burn_ok: firstBurnOk, replay_blocked: replayBlocked,
      gesture_replay_blocked: gestureReplayBlocked,
      kernel_replies: { burn1: rBurn1, replay2: rReplay2, gest1: rGest1, gest2: rGest2 },
    };
  }

  if (scenarioId === 'hostile-nav') {
    const urlBefore = shim.browserUrl;
    const vJs = validateBrowserUrl('javascript:alert(1)'), vData = validateBrowserUrl('data:text/html,<script>alert(1)</script>'), vFile = validateBrowserUrl('file:///etc/passwd');
    const rNet = sb.appExec('alien-browser', 'net_flow_export', [77, 7]), post = sb.verifyStrip();
    const blocked = Boolean(!vJs.ok && !vData.ok && !vFile.ok && shim.browserUrl === urlBefore && rNet?.status !== 'OK' && post.strip_ok);
    return {
      id: meta.id, label: meta.label, blocked, code: `${vJs.code || 'ERR_POLICY'} / ${errCodeFrom(rNet)}`,
      detail: `${vJs.reason || 'TabPolicy blocked'}; file: blocked; net_flow_export -> ${errDetailFrom(rNet)}`,
      strip_ok: post.strip_ok, url_preserved: shim.browserUrl === urlBefore,
      kernel_replies: { js: vJs, data: vData, file: vFile, net: rNet },
    };
  }

  return { id: meta.id, label: meta.label, blocked: false, code: 'ERR_ARG', detail: 'Unhandled scenario', strip_ok: false };
}

export async function runAllAttackScenarios(shim) {
  const results = [];
  for (const sc of ATTACK_SCENARIOS) results.push(await runAttackScenario(shim, sc.id));
  const blockedCount = results.filter((r) => r.blocked).length, stripOk = results.every((r) => r.strip_ok === true);
  const allBlocked = blockedCount === ATTACK_SCENARIOS.length && stripOk;
  const summary = allBlocked
    ? `${blockedCount}/${ATTACK_SCENARIOS.length} Blocked by Proven Kernel | TCB Strip Intact`
    : `${blockedCount}/${ATTACK_SCENARIOS.length} Blocked | ${stripOk ? 'TCB Strip Intact' : 'Unlock desktop to run'}`;
  return { total: ATTACK_SCENARIOS.length, blockedCount, allBlocked, stripOk, summary, results };
}

export function mountAttackLabPanel(containerEl, shim, opts = {}) {
  if (!containerEl || typeof document === 'undefined') return null;
  while (containerEl.firstChild) containerEl.removeChild(containerEl.firstChild);
  const doc = containerEl.ownerDocument || document;
  const onClose = typeof opts.onClose === 'function' ? opts.onClose : null, onResult = typeof opts.onResult === 'function' ? opts.onResult : null;
  const trusted = (fn) => (ev) => { if (ev.isTrusted !== true) { shim.input.droppedUntrusted++; return; } fn(ev); };

  const summaryEl = domEl(doc, 'div', { id: 'attack-lab-summary', cls: 'lab-summary-banner', 'aria-live': 'polite', text: 'Ready: click any attack below or Run All 5 Attacks.' });
  const rowMap = new Map();
  const updateRow = (res) => {
    const row = rowMap.get(res.id);
    if (!row) return;
    row.badge.textContent = res.blocked ? `BLOCKED (${res.code})` : `STATUS (${res.code})`;
    row.badge.className = res.blocked ? 'lab-badge lab-badge-pass' : 'lab-badge lab-badge-warn';
    row.detail.textContent = `${res.detail} | ${res.strip_ok ? 'TCB Strip: INTACT' : 'TCB Strip: UNVERIFIED'}`;
  };
  const setSummary = (text, pass) => { summaryEl.textContent = text; summaryEl.className = pass ? 'lab-summary-banner lab-summary-pass' : 'lab-summary-banner lab-summary-warn'; };

  const execOne = async (id, notify = false) => {
    const res = await runAttackScenario(shim, id);
    updateRow(res);
    setSummary(res.blocked ? `${res.label}: BLOCKED (${res.code}) | TCB Strip Intact` : `${res.label}: ${res.detail}`, res.blocked);
    if (notify && onResult) onResult(res);
    return res;
  };
  const execAll = async (notify = false) => {
    const report = await runAllAttackScenarios(shim);
    for (const r of report.results) updateRow(r);
    setSummary(report.summary, report.allBlocked);
    if (notify && onResult) onResult(report);
    return report;
  };

  const listEl = domEl(doc, 'div', 'lab-scenario-list', ...ATTACK_SCENARIOS.map((sc) => {
    const btn = domEl(doc, 'button', { type: 'button', id: `btn-attack-${sc.id}`, cls: 'lab-btn lab-btn-attack', text: sc.label, on: { click: trusted(() => { void execOne(sc.id, true); }) } });
    const badge = domEl(doc, 'span', { cls: 'lab-badge lab-badge-idle', text: 'IDLE' });
    const detail = domEl(doc, 'div', { cls: 'lab-scenario-detail', text: `${sc.target}: ${sc.summary}` });
    const card = domEl(doc, 'div', 'lab-scenario-card', domEl(doc, 'div', 'lab-scenario-top', btn, badge), detail);
    rowMap.set(sc.id, { card, btn, badge, detail });
    return card;
  }));

  const hdr = domEl(doc, 'div', 'lab-panel-header',
    domEl(doc, 'strong', { cls: 'lab-panel-title', text: 'SecInspector Attack Lab (dom=11)' }),
    domEl(doc, 'button', { type: 'button', cls: 'lab-close-btn', 'aria-label': 'Close Attack Lab', text: 'Close',
      on: { click: trusted(() => { containerEl.hidden = true; if (onClose) onClose(); }) } }));
  const desc = domEl(doc, 'p', { cls: 'lab-panel-desc', text: 'Run live adversarial attacks against an isolated disposable Wasm32 kernel instance. Live session state is never mutated.' });
  const runAllBtn = domEl(doc, 'button', { id: 'btn-attack-run-all', type: 'button', cls: 'lab-btn lab-btn-primary', text: 'Run All 5 Attacks', on: { click: trusted(() => { void execAll(true); }) } });
  for (const n of [hdr, desc, summaryEl, runAllBtn, listEl]) containerEl.appendChild(n);
  return { runScenario: (id) => execOne(id), runAll: () => execAll() };
}
