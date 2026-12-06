// Go comparator for bench/json_web: standard library only (encoding/json, crypto, regexp, sort).
// Usage: baseline WORK INPUT [VERIFY_FILE]
package main

import (
	"bytes"
	"crypto/ed25519"
	"crypto/hmac"
	"crypto/sha256"
	"crypto/subtle"
	"encoding/base64"
	"encoding/hex"
	"encoding/json"
	"fmt"
	"math"
	"os"
	"regexp"
	"sort"
	"strconv"
	"strings"
	"time"
)

const now = 1767226000

func check(err error) {
	if err != nil {
		panic(err)
	}
}

// signature samples 64 evenly spaced output bytes, as every arm does.
func signature(out []byte) int64 {
	n := len(out)
	var acc int64
	if n == 0 {
		return 0
	}
	for i := 0; i < 64; i++ {
		acc = (acc*33 + int64(out[i*(n-1)/63])) % 2147483648
	}
	return acc
}

// encode writes compact JSON without HTML escaping and without the encoder's trailing newline.
func encode(buf *bytes.Buffer, v any) {
	enc := json.NewEncoder(buf)
	enc.SetEscapeHTML(false)
	check(enc.Encode(v))
	buf.Truncate(buf.Len() - 1)
}

func jsonRoundtrip(in []byte) []byte {
	var v any
	check(json.Unmarshal(in, &v))
	var buf bytes.Buffer
	encode(&buf, v)
	return buf.Bytes()
}

func keepLog(r map[string]any) bool {
	level, _ := r["level"].(string)
	status := 0.0
	if h, ok := r["http"].(map[string]any); ok {
		status, _ = h["status"].(float64)
	}
	lat, ok := r["latency_ms"].(float64)
	return level == "warn" || level == "error" || status >= 500 || (ok && lat >= 950.0)
}

func jsonlFilter(in []byte) []byte {
	var buf bytes.Buffer
	for len(in) > 0 {
		nl := bytes.IndexByte(in, '\n')
		line := in
		if nl >= 0 {
			line, in = in[:nl], in[nl+1:]
		} else {
			in = nil
		}
		if len(line) == 0 {
			continue
		}
		var rec map[string]any
		check(json.Unmarshal(line, &rec))
		if keepLog(rec) {
			encode(&buf, rec)
			buf.WriteByte('\n')
		}
	}
	return buf.Bytes()
}

type rpcErrBody struct {
	Code    int    `json:"code"`
	Message string `json:"message"`
}

type rpcErr struct {
	Jsonrpc string     `json:"jsonrpc"`
	ID      any        `json:"id"`
	Error   rpcErrBody `json:"error"`
}

type rpcOk struct {
	Jsonrpc string `json:"jsonrpc"`
	ID      any    `json:"id"`
	Result  any    `json:"result"`
}

const versionMsg = `invalid or missing jsonrpc version (expected "2.0")`

// rpcOne mirrors exp.jsonrpc frame validation for the fixture's shapes, then runs the method handler.
func rpcOne(v any, buf *bytes.Buffer) bool {
	frame, ok := v.(map[string]any)
	if !ok {
		encode(buf, rpcErr{"2.0", nil, rpcErrBody{-32600, "JSON-RPC frame must be a JSON object"}})
		return true
	}
	id, hasID := frame["id"]
	idOk := false
	switch x := id.(type) {
	case nil, string:
		idOk = true
	case float64:
		idOk = !math.IsInf(x, 0) && !math.IsNaN(x)
	}
	var safe any
	if idOk {
		safe = id
	}
	if frame["jsonrpc"] != "2.0" {
		encode(buf, rpcErr{"2.0", safe, rpcErrBody{-32600, versionMsg}})
		return true
	}
	if !idOk {
		encode(buf, rpcErr{"2.0", nil, rpcErrBody{-32600, "invalid id type (expected number, string, or null)"}})
		return true
	}
	method, ok := frame["method"].(string)
	if !ok {
		encode(buf, rpcErr{"2.0", safe, rpcErrBody{-32600, "method must be a string"}})
		return true
	}
	if !hasID {
		return false
	}
	switch method {
	case "sum":
		s := 0.0
		for _, x := range frame["params"].([]any) {
			s += x.(float64)
		}
		encode(buf, rpcOk{"2.0", safe, s})
	case "echo":
		encode(buf, rpcOk{"2.0", safe, frame["params"]})
	case "lower":
		encode(buf, rpcOk{"2.0", safe, strings.ToLower(frame["params"].([]any)[0].(string))})
	default:
		encode(buf, rpcErr{"2.0", safe, rpcErrBody{-32601, "Method not found"}})
	}
	return true
}

