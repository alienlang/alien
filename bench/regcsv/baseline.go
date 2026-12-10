// Go stdlib comparator: regexp, encoding/csv, text/template, time.
package main

import (
	"bytes"
	"encoding/csv"
	"fmt"
	"os"
	"regexp"
	"sort"
	"strconv"
	"strings"
	"text/template"
	"time"
)

func need(err error) {
	if err != nil {
		panic(err)
	}
}

func workRegexScan(input []byte, verify bool) []byte {
	pats := []string{
		`X-Trace-Id: [0-9a-f]{16}`,
		`(GET|POST|PUT|DELETE) /[a-z0-9/_-]+`,
		`[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z`,
		`[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}`,
		`[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}`,
		`[a-z0-9._+-]+@[a-z0-9.-]+\.[a-z]{2,}`,
	}
	var out bytes.Buffer
	if verify {
		out.Grow(2097152)
	}
	for _, pat := range pats {
		re := regexp.MustCompile(pat)
		all := re.FindAllIndex(input, -1)
		var cnt, sSum, eSum int64
		for _, sp := range all {
			cnt++
			sSum += int64(sp[0])
			eSum += int64(sp[1])
			if verify {
				fmt.Fprintf(&out, "%d:%d;", sp[0], sp[1])
			}
		}
		if verify {
			out.WriteByte('|')
		}
		fmt.Fprintf(&out, "%d:%d:%d\n", cnt, sSum, eSum)
	}
	return out.Bytes()
}

func workRegexCap(input []byte, verify bool) []byte {
	reCap := regexp.MustCompile(`(GET|POST|PUT|DELETE) (/[a-z0-9/_-]+) ([0-9]{3})`)
	reRep := regexp.MustCompile(`status=([45][0-9]{2})`)
	all := reCap.FindAllSubmatchIndex(input, -1)
	var out bytes.Buffer
	out.Grow(len(input) + 65536)
	var cnt, chk int64
	for _, m := range all {
		cnt++
		chk += int64((m[3] - m[2]) + 3*(m[5]-m[4]) + 7*(m[7]-m[6]))
		if verify {
			fmt.Fprintf(&out, "%d:%d,%d:%d,%d:%d\n", m[2], m[3], m[4], m[5], m[6], m[7])
		}
	}
	fmt.Fprintf(&out, "CAP:%d:%d\n", cnt, chk)
	replaced := reRep.ReplaceAll(input, []byte("ALERT[$1]"))
	out.Write(replaced)
	return out.Bytes()
}

func workRegexRedos(input []byte) []byte {
	re := regexp.MustCompile(`(a+)+b`)
	m0 := re.Match(input)
	withB := make([]byte, len(input)+1)
	copy(withB, input)
	withB[len(input)] = 'b'
	m1 := re.Match(withB)
	var out bytes.Buffer
	if m0 {
		out.WriteString("1\n")
	} else {
		out.WriteString("0\n")
	}
	if m1 {
		out.WriteString("1\n")
	} else {
		out.WriteString("0\n")
	}
	return out.Bytes()
}

func workCSV(input []byte) []byte {
	r := csv.NewReader(bytes.NewReader(input))
	rows, err := r.ReadAll()
	need(err)
	if len(rows) == 0 {
		panic("empty csv")
	}
	colRegion, colAmount := -1, -1
	for i, name := range rows[0] {
		if name == "region" {
			colRegion = i
		}
		if name == "amount" {
			colAmount = i
		}
	}
	var count, sum, mn, mx int64
	first := true
	hist := make(map[string]int64, 16)
	for _, row := range rows[1:] {
		if row[colAmount] != "" {
			v, err := strconv.ParseInt(row[colAmount], 10, 64)
			need(err)
			sum += v
			if first || v < mn {
				mn = v
			}
			if first || v > mx {
				mx = v
			}
			first = false
			count++
		}
		hist[row[colRegion]]++
	}
	keys := make([]string, 0, len(hist))
	for k := range hist {
		keys = append(keys, k)
	}
	sort.Strings(keys)

	var out bytes.Buffer
	out.Grow(len(input) + 1024)
	fmt.Fprintf(&out, "COUNT=%d SUM=%d MIN=%d MAX=%d\n", count, sum, mn, mx)
	for _, k := range keys {
		fmt.Fprintf(&out, "%s=%d\n", k, hist[k])
	}
	w := csv.NewWriter(&out)
	need(w.WriteAll(rows))
	return out.Bytes()
}

func htmlEsc(s string) string {
	var b strings.Builder
	b.Grow(len(s))
	last := 0
	for i := 0; i < len(s); i++ {
		var rep string
		switch s[i] {
		case '&':
			rep = "&amp;"
		case '<':
			rep = "&lt;"
		case '>':
			rep = "&gt;"
		case '"':
			rep = "&quot;"
		case '\'':
			rep = "&#39;"
		default:
			continue
		}
		b.WriteString(s[last:i])
		b.WriteString(rep)
		last = i + 1
	}
	if last == 0 {
		return s
	}
	b.WriteString(s[last:])
	return b.String()
}

type reportItem struct {
	ID, Name, Dept, Amount, Note, Tag string
	Active                            bool
}

