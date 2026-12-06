package main

import (
	"crypto/sha256"
	"crypto/x509"
	"encoding/hex"
	"encoding/pem"
	"fmt"
	"os"
	"path/filepath"
	"strconv"
	"strings"
	"time"
)

func parseBundle(raw []byte) []*x509.Certificate {
	var certs []*x509.Certificate
	rest := raw
	for {
		var blk *pem.Block
		blk, rest = pem.Decode(rest)
		if blk == nil {
			break
		}
		if blk.Type != "CERTIFICATE" {
			continue
		}
		c, err := x509.ParseCertificate(blk.Bytes)
		if err != nil {
			panic(err)
		}
		certs = append(certs, c)
	}
	return certs
}

func loadCert(path string) *x509.Certificate {
	raw, err := os.ReadFile(path)
	if err != nil {
		panic(err)
	}
	cs := parseBundle(raw)
	if len(cs) != 1 {
		panic("expected 1 cert in " + path)
	}
	return cs[0]
}

func benchChain(leaf, inter, root *x509.Certificate, now time.Time, reps int) int {
	roots := x509.NewCertPool()
	roots.AddCert(root)
	inters := x509.NewCertPool()
	inters.AddCert(inter)
	opts := x509.VerifyOptions{
		DNSName:       "api.example.com",
		Intermediates: inters,
		Roots:         roots,
		CurrentTime:   now,
		KeyUsages:     []x509.ExtKeyUsage{x509.ExtKeyUsageServerAuth},
	}
	ok := 0
	for i := 0; i < reps; i++ {
		if _, err := leaf.Verify(opts); err != nil {
			panic(err)
		}
		ok++
	}
	return ok
}

func main() {
	dir := os.Args[1]
	action := os.Args[2]
	bundleRaw, err := os.ReadFile(filepath.Join(dir, "ca-bundle.crt"))
	if err != nil {
		panic(err)
	}
	nowBytes, err := os.ReadFile(filepath.Join(dir, "now.txt"))
	if err != nil {
		panic(err)
	}
	nowUnix, err := strconv.ParseInt(strings.TrimSpace(string(nowBytes)), 10, 64)
	if err != nil {
		panic(err)
	}
	now := time.Unix(nowUnix, 0).UTC()

	edR, edI, edL := loadCert(filepath.Join(dir, "ed_root.pem")), loadCert(filepath.Join(dir, "ed_inter.pem")), loadCert(filepath.Join(dir, "ed_leaf.pem"))
	ecR, ecI, ecL := loadCert(filepath.Join(dir, "ec_root.pem")), loadCert(filepath.Join(dir, "ec_inter.pem")), loadCert(filepath.Join(dir, "ec_leaf.pem"))
	rsR, rsI, rsL := loadCert(filepath.Join(dir, "rsa_root.pem")), loadCert(filepath.Join(dir, "rsa_inter.pem")), loadCert(filepath.Join(dir, "rsa_leaf.pem"))

	if action == "verify" {
		cs := parseBundle(bundleRaw)
		var sb strings.Builder
		for _, c := range cs {
			fp := sha256.Sum256(c.Raw)
			ca := 0
			if c.IsCA {
				ca = 1
			}
			fmt.Fprintf(&sb, "%s %d %d %d\n", hex.EncodeToString(fp[:]), c.NotBefore.Unix(), c.NotAfter.Unix(), ca)
		}
		cEd := benchChain(edL, edI, edR, now, 10)
		cEc := benchChain(ecL, ecI, ecR, now, 10)
		cRs := benchChain(rsL, rsI, rsR, now, 10)
		fmt.Fprintf(&sb, "ed=%d ec=%d rsa=%d\n", cEd, cEc, cRs)
		if err := os.WriteFile(filepath.Join(dir, "go.verify"), []byte(sb.String()), 0644); err != nil {
			panic(err)
		}
		return
	}

	t0 := time.Now()
	for i := 0; i < 20; i++ {
		_ = parseBundle(bundleRaw)
	}
	t1 := time.Now()
	cEd := benchChain(edL, edI, edR, now, 1000)
	t2 := time.Now()
	cEc := benchChain(ecL, ecI, ecR, now, 1000)
	t3 := time.Now()
	cRs := benchChain(rsL, rsI, rsR, now, 1000)
	t4 := time.Now()
	if cEd != 1000 || cEc != 1000 || cRs != 1000 {
		os.Exit(1)
	}
	fmt.Printf("%.6f %.6f %.6f %.6f\n",
		float64(t1.Sub(t0).Nanoseconds())/20e6,
		float64(t2.Sub(t1).Nanoseconds())/1e6,
		float64(t3.Sub(t2).Nanoseconds())/1e6,
		float64(t4.Sub(t3).Nanoseconds())/1e6)
}
