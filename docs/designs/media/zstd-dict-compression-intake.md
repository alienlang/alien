# Pure-Alien Zstd Dictionary Compression: Intake Design

Status: draft v2, under design review.

This intake asks for one new opt-in compressor module and no caller changes. It doesn't authorize implementation, a public API, or a wire-format change in Parquet, HTTP, WebSocket, AlienFS, or AlienDB. The [design review guide](../../design-review.md) governs approval.

## At a Glance

- **The dictionary win is real on 4 KiB frames.** Live `zstd 1.5.5` with a trained 32 KiB dictionary produced level-3 frames that were **1.3583x smaller** for JSON, **1.7668x smaller** for records, and **1.5443x smaller** for a Parquet-like byte-array page payload. Those gains correspond to 26.38%, 43.40%, and 35.25% fewer wire bytes on held-out data.
- **Speed also improved at level 3, but the host was shared.** The same CLI benchmark measured compression at 1.463x, 2.402x, and 1.684x the no-dictionary speed for those three fixtures. Sizes are exact, while speeds are directional evidence from a pinned CPU on a loaded host rather than publishable Alien performance claims.
- **Alien can already decode the result.** The current decoder in [`lib/compressors_mods/zstd.aln`](../../../lib/compressors_mods/zstd.aln) decoded all 768 formatted-dictionary level-3 frames exactly through `prepare-dict` and `decompress-prepared-dict`, and it also decoded the raw-dictionary check frame. The missing piece is dictionary-aware compression, not dictionary decompression.
- **The first caller should own its wire format.** Alien RPC records and Alien DW pages can negotiate or store a dictionary identity. Standard Parquet, `Content-Encoding: zstd`, and RFC 6455 WebSocket framing can't simply receive these frames, because none of those paths in the repository carries an external Zstd dictionary.
- **The design protects decompress-only size by construction.** A new `lib/compress/zstd_dict_comp.aln` won't be imported by `zstd`, and the implementation gate is **+0 B** for standalone decompress-only `-Os` binaries on x86-64 and AArch64 with the same compiler. Dead-code elimination shouldn't need to rescue a bad import.
- **Warm allocation isn't measured yet.** No Alien dictionary compressor exists, and the CLI can't measure a future `ZstdCDict` workspace. The design makes 0 B of steady-state scratch allocation an executable acceptance test, so nobody should present it as a result before that test passes.

## 1. Decision and Scope

The recommended decision is to build dictionary compression in two gated waves, then expose it only after entropy reuse passes interop and size checks.

- **Wave A, content matches:** The encoder indexes raw or formatted dictionary content, emits correct `DictID` headers, initializes repeat offsets from the dictionary, and chooses raw, RLE, or compressed blocks. It may emit raw literals and predefined or freshly built sequence tables while the match finder is being proven.
- **Wave B, entropy reuse:** The encoder seeds Huffman and FSE encoding from a formatted dictionary when doing so is legal and smaller. This wave also adds the warm workspace allocation probe, the Lean roots, and the full external-oracle matrix.
- **Public exposure:** The module shouldn't enter the library guide or a production caller until Wave B passes. A content-only encoder can be correct while still losing much of the small-frame win, because trained dictionaries also save the cost of describing literal and sequence distributions.

Several attractive features stay out of this intake.

- **Dictionary training stays out.** Callers can use dictionaries produced by `zstd --train` or supply raw content, but Alien won't grow a Cover or FastCover trainer in this work.
- **Streaming and parallel dictionary compression stay out.** One call produces one complete frame, and callers that need independent records already have the right unit of parallelism.
- **Long-distance matching stays out.** A call accepts at most 1 MiB of input and a dictionary of at most 1 MiB, which keeps offsets, indexes, and work bounds small enough to reason about.
- **Caller format changes stay out.** RPC negotiation, DW manifests, and any storage format each need their own reviewed design before they store dictionary-dependent bytes.

## 2. What Exists Today

Alien's Zstd decoder is mature, while its production compressor is deliberately narrower.

