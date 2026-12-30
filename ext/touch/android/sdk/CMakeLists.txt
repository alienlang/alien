cmake_minimum_required(VERSION 3.22.1)
project(alien_touch C)

set(CMAKE_C_STANDARD 11)
set(CMAKE_C_STANDARD_REQUIRED ON)
if(DEFINED CMAKE_ANDROID_ARCH_ABI AND NOT "${CMAKE_ANDROID_ARCH_ABI}" STREQUAL "")
    set(AM_ANDROID_ABI "${CMAKE_ANDROID_ARCH_ABI}")
else()
    set(AM_ANDROID_ABI "${ANDROID_ABI}")
endif()
if(NOT CMAKE_SIZEOF_VOID_P EQUAL 8)
    message(FATAL_ERROR "alien_touch_jni requires a 64-bit ABI (arm64-v8a, x86_64, or 64-bit host Linux)")
endif()

option(ALIEN_TOUCH_RELEASE "Exclude dev hot-reload protocol and nativeHotReload symbols" OFF)
option(ALIEN_TOUCH_EMBED_AOT "Link a compile-time generated AOT C11 module" OFF)
option(ALIEN_TOUCH_WAVE3_SHELL "Exclude mutable AOT vtable registry in Wave 3 shell builds" OFF)
option(ALIEN_TOUCH_AOT_ONLY "Exclude bytecode loading and mutable AOT registry" OFF)
set(ALIEN_TOUCH_AOT_SRC "" CACHE FILEPATH "Optional generated AOT C11 source file")
set(ALIEN_TOUCH_EMBED_AOT_NAME "" CACHE STRING "Embedded AOT registry alias, at most 64 bytes (\"\" for none, \"demo\" for the checked-in demo, anything else generates a variant)")
# The alias travels in hex inside the generated variant marker, so an unbounded
# alias would also unbound the symbol names the prebuilt parser has to read.
# Capping it here keeps that marker, and therefore every name read, inside a
# fixed documented size.
string(LENGTH "${ALIEN_TOUCH_EMBED_AOT_NAME}" _alias_len)
if(_alias_len GREATER 64)
    message(FATAL_ERROR "ALIEN_TOUCH_EMBED_AOT_NAME is ${_alias_len} bytes, and the alias limit is 64 bytes.")
endif()
if(DEFINED ALIEN_TOUCH_ANIM_LEAF_OBJ AND NOT "${ALIEN_TOUCH_ANIM_LEAF_OBJ}" STREQUAL "")
    message(FATAL_ERROR "ALIEN_TOUCH_ANIM_LEAF_OBJ is retired; rebuild am_anim_abi.o and set ALIEN_TOUCH_ANIM_ABI_OBJ.")
endif()
# One cache key per mode and embed variant, because a shared key let a cached dev or
# embed-off object survive a toggle of the option that should have replaced it.
foreach(_old ALIEN_TOUCH_JNI_MODE_OBJ ALIEN_TOUCH_JNI_EMBED_OBJ)
    if(DEFINED ${_old} AND NOT "${${_old}}" STREQUAL "")
        message(FATAL_ERROR "${_old} is retired; set the variant's own ALIEN_TOUCH_JNI_MODE_*_OBJ or ALIEN_TOUCH_JNI_EMBED_*_OBJ.")
    endif()
endforeach()

set(AM_ROOT "${CMAKE_CURRENT_LIST_DIR}/../..")
set(ALIEN_REPO_ROOT "${AM_ROOT}/../..")
set(ALIEN_COMPILER "${ALIEN_REPO_ROOT}/build/alien" CACHE FILEPATH "Path to Alien compiler binary")
set(ALIEN_RUNNER "${ALIEN_REPO_ROOT}/build/alien-run" CACHE FILEPATH "Path to Alien script runner binary")

if(ANDROID)
    if(AM_ANDROID_ABI STREQUAL "arm64-v8a")
        set(AM_TARGET aarch64-linux-android)
    elseif(AM_ANDROID_ABI STREQUAL "x86_64")
        set(AM_TARGET x86-64-linux-android)
    else()
        message(FATAL_ERROR "Unsupported 64-bit ANDROID_ABI for am_jni_leaf_s: ${AM_ANDROID_ABI}")
    endif()
    set(AM_API 28)
    if(ANDROID_PLATFORM_LEVEL)
        set(AM_API "${ANDROID_PLATFORM_LEVEL}")
    endif()
    set(AM_TARGET_FLAGS --android-api "${AM_API}")
elseif(CMAKE_SYSTEM_PROCESSOR MATCHES "^(x86_64|AMD64)$")
    set(AM_TARGET x86-64-linux)
elseif(CMAKE_SYSTEM_PROCESSOR MATCHES "^(aarch64|arm64)$")
    set(AM_TARGET aarch64-linux)
else()
    message(FATAL_ERROR "Unsupported 64-bit host processor for am_jni_leaf_s: ${CMAKE_SYSTEM_PROCESSOR}")
endif()

# The hosted JNI object's exact entry points. One list serves both its prebuilt
# validation and the linker script, so the two can't drift from each other; the
# packaging test holds it to the hosted sources.
set(AM_JNI_HOSTED_EXPORTS
    Java_com_alien_touch_AlienJniBridge_nativeLeafScalar Java_com_alien_touch_AlienJniBridge_nativeLeafAmev
    Java_com_alien_touch_AlienJniBridge_nativeLeafCall Java_com_alien_touch_AlienJniBridge_nativeLeafUri
    Java_com_alien_touch_sdk_TextMeasureCache_isSimpleLtr Java_com_alien_touch_sdk_TextMeasureCache_chromeRoleId
    Java_com_alien_touch_sdk_TextMeasureCache_scalarOp Java_com_alien_touch_sdk_TextMeasureCache_stateOp
    Java_com_alien_touch_sdk_TextMeasureCache_planOp Java_com_alien_touch_sdk_TextMeasureCache_modalDiff
    Java_com_alien_touch_sdk_TextMeasureCache_imgAssetOp Java_com_alien_touch_sdk_TextMeasureCache_childFramePlan
    Java_com_alien_touch_sdk_TextMeasureCache_xformApply Java_com_alien_touch_sdk_TextMeasureCache_compositorPlan
    Java_com_alien_touch_sdk_TextMeasureCache_viewportOp Java_com_alien_touch_sdk_TextMeasureCache_scrollHostOp
    Java_com_alien_touch_sdk_TextMeasureCache_benchStats)

# A 2- or 8-byte unsigned little-endian field of a named caller slice, or -1 for
# a 64-bit value past what CMake arithmetic holds. The slice is always the
# 64-byte header or one fixed-size record, never a whole table, so expanding
# it costs O(1). Callers bound the slice and the field first, and they check
# the -1 before any subtraction, so it fails a span check instead of wrapping
# into a plausible offset.
function(am_elf_int out src off n)
    math(EXPR _at "${off} * 2")
    if(n EQUAL 8)
        string(SUBSTRING "${${src}}" ${_at} 16 _le)
        # Eight bytes, most significant first. The hex offsets are spelled
        # out because RANGE is documented only for nonnegative forward steps.
        set(_be "")
        foreach(_k IN ITEMS 14 12 10 8 6 4 2 0)
            string(SUBSTRING "${_le}" ${_k} 2 _byte)
            string(APPEND _be "${_byte}")
        endforeach()
        if("${_be}" MATCHES "^[8-9a-f]")
            set(${out} -1 PARENT_SCOPE)
            return()
        endif()
    else()
        string(SUBSTRING "${${src}}" ${_at} 4 _le)
        string(SUBSTRING "${_le}" 2 2 _a)
        string(SUBSTRING "${_le}" 0 2 _b)
        set(_be "${_a}${_b}")
    endif()
    math(EXPR _v "0x${_be}")
    set(${out} ${_v} PARENT_SCOPE)
