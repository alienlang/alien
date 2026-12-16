% [Alien pure view (erlang) | 21 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_air_rt_pal_win_data/0, xa_air_rt_pal_win_routines/0, xa_air_rt_pal_win_routines_lazy/0, xa_air_rt_pal_win_import_names/0, xa_air_rt_pal_darwin_reuse_routines/0, xa_air_rt_pal_lib_trim_routines/0]).

%% Return static (data ...) forms for the Win32 PAL (all Win32 PAL state lives inside rt_pal_futex_table).
xa_air_rt_pal_win_data() ->
    nil.

%% Normalize Win32 errors and provide virtual memory wrappers.
% local
xa_air_rt_pal_win_core() ->
    [
        [
            routine,
            "rt_pal_init_fsgsbase",
            nil,
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            [
                'let*',
                [
                    [buf, ptr, [alloca, 8]],
                    [
                        '$x2',
                        n_avx,
                        [
                            zext,
                            i64,
                            [
                                trunc,
                                i32,
                                [
                                    'call-ext-raw',
                                    "GetEnvironmentVariableA",
                                    0,
                                    ['+', ['val->i64', [data, "rt_d_pal_no_avx2"]], 14],
                                    ['ptr->i64', buf],
                                    4
                                ]
                            ]
                        ],
                        no_avx,
                        ['if', ['and', ['==', n_avx, 1], ['==', [zext, i64, [load, i8, buf, 0]], 49]], 1, 0],
                        n_fma,
                        [
                            zext,
                            i64,
                            [
                                trunc,
                                i32,
                                [
                                    'call-ext-raw',
                                    "GetEnvironmentVariableA",
                                    0,
                                    ['+', ['val->i64', [data, "rt_d_pal_no_fma3"]], 14],
                                    ['ptr->i64', buf],
                                    4
                                ]
                            ]
                        ],
                        no_fma,
                        ['if', ['and', ['==', n_fma, 1], ['==', [zext, i64, [load, i8, buf, 0]], 49]], 1, 0],
                        n_sse,
                        [
                            zext,
                            i64,
                            [
                                trunc,
                                i32,
                                [
                                    'call-ext-raw',
                                    "GetEnvironmentVariableA",
                                    0,
                                    ['+', ['val->i64', [data, "rt_d_pal_no_sse42"]], 14],
                                    ['ptr->i64', buf],
                                    4
                                ]
                            ]
                        ],
                        no_sse,
                        ['if', ['and', ['==', n_sse, 1], ['==', [zext, i64, [load, i8, buf, 0]], 49]], 1, 0]
                    ]
                ],
                [
                    'if',
                    ['!=', no_sse, 0],
                    [store, i64, ['i64->ptr', ['sym-addr', "rt_has_sse42"]], 0, 2],
                    ['if', ['!=', no_avx, 0], [store, i64, ['i64->ptr', ['sym-addr', "rt_has_sse42"]], 0, 8]]
                ],
                [
                    '$x11',
                    ['and', ['==', no_avx, 0], ['==', no_fma, 0]],
                    ['call-void', "rt_x64_detect_avx2_fma"],
                    [
                        '$x9',
                        [
                            n_512,
                            [
                                zext,
                                i64,
                                [
                                    trunc,
                                    i32,
                                    [
                                        'call-ext-raw',
                                        "GetEnvironmentVariableA",
                                        0,
                                        ['+', ['val->i64', [data, "rt_d_pal_no_avx512"]], 14],
                                        ['ptr->i64', buf],
                                        4
                                    ]
                                ]
                            ]
                        ],
                        [
                            'if',
                            ['not', ['and', ['==', n_512, 1], ['==', [zext, i64, [load, i8, buf, 0]], 49]]],
                            ['call-void', "rt_x64_detect_avx512vl_dq"]
                        ]
                    ]
                ],
                [
                    '$x9',
                    [
                        n_s41,
                        [
                            zext,
                            i64,
                            [
                                trunc,
                                i32,
                                [
                                    'call-ext-raw',
                                    "GetEnvironmentVariableA",
                                    0,
                                    ['+', ['val->i64', [data, "rt_d_pal_no_sse41"]], 14],
                                    ['ptr->i64', buf],
                                    4
                                ]
                            ]
                        ]
                    ],
                    [
                        'if',
                        ['not', ['and', ['==', n_s41, 1], ['==', [zext, i64, [load, i8, buf, 0]], 49]]],
                        ['call-void', "rt_x64_detect_sse41"]
                    ]
                ],
                [ret]
            ]
        ],
        [
            routine,
            "rt_pal_map_os_errno",
            [[e, i64]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            ['if', ['==', e, 0], [ret, 0]],
            ['if', ['or', ['==', e, 2], ['==', e, 3]], [ret, 2]],
            ['if', ['==', e, 4], [ret, 24]],
            ['if', ['or', ['==', e, 5], ['==', e, 32]], [ret, 13]],
            ['if', ['==', e, 6], [ret, 9]],
            ['if', ['or', ['==', e, 8], ['==', e, 14]], [ret, 12]],
            ['if', ['==', e, 87], [ret, 22]],
            ['if', ['or', ['==', e, 80], ['==', e, 183]], [ret, 17]],
            ['if', ['or', ['==', e, 109], ['==', e, 232]], [ret, 32]],
            ['$x14', ['==', e, 112], 28],
            ['$x14', ['or', ['==', e, 122], ['==', e, 206]], 34],
            ['if', ['==', e, 145], [ret, 39]],
            ['if', ['==', e, 267], [ret, 20]],
            ['if', ['or', ['==', e, 258], ['==', e, 1460], ['==', e, 10060]], [ret, 110]],
            ['if', ['==', e, 10004], [ret, 4]],
            ['if', ['==', e, 10009], [ret, 9]],
            ['if', ['==', e, 10013], [ret, 13]],
            ['if', ['==', e, 10014], [ret, 14]],
            ['if', ['==', e, 10022], [ret, 22]],
            ['if', ['==', e, 10024], [ret, 24]],
            ['if', ['==', e, 10035], [ret, 11]],
            ['if', ['==', e, 10036], [ret, 115]],
            ['if', ['==', e, 10037], [ret, 114]],
            ['if', ['==', e, 10038], [ret, 88]],
            ['if', ['==', e, 10040], [ret, 90]],
            ['if', ['==', e, 10042], [ret, 92]],
            ['if', ['==', e, 10047], [ret, 97]],
            ['if', ['==', e, 10048], [ret, 98]],
            ['if', ['==', e, 10049], [ret, 99]],
            ['if', ['==', e, 10051], [ret, 101]],
            ['if', ['==', e, 10053], [ret, 103]],
            ['if', ['==', e, 10054], [ret, 104]],
            ['if', ['==', e, 10055], [ret, 105]],
            ['if', ['==', e, 10056], [ret, 106]],
            ['if', ['==', e, 10057], [ret, 107]],
            ['if', ['==', e, 10058], [ret, 32]],
            ['if', ['==', e, 10061], [ret, 111]],
            ['if', ['==', e, 10065], [ret, 113]],
            [ret, 5]
        ],
        [
            routine,
            "rt_pal_neg_errno",
            nil,
            i64,
            [
                '$x9',
                [e, [zext, i64, [trunc, i32, ['call-ext-raw', "GetLastError", 0]]]],
                [ret, ['-', 0, [call, "rt_pal_map_os_errno", e]]]
            ]
        ],
        [
            routine,
            "rt_pal_neg_errno_raw",
            nil,
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                '$x9',
                [e, [zext, i64, [trunc, i32, ['call-ext-raw', "GetLastError", 0]]]],
                [ret, ['-', 0, [call, "rt_pal_map_os_errno", e]]]
            ]
        ],
        [
            routine,
            "rt_pal_mmap_anon",
            [[sz, i64]],
            i64,
            [
                '$x9',
                [p, ['call-ext-raw', "VirtualAlloc", 0, 0, sz, 12288, 4]],
                ['if', ['==', p, 0], [ret, -12], [ret, p]]
            ]
        ],
        [
            routine,
            "rt_pal_mmap_anon_raw",
            [[sz, i64]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                '$x9',
                [p, ['call-ext-raw', "VirtualAlloc", 0, 0, sz, 12288, 4]],
                ['if', ['==', p, 0], [ret, -12], [ret, p]]
            ]
        ],
        [
            routine,
            "rt_pal_munmap",
            [['$x7', addr, sz]],
            i64,
            [
                '$x9',
                [ok, [zext, i64, [trunc, i32, ['call-ext-raw', "VirtualFree", 0, addr, 0, 32768]]]],
                ['if', ['==', ok, 0], [ret, [call, "rt_pal_neg_errno"]], [ret, 0]]
            ]
        ],
        [
            routine,
            "rt_pal_munmap_raw",
            [['$x7', addr, sz]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                '$x9',
                [ok, [zext, i64, [trunc, i32, ['call-ext-raw', "VirtualFree", 0, addr, 0, 32768]]]],
                ['if', ['==', ok, 0], [ret, [call, "rt_pal_neg_errno_raw"]], [ret, 0]]
            ]
        ],
        [
            routine,
            "rt_pal_win_prot",
            [[prot, i64]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                '$x9',
                [p, ['and', prot, 7]],
                ['if', ['==', p, 0], [ret, 1]],
                ['if', ['==', p, 1], [ret, 2]],
                ['if', ['or', ['==', p, 2], ['==', p, 3]], [ret, 4]],
                ['if', ['==', p, 4], [ret, 16]],
                ['if', ['==', p, 5], [ret, 32]],
                [ret, 64]
            ]
        ],
        [
            routine,
            "rt_pal_mprotect",
            [['$x7', addr, sz, prot]],
            i64,
            [
                'let',
                [[wp, i64, [call, "rt_pal_win_prot", prot]], [oldp, ptr, [alloca, 8]]],
                [
                    '$x9',
                    [
                        ok,
                        [zext, i64, [trunc, i32, ['call-ext-raw', "VirtualProtect", 0, addr, sz, wp, ['ptr->i64', oldp]]]]
                    ],
                    ['if', ['==', ok, 0], [ret, [call, "rt_pal_neg_errno"]], [ret, 0]]
                ]
            ]
        ],
        [routine, "rt_pal_mmap_file_ro", [['$x7', fd, sz]], i64, [ret, -38]],
        [routine, "rt_pal_jit_wx", [[write_p, i64]], '->', nil, [attrs, noguard], [ret]]
    ].

