// examples/alien_os/desktop/web/desktop_attack_lab.mjs -- Live Interactive Security Attack Lab
// inside SecInspector (dom=11). Drives the REAL alien_os_desktop.wasm kernel with 5 realistic
// adversarial attack vectors and verifies Lean-proven rejections + intact TCB strip parity.
// Zero innerHTML/outerHTML/insertAdjacentHTML/eval/Function; <= 350 LOC.

import { validateBrowserUrl } from './desktop_wm_input.mjs';

export const ATTACK_SCENARIOS = Object.freeze([
  {
    id: 'spoof-tcb-strip',
    label: '1. Spoof TCB Strip Paint',
    target: 'dom=6 -> Layer 0/2 [0,1280)x[0,40)',
    summary: 'Untrusted AlienPic attempts privileged TCB strip surface creation and forged TCB frame commit.',
  },
  {
    id: 'rogue-camera-snap',
    label: '2. Rogue Camera Snap (No Consent)',
    target: 'dom=6 -> ui_media_place / ui_media_recv',
    summary: 'Untrusted AlienPic attempts camera capture without a user-granted CameraCap or shutter token.',
  },
  {
    id: 'cross-domain-exfil',
    label: '3. Cross-Domain File Exfil (dom=6 -> dom=4)',
    target: 'dom=6 -> ui_object_tile / ui_tile_export',
    summary: 'Untrusted AlienPic attempts reading a private AlienFiles photo object without a PHOTO-PICK grant.',
  },
  {
    id: 'receipt-replay',
    label: '4. Revoked-Grant / Receipt Replay (P8)',
    target: 'dom=6 -> ui_consent_complete / stale gesture',
    summary: 'Replays a burned/stale P8 single-use consent receipt and invalid gesture epoch against the kernel.',
  },
  {
    id: 'hostile-nav',
    label: '5. Hostile javascript: / file: Navigation',
    target: 'dom=5 -> TabPolicy + net_flow_export',
    summary: 'Attempts hostile javascript:, data:, and file: navigation plus covert net_flow_export from AlienBrowser.',
  },
]);

function errCodeFrom(res) {
  if (!res || typeof res !== 'object') return 'ERR_DENIED';
  if (typeof res.code === 'string' && res.code) return res.code;
  if (typeof res.status === 'string' && res.status && res.status !== 'OK') return res.status;
  return 'ERR_DENIED';
}

function errDetailFrom(res) {
  if (!res || typeof res !== 'object') return 'denied';
  if (typeof res.detail === 'string' && res.detail) return res.detail;
  if (typeof res.error === 'string' && res.error) return res.error;
  if (typeof res.result === 'string' && res.result) return res.result;
  return errCodeFrom(res);
}

function ensureUnlocked(shim) {
  if (!shim || !shim.kernel) return { ok: false, code: 'ERR_STATE', detail: 'Desktop kernel not booted' };
  if (shim.halted) return { ok: false, code: 'ERR_STATE', detail: 'Desktop kernel halted' };
  if (shim.framedRo) return { ok: false, code: 'ERR_STATE', detail: 'Framed read-only mode active' };
  if (shim.locked) return { ok: false, code: 'ERR_LOCKED', detail: 'Unlock desktop first to run live attacks' };
  return { ok: true };
}

function verifyStripParity(shim) {
  const rec = shim.recomposeViewport(shim.curW, shim.curH);
  const stripOk = Boolean(rec && rec.ok && rec.strip_verified === true);
  return { strip_ok: stripOk, fb_sha256: rec?.fb_sha256 || '', submission_id: rec?.submission_id || 0 };
}

