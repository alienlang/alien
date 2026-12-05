/*
 * bench/mobile/compile/PulseFeedBench.java -- Matched Java pulse_feed
 * implementation for docs/EXP-MOBILE.md §7.2 compile & iteration suite.
 * The companion pulse_feed_bench_jni.c compiled with clang -shared -fPIC -O2
 * provides the JNI boundary mirrored across all comparable baselines.
 *
 * Build:
 *   $JAVA_HOME/bin/javac -Werror -d classes PulseFeedBench.java
 *   $JAVA_HOME/bin/java -cp classes com.alien.mobile.bench.PulseFeedBench 200
 */
package com.alien.mobile.bench;

public final class PulseFeedBench {
    private long bumped;
    private boolean filterOn = true;
    private String query = "";

    public void bump()                 { bumped += 1; }
    public void toggle(boolean v)      { filterOn = v; }
    public void setQuery(String q)     { query = q.length() <= 63 ? q : q.substring(0, 63); }

    public String rowText(long idx) {
        return idx == 0 ? ("Likes: " + bumped) : ("Pulse " + idx);
    }

    public long visibleHash() {
        long h = 0xcbf29ce484222325L;
        String header = "Pulse Feed (" + bumped + " likes)";
        for (int i = 0; i < header.length(); i++) {
            h = (h ^ (header.charAt(i) & 0xff)) * 0x100000001b3L;
        }
        h = (h ^ (filterOn ? 1L : 0L)) * 0x100000001b3L;
        for (int i = 0; i < query.length(); i++) {
            h = (h ^ (query.charAt(i) & 0xff)) * 0x100000001b3L;
        }
        for (long row = 0; row < 16; row++) {
            String s = rowText(row);
            for (int i = 0; i < s.length(); i++) {
                h = (h ^ (s.charAt(i) & 0xff)) * 0x100000001b3L;
            }
        }
        return h;
    }

    public static void main(String[] args) {
        int frames = args.length >= 1 ? Integer.parseInt(args[0]) : 200;
        PulseFeedBench bench = new PulseFeedBench();
        for (int t = 0; t < frames; t++) {
            if (t % 3 == 0) bench.bump();
            else if (t % 5 == 0) bench.toggle((t & 1) == 1);
            else bench.setQuery(String.format("q%03d", t));
        }
        long h = bench.visibleHash();
        System.out.printf("{\"impl\":\"java\",\"frames\":%d,\"bumped\":%d," +
                "\"filter_on\":%d,\"visible_hash\":\"%016x\"}%n",
                frames, bench.bumped, bench.filterOn ? 1 : 0, h);
    }
}
