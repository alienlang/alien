// tests/web/desktop_vault_e2e_shim.mjs -- Thin Node V8 runner for tests/web/desktop_vault_e2e_test.aln.
import fs from "node:fs";
import path from "node:path";
import crypto from "node:crypto";
import zlib from "node:zlib";
import { pathToFileURL } from "node:url";
import { AlienVaultBridge } from "../../examples/alien_os/desktop/web/desktop_vault_bridge.mjs";
import { DesktopHostShim, WasmDesktopKernel } from "../../examples/alien_os/desktop/web/desktop_host.mjs";
import { mountAlienKeyPanel } from "../../examples/alien_os/desktop/web/desktop_vault_ui.mjs";

const DIST = process.argv[2];
const manifest = JSON.parse(fs.readFileSync(path.join(DIST, "desktop_manifest.json"), "utf8"));
const readBuf = (f) => fs.readFileSync(path.join(DIST, f));
const v1Buf = readBuf("vaultd.wasm"), v2Buf = readBuf("vaultd_v2.wasm"), pqBuf = readBuf("vaultd_pq.wasm"), kBuf = readBuf("alien_os_desktop.wasm"), akBuf = readBuf("alien_key.wasm");
const toAb = (b) => b.buffer.slice(b.byteOffset, b.byteOffset + b.byteLength);
const gz9 = (b) => zlib.gzipSync(b, { level: 9 }).length;
const mkFetch = (ov = {}) => async (u) => {
  const s = String(u);
  if (ov.onFetch) await ov.onFetch(s);
  const b = s === "./vaultd_v2.wasm" ? (ov.v2 || v2Buf)
    : s === "./vaultd_pq.wasm" ? (ov.pq || pqBuf)
    : s === "./vaultd.wasm" ? (ov.v1 || v1Buf) : null;
  if (!b) return { ok: false, status: 404, arrayBuffer: async () => new ArrayBuffer(0) };
  return { ok: true, status: 200, arrayBuffer: async () => toAb(b) };
};
const tryAsync = async (fn) => { try { return { ok: true, val: await fn() }; } catch (e) { return { ok: false, err: String(e?.message || e) }; } };
const mkEl = (tag) => {
  let tc = "";
  return {
    tagName: tag.toUpperCase(), id: "", className: "", value: "", type: "", placeholder: "", autocomplete: "", accept: "",
    disabled: false, hidden: false, dataset: {}, children: [], listeners: new Map(), files: [],
    get textContent() { return tc; }, set textContent(v) { tc = String(v ?? ""); this.children = []; },
    appendChild(c) { this.children.push(c); return c; }, addEventListener(e, f) { this.listeners.set(e, f); },
    click() { const f = this.listeners.get("click"); if (f) return f({ isTrusted: true }); },
    findById(w) { if (this.id === w) return this; for (const c of this.children) { const r = c.findById?.(w); if (r) return r; } return null; },
    findByData(k, v) { if (this.dataset?.[k] === v) return this; for (const c of this.children) { const r = c.findByData?.(k, v); if (r) return r; } return null; },
    collectText() {
      const out = [];
      const visit = (n) => { out.push(n.textContent); for (const c of n.children) visit(c); };
      visit(this);
      return out.join("\n");
    },
  };
};
const withMockLS = async (fn) => {
  const store = new Map(), prev = globalThis.localStorage;
  globalThis.localStorage = { getItem: (k) => (store.has(k) ? store.get(k) : null), setItem: (k, v) => store.set(k, String(v)), removeItem: (k) => store.delete(k) };
  try { return await fn(store); } finally { globalThis.localStorage = prev; }
};