func rpcLines(in []byte) []byte {
	var out bytes.Buffer
	var item bytes.Buffer
	for len(in) > 0 {
		nl := bytes.IndexByte(in, '\n')
		line := in
		if nl >= 0 {
			line, in = in[:nl], in[nl+1:]
		} else {
			in = nil
		}
		var v any
		check(json.Unmarshal(line, &v))
		if arr, ok := v.([]any); ok {
			n := 0
			for _, x := range arr {
				item.Reset()
				if rpcOne(x, &item) {
					if n == 0 {
						out.WriteByte('[')
					} else {
						out.WriteByte(',')
					}
					out.Write(item.Bytes())
					n++
				}
			}
			if n > 0 {
				out.WriteString("]\n")
			}
		} else if rpcOne(v, &out) {
			out.WriteByte('\n')
		}
	}
	return out.Bytes()
}

type toolFn struct {
	Name      string `json:"name"`
	Arguments string `json:"arguments"`
}

type toolDelta struct {
	Index    *int    `json:"index"`
	ID       string  `json:"id"`
	Type     string  `json:"type"`
	Function *toolFn `json:"function"`
}

type chunk struct {
	Choices []struct {
		Delta *struct {
			Content   *string     `json:"content"`
			ToolCalls []toolDelta `json:"tool_calls"`
		} `json:"delta"`
	} `json:"choices"`
}

type slot struct {
	id, typ    string
	name, args strings.Builder
}

type toolOut struct {
	Arguments string `json:"arguments"`
	Function  struct {
		Arguments string `json:"arguments"`
		Name      string `json:"name"`
	} `json:"function"`
	ID    string `json:"id"`
	Index int    `json:"index"`
	Name  string `json:"name"`
	Type  string `json:"type"`
}

// sseAccumulate parses WHATWG SSE over LF-terminated lines, then accumulates OpenAI deltas and tool calls.
func sseAccumulate(in []byte) []byte {
	var content strings.Builder
	calls := map[int]*slot{}
	done := false
	var data []byte
	have := false
	dispatch := func(d []byte) {
		if done {
			return
		}
		if string(bytes.TrimSpace(d)) == "[DONE]" {
			done = true
			return
		}
		var c chunk
		check(json.Unmarshal(d, &c))
		for _, ch := range c.Choices {
			if ch.Delta == nil {
				continue
			}
			if ch.Delta.Content != nil {
				content.WriteString(*ch.Delta.Content)
			}
			for _, tc := range ch.Delta.ToolCalls {
				idx := 0
				if tc.Index != nil {
					idx = *tc.Index
				}
				s := calls[idx]
				if s == nil {
					s = &slot{typ: "function"}
					calls[idx] = s
				}
				if tc.ID != "" {
					s.id = tc.ID
				}
				if tc.Type != "" {
					s.typ = tc.Type
				}
				if tc.Function != nil {
					s.name.WriteString(tc.Function.Name)
					s.args.WriteString(tc.Function.Arguments)
				}
			}
		}
	}
	for len(in) > 0 {
		nl := bytes.IndexByte(in, '\n')
		if nl < 0 {
			break
		}
		line := in[:nl]
		in = in[nl+1:]
		if len(line) == 0 {
			if have {
				dispatch(data)
				data, have = nil, false
			}
			continue
		}
		if line[0] == ':' {
			continue
		}
		field, val := line, []byte(nil)
		if c := bytes.IndexByte(line, ':'); c >= 0 {
			field, val = line[:c], line[c+1:]
			if len(val) > 0 && val[0] == ' ' {
				val = val[1:]
			}
		}
		if string(field) == "data" {
			if have {
				data = append(append(data, '\n'), val...)
			} else {
				data, have = append([]byte(nil), val...), true
			}
		}
	}
	if !done {
		panic("missing [DONE]")
	}
	idx := make([]int, 0, len(calls))
	for i := range calls {
		idx = append(idx, i)
	}
	sort.Ints(idx)
	tools := make([]toolOut, 0, len(idx))
	for _, i := range idx {
		s := calls[i]
		var t toolOut
		t.Arguments, t.Function.Arguments = s.args.String(), s.args.String()
		t.Name, t.Function.Name = s.name.String(), s.name.String()
		t.ID, t.Index, t.Type = s.id, i, s.typ
		tools = append(tools, t)
	}
	var buf bytes.Buffer
	encode(&buf, struct {
		Content   string    `json:"content"`
		ToolCalls []toolOut `json:"tool_calls"`
	}{content.String(), tools})
	return buf.Bytes()
}

func dateOk(v any, present bool) bool {
	if !present {
		return true
	}
	f, ok := v.(float64)
	return ok && math.Abs(f) < 9007199254740992
}

