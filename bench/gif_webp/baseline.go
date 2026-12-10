// Pure Go stdlib image/gif and BMP24/32 benchmark baseline (zero external dependencies).
package main

import (
	"bytes"
	"crypto/sha256"
	"encoding/binary"
	"fmt"
	"image"
	"image/color"
	"image/gif"
	"os"
	"path/filepath"
	"time"
)

func decodeGifAll(raw []byte, verify bool) ([]byte, uint64) {
	g, err := gif.DecodeAll(bytes.NewReader(raw))
	if err != nil {
		panic(err)
	}
	w, h := g.Config.Width, g.Config.Height
	canvas := make([]byte, w*h*4)
	prev := make([]byte, w*h*4)
	var bg [4]byte
	if pal, ok := g.Config.ColorModel.(color.Palette); ok && int(g.BackgroundIndex) < len(pal) {
		r, gg, b, a := pal[g.BackgroundIndex].RGBA()
		bg = [4]byte{uint8(r >> 8), uint8(gg >> 8), uint8(b >> 8), uint8(a >> 8)}
	}
	for i := 0; i < len(canvas); i += 4 {
		canvas[i], canvas[i+1], canvas[i+2], canvas[i+3] = bg[0], bg[1], bg[2], bg[3]
	}
	var acc bytes.Buffer
	var sink uint64
	for idx, frame := range g.Image {
		disp := byte(0)
		if idx < len(g.Disposal) {
			disp = g.Disposal[idx]
		}
		if disp == gif.DisposalPrevious {
			copy(prev, canvas)
		}
		pal := make([][4]byte, len(frame.Palette))
		for k, c := range frame.Palette {
			r, gg, bl, a := c.RGBA()
			pal[k] = [4]byte{uint8(r >> 8), uint8(gg >> 8), uint8(bl >> 8), uint8(a >> 8)}
		}
		b := frame.Bounds()
		for y := b.Min.Y; y < b.Max.Y; y++ {
			srcRow := (y - b.Min.Y) * frame.Stride
			dstRow := (y*w + b.Min.X) * 4
			for x := 0; x < b.Dx(); x++ {
				px := pal[frame.Pix[srcRow+x]]
				if px[3] == 0 {
					continue
				}
				o := dstRow + x*4
				canvas[o], canvas[o+1], canvas[o+2], canvas[o+3] = px[0], px[1], px[2], px[3]
			}
		}
		if verify {
			sum := sha256.Sum256(canvas)
			acc.Write(sum[:])
		} else {
			sink += uint64(canvas[0]) + uint64(canvas[len(canvas)-1])
		}
		if disp == gif.DisposalBackground {
			for y := b.Min.Y; y < b.Max.Y; y++ {
				dstRow := (y*w + b.Min.X) * 4
				for x := 0; x < b.Dx(); x++ {
					o := dstRow + x*4
					canvas[o], canvas[o+1], canvas[o+2], canvas[o+3] = bg[0], bg[1], bg[2], bg[3]
				}
			}
		} else if disp == gif.DisposalPrevious {
			copy(canvas, prev)
		}
	}
	return acc.Bytes(), sink
}

func decodeBMP(raw []byte) []byte {
	off := int(binary.LittleEndian.Uint32(raw[10:14]))
	w := int(int32(binary.LittleEndian.Uint32(raw[18:22])))
	rh := int(int32(binary.LittleEndian.Uint32(raw[22:26])))
	top := rh < 0
	h := rh
	if top {
		h = -rh
	}
	bpp := int(binary.LittleEndian.Uint16(raw[28:30]))
	stride := ((bpp*w + 31) >> 5) << 2
	out := make([]byte, w*h*4)
	for y := 0; y < h; y++ {
		sy := h - 1 - y
		if top {
			sy = y
		}
		sp := off + sy*stride
		dp := y * w * 4
		if bpp == 24 {
			for x := 0; x < w; x++ {
				out[dp+x*4+0] = raw[sp+x*3+2]
				out[dp+x*4+1] = raw[sp+x*3+1]
				out[dp+x*4+2] = raw[sp+x*3+0]
				out[dp+x*4+3] = 255
			}
		} else {
			for x := 0; x < w; x++ {
				out[dp+x*4+0] = raw[sp+x*4+2]
				out[dp+x*4+1] = raw[sp+x*4+1]
				out[dp+x*4+2] = raw[sp+x*4+0]
				out[dp+x*4+3] = raw[sp+x*4+3]
			}
		}
	}
	return out
}

