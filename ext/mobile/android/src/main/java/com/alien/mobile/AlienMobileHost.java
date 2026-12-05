package com.alien.mobile;

import java.util.HashMap;
import java.util.Iterator;
import java.util.Map;

/**
 * Full Android host coordinator bridging AlienJniBridge, AlienViewReconciler,
 * AlienViewBackend, AMEV v1 encoding, AMMQ/AMMR synchronous measurement, AMEF v1
 * effect delivery/acknowledgment, automatic Pass-2 abort + recovery reset, and
 * apply_in_progress / deferred_destroy reentrancy safety.
 *
 * All methods must be invoked on the owner thread that constructed the host.
 */
public final class AlienMobileHost implements AutoCloseable {

    /** Optional callback invoked with decoded committed AMEF effects before ack. */
    public interface EffectHandler {
        void onEffects(AmProtocol.AmEffectPacket packet);
    }

    /** Per-scrollable-node provenance and pending/committed scroll state (Sol H-6, H-8). */
    public static final class ScrollTrack {
        public long listId;
        public long bindIncarnation;
        public long scrollGen;
        public long jumpSeq;
        public long lastSampleSeq;
        public long committedLogicalScrollYQ4;
        public long pendingLogicalScrollYQ4;
        public long pendingSampleSeq;
        public boolean hasPendingScroll;
    }

    private final Thread ownerThread;
    private final AlienViewBackend backend;
    private final AlienViewReconciler reconciler;
    private long handle;
    private long hostMeasureEnvGen = 1L;
    private long committedMeasureEnvGen = 0L;
    private int committedScaleQ4 = AmProtocol.AM_SCALE_Q4_MIN;
    private boolean hasViewport;
    private int lastViewportWQ4;
    private int lastViewportHQ4;
    private int lastSafeTopQ4;
    private int lastSafeBotQ4;
    private long activeCodeEpoch = 1L;
    private boolean closed;
    private boolean turnInProgress;
    private boolean applyInProgress;
    private boolean closeRequested;
    private boolean autoAckEffects = true;
    private boolean autoRecoverOnApplyFailure = true;
    private EffectHandler effectHandler;
    private int recoveryCount = 0;
    private long staleScrollDropCount = 0L;
    private RuntimeException lastApplyError;
    private AmProtocol.AmEffectPacket lastEffects;

    private final Map<Long, ScrollTrack> scrollTracks = new HashMap<Long, ScrollTrack>();
    private final Map<Long, Long> textMaxRevByNode = new HashMap<Long, Long>();
    private final Map<Long, String> committedTextByNode = new HashMap<Long, String>();
    private final Map<Long, Boolean> committedCheckedByNode = new HashMap<Long, Boolean>();

    public AlienMobileHost(int hostPolicyMask, AlienViewBackend backend) {
        if (backend == null) {
            throw new IllegalArgumentException("backend must not be null");
        }
        this.ownerThread = Thread.currentThread();
        this.backend = backend;
        this.reconciler = new AlienViewReconciler();
        this.handle = AlienJniBridge.nativeCreate(hostPolicyMask);
        if (this.handle == 0L) {
            throw new IllegalStateException("am_app_create failed (handle == 0)");
        }
        installBackendListeners();
    }

    private void installBackendListeners() {
        backend.setTapListener(new AlienViewBackend.TapListener() {
            @Override
            public void onTap(long nodeId, long handlerId, long viewEpoch) {
                if (!applyInProgress && !closed) {
                    sendTap(nodeId, handlerId, viewEpoch);
                }
            }
        });
        backend.setScrollListener(new AlienViewBackend.ScrollListener() {
            @Override
            public void onScroll(long nodeId, long handlerId, long scrollYQ4, int viewportHQ4,
                                 int velocityQ4, long viewEpoch, long scrollGen, long bindIncarnation) {
                if (!applyInProgress && !closed) {
                    sendScroll(nodeId, handlerId, scrollYQ4, viewportHQ4, velocityQ4,
                        viewEpoch, scrollGen, bindIncarnation);
                }
            }
        });
        backend.setTextChangeListener(new AlienViewBackend.TextChangeListener() {
            @Override
            public void onTextChange(long nodeId, long handlerId, String newText, long viewEpoch) {
                if (!applyInProgress && !closed) {
                    sendTextChange(nodeId, handlerId, newText, viewEpoch);
                }
            }
        });
        backend.setTextSubmitListener(new AlienViewBackend.TextSubmitListener() {
            @Override
            public void onTextSubmit(long nodeId, long handlerId, String text, long viewEpoch) {
                if (!applyInProgress && !closed) {
                    sendTextSubmit(nodeId, handlerId, text, viewEpoch);
                }
            }
        });
        backend.setToggleListener(new AlienViewBackend.ToggleListener() {
            @Override
            public void onToggle(long nodeId, long handlerId, boolean checked, long viewEpoch) {
                if (!applyInProgress && !closed) {
                    sendToggle(nodeId, handlerId, checked, viewEpoch);
                }
            }
        });
        backend.setDismissModalListener(new AlienViewBackend.DismissModalListener() {
            @Override
            public void onDismissModal(long nodeId, long handlerId, int resultingDepth, long viewEpoch) {
                if (!applyInProgress && !closed) {
                    sendDismissModal(nodeId, handlerId, resultingDepth, viewEpoch);
                }
            }
        });
    }

    private void clearBackendListeners() {
        backend.setTapListener(null);
        backend.setScrollListener(null);
        backend.setTextChangeListener(null);
        backend.setTextSubmitListener(null);
        backend.setToggleListener(null);
        backend.setDismissModalListener(null);
    }

    public long getHandle() {
        return handle;
    }

    public AlienViewReconciler getReconciler() {
        return reconciler;
    }

    public long getActiveCodeEpoch() {
        return activeCodeEpoch;
    }

