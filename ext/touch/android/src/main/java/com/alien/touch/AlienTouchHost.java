package com.alien.touch;

import java.util.Set;
import java.util.concurrent.atomic.AtomicLong;

/**
 * Full Android host coordinator bridging AlienJniBridge, AlienViewReconciler,
 * AlienViewBackend, AMEV v1 encoding, AMMQ/AMMR synchronous measurement, AMEF v1
 * effect delivery/acknowledgment, automatic Pass-2 abort + recovery reset, and
 * apply_in_progress / deferred_destroy reentrancy safety.
 *
 * Uses reusable owner-thread scratch buffers and unboxed O(1) tracking maps to
 * minimize per-frame JNI array copies and GC allocations on hot paths.
 *
 * All methods must be invoked on the owner thread that constructed the host.
 */
public final class AlienTouchHost implements AutoCloseable {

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

    private static final AtomicLong NEXT_INSTANCE_GEN = new AtomicLong(1L);

    private final long instanceGen;
    private final Thread ownerThread;
    private final AlienViewBackend backend;
    private final AlienViewReconciler reconciler;
    private final AlienInsetsTracker insetsTracker = new AlienInsetsTracker();
    private final AlienDeepLinkQueue deepLinkQueue;
    private final AmProtocol.LongSet outstandingRefreshNodes = new AmProtocol.LongSet(4);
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

    /* Owner-thread reusable scratch buffers (zero per-frame JNI/encoding allocations). */
    private final long[] scratchMeta = new long[AlienJniBridge.META_EXT_LEN];
    private final int[] scratchReceipts = new int[AlienJniBridge.RECEIPTS_BUF_LEN];
    private final int[] scratchEffectLen = new int[1];
    private byte[] scratchPayload = new byte[16384];
    private byte[] scratchAmev = new byte[256];
    private byte[] scratchAmmr = new byte[AmProtocol.AM_AMMR_HDR_SIZE + 64 * 12];

    /* Unboxed O(1) per-node tracking tables. */
    private final AmProtocol.LongObjMap<ScrollTrack> scrollTracks = new AmProtocol.LongObjMap<ScrollTrack>(8);
    private final AmProtocol.LongLongMap textMaxRevByNode = new AmProtocol.LongLongMap(8);
    private final AmProtocol.LongObjMap<String> committedTextByNode = new AmProtocol.LongObjMap<String>(8);
    private final AmProtocol.LongObjMap<Boolean> committedCheckedByNode = new AmProtocol.LongObjMap<Boolean>(8);

    public AlienTouchHost(int hostPolicyMask, AlienViewBackend backend) {
        this(hostPolicyMask, backend, AlienJniBridge.SLAB_TIER_MAX, AmProtocol.PROFILE_LEGACY_V1);
    }

    public AlienTouchHost(int hostPolicyMask, AlienViewBackend backend, int slabTier) {
        this(hostPolicyMask, backend, slabTier, AmProtocol.PROFILE_LEGACY_V1);
    }

    /** Create a host with explicit AmSlabConfig tier and AmProfile (0=LEGACY, 1=WAVE3, 2=UI_V1). */
    public AlienTouchHost(int hostPolicyMask, AlienViewBackend backend, int slabTier, int profile) {
        if (backend == null) {
            throw new IllegalArgumentException("backend must not be null");
        }
        if (!AmProtocol.isValidProfile(profile)) {
            throw new IllegalArgumentException("Invalid profile: " + profile);
        }
        this.instanceGen = NEXT_INSTANCE_GEN.getAndIncrement();
        this.deepLinkQueue = new AlienDeepLinkQueue(this.instanceGen, null);
        this.ownerThread = Thread.currentThread();
        this.backend = backend;
        this.reconciler = new AlienViewReconciler(profile);
        this.handle = (profile == AmProtocol.PROFILE_LEGACY_V1)
            ? AlienJniBridge.nativeCreateWithTier(hostPolicyMask, slabTier)
            : AlienJniBridge.nativeCreateWithTierProfile(hostPolicyMask, slabTier, profile);
        if (this.handle == 0L) {
            throw new IllegalStateException("am_app_create failed (handle == 0)");
        }
        try {
            backend.setProfile(profile);
            installBackendListeners();
        } catch (RuntimeException | Error e) {
            try {
                closeNow();
            } catch (RuntimeException | Error cleanup) {
                if (cleanup != e) e.addSuppressed(cleanup);
            }
            throw e;
        }
    }

    public int getProfile() {
        return reconciler.getProfile();
    }

    /* The UI loop cannot deliver new user input during a synchronous turn.
     * Suppress callbacks emitted synchronously by backend mutations/measurement. */
    private boolean canDispatchBackendEvent() {
        return !turnInProgress && !applyInProgress && !closed;
    }

