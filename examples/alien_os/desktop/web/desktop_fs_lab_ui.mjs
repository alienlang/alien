// examples/alien_os/desktop/web/desktop_fs_lab_ui.mjs -- Interactive AlienFS Lab Drawer
// (Tab 1: CoW Snapshots & Time-Travel Rollback; Tab 2: Live Security Inspector & Revocation;
// Tab 3: Live 2-Node AOSYNC1 Authenticated Merkle Sync over lazy alien_fs_sync.wasm).
// Zero DOM HTML sinks or dynamic code evaluation; uses createElement + textContent only.

import { SYNC_ATTACK_KINDS } from './desktop_fs_sync_bridge.mjs';

const TE = new TextEncoder();
const CONFIRM_DELAY_MS = 600;
const CONFIRM_TTL_MS = 30000;
const SECURITY_FENCE_REASONS = new Set(['kernel_lock', 'watchdog', 'sak', 'quarantine', 'framed_ro', 'halt', 'boot']);

function el(doc, tag, cls, text) {
  const n = doc.createElement(tag);
  if (cls) n.className = cls;
  if (text !== undefined && text !== null) n.textContent = String(text);
  return n;
}

function bytesToHex(u8) {
  let out = '';
  for (let i = 0; i < u8.length; i++) out += u8[i].toString(16).padStart(2, '0');
  return out;
}