    public long getMeasureEnvGen() {
        return hostMeasureEnvGen;
    }

    public int getCommittedScaleQ4() {
        return committedScaleQ4;
    }

    public int getRecoveryCount() {
        return recoveryCount;
    }

    public long getStaleScrollDropCount() {
        return staleScrollDropCount;
    }

    public ScrollTrack getScrollTrack(long nodeId) {
        return scrollTracks.get(nodeId);
    }

    public long getCommittedTextRev(long nodeId) {
        return getMaxTextRev(nodeId);
    }

    public String getCommittedText(long nodeId) {
        String s = committedTextByNode.get(nodeId);
        if (s != null) {
            return s;
        }
        AlienViewReconciler.ShadowNode n = reconciler.getCommittedNode(nodeId);
        return (n != null) ? n.text : null;
    }

    public RuntimeException getLastApplyError() {
        return lastApplyError;
    }

    public AmProtocol.AmEffectPacket getLastEffects() {
        return lastEffects;
    }

    public void setEffectHandler(EffectHandler handler) {
        this.effectHandler = handler;
    }

    public void setAutoAckEffects(boolean autoAck) {
        this.autoAckEffects = autoAck;
    }

    public void setAutoRecoverOnApplyFailure(boolean autoRecover) {
        this.autoRecoverOnApplyFailure = autoRecover;
    }

    public int loadBytecode(byte[] ambc) {
        checkOwnerAndOpen();
        return AlienJniBridge.nativeLoadBytecode(handle, ambc);
    }

    public int registerAot(String moduleName) {
        checkOwnerAndOpen();
        return AlienJniBridge.nativeRegisterAot(handle, moduleName);
    }

    /** Dev-only transactional hot reload (omitted in release builds). */
    public int hotReload(byte[] ambc) {
        return hotReload(ambc, null);
    }

    /** Dev-only transactional hot reload with optional pending viewport AMEV payload. */
    public int hotReload(byte[] ambc, byte[] optViewportAmev) {
        checkOwnerAndOpen();
        if (turnInProgress) {
            throw new IllegalStateException("nested mobile turn");
        }
        turnInProgress = true;
        try {
            AlienJniBridge.StepResponse resp = AlienJniBridge.hotReload(handle, ambc, optViewportAmev);
            return finishTransaction(resp, committedScaleQ4, hostMeasureEnvGen);
        } finally {
            finishTurnCleanup();
        }
    }

    /**
     * Bump hostMeasureEnvGen without sending EV_VIEWPORT immediately.
     * Any subsequent non-viewport turn whose response carries an older measureEnvGen
     * fails closed with AM_ABORT_VALIDATION and AM_ERR_MEASURE_ENV until a fresh
     * EV_VIEWPORT updates core.
     */
    public long invalidateMeasureEnvDeferred() {
        checkOwnerAndOpen();
        if (hostMeasureEnvGen + 1L >= AmProtocol.AM_ROLLOVER_LIMIT) {
            throw new IllegalStateException("measureEnvGen rollover limit reached");
        }
        hostMeasureEnvGen++;
        return hostMeasureEnvGen;
    }

    /**
     * Bump hostMeasureEnvGen and immediately trigger a reset EV_VIEWPORT when a
     * viewport has already been established (e.g. Android fontScale/config change).
     */
    public int invalidateMeasureEnv() {
        checkOwnerAndOpen();
        if (hostMeasureEnvGen + 1L >= AmProtocol.AM_ROLLOVER_LIMIT) {
            return AmProtocol.AM_ERR_INVALID;
        }
        hostMeasureEnvGen++;
        if (hasViewport && !turnInProgress && !applyInProgress) {
            return sendViewport(committedScaleQ4, lastViewportWQ4, lastViewportHQ4,
                lastSafeTopQ4, lastSafeBotQ4);
        }
        return AmProtocol.AM_OK;
    }

    /** Bump hostMeasureEnvGen and send a reset EV_VIEWPORT with updated scale/dimensions. */
    public int invalidateMeasureEnv(int displayScaleQ4, int widthQ4, int heightQ4,
                                    int safeTopQ4, int safeBotQ4) {
        checkOwnerAndOpen();
        if (hostMeasureEnvGen + 1L >= AmProtocol.AM_ROLLOVER_LIMIT) {
            return AmProtocol.AM_ERR_INVALID;
        }
        hostMeasureEnvGen++;
        return sendViewport(displayScaleQ4, widthQ4, heightQ4, safeTopQ4, safeBotQ4);
    }

    /** Send EV_VIEWPORT to bootstrap frame 0 or update viewport dimensions/scale. */
    public int sendViewport(int displayScaleQ4, int widthQ4, int heightQ4,
                            int safeTopQ4, int safeBotQ4) {
        checkOwnerAndOpen();
        boolean scaleChanged = (reconciler.getCommittedViewEpoch() > 0L)
            && (committedScaleQ4 != displayScaleQ4);
        boolean envChanged = scaleChanged || (hostMeasureEnvGen != committedMeasureEnvGen);
        long gen = (scaleChanged && hostMeasureEnvGen <= committedMeasureEnvGen)
            ? (hostMeasureEnvGen + 1L) : hostMeasureEnvGen;
        if (gen >= AmProtocol.AM_ROLLOVER_LIMIT) {
            return AmProtocol.AM_ERR_INVALID;
        }
        int flags = (envChanged && reconciler.getCommittedViewEpoch() > 0L)
            ? AmProtocol.AM_EV_FLAG_REQUEST_RESET : 0;
        byte[] amev = AmProtocol.encodeSingleEvent(
            reconciler.getCommittedViewEpoch(),
            reconciler.getCommittedFrameSeq(),
            flags,
            AmProtocol.EV_VIEWPORT,
            0L, 0L, 0L,
            displayScaleQ4,
            widthQ4, heightQ4, safeTopQ4, safeBotQ4,
            gen,
            null
        );
        int status = runTurnAtScale(amev, displayScaleQ4, gen);
        if (status == AmProtocol.AM_OK) {
            if (hostMeasureEnvGen < gen) {
                hostMeasureEnvGen = gen;
            }
            committedMeasureEnvGen = gen;
            committedScaleQ4 = displayScaleQ4;
            lastViewportWQ4 = widthQ4;
            lastViewportHQ4 = heightQ4;
            lastSafeTopQ4 = safeTopQ4;
            lastSafeBotQ4 = safeBotQ4;
            hasViewport = true;
        }
        return status;
    }

