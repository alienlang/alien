package com.alien.touch;

import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.Collections;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

/**
 * Two-pass atomic AMBP v1 validator and applier for AlienTouch Android Host.
 * Pass 1 validates all opcodes, tree depth/acyclic invariants, presentation stack,
 * TEXT_FIELD pairs, and LAZY_LIST coverage on a copy-on-write shadow overlay with zero
 * backend mutations on failure. Pass 2 installs scroll surfaces before row frames,
 * atomically reprojects rebased LAZY_LIST rows, defers OP_PRESENT_STACK, and commits in O(delta).
 */
public final class AlienViewReconciler {

    public static final class PatchValidationException extends RuntimeException {
        private static final long serialVersionUID = 1L;
        public PatchValidationException(String message) { super(message); }
    }

    public static final class PatchHeader {
        public final int flags, opCount;
        public final long viewEpoch, frameSeq;

        public PatchHeader(int flags, long viewEpoch, long frameSeq, int opCount) {
            this.flags = flags; this.viewEpoch = viewEpoch; this.frameSeq = frameSeq; this.opCount = opCount;
        }

        public boolean isFullReset() { return (flags & AmProtocol.AMBP_FLAG_FULL_RESET) != 0; }
    }

    public static final class ShadowNode {
        public final long id;
        public final int kind;
        final int incarnation;
        public long parentId;
        int subtreeHeight;
        final AlienReconcilerSupport.LongArrayList childrenRaw;
        public final List<Long> children;

        public boolean hasFrame, checked, hasWindow, refreshing, enabled = true;
        public int xQ4, yQ4, wQ4, hQ4, scrollContentHQ4, itemHQ4, imageFit, imageAspectQ4, navTransition, a11yTraits;
        public long fieldId, textRev, committedScrollYQ4, listId, totalItems, firstIdx, endIdx;
        public long contentHQ4, windowOriginYQ4, restoreScrollYQ4, logicalBaseYQ4, scrollGen, jumpSeq;
        public String text = "", assetId = "", imageUri = "", imagePlaceholder = "";
        public String a11yLabel = "", a11yRole = "", nativeKind = "";
        public Map<Integer, Long> bindings;

        ShadowNode(long id, int kind, int incarnation) {
            this.id = id; this.kind = kind; this.incarnation = incarnation;
            this.childrenRaw = AmProtocol.isContainerKind(kind) ? new AlienReconcilerSupport.LongArrayList() : null;
            this.children = (childrenRaw != null) ? childrenRaw : Collections.<Long>emptyList();
            this.bindings = Collections.<Integer, Long>emptyMap();
        }

        private ShadowNode(ShadowNode s) {
            this.id = s.id; this.kind = s.kind; this.incarnation = s.incarnation;
            this.parentId = s.parentId; this.subtreeHeight = s.subtreeHeight;
            this.childrenRaw = (s.childrenRaw != null) ? new AlienReconcilerSupport.LongArrayList(s.childrenRaw) : null;
            this.children = (childrenRaw != null) ? childrenRaw : Collections.<Long>emptyList();
            this.hasFrame = s.hasFrame; this.xQ4 = s.xQ4; this.yQ4 = s.yQ4; this.wQ4 = s.wQ4; this.hQ4 = s.hQ4;
            this.fieldId = s.fieldId; this.textRev = s.textRev; this.text = s.text; this.checked = s.checked;
            this.scrollContentHQ4 = s.scrollContentHQ4; this.committedScrollYQ4 = s.committedScrollYQ4;
            this.hasWindow = s.hasWindow; this.listId = s.listId; this.totalItems = s.totalItems;
            this.firstIdx = s.firstIdx; this.endIdx = s.endIdx; this.itemHQ4 = s.itemHQ4;
            this.contentHQ4 = s.contentHQ4; this.windowOriginYQ4 = s.windowOriginYQ4;
            this.restoreScrollYQ4 = s.restoreScrollYQ4; this.logicalBaseYQ4 = s.logicalBaseYQ4;
            this.scrollGen = s.scrollGen; this.jumpSeq = s.jumpSeq;
            this.imageFit = s.imageFit; this.imageAspectQ4 = s.imageAspectQ4;
            this.assetId = s.assetId; this.imageUri = s.imageUri; this.imagePlaceholder = s.imagePlaceholder;
            this.refreshing = s.refreshing; this.navTransition = s.navTransition;
            this.a11yLabel = s.a11yLabel; this.a11yRole = s.a11yRole; this.a11yTraits = s.a11yTraits;
            this.enabled = s.enabled; this.nativeKind = s.nativeKind;
            this.bindings = s.bindings.isEmpty() ? Collections.<Integer, Long>emptyMap() : new HashMap<Integer, Long>(s.bindings);
        }

        ShadowNode copy() { return new ShadowNode(this); }

        void setBinding(int evKind, long handlerId) {
            if (handlerId == 0L) {
                if (!bindings.isEmpty()) bindings.remove(evKind);
            } else {
                if (bindings == Collections.<Integer, Long>emptyMap()) bindings = new HashMap<Integer, Long>(2);
                bindings.put(evKind, handlerId);
            }
        }
    }

    private static final String[] PARENT = {"OP_REMOVE_CHILD parent", null, "OP_MOVE_CHILD parent",
        "OP_INSERT_CHILD parent"};
    private static final String[] CHILD = {"OP_REMOVE_CHILD child", null, "OP_MOVE_CHILD child",
        "OP_INSERT_CHILD child"};
    private static final String[] PROP_OPS = {"OP_SET_PROP_I32", "OP_SET_PROP_STR", "OP_UNSET_PROP"};
    private static final String[] PROP_ERRORS = {"", "Wave 3 IMAGE prop on non-IMAGE node ",
        "Wave 3 PROP_REFRESHING on non-scroll node ", "unsupported/forbidden prop_id ",
        "invalid PROP_NATIVE_KIND on node ", "invalid PROP_NATIVE_CONFIG on node "};
    static final ShadowNode DELETED_SENTINEL = new ShadowNode(0L, -1, 0);

    public static final class ValidatedPatch {
        public final PatchHeader header;
        private final AlienViewReconciler owner;
        private final long baseRevision;
        final AlienReconcilerSupport.ParsedOp[] ops;
        final int opCount, nextIncarnation;
        final AmProtocol.LongObjMap<ShadowNode> baseNodes, stagedNodes;
        final long nextRootId;
        final List<AlienViewBackend.PresentationEntry> nextPresentStack;
        final AmProtocol.LongSet nextPresentRoots, rebasedLists, listWindowUpdated, destroyedIds;
        final boolean presentChanged;

        ValidatedPatch(AlienViewReconciler owner, PatchHeader header, AlienReconcilerSupport.ParsedOp[] ops,
                       int opCount, PatchCtx ctx) {
            this.header = header; this.owner = owner; this.baseRevision = owner.shadowRevision;
            this.ops = ops; this.opCount = opCount;
            this.baseNodes = ctx.baseNodes; this.stagedNodes = ctx.stagedNodes;
            this.nextRootId = ctx.shadowRoot; this.nextPresentStack = ctx.shadowPresent;
            this.nextPresentRoots = ctx.shadowPresentRoots; this.presentChanged = ctx.presentChanged;
            this.rebasedLists = ctx.rebasedLists; this.listWindowUpdated = ctx.listWindowUpdated;
            this.destroyedIds = ctx.destroyedIds; this.nextIncarnation = ctx.incCounter;
        }

        ShadowNode getFinalNode(long nodeId) { return AlienReconcilerSupport.overlayGet(baseNodes, stagedNodes, nodeId); }
    }