    private void installBackendListeners() {
        backend.setTapListener(new AlienViewBackend.TapListener() {
            @Override
            public void onTap(long nodeId, long handlerId, long viewEpoch) {
                if (canDispatchBackendEvent()) {
                    sendTap(nodeId, handlerId, viewEpoch);
                }
            }
        });
        backend.setScrollListener(new AlienViewBackend.ScrollListener() {
            @Override
            public void onScroll(long nodeId, long handlerId, long scrollYQ4, int viewportHQ4,
                                 int velocityQ4, long viewEpoch, long scrollGen, long bindIncarnation) {
                if (canDispatchBackendEvent()) {
                    sendScroll(nodeId, handlerId, scrollYQ4, viewportHQ4, velocityQ4,
                        viewEpoch, scrollGen, bindIncarnation);
                }
            }
        });
        backend.setTextChangeListener(new AlienViewBackend.TextChangeListener() {
            @Override
            public void onTextChange(long nodeId, long handlerId, String newText, long viewEpoch) {
                if (canDispatchBackendEvent()) {
                    sendTextChange(nodeId, handlerId, newText, viewEpoch);
                }
            }
        });
        backend.setTextSubmitListener(new AlienViewBackend.TextSubmitListener() {
            @Override
            public void onTextSubmit(long nodeId, long handlerId, String text, long viewEpoch) {
                if (canDispatchBackendEvent()) {
                    sendTextSubmit(nodeId, handlerId, text, viewEpoch);
                }
            }
        });
        backend.setToggleListener(new AlienViewBackend.ToggleListener() {
            @Override
            public void onToggle(long nodeId, long handlerId, boolean checked, long viewEpoch) {
                if (canDispatchBackendEvent()) {
                    sendToggle(nodeId, handlerId, checked, viewEpoch);
                }
            }
        });
        backend.setDismissModalListener(new AlienViewBackend.DismissModalListener() {
            @Override
            public void onDismissModal(long nodeId, long handlerId, int resultingDepth, long viewEpoch) {
                if (canDispatchBackendEvent()) {
                    sendDismissModal(nodeId, handlerId, resultingDepth, viewEpoch);
                }
            }
        });
        backend.setLongPressListener(new AlienViewBackend.LongPressListener() {
            @Override
            public void onLongPress(long nodeId, long handlerId, long viewEpoch) {
                if (canDispatchBackendEvent()) {
                    sendLongPress(nodeId, handlerId, viewEpoch);
                }
            }
        });
        backend.setSwipeListener(new AlienViewBackend.SwipeListener() {
            @Override
            public void onSwipe(long nodeId, long handlerId, int direction, int dxQ4, int dyQ4,
                                int elapsedMs, long viewEpoch) {
                if (canDispatchBackendEvent()) {
                    sendSwipe(nodeId, handlerId, direction, dxQ4, dyQ4, elapsedMs, viewEpoch);
                }
            }
        });
        backend.setRefreshListener(new AlienViewBackend.RefreshListener() {
            @Override
            public void onRefresh(long nodeId, long handlerId, int pullQ4, long viewEpoch) {
                if (canDispatchBackendEvent()) {
                    sendRefresh(nodeId, handlerId, pullQ4, viewEpoch);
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
        backend.setLongPressListener(null);
        backend.setSwipeListener(null);
        backend.setRefreshListener(null);
    }

    private void clearTrackingTables() {
        scrollTracks.clear();
        textMaxRevByNode.clear();
        committedTextByNode.clear();
        committedCheckedByNode.clear();
        outstandingRefreshNodes.clear();
    }

    public long getInstanceGen() {
        return instanceGen;
    }

    public AlienInsetsTracker getInsetsTracker() {
        return insetsTracker;
    }

    public AlienDeepLinkQueue getDeepLinkQueue() {
        return deepLinkQueue;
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

    /** Bind the fixed-linked embedded AOT module (Wave 3 / AOT-only release admission). */
    public int bindEmbeddedAot() {
        checkOwnerAndOpen();
        return AlienJniBridge.nativeBindEmbeddedAot(handle);
    }

    /** Dev-only transactional hot reload (omitted in release builds). */
    public int hotReload(byte[] ambc) {
        return hotReload(ambc, null);
    }

    /** Dev-only transactional hot reload with optional pending viewport AMEV payload. */
    public int hotReload(byte[] ambc, byte[] optViewportAmev) {
        checkOwnerAndOpen();
        if (turnInProgress) return AmProtocol.AM_ERR_BUSY;
        turnInProgress = true;
        try {
            byte[] payload = AlienJniBridge.nativeHotReload(
                handle, ambc, optViewportAmev, scratchMeta, scratchReceipts);
            int payloadLen = (payload != null) ? payload.length : 0;
            scratchMeta[AlienJniBridge.META_PAYLOAD_LEN] = payloadLen;
            return finishTransactionScratch(payload, payloadLen, committedScaleQ4, hostMeasureEnvGen);
        } finally {
            finishTurnCleanup();
        }
    }

    /** Dev-only live reload flags mirroring ext/touch/core/am_runtime.h AM_RELOAD_FLAG_*. */
    public static final int RELOAD_FLAG_DIFF = 1;
    public static final int RELOAD_FLAG_AUTO_MIGRATE = 2;
    public static final int RELOAD_FLAG_FORCE_RESET = 4;

    /** Dev-only differential hot reload (preserves live views when State schema is unchanged). */
    public int hotReloadDiff(byte[] ambc) {
        return hotReloadDiff(ambc, null);
    }

    public int hotReloadDiff(byte[] ambc, byte[] optViewportAmev) {
        checkOwnerAndOpen();
        if (turnInProgress) return AmProtocol.AM_ERR_BUSY;
        turnInProgress = true;
        try {
            byte[] payload = AlienJniBridge.nativeHotReloadDiff(
                handle, ambc, optViewportAmev, scratchMeta, scratchReceipts);
            int payloadLen = (payload != null) ? payload.length : 0;
            scratchMeta[AlienJniBridge.META_PAYLOAD_LEN] = payloadLen;
            return finishTransactionScratch(payload, payloadLen, committedScaleQ4, hostMeasureEnvGen);
        } finally {
            finishTurnCleanup();
        }
    }

    /** Dev-only live hot reload supporting diff + structural field-name State auto-migration. */
    public int hotReloadLive(byte[] ambc, int flags) {
        return hotReloadLive(ambc, null, flags);
    }

    public int hotReloadLive(byte[] ambc, byte[] optViewportAmev, int flags) {
        checkOwnerAndOpen();
        if (turnInProgress) return AmProtocol.AM_ERR_BUSY;
        turnInProgress = true;
        try {
            byte[] payload = AlienJniBridge.nativeHotReloadLive(
                handle, ambc, optViewportAmev, flags, scratchMeta, scratchReceipts);
            int payloadLen = (payload != null) ? payload.length : 0;
            scratchMeta[AlienJniBridge.META_PAYLOAD_LEN] = payloadLen;
            return finishTransactionScratch(payload, payloadLen, committedScaleQ4, hostMeasureEnvGen);
        } finally {
            finishTurnCleanup();
        }
    }

    /** Dev-only AMDP v1 delta applicator returning rebuilt full AMBC bytes, or null on error. */
    public static byte[] applyDeltaAmdp(byte[] baseAmbc, byte[] amdp) {
        return AlienJniBridge.nativeApplyDeltaAmdp(baseAmbc, amdp);
    }

    /**
     * Dev-only AmDevTape: checkpoint the committed State and record every committed
     * gesture turn (up to 64) so hotReloadReplayTape can re-run them on edited code.
     */
    public int startGestureTape() {
        checkOwnerAndOpen();
        if (turnInProgress) return AmProtocol.AM_ERR_BUSY;
        return AlienJniBridge.nativeTapeStart(handle);
    }

    /** Dev-only: stop recording gestures; the recorded tape stays replayable. */
    public int stopGestureTape() {
        checkOwnerAndOpen();
        if (turnInProgress) return AmProtocol.AM_ERR_BUSY;
        return AlienJniBridge.nativeTapeStop(handle);
    }

    /** Dev-only: number of recorded gesture turns (0 when no tape was started). */
    public int gestureTapeCount() {
        checkOwnerAndOpen();
        if (turnInProgress) return 0;
        int n = AlienJniBridge.nativeTapeCount(handle);
        return n < 0 ? 0 : n;
    }

    /**
     * Dev-only: replay the checkpoint and recorded gestures through the new AMBC's
     * update() and apply the final patch; a trapping turn rolls back to the prior frame.
     * Pass RELOAD_FLAG_DIFF | RELOAD_FLAG_AUTO_MIGRATE to survive State schema edits.
     */
    public int hotReloadReplayTape(byte[] ambc, int flags) {
        checkOwnerAndOpen();
        if (turnInProgress) return AmProtocol.AM_ERR_BUSY;
        turnInProgress = true;
        try {
            byte[] payload = AlienJniBridge.nativeTapeReplayReload(
                handle, ambc, flags, scratchMeta, scratchReceipts);
            int payloadLen = (payload != null) ? payload.length : 0;
            scratchMeta[AlienJniBridge.META_PAYLOAD_LEN] = payloadLen;
            return finishTransactionScratch(payload, payloadLen, committedScaleQ4, hostMeasureEnvGen);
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
        insetsTracker.syncMinimumGen(hostMeasureEnvGen);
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
        insetsTracker.syncMinimumGen(hostMeasureEnvGen);
        if (hasViewport && !turnInProgress && !applyInProgress) {
            if (reconciler.getProfile() == AmProtocol.PROFILE_WAVE3_V1 && insetsTracker.getCommitted() != null) {
                AlienInsetsTracker.Env c = insetsTracker.getCommitted();
                return sendViewportAndInsets(c.scaleQ4, c.wQ4, c.hQ4,
                    c.safeTopQ4, c.safeBottomQ4, c.safeLeftQ4, c.safeRightQ4, c.keyboardBottomQ4);
            }
            return sendViewport(committedScaleQ4, lastViewportWQ4, lastViewportHQ4,
                lastSafeTopQ4, lastSafeBotQ4);
        }
        return AmProtocol.AM_OK;
    }

    /** Bump hostMeasureEnvGen and send a reset EV_VIEWPORT with updated scale/dimensions. */
    public int invalidateMeasureEnv(int displayScaleQ4, int widthQ4, int heightQ4,
                                    int safeTopQ4, int safeBotQ4) {
        checkOwnerAndOpen();
        if (turnInProgress) return AmProtocol.AM_ERR_BUSY;
        if (hostMeasureEnvGen + 1L >= AmProtocol.AM_ROLLOVER_LIMIT) {
            return AmProtocol.AM_ERR_INVALID;
        }
        hostMeasureEnvGen++;
        insetsTracker.syncMinimumGen(hostMeasureEnvGen);
        return sendViewport(displayScaleQ4, widthQ4, heightQ4, safeTopQ4, safeBotQ4);
    }

    /** Encode a 1-record AMEV into scratchAmev (growing if needed) and return written length. */
    private int encodeSingleEventScratch(long viewEpoch, long lastFrameSeq, int flags,
                                         int kind, long targetNodeId, long handlerId,
                                         long timestampMs, long arg0,
                                         int arg1, int arg2, int arg3, int arg4,
                                         long auxSeq, String optUtf8Text) {
        byte[] strBytes = (optUtf8Text == null || optUtf8Text.isEmpty())
            ? null : AmProtocol.encodeUtf8(optUtf8Text);
        int len = AmProtocol.encodeSingleEventInto(
            scratchAmev, viewEpoch, lastFrameSeq, flags, kind, targetNodeId, handlerId,
            timestampMs, arg0, arg1, arg2, arg3, arg4, auxSeq, strBytes);
        if (len < 0) {
            int need = -len;
            scratchAmev = new byte[Math.max(need, scratchAmev.length * 2)];
            len = AmProtocol.encodeSingleEventInto(
                scratchAmev, viewEpoch, lastFrameSeq, flags, kind, targetNodeId, handlerId,
                timestampMs, arg0, arg1, arg2, arg3, arg4, auxSeq, strBytes);
        }
        return len;
    }

    /** Send EV_VIEWPORT to bootstrap frame 0 or update viewport dimensions/scale. */
    public int sendViewport(int displayScaleQ4, int widthQ4, int heightQ4,
                            int safeTopQ4, int safeBotQ4) {
        checkOwnerAndOpen();
        if (turnInProgress) return AmProtocol.AM_ERR_BUSY;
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
        int amevLen = encodeSingleEventScratch(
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
        int status = runTurnAtScaleSlice(scratchAmev, amevLen, displayScaleQ4, gen);
        if (status == AmProtocol.AM_OK && !closed) {
            if (hostMeasureEnvGen < gen) {
                hostMeasureEnvGen = gen;
            }
            insetsTracker.syncMinimumGen(hostMeasureEnvGen);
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

    /** Dispatch a Wave 3 paired VIEWPORT(1) + INSETS(13) environment batch. */
    public int sendViewportAndInsets(int displayScaleQ4, int widthQ4, int heightQ4,
                                     int safeTopQ4, int safeBotQ4,
                                     int safeLeftQ4, int safeRightQ4,
                                     int keyboardBotQ4) {
        checkOwnerAndOpen();
        if (turnInProgress) return AmProtocol.AM_ERR_BUSY;
        insetsTracker.syncMinimumGen(hostMeasureEnvGen);
        insetsTracker.setPendingFromAbsolutes(displayScaleQ4, widthQ4, heightQ4,
            safeTopQ4, safeBotQ4, safeLeftQ4, safeRightQ4, keyboardBotQ4);
        AlienInsetsTracker.Env staged = insetsTracker.getPending();
        int vr = insetsTracker.validateStaged(staged);
        if (vr != AmProtocol.AM_OK) {
            return vr;
        }
        long gen = staged.measureEnvGen;
        if (insetsTracker.isEnvGenFaulted(activeCodeEpoch, gen)) {
            return AmProtocol.AM_ERR_INVALID;
        }
        boolean hasCommittedTree = reconciler.getCommittedViewEpoch() > 0L;
        boolean envChanged = (committedScaleQ4 != displayScaleQ4) || (gen != committedMeasureEnvGen);
        int flags = (hasCommittedTree && envChanged) ? AmProtocol.AM_EV_FLAG_REQUEST_RESET : 0;
        int need = AmProtocol.AM_AMEV_HDR_SIZE + 2 * AmProtocol.AM_AMEV_REC_HDR_SIZE;
        if (scratchAmev.length < need) {
            scratchAmev = new byte[Math.max(need, scratchAmev.length * 2)];
        }
        int amevLen = AmProtocol.encodeViewportAndInsetsInto(
            scratchAmev, reconciler.getCommittedViewEpoch(), reconciler.getCommittedFrameSeq(),
            flags, 0L, displayScaleQ4, widthQ4, heightQ4,
            safeTopQ4, safeBotQ4, safeLeftQ4, safeRightQ4, keyboardBotQ4, gen);
        int status = runTurnAtScaleSlice(scratchAmev, amevLen, displayScaleQ4, gen);
        if (status == AmProtocol.AM_OK && !closed) {
            AlienInsetsTracker.Env committed = insetsTracker.commitTuple();
            insetsTracker.clearFaultedEnv();
            if (hostMeasureEnvGen < committed.measureEnvGen) {
                hostMeasureEnvGen = committed.measureEnvGen;
            }
            committedMeasureEnvGen = committed.measureEnvGen;
            committedScaleQ4 = displayScaleQ4;
            lastViewportWQ4 = widthQ4;
            lastViewportHQ4 = heightQ4;
            lastSafeTopQ4 = safeTopQ4;
            lastSafeBotQ4 = safeBotQ4;
            hasViewport = true;
        } else if (isDeterministicAppTrap(status)) {
            insetsTracker.markEnvGenFaulted(activeCodeEpoch, gen);
        }
        return status;
    }

    private static boolean isDeterministicAppTrap(int status) {
        return status == AmProtocol.AM_ERR_OVERFLOW
            || status == AmProtocol.AM_ERR_DIV_ZERO
            || status == AmProtocol.AM_ERR_SHIFT
            || status == AmProtocol.AM_ERR_FUEL
            || status == AmProtocol.AM_ERR_STACK
            || status == AmProtocol.AM_ERR_OOM;
    }

    /** Dispatch Wave 3 EV_LONG_PRESS(3) on a mounted node. */
    public int sendLongPress(long nodeId, long handlerId, long originViewEpoch) {
        checkOwnerAndOpen();
        if (turnInProgress) return AmProtocol.AM_ERR_BUSY;
        long committedEpoch = reconciler.getCommittedViewEpoch();
        AlienViewReconciler.ShadowNode node = reconciler.getCommittedNode(nodeId);
        Long bound = (node != null) ? node.bindings.get(AmProtocol.EV_LONG_PRESS) : null;
        if (committedEpoch <= 0L || originViewEpoch != committedEpoch
                || node == null || !node.enabled || handlerId == 0L
                || bound == null || bound.longValue() != handlerId) {
            return AmProtocol.AM_ERR_STALE_EVENT;
        }
        int amevLen = encodeSingleEventScratch(
            committedEpoch, reconciler.getCommittedFrameSeq(), 0,
            AmProtocol.EV_LONG_PRESS, nodeId, handlerId, 0L,
            0L, 0, 0, (int) originViewEpoch, 0, 0L, null);
        return runTurnAtScaleSlice(scratchAmev, amevLen, committedScaleQ4, hostMeasureEnvGen);
    }

    /** Dispatch Wave 3 EV_SWIPE(11) on a mounted node after wire-grammar validation. */
    public int sendSwipe(long nodeId, long handlerId, int direction, int dxQ4, int dyQ4,
                         int elapsedMs, long originViewEpoch) {
        checkOwnerAndOpen();
        if (turnInProgress) return AmProtocol.AM_ERR_BUSY;
        if (!AlienGestureClassifier.isSwipeRecordValid(dxQ4, dyQ4, direction, elapsedMs)) {
            return AmProtocol.AM_ERR_INVALID;
        }
        long committedEpoch = reconciler.getCommittedViewEpoch();
        AlienViewReconciler.ShadowNode node = reconciler.getCommittedNode(nodeId);
        Long bound = (node != null) ? node.bindings.get(AmProtocol.EV_SWIPE) : null;
        if (committedEpoch <= 0L || originViewEpoch != committedEpoch
                || node == null || !node.enabled || handlerId == 0L
                || bound == null || bound.longValue() != handlerId) {
            return AmProtocol.AM_ERR_STALE_EVENT;
        }
        int amevLen = encodeSingleEventScratch(
            committedEpoch, reconciler.getCommittedFrameSeq(), 0,
            AmProtocol.EV_SWIPE, nodeId, handlerId, 0L,
            (long) dxQ4, direction, dyQ4, (int) originViewEpoch, elapsedMs, 0L, null);
        return runTurnAtScaleSlice(scratchAmev, amevLen, committedScaleQ4, hostMeasureEnvGen);
    }

    /** Dispatch Wave 3 EV_REFRESH(12) on an eligible scroll container with one-refresh gating. */
    public int sendRefresh(long nodeId, long handlerId, int pullQ4, long originViewEpoch) {
        checkOwnerAndOpen();
        if (turnInProgress) return AmProtocol.AM_ERR_BUSY;
        if (!AlienGestureClassifier.isRefreshRecordValid(pullQ4)) {
            return AmProtocol.AM_ERR_INVALID;
        }
        long committedEpoch = reconciler.getCommittedViewEpoch();
        AlienViewReconciler.ShadowNode node = reconciler.getCommittedNode(nodeId);
        Long bound = (node != null) ? node.bindings.get(AmProtocol.EV_REFRESH) : null;
        if (committedEpoch <= 0L || originViewEpoch != committedEpoch
                || node == null || !node.enabled || node.refreshing
                || (node.kind != AmProtocol.VIEW_SCROLL_VIEW && node.kind != AmProtocol.VIEW_LAZY_LIST)
                || handlerId == 0L || bound == null || bound.longValue() != handlerId) {
            return AmProtocol.AM_ERR_STALE_EVENT;
        }
        if (outstandingRefreshNodes.contains(nodeId)) {
            return AmProtocol.AM_ERR_BUSY;
        }
        outstandingRefreshNodes.add(nodeId);
        try {
            int amevLen = encodeSingleEventScratch(
                committedEpoch, reconciler.getCommittedFrameSeq(), 0,
                AmProtocol.EV_REFRESH, nodeId, handlerId, 0L,
                (long) pullQ4, 0, 0, (int) originViewEpoch, 0, 0L, null);
            return runTurnAtScaleSlice(scratchAmev, amevLen, committedScaleQ4, hostMeasureEnvGen);
        } finally {
            outstandingRefreshNodes.remove(nodeId);
        }
    }

    /** Enqueue a validated canonical deep-link route into the bounded 16-entry host FIFO. */
    public long enqueueDeepLinkRoute(String route) {
        checkOwnerAndOpen();
        return deepLinkQueue.enqueue(route);
    }

    /** Validate a verified HTTPS App Link URL against exact host/route allowlists and enqueue its route. */
    public long enqueueVerifiedDeepLinkUrl(String httpsUrl, Set<String> allowedHosts,
                                           Set<String> allowedRoutes) {
        checkOwnerAndOpen();
        return deepLinkQueue.enqueueVerifiedUrl(httpsUrl, allowedHosts, allowedRoutes);
    }

    /**
     * Drain at most one deep-link FIFO head entry as an in-sync flags-0 singleton
     * EV_DEEP_LINK(14) batch. Retires the exact head token only on commit.
     */
    public int drainNextDeepLink() {
        checkOwnerAndOpen();
        if (turnInProgress) return AmProtocol.AM_ERR_BUSY;
        AlienDeepLinkQueue.Entry head = deepLinkQueue.peekDrainable();
        if (head == null) {
            return AmProtocol.AM_OK;
        }
        long committedEpoch = reconciler.getCommittedViewEpoch();
        if (committedEpoch <= 0L) {
            return AmProtocol.AM_ERR_INVALID;
        }
        int amevLen = encodeSingleEventScratch(
            committedEpoch, reconciler.getCommittedFrameSeq(), 0,
            AmProtocol.EV_DEEP_LINK, 0L, 0L, 0L,
            0L, 0, 0, (int) head.codeEpoch, 0, 0L, head.route);
        int rc = runTurnAtScaleSlice(scratchAmev, amevLen, committedScaleQ4, hostMeasureEnvGen);
        if (rc == AmProtocol.AM_OK && !closed) {
            deepLinkQueue.retireHead(head.ingressId);
        } else if (isDeterministicAppTrap(rc) && !closed) {
            deepLinkQueue.dropFaultedHead(head.ingressId);
        }
        return rc;
    }

    /** Dispatch a user tap event (EV_TAP) on a mounted node and apply the resulting frame. */
    public int sendTap(long nodeId, long handlerId, long originViewEpoch) {
        checkOwnerAndOpen();
        if (turnInProgress) return AmProtocol.AM_ERR_BUSY;
        long committedEpoch = reconciler.getCommittedViewEpoch();
        AlienViewReconciler.ShadowNode node = reconciler.getCommittedNode(nodeId);
        Long bound = (node != null) ? node.bindings.get(AmProtocol.EV_TAP) : null;
        if (committedEpoch <= 0L || originViewEpoch != committedEpoch
                || node == null || handlerId == 0L
                || (reconciler.getProfile() == AmProtocol.PROFILE_WAVE3_V1 && !node.enabled)
                || bound == null || bound.longValue() != handlerId) {
            return AmProtocol.AM_ERR_STALE_EVENT;
        }
        int amevLen = encodeSingleEventScratch(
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
        return runTurnAtScaleSlice(scratchAmev, amevLen, committedScaleQ4, hostMeasureEnvGen);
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
        if (turnInProgress) return AmProtocol.AM_ERR_BUSY;
        if (originViewEpoch != reconciler.getCommittedViewEpoch()) {
            staleScrollDropCount++;
            return AmProtocol.AM_OK;
        }
        AlienViewReconciler.ShadowNode node = reconciler.getCommittedNode(nodeId);
        if (node == null || (node.kind != AmProtocol.VIEW_LAZY_LIST && node.kind != AmProtocol.VIEW_SCROLL_VIEW)) {
            staleScrollDropCount++;
            return AmProtocol.AM_OK;
        }
        ScrollTrack track = scrollTracks.get(nodeId);
        Long bound = node.bindings.get(AmProtocol.EV_SCROLL);
        if (originScrollGen != node.scrollGen || (handlerId != 0L && (bound == null || bound != handlerId))) {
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
            track.listId = node.listId;
            track.bindIncarnation = (bindIncarnation != 0L)
                ? bindIncarnation : backend.getScrollBindIncarnation(nodeId);
            track.scrollGen = originScrollGen;
            track.jumpSeq = node.jumpSeq;
            track.committedLogicalScrollYQ4 = node.committedScrollYQ4;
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

        int amevLen = encodeSingleEventScratch(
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
        int status = runTurnAtScaleSlice(scratchAmev, amevLen, committedScaleQ4, hostMeasureEnvGen);
        if (closed) return status;
        if (status == AmProtocol.AM_OK) {
            AlienViewReconciler.ShadowNode committed = reconciler.getCommittedNode(nodeId);
            if (reconciler.getCommittedViewEpoch() == originViewEpoch
                    && committed != null && committed.kind == node.kind
                    && committed.scrollGen == originScrollGen
                    && scrollTracks.get(nodeId) == track) {
                track.lastSampleSeq = nextSeq;
                if (node.kind == AmProtocol.VIEW_SCROLL_VIEW && track.hasPendingScroll) {
                    track.hasPendingScroll = false;
                    track.committedLogicalScrollYQ4 = scrollYQ4;
                    backend.ackScroll(nodeId, originScrollGen, nextSeq, scrollYQ4);
                }
            }
        } else if (status < 0) {
            /* Retain pendingLogicalScroll across aborts (H-6) while restoring widget to last
             * committed scroll offset on deterministic core rejection (H-8). */
            if (reconciler.getCommittedViewEpoch() == originViewEpoch
                    && scrollTracks.get(nodeId) == track) {
                backend.restoreCommittedScroll(nodeId, track.committedLogicalScrollYQ4);
            }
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

    /** Dispatch UI v1 AM_EV_PINCH event. */
    public int sendPinch(long nodeId, long handlerId, int scaleQ8, int focalXQ4, int focalYQ4,
                         int phase, long originViewEpoch) {
        checkOwnerAndOpen();
        if (turnInProgress) return AmProtocol.AM_ERR_BUSY;
        if (originViewEpoch != reconciler.getCommittedViewEpoch()) return AmProtocol.AM_ERR_STALE_EVENT;
        int amevLen = encodeSingleEventScratch(
            reconciler.getCommittedViewEpoch(), reconciler.getCommittedFrameSeq(), 0,
            AmProtocol.EV_PINCH, nodeId, handlerId, 0L,
            (long) scaleQ8, focalXQ4, focalYQ4, (int) originViewEpoch, phase, 0L, null);
        return runTurnAtScaleSlice(scratchAmev, amevLen, committedScaleQ4, hostMeasureEnvGen);
    }

    /** Dispatch UI v1 AM_EV_PAN event (velocities in logical pt/dp per sec). */
    public int sendPan(long nodeId, long handlerId, int dxQ4, int dyQ4,
                       short vxPtS, short vyPtS, int phase, long originViewEpoch) {
        checkOwnerAndOpen();
        if (turnInProgress) return AmProtocol.AM_ERR_BUSY;
        if (originViewEpoch != reconciler.getCommittedViewEpoch()) return AmProtocol.AM_ERR_STALE_EVENT;
        int velPacked = (phase == AmProtocol.GEST_PHASE_BEGIN || phase == AmProtocol.GEST_PHASE_CANCEL)
            ? 0 : (((vxPtS & 0xFFFF) << 16) | (vyPtS & 0xFFFF));
        int amevLen = encodeSingleEventScratch(
            reconciler.getCommittedViewEpoch(), reconciler.getCommittedFrameSeq(), 0,
            AmProtocol.EV_PAN, nodeId, handlerId, 0L,
            (long) dxQ4, velPacked, dyQ4, (int) originViewEpoch, phase, 0L, null);
        return runTurnAtScaleSlice(scratchAmev, amevLen, committedScaleQ4, hostMeasureEnvGen);
    }

    /** Dispatch UI v1 AM_EV_DOUBLE_TAP event. */
    public int sendDoubleTap(long nodeId, long handlerId, int xQ4, int yQ4, long originViewEpoch) {
        checkOwnerAndOpen();
        if (turnInProgress) return AmProtocol.AM_ERR_BUSY;
        if (originViewEpoch != reconciler.getCommittedViewEpoch()) return AmProtocol.AM_ERR_STALE_EVENT;
        int amevLen = encodeSingleEventScratch(
            reconciler.getCommittedViewEpoch(), reconciler.getCommittedFrameSeq(), 0,
            AmProtocol.EV_DOUBLE_TAP, nodeId, handlerId, 0L,
            (long) xQ4, 0, yQ4, (int) originViewEpoch, 0, 0L, null);
        return runTurnAtScaleSlice(scratchAmev, amevLen, committedScaleQ4, hostMeasureEnvGen);
    }

    /**
     * Dispatch a singleton flags-0 EV_LIFECYCLE(19) system event (foreground/background/memory-warn/theme).
     * Stamps activeCodeEpoch (updated exclusively from META_CODE_EPOCH on committed patches, matching core committed_code_epoch).
     */
    public int sendLifecycle(int lifecycleKind, long timestampMs) {
        checkOwnerAndOpen();
        if (turnInProgress) return AmProtocol.AM_ERR_BUSY;
        if (lifecycleKind < AmProtocol.LIFECYCLE_FOREGROUND || lifecycleKind > AmProtocol.LIFECYCLE_THEME_DARK) {
            return AmProtocol.AM_ERR_INVALID;
        }
        long committedEpoch = reconciler.getCommittedViewEpoch();
        if (committedEpoch <= 0L) return AmProtocol.AM_ERR_INVALID;
        int amevLen = encodeSingleEventScratch(
            committedEpoch, reconciler.getCommittedFrameSeq(), 0,
            AmProtocol.EV_LIFECYCLE, 0L, 0L, timestampMs,
            (long) lifecycleKind, 0, 0, (int) activeCodeEpoch, 0, 0L, null);
        return runTurnAtScaleSlice(scratchAmev, amevLen, committedScaleQ4, hostMeasureEnvGen);
    }

    /** Dispatch UI v1 AM_EV_NATIVE_EVENT from a mounted AM_VIEW_NATIVE widget. */
    public int sendNativeEvent(long nodeId, long handlerId, int eventCode, int arg1U, int arg2,
                               String payload, long originViewEpoch) {
        checkOwnerAndOpen();
        if (turnInProgress) return AmProtocol.AM_ERR_BUSY;
        if (originViewEpoch != reconciler.getCommittedViewEpoch()) return AmProtocol.AM_ERR_STALE_EVENT;
        String text = (payload != null) ? payload : "";
        if (AmProtocol.utf8Exceeds(text, 0, text.length(), AmProtocol.AM_STR_MAX_BYTES)) {
            return AmProtocol.AM_ERR_INVALID;
        }
        int amevLen = encodeSingleEventScratch(
            reconciler.getCommittedViewEpoch(), reconciler.getCommittedFrameSeq(), 0,
            AmProtocol.EV_NATIVE_EVENT, nodeId, handlerId, 0L,
            (long) eventCode, arg1U, arg2, (int) originViewEpoch, 0, 0L, text);
        return runTurnAtScaleSlice(scratchAmev, amevLen, committedScaleQ4, hostMeasureEnvGen);
    }

    /** Dispatch AM_EV_EFFECT_RESULT completion for an accepted tracked effect. */
    public int sendEffectResult(long effectId, int status, long originCodeEpoch, String detail) {
        checkOwnerAndOpen();
        if (turnInProgress) return AmProtocol.AM_ERR_BUSY;
        String text = (detail != null) ? detail : "";
        if (AmProtocol.utf8Exceeds(text, 0, text.length(), AmProtocol.AM_STR_MAX_BYTES)) {
            return AmProtocol.AM_ERR_INVALID;
        }
        int amevLen = encodeSingleEventScratch(
            reconciler.getCommittedViewEpoch(), reconciler.getCommittedFrameSeq(), 0,
            AmProtocol.EV_EFFECT_RESULT, 0L, 0L, 0L,
            0L, (int) effectId, status, (int) originCodeEpoch, 0, 0L, text);
        return runTurnAtScaleSlice(scratchAmev, amevLen, committedScaleQ4, hostMeasureEnvGen);
    }

    /** Dispatch EV_TEXT_CHANGE with monotonic even host revision and divergence recovery. */
    public int sendTextChange(long nodeId, long handlerId, String newText, long originViewEpoch) {
        checkOwnerAndOpen();
        if (turnInProgress) return AmProtocol.AM_ERR_BUSY;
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
            int rLen = AmProtocol.encodeEmptyAmevInto(
                scratchAmev, committedEpoch, reconciler.getCommittedFrameSeq(),
                AmProtocol.AM_EV_FLAG_REQUEST_RESET);
            int rrc = runTurnAtScaleSlice(scratchAmev, rLen, committedScaleQ4, hostMeasureEnvGen);
            if (rrc != AmProtocol.AM_OK) {
                restoreWidgetText(nodeId);
                return rrc;
            }
            return AmProtocol.AM_ERR_STALE_EVENT;
        }
        String textStr = (newText != null) ? newText : "";
        if (AmProtocol.utf8Exceeds(textStr, 0, textStr.length(), AmProtocol.AM_STR_MAX_BYTES)) {
            restoreWidgetText(nodeId);
            return AmProtocol.AM_ERR_INVALID;
        }
        int amevLen = encodeSingleEventScratch(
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
        int status = runTurnAtScaleSlice(scratchAmev, amevLen, committedScaleQ4, hostMeasureEnvGen);
        if (closed) return status;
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
        if (turnInProgress) return AmProtocol.AM_ERR_BUSY;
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
            if (rc != AmProtocol.AM_OK || closed) {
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
        if (turnInProgress) return AmProtocol.AM_ERR_BUSY;
        long committedEpoch = reconciler.getCommittedViewEpoch();
        AlienViewReconciler.ShadowNode node = reconciler.getCommittedNode(nodeId);
        Long bound = (node != null) ? node.bindings.get(AmProtocol.EV_TOGGLE) : null;
        if (committedEpoch <= 0L || originViewEpoch != committedEpoch
                || node == null || node.kind != AmProtocol.VIEW_TOGGLE
                || (reconciler.getProfile() == AmProtocol.PROFILE_WAVE3_V1 && !node.enabled)
                || handlerId == 0L || bound == null || bound.longValue() != handlerId) {
            restoreWidgetToggle(nodeId);
            return AmProtocol.AM_ERR_STALE_EVENT;
        }
        int amevLen = encodeSingleEventScratch(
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
        int status = runTurnAtScaleSlice(scratchAmev, amevLen, committedScaleQ4, hostMeasureEnvGen);
        if (closed) return status;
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
        if (turnInProgress) return AmProtocol.AM_ERR_BUSY;
        long committedEpoch = reconciler.getCommittedViewEpoch();
        if (committedEpoch <= 0L || originViewEpoch != committedEpoch) {
            return AmProtocol.AM_ERR_STALE_EVENT;
        }
        int amevLen = encodeSingleEventScratch(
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
        return runTurnAtScaleSlice(scratchAmev, amevLen, committedScaleQ4, hostMeasureEnvGen);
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
        if (turnInProgress) return AmProtocol.AM_ERR_BUSY;
        turnInProgress = true;
        try {
            return recoverFromSnapshotInternal();
        } finally {
            finishTurnCleanup();
        }
    }

    /** Execute one full transactional turn at the current committed display scale. */
    public int runTurn(byte[] amev) {
        int len = (amev != null) ? amev.length : 0;
        return runTurnAtScaleSlice(amev, len, committedScaleQ4, hostMeasureEnvGen);
    }

    private int runTurnAtScaleSlice(byte[] amev, int amevLen, int targetScaleQ4, long expectedMeasureEnvGen) {
        checkOwnerAndOpen();
        if (turnInProgress) return AmProtocol.AM_ERR_BUSY;
        turnInProgress = true;
        try {
            byte[] overflow = AlienJniBridge.nativeStepInto(
                handle, amev, amevLen, scratchMeta, scratchReceipts, scratchPayload);
            byte[] payloadBuf = adoptPayloadBuffer(overflow);
            int payloadLen = (int) scratchMeta[AlienJniBridge.META_PAYLOAD_LEN];
            return finishTransactionScratch(payloadBuf, payloadLen, targetScaleQ4, expectedMeasureEnvGen);
        } finally {
            finishTurnCleanup();
        }
    }

    private byte[] adoptPayloadBuffer(byte[] overflow) {
        if (overflow == null) {
            return scratchPayload;
        }
        if (overflow.length > scratchPayload.length && overflow.length <= AmProtocol.AM_PATCH_BUF_BYTES) {
            scratchPayload = overflow;
        }
        return overflow;
    }

    private int finishTransactionScratch(byte[] payloadBuf, int payloadLen,
                                         int targetScaleQ4, long expectedMeasureEnvGen) {
        int status = (int) scratchMeta[AlienJniBridge.META_STATUS];
        long pendingToken = scratchMeta[AlienJniBridge.META_TOKEN];
        long codeEpoch = scratchMeta[AlienJniBridge.META_CODE_EPOCH];
        long measureEnvGen = scratchMeta[AlienJniBridge.META_MEASURE_ENV_GEN];
        int round = (int) scratchMeta[AlienJniBridge.META_ROUND];

        int rounds = 0;
        while (status == AmProtocol.AM_STATUS_MEASURE_PENDING) {
            /* Sol H-1: Validate measureEnvGen BEFORE replying to AMMQ. */
            if (measureEnvGen != expectedMeasureEnvGen
                    || hostMeasureEnvGen > expectedMeasureEnvGen) {
                AlienJniBridge.nativeAbort(handle, pendingToken, AmProtocol.AM_ABORT_VALIDATION);
                return AmProtocol.AM_ERR_MEASURE_ENV;
            }
            if (++rounds > 16) {
                AlienJniBridge.nativeAbort(handle, pendingToken, AmProtocol.AM_ABORT_VALIDATION);
                return AmProtocol.AM_ERR_INVALID;
            }
            int ammrLen;
            try {
                ammrLen = fulfillMeasuresScratch(payloadBuf, payloadLen, pendingToken, round, expectedMeasureEnvGen);
            } catch (MeasureEnvMismatchException e) {
                AlienJniBridge.nativeAbort(handle, pendingToken, AmProtocol.AM_ABORT_VALIDATION);
                return AmProtocol.AM_ERR_MEASURE_ENV;
            } catch (RuntimeException | Error e) {
                AlienJniBridge.nativeAbort(handle, pendingToken, AmProtocol.AM_ABORT_VALIDATION);
                throw e;
            }
            if (closeRequested || hostMeasureEnvGen > expectedMeasureEnvGen) {
                AlienJniBridge.nativeAbort(handle, pendingToken, AmProtocol.AM_ABORT_VALIDATION);
                return closeRequested ? AmProtocol.AM_OK : AmProtocol.AM_ERR_MEASURE_ENV;
            }
            byte[] overflow;
            try {
                overflow = AlienJniBridge.nativeProvideMeasuresInto(
                    handle, pendingToken, scratchAmmr, ammrLen, scratchMeta, scratchReceipts, scratchPayload);
            } catch (RuntimeException | Error e) {
                AlienJniBridge.nativeAbort(handle, pendingToken, AmProtocol.AM_ABORT_VALIDATION);
                throw e;
            }
            status = (int) scratchMeta[AlienJniBridge.META_STATUS];
            if (status < 0) {
                /* Bad AMMR leaves MEASURE_PENDING so low-level callers can retry.
                 * This synchronous host will not retry the same response. */
                AlienJniBridge.nativeAbort(handle, pendingToken, AmProtocol.AM_ABORT_VALIDATION);
                return status;
            }
            payloadBuf = adoptPayloadBuffer(overflow);
            payloadLen = (int) scratchMeta[AlienJniBridge.META_PAYLOAD_LEN];
            pendingToken = scratchMeta[AlienJniBridge.META_TOKEN];
            codeEpoch = scratchMeta[AlienJniBridge.META_CODE_EPOCH];
            measureEnvGen = scratchMeta[AlienJniBridge.META_MEASURE_ENV_GEN];
            round = (int) scratchMeta[AlienJniBridge.META_ROUND];
        }

        if (status != AmProtocol.AM_STATUS_PATCH_PENDING) {
            return status;
        }

        /* Sol H-1: Validate measureEnvGen BEFORE Pass 1 or touching backend. */
        if (measureEnvGen != expectedMeasureEnvGen
                || hostMeasureEnvGen > expectedMeasureEnvGen) {
            AlienJniBridge.nativeAbort(handle, pendingToken, AmProtocol.AM_ABORT_VALIDATION);
            return AmProtocol.AM_ERR_MEASURE_ENV;
        }

        /* Pass 1: validate entire AMBP packet before touching native views. */
        AlienViewReconciler.ValidatedPatch validated;
        try {
            validated = reconciler.validatePatch(payloadBuf, payloadLen, targetScaleQ4);
        } catch (RuntimeException | Error e) {
            AlienJniBridge.nativeAbort(handle, pendingToken, AmProtocol.AM_ABORT_VALIDATION);
            throw e;
        }

        /* Pass 2: apply validated ops under apply_in_progress guard, then commit atomically. */
        int guard = AlienJniBridge.nativeSetApplyInProgress(handle, true);
        if (guard != AmProtocol.AM_OK) {
            AlienJniBridge.nativeAbort(handle, pendingToken, AmProtocol.AM_ABORT_VALIDATION);
            return guard;
        }
        applyInProgress = true;
        boolean applyFinishedInCommit = false;
        int commitRes = AmProtocol.AM_OK;
        Throwable applyFailure = null;
        try {
            reconciler.applyValidated(validated, backend);
            applyInProgress = false;
            applyFinishedInCommit = true;
            commitRes = AlienJniBridge.nativeFinishApplyAndCommit(handle, pendingToken);
        } catch (RuntimeException | Error e) {
            applyFailure = e;
            if (e instanceof RuntimeException) lastApplyError = (RuntimeException) e;
            discardFailedApply(pendingToken, e);
        } finally {
            applyInProgress = false;
            if (!applyFinishedInCommit) {
                AlienJniBridge.nativeSetApplyInProgress(handle, false);
            }
        }

        if (applyFailure != null) {
            if (applyFailure instanceof Error) throw (Error) applyFailure;
            if (!closeRequested && autoRecoverOnApplyFailure) {
                int recRc = recoverFromSnapshotInternal();
                if (recRc == AmProtocol.AM_OK) {
                    recoveryCount++;
                    return AmProtocol.AM_ERR_DISPATCH_FAILED;
                }
            }
            throw (RuntimeException) applyFailure;
        }

        if (closeRequested) {
            /* Deferred destroy fired mid-apply; nativeFinishApplyAndCommit already freed AmApp. */
            return AmProtocol.AM_OK;
        }

        if (commitRes < 0) {
            cleanupFailedDirectApply(null);
            if (!closeRequested && autoRecoverOnApplyFailure) {
                int recRc = recoverFromSnapshotInternal();
                if (recRc == AmProtocol.AM_OK) {
                    recoveryCount++;
                }
            }
            return commitRes;
        }

        long prevCodeEpoch = activeCodeEpoch;
        activeCodeEpoch = codeEpoch;
        if (codeEpoch > 0L) {
            if (!deepLinkQueue.isMounted() && reconciler.getCommittedViewEpoch() > 0L) {
                deepLinkQueue.markFirstMountCommitted(codeEpoch);
            } else if (codeEpoch > prevCodeEpoch) {
                deepLinkQueue.onCodeEpochAdvanced(codeEpoch);
                insetsTracker.clearFaultedEnv();
            }
        }
        committedMeasureEnvGen = measureEnvGen;
        syncCommittedStateAfterCommitScratch(validated);
        backend.onCommitPublished(activeCodeEpoch, reconciler.getCommittedViewEpoch(),
            reconciler.getCommittedFrameSeq());

        /* Read and optionally acknowledge committed AMEF effects ONLY when non-empty (commitRes == 1). */
        if (commitRes > 0) {
            scratchEffectLen[0] = 0;
            byte[] effOverflow = AlienJniBridge.nativeReadEffectsInto(handle, scratchPayload, scratchEffectLen);
            int effLen = scratchEffectLen[0];
            byte[] effBuf = (effOverflow != null) ? effOverflow : scratchPayload;
            if (effOverflow != null && effOverflow.length > scratchPayload.length
                    && effOverflow.length <= AmProtocol.AM_PATCH_BUF_BYTES) {
                scratchPayload = effOverflow;
            }
            if (effLen > 0) {
                AmProtocol.AmEffectPacket pkt = AmProtocol.decodeAmef(effBuf, effLen);
                lastEffects = pkt;
                if (effectHandler != null) {
                    effectHandler.onEffects(pkt);
                }
                if (!closeRequested && autoAckEffects) {
                    int ackRc = AlienJniBridge.nativeAckEffects(handle);
                    if (ackRc != AmProtocol.AM_OK) {
                        return ackRc;
                    }
                }
            }
        }
        return AmProtocol.AM_OK;
    }

    private void discardFailedApply(long pendingToken, Throwable failure) {
        try {
            backend.onCandidateAborted();
            backend.clearAll();
        } catch (RuntimeException | Error cleanup) {
            if (cleanup != failure) failure.addSuppressed(cleanup);
        } finally {
            AlienJniBridge.nativeAbort(handle, pendingToken, AmProtocol.AM_ABORT_HOST_RESET);
            reconciler.resetShadow();
            clearTrackingTables();
        }
    }

    private int recoverFromSnapshotInternal() {
        byte[] payload = AlienJniBridge.nativeEmitRecoveryReset(handle, scratchMeta, scratchReceipts);
        int status = (int) scratchMeta[AlienJniBridge.META_STATUS];
        long pendingToken = scratchMeta[AlienJniBridge.META_TOKEN];
        long measureEnvGen = scratchMeta[AlienJniBridge.META_MEASURE_ENV_GEN];
        if (status != AmProtocol.AM_STATUS_PATCH_PENDING) {
            return status;
        }
        if (measureEnvGen != hostMeasureEnvGen) {
            AlienJniBridge.nativeAbort(handle, pendingToken, AmProtocol.AM_ABORT_VALIDATION);
            return AmProtocol.AM_ERR_MEASURE_ENV;
        }
        AlienViewReconciler.ValidatedPatch validated;
        try {
            validated = reconciler.validatePatch(payload, (payload != null) ? payload.length : 0, committedScaleQ4);
        } catch (RuntimeException | Error e) {
            AlienJniBridge.nativeAbort(handle, pendingToken, AmProtocol.AM_ABORT_VALIDATION);
            if (e instanceof AlienViewReconciler.PatchValidationException) return AmProtocol.AM_ERR_INVALID;
            throw e;
        }
        int guard = AlienJniBridge.nativeSetApplyInProgress(handle, true);
        if (guard != AmProtocol.AM_OK) {
            AlienJniBridge.nativeAbort(handle, pendingToken, AmProtocol.AM_ABORT_VALIDATION);
            return guard;
        }
        applyInProgress = true;
        boolean applyFinishedInCommit = false;
        int commitRc;
        try {
            reconciler.applyValidated(validated, backend);
            applyInProgress = false;
            applyFinishedInCommit = true;
            commitRc = AlienJniBridge.nativeFinishApplyAndCommit(handle, pendingToken);
        } catch (RuntimeException | Error e) {
            discardFailedApply(pendingToken, e);
            if (e instanceof Error) throw (Error) e;
            return AmProtocol.AM_ERR_DISPATCH_FAILED;
        } finally {
            applyInProgress = false;
            if (!applyFinishedInCommit) {
                AlienJniBridge.nativeSetApplyInProgress(handle, false);
            }
        }
        if (closeRequested) {
            return AmProtocol.AM_OK;
        }
        if (commitRc >= 0) {
            committedMeasureEnvGen = measureEnvGen;
            syncCommittedStateAfterCommitScratch(validated);
            backend.onCommitPublished(activeCodeEpoch, reconciler.getCommittedViewEpoch(),
                reconciler.getCommittedFrameSeq());
            return AmProtocol.AM_OK;
        }
        backend.onCandidateAborted();
        return commitRc;
    }

    private void syncCommittedStateAfterCommitScratch(AlienViewReconciler.ValidatedPatch validated) {
        boolean isFullReset = validated.header.isFullReset();
        if (isFullReset) {
            clearTrackingTables();
        } else if (validated.destroyedIds != null && !validated.destroyedIds.isEmpty()) {
            /* O(#destroyed) pruning instead of full-map scans. */
            int dCap = validated.destroyedIds.capacity();
            for (int i = 0; i < dCap; i++) {
                if (!validated.destroyedIds.isSlotOccupied(i)) continue;
                long deadId = validated.destroyedIds.keyAt(i);
                if (reconciler.getCommittedNode(deadId) == null) {
                    scrollTracks.remove(deadId);
                    textMaxRevByNode.remove(deadId);
                    committedTextByNode.remove(deadId);
                    committedCheckedByNode.remove(deadId);
                }
            }
        }

        /* Sync LAZY_LIST nodes (O(#lazyLists)). */
        AmProtocol.LongSet lazyIds = reconciler.getCommittedLazyListIds();
        if (!lazyIds.isEmpty()) {
            int cap = lazyIds.capacity();
            for (int i = 0; i < cap; i++) {
                if (!lazyIds.isSlotOccupied(i)) continue;
                long id = lazyIds.keyAt(i);
                AlienViewReconciler.ShadowNode n = reconciler.getCommittedNode(id);
                if (n == null) continue;
                ScrollTrack t = scrollTracks.get(id);
                if (t == null) {
                    t = new ScrollTrack();
                    scrollTracks.put(id, t);
                }
                t.listId = n.listId;
                t.bindIncarnation = backend.getScrollBindIncarnation(id);
                if (t.scrollGen != n.scrollGen) {
                    t.scrollGen = n.scrollGen;
                    t.lastSampleSeq = 0L;
                    t.hasPendingScroll = false;
                }
                t.jumpSeq = n.jumpSeq;
                if (isFullReset || (validated.listWindowUpdated != null && validated.listWindowUpdated.contains(id))) {
                    t.committedLogicalScrollYQ4 = n.restoreScrollYQ4;
                    n.committedScrollYQ4 = n.restoreScrollYQ4;
                }
            }
        }

        /* Sync SCROLL_VIEW nodes (O(#scrollViews)). */
        AmProtocol.LongSet scrollIds = reconciler.getCommittedScrollViewIds();
        if (!scrollIds.isEmpty()) {
            int cap = scrollIds.capacity();
            for (int i = 0; i < cap; i++) {
                if (!scrollIds.isSlotOccupied(i)) continue;
                long id = scrollIds.keyAt(i);
                AlienViewReconciler.ShadowNode n = reconciler.getCommittedNode(id);
                if (n == null) continue;
                ScrollTrack t = scrollTracks.get(id);
                if (t == null) {
                    t = new ScrollTrack();
                    scrollTracks.put(id, t);
                }
                t.listId = n.listId;
                t.bindIncarnation = backend.getScrollBindIncarnation(id);
                t.committedLogicalScrollYQ4 = n.committedScrollYQ4;
            }
        }

        /* Sync TEXT_FIELD nodes (O(#textFields)). */
        AmProtocol.LongSet tfIds = reconciler.getCommittedTextFieldIds();
        if (!tfIds.isEmpty()) {
            int cap = tfIds.capacity();
            for (int i = 0; i < cap; i++) {
                if (!tfIds.isSlotOccupied(i)) continue;
                long id = tfIds.keyAt(i);
                AlienViewReconciler.ShadowNode n = reconciler.getCommittedNode(id);
                if (n == null) continue;
                if (!textMaxRevByNode.containsKey(id) || n.textRev >= textMaxRevByNode.getOrDefault(id, 0L)) {
                    textMaxRevByNode.put(id, n.textRev);
                    committedTextByNode.put(id, n.text);
                }
            }
        }

        /* Sync TOGGLE nodes (O(#toggles)). */
        AmProtocol.LongSet tgIds = reconciler.getCommittedToggleIds();
        if (!tgIds.isEmpty()) {
            int cap = tgIds.capacity();
            for (int i = 0; i < cap; i++) {
                if (!tgIds.isSlotOccupied(i)) continue;
                long id = tgIds.keyAt(i);
                AlienViewReconciler.ShadowNode n = reconciler.getCommittedNode(id);
                if (n == null) continue;
                committedCheckedByNode.put(id, n.checked ? Boolean.TRUE : Boolean.FALSE);
            }
        }

        /* Consume committed core receipts directly from scratchReceipts (zero object allocation, O(1) lookup). */
        int consumedCount = (int) scratchMeta[AlienJniBridge.META_CONSUMED_COUNT];
        int textRevCount = (int) scratchMeta[AlienJniBridge.META_TEXT_REV_COUNT];
        int scrollAckCount = (int) scratchMeta[AlienJniBridge.META_SCROLL_ACK_COUNT];

        int pos = Math.max(0, consumedCount) * 2;

        if (textRevCount > 0) {
            for (int i = 0; i < textRevCount && pos + 1 < scratchReceipts.length; i++) {
                long fieldId = scratchReceipts[pos] & 0xFFFFFFFFL;
                long rev = scratchReceipts[pos + 1] & 0xFFFFFFFFL;
                pos += 2;
                long nodeId = reconciler.findTextFieldNodeByFieldId(fieldId);
                if (nodeId != 0L) {
                    long cur = getMaxTextRev(nodeId);
                    if (rev > cur) {
                        textMaxRevByNode.put(nodeId, rev);
                    }
                }
            }
        }

        if (scrollAckCount > 0) {
            for (int i = 0; i < scrollAckCount && pos + 2 < scratchReceipts.length; i++) {
                long listId = scratchReceipts[pos] & 0xFFFFFFFFL;
                long originScrollGen = scratchReceipts[pos + 1] & 0xFFFFFFFFL;
                long sampleSeq = scratchReceipts[pos + 2] & 0xFFFFFFFFL;
                pos += 3;
                long nodeId = reconciler.findLazyListNodeByListId(listId);
                if (nodeId == 0L) continue;
                ScrollTrack t = scrollTracks.get(nodeId);
                if (t != null && t.listId == listId && t.scrollGen == originScrollGen) {
                    if (t.hasPendingScroll && sampleSeq >= t.pendingSampleSeq) {
                        t.hasPendingScroll = false;
                        AlienViewReconciler.ShadowNode sn = reconciler.getCommittedNode(nodeId);
                        long committedY = t.pendingLogicalScrollYQ4;
                        if (sn != null) {
                            if (validated.listWindowUpdated != null && validated.listWindowUpdated.contains(sn.id)) {
                                committedY = sn.restoreScrollYQ4;
                            } else {
                                long maxScroll = Math.max(0L, sn.contentHQ4 - sn.hQ4);
                                committedY = AmProtocol.clampLong(committedY, 0L, maxScroll);
                            }
                            sn.committedScrollYQ4 = committedY;
                        }
                        t.committedLogicalScrollYQ4 = committedY;
                        backend.ackScroll(nodeId, originScrollGen, sampleSeq, committedY);
                    }
                }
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
            backend.restoreCommittedToggle(nodeId, committed.booleanValue());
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
        if (textMaxRevByNode.containsKey(nodeId)) {
            return textMaxRevByNode.getOrDefault(nodeId, 0L);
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

    /** Decode AMMQ v1 from ammq[0..ammqLen), verify envGen/token/round, measure, and write AMMR into scratchAmmr. */
    private int fulfillMeasuresScratch(byte[] ammq, int ammqLen, long expectedToken, int expectedRound,
                                       long expectedMeasureEnvGen) {
        if (ammq == null || ammqLen < AmProtocol.AM_AMMQ_HDR_SIZE || ammqLen > ammq.length) {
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
        int outLen = AmProtocol.AM_AMMR_HDR_SIZE + reqCount * 12;
        if (scratchAmmr.length < outLen) {
            scratchAmmr = new byte[Math.max(outLen, scratchAmmr.length * 2)];
        }
        byte[] ammr = scratchAmmr;
        AmProtocol.wrU32(ammr, 0, AmProtocol.AM_MAGIC_AMMR & 0xFFFFFFFFL);
        AmProtocol.wrU16(ammr, 4, AmProtocol.AM_PROTO_VERSION);
        AmProtocol.wrU16(ammr, 6, round);
        AmProtocol.wrI64(ammr, 8, pendingToken);
        AmProtocol.wrU32(ammr, 16, envGen);
        AmProtocol.wrU32(ammr, 20, reqCount);

        int pos = AmProtocol.AM_AMMQ_HDR_SIZE;
        int outPos = AmProtocol.AM_AMMR_HDR_SIZE;
        for (int i = 0; i < reqCount; i++) {
            if (pos > ammqLen - 20) {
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
            if (pos > ammqLen - textLen) {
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
        if (pos != ammqLen) {
            throw new IllegalArgumentException("Trailing bytes in AMMQ payload");
        }
        return outLen;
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
        if (closeRequested && !closed) closeNow();
    }

    private void closeNow() {
        closed = true;
        deepLinkQueue.tearDown();
        AlienJniBridge.nativeDestroy(handle);
        handle = 0L;
        effectHandler = null;
        lastEffects = null;
        lastApplyError = null;
        try {
            clearBackendListeners();
        } finally {
            reconciler.resetShadow();
            clearTrackingTables();
            backend.clearAll();
        }
    }

    @Override
    public void close() {
        if (closed) return;
        checkOwner();
        if (turnInProgress) {
            closeRequested = true;
            /* For apply only, ask JNI to destroy rather than commit the staged patch.
             * In measurement/effect callbacks, keep the handle until turn cleanup. */
            if (applyInProgress) AlienJniBridge.nativeDestroy(handle);
            return;
        }
        closeNow();
    }

    public interface PhysicsFrameListener {
        void onPhysicsValue(int nodeId, int propKind, int valueFormat, boolean settled, int value);
    }

    private final int[] animTickScratch = new int[256];
    private boolean animTickInProgress = false;

    public long startSpringAnimation(int nodeId, int propKind, int valueFormat,
                                     double pos, double vel, double target,
                                     double stiffness, double damping) {
        checkOwnerAndOpen();
        return AlienJniBridge.nativeAnimStartSpring(handle, nodeId, propKind, valueFormat,
                pos, vel, target, stiffness, damping);
    }

    public boolean retargetSpringAnimation(long animHandle, double newTarget) {
        checkOwnerAndOpen();
        return AlienJniBridge.nativeAnimRetargetSpring(handle, animHandle, newTarget);
    }

    public boolean cancelPhysicsAnimation(long animHandle) {
        checkOwnerAndOpen();
        return AlienJniBridge.nativeAnimCancel(handle, animHandle);
    }

    public int activePhysicsAnimations() {
        checkOwnerAndOpen();
        return AlienJniBridge.nativeAnimActiveCount(handle);
    }

    public int tickPhysics(int dtUs, PhysicsFrameListener listener) {
        checkOwnerAndOpen();
        if (animTickInProgress) {
            throw new IllegalStateException("Re-entrant tickPhysics is not permitted");
        }
        animTickInProgress = true;
        try {
            int n = AlienJniBridge.nativeAnimTick(handle, dtUs, animTickScratch);
            int maxRecords = animTickScratch.length / 4;
            if (n < 0) n = 0;
            if (n > maxRecords) n = maxRecords;
            if (listener != null) {
                for (int i = 0; i < n; i++) {
                    int base = i * 4;
                    int flags = animTickScratch[base + 2];
                    listener.onPhysicsValue(
                            animTickScratch[base],
                            animTickScratch[base + 1],
                            flags & 0xFF,
                            ((flags >>> 8) & 1) != 0,
                            animTickScratch[base + 3]);
                }
            }
            return n;
        } finally {
            animTickInProgress = false;
        }
    }

    public static int computeSheetAnchor(int detent, int viewport, int keyboard, int peek, int top) {
        return AlienJniBridge.nativeSheetAnchor(detent, viewport, keyboard, peek, top);
    }

    /** Fail-closed cleanup for direct AMBP / AMBS apply or commit failures (mirrors discardFailedApply).
     * Precedence: original apply Error > cleanup Error > cleanup RuntimeException. */
    private void cleanupFailedDirectApply(Throwable cause) {
        Throwable e1 = null;
        Throwable e2 = null;
        try {
            try {
                backend.onCandidateAborted();
            } catch (RuntimeException | Error t1) {
                e1 = t1;
            }
            try {
                backend.clearAll();
            } catch (RuntimeException | Error t2) {
                e2 = t2;
            }
            Throwable primary = null;
            if (cause instanceof Error) primary = cause;
            else if (e1 instanceof Error) primary = e1;
            else if (e2 instanceof Error) primary = e2;
            else if (e1 != null) primary = e1;
            else if (e2 != null) primary = e2;
            if (primary != null) {
                if (cause != null && cause != primary) primary.addSuppressed(cause);
                if (e1 != null && e1 != primary) primary.addSuppressed(e1);
                if (e2 != null && e2 != primary) primary.addSuppressed(e2);
                if (primary instanceof Error) throw (Error) primary;
                throw (RuntimeException) primary;
            }
        } finally {
            reconciler.resetShadow();
            clearTrackingTables();
        }
    }

    /** Wave 13B: Gated direct single-buffer AMBP apply enforcing universal (epoch, seq) > wm. */
    public int applyDirectAmbpGated(byte[] ambp) {
        checkOwnerAndOpen();
        if (turnInProgress || applyInProgress) return AmProtocol.AM_ERR_BUSY;
        if (ambp == null || ambp.length < AmProtocol.AM_AMBP_HDR_SIZE) return AmProtocol.AM_ERR_INVALID;
        long[] epochSeq = new long[2];
        int rc = AlienJniBridge.nativeAmbsAdmitDirect(handle, ambp, epochSeq);
        if (rc != AmProtocol.AM_OK) return rc;
        AlienViewReconciler.ValidatedPatch validated;
        try {
            validated = reconciler.validatePatch(ambp, ambp.length, committedScaleQ4);
        } catch (RuntimeException e) {
            return AmProtocol.AM_ERR_INVALID;
        }
        turnInProgress = true;
        applyInProgress = true;
        try {
            try {
                reconciler.applyValidated(validated, backend);
            } catch (RuntimeException | Error e) {
                if (e instanceof RuntimeException) lastApplyError = (RuntimeException) e;
                applyInProgress = false;
                cleanupFailedDirectApply(e);
                return AmProtocol.AM_ERR_INVALID;
            }
            applyInProgress = false;
            if (closeRequested) return AmProtocol.AM_OK;
            int commitRc = AlienJniBridge.nativeAmbsCommitDirect(handle, epochSeq[0], epochSeq[1]);
            if (commitRc < 0) {
                cleanupFailedDirectApply(null);
            }
            return commitRc;
        } finally {
            applyInProgress = false;
            turnInProgress = false;
            if (closeRequested && !closed) closeNow();
        }
    }

    /** Wave 13B: Multi-chunk AMBS v2 transport with envelope-vs-AMBP binding & atomic apply. */
    public int applyAmbsChunk(byte[] chunk) {
        checkOwnerAndOpen();
        if (turnInProgress || applyInProgress) return AmProtocol.AM_ERR_BUSY;
        if (chunk == null || chunk.length == 0) return AmProtocol.AM_ERR_INVALID;
        long[] epochSeq = new long[2];
        int rc = AlienJniBridge.nativeAmbsFeedChunk(handle, chunk, epochSeq);
        if (rc != AmProtocol.AM_OK) return rc;
        byte[] bp = AlienJniBridge.nativeAmbsTakeCompleted(handle);
        if (bp == null) {
            AlienJniBridge.nativeAmbsAbortInflight(handle);
            return AmProtocol.AM_ERR_INVALID;
        }
        AlienViewReconciler.ValidatedPatch validated;
        try {
            validated = reconciler.validatePatch(bp, bp.length, committedScaleQ4);
        } catch (RuntimeException e) {
            AlienJniBridge.nativeAmbsAbortInflight(handle);
            return AmProtocol.AM_ERR_INVALID;
        }
        turnInProgress = true;
        applyInProgress = true;
        try {
            try {
                reconciler.applyValidated(validated, backend);
            } catch (RuntimeException | Error e) {
                if (e instanceof RuntimeException) lastApplyError = (RuntimeException) e;
                applyInProgress = false;
                AlienJniBridge.nativeAmbsAbortInflight(handle);
                cleanupFailedDirectApply(e);
                return AmProtocol.AM_ERR_INVALID;
            }
            applyInProgress = false;
            if (closeRequested) return AmProtocol.AM_OK;
            int commitRc = AlienJniBridge.nativeAmbsCommitCompleted(handle, epochSeq[0], epochSeq[1]);
            if (commitRc < 0) {
                AlienJniBridge.nativeAmbsAbortInflight(handle);
                cleanupFailedDirectApply(null);
            }
            return commitRc;
        } finally {
            applyInProgress = false;
            turnInProgress = false;
            if (closeRequested && !closed) closeNow();
        }
    }

    /** Wave 14C: Initialize lazy variable-height LazyList (zero AM_SLAB_WIDGET growth). */
    public int varlistInit(int count, int defaultHeightQ4) {
        checkOwnerAndOpen();
        return AlienJniBridge.nativeVarListInit(handle, count, defaultHeightQ4);
    }

    /** Wave 14C: O(log N) anchored height update; writes [delta, newScrollQ4] into outDeltaScroll. */
    public int varlistSetHeightAnchored(int itemIdx, int newHeightQ4, int anchorIdx,
                                        long oldScrollQ4, long viewportHQ4, long[] outDeltaScroll) {
        checkOwnerAndOpen();
        return AlienJniBridge.nativeVarListSetHeightAnchored(
                handle, itemIdx, newHeightQ4, anchorIdx, oldScrollQ4, viewportHQ4, outDeltaScroll);
    }

    /** Wave 14C: O(log N) visible window query; writes 6 longs into outWindow. */
    public int varlistWindow(long scrollYQ4, long viewportHQ4, int overscan, long[] outWindow) {
        checkOwnerAndOpen();
        return AlienJniBridge.nativeVarListWindow(handle, scrollYQ4, viewportHQ4, overscan, outWindow);
    }

    /** Wave 14C: Sticky section header lookup; returns 1 (pinned), 0 (none), or <0 (error). */
    public static int stickyHeader(long[] ids, long[] tops, long[] heights,
                                   long scrollYQ4, long[] outPinned) {
        return AlienJniBridge.nativeStickyHeader(ids, tops, heights, scrollYQ4, outPinned);
    }

    public static long pullStep(long state, int ev, long dragQ4) {
        return AlienJniBridge.nativePullStep(state, ev, dragQ4);
    }

    public static long sheetStep(long state, int ev, long yQ4, long velQ4,
                                 long vpHQ4, long kbQ4, long peekQ4, long topQ4, boolean dismiss) {
        return AlienJniBridge.nativeSheetStep(state, ev, yQ4, velQ4, vpHQ4, kbQ4, peekQ4, topQ4, dismiss);
    }

    public static long swipeStep(long state, int ev, long travelQ4, long rowWQ4, long actionWQ4) {
        return AlienJniBridge.nativeSwipeStep(state, ev, travelQ4, rowWQ4, actionWQ4);
    }

    public boolean isClosed() {
        return closed;
    }

    private void checkOwner() {
        if (Thread.currentThread() != ownerThread) {
            throw new IllegalStateException("AlienTouchHost must be accessed on its owner UI thread");
        }
    }

    private void checkOwnerAndOpen() {
        checkOwner();
        if (closed || handle == 0L) {
            throw new IllegalStateException("AlienTouchHost is closed");
        }
    }
}
