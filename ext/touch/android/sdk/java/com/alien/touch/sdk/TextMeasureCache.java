package com.alien.touch.sdk;

import com.alien.touch.AlienViewBackend.MeasuredSize;

import java.util.Arrays;

/** Bounded four-way cache keyed by the original text and primitive font/constraint fields. */
final class TextMeasureCache {
    private static final int WAYS = 4;
    private static final int BUCKETS = 256;
    private static final int CAPACITY = WAYS * BUCKETS;

    private final int[] hashes = new int[CAPACITY];
    private final int[] fontIds = new int[CAPACITY];
    private final int[] sizesAndWeights = new int[CAPACITY];
    private final int[] widths = new int[CAPACITY];
    private final int[] lines = new int[CAPACITY];
    private final String[] texts = new String[CAPACITY];
    private final MeasuredSize[] sizes = new MeasuredSize[CAPACITY];
    private final byte[] nextWay = new byte[BUCKETS];

    static int hash(int fontId, int sizeAndWeight, int width, int maxLines, String text) {
        int h = 31 * fontId + sizeAndWeight;
        h = 31 * h + width;
        h = 31 * h + maxLines;
        h = 31 * h + text.hashCode();
        return h ^ (h >>> 16);
    }

    MeasuredSize get(int hash, int fontId, int sizeAndWeight, int width, int maxLines, String text) {
        int start = (hash & (BUCKETS - 1)) * WAYS;
        for (int i = start; i < start + WAYS; i++) {
            String cached = texts[i];
            if (cached != null && hashes[i] == hash && fontIds[i] == fontId
                    && sizesAndWeights[i] == sizeAndWeight
                    && widths[i] == width && lines[i] == maxLines
                    && (cached == text || text.equals(cached))) {
                return sizes[i];
            }
        }
        return null;
    }

    /** Round-robin replacement within the bucket keeps even adversarial lookups bounded. */
    void put(int hash, int fontId, int sizeAndWeight, int width, int maxLines, String text,
             MeasuredSize size) {
        int bucket = hash & (BUCKETS - 1);
        int way = nextWay[bucket];
        nextWay[bucket] = (byte) ((way + 1) & (WAYS - 1));
        int i = bucket * WAYS + way;
        hashes[i] = hash;
        fontIds[i] = fontId;
        sizesAndWeights[i] = sizeAndWeight;
        widths[i] = width;
        lines[i] = maxLines;
        texts[i] = text;
        sizes[i] = size;
    }

    void clear() {
        Arrays.fill(texts, null);
        Arrays.fill(sizes, null);
        Arrays.fill(nextWay, (byte) 0);
    }
}
