// examples/alien_os/desktop/web/desktop_fs_lab_ui.mjs -- AlienFS Lab drawer shell: write transactions, confirmation timers
// and sync RPC. Layout, requests and messages come from the Pure Alien view model (desktop_ui_fslab.aln).
import { bytesToHex, ui, viewer } from './desktop_core.mjs';
import { SYNC_ATTACK_KINDS, attackVerdict } from './desktop_fs_sync_bridge.mjs';

const TE = new TextEncoder(), FENCE_REASONS = new Set('kernel_lock,watchdog,sak,quarantine,framed_ro,halt,boot'.split(',')), NOTE = 'CoW snapshot test note';
const fill = (t, r) => t.replace(/\{(\w+)\}/g, (_, k) => String(r[k])), why = (r) => `${r?.code || 'ERR_STATE'} ${r?.detail || ''}`.trim(), KINDS = SYNC_ATTACK_KINDS.map((k) => [k.id, k.label]);

export function mountFsLabPanel(panel, shim, fsSync, opts = {}) {
  const doc = panel.ownerDocument, nowP = () => (typeof performance?.now === 'function' ? performance.now() : Date.now()), knob = (v, lo, d) => (Number.isSafeInteger(v) && v >= lo ? v : d);
  const delayMs = knob(opts.confirmDelayMs, 0, 600), ttlMs = knob(opts.confirmTtlMs, 50, 30000), S = { tab: 'snapshots', spId: 2, snCnt: 1, probes: {} }; let uiGen = 1, tmD = null, tmE = null;
  const live = () => Boolean(shim?.kernel && !shim.locked && !shim.framedRo && !shim.halted), liveFs = () => shim.fsMode === 'live', ctrl = (op, a = {}) => shim.kernel.execHostCtrl({ op, ...a });
  const fsSt = () => { try { return ctrl('host_fs_status'); } catch (_) { return null; } }, afs = (ep, op, a) => (live() && liveFs() ? shim._afs(ep, op, a) : null);
  const disarm = () => { clearTimeout(tmD); clearTimeout(tmE); tmD = tmE = S.arm = null; }, say = (m, k = 'info') => { S.msg = String(m || ''); S.kind = k; }, tell = (m, k) => { say(m, k); render(); };
  const wipe = () => { disarm(); Object.assign(S, { busy: false, sSt: null, atk: [], sBan: '', msg: '', dLbl: '', dSn: '', dTxt: NOTE, probes: {} }); };
  const cleanup = () => { uiGen++; wipe(); fsSync?.onLockFence(); panel.replaceChildren(); }, step = () => { uiGen++; disarm(); };
  const onFence = (r) => { if (FENCE_REASONS.has(r) || !live()) return cleanup(); step(); if (!panel.hidden) render(); };
  const writable = (verb) => { const ph = fsSt()?.mount_phase; if (ph !== 'writable') tell(`${verb}: mount_phase=${ph || 'unknown'}`, 'err'); return ph === 'writable'; };
  async function mutate(lbl, op, onOk, tag = 'fs_mutation', cap = null) {
    if (S.busy || !live() || !liveFs() || (!cap && !writable('Refused'))) return;
    const ce = cap?.authEpoch ?? shim.authEpoch, cg = cap?.uiGen ?? uiGen; let r = null, err = null; S.busy = true; render();
    try { r = await shim.mutateFs(() => (!live() || shim.authEpoch !== ce || uiGen !== cg ? { ok: false, code: 'ERR_LOCKED', detail: 'session or UI fenced before commit' } : op() || { ok: false, code: 'ERR_STATE' })); } catch (e) { err = e;
      }
    S.busy = false; if (!live() || shim.authEpoch !== ce) return cleanup(); const s1 = fsSt();
    if (err || s1?.mount_phase !== 'writable') { disarm();
      return tell(`${lbl} failed (${err ? String(err.message || err).slice(0, 64) : `mount_phase=${s1?.mount_phase || 'persist_uncertain'}`}); reload or use recovery controls.`, 'err'); }
    if (!r?.ok) return tell(`${lbl} denied: ${why(r)}`, 'err'); say(onOk(r, s1), 'ok'); shim.bumpUiFence(tag); render();
  }
  async function syncTask(fn, onR) {
    if (S.busy || !live() || !fsSync) return; const ce = shim.authEpoch, mine = () => live() && shim.authEpoch === ce; S.busy = true; render();
    try { const o = await fn(); if (mine()) onR(o); } catch (e) { if (mine()) S.sBan = `Sync error: ${String(e?.message || e).slice(0, 64)}`; }
    S.busy = false; if (!mine()) return cleanup(); render();
  }
  const syncOp = (lbl, fn) => syncTask(fn, (r) => { if (r?.ok && r.node_a && r.node_b) S.sSt = r; S.sBan = r?.ok ? `${lbl}: OK` : `${lbl} failed: ${why(r)}`; });
  const acts = {
    close: () => { step(); panel.hidden = true; opts.onClose?.(); }, space: (id) => { S.spId = id; step(); render(); }, disarm: () => { disarm(); tell('Cancelled revocation arm.'); },
    tab: (id) => { S.tab = id; step(); render(); if (id === 'sync' && !S.sSt && !S.busy) acts.sync('Init 2-Node Sandbox', 'initDemo'); },
    mut: (lbl, op, args, done) => mutate(lbl, () => afs('shim:files', op, args), (r) => fill(done, r)),
    put: (def) => { const lb = (S.dLbl || def).trim(), sp = S.spId, body = S.dTxt || lb; return mutate(`Put ${lb}`, () => afs('shim:files', 'afs_put', { space_id: sp, type_bit: 32, req_cls: 3, req_sinks: 7, label: lb, tags: ['lab'],
      payload_hex: bytesToHex(TE.encode(body)) }),
      (r) => { S.dLbl = ''; return `Saved ${lb} (obj #${r.obj_id}, gen ${r.space_gen})`; }); },
    snap: (def) => { const nm = (S.dSn || def).trim(), sp = S.spId; return mutate(`Snapshot ${nm}`, () => afs('shim:files', 'afs_snapshot', { space_id: sp, name: nm }),
      (r) => { S.snCnt++; S.dSn = ''; return `Created CoW snapshot #${r.snap_id} "${nm}" (gen ${r.space_gen})`; }); },
    probe: (id) => { const r = afs('shim:files', 'afs_query', { space_id: id, limit: 32, offset: 0 }); S.probes[id] = r?.ok ? `OK (${r.total_matched} objs)` : `DENIED: ${r?.code || 'ERR_STATE'} (${r?.detail || 'denied'})`; render(); },
    arm: (action, spaceId, slot) => {
      if (S.busy || !live() || !liveFs() || !writable('Cannot arm')) return; disarm(); const authEpoch = shim.authEpoch, cb = ctrl('host_fs_confirm_begin', { action, space_id: spaceId, target_slot: slot, now_ms: shim._nextHostNowMs() });
      if (!live() || shim.authEpoch !== authEpoch) return cleanup(); if (!cb?.ok || !cb.confirm_token) return tell(`Confirm arm failed: ${cb?.code || 'ERR_STATE'}`, 'err');
      const a = (S.arm = { uiGen, authEpoch, action, spaceId, targetSlot: slot, token: cb.confirm_token, at: nowP(), ready: delayMs === 0 }), later = (fn, ms) => setTimeout(() => { if (S.arm === a) fn(); }, ms);
      if (delayMs > 0) tmD = later(() => { a.ready = true; render(); }, delayMs); tmE = later(() => { disarm(); tell('Confirmation token expired (30 s TTL).'); }, ttlMs);
      tell(`Armed ${action} on Space ${spaceId}${slot ? ` slot #${slot}` : ''}. Confirm below after 0.6 s.`);
    },
    commit: async (ev) => {
      const a = S.arm, tn = nowP(); if (!a) return; if (ev.isTrusted !== true || !live() || shim.authEpoch !== a.authEpoch || uiGen !== a.uiGen) { disarm(); return render(); }
      if (tn - a.at < delayMs) return say('Wait 0.6 s before confirming (ghost-tap guard).'); disarm(); if (tn >= a.at + ttlMs) return tell('Confirmation token expired (ERR_STALE).', 'err');
      const req = { space_id: a.spaceId, target_slot: a.targetSlot, confirm_token: a.token };
      if (a.action === 'revoke_slot') { const r = ctrl('host_fs_revoke_slot', { ...req, now_ms: shim._nextHostNowMs() }); if (!r?.ok) return tell(`Slot revoke failed: ${why(r)}`, 'err');
        say(`Slot #${a.targetSlot} revoked (boot-local; restores on reload).`, 'ok'); shim.bumpUiFence('fs_revoke_slot'); return render(); }
      await mutate('Space revoke', () => (nowP() >= a.at + ttlMs ? { ok: false, code: 'ERR_STALE', detail: 'confirm deadline expired before commit' } : ctrl('host_fs_revoke_space', { ...req, now_ms: shim._nextHostNowMs() })),
        (r, s1) => `Space ${a.spaceId} durably revoked (epoch=${r.obj_epoch}, fence_seq=${s1.fence_seq}).`, 'fs_revoke_space', a);
    },
    sync: (lbl, fn, ...a) => syncOp(lbl, () => fsSync[fn](...a.filter((x) => typeof x !== 'object'))),
    sync_ack: () => syncOp('Import on B & ACK on A', async () => { const r = await fsSync.importNodeB(); if (!r?.ok) return r; S.sSt = r; return fsSync.ackNodeA(); }),
    atk_all: () => syncTask(() => fsSync.runAllAttackProbes(), (rs) => { S.atk = rs; S.sBan = `Probes complete: ${rs.filter((x) => x.exact_match).length}/4 exact blocks`; }),
    atk: (id) => syncTask(async () => [attackVerdict(SYNC_ATTACK_KINDS.find((k) => k.id === id), await fsSync.runAttackProbe(id, true))], (rs) => { S.atk = rs; }),
  };
  const V = viewer(doc, acts, { state: S, trusted: (ev) => { if (ev.isTrusted !== true) { if (shim?.input) shim.input.droppedUntrusted++; return false; } if (!live()) { cleanup(); return false; } return true; } });
  const render = () => { if (!live()) return cleanup(); const sync = S.tab === 'sync', q = S.tab === 'snapshots' ? afs('shim:files', 'afs_query', { space_id: S.spId, limit: 32, offset: 0 }) : null;
    // Draft text stays in JS: the view only binds it, so its size never matters here.
    V.show(panel, ui('fslab', { ...S, dLbl: undefined, dSn: undefined, dTxt: undefined, msg: S.msg.slice(0, 4096), arm: S.arm && { ...S.arm, token: undefined, at: undefined }, liveFs: liveFs(), st: fsSt(), insp: sync ? null : afs('shim:inspector', 'afs_inspect_caps', { cap_offset: 0, cap_limit: 64, snap_offset: 0,
      snap_limit: 16 }), q,
      kinds: KINDS, syncCid: fsSync?.verifiedCid })); };
  doc?.addEventListener?.('visibilitychange', () => { if (S.arm && nowP() >= S.arm.at + ttlMs) { disarm(); if (!panel.hidden) tell('Confirmation token expired while backgrounded.'); } });
  wipe(); render(); return { cleanup, onFence, refresh: render };
}
