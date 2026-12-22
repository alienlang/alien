// examples/alien_os/desktop/web/desktop_vault_ui.mjs -- Sovereign Violet CSP-clean DOM Panel.
import { domEl, bytesToHex } from './desktop_core.mjs';
import { ARM_DELAY_MS, DEMO_PASS, hexToBytes, monoNowMs } from './desktop_vault_runtime.mjs';

const CAT_CLS = Object.assign(Object.create(null), { OS: 'os', APP: 'app', SITE: 'site' }), MAX_TXT = 65536, MAX_BK = 131072, DEMO_SCHEME = 'ht' + 'tps://';
const DEF_IMP = `label,username,url,password,totp_uri\nGitLab,alice,${DEMO_SCHEME}gitlab.example/login,SynthPw#2026!,otpauth://totp/GL?secret=GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ&algorithm=SHA256`;
const TABS = [['ALL', 'All'], ['OS', 'OS'], ['APP', 'Apps'], ['SITE', 'Web'], ['LEASES', 'Leases'], ['V2LAB', 'v2+PQ Lab']], PROBES = [['agent-reveal', 'Agent Reveal'], ['os-delegate', 'OS Wi-Fi'], ['forged-receipt', 'Forged Rcpt'],
  ['unleased-blind', 'Unleased'], ['path2-wasm', 'Path-2 HTTP']];
const V2_DEMOS = [['rk1', 'RK1 + Backup'], ['hw_uv1', 'HW UV=1'], ['sync_relay', 'Sync Relay'], ['webauthn_ssh', 'WebAuthn + SSH'], ['pq_hybrid', 'PQ ML-KEM/DSA']];
const IMP_FMTS = [['csv', 'CSV (1Password / Chrome / generic)'], ['bitwarden', 'Bitwarden JSON'], ['1pux', '1Password 1PUX JSON'], ['keepass', 'KeePassXC XML'], ['otpauth', 'otpauth://totp/ URI'], ['aosvltbk1',
  'Encrypted .aosvltbk1 Backup File']];
const V2_TITLES = [['webauthn_ssh', 'WebAuthn V18 create()+get() & Blind SSH Agent (Root 15)'], ['rk1', '1. AOSVLT-RK1 & Encrypted AOSVLTBK1 (auto-clears 30s)'], ['hw_uv1', '2. COSE HW Unlock + AOSVLT2 + UV=1 Passkey (synthetic)'],
  ['sync_relay', '3. 2-Device AOSVLTSYNC1 + Hostile Dumb Relay'], ['pq_hybrid', '4. v2.1 PQ Hybrid (0-Import vaultd_pq.wasm: ML-KEM-768 + ML-DSA-65)']];

