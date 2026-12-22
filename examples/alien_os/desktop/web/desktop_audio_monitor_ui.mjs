// examples/alien_os/desktop/web/desktop_audio_monitor_ui.mjs -- Zero-dep TCB Audio Monitor UI renderer.
import { domEl } from './desktop_core.mjs';

export const ADSP_BAND_FREQS_HZ = Object.freeze(Array.from({ length: 16 }, (_, k) => Math.round(80 * Math.pow(14000 / 80, k / 15))));
const SLOT_LBL = Object.freeze({ 0: 'IDLE', 1: 'PENDING', 2: 'ACTIVE', 3: 'RETIRING', 4: 'HELD' }), c01 = (v) => (Number.isFinite(v) ? Math.max(0, Math.min(1, v)) : 0);
export const linearToDb = (v, floor = -60) => { const x = Number.isFinite(v) ? Math.abs(v) : 0; return x <= 1e-6 ? floor : Math.max(floor, Math.min(0, Math.round(20 * Math.log10(x) * 10) / 10)); };
export function classifyVadKind(vad, bands) {
  if (c01(vad) < 0.2) return 'silent'; if (!Array.isArray(bands) || !bands.length) return 'broadband';
  let mx = 0, sum = 0; for (let i = 0; i < bands.length; i++) { const v = Number.isFinite(bands[i]) ? Math.max(0, bands[i]) : 0; if (v > mx) mx = v; sum += v; }
  return sum <= 1e-6 ? 'silent' : (mx / (sum / bands.length) >= 2.8 ? 'tonal' : 'broadband');
}
export function computeAudioMonitorModel(s = {}) {
  const mode = s.mode === 'live' ? 'live' : 'fixture', slotState = Number.isInteger(s.slotState) ? s.slotState : 0, dspStatus = typeof s.dspStatus === 'string' ? s.dspStatus : 'idle',
    dspBanner = dspStatus === 'unavailable' ? (s.dspBanner || 'DSP meter unavailable') : (s.dspBanner || '');
  const act = slotState === 2 && Array.isArray(s.meter?.bands) && s.meter.bands.length >= 18 ? s.meter.bands : null, cleared = !act, rmsLinear = act ? c01(Number(act[0]) || 0) : 0, vadScore = act ? c01(Number(act[1]) || 0) : 0;
  let bp = rmsLinear; const raw = Array.from({ length: 16 }, (_, i) => { const lv = act ? c01(Number(act[i + 2]) || 0) : 0; if (lv > bp) bp = lv; return lv; });
  const instPeak = cleared ? 0 : bp, peakLinear = cleared ? 0 : Math.max(instPeak, c01(s.peakHold)), bands = ADSP_BAND_FREQS_HZ.map((hz, i) => { const level = raw[i], db = linearToDb(level);
    return { index: i, hz, level, db, pct: Math.max(0, Math.min(100, Math.round(((db + 60) / 60) * 100))) }; });
  return { mode, slotState, slotLabel: SLOT_LBL[slotState] || 'IDLE', dspStatus, dspBanner, cleared, rmsLinear, rmsDb: linearToDb(rmsLinear), instPeak, peakLinear, peakDb: linearToDb(peakLinear), vadScore,
    vadKind: cleared ? 'silent' : classifyVadKind(vadScore, raw), bands };
}

