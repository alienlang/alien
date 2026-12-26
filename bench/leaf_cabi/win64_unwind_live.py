#!/usr/bin/env python3
"""bench/leaf_cabi/win64_unwind_live.py -- Windows-only live x64 unwind worker for Win64 leaf exports.

Linux-host subcommands (plan, check, receipt, mutate) live in Pure Alien:
  bench/leaf_cabi/win64_unwind_live.aln (with win64_unwind_live_{core,coff}.aln).
Invoke this file directly on 64-bit Windows for the ctypes/WinDLL `run` engine.
"""
import hashlib
import json
import os
import struct
import sys


def coff_sections(b):
    mach, nsec, _ts, symptr, nsym, optsz, _ch = struct.unpack_from('<HHIIIHH', b, 0)
    if mach != 0x8664:
        raise SystemExit('not an AMD64 COFF object')
    secs = []
    for i in range(nsec):
        o = 20 + optsz + 40 * i
        name = b[o:o + 8].rstrip(b'\0').decode()
        vsize, _va, rawsz, rawptr, relptr, _ln, nrel, _nln, ch = struct.unpack_from('<IIIIIIHHI', b, o + 8)
        secs.append(dict(name=name, vsize=vsize, rawsz=rawsz, rawptr=rawptr, relptr=relptr, nrel=nrel, ch=ch))
    return secs, symptr, nsym


def parse_alienlf(d):
    if d[:8] != b'ALNLEAF1':
        raise SystemExit('bad .alienlf magic')
    _v, n = struct.unpack_from('<II', d, 8)
    sb = 16 + 40 * n
    out = []
    for i in range(n):
        f = struct.unpack_from('<10I', d, 16 + 40 * i)
        e = d.index(b'\0', sb + f[0])
        out.append(dict(name=d[sb + f[0]:e].decode(), tier=f[1], c_off=f[4], c_len=f[5],
                        fast_off=f[6], fast_len=f[7], slow_off=f[8], slow_len=f[9]))
    return out


def leaf_records(b):
    secs, _, _ = coff_sections(b)
    lf = next((s for s in secs if s['name'] == '.alienlf'), None)
    return parse_alienlf(b[lf['rawptr']:lf['rawptr'] + lf['rawsz']]) if lf else []


def sha256(b):
    return hashlib.sha256(b).hexdigest()


def plan_digest(spec):
    return sha256(json.dumps(spec, sort_keys=True, separators=(',', ':')).encode())


