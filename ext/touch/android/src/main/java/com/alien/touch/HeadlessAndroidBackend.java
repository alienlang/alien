package com.alien.touch;

import java.util.ArrayList;
import java.util.Collections;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.TreeMap;

/**
 * Full live JVM headless renderer implementing AlienViewBackend for testing
 * without Android SDK/ART.
 *
 * Tracks mounted views, hierarchy order, physical q4 frames, scalar/string props,
 * presentation stack, LAZY_LIST windows & rebased anchors, scroll targets, all
 * event bindings, a monotonic mutationCount, deterministic tree hashing, and
 * fault-injection / reentrancy hooks for adversarial tests.
 */
public final class HeadlessAndroidBackend implements AlienViewBackend {

    public static final class ListWindowState {
        public final long listId;
        public final long totalItems;
        public final int itemHQ4;
        public final long firstIdx;
        public final long endIdx;
        public final long logicalBaseYQ4;
        public final long windowOriginYQ4;
        public final long restoreScrollYQ4;
        public final long scrollGen;
        public final long jumpSeq;

        public ListWindowState(long listId, long totalItems, int itemHQ4, long firstIdx,
                               long endIdx, long logicalBaseYQ4, long windowOriginYQ4,
                               long restoreScrollYQ4, long scrollGen, long jumpSeq) {
            this.listId = listId;
            this.totalItems = totalItems;
            this.itemHQ4 = itemHQ4;
            this.firstIdx = firstIdx;
            this.endIdx = endIdx;
            this.logicalBaseYQ4 = logicalBaseYQ4;
            this.windowOriginYQ4 = windowOriginYQ4;
            this.restoreScrollYQ4 = restoreScrollYQ4;
            this.scrollGen = scrollGen;
            this.jumpSeq = jumpSeq;
        }
    }

    public static final class HeadlessNode {
        public final long id;
        public final int kind;
        public long parentId;
        public final List<Long> children = new ArrayList<Long>();
        public int xQ4;
        public int yQ4;
        public int wQ4;
        public int hQ4;
        public long setFrameCalls;
        public final Map<Integer, Integer> intProps = new HashMap<Integer, Integer>();
        public final Map<Integer, String> strProps = new HashMap<Integer, String>();
        public final Map<Integer, Long> eventHandlers = new HashMap<Integer, Long>();
        public final Map<Integer, Long> eventEpochs = new HashMap<Integer, Long>();
        public long tapHandlerId;
        public long tapViewEpoch;
        public ListWindowState listWindow;
        public int surfaceWidthQ4;
        public long scrollBindIncarnation;
        public long scrollTargetYQ4;
        public long scrollJumpSeq;
        public long committedScrollYQ4;
        public long pendingLogicalScrollYQ4;
        public boolean hasPendingScroll;
        public long maxSeenTextRev;
        public boolean hasPendingText;
        public String pendingText;
        public boolean hasPendingTextRev;
        public long pendingTextRev;
        public String committedText = "";
        public boolean committedChecked;
        public int restoreCount;

        /* Wave 3 IMAGE post-commit request tracking & accessibility state */
        public long imageRequestGen;
        public AlienImageLruCache.Key committedImageKey;
        public AlienImageLruCache.Key pendingImageKey;
        public boolean imageDirty;
        public boolean imagePinned;
        public String displayedImageSource = "";
        public int imageFit;
        public int imageAspectQ4;
        public boolean refreshing;
        public int navTransition;

        HeadlessNode(long id, int kind) {
            this.id = id;
            this.kind = kind;
        }

        public String getText() {
            String t = strProps.get(AmProtocol.PROP_TEXT);
            return (t != null) ? t : "";
        }

        public boolean isChecked() {
            Integer v = intProps.get(AmProtocol.PROP_CHECKED);
            return v != null && v != 0;
        }
    }

    private final Map<Long, HeadlessNode> nodes = new HashMap<Long, HeadlessNode>();
    private long rootId = 0L;
    private List<PresentationEntry> presentStack = new ArrayList<PresentationEntry>();
    private long mutationCount = 0L;
    private long nextScrollBindIncarnation = 0L;

    private TapListener tapListener;
    private ScrollListener scrollListener;
    private TextChangeListener textChangeListener;
    private TextSubmitListener textSubmitListener;
    private ToggleListener toggleListener;
    private DismissModalListener dismissModalListener;
    private LongPressListener longPressListener;
    private SwipeListener swipeListener;
    private RefreshListener refreshListener;

    /* Wave 3 headless state: bounded image cache, policy, transitions & focus announcements */
    private int profile = AmProtocol.PROFILE_LEGACY_V1;
    private int imageDisplayScaleQ4 = AmProtocol.AM_SCALE_Q4_MIN;
    private long imagePolicyGen = 1L;
    private final Set<String> imageAllowedHosts = new HashSet<String>();
    private final Set<String> imageAllowedPaths = new HashSet<String>();
    private AlienImageLruCache imageCache = new AlienImageLruCache();
    private long imageJobsAdmittedCount = 0L;
    private AlienNavTransition.TransitionPlan lastTransitionPlan = AlienNavTransition.TransitionPlan.SNAP_NONE;
    private long pendingFocusRootId = 0L;
    private final List<Long> committedFocusAnnouncements = new ArrayList<Long>();

    /* Test fault-injection & reentrancy hooks */
    private int failAfterMutations = -1;
    private String failMessage = "injected backend fault";
    private Runnable onNextMutationHook;
    private Runnable onClearAllHook;
    private Runnable onCandidateAbortedHook;

    @Override
    public void setTapListener(TapListener listener) {
        this.tapListener = listener;
    }

    @Override
    public void setScrollListener(ScrollListener listener) {
        this.scrollListener = listener;
    }