- [`lib/compressors_mods/zstd.aln`](../../../lib/compressors_mods/zstd.aln) exports `decompress-dict`, `prepare-dict`, `decompress-prepared-dict`, and prepared range and workspace variants. The parser accepts raw content and formatted dictionaries, checks a nonzero frame `DictID`, and pre-warms Huffman and FSE tables once for repeated frames.
- The same module exports parallel multi-frame compression through `zstd-compress-opts-par`. Its frame encoder lives in [`lib/compressors_mods/zstd_fse.aln`](../../../lib/compressors_mods/zstd_fse.aln), uses raw literals with predefined sequence tables, and always writes an XXH64 checksum.
- Newer entropy encoders already exist as opt-in leaves. [`lib/compress/zstd_huff_enc.aln`](../../../lib/compress/zstd_huff_enc.aln) plans and commits Huffman literal sections, and [`lib/compress/zstd_fse_enc.aln`](../../../lib/compress/zstd_fse_enc.aln) writes predefined, RLE, custom, and repeat FSE sequence sections with a reusable workspace. Production frame compression doesn't use either leaf yet.
- Neither entropy leaf can accept dictionary tables today. Wave B must add encoder-facing seeding to those opt-in leaves or keep the seeded state in the new module, and it must not move either leaf into the `zstd` import chain.
- The decoder benchmark already contains `dict_4k_l3_nocheck` in [`bench/zstd/run_bench.aln`](../../../bench/zstd/run_bench.aln). That workload trains on 64 JSON chunks and decodes the next 256 chunks of 4 KiB each, so the project already treats small dictionary frames as a first-class shape.

## 3. Production Callers and Concrete Use Cases

A dictionary helps only when many independently decoded units share structure and the format can identify the dictionary for as long as the bytes live. That test separates the real callers from the merely plausible ones.

### Good first callers

- **Alien RPC and record transport:** [`lib/web/aln_rpc.aln`](../../../lib/web/aln_rpc.aln) defines the owned ALNR binary protocol, schema hashes, framed payloads, and a compressed flag, although its bounded decompression path currently uses Deflate.
  A future protocol version can negotiate a codec and a dictionary digest per service or schema, then compress each request, response, or stream record independently. JSON and CBOR-like bodies both repeat field names, enum strings, and routing metadata, which is exactly what the JSON baseline captures.
- **Alien DW column pages:** [`lib/dw/format.aln`](../../../lib/dw/format.aln) owns the ALNDW page format and already has a ZSTD codec tag on decode, while a ZSTD encode request currently falls back to LZ4. A DW design can store one dictionary per table, column type, or stripe family in the manifest and retain it with every stripe that references it. Small string pages are the promising case, whereas large numeric pages should keep their current codec unless a real corpus proves otherwise.
- **Application messages over an owned channel:** A binary WebSocket subprotocol or an internal HTTP API can use dictionary frames when both ends negotiate the dictionary outside the message. The transport design must name the dictionary by content digest, cap decoded output, and define what happens when the peer doesn't have it.

### Callers that need a separate format decision

- **Parquet:** The reader in [`lib/data/parquet.aln`](../../../lib/data/parquet.aln) and [`lib/data/parquet_pages.aln`](../../../lib/data/parquet_pages.aln) decodes ZSTD pages with `empty-dictionary`. The writer in [`lib/data/parquet_write.aln`](../../../lib/data/parquet_write.aln) doesn't write ZSTD at all today.
  More importantly, standard Parquet page metadata has no external Zstd dictionary slot, and page and row-group headers sit outside the page codec. Putting dictionary frames in a standard ZSTD page would create files that other readers can't read, so this intake rejects that path.
- **Alien-only Parquet-like sidecars:** The Parquet-like baseline below still matters, because it estimates the value for DW and any future owned columnar sidecar. It doesn't justify an incompatible Parquet file, and an Alien-only profile would need explicit file metadata, reader refusal rules, and a compatibility decision of its own.
- **HTTP content encoding:** [`lib/web/compress_mods/compress_core.aln`](../../../lib/web/compress_mods/compress_core.aln) encodes gzip or Deflate, while the request and browser paths can decode ordinary Zstd bodies. A dictionary frame must not travel under plain `Content-Encoding: zstd`, because the recipient has no way to learn which dictionary to use. Standardized dictionary transport, if the project wants it, belongs in a web design that covers negotiation, caching, and privacy.
- **WebSocket framing:** [`lib/net_mods/websocket.aln`](../../../lib/net_mods/websocket.aln) implements RFC 6455 messages without a compression extension. Dictionary compression can live inside a negotiated application subprotocol, but it must not appear as an invented frame-level extension.
- **AlienDB pages:** [`lib/db/pager.aln`](../../../lib/db/pager.aln) stores sealed 4 KiB pages at fixed `pid * 4096` offsets. Compressing a page doesn't save file space until the database has variable-length page allocation, and the WAL-before-page rule would need to cover dictionary retention too. Heap records, WAL blocks, backups, and replication streams are more plausible, but each one has durability and recovery rules that this codec intake shouldn't decide.
- **AlienFS metadata and small blocks:** AlienFS inlines small payloads up to 4 KiB, and encrypted Spaces seal payloads with AEAD. A shared dictionary across Spaces can leak which strings a Space contains through compressed length, while a per-Space dictionary becomes recovery-critical metadata. Unencrypted sync transport is the only sensible first AlienFS candidate, and it still needs the AlienFS owners to design dictionary lifetime.

