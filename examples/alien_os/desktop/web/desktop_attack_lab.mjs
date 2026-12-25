// examples/alien_os/desktop/web/desktop_attack_lab.mjs -- SecInspector Attack Lab shell. All 5 scenarios run in Pure Alien
// (host_run_attack_scenario) on a disposable isolated kernel; labels, verdict text and layout come from desktop_ui_panels.aln.
import { ui, viewer } from './desktop_core.mjs';

export const ATTACK_SCENARIOS = Object.freeze(['spoof-tcb-strip', 'rogue-camera-snap', 'cross-domain-exfil', 'receipt-replay', 'hostile-nav']);

export async function runAttackScenario(shim, scenarioId) {
  const meta = ui('attack_meta').find((s) => s.id === scenarioId), base = { id: String(scenarioId || ''), label: meta?.label || 'Unknown' };
  const err = !meta ? ['ERR_ARG', 'Unknown attack scenario'] : !shim?.kernel ? ['ERR_STATE', 'Desktop kernel not booted'] : shim.halted ? ['ERR_STATE', 'Desktop kernel halted'] :
    shim.framedRo ? ['ERR_STATE', 'Framed read-only mode active'] : shim.locked ? ['ERR_LOCKED', 'Unlock desktop first to run live attacks'] : null;
  if (err) return { ...base, blocked: false, code: err[0], detail: err[1], strip_ok: false };
  const urlBefore = shim.browserUrl, iso = await shim.kernel.cloneIsolated();
  if (!iso.boot(99, { w: 512, h: 300, now_ms: 1000, framed_ro: false, fs_mode: 'demo_fixture' })?.ok) throw new Error('ERR_STATE: isolated attack kernel boot failed');
  const res = iso.execHostCtrl({ op: 'host_run_attack_scenario', scenario_id: meta.id, browser_url: urlBefore });
  return { ...base, ...res, ...(meta.id === 'hostile-nav' ? { url_preserved: shim.browserUrl === urlBefore } : {}) };
}

export async function runAllAttackScenarios(shim) {
  const results = []; for (const id of ATTACK_SCENARIOS) results.push(await runAttackScenario(shim, id)); return { ...ui('attack_sum', results), results };
}

export function mountAttackLabPanel(el, shim, opts = {}) {
  if (!el || typeof document === 'undefined') return null;
  const S = { results: {}, sum: '', sumState: '' }, draw = () => V.show(el, ui('attack', S));
  const note = (rs, sum, ok) => { for (const r of rs) S.results[r.id] = r; S.sum = sum; S.sumState = ok ? 'ok' : 'warn'; draw(); };
  const one = async (id) => { const r = await runAttackScenario(shim, id); note([r], r.blocked ? `${r.label}: BLOCKED (${r.code}) | TCB Strip Intact` : `${r.label}: ${r.detail}`, r.blocked); return r; };
  const all = async () => { const rep = await runAllAttackScenarios(shim); note(rep.results, rep.summary, rep.allBlocked); return rep; };
  const V = viewer(el.ownerDocument || document, { close: () => { el.hidden = true; opts.onClose?.(); }, run: async (id) => { const r = await one(id); opts.onResult?.(r); }, all: async () => { const r = await all(); opts.onResult?.(r); } },
    { trusted: (ev) => ev.isTrusted === true || (shim.input.droppedUntrusted++, false) });
  draw(); return { runScenario: one, runAll: all };
}