    /** Dispatch a user tap event (EV_TAP) on a mounted node and apply the resulting frame. */
    public int sendTap(long nodeId, long handlerId, long originViewEpoch) {
        checkOwnerAndOpen();
        long committedEpoch = reconciler.getCommittedViewEpoch();
        AlienViewReconciler.ShadowNode node = reconciler.getCommittedNode(nodeId);
        Long bound = (node != null) ? node.bindings.get(AmProtocol.EV_TAP) : null;
        if (committedEpoch <= 0L || originViewEpoch != committedEpoch
                || node == null || handlerId == 0L
                || bound == null || bound.longValue() != handlerId) {
            return AmProtocol.AM_ERR_STALE_EVENT;
        }
        byte[] amev = AmProtocol.encodeSingleEvent(
            committedEpoch,
            reconciler.getCommittedFrameSeq(),
            0,
            AmProtocol.EV_TAP,
            nodeId, handlerId, 0L,
            0L,
            0, 0, (int) originViewEpoch, 0,
            0L,
            null
        );
        return runTurn(amev);
    }

    /** Backward-compatible alias for sendTap(). */
    public int dispatchTap(long nodeId, long handlerId, long originViewEpoch) {
        return sendTap(nodeId, handlerId, originViewEpoch);
    }

    /** Dispatch EV_SCROLL using explicit provenance and auto-incremented monotonic sample_seq. */
    public int sendScroll(long nodeId, long handlerId, long scrollYQ4, int viewportHQ4,
                          int velocityQ4, long originViewEpoch, long originScrollGen) {
        return sendScroll(nodeId, handlerId, scrollYQ4, viewportHQ4, velocityQ4,
            originViewEpoch, originScrollGen, 0L);
    }

    /** Dispatch EV_SCROLL with full scroll provenance (bindIncarnation + originScrollGen). */
    public int sendScroll(long nodeId, long handlerId, long scrollYQ4, int viewportHQ4,
                          int velocityQ4, long originViewEpoch, long originScrollGen,
                          long bindIncarnation) {
        checkOwnerAndOpen();
        if (reconciler.getCommittedViewEpoch() > 0L
                && originViewEpoch != reconciler.getCommittedViewEpoch()) {
            staleScrollDropCount++;
            return AmProtocol.AM_OK;
        }
        AlienViewReconciler.ShadowNode node = reconciler.getCommittedNode(nodeId);
        ScrollTrack track = scrollTracks.get(nodeId);
        if (node != null && node.kind == AmProtocol.VIEW_LAZY_LIST && originScrollGen != node.scrollGen) {
            staleScrollDropCount++;
            return AmProtocol.AM_OK;
        }
        if (bindIncarnation != 0L && track != null && track.bindIncarnation != 0L
                && bindIncarnation != track.bindIncarnation) {
            staleScrollDropCount++;
            return AmProtocol.AM_OK;
        }
        if (track == null) {
            track = new ScrollTrack();
            track.listId = (node != null) ? node.listId : 0L;
            track.bindIncarnation = (bindIncarnation != 0L)
                ? bindIncarnation : backend.getScrollBindIncarnation(nodeId);
            track.scrollGen = originScrollGen;
            track.jumpSeq = (node != null) ? node.jumpSeq : 0L;
            track.committedLogicalScrollYQ4 = (node != null) ? node.committedScrollYQ4 : 0L;
            track.lastSampleSeq = 0L;
            scrollTracks.put(nodeId, track);
        } else if (track.scrollGen != originScrollGen) {
            track.scrollGen = originScrollGen;
            track.lastSampleSeq = 0L;
            track.hasPendingScroll = false;
        }
        long nextSeq = track.lastSampleSeq + 1L;
        if (nextSeq >= AmProtocol.AM_ROLLOVER_LIMIT) {
            return AmProtocol.AM_ERR_OVERFLOW;
        }
        track.pendingLogicalScrollYQ4 = scrollYQ4;
        track.pendingSampleSeq = nextSeq;
        track.hasPendingScroll = true;

        byte[] amev = AmProtocol.encodeSingleEvent(
            reconciler.getCommittedViewEpoch(),
            reconciler.getCommittedFrameSeq(),
            0,
            AmProtocol.EV_SCROLL,
            nodeId, handlerId, 0L,
            scrollYQ4,
            viewportHQ4, velocityQ4, (int) originViewEpoch, (int) originScrollGen,
            nextSeq,
            null
        );
        int status = runTurn(amev);
        if (status == AmProtocol.AM_OK) {
            track.lastSampleSeq = nextSeq;
            if (node != null && node.kind == AmProtocol.VIEW_SCROLL_VIEW && track.hasPendingScroll) {
                track.hasPendingScroll = false;
                track.committedLogicalScrollYQ4 = scrollYQ4;
                backend.ackScroll(nodeId, originScrollGen, nextSeq, scrollYQ4);
            }
        } else if (status < 0) {
            /* Retain pendingLogicalScroll across aborts (H-6) while restoring widget to last
             * committed scroll offset on deterministic core rejection (H-8). */
            backend.restoreCommittedScroll(nodeId, track.committedLogicalScrollYQ4);
        }
        return status;
    }