endfunction()

# The hex of up to `n` bytes at byte `at` of the caller's string table, which
# holds `stop` bytes in 128-byte chunks named _str_chunk_0 and so on. Only the
# chunks the slice spans are expanded, and each one is at most 256 hex chars,
# so a name never copies the table it came from.
function(am_elf_str_slice out at n stop)
    set(_s "")
    set(_i ${at})
    math(EXPR _end "${at} + ${n}")
    if(_end GREATER stop)
        set(_end ${stop})
    endif()
    math(EXPR _ci "${_i} / 128")
    math(EXPR _chunk_end "(${_ci} + 1) * 128")
    if(NOT _chunk_end LESS _end)
        # The usual case, a head or a name inside one chunk, needs no loop.
        math(EXPR _h "(${_i} - ${_ci} * 128) * 2")
        math(EXPR _hn "(${_end} - ${_i}) * 2")
        string(SUBSTRING "${_str_chunk_${_ci}}" ${_h} ${_hn} _s)
        set(${out} "${_s}" PARENT_SCOPE)
        return()
    endif()
    while(_i LESS _end)
        math(EXPR _ci "${_i} / 128")
        math(EXPR _chunk_end "(${_ci} + 1) * 128")
        if(_chunk_end GREATER _end)
            set(_chunk_end ${_end})
        endif()
        math(EXPR _h "(${_i} - ${_ci} * 128) * 2")
        math(EXPR _hn "(${_chunk_end} - ${_i}) * 2")
        string(SUBSTRING "${_str_chunk_${_ci}}" ${_h} ${_hn} _piece)
        string(APPEND _s "${_piece}")
        set(_i ${_chunk_end})
    endwhile()
    set(${out} "${_s}" PARENT_SCOPE)
endfunction()

# The hex of the name at byte `at` of the caller's string table, capped at
# `cap` bytes. Names stay in hex, because CMake strings can't hold arbitrary
# object bytes safely. The caller has already proved the table ends in a NUL,
# so every name in it terminates, and the parser only ever decides prefixes
# and exact expected names. A longer name therefore keeps its opening cap + 1
# bytes and an "x" (never hex) in place of the rest, which preserves every
# prefix it has while keeping it from equalling any name the parser expects.
# That bound is what keeps a hostile multi-megabyte name from making the
# configure quadratic in its own length.
function(am_elf_name out at stop cap)
    math(EXPR _n "${cap} + 1")
    am_elf_str_slice(_slice ${at} ${_n} ${stop})
    # The terminating NUL is a "00" on an even hex offset. An odd hit can't be
    # skipped whole, because it may overlap the aligned NUL itself: the bytes
    # 10 00 read as "1000" in hex, where the first "00" starts one nibble
    # early. Advancing by that one nibble is what lets the next search land on
    # the real terminator.
    set(_rest "${_slice}")
    set(_base 0)
    set(_pos -1)
    while(_pos LESS 0)
        string(FIND "${_rest}" "00" _hit)
        if(_hit LESS 0)
            break()
        endif()
        math(EXPR _at_hit "${_base} + ${_hit}")
        math(EXPR _odd "${_at_hit} % 2")
        if(_odd EQUAL 0)
            set(_pos ${_at_hit})
        else()
            math(EXPR _skip "${_hit} + 1")
            string(SUBSTRING "${_rest}" ${_skip} -1 _rest)
            math(EXPR _base "${_base} + ${_skip}")
        endif()
    endwhile()
    if(_pos LESS 0)
        set(${out} "${_slice}x" PARENT_SCOPE)
    else()
        string(SUBSTRING "${_slice}" 0 ${_pos} _name)
        set(${out} "${_name}" PARENT_SCOPE)
    endif()
endfunction()

# One field of every record in a named table, as a list of big-endian hex.
# The table is the hex of fixed-size records of `rec` hex chars, and the field
# is `n` bytes (1, 4 or 8) at byte `off` of each one. The pattern matches a
# whole record and captures only the field's bytes, so one REGEX REPLACE pass
# in CMake's own code cuts the field out of every record, most significant
# byte first, and the parser never walks the table field by field. Callers
# prove the table's length is an exact, nonzero number of records first, which
# is what keeps the unanchored pattern aligned from the first record to the last.
function(am_elf_fields out table rec off n)
    math(EXPR _pre_n "${off} * 2")
    math(EXPR _post_n "${rec} - ${_pre_n} - ${n} * 2")
    string(REPEAT "." ${_pre_n} _pre)
    string(REPEAT "." ${_post_n} _post)
    if(n EQUAL 8)
        set(_g "(..)(..)(..)(..)(..)(..)(..)(..)")
        set(_r "\\8\\7\\6\\5\\4\\3\\2\\1;")
    elseif(n EQUAL 4)
        set(_g "(..)(..)(..)(..)")
        set(_r "\\4\\3\\2\\1;")
    else()
        set(_g "(..)")
        set(_r "\\1;")
    endif()
    string(REGEX REPLACE "${_pre}${_g}${_post}" "${_r}" _f "${${table}}")
    string(LENGTH "${_f}" _len)
    math(EXPR _len "${_len} - 1")
    string(SUBSTRING "${_f}" 0 ${_len} _f)
    set(${out} "${_f}" PARENT_SCOPE)
endfunction()

# A big-endian 64-bit hex field as an integer, or -1 when it runs past what
# CMake arithmetic holds. It's a macro because the section loop owes three of
# these per section, and a function call each would give back much of what
# cutting the fields out in one pass saved.
macro(am_elf_set64 out be)
    if("${be}" MATCHES "^[8-9a-f]")
        set(${out} -1)
    else()
        math(EXPR ${out} "0x${be}")
    endif()
endmacro()

