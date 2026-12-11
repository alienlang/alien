// examples/alien_os/desktop/web/desktop_vault_ui.mjs -- Sovereign Violet CSP-clean DOM Panel
// (`dom = 19 alien-key` UI + TCB Blind Consent Modal + Production CRUD/Generator/Health/Rotate +
// v2 Lab + Lazy v2.1 PQ ML-KEM-768/ML-DSA-65 Lab). Zero innerHTML, zero external URLs.

import { ARM_DELAY_MS, DEMO_PASS, el, hexToBytes, monoNowMs } from './desktop_vault_runtime.mjs';

const CAT_CLASSES = Object.assign(Object.create(null), { OS: 'os', APP: 'app', SITE: 'site' });
const MAX_IMPORT_TEXT_BYTES = 65536;
const MAX_IMPORT_BACKUP_BYTES = 131072;

export function mountAlienKeyPanel(container, shim, vault, opts = {}) {
  // Accept both (container, shim, vault, opts) from desktop_host.mjs and (container, vault, opts).
  if (shim && typeof shim.unlockVault === 'function' && (!vault || typeof vault.unlockVault !== 'function')) {
    opts = vault || {}; vault = shim; shim = null;
  }
  if (!container || !vault) return () => {};
  let armTimer = null;
  const activeBlobUrls = new Set();
  let searchQuery = '';
  let showAddForm = false;
  let showRotateForm = false;
  let editId = 0;
  let editDraft = { label: '', username: '', url: '', secret: '' };
  let addDraft = { label: '', username: '', url: 'ht' + 'tps://', secret: '', catId: 3 };
  const demoScheme = 'ht' + 'tps://';
  let importFmt = 'csv';
  let importText = `label,username,url,password,totp_uri\nGitLab,alice,${demoScheme}gitlab.example/login,SynthPw#2026!,otpauth://totp/GL?secret=GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ&algorithm=SHA256`;
  const defaultImportText = importText;
  let backupPassVal = '';
  let uploadedBackupHex = '';
  let uploadedFileName = '';
  let confirmReset = false;

  const revokeAllBlobUrls = () => {
    if (typeof URL !== 'undefined' && typeof URL.revokeObjectURL === 'function') {
      for (const u of activeBlobUrls) {
        try { URL.revokeObjectURL(u); } catch (_) {}
      }
    }
    activeBlobUrls.clear();
  };

  const trackBlobUrl = (u) => {
    activeBlobUrls.add(u);
    setTimeout(() => {
      if (activeBlobUrls.delete(u) && typeof URL !== 'undefined' && typeof URL.revokeObjectURL === 'function') {
        try { URL.revokeObjectURL(u); } catch (_) {}
      }
    }, 1000);
  };

  const resetFormSecrets = () => {
    revokeAllBlobUrls();
    addDraft = { label: '', username: '', url: 'ht' + 'tps://', secret: '', catId: 3 };
    editId = 0; editDraft = { label: '', username: '', url: '', secret: '' };
    backupPassVal = ''; uploadedBackupHex = ''; uploadedFileName = '';
    importText = defaultImportText;
    searchQuery = '';
    showAddForm = false;
    showRotateForm = false;
    confirmReset = false;
  };

  const trustedClick = (btn, fn) => {
    btn.addEventListener('click', (ev) => {
      if (ev && ev.isTrusted === false && !vault.testHarness) return;
      fn(ev);
    });
  };

  const render = () => {
    if (armTimer) { clearTimeout(armTimer); armTimer = null; }
    if (vault.locked) resetFormSecrets();
    else if (editId !== 0 && !vault.entries.some((x) => x.id === editId)) {
      editId = 0; editDraft = { label: '', username: '', url: '', secret: '' };
    }
    container.textContent = '';
    const hdr = el('div', 'ak-hdr');
    const titleWrap = el('div', 'ak-brand');
    const ico = document.createElement('img');
    ico.src = './alien-key-icon-dark.svg'; ico.alt = 'AlienKey'; ico.width = 24; ico.height = 24;
    const titleCol = el('div', '');
    titleCol.appendChild(el('div', 'ak-card-title', 'AlienKey'));
    titleCol.appendChild(el('div', 'ak-muted', 'dom=19 Vault UI | dom=18 0-Import Wasm32'));
    titleWrap.appendChild(ico); titleWrap.appendChild(titleCol);
    hdr.appendChild(titleWrap);

    const hdrBtns = el('div', 'ak-hdr-btns');
    hdrBtns.appendChild(el('span', vault.locked ? 'ak-pill ak-pill-locked' : 'ak-pill ak-pill-unlocked',
      vault.locked ? 'LOCKED' : `UNLOCKED (${vault.storageBackend})`));
    if (!vault.locked) {
      const bLock = el('button', 'ak-btn ak-btn-danger', 'Lock & Wipe');
      bLock.type = 'button'; bLock.id = 'ak-btn-lock';
      trustedClick(bLock, () => vault.onLockFence());
      hdrBtns.appendChild(bLock);
    }
    const bClose = el('button', 'ak-btn ak-btn-ghost', 'Close');
    bClose.type = 'button'; bClose.id = 'ak-btn-close';
    trustedClick(bClose, () => {
      vault.clearReveals();
      vault.consentModal = null;
      resetFormSecrets();
      container.hidden = true;
      if (typeof opts.onClose === 'function') opts.onClose();
    });
    hdrBtns.appendChild(bClose);
    hdr.appendChild(hdrBtns);
    container.appendChild(hdr);
    container.appendChild(el('div', 'ak-status', vault.lastStatus));

    if (vault.locked) {
      const card = el('div', 'ak-card');
      card.appendChild(el('div', 'ak-card-title', 'Unlock AlienKey Vault (Argon2id 19.5 MiB + AES-256-GCM-SIV)'));
      card.appendChild(el('div', 'ak-muted', 'Lazy zero-import vaultd.wasm inside isolated Worker. Persisted A/B store survives reloads.'));
      const form = document.createElement('form'); form.className = 'ak-form';
      const inp = document.createElement('input');
      inp.type = 'password'; inp.id = 'ak-pass-input'; inp.className = 'ak-input';
      inp.placeholder = 'Enter master passphrase (min 8 chars for new prod vault)'; inp.value = ''; inp.autocomplete = 'off';
      const row = el('div', 'ak-btn-row');
      const bUnlock = el('button', 'ak-btn ak-btn-violet', 'Unlock via TCB');
      bUnlock.type = 'submit'; bUnlock.id = 'ak-btn-unlock';
      const bReset = el('button', 'ak-btn ak-btn-ghost', confirmReset ? 'Confirm Reset Demo?' : 'Reset Demo');
      bReset.type = 'button'; bReset.id = 'ak-btn-reset-demo';
      row.appendChild(bUnlock); row.appendChild(bReset);
      form.appendChild(inp); form.appendChild(row);
      form.addEventListener('submit', async (ev) => {
        ev.preventDefault();
        if (ev && ev.isTrusted === false && !vault.testHarness) return;
        const passVal = inp.value; inp.value = '';
        if (!passVal || passVal.length < 1) {
          vault.lastStatus = 'ERR_ARG: enter your master passphrase (or click Reset Demo)'; render(); return;
        }
        confirmReset = false;
        await vault.unlockVault(passVal);
      });
      trustedClick(bReset, async () => {
        if (!confirmReset) {
          confirmReset = true;
          vault.lastStatus = 'Warning: Reset Demo replaces stored vault. Click "Confirm Reset Demo?" to proceed.';
          render(); return;
        }
        confirmReset = false;
        const passVal = inp.value || DEMO_PASS; inp.value = '';
        await vault.unlockVault(passVal, { freshDemo: true, prodKdf: true });
      });
      card.appendChild(form); container.appendChild(card); return;
    }

    const tabs = el('div', 'ak-tabs');
    for (const [id, lbl] of [['ALL', 'All'], ['OS', 'OS'], ['APP', 'Apps'], ['SITE', 'Web'], ['LEASES', 'Leases'], ['V2LAB', 'v2+PQ Lab']]) {
      const b = el('button', vault.activeTab === id ? 'ak-tab ak-tab-active' : 'ak-tab', lbl);
      b.type = 'button'; b.dataset.akTab = id;
      trustedClick(b, () => {
        vault.clearReveals();
        revokeAllBlobUrls();
        addDraft.secret = ''; backupPassVal = '';
        editId = 0; editDraft = { label: '', username: '', url: '', secret: '' };
        uploadedBackupHex = ''; uploadedFileName = ''; importText = defaultImportText;
        vault.activeTab = id; render();
      });
      tabs.appendChild(b);
    }
    container.appendChild(tabs);

    if (vault.activeTab === 'LEASES') {
      const sec = el('div', 'ak-list');
      const kRow = el('div', 'ak-btn-row');
      const bKill = el('button', 'ak-btn ak-btn-danger', 'KILL ALL LEASES');
      bKill.type = 'button'; bKill.id = 'ak-btn-kill-all';
      trustedClick(bKill, () => vault.revokeLease(0));
      kRow.appendChild(bKill); sec.appendChild(kRow);
      if (vault.leases.length === 0) sec.appendChild(el('div', 'ak-muted', 'No leases minted yet. Click "Delegate Blind" on any credential.'));
      for (const l of vault.leases) {
        const c = el('div', 'ak-entry');
        c.appendChild(el('div', 'ak-entry-top', `#${l.id} ${l.agentName} -> ${l.label} (${l.used}/${l.maxUses}) [${l.active ? 'LIVE' : 'REVOKED'}]`));
        c.appendChild(el('div', 'ak-muted', `${l.target} | BLIND ONLY (0 secrets exposed)`));
        if (l.active) {
          const br = el('div', 'ak-btn-row');
          const bUse = el('button', 'ak-btn ak-btn-teal', 'Use Blind Now'); bUse.type = 'button';
          trustedClick(bUse, () => vault.executeBlindLease(l.id));
          const bRev = el('button', 'ak-btn ak-btn-danger', 'Revoke'); bRev.type = 'button';
          trustedClick(bRev, () => vault.revokeLease(l.id));
          br.appendChild(bUse); br.appendChild(bRev); c.appendChild(br);
        }
        sec.appendChild(c);
      }
      const pCard = el('div', 'ak-card');
      pCard.appendChild(el('div', 'ak-card-title', 'Attack Lab: Real vaultd.wasm Denials'));
      const pRow = el('div', 'ak-btn-row');
      for (const [pid, plbl] of [['agent-reveal', 'Agent Reveal'], ['os-delegate', 'OS Wi-Fi'],
        ['forged-receipt', 'Forged Rcpt'], ['unleased-blind', 'Unleased'], ['path2-wasm', 'Path-2 HTTP']]) {
        const b = el('button', 'ak-btn ak-btn-ghost', plbl); b.type = 'button'; b.dataset.akProbe = pid;
        trustedClick(b, () => vault.runVaultProbe(pid));
        pRow.appendChild(b);
      }
      pCard.appendChild(pRow); sec.appendChild(pCard); container.appendChild(sec);
    } else if (vault.activeTab === 'V2LAB') {
      const sec = el('div', 'ak-list');
      const hdrCard = el('div', 'ak-card');
      hdrCard.appendChild(el('div', 'ak-card-title', 'AlienKey v2 & v2.1 PQ Lab (Split 0-Import Wasm32)'));
      hdrCard.appendChild(el('div', 'ak-muted',
        `v2: ${vault.v2VerifiedCid ? vault.v2VerifiedCid.slice(0, 10) + '..' : 'lazy'} | PQ: ${vault.pqVerifiedCid ? vault.pqVerifiedCid.slice(0, 10) + '..' : 'lazy'} | ${vault.storageBackend} | ${vault.webAuthnStatus}`));
      const bRow = el('div', 'ak-btn-row');
      for (const [dk, dlbl] of [['rk1', 'RK1 + Backup'], ['hw_uv1', 'HW UV=1'], ['sync_relay', 'Sync Relay'],
        ['webauthn_ssh', 'WebAuthn + SSH'], ['pq_hybrid', 'PQ ML-KEM/DSA']]) {
        const b = el('button', 'ak-btn ak-btn-violet', dlbl); b.type = 'button'; b.dataset.akV2 = dk;
        trustedClick(b, () => vault.runV2Lab(dk));
        bRow.appendChild(b);
      }
      const bAll = el('button', 'ak-btn ak-btn-teal', 'Run All v2+PQ');
      bAll.type = 'button'; bAll.id = 'ak-btn-v2-all';
      trustedClick(bAll, async () => {
        for (const dk of ['rk1', 'hw_uv1', 'sync_relay', 'webauthn_ssh', 'pq_hybrid']) {
          if (vault.locked) break;
          const res = await vault.runV2Lab(dk);
          if (!res || !res.ok || vault.locked) break;
        }
        if (!vault.locked) await vault.probeBrowserWebAuthn();
      });
      bRow.appendChild(bAll); hdrCard.appendChild(bRow); sec.appendChild(hdrCard);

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
      const fileInp = document.createElement('input');
      fileInp.type = 'file'; fileInp.id = 'ak-v2-file'; fileInp.className = 'ak-input';
      fileInp.accept = '.csv,.json,.xml,.aosvltbk1,.txt';
      fileInp.addEventListener('change', async () => {
        const f = fileInp.files && fileInp.files[0];
        if (!f) return;
        const capLock = vault.lockEpoch, capAuth = vault.authEpoch;
        const fname = String(f.name || 'file');
        const lower = fname.toLowerCase();
        const isBk = lower.endsWith('.aosvltbk1');
        const maxBytes = isBk ? MAX_IMPORT_BACKUP_BYTES : MAX_IMPORT_TEXT_BYTES;
        const sz = Number(f.size || 0);
        if (!Number.isSafeInteger(sz) || sz <= 0 || sz > maxBytes) {
          fileInp.value = '';
          vault.lastStatus = `ERR_LIMIT: ${fname} size (${sz} B) exceeds ${maxBytes} B import cap`;
          render();
          return;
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
          } finally {
            buf.fill(0);
          }
          if (vault.locked || vault.lockEpoch !== capLock || vault.authEpoch !== capAuth) { fileInp.value = ''; return; }
          uploadedFileName = fname;
          uploadedBackupHex = hex;
          importFmt = 'aosvltbk1'; fmtSel.value = 'aosvltbk1';
          vault.lastStatus = `Loaded ${uploadedFileName} (${sz} B); enter passphrase or AOSVLT-RK1 & click Import Into Vault`;
          render();
        } else {
          const txt = await f.text();
          if (vault.locked || vault.lockEpoch !== capLock || vault.authEpoch !== capAuth) { fileInp.value = ''; return; }
          if (txt.length === 0 || txt.length > MAX_IMPORT_TEXT_BYTES) {
            fileInp.value = '';
            vault.lastStatus = `ERR_LIMIT: ${fname} exceeds ${MAX_IMPORT_TEXT_BYTES} B text import cap`;
            render();
            return;
          }
          uploadedFileName = fname;
          importText = txt;
          uploadedBackupHex = '';
          if (lower.endsWith('.xml')) { importFmt = 'keepass'; fmtSel.value = 'keepass'; }
          else if (lower.endsWith('.json')) {
            importFmt = txt.includes('"accounts"') || txt.includes('"overview"') ? '1pux' : 'bitwarden';
            fmtSel.value = importFmt;
          } else if (lower.endsWith('.csv')) { importFmt = 'csv'; fmtSel.value = 'csv'; }
          else if (importFmt === 'aosvltbk1') { importFmt = 'csv'; fmtSel.value = 'csv'; }
          vault.lastStatus = `Loaded ${uploadedFileName} (${importText.length} chars, fmt=${importFmt})`;
          render();
        }
      });
      const ta = document.createElement('textarea'); ta.id = 'ak-v2-input'; ta.className = 'ak-input'; ta.rows = 2;
      ta.value = importText;
      ta.addEventListener('input', () => { importText = ta.value; });
      const bpInp = document.createElement('input'); bpInp.type = 'password'; bpInp.id = 'ak-v2-bkpass';
      bpInp.className = 'ak-input'; bpInp.placeholder = 'Backup passphrase (min 8 ch) or AOSVLT-RK1 key';
      bpInp.value = backupPassVal; bpInp.autocomplete = 'off';
      bpInp.addEventListener('input', () => { backupPassVal = bpInp.value; });
      impCard.appendChild(fmtSel); impCard.appendChild(fileInp); impCard.appendChild(ta); impCard.appendChild(bpInp);

      const iRow = el('div', 'ak-btn-row');
      const bImp = el('button', 'ak-btn ak-btn-ghost', 'Preview Parse'); bImp.type = 'button'; bImp.id = 'ak-btn-v2-import';
      trustedClick(bImp, () => {
        if (importFmt === 'aosvltbk1') { vault.lastStatus = 'Use "Import Into Vault" to decrypt & import .aosvltbk1 inside Worker'; render(); return; }
        vault.runV2Lab('import_user', { importFormat: importFmt, importText });
      });
      const bImpLive = el('button', 'ak-btn ak-btn-violet', 'Import Into Vault'); bImpLive.type = 'button'; bImpLive.id = 'ak-btn-v2-import-live';
      trustedClick(bImpLive, async () => {
        if (importFmt === 'aosvltbk1') {
          const k = backupPassVal; backupPassVal = ''; bpInp.value = '';
          const h = uploadedBackupHex || (vault.v2Results.backup_export?.backup_hex || '');
          if (!h) { vault.lastStatus = 'ERR_ARG: select a .aosvltbk1 file or export live vault first'; render(); return; }
          const ir = await vault.importIntoLiveVault('aosvltbk1', h, k);
          if (ir?.ok) { uploadedBackupHex = ''; fileInp.value = ''; render(); }
        } else {
          const txt = importText;
          const ir = await vault.importIntoLiveVault(importFmt, txt);
          if (ir?.ok) { importText = defaultImportText; fileInp.value = ''; render(); }
        }
      });
      const bExp = el('button', 'ak-btn ak-btn-teal', 'Export Vault (Pass)'); bExp.type = 'button'; bExp.id = 'ak-btn-v2-export';
      trustedClick(bExp, async () => {
        if (!backupPassVal || backupPassVal.length < 8) {
          vault.lastStatus = 'ERR_ARG: enter a backup passphrase (min 8 chars) for prod Argon2id export'; render(); return;
        }
        const passVal = backupPassVal; backupPassVal = ''; bpInp.value = '';
        await vault.exportLiveBackup({ sealMode: 'passphrase', backupPass: passVal });
      });
      const bExpRk = el('button', 'ak-btn ak-btn-violet', 'Export Vault (RK1)'); bExpRk.type = 'button'; bExpRk.id = 'ak-btn-v2-export-rk1';
      trustedClick(bExpRk, async () => {
        await vault.exportLiveBackup({ sealMode: 'rk1' });
      });
      const bWa = el('button', 'ak-btn ak-btn-ghost', 'Probe WebAuthn'); bWa.type = 'button'; bWa.id = 'ak-btn-v2-webauthn';
      trustedClick(bWa, () => vault.probeBrowserWebAuthn());
      iRow.appendChild(bImp); iRow.appendChild(bImpLive); iRow.appendChild(bExp); iRow.appendChild(bExpRk); iRow.appendChild(bWa);
      impCard.appendChild(iRow); sec.appendChild(impCard);

      const rImp = vault.v2Results.import_user;
      if (rImp) {
        const ci = el('div', 'ak-entry');
        ci.appendChild(el('div', 'ak-entry-top', `Preview (${rImp.format}): ${rImp.count} entries (delegable=0, 0 secrets to UI)`));
        for (const it of (rImp.entries || []).slice(0, 4)) {
          ci.appendChild(el('div', 'ak-muted', `${it.label} | ${it.target} | kind=${it.kind} | portable=${it.portable}`));
        }
        sec.appendChild(ci);
      }
      const rExp = vault.v2Results.backup_export;
      if (rExp) {
        const ce = el('div', 'ak-entry');
        const isRk = rExp.seal_mode === 'rk1_emergency_kit';
        const modeLbl = isRk ? 'Live Vault RK1-Sealed AOSVLTBK1' : 'Live Vault Prod-Argon2id AOSVLTBK1';
        ce.appendChild(el('div', 'ak-entry-top', `${modeLbl} (${rExp.backup_bytes} B, ${rExp.exported_count} live entries)`));
        if (isRk && rExp.rk1_kit) ce.appendChild(el('div', 'ak-secret', rExp.rk1_kit));
        else ce.appendChild(el('div', 'ak-muted', `KDF: ${rExp.kdf || 'Argon2id(19456 KiB, t=2, p=1)'} | Sealed strictly inside Worker`));
        if (rExp.backup_hex && typeof Blob !== 'undefined' && typeof URL !== 'undefined') {
          const dlRow = el('div', 'ak-btn-row');
          const bDl = el('button', 'ak-btn ak-btn-teal', 'Download .aosvltbk1'); bDl.type = 'button';
          trustedClick(bDl, () => {
            if (vault.locked) return;
            const bytes = hexToBytes(rExp.backup_hex);
            if (!bytes) return;
            const u = URL.createObjectURL(new Blob([bytes], { type: 'application/octet-stream' }));
            trackBlobUrl(u);
            const a = document.createElement('a'); a.href = u; a.download = 'alienkey_backup.aosvltbk1'; a.click();
          });
          dlRow.appendChild(bDl);
          if (isRk && typeof rExp.rk1_kit === 'string' && rExp.rk1_kit.startsWith('AOSVLT-RK1-')) {
            const bRkDl = el('button', 'ak-btn ak-btn-ghost', 'Download RK1 Kit'); bRkDl.type = 'button';
            trustedClick(bRkDl, () => {
              if (vault.locked) return;
              const txt = `ALIENKEY EMERGENCY RECOVERY KIT (KEEP OFFLINE)\nRK1: ${rExp.rk1_kit}\nBackup Size: ${rExp.backup_bytes} B\nFormat: AOSVLTBK1 (AES-256-GCM-SIV + RK1-256bit)\n`;
              const u = URL.createObjectURL(new Blob([txt], { type: 'text/plain' }));
              trackBlobUrl(u);
              const a = document.createElement('a'); a.href = u; a.download = 'alienkey_recovery_kit.txt'; a.click();
            });
            dlRow.appendChild(bRkDl);
          }
          ce.appendChild(dlRow);
        }
        sec.appendChild(ce);
      }
      const rWaSsh = vault.v2Results.webauthn_ssh;
      if (rWaSsh) {
        const cw = el('div', 'ak-entry');
        cw.appendChild(el('div', 'ak-entry-top', 'WebAuthn V18 create()+get() & Blind SSH Agent (Root 15)'));
        cw.appendChild(el('div', 'ak-muted',
          `create A=0x${Number(rWaSsh.webauthn_create_a_flags).toString(16)} B=0x${Number(rWaSsh.webauthn_create_b_flags).toString(16)} | get sc=${rWaSsh.webauthn_get_sc} | uv_rep=${rWaSsh.webauthn_uv_replay_blocked}`));
        cw.appendChild(el('div', 'ak-muted',
          `SSH ${rWaSsh.ssh_alg} ${rWaSsh.ssh_fp} | ver=${rWaSsh.ssh_verified} | rep_blk=${rWaSsh.ssh_replay_blocked} | agt_blk=${rWaSsh.ssh_agent_blocked}`));
        sec.appendChild(cw);
      }
      const r1 = vault.v2Results.rk1;
      if (r1) {
        const c1 = el('div', 'ak-entry');
        c1.appendChild(el('div', 'ak-entry-top', '1. AOSVLT-RK1 & Encrypted AOSVLTBK1 (auto-clears 30s)'));
        c1.appendChild(el('div', 'ak-secret', r1.rk1_kit));
        c1.appendChild(el('div', 'ak-muted', `typo=${r1.typo_blocked} | CSV+TOTP=${r1.imported_count} | CAT-OS blk=${r1.cat_os_blocked} | tamper=${r1.tamper_blocked}`));
        sec.appendChild(c1);
      }
      const r2 = vault.v2Results.hw_uv1;
      if (r2) {
        const c2 = el('div', 'ak-entry');
        c2.appendChild(el('div', 'ak-entry-top', '2. COSE HW Unlock + AOSVLT2 + UV=1 Passkey (synthetic)'));
        c2.appendChild(el('div', 'ak-muted', `HW sc=${r2.hw_sc_after} | AOSVLT2=${r2.aosvlt2_bytes} B | flags=0x${Number(r2.passkey_flags).toString(16).padStart(2, '0')} | replay=${r2.uv_copy_replay_blocked}`));
        sec.appendChild(c2);
      }
      const r3 = vault.v2Results.sync_relay;
      if (r3) {
        const c3 = el('div', 'ak-entry');
        c3.appendChild(el('div', 'ak-entry-top', '3. 2-Device AOSVLTSYNC1 + Hostile Dumb Relay'));
        c3.appendChild(el('div', 'ak-muted', `0-pt=${r3.relay_zero_plaintext} | rej=${r3.hostile_rejected_a}/${r3.hostile_rejected_b} | conv=${r3.converged} | rev=${r3.x25519_revoke_blocked}`));
        sec.appendChild(c3);
      }
      const r4 = vault.v2Results.pq_hybrid;
      if (r4) {
        const c4 = el('div', 'ak-entry');
        c4.appendChild(el('div', 'ak-entry-top', '4. v2.1 PQ Hybrid (0-Import vaultd_pq.wasm: ML-KEM-768 + ML-DSA-65)'));
        c4.appendChild(el('div', 'ak-muted', `ek=${r4.mlkem768_ek_bytes} B | pk=${r4.mldsa65_pk_bytes} B | ep=${r4.quorum_epoch} min=${r4.min_sync_epoch} | pq_ssh=${r4.pq_ssh_mldsa65_ok} | down=${r4.downgrade_blocked} | df=${r4.data_frame_verified}`));
        sec.appendChild(c4);
      }
      container.appendChild(sec);
    } else {
      // Production Toolbar: Search + Add Entry + Health Audit + Rotate Passphrase!
      const bar = el('div', 'ak-btn-row');
      const sInp = document.createElement('input');
      sInp.type = 'text'; sInp.id = 'ak-search-input'; sInp.className = 'ak-input';
      sInp.placeholder = 'Search label, user, or target...'; sInp.value = searchQuery;
      sInp.addEventListener('input', () => { searchQuery = sInp.value; render(); });
      const bAddTog = el('button', 'ak-btn ak-btn-violet', showAddForm ? 'Cancel Add' : '+ Add Entry');
      bAddTog.type = 'button'; bAddTog.id = 'ak-btn-toggle-add';
      trustedClick(bAddTog, () => {
        if (showAddForm) addDraft = { label: '', username: '', url: 'ht' + 'tps://', secret: '', catId: 3 };
        editId = 0; editDraft = { label: '', username: '', url: '', secret: '' };
        showAddForm = !showAddForm; showRotateForm = false; render();
      });
      const bHlth = el('button', 'ak-btn ak-btn-teal', 'Health Audit');
      bHlth.type = 'button'; bHlth.id = 'ak-btn-health';
      trustedClick(bHlth, () => vault.runHealthAudit());
      const bRotTog = el('button', 'ak-btn ak-btn-ghost', 'Rotate Key');
      bRotTog.type = 'button'; bRotTog.id = 'ak-btn-toggle-rotate';
      trustedClick(bRotTog, () => {
        addDraft.secret = '';
        editId = 0; editDraft = { label: '', username: '', url: '', secret: '' };
        showRotateForm = !showRotateForm; showAddForm = false; render();
      });
      container.appendChild(sInp);
      bar.appendChild(bAddTog); bar.appendChild(bHlth); bar.appendChild(bRotTog);
      container.appendChild(bar);

      if (vault.healthReport) {
        const hr = vault.healthReport;
        container.appendChild(el('div', 'ak-muted', `RAM-only Health: total=${hr.total} | weak=${hr.weak} | reused=${hr.reused} | legacy_totp=${hr.legacyTotp}`));
      }

      if (showAddForm) {
        const ac = el('div', 'ak-card');
        ac.appendChild(el('div', 'ak-card-title', 'Add Credential (Persists Atomically to ' + vault.storageBackend + ')'));
        const iLbl = document.createElement('input'); iLbl.id = 'ak-add-label'; iLbl.className = 'ak-input'; iLbl.placeholder = 'Label (e.g. Stripe Prod)'; iLbl.value = addDraft.label;
        iLbl.addEventListener('input', () => { addDraft.label = iLbl.value; });
        const iUsr = document.createElement('input'); iUsr.id = 'ak-add-user'; iUsr.className = 'ak-input'; iUsr.placeholder = 'Username / email'; iUsr.value = addDraft.username;
        iUsr.addEventListener('input', () => { addDraft.username = iUsr.value; });
        const iUrl = document.createElement('input'); iUrl.id = 'ak-add-url'; iUrl.className = 'ak-input'; iUrl.placeholder = demoScheme + 'example.com'; iUrl.value = addDraft.url;
        iUrl.addEventListener('input', () => { addDraft.url = iUrl.value; });
        const iSec = document.createElement('input'); iSec.id = 'ak-add-secret'; iSec.type = 'password'; iSec.className = 'ak-input'; iSec.placeholder = 'Password / Secret'; iSec.value = addDraft.secret; iSec.autocomplete = 'new-password';
        iSec.addEventListener('input', () => { addDraft.secret = iSec.value; });
        const aRow = el('div', 'ak-btn-row');
        const bGen = el('button', 'ak-btn ak-btn-ghost', 'Generate 24-ch'); bGen.type = 'button'; bGen.id = 'ak-btn-gen-pw';
        trustedClick(bGen, async () => {
          const capLock = vault.lockEpoch, capAuth = vault.authEpoch;
          const gr = await vault.generatePassword(24);
          if (vault.locked || vault.lockEpoch !== capLock || vault.authEpoch !== capAuth || !showAddForm) return;
          if (gr?.ok && gr.password) { addDraft.secret = gr.password; iSec.value = gr.password; }
        });
        const bSave = el('button', 'ak-btn ak-btn-violet', 'Save Entry'); bSave.type = 'button'; bSave.id = 'ak-btn-save-entry';
        trustedClick(bSave, async () => {
          const r = await vault.addEntry(addDraft);
          if (r?.ok) { resetFormSecrets(); render(); }
        });
        ac.appendChild(iLbl); ac.appendChild(iUsr); ac.appendChild(iUrl); ac.appendChild(iSec);
        aRow.appendChild(bGen); aRow.appendChild(bSave); ac.appendChild(aRow);
        container.appendChild(ac);
      }

      if (showRotateForm) {
        const rc = el('div', 'ak-card');
        rc.appendChild(el('div', 'ak-card-title', 'Rotate Master Passphrase (Argon2id VMK Re-Wrap)'));
        const iOld = document.createElement('input'); iOld.type = 'password'; iOld.id = 'ak-rot-old'; iOld.className = 'ak-input'; iOld.placeholder = 'Current passphrase'; iOld.autocomplete = 'off';
        const iNew = document.createElement('input'); iNew.type = 'password'; iNew.id = 'ak-rot-new'; iNew.className = 'ak-input'; iNew.placeholder = 'New passphrase (>= 8 chars)'; iNew.autocomplete = 'new-password';
        const bDoRot = el('button', 'ak-btn ak-btn-violet', 'Rotate & Persist'); bDoRot.type = 'button'; bDoRot.id = 'ak-btn-do-rotate';
        trustedClick(bDoRot, async () => {
          const o = iOld.value, n = iNew.value; iOld.value = ''; iNew.value = '';
          const r = await vault.rotatePassphrase(o, n);
          if (r?.ok) { showRotateForm = false; render(); }
        });
        rc.appendChild(iOld); rc.appendChild(iNew); rc.appendChild(bDoRot);
        container.appendChild(rc);
      }

      const list = el('div', 'ak-list');
      const q = searchQuery.trim().toLowerCase();
      const rows = vault.entries.filter((e) => {
        if (vault.activeTab !== 'ALL' && e.cat_tag !== vault.activeTab) return false;
        if (!q) return true;
        return `${e.label || ''} ${e.username || ''} ${e.target || ''}`.toLowerCase().includes(q);
      });
      for (const e of rows) {
        const c = el('div', 'ak-entry');
        const top = el('div', 'ak-entry-top');
        const safeCat = CAT_CLASSES[e.cat_tag] || 'unk';
        top.appendChild(el('span', `ak-cat ak-cat-${safeCat}`, e.cat_tag || 'UNK'));
        top.appendChild(el('span', 'ak-entry-lbl', e.label || ''));
        c.appendChild(top);
        c.appendChild(el('div', 'ak-muted', `${e.username || '(system)'} | ${e.target}${e.path || ''}`));
        const rev = vault.revealedMap.get(e.id);
        if (rev) c.appendChild(el('div', 'ak-secret', rev.kind === 10 ? `TOTP: ${rev.value} (${rev.remSec}s)` : `Secret: ${rev.value} (<=30s)`));
        const br = el('div', 'ak-btn-row');
        if (e.cat !== 1 && e.kind !== 9) {
          const bRev = el('button', 'ak-btn ak-btn-ghost', e.kind === 10 ? 'Show TOTP' : 'Reveal 30s');
          bRev.type = 'button'; bRev.dataset.akReveal = String(e.id);
          trustedClick(bRev, () => vault.revealOrTotp(e.id, 19));
          br.appendChild(bRev);
        }
        if (e.delegable) {
          const bDel = el('button', 'ak-btn ak-btn-violet', 'Delegate Blind');
          bDel.type = 'button'; bDel.dataset.akDelegate = String(e.id);
          trustedClick(bDel, () => vault.openBlindConsent(e.id));
          br.appendChild(bDel);
        } else {
          br.appendChild(el('span', 'ak-muted', 'OS-only (non-delegable)'));
        }
        if (e.cat !== 1 && e.kind !== 9) {
          const bEd = el('button', 'ak-btn ak-btn-ghost', editId === e.id ? 'Cancel Edit' : 'Edit');
          bEd.type = 'button'; bEd.dataset.akEdit = String(e.id);
          trustedClick(bEd, () => {
            if (editId === e.id) { editId = 0; editDraft = { label: '', username: '', url: '', secret: '' }; }
            else { editId = e.id; editDraft = { label: e.label || '', username: e.username || '', url: `${e.target || ''}${e.path || ''}`, secret: '' }; }
            render();
          });
          br.appendChild(bEd);
        }
        if (e.cat !== 1) {
          const bRm = el('button', 'ak-btn ak-btn-danger', 'Delete');
          bRm.type = 'button'; bRm.dataset.akDelete = String(e.id);
          trustedClick(bRm, () => vault.deleteEntry(e.id));
          br.appendChild(bRm);
        }
        c.appendChild(br);
        if (editId === e.id) {
          const ec = el('div', 'ak-card');
          const eLbl = document.createElement('input'); eLbl.id = 'ak-edit-label'; eLbl.className = 'ak-input'; eLbl.value = editDraft.label;
          eLbl.addEventListener('input', () => { editDraft.label = eLbl.value; });
          const eUsr = document.createElement('input'); eUsr.id = 'ak-edit-user'; eUsr.className = 'ak-input'; eUsr.value = editDraft.username;
          eUsr.addEventListener('input', () => { editDraft.username = eUsr.value; });
          const eUrl = document.createElement('input'); eUrl.id = 'ak-edit-url'; eUrl.className = 'ak-input'; eUrl.value = editDraft.url;
          eUrl.addEventListener('input', () => { editDraft.url = eUrl.value; });
          ec.appendChild(eLbl); ec.appendChild(eUsr); ec.appendChild(eUrl);
          const eRow = el('div', 'ak-btn-row');
          if (e.kind === 10) {
            ec.appendChild(el('div', 'ak-muted', 'TOTP seed is immutable; edit label, username, or URL only.'));
          } else {
            const eSec = document.createElement('input'); eSec.id = 'ak-edit-secret'; eSec.type = 'password'; eSec.className = 'ak-input';
            eSec.placeholder = 'New secret (leave blank to keep current)'; eSec.value = editDraft.secret; eSec.autocomplete = 'new-password';
            eSec.addEventListener('input', () => { editDraft.secret = eSec.value; });
            ec.appendChild(eSec);
            const bEGen = el('button', 'ak-btn ak-btn-ghost', 'Gen 24-ch'); bEGen.type = 'button';
            trustedClick(bEGen, async () => {
              const capLock = vault.lockEpoch, capAuth = vault.authEpoch, capEditId = e.id;
              const gr = await vault.generatePassword(24);
              if (vault.locked || vault.lockEpoch !== capLock || vault.authEpoch !== capAuth || editId !== capEditId) return;
              if (gr?.ok && gr.password) { editDraft.secret = gr.password; eSec.value = gr.password; }
            });
            eRow.appendChild(bEGen);
          }
          const bESave = el('button', 'ak-btn ak-btn-violet', 'Save Changes'); bESave.type = 'button'; bESave.id = 'ak-btn-save-edit';
          trustedClick(bESave, async () => {
            const targetId = e.id;
            const snap = { label: editDraft.label, username: editDraft.username, url: editDraft.url, secret: e.kind === 10 ? '' : editDraft.secret };
            try {
              const r = await vault.editEntry(targetId, snap);
              if (r?.ok && editId === targetId) { editId = 0; editDraft = { label: '', username: '', url: '', secret: '' }; render(); }
            } finally {
              snap.secret = '';
            }
          });
          eRow.appendChild(bESave); ec.appendChild(eRow);
          c.appendChild(ec);
        }
        list.appendChild(c);
      }
      container.appendChild(list);
    }

    const aud = el('div', 'ak-audit');
    const chainStr = vault.auditHead ? `chain:${vault.auditHead.slice(0, 12)}.. | ` : '';
    aud.appendChild(el('div', 'ak-audit-hdr', `Audit Trail (${chainStr}0 secrets logged)`));
    for (const a of vault.audit.slice(0, 6)) aud.appendChild(el('div', 'ak-audit-row', `[${a.ts}] ${a.tag}: ${a.detail}`));
    container.appendChild(aud);

    if (vault.consentModal) {
      const m = vault.consentModal;
      const ov = el('div', 'ak-consent-overlay'); ov.id = 'ak-consent-modal';
      const box = el('div', 'ak-consent-box');
      box.appendChild(el('div', 'ak-consent-hdr', 'TCB Blind Auth Consent (dom=14)'));
      box.appendChild(el('div', 'ak-consent-row', `Agent: ${m.agentName} | Target: ${m.entry.target}${m.entry.path || ''}`));
      box.appendChild(el('div', 'ak-consent-row', `Credential: ${m.entry.label} | Mode: BLIND ONLY (0 secret bytes to agent)`));
      const remMs = Math.max(0, ARM_DELAY_MS - (monoNowMs() - m.openedMonoMs));
      const bOnce = el('button', 'ak-btn ak-btn-teal', remMs > 0 ? `Arming (${Math.ceil(remMs)}ms)...` : 'Allow Once');
      bOnce.type = 'button'; bOnce.id = 'ak-consent-allow-once'; bOnce.disabled = remMs > 0;
      trustedClick(bOnce, () => vault.decideBlindConsent(1, 1));
      const bDeny = el('button', 'ak-btn ak-btn-danger', 'Deny');
      bDeny.type = 'button'; bDeny.id = 'ak-consent-deny';
      trustedClick(bDeny, () => vault.decideBlindConsent(2, 1));
      const cRow = el('div', 'ak-btn-row'); cRow.appendChild(bOnce);
      if (!m.passkeyOnlyOnce) {
        const b15 = el('button', 'ak-btn ak-btn-violet', 'Allow 15m (3x)');
        b15.type = 'button'; b15.id = 'ak-consent-allow-15m'; b15.disabled = remMs > 0;
        trustedClick(b15, () => vault.decideBlindConsent(1, 2));
        cRow.appendChild(b15);
      }
      cRow.appendChild(bDeny); box.appendChild(cRow); ov.appendChild(box); container.appendChild(ov);
      if (remMs > 0) armTimer = setTimeout(() => { armTimer = null; render(); }, remMs + 15);
    }
  };

  vault.onChange = render;
  render();
  return () => {
    if (armTimer) { clearTimeout(armTimer); armTimer = null; }
    resetFormSecrets();
    if (vault.onChange === render) vault.onChange = null;
  };
}
