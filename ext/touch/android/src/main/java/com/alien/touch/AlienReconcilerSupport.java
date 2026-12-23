package com.alien.touch;

import java.util.AbstractList;
import java.util.Arrays;
import java.util.List;
import java.util.RandomAccess;

/** Package-private data structures and Pass-1 validation helpers for {@link AlienViewReconciler}. */
final class AlienReconcilerSupport {
    private AlienReconcilerSupport() {}

    static final class LongArrayList extends AbstractList<Long> implements RandomAccess {
        private static final long[] EMPTY_DATA = new long[0];
        private long[] data;
        private int size;

        LongArrayList() { this.data = EMPTY_DATA; }
        LongArrayList(LongArrayList src) {
            this.size = src.size;
            this.data = (size > 0) ? Arrays.copyOf(src.data, size) : EMPTY_DATA;
        }

        private void checkIdx(int index, int upper) {
            if (index < 0 || index >= upper) {
                throw new IndexOutOfBoundsException("Index: " + index + ", Size: " + size);
            }
        }

        @Override public int size()              { return size; }
        @Override public boolean isEmpty()       { return size == 0; }
        @Override public Long get(int index)     { checkIdx(index, size); return Long.valueOf(data[index]); }
        @Override public void add(int index, Long element) { addLongAt(index, element.longValue()); }

        @Override public Long set(int index, Long element) {
            checkIdx(index, size);
            long old = data[index];
            data[index] = element.longValue();
            return Long.valueOf(old);
        }

        @Override public Long remove(int index) {
            checkIdx(index, size);
            long old = data[index];
            int moved = size - index - 1;
            if (moved > 0) System.arraycopy(data, index + 1, data, index, moved);
            size--;
            modCount++;
            return Long.valueOf(old);
        }

        long getLong(int index) { checkIdx(index, size); return data[index]; }

        void addLongAt(int index, long value) {
            checkIdx(index, size + 1);
            ensureCapacity(size + 1);
            int moved = size - index;
            if (moved > 0) System.arraycopy(data, index, data, index + 1, moved);
            data[index] = value;
            size++;
            modCount++;
        }

        boolean removeLong(long value) {
            long[] arr = data;
            for (int i = 0, n = size; i < n; i++) {
                if (arr[i] == value) {
                    int moved = n - i - 1;
                    if (moved > 0) System.arraycopy(arr, i + 1, arr, i, moved);
                    size = n - 1;
                    modCount++;
                    return true;
                }
            }
            return false;
        }

        private void ensureCapacity(int minCapacity) {
            int oldCap = data.length;
            if (minCapacity <= oldCap) return;
            data = Arrays.copyOf(data, (oldCap == 0) ? Math.max(4, minCapacity) : Math.max(minCapacity, oldCap + (oldCap >> 1)));
        }
    }

    static final class ListWindowData {
        final long totalItems, firstIdx, endIdx, logicalBaseYQ4, windowOriginYQ4, scrollGen, restoreScrollYQ4, jumpSeq;

        ListWindowData(long totalItems, long firstIdx, long endIdx, long logicalBaseYQ4,
                       long windowOriginYQ4, long scrollGen, long restoreScrollYQ4, long jumpSeq) {
            this.totalItems = totalItems; this.firstIdx = firstIdx; this.endIdx = endIdx;
            this.logicalBaseYQ4 = logicalBaseYQ4; this.windowOriginYQ4 = windowOriginYQ4;
            this.scrollGen = scrollGen; this.restoreScrollYQ4 = restoreScrollYQ4; this.jumpSeq = jumpSeq;
        }
    }

    static final class ParsedOp {
        int opcode, incarnation, i0, i1, i2, i3;
        boolean skip;
        long a, b, c;
        Object aux;

        void reset(int opcode) {
            this.opcode = opcode;
            this.skip = false;
            this.incarnation = 0;
            this.a = 0L; this.b = 0L; this.c = 0L;
            this.i0 = 0; this.i1 = 0; this.i2 = 0; this.i3 = 0;
            this.aux = null;
        }
    }