export function mountAudioMonitorPanel(container, opts = {}) {
  const doc = opts.document || container?.ownerDocument || globalThis.document; if (!doc || !container) throw new Error('mountAudioMonitorPanel requires container and document');
  let peakHold = 0, lastM = computeAudioMonitorModel(opts.initialState || {}); const onMode = () => opts.onToggleMode?.(lastM.mode === 'live' ? 'fixture' : 'live');
  const slotB = domEl(doc, 'span', { 'data-role': 'slot-badge', text: lastM.slotLabel, style: { padding: '2px 6px', borderRadius: '4px', background: '#21262d', fontSize: '11px' } }), modeB = domEl(doc, 'button',
    { attrs: { type: 'button' }, 'data-role': 'mode-toggle', text: `Mode: ${lastM.mode}`, style: { padding: '4px 10px', minHeight: '28px', borderRadius: '4px', border: '1px solid #388bfd', background: '#161b22', color: '#58a6ff',
      cursor: 'pointer', fontSize: '11px' } });
  modeB.addEventListener?.('click', onMode);
  const ban = domEl(doc, 'div', { 'data-role': 'dsp-banner', style: { display: 'none', padding: '4px 8px', borderRadius: '4px', background: '#3d1f00', color: '#f0883e', fontSize: '11px' } }), fills = [];
  const cols = ADSP_BAND_FREQS_HZ.map((hz, i) => { const f = domEl(doc, 'div', { 'data-role': 'band-bar', style: { width: '100%', height: '2%', background: '#3fb950', borderRadius: '2px 2px 0 0' } }); fills.push(f);
    return domEl(doc, 'div', { 'data-band': String(i), 'data-hz': String(hz), style: { flex: '1 1 0', height: '100%', display: 'flex', flexDirection: 'column', justifyContent: 'flex-end', alignItems: 'center', minWidth: '0' } }, f); });
  const [rmsN, pkN, vadN, dspN] = [['rms-readout', 'RMS: -60.0 dB'], ['peak-readout', 'Peak: -60.0 dB'], ['vad-readout', 'VAD: SILENT (0%)'], ['dsp-status', 'DSP: idle']].map(([r, t]) => domEl(doc, 'span', { 'data-role': r, text: t }));
  const root = domEl(doc, 'section', { 'data-role': 'tcb-audio-monitor',
    style: { display: 'flex', flexDirection: 'column', gap: '8px', padding: '10px', borderRadius: '8px', background: '#0d1117', color: '#e6edf3', border: '1px solid #30363d', fontFamily: 'ui-monospace, SFMono-Regular, Menlo, monospace',
      fontSize: '12px', maxWidth: '100%', boxSizing: 'border-box' } },
    domEl(doc, 'div', { style: { display: 'flex', flexWrap: 'wrap', alignItems: 'center', justifyContent: 'space-between', gap: '6px' } },
      domEl(doc, 'span', { 'data-role': 'monitor-title', text: 'TCB Audio Monitor', style: { fontWeight: '700' } }), slotB, modeB), ban,
    domEl(doc, 'div', { 'data-role': 'spectrum', style: { display: 'flex', alignItems: 'flex-end', gap: '3px', height: '72px', padding: '6px 4px', background: '#161b22', borderRadius: '6px', width: '100%', boxSizing: 'border-box' } },
      ...cols),
    domEl(doc, 'div', { 'data-role': 'metrics-row', style: { display: 'flex', flexWrap: 'wrap', justifyContent: 'space-between', gap: '8px', fontSize: '11px' } }, rmsN, pkN, vadN, dspN));
  container.appendChild(root);
  function render(st = {}) {
    const dec = (st.slotState !== 2 || !st.meter) ? 0 : peakHold * 0.92, m = computeAudioMonitorModel({ ...st, peakHold: dec }); peakHold = m.cleared ? 0 : Math.max(dec, m.instPeak); lastM = m;
    slotB.textContent = m.slotLabel; modeB.textContent = `Mode: ${m.mode}`; dspN.textContent = `DSP: ${m.dspStatus}`; rmsN.textContent = `RMS: ${m.rmsDb.toFixed(1)} dB`; pkN.textContent = `Peak: ${m.peakDb.toFixed(1)} dB`;
    vadN.textContent = `VAD: ${m.vadKind.toUpperCase()} (${Math.round(m.vadScore * 100)}%)`; ban.textContent = m.dspBanner || ''; if (ban.style) ban.style.display = m.dspBanner ? 'block' : 'none';
    for (let i = 0; i < 16; i++) { const b = m.bands[i], bar = fills[i];
      if (bar.style) { bar.style.height = `${Math.max(2, b.pct)}%`; bar.style.background = b.pct > 80 ? '#f85149' : (b.pct > 55 ? '#d29922' : '#3fb950'); } bar.setAttribute?.('data-pct', String(b.pct)); }
    return m;
  }
  const clear = (ss = lastM.slotState) => { peakHold = 0; const u = lastM.dspStatus === 'unavailable';
    return render({ mode: lastM.mode, slotState: Number.isInteger(ss) ? ss : lastM.slotState, dspStatus: u ? 'unavailable' : 'idle', dspBanner: u ? lastM.dspBanner : '', meter: null }); };
  const destroy = () => { modeB.removeEventListener?.('click', onMode); if (typeof container.removeChild === 'function' && root.parentNode === container) container.removeChild(root); else root.remove?.(); };
  render(opts.initialState || {}); return { update: render, clear, destroy, getModel: () => lastM, root };
}