### Dictionary identity and lifetime

`DictID` is a 32-bit consistency check, not an identity or a security mechanism. Any caller that stores or negotiates dictionaries should identify the exact dictionary bytes with a content digest such as SHA-256, then use `DictID` only to catch a wrong-dictionary mistake inside the frame.

- **Retention:** Stored data must retain its dictionary for at least as long as any frame that references it, including backups, snapshots, and replicas.
- **Privacy:** A dictionary trained on private data contains pieces of that data. Callers must treat it with the same classification as the training corpus, and they must not compress attacker-controlled text together with secrets under a length-revealing transport.
- **Encryption:** Compression before AEAD still reveals approximate plaintext length. Encrypted callers need their own leakage analysis, so this design gives them no default.

## 4. RFC 8878 Compatibility and Exact Scope

The encoder will emit ordinary RFC 8878 frames. It won't invent a dictionary header, a frame flag, or an Alien-only block type.

### Raw content dictionaries

- Any dictionary without the formatted magic is raw content when it holds from eight bytes through 1 MiB. An empty dictionary isn't a zero-length raw dictionary in this module: `prepare-cdict` returns `Err` for `""` and for raw dictionaries shorter than eight bytes. That deliberately differs from `zstd/prepare-dict`, where `""` disables dictionary decoding, because callers who don't want a dictionary should use the existing no-dictionary compressor instead of preparing a meaningless `ZstdCDict`.
- Raw dictionaries have `DictID` zero, default repeat offsets of 1, 4, and 8, and no Huffman or FSE tables. The frame therefore carries no dictionary ID field, and the caller is entirely responsible for supplying the same bytes to the decoder.
- The content behaves as history that sits immediately before the frame. A match may start in the dictionary and continue across the boundary into the new input, and the match finder must handle that boundary exactly rather than stopping at the end of the dictionary.

### Formatted dictionaries

- A formatted dictionary starts with the little-endian magic `0xEC30A437`, followed by a nonzero 32-bit `DictID`.
- Entropy tables follow in wire order: the Huffman tree description, then offset, match-length, and literal-length FSE tables. Three 32-bit repeat offsets follow the tables, and the remaining bytes are content.
- The parser must reject truncated tables, invalid FSE counts, a zero `DictID`, and any repeat offset outside the range from 1 through the content length. Those checks mirror the decoder's current behavior, because an encoder that accepts a dictionary the decoder rejects would be worse than useless.
- The frame writes the smallest legal `DictID` field for the value: one byte, two bytes, or four bytes. The external oracle tests must cover each width, including dictionaries whose IDs sit on the boundaries.

### Frame and offset rules

- One call emits one single-segment frame with its content size present. Single-segment framing keeps the window equal to the input size, which is what makes dictionary history reachable throughout a small frame.
- An offset into the dictionary is legal only while the output position hasn't passed the window, and the part beyond the output position can't exceed the dictionary content length. Offsets that stay inside produced output can't exceed the window. The decoder's sequence validation already encodes this rule, and the encoder will share the same pure predicate shape in Lean.
- Blocks hold at most 128 KiB of regenerated content. Raw and RLE blocks don't change entropy tables or repeat offsets, while a compressed block commits new tables only after the block is accepted as smaller than its raw form.
- The caller chooses whether the frame carries the four-byte XXH64 content checksum. DW and RPC formats that already authenticate or checksum the outer record shouldn't pay for a second checksum on every 4 KiB frame unless they want defense in depth.
- Empty input still produces a valid frame with the dictionary ID when the dictionary has one. That choice keeps wrong-dictionary errors consistent, and the oracle matrix must confirm that `zstd -D` agrees.

### Entropy reuse rules

Dictionary entropy is an initial state, not a promise that every block can use it.

- Treeless Huffman literals are legal only when every literal in the block has a code in the active tree. Otherwise the encoder builds a fresh tree or writes raw literals, whichever is smaller.
- FSE repeat mode is legal only for lanes whose active table can encode every symbol the block uses. Each lane decides independently among predefined, RLE, custom, and repeat modes.
- A failed or rejected block must not leave pending tables behind. The existing FSE encoder's committed and pending mask discipline is the model here, and the Huffman side must follow the same rule.
- Repeat-offset codes must model the decoder's exact state, including the shifted meaning of repeat codes when the literal length is zero. The encoder shouldn't use a repeat code unless it can prove the decoder will resolve it to the intended distance.

### Interop contract