    @Override
    public void setTextChangeListener(TextChangeListener listener) {
        this.textChangeListener = listener;
    }

    @Override
    public void setTextSubmitListener(TextSubmitListener listener) {
        this.textSubmitListener = listener;
    }

    @Override
    public void setToggleListener(ToggleListener listener) {
        this.toggleListener = listener;
    }

    @Override
    public void setDismissModalListener(DismissModalListener listener) {
        this.dismissModalListener = listener;
    }

    @Override
    public void setLongPressListener(LongPressListener listener) {
        this.longPressListener = listener;
    }

    @Override
    public void setSwipeListener(SwipeListener listener) {
        this.swipeListener = listener;
    }

    @Override
    public void setRefreshListener(RefreshListener listener) {
        this.refreshListener = listener;
    }

    @Override
    public void setProfile(int profile) {
        this.profile = profile;
    }

    public int getProfile() {
        return profile;
    }

    public AlienImageLruCache getImageCache() {
        return imageCache;
    }

    public long getImageJobsAdmittedCount() {
        return imageJobsAdmittedCount;
    }

    public AlienNavTransition.TransitionPlan getLastTransitionPlan() {
        return lastTransitionPlan;
    }

    public List<Long> getCommittedFocusAnnouncements() {
        return Collections.unmodifiableList(committedFocusAnnouncements);
    }

