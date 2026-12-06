package com.alien.mobile;

import java.util.ArrayDeque;
import java.util.ArrayList;
import java.util.Collections;
import java.util.List;
import java.util.Set;

/**
 * Host-owned Wave 3 deep-link ingress FIFO described in
 * docs/EXP-MOBILE-WAVE3.md section A.5.4:
 *
 * <ul>
 *   <li>Bounded 16 entries; overflow drops the newest incoming entry with a
 *       host diagnostic while preserving head-and-older arrival order.</li>
 *   <li>Stamps each entry with {@code (instanceGen, codeEpoch, ingressId)}.
 *       Cold-launch entries arriving before first mount hold
 *       {@link #UNRESOLVED_CODE_EPOCH} and are stamped when
 *       {@link #markFirstMountCommitted} runs with a positive code epoch.</li>
 *   <li>{@link #onCodeEpochAdvanced} rejects non-positive or regressed epochs
 *       and immediately dequeues and frees every stale-epoch entry without
 *       head-of-line blocking.</li>
 *   <li>{@link #tearDown} sets a terminal torn-down state so all late OS
 *       callbacks are ignored.</li>
 * </ul>
 *
 * Pure JVM with zero Android SDK dependencies.
 */
public final class AlienDeepLinkQueue {

    public static final int FIFO_CAPACITY = 16;

    /** Marker for cold-launch entries awaiting the first successful mount. */
    public static final long UNRESOLVED_CODE_EPOCH = -1L;

    /** Immutable snapshot of one FIFO entry. */
    public static final class Entry {
        public final long ingressId;
        public final long instanceGen;
        public final long codeEpoch;
        public final String route;

        public Entry(long ingressId, long instanceGen, long codeEpoch, String route) {
            this.ingressId = ingressId;
            this.instanceGen = instanceGen;
            this.codeEpoch = codeEpoch;
            this.route = route;
        }
    }

    public interface Diagnostic {
        void onDrop(String reason, String routeOrNull, long ingressIdOrZero);
    }

    private final ArrayDeque<Entry> fifo = new ArrayDeque<Entry>(FIFO_CAPACITY);
    private final long instanceGen;
    private long committedCodeEpoch = UNRESOLVED_CODE_EPOCH;
    private boolean firstMountCommitted;
    private boolean tornDown;
    private long nextIngressId = 1L;
    private long overflowDropCount;
    private long staleEpochDropCount;
    private long invalidRouteDropCount;
    private long postTeardownIgnoredCount;
    private final Diagnostic diag;

    public AlienDeepLinkQueue(long instanceGen, Diagnostic diag) {
        this.instanceGen = instanceGen;
        this.diag = (diag != null) ? diag : (reason, route, id) -> {};
    }

    public long getInstanceGen()            { return instanceGen; }
    public long getCommittedCodeEpoch()     { return committedCodeEpoch; }
    public boolean isMounted()              { return firstMountCommitted; }
    public boolean isTornDown()             { return tornDown; }
    public int size()                       { return fifo.size(); }
    public long overflowDropCount()         { return overflowDropCount; }
    public long staleEpochDropCount()       { return staleEpochDropCount; }
    public long invalidRouteDropCount()     { return invalidRouteDropCount; }
    public long postTeardownIgnoredCount()  { return postTeardownIgnoredCount; }

    /**
     * Validate a verified App Link HTTPS URL against compiled exact host and
     * route allowlists and enqueue its bare route. Returns assigned ingress id,
     * or 0 on reject/drop/teardown.
     */
    public long enqueueVerifiedUrl(String httpsUrl, Set<String> allowedHosts, Set<String> allowedRoutes) {
        if (tornDown) {
            postTeardownIgnoredCount++;
            return 0L;
        }
        String[] parsed = AlienImageUriValidator.parseDeepLinkUrl(httpsUrl);
        if (parsed == null) {
            invalidRouteDropCount++;
            diag.onDrop("invalid-url", httpsUrl, 0L);
            return 0L;
        }
        if (allowedHosts == null || !allowedHosts.contains(parsed[0])) {
            invalidRouteDropCount++;
            diag.onDrop("host-denied", httpsUrl, 0L);
            return 0L;
        }
        if (allowedRoutes == null || !allowedRoutes.contains(parsed[1])) {
            invalidRouteDropCount++;
            diag.onDrop("route-denied", parsed[1], 0L);
            return 0L;
        }
        return enqueue(parsed[1]);
    }

    /**
     * Enqueue a validated canonical route. Returns the assigned ingress id, or
     * 0 on reject, overflow, or post-teardown.
     */
    public long enqueue(String route) {
        if (tornDown) {
            postTeardownIgnoredCount++;
            return 0L;
        }
        if (!AlienImageUriValidator.isValidDeepLinkRoute(route)) {
            invalidRouteDropCount++;
            diag.onDrop("invalid-route", route, 0L);
            return 0L;
        }
        if (fifo.size() >= FIFO_CAPACITY) {
            overflowDropCount++;
            diag.onDrop("overflow-drop-newest", route, 0L);
            return 0L;
        }
        long id = nextIngressId++;
        long epoch = firstMountCommitted ? committedCodeEpoch : UNRESOLVED_CODE_EPOCH;
        fifo.addLast(new Entry(id, instanceGen, epoch, route));
        return id;
    }