Every emitted frame must decode in three places: Alien's prepared-dictionary decoder, the system `zstd -dc -D` CLI, and a fresh Alien one-shot `decompress-dict` call. Dictionaries produced by `zstd --train` with `--maxdict` values from small through 1 MiB must work, as must raw dictionaries and formatted dictionaries with boundary `DictID` values. Missing system `zstd` in a test environment should print a skip for the external oracle, never a pass.

## 5. Live Empirical ROI Baseline

These numbers come from the system `zstd 1.5.5` CLI on 2026-12-26. They estimate the prize for an Alien implementation, and they say nothing about how fast Alien's encoder will be.

### Method

- **Fixtures:** Each fixture has 256 training chunks and 256 later held-out chunks, and every chunk is exactly 4 KiB. No held-out chunk appears in training.
  - **JSON:** The generator matches the telemetry JSON in [`bench/zstd/run_bench.aln`](../../../bench/zstd/run_bench.aln), with services, regions, statuses, latencies, and request IDs. Training uses chunks 0 through 255 rather than the decoder benchmark's 64 chunks, because 32 KiB of dictionary deserves more than 256 KiB of source.
  - **Record:** The generator matches the match-heavy record corpus in the same benchmark runner. Records share a long header and payload pattern while sequence numbers change.
  - **Parquet-like:** Each chunk is a PLAIN-like byte-array page payload with 64 length-prefixed 60-byte catalog URLs. Categories and colors repeat, while model IDs stay distinct across training and holdout. Headers aren't included, because Parquet headers aren't part of the page codec.
- **Dictionary:** `zstd --train --maxdict=32768` produced exactly 32,768 bytes for each fixture.
- **Sizes:** The CLI compressed each held-out chunk as its own file at `-1`, `-3`, `-6`, and `-9`, with and without `-D`, always with `--no-check`. Reported frame bytes are those exact individual-frame totals for 1,048,576 raw bytes.
- **Speeds:** `zstd -b<level> -i1 -B4096 --no-check` ran on one pinned CPU of a shared x86-64 host. The CPU measured 84.3% idle in a two-second pre-sample and the host stayed loaded, so each speed below is the median of three interleaved rounds and deserves only directional weight.
- **A CLI wrinkle:** At levels 6 and 9, the benchmark mode's dictionary frames were up to 0.94% larger in total than the individual-file frames whose sizes appear below. Levels 1 and 3 matched exactly. Speed and size therefore come from byte-identical arms at levels 1 and 3, and from nearly identical arms at levels 6 and 9.
- **Holdout digests:** JSON is `7059e3a4dc18e60892f46aee99696c94c44cd4263ad9789572a5ce172a197e9d`, record is `0ddff6f156e9b16445803c78815bb8bb24f35f866d188ff839c00a41dff468df`, and Parquet-like is `76bd9f30476310229f42945bd39dfa9bd6f502ea2e35dcc8e488afdbd12437de`.
- **Decode check:** Alien's current decoder reproduced all three held-out corpora exactly from the formatted-dictionary level-3 frames, and the system CLI did the same. A raw-dictionary JSON frame also decoded exactly in Alien.

### JSON, 256 frames of 4 KiB

- **Level 1:** **1.3223x smaller** with the dictionary, saving 24.38% of wire bytes.
  - Frames: 150,078 B with the dictionary (6.987x ratio) against 198,454 B without it (5.284x).
  - Compression: 404.6 MB/s with the dictionary against 301.8 MB/s without it, or 1.341x the speed.
  - Decompression: 1,023.0 MB/s with the dictionary against 688.9 MB/s without it, or 1.485x the speed.
- **Level 3:** **1.3583x smaller** with the dictionary, saving 26.38% of wire bytes.
  - Frames: 150,638 B with the dictionary (6.961x ratio) against 204,610 B without it (5.125x).
  - Compression: 378.6 MB/s with the dictionary against 258.8 MB/s without it, or 1.463x the speed.
  - Decompression: 1,120.1 MB/s with the dictionary against 634.8 MB/s without it, or 1.764x the speed.
- **Level 6:** **1.3316x smaller** with the dictionary, saving 24.90% of wire bytes.
  - Frames: 137,812 B with the dictionary (7.609x ratio) against 183,508 B without it (5.714x).
  - Compression: 77.0 MB/s with the dictionary against 85.4 MB/s without it, or 0.902x the speed.
  - Decompression: 981.9 MB/s with the dictionary against 740.3 MB/s without it, or 1.326x the speed.
