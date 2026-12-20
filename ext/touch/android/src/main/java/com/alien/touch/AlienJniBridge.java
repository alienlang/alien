package com.alien.touch;

/** Low-level JNI binding to ext/touch/android/am_jni_bridge.c (libalien_touch_jni.so). */
public final class AlienJniBridge {
    public static final int META_STATUS           = 0;
    public static final int META_TOKEN            = 1;
    public static final int META_CODE_EPOCH       = 2;
    public static final int META_MEASURE_ENV_GEN  = 3;
    public static final int META_ROUND            = 4;
    public static final int META_VIEW_EPOCH       = 5;
    public static final int META_CONSUMED_COUNT   = 6;
    public static final int META_TEXT_REV_COUNT   = 7;
    public static final int META_SCROLL_ACK_COUNT = 8;
    public static final int META_LEN              = 9;
    public static final int META_PAYLOAD_LEN      = 9;
    public static final int META_EXT_LEN          = 10;
    public static final int RECEIPTS_BUF_LEN      = 3072;

    public static final int SLAB_TIER_MAX         = 0;
    public static final int SLAB_TIER_COMPACT     = 1;
    public static final int SLAB_TIER_FEED        = 2;
    public static final int SLAB_TIER_WIDGET      = 3;

    private static final AsyncReceipt[] EMPTY_ASYNC = new AsyncReceipt[0];
    private static final TextRevReceipt[] EMPTY_TEXT_REV = new TextRevReceipt[0];
    private static final ScrollAckReceipt[] EMPTY_SCROLL_ACK = new ScrollAckReceipt[0];
    private static volatile boolean loaded;

    private AlienJniBridge() {}

    public static synchronized void loadLibrary() {
        if (!loaded) { System.loadLibrary("alien_touch_jni"); loaded = true; }
    }

    public static synchronized void loadLibraryPath(String absolutePath) {
        if (!loaded) { System.load(absolutePath); loaded = true; }
    }

    public static final class AsyncReceipt {
        public final int kind;
        public final long id;
        public AsyncReceipt(int kind, long id) { this.kind = kind; this.id = id; }
    }

    public static final class TextRevReceipt {
        public final long fieldId, rev;
        public TextRevReceipt(long fieldId, long rev) { this.fieldId = fieldId; this.rev = rev; }
    }

    public static final class ScrollAckReceipt {
        public final long listId, originScrollGen, sampleSeq;
        public ScrollAckReceipt(long listId, long originScrollGen, long sampleSeq) {
            this.listId = listId; this.originScrollGen = originScrollGen; this.sampleSeq = sampleSeq;
        }
    }

    public static final class StepResponse {
        public final int status, round;
        public final long pendingToken, codeEpoch, measureEnvGen, viewEpoch;
        public final byte[] payload;
        public final AsyncReceipt[] consumedAsync;
        public final TextRevReceipt[] committedTextRevs;
        public final ScrollAckReceipt[] committedScrollAcks;

        public StepResponse(long[] meta, byte[] payload) { this(meta, payload, null); }

        public StepResponse(long[] meta, byte[] payload, int[] receipts) {
            if (meta == null || meta.length < META_LEN) throw new IllegalArgumentException("Missing step response metadata");
            this.status = (int) meta[META_STATUS];
            this.pendingToken = meta[META_TOKEN];
            this.codeEpoch = meta[META_CODE_EPOCH];
            this.measureEnvGen = meta[META_MEASURE_ENV_GEN];
            this.round = (int) meta[META_ROUND];
            this.viewEpoch = meta[META_VIEW_EPOCH];
            this.payload = payload;

            int consumedCount = receiptCount(meta, META_CONSUMED_COUNT);
            int textRevCount = receiptCount(meta, META_TEXT_REV_COUNT);
            int scrollAckCount = receiptCount(meta, META_SCROLL_ACK_COUNT);
            if (consumedCount + textRevCount + scrollAckCount > AmProtocol.AM_MAX_EVENTS_PER_BATCH
                    || (receipts != null && consumedCount * 2 + textRevCount * 2 + scrollAckCount * 3 > receipts.length)) {
                throw new IllegalArgumentException("Invalid receipt counts or truncated receipt buffer");
            }
            this.consumedAsync = (consumedCount > 0) ? new AsyncReceipt[consumedCount] : EMPTY_ASYNC;
            this.committedTextRevs = (textRevCount > 0) ? new TextRevReceipt[textRevCount] : EMPTY_TEXT_REV;
            this.committedScrollAcks = (scrollAckCount > 0) ? new ScrollAckReceipt[scrollAckCount] : EMPTY_SCROLL_ACK;
            if (receipts != null) {
                int pos = 0;
                for (int i = 0; i < consumedCount; i++, pos += 2) {
                    consumedAsync[i] = new AsyncReceipt(receipts[pos], receipts[pos + 1] & 0xFFFFFFFFL);
                }
                for (int i = 0; i < textRevCount; i++, pos += 2) {
                    committedTextRevs[i] = new TextRevReceipt(receipts[pos] & 0xFFFFFFFFL, receipts[pos + 1] & 0xFFFFFFFFL);
                }
                for (int i = 0; i < scrollAckCount; i++, pos += 3) {
                    committedScrollAcks[i] = new ScrollAckReceipt(
                        receipts[pos] & 0xFFFFFFFFL, receipts[pos + 1] & 0xFFFFFFFFL, receipts[pos + 2] & 0xFFFFFFFFL);
                }
            }
        }
    }

