// bench/web/mvc/mvc_go.go -- Matched Multi-User Board MVC Benchmark arm in Go (GOMAXPROCS=4).
// Uses net/http, html/template, AES-256-GCM AEAD session cookies, 64B BREACH-masked HMAC-SHA256 CSRF,
// HS256 Bearer JWT, and a sync.RWMutex store seeded with 50 Posts + 100 Comments.
package main

import (
	"bytes"
	"crypto/aes"
	"crypto/cipher"
	"crypto/hmac"
	"crypto/rand"
	"crypto/sha256"
	"encoding/base64"
	"encoding/json"
	"fmt"
	"html/template"
	"net"
	"net/http"
	"os"
	"strconv"
	"strings"
	"sync"
	"time"
)

type Post struct {
	ID           int64  `json:"id"`
	Title        string `json:"title"`
	Body         string `json:"body"`
	AuthorID     int64  `json:"author-id"`
	InternalNote string `json:"-"`
	CreatedAt    int64  `json:"created-at"`
}

type Comment struct {
	ID     int64
	PostID int64
	Author string
	Body   string
}

type FieldErr struct {
	Field string
	Msg   string
}

type BoardStore struct {
	mu       sync.RWMutex
	posts    []Post
	postByID map[int64]Post
	comments map[int64][]Comment
	nextID   int64
}

func newBoardStore() *BoardStore {
	authors := []string{"Alice", "Bob", "Carol", "Dave", "Eve"}
	s := &BoardStore{
		posts:    make([]Post, 0, 64),
		postByID: make(map[int64]Post, 64),
		comments: make(map[int64][]Comment, 64),
		nextID:   51,
	}
	var cid int64 = 1
	for i := int64(1); i <= 50; i++ {
		title := fmt.Sprintf("Board Post %d - AlienMVC benchmark", i)
		if i%5 == 0 {
			title = fmt.Sprintf(`Post %d <script>alert(1)</script> & "quote"`, i)
		}
		p := Post{
			ID:           i,
			Title:        title,
			Body:         fmt.Sprintf(`Body of post %d with <tag> & "text".`, i),
			AuthorID:     1 + ((i - 1) % 5),
			InternalNote: fmt.Sprintf("secret-internal-%d", i),
			CreatedAt:    1700000000 + i*60,
		}
		s.posts = append(s.posts, p)
		s.postByID[i] = p
		cs := make([]Comment, 0, 2)
		for c := int64(1); c <= 2; c++ {
			cs = append(cs, Comment{
				ID:     cid,
				PostID: i,
				Author: authors[(i+c-2)%5],
				Body:   fmt.Sprintf("Comment %d on post %d <b>ok</b>", c, i),
			})
			cid++
		}
		s.comments[i] = cs
	}
	return s
}

func (s *BoardStore) first50WithComments() ([]Post, map[int64][]Comment) {
	s.mu.RLock()
	n := len(s.posts)
	if n > 50 {
		n = 50
	}
	ps := make([]Post, n)
	copy(ps, s.posts[:n])
	cg := make(map[int64][]Comment, n)
	for _, p := range ps {
		if cs := s.comments[p.ID]; len(cs) > 0 {
			cp := make([]Comment, len(cs))
			copy(cp, cs)
			cg[p.ID] = cp
		}
	}
	s.mu.RUnlock()
	return ps, cg
}

func (s *BoardStore) first50Posts() []Post {
	s.mu.RLock()
	n := len(s.posts)
	if n > 50 {
		n = 50
	}
	ps := make([]Post, n)
	copy(ps, s.posts[:n])
	s.mu.RUnlock()
	return ps
}

func (s *BoardStore) getPost(id int64) (Post, bool) {
	s.mu.RLock()
	p, ok := s.postByID[id]
	s.mu.RUnlock()
	return p, ok
}

func (s *BoardStore) createPost(title, body string, authorID, now int64) Post {
	s.mu.Lock()
	id := s.nextID
	s.nextID++
	p := Post{
		ID:           id,
		Title:        title,
		Body:         body,
		AuthorID:     authorID,
		InternalNote: "staff-only",
		CreatedAt:    now,
	}
	s.posts = append(s.posts, p)
	s.postByID[id] = p
	s.mu.Unlock()
	return p
}

// Crypto helpers: AES-256-GCM session cookie, 64B BREACH-masked CSRF, HS256 JWT.
type Security struct {
	aead    cipher.AEAD
	csrfKey []byte
	jwtKey  []byte
	host    string
	origin  string
}