    /** Convenience scroll helper reading committed handler/viewEpoch/scrollGen/incarnation. */
    public int sendScroll(long nodeId, long scrollYQ4, int viewportHQ4, int velocityQ4) {
        checkOwnerAndOpen();
        AlienViewReconciler.ShadowNode node = reconciler.getCommittedNode(nodeId);
        ScrollTrack track = scrollTracks.get(nodeId);
        long handlerId = 0L;
        long scrollGen = 0L;
        if (node != null) {
            Long h = node.bindings.get(AmProtocol.EV_SCROLL);
            if (h != null) handlerId = h;
            scrollGen = node.scrollGen;
        }
        long inc = (track != null) ? track.bindIncarnation : backend.getScrollBindIncarnation(nodeId);
        return sendScroll(nodeId, handlerId, scrollYQ4, viewportHQ4, velocityQ4,
            reconciler.getCommittedViewEpoch(), scrollGen, inc);
    }

    /** Dispatch EV_TEXT_CHANGE with monotonic even host revision and divergence recovery. */
    public int sendTextChange(long nodeId, long handlerId, String newText, long originViewEpoch) {
        checkOwnerAndOpen();
        long committedEpoch = reconciler.getCommittedViewEpoch();
        AlienViewReconciler.ShadowNode node = reconciler.getCommittedNode(nodeId);
        Long bound = (node != null) ? node.bindings.get(AmProtocol.EV_TEXT_CHANGE) : null;
        if (committedEpoch <= 0L || originViewEpoch != committedEpoch
                || node == null || node.kind != AmProtocol.VIEW_TEXT_FIELD
                || handlerId == 0L || bound == null || bound.longValue() != handlerId) {
            restoreWidgetText(nodeId);
            return AmProtocol.AM_ERR_STALE_EVENT;
        }
        long maxSeen = getMaxTextRev(nodeId);
        long nextRev = (maxSeen + 2L) & ~1L;
        if (nextRev >= AmProtocol.AM_ROLLOVER_LIMIT) {
            byte[] resetAmev = AmProtocol.encodeEmptyAmev(
                committedEpoch,
                reconciler.getCommittedFrameSeq(),
                AmProtocol.AM_EV_FLAG_REQUEST_RESET);
            int rrc = runTurn(resetAmev);
            if (rrc != AmProtocol.AM_OK) {
                restoreWidgetText(nodeId);
                return rrc;
            }
            return AmProtocol.AM_ERR_STALE_EVENT;
        }
        String textStr = (newText != null) ? newText : "";
        byte[] amev = AmProtocol.encodeSingleEvent(
            reconciler.getCommittedViewEpoch(),
            reconciler.getCommittedFrameSeq(),
            0,
            AmProtocol.EV_TEXT_CHANGE,
            nodeId, handlerId, 0L,
            0L,
            (int) nextRev, 0, (int) originViewEpoch, 0,
            0L,
            textStr
        );
        int status = runTurn(amev);
        if (status == AmProtocol.AM_OK) {
            AlienViewReconciler.ShadowNode committed = reconciler.getCommittedNode(nodeId);
            if (reconciler.getCommittedViewEpoch() == originViewEpoch
                    && committed != null && committed.kind == AmProtocol.VIEW_TEXT_FIELD) {
                textMaxRevByNode.put(nodeId, Math.max(getMaxTextRev(nodeId), nextRev));
                if (committed.textRev <= nextRev) {
                    committedTextByNode.put(nodeId, textStr);
                    committed.text = textStr;
                    committed.textRev = nextRev;
                    backend.ackTextCommit(nodeId, textStr, nextRev);
                }
            }
        } else if (status < 0) {
            restoreWidgetText(nodeId);
        }
        return status;
    }

    /** Dispatch text submit (delivers EV_TEXT_CHANGE for final text, then EV_TAP if tap handler bound). */
    public int sendTextSubmit(long nodeId, long handlerId, String text, long originViewEpoch) {
        checkOwnerAndOpen();
        long committedEpoch = reconciler.getCommittedViewEpoch();
        AlienViewReconciler.ShadowNode node = reconciler.getCommittedNode(nodeId);
        if (committedEpoch <= 0L || originViewEpoch != committedEpoch
                || node == null || node.kind != AmProtocol.VIEW_TEXT_FIELD) {
            restoreWidgetText(nodeId);
            return AmProtocol.AM_ERR_STALE_EVENT;
        }
        Long tcHandler = node.bindings.get(AmProtocol.EV_TEXT_CHANGE);
        boolean hasTextChange = (tcHandler != null && tcHandler.longValue() != 0L);
        if (!hasTextChange && handlerId == 0L) {
            restoreWidgetText(nodeId);
            return AmProtocol.AM_ERR_STALE_EVENT;
        }
        if (hasTextChange) {
            int rc = sendTextChange(nodeId, tcHandler.longValue(), text, originViewEpoch);
            if (rc != AmProtocol.AM_OK) {
                return rc;
            }
        }
        if (handlerId != 0L) {
            int rc = sendTap(nodeId, handlerId, originViewEpoch);
            if (rc < 0 && !hasTextChange) {
                restoreWidgetText(nodeId);
            }
            return rc;
        }
        return AmProtocol.AM_OK;
    }