    private final AmProtocol.LongObjMap<ShadowNode> committedNodes = new AmProtocol.LongObjMap<ShadowNode>(16);
    private final AmProtocol.LongLongMap committedFieldIdToNode = new AmProtocol.LongLongMap(8);
    private final AmProtocol.LongLongMap committedListIdToNode = new AmProtocol.LongLongMap(8);
    static final int[] TRACKED_KINDS = {AmProtocol.VIEW_LAZY_LIST, AmProtocol.VIEW_SCROLL_VIEW,
        AmProtocol.VIEW_TEXT_FIELD, AmProtocol.VIEW_TOGGLE};
    private final AmProtocol.LongSet[] tracked = new AmProtocol.LongSet[AmProtocol.VIEW_KIND_COUNT_UI];
    private final AmProtocol.LongSet committedPresentRoots = new AmProtocol.LongSet(8);
    private final int profile;
    private long committedRootId, committedViewEpoch, committedFrameSeq, shadowRevision;
    private List<AlienViewBackend.PresentationEntry> committedPresentStack = new ArrayList<AlienViewBackend.PresentationEntry>(0);
    private int nextIncarnation = 1;
    private boolean applying;

    public AlienViewReconciler() { this(AmProtocol.PROFILE_LEGACY_V1); }
    public AlienViewReconciler(int profile) {
        if (!AmProtocol.isValidProfile(profile)) throw new IllegalArgumentException("Invalid profile: " + profile);
        this.profile = profile;
        for (int kind : TRACKED_KINDS) tracked[kind] = new AmProtocol.LongSet(8);
    }

    public int getProfile()                                           { return profile; }
    public long getCommittedRootId()                                  { return committedRootId; }
    public long getCommittedViewEpoch()                               { return committedViewEpoch; }
    public long getCommittedFrameSeq()                                { return committedFrameSeq; }
    public int getCommittedNodeCount()                                { return committedNodes.size(); }
    public ShadowNode getCommittedNode(long nodeId)                   { return committedNodes.get(nodeId); }
    public List<AlienViewBackend.PresentationEntry> getCommittedPresentStack() { return Collections.unmodifiableList(committedPresentStack); }
    AmProtocol.LongSet trackedIds(int kind)                           { return tracked[kind]; }
    long findLazyListNodeByListId(long listId)                        { return committedListIdToNode.getOrDefault(listId, 0L); }
    long findTextFieldNodeByFieldId(long fieldId)                     { return committedFieldIdToNode.getOrDefault(fieldId, 0L); }
    public static boolean isSupportedViewKind(int kind)               { return AmProtocol.isValidViewKind(kind); }
    public static boolean isSupportedI32Prop(int propId)              { return AmProtocol.isI32Prop(propId); }
    public static boolean isSupportedStrProp(int propId)              { return AmProtocol.isStrProp(propId); }

    public Map<Long, ShadowNode> getCommittedNodesView() {
        Map<Long, ShadowNode> view = new HashMap<Long, ShadowNode>(committedNodes.size() * 2 + 1);
        for (int i = 0, cap = committedNodes.capacity(); i < cap; i++) {
            if (committedNodes.isSlotOccupied(i)) view.put(committedNodes.keyAt(i), committedNodes.valueAt(i));
        }
        return Collections.unmodifiableMap(view);
    }

    private static final int OP_POOL_INIT_CAP = 64, OP_POOL_MAX_RETAIN = 4096;
    private static final AlienReconcilerSupport.ParsedOp[] EMPTY_OPS = new AlienReconcilerSupport.ParsedOp[0];
    private AlienReconcilerSupport.ParsedOp[] opPool = new AlienReconcilerSupport.ParsedOp[OP_POOL_INIT_CAP];
    private int opPoolPopulated, opPoolActiveLen;
    private boolean scratchInUse;
    private final List<AlienReconcilerSupport.ParsedOp> pass2FrameOps = new ArrayList<AlienReconcilerSupport.ParsedOp>(32);
    private final List<AlienReconcilerSupport.ParsedOp> pass2ScrollOps = new ArrayList<AlienReconcilerSupport.ParsedOp>(8);
    private final List<AlienReconcilerSupport.ParsedOp> pass2LazyRowFrameOps = new ArrayList<AlienReconcilerSupport.ParsedOp>(32);
    private final List<AlienReconcilerSupport.ParsedOp> pass2DeferredDestroys = new ArrayList<AlienReconcilerSupport.ParsedOp>(8);

    private AlienReconcilerSupport.ParsedOp[] acquireOpArray(boolean usePool, int opCount) {
        if (opCount == 0) return EMPTY_OPS;
        if (usePool) {
            if (opPool.length < opCount) opPool = Arrays.copyOf(opPool, Math.max(opCount, opPool.length * 2));
            while (opPoolPopulated < opCount) opPool[opPoolPopulated++] = new AlienReconcilerSupport.ParsedOp();
            scratchInUse = true;
            opPoolActiveLen = opCount;
            return opPool;
        }
        AlienReconcilerSupport.ParsedOp[] fresh = new AlienReconcilerSupport.ParsedOp[opCount];
        for (int i = 0; i < opCount; i++) fresh[i] = new AlienReconcilerSupport.ParsedOp();
        return fresh;
    }

    private void releaseAllScratch() {
        if (scratchInUse) {
            for (int i = 0, n = Math.min(opPoolActiveLen, opPoolPopulated); i < n; i++) opPool[i].aux = null;
            opPoolActiveLen = 0;
            scratchInUse = false;
        }
    }

    public void resetShadow() {
        if (applying) throw new IllegalStateException("Cannot reset shadow during patch application");
        shadowRevision++;
        releaseAllScratch();
        clearCommittedNodes();
        committedPresentRoots.clear();
        committedRootId = 0L;
        committedPresentStack = new ArrayList<AlienViewBackend.PresentationEntry>(0);
        committedViewEpoch = 0L;
        committedFrameSeq = 0L;
    }

    public ValidatedPatch validatePatch(byte[] bytes) {
        return validatePatch(bytes, (bytes != null) ? bytes.length : 0, AmProtocol.AM_SCALE_Q4_MIN);
    }

    public ValidatedPatch validatePatch(byte[] bytes, int displayScaleQ4) {
        return validatePatch(bytes, (bytes != null) ? bytes.length : 0, displayScaleQ4);
    }

    /* Pass-1 op tape: am_and_s_ambp emits [flags, viewEpoch, frameSeq, opCount] then per op word 0 =
     * opcode | small << 8 | primary id << 32 plus 0..8 operand words (<= 9 words per op and <= 4 bytes of tape
     * per wire byte, so min(length / 2 + 8, 4 + 9 * opCount) words always suffice). */
    private static final int TAPE_RETAIN_WORDS = 1 << 16;
    private long[] tapeScratch = new long[256];

    /** Alien-S wire pass: header, freshness, op shapes, stateless prop/geometry/UTF-8 checks, trailing bytes. */
    private long[] decodeWire(byte[] bytes, int length, int displayScaleQ4) {
        if (applying) throw new PatchValidationException("Cannot validate during patch application");
        if (bytes == null || length < AmProtocol.AM_AMBP_HDR_SIZE || length > bytes.length
                || length > AmProtocol.AM_PATCH_BUF_BYTES) {
            throw new PatchValidationException("Invalid AMBP buffer length");
        }
        /* Header + freshness first (O(1), into the retained scratch) so a malformed or huge packet never sizes
         * the tape; then size it tightly from the validated opCount. */
        int rc = AlienJniBridge.leafCall(AlienJniBridge.LEAF_AMBP_HDR, bytes, length, tapeScratch, null,
            displayScaleQ4, committedViewEpoch, committedFrameSeq, 0L);
        int words = (rc < 0) ? 0 : Math.min((length >> 1) + 8, 4 + 9 * rc);
        long[] tape = (tapeScratch.length >= words) ? tapeScratch : new long[words];
        if (words <= TAPE_RETAIN_WORDS) tapeScratch = tape;
        if (rc >= 0) {
            rc = AlienJniBridge.leafCall(AlienJniBridge.LEAF_AMBP, bytes, length, tape, null, profile,
                displayScaleQ4, committedViewEpoch, committedFrameSeq);
        }
        if (rc < 0) {
            throw new PatchValidationException("AMBP wire validation failed (reason " + ((-rc) & 0xFF)
                + ", op " + ((-rc) >>> 8) + ")");
        }
        return tape;
    }