func randBytes(n int) []byte {
	b := make([]byte, n)
	if _, err := rand.Read(b); err != nil {
		panic(err)
	}
	return b
}

func newSecurity(host string) *Security {
	block, err := aes.NewCipher(randBytes(32))
	if err != nil {
		panic(err)
	}
	aead, err := cipher.NewGCM(block)
	if err != nil {
		panic(err)
	}
	return &Security{
		aead:    aead,
		csrfKey: randBytes(32),
		jwtKey:  randBytes(32),
		host:    host,
		origin:  "http://" + host,
	}
}

type sessionPayload struct {
	Sid string `json:"sid"`
	UID int64  `json:"uid"`
	Abs int64  `json:"abs"`
}

func (sec *Security) sealSession(sid string, now int64) string {
	pt, _ := json.Marshal(sessionPayload{Sid: sid, UID: 0, Abs: now + 86400})
	nonce := randBytes(12)
	ct := sec.aead.Seal(nonce, nonce, pt, []byte("sid|"+sec.host))
	return base64.RawURLEncoding.EncodeToString(ct)
}

func (sec *Security) openSession(r *http.Request, now int64) (string, bool) {
	c, err := r.Cookie("sid")
	if err != nil || c.Value == "" {
		return "", false
	}
	raw, err := base64.RawURLEncoding.DecodeString(c.Value)
	if err != nil || len(raw) < 12+16 {
		return "", false
	}
	pt, err := sec.aead.Open(nil, raw[:12], raw[12:], []byte("sid|"+sec.host))
	if err != nil {
		return "", false
	}
	var sp sessionPayload
	if err := json.Unmarshal(pt, &sp); err != nil || sp.Sid == "" || sp.Abs <= now {
		return "", false
	}
	return sp.Sid, true
}

func (sec *Security) makeCSRF(sid string) string {
	mac := hmac.New(sha256.New, sec.csrfKey)
	mac.Write([]byte(sid))
	sum := mac.Sum(nil)
	mask := randBytes(32)
	out := make([]byte, 64)
	copy(out[:32], mask)
	for i := 0; i < 32; i++ {
		out[32+i] = sum[i] ^ mask[i]
	}
	return base64.RawURLEncoding.EncodeToString(out)
}

func (sec *Security) verifyCSRF(sid, tok string) bool {
	raw, err := base64.RawURLEncoding.DecodeString(tok)
	if err != nil || len(raw) != 64 {
		return false
	}
	unmasked := make([]byte, 32)
	for i := 0; i < 32; i++ {
		unmasked[i] = raw[32+i] ^ raw[i]
	}
	mac := hmac.New(sha256.New, sec.csrfKey)
	mac.Write([]byte(sid))
	return hmac.Equal(unmasked, mac.Sum(nil))
}

func (sec *Security) originOK(r *http.Request) bool {
	orig := strings.TrimSpace(r.Header.Get("Origin"))
	sfs := strings.TrimSpace(r.Header.Get("Sec-Fetch-Site"))
	if orig == "" && sfs == "" {
		return false
	}
	if sfs != "" && sfs != "same-origin" {
		return false
	}
	if orig != "" && orig != sec.origin {
		return false
	}
	return true
}

func (sec *Security) signJWT(now int64) string {
	hdr := base64.RawURLEncoding.EncodeToString([]byte(`{"alg":"HS256","typ":"JWT"}`))
	pay := base64.RawURLEncoding.EncodeToString([]byte(fmt.Sprintf(
		`{"iss":"mvc-bench","aud":"mvc-api","sub":"bench-user","iat":%d,"exp":%d}`, now, now+3600)))
	inp := hdr + "." + pay
	mac := hmac.New(sha256.New, sec.jwtKey)
	mac.Write([]byte(inp))
	sig := base64.RawURLEncoding.EncodeToString(mac.Sum(nil))
	return inp + "." + sig
}

type jwtClaims struct {
	Iss string `json:"iss"`
	Aud string `json:"aud"`
	Sub string `json:"sub"`
	Exp int64  `json:"exp"`
}

func (sec *Security) verifyBearer(r *http.Request, now int64) bool {
	h := r.Header.Get("Authorization")
	if len(h) <= 7 || !strings.EqualFold(h[:7], "bearer ") {
		return false
	}
	parts := strings.Split(h[7:], ".")
	if len(parts) != 3 {
		return false
	}
	inp := parts[0] + "." + parts[1]
	mac := hmac.New(sha256.New, sec.jwtKey)
	mac.Write([]byte(inp))
	gotSig, err := base64.RawURLEncoding.DecodeString(parts[2])
	if err != nil || !hmac.Equal(gotSig, mac.Sum(nil)) {
		return false
	}
	payBytes, err := base64.RawURLEncoding.DecodeString(parts[1])
	if err != nil {
		return false
	}
	var c jwtClaims
	if err := json.Unmarshal(payBytes, &c); err != nil {
		return false
	}
	return c.Iss == "mvc-bench" && c.Aud == "mvc-api" && c.Sub != "" && c.Exp > now
}