    /** Dispatch EV_TOGGLE on a mounted TOGGLE node with divergence recovery on rejection. */
    public int sendToggle(long nodeId, long handlerId, boolean checked, long originViewEpoch) {
        checkOwnerAndOpen();
        long committedEpoch = reconciler.getCommittedViewEpoch();
        AlienViewReconciler.ShadowNode node = reconciler.getCommittedNode(nodeId);
        Long bound = (node != null) ? node.bindings.get(AmProtocol.EV_TOGGLE) : null;
        if (committedEpoch <= 0L || originViewEpoch != committedEpoch
                || node == null || node.kind != AmProtocol.VIEW_TOGGLE
                || handlerId == 0L || bound == null || bound.longValue() != handlerId) {
            restoreWidgetToggle(nodeId);
            return AmProtocol.AM_ERR_STALE_EVENT;
        }
        byte[] amev = AmProtocol.encodeSingleEvent(
            committedEpoch,
            reconciler.getCommittedFrameSeq(),
            0,
            AmProtocol.EV_TOGGLE,
            nodeId, handlerId, 0L,
            0L,
            checked ? 1 : 0, 0, (int) originViewEpoch, 0,
            0L,
            null
        );
        int status = runTurn(amev);
        if (status < 0) {
            restoreWidgetToggle(nodeId);
        } else if (status == AmProtocol.AM_OK
                && reconciler.getCommittedViewEpoch() == originViewEpoch) {
            AlienViewReconciler.ShadowNode committed = reconciler.getCommittedNode(nodeId);
            if (committed != null && committed.kind == AmProtocol.VIEW_TOGGLE
                    && committed.checked != checked) {
                restoreWidgetToggle(nodeId);
            }
        }
        return status;
    }

    /** Dispatch EV_NAV_POP / EV_DISMISS_MODAL when a modal or nav screen is dismissed. */
    public int sendDismissModal(long nodeId, long handlerId, int resultingDepth, long originViewEpoch) {
        checkOwnerAndOpen();
        long committedEpoch = reconciler.getCommittedViewEpoch();
        if (committedEpoch <= 0L || originViewEpoch != committedEpoch) {
            return AmProtocol.AM_ERR_STALE_EVENT;
        }
        byte[] amev = AmProtocol.encodeSingleEvent(
            committedEpoch,
            reconciler.getCommittedFrameSeq(),
            0,
            AmProtocol.EV_DISMISS_MODAL,
            nodeId, handlerId, 0L,
            0L,
            resultingDepth, 0, (int) originViewEpoch, 0,
            0L,
            null
        );
        return runTurn(amev);
    }

    /** Read committed AMEF v1 effects (retryable until ackEffects()). */
    public byte[] readEffectsRaw() {
        checkOwnerAndOpen();
        return AlienJniBridge.nativeReadEffects(handle);
    }

    /** Decode committed AMEF v1 effects (retryable until ackEffects()). */
    public AmProtocol.AmEffectPacket readEffects() {
        return AmProtocol.decodeAmef(readEffectsRaw());
    }

    /** Acknowledge committed effects, unblocking the next step. */
    public int ackEffects() {
        checkOwnerAndOpen();
        return AlienJniBridge.nativeAckEffects(handle);
    }

    /** Execute a direct non-failing snapshot recovery reset (am_app_emit_recovery_reset). */
    public int emitRecoveryReset() {
        checkOwnerAndOpen();
        if (turnInProgress) {
            throw new IllegalStateException("nested mobile turn");
        }
        turnInProgress = true;
        try {
            return recoverFromSnapshotInternal();
        } finally {
            finishTurnCleanup();
        }
    }

    /** Execute one full transactional turn at the current committed display scale. */
    public int runTurn(byte[] amev) {
        return runTurnAtScale(amev, committedScaleQ4, hostMeasureEnvGen);
    }

    private int runTurnAtScale(byte[] amev, int targetScaleQ4, long expectedMeasureEnvGen) {
        checkOwnerAndOpen();
        if (turnInProgress) {
            throw new IllegalStateException("nested mobile turn");
        }
        turnInProgress = true;
        try {
            AlienJniBridge.StepResponse resp = AlienJniBridge.step(handle, amev);
            return finishTransaction(resp, targetScaleQ4, expectedMeasureEnvGen);
        } finally {
            finishTurnCleanup();
        }
    }