%% Store native handles and sockets behind PAL descriptors.
% local
xa_air_rt_pal_win_fd_table() ->
    [
        [
            routine,
            "rt_win_fdt",
            nil,
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                'let*',
                [
                    [sp, ptr, ['i64->ptr', ['+', ['sym-addr', "rt_pal_futex_table"], 1568]]],
                    [cur, i64, ['load-acq', i64, sp, 0]]
                ],
                ['if', ['!=', cur, 0], [ret, cur]],
                [
                    '$x9',
                    [nt, ['call-ext-raw', "VirtualAlloc", 0, 0, 65536, 12288, 4]],
                    ['$x13', nt, [ret, 0]],
                    [
                        'let-mv',
                        [[old, i64], [ok, b1]],
                        [cas, i64, sp, 0, 0, nt],
                        ['$x14', ok, nt],
                        ['call-ext-raw-void', "VirtualFree", 0, nt, 0, 32768],
                        [ret, old]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_win_fd_alloc",
            [['$x7', h, kind]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                '$x9',
                [ft, [call, "rt_win_fdt"], i, 3],
                ['$x13', ft, [ret, -12]],
                [
                    while,
                    ['<', i, 4096],
                    [
                        'let',
                        [[kp, ptr, ['i64->ptr', ['+', ft, ['+', [shl, i, 4], 8]]]]],
                        [
                            '$x13',
                            ['load-acq', i64, kp, 0],
                            [
                                'let-mv',
                                [[old, i64], [ok, b1]],
                                [cas, i64, kp, 0, 0, -1],
                                [
                                    '$x11',
                                    ok,
                                    [store, i64, ['i64->ptr', ['+', ft, [shl, i, 4]]], 0, h],
                                    ['store-rel', i64, kp, 0, kind],
                                    [ret, i]
                                ]
                            ]
                        ]
                    ],
                    ['set!', i, ['+', i, 1]]
                ],
                [ret, -24]
            ]
        ],
        [
            routine,
            "rt_win_fd_kind",
            [[fd, i64]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            ['if', ['and', ['>=', fd, 0], ['<', fd, 3]], [ret, 1]],
            ['if', ['or', ['<', fd, 3], ['>=', fd, 4096]], [ret, 0]],
            [
                '$x9',
                [ft, ['load-acq', i64, ['i64->ptr', ['+', ['sym-addr', "rt_pal_futex_table"], 1568]], 0]],
                ['$x13', ft, [ret, 0]],
                [
                    '$x9',
                    [k, ['load-acq', i64, ['i64->ptr', ['+', ft, ['+', [shl, fd, 4], 8]]], 0]],
                    ['if', ['<', k, 0], [ret, 0], [ret, k]]
                ]
            ]
        ],
        [
            routine,
            "rt_win_fd_to_handle",
            [[fd, i64]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            ['$x14', ['==', fd, 0], ['call-ext-raw', "GetStdHandle", 0, -10]],
            ['$x14', ['==', fd, 1], ['call-ext-raw', "GetStdHandle", 0, -11]],
            ['$x14', ['==', fd, 2], ['call-ext-raw', "GetStdHandle", 0, -12]],
            ['$x13', [call, "rt_win_fd_kind", fd], [ret, -1]],
            [
                '$x9',
                [ft, ['load-acq', i64, ['i64->ptr', ['+', ['sym-addr', "rt_pal_futex_table"], 1568]], 0]],
                [ret, ['$x6', ['+', ft, [shl, fd, 4]], 0]]
            ]
        ],
        [
            routine,
            "rt_win_fd_release",
            [[fd, i64]],
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            ['if', ['or', ['<', fd, 3], ['>=', fd, 4096]], [ret]],
            [
                '$x9',
                [ft, ['load-acq', i64, ['i64->ptr', ['+', ['sym-addr', "rt_pal_futex_table"], 1568]], 0]],
                ['$x13', ft, [ret]],
                [store, i64, ['i64->ptr', ['+', ft, [shl, fd, 4]]], 0, 0],
                ['store-rel', i64, ['i64->ptr', ['+', ft, ['+', [shl, fd, 4], 8]]], 0, 0],
                [ret]
            ]
        ]
    ].

%% Open, close, read, write, and stat Win32 files and console handles.
% local
xa_air_rt_pal_win_fd_io() ->
    [
        [
            routine,
            "rt_pal_open",
            [['$x7', path, pal_flags, mode]],
            i64,
            [
                '$x9',
                [amode, ['and', pal_flags, 3], access, 2147483648, disp, 3, kind, 1],
                ['$x15', ['==', amode, 1], access, 1073741824],
                ['$x15', ['==', amode, 2], access, 3221225472],
                [
                    '$x9',
                    [creat, ['and', pal_flags, 4], trunc_f, ['and', pal_flags, 8]],
                    [
                        '$x12',
                        ['and', pal_flags, 16],
                        [
                            '$x13',
                            trunc_f,
                            ['set!', access, ['or', ['if', ['==', amode, 2], 2147483648, 0], 1048580]],
                            ['set!', kind, 3]
                        ]
                    ],
                    [
                        'if',
                        ['and', ['!=', creat, 0], ['!=', trunc_f, 0]],
                        ['set!', disp, 2],
                        ['$x12', creat, ['set!', disp, 4], ['$x12', trunc_f, ['set!', disp, 5]]]
                    ]
                ],
                [
                    '$x9',
                    [h, ['call-ext-raw', "CreateFileA", 0, path, access, 7, 0, disp, 128, 0]],
                    ['$x14', ['==', h, -1], [call, "rt_pal_neg_errno"]],
                    [
                        '$x9',
                        [fd, [call, "rt_win_fd_alloc", h, kind]],
                        ['if', ['<', fd, 0], ['call-ext-raw-void', "CloseHandle", 0, h]],
                        [ret, fd]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_pal_close",
            [[fd, i64]],
            i64,
            [
                'if',
                ['and', ['>=', fd, 0], ['<', fd, 3]],
                [
                    '$x9',
                    [h, [call, "rt_win_fd_to_handle", fd]],
                    [
                        '$x9',
                        [ok, [zext, i64, [trunc, i32, ['call-ext-raw', "CloseHandle", 0, h]]]],
                        ['$x14', ['==', ok, 0], [call, "rt_pal_neg_errno"]],
                        [ret, 0]
                    ]
                ]
            ],
            ['if', ['or', ['<', fd, 3], ['>=', fd, 4096]], [ret, -9]],
            [
                '$x9',
                [ft, ['load-acq', i64, ['i64->ptr', ['+', ['sym-addr', "rt_pal_futex_table"], 1568]], 0]],
                ['$x13', ft, [ret, -9]],
                [
                    'let*',
                    [[kp, ptr, ['i64->ptr', ['+', ft, ['+', [shl, fd, 4], 8]]]], [k, i64, ['load-acq', i64, kp, 0]]],
                    ['if', ['<=', k, 0], [ret, -9]],
                    ['let-mv', [[old, i64], [ok_cas, b1]], [cas, i64, kp, 0, k, -1], ['if', ['not', ok_cas], [ret, -9]]],
                    [
                        '$x9',
                        [h, ['$x6', ['+', ft, [shl, fd, 4]], 0], res, 0],
                        [
                            'if',
                            ['==', k, 2],
                            [
                                '$x9',
                                [rc, [sext, i64, [trunc, i32, ['call-ext-raw', "closesocket", 0, h]]]],
                                ['$x15', ['!=', rc, 0], res, [call, "rt_win_wsa_neg_errno"]]
                            ],
                            [
                                '$x9',
                                [ok, [zext, i64, [trunc, i32, ['call-ext-raw', "CloseHandle", 0, h]]]],
                                ['$x15', ['==', ok, 0], res, [call, "rt_pal_neg_errno"]]
                            ]
                        ],
                        ['call-void', "rt_win_fd_release", fd],
                        [ret, res]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_pal_read",
            [['$x7', fd, buf, n]],
            i64,
            ['if', ['<', n, 0], [ret, -22]],
            [
                '$x9',
                [k, [call, "rt_win_fd_kind", fd]],
                ['if', ['==', k, 0], [ret, -9]],
                ['$x14', ['==', k, 2], [call, "rt_pal_recvfrom", fd, buf, n, 0, 0, 0]],
                [
                    'let',
                    [[h, i64, [call, "rt_win_fd_to_handle", fd]], [nr, ptr, [alloca, 8]], [cnt, i64, n]],
                    ['$x15', ['>', cnt, 2147483647], cnt, 2147483647],
                    [store, i64, nr, 0, 0],
                    [
                        '$x9',
                        [ok, [zext, i64, [trunc, i32, ['call-ext-raw', "ReadFile", 0, h, buf, cnt, ['ptr->i64', nr], 0]]]],
                        [
                            '$x13',
                            ok,
                            [
                                '$x9',
                                [e, [zext, i64, [trunc, i32, ['call-ext-raw', "GetLastError", 0]]]],
                                ['if', ['==', e, 109], [ret, 0]],
                                [ret, ['-', 0, [call, "rt_pal_map_os_errno", e]]]
                            ]
                        ],
                        [ret, ['$x29', nr, 0]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_pal_write",
            [['$x7', fd, buf, n]],
            i64,
            ['if', ['<', n, 0], [ret, -22]],
            [
                '$x9',
                [k, [call, "rt_win_fd_kind", fd]],
                ['if', ['==', k, 0], [ret, -9]],
                ['$x14', ['==', k, 2], [call, "rt_pal_sendto", fd, buf, n, 0, 0, 0]],
                [
                    'let',
                    [[h, i64, [call, "rt_win_fd_to_handle", fd]], [nw, ptr, [alloca, 8]], [cnt, i64, n]],
                    [
                        'if',
                        ['==', k, 3],
                        [
                            '$x9',
                            [sk, [zext, i64, [trunc, i32, ['call-ext-raw', "SetFilePointerEx", 0, h, 0, 0, 2]]]],
                            ['$x14', ['==', sk, 0], [call, "rt_pal_neg_errno"]]
                        ]
                    ],
                    ['$x15', ['>', cnt, 2147483647], cnt, 2147483647],
                    [store, i64, nw, 0, 0],
                    [
                        '$x9',
                        [ok, [zext, i64, [trunc, i32, ['call-ext-raw', "WriteFile", 0, h, buf, cnt, ['ptr->i64', nw], 0]]]],
                        ['$x14', ['==', ok, 0], [call, "rt_pal_neg_errno"]],
                        [ret, ['$x29', nw, 0]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_pal_stat",
            [['$x7', path, nofollow, out_i]],
            i64,
            [
                'let',
                [[fad, ptr, [alloca, 40]]],
                [
                    '$x9',
                    [
                        ok,
                        [zext, i64, [trunc, i32, ['call-ext-raw', "GetFileAttributesExA", 0, path, 0, ['ptr->i64', fad]]]]
                    ],
                    ['$x14', ['==', ok, 0], [call, "rt_pal_neg_errno"]],
                    [
                        'let*',
                        [
                            [
                                '$x2',
                                attrs,
                                ['$x29', fad, 0],
                                sz_hi,
                                ['$x29', fad, 28],
                                sz_lo,
                                ['$x29', fad, 32],
                                sz,
                                ['$x28', sz_hi, 32, sz_lo],
                                ft_lo,
                                ['$x29', fad, 20],
                                ft_hi,
                                ['$x29', fad, 24],
                                ft,
                                ['$x28', ft_hi, 32, ft_lo],
                                unix_100ns,
                                ['-', ft, 116444736000000000],
                                mtime_ns,
                                ['*', unix_100ns, 100],
                                mode,
                                ['$x12', ['and', attrs, 16], 16877, 33188]
                            ],
                            [op, ptr, ['i64->ptr', out_i]]
                        ],
                        ['$x3', op, 0, sz, 8, mode, 16, mtime_ns],
                        [ret, 0]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_pal_fstat",
            [['$x7', fd, out_i]],
            i64,
            ['$x13', [call, "rt_win_fd_kind", fd], [ret, -9]],
            [
                'let',
                [[h, i64, [call, "rt_win_fd_to_handle", fd]], [szp, ptr, [alloca, 8]]],
                [store, i64, szp, 0, 0],
                [
                    '$x9',
                    [ok, [zext, i64, [trunc, i32, ['call-ext-raw', "GetFileSizeEx", 0, h, ['ptr->i64', szp]]]]],
                    ['$x14', ['==', ok, 0], [call, "rt_pal_neg_errno"]],
                    [
                        'let',
                        [[op, ptr, ['i64->ptr', out_i]]],
                        ['$x3', op, 0, [load, i64, szp, 0], 8, 33188, 16, 0],
                        [ret, 0]
                    ]
                ]
            ]
        ]
    ].

%% Wrap Windows path operations and descriptor flags; stub unsupported calls.
% local
xa_air_rt_pal_win_paths_and_flags() ->
    [
        [
            routine,
            "rt_pal_mkdir",
            [['$x7', path, mode]],
            i64,
            [
                '$x9',
                [ok, [zext, i64, [trunc, i32, ['call-ext-raw', "CreateDirectoryA", 0, path, 0]]]],
                ['if', ['==', ok, 0], [ret, [call, "rt_pal_neg_errno"]], [ret, 0]]
            ]
        ],
        [
            routine,
            "rt_pal_unlink",
            [[path, i64]],
            i64,
            [
                '$x9',
                [ok, [zext, i64, [trunc, i32, ['call-ext-raw', "DeleteFileA", 0, path]]]],
                ['if', ['==', ok, 0], [ret, [call, "rt_pal_neg_errno"]], [ret, 0]]
            ]
        ],
        [
            routine,
            "rt_pal_rename",
            [['$x7', src, dst]],
            i64,
            [
                '$x9',
                [ok, [zext, i64, [trunc, i32, ['call-ext-raw', "MoveFileExA", 0, src, dst, 1]]]],
                ['if', ['==', ok, 0], [ret, [call, "rt_pal_neg_errno"]], [ret, 0]]
            ]
        ],
        [
            routine,
            "rt_pal_getcwd",
            [['$x7', buf, buflen]],
            i64,
            [
                '$x9',
                [n, [zext, i64, [trunc, i32, ['call-ext-raw', "GetCurrentDirectoryA", 0, buflen, buf]]]],
                ['$x14', ['==', n, 0], [call, "rt_pal_neg_errno"]],
                ['if', ['>=', n, buflen], [ret, -34]],
                [ret, ['+', n, 1]]
            ]
        ],
        [
            routine,
            "rt_pal_self_exe",
            [['$x7', buf, buflen]],
            i64,
            [
                '$x9',
                [n, [zext, i64, [trunc, i32, ['call-ext-raw', "GetModuleFileNameA", 0, 0, buf, buflen]]]],
                ['$x14', ['==', n, 0], [call, "rt_pal_neg_errno"]],
                ['if', ['>=', n, buflen], [ret, -34]],
                [ret, n]
            ]
        ],
        [routine, "rt_pal_readlink", [['$x7', path, buf, buflen]], i64, [ret, -38]],
        [routine, "rt_pal_chmod", [['$x7', path, mode]], i64, [ret, -38]],
        [routine, "rt_pal_fcntl_cloexec", [[fd, i64]], i64, [ret, 0]],
        [routine, "rt_pal_pipe", [[fds_ptr, i64]], i64, [ret, -38]],
        [
            routine,
            "rt_pal_posix_spawn",
            [['$x7', pid_out, path, file_actions, attrp, argv, envp]],
            i64,
            [ret, -38]
        ],
        [
            routine,
            "rt_pal_fcntl_nonblock",
            [['$x7', fd, on]],
            i64,
            ['if', ['!=', [call, "rt_win_fd_kind", fd], 2], [ret, -38]],
            [
                'let',
                [[argp, ptr, [alloca, 8]]],
                [store, i64, argp, 0, ['if', ['!=', on, 0], 1, 0]],
                [
                    '$x9',
                    [
                        rc,
                        [
                            sext,
                            i64,
                            [
                                trunc,
                                i32,
                                [
                                    'call-ext-raw',
                                    "ioctlsocket",
                                    0,
                                    [call, "rt_win_fd_to_handle", fd],
                                    2147772030,
                                    ['ptr->i64', argp]
                                ]
                            ]
                        ]
                    ],
                    ['if', ['!=', rc, 0], [ret, [call, "rt_win_wsa_neg_errno"]], [ret, 0]]
                ]
            ]
        ]
    ].

%% Provide clocks, RNG, process operations, and thread stack bounds.
% local
xa_air_rt_pal_win_process_and_threads() ->
    [
        [
            routine,
            "rt_pal_clock_ns",
            nil,
            i64,
            [
                'let*',
                [
                    [fp, ptr, ['i64->ptr', ['+', ['sym-addr', "rt_pal_futex_table"], 1032]]],
                    [freq, i64, [load, i64, fp, 0]]
                ],
                [
                    '$x13',
                    freq,
                    [
                        'let',
                        [[fbuf, ptr, [alloca, 8]]],
                        ['call-ext-raw-void', "QueryPerformanceFrequency", 0, ['ptr->i64', fbuf]],
                        ['set!', freq, [load, i64, fbuf, 0]],
                        ['$x15', ['<=', freq, 0], freq, 10000000],
                        [store, i64, fp, 0, freq]
                    ]
                ],
                [
                    'let',
                    [[cbuf, ptr, [alloca, 8]]],
                    ['call-ext-raw-void', "QueryPerformanceCounter", 0, ['ptr->i64', cbuf]],
                    [
                        '$x8',
                        [cnt, [load, i64, cbuf, 0], sec, [sdiv, cnt, freq], 'rem', [srem, cnt, freq]],
                        [ret, ['+', ['*', sec, 1000000000], [sdiv, ['*', 'rem', 1000000000], freq]]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_pal_nanosleep",
            [[ns, i64]],
            i64,
            ['$x11', ['<=', ns, 0], ['call-ext-raw-void', "Sleep", 0, 0], [ret, 0]],
            [
                '$x9',
                [ms, [sdiv, ns, 1000000]],
                ['$x15', ['==', ms, 0], ms, 1],
                [
                    while,
                    ['>', ms, 0],
                    [
                        '$x9',
                        [chunk, ['if', ['>', ms, 2147483647], 2147483647, ms]],
                        ['call-ext-raw-void', "Sleep", 0, chunk],
                        ['$x24', ms, chunk]
                    ]
                ],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_pal_getrandom",
            [['$x7', buf, n]],
            i64,
            ['if', ['<', n, 0], [ret, -22]],
            [
                'let',
                [[off, i64, 0]],
                [
                    while,
                    ['<', off, n],
                    [
                        '$x8',
                        [
                            'rem',
                            ['-', n, off],
                            chunk,
                            ['if', ['>', 'rem', 2147483647], 2147483647, 'rem'],
                            st,
                            [zext, i64, [trunc, i32, ['call-ext-raw', "BCryptGenRandom", 0, 0, ['+', buf, off], chunk, 2]]]
                        ],
                        ['if', ['!=', st, 0], [ret, -5]],
                        ['set!', off, ['+', off, chunk]]
                    ]
                ],
                [ret, n]
            ]
        ],
        [
            routine,
            "rt_pal_exit",
            [[code, i64]],
            '->',
            nil,
            [attrs, noguard],
            ['call-ext-raw-void', "ExitProcess", 0, code],
            [ret]
        ],
        [
            routine,
            "rt_pal_tid",
            nil,
            i64,
            [ret, [zext, i64, [trunc, i32, ['call-ext-raw', "GetCurrentThreadId", 0]]]]
        ],
        [
            routine,
            "rt_pal_sched_yield",
            nil,
            '->',
            nil,
            [attrs, noguard],
            ['call-ext-raw-void', "SwitchToThread", 0],
            [ret]
        ],
        [
            routine,
            "rt_pal_stack_limit",
            nil,
            i64,
            [
                'let',
                [[lo, ptr, [alloca, 8]], [hi, ptr, [alloca, 8]]],
                [store, i64, lo, 0, 0],
                [store, i64, hi, 0, 0],
                ['call-ext-raw-void', "GetCurrentThreadStackLimits", 0, ['ptr->i64', lo], ['ptr->i64', hi]],
                [
                    '$x9',
                    [v, [load, i64, lo, 0], h, [load, i64, hi, 0]],
                    [
                        'if',
                        ['and', ['!=', v, 0], ['u>', h, v]],
                        [
                            '$x9',
                            [sz, ['-', h, v]],
                            ['$x14', ['u>=', sz, 131072], ['+', v, 65536]],
                            ['$x14', ['u>=', sz, 16384], ['+', v, [shr, sz, 1]]]
                        ]
                    ],
                    [ret, ['-', ['fp-get'], 524288]]
                ]
            ]
        ],
        [
            routine,
            "rt_pal_stack_limit_raw",
            nil,
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                'let',
                [[fp, i64, ['fp-get']], [lo, ptr, [alloca, 8]], [hi, ptr, [alloca, 8]]],
                [store, i64, lo, 0, 0],
                [store, i64, hi, 0, 0],
                ['call-ext-raw-void', "GetCurrentThreadStackLimits", 0, ['ptr->i64', lo], ['ptr->i64', hi]],
                [
                    '$x9',
                    [v, [load, i64, lo, 0], h, [load, i64, hi, 0]],
                    [
                        'if',
                        ['and', ['!=', v, 0], ['u>', h, v]],
                        [
                            '$x9',
                            [sz, ['-', h, v]],
                            [
                                '$x11',
                                ['and', ['u>', fp, v], ['u<', fp, h]],
                                ['$x14', ['u>=', sz, 131072], ['+', v, 65536]],
                                ['$x14', ['u>=', sz, 16384], ['+', v, [shr, sz, 1]]]
                            ]
                        ]
                    ],
                    [ret, -1]
                ]
            ]
        ],
        [routine, "rt_pal_spawn_thread", [['$x7', entry, arg, sbase, ssz, tc, counted]], i64, [ret, -38]],
        [
            routine,
            "rt_pal_thread_handle",
            nil,
            i64,
            [ret, [zext, i64, [trunc, i32, ['call-ext-raw', "GetCurrentThreadId", 0]]]]
        ]
    ].

%% Provide Win32 futex waits and wakes using SRW locks and condition variables.
% local
xa_air_rt_pal_win_futex() ->
    [
        [routine, "rt_pal_futex_table_init", nil, '->', [i64], [attrs, noguard, 'no-tc'], [ret, 0]],
        [routine, "rt_pal_futex_table_destroy", nil, '->', nil, [attrs, noguard, 'no-tc'], [ret]],
        [
            routine,
            "rt_pal_futex_wait",
            [['$x7', addr, expected, timeout_ns]],
            i64,
            ['if', ['<', timeout_ns, -1], [ret, -22]],
            [
                'let*',
                [
                    [
                        '$x2',
                        tbl,
                        ['sym-addr', "rt_pal_futex_table"],
                        b,
                        ['and', ['xor', [shr, addr, 3], [shr, addr, 11]], 63],
                        srw,
                        ['+', tbl, ['*', b, 8]],
                        cv,
                        ['$x40', tbl, 512, ['*', b, 8]]
                    ],
                    [wc, ptr, ['i64->ptr', ['$x40', tbl, 2048, ['*', b, 8]]]]
                ],
                ['call-ext-raw-void', "AcquireSRWLockExclusive", 0, srw],
                [
                    '$x9',
                    [cur, [zext, i64, ['load-acq', i32, ['i64->ptr', addr], 0]]],
                    [
                        '$x11',
                        ['!=', cur, ['and', expected, 4294967295]],
                        ['call-ext-raw-void', "ReleaseSRWLockExclusive", 0, srw],
                        [ret, -11]
                    ]
                ],
                ['$x13', timeout_ns, [progn, ['call-ext-raw-void', "ReleaseSRWLockExclusive", 0, srw], [ret, -110]]],
                [
                    '$x9',
                    [tms, 4294967295],
                    [
                        'if',
                        ['>', timeout_ns, 0],
                        [
                            'if',
                            ['>', timeout_ns, 4294967294000000],
                            ['$x10', tms, 4294967294, tms, [sdiv, ['+', timeout_ns, 999999], 1000000]]
                        ]
                    ],
                    [store, i64, wc, 0, ['+', [load, i64, wc, 0], 1]],
                    [
                        '$x9',
                        [ok, [zext, i64, [trunc, i32, ['call-ext-raw', "SleepConditionVariableSRW", 0, cv, srw, tms, 0]]]],
                        [
                            '$x13',
                            ok,
                            [
                                '$x9',
                                [e, [zext, i64, [trunc, i32, ['call-ext-raw', "GetLastError", 0]]]],
                                [store, i64, wc, 0, ['-', [load, i64, wc, 0], 1]],
                                ['call-ext-raw-void', "ReleaseSRWLockExclusive", 0, srw],
                                ['$x14', ['==', e, 1460], -110],
                                [ret, ['-', 0, [call, "rt_pal_map_os_errno", e]]]
                            ]
                        ],
                        [store, i64, wc, 0, ['-', [load, i64, wc, 0], 1]],
                        ['call-ext-raw-void', "ReleaseSRWLockExclusive", 0, srw],
                        [ret, 0]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_pal_futex_wake",
            [['$x7', addr, count]],
            i64,
            ['if', ['<=', count, 0], [ret, 0]],
            [
                'let*',
                [
                    [
                        '$x2',
                        tbl,
                        ['sym-addr', "rt_pal_futex_table"],
                        b,
                        ['and', ['xor', [shr, addr, 3], [shr, addr, 11]], 63],
                        srw,
                        ['+', tbl, ['*', b, 8]],
                        cv,
                        ['$x40', tbl, 512, ['*', b, 8]]
                    ],
                    [wc, ptr, ['i64->ptr', ['$x40', tbl, 2048, ['*', b, 8]]]]
                ],
                ['call-ext-raw-void', "AcquireSRWLockExclusive", 0, srw],
                [
                    '$x9',
                    [w, [load, i64, wc, 0]],
                    ['if', ['>', w, 0], ['call-ext-raw-void', "WakeAllConditionVariable", 0, cv]],
                    ['call-ext-raw-void', "ReleaseSRWLockExclusive", 0, srw],
                    ['if', ['<', w, count], [ret, w], [ret, count]]
                ]
            ]
        ]
    ].

%% Initialize Winsock and translate PAL socket handles, addresses, and flags.
% local
xa_air_rt_pal_win_socket_helpers() ->
    [
        [
            routine,
            "rt_win_wsa_ensure",
            nil,
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [[tbl, i64, ['sym-addr', "rt_pal_futex_table"]], [sp, ptr, ['i64->ptr', ['+', tbl, 1040]]]],
                [
                    'if',
                    ['==', ['load-acq', i64, sp, 0], 0],
                    [
                        'let*',
                        [
                            [wsa, ptr, [alloca, 408]],
                            [rc, i64, [sext, i64, [trunc, i32, ['call-ext-raw', "WSAStartup", 0, 514, ['ptr->i64', wsa]]]]]
                        ],
                        ['if', ['==', rc, 0], ['store-rel', i64, sp, 0, 1]]
                    ]
                ]
            ],
            [ret]
        ],
        [
            routine,
            "rt_win_wsa_neg_errno",
            nil,
            i64,
            [
                '$x9',
                [e, [zext, i64, [trunc, i32, ['call-ext-raw', "WSAGetLastError", 0]]]],
                [ret, ['-', 0, [call, "rt_pal_map_os_errno", e]]]
            ]
        ],
        [
            routine,
            "rt_win_sock_of",
            [[fd, i64]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            ['if', ['!=', [call, "rt_win_fd_kind", fd], 2], [ret, -1]],
            [ret, [call, "rt_win_fd_to_handle", fd]]
        ],
        [
            routine,
            "rt_win_sa_in",
            [['$x7', addr, len, tmp]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            ['$x14', ['or', ['==', addr, 0], ['<', len, 2], ['>', len, 128]], addr],
            [memcpy, ['i64->ptr', tmp], ['i64->ptr', addr], len],
            [
                'if',
                ['==', [zext, i64, [load, i16, ['i64->ptr', tmp], 0]], 10],
                [store, i16, ['i64->ptr', tmp], 0, [trunc, i16, 23]]
            ],
            [ret, tmp]
        ],
        [
            routine,
            "rt_win_sa_out",
            [[addr, i64]],
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            [
                'if',
                ['!=', addr, 0],
                [
                    'if',
                    ['==', [zext, i64, [load, i16, ['i64->ptr', addr], 0]], 23],
                    [store, i16, ['i64->ptr', addr], 0, [trunc, i16, 10]]
                ]
            ],
            [ret]
        ],
        [
            routine,
            "rt_win_msg_flags",
            [[fl, i64]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            ['$x9', [w, ['and', fl, 3]], ['$x12', ['and', fl, 256], ['set!', w, ['or', w, 8]]], [ret, w]]
        ],
        [
            routine,
            "rt_win_sock_ready",
            [['$x7', s, want]],
            i64,
            [
                'let',
                [[p, ptr, [alloca, 16]]],
                [store, i64, p, 0, s],
                [store, i16, p, 8, [trunc, i16, want]],
                [store, i16, p, 10, [trunc, i16, 0]],
                [
                    '$x9',
                    [rc, [sext, i64, [trunc, i32, ['call-ext-raw', "WSAPoll", 0, ['ptr->i64', p], 1, 0]]]],
                    ['if', ['>', rc, 0], [ret, 1], [ret, 0]]
                ]
            ]
        ],
        [
            routine,
            "rt_win_sock_flags",
            [['$x7', s, fl]],
            '->',
            nil,
            [attrs, noguard],
            [
                'if',
                ['!=', ['and', fl, 2048], 0],
                [
                    'let',
                    [[argp, ptr, [alloca, 8]]],
                    [store, i64, argp, 0, 1],
                    ['call-ext-raw-void', "ioctlsocket", 0, s, 2147772030, ['ptr->i64', argp]]
                ]
            ],
            [ret]
        ]
    ].

%% Provide Winsock connection setup and datagram I/O.
% local
xa_air_rt_pal_win_socket_io() ->
    [
        [
            routine,
            "rt_pal_socket",
            [['$x7', domain, stype, proto]],
            i64,
            ['call-void', "rt_win_wsa_ensure"],
            [
                '$x8',
                [
                    wd,
                    ['if', ['==', domain, 10], 23, domain],
                    s,
                    ['call-ext-raw', "socket", 0, wd, ['and', stype, 15], proto]
                ],
                ['$x14', ['==', s, -1], [call, "rt_win_wsa_neg_errno"]],
                ['call-void', "rt_win_sock_flags", s, stype],
                [
                    '$x9',
                    [fd, [call, "rt_win_fd_alloc", s, 2]],
                    ['if', ['<', fd, 0], ['call-ext-raw-void', "closesocket", 0, s]],
                    [ret, fd]
                ]
            ]
        ],
        [
            routine,
            "rt_pal_bind",
            [['$x7', fd, addr, addrlen]],
            i64,
            [
                'let',
                [[s, i64, [call, "rt_win_sock_of", fd]], [tmp, ptr, [alloca, 128]]],
                ['$x14', ['==', s, -1], -88],
                [
                    '$x9',
                    [
                        rc,
                        [
                            sext,
                            i64,
                            [
                                trunc,
                                i32,
                                ['call-ext-raw', "bind", 0, s, [call, "rt_win_sa_in", addr, addrlen, ['ptr->i64', tmp]], addrlen]
                            ]
                        ]
                    ],
                    ['if', ['<', rc, 0], [ret, [call, "rt_win_wsa_neg_errno"]], [ret, 0]]
                ]
            ]
        ],
        [
            routine,
            "rt_pal_listen",
            [['$x7', fd, backlog]],
            i64,
            [
                '$x9',
                [s, [call, "rt_win_sock_of", fd]],
                ['$x14', ['==', s, -1], -88],
                [
                    '$x9',
                    [rc, [sext, i64, [trunc, i32, ['call-ext-raw', "listen", 0, s, backlog]]]],
                    ['if', ['<', rc, 0], [ret, [call, "rt_win_wsa_neg_errno"]], [ret, 0]]
                ]
            ]
        ],
        [
            routine,
            "rt_pal_accept",
            [['$x7', fd, addr, addrlen_ptr, flags]],
            i64,
            [
                '$x9',
                [ls, [call, "rt_win_sock_of", fd]],
                ['$x14', ['==', ls, -1], -88],
                [
                    '$x9',
                    [s, ['call-ext-raw', "accept", 0, ls, addr, addrlen_ptr]],
                    ['$x14', ['==', s, -1], [call, "rt_win_wsa_neg_errno"]],
                    ['call-void', "rt_win_sa_out", addr],
                    ['call-void', "rt_win_sock_flags", s, flags],
                    [
                        '$x9',
                        [nfd, [call, "rt_win_fd_alloc", s, 2]],
                        ['if', ['<', nfd, 0], ['call-ext-raw-void', "closesocket", 0, s]],
                        [ret, nfd]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_pal_connect",
            [['$x7', fd, addr, addrlen]],
            i64,
            [
                'let',
                [[s, i64, [call, "rt_win_sock_of", fd]], [tmp, ptr, [alloca, 128]]],
                ['$x14', ['==', s, -1], -88],
                [
                    '$x9',
                    [
                        rc,
                        [
                            sext,
                            i64,
                            [
                                trunc,
                                i32,
                                ['call-ext-raw', "connect", 0, s, [call, "rt_win_sa_in", addr, addrlen, ['ptr->i64', tmp]], addrlen]
                            ]
                        ]
                    ],
                    ['if', ['<', rc, 0], [ret, [call, "rt_win_wsa_neg_errno"]], [ret, 0]]
                ]
            ]
        ],
        [
            routine,
            "rt_pal_sendto",
            [['$x7', fd, buf, n, flags, addr, addrlen]],
            i64,
            ['if', ['<', n, 0], [ret, -22]],
            [
                'let',
                [[s, i64, [call, "rt_win_sock_of", fd]], [tmp, ptr, [alloca, 128]], [cnt, i64, n]],
                ['$x14', ['==', s, -1], -88],
                ['$x15', ['>', cnt, 2147483647], cnt, 2147483647],
                ['$x12', ['and', flags, 64], ['$x13', [call, "rt_win_sock_ready", s, 16], [ret, -11]]],
                [
                    '$x9',
                    [
                        rc,
                        [
                            sext,
                            i64,
                            [
                                trunc,
                                i32,
                                [
                                    'call-ext-raw',
                                    "sendto",
                                    0,
                                    s,
                                    buf,
                                    cnt,
                                    [call, "rt_win_msg_flags", flags],
                                    [call, "rt_win_sa_in", addr, addrlen, ['ptr->i64', tmp]],
                                    addrlen
                                ]
                            ]
                        ]
                    ],
                    ['if', ['<', rc, 0], [ret, [call, "rt_win_wsa_neg_errno"]], [ret, rc]]
                ]
            ]
        ],
        [
            routine,
            "rt_pal_recvfrom",
            [['$x7', fd, buf, n, flags, addr, addrlen_ptr]],
            i64,
            ['if', ['<', n, 0], [ret, -22]],
            [
                '$x9',
                [s, [call, "rt_win_sock_of", fd], cnt, n],
                ['$x14', ['==', s, -1], -88],
                ['$x15', ['>', cnt, 2147483647], cnt, 2147483647],
                ['$x12', ['and', flags, 64], ['$x13', [call, "rt_win_sock_ready", s, 256], [ret, -11]]],
                [
                    '$x9',
                    [
                        rc,
                        [
                            sext,
                            i64,
                            [
                                trunc,
                                i32,
                                ['call-ext-raw', "recvfrom", 0, s, buf, cnt, [call, "rt_win_msg_flags", flags], addr, addrlen_ptr]
                            ]
                        ]
                    ],
                    ['$x14', ['<', rc, 0], [call, "rt_win_wsa_neg_errno"]],
                    ['call-void', "rt_win_sa_out", addr],
                    [ret, rc]
                ]
            ]
        ]
    ].

%% Translate socket options and provide option access and shutdown.
% local
xa_air_rt_pal_win_socket_options() ->
    [
        [
            routine,
            "rt_win_sol_opt",
            [[opt, i64]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            ['if', ['==', opt, 2], [ret, 4]],
            ['if', ['==', opt, 3], [ret, 4104]],
            ['if', ['==', opt, 4], [ret, 4103]],
            ['if', ['==', opt, 6], [ret, 32]],
            ['if', ['==', opt, 7], [ret, 4097]],
            ['if', ['==', opt, 8], [ret, 4098]],
            ['if', ['==', opt, 9], [ret, 8]],
            ['if', ['==', opt, 13], [ret, 128]],
            ['if', ['==', opt, 20], [ret, 4102]],
            ['if', ['==', opt, 21], [ret, 4101]],
            [ret, -1]
        ],
        [
            routine,
            "rt_pal_setsockopt",
            [['$x7', fd, level, optname, optval, optlen]],
            i64,
            [
                'let',
                [
                    ['$x2', s, [call, "rt_win_sock_of", fd], wl, level, wo, optname, vp, optval, vl, optlen],
                    [tmp, ptr, [alloca, 16]]
                ],
                ['$x14', ['==', s, -1], -88],
                [
                    '$x11',
                    ['==', level, 1],
                    ['$x10', wl, 65535, wo, [call, "rt_win_sol_opt", optname]],
                    ['if', ['<', wo, 0], [ret, -92]],
                    [
                        'if',
                        ['and', ['or', ['==', optname, 20], ['==', optname, 21]], ['>=', optlen, 16]],
                        [
                            'let*',
                            [
                                [tv, ptr, ['i64->ptr', optval]],
                                [ms, i64, ['$x22', [load, i64, tv, 0], 1000, [sdiv, [load, i64, tv, 8], 1000]]]
                            ],
                            ['$x15', ['and', ['==', ms, 0], ['>', [load, i64, tv, 8], 0]], ms, 1],
                            [store, i32, tmp, 0, [trunc, i32, ms]],
                            ['$x10', vp, ['ptr->i64', tmp], vl, 4]
                        ]
                    ],
                    [
                        'if',
                        ['and', ['==', optname, 13], ['>=', optlen, 8]],
                        [
                            'let',
                            [[lp, ptr, ['i64->ptr', optval]]],
                            [store, i16, tmp, 0, [trunc, i16, [load, i32, lp, 0]]],
                            [store, i16, tmp, 2, [trunc, i16, [load, i32, lp, 4]]],
                            ['$x10', vp, ['ptr->i64', tmp], vl, 4]
                        ]
                    ]
                ],
                ['$x15', ['and', ['==', level, 41], ['==', optname, 26]], wo, 27],
                [
                    '$x9',
                    [rc, [sext, i64, [trunc, i32, ['call-ext-raw', "setsockopt", 0, s, wl, wo, vp, vl]]]],
                    ['if', ['<', rc, 0], [ret, [call, "rt_win_wsa_neg_errno"]], [ret, 0]]
                ]
            ]
        ],
        [
            routine,
            "rt_pal_getsockopt",
            [['$x7', fd, level, optname, optval, optlen_ptr]],
            i64,
            [
                '$x9',
                [s, [call, "rt_win_sock_of", fd], wl, level, wo, optname],
                ['$x14', ['==', s, -1], -88],
                [
                    '$x11',
                    ['==', level, 1],
                    ['$x10', wl, 65535, wo, [call, "rt_win_sol_opt", optname]],
                    ['if', ['<', wo, 0], [ret, -92]]
                ],
                ['$x15', ['and', ['==', level, 41], ['==', optname, 26]], wo, 27],
                [
                    '$x9',
                    [rc, [sext, i64, [trunc, i32, ['call-ext-raw', "getsockopt", 0, s, wl, wo, optval, optlen_ptr]]]],
                    ['$x14', ['<', rc, 0], [call, "rt_win_wsa_neg_errno"]],
                    [
                        'if',
                        ['and', ['==', level, 1], ['==', optname, 4]],
                        [
                            '$x9',
                            [ev, ['$x29', ['i64->ptr', optval], 0]],
                            [store, i32, ['i64->ptr', optval], 0, [trunc, i32, [call, "rt_pal_map_os_errno", ev]]]
                        ]
                    ],
                    [ret, 0]
                ]
            ]
        ],
        [
            routine,
            "rt_pal_getsockname",
            [['$x7', fd, addr, addrlen_ptr]],
            i64,
            [
                '$x9',
                [s, [call, "rt_win_sock_of", fd]],
                ['$x14', ['==', s, -1], -88],
                [
                    '$x9',
                    [rc, [sext, i64, [trunc, i32, ['call-ext-raw', "getsockname", 0, s, addr, addrlen_ptr]]]],
                    ['$x14', ['<', rc, 0], [call, "rt_win_wsa_neg_errno"]],
                    ['call-void', "rt_win_sa_out", addr],
                    [ret, 0]
                ]
            ]
        ],
        [
            routine,
            "rt_pal_getpeername",
            [['$x7', fd, addr, addrlen_ptr]],
            i64,
            [
                '$x9',
                [s, [call, "rt_win_sock_of", fd]],
                ['$x14', ['==', s, -1], -88],
                [
                    '$x9',
                    [rc, [sext, i64, [trunc, i32, ['call-ext-raw', "getpeername", 0, s, addr, addrlen_ptr]]]],
                    ['$x14', ['<', rc, 0], [call, "rt_win_wsa_neg_errno"]],
                    ['call-void', "rt_win_sa_out", addr],
                    [ret, 0]
                ]
            ]
        ],
        [
            routine,
            "rt_pal_shutdown",
            [['$x7', fd, how]],
            i64,
            [
                '$x9',
                [s, [call, "rt_win_sock_of", fd]],
                ['$x14', ['==', s, -1], -88],
                [
                    '$x9',
                    [rc, [sext, i64, [trunc, i32, ['call-ext-raw', "shutdown", 0, s, how]]]],
                    ['if', ['<', rc, 0], [ret, [call, "rt_win_wsa_neg_errno"]], [ret, 0]]
                ]
            ]
        ]
    ].

%% Translate poll event masks and poll Win32 sockets.
% local
xa_air_rt_pal_win_poll() ->
    [
        [
            routine,
            "rt_win_poll_rev",
            [[w, i64]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                'let',
                [[r, i64, 0]],
                ['$x12', ['and', w, 768], ['set!', r, ['or', r, 1]]],
                ['$x12', ['and', w, 1024], ['set!', r, ['or', r, 2]]],
                ['$x12', ['and', w, 48], ['set!', r, ['or', r, 4]]],
                ['$x12', ['and', w, 1], ['set!', r, ['or', r, 8]]],
                ['$x12', ['and', w, 2], ['set!', r, ['or', r, 16]]],
                ['$x12', ['and', w, 4], ['set!', r, ['or', r, 32]]],
                [ret, r]
            ]
        ],
        [
            routine,
            "rt_pal_poll",
            [['$x7', fds, nfds, timeout_ms]],
            i64,
            ['if', ['or', ['<', nfds, 0], ['>', nfds, 64]], [ret, -22]],
            [
                'let',
                [[wp, ptr, [alloca, 1024]], ['$x2', i, 0, nsock, 0, nready, 0]],
                [
                    while,
                    ['<', i, nfds],
                    [
                        'let*',
                        [
                            [lp, ptr, ['i64->ptr', ['+', fds, ['*', i, 8]]]],
                            ['$x2', fd, [sext, i64, [load, i32, lp, 0]], ev, [zext, i64, [load, i16, lp, 4]]],
                            [wq, ptr, ['i64->ptr', ['+', ['ptr->i64', wp], ['*', i, 16]]]]
                        ],
                        [store, i16, lp, 6, [trunc, i16, 0]],
                        [store, i64, wq, 0, -1],
                        [store, i16, wq, 8, [trunc, i16, 0]],
                        [store, i16, wq, 10, [trunc, i16, 0]],
                        [
                            'if',
                            ['>=', fd, 0],
                            [
                                '$x9',
                                [k, [call, "rt_win_fd_kind", fd]],
                                [
                                    'if',
                                    ['==', k, 2],
                                    [
                                        '$x9',
                                        [wev, 0],
                                        ['$x12', ['and', ev, 1], ['set!', wev, ['or', wev, 256]]],
                                        ['$x12', ['and', ev, 4], ['set!', wev, ['or', wev, 16]]],
                                        [store, i64, wq, 0, [call, "rt_win_fd_to_handle", fd]],
                                        [store, i16, wq, 8, [trunc, i16, wev]],
                                        ['$x23', nsock, 1]
                                    ],
                                    [
                                        '$x13',
                                        k,
                                        [progn, [store, i16, lp, 6, [trunc, i16, 32]], ['$x23', nready, 1]],
                                        [
                                            '$x9',
                                            [rv, ['and', ev, 5]],
                                            ['$x12', rv, [progn, [store, i16, lp, 6, [trunc, i16, rv]], ['$x23', nready, 1]]]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    ['set!', i, ['+', i, 1]]
                ],
                [
                    '$x13',
                    nsock,
                    [
                        progn,
                        [
                            '$x13',
                            nready,
                            [
                                'if',
                                ['>', timeout_ms, 0],
                                ['call-ext-raw-void', "Sleep", 0, timeout_ms],
                                ['if', ['<', timeout_ms, 0], ['call-ext-raw-void', "Sleep", 0, 4294967295]]
                            ]
                        ],
                        [ret, nready]
                    ]
                ],
                [
                    '$x9',
                    [
                        rc,
                        [
                            sext,
                            i64,
                            [
                                trunc,
                                i32,
                                ['call-ext-raw', "WSAPoll", 0, ['ptr->i64', wp], nfds, ['if', ['>', nready, 0], 0, timeout_ms]]
                            ]
                        ]
                    ],
                    ['$x14', ['<', rc, 0], [call, "rt_win_wsa_neg_errno"]],
                    ['set!', i, 0],
                    [
                        while,
                        ['<', i, nfds],
                        [
                            'let',
                            [[wq, ptr, ['i64->ptr', ['+', ['ptr->i64', wp], ['*', i, 16]]]]],
                            [
                                'if',
                                ['!=', [load, i64, wq, 0], -1],
                                [
                                    '$x9',
                                    [lr, [call, "rt_win_poll_rev", [zext, i64, [load, i16, wq, 10]]]],
                                    [
                                        '$x12',
                                        lr,
                                        [
                                            progn,
                                            [store, i16, ['i64->ptr', ['+', fds, ['*', i, 8]]], 6, [trunc, i16, lr]],
                                            ['$x23', nready, 1]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        ['set!', i, ['+', i, 1]]
                    ],
                    [ret, nready]
                ]
            ]
        ]
    ].

%% Bridge the legacy Linux syscall surface or report unsupported calls.
% local
xa_air_rt_pal_win_compat() ->
    [
        [
            routine,
            "rt_pal_sys_mmap",
            [['$x7', addr, sz, prot, flags, fd, off]],
            i64,
            ['$x14', ['!=', ['and', flags, 32], 0], [call, "rt_pal_mmap_anon", sz]],
            [ret, -38]
        ],
        [
            routine,
            "rt_pal_sys_openat",
            [['$x7', dirfd, path, lfl, mode]],
            i64,
            [
                '$x9',
                [pf, ['and', lfl, 3]],
                ['$x15', ['!=', ['and', lfl, 64], 0], pf, ['or', pf, 4]],
                ['$x15', ['!=', ['and', lfl, 512], 0], pf, ['or', pf, 8]],
                ['$x15', ['!=', ['and', lfl, 1024], 0], pf, ['or', pf, 16]],
                [ret, [call, "rt_pal_open", path, pf, mode]]
            ]
        ],
        [
            routine,
            "rt_pal_sys_getrandom",
            [['$x7', buf, n, flags]],
            i64,
            [ret, [call, "rt_pal_getrandom", buf, n]]
        ],
        [
            routine,
            "rt_win_ft_sum_ns",
            [['$x7', kp, up]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [ret, ['*', ['+', ['$x6', kp, 0], ['$x6', up, 0]], 100]]
        ],
        [
            routine,
            "rt_pal_sys_clock_gettime",
            [['$x7', clk, ts_i]],
            i64,
            [
                'let',
                [[ns, i64, 0], [fb, ptr, [alloca, 32]]],
                [
                    'if',
                    ['or', ['==', clk, 0], ['==', clk, 5]],
                    [
                        progn,
                        ['call-ext-raw-void', "GetSystemTimePreciseAsFileTime", 0, ['ptr->i64', fb]],
                        ['set!', ns, ['*', ['-', [load, i64, fb, 0], 116444736000000000], 100]]
                    ],
                    [
                        'if',
                        ['or', ['==', clk, 1], ['==', clk, 4], ['==', clk, 6], ['==', clk, 7]],
                        ['set!', ns, [call, "rt_pal_clock_ns"]],
                        [
                            'if',
                            ['or', ['==', clk, 2], ['==', clk, 3]],
                            [
                                '$x8',
                                [
                                    hp,
                                    ['if', ['==', clk, 2], -1, -2],
                                    b,
                                    ['ptr->i64', fb],
                                    ok,
                                    [
                                        'if',
                                        ['==', clk, 2],
                                        [
                                            zext,
                                            i64,
                                            [trunc, i32, ['call-ext-raw', "GetProcessTimes", 0, hp, b, ['+', b, 8], ['+', b, 16], ['+', b, 24]]]
                                        ],
                                        [
                                            zext,
                                            i64,
                                            [trunc, i32, ['call-ext-raw', "GetThreadTimes", 0, hp, b, ['+', b, 8], ['+', b, 16], ['+', b, 24]]]
                                        ]
                                    ]
                                ],
                                ['$x14', ['==', ok, 0], [call, "rt_pal_neg_errno"]],
                                ['set!', ns, [call, "rt_win_ft_sum_ns", ['+', b, 16], ['+', b, 24]]]
                            ],
                            [ret, -22]
                        ]
                    ]
                ],
                [
                    'let',
                    [[tsp, ptr, ['i64->ptr', ts_i]]],
                    ['$x3', tsp, 0, [sdiv, ns, 1000000000], 8, [srem, ns, 1000000000]]
                ],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_pal_sys_nanosleep",
            [['$x7', req, 'rem']],
            i64,
            [
                'let*',
                [
                    [rp, ptr, ['i64->ptr', req]],
                    [ns, i64, ['$x22', [load, i64, rp, 0], 1000000000, [load, i64, rp, 8]]]
                ],
                [ret, [call, "rt_pal_nanosleep", ns]]
            ]
        ],
        [
            routine,
            "rt_pal_sys_futex",
            [['$x7', addr, op, val, ts_i, u2, v3]],
            i64,
            [
                'let',
                [[cmd, i64, ['and', op, 127]]],
                [
                    '$x13',
                    cmd,
                    [
                        '$x9',
                        [tns, -1],
                        [
                            '$x12',
                            ts_i,
                            [
                                'let*',
                                [[tp, ptr, ['i64->ptr', ts_i]], ['$x2', sec, [load, i64, tp, 0], nsec, [load, i64, tp, 8]]],
                                ['if', ['or', ['<', sec, 0], ['<', nsec, 0], ['>=', nsec, 1000000000]], [ret, -22]],
                                [
                                    'set!',
                                    tns,
                                    [
                                        'if',
                                        ['or', ['>', sec, 9223372036], ['and', ['==', sec, 9223372036], ['>', nsec, 854775807]]],
                                        9223372036854775807,
                                        ['+', ['*', sec, 1000000000], nsec]
                                    ]
                                ]
                            ]
                        ],
                        [ret, [call, "rt_pal_futex_wait", addr, val, tns]]
                    ]
                ],
                ['$x14', ['==', cmd, 1], [call, "rt_pal_futex_wake", addr, val]],
                [ret, -38]
            ]
        ],
        [routine, "rt_pal_sys_fcntl", [['$x7', fd, cmd, arg]], i64, [ret, -38]],
        [
            routine,
            "rt_pal_sys_accept4",
            [['$x7', fd, addr, addrlen, flags]],
            i64,
            [ret, [call, "rt_pal_accept", fd, addr, addrlen, flags]]
        ],
        [
            routine,
            "rt_pal_sys_ppoll",
            [['$x7', fds, nfds, ts_i, sm, ssz]],
            i64,
            [
                '$x9',
                [ms, -1],
                [
                    '$x12',
                    ts_i,
                    [
                        'let',
                        [[tp, ptr, ['i64->ptr', ts_i]]],
                        ['set!', ms, ['+', ['*', [load, i64, tp, 0], 1000], [sdiv, [load, i64, tp, 8], 1000000]]]
                    ]
                ],
                [ret, [call, "rt_pal_poll", fds, nfds, ms]]
            ]
        ],
        [routine, "rt_pal_sys_pipe2", [['$x7', fds, flags]], i64, [ret, -38]],
        [
            routine,
            "rt_pal_sys_mkdirat",
            [['$x7', dirfd, path, mode]],
            i64,
            [ret, [call, "rt_pal_mkdir", path, mode]]
        ],
        [
            routine,
            "rt_pal_sys_unlinkat",
            [['$x7', dirfd, path, flags]],
            i64,
            [ret, [call, "rt_pal_unlink", path]]
        ],
        [
            routine,
            "rt_pal_sys_renameat",
            [['$x7', d1, src, d2, dst]],
            i64,
            [ret, [call, "rt_pal_rename", src, dst]]
        ],
        [routine, "rt_pal_sys_readlinkat", [['$x7', dirfd, path, buf, buflen]], i64, [ret, -38]],
        [routine, "rt_pal_sys_fchmod", [['$x7', fd, mode]], i64, [ret, -38]],
        [routine, "rt_pal_sys_fchmodat", [['$x7', dirfd, path, mode, flags]], i64, [ret, -38]],
        [routine, "rt_pal_sys_wait4", [['$x7', pid, st_ptr, opts, ru]], i64, [ret, -38]],
        [routine, "rt_pal_sys_kill", [['$x7', pid, sig]], i64, [ret, -38]],
        [routine, "rt_pal_sys_dup3", [['$x7', oldfd, newfd, flags]], i64, [ret, -38]],
        [routine, "rt_pal_sys_ioctl", [['$x7', fd, req, arg]], i64, [ret, -38]],
        [routine, "rt_pal_sys_sigaction", [['$x7', sig, act, oldact, sigsetsize]], i64, [ret, -38]],
        [routine, "rt_pal_sys_prlimit64", [['$x7', pid, res, newlim, oldlim]], i64, [ret, -38]],
        [routine, "rt_pal_sys_getrlimit", [['$x7', res, rlim]], i64, [ret, -38]],
        [routine, "rt_pal_sys_statx", [['$x7', dirfd, path, flags, mask, out_buf]], i64, [ret, -38]],
        [routine, "rt_pal_sys_fstatat", [['$x7', dirfd, path, out_buf, flags]], i64, [ret, -38]]
    ].

%% Initialize library TLS and attach caller threads under the lifecycle lock.
% local
xa_air_rt_pal_win_init_and_attach() ->
    [
        [
            routine,
            "rt_lib_ensure_init_locked",
            nil,
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                'let',
                [[st, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0]]],
                ['if', ['==', st, 1], [ret, 0]],
                ['if', ['!=', st, 0], [ret, -1]]
            ],
            [
                'let',
                [[frc, i64, [call, "rt_pal_futex_table_init"]]],
                [
                    '$x11',
                    ['!=', frc, 0],
                    [
                        'call-void',
                        "rt_lib_set_init_err",
                        ['+', ['-', ['val->i64', [data, "rt_d_lib_init_fail"]], 2], 16]
                    ],
                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0, -1],
                    [ret, -1]
                ]
            ],
            [
                'let',
                [[itc, i64, [call, "rt_lib_alloc_tc_raw", 1]]],
                [
                    '$x11',
                    ['==', itc, 0],
                    ['call-void', "rt_pal_futex_table_destroy"],
                    [
                        'call-void',
                        "rt_lib_set_init_err",
                        ['+', ['-', ['val->i64', [data, "rt_d_lib_init_fail"]], 2], 16]
                    ],
                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0, -1],
                    [ret, -1]
                ],
                [
                    'let',
                    [[irc, i64, [call, "rt_lib_run_init_on_tc", itc]]],
                    [
                        '$x12',
                        irc,
                        [
                            progn,
                            [
                                'if',
                                ['!=', [zext, i64, [load, i8, ['i64->ptr', ['+', itc, 65536]], 0]], 0],
                                ['call-void', "rt_lib_set_init_err", ['+', itc, 65536]],
                                [
                                    'call-void',
                                    "rt_lib_set_init_err",
                                    ['+', ['-', ['val->i64', [data, "rt_d_lib_init_fail"]], 2], 16]
                                ]
                            ],
                            ['call-void', "rt_lib_tc_free", itc],
                            [
                                'let',
                                [[sb, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0]]],
                                [
                                    'if',
                                    ['!=', sb, 0],
                                    [
                                        progn,
                                        [store, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0, 0],
                                        ['call-void', "rt_pal_munmap_raw", sb, 135168]
                                    ]
                                ]
                            ],
                            ['call-void', "rt_lib_free_perm_slabs"],
                            ['call-void', "rt_pal_futex_table_destroy"],
                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0, -1],
                            [ret, -1]
                        ]
                    ]
                ],
                ['call-void', "rt_lib_tc_free", itc]
            ],
            [
                '$x9',
                [tidx, [zext, i64, [trunc, i32, ['call-ext-raw', "TlsAlloc", 0]]]],
                [
                    '$x11',
                    ['==', tidx, 4294967295],
                    [
                        'let',
                        [[sb, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0]]],
                        [
                            'if',
                            ['!=', sb, 0],
                            [
                                progn,
                                [store, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0, 0],
                                ['call-void', "rt_pal_munmap_raw", sb, 135168]
                            ]
                        ]
                    ],
                    ['call-void', "rt_pal_futex_table_destroy"],
                    ['call-void', "rt_lib_free_perm_slabs"],
                    [
                        'call-void',
                        "rt_lib_set_init_err",
                        ['+', ['-', ['val->i64', [data, "rt_d_lib_init_fail"]], 2], 16]
                    ],
                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0, -1],
                    [ret, -1]
                ],
                [store, i64, ['i64->ptr', ['sym-addr', "rt_lib_tc_key"]], 0, tidx]
            ],
            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_const_frozen"]], 0, 1],
            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_multicore_active"]], 0, 1],
            [store, i8, ['i64->ptr', ['sym-addr', "rt_lib_init_errbuf"]], 0, [trunc, i8, 0]],
            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0, 1],
            [ret, 0]
        ],
        [
            routine,
            "rt_lib_init",
            nil,
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            ['call-void', "rt_lib_lock_acquire"],
            ['$x9', [rc, [call, "rt_lib_ensure_init_locked"]], ['call-void', "rt_lib_lock_release"], [ret, rc]]
        ],
        [
            routine,
            "rt_lib_attach_tc_slow",
            nil,
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            ['call-void', "rt_lib_lock_acquire"],
            [
                'let',
                [[st, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0]]],
                [
                    '$x13',
                    st,
                    [
                        '$x9',
                        [irc, [call, "rt_lib_ensure_init_locked"]],
                        ['$x12', irc, [progn, ['call-void', "rt_lib_lock_release"], [ret, 0]]]
                    ],
                    [
                        '$x11',
                        ['!=', st, 1],
                        [
                            'if',
                            ['==', st, -2],
                            [
                                'call-void',
                                "rt_lib_set_init_err",
                                ['+', ['-', ['val->i64', [data, "rt_d_lib_shutdown_msg"]], 2], 16]
                            ]
                        ],
                        ['call-void', "rt_lib_lock_release"],
                        [ret, 0]
                    ]
                ]
            ],
            [
                '$x8',
                [
                    key,
                    [load, i64, ['i64->ptr', ['sym-addr', "rt_lib_tc_key"]], 0],
                    tc0,
                    ['call-ext-raw', "TlsGetValue", 0, key]
                ],
                ['if', ['!=', tc0, 0], [progn, ['call-void', "rt_lib_lock_release"], [ret, tc0]]],
                [
                    'let',
                    [[tc, i64, [call, "rt_lib_alloc_tc_raw", 1]]],
                    [
                        'if',
                        ['==', tc, 0],
                        [
                            progn,
                            [
                                'call-void',
                                "rt_lib_set_init_err",
                                ['+', ['-', ['val->i64', [data, "rt_d_lib_attach_fail"]], 2], 16]
                            ],
                            ['call-void', "rt_lib_lock_release"],
                            [ret, 0]
                        ]
                    ],
                    [
                        '$x9',
                        [ok, [zext, i64, [trunc, i32, ['call-ext-raw', "TlsSetValue", 0, key, tc]]]],
                        [
                            'if',
                            ['==', ok, 0],
                            [
                                progn,
                                ['call-void', "rt_lib_tc_free", tc],
                                [
                                    'call-void',
                                    "rt_lib_set_init_err",
                                    ['+', ['-', ['val->i64', [data, "rt_d_lib_attach_fail"]], 2], 16]
                                ],
                                ['call-void', "rt_lib_lock_release"],
                                [ret, 0]
                            ]
                        ]
                    ],
                    [
                        'let',
                        [[cp, ptr, ['i64->ptr', ['sym-addr', "rt_lib_tc_count"]]]],
                        [store, i64, cp, 0, ['+', [load, i64, cp, 0], 1]]
                    ],
                    ['call-void', "rt_lib_lock_release"],
                    [ret, tc]
                ]
            ]
        ],
        [
            routine,
            "rt_lib_attach_tc",
            nil,
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                'if',
                ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0], 1],
                [
                    '$x8',
                    [
                        key,
                        [load, i64, ['i64->ptr', ['sym-addr', "rt_lib_tc_key"]], 0],
                        tc,
                        ['call-ext-raw', "TlsGetValue", 0, key]
                    ],
                    ['if', ['!=', tc, 0], [ret, tc]]
                ]
            ],
            [tailcall, "rt_lib_attach_tc_slow"]
        ]
    ].

%% Detach threads, tear down library TLS, and report the last error.
% local
xa_air_rt_pal_win_shutdown_and_error() ->
    [
        [
            routine,
            "rt_lib_thread_detach",
            nil,
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            ['call-void', "rt_lib_lock_acquire"],
            [
                'if',
                ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0], 1],
                [progn, ['call-void', "rt_lib_lock_release"], [ret, 0]]
            ],
            [
                '$x8',
                [
                    key,
                    [load, i64, ['i64->ptr', ['sym-addr', "rt_lib_tc_key"]], 0],
                    tc,
                    ['call-ext-raw', "TlsGetValue", 0, key]
                ],
                ['if', ['==', tc, 0], [progn, ['call-void', "rt_lib_lock_release"], [ret, 0]]],
                [
                    'if',
                    [
                        'or',
                        ['!=', [load, i64, ['i64->ptr', ['+', tc, 70040]], 0], 0],
                        ['!=', [load, i64, ['i64->ptr', ['+', tc, 70072]], 0], 0]
                    ],
                    [progn, ['call-void', "rt_lib_lock_release"], [ret, -1]]
                ],
                [
                    '$x9',
                    [ok, [zext, i64, [trunc, i32, ['call-ext-raw', "TlsSetValue", 0, key, 0]]]],
                    ['if', ['==', ok, 0], [progn, ['call-void', "rt_lib_lock_release"], [ret, -1]]]
                ],
                ['call-void', "rt_lib_lock_release"],
                ['call-void', "rt_lib_tc_free", tc],
                ['call-void', "rt_lib_lock_acquire"],
                [
                    'let*',
                    [[cp, ptr, ['i64->ptr', ['sym-addr', "rt_lib_tc_count"]]], [c, i64, [load, i64, cp, 0]]],
                    ['if', ['>', c, 0], [store, i64, cp, 0, ['-', c, 1]]]
                ],
                ['call-void', "rt_lib_lock_release"],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_lib_thread_trim",
            nil,
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            ['if', ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0], 1], [ret, -1]],
            ['call-void', "rt_lib_lock_acquire"],
            [
                '$x9',
                [res, -1],
                [
                    'if',
                    ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0], 1],
                    [
                        '$x9',
                        [
                            tc,
                            ['call-ext-raw', "TlsGetValue", 0, [load, i64, ['i64->ptr', ['sym-addr', "rt_lib_tc_key"]], 0]]
                        ],
                        [
                            '$x15',
                            [
                                'or',
                                ['==', tc, 0],
                                [
                                    'and',
                                    ['==', [load, i64, ['i64->ptr', ['+', tc, 70040]], 0], 0],
                                    ['==', [load, i64, ['i64->ptr', ['+', tc, 70072]], 0], 0]
                                ]
                            ],
                            res,
                            0
                        ]
                    ]
                ],
                ['call-void', "rt_lib_lock_release"],
                [ret, res]
            ]
        ],
        [
            routine,
            "rt_lib_shutdown",
            nil,
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            ['call-void', "rt_lib_lock_acquire"],
            [
                'let',
                [[st, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0]]],
                ['if', ['==', st, -2], [progn, ['call-void', "rt_lib_lock_release"], [ret, 0]]],
                [
                    'if',
                    ['!=', st, 1],
                    [
                        progn,
                        ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0, -2],
                        ['call-void', "rt_lib_lock_release"],
                        [ret, 0]
                    ]
                ],
                [
                    'if',
                    ['!=', [load, i64, ['i64->ptr', ['sym-addr', "rt_lib_tc_count"]], 0], 0],
                    [progn, ['call-void', "rt_lib_lock_release"], [ret, -1]]
                ],
                ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0, -2],
                [
                    'let',
                    [[key, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_lib_tc_key"]], 0]]],
                    ['call-ext-raw-void', "TlsFree", 0, key]
                ],
                [
                    'let',
                    [[sb, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0]]],
                    [
                        'if',
                        ['!=', sb, 0],
                        [
                            progn,
                            [store, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0, 0],
                            ['call-void', "rt_pal_munmap_raw", sb, 135168]
                        ]
                    ]
                ],
                ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_const_frozen"]], 0, 0],
                ['call-void', "rt_lib_free_perm_slabs"],
                ['call-void', "rt_ffi_slab_shutdown"],
                ['call-void', "rt_pal_futex_table_destroy"],
                ['call-void', "rt_lib_lock_release"],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_lib_last_error",
            nil,
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                'if',
                ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0], 1],
                [
                    '$x8',
                    [
                        key,
                        [load, i64, ['i64->ptr', ['sym-addr', "rt_lib_tc_key"]], 0],
                        tc,
                        ['call-ext-raw', "TlsGetValue", 0, key]
                    ],
                    [
                        'if',
                        ['!=', tc, 0],
                        [ret, ['if', ['!=', [load, i64, ['i64->ptr', ['+', tc, 70048]], 0], 0], ['+', tc, 65536], 0]]
                    ]
                ]
            ],
            ['call-void', "rt_lib_lock_acquire"],
            [
                '$x9',
                [st, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0], res, 0],
                [
                    '$x13',
                    st,
                    ['set!', res, 0],
                    [
                        'if',
                        ['!=', st, 1],
                        [
                            'let',
                            [[eb, i64, ['sym-addr', "rt_lib_init_errbuf"]]],
                            ['if', ['!=', [zext, i64, [load, i8, ['i64->ptr', eb], 0]], 0], ['set!', res, eb]]
                        ],
                        [
                            '$x8',
                            [
                                key,
                                [load, i64, ['i64->ptr', ['sym-addr', "rt_lib_tc_key"]], 0],
                                tc,
                                ['call-ext-raw', "TlsGetValue", 0, key]
                            ],
                            [
                                'if',
                                ['==', tc, 0],
                                [
                                    'let',
                                    [[eb, i64, ['sym-addr', "rt_lib_init_errbuf"]]],
                                    ['if', ['!=', [zext, i64, [load, i8, ['i64->ptr', eb], 0]], 0], ['set!', res, eb]]
                                ],
                                ['if', ['!=', [load, i64, ['i64->ptr', ['+', tc, 70048]], 0], 0], ['set!', res, ['+', tc, 65536]]]
                            ]
                        ]
                    ]
                ],
                ['call-void', "rt_lib_lock_release"],
                [ret, res]
            ]
        ]
    ].

%% Return Win32 PAL (routine ...) overrides for x86-64-pc-windows-msvc.
%% Raw compacted Windows PAL routine overrides.
% local
xa_air_rt_pal_win_raw() ->
    _Th1 = xa_air_rt_pal_win_shutdown_and_error(),
    _Th2 = xa_append_fast(xa_air_rt_pal_win_init_and_attach(), _Th1),
    _Th3 = xa_append_fast(xa_air_rt_pal_win_compat(), _Th2),
    _Th4 = xa_append_fast(xa_air_rt_pal_win_poll(), _Th3),
    _Th5 = xa_append_fast(xa_air_rt_pal_win_socket_options(), _Th4),
    _Th6 = xa_append_fast(xa_air_rt_pal_win_socket_io(), _Th5),
    _Th7 = xa_append_fast(xa_air_rt_pal_win_socket_helpers(), _Th6),
    _Th8 = xa_append_fast(xa_air_rt_pal_win_futex(), _Th7),
    _Th9 = xa_append_fast(xa_air_rt_pal_win_process_and_threads(), _Th8),
    _Th10 = xa_append_fast(xa_air_rt_pal_win_paths_and_flags(), _Th9),
    _Th11 = xa_append_fast(xa_air_rt_pal_win_fd_io(), _Th10),
    _Th12 = xa_append_fast(xa_air_rt_pal_win_fd_table(), _Th11),
    xa_append_fast(xa_air_rt_pal_win_core(), _Th12).

%% Public export assembling all Windows PAL routine overrides (eagerly expanded).
xa_air_rt_pal_win_routines() ->
    xa_air_rt_w1n_expand_list(xa_air_rt_pal_win_raw(), nil, xa_air_rt_w1n_stmpl(), nil).

%% Lazy Windows PAL routine overrides keeping compacted bodies unexpanded until reachable.
xa_air_rt_pal_win_routines_lazy() ->
    xa_air_rt_w1n_lazy_list(xa_air_rt_pal_win_raw(), w2p, nil, nil).

%% Return the deduplicated Win32 symbols the Windows PAL overrides import (every call-ext target): the extra legitimate
%% external references of a Windows relocatable object. Scans raw compact forms directly (no $x* shorthand introduces call-ext).
xa_air_rt_pal_win_import_names() ->
    xa_air_rt_pal_ext_names_loop(xa_air_rt_pal_win_raw(), nil).

%% Pure-OSS OS page-advising & Darwin paired `MADV_FREE_REUSABLE (7)` <-> `MADV_FREE_REUSE (8)` helpers.
xa_air_rt_pal_darwin_reuse_routines() ->
    [
        [
            routine,
            "rt_pal_madvise_dontneed_inward",
            [[lo, i64], [hi, i64]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [windows, [ret, 0]],
                [wasm32, [ret, 0]],
                [
                    apple,
                    [
                        'let*',
                        [[a, i64, ['and', ['+', lo, 65535], -65536]], [b, i64, ['and', hi, -65536]]],
                        ['if', ['or', ['u<', a, lo], ['u<=', b, a]], [ret, 0]],
                        [
                            'let',
                            [[n, i64, ['-', b, a]]],
                            ['if', ['==', [trunc, i32, ['call-ext-raw', "madvise", 0, a, n, 5]], 0], [ret, n], [ret, 0]]
                        ]
                    ]
                ],
                [
                    portable,
                    ['if', ['!=', [load, i64, ['i64->ptr', ['sym-addr', "rt_opt_sbworker"]], 0], 0], [ret, 0]],
                    [
                        'let*',
                        [[a, i64, ['and', ['+', lo, 65535], -65536]], [b, i64, ['and', hi, -65536]]],
                        ['if', ['or', ['u<', a, lo], ['u<=', b, a]], [ret, 0]],
                        ['let', [[n, i64, ['-', b, a]]], ['if', ['==', [sys, madvise, a, n, 4], 0], [ret, n], [ret, 0]]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_pal_trim_region",
            [[tc, i64], [slot_off, i64], [lo, i64], [hi, i64]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [windows, [ret, 0]],
                [wasm32, [ret, 0]],
                [
                    apple,
                    [
                        'let*',
                        [[a, i64, ['and', ['+', lo, 65535], -65536]], [b, i64, ['and', hi, -65536]]],
                        ['if', ['or', ['u<', a, lo], ['u<=', b, a]], [ret, 0]],
                        [
                            'let',
                            [[n, i64, ['-', b, a]]],
                            [
                                'if',
                                ['and', ['!=', slot_off, 0], ['==', [trunc, i32, ['call-ext-raw', "madvise", 0, a, n, 7]], 0]],
                                [
                                    'let*',
                                    [[sp, ptr, ['i64->ptr', ['+', tc, slot_off]]], [prev, i64, [load, i64, sp, 0]]],
                                    ['if', ['or', ['==', prev, 0], ['u<', a, prev]], [store, i64, sp, 0, a]],
                                    [ret, n]
                                ]
                            ],
                            ['if', ['==', [trunc, i32, ['call-ext-raw', "madvise", 0, a, n, 5]], 0], [ret, n], [ret, 0]]
                        ]
                    ]
                ],
                [portable, [tailcall, "rt_pal_madvise_dontneed_inward", lo, hi]]
            ]
        ],
        [
            routine,
            "rt_pal_darwin_reuse_slot",
            [[tc, i64], [slot_off, i64], [base, i64], ['end', i64]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [
                    apple,
                    [
                        'let*',
                        [[sp, ptr, ['i64->ptr', ['+', tc, slot_off]]], [rlo, i64, [load, i64, sp, 0]]],
                        ['if', ['==', rlo, 0], [ret, 0]],
                        [
                            'let',
                            [[b, i64, ['and', 'end', -65536]]],
                            [
                                'if',
                                ['and', ['!=', base, 0], ['u>=', rlo, base], ['u<', rlo, b]],
                                [
                                    'if',
                                    ['==', [trunc, i32, ['call-ext-raw', "madvise", 0, rlo, ['-', b, rlo], 8]], 0],
                                    [progn, [store, i64, sp, 0, 0], [ret, 0]]
                                ]
                            ]
                        ],
                        [ret, -1]
                    ]
                ],
                [portable, [ret, 0]]
            ]
        ],
        [
            routine,
            "rt_pal_darwin_reuse_nur",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    apple,
                    [
                        'let*',
                        [[tc, i64, ['tc-load', base]], [rlo, i64, [load, i64, ['i64->ptr', ['+', tc, 73776]], 0]]],
                        ['if', ['==', rlo, 0], [ret, 0]],
                        [
                            'let',
                            [[ns, i64, ['tc-load', 'nursery-start']], [ne, i64, ['tc-load', 'nursery-end']]],
                            ['if', ['!=', [call, "rt_pal_darwin_reuse_slot", tc, 73776, ns, ne], 0], [ret, -1]],
                            ['if', ['==', ['hl-get'], rlo], ['hl-set', ne]]
                        ],
                        [ret, 0]
                    ]
                ],
                [portable, [ret, 0]]
            ]
        ],
        [
            routine,
            "rt_pal_darwin_reuse_old",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    apple,
                    [
                        'let',
                        [[tc, i64, ['tc-load', base]]],
                        [
                            'if',
                            ['!=', [load, i64, ['i64->ptr', ['+', tc, 73784]], 0], 0],
                            [
                                ret,
                                [call, "rt_pal_darwin_reuse_slot", tc, 73784, ['tc-load', 'old-start'], ['tc-load', 'old-end']]
                            ]
                        ],
                        [ret, 0]
                    ]
                ],
                [portable, [ret, 0]]
            ]
        ],
        [
            routine,
            "rt_pal_darwin_reuse_all",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    apple,
                    [
                        'let',
                        [[tc, i64, ['tc-load', base]], [err, i64, 0]],
                        [
                            'if',
                            ['!=', [load, i64, ['i64->ptr', ['+', tc, 73776]], 0], 0],
                            ['if', ['!=', [call, "rt_pal_darwin_reuse_nur"], 0], ['set!', err, -1]]
                        ],
                        [
                            'if',
                            ['!=', [load, i64, ['i64->ptr', ['+', tc, 73784]], 0], 0],
                            [
                                'if',
                                [
                                    '!=',
                                    [call, "rt_pal_darwin_reuse_slot", tc, 73784, ['tc-load', 'old-start'], ['tc-load', 'old-end']],
                                    0
                                ],
                                ['set!', err, -1]
                            ]
                        ],
                        [
                            'if',
                            ['!=', [load, i64, ['i64->ptr', ['+', tc, 73792]], 0], 0],
                            [
                                'if',
                                [
                                    '!=',
                                    [
                                        call,
                                        "rt_pal_darwin_reuse_slot",
                                        tc,
                                        73792,
                                        ['and', ['tc-load', 'old-alt-start'], -2],
                                        ['tc-load', 'old-alt-end']
                                    ],
                                    0
                                ],
                                ['set!', err, -1]
                            ]
                        ],
                        [ret, err]
                    ]
                ],
                [portable, [ret, 0]]
            ]
        ]
    ].

%% Core page-trim, major-GC, and pre-GC planner routines for `--lib` attached-thread trimming.
% local
xa_air_rt_pal_lib_trim_core_routines() ->
    [
        [
            routine,
            "rt_lib_trim_tc_unused",
            [[tc, i64], [hp, i64], [old_floor, i64], [nur_floor, i64]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            ['if', ['==', tc, 0], [ret, 0]],
            [
                'let',
                [
                    [tot, i64, 0],
                    [as0, i64, [load, i64, ['i64->ptr', ['+', tc, 64]], 0]],
                    [ae, i64, [load, i64, ['i64->ptr', ['+', tc, 72]], 0]],
                    [os, i64, [load, i64, ['i64->ptr', ['+', tc, 40]], 0]],
                    [oe, i64, [load, i64, ['i64->ptr', ['+', tc, 48]], 0]],
                    [ob, i64, [load, i64, ['i64->ptr', ['+', tc, 56]], 0]],
                    [ns, i64, [load, i64, ['i64->ptr', ['+', tc, 16]], 0]],
                    [ne, i64, [load, i64, ['i64->ptr', ['+', tc, 24]], 0]],
                    [adep, i64, [load, i64, ['i64->ptr', ['+', tc, 65496]], 0]]
                ],
                [
                    'let',
                    [[as, i64, ['and', as0, -2]]],
                    [
                        'if',
                        ['and', ['!=', as, 0], ['u>', ae, as]],
                        ['set!', tot, ['+', tot, [call, "rt_pal_trim_region", tc, 73792, as, ae]]]
                    ]
                ],
                [
                    'if',
                    ['and', ['!=', os, 0], ['u>=', ob, os], ['u<=', ob, oe]],
                    [
                        'let*',
                        [
                            [ofl, i64, ['+', os, old_floor]],
                            [olo, i64, ['if', ['and', ['u>=', ofl, os], ['u>', ofl, ob]], ofl, ob]]
                        ],
                        ['if', ['u>', oe, olo], ['set!', tot, ['+', tot, [call, "rt_pal_trim_region", tc, 73784, olo, oe]]]]
                    ]
                ],
                [
                    'if',
                    ['and', ['!=', ns, 0], ['u>=', hp, ns], ['u<=', hp, ne]],
                    [
                        'let*',
                        [
                            [nfl, i64, ['+', ns, nur_floor]],
                            [nlo, i64, ['if', ['and', ['u>=', nfl, ns], ['u>', nfl, hp]], nfl, hp]],
                            [nslot, i64, ['if', ['==', adep, 0], 73776, 0]]
                        ],
                        ['if', ['u>', ne, nlo], ['set!', tot, ['+', tot, [call, "rt_pal_trim_region", tc, nslot, nlo, ne]]]]
                    ]
                ],
                ['let', [['_dr', i64, [call, "rt_w1s_slab_pool_op", 2, 0, 0]]], [ret, tot]]
            ]
        ],
        [
            routine,
            "rt_lib_trim_gc_body",
            nil,
            '->',
            nil,
            [attrs, noguard],
            [
                impl,
                [windows, [ret]],
                [wasm32, [ret]],
                [
                    portable,
                    [
                        'let',
                        [[tc, i64, ['tc-load', base]]],
                        [
                            'if',
                            [
                                'or',
                                ['!=', ['tc-load', 'arena-depth'], 0],
                                ['!=', ['tc-load', 'catch-top'], 0],
                                ['!=', [load, i64, ['i64->ptr', ['+', tc, 70064]], 0], 0]
                            ],
                            [ret]
                        ],
                        ['tc-store', 'is-major', 1],
                        ['call-void', "rt_gc_run"],
                        [
                            'let*',
                            [
                                [l1, i64, ['tc-load', 'gc-bytes-live']],
                                [l2, i64, [load, i64, ['i64->ptr', ['+', tc, 69992]], 0]],
                                [m48, i64, 281474976710655]
                            ],
                            [
                                store,
                                i64,
                                ['i64->ptr', ['+', tc, 73800]],
                                0,
                                ['if', ['u>', l1, ['-', m48, l2]], m48, ['+', l1, l2]]
                            ],
                            [ret]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_lib_thread_trim_plan",
            [[tc, i64], [hp0, i64], [ct0, i64]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [windows, [ret, 0]],
                [wasm32, [ret, 0]],
                [
                    portable,
                    [
                        'let*',
                        [
                            [ad0, b1, ['==', [load, i64, ['i64->ptr', ['+', tc, 65496]], 0], 0]],
                            [cln0, b1, ['==', [load, i64, ['i64->ptr', ['+', tc, 70064]], 0], 0]],
                            [ns0, i64, [load, i64, ['i64->ptr', ['+', tc, 16]], 0]],
                            [ne0, i64, [load, i64, ['i64->ptr', ['+', tc, 24]], 0]],
                            [os0, i64, [load, i64, ['i64->ptr', ['+', tc, 40]], 0]],
                            [oe0, i64, [load, i64, ['i64->ptr', ['+', tc, 48]], 0]],
                            [ob0, i64, [load, i64, ['i64->ptr', ['+', tc, 56]], 0]],
                            [
                                u_nur,
                                i64,
                                ['if', ['and', ['!=', ns0, 0], ['u>=', hp0, ns0], ['u<=', hp0, ne0]], ['-', hp0, ns0], 0]
                            ],
                            [
                                u_old,
                                i64,
                                ['if', ['and', ['!=', os0, 0], ['u>=', ob0, os0], ['u<=', ob0, oe0]], ['-', ob0, os0], 0]
                            ],
                            [u_los, i64, [load, i64, ['i64->ptr', ['+', tc, 69992]], 0]],
                            [m48, i64, 281474976710655],
                            [u_ten, i64, ['if', ['u>', u_old, ['-', m48, u_los]], m48, ['+', u_old, u_los]]],
                            [idle_raw, i64, [load, i64, ['i64->ptr', ['+', tc, 73800]], 0]],
                            [root_dirty, b1, ['<', idle_raw, 0]],
                            [idle0, i64, ['and', idle_raw, m48]],
                            [cd, i64, ['and', [shr, idle_raw, 48], 255]],
                            [ex, i64, ['and', [shr, idle_raw, 56], 15]],
                            [idle_live, i64, ['if', ['u<', u_ten, idle0], u_ten, idle0]],
                            [delta_ten, i64, ['if', ['u>', u_ten, idle_live], ['-', u_ten, idle_live], 0]],
                            [gc_thr0, i64, [shr, idle_live, 3]],
                            [gc_thr1, i64, ['if', ['u>', gc_thr0, 4194304], 4194304, gc_thr0]],
                            [gc_thr, i64, ['if', ['u>', gc_thr1, 65536], gc_thr1, 65536]],
                            [need_alloc, b1, ['or', ['u>', u_nur, gc_thr], ['u>', delta_ten, gc_thr]]],
                            [dirty_due, b1, ['and', ['not', need_alloc], root_dirty, ['u>', u_ten, 65536]]],
                            [need_dirty, b1, ['and', dirty_due, ['==', cd, 0]]]
                        ],
                        [
                            'if',
                            ['u<', u_ten, idle0],
                            [store, i64, ['i64->ptr', ['+', tc, 73800]], 0, ['or', u_ten, ['and', idle_raw, -281474976710656]]]
                        ],
                        [
                            'if',
                            ['and', ad0, cln0, ['==', ct0, 0], dirty_due, ['not', need_dirty]],
                            [
                                store,
                                i64,
                                ['i64->ptr', ['+', tc, 73800]],
                                0,
                                ['or', ['or', ['or', idle_live, [shl, ['-', cd, 1], 48]], [shl, ex, 56]], -9223372036854775808]
                            ]
                        ],
                        [
                            'if',
                            ['and', ad0, cln0, ['==', ct0, 0]],
                            ['if', need_alloc, [ret, -1], ['if', need_dirty, [ret, u_ten]]]
                        ],
                        [ret, 0]
                    ]
                ]
            ]
        ]
    ].

%% Pure-OSS C-FFI attached-thread RSS/VMA page trimming (`rt_lib_trim_tc_unused`, `rt_lib_thread_trim`).
xa_air_rt_pal_lib_trim_routines() ->
    (xa_air_rt_pal_lib_trim_core_routines() ++ [
    [
        routine,
        "rt_lib_thread_trim_finish",
        [[tc, i64], [old_raw, i64], [plan, i64]],
        '->',
        [i64],
        [attrs, noguard, 'no-tc'],
        [
            impl,
            [windows, [ret, 0]],
            [wasm32, [ret, 0]],
            [
                portable,
                [
                    'if',
                    ['>', plan, 0],
                    [
                        'let*',
                        [
                            [m48, i64, 281474976710655],
                            [idle0, i64, ['and', old_raw, m48]],
                            [ex, i64, ['and', [shr, old_raw, 56], 15]],
                            [idle_live, i64, ['if', ['u<', plan, idle0], plan, idle0]],
                            [gc_thr0, i64, [shr, idle_live, 3]],
                            [gc_thr1, i64, ['if', ['u>', gc_thr0, 4194304], 4194304, gc_thr0]],
                            [gc_thr, i64, ['if', ['u>', gc_thr1, 65536], gc_thr1, 65536]],
                            [live_a, i64, ['and', [load, i64, ['i64->ptr', ['+', tc, 73800]], 0], m48]],
                            [recl, i64, ['if', ['u>', plan, live_a], ['-', plan, live_a], 0]]
                        ],
                        [
                            'if',
                            ['u<', recl, gc_thr],
                            [
                                'let*',
                                [[nex, i64, ['if', ['<', ex, 5], ['+', ex, 1], 5]], [ncd, i64, ['-', [shl, 1, nex], 1]]],
                                [
                                    store,
                                    i64,
                                    ['i64->ptr', ['+', tc, 73800]],
                                    0,
                                    ['or', ['or', live_a, [shl, ncd, 48]], [shl, nex, 56]]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    'let*',
                    [
                        [ad0, b1, ['==', [load, i64, ['i64->ptr', ['+', tc, 65496]], 0], 0]],
                        [hp, i64, [load, i64, ['i64->ptr', ['+', tc, 70016]], 0]],
                        [advised, i64, [call, "rt_lib_trim_tc_unused", tc, hp, 262144, 262144]],
                        [ns2, i64, [load, i64, ['i64->ptr', ['+', tc, 16]], 0]],
                        [ne2, i64, [load, i64, ['i64->ptr', ['+', tc, 24]], 0]],
                        [nsz2, i64, ['if', ['and', ['!=', ns2, 0], ['u>', ne2, ns2]], ['-', ne2, ns2], 0]],
                        [mn2, i64, [load, i64, ['i64->ptr', ['+', tc, 144]], 0]],
                        [mj2, i64, [load, i64, ['i64->ptr', ['+', tc, 152]], 0]],
                        [nf_loc, i64, 8388608]
                    ],
                    [impl, [apple, ['set!', nf_loc, 4194304]]],
                    [
                        'let',
                        [
                            [
                                ep2,
                                i64,
                                ['if', ['u>', nsz2, nf_loc], ['or', ['+', ['+', mn2, mj2], 1], 4611686018427387904], ['+', mj2, 1]]
                            ]
                        ],
                        [
                            impl,
                            [
                                apple,
                                [
                                    'let',
                                    [
                                        [rlo, i64, [load, i64, ['i64->ptr', ['+', tc, 73776]], 0]],
                                        [shl, i64, [load, i64, ['i64->ptr', ['+', tc, 70024]], 0]]
                                    ],
                                    [
                                        'if',
                                        ['and', ['!=', rlo, 0], ['u>=', rlo, hp], ['u<', rlo, shl]],
                                        [store, i64, ['i64->ptr', ['+', tc, 70024]], 0, rlo]
                                    ]
                                ]
                            ]
                        ],
                        ['if', ad0, [store, i64, ['i64->ptr', ['+', tc, 70136]], 0, ep2]],
                        [ret, advised]
                    ]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_lib_thread_trim",
        nil,
        '->',
        [i64],
        [attrs, noguard, 'no-tc'],
        [
            impl,
            [static, [ret, 0]],
            [windows, [ret, 0]],
            [wasm32, [ret, 0]],
            [
                portable,
                ['call-void', "rt_lib_lock_acquire"],
                [
                    'if',
                    ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0], 1],
                    [progn, ['call-void', "rt_lib_lock_release"], [ret, -1]]
                ],
                [
                    'let*',
                    [
                        [key, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_lib_tc_key"]], 0]],
                        [tc, i64, ['call-ext-raw', "pthread_getspecific", 0, key]]
                    ],
                    ['if', ['==', tc, 0], [progn, ['call-void', "rt_lib_lock_release"], [ret, 0]]],
                    [
                        'if',
                        [
                            'or',
                            ['!=', [load, i64, ['i64->ptr', ['+', tc, 70040]], 0], 0],
                            ['!=', [load, i64, ['i64->ptr', ['+', tc, 70072]], 0], 0],
                            ['!=', [load, i64, ['i64->ptr', ['+', tc, 65496]], 0], 0],
                            ['!=', [load, i64, ['i64->ptr', ['+', tc, 70064]], 0], 0],
                            ['!=', [load, i64, ['i64->ptr', ['+', tc, 70056]], 0], 0]
                        ],
                        [progn, ['call-void', "rt_lib_lock_release"], [ret, -1]]
                    ],
                    [
                        'let',
                        [
                            [hp0, i64, [load, i64, ['i64->ptr', ['+', tc, 70016]], 0]],
                            [ct0, i64, [load, i64, ['i64->ptr', ['+', tc, 208]], 0]]
                        ],
                        ['call-void', "rt_lib_lock_release"],
                        [
                            'let',
                            [
                                [old_raw, i64, [load, i64, ['i64->ptr', ['+', tc, 73800]], 0]],
                                [plan, i64, [call, "rt_lib_thread_trim_plan", tc, hp0, ct0]]
                            ],
                            [
                                'if',
                                ['!=', plan, 0],
                                [
                                    'let*',
                                    [
                                        [em0, i64, [load, i64, ['i64->ptr', ['+', tc, 320]], 0]],
                                        [rc, i64, [call, "rt_lib_run_trim_gc_on_tc", tc]]
                                    ],
                                    [store, i64, ['i64->ptr', ['+', tc, 320]], 0, em0],
                                    ['if', ['!=', rc, 0], [ret, -1]]
                                ]
                            ],
                            [tailcall, "rt_lib_thread_trim_finish", tc, old_raw, plan]
                        ]
                    ]
                ]
            ]
        ]
    ]
]).

