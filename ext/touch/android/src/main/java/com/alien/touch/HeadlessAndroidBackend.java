package com.alien.touch;

import java.util.ArrayList;
import java.util.Collections;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.TreeMap;

/** Headless JVM renderer implementing AlienViewBackend for live JNI and reconciler tests. */
public final class HeadlessAndroidBackend implements AlienViewBackend {

    public static final class ListWindowState {
        public final long listId, totalItems, firstIdx, endIdx, logicalBaseYQ4, windowOriginYQ4, restoreScrollYQ4, scrollGen, jumpSeq;
        public final int itemHQ4;

        public ListWindowState(long listId, long totalItems, int itemHQ4, long firstIdx, long endIdx,
                               long logicalBaseYQ4, long windowOriginYQ4, long restoreScrollYQ4, long scrollGen, long jumpSeq) {
            this.listId = listId; this.totalItems = totalItems; this.itemHQ4 = itemHQ4;
            this.firstIdx = firstIdx; this.endIdx = endIdx; this.logicalBaseYQ4 = logicalBaseYQ4;
            this.windowOriginYQ4 = windowOriginYQ4; this.restoreScrollYQ4 = restoreScrollYQ4;
            this.scrollGen = scrollGen; this.jumpSeq = jumpSeq;
        }
    }

    public static final class HeadlessNode {
        public final long id;
        public final int kind;
        public long parentId, setFrameCalls, tapHandlerId, tapViewEpoch, scrollBindIncarnation;
        public long scrollTargetYQ4, scrollJumpSeq, committedScrollYQ4, pendingLogicalScrollYQ4;
        public long maxSeenTextRev, pendingTextRev, imageRequestGen;
        public int xQ4, yQ4, wQ4, hQ4, surfaceWidthQ4, restoreCount, imageFit, imageAspectQ4, navTransition;
        public boolean hasPendingScroll, hasPendingText, hasPendingTextRev, committedChecked, imageDirty, imagePinned, refreshing;
        public String pendingText, committedText = "", displayedImageSource = "";
        public ListWindowState listWindow;
        public AlienImageLruCache.Key committedImageKey, pendingImageKey;
        public final List<Long> children = new ArrayList<Long>();
        public final Map<Integer, Integer> intProps = new HashMap<Integer, Integer>();
        public final Map<Integer, String> strProps = new HashMap<Integer, String>();
        public final Map<Integer, Long> eventHandlers = new HashMap<Integer, Long>();
        public final Map<Integer, Long> eventEpochs = new HashMap<Integer, Long>();

        HeadlessNode(long id, int kind) { this.id = id; this.kind = kind; }

        public String getText() { String t = strProps.get(AmProtocol.PROP_TEXT); return (t != null) ? t : ""; }
        public boolean isChecked() { Integer v = intProps.get(AmProtocol.PROP_CHECKED); return v != null && v != 0; }
    }

    private final Map<Long, HeadlessNode> nodes = new HashMap<Long, HeadlessNode>();
    private final Map<AlienImageLruCache.Key, Integer> committedImageRefCounts = new HashMap<AlienImageLruCache.Key, Integer>();
    private final List<PresentationEntry> presentStack = new ArrayList<PresentationEntry>();
    private final Set<String> imageAllowedHosts = new HashSet<String>();
    private final Set<String> imageAllowedPaths = new HashSet<String>();
    private final List<Long> committedFocusAnnouncements = new ArrayList<Long>();
    private AlienImageLruCache imageCache = new AlienImageLruCache();
    private AlienNavTransition.TransitionPlan lastTransitionPlan = AlienNavTransition.TransitionPlan.SNAP_NONE;
    private long rootId, mutationCount, nextScrollBindIncarnation, imagePolicyGen = 1L, imageJobsAdmittedCount, pendingFocusRootId;
    private int profile = AmProtocol.PROFILE_LEGACY_V1, imageDisplayScaleQ4 = AmProtocol.AM_SCALE_Q4_MIN, failAfterMutations = -1;
    private String failMessage = "injected backend fault";
    private Runnable onNextMutationHook, onClearAllHook, onCandidateAbortedHook;

    private TapListener tapListener;
    private ScrollListener scrollListener;
    private TextChangeListener textChangeListener;
    private TextSubmitListener textSubmitListener;
    private ToggleListener toggleListener;
    private DismissModalListener dismissModalListener;
    private LongPressListener longPressListener;
    private SwipeListener swipeListener;
    private RefreshListener refreshListener;

    @Override public void setTapListener(TapListener l)                   { this.tapListener = l; }
    @Override public void setScrollListener(ScrollListener l)             { this.scrollListener = l; }
    @Override public void setTextChangeListener(TextChangeListener l)     { this.textChangeListener = l; }
    @Override public void setTextSubmitListener(TextSubmitListener l)     { this.textSubmitListener = l; }
    @Override public void setToggleListener(ToggleListener l)             { this.toggleListener = l; }
    @Override public void setDismissModalListener(DismissModalListener l) { this.dismissModalListener = l; }
    @Override public void setLongPressListener(LongPressListener l)       { this.longPressListener = l; }
    @Override public void setSwipeListener(SwipeListener l)               { this.swipeListener = l; }
    @Override public void setRefreshListener(RefreshListener l)           { this.refreshListener = l; }
    @Override public void setProfile(int profile)                         { this.profile = profile; }

