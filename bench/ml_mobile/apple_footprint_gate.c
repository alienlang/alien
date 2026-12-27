/* The main of the Section 7.11 Apple -dead_strip footprint gate (docs/designs/ml/alien-ml-mobile-design.md).
 *
 * bench/ml_mobile/size_report.aln selects each profile: it names every entry point the profile ships as a
 * linker root (`-Wl,-u,_ampk_...`), so dead stripping keeps exactly that profile, and it links this same
 * main without roots or the archive for the empty baseline. The gated footprint is the delta of the two.
 * Only the main stays in C. Typed Alien-S has no main and cannot name an external C function, and a
 * hosted Alien main would put the Alien runtime inside the thing being measured. */
int main(int argc, char **argv) {
    (void)argv;
    return argc == 0;
}
