/* Shared host ELF64/PVH loader. Include after the boot RAM and PVH constants. */
#ifndef ALIEN_OS_KVM_BOOT_ELF_H
#define ALIEN_OS_KVM_BOOT_ELF_H

#define MAX_ELF_PHDRS 64u
#define MAX_NOTE_BYTES 4096u
#define XEN_ELFNOTE_PHYS32_ENTRY 18u

static int pread_exact(int fd, void *buf, size_t len, uint64_t off) {
    uint8_t *dst = (uint8_t *)buf;
    size_t done = 0;
    while (done < len) {
        ssize_t n = pread(fd, dst + done, len - done, (off_t)(off + done));
        if (n < 0) {
            if (errno == EINTR) continue;
            return -1;
        }
        if (n == 0) return -1;
        done += (size_t)n;
    }
    return 0;
}

/* ---- Validated ELF64 PT_LOAD loader ---- */
typedef struct {
    uint64_t start;
    uint64_t end;
    uint64_t pg_start;
    uint64_t pg_end;
    uint32_t flags;
} MemSpan;

static uint64_t align_up_u64(uint64_t n, uint64_t al) { return (n + al - 1u) & ~(al - 1u); }

/* Scans one PT_NOTE segment for "Xen" XEN_ELFNOTE_PHYS32_ENTRY notes; conflicting notes fail. */
static int elf64_scan_pvh_note(const uint8_t *buf, uint64_t size, uint64_t al, uint64_t *entry,
                               int *found) {
    uint64_t pos = 0;
    while (pos < size) {
        if (size - pos < 12u) return -1;
        uint32_t namesz, descsz, type;
        memcpy(&namesz, buf + pos, 4);
        memcpy(&descsz, buf + pos + 4, 4);
        memcpy(&type, buf + pos + 8, 4);
        uint64_t name_off = pos + 12u;
        uint64_t name_span = align_up_u64(namesz, al);
        if (name_span > size - name_off) return -1;
        uint64_t desc_off = name_off + name_span;
        uint64_t desc_span = align_up_u64(descsz, al);
        if (desc_span > size - desc_off) return -1;
        if (namesz == 4u && memcmp(buf + name_off, "Xen", 4) == 0 && type == XEN_ELFNOTE_PHYS32_ENTRY) {
            if (descsz != sizeof(uint32_t)) return -1;
            uint64_t v = vblk_rd32(buf + desc_off);
            if (*found && v != *entry) return -1;
            *entry = v;
            *found = 1;
        }
        pos = desc_off + desc_span;
    }
    return 0;
}

/* Resolves the PVH 32-bit entry point, which this VMM uses instead of e_entry. */
static int elf64_find_pvh_entry(int fd, uint64_t file_size, const Elf64_Phdr *phdrs, uint16_t n,
                                uint64_t *out_entry) {
    int found = 0;
    for (uint16_t i = 0; i < n; ++i) {
        const Elf64_Phdr *ph = &phdrs[i];
        if (ph->p_type != PT_NOTE) continue;
        uint8_t buf[MAX_NOTE_BYTES];
        if (ph->p_offset > file_size || ph->p_filesz > file_size - ph->p_offset ||
            ph->p_filesz > sizeof buf || pread_exact(fd, buf, (size_t)ph->p_filesz, ph->p_offset) != 0 ||
            elf64_scan_pvh_note(buf, ph->p_filesz, ph->p_align == 8u ? 8u : 4u, out_entry, &found) != 0)
            return -1;
    }
    return found ? 0 : -1;
}

typedef struct {
    uint64_t addr;
    uint64_t filesz;
    uint8_t *data;
} ElfSeg;

typedef struct {
    uint64_t entry;
    ElfSeg segs[MAX_ELF_PHDRS];
    size_t nsegs, rw_segments;
    uint64_t rw_start, rw_end;
} ElfImage;