# Hold a prebuilt bridge object to the globals its module must define, in pure
# CMake: a prebuilt-only build has no Alien binary to ask. It reads only the
# metadata it checks -- the 64-byte header, the section table, and each symbol
# and string table slice -- so code, data, and debug bytes never enter CMake at
# all. The parser follows each SHT_SYMTAB to the string table its sh_link
# names, and counts a definition only when it's global and in a real,
# non-reserved section. A defined public symbol has to be more than that: one of
# this module's own entry points, as a default-visible function placed inside
# executable code. That refuses a raw object the renamer never restored, another
# module's object, a mode or embed twin whose variant marker won't match, and
# an extra export smuggled in for the linker script, all at configure time.
#
# The whole walk is linear in the metadata it reads, and no table is ever
# expanded per entry. One regex pass per section field cuts that field out of
# every header, the same passes cut st_name and the packed second word out of
# each symbol beside its 48-hex-char record, and one MATCHALL pass cuts each
# string table into 128-byte chunks, and then the parser unsets each table
# string. Section fields land in indexed
# variables, symbol names come from the chunks they span, and the expected,
# public and found names are variables keyed by their own hex, so no lookup
# rescans a list and no accumulator recopies what it already holds. CMake's
# regex has no counted repetition, which is why the record patterns are dots
# built with string(REPEAT ...) rather than ".{128}".
function(am_check_prebuilt_symbols key obj size)
    # A function scope inherits cache and parent variables, so DEFINED can't
    # tell this call's own marks from ambient -D_public_... or -D_found_...
    # values a configure line happened to supply. A fresh random nonce keys
    # every mark this invocation makes, and membership below is value equality
    # against this call's token rather than mere existence.
    string(RANDOM LENGTH 16 _nonce)
    set(_tok "am_elf_${_nonce}")
    file(READ "${obj}" _hex OFFSET 0 LIMIT 64 HEX)
    string(LENGTH "${_hex}" _slen)
    if(NOT _slen EQUAL 128)
        message(FATAL_ERROR "ALIEN_TOUCH_${key}_OBJ has no usable ELF64 section table: '${obj}'.")
    endif()
    am_elf_int(_shoff _hex 40 8)
    am_elf_int(_ehsize _hex 52 2)
    am_elf_int(_shentsize _hex 58 2)
    am_elf_int(_shnum _hex 60 2)
    math(EXPR _sht "${_shnum} * 64")
    if(NOT _ehsize EQUAL 64 OR NOT _shentsize EQUAL 64 OR _shnum EQUAL 0
            OR _shoff LESS 64 OR _shoff GREATER size)
        message(FATAL_ERROR "ALIEN_TOUCH_${key}_OBJ has no usable ELF64 section table: '${obj}'.")
    endif()
    math(EXPR _rest "${size} - ${_shoff}")
    if(_sht GREATER _rest)
        message(FATAL_ERROR "ALIEN_TOUCH_${key}_OBJ section table runs past the object: '${obj}'.")
    endif()
    file(READ "${obj}" _sht_hex OFFSET ${_shoff} LIMIT ${_sht} HEX)
    string(LENGTH "${_sht_hex}" _slen)
    math(EXPR _want_len "${_sht} * 2")
    if(NOT _slen EQUAL _want_len)
        message(FATAL_ERROR "ALIEN_TOUCH_${key}_OBJ section table runs past the object: '${obj}'.")
    endif()
    string(REPEAT "." 48 _sym_re)
    string(REPEAT "." 256 _str_re)
    # Every section's type, low flag byte (exactly as the renamer reads it),
    # offset, size, link and entsize. A hosted object has hundreds of function
    # and relocation sections, so the fields come out in one regex pass each
    # and land in indexed variables on one forward walk. A symbol then reaches
    # its section by direct variable name, whatever the section count.
    am_elf_fields(_tys _sht_hex 128 4 4)
    am_elf_fields(_fls _sht_hex 128 8 1)
    am_elf_fields(_offs _sht_hex 128 24 8)
    am_elf_fields(_szs _sht_hex 128 32 8)
    am_elf_fields(_lks _sht_hex 128 40 4)
    am_elf_fields(_ents _sht_hex 128 56 8)
    unset(_sht_hex)
    list(LENGTH _tys _nrec)
    if(NOT _nrec EQUAL _shnum)
        message(FATAL_ERROR "ALIEN_TOUCH_${key}_OBJ section table runs past the object: '${obj}'.")
    endif()
    set(_i 0)
    foreach(_ty _fl _off _sz _lk _ent IN ZIP_LISTS _tys _fls _offs _szs _lks _ents)
        math(EXPR _sec_ty_${_i} "0x${_ty}")
        math(EXPR _sec_fl_${_i} "0x${_fl}")
        am_elf_set64(_sec_off_${_i} ${_off})
        am_elf_set64(_sec_sz_${_i} ${_sz})
        math(EXPR _sec_lk_${_i} "0x${_lk}")
        am_elf_set64(_sec_ent_${_i} ${_ent})
        math(EXPR _i "${_i} + 1")
    endforeach()
    unset(_tys)
    unset(_fls)
    unset(_offs)
    unset(_szs)
    unset(_lks)
    unset(_ents)
    string(HEX "java_com_alien_touch_" _lowered)
    string(LENGTH "${_lowered}" _lowered_len)
    string(HEX "Java_" _java)
    string(LENGTH "${_java}" _java_len)
    string(HEX "am_jni_register_aot_vtable" _registry)
    string(HEX "am_jn" _registry_head)
    # An ET_REL prebuilt owes exactly one symbol table. Counting the headers
    # first means duplicate SHT_SYMTAB sections can't multiply the table work
    # below, and a missing table refuses before any name is read.
    set(_tabs 0)
    math(EXPR _last "${_shnum} - 1")
    foreach(_i RANGE 0 ${_last})
        if(_sec_ty_${_i} EQUAL 2)
            math(EXPR _tabs "${_tabs} + 1")
        endif()
    endforeach()
    if(_tabs GREATER 1)
        message(FATAL_ERROR "ALIEN_TOUCH_${key}_OBJ has more than one .symtab: '${obj}'.")
    elseif(_tabs EQUAL 0)
        message(FATAL_ERROR "ALIEN_TOUCH_${key}_OBJ has no .symtab: '${obj}'.")
    endif()
    # The names this module must define, and the subset of them that may be
    # public, keyed by this call's nonce and their own hex. The longest of
    # them, the lowered prefix and the registry name caps every name read
    # below. The 64-byte alias limit bounds that cap at 156 bytes, which is
    # the generated marker's 28-byte prefix plus the alias in hex; every
    # checked-in name is far shorter.
    string(LENGTH "${_registry}" _cap_hex)
    if(_lowered_len GREATER _cap_hex)
        set(_cap_hex ${_lowered_len})
    endif()
    foreach(_sym IN LISTS ARGN)
        string(HEX "${_sym}" _hex_sym)
        set(_want_${_nonce}_${_hex_sym} "${_tok}")
        string(LENGTH "${_hex_sym}" _n)
        if(_n GREATER _cap_hex)
            set(_cap_hex ${_n})
        endif()
        if(_sym MATCHES "^Java_" OR _sym STREQUAL "am_jni_register_aot_vtable")
            set(_public_${_nonce}_${_hex_sym} "${_tok}")
        endif()
    endforeach()
    math(EXPR _cap "${_cap_hex} / 2")
    foreach(_i RANGE 0 ${_last})
        if(_sec_ty_${_i} EQUAL 2)
            set(_off ${_sec_off_${_i}})
            set(_sz ${_sec_sz_${_i}})
            set(_link ${_sec_lk_${_i}})
            set(_ent ${_sec_ent_${_i}})
            if(NOT _ent EQUAL 24 OR _sz LESS_EQUAL 0 OR _link GREATER_EQUAL _shnum
                    OR _off LESS 0 OR _off GREATER size)
                message(FATAL_ERROR "ALIEN_TOUCH_${key}_OBJ has a bad .symtab: '${obj}'.")
            endif()
            math(EXPR _rem "${_sz} % 24")
            math(EXPR _room "${size} - ${_off}")
            set(_sty ${_sec_ty_${_link}})
            set(_soff ${_sec_off_${_link}})
            set(_ssz ${_sec_sz_${_link}})
            if(NOT _rem EQUAL 0 OR _sz GREATER _room OR NOT _sty EQUAL 3 OR _ssz LESS_EQUAL 0
                    OR _soff LESS 0 OR _soff GREATER size)
                message(FATAL_ERROR "ALIEN_TOUCH_${key}_OBJ has a bad .symtab or linked string table: '${obj}'.")
            endif()
            math(EXPR _sroom "${size} - ${_soff}")
            if(_ssz GREATER _sroom)
                message(FATAL_ERROR "ALIEN_TOUCH_${key}_OBJ string table runs past the object: '${obj}'.")
            endif()
            file(READ "${obj}" _sym_hex OFFSET ${_off} LIMIT ${_sz} HEX)
            file(READ "${obj}" _str_hex OFFSET ${_soff} LIMIT ${_ssz} HEX)
            # ELF string tables start and end with a NUL, and the parser proves
            # both bytes before it looks at a single symbol. The fast paths
            # below skip the null symbol and most local names, so a missing
            # boundary NUL would otherwise go entirely unnoticed when no
            # referenced name happens to reach it.
            string(LENGTH "${_str_hex}" _slen)
            math(EXPR _want_len "${_ssz} * 2")
            if(NOT _slen EQUAL _want_len)
                message(FATAL_ERROR "ALIEN_TOUCH_${key}_OBJ string table runs past the object: '${obj}'.")
            endif()
            string(SUBSTRING "${_str_hex}" 0 2 _first)
            math(EXPR _tail "(${_ssz} - 1) * 2")
            string(SUBSTRING "${_str_hex}" ${_tail} 2 _last_byte)
            if(NOT _first STREQUAL "00" OR NOT _last_byte STREQUAL "00")
                message(FATAL_ERROR
                    "ALIEN_TOUCH_${key}_OBJ has a string table that doesn't start and end with a NUL byte: '${obj}'.")
            endif()
            # Fixed 128-byte chunks, with the table's remainder as the last one.
            string(REGEX MATCHALL "${_str_re}" _str_chunks "${_str_hex}")
            set(_ci 0)
            foreach(_chunk IN LISTS _str_chunks)
                set(_str_chunk_${_ci} "${_chunk}")
                math(EXPR _ci "${_ci} + 1")
            endforeach()
            math(EXPR _full "${_ci} * 256")
            if(_full LESS _slen)
                string(SUBSTRING "${_str_hex}" ${_full} -1 _str_chunk_${_ci})
            endif()
            unset(_str_hex)
            unset(_str_chunks)
            # Each symbol's st_name and packed second word, cut out in one
            # pass apiece, beside the 48-hex-char record that a public
            # symbol's placement still reads its value and size from.
            string(LENGTH "${_sym_hex}" _slen)
            math(EXPR _want_len "${_sz} * 2")
            if(NOT _slen EQUAL _want_len)
                message(FATAL_ERROR "ALIEN_TOUCH_${key}_OBJ has a bad .symtab: '${obj}'.")
            endif()
            am_elf_fields(_st_names _sym_hex 48 0 4)
            am_elf_fields(_words _sym_hex 48 4 4)
            string(REGEX MATCHALL "${_sym_re}" _sym_recs "${_sym_hex}")
            unset(_sym_hex)
            list(LENGTH _sym_recs _nrec)
            math(EXPR _count "${_sz} / 24")
            if(NOT _nrec EQUAL _count)
                message(FATAL_ERROR "ALIEN_TOUCH_${key}_OBJ has a bad .symtab: '${obj}'.")
            endif()
            foreach(_rec _st_be _word_be IN ZIP_LISTS _sym_recs _st_names _words)
                math(EXPR _st_name "0x${_st_be}")
                if(_st_name GREATER_EQUAL _ssz)
                    message(FATAL_ERROR "ALIEN_TOUCH_${key}_OBJ has st_name outside its string table: '${obj}'.")
                endif()
                # st_info, st_other and st_shndx share the second word, low
                # byte first, so one field serves all three.
                math(EXPR _word "0x${_word_be}")
                math(EXPR _shndx "${_word} / 65536")
                if(_st_name EQUAL 0 OR _shndx EQUAL 0)
                    continue()
                endif()
                math(EXPR _info "${_word} % 256")
                math(EXPR _bind "${_info} / 16")
                if(NOT _bind EQUAL 1)
                    # A local name matters only when it could be a public one in
                    # disguise, so its first bytes decide whether to read it whole.
                    am_elf_str_slice(_head ${_st_name} 5 ${_ssz})
                    if(NOT _head STREQUAL _java AND NOT _head STREQUAL _registry_head)
                        continue()
                    endif()
                endif()
                am_elf_name(_name ${_st_name} ${_ssz} ${_cap})
                string(SUBSTRING "${_name}" 0 ${_java_len} _java_prefix)
                if(_java_prefix STREQUAL _java OR _name STREQUAL _registry)
                    if(NOT "${_public_${_nonce}_${_name}}" STREQUAL "${_tok}")
                        message(FATAL_ERROR
                            "ALIEN_TOUCH_${key}_OBJ defines an unexpected public symbol for this module: '${obj}'.")
                    endif()
                    math(EXPR _kind "${_info} % 16")
                    math(EXPR _vis "(${_word} / 256) % 4")
                    if(NOT _bind EQUAL 1 OR NOT _kind EQUAL 2 OR NOT _vis EQUAL 0
                            OR _shndx GREATER_EQUAL _shnum OR _shndx GREATER_EQUAL 65280)
                        message(FATAL_ERROR
                            "ALIEN_TOUCH_${key}_OBJ has a public symbol that isn't a default-visible global function in a real section: '${obj}'.")
                    endif()
                    am_elf_int(_value _rec 8 8)
                    am_elf_int(_symsize _rec 16 8)
                    set(_pty ${_sec_ty_${_shndx}})
                    set(_pfl ${_sec_fl_${_shndx}})
                    set(_poff ${_sec_off_${_shndx}})
                    set(_psz ${_sec_sz_${_shndx}})
                    math(EXPR _exec "${_pfl} & 6")
                    # Sign and order come first, so a -1 decode sentinel never
                    # enters a subtraction: size - (-1) on a huge object, or a
                    # section size minus a sentinel, could overflow CMake's
                    # signed 64-bit arithmetic instead of refusing the object.
                    if(NOT _pty EQUAL 1 OR NOT _exec EQUAL 6 OR _poff LESS 0 OR _psz LESS 0
                            OR _value LESS 0 OR _symsize LESS 0 OR _poff GREATER size
                            OR NOT _value LESS _psz)
                        message(FATAL_ERROR
                            "ALIEN_TOUCH_${key}_OBJ has a public symbol outside executable code: '${obj}'.")
                    endif()
                    math(EXPR _proom "${_psz} - ${_value}")
                    math(EXPR _froom "${size} - ${_poff}")
                    if(_psz GREATER _froom OR _symsize GREATER _proom)
                        message(FATAL_ERROR
                            "ALIEN_TOUCH_${key}_OBJ has a public symbol outside executable code: '${obj}'.")
                    endif()
                endif()
                if(_bind EQUAL 1 AND _shndx LESS _shnum AND _shndx LESS 65280
                        AND NOT "${_name}" STREQUAL "")
                    string(SUBSTRING "${_name}" 0 ${_lowered_len} _prefix)
                    if(_prefix STREQUAL _lowered)
                        message(FATAL_ERROR
                            "ALIEN_TOUCH_${key}_OBJ still defines a lowered JNI name; pass the case-restored object, not a .raw.o: '${obj}'.")
                    endif()
                    if("${_want_${_nonce}_${_name}}" STREQUAL "${_tok}")
                        set(_found_${_nonce}_${_name} "${_tok}")
                    endif()
                endif()
            endforeach()
            unset(_sym_recs)
            unset(_st_names)
            unset(_words)
        endif()
    endforeach()
    foreach(_sym IN LISTS ARGN)
        string(HEX "${_sym}" _want)
        if(NOT "${_found_${_nonce}_${_want}}" STREQUAL "${_tok}")
            message(FATAL_ERROR
                "ALIEN_TOUCH_${key}_OBJ doesn't define ${_sym} as a global; it's a raw, wrong-module, or wrong-variant object: '${obj}'.")
        endif()
    endforeach()
