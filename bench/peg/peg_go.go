// bench/peg/peg_go.go -- Go baseline implementing the exact PBC1 Packrat PEG + Warth LR VM.
// Usage: peg_go <workload:json|arith> <fx-dir> <reps> [verify-out-path]
package main

import (
	"bufio"
	"bytes"
	"encoding/binary"
	"fmt"
	"os"
	"strconv"
	"time"
)

const replayBase int32 = -1000000001

type Grammar struct {
	code      []int32
	sets      []uint32
	lits      [][]byte
	ruleLR    []int32
	ruleNames []string
	capNames  []string
	startRule int
}

type AstNode struct {
	rule  string
	start int32
	end   int32
	text  string
	kids  []*AstNode
}

type frame struct {
	rid   int32
	start int32
	kids  []*AstNode
}

func rdU32(b []byte, off *int) uint32 {
	v := binary.LittleEndian.Uint32(b[*off : *off+4])
	*off += 4
	return v
}

func rdBytes(b []byte, off *int) []byte {
	n := int(rdU32(b, off))
	out := make([]byte, n)
	copy(out, b[*off:*off+n])
	*off += n
	return out
}

func loadGrammar(path string) *Grammar {
	raw, err := os.ReadFile(path)
	if err != nil {
		panic(err)
	}
	if string(raw[:4]) != "PBC1" {
		panic("bad header")
	}
	off := 4
	codeLen := int(rdU32(raw, &off))
	setsLen := int(rdU32(raw, &off))
	nlits := int(rdU32(raw, &off))
	nrules := int(rdU32(raw, &off))
	ncaps := int(rdU32(raw, &off))
	startRule := int(rdU32(raw, &off))
	g := &Grammar{
		code:      make([]int32, codeLen),
		sets:      make([]uint32, setsLen),
		ruleLR:    make([]int32, nrules),
		lits:      make([][]byte, nlits),
		ruleNames: make([]string, nrules),
		capNames:  make([]string, ncaps),
		startRule: startRule,
	}
	for i := 0; i < codeLen; i++ {
		g.code[i] = int32(rdU32(raw, &off))
	}
	for i := 0; i < setsLen; i++ {
		g.sets[i] = rdU32(raw, &off)
	}
	for i := 0; i < nrules; i++ {
		g.ruleLR[i] = int32(rdU32(raw, &off))
	}
	for i := 0; i < nlits; i++ {
		g.lits[i] = rdBytes(raw, &off)
	}
	for i := 0; i < nrules; i++ {
		g.ruleNames[i] = string(rdBytes(raw, &off))
	}
	for i := 0; i < ncaps; i++ {
		g.capNames[i] = string(rdBytes(raw, &off))
	}
	return g
}

func memoBucket(rule, pos, ep, mask int32) int {
	h := (uint64(pos&67108863) * 1315423) ^ (uint64(rule&65535) * 65599) ^ (uint64(ep&1048575) * 265443)
	return int(((h ^ (h >> 11)) & uint64(mask)) * 12)
}

func memoProbe2(memo []int32, b int, pos, rule, ep int32) int {
	if memo[b] == pos && memo[b+1] == rule && memo[b+2] == ep {
		return b
	}
	if memo[b+6] == pos && memo[b+7] == rule && memo[b+8] == ep {
		return b + 6
	}
	return -1
}

func memoStore2(memo []int32, mask, pos, rule, ep, epos, cs, cc int32) {
	b := memoBucket(rule, pos, ep, mask)
	p0, p1 := memo[b], memo[b+6]
	var off int
	if p0 == pos && memo[b+1] == rule && memo[b+2] == ep {
		off = b
	} else if p1 == pos && memo[b+7] == rule && memo[b+8] == ep {
		off = b + 6
	} else if p0 < 0 {
		off = b
	} else if p1 < 0 || p1 < p0 {
		off = b + 6
	} else {
		off = b
	}
	memo[off] = pos
	memo[off+1] = rule
	memo[off+2] = ep
	memo[off+3] = epos
	memo[off+4] = cs
	memo[off+5] = cc
}

