// examples/alien_os/desktop/web/desktop_vault_ui.mjs -- Sovereign Violet CSP-clean DOM Panel
// (`dom = 19 alien-key` UI + TCB Blind Consent Modal + CRUD/Generator/Health/Rotate + v2/PQ Lab).

import { ARM_DELAY_MS, DEMO_PASS, el, hexToBytes, monoNowMs } from './desktop_vault_runtime.mjs';

const CAT_CLASSES = Object.assign(Object.create(null), { OS: 'os', APP: 'app', SITE: 'site' });
const MAX_IMPORT_TEXT_BYTES = 65536;
const MAX_IMPORT_BACKUP_BYTES = 131072;
const DEMO_SCHEME = 'ht' + 'tps://';
const DEFAULT_IMPORT = `label,username,url,password,totp_uri\nGitLab,alice,${DEMO_SCHEME}gitlab.example/login,SynthPw#2026!,otpauth://totp/GL?secret=GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ&algorithm=SHA256`;

export function mountAlienKeyPanel(container, shim, vault, opts = {}) {
  if (shim && typeof shim.unlockVault === 'function' && (!vault || typeof vault.unlockVault !== 'function')) {
    opts = vault || {}; vault = shim; shim = null;
  }
  if (!container || !vault) return () => {};
  let armTimer = null;
  const activeBlobUrls = new Set();
  let searchQuery = '', showAddForm = false, showRotateForm = false, editId = 0;
  let editDraft = { label: '', username: '', url: '', secret: '' };
  let addDraft = { label: '', username: '', url: DEMO_SCHEME, secret: '', catId: 3 };
  let importFmt = 'csv', importText = DEFAULT_IMPORT, backupPassVal = '', uploadedBackupHex = '', uploadedFileName = '', confirmReset = false;

  const revokeAllBlobUrls = () => {
    if (typeof URL !== 'undefined' && typeof URL.revokeObjectURL === 'function') {
      for (const u of activeBlobUrls) { try { URL.revokeObjectURL(u); } catch (_) {} }
    }
    activeBlobUrls.clear();
  };
  const triggerDownload = (data, mime, filename) => {
    const u = URL.createObjectURL(new Blob([data], { type: mime }));
    activeBlobUrls.add(u);
    setTimeout(() => { if (activeBlobUrls.delete(u)) { try { URL.revokeObjectURL(u); } catch (_) {} } }, 1000);
    const a = document.createElement('a'); a.href = u; a.download = filename; a.click();
  };
  const resetFormSecrets = () => {
    revokeAllBlobUrls();
    addDraft = { label: '', username: '', url: DEMO_SCHEME, secret: '', catId: 3 };
    editId = 0; editDraft = { label: '', username: '', url: '', secret: '' };
    backupPassVal = ''; uploadedBackupHex = ''; uploadedFileName = ''; importText = DEFAULT_IMPORT;
    searchQuery = ''; showAddForm = false; showRotateForm = false; confirmReset = false;
  };
  const trustedClick = (btn, fn) => {
    btn.addEventListener('click', (ev) => { if (ev && ev.isTrusted === false && !vault.testHarness) return; fn(ev); });
  };
  const mkBtn = (cls, text, onClick, attrs = {}) => {
    const b = el('button', cls, text);
    b.type = attrs.type || 'button';
    if (attrs.id) b.id = attrs.id;
    if (attrs.disabled) b.disabled = true;
    if (attrs.data) for (const [k, v] of Object.entries(attrs.data)) b.dataset[k] = String(v);
    if (onClick) trustedClick(b, onClick);
    return b;
  };
  const mkInp = (id, value, placeholder, onInput, attrs = {}) => {
    const inp = document.createElement('input');
    inp.className = 'ak-input';
    if (id) inp.id = id;
    if (attrs.type) inp.type = attrs.type;
    if (placeholder) inp.placeholder = placeholder;
    if (value !== undefined) inp.value = value;
    if (attrs.autocomplete) inp.autocomplete = attrs.autocomplete;
    if (onInput) inp.addEventListener('input', () => onInput(inp.value, inp));
    return inp;
  };
  const add = (p, ...ks) => { for (const k of ks) if (k) p.appendChild(k); return p; };
  const mkCard = (title, ...kids) => add(el('div', 'ak-entry'), el('div', 'ak-entry-top', title), ...kids);

  const render = () => {
    if (armTimer) { clearTimeout(armTimer); armTimer = null; }
    if (vault.locked) resetFormSecrets();
    else if (editId !== 0 && !vault.entries.some((x) => x.id === editId)) {
      editId = 0; editDraft = { label: '', username: '', url: '', secret: '' };
    }
    container.textContent = '';

    const hdr = el('div', 'ak-hdr');
    const brand = el('div', 'ak-brand');
    const ico = document.createElement('img');
    ico.src = './alien-key-icon-dark.svg'; ico.alt = 'AlienKey'; ico.width = 24; ico.height = 24;
    const tcol = add(el('div', ''), el('div', 'ak-card-title', 'AlienKey'), el('div', 'ak-muted', 'dom=19 Vault UI | dom=18 0-Import Wasm32'));
    add(brand, ico, tcol); hdr.appendChild(brand);

    const hdrBtns = el('div', 'ak-hdr-btns');
    hdrBtns.appendChild(el('span', vault.locked ? 'ak-pill ak-pill-locked' : 'ak-pill ak-pill-unlocked',
      vault.locked ? 'LOCKED' : `UNLOCKED (${vault.storageBackend})`));
    if (!vault.locked) hdrBtns.appendChild(mkBtn('ak-btn ak-btn-danger', 'Lock & Wipe', () => vault.onLockFence(), { id: 'ak-btn-lock' }));
    hdrBtns.appendChild(mkBtn('ak-btn ak-btn-ghost', 'Close', () => {
      vault.clearReveals(); vault.consentModal = null; resetFormSecrets(); container.hidden = true;
      if (typeof opts.onClose === 'function') opts.onClose();
    }, { id: 'ak-btn-close' }));
    hdr.appendChild(hdrBtns);
    add(container, hdr, el('div', 'ak-status', vault.lastStatus));

    if (vault.locked) {
      const card = add(el('div', 'ak-card'),
        el('div', 'ak-card-title', 'Unlock AlienKey Vault (Argon2id 19.5 MiB + AES-256-GCM-SIV)'),
        el('div', 'ak-muted', 'Lazy zero-import vaultd.wasm inside isolated Worker. Persisted A/B store survives reloads.'));
      const form = document.createElement('form'); form.className = 'ak-form';
      const inp = mkInp('ak-pass-input', '', 'Enter master passphrase (min 8 chars for new prod vault)', null, { type: 'password', autocomplete: 'off' });
      const row = add(el('div', 'ak-btn-row'),
        mkBtn('ak-btn ak-btn-violet', 'Unlock via TCB', null, { type: 'submit', id: 'ak-btn-unlock' }),
        mkBtn('ak-btn ak-btn-ghost', confirmReset ? 'Confirm Reset Demo?' : 'Reset Demo', async () => {
          if (!confirmReset) {
            confirmReset = true;
            vault.lastStatus = 'Warning: Reset Demo replaces stored vault. Click "Confirm Reset Demo?" to proceed.';
            render(); return;
          }
          confirmReset = false;
          const pv = inp.value || DEMO_PASS; inp.value = '';
          await vault.unlockVault(pv, { freshDemo: true, prodKdf: true });
        }, { id: 'ak-btn-reset-demo' }));
      add(form, inp, row);
      form.addEventListener('submit', async (ev) => {
        ev.preventDefault();
        if (ev && ev.isTrusted === false && !vault.testHarness) return;
        const pv = inp.value; inp.value = '';
        if (!pv) { vault.lastStatus = 'ERR_ARG: enter your master passphrase (or click Reset Demo)'; render(); return; }
        confirmReset = false;
        await vault.unlockVault(pv);
      });
      card.appendChild(form); container.appendChild(card); return;
    }

    const tabs = el('div', 'ak-tabs');
    for (const [id, lbl] of [['ALL', 'All'], ['OS', 'OS'], ['APP', 'Apps'], ['SITE', 'Web'], ['LEASES', 'Leases'], ['V2LAB', 'v2+PQ Lab']]) {
      tabs.appendChild(mkBtn(vault.activeTab === id ? 'ak-tab ak-tab-active' : 'ak-tab', lbl, () => {
        vault.clearReveals(); revokeAllBlobUrls(); addDraft.secret = ''; backupPassVal = '';
        editId = 0; editDraft = { label: '', username: '', url: '', secret: '' };
        uploadedBackupHex = ''; uploadedFileName = ''; importText = DEFAULT_IMPORT;
        vault.activeTab = id; render();
      }, { data: { akTab: id } }));
    }
    container.appendChild(tabs);

    if (vault.activeTab === 'LEASES') {
      const sec = el('div', 'ak-list');
      const kRow = el('div', 'ak-btn-row');
      kRow.appendChild(mkBtn('ak-btn ak-btn-danger', 'KILL ALL LEASES', () => vault.revokeLease(0), { id: 'ak-btn-kill-all' }));
      sec.appendChild(kRow);
      if (vault.leases.length === 0) sec.appendChild(el('div', 'ak-muted', 'No leases minted yet. Click "Delegate Blind" on any credential.'));
      for (const l of vault.leases) {
        const c = mkCard(`#${l.id} ${l.agentName} -> ${l.label} (${l.used}/${l.maxUses}) [${l.active ? 'LIVE' : 'REVOKED'}]`,
          el('div', 'ak-muted', `${l.target} | BLIND ONLY (0 secrets exposed)`));
        if (l.active) {
          c.appendChild(add(el('div', 'ak-btn-row'),
            mkBtn('ak-btn ak-btn-teal', 'Use Blind Now', () => vault.executeBlindLease(l.id)),
            mkBtn('ak-btn ak-btn-danger', 'Revoke', () => vault.revokeLease(l.id))));
        }
        sec.appendChild(c);
      }
      const pCard = el('div', 'ak-card');
      pCard.appendChild(el('div', 'ak-card-title', 'Attack Lab: Real vaultd.wasm Denials'));
      const pRow = el('div', 'ak-btn-row');
      for (const [pid, plbl] of [['agent-reveal', 'Agent Reveal'], ['os-delegate', 'OS Wi-Fi'],
        ['forged-receipt', 'Forged Rcpt'], ['unleased-blind', 'Unleased'], ['path2-wasm', 'Path-2 HTTP']]) {
        pRow.appendChild(mkBtn('ak-btn ak-btn-ghost', plbl, () => vault.runVaultProbe(pid), { data: { akProbe: pid } }));
      }
      pCard.appendChild(pRow); sec.appendChild(pCard); container.appendChild(sec);
    } else if (vault.activeTab === 'V2LAB') {
      const sec = el('div', 'ak-list');
      const hdrCard = add(el('div', 'ak-card'),
        el('div', 'ak-card-title', 'AlienKey v2 & v2.1 PQ Lab (Split 0-Import Wasm32)'),
        el('div', 'ak-muted', `v2: ${vault.v2VerifiedCid ? vault.v2VerifiedCid.slice(0, 10) + '..' : 'lazy'} | PQ: ${vault.pqVerifiedCid ? vault.pqVerifiedCid.slice(0, 10) + '..' : 'lazy'} | ${vault.storageBackend} | ${vault.webAuthnStatus}`));
      const bRow = el('div', 'ak-btn-row');
      const v2Demos = [['rk1', 'RK1 + Backup'], ['hw_uv1', 'HW UV=1'], ['sync_relay', 'Sync Relay'], ['webauthn_ssh', 'WebAuthn + SSH'], ['pq_hybrid', 'PQ ML-KEM/DSA']];
      for (const [dk, dlbl] of v2Demos) bRow.appendChild(mkBtn('ak-btn ak-btn-violet', dlbl, () => vault.runV2Lab(dk), { data: { akV2: dk } }));
      bRow.appendChild(mkBtn('ak-btn ak-btn-teal', 'Run All v2+PQ', async () => {
        for (const [dk] of v2Demos) { if (vault.locked) break; const r = await vault.runV2Lab(dk); if (!r?.ok || vault.locked) break; }
        if (!vault.locked) await vault.probeBrowserWebAuthn();
      }, { id: 'ak-btn-v2-all' }));
      hdrCard.appendChild(bRow); sec.appendChild(hdrCard);

      const impCard = el('div', 'ak-card');
      impCard.appendChild(el('div', 'ak-card-title', 'File Import (.csv/.json/.xml/.aosvltbk1) & RK1 Backup'));
      const fmtSel = document.createElement('select'); fmtSel.id = 'ak-v2-fmt'; fmtSel.className = 'ak-input';
      for (const [v, l] of [['csv', 'CSV (1Password / Chrome / generic)'], ['bitwarden', 'Bitwarden JSON'],
        ['1pux', '1Password 1PUX JSON'], ['keepass', 'KeePassXC XML'], ['otpauth', 'otpauth://totp/ URI'],
        ['aosvltbk1', 'Encrypted .aosvltbk1 Backup File']]) {
        const o = document.createElement('option'); o.value = v; o.textContent = l; fmtSel.appendChild(o);
      }
      fmtSel.value = importFmt;
      fmtSel.addEventListener('change', () => { importFmt = fmtSel.value; });
      const fileInp = mkInp('ak-v2-file', undefined, null, null, { type: 'file' });
      fileInp.accept = '.csv,.json,.xml,.aosvltbk1,.txt';
      fileInp.addEventListener('change', async () => {
        const f = fileInp.files && fileInp.files[0];
        if (!f) return;
        const capLock = vault.lockEpoch, capAuth = vault.authEpoch, fname = String(f.name || 'file'), lower = fname.toLowerCase();
        const isBk = lower.endsWith('.aosvltbk1'), maxBytes = isBk ? MAX_IMPORT_BACKUP_BYTES : MAX_IMPORT_TEXT_BYTES, sz = Number(f.size || 0);
        if (!Number.isSafeInteger(sz) || sz <= 0 || sz > maxBytes) {
          fileInp.value = ''; vault.lastStatus = `ERR_LIMIT: ${fname} size (${sz} B) exceeds ${maxBytes} B import cap`; render(); return;
        }
        if (isBk) {
          const buf = new Uint8Array(await f.arrayBuffer());
          let hex = '';
          try {
            if (buf.byteLength <= 0 || buf.byteLength > MAX_IMPORT_BACKUP_BYTES) {
              vault.lastStatus = `ERR_LIMIT: ${fname} exceeds ${MAX_IMPORT_BACKUP_BYTES} B cap`;
              if (!vault.locked && vault.lockEpoch === capLock && vault.authEpoch === capAuth) render();
              return;
            }
            const parts = new Array(buf.byteLength);
            for (let i = 0; i < buf.byteLength; i++) parts[i] = buf[i].toString(16).padStart(2, '0');
            hex = parts.join('');
          } finally { buf.fill(0); }
          if (vault.locked || vault.lockEpoch !== capLock || vault.authEpoch !== capAuth) { fileInp.value = ''; return; }
          uploadedFileName = fname; uploadedBackupHex = hex; importFmt = 'aosvltbk1'; fmtSel.value = 'aosvltbk1';
          vault.lastStatus = `Loaded ${uploadedFileName} (${sz} B); enter passphrase or AOSVLT-RK1 & click Import Into Vault`;
        } else {
          const txt = await f.text();
          if (vault.locked || vault.lockEpoch !== capLock || vault.authEpoch !== capAuth) { fileInp.value = ''; return; }
          if (txt.length === 0 || txt.length > MAX_IMPORT_TEXT_BYTES) {
            fileInp.value = ''; vault.lastStatus = `ERR_LIMIT: ${fname} exceeds ${MAX_IMPORT_TEXT_BYTES} B text import cap`; render(); return;
          }
          uploadedFileName = fname; importText = txt; uploadedBackupHex = '';
          if (lower.endsWith('.xml')) importFmt = 'keepass';
          else if (lower.endsWith('.json')) importFmt = (txt.includes('"accounts"') || txt.includes('"overview"')) ? '1pux' : 'bitwarden';
          else if (lower.endsWith('.csv') || importFmt === 'aosvltbk1') importFmt = 'csv';
          fmtSel.value = importFmt;
          vault.lastStatus = `Loaded ${uploadedFileName} (${importText.length} chars, fmt=${importFmt})`;
        }
        render();
      });
      const ta = document.createElement('textarea'); ta.id = 'ak-v2-input'; ta.className = 'ak-input'; ta.rows = 2; ta.value = importText;
      ta.addEventListener('input', () => { importText = ta.value; });
      const bpInp = mkInp('ak-v2-bkpass', backupPassVal, 'Backup passphrase (min 8 ch) or AOSVLT-RK1 key', (v) => { backupPassVal = v; }, { type: 'password', autocomplete: 'off' });
      const iRow = add(el('div', 'ak-btn-row'),
        mkBtn('ak-btn ak-btn-ghost', 'Preview Parse', () => {
          if (importFmt === 'aosvltbk1') { vault.lastStatus = 'Use "Import Into Vault" to decrypt & import .aosvltbk1 inside Worker'; render(); return; }
          vault.runV2Lab('import_user', { importFormat: importFmt, importText });
        }, { id: 'ak-btn-v2-import' }),
        mkBtn('ak-btn ak-btn-violet', 'Import Into Vault', async () => {
          if (importFmt === 'aosvltbk1') {
            const k = backupPassVal; backupPassVal = ''; bpInp.value = '';
            const h = uploadedBackupHex || (vault.v2Results.backup_export?.backup_hex || '');
            if (!h) { vault.lastStatus = 'ERR_ARG: select a .aosvltbk1 file or export live vault first'; render(); return; }
            if ((await vault.importIntoLiveVault('aosvltbk1', h, k))?.ok) { uploadedBackupHex = ''; fileInp.value = ''; render(); }
          } else if ((await vault.importIntoLiveVault(importFmt, importText))?.ok) { importText = DEFAULT_IMPORT; fileInp.value = ''; render(); }
        }, { id: 'ak-btn-v2-import-live' }),
        mkBtn('ak-btn ak-btn-teal', 'Export Vault (Pass)', async () => {
          if (!backupPassVal || backupPassVal.length < 8) { vault.lastStatus = 'ERR_ARG: enter a backup passphrase (min 8 chars) for prod Argon2id export'; render(); return; }
          const pv = backupPassVal; backupPassVal = ''; bpInp.value = '';
          await vault.exportLiveBackup({ sealMode: 'passphrase', backupPass: pv });
        }, { id: 'ak-btn-v2-export' }),
        mkBtn('ak-btn ak-btn-violet', 'Export Vault (RK1)', () => vault.exportLiveBackup({ sealMode: 'rk1' }), { id: 'ak-btn-v2-export-rk1' }),
        mkBtn('ak-btn ak-btn-ghost', 'Probe WebAuthn', () => vault.probeBrowserWebAuthn(), { id: 'ak-btn-v2-webauthn' }));
      add(impCard, fmtSel, fileInp, ta, bpInp, iRow); sec.appendChild(impCard);

      const { import_user: rImp, backup_export: rExp, webauthn_ssh: rWaSsh, rk1: r1, hw_uv1: r2, sync_relay: r3, pq_hybrid: r4 } = vault.v2Results;
      if (rImp) sec.appendChild(mkCard(`Preview (${rImp.format}): ${rImp.count} entries (delegable=0, 0 secrets to UI)`,
        ...(rImp.entries || []).slice(0, 4).map((it) => el('div', 'ak-muted', `${it.label} | ${it.target} | kind=${it.kind} | portable=${it.portable}`))));
      if (rExp) {
        const isRk = rExp.seal_mode === 'rk1_emergency_kit';
        const ce = mkCard(`${isRk ? 'Live Vault RK1-Sealed AOSVLTBK1' : 'Live Vault Prod-Argon2id AOSVLTBK1'} (${rExp.backup_bytes} B, ${rExp.exported_count} live entries)`,
          isRk && rExp.rk1_kit ? el('div', 'ak-secret', rExp.rk1_kit) : el('div', 'ak-muted', `KDF: ${rExp.kdf || 'Argon2id(19456 KiB, t=2, p=1)'} | Sealed strictly inside Worker`));
        if (rExp.backup_hex && typeof Blob !== 'undefined' && typeof URL !== 'undefined') {
          const dlRow = el('div', 'ak-btn-row');
          dlRow.appendChild(mkBtn('ak-btn ak-btn-teal', 'Download .aosvltbk1', () => {
            if (vault.locked) return;
            const bytes = hexToBytes(rExp.backup_hex);
            if (bytes) triggerDownload(bytes, 'application/octet-stream', 'alienkey_backup.aosvltbk1');
          }));
          if (isRk && typeof rExp.rk1_kit === 'string' && rExp.rk1_kit.startsWith('AOSVLT-RK1-')) {
            dlRow.appendChild(mkBtn('ak-btn ak-btn-ghost', 'Download RK1 Kit', () => {
              if (!vault.locked) triggerDownload(`ALIENKEY EMERGENCY RECOVERY KIT (KEEP OFFLINE)\nRK1: ${rExp.rk1_kit}\nBackup Size: ${rExp.backup_bytes} B\nFormat: AOSVLTBK1 (AES-256-GCM-SIV + RK1-256bit)\n`, 'text/plain', 'alienkey_recovery_kit.txt');
            }));
          }
          ce.appendChild(dlRow);
        }
        sec.appendChild(ce);
      }
      if (rWaSsh) sec.appendChild(mkCard('WebAuthn V18 create()+get() & Blind SSH Agent (Root 15)',
        el('div', 'ak-muted', `create A=0x${Number(rWaSsh.webauthn_create_a_flags).toString(16)} B=0x${Number(rWaSsh.webauthn_create_b_flags).toString(16)} | get sc=${rWaSsh.webauthn_get_sc} | uv_rep=${rWaSsh.webauthn_uv_replay_blocked}`),
        el('div', 'ak-muted', `SSH ${rWaSsh.ssh_alg} ${rWaSsh.ssh_fp} | ver=${rWaSsh.ssh_verified} | rep_blk=${rWaSsh.ssh_replay_blocked} | agt_blk=${rWaSsh.ssh_agent_blocked}`)));
      if (r1) sec.appendChild(mkCard('1. AOSVLT-RK1 & Encrypted AOSVLTBK1 (auto-clears 30s)', el('div', 'ak-secret', r1.rk1_kit),
        el('div', 'ak-muted', `typo=${r1.typo_blocked} | CSV+TOTP=${r1.imported_count} | CAT-OS blk=${r1.cat_os_blocked} | tamper=${r1.tamper_blocked}`)));
      if (r2) sec.appendChild(mkCard('2. COSE HW Unlock + AOSVLT2 + UV=1 Passkey (synthetic)',
        el('div', 'ak-muted', `HW sc=${r2.hw_sc_after} | AOSVLT2=${r2.aosvlt2_bytes} B | flags=0x${Number(r2.passkey_flags).toString(16).padStart(2, '0')} | replay=${r2.uv_copy_replay_blocked}`)));
      if (r3) sec.appendChild(mkCard('3. 2-Device AOSVLTSYNC1 + Hostile Dumb Relay',
        el('div', 'ak-muted', `0-pt=${r3.relay_zero_plaintext} | rej=${r3.hostile_rejected_a}/${r3.hostile_rejected_b} | conv=${r3.converged} | rev=${r3.x25519_revoke_blocked}`)));
      if (r4) sec.appendChild(mkCard('4. v2.1 PQ Hybrid (0-Import vaultd_pq.wasm: ML-KEM-768 + ML-DSA-65)',
        el('div', 'ak-muted', `ek=${r4.mlkem768_ek_bytes} B | pk=${r4.mldsa65_pk_bytes} B | ep=${r4.quorum_epoch} min=${r4.min_sync_epoch} | pq_ssh=${r4.pq_ssh_mldsa65_ok} | down=${r4.downgrade_blocked} | df=${r4.data_frame_verified}`)));
      container.appendChild(sec);
    } else {
      container.appendChild(mkInp('ak-search-input', searchQuery, 'Search label, user, or target...', (v) => { searchQuery = v; render(); }, { type: 'text' }));
      const bar = add(el('div', 'ak-btn-row'),
        mkBtn('ak-btn ak-btn-violet', showAddForm ? 'Cancel Add' : '+ Add Entry', () => {
          if (showAddForm) addDraft = { label: '', username: '', url: DEMO_SCHEME, secret: '', catId: 3 };
          editId = 0; editDraft = { label: '', username: '', url: '', secret: '' };
          showAddForm = !showAddForm; showRotateForm = false; render();
        }, { id: 'ak-btn-toggle-add' }),
        mkBtn('ak-btn ak-btn-teal', 'Health Audit', () => vault.runHealthAudit(), { id: 'ak-btn-health' }),
        mkBtn('ak-btn ak-btn-ghost', 'Rotate Key', () => {
          addDraft.secret = ''; editId = 0; editDraft = { label: '', username: '', url: '', secret: '' };
          showRotateForm = !showRotateForm; showAddForm = false; render();
        }, { id: 'ak-btn-toggle-rotate' }));
      container.appendChild(bar);
      if (vault.healthReport) {
        const hr = vault.healthReport;
        container.appendChild(el('div', 'ak-muted', `RAM-only Health: total=${hr.total} | weak=${hr.weak} | reused=${hr.reused} | legacy_totp=${hr.legacyTotp}`));
      }
      if (showAddForm) {
        const iSec = mkInp('ak-add-secret', addDraft.secret, 'Password / Secret', (v) => { addDraft.secret = v; }, { type: 'password', autocomplete: 'new-password' });
        const aRow = add(el('div', 'ak-btn-row'),
          mkBtn('ak-btn ak-btn-ghost', 'Generate 24-ch', async () => {
            const cl = vault.lockEpoch, ca = vault.authEpoch, gr = await vault.generatePassword(24);
            if (!vault.locked && vault.lockEpoch === cl && vault.authEpoch === ca && showAddForm && gr?.ok && gr.password) { addDraft.secret = gr.password; iSec.value = gr.password; }
          }, { id: 'ak-btn-gen-pw' }),
          mkBtn('ak-btn ak-btn-violet', 'Save Entry', async () => { if ((await vault.addEntry(addDraft))?.ok) { resetFormSecrets(); render(); } }, { id: 'ak-btn-save-entry' }));
        container.appendChild(add(el('div', 'ak-card'),
          el('div', 'ak-card-title', 'Add Credential (Persists Atomically to ' + vault.storageBackend + ')'),
          mkInp('ak-add-label', addDraft.label, 'Label (e.g. Stripe Prod)', (v) => { addDraft.label = v; }),
          mkInp('ak-add-user', addDraft.username, 'Username / email', (v) => { addDraft.username = v; }),
          mkInp('ak-add-url', addDraft.url, DEMO_SCHEME + 'example.com', (v) => { addDraft.url = v; }),
          iSec, aRow));
      }
      if (showRotateForm) {
        const iOld = mkInp('ak-rot-old', '', 'Current passphrase', null, { type: 'password', autocomplete: 'off' });
        const iNew = mkInp('ak-rot-new', '', 'New passphrase (>= 8 chars)', null, { type: 'password', autocomplete: 'new-password' });
        container.appendChild(add(el('div', 'ak-card'), el('div', 'ak-card-title', 'Rotate Master Passphrase (Argon2id VMK Re-Wrap)'), iOld, iNew,
          mkBtn('ak-btn ak-btn-violet', 'Rotate & Persist', async () => {
            const o = iOld.value, n = iNew.value; iOld.value = ''; iNew.value = '';
            if ((await vault.rotatePassphrase(o, n))?.ok) { showRotateForm = false; render(); }
          }, { id: 'ak-btn-do-rotate' })));
      }

      const list = el('div', 'ak-list');
      const q = searchQuery.trim().toLowerCase();
      for (const e of vault.entries) {
        if (vault.activeTab !== 'ALL' && e.cat_tag !== vault.activeTab) continue;
        if (q && !`${e.label || ''} ${e.username || ''} ${e.target || ''}`.toLowerCase().includes(q)) continue;
        const c = el('div', 'ak-entry'), top = add(el('div', 'ak-entry-top'),
          el('span', `ak-cat ak-cat-${CAT_CLASSES[e.cat_tag] || 'unk'}`, e.cat_tag || 'UNK'), el('span', 'ak-entry-lbl', e.label || ''));
        add(c, top, el('div', 'ak-muted', `${e.username || '(system)'} | ${e.target}${e.path || ''}`));
        const rev = vault.revealedMap.get(e.id);
        if (rev) c.appendChild(el('div', 'ak-secret', rev.kind === 10 ? `TOTP: ${rev.value} (${rev.remSec}s)` : `Secret: ${rev.value} (<=30s)`));
        const br = el('div', 'ak-btn-row');
        if (e.cat !== 1 && e.kind !== 9) br.appendChild(mkBtn('ak-btn ak-btn-ghost', e.kind === 10 ? 'Show TOTP' : 'Reveal 30s', () => vault.revealOrTotp(e.id, 19), { data: { akReveal: e.id } }));
        if (e.delegable) br.appendChild(mkBtn('ak-btn ak-btn-violet', 'Delegate Blind', () => vault.openBlindConsent(e.id), { data: { akDelegate: e.id } }));
        else br.appendChild(el('span', 'ak-muted', 'OS-only (non-delegable)'));
        if (e.cat !== 1 && e.kind !== 9) br.appendChild(mkBtn('ak-btn ak-btn-ghost', editId === e.id ? 'Cancel Edit' : 'Edit', () => {
          if (editId === e.id) { editId = 0; editDraft = { label: '', username: '', url: '', secret: '' }; }
          else { editId = e.id; editDraft = { label: e.label || '', username: e.username || '', url: `${e.target || ''}${e.path || ''}`, secret: '' }; }
          render();
        }, { data: { akEdit: e.id } }));
        if (e.cat !== 1) br.appendChild(mkBtn('ak-btn ak-btn-danger', 'Delete', () => vault.deleteEntry(e.id), { data: { akDelete: e.id } }));
        c.appendChild(br);
        if (editId === e.id) {
          const ec = add(el('div', 'ak-card'),
            mkInp('ak-edit-label', editDraft.label, null, (v) => { editDraft.label = v; }),
            mkInp('ak-edit-user', editDraft.username, null, (v) => { editDraft.username = v; }),
            mkInp('ak-edit-url', editDraft.url, null, (v) => { editDraft.url = v; }));
          const eRow = el('div', 'ak-btn-row');
          if (e.kind === 10) ec.appendChild(el('div', 'ak-muted', 'TOTP seed is immutable; edit label, username, or URL only.'));
          else {
            const eSec = mkInp('ak-edit-secret', editDraft.secret, 'New secret (leave blank to keep current)', (v) => { editDraft.secret = v; }, { type: 'password', autocomplete: 'new-password' });
            ec.appendChild(eSec);
            eRow.appendChild(mkBtn('ak-btn ak-btn-ghost', 'Gen 24-ch', async () => {
              const cl = vault.lockEpoch, ca = vault.authEpoch, ceid = e.id, gr = await vault.generatePassword(24);
              if (!vault.locked && vault.lockEpoch === cl && vault.authEpoch === ca && editId === ceid && gr?.ok && gr.password) { editDraft.secret = gr.password; eSec.value = gr.password; }
            }));
          }
          eRow.appendChild(mkBtn('ak-btn ak-btn-violet', 'Save Changes', async () => {
            const tid = e.id, snap = { label: editDraft.label, username: editDraft.username, url: editDraft.url, secret: e.kind === 10 ? '' : editDraft.secret };
            try { if ((await vault.editEntry(tid, snap))?.ok && editId === tid) { editId = 0; editDraft = { label: '', username: '', url: '', secret: '' }; render(); } }
            finally { snap.secret = ''; }
          }, { id: 'ak-btn-save-edit' }));
          ec.appendChild(eRow); c.appendChild(ec);
        }
        list.appendChild(c);
      }
      container.appendChild(list);
    }

    const aud = el('div', 'ak-audit');
    aud.appendChild(el('div', 'ak-audit-hdr', `Audit Trail (${vault.auditHead ? `chain:${vault.auditHead.slice(0, 12)}.. | ` : ''}0 secrets logged)`));
    for (const a of vault.audit.slice(0, 6)) aud.appendChild(el('div', 'ak-audit-row', `[${a.ts}] ${a.tag}: ${a.detail}`));
    container.appendChild(aud);

    if (vault.consentModal) {
      const m = vault.consentModal, ov = el('div', 'ak-consent-overlay'), cRow = el('div', 'ak-btn-row');
      ov.id = 'ak-consent-modal';
      const remMs = Math.max(0, ARM_DELAY_MS - (monoNowMs() - m.openedMonoMs));
      cRow.appendChild(mkBtn('ak-btn ak-btn-teal', remMs > 0 ? `Arming (${Math.ceil(remMs)}ms)...` : 'Allow Once', () => vault.decideBlindConsent(1, 1), { id: 'ak-consent-allow-once', disabled: remMs > 0 }));
      if (!m.passkeyOnlyOnce) cRow.appendChild(mkBtn('ak-btn ak-btn-violet', 'Allow 15m (3x)', () => vault.decideBlindConsent(1, 2), { id: 'ak-consent-allow-15m', disabled: remMs > 0 }));
      cRow.appendChild(mkBtn('ak-btn ak-btn-danger', 'Deny', () => vault.decideBlindConsent(2, 1), { id: 'ak-consent-deny' }));
      ov.appendChild(add(el('div', 'ak-consent-box'), el('div', 'ak-consent-hdr', 'TCB Blind Auth Consent (dom=14)'),
        el('div', 'ak-consent-row', `Agent: ${m.agentName} | Target: ${m.entry.target}${m.entry.path || ''}`),
        el('div', 'ak-consent-row', `Credential: ${m.entry.label} | Mode: BLIND ONLY (0 secret bytes to agent)`), cRow));
      container.appendChild(ov);
      if (remMs > 0) armTimer = setTimeout(() => { armTimer = null; render(); }, remMs + 15);
    }
  };

  vault.onChange = render;
  render();
  return () => { if (armTimer) { clearTimeout(armTimer); armTimer = null; } resetFormSecrets(); if (vault.onChange === render) vault.onChange = null; };
}