endfunction()

# A prebuilt object must be a regular, target-matched ELF64 ET_REL file. The SDK
# only ships little-endian 64-bit targets, so the header check can name the exact
# magic, class, type, and machine instead of trusting the path. Bridge objects
# and the hosted JNI object also pass their globals, which the symbol check requires.
function(am_check_prebuilt key obj)
    if(NOT EXISTS "${obj}" OR IS_DIRECTORY "${obj}" OR IS_SYMLINK "${obj}")
        message(FATAL_ERROR "ALIEN_TOUCH_${key}_OBJ is not a regular file: '${obj}'.")
    endif()
    file(SIZE "${obj}" _size)
    file(READ "${obj}" _head LIMIT 20 HEX)
    string(LENGTH "${_head}" _hlen)
    if(AM_TARGET MATCHES "^aarch64")
        set(_machine "b700")
    else()
        set(_machine "3e00")
    endif()
    if(_size LESS 64 OR NOT _hlen EQUAL 40)
        message(FATAL_ERROR "ALIEN_TOUCH_${key}_OBJ is too small to be an ELF64 object: '${obj}'.")
    endif()
    string(SUBSTRING "${_head}" 0 14 _ident)
    string(SUBSTRING "${_head}" 32 8 _type_machine)
    if(NOT _ident STREQUAL "7f454c46020101" OR NOT _type_machine STREQUAL "0100${_machine}")
        message(FATAL_ERROR "ALIEN_TOUCH_${key}_OBJ is not a ${AM_TARGET} ELF64 ET_REL object: '${obj}'.")
    endif()
    if(ARGN)
        am_check_prebuilt_symbols(${key} "${obj}" ${_size} ${ARGN})
    endif()
    set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS "${obj}")
