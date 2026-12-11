// examples/alien_os/desktop/web/desktop_audio_monitor_ui.mjs -- Pure zero-dep TCB Audio Monitor UI
// renderer for 16-band spectrum, RMS/peak dB, VAD tonal/broadband indicator, fixture/live opt-in
// toggle, and DSP fallback banner. Zero DOM HTML sinks; responsive desktop + mobile (390x844).

export const ADSP_BAND_FREQS_HZ = Object.freeze(
  Array.from({ length: 16 }, (_, k) => Math.round(80 * Math.pow(14000 / 80, k / 15))),
);

const SLOT_LABELS = Object.freeze({
  0: 'IDLE',
  1: 'PENDING',
  2: 'ACTIVE',
  3: 'RETIRING',
  4: 'HELD',
});

export function linearToDb(val, floorDb = -60) {
  const x = Number.isFinite(val) ? Math.abs(val) : 0;
  if (x <= 1e-6) return floorDb;
  const db = 20 * Math.log10(x);
  return Math.max(floorDb, Math.min(0, Math.round(db * 10) / 10));
}

export function classifyVadKind(vadScore, bandLevels) {
  const score = Number.isFinite(vadScore) ? Math.max(0, Math.min(1, vadScore)) : 0;
  if (score < 0.2) return 'silent';
  if (!Array.isArray(bandLevels) || bandLevels.length === 0) return 'broadband';
  let maxB = 0;
  let sumB = 0;
  for (let i = 0; i < bandLevels.length; i++) {
    const v = Number.isFinite(bandLevels[i]) ? Math.max(0, bandLevels[i]) : 0;
    if (v > maxB) maxB = v;
    sumB += v;
  }
  if (sumB <= 1e-6) return 'silent';
  const crest = maxB / (sumB / bandLevels.length);
  return crest >= 2.8 ? 'tonal' : 'broadband';
}

export function computeAudioMonitorModel(state = {}) {
  const mode = state.mode === 'live' ? 'live' : 'fixture';
  const slotState = Number.isInteger(state.slotState) ? state.slotState : 0;
  const slotLabel = SLOT_LABELS[slotState] || 'IDLE';
  const dspStatus = typeof state.dspStatus === 'string' ? state.dspStatus : 'idle';
  const dspBanner = dspStatus === 'unavailable'
    ? (state.dspBanner || 'DSP meter unavailable')
    : (state.dspBanner || '');
  const activeMeter = slotState === 2 && state.meter && Array.isArray(state.meter.bands) && state.meter.bands.length >= 18
    ? state.meter.bands
    : null;
  const cleared = !activeMeter;
  const rmsLinear = activeMeter ? Math.max(0, Math.min(1, Number(activeMeter[0]) || 0)) : 0;
  const vadScore = activeMeter ? Math.max(0, Math.min(1, Number(activeMeter[1]) || 0)) : 0;
  const rawBands = new Array(16);
  let bandPeak = rmsLinear;
  for (let i = 0; i < 16; i++) {
    const lv = activeMeter ? Math.max(0, Math.min(1, Number(activeMeter[i + 2]) || 0)) : 0;
    rawBands[i] = lv;
    if (lv > bandPeak) bandPeak = lv;
  }
  const instPeak = cleared ? 0 : bandPeak;
  const peakLinear = cleared
    ? 0
    : Math.max(instPeak, Number.isFinite(state.peakHold) ? Math.max(0, Math.min(1, state.peakHold)) : 0);
  const rmsDb = linearToDb(rmsLinear);
  const peakDb = linearToDb(peakLinear);
  const vadKind = cleared ? 'silent' : classifyVadKind(vadScore, rawBands);
  const bands = ADSP_BAND_FREQS_HZ.map((hz, i) => {
    const level = rawBands[i];
    const db = linearToDb(level);
    const pct = Math.max(0, Math.min(100, Math.round(((db + 60) / 60) * 100)));
    return { index: i, hz, level, db, pct };
  });
  return {
    mode,
    slotState,
    slotLabel,
    dspStatus,
    dspBanner,
    cleared,
    rmsLinear,
    rmsDb,
    instPeak,
    peakLinear,
    peakDb,
    vadScore,
    vadKind,
    bands,
  };
}

function el(doc, tag, attrs = {}, text = '') {
  const node = doc.createElement(tag);
  for (const [k, v] of Object.entries(attrs)) {
    if (k === 'style' && typeof v === 'object' && node.style) {
      Object.assign(node.style, v);
    } else if (typeof node.setAttribute === 'function') {
      node.setAttribute(k, String(v));
    }
  }
  if (text) node.textContent = text;
  return node;
}