    private int finishTransaction(AlienJniBridge.StepResponse resp, int targetScaleQ4,
                                  long expectedMeasureEnvGen) {
        int rounds = 0;
        while (resp.status == AmProtocol.AM_STATUS_MEASURE_PENDING) {
            /* Sol H-1: Validate resp.measureEnvGen BEFORE replying to AMMQ. */
            if (resp.measureEnvGen != expectedMeasureEnvGen
                    || hostMeasureEnvGen > expectedMeasureEnvGen) {
                AlienJniBridge.nativeAbort(handle, resp.pendingToken, AmProtocol.AM_ABORT_VALIDATION);
                return AmProtocol.AM_ERR_MEASURE_ENV;
            }
            if (++rounds > 16) {
                AlienJniBridge.nativeAbort(handle, resp.pendingToken, AmProtocol.AM_ABORT_VALIDATION);
                return AmProtocol.AM_ERR_INVALID;
            }
            byte[] ammr;
            try {
                ammr = fulfillMeasures(resp.payload, resp.pendingToken, resp.round, expectedMeasureEnvGen);
            } catch (MeasureEnvMismatchException e) {
                AlienJniBridge.nativeAbort(handle, resp.pendingToken, AmProtocol.AM_ABORT_VALIDATION);
                return AmProtocol.AM_ERR_MEASURE_ENV;
            } catch (RuntimeException e) {
                AlienJniBridge.nativeAbort(handle, resp.pendingToken, AmProtocol.AM_ABORT_VALIDATION);
                throw e;
            }
            resp = AlienJniBridge.provideMeasures(handle, resp.pendingToken, ammr);
        }

        if (resp.status != AmProtocol.AM_STATUS_PATCH_PENDING) {
            return resp.status;
        }

        /* Sol H-1: Validate resp.measureEnvGen BEFORE Pass 1 or touching backend. */
        if (resp.measureEnvGen != expectedMeasureEnvGen
                || hostMeasureEnvGen > expectedMeasureEnvGen) {
            AlienJniBridge.nativeAbort(handle, resp.pendingToken, AmProtocol.AM_ABORT_VALIDATION);
            return AmProtocol.AM_ERR_MEASURE_ENV;
        }

        /* Pass 1: validate entire AMBP packet before touching native views. */
        AlienViewReconciler.ValidatedPatch validated;
        try {
            validated = reconciler.validatePatch(resp.payload, targetScaleQ4);
        } catch (AlienViewReconciler.PatchValidationException e) {
            AlienJniBridge.nativeAbort(handle, resp.pendingToken, AmProtocol.AM_ABORT_VALIDATION);
            throw e;
        }

        /* Pass 2: apply validated ops under apply_in_progress guard, then commit. */
        int guard = AlienJniBridge.nativeSetApplyInProgress(handle, true);
        if (guard != AmProtocol.AM_OK) {
            AlienJniBridge.nativeAbort(handle, resp.pendingToken, AmProtocol.AM_ABORT_VALIDATION);
            return guard;
        }
        applyInProgress = true;
        RuntimeException applyFailure = null;
        try {
            reconciler.applyValidated(validated, backend);
        } catch (RuntimeException e) {
            applyFailure = e;
            lastApplyError = e;
            try {
                backend.clearAll();
            } catch (RuntimeException cleanup) {
                if (cleanup != e) e.addSuppressed(cleanup);
            } finally {
                reconciler.resetShadow();
                scrollTracks.clear();
                textMaxRevByNode.clear();
                committedTextByNode.clear();
                committedCheckedByNode.clear();
                AlienJniBridge.nativeAbort(handle, resp.pendingToken, AmProtocol.AM_ABORT_HOST_RESET);
            }
        } finally {
            applyInProgress = false;
            AlienJniBridge.nativeSetApplyInProgress(handle, false);
        }

        if (applyFailure != null) {
            if (!closeRequested && autoRecoverOnApplyFailure) {
                int recRc = recoverFromSnapshotInternal();
                if (recRc == AmProtocol.AM_OK) {
                    recoveryCount++;
                    return AmProtocol.AM_ERR_DISPATCH_FAILED;
                }
            }
            throw applyFailure;
        }

        if (closeRequested) {
            /* Deferred destroy fired mid-apply; nativeSetApplyInProgress(false) already freed AmApp. */
            return AmProtocol.AM_OK;
        }

        int commitRc = AlienJniBridge.nativeCommit(handle, resp.pendingToken);
        if (commitRc != AmProtocol.AM_OK) {
            return commitRc;
        }

        activeCodeEpoch = resp.codeEpoch;
        committedMeasureEnvGen = resp.measureEnvGen;
        syncCommittedStateAfterCommit(resp, validated);

        /* Read and optionally acknowledge any committed AMEF effects. */
        byte[] rawEff = AlienJniBridge.nativeReadEffects(handle);
        if (rawEff != null && rawEff.length > 0) {
            AmProtocol.AmEffectPacket pkt = AmProtocol.decodeAmef(rawEff);
            lastEffects = pkt;
            if (effectHandler != null) {
                effectHandler.onEffects(pkt);
            }
            if (autoAckEffects) {
                int ackRc = AlienJniBridge.nativeAckEffects(handle);
                if (ackRc != AmProtocol.AM_OK) {
                    return ackRc;
                }
            }
        }
        return AmProtocol.AM_OK;
    }

    private int recoverFromSnapshotInternal() {
        AlienJniBridge.StepResponse rec = AlienJniBridge.emitRecoveryReset(handle);
        if (rec.status != AmProtocol.AM_STATUS_PATCH_PENDING) {
            return rec.status;
        }
        if (rec.measureEnvGen != hostMeasureEnvGen) {
            AlienJniBridge.nativeAbort(handle, rec.pendingToken, AmProtocol.AM_ABORT_VALIDATION);
            return AmProtocol.AM_ERR_MEASURE_ENV;
        }
        AlienViewReconciler.ValidatedPatch validated;
        try {
            validated = reconciler.validatePatch(rec.payload, committedScaleQ4);
        } catch (AlienViewReconciler.PatchValidationException e) {
            AlienJniBridge.nativeAbort(handle, rec.pendingToken, AmProtocol.AM_ABORT_VALIDATION);
            return AmProtocol.AM_ERR_INVALID;
        }
        int guard = AlienJniBridge.nativeSetApplyInProgress(handle, true);
        if (guard != AmProtocol.AM_OK) {
            AlienJniBridge.nativeAbort(handle, rec.pendingToken, AmProtocol.AM_ABORT_VALIDATION);
            return guard;
        }
        applyInProgress = true;
        try {
            reconciler.applyValidated(validated, backend);
        } catch (RuntimeException e) {
            reconciler.resetShadow();
            AlienJniBridge.nativeAbort(handle, rec.pendingToken, AmProtocol.AM_ABORT_HOST_RESET);
            return AmProtocol.AM_ERR_DISPATCH_FAILED;
        } finally {
            applyInProgress = false;
            AlienJniBridge.nativeSetApplyInProgress(handle, false);
        }
        if (closeRequested) {
            return AmProtocol.AM_OK;
        }
        int commitRc = AlienJniBridge.nativeCommit(handle, rec.pendingToken);
        if (commitRc == AmProtocol.AM_OK) {
            committedMeasureEnvGen = rec.measureEnvGen;
            syncCommittedStateAfterCommit(rec, validated);
        }
        return commitRc;
    }

