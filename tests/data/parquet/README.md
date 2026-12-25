# Parquet and Snappy fixtures

Small files used by `tests/stdlib/formats/parquet/parquet_test.aln`, `tests/stdlib/codec/snappy_test.aln` and the mutation harness
`tests/stdlib/formats/parquet/parquet_fuzz_test.aln` (as seeds). Every `.parquet` file was written by pyarrow 21.0.0 from
deterministic synthetic data (the table builders of the reference program embedded in
`tests/stdlib/formats/parquet/parquet_oracle_test.aln`, 48 rows, random null pattern where columns are optional). Each `.expected`
file is the canonical dump produced by that program's `dump` mode from pyarrow's decoding (fixtures encoding the exact
same table with different codecs share one canonical `.expected` file, mapped in `tests/stdlib/formats/parquet/parquet_test.aln`):
one `G <group> L <leaf> <path> N <entries>` header per column chunk, then one `<rep> <def> <value>` line per level
entry (the format of `parquet_dump`).

- **`flat_plain_v1`:**
  - **Content:** 26 flat columns: every physical type, INTEGER widths, DECIMAL (FLBA), DATE, TIME, TIMESTAMP, FLOAT16, edge values
  - **Writer options:** PLAIN, uncompressed, V1, 30-row groups, 256-byte pages
- **`flat_dict_snappy_v2`:**
  - **Content:** same table (shares `flat_plain_v1.expected`)
  - **Writer options:** dictionary, SNAPPY, V2
- **`nested_snappy_v1`:**
  - **Content:** LIST, LIST of LIST, struct, LIST of struct with a LIST, MAP, required column (shares `nested_v2.expected`)
  - **Writer options:** SNAPPY, V1, 128-byte pages
- **`nested_v2`:**
  - **Content:** same table
  - **Writer options:** uncompressed, V2
- **`encodings_v2`:**
  - **Content:** DELTA_BINARY_PACKED, DELTA_LENGTH_BYTE_ARRAY, DELTA_BYTE_ARRAY, BYTE_STREAM_SPLIT, RLE booleans, with nulls
  - **Writer options:** uncompressed, V2
- **`encodings_snappy_v1`:**
  - **Content:** same encodings, required columns
  - **Writer options:** SNAPPY, V1
- **`gzip_v1`:**
  - **Content:** 7 flat columns
  - **Writer options:** GZIP, V1
- **`groups_crc_v2`:**
  - **Content:** INT96 timestamps, int64 with nulls, strings with dictionary fallback
  - **Writer options:** SNAPPY, V2, page CRCs, 10-row groups
- **`zstd_v2`:**
  - **Content:** 7 flat columns
  - **Writer options:** ZSTD, V2
- **`lz4_raw_v1`:**
  - **Content:** 7 flat columns (shares `zstd_v2.expected`)
  - **Writer options:** LZ4_RAW, V1, no dictionary

`snappy_<name>.snappy` is the raw Snappy block that pyarrow's Snappy codec (`pyarrow.compress`) produced from
`snappy_<name>.raw`: small int64 values (`ints`), a repeated 8-byte pattern (`repeat`), random bytes (`random`)
and a mix of all three (`mixed`).
