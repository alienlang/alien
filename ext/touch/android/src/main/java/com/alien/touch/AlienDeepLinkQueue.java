package com.alien.touch;

import java.util.ArrayDeque;
import java.util.ArrayList;
import java.util.Collections;
import java.util.List;
import java.util.Set;

/** Bounded 16-entry Wave 3 deep-link ingress FIFO with instance/code-epoch stamping. */
public final class AlienDeepLinkQueue {

    public static final int FIFO_CAPACITY = 16;
    public static final long UNRESOLVED_CODE_EPOCH = -1L;

    public static final class Entry {
        public final long ingressId, instanceGen, codeEpoch;
        public final String route;

        public Entry(long ingressId, long instanceGen, long codeEpoch, String route) {
            this.ingressId = ingressId; this.instanceGen = instanceGen; this.codeEpoch = codeEpoch; this.route = route;
        }
    }

    public interface Diagnostic { void onDrop(String reason, String routeOrNull, long ingressIdOrZero); }

    private final ArrayDeque<Entry> fifo = new ArrayDeque<Entry>(FIFO_CAPACITY);
    private final long instanceGen;
    private final Diagnostic diag;
    private long committedCodeEpoch = UNRESOLVED_CODE_EPOCH, nextIngressId = 1L;
    private long overflowDropCount, staleEpochDropCount, invalidRouteDropCount, postTeardownIgnoredCount;
    private boolean firstMountCommitted, tornDown;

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

    public long enqueueVerifiedUrl(String httpsUrl, Set<String> allowedHosts, Set<String> allowedRoutes) {
        if (tornDown) { postTeardownIgnoredCount++; return 0L; }
        String[] parsed = AlienImageUriValidator.parseDeepLinkUrl(httpsUrl);
        if (parsed == null) { invalidRouteDropCount++; diag.onDrop("invalid-url", httpsUrl, 0L); return 0L; }
        if (allowedHosts == null || !allowedHosts.contains(parsed[0])) {
            invalidRouteDropCount++; diag.onDrop("host-denied", httpsUrl, 0L); return 0L;
        }
        if (allowedRoutes == null || !allowedRoutes.contains(parsed[1])) {
            invalidRouteDropCount++; diag.onDrop("route-denied", parsed[1], 0L); return 0L;
        }
        return enqueue(parsed[1]);
    }

    public long enqueue(String route) {
        if (tornDown) { postTeardownIgnoredCount++; return 0L; }
        if (!AlienImageUriValidator.isValidDeepLinkRoute(route)) {
            invalidRouteDropCount++; diag.onDrop("invalid-route", route, 0L); return 0L;
        }
        if (fifo.size() >= FIFO_CAPACITY) {
            overflowDropCount++; diag.onDrop("overflow-drop-newest", route, 0L); return 0L;
        }
        long id = nextIngressId++;
        fifo.addLast(new Entry(id, instanceGen, firstMountCommitted ? committedCodeEpoch : UNRESOLVED_CODE_EPOCH, route));
        return id;
    }

    private void checkPositiveMonotonicEpoch(long epoch) {
        if (epoch <= 0L) throw new IllegalArgumentException("codeEpoch must be positive: " + epoch);
        if (committedCodeEpoch > 0L && epoch < committedCodeEpoch) {
            throw new IllegalArgumentException("codeEpoch regressed: " + epoch + " < " + committedCodeEpoch);
        }
    }

    public void markFirstMountCommitted(long codeEpoch) {
        if (tornDown) return;
        if (firstMountCommitted) { if (codeEpoch != committedCodeEpoch) onCodeEpochAdvanced(codeEpoch); return; }
        checkPositiveMonotonicEpoch(codeEpoch);
        firstMountCommitted = true;
        committedCodeEpoch = codeEpoch;
        if (fifo.isEmpty()) return;
        ArrayList<Entry> snap = new ArrayList<Entry>(fifo);
        fifo.clear();
        for (Entry e : snap) {
            fifo.addLast(new Entry(e.ingressId, e.instanceGen,
                (e.codeEpoch == UNRESOLVED_CODE_EPOCH) ? codeEpoch : e.codeEpoch, e.route));
        }
    }

    public void onCodeEpochAdvanced(long newCodeEpoch) {
        if (tornDown) return;
        checkPositiveMonotonicEpoch(newCodeEpoch);
        committedCodeEpoch = newCodeEpoch;
        if (!firstMountCommitted || fifo.isEmpty()) return;
        ArrayList<Entry> kept = new ArrayList<Entry>(fifo.size());
        for (Entry e : fifo) {
            if (e.codeEpoch == newCodeEpoch) kept.add(e);
            else if (e.codeEpoch == UNRESOLVED_CODE_EPOCH) kept.add(new Entry(e.ingressId, e.instanceGen, newCodeEpoch, e.route));
            else { staleEpochDropCount++; diag.onDrop("stale-epoch", e.route, e.ingressId); }
        }
        fifo.clear();
        fifo.addAll(kept);
    }

    public Entry peekDrainable() {
        if (tornDown || !firstMountCommitted || fifo.isEmpty()) return null;
        Entry head = fifo.peekFirst();
        return (head.codeEpoch == committedCodeEpoch && head.codeEpoch > 0L) ? head : null;
    }

    private boolean popExactHead(long ingressId, String dropReason) {
        if (tornDown) return false;
        Entry head = fifo.peekFirst();
        if (head == null || head.ingressId != ingressId) return false;
        fifo.pollFirst();
        if (dropReason != null) diag.onDrop(dropReason, head.route, head.ingressId);
        return true;
    }

    public boolean retireHead(long ingressId)      { return popExactHead(ingressId, null); }
    public boolean dropFaultedHead(long ingressId) { return popExactHead(ingressId, "app-trap"); }

    public int tearDown() {
        if (tornDown) return 0;
        tornDown = true;
        int n = fifo.size();
        fifo.clear();
        firstMountCommitted = false;
        return n;
    }

    public List<Entry> snapshot() { return Collections.unmodifiableList(new ArrayList<Entry>(fifo)); }
}
