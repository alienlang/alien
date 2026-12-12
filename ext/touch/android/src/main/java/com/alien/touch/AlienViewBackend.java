package com.alien.touch;

/**
 * Full platform view backend abstraction driven by AlienViewReconciler Pass 2.
 *
 * Implemented by HeadlessAndroidBackend (live JVM tests) and AndroidViewBackend
 * (real Android View/ViewGroup SDK host).
 */
public interface AlienViewBackend {
    /** Tap event sink installed by AlienTouchHost so views dispatch EV_TAP back to core. */
    interface TapListener {
        void onTap(long nodeId, long handlerId, long viewEpoch);
    }

    /** Scroll event sink installed by AlienTouchHost for LAZY_LIST and SCROLL_VIEW containers. */
    interface ScrollListener {
        void onScroll(long nodeId, long handlerId, long scrollYQ4, int viewportHQ4,
                      int velocityQ4, long viewEpoch, long scrollGen, long bindIncarnation);
    }

    /** Text change sink installed by AlienTouchHost for TEXT_FIELD views. */
    interface TextChangeListener {
        void onTextChange(long nodeId, long handlerId, String newText, long viewEpoch);
    }

    /** Text submit (IME Done/Enter) sink installed by AlienTouchHost for TEXT_FIELD views. */
    interface TextSubmitListener {
        void onTextSubmit(long nodeId, long handlerId, String text, long viewEpoch);
    }

    /** Toggle checked-state sink installed by AlienTouchHost for TOGGLE views. */
    interface ToggleListener {
        void onToggle(long nodeId, long handlerId, boolean checked, long viewEpoch);
    }

    /** Modal / navigation dismissal sink installed by AlienTouchHost for PRESENT_STACK overlays. */
    interface DismissModalListener {
        void onDismissModal(long nodeId, long handlerId, int resultingDepth, long viewEpoch);
    }

    /** Wave 3 long-press event sink installed by AlienTouchHost. */
    interface LongPressListener {
        void onLongPress(long nodeId, long handlerId, long viewEpoch);
    }

    /** Wave 3 directional swipe event sink installed by AlienTouchHost. */
    interface SwipeListener {
        void onSwipe(long nodeId, long handlerId, int direction, int dxQ4, int dyQ4,
                     int elapsedMs, long viewEpoch);
    }

    /** Wave 3 pull-to-refresh event sink installed by AlienTouchHost for scroll containers. */
    interface RefreshListener {
        void onRefresh(long nodeId, long handlerId, int pullQ4, long viewEpoch);
    }

    /** Entry describing one screen in OP_PRESENT_STACK. */
    final class PresentationEntry {
        public final long screenId;
        public final long rootNodeId;
        public final int presKind;
        public final String title;

        public PresentationEntry(long screenId, long rootNodeId, int presKind, String title) {
            this.screenId = screenId;
            this.rootNodeId = rootNodeId;
            this.presKind = presKind;
            this.title = (title != null) ? title : "";
        }
    }

    /** Text measurement output in q4 fixed-point (1 pt = 16 units). */
    final class MeasuredSize {
        public final int wQ4;
        public final int hQ4;

        public MeasuredSize(int wQ4, int hQ4) {
            this.wQ4 = wQ4;
            this.hQ4 = hQ4;
        }
    }

    void setTapListener(TapListener listener);
    default void setScrollListener(ScrollListener listener) {}
    default void setTextChangeListener(TextChangeListener listener) {}
    default void setTextSubmitListener(TextSubmitListener listener) {}
    default void setToggleListener(ToggleListener listener) {}
    default void setDismissModalListener(DismissModalListener listener) {}
    default void setLongPressListener(LongPressListener listener) {}
    default void setSwipeListener(SwipeListener listener) {}
    default void setRefreshListener(RefreshListener listener) {}

    /** Inform backend of immutable host profile (0=LEGACY, 1=WAVE3, 2=UI_V1). */
    default void setProfile(int profile) {}