    /** Check a live scroll surface or a lazy jump. Reject missing dispatch even outside AlienTouchHost. */
    static boolean scrollOk(int kind, long content, int extent, long target, long seq, long jump, long restore) {
        long v = AlienJniBridge.leaf(AlienJniBridge.LEAF_SCROLL_OK, kind, content, extent, target, seq, jump, restore);
        if ((v & 1024L) == 0L) throw new IllegalStateException("Stale am_android_leaf_s: no LEAF_SCROLL_OK (op 29)");
        return (v & 1L) != 0L;
    }

    /** Require the high-word validity bit even for no-op properties and standalone reconciler calls. */
    static long stagePlan(int mode, int profile, int kind, int prop, int val, int prior, int nativeState) {
        long plan = AlienJniBridge.leaf(AlienJniBridge.LEAF_STAGE, mode, profile, kind, prop, val, prior, nativeState);
        if ((plan & (1024L << 32)) == 0) {
            throw new IllegalStateException("Stale am_android_leaf_s: no LEAF_STAGE (op 30)");
        }
        return plan;
    }

    /** Reject stale structural verdicts before interpreting either admission or denial. */
    static boolean treeOk(int op, int old, int roots, long parent, long owner, int count, long index) {
        long plan = AlienJniBridge.leaf(AlienJniBridge.LEAF_TREE, op, old, roots, parent, owner, count, index);
        if ((plan & 1024L) == 0L) {
            throw new IllegalStateException("Stale am_android_leaf_s: no LEAF_TREE (op 31)");
        }
        return (plan & 1L) != 0;
    }

    /** Per-patch Pass-1 validation context eliminating repeated lazy-allocation boilerplate. */
    private final class PatchCtx {
        final byte[] bytes;
        final long[] tape;
        final int opCount, displayScaleQ4;
        final boolean isFullReset, isWave3;
        final AmProtocol.LongObjMap<ShadowNode> baseNodes;
        AmProtocol.LongObjMap<ShadowNode> stagedNodes;
        long shadowRoot, w0;
        List<AlienViewBackend.PresentationEntry> shadowPresent;
        AmProtocol.LongSet shadowPresentRoots;
        boolean presentChanged;
        int incCounter, tp = 4;
        AmProtocol.LongLongMap stagedFieldIds, stagedListIds;
        AmProtocol.LongSet createdLazyListIds, createdScrollViewIds, createdNativeIds;
        AmProtocol.LongSet listWindowUpdated, listFrameHChanged, rebasedLists, destroyedIds, wave3CheckIds, oldRoots;
        AmProtocol.LongObjMap<AlienReconcilerSupport.ParsedOp> textOps, textRevOps;
        AmProtocol.LongObjMap<long[]> scrollToTargets;

        PatchCtx(byte[] bytes, long[] tape, PatchHeader hdr, int displayScaleQ4) {
            this.bytes = bytes; this.tape = tape; this.opCount = hdr.opCount; this.displayScaleQ4 = displayScaleQ4;
            this.isFullReset = hdr.isFullReset();
            this.isWave3 = (profile == AmProtocol.PROFILE_WAVE3_V1);
            this.baseNodes = isFullReset ? null : committedNodes;
            this.stagedNodes = isFullReset ? new AmProtocol.LongObjMap<ShadowNode>(Math.max(8, opCount / 3)) : null;
            this.shadowRoot = isFullReset ? 0L : committedRootId;
            this.shadowPresent = isFullReset ? Collections.<AlienViewBackend.PresentationEntry>emptyList() : committedPresentStack;
            this.shadowPresentRoots = isFullReset ? null : committedPresentRoots;
            this.presentChanged = isFullReset;
            this.incCounter = isFullReset ? 1 : nextIncarnation;
        }

        void ensureStaged() {
            if (stagedNodes == null) stagedNodes = new AmProtocol.LongObjMap<ShadowNode>(Math.min(opCount + 4, 64));
        }

        ShadowNode nodeMut(long id, String ctx) {
            ensureStaged();
            ShadowNode n = stagedNodes.get(id);
            if (n == DELETED_SENTINEL) {
                throw new PatchValidationException(ctx + ": unknown node_id " + id);
            }
            if (n == null) {
                n = nodeRo(id, ctx).copy();
                stagedNodes.put(id, n);
            }
            return n;
        }

        ShadowNode nodeRo(long id, String ctx) {
            ShadowNode n = AlienReconcilerSupport.overlayGet(baseNodes, stagedNodes, id);
            if (n == null) {
                throw new PatchValidationException(ctx + ": unknown node_id " + id);
            }
            return n;
        }

        /** Check every role acquisition against the immutable base, never an intermediate detach. Only SET_ROOT,
         * PRESENT_STACK and INSERT can give a node a role; REMOVE and pops can only leave it detached. */
        private boolean admits(int opcode, ShadowNode n, int count, long index) {
            long id = n.id;
            ShadowNode old = baseNodes == null ? null : baseNodes.get(id);
            int prior = old == null ? 0 : 1 | (id == committedRootId ? 2 : 0)
                | (committedPresentRoots.contains(id) ? 4 : 0) | (old.parentId != 0 ? 8 : 0);
            int roots = (id == shadowRoot ? 1 : 0)
                | (shadowPresentRoots != null && shadowPresentRoots.contains(id) ? 2 : 0);
            return treeOk(opcode, prior, roots, n.parentId, 0, count, index);
        }

        private AmProtocol.LongSet mark(AmProtocol.LongSet ids, long id, int capacity) {
            AmProtocol.LongSet set = ids == null ? new AmProtocol.LongSet(capacity) : ids;
            set.add(id);
            return set;
        }

        private void markOldRoot(long id) {
            if (baseNodes != null && baseNodes.containsKey(id)) oldRoots = mark(oldRoots, id, 8);
        }

        /** Reserve a field id even on a repeat assignment, without copying an unchanged shadow node. */
        private void stageField(ShadowNode n, long id, long fid) {
            long owner = overlayIdOwner(isFullReset, stagedFieldIds, committedFieldIdToNode, fid);
            if (fid == 0L || (n.fieldId != 0L && n.fieldId != fid) || (owner > 0L && owner != id)) {
                throw new PatchValidationException("OP_SET_PROP_I32: invalid TEXT_FIELD field_id " + fid);
            }
            if (n.fieldId != fid) nodeMut(id, PROP_OPS[0]).fieldId = fid;
            if (stagedFieldIds == null) stagedFieldIds = new AmProtocol.LongLongMap(8);
            stagedFieldIds.put(fid, id);
        }

        long next()   { return tape[tp++]; }
        long node()   { return w0 >>> 32; }
        int small()   { return (int) ((w0 >>> 8) & 0xFFFFFFL); }

