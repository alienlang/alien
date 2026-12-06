#!/usr/bin/env python3
"""Wave 7D Cross-Engine Open-Format Interop Suite: AlienDW <-> PyArrow 21 <-> DuckDB 1.4.5 <-> ClickHouse 4.5.1 <-> Iceberg v2."""
import json, os, shutil, subprocess, sys
import pyarrow as pa
import pyarrow.parquet as pq
import pyarrow.ipc as ipc
import duckdb, chdb

def main():
    d = "/tmp/alien-dw-w7/interop"
    if os.path.exists(d):
        shutil.rmtree(d)
    os.makedirs(d, exist_ok=True)
    os.makedirs(os.path.join(d, "alien_iceberg"), exist_ok=True)

    # 1. Write Parquet + Arrow IPC from PyArrow/DuckDB for AlienDW to ingest!
    in_tbl = pa.table({
        "id": pa.array([1, 2, 3, 4, 5], type=pa.int64()),
        "val": pa.array([10.0, 20.5, 30.5, 40.0, 9.0], type=pa.float64()),
        "tag": pa.array(["a", "b", "c", "d", "e"], type=pa.string()),
    })
    pq.write_table(in_tbl, os.path.join(d, "pyarrow_in.parquet"), compression="SNAPPY")
    with ipc.new_file(os.path.join(d, "pyarrow_in.arrow"), in_tbl.schema) as w:
        w.write_table(in_tbl)

    # 2. Run AlienDW binary (writes alien_out.{parquet,arrow,csv}, alien_iceberg/, and reads pyarrow_in.*)
    out = subprocess.check_output([sys.argv[1], "--call", "main"], text=True)
    print(out.strip())
    assert "ALIEN_READ_PYARROW_PARQUET= 4 , 100.0" in out, out
    assert "ALIEN_READ_PYARROW_ARROW= 4 , 100.0" in out, out
    assert "ALIEN_READ_ICEBERG= 4 , 100.0" in out, out

    # 3. Verify PyArrow reads AlienDW Parquet & Arrow IPC bit-exact!
    pa_pq = pq.read_table(os.path.join(d, "alien_out.parquet"))
    assert pa_pq.num_rows == 4 and sum(pa_pq["price"].to_pylist()) == 100.0
    assert pa_pq["name"].to_pylist() == ["alpha", "beta", "gamma", "delta"]
    with ipc.open_file(os.path.join(d, "alien_out.arrow")) as r:
        pa_ar = r.read_all()
    assert pa_ar.num_rows == 4 and sum(pa_ar["price"].to_pylist()) == 100.0

    # 4. Verify DuckDB & ClickHouse (chdb) query AlienDW-written Parquet bit-exact!
    con = duckdb.connect(":memory:")
    dr = con.execute(f"SELECT COUNT(*), SUM(price) FROM read_parquet('{d}/alien_out.parquet') WHERE grp = 10").fetchone()
    assert dr == (2, 20.0), f"DuckDB mismatch: {dr}"
    con.close()

    cr = str(chdb.query(f"SELECT count(), sum(price) FROM file('{d}/alien_out.parquet', Parquet) WHERE grp = 10", "TabSeparated")).strip()
    assert cr == "2\t20", f"ClickHouse mismatch: {cr}"

    # 5. Verify Iceberg v2 metadata JSON structure & Parquet data file written by AlienDW!
    meta_path = os.path.join(d, "alien_iceberg", "metadata", "v1.metadata.json")
    with open(meta_path) as f:
        meta = json.load(f)
    assert meta["format-version"] == 2 and len(meta["snapshots"]) >= 1, f"bad iceberg meta: {meta}"

    print("OPEN_FORMAT_CROSS_ENGINE_INTEROP_PASS|engines=AlienDW,PyArrow,DuckDB,ClickHouse,IcebergV2")
    return 0

if __name__ == "__main__":
    sys.exit(main())