endfunction()

# Each entry may be built here or supplied as a target-matched object, independent of the others.
function(am_object key stem dir)
    set(ALIEN_TOUCH_${key}_OBJ "" CACHE FILEPATH "Optional prebuilt ${stem}.o")
    set(obj "${ALIEN_TOUCH_${key}_OBJ}")
    if(NOT obj)
        if(NOT EXISTS "${ALIEN_COMPILER}")
            message(FATAL_ERROR "ALIEN_COMPILER not found at '${ALIEN_COMPILER}'; build Alien or pass -DALIEN_TOUCH_${key}_OBJ=<path>.")
        endif()
        set(src "${dir}/${stem}.aln")
        if(stem MATCHES "^am_(codec|layout|reconcile|reload|rt|runtime|vm)_leaf_s$" OR stem MATCHES "^am_(ambp_stream|anim_abi|reload_s)$")
            set(src "${dir}/${stem}.als")
        endif()
        set(obj "${CMAKE_CURRENT_BINARY_DIR}/${stem}.o")
        set(deps "${src}" "${ALIEN_COMPILER}")
        # The value runtime is the largest leaf and is built for size everywhere. The reload is a dev-only tool built for size too.
        set(opt -O2)
        if(stem MATCHES "^am_(ambp_stream|codec_leaf_s|rt_leaf_s|reload_leaf_s|reload_s|reload_auth_s)$") # -O2 is slower for the codec, see opt-flag in layout_build.aln.
            set(opt -Os)
        endif()
        set(flags --alien-s --hidden ${opt} --verify-ir ${ARGN})
        if(stem STREQUAL "am_touch_jni_bridge")
            set(flags --lib --strict-types --strict-c-abi --caps ffi,try --lib-prefix am_touch_ --function-sections -Os)
            foreach(part abi host sdk)
                list(APPEND deps "${dir}/am_touch_jni_${part}.aln")
            endforeach()
        endif()
        set(compile "${ALIEN_COMPILER}")
        # These use the engine's records, and Typed Alien-S has no imports: compile_layout.aln joins the two files.
        if(stem MATCHES "^am_(codec_leaf|reload)_s$")
            if(NOT EXISTS "${ALIEN_RUNNER}")
                message(FATAL_ERROR "ALIEN_RUNNER not found at '${ALIEN_RUNNER}'; build Alien or pass -DALIEN_TOUCH_${key}_OBJ=<path>.")
            endif()
            set(join "${dir}/compile_layout.aln" "${dir}/am_layouts.als")
            set(compile "${ALIEN_RUNNER}" --lib-dir "${ALIEN_REPO_ROOT}/lib" ${join} "${ALIEN_COMPILER}")
            list(APPEND deps ${join} "${ALIEN_REPO_ROOT}/lib/touch/layout_build.aln" "${ALIEN_REPO_ROOT}/lib/sh.aln" "${ALIEN_RUNNER}")
        endif()
        add_custom_command(OUTPUT "${obj}"
            COMMAND ${compile} ${flags} --target "${AM_TARGET}" ${AM_TARGET_FLAGS} --file "${src}" --out-obj "${obj}"
            DEPENDS ${deps} VERBATIM)
    elseif(key STREQUAL "JNI_BRIDGE")
        am_check_prebuilt(${key} "${obj}" ${AM_JNI_HOSTED_EXPORTS})
    else()
        am_check_prebuilt(${key} "${obj}")
    endif()
    target_sources(alien_touch_jni PRIVATE "${obj}")
endfunction()

# The JNI bridge is Typed Alien-S. The compiler lowers every def symbol, so the pure-Alien
# rename_jni_case.aln script swaps same-length names at their .symtab st_name targets. No host objcopy
# has to understand the target, which keeps cross builds working on stock macOS and Linux.
# Prebuilt objects must already be case-restored, and am_check_prebuilt proves it:
# every symbol in the module's table below must be defined in its .symtab, with
# Java_ entry points callable and no extra Java_ name. A module compiled here
# goes through the renamer with --expect-src, which proves every Java_ export
# and the variant marker its source defines at the same publish boundary.
set(AM_BRIDGE_DIR "${AM_ROOT}/android")
set(AM_CASE_FILE "${AM_BRIDGE_DIR}/jni_export_case.txt")
# The case file is only an input when a bridge module is compiled here, so a
# fully prebuilt configure never needs the bridge sources at all.
function(am_check_case_file)
    if(NOT EXISTS "${AM_CASE_FILE}")
        message(FATAL_ERROR "JNI export case file not found at '${AM_CASE_FILE}'.")
    endif()
    file(STRINGS "${AM_CASE_FILE}" _pairs)
    list(LENGTH _pairs _n)
    if(NOT _n EQUAL 54)
        message(FATAL_ERROR "JNI export case file has ${_n} pairs, want 54.")
    endif()
endfunction()

