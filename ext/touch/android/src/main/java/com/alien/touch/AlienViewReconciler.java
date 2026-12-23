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

    private static final int ROLE_NONE = 0, ROLE_MAIN_ROOT = 1, ROLE_CHILD = 2, ROLE_PRES_ROOT = 3;
    private static final String[] W3_OPS = {"OP_SET_PROP_I32", "OP_SET_PROP_STR", "OP_UNSET_PROP"};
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
        AmProtocol.LongSet roleCheckIds, listWindowUpdated, listFrameHChanged, rebasedLists, destroyedIds, wave3CheckIds;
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
            return AlienReconcilerSupport.requireOverlayNodeMut(baseNodes, stagedNodes, id, ctx);
        }

        ShadowNode nodeRo(long id, String ctx) {
            return AlienReconcilerSupport.requireOverlayNode(baseNodes, stagedNodes, id, ctx);
        }

        void markRole(long id) {
            if (roleCheckIds == null) roleCheckIds = new AmProtocol.LongSet(8);
            roleCheckIds.add(id);
        }

        void markWave3(long id) {
            if (wave3CheckIds == null) wave3CheckIds = new AmProtocol.LongSet(8);
            wave3CheckIds.add(id);
        }

        /** Stage a Wave 3 SET_PROP_I32 (mode 0, value val) / SET_PROP_STR (1, s) / UNSET_PROP (2) of propId; the prop
         *  set, per-kind gate and unset defaults come from am_and_s_w3_prop. */
        void stageWave3(ShadowNode node, long nodeId, int propId, int val, String s, int mode) {
            long r = AlienJniBridge.leaf(AlienJniBridge.LEAF_W3_PROP, mode, propId, node.kind, val, 0L, 0L, 0L);
            if (r == 0L) return;
            if ((r >> 40) != 0L) {
                throw new PatchValidationException(W3_OPS[mode] + ": Wave 3 " + ((r & 3L) == 1L
                    ? "IMAGE prop on non-IMAGE" : "PROP_REFRESHING on non-scroll") + " node " + nodeId);
            }
            ShadowNode mut = nodeMut(nodeId, W3_OPS[mode]);
            int v = (int) r;
            String sv = (s != null) ? s : "";
            switch (propId) {
                case AmProtocol.PROP_IMAGE_FIT:         mut.imageFit = v; break;
                case AmProtocol.PROP_IMAGE_ASPECT_Q4:   mut.imageAspectQ4 = v; break;
                case AmProtocol.PROP_REFRESHING:        mut.refreshing = (v != 0); break;
                case AmProtocol.PROP_NAV_TRANSITION:    mut.navTransition = v; break;
                case AmProtocol.PROP_A11Y_TRAITS:       mut.a11yTraits = v; break;
                case AmProtocol.PROP_ENABLED:           mut.enabled = (v != 0); break;
                case AmProtocol.PROP_ASSET_ID:          mut.assetId = sv; break;
                case AmProtocol.PROP_IMAGE_URI:         mut.imageUri = sv; break;
                case AmProtocol.PROP_IMAGE_PLACEHOLDER: mut.imagePlaceholder = sv; break;
                case AmProtocol.PROP_A11Y_LABEL:        mut.a11yLabel = sv; break;
                case AmProtocol.PROP_A11Y_ROLE:         mut.a11yRole = sv; break;
                default: break;
            }
            markWave3(nodeId);
        }

        long next()   { return tape[tp++]; }
        long node()   { return w0 >>> 32; }
        int small()   { return (int) ((w0 >>> 8) & 0xFFFFFFL); }

        void parseOp(AlienReconcilerSupport.ParsedOp op) {
            w0 = next();
            int opcode = (int) (w0 & 0xFFL);
            switch (opcode) {
                case AmProtocol.OP_CREATE:         parseCreate(op); break;
                case AmProtocol.OP_SET_ROOT:       parseSetRoot(op); break;
                case AmProtocol.OP_PRESENT_STACK:  parsePresentStack(op); break;
                case AmProtocol.OP_REMOVE_CHILD:
                case AmProtocol.OP_DESTROY:
                case AmProtocol.OP_MOVE_CHILD:
                case AmProtocol.OP_INSERT_CHILD:   parseTreeOp(opcode, op); break;
                case AmProtocol.OP_SET_PROP_I32:   parsePropI32(op); break;
                case AmProtocol.OP_SET_PROP_STR:   parsePropStr(op); break;
                case AmProtocol.OP_UNSET_PROP:     parseUnsetProp(op); break;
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
                if (createdLazyListIds == null) createdLazyListIds = new AmProtocol.LongSet(4);
                createdLazyListIds.add(nodeId);
            } else if (kind == AmProtocol.VIEW_SCROLL_VIEW) {
                if (createdScrollViewIds == null) createdScrollViewIds = new AmProtocol.LongSet(4);
                createdScrollViewIds.add(nodeId);
            } else if (kind == AmProtocol.VIEW_NATIVE) {
                if (createdNativeIds == null) createdNativeIds = new AmProtocol.LongSet(4);
                createdNativeIds.add(nodeId);
            }
            op.reset(AmProtocol.OP_CREATE); op.incarnation = inc; op.a = nodeId; op.i0 = kind;
        }

        private void parseSetRoot(AlienReconcilerSupport.ParsedOp op) {
            long nodeId = node();
            if (shadowRoot != 0L && baseNodes != null && baseNodes.containsKey(shadowRoot)) markRole(shadowRoot);
            if (nodeId != 0L) {
                ShadowNode n = nodeRo(nodeId, "OP_SET_ROOT");
                int prevRole = initialRoleOf(isFullReset, nodeId);
                if ((prevRole >= 0 && prevRole != ROLE_MAIN_ROOT) || n.parentId != 0L
                        || (shadowPresentRoots != null && shadowPresentRoots.contains(nodeId))) {
                    throw new PatchValidationException("OP_SET_ROOT: invalid root node " + nodeId);
                }
                if (prevRole >= 0) markRole(nodeId);
            }
            shadowRoot = nodeId;
            op.reset(AmProtocol.OP_SET_ROOT); op.a = nodeId;
        }

        private void parsePresentStack(AlienReconcilerSupport.ParsedOp op) {
            int depth = small(), p = (int) node();
            if (baseNodes != null && shadowPresentRoots != null && !shadowPresentRoots.isEmpty()) {
                for (int pi = 0, pCap = shadowPresentRoots.capacity(); pi < pCap; pi++) {
                    if (!shadowPresentRoots.isSlotOccupied(pi)) continue;
                    long oldRoot = shadowPresentRoots.keyAt(pi);
                    if (baseNodes.containsKey(oldRoot)) markRole(oldRoot);
                    if (isWave3) markWave3(oldRoot);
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
                int prevRole = initialRoleOf(isFullReset, rootNodeId);
                if ((prevRole >= 0 && prevRole != ROLE_PRES_ROOT) || rootNode.parentId != 0L
                        || rootNodeId == shadowRoot || !seenRoots.add(rootNodeId) || !seenScreens.add(screenId)) {
                    throw new PatchValidationException("OP_PRESENT_STACK: invalid presentation root " + rootNodeId);
                }
                if (prevRole >= 0) markRole(rootNodeId);
                entries[k] = new AlienViewBackend.PresentationEntry(screenId, rootNodeId, presKind, title);
            }
            shadowPresent = (depth == 0) ? Collections.<AlienViewBackend.PresentationEntry>emptyList()
                : new ArrayList<AlienViewBackend.PresentationEntry>(Arrays.asList(entries));
            shadowPresentRoots = seenRoots;
            presentChanged = true;
            op.reset(AmProtocol.OP_PRESENT_STACK); op.aux = entries;
        }

        private void parseTreeOp(int opcode, AlienReconcilerSupport.ParsedOp op) {
            long parentId = node(), w1 = (opcode == AmProtocol.OP_DESTROY) ? 0L : next();
            long childId = w1 & 0xFFFFFFFFL, idxL = w1 >>> 32;
            if (opcode == AmProtocol.OP_REMOVE_CHILD) {
                ShadowNode parent = nodeMut(parentId, "OP_REMOVE_CHILD parent");
                ShadowNode child = nodeMut(childId, "OP_REMOVE_CHILD child");
                if (child.parentId != parentId || parent.childrenRaw == null || !parent.childrenRaw.removeLong(childId)) {
                    throw new PatchValidationException("OP_REMOVE_CHILD: child not attached to parent");
                }
                child.parentId = 0L;
                if (baseNodes != null && baseNodes.containsKey(childId)) markRole(childId);
                op.reset(opcode); op.a = parentId; op.b = childId;
            } else if (opcode == AmProtocol.OP_DESTROY) {
                parseDestroy(parentId, op);
            } else if (opcode == AmProtocol.OP_MOVE_CHILD) {
                ShadowNode parent = nodeMut(parentId, "OP_MOVE_CHILD parent");
                ShadowNode child = nodeRo(childId, "OP_MOVE_CHILD child");
                if (child.parentId != parentId || parent.childrenRaw == null || !parent.childrenRaw.removeLong(childId)
                        || idxL > parent.childrenRaw.size()) {
                    throw new PatchValidationException("OP_MOVE_CHILD: invalid move");
                }
                parent.childrenRaw.addLongAt((int) idxL, childId);
                op.reset(opcode); op.a = parentId; op.b = childId; op.i0 = (int) idxL;
            } else {
                ShadowNode parent = nodeMut(parentId, "OP_INSERT_CHILD parent");
                ShadowNode child = nodeMut(childId, "OP_INSERT_CHILD child");
                int prevRole = initialRoleOf(isFullReset, childId);
                if ((prevRole >= 0 && prevRole != ROLE_CHILD) || !AmProtocol.isContainerKind(parent.kind)
                        || child.parentId != 0L || childId == shadowRoot
                        || (shadowPresentRoots != null && shadowPresentRoots.contains(childId))
                        || idxL > parent.children.size() || parent.children.size() >= AmProtocol.AM_MAX_CHILDREN) {
                    throw new PatchValidationException("OP_INSERT_CHILD: invalid insert");
                }
                AlienReconcilerSupport.insertChildCheckDepthAndPropagate(baseNodes, stagedNodes, parentId, childId,
                    (int) idxL, parent, child);
                if (prevRole >= 0) markRole(childId);
                op.reset(opcode); op.a = parentId; op.b = childId; op.i0 = (int) idxL;
            }
        }

        private void parseDestroy(long nodeId, AlienReconcilerSupport.ParsedOp op) {
            ShadowNode n = nodeRo(nodeId, "OP_DESTROY");
            if (n.parentId != 0L || !n.children.isEmpty() || nodeId == shadowRoot
                    || (shadowPresentRoots != null && shadowPresentRoots.contains(nodeId))) {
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
            if (destroyedIds == null) destroyedIds = new AmProtocol.LongSet(8);
            destroyedIds.add(nodeId);
            /* Clear per-id Pass 1 evidence so a later OP_CREATE in a FULL_RESET starts clean. */
            if (textOps != null) AlienReconcilerSupport.skipTextOp(textOps.remove(nodeId));
            if (textRevOps != null) AlienReconcilerSupport.skipTextOp(textRevOps.remove(nodeId));
            if (scrollToTargets != null) scrollToTargets.remove(nodeId);
            if (listFrameHChanged != null) listFrameHChanged.remove(nodeId);
            if (listWindowUpdated != null) listWindowUpdated.remove(nodeId);
            if (rebasedLists != null) rebasedLists.remove(nodeId);
            op.reset(AmProtocol.OP_DESTROY); op.a = nodeId;
        }

        private void parsePropI32(AlienReconcilerSupport.ParsedOp op) {
            long nodeId = node();
            int propId = small(), val = (int) next();
            ShadowNode node = nodeRo(nodeId, "OP_SET_PROP_I32");
            if (node.kind == AmProtocol.VIEW_TEXT_FIELD) {
                if (propId == AmProtocol.PROP_FIELD_ID) {
                    long fid = val & 0xFFFFFFFFL;
                    long owner = overlayIdOwner(isFullReset, stagedFieldIds, committedFieldIdToNode, fid);
                    if (fid == 0L || (node.fieldId != 0L && node.fieldId != fid) || (owner > 0L && owner != nodeId)) {
                        throw new PatchValidationException("OP_SET_PROP_I32: invalid TEXT_FIELD field_id " + fid);
                    }
                    if (node.fieldId != fid) nodeMut(nodeId, "OP_SET_PROP_I32").fieldId = fid;
                    if (stagedFieldIds == null) stagedFieldIds = new AmProtocol.LongLongMap(8);
                    stagedFieldIds.put(fid, nodeId);
                } else if (propId == AmProtocol.PROP_TEXT_REV) {
                    nodeMut(nodeId, "OP_SET_PROP_I32").textRev = val & 0xFFFFFFFFL;
                }
            } else if (node.kind == AmProtocol.VIEW_SCROLL_VIEW && propId == AmProtocol.PROP_SCROLL_CONTENT_H) {
                if (node.scrollContentHQ4 != val) nodeMut(nodeId, "OP_SET_PROP_I32").scrollContentHQ4 = val;
            } else if (node.kind == AmProtocol.VIEW_TOGGLE && propId == AmProtocol.PROP_CHECKED) {
                if (node.checked != (val != 0)) nodeMut(nodeId, "OP_SET_PROP_I32").checked = (val != 0);
            }
            if (propId == AmProtocol.PROP_NAV_TRANSITION && (isWave3 || profile == AmProtocol.PROFILE_UI_V1)) {
                nodeMut(nodeId, "OP_SET_PROP_I32").navTransition = val;
            }
            if (isWave3) stageWave3(node, nodeId, propId, val, null, 0);
            op.reset(AmProtocol.OP_SET_PROP_I32); op.a = nodeId; op.i0 = propId; op.i1 = val;
            if (node.kind == AmProtocol.VIEW_TEXT_FIELD && propId == AmProtocol.PROP_TEXT_REV) {
                if (textRevOps == null) textRevOps = new AmProtocol.LongObjMap<AlienReconcilerSupport.ParsedOp>(4);
                AlienReconcilerSupport.skipTextOp(textRevOps.put(nodeId, op));
            }
        }

        private void parsePropStr(AlienReconcilerSupport.ParsedOp op) {
            long nodeId = node(), w1 = next();
            int propId = small();
            ShadowNode node = nodeRo(nodeId, "OP_SET_PROP_STR");
            String decoded = new String(bytes, (int) (w1 & 0xFFFFFFFFL), (int) (w1 >>> 32), StandardCharsets.UTF_8);
            op.reset(AmProtocol.OP_SET_PROP_STR); op.a = nodeId; op.i0 = propId; op.aux = decoded;
            if (propId == AmProtocol.PROP_NATIVE_KIND || propId == AmProtocol.PROP_NATIVE_CONFIG) {
                stagedNodes = AlienReconcilerSupport.validateAndStageNativeStrProp(baseNodes, stagedNodes, opCount,
                    node, nodeId, propId, decoded);
            }
            if (node.kind == AmProtocol.VIEW_TEXT_FIELD && propId == AmProtocol.PROP_TEXT) {
                if (textOps == null) textOps = new AmProtocol.LongObjMap<AlienReconcilerSupport.ParsedOp>(4);
                AlienReconcilerSupport.skipTextOp(textOps.put(nodeId, op));
                nodeMut(nodeId, "OP_SET_PROP_STR").text = decoded;
            }
            if (isWave3) stageWave3(node, nodeId, propId, 0, decoded, 1);
        }

        private void parseUnsetProp(AlienReconcilerSupport.ParsedOp op) {
            long nodeId = node();
            int propId = small();
            ShadowNode node = nodeRo(nodeId, "OP_UNSET_PROP");
            if (node.kind == AmProtocol.VIEW_TEXT_FIELD && (propId == AmProtocol.PROP_TEXT
                    || propId == AmProtocol.PROP_TEXT_REV || propId == AmProtocol.PROP_FIELD_ID)) {
                throw new PatchValidationException("OP_UNSET_PROP: unsupported/forbidden prop_id " + propId);
            }
            if (node.kind == AmProtocol.VIEW_SCROLL_VIEW && propId == AmProtocol.PROP_SCROLL_CONTENT_H && node.scrollContentHQ4 != 0) {
                nodeMut(nodeId, "OP_UNSET_PROP").scrollContentHQ4 = 0;
            } else if (node.kind == AmProtocol.VIEW_TOGGLE && propId == AmProtocol.PROP_CHECKED && node.checked) {
                nodeMut(nodeId, "OP_UNSET_PROP").checked = false;
            }
            if (propId == AmProtocol.PROP_NAV_TRANSITION && (isWave3 || profile == AmProtocol.PROFILE_UI_V1)) {
                nodeMut(nodeId, "OP_UNSET_PROP").navTransition = 0;
            }
            if (isWave3) stageWave3(node, nodeId, propId, 0, null, 2);
            op.reset(AmProtocol.OP_UNSET_PROP); op.a = nodeId; op.i0 = propId;
        }

        private void parseBindEvent(AlienReconcilerSupport.ParsedOp op) {
            long nodeId = node(), handlerId = next();
            int evKind = small();
            ShadowNode node = nodeMut(nodeId, "OP_BIND_EVENT");
            boolean bindOk = isWave3 ? AmProtocol.isWave3EventBindable(node.kind, evKind)
                                     : AmProtocol.isProfileEventBindable(profile, node.kind, evKind);
            if (!bindOk) throw new PatchValidationException("OP_BIND_EVENT: invalid ev_kind " + evKind);
            node.setBinding(evKind, handlerId);
            if (isWave3 && evKind == AmProtocol.EV_REFRESH) markWave3(nodeId);
            op.reset(AmProtocol.OP_BIND_EVENT); op.a = nodeId; op.b = handlerId; op.i0 = evKind;
        }

        private void parseSetFrame(AlienReconcilerSupport.ParsedOp op) {
            long nodeId = node(), xy = next(), wh = next();
            int xQ4 = (int) xy, yQ4 = (int) (xy >>> 32), wQ4 = (int) wh, hQ4 = (int) (wh >>> 32);
            ShadowNode node = nodeRo(nodeId, "OP_SET_FRAME");
            if (!node.hasFrame || node.xQ4 != xQ4 || node.yQ4 != yQ4 || node.wQ4 != wQ4 || node.hQ4 != hQ4) {
                if (node.kind == AmProtocol.VIEW_LAZY_LIST && node.hasFrame && node.hQ4 != hQ4) {
                    if (listFrameHChanged == null) listFrameHChanged = new AmProtocol.LongSet(4);
                    listFrameHChanged.add(nodeId);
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
                if (rebasedLists == null) rebasedLists = new AmProtocol.LongSet(4);
                rebasedLists.add(nodeId);
            }
            node.hasWindow = true; node.listId = listId; node.totalItems = totalItems;
            node.firstIdx = firstIdx; node.endIdx = endIdx; node.itemHQ4 = itemHQ4;
            node.contentHQ4 = contentHQ4; node.windowOriginYQ4 = windowOriginYQ4;
            node.restoreScrollYQ4 = restoreScrollYQ4; node.committedScrollYQ4 = restoreScrollYQ4;
            node.logicalBaseYQ4 = logicalBaseYQ4; node.scrollGen = genJump & 0xFFFFFFFFL; node.jumpSeq = genJump >>> 32;
            if (stagedListIds == null) stagedListIds = new AmProtocol.LongLongMap(8);
            stagedListIds.put(listId, nodeId);
            if (listWindowUpdated == null) listWindowUpdated = new AmProtocol.LongSet(4);
            listWindowUpdated.add(nodeId);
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
            if (kind == AmProtocol.VIEW_LAZY_LIST && stagedNodes == null) stagedNodes = new AmProtocol.LongObjMap<>(4);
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
                if (rebasedLists == null) rebasedLists = new AmProtocol.LongSet(4);
                rebasedLists.add(id);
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
            if (st != null) {
                boolean match = scrollOk(n.kind, n.contentHQ4, n.hQ4, st[0], st[1], n.jumpSeq, n.restoreScrollYQ4);
                if (listWindowUpdated == null || !listWindowUpdated.contains(id) || !match) {
                    throw windowError(id, "OP_SCROLL_TO validation mismatch");
                }
            }
        }

        /** Validate committed before created nodes of each kind, after text pairs and role checks. */
        void validatePostOps() {
            AlienReconcilerSupport.validateFinalTextPairs(textOps, textRevOps, baseNodes, stagedNodes);
            /* Role immutability: pre-existing nodes cannot change role across main root, presentation root, and child. */
            if (roleCheckIds != null) {
                for (int i = 0, rCap = roleCheckIds.capacity(); i < rCap; i++) {
                    if (!roleCheckIds.isSlotOccupied(i)) continue;
                    long id = roleCheckIds.keyAt(i);
                    ShadowNode node = AlienReconcilerSupport.overlayGet(baseNodes, stagedNodes, id);
                    int prevRole = (node != null) ? initialRoleOf(isFullReset, id) : -1;
                    if (prevRole < 0) continue;
                    int finalRole = (id == shadowRoot) ? ROLE_MAIN_ROOT
                        : (shadowPresentRoots != null && shadowPresentRoots.contains(id)) ? ROLE_PRES_ROOT
                        : (node.parentId != 0L) ? ROLE_CHILD : ROLE_NONE;
                    if (finalRole != ROLE_NONE && finalRole != prevRole) {
                        throw new PatchValidationException("Cross-role identity reuse on pre-existing node " + id);
                    }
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

    private int initialRoleOf(boolean isFullReset, long nodeId) {
        if (isFullReset) return -1;
        ShadowNode orig = committedNodes.get(nodeId);
        if (orig == null) return -1;
        if (nodeId == committedRootId) return ROLE_MAIN_ROOT;
        if (committedPresentRoots.contains(nodeId)) return ROLE_PRES_ROOT;
        return (orig.parentId != 0L) ? ROLE_CHILD : ROLE_NONE;
    }

    private static long overlayIdOwner(boolean isFullReset, AmProtocol.LongLongMap staged,
                                       AmProtocol.LongLongMap committed, long id) {
        if (staged != null && staged.containsKey(id)) return staged.getOrDefault(id, -1L);
        return isFullReset ? -1L : committed.getOrDefault(id, -1L);
    }
}