type reportData struct {
	Title string
	Count int
	Items []reportItem
}

func workTemplate(input []byte) []byte {
	lines := strings.Split(strings.TrimSuffix(string(input), "\n"), "\n")
	items := make([]reportItem, 0, len(lines))
	for _, line := range lines {
		if line == "" {
			continue
		}
		parts := strings.Split(line, "\t")
		items = append(items, reportItem{
			ID:     parts[0],
			Name:   parts[1],
			Dept:   parts[2],
			Active: parts[3] == "1",
			Amount: parts[4],
			Note:   parts[5],
			Tag:    parts[6],
		})
	}
	funcs := template.FuncMap{
		"esc":   htmlEsc,
		"trim":  strings.TrimSpace,
		"upper": strings.ToUpper,
		"lower": strings.ToLower,
		"def": func(fb, s string) string {
			if s == "" {
				return fb
			}
			return s
		},
		"trunc": func(n int, s string) string {
			if len(s) <= n {
				return s
			}
			return s[:n]
		},
	}
	const src = "<!DOCTYPE html>\n<html><head><title>{{esc .Title}}</title></head>\n<body><h1>{{esc .Title}}</h1><table>\n" +
		"{{range .Items}}<tr class=\"{{if .Active}}ok{{else}}off{{end}}\"><td>{{esc .ID}}</td><td>{{esc .Name}}</td>" +
		"<td>{{esc (upper (trim .Dept))}}</td><td>{{esc (lower (def \"GENERAL\" .Tag))}}</td>" +
		"<td>{{esc .Amount}}</td><td>{{esc (trunc 48 .Note)}}</td></tr>\n" +
		"{{end}}</table><p>Total: {{.Count}}</p></body></html>\n"
	tpl, err := template.New("report").Funcs(funcs).Parse(src)
	need(err)
	var out bytes.Buffer
	out.Grow(524288)
	need(tpl.Execute(&out, reportData{
		Title: "Quarterly Report <Q4> & Summary",
		Count: len(items),
		Items: items,
	}))
	return out.Bytes()
}

func daysInMonth(y int, m time.Month) int {
	switch m {
	case time.February:
		if y%4 == 0 && (y%100 != 0 || y%400 == 0) {
			return 29
		}
		return 28
	case time.April, time.June, time.September, time.November:
		return 30
	default:
		return 31
	}
}

func addMonthsClamped(y int, m time.Month, d int, delta int) (int, time.Month, int) {
	idx := y*12 + int(m-1) + delta
	ny := idx / 12
	nm := time.Month(idx%12 + 1)
	ml := daysInMonth(ny, nm)
	if d > ml {
		d = ml
	}
	return ny, nm, d
}

func workDatetime(input []byte) []byte {
	tz := time.FixedZone("", -18000)
	var out bytes.Buffer
	out.Grow(9000000)
	var buf [64]byte
	s := string(input)
	pos := 0
	for pos < len(s) {
		nl := strings.IndexByte(s[pos:], '\n')
		var eol int
		if nl < 0 {
			eol = len(s)
		} else {
			eol = pos + nl
		}
		if eol > pos {
			t, err := time.Parse(time.RFC3339Nano, s[pos:eol])
			need(err)
			d1 := time.Date(t.Year(), t.Month(), t.Day(), 0, 0, 0, 0, time.UTC).AddDate(0, 0, 17)
			y2, m2, d2 := addMonthsClamped(d1.Year(), d1.Month(), d1.Day(), 5)
			dt2 := time.Date(y2, m2, d2, 0, 0, 0, 0, time.UTC)
			dow := int(dt2.Weekday())
			doy := dt2.YearDay()
			conv := time.Unix(t.Unix()+3661, 0).In(tz)
			b := conv.AppendFormat(buf[:0], time.RFC3339)
			b = append(b, ' ')
			b = dt2.AppendFormat(b, "2006-01-02")
			b = append(b, ' ')
			b = strconv.AppendInt(b, int64(dow), 10)
			b = append(b, ' ')
			b = strconv.AppendInt(b, int64(doy), 10)
			b = append(b, '\n')
			out.Write(b)
		}
		pos = eol + 1
	}
	return out.Bytes()
}

func main() {
	work := os.Args[1]
	input, err := os.ReadFile(os.Args[2])
	need(err)
	verify := len(os.Args) >= 4
	var out []byte
	switch work {
	case "regex-scan":
		out = workRegexScan(input, verify)
	case "regex-cap":
		out = workRegexCap(input, verify)
	case "regex-redos":
		out = workRegexRedos(input)
	case "csv":
		out = workCSV(input)
	case "template":
		out = workTemplate(input)
	case "datetime":
		out = workDatetime(input)
	default:
		panic("unknown work: " + work)
	}
	if verify {
		need(os.WriteFile(os.Args[3], out, 0600))
		return
	}
	var samp [64]byte
	for i := range samp {
		idx := 0
		if len(out) > 1 {
			idx = i * (len(out) - 1) / 63
		}
		samp[i] = out[idx]
	}
	fmt.Printf("%d:%x\n", len(out), samp)
}