# The globals one bridge module's object must define: every public definition of
# its source, variant marker included. This table ships in the SDK rather than
# being read from the sources, so a fully prebuilt configure still needs no
# bridge sources at all; the packaging test holds it to the case file and to
# each source's definitions, in both directions. A generated embed alias names
# its marker with the alias in hex, so one alias can't stand in for another.
function(am_bridge_expected stem out)
    if(stem STREQUAL "am_jni_core_s")
        set(_s am_jni_b_acquire slot_transition slot_release am_jni_b_slots_lock am_jni_b_slots_unlock
            am_jni_b_slot_anim am_jni_b_slot_put_anim am_jni_b_slot_gate am_jni_b_slot_put_gate am_jni_b_slot_buf
            am_jni_b_slot_put_buf am_jni_b_slot_vl am_jni_b_slot_heights am_jni_b_slot_put_heights am_jni_b_slot_bit
            am_jni_b_slot_put_bit am_jni_b_slot_vl_inited am_jni_b_slot_put_vl_inited am_jni_b_slot_tape
            am_jni_b_slot_put_tape am_jni_b_slot_recording am_jni_b_slot_put_recording)
    elseif(stem STREQUAL "am_jni_jni_s")
        set(_s am_jni_b_copy_len am_jni_b_copy_fill copy_in_bytes_slice pack_receipts am_jni_b_write_receipts
            am_jni_b_copy_out am_jni_b_throw_staged am_jni_b_pending am_jni_b_arr_len am_jni_b_set_longs
            am_jni_b_set_ints am_jni_b_get_longs am_jni_b_get_bytes am_jni_b_str_len am_jni_b_str_utflen
            am_jni_b_str_utf_region am_jni_b_throw_msg am_jni_b_throw_outlen)
    elseif(stem STREQUAL "am_jni_finish_s")
        set(_s am_jni_b_finish_staged)
    elseif(stem STREQUAL "am_jni_plan_s")
        set(_s Java_com_alien_touch_AmProtocol_plan)
    elseif(stem STREQUAL "am_jni_bridge_s")
        set(_s Java_com_alien_touch_AlienJniBridge_nativeCreate
            Java_com_alien_touch_AlienJniBridge_nativeCreateWithTier
            Java_com_alien_touch_AlienJniBridge_nativeCreateWithTierProfile
            Java_com_alien_touch_AlienJniBridge_nativeBindEmbeddedAot Java_com_alien_touch_AlienJniBridge_nativeCommit
            Java_com_alien_touch_AlienJniBridge_nativeAckEffects Java_com_alien_touch_AlienJniBridge_nativeAbort
            Java_com_alien_touch_AlienJniBridge_nativeFinishApplyAndCommit
            Java_com_alien_touch_AlienJniBridge_nativeStep Java_com_alien_touch_AlienJniBridge_nativeStepInto
            Java_com_alien_touch_AlienJniBridge_nativeProvideMeasures
            Java_com_alien_touch_AlienJniBridge_nativeProvideMeasuresInto
            Java_com_alien_touch_AlienJniBridge_nativeEmitRecoveryReset
            Java_com_alien_touch_AlienJniBridge_nativeReadEffects
            Java_com_alien_touch_AlienJniBridge_nativeReadEffectsInto
            Java_com_alien_touch_AlienJniBridge_nativeDestroy
            Java_com_alien_touch_AlienJniBridge_nativeSetApplyInProgress
            Java_com_alien_touch_AlienJniBridge_nativeCommittedViewEpoch
            Java_com_alien_touch_AlienJniBridge_nativeCommittedFrameSeq
            Java_com_alien_touch_AlienJniBridge_nativeCommittedCodeEpoch
            Java_com_alien_touch_AlienJniBridge_nativeCommittedProfile
            Java_com_alien_touch_AlienJniBridge_nativeIsReleaseBuild
            Java_com_alien_touch_AlienJniBridge_nativeHasEmbeddedAot)
    elseif(stem STREQUAL "am_jni_v2_s")
        set(_s am_jni_b_write_pair Java_com_alien_touch_AlienJniBridge_nativeAnimStartSpring
            Java_com_alien_touch_AlienJniBridge_nativeAnimRetargetSpring
            Java_com_alien_touch_AlienJniBridge_nativeAnimCancel
            Java_com_alien_touch_AlienJniBridge_nativeAnimActiveCount
            Java_com_alien_touch_AlienJniBridge_nativeAnimTick Java_com_alien_touch_AlienJniBridge_nativeSheetAnchor
            Java_com_alien_touch_AlienJniBridge_nativeAmbsAdmitDirect
            Java_com_alien_touch_AlienJniBridge_nativeAmbsCommitDirect
            Java_com_alien_touch_AlienJniBridge_nativeAmbsCommitCompleted
            Java_com_alien_touch_AlienJniBridge_nativeAmbsFeedChunk
            Java_com_alien_touch_AlienJniBridge_nativeAmbsTakeCompleted
            Java_com_alien_touch_AlienJniBridge_nativeAmbsAbortInflight
            Java_com_alien_touch_AlienJniBridge_nativeVarListInit
            Java_com_alien_touch_AlienJniBridge_nativeVarListSetHeightAnchored
            Java_com_alien_touch_AlienJniBridge_nativeVarListWindow
            Java_com_alien_touch_AlienJniBridge_nativeStickyHeader Java_com_alien_touch_AlienJniBridge_nativePullStep
            Java_com_alien_touch_AlienJniBridge_nativeSheetStep Java_com_alien_touch_AlienJniBridge_nativeSwipeStep)
    elseif(stem STREQUAL "am_jni_v2call_s")
        set(_s am_jni_b_feed am_jni_b_vl_set am_jni_b_sticky)
    elseif(stem STREQUAL "am_jni_slab_s")
        set(_s am_jni_slab_widget am_jni_slab_compact am_jni_slab_feed am_jni_slab_max)
    elseif(stem STREQUAL "am_jni_load_s")
        set(_s Java_com_alien_touch_AlienJniBridge_nativeLoadBytecode)
    elseif(stem STREQUAL "am_jni_aotreg_s")
        set(_s am_jni_register_aot_vtable Java_com_alien_touch_AlienJniBridge_nativeRegisterAot)
    elseif(stem STREQUAL "am_jni_reload_s")
        set(_s am_jni_b_reload)
    elseif(stem STREQUAL "am_jni_dev_s")
        set(_s Java_com_alien_touch_AlienJniBridge_nativeHotReload
            Java_com_alien_touch_AlienJniBridge_nativeHotReloadDiff
            Java_com_alien_touch_AlienJniBridge_nativeHotReloadLive
            Java_com_alien_touch_AlienJniBridge_nativeTapeReplayReload
            Java_com_alien_touch_AlienJniBridge_nativeApplyDeltaAmdp
            Java_com_alien_touch_AlienJniBridge_nativeApplyDeltaAmdpUnverified
            Java_com_alien_touch_AlienJniBridge_nativeTapeStart Java_com_alien_touch_AlienJniBridge_nativeTapeStop
            Java_com_alien_touch_AlienJniBridge_nativeTapeCount)
    elseif(stem STREQUAL "am_jni_mode_dev")
        set(_s am_jni_b_is_release am_jni_b_tape_record am_jni_variant_mode_dev)
    elseif(stem STREQUAL "am_jni_mode_rel")
        set(_s am_jni_b_is_release am_jni_b_tape_record am_jni_variant_mode_rel)
    elseif(stem STREQUAL "am_jni_mode_aot")
        set(_s am_jni_b_is_release am_jni_b_tape_record am_jni_variant_mode_aot)
    elseif(stem STREQUAL "am_jni_embed_off")
        set(_s am_jni_b_embed_vt am_jni_b_embed_alias am_jni_variant_embed_off)
    elseif(stem STREQUAL "am_jni_embed_on")
        set(_s am_jni_b_embed_vt am_jni_b_embed_alias am_jni_variant_embed_on)
    elseif(stem STREQUAL "am_jni_embed_on_demo")
        set(_s am_jni_b_embed_vt am_jni_b_embed_alias am_jni_variant_embed_on_demo)
    elseif(stem STREQUAL "am_jni_embed_on_gen")
        string(HEX "${ALIEN_TOUCH_EMBED_AOT_NAME}" _alias)
        set(_s am_jni_b_embed_vt am_jni_b_embed_alias "am_jni_variant_embed_on_gen_${_alias}")
    else()
        message(FATAL_ERROR "unknown JNI bridge module: ${stem}")
    endif()
    set(${out} "${_s}" PARENT_SCOPE)
endfunction()

