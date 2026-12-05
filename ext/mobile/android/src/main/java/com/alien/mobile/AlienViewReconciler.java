package com.alien.mobile;

import java.util.ArrayList;
import java.util.Collections;
import java.util.HashMap;
import java.util.HashSet;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;

/**
 * Full two-pass atomic AMBP v1 validator and applier for Alien-Mobile Android Host.
 *
 * Pass 1 validates header, framing, ALL 15 AMBP opcodes, ALL 12 view kinds, tree
 * structure (cycles, depth <= 256), presentation stack (depth <= 8, disjoint roots),
 * paired TEXT_FIELD (PROP_TEXT, PROP_TEXT_REV) invariant, and LAZY_LIST window &
 * coverage invariants on a shadow copy of the live tree. Any violation throws
 * PatchValidationException with ZERO calls to AlienViewBackend.
 *
 * Pass 2 installs scroll surfaces (OP_LIST_WINDOW / OP_SCROLL_TO / OP_SCROLL_RESTORE)
 * BEFORE projecting row frames, performs atomic mounted-row reprojection whenever
 * logicalBaseYQ4 or windowOriginYQ4 changes on a LAZY_LIST (even for retained rows
 * with zero OP_SET_FRAME ops in the patch), defers OP_PRESENT_STACK until screen
 * children are attached, and publishes the new shadow state.
 */
public final class AlienViewReconciler {

    public static final class PatchValidationException extends RuntimeException {
        private static final long serialVersionUID = 1L;
        public PatchValidationException(String message) {
            super(message);
        }
    }

    public static final class PatchHeader {
        public final int flags;
        public final long viewEpoch;
        public final long frameSeq;
        public final int opCount;

        public PatchHeader(int flags, long viewEpoch, long frameSeq, int opCount) {
            this.flags = flags;
            this.viewEpoch = viewEpoch;
            this.frameSeq = frameSeq;
            this.opCount = opCount;
        }

        public boolean isFullReset() {
            return (flags & AmProtocol.AMBP_FLAG_FULL_RESET) != 0;
        }
    }

    public static final class ShadowNode {
        public final long id;
        public final int kind;
        public long parentId;
        public final List<Long> children;

        /* Cached frame (window-relative for children of LAZY_LIST). */
        public boolean hasFrame;
        public int xQ4;
        public int yQ4;
        public int wQ4;
        public int hQ4;

        /* TEXT_FIELD / TOGGLE invariants */
        public long fieldId;
        public long textRev;
        public String text = "";
        public boolean checked;

        /* SCROLL_VIEW state */
        public int scrollContentHQ4;
        public long committedScrollYQ4;

        /* LAZY_LIST window state */
        public boolean hasWindow;
        public long listId;
        public long totalItems;
        public long firstIdx;
        public long endIdx;
        public int itemHQ4;
        public long contentHQ4;
        public long windowOriginYQ4;
        public long restoreScrollYQ4;
        public long logicalBaseYQ4;
        public long scrollGen;
        public long jumpSeq;

        /* Bound event handlers: evKind -> handlerId */
        public final Map<Integer, Long> bindings;

        ShadowNode(long id, int kind) {
            this.id = id;
            this.kind = kind;
            this.parentId = 0L;
            this.children = new ArrayList<Long>();
            this.bindings = new HashMap<Integer, Long>();
        }

        ShadowNode copy() {
            ShadowNode c = new ShadowNode(id, kind);
            c.parentId = parentId;
            c.children.addAll(children);
            c.hasFrame = hasFrame;
            c.xQ4 = xQ4;
            c.yQ4 = yQ4;
            c.wQ4 = wQ4;
            c.hQ4 = hQ4;
            c.fieldId = fieldId;
            c.textRev = textRev;
            c.text = text;
            c.checked = checked;
            c.scrollContentHQ4 = scrollContentHQ4;
            c.committedScrollYQ4 = committedScrollYQ4;
            c.hasWindow = hasWindow;
            c.listId = listId;
            c.totalItems = totalItems;
            c.firstIdx = firstIdx;
            c.endIdx = endIdx;
            c.itemHQ4 = itemHQ4;
            c.contentHQ4 = contentHQ4;
            c.windowOriginYQ4 = windowOriginYQ4;
            c.restoreScrollYQ4 = restoreScrollYQ4;
            c.logicalBaseYQ4 = logicalBaseYQ4;
            c.scrollGen = scrollGen;
            c.jumpSeq = jumpSeq;
            c.bindings.putAll(bindings);
            return c;
        }
    }

    private static final int ROLE_NONE      = 0;
    private static final int ROLE_MAIN_ROOT = 1;
    private static final int ROLE_CHILD     = 2;
    private static final int ROLE_PRES_ROOT = 3;

    private static final class ParsedOp {
        final int opcode;
        long a;
        long b;
        long c;
        long d;
        long e;
        long f;
        long g;
        long h;
        long k;
        long m;
        int i0;
        int i1;
        int i2;
        int i3;
        String str;
        AlienViewBackend.PresentationEntry[] presentEntries;

        ParsedOp(int opcode) {
            this.opcode = opcode;
        }
    }

    public static final class ValidatedPatch {
        public final PatchHeader header;
        final List<ParsedOp> ops;
        final Map<Long, ShadowNode> nextShadowNodes;
        final long nextRootId;
        final List<AlienViewBackend.PresentationEntry> nextPresentStack;
        final Set<Long> rebasedLists;
        final Set<Long> listWindowUpdated;

        ValidatedPatch(PatchHeader header, List<ParsedOp> ops,
                       Map<Long, ShadowNode> nextShadowNodes, long nextRootId,
                       List<AlienViewBackend.PresentationEntry> nextPresentStack,
                       Set<Long> rebasedLists, Set<Long> listWindowUpdated) {
            this.header = header;
            this.ops = ops;
            this.nextShadowNodes = nextShadowNodes;
            this.nextRootId = nextRootId;
            this.nextPresentStack = nextPresentStack;
            this.rebasedLists = rebasedLists;
            this.listWindowUpdated = listWindowUpdated;
        }
    }

    private Map<Long, ShadowNode> committedNodes = new HashMap<Long, ShadowNode>();
    private long committedRootId = 0L;
    private List<AlienViewBackend.PresentationEntry> committedPresentStack =
        new ArrayList<AlienViewBackend.PresentationEntry>();
    private long committedViewEpoch = 0L;
    private long committedFrameSeq = 0L;

    public long getCommittedRootId() {
        return committedRootId;
    }

    public long getCommittedViewEpoch() {
        return committedViewEpoch;
    }

    public long getCommittedFrameSeq() {
        return committedFrameSeq;
    }

    public int getCommittedNodeCount() {
        return committedNodes.size();
    }

    public ShadowNode getCommittedNode(long nodeId) {
        return committedNodes.get(nodeId);
    }

    public Map<Long, ShadowNode> getCommittedNodesView() {
        return Collections.unmodifiableMap(committedNodes);
    }

    public List<AlienViewBackend.PresentationEntry> getCommittedPresentStack() {
        return Collections.unmodifiableList(committedPresentStack);
    }

    public void resetShadow() {
        committedNodes = new HashMap<Long, ShadowNode>();
        committedRootId = 0L;
        committedPresentStack = new ArrayList<AlienViewBackend.PresentationEntry>();
        committedViewEpoch = 0L;
        committedFrameSeq = 0L;
    }

