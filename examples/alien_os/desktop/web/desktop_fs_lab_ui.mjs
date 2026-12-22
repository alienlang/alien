// examples/alien_os/desktop/web/desktop_fs_lab_ui.mjs -- Interactive AlienFS Lab Drawer.
import { domEl, bytesToHex } from './desktop_core.mjs';
import { SYNC_ATTACK_KINDS } from './desktop_fs_sync_bridge.mjs';

const TE = new TextEncoder(), FENCE_REASONS = new Set('kernel_lock,watchdog,sak,quarantine,framed_ro,halt,boot'.split(','));

export function mountFsLabPanel(panel, shim, fsSync, opts = {}) {
  const doc = panel.ownerDocument, h = (t, o, ...ks) => domEl(doc, t, o, ...ks), card = (t, ...ks) => h('div', 'fslab-card', h('div', { cls: 'fslab-card-title', text: t }), ...ks), ban = (c, t) => h('div',
    { cls: `fslab-banner${c ? ' ' + c : ''}`, text: t }), row = (...ks) => h('div', 'fslab-row', ...ks), txt = (cls, text) => h('div', { cls, text });
  const nowP = () => (typeof performance?.now === 'function' ? performance.now() : Date.now()), delayMs = Number.isSafeInteger(opts.confirmDelayMs) && opts.confirmDelayMs >= 0 ? opts.confirmDelayMs : 600,
    ttlMs = Number.isSafeInteger(opts.confirmTtlMs) && opts.confirmTtlMs >= 50 ? opts.confirmTtlMs : 30000;
  let tab = 'snapshots', spId = 2, snCnt = 1, uiGen = 1, busy = false, arming = false, arm = null, tmD = null, tmE = null, msg = '', kind = 'info', atkRes = [], sBan = '', sSt = null, dLbl = '', dTxt = 'CoW snapshot test note', dSn = '';
  const probes = new Map(), live = () => Boolean(shim?.kernel && !shim.locked && !shim.framedRo && !shim.halted), fsSt = () => { try { return shim.kernel.execHostCtrl({ op: 'host_fs_status' }); } catch (_) { return null; } };
  const disarm = () => { if (tmD !== null) { clearTimeout(tmD); tmD = null; } if (tmE !== null) { clearTimeout(tmE); tmE = null; } arm = null; arming = false; }, setS = (m, k = 'info') => { msg = String(m || ''); kind = k; };
  const btn = (cls, text, fn, dis = false, ex = null) => h('button', { cls, text, type: 'button', disabled: Boolean(dis), ...ex, on: { click: (ev) => { if (ev.isTrusted !== true) { if (shim?.input) shim.input.droppedUntrusted++;
    return; } if (!live()) return cleanup();
    fn(ev); } } });
  const inp = (ph, val, aria, fn) => h('input', { cls: 'fslab-input', type: 'text', placeholder: ph, value: val, 'aria-label': aria, on: { input: (ev) => fn(ev.target.value) } }), afs = (ep, op, a) => (!live() ||
    shim.fsMode !== 'live') ? null : shim._afs(ep, op, a);
  const cleanup = () => { uiGen++; disarm(); busy = false; sSt = null; atkRes = []; sBan = msg = dLbl = dSn = ''; dTxt = 'CoW snapshot test note'; probes.clear(); fsSync?.onLockFence(); panel.replaceChildren(); };
  const onFence = (r) => { if (FENCE_REASONS.has(r) || !live()) return cleanup(); uiGen++; disarm(); if (!panel.hidden) render(); };
  async function mutate(lbl, buildOp, onOk, tag = 'fs_mutation', ex = null) {
    if (busy || !live() || shim.fsMode !== 'live') return;
    if (!ex?.skipW) { const s0 = fsSt(); if (!s0 || s0.mount_phase !== 'writable') { setS(`Refused: mount_phase=${s0?.mount_phase || 'unknown'}`, 'err'); return render(); } }
    const ce = ex?.capEpoch ?? shim.authEpoch, cg = ex?.capUiGen ?? uiGen; busy = true; render();
    let r = null, err = null; try { r = await shim.mutateFs(() => (!live() || shim.authEpoch !== ce || uiGen !== cg) ? { ok: false, code: 'ERR_LOCKED', detail: 'session or UI fenced before commit' } : buildOp()); } catch (e) { err = e; }
    busy = false; if (!live() || shim.authEpoch !== ce) return cleanup();
    const s1 = fsSt();
    if (err || !s1 || s1.mount_phase !== 'writable') { disarm();
      setS(`${lbl} failed (${err ? String(err.message || err).slice(0, 64) : `mount_phase=${s1?.mount_phase || 'persist_uncertain'}`}); reload or use recovery controls.`, 'err'); return render(); }
    if (!r?.ok) { setS(`${lbl} denied: ${r?.code || 'ERR_STATE'} ${r?.detail || ''}`.trim(), 'err'); return render(); }
    onOk?.(r, s1); shim.bumpUiFence(tag); render();
  }
  function armRev(action, spaceId, slot) {
    if (arming || busy || !live() || shim.fsMode !== 'live') return; const st = fsSt(); if (!st || st.mount_phase !== 'writable') { setS(`Cannot arm: mount_phase=${st?.mount_phase || 'unknown'}`, 'err'); return render(); }
    disarm(); arming = true; const ce = shim.authEpoch, cb = shim.kernel.execHostCtrl({ op: 'host_fs_confirm_begin', action, space_id: spaceId, target_slot: action === 'revoke_slot' ? slot : 0, now_ms: shim._nextHostNowMs() });
    arming = false; if (!live() || shim.authEpoch !== ce) return cleanup(); if (!cb?.ok || !cb.confirm_token) { setS(`Confirm arm failed: ${cb?.code || 'ERR_STATE'}`, 'err'); return render(); }
    const at = nowP(), a = { uiGen, authEpoch: ce, action, spaceId, targetSlot: action === 'revoke_slot' ? slot : 0, token: cb.confirm_token, armedAtMs: at, expiresAtMs: at + ttlMs, ready: delayMs === 0 }; arm = a;
    if (delayMs > 0) tmD = setTimeout(() => { if (arm === a) { a.ready = true; render(); } }, delayMs); tmE = setTimeout(() => { if (arm === a) { disarm(); setS('Confirmation token expired (30 s TTL).', 'info'); render(); } }, ttlMs);
    setS(`Armed ${action} on Space ${spaceId}${action === 'revoke_slot' ? ` slot #${slot}` : ''}. Confirm below after 0.6 s.`, 'info'); render();
  }
  async function commitArm(a, ev) {
    if (!a || arm !== a) return; const tn = nowP(); if (ev.isTrusted !== true || !live() || shim.authEpoch !== a.authEpoch || uiGen !== a.uiGen) { disarm(); return render(); }
    if (tn - a.armedAtMs < delayMs) return setS('Wait 0.6 s before confirming (ghost-tap guard).', 'info'); if (tn >= a.expiresAtMs) { disarm(); setS('Confirmation token expired (ERR_STALE).', 'err'); return render(); }
    disarm();
    if (a.action === 'revoke_slot') { const r = shim.kernel.execHostCtrl({ op: 'host_fs_revoke_slot', space_id: a.spaceId, target_slot: a.targetSlot, confirm_token: a.token, now_ms: shim._nextHostNowMs() });
      if (r?.ok) { setS(`Slot #${a.targetSlot} revoked (boot-local; restores on reload).`, 'ok'); shim.bumpUiFence('fs_revoke_slot'); } else setS(`Slot revoke failed: ${r?.code || 'ERR_STATE'} ${r?.detail || ''}`.trim(), 'err');
      return render(); }
    await mutate('Space revoke',
      () => (nowP() >= a.expiresAtMs ? { ok: false, code: 'ERR_STALE', detail: 'confirm deadline expired before commit' } : shim.kernel.execHostCtrl({ op: 'host_fs_revoke_space', space_id: a.spaceId, target_slot: 0,
        confirm_token: a.token, now_ms: shim._nextHostNowMs() })),
      (r, s1) => setS(`Space ${a.spaceId} durably revoked (epoch=${r.obj_epoch}, fence_seq=${s1.fence_seq}).`, 'ok'), 'fs_revoke_space', { skipW: true, capEpoch: a.authEpoch, capUiGen: a.uiGen });
  }
  async function syncTask(fn, onR) {
    if (busy || !live() || !fsSync) return; const ce = shim.authEpoch; busy = true; render();
    try { const o = await fn(); if (live() && shim.authEpoch === ce) onR(o); } catch (e) { if (live() && shim.authEpoch === ce) sBan = `Sync error: ${String(e?.message || e).slice(0, 64)}`; }
    busy = false; if (!live() || shim.authEpoch !== ce) return cleanup(); render();
  }
  const syncOp = (lbl, fn) => syncTask(fn, (r) => { if (r?.ok) { if (r.node_a && r.node_b) sSt = r; sBan = `${lbl}: OK`; } else sBan = `${lbl} failed: ${r?.code || 'ERR_STATE'} ${r?.detail || ''}`.trim(); });
  const nodeCard = (t, nd, allowDel) => card(`${t} (gen=${nd.space_gen}, objs=${nd.obj_count}, ${nd.used_bytes}/${nd.max_bytes} B)`, nd.truncated && txt('fslab-hint', `Showing ${nd.objects.length} of ${nd.obj_count} objects.`),
    !nd.objects?.length ? txt('fslab-hint',
    'No synced objects yet.') : nd.objects.map((o) => h('div', 'fslab-item', h('span',
      { cls: `fslab-item-txt${o.syncable ? '' : ' fslab-secret-txt'}`, text: `#${o.obj_id} ${o.label} [${o.syncable ? 'SYNCABLE' : 'LOCAL-ONLY (CLS-SENSITIVE)'}] (${o.size} B${o.cid_short ? ` | ${o.cid_short}` : ' | cid redacted'})` }),
      allowDel && btn('ctrl-btn fslab-btn-sm', 'Delete', () => syncOp(`Delete #${o.obj_id}`, () => fsSync.deleteNodeA(o.obj_id)), busy))));
  function render() {
    if (!live()) return cleanup(); panel.replaceChildren();
    const body = h('div', 'fslab-body'), st = fsSt(), insp = tab === 'sync' ? null : afs('shim:inspector', 'afs_inspect_caps', { cap_offset: 0, cap_limit: 64, snap_offset: 0, snap_limit: 16 }), w = st?.mount_phase === 'writable';
    if (tab === 'snapshots') {
      if (shim.fsMode !== 'live') body.appendChild(ban('fslab-warn', 'Live AlienFS is disabled in ?fs=fixture mode. Reload without ?fs=fixture to use live CoW snapshots and rollback.'));
      else {
        const sp = (Array.isArray(insp?.spaces) ? insp.spaces : []).find((s) => s.space_id === spId), rev = Boolean(sp?.op_revoked), canM = w && !rev && !busy, lIn = inp('filename.md', dLbl || `note_${sp ? sp.space_gen + 1 : 1}.md`,
          'File label', (v) => { dLbl = v; }), tIn = inp('File content (UTF-8)', dTxt, 'File content', (v) => { dTxt = v; }), sIn = inp('snap-name', dSn || `snap-${snCnt}`, 'Snapshot name', (v) => { dSn = v; }),
          snaps = (Array.isArray(insp?.snapshots) ? insp.snapshots : []).filter((x) => x.space_id === spId), q = afs('shim:files', 'afs_query', { space_id: spId, limit: 32, offset: 0 }), rows = (q?.ok &&
          Array.isArray(q.rows)) ? q.rows : [];
        body.append(...[!w && ban('fslab-err', `Store is read-only/uncertain (mount_phase=${st?.mount_phase || 'unknown'}). Use recovery controls in the top bar or reload.`),
          row(...[[2, 'Space 2: user_notes'], [1, 'Space 1: user_photos']].map(([sid, lb]) => btn(`ctrl-btn fslab-pill${spId === sid ? ' ctrl-btn-accent' : ''}`, lb, () => { spId = sid;
          uiGen++; disarm(); render(); }))),
          sp && txt('fslab-meta',
            `phase=${st?.mount_phase || '?'} | gen=${sp.space_gen} | epoch=${sp.obj_epoch} | objs=${sp.obj_count} | snaps=${sp.snap_count} | ${sp.used_bytes}/${sp.max_bytes} B | dirty=${st?.dirty_seq || 0} | fence=${st?.fence_seq || 0}${rev ? ' | REVOKED' : ''}`),
          rev && ban('fslab-err', `Space ${spId} is durably revoked (3:FENCE). Put, delete, snapshot, and rollback are disabled and rejected by the kernel.`),
          card('Write Live Text Note (afs_put, TYPE-TEXT)', h('div', 'fslab-form', lIn, tIn, btn('ctrl-btn ctrl-btn-accent fslab-btn', '+ Put File', () => { const lb = lIn.value.trim();
            mutate(`Put ${lb}`, () => afs('shim:files', 'afs_put', { space_id: spId, type_bit: 32, req_cls: 3, req_sinks: 7, label: lb, tags: ['lab'], payload_hex: bytesToHex(TE.encode(tIn.value || lb)) }) || { ok: false,
              code: 'ERR_STATE' }, (r) => { dLbl = '';
              setS(`Saved ${lb} (obj #${r.obj_id}, gen ${r.space_gen})`, 'ok'); }); }, !canM))),
          card('O(1) CoW Snapshot & Time-Travel Rollback', h('div', 'fslab-form', sIn, btn('ctrl-btn fslab-btn', 'Take CoW Snapshot', () => { const nm = sIn.value.trim();
            mutate(`Snapshot ${nm}`, () => afs('shim:files', 'afs_snapshot', { space_id: spId, name: nm }) || { ok: false, code: 'ERR_STATE' }, (r) => { snCnt++; dSn = '';
              setS(`Created CoW snapshot #${r.snap_id} "${nm}" (gen ${r.space_gen})`, 'ok'); }); }, !canM)), insp?.snaps_truncated && txt('fslab-hint',
                `Showing ${insp.snapshots.length} of ${insp.total_snaps} total snapshots.`), !snaps.length ? txt('fslab-hint',
                'No snapshots in this Space yet. Take one, mutate/delete files, then click Rollback.') : snaps.map((sn) => h('div', 'fslab-item', h('span',
                  { cls: 'fslab-item-txt', text: `#${sn.snap_id} ${sn.name} (gen ${sn.space_gen})` }), btn('ctrl-btn ctrl-btn-warn fslab-btn-sm', 'Rollback',
                  () => mutate(`Rollback #${sn.snap_id}`, () => afs('shim:files', 'afs_rollback', { space_id: spId, snap_id: sn.snap_id }) || { ok: false, code: 'ERR_STATE' },
                    (r) => setS(`Time-traveled Space ${spId} to #${sn.snap_id} "${sn.name}" (new gen ${r.space_gen})`, 'ok')),
                  !canM)))),
          card(`Objects in Space ${spId} (Showing ${rows.length} of ${q?.total_matched ?? rows.length})`, q && !q.ok ? txt('fslab-hint fslab-err-txt',
            `afs_query (dom=3): ${q.code} ${q.detail || ''}`) : !rows.length ? txt('fslab-hint',
            'No objects in Space.') : rows.map((r) => h('div', 'fslab-item', h('span', { cls: 'fslab-item-txt', text: `#${r.obj_id} ${r.label} (rev ${r.rev}, ${String(r.cid || '').slice(0, 8)})` }), btn('ctrl-btn fslab-btn-sm',
              'Delete', () => mutate(`Delete #${r.obj_id}`, () => afs('shim:files', 'afs_delete', { space_id: spId, obj_id: r.obj_id }) || { ok: false, code: 'ERR_STATE' },
                () => setS(`Deleted #${r.obj_id} "${r.label}" (use Rollback to resurrect)`, 'ok')),
              !canM))))].filter(Boolean));
      }
    } else if (tab === 'revoke') {
      if (shim.fsMode !== 'live') body.appendChild(ban('fslab-warn', 'Live AlienFS revocation is disabled in ?fs=fixture mode.'));
      else {
        const caps = Array.isArray(insp?.caps) ? insp.caps : [];
        body.append(...[!w && ban('fslab-err', `Store is not writable (mount_phase=${st?.mount_phase || 'unknown'}). Revocation controls disabled.`),
          card(`Spaces (fence_seq=${st?.fence_seq || 0})`,
            ...(Array.isArray(insp?.spaces) ? insp.spaces : []).map((sp) => h('div', 'fslab-subcard', txt('fslab-item-txt',
              `Space ${sp.space_id}: ${sp.name} | cls=${sp.min_cls} | epoch=${sp.obj_epoch} | gen=${sp.space_gen} | objs=${sp.obj_count} | ${sp.op_revoked ? 'REVOKED' : 'LIVE'}`), row((sp.space_id === 1 || sp.space_id === 2) &&
              [btn('ctrl-btn fslab-btn-sm', 'Probe Access (dom=3)', () => { const r = afs('shim:files', 'afs_query', { space_id: sp.space_id, limit: 32, offset: 0 });
            probes.set(sp.space_id, r?.ok ? `OK (${r.total_matched} objs)` : `DENIED: ${r?.code || 'ERR_STATE'} (${r?.detail || 'denied'})`);
            render(); }), btn('ctrl-btn ctrl-btn-warn fslab-btn-sm', 'Arm Space Revoke', () => armRev('revoke_space', sp.space_id, 0), !w || sp.op_revoked || busy || arming)]), probes.has(sp.space_id) && txt('fslab-probe-out',
              `dom=3 afs_query -> ${probes.get(sp.space_id)}`)))),
          card(`CapRecords (Showing ${caps.length} of ${insp?.total_caps ?? caps.length})`,
            ...caps.map((c) => h('div', 'fslab-subcard', txt('fslab-item-txt',
              `slot #${c.slot_id} | dom=${c.owner_dom} | sp=${c.space_id} | ops=${c.op_mask} | sinks=${c.sink_mask} | ep=${c.obj_epoch} | ${c.active ? 'ACTIVE' : 'REVOKED'}`), c.owner_dom !== 1 && c.active && btn('ctrl-btn fslab-btn-sm',
              'Arm Slot Revoke (Boot-Local)', () => armRev('revoke_slot', c.space_id, c.slot_id), !w || busy || arming)))),
          arm && h('div', 'fslab-confirm-bar',
            txt('fslab-confirm-warn',
              arm.action === 'revoke_space' ? `DURABLE 3:FENCE: Revoking Space ${arm.spaceId} persists across reload in IndexedDB/OPFS${arm.spaceId === 1 ? ' and empties AlienFiles' : ''}. Clear site storage or open ?fs=fixture to reset.` : `BOOT-LOCAL: Revoking slot #${arm.targetSlot} on Space ${arm.spaceId} denies dom=3 immediately and restores cleanly on page reload.`),
            row(btn('ctrl-btn ctrl-btn-warn fslab-btn', arm.ready ? (arm.action === 'revoke_space' ? 'Confirm Durable Revoke (3:FENCE)' : 'Confirm Slot Revoke') : 'Enabling confirm (0.6 s)...', (ev) => commitArm(arm, ev),
              !arm.ready || busy, { dataset: { alienConfirm: arm.action === 'revoke_space' ? 'revoke-space' : 'revoke-slot' } }), btn('ctrl-btn fslab-btn-sm', 'Cancel', () => { disarm();
            setS('Cancelled revocation arm.', 'info'); render(); })))].filter(Boolean));
      }
    } else {
      const rdy = Boolean(sSt?.ready), ph = sSt?.phase || 'uninitialized', ps = sSt?.pending_summary;
      body.append(...[txt('fslab-meta fslab-break',
        fsSync?.verifiedCid ? `Verified alien_fs_sync.wasm SHA-256: ${fsSync.verifiedCid.slice(0, 16)}... (0 imports; in-process shared peer 101 sandbox)` : 'Lazy Wasm not loaded yet (0 bytes fetched on cold boot; in-process shared peer 101 sandbox).'),
        sBan && ban('', sBan),
        row(btn('ctrl-btn ctrl-btn-accent fslab-btn-sm', sSt ? 'Reset Nodes' : 'Init 2-Node Wasm', () => syncOp('Init 2-Node Sandbox', () => fsSync.initDemo()), busy), btn('ctrl-btn fslab-btn-sm', '+ Syncable Note (A)',
          () => syncOp('Put Syncable Note', () => fsSync.putNodeA(`note_${(sSt?.node_a?.space_gen || 0) + 1}.md`, 'Synced across AOSYNC1 Merkle diff.', true)), !rdy || busy), btn('ctrl-btn fslab-btn-sm', '+ Local Secret (A)',
          () => syncOp('Put Local Secret', () => fsSync.putNodeA(`secret_${(sSt?.node_a?.space_gen || 0) + 1}.sec`, 'SYNTHETIC-DEMO-SECRET', false)), !rdy || busy), btn('ctrl-btn ctrl-btn-accent fslab-btn-sm', '1. Export AOSYNC1 Delta',
          () => syncOp('Export AOSYNC1 Delta', () => fsSync.exportDelta()), !rdy || ph === 'applied_unacked' || busy), btn('ctrl-btn ctrl-btn-accent fslab-btn-sm', '2. Import on B & ACK on A',
          () => syncOp('Import on B & ACK on A', async () => { const r1 = await fsSync.importNodeB();
          if (!r1?.ok) return r1; sSt = r1;
          return fsSync.ackNodeA(); }), !rdy || ph !== 'exported' || busy), ph === 'applied_unacked' && btn('ctrl-btn ctrl-btn-warn fslab-btn-sm', 'Retry ACK (Node A)', () => syncOp('Retry ACK', () => fsSync.ackNodeA()), busy)),
        rdy && txt('fslab-meta', `phase=${ph} | outbound_acked=${sSt.outbound_acked} | node_b.last_remote_seq=${sSt.last_remote_seq}`),
        rdy && ps && typeof ps === 'object' && card(`Pending AOSYNC1 Delta (${ps.delta_bytes} B)`,
          txt('fslab-meta fslab-break', `entries=${ps.exported_entries} | deletes=${ps.exported_deletes} | filtered_local=${ps.filtered_local_only} | nodes=${ps.nodes_sent} | leaves=${ps.leaves_sent} | reused=${ps.cids_reused}`),
          txt('fslab-hex fslab-break', `digest=${ps.manifest_digest_hex}`), txt('fslab-hex fslab-break', `wire=${ps.wire_hex_preview}...`)),
        rdy && nodeCard('Node A (Source, Shared Peer 101)', sSt.node_a, true), rdy && nodeCard('Node B (Target, Shared Peer 101)', sSt.node_b, false),
        card('Adversarial AOSYNC1 Attack Probes (Isolated Scratch Pair)', row(btn('ctrl-btn ctrl-btn-warn fslab-btn-sm', 'Run All 4 Probes', () => syncTask(async () => { const rs = await fsSync.runAllAttackProbes();
          return { results: rs, banner: `Probes complete: ${rs.filter((x) => x.exact_match).length}/4 exact blocks` }; }, (o) => { atkRes = o.results;
          sBan = o.banner; }), busy), ...SYNC_ATTACK_KINDS.map((k) => btn('ctrl-btn fslab-btn-sm', k.label, () => syncTask(async () => { const r = await fsSync.runAttackProbe(k.id, true);
            return [{ ...r, expected_code: k.expectCode, exact_match: Boolean(r?.ok && r?.control_ok && r?.blocked && r?.code === k.expectCode && r?.probe_target_unchanged) }]; }, (rs) => { atkRes = rs; }), busy))),
              ...atkRes.map((r) => txt(`fslab-probe-out${r.exact_match ? ' fslab-ok-txt' : ' fslab-err-txt'}`,
                `${r.kind}: ${r.blocked ? 'BLOCKED' : 'UNBLOCKED'} (${r.code}${r.fetch_code ? ` / fetch:${r.fetch_code}` : ''}) | ctrl=${r.control_ok} | target_unchanged=${r.probe_target_unchanged}`)))].filter(Boolean));
    }
    panel.append(...[h('div', 'fslab-header', h('strong', { cls: 'fslab-title', text: 'AlienFS Lab' }), btn('ctrl-btn fslab-btn-sm', 'Close', () => { uiGen++; disarm(); panel.hidden = true;
      opts.onClose?.(); })), h('div', 'fslab-tabs',
        ...[['snapshots', 'CoW Snapshots'], ['revoke', 'Revoke & Caps'], ['sync', '2-Node Sync']].map(([id, lb]) => btn(`ctrl-btn fslab-tab${tab === id ? ' ctrl-btn-accent' : ''}`, lb, () => { tab = id;
        uiGen++; disarm(); render();
        if (id === 'sync' && !sSt && !busy) syncOp('Init 2-Node Sandbox', () => fsSync.initDemo()); }))), msg && ban(kind === 'err' ? 'fslab-err' : (kind === 'ok' ? 'fslab-ok' : ''), msg), body].filter(Boolean));
  }
  doc?.addEventListener?.('visibilitychange', () => { if (arm && nowP() >= arm.expiresAtMs) { disarm(); if (!panel.hidden) { setS('Confirmation token expired while backgrounded.', 'info'); render(); } } });
  render(); return { cleanup, onFence, refresh: render };
}