// Templates.
type PostView struct {
	Post     Post
	Comments []Comment
}

type IndexData struct {
	Title string
	CSRF  string
	Posts []PostView
}

type FormData struct {
	Title    string
	CSRF     string
	TitleVal string
	BodyVal  string
	TitleErr string
	BodyErr  string
}

var (
	indexTmpl = template.Must(template.New("index").Parse(
		`<!doctype html><html lang="en"><head><meta charset="utf-8"><title>{{.Title}}</title></head>` +
			`<body><main><h1>{{.Title}}</h1><section class="composer">` +
			`<form action="/posts" method="POST"><input type="hidden" name="u-_csrf" value="{{.CSRF}}">` +
			`<label for="u-title">Title</label><input type="text" name="u-title" id="u-title" value="">` +
			`<label for="u-body">Body</label><textarea id="u-body" name="u-body"></textarea>` +
			`<button type="submit">Create Post</button></form></section><section class="posts">` +
			`{{range .Posts}}<article class="post-card" id="u-post-{{.Post.ID}}">` +
			`<h2><a href="/posts/{{.Post.ID}}">{{.Post.Title}}</a></h2>` +
			`<p class="meta">By user #{{.Post.AuthorID}}</p><p>{{.Post.Body}}</p>` +
			`<ul class="comments">{{range .Comments}}<li><strong>{{.Author}}</strong>: {{.Body}}</li>{{end}}</ul>` +
			`</article>{{end}}</section></main></body></html>`))

	formErrTmpl = template.Must(template.New("formerr").Parse(
		`<!doctype html><html lang="en"><head><meta charset="utf-8"><title>{{.Title}}</title></head>` +
			`<body><main><h1>{{.Title}}</h1><form action="/posts" method="POST">` +
			`<input type="hidden" name="u-_csrf" value="{{.CSRF}}">` +
			`<label for="u-title">Title</label><input type="text" name="u-title" id="u-title" value="{{.TitleVal}}">` +
			`{{if .TitleErr}}<p class="field-error">{{.TitleErr}}</p>{{end}}` +
			`<label for="u-body">Body</label><textarea id="u-body" name="u-body">{{.BodyVal}}</textarea>` +
			`{{if .BodyErr}}<p class="field-error">{{.BodyErr}}</p>{{end}}` +
			`<button type="submit">Create Post</button></form></main></body></html>`))

	showTmpl = template.Must(template.New("show").Parse(
		`<!doctype html><html lang="en"><head><meta charset="utf-8"><title>{{.Title}}</title></head>` +
			`<body><main><h1>{{.Title}}</h1><article class="post-card" id="u-post-{{.ID}}">` +
			`<h2>{{.Title}}</h2><p>{{.Body}}</p></article></main></body></html>`))
)

func setSecHeaders(w http.ResponseWriter, private bool) {
	w.Header().Set("X-Content-Type-Options", "nosniff")
	w.Header().Set("X-Frame-Options", "DENY")
	if private {
		w.Header().Set("Cache-Control", "private, no-store")
	}
}

func formField(r *http.Request, name string) string {
	if v := r.PostForm.Get(name); v != "" {
		return v
	}
	return r.PostForm.Get("u-" + name)
}