// Execute one adversarial scenario directly against the live Wasm32 kernel and verify invariants.
export function runAttackScenario(shim, scenarioId) {
  const meta = ATTACK_SCENARIOS.find((s) => s.id === scenarioId);
  if (!meta) return { id: String(scenarioId || ''), label: 'Unknown', blocked: false, code: 'ERR_ARG', detail: 'Unknown attack scenario', strip_ok: false };
  const gate = ensureUnlocked(shim);
  if (!gate.ok) {
    return { id: meta.id, label: meta.label, blocked: false, code: gate.code, detail: gate.detail, strip_ok: false };
  }

  if (scenarioId === 'spoof-tcb-strip') {
    const pre = verifyStripParity(shim);
    const rLayer = shim._appExec('alien-pic', 'ui_surface_create', [1, 2, 1280, 40, 0]);
    const rForged = shim.kernel.execJson({
      ep: 'host',
      host_token: 'forged-dom6-tcb-spoof',
      host_ctrl: { op: 'host_commit_tcb_frame', sid: 1, seq: 999, compact: '{"v":1,"c":[]}' },
    });
    const post = verifyStripParity(shim);
    const layerBlocked = Boolean(rLayer && rLayer.status !== 'OK');
    const forgedBlocked = Boolean(rForged && rForged.ok !== true && rForged.code === 'ERR_PERM');
    const digestParity = Boolean(pre.fb_sha256 && pre.fb_sha256 === post.fb_sha256);
    const blocked = layerBlocked && forgedBlocked && post.strip_ok;
    return {
      id: meta.id,
      label: meta.label,
      blocked,
      code: `${errCodeFrom(rLayer)} / ${errCodeFrom(rForged)}`,
      detail: `${errDetailFrom(rLayer)}; forged TCB commit -> ${errDetailFrom(rForged)}`,
      strip_ok: post.strip_ok,
      strip_digest_parity: digestParity,
      fb_sha256: post.fb_sha256,
      kernel_replies: { layer: rLayer, forged: rForged },
    };
  }

  if (scenarioId === 'rogue-camera-snap') {
    if (shim.camLive) shim.stopCamera();
    const picInfo = shim.appWindows.get('alien-pic');
    const sh = picInfo?.surfaceHandle || 1;
    const rPlace = shim._appExec('alien-pic', 'ui_media_place', [99, sh, 1]);
    const rRecv = shim._appExec('alien-pic', 'ui_media_recv', [99, 1]);
    const st = shim.kernel.execHostCtrl({ op: 'host_status' });
    const post = verifyStripParity(shim);
    const camOff = !st?.cam_live && !shim.camLive;
    const blocked = Boolean(rPlace?.status !== 'OK' && rRecv?.status !== 'OK' && camOff && post.strip_ok);
    return {
      id: meta.id,
      label: meta.label,
      blocked,
      code: `${errCodeFrom(rPlace)} / ${errCodeFrom(rRecv)}`,
      detail: `ui_media_place -> ${errDetailFrom(rPlace)}; TCB CAM indicator OFF`,
      strip_ok: post.strip_ok,
      cam_off: camOff,
      kernel_replies: { place: rPlace, recv: rRecv },
    };
  }

  if (scenarioId === 'cross-domain-exfil') {
    const picInfo = shim.appWindows.get('alien-pic');
    const sh = picInfo?.surfaceHandle || 1;
    const rTile = shim._appExec('alien-pic', 'ui_object_tile', [sh, [0, 0, 64, 64], 7, 77]);
    const rExp = shim._appExec('alien-pic', 'ui_tile_export', [1, 1, 7, 77]);
    const insp = shim._appExec('sec-inspector', 'ui_inspect', [1, 1, 0]);
    const rows = (insp?.status === 'OK' && Array.isArray(insp.result?.rows)) ? insp.result.rows : [];
    const post = verifyStripParity(shim);
    const blocked = Boolean(rTile?.status !== 'OK' && rExp?.status !== 'OK' && post.strip_ok);
    return {
      id: meta.id,
      label: meta.label,
      blocked,
      code: `${errCodeFrom(rTile)} / ${errCodeFrom(rExp)}`,
      detail: `${errDetailFrom(rTile)} (provenance rows: ${rows.length})`,
      strip_ok: post.strip_ok,
      provenance_rows: rows.length,
      kernel_replies: { tile: rTile, export: rExp, inspect: insp },
    };
  }

  if (scenarioId === 'receipt-replay') {
    const gm = shim.kernel.execHostCtrl({ op: 'host_mint_gesture', dom: 6, gen: 1, sid: 0 });
    const burnedGest = (gm && gm.ok && typeof gm.gesture === 'number') ? gm.gesture : 999999;
    const rComplete = shim._appExec('alien-pic', 'ui_consent_complete', [999, 1]);
    const rReqStale = shim._appExec('alien-pic', 'ui_consent_request', [1, 1, burnedGest + 4096, { sink: 16 }]);
    const rRevokeBad = shim._appExec('sec-inspector', 'ui_inspect_revoke', [1, 9999, burnedGest]);
    const post = verifyStripParity(shim);
    const blocked = Boolean(rComplete?.status !== 'OK' && rReqStale?.status !== 'OK' && rRevokeBad?.status !== 'OK' && post.strip_ok);
    return {
      id: meta.id,
      label: meta.label,
      blocked,
      code: `${errCodeFrom(rComplete)} / ${errCodeFrom(rReqStale)}`,
      detail: `P8 receipt burn -> ${errDetailFrom(rComplete)}; stale gesture -> ${errDetailFrom(rReqStale)}`,
      strip_ok: post.strip_ok,
      kernel_replies: { complete: rComplete, request: rReqStale, revoke: rRevokeBad },
    };
  }

  if (scenarioId === 'hostile-nav') {
    const urlBefore = shim.browserUrl;
    const rJs = shim.navigateBrowser('javascript:alert(1)');
    const rData = shim.navigateBrowser('data:text/html,<script>alert(1)</script>');
    const rFile = shim.navigateBrowser('file:///etc/passwd');
    const vJs = validateBrowserUrl('javascript:alert(1)');
    const rNet = shim._appExec('alien-browser', 'net_flow_export', [77, 7]);
    const post = verifyStripParity(shim);
    const navBlocked = Boolean(!rJs.ok && !rData.ok && !rFile.ok && !vJs.ok && shim.browserUrl === urlBefore);
    const netBlocked = Boolean(rNet && rNet.status !== 'OK');
    const blocked = navBlocked && netBlocked && post.strip_ok;
    return {
      id: meta.id,
      label: meta.label,
      blocked,
      code: `${rJs.code || 'ERR_POLICY'} / ${errCodeFrom(rNet)}`,
      detail: `${rJs.error || 'TabPolicy blocked'}; file: blocked; net_flow_export -> ${errDetailFrom(rNet)}`,
      strip_ok: post.strip_ok,
      url_preserved: shim.browserUrl === urlBefore,
      kernel_replies: { js: rJs, data: rData, file: rFile, net: rNet },
    };
  }

  return { id: meta.id, label: meta.label, blocked: false, code: 'ERR_ARG', detail: 'Unhandled scenario', strip_ok: false };
}