    void clearAll();
    void createView(long nodeId, int viewKind);
    void setRoot(long nodeId);
    void removeChild(long parentId, long childId);
    void destroyView(long nodeId);
    void moveChild(long parentId, long childId, int targetIndex);
    void insertChild(long parentId, long childId, int index);
    void setPropInt(long nodeId, int propId, int value);
    void setPropString(long nodeId, int propId, String value);
    void unsetProp(long nodeId, int propId);
    void bindEvent(long nodeId, int evKind, long handlerId, long viewEpoch);
    void setFrame(long nodeId, int xQ4, int yQ4, int wQ4, int hQ4);

    /** Optional Pass-2 batch bracket so backends can coalesce multi-prop updates per node. */
    default void beginApplyBatch() {}

    /** Flush any mutations deferred during beginApplyBatch() before presentation/commit. */
    default void endApplyBatch() {}

    /** Present declarative modal/navigation stack root IDs synchronously. */
    default void presentStack(long[] rootIds) {}

    /** Richer presentation stack callback carrying screenId, rootNodeId, presKind, and title. */
    default void presentStackEntries(PresentationEntry[] entries) {
        long[] ids = new long[entries == null ? 0 : entries.length];
        for (int i = 0; i < ids.length; i++) {
            ids[i] = entries[i].rootNodeId;
        }
        presentStack(ids);
    }

    /** Wave 3 presentation callback supplying structural transition plan alongside entries. */
    default void presentStackWithTransition(PresentationEntry[] entries,
                                            AlienNavTransition.TransitionPlan transition) {
        presentStackEntries(entries);
    }

    /** Notify backend after core commits a Pass-2 frame so async image work & a11y focus run post-commit. */
    default void onCommitPublished(long codeEpoch, long viewEpoch, long frameSeq) {}

    /** Notify backend when an uncommitted Pass-2 candidate is aborted (launches zero async jobs). */
    default void onCandidateAborted() {}

    /** Update LAZY_LIST virtualized window, rebased physical surface anchor, offset, and jump watermark. */
    default void setListWindow(long nodeId, long listId, long totalItems, int itemHQ4,
                               long firstIdx, long endIdx, long logicalBaseYQ4,
                               long windowOriginYQ4, long restoreScrollYQ4,
                               long scrollGen, long jumpSeq) {}

    /** Programmatically scroll a LAZY_LIST or SCROLL_VIEW to logical targetYQ4. */
    default void scrollTo(long nodeId, long targetYQ4, long jumpSeq) {}

    /** Restore a SCROLL_VIEW logical offset on FULL_RESET. */
    default void scrollRestore(long nodeId, long restoreYQ4, long jumpSeq) {
        scrollTo(nodeId, restoreYQ4, jumpSeq);
    }

    /** Current monotonic scroll bind incarnation for a mounted LAZY_LIST or SCROLL_VIEW. */
    default long getScrollBindIncarnation(long nodeId) {
        return 0L;
    }

    /** Retire pending logical scroll state after a committed core ScrollAckReceipt. */
    default void ackScroll(long nodeId, long scrollGen, long sampleSeq, long committedLogicalYQ4) {}

    /** Record a host-originated TEXT_FIELD edit that was accepted and committed by core. */
    default void ackTextCommit(long nodeId, String committedText, long committedRev) {}

    /** Restore a TEXT_FIELD widget to its last committed text under callback suppression. */
    default void restoreCommittedText(long nodeId, String committedText) {}

    /** Restore a TOGGLE widget to its last committed checked state under callback suppression. */
    default void restoreCommittedToggle(long nodeId, boolean committedChecked) {}

    /** Restore a TOGGLE widget to its backend-tracked committed checked state under callback suppression. */
    default void restoreCommittedToggle(long nodeId) {}

    /** Restore a scrollable widget to its last committed logical offset under callback suppression. */
    default void restoreCommittedScroll(long nodeId, long committedLogicalScrollYQ4) {}

    /** Measure UTF-8 text for an AMMQ request; returns non-negative q4 width/height. */
    MeasuredSize measureText(int fontId, int fontWeight, int fontSizeQ4,
                             int maxWQ4, int maxLines, String text);
}