function(am_bridge_object key stem)
    am_bridge_expected(${stem} _expected)
    foreach(_sym IN LISTS _expected)
        if(_sym MATCHES "^Java_")
            list(APPEND AM_JNI_JAVA_EXPORTS "${_sym}")
        endif()
    endforeach()
    set(AM_JNI_JAVA_EXPORTS "${AM_JNI_JAVA_EXPORTS}" PARENT_SCOPE)
    set(ALIEN_TOUCH_${key}_OBJ "" CACHE FILEPATH "Optional prebuilt ${stem}.o (already case-restored)")
    set(obj "${ALIEN_TOUCH_${key}_OBJ}")
    if(NOT obj)
        if(NOT EXISTS "${ALIEN_COMPILER}")
            message(FATAL_ERROR "ALIEN_COMPILER not found at '${ALIEN_COMPILER}'; build Alien or pass -DALIEN_TOUCH_${key}_OBJ=<path>.")
        endif()
        if(NOT EXISTS "${ALIEN_RUNNER}")
            message(FATAL_ERROR "ALIEN_RUNNER not found at '${ALIEN_RUNNER}'; build Alien or pass -DALIEN_TOUCH_${key}_OBJ=<path>.")
        endif()
        am_check_case_file()
        set(dir "${AM_BRIDGE_DIR}")
        if(stem STREQUAL "am_jni_embed_on_gen")
            set(dir "${CMAKE_CURRENT_BINARY_DIR}")
        endif()
        set(src "${dir}/${stem}.als")
        set(raw "${CMAKE_CURRENT_BINARY_DIR}/${stem}.raw.o")
        set(obj "${CMAKE_CURRENT_BINARY_DIR}/${stem}.o")
        set(deps "${src}" "${ALIEN_COMPILER}")
        set(compile "${ALIEN_COMPILER}")
        # These use the engine's records, and Typed Alien-S has no imports: compile_layout.aln joins the two files.
        if(stem MATCHES "^am_jni_(jni|finish|bridge|load|reload|dev|v2|v2call)_s$")
            if(NOT EXISTS "${ALIEN_RUNNER}")
                message(FATAL_ERROR "ALIEN_RUNNER not found at '${ALIEN_RUNNER}'; build Alien or pass -DALIEN_TOUCH_${key}_OBJ=<path>.")
            endif()
            set(join "${core}/compile_layout.aln" "${core}/am_layouts.als")
            set(compile "${ALIEN_RUNNER}" --lib-dir "${ALIEN_REPO_ROOT}/lib" ${join} "${ALIEN_COMPILER}")
            list(APPEND deps ${join} "${ALIEN_REPO_ROOT}/lib/touch/layout_build.aln" "${ALIEN_REPO_ROOT}/lib/sh.aln" "${ALIEN_RUNNER}")
        endif()
        # The renamer also reads every export-defining source for pair coverage
        # and imports lib/sh.aln, so all of them are explicit dependencies.
        set(case_deps "${AM_CASE_FILE}" "${AM_BRIDGE_DIR}/rename_jni_case.aln" "${ALIEN_REPO_ROOT}/lib/sh.aln")
        foreach(part plan bridge load aotreg dev v2)
            list(APPEND case_deps "${AM_BRIDGE_DIR}/am_jni_${part}_s.als")
        endforeach()
        add_custom_command(OUTPUT "${obj}" BYPRODUCTS "${raw}"
            COMMAND ${compile} --alien-s --hidden -O2 --verify-ir ${ARGN} --target "${AM_TARGET}" ${AM_TARGET_FLAGS} --file "${src}" --out-obj "${raw}"
            COMMAND "${ALIEN_RUNNER}" --lib-dir "${ALIEN_REPO_ROOT}/lib" "${AM_BRIDGE_DIR}/rename_jni_case.aln" "${AM_BRIDGE_DIR}" "${raw}" "${obj}" --expect-src "${src}"
            DEPENDS ${deps} ${case_deps} "${ALIEN_RUNNER}" VERBATIM)
    else()
        am_check_prebuilt(${key} "${obj}" ${_expected})
    endif()
    target_sources(alien_touch_jni PRIVATE "${obj}")
endfunction()

set(core "${AM_ROOT}/core")
set(touch "${ALIEN_REPO_ROOT}/lib/touch")
# The runtime builder owns which Typed Alien-S variant files a mode joins. One cache
# key per mode, because a shared key would let a cached dev object survive a toggle.
if(ALIEN_TOUCH_AOT_ONLY AND ALIEN_TOUCH_RELEASE)
    set(am_runtime_mode aot-release)
    set(am_runtime_key AOT_RELEASE)
elseif(ALIEN_TOUCH_AOT_ONLY)
    set(am_runtime_mode aot-dev)
    set(am_runtime_key AOT_DEV)
elseif(ALIEN_TOUCH_RELEASE)
    set(am_runtime_mode release)
    set(am_runtime_key RELEASE)
else()
    set(am_runtime_mode dev)
    set(am_runtime_key DEV)
endif()
set(ALIEN_TOUCH_RUNTIME_${am_runtime_key}_OBJ "" CACHE FILEPATH "Optional prebuilt ${am_runtime_mode} am_runtime.o")
set(am_runtime_obj "${ALIEN_TOUCH_RUNTIME_${am_runtime_key}_OBJ}")
if(NOT am_runtime_obj)
    if(NOT EXISTS "${ALIEN_COMPILER}" OR NOT EXISTS "${ALIEN_RUNNER}")
        message(FATAL_ERROR "ALIEN_COMPILER not found at '${ALIEN_COMPILER}' or ALIEN_RUNNER at '${ALIEN_RUNNER}'; build Alien or pass -DALIEN_TOUCH_RUNTIME_${am_runtime_key}_OBJ=<path>.")
    endif()
    set(am_runtime_obj "${CMAKE_CURRENT_BINARY_DIR}/am_runtime_${am_runtime_mode}.o")
    file(GLOB am_runtime_deps CONFIGURE_DEPENDS "${core}/am_runtime*_s.als" "${core}/am_vm_*_s.als" "${core}/am_alloc_*_s.als"
         "${core}/am_thread_*_s.als" "${core}/am_engine_vtable_s.als" "${core}/am_layouts.als"
         "${ALIEN_REPO_ROOT}/lib/touch/layout_build.aln")
    list(REMOVE_ITEM am_runtime_deps "${core}/am_runtime_probe_s.als")
    add_custom_command(OUTPUT "${am_runtime_obj}"
        COMMAND "${ALIEN_RUNNER}" --lib-dir "${ALIEN_REPO_ROOT}/lib" "${core}/build_runtime.aln"
                "${ALIEN_COMPILER}" "${am_runtime_mode}" "${AM_TARGET}" "${am_runtime_obj}" ${AM_TARGET_FLAGS}
        DEPENDS ${am_runtime_deps} "${core}/build_runtime.aln" "${ALIEN_COMPILER}" "${ALIEN_RUNNER}" VERBATIM)
else()
    am_check_prebuilt(RUNTIME_${am_runtime_key} "${am_runtime_obj}")
endif()
add_library(alien_touch_jni SHARED "${am_runtime_obj}")
# Every input is an object the Alien compiler made, so CMake can't infer a language from a source name.
set_target_properties(alien_touch_jni PROPERTIES LINKER_LANGUAGE C)

set(AM_JNI_JAVA_EXPORTS "")
# Bridge scope follows the retired C bridge exactly: bytecode loading needs a VM, the mutable
# registry also survives Wave 3, and release-ness (nativeIsReleaseBuild) is RELEASE alone.
am_bridge_object(JNI_CORE am_jni_core_s --allow-extern-c --allow-static-mut)
am_bridge_object(JNI_XFER am_jni_jni_s --allow-extern-c --allow-static-mut)
am_bridge_object(JNI_FINISH am_jni_finish_s --allow-extern-c)
am_bridge_object(JNI_PLAN am_jni_plan_s --allow-extern-c)
am_bridge_object(JNI_NATIVE am_jni_bridge_s --allow-extern-c)
am_bridge_object(JNI_V2 am_jni_v2_s --allow-extern-c --allow-fp-simd)
am_bridge_object(JNI_V2CALL am_jni_v2call_s --allow-extern-c)
am_bridge_object(JNI_SLAB am_jni_slab_s --allow-static-mut)
if(NOT ALIEN_TOUCH_AOT_ONLY)
    am_bridge_object(JNI_LOAD am_jni_load_s --allow-extern-c)
    if(NOT ALIEN_TOUCH_WAVE3_SHELL)
        am_bridge_object(JNI_AOTREG am_jni_aotreg_s --allow-extern-c --allow-static-mut)
    endif()
    if(NOT ALIEN_TOUCH_RELEASE)
        am_bridge_object(JNI_RELOAD am_jni_reload_s --allow-extern-c)
        am_bridge_object(JNI_DEV am_jni_dev_s --allow-extern-c)
    endif()
endif()
if(ALIEN_TOUCH_RELEASE)
    am_bridge_object(JNI_MODE_RELEASE am_jni_mode_rel)
