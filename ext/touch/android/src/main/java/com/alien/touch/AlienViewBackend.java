package com.alien.touch;

/** Platform view backend abstraction driven by AlienViewReconciler Pass 2. */
public interface AlienViewBackend {
    interface NativeEventListener {
        void onNativeEvent(long nodeId, long handlerId, int eventCode, int arg1U, int arg2, String payload, long epoch);
    }
    default void setNativeEventListener(NativeEventListener listener) {}
    interface TapListener          { void onTap(long nodeId, long handlerId, long viewEpoch); }
    interface ScrollListener       { void onScroll(long nodeId, long handlerId, long scrollYQ4, int viewportHQ4, int velocityQ4, long viewEpoch, long scrollGen, long bindIncarnation); }
    interface TextChangeListener   { void onTextChange(long nodeId, long handlerId, String newText, long viewEpoch); }
    interface TextSubmitListener   { void onTextSubmit(long nodeId, long handlerId, String text, long viewEpoch); }
    interface ToggleListener       { void onToggle(long nodeId, long handlerId, boolean checked, long viewEpoch); }
    interface DismissModalListener { void onDismissModal(long nodeId, long handlerId, int resultingDepth, long viewEpoch); }
    interface LongPressListener    { void onLongPress(long nodeId, long handlerId, long viewEpoch); }
    interface SwipeListener        { void onSwipe(long nodeId, long handlerId, int direction, int dxQ4, int dyQ4, int elapsedMs, long viewEpoch); }
    interface RefreshListener      { void onRefresh(long nodeId, long handlerId, int pullQ4, long viewEpoch); }

    final class PresentationEntry {
        public final long screenId, rootNodeId;
        public final int presKind;
        public final String title;

        public PresentationEntry(long screenId, long rootNodeId, int presKind, String title) {
            this.screenId = screenId; this.rootNodeId = rootNodeId;
            this.presKind = presKind; this.title = (title != null) ? title : "";
        }
    }

    final class MeasuredSize {
        public final int wQ4, hQ4;
        public MeasuredSize(int wQ4, int hQ4) { this.wQ4 = wQ4; this.hQ4 = hQ4; }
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

    default void beginApplyBatch() {}
    default void endApplyBatch() {}
    default void presentStack(long[] rootIds) {}

    default void presentStackEntries(PresentationEntry[] entries) {
        long[] ids = new long[entries == null ? 0 : entries.length];
        for (int i = 0; i < ids.length; i++) ids[i] = entries[i].rootNodeId;
        presentStack(ids);
    }

    default void presentStackWithTransition(PresentationEntry[] entries, AlienNavTransition.TransitionPlan transition) {
        presentStackEntries(entries);
    }

    default void onCommitPublished(long codeEpoch, long viewEpoch, long frameSeq) {}
    /** Discard staged candidate state on abort; must launch no async work. */
    default void onCandidateAborted() {}
    default void setListWindow(long nodeId, long listId, long totalItems, int itemHQ4, long firstIdx, long endIdx,
                               long logicalBaseYQ4, long windowOriginYQ4, long restoreScrollYQ4, long scrollGen, long jumpSeq) {}
    default void scrollTo(long nodeId, long targetYQ4, long jumpSeq) {}
    default void scrollRestore(long nodeId, long restoreYQ4, long jumpSeq) { scrollTo(nodeId, restoreYQ4, jumpSeq); }
    default long getScrollBindIncarnation(long nodeId) { return 0L; }
    default void ackScroll(long nodeId, long scrollGen, long sampleSeq, long committedLogicalYQ4) {}
    default void ackTextCommit(long nodeId, String committedText, long committedRev) {}
    default void restoreCommittedText(long nodeId, String committedText) {}
    default void restoreCommittedToggle(long nodeId, boolean committedChecked) {}
    default void restoreCommittedToggle(long nodeId) {}
    default void restoreCommittedScroll(long nodeId, long committedLogicalScrollYQ4) {}

    MeasuredSize measureText(int fontId, int fontWeight, int fontSizeQ4, int maxWQ4, int maxLines, String text);
}
