"""Independent CPython references for the graphnet benchmark corpus."""
import array
import bisect
import heapq
import ipaddress
import struct
import sys
from collections import deque
from email import policy
from email.parser import BytesParser
from pathlib import Path
from urllib.parse import parse_qsl, urlencode, urljoin, urlsplit, urlunsplit


NIL = 0xFFFFFFFF


def words(values):
    a = array.array("I", values)
    if sys.byteorder != "little":
        a.byteswap()
    return a.tobytes()


def paths(adj, weighted):
    dist, parent = [NIL] * len(adj), [NIL] * len(adj)
    dist[0] = 0
    if weighted:
        queue = [(0, 0)]
        while queue:
            d, u = heapq.heappop(queue)
            if d != dist[u]:
                continue
            for v, w in adj[u]:
                if d + w < dist[v]:
                    dist[v], parent[v] = d + w, u
                    heapq.heappush(queue, (d + w, v))
    else:
        queue = deque([0])
        while queue:
            u = queue.popleft()
            for v, _ in adj[u]:
                if dist[v] == NIL:
                    dist[v], parent[v] = dist[u] + 1, u
                    queue.append(v)
    return words(dist) + words(parent)


def tarjan(adj):
    n = len(adj)
    seen, low, labels = [-1] * n, [0] * n, [-1] * n
    pending, frames, clock = [], [], 0
    for start in range(n):
        if seen[start] >= 0:
            continue
        frames.append((start, iter(adj[start])))
        pending.append(start)
        seen[start] = low[start] = clock
        clock += 1
        while frames:
            u, edges = frames[-1]
            edge = next(edges, None)
            if edge is not None:
                v = edge[0]
                if seen[v] < 0:
                    seen[v] = low[v] = clock
                    clock += 1
                    pending.append(v)
                    frames.append((v, iter(adj[v])))
                elif labels[v] < 0:
                    low[u] = min(low[u], seen[v])
                continue
            frames.pop()
            if frames:
                p = frames[-1][0]
                low[p] = min(low[p], low[u])
            if seen[u] == low[u]:
                group = []
                while True:
                    v = pending.pop()
                    group.append(v)
                    if v == u:
                        break
                label = min(group)
                for v in group:
                    labels[v] = label
    return words(labels)


def topo(adj):
    indeg = [0] * len(adj)
    for row in adj:
        for v, _ in row:
            indeg[v] += 1
    ready = [i for i, d in enumerate(indeg) if not d]
    heapq.heapify(ready)
    order = []
    while ready:
        u = heapq.heappop(ready)
        order.append(u)
        for v, _ in adj[u]:
            indeg[v] -= 1
            if not indeg[v]:
                heapq.heappush(ready, v)
    assert len(order) == len(adj)
    return words(order)


def mst(n, edges):
    p = list(range(n))
    size = [1] * n

    def root(u):
        while u != p[u]:
            p[u] = p[p[u]]
            u = p[u]
        return u

    total, count = 0, n
    for u, v, w in sorted(edges, key=lambda e: e[2]):
        a, b = root(u), root(v)
        if a != b:
            if size[a] < size[b]:
                a, b = b, a
            p[b] = a
            size[a] += size[b]
            total += w
            count -= 1
            if count == 1:
                break
    return words((total, count))


def dinic(n, edges):
    adj = [[] for _ in range(n)]
    cap, dest = [], []
    for u, v, w in edges:
        adj[u].append(len(cap))
        adj[v].append(len(cap) + 1)
        cap.extend((w, 0))
        dest.extend((v, u))
    total = 0
    while True:
        level = [-1] * n
        queue = [0]
        level[0] = 0
        for u in queue:
            for e in adj[u]:
                v = dest[e]
                if cap[e] and level[v] < 0:
                    level[v] = level[u] + 1
                    queue.append(v)
        if level[-1] < 0:
            return words((total,))
        cursor, path = [0] * n, []
        u = 0
        while True:
            if u == n - 1:
                f = min(cap[e] for e in path)
                for e in path:
                    cap[e] -= f
                    cap[e ^ 1] += f
                total += f
                path.clear()
                u = 0
            elif cursor[u] == len(adj[u]):
                level[u] = -1
                if not path:
                    break
                u = dest[path.pop() ^ 1]
                cursor[u] += 1
            else:
                e = adj[u][cursor[u]]
                v = dest[e]
                if cap[e] and level[v] == level[u] + 1:
                    path.append(e)
                    u = v
                else:
                    cursor[u] += 1


