// examples/alien_os/desktop/web/desktop_vault_ui.mjs -- Sovereign Violet CSP-clean DOM Panel
// (`dom = 19 alien-key` UI + TCB Blind Consent Modal + CRUD/Generator/Health/Rotate + v2/PQ Lab).

import { domEl, bytesToHex } from './desktop_core.mjs';
import { ARM_DELAY_MS, DEMO_PASS, hexToBytes, monoNowMs } from './desktop_vault_runtime.mjs';

const CAT_CLASSES = Object.assign(Object.create(null), { OS: 'os', APP: 'app', SITE: 'site' });
const MAX_IMPORT_TEXT_BYTES = 65536, MAX_IMPORT_BACKUP_BYTES = 131072, DEMO_SCHEME = 'ht' + 'tps://';
const DEFAULT_IMPORT = `label,username,url,password,totp_uri\nGitLab,alice,${DEMO_SCHEME}gitlab.example/login,SynthPw#2026!,otpauth://totp/GL?secret=GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ&algorithm=SHA256`;
const TABS = [['ALL', 'All'], ['OS', 'OS'], ['APP', 'Apps'], ['SITE', 'Web'], ['LEASES', 'Leases'], ['V2LAB', 'v2+PQ Lab']];
const PROBES = [['agent-reveal', 'Agent Reveal'], ['os-delegate', 'OS Wi-Fi'], ['forged-receipt', 'Forged Rcpt'], ['unleased-blind', 'Unleased'], ['path2-wasm', 'Path-2 HTTP']];
const V2_DEMOS = [['rk1', 'RK1 + Backup'], ['hw_uv1', 'HW UV=1'], ['sync_relay', 'Sync Relay'], ['webauthn_ssh', 'WebAuthn + SSH'], ['pq_hybrid', 'PQ ML-KEM/DSA']];
const IMPORT_FMTS = [['csv', 'CSV (1Password / Chrome / generic)'], ['bitwarden', 'Bitwarden JSON'], ['1pux', '1Password 1PUX JSON'], ['keepass', 'KeePassXC XML'], ['otpauth', 'otpauth://totp/ URI'], ['aosvltbk1', 'Encrypted .aosvltbk1 Backup File']];
const V2_CARD_SPECS = [
  ['webauthn_ssh', 'WebAuthn V18 create()+get() & Blind SSH Agent (Root 15)', (r) => [
    ['ak-muted', `create A=0x${Number(r.webauthn_create_a_flags).toString(16)} B=0x${Number(r.webauthn_create_b_flags).toString(16)} | get sc=${r.webauthn_get_sc} | uv_rep=${r.webauthn_uv_replay_blocked}`],
    ['ak-muted', `SSH ${r.ssh_alg} ${r.ssh_fp} | ver=${r.ssh_verified} | rep_blk=${r.ssh_replay_blocked} | agt_blk=${r.ssh_agent_blocked}`],
  ]],
  ['rk1', '1. AOSVLT-RK1 & Encrypted AOSVLTBK1 (auto-clears 30s)', (r) => [
    ['ak-secret', r.rk1_kit], ['ak-muted', `typo=${r.typo_blocked} | CSV+TOTP=${r.imported_count} | CAT-OS blk=${r.cat_os_blocked} | tamper=${r.tamper_blocked}`],
  ]],
  ['hw_uv1', '2. COSE HW Unlock + AOSVLT2 + UV=1 Passkey (synthetic)', (r) => [
    ['ak-muted', `HW sc=${r.hw_sc_after} | AOSVLT2=${r.aosvlt2_bytes} B | flags=0x${Number(r.passkey_flags).toString(16).padStart(2, '0')} | replay=${r.uv_copy_replay_blocked}`],
  ]],
  ['sync_relay', '3. 2-Device AOSVLTSYNC1 + Hostile Dumb Relay', (r) => [
    ['ak-muted', `0-pt=${r.relay_zero_plaintext} | rej=${r.hostile_rejected_a}/${r.hostile_rejected_b} | conv=${r.converged} | rev=${r.x25519_revoke_blocked}`],
  ]],
  ['pq_hybrid', '4. v2.1 PQ Hybrid (0-Import vaultd_pq.wasm: ML-KEM-768 + ML-DSA-65)', (r) => [
    ['ak-muted', `ek=${r.mlkem768_ek_bytes} B | pk=${r.mldsa65_pk_bytes} B | ep=${r.quorum_epoch} min=${r.min_sync_epoch} | pq_ssh=${r.pq_ssh_mldsa65_ok} | down=${r.downgrade_blocked} | df=${r.data_frame_verified}`],
  ]],
];