const ops = {
  async t2() {
    const kern = new WasmDesktopKernel(new WebAssembly.Instance(new WebAssembly.Module(kBuf), {}));
    const shim = new DesktopHostShim(kern, { manifest });
    shim.bootDesktop(1280, 800, 1000);
    const bad = Uint8Array.from(v1Buf); bad[bad.length - 1] ^= 1;
    const bv = new AlienVaultBridge({ manifest, fetchFn: mkFetch({ v1: bad }) });
    return { coldFetches: shim.alienVault.fetchCount, v1Valid: WebAssembly.validate(v1Buf),
      v1Gz9: gz9(v1Buf), v2Gz9: gz9(v2Buf), pqGz9: gz9(pqBuf), kGz9: gz9(kBuf), akGz9: gz9(akBuf),
      tamper: await tryAsync(() => bv.ensureLoaded()) };
  },
  async t3() {
    const v = new AlienVaultBridge({ manifest, fetchFn: mkFetch() });
    const r0 = await v.unlockVault("Prod-Vault-Pass#42", { prodKdf: true, freshDemo: true });
    const f1 = v.fetchCount, hex = v.vaultHex, anc = v.anchorSha256;
    await v.onLockFence(); const locked = v.locked;
    v.vaultHex = hex; v.anchorSha256 = anc;
    const bad = await v.unlockVault("Wrong-Passphrase!", { prodKdf: true });
    const ok2 = await v.unlockVault("Prod-Vault-Pass#42", { prodKdf: true });
    await v.onLockFence();
    return { r0Ok: r0.ok, r0Len: r0.entries?.length || 0, f1, locked, badOk: bad.ok, ok2Ok: ok2.ok, ok2Len: ok2.entries?.length || 0 };
  },
  async t4() {
    const v = new AlienVaultBridge({ manifest, fetchFn: mkFetch() });
    const u = await v.unlockVault("AlienKey-Demo-2026!", { prodKdf: false, freshDemo: true });
    const site = await v.revealOrTotp(3, 19), totp = await v.revealOrTotp(4, 19);
    const ag = await v.revealOrTotp(3, 13), os = await v.revealOrTotp(1, 19), pk = await v.revealOrTotp(6, 19);
    await v.onLockFence();
    return { uOk: u.ok, site, totp, agOk: ag.ok, osOk: os.ok, pkOk: pk.ok };
  },
  async t5() {
    const kern = new WasmDesktopKernel(new WebAssembly.Instance(new WebAssembly.Module(kBuf), {}));
    const shim = new DesktopHostShim(kern, { manifest });
    shim.alienVault = new AlienVaultBridge({ manifest, fetchFn: mkFetch(), testHarness: true });
    shim.bootDesktop(1280, 800, 1000); shim.unlockWithFixture("alien-demo-unlock", 1050);
    const v = shim.alienVault;
    await v.unlockVault("AlienKey-Demo-2026!", { prodKdf: false, freshDemo: true });
    const spType = typeof v.sessionPass;
    const probes = {};
    for (const pid of ["agent-reveal", "os-delegate", "forged-receipt", "unleased-blind", "path2-wasm"]) probes[pid] = (await v.runVaultProbe(pid)).blocked;
    const osDel = v.openBlindConsent(1).ok;
    const m1 = v.openBlindConsent(3).ok, early = (await v.decideBlindConsent(1, 2, { forceElapsedMs: 120 })).ok, deny = (await v.decideBlindConsent(2, 1, { forceElapsedMs: 500 })).ok;
    v.openBlindConsent(3);
    const okForm = await v.decideBlindConsent(1, 2, { forceElapsedMs: 500 });
    const hij = (await v.executeBlindLease(okForm.lease.id, { topFrame: 0 })).ok;
    const mPk = v.openBlindConsent(6), prevAnc = v.anchorSha256 || "";
    const okPk = await v.decideBlindConsent(1, 1, { forceElapsedMs: 500 }), newAnc = v.anchorSha256 || "";
    const pkReplay = (await v.executeBlindLease(okPk.lease.id)).ok;
    const mApi = v.openBlindConsent(5).ok, resApi = await v.decideBlindConsent(1, 1, { forceElapsedMs: 500 });
    shim.triggerSak(1); await new Promise((r) => setTimeout(r, 30));
    const sak = { locked: v.locked, wipeAcked: v.wipeAcked, entries: v.entries.length, activeLeases: v.leases.filter((l) => l.active).length };
    const postLock = (await v.executeBlindLease(okForm.lease.id)).ok;
    const vRoll = new AlienVaultBridge({ manifest, fetchFn: mkFetch() });
    vRoll.vaultHex = v.vaultHex; vRoll.anchorSha256 = "0".repeat(64);
    const badAnc = (await vRoll.unlockVault("AlienKey-Demo-2026!", { prodKdf: false })).ok;
    await vRoll.onLockFence();
    return { spType, probes, osDel, m1, early, deny, okForm, okFormJson: JSON.stringify(okForm), hij, mPkOk: mPk.ok, pkOnlyOnce: mPk.modal?.passkeyOnlyOnce, okPk, prevAnc, newAnc, pkReplay, mApi, resApiOk: resApi.ok, resApiErr: String(resApi.exec?.error || ""), sak, postLock, badAnc };
  },
  async t7() {
    let v2F = 0, pqF = 0;
    const v = new AlienVaultBridge({ manifest, fetchFn: mkFetch({ onFetch: (u) => { if (u.includes("vaultd_v2")) v2F++; if (u.includes("vaultd_pq")) pqF++; } }), bootId: 7 });
    const u7 = (await v.unlockVault("AlienKey-Demo-2026!", { freshDemo: true, prodKdf: false })).ok;
    const f0 = [v2F, pqF];
    const r1 = await v.runV2Lab("rk1"), r2 = await v.runV2Lab("hw_uv1"), r3 = await v.runV2Lab("sync_relay"), pqBefore = pqF;
    const r4 = await v.runV2Lab("pq_hybrid"), pqAfter = pqF;
    const csv = "label,username,url,password,totp_uri\nGitLab,alice,https://gitlab.example/login,Pw#2026!,otpauth://totp/GL?secret=GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ&algorithm=SHA256\n";
    const rImp = await v.runV2Lab("import_user", { importFormat: "csv", importText: csv, includeSecrets: true });
    const rImpSecType = typeof rImp.entries?.[0]?.secret;
    const rImpSecHexType = typeof rImp.entries?.[0]?.secret_hex;
    const rExpEmpty = (await v.runV2Lab("backup_export", { backupPass: "", importText: csv })).ok;
    const rExpShort = (await v.runV2Lab("backup_export", { backupPass: "short", importText: csv })).ok;
    const rExp = await v.runV2Lab("backup_export", { sealMode: "passphrase", backupPass: "UserBkPass#2026", importText: csv });
    const rExpRk = await v.runV2Lab("backup_export", { sealMode: "rk1", importText: csv });
    const v2End = v2F;
    await v.onLockFence();
    const bad = Buffer.from(v2Buf); bad[bad.length - 1] ^= 0xff;
    const vBad = new AlienVaultBridge({ manifest, fetchFn: async () => ({ ok: true, status: 200, arrayBuffer: async () => toAb(bad) }), bootId: 8 });
    return { v2Valid: WebAssembly.validate(v2Buf), pqValid: WebAssembly.validate(pqBuf), u7, f0, r1, r2, r3, pqBefore, r4, pqAfter, rImp, rImpSecType, rImpSecHexType, rExpEmpty, rExpShort, rExp, rExpRk, v2End,
      badV2: await tryAsync(() => vBad.ensureV2Loaded()), badPq: await tryAsync(() => vBad.ensurePqLoaded()) };
  },
  async t8() {
    let concF = 0, relC = null;
    const vC = new AlienVaultBridge({ manifest, fetchFn: async () => { concF++; await new Promise((r) => { relC = r; }); return { ok: true, status: 200, arrayBuffer: async () => toAb(v2Buf) }; }, bootId: 9 });
    const pA = vC.ensureV2Loaded(), pB = vC.ensureV2Loaded();
    await new Promise((r) => setTimeout(r, 10)); relC();
    const [rA, rB] = await Promise.all([pA, pB]);
    let raceF = 0, relV2 = null;
    const vR = new AlienVaultBridge({ manifest, fetchFn: mkFetch({ onFetch: async (u) => { if (u.includes("vaultd_v2")) { raceF++; await new Promise((r) => { relV2 = r; }); } } }), bootId: 10 });
    const u10 = (await vR.unlockVault("AlienKey-Demo-2026!", { freshDemo: true, prodKdf: false })).ok;
    const badKind = await vR.runV2Lab("__proto__"), rfAfterBad = raceF;
    const pRun = vR.runV2Lab("rk1");
    await new Promise((r) => setTimeout(r, 10)); const rfDuring = raceF;
    await vR.onLockFence(); relV2();
    const rCan = await pRun;
    return { concF, cidA: String(rA.cid || ""), cidB: String(rB.cid || ""), u10, badKind, rfAfterBad, rfDuring, rCan, locked: vR.locked, rk1Type: vR.v2Results.rk1 === null ? "null" : typeof vR.v2Results.rk1 };
  },
  async t9() {
    return withMockLS(async (store) => {
      const v1 = new AlienVaultBridge({ manifest, fetchFn: mkFetch(), bootId: 11, testHarness: true });
      const u1 = await v1.unlockVault("InitialPass#1", { prodKdf: false });
      const gpw = await v1.generatePassword(24);
      const added = await v1.addEntry({ catId: 3, label: "Stripe Prod", username: "ops@alien.dev", url: "https://stripe.com", secret: gpw.password });
      const hlth = await v1.runHealthAudit(), delOs = (await v1.deleteEntry(1)).ok;
      const rotBad = (await v1.rotatePassphrase("WrongOldPass", "RotatedPass#2026!")).ok;
      const rotOk = await v1.rotatePassphrase("InitialPass#1", "RotatedPass#2026!");
      const slot0 = store.get("alienkey.vault.slot0.v2") || "", slot1 = store.get("alienkey.vault.slot1.v2") || "";
      await v1.onLockFence();
      const v2 = new AlienVaultBridge({ manifest, fetchFn: mkFetch(), bootId: 12, testHarness: true });
      const oldFail = (await v2.unlockVault("InitialPass#1")).ok, u2 = await v2.unlockVault("RotatedPass#2026!");
      const u2Labels = (u2.entries || []).map((e) => e.label);
      const found = u2.entries.find((e) => e.label === "Stripe Prod");
      const spSec = 'Pass\\Slash"Quote#2026';
      const spAdd = await v2.addEntry({ catId: 3, label: "Quoted Key", username: "ops", url: "https://ml.example", secret: spSec });
      const spRev = await v2.revealOrTotp(spAdd.entryId, 19);
      v2.openBlindConsent(spAdd.entryId); const cmId = v2.consentModal?.entry?.id || 0;
      const spDel = (await v2.deleteEntry(spAdd.entryId)).ok;
      const cmAfterType = v2.consentModal === null ? "null" : typeof v2.consentModal;
      const delOk = await v2.deleteEntry(found.id), delLabels = (delOk.entries || []).map((e) => e.label);
      const origSet = globalThis.localStorage.setItem;
      globalThis.localStorage.setItem = () => { throw new Error("QuotaExceededError"); };
      let failAdd, unc, locked, postUnc;
      try {
        failAdd = (await v2.addEntry({ catId: 3, label: "OOM Entry", username: "u", url: "https://oom.example", secret: "Secret#123456" })).ok;
        unc = v2.storeUncertain; locked = v2.locked; postUnc = (await v2.revealOrTotp(3, 19)).ok;
      } finally { globalThis.localStorage.setItem = origSet; }
      const vP = new AlienVaultBridge({ manifest, fetchFn: mkFetch(), bootId: 13, testHarness: true });
      store.clear();
      const uProd = (await vP.unlockVault("Prod-Rotate-Pass#1", { prodKdf: true, freshDemo: true })).ok;
      const dgRes = await vP.rotatePassphrase("Prod-Rotate-Pass#1", "Prod-Rotate-Pass#2", { prodKdf: false });
      await vP.onLockFence();
      const vE = new AlienVaultBridge({ manifest, fetchFn: mkFetch(), bootId: 14, testHarness: true });
      await vE.unlockVault("Prod-Rotate-Pass#1", { prodKdf: true });
      const ep0 = vE.authEpoch; vE.setAuthEpoch(ep0 + 1); const ep1 = vE.authEpoch, epLock = vE.locked;
      vE.setAuthEpoch(ep0); const ep2 = vE.authEpoch; await vE.onLockFence();
      return { u1Ok: u1.ok, u1Gen: u1.vaultGen, gpwOk: gpw.ok, gpwLen: gpw.password?.length, addOk: added.ok, addGen: added.vaultGen,
        hlthOk: hlth.ok, hlthTot: hlth.total, delOs, rotBad, rotOk: rotOk.ok, rotProd: rotOk.prodKdf, rotAh: rotOk.auditHead || "", slot0, slot1,
        oldFail, u2Ok: u2.ok, u2Labels, spAddOk: spAdd.ok, spAddId: spAdd.entryId, spRevOk: spRev.ok, spRevVal: String(spRev.value || ""),
        cmId, spDel, cmAfterType, delOk: delOk.ok, delLabels, failAdd, unc, locked, postUnc,
        uProd, dgOk: dgRes.ok, dgErr: String(dgRes.error || ""), ep0, ep1, epLock, ep2 };
    });
  },
  async t10() {
    return withMockLS(async () => {
      const v = new AlienVaultBridge({ manifest, fetchFn: mkFetch(), bootId: 20, testHarness: true });
      const u0 = await v.unlockVault("R2EditPass#2026", { freshDemo: true });
      const addR = await v.addEntry({ catId: 3, label: "Linear App", username: "dev@alien.dev", url: "https://linear.app", secret: "OldSecret#1" });
      const edR = await v.editEntry(addR.entryId, { label: "Linear Workspace", username: "eng@alien.dev", url: "https://linear.app", secret: "NewSecret#999!" });
      const revEd = await v.revealOrTotp(addR.entryId, 19);
      const edOs = (await v.editEntry(1, { label: "HackWiFi", username: "x", url: "os://wifi/hack", secret: "x" })).ok;
      const edPk = (await v.editEntry(6, { label: "HackPK", username: "x", url: "https://bank.example", secret: "x" })).ok;
      const impCsv = await v.importIntoLiveVault("csv", "label,username,url,password,totp_uri\nFigma,design@alien.dev,https://figma.com,FigmaPass#2026!,\n");
      const expR = await v.runV2Lab("backup_export", { sealMode: "passphrase", backupPass: "BkFilePass#9", importText: "label,username,url,password,totp_uri\nVercel,ops@alien.dev,https://vercel.com,VercelPass#77!,\n" });
      const badBk = (await v.importIntoLiveVault("aosvltbk1", expR.backup_hex, "WrongPass#0")).ok;
      const impBk = await v.importIntoLiveVault("aosvltbk1", expR.backup_hex, "BkFilePass#9");
      const vEnt = impBk.entries?.find((e) => e.label === "Vercel");
      const waSsh = await v.runV2Lab("webauthn_ssh");
      await v.onLockFence();
      const vR = new AlienVaultBridge({ manifest, fetchFn: mkFetch(), bootId: 21, testHarness: true });
      const uR = await vR.unlockVault("R2EditPass#2026");
      const labels = (uR.entries || []).map((e) => e.label);
      await vR.onLockFence();
      return { u0Ok: u0.ok, u0Ah: u0.auditHead || "", addOk: addR.ok, addAh: addR.auditHead || "", edOk: edR.ok, edAh: edR.auditHead || "",
        revEd, edOs, edPk, impCsvOk: impCsv.ok, impCsvCnt: impCsv.importedCount, impCsvLabels: (impCsv.entries || []).map((e) => e.label),
        expOk: expR.ok, badBk, impBkOk: impBk.ok, impBkCnt: impBk.importedCount, vEntLabel: vEnt?.label || "", vDel: vEnt?.delegable, waSsh, uROk: uR.ok, labels };
    });
  },
  async t11() {
    return withMockLS(async (store) => {
      const v = new AlienVaultBridge({ manifest, fetchFn: mkFetch(), bootId: 30, testHarness: true });
      const u0 = await v.unlockVault("RealProdMaster#2026!");
      const noCons = (await v._callWorker("MINT_LEASE", { agentDom: 13, entryId: 3, authMode: 1, scopeTier: 2 }, v.lockEpoch, v.authEpoch, false)).ok;
      const beg = await v._callWorker("BEGIN_CONSENT", { entryId: 3, actMask: 1, agentDom: 13, authMode: 1, maxTier: 1 }, v.lockEpoch, v.authEpoch, false);
      const earlyW = await v._callWorker("MINT_LEASE", { agentDom: 13, entryId: 3, authMode: 1, scopeTier: 1, consentId: beg.consent_id, consentToken: beg.consent_token, _testAdvanceMs: 100 }, v.lockEpoch, v.authEpoch, false);
      const escTier = (await v._callWorker("MINT_LEASE", { agentDom: 13, entryId: 3, authMode: 1, scopeTier: 2, consentId: beg.consent_id, consentToken: beg.consent_token, _testAdvanceMs: 500 }, v.lockEpoch, v.authEpoch, false)).ok;
      const noRev = (await v._callWorker("ISSUE_REVEAL_RECEIPT", { entryId: 3, consentId: 99, consentToken: "0".repeat(64) }, v.lockEpoch, v.authEpoch, false)).ok;
      const addOs = (await v.addEntry({ catId: 1, label: "RogueOS", username: "root", url: "os://wifi/evil", secret: "x" })).ok;
      const edUrl = await v.editEntry(3, { label: "GitLab Demo", username: "alice", url: "https://gitlab.example/login", secret: "" });
      const e3 = edUrl.entries?.find((x) => x.id === 3);
      const edBadUrl = (await v.editEntry(3, { label: "GH Bad", username: "octo", url: "https://evil@gitlab.com/login", secret: "" })).ok;
      const edLongUsr = (await v.editEntry(3, { label: "GH LongUsr", username: "U".repeat(200), url: "https://gitlab.com", secret: "" })).ok;
      const edTotp = (await v.editEntry(4, { label: "GH 2FA", username: "octo", url: "https://github.com", secret: "JBSWY3DPEHPK3PXPJBSWY3DPEHPK3PXP" })).ok;
      const ah0 = v.auditHead || ""; v.openBlindConsent(6);
      const pkRes = (await v.decideBlindConsent(1, 1, { forceElapsedMs: 500 })).ok, ahAfter = v.auditHead || "", snapAh = v.getRedactedSnapshot().auditHead || "";
      const impCh = await v.importIntoLiveVault("csv", "name,url,username,password,totp\nChromeSite,https://chrome.example/login,bob,ChrPass#2026!,otpauth://totp/Chrome?secret=77777777777777777777777777777777&algorithm=SHA256&digits=6&period=30\n");
      const chSite = impCh.entries?.find((x) => x.label === "ChromeSite");
      const totpEnt = impCh.entries?.find((x) => x.kind === 10 && x.target === "https://chrome.example");
      const chDelOk = v.openBlindConsent(chSite.id).ok;
      const revTotp = await v.revealOrTotp(totpEnt.id, 19);
      const directRest = (await v.runV2Lab("backup_restore_file", { backupHex: "00", backupKey: "x" })).ok;
      const liveExpPass = await v.exportLiveBackup({ sealMode: "passphrase", backupPass: "LiveBackup#2026!" });
      const liveExpRk = await v.exportLiveBackup({ sealMode: "rk1" });
      v.openBlindConsent(3); const formL = await v.decideBlindConsent(1, 2, { forceElapsedMs: 500 });
      const [revRace] = await Promise.all([v.revokeLease(formL.lease.id), v.onLockFence()]);
      const uncAfterRace = v.storeUncertain;
      store.clear();
      const vF = new AlienVaultBridge({ manifest, fetchFn: mkFetch(), bootId: 31, testHarness: true });
      const uF = (await vF.unlockVault("FreshRestore#2026!", { freshDemo: true, prodKdf: false })).ok;
      const rFP = await vF.importIntoLiveVault("aosvltbk1", liveExpPass.backup_hex, "LiveBackup#2026!");
      const rFR = await vF.importIntoLiveVault("aosvltbk1", liveExpRk.backup_hex, `  ${liveExpRk.rk1_kit}\n`);
      vF.openBlindConsent(3); const lBef = await vF.decideBlindConsent(1, 2, { forceElapsedMs: 500 });
      const rotRev = (await vF.rotatePassphrase("FreshRestore#2026!", "RotatedRevoke#2026!")).ok;
      const afterRot = (await vF._callWorker("BLIND_EXEC", { leaseId: lBef.lease.id, agentDom: 13, entryId: 3, authMode: 1, topFrame: 1, chalHex: "" }, vF.lockEpoch, vF.authEpoch, false)).ok;
      const prAdd = (await vF.addEntry({ catId: 3, label: "PostRotEntry", username: "u", url: "https://postrot.example", secret: "PostRotSec#42!" })).ok;
      const rkPE = await vF.exportLiveBackup({ sealMode: "passphrase", backupPass: "AOSVLT-RK1-NotAnRk1Pass!" });
      const rkPI = (await vF.importIntoLiveVault("aosvltbk1", rkPE.backup_hex, "AOSVLT-RK1-NotAnRk1Pass!")).ok;
      await vF.onLockFence();
      const vPR = new AlienVaultBridge({ manifest, fetchFn: mkFetch(), bootId: 32, testHarness: true });
      const uPR = await vPR.unlockVault("RotatedRevoke#2026!");
      const prEnt = uPR.entries?.find((x) => x.label === "PostRotEntry");
      const prRev = await vPR.revealOrTotp(prEnt.id, 19);
      const p2p = await vPR.rotatePassphrase("RotatedRevoke#2026!", "ProdToProd#2026!");
      const prevDoc = globalThis.document; globalThis.document = { createElement: mkEl };
      let domRes;
      try {
        const xAdd = await vPR.addEntry({ catId: 3, label: "=CMD|<img src=x onerror=alert(1)>", username: "u", url: "https://xss.example", secret: "XssPass#2026!" });
        const root = mkEl("section"), unmount = mountAlienKeyPanel(root, vPR);
        const rootText = root.collectText();
        root.findByData("akEdit", String(xAdd.entryId)).click();
        const editOpenTag = root.findById("ak-edit-label")?.tagName || "";
        await vPR.deleteEntry(xAdd.entryId);
        const editAfterTag = root.findById("ak-edit-label")?.tagName || "";
        root.findByData("akTab", "V2LAB").click();
        const fInp = root.findById("ak-v2-file");
        let readCalled = false;
        fInp.files = [{ name: "huge.csv", size: 10 * 1024 * 1024, text: async () => { readCalled = true; return ""; } }];
        await fInp.listeners.get("change")();
        const dosStat = vPR.lastStatus;
        let relF = null;
        fInp.files = [{ name: "secrets.csv", size: 120, text: () => new Promise((r) => { relF = () => r("label,username,url,password,totp_uri\nLeak,u,https://leak.example,TopSecret#99,\n"); }) }];
        const pF = fInp.listeners.get("change")();
        await vPR.onLockFence(); relF(); await pF;
        domRes = { xAddOk: xAdd.ok, rootText, editOpenTag, editAfterTag, readCalled, dosStat, lockAfter: vPR.locked, lateStat: vPR.lastStatus };
        unmount();
      } finally { globalThis.document = prevDoc; }
      await vPR.onLockFence();
      return { u0Ok: u0.ok, u0Prod: u0.prodKdf, noCons, begOk: beg.ok, earlyOk: earlyW.ok, earlyErr: String(earlyW.error || ""), escTier, noRev,
        addOs, edUrlOk: edUrl.ok, e3Tgt: e3?.target, e3Path: e3?.path, edBadUrl, edLongUsr, edTotp, pkRes, ah0, ahAfter, snapAh,
        impChOk: impCh.ok, impChCnt: impCh.importedCount, chPath: chSite?.path, totpDel: totpEnt?.delegable, chDelOk, revTotp,
        directRest, liveExpPass, liveExpRk, formLOk: formL.ok, revRaceOk: revRace.ok, uncAfterRace, uF,
        rFPOk: rFP.ok, rFPLabels: (rFP.entries || []).map((x) => x.label), rFROk: rFR.ok, rFRCnt: rFR.importedCount,
        lBefOk: lBef.ok, rotRev, afterRot, prAdd, rkPEOk: rkPE.ok, rkPI, uPROk: uPR.ok, prLabel: prEnt?.label || "", prRev, p2pOk: p2p.ok, p2pProd: p2p.prodKdf, domRes };
    });
  },
  async t12() {
    const v1Bytes = new Uint8Array(v1Buf), v2Bytes = new Uint8Array(v2Buf);
    const v2Cid = crypto.createHash("sha256").update(v2Bytes).digest("hex");
    const prevSelf = globalThis.self, fakeSelf = { onmessage: null };
    globalThis.self = fakeSelf;
    const { port1, port2 } = new MessageChannel();
    try {
      await import(pathToFileURL(path.join(DIST, "desktop_vault_worker.mjs")).href + `?w=${Date.now()}`);
      const onMsgType = typeof fakeSelf.onmessage;
      const pending = new Map(); let seq = 1;
      port1.onmessage = (ev) => {
        const m = ev.data;
        if (m && m.type) { const fn = pending.get("init"); pending.delete("init"); fn?.(m); return; }
        const fn = pending.get(m.reqId); if (fn) { pending.delete(m.reqId); fn(m); }
      };
      const withTimeout = (p, label, ms = 10000) => {
        let tm;
        const tp = new Promise((_, rej) => { tm = setTimeout(() => rej(new Error(`worker timeout waiting for ${label}`)), ms); });
        return Promise.race([p, tp]).finally(() => clearTimeout(tm));
      };
      const waitBounded = (key, ms = 10000) => withTimeout(
        new Promise((res) => pending.set(key, res)).finally(() => pending.delete(key)),
        String(key), ms,
      );
      const initP = waitBounded("init");
      initP.catch(() => {});
      await withTimeout(
        Promise.resolve(fakeSelf.onmessage({ data: { type: "INIT_VAULT_WORKER", port: port2, wasmBytes: v1Bytes, bootId: 7, workerInc: 1, authEpoch: 1, lockEpoch: 1, v2Cid } })),
        "onmessage",
      );
      const initRes = await initP;
      if (initRes?.type !== "INIT_OK") {
        return { onMsgType, initType: String(initRes?.type || ""), initErr: String(initRes?.error || "") };
      }
      const callW = (op, extra = {}) => {
        const reqId = seq++;
        const p = waitBounded(reqId);
        port1.postMessage({ ...extra, reqId, op, bootId: 7, workerInc: 1, authEpoch: 1, lockEpoch: 1 });
        return p;
      };
      const initDemo = await callW("INIT_DEMO", { pass: "WorkerIsoPass#2026!", prodKdf: false });
      const csvRes = await callW("EXPORT_PORTABLE_CSV");
      const impRes = await callW("IMPORT_ENTRY", { label: "X", url: "https://x.test", secretHex: "6162" });
      const c1 = await callW("BEGIN_CONSENT", { entryId: 3, actMask: 1, agentDom: 13, authMode: 1, maxTier: 1, _testAdvanceMs: 2 ** 64 });
      await new Promise((r) => setTimeout(r, 25));
      const c2 = await callW("BEGIN_CONSENT", { entryId: 3, actMask: 1, agentDom: 13, authMode: 1, maxTier: 1 });
      const nowWall = Date.now();
      const bigLab = await callW("RUN_V2_LAB", { v2WasmBytes: v2Bytes, demoKind: "import_user", importFormat: "csv", importText: "A".repeat(1024 * 1024 + 16) });
      const aud = await callW("HEALTH_AUDIT");
      const wipe = await callW("WIPE_AND_ACK", { lockEpoch: 2 });
      return { onMsgType, initType: initRes.type || "", initDemoOk: initDemo.ok, csvOk: csvRes.ok, csvErr: String(csvRes.error || ""),
        csvType: typeof csvRes.csv, impOk: impRes.ok, impErr: String(impRes.error || ""), c1Ok: c1.ok, c2Ok: c2.ok,
        c1Ms: Number(c1.armed_at_ms), c2Ms: Number(c2.armed_at_ms), nowWall,
        bigOk: bigLab.ok, bigErr: String(bigLab.error || ""), audOk: aud.ok, wipeOk: wipe.ok };
    } finally { port1.close(); port2.close(); globalThis.self = prevSelf; }
  },
};

const out = {};
for (const k of JSON.parse(fs.readFileSync(0, "utf8"))) out[k] = await ops[k]();
process.stdout.write(JSON.stringify(out));
