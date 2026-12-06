# Parquet and Snappy fixtures

Small files used by `tests/exp_parquet_test.aln`, `tests/exp_snappy_test.aln` and the mutation harness
`tests/exp_parquet_fuzz_test.aln` (as seeds). Every `.parquet` file was written by pyarrow 21.0.0 from
deterministic synthetic data (the table builders of the reference program embedded in
`tests/exp_parquet_oracle_test.aln`, 48 rows, random null pattern where columns are optional). Each `.expected`
file is the canonical dump of its `.parquet` file produced by that program's `dump` mode from pyarrow's decoding:
one `G <group> L <leaf> <path> N <entries>` header per column chunk, then one `<rep> <def> <value>` line per level
entry (the format of `exp.parquet_dump`).

| File | Content | Writer options |
| --- | --- | --- |
| `flat_plain_v1` | 26 flat columns: every physical type, INTEGER widths, DECIMAL (FLBA), DATE, TIME, TIMESTAMP, FLOAT16, edge values | PLAIN, uncompressed, V1, 30-row groups, 256-byte pages |
| `flat_dict_snappy_v2` | same table | dictionary, SNAPPY, V2 |
| `nested_snappy_v1` | LIST, LIST of LIST, struct, LIST of struct with a LIST, MAP, required column | SNAPPY, V1, 128-byte pages |
| `nested_v2` | same table | uncompressed, V2 |
| `encodings_v2` | DELTA_BINARY_PACKED, DELTA_LENGTH_BYTE_ARRAY, DELTA_BYTE_ARRAY, BYTE_STREAM_SPLIT, RLE booleans, with nulls | uncompressed, V2 |
| `encodings_snappy_v1` | same encodings, required columns | SNAPPY, V1 |
| `gzip_v1` | 7 flat columns | GZIP, V1 |
| `groups_crc_v2` | INT96 timestamps, int64 with nulls, strings with dictionary fallback | SNAPPY, V2, page CRCs, 10-row groups |
| `zstd_v2` | 7 flat columns | ZSTD, V2 |
| `lz4_raw_v1` | 7 flat columns | LZ4_RAW, V1, no dictionary |

`snappy_<name>.snappy` is the raw Snappy block that pyarrow's Snappy codec (`pyarrow.compress`) produced from
`snappy_<name>.raw`: small int64 values (`ints`), a repeated 8-byte pattern (`repeat`), random bytes (`random`)
and a mix of all three (`mixed`).