    /* am_and_s_w3_node failure reasons 1..9. */
    private static final String[] W3_ERR = {"", "IMAGE prop on a non-IMAGE node",
        "IMAGE sets both asset_id and image_uri", "IMAGE invalid asset_id", "IMAGE invalid image_placeholder",
        "IMAGE invalid image_uri", "PROP_REFRESHING invalid", "PROP_NAV_TRANSITION valid only on a PRES_NAV "
        + "presentation root", "invalid PROP_A11Y_TRAITS mask", "invalid PROP_A11Y_ROLE"};

    private static long bit(boolean b, long m) { return b ? m : 0L; }

    /** Image / refresh / nav-root / a11y invariants of each Wave 3-touched node (policy: am_and_s_w3_node). */
    static void validateWave3CandidateNodes(AmProtocol.LongSet ids,
                                            AmProtocol.LongObjMap<AlienViewReconciler.ShadowNode> baseNodes,
                                            AmProtocol.LongObjMap<AlienViewReconciler.ShadowNode> stagedNodes,
                                            List<AlienViewBackend.PresentationEntry> finalPresent) {
        for (int i = 0, cap = ids.capacity(); i < cap; i++) {
            if (!ids.isSlotOccupied(i)) continue;
            long id = ids.keyAt(i);
            AlienViewReconciler.ShadowNode n = overlayGet(baseNodes, stagedNodes, id);
            if (n == null) continue;
            boolean img = n.kind == AmProtocol.VIEW_IMAGE, navRoot = false, hasA = !n.assetId.isEmpty();
            boolean hasU = !n.imageUri.isEmpty(), hasP = !n.imagePlaceholder.isEmpty();
            int pn = (n.navTransition != 0 && finalPresent != null) ? finalPresent.size() : 0;
            for (int pi = 0; pi < pn && !navRoot; pi++) {
                AlienViewBackend.PresentationEntry pe = finalPresent.get(pi);
                navRoot = pe.rootNodeId == id && pe.presKind == AmProtocol.PRES_NAV;
            }
            Long rh = n.bindings.get(AmProtocol.EV_REFRESH);
            AlienAccessibility.Role role = AlienAccessibility.parseRole(n.a11yRole);
            long f = bit(n.imageFit != 0 || n.imageAspectQ4 != 0, 1L) | bit(hasA, 2L) | bit(hasU, 8L) | bit(hasP, 32L)
                | bit(img && hasA && AlienImageUriValidator.isValidAssetId(n.assetId), 4L)
                | bit(img && hasU && AlienImageUriValidator.canonicalImageCacheKey(n.imageUri) != null, 16L)
                | bit(img && hasP && AlienImageUriValidator.isValidAssetId(n.imagePlaceholder), 64L)
                | bit(n.refreshing, 128L) | bit(rh != null && rh.longValue() != 0L, 256L)
                | bit(n.navTransition != 0, 512L) | bit(navRoot, 1024L) | bit(!n.a11yRole.isEmpty(), 2048L);
            int r = (int) AlienJniBridge.leaf(AlienJniBridge.LEAF_W3_NODE, n.kind, f, n.a11yTraits,
                (role == null) ? -1 : role.ordinal(), 0L, 0L, 0L);
            if (r != 0) {
                throw new AlienViewReconciler.PatchValidationException("Wave 3 " + W3_ERR[Math.min(r, 9)] + " on node "
                    + id + (r == 9 ? " ('" + n.a11yRole + "')" : ""));
            }
        }
    }

    static void validateScrollViewsInSet(AmProtocol.LongSet ids,
                                         AmProtocol.LongObjMap<AlienViewReconciler.ShadowNode> baseNodes,
                                         AmProtocol.LongObjMap<AlienViewReconciler.ShadowNode> stagedNodes,
                                         int displayScaleQ4) {
        for (int i = 0, cap = ids.capacity(); i < cap; i++) {
            if (!ids.isSlotOccupied(i)) continue;
            AlienViewReconciler.ShadowNode node = overlayGet(baseNodes, stagedNodes, ids.keyAt(i));
            if (node != null && node.kind == AmProtocol.VIEW_SCROLL_VIEW
                    && (long) node.scrollContentHQ4 * displayScaleQ4 > AmProtocol.AM_PHYS_SCROLL_MAX_PX * 256L) {
                throw new AlienViewReconciler.PatchValidationException(
                    "SCROLL_VIEW " + node.id + " content_h exceeds 4,194,304 px at live scale");
            }
        }
    }