export function mountAudioMonitorPanel(container, opts = {}) {
  const doc = opts.document || container?.ownerDocument || globalThis.document;
  if (!doc || !container) throw new Error('mountAudioMonitorPanel requires container and document');

  let peakHold = 0;
  let lastModel = computeAudioMonitorModel(opts.initialState || {});

  const root = el(doc, 'section', {
    'data-role': 'tcb-audio-monitor',
    style: {
      display: 'flex',
      flexDirection: 'column',
      gap: '8px',
      padding: '10px',
      borderRadius: '8px',
      background: '#0d1117',
      color: '#e6edf3',
      border: '1px solid #30363d',
      fontFamily: 'ui-monospace, SFMono-Regular, Menlo, monospace',
      fontSize: '12px',
      maxWidth: '100%',
      boxSizing: 'border-box',
    },
  });

  const header = el(doc, 'div', {
    style: {
      display: 'flex',
      flexWrap: 'wrap',
      alignItems: 'center',
      justifyContent: 'space-between',
      gap: '6px',
    },
  });
  const title = el(doc, 'span', { 'data-role': 'monitor-title', style: { fontWeight: '700' } }, 'TCB Audio Monitor');
  const slotBadge = el(doc, 'span', {
    'data-role': 'slot-badge',
    style: { padding: '2px 6px', borderRadius: '4px', background: '#21262d', fontSize: '11px' },
  }, lastModel.slotLabel);
  const modeBtn = el(doc, 'button', {
    type: 'button',
    'data-role': 'mode-toggle',
    style: {
      padding: '4px 10px',
      minHeight: '28px',
      borderRadius: '4px',
      border: '1px solid #388bfd',
      background: '#161b22',
      color: '#58a6ff',
      cursor: 'pointer',
      fontSize: '11px',
    },
  }, `Mode: ${lastModel.mode}`);
  const onModeClick = () => {
    const next = lastModel.mode === 'live' ? 'fixture' : 'live';
    opts.onToggleMode?.(next);
  };
  if (typeof modeBtn.addEventListener === 'function') modeBtn.addEventListener('click', onModeClick);
  header.appendChild(title);
  header.appendChild(slotBadge);
  header.appendChild(modeBtn);

  const banner = el(doc, 'div', {
    'data-role': 'dsp-banner',
    style: {
      display: 'none',
      padding: '4px 8px',
      borderRadius: '4px',
      background: '#3d1f00',
      color: '#f0883e',
      fontSize: '11px',
    },
  });

  const spectrum = el(doc, 'div', {
    'data-role': 'spectrum',
    style: {
      display: 'flex',
      alignItems: 'flex-end',
      gap: '3px',
      height: '72px',
      padding: '6px 4px',
      background: '#161b22',
      borderRadius: '6px',
      width: '100%',
      boxSizing: 'border-box',
    },
  });
  const barFills = [];
  for (let i = 0; i < 16; i++) {
    const col = el(doc, 'div', {
      'data-band': String(i),
      'data-hz': String(ADSP_BAND_FREQS_HZ[i]),
      style: {
        flex: '1 1 0',
        height: '100%',
        display: 'flex',
        flexDirection: 'column',
        justifyContent: 'flex-end',
        alignItems: 'center',
        minWidth: '0',
      },
    });
    const fill = el(doc, 'div', {
      'data-role': 'band-bar',
      style: {
        width: '100%',
        height: '2%',
        background: '#3fb950',
        borderRadius: '2px 2px 0 0',
      },
    });
    col.appendChild(fill);
    spectrum.appendChild(col);
    barFills.push(fill);
  }

  const metrics = el(doc, 'div', {
    'data-role': 'metrics-row',
    style: {
      display: 'flex',
      flexWrap: 'wrap',
      justifyContent: 'space-between',
      gap: '8px',
      fontSize: '11px',
    },
  });
  const rmsNode = el(doc, 'span', { 'data-role': 'rms-readout' }, 'RMS: -60.0 dB');
  const peakNode = el(doc, 'span', { 'data-role': 'peak-readout' }, 'Peak: -60.0 dB');
  const vadNode = el(doc, 'span', { 'data-role': 'vad-readout' }, 'VAD: SILENT (0%)');
  const dspNode = el(doc, 'span', { 'data-role': 'dsp-status' }, 'DSP: idle');
  metrics.appendChild(rmsNode);
  metrics.appendChild(peakNode);
  metrics.appendChild(vadNode);
  metrics.appendChild(dspNode);

  root.appendChild(header);
  root.appendChild(banner);
  root.appendChild(spectrum);
  root.appendChild(metrics);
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

    if (m.dspBanner) {
      banner.textContent = m.dspBanner;
      if (banner.style) banner.style.display = 'block';
    } else {
      banner.textContent = '';
      if (banner.style) banner.style.display = 'none';
    }

    for (let i = 0; i < 16; i++) {
      const b = m.bands[i];
      if (barFills[i].style) {
        barFills[i].style.height = `${Math.max(2, b.pct)}%`;
        barFills[i].style.background = b.pct > 80 ? '#f85149' : (b.pct > 55 ? '#d29922' : '#3fb950');
      }
      if (typeof barFills[i].setAttribute === 'function') {
        barFills[i].setAttribute('data-pct', String(b.pct));
      }
    }
    return m;
  }

  function clear(slotState = lastModel.slotState) {
    peakHold = 0;
    const nextSlot = Number.isInteger(slotState) ? slotState : lastModel.slotState;
    return render({
      mode: lastModel.mode,
      slotState: nextSlot,
      dspStatus: lastModel.dspStatus === 'unavailable' ? 'unavailable' : 'idle',
      dspBanner: lastModel.dspStatus === 'unavailable' ? lastModel.dspBanner : '',
      meter: null,
    });
  }

  function destroy() {
    if (typeof modeBtn.removeEventListener === 'function') modeBtn.removeEventListener('click', onModeClick);
    if (typeof container.removeChild === 'function' && root.parentNode === container) {
      container.removeChild(root);
    } else if (typeof root.remove === 'function') {
      root.remove();
    }
  }

  render(opts.initialState || {});
  return { update: render, clear, destroy, getModel: () => lastModel, root };
}
