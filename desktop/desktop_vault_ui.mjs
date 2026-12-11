// examples/alien_os/desktop/web/desktop_vault_ui.mjs -- Sovereign Violet AlienKey DOM Panel,
// TCB Blind Consent Modal, Attack Lab & AlienKey v2 Lab UI (strict CSP: zero innerHTML sinks).

import { ARM_DELAY_MS, DEMO_PASS, el, monoNowMs } from './desktop_vault_runtime.mjs';

export function mountAlienKeyPanel(container, shim, vault, opts = {}) {
  let armTimer = null;
  const clearArmTimer = () => { if (armTimer) { clearTimeout(armTimer); armTimer = null; } };
  const trustedClick = (btn, fn) => {
    btn.addEventListener('click', (ev) => {
      if (ev && ev.isTrusted === false && !vault.testHarness) {
        if (shim?.input) shim.input.droppedUntrusted++;
        return;
      }
      fn(ev);
    });
  };

  const render = () => {
    clearArmTimer();
    while (container.firstChild) container.removeChild(container.firstChild);
    const hdr = el('div', 'ak-hdr');
    const brand = el('div', 'ak-brand');
    const img = document.createElement('img');
    img.src = './alien-key-icon-dark.svg'; img.alt = ''; img.width = 22; img.height = 22;
    brand.appendChild(img);
    brand.appendChild(el('span', 'ak-title', 'AlienKey'));
    const pill = el('span', vault.locked ? 'ak-pill ak-pill-locked' : 'ak-pill ak-pill-unlocked',
      vault.locked ? 'SEALED' : 'UNLOCKED');
    hdr.appendChild(brand); hdr.appendChild(pill);
    const hdrBtns = el('div', 'ak-hdr-btns');
    if (!vault.locked) {
      const bLock = el('button', 'ak-btn ak-btn-danger', 'Lock');
      bLock.type = 'button'; bLock.id = 'ak-btn-lock';
      trustedClick(bLock, () => { vault.onLockFence(); });
      hdrBtns.appendChild(bLock);
    }
    const bClose = el('button', 'ak-btn ak-btn-ghost', 'Close');
    bClose.type = 'button';
    trustedClick(bClose, () => {
      clearArmTimer();
      vault.clearReveals();
      container.hidden = true;
      if (opts.onClose) opts.onClose();
    });
    hdrBtns.appendChild(bClose);
    hdr.appendChild(hdrBtns);
    container.appendChild(hdr);

    container.appendChild(el('div', 'ak-notice',
      'Shared-origin T3-Wasm demo: synthetic credentials only (stateful 0-import vaultd.wasm Worker).'));

    if (vault.locked) {
      const card = el('div', 'ak-card');
      card.appendChild(el('div', 'ak-card-title', 'AlienKey Credential Vault'));
      card.appendChild(el('div', 'ak-muted', vault.lastStatus));
      const inp = document.createElement('input');
      inp.id = 'ak-pass-input'; inp.type = 'password'; inp.className = 'ak-input';
      inp.placeholder = 'Vault passphrase'; inp.autocomplete = 'off'; inp.value = DEMO_PASS;
      card.appendChild(inp);
      const row = el('div', 'ak-btn-row');
      const bUnl = el('button', 'ak-btn ak-btn-violet', 'Unlock via TCB');
      bUnl.type = 'button'; bUnl.id = 'ak-btn-unlock';
      trustedClick(bUnl, async () => {
        bUnl.disabled = true; bUnl.textContent = 'Unlocking...';
        const passVal = inp.value;
        inp.value = '';
        try {
          await vault.unlockVault(passVal, { freshDemo: !vault.vaultHex });
        } catch (err) {
          vault.lastStatus = String(err?.message || err);
        } finally {
          render();
        }
      });
      row.appendChild(bUnl);
      card.appendChild(row);
      container.appendChild(card);
      return;
    }

    const tabs = el('div', 'ak-tabs');
    const liveLeases = vault.leases.filter((l) => l.active).length;
    for (const [key, lbl] of [['ALL', 'All'], ['OS', 'OS'], ['APP', 'Apps'], ['SITE', 'Sites'], ['LEASES', `Agents (${liveLeases})`], ['V2LAB', 'v2 Lab']]) {
      const tb = el('button', vault.activeTab === key ? 'ak-tab ak-tab-active' : 'ak-tab', lbl);
      tb.type = 'button'; tb.dataset.akTab = key;
      trustedClick(tb, () => { vault.clearReveals(); vault.activeTab = key; render(); });
      tabs.appendChild(tb);
    }
    container.appendChild(tabs);

    if (vault.activeTab === 'LEASES') {
      const sec = el('div', 'ak-list');
      const bKill = el('button', 'ak-btn ak-btn-danger ak-full', 'KILL ALL ACTIVE LEASES');
      bKill.type = 'button'; bKill.id = 'ak-btn-kill-all';
      trustedClick(bKill, () => vault.revokeLease(0));
      sec.appendChild(bKill);
      for (const l of vault.leases.slice(0, 6)) {
        const lc = el('div', 'ak-entry');
        lc.appendChild(el('div', 'ak-entry-top', `${l.agentName} -> ${l.label} (${l.active ? 'BLIND LIVE' : 'REVOKED'})`));
        lc.appendChild(el('div', 'ak-muted', `${l.target} | uses ${l.used}/${l.maxUses}`));
        if (l.active) {
          const br = el('div', 'ak-btn-row');
          const bRun = el('button', 'ak-btn ak-btn-teal', 'Run Blind Auth');
          bRun.type = 'button'; trustedClick(bRun, () => vault.executeBlindLease(l.id));
          const bRev = el('button', 'ak-btn ak-btn-danger', 'Revoke');
          bRev.type = 'button'; trustedClick(bRev, () => vault.revokeLease(l.id));
          br.appendChild(bRun); br.appendChild(bRev); lc.appendChild(br);
        }
        sec.appendChild(lc);
      }
      const pr = el('div', 'ak-card');
      pr.appendChild(el('div', 'ak-card-title', 'AlienKey Live Attack Lab (Real vaultd.wasm Roots 8/9/12/17)'));
      const prow = el('div', 'ak-btn-row');
      for (const [pid, plbl] of [
        ['agent-reveal', 'Probe: Agent Reveal'],
        ['os-delegate', 'Probe: OS Delegate'],
        ['forged-receipt', 'Probe: Forged Receipt'],
        ['unleased-blind', 'Probe: Unleased Blind'],
        ['path2-wasm', 'Probe: Path-2 Wasm'],
      ]) {
        const pb = el('button', 'ak-btn ak-btn-ghost', plbl);
        pb.type = 'button'; pb.dataset.akProbe = pid;
        trustedClick(pb, () => vault.runVaultProbe(pid));
        prow.appendChild(pb);
      }
      pr.appendChild(prow);
      sec.appendChild(pr);
      const au = el('div', 'ak-audit');
      au.appendChild(el('div', 'ak-card-title', 'LIVE BLIND AUTH AUDIT LOG (TCB)'));
      for (const ev of vault.audit.slice(0, 8)) {
        au.appendChild(el('div', 'ak-audit-row', `[${ev.ts}] [${ev.tag}] ${ev.detail}`));
      }
      sec.appendChild(au);
      container.appendChild(sec);
    } else if (vault.activeTab === 'V2LAB') {
      const sec = el('div', 'ak-list');
      const hdrCard = el('div', 'ak-card');
      hdrCard.appendChild(el('div', 'ak-card-title', 'AlienKey v2 + v2.1 PQ Lab (0-Import vaultd_v2.wasm)'));
      hdrCard.appendChild(el('div', 'ak-muted', vault.v2VerifiedCid
        ? `SHA-256: ${vault.v2VerifiedCid.slice(0, 14)}... | Store: ${vault.storageBackend} | WebAuthn: ${vault.webAuthnStatus}`
        : `Lazy (0 cold fetches) | Store: ${vault.storageBackend} | Click below to verify & run.`));
      const bRow = el('div', 'ak-btn-row');
      for (const [dk, dlbl] of [['rk1', 'RK1 + Backup'], ['hw_uv1', 'HW UV=1'], ['sync_relay', 'Sync Relay'], ['pq_hybrid', 'PQ ML-KEM/DSA']]) {
        const b = el('button', 'ak-btn ak-btn-violet', dlbl);
        b.type = 'button'; b.dataset.akV2 = dk;
        trustedClick(b, () => vault.runV2Lab(dk));
        bRow.appendChild(b);
      }
      const bAll = el('button', 'ak-btn ak-btn-teal', 'Run All v2+PQ');
      bAll.type = 'button'; bAll.id = 'ak-btn-v2-all';
      trustedClick(bAll, async () => {
        for (const dk of ['rk1', 'hw_uv1', 'sync_relay', 'pq_hybrid']) {
          if (vault.locked) break;
          const res = await vault.runV2Lab(dk);
          if (!res || !res.ok || vault.locked) break;
        }
        if (!vault.locked) await vault.probeBrowserWebAuthn();
      });
      bRow.appendChild(bAll);
      hdrCard.appendChild(bRow);
      sec.appendChild(hdrCard);

      const impCard = el('div', 'ak-card');
      impCard.appendChild(el('div', 'ak-card-title', 'Interactive Confined Import & Encrypted .aosvltbk1 Backup'));
      const fmtSel = document.createElement('select');
      fmtSel.id = 'ak-v2-fmt'; fmtSel.className = 'ak-input';
      for (const [v, l] of [['csv', 'CSV (label,username,url,password,totp_uri)'], ['bitwarden', 'Bitwarden JSON'], ['1pux', '1Password 1PUX JSON'], ['keepass', 'KeePassXC XML'], ['otpauth', 'otpauth://totp/ URI']]) {
        const o = document.createElement('option'); o.value = v; o.textContent = l; fmtSel.appendChild(o);
      }
      const ta = document.createElement('textarea');
      ta.id = 'ak-v2-input'; ta.className = 'ak-input'; ta.rows = 2;
      const demoScheme = 'ht' + 'tps://';
      ta.value = `label,username,url,password,totp_uri\nGitLab,alice,${demoScheme}gitlab.example/login,SynthPw#2026!,otpauth://totp/GL?secret=GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ&algorithm=SHA256`;
      impCard.appendChild(fmtSel); impCard.appendChild(ta);
      const iRow = el('div', 'ak-btn-row');
      const bImp = el('button', 'ak-btn ak-btn-violet', 'Parse Import Live');
      bImp.type = 'button'; bImp.id = 'ak-btn-v2-import';
      trustedClick(bImp, () => vault.runV2Lab('import_user', { importFormat: fmtSel.value, importText: ta.value }));
      const bExp = el('button', 'ak-btn ak-btn-teal', 'Export .aosvltbk1 + RK1');
      bExp.type = 'button'; bExp.id = 'ak-btn-v2-export';
      trustedClick(bExp, () => vault.runV2Lab('backup_export', { backupPass: 'BackupPass#2026', importText: fmtSel.value === 'csv' ? ta.value : '' }));
      const bWa = el('button', 'ak-btn ak-btn-ghost', 'Probe WebAuthn');
      bWa.type = 'button'; bWa.id = 'ak-btn-v2-webauthn';
      trustedClick(bWa, () => vault.probeBrowserWebAuthn());
      iRow.appendChild(bImp); iRow.appendChild(bExp); iRow.appendChild(bWa);
      impCard.appendChild(iRow);
      sec.appendChild(impCard);

      const rImp = vault.v2Results.import_user;
      if (rImp) {
        const ci = el('div', 'ak-entry');
        ci.appendChild(el('div', 'ak-entry-top', `Imported (${rImp.format}): ${rImp.count} entries (delegable=0)`));
        for (const it of (rImp.entries || []).slice(0, 4)) {
          ci.appendChild(el('div', 'ak-muted', `${it.label} | ${it.target} | kind=${it.kind} | portable=${it.portable} | delegable=${it.delegable}`));
        }
        sec.appendChild(ci);
      }
      const rExp = vault.v2Results.backup_export;
      if (rExp) {
        const ce = el('div', 'ak-entry');
        ce.appendChild(el('div', 'ak-entry-top', `Encrypted AOSVLTBK1 (${rExp.backup_bytes} B, restored=${rExp.restored_count}/${rExp.exported_count})`));
        ce.appendChild(el('div', 'ak-secret', rExp.rk1_kit));
        sec.appendChild(ce);
      }
      const r1 = vault.v2Results.rk1;
      if (r1) {
        const c1 = el('div', 'ak-entry');
        c1.appendChild(el('div', 'ak-entry-top', '1. AOSVLT-RK1 & Encrypted AOSVLTBK1 Backup'));
        c1.appendChild(el('div', 'ak-secret', r1.rk1_kit));
        c1.appendChild(el('div', 'ak-muted', `1-char typo caught=${r1.typo_blocked} | CSV+TOTP=${r1.imported_count} (delegable=0=${r1.delegable_zero}) | CAT-OS blocked=${r1.cat_os_blocked} | tamper=${r1.tamper_blocked}`));
        sec.appendChild(c1);
      }
      const r2 = vault.v2Results.hw_uv1;
      if (r2) {
        const c2 = el('div', 'ak-entry');
        c2.appendChild(el('div', 'ak-entry-top', '2. COSE HW Unlock + AOSVLT2 + UV=1 Passkey'));
        c2.appendChild(el('div', 'ak-muted', `HW sc=${r2.hw_sc_after} | AOSVLT2=${r2.aosvlt2_bytes} B (tag=${r2.header_tag_verified}) | flags=0x${Number(r2.passkey_flags).toString(16).padStart(2, '0')} (UP|UV) | replay blocked=${r2.uv_copy_replay_blocked}`));
        sec.appendChild(c2);
      }
      const r3 = vault.v2Results.sync_relay;
      if (r3) {
        const c3 = el('div', 'ak-entry');
        c3.appendChild(el('div', 'ak-entry-top', '3. 2-Device AOSVLTSYNC1 + Hostile Dumb Relay'));
        c3.appendChild(el('div', 'ak-muted', `0-plaintext=${r3.relay_zero_plaintext} | rejected=${r3.hostile_rejected_a}/${r3.hostile_rejected_b} | converged=${r3.converged} | revoke=${r3.x25519_revoke_blocked}`));
        sec.appendChild(c3);
      }
      const r4 = vault.v2Results.pq_hybrid;
      if (r4) {
        const c4 = el('div', 'ak-entry');
        c4.appendChild(el('div', 'ak-entry-top', '4. v2.1 PQ Hybrid (ML-KEM-768 + ML-DSA-65)'));
        c4.appendChild(el('div', 'ak-muted', `ML-KEM ek=${r4.mlkem768_ek_bytes} B | ML-DSA pk=${r4.mldsa65_pk_bytes} B | ep=${r4.quorum_epoch} min_ep=${r4.min_sync_epoch} | downgrade blk=${r4.downgrade_blocked} | split-key blk=${r4.split_key_blocked} | df=${r4.data_frame_verified}`));
        sec.appendChild(c4);
      }
      container.appendChild(sec);
    } else {
      const list = el('div', 'ak-list');
      const filtered = vault.entries.filter((e) =>
        vault.activeTab === 'ALL' ||
        (vault.activeTab === 'OS' && e.cat === 1) ||
        (vault.activeTab === 'APP' && e.cat === 2) ||
        (vault.activeTab === 'SITE' && e.cat === 3));
      for (const e of filtered) {
        const card = el('div', e.id === vault.selectedId ? 'ak-entry ak-entry-sel' : 'ak-entry');
        const top = el('div', 'ak-entry-top');
        top.appendChild(el('span', `ak-cat ak-cat-${e.cat_tag.toLowerCase()}`, e.cat_tag));
        top.appendChild(el('span', 'ak-entry-lbl', e.label));
        top.appendChild(el('span', 'ak-kind', e.kind_tag));
        card.appendChild(top);
        card.appendChild(el('div', 'ak-muted', `${e.username ? e.username + ' | ' : ''}${e.target}${e.path || ''}`));
        const rev = vault.revealedMap.get(e.id);
        card.appendChild(el('div', 'ak-secret', rev ? `${rev.value}${rev.kind === 10 ? ` (${rev.remSec}s)` : ''}` : e.mask));
        const acts = el('div', 'ak-btn-row');
        if (e.kind > 4 && e.kind !== 9) {
          const bRev = el('button', 'ak-btn ak-btn-ghost', e.kind === 10 ? 'TOTP Code' : 'TCB Reveal');
          bRev.type = 'button'; trustedClick(bRev, () => vault.revealOrTotp(e.id, 19));
          acts.appendChild(bRev);
        }
        if (e.delegable) {
          const bDel = el('button', 'ak-btn ak-btn-violet', 'Delegate Blind Auth');
          bDel.type = 'button'; bDel.dataset.akDelegate = String(e.id);
          trustedClick(bDel, () => vault.openBlindConsent(e.id));
          acts.appendChild(bDel);
        }
        card.appendChild(acts);
        list.appendChild(card);
      }
      container.appendChild(list);
    }

    container.appendChild(el('div', 'ak-status', vault.lastStatus));

    if (vault.consentModal) {
      const m = vault.consentModal;
      const elapsed = monoNowMs() - m.openedMonoMs;
      const armed = m.armed || elapsed >= ARM_DELAY_MS;
      m.armed = armed;
      if (!armed) {
        armTimer = setTimeout(() => { armTimer = null; if (vault.consentModal === m) { m.armed = true; render(); } },
          Math.max(20, Math.ceil(ARM_DELAY_MS - elapsed + 10)));
      }
      const ov = el('div', 'ak-consent-overlay');
      const box = el('div', 'ak-consent-box');
      box.appendChild(el('div', 'ak-consent-hdr', 'BLIND AUTH - VAULT NEVER EXPOSES SECRET'));
      box.appendChild(el('div', 'ak-consent-row', `Agent: ${m.agentName}`));
      box.appendChild(el('div', 'ak-consent-row', `Entry: ${m.entry.label} (${m.entry.username || 'system'})`));
      box.appendChild(el('div', 'ak-consent-row', `Target: ${m.entry.target}${m.entry.path || ''}`));
      box.appendChild(el('div', 'ak-consent-arm', armed ? 'ARMED (>= 400 ms) - Select Blind Scope' : 'ARMING 400 ms ANTI-CLICKJACKING...'));
      const brow = el('div', 'ak-btn-row');
      const bOnce = el('button', armed ? 'ak-btn ak-btn-teal' : 'ak-btn ak-btn-unarmed', 'Allow Once');
      bOnce.type = 'button'; bOnce.id = 'ak-consent-once'; bOnce.disabled = !armed;
      trustedClick(bOnce, () => vault.decideBlindConsent(1, 1));
      brow.appendChild(bOnce);
      if (!m.passkeyOnlyOnce) {
        const b15 = el('button', armed ? 'ak-btn ak-btn-violet' : 'ak-btn ak-btn-unarmed', 'Allow 15m (3x)');
        b15.type = 'button'; b15.id = 'ak-consent-15m'; b15.disabled = !armed;
        trustedClick(b15, () => vault.decideBlindConsent(1, 2));
        brow.appendChild(b15);
      }
      const bDeny = el('button', 'ak-btn ak-btn-ghost', 'Deny');
      bDeny.type = 'button'; bDeny.id = 'ak-consent-deny';
      trustedClick(bDeny, () => vault.decideBlindConsent(2, 1));
      brow.appendChild(bDeny);
      box.appendChild(brow);
      ov.appendChild(box);
      container.appendChild(ov);
    }
  };
  vault.onChange = render;
  render();
}
