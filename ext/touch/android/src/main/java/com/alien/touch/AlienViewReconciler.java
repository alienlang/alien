package com.alien.touch;

import java.util.AbstractList;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.Collections;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.RandomAccess;

/**
 * Full two-pass atomic AMBP v1 validator and applier for AlienTouch Android Host.
 *
 * Pass 1 validates header, framing, ALL 15 AMBP opcodes, ALL 12 view kinds, tree
 * structure (cycles, depth <= 256), presentation stack (depth <= 8, disjoint roots),
 * paired TEXT_FIELD (PROP_TEXT, PROP_TEXT_REV) invariant, and LAZY_LIST window &
 * coverage invariants on a copy-on-write shadow overlay of the live tree. Any
 * violation throws PatchValidationException with ZERO calls to AlienViewBackend
 * and ZERO mutation of committed shadow state.
 *
 * Pass 2 installs scroll surfaces (OP_LIST_WINDOW / OP_SCROLL_TO / OP_SCROLL_RESTORE)
 * BEFORE projecting row frames, performs atomic mounted-row reprojection whenever
 * logicalBaseYQ4 or windowOriginYQ4 changes on a LAZY_LIST (even for retained rows
 * with zero OP_SET_FRAME ops in the patch), defers OP_PRESENT_STACK until screen
 * children are attached, and publishes the new shadow state in O(delta).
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

    /**
     * Unboxed primitive long[] list implementing java.util.List<Long> so external
     * callers keep 100% source/binary compatibility with ShadowNode.children while
     * internal reconciler paths avoid all Long boxing/unboxing.
     */
    static final class LongArrayList extends AbstractList<Long> implements RandomAccess {
        private static final long[] EMPTY_DATA = new long[0];

        private long[] data;
        private int size;

        LongArrayList() {
            this.data = EMPTY_DATA;
            this.size = 0;
        }

        LongArrayList(LongArrayList src) {
            int n = src.size;
            this.size = n;
            this.data = (n > 0) ? Arrays.copyOf(src.data, n) : EMPTY_DATA;
        }

        @Override
        public int size() {
            return size;
        }

        @Override
        public boolean isEmpty() {
            return size == 0;
        }

        @Override
        public Long get(int index) {
            if (index < 0 || index >= size) {
                throw new IndexOutOfBoundsException("Index: " + index + ", Size: " + size);
            }
            return Long.valueOf(data[index]);
        }

        @Override
        public Long set(int index, Long element) {
            if (index < 0 || index >= size) {
                throw new IndexOutOfBoundsException("Index: " + index + ", Size: " + size);
            }
            long old = data[index];
            data[index] = element.longValue();
            return Long.valueOf(old);
        }

        @Override
        public void add(int index, Long element) {
            addLongAt(index, element.longValue());
        }

        @Override
        public Long remove(int index) {
            if (index < 0 || index >= size) {
                throw new IndexOutOfBoundsException("Index: " + index + ", Size: " + size);
            }
            long old = data[index];
            int moved = size - index - 1;
            if (moved > 0) {
                System.arraycopy(data, index + 1, data, index, moved);
            }
            size--;
            modCount++;
            return Long.valueOf(old);
        }

        long getLong(int index) {
            if (index < 0 || index >= size) {
                throw new IndexOutOfBoundsException("Index: " + index + ", Size: " + size);
            }
            return data[index];
        }

        void addLong(long value) {
            ensureCapacity(size + 1);
            data[size++] = value;
            modCount++;
        }

        void addLongAt(int index, long value) {
            if (index < 0 || index > size) {
                throw new IndexOutOfBoundsException("Index: " + index + ", Size: " + size);
            }
            ensureCapacity(size + 1);
            int moved = size - index;
            if (moved > 0) {
                System.arraycopy(data, index, data, index + 1, moved);
            }
            data[index] = value;
            size++;
            modCount++;
        }

        boolean removeLong(long value) {
            long[] arr = data;
            int n = size;
            for (int i = 0; i < n; i++) {
                if (arr[i] == value) {
                    int moved = n - i - 1;
                    if (moved > 0) {
                        System.arraycopy(arr, i + 1, arr, i, moved);
                    }
                    size = n - 1;
                    modCount++;
                    return true;
                }
            }
            return false;
        }

        void copyFrom(LongArrayList src) {
            int n = src.size;
            if (n > 0) {
                ensureCapacity(n);
                System.arraycopy(src.data, 0, data, 0, n);
            }
            size = n;
            modCount++;
        }

        private void ensureCapacity(int minCapacity) {
            int oldCap = data.length;
            if (minCapacity <= oldCap) {
                return;
            }
            int newCap = (oldCap == 0) ? Math.max(4, minCapacity) : Math.max(minCapacity, oldCap + (oldCap >> 1));
            data = Arrays.copyOf(data, newCap);
        }
    }

    public static final class ShadowNode {
        public final long id;
        public final int kind;
        final int incarnation;
        public long parentId;
        final LongArrayList childrenRaw;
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

        /* Wave 3 IMAGE, REFRESH, NAV transition, and Accessibility props */
        public int imageFit;
        public int imageAspectQ4;
        public String assetId = "";
        public String imageUri = "";
        public String imagePlaceholder = "";
        public boolean refreshing;
        public int navTransition;
        public String a11yLabel = "";
        public String a11yRole = "";
        public int a11yTraits;
        public boolean enabled = true;

        /* Bound event handlers: evKind -> handlerId (lazily allocated on first binding). */
        public Map<Integer, Long> bindings;

        ShadowNode(long id, int kind, int incarnation) {
            this.id = id;
            this.kind = kind;
            this.incarnation = incarnation;
            this.parentId = 0L;
            if (AmProtocol.isContainerKind(kind)) {
                this.childrenRaw = new LongArrayList();
                this.children = this.childrenRaw;
            } else {
                this.childrenRaw = null;
                this.children = Collections.<Long>emptyList();
            }
            this.bindings = Collections.<Integer, Long>emptyMap();
        }

        private ShadowNode(ShadowNode src) {
            this.id = src.id;
            this.kind = src.kind;
            this.incarnation = src.incarnation;
            this.parentId = src.parentId;
            if (src.childrenRaw != null) {
                this.childrenRaw = new LongArrayList(src.childrenRaw);
                this.children = this.childrenRaw;
            } else {
                this.childrenRaw = null;
                this.children = Collections.<Long>emptyList();
            }
            this.hasFrame = src.hasFrame;
            this.xQ4 = src.xQ4;
            this.yQ4 = src.yQ4;
            this.wQ4 = src.wQ4;
            this.hQ4 = src.hQ4;
            this.fieldId = src.fieldId;
            this.textRev = src.textRev;
            this.text = src.text;
            this.checked = src.checked;
            this.scrollContentHQ4 = src.scrollContentHQ4;
            this.committedScrollYQ4 = src.committedScrollYQ4;
            this.hasWindow = src.hasWindow;
            this.listId = src.listId;
            this.totalItems = src.totalItems;
            this.firstIdx = src.firstIdx;
            this.endIdx = src.endIdx;
            this.itemHQ4 = src.itemHQ4;
            this.contentHQ4 = src.contentHQ4;
            this.windowOriginYQ4 = src.windowOriginYQ4;
            this.restoreScrollYQ4 = src.restoreScrollYQ4;
            this.logicalBaseYQ4 = src.logicalBaseYQ4;
            this.scrollGen = src.scrollGen;
            this.jumpSeq = src.jumpSeq;
            this.imageFit = src.imageFit;
            this.imageAspectQ4 = src.imageAspectQ4;
            this.assetId = src.assetId;
            this.imageUri = src.imageUri;
            this.imagePlaceholder = src.imagePlaceholder;
            this.refreshing = src.refreshing;
            this.navTransition = src.navTransition;
            this.a11yLabel = src.a11yLabel;
            this.a11yRole = src.a11yRole;
            this.a11yTraits = src.a11yTraits;
            this.enabled = src.enabled;
            this.bindings = src.bindings.isEmpty()
                ? Collections.<Integer, Long>emptyMap()
                : new HashMap<Integer, Long>(src.bindings);
        }

        ShadowNode copy() {
            return new ShadowNode(this);
        }

        void setBinding(int evKind, long handlerId) {
            if (handlerId == 0L) {
                if (!bindings.isEmpty()) {
                    bindings.remove(evKind);
                }
            } else {
                if (bindings == Collections.<Integer, Long>emptyMap()) {
                    bindings = new HashMap<Integer, Long>(2);
                }
                bindings.put(evKind, handlerId);
            }
        }
    }

    private static final int ROLE_NONE      = 0;
    private static final int ROLE_MAIN_ROOT = 1;
    private static final int ROLE_CHILD     = 2;
    private static final int ROLE_PRES_ROOT = 3;

    /** Sentinel placed in stagedNodes to mark a node destroyed during an incremental patch. */
    private static final ShadowNode DELETED_SENTINEL = new ShadowNode(0L, -1, 0);

    private static final class ListWindowData {
        long totalItems;
        long firstIdx;
        long endIdx;
        long logicalBaseYQ4;
        long windowOriginYQ4;
        long scrollGen;
        long restoreScrollYQ4;
        long jumpSeq;

        ListWindowData() {}

        ListWindowData(long totalItems, long firstIdx, long endIdx,
                       long logicalBaseYQ4, long windowOriginYQ4, long scrollGen,
                       long restoreScrollYQ4, long jumpSeq) {
            set(totalItems, firstIdx, endIdx, logicalBaseYQ4,
                windowOriginYQ4, scrollGen, restoreScrollYQ4, jumpSeq);
        }

        void set(long totalItems, long firstIdx, long endIdx,
                 long logicalBaseYQ4, long windowOriginYQ4, long scrollGen,
                 long restoreScrollYQ4, long jumpSeq) {
            this.totalItems = totalItems;
            this.firstIdx = firstIdx;
            this.endIdx = endIdx;
            this.logicalBaseYQ4 = logicalBaseYQ4;
            this.windowOriginYQ4 = windowOriginYQ4;
            this.scrollGen = scrollGen;
            this.restoreScrollYQ4 = restoreScrollYQ4;
            this.jumpSeq = jumpSeq;
        }
    }

    private static final class ParsedOp {
        int opcode;
        boolean skip;
        int incarnation;
        long a;
        long b;
        long c;
        int i0;
        int i1;
        int i2;
        int i3;
        Object aux; /* String (PROP_STR), PresentationEntry[] (PRESENT_STACK), or ListWindowData (LIST_WINDOW) */

        ParsedOp() {}

        void reset(int opcode) {
            this.opcode = opcode;
            this.skip = false;
            this.incarnation = 0;
            this.a = 0L;
            this.b = 0L;
            this.c = 0L;
            this.i0 = 0;
            this.i1 = 0;
            this.i2 = 0;
            this.i3 = 0;
            this.aux = null;
        }
    }

    public static final class ValidatedPatch {
        public final PatchHeader header;
        private final AlienViewReconciler owner;
        private final long baseRevision;
        final ParsedOp[] ops;
        final int opCount;
        final AmProtocol.LongObjMap<ShadowNode> baseNodes; /* null for FULL_RESET */
        final AmProtocol.LongObjMap<ShadowNode> stagedNodes; /* may be null if no shadow node mutated */
        final long nextRootId;
        final List<AlienViewBackend.PresentationEntry> nextPresentStack;
        final AmProtocol.LongSet nextPresentRoots;
        final boolean presentChanged;
        final AmProtocol.LongSet rebasedLists;
        final AmProtocol.LongSet listWindowUpdated;
        final AmProtocol.LongSet destroyedIds;
        final int nextIncarnation;

        ValidatedPatch(AlienViewReconciler owner, PatchHeader header, ParsedOp[] ops, int opCount,
                       AmProtocol.LongObjMap<ShadowNode> baseNodes,
                       AmProtocol.LongObjMap<ShadowNode> stagedNodes,
                       long nextRootId,
                       List<AlienViewBackend.PresentationEntry> nextPresentStack,
                       AmProtocol.LongSet nextPresentRoots,
                       boolean presentChanged,
                       AmProtocol.LongSet rebasedLists,
                       AmProtocol.LongSet listWindowUpdated,
                       AmProtocol.LongSet destroyedIds,
                       int nextIncarnation) {
            this.header = header;
            this.owner = owner;
            this.baseRevision = owner.shadowRevision;
            this.ops = ops;
            this.opCount = opCount;
            this.baseNodes = baseNodes;
            this.stagedNodes = stagedNodes;
            this.nextRootId = nextRootId;
            this.nextPresentStack = nextPresentStack;
            this.nextPresentRoots = nextPresentRoots;
            this.presentChanged = presentChanged;
            this.rebasedLists = rebasedLists;
            this.listWindowUpdated = listWindowUpdated;
            this.destroyedIds = destroyedIds;
            this.nextIncarnation = nextIncarnation;
        }

        ShadowNode getFinalNode(long nodeId) {
            if (stagedNodes != null) {
                ShadowNode s = stagedNodes.get(nodeId);
                if (s != null) {
                    return (s == DELETED_SENTINEL) ? null : s;
                }
            }
            return (baseNodes != null) ? baseNodes.get(nodeId) : null;
        }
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
    private long committedRootId = 0L;
    private List<AlienViewBackend.PresentationEntry> committedPresentStack =
        new ArrayList<AlienViewBackend.PresentationEntry>(0);
    private long committedViewEpoch = 0L;
    private long committedFrameSeq = 0L;
    private int nextIncarnation = 1;
    private long shadowRevision;
    private boolean applying;

    public AlienViewReconciler() {
        this(AmProtocol.PROFILE_LEGACY_V1);
    }

    public AlienViewReconciler(int profile) {
        if (!AmProtocol.isValidProfile(profile)) {
            throw new IllegalArgumentException("Invalid profile: " + profile);
        }
        this.profile = profile;
    }

    public int getProfile() {
        return profile;
    }

    /* Reusable Pass 1 scratch pool (borrowed by a single in-flight ValidatedPatch,
     * released on applyValidated/resetShadow/exception; concurrent sibling validatePatch
     * calls transparently fall back to unpooled allocation). */
    private static final int OP_POOL_INIT_CAP = 64;
    private static final int OP_POOL_MAX_RETAIN = 4096;
    private static final ParsedOp[] EMPTY_OPS = new ParsedOp[0];
    private ParsedOp[] opPool = new ParsedOp[OP_POOL_INIT_CAP];
    private int opPoolPopulated = 0;
    private int opPoolActiveLen = 0;
    private boolean scratchInUse = false;
    /* Reusable Pass 2 scratch lists (applyValidated is owner-thread synchronous). */
    private final List<ParsedOp> pass2FrameOps = new ArrayList<ParsedOp>(32);
    private final List<ParsedOp> pass2ScrollOps = new ArrayList<ParsedOp>(8);
    private final List<ParsedOp> pass2LazyRowFrameOps = new ArrayList<ParsedOp>(32);

    private void clearOpPoolAux(int count) {
        int n = Math.min(count, opPoolPopulated);
        for (int i = 0; i < n; i++) {
            opPool[i].aux = null;
        }
    }

    private ParsedOp[] acquireOpArray(boolean usePool, int opCount) {
        if (opCount == 0) {
            return EMPTY_OPS;
        }
        if (usePool) {
            if (opPool.length < opCount) {
                int newCap = Math.max(opCount, opPool.length * 2);
                opPool = Arrays.copyOf(opPool, newCap);
            }
            while (opPoolPopulated < opCount) {
                opPool[opPoolPopulated++] = new ParsedOp();
            }
            scratchInUse = true;
            opPoolActiveLen = opCount;
            return opPool;
        }
        ParsedOp[] fresh = new ParsedOp[opCount];
        for (int i = 0; i < opCount; i++) {
            fresh[i] = new ParsedOp();
        }
        return fresh;
    }

    private void releaseAllScratch() {
        if (scratchInUse) {
            clearOpPoolAux(opPoolActiveLen);
            opPoolActiveLen = 0;
            scratchInUse = false;
        }
    }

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
        Map<Long, ShadowNode> view = new HashMap<Long, ShadowNode>(committedNodes.size() * 2 + 1);
        int cap = committedNodes.capacity();
        for (int i = 0; i < cap; i++) {
            if (committedNodes.isSlotOccupied(i)) {
                view.put(committedNodes.keyAt(i), committedNodes.valueAt(i));
            }
        }
        return Collections.unmodifiableMap(view);
    }

    public List<AlienViewBackend.PresentationEntry> getCommittedPresentStack() {
        return Collections.unmodifiableList(committedPresentStack);
    }

    /* Package-private O(1) index accessors used by AlienTouchHost. */
    AmProtocol.LongSet getCommittedLazyListIds() {
        return committedLazyListIds;
    }

    AmProtocol.LongSet getCommittedScrollViewIds() {
        return committedScrollViewIds;
    }

    AmProtocol.LongSet getCommittedTextFieldIds() {
        return committedTextFieldIds;
    }

    AmProtocol.LongSet getCommittedToggleIds() {
        return committedToggleIds;
    }

    long findLazyListNodeByListId(long listId) {
        return committedListIdToNode.getOrDefault(listId, 0L);
    }

    long findTextFieldNodeByFieldId(long fieldId) {
        return committedFieldIdToNode.getOrDefault(fieldId, 0L);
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
        return validatePatch(bytes, (bytes != null) ? bytes.length : 0, AmProtocol.AM_SCALE_Q4_MIN);
    }

    /**
     * Pass 1: Decode and validate the entire AMBP v1 buffer against a shadow overlay
     * of the committed tree at the live displayScaleQ4. Never mutates committed
     * shadow state or AlienViewBackend.
     */
    public ValidatedPatch validatePatch(byte[] bytes, int displayScaleQ4) {
        return validatePatch(bytes, (bytes != null) ? bytes.length : 0, displayScaleQ4);
    }

    /** Pass 1 validation over bytes[0..length) (zero-copy scratch buffer overload). */
    public ValidatedPatch validatePatch(byte[] bytes, int length, int displayScaleQ4) {
        if (applying) throw new PatchValidationException("Cannot validate during patch application");
        if (displayScaleQ4 < AmProtocol.AM_SCALE_Q4_MIN || displayScaleQ4 > AmProtocol.AM_SCALE_Q4_MAX) {
            throw new PatchValidationException("Invalid displayScaleQ4: " + displayScaleQ4);
        }
        if (bytes == null || length < AmProtocol.AM_AMBP_HDR_SIZE || length > bytes.length) {
            throw new PatchValidationException("AMBP buffer truncated (< 20 bytes)");
        }
        if (length > AmProtocol.AM_PATCH_BUF_BYTES) {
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
        if (opCount > (length - AmProtocol.AM_AMBP_HDR_SIZE) / 2) {
            throw new PatchValidationException("AMBP op_count cannot fit in payload");
        }
        PatchHeader hdr = new PatchHeader(flags, viewEpoch, frameSeq, opCount);
        boolean isFullReset = hdr.isFullReset();

        /* Sol H-1: Freshness validation BEFORE constructing candidate shadow overlay. */
        if (isFullReset) {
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

        final AmProtocol.LongObjMap<ShadowNode> baseNodes = isFullReset ? null : committedNodes;
        AmProtocol.LongObjMap<ShadowNode> stagedNodes = isFullReset
            ? new AmProtocol.LongObjMap<ShadowNode>(Math.max(8, opCount / 3))
            : null;

        long shadowRoot = isFullReset ? 0L : committedRootId;
        List<AlienViewBackend.PresentationEntry> shadowPresent = isFullReset
            ? Collections.<AlienViewBackend.PresentationEntry>emptyList()
            : committedPresentStack;
        AmProtocol.LongSet shadowPresentRoots = isFullReset ? null : committedPresentRoots;
        boolean presentChanged = isFullReset;

        /* Lazy per-patch side tables: allocated ONLY when an op actually needs them. */
        AmProtocol.LongLongMap stagedFieldIds = null;
        AmProtocol.LongLongMap stagedListIds = null;
        AmProtocol.LongSet createdLazyListIds = null;
        AmProtocol.LongSet createdScrollViewIds = null;
        AmProtocol.LongSet roleCheckIds = null;
        AmProtocol.LongObjMap<ParsedOp> textOps = null;
        AmProtocol.LongObjMap<ParsedOp> textRevOps = null;
        AmProtocol.LongSet listWindowUpdated = null;
        AmProtocol.LongSet listFrameHChanged = null;
        AmProtocol.LongSet rebasedLists = null;
        AmProtocol.LongSet destroyedIds = null;
        AmProtocol.LongObjMap<long[]> scrollToTargets = null;
        AmProtocol.LongSet wave3CheckIds = null;
        final boolean isWave3 = (profile == AmProtocol.PROFILE_WAVE3_V1);

        int incCounter = isFullReset ? 1 : this.nextIncarnation;
        final boolean usePool = !scratchInUse && opCount > 0 && opCount <= OP_POOL_MAX_RETAIN;
        ParsedOp[] ops = acquireOpArray(usePool, opCount);
        int pos = AmProtocol.AM_AMBP_HDR_SIZE;
        try {
        for (int i = 0; i < opCount; i++) {
            requireBytes(length, pos, 1, "opcode");
            int opcode = AmProtocol.rdU8(bytes, pos);
            pos += 1;

            switch (opcode) {
                case AmProtocol.OP_CREATE: {
                    requireBytes(length, pos, 5, "OP_CREATE");
                    long nodeId = AmProtocol.rdU32(bytes, pos);
                    int kind = AmProtocol.rdU8(bytes, pos + 4);
                    pos += 5;
                    if (nodeId == 0L) {
                        throw new PatchValidationException("OP_CREATE: node_id == 0");
                    }
                    if (overlayGet(baseNodes, stagedNodes, nodeId) != null) {
                        throw new PatchValidationException("OP_CREATE: duplicate live node_id " + nodeId);
                    }
                    if (baseNodes != null && baseNodes.containsKey(nodeId)) {
                        throw new PatchValidationException(
                            "OP_CREATE: cannot reuse pre-existing node_id " + nodeId + " within same view epoch");
                    }
                    if (!AmProtocol.isProfileViewAdmitted(profile, kind)) {
                        throw new PatchValidationException(
                            "OP_CREATE: invalid view kind " + AmProtocol.viewKindName(kind));
                    }
                    int inc = ++incCounter;
                    ShadowNode created = new ShadowNode(nodeId, kind, inc);
                    if (stagedNodes == null) {
                        stagedNodes = new AmProtocol.LongObjMap<ShadowNode>(Math.min(opCount + 4, 64));
                    }
                    stagedNodes.put(nodeId, created);
                    if (kind == AmProtocol.VIEW_LAZY_LIST) {
                        if (createdLazyListIds == null) createdLazyListIds = new AmProtocol.LongSet(4);
                        createdLazyListIds.add(nodeId);
                    } else if (kind == AmProtocol.VIEW_SCROLL_VIEW) {
                        if (createdScrollViewIds == null) createdScrollViewIds = new AmProtocol.LongSet(4);
                        createdScrollViewIds.add(nodeId);
                    }
                    ParsedOp op = ops[i];
                    op.reset(opcode);
                    op.incarnation = inc;
                    op.a = nodeId;
                    op.i0 = kind;
                    ops[i] = op;
                    break;
                }

                case AmProtocol.OP_SET_ROOT: {
                    requireBytes(length, pos, 4, "OP_SET_ROOT");
                    long nodeId = AmProtocol.rdU32(bytes, pos);
                    pos += 4;
                    if (shadowRoot != 0L && baseNodes != null && baseNodes.containsKey(shadowRoot)) {
                        if (roleCheckIds == null) roleCheckIds = new AmProtocol.LongSet(8);
                        roleCheckIds.add(shadowRoot);
                    }
                    if (nodeId != 0L) {
                        ShadowNode n = requireOverlayNode(baseNodes, stagedNodes, nodeId, "OP_SET_ROOT");
                        int prevRole = initialRoleOf(isFullReset, nodeId);
                        if (prevRole >= 0 && prevRole != ROLE_MAIN_ROOT) {
                            throw new PatchValidationException(
                                "OP_SET_ROOT: cross-role identity reuse on pre-existing node " + nodeId);
                        }
                        if (n.parentId != 0L) {
                            throw new PatchValidationException("OP_SET_ROOT: node " + nodeId + " is attached as a child");
                        }
                        if (shadowPresentRoots != null && shadowPresentRoots.contains(nodeId)) {
                            throw new PatchValidationException("OP_SET_ROOT: node " + nodeId + " is a presentation root");
                        }
                        if (prevRole >= 0) {
                            if (roleCheckIds == null) roleCheckIds = new AmProtocol.LongSet(8);
                            roleCheckIds.add(nodeId);
                        }
                    }
                    shadowRoot = nodeId;
                    ParsedOp op = ops[i];
                    op.reset(opcode);
                    op.a = nodeId;
                    ops[i] = op;
                    break;
                }

                case AmProtocol.OP_PRESENT_STACK: {
                    requireBytes(length, pos, 1, "OP_PRESENT_STACK depth");
                    int depth = AmProtocol.rdU8(bytes, pos);
                    pos += 1;
                    if (depth > AmProtocol.AM_MAX_PRESENT_DEPTH) {
                        throw new PatchValidationException(
                            "OP_PRESENT_STACK: depth " + depth + " exceeds cap " + AmProtocol.AM_MAX_PRESENT_DEPTH);
                    }
                    if (baseNodes != null && shadowPresentRoots != null && !shadowPresentRoots.isEmpty()) {
                        if (roleCheckIds == null) roleCheckIds = new AmProtocol.LongSet(8);
                        if (isWave3 && wave3CheckIds == null) wave3CheckIds = new AmProtocol.LongSet(8);
                        int pCap = shadowPresentRoots.capacity();
                        for (int pi = 0; pi < pCap; pi++) {
                            if (shadowPresentRoots.isSlotOccupied(pi)) {
                                long oldRoot = shadowPresentRoots.keyAt(pi);
                                if (baseNodes.containsKey(oldRoot)) {
                                    roleCheckIds.add(oldRoot);
                                }
                                if (isWave3) {
                                    wave3CheckIds.add(oldRoot);
                                }
                            }
                        }
                    }
                    AlienViewBackend.PresentationEntry[] entries =
                        new AlienViewBackend.PresentationEntry[depth];
                    AmProtocol.LongSet seenRoots = (depth > 0) ? new AmProtocol.LongSet(depth + 2) : null;
                    AmProtocol.LongSet seenScreens = (depth > 0) ? new AmProtocol.LongSet(depth + 2) : null;
                    for (int k = 0; k < depth; k++) {
                        requireBytes(length, pos, 11, "OP_PRESENT_STACK entry");
                        long screenId = AmProtocol.rdU32(bytes, pos);
                        long rootNodeId = AmProtocol.rdU32(bytes, pos + 4);
                        int presKind = AmProtocol.rdU8(bytes, pos + 8);
                        int titleLen = AmProtocol.rdU16(bytes, pos + 9);
                        pos += 11;
                        if (presKind < AmProtocol.PRES_NAV || presKind > AmProtocol.PRES_ALERT) {
                            throw new PatchValidationException("OP_PRESENT_STACK: invalid pres_kind " + presKind);
                        }
                        requireBytes(length, pos, titleLen, "OP_PRESENT_STACK title");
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
                        ShadowNode rootNode = requireOverlayNode(baseNodes, stagedNodes, rootNodeId, "OP_PRESENT_STACK root");
                        int prevRole = initialRoleOf(isFullReset, rootNodeId);
                        if (prevRole >= 0 && prevRole != ROLE_PRES_ROOT) {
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
                        if (prevRole >= 0) {
                            if (roleCheckIds == null) roleCheckIds = new AmProtocol.LongSet(8);
                            roleCheckIds.add(rootNodeId);
                        }
                        entries[k] = new AlienViewBackend.PresentationEntry(
                            screenId, rootNodeId, presKind, title);
                    }
                    if (depth == 0) {
                        shadowPresent = Collections.<AlienViewBackend.PresentationEntry>emptyList();
                        shadowPresentRoots = null;
                    } else {
                        List<AlienViewBackend.PresentationEntry> nextPres =
                            new ArrayList<AlienViewBackend.PresentationEntry>(depth);
                        for (int k = 0; k < depth; k++) {
                            nextPres.add(entries[k]);
                        }
                        shadowPresent = nextPres;
                        shadowPresentRoots = seenRoots;
                    }
                    presentChanged = true;
                    ParsedOp op = ops[i];
                    op.reset(opcode);
                    op.aux = entries;
                    ops[i] = op;
                    break;
                }

                case AmProtocol.OP_REMOVE_CHILD: {
                    requireBytes(length, pos, 8, "OP_REMOVE_CHILD");
                    long parentId = AmProtocol.rdU32(bytes, pos);
                    long childId = AmProtocol.rdU32(bytes, pos + 4);
                    pos += 8;
                    if (stagedNodes == null) {
                        stagedNodes = new AmProtocol.LongObjMap<ShadowNode>(Math.min(opCount + 4, 64));
                    }
                    ShadowNode parent = requireOverlayNodeMut(baseNodes, stagedNodes, parentId, "OP_REMOVE_CHILD parent");
                    ShadowNode child = requireOverlayNodeMut(baseNodes, stagedNodes, childId, "OP_REMOVE_CHILD child");
                    if (child.parentId != parentId || !parent.children.remove(Long.valueOf(childId))) {
                        throw new PatchValidationException(
                            "OP_REMOVE_CHILD: child " + childId + " not attached to parent " + parentId);
                    }
                    child.parentId = 0L;
                    if (baseNodes != null && baseNodes.containsKey(childId)) {
                        if (roleCheckIds == null) roleCheckIds = new AmProtocol.LongSet(8);
                        roleCheckIds.add(childId);
                    }
                    ParsedOp op = ops[i];
                    op.reset(opcode);
                    op.a = parentId;
                    op.b = childId;
                    ops[i] = op;
                    break;
                }

                case AmProtocol.OP_DESTROY: {
                    requireBytes(length, pos, 4, "OP_DESTROY");
                    long nodeId = AmProtocol.rdU32(bytes, pos);
                    pos += 4;
                    ShadowNode n = requireOverlayNode(baseNodes, stagedNodes, nodeId, "OP_DESTROY");
                    if (n.parentId != 0L) {
                        throw new PatchValidationException("OP_DESTROY: node " + nodeId + " still has parent " + n.parentId);
                    }
                    if (!n.children.isEmpty()) {
                        throw new PatchValidationException("OP_DESTROY: node " + nodeId + " still has children");
                    }
                    if (nodeId == shadowRoot) {
                        throw new PatchValidationException("OP_DESTROY: cannot destroy active root " + nodeId);
                    }
                    if (shadowPresentRoots != null && shadowPresentRoots.contains(nodeId)) {
                        throw new PatchValidationException("OP_DESTROY: cannot destroy active presentation root " + nodeId);
                    }
                    if (n.kind == AmProtocol.VIEW_TEXT_FIELD && n.fieldId != 0L) {
                        if (stagedFieldIds == null) stagedFieldIds = new AmProtocol.LongLongMap(8);
                        stagedFieldIds.put(n.fieldId, -1L);
                    } else if (n.kind == AmProtocol.VIEW_LAZY_LIST && n.listId != 0L) {
                        if (stagedListIds == null) stagedListIds = new AmProtocol.LongLongMap(8);
                        stagedListIds.put(n.listId, -1L);
                    }
                    if (stagedNodes == null) {
                        stagedNodes = new AmProtocol.LongObjMap<ShadowNode>(Math.min(opCount + 4, 64));
                    }
                    stagedNodes.put(nodeId, DELETED_SENTINEL);
                    if (destroyedIds == null) destroyedIds = new AmProtocol.LongSet(8);
                    destroyedIds.add(nodeId);
                    /* Clear per-id Pass 1 evidence so a later OP_CREATE of this id in a FULL_RESET
                     * patch starts completely clean (Neon MEDIUM-1). */
                    if (textOps != null) skipTextOp(textOps.remove(nodeId));
                    if (textRevOps != null) skipTextOp(textRevOps.remove(nodeId));
                    if (scrollToTargets != null) scrollToTargets.remove(nodeId);
                    if (listFrameHChanged != null) listFrameHChanged.remove(nodeId);
                    if (listWindowUpdated != null) listWindowUpdated.remove(nodeId);
                    if (rebasedLists != null) rebasedLists.remove(nodeId);
                    ParsedOp op = ops[i];
                    op.reset(opcode);
                    op.a = nodeId;
                    ops[i] = op;
                    break;
                }

                case AmProtocol.OP_MOVE_CHILD: {
                    requireBytes(length, pos, 12, "OP_MOVE_CHILD");
                    long parentId = AmProtocol.rdU32(bytes, pos);
                    long childId = AmProtocol.rdU32(bytes, pos + 4);
                    long targetIdxLong = AmProtocol.rdU32(bytes, pos + 8);
                    pos += 12;
                    if (stagedNodes == null) {
                        stagedNodes = new AmProtocol.LongObjMap<ShadowNode>(Math.min(opCount + 4, 64));
                    }
                    ShadowNode parent = requireOverlayNodeMut(baseNodes, stagedNodes, parentId, "OP_MOVE_CHILD parent");
                    ShadowNode child = requireOverlayNode(baseNodes, stagedNodes, childId, "OP_MOVE_CHILD child");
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
                    ParsedOp op = ops[i];
                    op.reset(opcode);
                    op.a = parentId;
                    op.b = childId;
                    op.i0 = targetIdx;
                    ops[i] = op;
                    break;
                }

                case AmProtocol.OP_INSERT_CHILD: {
                    requireBytes(length, pos, 12, "OP_INSERT_CHILD");
                    long parentId = AmProtocol.rdU32(bytes, pos);
                    long childId = AmProtocol.rdU32(bytes, pos + 4);
                    long indexLong = AmProtocol.rdU32(bytes, pos + 8);
                    pos += 12;
                    if (stagedNodes == null) {
                        stagedNodes = new AmProtocol.LongObjMap<ShadowNode>(Math.min(opCount + 4, 64));
                    }
                    ShadowNode parent = requireOverlayNodeMut(baseNodes, stagedNodes, parentId, "OP_INSERT_CHILD parent");
                    ShadowNode child = requireOverlayNodeMut(baseNodes, stagedNodes, childId, "OP_INSERT_CHILD child");
                    int prevChildRole = initialRoleOf(isFullReset, childId);
                    if (prevChildRole >= 0 && prevChildRole != ROLE_CHILD) {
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
                    if (shadowPresentRoots != null && shadowPresentRoots.contains(childId)) {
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
                        ShadowNode anc = overlayGet(baseNodes, stagedNodes, cur);
                        cur = (anc != null) ? anc.parentId : 0L;
                    }
                    int subDepth = subtreeDepth(baseNodes, stagedNodes, childId, 0);
                    if (ancestorDepth + subDepth > AmProtocol.AM_MAX_TREE_DEPTH) {
                        throw new PatchValidationException("OP_INSERT_CHILD: combined subtree depth exceeds 256");
                    }

                    int idx = (int) indexLong;
                    parent.children.add(idx, childId);
                    child.parentId = parentId;
                    if (prevChildRole >= 0) {
                        if (roleCheckIds == null) roleCheckIds = new AmProtocol.LongSet(8);
                        roleCheckIds.add(childId);
                    }
                    ParsedOp op = ops[i];
                    op.reset(opcode);
                    op.a = parentId;
                    op.b = childId;
                    op.i0 = idx;
                    ops[i] = op;
                    break;
                }

                case AmProtocol.OP_SET_PROP_I32: {
                    requireBytes(length, pos, 10, "OP_SET_PROP_I32");
                    long nodeId = AmProtocol.rdU32(bytes, pos);
                    int propId = AmProtocol.rdU16(bytes, pos + 4);
                    int val = AmProtocol.rdI32(bytes, pos + 6);
                    pos += 10;
                    ShadowNode node = requireOverlayNode(baseNodes, stagedNodes, nodeId, "OP_SET_PROP_I32");
                    if (!AmProtocol.isProfileI32Prop(profile, propId)) {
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
                            long existingOwner = overlayFieldIdOwner(isFullReset, stagedFieldIds, fid);
                            if (existingOwner > 0L && existingOwner != nodeId) {
                                throw new PatchValidationException("OP_SET_PROP_I32: duplicate TEXT_FIELD field_id " + fid);
                            }
                            if (node.fieldId != fid) {
                                if (stagedNodes == null) {
                                    stagedNodes = new AmProtocol.LongObjMap<ShadowNode>(Math.min(opCount + 4, 64));
                                }
                                ShadowNode mut = requireOverlayNodeMut(baseNodes, stagedNodes, nodeId, "OP_SET_PROP_I32");
                                mut.fieldId = fid;
                            }
                            if (stagedFieldIds == null) stagedFieldIds = new AmProtocol.LongLongMap(8);
                            stagedFieldIds.put(fid, nodeId);
                        } else if (propId == AmProtocol.PROP_TEXT_REV) {
                            if (stagedNodes == null) {
                                stagedNodes = new AmProtocol.LongObjMap<ShadowNode>(Math.min(opCount + 4, 64));
                            }
                            ShadowNode mut = requireOverlayNodeMut(baseNodes, stagedNodes, nodeId, "OP_SET_PROP_I32");
                            mut.textRev = val & 0xFFFFFFFFL;
                        }
                    } else if (node.kind == AmProtocol.VIEW_SCROLL_VIEW && propId == AmProtocol.PROP_SCROLL_CONTENT_H) {
                        if (node.scrollContentHQ4 != val) {
                            if (stagedNodes == null) {
                                stagedNodes = new AmProtocol.LongObjMap<ShadowNode>(Math.min(opCount + 4, 64));
                            }
                            ShadowNode mut = requireOverlayNodeMut(baseNodes, stagedNodes, nodeId, "OP_SET_PROP_I32");
                            mut.scrollContentHQ4 = val;
                        }
                    } else if (node.kind == AmProtocol.VIEW_TOGGLE && propId == AmProtocol.PROP_CHECKED) {
                        boolean ck = (val != 0);
                        if (node.checked != ck) {
                            if (stagedNodes == null) {
                                stagedNodes = new AmProtocol.LongObjMap<ShadowNode>(Math.min(opCount + 4, 64));
                            }
                            ShadowNode mut = requireOverlayNodeMut(baseNodes, stagedNodes, nodeId, "OP_SET_PROP_I32");
                            mut.checked = ck;
                        }
                    }
                    if (isWave3 && (propId == AmProtocol.PROP_IMAGE_FIT
                            || propId == AmProtocol.PROP_IMAGE_ASPECT_Q4
                            || propId == AmProtocol.PROP_REFRESHING
                            || propId == AmProtocol.PROP_NAV_TRANSITION
                            || propId == AmProtocol.PROP_A11Y_TRAITS
                            || propId == AmProtocol.PROP_ENABLED)) {
                        if ((propId == AmProtocol.PROP_IMAGE_FIT || propId == AmProtocol.PROP_IMAGE_ASPECT_Q4)
                                && node.kind != AmProtocol.VIEW_IMAGE) {
                            throw new PatchValidationException(
                                "OP_SET_PROP_I32: Wave 3 IMAGE prop " + propId + " on non-IMAGE node " + nodeId);
                        }
                        if (propId == AmProtocol.PROP_REFRESHING
                                && node.kind != AmProtocol.VIEW_SCROLL_VIEW
                                && node.kind != AmProtocol.VIEW_LAZY_LIST) {
                            throw new PatchValidationException(
                                "OP_SET_PROP_I32: Wave 3 PROP_REFRESHING on non-scroll node " + nodeId);
                        }
                        if (stagedNodes == null) {
                            stagedNodes = new AmProtocol.LongObjMap<ShadowNode>(Math.min(opCount + 4, 64));
                        }
                        ShadowNode mut = requireOverlayNodeMut(baseNodes, stagedNodes, nodeId, "OP_SET_PROP_I32");
                        if (propId == AmProtocol.PROP_IMAGE_FIT) mut.imageFit = val;
                        else if (propId == AmProtocol.PROP_IMAGE_ASPECT_Q4) mut.imageAspectQ4 = val;
                        else if (propId == AmProtocol.PROP_REFRESHING) mut.refreshing = (val != 0);
                        else if (propId == AmProtocol.PROP_NAV_TRANSITION) mut.navTransition = val;
                        else if (propId == AmProtocol.PROP_A11Y_TRAITS) mut.a11yTraits = val;
                        else if (propId == AmProtocol.PROP_ENABLED) mut.enabled = (val != 0);
                        if (wave3CheckIds == null) wave3CheckIds = new AmProtocol.LongSet(8);
                        wave3CheckIds.add(nodeId);
                    }
                    ParsedOp op = ops[i];
                    op.reset(opcode);
                    op.a = nodeId;
                    op.i0 = propId;
                    op.i1 = val;
                    if (node.kind == AmProtocol.VIEW_TEXT_FIELD && propId == AmProtocol.PROP_TEXT_REV) {
                        if (textRevOps == null) textRevOps = new AmProtocol.LongObjMap<ParsedOp>(4);
                        skipTextOp(textRevOps.put(nodeId, op));
                    }
                    ops[i] = op;
                    break;
                }

                case AmProtocol.OP_SET_PROP_STR: {
                    requireBytes(length, pos, 8, "OP_SET_PROP_STR");
                    long nodeId = AmProtocol.rdU32(bytes, pos);
                    int propId = AmProtocol.rdU16(bytes, pos + 4);
                    int len = AmProtocol.rdU16(bytes, pos + 6);
                    pos += 8;
                    ShadowNode node = requireOverlayNode(baseNodes, stagedNodes, nodeId, "OP_SET_PROP_STR");
                    if (!AmProtocol.isProfileStrProp(profile, propId)) {
                        throw new PatchValidationException("OP_SET_PROP_STR: unsupported prop_id " + propId);
                    }
                    requireBytes(length, pos, len, "OP_SET_PROP_STR utf8");
                    String decoded;
                    try {
                        decoded = AmProtocol.decodeUtf8Strict(bytes, pos, len);
                    } catch (IllegalArgumentException e) {
                        throw new PatchValidationException("OP_SET_PROP_STR: invalid UTF-8");
                    }
                    pos += len;
                    ParsedOp op = ops[i];
                    op.reset(opcode);
                    op.a = nodeId;
                    op.i0 = propId;
                    op.aux = decoded;
                    if (node.kind == AmProtocol.VIEW_TEXT_FIELD && propId == AmProtocol.PROP_TEXT) {
                        if (textOps == null) textOps = new AmProtocol.LongObjMap<ParsedOp>(4);
                        skipTextOp(textOps.put(nodeId, op));
                        if (stagedNodes == null) {
                            stagedNodes = new AmProtocol.LongObjMap<ShadowNode>(Math.min(opCount + 4, 64));
                        }
                        ShadowNode mut = requireOverlayNodeMut(baseNodes, stagedNodes, nodeId, "OP_SET_PROP_STR");
                        mut.text = decoded;
                    }
                    if (isWave3 && (propId == AmProtocol.PROP_ASSET_ID
                            || propId == AmProtocol.PROP_IMAGE_URI
                            || propId == AmProtocol.PROP_IMAGE_PLACEHOLDER
                            || propId == AmProtocol.PROP_A11Y_LABEL
                            || propId == AmProtocol.PROP_A11Y_ROLE)) {
                        if ((propId == AmProtocol.PROP_ASSET_ID
                                || propId == AmProtocol.PROP_IMAGE_URI
                                || propId == AmProtocol.PROP_IMAGE_PLACEHOLDER)
                                && node.kind != AmProtocol.VIEW_IMAGE) {
                            throw new PatchValidationException(
                                "OP_SET_PROP_STR: Wave 3 IMAGE prop " + propId + " on non-IMAGE node " + nodeId);
                        }
                        if (stagedNodes == null) {
                            stagedNodes = new AmProtocol.LongObjMap<ShadowNode>(Math.min(opCount + 4, 64));
                        }
                        ShadowNode mut = requireOverlayNodeMut(baseNodes, stagedNodes, nodeId, "OP_SET_PROP_STR");
                        if (propId == AmProtocol.PROP_ASSET_ID) mut.assetId = decoded;
                        else if (propId == AmProtocol.PROP_IMAGE_URI) mut.imageUri = decoded;
                        else if (propId == AmProtocol.PROP_IMAGE_PLACEHOLDER) mut.imagePlaceholder = decoded;
                        else if (propId == AmProtocol.PROP_A11Y_LABEL) mut.a11yLabel = decoded;
                        else if (propId == AmProtocol.PROP_A11Y_ROLE) mut.a11yRole = decoded;
                        if (wave3CheckIds == null) wave3CheckIds = new AmProtocol.LongSet(8);
                        wave3CheckIds.add(nodeId);
                    }
                    ops[i] = op;
                    break;
                }

                case AmProtocol.OP_UNSET_PROP: {
                    requireBytes(length, pos, 6, "OP_UNSET_PROP");
                    long nodeId = AmProtocol.rdU32(bytes, pos);
                    int propId = AmProtocol.rdU16(bytes, pos + 4);
                    pos += 6;
                    ShadowNode node = requireOverlayNode(baseNodes, stagedNodes, nodeId, "OP_UNSET_PROP");
                    if (!AmProtocol.isProfileI32Prop(profile, propId)
                            && !AmProtocol.isProfileStrProp(profile, propId)) {
                        throw new PatchValidationException("OP_UNSET_PROP: unsupported prop_id " + propId);
                    }
                    if (node.kind == AmProtocol.VIEW_NATIVE && propId == AmProtocol.PROP_NATIVE_KIND) {
                        throw new PatchValidationException(
                            "OP_UNSET_PROP: forbidden for immutable PROP_NATIVE_KIND on VIEW_NATIVE " + nodeId);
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
                        if (node.scrollContentHQ4 != 0) {
                            if (stagedNodes == null) {
                                stagedNodes = new AmProtocol.LongObjMap<ShadowNode>(Math.min(opCount + 4, 64));
                            }
                            ShadowNode mut = requireOverlayNodeMut(baseNodes, stagedNodes, nodeId, "OP_UNSET_PROP");
                            mut.scrollContentHQ4 = 0;
                        }
                    } else if (node.kind == AmProtocol.VIEW_TOGGLE && propId == AmProtocol.PROP_CHECKED) {
                        if (node.checked) {
                            if (stagedNodes == null) {
                                stagedNodes = new AmProtocol.LongObjMap<ShadowNode>(Math.min(opCount + 4, 64));
                            }
                            ShadowNode mut = requireOverlayNodeMut(baseNodes, stagedNodes, nodeId, "OP_UNSET_PROP");
                            mut.checked = false;
                        }
                    }
                    if (isWave3 && (propId == AmProtocol.PROP_IMAGE_FIT
                            || propId == AmProtocol.PROP_IMAGE_ASPECT_Q4
                            || propId == AmProtocol.PROP_REFRESHING
                            || propId == AmProtocol.PROP_NAV_TRANSITION
                            || propId == AmProtocol.PROP_A11Y_TRAITS
                            || propId == AmProtocol.PROP_ENABLED
                            || propId == AmProtocol.PROP_ASSET_ID
                            || propId == AmProtocol.PROP_IMAGE_URI
                            || propId == AmProtocol.PROP_IMAGE_PLACEHOLDER
                            || propId == AmProtocol.PROP_A11Y_LABEL
                            || propId == AmProtocol.PROP_A11Y_ROLE)) {
                        if (stagedNodes == null) {
                            stagedNodes = new AmProtocol.LongObjMap<ShadowNode>(Math.min(opCount + 4, 64));
                        }
                        ShadowNode mut = requireOverlayNodeMut(baseNodes, stagedNodes, nodeId, "OP_UNSET_PROP");
                        if (propId == AmProtocol.PROP_IMAGE_FIT) mut.imageFit = 0;
                        else if (propId == AmProtocol.PROP_IMAGE_ASPECT_Q4) mut.imageAspectQ4 = 0;
                        else if (propId == AmProtocol.PROP_REFRESHING) mut.refreshing = false;
                        else if (propId == AmProtocol.PROP_NAV_TRANSITION) mut.navTransition = 0;
                        else if (propId == AmProtocol.PROP_A11Y_TRAITS) mut.a11yTraits = 0;
                        else if (propId == AmProtocol.PROP_ENABLED) mut.enabled = true;
                        else if (propId == AmProtocol.PROP_ASSET_ID) mut.assetId = "";
                        else if (propId == AmProtocol.PROP_IMAGE_URI) mut.imageUri = "";
                        else if (propId == AmProtocol.PROP_IMAGE_PLACEHOLDER) mut.imagePlaceholder = "";
                        else if (propId == AmProtocol.PROP_A11Y_LABEL) mut.a11yLabel = "";
                        else if (propId == AmProtocol.PROP_A11Y_ROLE) mut.a11yRole = "";
                        if (wave3CheckIds == null) wave3CheckIds = new AmProtocol.LongSet(8);
                        wave3CheckIds.add(nodeId);
                    }
                    ParsedOp op = ops[i];
                    op.reset(opcode);
                    op.a = nodeId;
                    op.i0 = propId;
                    ops[i] = op;
                    break;
                }

                case AmProtocol.OP_BIND_EVENT: {
                    requireBytes(length, pos, 9, "OP_BIND_EVENT");
                    long nodeId = AmProtocol.rdU32(bytes, pos);
                    int evKind = AmProtocol.rdU8(bytes, pos + 4);
                    long handlerId = AmProtocol.rdU32(bytes, pos + 5);
                    pos += 9;
                    if (stagedNodes == null) {
                        stagedNodes = new AmProtocol.LongObjMap<ShadowNode>(Math.min(opCount + 4, 64));
                    }
                    ShadowNode node = requireOverlayNodeMut(baseNodes, stagedNodes, nodeId, "OP_BIND_EVENT");
                    boolean bindOk = isWave3
                        ? AmProtocol.isWave3EventBindable(node.kind, evKind)
                        : AmProtocol.isProfileEventBindable(profile, node.kind, evKind);
                    if (!bindOk) {
                        throw new PatchValidationException("OP_BIND_EVENT: invalid ev_kind " + evKind);
                    }
                    node.setBinding(evKind, handlerId);
                    if (isWave3 && evKind == AmProtocol.EV_REFRESH) {
                        if (wave3CheckIds == null) wave3CheckIds = new AmProtocol.LongSet(8);
                        wave3CheckIds.add(nodeId);
                    }
                    ParsedOp op = ops[i];
                    op.reset(opcode);
                    op.a = nodeId;
                    op.b = handlerId;
                    op.i0 = evKind;
                    ops[i] = op;
                    break;
                }

                case AmProtocol.OP_SET_FRAME: {
                    requireBytes(length, pos, 20, "OP_SET_FRAME");
                    long nodeId = AmProtocol.rdU32(bytes, pos);
                    int xQ4 = AmProtocol.rdI32(bytes, pos + 4);
                    int yQ4 = AmProtocol.rdI32(bytes, pos + 8);
                    int wQ4 = AmProtocol.rdI32(bytes, pos + 12);
                    int hQ4 = AmProtocol.rdI32(bytes, pos + 16);
                    pos += 20;
                    ShadowNode node = requireOverlayNode(baseNodes, stagedNodes, nodeId, "OP_SET_FRAME");
                    if (xQ4 < AmProtocol.AM_Q4_COORD_MIN || xQ4 > AmProtocol.AM_Q4_COORD_MAX ||
                        yQ4 < AmProtocol.AM_Q4_COORD_MIN || yQ4 > AmProtocol.AM_Q4_COORD_MAX ||
                        wQ4 < 0 || wQ4 > AmProtocol.AM_Q4_COORD_MAX ||
                        hQ4 < 0 || hQ4 > AmProtocol.AM_Q4_COORD_MAX) {
                        throw new PatchValidationException("OP_SET_FRAME: frame coordinates/sizes out of q4 bounds");
                    }
                    if (!node.hasFrame || node.xQ4 != xQ4 || node.yQ4 != yQ4
                            || node.wQ4 != wQ4 || node.hQ4 != hQ4) {
                        if (node.kind == AmProtocol.VIEW_LAZY_LIST && node.hasFrame && node.hQ4 != hQ4) {
                            if (listFrameHChanged == null) listFrameHChanged = new AmProtocol.LongSet(4);
                            listFrameHChanged.add(nodeId);
                        }
                        if (stagedNodes == null) {
                            stagedNodes = new AmProtocol.LongObjMap<ShadowNode>(Math.min(opCount + 4, 64));
                        }
                        ShadowNode mut = requireOverlayNodeMut(baseNodes, stagedNodes, nodeId, "OP_SET_FRAME");
                        mut.xQ4 = xQ4;
                        mut.yQ4 = yQ4;
                        mut.wQ4 = wQ4;
                        mut.hQ4 = hQ4;
                        mut.hasFrame = true;
                        node = mut;
                    }
                    ParsedOp op = ops[i];
                    op.reset(opcode);
                    op.incarnation = node.incarnation;
                    op.a = nodeId;
                    op.i0 = xQ4;
                    op.i1 = yQ4;
                    op.i2 = wQ4;
                    op.i3 = hQ4;
                    ops[i] = op;
                    break;
                }

                case AmProtocol.OP_LIST_WINDOW: {
                    requireBytes(length, pos, 56, "OP_LIST_WINDOW");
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

                    if (stagedNodes == null) {
                        stagedNodes = new AmProtocol.LongObjMap<ShadowNode>(Math.min(opCount + 4, 64));
                    }
                    ShadowNode node = requireOverlayNodeMut(baseNodes, stagedNodes, nodeId, "OP_LIST_WINDOW");
                    if (node.kind != AmProtocol.VIEW_LAZY_LIST) {
                        throw new PatchValidationException("OP_LIST_WINDOW: target " + nodeId + " is not LAZY_LIST");
                    }
                    if (listId == 0L) {
                        throw new PatchValidationException("OP_LIST_WINDOW: list_id == 0");
                    }
                    if (node.listId != 0L && node.listId != listId) {
                        throw new PatchValidationException("OP_LIST_WINDOW: list_id is immutable on node " + nodeId);
                    }
                    long existingOwner = overlayListIdOwner(isFullReset, stagedListIds, listId);
                    if (existingOwner > 0L && existingOwner != nodeId) {
                        throw new PatchValidationException("OP_LIST_WINDOW: duplicate live list_id " + listId);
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
                        if (rebasedLists == null) rebasedLists = new AmProtocol.LongSet(4);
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
                    if (stagedListIds == null) stagedListIds = new AmProtocol.LongLongMap(8);
                    stagedListIds.put(listId, nodeId);
                    if (listWindowUpdated == null) listWindowUpdated = new AmProtocol.LongSet(4);
                    listWindowUpdated.add(nodeId);

                    ParsedOp op = ops[i];
                    op.reset(opcode);
                    op.incarnation = node.incarnation;
                    op.a = nodeId;
                    op.b = listId;
                    op.i0 = itemHQ4;
                    op.aux = new ListWindowData(totalItems, firstIdx, endIdx, logicalBaseYQ4,
                        windowOriginYQ4, scrollGen, restoreScrollYQ4, jumpSeq);
                    ops[i] = op;
                    break;
                }

                case AmProtocol.OP_SCROLL_TO: {
                    requireBytes(length, pos, 16, "OP_SCROLL_TO");
                    long nodeId = AmProtocol.rdU32(bytes, pos);
                    long targetYQ4 = AmProtocol.rdI64(bytes, pos + 4);
                    long jumpSeq = AmProtocol.rdU32(bytes, pos + 12);
                    pos += 16;
                    if (stagedNodes == null) {
                        stagedNodes = new AmProtocol.LongObjMap<ShadowNode>(Math.min(opCount + 4, 64));
                    }
                    ShadowNode node = requireOverlayNodeMut(baseNodes, stagedNodes, nodeId, "OP_SCROLL_TO");
                    if (node.kind != AmProtocol.VIEW_LAZY_LIST && node.kind != AmProtocol.VIEW_SCROLL_VIEW) {
                        throw new PatchValidationException("OP_SCROLL_TO: target " + nodeId + " is not scrollable");
                    }
                    if (targetYQ4 < 0L) {
                        throw new PatchValidationException("OP_SCROLL_TO: negative target_y_q4");
                    }
                    node.committedScrollYQ4 = targetYQ4;
                    if (scrollToTargets == null) scrollToTargets = new AmProtocol.LongObjMap<long[]>(4);
                    scrollToTargets.put(nodeId, new long[]{targetYQ4, jumpSeq});
                    ParsedOp op = ops[i];
                    op.reset(opcode);
                    op.incarnation = node.incarnation;
                    op.a = nodeId;
                    op.b = targetYQ4;
                    op.c = jumpSeq;
                    ops[i] = op;
                    break;
                }

                case AmProtocol.OP_SCROLL_RESTORE: {
                    requireBytes(length, pos, 16, "OP_SCROLL_RESTORE");
                    long nodeId = AmProtocol.rdU32(bytes, pos);
                    long restoreYQ4 = AmProtocol.rdI64(bytes, pos + 4);
                    long jumpSeq = AmProtocol.rdU32(bytes, pos + 12);
                    pos += 16;
                    if (!isFullReset) {
                        throw new PatchValidationException("OP_SCROLL_RESTORE: forbidden on non-FULL_RESET frame");
                    }
                    if (stagedNodes == null) {
                        stagedNodes = new AmProtocol.LongObjMap<ShadowNode>(Math.min(opCount + 4, 64));
                    }
                    ShadowNode node = requireOverlayNodeMut(baseNodes, stagedNodes, nodeId, "OP_SCROLL_RESTORE");
                    if (node.kind != AmProtocol.VIEW_SCROLL_VIEW) {
                        throw new PatchValidationException("OP_SCROLL_RESTORE: target " + nodeId + " is not SCROLL_VIEW");
                    }
                    if (restoreYQ4 < 0L) {
                        throw new PatchValidationException("OP_SCROLL_RESTORE: negative restore_scroll_y_q4");
                    }
                    node.committedScrollYQ4 = restoreYQ4;
                    ParsedOp op = ops[i];
                    op.reset(opcode);
                    op.incarnation = node.incarnation;
                    op.a = nodeId;
                    op.b = restoreYQ4;
                    op.c = jumpSeq;
                    ops[i] = op;
                    break;
                }

                default:
                    throw new PatchValidationException("Unknown AMBP opcode 0x" + Integer.toHexString(opcode));
            }
        }

        if (pos != length) {
            throw new PatchValidationException(
                "AMBP trailing bytes: consumed " + pos + " of " + length + " bytes");
        }

        validateFinalTextPairs(textOps, textRevOps, baseNodes, stagedNodes);

        /* Role immutability check for all pre-existing nodes whose role could have changed (Sol H-4). */
        if (roleCheckIds != null) {
            int rCap = roleCheckIds.capacity();
            for (int i = 0; i < rCap; i++) {
                if (roleCheckIds.isSlotOccupied(i)) {
                    long id = roleCheckIds.keyAt(i);
                    ShadowNode node = overlayGet(baseNodes, stagedNodes, id);
                    if (node == null) {
                        continue;
                    }
                    int prevRole = initialRoleOf(isFullReset, id);
                    if (prevRole >= 0) {
                        int finalRole;
                        if (id == shadowRoot) {
                            finalRole = ROLE_MAIN_ROOT;
                        } else if (shadowPresentRoots != null && shadowPresentRoots.contains(id)) {
                            finalRole = ROLE_PRES_ROOT;
                        } else if (node.parentId != 0L) {
                            finalRole = ROLE_CHILD;
                        } else {
                            finalRole = ROLE_NONE;
                        }
                        if (finalRole != ROLE_NONE && finalRole != prevRole) {
                            throw new PatchValidationException(
                                "Cross-role identity reuse on pre-existing node " + id);
                        }
                    }
                }
            }
        }

        /* SCROLL_VIEW scale bounds check across all live SCROLL_VIEW nodes (O(#scrollViews)). */
        if (!isFullReset && !committedScrollViewIds.isEmpty()) {
            validateScrollViewsInSet(committedScrollViewIds, baseNodes, stagedNodes, displayScaleQ4);
        }
        if (createdScrollViewIds != null) {
            validateScrollViewsInSet(createdScrollViewIds, baseNodes, stagedNodes, displayScaleQ4);
        }

        /* LAZY_LIST full Pass 1 invariants across all live LAZY_LIST nodes (O(#lazyLists)). */
        long sPhys = AmProtocol.lazyPhysSurfaceQ4(displayScaleQ4);
        if (!isFullReset && !committedLazyListIds.isEmpty()) {
            if (stagedNodes == null) {
                stagedNodes = new AmProtocol.LongObjMap<ShadowNode>(4);
            }
            rebasedLists = validateLazyListsInSet(committedLazyListIds, baseNodes, stagedNodes,
                displayScaleQ4, sPhys, listFrameHChanged, listWindowUpdated, scrollToTargets, rebasedLists);
        }
        if (createdLazyListIds != null) {
            if (stagedNodes == null) {
                stagedNodes = new AmProtocol.LongObjMap<ShadowNode>(4);
            }
            rebasedLists = validateLazyListsInSet(createdLazyListIds, baseNodes, stagedNodes,
                displayScaleQ4, sPhys, listFrameHChanged, listWindowUpdated, scrollToTargets, rebasedLists);
        }

        if (isWave3 && wave3CheckIds != null && !wave3CheckIds.isEmpty()) {
            validateWave3CandidateNodes(wave3CheckIds, baseNodes, stagedNodes, shadowPresent);
        }

        return new ValidatedPatch(this, hdr, ops, opCount, baseNodes, stagedNodes, shadowRoot,
            shadowPresent, shadowPresentRoots, presentChanged, rebasedLists, listWindowUpdated,
            destroyedIds, incCounter);
        } catch (RuntimeException ex) {
            if (usePool) releaseAllScratch();
            throw ex;
        }
    }

    private void validateWave3CandidateNodes(AmProtocol.LongSet ids,
                                             AmProtocol.LongObjMap<ShadowNode> baseNodes,
                                             AmProtocol.LongObjMap<ShadowNode> stagedNodes,
                                             List<AlienViewBackend.PresentationEntry> finalPresent) {
        int cap = ids.capacity();
        for (int i = 0; i < cap; i++) {
            if (!ids.isSlotOccupied(i)) continue;
            long id = ids.keyAt(i);
            ShadowNode n = overlayGet(baseNodes, stagedNodes, id);
            if (n == null) continue;
            boolean hasImageProp = n.imageFit != 0 || n.imageAspectQ4 != 0
                || !n.assetId.isEmpty() || !n.imageUri.isEmpty() || !n.imagePlaceholder.isEmpty();
            if (hasImageProp && n.kind != AmProtocol.VIEW_IMAGE) {
                throw new PatchValidationException(
                    "Wave 3 IMAGE prop applied to non-IMAGE node " + id);
            }
            if (n.kind == AmProtocol.VIEW_IMAGE) {
                if (!n.assetId.isEmpty() && !n.imageUri.isEmpty()) {
                    throw new PatchValidationException(
                        "Wave 3 IMAGE node " + id + " sets both asset_id and image_uri");
                }
                if (!n.assetId.isEmpty() && !AlienImageUriValidator.isValidAssetId(n.assetId)) {
                    throw new PatchValidationException(
                        "Wave 3 IMAGE node " + id + " invalid asset_id");
                }
                if (!n.imagePlaceholder.isEmpty()
                        && !AlienImageUriValidator.isValidAssetId(n.imagePlaceholder)) {
                    throw new PatchValidationException(
                        "Wave 3 IMAGE node " + id + " invalid image_placeholder");
                }
                if (!n.imageUri.isEmpty()
                        && AlienImageUriValidator.canonicalImageCacheKey(n.imageUri) == null) {
                    throw new PatchValidationException(
                        "Wave 3 IMAGE node " + id + " invalid image_uri");
                }
            }
            if (n.refreshing) {
                if (n.kind != AmProtocol.VIEW_SCROLL_VIEW && n.kind != AmProtocol.VIEW_LAZY_LIST) {
                    throw new PatchValidationException(
                        "Wave 3 PROP_REFRESHING on non-scroll node " + id);
                }
                Long rh = n.bindings.get(AmProtocol.EV_REFRESH);
                if (rh == null || rh.longValue() == 0L) {
                    throw new PatchValidationException(
                        "Wave 3 PROP_REFRESHING=1 requires nonzero EV_REFRESH binding on node " + id);
                }
            }
            if (n.navTransition != 0) {
                boolean isNavRoot = false;
                if (finalPresent != null) {
                    for (int pi = 0; pi < finalPresent.size(); pi++) {
                        AlienViewBackend.PresentationEntry pe = finalPresent.get(pi);
                        if (pe.rootNodeId == id && pe.presKind == AmProtocol.PRES_NAV) {
                            isNavRoot = true;
                            break;
                        }
                    }
                }
                if (!isNavRoot) {
                    throw new PatchValidationException(
                        "Wave 3 PROP_NAV_TRANSITION valid only on PRES_NAV presentation root " + id);
                }
            }
            if (!AlienAccessibility.isValidTraitMask(n.a11yTraits)) {
                throw new PatchValidationException(
                    "Wave 3 invalid PROP_A11Y_TRAITS mask on node " + id);
            }
            if (!n.a11yRole.isEmpty()) {
                AlienAccessibility.Role parsed = AlienAccessibility.parseRole(n.a11yRole);
                if (parsed == null || !AlienAccessibility.isRoleAllowedForKind(n.kind, parsed)) {
                    throw new PatchValidationException(
                        "Wave 3 invalid PROP_A11Y_ROLE '" + n.a11yRole + "' for node " + id);
                }
            }
        }
    }

    private void validateScrollViewsInSet(AmProtocol.LongSet ids,
                                          AmProtocol.LongObjMap<ShadowNode> baseNodes,
                                          AmProtocol.LongObjMap<ShadowNode> stagedNodes,
                                          int displayScaleQ4) {
        int cap = ids.capacity();
        for (int i = 0; i < cap; i++) {
            if (!ids.isSlotOccupied(i)) continue;
            long id = ids.keyAt(i);
            ShadowNode node = overlayGet(baseNodes, stagedNodes, id);
            if (node == null || node.kind != AmProtocol.VIEW_SCROLL_VIEW) continue;
            if ((long) node.scrollContentHQ4 * displayScaleQ4 > AmProtocol.AM_PHYS_SCROLL_MAX_PX * 256L) {
                throw new PatchValidationException(
                    "SCROLL_VIEW " + node.id + " content_h exceeds 4,194,304 px at live scale");
            }
        }
    }

    private AmProtocol.LongSet validateLazyListsInSet(AmProtocol.LongSet ids,
                                                      AmProtocol.LongObjMap<ShadowNode> baseNodes,
                                                      AmProtocol.LongObjMap<ShadowNode> stagedNodes,
                                                      int displayScaleQ4, long sPhys,
                                                      AmProtocol.LongSet listFrameHChanged,
                                                      AmProtocol.LongSet listWindowUpdated,
                                                      AmProtocol.LongObjMap<long[]> scrollToTargets,
                                                      AmProtocol.LongSet rebasedLists) {
        int cap = ids.capacity();
        for (int i = 0; i < cap; i++) {
            if (!ids.isSlotOccupied(i)) continue;
            long id = ids.keyAt(i);
            ShadowNode node = overlayGet(baseNodes, stagedNodes, id);
            if (node == null || node.kind != AmProtocol.VIEW_LAZY_LIST) continue;
            if (!node.hasWindow) {
                throw new PatchValidationException(
                    "LAZY_LIST " + node.id + " missing required OP_LIST_WINDOW");
            }
            if (!node.hasFrame) {
                throw new PatchValidationException(
                    "LAZY_LIST " + node.id + " missing required OP_SET_FRAME");
            }
            if (listFrameHChanged != null && listFrameHChanged.contains(node.id)
                    && (listWindowUpdated == null || !listWindowUpdated.contains(node.id))) {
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
                ShadowNode mut = requireOverlayNodeMut(baseNodes, stagedNodes, node.id, "LAZY_LIST rebase");
                mut.logicalBaseYQ4 = liveBase;
                node = mut;
                if (rebasedLists == null) rebasedLists = new AmProtocol.LongSet(4);
                rebasedLists.add(node.id);
            }
            if (node.children.size() != (int) rowCountLong) {
                throw new PatchValidationException(
                    "LAZY_LIST " + node.id + " mounted child count " + node.children.size()
                        + " != window row count " + rowCountLong);
            }
            for (int k = 0; k < node.children.size(); k++) {
                Long childId = node.children.get(k);
                ShadowNode row = (childId != null)
                    ? overlayGet(baseNodes, stagedNodes, childId.longValue()) : null;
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
            long[] st = (scrollToTargets != null) ? scrollToTargets.get(node.id) : null;
            if (st != null) {
                if (listWindowUpdated == null || !listWindowUpdated.contains(node.id)) {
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
        return rebasedLists;
    }

    private static void skipTextOp(ParsedOp op) {
        if (op != null) op.skip = true;
    }

    /** Like iOS, only the final TEXT/REV pair reaches each surviving widget. */
    private static void validateFinalTextPairs(AmProtocol.LongObjMap<ParsedOp> textOps,
                                               AmProtocol.LongObjMap<ParsedOp> revOps,
                                               AmProtocol.LongObjMap<ShadowNode> baseNodes,
                                               AmProtocol.LongObjMap<ShadowNode> stagedNodes) {
        if (textOps != null) {
            for (int i = 0; i < textOps.capacity(); ++i) {
                if (!textOps.isSlotOccupied(i)) continue;
                long id = textOps.keyAt(i);
                ParsedOp revOp = revOps != null ? revOps.get(id) : null;
                if (revOp == null) {
                    throw new PatchValidationException("TEXT_FIELD " + id + " emitted PROP_TEXT without paired PROP_TEXT_REV");
                }
                ShadowNode next = stagedNodes.get(id);
                ShadowNode old = baseNodes != null ? baseNodes.get(id) : null;
                if (old != null && old.incarnation != next.incarnation) old = null;
                long oldRev = old != null ? old.textRev : 0L;
                if (next.textRev <= oldRev) {
                    // Keep the shadow aligned with the backend's stale-revision suppression.
                    next.textRev = oldRev;
                    next.text = old != null ? old.text : "";
                    skipTextOp(textOps.valueAt(i));
                    skipTextOp(revOp);
                }
            }
        }
        if (revOps != null) {
            for (int i = 0; i < revOps.capacity(); ++i) {
                if (!revOps.isSlotOccupied(i)) continue;
                long id = revOps.keyAt(i);
                if (textOps == null || !textOps.containsKey(id)) {
                    throw new PatchValidationException("TEXT_FIELD " + id + " emitted PROP_TEXT_REV without paired PROP_TEXT");
                }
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
        if (applying || patch == null || patch.owner != this || patch.baseRevision != shadowRevision) {
            throw new PatchValidationException("Stale, foreign, or reentrant validated patch");
        }
        applying = true;
        /* Consume all patches validated against this shadow, even if Pass 2 fails. */
        shadowRevision++;
        try {
            applyOps(patch, backend);
            publishCommitted(patch);
        } finally {
            applying = false;
            /* shadowRevision++ invalidated every earlier ValidatedPatch (including any sibling that borrowed opPool). */
            releaseAllScratch();
        }
    }

    private void applyOps(ValidatedPatch patch, AlienViewBackend backend) {
        if (patch.header.isFullReset()) {
            backend.clearAll();
        }
        long viewEpoch = patch.header.viewEpoch;

        pass2FrameOps.clear();
        pass2ScrollOps.clear();
        pass2LazyRowFrameOps.clear();
        ParsedOp deferredPresent = null;

        try {
            ParsedOp[] opsArr = patch.ops;
            int opCount = patch.opCount;
            for (int i = 0; i < opCount; i++) {
                ParsedOp op = opsArr[i];
                if (op.skip) continue;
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
                        backend.setPropString(op.a, op.i0, (String) op.aux);
                        break;
                    case AmProtocol.OP_UNSET_PROP:
                        backend.unsetProp(op.a, op.i0);
                        break;
                    case AmProtocol.OP_BIND_EVENT:
                        backend.bindEvent(op.a, op.i0, op.b, viewEpoch);
                        break;
                    case AmProtocol.OP_SET_FRAME:
                        pass2FrameOps.add(op);
                        break;
                    case AmProtocol.OP_LIST_WINDOW:
                    case AmProtocol.OP_SCROLL_TO:
                    case AmProtocol.OP_SCROLL_RESTORE:
                        pass2ScrollOps.add(op);
                        break;
                    default:
                        throw new IllegalStateException("Unexpected opcode in Pass 2: " + op.opcode);
                }
            }

            /* Step 3a: Apply non-lazy-row container/leaf frames FIRST so LAZY_LIST and SCROLL_VIEW
             * containers have their candidate viewport widths/heights before setListWindow/scrollRestore.
             * Incarnation match guarantees O(1) skipping of destroyed or reincarnated targets
             * (R15 M-6 + Neon MEDIUM-1). */
            int frameCount = pass2FrameOps.size();
            for (int i = 0; i < frameCount; i++) {
                ParsedOp op = pass2FrameOps.get(i);
                ShadowNode node = patch.getFinalNode(op.a);
                if (node == null || node.incarnation != op.incarnation) {
                    continue;
                }
                ShadowNode parent = (node.parentId != 0L)
                    ? patch.getFinalNode(node.parentId) : null;
                if (parent != null && parent.kind == AmProtocol.VIEW_LAZY_LIST) {
                    pass2LazyRowFrameOps.add(op);
                } else {
                    backend.setFrame(op.a, op.i0, op.i1, op.i2, op.i3);
                }
            }

            /* Step 3b: Install scroll surfaces, restore offsets, and jump targets BEFORE row frame projection. */
            int scrollCount = pass2ScrollOps.size();
            for (int i = 0; i < scrollCount; i++) {
                ParsedOp op = pass2ScrollOps.get(i);
                ShadowNode target = patch.getFinalNode(op.a);
                if (target == null || target.incarnation != op.incarnation) {
                    continue;
                }
                if (op.opcode == AmProtocol.OP_LIST_WINDOW) {
                    if (target.kind != AmProtocol.VIEW_LAZY_LIST) {
                        continue;
                    }
                    ListWindowData lw = (ListWindowData) op.aux;
                    backend.setListWindow(op.a, op.b, lw.totalItems, op.i0, lw.firstIdx, lw.endIdx,
                        lw.logicalBaseYQ4, lw.windowOriginYQ4, lw.restoreScrollYQ4, lw.scrollGen, lw.jumpSeq);
                } else if (target.kind != AmProtocol.VIEW_LAZY_LIST
                        && target.kind != AmProtocol.VIEW_SCROLL_VIEW) {
                    continue;
                } else if (op.opcode == AmProtocol.OP_SCROLL_TO) {
                    backend.scrollTo(op.a, op.b, op.c);
                } else if (op.opcode == AmProtocol.OP_SCROLL_RESTORE) {
                    backend.scrollRestore(op.a, op.b, op.c);
                }
            }

            /* Step 4: Project frames for non-rebased LAZY_LIST child rows. */
            int lazyRowCount = pass2LazyRowFrameOps.size();
            for (int i = 0; i < lazyRowCount; i++) {
                ParsedOp op = pass2LazyRowFrameOps.get(i);
                ShadowNode node = patch.getFinalNode(op.a);
                if (node == null || node.incarnation != op.incarnation) {
                    continue;
                }
                ShadowNode parent = (node.parentId != 0L)
                    ? patch.getFinalNode(node.parentId) : null;
                if (parent != null && parent.kind == AmProtocol.VIEW_LAZY_LIST) {
                    if (patch.rebasedLists != null && patch.rebasedLists.contains(parent.id)) {
                        continue; /* Projected atomically in Step 5 below. */
                    }
                    int physY = (int) (parent.windowOriginYQ4 - parent.logicalBaseYQ4 + op.i1);
                    backend.setFrame(op.a, op.i0, physY, op.i2, op.i3);
                } else {
                    backend.setFrame(op.a, op.i0, op.i1, op.i2, op.i3);
                }
            }

            /* Step 5: Atomic mounted-row reprojection on rebase (even for rows with 0 OP_SET_FRAME ops). */
            if (patch.rebasedLists != null && !patch.rebasedLists.isEmpty()) {
                int rCap = patch.rebasedLists.capacity();
                for (int r = 0; r < rCap; r++) {
                    if (!patch.rebasedLists.isSlotOccupied(r)) continue;
                    long listNodeId = patch.rebasedLists.keyAt(r);
                    ShadowNode listNode = patch.getFinalNode(listNodeId);
                    if (listNode == null || listNode.kind != AmProtocol.VIEW_LAZY_LIST) {
                        continue;
                    }
                    int childCount = listNode.children.size();
                    long baseDelta = listNode.windowOriginYQ4 - listNode.logicalBaseYQ4;
                    for (int ci = 0; ci < childCount; ci++) {
                        long childId = listNode.children.get(ci).longValue();
                        ShadowNode child = patch.getFinalNode(childId);
                        if (child != null && child.hasFrame) {
                            int physY = (int) (baseDelta + child.yQ4);
                            backend.setFrame(childId, child.xQ4, physY, child.wQ4, child.hQ4);
                        }
                    }
                }
            }

            /* Step 6: Apply deferred OP_PRESENT_STACK after screen children are mounted. */
            if (deferredPresent != null) {
                AlienViewBackend.PresentationEntry[] entries =
                    (AlienViewBackend.PresentationEntry[]) deferredPresent.aux;
                if (profile == AmProtocol.PROFILE_WAVE3_V1 || profile == AmProtocol.PROFILE_UI_V1) {
                    int enteringTrans = 0;
                    int departingTrans = 0;
                    int oldLen = committedPresentStack.size();
                    int newLen = patch.nextPresentStack.size();
                    if (newLen == oldLen + 1) {
                        ShadowNode en = patch.getFinalNode(patch.nextPresentStack.get(oldLen).rootNodeId);
                        if (en != null) enteringTrans = en.navTransition;
                    } else if (oldLen == newLen + 1) {
                        ShadowNode dep = committedNodes.get(committedPresentStack.get(newLen).rootNodeId);
                        if (dep != null) departingTrans = dep.navTransition;
                    }
                    AlienNavTransition.TransitionPlan plan = AlienNavTransition.classify(
                        committedPresentStack, patch.nextPresentStack,
                        patch.header.isFullReset(), false,
                        patch.nextRootId, enteringTrans, departingTrans);
                    backend.presentStackWithTransition(entries, plan);
                } else {
                    backend.presentStackEntries(entries);
                }
            }
        } finally {
            pass2FrameOps.clear();
            pass2ScrollOps.clear();
            pass2LazyRowFrameOps.clear();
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
            if (staged != null) {
                int cap = staged.capacity();
                for (int i = 0; i < cap; i++) {
                    if (!staged.isSlotOccupied(i)) continue;
                    ShadowNode n = staged.valueAt(i);
                    if (n == DELETED_SENTINEL) continue;
                    committedNodes.put(n.id, n);
                    indexCommittedNode(n);
                }
            }
        } else if (staged != null) {
            /* Two-phase merge: remove tombstones first, then install updates so fieldId/listId
             * transfers between a destroyed node and a newly created node never clobber. */
            int cap = staged.capacity();
            for (int i = 0; i < cap; i++) {
                if (!staged.isSlotOccupied(i)) continue;
                if (staged.valueAt(i) != DELETED_SENTINEL) continue;
                long id = staged.keyAt(i);
                ShadowNode prev = committedNodes.remove(id);
                if (prev != null) {
                    unindexCommittedNode(prev);
                }
            }
            for (int i = 0; i < cap; i++) {
                if (!staged.isSlotOccupied(i)) continue;
                ShadowNode n = staged.valueAt(i);
                if (n == DELETED_SENTINEL) continue;
                committedNodes.put(n.id, n);
                indexCommittedNode(n);
            }
        }

        committedRootId = patch.nextRootId;
        if (patch.presentChanged) {
            committedPresentStack = patch.nextPresentStack;
            committedPresentRoots.clear();
            if (patch.nextPresentRoots != null) {
                int pCap = patch.nextPresentRoots.capacity();
                for (int i = 0; i < pCap; i++) {
                    if (patch.nextPresentRoots.isSlotOccupied(i)) {
                        committedPresentRoots.add(patch.nextPresentRoots.keyAt(i));
                    }
                }
            }
        }
        committedViewEpoch = patch.header.viewEpoch;
        committedFrameSeq = patch.header.frameSeq;
        nextIncarnation = patch.nextIncarnation;
    }

    private void indexCommittedNode(ShadowNode n) {
        switch (n.kind) {
            case AmProtocol.VIEW_LAZY_LIST:
                committedLazyListIds.add(n.id);
                if (n.listId != 0L) {
                    committedListIdToNode.put(n.listId, n.id);
                }
                break;
            case AmProtocol.VIEW_SCROLL_VIEW:
                committedScrollViewIds.add(n.id);
                break;
            case AmProtocol.VIEW_TEXT_FIELD:
                committedTextFieldIds.add(n.id);
                if (n.fieldId != 0L) {
                    committedFieldIdToNode.put(n.fieldId, n.id);
                }
                break;
            case AmProtocol.VIEW_TOGGLE:
                committedToggleIds.add(n.id);
                break;
            default:
                break;
        }
    }

    private void unindexCommittedNode(ShadowNode prev) {
        switch (prev.kind) {
            case AmProtocol.VIEW_LAZY_LIST:
                committedLazyListIds.remove(prev.id);
                if (prev.listId != 0L && committedListIdToNode.getOrDefault(prev.listId, 0L) == prev.id) {
                    committedListIdToNode.remove(prev.listId);
                }
                break;
            case AmProtocol.VIEW_SCROLL_VIEW:
                committedScrollViewIds.remove(prev.id);
                break;
            case AmProtocol.VIEW_TEXT_FIELD:
                committedTextFieldIds.remove(prev.id);
                if (prev.fieldId != 0L && committedFieldIdToNode.getOrDefault(prev.fieldId, 0L) == prev.id) {
                    committedFieldIdToNode.remove(prev.fieldId);
                }
                break;
            case AmProtocol.VIEW_TOGGLE:
                committedToggleIds.remove(prev.id);
                break;
            default:
                break;
        }
    }

    private int initialRoleOf(boolean isFullReset, long nodeId) {
        if (isFullReset) {
            return -1;
        }
        ShadowNode orig = committedNodes.get(nodeId);
        if (orig == null) {
            return -1;
        }
        if (nodeId == committedRootId) {
            return ROLE_MAIN_ROOT;
        }
        if (committedPresentRoots.contains(nodeId)) {
            return ROLE_PRES_ROOT;
        }
        return (orig.parentId != 0L) ? ROLE_CHILD : ROLE_NONE;
    }

    private long overlayFieldIdOwner(boolean isFullReset, AmProtocol.LongLongMap stagedFieldIds, long fid) {
        if (stagedFieldIds != null && stagedFieldIds.containsKey(fid)) {
            return stagedFieldIds.getOrDefault(fid, -1L);
        }
        return isFullReset ? -1L : committedFieldIdToNode.getOrDefault(fid, -1L);
    }

    private long overlayListIdOwner(boolean isFullReset, AmProtocol.LongLongMap stagedListIds, long listId) {
        if (stagedListIds != null && stagedListIds.containsKey(listId)) {
            return stagedListIds.getOrDefault(listId, -1L);
        }
        return isFullReset ? -1L : committedListIdToNode.getOrDefault(listId, -1L);
    }

    private static ShadowNode overlayGet(AmProtocol.LongObjMap<ShadowNode> baseNodes,
                                         AmProtocol.LongObjMap<ShadowNode> stagedNodes,
                                         long nodeId) {
        if (stagedNodes != null) {
            ShadowNode s = stagedNodes.get(nodeId);
            if (s != null) {
                return (s == DELETED_SENTINEL) ? null : s;
            }
        }
        return (baseNodes != null) ? baseNodes.get(nodeId) : null;
    }

    private static ShadowNode requireOverlayNode(AmProtocol.LongObjMap<ShadowNode> baseNodes,
                                                 AmProtocol.LongObjMap<ShadowNode> stagedNodes,
                                                 long nodeId, String ctx) {
        ShadowNode n = overlayGet(baseNodes, stagedNodes, nodeId);
        if (n == null) {
            throw new PatchValidationException(ctx + ": unknown node_id " + nodeId);
        }
        return n;
    }

    private static ShadowNode requireOverlayNodeMut(AmProtocol.LongObjMap<ShadowNode> baseNodes,
                                                    AmProtocol.LongObjMap<ShadowNode> stagedNodes,
                                                    long nodeId, String ctx) {
        ShadowNode s = stagedNodes.get(nodeId);
        if (s != null) {
            if (s == DELETED_SENTINEL) {
                throw new PatchValidationException(ctx + ": unknown node_id " + nodeId);
            }
            return s;
        }
        ShadowNode orig = (baseNodes != null) ? baseNodes.get(nodeId) : null;
        if (orig == null) {
            throw new PatchValidationException(ctx + ": unknown node_id " + nodeId);
        }
        ShadowNode copy = orig.copy();
        stagedNodes.put(nodeId, copy);
        return copy;
    }

    private static void requireBytes(int totalLen, int pos, int needed, String ctx) {
        if (needed < 0 || pos > totalLen - needed) {
            throw new PatchValidationException("AMBP truncated while reading " + ctx);
        }
    }

    private static int subtreeDepth(AmProtocol.LongObjMap<ShadowNode> baseNodes,
                                    AmProtocol.LongObjMap<ShadowNode> stagedNodes,
                                    long nodeId, int depth) {
        if (depth > AmProtocol.AM_MAX_TREE_DEPTH) {
            throw new PatchValidationException("Subtree depth exceeds 256");
        }
        ShadowNode n = overlayGet(baseNodes, stagedNodes, nodeId);
        if (n == null || n.children.isEmpty()) {
            return 0;
        }
        int maxChild = 0;
        int sz = n.children.size();
        for (int i = 0; i < sz; i++) {
            int d = 1 + subtreeDepth(baseNodes, stagedNodes, n.children.get(i).longValue(), depth + 1);
            if (d > maxChild) {
                maxChild = d;
            }
        }
        return maxChild;
    }
}