func main() {
	port := 0
	if len(os.Args) > 1 {
		port, _ = strconv.Atoi(os.Args[1])
	}
	ln, err := net.Listen("tcp", fmt.Sprintf("127.0.0.1:%d", port))
	if err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
	actualPort := ln.Addr().(*net.TCPAddr).Port
	host := fmt.Sprintf("127.0.0.1:%d", actualPort)
	sec := newSecurity(host)
	store := newBoardStore()

	mux := http.NewServeMux()
	handleIndex := func(w http.ResponseWriter, r *http.Request) {
		now := time.Now().Unix()
		sid, ok := sec.openSession(r, now)
		if !ok {
			sid = base64.RawURLEncoding.EncodeToString(randBytes(16))
			http.SetCookie(w, &http.Cookie{
				Name: "sid", Value: sec.sealSession(sid, now),
				Path: "/", HttpOnly: true, SameSite: http.SameSiteLaxMode, MaxAge: 86400,
			})
		}
		csrf := sec.makeCSRF(sid)
		ps, cg := store.first50WithComments()
		views := make([]PostView, len(ps))
		for i, p := range ps {
			views[i] = PostView{Post: p, Comments: cg[p.ID]}
		}
		var buf bytes.Buffer
		buf.Grow(16384)
		_ = indexTmpl.Execute(&buf, IndexData{Title: "AlienMVC Board", CSRF: csrf, Posts: views})
		setSecHeaders(w, true)
		w.Header().Set("Content-Type", "text/html; charset=utf-8")
		w.Header().Set("Content-Length", strconv.Itoa(buf.Len()))
		_, _ = w.Write(buf.Bytes())
	}

	mux.HandleFunc("GET /{$}", handleIndex)
	mux.HandleFunc("GET /posts", handleIndex)

	mux.HandleFunc("GET /posts/{id}", func(w http.ResponseWriter, r *http.Request) {
		id, err := strconv.ParseInt(r.PathValue("id"), 10, 64)
		if err != nil || id <= 0 {
			setSecHeaders(w, true)
			http.Error(w, "Not Found", http.StatusNotFound)
			return
		}
		p, ok := store.getPost(id)
		if !ok {
			setSecHeaders(w, true)
			http.Error(w, "Not Found", http.StatusNotFound)
			return
		}
		var buf bytes.Buffer
		_ = showTmpl.Execute(&buf, p)
		setSecHeaders(w, true)
		w.Header().Set("Content-Type", "text/html; charset=utf-8")
		w.Header().Set("Content-Length", strconv.Itoa(buf.Len()))
		_, _ = w.Write(buf.Bytes())
	})

	mux.HandleFunc("POST /posts", func(w http.ResponseWriter, r *http.Request) {
		now := time.Now().Unix()
		sid, ok := sec.openSession(r, now)
		if !ok || !sec.originOK(r) {
			setSecHeaders(w, true)
			http.Error(w, "Forbidden", http.StatusForbidden)
			return
		}
		if err := r.ParseForm(); err != nil {
			setSecHeaders(w, true)
			http.Error(w, "Bad Request", http.StatusBadRequest)
			return
		}
		tok := r.Header.Get("X-CSRF-Token")
		if tok == "" {
			tok = formField(r, "_csrf")
		}
		if tok == "" || !sec.verifyCSRF(sid, tok) {
			setSecHeaders(w, true)
			http.Error(w, "Forbidden", http.StatusForbidden)
			return
		}
		title := formField(r, "title")
		body := formField(r, "body")
		var titleErr, bodyErr string
		if title == "" {
			titleErr = "Title is required"
		} else if len(title) > 140 {
			titleErr = "Title is too long"
		}
		if body == "" {
			bodyErr = "Body is required"
		} else if len(body) > 2000 {
			bodyErr = "Body is too long"
		}
		if titleErr != "" || bodyErr != "" {
			var buf bytes.Buffer
			_ = formErrTmpl.Execute(&buf, FormData{
				Title: "Validation Error", CSRF: sec.makeCSRF(sid),
				TitleVal: title, BodyVal: body, TitleErr: titleErr, BodyErr: bodyErr,
			})
			setSecHeaders(w, true)
			w.Header().Set("Content-Type", "text/html; charset=utf-8")
			w.Header().Set("Content-Length", strconv.Itoa(buf.Len()))
			w.WriteHeader(http.StatusUnprocessableEntity)
			_, _ = w.Write(buf.Bytes())
			return
		}
		created := store.createPost(title, body, 1, now)
		setSecHeaders(w, true)
		w.Header().Set("Location", fmt.Sprintf("/posts/%d", created.ID))
		w.WriteHeader(http.StatusSeeOther)
	})

	mux.HandleFunc("GET /api/v1/posts", func(w http.ResponseWriter, r *http.Request) {
		if !sec.verifyBearer(r, time.Now().Unix()) {
			setSecHeaders(w, false)
			http.Error(w, "Unauthorized", http.StatusUnauthorized)
			return
		}
		b, _ := json.Marshal(store.first50Posts())
		setSecHeaders(w, false)
		w.Header().Set("Content-Type", "application/json")
		w.Header().Set("Content-Length", strconv.Itoa(len(b)))
		_, _ = w.Write(b)
	})

	fmt.Printf("TOKEN %s\nREADY %d\n", sec.signJWT(time.Now().Unix()), actualPort)
	if err := http.Serve(ln, mux); err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
}