        /** Dispatch a validated tape record, sharing the three property modes. */
        void parseOp(AlienReconcilerSupport.ParsedOp op) {
            w0 = next();
            int opcode = (int) (w0 & 0xFFL);
            switch (opcode) {
                case AmProtocol.OP_CREATE:         parseCreate(op); break;
                case AmProtocol.OP_SET_ROOT:
                    op.reset(opcode);
                    op.a = node();
                    if (op.a != 0 && !admits(opcode, nodeRo(op.a, "OP_SET_ROOT"), 0, 0)) {
                        throw new PatchValidationException("OP_SET_ROOT: invalid root node " + op.a);
                    }
                    markOldRoot(shadowRoot);
                    shadowRoot = op.a;
                    break;
                case AmProtocol.OP_PRESENT_STACK:  parsePresentStack(op); break;
                case AmProtocol.OP_DESTROY:
                    parseDestroy(node(), op);
                    break;
                case AmProtocol.OP_REMOVE_CHILD:
                case AmProtocol.OP_MOVE_CHILD:
                case AmProtocol.OP_INSERT_CHILD:   parseTreeOp(opcode, op); break;
                case AmProtocol.OP_SET_PROP_I32:
                case AmProtocol.OP_SET_PROP_STR:
                case AmProtocol.OP_UNSET_PROP:
                    parseProp(opcode, op);
                    break;
                case AmProtocol.OP_BIND_EVENT:     parseBindEvent(op); break;
                case AmProtocol.OP_SET_FRAME:      parseSetFrame(op); break;
                case AmProtocol.OP_LIST_WINDOW:    parseListWindow(op); break;
                case AmProtocol.OP_SCROLL_TO:
                case AmProtocol.OP_SCROLL_RESTORE: parseScrollOp(opcode, op); break;
                default: throw new PatchValidationException("Unknown AMBP opcode 0x" + Integer.toHexString(opcode));
            }
        }

        private void parseCreate(AlienReconcilerSupport.ParsedOp op) {
            long nodeId = node();
            int kind = small();
            if (AlienReconcilerSupport.overlayGet(baseNodes, stagedNodes, nodeId) != null
                    || (baseNodes != null && baseNodes.containsKey(nodeId))) {
                throw new PatchValidationException("OP_CREATE: invalid node/kind " + nodeId);
            }
            int inc = ++incCounter;
            ensureStaged();
            stagedNodes.put(nodeId, new ShadowNode(nodeId, kind, inc));
            if (kind == AmProtocol.VIEW_LAZY_LIST) {
                createdLazyListIds = mark(createdLazyListIds, nodeId, 4);
            } else if (kind == AmProtocol.VIEW_SCROLL_VIEW) {
                createdScrollViewIds = mark(createdScrollViewIds, nodeId, 4);
            } else if (kind == AmProtocol.VIEW_NATIVE) {
                createdNativeIds = mark(createdNativeIds, nodeId, 4);
            }
            op.reset(AmProtocol.OP_CREATE); op.incarnation = inc; op.a = nodeId; op.i0 = kind;
        }

        private void parsePresentStack(AlienReconcilerSupport.ParsedOp op) {
            int depth = small(), p = (int) node();
            if (baseNodes != null && shadowPresentRoots != null) {
                for (int i = 0; i < shadowPresentRoots.capacity(); i++) {
                    if (shadowPresentRoots.isSlotOccupied(i)) {
                        long id = shadowPresentRoots.keyAt(i);
                        markOldRoot(id);
                        if (isWave3) wave3CheckIds = mark(wave3CheckIds, id, 8);
                    }
                }
            }
            AlienViewBackend.PresentationEntry[] entries = new AlienViewBackend.PresentationEntry[depth];
            AmProtocol.LongSet seenRoots = (depth > 0) ? new AmProtocol.LongSet(depth + 2) : null;
            AmProtocol.LongSet seenScreens = (depth > 0) ? new AmProtocol.LongSet(depth + 2) : null;
            for (int k = 0; k < depth; k++) {
                /* Entry shape, pres_kind, title UTF-8 and root_node_id != 0 were checked by am_and_s_ambp. */
                long screenId = AmProtocol.rdU32(bytes, p), rootNodeId = AmProtocol.rdU32(bytes, p + 4);
                int presKind = AmProtocol.rdU8(bytes, p + 8), titleLen = AmProtocol.rdU16(bytes, p + 9);
                String title = new String(bytes, p + 11, titleLen, StandardCharsets.UTF_8);
                p += 11 + titleLen;
                ShadowNode rootNode = nodeRo(rootNodeId, "OP_PRESENT_STACK root");
                if (!admits(AmProtocol.OP_PRESENT_STACK, rootNode, 0, 0)
                        || !seenRoots.add(rootNodeId) || !seenScreens.add(screenId)) {
                    throw new PatchValidationException("OP_PRESENT_STACK: invalid presentation root " + rootNodeId);
                }
                entries[k] = new AlienViewBackend.PresentationEntry(screenId, rootNodeId, presKind, title);
            }
            shadowPresent = (depth == 0) ? Collections.<AlienViewBackend.PresentationEntry>emptyList()
                : new ArrayList<AlienViewBackend.PresentationEntry>(Arrays.asList(entries));
            shadowPresentRoots = seenRoots;
            presentChanged = true;
            op.reset(AmProtocol.OP_PRESENT_STACK); op.aux = entries;
        }

        /** Check the unsigned index before narrowing. Only MOVE leaves the child's parent link untouched. */
        private void parseTreeOp(int opcode, AlienReconcilerSupport.ParsedOp op) {
            long pair = next();
            long index = pair >>> 32;
            op.reset(opcode);
            op.a = node();
            op.b = pair & 0xFFFFFFFFL;
            int slot = opcode - AmProtocol.OP_REMOVE_CHILD;
            ShadowNode parent = nodeMut(op.a, PARENT[slot]);
            boolean move = opcode == AmProtocol.OP_MOVE_CHILD;
            ShadowNode child = move ? nodeRo(op.b, CHILD[slot]) : nodeMut(op.b, CHILD[slot]);
            int count = parent.childrenRaw == null ? -1 : parent.childrenRaw.size();
            if (opcode == AmProtocol.OP_INSERT_CHILD) {
                if (!admits(opcode, child, count, index)) {
                    throw new PatchValidationException("OP_INSERT_CHILD: invalid insert");
                }
                insertChild(parent, child, (int) index);
            } else if (!treeOk(opcode, 0, 0, child.parentId, op.a, count, index)
                    || !parent.childrenRaw.removeLong(op.b)) {
                throw new PatchValidationException(move ? "OP_MOVE_CHILD: invalid move"
                    : "OP_REMOVE_CHILD: child not attached to parent");
            } else if (move) {
                parent.childrenRaw.addLongAt((int) index, op.b);
            } else {
                child.parentId = 0;
            }
            op.i0 = (int) index;
        }

        /** Check cycles and depth (a dangling ancestor id still counts), then attach and propagate heights. */
        private void insertChild(ShadowNode parent, ShadowNode child, int index) {
            int depth = 1;
            for (long id = parent.id; id != 0; ) {
                if (id == child.id) {
                    throw new PatchValidationException("OP_INSERT_CHILD: cycle detected");
                }
                if (++depth > AmProtocol.AM_MAX_TREE_DEPTH) {
                    throw new PatchValidationException("OP_INSERT_CHILD: tree depth exceeds 256");
                }
                ShadowNode n = AlienReconcilerSupport.overlayGet(baseNodes, stagedNodes, id);
                id = n == null ? 0 : n.parentId;
            }
            if (depth + child.subtreeHeight > AmProtocol.AM_MAX_TREE_DEPTH) {
                child.subtreeHeight = AlienReconcilerSupport.subtreeDepth(baseNodes, stagedNodes, child.id, 0);
                if (depth + child.subtreeHeight > AmProtocol.AM_MAX_TREE_DEPTH) {
                    throw new PatchValidationException("OP_INSERT_CHILD: combined subtree depth exceeds 256");
                }
            }
            parent.childrenRaw.addLongAt(index, child.id);
            child.parentId = parent.id;
            int height = child.subtreeHeight;
            for (ShadowNode n = parent; n != null; n = ancestor(n)) {
                height++;
                if (n.subtreeHeight < height) {
                    nodeMut(n.id, "OP_INSERT_CHILD ancestor").subtreeHeight = height;
                }
            }
        }