    static AmProtocol.LongSet validateLazyListsInSet(AmProtocol.LongSet ids,
                                                     AmProtocol.LongObjMap<AlienViewReconciler.ShadowNode> baseNodes,
                                                     AmProtocol.LongObjMap<AlienViewReconciler.ShadowNode> stagedNodes,
                                                     int displayScaleQ4,
                                                     AmProtocol.LongSet listFrameHChanged,
                                                     AmProtocol.LongSet listWindowUpdated,
                                                     AmProtocol.LongObjMap<long[]> scrollToTargets,
                                                     AmProtocol.LongSet rebasedLists) {
        for (int i = 0, cap = ids.capacity(); i < cap; i++) {
            if (!ids.isSlotOccupied(i)) continue;
            AlienViewReconciler.ShadowNode node = overlayGet(baseNodes, stagedNodes, ids.keyAt(i));
            if (node == null || node.kind != AmProtocol.VIEW_LAZY_LIST) continue;
            if (!node.hasWindow || !node.hasFrame) {
                throw new AlienViewReconciler.PatchValidationException("LAZY_LIST " + node.id + " missing window or frame");
            }
            if (listFrameHChanged != null && listFrameHChanged.contains(node.id)
                    && (listWindowUpdated == null || !listWindowUpdated.contains(node.id))) {
                throw new AlienViewReconciler.PatchValidationException("LAZY_LIST " + node.id + " changed frame height without OP_LIST_WINDOW");
            }
            /* am_and_s_lazy_check: -1 span cap, -2 restore_scroll_y_q4 uncovered, else the live logical base. */
            long rowCount = node.endIdx - node.firstIdx;
            long liveBase = AlienJniBridge.leaf(AlienJniBridge.LEAF_LAZY_CHECK, rowCount, node.itemHQ4, displayScaleQ4,
                node.windowOriginYQ4, node.contentHQ4, node.hQ4, node.restoreScrollYQ4);
            if (liveBase == -1L) {
                throw new AlienViewReconciler.PatchValidationException("LAZY_LIST " + node.id + " window span exceeds 2,097,152 px");
            }
            if (liveBase >= 0L && liveBase != node.logicalBaseYQ4) {
                node = requireOverlayNodeMut(baseNodes, stagedNodes, node.id, "LAZY_LIST rebase");
                node.logicalBaseYQ4 = liveBase;
                if (rebasedLists == null) rebasedLists = new AmProtocol.LongSet(4);
                rebasedLists.add(node.id);
            }
            if (node.childrenRaw.size() != (int) rowCount) {
                throw new AlienViewReconciler.PatchValidationException("LAZY_LIST " + node.id + " child count != window row count");
            }
            for (int k = 0, nKids = node.childrenRaw.size(); k < nKids; k++) {
                AlienViewReconciler.ShadowNode row = overlayGet(baseNodes, stagedNodes, node.childrenRaw.getLong(k));
                if (row == null || !row.hasFrame || row.yQ4 != k * node.itemHQ4 || row.hQ4 != node.itemHQ4) {
                    throw new AlienViewReconciler.PatchValidationException("LAZY_LIST " + node.id + " row slot " + k + " frame mismatch");
                }
            }
            if (liveBase < 0L) {
                throw new AlienViewReconciler.PatchValidationException("LAZY_LIST " + node.id + " restore_scroll_y_q4 not covered by window");
            }
            long[] st = (scrollToTargets != null) ? scrollToTargets.get(node.id) : null;
            if (st != null) {
                long clamped = AmProtocol.clampLong(st[0], 0L, Math.max(0L, node.contentHQ4 - node.hQ4));
                if (listWindowUpdated == null || !listWindowUpdated.contains(node.id)
                        || st[1] != node.jumpSeq || clamped != node.restoreScrollYQ4) {
                    throw new AlienViewReconciler.PatchValidationException("LAZY_LIST " + node.id + " OP_SCROLL_TO validation mismatch");
                }
            }
        }
        return rebasedLists;
    }

    static void skipTextOp(ParsedOp op) { if (op != null) op.skip = true; }

