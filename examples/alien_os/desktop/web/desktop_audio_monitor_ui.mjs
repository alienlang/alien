// examples/alien_os/desktop/web/desktop_audio_monitor_ui.mjs -- TCB Audio Monitor: float meter model and in-place readouts.
// The panel tree and its styling come from desktop_ui_panels.aln.
import { ui, viewer } from './desktop_core.mjs';

export const ADSP_BAND_FREQS_HZ = Object.freeze(Array.from({ length: 16 }, (_, k) => Math.round(80 * Math.pow(14000 / 80, k / 15))));
const SLOT_LBL = ['IDLE', 'PENDING', 'ACTIVE', 'RETIRING', 'HELD'], c01 = (v) => (Number.isFinite(v) ? Math.max(0, Math.min(1, v)) : 0), str = (v) => (typeof v === 'string' ? v : 'idle');
export const linearToDb = (v, floor = -60) => { const x = Number.isFinite(v) ? Math.abs(v) : 0; return x <= 1e-6 ? floor : Math.max(floor, Math.min(0, Math.round(20 * Math.log10(x) * 10) / 10)); };
export function classifyVadKind(vad, bands) {
  if (c01(vad) < 0.2) return 'silent'; if (!Array.isArray(bands) || !bands.length) return 'broadband';
  const vs = bands.map((b) => (Number.isFinite(b) ? Math.max(0, b) : 0)), sum = vs.reduce((a, b) => a + b, 0);
  return sum <= 1e-6 ? 'silent' : (Math.max(...vs) / (sum / vs.length) >= 2.8 ? 'tonal' : 'broadband');
}
export function computeAudioMonitorModel(s = {}) {
  const slotState = Number.isInteger(s.slotState) ? s.slotState : 0, dspStatus = str(s.dspStatus), act = slotState === 2 && Array.isArray(s.meter?.bands) && s.meter.bands.length >= 18 ? s.meter.bands.map((b) => c01(Number(b) || 0)) : null;
  const [rmsLinear, vadScore, ...raw] = act ? act.slice(0, 18) : new Array(18).fill(0), instPeak = Math.max(rmsLinear, ...raw), peakLinear = act ? Math.max(instPeak, c01(s.peakHold)) : 0;
  return { mode: s.mode === 'live' ? 'live' : 'fixture', slotState, slotLabel: SLOT_LBL[slotState] || 'IDLE', dspStatus, dspBanner: s.dspBanner || (dspStatus === 'unavailable' ? 'DSP meter unavailable' : ''), cleared: !act, rmsLinear,
    rmsDb: linearToDb(rmsLinear), instPeak, peakLinear, peakDb: linearToDb(peakLinear), vadScore, vadKind: act ? classifyVadKind(vadScore, raw) : 'silent',
    bands: ADSP_BAND_FREQS_HZ.map((hz, i) => { const db = linearToDb(raw[i]); return { index: i, hz, level: raw[i], db, pct: Math.max(0, Math.min(100, Math.round(((db + 60) / 60) * 100))) }; }) };
}

export function mountAudioMonitorPanel(container, opts = {}) {
  const doc = opts.document || container?.ownerDocument || globalThis.document; if (!doc || !container) throw new Error('mountAudioMonitorPanel requires container and document');
  const host = doc.createElement('div'), V = viewer(doc, { mode: () => root.parentNode && opts.onToggleMode?.(m.mode === 'live' ? 'fixture' : 'live') }), $ = V.show(host, ui('audio', ADSP_BAND_FREQS_HZ.map((hz, i) => [i, hz]))), { root } = $; container.appendChild(root);
    let peakHold = 0, m;
  const render = (st = {}) => {
    const dec = (st.slotState !== 2 || !st.meter) ? 0 : peakHold * 0.92; m = computeAudioMonitorModel({ ...st, peakHold: dec }); peakHold = m.cleared ? 0 : Math.max(dec, m.instPeak);
    for (const [k, t] of [['slot-badge', m.slotLabel], ['mode-toggle', `Mode: ${m.mode}`], ['dsp-status', `DSP: ${m.dspStatus}`], ['rms-readout', `RMS: ${m.rmsDb.toFixed(1)} dB`], ['peak-readout', `Peak: ${m.peakDb.toFixed(1)} dB`],
      ['vad-readout', `VAD: ${m.vadKind.toUpperCase()} (${Math.round(m.vadScore * 100)}%)`], ['dsp-banner', m.dspBanner]]) $[k].textContent = t;
    $['dsp-banner'].style.display = m.dspBanner ? 'block' : 'none';
    $.bar.forEach((bar, i) => { const p = m.bands[i].pct; bar.style.height = `${Math.max(2, p)}%`; bar.style.background = p > 80 ? '#f85149' : (p > 55 ? '#d29922' : '#3fb950'); bar.setAttribute('data-pct', String(p)); }); return m;
  };
  const clear = (ss = m.slotState) => { peakHold = 0; const u = m.dspStatus === 'unavailable'; return render({ mode: m.mode, slotState: Number.isInteger(ss) ? ss : m.slotState, dspStatus: u ? m.dspStatus : 'idle',
    dspBanner: u ? m.dspBanner : '', meter: null }); };
  render(opts.initialState || {}); return { update: render, clear, destroy: () => { if (root.parentNode === container) container.removeChild(root); else root.remove?.(); }, getModel: () => m, root };
}
