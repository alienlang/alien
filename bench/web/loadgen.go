// bench/web/loadgen.go -- Shared raw-TCP persistent keep-alive load generator for W1, W3, W4, W8a
// Mirrors bench/acr/conc_bench/http_loadgen.go (TCP_NODELAY, raw keep-alive framing, zero http.Client tax)
// so measurements reflect TRUE server throughput and latency across AlienWeb, Go, Node.js, and C -O3.
package main

import (
	"bufio"
	"bytes"
	"encoding/binary"
	"fmt"
	"hash/fnv"
	"io"
	"net"
	"os"
	"runtime"
	"sort"
	"strconv"
	"strings"
	"sync"
	"time"
)

func mustAtoi(s string) int {
	v, err := strconv.Atoi(s)
	if err != nil {
		fmt.Fprintf(os.Stderr, "bad int %q: %v\n", s, err)
		os.Exit(2)
	}
	return v
}

func readHTTPResp(rd *bufio.Reader, bodyBuf *[]byte) ([]byte, error) {
	statusLine, err := rd.ReadString('\n')
	if err != nil {
		return nil, err
	}
	if !strings.HasPrefix(statusLine, "HTTP/1.1 200") {
		return nil, fmt.Errorf("bad status: %q", statusLine)
	}
	cl := -1
	chunked := false
	for {
		line, err := rd.ReadString('\n')
		if err != nil {
			return nil, err
		}
		if line == "\r\n" || line == "\n" {
			break
		}
		colon := strings.IndexByte(line, ':')
		if colon > 0 {
			k := strings.ToLower(strings.TrimSpace(line[:colon]))
			v := strings.TrimSpace(line[colon+1:])
			if k == "content-length" {
				cl, _ = strconv.Atoi(v)
			} else if k == "transfer-encoding" && strings.Contains(strings.ToLower(v), "chunked") {
				chunked = true
			}
		}
	}
	if chunked {
		var out bytes.Buffer
		for {
			szLine, err := rd.ReadString('\n')
			if err != nil {
				return nil, err
			}
			sz, err := strconv.ParseInt(strings.TrimSpace(szLine), 16, 64)
			if err != nil {
				return nil, err
			}
			if sz == 0 {
				_, _ = rd.ReadString('\n')
				break
			}
			if sz < 0 || sz > 4*1024*1024 {
				return nil, fmt.Errorf("chunk size %d out of bounds", sz)
			}
			if int(sz) > len(*bodyBuf) {
				*bodyBuf = make([]byte, sz)
			}
			if _, err := io.ReadFull(rd, (*bodyBuf)[:sz]); err != nil {
				return nil, err
			}
			out.Write((*bodyBuf)[:sz])
			_, _ = rd.ReadString('\n')
		}
		return out.Bytes(), nil
	}
	if cl < 0 || cl > 4*1024*1024 {
		return nil, fmt.Errorf("invalid content-length %d", cl)
	}
	if cl > len(*bodyBuf) {
		*bodyBuf = make([]byte, cl)
	}
	if _, err := io.ReadFull(rd, (*bodyBuf)[:cl]); err != nil {
		return nil, err
	}
	return (*bodyBuf)[:cl], nil
}

func makeReqPath(mode string, idx int) string {
	switch mode {
	case "w1":
		return fmt.Sprintf("/users/%d/posts/item%d?fmt=short", idx%1000, idx%31)
	case "w4":
		return fmt.Sprintf("/table/%d", idx%100)
	case "w8":
		return fmt.Sprintf("/kv/%d", idx%10000)
	default:
		return "/"
	}
}