    /** Only the final TEXT/REV pair reaches each surviving TEXT_FIELD widget. */
    static void validateFinalTextPairs(AmProtocol.LongObjMap<ParsedOp> textOps,
                                       AmProtocol.LongObjMap<ParsedOp> revOps,
                                       AmProtocol.LongObjMap<AlienViewReconciler.ShadowNode> baseNodes,
                                       AmProtocol.LongObjMap<AlienViewReconciler.ShadowNode> stagedNodes) {
        if (textOps != null) {
            for (int i = 0, cap = textOps.capacity(); i < cap; i++) {
                if (!textOps.isSlotOccupied(i)) continue;
                long id = textOps.keyAt(i);
                ParsedOp revOp = (revOps != null) ? revOps.get(id) : null;
                if (revOp == null) {
                    throw new AlienViewReconciler.PatchValidationException("TEXT_FIELD " + id + " emitted PROP_TEXT without paired PROP_TEXT_REV");
                }
                AlienViewReconciler.ShadowNode next = overlayGet(baseNodes, stagedNodes, id);
                if (next == null) {
                    throw new AlienViewReconciler.PatchValidationException("TEXT_FIELD " + id + " missing staged state");
                }
                AlienViewReconciler.ShadowNode old = (baseNodes != null) ? baseNodes.get(id) : null;
                if (old != null && old.incarnation != next.incarnation) old = null;
                long oldRev = (old != null) ? old.textRev : 0L;
                if (next.textRev <= oldRev) {
                    next.textRev = oldRev;
                    next.text = (old != null) ? old.text : "";
                    skipTextOp(textOps.valueAt(i));
                    skipTextOp(revOp);
                }
            }
        }
        if (revOps != null) {
            for (int i = 0, cap = revOps.capacity(); i < cap; i++) {
                if (revOps.isSlotOccupied(i) && (textOps == null || !textOps.containsKey(revOps.keyAt(i)))) {
                    throw new AlienViewReconciler.PatchValidationException(
                        "TEXT_FIELD " + revOps.keyAt(i) + " emitted PROP_TEXT_REV without paired PROP_TEXT");
                }
            }
        }
    }

    static AlienViewReconciler.ShadowNode overlayGet(AmProtocol.LongObjMap<AlienViewReconciler.ShadowNode> baseNodes,
                                                     AmProtocol.LongObjMap<AlienViewReconciler.ShadowNode> stagedNodes,
                                                     long nodeId) {
        if (stagedNodes != null) {
            AlienViewReconciler.ShadowNode s = stagedNodes.get(nodeId);
            if (s != null) return (s == AlienViewReconciler.DELETED_SENTINEL) ? null : s;
        }
        return (baseNodes != null) ? baseNodes.get(nodeId) : null;
    }

    static AlienViewReconciler.ShadowNode requireOverlayNode(AmProtocol.LongObjMap<AlienViewReconciler.ShadowNode> baseNodes,
                                                             AmProtocol.LongObjMap<AlienViewReconciler.ShadowNode> stagedNodes,
                                                             long nodeId, String ctx) {
        AlienViewReconciler.ShadowNode n = overlayGet(baseNodes, stagedNodes, nodeId);
        if (n == null) throw new AlienViewReconciler.PatchValidationException(ctx + ": unknown node_id " + nodeId);
        return n;
    }

    static AlienViewReconciler.ShadowNode requireOverlayNodeMut(AmProtocol.LongObjMap<AlienViewReconciler.ShadowNode> baseNodes,
                                                                AmProtocol.LongObjMap<AlienViewReconciler.ShadowNode> stagedNodes,
                                                                long nodeId, String ctx) {
        AlienViewReconciler.ShadowNode s = stagedNodes.get(nodeId);
        if (s != null) {
            if (s == AlienViewReconciler.DELETED_SENTINEL) {
                throw new AlienViewReconciler.PatchValidationException(ctx + ": unknown node_id " + nodeId);
            }
            return s;
        }
        AlienViewReconciler.ShadowNode orig = (baseNodes != null) ? baseNodes.get(nodeId) : null;
        if (orig == null) throw new AlienViewReconciler.PatchValidationException(ctx + ": unknown node_id " + nodeId);
        AlienViewReconciler.ShadowNode copy = orig.copy();
        stagedNodes.put(nodeId, copy);
        return copy;
    }

    /** Package-private count of root subtreeDepth() exact-walk invocations (for O(1) scale-guard tests). */
    static long subtreeDepthCalls;

