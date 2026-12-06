// Pure Go baseline using the gozxing matrix and Reed-Solomon APIs.
package main

import (
	"fmt"
	"os"
	"strconv"
	"time"

	z "github.com/makiuchi-d/gozxing"
	"github.com/makiuchi-d/gozxing/common/reedsolomon"
	"github.com/makiuchi-d/gozxing/qrcode/decoder"
	"github.com/makiuchi-d/gozxing/qrcode/encoder"
)

func check(err error) {
	if err != nil {
		panic(err)
	}
}
func load(path string) []byte {
	p, err := os.ReadFile(path)
	check(err)
	return p
}
func save(path string, data []byte) { check(os.WriteFile(path, data, 0644)) }

func encodeRS(data []byte, blocks int) []byte {
	out := make([]byte, 255*blocks)
	codec := reedsolomon.NewReedSolomonEncoder(reedsolomon.GenericGF_QR_CODE_FIELD_256)
	word := make([]int, 255)
	for i := 0; i < blocks; i++ {
		for j := 0; j < 223; j++ {
			word[j] = int(data[i*223+j])
		}
		check(codec.Encode(word, 32))
		for j, c := range word {
			out[i*255+j] = byte(c)
		}
	}
	return out
}
func decodeRS(data []byte, blocks int) []byte {
	out := make([]byte, 223*blocks)
	codec := reedsolomon.NewReedSolomonDecoder(reedsolomon.GenericGF_QR_CODE_FIELD_256)
	word := make([]int, 255)
	for i := 0; i < blocks; i++ {
		for j := range word {
			word[j] = int(data[i*255+j])
		}
		check(codec.Decode(word, 32))
		for j := 0; j < 223; j++ {
			out[i*223+j] = byte(word[j])
		}
	}
	return out
}
func encodeQR(data []byte, size int) []byte {
	eccs := []decoder.ErrorCorrectionLevel{decoder.ErrorCorrectionLevel_L, decoder.ErrorCorrectionLevel_M, decoder.ErrorCorrectionLevel_Q, decoder.ErrorCorrectionLevel_H}
	out := make([]byte, 0, size)
	for i := 0; i < 200; i++ {
		qr, err := encoder.Encoder_encode(string(data[7*i:7*i+7]), eccs[(i+i/40)%4], map[z.EncodeHintType]interface{}{
			z.EncodeHintType_QR_VERSION:      1 + i%40,
			z.EncodeHintType_QR_MASK_PATTERN: (3*i + i/40) % 8,
		})
		check(err)
		for _, row := range qr.GetMatrix().GetArray() {
			for _, b := range row {
				out = append(out, byte(b))
			}
		}
	}
	return out
}
func decodeQR(data []byte) []byte {
	codec := decoder.NewDecoder()
	out := make([]byte, 0, 1400)
	p := 0
	for i := 0; i < 200; i++ {
		n := 21 + (i%40)*4
		matrix, err := z.NewBitMatrix(n, n)
		check(err)
		for j := 0; j < n*n; j++ {
			if data[p+j] == 1 {
				matrix.Set(j%n, j/n)
			}
		}
		p += n * n
		res, err := codec.DecodeWithoutHint(matrix)
		check(err)
		out = append(out, res.GetText()...)
	}
	return out
}
func main() {
	root, prefix := os.Args[1], os.Args[2]
	blocks, err := strconv.Atoi(os.Args[3])
	check(err)
	m, w, p, q := load(root+"/rs.msg"), load(root+"/rs.noisy"), load(root+"/qr.msg"), load(root+"/qr.clean")
	t0 := time.Now()
	rse := encodeRS(m, blocks)
	t1 := time.Now()
	rsd := decodeRS(w, blocks)
	t2 := time.Now()
	qre := encodeQR(p, len(q))
	t3 := time.Now()
	qrd := decodeQR(q)
	t4 := time.Now()
	save(prefix+".rs.enc", rse)
	save(prefix+".rs.dec", rsd)
	save(prefix+".qr.enc", qre)
	save(prefix+".qr.dec", qrd)
	fmt.Println(t1.Sub(t0).Nanoseconds(), t2.Sub(t1).Nanoseconds(), t3.Sub(t2).Nanoseconds(), t4.Sub(t3).Nanoseconds())
}