- **Level 9:** **1.5184x smaller** with the dictionary, saving 34.14% of wire bytes.
  - Frames: 120,717 B with the dictionary (8.686x ratio) against 183,302 B without it (5.720x).
  - Compression: 38.0 MB/s with the dictionary against 44.1 MB/s without it, or 0.862x the speed.
  - Decompression: 1,004.8 MB/s with the dictionary against 730.6 MB/s without it, or 1.375x the speed.

### Record, 256 frames of 4 KiB

- **Level 1:** **1.8323x smaller** with the dictionary, saving 45.42% of wire bytes.
  - Frames: 29,420 B with the dictionary (35.642x ratio) against 53,907 B without it (19.452x).
  - Compression: 1,888.2 MB/s with the dictionary against 778.2 MB/s without it, or 2.426x the speed.
  - Decompression: 5,531.6 MB/s with the dictionary against 1,786.3 MB/s without it, or 3.097x the speed.
- **Level 3:** **1.7668x smaller** with the dictionary, saving 43.40% of wire bytes.
  - Frames: 30,118 B with the dictionary (34.816x ratio) against 53,213 B without it (19.705x).
  - Compression: 1,771.1 MB/s with the dictionary against 737.4 MB/s without it, or 2.402x the speed.
  - Decompression: 5,823.7 MB/s with the dictionary against 1,749.3 MB/s without it, or 3.329x the speed.
- **Level 6:** **2.1332x smaller** with the dictionary, saving 53.12% of wire bytes.
  - Frames: 21,824 B with the dictionary (48.047x ratio) against 46,554 B without it (22.524x).
  - Compression: 191.2 MB/s with the dictionary against 278.2 MB/s without it, or 0.687x the speed.
  - Decompression: 6,285.6 MB/s with the dictionary against 1,432.2 MB/s without it, or 4.389x the speed.
- **Level 9:** **2.2812x smaller** with the dictionary, saving 56.16% of wire bytes.
  - Frames: 20,411 B with the dictionary (51.373x ratio) against 46,561 B without it (22.520x).
  - Compression: 88.1 MB/s with the dictionary against 224.4 MB/s without it, or 0.393x the speed.
  - Decompression: 6,225.5 MB/s with the dictionary against 1,444.2 MB/s without it, or 4.311x the speed.

### Parquet-like byte-array page, 256 frames of 4 KiB

- **Level 1:** **1.4560x smaller** with the dictionary, saving 31.32% of wire bytes.
  - Frames: 73,098 B with the dictionary (14.345x ratio) against 106,432 B without it (9.852x).
  - Compression: 813.7 MB/s with the dictionary against 486.9 MB/s without it, or 1.671x the speed.
  - Decompression: 2,058.4 MB/s with the dictionary against 971.4 MB/s without it, or 2.119x the speed.
- **Level 3:** **1.5443x smaller** with the dictionary, saving 35.25% of wire bytes.
  - Frames: 68,486 B with the dictionary (15.311x ratio) against 105,764 B without it (9.914x).
  - Compression: 729.1 MB/s with the dictionary against 433.0 MB/s without it, or 1.684x the speed.
  - Decompression: 2,319.5 MB/s with the dictionary against 969.5 MB/s without it, or 2.392x the speed.
- **Level 6:** **1.6207x smaller** with the dictionary, saving 38.30% of wire bytes.
  - Frames: 59,712 B with the dictionary (17.561x ratio) against 96,773 B without it (10.835x).
  - Compression: 130.8 MB/s with the dictionary against 194.8 MB/s without it, or 0.671x the speed.
  - Decompression: 2,610.8 MB/s with the dictionary against 1,120.8 MB/s without it, or 2.329x the speed.
- **Level 9:** **1.6604x smaller** with the dictionary, saving 39.77% of wire bytes.
  - Frames: 58,277 B with the dictionary (17.993x ratio) against 96,764 B without it (10.836x).
  - Compression: 74.2 MB/s with the dictionary against 100.0 MB/s without it, or 0.742x the speed.
  - Decompression: 2,614.6 MB/s with the dictionary against 1,169.9 MB/s without it, or 2.235x the speed.

### What the baseline does and doesn't prove