    static int subtreeDepth(AmProtocol.LongObjMap<AlienViewReconciler.ShadowNode> baseNodes,
                            AmProtocol.LongObjMap<AlienViewReconciler.ShadowNode> stagedNodes,
                            long nodeId, int depth) {
        if (depth == 0) subtreeDepthCalls++;
        if (depth > AmProtocol.AM_MAX_TREE_DEPTH) {
            throw new AlienViewReconciler.PatchValidationException("Subtree depth exceeds 256");
        }
        AlienViewReconciler.ShadowNode n = overlayGet(baseNodes, stagedNodes, nodeId);
        if (n == null || n.childrenRaw == null || n.childrenRaw.isEmpty()) return 0;
        int maxChild = 0;
        for (int i = 0, sz = n.childrenRaw.size(); i < sz; i++) {
            int d = 1 + subtreeDepth(baseNodes, stagedNodes, n.childrenRaw.getLong(i), depth + 1);
            if (d > maxChild) maxChild = d;
        }
        return maxChild;
    }

    /** Validate cycle and depth <= AM_MAX_TREE_DEPTH via monotonic upper bound, then attach and propagate to root. */
    static void insertChildCheckDepthAndPropagate(
            AmProtocol.LongObjMap<AlienViewReconciler.ShadowNode> baseNodes,
            AmProtocol.LongObjMap<AlienViewReconciler.ShadowNode> stagedNodes,
            long parentId, long childId, int idx,
            AlienViewReconciler.ShadowNode parent, AlienViewReconciler.ShadowNode child) {
        int ancestorDepth = 1;
        for (long cur = parentId; cur != 0L; ) {
            if (cur == childId) throw new AlienViewReconciler.PatchValidationException("OP_INSERT_CHILD: cycle detected");
            if (++ancestorDepth > AmProtocol.AM_MAX_TREE_DEPTH) {
                throw new AlienViewReconciler.PatchValidationException("OP_INSERT_CHILD: tree depth exceeds 256");
            }
            AlienViewReconciler.ShadowNode anc = overlayGet(baseNodes, stagedNodes, cur);
            cur = (anc != null) ? anc.parentId : 0L;
        }
        int subDepth = child.subtreeHeight;
        if (ancestorDepth + subDepth > AmProtocol.AM_MAX_TREE_DEPTH) {
            subDepth = subtreeDepth(baseNodes, stagedNodes, childId, 0);
            child.subtreeHeight = subDepth;
            if (ancestorDepth + subDepth > AmProtocol.AM_MAX_TREE_DEPTH) {
                throw new AlienViewReconciler.PatchValidationException("OP_INSERT_CHILD: combined subtree depth exceeds 256");
            }
        }
        parent.childrenRaw.addLongAt(idx, childId);
        child.parentId = parentId;
        int candH = subDepth + 1;
        if (parent.subtreeHeight < candH) parent.subtreeHeight = candH;
        for (long upId = parent.parentId; upId != 0L; ) {
            candH++;
            AlienViewReconciler.ShadowNode anc = overlayGet(baseNodes, stagedNodes, upId);
            if (anc == null) break;
            if (anc.subtreeHeight < candH) {
                AlienViewReconciler.ShadowNode ancMut = requireOverlayNodeMut(baseNodes, stagedNodes, upId, "OP_INSERT_CHILD ancestor");
                ancMut.subtreeHeight = candH;
                upId = ancMut.parentId;
            } else {
                upId = anc.parentId;
            }
        }
    }

