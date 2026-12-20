// examples/alien_os/desktop/web/desktop_audio_monitor_ui.mjs -- Pure zero-dep TCB Audio Monitor UI
// renderer for 16-band spectrum, RMS/peak dB, VAD tonal/broadband indicator, fixture/live opt-in
// toggle, and DSP fallback banner. Zero DOM HTML sinks; responsive desktop + mobile (390x844).

import { domEl } from './desktop_core.mjs';

export const ADSP_BAND_FREQS_HZ = Object.freeze(
  Array.from({ length: 16 }, (_, k) => Math.round(80 * Math.pow(14000 / 80, k / 15))),
);
const SLOT_LABELS = Object.freeze({ 0: 'IDLE', 1: 'PENDING', 2: 'ACTIVE', 3: 'RETIRING', 4: 'HELD' });
const clamp01 = (v) => (Number.isFinite(v) ? Math.max(0, Math.min(1, v)) : 0);

export function linearToDb(val, floorDb = -60) {
  const x = Number.isFinite(val) ? Math.abs(val) : 0;
  return x <= 1e-6 ? floorDb : Math.max(floorDb, Math.min(0, Math.round(20 * Math.log10(x) * 10) / 10));
}

export function classifyVadKind(vadScore, bandLevels) {
  if (clamp01(vadScore) < 0.2) return 'silent';
  if (!Array.isArray(bandLevels) || bandLevels.length === 0) return 'broadband';
  let maxB = 0, sumB = 0;
  for (let i = 0; i < bandLevels.length; i++) {
    const v = Number.isFinite(bandLevels[i]) ? Math.max(0, bandLevels[i]) : 0;
    if (v > maxB) maxB = v;
    sumB += v;
  }
  return sumB <= 1e-6 ? 'silent' : (maxB / (sumB / bandLevels.length) >= 2.8 ? 'tonal' : 'broadband');
}

export function computeAudioMonitorModel(state = {}) {
  const mode = state.mode === 'live' ? 'live' : 'fixture';
  const slotState = Number.isInteger(state.slotState) ? state.slotState : 0;
  const dspStatus = typeof state.dspStatus === 'string' ? state.dspStatus : 'idle';
  const dspBanner = dspStatus === 'unavailable' ? (state.dspBanner || 'DSP meter unavailable') : (state.dspBanner || '');
  const active = slotState === 2 && Array.isArray(state.meter?.bands) && state.meter.bands.length >= 18 ? state.meter.bands : null;
  const cleared = !active;
  const rmsLinear = active ? clamp01(Number(active[0]) || 0) : 0;
  const vadScore = active ? clamp01(Number(active[1]) || 0) : 0;
  let bandPeak = rmsLinear;
  const rawBands = Array.from({ length: 16 }, (_, i) => {
    const lv = active ? clamp01(Number(active[i + 2]) || 0) : 0;
    if (lv > bandPeak) bandPeak = lv;
    return lv;
  });
  const instPeak = cleared ? 0 : bandPeak;
  const peakLinear = cleared ? 0 : Math.max(instPeak, clamp01(state.peakHold));
  const bands = ADSP_BAND_FREQS_HZ.map((hz, i) => {
    const level = rawBands[i], db = linearToDb(level);
    return { index: i, hz, level, db, pct: Math.max(0, Math.min(100, Math.round(((db + 60) / 60) * 100))) };
  });
  return {
    mode, slotState, slotLabel: SLOT_LABELS[slotState] || 'IDLE', dspStatus, dspBanner, cleared,
    rmsLinear, rmsDb: linearToDb(rmsLinear), instPeak, peakLinear, peakDb: linearToDb(peakLinear),
    vadScore, vadKind: cleared ? 'silent' : classifyVadKind(vadScore, rawBands), bands,
  };
}