- **Amortization is quick when the dictionary travels once.** At level 3, the 32 KiB dictionary pays for itself after about 155 JSON frames, 363 record frames, or 225 Parquet-like frames. The record fixture needs the most frames despite the largest percentage win, because each frame saves only about 90 bytes.
- **Trained dictionaries beat naive raw history at the same budget.** Using the first 32 KiB of training data as a raw dictionary at level 3 gave frames that were 1.047x larger for JSON, 1.434x larger for records, and 1.015x larger for the Parquet-like payload than the trained dictionary. That comparison mixes better content with entropy tables, so it shouldn't be read as the value of entropy reuse alone.
- **Higher levels trade encoder speed for size.** Dictionary compression at levels 1 and 3 was faster than no-dictionary compression on every fixture, while levels 6 and 9 searched harder and slowed down. An Alien API with only a slow, thorough mode would miss the most attractive operating point.
- **Small frames are the whole point.** These fixtures reset history every 4 KiB, which is why the dictionary matters so much. A caller that can batch records into one large frame should usually do that instead, and every caller design must compare against batching before it adopts dictionaries.
- **Synthetic data flatters dictionaries.** The record fixture is intentionally repetitive, and even the JSON fixture has a small vocabulary. Real RPC or DW corpora must gate any caller rollout, with training and holdout split by time or tenant rather than by adjacent chunks.

## 6. Proposed API Surface and Ownership

The module is `lib/compress/zstd_dict_comp.aln`, imported as `compress.zstd_dict_comp`. Nothing in `zstd`, `zstd_seq`, `zstd_huff`, or `zstd_fse` imports it, and the decoder keeps its current exports.

```lisp
(module compress.zstd_dict_comp
  (export ZstdCDict prepare-cdict cdict-dict-id cdict-level
          cdict-content-bytes dict-frame-bound
          compress-dict compress-dict-range
          make-dict-out make-dict-match-ws
          make-dict-lits make-dict-seqs zstd-dict-compress!))
```

The exact functions are these, and the intake asks for no others.

- `(prepare-cdict dictionary level)` takes a `str` and an `i64`, then returns `(res/Result ZstdCDict str)`. It returns `Err` for an empty dictionary, a raw dictionary shorter than eight bytes, a dictionary past 1 MiB, or a level other than 1, 3, or 6. Otherwise it validates the dictionary, copies the content it needs, builds the match index, and converts any entropy tables into encoder form.
  Later mutation isn't a concern because Alien strings are immutable, but the copy still matters: a small formatted dictionary shouldn't pin a large input buffer, and a raw dictionary shouldn't be re-scanned per frame.
- `(cdict-dict-id cdict)`, `(cdict-level cdict)`, and `(cdict-content-bytes cdict)` each return an `i64`. Callers need the ID for diagnostics and the content size for retention accounting, while the tables and index stay opaque.
- `(dict-frame-bound n checksum)` returns -1 when `n` is negative or past 1 MiB. Otherwise it returns `13 + 3 * max(1, ceil(n / 131072)) + n`, plus four bytes when `checksum` is true. The 13 bytes cover the largest single-segment header, and the block term includes at least one three-byte block header, so an empty input still has room for its one empty last block.
- `(compress-dict cdict src checksum)` returns `(res/Result str str)` for one complete frame. This is the convenient path, and it allocates its output and scratch per call.
- `(compress-dict-range cdict src start end checksum)` does the same work over a range without copying the range first. RPC and DW callers usually hold records inside a larger buffer, so the range form isn't a luxury.
- `(make-dict-out max-src)` returns the reusable `!u8-vec` output, with `dict-frame-bound(max-src, true) + 16` bytes so the entropy writers get their writable padding and trailer scratch.
- `(make-dict-match-ws max-src)` returns the reusable `!i32-vec` input head and chain workspace for inputs up to `max-src`. It doesn't hold literals or sequences.
- `(make-dict-lits max-src)` returns a separate reusable `!u8-vec` literal buffer of `min(max-src, 131072)` bytes. One block's literals sit contiguously from index 0, apart from both the output and the match index.
- `(make-dict-seqs max-src)` returns a separate reusable `!i64-vec` of packed sequences from index 0, with room for `floor(min(max-src, 131072) / 3) + 1` sequences. A block can't produce more, because every sequence regenerates a match of at least three bytes.
- All four constructors accept `max-src` from 0 through 1 MiB. A negative `max-src` or one past 1 MiB returns a zero-length vector of the constructor's type, never an exception and never a silently clamped buffer. The warm macro checks every workspace length before it writes anything, so a zero-length buffer produces its undersized-workspace error code for any input that needs that buffer.
- `(zstd-dict-compress! (cdict src start end checksum out match lits seqs fse huff) (out2 match2 lits2 seqs2 fse2 huff2 n) body)` is a hygienic macro in the style of `fse-enc-write!`, because a function can't return several unique workspaces. It consumes six separate workspaces for one frame, then binds their successors and a frame length for the body.
  A negative length is a small integer error code for a bad range, an oversized input, or an undersized workspace, so the warm path doesn't allocate an error string.

The six buffers aren't tidiness. They're what the current entropy leaves require under `--strict-types`, and Wave B has to close one gap in those leaves before the warm path can exist.