func runHTTP(mode string, port, clients, reqsPerClient int) {
	addr := fmt.Sprintf("127.0.0.1:%d", port)
	conns := make([]net.Conn, clients)
	for i := 0; i < clients; i++ {
		c, err := net.DialTimeout("tcp", addr, 5*time.Second)
		if err != nil {
			fmt.Fprintf(os.Stderr, "dial err: %v\n", err)
			os.Exit(1)
		}
		if tc, ok := c.(*net.TCPConn); ok {
			_ = tc.SetNoDelay(true)
		}
		conns[i] = c
	}
	defer func() {
		for _, c := range conns {
			c.Close()
		}
	}()

	// Warmup across first connection
	{
		rd := bufio.NewReaderSize(conns[0], 32768)
		bb := make([]byte, 32768)
		for i := 0; i < 64; i++ {
			wire := fmt.Sprintf("GET %s HTTP/1.1\r\nHost: 127.0.0.1:%d\r\nConnection: keep-alive\r\n\r\n", makeReqPath(mode, i), port)
			if _, err := conns[0].Write([]byte(wire)); err != nil {
				fmt.Fprintf(os.Stderr, "warmup write err: %v\n", err)
				os.Exit(1)
			}
			if _, err := readHTTPResp(rd, &bb); err != nil {
				fmt.Fprintf(os.Stderr, "warmup read err: %v\n", err)
				os.Exit(1)
			}
		}
	}

	total := clients * reqsPerClient
	lats := make([]int64, total)
	sums := make([]uint64, clients)
	var wg sync.WaitGroup
	start := time.Now()

	for c := 0; c < clients; c++ {
		wg.Add(1)
		go func(cid int) {
			defer wg.Done()
			conn := conns[cid]
			_ = conn.SetDeadline(time.Now().Add(30 * time.Second))
			rd := bufio.NewReaderSize(conn, 32768)
			bb := make([]byte, 32768)
			base := cid * reqsPerClient
			var localSum uint64
			for r := 0; r < reqsPerClient; r++ {
				idx := base + r
				wire := fmt.Sprintf("GET %s HTTP/1.1\r\nHost: 127.0.0.1:%d\r\nConnection: keep-alive\r\n\r\n", makeReqPath(mode, idx), port)
				t0 := time.Now()
				if _, err := conn.Write([]byte(wire)); err != nil {
					fmt.Fprintf(os.Stderr, "write err: %v\n", err)
					os.Exit(1)
				}
				body, err := readHTTPResp(rd, &bb)
				if err != nil {
					fmt.Fprintf(os.Stderr, "read err: %v\n", err)
					os.Exit(1)
				}
				lats[idx] = time.Since(t0).Nanoseconds()
				h := fnv.New64a()
				h.Write(body)
				localSum += h.Sum64()
			}
			sums[cid] = localSum
		}(c)
	}
	wg.Wait()
	elapsed := time.Since(start)
	var checksum uint64
	for _, s := range sums {
		checksum += s
	}
	sort.Slice(lats, func(i, j int) bool { return lats[i] < lats[j] })
	p50 := float64(lats[total/2]) / 1000.0
	p99 := float64(lats[(total*99)/100]) / 1000.0
	rps := float64(total) / elapsed.Seconds()
	fmt.Printf("mode=%s total=%d rps=%.1f p50_us=%.1f p99_us=%.1f elapsed_ms=%.2f checksum=%x\n",
		mode, total, rps, p50, p99, float64(elapsed.Nanoseconds())/1e6, checksum)
}

func makeAlnrReqFrame(sid uint32, svcID uint32, schemaHash uint64, val int64) []byte {
	buf := make([]byte, 58)
	copy(buf[0:4], "ALNR")
	buf[4] = 1
	buf[5] = 1
	binary.LittleEndian.PutUint16(buf[6:8], 1)
	binary.LittleEndian.PutUint32(buf[8:12], sid)
	binary.LittleEndian.PutUint32(buf[12:16], 42)
	binary.LittleEndian.PutUint32(buf[16:20], svcID)
	binary.LittleEndian.PutUint32(buf[20:24], 1)
	binary.LittleEndian.PutUint64(buf[24:32], schemaHash)
	binary.LittleEndian.PutUint32(buf[32:36], 0)
	binary.LittleEndian.PutUint32(buf[36:40], 1)
	binary.LittleEndian.PutUint32(buf[40:44], 65536)
	binary.LittleEndian.PutUint16(buf[44:46], 0)
	binary.LittleEndian.PutUint32(buf[46:50], 8)
	binary.LittleEndian.PutUint64(buf[50:58], uint64(val))
	return buf
}

