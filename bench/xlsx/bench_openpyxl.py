#!/usr/bin/env python3
"""Python openpyxl benchmark comparator for bench/xlsx (50,000 rows x 12 cols = 600,000+ cells)."""
import datetime
import hashlib
import math
import os
import resource
import sys
import time
import warnings
import openpyxl
import openpyxl.utils.datetime as oxl_dt

REGIONS = ["North America", "EMEA", "APAC", "LATAM", "Nordics", "DACH", "UKI", "ANZ"]
CATEGORIES = ["Compute", "Storage", "Network", "Analytics", "Security", "AI-ML", "Database", "Edge", "Support", "Licensing"]
SKUS = [f"SKU-{i:03d}" for i in range(200)]
HEADERS = ["tx_id", "date", "region", "category", "sku", "units", "unit_price", "discount", "tax_rate", "active", "gross_rev", "net_total"]
BASE_DATE = datetime.date(2026, 1, 1)


def round_away_int(x):
    return int(math.floor(x + 0.5)) if x >= 0.0 else -int(math.floor(-x + 0.5))


def vmhwm_kb():
    try:
        with open("/proc/self/status", "r", encoding="utf-8") as f:
            for line in f:
                if line.startswith("VmHWM:"):
                    return int(line.split()[1])
    except Exception:
        pass
    return int(resource.getrusage(resource.RUSAGE_SELF).ru_maxrss)


def build_and_write(path, nrows, write_only):
    t0 = time.perf_counter_ns()
    wb = openpyxl.Workbook(write_only=write_only)
    if write_only:
        ws = wb.create_sheet("Transactions")
        ws.append(HEADERS)
        for r in range(1, nrows + 1):
            rn = r + 1
            ws.append([
                r,
                BASE_DATE + datetime.timedelta(days=r % 365),
                REGIONS[r % 8],
                CATEGORIES[r % 10],
                SKUS[r % 200],
                1 + ((r * 17) % 200),
                (1000 + ((r * 37) % 9000)) / 100.0,
                ((r % 6) * 5) / 100.0,
                (5 + (r % 8)) / 100.0,
                (r % 5) != 0,
                f"=F{rn}*G{rn}*(1-H{rn})",
                f"=K{rn}*(1+I{rn})",
            ])
        last = nrows + 1
        ws.append([None, None, None, None, None, f"=SUM(F2:F{last})", f"=AVERAGE(L2:L{last})",
                   f"=MAX(L2:L{last})", f"=MIN(L2:L{last})", None, f"=SUM(K2:K{last})", f"=SUM(L2:L{last})"])
    else:
        ws = wb.active
        ws.title = "Transactions"
        ws.append(HEADERS)
        for r in range(1, nrows + 1):
            rn = r + 1
            ws.append([
                r,
                BASE_DATE + datetime.timedelta(days=r % 365),
                REGIONS[r % 8],
                CATEGORIES[r % 10],
                SKUS[r % 200],
                1 + ((r * 17) % 200),
                (1000 + ((r * 37) % 9000)) / 100.0,
                ((r % 6) * 5) / 100.0,
                (5 + (r % 8)) / 100.0,
                (r % 5) != 0,
                f"=F{rn}*G{rn}*(1-H{rn})",
                f"=K{rn}*(1+I{rn})",
            ])
        last = nrows + 1
        ws.append([None, None, None, None, None, f"=SUM(F2:F{last})", f"=AVERAGE(L2:L{last})",
                   f"=MAX(L2:L{last})", f"=MIN(L2:L{last})", None, f"=SUM(K2:K{last})", f"=SUM(L2:L{last})"])
    wb.save(path)
    t1 = time.perf_counter_ns()
    sz = os.path.getsize(path)
    sha = ref_read_digest(nrows)
    mode = "py-write-only" if write_only else "py-write"
    print(f"RESULT mode={mode} ms={(t1 - t0) / 1e6:.2f} bytes={sz} rss_kb={vmhwm_kb()} sha256={sha}")


def ref_read_digest(nrows):
    cell_cnt = 12 + nrows * 12 + 6
    num_cnt = nrows * 5
    str_cnt = 12 + nrows * 3
    bt = sum(1 for r in range(1, nrows + 1) if (r % 5) != 0)
    bf = nrows - bt
    date_cnt = nrows
    form_cnt = nrows * 2 + 6
    isum = sum(r + (1 + ((r * 17) % 200)) for r in range(1, nrows + 1))
    csum = sum((1000 + ((r * 37) % 9000)) + ((r % 6) * 5) + (5 + (r % 8)) for r in range(1, nrows + 1))
    dsum = sum(46023 + (r % 365) for r in range(1, nrows + 1))
    sbytes = sum(len(h) for h in HEADERS)
    for r in range(1, nrows + 1):
        rn = str(r + 1)
        sbytes += len(REGIONS[r % 8]) + len(CATEGORIES[r % 10]) + len(SKUS[r % 200])
        sbytes += len(f"F{rn}*G{rn}*(1-H{rn})") + len(f"K{rn}*(1+I{rn})")
    last = str(nrows + 1)
    for f in [f"SUM(F2:F{last})", f"AVERAGE(L2:L{last})", f"MAX(L2:L{last})", f"MIN(L2:L{last})", f"SUM(K2:K{last})", f"SUM(L2:L{last})"]:
        sbytes += len(f)
    payload = f"sheet=Transactions cells={cell_cnt} num={num_cnt} str={str_cnt} bt={bt} bf={bf} date={date_cnt} form={form_cnt} isum={isum} csum={csum} dsum={dsum} sbytes={sbytes}"
    return hashlib.sha256(payload.encode("utf-8")).hexdigest()


