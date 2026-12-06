# Vendored Image Test Fixtures (`tests/data/image/`)

This directory holds 38 small PNG and JPEG fixtures (56 KiB total) verified byte-exact by `tests/exp_image_scale_test.aln`.

## PngSuite Fixtures (22 files)

The following 22 PNG files are copied verbatim from PngSuite (2017jul19), copyright Willem van Schaik, 1996, 2011, used under the permissive PngSuite license in [`LICENSE`](LICENSE):

| Local Filename | Original PngSuite Filename | Coverage |
|---|---|---|
| `png_gray1.png` | `basn0g01.png` | 1-bit grayscale |
| `png_gray2.png` | `basn0g02.png` | 2-bit grayscale |
| `png_gray4.png` | `basn0g04.png` | 4-bit grayscale |
| `png_gray8.png` | `basn0g08.png` | 8-bit grayscale |
| `png_gray16.png` | `basn0g16.png` | 16-bit grayscale |
| `png_rgb8.png` | `basn2c08.png` | 8-bit RGB |
| `png_rgb16.png` | `basn2c16.png` | 16-bit RGB |
| `png_pal1.png` | `basn3p01.png` | 1-bit indexed palette |
| `png_pal4.png` | `basn3p04.png` | 4-bit indexed palette |
| `png_pal8.png` | `basn3p08.png` | 8-bit indexed palette |
| `png_ga8.png` | `basn4a08.png` | 8-bit grayscale + alpha |
| `png_ga16.png` | `basn4a16.png` | 16-bit grayscale + alpha |
| `png_rgba8.png` | `basn6a08.png` | 8-bit RGBA |
| `png_rgba16.png` | `basn6a16.png` | 16-bit RGBA |
| `png_adam7_rgb8.png` | `basi2c08.png` | Adam7 interlaced 8-bit RGB |
| `png_adam7_pal4.png` | `basi3p04.png` | Adam7 interlaced 4-bit palette |
| `png_adam7_rgba16.png` | `basi6a16.png` | Adam7 interlaced 16-bit RGBA |
| `png_trns_pal.png` | `tm3n3p02.png` | 2-bit palette with `tRNS` alpha |
| `png_trns_gray4.png` | `tbbn0g04.png` | 4-bit grayscale with `tRNS` key |
| `png_trns_rgb8.png` | `tbrn2c08.png` | 8-bit RGB with `tRNS` key |
| `png_multi_idat.png` | `oi4n2c16.png` | Multiple `IDAT` chunks (16-bit RGB) |
| `png_bad_crc.png` | `xcsn0g01.png` | Deliberately corrupt `IDAT` CRC (must reject) |

## Synthetic Fixtures (16 files)

Generated locally for this test suite (no external copyright):
- `png_gama_srgb_apng.png`: synthetic 8x8 RGB PNG containing `gAMA=45455`, `sRGB=1`, split `IDAT` chunks (including an empty `IDAT`), and APNG `acTL`/`fcTL`/`fdAT` ancillary chunks.
- `jpg_base_420.jpg`, `jpg_base_422.jpg`, `jpg_base_444.jpg`, `jpg_prog_420.jpg`, `jpg_prog_444.jpg`, `jpg_gray_dri.jpg`, `jpg_prog_dri.jpg`, `jpg_cmyk.jpg`, `jpg_ycck.jpg`, `jpg_exif6_le.jpg`, `jpg_exif8_be.jpg`, `jpg_odd_1x1.jpg`, `jpg_odd_3x19.jpg`, `jpg_scale_256.jpg`, `jpg_prog_256.jpg`: synthetic gradient images encoded via Pillow/libjpeg-turbo covering baseline, progressive (including 256x256 parallel-strip progressive 4:2:0), `4:2:0`/`4:2:2`/`4:4:4`, restart intervals, grayscale, CMYK, Adobe YCCK, little-endian and big-endian EXIF orientations, odd dimensions, and 256x256 throughput fixtures.
