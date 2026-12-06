"""CPython standard library comparator: re, csv, template, datetime."""

import calendar
import csv
import datetime as dt
import io
import re
import sys
from pathlib import Path

SCAN_PATS = (
    rb"X-Trace-Id: [0-9a-f]{16}",
    rb"(GET|POST|PUT|DELETE) /[a-z0-9/_-]+",
    rb"[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z",
    rb"[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}",
    rb"[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}",
    rb"[a-z0-9._+-]+@[a-z0-9.-]+\.[a-z]{2,}",
)

EPOCH = dt.datetime(1970, 1, 1, tzinfo=dt.timezone.utc)
TZ_M5 = dt.timezone(dt.timedelta(seconds=-18000))


def work_regex_scan(data: bytes, verify: bool) -> bytes:
    parts = []
    for pat in SCAN_PATS:
        cre = re.compile(pat)
        cnt = 0
        s_sum = 0
        e_sum = 0
        for m in cre.finditer(data):
            st, en = m.span()
            cnt += 1
            s_sum += st
            e_sum += en
            if verify:
                parts.append(f"{st}:{en};")
        parts.append(f"{'|' if verify else ''}{cnt}:{s_sum}:{e_sum}\n")
    return "".join(parts).encode("ascii")


def work_regex_cap(data: bytes, verify: bool) -> bytes:
    re_cap = re.compile(rb"(GET|POST|PUT|DELETE) (/[a-z0-9/_-]+) ([0-9]{3})")
    re_rep = re.compile(rb"status=([45][0-9]{2})")
    parts = []
    cnt = 0
    chk = 0
    for m in re_cap.finditer(data):
        g1s, g1e = m.span(1)
        g2s, g2e = m.span(2)
        g3s, g3e = m.span(3)
        cnt += 1
        chk += (g1e - g1s) + 3 * (g2e - g2s) + 7 * (g3e - g3s)
        if verify:
            parts.append(f"{g1s}:{g1e},{g2s}:{g2e},{g3s}:{g3e}\n")
    parts.append(f"CAP:{cnt}:{chk}\n")
    replaced = re_rep.sub(rb"ALERT[\1]", data)
    return "".join(parts).encode("ascii") + replaced


def work_regex_redos(data: bytes) -> bytes:
    cre = re.compile(rb"(a+)+b")
    m0 = "1" if cre.search(data) else "0"
    m1 = "1" if cre.search(data + b"b") else "0"
    return f"{m0}\n{m1}\n".encode("ascii")


def work_csv(data: bytes) -> bytes:
    rows = list(csv.reader(io.StringIO(data.decode("utf-8"), newline=""), strict=True))
    hdr = rows[0]
    col_region = hdr.index("region")
    col_amount = hdr.index("amount")
    count = 0
    total = 0
    mn = None
    mx = None
    hist = {}
    for row in rows[1:]:
        a = row[col_amount]
        if a:
            v = int(a)
            total += v
            if mn is None or v < mn:
                mn = v
            if mx is None or v > mx:
                mx = v
            count += 1
        reg = row[col_region]
        hist[reg] = hist.get(reg, 0) + 1
    buf = io.StringIO()
    buf.write(f"COUNT={count} SUM={total} MIN={mn} MAX={mx}\n")
    for k in sorted(hist):
        buf.write(f"{k}={hist[k]}\n")
    writer = csv.writer(buf, lineterminator="\n", quoting=csv.QUOTE_MINIMAL)
    writer.writerows(rows)
    return buf.getvalue().encode("utf-8")


def html_esc(s: str) -> str:
    return (
        s.replace("&", "&amp;")
        .replace("<", "&lt;")
        .replace(">", "&gt;")
        .replace('"', "&quot;")
        .replace("'", "&#39;")
    )


def work_template(data: bytes) -> bytes:
    lines = data.decode("utf-8").splitlines()
    items = []
    for line in lines:
        p = line.split("\t")
        items.append((p[0], p[1], p[2], p[3] == "1", p[4], p[5], p[6]))
    title = "Quarterly Report <Q4> & Summary"
    out = [
        f"<!DOCTYPE html>\n<html><head><title>{html_esc(title)}</title></head>\n"
        f"<body><h1>{html_esc(title)}</h1><table>\n"
    ]
    for iid, name, dept, active, amount, note, tag in items:
        cls = "ok" if active else "off"
        dept_s = html_esc(dept.strip().upper())
        tag_s = html_esc((tag if tag else "GENERAL").lower())
        note_s = html_esc(note[:48])
        out.append(
            f'<tr class="{cls}"><td>{html_esc(iid)}</td><td>{html_esc(name)}</td>'
            f"<td>{dept_s}</td><td>{tag_s}</td><td>{html_esc(amount)}</td><td>{note_s}</td></tr>\n"
        )
    out.append(f"</table><p>Total: {len(items)}</p></body></html>\n")
    return "".join(out).encode("utf-8")


def work_datetime(data: bytes) -> bytes:
    lines = data.decode("ascii").splitlines()
    out = []
    td17 = dt.timedelta(days=17)
    sec1 = dt.timedelta(seconds=1)
    for line in lines:
        if not line:
            continue
        iso = line[:-1] + "+00:00" if line.endswith(("Z", "z")) else line
        v = dt.datetime.fromisoformat(iso)
        d1 = v.date() + td17
        idx = d1.year * 12 + (d1.month - 1) + 5
        y2 = idx // 12
        m2 = idx % 12 + 1
        d2 = min(d1.day, calendar.monthrange(y2, m2)[1])
        dt2 = dt.date(y2, m2, d2)
        dow = (dt2.weekday() + 1) % 7
        doy = dt2.timetuple().tm_yday
        epoch = (v - EPOCH) // sec1
        conv = dt.datetime.fromtimestamp(epoch + 3661, tz=TZ_M5)
        out.append(f"{conv.isoformat()} {dt2.isoformat()} {dow} {doy}\n")
    return "".join(out).encode("ascii")


def main() -> None:
    work, source, *rest = sys.argv[1:]
    data = Path(source).read_bytes()
    verify = bool(rest)
    if work == "regex-scan":
        out = work_regex_scan(data, verify)
    elif work == "regex-cap":
        out = work_regex_cap(data, verify)
    elif work == "regex-redos":
        out = work_regex_redos(data)
    elif work == "csv":
        out = work_csv(data)
    elif work == "template":
        out = work_template(data)
    elif work == "datetime":
        out = work_datetime(data)
    else:
        raise ValueError(f"unknown work: {work}")
    if verify:
        Path(rest[0]).write_bytes(out)
    else:
        n = len(out)
        samp = bytes(out[0 if n == 1 else i * (n - 1) // 63] for i in range(64))
        print(f"{n}:{samp.hex()}")


if __name__ == "__main__":
    main()