- **Literals need a borrow entry point.** `huff-histogram!` already takes `&u8-vec`, but `huff-plan!`, `huff-try-treeless-fast!`, and `huff-emit-planned!` in [`lib/compress/zstd_huff_enc.aln`](../../../lib/compress/zstd_huff_enc.aln) take a consuming `u8-vec`. A caller-owned `!u8-vec` can't be passed there and then reused, and aliasing one buffer as both the literal source and the unique output doesn't pass the borrow checker.
  Wave B therefore changes the Huffman plan and emit chain to take the literal source as `&u8-vec`, keeping `dst !u8-vec` as the only unique byte buffer in those calls, and it must show that existing callers still typecheck without losing speed or `-Os` size.
- **Sequences need their own packed array.** The FSE preparers and writers in [`lib/compress/zstd_fse_enc.aln`](../../../lib/compress/zstd_fse_enc.aln) accept either three separate zero-indexed `&i32-vec` arrays or one zero-indexed packed `&i64-vec`. Sequences buried at an offset inside the `!i32-vec` match workspace fit neither shape.
  This design uses the packed form, which is safe here because the caps keep every offset value below `2^22`, far inside the packed field's `2^26` limit, while literal and match lengths stay inside one 128 KiB block.
- **No offset-taking FSE variant is needed.** A dedicated zero-indexed sequence buffer lets the encoder call the existing packed preparers and writers as they are. If profiling later wants sequences inside a larger workspace, that change needs explicit offset parameters in the FSE leaf and its own allocation and speed evidence.

Levels deserve honesty. `prepare-cdict` accepts exactly 1, 3, and 6, and it rejects everything else instead of clamping. Alien's current encoder maps several requested levels to the same scan, and a new API shouldn't repeat that mistake by advertising level 9 before a distinct, measured match strategy exists. The level lives in the `ZstdCDict`, because the hash table shape depends on it, much as a C `ZSTD_CDict` binds its parameters at creation.

Ownership follows the decoder's existing split.

- **The `ZstdCDict` is immutable and shareable.** It holds no per-frame state, so workers can share one prepared dictionary while each worker owns its workspaces.
- **Workspaces are affine and caller-owned.** The output, match, literal, and sequence buffers come from this module, while the FSE and Huffman workspaces keep their current owners in `compress.zstd_fse_enc` and `compress.zstd_huff_enc`.
- **Errors are values.** Hostile dictionary bytes, bad ranges, and oversized inputs return clean errors, and no public function raises on caller bytes.
- **The module stays pure.** It compiles under `--caps none --strict-types`, with no file, clock, random, or foreign-library access. Dictionary training and storage belong to callers and tools, not to the codec.

### Match index and work bounds

Copying a dictionary hash table into every frame would erase the small-frame speed win. The `ZstdCDict` therefore keeps its own immutable head and chain arrays, while the match workspace holds a separate input head and chain that the encoder clears by epoch or by touched-slot list. Each probe checks input candidates and dictionary candidates without merging the two indexes.

Work has to stay bounded on hostile or repetitive input.

- **Preparation** is linear in dictionary size plus hash table size. Parsing entropy tables is linear in the table bytes, and the 1 MiB cap is checked before any index allocation.
- **Compression** caps chain attempts per position and total match-comparison work per block, with larger caps at higher levels. A megabyte of one repeated byte must not turn chain walking into quadratic behavior, and the test suite needs a timing case that would catch it.
- **Memory** is proportional to dictionary size for a prepared dictionary and to `max-src` for workspaces, plus one block of literals, one block of packed sequences, and the two fixed 16 KiB entropy workspaces. Callers choose `max-src`, so a 4 KiB record service doesn't pay for 1 MiB buffers.

### Size gates

- **Decompress-only `-Os` must move by +0 B** on x86-64 and AArch64, measured against the parent commit with the same compiler binaries. The new module adds zero structs, data types, or exports to the `zstd` import chain, and any encoder-facing export that Wave B needs from a decoder leaf must prove the same +0 B result or move into the new module.
- **Compressor size gets reported, not hidden.** Each wave records standalone `-Os` and `-O2` sizes for one `compress-dict` caller on both architectures, next to the frame-size and speed results that justify the bytes.
- **Wasm32 can't be an afterthought.** The module must compile for Wasm32 with the same semantics, including the no-tail-call configuration, even if the first performance work targets x86-64 and AArch64.

## 7. Lean Invariants and Tests

Proofs add to tests here; they don't replace interop. The new pure helpers should join the existing Zstd extraction in [`bench/verify/zstd/`](../../../bench/verify/zstd/), with their roots added to `zstd_roots.txt` and the extracted Lean checked byte for byte against the shipped `.aln` source.