    private static int receiptCount(long[] meta, int field) {
        long count = (meta.length > field) ? meta[field] : 0L;
        if (count < 0 || count > AmProtocol.AM_MAX_EVENTS_PER_BATCH) throw new IllegalArgumentException("Invalid receipt count");
        return (int) count;
    }

    /* Roll back if Java cannot adopt a response that JNI already staged. */
    static StepResponse adoptResponse(long handle, long[] meta, byte[] payload, int[] receipts) {
        try {
            return new StepResponse(meta, payload, receipts);
        } catch (RuntimeException | Error e) {
            if (meta != null && meta.length > META_TOKEN
                    && (meta[META_STATUS] == AmProtocol.AM_STATUS_MEASURE_PENDING
                        || meta[META_STATUS] == AmProtocol.AM_STATUS_PATCH_PENDING)) {
                nativeAbort(handle, meta[META_TOKEN], AmProtocol.AM_ABORT_VALIDATION);
            }
            throw e;
        }
    }

    public static StepResponse step(long handle, byte[] amev) {
        long[] meta = new long[META_LEN]; int[] receipts = new int[RECEIPTS_BUF_LEN];
        return adoptResponse(handle, meta, nativeStep(handle, amev, meta, receipts), receipts);
    }

    public static StepResponse provideMeasures(long handle, long token, byte[] ammr) {
        long[] meta = new long[META_LEN]; int[] receipts = new int[RECEIPTS_BUF_LEN];
        return adoptResponse(handle, meta, nativeProvideMeasures(handle, token, ammr, meta, receipts), receipts);
    }

    public static StepResponse emitRecoveryReset(long handle) {
        long[] meta = new long[META_LEN]; int[] receipts = new int[RECEIPTS_BUF_LEN];
        return adoptResponse(handle, meta, nativeEmitRecoveryReset(handle, meta, receipts), receipts);
    }

    public static StepResponse hotReload(long handle, byte[] ambc, byte[] optViewportAmev) {
        long[] meta = new long[META_LEN]; int[] receipts = new int[RECEIPTS_BUF_LEN];
        return adoptResponse(handle, meta, nativeHotReload(handle, ambc, optViewportAmev, meta, receipts), receipts);
    }

    public static StepResponse hotReloadReplayTape(long handle, byte[] ambc, int flags) {
        long[] meta = new long[META_LEN]; int[] receipts = new int[RECEIPTS_BUF_LEN];
        return adoptResponse(handle, meta, nativeTapeReplayReload(handle, ambc, flags, meta, receipts), receipts);
    }

    public static int startGestureTape(long handle) { return nativeTapeStart(handle); }
    public static int stopGestureTape(long handle)  { return nativeTapeStop(handle); }
    public static int gestureTapeCount(long handle) { return nativeTapeCount(handle); }

