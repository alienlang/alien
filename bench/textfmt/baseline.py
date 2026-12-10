import sys
import time
import datetime

def qstr(s):
    return '"' + s.replace('\\', '\\\\').replace('"', '\\"').replace('\n', '\\n').replace('\r', '\\r').replace('\t', '\\t') + '"'

def fmt_f64_milli(x):
    v = x * 1000.0
    return str(int(v - 0.5) if v < 0.0 else int(v + 0.5))

def dump_yaml(v, out):
    if v is None:
        out.append('N')
    elif isinstance(v, bool):
        out.append('T' if v else 'F')
    elif isinstance(v, int):
        out.append('I' + str(v))
    elif isinstance(v, float):
        out.append('D' + fmt_f64_milli(v))
    elif isinstance(v, str):
        out.append('S' + qstr(v))
    elif isinstance(v, list):
        out.append('[')
        for idx, item in enumerate(v):
            if idx:
                out.append(',')
            dump_yaml(item, out)
        out.append(']')
    elif isinstance(v, dict):
        out.append('{')
        for idx, (k, val) in enumerate(v.items()):
            if idx:
                out.append(',')
            out.append(qstr(str(k)))
            out.append(':')
            dump_yaml(val, out)
        out.append('}')

def fmt_dt(v):
    if isinstance(v, datetime.datetime):
        s = v.strftime('%Y-%m-%dT%H:%M:%S')
        if v.microsecond:
            frac = ('%06d' % v.microsecond).rstrip('0')
            s += '.' + frac
        if v.tzinfo is not None:
            off = v.utcoffset()
            if off == datetime.timedelta(0):
                s += 'Z'
            else:
                mins = int(off.total_seconds() // 60)
                sgn = '+' if mins >= 0 else '-'
                mins = abs(mins)
                s += '%s%02d:%02d' % (sgn, mins // 60, mins % 60)
        return s
    if isinstance(v, datetime.date):
        return v.strftime('%Y-%m-%d')
    if isinstance(v, datetime.time):
        s = v.strftime('%H:%M:%S')
        if v.microsecond:
            s += '.' + ('%06d' % v.microsecond).rstrip('0')
        return s
    return str(v)

def dump_toml(v, out):
    if isinstance(v, bool):
        out.append('T' if v else 'F')
    elif isinstance(v, int):
        out.append('I' + str(v))
    elif isinstance(v, float):
        out.append('D' + fmt_f64_milli(v))
    elif isinstance(v, str):
        out.append('S' + qstr(v))
    elif isinstance(v, (datetime.datetime, datetime.date, datetime.time)):
        out.append('T' + qstr(fmt_dt(v)))
    elif isinstance(v, list):
        out.append('[')
        for idx, item in enumerate(v):
            if idx:
                out.append(',')
            dump_toml(item, out)
        out.append(']')
    elif isinstance(v, dict):
        out.append('{')
        for idx, (k, val) in enumerate(v.items()):
            if idx:
                out.append(',')
            out.append(qstr(k))
            out.append(':')
            dump_toml(val, out)
        out.append('}')

def dump_xml_elem(el, out):
    out.append('E:' + el.tag)
    for k, val in el.attrib.items():
        out.append(' ' + k + '=' + qstr(val))
    out.append('\n')
    if el.text:
        out.append('T:' + qstr(el.text) + '\n')
    for child in el:
        dump_xml_elem(child, out)
        if child.tail:
            out.append('T:' + qstr(child.tail) + '\n')
    out.append('/E\n')

def xml_text_len(el):
    tot = len(el.text.encode('utf-8')) if el.text else 0
    for c in el:
        tot += xml_text_len(c)
        if c.tail:
            tot += len(c.tail.encode('utf-8'))
    return tot

def main():
    if len(sys.argv) < 3:
        sys.stderr.write('usage: baseline.py WORKLOAD INPUT [VERIFY_OUT]\n')
        sys.exit(2)
    work = sys.argv[1]
    path = sys.argv[2]
    verify = sys.argv[3] if len(sys.argv) >= 4 else ''
    with open(path, 'r', encoding='utf-8') as f:
        src = f.read()

    if work == 'yaml':
        import yaml
        loader = getattr(yaml, 'CSafeLoader', yaml.SafeLoader)
        t0 = time.perf_counter_ns()
        doc = yaml.load(src, Loader=loader)
        t1 = time.perf_counter_ns()
        services = doc['services']
        acc = 0
        for idx in range(0, len(services), 32):
            it = services[idx]
            acc += len(it['name']) + int(it['replicas']) + len(it['deploy_script'])
        sig = 'yaml:%d:%d' % (len(services), acc)
        if verify:
            out = []
            dump_yaml(doc, out)
            with open(verify, 'w', encoding='utf-8') as f:
                f.write(''.join(out))
        print('%s %d' % (sig, (t1 - t0) // 1000))
    elif work == 'toml':
        import tomllib
        t0 = time.perf_counter_ns()
        doc = tomllib.loads(src)
        t1 = time.perf_counter_ns()
        pkgs = doc['packages']
        acc = 0
        for idx in range(0, len(pkgs), 32):
            it = pkgs[idx]
            acc += len(it['name']) + len(it['notes']) + (int(it['max_items']) % 10000)
        sig = 'toml:%d:%d' % (len(pkgs), acc)
        if verify:
            out = []
            dump_toml(doc, out)
            with open(verify, 'w', encoding='utf-8') as f:
                f.write(''.join(out))
        print('%s %d' % (sig, (t1 - t0) // 1000))
    elif work == 'xml':
        import xml.etree.ElementTree as ET
        t0 = time.perf_counter_ns()
        root = ET.fromstring(src)
        t1 = time.perf_counter_ns()
        kids = list(root)
        acc = 0
        for idx in range(0, len(kids), 32):
            el = kids[idx]
            acc += len(el.attrib) + len(el) + xml_text_len(el)
        sig = 'xml:%d:%d' % (len(kids), acc)
        if verify:
            out = []
            dump_xml_elem(root, out)
            with open(verify, 'w', encoding='utf-8') as f:
                f.write(''.join(out))
        print('%s %d' % (sig, (t1 - t0) // 1000))
    else:
        sys.stderr.write('unsupported workload: ' + work + '\n')
        sys.exit(2)

if __name__ == '__main__':
    main()