    public int getProfile()                                           { return profile; }
    public AlienImageLruCache getImageCache()                         { return imageCache; }
    public long getImageJobsAdmittedCount()                           { return imageJobsAdmittedCount; }
    public AlienNavTransition.TransitionPlan getLastTransitionPlan()  { return lastTransitionPlan; }
    public List<Long> getCommittedFocusAnnouncements()                { return Collections.unmodifiableList(committedFocusAnnouncements); }
    public long getMutationCount()                                    { return mutationCount; }
    public long getRootId()                                           { return rootId; }
    public List<PresentationEntry> getPresentStack()                  { return Collections.unmodifiableList(presentStack); }
    public HeadlessNode getNode(long nodeId)                          { return nodes.get(nodeId); }
    public Map<Long, HeadlessNode> getNodesView()                     { return Collections.unmodifiableMap(nodes); }
    public void setOnNextMutationHook(Runnable hook)                  { this.onNextMutationHook = hook; }
    public void setOnClearAllHook(Runnable hook)                      { this.onClearAllHook = hook; }
    public void setOnCandidateAbortedHook(Runnable hook)              { this.onCandidateAbortedHook = hook; }

    public void injectOneShotFailure(int afterCalls, String message) {
        this.failAfterMutations = afterCalls;
        this.failMessage = (message != null) ? message : "injected backend fault";
    }

    public void configureImageHttpsAllowlist(Set<String> hosts, Set<String> exactPaths, int scaleQ4) {
        imageAllowedHosts.clear();
        imageAllowedPaths.clear();
        if (hosts != null) imageAllowedHosts.addAll(hosts);
        if (exactPaths != null) imageAllowedPaths.addAll(exactPaths);
        imageDisplayScaleQ4 = AlienInsetsTracker.clampScaleQ4(scaleQ4);
        imagePolicyGen++;
        imageCache.purgeIncompatiblePolicy(imagePolicyGen);
        drainHeadlessWaitingQueue();
    }

    public boolean isImageSourceAllowed(String canonicalSource) {
        if (canonicalSource == null || canonicalSource.isEmpty()) return false;
        if (canonicalSource.startsWith(AlienImageUriValidator.BUNDLE_SCHEME)) {
            return AlienImageUriValidator.parseBundleUri(canonicalSource) != null;
        }
        String[] hp = AlienImageUriValidator.parseHttpsImage(canonicalSource);
        return hp != null && imageAllowedHosts.contains(hp[0])
            && (imageAllowedPaths.isEmpty() || imageAllowedPaths.contains(hp[1]));
    }

    public AlienAccessibility.Semantics getResolvedAccessibility(long nodeId) {
        HeadlessNode n = nodes.get(nodeId);
        if (n == null) return null;
        Integer en = n.intProps.get(AmProtocol.PROP_ENABLED), tr = n.intProps.get(AmProtocol.PROP_A11Y_TRAITS);
        return AlienAccessibility.resolve(n.kind, n.strProps.get(AmProtocol.PROP_A11Y_LABEL),
            n.strProps.get(AmProtocol.PROP_A11Y_ROLE), (tr != null) ? tr.intValue() : 0, en == null || en.intValue() != 0);
    }

    public boolean isHiddenInAccessibilitySubtree(long nodeId) {
        long cur = nodeId;
        for (int depth = 0; cur != 0L && depth <= AmProtocol.AM_MAX_TREE_DEPTH; depth++) {
            HeadlessNode n = nodes.get(cur);
            if (n == null) return true;
            Integer tr = n.intProps.get(AmProtocol.PROP_A11Y_TRAITS);
            if (tr != null && (tr.intValue() & AlienAccessibility.A11Y_TRAIT_HIDDEN) != 0) return true;
            cur = n.parentId;
        }
        return false;
    }

    public boolean isNodeAccessibilityStop(long nodeId) {
        if (isHiddenInAccessibilitySubtree(nodeId)) return false;
        HeadlessNode n = nodes.get(nodeId);
        if (n == null) return false;
        Long tap = n.eventHandlers.get(AmProtocol.EV_TAP), tog = n.eventHandlers.get(AmProtocol.EV_TOGGLE);
        return AlienAccessibility.isAccessibilityStop(n.kind, getResolvedAccessibility(nodeId),
            tap != null && tap.longValue() != 0L, tog != null && tog.longValue() != 0L);
    }

    private void recordMutation() {
        mutationCount++;
        if (onNextMutationHook != null) { Runnable h = onNextMutationHook; onNextMutationHook = null; h.run(); }
        if (failAfterMutations >= 0) {
            if (failAfterMutations == 0) { failAfterMutations = -1; throw new RuntimeException(failMessage); }
            failAfterMutations--;
        }
    }

    public HeadlessNode findByTestId(String testId) {
        for (HeadlessNode n : nodes.values()) if (testId.equals(n.strProps.get(AmProtocol.PROP_TEST_ID))) return n;
        return null;
    }

    public HeadlessNode findFirstByKind(int viewKind) {
        for (HeadlessNode n : nodes.values()) if (n.kind == viewKind) return n;
        return null;
    }

    private static long handlerOrZero(HeadlessNode n, int evKind) {
        Long h = n.eventHandlers.get(evKind);
        return (h != null) ? h.longValue() : 0L;
    }

    private static long epochOrOne(HeadlessNode n, int evKind) {
        Long ep = n.eventEpochs.get(evKind);
        return (ep != null) ? ep.longValue() : 1L;
    }

    public boolean simulateTap(long nodeId) {
        HeadlessNode n = nodes.get(nodeId);
        if (n == null || n.tapHandlerId == 0L || tapListener == null) return false;
        tapListener.onTap(n.id, n.tapHandlerId, n.tapViewEpoch);
        return true;
    }