static void elf64_image_destroy(ElfImage *img) {
    for (size_t i = 0; i < img->nsegs; ++i) free(img->segs[i].data);
    memset(img, 0, sizeof *img);
}

static void elf64_image_copy_to_ram(const ElfImage *img, uint8_t *ram) {
    for (size_t i = 0; i < img->nsegs; ++i) {
        if (img->segs[i].filesz > 0u) {
            memcpy(ram + img->segs[i].addr, img->segs[i].data, (size_t)img->segs[i].filesz);
        }
    }
}

/* Validates ELF64 headers, PVH note, and PT_LOAD bounds/non-overlap; optionally copies segments
 * directly into ram or into an in-memory ElfImage for warm-VM reloads. */
static int elf64_load_impl(const char *path, uint8_t *ram, ElfImage *img, uint64_t ram_size,
                           uint64_t *out_entry) {
    if (img != NULL) memset(img, 0, sizeof *img);
    int fd = open(path, O_RDONLY | O_CLOEXEC);
    if (fd < 0) {
        fprintf(stderr, "kvm_boot: open kernel '%s': %s\n", path, strerror(errno));
        return -1;
    }
    struct stat st;
    if (fstat(fd, &st) != 0 || !S_ISREG(st.st_mode) || st.st_size < (off_t)sizeof(Elf64_Ehdr)) {
        fprintf(stderr, "kvm_boot: invalid kernel file '%s'\n", path);
        close(fd);
        return -1;
    }
    uint64_t file_size = (uint64_t)st.st_size;

    Elf64_Ehdr eh;
    if (pread_exact(fd, &eh, sizeof eh, 0u) != 0) {
        fprintf(stderr, "kvm_boot: failed to read ELF64 header '%s'\n", path);
        close(fd);
        return -1;
    }
    if (memcmp(eh.e_ident, ELFMAG, SELFMAG) != 0 || eh.e_ident[EI_CLASS] != ELFCLASS64 ||
        eh.e_ident[EI_DATA] != ELFDATA2LSB || eh.e_ident[EI_VERSION] != EV_CURRENT ||
        eh.e_version != EV_CURRENT || eh.e_type != ET_EXEC || eh.e_machine != EM_X86_64 ||
        eh.e_ehsize != sizeof(Elf64_Ehdr) || eh.e_phentsize != sizeof(Elf64_Phdr) ||
        eh.e_phnum == 0 || eh.e_phnum > MAX_ELF_PHDRS) {
        fprintf(stderr, "kvm_boot: unsupported or invalid ELF64 header in '%s'\n", path);
        close(fd);
        return -1;
    }
    uint64_t ph_bytes = (uint64_t)eh.e_phnum * (uint64_t)sizeof(Elf64_Phdr);
    if (eh.e_phoff < sizeof eh || eh.e_phoff > file_size || ph_bytes > file_size - eh.e_phoff) {
        fprintf(stderr, "kvm_boot: ELF64 program headers out of bounds in '%s'\n", path);
        close(fd);
        return -1;
    }
    Elf64_Phdr phdrs[MAX_ELF_PHDRS];
    if (pread_exact(fd, phdrs, (size_t)ph_bytes, eh.e_phoff) != 0) {
        fprintf(stderr, "kvm_boot: failed to read ELF64 program headers '%s'\n", path);
        close(fd);
        return -1;
    }
    uint64_t entry = 0;
    if (elf64_find_pvh_entry(fd, file_size, phdrs, eh.e_phnum, &entry) != 0) {
        fprintf(stderr, "kvm_boot: '%s' has no valid Xen PVH XEN_ELFNOTE_PHYS32_ENTRY note\n", path);
        close(fd);
        return -1;
    }
    if (entry >= ram_size) {
        fprintf(stderr, "kvm_boot: PVH entry %#" PRIx64 " outside 8 MiB guest RAM\n", entry);
        close(fd);
        return -1;
    }

    MemSpan spans[MAX_ELF_PHDRS];
    size_t nspans = 0;
    int entry_covered = 0;

    for (uint16_t i = 0; i < eh.e_phnum; ++i) {
        const Elf64_Phdr *ph = &phdrs[i];
        if (ph->p_type == PT_INTERP || ph->p_type == PT_DYNAMIC) {
            fprintf(stderr, "kvm_boot: dynamic ELF64 kernel not supported ('%s')\n", path);
            goto fail;
        }
        if (ph->p_type != PT_LOAD) continue;
        if (ph->p_filesz > ph->p_memsz) {
            fprintf(stderr, "kvm_boot: ELF64 PT_LOAD filesz > memsz in '%s'\n", path);
            goto fail;
        }
        if (ph->p_offset > file_size || ph->p_filesz > file_size - ph->p_offset) {
            fprintf(stderr, "kvm_boot: ELF64 PT_LOAD file range out of bounds in '%s'\n", path);
            goto fail;
        }
        if ((ph->p_flags & ~UINT32_C(7)) != 0u) {
            fprintf(stderr, "kvm_boot: ELF64 PT_LOAD has unsupported flags %#x in '%s'\n",
                    (unsigned)ph->p_flags, path);
            goto fail;
        }
        if ((ph->p_flags & (PF_W | PF_X)) == (PF_W | PF_X)) {
            fprintf(stderr, "kvm_boot: ELF64 PT_LOAD is both writable and executable in '%s'\n", path);
            goto fail;
        }
        if (ph->p_memsz == 0) continue;
        if ((ph->p_flags & PF_R) == 0u) {
            fprintf(stderr, "kvm_boot: ELF64 PT_LOAD missing PF_R in '%s'\n", path);
            goto fail;
        }

        uint64_t addr = (ph->p_paddr != 0u) ? ph->p_paddr : ph->p_vaddr;
        if (ph->p_align > 1u) {
            if ((ph->p_align & (ph->p_align - 1u)) != 0u) {
                fprintf(stderr, "kvm_boot: ELF64 PT_LOAD alignment is not a power of two in '%s'\n", path);
                goto fail;
            }
            if (((ph->p_offset ^ addr) & (ph->p_align - 1u)) != 0u ||
                ((ph->p_offset ^ ph->p_vaddr) & (ph->p_align - 1u)) != 0u) {
                fprintf(stderr, "kvm_boot: ELF64 PT_LOAD alignment mismatch in '%s'\n", path);
                goto fail;
            }
        }
        if (addr < GUEST_PAGE_SIZE || addr >= ram_size || ph->p_memsz > ram_size - addr) {
            fprintf(stderr, "kvm_boot: ELF64 PT_LOAD [%#" PRIx64 ", +%#" PRIx64 ") outside usable 8 MiB RAM\n",
                    addr, (uint64_t)ph->p_memsz);
            goto fail;
        }
        uint64_t end = addr + ph->p_memsz;
        uint64_t pg_start = addr & ~(GUEST_PAGE_SIZE - 1u);
        uint64_t pg_end = align_up_u64(end, GUEST_PAGE_SIZE);
        if (img && (vblk_ranges_overlap(addr, ph->p_memsz, WARM_GUEST_LOW_GPA, GUEST_PAGE_SIZE) ||
                    vblk_ranges_overlap(addr, ph->p_memsz, WARM_GUEST_HIGH_GPA, 2u * GUEST_PAGE_SIZE))) {
            fprintf(stderr, "kvm_boot: warm ELF PT_LOAD overlaps a benchmark witness page\n");
            goto fail;
        }
        if (addr < PVH_LOW_END && PVH_INFO_ADDR < end) {
            fprintf(stderr, "kvm_boot: ELF64 PT_LOAD overlaps the PVH start_info area in '%s'\n", path);
            goto fail;
        }
        for (size_t j = 0; j < nspans; ++j) {
            if (addr < spans[j].end && spans[j].start < end) {
                fprintf(stderr, "kvm_boot: overlapping ELF64 PT_LOAD segments in '%s'\n", path);
                goto fail;
            }
            if (pg_start < spans[j].pg_end && spans[j].pg_start < pg_end &&
                ((ph->p_flags ^ spans[j].flags) & (PF_W | PF_X)) != 0u) {
                fprintf(stderr, "kvm_boot: ELF64 PT_LOAD segments with conflicting W/X share a 4 KiB page in '%s'\n",
                        path);
                goto fail;
            }
        }
        spans[nspans].start = addr;
        spans[nspans].end = end;
        spans[nspans].pg_start = pg_start;
        spans[nspans].pg_end = pg_end;
        spans[nspans].flags = ph->p_flags;
        ++nspans;

        if (ram != NULL) {
            if (ph->p_filesz > 0u && pread_exact(fd, ram + addr, (size_t)ph->p_filesz, ph->p_offset) != 0) {
                fprintf(stderr, "kvm_boot: failed to read ELF64 PT_LOAD data '%s'\n", path);
                goto fail;
            }
        } else if (img != NULL) {
            if ((ph->p_flags & PF_W) != 0u) {
                if ((ph->p_flags & (PF_R | PF_X)) != PF_R) {
                    fprintf(stderr, "kvm_boot: warm ELF needs non-executable read/write data\n");
                    goto fail;
                }
                /* File-backed RW PT_LOAD (.data + hot .bss) defines unlogged Slot 0;
                 * pure NOBITS RW PT_LOAD (.bss.cold, p_filesz == 0) stays dirty-logged in Slot 2. */
                if (ph->p_filesz > 0u) {
                    ++img->rw_segments;
                    img->rw_start = pg_start;
                    img->rw_end = pg_end;
                }
            }
            ElfSeg *seg = &img->segs[img->nsegs];
            seg->addr = addr;
            seg->filesz = ph->p_filesz;
            seg->data = NULL;
            if (ph->p_filesz > 0u) {
                seg->data = (uint8_t *)malloc((size_t)ph->p_filesz);
                if (seg->data == NULL) {
                    fprintf(stderr, "kvm_boot: out of memory loading ELF64 segment '%s'\n", path);
                    goto fail;
                }
                if (pread_exact(fd, seg->data, (size_t)ph->p_filesz, ph->p_offset) != 0) {
                    fprintf(stderr, "kvm_boot: failed to read ELF64 PT_LOAD data '%s'\n", path);
                    free(seg->data);
                    seg->data = NULL;
                    goto fail;
                }
            }
            ++img->nsegs;
        }
        /* Require the PVH entry inside file-backed executable bytes (reject BSS-only entry). */
        if ((ph->p_flags & PF_X) != 0u && entry >= addr && entry < addr + ph->p_filesz) {
            entry_covered = 1;
        }
    }

    close(fd);
    if (nspans == 0 || !entry_covered) {
        fprintf(stderr, "kvm_boot: ELF64 '%s' missing executable PT_LOAD covering PVH entry %#" PRIx64 "\n",
                path, entry);
        if (img != NULL) elf64_image_destroy(img);
        return -1;
    }
    if (img != NULL) img->entry = entry;
    if (out_entry != NULL) *out_entry = entry;
    return 0;

fail:
    close(fd);
    if (img != NULL) elf64_image_destroy(img);
    return -1;
}

static inline int elf64_load_into_ram(const char *path, uint8_t *ram, uint64_t ram_size, uint64_t *out_entry) {
    return elf64_load_impl(path, ram, NULL, ram_size, out_entry);
}

static int elf64_load_image(const char *path, uint64_t ram_size, ElfImage *img) {
    return elf64_load_impl(path, NULL, img, ram_size, NULL);
}

#endif /* ALIEN_OS_KVM_BOOT_ELF_H */