    static AmProtocol.LongObjMap<AlienViewReconciler.ShadowNode> validateAndStageNativeStrProp(
            AmProtocol.LongObjMap<AlienViewReconciler.ShadowNode> baseNodes,
            AmProtocol.LongObjMap<AlienViewReconciler.ShadowNode> stagedNodes,
            int opCount, AlienViewReconciler.ShadowNode node, long nodeId, int propId, String decoded) {
        /* am_and_s_ambp already enforced the ASCII-id grammar and the config byte cap / NUL ban on the wire. */
        if (propId == AmProtocol.PROP_NATIVE_KIND) {
            if (node.kind != AmProtocol.VIEW_NATIVE
                    || (!node.nativeKind.isEmpty() && !node.nativeKind.equals(decoded))) {
                throw new AlienViewReconciler.PatchValidationException("OP_SET_PROP_STR: invalid PROP_NATIVE_KIND on node " + nodeId);
            }
            if (node.nativeKind.isEmpty()) {
                if (stagedNodes == null) stagedNodes = new AmProtocol.LongObjMap<AlienViewReconciler.ShadowNode>(Math.min(opCount + 4, 64));
                requireOverlayNodeMut(baseNodes, stagedNodes, nodeId, "OP_SET_PROP_STR").nativeKind = decoded;
            }
        } else if (propId == AmProtocol.PROP_NATIVE_CONFIG) {
            if (node.kind != AmProtocol.VIEW_NATIVE) {
                throw new AlienViewReconciler.PatchValidationException("OP_SET_PROP_STR: invalid PROP_NATIVE_CONFIG on node " + nodeId);
            }
        }
        return stagedNodes;
    }

    static void validateCreatedNativeNodes(AmProtocol.LongSet createdNativeIds,
                                           AmProtocol.LongObjMap<AlienViewReconciler.ShadowNode> baseNodes,
                                           AmProtocol.LongObjMap<AlienViewReconciler.ShadowNode> stagedNodes) {
        for (int i = 0, cap = createdNativeIds.capacity(); i < cap; i++) {
            if (!createdNativeIds.isSlotOccupied(i)) continue;
            long id = createdNativeIds.keyAt(i);
            AlienViewReconciler.ShadowNode n = overlayGet(baseNodes, stagedNodes, id);
            if (n != null && n.kind == AmProtocol.VIEW_NATIVE && n.nativeKind.isEmpty()) {
                throw new AlienViewReconciler.PatchValidationException("VIEW_NATIVE " + id + " missing required PROP_NATIVE_KIND");
            }
        }
    }

    static boolean isWave3I32Prop(int propId) {
        return propId == AmProtocol.PROP_IMAGE_FIT || propId == AmProtocol.PROP_IMAGE_ASPECT_Q4
            || propId == AmProtocol.PROP_REFRESHING || propId == AmProtocol.PROP_NAV_TRANSITION
            || propId == AmProtocol.PROP_A11Y_TRAITS || propId == AmProtocol.PROP_ENABLED;
    }

    static boolean isWave3StrProp(int propId) {
        return propId == AmProtocol.PROP_ASSET_ID || propId == AmProtocol.PROP_IMAGE_URI
            || propId == AmProtocol.PROP_IMAGE_PLACEHOLDER || propId == AmProtocol.PROP_A11Y_LABEL
            || propId == AmProtocol.PROP_A11Y_ROLE;
    }

    static boolean isWave3UnsettableProp(int propId) { return isWave3I32Prop(propId) || isWave3StrProp(propId); }

    static AmProtocol.LongObjMap<AlienViewReconciler.ShadowNode> stageWave3I32Prop(
            AmProtocol.LongObjMap<AlienViewReconciler.ShadowNode> baseNodes,
            AmProtocol.LongObjMap<AlienViewReconciler.ShadowNode> stagedNodes,
            int opCount, AlienViewReconciler.ShadowNode node, long nodeId, int propId, int val) {
        if ((propId == AmProtocol.PROP_IMAGE_FIT || propId == AmProtocol.PROP_IMAGE_ASPECT_Q4) && node.kind != AmProtocol.VIEW_IMAGE) {
            throw new AlienViewReconciler.PatchValidationException("OP_SET_PROP_I32: Wave 3 IMAGE prop on non-IMAGE node " + nodeId);
        }
        if (propId == AmProtocol.PROP_REFRESHING && node.kind != AmProtocol.VIEW_SCROLL_VIEW && node.kind != AmProtocol.VIEW_LAZY_LIST) {
            throw new AlienViewReconciler.PatchValidationException("OP_SET_PROP_I32: Wave 3 PROP_REFRESHING on non-scroll node " + nodeId);
        }
        if (stagedNodes == null) stagedNodes = new AmProtocol.LongObjMap<AlienViewReconciler.ShadowNode>(Math.min(opCount + 4, 64));
        AlienViewReconciler.ShadowNode mut = requireOverlayNodeMut(baseNodes, stagedNodes, nodeId, "OP_SET_PROP_I32");
        switch (propId) {
            case AmProtocol.PROP_IMAGE_FIT:       mut.imageFit = val; break;
            case AmProtocol.PROP_IMAGE_ASPECT_Q4: mut.imageAspectQ4 = val; break;
            case AmProtocol.PROP_REFRESHING:      mut.refreshing = (val != 0); break;
            case AmProtocol.PROP_NAV_TRANSITION:  mut.navTransition = val; break;
            case AmProtocol.PROP_A11Y_TRAITS:     mut.a11yTraits = val; break;
            case AmProtocol.PROP_ENABLED:         mut.enabled = (val != 0); break;
            default: break;
        }
        return stagedNodes;
    }