    public boolean simulateScroll(long nodeId, long scrollYQ4, int viewportHQ4, int velocityQ4) {
        HeadlessNode n = nodes.get(nodeId);
        if (n == null || scrollListener == null) return false;
        n.pendingLogicalScrollYQ4 = scrollYQ4;
        n.hasPendingScroll = true;
        n.scrollTargetYQ4 = scrollYQ4;
        scrollListener.onScroll(n.id, handlerOrZero(n, AmProtocol.EV_SCROLL), scrollYQ4, viewportHQ4, velocityQ4,
            epochOrOne(n, AmProtocol.EV_SCROLL), (n.listWindow != null) ? n.listWindow.scrollGen : 0L, n.scrollBindIncarnation);
        return true;
    }

    public boolean simulateScrollWithProvenance(long nodeId, long scrollYQ4, int viewportHQ4,
                                                int velocityQ4, long viewEpoch, long scrollGen, long bindIncarnation) {
        HeadlessNode n = nodes.get(nodeId);
        if (n == null || scrollListener == null) return false;
        scrollListener.onScroll(n.id, handlerOrZero(n, AmProtocol.EV_SCROLL), scrollYQ4, viewportHQ4, velocityQ4,
            viewEpoch, scrollGen, bindIncarnation);
        return true;
    }

    public boolean simulateTextChange(long nodeId, String newText) {
        HeadlessNode n = nodes.get(nodeId);
        long h = (n != null && textChangeListener != null) ? handlerOrZero(n, AmProtocol.EV_TEXT_CHANGE) : 0L;
        if (h == 0L) return false;
        n.strProps.put(AmProtocol.PROP_TEXT, newText != null ? newText : "");
        textChangeListener.onTextChange(n.id, h, newText, epochOrOne(n, AmProtocol.EV_TEXT_CHANGE));
        return true;
    }

    public boolean simulateTextSubmit(long nodeId, String text) {
        HeadlessNode n = nodes.get(nodeId);
        if (n == null || textSubmitListener == null) return false;
        textSubmitListener.onTextSubmit(n.id, handlerOrZero(n, AmProtocol.EV_TAP), text, epochOrOne(n, AmProtocol.EV_TEXT_CHANGE));
        return true;
    }

    public boolean simulateToggle(long nodeId, boolean checked) {
        HeadlessNode n = nodes.get(nodeId);
        long h = (n != null && toggleListener != null) ? handlerOrZero(n, AmProtocol.EV_TOGGLE) : 0L;
        if (h == 0L) return false;
        n.intProps.put(AmProtocol.PROP_CHECKED, checked ? 1 : 0);
        toggleListener.onToggle(n.id, h, checked, epochOrOne(n, AmProtocol.EV_TOGGLE));
        return true;
    }

    public boolean simulateDismissModal(long nodeId, int resultingDepth) {
        HeadlessNode n = nodes.get(nodeId);
        if (n == null || dismissModalListener == null) return false;
        dismissModalListener.onDismissModal(n.id, handlerOrZero(n, AmProtocol.EV_DISMISS_MODAL),
            resultingDepth, epochOrOne(n, AmProtocol.EV_DISMISS_MODAL));
        return true;
    }

    public boolean simulateLongPress(long nodeId) {
        HeadlessNode n = nodes.get(nodeId);
        long h = (n != null && longPressListener != null) ? handlerOrZero(n, AmProtocol.EV_LONG_PRESS) : 0L;
        if (h == 0L) return false;
        longPressListener.onLongPress(n.id, h, epochOrOne(n, AmProtocol.EV_LONG_PRESS));
        return true;
    }

    public boolean simulateSwipe(long nodeId, int direction, int dxQ4, int dyQ4, int elapsedMs) {
        HeadlessNode n = nodes.get(nodeId);
        long h = (n != null && swipeListener != null) ? handlerOrZero(n, AmProtocol.EV_SWIPE) : 0L;
        if (h == 0L) return false;
        swipeListener.onSwipe(n.id, h, direction, dxQ4, dyQ4, elapsedMs, epochOrOne(n, AmProtocol.EV_SWIPE));
        return true;
    }

    public boolean simulateRefresh(long nodeId, int pullQ4) {
        HeadlessNode n = nodes.get(nodeId);
        long h = (n != null && refreshListener != null) ? handlerOrZero(n, AmProtocol.EV_REFRESH) : 0L;
        if (h == 0L) return false;
        refreshListener.onRefresh(n.id, h, pullQ4, epochOrOne(n, AmProtocol.EV_REFRESH));
        return true;
    }