export function mountAudioMonitorPanel(container, opts = {}) {
  const doc = opts.document || container?.ownerDocument || globalThis.document;
  if (!doc || !container) throw new Error('mountAudioMonitorPanel requires container and document');
  let peakHold = 0, lastModel = computeAudioMonitorModel(opts.initialState || {});
  const onModeClick = () => opts.onToggleMode?.(lastModel.mode === 'live' ? 'fixture' : 'live');

  const slotBadge = domEl(doc, 'span', { 'data-role': 'slot-badge', text: lastModel.slotLabel, style: { padding: '2px 6px', borderRadius: '4px', background: '#21262d', fontSize: '11px' } });
  const modeBtn = domEl(doc, 'button', {
    attrs: { type: 'button' }, 'data-role': 'mode-toggle', text: `Mode: ${lastModel.mode}`,
    style: { padding: '4px 10px', minHeight: '28px', borderRadius: '4px', border: '1px solid #388bfd', background: '#161b22', color: '#58a6ff', cursor: 'pointer', fontSize: '11px' },
  });
  modeBtn.addEventListener?.('click', onModeClick);

  const banner = domEl(doc, 'div', { 'data-role': 'dsp-banner', style: { display: 'none', padding: '4px 8px', borderRadius: '4px', background: '#3d1f00', color: '#f0883e', fontSize: '11px' } });
  const barFills = [];
  const barCols = ADSP_BAND_FREQS_HZ.map((hz, i) => {
    const fill = domEl(doc, 'div', { 'data-role': 'band-bar', style: { width: '100%', height: '2%', background: '#3fb950', borderRadius: '2px 2px 0 0' } });
    barFills.push(fill);
    return domEl(doc, 'div', { 'data-band': String(i), 'data-hz': String(hz), style: { flex: '1 1 0', height: '100%', display: 'flex', flexDirection: 'column', justifyContent: 'flex-end', alignItems: 'center', minWidth: '0' } }, fill);
  });
  const [rmsNode, peakNode, vadNode, dspNode] = [
    ['rms-readout', 'RMS: -60.0 dB'], ['peak-readout', 'Peak: -60.0 dB'], ['vad-readout', 'VAD: SILENT (0%)'], ['dsp-status', 'DSP: idle'],
  ].map(([role, text]) => domEl(doc, 'span', { 'data-role': role, text }));

  const root = domEl(doc, 'section', {
    'data-role': 'tcb-audio-monitor',
    style: { display: 'flex', flexDirection: 'column', gap: '8px', padding: '10px', borderRadius: '8px', background: '#0d1117', color: '#e6edf3', border: '1px solid #30363d', fontFamily: 'ui-monospace, SFMono-Regular, Menlo, monospace', fontSize: '12px', maxWidth: '100%', boxSizing: 'border-box' },
  },
    domEl(doc, 'div', { style: { display: 'flex', flexWrap: 'wrap', alignItems: 'center', justifyContent: 'space-between', gap: '6px' } },
      domEl(doc, 'span', { 'data-role': 'monitor-title', text: 'TCB Audio Monitor', style: { fontWeight: '700' } }), slotBadge, modeBtn),
    banner,
    domEl(doc, 'div', { 'data-role': 'spectrum', style: { display: 'flex', alignItems: 'flex-end', gap: '3px', height: '72px', padding: '6px 4px', background: '#161b22', borderRadius: '6px', width: '100%', boxSizing: 'border-box' } }, ...barCols),
    domEl(doc, 'div', { 'data-role': 'metrics-row', style: { display: 'flex', flexWrap: 'wrap', justifyContent: 'space-between', gap: '8px', fontSize: '11px' } }, rmsNode, peakNode, vadNode, dspNode),
  );
  container.appendChild(root);

  function render(state = {}) {
    const decayedHold = (state.slotState !== 2 || !state.meter) ? 0 : peakHold * 0.92;
    const m = computeAudioMonitorModel({ ...state, peakHold: decayedHold });
    peakHold = m.cleared ? 0 : Math.max(decayedHold, m.instPeak);
    lastModel = m;
    slotBadge.textContent = m.slotLabel;
    modeBtn.textContent = `Mode: ${m.mode}`;
    dspNode.textContent = `DSP: ${m.dspStatus}`;
    rmsNode.textContent = `RMS: ${m.rmsDb.toFixed(1)} dB`;
    peakNode.textContent = `Peak: ${m.peakDb.toFixed(1)} dB`;
    vadNode.textContent = `VAD: ${m.vadKind.toUpperCase()} (${Math.round(m.vadScore * 100)}%)`;
    banner.textContent = m.dspBanner || '';
    if (banner.style) banner.style.display = m.dspBanner ? 'block' : 'none';
    for (let i = 0; i < 16; i++) {
      const b = m.bands[i], bar = barFills[i];
      if (bar.style) { bar.style.height = `${Math.max(2, b.pct)}%`; bar.style.background = b.pct > 80 ? '#f85149' : (b.pct > 55 ? '#d29922' : '#3fb950'); }
      bar.setAttribute?.('data-pct', String(b.pct));
    }
    return m;
  }

  function clear(slotState = lastModel.slotState) {
    peakHold = 0;
    const unavail = lastModel.dspStatus === 'unavailable';
    return render({ mode: lastModel.mode, slotState: Number.isInteger(slotState) ? slotState : lastModel.slotState, dspStatus: unavail ? 'unavailable' : 'idle', dspBanner: unavail ? lastModel.dspBanner : '', meter: null });
  }

  function destroy() {
    modeBtn.removeEventListener?.('click', onModeClick);
    if (typeof container.removeChild === 'function' && root.parentNode === container) container.removeChild(root);
    else root.remove?.();
  }

  render(opts.initialState || {});
  return { update: render, clear, destroy, getModel: () => lastModel, root };
}
