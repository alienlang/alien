// Linker wraps for the media fault suite. This file links only into the suite's own copy of the arms, never into a
// shipped arm, and it makes libpng warn on one chosen write so the suite can tell a warm-up warning (the first
// write) from one that arrives only during the timed repetitions. MEDIA_FAULT_WARN_AT is "1" or "2" and names that
// write, counting from one; without it the wraps pass straight through.
#include <png.h>
#include <stdlib.h>
#include <string.h>

static png_error_ptr fault_warning_fn;
static int fault_writes;

png_structp __real_png_create_write_struct(png_const_charp, png_voidp, png_error_ptr, png_error_ptr);
void __real_png_write_image(png_const_structrp, png_bytepp);

png_structp __wrap_png_create_write_struct(png_const_charp ver, png_voidp eptr, png_error_ptr efn, png_error_ptr wfn) {
  fault_warning_fn = wfn;
  return __real_png_create_write_struct(ver, eptr, efn, wfn);
}

void __wrap_png_write_image(png_const_structrp png, png_bytepp rows) {
  __real_png_write_image(png, rows);
  const char *at = getenv("MEDIA_FAULT_WARN_AT");
  if (at && fault_warning_fn && ++fault_writes <= 2 && strcmp(at, fault_writes == 1 ? "1" : "2") == 0)
    fault_warning_fn((png_structp)png, "injected write warning");
}
