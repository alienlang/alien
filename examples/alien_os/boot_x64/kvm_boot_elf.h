/* Shared host ELF64/PVH loader. Include after the boot RAM and PVH constants.
 * Open/fstat, header validation, Xen PVH note parsing, non-anchored phdr checks, segment staging,
 * RAM copy, and teardown run in dual-arch --strict-unpriv Typed Alien-S (boot_warm_leaves.aln) +
 * Pure-Alien PIC bridge (boot_warm_emit.aln); formal-anchored PT_LOAD checks remain live below. */
#ifndef ALIEN_OS_KVM_BOOT_ELF_H
#define ALIEN_OS_KVM_BOOT_ELF_H

#define MAX_ELF_PHDRS 64u
#define MAX_NOTE_BYTES 4096u
#define XEN_ELFNOTE_PHYS32_ENTRY 18u

typedef struct {
  uint64_t start, end, pg_start, pg_end;
  uint32_t flags;
} MemSpan;

typedef struct {
  uint64_t addr, filesz;
  uint8_t *data;
} ElfSeg;

typedef struct {
  uint64_t entry;
  ElfSeg segs[MAX_ELF_PHDRS];
  size_t nsegs, rw_segments;
  uint64_t rw_start, rw_end;
} ElfImage;

_Static_assert(sizeof(ElfSeg) == 24u && sizeof(ElfImage) == 1576u &&
                   offsetof(ElfImage, segs) == 8u && offsetof(ElfImage, nsegs) == 1544u,
               "ElfImage/ElfSeg ABI layout must match boot_warm_emit.aln");

static uint64_t align_up_u64(uint64_t n, uint64_t al) { return (n + al - 1u) & ~(al - 1u); }

static void elf64_image_destroy(ElfImage *img) {
  ((void (*)(ElfImage *, void (*)(void *)))boot_warm_fn(13u))(img, free);
}

static void elf64_image_copy_to_ram(const ElfImage *img, uint8_t *ram) {
  ((void (*)(const ElfImage *, uint8_t *))boot_warm_fn(14u))(img, ram);
}

static int elf64_fail(int fd, ElfImage *img, const char *fmt, const char *path) {
  fprintf(stderr, fmt, path);
  if (fd >= 0)
    close(fd);
  elf64_image_destroy(img);
  return -1;
}