def cmd_run(argv):
    import ctypes as ct
    from ctypes import wintypes
    if ct.sizeof(ct.c_void_p) != 8 or sys.platform != 'win32':
        raise SystemExit('run: needs 64-bit Windows')
    def pop_opt(flag, n):
        if flag not in argv:
            return None
        idx = argv.index(flag)
        vals = argv[idx + 1:idx + 1 + n]
        del argv[idx:idx + 1 + n]
        return vals
    outp = pop_opt('--out', 1)[0]
    dll_arg, jenc_arg = pop_opt('--dll', 2), pop_opt('--jmp-encoding', 1)
    if dll_arg and jenc_arg:
        raise SystemExit('--jmp-encoding patches code in place and needs the in-process COFF loader, not --dll')
    dll, text_rva = (os.path.abspath(dll_arg[0]), int(dll_arg[1], 16)) if dll_arg else (None, 0)
    jenc = jenc_arg[0] if jenc_arg else 'e9'
    if jenc not in ('e9', 'ff25', 'rexff25'):
        raise SystemExit('unknown --jmp-encoding ' + jenc)
    obj, specp = argv[0], argv[1]
    k32, ntdll = ct.WinDLL('kernel32', use_last_error=True), ct.WinDLL('ntdll')
    VEH = ct.WINFUNCTYPE(ct.c_long, ct.c_void_p)
    vp, u64, u32t, dw = ct.c_void_p, ct.c_uint64, ct.c_ulong, wintypes.DWORD
    for mod, fn, res, args in (
        (k32, 'VirtualAlloc', vp, [vp, ct.c_size_t, dw, dw]), (k32, 'LoadLibraryW', vp, [wintypes.LPCWSTR]),
        (k32, 'GetProcAddress', vp, [vp, ct.c_char_p]), (k32, 'GetCurrentThread', vp, None),
        (k32, 'AddVectoredExceptionHandler', vp, [wintypes.ULONG, VEH]),
        (ntdll, 'RtlAddFunctionTable', ct.c_ubyte, [vp, dw, u64]),
        (ntdll, 'RtlLookupFunctionEntry', vp, [u64, ct.POINTER(u64), vp]),
        (ntdll, 'RtlVirtualUnwind', vp, [dw, u64, u64, vp, vp, ct.POINTER(vp), ct.POINTER(u64), vp]),
        (ntdll, 'NtQueryInformationThread', None, [vp, u32t, vp, u32t, vp]),
    ):
        sym = getattr(mod, fn)
        if res is not None:
            sym.restype = res
        if args is not None:
            sym.argtypes = args
    # TEB+0x68 is LastErrorValue on x64 (ThreadBasicInformation.TebBaseAddress).
    tbi = ct.create_string_buffer(48)
    if ntdll.NtQueryInformationThread(k32.GetCurrentThread(), 0, tbi, 48, None) != 0:
        raise SystemExit('NtQueryInformationThread failed')
    last_error, LE_SENT = struct.unpack_from('<Q', tbi.raw, 8)[0] + 0x68, 0x1234ABCD
    CTX_SIZE, OFF_EFLAGS, XMM6 = 1232, 68, 256 + 160 + 96
    REG = {'rax': 120, 'rcx': 128, 'rdx': 136, 'rbx': 144, 'rsp': 152, 'rbp': 160, 'rsi': 168, 'rdi': 176,
           'r8': 184, 'r9': 192, 'r12': 216, 'r13': 224, 'r14': 232, 'r15': 240, 'rip': 248}
    NUM = {'rax': 0, 'rbx': 3, 'rsp': 4, 'rbp': 5, 'rsi': 6, 'rdi': 7, 'r12': 12, 'r13': 13, 'r14': 14, 'r15': 15}
    NONVOL = ['rbx', 'rbp', 'rsi', 'rdi', 'r12', 'r13', 'r14', 'r15']
    SENT = {r: 0x5E000000000000A0 + 0x0101010101 * (k + 1) for k, r in enumerate(NONVOL)}
    def rd64(a): return ct.c_uint64.from_address(a).value
    def wr64(a, v): ct.c_uint64.from_address(a).value = v & 0xFFFFFFFFFFFFFFFF
    def creg(c, r): return rd64(c + REG[r])
    def cset(c, r, v): wr64(c + REG[r], v)
    def u32(a): return ct.c_uint32.from_address(a)
    b, spec = open(obj, 'rb').read(), json.load(open(specp))
    if spec['object_sha256'] != sha256(b):
        raise SystemExit('spec was planned for a different object')
    recs_list = leaf_records(b)

    def load_coff_image():
        secs, symptr, nsym = coff_sections(b)
        strtab, syms, k = symptr + 18 * nsym, [], 0
        while k < nsym:
            o = symptr + 18 * k
            if b[o:o + 4] == b'\0\0\0\0':
                so = struct.unpack_from('<I', b, o + 4)[0]
                nm = b[strtab + so:b.index(b'\0', strtab + so)].decode()
            else:
                nm = b[o:o + 8].rstrip(b'\0').decode()
            value, sec, _typ, cls, naux = struct.unpack_from('<IhHBB', b, o + 8)
            syms.append(dict(name=nm, value=value, sec=sec, cls=cls))
            syms += [None] * naux
            k += 1 + naux
        rva, lay = 0x1000, {}
        for si, s in enumerate(secs):
            if s['name'].startswith('.debug') or s['name'] == '.alienlf':
                continue
            lay[si] = rva
            rva = (rva + max(s['rawsz'], s['vsize'], 16) + 0xFFF) & ~0xFFF
        thunk_rva, stub_rva, total = rva, rva + 0x4000, rva + 0x6000
        base = k32.VirtualAlloc(None, total, 0x3000, 0x40)
        if not base:
            raise SystemExit('VirtualAlloc failed')
        ct.memset(base, 0, total)
        sb = base + stub_rva
        for si, r in lay.items():
            s = secs[si]
            if s['rawptr'] and s['rawsz']:
                ct.memmove(base + r, b[s['rawptr']:s['rawptr'] + s['rawsz']], s['rawsz'])
        trap, tls_count = sb + 0x1F00, sb + 0x1E00
        ct.c_uint8.from_address(trap).value = 0xCC
        mods = [k32.LoadLibraryW(d) for d in ('kernel32', 'kernelbase', 'ntdll', 'bcrypt', 'ws2_32', 'advapi32')]
        unresolved, nthunk, saddr = [], [0], {}
        def tls_counter(fn):  # lock inc qword [rip+count]; mov r11, fn; jmp r11
            at = sb + 0x1D00
            code = (b'\xf0\x48\xff\x05' + struct.pack('<i', tls_count - (at + 8))
                    + b'\x49\xbb' + struct.pack('<Q', fn) + b'\x41\xff\xe3')
            ct.memmove(at, code, len(code))
            return at
        def resolve(nm):
            raw = nm[6:] if nm.startswith('__imp_') else nm
            for m in mods:
                a = k32.GetProcAddress(m, raw.encode()) if m else None
                if a:
                    return a
            unresolved.append(nm)
            return trap
        for idx, s in enumerate(syms):
            if s is None:
                continue
            if s['sec'] > 0 and (s['sec'] - 1) in lay:
                saddr[idx] = base + lay[s['sec'] - 1] + s['value']
            elif s['sec'] == 0 and s['cls'] == 2:
                fn = resolve(s['name'])
                if s['name'] in ('TlsGetValue', '__imp_TlsGetValue'):
                    fn = tls_counter(fn)
                slot = base + thunk_rva + 16 * nthunk[0]
                nthunk[0] += 1
                if s['name'].startswith('__imp_'):
                    wr64(slot, fn)
                else:  # mov r11, imm64; jmp r11
                    ct.memmove(slot, b'\x49\xbb' + struct.pack('<Q', fn) + b'\x41\xff\xe3', 13)
                saddr[idx] = slot
        for si, r in lay.items():
            s = secs[si]
            for q in range(s['nrel']):
                va, symi, typ = struct.unpack_from('<IIH', b, s['relptr'] + 10 * q)
                p, tgt = base + r + va, saddr[symi]
                if typ == 1:  # ADDR64
                    wr64(p, tgt + rd64(p))
                elif typ == 3:  # ADDR32NB
                    u32(p).value = (tgt - base + u32(p).value) & 0xFFFFFFFF
                elif 4 <= typ <= 9:  # REL32, REL32_1..5
                    d = tgt + ct.c_int32.from_address(p).value - (p + 4 + (typ - 4))
                    if not -2**31 <= d < 2**31:
                        raise SystemExit('REL32 out of range')
                    ct.c_int32.from_address(p).value = d
                else:
                    raise SystemExit('unsupported COFF relocation type %d' % typ)
        text = [base + lay[si] for si in lay if secs[si]['name'] == '.text'][0]
        named = {}
        for idx, s in enumerate(syms):
            if s is not None and idx in saddr:
                named.setdefault(s['name'], saddr[idx])
        pdata = [si for si in lay if secs[si]['name'] == '.pdata']
        npdata = 0
        if pdata:
            npdata = secs[pdata[0]]['rawsz'] // 12
            if not ntdll.RtlAddFunctionTable(base + lay[pdata[0]], npdata, base):
                raise SystemExit('RtlAddFunctionTable failed')
        return base, text, named, npdata, sb, tls_count, unresolved

    def load_linked_dll():
        base = k32.LoadLibraryW(dll)
        if not base:
            raise SystemExit('LoadLibraryW failed for ' + dll)
        text = base + text_rva
        named = {'xa_lf_slow_' + r['name']: text + r['slow_off'] for r in recs_list}
        for nm in list(spec['exports']) + ['alien_lib_init']:
            a = k32.GetProcAddress(base, nm.encode())
            if a:
                named[nm] = a
            elif nm != 'alien_lib_init':
                raise SystemExit('DLL does not export ' + nm)
        secs2 = {x['name']: x for x in coff_sections(b)[0]}
        tx, pd, xd = secs2['.text'], secs2.get('.pdata'), secs2.get('.xdata')
        relpos = {o for q in range(tx['nrel']) for o in range(
            struct.unpack_from('<I', b, tx['relptr'] + 10 * q)[0],
            struct.unpack_from('<I', b, tx['relptr'] + 10 * q)[0] + 4)}
        objrec = {}
        if pd and xd:
            for q in range(pd['rawsz'] // 12):
                beg, end, unw = struct.unpack_from('<III', b, pd['rawptr'] + 12 * q)
                n = b[xd['rawptr'] + unw + 2]
                ln = 4 + 2 * (n + (n & 1))
                objrec[beg] = (end, b[xd['rawptr'] + unw:xd['rawptr'] + unw + ln])
        def same_record(off, what, name):
            ib = ct.c_uint64(0)
            fe = ntdll.RtlLookupFunctionEntry(text + off, ct.byref(ib), None)
            if not fe or u32(fe).value + ib.value != text + off:
                dllbind['mismatches'].append([name, 'no loader .pdata record at ' + what])
                return
            want = objrec.get(off)
            end = u32(fe + 4).value + ib.value - text
            uw = ct.string_at(ib.value + u32(fe + 8).value, len(want[1])) if want else b''
            if want is None or end != want[0] or uw != want[1]:
                dllbind['mismatches'].append([name, 'loader record of ' + what + ' differs from the object'])
            dllbind['records_compared'] = dllbind.get('records_compared', 0) + 1
        for r in recs_list:
            if r['tier'] == 0:
                continue
            same_record(r['slow_off'], 'xa_lf_slow', r['name'])
            for o in range(r['fast_off'], r['slow_off']):
                if o not in relpos and ct.c_uint8.from_address(text + o).value != b[tx['rawptr'] + o]:
                    dllbind['mismatches'].append([r['name'], o - r['fast_off']])
                    break
            if ct.c_uint8.from_address(text + r['fast_off']).value == 0x55:
                same_record(r['fast_off'], 'xa_lf_fast', r['name'])
        dllbind['sha256'], dllbind['text_rva'] = sha256(open(dll, 'rb').read()), '%x' % text_rva
        sb = k32.VirtualAlloc(None, 0x2000, 0x3000, 0x40)
        ct.memset(sb, 0, 0x2000)
        return base, text, named, 0, sb, sb + 0x1E00, []

    dllbind = dict(mismatches=[])
    base, text, named, npdata, sb, tls_count, unresolved = (load_coff_image if dll is None else load_linked_dll)()
    recs, reenc = {r['name']: r for r in recs_list}, dict(encoding=jenc, patched=0, skipped=[])
    if jenc != 'e9':
        slot_at = sb + 0x1800
        for name, e in spec['exports'].items():
            r = recs[name]
            for off, fill in e.get('bail_jmps', []):
                if fill < (1 if jenc == 'ff25' else 2):
                    reenc['skipped'].append([name, off])
                    continue
                pc = text + r['fast_off'] + off
                wr64(slot_at, text + r['slow_off'])
                op = b'\xff\x25' if jenc == 'ff25' else b'\x48\xff\x25'
                ct.memmove(pc, op + struct.pack('<i', slot_at - (pc + len(op) + 4)), len(op) + 4)
                slot_at += 8
                reenc['patched'] += 1

    st, data = sb, sb + 0x1000
    orig, target = data + 64, data + 72
    def rex(r): return 0x48 | (4 if r >= 8 else 0)
    def emit(at, parts):
        code = bytearray()
        for kind, *a in parts:
            if kind == 'raw':
                code += bytes(a[0])
            elif kind in ('st', 'ld', 'lea'):
                r = NUM[a[0]]
                code += bytes([rex(r), {'st': 0x89, 'ld': 0x8B, 'lea': 0x8D}[kind], ((r & 7) << 3) | 5])
                code += struct.pack('<i', a[1] - (at + len(code) + 4))
            elif kind == 'movabs':
                r = NUM[a[0]]
                code += bytes([0x48 | (1 if r >= 8 else 0), 0xB8 + (r & 7)]) + struct.pack('<Q', a[1])
            elif kind == 'jmpm':
                code += b'\xff\x25' + struct.pack('<i', a[0] - (at + len(code) + 6))
        ct.memmove(at, bytes(code), len(code))
    stub_ret, marker, tstub = st + 0x400, st + 0x600, st + 0x800
    emit(stub_ret, [('ld', r, data + 8 * q) for q, r in enumerate(NONVOL)] + [('jmpm', orig)])
    emit(marker, [('movabs', 'rax', 0x5EED5EED5EED5EED), ('raw', [0xC3])])
    emit(tstub, [('raw', [0x9C, 0x81, 0x0C, 0x24, 0x00, 0x01, 0x00, 0x00, 0x9D]), ('jmpm', target)])
    emit(st, [('raw', [0x48, 0x8B, 0x04, 0x24]), ('st', 'rax', orig), ('lea', 'rax', stub_ret),
              ('raw', [0x48, 0x89, 0x04, 0x24])]
         + [('st', r, data + 8 * q) for q, r in enumerate(NONVOL)]
         + [('movabs', r, SENT[r]) for r in NONVOL]
         + [('raw', [0x9C, 0x81, 0x0C, 0x24, 0x00, 0x01, 0x00, 0x00, 0x9D]), ('jmpm', target)])

    scratch = ct.create_string_buffer(CTX_SIZE + 16)
    cbuf, state = (ct.addressof(scratch) + 15) & ~15, {'a': None}
    def unwind_check(ctx, a, pc):
        ct.memmove(cbuf, ctx, CTX_SIZE)
        ib = ct.c_uint64(0)
        fe = ntdll.RtlLookupFunctionEntry(pc, ct.byref(ib), None)
        in_fast = a['f0'] <= pc < a['f1']
        if fe:
            hd, est = ct.c_void_p(0), ct.c_uint64(0)
            ntdll.RtlVirtualUnwind(0, ib.value, pc, fe, cbuf, ct.byref(hd), ct.byref(est), None)
            if in_fast and u32(fe).value + ib.value != a['f0']:
                return 'the .pdata entry for a fast PC does not start at xa_lf_fast'
        else:
            if in_fast and a['framed']:
                return 'no .pdata entry for a PC of a framed fast body'
            rsp = creg(cbuf, 'rsp')
            cset(cbuf, 'rip', rd64(rsp))
            cset(cbuf, 'rsp', rsp + 8)
        e, bad = a['entry'], []
        if creg(cbuf, 'rip') != e['ret']:
            bad.append('rip %#x != caller %#x' % (creg(cbuf, 'rip'), e['ret']))
        if creg(cbuf, 'rsp') != e['rsp'] + 8:
            bad.append('rsp %#x != caller %#x' % (creg(cbuf, 'rsp'), e['rsp'] + 8))
        bad += ['%s %#x != caller value' % (r, creg(cbuf, r)) for r in NONVOL if creg(cbuf, r) != e['nv'][r]]
        if ct.string_at(cbuf + XMM6, 160) != e['xmm']:
            bad.append('xmm6..xmm15 changed')
        return '; '.join(bad) or None

    def where(a, pc):
        return ('fast+%#x' % (pc - a['f0'])) if a['f0'] <= pc < a['f1'] else ('c+%#x' % (pc - a['c0']))

    def on_exception(ptrs):
        a = state['a']
        try:
            ctx, code = rd64(ptrs + 8), u32(rd64(ptrs)).value
            if a is None:
                return 0
            pc = creg(ctx, 'rip')
            inside = a['c0'] <= pc < a['c1'] or a['f0'] <= pc < a['f1']
            if code in (0xC0000005, 0xC0000094, 0xC0000095) and inside and a['entry'] is not None and a['dispatch']:
                a['fault'] = '%#x at %s' % (code, where(a, pc))
                why = unwind_check(ctx, a, pc)
                if why:
                    a['fails'].append('%s (faulting context): %s' % (where(a, pc), why))
                u32(ctx + OFF_EFLAGS).value &= ~0x100
                return 0
            if code in (0xC0000005, 0xC0000094, 0xC0000095) and inside and a['entry'] is not None:
                a['fault'] = '%#x at %s' % (code, where(a, pc))
                fault_addr = rd64(rd64(ptrs) + 40)
                a['fault_addr'] = fault_addr
                if not a['may_fault']:
                    a['fails'].append('fault at %s on an input that must not fault' % where(a, pc))
                if code == 0xC0000005 and fault_addr < 0x10000:
                    a['fails'].append('NULL-page access at %s (address %#x)' % (where(a, pc), fault_addr))
                if code != 0xC0000005:
                    kind = 'divide' if code == 0xC0000094 else 'overflow'
                    a['fails'].append('hardware %s fault at %s' % (kind, where(a, pc)))
                cset(ctx, 'rip', marker)
                cset(ctx, 'rsp', a['entry']['rsp'])
                for r in NONVOL:
                    cset(ctx, r, SENT[r])
                u32(ctx + OFF_EFLAGS).value &= ~0x100
                return -1
            if code != 0x80000004:
                return 0
            if a['entry'] is None:
                rsp = creg(ctx, 'rsp')
                a['entry'] = dict(rsp=rsp, ret=rd64(rsp), xmm=ct.string_at(ctx + XMM6, 160),
                                  nv={r: creg(ctx, r) for r in NONVOL},
                                  args={r: creg(ctx, r) for r in ('rcx', 'rdx', 'r8', 'r9')},
                                  xa=ct.string_at(ctx + XMM6 - 96, 64),
                                  stk=ct.string_at(rsp + 8, a['stk_bytes']), tls=rd64(tls_count))
                u32(last_error).value = LE_SENT
                if pc != a['c0'] or (a['entry']['ret'] != stub_ret and not a['dispatch']):
                    a['fails'].append('first step is not the c-sym entry with the stub return address')
            keep = False
            if inside:
                keep = True
                why = unwind_check(ctx, a, pc)
                in_fast = a['f0'] <= pc < a['f1']
                (a['vf'] if in_fast else a['vc']).add(pc - (a['f0'] if in_fast else a['c0']))
                if why:
                    a['fails'].append('%s: %s' % (where(a, pc), why))
                rd = a['redirect']
                if rd is not None and not a['redirected'] and pc == a['f0'] + rd[0]:
                    a['redirected'] = True
                    for off in (rd[2] if len(rd) > 2 else []):
                        why = unwind_check(ctx, a, a['f0'] + off)
                        a['vf'].add(off)
                        if why:
                            a['fails'].append('fast+%#x (probed): %s' % (off, why))
                    npc = a['f0'] + rd[1]
                    cset(ctx, 'rip', npc)
                    a['vf'].add(rd[1])
                    why = unwind_check(ctx, a, npc)
                    if why:
                        a['fails'].append('%s (re-entered): %s' % (where(a, npc), why))
            elif pc == a['f1']:
                a['bailed'] = True
                ib = ct.c_uint64(0)
                fe = ntdll.RtlLookupFunctionEntry(pc, ct.byref(ib), None)
                if not fe or u32(fe).value + ib.value != a['f1']:
                    a['fails'].append('xa_lf_slow entry is not the start of its own .pdata record')
                else:
                    why = unwind_check(ctx, a, pc)
                    if why:
                        a['fails'].append('xa_lf_slow entry: %s' % why)
                a['from_fast'] = a['last'] is not None and a['f0'] <= a['last'] < a['f1']
                if creg(ctx, 'rsp') != a['entry']['rsp']:
                    a['fails'].append('xa_lf_slow entered with rsp %#x != entry rsp' % creg(ctx, 'rsp'))
                a['fails'] += ['xa_lf_slow entered with %s not restored' % r
                               for r in NONVOL if creg(ctx, r) != a['entry']['nv'][r]]
                if a['from_fast']:
                    for pos, kind in enumerate(a['kinds'][:4]):
                        if kind == 'f':
                            if ct.string_at(ctx + XMM6 - 96 + 16 * pos, 8) != a['entry']['xa'][16 * pos:16 * pos + 8]:
                                a['fails'].append('xa_lf_slow entered with xmm%d not restored' % pos)
                        else:
                            g = ('rcx', 'rdx', 'r8', 'r9')[pos]
                            if creg(ctx, g) != a['entry']['args'][g]:
                                a['fails'].append('xa_lf_slow entered with %s not restored' % g)
                if ct.string_at(a['entry']['rsp'] + 8, a['stk_bytes']) != a['entry']['stk']:
                    a['fails'].append('caller shadow space or stack arguments modified before xa_lf_slow')
                if a['from_fast'] and u32(last_error).value != LE_SENT:
                    a['fails'].append('LastError changed before xa_lf_slow')
                if a['from_fast'] and rd64(tls_count) != a['entry']['tls']:
                    a['fails'].append('fast body called TlsGetValue before bailing')
                cset(ctx, 'rip', marker)
            elif pc == stub_ret and a['last'] is not None and a['f0'] <= a['last'] < a['f1']:
                a['returned'] = True
                if creg(ctx, 'rsp') != a['entry']['rsp'] + 8:
                    a['fails'].append('returned with rsp %#x != entry rsp + 8' % creg(ctx, 'rsp'))
                a['fails'] += ['returned with %s clobbered' % r
                               for r in NONVOL if creg(ctx, r) != a['entry']['nv'][r]]
                if ct.string_at(ctx + XMM6, 160) != a['entry']['xmm']:
                    a['fails'].append('returned with xmm6..xmm15 clobbered')
                if ct.string_at(a['entry']['rsp'] + 8, a['stk_bytes']) != a['entry']['stk']:
                    a['fails'].append('returned with caller shadow space or stack arguments modified')
                if rd64(tls_count) != a['entry']['tls']:
                    a['fails'].append('fast path called TlsGetValue')
                if u32(last_error).value != LE_SENT:
                    a['fails'].append('fast path changed LastError')
            elif pc != stub_ret and not a['dispatch']:
                a['fails'].append('left the leaf to %#x' % pc)
            a['last'] = pc
            fl = u32(ctx + OFF_EFLAGS)
            fl.value = (fl.value | 0x100) if keep else (fl.value & ~0x100)
            return -1
        except Exception as ex:
            import traceback
            traceback.print_exc()
            sys.stderr.flush()
            if a is not None:
                a['fails'].append('tracer exception: %r' % ex)
                if u32(rd64(ptrs)).value == 0x80000004:
                    u32(rd64(ptrs + 8) + OFF_EFLAGS).value &= ~0x100
                    return -1
            return 0
    handler = VEH(on_exception)
    BUF_SIZE = 1 << 16
    res_buf = k32.VirtualAlloc(None, 64 << 30, 0x2000, 0x01)
    buf = k32.VirtualAlloc(res_buf + (32 << 30), BUF_SIZE, 0x1000, 0x04) if res_buf else None
    if not buf:
        raise SystemExit('buffer allocation failed')
    def reset_buf():
        ct.memset(buf, 0, BUF_SIZE)
        for q in range(256):
            ct.c_uint8.from_address(buf + q).value = (q * 37 + 11) & 255
    CT = {'i64': ct.c_int64, 'int': ct.c_int64, 'u64': ct.c_uint64, 'i32': ct.c_int32, 'u32': ct.c_uint32,
          'i16': ct.c_int16, 'u16': ct.c_uint16, 'i8': ct.c_int8, 'u8': ct.c_uint8, 'bool': ct.c_bool,
          'f64': ct.c_double, 'f32': ct.c_float, 'c-ptr': ct.c_uint64}
    protos = {}
    for pc_item in spec['calls']:
        protos.setdefault(pc_item['export'], pc_item)
    def make_call(name, args, **extra):
        p = protos[name]
        return dict(export=name, args=args, ret=p['ret'], types=p.get('types'), ret_type=p.get('ret_type'), **extra)
    def marshal(c):
        decl = c.get('types') or [None] * len(c['args'])
        types, vals = [], []
        for (kind, v), t in zip(c['args'], decl):
            typ = CT.get(t) or (ct.c_double if kind == 'f' else ct.c_uint64 if kind == 'p' else ct.c_int64)
            if kind == 'p':
                v = buf + int(v)
            elif typ in (ct.c_double, ct.c_float):
                v = float(v)
            elif typ is ct.c_bool:
                v = bool(int(v) & 0xFF)
            else:
                bits = 8 * ct.sizeof(typ)
                v = int(v) & ((1 << bits) - 1)
                if typ in (ct.c_int64, ct.c_int32, ct.c_int16, ct.c_int8) and v >= 1 << (bits - 1):
                    v -= 1 << bits
            types.append(typ)
            vals.append(v)
        if c.get('ret_type') == 'void':
            return types, vals, None
        rt = CT.get(c.get('ret_type')) or (ct.c_double if c.get('ret') == 'f' else ct.c_int64)
        return types, vals, (ct.c_uint8 if rt is ct.c_bool else rt)
    def norm_ret(r, rt):
        if rt is None:
            return 0
        if rt is ct.c_double:
            return struct.unpack('<Q', struct.pack('<d', r))[0]
        return struct.unpack('<I', struct.pack('<f', r))[0] if rt is ct.c_float else int(r)
    def call(c, redirect=None, dispatch=False):
        name, rec = c['export'], recs.get(c['export'])
        if rec is None or rec['tier'] == 0:
            return dict(export=name, args=c['args'], skipped='no fast clone')
        e = spec['exports'][name]
        reset_buf()
        wr64(target, named[name])
        types, vals, rt = marshal(c)
        fn = ct.CFUNCTYPE(rt, *types)(tstub if dispatch else st)
        nstk = max(0, len(c['args']) - 4)
        a = dict(c0=text + rec['c_off'], c1=text + max(rec['c_off'] + rec['c_len'], rec['fast_off']),
                 f0=text + rec['fast_off'], f1=text + rec['slow_off'], framed=e['framed'], entry=None,
                 vc=set(), vf=set(), fails=[], bailed=False, from_fast=False, fault=None, last=None,
                 redirect=redirect, redirected=False, dispatch=dispatch, kinds=[k for k, _ in c['args']],
                 stk_bytes=32 + 8 * nstk, returned=False, may_fault=c.get('may_fault', False), orig=c.get('orig_fault'))
        state['a'] = a
        if dispatch:
            try:
                r = fn(*vals)
                a['fails'].append('expected a structured exception, the call returned')
            except OSError as ex:
                r, a['dispatched'] = 0, str(ex)
            state['a'] = None
            if a['fault'] != c.get('orig_fault'):
                a['fails'].append('replayed fault %s differs from the original %s' % (a['fault'], c.get('orig_fault')))
            return dict(export=name, tier=rec['tier'], args=c['args'], dispatch=True, fault=a['fault'],
                        orig_fault=c.get('orig_fault'), dispatched=a.get('dispatched'),
                        visited_fast=sorted(a['vf']), visited_c=sorted(a['vc']), fails=a['fails'])
        r = fn(*vals)
        state['a'] = None
        if redirect is not None and not a['redirected']:
            a['fails'].append('re-entry source +%#x never executed' % redirect[0])
        return dict(export=name, tier=rec['tier'], args=c['args'], redirect=redirect, may_fault=a['may_fault'],
                    ret=norm_ret(r, rt), bailed=a['bailed'], from_fast=a['from_fast'], fault=a['fault'],
                    returned=a['returned'], visited_fast=sorted(a['vf']), visited_c=sorted(a['vc']), fails=a['fails'])
    def native(c, addr):
        reset_buf()
        types, vals, rt = marshal(c)
        try:
            r = ct.CFUNCTYPE(rt, *types)(addr)(*vals)
        except OSError as ex:
            return 'fault: %s' % ex, ct.string_at(buf, BUF_SIZE)
        return norm_ret(r, rt), ct.string_at(buf, BUF_SIZE)

    init = named.get('alien_lib_init')
    init_rc = ct.CFUNCTYPE(ct.c_int64)(init)() if init else None
    if not k32.AddVectoredExceptionHandler(1, handler):
        raise SystemExit('AddVectoredExceptionHandler failed')
    results = [call(c) for c in spec['calls']]
    for name, e in sorted(spec['exports'].items()):
        if not e['framed']:
            continue
        src = e.get('reentry_src', e['pro_end'])
        donor = next((r for r in results if r.get('export') == name and src in r.get('visited_fast', [])
                      and not r.get('fault') and not r.get('redirect')), None)
        if donor is None:
            results.append(dict(export=name, fails=['no call reached the re-entry source PC'], visited_fast=[]))
            continue
        base_c = make_call(name, donor['args'], may_fault=False)
        for s in e['epi_starts']:
            results.append(call(base_c, [src, s]))
        seen = {p for r in results if r.get('export') == name for p in r.get('visited_fast', [])}
        probes = sorted(set(e['all_pcs']) - seen - {src})
        if probes:
            results.append(call(base_c, [src, e['epi_starts'][0], probes]))
    seh, done = dict(calls=0, dispatched=0), {}
    for r in list(results):
        e = spec['exports'].get(r.get('export'))
        if not e or not e['framed'] or not r.get('fault') or 'fast+' not in r['fault'] or r.get('redirect'):
            continue
        if done.get(r['export'], 0) >= 3:
            continue
        done[r['export']] = done.get(r['export'], 0) + 1
        d = call(make_call(r['export'], r['args'], may_fault=True, orig_fault=r['fault']), dispatch=True)
        seh['calls'] += 1
        seh['dispatched'] += d.get('dispatched') is not None and not d['fails']
        results.append(d)
    parity = dict(calls=0, mismatches=[])
    for r in results:
        if ('skipped' in r or r.get('fault') or r.get('redirect') or r.get('dispatch') or 'args' not in r
                or any(k == 'p' and v < 0 for k, v in r['args'])):
            continue
        c = make_call(r['export'], r['args'])
        full, bfull = native(c, named[c['export']])
        slow, bslow = native(c, named['xa_lf_slow_' + c['export']])
        parity['calls'] += 1
        parity.setdefault('inputs', []).append([c['export'], json.dumps(c['args']),
                                                isinstance(full, str) and isinstance(slow, str)])
        if isinstance(full, str):
            parity['faults'] = parity.get('faults', 0) + 1
        if full != slow or bfull != bslow or not (r['bailed'] or r['ret'] == full):
            parity['mismatches'].append(dict(export=c['export'], args=c['args'], full=full, slow=slow,
                                             traced=r['ret'], buffers_equal=bfull == bslow))
    parity['fault_calls'] = 0
    for r in [x for x in results if x.get('fault') and not x.get('dispatch') and not x.get('redirect')]:
        c = make_call(r['export'], r['args'])
        slow, _ = native(c, named['xa_lf_slow_' + c['export']])
        parity['fault_calls'] += 1
        parity.setdefault('fault_inputs', []).append([c['export'], json.dumps(c['args'])])
        if not (isinstance(slow, str) and 'access violation' in slow):
            parity['mismatches'].append(dict(export=c['export'], args=c['args'], full=r['fault'], slow=slow,
                                             traced=None, buffers_equal=None))
    ver = sys.getwindowsversion()
    out = dict(os='Windows %d.%d.%d' % (ver.major, ver.minor, ver.build), object_sha256=sha256(b),
               plan_sha256=plan_digest(spec), init_rc=init_rc, npdata=npdata, unresolved=unresolved,
               parity=parity, seh=seh, jmp_encoding=reenc,
               image='linked DLL (Windows loader)' if dll else 'COFF object (in-process loader)',
               tls_get_value_calls=rd64(tls_count), tls_counted=dll is None,
               dll=dllbind if dll else None, results=results)
    json.dump(out, open(outp, 'w'), indent=0)
    print('run: %s, %d calls, %d failures, native parity %d calls / %d mismatches, '
          'SEH dispatch %d/%d, jmp %s (%d patched)' % (
              out['os'], len(results), sum(len(r['fails']) for r in results), parity['calls'],
              len(parity['mismatches']), seh['dispatched'], seh['calls'], jenc, reenc['patched']))


def main():
    if len(sys.argv) < 2 or sys.argv[1] != 'run':
        sys.stderr.write(
            'win64_unwind_live.py is the Windows-only `run` worker; '
            'use bench/leaf_cabi/win64_unwind_live.aln (Linux host) for plan/check/receipt/mutate.\n')
        return 2
    return cmd_run(sys.argv[2:]) or 0


if __name__ == '__main__':
    sys.exit(main())
