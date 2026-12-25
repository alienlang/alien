// examples/alien_os/desktop/web/desktop_vault_ui.mjs -- AlienKey panel shell: secret-bearing form state, file I/O and
// bridge calls. Layout, filtering and all text come from the Pure Alien view model (desktop_ui_vault.aln).
import { bytesToHex, domEl, ui, viewer } from './desktop_core.mjs';
import { ARM_DELAY_MS, DEMO_PASS, hexToBytes, monoNowMs } from './desktop_vault_runtime.mjs';

const MAX_TXT = 65536, MAX_BK = 131072, DEMO_SCHEME = 'ht' + 'tps://', LABS = ['rk1', 'hw_uv1', 'sync_relay', 'webauthn_ssh', 'pq_hybrid'];
const DEF_IMP = `label,username,url,password,totp_uri\nGitLab,alice,${DEMO_SCHEME}gitlab.example/login,SynthPw#2026!,otpauth://totp/GL?secret=GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ&algorithm=SHA256`;
const pick = (o, ks) => Object.fromEntries(ks.map((k) => [k, o?.[k]])), blank = (url = '') => ({ label: '', username: '', url, secret: '', catId: 3 });

export function mountAlienKeyPanel(container, shim, vault, opts = {}) {
  if (shim && typeof shim.unlockVault === 'function' && (!vault || typeof vault.unlockVault !== 'function')) { opts = vault || {}; vault = shim; shim = null; }
  if (!container || !vault) return () => {};
  const doc = container.ownerDocument || document, blobs = new Set(), S = { impFmt: 'csv', arm: null }; let armTimer = null;
  const revBlobs = () => { if (typeof URL?.revokeObjectURL === 'function') for (const u of blobs) try { URL.revokeObjectURL(u); } catch (_) {} blobs.clear(); };
  const dl = (d, m, n) => { const u = URL.createObjectURL(new Blob([d], { type: m })); blobs.add(u); setTimeout(() => { if (blobs.delete(u)) try { URL.revokeObjectURL(u); } catch (_) {} }, 1000);
    domEl(doc, 'a', { href: u, download: n }).click(); };
  const clrEd = () => { S.editId = 0; S.editD = blank(); }, clrBk = () => { S.bkPass = S.upHex = ''; S.impTxt = DEF_IMP; };
  const rst = () => { revBlobs(); S.addD = blank(DEMO_SCHEME); clrEd(); clrBk(); S.qStr = ''; S.showAdd = S.showRot = false; };
  const set = (k, v) => { S[k] = v; const el = V.refs[k]; if (el) el.value = v; }, take = (k) => { const v = S[k]; set(k, ''); return v; }, say = (t) => { vault.lastStatus = t; render(); };
  const fence = () => { const cl = vault.lockEpoch, ca = vault.authEpoch; return () => !vault.locked && vault.lockEpoch === cl && vault.authEpoch === ca; };
  // A Reset Demo confirmation keeps the passphrase chosen at the first click. It dies with any lock fence or auth change, when the
  // drawer closes, after 10 s, or on any edit of the passphrase field. calm drops it without a render, which would clear that field.
  const disarm = () => { clearTimeout(S.arm?.timer); S.arm = null; }, armed = () => Boolean(S.arm) && S.arm.lock === vault.lockEpoch && S.arm.auth === vault.authEpoch && !container.hidden && monoNowMs() - S.arm.at < 10000,
    calm = () => { if (!S.arm) return; disarm(); const b = V.refs.resetBtn; if (b) b.textContent = 'Reset Demo'; };
  const acts = {
    lock: () => vault.onLockFence(), close: () => { vault.clearReveals(); vault.consentModal = null; rst(); disarm(); container.hidden = true; opts.onClose?.(); },
    unlock: async () => { const p = take('pass'); disarm(); if (!p) return say('ERR_ARG: enter your master passphrase (or click Reset Demo)'); await vault.unlockVault(p); },
    reset: async () => { const p = take('pass'); if (armed() && (!p || p === S.arm.pass)) { const c = S.arm.pass; disarm(); return void await vault.unlockVault(c || DEMO_PASS, { freshDemo: true, prodKdf: true }); }
      disarm(); S.arm = { pass: p, lock: vault.lockEpoch, auth: vault.authEpoch, at: monoNowMs(), timer: setTimeout(calm, 10000) }; S.arm.timer?.unref?.(); say(`Warning: Reset Demo replaces the stored vault with ${p ? 'one under the passphrase you typed' : 'the public demo passphrase'}. Click "Confirm Reset Demo?" within 10 s.`); set('pass', p); },
    tab: (id) => { vault.clearReveals(); revBlobs(); S.addD.secret = ''; clrEd(); clrBk(); vault.activeTab = id; render(); },
    lease_use: (id) => vault.executeBlindLease(id), lease_revoke: (id) => vault.revokeLease(id), probe: (id) => vault.runVaultProbe(id), lab: (k) => vault.runV2Lab(k),
    lab_all: async () => { for (const k of LABS) if (vault.locked || !(await vault.runV2Lab(k))?.ok) break; if (!vault.locked) await vault.probeBrowserWebAuthn(); },
    preview: () => (S.impFmt === 'aosvltbk1' ? say('Use "Import Into Vault" to decrypt & import .aosvltbk1 inside Worker') : vault.runV2Lab('import_user', { importFormat: S.impFmt, importText: S.impTxt })),
    import: async () => { const bk = S.impFmt === 'aosvltbk1', key = bk ? take('bkPass') : '', src = bk ? (S.upHex || vault.v2Results.backup_export?.backup_hex || '') : S.impTxt;
      if (bk && !src) return say('ERR_ARG: select a .aosvltbk1 file or export live vault first');
      if ((await vault.importIntoLiveVault(S.impFmt, src, key))?.ok) { if (bk) S.upHex = ''; else S.impTxt = DEF_IMP; render(); } },
    export_pass: async () => { if (!S.bkPass || S.bkPass.length < 8) return say('ERR_ARG: enter a backup passphrase (min 8 chars) for prod Argon2id export');
      await vault.exportLiveBackup({ sealMode: 'passphrase', backupPass: take('bkPass') }); },
    export_rk1: () => vault.exportLiveBackup({ sealMode: 'rk1' }), webauthn: () => vault.probeBrowserWebAuthn(), health: () => vault.runHealthAudit(),
    dl_backup: () => { const b = !vault.locked && hexToBytes(vault.v2Results.backup_export?.backup_hex); if (b) dl(b, 'application/octet-stream', 'alienkey_backup.aosvltbk1'); },
    dl_kit: () => { const r = vault.v2Results.backup_export;
      if (!vault.locked && r?.rk1_kit) dl(`ALIENKEY EMERGENCY RECOVERY KIT (KEEP OFFLINE)\nRK1: ${r.rk1_kit}\nBackup Size: ${r.backup_bytes} B\nFormat: AOSVLTBK1 (AES-256-GCM-SIV + RK1-256bit)\n`,
      'text/plain', 'alienkey_recovery_kit.txt'); },
    toggle_add: () => { if (S.showAdd) S.addD = blank(DEMO_SCHEME); clrEd(); S.showAdd = !S.showAdd; S.showRot = false; render(); },
    toggle_rot: () => { S.addD.secret = ''; clrEd(); S.showRot = !S.showRot; S.showAdd = false; render(); },
    gen: async (form, id) => { const live = fence(), g = await vault.generatePassword(24); if (!live() || !g?.ok || !g.password || (id ? S.editId !== id : !S.showAdd)) return;
      S[form].secret = g.password; const el = V.refs[`${form}.secret`]; if (el) el.value = g.password; },
    save_add: async () => { if ((await vault.addEntry(S.addD))?.ok) { rst(); render(); } },
    rotate: async () => { const o = take('rotOld'), n = take('rotNew'); if ((await vault.rotatePassphrase(o, n))?.ok) { S.showRot = false; render(); } },
    reveal: (id) => vault.revealOrTotp(id, 19), delegate: (id) => vault.openBlindConsent(id), delete: (id) => vault.deleteEntry(id),
    edit: (id) => { const e = S.editId !== id && vault.entries.find((x) => x.id === id); clrEd(); if (e) { S.editId = id; S.editD = { ...blank(`${e.target || ''}${e.path || ''}`), label: e.label || '', username: e.username || '' };
      } render(); },
    save_edit: async (id, totp) => { const d = { ...pick(S.editD, ['label', 'username', 'url']), secret: totp ? '' : S.editD.secret };
      try { if ((await vault.editEntry(id, d))?.ok && S.editId === id) { clrEd(); render(); } } finally { d.secret = ''; } },
    consent: (d, tier) => vault.decideBlindConsent(d, tier),
    file: async (ev) => {
      const fi = ev.target, f = fi.files?.[0]; if (!f) return; const live = fence(), nm = String(f.name || 'file'), bk = nm.toLowerCase().endsWith('.aosvltbk1'), cap = bk ? MAX_BK : MAX_TXT, sz = Number(f.size || 0);
      if (!Number.isSafeInteger(sz) || sz <= 0 || sz > cap) { fi.value = ''; return say(`ERR_LIMIT: ${nm} size (${sz} B) exceeds ${cap} B import cap`); }
      const body = bk ? new Uint8Array(await f.arrayBuffer()) : await f.text(); let hex = ''; if (bk) { if (body.length <= MAX_BK) hex = bytesToHex(body); body.fill(0); }
      if (!live()) { fi.value = ''; return; } if (!body.length || body.length > cap) { fi.value = ''; return say(`ERR_LIMIT: ${nm} exceeds ${cap} B import cap`); }
      S.upHex = hex; if (!bk) S.impTxt = body; S.impFmt = ui('imp_fmt', { name: nm.toLowerCase(), pux: !bk && (body.includes('"accounts"') || body.includes('"overview"')), cur: S.impFmt });
      say(bk ? `Loaded ${nm} (${sz} B); enter passphrase or AOSVLT-RK1 & click Import Into Vault` : `Loaded ${nm} (${body.length} chars, fmt=${S.impFmt})`);
    },
  };
  const sec = (p) => (p === 'rk1Kit' ? vault.v2Results.rk1?.rk1_kit : p === 'expKit' ? vault.v2Results.backup_export?.rk1_kit : vault.revealedMap.get(Number(p.slice(7)))?.value) || '';
  const lab = (r) => r && { ...pick(r, ['card_lines', 'seal_mode', 'backup_bytes', 'exported_count', 'kdf', 'format', 'count']), has_kit: Boolean(r.rk1_kit), kit_live: String(r.rk1_kit || '').startsWith('AOSVLT-RK1-'),
    has_hex: Boolean(r.backup_hex) && typeof Blob !== 'undefined' && typeof URL !== 'undefined', entries: (r.entries || []).slice(0, 4).map((e) => pick(e, ['label', 'target', 'kind', 'portable'])) };
  const V = viewer(doc, acts, { state: S, sec, trusted: (ev) => ev?.isTrusted !== false || vault.testHarness, onInput: (path, live) => { if (path === 'pass') calm(); if (live) render(); } });
  const render = () => {
    if (S.arm && !armed()) disarm(); if (armTimer) { clearTimeout(armTimer); armTimer = null; } S.pass = S.rotOld = S.rotNew = ''; if (vault.locked) rst(); else if (S.editId && !vault.entries.some((x) => x.id === S.editId)) clrEd();
    const m = vault.consentModal, rem = m ? Math.max(0, Math.ceil(ARM_DELAY_MS - (monoNowMs() - m.openedMonoMs))) : 0;
    try { V.show(container, ui('vault', { ...pick(S, ['showAdd', 'showRot', 'editId']), confirmReset: armed(), q: S.qStr.trim().toLowerCase().slice(0, 256), locked: vault.locked, tab: vault.activeTab, status: vault.lastStatus, backend: vault.storageBackend,
      v2cid: vault.v2VerifiedCid,
      pqcid: vault.pqVerifiedCid, webauthn: vault.webAuthnStatus, health: vault.healthReport?.summary, auditHead: vault.auditHead, audit: vault.audit.slice(0, 6), leases: vault.leases,
      entries: vault.entries.map((e) => ({ ...pick(e, ['id', 'cat', 'cat_tag', 'kind', 'delegable', 'label', 'username', 'target', 'path']), hay: `${e.label || ''} ${e.username || ''} ${e.target || ''}`.toLowerCase() })),
        results: Object.fromEntries(Object.entries(vault.v2Results).map(([k, r]) => [k, lab(r)])),
      revealed: Object.fromEntries([...vault.revealedMap].map(([id, r]) => [id, r.remSec || 0])), modal: m && { agentName: m.agentName, onlyOnce: m.passkeyOnlyOnce, rem, label: m.entry.label,
        target: `${m.entry.target}${m.entry.path || ''}` } })); } catch (e) { vault.lastRenderError = String(e?.message || e); V.blank(container, 'AlienKey panel unavailable. Secrets were removed from view.'); }
    if (rem > 0) armTimer = setTimeout(() => { armTimer = null; render(); }, rem + 15);
  };
  rst(); vault.onChange = render; render();
  container.onDrawerHide = calm;
  return () => { container.onDrawerHide = null; disarm(); if (armTimer) { clearTimeout(armTimer); armTimer = null; } rst(); if (vault.onChange === render) vault.onChange = null; };
}