// claimsOk applies the registered-claim shape checks used for signing and verification.
func claimsOk(c map[string]any) bool {
	for _, k := range []string{"iss", "sub"} {
		if v, ok := c[k]; ok {
			if _, s := v.(string); !s {
				return false
			}
		}
	}
	if v, ok := c["aud"]; ok {
		switch a := v.(type) {
		case string:
		case []any:
			for _, x := range a {
				if _, s := x.(string); !s {
					return false
				}
			}
		default:
			return false
		}
	}
	for _, k := range []string{"exp", "nbf", "iat"} {
		v, ok := c[k]
		if !dateOk(v, ok) {
			return false
		}
	}
	return true
}

func jwtRun(in []byte, eddsa bool) []byte {
	lines := strings.Split(string(in), "\n")
	hexKey, alg, limit := lines[0], "HS256", 20002
	if eddsa {
		hexKey, alg, limit = lines[1], "EdDSA", 1002
	}
	key, err := hex.DecodeString(hexKey)
	check(err)
	var priv ed25519.PrivateKey
	var pub ed25519.PublicKey
	if eddsa {
		priv = ed25519.NewKeyFromSeed(key)
		pub = priv.Public().(ed25519.PublicKey)
	}
	enc := base64.RawURLEncoding
	header := enc.EncodeToString([]byte(`{"alg":"` + alg + `","typ":"JWT"}`))
	sign := func(input string) []byte {
		if eddsa {
			return ed25519.Sign(priv, []byte(input))
		}
		m := hmac.New(sha256.New, key)
		m.Write([]byte(input))
		return m.Sum(nil)
	}
	var out strings.Builder
	ok := 0
	for _, c := range lines[2:limit] {
		if c == "" {
			continue
		}
		var claims map[string]any
		check(json.Unmarshal([]byte(c), &claims))
		if !claimsOk(claims) {
			panic("bad claims")
		}
		input := header + "." + enc.EncodeToString([]byte(c))
		token := input + "." + enc.EncodeToString(sign(input))
		out.WriteString(token)
		out.WriteByte('\n')
		parts := strings.Split(token, ".")
		if len(parts) != 3 {
			panic("segments")
		}
		hb, err := enc.DecodeString(parts[0])
		check(err)
		var hdr map[string]any
		check(json.Unmarshal(hb, &hdr))
		_, crit := hdr["crit"]
		_, b64 := hdr["b64"]
		if hdr["alg"] != alg || crit || b64 {
			panic("header")
		}
		sig, err := enc.DecodeString(parts[2])
		check(err)
		signed := parts[0] + "." + parts[1]
		good := false
		if eddsa {
			good = ed25519.Verify(pub, []byte(signed), sig)
		} else {
			good = len(sig) == 32 && subtle.ConstantTimeCompare(sig, sign(signed)) == 1
		}
		if !good {
			panic("signature")
		}
		body, err := enc.DecodeString(parts[1])
		check(err)
		var cl map[string]any
		check(json.Unmarshal(body, &cl))
		exp, hasExp := cl["exp"].(float64)
		nbf, hasNbf := cl["nbf"].(float64)
		if !claimsOk(cl) || (hasExp && !(exp > now)) || (hasNbf && nbf > now) {
			panic("claims")
		}
		if string(body) == c {
			ok++
		}
	}
	out.WriteString("verified " + strconv.Itoa(ok) + "\n")
	return []byte(out.String())
}

type version struct {
	text string
	n    [3]uint64
	pre  []string
}

func isNum(s string) bool {
	for i := 0; i < len(s); i++ {
		if s[i] < '0' || s[i] > '9' {
			return false
		}
	}
	return len(s) > 0
}

func identOk(s string, pre bool) bool {
	if s == "" {
		return false
	}
	for i := 0; i < len(s); i++ {
		c := s[i]
		if !(c >= '0' && c <= '9' || c >= 'a' && c <= 'z' || c >= 'A' && c <= 'Z' || c == '-') {
			return false
		}
	}
	return !(pre && len(s) > 1 && s[0] == '0' && isNum(s))
}

// parseVersion accepts strict SemVer 2.0.0 text only.
func parseVersion(s string) version {
	v := version{text: s}
	rest := s
	if i := strings.IndexByte(rest, '+'); i >= 0 {
		for _, id := range strings.Split(rest[i+1:], ".") {
			if !identOk(id, false) {
				panic("bad build " + s)
			}
		}
		rest = rest[:i]
	}
	if i := strings.IndexByte(rest, '-'); i >= 0 {
		v.pre = strings.Split(rest[i+1:], ".")
		for _, id := range v.pre {
			if !identOk(id, true) {
				panic("bad pre-release " + s)
			}
		}
		rest = rest[:i]
	}
	parts := strings.Split(rest, ".")
	if len(parts) != 3 || len(s) > 256 {
		panic("bad version " + s)
	}
	for i, p := range parts {
		if !isNum(p) || (len(p) > 1 && p[0] == '0') {
			panic("bad component " + s)
		}
		n, err := strconv.ParseUint(p, 10, 64)
		check(err)
		v.n[i] = n
	}
	return v
}

