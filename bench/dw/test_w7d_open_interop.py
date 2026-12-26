"""Engine side of test_w7d_open_interop.aln, which owns the data and the verdict: write its input files or read AlienDW's."""
import json, os, sys
import pyarrow as pa
import pyarrow.ipc as ipc
import pyarrow.parquet as pq
import chdb, duckdb

op, d = sys.argv[1:]
os.chdir(d)  # fixed relative names below, so no path ever needs quoting inside SQL
if op == "write":
    tbl = pa.table(json.load(sys.stdin), schema=pa.schema([("id", pa.int64()), ("val", pa.float64()), ("tag", pa.string())]))
    pq.write_table(tbl, "pyarrow_in.parquet", compression="SNAPPY")
    with ipc.new_file("pyarrow_in.arrow", tbl.schema) as w:
        w.write_table(tbl)
else:
    out = "alien_out.parquet"
    with ipc.open_file("alien_out.arrow") as r:
        arrow = r.read_all().to_pydict()
    print(json.dumps({
        "pyarrow_parquet": pq.read_table(out).to_pydict(),
        "pyarrow_arrow": arrow,
        "duckdb": duckdb.sql(f"SELECT COUNT(*), SUM(price) FROM read_parquet('{out}') WHERE grp = 10").fetchall(),
        "clickhouse": str(chdb.query(f"SELECT count(), sum(price) FROM file('{out}', Parquet) WHERE grp = 10", "TabSeparated")).rstrip("\r\n")}))
