// [Alien pure view (go) | 6 fns, 0 structs | 0 effectful]
package alien

// Alien semantics helpers used below
type AlPair struct {
	Head any
	Tail any
}

func alEq(a, b any) (eq bool) {
	switch a.(type) {
	case []any, map[any]any:
		return false
	}
	defer func() {
		if recover() != nil {
			eq = false
		}
	}()
	return a == b
}
func alEqual(a, b any) bool { // structural equality
	switch x := a.(type) {
	case []any:
		y, ok := b.([]any)
		if !ok || len(x) != len(y) {
			return false
		}
		for i := range x {
			if !alEqual(x[i], y[i]) {
				return false
			}
		}
		return true
	case map[any]any:
		y, ok := b.(map[any]any)
		if !ok || len(x) != len(y) {
			return false
		}
		for k, v := range x {
			yv, exists := y[k]
			if !exists || !alEqual(v, yv) {
				return false
			}
		}
		return true
	default:
		return alEq(a, b)
	}
}
func alLen(v any) int64 {
	switch x := v.(type) {
	case string:
		return int64(len(x))
	case []any:
		return int64(len(x))
	case map[any]any:
		return int64(len(x))
	default:
		return 0
	}
}
func alSub(s any, i, j int64) any {
	switch x := s.(type) {
	case string:
		return x[i:j]
	case []any:
		return x[i:j]
	default:
		return nil
	}
}
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }

// Scans encoded stdlib text for the next placeholder delimiter (backtick 96 or dollar 36)
// so literal spans can be sliced in bulk without per-byte consing.
func xaStdFindSpecial(raw any, idx any, lim any) any {
	if (idx >= lim) {
		return idx
	} else {
		cc := charCode(stringRef(raw, idx))
		if (alEqual(cc, 96) || alEqual(cc, 36)) {
			return idx
		} else {
			return xaStdFindSpecial(raw, (idx + 1), lim)
		}
	}
}

// Expands backtick/dollar placeholders back into real '(' and ')' characters while preserving Stage-0 compatibility.
func xaStdExpandLoop(raw any, idx any, lim any, lp any, rp any, acc any) any {
	if (idx >= lim) {
		return xaJoinRev(acc)
	} else {
		pos := xaStdFindSpecial(raw, idx, lim)
		if (pos > idx) {
			return xaStdExpandLoop(raw, pos, lim, lp, rp, alCons(alSub(raw, idx, pos), acc))
		} else {
			cc := charCode(stringRef(raw, pos))
			if alEqual(cc, 96) {
				return xaStdExpandLoop(raw, (pos + 1), lim, lp, rp, alCons(lp, acc))
			} else {
				return xaStdExpandLoop(raw, (pos + 1), lim, lp, rp, alCons(rp, acc))
			}
		}
	}
}