func cmpIdent(a, b string) int {
	na, nb := isNum(a), isNum(b)
	switch {
	case na && nb:
		if len(a) != len(b) {
			if len(a) < len(b) {
				return -1
			}
			return 1
		}
		return strings.Compare(a, b)
	case na:
		return -1
	case nb:
		return 1
	}
	return strings.Compare(a, b)
}

func cmpVersion(x, y *version) int {
	for i := 0; i < 3; i++ {
		if x.n[i] != y.n[i] {
			if x.n[i] < y.n[i] {
				return -1
			}
			return 1
		}
	}
	switch {
	case x.pre == nil && y.pre == nil:
		return 0
	case x.pre == nil:
		return 1
	case y.pre == nil:
		return -1
	}
	for i := 0; i < len(x.pre) && i < len(y.pre); i++ {
		if c := cmpIdent(x.pre[i], y.pre[i]); c != 0 {
			return c
		}
	}
	return len(x.pre) - len(y.pre)
}

func semverSort(in []byte) []byte {
	var vs []version
	for _, line := range strings.Split(string(in), "\n") {
		if line != "" {
			vs = append(vs, parseVersion(line))
		}
	}
	sort.SliceStable(vs, func(i, j int) bool { return cmpVersion(&vs[i], &vs[j]) < 0 })
	var out strings.Builder
	for i := range vs {
		out.WriteString(vs[i].text)
		out.WriteByte('\n')
	}
	return []byte(out.String())
}

// globRegex translates a glob: ** spans segments, * and ? stay inside one, braces alternate.
func globRegex(p string) *regexp.Regexp {
	var re strings.Builder
	depth := 0
	for i := 0; i < len(p); {
		c := p[i]
		switch {
		case c == '*':
			start := i == 0 || p[i-1] == '/'
			if i+1 < len(p) && p[i+1] == '*' && start {
				if i+2 < len(p) && p[i+2] == '/' {
					re.WriteString("(?:.*/)?")
					i += 3
					continue
				}
				if i+2 == len(p) {
					re.WriteString(".*")
					i += 2
					continue
				}
			}
			re.WriteString("[^/]*")
			i++
		case c == '?':
			re.WriteString("[^/]")
			i++
		case c == '[':
			j := strings.IndexByte(p[i+2:], ']') + i + 2
			body := p[i+1 : j]
			if strings.HasPrefix(body, "!") {
				body = "^" + body[1:]
			}
			re.WriteString("[" + body + "]")
			i = j + 1
		case c == '{':
			re.WriteString("(?:")
			depth++
			i++
		case c == '}' && depth > 0:
			re.WriteString(")")
			depth--
			i++
		case c == ',' && depth > 0:
			re.WriteString("|")
			i++
		default:
			re.WriteString(regexp.QuoteMeta(string(c)))
			i++
		}
	}
	return regexp.MustCompile("^" + re.String() + "$")
}

func globMatch(in []byte) []byte {
	text := string(in)
	blank := strings.Index(text, "\n\n")
	pats := strings.Split(text[:blank], "\n")
	var paths []string
	for _, p := range strings.Split(text[blank+2:], "\n") {
		if p != "" {
			paths = append(paths, p)
		}
	}
	out := make([]byte, 0, len(pats)*(len(paths)+1))
	for _, p := range pats {
		re := globRegex(p)
		for _, path := range paths {
			if re.MatchString(path) {
				out = append(out, '1')
			} else {
				out = append(out, '0')
			}
		}
		out = append(out, '\n')
	}
	return out
}

func run(work string, in []byte) []byte {
	switch work {
	case "json", "sjson":
		return jsonRoundtrip(in)
	case "jsonl":
		return jsonlFilter(in)
	case "jsonrpc":
		return rpcLines(in)
	case "sse":
		return sseAccumulate(in)
	case "jwt-hs256":
		return jwtRun(in, false)
	case "jwt-eddsa":
		return jwtRun(in, true)
	case "semver":
		return semverSort(in)
	case "glob":
		return globMatch(in)
	}
	panic("unknown workload " + work)
}

func main() {
	in, err := os.ReadFile(os.Args[2])
	check(err)
	t0 := time.Now()
	out := run(os.Args[1], in)
	ns := time.Since(t0).Nanoseconds()
	if len(os.Args) > 3 {
		check(os.WriteFile(os.Args[3], out, 0o644))
		return
	}
	fmt.Printf("%d:%d %d\n", len(out), signature(out), ns)
}
