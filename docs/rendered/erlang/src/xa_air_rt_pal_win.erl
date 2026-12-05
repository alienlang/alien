% [Alien pure view (erlang) | 2 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_air_rt_pal_win_data/0, xa_air_rt_pal_win_routines/0]).

%% Return static (data ...) forms for the Win32 PAL (all Win32 PAL state lives inside rt_pal_futex_table[0..1559]).
xa_air_rt_pal_win_data() ->
    nil.

%% Return Win32 PAL (routine ...) overrides for x86-64-pc-windows-msvc.
xa_air_rt_pal_win_routines() ->
    [
        [routine, "rt_pal_init_fsgsbase", nil, '->', nil, [attrs, noguard, 'no-tc'], [ret]],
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
            ['if', ['==', e, 145], [ret, 39]],
            ['if', ['or', ['==', e, 258], ['==', e, 1460], ['==', e, 10060]], [ret, 110]],
            ['if', ['==', e, 10035], [ret, 11]],
            ['if', ['==', e, 10036], [ret, 115]],
            ['if', ['==', e, 10048], [ret, 98]],
            ['if', ['==', e, 10054], [ret, 104]],
            ['if', ['==', e, 10061], [ret, 111]],
            [ret, 5]
        ],
        [
            routine,
            "rt_pal_neg_errno",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[e, i64, ['call-ext-raw', "GetLastError", 0]]],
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
                'let',
                [[e, i64, ['call-ext-raw', "GetLastError", 0]]],
                [ret, ['-', 0, [call, "rt_pal_map_os_errno", e]]]
            ]
        ],
        [
            routine,
            "rt_pal_mmap_anon",
            [[sz, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[p, i64, ['call-ext-raw', "VirtualAlloc", 0, 0, sz, 12288, 4]]],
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
                'let',
                [[p, i64, ['call-ext-raw', "VirtualAlloc", 0, 0, sz, 12288, 4]]],
                ['if', ['==', p, 0], [ret, -12], [ret, p]]
            ]
        ],
        [
            routine,
            "rt_pal_munmap",
            [[addr, i64], [sz, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[ok, i64, ['call-ext-raw', "VirtualFree", 0, addr, 0, 32768]]],
                ['if', ['==', ok, 0], [ret, [call, "rt_pal_neg_errno"]], [ret, 0]]
            ]
        ],
        [
            routine,
            "rt_pal_munmap_raw",
            [[addr, i64], [sz, i64]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                'let',
                [[ok, i64, ['call-ext-raw', "VirtualFree", 0, addr, 0, 32768]]],
                ['if', ['==', ok, 0], [ret, [call, "rt_pal_neg_errno_raw"]], [ret, 0]]
            ]
        ],
        [
            routine,
            "rt_pal_mprotect",
            [[addr, i64], [sz, i64], [prot, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[wp, i64, 1], [oldp, ptr, [alloca, 8]]],
                ['if', ['==', prot, 1], ['set!', wp, 2]],
                ['if', ['==', prot, 3], ['set!', wp, 4]],
                ['if', ['==', prot, 5], ['set!', wp, 32]],
                ['if', ['==', prot, 7], ['set!', wp, 64]],
                [
                    'let',
                    [[ok, i64, ['call-ext-raw', "VirtualProtect", 0, addr, sz, wp, ['ptr->i64', oldp]]]],
                    ['if', ['==', ok, 0], [ret, [call, "rt_pal_neg_errno"]], [ret, 0]]
                ]
            ]
        ],
        [routine, "rt_pal_mmap_file_ro", [[fd, i64], [sz, i64]], '->', [i64], [attrs, noguard], [ret, -38]],
        [routine, "rt_pal_jit_wx", [[write_p, i64]], '->', nil, [attrs, noguard], [ret]],
        [
            routine,
            "rt_win_fd_to_handle",
            [[fd, i64]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            ['if', ['==', fd, 0], [ret, ['call-ext-raw', "GetStdHandle", 0, -10]]],
            ['if', ['==', fd, 1], [ret, ['call-ext-raw', "GetStdHandle", 0, -11]]],
            ['if', ['==', fd, 2], [ret, ['call-ext-raw', "GetStdHandle", 0, -12]]],
            [ret, fd]
        ],
        [
            routine,
            "rt_pal_open",
            [[path, i64], [pal_flags, i64], [mode, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[amode, i64, ['and', pal_flags, 3]], [access, i64, 2147483648], [disp, i64, 3]],
                ['if', ['==', amode, 1], ['set!', access, 1073741824]],
                ['if', ['==', amode, 2], ['set!', access, 3221225472]],
                ['if', ['!=', ['and', pal_flags, 16], 0], ['set!', access, ['or', access, 4]]],
                [
                    'let',
                    [[creat, i64, ['and', pal_flags, 4]], [trunc_f, i64, ['and', pal_flags, 8]]],
                    [
                        'if',
                        ['and', ['!=', creat, 0], ['!=', trunc_f, 0]],
                        ['set!', disp, 2],
                        ['if', ['!=', creat, 0], ['set!', disp, 4], ['if', ['!=', trunc_f, 0], ['set!', disp, 5]]]
                    ]
                ],
                [
                    'let',
                    [[h, i64, ['call-ext-raw', "CreateFileA", 0, path, access, 7, 0, disp, 128, 0]]],
                    ['if', ['==', h, -1], [ret, [call, "rt_pal_neg_errno"]], [ret, h]]
                ]
            ]
        ],
        [
            routine,
            "rt_pal_close",
            [[fd, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[ok, i64, ['call-ext-raw', "CloseHandle", 0, fd]]],
                ['if', ['==', ok, 0], [ret, [call, "rt_pal_neg_errno"]], [ret, 0]]
            ]
        ],
        [
            routine,
            "rt_pal_read",
            [[fd, i64], [buf, i64], [n, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[h, i64, [call, "rt_win_fd_to_handle", fd]], [nr, ptr, [alloca, 8]], [cnt, i64, n]],
                ['if', ['>', cnt, 2147483647], ['set!', cnt, 2147483647]],
                [store, i64, nr, 0, 0],
                [
                    'let',
                    [[ok, i64, ['call-ext-raw', "ReadFile", 0, h, buf, cnt, ['ptr->i64', nr], 0]]],
                    [
                        'if',
                        ['==', ok, 0],
                        [
                            'let',
                            [[e, i64, ['call-ext-raw', "GetLastError", 0]]],
                            ['if', ['==', e, 109], [ret, 0]],
                            [ret, ['-', 0, [call, "rt_pal_map_os_errno", e]]]
                        ]
                    ],
                    [ret, [zext, i64, [load, i32, nr, 0]]]
                ]
            ]
        ],
        [
            routine,
            "rt_pal_write",
            [[fd, i64], [buf, i64], [n, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[h, i64, [call, "rt_win_fd_to_handle", fd]], [nw, ptr, [alloca, 8]], [cnt, i64, n]],
                ['if', ['>', cnt, 2147483647], ['set!', cnt, 2147483647]],
                [store, i64, nw, 0, 0],
                [
                    'let',
                    [[ok, i64, ['call-ext-raw', "WriteFile", 0, h, buf, cnt, ['ptr->i64', nw], 0]]],
                    ['if', ['==', ok, 0], [ret, [call, "rt_pal_neg_errno"]]],
                    [ret, [zext, i64, [load, i32, nw, 0]]]
                ]
            ]
        ],
        [
            routine,
            "rt_pal_stat",
            [[path, i64], [nofollow, i64], [out_i, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[fad, ptr, [alloca, 40]]],
                [
                    'let',
                    [[ok, i64, ['call-ext-raw', "GetFileAttributesExA", 0, path, 0, ['ptr->i64', fad]]]],
                    ['if', ['==', ok, 0], [ret, [call, "rt_pal_neg_errno"]]],
                    [
                        'let*',
                        [
                            [attrs, i64, [zext, i64, [load, i32, fad, 0]]],
                            [sz_hi, i64, [zext, i64, [load, i32, fad, 28]]],
                            [sz_lo, i64, [zext, i64, [load, i32, fad, 32]]],
                            [sz, i64, ['or', [shl, sz_hi, 32], sz_lo]],
                            [ft_lo, i64, [zext, i64, [load, i32, fad, 20]]],
                            [ft_hi, i64, [zext, i64, [load, i32, fad, 24]]],
                            [ft, i64, ['or', [shl, ft_hi, 32], ft_lo]],
                            [unix_100ns, i64, ['-', ft, 116444736000000000]],
                            [mtime_ns, i64, ['*', unix_100ns, 100]],
                            [mode, i64, ['if', ['!=', ['and', attrs, 16], 0], 16877, 33188]],
                            [op, ptr, ['i64->ptr', out_i]]
                        ],
                        [store, i64, op, 0, sz],
                        [store, i64, op, 8, mode],
                        [store, i64, op, 16, mtime_ns],
                        [ret, 0]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_pal_fstat",
            [[fd, i64], [out_i, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[h, i64, [call, "rt_win_fd_to_handle", fd]], [szp, ptr, [alloca, 8]]],
                [store, i64, szp, 0, 0],
                [
                    'let',
                    [[ok, i64, ['call-ext-raw', "GetFileSizeEx", 0, h, ['ptr->i64', szp]]]],
                    ['if', ['==', ok, 0], [ret, [call, "rt_pal_neg_errno"]]],
                    [
                        'let',
                        [[op, ptr, ['i64->ptr', out_i]]],
                        [store, i64, op, 0, [load, i64, szp, 0]],
                        [store, i64, op, 8, 33188],
                        [store, i64, op, 16, 0],
                        [ret, 0]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_pal_mkdir",
            [[path, i64], [mode, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[ok, i64, ['call-ext-raw', "CreateDirectoryA", 0, path, 0]]],
                ['if', ['==', ok, 0], [ret, [call, "rt_pal_neg_errno"]], [ret, 0]]
            ]
        ],
        [
            routine,
            "rt_pal_unlink",
            [[path, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[ok, i64, ['call-ext-raw', "DeleteFileA", 0, path]]],
                ['if', ['==', ok, 0], [ret, [call, "rt_pal_neg_errno"]], [ret, 0]]
            ]
        ],
        [
            routine,
            "rt_pal_rename",
            [[src, i64], [dst, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[ok, i64, ['call-ext-raw', "MoveFileExA", 0, src, dst, 1]]],
                ['if', ['==', ok, 0], [ret, [call, "rt_pal_neg_errno"]], [ret, 0]]
            ]
        ],
        [
            routine,
            "rt_pal_getcwd",
            [[buf, i64], [buflen, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[n, i64, ['call-ext-raw', "GetCurrentDirectoryA", 0, buflen, buf]]],
                ['if', ['==', n, 0], [ret, [call, "rt_pal_neg_errno"]], [ret, ['+', n, 1]]]
            ]
        ],
        [
            routine,
            "rt_pal_self_exe",
            [[buf, i64], [buflen, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[n, i64, ['call-ext-raw', "GetModuleFileNameA", 0, 0, buf, buflen]]],
                ['if', ['==', n, 0], [ret, [call, "rt_pal_neg_errno"]], [ret, n]]
            ]
        ],
        [
            routine,
            "rt_pal_readlink",
            [[path, i64], [buf, i64], [buflen, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [ret, -38]
        ],
        [routine, "rt_pal_chmod", [[path, i64], [mode, i64]], '->', [i64], [attrs, noguard], [ret, -38]],
        [
            routine,
            "rt_pal_fcntl_nonblock",
            [[fd, i64], [on, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [ret, -38]
        ],
        [routine, "rt_pal_fcntl_cloexec", [[fd, i64]], '->', [i64], [attrs, noguard], [ret, 0]],
        [routine, "rt_pal_pipe", [[fds_ptr, i64]], '->', [i64], [attrs, noguard], [ret, -38]],
        [
            routine,
            "rt_pal_posix_spawn",
            [[pid_out, i64], [path, i64], [file_actions, i64], [attrp, i64], [argv, i64], [envp, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [ret, -38]
        ],
        [
            routine,
            "rt_pal_clock_ns",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [
                    [fp, ptr, ['i64->ptr', ['+', ['sym-addr', "rt_pal_futex_table"], 1032]]],
                    [freq, i64, [load, i64, fp, 0]]
                ],
                [
                    'if',
                    ['==', freq, 0],
                    [
                        'let',
                        [[fbuf, ptr, [alloca, 8]]],
                        ['call-ext-raw-void', "QueryPerformanceFrequency", 0, ['ptr->i64', fbuf]],
                        ['set!', freq, [load, i64, fbuf, 0]],
                        ['if', ['<=', freq, 0], ['set!', freq, 10000000]],
                        [store, i64, fp, 0, freq]
                    ]
                ],
                [
                    'let',
                    [[cbuf, ptr, [alloca, 8]]],
                    ['call-ext-raw-void', "QueryPerformanceCounter", 0, ['ptr->i64', cbuf]],
                    [
                        'let*',
                        [[cnt, i64, [load, i64, cbuf, 0]], [sec, i64, [sdiv, cnt, freq]], ['rem', i64, [srem, cnt, freq]]],
                        [ret, ['+', ['*', sec, 1000000000], [sdiv, ['*', 'rem', 1000000000], freq]]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_pal_nanosleep",
            [[ns, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[ms, i64, 0]],
                [
                    'if',
                    ['>', ns, 0],
                    [progn, ['set!', ms, [sdiv, ns, 1000000]], ['if', ['==', ms, 0], ['set!', ms, 1]]]
                ],
                ['call-ext-raw-void', "Sleep", 0, ms],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_pal_getrandom",
            [[buf, i64], [n, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[st, i64, ['call-ext-raw', "BCryptGenRandom", 0, 0, buf, n, 2]]],
                ['if', ['==', st, 0], [ret, n], [ret, -5]]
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
            '->',
            [i64],
            [attrs, noguard],
            [ret, ['call-ext-raw', "GetCurrentThreadId", 0]]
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
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[lo, ptr, [alloca, 8]], [hi, ptr, [alloca, 8]]],
                [store, i64, lo, 0, 0],
                ['call-ext-raw-void', "GetCurrentThreadStackLimits", 0, ['ptr->i64', lo], ['ptr->i64', hi]],
                ['let', [[v, i64, [load, i64, lo, 0]]], ['if', ['==', v, 0], [ret, 0], [ret, ['+', v, 65536]]]]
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
                [[lo, ptr, [alloca, 8]], [hi, ptr, [alloca, 8]]],
                [store, i64, lo, 0, 0],
                ['call-ext-raw-void', "GetCurrentThreadStackLimits", 0, ['ptr->i64', lo], ['ptr->i64', hi]],
                ['let', [[v, i64, [load, i64, lo, 0]]], ['if', ['==', v, 0], [ret, 0], [ret, ['+', v, 65536]]]]
            ]
        ],
        [
            routine,
            "rt_pal_thread_spawn",
            [[fn_ptr, i64], [arg, i64], [out_tid, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[tid_buf, ptr, [alloca, 8]]],
                [store, i64, tid_buf, 0, 0],
                [
                    'let',
                    [[h, i64, ['call-ext-raw', "CreateThread", 0, 0, 8388608, fn_ptr, arg, 0, ['ptr->i64', tid_buf]]]],
                    ['if', ['==', h, 0], [ret, [call, "rt_pal_neg_errno"]]],
                    ['if', ['!=', out_tid, 0], [store, i64, ['i64->ptr', out_tid], 0, h]],
                    [ret, 0]
                ]
            ]
        ],
        [
            routine,
            "rt_pal_futex_table_init",
            nil,
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                'let*',
                [[tbl, i64, ['sym-addr', "rt_pal_futex_table"]], [dp, ptr, ['i64->ptr', ['+', tbl, 1024]]]],
                ['if', ['!=', ['load-acq', i64, dp, 0], 0], [ret, 0]],
                [
                    'let',
                    [[srw_base, i64, tbl], [cv_base, i64, ['+', tbl, 512]], [i, i64, 0]],
                    [
                        while,
                        ['<', i, 64],
                        ['call-ext-raw-void', "InitializeSRWLock", 0, ['+', srw_base, ['*', i, 8]]],
                        ['call-ext-raw-void', "InitializeConditionVariable", 0, ['+', cv_base, ['*', i, 8]]],
                        ['set!', i, ['+', i, 1]]
                    ]
                ],
                ['store-rel', i64, dp, 0, 1],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_pal_futex_table_destroy",
            nil,
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            ['store-rel', i64, ['i64->ptr', ['+', ['sym-addr', "rt_pal_futex_table"], 1024]], 0, 0],
            [ret]
        ],
        [
            routine,
            "rt_pal_futex_wait",
            [[addr, i64], [expected, i64], [timeout_ns, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[tbl, i64, ['sym-addr', "rt_pal_futex_table"]]],
                [
                    'if',
                    ['==', ['load-acq', i64, ['i64->ptr', ['+', tbl, 1024]], 0], 0],
                    ['call-void', "rt_pal_futex_table_init"]
                ],
                [
                    'let*',
                    [
                        [b, i64, ['and', ['xor', [shr, addr, 3], [shr, addr, 11]], 63]],
                        [srw, i64, ['+', tbl, ['*', b, 8]]],
                        [cv, i64, ['+', ['+', tbl, 512], ['*', b, 8]]]
                    ],
                    ['call-ext-raw-void', "AcquireSRWLockExclusive", 0, srw],
                    [
                        'let',
                        [[cur, i64, [zext, i64, ['load-acq', i32, ['i64->ptr', addr], 0]]]],
                        [
                            'if',
                            ['!=', cur, ['and', expected, 4294967295]],
                            [progn, ['call-ext-raw-void', "ReleaseSRWLockExclusive", 0, srw], [ret, -11]]
                        ]
                    ],
                    [
                        'let',
                        [[tms, i64, 4294967295]],
                        [
                            'if',
                            ['>', timeout_ns, 0],
                            [progn, ['set!', tms, [sdiv, timeout_ns, 1000000]], ['if', ['==', tms, 0], ['set!', tms, 1]]]
                        ],
                        [
                            'let',
                            [[ok, i64, ['call-ext-raw', "SleepConditionVariableSRW", 0, cv, srw, tms, 0]]],
                            [
                                'if',
                                ['==', ok, 0],
                                [
                                    'let',
                                    [[e, i64, ['call-ext-raw', "GetLastError", 0]]],
                                    ['call-ext-raw-void', "ReleaseSRWLockExclusive", 0, srw],
                                    ['if', ['==', e, 1460], [ret, -110]],
                                    [ret, ['-', 0, [call, "rt_pal_map_os_errno", e]]]
                                ]
                            ],
                            ['call-ext-raw-void', "ReleaseSRWLockExclusive", 0, srw],
                            [ret, 0]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_pal_futex_wake",
            [[addr, i64], [count, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[tbl, i64, ['sym-addr', "rt_pal_futex_table"]]],
                [
                    'if',
                    ['==', ['load-acq', i64, ['i64->ptr', ['+', tbl, 1024]], 0], 0],
                    ['call-void', "rt_pal_futex_table_init"]
                ],
                [
                    'let*',
                    [
                        [b, i64, ['and', ['xor', [shr, addr, 3], [shr, addr, 11]], 63]],
                        [srw, i64, ['+', tbl, ['*', b, 8]]],
                        [cv, i64, ['+', ['+', tbl, 512], ['*', b, 8]]]
                    ],
                    ['call-ext-raw-void', "AcquireSRWLockExclusive", 0, srw],
                    [
                        'if',
                        ['==', count, 1],
                        ['call-ext-raw-void', "WakeConditionVariable", 0, cv],
                        ['call-ext-raw-void', "WakeAllConditionVariable", 0, cv]
                    ],
                    ['call-ext-raw-void', "ReleaseSRWLockExclusive", 0, srw],
                    [ret, count]
                ]
            ]
        ],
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
                    [progn, ['call-ext-raw-void', "WSAStartup", 0, 514, ['+', tbl, 1048]], ['store-rel', i64, sp, 0, 1]]
                ]
            ],
            [ret]
        ],
        [
            routine,
            "rt_win_wsa_neg_errno",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[e, i64, ['call-ext-raw', "WSAGetLastError", 0]]],
                [ret, ['-', 0, [call, "rt_pal_map_os_errno", e]]]
            ]
        ],
        [
            routine,
            "rt_pal_socket",
            [[domain, i64], [stype, i64], [proto, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['call-void', "rt_win_wsa_ensure"],
            [
                'let',
                [[s, i64, ['call-ext-raw', "socket", 0, domain, ['and', stype, 15], proto]]],
                ['if', ['==', s, -1], [ret, [call, "rt_win_wsa_neg_errno"]], [ret, s]]
            ]
        ],
        [
            routine,
            "rt_pal_bind",
            [[fd, i64], [addr, i64], [addrlen, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[rc, i64, ['call-ext-raw', "bind", 0, fd, addr, addrlen]]],
                ['if', ['<', rc, 0], [ret, [call, "rt_win_wsa_neg_errno"]], [ret, 0]]
            ]
        ],
        [
            routine,
            "rt_pal_listen",
            [[fd, i64], [backlog, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[rc, i64, ['call-ext-raw', "listen", 0, fd, backlog]]],
                ['if', ['<', rc, 0], [ret, [call, "rt_win_wsa_neg_errno"]], [ret, 0]]
            ]
        ],
        [
            routine,
            "rt_pal_accept",
            [[fd, i64], [addr, i64], [addrlen_ptr, i64], [flags, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[s, i64, ['call-ext-raw', "accept", 0, fd, addr, addrlen_ptr]]],
                ['if', ['==', s, -1], [ret, [call, "rt_win_wsa_neg_errno"]], [ret, s]]
            ]
        ],
        [
            routine,
            "rt_pal_connect",
            [[fd, i64], [addr, i64], [addrlen, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[rc, i64, ['call-ext-raw', "connect", 0, fd, addr, addrlen]]],
                ['if', ['<', rc, 0], [ret, [call, "rt_win_wsa_neg_errno"]], [ret, 0]]
            ]
        ],
        [
            routine,
            "rt_pal_sendto",
            [[fd, i64], [buf, i64], [n, i64], [flags, i64], [addr, i64], [addrlen, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[rc, i64, ['call-ext-raw', "sendto", 0, fd, buf, n, flags, addr, addrlen]]],
                ['if', ['<', rc, 0], [ret, [call, "rt_win_wsa_neg_errno"]], [ret, rc]]
            ]
        ],
        [
            routine,
            "rt_pal_recvfrom",
            [[fd, i64], [buf, i64], [n, i64], [flags, i64], [addr, i64], [addrlen_ptr, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[rc, i64, ['call-ext-raw', "recvfrom", 0, fd, buf, n, flags, addr, addrlen_ptr]]],
                ['if', ['<', rc, 0], [ret, [call, "rt_win_wsa_neg_errno"]], [ret, rc]]
            ]
        ],
        [
            routine,
            "rt_pal_setsockopt",
            [[fd, i64], [level, i64], [optname, i64], [optval, i64], [optlen, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[wl, i64, ['if', ['==', level, 1], 65535, level]], [wo, i64, optname]],
                ['if', ['and', ['==', level, 1], ['==', optname, 2]], ['set!', wo, 4]],
                [
                    'let',
                    [[rc, i64, ['call-ext-raw', "setsockopt", 0, fd, wl, wo, optval, optlen]]],
                    ['if', ['<', rc, 0], [ret, [call, "rt_win_wsa_neg_errno"]], [ret, 0]]
                ]
            ]
        ],
        [
            routine,
            "rt_pal_getsockopt",
            [[fd, i64], [level, i64], [optname, i64], [optval, i64], [optlen_ptr, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[wl, i64, ['if', ['==', level, 1], 65535, level]], [wo, i64, optname]],
                ['if', ['and', ['==', level, 1], ['==', optname, 4]], ['set!', wo, 4103]],
                [
                    'let',
                    [[rc, i64, ['call-ext-raw', "getsockopt", 0, fd, wl, wo, optval, optlen_ptr]]],
                    ['if', ['<', rc, 0], [ret, [call, "rt_win_wsa_neg_errno"]], [ret, 0]]
                ]
            ]
        ],
        [
            routine,
            "rt_pal_getsockname",
            [[fd, i64], [addr, i64], [addrlen_ptr, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[rc, i64, ['call-ext-raw', "getsockname", 0, fd, addr, addrlen_ptr]]],
                ['if', ['<', rc, 0], [ret, [call, "rt_win_wsa_neg_errno"]], [ret, 0]]
            ]
        ],
        [
            routine,
            "rt_pal_shutdown",
            [[fd, i64], [how, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[rc, i64, ['call-ext-raw', "shutdown", 0, fd, how]]],
                ['if', ['<', rc, 0], [ret, [call, "rt_win_wsa_neg_errno"]], [ret, 0]]
            ]
        ],
        [
            routine,
            "rt_pal_poll",
            [[fds, i64], [nfds, i64], [timeout_ms, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[rc, i64, ['call-ext-raw', "WSAPoll", 0, fds, nfds, timeout_ms]]],
                ['if', ['<', rc, 0], [ret, [call, "rt_win_wsa_neg_errno"]], [ret, rc]]
            ]
        ],
        [
            routine,
            "rt_pal_sys_mmap",
            [[addr, i64], [sz, i64], [prot, i64], [flags, i64], [fd, i64], [off, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['!=', ['and', flags, 32], 0], [ret, [call, "rt_pal_mmap_anon", sz]]],
            [ret, -38]
        ],
        [
            routine,
            "rt_pal_sys_openat",
            [[dirfd, i64], [path, i64], [lfl, i64], [mode, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[pf, i64, ['and', lfl, 3]]],
                ['if', ['!=', ['and', lfl, 64], 0], ['set!', pf, ['or', pf, 4]]],
                ['if', ['!=', ['and', lfl, 512], 0], ['set!', pf, ['or', pf, 8]]],
                ['if', ['!=', ['and', lfl, 1024], 0], ['set!', pf, ['or', pf, 16]]],
                [ret, [call, "rt_pal_open", path, pf, mode]]
            ]
        ],
        [
            routine,
            "rt_pal_sys_getrandom",
            [[buf, i64], [n, i64], [flags, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [ret, [call, "rt_pal_getrandom", buf, n]]
        ],
        [
            routine,
            "rt_pal_sys_clock_gettime",
            [[clk, i64], [ts_i, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[ns, i64, 0]],
                [
                    'if',
                    ['==', clk, 0],
                    [
                        'let',
                        [[ftbuf, ptr, [alloca, 8]]],
                        ['call-ext-raw-void', "GetSystemTimePreciseAsFileTime", 0, ['ptr->i64', ftbuf]],
                        ['set!', ns, ['*', ['-', [load, i64, ftbuf, 0], 116444736000000000], 100]]
                    ],
                    ['set!', ns, [call, "rt_pal_clock_ns"]]
                ],
                [
                    'let',
                    [[tsp, ptr, ['i64->ptr', ts_i]]],
                    [store, i64, tsp, 0, [sdiv, ns, 1000000000]],
                    [store, i64, tsp, 8, [srem, ns, 1000000000]]
                ],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_pal_sys_nanosleep",
            [[req, i64], ['rem', i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [rp, ptr, ['i64->ptr', req]],
                    [ns, i64, ['+', ['*', [load, i64, rp, 0], 1000000000], [load, i64, rp, 8]]]
                ],
                [ret, [call, "rt_pal_nanosleep", ns]]
            ]
        ],
        [
            routine,
            "rt_pal_sys_futex",
            [[addr, i64], [op, i64], [val, i64], [ts_i, i64], [u2, i64], [v3, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[cmd, i64, ['and', op, 127]]],
                [
                    'if',
                    ['==', cmd, 0],
                    [
                        'let',
                        [[tns, i64, 0]],
                        [
                            'if',
                            ['!=', ts_i, 0],
                            [
                                'let',
                                [[tp, ptr, ['i64->ptr', ts_i]]],
                                ['set!', tns, ['+', ['*', [load, i64, tp, 0], 1000000000], [load, i64, tp, 8]]]
                            ]
                        ],
                        [ret, [call, "rt_pal_futex_wait", addr, val, tns]]
                    ]
                ],
                ['if', ['==', cmd, 1], [ret, [call, "rt_pal_futex_wake", addr, val]]],
                [ret, -38]
            ]
        ],
        [
            routine,
            "rt_pal_sys_fcntl",
            [[fd, i64], [cmd, i64], [arg, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [ret, -38]
        ],
        [
            routine,
            "rt_pal_sys_accept4",
            [[fd, i64], [addr, i64], [addrlen, i64], [flags, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [ret, [call, "rt_pal_accept", fd, addr, addrlen, flags]]
        ],
        [
            routine,
            "rt_pal_sys_ppoll",
            [[fds, i64], [nfds, i64], [ts_i, i64], [sm, i64], [ssz, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[ms, i64, -1]],
                [
                    'if',
                    ['!=', ts_i, 0],
                    [
                        'let',
                        [[tp, ptr, ['i64->ptr', ts_i]]],
                        ['set!', ms, ['+', ['*', [load, i64, tp, 0], 1000], [sdiv, [load, i64, tp, 8], 1000000]]]
                    ]
                ],
                [ret, [call, "rt_pal_poll", fds, nfds, ms]]
            ]
        ],
        [routine, "rt_pal_sys_pipe2", [[fds, i64], [flags, i64]], '->', [i64], [attrs, noguard], [ret, -38]],
        [
            routine,
            "rt_pal_sys_mkdirat",
            [[dirfd, i64], [path, i64], [mode, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [ret, [call, "rt_pal_mkdir", path, mode]]
        ],
        [
            routine,
            "rt_pal_sys_unlinkat",
            [[dirfd, i64], [path, i64], [flags, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [ret, [call, "rt_pal_unlink", path]]
        ],
        [
            routine,
            "rt_pal_sys_renameat",
            [[d1, i64], [src, i64], [d2, i64], [dst, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [ret, [call, "rt_pal_rename", src, dst]]
        ],
        [
            routine,
            "rt_pal_sys_readlinkat",
            [[dirfd, i64], [path, i64], [buf, i64], [buflen, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [ret, -38]
        ],
        [routine, "rt_pal_sys_fchmod", [[fd, i64], [mode, i64]], '->', [i64], [attrs, noguard], [ret, -38]],
        [
            routine,
            "rt_pal_sys_fchmodat",
            [[dirfd, i64], [path, i64], [mode, i64], [flags, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [ret, -38]
        ],
        [
            routine,
            "rt_pal_sys_wait4",
            [[pid, i64], [st_ptr, i64], [opts, i64], [ru, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [ret, -38]
        ],
        [routine, "rt_pal_sys_kill", [[pid, i64], [sig, i64]], '->', [i64], [attrs, noguard], [ret, -38]],
        [
            routine,
            "rt_pal_sys_dup3",
            [[oldfd, i64], [newfd, i64], [flags, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [ret, -38]
        ],
        [
            routine,
            "rt_pal_sys_ioctl",
            [[fd, i64], [req, i64], [arg, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [ret, -38]
        ],
        [
            routine,
            "rt_pal_sys_sigaction",
            [[sig, i64], [act, i64], [oldact, i64], [sigsetsize, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [ret, -38]
        ],
        [
            routine,
            "rt_pal_sys_prlimit64",
            [[pid, i64], [res, i64], [newlim, i64], [oldlim, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [ret, -38]
        ],
        [
            routine,
            "rt_pal_sys_getrlimit",
            [[res, i64], [rlim, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [ret, -38]
        ],
        [
            routine,
            "rt_pal_sys_statx",
            [[dirfd, i64], [path, i64], [flags, i64], [mask, i64], [out_buf, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [ret, -38]
        ],
        [
            routine,
            "rt_pal_sys_fstatat",
            [[dirfd, i64], [path, i64], [out_buf, i64], [flags, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [ret, -38]
        ],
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
                    'if',
                    ['!=', frc, 0],
                    [
                        progn,
                        [
                            'call-void',
                            "rt_lib_set_init_err",
                            ['+', ['-', ['val->i64', [data, "rt_d_lib_init_fail"]], 2], 16]
                        ],
                        ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0, -1],
                        [ret, -1]
                    ]
                ]
            ],
            [
                'let',
                [[itc, i64, [call, "rt_lib_alloc_tc_raw", 1]]],
                [
                    'if',
                    ['==', itc, 0],
                    [
                        progn,
                        ['call-void', "rt_pal_futex_table_destroy"],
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
                    [[irc, i64, [call, "rt_lib_run_init_on_tc", itc]]],
                    [
                        'if',
                        ['!=', irc, 0],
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
                                        ['call-void', "rt_pal_munmap_raw", sb, 131072]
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
                'let',
                [[tidx, i64, ['call-ext-raw', "TlsAlloc", 0]]],
                [
                    'if',
                    ['==', ['and', tidx, 4294967295], 4294967295],
                    [
                        progn,
                        [
                            'let',
                            [[sb, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0]]],
                            [
                                'if',
                                ['!=', sb, 0],
                                [
                                    progn,
                                    [store, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0, 0],
                                    ['call-void', "rt_pal_munmap_raw", sb, 131072]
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
                    ]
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
            "rt_lib_attach_tc",
            nil,
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                'if',
                ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0], 1],
                [
                    'let*',
                    [
                        [key, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_lib_tc_key"]], 0]],
                        [tc, i64, ['call-ext-raw', "TlsGetValue", 0, key]]
                    ],
                    ['if', ['!=', tc, 0], [ret, tc]]
                ]
            ],
            ['call-void', "rt_lib_lock_acquire"],
            [
                'let',
                [[st, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0]]],
                [
                    'if',
                    ['==', st, 0],
                    [
                        'let',
                        [[irc, i64, [call, "rt_lib_ensure_init_locked"]]],
                        ['if', ['!=', irc, 0], [progn, ['call-void', "rt_lib_lock_release"], [ret, 0]]]
                    ],
                    [
                        'if',
                        ['!=', st, 1],
                        [
                            progn,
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
                ]
            ],
            [
                'let*',
                [
                    [key, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_lib_tc_key"]], 0]],
                    [tc0, i64, ['call-ext-raw', "TlsGetValue", 0, key]]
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
                        'let',
                        [[ok, i64, ['call-ext-raw', "TlsSetValue", 0, key, tc]]],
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
                'let*',
                [
                    [key, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_lib_tc_key"]], 0]],
                    [tc, i64, ['call-ext-raw', "TlsGetValue", 0, key]]
                ],
                ['if', ['==', tc, 0], [progn, ['call-void', "rt_lib_lock_release"], [ret, 0]]],
                [
                    'if',
                    ['!=', [load, i64, ['i64->ptr', ['+', tc, 70040]], 0], 0],
                    [progn, ['call-void', "rt_lib_lock_release"], [ret, -1]]
                ],
                [
                    'let',
                    [[ok, i64, ['call-ext-raw', "TlsSetValue", 0, key, 0]]],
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
                            ['call-void', "rt_pal_munmap_raw", sb, 131072]
                        ]
                    ]
                ],
                ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_const_frozen"]], 0, 0],
                ['call-void', "rt_lib_free_perm_slabs"],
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
            ['call-void', "rt_lib_lock_acquire"],
            [
                'let',
                [[st, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0]], [res, i64, 0]],
                [
                    'if',
                    ['==', st, 0],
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
                            'let*',
                            [
                                [key, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_lib_tc_key"]], 0]],
                                [tc, i64, ['call-ext-raw', "TlsGetValue", 0, key]]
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