    /** Supported view kinds (all 12 AmViewKind values 0..11). */
    public static boolean isSupportedViewKind(int kind) {
        return AmProtocol.isValidViewKind(kind);
    }

    /** Supported scalar i32 props (all 1..17). */
    public static boolean isSupportedI32Prop(int propId) {
        return AmProtocol.isI32Prop(propId);
    }

    /** Supported UTF-8 string props (all 100..105). */
    public static boolean isSupportedStrProp(int propId) {
        return AmProtocol.isStrProp(propId);
    }

    /** Pass 1 validation at default 1x (16 q4) display scale. */
    public ValidatedPatch validatePatch(byte[] bytes) {
        return validatePatch(bytes, AmProtocol.AM_SCALE_Q4_MIN);
    }

    /**
     * Pass 1: Decode and validate the entire AMBP v1 buffer against a shadow copy
     * of the committed tree at the live displayScaleQ4. Never mutates committed
     * shadow state or AlienViewBackend.
     */
    public ValidatedPatch validatePatch(byte[] bytes, int displayScaleQ4) {
        if (displayScaleQ4 < AmProtocol.AM_SCALE_Q4_MIN || displayScaleQ4 > AmProtocol.AM_SCALE_Q4_MAX) {
            throw new PatchValidationException("Invalid displayScaleQ4: " + displayScaleQ4);
        }
        if (bytes == null || bytes.length < AmProtocol.AM_AMBP_HDR_SIZE) {
            throw new PatchValidationException("AMBP buffer truncated (< 20 bytes)");
        }
        if (bytes.length > AmProtocol.AM_PATCH_BUF_BYTES) {
            throw new PatchValidationException("AMBP buffer exceeds 4 MiB cap");
        }

        int magic = AmProtocol.rdI32(bytes, 0);
        if (magic != AmProtocol.AM_MAGIC_AMBP) {
            throw new PatchValidationException("Bad AMBP magic: 0x" + Integer.toHexString(magic));
        }
        int version = AmProtocol.rdU16(bytes, 4);
        if (version != AmProtocol.AM_PROTO_VERSION) {
            throw new PatchValidationException("Unsupported AMBP version: " + version);
        }
        int flags = AmProtocol.rdU16(bytes, 6);
        if ((flags & ~AmProtocol.AMBP_FLAG_FULL_RESET) != 0) {
            throw new PatchValidationException("Unsupported reserved AMBP flags: 0x" + Integer.toHexString(flags));
        }
        long viewEpoch = AmProtocol.rdU32(bytes, 8);
        long frameSeq = AmProtocol.rdU32(bytes, 12);
        long opCountLong = AmProtocol.rdU32(bytes, 16);
        if (opCountLong > AmProtocol.AM_MAX_PATCH_OPS) {
            throw new PatchValidationException("AMBP op_count exceeds cap: " + opCountLong);
        }
        int opCount = (int) opCountLong;
        PatchHeader hdr = new PatchHeader(flags, viewEpoch, frameSeq, opCount);

        /* Sol H-1: Freshness validation BEFORE constructing candidate shadow tree. */
        if (hdr.isFullReset()) {
            if (frameSeq != 1L || viewEpoch <= committedViewEpoch
                    || viewEpoch >= AmProtocol.AM_ROLLOVER_LIMIT) {
                throw new PatchValidationException(
                    "AMBP FULL_RESET freshness violation: viewEpoch=" + viewEpoch
                        + " frameSeq=" + frameSeq + " committedViewEpoch=" + committedViewEpoch);
            }
        } else {
            if (committedViewEpoch <= 0L || viewEpoch != committedViewEpoch
                    || frameSeq != committedFrameSeq + 1L
                    || frameSeq >= AmProtocol.AM_ROLLOVER_LIMIT) {
                throw new PatchValidationException(
                    "AMBP incremental freshness violation: viewEpoch=" + viewEpoch
                        + " frameSeq=" + frameSeq + " committed=("
                        + committedViewEpoch + "," + committedFrameSeq + ")");
            }
        }

        Map<Long, ShadowNode> shadow = new HashMap<Long, ShadowNode>();
        Map<Long, Integer> initialRoles = new HashMap<Long, Integer>();
        long shadowRoot = 0L;
        List<AlienViewBackend.PresentationEntry> shadowPresent =
            new ArrayList<AlienViewBackend.PresentationEntry>();
        Set<Long> shadowPresentRoots = new HashSet<Long>();

        if (!hdr.isFullReset()) {
            for (Map.Entry<Long, ShadowNode> e : committedNodes.entrySet()) {
                shadow.put(e.getKey(), e.getValue().copy());
            }
            shadowRoot = committedRootId;
            shadowPresent.addAll(committedPresentStack);
            for (AlienViewBackend.PresentationEntry pe : shadowPresent) {
                shadowPresentRoots.add(pe.rootNodeId);
            }
            /* Sol H-4: Record frame-start role for every live pre-existing node ID. */
            for (ShadowNode n : committedNodes.values()) {
                int role;
                if (n.id == committedRootId) {
                    role = ROLE_MAIN_ROOT;
                } else if (shadowPresentRoots.contains(n.id)) {
                    role = ROLE_PRES_ROOT;
                } else if (n.parentId != 0L) {
                    role = ROLE_CHILD;
                } else {
                    role = ROLE_NONE;
                }
                initialRoles.put(n.id, role);
            }
        }

        Set<Long> textFieldSawText = new HashSet<Long>();
        Set<Long> textFieldSawTextRev = new HashSet<Long>();
        Set<Long> listWindowUpdated = new HashSet<Long>();
        Set<Long> listFrameHChanged = new HashSet<Long>();
        Set<Long> rebasedLists = new LinkedHashSet<Long>();
        Map<Long, long[]> scrollToTargets = new HashMap<Long, long[]>();

        List<ParsedOp> ops = new ArrayList<ParsedOp>(opCount);
        int pos = AmProtocol.AM_AMBP_HDR_SIZE;

        for (int i = 0; i < opCount; i++) {
            requireBytes(bytes, pos, 1, "opcode");
            int opcode = AmProtocol.rdU8(bytes, pos);
            pos += 1;

            switch (opcode) {
                case AmProtocol.OP_CREATE: {
                    requireBytes(bytes, pos, 5, "OP_CREATE");
                    long nodeId = AmProtocol.rdU32(bytes, pos);
                    int kind = AmProtocol.rdU8(bytes, pos + 4);
                    pos += 5;
                    if (nodeId == 0L) {
                        throw new PatchValidationException("OP_CREATE: node_id == 0");
                    }
                    if (shadow.containsKey(nodeId)) {
                        throw new PatchValidationException("OP_CREATE: duplicate live node_id " + nodeId);
                    }
                    if (initialRoles.containsKey(nodeId)) {
                        throw new PatchValidationException(
                            "OP_CREATE: cannot reuse pre-existing node_id " + nodeId + " within same view epoch");
                    }
                    if (!isSupportedViewKind(kind)) {
                        throw new PatchValidationException(
                            "OP_CREATE: invalid view kind " + AmProtocol.viewKindName(kind));
                    }
                    shadow.put(nodeId, new ShadowNode(nodeId, kind));
                    ParsedOp op = new ParsedOp(opcode);
                    op.a = nodeId;
                    op.i0 = kind;
                    ops.add(op);
                    break;
                }

                case AmProtocol.OP_SET_ROOT: {
                    requireBytes(bytes, pos, 4, "OP_SET_ROOT");
                    long nodeId = AmProtocol.rdU32(bytes, pos);
                    pos += 4;
                    if (nodeId != 0L) {
                        ShadowNode n = requireNode(shadow, nodeId, "OP_SET_ROOT");
                        Integer prevRole = initialRoles.get(nodeId);
                        if (prevRole != null && prevRole != ROLE_MAIN_ROOT) {
                            throw new PatchValidationException(
                                "OP_SET_ROOT: cross-role identity reuse on pre-existing node " + nodeId);
                        }
                        if (n.parentId != 0L) {
                            throw new PatchValidationException("OP_SET_ROOT: node " + nodeId + " is attached as a child");
                        }
                        if (shadowPresentRoots.contains(nodeId)) {
                            throw new PatchValidationException("OP_SET_ROOT: node " + nodeId + " is a presentation root");
                        }
                    }
                    shadowRoot = nodeId;
                    ParsedOp op = new ParsedOp(opcode);
                    op.a = nodeId;
                    ops.add(op);
                    break;
                }

                case AmProtocol.OP_PRESENT_STACK: {
                    requireBytes(bytes, pos, 1, "OP_PRESENT_STACK depth");
                    int depth = AmProtocol.rdU8(bytes, pos);
                    pos += 1;
                    if (depth > AmProtocol.AM_MAX_PRESENT_DEPTH) {
                        throw new PatchValidationException(
                            "OP_PRESENT_STACK: depth " + depth + " exceeds cap " + AmProtocol.AM_MAX_PRESENT_DEPTH);
                    }
                    AlienViewBackend.PresentationEntry[] entries =
                        new AlienViewBackend.PresentationEntry[depth];
                    Set<Long> seenRoots = new HashSet<Long>();
                    Set<Long> seenScreens = new HashSet<Long>();
                    for (int k = 0; k < depth; k++) {
                        requireBytes(bytes, pos, 11, "OP_PRESENT_STACK entry");
                        long screenId = AmProtocol.rdU32(bytes, pos);
                        long rootNodeId = AmProtocol.rdU32(bytes, pos + 4);
                        int presKind = AmProtocol.rdU8(bytes, pos + 8);
                        int titleLen = AmProtocol.rdU16(bytes, pos + 9);
                        pos += 11;
                        if (presKind < AmProtocol.PRES_NAV || presKind > AmProtocol.PRES_ALERT) {
                            throw new PatchValidationException("OP_PRESENT_STACK: invalid pres_kind " + presKind);
                        }
                        requireBytes(bytes, pos, titleLen, "OP_PRESENT_STACK title");
                        String title;
                        try {
                            title = AmProtocol.decodeUtf8Strict(bytes, pos, titleLen);
                        } catch (IllegalArgumentException e) {
                            throw new PatchValidationException("OP_PRESENT_STACK: invalid UTF-8 title");
                        }
                        pos += titleLen;

                        if (rootNodeId == 0L) {
                            throw new PatchValidationException("OP_PRESENT_STACK: root_node_id == 0");
                        }
                        ShadowNode rootNode = requireNode(shadow, rootNodeId, "OP_PRESENT_STACK root");
                        Integer prevRole = initialRoles.get(rootNodeId);
                        if (prevRole != null && prevRole != ROLE_PRES_ROOT) {
                            throw new PatchValidationException(
                                "OP_PRESENT_STACK: cross-role identity reuse on pre-existing node " + rootNodeId);
                        }
                        if (rootNode.parentId != 0L) {
                            throw new PatchValidationException(
                                "OP_PRESENT_STACK: root_node_id " + rootNodeId + " is attached as a child");
                        }
                        if (rootNodeId == shadowRoot) {
                            throw new PatchValidationException(
                                "OP_PRESENT_STACK: root_node_id " + rootNodeId + " aliases main root");
                        }
                        if (!seenRoots.add(rootNodeId)) {
                            throw new PatchValidationException(
                                "OP_PRESENT_STACK: duplicate root_node_id " + rootNodeId);
                        }
                        if (!seenScreens.add(screenId)) {
                            throw new PatchValidationException(
                                "OP_PRESENT_STACK: duplicate screen_id " + screenId);
                        }
                        entries[k] = new AlienViewBackend.PresentationEntry(
                            screenId, rootNodeId, presKind, title);
                    }
                    shadowPresent.clear();
                    shadowPresentRoots.clear();
                    for (AlienViewBackend.PresentationEntry pe : entries) {
                        shadowPresent.add(pe);
                        shadowPresentRoots.add(pe.rootNodeId);
                    }
                    ParsedOp op = new ParsedOp(opcode);
                    op.presentEntries = entries;
                    ops.add(op);
                    break;
                }

                case AmProtocol.OP_REMOVE_CHILD: {
                    requireBytes(bytes, pos, 8, "OP_REMOVE_CHILD");
                    long parentId = AmProtocol.rdU32(bytes, pos);
                    long childId = AmProtocol.rdU32(bytes, pos + 4);
                    pos += 8;
                    ShadowNode parent = requireNode(shadow, parentId, "OP_REMOVE_CHILD parent");
                    ShadowNode child = requireNode(shadow, childId, "OP_REMOVE_CHILD child");
                    if (child.parentId != parentId || !parent.children.remove(Long.valueOf(childId))) {
                        throw new PatchValidationException(
                            "OP_REMOVE_CHILD: child " + childId + " not attached to parent " + parentId);
                    }
                    child.parentId = 0L;
                    ParsedOp op = new ParsedOp(opcode);
                    op.a = parentId;
                    op.b = childId;
                    ops.add(op);
                    break;
                }

                case AmProtocol.OP_DESTROY: {
                    requireBytes(bytes, pos, 4, "OP_DESTROY");
                    long nodeId = AmProtocol.rdU32(bytes, pos);
                    pos += 4;
                    ShadowNode n = requireNode(shadow, nodeId, "OP_DESTROY");
                    if (n.parentId != 0L) {
                        throw new PatchValidationException("OP_DESTROY: node " + nodeId + " still has parent " + n.parentId);
                    }
                    if (!n.children.isEmpty()) {
                        throw new PatchValidationException("OP_DESTROY: node " + nodeId + " still has children");
                    }
                    if (nodeId == shadowRoot) {
                        throw new PatchValidationException("OP_DESTROY: cannot destroy active root " + nodeId);
                    }
                    if (shadowPresentRoots.contains(nodeId)) {
                        throw new PatchValidationException("OP_DESTROY: cannot destroy active presentation root " + nodeId);
                    }
                    shadow.remove(nodeId);
                    /* A later OP_CREATE of this patch may reuse the id for a NEW incarnation:
                     * none of the destroyed incarnation's per-id Pass 1 evidence (paired
                     * TEXT/TEXT_REV, scroll targets, list frame/window flags, rebase marks)
                     * may vouch for it (Neon MEDIUM-1). */
                    textFieldSawText.remove(nodeId);
                    textFieldSawTextRev.remove(nodeId);
                    scrollToTargets.remove(nodeId);
                    listFrameHChanged.remove(nodeId);
                    listWindowUpdated.remove(nodeId);
                    rebasedLists.remove(nodeId);
                    ParsedOp op = new ParsedOp(opcode);
                    op.a = nodeId;
                    ops.add(op);
                    break;
                }

                case AmProtocol.OP_MOVE_CHILD: {
                    requireBytes(bytes, pos, 12, "OP_MOVE_CHILD");
                    long parentId = AmProtocol.rdU32(bytes, pos);
                    long childId = AmProtocol.rdU32(bytes, pos + 4);
                    long targetIdxLong = AmProtocol.rdU32(bytes, pos + 8);
                    pos += 12;
                    ShadowNode parent = requireNode(shadow, parentId, "OP_MOVE_CHILD parent");
                    ShadowNode child = requireNode(shadow, childId, "OP_MOVE_CHILD child");
                    if (child.parentId != parentId || !parent.children.remove(Long.valueOf(childId))) {
                        throw new PatchValidationException(
                            "OP_MOVE_CHILD: child " + childId + " not attached to parent " + parentId);
                    }
                    if (targetIdxLong > parent.children.size()) {
                        throw new PatchValidationException(
                            "OP_MOVE_CHILD: target_index " + targetIdxLong + " out of range");
                    }
                    int targetIdx = (int) targetIdxLong;
                    parent.children.add(targetIdx, childId);
                    ParsedOp op = new ParsedOp(opcode);
                    op.a = parentId;
                    op.b = childId;
                    op.i0 = targetIdx;
                    ops.add(op);
                    break;
                }

                case AmProtocol.OP_INSERT_CHILD: {
                    requireBytes(bytes, pos, 12, "OP_INSERT_CHILD");
                    long parentId = AmProtocol.rdU32(bytes, pos);
                    long childId = AmProtocol.rdU32(bytes, pos + 4);
                    long indexLong = AmProtocol.rdU32(bytes, pos + 8);
                    pos += 12;
                    ShadowNode parent = requireNode(shadow, parentId, "OP_INSERT_CHILD parent");
                    ShadowNode child = requireNode(shadow, childId, "OP_INSERT_CHILD child");
                    Integer prevChildRole = initialRoles.get(childId);
                    if (prevChildRole != null && prevChildRole != ROLE_CHILD) {
                        throw new PatchValidationException(
                            "OP_INSERT_CHILD: cross-role identity reuse on pre-existing node " + childId);
                    }
                    if (!AmProtocol.isContainerKind(parent.kind)) {
                        throw new PatchValidationException(
                            "OP_INSERT_CHILD: parent " + parentId + " is non-container " + AmProtocol.viewKindName(parent.kind));
                    }
                    if (child.parentId != 0L) {
                        throw new PatchValidationException("OP_INSERT_CHILD: child " + childId + " already attached");
                    }
                    if (childId == shadowRoot) {
                        throw new PatchValidationException("OP_INSERT_CHILD: cannot insert active root as child");
                    }
                    if (shadowPresentRoots.contains(childId)) {
                        throw new PatchValidationException("OP_INSERT_CHILD: cannot insert presentation root as child");
                    }
                    if (indexLong > parent.children.size() || parent.children.size() >= AmProtocol.AM_MAX_CHILDREN) {
                        throw new PatchValidationException("OP_INSERT_CHILD: index " + indexLong + " out of range");
                    }
                    /* Cycle + depth <= 256 check */
                    int ancestorDepth = 1;
                    long cur = parentId;
                    while (cur != 0L) {
                        if (cur == childId) {
                            throw new PatchValidationException("OP_INSERT_CHILD: cycle detected");
                        }
                        ancestorDepth++;
                        if (ancestorDepth > AmProtocol.AM_MAX_TREE_DEPTH) {
                            throw new PatchValidationException("OP_INSERT_CHILD: tree depth exceeds 256");
                        }
                        ShadowNode anc = shadow.get(cur);
                        cur = (anc != null) ? anc.parentId : 0L;
                    }
                    int subDepth = subtreeDepth(shadow, childId, 0);
                    if (ancestorDepth + subDepth > AmProtocol.AM_MAX_TREE_DEPTH) {
                        throw new PatchValidationException("OP_INSERT_CHILD: combined subtree depth exceeds 256");
                    }

                    int idx = (int) indexLong;
                    parent.children.add(idx, childId);
                    child.parentId = parentId;
                    ParsedOp op = new ParsedOp(opcode);
                    op.a = parentId;
                    op.b = childId;
                    op.i0 = idx;
                    ops.add(op);
                    break;
                }

                case AmProtocol.OP_SET_PROP_I32: {
                    requireBytes(bytes, pos, 10, "OP_SET_PROP_I32");
                    long nodeId = AmProtocol.rdU32(bytes, pos);
                    int propId = AmProtocol.rdU16(bytes, pos + 4);
                    int val = AmProtocol.rdI32(bytes, pos + 6);
                    pos += 10;
                    ShadowNode node = requireNode(shadow, nodeId, "OP_SET_PROP_I32");
                    if (!isSupportedI32Prop(propId)) {
                        throw new PatchValidationException("OP_SET_PROP_I32: unsupported prop_id " + propId);
                    }
                    if (!AmProtocol.isValidI32PropValue(propId, val)) {
                        throw new PatchValidationException("OP_SET_PROP_I32: invalid value " + val + " for prop " + propId);
                    }
                    if (node.kind == AmProtocol.VIEW_TEXT_FIELD) {
                        if (propId == AmProtocol.PROP_FIELD_ID) {
                            long fid = val & 0xFFFFFFFFL;
                            if (fid == 0L) {
                                throw new PatchValidationException("OP_SET_PROP_I32: TEXT_FIELD field_id == 0");
                            }
                            if (node.fieldId != 0L && node.fieldId != fid) {
                                throw new PatchValidationException("OP_SET_PROP_I32: TEXT_FIELD field_id is immutable");
                            }
                            for (ShadowNode other : shadow.values()) {
                                if (other.id != nodeId && other.kind == AmProtocol.VIEW_TEXT_FIELD && other.fieldId == fid) {
                                    throw new PatchValidationException("OP_SET_PROP_I32: duplicate TEXT_FIELD field_id " + fid);
                                }
                            }
                            node.fieldId = fid;
                        } else if (propId == AmProtocol.PROP_TEXT_REV) {
                            textFieldSawTextRev.add(nodeId);
                            node.textRev = val & 0xFFFFFFFFL;
                        }
                    } else if (node.kind == AmProtocol.VIEW_SCROLL_VIEW && propId == AmProtocol.PROP_SCROLL_CONTENT_H) {
                        node.scrollContentHQ4 = val;
                    } else if (node.kind == AmProtocol.VIEW_TOGGLE && propId == AmProtocol.PROP_CHECKED) {
                        node.checked = (val != 0);
                    }
                    ParsedOp op = new ParsedOp(opcode);
                    op.a = nodeId;
                    op.i0 = propId;
                    op.i1 = val;
                    ops.add(op);
                    break;
                }

                case AmProtocol.OP_SET_PROP_STR: {
                    requireBytes(bytes, pos, 8, "OP_SET_PROP_STR");
                    long nodeId = AmProtocol.rdU32(bytes, pos);
                    int propId = AmProtocol.rdU16(bytes, pos + 4);
                    int len = AmProtocol.rdU16(bytes, pos + 6);
                    pos += 8;
                    ShadowNode node = requireNode(shadow, nodeId, "OP_SET_PROP_STR");
                    if (!isSupportedStrProp(propId)) {
                        throw new PatchValidationException("OP_SET_PROP_STR: unsupported prop_id " + propId);
                    }
                    requireBytes(bytes, pos, len, "OP_SET_PROP_STR utf8");
                    String decoded;
                    try {
                        decoded = AmProtocol.decodeUtf8Strict(bytes, pos, len);
                    } catch (IllegalArgumentException e) {
                        throw new PatchValidationException("OP_SET_PROP_STR: invalid UTF-8");
                    }
                    pos += len;
                    if (node.kind == AmProtocol.VIEW_TEXT_FIELD && propId == AmProtocol.PROP_TEXT) {
                        textFieldSawText.add(nodeId);
                        node.text = decoded;
                    }
                    ParsedOp op = new ParsedOp(opcode);
                    op.a = nodeId;
                    op.i0 = propId;
                    op.str = decoded;
                    ops.add(op);
                    break;
                }

                case AmProtocol.OP_UNSET_PROP: {
                    requireBytes(bytes, pos, 6, "OP_UNSET_PROP");
                    long nodeId = AmProtocol.rdU32(bytes, pos);
                    int propId = AmProtocol.rdU16(bytes, pos + 4);
                    pos += 6;
                    ShadowNode node = requireNode(shadow, nodeId, "OP_UNSET_PROP");
                    if (!isSupportedI32Prop(propId) && !isSupportedStrProp(propId)) {
                        throw new PatchValidationException("OP_UNSET_PROP: unsupported prop_id " + propId);
                    }
                    if (node.kind == AmProtocol.VIEW_TEXT_FIELD) {
                        if (propId == AmProtocol.PROP_TEXT || propId == AmProtocol.PROP_TEXT_REV) {
                            throw new PatchValidationException(
                                "OP_UNSET_PROP: forbidden for PROP_TEXT/PROP_TEXT_REV on TEXT_FIELD " + nodeId);
                        }
                        if (propId == AmProtocol.PROP_FIELD_ID) {
                            throw new PatchValidationException(
                                "OP_UNSET_PROP: forbidden for immutable PROP_FIELD_ID on TEXT_FIELD " + nodeId);
                        }
                    } else if (node.kind == AmProtocol.VIEW_SCROLL_VIEW && propId == AmProtocol.PROP_SCROLL_CONTENT_H) {
                        node.scrollContentHQ4 = 0;
                    } else if (node.kind == AmProtocol.VIEW_TOGGLE && propId == AmProtocol.PROP_CHECKED) {
                        node.checked = false;
                    }
                    ParsedOp op = new ParsedOp(opcode);
                    op.a = nodeId;
                    op.i0 = propId;
                    ops.add(op);
                    break;
                }

                case AmProtocol.OP_BIND_EVENT: {
                    requireBytes(bytes, pos, 9, "OP_BIND_EVENT");
                    long nodeId = AmProtocol.rdU32(bytes, pos);
                    int evKind = AmProtocol.rdU8(bytes, pos + 4);
                    long handlerId = AmProtocol.rdU32(bytes, pos + 5);
                    pos += 9;
                    ShadowNode node = requireNode(shadow, nodeId, "OP_BIND_EVENT");
                    /* Sol H-3: Strictly enforce wire AMBP event kinds 1..EV_KIND_MAX (9). */
                    if (evKind < 1 || evKind > AmProtocol.EV_KIND_MAX) {
                        throw new PatchValidationException("OP_BIND_EVENT: invalid ev_kind " + evKind);
                    }
                    if (handlerId == 0L) {
                        node.bindings.remove(evKind);
                    } else {
                        node.bindings.put(evKind, handlerId);
                    }
                    ParsedOp op = new ParsedOp(opcode);
                    op.a = nodeId;
                    op.b = handlerId;
                    op.i0 = evKind;
                    ops.add(op);
                    break;
                }

                case AmProtocol.OP_SET_FRAME: {
                    requireBytes(bytes, pos, 20, "OP_SET_FRAME");
                    long nodeId = AmProtocol.rdU32(bytes, pos);
                    int xQ4 = AmProtocol.rdI32(bytes, pos + 4);
                    int yQ4 = AmProtocol.rdI32(bytes, pos + 8);
                    int wQ4 = AmProtocol.rdI32(bytes, pos + 12);
                    int hQ4 = AmProtocol.rdI32(bytes, pos + 16);
                    pos += 20;
                    ShadowNode node = requireNode(shadow, nodeId, "OP_SET_FRAME");
                    if (xQ4 < AmProtocol.AM_Q4_COORD_MIN || xQ4 > AmProtocol.AM_Q4_COORD_MAX ||
                        yQ4 < AmProtocol.AM_Q4_COORD_MIN || yQ4 > AmProtocol.AM_Q4_COORD_MAX ||
                        wQ4 < 0 || wQ4 > AmProtocol.AM_Q4_COORD_MAX ||
                        hQ4 < 0 || hQ4 > AmProtocol.AM_Q4_COORD_MAX) {
                        throw new PatchValidationException("OP_SET_FRAME: frame coordinates/sizes out of q4 bounds");
                    }
                    if (node.kind == AmProtocol.VIEW_LAZY_LIST && node.hasFrame && node.hQ4 != hQ4) {
                        listFrameHChanged.add(nodeId);
                    }
                    node.xQ4 = xQ4;
                    node.yQ4 = yQ4;
                    node.wQ4 = wQ4;
                    node.hQ4 = hQ4;
                    node.hasFrame = true;
                    ParsedOp op = new ParsedOp(opcode);
                    op.a = nodeId;
                    op.i0 = xQ4;
                    op.i1 = yQ4;
                    op.i2 = wQ4;
                    op.i3 = hQ4;
                    ops.add(op);
                    break;
                }

                case AmProtocol.OP_LIST_WINDOW: {
                    requireBytes(bytes, pos, 56, "OP_LIST_WINDOW");
                    long nodeId = AmProtocol.rdU32(bytes, pos);
                    long listId = AmProtocol.rdU32(bytes, pos + 4);
                    long totalItems = AmProtocol.rdU32(bytes, pos + 8);
                    long firstIdx = AmProtocol.rdU32(bytes, pos + 12);
                    long endIdx = AmProtocol.rdU32(bytes, pos + 16);
                    int itemHQ4 = AmProtocol.rdI32(bytes, pos + 20);
                    long contentHQ4 = AmProtocol.rdI64(bytes, pos + 24);
                    long windowOriginYQ4 = AmProtocol.rdI64(bytes, pos + 32);
                    long restoreScrollYQ4 = AmProtocol.rdI64(bytes, pos + 40);
                    long scrollGen = AmProtocol.rdU32(bytes, pos + 48);
                    long jumpSeq = AmProtocol.rdU32(bytes, pos + 52);
                    pos += 56;

                    ShadowNode node = requireNode(shadow, nodeId, "OP_LIST_WINDOW");
                    if (node.kind != AmProtocol.VIEW_LAZY_LIST) {
                        throw new PatchValidationException("OP_LIST_WINDOW: target " + nodeId + " is not LAZY_LIST");
                    }
                    if (listId == 0L) {
                        throw new PatchValidationException("OP_LIST_WINDOW: list_id == 0");
                    }
                    if (node.listId != 0L && node.listId != listId) {
                        throw new PatchValidationException("OP_LIST_WINDOW: list_id is immutable on node " + nodeId);
                    }
                    for (ShadowNode other : shadow.values()) {
                        if (other.id != nodeId && other.kind == AmProtocol.VIEW_LAZY_LIST && other.listId == listId) {
                            throw new PatchValidationException("OP_LIST_WINDOW: duplicate live list_id " + listId);
                        }
                    }
                    if (totalItems > AmProtocol.AM_MAX_LAZY_TOTAL) {
                        throw new PatchValidationException("OP_LIST_WINDOW: total_items exceeds 2^24");
                    }
                    if (itemHQ4 < AmProtocol.AM_LAZY_ITEM_H_MIN || itemHQ4 > AmProtocol.AM_LAZY_ITEM_H_MAX) {
                        throw new PatchValidationException("OP_LIST_WINDOW: item_h_q4 out of [16, 65536]");
                    }
                    if (firstIdx > endIdx || endIdx > totalItems || (endIdx - firstIdx) > AmProtocol.AM_MAX_LAZY_ROWS) {
                        throw new PatchValidationException("OP_LIST_WINDOW: invalid range [" + firstIdx + ", " + endIdx + ")");
                    }
                    long expectedContentH = totalItems * (long) itemHQ4;
                    long expectedOrigin = firstIdx * (long) itemHQ4;
                    if (contentHQ4 != expectedContentH || contentHQ4 < 0L) {
                        throw new PatchValidationException("OP_LIST_WINDOW: content_h_q4 mismatch");
                    }
                    if (windowOriginYQ4 != expectedOrigin) {
                        throw new PatchValidationException("OP_LIST_WINDOW: window_origin_y_q4 mismatch");
                    }
                    if (restoreScrollYQ4 < 0L) {
                        throw new PatchValidationException("OP_LIST_WINDOW: negative restore_scroll_y_q4");
                    }

                    long windowSpanQ4 = (endIdx - firstIdx) * (long) itemHQ4;
                    if (windowSpanQ4 * displayScaleQ4 > AmProtocol.AM_WINDOW_SPAN_MAX_PX * 256L) {
                        throw new PatchValidationException("OP_LIST_WINDOW: physical window span exceeds 2,097,152 px");
                    }
                    long logicalBaseYQ4 = AmProtocol.lazyLogicalBaseQ4(
                        windowOriginYQ4, windowSpanQ4, contentHQ4, displayScaleQ4);

                    if (!node.hasWindow || node.logicalBaseYQ4 != logicalBaseYQ4
                            || node.windowOriginYQ4 != windowOriginYQ4) {
                        rebasedLists.add(nodeId);
                    }

                    node.hasWindow = true;
                    node.listId = listId;
                    node.totalItems = totalItems;
                    node.firstIdx = firstIdx;
                    node.endIdx = endIdx;
                    node.itemHQ4 = itemHQ4;
                    node.contentHQ4 = contentHQ4;
                    node.windowOriginYQ4 = windowOriginYQ4;
                    node.restoreScrollYQ4 = restoreScrollYQ4;
                    node.committedScrollYQ4 = restoreScrollYQ4;
                    node.logicalBaseYQ4 = logicalBaseYQ4;
                    node.scrollGen = scrollGen;
                    node.jumpSeq = jumpSeq;
                    listWindowUpdated.add(nodeId);

                    ParsedOp op = new ParsedOp(opcode);
                    op.a = nodeId;
                    op.b = listId;
                    op.c = totalItems;
                    op.d = firstIdx;
                    op.e = endIdx;
                    op.f = logicalBaseYQ4;
                    op.g = windowOriginYQ4;
                    op.h = scrollGen;
                    op.k = restoreScrollYQ4;
                    op.m = jumpSeq;
                    op.i0 = itemHQ4;
                    ops.add(op);
                    break;
                }

                case AmProtocol.OP_SCROLL_TO: {
                    requireBytes(bytes, pos, 16, "OP_SCROLL_TO");
                    long nodeId = AmProtocol.rdU32(bytes, pos);
                    long targetYQ4 = AmProtocol.rdI64(bytes, pos + 4);
                    long jumpSeq = AmProtocol.rdU32(bytes, pos + 12);
                    pos += 16;
                    ShadowNode node = requireNode(shadow, nodeId, "OP_SCROLL_TO");
                    if (node.kind != AmProtocol.VIEW_LAZY_LIST && node.kind != AmProtocol.VIEW_SCROLL_VIEW) {
                        throw new PatchValidationException("OP_SCROLL_TO: target " + nodeId + " is not scrollable");
                    }
                    if (targetYQ4 < 0L) {
                        throw new PatchValidationException("OP_SCROLL_TO: negative target_y_q4");
                    }
                    node.committedScrollYQ4 = targetYQ4;
                    scrollToTargets.put(nodeId, new long[]{targetYQ4, jumpSeq});
                    ParsedOp op = new ParsedOp(opcode);
                    op.a = nodeId;
                    op.b = targetYQ4;
                    op.c = jumpSeq;
                    ops.add(op);
                    break;
                }

                case AmProtocol.OP_SCROLL_RESTORE: {
                    requireBytes(bytes, pos, 16, "OP_SCROLL_RESTORE");
                    long nodeId = AmProtocol.rdU32(bytes, pos);
                    long restoreYQ4 = AmProtocol.rdI64(bytes, pos + 4);
                    long jumpSeq = AmProtocol.rdU32(bytes, pos + 12);
                    pos += 16;
                    if (!hdr.isFullReset()) {
                        throw new PatchValidationException("OP_SCROLL_RESTORE: forbidden on non-FULL_RESET frame");
                    }
                    ShadowNode node = requireNode(shadow, nodeId, "OP_SCROLL_RESTORE");
                    if (node.kind != AmProtocol.VIEW_SCROLL_VIEW) {
                        throw new PatchValidationException("OP_SCROLL_RESTORE: target " + nodeId + " is not SCROLL_VIEW");
                    }
                    if (restoreYQ4 < 0L) {
                        throw new PatchValidationException("OP_SCROLL_RESTORE: negative restore_scroll_y_q4");
                    }
                    node.committedScrollYQ4 = restoreYQ4;
                    ParsedOp op = new ParsedOp(opcode);
                    op.a = nodeId;
                    op.b = restoreYQ4;
                    op.c = jumpSeq;
                    ops.add(op);
                    break;
                }

                default:
                    throw new PatchValidationException("Unknown AMBP opcode 0x" + Integer.toHexString(opcode));
            }
        }

        if (pos != bytes.length) {
            throw new PatchValidationException(
                "AMBP trailing bytes: consumed " + pos + " of " + bytes.length + " bytes");
        }

        /* Whole-patch paired TEXT_FIELD (PROP_TEXT, PROP_TEXT_REV) invariant */
        for (Long id : textFieldSawText) {
            if (!textFieldSawTextRev.contains(id)) {
                throw new PatchValidationException(
                    "TEXT_FIELD " + id + " emitted PROP_TEXT without paired PROP_TEXT_REV");
            }
        }
        for (Long id : textFieldSawTextRev) {
            if (!textFieldSawText.contains(id)) {
                throw new PatchValidationException(
                    "TEXT_FIELD " + id + " emitted PROP_TEXT_REV without paired PROP_TEXT");
            }
        }

        /* Whole-tree role immutability, SCROLL_VIEW & strict LAZY_LIST invariants (Sol H-2, H-4). */
        long sPhys = AmProtocol.lazyPhysSurfaceQ4(displayScaleQ4);
        for (ShadowNode node : shadow.values()) {
            Integer prevRole = initialRoles.get(node.id);
            if (prevRole != null) {
                int finalRole;
                if (node.id == shadowRoot) {
                    finalRole = ROLE_MAIN_ROOT;
                } else if (shadowPresentRoots.contains(node.id)) {
                    finalRole = ROLE_PRES_ROOT;
                } else if (node.parentId != 0L) {
                    finalRole = ROLE_CHILD;
                } else {
                    finalRole = ROLE_NONE;
                }
                if (finalRole != ROLE_NONE && finalRole != prevRole) {
                    throw new PatchValidationException(
                        "Cross-role identity reuse on pre-existing node " + node.id);
                }
            }
            if (node.kind == AmProtocol.VIEW_SCROLL_VIEW) {
                if ((long) node.scrollContentHQ4 * displayScaleQ4 > AmProtocol.AM_PHYS_SCROLL_MAX_PX * 256L) {
                    throw new PatchValidationException(
                        "SCROLL_VIEW " + node.id + " content_h exceeds 4,194,304 px at live scale");
                }
            } else if (node.kind == AmProtocol.VIEW_LAZY_LIST) {
                if (!node.hasWindow) {
                    throw new PatchValidationException(
                        "LAZY_LIST " + node.id + " missing required OP_LIST_WINDOW");
                }
                if (!node.hasFrame) {
                    throw new PatchValidationException(
                        "LAZY_LIST " + node.id + " missing required OP_SET_FRAME");
                }
                if (listFrameHChanged.contains(node.id) && !listWindowUpdated.contains(node.id)) {
                    throw new PatchValidationException(
                        "LAZY_LIST " + node.id + " changed frame height without OP_LIST_WINDOW");
                }
                long rowCountLong = node.endIdx - node.firstIdx;
                long windowSpanQ4 = rowCountLong * (long) node.itemHQ4;
                if (windowSpanQ4 * displayScaleQ4 > AmProtocol.AM_WINDOW_SPAN_MAX_PX * 256L) {
                    throw new PatchValidationException(
                        "LAZY_LIST " + node.id + " window span exceeds 2,097,152 px at live scale");
                }
                long liveBase = AmProtocol.lazyLogicalBaseQ4(
                    node.windowOriginYQ4, windowSpanQ4, node.contentHQ4, displayScaleQ4);
                if (liveBase != node.logicalBaseYQ4) {
                    node.logicalBaseYQ4 = liveBase;
                    rebasedLists.add(node.id);
                }
                if (node.children.size() != (int) rowCountLong) {
                    throw new PatchValidationException(
                        "LAZY_LIST " + node.id + " mounted child count " + node.children.size()
                            + " != window row count " + rowCountLong);
                }
                for (int k = 0; k < node.children.size(); k++) {
                    Long childId = node.children.get(k);
                    ShadowNode row = (childId != null) ? shadow.get(childId) : null;
                    if (row == null) {
                        throw new PatchValidationException(
                            "LAZY_LIST " + node.id + " missing mounted child node at slot " + k);
                    }
                    if (!row.hasFrame) {
                        throw new PatchValidationException(
                            "LAZY_LIST " + node.id + " mounted child row " + row.id
                                + " at slot " + k + " missing required OP_SET_FRAME");
                    }
                    if (row.yQ4 != k * node.itemHQ4 || row.hQ4 != node.itemHQ4) {
                        throw new PatchValidationException(
                            "LAZY_LIST " + node.id + " row slot " + k + " frame mismatch: y="
                                + row.yQ4 + " h=" + row.hQ4);
                    }
                }
                if (!AmProtocol.lazyIsViewportCovered(
                        node.restoreScrollYQ4, node.contentHQ4, node.hQ4,
                        node.logicalBaseYQ4, sPhys, node.windowOriginYQ4, windowSpanQ4)) {
                    throw new PatchValidationException(
                        "LAZY_LIST " + node.id + " restore_scroll_y_q4=" + node.restoreScrollYQ4
                            + " not covered by window [" + node.windowOriginYQ4 + ", "
                            + (node.windowOriginYQ4 + windowSpanQ4) + ")");
                }
                long[] st = scrollToTargets.get(node.id);
                if (st != null) {
                    if (!listWindowUpdated.contains(node.id)) {
                        throw new PatchValidationException(
                            "LAZY_LIST " + node.id + " OP_SCROLL_TO missing paired OP_LIST_WINDOW");
                    }
                    if (st[1] != node.jumpSeq) {
                        throw new PatchValidationException(
                            "LAZY_LIST " + node.id + " OP_SCROLL_TO jump_seq mismatch");
                    }
                    long clamped = AmProtocol.clampLong(
                        st[0], 0L, Math.max(0L, node.contentHQ4 - node.hQ4));
                    if (clamped != node.restoreScrollYQ4) {
                        throw new PatchValidationException(
                            "LAZY_LIST " + node.id + " OP_SCROLL_TO target mismatch with restore_scroll_y_q4");
                    }
                }
            }
        }

        return new ValidatedPatch(hdr, ops, shadow, shadowRoot, shadowPresent,
            rebasedLists, listWindowUpdated);
    }