// Encoded stdlib part 1 (sexp formatter, 88-column pretty-printer, lexer, and reader) chunked for balanced joining.
func xaStdEmbeddedChunks() any {
	__th_1 := nil
	__th_2 := alCons("`defun xa-std-lparen `$ `string-ref `format-sexp `list 1$$ 0$$\n\n`defun xa-std-rparen `$ `string-ref `format-sexp `list 1$$ 2$$\n\n`defun xa-std-join-pass `xs acc$\n  `if `null xs$\n    `reverse acc$\n    `if `null `cdr xs$$\n      `reverse `cons `car xs$ acc$$\n      `let ``m `string-append `car xs$ `nth 1", __th_1)
	__th_3 := alCons(" xs$$$$\n        `xa-std-join-pass `cdr `cdr xs$$ `cons m acc$$$$$$\n\n`defun xa-std-join-chunks `xs$\n  `if `null xs$\n    \"\"\n    `if `null `cdr xs$$ `car xs$ `xa-std-join-chunks `xa-std-join-pass xs nil$$$$$\n\n`defun xa-std-join-rev `rxs$ `xa-std-join-chunks `reverse rxs$$$\n\n`defun xa-std-spaces-loop `n", __th_2)
	__th_4 := alCons(" acc$\n  `if `<= n 0$\n    `xa-std-join-rev acc$\n    `if `>= n 8$\n      `xa-std-spaces-loop `- n 8$ `cons \"        \" acc$$\n      `xa-std-spaces-loop `- n 1$ `cons \" \" acc$$$$$\n\n`defun xa-std-spaces `n$ `xa-std-spaces-loop n nil$$\n\n`defun xa-std-list-len-loop `xs acc$\n  `if `null xs$ acc `xa-std-list-l", __th_3)
	__th_5 := alCons("en-loop `cdr xs$ `+ acc 1$$$$\n\n`defun xa-std-proper-list-p `v$\n  `if `null v$ t `if `pairp v$ `xa-std-proper-list-p `cdr v$$ nil$$$\n\n`defun xa-std-esc-char `cc ch$\n  `if `equal cc 92$\n    \"\\\\\\\\\"\n    `if `equal cc 34$\n      \"\\\\\\\"\"\n      `if `equal cc 10$ \"\\\\n\" `if `equal cc 9$ \"\\\\t\" `if `equal cc 13$", __th_4)
	__th_6 := alCons(" \"\\\\r\" ch$$$$$$\n\n`defun xa-std-esc-run `s idx lim$\n  `if `>= idx lim$\n    idx\n    `let ``cc `char-code-at s idx$$$\n      `if `or `or `equal cc 92$ `equal cc 34$$ `or `equal cc 10$ `or `equal cc 9$ `equal cc 13$$$$\n        idx\n        `xa-std-esc-run s `+ idx 1$ lim$$$$$\n\n`defun xa-std-esc-loop `s id", __th_5)
	__th_7 := alCons("x lim acc$\n  `let ``e `xa-std-esc-run s idx lim$$$\n    `let ``acc2 `if `> e idx$ `cons `substring s idx e$ acc$ acc$$$\n      `if `>= e lim$\n        `xa-std-join-rev `cons \"\\\"\" acc2$$\n        `xa-std-esc-loop s `+ e 1$ lim `cons `xa-std-esc-char `char-code-at s e$ `substring s e `+ e 1$$$ acc2$$$$$$\n", __th_6)
	__th_8 := alCons("\n`defun xa-std-escape-str `s$ `xa-std-esc-loop s 0 `string-length s$ `list \"\\\"\"$$$\n\n`defun xa-std-is-quote-form `v$\n  `if `null `pairp v$$\n    nil\n    `let ``hd `car v$$$\n      `if `not `equal hd 'quote$$\n        nil\n        `let ``tl `cdr v$$$ `if `null `pairp tl$$ nil `null `cdr tl$$$$$$$$\n\n`defun", __th_7)
	__th_9 := alCons(" xa-std-collect-list `cur acc$\n  `if `pairp cur$ `xa-std-collect-list `cdr cur$ `cons `car cur$ acc$$ `cons acc cur$$$\n\n`defun xa-std-push-rev-elems `relems stk$\n  `if `null relems$\n    stk\n    `let ``itm `car relems$$$\n      `let ``nxt `cdr relems$$$\n        `let ``s1 `cons `cons 1 itm$ stk$$$\n    ", __th_8)
	__th_10 := alCons("      `if `null nxt$\n            s1\n            `let ``s2 `cons `cons 0 \" \"$ s1$$$ `xa-std-push-rev-elems nxt s2$$$$$$$$\n\n`defun xa-std-fmt-pair `item stk out lp rp$\n  `if `xa-std-is-quote-form item$\n    `xa-std-fmt-loop `cons `cons 1 `nth 1 item$$ stk$ `cons \"'\" out$ lp rp$\n    `let ``col `xa-std-c", __th_9)
	__th_11 := alCons("ollect-list item nil$$$\n      `let ``relems `car col$$$\n        `let ``tail `cdr col$$$\n          `let ``s1 `cons `cons 0 rp$ stk$$$\n            `let ``s2 `xa-std-fmt-pair-tail tail s1$$$\n              `let ``s3 `xa-std-push-rev-elems relems s2$$$\n                `xa-std-fmt-loop s3 `cons lp out$ lp", __th_10)
	__th_12 := alCons(" rp$$$$$$$$$\n\n`defun xa-std-fmt-pair-tail `tail stk$\n  `if `null tail$ stk `let ``s1 `cons `cons 1 tail$ stk$$$ `cons `cons 0 \" . \"$ s1$$$$\n\n`defun xa-std-fmt-loop `stk out lp rp$\n  `if `null stk$\n    `xa-std-join-rev out$\n    `let ``top `car stk$$$\n      `let ``rem `cdr stk$$$\n        `let ``tag `c", __th_11)
	__th_13 := alCons("ar top$$$\n          `let ``item `cdr top$$$\n            `if `equal tag 0$\n              `xa-std-fmt-loop rem `cons item out$ lp rp$\n              `if `null item$\n                `xa-std-fmt-loop rem `cons \"nil\" out$ lp rp$\n                `if `symbolp item$\n                  `xa-std-fmt-loop rem `co", __th_12)
	__th_14 := alCons("ns `xa-std-sym-repr `symbol-to-string item$$ out$ lp rp$\n                  `if `numberp item$\n                    `xa-std-fmt-loop rem `cons `number-to-string item$ out$ lp rp$\n                    `if `stringp item$\n                      `xa-std-fmt-loop rem `cons `xa-std-escape-str item$ out$ lp rp", __th_13)
	__th_15 := alCons("$\n                      `if `pairp item$\n                        `xa-std-fmt-pair item rem out lp rp$\n                        `if `f64p item$\n                          `xa-std-fmt-loop rem `cons `f64->str item$ out$ lp rp$\n                          `if `slicep item$\n                            `xa-s", __th_14)
	__th_16 := alCons("td-fmt-loop rem `cons `xa-std-escape-str `slice-to-string item$$ out$ lp rp$\n                            `xa-std-fmt-loop rem `cons `format-sexp item$ out$ lp rp$$$$$$$$$$$$$$$\n\n`defun xa-std-format-sexp `val$\n  `let ``lp `xa-std-lparen$$$\n    `let ``rp `xa-std-rparen$$$\n      `let ``job `cons 1 val", __th_15)
	__th_17 := alCons("$$$ `xa-std-fmt-loop `list job$ nil lp rp$$$$$\n\n`defun xa-std-push-pretty-rev `ritems ind sep stk$\n  `if `null ritems$\n    stk\n    `let ``itm `car ritems$$$\n      `let ``s1 `cons `list 1 itm ind$ stk$$$\n        `let ``s2 `cons `list 0 sep 0$ s1$$$\n          `xa-std-push-pretty-rev `cdr ritems$ ind s", __th_16)
	__th_18 := alCons("ep s2$$$$$$\n\n`defun xa-std-fmt-defun-flat `xs acc$\n  `if `null xs$\n    `xa-std-join-rev acc$\n    `let ``s `xa-std-format-sexp `car xs$$$$\n      `let ``nxt `cdr xs$$$\n        `if `null nxt$\n          `xa-std-join-rev `cons s acc$$\n          `xa-std-fmt-defun-flat nxt `cons \" \" `cons s acc$$$$$$$$\n\n`d", __th_17)
	__th_19 := alCons("efun xa-std-pr-defun `val ind stk out lp rp$\n  `let ``nm `xa-std-format-sexp `nth 1 val$$$$\n    `let ``ps `nth 2 val$$$\n      `let ``body `cdr `cdr `cdr val$$$$$\n        `let ``pstr `xa-std-pr-params ps lp rp$$$\n          `let ``hdr `string-append lp `string-append \"defun \" `string-append nm `string", __th_18)
	__th_20 := alCons("-append \" \" pstr$$$$$$\n            `let ``bflat `xa-std-fmt-defun-flat body nil$$$\n              `let ``flat `string-append hdr `string-append \" \" `string-append bflat rp$$$$$\n                `let ``totlen `+ `string-length flat$ ind$$$\n                  `if `<= totlen 88$\n                    `xa-st", __th_19)
	__th_21 := alCons("d-pr-loop stk `cons flat out$ lp rp$\n                    `let ``nind `+ ind 2$$$\n                      `let ``pad `string-append \"\\n\" `xa-std-spaces nind$$$$\n                        `let ``s1 `cons `list 0 rp 0$ stk$$$\n                          `let ``s2 `xa-std-push-pretty-rev `reverse body$ nind p", __th_20)
	__th_22 := alCons("ad s1$$$\n                            `xa-std-pr-loop s2 `cons hdr out$ lp rp$$$$$$$$$$$$$$$\n\n`defun xa-std-pr-params `ps lp rp$\n  `if `null ps$ `string-append lp rp$ `xa-std-format-sexp ps$$$\n\n`defun xa-std-pr-let `val ind stk out lp rp$\n  `let ``bnds `nth 1 val$$$\n    `let ``body `cdr `cdr val$$$$\n", __th_21)
	__th_23 := alCons("      `let ``bindind `+ ind 6$$$\n        `let ``bodyind `+ ind 2$$$\n          `let ``bpad `string-append \"\\n\" `xa-std-spaces bindind$$$$\n            `let ``pad `string-append \"\\n\" `xa-std-spaces bodyind$$$$\n              `let ``s1 `cons `list 0 rp 0$ stk$$$\n                `let ``s2 `xa-std-push-pre", __th_22)
	__th_24 := alCons("tty-rev `reverse body$ bodyind pad s1$$$\n                  `let ``s3 `cons `list 0 rp 0$ s2$$$\n                    `let ``s4 `xa-std-push-pretty-rev `reverse `cdr bnds$$ bindind bpad s3$$$\n                      `let ``s5 `cons `list 1 `car bnds$ bindind$ s4$$$\n                        `let ``open `st", __th_23)
	__th_25 := alCons("ring-append lp `string-append \"let \" lp$$$$\n                          `xa-std-pr-loop s5 `cons open out$ lp rp$$$$$$$$$$$$$$\n\n`defun xa-std-pr-if `val ind stk out lp rp$\n  `let ``tst `nth 1 val$$$\n    `let ``thn `nth 2 val$$$\n      `let ``r3 `cdr `cdr `cdr val$$$$$\n        `let ``pad `string-append ", __th_24)
	__th_26 := alCons("\"\\n\" `xa-std-spaces `+ ind 2$$$$$\n          `let ``s1 `cons `list 0 rp 0$ stk$$$\n            `let ``s2 `xa-std-pr-if-alt r3 `+ ind 2$ pad s1$$$\n              `let ``s3 `cons `list 1 thn `+ ind 2$$ s2$$$\n                `let ``s4 `cons `list 0 pad 0$ s3$$$\n                  `let ``s5 `cons `list 1 ts", __th_25)
	__th_27 := alCons("t `+ ind 4$$ s4$$$\n                    `let ``open `string-append lp \"if \"$$$\n                      `xa-std-pr-loop s5 `cons open out$ lp rp$$$$$$$$$$$$\n\n`defun xa-std-pr-if-alt `r3 ind pad stk$\n  `if `null r3$\n    stk\n    `let ``s1 `cons `list 1 `car r3$ ind$ stk$$$ `cons `list 0 pad 0$ s1$$$$\n\n`de", __th_26)
	__th_28 := alCons("fun xa-std-pr-block `name items ind stk out lp rp$\n  `let ``nind `+ ind 2$$$\n    `let ``pad `string-append \"\\n\" `xa-std-spaces nind$$$$\n      `let ``s1 `cons `list 0 rp 0$ stk$$$\n        `let ``s2 `xa-std-push-pretty-rev `reverse items$ nind pad s1$$$\n          `let ``open `string-append lp name$$$\n", __th_27)
	__th_29 := alCons("            `xa-std-pr-loop s2 `cons open out$ lp rp$$$$$$$\n\n`defun xa-std-pr-while `val ind stk out lp rp$\n  `let ``cond `nth 1 val$$$\n    `let ``body `cdr `cdr val$$$$\n      `let ``nind `+ ind 2$$$\n        `let ``pad `string-append \"\\n\" `xa-std-spaces nind$$$$\n          `let ``s1 `cons `list 0 rp ", __th_28)
	__th_30 := alCons("0$ stk$$$\n            `let ``s2 `xa-std-push-pretty-rev `reverse body$ nind pad s1$$$\n              `let ``s3 `cons `list 1 cond `+ ind 7$$ s2$$$\n                `let ``open `string-append lp \"while \"$$$\n                  `xa-std-pr-loop s3 `cons open out$ lp rp$$$$$$$$$$\n\n`defun xa-std-pr-dispatch ", __th_29)
	__th_31 := alCons("`val ind stk out lp rp$\n  `let ``hd `car val$$$\n    `let ``n `xa-std-list-len-loop val 0$$$\n      `if `and `equal hd 'defun$ `>= n 4$$\n        `xa-std-pr-defun val ind stk out lp rp$\n        `let ``flat `xa-std-format-sexp val$$$\n          `let ``totlen `+ `string-length flat$ ind$$$\n            `if", __th_30)
	__th_32 := alCons(" `<= totlen 88$\n              `xa-std-pr-loop stk `cons flat out$ lp rp$\n              `if `and `and `equal hd 'let$ `>= n 3$$ `pairp `nth 1 val$$$\n                `xa-std-pr-let val ind stk out lp rp$\n                `if `and `equal hd 'if$ `equal n 3$$\n                  `xa-std-pr-if val ind stk o", __th_31)
	__th_33 := alCons("ut lp rp$\n                  `if `and `equal hd 'if$ `equal n 4$$\n                    `xa-std-pr-if val ind stk out lp rp$\n                    `if `and `equal hd 'list$ `>= n 4$$\n                      `xa-std-pr-block \"list\" `cdr val$ ind stk out lp rp$\n                      `if `and `equal hd 'catch", __th_32)
	__th_34 := alCons("-return$ `>= n 2$$\n                        `xa-std-pr-block \"catch-return\" `cdr val$ ind stk out lp rp$\n                        `if `and `equal hd 'while$ `>= n 3$$\n                          `xa-std-pr-while val ind stk out lp rp$\n                          `if `and `equal hd 'progn$ `>= n 2$$\n      ", __th_33)
	__th_35 := alCons("                      `xa-std-pr-block \"progn\" `cdr val$ ind stk out lp rp$\n                            `if `and `equal hd 'and$ `>= n 3$$\n                              `xa-std-pr-block \"and\" `cdr val$ ind stk out lp rp$\n                              `if `and `equal hd 'or$ `>= n 3$$\n               ", __th_34)
	__th_36 := alCons("                 `xa-std-pr-block \"or\" `cdr val$ ind stk out lp rp$\n                                `xa-std-pr-loop stk `cons flat out$ lp rp$$$$$$$$$$$$$$$$$\n\n`defun xa-std-pr-loop `stk out lp rp$\n  `if `null stk$\n    `xa-std-join-rev out$\n    `let ``top `car stk$$$\n      `let ``rem `cdr stk$$$\n   ", __th_35)
	__th_37 := alCons("     `let ``tag `car top$$$\n          `let ``val `nth 1 top$$$\n            `let ``ind `nth 2 top$$$\n              `if `equal tag 0$\n                `xa-std-pr-loop rem `cons val out$ lp rp$\n                `if `null `pairp val$$\n                  `xa-std-pr-loop rem `cons `xa-std-format-sexp val$ ou", __th_36)
	__th_38 := alCons("t$ lp rp$\n                  `if `null `xa-std-proper-list-p val$$\n                    `xa-std-pr-loop rem `cons `xa-std-format-sexp val$ out$ lp rp$\n                    `xa-std-pr-dispatch val ind rem out lp rp$$$$$$$$$$$\n\n`defun xa-std-format-prog-loop `forms acc lp rp$\n  `if `null forms$\n    `xa-s", __th_37)
	__th_39 := alCons("td-join-rev `cons \"\\n\" acc$$\n    `let ``job `list 1 `car forms$ 0$$$\n      `let ``fstr `xa-std-pr-loop `list job$ nil lp rp$$$\n        `let ``nxt `cdr forms$$$\n          `if `null nxt$\n            `xa-std-format-prog-loop nxt `cons fstr acc$ lp rp$\n            `xa-std-format-prog-loop nxt `cons \"\\n\\", __th_38)
	__th_40 := alCons("n\" `cons fstr acc$$ lp rp$$$$$$$\n\n`defun xa-std-format-program `forms$\n  `if `null forms$\n    \"\"\n    `let ``lp `xa-std-lparen$$$\n      `let ``rp `xa-std-rparen$$$ `xa-std-format-prog-loop forms nil lp rp$$$$$\n\n`defun xa-std-is-ws `cc$\n  `or `or `or `equal cc 32$ `equal cc 9$$ `equal cc 10$$ `equal c", __th_39)
	__th_41 := alCons("c 13$$$\n\n`defun xa-std-is-delim `cc$\n  `if `xa-std-is-ws cc$\n    t\n    `or\n      `or `or `or `equal cc 40$ `equal cc 41$$ `equal cc 59$$ `equal cc 34$$\n      `or `equal cc 39$ `or `equal cc 44$ `equal cc 96$$$$$$\n\n`defun xa-std-skip-comment `s idx n$\n  `if `>= idx n$\n    idx\n    `let ``cc `char-code `string-ref s idx$$$$\n      `if `equa", __th_40)
	__th_42 := alCons("l cc 10$ idx `xa-std-skip-comment s `+ idx 1$ n$$$$$\n\n`defun xa-std-scan-atom `s idx n$\n  `if `>= idx n$\n    idx\n    `let ``cc `char-code `string-ref s idx$$$$\n      `if `xa-std-is-delim cc$ idx `xa-std-scan-atom s `+ idx 1$ n$$$$$\n\n`defun xa-std-unesc `ch$\n  `if `equal ch \"n\"$\n    \"\\n\"\n    `if `equ", __th_41)
	__th_43 := alCons("al ch \"t\"$\n      \"\\t\"\n      `if `equal ch \"r\"$ \"\\r\" `if `equal ch \"\\\"\"$ \"\\\"\" `if `equal ch \"\\\\\"$ \"\\\\\" ch$$$$$$\n\n`defun xa-std-scan-run `s idx n term$\n  `if `>= idx n$\n    idx\n    `let ``cc `char-code-at s idx$$$\n      `if `or `equal cc term$ `equal cc 92$$ idx `xa-std-scan-run s `+ idx 1$ n term$$$$", __th_42)
	__th_44 := alCons("$\n\n`defun xa-std-scan-str `s idx n acc term$\n  `let ``e `xa-std-scan-run s idx n term$$$\n    `let ``acc2 `if `> e idx$ `cons `substring s idx e$ acc$ acc$$$\n      `if `>= `+ e 1$ n$\n        `if `and `< e n$ `equal `char-code-at s e$ term$$\n          `cons `+ e 1$ `xa-std-join-rev acc2$$\n          `cons nil ", __th_43)
	__th_45 := alCons("`if `equal term 34$ \"Unterminated string literal\" \"Unterminated |symbol|\"$$$\n        `if `equal `char-code-at s e$ term$\n          `cons `+ e 1$ `xa-std-join-rev acc2$$\n          `xa-std-scan-str-esc s e n acc2 term$$$$$$\n\n`defun xa-std-scan-str-esc `s idx n acc term$\n  `let ``nxtch `string-ref", __th_44)
	__th_46 := alCons(" s `+ idx 1$$$$\n    `let ``rep `xa-std-unesc nxtch$$$ `xa-std-scan-str s `+ idx 2$ n `cons rep acc$ term$$$$\n\n`defun xa-std-tok-loop `s idx n acc$\n  `if `>= idx n$\n    `cons t `reverse acc$$\n    `let ``cc `char-code `string-ref s idx$$$$\n      `if `xa-std-is-ws cc$\n        `xa-std-tok-loop s `+ idx 1$ n acc$", __th_45)
	__th_47 := alCons("\n        `if `equal cc 59$\n          `xa-std-tok-comment s `+ idx 1$ n acc$\n          `if `and `equal cc 35$ `and `< `+ idx 1$ n$ `equal `char-code `string-ref s `+ idx 1$$$ 40$$$\n            `xa-std-tok-loop s `+ idx 2$ n `cons `cons 6 nil$ acc$$\n            `if `equal cc 40$\n              `xa-std-", __th_46)
	__th_48 := alCons("tok-loop s `+ idx 1$ n `cons `cons 1 nil$ acc$$\n              `if `equal cc 41$\n                `xa-std-tok-loop s `+ idx 1$ n `cons `cons 2 nil$ acc$$\n                `if `equal cc 39$\n                  `xa-std-tok-loop s `+ idx 1$ n `cons `cons 3 'quote$ acc$$\n                  `if `equal cc 96$\n                    `xa-std-tok-loop s `+ idx 1$ n `cons `cons 3 'quasiquote$ acc$$\n                    `if `equal cc 44$\n                      `if `and `< `+ idx 1$ n$ `equal `char-code `string-ref s `+ idx 1$$$ 64$$\n                        `xa-std-tok-loop s `+ idx 2$ n `cons `cons 3 'unquote-splicing$ acc$$\n                        `xa-std-tok-loop s `+ idx 1$ n `cons `cons 3 'unquote$ acc$$$\n                      `if `equal cc 34$\n                        `xa-std-tok-str s `+ idx 1$ n acc$\n                        `if `equal cc 124$\n                          `xa-std-tok-bar s `+ idx 1$ n acc$\n                          `let ``end `xa-std-scan-atom s idx n$$$\n                            `let ``atm `substring s idx end$$$\n                              `xa-st", __th_47)
	__th_49 := alCons("d-tok-loop s end n `cons `cons 5 atm$ acc$$$$$$$$$$$$$$$$$\n\n`defun xa-std-tok-comment `s idx n acc$\n  `let ``endc `xa-std-skip-comment s idx n$$$ `xa-std-tok-loop s endc n acc$$$\n\n`defun xa-std-tok-str `s idx n acc$\n  `let ``res `xa-std-scan-str s idx n nil 34$$$\n    `let ``nidx `car res$$$\n      `let", __th_48)
	__th_50 := alCons(" ``sv `cdr res$$$ `if `null nidx$ `cons nil sv$ `xa-std-tok-loop s nidx n `cons `cons 4 sv$ acc$$$$$$$\n\n`defun xa-std-tok-bar `s idx n acc$\n  `let ``res `xa-std-scan-str s idx n nil 124$$$\n    `let ``nidx `car res$$$\n      `let ``sv `cdr res$$$ `if `null nidx$ `cons nil sv$ `xa-std-tok-loop s nidx n `cons `cons 7 sv$ acc$$$$$$$\n\n`defun xa-std-all-digits `s idx", __th_49)
	__th_51 := alCons(" n$\n  `if `>= idx n$\n    t\n    `let ``cc `char-code `string-ref s idx$$$$\n      `if `or `< cc 48$ `> cc 57$$ nil `xa-std-all-digits s `+ idx 1$ n$$$$$\n\n`defun xa-std-is-int-str `s$\n  `let ``n `string-length s$$$\n    `if `equal n 0$\n      nil\n      `let ``c0 `char-code `string-ref s 0$$$$\n        `if", __th_50)
	__th_52 := alCons(" `and `equal c0 45$ `> n 1$$\n          `xa-std-all-digits s 1 n$\n          `xa-std-all-digits s 0 n$$$$$$\n\n`defun xa-std-fl-exp-end `s i n$\n  `if `and `< i n$ `or `equal `char-code-at s i$ 101$ `equal `char-code-at s i$ 69$$$\n    `let ``j `if `and `< `+ i 1$ n$ `or `equal `char-code-at s `+ i 1$$ 45", __th_51)
	__th_53 := alCons("$ `equal `char-code-at s `+ i 1$$ 43$$$ `+ i 2$ `+ i 1$$$$\n      `let ``k `xa-std-f64-scan-digits s j n$$$ `if `equal k j$ -1 k$$$\n    i$$\n\n`defun xa-std-fl-lit-p `s$\n  `let ``n `string-length s$$$\n    `let ``c0 `if `> n 0$ `char-code-at s 0$ 0$$$\n      `let ``i1 `if `or `equal c0 45$ `equal c0 43$$", __th_52)
	__th_54 := alCons(" 1 0$$$\n        `let ``e1 `xa-std-f64-scan-digits s i1 n$$$\n          `if `equal e1 i1$\n            nil\n            `let ``dot `and `< e1 n$ `equal `char-code-at s e1$ 46$$$$\n              `let ``e2 `if dot `xa-std-f64-scan-digits s `+ e1 1$ n$ e1$$$\n                `if `and dot `equal e2 `+ e1 1$$$", __th_53)
	__th_55 := alCons("\n                  nil\n                  `let ``e3 `xa-std-fl-exp-end s e2 n$$$\n                    `and `equal e3 n$ `or dot `> e3 e2$$$$$$$$$$$$$\n\n`defun xa-std-parse-atom `s$\n  `let ``low `string-downcase s$$$\n    `if `equal low \"nil\"$\n      nil\n      `if `equal low \"t\"$\n        t\n        `if `xa", __th_54)
	__th_56 := alCons("-std-is-int-str s$ `string-to-number s$ `if `xa-std-fl-lit-p s$ `xa-std-f64-parse s$ `if `equal s \".\"$ `xa-std-dot-marker$ `string-to-symbol s$$$$$$$$\n\n`defun xa-std-wrap-quotes `val pfxs$\n  `if `null pfxs$ val `xa-std-wrap-quotes `list `car pfxs$ val$ `cdr pfxs$$$$\n\n`defun xa-std-dot-marker `$ `f64/ `f64 0$ `f64 0$$$", __th_55)
	__th_57 := alCons("\n\n`defun xa-std-dot-p `x$ `if `f64p x$ `not `f64= x x$$ nil$$\n\n`defun xa-std-undot `x$ `if `xa-std-dot-p x$ '. x$$\n\n`defun xa-std-fix-dots `ritems acc$\n  `if `null ritems$ acc `xa-std-fix-dots `cdr ritems$ `cons `xa-std-undot `car ritems$$ acc$$$$\n\n`defun xa-std-build-list-rev `ritems acc$\n  `if `nu", __th_56)
	__th_58 := alCons("ll ritems$ acc `xa-std-build-list-rev `cdr ritems$ `cons `xa-std-undot `car ritems$$ acc$$$$\n\n`defun xa-std-dot-penult-p `ritems$\n  `and\n    `and `and `pairp ritems$ `pairp `cdr ritems$$$ `pairp `cdr `cdr ritems$$$$\n    `xa-std-dot-p `nth 1 ritems$$$$\n\n`defun xa-std-close-list `ritems$\n  `if `xa-std", __th_57)
	__th_59 := alCons("-dot-penult-p ritems$\n    `xa-std-build-list-rev `cdr `cdr ritems$$ `xa-std-undot `car ritems$$$\n    `xa-std-fix-dots ritems nil$$$\n\n`defun xa-std-close-vec `ritems$\n  `if `xa-std-dot-penult-p ritems$\n    `cons nil \"Dotted pair syntax not allowed inside vector literal\"$\n    `cons t `apply vec `xa-std-fix-dots ", __th_58)
	__th_60 := alCons("ritems nil$$$$$\n\n`defun xa-std-close-frame `fkind ritems$\n  `if `equal fkind 2$ `xa-std-close-vec ritems$ `cons t `xa-std-close-list ritems$$$$\n\n`defun xa-std-attach `val stk kstk qstk toks$\n  `let ``qc `car qstk$$$\n    `let ``w `xa-std-wrap-quotes `if `null qc$ val `xa-std-undot val$$ qc$$$\n      `let ``nstk ", __th_59)
	__th_61 := alCons("`cons `cons w `car stk$$ `cdr stk$$$$\n        `let ``nqstk `cons nil `cdr qstk$$$$ `xa-std-parse-loop toks nstk kstk nqstk$$$$$$\n\n`defun xa-std-parse-end `stk qstk$\n  `if `or `pairp `cdr stk$$ `not `null `car qstk$$$$\n    `vec 'err \"Unclosed '`' or '#`' or dangling quote\"$\n    `vec 'ok `xa-std-fix-dots `car st", __th_60)
	__th_62 := alCons("k$ nil$$$$\n\n`defun xa-std-parse-loop `toks stk kstk qstk$\n  `if `null toks$\n    `xa-std-parse-end stk qstk$\n    `let ``tok `car toks$$$\n      `let ``rem `cdr toks$$$\n        `let ``kind `car tok$$$\n          `let ``val `cdr tok$$$\n            `if `equal kind 3$\n              `xa-std-parse-loop rem st", __th_61)
	__th_63 := alCons("k kstk `cons `cons val `car qstk$$ `cdr qstk$$$\n              `if `equal kind 1$\n                `xa-std-parse-loop rem `cons nil stk$ `cons 1 kstk$ `cons nil qstk$$\n                `if `equal kind 6$\n                  `xa-std-parse-loop rem `cons nil stk$ `cons 2 kstk$ `cons nil qstk$$\n                  `if", __th_62)
	__th_64 := alCons(" `equal kind 2$\n                    `xa-std-parse-rparen rem stk kstk qstk$\n                    `if `equal kind 4$\n                      `xa-std-attach val stk kstk qstk rem$\n                      `if `equal kind 7$\n                        `xa-std-attach `sym val$ stk kstk qstk rem$\n                ", __th_63)
	return xaJoinRev(__th_64)
}

