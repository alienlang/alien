/* Shared host ELF64/PVH loader. boot_elf_s.aln validates all spans before staging. */
#ifndef ALIEN_OS_KVM_BOOT_ELF_H
#define ALIEN_OS_KVM_BOOT_ELF_H
#define MAX_ELF_PHDRS 64u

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
                   offsetof(ElfImage, segs) == 8u && offsetof(ElfImage, nsegs) == 1544u &&
                   offsetof(ElfImage, rw_segments) == 1552u &&
                   offsetof(ElfImage, rw_start) == 1560u && offsetof(ElfImage, rw_end) == 1568u &&
                   offsetof(ElfSeg, addr) == 0u && offsetof(ElfSeg, filesz) == 8u &&
                   offsetof(ElfSeg, data) == 16u,
               "ElfImage/ElfSeg ABI layout must match boot_warm_emit.aln");
_Static_assert(sizeof(Elf64_Phdr) == 56u && PT_LOAD == 1 && PF_X == 1 && PF_W == 2 && PF_R == 4 &&
                   GUEST_PAGE_SIZE == 4096 && PVH_INFO_ADDR == 0x6000 && PVH_LOW_END == 0x7000 &&
                   WARM_GUEST_LOW_GPA == 0x7000 && WARM_GUEST_HIGH_GPA == 0x7fe000,
               "ELF and guest layout must match boot_elf_s.aln");

extern int bw_elf_prep_hdr(const char *, Elf64_Ehdr *, Elf64_Phdr *, uint64_t *, int *, uint64_t *);
extern int bw_elf_stage_segs(int, const Elf64_Phdr *, uint16_t, ElfImage *);
extern void bw_elf_destroy(ElfImage *);
extern void bw_elf_copy_to_ram(const ElfImage *, uint8_t *);
extern int64_t boot_elf_validate(const uint8_t *, int64_t, int64_t, int64_t, int64_t, int64_t,
                                 int64_t, uint8_t *, int64_t);

static void elf64_image_destroy(ElfImage *img) { bw_elf_destroy(img); }
static void elf64_image_copy_to_ram(const ElfImage *img, uint8_t *ram) {
  bw_elf_copy_to_ram(img, ram);
}

static int elf64_load_image(const char *path, uint64_t ram_size, ElfImage *img) {
  static const char *const errors[] = {
      [1] = "e_entry disagrees with the Xen PVH entry",
      [2] = "program header file range out of bounds",
      [3] = "PT_LOAD is both writable and executable",
      [4] = "PT_LOAD missing PF_R",
      [5] = "PT_LOAD is not identity-linked",
      [6] = "PT_LOAD alignment is not a power of two",
      [7] = "PT_LOAD alignment below 4 KiB",
      [8] = "PT_LOAD alignment mismatch",
      [9] = "PT_LOAD overlaps the PVH start_info area",
      [10] = "PT_LOAD overlaps a benchmark witness page",
      [11] = "overlapping ELF64 PT_LOAD segments",
      [12] = "PT_LOAD segments with conflicting W/X share a 4 KiB page",
  };
  elf64_image_destroy(img);
  int fd = -1;
  uint64_t file_size = 0, entry = 0, rw[3];
  Elf64_Ehdr eh;
  Elf64_Phdr phdrs[MAX_ELF_PHDRS];
  int prep_rc = bw_elf_prep_hdr(path, &eh, phdrs, &entry, &fd, &file_size);
  if (prep_rc > 0)
    fprintf(stderr, "kvm_boot: open kernel '%s': %s\n", path, strerror(prep_rc));
  if (prep_rc != 0)
    return -1;

  int64_t rc = boot_elf_validate((const uint8_t *)phdrs, sizeof phdrs, eh.e_phnum, file_size,
                                 ram_size, entry, eh.e_entry, (uint8_t *)rw, sizeof rw);
  if (rc == 0) {
    img->rw_segments = rw[0];
    img->rw_start = rw[1];
    img->rw_end = rw[2];
    if (bw_elf_stage_segs(fd, phdrs, eh.e_phnum, img) == 0) {
      close(fd);
      img->entry = entry;
      return 0;
    }
    fprintf(stderr, "kvm_boot: ELF64 cannot stage PT_LOAD data in '%s'\n", path);
  } else if (rc == -1) {
    fprintf(stderr, "kvm_boot: PVH entry %#" PRIx64 " outside 8 MiB guest RAM\n", entry);
  } else if (rc == -2) {
    fprintf(stderr,
            "kvm_boot: ELF64 PT_LOAD [%#" PRIx64 ", +%#" PRIx64 ") outside usable 8 MiB RAM\n",
            rw[1], rw[2]);
  } else if (rc == -3) {
    fprintf(stderr,
            "kvm_boot: ELF64 '%s' missing executable PT_LOAD covering PVH entry %#" PRIx64 "\n",
            path, entry);
  } else {
    const char *msg = rc > 0 && (uint64_t)rc < sizeof errors / sizeof *errors
                          ? errors[rc]
                          : "invalid program headers";
    fprintf(stderr, "kvm_boot: ELF64 %s in '%s'\n", msg, path);
  }
  if (fd >= 0)
    close(fd);
  elf64_image_destroy(img);
  return -1;
}

#endif /* ALIEN_OS_KVM_BOOT_ELF_H */