    private void syncCommittedStateAfterCommit(AlienJniBridge.StepResponse resp,
                                               AlienViewReconciler.ValidatedPatch validated) {
        boolean isFullReset = validated.header.isFullReset();
        if (isFullReset) {
            scrollTracks.clear();
            textMaxRevByNode.clear();
            committedTextByNode.clear();
            committedCheckedByNode.clear();
        }
        Map<Long, AlienViewReconciler.ShadowNode> live = reconciler.getCommittedNodesView();
        for (AlienViewReconciler.ShadowNode n : live.values()) {
            if (n.kind == AmProtocol.VIEW_LAZY_LIST || n.kind == AmProtocol.VIEW_SCROLL_VIEW) {
                ScrollTrack t = scrollTracks.get(n.id);
                if (t == null) {
                    t = new ScrollTrack();
                    scrollTracks.put(n.id, t);
                }
                t.listId = n.listId;
                t.bindIncarnation = backend.getScrollBindIncarnation(n.id);
                if (n.kind == AmProtocol.VIEW_LAZY_LIST) {
                    if (t.scrollGen != n.scrollGen) {
                        t.scrollGen = n.scrollGen;
                        t.lastSampleSeq = 0L;
                        t.hasPendingScroll = false;
                    }
                    t.jumpSeq = n.jumpSeq;
                    if (isFullReset || validated.listWindowUpdated.contains(n.id)) {
                        t.committedLogicalScrollYQ4 = n.restoreScrollYQ4;
                        n.committedScrollYQ4 = n.restoreScrollYQ4;
                    }
                } else {
                    t.committedLogicalScrollYQ4 = n.committedScrollYQ4;
                }
            } else if (n.kind == AmProtocol.VIEW_TEXT_FIELD) {
                Long prevRev = textMaxRevByNode.get(n.id);
                if (prevRev == null || n.textRev >= prevRev) {
                    textMaxRevByNode.put(n.id, n.textRev);
                    committedTextByNode.put(n.id, n.text);
                }
            } else if (n.kind == AmProtocol.VIEW_TOGGLE) {
                committedCheckedByNode.put(n.id, n.checked);
            }
        }

        /* Retire pendingLogicalScroll ONLY on committed core ScrollAckReceipts (Sol H-6). */
        if (resp.committedScrollAcks != null) {
            for (AlienJniBridge.ScrollAckReceipt ack : resp.committedScrollAcks) {
                if (ack == null) continue;
                for (Map.Entry<Long, ScrollTrack> e : scrollTracks.entrySet()) {
                    ScrollTrack t = e.getValue();
                    if (t.listId == ack.listId && t.scrollGen == ack.originScrollGen) {
                        if (t.hasPendingScroll && ack.sampleSeq >= t.pendingSampleSeq) {
                            t.hasPendingScroll = false;
                            AlienViewReconciler.ShadowNode sn = live.get(e.getKey());
                            long committedY = t.pendingLogicalScrollYQ4;
                            if (sn != null) {
                                if (validated.listWindowUpdated.contains(sn.id)) {
                                    committedY = sn.restoreScrollYQ4;
                                } else {
                                    long maxScroll = Math.max(0L, sn.contentHQ4 - sn.hQ4);
                                    committedY = AmProtocol.clampLong(committedY, 0L, maxScroll);
                                }
                                sn.committedScrollYQ4 = committedY;
                            }
                            t.committedLogicalScrollYQ4 = committedY;
                            backend.ackScroll(e.getKey(), ack.originScrollGen, ack.sampleSeq, committedY);
                        }
                    }
                }
            }
        }

        if (resp.committedTextRevs != null) {
            for (AlienJniBridge.TextRevReceipt tr : resp.committedTextRevs) {
                if (tr == null) continue;
                for (AlienViewReconciler.ShadowNode n : live.values()) {
                    if (n.kind == AmProtocol.VIEW_TEXT_FIELD && n.fieldId == tr.fieldId) {
                        long cur = getMaxTextRev(n.id);
                        if (tr.rev > cur) {
                            textMaxRevByNode.put(n.id, tr.rev);
                        }
                    }
                }
            }
        }

        /* Prune tracking entries for destroyed nodes. */
        pruneDeadKeys(scrollTracks, live);
        pruneDeadKeys(textMaxRevByNode, live);
        pruneDeadKeys(committedTextByNode, live);
        pruneDeadKeys(committedCheckedByNode, live);
    }

    private static <V> void pruneDeadKeys(Map<Long, V> map, Map<Long, AlienViewReconciler.ShadowNode> live) {
        Iterator<Map.Entry<Long, V>> it = map.entrySet().iterator();
        while (it.hasNext()) {
            if (!live.containsKey(it.next().getKey())) {
                it.remove();
            }
        }
    }

    private void restoreWidgetText(long nodeId) {
        String committed = committedTextByNode.get(nodeId);
        if (committed == null) {
            AlienViewReconciler.ShadowNode n = reconciler.getCommittedNode(nodeId);
            committed = (n != null) ? n.text : null;
        }
        backend.restoreCommittedText(nodeId, committed);
    }

    private void restoreWidgetToggle(long nodeId) {
        Boolean committed = committedCheckedByNode.get(nodeId);
        if (committed != null) {
            backend.restoreCommittedToggle(nodeId, committed);
            return;
        }
        AlienViewReconciler.ShadowNode n = reconciler.getCommittedNode(nodeId);
        if (n != null) {
            backend.restoreCommittedToggle(nodeId, n.checked);
        } else {
            backend.restoreCommittedToggle(nodeId);
        }
    }

    private long getMaxTextRev(long nodeId) {
        Long v = textMaxRevByNode.get(nodeId);
        if (v != null) {
            return v;
        }
        AlienViewReconciler.ShadowNode n = reconciler.getCommittedNode(nodeId);
        return (n != null) ? n.textRev : 0L;
    }

    private static final class MeasureEnvMismatchException extends RuntimeException {
        private static final long serialVersionUID = 1L;
        MeasureEnvMismatchException(String msg) {
            super(msg);
        }
    }