export function mountFsLabPanel(panel, shim, fsSync, opts = {}) {
  const doc = panel.ownerDocument;
  const nowPerf = () => (typeof performance?.now === 'function' ? performance.now() : Date.now());
  const confirmDelayMs = (Number.isSafeInteger(opts.confirmDelayMs) && opts.confirmDelayMs >= 0) ? opts.confirmDelayMs : CONFIRM_DELAY_MS;
  const confirmTtlMs = (Number.isSafeInteger(opts.confirmTtlMs) && opts.confirmTtlMs >= 50) ? opts.confirmTtlMs : CONFIRM_TTL_MS;
  let activeTab = 'snapshots';
  let selSpaceId = 2; // Default Space 2 (user_notes) so demo Space 1 photos stay safe unless user switches.
  let snapCounter = 1;
  let uiGen = 1;
  let inFlight = false;
  let armingInFlight = false;
  let activeArm = null; // Closure-held single confirmation arm (never stored in DOM attributes).
  let armDelayTimer = null;
  let armExpireTimer = null;
  let statusMsg = '';
  let statusKind = 'info';
  let probeVerdicts = new Map();
  let syncAttackResults = [];
  let syncBanner = '';
  let syncState = null;
  // L3: Preserve typed input drafts across re-renders (cleared on lock/cleanup).
  let draftLabel = '';
  let draftText = 'CoW snapshot test note';
  let draftSnapName = '';

  const isSessionLive = () => Boolean(shim && shim.kernel && !shim.locked && !shim.framedRo && !shim.halted);
  const getFsStatus = () => {
    try { return shim.kernel.execHostCtrl({ op: 'host_fs_status' }); } catch (_) { return null; }
  };

  function clearArmTimers() {
    if (armDelayTimer !== null) { clearTimeout(armDelayTimer); armDelayTimer = null; }
    if (armExpireTimer !== null) { clearTimeout(armExpireTimer); armExpireTimer = null; }
  }

  function disarmConfirm() {
    clearArmTimers();
    activeArm = null;
    armingInFlight = false;
  }

  function setStatus(msg, kind = 'info') { statusMsg = String(msg || ''); statusKind = kind; }

  // Bind trusted click handler (rejects synthetic/untrusted events and checks framedRo at dispatch).
  function onTrustedClick(btn, fn) {
    btn.addEventListener('click', (ev) => {
      if (ev.isTrusted !== true) { if (shim?.input) shim.input.droppedUntrusted++; return; }
      if (!isSessionLive()) { cleanup(); return; }
      fn(ev);
    });
  }

  // Full cleanup invoked on security/session fences (lock, SAK, framedRo, halt, watchdog, quarantine, boot).
  function cleanup() {
    uiGen++;
    disarmConfirm();
    inFlight = false;
    syncState = null;
    syncAttackResults = [];
    syncBanner = '';
    probeVerdicts.clear();
    statusMsg = '';
    draftLabel = '';
    draftText = 'CoW snapshot test note';
    draftSnapName = '';
    if (fsSync) fsSync.onLockFence();
    panel.replaceChildren();
  }

  // Reason-filtered fence handler: security fences run full cleanup; in-drawer FS mutations refresh cleanly.
  function onFence(reason) {
    if (SECURITY_FENCE_REASONS.has(reason) || !isSessionLive()) { cleanup(); return; }
    uiGen++;
    disarmConfirm();
    if (!panel.hidden) render();
  }

  // Execution-time fenced durable mutation helper (rechecks authEpoch + uiGen INSIDE queued mutateFs callback!).
  async function runFencedMutation(actionLabel, buildOp, onOk) {
    if (inFlight || !isSessionLive() || shim.fsMode !== 'live') return;
    const st0 = getFsStatus();
    if (!st0 || st0.mount_phase !== 'writable') { setStatus(`Refused: mount_phase=${st0?.mount_phase || 'unknown'}`, 'err'); render(); return; }
    const capEpoch = shim.authEpoch;
    const capUiGen = uiGen;
    inFlight = true;
    render();
    let res = null, failedErr = null;
    try {
      res = await shim.mutateFs(() => {
        if (!isSessionLive() || shim.authEpoch !== capEpoch || uiGen !== capUiGen) {
          return { ok: false, code: 'ERR_LOCKED', detail: 'session or UI fenced before commit' };
        }
        return buildOp();
      });
    } catch (err) {
      failedErr = err;
    }
    inFlight = false;
    if (!isSessionLive() || shim.authEpoch !== capEpoch) { cleanup(); return; }
    const st1 = getFsStatus();
    if (failedErr || !st1 || st1.mount_phase !== 'writable') {
      disarmConfirm();
      const ph = st1?.mount_phase || 'persist_uncertain';
      setStatus(`${actionLabel} failed (${failedErr ? String(failedErr.message || failedErr).slice(0, 64) : `mount_phase=${ph}`}); reload or use recovery controls.`, 'err');
      render();
      return;
    }
    if (!res || !res.ok) {
      setStatus(`${actionLabel} denied: ${res?.code || 'ERR_STATE'} ${res?.detail || ''}`.trim(), 'err');
      render();
      return;
    }
    if (onOk) onOk(res);
    shim.bumpUiFence('fs_mutation');
    render();
  }

  function inspectLive() {
    if (!isSessionLive() || shim.fsMode !== 'live') return null;
    return shim._afs('shim:inspector', 'afs_inspect_caps', { cap_offset: 0, cap_limit: 64, snap_offset: 0, snap_limit: 16 });
  }

  function queryLive(spaceId) {
    if (!isSessionLive() || shim.fsMode !== 'live') return null;
    return shim._afs('shim:files', 'afs_query', { space_id: spaceId, limit: 32, offset: 0 });
  }

  // --- Tab 1: CoW Snapshots & Time-Travel Rollback ---
  function renderSnapshotsTab(body, st, insp) {
    if (shim.fsMode !== 'live') {
      body.appendChild(el(doc, 'div', 'fslab-banner fslab-warn', 'Live AlienFS is disabled in ?fs=fixture mode. Reload without ?fs=fixture to use live CoW snapshots and rollback.'));
      return;
    }
    const writable = Boolean(st && st.mount_phase === 'writable');
    if (!writable) {
      body.appendChild(el(doc, 'div', 'fslab-banner fslab-err', `Store is read-only/uncertain (mount_phase=${st?.mount_phase || 'unknown'}). Use recovery controls in the top bar or reload.`));
    }
    const spRow = el(doc, 'div', 'fslab-row');
    for (const [sid, lbl] of [[2, 'Space 2: user_notes'], [1, 'Space 1: user_photos']]) {
      const b = el(doc, 'button', `ctrl-btn fslab-pill${selSpaceId === sid ? ' ctrl-btn-accent' : ''}`, lbl);
      b.type = 'button';
      onTrustedClick(b, () => { selSpaceId = sid; uiGen++; disarmConfirm(); render(); });
      spRow.appendChild(b);
    }
    body.appendChild(spRow);

    const spaces = Array.isArray(insp?.spaces) ? insp.spaces : [];
    const curSp = spaces.find((s) => s.space_id === selSpaceId);
    const revoked = Boolean(curSp?.op_revoked);
    const canMutate = writable && !revoked && !inFlight;

    if (curSp) {
      body.appendChild(el(doc, 'div', 'fslab-meta',
        `phase=${st?.mount_phase || '?'} | gen=${curSp.space_gen} | epoch=${curSp.obj_epoch} | objs=${curSp.obj_count} | snaps=${curSp.snap_count} | ${curSp.used_bytes}/${curSp.max_bytes} B | dirty=${st?.dirty_seq || 0} | fence=${st?.fence_seq || 0}${revoked ? ' | REVOKED' : ''}`));
    }
    if (revoked) {
      body.appendChild(el(doc, 'div', 'fslab-banner fslab-err', `Space ${selSpaceId} is durably revoked (3:FENCE). Put, delete, snapshot, and rollback are disabled and rejected by the kernel.`));
    }

    // Quick Put File form (L3: preserves typed drafts across re-renders; L10: uses TYPE-TEXT=32 for text notes)
    const putBox = el(doc, 'div', 'fslab-card');
    putBox.appendChild(el(doc, 'div', 'fslab-card-title', 'Write Live Text Note (afs_put, TYPE-TEXT)'));
    const putInputs = el(doc, 'div', 'fslab-form');
    const defLbl = `note_${curSp ? curSp.space_gen + 1 : 1}.md`;
    const lblIn = el(doc, 'input', 'fslab-input'); lblIn.type = 'text'; lblIn.placeholder = 'filename.md'; lblIn.value = draftLabel || defLbl; lblIn.setAttribute('aria-label', 'File label');
    lblIn.addEventListener('input', () => { draftLabel = lblIn.value; });
    const txtIn = el(doc, 'input', 'fslab-input'); txtIn.type = 'text'; txtIn.placeholder = 'File content (UTF-8)'; txtIn.value = draftText; txtIn.setAttribute('aria-label', 'File content');
    txtIn.addEventListener('input', () => { draftText = txtIn.value; });
    const putBtn = el(doc, 'button', 'ctrl-btn ctrl-btn-accent fslab-btn', '+ Put File'); putBtn.type = 'button'; putBtn.disabled = !canMutate;
    onTrustedClick(putBtn, () => {
      const label = lblIn.value.trim(); const raw = TE.encode(txtIn.value || label);
      runFencedMutation(`Put ${label}`, () => shim._afs('shim:files', 'afs_put', {
        space_id: selSpaceId, type_bit: 32, req_cls: 3, req_sinks: 7,
        label, tags: ['lab'], payload_hex: bytesToHex(raw),
      }) || { ok: false, code: 'ERR_STATE' }, (r) => { draftLabel = ''; setStatus(`Saved ${label} (obj #${r.obj_id}, gen ${r.space_gen})`, 'ok'); });
    });
    putInputs.append(lblIn, txtIn, putBtn); putBox.appendChild(putInputs); body.appendChild(putBox);

    // Take CoW Snapshot form
    const snBox = el(doc, 'div', 'fslab-card');
    snBox.appendChild(el(doc, 'div', 'fslab-card-title', 'O(1) CoW Snapshot & Time-Travel Rollback'));
    const snForm = el(doc, 'div', 'fslab-form');
    const snIn = el(doc, 'input', 'fslab-input'); snIn.type = 'text'; snIn.placeholder = 'snap-name'; snIn.value = draftSnapName || `snap-${snapCounter}`; snIn.setAttribute('aria-label', 'Snapshot name');
    snIn.addEventListener('input', () => { draftSnapName = snIn.value; });
    const snBtn = el(doc, 'button', 'ctrl-btn fslab-btn', 'Take CoW Snapshot'); snBtn.type = 'button'; snBtn.disabled = !canMutate;
    onTrustedClick(snBtn, () => {
      const name = snIn.value.trim();
      runFencedMutation(`Snapshot ${name}`, () => shim._afs('shim:files', 'afs_snapshot', { space_id: selSpaceId, name }) || { ok: false, code: 'ERR_STATE' },
        (r) => { snapCounter++; draftSnapName = ''; setStatus(`Created CoW snapshot #${r.snap_id} "${name}" (gen ${r.space_gen})`, 'ok'); });
    });
    snForm.append(snIn, snBtn); snBox.appendChild(snForm);

    const allSnaps = (Array.isArray(insp?.snapshots) ? insp.snapshots : []).filter((x) => x.space_id === selSpaceId);
    if (insp?.snaps_truncated) snBox.appendChild(el(doc, 'div', 'fslab-hint', `Showing ${insp.snapshots.length} of ${insp.total_snaps} total snapshots.`));
    if (allSnaps.length === 0) {
      snBox.appendChild(el(doc, 'div', 'fslab-hint', 'No snapshots in this Space yet. Take one, mutate/delete files, then click Rollback.'));
    } else {
      for (const sn of allSnaps) {
        const row = el(doc, 'div', 'fslab-item');
        row.appendChild(el(doc, 'span', 'fslab-item-txt', `#${sn.snap_id} ${sn.name} (gen ${sn.space_gen})`));
        const rb = el(doc, 'button', 'ctrl-btn ctrl-btn-warn fslab-btn-sm', 'Rollback'); rb.type = 'button'; rb.disabled = !canMutate;
        onTrustedClick(rb, () => {
          runFencedMutation(`Rollback #${sn.snap_id}`, () => shim._afs('shim:files', 'afs_rollback', { space_id: selSpaceId, snap_id: sn.snap_id }) || { ok: false, code: 'ERR_STATE' },
            (r) => setStatus(`Time-traveled Space ${selSpaceId} to #${sn.snap_id} "${sn.name}" (new gen ${r.space_gen})`, 'ok'));
        });
        row.appendChild(rb); snBox.appendChild(row);
      }
    }
    body.appendChild(snBox);

    // Live Objects in selected Space
    const objBox = el(doc, 'div', 'fslab-card');
    const q = queryLive(selSpaceId);
    const rows = (q && q.ok && Array.isArray(q.rows)) ? q.rows : [];
    objBox.appendChild(el(doc, 'div', 'fslab-card-title', `Objects in Space ${selSpaceId} (Showing ${rows.length} of ${q?.total_matched ?? rows.length})`));
    if (q && !q.ok) {
      objBox.appendChild(el(doc, 'div', 'fslab-hint fslab-err-txt', `afs_query (dom=3): ${q.code} ${q.detail || ''}`));
    } else if (rows.length === 0) {
      objBox.appendChild(el(doc, 'div', 'fslab-hint', 'No objects in Space.'));
    } else {
      for (const r of rows) {
        const item = el(doc, 'div', 'fslab-item');
        item.appendChild(el(doc, 'span', 'fslab-item-txt', `#${r.obj_id} ${r.label} (rev ${r.rev}, ${String(r.cid || '').slice(0, 8)})`));
        const db = el(doc, 'button', 'ctrl-btn fslab-btn-sm', 'Delete'); db.type = 'button'; db.disabled = !canMutate;
        onTrustedClick(db, () => {
          runFencedMutation(`Delete #${r.obj_id}`, () => shim._afs('shim:files', 'afs_delete', { space_id: selSpaceId, obj_id: r.obj_id }) || { ok: false, code: 'ERR_STATE' },
            () => setStatus(`Deleted #${r.obj_id} "${r.label}" (use Rollback to resurrect)`, 'ok'));
        });
        item.appendChild(db); objBox.appendChild(item);
      }
    }
    body.appendChild(objBox);
  }

  // --- Tab 2: Live Security Inspector & Revocation ---
  function armRevocation(action, spaceId, targetSlot) {
    if (armingInFlight || inFlight || !isSessionLive() || shim.fsMode !== 'live') return;
    const st = getFsStatus();
    if (!st || st.mount_phase !== 'writable') { setStatus(`Cannot arm: mount_phase=${st?.mount_phase || 'unknown'}`, 'err'); render(); return; }
    disarmConfirm();
    armingInFlight = true;
    const capEpoch = shim.authEpoch;
    const req = { op: 'host_fs_confirm_begin', action, space_id: spaceId, target_slot: action === 'revoke_slot' ? targetSlot : 0, now_ms: shim._nextHostNowMs() };
    const cb = shim.kernel.execHostCtrl(req);
    armingInFlight = false;
    if (!isSessionLive() || shim.authEpoch !== capEpoch) { cleanup(); return; }
    if (!cb || !cb.ok || !cb.confirm_token) {
      setStatus(`Confirm arm failed: ${cb?.code || 'ERR_STATE'}`, 'err'); render(); return;
    }
    const armedAtMs = nowPerf();
    const arm = {
      uiGen, authEpoch: capEpoch, action, spaceId, targetSlot: action === 'revoke_slot' ? targetSlot : 0,
      token: cb.confirm_token, armedAtMs, expiresAtMs: armedAtMs + confirmTtlMs, ready: confirmDelayMs === 0,
    };
    activeArm = arm;
    if (confirmDelayMs > 0) armDelayTimer = setTimeout(() => { if (activeArm === arm) { arm.ready = true; render(); } }, confirmDelayMs);
    armExpireTimer = setTimeout(() => { if (activeArm === arm) { disarmConfirm(); setStatus('Confirmation token expired (30 s TTL).', 'info'); render(); } }, confirmTtlMs);
    setStatus(`Armed ${action} on Space ${spaceId}${action === 'revoke_slot' ? ` slot #${targetSlot}` : ''}. Confirm below after 0.6 s.`, 'info');
    render();
  }

  async function commitArmedRevocation(arm, ev) {
    if (!arm || activeArm !== arm) return;
    const tNow = nowPerf();
    if (ev.isTrusted !== true || !isSessionLive() || shim.authEpoch !== arm.authEpoch || uiGen !== arm.uiGen) { disarmConfirm(); render(); return; }
    if (tNow - arm.armedAtMs < confirmDelayMs) { setStatus('Wait 0.6 s before confirming (ghost-tap guard).', 'info'); return; }
    if (tNow >= arm.expiresAtMs) { disarmConfirm(); setStatus('Confirmation token expired (ERR_STALE).', 'err'); render(); return; }
    // Consume closure arm before dispatch.
    disarmConfirm();
    if (arm.action === 'revoke_slot') {
      const r = shim.kernel.execHostCtrl({
        op: 'host_fs_revoke_slot', space_id: arm.spaceId, target_slot: arm.targetSlot,
        confirm_token: arm.token, now_ms: shim._nextHostNowMs(),
      });
      if (r && r.ok) {
        setStatus(`Slot #${arm.targetSlot} revoked (boot-local; restores on reload).`, 'ok');
        shim.bumpUiFence('fs_revoke_slot');
      } else {
        setStatus(`Slot revoke failed: ${r?.code || 'ERR_STATE'} ${r?.detail || ''}`.trim(), 'err');
      }
      render();
      return;
    }
    // Durable Space revocation (3:FENCE) routed through shim.mutateFs with full execution-time revalidation!
    const capEpoch = arm.authEpoch, capUiGen = arm.uiGen, expAt = arm.expiresAtMs;
    inFlight = true; render();
    let res = null, failedErr = null;
    try {
      res = await shim.mutateFs(() => {
        if (!isSessionLive() || shim.authEpoch !== capEpoch || uiGen !== capUiGen) {
          return { ok: false, code: 'ERR_LOCKED', detail: 'session or UI fenced before Space revoke' };
        }
        if (nowPerf() >= expAt) return { ok: false, code: 'ERR_STALE', detail: 'confirm deadline expired before commit' };
        return shim.kernel.execHostCtrl({
          op: 'host_fs_revoke_space', space_id: arm.spaceId, target_slot: 0,
          confirm_token: arm.token, now_ms: shim._nextHostNowMs(),
        });
      });
    } catch (err) { failedErr = err; }
    inFlight = false;
    if (!isSessionLive() || shim.authEpoch !== capEpoch) { cleanup(); return; }
    const st1 = getFsStatus();
    if (failedErr || !st1 || st1.mount_phase !== 'writable') {
      setStatus(`Space revoke failed (${failedErr ? String(failedErr.message || failedErr).slice(0, 64) : `mount_phase=${st1?.mount_phase}`}); reload required.`, 'err');
    } else if (!res || !res.ok) {
      setStatus(`Space revoke denied: ${res?.code || 'ERR_STATE'} ${res?.detail || ''}`.trim(), 'err');
    } else {
      setStatus(`Space ${arm.spaceId} durably revoked (epoch=${res.obj_epoch}, fence_seq=${st1.fence_seq}).`, 'ok');
      shim.bumpUiFence('fs_revoke_space');
    }
    render();
  }

  function renderRevokeTab(body, st, insp) {
    if (shim.fsMode !== 'live') {
      body.appendChild(el(doc, 'div', 'fslab-banner fslab-warn', 'Live AlienFS revocation is disabled in ?fs=fixture mode.'));
      return;
    }
    const writable = Boolean(st && st.mount_phase === 'writable');
    if (!writable) {
      body.appendChild(el(doc, 'div', 'fslab-banner fslab-err', `Store is not writable (mount_phase=${st?.mount_phase || 'unknown'}). Revocation controls disabled.`));
    }
    // Spaces cards (mobile-friendly vertical cards, no wide multi-column overflow)
    const spBox = el(doc, 'div', 'fslab-card');
    spBox.appendChild(el(doc, 'div', 'fslab-card-title', `Spaces (fence_seq=${st?.fence_seq || 0})`));
    for (const sp of (Array.isArray(insp?.spaces) ? insp.spaces : [])) {
      const card = el(doc, 'div', 'fslab-subcard');
      card.appendChild(el(doc, 'div', 'fslab-item-txt',
        `Space ${sp.space_id}: ${sp.name} | cls=${sp.min_cls} | epoch=${sp.obj_epoch} | gen=${sp.space_gen} | objs=${sp.obj_count} | ${sp.op_revoked ? 'REVOKED' : 'LIVE'}`));
      const acts = el(doc, 'div', 'fslab-row');
      if (sp.space_id === 1 || sp.space_id === 2) {
        const pb = el(doc, 'button', 'ctrl-btn fslab-btn-sm', 'Probe Access (dom=3)'); pb.type = 'button';
        onTrustedClick(pb, () => {
          const r = queryLive(sp.space_id);
          const v = r && r.ok ? `OK (${r.total_matched} objs)` : `DENIED: ${r?.code || 'ERR_STATE'} (${r?.detail || 'denied'})`;
          probeVerdicts.set(sp.space_id, v);
          render();
        });
        acts.appendChild(pb);
        const ab = el(doc, 'button', 'ctrl-btn ctrl-btn-warn fslab-btn-sm', 'Arm Space Revoke'); ab.type = 'button';
        ab.disabled = !writable || sp.op_revoked || inFlight || armingInFlight;
        onTrustedClick(ab, () => armRevocation('revoke_space', sp.space_id, 0));
        acts.appendChild(ab);
      }
      card.appendChild(acts);
      if (probeVerdicts.has(sp.space_id)) {
        card.appendChild(el(doc, 'div', 'fslab-probe-out', `dom=3 afs_query -> ${probeVerdicts.get(sp.space_id)}`));
      }
      spBox.appendChild(card);
    }
    body.appendChild(spBox);

    // CapRecords cards
    const capBox = el(doc, 'div', 'fslab-card');
    const caps = Array.isArray(insp?.caps) ? insp.caps : [];
    capBox.appendChild(el(doc, 'div', 'fslab-card-title', `CapRecords (Showing ${caps.length} of ${insp?.total_caps ?? caps.length})`));
    for (const c of caps) {
      const card = el(doc, 'div', 'fslab-subcard');
      card.appendChild(el(doc, 'div', 'fslab-item-txt',
        `slot #${c.slot_id} | dom=${c.owner_dom} | sp=${c.space_id} | ops=${c.op_mask} | sinks=${c.sink_mask} | ep=${c.obj_epoch} | ${c.active ? 'ACTIVE' : 'REVOKED'}`));
      if (c.owner_dom !== 1 && c.active) {
        const sb = el(doc, 'button', 'ctrl-btn fslab-btn-sm', 'Arm Slot Revoke (Boot-Local)'); sb.type = 'button';
        sb.disabled = !writable || inFlight || armingInFlight;
        onTrustedClick(sb, () => armRevocation('revoke_slot', c.space_id, c.slot_id));
        card.appendChild(sb);
      }
      capBox.appendChild(card);
    }
    body.appendChild(capBox);

    // Dedicated confirmation bar BELOW card lists (ghost-tap safe separate coordinates)
    if (activeArm) {
      const arm = activeArm;
      const bar = el(doc, 'div', 'fslab-confirm-bar');
      const warn = arm.action === 'revoke_space'
        ? `DURABLE 3:FENCE: Revoking Space ${arm.spaceId} persists across reload in IndexedDB/OPFS${arm.spaceId === 1 ? ' and empties AlienFiles' : ''}. Clear site storage or open ?fs=fixture to reset.`
        : `BOOT-LOCAL: Revoking slot #${arm.targetSlot} on Space ${arm.spaceId} denies dom=3 immediately and restores cleanly on page reload.`;
      bar.appendChild(el(doc, 'div', 'fslab-confirm-warn', warn));
      const row = el(doc, 'div', 'fslab-row');
      const cf = el(doc, 'button', 'ctrl-btn ctrl-btn-warn fslab-btn',
        arm.ready ? (arm.action === 'revoke_space' ? 'Confirm Durable Revoke (3:FENCE)' : 'Confirm Slot Revoke') : 'Enabling confirm (0.6 s)...');
      cf.type = 'button';
      cf.dataset.alienConfirm = arm.action === 'revoke_space' ? 'revoke-space' : 'revoke-slot';
      cf.disabled = !arm.ready || inFlight;
      onTrustedClick(cf, (ev) => commitArmedRevocation(arm, ev));
      const cx = el(doc, 'button', 'ctrl-btn fslab-btn-sm', 'Cancel'); cx.type = 'button';
      onTrustedClick(cx, () => { disarmConfirm(); setStatus('Cancelled revocation arm.', 'info'); render(); });
      row.append(cf, cx); bar.appendChild(row); body.appendChild(bar);
    }
  }

  // --- Tab 3: Live 2-Node AOSYNC1 Authenticated Merkle Sync ---
  async function runSyncOp(label, fn) {
    if (inFlight || !isSessionLive() || !fsSync) return;
    const capEpoch = shim.authEpoch;
    inFlight = true; render();
    let r = null;
    try { r = await fn(); } catch (err) { r = { ok: false, code: 'ERR_STATE', detail: String(err?.message || err) }; }
    inFlight = false;
    if (!isSessionLive() || shim.authEpoch !== capEpoch) { cleanup(); return; }
    if (r && r.ok) {
      if (r.node_a && r.node_b) syncState = r;
      syncBanner = `${label}: OK`;
    } else {
      syncBanner = `${label} failed: ${r?.code || 'ERR_STATE'} ${r?.detail || ''}`.trim();
    }
    render();
  }

  function renderNodeCard(title, node, allowDelete) {
    const card = el(doc, 'div', 'fslab-card');
    card.appendChild(el(doc, 'div', 'fslab-card-title', `${title} (gen=${node.space_gen}, objs=${node.obj_count}, ${node.used_bytes}/${node.max_bytes} B)`));
    if (node.truncated) card.appendChild(el(doc, 'div', 'fslab-hint', `Showing ${node.objects.length} of ${node.obj_count} objects.`));
    if (!node.objects || node.objects.length === 0) {
      card.appendChild(el(doc, 'div', 'fslab-hint', 'No synced objects yet.'));
    } else {
      for (const o of node.objects) {
        const row = el(doc, 'div', 'fslab-item');
        const clsTag = o.syncable ? 'SYNCABLE' : 'LOCAL-ONLY (CLS-SENSITIVE)';
        const cidPart = o.cid_short ? ` | ${o.cid_short}` : ' | cid redacted';
        row.appendChild(el(doc, 'span', `fslab-item-txt${o.syncable ? '' : ' fslab-secret-txt'}`, `#${o.obj_id} ${o.label} [${clsTag}] (${o.size} B${cidPart})`));
        if (allowDelete) {
          const db = el(doc, 'button', 'ctrl-btn fslab-btn-sm', 'Delete'); db.type = 'button'; db.disabled = inFlight;
          onTrustedClick(db, () => runSyncOp(`Delete #${o.obj_id}`, () => fsSync.deleteNodeA(o.obj_id)));
          row.appendChild(db);
        }
        card.appendChild(row);
      }
    }
    return card;
  }

  // L9: Shared probe runner guarding fsSync, inFlight, and session authEpoch.
  async function runProbeOp(fn) {
    if (inFlight || !isSessionLive() || !fsSync) return;
    const capEpoch = shim.authEpoch;
    inFlight = true; render();
    try {
      const { results, banner } = await fn();
      if (isSessionLive() && shim.authEpoch === capEpoch) { syncAttackResults = results; if (banner) syncBanner = banner; }
    } catch (err) {
      if (isSessionLive() && shim.authEpoch === capEpoch) syncBanner = `Probe error: ${String(err?.message || err).slice(0, 64)}`;
    }
    inFlight = false;
    if (!isSessionLive() || shim.authEpoch !== capEpoch) { cleanup(); return; }
    render();
  }

  function renderSyncTab(body) {
    const cidTxt = fsSync?.verifiedCid ? `Verified alien_fs_sync.wasm SHA-256: ${fsSync.verifiedCid.slice(0, 16)}... (0 imports; in-process shared peer 101 sandbox)` : 'Lazy Wasm not loaded yet (0 bytes fetched on cold boot; in-process shared peer 101 sandbox).';
    body.appendChild(el(doc, 'div', 'fslab-meta fslab-break', cidTxt));
    if (syncBanner) body.appendChild(el(doc, 'div', 'fslab-banner', syncBanner));

    const ctrl = el(doc, 'div', 'fslab-row');
    const bInit = el(doc, 'button', 'ctrl-btn ctrl-btn-accent fslab-btn-sm', syncState ? 'Reset Nodes' : 'Init 2-Node Wasm'); bInit.type = 'button'; bInit.disabled = inFlight;
    onTrustedClick(bInit, () => runSyncOp('Init 2-Node Sandbox', () => fsSync.initDemo()));
    ctrl.appendChild(bInit);

    const ready = Boolean(syncState && syncState.ready);
    const phase = syncState?.phase || 'uninitialized';
    const bNote = el(doc, 'button', 'ctrl-btn fslab-btn-sm', '+ Syncable Note (A)'); bNote.type = 'button'; bNote.disabled = !ready || inFlight;
    onTrustedClick(bNote, () => runSyncOp('Put Syncable Note', () => fsSync.putNodeA(`note_${(syncState?.node_a?.space_gen || 0) + 1}.md`, 'Synced across AOSYNC1 Merkle diff.', true)));
    const bSec = el(doc, 'button', 'ctrl-btn fslab-btn-sm', '+ Local Secret (A)'); bSec.type = 'button'; bSec.disabled = !ready || inFlight;
    onTrustedClick(bSec, () => runSyncOp('Put Local Secret', () => fsSync.putNodeA(`secret_${(syncState?.node_a?.space_gen || 0) + 1}.sec`, 'SYNTHETIC-DEMO-SECRET', false)));
    const bExp = el(doc, 'button', 'ctrl-btn ctrl-btn-accent fslab-btn-sm', '1. Export AOSYNC1 Delta'); bExp.type = 'button'; bExp.disabled = !ready || phase === 'applied_unacked' || inFlight;
    onTrustedClick(bExp, () => runSyncOp('Export AOSYNC1 Delta', () => fsSync.exportDelta()));
    const bImp = el(doc, 'button', 'ctrl-btn ctrl-btn-accent fslab-btn-sm', '2. Import on B & ACK on A'); bImp.type = 'button'; bImp.disabled = !ready || phase !== 'exported' || inFlight;
    onTrustedClick(bImp, () => runSyncOp('Import on B & ACK on A', async () => {
      const r1 = await fsSync.importNodeB();
      if (!r1 || !r1.ok) return r1;
      syncState = r1;
      return await fsSync.ackNodeA();
    }));
    ctrl.append(bNote, bSec, bExp, bImp);
    if (phase === 'applied_unacked') {
      const bAck = el(doc, 'button', 'ctrl-btn ctrl-btn-warn fslab-btn-sm', 'Retry ACK (Node A)'); bAck.type = 'button'; bAck.disabled = inFlight;
      onTrustedClick(bAck, () => runSyncOp('Retry ACK', () => fsSync.ackNodeA()));
      ctrl.appendChild(bAck);
    }
    body.appendChild(ctrl);

    if (ready) {
      body.appendChild(el(doc, 'div', 'fslab-meta', `phase=${phase} | outbound_acked=${syncState.outbound_acked} | node_b.last_remote_seq=${syncState.last_remote_seq}`));
      const psum = syncState.pending_summary;
      if (psum && typeof psum === 'object') {
        const dBox = el(doc, 'div', 'fslab-card');
        dBox.appendChild(el(doc, 'div', 'fslab-card-title', `Pending AOSYNC1 Delta (${psum.delta_bytes} B)`));
        dBox.appendChild(el(doc, 'div', 'fslab-meta fslab-break',
          `entries=${psum.exported_entries} | deletes=${psum.exported_deletes} | filtered_local=${psum.filtered_local_only} | nodes=${psum.nodes_sent} | leaves=${psum.leaves_sent} | reused=${psum.cids_reused}`));
        dBox.appendChild(el(doc, 'div', 'fslab-hex fslab-break', `digest=${psum.manifest_digest_hex}`));
        dBox.appendChild(el(doc, 'div', 'fslab-hex fslab-break', `wire=${psum.wire_hex_preview}...`));
        body.appendChild(dBox);
      }
      body.appendChild(renderNodeCard('Node A (Source, Shared Peer 101)', syncState.node_a, true));
      body.appendChild(renderNodeCard('Node B (Target, Shared Peer 101)', syncState.node_b, false));
    }

    // Adversarial Attack Probes (M5: in-process supervisor-minted transport & ACK sandbox)
    const atkBox = el(doc, 'div', 'fslab-card');
    atkBox.appendChild(el(doc, 'div', 'fslab-card-title', 'Adversarial AOSYNC1 Attack Probes (Isolated Scratch Pair)'));
    const atkRow = el(doc, 'div', 'fslab-row');
    const bAll = el(doc, 'button', 'ctrl-btn ctrl-btn-warn fslab-btn-sm', 'Run All 4 Probes'); bAll.type = 'button'; bAll.disabled = inFlight;
    onTrustedClick(bAll, () => runProbeOp(async () => {
      const rs = await fsSync.runAllAttackProbes();
      return { results: rs, banner: `Probes complete: ${rs.filter((x) => x.exact_match).length}/4 exact blocks` };
    }));
    atkRow.appendChild(bAll);
    for (const k of SYNC_ATTACK_KINDS) {
      const kb = el(doc, 'button', 'ctrl-btn fslab-btn-sm', k.label); kb.type = 'button'; kb.disabled = inFlight;
      onTrustedClick(kb, () => runProbeOp(async () => {
        const r = await fsSync.runAttackProbe(k.id, true);
        return { results: [{ ...r, expected_code: k.expectCode, exact_match: Boolean(r?.ok && r?.control_ok && r?.blocked && r?.code === k.expectCode && r?.probe_target_unchanged) }] };
      }));
      atkRow.appendChild(kb);
    }
    atkBox.appendChild(atkRow);
    for (const r of syncAttackResults) {
      const ok = r.exact_match;
      atkBox.appendChild(el(doc, 'div', `fslab-probe-out${ok ? ' fslab-ok-txt' : ' fslab-err-txt'}`,
        `${r.kind}: ${r.blocked ? 'BLOCKED' : 'UNBLOCKED'} (${r.code}${r.fetch_code ? ` / fetch:${r.fetch_code}` : ''}) | ctrl=${r.control_ok} | target_unchanged=${r.probe_target_unchanged}`));
    }
    body.appendChild(atkBox);
  }

  function render() {
    if (!isSessionLive()) { cleanup(); return; }
    panel.replaceChildren();
    const hdr = el(doc, 'div', 'fslab-header');
    hdr.appendChild(el(doc, 'strong', 'fslab-title', 'AlienFS Lab'));
    const closeBtn = el(doc, 'button', 'ctrl-btn fslab-btn-sm', 'Close'); closeBtn.type = 'button';
    onTrustedClick(closeBtn, () => { uiGen++; disarmConfirm(); panel.hidden = true; if (opts.onClose) opts.onClose(); });
    hdr.appendChild(closeBtn);
    panel.appendChild(hdr);

    const tabs = el(doc, 'div', 'fslab-tabs');
    for (const [id, lbl] of [['snapshots', 'CoW Snapshots'], ['revoke', 'Revoke & Caps'], ['sync', '2-Node Sync']]) {
      const tb = el(doc, 'button', `ctrl-btn fslab-tab${activeTab === id ? ' ctrl-btn-accent' : ''}`, lbl); tb.type = 'button';
      onTrustedClick(tb, () => {
        activeTab = id; uiGen++; disarmConfirm(); render();
        if (id === 'sync' && !syncState && !inFlight) runSyncOp('Init 2-Node Sandbox', () => fsSync.initDemo());
      });
      tabs.appendChild(tb);
    }
    panel.appendChild(tabs);

    if (statusMsg) panel.appendChild(el(doc, 'div', `fslab-banner${statusKind === 'err' ? ' fslab-err' : (statusKind === 'ok' ? ' fslab-ok' : '')}`, statusMsg));
    const body = el(doc, 'div', 'fslab-body');
    const st = getFsStatus();
    const insp = activeTab === 'sync' ? null : inspectLive();
    if (activeTab === 'snapshots') renderSnapshotsTab(body, st, insp);
    else if (activeTab === 'revoke') renderRevokeTab(body, st, insp);
    else renderSyncTab(body);
    panel.appendChild(body);
  }

  // Re-check active confirmation expiry on visibilitychange resume (handles iOS background timer throttling).
  if (doc && typeof doc.addEventListener === 'function') {
    doc.addEventListener('visibilitychange', () => {
      if (activeArm && nowPerf() >= activeArm.expiresAtMs) {
        disarmConfirm();
        if (!panel.hidden) { setStatus('Confirmation token expired while backgrounded.', 'info'); render(); }
      }
    });
  }

  render();
  return { cleanup, onFence, refresh: render };
}