    public AlienGestureClassifier.Result simulateGesture(long nodeId, AlienGestureClassifier.Sample[] samples,
                                                         AlienGestureClassifier.NativeScrollAxis scrollAxis,
                                                         boolean refreshOutstanding) {
        HeadlessNode n = nodes.get(nodeId);
        if (n == null) return AlienGestureClassifier.Result.NONE;
        Integer en = n.intProps.get(AmProtocol.PROP_ENABLED);
        boolean enabled = (en == null || en.intValue() != 0);
        AlienGestureClassifier.Binding lp = makeGestureBinding(n, AmProtocol.EV_LONG_PRESS, enabled);
        AlienGestureClassifier.Binding sw = makeGestureBinding(n, AmProtocol.EV_SWIPE, enabled);
        AlienGestureClassifier.Binding rf = makeGestureBinding(n, AmProtocol.EV_REFRESH, enabled);
        AlienGestureClassifier.Result r = AlienGestureClassifier.classify(
            samples, lp, sw, rf, scrollAxis, n.committedScrollYQ4, refreshOutstanding || n.refreshing);
        if (r.kind == AlienGestureClassifier.Kind.LONG_PRESS && longPressListener != null) {
            longPressListener.onLongPress(n.id, lp.handlerId, lp.viewEpoch);
        } else if (r.kind == AlienGestureClassifier.Kind.SWIPE && swipeListener != null) {
            swipeListener.onSwipe(n.id, sw.handlerId, r.direction, (int) r.arg0, (int) r.arg2, (int) r.elapsedMs, sw.viewEpoch);
        } else if (r.kind == AlienGestureClassifier.Kind.REFRESH && refreshListener != null) {
            refreshListener.onRefresh(n.id, rf.handlerId, (int) r.arg0, rf.viewEpoch);
        }
        return r;
    }

    private static AlienGestureClassifier.Binding makeGestureBinding(HeadlessNode n, int evKind, boolean enabled) {
        long h = handlerOrZero(n, evKind);
        return (h == 0L) ? null : new AlienGestureClassifier.Binding(n.id, h, epochOrOne(n, evKind), n.scrollBindIncarnation, enabled, true);
    }

    private void incImageRef(AlienImageLruCache.Key key) {
        if (key == null) return;
        Integer cur = committedImageRefCounts.get(key);
        committedImageRefCounts.put(key, Integer.valueOf(cur != null ? cur.intValue() + 1 : 1));
    }

    private int decImageRef(AlienImageLruCache.Key key) {
        if (key == null) return 0;
        Integer cur = committedImageRefCounts.get(key);
        if (cur == null || cur.intValue() <= 1) {
            committedImageRefCounts.remove(key);
            return 0;
        }
        int next = cur.intValue() - 1;
        committedImageRefCounts.put(key, Integer.valueOf(next));
        return next;
    }

    private boolean hasCommittedImageRef(AlienImageLruCache.Key key) {
        if (key == null) return false;
        Integer cur = committedImageRefCounts.get(key);
        return cur != null && cur.intValue() > 0;
    }

    @Override
    public void clearAll() {
        mutationCount++;
        if (onClearAllHook != null) { Runnable h = onClearAllHook; onClearAllHook = null; h.run(); }
        for (HeadlessNode n : nodes.values()) {
            n.committedImageKey = null; n.pendingImageKey = null;
            n.imageDirty = false; n.imagePinned = false; n.displayedImageSource = "";
        }
        committedImageRefCounts.clear();
        if (profile == AmProtocol.PROFILE_WAVE3_V1) {
            imageCache.tearDown();
            imageCache = new AlienImageLruCache();
        }
        nodes.clear();
        rootId = 0L;
        presentStack.clear();
        lastTransitionPlan = AlienNavTransition.TransitionPlan.SNAP_NONE;
        pendingFocusRootId = 0L;
    }

    private long oldestCommittedRequestGen(AlienImageLruCache.Key key) {
        long best = Long.MAX_VALUE;
        for (HeadlessNode n : nodes.values()) {
            if (n.kind == AmProtocol.VIEW_IMAGE && key.equals(n.committedImageKey)
                    && n.imageRequestGen > 0L && n.imageRequestGen < best) {
                best = n.imageRequestGen;
            }
        }
        return (best == Long.MAX_VALUE) ? 0L : best;
    }

    private void drainHeadlessWaitingQueue() {
        if (profile != AmProtocol.PROFILE_WAVE3_V1 || imageCache.isTornDown()) return;
        for (;;) {
            AlienImageLruCache.Key next = imageCache.peekWaiting();
            if (next == null) break;
            long estBytes = AlienImageLruCache.rgba8Bytes(next.targetLongSide, next.targetLongSide);
            if (!isImageSourceAllowed(next.canonicalSource) || !hasCommittedImageRef(next)
                    || imageCache.isInFlight(next) || estBytes <= 0L
                    || estBytes > AlienImageLruCache.MAX_DECODED_PIXEL_BUDGET_BYTES) {
                imageCache.dequeueWaiting();
                continue;
            }
            long reqGen = oldestCommittedRequestGen(next);
            if (reqGen <= 0L) reqGen = imageCache.nextRequestGeneration();
            if (!imageCache.reserveInFlight(next, estBytes, 0, reqGen)) break;
            imageCache.dequeueWaiting();
            imageJobsAdmittedCount++;
        }
    }

    private void cancelAndUnpinNodeImage(HeadlessNode n) {
        if (n == null || n.kind != AmProtocol.VIEW_IMAGE) return;
        AlienImageLruCache.Key oldKey = n.committedImageKey;
        n.committedImageKey = null;
        if (oldKey != null) {
            if (n.imagePinned) { imageCache.unpin(oldKey); n.imagePinned = false; }
            if (decImageRef(oldKey) == 0) {
                imageCache.cancelInFlight(oldKey);
                imageCache.releaseInFlight(oldKey, false, null);
                imageCache.removeWaiting(oldKey);
            }
        }
        n.pendingImageKey = null;
        n.imageDirty = false;
        n.displayedImageSource = "";
    }

