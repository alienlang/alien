// Opt-in Mode 2 scroll controller and pure collapse-step reducer for AlienTouch Kit.
import { G, M, cl } from "../../touch/web/am_web_codec.mjs";
import { AM_WEB_MAX_SENTINEL_PX } from "../../touch/web/am_web_reconciler.mjs";

export function tkCollapseStepJs(state, deltaQ4) {
  const zero = typeof deltaQ4 === "bigint" ? 0n : 0;
  const {
    expandedHQ4,
    collapsedHQ4,
    headerOffsetQ4,
    feedScrollQ4,
    maxFeedScrollQ4
  } = state;
  let consumer = 0;
  let headerDeltaQ4 = zero;
  let feedDeltaQ4 = zero;
  let deferredRemainderQ4 = zero;
  let discardedQ4 = zero;

  if (deltaQ4 > zero) {
    const headerRem = expandedHQ4 - collapsedHQ4 - headerOffsetQ4;
    const feedRem = maxFeedScrollQ4 - feedScrollQ4;
    if (headerRem > zero) {
      consumer = 1;
      headerDeltaQ4 = deltaQ4 <= headerRem ? deltaQ4 : headerRem;
      deferredRemainderQ4 = deltaQ4 - headerDeltaQ4;
    } else if (feedRem > zero) {
      consumer = 2;
      feedDeltaQ4 = deltaQ4 <= feedRem ? deltaQ4 : feedRem;
      discardedQ4 = deltaQ4 - feedDeltaQ4;
    } else {
      discardedQ4 = deltaQ4;
    }
  } else if (deltaQ4 < zero) {
    if (feedScrollQ4 > zero) {
      consumer = 2;
      feedDeltaQ4 = deltaQ4 >= -feedScrollQ4 ? deltaQ4 : -feedScrollQ4;
      deferredRemainderQ4 = deltaQ4 - feedDeltaQ4;
    } else if (headerOffsetQ4 > zero) {
      consumer = 1;
      headerDeltaQ4 = deltaQ4 >= -headerOffsetQ4 ? deltaQ4 : -headerOffsetQ4;
      discardedQ4 = deltaQ4 - headerDeltaQ4;
    } else {
      discardedQ4 = deltaQ4;
    }
  }

  return {
    state: {
      ...state,
      headerOffsetQ4: headerOffsetQ4 + headerDeltaQ4,
      feedScrollQ4: feedScrollQ4 + feedDeltaQ4
    },
    consumer,
    headerDeltaQ4,
    feedDeltaQ4,
    deferredRemainderQ4,
    discardedQ4
  };
}