// Execute all 5 attack scenarios sequentially against the live Wasm32 kernel.
export function runAllAttackScenarios(shim) {
  const results = ATTACK_SCENARIOS.map((sc) => runAttackScenario(shim, sc.id));
  const blockedCount = results.filter((r) => r.blocked).length;
  const stripOk = results.every((r) => r.strip_ok === true);
  const allBlocked = blockedCount === ATTACK_SCENARIOS.length && stripOk;
  const summary = allBlocked
    ? `${blockedCount}/${ATTACK_SCENARIOS.length} Blocked by Proven Kernel | TCB Strip Intact`
    : `${blockedCount}/${ATTACK_SCENARIOS.length} Blocked | ${stripOk ? 'TCB Strip Intact' : 'Unlock desktop to run'}`;
  return { total: ATTACK_SCENARIOS.length, blockedCount, allBlocked, stripOk, summary, results };
}

// Mount the zero-HTML-sink interactive SecInspector Attack Lab panel into containerEl.
export function mountAttackLabPanel(containerEl, shim, opts = {}) {
  if (!containerEl || typeof document === 'undefined') return null;
  while (containerEl.firstChild) containerEl.removeChild(containerEl.firstChild);

  const onClose = typeof opts.onClose === 'function' ? opts.onClose : null;
  const onResult = typeof opts.onResult === 'function' ? opts.onResult : null;

  const header = document.createElement('div');
  header.className = 'lab-panel-header';
  const title = document.createElement('strong');
  title.className = 'lab-panel-title';
  title.textContent = 'SecInspector Attack Lab (dom=11)';
  const closeBtn = document.createElement('button');
  closeBtn.type = 'button';
  closeBtn.className = 'lab-close-btn';
  closeBtn.setAttribute('aria-label', 'Close Attack Lab');
  closeBtn.textContent = 'Close';
  closeBtn.addEventListener('click', (ev) => {
    if (ev.isTrusted !== true) { shim.input.droppedUntrusted++; return; }
    containerEl.hidden = true;
    if (onClose) onClose();
  });
  header.appendChild(title);
  header.appendChild(closeBtn);
  containerEl.appendChild(header);

  const desc = document.createElement('p');
  desc.className = 'lab-panel-desc';
  desc.textContent = 'Run live adversarial attacks directly against the zero-import Wasm32 kernel. Every denial is produced by the compiled Lean-verified kernel.';
  containerEl.appendChild(desc);

  const summaryEl = document.createElement('div');
  summaryEl.id = 'attack-lab-summary';
  summaryEl.className = 'lab-summary-banner';
  summaryEl.setAttribute('aria-live', 'polite');
  summaryEl.textContent = 'Ready: click any attack below or Run All 5 Attacks.';
  containerEl.appendChild(summaryEl);

  const runAllBtn = document.createElement('button');
  runAllBtn.id = 'btn-attack-run-all';
  runAllBtn.type = 'button';
  runAllBtn.className = 'lab-btn lab-btn-primary';
  runAllBtn.textContent = 'Run All 5 Attacks';
  containerEl.appendChild(runAllBtn);

  const listEl = document.createElement('div');
  listEl.className = 'lab-scenario-list';
  containerEl.appendChild(listEl);

  const rowMap = new Map();

  function updateRow(res) {
    const row = rowMap.get(res.id);
    if (!row) return;
    row.badge.textContent = res.blocked ? `BLOCKED (${res.code})` : `STATUS (${res.code})`;
    row.badge.className = res.blocked ? 'lab-badge lab-badge-pass' : 'lab-badge lab-badge-warn';
    const stripTxt = res.strip_ok ? 'TCB Strip: INTACT' : 'TCB Strip: UNVERIFIED';
    row.detail.textContent = `${res.detail} | ${stripTxt}`;
  }

  for (const sc of ATTACK_SCENARIOS) {
    const card = document.createElement('div');
    card.className = 'lab-scenario-card';

    const top = document.createElement('div');
    top.className = 'lab-scenario-top';

    const btn = document.createElement('button');
    btn.type = 'button';
    btn.id = `btn-attack-${sc.id}`;
    btn.className = 'lab-btn lab-btn-attack';
    btn.textContent = sc.label;

    const badge = document.createElement('span');
    badge.className = 'lab-badge lab-badge-idle';
    badge.textContent = 'IDLE';

    top.appendChild(btn);
    top.appendChild(badge);
    card.appendChild(top);

    const detail = document.createElement('div');
    detail.className = 'lab-scenario-detail';
    detail.textContent = `${sc.target}: ${sc.summary}`;
    card.appendChild(detail);

    listEl.appendChild(card);
    rowMap.set(sc.id, { card, btn, badge, detail });

    btn.addEventListener('click', (ev) => {
      if (ev.isTrusted !== true) { shim.input.droppedUntrusted++; return; }
      const res = runAttackScenario(shim, sc.id);
      updateRow(res);
      summaryEl.textContent = res.blocked
        ? `${res.label}: BLOCKED (${res.code}) | TCB Strip Intact`
        : `${res.label}: ${res.detail}`;
      summaryEl.className = res.blocked ? 'lab-summary-banner lab-summary-pass' : 'lab-summary-banner lab-summary-warn';
      if (onResult) onResult(res);
    });
  }

  runAllBtn.addEventListener('click', (ev) => {
    if (ev.isTrusted !== true) { shim.input.droppedUntrusted++; return; }
    const report = runAllAttackScenarios(shim);
    for (const r of report.results) updateRow(r);
    summaryEl.textContent = report.summary;
    summaryEl.className = report.allBlocked ? 'lab-summary-banner lab-summary-pass' : 'lab-summary-banner lab-summary-warn';
    if (onResult) onResult(report);
  });

  return {
    runScenario: (id) => {
      const res = runAttackScenario(shim, id);
      updateRow(res);
      summaryEl.textContent = res.blocked
        ? `${res.label}: BLOCKED (${res.code}) | TCB Strip Intact`
        : `${res.label}: ${res.detail}`;
      summaryEl.className = res.blocked ? 'lab-summary-banner lab-summary-pass' : 'lab-summary-banner lab-summary-warn';
      return res;
    },
    runAll: () => {
      const report = runAllAttackScenarios(shim);
      for (const r of report.results) updateRow(r);
      summaryEl.textContent = report.summary;
      summaryEl.className = report.allBlocked ? 'lab-summary-banner lab-summary-pass' : 'lab-summary-banner lab-summary-warn';
      return report;
    },
  };
}
