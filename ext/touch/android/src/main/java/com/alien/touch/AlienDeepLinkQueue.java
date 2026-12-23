package com.alien.touch;

import java.util.ArrayList;
import java.util.Arrays;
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

    /* FIFO state, epoch stamping and drop accounting live in the am_and_s_dl ledger (am_android_leaf_s.aln): words
     * 0 count, 1 committed code epoch, 2 next ingress id, 3..6 overflow / stale-epoch / invalid-route / post-teardown
     * counters, 7 mounted, 8 torn down, 10 / 11.. reported slots, 27.. FIFO order (slot ids), 43.. ingress id and 59..
     * code epoch per slot. Java keeps only each slot's route. */
    private static final int DL_ENQ = 0, DL_MOUNT = 1, DL_ADVANCE = 2, DL_PEEK = 3, DL_POP = 4, DL_TEARDOWN = 5;
    private final long[] lg = new long[75];
    private final String[] routes = new String[FIFO_CAPACITY];
    private final long instanceGen;
    private final Diagnostic diag;

    public AlienDeepLinkQueue(long instanceGen, Diagnostic diag) {
        this.instanceGen = instanceGen;
        this.diag = (diag != null) ? diag : (reason, route, id) -> {};
        lg[1] = UNRESOLVED_CODE_EPOCH;
        lg[2] = 1L;
    }

    private long dl(int op, long v) {
        return AlienJniBridge.leafCall(AlienJniBridge.LEAF_DEEP_LINK, null, 0, 0, lg, null, op, v, 0L, 0L, 0L, 0L);
    }

    private Entry entry(int slot) { return new Entry(lg[43 + slot], instanceGen, lg[59 + slot], routes[slot]); }

    public long getInstanceGen()            { return instanceGen; }
    public long getCommittedCodeEpoch()     { return lg[1]; }
    public boolean isMounted()              { return lg[7] != 0L; }
    public boolean isTornDown()             { return lg[8] != 0L; }
    public int size()                       { return (int) lg[0]; }
    public long overflowDropCount()         { return lg[3]; }
    public long staleEpochDropCount()       { return lg[4]; }
    public long invalidRouteDropCount()     { return lg[5]; }
    public long postTeardownIgnoredCount()  { return lg[6]; }

    public long enqueueVerifiedUrl(String httpsUrl, Set<String> allowedHosts, Set<String> allowedRoutes) {
        String[] p = isTornDown() ? null : AlienImageUriValidator.parseDeepLinkUrl(httpsUrl);
        String reason = (p == null) ? "invalid-url" : (allowedHosts == null || !allowedHosts.contains(p[0]))
            ? "host-denied" : (allowedRoutes == null || !allowedRoutes.contains(p[1])) ? "route-denied" : null;
        if (reason == null) return enqueue(p[1]);
        if (dl(DL_ENQ, 0L) == 0L && lg[11] == 1L) diag.onDrop(reason, reason.startsWith("route") ? p[1] : httpsUrl, 0L);
        return 0L;
    }

    /** Ingress id, or 0 when dropped (ledger word 11 = reason: 0 torn down, 1 invalid route, 2 FIFO full). */
    public long enqueue(String route) {
        long id = dl(DL_ENQ, (!isTornDown() && AlienImageUriValidator.isValidDeepLinkRoute(route)) ? 1L : 0L);
        if (id > 0L) routes[(int) lg[11]] = route;
        else if (lg[11] != 0L) diag.onDrop((lg[11] == 2L) ? "overflow-drop-newest" : "invalid-route", route, 0L);
        return id;
    }

    /** MOUNT / ADVANCE: IAE on a non-positive or regressing epoch; stale entries are reported after the ledger op. */
    private void epochOp(int op, long epoch) {
        long r = dl(op, epoch);
        if (r == -1L) throw new IllegalArgumentException("codeEpoch must be positive: " + epoch);
        if (r == -2L) throw new IllegalArgumentException("codeEpoch regressed: " + epoch + " < " + lg[1]);
        int n = (int) lg[10];
        String[] dropped = new String[n];
        long[] ids = new long[n];
        for (int i = 0; i < n; i++) {
            int s = (int) lg[11 + i];
            dropped[i] = routes[s]; ids[i] = lg[43 + s]; routes[s] = null;
        }
        for (int i = 0; i < n; i++) diag.onDrop("stale-epoch", dropped[i], ids[i]);
    }

    public void markFirstMountCommitted(long codeEpoch) { epochOp(DL_MOUNT, codeEpoch); }

    public void onCodeEpochAdvanced(long newCodeEpoch) { epochOp(DL_ADVANCE, newCodeEpoch); }

    public Entry peekDrainable() {
        int s = (int) dl(DL_PEEK, 0L);
        return (s < 0) ? null : entry(s);
    }

    private boolean popExactHead(long ingressId, String dropReason) {
        int s = (int) dl(DL_POP, ingressId);
        if (s < 0) return false;
        String route = routes[s];
        routes[s] = null;
        if (dropReason != null) diag.onDrop(dropReason, route, ingressId);
        return true;
    }

    public boolean retireHead(long ingressId)      { return popExactHead(ingressId, null); }
    public boolean dropFaultedHead(long ingressId) { return popExactHead(ingressId, "app-trap"); }

    public int tearDown() {
        int dropped = (int) dl(DL_TEARDOWN, 0L);
        if (dropped >= 0) Arrays.fill(routes, null);
        return dropped;
    }

    public List<Entry> snapshot() {
        ArrayList<Entry> out = new ArrayList<Entry>(size());
        int h = (int) ((lg[9] >>> 16) & 15L);
        for (int i = 0, n = size(); i < n; i++) out.add(entry((int) lg[27 + ((h + i) & 15)]));
        return Collections.unmodifiableList(out);
    }
}