    /** Decode AMMQ v1, verify envGen/token/round, measure each request, and encode AMMR v1. */
    private byte[] fulfillMeasures(byte[] ammq, long expectedToken, int expectedRound,
                                   long expectedMeasureEnvGen) {
        if (ammq == null || ammq.length < AmProtocol.AM_AMMQ_HDR_SIZE) {
            throw new IllegalArgumentException("Truncated AMMQ header");
        }
        int magic = AmProtocol.rdI32(ammq, 0);
        if (magic != AmProtocol.AM_MAGIC_AMMQ) {
            throw new IllegalArgumentException("Bad AMMQ magic");
        }
        int version = AmProtocol.rdU16(ammq, 4);
        int round = AmProtocol.rdU16(ammq, 6);
        long pendingToken = AmProtocol.rdI64(ammq, 8);
        long envGen = AmProtocol.rdU32(ammq, 16);
        long reqCountLong = AmProtocol.rdU32(ammq, 20);
        if (version != AmProtocol.AM_PROTO_VERSION || reqCountLong > AmProtocol.AM_MAX_MEASURE_BATCH) {
            throw new IllegalArgumentException("Invalid AMMQ header fields");
        }
        if (pendingToken != expectedToken || round != expectedRound) {
            throw new IllegalArgumentException("AMMQ token/round mismatch");
        }
        if (envGen != expectedMeasureEnvGen || hostMeasureEnvGen > expectedMeasureEnvGen) {
            throw new MeasureEnvMismatchException(
                "AMMQ measureEnvGen mismatch: got " + envGen + " expected " + expectedMeasureEnvGen);
        }
        int reqCount = (int) reqCountLong;

        byte[] ammr = new byte[AmProtocol.AM_AMMR_HDR_SIZE + reqCount * 12];
        AmProtocol.wrU32(ammr, 0, AmProtocol.AM_MAGIC_AMMR & 0xFFFFFFFFL);
        AmProtocol.wrU16(ammr, 4, AmProtocol.AM_PROTO_VERSION);
        AmProtocol.wrU16(ammr, 6, round);
        AmProtocol.wrI64(ammr, 8, pendingToken);
        AmProtocol.wrU32(ammr, 16, envGen);
        AmProtocol.wrU32(ammr, 20, reqCount);

        int pos = AmProtocol.AM_AMMQ_HDR_SIZE;
        int outPos = AmProtocol.AM_AMMR_HDR_SIZE;
        for (int i = 0; i < reqCount; i++) {
            if (pos > ammq.length - 20) {
                throw new IllegalArgumentException("Truncated AMMQ record");
            }
            long reqId = AmProtocol.rdU32(ammq, pos);
            int fontId = AmProtocol.rdU16(ammq, pos + 4);
            int fontWeight = AmProtocol.rdU16(ammq, pos + 6);
            int fontSizeQ4 = AmProtocol.rdI32(ammq, pos + 8);
            int maxWQ4 = AmProtocol.rdI32(ammq, pos + 12);
            int maxLines = AmProtocol.rdU16(ammq, pos + 16);
            int textLen = AmProtocol.rdU16(ammq, pos + 18);
            pos += 20;
            if (pos > ammq.length - textLen) {
                throw new IllegalArgumentException("Truncated AMMQ text bytes");
            }
            String text = AmProtocol.decodeUtf8Strict(ammq, pos, textLen);
            pos += textLen;

            AlienViewBackend.MeasuredSize sz = backend.measureText(
                fontId, fontWeight, fontSizeQ4, maxWQ4, maxLines, text);
            AmProtocol.wrU32(ammr, outPos, reqId);
            AmProtocol.wrI32(ammr, outPos + 4, Math.max(0, sz.wQ4));
            AmProtocol.wrI32(ammr, outPos + 8, Math.max(0, sz.hQ4));
            outPos += 12;
        }
        if (pos != ammq.length) {
            throw new IllegalArgumentException("Trailing bytes in AMMQ payload");
        }
        return ammr;
    }

    /** Encode a 1-record AMEV v1 packet (0-byte string payload). */
    public static byte[] encodeSingleEvent(long viewEpoch, long lastFrameSeq, int flags,
                                           int kind, long targetNodeId, long handlerId,
                                           long timestampMs, long arg0,
                                           int arg1, int arg2, int arg3, int arg4,
                                           long auxSeq) {
        return AmProtocol.encodeSingleEvent(
            viewEpoch, lastFrameSeq, flags, kind, targetNodeId, handlerId,
            timestampMs, arg0, arg1, arg2, arg3, arg4, auxSeq, null);
    }

    private void finishTurnCleanup() {
        turnInProgress = false;
        if (closeRequested && !closed) {
            closed = true;
            if (handle != 0L) {
                /* May already have been destroyed when apply_in_progress cleared; idempotent. */
                AlienJniBridge.nativeDestroy(handle);
                handle = 0L;
            }
            clearBackendListeners();
            backend.clearAll();
            reconciler.resetShadow();
        }
    }

    @Override
    public void close() {
        if (!closed && handle != 0L) {
            checkOwner();
            if (turnInProgress || applyInProgress) {
                closeRequested = true;
                /* Register deferred destroy in C handle table without freeing mid-apply. */
                AlienJniBridge.nativeDestroy(handle);
                return;
            }
            closed = true;
            AlienJniBridge.nativeDestroy(handle);
            handle = 0L;
            clearBackendListeners();
            backend.clearAll();
            reconciler.resetShadow();
        }
    }

    public boolean isClosed() {
        return closed;
    }

    private void checkOwner() {
        if (Thread.currentThread() != ownerThread) {
            throw new IllegalStateException("AlienMobileHost must be accessed on its owner UI thread");
        }
    }

    private void checkOwnerAndOpen() {
        checkOwner();
        if (closed || handle == 0L) {
            throw new IllegalStateException("AlienMobileHost is closed");
        }
    }
}