func runAlnr(port, clients, reqsPerClient int, svcID uint32, schemaHash uint64) {
	addr := fmt.Sprintf("127.0.0.1:%d", port)
	conns := make([]net.Conn, clients)
	for i := 0; i < clients; i++ {
		c, err := net.DialTimeout("tcp", addr, 5*time.Second)
		if err != nil {
			fmt.Fprintf(os.Stderr, "alnr dial err: %v\n", err)
			os.Exit(1)
		}
		if tc, ok := c.(*net.TCPConn); ok {
			_ = tc.SetNoDelay(true)
		}
		conns[i] = c
	}
	defer func() {
		for _, c := range conns {
			c.Close()
		}
	}()

	total := clients * reqsPerClient
	lats := make([]int64, total)
	sums := make([]uint64, clients)
	var wg sync.WaitGroup
	start := time.Now()

	for c := 0; c < clients; c++ {
		wg.Add(1)
		go func(cid int) {
			defer wg.Done()
			conn := conns[cid]
			_ = conn.SetDeadline(time.Now().Add(30 * time.Second))
			rd := bufio.NewReaderSize(conn, 8192)
			hdr := make([]byte, 16)
			plBuf := make([]byte, 256)
			base := cid * reqsPerClient
			var localSum uint64
			for r := 0; r < reqsPerClient; r++ {
				idx := base + r
				sid := uint32(r*2 + 1)
				fr := makeAlnrReqFrame(sid, svcID, schemaHash, int64(idx))
				t0 := time.Now()
				if _, err := conn.Write(fr); err != nil {
					fmt.Fprintf(os.Stderr, "alnr write err: %v\n", err)
					os.Exit(1)
				}
				if _, err := io.ReadFull(rd, hdr); err != nil {
					fmt.Fprintf(os.Stderr, "alnr hdr err: %v\n", err)
					os.Exit(1)
				}
				plen := int(binary.LittleEndian.Uint32(hdr[12:16]))
				if plen < 22 || plen > 4*1024*1024 {
					fmt.Fprintf(os.Stderr, "alnr invalid resp plen=%d\n", plen)
					os.Exit(1)
				}
				if plen > len(plBuf) {
					plBuf = make([]byte, plen)
				}
				if _, err := io.ReadFull(rd, plBuf[:plen]); err != nil {
					fmt.Fprintf(os.Stderr, "alnr pl err: %v\n", err)
					os.Exit(1)
				}
				lats[idx] = time.Since(t0).Nanoseconds()
				if hdr[5] != 2 || plen < 22 {
					fmt.Fprintf(os.Stderr, "alnr bad resp kind=%d plen=%d\n", hdr[5], plen)
					os.Exit(1)
				}
				val := int64(binary.LittleEndian.Uint64(plBuf[14:22]))
				if val != int64(idx)*3+7 {
					fmt.Fprintf(os.Stderr, "alnr wrong result idx=%d got=%d\n", idx, val)
					os.Exit(1)
				}
				localSum += uint64(val)
			}
			sums[cid] = localSum
		}(c)
	}
	wg.Wait()
	elapsed := time.Since(start)
	var checksum uint64
	for _, s := range sums {
		checksum += s
	}
	sort.Slice(lats, func(i, j int) bool { return lats[i] < lats[j] })
	p50 := float64(lats[total/2]) / 1000.0
	p99 := float64(lats[(total*99)/100]) / 1000.0
	rps := float64(total) / elapsed.Seconds()
	fmt.Printf("mode=w3 total=%d rps=%.1f p50_us=%.1f p99_us=%.1f elapsed_ms=%.2f checksum=%x\n",
		total, rps, p50, p99, float64(elapsed.Nanoseconds())/1e6, checksum)
}

func main() {
	if os.Getenv("GOMAXPROCS") == "" && runtime.NumCPU() > 8 {
		runtime.GOMAXPROCS(8)
	}
	if len(os.Args) < 5 {
		fmt.Fprintf(os.Stderr, "Usage: loadgen <w1|w3|w4|w8> <port> <clients> <reqs_per_client> [svc_id schema_hash]\n")
		os.Exit(2)
	}
	mode := os.Args[1]
	port := mustAtoi(os.Args[2])
	clients := mustAtoi(os.Args[3])
	reqs := mustAtoi(os.Args[4])
	if mode == "w3" {
		svcID, _ := strconv.ParseUint(os.Args[5], 10, 32)
		sh, _ := strconv.ParseUint(os.Args[6], 10, 64)
		runAlnr(port, clients, reqs, uint32(svcID), sh)
	} else {
		runHTTP(mode, port, clients, reqs)
	}
}