        private ShadowNode ancestor(ShadowNode n) {
            return n.parentId == 0 ? null : AlienReconcilerSupport.overlayGet(baseNodes, stagedNodes, n.parentId);
        }

        private void parseDestroy(long nodeId, AlienReconcilerSupport.ParsedOp op) {
            ShadowNode n = nodeRo(nodeId, "OP_DESTROY");
            if (!admits(AmProtocol.OP_DESTROY, n, n.children.size(), 0)) {
                throw new PatchValidationException("OP_DESTROY: node " + nodeId + " still live/attached");
            }
            if (n.kind == AmProtocol.VIEW_TEXT_FIELD && n.fieldId != 0L) {
                if (stagedFieldIds == null) stagedFieldIds = new AmProtocol.LongLongMap(8);
                stagedFieldIds.put(n.fieldId, -1L);
            } else if (n.kind == AmProtocol.VIEW_LAZY_LIST && n.listId != 0L) {
                if (stagedListIds == null) stagedListIds = new AmProtocol.LongLongMap(8);
                stagedListIds.put(n.listId, -1L);
            }
            ensureStaged();
            stagedNodes.put(nodeId, DELETED_SENTINEL);
            destroyedIds = mark(destroyedIds, nodeId, 8);
            /* Clear per-id Pass 1 evidence so a later OP_CREATE in a FULL_RESET starts clean. */
            if (textOps != null) AlienReconcilerSupport.skipTextOp(textOps.remove(nodeId));
            if (textRevOps != null) AlienReconcilerSupport.skipTextOp(textRevOps.remove(nodeId));
            if (scrollToTargets != null) scrollToTargets.remove(nodeId);
            if (listFrameHChanged != null) listFrameHChanged.remove(nodeId);
            if (listWindowUpdated != null) listWindowUpdated.remove(nodeId);
            if (rebasedLists != null) rebasedLists.remove(nodeId);
            op.reset(AmProtocol.OP_DESTROY); op.a = nodeId;
        }

        /** Keep the original op for Pass 2. Only copy a shadow node when am_and_s_stage requests a write. */
        private void parseProp(int opcode, AlienReconcilerSupport.ParsedOp op) {
            int mode = opcode - AmProtocol.OP_SET_PROP_I32;
            long id = node();
            int prop = small();
            ShadowNode n = nodeRo(id, PROP_OPS[mode]);
            op.reset(opcode);
            op.a = id;
            op.i0 = prop;
            String s = "";
            if (opcode == AmProtocol.OP_SET_PROP_I32) op.i1 = (int) next();
            if (opcode == AmProtocol.OP_SET_PROP_STR) {
                long span = next();
                s = new String(bytes, (int) span, (int) (span >>> 32), StandardCharsets.UTF_8);
                op.aux = s;
            }
            int prior = n.kind == AmProtocol.VIEW_TOGGLE ? (n.checked ? 1 : 0) : n.scrollContentHQ4;
            int nativeState = 0;
            if (prop == AmProtocol.PROP_NATIVE_KIND && n.kind == AmProtocol.VIEW_NATIVE && !n.nativeKind.isEmpty()) {
                nativeState = n.nativeKind.equals(s) ? 1 : 2;
            }
            long plan = stagePlan(mode, profile, n.kind, prop, op.i1, prior, nativeState);
            int flags = (int) (plan >>> 32);
            int v = (int) plan;
            if ((flags & 256) != 0) {
                throw new PatchValidationException(PROP_OPS[mode] + ": " + PROP_ERRORS[v] + (v == 3 ? prop : id));
            }
            if ((flags & 1) == 0) return;
            if (prop == AmProtocol.PROP_FIELD_ID) {
                stageField(n, id, v & 0xFFFFFFFFL);
                return;
            }
            ShadowNode mut = nodeMut(id, PROP_OPS[mode]);
            if (prop == AmProtocol.PROP_TEXT_REV) {
                mut.textRev = v & 0xFFFFFFFFL;
                if (textRevOps == null) textRevOps = new AmProtocol.LongObjMap<>(4);
                AlienReconcilerSupport.skipTextOp(textRevOps.put(id, op));
            } else if (prop == AmProtocol.PROP_TEXT) {
                mut.text = s;
                if (textOps == null) textOps = new AmProtocol.LongObjMap<>(4);
                AlienReconcilerSupport.skipTextOp(textOps.put(id, op));
            } else if (prop == AmProtocol.PROP_SCROLL_CONTENT_H) mut.scrollContentHQ4 = v;
            else if (prop == AmProtocol.PROP_CHECKED) mut.checked = v != 0;
            else if (prop == AmProtocol.PROP_NATIVE_KIND) mut.nativeKind = s;
            else if (prop == AmProtocol.PROP_NAV_TRANSITION) mut.navTransition = v;
            else if (prop == AmProtocol.PROP_IMAGE_FIT) mut.imageFit = v;
            else if (prop == AmProtocol.PROP_IMAGE_ASPECT_Q4) mut.imageAspectQ4 = v;
            else if (prop == AmProtocol.PROP_REFRESHING) mut.refreshing = v != 0;
            else if (prop == AmProtocol.PROP_A11Y_TRAITS) mut.a11yTraits = v;
            else if (prop == AmProtocol.PROP_ENABLED) mut.enabled = v != 0;
            else if (prop == AmProtocol.PROP_ASSET_ID) mut.assetId = s;
            else if (prop == AmProtocol.PROP_IMAGE_URI) mut.imageUri = s;
            else if (prop == AmProtocol.PROP_IMAGE_PLACEHOLDER) mut.imagePlaceholder = s;
            else if (prop == AmProtocol.PROP_A11Y_LABEL) mut.a11yLabel = s;
            else if (prop == AmProtocol.PROP_A11Y_ROLE) mut.a11yRole = s;
            if ((flags & 2) != 0) wave3CheckIds = mark(wave3CheckIds, id, 8);
        }

        private void parseBindEvent(AlienReconcilerSupport.ParsedOp op) {
            long nodeId = node(), handlerId = next();
            int evKind = small();
            ShadowNode node = nodeMut(nodeId, "OP_BIND_EVENT");
            boolean bindOk = isWave3 ? AmProtocol.isWave3EventBindable(node.kind, evKind)
                                     : AmProtocol.isProfileEventBindable(profile, node.kind, evKind);
            if (!bindOk) throw new PatchValidationException("OP_BIND_EVENT: invalid ev_kind " + evKind);
            node.setBinding(evKind, handlerId);
            if (isWave3 && evKind == AmProtocol.EV_REFRESH) wave3CheckIds = mark(wave3CheckIds, nodeId, 8);
            op.reset(AmProtocol.OP_BIND_EVENT); op.a = nodeId; op.b = handlerId; op.i0 = evKind;
        }

        private void parseSetFrame(AlienReconcilerSupport.ParsedOp op) {
            long nodeId = node(), xy = next(), wh = next();
            int xQ4 = (int) xy, yQ4 = (int) (xy >>> 32), wQ4 = (int) wh, hQ4 = (int) (wh >>> 32);
            ShadowNode node = nodeRo(nodeId, "OP_SET_FRAME");
            if (!node.hasFrame || node.xQ4 != xQ4 || node.yQ4 != yQ4 || node.wQ4 != wQ4 || node.hQ4 != hQ4) {
                if (node.kind == AmProtocol.VIEW_LAZY_LIST && node.hasFrame && node.hQ4 != hQ4) {
                    listFrameHChanged = mark(listFrameHChanged, nodeId, 4);
                }
                node = nodeMut(nodeId, "OP_SET_FRAME");
                node.xQ4 = xQ4; node.yQ4 = yQ4; node.wQ4 = wQ4; node.hQ4 = hQ4; node.hasFrame = true;
            }
            op.reset(AmProtocol.OP_SET_FRAME); op.incarnation = node.incarnation;
            op.a = nodeId; op.i0 = xQ4; op.i1 = yQ4; op.i2 = wQ4; op.i3 = hQ4;
        }