def graph(work, data):
    n, = struct.unpack_from("<I", data)
    edges = struct.iter_unpack("<III", memoryview(data)[4:])
    if work == "mst":
        return mst(n, edges)
    if work == "flow":
        return dinic(n, edges)
    adj = [[] for _ in range(n)]
    for u, v, w in edges:
        if work != "topo" or u < v:
            adj[u].append((v, w))
    if work == "scc":
        return tarjan(adj)
    if work == "topo":
        return topo(adj)
    return paths(adj, work == "dijkstra")


def uri(data):
    rows = []
    for line in data.decode("ascii").splitlines():
        text, ref = line.split("\t")
        u = urlsplit(text)
        host = u.netloc.lower().removesuffix(":443")
        # Only these escapes occur in the input; normalize the unreserved one, and
        # uppercase the reserved one without changing component delimiters.
        path = urlsplit(urljoin("https://example.test", u.path.replace("%7e", "~"))).path
        normal = urlunsplit((u.scheme.lower(), host, path, u.query.replace("%2f", "%2F"), u.fragment))
        rows.append("\t".join((normal, urljoin(normal, ref), urlencode(parse_qsl(u.query)))) + "\n")
    return "".join(rows).encode("ascii")


def address_bytes(ip):
    if ip.version == 4:
        return words((32, int(ip), 0, 0, 0))
    return words((128, *struct.unpack(">4I", ip.packed)))


def network_bytes(prefix):
    return address_bytes(prefix.network_address) + words((prefix.prefixlen,))


def cidr(data):
    prefix_text, queries = data.decode("ascii").split("\n\n")
    nets = list(map(ipaddress.ip_network, prefix_text.splitlines()))
    by_width = {32: {}, 128: {}}
    for i, p in enumerate(nets, 1):
        by_width[p.max_prefixlen].setdefault(p.prefixlen, {})[int(p.network_address)] = i
    levels = {w: sorted(tab.items(), reverse=True) for w, tab in by_width.items()}
    compact = [p for v in (4, 6) for p in ipaddress.collapse_addresses(x for x in nets if x.version == v)]
    out = bytearray(words((len(compact),)))
    for p in compact:
        out += network_bytes(p)
    probes = {4: ipaddress.ip_network("10.32.0.0/16"), 6: ipaddress.ip_network("2001:db8::/40")}
    for row in queries.splitlines():
        ip = ipaddress.ip_address(row.split("/", 1)[0])
        p = ipaddress.ip_network(row, strict=False)
        v, route = int(ip), 0
        for bits, table in levels[ip.max_prefixlen]:
            shift = ip.max_prefixlen - bits
            route = table.get(v >> shift << shift, 0)
            if route:
                break
        out += address_bytes(ip) + network_bytes(p) + words((route, p.overlaps(probes[ip.version])))
    return out


def mime(data):
    prefix = b'Content-Type: multipart/form-data; boundary="mix-boundary"\r\n\r\n'
    parser = BytesParser(policy=policy.default)
    out, i = bytearray(), 0
    while i < len(data):
        n, = struct.unpack_from("<I", data, i)
        i += 4
        parts = list(parser.parsebytes(prefix + data[i:i + n]).iter_parts())
        out += words((len(parts),))
        for p in parts:
            fields = (p.get_param("name", header="content-disposition"), p.get_filename("") or "",
                      p.get_content_type(), p.get_param("charset") or "", str(p.get("subject", "")))
            for f in (*[x.encode() for x in fields], p.get_payload(decode=True)):
                out += words((len(f),)) + f
        i += n
    return out


def cron_field(s, n):
    if s.startswith("*"):
        return range(0, n, int(s[2:]) if len(s) > 1 else 1)
    return sorted(map(int, s.split(",")))


def cron(data):
    out = []
    for line in data.decode("ascii").splitlines():
        minute, hour, dom, month, week = line.split()
        assert dom == month == "*"
        times = [h * 60 + m for h in cron_field(hour, 24) for m in cron_field(minute, 60)]
        days = cron_field(week, 7)
        d, t = divmod(1704067200 // 60, 1440)
        i = bisect.bisect_right(times, t)
        left = 1000
        while left:
            if (d + 4) % 7 in days and i < len(times):
                take = times[i:i + left]
                out.extend((d * 1440 + x) * 60 for x in take)
                left -= len(take)
            d, i = d + 1, 0
    return words(out)


def main():
    work, source, *target = sys.argv[1:]
    data = Path(source).read_bytes()
    fn = {"uri": uri, "cidr": cidr, "mime": mime, "cron": cron}.get(work)
    out = fn(data) if fn else graph(work, data)
    if target:
        Path(target[0]).write_bytes(out)
    print(len(out), out[len(out) // 2])


if __name__ == "__main__":
    main()