// Encoded stdlib part 2 (canonical map-keys sort, 32-way pvec, safe lookup/try-parse-lisp ops, JSON/bar escapers, and exact f64 parser fallback).
func xaStdPvecChunks() any {
	__th_1 := nil
	__th_2 := alCons("        `let ``atom `xa-std-parse-atom val$$$\n                          `xa-std-attach atom stk kstk qstk rem$$$$$$$$$$$$$$\n\n`defun xa-std-parse-rparen `rem stk kstk qstk$\n  `if `null `cdr stk$$\n    `vec 'err \"Unexpected '$'\"$\n    `if `not `null `car qstk$$$\n      `vec 'err \"Dangling quote before '$'\"$", __th_1)
	__th_3 := alCons("\n      `let ``closed `xa-std-close-frame `car kstk$ `car stk$$$$\n        `if `null `car closed$$\n          `vec 'err `cdr closed$$\n          `xa-std-attach `cdr closed$ `cdr stk$ `cdr kstk$ `cdr qstk$ rem$$$$$$\n\n`defun xa-std-parse-lisp-try `src$\n  `let ``n `string-length src$$$\n    `let ``start `if `and `>= n 2$ `and `equal `char-code `string-ref src 0$$ 35$ `equal `char-code `string-ref src 1$$ 33$$$ `let ``nl `xa-std-skip-comment src 2 n$$$ `if `< nl n$ `+ nl 1$ n$$ 0$$$\n      `let ``tres `xa-std-tok-loop src start n nil$$$\n        `if `null `car tres$$\n          `vec 'err `cdr tres$$\n          `xa-std-parse-loop `cdr tres$ `list nil$ `list 0$ `list nil$$$$$$$\n\n`defun xa-std-parse-lisp `src$\n  `let ``r `xa-std-parse-lisp-try src$$$\n    `if `eq `vec-ref r 0$ 'ok$\n      `vec-ref r 1$\n      `error `vec-ref r 1$$$$$\n\n\n`defun", __th_2)
	__th_4 := alCons(" xa-std-f64v-name-p `s$\n  `if `>= `len s$ 10$ `equal `substring s 0 10$ \"#<f64-vec:\"$ nil$$\n\n`defun xa-std-kr-tail `v$\n  `let ``s `format-sexp v$$$\n    `let ``c `char-code-at s 0$$$\n      `let ``n `len s$$$\n        `if `equal c 34$\n          8\n          `if `equal c 35$\n            `if `xa-std-f64v-name-p s$\n              11\n              `if `and `>= n 10$ `equal `substring s 0 10$ \"#<f32-vec:\"$$\n                12\n                `if `and `>= n 10$ `equal `substring s 0 10$ \"#<i32-vec:\"$$\n                  13\n                  `if `and `>= n 9$ `equal `substring s 0 9$ \"#<u8-vec:\"$$\n                    14\n                    10$$$$\n            1$$$$$$\n\n`defun xa-std-kr `v$\n  `if `number", __th_3)
	__th_5 := alCons("p v$\n    0\n    `if `stringp v$\n      2\n      `if `symbolp v$\n        3\n        `if `null v$\n          4\n          `if `pairp v$\n            5\n            `if `vecp v$\n              6\n              `if `mapp v$ 7 `if `i64-vecp v$ 9 `xa-std-kr-tail v$$$$$$$$$$\n\n`defun xa-std-cmp-num `a b$ `if `< a b$ ", __th_4)
	__th_6 := alCons("-1 `if `> a b$ 1 0$$$\n\n`defun xa-std-cmp-f64 `a b$\n  `if `< a b$\n    -1\n    `if `> a b$\n      1\n      `if `= a b$\n        `if `f64= a `f64 0$$\n          `let ``ra `f64/ `f64 1$ a$$$\n            `let ``rb `f64/ `f64 1$ b$$$\n              `if `f64< ra rb$ -1 `if `f64> ra rb$ 1 0$$$$\n          0$\n        `if `= a a$ -1 `if `= b b$ 1 0$$$$$$\n\n`defun xa-std-cmp-str-loop `a b i n m$\n  `if `>= i n$\n    `if `>= i m$ 0 -1$\n    `if `>= i m$\n      1\n      `let ``x `char-code-at a i$$$\n        `let ``y `char-code-", __th_5)
	__th_7 := alCons("at b i$$$\n          `if `< x y$ -1 `if `> x y$ 1 `xa-std-cmp-str-loop a b `+ i 1$ n m$$$$$$$$\n\n`defun xa-std-cmp-str `a b$ `xa-std-cmp-str-loop a b 0 `len a$ `len b$$$\n\n`defun xa-std-pk-loop `r a b i n$\n  `if `>= i n$\n    0\n    `let ``va `if `equal r 9$ `i64-vec-ref a i$ `at a i$$$$\n      `let ``vb `if `equal r 9$ `i64-vec-ref b i$ `at b i$$$$\n        `let ``c `xa-std-cmp-num va vb$$$\n          `if `equal c 0$ `xa-std-pk-loop r a b `+ i 1$ n$ c$$$$$$\n\n`defun xa-std-pk-cmp `r a b$\n  `let ``la `if `equal r 9$ `i64-vec-len a$ `len a$$$$\n    `let ``lb `if `equal r 9$ `i64-vec-len b$ `len b$$$$\n      `if `< la lb$ -1 `if `> la lb$ 1 `xa-std-pk-loop r a b 0 la$$$$$$\n\n`defun xa-std-atom-cmp `r a b$\n  `if `equal r 0$\n    `xa-std-cmp-num a b$\n    `if `equal r", __th_6)
	__th_8 := alCons(" 1$\n      `xa-std-cmp-f64 a b$\n      `if `equal r 2$ `xa-std-cmp-str a b$ `if `equal r 3$ `xa-std-cmp-str `str a$ `str b$$ 0$$$$$\n\n`defun xa-std-push-elems `a b i acc$\n  `if `< i 0$\n    acc\n    `xa-std-push-elems a b `- i 1$ `cons `cons `vec-ref a i$ `vec-ref b i$$ acc$$$$\n\n`defun xa-std-map-vals `m", __th_7)
	__th_9 := alCons(" ks acc$\n  `if `null ks$ `reverse acc$ `xa-std-map-vals m `cdr ks$ `cons `get m `car ks$$ acc$$$$\n\n`defun xa-std-kcmp-vec `a b la lb rest$\n  `if `< la lb$ -1 `if `> la lb$ 1 `xa-std-kcmp-loop `xa-std-push-elems a b `- la 1$ rest$$$$$\n\n`defun xa-std-kcmp-map `a b rest$\n  `let ``la `len a$$$\n    `let ", __th_8)
	__th_10 := alCons("``lb `len b$$$\n      `if `< la lb$\n        -1\n        `if `> la lb$\n          1\n          `let ``ka `map-keys a$$$\n            `let ``kb `map-keys b$$$\n              `xa-std-kcmp-loop\n                `cons `cons ka kb$\n                      `cons `cons `xa-std-map-vals a ka nil$ `xa-std-map-vals b k", __th_9)
	__th_11 := alCons("b nil$$ rest$$$$$$$$$$\n\n`defun xa-std-fv-loop `r a b i n$\n  `if `>= i n$\n    0\n    `let ``va `if `equal r 11$ `f64-vec-ref a i$ `at a i$$$$\n      `let ``vb `if `equal r 11$ `f64-vec-ref b i$ `at b i$$$$\n        `let ``c `xa-std-cmp-f64 va vb$$$\n          `if `equal c 0$ `xa-std-fv-loop r a b `+ i 1$ n$ c$$$$$$\n\n`defun xa-std-fv-cmp `r a b$\n  `let ``la `if `equal r 11$ `f64-vec-len a$ `len a$$$$\n    `let ``lb `if `equal r 11$ `f64-vec-len b$ `len b$$$$\n      `if `< la lb$ -1 `if `> la lb$ 1 `xa-std-fv-loop r a b 0 la$$$$$$\n\n`defun xa-std-kcmp-raw `r a b rest$\n  `let ``c\n          `if `or `equal r 9$ `or `equal r 13$ `equal r 14$$$\n            `xa-std-pk-cmp r a b$\n            `if `or `equal r 11$ `equal r 12$$\n              `xa-std-fv-cmp r a b$\n              `xa-std-cmp-str `str a$ `str b$$$$$$\n    `if `equal c 0$ `xa-std-kcmp-loop rest$ c$$$\n\n`defun xa-std-kcmp-step `r a", __th_10)
	__th_12 := alCons(" b rest$\n  `if `equal r 5$\n    `xa-std-kcmp-loop `cons `cons `car a$ `car b$$ `cons `cons `cdr a$ `cdr b$$ rest$$$\n    `if `equal r 6$\n      `xa-std-kcmp-vec a b `vec-len a$ `vec-len b$ rest$\n      `if `equal r 7$ `xa-std-kcmp-map a b rest$ `xa-std-kcmp-raw r a b rest$$$$$\n\n`defun xa-std-kcmp-loop `", __th_11)
	__th_13 := alCons("stk$\n  `if `null stk$\n    0\n    `let ``pr `car stk$$$\n      `let ``a `car pr$$$\n        `let ``b `cdr pr$$$\n          `let ``ra `xa-std-kr a$$$\n            `let ``rb `xa-std-kr b$$$\n              `if `< ra rb$\n                -1\n                `if `> ra rb$\n                  1\n                  `if", __th_12)
	__th_14 := alCons(" `< ra 5$\n                    `let ``c `xa-std-atom-cmp ra a b$$$\n                      `if `equal c 0$ `xa-std-kcmp-loop `cdr stk$$ c$$\n                    `xa-std-kcmp-step ra a b `cdr stk$$$$$$$$$$$$\n\n;; Each key is classified once `decorated as `rank aux . key$, aux = the printed/raw bytes or th", __th_13)
	__th_15 := alCons("e number to compare$ so the\n;; merge sort never re-classifies or re-prints a key; only nested elements of compound keys go through xa-std-kr.\n`defun xa-std-deco `k$\n  `let ``r `xa-std-kr k$$$\n    `cons r `cons `if `equal r 3$ `str k$ `if `equal r 8$ `str k$ `if `equal r 10$ `str k$ k$$$ k$$$$\n\n`defu", __th_14)
	__th_16 := alCons("n xa-std-dcmp-aux `r x y$\n  `let ``a `car `cdr x$$$$\n    `let ``b `car `cdr y$$$$\n      `if `equal r 0$\n        `xa-std-cmp-num a b$\n        `if `equal r 2$\n          `xa-std-cmp-str a b$\n          `if `equal r 1$\n            `xa-std-cmp-f64 a b$\n            `if `equal r 4$\n              0\n         ", __th_15)
	__th_17 := alCons("     `if `equal r 3$\n                `xa-std-cmp-str a b$\n                `if `equal r 8$\n                  `xa-std-cmp-str a b$\n                  `if `equal r 10$\n                    `xa-std-cmp-str a b$\n                    `xa-std-kcmp-loop `list `cons `cdr `cdr x$$ `cdr `cdr y$$$$$$$$$$$$$$$\n\n`de", __th_16)
	__th_18 := alCons("fun xa-std-dcmp `x y$\n  `let ``rx `car x$$$\n    `let ``ry `car y$$$\n      `if `< rx ry$ -1 `if `> rx ry$ 1 `xa-std-dcmp-aux rx x y$$$$$$\n\n;; Bottom-up merge sort over runs. Runs alternate direction every pass: merging ascending runs while consing yields\n;; descending runs and vice versa, so no per-p", __th_17)
	__th_19 := alCons("ass reverse is needed `dir is 1 for ascending runs, -1 for descending$.\n`defun xa-std-ms-rev-onto `xs acc$\n  `if `null xs$ acc `xa-std-ms-rev-onto `cdr xs$ `cons `car xs$ acc$$$$\n\n`defun xa-std-ms-merge `a b acc dir$\n  `if `null a$\n    `xa-std-ms-rev-onto b acc$\n    `if `null b$\n      `xa-std-ms-rev", __th_18)
	__th_20 := alCons("-onto a acc$\n      `if `<= `* `xa-std-dcmp `car a$ `car b$$ dir$ 0$\n        `xa-std-ms-merge `cdr a$ b `cons `car a$ acc$ dir$\n        `xa-std-ms-merge a `cdr b$ `cons `car b$ acc$ dir$$$$$\n\n`defun xa-std-ms-pass `runs dir acc$\n  `if `null runs$\n    acc\n    `if `null `cdr runs$$\n      `cons `reverse", __th_19)
	__th_21 := alCons(" `car runs$$ acc$\n      `xa-std-ms-pass `cdr `cdr runs$$ dir `cons `xa-std-ms-merge `car runs$ `car `cdr runs$$ nil dir$ acc$$$$$\n\n`defun xa-std-undeco-rev `xs acc$\n  `if `null xs$ acc `xa-std-undeco-rev `cdr xs$ `cons `cdr `cdr `car xs$$$ acc$$$$\n\n`defun xa-std-ms-loop `runs dir$\n  `if `null `cdr r", __th_20)
	__th_22 := alCons("uns$$\n    `xa-std-undeco-rev `if `equal dir 1$ `reverse `car runs$$ `car runs$$ nil$\n    `xa-std-ms-loop `xa-std-ms-pass runs dir nil$ `- 0 dir$$$$\n\n`defun xa-std-ms-singles `ks acc$\n  `if `null ks$ acc `xa-std-ms-singles `cdr ks$ `cons `cons `xa-std-deco `car ks$$ nil$ acc$$$$\n\n`defun xa-std-sort-k", __th_21)
	__th_23 := alCons("eys `ks$\n  `if `null ks$ nil `if `null `cdr ks$$ ks `xa-std-ms-loop `xa-std-ms-singles ks nil$ 1$$$$\n\n\n`defun-local xa-pvec-empty-node `$\n  `vec nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil\n       nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil$$\n\n`defun-local xa-p", __th_22)
	__th_24 := alCons("vec-node1 `x$\n  `vec x nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil\n       nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil$$\n\n`defun-local xa-pvec-node2 `a b$\n  `vec a b nil nil nil nil nil nil nil nil nil nil nil nil nil nil\n       nil nil nil nil nil nil nil nil nil ", __th_23)
	__th_25 := alCons("nil nil nil nil nil nil nil$$\n\n`defun-local xa-pvec-tail-off `cnt$\n  `if `fx< cnt 32$ 0 `fxshl `fxshr `fx- cnt 1$ 5$ 5$$$\n\n`defun-local xa-pvec-new-path `lv node$\n  `if `fx<= lv 0$ node `xa-pvec-new-path `fx- lv 5$ `xa-pvec-node1 node$$$$\n\n`defun-local xa-pvec-unwind `path child$\n  `if `null path$ c", __th_24)
	__th_26 := alCons("hild `let ``top `car path$$$ `xa-pvec-unwind `cdr path$ `vec-set `car top$ `cdr top$ child$$$$$\n\n`defun-local xa-pvec-trie-ref `node lv idx$\n  `if `fx<= lv 0$\n    `vec-ref node `fxand idx 31$$\n    `xa-pvec-trie-ref `vec-ref node `fxand `fxshr idx lv$ 31$$ `fx- lv 5$ idx$$$\n\n`defun-local xa-pvec-trie", __th_25)
	__th_27 := alCons("-set `node lv idx val path$\n  `let ``sb `fxand `fxshr idx lv$ 31$$$\n    `if `fx<= lv 0$\n      `xa-pvec-unwind path `vec-set node sb val$$\n      `xa-pvec-trie-set `vec-ref node sb$ `fx- lv 5$ idx val `cons `cons node sb$ path$$$$$\n\n`defun-local xa-pvec-push-tail `lv node idx tail path$\n  `let ``sb `f", __th_26)
	__th_28 := alCons("xand `fxshr idx lv$ 31$$$\n    `if `fx= lv 5$\n      `xa-pvec-unwind path `if `null node$ `xa-pvec-node1 tail$ `vec-set node sb tail$$$\n      `let ``child `vec-ref node sb$$$\n        `if `null child$\n          `xa-pvec-unwind path `vec-set node sb `xa-pvec-new-path `fx- lv 5$ tail$$$\n          `xa-pve", __th_27)
	__th_29 := alCons("c-push-tail `fx- lv 5$ child idx tail `cons `cons node sb$ path$$$$$$$\n\n`defun pvec-empty `$\n  `vec '__pvec 0 5 nil `xa-pvec-empty-node$$$\n\n`defun pvecp `v$\n  `and `vecp v$ `and `fx= `vec-len v$ 5$ `eq `vec-ref v 0$ '__pvec$$$$\n\n`defun pvec-len `pv$\n  `if `pvecp pv$ `vec-ref pv 1$ `error \"pvec-len: ", __th_28)
	__th_30 := alCons("expected pvec\"$$$\n\n`defun pvec-ref `pv idx$\n  `if `null `pvecp pv$$\n    `error \"pvec-ref: expected pvec\"$\n    `let* ``cnt `vec-ref pv 1$$ `i `if `fx< idx 0$ `fx+ idx cnt$ idx$$$\n      `if `or `fx< i 0$ `fx>= i cnt$$\n        `error \"pvec-ref: index out of bounds\"$\n        `let ``toff `xa-pvec-tail-of", __th_29)
	__th_31 := alCons("f cnt$$$\n          `if `fx>= i toff$\n            `vec-ref `vec-ref pv 4$ `fxand i 31$$\n            `xa-pvec-trie-ref `vec-ref pv 3$ `vec-ref pv 2$ i$$$$$$$\n\n`defun pvec-set `pv idx val$\n  `if `null `pvecp pv$$\n    `error \"pvec-set: expected pvec\"$\n    `let* ``cnt `vec-ref pv 1$$ `i `if `fx< idx 0$ `", __th_30)
	__th_32 := alCons("fx+ idx cnt$ idx$$$\n      `if `or `fx< i 0$ `fx>= i cnt$$\n        `error \"pvec-set: index out of bounds\"$\n        `let ``toff `xa-pvec-tail-off cnt$$ `shift `vec-ref pv 2$$ `root `vec-ref pv 3$$ `tail `vec-ref pv 4$$$\n          `if `fx>= i toff$\n            `vec '__pvec cnt shift root `vec-set tail ", __th_31)
	__th_33 := alCons("`fxand i 31$ val$$\n            `vec '__pvec cnt shift `xa-pvec-trie-set root shift i val nil$ tail$$$$$$$\n\n`defun pvec-push `pv val$\n  `if `null `pvecp pv$$\n    `error \"pvec-push: expected pvec\"$\n    `let* ``cnt `vec-ref pv 1$$ `shift `vec-ref pv 2$$ `root `vec-ref pv 3$$ `tail `vec-ref pv 4$$ `toff", __th_32)
	__th_34 := alCons(" `xa-pvec-tail-off cnt$$ `tlen `fx- cnt toff$$$\n      `if `fx< tlen 32$\n        `vec '__pvec `fx+ cnt 1$ shift root `vec-set tail tlen val$$\n        `let ``ntail `xa-pvec-node1 val$$$\n          `if `fx> `fxshr cnt 5$ `fxshl 1 shift$$\n            `vec '__pvec `fx+ cnt 1$ `fx+ shift 5$ `xa-pvec-node2 ", __th_33)
	__th_35 := alCons("root `xa-pvec-new-path shift tail$$ ntail$\n            `vec '__pvec `fx+ cnt 1$ shift `xa-pvec-push-tail shift root `fx- cnt 32$ tail nil$ ntail$$$$$$$\n\n`defun map-get-or `m k default$\n  `if `null `mapp m$$\n    `error \"map-get-or: expected map\"$\n    `if `map-has m k$ `map-get m k$ default$$$\n\n`defun get-or `m k default$\n  `map-get-or m k default$$\n\n`defun vec-get-or `v i default$\n  `if `null `vecp v$$\n    `error \"vec-get-or: expected vec\"$\n    `if `null `numberp i$$\n      `error \"vec-get-or: expected integer index\"$\n      `let* ``n `vec-len v$$ `idx `if `< i 0$ `+ i n$ i$$$\n        `if `or `< idx 0$ `>= idx n$$\n          default\n          `vec-ref v idx$$$$$$\n\n`defun pvec-get-or `pv i default$\n  `if `null `pvecp pv$$\n    `error \"pvec-get-or: expected pvec\"$\n    `if `null `numberp i$$\n      `error \"pvec-get-or: expected integer index\"$\n      `let* ``n `pvec-len pv$$ `idx `if `< i 0$ `+ i n$ i$$$\n        `if `or `< idx 0$ `>= idx n$$\n          default\n          `pvec-ref pv idx$$$$$$\n\n`defun list-head-or `xs default$\n  `if `pairp xs$\n    `car xs$\n    `if `null xs$\n      default\n      `error \"list-head-or: expected list\"$$$$\n\n`defun try-parse-lisp `src$\n  `xa-std-parse-lisp-try src$$\n\n\n`defun-local xa-std-jx-hex `d$ `substring \"0123456789abcdef\" d `fx+ d 1$$$\n\n`defun-local xa-std-jx-u00 `c$ `string-append \"\\\\u00\" `string-append `", __th_34)
	__th_36 := alCons("xa-std-jx-hex `fxshr c 4$$ `xa-std-jx-hex `fxand c 15$$$$$\n\n`defun-local xa-std-jx-cont `s i n$\n  `if `fx< i n$ `let ``b `char-code-at s i$$$ `and `fx>= b 128$ `fx< b 192$$$ nil$$\n\n`defun-local xa-std-jx-in `s i n lo hi$\n  `if `fx< i n$ `let ``b `char-code-at s i$$$ `and `fx>= b lo$ `fx<= b hi$$$ ni", __th_35)
	__th_37 := alCons("l$$\n\n`defun-local xa-std-jx-seq4 `s i n c$\n  `and\n    `if `fx= c 240$\n      `xa-std-jx-in s `fx+ i 1$ n 144 191$\n      `if `fx= c 244$ `xa-std-jx-in s `fx+ i 1$ n 128 143$ `xa-std-jx-cont s `fx+ i 1$ n$$$\n    `and `xa-std-jx-cont s `fx+ i 2$ n$ `xa-std-jx-cont s `fx+ i 3$ n$$$$\n\n`defun-local xa-std-", __th_36)
	__th_38 := alCons("jx-seq3 `s i n c$\n  `if `fx= c 224$\n    `and `xa-std-jx-in s `fx+ i 1$ n 160 191$ `xa-std-jx-cont s `fx+ i 2$ n$$\n    `if `fx= c 237$\n      `and `xa-std-jx-in s `fx+ i 1$ n 128 159$ `xa-std-jx-cont s `fx+ i 2$ n$$\n      `and `xa-std-jx-cont s `fx+ i 1$ n$ `xa-std-jx-cont s `fx+ i 2$ n$$$$$\n\n`defun-l", __th_37)
	__th_39 := alCons("ocal xa-std-jx-seq `s i n c$\n  `if `and `fx>= c 194$ `fx<= c 223$$\n    `if `xa-std-jx-cont s `fx+ i 1$ n$ 2 0$\n    `if `and `fx>= c 224$ `fx<= c 239$$\n      `if `xa-std-jx-seq3 s i n c$ 3 0$\n      `if `and `fx>= c 240$ `fx<= c 244$$\n        `if `xa-std-jx-seq4 s i n c$ 4 0$\n        0$$$$\n\n`defun-loc", __th_38)
	__th_40 := alCons("al xa-std-jx-ascii `s i c$\n  `if `fx= c 34$\n    \"\\\\\\\"\"\n    `if `fx= c 92$\n      \"\\\\\\\\\"\n      `if `fx= c 10$\n        \"\\\\n\"\n        `if `fx= c 13$\n          \"\\\\r\"\n          `if `fx= c 9$ \"\\\\t\" `if `fx< c 32$ `xa-std-jx-u00 c$ `substring s i `fx+ i 1$$$$$$$$$\n\n`defun-local xa-std-jx-loop `s i n acc$\n  ", __th_39)
	__th_41 := alCons("`if `fx>= i n$\n    `xa-std-join-rev acc$\n    `let ``c `char-code-at s i$$$\n      `if `fx< c 128$\n        `xa-std-jx-loop s `fx+ i 1$ n `cons `xa-std-jx-ascii s i c$ acc$$\n        `let ``k `xa-std-jx-seq s i n c$$$\n          `if `fx> k 0$\n            `xa-std-jx-loop s `fx+ i k$ n `cons `substring s i", __th_40)
	__th_42 := alCons(" `fx+ i k$$ acc$$\n            `xa-std-jx-loop s `fx+ i 1$ n `cons `xa-std-jx-u00 c$ acc$$$$$$$$\n\n`defun-local xa-std-json-str `s$\n  `string-append \"\\\"\" `string-append `xa-std-jx-loop s 0 `string-length s$ nil$ \"\\\"\"$$$\n\n\n\n`defun xa-std-sym-bad-char `cc$\n  `or\n    `or\n      `or `or `equal cc 32$ `equa", __th_41)
	__th_43 := alCons("l cc 9$$ `or `equal cc 10$ `equal cc 13$$$\n      `or `or `equal cc 40$ `equal cc 41$$ `or `equal cc 59$ `equal cc 39$$$$\n    `or `or `equal cc 34$ `equal cc 96$$ `or `equal cc 44$ `or `equal cc 124$ `equal cc 92$$$$$$\n\n`defun xa-std-sym-scan `s i n$\n  `if `>= i n$\n    nil\n    `if `xa-std-sym-bad-cha", __th_42)
	__th_44 := alCons("r `char-code-at s i$$ t `xa-std-sym-scan s `+ i 1$ n$$$$\n\n`defun xa-std-sym-needs-bar `s$\n  `let ``n `string-length s$$$\n    `if `equal n 0$\n      t\n      `if `equal s \"nil\"$\n        t\n        `if `equal s \".\"$\n          t\n          `if `equal `char-code-at s 0$ 35$\n            t\n            `if `xa", __th_43)
	__th_45 := alCons("-std-is-int-str s$ t `if `xa-std-fl-lit-p s$ t `xa-std-sym-scan s 0 n$$$$$$$$$\n\n`defun xa-std-sym-bar-run `s i n$\n  `if `>= i n$\n    i\n    `let ``cc `char-code-at s i$$$\n      `if `or `equal cc 124$ `equal cc 92$$ i `xa-std-sym-bar-run s `+ i 1$ n$$$$$\n\n`defun xa-std-sym-bar-esc `s i n acc$\n  `let `", __th_44)
	__th_46 := alCons("`e `xa-std-sym-bar-run s i n$$$\n    `let ``acc2 `if `> e i$ `cons `substring s i e$ acc$ acc$$$\n      `if `>= e n$\n        `xa-std-join-rev `cons \"|\" acc2$$\n        `xa-std-sym-bar-esc s `+ e 1$ n `cons `if `equal `char-code-at s e$ 124$ \"\\\\|\" \"\\\\\\\\\"$ acc2$$$$$$\n\n`defun xa-std-sym-repr `s$\n  `if `xa", __th_45)
	__th_47 := alCons("-std-sym-needs-bar s$ `xa-std-sym-bar-esc s 0 `string-length s$ `list \"|\"$$ s$$\n\n`defun xa-std-pow `b n acc$\n  `if `<= n 0$\n    acc\n    `if `equal `mod n 2$ 1$\n      `xa-std-pow `* b b$ `/ n 2$ `* acc b$$\n      `xa-std-pow `* b b$ `/ n 2$ acc$$$$\n\n`defun xa-std-f-two64 `$ `f64* `f64 4294967296$ `f64", __th_46)
	__th_48 := alCons(" 4294967296$$$\n\n`defun xa-std-bitlen-lo `n acc$\n  `if `< n 1$ acc `xa-std-bitlen-lo `/ n 2$ `+ acc 1$$$$\n\n`defun xa-std-bitlen `n acc p64$\n  `if `>= n p64$ `xa-std-bitlen `/ n p64$ `+ acc 64$ p64$ `xa-std-bitlen-lo n acc$$$\n\n`defun xa-std-nd-scaled `num den k$\n  `if `>= k 0$\n    `cons `* num `xa-std", __th_47)
	__th_49 := alCons("-pow 2 k 1$$ den$\n    `cons num `* den `xa-std-pow 2 `- 0 k$ 1$$$$$\n\n`defun xa-std-f64-ldexp `x k$\n  `if `>= k 64$\n    `xa-std-f64-ldexp `f64/ x `xa-std-f-two64$$ `- k 64$$\n    `if `>= k 1$\n      `xa-std-f64-ldexp `f64/ x `f64 2$$ `- k 1$$\n      `if `<= k -64$\n        `xa-std-f64-ldexp `f64* x `xa-s", __th_48)
	__th_50 := alCons("td-f-two64$$ `+ k 64$$\n        `if `<= k -1$ `xa-std-f64-ldexp `f64* x `f64 2$$ `+ k 1$$ x$$$$$\n\n`defun xa-std-f64-build `q k neg$\n  `let ``x `if `> `- `xa-std-bitlen-lo q 0$ k$ 1024$ `f64 \"inf\"$ `xa-std-f64-ldexp `f64 q$ k$$$$\n    `if neg `f64* x `f64 -1$$ x$$$\n\n`defun xa-std-f64-round `num den k n", __th_49)
	__th_51 := alCons("eg$\n  `let ``nd `xa-std-nd-scaled num den k$$$\n    `let ``nn `car nd$$$\n      `let ``dd `cdr nd$$$\n        `let ``q `/ nn dd$$$\n          `let ``r2 `* `mod nn dd$ 2$$$\n            `xa-std-f64-build\n              `if `> r2 dd$ `+ q 1$ `if `< r2 dd$ q `if `equal `mod q 2$ 1$ `+ q 1$ q$$$\n             ", __th_50)
	__th_52 := alCons(" k\n              neg$$$$$$$\n\n`defun xa-std-f64-from-ratio `num den neg$\n  `let ``p64 `xa-std-pow 2 64 1$$$\n    `let ``k0 `- 52 `- `xa-std-bitlen num 0 p64$ `xa-std-bitlen den 0 p64$$$$$\n      `let ``nd `xa-std-nd-scaled num den k0$$$\n        `let ``k1 `if `< `/ `car nd$ `cdr nd$$ 4503599627370496$ `", __th_51)
	__th_53 := alCons("+ k0 1$ k0$$$\n          `xa-std-f64-round num den `if `> k1 1074$ 1074 k1$ neg$$$$$$\n\n`defun xa-std-f64-conv `d e l neg$\n  `if `>= `+ `- l 1$ e$ 309$\n    `if neg `f64 \"-inf\"$ `f64 \"inf\"$$\n    `if `<= `+ l e$ -326$\n      `if neg `f64* `f64 0$ `f64 -1$$ `f64 0$$\n      `if `>= e 0$\n        `xa-std-f64-", __th_52)
	__th_54 := alCons("from-ratio `* d `xa-std-pow 10 e 1$$ 1 neg$\n        `xa-std-f64-from-ratio d `xa-std-pow 10 `- 0 e$ 1$ neg$$$$$\n\n`defun xa-std-f64-skipws `s i n$\n  `if `>= i n$\n    i\n    `let ``c `char-code-at s i$$$\n      `if `or `or `equal c 32$ `equal c 9$$ `or `equal c 10$ `equal c 13$$$\n        `xa-std-f64-ski", __th_53)
	__th_55 := alCons("pws s `+ i 1$ n$\n        i$$$$\n\n`defun xa-std-f64-scan-digits `s i n$\n  `if `>= i n$\n    i\n    `let ``c `char-code-at s i$$$\n      `if `and `>= c 48$ `<= c 57$$ `xa-std-f64-scan-digits s `+ i 1$ n$ i$$$$\n\n`defun xa-std-f64-exp-val `s i n acc$\n  `if `>= i n$\n    acc\n    `let ``c `char-code-at s i$$$\n", __th_54)
	__th_56 := alCons("      `if `and `>= c 48$ `<= c 57$$\n        `xa-std-f64-exp-val s `+ i 1$ n `if `> acc 100000000000000$ acc `+ `* acc 10$ `- c 48$$$$\n        acc$$$$\n\n`defun xa-std-f64-exp `s i n$\n  `if `and `< i n$ `or `equal `char-code-at s i$ 101$ `equal `char-code-at s i$ 69$$$\n    `let ``c `if `< `+ i 1$ n$ `char-code", __th_55)
	__th_57 := alCons("-at s `+ i 1$$ 0$$$\n      `if `equal c 45$\n        `- 0 `xa-std-f64-exp-val s `+ i 2$ n 0$$\n        `if `equal c 43$\n          `xa-std-f64-exp-val s `+ i 2$ n 0$\n          `xa-std-f64-exp-val s `+ i 1$ n 0$$$$\n    0$$\n\n`defun xa-std-f64-lead0 `s i n$\n  `if `and `< i n$ `equal `char-code-at s i$ 48$$", __th_56)
	__th_58 := alCons(" `xa-std-f64-lead0 s `+ i 1$ n$ i$$\n\n`defun xa-std-f64-any-nz `s i n$\n  `if `>= i n$ nil `if `equal `char-code-at s i$ 48$ `xa-std-f64-any-nz s `+ i 1$ n$ t$$$\n\n`defun xa-std-f64-from-digits `all f ex neg$\n  `let ``nl `string-length all$$$\n    `let ``z `xa-std-f64-lead0 all 0 nl$$$\n      `if `>= z n", __th_57)
	__th_59 := alCons("l$\n        `if neg `f64* `f64 0$ `f64 -1$$ `f64 0$$\n        `let ``sig `- nl z$$$\n          `if `> sig 800$\n            `let ``d `int `string-append `substring all z `+ z 800$$ `if `xa-std-f64-any-nz all `+ z 800$ nl$ \"1\" \"0\"$$$$$\n              `xa-std-f64-conv d `+ `- ex f$ `- sig 801$$ 801 neg$$\n ", __th_58)
	__th_60 := alCons("           `xa-std-f64-conv `int `substring all z nl$$ `- ex f$ sig neg$$$$$$$\n\n`defun xa-std-f64-parse `s$\n  `let ``n `string-length s$$$\n    `let ``i0 `xa-std-f64-skipws s 0 n$$$\n      `let ``c0 `if `< i0 n$ `char-code-at s i0$ 0$$$\n        `let ``i1 `if `or `equal c0 45$ `equal c0 43$$ `+ i0 1$ i", __th_59)
	__th_61 := alCons("0$$$\n          `let ``e1 `xa-std-f64-scan-digits s i1 n$$$\n            `let ``dot `and `< e1 n$ `equal `char-code-at s e1$ 46$$$$\n              `let ``e2 `if dot `xa-std-f64-scan-digits s `+ e1 1$ n$ e1$$$\n                `let ``fs `if dot `substring s `+ e1 1$ e2$ \"\"$$$\n                  `xa-std-f6", __th_60)
	__th_62 := alCons("4-from-digits\n                    `string-append `substring s i1 e1$ fs$\n                    `string-length fs$\n                    `xa-std-f64-exp s e2 n$\n                    `and `equal c0 45$ `or `> e1 i1$ `> e2 `+ e1 1$$$$$$$$$$$$$$", __th_61)
	return xaJoinRev(__th_62)
}

// Concatenates both encoded stdlib halves and expands placeholder delimiters into full stdlib source text.
func xaStdEmbeddedText() any {
	raw := alCat(xaStdEmbeddedChunks(), xaStdPvecChunks())
	lp := xaStdLparen()
	rp := xaStdRparen()
	return xaStdExpandLoop(raw, 0, alLen(raw), lp, rp, nil)
}

// Parses the expanded embedded stdlib source into S-expressions for standalone ELF64/XAO linking.
func xaStdEmbeddedForms() any {
	return xaStdParseLisp(xaStdEmbeddedText())
}