        private void parseListWindow(AlienReconcilerSupport.ParsedOp op) {
            /* Window arithmetic, span cap and the logical surface base were derived by am_and_s_ambp. */
            long nodeId = node(), idTotal = next(), firstEnd = next();
            int itemHQ4 = (int) next();
            long contentHQ4 = next(), windowOriginYQ4 = next(), restoreScrollYQ4 = next(), genJump = next();
            long listId = idTotal & 0xFFFFFFFFL, totalItems = idTotal >>> 32;
            long firstIdx = firstEnd & 0xFFFFFFFFL, endIdx = firstEnd >>> 32, logicalBaseYQ4 = next();
            ShadowNode node = nodeMut(nodeId, "OP_LIST_WINDOW");
            long existingOwner = overlayIdOwner(isFullReset, stagedListIds, committedListIdToNode, listId);
            if (node.kind != AmProtocol.VIEW_LAZY_LIST || (node.listId != 0L && node.listId != listId)
                    || (existingOwner > 0L && existingOwner != nodeId)) {
                throw new PatchValidationException("OP_LIST_WINDOW: invalid window on node " + nodeId);
            }
            if (!node.hasWindow || node.logicalBaseYQ4 != logicalBaseYQ4 || node.windowOriginYQ4 != windowOriginYQ4) {
                rebasedLists = mark(rebasedLists, nodeId, 4);
            }
            node.hasWindow = true; node.listId = listId; node.totalItems = totalItems;
            node.firstIdx = firstIdx; node.endIdx = endIdx; node.itemHQ4 = itemHQ4;
            node.contentHQ4 = contentHQ4; node.windowOriginYQ4 = windowOriginYQ4;
            node.restoreScrollYQ4 = restoreScrollYQ4; node.committedScrollYQ4 = restoreScrollYQ4;
            node.logicalBaseYQ4 = logicalBaseYQ4; node.scrollGen = genJump & 0xFFFFFFFFL; node.jumpSeq = genJump >>> 32;
            if (stagedListIds == null) stagedListIds = new AmProtocol.LongLongMap(8);
            stagedListIds.put(listId, nodeId);
            listWindowUpdated = mark(listWindowUpdated, nodeId, 4);
            op.reset(AmProtocol.OP_LIST_WINDOW); op.incarnation = node.incarnation;
            op.a = nodeId; op.b = listId; op.i0 = itemHQ4;
            op.aux = new AlienReconcilerSupport.ListWindowData(totalItems, firstIdx, endIdx, logicalBaseYQ4,
                windowOriginYQ4, node.scrollGen, restoreScrollYQ4, node.jumpSeq);
        }

        private void parseScrollOp(int opcode, AlienReconcilerSupport.ParsedOp op) {
            /* target >= 0 and SCROLL_RESTORE-only-on-FULL_RESET were checked by am_and_s_ambp. */
            long nodeId = node(), targetYQ4 = next(), jumpSeq = next();
            ShadowNode node = nodeMut(nodeId, "OP_SCROLL");
            boolean kindOk = (opcode == AmProtocol.OP_SCROLL_RESTORE)
                ? (node.kind == AmProtocol.VIEW_SCROLL_VIEW)
                : (node.kind == AmProtocol.VIEW_LAZY_LIST || node.kind == AmProtocol.VIEW_SCROLL_VIEW);
            if (!kindOk) throw new PatchValidationException("OP_SCROLL: invalid target/kind");
            node.committedScrollYQ4 = targetYQ4;
            if (opcode == AmProtocol.OP_SCROLL_TO) {
                if (scrollToTargets == null) scrollToTargets = new AmProtocol.LongObjMap<long[]>(4);
                scrollToTargets.put(nodeId, new long[]{targetYQ4, jumpSeq});
            }
            op.reset(opcode); op.incarnation = node.incarnation; op.a = nodeId; op.b = targetYQ4; op.c = jumpSeq;
        }

        /** Walk each index in slot order, ignoring tombstones and ids recreated as another kind. */
        private void validateSet(int kind, AmProtocol.LongSet ids) {
            if (ids == null) return;
            for (int i = 0, cap = ids.capacity(); i < cap; i++) {
                if (!ids.isSlotOccupied(i)) continue;
                long id = ids.keyAt(i);
                ShadowNode n = AlienReconcilerSupport.overlayGet(baseNodes, stagedNodes, id);
                if (n == null || n.kind != kind) continue;
                if (kind == AmProtocol.VIEW_LAZY_LIST) validateWindow(n);
                else if (kind == AmProtocol.VIEW_SCROLL_VIEW) {
                    if (!scrollOk(kind, n.scrollContentHQ4, displayScaleQ4, 0, 0, 0, 0)) {
                        throw new PatchValidationException(
                            "SCROLL_VIEW " + id + " content_h exceeds 4,194,304 px at live scale");
                    }
                } else if (n.nativeKind.isEmpty()) {
                    throw new PatchValidationException("VIEW_NATIVE " + id + " missing required PROP_NATIVE_KIND");
                }
            }
        }

        /** Keep error strings off the success path. */
        private PatchValidationException windowError(long id, String reason) {
            return new PatchValidationException("LAZY_LIST " + id + " " + reason);
        }

        /** Rebase before checking row frames, then report coverage errors before checking the last jump. */
        private void validateWindow(ShadowNode n) {
            long id = n.id;
            if (!n.hasWindow || !n.hasFrame) throw windowError(id, "missing window or frame");
            if (listFrameHChanged != null && listFrameHChanged.contains(id)
                    && (listWindowUpdated == null || !listWindowUpdated.contains(id))) {
                throw windowError(id, "changed frame height without OP_LIST_WINDOW");
            }
            long rows = n.endIdx - n.firstIdx;
            long base = AlienJniBridge.leaf(AlienJniBridge.LEAF_LAZY_CHECK, rows, n.itemHQ4, displayScaleQ4,
                n.windowOriginYQ4, n.contentHQ4, n.hQ4, n.restoreScrollYQ4);
            if (base == -1L) throw windowError(id, "window span exceeds 2,097,152 px");
            if (base >= 0L && base != n.logicalBaseYQ4) {
                n = nodeMut(id, "LAZY_LIST rebase");
                n.logicalBaseYQ4 = base;
                rebasedLists = mark(rebasedLists, id, 4);
            }
            if (n.childrenRaw.size() != (int) rows) throw windowError(id, "child count != window row count");
            for (int k = 0, count = n.childrenRaw.size(); k < count; k++) {
                ShadowNode row = AlienReconcilerSupport.overlayGet(baseNodes, stagedNodes, n.childrenRaw.getLong(k));
                if (row == null || !row.hasFrame || row.yQ4 != k * n.itemHQ4 || row.hQ4 != n.itemHQ4) {
                    throw windowError(id, "row slot " + k + " frame mismatch");
                }
            }
            if (base < 0L) throw windowError(id, "restore_scroll_y_q4 not covered by window");
            long[] st = scrollToTargets == null ? null : scrollToTargets.get(id);
            if (st != null && (listWindowUpdated == null || !listWindowUpdated.contains(id)
                    || !scrollOk(n.kind, n.contentHQ4, n.hQ4, st[0], st[1], n.jumpSeq, n.restoreScrollYQ4))) {
                throw windowError(id, "OP_SCROLL_TO validation mismatch");
            }
        }