    static AmProtocol.LongObjMap<AlienViewReconciler.ShadowNode> stageWave3StrProp(
            AmProtocol.LongObjMap<AlienViewReconciler.ShadowNode> baseNodes,
            AmProtocol.LongObjMap<AlienViewReconciler.ShadowNode> stagedNodes,
            int opCount, AlienViewReconciler.ShadowNode node, long nodeId, int propId, String decoded) {
        if ((propId == AmProtocol.PROP_ASSET_ID || propId == AmProtocol.PROP_IMAGE_URI
                || propId == AmProtocol.PROP_IMAGE_PLACEHOLDER) && node.kind != AmProtocol.VIEW_IMAGE) {
            throw new AlienViewReconciler.PatchValidationException("OP_SET_PROP_STR: Wave 3 IMAGE prop on non-IMAGE node " + nodeId);
        }
        if (stagedNodes == null) stagedNodes = new AmProtocol.LongObjMap<AlienViewReconciler.ShadowNode>(Math.min(opCount + 4, 64));
        AlienViewReconciler.ShadowNode mut = requireOverlayNodeMut(baseNodes, stagedNodes, nodeId, "OP_SET_PROP_STR");
        switch (propId) {
            case AmProtocol.PROP_ASSET_ID:          mut.assetId = decoded; break;
            case AmProtocol.PROP_IMAGE_URI:         mut.imageUri = decoded; break;
            case AmProtocol.PROP_IMAGE_PLACEHOLDER: mut.imagePlaceholder = decoded; break;
            case AmProtocol.PROP_A11Y_LABEL:        mut.a11yLabel = decoded; break;
            case AmProtocol.PROP_A11Y_ROLE:         mut.a11yRole = decoded; break;
            default: break;
        }
        return stagedNodes;
    }

    static AmProtocol.LongObjMap<AlienViewReconciler.ShadowNode> stageWave3UnsetProp(
            AmProtocol.LongObjMap<AlienViewReconciler.ShadowNode> baseNodes,
            AmProtocol.LongObjMap<AlienViewReconciler.ShadowNode> stagedNodes,
            int opCount, long nodeId, int propId) {
        if (stagedNodes == null) stagedNodes = new AmProtocol.LongObjMap<AlienViewReconciler.ShadowNode>(Math.min(opCount + 4, 64));
        AlienViewReconciler.ShadowNode mut = requireOverlayNodeMut(baseNodes, stagedNodes, nodeId, "OP_UNSET_PROP");
        switch (propId) {
            case AmProtocol.PROP_IMAGE_FIT:         mut.imageFit = 0; break;
            case AmProtocol.PROP_IMAGE_ASPECT_Q4:   mut.imageAspectQ4 = 0; break;
            case AmProtocol.PROP_REFRESHING:        mut.refreshing = false; break;
            case AmProtocol.PROP_NAV_TRANSITION:    mut.navTransition = 0; break;
            case AmProtocol.PROP_A11Y_TRAITS:       mut.a11yTraits = 0; break;
            case AmProtocol.PROP_ENABLED:           mut.enabled = true; break;
            case AmProtocol.PROP_ASSET_ID:          mut.assetId = ""; break;
            case AmProtocol.PROP_IMAGE_URI:         mut.imageUri = ""; break;
            case AmProtocol.PROP_IMAGE_PLACEHOLDER: mut.imagePlaceholder = ""; break;
            case AmProtocol.PROP_A11Y_LABEL:        mut.a11yLabel = ""; break;
            case AmProtocol.PROP_A11Y_ROLE:         mut.a11yRole = ""; break;
            default: break;
        }
        return stagedNodes;
    }
}