elseif(ALIEN_TOUCH_AOT_ONLY)
    am_bridge_object(JNI_MODE_AOT am_jni_mode_aot)
else()
    am_bridge_object(JNI_MODE_DEV am_jni_mode_dev --allow-extern-c)
endif()
if(NOT ALIEN_TOUCH_EMBED_AOT)
    am_bridge_object(JNI_EMBED_OFF am_jni_embed_off)
elseif(ALIEN_TOUCH_EMBED_AOT_NAME STREQUAL "demo")
    am_bridge_object(JNI_EMBED_ON_DEMO am_jni_embed_on_demo --allow-static-mut --allow-extern-object am_aot_vtable:72:8:linker)
elseif(ALIEN_TOUCH_EMBED_AOT_NAME STREQUAL "")
    am_bridge_object(JNI_EMBED_ON am_jni_embed_on --allow-extern-object am_aot_vtable:72:8:linker)
elseif(DEFINED ALIEN_TOUCH_JNI_EMBED_ON_GEN_OBJ AND NOT "${ALIEN_TOUCH_JNI_EMBED_ON_GEN_OBJ}" STREQUAL "")
    am_bridge_object(JNI_EMBED_ON_GEN am_jni_embed_on_gen --allow-static-mut --allow-extern-object am_aot_vtable:72:8:linker)
else()
    # Any other alias generates its on-variant: the name as NUL-terminated bytes plus the linked vtable.
    string(HEX "${ALIEN_TOUCH_EMBED_AOT_NAME}" _hex)
    string(LENGTH "${_hex}" _hlen)
    math(EXPR _stop "${_hlen} - 2")
    set(_bytes "")
    foreach(_i RANGE 0 ${_stop} 2)
        string(SUBSTRING "${_hex}" ${_i} 2 _pair)
        math(EXPR _byte "0x${_pair}")
        string(APPEND _bytes " ${_byte}")
    endforeach()
    string(APPEND _bytes " 0")
    math(EXPR _nbytes "(${_hlen} / 2) + 1")
    file(WRITE "${CMAKE_CURRENT_BINARY_DIR}/am_jni_embed_on_gen.als"
        ";;; generated embedded-AOT variant (the alias is the byte list below).\n"
        "(static-data emb-gen (array u8 ${_nbytes}) (${_bytes}))\n"
        "(const-ptr-table am_jni_emb_addrs ((link-addr am_aot_vtable) (static-addr emb-gen)))\n"
        "(def am_jni_b_embed_vt () -> i64 (return (table-ref am_jni_emb_addrs 0)))\n"
        "(def am_jni_b_embed_alias () -> i64 (return (table-ref am_jni_emb_addrs 1)))\n"
        "(def am_jni_variant_embed_on_gen_${_hex} () -> i64 (return 0))\n")
    am_bridge_object(JNI_EMBED_ON_GEN am_jni_embed_on_gen --allow-static-mut --allow-extern-object am_aot_vtable:72:8:linker)
endif()

am_object(JNI_BRIDGE am_touch_jni_bridge "${AM_ROOT}/android")
am_object(JNI_LEAF am_jni_leaf_s "${touch}")
am_object(SDK_LEAF am_sdk_leaf_s "${CMAKE_CURRENT_LIST_DIR}" --allow-fp-simd)
am_object(CORE_LEAF am_core_leaf_s "${touch}")
am_object(CORE_AOT_LEAF am_core_aot_leaf_s "${touch}")
am_object(ANIM_ABI am_anim_abi "${core}" --allow-fp-simd)
am_object(LAYOUT_LEAF am_layout_leaf_s "${core}")
am_object(CODEC_LEAF am_codec_leaf_s "${core}")
am_object(RT_LEAF am_rt_leaf_s "${core}")
am_object(RECONCILE_LEAF am_reconcile_leaf_s "${core}")
am_object(RUNTIME_LEAF am_runtime_leaf_s "${core}")
am_object(AMBS_STREAM am_ambp_stream "${core}")
am_object(HOST_LEAF am_android_leaf_s "${AM_ROOT}/android" --allow-static-mut)
if(NOT ALIEN_TOUCH_AOT_ONLY)
    am_object(VM_LEAF am_vm_leaf_s "${core}")
    if(NOT ALIEN_TOUCH_RELEASE)
        am_object(CORE_RELOAD_LEAF am_core_reload_leaf_s "${touch}")
        am_object(RELOAD_LEAF am_reload_leaf_s "${core}")
        am_object(RELOAD am_reload_s "${core}" --allow-extern-c)
    endif()
endif()

if(ALIEN_TOUCH_EMBED_AOT)
    target_compile_definitions(alien_touch_jni PRIVATE ALIEN_TOUCH_ANDROID_EMBED_AOT)
    if(ALIEN_TOUCH_AOT_SRC)
        if(NOT EXISTS "${ALIEN_TOUCH_AOT_SRC}" OR IS_DIRECTORY "${ALIEN_TOUCH_AOT_SRC}")
            message(FATAL_ERROR "ALIEN_TOUCH_AOT_SRC is not a regular file: '${ALIEN_TOUCH_AOT_SRC}'.")
        endif()
        target_sources(alien_touch_jni PRIVATE "${ALIEN_TOUCH_AOT_SRC}")
    endif()
endif()
foreach(flag ALIEN_TOUCH_RELEASE ALIEN_TOUCH_AOT_ONLY ALIEN_TOUCH_WAVE3_SHELL)
    if(${flag})
        target_compile_definitions(alien_touch_jni PRIVATE ${flag})
    endif()
endforeach()

target_include_directories(alien_touch_jni PRIVATE "${core}" "${CMAKE_CURRENT_BINARY_DIR}")
target_compile_options(alien_touch_jni PRIVATE -Wall -Wextra -Werror -fvisibility=hidden -ffunction-sections -fdata-sections)
# Only this mode's exact JNI entry points and the AOT registry are public. The
# bridge names were collected as each selected module was added above, and the
# hosted JNI object contributes its shared leaf and SDK list, so no wildcard is
# left for another object to smuggle an export through. Attached Java threads
# need their destructor code to stay mapped.
set(jni_map "${CMAKE_CURRENT_BINARY_DIR}/alien_touch_jni.map")
set(_exports ${AM_JNI_JAVA_EXPORTS} ${AM_JNI_HOSTED_EXPORTS})
if(NOT ALIEN_TOUCH_AOT_ONLY AND NOT ALIEN_TOUCH_WAVE3_SHELL)
    list(APPEND _exports am_jni_register_aot_vtable)
endif()
string(JOIN "; " _global ${_exports})
file(GENERATE OUTPUT "${jni_map}" CONTENT "{ global: ${_global}; local: *; };\n")
set_property(TARGET alien_touch_jni APPEND PROPERTY LINK_DEPENDS "${jni_map}")
target_link_options(alien_touch_jni PRIVATE "-Wl,--gc-sections" "-Wl,-z,nodelete" "-Wl,--version-script=${jni_map}")
if(ANDROID OR CMAKE_SYSTEM_NAME STREQUAL "Linux")
    target_link_options(alien_touch_jni PRIVATE "-Wl,--no-undefined")
endif()
if(ANDROID)
    if(AM_ANDROID_ABI STREQUAL "arm64-v8a")
        # The compile flag covers an optional generated app module; the runtime and leaves
        # arrive as Alien objects, and the driver gets the same flag at link time.
        target_compile_options(alien_touch_jni PRIVATE -mno-outline-atomics)
        target_link_options(alien_touch_jni PRIVATE -mno-outline-atomics)
    endif()
    target_link_options(alien_touch_jni PRIVATE "-Wl,-z,max-page-size=16384")
else()
    target_link_libraries(alien_touch_jni PRIVATE pthread)
endif()