func main() {
	if len(os.Args) < 4 {
		os.Exit(2)
	}
	dir, wl, mode := os.Args[1], os.Args[2], os.Args[3]
	verify := mode == "verify"
	outPath := filepath.Join(dir, "go-"+wl+".out")

	switch wl {
	case "gif-dec-ios", "gif-dec-60":
		fn := "anim60_512.gif"
		reps := 3
		if wl == "gif-dec-ios" {
			fn = "ios.gif"
			reps = 1
		}
		raw, err := os.ReadFile(filepath.Join(dir, fn))
		if err != nil {
			panic(err)
		}
		if verify {
			h, _ := decodeGifAll(raw, true)
			if err := os.WriteFile(outPath, h, 0644); err != nil {
				panic(err)
			}
		} else {
			if reps > 1 {
				decodeGifAll(raw, false)
			}
			t0 := time.Now()
			var sink uint64
			for r := 0; r < reps; r++ {
				_, s := decodeGifAll(raw, false)
				sink += s
			}
			dt := time.Since(t0)
			if sink == ^uint64(0) {
				fmt.Fprint(os.Stderr, "0")
			}
			fmt.Printf("%.3f\n", float64(dt.Nanoseconds())/(float64(reps)*1e6))
		}
	case "gif-enc-512":
		raw, err := os.ReadFile(filepath.Join(dir, "raw_512.rgba"))
		if err != nil {
			panic(err)
		}
		img := &image.NRGBA{Pix: raw, Stride: 512 * 4, Rect: image.Rect(0, 0, 512, 512)}
		if verify {
			var buf bytes.Buffer
			if err := gif.Encode(&buf, img, &gif.Options{NumColors: 256}); err != nil {
				panic(err)
			}
			if err := os.WriteFile(outPath, buf.Bytes(), 0644); err != nil {
				panic(err)
			}
		} else {
			var warm bytes.Buffer
			_ = gif.Encode(&warm, img, &gif.Options{NumColors: 256})
			t0 := time.Now()
			var sink int
			for r := 0; r < 5; r++ {
				var buf bytes.Buffer
				if err := gif.Encode(&buf, img, &gif.Options{NumColors: 256}); err != nil {
					panic(err)
				}
				sink += buf.Len()
			}
			dt := time.Since(t0)
			if sink == 0 {
				fmt.Fprint(os.Stderr, "0")
			}
			fmt.Printf("%.3f\n", float64(dt.Nanoseconds())/(5.0*1e6))
		}
	case "bmp-dec-1024":
		b24, err := os.ReadFile(filepath.Join(dir, "img_1024.bmp24"))
		if err != nil {
			panic(err)
		}
		b32, err := os.ReadFile(filepath.Join(dir, "img_1024.bmp32"))
		if err != nil {
			panic(err)
		}
		if verify {
			p1 := decodeBMP(b24)
			p2 := decodeBMP(b32)
			both := append(p1, p2...)
			if err := os.WriteFile(outPath, both, 0644); err != nil {
				panic(err)
			}
		} else {
			_ = decodeBMP(b24)
			_ = decodeBMP(b32)
			t0 := time.Now()
			var sink uint64
			for r := 0; r < 10; r++ {
				p1 := decodeBMP(b24)
				p2 := decodeBMP(b32)
				sink += uint64(p1[0]) + uint64(p2[0])
			}
			dt := time.Since(t0)
			if sink == ^uint64(0) {
				fmt.Fprint(os.Stderr, "0")
			}
			fmt.Printf("%.3f\n", float64(dt.Nanoseconds())/(10.0*1e6))
		}
	case "check-gif":
		raw, err := os.ReadFile(mode)
		if err != nil {
			panic(err)
		}
		g, err := gif.DecodeAll(bytes.NewReader(raw))
		if err != nil || g.Config.Width != 512 || g.Config.Height != 512 || len(g.Image) < 1 {
			fmt.Fprintf(os.Stderr, "go gif check failed: %v\n", err)
			os.Exit(1)
		}
		fmt.Println("OK")
	default:
		os.Exit(2)
	}
}
