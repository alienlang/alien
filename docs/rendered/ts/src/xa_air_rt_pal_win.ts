// [Alien pure view (ts) | 2 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name

/** Return static (data ...) forms for the Win32 PAL (all Win32 PAL state lives inside rt_pal_futex_table[0..1559]). */
export function xaAirRtPalWinData(): unknown {
  return null;
}

/** Return Win32 PAL (routine ...) overrides for x86-64-pc-windows-msvc. */
export function xaAirRtPalWinRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_pal_init_fsgsbase",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [sym("ret")]
    ],
    [
      sym("routine"),
      "rt_pal_map_os_errno",
      [[sym("e"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [sym("if"), [sym("=="), sym("e"), 0n], [sym("ret"), 0n]],
      [sym("if"), [sym("or"), [sym("=="), sym("e"), 2n], [sym("=="), sym("e"), 3n]], [sym("ret"), 2n]],
      [sym("if"), [sym("=="), sym("e"), 4n], [sym("ret"), 24n]],
      [sym("if"), [sym("or"), [sym("=="), sym("e"), 5n], [sym("=="), sym("e"), 32n]], [sym("ret"), 13n]],
      [sym("if"), [sym("=="), sym("e"), 6n], [sym("ret"), 9n]],
      [sym("if"), [sym("or"), [sym("=="), sym("e"), 8n], [sym("=="), sym("e"), 14n]], [sym("ret"), 12n]],
      [sym("if"), [sym("=="), sym("e"), 87n], [sym("ret"), 22n]],
      [sym("if"), [sym("or"), [sym("=="), sym("e"), 80n], [sym("=="), sym("e"), 183n]], [sym("ret"), 17n]],
      [
        sym("if"),
        [sym("or"), [sym("=="), sym("e"), 109n], [sym("=="), sym("e"), 232n]],
        [sym("ret"), 32n]
      ],
      [sym("if"), [sym("=="), sym("e"), 145n], [sym("ret"), 39n]],
      [
        sym("if"),
        [
          sym("or"),
          [sym("=="), sym("e"), 258n],
          [sym("=="), sym("e"), 1460n],
          [sym("=="), sym("e"), 10060n]
        ],
        [sym("ret"), 110n]
      ],
      [sym("if"), [sym("=="), sym("e"), 10035n], [sym("ret"), 11n]],
      [sym("if"), [sym("=="), sym("e"), 10036n], [sym("ret"), 115n]],
      [sym("if"), [sym("=="), sym("e"), 10048n], [sym("ret"), 98n]],
      [sym("if"), [sym("=="), sym("e"), 10054n], [sym("ret"), 104n]],
      [sym("if"), [sym("=="), sym("e"), 10061n], [sym("ret"), 111n]],
      [sym("ret"), 5n]
    ],
    [
      sym("routine"),
      "rt_pal_neg_errno",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("e"), sym("i64"), [sym("call-ext-raw"), "GetLastError", 0n]]],
        [sym("ret"), [sym("-"), 0n, [sym("call"), "rt_pal_map_os_errno", sym("e")]]]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_neg_errno_raw",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("let"),
        [[sym("e"), sym("i64"), [sym("call-ext-raw"), "GetLastError", 0n]]],
        [sym("ret"), [sym("-"), 0n, [sym("call"), "rt_pal_map_os_errno", sym("e")]]]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_mmap_anon",
      [[sym("sz"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("p"), sym("i64"), [sym("call-ext-raw"), "VirtualAlloc", 0n, 0n, sym("sz"), 12288n, 4n]]],
        [sym("if"), [sym("=="), sym("p"), 0n], [sym("ret"), -12n], [sym("ret"), sym("p")]]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_mmap_anon_raw",
      [[sym("sz"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("let"),
        [[sym("p"), sym("i64"), [sym("call-ext-raw"), "VirtualAlloc", 0n, 0n, sym("sz"), 12288n, 4n]]],
        [sym("if"), [sym("=="), sym("p"), 0n], [sym("ret"), -12n], [sym("ret"), sym("p")]]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_munmap",
      [[sym("addr"), sym("i64")], [sym("sz"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("ok"), sym("i64"), [sym("call-ext-raw"), "VirtualFree", 0n, sym("addr"), 0n, 32768n]]],
        [
          sym("if"),
          [sym("=="), sym("ok"), 0n],
          [sym("ret"), [sym("call"), "rt_pal_neg_errno"]],
          [sym("ret"), 0n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_munmap_raw",
      [[sym("addr"), sym("i64")], [sym("sz"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("let"),
        [[sym("ok"), sym("i64"), [sym("call-ext-raw"), "VirtualFree", 0n, sym("addr"), 0n, 32768n]]],
        [
          sym("if"),
          [sym("=="), sym("ok"), 0n],
          [sym("ret"), [sym("call"), "rt_pal_neg_errno_raw"]],
          [sym("ret"), 0n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_mprotect",
      [[sym("addr"), sym("i64")], [sym("sz"), sym("i64")], [sym("prot"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("wp"), sym("i64"), 1n], [sym("oldp"), sym("ptr"), [sym("alloca"), 8n]]],
        [sym("if"), [sym("=="), sym("prot"), 1n], [sym("set!"), sym("wp"), 2n]],
        [sym("if"), [sym("=="), sym("prot"), 3n], [sym("set!"), sym("wp"), 4n]],
        [sym("if"), [sym("=="), sym("prot"), 5n], [sym("set!"), sym("wp"), 32n]],
        [sym("if"), [sym("=="), sym("prot"), 7n], [sym("set!"), sym("wp"), 64n]],
        [
          sym("let"),
          [
            [
              sym("ok"),
              sym("i64"),
              [
                sym("call-ext-raw"),
                "VirtualProtect",
                0n,
                sym("addr"),
                sym("sz"),
                sym("wp"),
                [sym("ptr->i64"), sym("oldp")]
              ]
            ]
          ],
          [
            sym("if"),
            [sym("=="), sym("ok"), 0n],
            [sym("ret"), [sym("call"), "rt_pal_neg_errno"]],
            [sym("ret"), 0n]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_mmap_file_ro",
      [[sym("fd"), sym("i64")], [sym("sz"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), -38n]
    ],
    [
      sym("routine"),
      "rt_pal_jit_wx",
      [[sym("write_p"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("ret")]
    ],
    [
      sym("routine"),
      "rt_win_fd_to_handle",
      [[sym("fd"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("if"),
        [sym("=="), sym("fd"), 0n],
        [sym("ret"), [sym("call-ext-raw"), "GetStdHandle", 0n, -10n]]
      ],
      [
        sym("if"),
        [sym("=="), sym("fd"), 1n],
        [sym("ret"), [sym("call-ext-raw"), "GetStdHandle", 0n, -11n]]
      ],
      [
        sym("if"),
        [sym("=="), sym("fd"), 2n],
        [sym("ret"), [sym("call-ext-raw"), "GetStdHandle", 0n, -12n]]
      ],
      [sym("ret"), sym("fd")]
    ],
    [
      sym("routine"),
      "rt_pal_open",
      [[sym("path"), sym("i64")], [sym("pal_flags"), sym("i64")], [sym("mode"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("amode"), sym("i64"), [sym("and"), sym("pal_flags"), 3n]],
          [sym("access"), sym("i64"), 2147483648n],
          [sym("disp"), sym("i64"), 3n]
        ],
        [sym("if"), [sym("=="), sym("amode"), 1n], [sym("set!"), sym("access"), 1073741824n]],
        [sym("if"), [sym("=="), sym("amode"), 2n], [sym("set!"), sym("access"), 3221225472n]],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("pal_flags"), 16n], 0n],
          [sym("set!"), sym("access"), [sym("or"), sym("access"), 4n]]
        ],
        [
          sym("let"),
          [
            [sym("creat"), sym("i64"), [sym("and"), sym("pal_flags"), 4n]],
            [sym("trunc_f"), sym("i64"), [sym("and"), sym("pal_flags"), 8n]]
          ],
          [
            sym("if"),
            [sym("and"), [sym("!="), sym("creat"), 0n], [sym("!="), sym("trunc_f"), 0n]],
            [sym("set!"), sym("disp"), 2n],
            [
              sym("if"),
              [sym("!="), sym("creat"), 0n],
              [sym("set!"), sym("disp"), 4n],
              [sym("if"), [sym("!="), sym("trunc_f"), 0n], [sym("set!"), sym("disp"), 5n]]
            ]
          ]
        ],
        [
          sym("let"),
          [
            [
              sym("h"),
              sym("i64"),
              [sym("call-ext-raw"), "CreateFileA", 0n, sym("path"), sym("access"), 7n, 0n, sym("disp"), 128n, 0n]
            ]
          ],
          [
            sym("if"),
            [sym("=="), sym("h"), -1n],
            [sym("ret"), [sym("call"), "rt_pal_neg_errno"]],
            [sym("ret"), sym("h")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_close",
      [[sym("fd"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("ok"), sym("i64"), [sym("call-ext-raw"), "CloseHandle", 0n, sym("fd")]]],
        [
          sym("if"),
          [sym("=="), sym("ok"), 0n],
          [sym("ret"), [sym("call"), "rt_pal_neg_errno"]],
          [sym("ret"), 0n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_read",
      [[sym("fd"), sym("i64")], [sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("h"), sym("i64"), [sym("call"), "rt_win_fd_to_handle", sym("fd")]],
          [sym("nr"), sym("ptr"), [sym("alloca"), 8n]],
          [sym("cnt"), sym("i64"), sym("n")]
        ],
        [sym("if"), [sym(">"), sym("cnt"), 2147483647n], [sym("set!"), sym("cnt"), 2147483647n]],
        [sym("store"), sym("i64"), sym("nr"), 0n, 0n],
        [
          sym("let"),
          [
            [
              sym("ok"),
              sym("i64"),
              [
                sym("call-ext-raw"),
                "ReadFile",
                0n,
                sym("h"),
                sym("buf"),
                sym("cnt"),
                [sym("ptr->i64"), sym("nr")],
                0n
              ]
            ]
          ],
          [
            sym("if"),
            [sym("=="), sym("ok"), 0n],
            [
              sym("let"),
              [[sym("e"), sym("i64"), [sym("call-ext-raw"), "GetLastError", 0n]]],
              [sym("if"), [sym("=="), sym("e"), 109n], [sym("ret"), 0n]],
              [sym("ret"), [sym("-"), 0n, [sym("call"), "rt_pal_map_os_errno", sym("e")]]]
            ]
          ],
          [sym("ret"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("nr"), 0n]]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_write",
      [[sym("fd"), sym("i64")], [sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("h"), sym("i64"), [sym("call"), "rt_win_fd_to_handle", sym("fd")]],
          [sym("nw"), sym("ptr"), [sym("alloca"), 8n]],
          [sym("cnt"), sym("i64"), sym("n")]
        ],
        [sym("if"), [sym(">"), sym("cnt"), 2147483647n], [sym("set!"), sym("cnt"), 2147483647n]],
        [sym("store"), sym("i64"), sym("nw"), 0n, 0n],
        [
          sym("let"),
          [
            [
              sym("ok"),
              sym("i64"),
              [
                sym("call-ext-raw"),
                "WriteFile",
                0n,
                sym("h"),
                sym("buf"),
                sym("cnt"),
                [sym("ptr->i64"), sym("nw")],
                0n
              ]
            ]
          ],
          [sym("if"), [sym("=="), sym("ok"), 0n], [sym("ret"), [sym("call"), "rt_pal_neg_errno"]]],
          [sym("ret"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("nw"), 0n]]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_stat",
      [[sym("path"), sym("i64")], [sym("nofollow"), sym("i64")], [sym("out_i"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("fad"), sym("ptr"), [sym("alloca"), 40n]]],
        [
          sym("let"),
          [
            [
              sym("ok"),
              sym("i64"),
              [sym("call-ext-raw"), "GetFileAttributesExA", 0n, sym("path"), 0n, [sym("ptr->i64"), sym("fad")]]
            ]
          ],
          [sym("if"), [sym("=="), sym("ok"), 0n], [sym("ret"), [sym("call"), "rt_pal_neg_errno"]]],
          [
            sym("let*"),
            [
              [sym("attrs"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("fad"), 0n]]],
              [sym("sz_hi"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("fad"), 28n]]],
              [sym("sz_lo"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("fad"), 32n]]],
              [sym("sz"), sym("i64"), [sym("or"), [sym("shl"), sym("sz_hi"), 32n], sym("sz_lo")]],
              [sym("ft_lo"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("fad"), 20n]]],
              [sym("ft_hi"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("fad"), 24n]]],
              [sym("ft"), sym("i64"), [sym("or"), [sym("shl"), sym("ft_hi"), 32n], sym("ft_lo")]],
              [sym("unix_100ns"), sym("i64"), [sym("-"), sym("ft"), 116444736000000000n]],
              [sym("mtime_ns"), sym("i64"), [sym("*"), sym("unix_100ns"), 100n]],
              [
                sym("mode"),
                sym("i64"),
                [sym("if"), [sym("!="), [sym("and"), sym("attrs"), 16n], 0n], 16877n, 33188n]
              ],
              [sym("op"), sym("ptr"), [sym("i64->ptr"), sym("out_i")]]
            ],
            [sym("store"), sym("i64"), sym("op"), 0n, sym("sz")],
            [sym("store"), sym("i64"), sym("op"), 8n, sym("mode")],
            [sym("store"), sym("i64"), sym("op"), 16n, sym("mtime_ns")],
            [sym("ret"), 0n]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_fstat",
      [[sym("fd"), sym("i64")], [sym("out_i"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("h"), sym("i64"), [sym("call"), "rt_win_fd_to_handle", sym("fd")]],
          [sym("szp"), sym("ptr"), [sym("alloca"), 8n]]
        ],
        [sym("store"), sym("i64"), sym("szp"), 0n, 0n],
        [
          sym("let"),
          [
            [
              sym("ok"),
              sym("i64"),
              [sym("call-ext-raw"), "GetFileSizeEx", 0n, sym("h"), [sym("ptr->i64"), sym("szp")]]
            ]
          ],
          [sym("if"), [sym("=="), sym("ok"), 0n], [sym("ret"), [sym("call"), "rt_pal_neg_errno"]]],
          [
            sym("let"),
            [[sym("op"), sym("ptr"), [sym("i64->ptr"), sym("out_i")]]],
            [sym("store"), sym("i64"), sym("op"), 0n, [sym("load"), sym("i64"), sym("szp"), 0n]],
            [sym("store"), sym("i64"), sym("op"), 8n, 33188n],
            [sym("store"), sym("i64"), sym("op"), 16n, 0n],
            [sym("ret"), 0n]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_mkdir",
      [[sym("path"), sym("i64")], [sym("mode"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("ok"), sym("i64"), [sym("call-ext-raw"), "CreateDirectoryA", 0n, sym("path"), 0n]]],
        [
          sym("if"),
          [sym("=="), sym("ok"), 0n],
          [sym("ret"), [sym("call"), "rt_pal_neg_errno"]],
          [sym("ret"), 0n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_unlink",
      [[sym("path"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("ok"), sym("i64"), [sym("call-ext-raw"), "DeleteFileA", 0n, sym("path")]]],
        [
          sym("if"),
          [sym("=="), sym("ok"), 0n],
          [sym("ret"), [sym("call"), "rt_pal_neg_errno"]],
          [sym("ret"), 0n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_rename",
      [[sym("src"), sym("i64")], [sym("dst"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("ok"), sym("i64"), [sym("call-ext-raw"), "MoveFileExA", 0n, sym("src"), sym("dst"), 1n]]],
        [
          sym("if"),
          [sym("=="), sym("ok"), 0n],
          [sym("ret"), [sym("call"), "rt_pal_neg_errno"]],
          [sym("ret"), 0n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_getcwd",
      [[sym("buf"), sym("i64")], [sym("buflen"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("n"), sym("i64"), [sym("call-ext-raw"), "GetCurrentDirectoryA", 0n, sym("buflen"), sym("buf")]]],
        [
          sym("if"),
          [sym("=="), sym("n"), 0n],
          [sym("ret"), [sym("call"), "rt_pal_neg_errno"]],
          [sym("ret"), [sym("+"), sym("n"), 1n]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_self_exe",
      [[sym("buf"), sym("i64")], [sym("buflen"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [
            sym("n"),
            sym("i64"),
            [sym("call-ext-raw"), "GetModuleFileNameA", 0n, 0n, sym("buf"), sym("buflen")]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("n"), 0n],
          [sym("ret"), [sym("call"), "rt_pal_neg_errno"]],
          [sym("ret"), sym("n")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_readlink",
      [[sym("path"), sym("i64")], [sym("buf"), sym("i64")], [sym("buflen"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), -38n]
    ],
    [
      sym("routine"),
      "rt_pal_chmod",
      [[sym("path"), sym("i64")], [sym("mode"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), -38n]
    ],
    [
      sym("routine"),
      "rt_pal_fcntl_nonblock",
      [[sym("fd"), sym("i64")], [sym("on"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), -38n]
    ],
    [
      sym("routine"),
      "rt_pal_fcntl_cloexec",
      [[sym("fd"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), 0n]
    ],
    [
      sym("routine"),
      "rt_pal_pipe",
      [[sym("fds_ptr"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), -38n]
    ],
    [
      sym("routine"),
      "rt_pal_posix_spawn",
      [
        [sym("pid_out"), sym("i64")],
        [sym("path"), sym("i64")],
        [sym("file_actions"), sym("i64")],
        [sym("attrp"), sym("i64")],
        [sym("argv"), sym("i64")],
        [sym("envp"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), -38n]
    ],
    [
      sym("routine"),
      "rt_pal_clock_ns",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [
            sym("fp"),
            sym("ptr"),
            [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "rt_pal_futex_table"], 1032n]]
          ],
          [sym("freq"), sym("i64"), [sym("load"), sym("i64"), sym("fp"), 0n]]
        ],
        [
          sym("if"),
          [sym("=="), sym("freq"), 0n],
          [
            sym("let"),
            [[sym("fbuf"), sym("ptr"), [sym("alloca"), 8n]]],
            [sym("call-ext-raw-void"), "QueryPerformanceFrequency", 0n, [sym("ptr->i64"), sym("fbuf")]],
            [sym("set!"), sym("freq"), [sym("load"), sym("i64"), sym("fbuf"), 0n]],
            [sym("if"), [sym("<="), sym("freq"), 0n], [sym("set!"), sym("freq"), 10000000n]],
            [sym("store"), sym("i64"), sym("fp"), 0n, sym("freq")]
          ]
        ],
        [
          sym("let"),
          [[sym("cbuf"), sym("ptr"), [sym("alloca"), 8n]]],
          [sym("call-ext-raw-void"), "QueryPerformanceCounter", 0n, [sym("ptr->i64"), sym("cbuf")]],
          [
            sym("let*"),
            [
              [sym("cnt"), sym("i64"), [sym("load"), sym("i64"), sym("cbuf"), 0n]],
              [sym("sec"), sym("i64"), [sym("sdiv"), sym("cnt"), sym("freq")]],
              [sym("rem"), sym("i64"), [sym("srem"), sym("cnt"), sym("freq")]]
            ],
            [
              sym("ret"),
              [
                sym("+"),
                [sym("*"), sym("sec"), 1000000000n],
                [sym("sdiv"), [sym("*"), sym("rem"), 1000000000n], sym("freq")]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_nanosleep",
      [[sym("ns"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("ms"), sym("i64"), 0n]],
        [
          sym("if"),
          [sym(">"), sym("ns"), 0n],
          [
            sym("progn"),
            [sym("set!"), sym("ms"), [sym("sdiv"), sym("ns"), 1000000n]],
            [sym("if"), [sym("=="), sym("ms"), 0n], [sym("set!"), sym("ms"), 1n]]
          ]
        ],
        [sym("call-ext-raw-void"), "Sleep", 0n, sym("ms")],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_getrandom",
      [[sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("st"), sym("i64"), [sym("call-ext-raw"), "BCryptGenRandom", 0n, 0n, sym("buf"), sym("n"), 2n]]],
        [sym("if"), [sym("=="), sym("st"), 0n], [sym("ret"), sym("n")], [sym("ret"), -5n]]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_exit",
      [[sym("code"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("call-ext-raw-void"), "ExitProcess", 0n, sym("code")],
      [sym("ret")]
    ],
    [
      sym("routine"),
      "rt_pal_tid",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), [sym("call-ext-raw"), "GetCurrentThreadId", 0n]]
    ],
    [
      sym("routine"),
      "rt_pal_sched_yield",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("call-ext-raw-void"), "SwitchToThread", 0n],
      [sym("ret")]
    ],
    [
      sym("routine"),
      "rt_pal_stack_limit",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("lo"), sym("ptr"), [sym("alloca"), 8n]], [sym("hi"), sym("ptr"), [sym("alloca"), 8n]]],
        [sym("store"), sym("i64"), sym("lo"), 0n, 0n],
        [
          sym("call-ext-raw-void"),
          "GetCurrentThreadStackLimits",
          0n,
          [sym("ptr->i64"), sym("lo")],
          [sym("ptr->i64"), sym("hi")]
        ],
        [
          sym("let"),
          [[sym("v"), sym("i64"), [sym("load"), sym("i64"), sym("lo"), 0n]]],
          [sym("if"), [sym("=="), sym("v"), 0n], [sym("ret"), 0n], [sym("ret"), [sym("+"), sym("v"), 65536n]]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_stack_limit_raw",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("let"),
        [[sym("lo"), sym("ptr"), [sym("alloca"), 8n]], [sym("hi"), sym("ptr"), [sym("alloca"), 8n]]],
        [sym("store"), sym("i64"), sym("lo"), 0n, 0n],
        [
          sym("call-ext-raw-void"),
          "GetCurrentThreadStackLimits",
          0n,
          [sym("ptr->i64"), sym("lo")],
          [sym("ptr->i64"), sym("hi")]
        ],
        [
          sym("let"),
          [[sym("v"), sym("i64"), [sym("load"), sym("i64"), sym("lo"), 0n]]],
          [sym("if"), [sym("=="), sym("v"), 0n], [sym("ret"), 0n], [sym("ret"), [sym("+"), sym("v"), 65536n]]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_thread_spawn",
      [[sym("fn_ptr"), sym("i64")], [sym("arg"), sym("i64")], [sym("out_tid"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("tid_buf"), sym("ptr"), [sym("alloca"), 8n]]],
        [sym("store"), sym("i64"), sym("tid_buf"), 0n, 0n],
        [
          sym("let"),
          [
            [
              sym("h"),
              sym("i64"),
              [
                sym("call-ext-raw"),
                "CreateThread",
                0n,
                0n,
                8388608n,
                sym("fn_ptr"),
                sym("arg"),
                0n,
                [sym("ptr->i64"), sym("tid_buf")]
              ]
            ]
          ],
          [sym("if"), [sym("=="), sym("h"), 0n], [sym("ret"), [sym("call"), "rt_pal_neg_errno"]]],
          [
            sym("if"),
            [sym("!="), sym("out_tid"), 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("out_tid")], 0n, sym("h")]
          ],
          [sym("ret"), 0n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_futex_table_init",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("let*"),
        [
          [sym("tbl"), sym("i64"), [sym("sym-addr"), "rt_pal_futex_table"]],
          [sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("tbl"), 1024n]]]
        ],
        [sym("if"), [sym("!="), [sym("load-acq"), sym("i64"), sym("dp"), 0n], 0n], [sym("ret"), 0n]],
        [
          sym("let"),
          [
            [sym("srw_base"), sym("i64"), sym("tbl")],
            [sym("cv_base"), sym("i64"), [sym("+"), sym("tbl"), 512n]],
            [sym("i"), sym("i64"), 0n]
          ],
          [
            sym("while"),
            [sym("<"), sym("i"), 64n],
            [
              sym("call-ext-raw-void"),
              "InitializeSRWLock",
              0n,
              [sym("+"), sym("srw_base"), [sym("*"), sym("i"), 8n]]
            ],
            [
              sym("call-ext-raw-void"),
              "InitializeConditionVariable",
              0n,
              [sym("+"), sym("cv_base"), [sym("*"), sym("i"), 8n]]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ]
        ],
        [sym("store-rel"), sym("i64"), sym("dp"), 0n, 1n],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_futex_table_destroy",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("store-rel"),
        sym("i64"),
        [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "rt_pal_futex_table"], 1024n]],
        0n,
        0n
      ],
      [sym("ret")]
    ],
    [
      sym("routine"),
      "rt_pal_futex_wait",
      [[sym("addr"), sym("i64")], [sym("expected"), sym("i64")], [sym("timeout_ns"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("tbl"), sym("i64"), [sym("sym-addr"), "rt_pal_futex_table"]]],
        [
          sym("if"),
          [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tbl"), 1024n]], 0n], 0n],
          [sym("call-void"), "rt_pal_futex_table_init"]
        ],
        [
          sym("let*"),
          [
            [
              sym("b"),
              sym("i64"),
              [sym("and"), [sym("xor"), [sym("shr"), sym("addr"), 3n], [sym("shr"), sym("addr"), 11n]], 63n]
            ],
            [sym("srw"), sym("i64"), [sym("+"), sym("tbl"), [sym("*"), sym("b"), 8n]]],
            [sym("cv"), sym("i64"), [sym("+"), [sym("+"), sym("tbl"), 512n], [sym("*"), sym("b"), 8n]]]
          ],
          [sym("call-ext-raw-void"), "AcquireSRWLockExclusive", 0n, sym("srw")],
          [
            sym("let"),
            [
              [
                sym("cur"),
                sym("i64"),
                [sym("zext"), sym("i64"), [sym("load-acq"), sym("i32"), [sym("i64->ptr"), sym("addr")], 0n]]
              ]
            ],
            [
              sym("if"),
              [sym("!="), sym("cur"), [sym("and"), sym("expected"), 4294967295n]],
              [
                sym("progn"),
                [sym("call-ext-raw-void"), "ReleaseSRWLockExclusive", 0n, sym("srw")],
                [sym("ret"), -11n]
              ]
            ]
          ],
          [
            sym("let"),
            [[sym("tms"), sym("i64"), 4294967295n]],
            [
              sym("if"),
              [sym(">"), sym("timeout_ns"), 0n],
              [
                sym("progn"),
                [sym("set!"), sym("tms"), [sym("sdiv"), sym("timeout_ns"), 1000000n]],
                [sym("if"), [sym("=="), sym("tms"), 0n], [sym("set!"), sym("tms"), 1n]]
              ]
            ],
            [
              sym("let"),
              [
                [
                  sym("ok"),
                  sym("i64"),
                  [sym("call-ext-raw"), "SleepConditionVariableSRW", 0n, sym("cv"), sym("srw"), sym("tms"), 0n]
                ]
              ],
              [
                sym("if"),
                [sym("=="), sym("ok"), 0n],
                [
                  sym("let"),
                  [[sym("e"), sym("i64"), [sym("call-ext-raw"), "GetLastError", 0n]]],
                  [sym("call-ext-raw-void"), "ReleaseSRWLockExclusive", 0n, sym("srw")],
                  [sym("if"), [sym("=="), sym("e"), 1460n], [sym("ret"), -110n]],
                  [sym("ret"), [sym("-"), 0n, [sym("call"), "rt_pal_map_os_errno", sym("e")]]]
                ]
              ],
              [sym("call-ext-raw-void"), "ReleaseSRWLockExclusive", 0n, sym("srw")],
              [sym("ret"), 0n]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_futex_wake",
      [[sym("addr"), sym("i64")], [sym("count"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("tbl"), sym("i64"), [sym("sym-addr"), "rt_pal_futex_table"]]],
        [
          sym("if"),
          [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tbl"), 1024n]], 0n], 0n],
          [sym("call-void"), "rt_pal_futex_table_init"]
        ],
        [
          sym("let*"),
          [
            [
              sym("b"),
              sym("i64"),
              [sym("and"), [sym("xor"), [sym("shr"), sym("addr"), 3n], [sym("shr"), sym("addr"), 11n]], 63n]
            ],
            [sym("srw"), sym("i64"), [sym("+"), sym("tbl"), [sym("*"), sym("b"), 8n]]],
            [sym("cv"), sym("i64"), [sym("+"), [sym("+"), sym("tbl"), 512n], [sym("*"), sym("b"), 8n]]]
          ],
          [sym("call-ext-raw-void"), "AcquireSRWLockExclusive", 0n, sym("srw")],
          [
            sym("if"),
            [sym("=="), sym("count"), 1n],
            [sym("call-ext-raw-void"), "WakeConditionVariable", 0n, sym("cv")],
            [sym("call-ext-raw-void"), "WakeAllConditionVariable", 0n, sym("cv")]
          ],
          [sym("call-ext-raw-void"), "ReleaseSRWLockExclusive", 0n, sym("srw")],
          [sym("ret"), sym("count")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_win_wsa_ensure",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("tbl"), sym("i64"), [sym("sym-addr"), "rt_pal_futex_table"]],
          [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("tbl"), 1040n]]]
        ],
        [
          sym("if"),
          [sym("=="), [sym("load-acq"), sym("i64"), sym("sp"), 0n], 0n],
          [
            sym("progn"),
            [sym("call-ext-raw-void"), "WSAStartup", 0n, 514n, [sym("+"), sym("tbl"), 1048n]],
            [sym("store-rel"), sym("i64"), sym("sp"), 0n, 1n]
          ]
        ]
      ],
      [sym("ret")]
    ],
    [
      sym("routine"),
      "rt_win_wsa_neg_errno",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("e"), sym("i64"), [sym("call-ext-raw"), "WSAGetLastError", 0n]]],
        [sym("ret"), [sym("-"), 0n, [sym("call"), "rt_pal_map_os_errno", sym("e")]]]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_socket",
      [[sym("domain"), sym("i64")], [sym("stype"), sym("i64")], [sym("proto"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("call-void"), "rt_win_wsa_ensure"],
      [
        sym("let"),
        [
          [
            sym("s"),
            sym("i64"),
            [sym("call-ext-raw"), "socket", 0n, sym("domain"), [sym("and"), sym("stype"), 15n], sym("proto")]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("s"), -1n],
          [sym("ret"), [sym("call"), "rt_win_wsa_neg_errno"]],
          [sym("ret"), sym("s")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_bind",
      [[sym("fd"), sym("i64")], [sym("addr"), sym("i64")], [sym("addrlen"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("rc"), sym("i64"), [sym("call-ext-raw"), "bind", 0n, sym("fd"), sym("addr"), sym("addrlen")]]],
        [
          sym("if"),
          [sym("<"), sym("rc"), 0n],
          [sym("ret"), [sym("call"), "rt_win_wsa_neg_errno"]],
          [sym("ret"), 0n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_listen",
      [[sym("fd"), sym("i64")], [sym("backlog"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("rc"), sym("i64"), [sym("call-ext-raw"), "listen", 0n, sym("fd"), sym("backlog")]]],
        [
          sym("if"),
          [sym("<"), sym("rc"), 0n],
          [sym("ret"), [sym("call"), "rt_win_wsa_neg_errno"]],
          [sym("ret"), 0n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_accept",
      [
        [sym("fd"), sym("i64")],
        [sym("addr"), sym("i64")],
        [sym("addrlen_ptr"), sym("i64")],
        [sym("flags"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [
            sym("s"),
            sym("i64"),
            [sym("call-ext-raw"), "accept", 0n, sym("fd"), sym("addr"), sym("addrlen_ptr")]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("s"), -1n],
          [sym("ret"), [sym("call"), "rt_win_wsa_neg_errno"]],
          [sym("ret"), sym("s")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_connect",
      [[sym("fd"), sym("i64")], [sym("addr"), sym("i64")], [sym("addrlen"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [
            sym("rc"),
            sym("i64"),
            [sym("call-ext-raw"), "connect", 0n, sym("fd"), sym("addr"), sym("addrlen")]
          ]
        ],
        [
          sym("if"),
          [sym("<"), sym("rc"), 0n],
          [sym("ret"), [sym("call"), "rt_win_wsa_neg_errno"]],
          [sym("ret"), 0n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_sendto",
      [
        [sym("fd"), sym("i64")],
        [sym("buf"), sym("i64")],
        [sym("n"), sym("i64")],
        [sym("flags"), sym("i64")],
        [sym("addr"), sym("i64")],
        [sym("addrlen"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [
            sym("rc"),
            sym("i64"),
            [
              sym("call-ext-raw"),
              "sendto",
              0n,
              sym("fd"),
              sym("buf"),
              sym("n"),
              sym("flags"),
              sym("addr"),
              sym("addrlen")
            ]
          ]
        ],
        [
          sym("if"),
          [sym("<"), sym("rc"), 0n],
          [sym("ret"), [sym("call"), "rt_win_wsa_neg_errno"]],
          [sym("ret"), sym("rc")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_recvfrom",
      [
        [sym("fd"), sym("i64")],
        [sym("buf"), sym("i64")],
        [sym("n"), sym("i64")],
        [sym("flags"), sym("i64")],
        [sym("addr"), sym("i64")],
        [sym("addrlen_ptr"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [
            sym("rc"),
            sym("i64"),
            [
              sym("call-ext-raw"),
              "recvfrom",
              0n,
              sym("fd"),
              sym("buf"),
              sym("n"),
              sym("flags"),
              sym("addr"),
              sym("addrlen_ptr")
            ]
          ]
        ],
        [
          sym("if"),
          [sym("<"), sym("rc"), 0n],
          [sym("ret"), [sym("call"), "rt_win_wsa_neg_errno"]],
          [sym("ret"), sym("rc")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_setsockopt",
      [
        [sym("fd"), sym("i64")],
        [sym("level"), sym("i64")],
        [sym("optname"), sym("i64")],
        [sym("optval"), sym("i64")],
        [sym("optlen"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("wl"), sym("i64"), [sym("if"), [sym("=="), sym("level"), 1n], 65535n, sym("level")]],
          [sym("wo"), sym("i64"), sym("optname")]
        ],
        [
          sym("if"),
          [sym("and"), [sym("=="), sym("level"), 1n], [sym("=="), sym("optname"), 2n]],
          [sym("set!"), sym("wo"), 4n]
        ],
        [
          sym("let"),
          [
            [
              sym("rc"),
              sym("i64"),
              [
                sym("call-ext-raw"),
                "setsockopt",
                0n,
                sym("fd"),
                sym("wl"),
                sym("wo"),
                sym("optval"),
                sym("optlen")
              ]
            ]
          ],
          [
            sym("if"),
            [sym("<"), sym("rc"), 0n],
            [sym("ret"), [sym("call"), "rt_win_wsa_neg_errno"]],
            [sym("ret"), 0n]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_getsockopt",
      [
        [sym("fd"), sym("i64")],
        [sym("level"), sym("i64")],
        [sym("optname"), sym("i64")],
        [sym("optval"), sym("i64")],
        [sym("optlen_ptr"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("wl"), sym("i64"), [sym("if"), [sym("=="), sym("level"), 1n], 65535n, sym("level")]],
          [sym("wo"), sym("i64"), sym("optname")]
        ],
        [
          sym("if"),
          [sym("and"), [sym("=="), sym("level"), 1n], [sym("=="), sym("optname"), 4n]],
          [sym("set!"), sym("wo"), 4103n]
        ],
        [
          sym("let"),
          [
            [
              sym("rc"),
              sym("i64"),
              [
                sym("call-ext-raw"),
                "getsockopt",
                0n,
                sym("fd"),
                sym("wl"),
                sym("wo"),
                sym("optval"),
                sym("optlen_ptr")
              ]
            ]
          ],
          [
            sym("if"),
            [sym("<"), sym("rc"), 0n],
            [sym("ret"), [sym("call"), "rt_win_wsa_neg_errno"]],
            [sym("ret"), 0n]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_getsockname",
      [[sym("fd"), sym("i64")], [sym("addr"), sym("i64")], [sym("addrlen_ptr"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [
            sym("rc"),
            sym("i64"),
            [sym("call-ext-raw"), "getsockname", 0n, sym("fd"), sym("addr"), sym("addrlen_ptr")]
          ]
        ],
        [
          sym("if"),
          [sym("<"), sym("rc"), 0n],
          [sym("ret"), [sym("call"), "rt_win_wsa_neg_errno"]],
          [sym("ret"), 0n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_shutdown",
      [[sym("fd"), sym("i64")], [sym("how"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("rc"), sym("i64"), [sym("call-ext-raw"), "shutdown", 0n, sym("fd"), sym("how")]]],
        [
          sym("if"),
          [sym("<"), sym("rc"), 0n],
          [sym("ret"), [sym("call"), "rt_win_wsa_neg_errno"]],
          [sym("ret"), 0n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_poll",
      [[sym("fds"), sym("i64")], [sym("nfds"), sym("i64")], [sym("timeout_ms"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [
            sym("rc"),
            sym("i64"),
            [sym("call-ext-raw"), "WSAPoll", 0n, sym("fds"), sym("nfds"), sym("timeout_ms")]
          ]
        ],
        [
          sym("if"),
          [sym("<"), sym("rc"), 0n],
          [sym("ret"), [sym("call"), "rt_win_wsa_neg_errno"]],
          [sym("ret"), sym("rc")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_sys_mmap",
      [
        [sym("addr"), sym("i64")],
        [sym("sz"), sym("i64")],
        [sym("prot"), sym("i64")],
        [sym("flags"), sym("i64")],
        [sym("fd"), sym("i64")],
        [sym("off"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("!="), [sym("and"), sym("flags"), 32n], 0n],
        [sym("ret"), [sym("call"), "rt_pal_mmap_anon", sym("sz")]]
      ],
      [sym("ret"), -38n]
    ],
    [
      sym("routine"),
      "rt_pal_sys_openat",
      [
        [sym("dirfd"), sym("i64")],
        [sym("path"), sym("i64")],
        [sym("lfl"), sym("i64")],
        [sym("mode"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("pf"), sym("i64"), [sym("and"), sym("lfl"), 3n]]],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("lfl"), 64n], 0n],
          [sym("set!"), sym("pf"), [sym("or"), sym("pf"), 4n]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("lfl"), 512n], 0n],
          [sym("set!"), sym("pf"), [sym("or"), sym("pf"), 8n]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("lfl"), 1024n], 0n],
          [sym("set!"), sym("pf"), [sym("or"), sym("pf"), 16n]]
        ],
        [sym("ret"), [sym("call"), "rt_pal_open", sym("path"), sym("pf"), sym("mode")]]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_sys_getrandom",
      [[sym("buf"), sym("i64")], [sym("n"), sym("i64")], [sym("flags"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), [sym("call"), "rt_pal_getrandom", sym("buf"), sym("n")]]
    ],
    [
      sym("routine"),
      "rt_pal_sys_clock_gettime",
      [[sym("clk"), sym("i64")], [sym("ts_i"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("ns"), sym("i64"), 0n]],
        [
          sym("if"),
          [sym("=="), sym("clk"), 0n],
          [
            sym("let"),
            [[sym("ftbuf"), sym("ptr"), [sym("alloca"), 8n]]],
            [sym("call-ext-raw-void"), "GetSystemTimePreciseAsFileTime", 0n, [sym("ptr->i64"), sym("ftbuf")]],
            [
              sym("set!"),
              sym("ns"),
              [sym("*"), [sym("-"), [sym("load"), sym("i64"), sym("ftbuf"), 0n], 116444736000000000n], 100n]
            ]
          ],
          [sym("set!"), sym("ns"), [sym("call"), "rt_pal_clock_ns"]]
        ],
        [
          sym("let"),
          [[sym("tsp"), sym("ptr"), [sym("i64->ptr"), sym("ts_i")]]],
          [sym("store"), sym("i64"), sym("tsp"), 0n, [sym("sdiv"), sym("ns"), 1000000000n]],
          [sym("store"), sym("i64"), sym("tsp"), 8n, [sym("srem"), sym("ns"), 1000000000n]]
        ],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_sys_nanosleep",
      [[sym("req"), sym("i64")], [sym("rem"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("rp"), sym("ptr"), [sym("i64->ptr"), sym("req")]],
          [
            sym("ns"),
            sym("i64"),
            [
              sym("+"),
              [sym("*"), [sym("load"), sym("i64"), sym("rp"), 0n], 1000000000n],
              [sym("load"), sym("i64"), sym("rp"), 8n]
            ]
          ]
        ],
        [sym("ret"), [sym("call"), "rt_pal_nanosleep", sym("ns")]]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_sys_futex",
      [
        [sym("addr"), sym("i64")],
        [sym("op"), sym("i64")],
        [sym("val"), sym("i64")],
        [sym("ts_i"), sym("i64")],
        [sym("u2"), sym("i64")],
        [sym("v3"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("cmd"), sym("i64"), [sym("and"), sym("op"), 127n]]],
        [
          sym("if"),
          [sym("=="), sym("cmd"), 0n],
          [
            sym("let"),
            [[sym("tns"), sym("i64"), 0n]],
            [
              sym("if"),
              [sym("!="), sym("ts_i"), 0n],
              [
                sym("let"),
                [[sym("tp"), sym("ptr"), [sym("i64->ptr"), sym("ts_i")]]],
                [
                  sym("set!"),
                  sym("tns"),
                  [
                    sym("+"),
                    [sym("*"), [sym("load"), sym("i64"), sym("tp"), 0n], 1000000000n],
                    [sym("load"), sym("i64"), sym("tp"), 8n]
                  ]
                ]
              ]
            ],
            [sym("ret"), [sym("call"), "rt_pal_futex_wait", sym("addr"), sym("val"), sym("tns")]]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("cmd"), 1n],
          [sym("ret"), [sym("call"), "rt_pal_futex_wake", sym("addr"), sym("val")]]
        ],
        [sym("ret"), -38n]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_sys_fcntl",
      [[sym("fd"), sym("i64")], [sym("cmd"), sym("i64")], [sym("arg"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), -38n]
    ],
    [
      sym("routine"),
      "rt_pal_sys_accept4",
      [
        [sym("fd"), sym("i64")],
        [sym("addr"), sym("i64")],
        [sym("addrlen"), sym("i64")],
        [sym("flags"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), [sym("call"), "rt_pal_accept", sym("fd"), sym("addr"), sym("addrlen"), sym("flags")]]
    ],
    [
      sym("routine"),
      "rt_pal_sys_ppoll",
      [
        [sym("fds"), sym("i64")],
        [sym("nfds"), sym("i64")],
        [sym("ts_i"), sym("i64")],
        [sym("sm"), sym("i64")],
        [sym("ssz"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("ms"), sym("i64"), -1n]],
        [
          sym("if"),
          [sym("!="), sym("ts_i"), 0n],
          [
            sym("let"),
            [[sym("tp"), sym("ptr"), [sym("i64->ptr"), sym("ts_i")]]],
            [
              sym("set!"),
              sym("ms"),
              [
                sym("+"),
                [sym("*"), [sym("load"), sym("i64"), sym("tp"), 0n], 1000n],
                [sym("sdiv"), [sym("load"), sym("i64"), sym("tp"), 8n], 1000000n]
              ]
            ]
          ]
        ],
        [sym("ret"), [sym("call"), "rt_pal_poll", sym("fds"), sym("nfds"), sym("ms")]]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_sys_pipe2",
      [[sym("fds"), sym("i64")], [sym("flags"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), -38n]
    ],
    [
      sym("routine"),
      "rt_pal_sys_mkdirat",
      [[sym("dirfd"), sym("i64")], [sym("path"), sym("i64")], [sym("mode"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), [sym("call"), "rt_pal_mkdir", sym("path"), sym("mode")]]
    ],
    [
      sym("routine"),
      "rt_pal_sys_unlinkat",
      [[sym("dirfd"), sym("i64")], [sym("path"), sym("i64")], [sym("flags"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), [sym("call"), "rt_pal_unlink", sym("path")]]
    ],
    [
      sym("routine"),
      "rt_pal_sys_renameat",
      [
        [sym("d1"), sym("i64")],
        [sym("src"), sym("i64")],
        [sym("d2"), sym("i64")],
        [sym("dst"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), [sym("call"), "rt_pal_rename", sym("src"), sym("dst")]]
    ],
    [
      sym("routine"),
      "rt_pal_sys_readlinkat",
      [
        [sym("dirfd"), sym("i64")],
        [sym("path"), sym("i64")],
        [sym("buf"), sym("i64")],
        [sym("buflen"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), -38n]
    ],
    [
      sym("routine"),
      "rt_pal_sys_fchmod",
      [[sym("fd"), sym("i64")], [sym("mode"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), -38n]
    ],
    [
      sym("routine"),
      "rt_pal_sys_fchmodat",
      [
        [sym("dirfd"), sym("i64")],
        [sym("path"), sym("i64")],
        [sym("mode"), sym("i64")],
        [sym("flags"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), -38n]
    ],
    [
      sym("routine"),
      "rt_pal_sys_wait4",
      [
        [sym("pid"), sym("i64")],
        [sym("st_ptr"), sym("i64")],
        [sym("opts"), sym("i64")],
        [sym("ru"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), -38n]
    ],
    [
      sym("routine"),
      "rt_pal_sys_kill",
      [[sym("pid"), sym("i64")], [sym("sig"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), -38n]
    ],
    [
      sym("routine"),
      "rt_pal_sys_dup3",
      [[sym("oldfd"), sym("i64")], [sym("newfd"), sym("i64")], [sym("flags"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), -38n]
    ],
    [
      sym("routine"),
      "rt_pal_sys_ioctl",
      [[sym("fd"), sym("i64")], [sym("req"), sym("i64")], [sym("arg"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), -38n]
    ],
    [
      sym("routine"),
      "rt_pal_sys_sigaction",
      [
        [sym("sig"), sym("i64")],
        [sym("act"), sym("i64")],
        [sym("oldact"), sym("i64")],
        [sym("sigsetsize"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), -38n]
    ],
    [
      sym("routine"),
      "rt_pal_sys_prlimit64",
      [
        [sym("pid"), sym("i64")],
        [sym("res"), sym("i64")],
        [sym("newlim"), sym("i64")],
        [sym("oldlim"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), -38n]
    ],
    [
      sym("routine"),
      "rt_pal_sys_getrlimit",
      [[sym("res"), sym("i64")], [sym("rlim"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), -38n]
    ],
    [
      sym("routine"),
      "rt_pal_sys_statx",
      [
        [sym("dirfd"), sym("i64")],
        [sym("path"), sym("i64")],
        [sym("flags"), sym("i64")],
        [sym("mask"), sym("i64")],
        [sym("out_buf"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), -38n]
    ],
    [
      sym("routine"),
      "rt_pal_sys_fstatat",
      [
        [sym("dirfd"), sym("i64")],
        [sym("path"), sym("i64")],
        [sym("out_buf"), sym("i64")],
        [sym("flags"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), -38n]
    ],
    [
      sym("routine"),
      "rt_lib_ensure_init_locked",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("let"),
        [
          [
            sym("st"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0n]
          ]
        ],
        [sym("if"), [sym("=="), sym("st"), 1n], [sym("ret"), 0n]],
        [sym("if"), [sym("!="), sym("st"), 0n], [sym("ret"), -1n]]
      ],
      [
        sym("let"),
        [[sym("frc"), sym("i64"), [sym("call"), "rt_pal_futex_table_init"]]],
        [
          sym("if"),
          [sym("!="), sym("frc"), 0n],
          [
            sym("progn"),
            [
              sym("call-void"),
              "rt_lib_set_init_err",
              [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_lib_init_fail"]], 2n], 16n]
            ],
            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0n, -1n],
            [sym("ret"), -1n]
          ]
        ]
      ],
      [
        sym("let"),
        [[sym("itc"), sym("i64"), [sym("call"), "rt_lib_alloc_tc_raw", 1n]]],
        [
          sym("if"),
          [sym("=="), sym("itc"), 0n],
          [
            sym("progn"),
            [sym("call-void"), "rt_pal_futex_table_destroy"],
            [
              sym("call-void"),
              "rt_lib_set_init_err",
              [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_lib_init_fail"]], 2n], 16n]
            ],
            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0n, -1n],
            [sym("ret"), -1n]
          ]
        ],
        [
          sym("let"),
          [[sym("irc"), sym("i64"), [sym("call"), "rt_lib_run_init_on_tc", sym("itc")]]],
          [
            sym("if"),
            [sym("!="), sym("irc"), 0n],
            [
              sym("progn"),
              [
                sym("if"),
                [
                  sym("!="),
                  [
                    sym("zext"),
                    sym("i64"),
                    [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("itc"), 65536n]], 0n]
                  ],
                  0n
                ],
                [sym("call-void"), "rt_lib_set_init_err", [sym("+"), sym("itc"), 65536n]],
                [
                  sym("call-void"),
                  "rt_lib_set_init_err",
                  [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_lib_init_fail"]], 2n], 16n]
                ]
              ],
              [sym("call-void"), "rt_lib_tc_free", sym("itc")],
              [
                sym("let"),
                [
                  [
                    sym("sb"),
                    sym("i64"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0n]
                  ]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("sb"), 0n],
                  [
                    sym("progn"),
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0n, 0n],
                    [sym("call-void"), "rt_pal_munmap_raw", sym("sb"), 131072n]
                  ]
                ]
              ],
              [sym("call-void"), "rt_lib_free_perm_slabs"],
              [sym("call-void"), "rt_pal_futex_table_destroy"],
              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0n, -1n],
              [sym("ret"), -1n]
            ]
          ]
        ],
        [sym("call-void"), "rt_lib_tc_free", sym("itc")]
      ],
      [
        sym("let"),
        [[sym("tidx"), sym("i64"), [sym("call-ext-raw"), "TlsAlloc", 0n]]],
        [
          sym("if"),
          [sym("=="), [sym("and"), sym("tidx"), 4294967295n], 4294967295n],
          [
            sym("progn"),
            [
              sym("let"),
              [
                [
                  sym("sb"),
                  sym("i64"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0n]
                ]
              ],
              [
                sym("if"),
                [sym("!="), sym("sb"), 0n],
                [
                  sym("progn"),
                  [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0n, 0n],
                  [sym("call-void"), "rt_pal_munmap_raw", sym("sb"), 131072n]
                ]
              ]
            ],
            [sym("call-void"), "rt_pal_futex_table_destroy"],
            [sym("call-void"), "rt_lib_free_perm_slabs"],
            [
              sym("call-void"),
              "rt_lib_set_init_err",
              [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_lib_init_fail"]], 2n], 16n]
            ],
            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0n, -1n],
            [sym("ret"), -1n]
          ]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_key"]], 0n, sym("tidx")]
      ],
      [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_const_frozen"]], 0n, 1n],
      [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_multicore_active"]], 0n, 1n],
      [
        sym("store"),
        sym("i8"),
        [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_errbuf"]],
        0n,
        [sym("trunc"), sym("i8"), 0n]
      ],
      [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0n, 1n],
      [sym("ret"), 0n]
    ],
    [
      sym("routine"),
      "rt_lib_attach_tc",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("if"),
        [
          sym("=="),
          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0n],
          1n
        ],
        [
          sym("let*"),
          [
            [
              sym("key"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_key"]], 0n]
            ],
            [sym("tc"), sym("i64"), [sym("call-ext-raw"), "TlsGetValue", 0n, sym("key")]]
          ],
          [sym("if"), [sym("!="), sym("tc"), 0n], [sym("ret"), sym("tc")]]
        ]
      ],
      [sym("call-void"), "rt_lib_lock_acquire"],
      [
        sym("let"),
        [
          [
            sym("st"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0n]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("st"), 0n],
          [
            sym("let"),
            [[sym("irc"), sym("i64"), [sym("call"), "rt_lib_ensure_init_locked"]]],
            [
              sym("if"),
              [sym("!="), sym("irc"), 0n],
              [sym("progn"), [sym("call-void"), "rt_lib_lock_release"], [sym("ret"), 0n]]
            ]
          ],
          [
            sym("if"),
            [sym("!="), sym("st"), 1n],
            [
              sym("progn"),
              [
                sym("if"),
                [sym("=="), sym("st"), -2n],
                [
                  sym("call-void"),
                  "rt_lib_set_init_err",
                  [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_lib_shutdown_msg"]], 2n], 16n]
                ]
              ],
              [sym("call-void"), "rt_lib_lock_release"],
              [sym("ret"), 0n]
            ]
          ]
        ]
      ],
      [
        sym("let*"),
        [
          [
            sym("key"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_key"]], 0n]
          ],
          [sym("tc0"), sym("i64"), [sym("call-ext-raw"), "TlsGetValue", 0n, sym("key")]]
        ],
        [
          sym("if"),
          [sym("!="), sym("tc0"), 0n],
          [sym("progn"), [sym("call-void"), "rt_lib_lock_release"], [sym("ret"), sym("tc0")]]
        ],
        [
          sym("let"),
          [[sym("tc"), sym("i64"), [sym("call"), "rt_lib_alloc_tc_raw", 1n]]],
          [
            sym("if"),
            [sym("=="), sym("tc"), 0n],
            [
              sym("progn"),
              [
                sym("call-void"),
                "rt_lib_set_init_err",
                [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_lib_attach_fail"]], 2n], 16n]
              ],
              [sym("call-void"), "rt_lib_lock_release"],
              [sym("ret"), 0n]
            ]
          ],
          [
            sym("let"),
            [[sym("ok"), sym("i64"), [sym("call-ext-raw"), "TlsSetValue", 0n, sym("key"), sym("tc")]]],
            [
              sym("if"),
              [sym("=="), sym("ok"), 0n],
              [
                sym("progn"),
                [sym("call-void"), "rt_lib_tc_free", sym("tc")],
                [
                  sym("call-void"),
                  "rt_lib_set_init_err",
                  [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_lib_attach_fail"]], 2n], 16n]
                ],
                [sym("call-void"), "rt_lib_lock_release"],
                [sym("ret"), 0n]
              ]
            ]
          ],
          [
            sym("let"),
            [[sym("cp"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_count"]]]],
            [sym("store"), sym("i64"), sym("cp"), 0n, [sym("+"), [sym("load"), sym("i64"), sym("cp"), 0n], 1n]]
          ],
          [sym("call-void"), "rt_lib_lock_release"],
          [sym("ret"), sym("tc")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_lib_thread_detach",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [sym("call-void"), "rt_lib_lock_acquire"],
      [
        sym("if"),
        [
          sym("!="),
          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0n],
          1n
        ],
        [sym("progn"), [sym("call-void"), "rt_lib_lock_release"], [sym("ret"), 0n]]
      ],
      [
        sym("let*"),
        [
          [
            sym("key"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_key"]], 0n]
          ],
          [sym("tc"), sym("i64"), [sym("call-ext-raw"), "TlsGetValue", 0n, sym("key")]]
        ],
        [
          sym("if"),
          [sym("=="), sym("tc"), 0n],
          [sym("progn"), [sym("call-void"), "rt_lib_lock_release"], [sym("ret"), 0n]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70040n]], 0n], 0n],
          [sym("progn"), [sym("call-void"), "rt_lib_lock_release"], [sym("ret"), -1n]]
        ],
        [
          sym("let"),
          [[sym("ok"), sym("i64"), [sym("call-ext-raw"), "TlsSetValue", 0n, sym("key"), 0n]]],
          [
            sym("if"),
            [sym("=="), sym("ok"), 0n],
            [sym("progn"), [sym("call-void"), "rt_lib_lock_release"], [sym("ret"), -1n]]
          ]
        ],
        [sym("call-void"), "rt_lib_lock_release"],
        [sym("call-void"), "rt_lib_tc_free", sym("tc")],
        [sym("call-void"), "rt_lib_lock_acquire"],
        [
          sym("let*"),
          [
            [sym("cp"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_count"]]],
            [sym("c"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 0n]]
          ],
          [
            sym("if"),
            [sym(">"), sym("c"), 0n],
            [sym("store"), sym("i64"), sym("cp"), 0n, [sym("-"), sym("c"), 1n]]
          ]
        ],
        [sym("call-void"), "rt_lib_lock_release"],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_lib_shutdown",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [sym("call-void"), "rt_lib_lock_acquire"],
      [
        sym("let"),
        [
          [
            sym("st"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0n]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("st"), -2n],
          [sym("progn"), [sym("call-void"), "rt_lib_lock_release"], [sym("ret"), 0n]]
        ],
        [
          sym("if"),
          [sym("!="), sym("st"), 1n],
          [
            sym("progn"),
            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0n, -2n],
            [sym("call-void"), "rt_lib_lock_release"],
            [sym("ret"), 0n]
          ]
        ],
        [
          sym("if"),
          [
            sym("!="),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_count"]], 0n],
            0n
          ],
          [sym("progn"), [sym("call-void"), "rt_lib_lock_release"], [sym("ret"), -1n]]
        ],
        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0n, -2n],
        [
          sym("let"),
          [
            [
              sym("key"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_key"]], 0n]
            ]
          ],
          [sym("call-ext-raw-void"), "TlsFree", 0n, sym("key")]
        ],
        [
          sym("let"),
          [
            [
              sym("sb"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0n]
            ]
          ],
          [
            sym("if"),
            [sym("!="), sym("sb"), 0n],
            [
              sym("progn"),
              [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0n, 0n],
              [sym("call-void"), "rt_pal_munmap_raw", sym("sb"), 131072n]
            ]
          ]
        ],
        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_const_frozen"]], 0n, 0n],
        [sym("call-void"), "rt_lib_free_perm_slabs"],
        [sym("call-void"), "rt_pal_futex_table_destroy"],
        [sym("call-void"), "rt_lib_lock_release"],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_lib_last_error",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [sym("call-void"), "rt_lib_lock_acquire"],
      [
        sym("let"),
        [
          [
            sym("st"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0n]
          ],
          [sym("res"), sym("i64"), 0n]
        ],
        [
          sym("if"),
          [sym("=="), sym("st"), 0n],
          [sym("set!"), sym("res"), 0n],
          [
            sym("if"),
            [sym("!="), sym("st"), 1n],
            [
              sym("let"),
              [[sym("eb"), sym("i64"), [sym("sym-addr"), "rt_lib_init_errbuf"]]],
              [
                sym("if"),
                [
                  sym("!="),
                  [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("eb")], 0n]],
                  0n
                ],
                [sym("set!"), sym("res"), sym("eb")]
              ]
            ],
            [
              sym("let*"),
              [
                [
                  sym("key"),
                  sym("i64"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_key"]], 0n]
                ],
                [sym("tc"), sym("i64"), [sym("call-ext-raw"), "TlsGetValue", 0n, sym("key")]]
              ],
              [
                sym("if"),
                [sym("=="), sym("tc"), 0n],
                [
                  sym("let"),
                  [[sym("eb"), sym("i64"), [sym("sym-addr"), "rt_lib_init_errbuf"]]],
                  [
                    sym("if"),
                    [
                      sym("!="),
                      [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("eb")], 0n]],
                      0n
                    ],
                    [sym("set!"), sym("res"), sym("eb")]
                  ]
                ],
                [
                  sym("if"),
                  [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70048n]], 0n], 0n],
                  [sym("set!"), sym("res"), [sym("+"), sym("tc"), 65536n]]
                ]
              ]
            ]
          ]
        ],
        [sym("call-void"), "rt_lib_lock_release"],
        [sym("ret"), sym("res")]
      ]
    ]
  ];
}