    private void stageNodeImageCandidate(HeadlessNode n) {
        if (profile != AmProtocol.PROFILE_WAVE3_V1 || n == null || n.kind != AmProtocol.VIEW_IMAGE) return;
        String uri = n.strProps.get(AmProtocol.PROP_IMAGE_URI);
        String aid = n.strProps.get(AmProtocol.PROP_ASSET_ID);
        String src = (uri != null && !uri.isEmpty()) ? AlienImageUriValidator.canonicalImageCacheKey(uri)
            : (aid != null && !aid.isEmpty()) ? AlienImageUriValidator.canonicalBundleAssetKey(aid) : null;
        int longSide = AlienImageLruCache.targetLongSide(n.wQ4, n.hQ4, imageDisplayScaleQ4);
        AlienImageLruCache.Key nextKey = (src != null && longSide > 0) ? new AlienImageLruCache.Key(src, longSide, imagePolicyGen) : null;
        boolean matchesCommitted = (nextKey == null) ? (n.committedImageKey == null) : nextKey.equals(n.committedImageKey);
        if (matchesCommitted) {
            n.pendingImageKey = null;
            n.imageDirty = false;
            n.displayedImageSource = (n.committedImageKey != null && n.imagePinned) ? n.committedImageKey.canonicalSource : "";
        } else {
            n.displayedImageSource = "";
            n.pendingImageKey = nextKey;
            n.imageDirty = true;
        }
    }

    @Override
    public void onCandidateAborted() {
        for (HeadlessNode n : nodes.values()) {
            if (n.imageDirty) {
                n.pendingImageKey = null;
                n.imageDirty = false;
                n.displayedImageSource = (n.committedImageKey != null && n.imagePinned) ? n.committedImageKey.canonicalSource : "";
            }
        }
        pendingFocusRootId = 0L;
        if (onCandidateAbortedHook != null) { Runnable h = onCandidateAbortedHook; onCandidateAbortedHook = null; h.run(); }
    }

    @Override
    public void onCommitPublished(long codeEpoch, long viewEpoch, long frameSeq) {
        if (pendingFocusRootId != 0L) {
            committedFocusAnnouncements.add(Long.valueOf(pendingFocusRootId));
            pendingFocusRootId = 0L;
        }
        if (profile != AmProtocol.PROFILE_WAVE3_V1) return;
        ArrayList<HeadlessNode> dirtyNodes = new ArrayList<HeadlessNode>();
        ArrayList<AlienImageLruCache.Key> oldKeys = new ArrayList<AlienImageLruCache.Key>();
        ArrayList<Boolean> oldPinned = new ArrayList<Boolean>(), hitCache = new ArrayList<Boolean>();
        /* Phase 1: commit new keys, increment refcounts, and pin cache hits before releasing old keys. */
        for (HeadlessNode n : nodes.values()) {
            if (n.kind != AmProtocol.VIEW_IMAGE || !n.imageDirty) continue;
            n.imageDirty = false;
            AlienImageLruCache.Key oldKey = n.committedImageKey, newKey = n.pendingImageKey;
            boolean wasPinned = n.imagePinned, hit = false;
            n.pendingImageKey = null; n.committedImageKey = newKey; n.imagePinned = false;
            incImageRef(newKey);
            if (newKey == null || !isImageSourceAllowed(newKey.canonicalSource)) {
                n.displayedImageSource = "";
            } else {
                n.imageRequestGen = imageCache.nextRequestGeneration();
                if (imageCache.getCached(newKey) != null) {
                    n.imagePinned = imageCache.pin(newKey);
                    n.displayedImageSource = newKey.canonicalSource;
                    hit = true;
                }
            }
            dirtyNodes.add(n); oldKeys.add(oldKey);
            oldPinned.add(Boolean.valueOf(wasPinned)); hitCache.add(Boolean.valueOf(hit));
        }
        /* Phase 2: release old keys via O(1) refcounts and drain waiting queue on freed capacity. */
        boolean releasedAny = false;
        for (int i = 0; i < dirtyNodes.size(); i++) {
            AlienImageLruCache.Key oldKey = oldKeys.get(i);
            if (oldKey == null) continue;
            if (oldPinned.get(i).booleanValue()) { imageCache.unpin(oldKey); releasedAny = true; }
            if (decImageRef(oldKey) == 0) {
                imageCache.cancelInFlight(oldKey);
                imageCache.releaseInFlight(oldKey, false, null);
                imageCache.removeWaiting(oldKey);
                releasedAny = true;
            }
        }
        if (releasedAny) drainHeadlessWaitingQueue();
        /* Phase 3: admit or enqueue cache misses in oldest-request-generation FIFO order. */
        for (int i = 0; i < dirtyNodes.size(); i++) {
            if (hitCache.get(i).booleanValue()) continue;
            HeadlessNode n = dirtyNodes.get(i);
            AlienImageLruCache.Key newKey = n.committedImageKey;
            if (newKey == null || !isImageSourceAllowed(newKey.canonicalSource)) continue;
            if (imageCache.isInFlight(newKey)) { imageCache.uncancelInFlight(newKey, n.imageRequestGen); continue; }
            long estBytes = AlienImageLruCache.rgba8Bytes(newKey.targetLongSide, newKey.targetLongSide);
            if (estBytes <= 0L || estBytes > AlienImageLruCache.MAX_DECODED_PIXEL_BUDGET_BYTES) continue;
            if (imageCache.peekWaiting() != null) {
                imageCache.enqueueWaiting(newKey, n.imageRequestGen);
                drainHeadlessWaitingQueue();
            } else if (imageCache.reserveInFlight(newKey, estBytes, 0, n.imageRequestGen)) {
                imageJobsAdmittedCount++;
            } else {
                imageCache.enqueueWaiting(newKey, n.imageRequestGen);
            }
        }
    }