def read_and_digest(path, read_only):
    t0 = time.perf_counter_ns()
    with warnings.catch_warnings():
        warnings.simplefilter("error")
        wb = openpyxl.load_workbook(path, read_only=read_only, data_only=False)
    ws = wb["Transactions"]
    cell_cnt = num_cnt = str_cnt = bt = bf = date_cnt = form_cnt = isum = csum = dsum = sbytes = 0
    for row in ws.iter_rows(values_only=True):
        for cidx, v in enumerate(row, 1):
            if v is None:
                continue
            cell_cnt += 1
            if isinstance(v, str) and v.startswith("="):
                form_cnt += 1
                sbytes += len(v) - 1
            elif isinstance(v, bool):
                if v:
                    bt += 1
                else:
                    bf += 1
            elif isinstance(v, (datetime.datetime, datetime.date)):
                date_cnt += 1
                dsum += round_away_int(oxl_dt.to_excel(v))
            elif isinstance(v, (int, float)):
                num_cnt += 1
                if cidx == 1 or cidx == 6:
                    isum += round_away_int(v)
                elif cidx in (7, 8, 9):
                    csum += round_away_int(v * 100.0)
            else:
                str_cnt += 1
                sbytes += len(v.encode("utf-8"))
    if read_only:
        wb.close()
    payload = f"sheet=Transactions cells={cell_cnt} num={num_cnt} str={str_cnt} bt={bt} bf={bf} date={date_cnt} form={form_cnt} isum={isum} csum={csum} dsum={dsum} sbytes={sbytes}"
    sha = hashlib.sha256(payload.encode("utf-8")).hexdigest()
    t1 = time.perf_counter_ns()
    sz = os.path.getsize(path)
    mode = "py-read-only" if read_only else "py-read"
    print(f"RESULT mode={mode} ms={(t1 - t0) / 1e6:.2f} bytes={sz} rss_kb={vmhwm_kb()} sha256={sha}")


def eval_ref_digest(nrows):
    t0 = time.perf_counter_ns()
    sum_units = 0.0
    sum_gross = 0.0
    sum_net = 0.0
    max_net = -1e300
    min_net = 1e300
    r2_net = 0.0
    rlast_net = 0.0
    for r in range(1, nrows + 1):
        units = float(1 + ((r * 17) % 200))
        price = (1000 + ((r * 37) % 9000)) / 100.0
        disc = ((r % 6) * 5) / 100.0
        tax = (5 + (r % 8)) / 100.0
        gross = units * price * (1.0 - disc)
        net = gross * (1.0 + tax)
        sum_units += units
        sum_gross += gross
        sum_net += net
        if net > max_net:
            max_net = net
        if net < min_net:
            min_net = net
        if r == 1:
            r2_net = net
        if r == nrows:
            rlast_net = net
    avg_net = sum_net / float(nrows)
    payload = (f"sum_units={round_away_int(sum_units * 10000.0)}"
               f" sum_gross={round_away_int(sum_gross * 10000.0)}"
               f" sum_net={round_away_int(sum_net * 10000.0)}"
               f" avg_net={round_away_int(avg_net * 10000.0)}"
               f" max_net={round_away_int(max_net * 10000.0)}"
               f" min_net={round_away_int(min_net * 10000.0)}"
               f" r2_net={round_away_int(r2_net * 10000.0)}"
               f" rlast_net={round_away_int(rlast_net * 10000.0)}")
    sha = hashlib.sha256(payload.encode("utf-8")).hexdigest()
    t1 = time.perf_counter_ns()
    print(f"RESULT mode=py-eval-ref ms={(t1 - t0) / 1e6:.2f} bytes=0 rss_kb={vmhwm_kb()} sha256={sha}")


def main():
    mode = sys.argv[1]
    path = sys.argv[2]
    nrows = int(sys.argv[3])
    if mode == "write":
        build_and_write(path, nrows, False)
    elif mode == "write-only":
        build_and_write(path, nrows, True)
    elif mode == "read":
        read_and_digest(path, False)
    elif mode == "read-only":
        read_and_digest(path, True)
    elif mode == "eval-ref":
        eval_ref_digest(nrows)
    else:
        sys.exit(2)


if __name__ == "__main__":
    main()