export function mountAlienKeyPanel(container, shim, vault, opts = {}) {
  if (shim && typeof shim.unlockVault === 'function' && (!vault || typeof vault.unlockVault !== 'function')) { opts = vault || {}; vault = shim; shim = null; }
  if (!container || !vault) return () => {};
  const doc = container.ownerDocument || document, h = (tag, o, ...ks) => domEl(doc, tag, o, ...ks);
  const addAll = (p, ...ks) => { for (const k of ks) if (k) p.appendChild(k); };
  let armTimer = null; const activeBlobUrls = new Set();
  let searchQuery = '', showAddForm = false, showRotateForm = false, editId = 0, confirmReset = false;
  let editDraft = { label: '', username: '', url: '', secret: '' }, addDraft = { label: '', username: '', url: DEMO_SCHEME, secret: '', catId: 3 };
  let importFmt = 'csv', importText = DEFAULT_IMPORT, backupPassVal = '', uploadedBackupHex = '', uploadedFileName = '';

  const revokeAllBlobUrls = () => { if (typeof URL?.revokeObjectURL === 'function') for (const u of activeBlobUrls) try { URL.revokeObjectURL(u); } catch (_) {} activeBlobUrls.clear(); };
  const triggerDownload = (data, mime, filename) => {
    const u = URL.createObjectURL(new Blob([data], { type: mime })); activeBlobUrls.add(u);
    setTimeout(() => { if (activeBlobUrls.delete(u)) try { URL.revokeObjectURL(u); } catch (_) {} }, 1000);
    h('a', { href: u, download: filename }).click();
  };
  const clearEdit = () => { editId = 0; editDraft = { label: '', username: '', url: '', secret: '' }; };
  const resetFormSecrets = () => {
    revokeAllBlobUrls(); addDraft = { label: '', username: '', url: DEMO_SCHEME, secret: '', catId: 3 }; clearEdit();
    backupPassVal = ''; uploadedBackupHex = ''; uploadedFileName = ''; importText = DEFAULT_IMPORT;
    searchQuery = ''; showAddForm = false; showRotateForm = false; confirmReset = false;
  };
  const mkBtn = (cls, text, onClick, attrs = {}) => h('button', {
    cls, text, type: attrs.type || 'button', id: attrs.id, disabled: Boolean(attrs.disabled),
    dataset: attrs.data ? Object.fromEntries(Object.entries(attrs.data).map(([k, v]) => [k, String(v)])) : undefined,
    on: onClick ? { click: (ev) => { if (ev?.isTrusted === false && !vault.testHarness) return; onClick(ev); } } : undefined,
  });
  const mkInp = (id, value, placeholder, onInput, attrs = {}) => h('input', {
    cls: 'ak-input', id, value, placeholder, ...attrs, on: onInput ? { input: (ev) => onInput(ev.target.value, ev.target) } : undefined,
  });
  const mkCard = (title, ...kids) => h('div', 'ak-entry', h('div', { cls: 'ak-entry-top', text: title }), ...kids);

  const render = () => {
    if (armTimer) { clearTimeout(armTimer); armTimer = null; }
    if (vault.locked) resetFormSecrets();
    else if (editId !== 0 && !vault.entries.some((x) => x.id === editId)) clearEdit();
    container.textContent = '';

    addAll(container,
      h('div', 'ak-hdr',
        h('div', 'ak-brand', h('img', { src: './alien-key-icon-dark.svg', alt: 'AlienKey', width: 24, height: 24 }),
          h('div', null, h('div', { cls: 'ak-card-title', text: 'AlienKey' }), h('div', { cls: 'ak-muted', text: 'dom=19 Vault UI | dom=18 0-Import Wasm32' }))),
        h('div', 'ak-hdr-btns',
          h('span', { cls: vault.locked ? 'ak-pill ak-pill-locked' : 'ak-pill ak-pill-unlocked', text: vault.locked ? 'LOCKED' : `UNLOCKED (${vault.storageBackend})` }),
          !vault.locked && mkBtn('ak-btn ak-btn-danger', 'Lock & Wipe', () => vault.onLockFence(), { id: 'ak-btn-lock' }),
          mkBtn('ak-btn ak-btn-ghost', 'Close', () => { vault.clearReveals(); vault.consentModal = null; resetFormSecrets(); container.hidden = true; opts.onClose?.(); }, { id: 'ak-btn-close' }))),
      h('div', { cls: 'ak-status', text: vault.lastStatus }));

    if (vault.locked) {
      const inp = mkInp('ak-pass-input', '', 'Enter master passphrase (min 8 chars for new prod vault)', null, { type: 'password', autocomplete: 'off' });
      container.appendChild(h('div', 'ak-card',
        h('div', { cls: 'ak-card-title', text: 'Unlock AlienKey Vault (Argon2id 19.5 MiB + AES-256-GCM-SIV)' }),
        h('div', { cls: 'ak-muted', text: 'Lazy zero-import vaultd.wasm inside isolated Worker. Persisted A/B store survives reloads.' }),
        h('form', { cls: 'ak-form', on: { submit: async (ev) => {
          ev.preventDefault(); if (ev?.isTrusted === false && !vault.testHarness) return;
          const pv = inp.value; inp.value = '';
          if (!pv) { vault.lastStatus = 'ERR_ARG: enter your master passphrase (or click Reset Demo)'; render(); return; }
          confirmReset = false; await vault.unlockVault(pv);
        } } }, inp, h('div', 'ak-btn-row',
          mkBtn('ak-btn ak-btn-violet', 'Unlock via TCB', null, { type: 'submit', id: 'ak-btn-unlock' }),
          mkBtn('ak-btn ak-btn-ghost', confirmReset ? 'Confirm Reset Demo?' : 'Reset Demo', async () => {
            if (!confirmReset) { confirmReset = true; vault.lastStatus = 'Warning: Reset Demo replaces stored vault. Click "Confirm Reset Demo?" to proceed.'; render(); return; }
            confirmReset = false; const pv = inp.value || DEMO_PASS; inp.value = '';
            await vault.unlockVault(pv, { freshDemo: true, prodKdf: true });
          }, { id: 'ak-btn-reset-demo' })))));
      return;
    }

    container.appendChild(h('div', 'ak-tabs', ...TABS.map(([id, lbl]) => mkBtn(
      vault.activeTab === id ? 'ak-tab ak-tab-active' : 'ak-tab', lbl, () => {
        vault.clearReveals(); revokeAllBlobUrls(); addDraft.secret = ''; backupPassVal = ''; clearEdit();
        uploadedBackupHex = ''; uploadedFileName = ''; importText = DEFAULT_IMPORT; vault.activeTab = id; render();
      }, { data: { akTab: id } }))));

    if (vault.activeTab === 'LEASES') {
      container.appendChild(h('div', 'ak-list',
        h('div', 'ak-btn-row', mkBtn('ak-btn ak-btn-danger', 'KILL ALL LEASES', () => vault.revokeLease(0), { id: 'ak-btn-kill-all' })),
        !vault.leases.length && h('div', { cls: 'ak-muted', text: 'No leases minted yet. Click "Delegate Blind" on any credential.' }),
        ...vault.leases.map((l) => mkCard(`#${l.id} ${l.agentName} -> ${l.label} (${l.used}/${l.maxUses}) [${l.active ? 'LIVE' : 'REVOKED'}]`,
          h('div', { cls: 'ak-muted', text: `${l.target} | BLIND ONLY (0 secrets exposed)` }),
          l.active && h('div', 'ak-btn-row', mkBtn('ak-btn ak-btn-teal', 'Use Blind Now', () => vault.executeBlindLease(l.id)), mkBtn('ak-btn ak-btn-danger', 'Revoke', () => vault.revokeLease(l.id))))),
        h('div', 'ak-card', h('div', { cls: 'ak-card-title', text: 'Attack Lab: Real vaultd.wasm Denials' }),
          h('div', 'ak-btn-row', ...PROBES.map(([pid, plbl]) => mkBtn('ak-btn ak-btn-ghost', plbl, () => vault.runVaultProbe(pid), { data: { akProbe: pid } }))))));
    } else if (vault.activeTab === 'V2LAB') {
      const fmtSel = h('select', { id: 'ak-v2-fmt', cls: 'ak-input', on: { change: () => { importFmt = fmtSel.value; } } }, ...IMPORT_FMTS.map(([v, l]) => h('option', { value: v, text: l })));
      fmtSel.value = importFmt;
      const fileInp = mkInp('ak-v2-file', undefined, null, null, { type: 'file', accept: '.csv,.json,.xml,.aosvltbk1,.txt' });
      fileInp.addEventListener('change', async () => {
        const f = fileInp.files?.[0]; if (!f) return;
        const capLock = vault.lockEpoch, capAuth = vault.authEpoch, fname = String(f.name || 'file'), lower = fname.toLowerCase();
        const isBk = lower.endsWith('.aosvltbk1'), maxBytes = isBk ? MAX_IMPORT_BACKUP_BYTES : MAX_IMPORT_TEXT_BYTES, sz = Number(f.size || 0);
        if (!Number.isSafeInteger(sz) || sz <= 0 || sz > maxBytes) { fileInp.value = ''; vault.lastStatus = `ERR_LIMIT: ${fname} size (${sz} B) exceeds ${maxBytes} B import cap`; render(); return; }
        if (isBk) {
          const buf = new Uint8Array(await f.arrayBuffer()); let hex = '';
          try {
            if (buf.byteLength <= 0 || buf.byteLength > MAX_IMPORT_BACKUP_BYTES) {
              vault.lastStatus = `ERR_LIMIT: ${fname} exceeds ${MAX_IMPORT_BACKUP_BYTES} B cap`;
              if (!vault.locked && vault.lockEpoch === capLock && vault.authEpoch === capAuth) render();
              return;
            }
            hex = bytesToHex(buf);
          } finally { buf.fill(0); }
          if (vault.locked || vault.lockEpoch !== capLock || vault.authEpoch !== capAuth) { fileInp.value = ''; return; }
          uploadedFileName = fname; uploadedBackupHex = hex; importFmt = 'aosvltbk1'; fmtSel.value = 'aosvltbk1';
          vault.lastStatus = `Loaded ${uploadedFileName} (${sz} B); enter passphrase or AOSVLT-RK1 & click Import Into Vault`;
        } else {
          const txt = await f.text();
          if (vault.locked || vault.lockEpoch !== capLock || vault.authEpoch !== capAuth) { fileInp.value = ''; return; }
          if (!txt.length || txt.length > MAX_IMPORT_TEXT_BYTES) { fileInp.value = ''; vault.lastStatus = `ERR_LIMIT: ${fname} exceeds ${MAX_IMPORT_TEXT_BYTES} B text import cap`; render(); return; }
          uploadedFileName = fname; importText = txt; uploadedBackupHex = '';
          if (lower.endsWith('.xml')) importFmt = 'keepass';
          else if (lower.endsWith('.json')) importFmt = (txt.includes('"accounts"') || txt.includes('"overview"')) ? '1pux' : 'bitwarden';
          else if (lower.endsWith('.csv') || importFmt === 'aosvltbk1') importFmt = 'csv';
          fmtSel.value = importFmt; vault.lastStatus = `Loaded ${uploadedFileName} (${importText.length} chars, fmt=${importFmt})`;
        }
        render();
      });
      const ta = h('textarea', { id: 'ak-v2-input', cls: 'ak-input', rows: 2, value: importText, on: { input: () => { importText = ta.value; } } });
      const bpInp = mkInp('ak-v2-bkpass', backupPassVal, 'Backup passphrase (min 8 ch) or AOSVLT-RK1 key', (v) => { backupPassVal = v; }, { type: 'password', autocomplete: 'off' });
      const { import_user: rImp, backup_export: rExp } = vault.v2Results, isRk = rExp?.seal_mode === 'rk1_emergency_kit';
      container.appendChild(h('div', 'ak-list',
        h('div', 'ak-card', h('div', { cls: 'ak-card-title', text: 'AlienKey v2 & v2.1 PQ Lab (Split 0-Import Wasm32)' }),
          h('div', { cls: 'ak-muted', text: `v2: ${vault.v2VerifiedCid ? vault.v2VerifiedCid.slice(0, 10) + '..' : 'lazy'} | PQ: ${vault.pqVerifiedCid ? vault.pqVerifiedCid.slice(0, 10) + '..' : 'lazy'} | ${vault.storageBackend} | ${vault.webAuthnStatus}` }),
          h('div', 'ak-btn-row', ...V2_DEMOS.map(([dk, dlbl]) => mkBtn('ak-btn ak-btn-violet', dlbl, () => vault.runV2Lab(dk), { data: { akV2: dk } })),
            mkBtn('ak-btn ak-btn-teal', 'Run All v2+PQ', async () => {
              for (const [dk] of V2_DEMOS) { if (vault.locked) break; const r = await vault.runV2Lab(dk); if (!r?.ok || vault.locked) break; }
              if (!vault.locked) await vault.probeBrowserWebAuthn();
            }, { id: 'ak-btn-v2-all' }))),
        h('div', 'ak-card', h('div', { cls: 'ak-card-title', text: 'File Import (.csv/.json/.xml/.aosvltbk1) & RK1 Backup' }), fmtSel, fileInp, ta, bpInp,
          h('div', 'ak-btn-row',
            mkBtn('ak-btn ak-btn-ghost', 'Preview Parse', () => {
              if (importFmt === 'aosvltbk1') { vault.lastStatus = 'Use "Import Into Vault" to decrypt & import .aosvltbk1 inside Worker'; render(); return; }
              vault.runV2Lab('import_user', { importFormat: importFmt, importText });
            }, { id: 'ak-btn-v2-import' }),
            mkBtn('ak-btn ak-btn-violet', 'Import Into Vault', async () => {
              if (importFmt === 'aosvltbk1') {
                const k = backupPassVal; backupPassVal = ''; bpInp.value = '';
                const hx = uploadedBackupHex || (vault.v2Results.backup_export?.backup_hex || '');
                if (!hx) { vault.lastStatus = 'ERR_ARG: select a .aosvltbk1 file or export live vault first'; render(); return; }
                if ((await vault.importIntoLiveVault('aosvltbk1', hx, k))?.ok) { uploadedBackupHex = ''; fileInp.value = ''; render(); }
              } else if ((await vault.importIntoLiveVault(importFmt, importText))?.ok) { importText = DEFAULT_IMPORT; fileInp.value = ''; render(); }
            }, { id: 'ak-btn-v2-import-live' }),
            mkBtn('ak-btn ak-btn-teal', 'Export Vault (Pass)', async () => {
              if (!backupPassVal || backupPassVal.length < 8) { vault.lastStatus = 'ERR_ARG: enter a backup passphrase (min 8 chars) for prod Argon2id export'; render(); return; }
              const pv = backupPassVal; backupPassVal = ''; bpInp.value = ''; await vault.exportLiveBackup({ sealMode: 'passphrase', backupPass: pv });
            }, { id: 'ak-btn-v2-export' }),
            mkBtn('ak-btn ak-btn-violet', 'Export Vault (RK1)', () => vault.exportLiveBackup({ sealMode: 'rk1' }), { id: 'ak-btn-v2-export-rk1' }),
            mkBtn('ak-btn ak-btn-ghost', 'Probe WebAuthn', () => vault.probeBrowserWebAuthn(), { id: 'ak-btn-v2-webauthn' }))),
        rImp && mkCard(`Preview (${rImp.format}): ${rImp.count} entries (delegable=0, 0 secrets to UI)`,
          ...(rImp.entries || []).slice(0, 4).map((it) => h('div', { cls: 'ak-muted', text: `${it.label} | ${it.target} | kind=${it.kind} | portable=${it.portable}` }))),
        rExp && mkCard(`${isRk ? 'Live Vault RK1-Sealed AOSVLTBK1' : 'Live Vault Prod-Argon2id AOSVLTBK1'} (${rExp.backup_bytes} B, ${rExp.exported_count} live entries)`,
          isRk && rExp.rk1_kit ? h('div', { cls: 'ak-secret', text: rExp.rk1_kit }) : h('div', { cls: 'ak-muted', text: `KDF: ${rExp.kdf || 'Argon2id(19456 KiB, t=2, p=1)'} | Sealed strictly inside Worker` }),
          rExp.backup_hex && typeof Blob !== 'undefined' && typeof URL !== 'undefined' && h('div', 'ak-btn-row',
            mkBtn('ak-btn ak-btn-teal', 'Download .aosvltbk1', () => { const bytes = !vault.locked && hexToBytes(rExp.backup_hex); if (bytes) triggerDownload(bytes, 'application/octet-stream', 'alienkey_backup.aosvltbk1'); }),
            isRk && typeof rExp.rk1_kit === 'string' && rExp.rk1_kit.startsWith('AOSVLT-RK1-') && mkBtn('ak-btn ak-btn-ghost', 'Download RK1 Kit', () => {
              if (!vault.locked) triggerDownload(`ALIENKEY EMERGENCY RECOVERY KIT (KEEP OFFLINE)\nRK1: ${rExp.rk1_kit}\nBackup Size: ${rExp.backup_bytes} B\nFormat: AOSVLTBK1 (AES-256-GCM-SIV + RK1-256bit)\n`, 'text/plain', 'alienkey_recovery_kit.txt');
            }))),
        ...V2_CARD_SPECS.map(([k, title, rowsFn]) => vault.v2Results[k] && mkCard(title, ...rowsFn(vault.v2Results[k]).map(([c, t]) => h('div', { cls: c, text: t }))))));
    } else {
      addAll(container,
        mkInp('ak-search-input', searchQuery, 'Search label, user, or target...', (v) => { searchQuery = v; render(); }, { type: 'text' }),
        h('div', 'ak-btn-row',
          mkBtn('ak-btn ak-btn-violet', showAddForm ? 'Cancel Add' : '+ Add Entry', () => {
            if (showAddForm) addDraft = { label: '', username: '', url: DEMO_SCHEME, secret: '', catId: 3 };
            clearEdit(); showAddForm = !showAddForm; showRotateForm = false; render();
          }, { id: 'ak-btn-toggle-add' }),
          mkBtn('ak-btn ak-btn-teal', 'Health Audit', () => vault.runHealthAudit(), { id: 'ak-btn-health' }),
          mkBtn('ak-btn ak-btn-ghost', 'Rotate Key', () => { addDraft.secret = ''; clearEdit(); showRotateForm = !showRotateForm; showAddForm = false; render(); }, { id: 'ak-btn-toggle-rotate' })),
        vault.healthReport && h('div', { cls: 'ak-muted', text: `RAM-only Health: total=${vault.healthReport.total} | weak=${vault.healthReport.weak} | reused=${vault.healthReport.reused} | legacy_totp=${vault.healthReport.legacyTotp}` }));
      if (showAddForm) {
        const iSec = mkInp('ak-add-secret', addDraft.secret, 'Password / Secret', (v) => { addDraft.secret = v; }, { type: 'password', autocomplete: 'new-password' });
        container.appendChild(h('div', 'ak-card', h('div', { cls: 'ak-card-title', text: 'Add Credential (Persists Atomically to ' + vault.storageBackend + ')' }),
          mkInp('ak-add-label', addDraft.label, 'Label (e.g. Stripe Prod)', (v) => { addDraft.label = v; }),
          mkInp('ak-add-user', addDraft.username, 'Username / email', (v) => { addDraft.username = v; }),
          mkInp('ak-add-url', addDraft.url, DEMO_SCHEME + 'example.com', (v) => { addDraft.url = v; }), iSec,
          h('div', 'ak-btn-row',
            mkBtn('ak-btn ak-btn-ghost', 'Generate 24-ch', async () => {
              const cl = vault.lockEpoch, ca = vault.authEpoch, gr = await vault.generatePassword(24);
              if (!vault.locked && vault.lockEpoch === cl && vault.authEpoch === ca && showAddForm && gr?.ok && gr.password) { addDraft.secret = gr.password; iSec.value = gr.password; }
            }, { id: 'ak-btn-gen-pw' }),
            mkBtn('ak-btn ak-btn-violet', 'Save Entry', async () => { if ((await vault.addEntry(addDraft))?.ok) { resetFormSecrets(); render(); } }, { id: 'ak-btn-save-entry' }))));
      }
      if (showRotateForm) {
        const iOld = mkInp('ak-rot-old', '', 'Current passphrase', null, { type: 'password', autocomplete: 'off' });
        const iNew = mkInp('ak-rot-new', '', 'New passphrase (>= 8 chars)', null, { type: 'password', autocomplete: 'new-password' });
        container.appendChild(h('div', 'ak-card', h('div', { cls: 'ak-card-title', text: 'Rotate Master Passphrase (Argon2id VMK Re-Wrap)' }), iOld, iNew,
          mkBtn('ak-btn ak-btn-violet', 'Rotate & Persist', async () => {
            const o = iOld.value, n = iNew.value; iOld.value = ''; iNew.value = '';
            if ((await vault.rotatePassphrase(o, n))?.ok) { showRotateForm = false; render(); }
          }, { id: 'ak-btn-do-rotate' })));
      }
      const q = searchQuery.trim().toLowerCase();
      container.appendChild(h('div', 'ak-list', ...vault.entries.filter((e) =>
        (vault.activeTab === 'ALL' || e.cat_tag === vault.activeTab) && (!q || `${e.label || ''} ${e.username || ''} ${e.target || ''}`.toLowerCase().includes(q))
      ).map((e) => {
        const rev = vault.revealedMap.get(e.id);
        let editCard = null;
        if (editId === e.id) {
          const eSec = e.kind !== 10 ? mkInp('ak-edit-secret', editDraft.secret, 'New secret (leave blank to keep current)', (v) => { editDraft.secret = v; }, { type: 'password', autocomplete: 'new-password' }) : null;
          editCard = h('div', 'ak-card', mkInp('ak-edit-label', editDraft.label, null, (v) => { editDraft.label = v; }),
            mkInp('ak-edit-user', editDraft.username, null, (v) => { editDraft.username = v; }), mkInp('ak-edit-url', editDraft.url, null, (v) => { editDraft.url = v; }),
            eSec || h('div', { cls: 'ak-muted', text: 'TOTP seed is immutable; edit label, username, or URL only.' }),
            h('div', 'ak-btn-row',
              eSec && mkBtn('ak-btn ak-btn-ghost', 'Gen 24-ch', async () => {
                const cl = vault.lockEpoch, ca = vault.authEpoch, ceid = e.id, gr = await vault.generatePassword(24);
                if (!vault.locked && vault.lockEpoch === cl && vault.authEpoch === ca && editId === ceid && gr?.ok && gr.password) { editDraft.secret = gr.password; eSec.value = gr.password; }
              }),
              mkBtn('ak-btn ak-btn-violet', 'Save Changes', async () => {
                const tid = e.id, snap = { label: editDraft.label, username: editDraft.username, url: editDraft.url, secret: e.kind === 10 ? '' : editDraft.secret };
                try { if ((await vault.editEntry(tid, snap))?.ok && editId === tid) { clearEdit(); render(); } } finally { snap.secret = ''; }
              }, { id: 'ak-btn-save-edit' })));
        }
        return h('div', 'ak-entry',
          h('div', 'ak-entry-top', h('span', { cls: `ak-cat ak-cat-${CAT_CLASSES[e.cat_tag] || 'unk'}`, text: e.cat_tag || 'UNK' }), h('span', { cls: 'ak-entry-lbl', text: e.label || '' })),
          h('div', { cls: 'ak-muted', text: `${e.username || '(system)'} | ${e.target}${e.path || ''}` }),
          rev && h('div', { cls: 'ak-secret', text: rev.kind === 10 ? `TOTP: ${rev.value} (${rev.remSec}s)` : `Secret: ${rev.value} (<=30s)` }),
          h('div', 'ak-btn-row',
            e.cat !== 1 && e.kind !== 9 && mkBtn('ak-btn ak-btn-ghost', e.kind === 10 ? 'Show TOTP' : 'Reveal 30s', () => vault.revealOrTotp(e.id, 19), { data: { akReveal: e.id } }),
            e.delegable ? mkBtn('ak-btn ak-btn-violet', 'Delegate Blind', () => vault.openBlindConsent(e.id), { data: { akDelegate: e.id } }) : h('span', { cls: 'ak-muted', text: 'OS-only (non-delegable)' }),
            e.cat !== 1 && e.kind !== 9 && mkBtn('ak-btn ak-btn-ghost', editId === e.id ? 'Cancel Edit' : 'Edit', () => {
              if (editId === e.id) clearEdit(); else { editId = e.id; editDraft = { label: e.label || '', username: e.username || '', url: `${e.target || ''}${e.path || ''}`, secret: '' }; }
              render();
            }, { data: { akEdit: e.id } }),
            e.cat !== 1 && mkBtn('ak-btn ak-btn-danger', 'Delete', () => vault.deleteEntry(e.id), { data: { akDelete: e.id } })), editCard);
      })));
    }

    container.appendChild(h('div', 'ak-audit',
      h('div', { cls: 'ak-audit-hdr', text: `Audit Trail (${vault.auditHead ? `chain:${vault.auditHead.slice(0, 12)}.. | ` : ''}0 secrets logged)` }),
      ...vault.audit.slice(0, 6).map((a) => h('div', { cls: 'ak-audit-row', text: `[${a.ts}] ${a.tag}: ${a.detail}` }))));

    if (vault.consentModal) {
      const m = vault.consentModal, remMs = Math.max(0, ARM_DELAY_MS - (monoNowMs() - m.openedMonoMs));
      container.appendChild(h('div', { cls: 'ak-consent-overlay', id: 'ak-consent-modal' },
        h('div', 'ak-consent-box', h('div', { cls: 'ak-consent-hdr', text: 'TCB Blind Auth Consent (dom=14)' }),
          h('div', { cls: 'ak-consent-row', text: `Agent: ${m.agentName} | Target: ${m.entry.target}${m.entry.path || ''}` }),
          h('div', { cls: 'ak-consent-row', text: `Credential: ${m.entry.label} | Mode: BLIND ONLY (0 secret bytes to agent)` }),
          h('div', 'ak-btn-row',
            mkBtn('ak-btn ak-btn-teal', remMs > 0 ? `Arming (${Math.ceil(remMs)}ms)...` : 'Allow Once', () => vault.decideBlindConsent(1, 1), { id: 'ak-consent-allow-once', disabled: remMs > 0 }),
            !m.passkeyOnlyOnce && mkBtn('ak-btn ak-btn-violet', 'Allow 15m (3x)', () => vault.decideBlindConsent(1, 2), { id: 'ak-consent-allow-15m', disabled: remMs > 0 }),
            mkBtn('ak-btn ak-btn-danger', 'Deny', () => vault.decideBlindConsent(2, 1), { id: 'ak-consent-deny' })))));
      if (remMs > 0) armTimer = setTimeout(() => { armTimer = null; render(); }, remMs + 15);
    }
  };

  vault.onChange = render; render();
  return () => { if (armTimer) { clearTimeout(armTimer); armTimer = null; } resetFormSecrets(); if (vault.onChange === render) vault.onChange = null; };
}