    public boolean completeHeadlessImageJob(long nodeId, AlienImageLruCache.Key key, long expectedRequestGen, boolean success) {
        boolean committed = imageCache.releaseInFlight(key, success, success ? key.canonicalSource : null);
        boolean targetPublished = false;
        if (committed) {
            for (HeadlessNode other : nodes.values()) {
                if (other.kind != AmProtocol.VIEW_IMAGE || !key.equals(other.committedImageKey)) continue;
                boolean publish = (other.id == nodeId) ? (other.imageRequestGen == expectedRequestGen)
                    : !key.canonicalSource.equals(other.displayedImageSource);
                if (publish) {
                    if (!other.imagePinned) other.imagePinned = imageCache.pin(key);
                    other.displayedImageSource = key.canonicalSource;
                    if (other.id == nodeId) targetPublished = true;
                }
            }
        }
        drainHeadlessWaitingQueue();
        return targetPublished;
    }

    @Override public void createView(long nodeId, int viewKind) {
        recordMutation();
        HeadlessNode node = new HeadlessNode(nodeId, viewKind);
        if (viewKind == AmProtocol.VIEW_LAZY_LIST || viewKind == AmProtocol.VIEW_SCROLL_VIEW) {
            node.scrollBindIncarnation = ++nextScrollBindIncarnation;
        }
        nodes.put(nodeId, node);
    }

    @Override public void setRoot(long nodeId) { recordMutation(); rootId = nodeId; }

    @Override public void presentStack(long[] rootIds) {
        recordMutation();
        presentStack.clear();
        if (rootIds != null) {
            for (int i = 0; i < rootIds.length; i++) {
                presentStack.add(new PresentationEntry(i + 1L, rootIds[i], AmProtocol.PRES_SHEET, ""));
            }
        }
    }

    @Override public void presentStackEntries(PresentationEntry[] entries) {
        recordMutation();
        presentStack.clear();
        if (entries != null) Collections.addAll(presentStack, entries);
    }

    @Override public void presentStackWithTransition(PresentationEntry[] entries, AlienNavTransition.TransitionPlan transition) {
        presentStackEntries(entries);
        this.lastTransitionPlan = (transition != null) ? transition : AlienNavTransition.TransitionPlan.SNAP_NONE;
        pendingFocusRootId = (entries != null && entries.length > 0) ? entries[entries.length - 1].rootNodeId : rootId;
    }

    @Override public void removeChild(long parentId, long childId) {
        recordMutation();
        HeadlessNode p = nodes.get(parentId), c = nodes.get(childId);
        if (p != null) p.children.remove(Long.valueOf(childId));
        if (c != null) c.parentId = 0L;
    }

    @Override public void destroyView(long nodeId) {
        recordMutation();
        HeadlessNode dead = nodes.remove(nodeId);
        cancelAndUnpinNodeImage(dead);
        if (dead != null && dead.kind == AmProtocol.VIEW_IMAGE) drainHeadlessWaitingQueue();
    }

    @Override public void moveChild(long parentId, long childId, int targetIndex) {
        recordMutation();
        HeadlessNode p = nodes.get(parentId);
        if (p != null) { p.children.remove(Long.valueOf(childId)); p.children.add(targetIndex, childId); }
    }

    @Override public void insertChild(long parentId, long childId, int index) {
        recordMutation();
        HeadlessNode p = nodes.get(parentId), c = nodes.get(childId);
        if (p != null) p.children.add(index, childId);
        if (c != null) c.parentId = parentId;
    }

    private static void flushPendingTextPair(HeadlessNode n) {
        if (!n.hasPendingText || !n.hasPendingTextRev) return;
        long incomingRev = n.pendingTextRev;
        String incomingText = n.pendingText;
        n.hasPendingText = false; n.pendingText = null; n.hasPendingTextRev = false;
        if (incomingRev > n.maxSeenTextRev) {
            n.maxSeenTextRev = incomingRev;
            n.committedText = incomingText;
            n.intProps.put(AmProtocol.PROP_TEXT_REV, (int) incomingRev);
            n.strProps.put(AmProtocol.PROP_TEXT, incomingText);
        }
    }

    @Override public void setPropInt(long nodeId, int propId, int value) {
        recordMutation();
        HeadlessNode n = nodes.get(nodeId);
        if (n == null) return;
        if (n.kind == AmProtocol.VIEW_TEXT_FIELD && propId == AmProtocol.PROP_TEXT_REV) {
            n.pendingTextRev = value & 0xFFFFFFFFL; n.hasPendingTextRev = true; flushPendingTextPair(n);
            return;
        }
        n.intProps.put(propId, value);
        if (n.kind == AmProtocol.VIEW_TOGGLE && propId == AmProtocol.PROP_CHECKED) n.committedChecked = (value != 0);
        else if (propId == AmProtocol.PROP_IMAGE_FIT) n.imageFit = value;
        else if (propId == AmProtocol.PROP_IMAGE_ASPECT_Q4) n.imageAspectQ4 = value;
        else if (propId == AmProtocol.PROP_REFRESHING) n.refreshing = (value != 0);
        else if (propId == AmProtocol.PROP_NAV_TRANSITION) n.navTransition = value;
    }