export function createMode2ScrollController(opts = {}) {
  const {
    el,
    host,
    win = G,
    listNodeId = 0
  } = opts;
  let headerEl = opts.headerEl || null;
  const raf = opts.raf || win.requestAnimationFrame?.bind(win) || ((fn) => setTimeout(fn, 16));
  const cancelRaf = opts.cancelRaf || win.cancelAnimationFrame?.bind(win) || clearTimeout;
  const hasScrollEnd = opts.supportsScrollEnd ?? ("onscrollend" in win || "onscrollend" in el);

  let state = {
    expandedHQ4: 960,
    collapsedHQ4: 0,
    headerOffsetQ4: 0,
    feedScrollQ4: 0,
    maxFeedScrollQ4: 0,
    geomGen: 1,
    jumpGen: 1
  };
  let listId = opts.listId ?? 1;
  let contentHeightPx = opts.contentHeightPx ?? 0;
  let committedFeedQ4 = 0;
  let pendingDeltaQ4 = 0;
  let pendingToken = "";
  let rafId = 0;
  let verifyId = 0;
  let scrollWriteGen = 0;
  let needsVerify = false;
  let waitingScroll = false;
  let convergedPair = null;
  let lastTouchY = null;

  const ac = new AbortController();
  const { signal } = ac;

  function applyFields(src) {
    for (const k of Object.keys(state)) {
      if (src[k] != null) state[k] = src[k];
    }
  }
  applyFields(opts);

  const isScaled = () => contentHeightPx > AM_WEB_MAX_SENTINEL_PX;
  const token = () => `${listId}:${state.geomGen}:${state.jumpGen}`;
  const syncHeader = () => {
    headerEl?.style?.setProperty("--tk-header-offset", `${-state.headerOffsetQ4 / 16}px`);
  };
  const isHostBusy = () => Boolean(
    host?.busy ||
    host?.queue?.length ||
    host?.cancelQ?.length ||
    host?.coal?.q?.some((r) => r.kind === 6 && (!listNodeId || r.target === listNodeId))
  );

  function armVerify(observedTop) {
    if (!needsVerify) return;
    const capGen = scrollWriteGen;
    const capTop = observedTop ?? el.scrollTop;
    if (verifyId) cancelRaf(verifyId);
    verifyId = raf(() => {
      verifyId = 0;
      if (!needsVerify) return;
      if (capGen !== scrollWriteGen) {
        if (!rafId && !waitingScroll) armVerify();
        return;
      }
      if (rafId || pendingDeltaQ4 || waitingScroll || isHostBusy()) {
        armVerify();
        return;
      }
      const liveTop = el.scrollTop;
      const committedPx = committedFeedQ4 / 16;
      if (liveTop !== capTop) {
        armVerify(liveTop);
        return;
      }
      const eps = M.max(1, 1 / (win.devicePixelRatio || 1));
      if (
        (convergedPair && convergedPair[0] === committedPx && convergedPair[1] === liveTop) ||
        M.abs(liveTop - committedPx) < eps
      ) {
        needsVerify = false;
        state.feedScrollQ4 = M.round(liveTop * 16);
        syncHeader();
        return;
      }
      el.scrollTop = committedPx;
      const quantizedTop = el.scrollTop;
      convergedPair = [committedPx, quantizedTop];
      scrollWriteGen++;
      needsVerify = false;
      state.feedScrollQ4 = M.round(quantizedTop * 16);
      syncHeader();
    });
  }

  function flushFrame() {
    rafId = 0;
    if (pendingToken !== token()) pendingDeltaQ4 = 0;
    if (!pendingDeltaQ4) {
      if (needsVerify) armVerify();
      return;
    }
    const res = tkCollapseStepJs(state, pendingDeltaQ4);
    state = res.state;
    pendingDeltaQ4 = res.deferredRemainderQ4;
    pendingToken = pendingDeltaQ4 ? token() : "";
    scrollWriteGen++;
    if (res.consumer === 1) {
      syncHeader();
    } else if (res.consumer === 2) {
      const before = el.scrollTop;
      el.scrollTop = state.feedScrollQ4 / 16;
      if (el.scrollTop !== before) waitingScroll = true;
    }
    if (needsVerify && !pendingDeltaQ4 && !waitingScroll) armVerify();
    if (pendingDeltaQ4) rafId = raf(flushFrame);
  }

  function ingest(deltaPx, ev) {
    if (isScaled()) return false;
    ev?.preventDefault?.();
    const deltaQ4 = M.round(deltaPx * 16);
    if (pendingToken !== token() || (pendingDeltaQ4 && (pendingDeltaQ4 > 0) !== (deltaQ4 > 0))) {
      pendingDeltaQ4 = 0;
    }
    pendingDeltaQ4 += deltaQ4;
    pendingToken = token();
    scrollWriteGen++;
    if (!rafId) rafId = raf(flushFrame);
    return true;
  }

  function onDomScroll() {
    if (isScaled()) {
      const yQ4 = M.round(el.scrollTop * 16);
      state.headerOffsetQ4 = cl(yQ4, 0, state.expandedHQ4 - state.collapsedHQ4);
      state.feedScrollQ4 = cl(yQ4, 0, state.maxFeedScrollQ4);
      syncHeader();
      return;
    }
    pendingDeltaQ4 = 0;
    pendingToken = "";
    waitingScroll = false;
    scrollWriteGen++;
    if (convergedPair && el.scrollTop !== convergedPair[1]) convergedPair = null;
    needsVerify = true;
    if (!hasScrollEnd) armVerify();
  }

  function onScrollEnd() {
    if (isScaled()) return;
    needsVerify = true;
    armVerify();
  }

  const bindings = [
    ["wheel", (ev) => { if (Number.isFinite(ev.deltaY)) ingest(ev.deltaY, ev); }, false],
    ["touchstart", (ev) => { lastTouchY = ev.touches?.[0]?.clientY ?? null; }, true],
    ["touchmove", (ev) => {
      const y = ev.touches?.[0]?.clientY;
      if (!isScaled() && ev.cancelable && y != null) {
        if (lastTouchY != null && y !== lastTouchY) ingest(lastTouchY - y, ev);
        lastTouchY = y;
      }
    }, false],
    ["touchend", () => { lastTouchY = null; }, true],
    ["scroll", onDomScroll, true]
  ];
  if (hasScrollEnd) bindings.push(["scrollend", onScrollEnd, true]);
  for (const [type, fn, passive] of bindings) {
    el.addEventListener(type, fn, { passive, signal });
  }

  return {
    getState() {
      return {
        ...state,
        listId,
        pendingDeltaQ4,
        needsVerify,
        scrollWriteGen,
        scaled: isScaled(),
        committedFeedQ4
      };
    },
    setCommittedScroll(q4) {
      if (committedFeedQ4 !== q4) convergedPair = null;
      committedFeedQ4 = q4;
    },
    syncCommittedList(lw, clientHeightPx) {
      if (!lw) return;
      const nextListId = lw.list ?? listId;
      const contentH = lw.contentH || 0;
      const nextContentPx = contentH / 16;
      const nextMaxFeedQ4 = M.max(0, contentH - (clientHeightPx || 0) * 16);
      if (
        nextListId !== listId ||
        nextContentPx !== contentHeightPx ||
        nextMaxFeedQ4 !== state.maxFeedScrollQ4
      ) {
        listId = nextListId;
        contentHeightPx = nextContentPx;
        state.maxFeedScrollQ4 = nextMaxFeedQ4;
        state.feedScrollQ4 = M.min(state.feedScrollQ4, state.maxFeedScrollQ4);
        state.geomGen++;
        syncHeader();
      }
      if (Number.isFinite(lw.restore)) {
        if (committedFeedQ4 !== lw.restore) convergedPair = null;
        committedFeedQ4 = lw.restore;
      }
    },
    setHeaderEl(nextHeaderEl, nextExpandedHQ4) {
      if (headerEl && headerEl !== nextHeaderEl) {
        headerEl.style?.removeProperty?.("--tk-header-offset");
      }
      headerEl = nextHeaderEl || null;
      if (nextExpandedHQ4 != null && nextExpandedHQ4 !== state.expandedHQ4) {
        state.expandedHQ4 = nextExpandedHQ4;
        state.collapsedHQ4 = M.min(state.expandedHQ4, state.collapsedHQ4);
        state.headerOffsetQ4 = M.min(state.headerOffsetQ4, state.expandedHQ4 - state.collapsedHQ4);
        state.geomGen++;
      }
      syncHeader();
    },
    setGeometry(next = {}) {
      listId = next.listId ?? listId;
      contentHeightPx = next.contentHeightPx ?? contentHeightPx;
      applyFields(next);
      state.collapsedHQ4 = M.min(state.expandedHQ4, state.collapsedHQ4);
      state.headerOffsetQ4 = M.min(state.headerOffsetQ4, state.expandedHQ4 - state.collapsedHQ4);
      state.feedScrollQ4 = M.min(state.feedScrollQ4, state.maxFeedScrollQ4);
      state.geomGen++;
      syncHeader();
    },
    onCommittedJump(targetQ4, expandHeader, info = {}) {
      committedFeedQ4 = targetQ4;
      if (expandHeader) state.headerOffsetQ4 = 0;
      state.feedScrollQ4 = cl(targetQ4, 0, state.maxFeedScrollQ4);
      state.jumpGen++;
      scrollWriteGen++;
      const afterTop = info.afterTop ?? el.scrollTop;
      if (info.isolatedNoOp && !info.focusRan) {
        convergedPair = [targetQ4 / 16, afterTop];
        needsVerify = false;
        syncHeader();
      } else {
        convergedPair = null;
        needsVerify = true;
        syncHeader();
        if (!hasScrollEnd) armVerify(afterTop);
      }
    },
    ingest,
    onDomScroll,
    onScrollEnd,
    dispose() {
      ac.abort();
      if (rafId) { cancelRaf(rafId); rafId = 0; }
      if (verifyId) { cancelRaf(verifyId); verifyId = 0; }
    }
  };
}