    /**
     * Mark the first successful viewport mount as committed and stamp every
     * cold-launched unresolved entry with {@code codeEpoch}. Rejects
     * {@code codeEpoch <= 0}.
     */
    public void markFirstMountCommitted(long codeEpoch) {
        if (tornDown) return;
        if (codeEpoch <= 0L) {
            throw new IllegalArgumentException("codeEpoch must be positive: " + codeEpoch);
        }
        if (firstMountCommitted) {
            if (codeEpoch != committedCodeEpoch) {
                onCodeEpochAdvanced(codeEpoch);
            }
            return;
        }
        if (committedCodeEpoch > 0L && codeEpoch < committedCodeEpoch) {
            throw new IllegalArgumentException(
                "codeEpoch regressed: " + codeEpoch + " < " + committedCodeEpoch);
        }
        firstMountCommitted = true;
        committedCodeEpoch = codeEpoch;
        rebuildWithEpoch(codeEpoch);
    }

    private void rebuildWithEpoch(long newEpoch) {
        if (fifo.isEmpty()) return;
        ArrayList<Entry> snapshot = new ArrayList<Entry>(fifo);
        fifo.clear();
        for (Entry e : snapshot) {
            long stamped = (e.codeEpoch == UNRESOLVED_CODE_EPOCH) ? newEpoch : e.codeEpoch;
            fifo.addLast(new Entry(e.ingressId, e.instanceGen, stamped, e.route));
        }
    }

    /**
     * Code replacement (dev reload): immediately dequeue and free every entry
     * whose stamped {@code codeEpoch} differs from {@code newCodeEpoch}.
     * Rejects non-positive or regressed code epochs.
     */
    public void onCodeEpochAdvanced(long newCodeEpoch) {
        if (tornDown) return;
        if (newCodeEpoch <= 0L) {
            throw new IllegalArgumentException("newCodeEpoch must be positive: " + newCodeEpoch);
        }
        if (committedCodeEpoch > 0L && newCodeEpoch < committedCodeEpoch) {
            throw new IllegalArgumentException(
                "newCodeEpoch regressed: " + newCodeEpoch + " < " + committedCodeEpoch);
        }
        committedCodeEpoch = newCodeEpoch;
        if (!firstMountCommitted) {
            return;
        }
        if (fifo.isEmpty()) return;
        ArrayList<Entry> kept = new ArrayList<Entry>(fifo.size());
        for (Entry e : fifo) {
            if (e.codeEpoch == newCodeEpoch) {
                kept.add(e);
            } else if (e.codeEpoch == UNRESOLVED_CODE_EPOCH) {
                kept.add(new Entry(e.ingressId, e.instanceGen, newCodeEpoch, e.route));
            } else {
                staleEpochDropCount++;
                diag.onDrop("stale-epoch", e.route, e.ingressId);
            }
        }
        fifo.clear();
        for (Entry e : kept) fifo.addLast(e);
    }

    /**
     * Return the current head entry for dispatch, or null if torn down, empty,
     * pre-first-mount, or epoch-mismatched.
     */
    public Entry peekDrainable() {
        if (tornDown || !firstMountCommitted || fifo.isEmpty()) return null;
        Entry head = fifo.peekFirst();
        if (head.codeEpoch != committedCodeEpoch || head.codeEpoch <= 0L) return null;
        return head;
    }

    /**
     * Retire the exact submitted head token after its committed turn.
     * Unrelated or duplicate ids leave the FIFO unchanged.
     */
    public boolean retireHead(long ingressId) {
        if (tornDown) return false;
        Entry head = fifo.peekFirst();
        if (head == null || head.ingressId != ingressId) return false;
        fifo.pollFirst();
        return true;
    }

    /**
     * Dequeue and drop the exact submitted head token after a terminal
     * deterministic app trap on an admitted turn, preventing head-of-line
     * spin without counting as a commit-based retirement.
     */
    public boolean dropFaultedHead(long ingressId) {
        if (tornDown) return false;
        Entry head = fifo.peekFirst();
        if (head == null || head.ingressId != ingressId) return false;
        fifo.pollFirst();
        diag.onDrop("app-trap", head.route, head.ingressId);
        return true;
    }

    /**
     * Permanently tear down this queue, releasing all pending entries.
     * Late OS callbacks after teardown are ignored.
     */
    public int tearDown() {
        if (tornDown) return 0;
        tornDown = true;
        int n = fifo.size();
        fifo.clear();
        firstMountCommitted = false;
        return n;
    }

    /** Return an immutable snapshot in oldest-first arrival order. */
    public List<Entry> snapshot() {
        return Collections.unmodifiableList(new ArrayList<Entry>(fifo));
    }
}