func runVM(g *Grammar, inp []byte) (*AstNode, int) {
	n := len(inp)
	nb := 4
	want := n >> 2
	if want < 16 {
		want = 16
	}
	if want > 32768 {
		want = 32768
	}
	for nb < want {
		nb <<= 1
	}
	mask := int32(nb - 1)
	memo := make([]int32, nb*12)
	for i := range memo {
		memo[i] = -1
	}
	stk := make([]int32, 0, 6144)
	capLog := make([]int32, 0, 65536)
	mcap := make([]int32, 0, 65536)
	lr := make([]int32, 0, 256)

	code := g.code
	sets := g.sets
	rlr := g.ruleLR
	pc, pos := 0, 0
	var lrEp int32

vmLoop:
	for {
		failed := false
		switch code[pc] {
		case 0:
			break vmLoop
		case 1:
			if pos < n && inp[pos] == byte(code[pc+1]) {
				pos++
				pc += 3
			} else {
				failed = true
			}
		case 2:
			lit := g.lits[code[pc+1]]
			if n-pos >= len(lit) && bytes.Equal(inp[pos:pos+len(lit)], lit) {
				pos += len(lit)
				pc += 3
			} else {
				failed = true
			}
		case 3:
			base := int(code[pc+1]) << 3
			if pos < n {
				b := inp[pos]
				if (sets[base+int(b>>5)] & (1 << (b & 31))) != 0 {
					pos++
					pc += 3
				} else {
					failed = true
				}
			} else {
				failed = true
			}
		case 4:
			if pos < n {
				pos++
				pc += 3
			} else {
				failed = true
			}
		case 5:
			base := int(code[pc+1]) << 3
			for pos < n {
				b := inp[pos]
				if (sets[base+int(b>>5)] & (1 << (b & 31))) == 0 {
					break
				}
				pos++
			}
			pc += 3
		case 6:
			base := int(code[pc+1]) << 3
			p0 := pos
			for pos < n {
				b := inp[pos]
				if (sets[base+int(b>>5)] & (1 << (b & 31))) == 0 {
					break
				}
				pos++
			}
			if pos > p0 {
				pc += 3
			} else {
				failed = true
			}
		case 7:
			if pos < n && inp[pos] == byte(code[pc+1]) {
				pos++
				pc += 3
			} else {
				pc = int(code[pc+2])
			}
		case 8:
			base := int(code[pc+1]) << 3
			if pos < n && (sets[base+int(inp[pos]>>5)]&(1<<(inp[pos]&31))) != 0 {
				pos++
				pc += 3
			} else {
				pc = int(code[pc+2])
			}
		case 9:
			if pos < n && inp[pos] == byte(code[pc+1]) {
				pc += 3
			} else {
				pc = int(code[pc+2])
			}
		case 10:
			base := int(code[pc+1]) << 3
			if pos < n && (sets[base+int(inp[pos]>>5)]&(1<<(inp[pos]&31))) != 0 {
				pc += 3
			} else {
				pc = int(code[pc+2])
			}
		case 11:
			pc = int(code[pc+1])
		case 12:
			stk = append(stk, code[pc+2], code[pc+1], int32(pos), int32(len(capLog)), 0, 0)
			pc += 3
		case 13:
			stk = stk[:len(stk)-6]
			pc = int(code[pc+1])
		case 14:
			sp := len(stk)
			if int32(pos) <= stk[sp-4] {
				stk = stk[:sp-6]
				pc += 3
			} else {
				stk[sp-4] = int32(pos)
				stk[sp-3] = int32(len(capLog))
				pc = int(code[pc+1])
			}
		case 15:
			nsp := len(stk) - 6
			pos = int(stk[nsp+2])
			capLog = capLog[:stk[nsp+3]]
			stk = stk[:nsp]
			pc = int(code[pc+1])
		case 16:
			nsp := len(stk) - 6
			pos = int(stk[nsp+2])
			capLog = capLog[:stk[nsp+3]]
			stk = stk[:nsp]
			failed = true
		case 17:
			failed = true
		case 18:
			sp := len(stk)
			if sp >= 6 && stk[sp-6] == 0 {
				stk[sp-5] = -1
			}
			pc += 3
		case 19:
			stk = append(stk, 4, int32(pc+3), code[pc+1], int32(pos), int32(len(capLog)), 0)
			pc = int(code[pc+2])
		case 20:
			rid, tpc := code[pc+1], int(code[pc+2])
			posi := int32(pos)
			if rlr[rid] == 0 {
				hit := memoProbe2(memo, memoBucket(rid, posi, 0, mask), posi, rid, 0)
				if hit >= 0 {
					ep := memo[hit+3]
					if ep < 0 {
						failed = true
					} else {
						cc := memo[hit+5]
						if cc > 0 {
							capLog = append(capLog, memo[hit+4], replayBase-cc)
						}
						pos = int(ep)
						pc += 3
					}
				} else {
					stk = append(stk, 5, int32(pc+3), rid, posi, int32(len(capLog)), 0)
					pc = tpc
				}
			} else {
				scc := rlr[rid]
				found := -1
				var pep int32
				for idx := len(lr) - 8; idx >= 0; idx -= 8 {
					if lr[idx+1] < posi {
						break
					}
					if lr[idx+1] == posi && lr[idx] == rid {
						found = idx
						break
					}
					if pep == 0 && lr[idx+1] == posi && rlr[lr[idx]] == scc {
						pep = lr[idx+6]
					}
				}
				if found >= 0 {
					lr[found+2] = 1
					send := lr[found+3]
					if send < 0 {
						failed = true
					} else {
						sc := lr[found+5]
						if sc > 0 {
							capLog = append(capLog, lr[found+4], replayBase-sc)
						}
						pos = int(send)
						pc += 3
					}
				} else {
					hit := memoProbe2(memo, memoBucket(rid, posi, pep, mask), posi, rid, pep)
					if hit >= 0 {
						ep := memo[hit+3]
						if ep < 0 {
							failed = true
						} else {
							cc := memo[hit+5]
							if cc > 0 {
								capLog = append(capLog, memo[hit+4], replayBase-cc)
							}
							pos = int(ep)
							pc += 3
						}
					} else {
						lrEp++
						cep := lrEp
						lidx := int32(len(lr))
						lr = append(lr, rid, posi, 0, -1, 0, 0, cep, int32(tpc))
						stk = append(stk, 6, int32(pc+3), rid, posi, int32(len(capLog)), lidx)
						pc = tpc
					}
				}
			}
		case 21:
			if len(stk) < 6 {
				break vmLoop
			}
			nsp := len(stk) - 6
			tag, rpc, rid, spos, scap, lidx := stk[nsp], int(stk[nsp+1]), stk[nsp+2], stk[nsp+3], int(stk[nsp+4]), int(stk[nsp+5])
			stk = stk[:nsp]
			if tag == 4 {
				pc = rpc
			} else if tag == 5 {
				lanes := len(capLog) - scap
				if lanes == 0 {
					memoStore2(memo, mask, spos, rid, 0, int32(pos), 0, 0)
				} else if lanes == 2 && capLog[scap+1] <= replayBase {
					memoStore2(memo, mask, spos, rid, 0, int32(pos), capLog[scap], replayBase-capLog[scap+1])
				} else {
					cs, cc := int32(len(mcap)), int32(lanes>>1)
					mcap = append(mcap, capLog[scap:]...)
					memoStore2(memo, mask, spos, rid, 0, int32(pos), cs, cc)
					capLog = append(capLog[:scap], cs, replayBase-cc)
				}
				pc = rpc
			} else {
				scc := rlr[rid]
				if lr[lidx+2] != 0 {
					if int32(pos) > lr[lidx+3] {
						lanes := len(capLog) - scap
						var cs, cc int32
						if lanes == 2 && capLog[scap+1] <= replayBase {
							cs, cc = capLog[scap], replayBase-capLog[scap+1]
						} else if lanes > 0 {
							cs, cc = int32(len(mcap)), int32(lanes>>1)
							mcap = append(mcap, capLog[scap:]...)
						}
						lrEp++
						lr[lidx+3], lr[lidx+4], lr[lidx+5], lr[lidx+6] = int32(pos), cs, cc, lrEp
						stk = append(stk, 6, int32(rpc), rid, spos, int32(scap), int32(lidx))
						pos = int(spos)
						capLog = capLog[:scap]
						pc = int(lr[lidx+7])
					} else {
						var sep int32
						for k := lidx - 8; k >= 0; k -= 8 {
							if lr[k+1] < spos {
								break
							}
							if lr[k+1] == spos && rlr[lr[k]] == scc {
								sep = lr[k+6]
								break
							}
						}
						send, ss, sc := lr[lidx+3], lr[lidx+4], lr[lidx+5]
						lr = lr[:lidx]
						memoStore2(memo, mask, spos, rid, sep, send, ss, sc)
						capLog = capLog[:scap]
						if sc > 0 {
							capLog = append(capLog, ss, replayBase-sc)
						}
						pos = int(send)
						pc = rpc
					}
				} else {
					var sep int32
					for k := lidx - 8; k >= 0; k -= 8 {
						if lr[k+1] < spos {
							break
						}
						if lr[k+1] == spos && rlr[lr[k]] == scc {
							sep = lr[k+6]
							break
						}
					}
					lr = lr[:lidx]
					lanes := len(capLog) - scap
					if lanes == 0 {
						memoStore2(memo, mask, spos, rid, sep, int32(pos), 0, 0)
					} else if lanes == 2 && capLog[scap+1] <= replayBase {
						memoStore2(memo, mask, spos, rid, sep, int32(pos), capLog[scap], replayBase-capLog[scap+1])
					} else {
						cs, cc := int32(len(mcap)), int32(lanes>>1)
						mcap = append(mcap, capLog[scap:]...)
						memoStore2(memo, mask, spos, rid, sep, int32(pos), cs, cc)
						capLog = append(capLog[:scap], cs, replayBase-cc)
					}
					pc = rpc
				}
			}
		case 22:
			capLog = append(capLog, int32(pos), code[pc+1])
			pc += 3
		case 23:
			capLog = append(capLog, int32(pos), -1-code[pc+1])
			pc += 3
		}

		if failed {
			for {
				if len(stk) < 6 {
					panic("parse failed")
				}
				nsp := len(stk) - 6
				tag, a1, a2, a3, a4, a5 := stk[nsp], stk[nsp+1], stk[nsp+2], stk[nsp+3], stk[nsp+4], stk[nsp+5]
				stk = stk[:nsp]
				if tag <= 3 {
					pos = int(a2)
					capLog = capLog[:a3]
					if a1 >= 0 {
						pc = int(a1)
						break
					}
				} else if tag == 4 {
					capLog = capLog[:a4]
				} else if tag == 5 {
					memoStore2(memo, mask, a3, a2, 0, -1, 0, 0)
					capLog = capLog[:a4]
				} else {
					lidx := int(a5)
					scc := rlr[a2]
					var sep int32
					for k := lidx - 8; k >= 0; k -= 8 {
						if lr[k+1] < a3 {
							break
						}
						if lr[k+1] == a3 && rlr[lr[k]] == scc {
							sep = lr[k+6]
							break
						}
					}
					send := lr[lidx+3]
					if lr[lidx+2] != 0 && send >= 0 {
						ss, sc := lr[lidx+4], lr[lidx+5]
						lr = lr[:lidx]
						memoStore2(memo, mask, a3, a2, sep, send, ss, sc)
						capLog = capLog[:a4]
						if sc > 0 {
							capLog = append(capLog, ss, replayBase-sc)
						}
						pos = int(send)
						pc = int(a1)
						break
					}
					lr = lr[:lidx]
					memoStore2(memo, mask, a3, a2, sep, -1, 0, 0)
					capLog = capLog[:a4]
				}
			}
		}
	}
	if pos != n {
		panic("incomplete parse")
	}

	type walkF struct{ buf, idx, end int }
	wstk := make([]walkF, 0, 64)
	frames := make([]frame, 0, 64)
	var roots []*AstNode
	wbuf, widx, wend := 0, 0, len(capLog)
	ncnt := 0
	for {
		if widx >= wend {
			if len(wstk) == 0 {
				break
			}
			top := wstk[len(wstk)-1]
			wstk = wstk[:len(wstk)-1]
			wbuf, widx, wend = top.buf, top.idx, top.end
			continue
		}
		var src []int32
		if wbuf == 0 {
			src = capLog
		} else {
			src = mcap
		}
		a, b := src[widx], src[widx+1]
		widx += 2
		if b <= replayBase {
			rlanes := int(replayBase-b) << 1
			if widx < wend {
				wstk = append(wstk, walkF{wbuf, widx, wend})
			}
			wbuf, widx, wend = 1, int(a), int(a)+rlanes
		} else if b >= 0 {
			frames = append(frames, frame{rid: b, start: a})
			ncnt++
		} else if len(frames) > 0 {
			fr := frames[len(frames)-1]
			frames = frames[:len(frames)-1]
			txt := ""
			if len(fr.kids) == 0 {
				txt = string(inp[fr.start:a])
			}
			nd := &AstNode{rule: g.capNames[fr.rid], start: fr.start, end: a, text: txt, kids: fr.kids}
			if len(frames) > 0 {
				p := &frames[len(frames)-1]
				p.kids = append(p.kids, nd)
			} else {
				roots = append(roots, nd)
			}
		}
	}
	sname := g.ruleNames[g.startRule]
	var root *AstNode
	if len(roots) == 1 && roots[0].rule == sname && roots[0].start == 0 && int(roots[0].end) == n {
		root = roots[0]
	} else {
		ncnt++
		txt := ""
		if len(roots) == 0 {
			txt = string(inp)
		}
		root = &AstNode{rule: sname, start: 0, end: int32(n), text: txt, kids: roots}
	}
	return root, ncnt
}

