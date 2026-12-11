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
      hdrCard.appendChild(el('div', 'ak-card-title', 'AlienKey v2 Lab (Lazy 0-Import vaultd_v2.wasm)'));
      hdrCard.appendChild(el('div', 'ak-muted', vault.v2VerifiedCid
        ? `SHA-256 verified: ${vault.v2VerifiedCid.slice(0, 16)}... (0 imports)`
        : 'Not loaded yet (0 cold boot fetches). Click below to lazy-load & verify SHA-256.'));
      const bRow = el('div', 'ak-btn-row');
      for (const [dk, dlbl] of [['rk1', 'RK1 + Backup'], ['hw_uv1', 'HW + UV=1 (0x05)'], ['sync_relay', '2-Dev E2E Sync']]) {
        const b = el('button', 'ak-btn ak-btn-violet', dlbl);
        b.type = 'button'; b.dataset.akV2 = dk;
        trustedClick(b, () => vault.runV2Lab(dk));
        bRow.appendChild(b);
      }
      const bAll = el('button', 'ak-btn ak-btn-teal', 'Run All v2');
      bAll.type = 'button'; bAll.id = 'ak-btn-v2-all';
      trustedClick(bAll, async () => {
        for (const dk of ['rk1', 'hw_uv1', 'sync_relay']) {
          if (vault.locked) break;
          const res = await vault.runV2Lab(dk);
          if (!res || !res.ok || vault.locked) break;
        }
      });
      bRow.appendChild(bAll);
      hdrCard.appendChild(bRow);
      sec.appendChild(hdrCard);
      const r1 = vault.v2Results.rk1;
      if (r1) {
        const c1 = el('div', 'ak-entry');
        c1.appendChild(el('div', 'ak-entry-top', '1. AOSVLT-RK1 & Encrypted AOSVLTBK1 Backup'));
        c1.appendChild(el('div', 'ak-secret', r1.rk1_kit));
        c1.appendChild(el('div', 'ak-muted', `1-char typo caught=${r1.typo_blocked} | CSV+TOTP imported=${r1.imported_count} (delegable=0=${r1.delegable_zero}) | CAT-OS blocked=${r1.cat_os_blocked} | tamper blocked=${r1.tamper_blocked} | backup=${r1.backup_bytes} B`));
        sec.appendChild(c1);
      }
      const r2 = vault.v2Results.hw_uv1;
      if (r2) {
        const c2 = el('div', 'ak-entry');
        c2.appendChild(el('div', 'ak-entry-top', '2. COSE HW Unlock + AOSVLT2 + UV=1 Passkey'));
        c2.appendChild(el('div', 'ak-muted', `HW sign_count=${r2.hw_sc_after} | AOSVLT2=${r2.aosvlt2_bytes} B (header_tag=${r2.header_tag_verified}) | Passkey flags=0x${Number(r2.passkey_flags).toString(16).padStart(2, '0')} (UP=1|UV=1) | sc=${r2.passkey_sign_count} | UV copy replay blocked=${r2.uv_copy_replay_blocked}`));
        sec.appendChild(c2);
      }
      const r3 = vault.v2Results.sync_relay;
      if (r3) {
        const c3 = el('div', 'ak-entry');
        c3.appendChild(el('div', 'ak-entry-top', '3. 2-Device AOSVLTSYNC1 + Hostile Dumb Relay'));
        c3.appendChild(el('div', 'ak-muted', `0-plaintext wire=${r3.relay_zero_plaintext} | hostile rejected=${r3.hostile_rejected_a}/${r3.hostile_rejected_b} | converged=${r3.converged} (${r3.digest_prefix}) | X25519 revoke=${r3.x25519_revoke_blocked}`));
        sec.appendChild(c3);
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