The invariants worth proving are the ones where an off-by-one becomes a corrupt frame.

- **Header packing:** The descriptor, `DictID` width, and content-size field round-trip through the decoder's header rules for every boundary size and ID.
- **Offset legality:** The encoder's offset predicate agrees with the decoder's window and dictionary rule, including output position equal to the window and distances that land exactly on the dictionary start.
- **Match clamping:** A clamped match never reads past the input end, never starts before the dictionary, and never produces a length below the minimum match when it's emitted as a sequence.
- **Frame bound:** `dict-frame-bound` covers the raw-block worst case for every supported input size, with and without the checksum, including the one empty last block that an empty input still needs.
- **Repeat offsets:** The encoder's repeat update agrees with the extracted decoder resolution functions, including the zero-literal shift and the case where the previous distance is 1.
- **Entropy legality:** A lane chosen for repeat mode can encode every symbol present, and treeless literals are chosen only when every literal has a code.

The extraction must stay byte-identical through `make check-lean-extraction`, and `make verify-zstd` must pass with `0 sorry` (zero skipped proof steps inside Lean) and no extra axioms. Production mutants should cover each new root, because a proof about a helper that the encoder doesn't call isn't evidence about the encoder.

Compiled tests carry the rest of the weight.

- **Oracle matrix:** Raw and trained dictionaries, levels 1, 3, and 6, checksums on and off, empty and tiny inputs, 4 KiB records, multi-block inputs up to 1 MiB, incompressible data, one repeated byte, and matches that cross the dictionary boundary. Every frame decodes in Alien and in `zstd -dc -D` when the CLI exists.
- **Hostile dictionaries:** The empty string, raw dictionaries of one through seven bytes, truncations at every prefix of a small formatted dictionary, bad magic with formatted-looking tails, zero `DictID`, repeat offsets past the content, invalid FSE counts, and dictionaries past the cap. Each one returns a clean error from `prepare-cdict`, and the empty-string case also checks that `zstd/prepare-dict` keeps its different, dictionary-disabled meaning.
- **Wrong dictionary:** A formatted frame decoded with a different dictionary fails on `DictID`, while the raw-dictionary case documents plainly that no such check exists.
- **Warm allocation:** An allocation probe in the style of the FSE encoder test compares 0 and 2,000 warm frames under a 64 KiB GC heap. The gate is 0 B of steady-state scratch allocation beyond the caller-owned output, and the probe must thread all six workspaces through the macro path that callers use, with Huffman planning and emission borrowing the literal buffer.
- **Mode parity:** The suite runs at `-O1`, `-O2`, and GC64K, plus AArch64 and Wasm32 compile checks, with identical frame bytes for identical inputs. Determinism matters because callers will cache and compare compressed records.
- **Benchmarks:** `bench/zstd/` gains dictionary compression arms on these three fixture shapes, with libzstd `ZSTD_CDict` as the rival and context reuse matched on both sides. The published comparison must name the rival, the level, the checksum mode, and the dictionary size for every number.

## 8. Acceptance and Kill Criteria

Correctness gates aren't negotiable, while performance gates decide whether the API ships or stays an internal experiment.

- **Ship requires** exact interop in both decoders, the Lean and mutant gates, +0 B decompress-only `-Os`, deterministic output, and the 0 B warm allocation probe.
- **Ship also requires a real prize.** At level 3, Alien dictionary frames should land within 15% of libzstd level-3 dictionary frames on the JSON, record, and Parquet-like fixtures, and compression should reach at least 0.75x libzstd speed on a quiet, pinned host with matched context reuse. The panel can move those floors before implementation starts, but it shouldn't waive them afterward just because the code exists.
- **Caller rollout needs real corpora.** RPC or DW adoption requires a time-split corpus from that system, a comparison against simple batching, and a dictionary retention plan. Synthetic fixtures justify building the codec, and they don't justify changing a storage format.
- **The work stops** if entropy seeding can't be done without growing decompress-only binaries, if the match finder needs quadratic worst-case work to hit the size floor, or if real caller corpora show that batching beats dictionaries at every supported level.

## 9. Open Questions for the Panel

- Should level 6 exist in the first public version, or should the API ship with levels 1 and 3 until a lazy parser earns its keep?
- Is a 1 MiB dictionary cap right for raw patch-style uses, or does a concrete caller need more before the cap hardens into an API promise?
- Should the warm macro also offer a caller-owned output range, so RPC code can write a frame directly after its own header?
- Which caller goes first once the codec passes: an ALNR protocol revision, or DW string pages with manifest-held dictionaries?
