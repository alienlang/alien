package com.alien.touch;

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
    private final AmProtocol.LongSet committedLazyListIds = new AmProtocol.LongSet(8);
    private final AmProtocol.LongSet committedScrollViewIds = new AmProtocol.LongSet(8);
    private final AmProtocol.LongSet committedTextFieldIds = new AmProtocol.LongSet(8);
    private final AmProtocol.LongSet committedToggleIds = new AmProtocol.LongSet(8);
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
    }

    public int getProfile()                                           { return profile; }
    public long getCommittedRootId()                                  { return committedRootId; }
    public long getCommittedViewEpoch()                               { return committedViewEpoch; }
    public long getCommittedFrameSeq()                                { return committedFrameSeq; }
    public int getCommittedNodeCount()                                { return committedNodes.size(); }
    public ShadowNode getCommittedNode(long nodeId)                   { return committedNodes.get(nodeId); }
    public List<AlienViewBackend.PresentationEntry> getCommittedPresentStack() { return Collections.unmodifiableList(committedPresentStack); }
    AmProtocol.LongSet getCommittedLazyListIds()                      { return committedLazyListIds; }
    AmProtocol.LongSet getCommittedScrollViewIds()                    { return committedScrollViewIds; }
    AmProtocol.LongSet getCommittedTextFieldIds()                     { return committedTextFieldIds; }
    AmProtocol.LongSet getCommittedToggleIds()                        { return committedToggleIds; }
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
        committedNodes.clear();
        committedFieldIdToNode.clear();
        committedListIdToNode.clear();
        committedLazyListIds.clear();
        committedScrollViewIds.clear();
        committedTextFieldIds.clear();
        committedToggleIds.clear();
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

    private PatchHeader decodeAndCheckHeader(byte[] bytes, int length, int displayScaleQ4) {
        if (applying) throw new PatchValidationException("Cannot validate during patch application");
        if (displayScaleQ4 < AmProtocol.AM_SCALE_Q4_MIN || displayScaleQ4 > AmProtocol.AM_SCALE_Q4_MAX) {
            throw new PatchValidationException("Invalid displayScaleQ4: " + displayScaleQ4);
        }
        if (bytes == null || length < AmProtocol.AM_AMBP_HDR_SIZE || length > bytes.length || length > AmProtocol.AM_PATCH_BUF_BYTES) {
            throw new PatchValidationException("Invalid AMBP buffer length");
        }
        int magic = AmProtocol.rdI32(bytes, 0);
        if (magic != AmProtocol.AM_MAGIC_AMBP) throw new PatchValidationException("Bad AMBP magic: 0x" + Integer.toHexString(magic));
        if (AmProtocol.rdU16(bytes, 4) != AmProtocol.AM_PROTO_VERSION) throw new PatchValidationException("Unsupported AMBP version");
        int flags = AmProtocol.rdU16(bytes, 6);
        if ((flags & ~AmProtocol.AMBP_FLAG_FULL_RESET) != 0) throw new PatchValidationException("Unsupported reserved AMBP flags");
        long viewEpoch = AmProtocol.rdU32(bytes, 8), frameSeq = AmProtocol.rdU32(bytes, 12), opCountLong = AmProtocol.rdU32(bytes, 16);
        if (opCountLong > AmProtocol.AM_MAX_PATCH_OPS || opCountLong > (length - AmProtocol.AM_AMBP_HDR_SIZE) / 2) {
            throw new PatchValidationException("AMBP op_count invalid: " + opCountLong);
        }
        PatchHeader hdr = new PatchHeader(flags, viewEpoch, frameSeq, (int) opCountLong);
        /* Verify viewEpoch/frameSeq freshness before allocating or mutating any Pass-1 overlay state. */
        if (hdr.isFullReset()) {
            if (frameSeq != 1L || viewEpoch <= committedViewEpoch || viewEpoch >= AmProtocol.AM_ROLLOVER_LIMIT) {
                throw new PatchValidationException("AMBP FULL_RESET freshness violation");
            }
        } else if (committedViewEpoch <= 0L || viewEpoch != committedViewEpoch
                || frameSeq != committedFrameSeq + 1L || frameSeq >= AmProtocol.AM_ROLLOVER_LIMIT) {
            throw new PatchValidationException("AMBP incremental freshness violation");
        }
        return hdr;
    }

    /** Per-patch Pass-1 validation context eliminating repeated lazy-allocation boilerplate. */
    private final class PatchCtx {
        final byte[] bytes;
        final int length, opCount, displayScaleQ4;
        final boolean isFullReset, isWave3;
        final AmProtocol.LongObjMap<ShadowNode> baseNodes;
        AmProtocol.LongObjMap<ShadowNode> stagedNodes;
        long shadowRoot;
        List<AlienViewBackend.PresentationEntry> shadowPresent;
        AmProtocol.LongSet shadowPresentRoots;
        boolean presentChanged;
        int incCounter, pos = AmProtocol.AM_AMBP_HDR_SIZE;
        AmProtocol.LongLongMap stagedFieldIds, stagedListIds;
        AmProtocol.LongSet createdLazyListIds, createdScrollViewIds, createdNativeIds;
        AmProtocol.LongSet roleCheckIds, listWindowUpdated, listFrameHChanged, rebasedLists, destroyedIds, wave3CheckIds;
        AmProtocol.LongObjMap<AlienReconcilerSupport.ParsedOp> textOps, textRevOps;
        AmProtocol.LongObjMap<long[]> scrollToTargets;

        PatchCtx(byte[] bytes, int length, PatchHeader hdr, int displayScaleQ4) {
            this.bytes = bytes; this.length = length; this.opCount = hdr.opCount; this.displayScaleQ4 = displayScaleQ4;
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

        void parseOp(AlienReconcilerSupport.ParsedOp op) {
            AlienReconcilerSupport.requireBytes(length, pos, 1, "opcode");
            int opcode = AmProtocol.rdU8(bytes, pos++);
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
            AlienReconcilerSupport.requireBytes(length, pos, 5, "OP_CREATE");
            long nodeId = AmProtocol.rdU32(bytes, pos);
            int kind = AmProtocol.rdU8(bytes, pos + 4);
            pos += 5;
            if (nodeId == 0L || AlienReconcilerSupport.overlayGet(baseNodes, stagedNodes, nodeId) != null
                    || (baseNodes != null && baseNodes.containsKey(nodeId))
                    || !AmProtocol.isProfileViewAdmitted(profile, kind)) {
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
            AlienReconcilerSupport.requireBytes(length, pos, 4, "OP_SET_ROOT");
            long nodeId = AmProtocol.rdU32(bytes, pos);
            pos += 4;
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
            AlienReconcilerSupport.requireBytes(length, pos, 1, "OP_PRESENT_STACK depth");
            int depth = AmProtocol.rdU8(bytes, pos++);
            if (depth > AmProtocol.AM_MAX_PRESENT_DEPTH) {
                throw new PatchValidationException("OP_PRESENT_STACK: depth exceeds cap");
            }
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
                AlienReconcilerSupport.requireBytes(length, pos, 11, "OP_PRESENT_STACK entry");
                long screenId = AmProtocol.rdU32(bytes, pos), rootNodeId = AmProtocol.rdU32(bytes, pos + 4);
                int presKind = AmProtocol.rdU8(bytes, pos + 8), titleLen = AmProtocol.rdU16(bytes, pos + 9);
                pos += 11;
                if (presKind < AmProtocol.PRES_NAV || presKind > AmProtocol.PRES_ALERT) {
                    throw new PatchValidationException("OP_PRESENT_STACK: invalid pres_kind");
                }
                AlienReconcilerSupport.requireBytes(length, pos, titleLen, "OP_PRESENT_STACK title");
                String title;
                try { title = AmProtocol.decodeUtf8Strict(bytes, pos, titleLen); }
                catch (IllegalArgumentException e) { throw new PatchValidationException("OP_PRESENT_STACK: invalid UTF-8"); }
                pos += titleLen;
                if (rootNodeId == 0L) throw new PatchValidationException("OP_PRESENT_STACK: root_node_id == 0");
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
            if (opcode == AmProtocol.OP_REMOVE_CHILD) {
                AlienReconcilerSupport.requireBytes(length, pos, 8, "OP_REMOVE_CHILD");
                long parentId = AmProtocol.rdU32(bytes, pos), childId = AmProtocol.rdU32(bytes, pos + 4);
                pos += 8;
                ShadowNode parent = nodeMut(parentId, "OP_REMOVE_CHILD parent");
                ShadowNode child = nodeMut(childId, "OP_REMOVE_CHILD child");
                if (child.parentId != parentId || parent.childrenRaw == null || !parent.childrenRaw.removeLong(childId)) {
                    throw new PatchValidationException("OP_REMOVE_CHILD: child not attached to parent");
                }
                child.parentId = 0L;
                if (baseNodes != null && baseNodes.containsKey(childId)) markRole(childId);
                op.reset(opcode); op.a = parentId; op.b = childId;
            } else if (opcode == AmProtocol.OP_DESTROY) {
                AlienReconcilerSupport.requireBytes(length, pos, 4, "OP_DESTROY");
                long nodeId = AmProtocol.rdU32(bytes, pos);
                pos += 4;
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
                op.reset(opcode); op.a = nodeId;
            } else if (opcode == AmProtocol.OP_MOVE_CHILD) {
                AlienReconcilerSupport.requireBytes(length, pos, 12, "OP_MOVE_CHILD");
                long parentId = AmProtocol.rdU32(bytes, pos), childId = AmProtocol.rdU32(bytes, pos + 4), idxL = AmProtocol.rdU32(bytes, pos + 8);
                pos += 12;
                ShadowNode parent = nodeMut(parentId, "OP_MOVE_CHILD parent");
                ShadowNode child = nodeRo(childId, "OP_MOVE_CHILD child");
                if (child.parentId != parentId || parent.childrenRaw == null || !parent.childrenRaw.removeLong(childId)
                        || idxL > parent.childrenRaw.size()) {
                    throw new PatchValidationException("OP_MOVE_CHILD: invalid move");
                }
                parent.childrenRaw.addLongAt((int) idxL, childId);
                op.reset(opcode); op.a = parentId; op.b = childId; op.i0 = (int) idxL;
            } else {
                AlienReconcilerSupport.requireBytes(length, pos, 12, "OP_INSERT_CHILD");
                long parentId = AmProtocol.rdU32(bytes, pos), childId = AmProtocol.rdU32(bytes, pos + 4), idxL = AmProtocol.rdU32(bytes, pos + 8);
                pos += 12;
                ShadowNode parent = nodeMut(parentId, "OP_INSERT_CHILD parent");
                ShadowNode child = nodeMut(childId, "OP_INSERT_CHILD child");
                int prevRole = initialRoleOf(isFullReset, childId);
                if ((prevRole >= 0 && prevRole != ROLE_CHILD) || !AmProtocol.isContainerKind(parent.kind)
                        || child.parentId != 0L || childId == shadowRoot
                        || (shadowPresentRoots != null && shadowPresentRoots.contains(childId))
                        || idxL > parent.children.size() || parent.children.size() >= AmProtocol.AM_MAX_CHILDREN) {
                    throw new PatchValidationException("OP_INSERT_CHILD: invalid insert");
                }
                AlienReconcilerSupport.insertChildCheckDepthAndPropagate(baseNodes, stagedNodes, parentId, childId, (int) idxL, parent, child);
                if (prevRole >= 0) markRole(childId);
                op.reset(opcode); op.a = parentId; op.b = childId; op.i0 = (int) idxL;
            }
        }

        private void parsePropI32(AlienReconcilerSupport.ParsedOp op) {
            AlienReconcilerSupport.requireBytes(length, pos, 10, "OP_SET_PROP_I32");
            long nodeId = AmProtocol.rdU32(bytes, pos);
            int propId = AmProtocol.rdU16(bytes, pos + 4), val = AmProtocol.rdI32(bytes, pos + 6);
            pos += 10;
            ShadowNode node = nodeRo(nodeId, "OP_SET_PROP_I32");
            if (!AmProtocol.isProfileI32Prop(profile, propId) || !AmProtocol.isValidI32PropValue(propId, val)) {
                throw new PatchValidationException("OP_SET_PROP_I32: invalid prop/value " + propId);
            }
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
            if (isWave3 && AlienReconcilerSupport.isWave3I32Prop(propId)) {
                stagedNodes = AlienReconcilerSupport.stageWave3I32Prop(baseNodes, stagedNodes, opCount, node, nodeId, propId, val);
                markWave3(nodeId);
            }
            op.reset(AmProtocol.OP_SET_PROP_I32); op.a = nodeId; op.i0 = propId; op.i1 = val;
            if (node.kind == AmProtocol.VIEW_TEXT_FIELD && propId == AmProtocol.PROP_TEXT_REV) {
                if (textRevOps == null) textRevOps = new AmProtocol.LongObjMap<AlienReconcilerSupport.ParsedOp>(4);
                AlienReconcilerSupport.skipTextOp(textRevOps.put(nodeId, op));
            }
        }

        private void parsePropStr(AlienReconcilerSupport.ParsedOp op) {
            AlienReconcilerSupport.requireBytes(length, pos, 8, "OP_SET_PROP_STR");
            long nodeId = AmProtocol.rdU32(bytes, pos);
            int propId = AmProtocol.rdU16(bytes, pos + 4), len = AmProtocol.rdU16(bytes, pos + 6);
            pos += 8;
            ShadowNode node = nodeRo(nodeId, "OP_SET_PROP_STR");
            if (!AmProtocol.isProfileStrProp(profile, propId)) {
                throw new PatchValidationException("OP_SET_PROP_STR: unsupported prop_id " + propId);
            }
            AlienReconcilerSupport.requireBytes(length, pos, len, "OP_SET_PROP_STR utf8");
            String decoded;
            try { decoded = AmProtocol.decodeUtf8Strict(bytes, pos, len); }
            catch (IllegalArgumentException e) { throw new PatchValidationException("OP_SET_PROP_STR: invalid UTF-8"); }
            pos += len;
            op.reset(AmProtocol.OP_SET_PROP_STR); op.a = nodeId; op.i0 = propId; op.aux = decoded;
            if (propId == AmProtocol.PROP_NATIVE_KIND || propId == AmProtocol.PROP_NATIVE_CONFIG) {
                stagedNodes = AlienReconcilerSupport.validateAndStageNativeStrProp(baseNodes, stagedNodes, opCount, node, nodeId, propId, decoded, len);
            }
            if (node.kind == AmProtocol.VIEW_TEXT_FIELD && propId == AmProtocol.PROP_TEXT) {
                if (textOps == null) textOps = new AmProtocol.LongObjMap<AlienReconcilerSupport.ParsedOp>(4);
                AlienReconcilerSupport.skipTextOp(textOps.put(nodeId, op));
                nodeMut(nodeId, "OP_SET_PROP_STR").text = decoded;
            }
            if (isWave3 && AlienReconcilerSupport.isWave3StrProp(propId)) {
                stagedNodes = AlienReconcilerSupport.stageWave3StrProp(baseNodes, stagedNodes, opCount, node, nodeId, propId, decoded);
                markWave3(nodeId);
            }
        }

        private void parseUnsetProp(AlienReconcilerSupport.ParsedOp op) {
            AlienReconcilerSupport.requireBytes(length, pos, 6, "OP_UNSET_PROP");
            long nodeId = AmProtocol.rdU32(bytes, pos);
            int propId = AmProtocol.rdU16(bytes, pos + 4);
            pos += 6;
            ShadowNode node = nodeRo(nodeId, "OP_UNSET_PROP");
            if ((!AmProtocol.isProfileI32Prop(profile, propId) && !AmProtocol.isProfileStrProp(profile, propId))
                    || propId == AmProtocol.PROP_NATIVE_KIND
                    || (node.kind == AmProtocol.VIEW_TEXT_FIELD
                        && (propId == AmProtocol.PROP_TEXT || propId == AmProtocol.PROP_TEXT_REV || propId == AmProtocol.PROP_FIELD_ID))) {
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
            if (isWave3 && AlienReconcilerSupport.isWave3UnsettableProp(propId)) {
                stagedNodes = AlienReconcilerSupport.stageWave3UnsetProp(baseNodes, stagedNodes, opCount, nodeId, propId);
                markWave3(nodeId);
            }
            op.reset(AmProtocol.OP_UNSET_PROP); op.a = nodeId; op.i0 = propId;
        }

        private void parseBindEvent(AlienReconcilerSupport.ParsedOp op) {
            AlienReconcilerSupport.requireBytes(length, pos, 9, "OP_BIND_EVENT");
            long nodeId = AmProtocol.rdU32(bytes, pos);
            int evKind = AmProtocol.rdU8(bytes, pos + 4);
            long handlerId = AmProtocol.rdU32(bytes, pos + 5);
            pos += 9;
            ShadowNode node = nodeMut(nodeId, "OP_BIND_EVENT");
            boolean bindOk = isWave3 ? AmProtocol.isWave3EventBindable(node.kind, evKind)
                                     : AmProtocol.isProfileEventBindable(profile, node.kind, evKind);
            if (!bindOk) throw new PatchValidationException("OP_BIND_EVENT: invalid ev_kind " + evKind);
            node.setBinding(evKind, handlerId);
            if (isWave3 && evKind == AmProtocol.EV_REFRESH) markWave3(nodeId);
            op.reset(AmProtocol.OP_BIND_EVENT); op.a = nodeId; op.b = handlerId; op.i0 = evKind;
        }

        private void parseSetFrame(AlienReconcilerSupport.ParsedOp op) {
            AlienReconcilerSupport.requireBytes(length, pos, 20, "OP_SET_FRAME");
            long nodeId = AmProtocol.rdU32(bytes, pos);
            int xQ4 = AmProtocol.rdI32(bytes, pos + 4), yQ4 = AmProtocol.rdI32(bytes, pos + 8);
            int wQ4 = AmProtocol.rdI32(bytes, pos + 12), hQ4 = AmProtocol.rdI32(bytes, pos + 16);
            pos += 20;
            ShadowNode node = nodeRo(nodeId, "OP_SET_FRAME");
            if (xQ4 < AmProtocol.AM_Q4_COORD_MIN || xQ4 > AmProtocol.AM_Q4_COORD_MAX
                    || yQ4 < AmProtocol.AM_Q4_COORD_MIN || yQ4 > AmProtocol.AM_Q4_COORD_MAX
                    || wQ4 < 0 || wQ4 > AmProtocol.AM_Q4_COORD_MAX || hQ4 < 0 || hQ4 > AmProtocol.AM_Q4_COORD_MAX) {
                throw new PatchValidationException("OP_SET_FRAME: coordinates/sizes out of q4 bounds");
            }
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
            AlienReconcilerSupport.requireBytes(length, pos, 56, "OP_LIST_WINDOW");
            long nodeId = AmProtocol.rdU32(bytes, pos), listId = AmProtocol.rdU32(bytes, pos + 4);
            long totalItems = AmProtocol.rdU32(bytes, pos + 8), firstIdx = AmProtocol.rdU32(bytes, pos + 12), endIdx = AmProtocol.rdU32(bytes, pos + 16);
            int itemHQ4 = AmProtocol.rdI32(bytes, pos + 20);
            long contentHQ4 = AmProtocol.rdI64(bytes, pos + 24), windowOriginYQ4 = AmProtocol.rdI64(bytes, pos + 32);
            long restoreScrollYQ4 = AmProtocol.rdI64(bytes, pos + 40), scrollGen = AmProtocol.rdU32(bytes, pos + 48), jumpSeq = AmProtocol.rdU32(bytes, pos + 52);
            pos += 56;
            ShadowNode node = nodeMut(nodeId, "OP_LIST_WINDOW");
            long existingOwner = overlayIdOwner(isFullReset, stagedListIds, committedListIdToNode, listId);
            long windowSpanQ4 = (endIdx - firstIdx) * (long) itemHQ4;
            if (node.kind != AmProtocol.VIEW_LAZY_LIST || listId == 0L || (node.listId != 0L && node.listId != listId)
                    || (existingOwner > 0L && existingOwner != nodeId) || totalItems > AmProtocol.AM_MAX_LAZY_TOTAL
                    || itemHQ4 < AmProtocol.AM_LAZY_ITEM_H_MIN || itemHQ4 > AmProtocol.AM_LAZY_ITEM_H_MAX
                    || firstIdx > endIdx || endIdx > totalItems || (endIdx - firstIdx) > AmProtocol.AM_MAX_LAZY_ROWS
                    || contentHQ4 != totalItems * (long) itemHQ4 || contentHQ4 < 0L
                    || windowOriginYQ4 != firstIdx * (long) itemHQ4 || restoreScrollYQ4 < 0L
                    || windowSpanQ4 * displayScaleQ4 > AmProtocol.AM_WINDOW_SPAN_MAX_PX * 256L) {
                throw new PatchValidationException("OP_LIST_WINDOW: invalid window on node " + nodeId);
            }
            long logicalBaseYQ4 = AmProtocol.lazyLogicalBaseQ4(windowOriginYQ4, windowSpanQ4, contentHQ4, displayScaleQ4);
            if (!node.hasWindow || node.logicalBaseYQ4 != logicalBaseYQ4 || node.windowOriginYQ4 != windowOriginYQ4) {
                if (rebasedLists == null) rebasedLists = new AmProtocol.LongSet(4);
                rebasedLists.add(nodeId);
            }
            node.hasWindow = true; node.listId = listId; node.totalItems = totalItems;
            node.firstIdx = firstIdx; node.endIdx = endIdx; node.itemHQ4 = itemHQ4;
            node.contentHQ4 = contentHQ4; node.windowOriginYQ4 = windowOriginYQ4;
            node.restoreScrollYQ4 = restoreScrollYQ4; node.committedScrollYQ4 = restoreScrollYQ4;
            node.logicalBaseYQ4 = logicalBaseYQ4; node.scrollGen = scrollGen; node.jumpSeq = jumpSeq;
            if (stagedListIds == null) stagedListIds = new AmProtocol.LongLongMap(8);
            stagedListIds.put(listId, nodeId);
            if (listWindowUpdated == null) listWindowUpdated = new AmProtocol.LongSet(4);
            listWindowUpdated.add(nodeId);
            op.reset(AmProtocol.OP_LIST_WINDOW); op.incarnation = node.incarnation;
            op.a = nodeId; op.b = listId; op.i0 = itemHQ4;
            op.aux = new AlienReconcilerSupport.ListWindowData(totalItems, firstIdx, endIdx, logicalBaseYQ4,
                windowOriginYQ4, scrollGen, restoreScrollYQ4, jumpSeq);
        }

        private void parseScrollOp(int opcode, AlienReconcilerSupport.ParsedOp op) {
            AlienReconcilerSupport.requireBytes(length, pos, 16, "OP_SCROLL");
            long nodeId = AmProtocol.rdU32(bytes, pos), targetYQ4 = AmProtocol.rdI64(bytes, pos + 4), jumpSeq = AmProtocol.rdU32(bytes, pos + 12);
            pos += 16;
            if (opcode == AmProtocol.OP_SCROLL_RESTORE && !isFullReset) {
                throw new PatchValidationException("OP_SCROLL_RESTORE: forbidden on non-FULL_RESET frame");
            }
            ShadowNode node = nodeMut(nodeId, "OP_SCROLL");
            boolean kindOk = (opcode == AmProtocol.OP_SCROLL_RESTORE)
                ? (node.kind == AmProtocol.VIEW_SCROLL_VIEW)
                : (node.kind == AmProtocol.VIEW_LAZY_LIST || node.kind == AmProtocol.VIEW_SCROLL_VIEW);
            if (!kindOk || targetYQ4 < 0L) throw new PatchValidationException("OP_SCROLL: invalid target/kind");
            node.committedScrollYQ4 = targetYQ4;
            if (opcode == AmProtocol.OP_SCROLL_TO) {
                if (scrollToTargets == null) scrollToTargets = new AmProtocol.LongObjMap<long[]>(4);
                scrollToTargets.put(nodeId, new long[]{targetYQ4, jumpSeq});
            }
            op.reset(opcode); op.incarnation = node.incarnation; op.a = nodeId; op.b = targetYQ4; op.c = jumpSeq;
        }

        void validatePostOps() {
            if (pos != length) throw new PatchValidationException("AMBP trailing bytes: " + pos + " != " + length);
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
            if (!isFullReset && !committedScrollViewIds.isEmpty()) {
                AlienReconcilerSupport.validateScrollViewsInSet(committedScrollViewIds, baseNodes, stagedNodes, displayScaleQ4);
            }
            if (createdScrollViewIds != null) {
                AlienReconcilerSupport.validateScrollViewsInSet(createdScrollViewIds, baseNodes, stagedNodes, displayScaleQ4);
            }
            long sPhys = AmProtocol.lazyPhysSurfaceQ4(displayScaleQ4);
            if (!isFullReset && !committedLazyListIds.isEmpty()) {
                if (stagedNodes == null) stagedNodes = new AmProtocol.LongObjMap<ShadowNode>(4);
                rebasedLists = AlienReconcilerSupport.validateLazyListsInSet(committedLazyListIds, baseNodes, stagedNodes,
                    displayScaleQ4, sPhys, listFrameHChanged, listWindowUpdated, scrollToTargets, rebasedLists);
            }
            if (createdLazyListIds != null) {
                if (stagedNodes == null) stagedNodes = new AmProtocol.LongObjMap<ShadowNode>(4);
                rebasedLists = AlienReconcilerSupport.validateLazyListsInSet(createdLazyListIds, baseNodes, stagedNodes,
                    displayScaleQ4, sPhys, listFrameHChanged, listWindowUpdated, scrollToTargets, rebasedLists);
            }
            if (createdNativeIds != null) {
                AlienReconcilerSupport.validateCreatedNativeNodes(createdNativeIds, baseNodes, stagedNodes);
            }
            if (isWave3 && wave3CheckIds != null && !wave3CheckIds.isEmpty()) {
                AlienReconcilerSupport.validateWave3CandidateNodes(wave3CheckIds, baseNodes, stagedNodes, shadowPresent);
            }
        }
    }

    /** Pass 1 validation over bytes[0..length) (zero-copy scratch buffer overload). */
    public ValidatedPatch validatePatch(byte[] bytes, int length, int displayScaleQ4) {
        PatchHeader hdr = decodeAndCheckHeader(bytes, length, displayScaleQ4);
        PatchCtx ctx = new PatchCtx(bytes, length, hdr, displayScaleQ4);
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
            committedNodes.clear();
            committedFieldIdToNode.clear();
            committedListIdToNode.clear();
            committedLazyListIds.clear();
            committedScrollViewIds.clear();
            committedTextFieldIds.clear();
            committedToggleIds.clear();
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

    private void updateCommittedIndex(ShadowNode n, boolean add) {
        if (n.kind == AmProtocol.VIEW_LAZY_LIST) {
            if (add) {
                committedLazyListIds.add(n.id);
                if (n.listId != 0L) committedListIdToNode.put(n.listId, n.id);
            } else {
                committedLazyListIds.remove(n.id);
                if (n.listId != 0L && committedListIdToNode.getOrDefault(n.listId, 0L) == n.id) committedListIdToNode.remove(n.listId);
            }
        } else if (n.kind == AmProtocol.VIEW_SCROLL_VIEW) {
            if (add) committedScrollViewIds.add(n.id); else committedScrollViewIds.remove(n.id);
        } else if (n.kind == AmProtocol.VIEW_TEXT_FIELD) {
            if (add) {
                committedTextFieldIds.add(n.id);
                if (n.fieldId != 0L) committedFieldIdToNode.put(n.fieldId, n.id);
            } else {
                committedTextFieldIds.remove(n.id);
                if (n.fieldId != 0L && committedFieldIdToNode.getOrDefault(n.fieldId, 0L) == n.id) committedFieldIdToNode.remove(n.fieldId);
            }
        } else if (n.kind == AmProtocol.VIEW_TOGGLE) {
            if (add) committedToggleIds.add(n.id); else committedToggleIds.remove(n.id);
        }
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