    /* Native JNI exports */
    public static native long    nativeCreate(int hostPolicyMask);
    public static native long    nativeCreateWithTier(int hostPolicyMask, int tier);
    public static native long    nativeCreateWithTierProfile(int hostPolicyMask, int tier, int profile);
    public static native int     nativeLoadBytecode(long handle, byte[] ambc);
    public static native int     nativeRegisterAot(long handle, String moduleName);
    public static native int     nativeBindEmbeddedAot(long handle);
    public static native byte[]  nativeHotReload(long handle, byte[] ambc, byte[] optViewportAmev, long[] outMeta, int[] outReceipts);
    public static native byte[]  nativeHotReloadDiff(long handle, byte[] ambc, byte[] optViewportAmev, long[] outMeta, int[] outReceipts);
    public static native byte[]  nativeHotReloadLive(long handle, byte[] ambc, byte[] optViewportAmev, int flags, long[] outMeta, int[] outReceipts);
    public static native byte[]  nativeApplyDeltaAmdp(byte[] baseAmbc, byte[] amdp);
    public static native int     nativeTapeStart(long handle);
    public static native int     nativeTapeStop(long handle);
    public static native int     nativeTapeCount(long handle);
    public static native byte[]  nativeTapeReplayReload(long handle, byte[] ambc, int flags, long[] outMeta, int[] outReceipts);
    public static native byte[]  nativeStep(long handle, byte[] amev, long[] outMeta, int[] outReceipts);
    public static native byte[]  nativeProvideMeasures(long handle, long token, byte[] ammr, long[] outMeta, int[] outReceipts);
    public static native byte[]  nativeEmitRecoveryReset(long handle, long[] outMeta, int[] outReceipts);
    public static native int     nativeCommit(long handle, long token);
    public static native byte[]  nativeReadEffects(long handle);
    public static native byte[]  nativeReadEffectsInto(long handle, byte[] outBuf, int[] outLen);
    public static native int     nativeAckEffects(long handle);
    public static native int     nativeAbort(long handle, long token, int reason);
    public static native int     nativeDestroy(long handle);
    public static native byte[]  nativeStepInto(long handle, byte[] amev, int amevLen, long[] outMeta, int[] outReceipts, byte[] outPayload);
    public static native byte[]  nativeProvideMeasuresInto(long handle, long token, byte[] ammr, int ammrLen, long[] outMeta, int[] outReceipts, byte[] outPayload);
    public static native int     nativeFinishApplyAndCommit(long handle, long token);
    public static native int     nativeSetApplyInProgress(long handle, boolean inProgress);
    public static native long    nativeCommittedViewEpoch(long handle);
    public static native long    nativeCommittedFrameSeq(long handle);
    public static native long    nativeCommittedCodeEpoch(long handle);
    public static native int     nativeCommittedProfile(long handle);
    public static native boolean nativeIsReleaseBuild();
    public static native boolean nativeHasEmbeddedAot();
    public static native long    nativeAnimStartSpring(long handle, int nodeId, int propKind, int valueFormat, double pos, double vel, double target, double stiffness, double damping);
    public static native boolean nativeAnimRetargetSpring(long handle, long animHandle, double newTarget);
    public static native boolean nativeAnimCancel(long handle, long animHandle);
    public static native int     nativeAnimActiveCount(long handle);
    public static native int     nativeAnimTick(long handle, int dtUs, int[] outRecords);
    public static native int     nativeSheetAnchor(int detent, int viewport, int keyboard, int peek, int top);
    public static native int     nativeAmbsAdmitDirect(long handle, byte[] ambp, long[] outEpochSeq);
    public static native int     nativeAmbsCommitDirect(long handle, long epoch, long seq);
    public static native int     nativeAmbsFeedChunk(long handle, byte[] chunk, long[] outEpochSeq);
    public static native byte[]  nativeAmbsTakeCompleted(long handle);
    public static native int     nativeAmbsCommitCompleted(long handle, long epoch, long seq);
    public static native void    nativeAmbsAbortInflight(long handle);
    public static native int     nativeVarListInit(long handle, int count, int defaultHQ4);
    public static native int     nativeVarListSetHeightAnchored(long handle, int itemIdx, int newHQ4, int anchorIdx, long oldScrollQ4, long viewportHQ4, long[] outDeltaScroll);
    public static native int     nativeVarListWindow(long handle, long scrollYQ4, long viewportHQ4, int overscan, long[] outWindow);
    public static native int     nativeStickyHeader(long[] ids, long[] tops, long[] heights, long scrollYQ4, long[] outPinned);
    public static native long    nativePullStep(long state, int ev, long dragQ4);
    public static native long    nativeSheetStep(long state, int ev, long yQ4, long velQ4, long vpHQ4, long kbQ4, long peekQ4, long topQ4, boolean dismiss);
    public static native long    nativeSwipeStep(long state, int ev, long travelQ4, long rowWQ4, long actionWQ4);
}