    @Override public void setPropString(long nodeId, int propId, String value) {
        recordMutation();
        HeadlessNode n = nodes.get(nodeId);
        if (n == null) return;
        String text = (value != null) ? value : "";
        if (n.kind == AmProtocol.VIEW_TEXT_FIELD && propId == AmProtocol.PROP_TEXT) {
            n.pendingText = text; n.hasPendingText = true; flushPendingTextPair(n);
            return;
        }
        n.strProps.put(propId, text);
        if (propId == AmProtocol.PROP_IMAGE_URI || propId == AmProtocol.PROP_ASSET_ID || propId == AmProtocol.PROP_IMAGE_PLACEHOLDER) {
            stageNodeImageCandidate(n);
        }
    }

    @Override public void unsetProp(long nodeId, int propId) {
        recordMutation();
        HeadlessNode n = nodes.get(nodeId);
        if (n == null) return;
        n.intProps.remove(propId);
        n.strProps.remove(propId);
        if (propId == AmProtocol.PROP_REFRESHING) n.refreshing = false;
        else if (propId == AmProtocol.PROP_NAV_TRANSITION) n.navTransition = 0;
        else if (propId == AmProtocol.PROP_IMAGE_FIT) n.imageFit = 0;
        else if (propId == AmProtocol.PROP_IMAGE_ASPECT_Q4) n.imageAspectQ4 = 0;
        else if (propId == AmProtocol.PROP_IMAGE_URI || propId == AmProtocol.PROP_ASSET_ID || propId == AmProtocol.PROP_IMAGE_PLACEHOLDER) {
            stageNodeImageCandidate(n);
        }
    }

    @Override public void bindEvent(long nodeId, int evKind, long handlerId, long viewEpoch) {
        recordMutation();
        HeadlessNode n = nodes.get(nodeId);
        if (n == null) return;
        if (handlerId == 0L) { n.eventHandlers.remove(evKind); n.eventEpochs.remove(evKind); }
        else { n.eventHandlers.put(evKind, handlerId); n.eventEpochs.put(evKind, viewEpoch); }
        if (evKind == AmProtocol.EV_TAP) { n.tapHandlerId = handlerId; n.tapViewEpoch = viewEpoch; }
        else if (evKind == AmProtocol.EV_SCROLL) { n.scrollBindIncarnation = ++nextScrollBindIncarnation; }
    }

    @Override public void setFrame(long nodeId, int xQ4, int yQ4, int wQ4, int hQ4) {
        recordMutation();
        HeadlessNode n = nodes.get(nodeId);
        if (n == null) return;
        n.xQ4 = xQ4; n.yQ4 = yQ4; n.wQ4 = wQ4; n.hQ4 = hQ4; n.setFrameCalls++;
        if (n.kind == AmProtocol.VIEW_LAZY_LIST && n.listWindow != null) n.surfaceWidthQ4 = wQ4;
        if (n.kind == AmProtocol.VIEW_IMAGE) stageNodeImageCandidate(n);
    }

    @Override public void setListWindow(long nodeId, long listId, long totalItems, int itemHQ4, long firstIdx, long endIdx,
                                        long logicalBaseYQ4, long windowOriginYQ4, long restoreScrollYQ4, long scrollGen, long jumpSeq) {
        recordMutation();
        HeadlessNode n = nodes.get(nodeId);
        if (n == null) return;
        n.surfaceWidthQ4 = n.wQ4;
        n.listWindow = new ListWindowState(listId, totalItems, itemHQ4, firstIdx, endIdx,
            logicalBaseYQ4, windowOriginYQ4, restoreScrollYQ4, scrollGen, jumpSeq);
        n.committedScrollYQ4 = restoreScrollYQ4;
        n.scrollTargetYQ4 = restoreScrollYQ4;
        if (jumpSeq > n.scrollJumpSeq) n.scrollJumpSeq = jumpSeq;
    }

    @Override public void scrollTo(long nodeId, long targetYQ4, long jumpSeq) {
        recordMutation();
        HeadlessNode n = nodes.get(nodeId);
        if (n != null && (jumpSeq == 0L || jumpSeq >= n.scrollJumpSeq)) {
            n.scrollTargetYQ4 = targetYQ4; n.committedScrollYQ4 = targetYQ4; n.scrollJumpSeq = jumpSeq;
        }
    }

    @Override public void scrollRestore(long nodeId, long restoreYQ4, long jumpSeq) {
        recordMutation();
        HeadlessNode n = nodes.get(nodeId);
        if (n != null) { n.scrollTargetYQ4 = restoreYQ4; n.committedScrollYQ4 = restoreYQ4; n.scrollJumpSeq = jumpSeq; }
    }

    @Override public long getScrollBindIncarnation(long nodeId) {
        HeadlessNode n = nodes.get(nodeId);
        return (n != null) ? n.scrollBindIncarnation : 0L;
    }

    @Override public void ackScroll(long nodeId, long scrollGen, long sampleSeq, long committedLogicalYQ4) {
        HeadlessNode n = nodes.get(nodeId);
        if (n != null) { n.hasPendingScroll = false; n.committedScrollYQ4 = committedLogicalYQ4; }
    }

    @Override public void ackTextCommit(long nodeId, String committedText, long committedRev) {
        HeadlessNode n = nodes.get(nodeId);
        if (n == null) return;
        String t = (committedText != null) ? committedText : "";
        n.committedText = t;
        if (committedRev > n.maxSeenTextRev) n.maxSeenTextRev = committedRev;
        n.strProps.put(AmProtocol.PROP_TEXT, t);
        n.intProps.put(AmProtocol.PROP_TEXT_REV, (int) committedRev);
    }