        /** Validate committed before created nodes of each kind, after text pairs. */
        void validatePostOps() {
            AlienReconcilerSupport.validateFinalTextPairs(textOps, textRevOps, baseNodes, stagedNodes);
            // An externally edited parentId could surface on a pop. Report replaced roots in slot order.
            for (int i = 0; oldRoots != null && i < oldRoots.capacity(); i++) {
                long id = oldRoots.isSlotOccupied(i) ? oldRoots.keyAt(i) : 0;
                ShadowNode n = AlienReconcilerSupport.overlayGet(baseNodes, stagedNodes, id);
                if (n != null && n.parentId != 0 && id != shadowRoot
                        && (shadowPresentRoots == null || !shadowPresentRoots.contains(id))) {
                    throw new PatchValidationException("Cross-role identity reuse on pre-existing node " + id);
                }
            }
            AmProtocol.LongSet scroll = tracked[AmProtocol.VIEW_SCROLL_VIEW], lazy = tracked[AmProtocol.VIEW_LAZY_LIST];
            if (!isFullReset && !scroll.isEmpty()) validateSet(AmProtocol.VIEW_SCROLL_VIEW, scroll);
            validateSet(AmProtocol.VIEW_SCROLL_VIEW, createdScrollViewIds);
            if (!isFullReset && !lazy.isEmpty()) validateSet(AmProtocol.VIEW_LAZY_LIST, lazy);
            validateSet(AmProtocol.VIEW_LAZY_LIST, createdLazyListIds);
            validateSet(AmProtocol.VIEW_NATIVE, createdNativeIds);
            if (isWave3 && wave3CheckIds != null && !wave3CheckIds.isEmpty()) {
                AlienReconcilerSupport.validateWave3CandidateNodes(wave3CheckIds, baseNodes, stagedNodes, shadowPresent);
            }
        }
    }

    /** Pass 1 validation over bytes[0..length) (zero-copy scratch buffer overload). */
    public ValidatedPatch validatePatch(byte[] bytes, int length, int displayScaleQ4) {
        long[] tape = decodeWire(bytes, length, displayScaleQ4);
        PatchHeader hdr = new PatchHeader((int) tape[0], tape[1], tape[2], (int) tape[3]);
        PatchCtx ctx = new PatchCtx(bytes, tape, hdr, displayScaleQ4);
        final boolean usePool = !scratchInUse && hdr.opCount > 0 && hdr.opCount <= OP_POOL_MAX_RETAIN;
        AlienReconcilerSupport.ParsedOp[] ops = acquireOpArray(usePool, hdr.opCount);
        try {
            for (int i = 0; i < hdr.opCount; i++) ctx.parseOp(ops[i]);
            ctx.validatePostOps();
            return new ValidatedPatch(this, hdr, ops, hdr.opCount, ctx);
        } catch (RuntimeException ex) {
            if (usePool) releaseAllScratch();
            throw ex;
        }
    }

    /** Pass 2: Apply a Pass-1-validated patch to the backend and publish shadow state. */
    public void applyValidated(ValidatedPatch patch, AlienViewBackend backend) {
        if (applying || patch == null || patch.owner != this || patch.baseRevision != shadowRevision) {
            throw new PatchValidationException("Stale, foreign, or reentrant validated patch");
        }
        applying = true;
        /* Invalidate any stale ValidatedPatch handles before Pass 2 runs (even if backend throws mid-apply). */
        shadowRevision++;
        try {
            applyOps(patch, backend);
            publishCommitted(patch);
        } finally {
            applying = false;
            releaseAllScratch();
        }
    }

    /* 6-step Pass-2 order: clearAll -> structure/props -> non-lazy frames -> listWindow/scroll -> lazy-row frames/rebase -> presentStack then deferred destroys. */
    private void applyOps(ValidatedPatch patch, AlienViewBackend backend) {
        if (patch.header.isFullReset()) backend.clearAll();
        pass2FrameOps.clear();
        pass2ScrollOps.clear();
        pass2LazyRowFrameOps.clear();
        pass2DeferredDestroys.clear();
        boolean batchOpen = true;
        Throwable primaryFailure = null;
        backend.beginApplyBatch();
        try {
            AlienReconcilerSupport.ParsedOp deferredPresent = applyStructureAndPropOps(patch, backend);
            applyDeferredFramesAndScrolls(patch, backend);
            batchOpen = false;
            backend.endApplyBatch();
            applyDeferredPresentAndDestroys(patch, backend, deferredPresent);
        } catch (RuntimeException | Error ex) {
            primaryFailure = ex;
            throw ex;
        } finally {
            if (batchOpen) {
                try { backend.endApplyBatch(); }
                catch (RuntimeException | Error cleanup) {
                    if (primaryFailure != null) primaryFailure.addSuppressed(cleanup);
                    else throw cleanup;
                }
            }
            pass2FrameOps.clear();
            pass2ScrollOps.clear();
            pass2LazyRowFrameOps.clear();
            pass2DeferredDestroys.clear();
        }
    }

    private AlienReconcilerSupport.ParsedOp applyStructureAndPropOps(ValidatedPatch patch, AlienViewBackend backend) {
        long viewEpoch = patch.header.viewEpoch;
        AlienReconcilerSupport.ParsedOp deferredPresent = null;
        AlienReconcilerSupport.ParsedOp[] opsArr = patch.ops;
        for (int i = 0, n = patch.opCount; i < n; i++) {
            AlienReconcilerSupport.ParsedOp op = opsArr[i];
            if (op.skip) continue;
            switch (op.opcode) {
                case AmProtocol.OP_CREATE:        backend.createView(op.a, op.i0); break;
                case AmProtocol.OP_SET_ROOT:      backend.setRoot(op.a); break;
                case AmProtocol.OP_PRESENT_STACK: deferredPresent = op; break;
                case AmProtocol.OP_REMOVE_CHILD:  backend.removeChild(op.a, op.b); break;
                case AmProtocol.OP_DESTROY:
                    /* Defer destroying popped presentation roots until after presentStack detaches them. */
                    if (!patch.header.isFullReset() && committedPresentRoots.contains(op.a) && patch.getFinalNode(op.a) == null) {
                        pass2DeferredDestroys.add(op);
                    } else {
                        backend.destroyView(op.a);
                    }
                    break;
                case AmProtocol.OP_MOVE_CHILD:    backend.moveChild(op.a, op.b, op.i0); break;
                case AmProtocol.OP_INSERT_CHILD:  backend.insertChild(op.a, op.b, op.i0); break;
                case AmProtocol.OP_SET_PROP_I32:  backend.setPropInt(op.a, op.i0, op.i1); break;
                case AmProtocol.OP_SET_PROP_STR:  backend.setPropString(op.a, op.i0, (String) op.aux); break;
                case AmProtocol.OP_UNSET_PROP:    backend.unsetProp(op.a, op.i0); break;
                case AmProtocol.OP_BIND_EVENT:    backend.bindEvent(op.a, op.i0, op.b, viewEpoch); break;
                case AmProtocol.OP_SET_FRAME:     pass2FrameOps.add(op); break;
                case AmProtocol.OP_LIST_WINDOW:
                case AmProtocol.OP_SCROLL_TO:
                case AmProtocol.OP_SCROLL_RESTORE: pass2ScrollOps.add(op); break;
                default: throw new IllegalStateException("Unexpected opcode in Pass 2: " + op.opcode);
            }
        }
        return deferredPresent;
    }