    /** Configure immutable HTTPS allowlist for Wave 3 headless image tests (bumps policy generation). */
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
        if (hp == null) return false;
        return imageAllowedHosts.contains(hp[0])
            && (imageAllowedPaths.isEmpty() || imageAllowedPaths.contains(hp[1]));
    }

    /** Resolve Wave 3 accessibility semantics for a mounted headless node. */
    public AlienAccessibility.Semantics getResolvedAccessibility(long nodeId) {
        HeadlessNode n = nodes.get(nodeId);
        if (n == null) return null;
        Integer en = n.intProps.get(AmProtocol.PROP_ENABLED);
        boolean enabled = (en == null || en.intValue() != 0);
        Integer tr = n.intProps.get(AmProtocol.PROP_A11Y_TRAITS);
        int traits = (tr != null) ? tr.intValue() : 0;
        String label = n.strProps.get(AmProtocol.PROP_A11Y_LABEL);
        String role = n.strProps.get(AmProtocol.PROP_A11Y_ROLE);
        return AlienAccessibility.resolve(n.kind, label, role, traits, enabled);
    }

    /** True if this node or any ancestor carries the A11Y_TRAIT_HIDDEN bit. */
    public boolean isHiddenInAccessibilitySubtree(long nodeId) {
        long cur = nodeId;
        int depth = 0;
        while (cur != 0L && depth <= AmProtocol.AM_MAX_TREE_DEPTH) {
            HeadlessNode n = nodes.get(cur);
            if (n == null) return true;
            Integer tr = n.intProps.get(AmProtocol.PROP_A11Y_TRAITS);
            if (tr != null && (tr.intValue() & AlienAccessibility.A11Y_TRAIT_HIDDEN) != 0) {
                return true;
            }
            cur = n.parentId;
            depth++;
        }
        return false;
    }

    /** True if this node is an accessibility stop in the current mounted tree. */
    public boolean isNodeAccessibilityStop(long nodeId) {
        if (isHiddenInAccessibilitySubtree(nodeId)) return false;
        HeadlessNode n = nodes.get(nodeId);
        if (n == null) return false;
        AlienAccessibility.Semantics sem = getResolvedAccessibility(nodeId);
        Long tap = n.eventHandlers.get(AmProtocol.EV_TAP);
        Long tog = n.eventHandlers.get(AmProtocol.EV_TOGGLE);
        return AlienAccessibility.isAccessibilityStop(n.kind, sem,
            tap != null && tap.longValue() != 0L,
            tog != null && tog.longValue() != 0L);
    }

    /** Inject a one-shot RuntimeException after N backend mutation calls. */
    public void injectOneShotFailure(int afterCalls, String message) {
        this.failAfterMutations = afterCalls;
        this.failMessage = (message != null) ? message : "injected backend fault";
    }

    /** Install a one-shot Runnable executed inside the next backend mutation (e.g., reentrant close). */
    public void setOnNextMutationHook(Runnable hook) {
        this.onNextMutationHook = hook;
    }

    /** Install a one-shot Runnable executed inside clearAll() (e.g., failure-cleanup reentrancy). */
    public void setOnClearAllHook(Runnable hook) {
        this.onClearAllHook = hook;
    }

    /** Install a one-shot Runnable executed inside onCandidateAborted() (e.g., error-precedence testing). */
    public void setOnCandidateAbortedHook(Runnable hook) {
        this.onCandidateAbortedHook = hook;
    }

    private void recordMutation() {
        mutationCount++;
        if (onNextMutationHook != null) {
            Runnable hook = onNextMutationHook;
            onNextMutationHook = null;
            hook.run();
        }
        if (failAfterMutations >= 0) {
            if (failAfterMutations == 0) {
                failAfterMutations = -1;
                throw new RuntimeException(failMessage);
            }
            failAfterMutations--;
        }
    }

    public long getMutationCount() {
        return mutationCount;
    }

    public long getRootId() {
        return rootId;
    }

    public List<PresentationEntry> getPresentStack() {
        return Collections.unmodifiableList(presentStack);
    }

    public HeadlessNode getNode(long nodeId) {
        return nodes.get(nodeId);
    }

    public Map<Long, HeadlessNode> getNodesView() {
        return Collections.unmodifiableMap(nodes);
    }

    /** Find the first mounted node with the given PROP_TEST_ID, or null. */
    public HeadlessNode findByTestId(String testId) {
        for (HeadlessNode n : nodes.values()) {
            if (testId.equals(n.strProps.get(AmProtocol.PROP_TEST_ID))) {
                return n;
            }
        }
        return null;
    }

    /** Find the first mounted node of the given viewKind, or null. */
    public HeadlessNode findFirstByKind(int viewKind) {
        for (HeadlessNode n : nodes.values()) {
            if (n.kind == viewKind) {
                return n;
            }
        }
        return null;
    }

    /* ===================================================================== */
    /* Simulated User Event Triggers                                         */
    /* ===================================================================== */

    public boolean simulateTap(long nodeId) {
        HeadlessNode n = nodes.get(nodeId);
        if (n == null || n.tapHandlerId == 0L || tapListener == null) {
            return false;
        }
        tapListener.onTap(n.id, n.tapHandlerId, n.tapViewEpoch);
        return true;
    }

    public boolean simulateScroll(long nodeId, long scrollYQ4, int viewportHQ4, int velocityQ4) {
        HeadlessNode n = nodes.get(nodeId);
        if (n == null || scrollListener == null) {
            return false;
        }
        Long h = n.eventHandlers.get(AmProtocol.EV_SCROLL);
        Long ep = n.eventEpochs.get(AmProtocol.EV_SCROLL);
        long handlerId = (h != null) ? h : 0L;
        long viewEpoch = (ep != null) ? ep : 1L;
        long scrollGen = (n.listWindow != null) ? n.listWindow.scrollGen : 0L;
        n.pendingLogicalScrollYQ4 = scrollYQ4;
        n.hasPendingScroll = true;
        n.scrollTargetYQ4 = scrollYQ4;
        scrollListener.onScroll(n.id, handlerId, scrollYQ4, viewportHQ4, velocityQ4,
            viewEpoch, scrollGen, n.scrollBindIncarnation);
        return true;
    }

    public boolean simulateScrollWithProvenance(long nodeId, long scrollYQ4, int viewportHQ4,
                                                int velocityQ4, long viewEpoch,
                                                long scrollGen, long bindIncarnation) {
        HeadlessNode n = nodes.get(nodeId);
        if (n == null || scrollListener == null) {
            return false;
        }
        Long h = n.eventHandlers.get(AmProtocol.EV_SCROLL);
        long handlerId = (h != null) ? h : 0L;
        scrollListener.onScroll(n.id, handlerId, scrollYQ4, viewportHQ4, velocityQ4,
            viewEpoch, scrollGen, bindIncarnation);
        return true;
    }

    public boolean simulateTextChange(long nodeId, String newText) {
        HeadlessNode n = nodes.get(nodeId);
        if (n == null || textChangeListener == null) {
            return false;
        }
        Long h = n.eventHandlers.get(AmProtocol.EV_TEXT_CHANGE);
        Long ep = n.eventEpochs.get(AmProtocol.EV_TEXT_CHANGE);
        if (h == null || h == 0L) {
            return false;
        }
        /* Native-first edit before dispatching to host. */
        n.strProps.put(AmProtocol.PROP_TEXT, newText != null ? newText : "");
        textChangeListener.onTextChange(n.id, h, newText, ep != null ? ep : 1L);
        return true;
    }

    public boolean simulateTextSubmit(long nodeId, String text) {
        HeadlessNode n = nodes.get(nodeId);
        if (n == null || textSubmitListener == null) {
            return false;
        }
        Long h = n.eventHandlers.get(AmProtocol.EV_TAP);
        Long ep = n.eventEpochs.get(AmProtocol.EV_TEXT_CHANGE);
        textSubmitListener.onTextSubmit(n.id, h != null ? h : 0L, text, ep != null ? ep : 1L);
        return true;
    }

    public boolean simulateToggle(long nodeId, boolean checked) {
        HeadlessNode n = nodes.get(nodeId);
        if (n == null || toggleListener == null) {
            return false;
        }
        Long h = n.eventHandlers.get(AmProtocol.EV_TOGGLE);
        Long ep = n.eventEpochs.get(AmProtocol.EV_TOGGLE);
        if (h == null || h == 0L) {
            return false;
        }
        /* Native-first flip before dispatching to host. */
        n.intProps.put(AmProtocol.PROP_CHECKED, checked ? 1 : 0);
        toggleListener.onToggle(n.id, h, checked, ep != null ? ep : 1L);
        return true;
    }

    public boolean simulateDismissModal(long nodeId, int resultingDepth) {
        HeadlessNode n = nodes.get(nodeId);
        if (n == null || dismissModalListener == null) {
            return false;
        }
        Long h = n.eventHandlers.get(AmProtocol.EV_DISMISS_MODAL);
        Long ep = n.eventEpochs.get(AmProtocol.EV_DISMISS_MODAL);
        dismissModalListener.onDismissModal(n.id, h != null ? h : 0L, resultingDepth, ep != null ? ep : 1L);
        return true;
    }

    public boolean simulateLongPress(long nodeId) {
        HeadlessNode n = nodes.get(nodeId);
        if (n == null || longPressListener == null) return false;
        Long h = n.eventHandlers.get(AmProtocol.EV_LONG_PRESS);
        Long ep = n.eventEpochs.get(AmProtocol.EV_LONG_PRESS);
        if (h == null || h.longValue() == 0L) return false;
        longPressListener.onLongPress(n.id, h.longValue(), ep != null ? ep.longValue() : 1L);
        return true;
    }

    public boolean simulateSwipe(long nodeId, int direction, int dxQ4, int dyQ4, int elapsedMs) {
        HeadlessNode n = nodes.get(nodeId);
        if (n == null || swipeListener == null) return false;
        Long h = n.eventHandlers.get(AmProtocol.EV_SWIPE);
        Long ep = n.eventEpochs.get(AmProtocol.EV_SWIPE);
        if (h == null || h.longValue() == 0L) return false;
        swipeListener.onSwipe(n.id, h.longValue(), direction, dxQ4, dyQ4, elapsedMs,
            ep != null ? ep.longValue() : 1L);
        return true;
    }

    public boolean simulateRefresh(long nodeId, int pullQ4) {
        HeadlessNode n = nodes.get(nodeId);
        if (n == null || refreshListener == null) return false;
        Long h = n.eventHandlers.get(AmProtocol.EV_REFRESH);
        Long ep = n.eventEpochs.get(AmProtocol.EV_REFRESH);
        if (h == null || h.longValue() == 0L) return false;
        refreshListener.onRefresh(n.id, h.longValue(), pullQ4, ep != null ? ep.longValue() : 1L);
        return true;
    }

    /** Run synthetic touch samples through AlienGestureClassifier and dispatch the winning gesture. */
    public AlienGestureClassifier.Result simulateGesture(long nodeId,
                                                         AlienGestureClassifier.Sample[] samples,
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
            swipeListener.onSwipe(n.id, sw.handlerId, r.direction, (int) r.arg0, (int) r.arg2,
                (int) r.elapsedMs, sw.viewEpoch);
        } else if (r.kind == AlienGestureClassifier.Kind.REFRESH && refreshListener != null) {
            refreshListener.onRefresh(n.id, rf.handlerId, (int) r.arg0, rf.viewEpoch);
        }
        return r;
    }

    private static AlienGestureClassifier.Binding makeGestureBinding(HeadlessNode n, int evKind, boolean enabled) {
        Long h = n.eventHandlers.get(evKind);
        if (h == null || h.longValue() == 0L) return null;
        Long ep = n.eventEpochs.get(evKind);
        return new AlienGestureClassifier.Binding(n.id, h.longValue(),
            ep != null ? ep.longValue() : 1L, n.scrollBindIncarnation, enabled, true);
    }

    /* ===================================================================== */
    /* AlienViewBackend Implementation                                       */
    /* ===================================================================== */

    @Override
    public void clearAll() {
        mutationCount++;
        if (onClearAllHook != null) {
            Runnable hook = onClearAllHook;
            onClearAllHook = null;
            hook.run();
        }
        for (HeadlessNode n : nodes.values()) {
            cancelAndUnpinNodeImage(n);
        }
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

    private boolean hasOtherCommittedImageRef(long skipNodeId, AlienImageLruCache.Key key) {
        if (key == null) return false;
        for (HeadlessNode other : nodes.values()) {
            if (other.id != skipNodeId && other.kind == AmProtocol.VIEW_IMAGE
                    && key.equals(other.committedImageKey)) {
                return true;
            }
        }
        return false;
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
        while (true) {
            AlienImageLruCache.Key next = imageCache.peekWaiting();
            if (next == null) break;
            if (!isImageSourceAllowed(next.canonicalSource) || !hasOtherCommittedImageRef(0L, next)) {
                imageCache.dequeueWaiting();
                continue;
            }
            if (imageCache.isInFlight(next)) {
                imageCache.dequeueWaiting();
                continue;
            }
            long estBytes = AlienImageLruCache.rgba8Bytes(next.targetLongSide, next.targetLongSide);
            if (estBytes <= 0L || estBytes > AlienImageLruCache.MAX_DECODED_PIXEL_BUDGET_BYTES) {
                imageCache.dequeueWaiting();
                continue;
            }
            long reqGen = oldestCommittedRequestGen(next);
            if (reqGen <= 0L) reqGen = imageCache.nextRequestGeneration();
            if (!imageCache.reserveInFlight(next, estBytes, 0, reqGen)) {
                break;
            }
            imageCache.dequeueWaiting();
            imageJobsAdmittedCount++;
        }
    }

    private void cancelAndUnpinNodeImage(HeadlessNode n) {
        if (n == null || n.kind != AmProtocol.VIEW_IMAGE) return;
        AlienImageLruCache.Key oldKey = n.committedImageKey;
        n.committedImageKey = null;
        if (oldKey != null) {
            if (n.imagePinned) {
                imageCache.unpin(oldKey);
                n.imagePinned = false;
            }
            if (!hasOtherCommittedImageRef(n.id, oldKey)) {
                imageCache.cancelInFlight(oldKey);
                imageCache.releaseInFlight(oldKey, false, null);
                imageCache.removeWaiting(oldKey);
            }
        }
        n.pendingImageKey = null;
        n.imageDirty = false;
        n.displayedImageSource = "";
    }

    private String resolveNodeCanonicalImageSource(HeadlessNode n) {
        String uri = n.strProps.get(AmProtocol.PROP_IMAGE_URI);
        if (uri != null && !uri.isEmpty()) {
            return AlienImageUriValidator.canonicalImageCacheKey(uri);
        }
        String aid = n.strProps.get(AmProtocol.PROP_ASSET_ID);
        if (aid != null && !aid.isEmpty()) {
            return AlienImageUriValidator.canonicalBundleAssetKey(aid);
        }
        return null;
    }

    private void stageNodeImageCandidate(HeadlessNode n) {
        if (profile != AmProtocol.PROFILE_WAVE3_V1 || n == null || n.kind != AmProtocol.VIEW_IMAGE) {
            return;
        }
        String src = resolveNodeCanonicalImageSource(n);
        int longSide = AlienImageLruCache.targetLongSide(n.wQ4, n.hQ4, imageDisplayScaleQ4);
        AlienImageLruCache.Key nextKey = (src != null && longSide > 0)
            ? new AlienImageLruCache.Key(src, longSide, imagePolicyGen) : null;
        if (nextKey == null ? n.committedImageKey != null : !nextKey.equals(n.committedImageKey)) {
            /* Pass 2 prepares candidate descriptor and stops displaying old source without starting I/O. */
            n.displayedImageSource = "";
            n.pendingImageKey = nextKey;
            n.imageDirty = true;
        }
    }

    @Override
    public void onCandidateAborted() {
        for (HeadlessNode n : nodes.values()) {
            n.pendingImageKey = null;
            n.imageDirty = false;
        }
        pendingFocusRootId = 0L;
        if (onCandidateAbortedHook != null) {
            Runnable hook = onCandidateAbortedHook;
            onCandidateAbortedHook = null;
            hook.run();
        }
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
        ArrayList<Boolean> oldPinned = new ArrayList<Boolean>();
        ArrayList<Boolean> hitCache = new ArrayList<Boolean>();
        /* Phase 1: commit new keys and immediately pin cache hits before releasing old keys,
         * so sibling swaps in one commit never spuriously cancel or evict a shared key. */
        for (HeadlessNode n : nodes.values()) {
            if (n.kind != AmProtocol.VIEW_IMAGE || !n.imageDirty) continue;
            n.imageDirty = false;
            AlienImageLruCache.Key oldKey = n.committedImageKey;
            AlienImageLruCache.Key newKey = n.pendingImageKey;
            boolean wasPinned = n.imagePinned;
            n.pendingImageKey = null;
            n.committedImageKey = newKey;
            n.imagePinned = false;
            boolean hit = false;
            if (newKey == null || !isImageSourceAllowed(newKey.canonicalSource)) {
                n.displayedImageSource = "";
            } else {
                n.imageRequestGen = imageCache.nextRequestGeneration();
                AlienImageLruCache.Entry cached = imageCache.getCached(newKey);
                if (cached != null) {
                    n.imagePinned = imageCache.pin(newKey);
                    n.displayedImageSource = newKey.canonicalSource;
                    hit = true;
                }
            }
            dirtyNodes.add(n);
            oldKeys.add(oldKey);
            oldPinned.add(Boolean.valueOf(wasPinned));
            hitCache.add(Boolean.valueOf(hit));
        }
        /* Phase 2: release old keys and drain waiting queue on freed capacity. */
        boolean releasedAny = false;
        for (int i = 0; i < dirtyNodes.size(); i++) {
            HeadlessNode n = dirtyNodes.get(i);
            AlienImageLruCache.Key oldKey = oldKeys.get(i);
            if (oldKey == null) continue;
            if (oldPinned.get(i).booleanValue()) {
                imageCache.unpin(oldKey);
                releasedAny = true;
            }
            if (!hasOtherCommittedImageRef(n.id, oldKey)) {
                imageCache.cancelInFlight(oldKey);
                imageCache.releaseInFlight(oldKey, false, null);
                imageCache.removeWaiting(oldKey);
                releasedAny = true;
            }
        }
        if (releasedAny) {
            drainHeadlessWaitingQueue();
        }
        /* Phase 3: admit or enqueue cache misses in oldest-request-generation FIFO order. */
        for (int i = 0; i < dirtyNodes.size(); i++) {
            if (hitCache.get(i).booleanValue()) continue;
            HeadlessNode n = dirtyNodes.get(i);
            AlienImageLruCache.Key newKey = n.committedImageKey;
            if (newKey == null || !isImageSourceAllowed(newKey.canonicalSource)) {
                continue;
            }
            if (imageCache.isInFlight(newKey)) {
                imageCache.uncancelInFlight(newKey, n.imageRequestGen);
                continue;
            }
            long estBytes = AlienImageLruCache.rgba8Bytes(newKey.targetLongSide, newKey.targetLongSide);
            if (estBytes <= 0L || estBytes > AlienImageLruCache.MAX_DECODED_PIXEL_BUDGET_BYTES) {
                continue;
            }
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

    /** Complete a headless in-flight image decode (for deterministic post-commit tests). */
    public boolean completeHeadlessImageJob(long nodeId, AlienImageLruCache.Key key,
                                            long expectedRequestGen, boolean success) {
        boolean committed = imageCache.releaseInFlight(key, success, success ? key.canonicalSource : null);
        boolean targetPublished = false;
        if (committed) {
            for (HeadlessNode other : nodes.values()) {
                if (other.kind != AmProtocol.VIEW_IMAGE || !key.equals(other.committedImageKey)) {
                    continue;
                }
                if (other.id == nodeId) {
                    if (other.imageRequestGen == expectedRequestGen) {
                        if (!other.imagePinned) {
                            other.imagePinned = imageCache.pin(key);
                        }
                        other.displayedImageSource = key.canonicalSource;
                        targetPublished = true;
                    }
                } else if (!key.canonicalSource.equals(other.displayedImageSource)) {
                    if (!other.imagePinned) {
                        other.imagePinned = imageCache.pin(key);
                    }
                    other.displayedImageSource = key.canonicalSource;
                }
            }
        }
        drainHeadlessWaitingQueue();
        return targetPublished;
    }

    @Override
    public void createView(long nodeId, int viewKind) {
        recordMutation();
        HeadlessNode node = new HeadlessNode(nodeId, viewKind);
        if (viewKind == AmProtocol.VIEW_LAZY_LIST || viewKind == AmProtocol.VIEW_SCROLL_VIEW) {
            node.scrollBindIncarnation = ++nextScrollBindIncarnation;
        }
        nodes.put(nodeId, node);
    }

    @Override
    public void setRoot(long nodeId) {
        recordMutation();
        rootId = nodeId;
    }

    @Override
    public void presentStack(long[] rootIds) {
        recordMutation();
        presentStack.clear();
        if (rootIds != null) {
            for (int i = 0; i < rootIds.length; i++) {
                presentStack.add(new PresentationEntry(i + 1L, rootIds[i], AmProtocol.PRES_SHEET, ""));
            }
        }
    }

    @Override
    public void presentStackEntries(PresentationEntry[] entries) {
        recordMutation();
        presentStack.clear();
        if (entries != null) {
            for (PresentationEntry pe : entries) {
                presentStack.add(pe);
            }
        }
    }

    @Override
    public void presentStackWithTransition(PresentationEntry[] entries,
                                           AlienNavTransition.TransitionPlan transition) {
        presentStackEntries(entries);
        this.lastTransitionPlan = (transition != null)
            ? transition : AlienNavTransition.TransitionPlan.SNAP_NONE;
        if (entries != null && entries.length > 0) {
            pendingFocusRootId = entries[entries.length - 1].rootNodeId;
        } else {
            pendingFocusRootId = rootId;
        }
    }

    @Override
    public void removeChild(long parentId, long childId) {
        recordMutation();
        HeadlessNode p = nodes.get(parentId);
        HeadlessNode c = nodes.get(childId);
        if (p != null) {
            p.children.remove(Long.valueOf(childId));
        }
        if (c != null) {
            c.parentId = 0L;
        }
    }

    @Override
    public void destroyView(long nodeId) {
        recordMutation();
        HeadlessNode dead = nodes.remove(nodeId);
        cancelAndUnpinNodeImage(dead);
        if (dead != null && dead.kind == AmProtocol.VIEW_IMAGE) {
            drainHeadlessWaitingQueue();
        }
    }

    @Override
    public void moveChild(long parentId, long childId, int targetIndex) {
        recordMutation();
        HeadlessNode p = nodes.get(parentId);
        if (p != null) {
            p.children.remove(Long.valueOf(childId));
            p.children.add(targetIndex, childId);
        }
    }

    @Override
    public void insertChild(long parentId, long childId, int index) {
        recordMutation();
        HeadlessNode p = nodes.get(parentId);
        HeadlessNode c = nodes.get(childId);
        if (p != null) {
            p.children.add(index, childId);
        }
        if (c != null) {
            c.parentId = parentId;
        }
    }

    private static void flushPendingTextPair(HeadlessNode n) {
        if (!n.hasPendingText || !n.hasPendingTextRev) {
            return;
        }
        long incomingRev = n.pendingTextRev;
        String incomingText = n.pendingText;
        n.hasPendingText = false;
        n.pendingText = null;
        n.hasPendingTextRev = false;
        if (incomingRev > n.maxSeenTextRev) {
            n.maxSeenTextRev = incomingRev;
            n.committedText = incomingText;
            n.intProps.put(AmProtocol.PROP_TEXT_REV, (int) incomingRev);
            n.strProps.put(AmProtocol.PROP_TEXT, incomingText);
        }
    }

    @Override
    public void setPropInt(long nodeId, int propId, int value) {
        recordMutation();
        HeadlessNode n = nodes.get(nodeId);
        if (n != null) {
            if (n.kind == AmProtocol.VIEW_TEXT_FIELD && propId == AmProtocol.PROP_TEXT_REV) {
                /* Sol H-7: stage pendingTextRev and flush once paired with pendingText. */
                n.pendingTextRev = value & 0xFFFFFFFFL;
                n.hasPendingTextRev = true;
                flushPendingTextPair(n);
            } else {
                n.intProps.put(propId, value);
                if (n.kind == AmProtocol.VIEW_TOGGLE && propId == AmProtocol.PROP_CHECKED) {
                    n.committedChecked = (value != 0);
                } else if (propId == AmProtocol.PROP_IMAGE_FIT) {
                    n.imageFit = value;
                } else if (propId == AmProtocol.PROP_IMAGE_ASPECT_Q4) {
                    n.imageAspectQ4 = value;
                } else if (propId == AmProtocol.PROP_REFRESHING) {
                    n.refreshing = (value != 0);
                } else if (propId == AmProtocol.PROP_NAV_TRANSITION) {
                    n.navTransition = value;
                }
            }
        }
    }

    @Override
    public void setPropString(long nodeId, int propId, String value) {
        recordMutation();
        HeadlessNode n = nodes.get(nodeId);
        if (n != null) {
            String text = (value != null) ? value : "";
            if (n.kind == AmProtocol.VIEW_TEXT_FIELD && propId == AmProtocol.PROP_TEXT) {
                /* Sol H-7: stage pendingText and flush once paired with pendingTextRev. */
                n.pendingText = text;
                n.hasPendingText = true;
                flushPendingTextPair(n);
            } else {
                n.strProps.put(propId, text);
                if (propId == AmProtocol.PROP_IMAGE_URI
                        || propId == AmProtocol.PROP_ASSET_ID
                        || propId == AmProtocol.PROP_IMAGE_PLACEHOLDER) {
                    stageNodeImageCandidate(n);
                }
            }
        }
    }

    @Override
    public void unsetProp(long nodeId, int propId) {
        recordMutation();
        HeadlessNode n = nodes.get(nodeId);
        if (n != null) {
            n.intProps.remove(propId);
            n.strProps.remove(propId);
            if (propId == AmProtocol.PROP_REFRESHING) n.refreshing = false;
            else if (propId == AmProtocol.PROP_NAV_TRANSITION) n.navTransition = 0;
            else if (propId == AmProtocol.PROP_IMAGE_FIT) n.imageFit = 0;
            else if (propId == AmProtocol.PROP_IMAGE_ASPECT_Q4) n.imageAspectQ4 = 0;
            else if (propId == AmProtocol.PROP_IMAGE_URI
                    || propId == AmProtocol.PROP_ASSET_ID
                    || propId == AmProtocol.PROP_IMAGE_PLACEHOLDER) {
                stageNodeImageCandidate(n);
            }
        }
    }

    @Override
    public void bindEvent(long nodeId, int evKind, long handlerId, long viewEpoch) {
        recordMutation();
        HeadlessNode n = nodes.get(nodeId);
        if (n != null) {
            if (handlerId == 0L) {
                n.eventHandlers.remove(evKind);
                n.eventEpochs.remove(evKind);
            } else {
                n.eventHandlers.put(evKind, handlerId);
                n.eventEpochs.put(evKind, viewEpoch);
            }
            if (evKind == AmProtocol.EV_TAP) {
                n.tapHandlerId = handlerId;
                n.tapViewEpoch = viewEpoch;
            } else if (evKind == AmProtocol.EV_SCROLL) {
                n.scrollBindIncarnation = ++nextScrollBindIncarnation;
            }
        }
    }

    @Override
    public void setFrame(long nodeId, int xQ4, int yQ4, int wQ4, int hQ4) {
        recordMutation();
        HeadlessNode n = nodes.get(nodeId);
        if (n != null) {
            n.xQ4 = xQ4;
            n.yQ4 = yQ4;
            n.wQ4 = wQ4;
            n.hQ4 = hQ4;
            n.setFrameCalls++;
            if (n.kind == AmProtocol.VIEW_LAZY_LIST && n.listWindow != null) {
                n.surfaceWidthQ4 = wQ4;
            }
            if (n.kind == AmProtocol.VIEW_IMAGE) {
                stageNodeImageCandidate(n);
            }
        }
    }

    @Override
    public void setListWindow(long nodeId, long listId, long totalItems, int itemHQ4,
                              long firstIdx, long endIdx, long logicalBaseYQ4,
                              long windowOriginYQ4, long restoreScrollYQ4,
                              long scrollGen, long jumpSeq) {
        recordMutation();
        HeadlessNode n = nodes.get(nodeId);
        if (n != null) {
            n.surfaceWidthQ4 = n.wQ4;
            n.listWindow = new ListWindowState(
                listId, totalItems, itemHQ4, firstIdx, endIdx,
                logicalBaseYQ4, windowOriginYQ4, restoreScrollYQ4, scrollGen, jumpSeq);
            n.committedScrollYQ4 = restoreScrollYQ4;
            n.scrollTargetYQ4 = restoreScrollYQ4;
            if (jumpSeq > n.scrollJumpSeq) {
                n.scrollJumpSeq = jumpSeq;
            }
        }
    }

    @Override
    public void scrollTo(long nodeId, long targetYQ4, long jumpSeq) {
        recordMutation();
        HeadlessNode n = nodes.get(nodeId);
        if (n != null && (jumpSeq == 0L || jumpSeq >= n.scrollJumpSeq)) {
            n.scrollTargetYQ4 = targetYQ4;
            n.committedScrollYQ4 = targetYQ4;
            n.scrollJumpSeq = jumpSeq;
        }
    }

    @Override
    public void scrollRestore(long nodeId, long restoreYQ4, long jumpSeq) {
        recordMutation();
        HeadlessNode n = nodes.get(nodeId);
        if (n != null) {
            n.scrollTargetYQ4 = restoreYQ4;
            n.committedScrollYQ4 = restoreYQ4;
            n.scrollJumpSeq = jumpSeq;
        }
    }

    @Override
    public long getScrollBindIncarnation(long nodeId) {
        HeadlessNode n = nodes.get(nodeId);
        return (n != null) ? n.scrollBindIncarnation : 0L;
    }

    @Override
    public void ackScroll(long nodeId, long scrollGen, long sampleSeq, long committedLogicalYQ4) {
        HeadlessNode n = nodes.get(nodeId);
        if (n != null) {
            n.hasPendingScroll = false;
            n.committedScrollYQ4 = committedLogicalYQ4;
        }
    }

    @Override
    public void ackTextCommit(long nodeId, String committedText, long committedRev) {
        HeadlessNode n = nodes.get(nodeId);
        if (n != null) {
            String t = (committedText != null) ? committedText : "";
            n.committedText = t;
            if (committedRev > n.maxSeenTextRev) {
                n.maxSeenTextRev = committedRev;
            }
            n.strProps.put(AmProtocol.PROP_TEXT, t);
            n.intProps.put(AmProtocol.PROP_TEXT_REV, (int) committedRev);
        }
    }

    @Override
    public void restoreCommittedText(long nodeId, String committedText) {
        HeadlessNode n = nodes.get(nodeId);
        if (n != null) {
            String t = (committedText != null) ? committedText : n.committedText;
            n.strProps.put(AmProtocol.PROP_TEXT, t);
            n.restoreCount++;
        }
    }

    @Override
    public void restoreCommittedToggle(long nodeId, boolean committedChecked) {
        HeadlessNode n = nodes.get(nodeId);
        if (n != null) {
            n.committedChecked = committedChecked;
            n.intProps.put(AmProtocol.PROP_CHECKED, committedChecked ? 1 : 0);
            n.restoreCount++;
        }
    }

    @Override
    public void restoreCommittedToggle(long nodeId) {
        HeadlessNode n = nodes.get(nodeId);
        if (n != null) {
            n.intProps.put(AmProtocol.PROP_CHECKED, n.committedChecked ? 1 : 0);
            n.restoreCount++;
        }
    }

    @Override
    public void restoreCommittedScroll(long nodeId, long committedLogicalScrollYQ4) {
        HeadlessNode n = nodes.get(nodeId);
        if (n != null) {
            n.scrollTargetYQ4 = committedLogicalScrollYQ4;
            n.restoreCount++;
        }
    }

    /**
     * Deterministic headless text measurer for AMMQ/AMMR:
     * approximates each code point width as 0.6 * fontSizeQ4 and line height as 1.25 * fontSizeQ4,
     * wrapping cleanly within maxWQ4 and maxLines.
     */
    @Override
    public MeasuredSize measureText(int fontId, int fontWeight, int fontSizeQ4,
                                    int maxWQ4, int maxLines, String text) {
        int fs = (fontSizeQ4 > 0) ? fontSizeQ4 : 224; /* default 14 pt */
        int charW = Math.max(16, (fs * 3) / 5);
        int lineH = Math.max(16, (fs * 5) / 4);
        int codePoints = (text == null) ? 0 : text.codePointCount(0, text.length());
        int rawW = codePoints * charW;

        int w;
        int lines;
        if (maxWQ4 > 0 && rawW > maxWQ4) {
            int charsPerLine = Math.max(1, maxWQ4 / charW);
            lines = (codePoints + charsPerLine - 1) / charsPerLine;
            w = maxWQ4;
        } else {
            lines = 1;
            w = rawW;
        }
        if (maxLines > 0 && lines > maxLines) {
            lines = maxLines;
        }
        int h = lines * lineH;
        w = Math.min(w, AmProtocol.AM_Q4_COORD_MAX);
        h = Math.min(h, AmProtocol.AM_Q4_COORD_MAX);
        return new MeasuredSize(w, h);
    }

    /** Compute a deterministic FNV-1a 64-bit hash over the mounted view tree and frames. */
    public long computeTreeHash() {
        long h = 0xcbf29ce484222325L;
        h = mixLong(h, rootId);
        h = mixLong(h, presentStack.size());
        for (PresentationEntry pe : presentStack) {
            h = mixLong(h, pe.screenId);
            h = mixLong(h, pe.rootNodeId);
            h = mixLong(h, pe.presKind);
            h = mixString(h, pe.title);
        }
        if (rootId != 0L && nodes.containsKey(rootId)) {
            h = hashSubtree(h, rootId);
        }
        for (PresentationEntry pe : presentStack) {
            if (nodes.containsKey(pe.rootNodeId)) {
                h = hashSubtree(h, pe.rootNodeId);
            }
        }
        return h;
    }

    private long hashSubtree(long h, long id) {
        HeadlessNode n = nodes.get(id);
        if (n == null) return h;
        h = mixLong(h, n.kind);
        h = mixLong(h, n.xQ4);
        h = mixLong(h, n.yQ4);
        h = mixLong(h, n.wQ4);
        h = mixLong(h, n.hQ4);
        TreeMap<Integer, Integer> sortedInts = new TreeMap<Integer, Integer>(n.intProps);
        for (Map.Entry<Integer, Integer> e : sortedInts.entrySet()) {
            h = mixLong(h, e.getKey());
            h = mixLong(h, e.getValue());
        }
        TreeMap<Integer, String> sortedStrs = new TreeMap<Integer, String>(n.strProps);
        for (Map.Entry<Integer, String> e : sortedStrs.entrySet()) {
            h = mixLong(h, e.getKey());
            h = mixString(h, e.getValue());
        }
        if (n.listWindow != null) {
            h = mixLong(h, n.listWindow.listId);
            h = mixLong(h, n.listWindow.totalItems);
            h = mixLong(h, n.listWindow.firstIdx);
            h = mixLong(h, n.listWindow.endIdx);
            h = mixLong(h, n.listWindow.logicalBaseYQ4);
            h = mixLong(h, n.listWindow.windowOriginYQ4);
        }
        h = mixLong(h, n.children.size());
        for (Long cid : n.children) {
            h = hashSubtree(h, cid);
        }
        return h;
    }

    private static long mixLong(long h, long v) {
        h ^= v;
        return h * 0x100000001b3L;
    }

    private static long mixString(long h, String s) {
        if (s == null) return mixLong(h, 0L);
        h = mixLong(h, s.length());
        for (int i = 0; i < s.length(); i++) {
            h = mixLong(h, s.charAt(i));
        }
        return h;
    }

    /** Render a deterministic multi-line summary of the mounted tree for debugging/assertions. */
    public String dumpTree() {
        if (rootId == 0L || !nodes.containsKey(rootId)) {
            return "<empty>";
        }
        StringBuilder sb = new StringBuilder();
        dumpNode(sb, rootId, 0);
        return sb.toString();
    }

    private void dumpNode(StringBuilder sb, long id, int depth) {
        HeadlessNode n = nodes.get(id);
        if (n == null) {
            return;
        }
        for (int i = 0; i < depth; i++) {
            sb.append("  ");
        }
        sb.append(AmProtocol.viewKindName(n.kind))
          .append("#").append(n.id)
          .append(" [").append(n.xQ4).append(",").append(n.yQ4)
          .append(" ").append(n.wQ4).append("x").append(n.hQ4).append("]");
        String text = n.strProps.get(AmProtocol.PROP_TEXT);
        if (text != null) {
            sb.append(" text=\"").append(text).append("\"");
        }
        if (n.listWindow != null) {
            sb.append(" window=[").append(n.listWindow.firstIdx)
              .append(",").append(n.listWindow.endIdx)
              .append(") base=").append(n.listWindow.logicalBaseYQ4);
        }
        if (n.tapHandlerId != 0L) {
            sb.append(" tap=").append(n.tapHandlerId);
        }
        sb.append('\n');
        for (Long cid : n.children) {
            dumpNode(sb, cid, depth + 1);
        }
    }
}
