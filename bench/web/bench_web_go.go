// bench/web/bench_web_go.go -- Matched Go 1.27 baseline for W1 (net/http ServeMux), W3 (binary RPC),
// W4 (html/template auto-escaped 100-row SSR), and W8a (in-memory KV endpoint) at GOMAXPROCS=4.
package main

import (
	"bufio"
	"encoding/binary"
	"fmt"
	"html/template"
	"io"
	"net"
	"net/http"
	"os"
	"runtime"
	"strconv"
	"strings"
)

type Row struct {
	UID  int
	Name string
	URL  string
}

type PageData struct {
	Page int
	Rows []Row
}

var pageTmpl = template.Must(template.New("w4").Parse(
	`<!doctype html><html><head><title>Page {{.Page}}</title></head><body><table><tbody>{{range .Rows}}<tr><td>{{.UID}}</td><td>{{.Name}}</td><td><a href="{{.URL}}">profile</a></td></tr>{{end}}</tbody></table></body></html>`,
))

func safeURL(u string) string {
	if len(u) == 0 {
		return "#blocked-url"
	}
	for i := 0; i < len(u); i++ {
		b := u[i]
		if b <= 31 || b == 127 || b == '\\' {
			return "#blocked-url"
		}
	}
	if len(u) >= 2 && u[0] == '/' && u[1] == '/' {
		return "#blocked-url"
	}
	lu := strings.ToLower(u)
	if strings.HasPrefix(lu, "http://") || strings.HasPrefix(lu, "https://") || strings.HasPrefix(lu, "mailto:") ||
		u[0] == '/' || strings.HasPrefix(u, "./") || strings.HasPrefix(u, "../") || u[0] == '#' || u[0] == '?' {
		return u
	}
	return "#blocked-url"
}

func runAlnrGo(port int) {
	ln, err := net.Listen("tcp", fmt.Sprintf("127.0.0.1:%d", port))
	if err != nil {
		panic(err)
	}
	actualPort := ln.Addr().(*net.TCPAddr).Port
	fmt.Printf("READY %d 1 1\n", actualPort)
	for {
		conn, err := ln.Accept()
		if err != nil {
			continue
		}
		go func(c net.Conn) {
			defer c.Close()
			rd := bufio.NewReaderSize(c, 8192)
			hdr := make([]byte, 16)
			pl := make([]byte, 256)
			resp := make([]byte, 38)
			copy(resp[0:4], "ALNR")
			resp[4] = 1
			resp[5] = 2 // RESP_OK
			binary.LittleEndian.PutUint16(resp[6:8], 1)
			binary.LittleEndian.PutUint32(resp[12:16], 22)
			binary.LittleEndian.PutUint32(resp[16:20], 1)
			binary.LittleEndian.PutUint32(resp[20:24], 65536)
			binary.LittleEndian.PutUint16(resp[24:26], 0)
			binary.LittleEndian.PutUint32(resp[26:30], 8)
			for {
				if _, err := io.ReadFull(rd, hdr); err != nil {
					return
				}
				plen := int(binary.LittleEndian.Uint32(hdr[12:16]))
				if plen < 42 || plen > 1048576 {
					return
				}
				if plen > len(pl) {
					pl = make([]byte, plen)
				}
				if _, err := io.ReadFull(rd, pl[:plen]); err != nil {
					return
				}
				if hdr[5] != 1 {
					return
				}
				x := int64(binary.LittleEndian.Uint64(pl[34:42]))
				out := x*3 + 7
				copy(resp[8:12], hdr[8:12])
				binary.LittleEndian.PutUint64(resp[30:38], uint64(out))
				if _, err := c.Write(resp); err != nil {
					return
				}
			}
		}(conn)
	}
}

func main() {
	runtime.GOMAXPROCS(4)
	mode := "http"
	port := 0
	if len(os.Args) > 1 {
		mode = os.Args[1]
	}
	if len(os.Args) > 2 {
		port, _ = strconv.Atoi(os.Args[2])
	}
	if mode == "alnr" {
		runAlnrGo(port)
		return
	}

	kv := make(map[int]string, 10000)
	for i := 0; i < 10000; i++ {
		kv[i] = fmt.Sprintf("val-%d-tier%d", i, i&7)
	}

	mux := http.NewServeMux()
	mux.HandleFunc("GET /users/{id}/posts/{slug}", func(w http.ResponseWriter, r *http.Request) {
		idStr := r.PathValue("id")
		if _, err := strconv.Atoi(idStr); err != nil {
			http.NotFound(w, r)
			return
		}
		slug := r.PathValue("slug")
		fmtVal := r.URL.Query().Get("fmt")
		if fmtVal == "" {
			fmtVal = "full"
		}
		h := w.Header()
		h.Set("Content-Type", "application/json; charset=utf-8")
		h.Set("X-Content-Type-Options", "nosniff")
		h.Set("X-Frame-Options", "DENY")
		body := `{"id":` + idStr + `,"slug":"` + slug + `","fmt":"` + fmtVal + `","ok":true}`
		_, _ = io.WriteString(w, body)
	})

	mux.HandleFunc("GET /table/{page}", func(w http.ResponseWriter, r *http.Request) {
		pg, err := strconv.Atoi(r.PathValue("page"))
		if err != nil {
			http.NotFound(w, r)
			return
		}
		rows := make([]Row, 100)
		for i := 0; i < 100; i++ {
			uid := pg*100 + i
			rawURL := fmt.Sprintf("https://example.com/u/%d", uid)
			if i&7 == 0 {
				rawURL = "java\tscript:alert(1)"
			}
			rows[i] = Row{
				UID:  uid,
				Name: fmt.Sprintf(`User <%d> & "quote" 'x'`, uid),
				URL:  safeURL(rawURL),
			}
		}
		h := w.Header()
		h.Set("Content-Type", "text/html; charset=utf-8")
		h.Set("X-Content-Type-Options", "nosniff")
		var sb strings.Builder
		sb.Grow(16384)
		_ = pageTmpl.Execute(&sb, PageData{Page: pg, Rows: rows})
		_, _ = io.WriteString(w, sb.String())
	})

	mux.HandleFunc("GET /kv/{id}", func(w http.ResponseWriter, r *http.Request) {
		id, err := strconv.Atoi(r.PathValue("id"))
		if err != nil {
			http.NotFound(w, r)
			return
		}
		v, ok := kv[id]
		if !ok {
			v = "missing"
		}
		w.Header().Set("Content-Type", "application/json; charset=utf-8")
		_, _ = io.WriteString(w, `{"k":`+strconv.Itoa(id)+`,"v":"`+v+`"}`)
	})

	ln, err := net.Listen("tcp", fmt.Sprintf("127.0.0.1:%d", port))
	if err != nil {
		panic(err)
	}
	fmt.Printf("READY %d\n", ln.Addr().(*net.TCPAddr).Port)
	_ = http.Serve(ln, mux)
}