    @Override public void restoreCommittedText(long nodeId, String committedText) {
        HeadlessNode n = nodes.get(nodeId);
        if (n != null) { n.strProps.put(AmProtocol.PROP_TEXT, (committedText != null) ? committedText : n.committedText); n.restoreCount++; }
    }

    @Override public void restoreCommittedToggle(long nodeId, boolean committedChecked) {
        HeadlessNode n = nodes.get(nodeId);
        if (n != null) { n.committedChecked = committedChecked; n.intProps.put(AmProtocol.PROP_CHECKED, committedChecked ? 1 : 0); n.restoreCount++; }
    }

    @Override public void restoreCommittedToggle(long nodeId) {
        HeadlessNode n = nodes.get(nodeId);
        if (n != null) { n.intProps.put(AmProtocol.PROP_CHECKED, n.committedChecked ? 1 : 0); n.restoreCount++; }
    }

    @Override public void restoreCommittedScroll(long nodeId, long committedLogicalScrollYQ4) {
        HeadlessNode n = nodes.get(nodeId);
        if (n != null) { n.scrollTargetYQ4 = committedLogicalScrollYQ4; n.restoreCount++; }
    }

    @Override public MeasuredSize measureText(int fontId, int fontWeight, int fontSizeQ4, int maxWQ4, int maxLines, String text) {
        int fs = (fontSizeQ4 > 0) ? fontSizeQ4 : 224;
        int charW = Math.max(16, (fs * 3) / 5), lineH = Math.max(16, (fs * 5) / 4);
        int codePoints = (text == null) ? 0 : text.codePointCount(0, text.length());
        int rawW = codePoints * charW;
        int w = (maxWQ4 > 0 && rawW > maxWQ4) ? maxWQ4 : rawW;
        int lines = (maxWQ4 > 0 && rawW > maxWQ4) ? ((codePoints + Math.max(1, maxWQ4 / charW) - 1) / Math.max(1, maxWQ4 / charW)) : 1;
        if (maxLines > 0 && lines > maxLines) lines = maxLines;
        return new MeasuredSize(Math.min(w, AmProtocol.AM_Q4_COORD_MAX), Math.min(lines * lineH, AmProtocol.AM_Q4_COORD_MAX));
    }

    public long computeTreeHash() {
        long h = 0xcbf29ce484222325L;
        h = mixLong(mixLong(h, rootId), presentStack.size());
        for (PresentationEntry pe : presentStack) {
            h = mixString(mixLong(mixLong(mixLong(h, pe.screenId), pe.rootNodeId), pe.presKind), pe.title);
        }
        if (rootId != 0L && nodes.containsKey(rootId)) h = hashSubtree(h, rootId);
        for (PresentationEntry pe : presentStack) if (nodes.containsKey(pe.rootNodeId)) h = hashSubtree(h, pe.rootNodeId);
        return h;
    }

    private long hashSubtree(long h, long id) {
        HeadlessNode n = nodes.get(id);
        if (n == null) return h;
        h = mixLong(mixLong(mixLong(mixLong(mixLong(h, n.kind), n.xQ4), n.yQ4), n.wQ4), n.hQ4);
        for (Map.Entry<Integer, Integer> e : new TreeMap<Integer, Integer>(n.intProps).entrySet()) {
            h = mixLong(mixLong(h, e.getKey()), e.getValue());
        }
        for (Map.Entry<Integer, String> e : new TreeMap<Integer, String>(n.strProps).entrySet()) {
            h = mixString(mixLong(h, e.getKey()), e.getValue());
        }
        if (n.listWindow != null) {
            ListWindowState lw = n.listWindow;
            h = mixLong(mixLong(mixLong(mixLong(mixLong(mixLong(h, lw.listId), lw.totalItems), lw.firstIdx),
                lw.endIdx), lw.logicalBaseYQ4), lw.windowOriginYQ4);
        }
        h = mixLong(h, n.children.size());
        for (Long cid : n.children) h = hashSubtree(h, cid);
        return h;
    }

    private static long mixLong(long h, long v) { return (h ^ v) * 0x100000001b3L; }

    private static long mixString(long h, String s) {
        if (s == null) return mixLong(h, 0L);
        h = mixLong(h, s.length());
        for (int i = 0, len = s.length(); i < len; i++) h = mixLong(h, s.charAt(i));
        return h;
    }

    public String dumpTree() {
        if (rootId == 0L || !nodes.containsKey(rootId)) return "<empty>";
        StringBuilder sb = new StringBuilder();
        dumpNode(sb, rootId, 0);
        return sb.toString();
    }

    private void dumpNode(StringBuilder sb, long id, int depth) {
        HeadlessNode n = nodes.get(id);
        if (n == null) return;
        for (int i = 0; i < depth; i++) sb.append("  ");
        sb.append(AmProtocol.viewKindName(n.kind)).append('#').append(n.id)
          .append(" [").append(n.xQ4).append(',').append(n.yQ4).append(' ').append(n.wQ4).append('x').append(n.hQ4).append(']');
        String text = n.strProps.get(AmProtocol.PROP_TEXT);
        if (text != null) sb.append(" text=\"").append(text).append('"');
        if (n.listWindow != null) {
            sb.append(" window=[").append(n.listWindow.firstIdx).append(',').append(n.listWindow.endIdx)
              .append(") base=").append(n.listWindow.logicalBaseYQ4);
        }
        if (n.tapHandlerId != 0L) sb.append(" tap=").append(n.tapHandlerId);
        sb.append('\n');
        for (Long cid : n.children) dumpNode(sb, cid, depth + 1);
    }
}