    private void applyDeferredFramesAndScrolls(ValidatedPatch patch, AlienViewBackend backend) {
        for (int i = 0, n = pass2FrameOps.size(); i < n; i++) {
            AlienReconcilerSupport.ParsedOp op = pass2FrameOps.get(i);
            ShadowNode node = patch.getFinalNode(op.a);
            if (node == null || node.incarnation != op.incarnation) continue;
            ShadowNode parent = (node.parentId != 0L) ? patch.getFinalNode(node.parentId) : null;
            if (parent != null && parent.kind == AmProtocol.VIEW_LAZY_LIST) pass2LazyRowFrameOps.add(op);
            else backend.setFrame(op.a, op.i0, op.i1, op.i2, op.i3);
        }
        for (int i = 0, n = pass2ScrollOps.size(); i < n; i++) {
            AlienReconcilerSupport.ParsedOp op = pass2ScrollOps.get(i);
            ShadowNode target = patch.getFinalNode(op.a);
            if (target == null || target.incarnation != op.incarnation) continue;
            if (op.opcode == AmProtocol.OP_LIST_WINDOW) {
                if (target.kind != AmProtocol.VIEW_LAZY_LIST) continue;
                AlienReconcilerSupport.ListWindowData lw = (AlienReconcilerSupport.ListWindowData) op.aux;
                backend.setListWindow(op.a, op.b, lw.totalItems, op.i0, lw.firstIdx, lw.endIdx,
                    lw.logicalBaseYQ4, lw.windowOriginYQ4, lw.restoreScrollYQ4, lw.scrollGen, lw.jumpSeq);
            } else if (target.kind == AmProtocol.VIEW_LAZY_LIST || target.kind == AmProtocol.VIEW_SCROLL_VIEW) {
                if (op.opcode == AmProtocol.OP_SCROLL_TO) backend.scrollTo(op.a, op.b, op.c);
                else backend.scrollRestore(op.a, op.b, op.c);
            }
        }
        for (int i = 0, n = pass2LazyRowFrameOps.size(); i < n; i++) {
            AlienReconcilerSupport.ParsedOp op = pass2LazyRowFrameOps.get(i);
            ShadowNode node = patch.getFinalNode(op.a);
            if (node == null || node.incarnation != op.incarnation) continue;
            ShadowNode parent = (node.parentId != 0L) ? patch.getFinalNode(node.parentId) : null;
            if (parent != null && parent.kind == AmProtocol.VIEW_LAZY_LIST) {
                if (patch.rebasedLists != null && patch.rebasedLists.contains(parent.id)) continue;
                backend.setFrame(op.a, op.i0, (int) (parent.windowOriginYQ4 - parent.logicalBaseYQ4 + op.i1), op.i2, op.i3);
            } else {
                backend.setFrame(op.a, op.i0, op.i1, op.i2, op.i3);
            }
        }
        if (patch.rebasedLists != null && !patch.rebasedLists.isEmpty()) {
            for (int r = 0, rCap = patch.rebasedLists.capacity(); r < rCap; r++) {
                if (!patch.rebasedLists.isSlotOccupied(r)) continue;
                ShadowNode listNode = patch.getFinalNode(patch.rebasedLists.keyAt(r));
                if (listNode == null || listNode.kind != AmProtocol.VIEW_LAZY_LIST) continue;
                long baseDelta = listNode.windowOriginYQ4 - listNode.logicalBaseYQ4;
                for (int ci = 0, cc = listNode.childrenRaw.size(); ci < cc; ci++) {
                    long childId = listNode.childrenRaw.getLong(ci);
                    ShadowNode child = patch.getFinalNode(childId);
                    if (child != null && child.hasFrame) {
                        backend.setFrame(childId, child.xQ4, (int) (baseDelta + child.yQ4), child.wQ4, child.hQ4);
                    }
                }
            }
        }
    }

    private void applyDeferredPresentAndDestroys(ValidatedPatch patch, AlienViewBackend backend,
                                                 AlienReconcilerSupport.ParsedOp deferredPresent) {
        if (deferredPresent != null) {
            AlienViewBackend.PresentationEntry[] entries = (AlienViewBackend.PresentationEntry[]) deferredPresent.aux;
            if (profile == AmProtocol.PROFILE_WAVE3_V1 || profile == AmProtocol.PROFILE_UI_V1) {
                int enteringTrans = 0, departingTrans = 0;
                int oldLen = committedPresentStack.size(), newLen = patch.nextPresentStack.size();
                if (newLen == oldLen + 1) {
                    ShadowNode en = patch.getFinalNode(patch.nextPresentStack.get(oldLen).rootNodeId);
                    if (en != null) enteringTrans = en.navTransition;
                } else if (oldLen == newLen + 1) {
                    ShadowNode dep = committedNodes.get(committedPresentStack.get(newLen).rootNodeId);
                    if (dep != null) departingTrans = dep.navTransition;
                }
                backend.presentStackWithTransition(entries, AlienNavTransition.classify(
                    committedPresentStack, patch.nextPresentStack, patch.header.isFullReset(), false,
                    patch.nextRootId, enteringTrans, departingTrans));
            } else {
                backend.presentStackEntries(entries);
            }
        }
        for (int i = 0, n = pass2DeferredDestroys.size(); i < n; i++) {
            backend.destroyView(pass2DeferredDestroys.get(i).a);
        }
    }

    private void publishCommitted(ValidatedPatch patch) {
        AmProtocol.LongObjMap<ShadowNode> staged = patch.stagedNodes;
        if (patch.header.isFullReset()) {
            clearCommittedNodes();
        } else if (staged != null) {
            /* Apply deletion tombstones before live writes so fieldId/listId index transfers never clobber new owners. */
            for (int i = 0, cap = staged.capacity(); i < cap; i++) {
                if (!staged.isSlotOccupied(i) || staged.valueAt(i) != DELETED_SENTINEL) continue;
                ShadowNode prev = committedNodes.remove(staged.keyAt(i));
                if (prev != null) updateCommittedIndex(prev, false);
            }
        }
        if (staged != null) {
            for (int i = 0, cap = staged.capacity(); i < cap; i++) {
                if (!staged.isSlotOccupied(i)) continue;
                ShadowNode n = staged.valueAt(i);
                if (n == DELETED_SENTINEL) continue;
                committedNodes.put(n.id, n);
                updateCommittedIndex(n, true);
            }
        }
        committedRootId = patch.nextRootId;
        if (patch.presentChanged) {
            committedPresentStack = patch.nextPresentStack;
            committedPresentRoots.clear();
            if (patch.nextPresentRoots != null) {
                for (int i = 0, cap = patch.nextPresentRoots.capacity(); i < cap; i++) {
                    if (patch.nextPresentRoots.isSlotOccupied(i)) committedPresentRoots.add(patch.nextPresentRoots.keyAt(i));
                }
            }
        }
        committedViewEpoch = patch.header.viewEpoch;
        committedFrameSeq = patch.header.frameSeq;
        nextIncarnation = patch.nextIncarnation;
    }

    /** Clear the shadow and all its secondary indexes together on reset. */
    private void clearCommittedNodes() {
        committedNodes.clear();
        committedFieldIdToNode.clear();
        committedListIdToNode.clear();
        for (int kind : TRACKED_KINDS) tracked[kind].clear();
    }

    private void updateCommittedIndex(ShadowNode n, boolean add) {
        AmProtocol.LongSet ids = tracked[n.kind];
        if (ids == null) return;
        if (add) ids.add(n.id);
        else ids.remove(n.id);
        boolean lazy = n.kind == AmProtocol.VIEW_LAZY_LIST;
        long key = lazy ? n.listId : (n.kind == AmProtocol.VIEW_TEXT_FIELD) ? n.fieldId : 0L;
        if (key == 0L) return;
        AmProtocol.LongLongMap owners = lazy ? committedListIdToNode : committedFieldIdToNode;
        if (add) owners.put(key, n.id);
        else if (owners.getOrDefault(key, 0L) == n.id) owners.remove(key);
    }

    private static long overlayIdOwner(boolean isFullReset, AmProtocol.LongLongMap staged,
                                       AmProtocol.LongLongMap committed, long id) {
        if (staged != null && staged.containsKey(id)) return staged.getOrDefault(id, -1L);
        return isFullReset ? -1L : committed.getOrDefault(id, -1L);
    }
}