    /** Remove every queued op that targets nodeId (its incarnation was just destroyed). */
    private static void dropOpsFor(List<ParsedOp> queued, long nodeId) {
        for (java.util.Iterator<ParsedOp> it = queued.iterator(); it.hasNext(); ) {
            if (it.next().a == nodeId) {
                it.remove();
            }
        }
    }

    /**
     * Pass 2: Apply a Pass-1-validated patch to the backend and publish shadow state.
     *
     * Ordering:
     *   1. FULL_RESET clearAll
     *   2. Structure, props, and event bindings (CREATE..BIND_EVENT)
     *   3. Scroll surfaces (OP_LIST_WINDOW, OP_SCROLL_TO, OP_SCROLL_RESTORE) BEFORE row frames
     *   4. OP_SET_FRAME (skipping children of rebased LAZY_LISTs so they reproject once)
     *   5. Atomic mounted-row reprojection for every LAZY_LIST whose logicalBaseYQ4 or
     *      windowOriginYQ4 changed (reprojecting ALL mounted children from cached window-relative frames)
     *   6. Deferred OP_PRESENT_STACK (once all screen children are attached and framed)
     */
    public void applyValidated(ValidatedPatch patch, AlienViewBackend backend) {
        if (patch.header.isFullReset()) {
            backend.clearAll();
        }
        long viewEpoch = patch.header.viewEpoch;

        List<ParsedOp> frameOps = new ArrayList<ParsedOp>();
        List<ParsedOp> scrollOps = new ArrayList<ParsedOp>();
        ParsedOp deferredPresent = null;

        for (ParsedOp op : patch.ops) {
            switch (op.opcode) {
                case AmProtocol.OP_CREATE:
                    backend.createView(op.a, op.i0);
                    break;
                case AmProtocol.OP_SET_ROOT:
                    backend.setRoot(op.a);
                    break;
                case AmProtocol.OP_PRESENT_STACK:
                    deferredPresent = op;
                    break;
                case AmProtocol.OP_REMOVE_CHILD:
                    backend.removeChild(op.a, op.b);
                    break;
                case AmProtocol.OP_DESTROY:
                    backend.destroyView(op.a);
                    /* Frame/window/scroll ops queued for the destroyed incarnation must
                     * never replay onto a later incarnation of the same id (Neon MEDIUM-1). */
                    dropOpsFor(frameOps, op.a);
                    dropOpsFor(scrollOps, op.a);
                    break;
                case AmProtocol.OP_MOVE_CHILD:
                    backend.moveChild(op.a, op.b, op.i0);
                    break;
                case AmProtocol.OP_INSERT_CHILD:
                    backend.insertChild(op.a, op.b, op.i0);
                    break;
                case AmProtocol.OP_SET_PROP_I32:
                    backend.setPropInt(op.a, op.i0, op.i1);
                    break;
                case AmProtocol.OP_SET_PROP_STR:
                    backend.setPropString(op.a, op.i0, op.str);
                    break;
                case AmProtocol.OP_UNSET_PROP:
                    backend.unsetProp(op.a, op.i0);
                    break;
                case AmProtocol.OP_BIND_EVENT:
                    backend.bindEvent(op.a, op.i0, op.b, viewEpoch);
                    break;
                case AmProtocol.OP_SET_FRAME:
                    frameOps.add(op);
                    break;
                case AmProtocol.OP_LIST_WINDOW:
                case AmProtocol.OP_SCROLL_TO:
                case AmProtocol.OP_SCROLL_RESTORE:
                    scrollOps.add(op);
                    break;
                default:
                    throw new IllegalStateException("Unexpected opcode in Pass 2: " + op.opcode);
            }
        }

        /* Step 3a: Apply non-lazy-row container/leaf frames FIRST so LAZY_LIST and SCROLL_VIEW
         * containers have their candidate viewport widths/heights before setListWindow/scrollRestore.
         * A frame, window, or scroll op whose node is absent from the final candidate tree targets
         * a view that a later op of this same patch already destroyed (DESTROY runs in the first
         * loop above), so it is skipped instead of reaching the backend with a dead id (R15 M-6). */
        List<ParsedOp> lazyRowFrameOps = new ArrayList<ParsedOp>();
        for (ParsedOp op : frameOps) {
            ShadowNode node = patch.nextShadowNodes.get(op.a);
            if (node == null) {
                continue;
            }
            ShadowNode parent = (node.parentId != 0L)
                ? patch.nextShadowNodes.get(node.parentId) : null;
            if (parent != null && parent.kind == AmProtocol.VIEW_LAZY_LIST) {
                lazyRowFrameOps.add(op);
            } else {
                backend.setFrame(op.a, op.i0, op.i1, op.i2, op.i3);
            }
        }

        /* Step 3b: Install scroll surfaces, restore offsets, and jump targets BEFORE row frame projection. */
        for (ParsedOp op : scrollOps) {
            ShadowNode target = patch.nextShadowNodes.get(op.a);
            if (target == null) {
                continue; /* Destroyed later in this patch (R15 M-6). */
            }
            if (op.opcode == AmProtocol.OP_LIST_WINDOW) {
                if (target.kind != AmProtocol.VIEW_LAZY_LIST) {
                    continue;
                }
                backend.setListWindow(op.a, op.b, op.c, op.i0, op.d, op.e, target.logicalBaseYQ4, op.g,
                    target.restoreScrollYQ4, op.h, target.jumpSeq);
            } else if (target.kind != AmProtocol.VIEW_LAZY_LIST
                    && target.kind != AmProtocol.VIEW_SCROLL_VIEW) {
                continue; /* Id re-created later in this patch as a non-scrolling kind. */
            } else if (op.opcode == AmProtocol.OP_SCROLL_TO) {
                backend.scrollTo(op.a, op.b, op.c);
            } else if (op.opcode == AmProtocol.OP_SCROLL_RESTORE) {
                backend.scrollRestore(op.a, op.b, op.c);
            }
        }

        /* Step 4: Project frames for non-rebased LAZY_LIST child rows. */
        for (ParsedOp op : lazyRowFrameOps) {
            ShadowNode node = patch.nextShadowNodes.get(op.a);
            if (node == null) {
                continue;
            }
            ShadowNode parent = (node.parentId != 0L)
                ? patch.nextShadowNodes.get(node.parentId) : null;
            if (parent != null && parent.kind == AmProtocol.VIEW_LAZY_LIST) {
                if (patch.rebasedLists.contains(parent.id)) {
                    continue; /* Projected atomically in Step 5 below. */
                }
                int physY = (int) (parent.windowOriginYQ4 - parent.logicalBaseYQ4 + op.i1);
                backend.setFrame(op.a, op.i0, physY, op.i2, op.i3);
            } else {
                backend.setFrame(op.a, op.i0, op.i1, op.i2, op.i3);
            }
        }

        /* Step 5: Atomic mounted-row reprojection on rebase (even for rows with 0 OP_SET_FRAME ops). */
        for (Long listNodeId : patch.rebasedLists) {
            ShadowNode listNode = patch.nextShadowNodes.get(listNodeId);
            if (listNode == null || listNode.kind != AmProtocol.VIEW_LAZY_LIST) {
                continue;
            }
            for (Long childId : listNode.children) {
                ShadowNode child = patch.nextShadowNodes.get(childId);
                if (child != null && child.hasFrame) {
                    int physY = (int) (listNode.windowOriginYQ4 - listNode.logicalBaseYQ4 + child.yQ4);
                    backend.setFrame(childId, child.xQ4, physY, child.wQ4, child.hQ4);
                }
            }
        }

        /* Step 6: Apply deferred OP_PRESENT_STACK after screen children are mounted. */
        if (deferredPresent != null) {
            backend.presentStackEntries(deferredPresent.presentEntries);
        }

        /* Publish committed shadow tree. */
        committedNodes = patch.nextShadowNodes;
        committedRootId = patch.nextRootId;
        committedPresentStack = patch.nextPresentStack;
        committedViewEpoch = patch.header.viewEpoch;
        committedFrameSeq = patch.header.frameSeq;
    }

    private static void requireBytes(byte[] bytes, int pos, int needed, String ctx) {
        if (needed < 0 || pos > bytes.length - needed) {
            throw new PatchValidationException("AMBP truncated while reading " + ctx);
        }
    }

    private static ShadowNode requireNode(Map<Long, ShadowNode> shadow, long nodeId, String ctx) {
        ShadowNode n = shadow.get(nodeId);
        if (n == null) {
            throw new PatchValidationException(ctx + ": unknown node_id " + nodeId);
        }
        return n;
    }

    private static int subtreeDepth(Map<Long, ShadowNode> shadow, long nodeId, int depth) {
        if (depth > AmProtocol.AM_MAX_TREE_DEPTH) {
            throw new PatchValidationException("Subtree depth exceeds 256");
        }
        ShadowNode n = shadow.get(nodeId);
        if (n == null || n.children.isEmpty()) {
            return 0;
        }
        int maxChild = 0;
        for (Long cid : n.children) {
            int d = 1 + subtreeDepth(shadow, cid, depth + 1);
            if (d > maxChild) {
                maxChild = d;
            }
        }
        return maxChild;
    }
}