export function mountAlienKeyPanel(container, shim, vault, opts = {}) {
  if (shim && typeof shim.unlockVault === 'function' && (!vault || typeof vault.unlockVault !== 'function')) { opts = vault || {}; vault = shim; shim = null; }
  if (!container || !vault) return () => {};
  const doc = container.ownerDocument || document, h = (t, o, ...ks) => domEl(doc, t, o, ...ks), div = (c, ...ks) => h('div', c, ...ks), txt = (c, t) => h('div', { cls: c, text: t }), row = (...ks) => div('ak-btn-row', ...ks),
    card = (title, ...ks) => div('ak-card', txt('ak-card-title', title), ...ks), eCard = (title, ...ks) => div('ak-entry', txt('ak-entry-top', title), ...ks), blobs = new Set();
  let armTimer = null, qStr = '', showAdd = false, showRot = false, editId = 0, confirmReset = false, impFmt = 'csv', impTxt = DEF_IMP, bkPass = '', upHex = '', upName = '', editD = { label: '', username: '', url: '', secret: '' },
    addD = { label: '', username: '', url: DEMO_SCHEME, secret: '', catId: 3 };
  const revBlobs = () => { if (typeof URL?.revokeObjectURL === 'function') for (const u of blobs) try { URL.revokeObjectURL(u); } catch (_) {} blobs.clear(); };
  const dl = (d, m, n) => { const u = URL.createObjectURL(new Blob([d], { type: m })); blobs.add(u); setTimeout(() => { if (blobs.delete(u)) try { URL.revokeObjectURL(u); } catch (_) {} }, 1000); h('a', { href: u, download: n }).click(); };
  const clrEd = () => { editId = 0; editD = { label: '', username: '', url: '', secret: '' }; }, rst = () => { revBlobs(); addD = { label: '', username: '', url: DEMO_SCHEME, secret: '', catId: 3 }; clrEd();
    bkPass = upHex = upName = qStr = ''; impTxt = DEF_IMP; showAdd = showRot = confirmReset = false; };
  const b = (v, text, fn, a = {}) => h('button', { cls: v.startsWith('ak-') ? v : `ak-btn ak-btn-${v}`, text, type: a.type || 'button', id: a.id, disabled: Boolean(a.disabled),
    dataset: a.data ? Object.fromEntries(Object.entries(a.data).map(([k, x]) => [k, String(x)])) : undefined, on: fn ? { click: (ev) => { if (ev?.isTrusted !== false || vault.testHarness) fn(ev); } } : undefined });
  const inp = (id, value, placeholder, fn, a = {}) => h('input', { cls: 'ak-input', id, value, placeholder, ...a, on: fn ? { input: (ev) => fn(ev.target.value, ev.target) } : undefined });
  const addAll = (p, ...ks) => { for (const k of ks) if (k) p.appendChild(k); };
  const onFile = async (fi, fs) => {
    const f = fi.files?.[0]; if (!f) return; const cl = vault.lockEpoch, ca = vault.authEpoch, fn = String(f.name || 'file'), lo = fn.toLowerCase(), isBk = lo.endsWith('.aosvltbk1'), maxB = isBk ? MAX_BK : MAX_TXT, sz = Number(f.size || 0);
    if (!Number.isSafeInteger(sz) || sz <= 0 || sz > maxB) { fi.value = ''; vault.lastStatus = `ERR_LIMIT: ${fn} size (${sz} B) exceeds ${maxB} B import cap`; return render(); }
    if (isBk) {
      const buf = new Uint8Array(await f.arrayBuffer()); let hx = '';
      try { if (buf.byteLength <= 0 || buf.byteLength > MAX_BK) { vault.lastStatus = `ERR_LIMIT: ${fn} exceeds ${MAX_BK} B cap`; if (!vault.locked && vault.lockEpoch === cl && vault.authEpoch === ca) render();
        return; } hx = bytesToHex(buf); } finally { buf.fill(0); }
      if (vault.locked || vault.lockEpoch !== cl || vault.authEpoch !== ca) { fi.value = ''; return; }
      upName = fn; upHex = hx; impFmt = fs.value = 'aosvltbk1'; vault.lastStatus = `Loaded ${upName} (${sz} B); enter passphrase or AOSVLT-RK1 & click Import Into Vault`;
    } else {
      const t = await f.text(); if (vault.locked || vault.lockEpoch !== cl || vault.authEpoch !== ca) { fi.value = ''; return; }
      if (!t.length || t.length > MAX_TXT) { fi.value = ''; vault.lastStatus = `ERR_LIMIT: ${fn} exceeds ${MAX_TXT} B text import cap`; return render(); }
      upName = fn; impTxt = t; upHex = '';
      impFmt = fs.value = lo.endsWith('.xml') ? 'keepass' : (lo.endsWith('.json') ? ((t.includes('"accounts"') || t.includes('"overview"')) ? '1pux' : 'bitwarden') : ((lo.endsWith('.csv') || impFmt === 'aosvltbk1') ? 'csv' : impFmt));
      vault.lastStatus = `Loaded ${upName} (${impTxt.length} chars, fmt=${impFmt})`;
    }
    render();
  };
  const render = () => {
    if (armTimer) { clearTimeout(armTimer); armTimer = null; } if (vault.locked) rst(); else if (editId && !vault.entries.some((x) => x.id === editId)) clrEd();
    container.textContent = '';
    addAll(container, div('ak-hdr',
      div('ak-brand', h('img', { src: './alien-key-icon-dark.svg', alt: 'AlienKey', width: 24, height: 24 }), div(null, txt('ak-card-title', 'AlienKey'), txt('ak-muted', 'dom=19 Vault UI | dom=18 0-Import Wasm32'))),
      div('ak-hdr-btns', h('span', { cls: vault.locked ? 'ak-pill ak-pill-locked' : 'ak-pill ak-pill-unlocked', text: vault.locked ? 'LOCKED' : `UNLOCKED (${vault.storageBackend})` }), !vault.locked && b('danger', 'Lock & Wipe',
        () => vault.onLockFence(), { id: 'ak-btn-lock' }), b('ghost', 'Close', () => { vault.clearReveals();
      vault.consentModal = null; rst(); container.hidden = true; opts.onClose?.(); }, { id: 'ak-btn-close' }))), txt('ak-status', vault.lastStatus));
    if (vault.locked) {
      const pi = inp('ak-pass-input', '', 'Enter master passphrase (min 8 chars for new prod vault)', null, { type: 'password', autocomplete: 'off' });
      return void container.appendChild(card('Unlock AlienKey Vault (Argon2id 19.5 MiB + AES-256-GCM-SIV)', txt('ak-muted', 'Lazy zero-import vaultd.wasm inside isolated Worker. Persisted A/B store survives reloads.'), h('form',
        { cls: 'ak-form', on: { submit: async (ev) => { ev.preventDefault();
        if (ev?.isTrusted === false && !vault.testHarness) return; const pv = pi.value; pi.value = ''; if (!pv) { vault.lastStatus = 'ERR_ARG: enter your master passphrase (or click Reset Demo)'; return render(); } confirmReset = false;
        await vault.unlockVault(pv); } } }, pi, row(b('violet', 'Unlock via TCB', null, { type: 'submit', id: 'ak-btn-unlock' }),
          b('ghost', confirmReset ? 'Confirm Reset Demo?' : 'Reset Demo', async () => { if (!confirmReset) { confirmReset = true;
          vault.lastStatus = 'Warning: Reset Demo replaces stored vault. Click "Confirm Reset Demo?" to proceed.'; return render(); } confirmReset = false;
        const pv = pi.value || DEMO_PASS; pi.value = ''; await vault.unlockVault(pv, { freshDemo: true, prodKdf: true }); }, { id: 'ak-btn-reset-demo' })))));
    }
    container.appendChild(div('ak-tabs', ...TABS.map(([id, lbl]) => b(vault.activeTab === id ? 'ak-tab ak-tab-active' : 'ak-tab', lbl, () => { vault.clearReveals(); revBlobs(); addD.secret = bkPass = upHex = upName = ''; clrEd();
      impTxt = DEF_IMP; vault.activeTab = id; render(); }, { data: { akTab: id } }))));
    if (vault.activeTab === 'LEASES') {
      container.appendChild(div('ak-list', row(b('danger', 'KILL ALL LEASES', () => vault.revokeLease(0), { id: 'ak-btn-kill-all' })), !vault.leases.length && txt('ak-muted',
        'No leases minted yet. Click "Delegate Blind" on any credential.'),
        ...vault.leases.map((l) => eCard(`#${l.id} ${l.agentName} -> ${l.label} (${l.used}/${l.maxUses}) [${l.active ? 'LIVE' : 'REVOKED'}]`, txt('ak-muted', `${l.target} | BLIND ONLY (0 secrets exposed)`), l.active &&
          row(b('teal', 'Use Blind Now', () => vault.executeBlindLease(l.id)), b('danger', 'Revoke', () => vault.revokeLease(l.id))))),
        card('Attack Lab: Real vaultd.wasm Denials', row(...PROBES.map(([pid, pl]) => b('ghost', pl, () => vault.runVaultProbe(pid), { data: { akProbe: pid } }))))));
    } else if (vault.activeTab === 'V2LAB') {
      const fs = h('select', { id: 'ak-v2-fmt', cls: 'ak-input', on: { change: () => { impFmt = fs.value; } } }, ...IMP_FMTS.map(([v, l]) => h('option', { value: v, text: l }))); fs.value = impFmt;
      const fi = inp('ak-v2-file', undefined, null, null, { type: 'file', accept: '.csv,.json,.xml,.aosvltbk1,.txt' }); fi.addEventListener('change', () => onFile(fi, fs));
      const ta = h('textarea', { id: 'ak-v2-input', cls: 'ak-input', rows: 2, value: impTxt, on: { input: () => { impTxt = ta.value; } } }), bp = inp('ak-v2-bkpass', bkPass, 'Backup passphrase (min 8 ch) or AOSVLT-RK1 key',
        (v) => { bkPass = v; }, { type: 'password', autocomplete: 'off' });
      const { import_user: rImp, backup_export: rExp } = vault.v2Results, isRk = rExp?.seal_mode === 'rk1_emergency_kit';
      container.appendChild(div('ak-list',
        card('AlienKey v2 & v2.1 PQ Lab (Split 0-Import Wasm32)', txt('ak-muted',
          `v2: ${vault.v2VerifiedCid ? vault.v2VerifiedCid.slice(0, 10) + '..' : 'lazy'} | PQ: ${vault.pqVerifiedCid ? vault.pqVerifiedCid.slice(0, 10) + '..' : 'lazy'} | ${vault.storageBackend} | ${vault.webAuthnStatus}`),
          row(...V2_DEMOS.map(([dk, dlbl]) => b('violet', dlbl, () => vault.runV2Lab(dk), { data: { akV2: dk } })),
          b('teal', 'Run All v2+PQ', async () => { for (const [dk] of V2_DEMOS) { if (vault.locked || !(await vault.runV2Lab(dk))?.ok || vault.locked) break; } if (!vault.locked) await vault.probeBrowserWebAuthn(); },
            { id: 'ak-btn-v2-all' }))),
        card('File Import (.csv/.json/.xml/.aosvltbk1) & RK1 Backup', fs, fi, ta, bp, row(
          b('ghost', 'Preview Parse',
            () => (impFmt === 'aosvltbk1' ? (vault.lastStatus = 'Use "Import Into Vault" to decrypt & import .aosvltbk1 inside Worker', render()) : vault.runV2Lab('import_user', { importFormat: impFmt, importText: impTxt })),
            { id: 'ak-btn-v2-import' }),
          b('violet', 'Import Into Vault', async () => { if (impFmt === 'aosvltbk1') { const k = bkPass; bkPass = bp.value = ''; const hx = upHex || (rExp?.backup_hex || '');
            if (!hx) { vault.lastStatus = 'ERR_ARG: select a .aosvltbk1 file or export live vault first'; return render(); } if ((await vault.importIntoLiveVault('aosvltbk1', hx, k))?.ok) { upHex = fi.value = '';
              render(); } } else if ((await vault.importIntoLiveVault(impFmt, impTxt))?.ok) { impTxt = DEF_IMP;
            fi.value = ''; render(); } }, { id: 'ak-btn-v2-import-live' }),
          b('teal', 'Export Vault (Pass)', async () => { if (!bkPass || bkPass.length < 8) { vault.lastStatus = 'ERR_ARG: enter a backup passphrase (min 8 chars) for prod Argon2id export'; return render(); } const pv = bkPass;
            bkPass = bp.value = ''; await vault.exportLiveBackup({ sealMode: 'passphrase', backupPass: pv }); }, { id: 'ak-btn-v2-export' }),
          b('violet', 'Export Vault (RK1)', () => vault.exportLiveBackup({ sealMode: 'rk1' }), { id: 'ak-btn-v2-export-rk1' }), b('ghost', 'Probe WebAuthn', () => vault.probeBrowserWebAuthn(), { id: 'ak-btn-v2-webauthn' }))),
        rImp && eCard(`Preview (${rImp.format}): ${rImp.count} entries (delegable=0, 0 secrets to UI)`,
          ...(rImp.entries || []).slice(0, 4).map((it) => txt('ak-muted', `${it.label} | ${it.target} | kind=${it.kind} | portable=${it.portable}`))),
        rExp && eCard(`${isRk ? 'Live Vault RK1-Sealed AOSVLTBK1' : 'Live Vault Prod-Argon2id AOSVLTBK1'} (${rExp.backup_bytes} B, ${rExp.exported_count} live entries)`, isRk &&
          rExp.rk1_kit ? txt('ak-secret', rExp.rk1_kit) : txt('ak-muted', `KDF: ${rExp.kdf || 'Argon2id(19456 KiB, t=2, p=1)'} | Sealed strictly inside Worker`), rExp.backup_hex && typeof Blob !== 'undefined' &&
          typeof URL !== 'undefined' && row(b('teal', 'Download .aosvltbk1', () => { const by = !vault.locked && hexToBytes(rExp.backup_hex);
          if (by) dl(by, 'application/octet-stream', 'alienkey_backup.aosvltbk1'); }), isRk && typeof rExp.rk1_kit === 'string' && rExp.rk1_kit.startsWith('AOSVLT-RK1-') && b('ghost', 'Download RK1 Kit',
            () => { if (!vault.locked) dl(`ALIENKEY EMERGENCY RECOVERY KIT (KEEP OFFLINE)\nRK1: ${rExp.rk1_kit}\nBackup Size: ${rExp.backup_bytes} B\nFormat: AOSVLTBK1 (AES-256-GCM-SIV + RK1-256bit)\n`, 'text/plain',
              'alienkey_recovery_kit.txt'); }))),
        ...V2_TITLES.map(([k, title]) => { const r = vault.v2Results[k];
          return r && eCard(title, k === 'rk1' && r.rk1_kit && txt('ak-secret', r.rk1_kit), ...(Array.isArray(r.card_lines) ? r.card_lines : []).map((t) => txt('ak-muted', t))); })));
    } else {
      const iSec = showAdd ? inp('ak-add-secret', addD.secret, 'Password / Secret', (v) => { addD.secret = v; }, { type: 'password', autocomplete: 'new-password' }) : null, iOld = showRot ? inp('ak-rot-old', '', 'Current passphrase',
        null, { type: 'password', autocomplete: 'off' }) : null, iNew = showRot ? inp('ak-rot-new', '', 'New passphrase (>= 8 chars)', null, { type: 'password', autocomplete: 'new-password' }) : null, q = qStr.trim().toLowerCase();
      addAll(container, inp('ak-search-input', qStr, 'Search label, user, or target...', (v) => { qStr = v; render(); }, { type: 'text' }),
        row(b('violet', showAdd ? 'Cancel Add' : '+ Add Entry', () => { if (showAdd) addD = { label: '', username: '', url: DEMO_SCHEME, secret: '', catId: 3 }; clrEd(); showAdd = !showAdd; showRot = false;
          render(); }, { id: 'ak-btn-toggle-add' }), b('teal', 'Health Audit', () => vault.runHealthAudit(), { id: 'ak-btn-health' }), b('ghost', 'Rotate Key', () => { addD.secret = ''; clrEd(); showRot = !showRot; showAdd = false;
          render(); }, { id: 'ak-btn-toggle-rotate' })),
        vault.healthReport && txt('ak-muted', vault.healthReport.summary ||
          `RAM-only Health: total=${vault.healthReport.total} | weak=${vault.healthReport.weak} | reused=${vault.healthReport.reused} | legacy_totp=${vault.healthReport.legacyTotp}`),
        showAdd && card(`Add Credential (Persists Atomically to ${vault.storageBackend})`, inp('ak-add-label', addD.label, 'Label (e.g. Stripe Prod)', (v) => { addD.label = v; }),
          inp('ak-add-user', addD.username, 'Username / email', (v) => { addD.username = v; }), inp('ak-add-url', addD.url, DEMO_SCHEME + 'example.com', (v) => { addD.url = v; }), iSec,
          row(b('ghost', 'Generate 24-ch', async () => { const cl = vault.lockEpoch, ca = vault.authEpoch, gr = await vault.generatePassword(24);
          if (!vault.locked && vault.lockEpoch === cl && vault.authEpoch === ca && showAdd && gr?.ok && gr.password) addD.secret = iSec.value = gr.password; }, { id: 'ak-btn-gen-pw' }), b('violet', 'Save Entry',
            async () => { if ((await vault.addEntry(addD))?.ok) { rst();
            render(); } }, { id: 'ak-btn-save-entry' }))),
        showRot && card('Rotate Master Passphrase (Argon2id VMK Re-Wrap)', iOld, iNew, b('violet', 'Rotate & Persist', async () => { const o = iOld.value, n = iNew.value; iOld.value = iNew.value = '';
          if ((await vault.rotatePassphrase(o, n))?.ok) { showRot = false; render(); } }, { id: 'ak-btn-do-rotate' })),
        div('ak-list', ...vault.entries.filter((e) => (vault.activeTab === 'ALL' || e.cat_tag === vault.activeTab) && (!q || `${e.label || ''} ${e.username || ''} ${e.target || ''}`.toLowerCase().includes(q))).map((e) => {
          const rev = vault.revealedMap.get(e.id), eSec = editId === e.id && e.kind !== 10 ? inp('ak-edit-secret', editD.secret, 'New secret (leave blank to keep current)', (v) => { editD.secret = v; },
            { type: 'password', autocomplete: 'new-password' }) : null;
          return div('ak-entry', div('ak-entry-top', h('span', { cls: `ak-cat ak-cat-${CAT_CLS[e.cat_tag] || 'unk'}`, text: e.cat_tag || 'UNK' }), h('span', { cls: 'ak-entry-lbl', text: e.label || '' })), txt('ak-muted',
            `${e.username || '(system)'} | ${e.target}${e.path || ''}`), rev && txt('ak-secret', rev.kind === 10 ? `TOTP: ${rev.value} (${rev.remSec}s)` : `Secret: ${rev.value} (<=30s)`),
            row(e.cat !== 1 && e.kind !== 9 && b('ghost', e.kind === 10 ? 'Show TOTP' : 'Reveal 30s', () => vault.revealOrTotp(e.id, 19), { data: { akReveal: e.id } }), e.delegable ? b('violet', 'Delegate Blind',
              () => vault.openBlindConsent(e.id), { data: { akDelegate: e.id } }) : h('span', { cls: 'ak-muted', text: 'OS-only (non-delegable)' }), e.cat !== 1 && e.kind !== 9 && b('ghost', editId === e.id ? 'Cancel Edit' : 'Edit',
              () => { if (editId === e.id) clrEd();
              else { editId = e.id;
                editD = { label: e.label || '', username: e.username || '', url: `${e.target || ''}${e.path || ''}`, secret: '' }; } render(); }, { data: { akEdit: e.id } }), e.cat !== 1 && b('danger', 'Delete',
                  () => vault.deleteEntry(e.id), { data: { akDelete: e.id } })),
            editId === e.id && div('ak-card', inp('ak-edit-label', editD.label, null, (v) => { editD.label = v; }), inp('ak-edit-user', editD.username, null, (v) => { editD.username = v; }),
              inp('ak-edit-url', editD.url, null, (v) => { editD.url = v; }), eSec || txt('ak-muted', 'TOTP seed is immutable; edit label, username, or URL only.'),
              row(eSec && b('ghost', 'Gen 24-ch', async () => { const cl = vault.lockEpoch, ca = vault.authEpoch, ce = e.id, gr = await vault.generatePassword(24);
              if (!vault.locked && vault.lockEpoch === cl && vault.authEpoch === ca && editId === ce && gr?.ok && gr.password) editD.secret = eSec.value = gr.password; }), b('violet', 'Save Changes',
                async () => { const tid = e.id, sn = { label: editD.label, username: editD.username, url: editD.url, secret: e.kind === 10 ? '' : editD.secret };
              try { if ((await vault.editEntry(tid, sn))?.ok && editId === tid) { clrEd(); render(); } } finally { sn.secret = ''; } }, { id: 'ak-btn-save-edit' }))));
        })));
    }
    container.appendChild(div('ak-audit', txt('ak-audit-hdr', `Audit Trail (${vault.auditHead ? `chain:${vault.auditHead.slice(0, 12)}.. | ` : ''}0 secrets logged)`), ...vault.audit.slice(0,
      6).map((a) => txt('ak-audit-row', `[${a.ts}] ${a.tag}: ${a.detail}`))));
    if (vault.consentModal) {
      const m = vault.consentModal, rem = Math.max(0, ARM_DELAY_MS - (monoNowMs() - m.openedMonoMs));
      container.appendChild(h('div', { cls: 'ak-consent-overlay', id: 'ak-consent-modal' }, div('ak-consent-box', txt('ak-consent-hdr', 'TCB Blind Auth Consent (dom=14)'),
        txt('ak-consent-row', `Agent: ${m.agentName} | Target: ${m.entry.target}${m.entry.path || ''}`), txt('ak-consent-row', `Credential: ${m.entry.label} | Mode: BLIND ONLY (0 secret bytes to agent)`),
        row(b('teal', rem > 0 ? `Arming (${Math.ceil(rem)}ms)...` : 'Allow Once', () => vault.decideBlindConsent(1, 1), { id: 'ak-consent-allow-once', disabled: rem > 0 }), !m.passkeyOnlyOnce && b('violet', 'Allow 15m (3x)',
          () => vault.decideBlindConsent(1, 2), { id: 'ak-consent-allow-15m', disabled: rem > 0 }), b('danger', 'Deny', () => vault.decideBlindConsent(2, 1), { id: 'ak-consent-deny' })))));
      if (rem > 0) armTimer = setTimeout(() => { armTimer = null; render(); }, rem + 15);
    }
  };
  vault.onChange = render; render();
  return () => { if (armTimer) { clearTimeout(armTimer); armTimer = null; } rst(); if (vault.onChange === render) vault.onChange = null; };
}