/* Validate every span before reading any payload into a private staging image. */
static int elf64_load_image(const char *path, uint64_t ram_size, ElfImage *img) {
  elf64_image_destroy(img);
  int fd = -1;
  uint64_t file_size = 0, entry = 0;
  Elf64_Ehdr eh;
  Elf64_Phdr phdrs[MAX_ELF_PHDRS];
  int hrc = ((int (*)(const char *, Elf64_Ehdr *, Elf64_Phdr *, uint64_t *, int *,
                      uint64_t *))boot_warm_fn(10u))(path, &eh, phdrs, &entry, &fd, &file_size);
  if (hrc != 0) {
    if (hrc > 0)
      fprintf(stderr, "kvm_boot: open kernel '%s': %s\n", path, strerror(hrc));
    return -1;
  }
  if (entry != eh.e_entry)
    return elf64_fail(fd, img, "kvm_boot: ELF64 e_entry disagrees with the Xen PVH entry in '%s'\n",
                      path);
  if (entry >= ram_size) {
    fprintf(stderr, "kvm_boot: PVH entry %#" PRIx64 " outside 8 MiB guest RAM\n", entry);
    goto fail;
  }

  MemSpan spans[MAX_ELF_PHDRS];
  size_t nspans = 0;
  int entry_covered = 0;

  for (uint16_t i = 0; i < eh.e_phnum; ++i) {
    const Elf64_Phdr *ph = &phdrs[i];
    if (ph->p_offset > file_size || ph->p_filesz > file_size - ph->p_offset)
      return elf64_fail(fd, img,
                        "kvm_boot: ELF64 program header file range out of bounds in '%s'\n", path);
    if (ph->p_type != PT_LOAD)
      continue;
    if ((ph->p_flags & (PF_W | PF_X)) == (PF_W | PF_X))
      return elf64_fail(fd, img,
                        "kvm_boot: ELF64 PT_LOAD is both writable and executable in '%s'\n", path);
    if ((ph->p_flags & PF_R) == 0u)
      return elf64_fail(fd, img, "kvm_boot: ELF64 PT_LOAD missing PF_R in '%s'\n", path);
    uint64_t addr = ph->p_paddr;
    if (addr != ph->p_vaddr)
      return elf64_fail(fd, img, "kvm_boot: ELF64 PT_LOAD is not identity-linked in '%s'\n", path);
    if (ph->p_align == 0u || (ph->p_align & (ph->p_align - 1u)) != 0u) {
      fprintf(stderr, "kvm_boot: ELF64 PT_LOAD alignment is not a power of two in '%s'\n", path);
      goto fail;
    }
    if (ph->p_align < GUEST_PAGE_SIZE) {
      fprintf(stderr, "kvm_boot: ELF64 PT_LOAD alignment below 4 KiB in '%s'\n", path);
      goto fail;
    }
    if (((ph->p_offset ^ addr) & (ph->p_align - 1u)) != 0u)
      return elf64_fail(fd, img, "kvm_boot: ELF64 PT_LOAD alignment mismatch in '%s'\n", path);
    if (ph->p_memsz == 0u)
      continue;
    if (addr < GUEST_PAGE_SIZE || addr >= ram_size || ph->p_memsz > ram_size - addr) {
      fprintf(stderr,
              "kvm_boot: ELF64 PT_LOAD [%#" PRIx64 ", +%#" PRIx64 ") outside usable 8 MiB RAM\n",
              addr, (uint64_t)ph->p_memsz);
      goto fail;
    }
    uint64_t end = addr + ph->p_memsz;
    uint64_t pg_start = addr & ~(GUEST_PAGE_SIZE - 1u);
    uint64_t pg_end = align_up_u64(end, GUEST_PAGE_SIZE);
    if (addr < PVH_LOW_END && PVH_INFO_ADDR < end)
      return elf64_fail(fd, img,
                        "kvm_boot: ELF64 PT_LOAD overlaps the PVH start_info area in '%s'\n", path);
    if (vblk_ranges_overlap(addr, ph->p_memsz, WARM_GUEST_LOW_GPA, GUEST_PAGE_SIZE) ||
        vblk_ranges_overlap(addr, ph->p_memsz, WARM_GUEST_HIGH_GPA, 2u * GUEST_PAGE_SIZE))
      return elf64_fail(
          fd, img, "kvm_boot: ELF64 PT_LOAD overlaps a benchmark witness page in '%s'\n", path);
    for (size_t j = 0; j < nspans; ++j) {
      if (addr < spans[j].end && spans[j].start < end)
        return elf64_fail(fd, img, "kvm_boot: overlapping ELF64 PT_LOAD segments in '%s'\n", path);
      if (pg_start < spans[j].pg_end && spans[j].pg_start < pg_end &&
          ((ph->p_flags ^ spans[j].flags) & (PF_W | PF_X)) != 0u)
        return elf64_fail(
            fd, img,
            "kvm_boot: ELF64 PT_LOAD segments with conflicting W/X share a 4 KiB page in '%s'\n",
            path);
    }
    spans[nspans++] = (MemSpan){addr, end, pg_start, pg_end, ph->p_flags};
    if ((ph->p_flags & PF_W) != 0u && ph->p_filesz > 0u) {
      ++img->rw_segments;
      img->rw_start = pg_start;
      img->rw_end = pg_end;
    }
    if ((ph->p_flags & PF_X) != 0u && entry >= addr && entry < addr + ph->p_filesz) {
      entry_covered = 1;
    }
  }

  if (!entry_covered) {
    fprintf(stderr,
            "kvm_boot: ELF64 '%s' missing executable PT_LOAD covering PVH entry %#" PRIx64 "\n",
            path, entry);
    goto fail;
  }
  if (((int (*)(int, const Elf64_Phdr *, uint16_t, ElfImage *, void *(*)(size_t)))boot_warm_fn(
          11u))(fd, phdrs, eh.e_phnum, img, malloc) != 0)
    return elf64_fail(fd, img, "kvm_boot: cannot stage ELF64 PT_LOAD data '%s'\n", path);
  close(fd);
  img->entry = entry;
  return 0;

fail:
  close(fd);
  elf64_image_destroy(img);
  return -1;
}

#endif /* ALIEN_OS_KVM_BOOT_ELF_H */