func writeCanon(path string, root *AstNode) {
	f, err := os.Create(path)
	if err != nil {
		panic(err)
	}
	defer f.Close()
	w := bufio.NewWriterSize(f, 1<<16)
	wl := []*AstNode{root}
	for len(wl) > 0 {
		nd := wl[len(wl)-1]
		wl = wl[:len(wl)-1]
		fmt.Fprintf(w, "%s:%d:%d:%d:%s\n", nd.rule, nd.start, nd.end, len(nd.kids), nd.text)
		for i := len(nd.kids) - 1; i >= 0; i-- {
			wl = append(wl, nd.kids[i])
		}
	}
	w.Flush()
}

func main() {
	wl := os.Args[1]
	dir := os.Args[2]
	reps, _ := strconv.Atoi(os.Args[3])
	if reps < 1 {
		reps = 1
	}
	vout := ""
	if len(os.Args) >= 5 {
		vout = os.Args[4]
	}
	pbcFile := "arith.pegbc"
	inpFile := "arith_500k.txt"
	if wl == "json" {
		pbcFile = "json.pegbc"
		inpFile = "json_2m.json"
	}
	g := loadGrammar(dir + "/" + pbcFile)
	inp, err := os.ReadFile(dir + "/" + inpFile)
	if err != nil {
		panic(err)
	}
	bestNs := int64(1<<62 - 1)
	var lastAst *AstNode
	lastNodes := 0
	for r := 0; r < reps; r++ {
		t0 := time.Now()
		ast, nc := runVM(g, inp)
		dt := time.Since(t0).Nanoseconds()
		if dt < bestNs {
			bestNs = dt
		}
		lastAst, lastNodes = ast, nc
	}
	if vout != "" {
		writeCanon(vout, lastAst)
	}
	fmt.Printf("RESULT arm=go wl=%s bytes=%d nodes=%d kernel_ns=%d\n", wl, len(inp), lastNodes, bestNs)
}
