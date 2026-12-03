// [Alien pure view (rust) | 6 fns, 0 structs | 0 effectful]
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Searches in native code and treats absence as the end of the encoded text.
pub fn xa_std_find_special(raw: Val, needle: Val, idx: Val, lim: Val) -> Val {
    let hit = string_find(raw, needle, idx);
    if (hit < 0) {
        lim
    } else {
        hit
    }
}

/// Merges the two placeholder streams, keeping one pending hit per stream to scan each byte at most twice.
pub fn xa_std_expand_loop(raw: Val, idx: Val, lim: Val, lp: Val, rp: Val, left: Val, right: Val, acc: Val) -> Val {
    let open = (left < right);
    let pos = (if al_truthy(open) { left } else { right });
    let out = if (idx < pos) {
        cons((&raw[idx..pos] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)
    } else {
        acc
    };
    if (pos >= lim) {
        xa_std_join_rev(out)
    } else {
        let next = al_wrap((pos + 1));
        if al_truthy(open) {
            xa_std_expand_loop(raw, next, lim, lp, rp, xa_std_find_special(raw, "`", next, lim), right, cons(lp, out))
        } else {
            xa_std_expand_loop(raw, next, lim, lp, rp, left, xa_std_find_special(raw, "$", next, lim), cons(rp, out))
        }
    }
}

/// Encoded stdlib part 1 (sexp formatter, 88-column pretty-printer, lexer, and reader) chunked for balanced joining.
pub fn xa_std_embedded_chunks() -> Val {
    let __th_1 = None;
    let __th_2 = cons(
        "`defun xa-std-lparen `$ `string-ref \"`$\" 0$$\n\n`defun xa-std-rparen `$ `string-ref \"`$\" 1$$\n\n`defun xa-std-join-pass `xs acc$\n  `if `null xs$\n    `reverse acc$\n    `if `null `cdr xs$$\n      `reverse `cons `car xs$ acc$$\n      `let ``m `string-append `car xs$ `nth 1",
        __th_1
    );
    let __th_3 = cons(
        " xs$$$$\n        `xa-std-join-pass `cdr `cdr xs$$ `cons m acc$$$$$$\n\n`defun xa-std-join-chunks `xs$\n  `string-join xs \"\"$$\n\n`defun xa-std-join-rev `rxs$ `string-join `reverse rxs$ \"\"$$\n\n`defun xa-std-spaces-loop `n",
        __th_2
    );
    let __th_4 = cons(
        " acc$\n  `if `<= n 0$\n    `xa-std-join-rev acc$\n    `if `>= n 8$\n      `xa-std-spaces-loop `- n 8$ `cons \"        \" acc$$\n      `xa-std-spaces-loop `- n 1$ `cons \" \" acc$$$$$\n\n`defun xa-std-spaces `n$ `xa-std-spaces-loop n nil$$\n\n`defun xa-std-list-len-loop `xs acc$\n  `if `null xs$ acc `xa-std-list-l",
        __th_3
    );
    let __th_5 = cons(
        "en-loop `cdr xs$ `+ acc 1$$$$\n\n`defun xa-std-proper-list-p `v$\n  `if `null v$ t `if `pairp v$ `xa-std-proper-list-p `cdr v$$ nil$$$\n\n`defun xa-std-esc-char `cc ch$\n  `if `equal cc 92$\n    \"\\\\\\\\\"\n    `if `equal cc 34$\n      \"\\\\\\\"\"\n      `if `equal cc 10$ \"\\\\n\" `if `equal cc 9$ \"\\\\t\" `if `equal cc 13$",
        __th_4
    );
    let __th_6 = cons(
        " \"\\\\r\" ch$$$$$$\n\n`defun xa-std-esc-run `s idx lim$\n  `if `fx>= idx lim$\n    idx\n    `let ``cc `char-code-at s idx$$$\n      `if `or `fx= cc 92$ `fx= cc 34$ `fx= cc 10$ `fx= cc 9$ `fx= cc 13$$\n        idx\n        `xa-std-esc-run s `fx+ idx 1$ lim$$$$$\n\n`defun xa-std-esc-loop `s idx",
        __th_5
    );
    let __th_7 = cons(
        " lim acc$\n  `let* ``e `xa-std-esc-run s idx lim$$\n         `acc2 `if `fx> e idx$ `cons `sub s idx e$ acc$ acc$$$\n    `if `fx>= e lim$\n      `xa-std-join-rev `cons \"\\\"\" acc2$$\n      `xa-std-esc-loop s `fx+ e 1$ lim `cons `xa-std-esc-char `char-code-at s e$ nil$ acc2$$$$$\n\n`defun x",
        __th_6
    );
    let __th_8 = cons(
        "a-std-escape-str `s$ `xa-std-esc-loop s 0 `string-length s$ `list \"\\\"\"$$$\n\n`defun xa-std-is-quote-form `v$\n  `if `null `pairp v$$\n    nil\n    `let ``hd `car v$$$\n      `if `not `equal hd 'quote$$\n        nil\n        `let ``tl `cdr v$$$ `if `null `pairp tl$$ nil `null `cdr tl$$$$$",
        __th_7
    );
    let __th_9 = cons("$$$\n\n`defun", __th_8);
    let __th_10 = cons(
        " xa-std-collect-list `cur acc$\n  `if `pairp cur$ `xa-std-collect-list `cdr cur$ `cons `car cur$ acc$$ `cons acc cur$$$\n\n`defun xa-std-push-rev-elems `relems stk$\n  `if `null relems$\n    stk\n    `let ``itm `car relems$$\n          `nxt `cdr relems$$$\n      `if `null nxt$\n        `cons `cons 1 itm$ stk$\n        `xa-std-pu",
        __th_9
    );
    let __th_11 = cons(
        "sh-rev-elems nxt `cons `cons 2 itm$ stk$$$$$$\n\n`defun xa-std-fmt-pair `item stk out lp rp$\n  `if `xa-std-is-quote-form item$\n    `xa-std-fmt-loop `cons `cons 1 `nth 1 item$$ stk$ `cons \"'\" out$ lp rp$\n    `let ``col `xa-std-c",
        __th_10
    );
    let __th_12 = cons(
        "ollect-list item nil$$$\n      `let ``relems `car col$$$\n        `let ``tail `cdr col$$$\n          `let ``s1 `cons `cons 0 rp$ stk$$$\n            `let ``s2 `xa-std-fmt-pair-tail tail s1$$$\n              `let ``s3 `xa-std-push-rev-elems relems s2$$$\n                `xa-std-fmt-loop s3 `cons lp out$ lp",
        __th_11
    );
    let __th_13 = cons(
        " rp$$$$$$$$$\n\n`defun xa-std-fmt-pair-tail `tail stk$\n  `if `null tail$ stk `let ``s1 `cons `cons 1 tail$ stk$$$ `cons `cons 0 \" . \"$ s1$$$$\n\n`defun xa-std-fmt-loop `stk out lp rp$\n  `if `null stk$\n    `xa-std-join-rev out$\n    `let ``top `car stk$$$\n      `let ``rem `cdr stk$$$\n        `let ``tag `c",
        __th_12
    );
    let __th_14 = cons(
        "ar top$$$\n          `let ``item `cdr top$$$\n            `let ``out `if `fx= tag 2$ `cons \" \" out$ out$$$\n              `if `fx= tag 0$\n              `xa-std-fmt-loop rem `cons item out$ lp rp$\n              `if `null item$\n                `xa-std-fmt-loop rem `cons \"nil\" out$ lp rp$\n                `if `symbolp item$\n ",
        __th_13
    );
    let __th_15 = cons("                 `xa-std-fmt-loop rem `co", __th_14);
    let __th_16 = cons(
        "ns `xa-std-sym-repr `symbol-to-string item$$ out$ lp rp$\n                  `if `numberp item$\n                    `xa-std-fmt-loop rem `cons `number-to-string item$ out$ lp rp$\n                    `if `stringp item$\n                      `xa-std-fmt-loop rem `cons `xa-std-escape-str item$ out$ lp rp",
        __th_15
    );
    let __th_17 = cons(
        "$\n                      `if `pairp item$\n                        `xa-std-fmt-pair item rem out lp rp$\n                        `if `f64p item$\n                          `xa-std-fmt-loop rem `cons `f64->str item$ out$ lp rp$\n                          `if `slicep item$\n                            `xa-s",
        __th_16
    );
    let __th_18 = cons(
        "td-fmt-loop rem `cons `xa-std-escape-str `slice-to-string item$$ out$ lp rp$\n                            `xa-std-fmt-loop rem `cons `format-sexp item$ out$ lp rp$$$$$$$$$$$$$$$$\n\n`defun xa-std-format-sexp `val$\n  `let ``lp `xa-std-lparen$$$\n    `let ``rp `xa-std-rparen$$$\n      `let ``job `cons 1 val",
        __th_17
    );
    let __th_19 = cons(
        "$$$ `xa-std-fmt-loop `list job$ nil lp rp$$$$$\n\n`defun xa-std-push-pretty-rev `ritems ind sep stk$\n  `if `null ritems$\n    stk\n    `let ``itm `car ritems$$$\n      `let ``s1 `cons `list 1 itm ind$ stk$$$\n        `let ``s2 `cons `list 0 sep 0$ s1$$$\n          `xa-std-push-pretty-rev `cdr ritems$ ind s",
        __th_18
    );
    let __th_20 = cons(
        "ep s2$$$$$$\n\n`defun xa-std-fmt-defun-flat `xs acc$\n  `if `null xs$\n    `xa-std-join-rev acc$\n    `let ``s `xa-std-format-sexp `car xs$$$$\n      `let ``nxt `cdr xs$$$\n        `if `null nxt$\n          `xa-std-join-rev `cons s acc$$\n          `xa-std-fmt-defun-flat nxt `cons \" \" `cons s acc$$$$$$$$\n\n`d",
        __th_19
    );
    let __th_21 = cons(
        "efun xa-std-pr-defun `val ind stk out lp rp$\n  `let ``nm `xa-std-format-sexp `nth 1 val$$$$\n    `let ``ps `nth 2 val$$$\n      `let ``body `cdr `cdr `cdr val$$$$$\n        `let ``pstr `xa-std-pr-params ps lp rp$$$\n          `let ``hdr `string-append lp `string-append \"defun \" `string-append nm `string",
        __th_20
    );
    let __th_22 = cons(
        "-append \" \" pstr$$$$$$\n            `let ``bflat `xa-std-fmt-defun-flat body nil$$$\n              `let ``flat `string-append hdr `string-append \" \" `string-append bflat rp$$$$$\n                `let ``totlen `+ `string-length flat$ ind$$$\n                  `if `<= totlen 88$\n                    `xa-st",
        __th_21
    );
    let __th_23 = cons(
        "d-pr-loop stk `cons flat out$ lp rp$\n                    `let ``nind `+ ind 2$$$\n                      `let ``pad `string-append \"\\n\" `xa-std-spaces nind$$$$\n                        `let ``s1 `cons `list 0 rp 0$ stk$$$\n                          `let ``s2 `xa-std-push-pretty-rev `reverse body$ nind p",
        __th_22
    );
    let __th_24 = cons(
        "ad s1$$$\n                            `xa-std-pr-loop s2 `cons hdr out$ lp rp$$$$$$$$$$$$$$$\n\n`defun xa-std-pr-params `ps lp rp$\n  `if `null ps$ `string-append lp rp$ `xa-std-format-sexp ps$$$\n\n`defun xa-std-pr-let `val ind stk out lp rp$\n  `let ``bnds `nth 1 val$$$\n    `let ``body `cdr `cdr val$$$$\n",
        __th_23
    );
    let __th_25 = cons(
        "      `let ``bindind `+ ind 6$$$\n        `let ``bodyind `+ ind 2$$$\n          `let ``bpad `string-append \"\\n\" `xa-std-spaces bindind$$$$\n            `let ``pad `string-append \"\\n\" `xa-std-spaces bodyind$$$$\n              `let ``s1 `cons `list 0 rp 0$ stk$$$\n                `let ``s2 `xa-std-push-pre",
        __th_24
    );
    let __th_26 = cons(
        "tty-rev `reverse body$ bodyind pad s1$$$\n                  `let ``s3 `cons `list 0 rp 0$ s2$$$\n                    `let ``s4 `xa-std-push-pretty-rev `reverse `cdr bnds$$ bindind bpad s3$$$\n                      `let ``s5 `cons `list 1 `car bnds$ bindind$ s4$$$\n                        `let ``open `st",
        __th_25
    );
    let __th_27 = cons(
        "ring-append lp `string-append \"let \" lp$$$$\n                          `xa-std-pr-loop s5 `cons open out$ lp rp$$$$$$$$$$$$$$\n\n`defun xa-std-pr-if `val ind stk out lp rp$\n  `let ``tst `nth 1 val$$$\n    `let ``thn `nth 2 val$$$\n      `let ``r3 `cdr `cdr `cdr val$$$$$\n        `let ``pad `string-append ",
        __th_26
    );
    let __th_28 = cons(
        "\"\\n\" `xa-std-spaces `+ ind 2$$$$$\n          `let ``s1 `cons `list 0 rp 0$ stk$$$\n            `let ``s2 `xa-std-pr-if-alt r3 `+ ind 2$ pad s1$$$\n              `let ``s3 `cons `list 1 thn `+ ind 2$$ s2$$$\n                `let ``s4 `cons `list 0 pad 0$ s3$$$\n                  `let ``s5 `cons `list 1 ts",
        __th_27
    );
    let __th_29 = cons(
        "t `+ ind 4$$ s4$$$\n                    `let ``open `string-append lp \"if \"$$$\n                      `xa-std-pr-loop s5 `cons open out$ lp rp$$$$$$$$$$$$\n\n`defun xa-std-pr-if-alt `r3 ind pad stk$\n  `if `null r3$\n    stk\n    `let ``s1 `cons `list 1 `car r3$ ind$ stk$$$ `cons `list 0 pad 0$ s1$$$$\n\n`de",
        __th_28
    );
    let __th_30 = cons(
        "fun xa-std-pr-block `name items ind stk out lp rp$\n  `let ``nind `+ ind 2$$$\n    `let ``pad `string-append \"\\n\" `xa-std-spaces nind$$$$\n      `let ``s1 `cons `list 0 rp 0$ stk$$$\n        `let ``s2 `xa-std-push-pretty-rev `reverse items$ nind pad s1$$$\n          `let ``open `string-append lp name$$$\n",
        __th_29
    );
    let __th_31 = cons(
        "            `xa-std-pr-loop s2 `cons open out$ lp rp$$$$$$$\n\n`defun xa-std-pr-while `val ind stk out lp rp$\n  `let ``cond `nth 1 val$$$\n    `let ``body `cdr `cdr val$$$$\n      `let ``nind `+ ind 2$$$\n        `let ``pad `string-append \"\\n\" `xa-std-spaces nind$$$$\n          `let ``s1 `cons `list 0 rp ",
        __th_30
    );
    let __th_32 = cons(
        "0$ stk$$$\n            `let ``s2 `xa-std-push-pretty-rev `reverse body$ nind pad s1$$$\n              `let ``s3 `cons `list 1 cond `+ ind 7$$ s2$$$\n                `let ``open `string-append lp \"while \"$$$\n                  `xa-std-pr-loop s3 `cons open out$ lp rp$$$$$$$$$$\n\n`defun xa-std-pr-dispatch ",
        __th_31
    );
    let __th_33 = cons(
        "`val ind stk out lp rp$\n  `let ``hd `car val$$$\n    `let ``n `xa-std-list-len-loop val 0$$$\n      `if `and `equal hd 'defun$ `>= n 4$$\n        `xa-std-pr-defun val ind stk out lp rp$\n        `let ``flat `xa-std-format-sexp val$$$\n          `let ``totlen `+ `string-length flat$ ind$$$\n            `if",
        __th_32
    );
    let __th_34 = cons(
        " `<= totlen 88$\n              `xa-std-pr-loop stk `cons flat out$ lp rp$\n              `if `and `and `equal hd 'let$ `>= n 3$$ `pairp `nth 1 val$$$\n                `xa-std-pr-let val ind stk out lp rp$\n                `if `and `equal hd 'if$ `equal n 3$$\n                  `xa-std-pr-if val ind stk o",
        __th_33
    );
    let __th_35 = cons(
        "ut lp rp$\n                  `if `and `equal hd 'if$ `equal n 4$$\n                    `xa-std-pr-if val ind stk out lp rp$\n                    `if `and `equal hd 'list$ `>= n 4$$\n                      `xa-std-pr-block \"list\" `cdr val$ ind stk out lp rp$\n                      `if `and `equal hd 'catch",
        __th_34
    );
    let __th_36 = cons(
        "-return$ `>= n 2$$\n                        `xa-std-pr-block \"catch-return\" `cdr val$ ind stk out lp rp$\n                        `if `and `equal hd 'while$ `>= n 3$$\n                          `xa-std-pr-while val ind stk out lp rp$\n                          `if `and `equal hd 'progn$ `>= n 2$$\n      ",
        __th_35
    );
    let __th_37 = cons(
        "                      `xa-std-pr-block \"progn\" `cdr val$ ind stk out lp rp$\n                            `if `and `equal hd 'and$ `>= n 3$$\n                              `xa-std-pr-block \"and\" `cdr val$ ind stk out lp rp$\n                              `if `and `equal hd 'or$ `>= n 3$$\n               ",
        __th_36
    );
    let __th_38 = cons(
        "                 `xa-std-pr-block \"or\" `cdr val$ ind stk out lp rp$\n                                `xa-std-pr-loop stk `cons flat out$ lp rp$$$$$$$$$$$$$$$$$\n\n`defun xa-std-pr-loop `stk out lp rp$\n  `if `null stk$\n    `xa-std-join-rev out$\n    `let ``top `car stk$$$\n      `let ``rem `cdr stk$$$\n   ",
        __th_37
    );
    let __th_39 = cons(
        "     `let ``tag `car top$$$\n          `let ``val `nth 1 top$$$\n            `let ``ind `nth 2 top$$$\n              `if `equal tag 0$\n                `xa-std-pr-loop rem `cons val out$ lp rp$\n                `if `null `pairp val$$\n                  `xa-std-pr-loop rem `cons `xa-std-format-sexp val$ ou",
        __th_38
    );
    let __th_40 = cons(
        "t$ lp rp$\n                  `if `null `xa-std-proper-list-p val$$\n                    `xa-std-pr-loop rem `cons `xa-std-format-sexp val$ out$ lp rp$\n                    `xa-std-pr-dispatch val ind rem out lp rp$$$$$$$$$$$\n\n`defun xa-std-format-prog-loop `forms acc lp rp$\n  `if `null forms$\n    `xa-s",
        __th_39
    );
    let __th_41 = cons(
        "td-join-rev `cons \"\\n\" acc$$\n    `let ``job `list 1 `car forms$ 0$$$\n      `let ``fstr `xa-std-pr-loop `list job$ nil lp rp$$$\n        `let ``nxt `cdr forms$$$\n          `if `null nxt$\n            `xa-std-format-prog-loop nxt `cons fstr acc$ lp rp$\n            `xa-std-format-prog-loop nxt `cons \"\\n\\",
        __th_40
    );
    let __th_42 = cons(
        "n\" `cons fstr acc$$ lp rp$$$$$$$\n\n`defun xa-std-format-program `forms$\n  `if `null forms$\n    \"\"\n    `let ``lp `xa-std-lparen$$$\n      `let ``rp `xa-std-rparen$$$ `xa-std-format-prog-loop forms nil lp rp$$$$$\n\n`defun xa-std-is-ws `cc$\n  `or `or `or `equal cc 32$ `equal cc 9$$ `equal cc 10$$ `equal c",
        __th_41
    );
    let __th_43 = cons(
        "c 13$$$\n\n`defun xa-std-is-delim `cc$\n  `or `and `fx< cc 60$ `not `fx= `fxand `fxshr 576482214255011328 cc$ 1$ 0$$$\n    `fx= cc 96$$$\n\n`defun xa-std-skip-comment `s idx n$\n  `let ``end `string-find s \"\\n\" idx$$$ `if `fx< end 0$ n end$$$\n\n`defun xa-std-scan-atom `s idx n$ `bytes-scan-atom s idx$$\n\n`defun xa-std-unesc `ch",
        __th_42
    );
    let __th_44 = cons("$\n  `if `equal ch \"n\"$\n    \"\\n\"\n    `if `equ", __th_43);
    let __th_45 = cons(
        "al ch \"t\"$\n      \"\\t\"\n      `if `equal ch \"r\"$ \"\\r\" `if `equal ch \"\\\"\"$ \"\\\"\" `if `equal ch \"\\\\\"$ \"\\\\\" ch$$$$$$\n\n`defun xa-std-scan-run `s idx n term$\n  `if `fx>= idx n$\n    idx\n    `let ``cc `char-code-at s idx$$$\n      `if `or `fx= cc term$ `fx= cc 92$$ idx `xa-std-scan-run s `f",
        __th_44
    );
    let __th_46 = cons(
        "x+ idx 1$ n term$$$$$\n\n`defun xa-std-scan-str `s idx n acc term$\n  `let ``e `xa-std-scan-run s idx n term$$$\n    `let ``acc2 `if `> e idx$ `cons `substring s idx e$ acc$ acc$$$\n      `if `>= `+ e 1$ n$\n        `if `and `< e n$ `equal `char-code-at s e$ term$$\n          `cons `+ e",
        __th_45
    );
    let __th_47 = cons(" 1$ `xa-std-join-rev acc2$$\n          `cons nil ", __th_46);
    let __th_48 = cons(
        "`if `equal term 34$ \"Unterminated string literal\" \"Unterminated |symbol|\"$$$\n        `if `equal `char-code-at s e$ term$\n          `cons `+ e 1$ `xa-std-join-rev acc2$$\n          `xa-std-scan-str-esc s e n acc2 term$$$$$$\n\n`defun xa-std-scan-str-esc `s idx n acc term$\n  `let ``nxtch `string-ref",
        __th_47
    );
    let __th_49 = cons(
        " s `+ idx 1$$$$\n    `let ``rep `xa-std-unesc nxtch$$$ `xa-std-scan-str s `+ idx 2$ n `cons rep acc$ term$$$$\n\n`defun xa-std-unclosed-token `term$\n  `cons nil `if `fx= term 34$ \"Unterminated string literal\" \"Unterminated |symbol|\"$$$\n\n`defun xa-std-tok-loop `s idx n msg$\n  `if `fx>= idx n$\n    `vec 'err msg$\n    `let ``",
        __th_48
    );
    let __th_50 = cons(
        "cc `char-code-at s idx$$\n          `next `fx+ idx 1$$$\n      `cond\n        ``fx= cc 59$ `xa-std-tok-loop s `xa-std-skip-comment s next n$ n msg$$\n        ``or `fx= cc 34$ `fx= cc 124$$\n         `let ``tok `xa-std-read-delimited s next n cc$$$\n           `if `null `car tok$$ `vec 'err `cdr tok$$ `xa-std-tok-loop s `car ",
        __th_49
    );
    let __th_51 = cons(
        "tok$ n msg$$$$\n        ``and `fx= cc 44$ `fx< next n$ `fx= `char-code-at s next$ 64$$\n         `xa-std-tok-loop s `fx+ next 1$ n msg$$\n        ``xa-std-is-delim cc$ `xa-std-tok-loop s next n msg$$\n        `t `xa-std-tok-loop s `xa-std-scan-atom s next n$ n msg$$$$$$\n\n`defun xa-std-tok-comment `s idx n$\n  `let ``end `xa",
        __th_50
    );
    let __th_52 = cons(
        "-std-skip-comment s idx n$$$ `if `fx< end n$ `fx+ end 1$ n$$$\n\n`defun xa-std-read-delimited `s idx n term$\n  `let ``end `xa-std-scan-run s idx n term$$$\n    `cond\n      ``fx>= end n$ `xa-std-unclosed-token term$$\n      ``fx= `char-code-at s end$ term$ `cons `fx+ end 1$ `sub s idx end$$$\n      ``fx>= `fx+ end 1$ n$ `xa-",
        __th_51
    );
    let __th_53 = cons(
        "std-unclosed-token term$$\n      `t `xa-std-scan-str-esc s end n `if `fx> end idx$ `list `sub s idx end$$ nil$ term$$$$$\n\n`defun xa-std-tok-str `s idx n$ `xa-std-read-delimited s idx n 34$$\n\n`defun xa-std-tok-bar `s idx n$ `xa-std-read-delimited s idx n 124$$\n\n`defun xa-std-all-di",
        __th_52
    );
    let __th_54 = cons(
        "gits `s idx n$\n  `if `fx>= idx n$\n    t\n    `let ``cc `char-code-at s idx$$$\n      `if `or `fx< cc 48$ `fx> cc 57$$ nil `xa-std-all-digits s `fx+ idx 1$ n$$$$$\n\n`defun xa-std-is-int-str `s$\n  `let ``n `string-length s$$$\n    `if `equal n 0$\n      nil\n      `let ``c0 `char-code `s",
        __th_53
    );
    let __th_55 = cons("tring-ref s 0$$$$\n        `if", __th_54);
    let __th_56 = cons(
        " `and `equal c0 45$ `> n 1$$\n          `xa-std-all-digits s 1 n$\n          `xa-std-all-digits s 0 n$$$$$$\n\n`defun xa-std-fl-exp-end `s i n$\n  `if `and `< i n$ `or `equal `char-code-at s i$ 101$ `equal `char-code-at s i$ 69$$$\n    `let ``j `if `and `< `+ i 1$ n$ `or `equal `char-code-at s `+ i 1$$ 45",
        __th_55
    );
    let __th_57 = cons(
        "$ `equal `char-code-at s `+ i 1$$ 43$$$ `+ i 2$ `+ i 1$$$$\n      `let ``k `xa-std-f64-scan-digits s j n$$$ `if `equal k j$ -1 k$$$\n    i$$\n\n`defun xa-std-fl-lit-p `s$\n  `let ``n `string-length s$$$\n    `let ``c0 `if `> n 0$ `char-code-at s 0$ 0$$$\n      `let ``i1 `if `or `equal c0 45$ `equal c0 43$$",
        __th_56
    );
    let __th_58 = cons(
        " 1 0$$$\n        `let ``e1 `xa-std-f64-scan-digits s i1 n$$$\n          `if `equal e1 i1$\n            nil\n            `let ``dot `and `< e1 n$ `equal `char-code-at s e1$ 46$$$$\n              `let ``e2 `if dot `xa-std-f64-scan-digits s `+ e1 1$ n$ e1$$$\n                `if `and dot `equal e2 `+ e1 1$$$",
        __th_57
    );
    let __th_59 = cons(
        "\n                  nil\n                  `let ``e3 `xa-std-fl-exp-end s e2 n$$$\n                    `and `equal e3 n$ `or dot `> e3 e2$$$$$$$$$$$$$\n\n`defun xa-std-parse-atom `s idx end cc$\n  `let ``n `fx- end idx$$$\n    `cond\n      ``and `fx= n 1$ `fx= cc 46$$ `xa-std-dot-marker$$\n      ``and `fx= n 1$ `or `fx= cc 116$",
        __th_58
    );
    let __th_60 = cons(
        " `fx= cc 84$$$ t$\n      `t\n       `let ``text `sub s idx end$$$\n         `cond\n           ``and `or `fx= cc 45$ `fx= cc 43$ `and `fx>= cc 48$ `fx<= cc 57$$$$\n            `cond\n              ``xa-std-is-int-str text$ `int text$$\n              ``xa-std-fl-lit-p text$ `xa-std-f64-parse text$$\n              `t `sym text$$$",
        __th_59
    );
    let __th_61 = cons(
        "$\n           ``and `fx= n 3$ `or `fx= cc 110$ `fx= cc 78$$ `equal `string-downcase text$ \"nil\"$$ nil$\n           `t `sym text$$$$$$$$\n\n`defun xa-std-wrap-quotes `val pfxs$\n  `if `null pfxs$ val `xa-std-wrap-quotes `list `car pfxs$ val$ `cdr pfxs$$$$\n\n`defun xa-std-dot-marker `$ `f64/ `f64 0$ `f64 0$$$",
        __th_60
    );
    let __th_62 = cons(
        "\n\n`defun xa-std-dot-p `x$ `if `f64p x$ `not `f64= x x$$ nil$$\n\n`defun xa-std-undot `x$ `if `xa-std-dot-p x$ '. x$$\n\n`defun xa-std-fix-dots `ritems acc$\n  `if `null ritems$ acc `xa-std-fix-dots `cdr ritems$ `cons `xa-std-undot `car ritems$$ acc$$$$\n\n`defun xa-std-build-list-rev `ritems acc$\n  `if `nu",
        __th_61
    );
    let __th_63 = cons(
        "ll ritems$ acc `xa-std-build-list-rev `cdr ritems$ `cons `xa-std-undot `car ritems$$ acc$$$$\n\n`defun xa-std-dot-penult-p `ritems$\n  `and\n    `and `and `pairp ritems$ `pairp `cdr ritems$$$ `pairp `cdr `cdr ritems$$$$\n    `xa-std-dot-p `nth 1 ritems$$$$\n\n`defun xa-std-close-list `ritems$\n  `if `xa-std",
        __th_62
    );
    let __th_64 = cons(
        "-dot-penult-p ritems$\n    `xa-std-build-list-rev `cdr `cdr ritems$$ `xa-std-undot `car ritems$$$\n    `xa-std-fix-dots ritems nil$$$\n\n`defun xa-std-close-vec `items$ `apply vec `xa-std-fix-dots items nil$$$\n\n`defun xa-std-close-frame `kind items$\n  `if `fx= kind 2$ `xa-std-close-vec items$ `xa-std-close-list items$$$\n\n`",
        __th_63
    );
    let __th_65 = cons(
        "defun xa-std-attach `val s idx n items pfx kind parents$\n  `let ``v `if `null pfx$ val `xa-std-wrap-quotes `xa-std-undot val$ pfx$$$$\n    `xa-std-parse-loop s idx n `cons v items$ nil kind parents$$$\n\n`defun xa-std-parse-end `items pfx parents$\n  `if `or `not `null parents$$ `not `null pfx$$$\n    `vec 'err \"Unclosed '`",
        __th_64
    );
    let __th_66 = cons(
        "' or '#`' or dangling quote\"$\n    `vec 'ok `xa-std-fix-dots items nil$$$$\n\n`defun xa-std-parse-delimited `s idx n items pfx kind parents cc$\n  `let ``tok `if `fx= cc 124$ `xa-std-tok-bar s idx n$ `xa-std-tok-str s idx n$$$$\n    `if `null `car tok$$\n      `vec 'err `cdr tok$$\n      `xa-std-attach `if `fx= cc 124$ `sym `",
        __th_65
    );
    let __th_67 = cons(
        "cdr tok$$ `cdr tok$$ s `car tok$ n items pfx kind parents$$$$\n\n`defun xa-std-parse-loop `s idx n items pfx kind parents$\n  `let ``idx `bytes-skip-ws s idx$$$\n  `if `fx>= idx n$\n    `xa-std-parse-end items pfx parents$\n    `let ``cc `char-code-at s idx$$\n          `next `fx+ idx 1$$$\n      `cond\n        ``fx= cc 40$\n   ",
        __th_66
    );
    let __th_68 = cons(
        "      `xa-std-parse-loop s next n nil nil 1 `cons `cons `cons kind items$ pfx$ parents$$$\n        ``fx= cc 41$ `xa-std-parse-rparen s next n items pfx kind parents$$\n        ``fx= cc 59$ `xa-std-parse-loop s `xa-std-skip-comment s next n$ n items pfx kind parents$$\n        ``and `fx= cc 35$ `fx< next n$ `fx= `char-code",
        __th_67
    );
    let __th_69 = cons(
        "-at s next$ 40$$\n         `xa-std-parse-loop s `fx+ next 1$ n nil nil 2 `cons `cons `cons kind items$ pfx$ parents$$$\n        ``fx= cc 39$ `xa-std-parse-loop s next n items `cons 'quote pfx$ kind parents$$\n        ``fx= cc 96$ `xa-std-parse-loop s next n items `cons 'quasiquote pfx$ kind parents$$\n        ``fx= cc 44$\n",
        __th_68
    );
    let __th_70 = cons(
        "         `if `and `fx< next n$ `fx= `char-code-at s next$ 64$$\n           `xa-std-parse-loop s `fx+ next 1$ n items `cons 'unquote-splicing pfx$ kind parents$\n           `xa-std-parse-loop s next n items `cons 'unquote pfx$ kind parents$$$\n        ``or `fx= cc 34$ `fx= cc 124$$ `xa-std-parse-delimited s next n items pf",
        __th_69
    );
    let __th_71 = cons(
        "x kind parents cc$$\n        `t\n         `let* ``end `xa-std-scan-atom s next n$$\n                `val `xa-std-parse-atom s idx end cc$$\n                `v `if `null pfx$ val `xa-std-wrap-quotes `xa-std-undot val$ pfx$$$$\n           `xa-std-parse-loop s end n `cons v items$ nil kind parents$$$$$$$$\n\n`defun xa-std-parse-",
        __th_70
    );
    let __th_72 = cons(
        "rparen `s idx n items pfx kind parents$\n  `cond\n    ``null parents$ `xa-std-tok-loop s idx n \"Unexpected '$'\"$$\n    ``not `null pfx$$ `xa-std-tok-loop s idx n \"Dangling quote before '$'\"$$\n    ``and `fx= kind 2$ `xa-std-dot-penult-p items$$\n     `xa-std-tok-loop s idx n \"Dotted pair syntax not allowed inside vector lit",
        __th_71
    );
    let __th_73 = cons(
        "eral\"$$\n    `t\n     `let* ``val `xa-std-close-frame kind items$$\n            `parent `car parents$$\n            `head `car parent$$$\n       `xa-std-attach val s idx n `cdr head$ `cdr parent$ `car head$ `cdr parents$$$$$$\n\n`defun xa-std-parse-lisp-try `src$\n  `let* ``n `string-length src$$\n         `start `if `and `fx>=",
        __th_72
    );
    let __th_74 = cons(
        " n 2$ `string-eq-at src 0 \"#!\"$$ `xa-std-tok-comment src 2 n$ 0$$$\n    `xa-std-parse-loop src start n nil nil 0 nil$$$\n\n`defun xa-std-parse-lisp `src$\n  `let ``r `xa-std-parse-lisp-try src$$$\n    `if `eq `vec-ref r 0$ 'ok$\n      `vec-ref r 1$\n      `error `vec-ref r 1$$$$$",
        __th_73
    );
    let __th_75 = cons(
        "\n\n\n`defun-local xa-std-f64v-name-p `s$\n  `if `fx>= `string-length s$ 10$ `equal `substring s 0 10$ \"#<f64-vec:\"$ nil$$\n\n`defun-local xa-std-kr-tail `v$\n  `let* ``s `format-sexp v$$\n         `c `char-code-at s 0$$\n         `n `string-length s$$$\n    `if `fx= c 34$\n      8\n      `i",
        __th_74
    );
    xa_std_join_rev(__th_75)
}

/// Encoded stdlib part 2 (canonical map-key ordering, persistent vectors, and remaining helpers).
pub fn xa_std_pvec_chunks() -> Val {
    let __th_1 = None;
    let __th_2 = cons(
        "f `fx= c 35$\n        `if `xa-std-f64v-name-p s$\n          11\n          `if `and `fx>= n 10$ `equal `substring s 0 10$ \"#<f32-vec:\"$$\n            12\n            `if `and `fx>= n 10$ `equal `substring s 0 10$ \"#<i32-vec:\"$$\n              13\n              `if `and `fx>= n 9$ `equal ",
        __th_1
    );
    let __th_3 = cons(
        "`substring s 0 9$ \"#<u8-vec:\"$$\n                14\n                10$$$$\n        1$$$$\n\n`defun-local xa-std-kr `v$\n  `if `stringp v$\n    2\n    `if `numberp v$\n      0\n      `if `symbolp v$\n        3\n        `if `null v$\n          4\n          `if `pairp v$\n            5\n         ",
        __th_2
    );
    let __th_4 = cons(
        "   `if `vecp v$\n              6\n              `if `mapp v$ 7 `if `i64-vecp v$ 9 `xa-std-kr-tail v$$$$$$$$$$\n\n`defun-local xa-std-cmp-num `a b$ `if `< a b$ -1 `if `> a b$ 1 0$$$\n\n`defun-local xa-std-cmp-f64 `a b$\n  `if `< a b$\n    -1\n    `if `> a b$\n      1\n      `if `= a b$\n     ",
        __th_3
    );
    let __th_5 = cons(
        "   `if `f64= a `f64 0$$\n          `let ``ra `f64/ `f64 1$ a$$\n                `rb `f64/ `f64 1$ b$$$\n            `if `f64< ra rb$ -1 `if `f64> ra rb$ 1 0$$$\n          0$\n        `if `= a a$ -1 `if `= b b$ 1 0$$$$$$\n\n`defun-local xa-std-cmp-str-loop `a b i lim$\n  `if `fx>= i lim$\n",
        __th_4
    );
    let __th_6 = cons(
        "    0\n    `let ``d `fx- `char-code-at a i$ `char-code-at b i$$$$\n      `if `fx= d 0$\n        `xa-std-cmp-str-loop a b `fx+ i 1$ lim$\n        `if `fx< d 0$ -1 1$$$$$\n\n`defun-local xa-std-cmp-str-u32 `a b i lim$\n  `if `fx>= i lim$\n    0\n    `let* ``off `if `fx<= `fx+ i 4$ lim$ i `f",
        __th_5
    );
    let __th_7 = cons(
        "x- lim 4$$$\n           `wa `bytes-u32-at a off$$\n           `wb `bytes-u32-at b off$$$\n      `if `fx= wa wb$\n        `xa-std-cmp-str-u32 a b `fx+ off 4$ lim$\n        `let ``df `fxxor wa wb$$$\n          `if `not `fx= `fxand df 255$ 0$$\n            `if `fx< `fxand wa 255$ `fxand wb",
        __th_6
    );
    let __th_8 = cons(
        " 255$$ -1 1$\n            `if `not `fx= `fxand df 65535$ 0$$\n              `if `fx< `fxand wa 65535$ `fxand wb 65535$$ -1 1$\n              `if `not `fx= `fxand df 16777215$ 0$$\n                `if `fx< `fxand wa 16777215$ `fxand wb 16777215$$ -1 1$\n                `if `fx< wa wb$ ",
        __th_7
    );
    let __th_9 = cons(
        "-1 1$$$$$$$$$\n\n`defun-local xa-std-cmp-str `a b$\n  `if `eq a b$\n    0\n    `let ``na `string-length a$$\n          `nb `string-length b$$$\n      `if `fx> na 0$\n        `if `fx> nb 0$\n          `let ``d0 `fx- `char-code-at a 0$ `char-code-at b 0$$$$\n            `if `fx= d0 0$\n      ",
        __th_8
    );
    let __th_10 = cons(
        "        `let ``lim `if `fx< na nb$ na nb$$$\n                `if `fx>= lim 5$\n                  `let ``wa `bytes-u32-at a 1$$\n                        `wb `bytes-u32-at b 1$$$\n                    `if `fx= wa wb$\n                      `let ``c `xa-std-cmp-str-u32 a b 5 lim$$$\n      ",
        __th_9
    );
    let __th_11 = cons(
        "                  `if `fx= c 0$\n                          `if `fx< na nb$ -1 `if `fx> na nb$ 1 0$$\n                          c$$\n                      `let ``df `fxxor wa wb$$$\n                        `if `not `fx= `fxand df 255$ 0$$\n                          `if `fx< `fxand wa 2",
        __th_10
    );
    let __th_12 = cons(
        "55$ `fxand wb 255$$ -1 1$\n                          `if `not `fx= `fxand df 65535$ 0$$\n                            `if `fx< `fxand wa 65535$ `fxand wb 65535$$ -1 1$\n                            `if `not `fx= `fxand df 16777215$ 0$$\n                              `if `fx< `fxand wa ",
        __th_11
    );
    let __th_13 = cons(
        "16777215$ `fxand wb 16777215$$ -1 1$\n                              `if `fx< wa wb$ -1 1$$$$$$$\n                  `if `fx= lim 1$\n                    `if `fx< na nb$ -1 `if `fx> na nb$ 1 0$$\n                    `let ``d1 `fx- `char-code-at a 1$ `char-code-at b 1$$$$\n              ",
        __th_12
    );
    let __th_14 = cons(
        "        `if `fx= d1 0$\n                        `if `fx= lim 2$\n                          `if `fx< na nb$ -1 `if `fx> na nb$ 1 0$$\n                          `let ``d2 `fx- `char-code-at a 2$ `char-code-at b 2$$$$\n                            `if `fx= d2 0$\n                         ",
        __th_13
    );
    let __th_15 = cons(
        "     `if `fx= lim 3$\n                                `if `fx< na nb$ -1 `if `fx> na nb$ 1 0$$\n                                `let ``d3 `fx- `char-code-at a 3$ `char-code-at b 3$$$$\n                                  `if `fx= d3 0$\n                                    `if `fx< na n",
        __th_14
    );
    let __th_16 = cons(
        "b$ -1 `if `fx> na nb$ 1 0$$\n                                    `if `fx< d3 0$ -1 1$$$$\n                              `if `fx< d2 0$ -1 1$$$$\n                        `if `fx< d1 0$ -1 1$$$$$$\n              `if `fx< d0 0$ -1 1$$$\n          1$\n        `if `fx= nb 0$ 0 -1$$$$$\n\n`def",
        __th_15
    );
    let __th_17 = cons(
        "un-local xa-std-pk-loop `r a b i n$\n  `if `fx>= i n$\n    0\n    `let* ``va `if `fx= r 9$ `i64-vec-ref a i$ `at a i$$$\n           `vb `if `fx= r 9$ `i64-vec-ref b i$ `at b i$$$\n           `c `xa-std-cmp-num va vb$$$\n      `if `fx= c 0$ `xa-std-pk-loop r a b `fx+ i 1$ n$ c$$$$\n\n`def",
        __th_16
    );
    let __th_18 = cons(
        "un-local xa-std-pk-cmp `r a b$\n  `let* ``la `if `fx= r 9$ `i64-vec-len a$ `len a$$$\n         `lb `if `fx= r 9$ `i64-vec-len b$ `len b$$$$\n    `if `fx< la lb$ -1 `if `fx> la lb$ 1 `xa-std-pk-loop r a b 0 la$$$$$\n\n`defun-local xa-std-atom-cmp `r a b$\n  `if `fx= r 2$\n    `xa-std-cmp",
        __th_17
    );
    let __th_19 = cons(
        "-str a b$\n    `if `fx= r 0$\n      `xa-std-cmp-num a b$\n      `if `fx= r 3$\n        `xa-std-cmp-str `str a$ `str b$$\n        `if `fx= r 1$ `xa-std-cmp-f64 a b$ 0$$$$$\n\n`defun-local xa-std-push-elems `a b i acc$\n  `if `fx< i 0$\n    acc\n    `xa-std-push-elems a b `fx- i 1$ `cons `co",
        __th_18
    );
    let __th_20 = cons(
        "ns `vec-ref a i$ `vec-ref b i$$ acc$$$$\n\n`defun-local xa-std-map-vals `m ks acc$\n  `if `null ks$ `reverse acc$ `xa-std-map-vals m `cdr ks$ `cons `get m `car ks$$ acc$$$$\n\n`defun-local xa-std-kcmp-vec `a b la lb rest$\n  `if `fx< la lb$ -1 `if `fx> la lb$ 1 `xa-std-kcmp-loop `xa-st",
        __th_19
    );
    let __th_21 = cons(
        "d-push-elems a b `fx- la 1$ rest$$$$$\n\n`defun-local xa-std-kcmp-map `a b rest$\n  `let* ``la `len a$$\n         `lb `len b$$$\n    `if `fx< la lb$\n      -1\n      `if `fx> la lb$\n        1\n        `let* ``ka `map-keys a$$\n               `kb `map-keys b$$$\n          `xa-std-kcmp-loop\n",
        __th_20
    );
    let __th_22 = cons(
        "            `cons `cons ka kb$\n                  `cons `cons `xa-std-map-vals a ka nil$ `xa-std-map-vals b kb nil$$ rest$$$$$$$$\n\n`defun-local xa-std-fv-loop `r a b i n$\n  `if `fx>= i n$\n    0\n    `let* ``va `if `fx= r 11$ `f64-vec-ref a i$ `at a i$$$\n           `vb `if `fx= r 11",
        __th_21
    );
    let __th_23 = cons(
        "$ `f64-vec-ref b i$ `at b i$$$\n           `c `xa-std-cmp-f64 va vb$$$\n      `if `fx= c 0$ `xa-std-fv-loop r a b `fx+ i 1$ n$ c$$$$\n\n`defun-local xa-std-fv-cmp `r a b$\n  `let* ``la `if `fx= r 11$ `f64-vec-len a$ `len a$$$\n         `lb `if `fx= r 11$ `f64-vec-len b$ `len b$$$$\n    ",
        __th_22
    );
    let __th_24 = cons(
        "`if `fx< la lb$ -1 `if `fx> la lb$ 1 `xa-std-fv-loop r a b 0 la$$$$$\n\n`defun-local xa-std-kcmp-raw `r a b rest$\n  `let ``c `if `or `fx= r 9$ `or `fx= r 13$ `fx= r 14$$$\n             `xa-std-pk-cmp r a b$\n             `if `or `fx= r 11$ `fx= r 12$$\n               `xa-std-fv-cmp r ",
        __th_23
    );
    let __th_25 = cons(
        "a b$\n               `xa-std-cmp-str `str a$ `str b$$$$$$\n    `if `fx= c 0$ `xa-std-kcmp-loop rest$ c$$$\n\n`defun-local xa-std-kcmp-step `r a b rest$\n  `if `fx= r 5$\n    `xa-std-kcmp-loop `cons `cons `car a$ `car b$$ `cons `cons `cdr a$ `cdr b$$ rest$$$\n    `if `fx= r 6$\n      `xa-",
        __th_24
    );
    let __th_26 = cons(
        "std-kcmp-vec a b `vec-len a$ `vec-len b$ rest$\n      `if `fx= r 7$ `xa-std-kcmp-map a b rest$ `xa-std-kcmp-raw r a b rest$$$$$\n\n`defun-local xa-std-kcmp-loop `stk$\n  `if `null stk$\n    0\n    `let* ``pr `car stk$$\n           `a `car pr$$\n           `b `cdr pr$$$\n      `if `and `st",
        __th_25
    );
    let __th_27 = cons(
        "ringp a$ `stringp b$$\n        `let ``c `xa-std-cmp-str a b$$$\n          `if `fx= c 0$ `xa-std-kcmp-loop `cdr stk$$ c$$\n        `let ``ra `xa-std-kr a$$\n              `rb `xa-std-kr b$$$\n          `if `fx< ra rb$\n            -1\n            `if `fx> ra rb$\n              1\n         ",
        __th_26
    );
    let __th_28 = cons(
        "     `if `fx< ra 5$\n                `let ``c `xa-std-atom-cmp ra a b$$$\n                  `if `fx= c 0$ `xa-std-kcmp-loop `cdr stk$$ c$$\n                `xa-std-kcmp-step ra a b `cdr stk$$$$$$$$$$\n\n`defun-local xa-std-deco `k$\n  `let ``r `xa-std-kr k$$$\n    `cons r `cons `if `fx=",
        __th_27
    );
    let __th_29 = cons(
        " r 3$ `str k$ `if `fx= r 8$ `str k$ `if `fx= r 10$ `str k$ k$$$ k$$$$\n\n`defun-local xa-std-dcmp-aux `r x y$\n  `let* ``a `car `cdr x$$$\n         `b `car `cdr y$$$$\n    `if `fx= r 2$\n      `xa-std-cmp-str a b$\n      `if `fx= r 0$\n        `xa-std-cmp-num a b$\n        `if `fx= r 3$\n ",
        __th_28
    );
    let __th_30 = cons(
        "         `xa-std-cmp-str a b$\n          `if `fx= r 1$\n            `xa-std-cmp-f64 a b$\n            `if `fx= r 4$\n              0\n              `if `fx= r 8$\n                `xa-std-cmp-str a b$\n                `if `fx= r 10$\n                  `xa-std-cmp-str a b$\n                ",
        __th_29
    );
    let __th_31 = cons(
        "  `xa-std-kcmp-loop `list `cons `cdr `cdr x$$ `cdr `cdr y$$$$$$$$$$$$$$\n\n`defun-local xa-std-dcmp `x y$\n  `let* ``rx `car x$$\n         `ry `car y$$$\n    `if `fx< rx ry$ -1 `if `fx> rx ry$ 1 `xa-std-dcmp-aux rx x y$$$$$\n\n`defun-local xa-std-ms-rev-onto `xs acc$\n  `if `null xs$ acc",
        __th_30
    );
    let __th_32 = cons(
        " `xa-std-ms-rev-onto `cdr xs$ `cons `car xs$ acc$$$$\n\n`defun-local xa-std-ms-merge `a b acc dir$\n  `if `null a$\n    `xa-std-ms-rev-onto b acc$\n    `if `null b$\n      `xa-std-ms-rev-onto a acc$\n      `let ``c `xa-std-dcmp `car a$ `car b$$$$\n        `if `if `fx= dir 1$ `fx<= c 0$ `",
        __th_31
    );
    let __th_33 = cons(
        "fx>= c 0$$\n          `xa-std-ms-merge `cdr a$ b `cons `car a$ acc$ dir$\n          `xa-std-ms-merge a `cdr b$ `cons `car b$ acc$ dir$$$$$$\n\n`defun-local xa-std-ms-pass `runs dir acc$\n  `if `null runs$\n    acc\n    `if `null `cdr runs$$\n      `cons `reverse `car runs$$ acc$\n      `x",
        __th_32
    );
    let __th_34 = cons(
        "a-std-ms-pass `cdr `cdr runs$$ dir `cons `xa-std-ms-merge `car runs$ `car `cdr runs$$ nil dir$ acc$$$$$\n\n`defun-local xa-std-undeco-rev `xs acc$\n  `if `null xs$ acc `xa-std-undeco-rev `cdr xs$ `cons `cdr `cdr `car xs$$$ acc$$$$\n\n`defun-local xa-std-ms-loop `runs dir$\n  `if `null ",
        __th_33
    );
    let __th_35 = cons(
        "`cdr runs$$\n    `xa-std-undeco-rev `if `fx= dir 1$ `reverse `car runs$$ `car runs$$ nil$\n    `xa-std-ms-loop `xa-std-ms-pass runs dir nil$ `fx- 0 dir$$$$\n\n`defun-local xa-std-ms-singles `ks acc$\n  `if `null ks$ acc `xa-std-ms-singles `cdr ks$ `cons `cons `xa-std-deco `car ks$$ ni",
        __th_34
    );
    let __th_36 = cons(
        "l$ acc$$$$\n\n`defun-local xa-std-ms-pairs `ks acc$\n  `if `null ks$\n    `reverse acc$\n    `let* ``tail `cdr ks$$\n           `a `xa-std-deco `car ks$$$\n           `b `xa-std-deco `car tail$$$\n           `run `if `fx<= `xa-std-dcmp b a$ 0$ `list a b$ `list b a$$$$\n      `xa-std-ms-pa",
        __th_35
    );
    let __th_37 = cons(
        "irs `cdr tail$ `cons run acc$$$$$\n\n`defun-local xa-std-sort-decorated `ks$\n  `let ``runs `if `fx= `fxand `length ks$ 1$ 0$\n                `xa-std-ms-pairs ks nil$\n                `xa-std-ms-pairs `cdr ks$ `list `list `xa-std-deco `car ks$$$$$$$$\n    `xa-std-ms-loop runs -1$$$\n\n`",
        __th_36
    );
    let __th_38 = cons(
        "defun-local xa-std-all-str-p `xs$\n  `if `null xs$\n    t\n    `if `stringp `car xs$$ `xa-std-all-str-p `cdr xs$$ nil$$$\n\n`defun-local xa-std-sort2 `a b ks$\n  `if `and `stringp a$ `stringp b$$\n    `if `fx<= `xa-std-cmp-str a b$ 0$ ks `cons b `cons a nil$$$\n    `if `and ",
        __th_37
    );
    let __th_39 = cons(
        "`numberp a$ `numberp b$$\n      `if `<= a b$ ks `cons b `cons a nil$$$\n      `if `fx<= `xa-std-kcmp-loop `cons `cons a b$ nil$$ 0$ ks `cons b `cons a nil$$$$$$\n\n`defun-local xa-std-sort3-str `a b c ks$\n  `if `fx<= `xa-std-cmp-str a b$ 0$\n    `if `fx<= `xa-std-cmp-str b c$ 0$\n     ",
        __th_38
    );
    let __th_40 = cons(
        " ks\n      `if `fx<= `xa-std-cmp-str a c$ 0$\n        `cons a `cons c `cons b nil$$$\n        `cons c `cons a `cons b nil$$$$$\n    `if `fx<= `xa-std-cmp-str a c$ 0$\n      `cons b `cons a `cons c nil$$$\n      `if `fx<= `xa-std-cmp-str b c$ 0$\n        `cons b `cons c `cons a nil$$$\n  ",
        __th_39
    );
    let __th_41 = cons(
        "      `cons c `cons b `cons a nil$$$$$$$\n\n`defun-local xa-std-sort3-str-desc `a b c$\n  `if `fx<= `xa-std-cmp-str a b$ 0$\n    `if `fx<= `xa-std-cmp-str b c$ 0$\n      `cons c `cons b `cons a nil$$$\n      `if `fx<= `xa-std-cmp-str a c$ 0$\n        `cons b `cons c `cons a nil$$$\n     ",
        __th_40
    );
    let __th_42 = cons(
        "   `cons b `cons a `cons c nil$$$$$\n    `if `fx<= `xa-std-cmp-str a c$ 0$\n      `cons c `cons a `cons b nil$$$\n      `if `fx<= `xa-std-cmp-str b c$ 0$\n        `cons a `cons c `cons b nil$$$\n        `cons a `cons b `cons c nil$$$$$$$\n\n`defun-local xa-std-sort4-str `a b c d$\n  `let",
        __th_41
    );
    let __th_43 = cons(
        "* ``ab `fx<= `xa-std-cmp-str a b$ 0$$\n         `lo1 `if ab a b$$\n         `hi1 `if ab b a$$\n         `cd `fx<= `xa-std-cmp-str c d$ 0$$\n         `lo2 `if cd c d$$\n         `hi2 `if cd d c$$$\n    `if `fx<= `xa-std-cmp-str lo1 lo2$ 0$\n      `if `fx<= `xa-std-cmp-str hi1 lo2$ 0$\n   ",
        __th_42
    );
    let __th_44 = cons(
        "     `cons lo1 `cons hi1 `cons lo2 `cons hi2 nil$$$$\n        `if `fx<= `xa-std-cmp-str hi1 hi2$ 0$\n          `cons lo1 `cons lo2 `cons hi1 `cons hi2 nil$$$$\n          `cons lo1 `cons lo2 `cons hi2 `cons hi1 nil$$$$$$\n      `if `fx<= `xa-std-cmp-str hi2 lo1$ 0$\n        `cons lo2 `",
        __th_43
    );
    let __th_45 = cons(
        "cons hi2 `cons lo1 `cons hi1 nil$$$$\n        `if `fx<= `xa-std-cmp-str hi2 hi1$ 0$\n          `cons lo2 `cons lo1 `cons hi2 `cons hi1 nil$$$$\n          `cons lo2 `cons lo1 `cons hi1 `cons hi2 nil$$$$$$$$$\n\n`defun-local xa-std-sort4-str-desc `a b c d$\n  `let* ``ab `fx<= `xa-std-cmp",
        __th_44
    );
    let __th_46 = cons(
        "-str a b$ 0$$\n         `lo1 `if ab a b$$\n         `hi1 `if ab b a$$\n         `cd `fx<= `xa-std-cmp-str c d$ 0$$\n         `lo2 `if cd c d$$\n         `hi2 `if cd d c$$$\n    `if `fx<= `xa-std-cmp-str lo1 lo2$ 0$\n      `if `fx<= `xa-std-cmp-str hi1 lo2$ 0$\n        `cons hi2 `cons lo2",
        __th_45
    );
    let __th_47 = cons(
        " `cons hi1 `cons lo1 nil$$$$\n        `if `fx<= `xa-std-cmp-str hi1 hi2$ 0$\n          `cons hi2 `cons hi1 `cons lo2 `cons lo1 nil$$$$\n          `cons hi1 `cons hi2 `cons lo2 `cons lo1 nil$$$$$$\n      `if `fx<= `xa-std-cmp-str hi2 lo1$ 0$\n        `cons hi1 `cons lo1 `cons hi2 `cons",
        __th_46
    );
    let __th_48 = cons(
        " lo2 nil$$$$\n        `if `fx<= `xa-std-cmp-str hi2 hi1$ 0$\n          `cons hi1 `cons hi2 `cons lo1 `cons lo2 nil$$$$\n          `cons hi2 `cons hi1 `cons lo1 `cons lo2 nil$$$$$$$$$\n\n`defun-local xa-std-sms-merge-asc `a b acc$\n  `if `null a$\n    `xa-std-ms-rev-onto b acc$\n    `if `",
        __th_47
    );
    let __th_49 = cons(
        "null b$\n      `xa-std-ms-rev-onto a acc$\n      `if `fx<= `xa-std-cmp-str `car a$ `car b$$ 0$\n        `xa-std-sms-merge-asc `cdr a$ b `cons `car a$ acc$$\n        `xa-std-sms-merge-asc a `cdr b$ `cons `car b$ acc$$$$$$\n\n`defun-local xa-std-sms-merge-desc `a b acc$\n  `if `null a$\n  ",
        __th_48
    );
    let __th_50 = cons(
        "  `xa-std-ms-rev-onto b acc$\n    `if `null b$\n      `xa-std-ms-rev-onto a acc$\n      `if `fx>= `xa-std-cmp-str `car a$ `car b$$ 0$\n        `xa-std-sms-merge-desc `cdr a$ b `cons `car a$ acc$$\n        `xa-std-sms-merge-desc a `cdr b$ `cons `car b$ acc$$$$$$\n\n`defun-local xa-std-sm",
        __th_49
    );
    let __th_51 = cons(
        "s-pass-asc `runs acc$\n  `if `null runs$\n    acc\n    `if `null `cdr runs$$\n      `cons `reverse `car runs$$ acc$\n      `xa-std-sms-pass-asc `cdr `cdr runs$$ `cons `xa-std-sms-merge-asc `car runs$ `car `cdr runs$$ nil$ acc$$$$$\n\n`defun-local xa-std-sms-pass-desc `runs acc$\n  `if `n",
        __th_50
    );
    let __th_52 = cons(
        "ull runs$\n    acc\n    `if `null `cdr runs$$\n      `cons `reverse `car runs$$ acc$\n      `xa-std-sms-pass-desc `cdr `cdr runs$$ `cons `xa-std-sms-merge-desc `car runs$ `car `cdr runs$$ nil$ acc$$$$$\n\n`defun-local xa-std-sms-loop `runs asc$\n  `if `null `cdr runs$$\n    `if asc `car ",
        __th_51
    );
    let __th_53 = cons(
        "runs$ `reverse `car runs$$$\n    `if asc\n      `xa-std-sms-loop `xa-std-sms-pass-asc runs nil$ nil$\n      `xa-std-sms-loop `xa-std-sms-pass-desc runs nil$ t$$$$\n\n`defun-local xa-std-sms-runs4 `ks acc$\n  `if `null ks$\n    acc\n    `let ``a `car ks$$\n          `t1 `cdr ks$$$\n      `i",
        __th_52
    );
    let __th_54 = cons(
        "f `null t1$\n        `cons ks acc$\n        `let ``b `car t1$$\n              `t2 `cdr t1$$$\n          `if `null t2$\n            `cons `if `fx<= `xa-std-cmp-str a b$ 0$ ks `cons b `cons a nil$$$ acc$\n            `let ``c `car t2$$\n                  `t3 `cdr t2$$$\n              `if `",
        __th_53
    );
    let __th_55 = cons(
        "null t3$\n                `cons `xa-std-sort3-str a b c ks$ acc$\n                `xa-std-sms-runs4 `cdr t3$ `cons `xa-std-sort4-str a b c `car t3$$ acc$$$$$$$$$$\n\n`defun-local xa-std-sort-str-keys `a b c d r4$\n  `let ``e `car r4$$\n        `t5 `cdr r4$$$\n    `if `null t5$\n      `xa",
        __th_54
    );
    let __th_56 = cons(
        "-std-sms-merge-desc `xa-std-sort4-str-desc a b c d$ r4 nil$\n      `let ``f `car t5$$\n            `t6 `cdr t5$$$\n        `if `null t6$\n          `xa-std-sms-merge-desc\n            `xa-std-sort4-str-desc a b c d$\n            `if `fx>= `xa-std-cmp-str e f$ 0$ r4 `cons f `cons e nil$",
        __th_55
    );
    let __th_57 = cons(
        "$$\n            nil$\n          `let ``g `car t6$$\n                `t7 `cdr t6$$$\n            `if `null t7$\n              `xa-std-sms-merge-desc `xa-std-sort4-str-desc a b c d$ `xa-std-sort3-str-desc e f g$ nil$\n              `if `null `cdr t7$$\n                `xa-std-sms-merge-de",
        __th_56
    );
    let __th_58 = cons(
        "sc\n                  `xa-std-sort4-str-desc a b c d$\n                  `xa-std-sort4-str-desc e f g `car t7$$\n                  nil$\n                `xa-std-sms-loop `xa-std-sms-runs4 r4 `cons `xa-std-sort4-str a b c d$ nil$$ t$$$$$$$$$\n\n`defun xa-std-sort-keys `ks$\n  `if `null k",
        __th_57
    );
    let __th_59 = cons(
        "s$\n    nil\n    `let ``t1 `cdr ks$$$\n      `if `null t1$\n        ks\n        `let ``a `car ks$$\n              `b `car t1$$\n              `t2 `cdr t1$$$\n          `if `null t2$\n            `xa-std-sort2 a b ks$\n            `let ``c `car t2$$\n                  `t3 `cdr t2$$$\n        ",
        __th_58
    );
    let __th_60 = cons(
        "      `if `null t3$\n                `if `and `stringp a$ `stringp b$ `stringp c$$\n                  `xa-std-sort3-str a b c ks$\n                  `xa-std-sort-decorated ks$$\n                `let ``d `car t3$$\n                      `t4 `cdr t3$$$\n                  `cond\n          ",
        __th_59
    );
    let __th_61 = cons(
        "          ``null t4$\n                     `if `and `stringp a$ `stringp b$ `stringp c$ `stringp d$$\n                       `xa-std-sort4-str a b c d$\n                       `xa-std-sort-decorated ks$$$\n                    ``and `stringp a$\n                          `stringp b$\n  ",
        __th_60
    );
    let __th_62 = cons(
        "                        `stringp c$\n                          `stringp d$\n                          `xa-std-all-str-p t4$$\n                     `xa-std-sort-str-keys a b c d t4$$\n                    `t `xa-std-sort-decorated ks$$$$$$$$$$$$\n\n\n",
        __th_61
    );
    let __th_63 = cons(
        "`defun-local xa-pvec-empty-node `$\n  `vec nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil\n       nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil$$\n\n`defun-local xa-pvec-node1 `x$\n  `vec x nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil\n       nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil$$\n\n`defun-local xa-pvec-node2 `a b$\n  `vec a b ni",
        __th_62
    );
    let __th_64 = cons(
        "l nil nil nil nil nil nil nil nil nil nil nil nil nil\n       nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil nil$$\n\n`defun-local xa-pvec-tail-off `cnt$\n  `if `fx< cnt 32$ 0 `fxshl `fxshr `fx- cnt 1$ 5$ 5$$$\n\n`defun-local xa-pvec-new-path `lv node$\n  `if `fx<= lv 0$ node `xa-pvec-new-path `fx- lv 5$ `xa-pvec-node1 node$$$$\n\n`defun-local xa-pvec-unwind `path child$\n  `if `null path$ chil",
        __th_63
    );
    let __th_65 = cons(
        "d `let ``top `car path$$$ `xa-pvec-unwind `cdr path$ `vec-set `car top$ `cdr top$ child$$$$$\n\n`defun-local xa-pvec-trie-ref `node lv idx$\n  `if `fx<= lv 0$\n    `vec-ref node `fxand idx 31$$\n    `xa-pvec-trie-ref `vec-ref node `fxand `fxshr idx lv$ 31$$ `fx- lv 5$ idx$$$\n\n`defun-local xa-pvec-trie-set `node lv idx val path$\n  `let ``sb `fxand `fxshr idx lv$ 31$$$\n    `if `fx<= lv 0$\n      `xa-pvec-",
        __th_64
    );
    let __th_66 = cons(
        "unwind path `vec-set node sb val$$\n      `xa-pvec-trie-set `vec-ref node sb$ `fx- lv 5$ idx val `cons `cons node sb$ path$$$$$\n\n`defun-local xa-pvec-push-tail `lv node idx tail path$\n  `let ``sb `fxand `fxshr idx lv$ 31$$$\n    `if `fx= lv 5$\n      `xa-pvec-unwind path `if `null node$ `xa-pvec-node1 tail$ `vec-set node sb tail$$$\n      `let ``child `vec-ref node sb$$$\n        `if `null child$\n     ",
        __th_65
    );
    let __th_67 = cons(
        "     `xa-pvec-unwind path `vec-set node sb `xa-pvec-new-path `fx- lv 5$ tail$$$\n          `xa-pvec-push-tail `fx- lv 5$ child idx tail `cons `cons node sb$ path$$$$$$$\n\n`defun xa-pvec-ok-p `v$\n  `if `vecp v$\n    `if `fx= `vec-len v$ 5$\n      `if `eq `vec-ref v 0$ '__pvec$\n        `let* ``cnt `vec-ref v 1$$ `shift `vec-ref v 2$$ `root `vec-ref v 3$$ `tail `vec-ref v 4$$$\n          `if `numberp cnt$",
        __th_66
    );
    let __th_68 = cons(
        "\n            `if `numberp shift$\n              `if `>= cnt 0$\n                `if `<= cnt 1152921504606846975$\n                  `if `>= shift 5$\n                    `if `<= shift 60$\n                      `if `if `fx= shift 60$ t `fx= `fxand `fxshr 37191016277640224 shift$ 1$ 1$$\n                        `if `vecp tail$\n                          `if `fx= `vec-len tail$ 32$\n                        ",
        __th_67
    );
    let __th_69 = cons(
        "    `if `null root$ t `if `vecp root$ `fx= `vec-len root$ 32$ nil$$\n                            nil$\n                          nil$\n                        nil$\n                      nil$\n                    nil$\n                  nil$\n                nil$\n              nil$\n            nil$$\n        nil$\n      nil$\n    nil$$\n\n`defun xa-pvec-len `pv$\n  `if `xa-pvec-ok-p pv$ `vec-ref pv 1$ `error \"",
        __th_68
    );
    let __th_70 = cons(
        "pvec-len: expected pvec\"$$$\n\n`defun xa-pvec-ref `pv idx$\n  `if `null `xa-pvec-ok-p pv$$\n    `error \"pvec-ref: expected pvec\"$\n    `let* ``cnt `vec-ref pv 1$$ `i `if `fx< idx 0$ `fx+ idx cnt$ idx$$$\n      `if `or `fx< i 0$ `fx>= i cnt$$\n        `error \"pvec-ref: index out of bounds\"$\n        `let ``toff `xa-pvec-tail-off cnt$$$\n          `if `fx>= i toff$\n            `vec-ref `vec-ref pv 4$ `fxand ",
        __th_69
    );
    let __th_71 = cons(
        "i 31$$\n            `xa-pvec-trie-ref `vec-ref pv 3$ `vec-ref pv 2$ i$$$$$$$\n\n`defun pvec-empty `$\n  `vec '__pvec 0 5 nil `xa-pvec-empty-node$$$\n\n`defun pvecp `v$\n  `xa-pvec-ok-p v$$\n\n`defun pvec-len `pv$\n  `if `xa-pvec-ok-p pv$ `vec-ref pv 1$ `error \"pvec-len: expected pvec\"$$$\n\n`defun pvec-ref `pv idx$\n  `if `null `xa-pvec-ok-p pv$$\n    `error \"pvec-ref: expected pvec\"$\n    `let* ``cnt `vec-ref p",
        __th_70
    );
    let __th_72 = cons(
        "v 1$$ `i `if `fx< idx 0$ `fx+ idx cnt$ idx$$$\n      `if `or `fx< i 0$ `fx>= i cnt$$\n        `error \"pvec-ref: index out of bounds\"$\n        `let ``toff `xa-pvec-tail-off cnt$$$\n          `if `fx>= i toff$\n            `vec-ref `vec-ref pv 4$ `fxand i 31$$\n            `xa-pvec-trie-ref `vec-ref pv 3$ `vec-ref pv 2$ i$$$$$$$\n\n`defun pvec-set `pv idx val$\n  `if `null `xa-pvec-ok-p pv$$\n    `error \"pve",
        __th_71
    );
    let __th_73 = cons(
        "c-set: expected pvec\"$\n    `let* ``cnt `vec-ref pv 1$$ `i `if `fx< idx 0$ `fx+ idx cnt$ idx$$$\n      `if `or `fx< i 0$ `fx>= i cnt$$\n        `error \"pvec-set: index out of bounds\"$\n        `let ``toff `xa-pvec-tail-off cnt$$ `shift `vec-ref pv 2$$ `root `vec-ref pv 3$$ `tail `vec-ref pv 4$$$\n          `if `fx>= i toff$\n            `vec '__pvec cnt shift root `vec-set tail `fxand i 31$ val$$\n      ",
        __th_72
    );
    let __th_74 = cons(
        "      `vec '__pvec cnt shift `xa-pvec-trie-set root shift i val nil$ tail$$$$$$$\n\n`defun pvec-push `pv val$\n  `if `null `xa-pvec-ok-p pv$$\n    `error \"pvec-push: expected pvec\"$\n    `let* ``cnt `vec-ref pv 1$$ `shift `vec-ref pv 2$$ `root `vec-ref pv 3$$ `tail `vec-ref pv 4$$ `toff `xa-pvec-tail-off cnt$$ `tlen `fx- cnt toff$$$\n      `if `fx>= cnt 1152921504606846975$\n        `error \"pvec-push: pv",
        __th_73
    );
    let __th_75 = cons(
        "ec is full\"$\n        `if `fx< tlen 32$\n          `vec '__pvec `fx+ cnt 1$ shift root `vec-set tail tlen val$$\n          `let ``ntail `xa-pvec-node1 val$$$\n            `if `and `fx< shift 60$ `fx> `fxshr cnt 5$ `fxshl 1 shift$$$\n              `vec '__pvec `fx+ cnt 1$ `fx+ shift 5$ `xa-pvec-node2 root `xa-pvec-new-path shift tail$$ ntail$\n              `vec '__pvec `fx+ cnt 1$ shift `xa-pvec-push-ta",
        __th_74
    );
    let __th_76 = cons(
        "il shift root `fx- cnt 32$ tail nil$ ntail$$$$$$$$\n\n`defun map-get-or `m k default$\n  `if `null `mapp m$$\n    `error \"map-get-or: expected map\"$\n    `if `map-has m k$ `map-get m k$ default$$$\n\n`defun get-or `m k default$\n  `if `null `mapp m$$\n    `error \"map-get-or: expected map\"$\n    `if `map-has m k$ `map-get m k$ default$$$\n\n`defun vec-get-or `v i default$\n  `if `null `vecp v$$\n    `error \"vec-",
        __th_75
    );
    let __th_77 = cons(
        "get-or: expected vec\"$\n    `if `null `numberp i$$\n      `error \"vec-get-or: expected integer index\"$\n      `let* ``n `vec-len v$$ `idx `if `< i 0$ `+ i n$ i$$$\n        `if `or `< idx 0$ `>= idx n$$\n          default\n          `vec-ref v idx$$$$$$\n\n`defun pvec-get-or `pv i default$\n  `if `null `xa-pvec-ok-p pv$$\n    `error \"pvec-get-or: expected pvec\"$\n    `if `null `numberp i$$\n      `error \"pvec-",
        __th_76
    );
    let __th_78 = cons(
        "get-or: expected integer index\"$\n      `let* ``n `vec-ref pv 1$$ `idx `if `< i 0$ `+ i n$ i$$$\n        `if `or `< idx 0$ `>= idx n$$\n          default\n          `xa-pvec-ref pv idx$$$$$$\n\n`defun list-head-or `xs default$\n  `if `pairp xs$\n    `car xs$\n    `if `null xs$\n      default\n      `error \"list-head-or: expected list\"$$$$\n\n`defun try-parse-lisp `src$\n  `xa-std-parse-lisp-try src$$\n\n\n`defun-l",
        __th_77
    );
    let __th_79 = cons(
        "ocal xa-std-jx-hex `d$ `substring \"0123456789abcdef\" d `fx+ d 1$$$\n\n`defun-local xa-std-jx-u00 `c$ `string-append \"\\\\u00\" `string-append `",
        __th_78
    );
    let __th_80 = cons(
        "xa-std-jx-hex `fxshr c 4$$ `xa-std-jx-hex `fxand c 15$$$$$\n\n`defun-local xa-std-jx-cont `s i n$\n  `if `fx< i n$ `let ``b `char-code-at s i$$$ `and `fx>= b 128$ `fx< b 192$$$ nil$$\n\n`defun-local xa-std-jx-in `s i n lo hi$\n  `if `fx< i n$ `let ``b `char-code-at s i$$$ `and `fx>= b lo$ `fx<= b hi$$$ ni",
        __th_79
    );
    let __th_81 = cons(
        "l$$\n\n`defun-local xa-std-jx-seq4 `s i n c$\n  `and\n    `if `fx= c 240$\n      `xa-std-jx-in s `fx+ i 1$ n 144 191$\n      `if `fx= c 244$ `xa-std-jx-in s `fx+ i 1$ n 128 143$ `xa-std-jx-cont s `fx+ i 1$ n$$$\n    `and `xa-std-jx-cont s `fx+ i 2$ n$ `xa-std-jx-cont s `fx+ i 3$ n$$$$\n\n`defun-local xa-std-",
        __th_80
    );
    let __th_82 = cons(
        "jx-seq3 `s i n c$\n  `if `fx= c 224$\n    `and `xa-std-jx-in s `fx+ i 1$ n 160 191$ `xa-std-jx-cont s `fx+ i 2$ n$$\n    `if `fx= c 237$\n      `and `xa-std-jx-in s `fx+ i 1$ n 128 159$ `xa-std-jx-cont s `fx+ i 2$ n$$\n      `and `xa-std-jx-cont s `fx+ i 1$ n$ `xa-std-jx-cont s `fx+ i 2$ n$$$$$\n\n`defun-l",
        __th_81
    );
    let __th_83 = cons(
        "ocal xa-std-jx-seq `s i n c$\n  `if `and `fx>= c 194$ `fx<= c 223$$\n    `if `xa-std-jx-cont s `fx+ i 1$ n$ 2 0$\n    `if `and `fx>= c 224$ `fx<= c 239$$\n      `if `xa-std-jx-seq3 s i n c$ 3 0$\n      `if `and `fx>= c 240$ `fx<= c 244$$\n        `if `xa-std-jx-seq4 s i n c$ 4 0$\n        0$$$$\n\n`defun-loc",
        __th_82
    );
    let __th_84 = cons(
        "al xa-std-jx-ascii `s i c$\n  `if `fx= c 34$\n    \"\\\\\\\"\"\n    `if `fx= c 92$\n      \"\\\\\\\\\"\n      `if `fx= c 10$\n        \"\\\\n\"\n        `if `fx= c 13$\n          \"\\\\r\"\n          `if `fx= c 9$ \"\\\\t\" `if `fx< c 32$ `xa-std-jx-u00 c$ `substring s i `fx+ i 1$$$$$$$$$\n\n`defun-local xa-std-jx-loop `s i n acc$\n  ",
        __th_83
    );
    let __th_85 = cons(
        "`if `fx>= i n$\n    `xa-std-join-rev acc$\n    `let ``c `char-code-at s i$$$\n      `if `fx< c 128$\n        `xa-std-jx-loop s `fx+ i 1$ n `cons `xa-std-jx-ascii s i c$ acc$$\n        `let ``k `xa-std-jx-seq s i n c$$$\n          `if `fx> k 0$\n            `xa-std-jx-loop s `fx+ i k$ n `cons `substring s i",
        __th_84
    );
    let __th_86 = cons(
        " `fx+ i k$$ acc$$\n            `xa-std-jx-loop s `fx+ i 1$ n `cons `xa-std-jx-u00 c$ acc$$$$$$$$\n\n`defun-local xa-std-json-str `s$\n  `string-append \"\\\"\" `string-append `xa-std-jx-loop s 0 `string-length s$ nil$ \"\\\"\"$$$\n\n\n\n`defun xa-std-sym-bad-char `cc$\n  `or `xa-std-is-delim cc$ `fx= cc 124$ `fx= cc 92$$$\n\n`defun xa-st",
        __th_85
    );
    let __th_87 = cons(
        "d-sym-scan `s i n$\n  `if `>= i n$\n    nil\n    `if `xa-std-sym-bad-char `char-code-at s i$$ t `xa-std-sym-scan s `+ i 1$ n$$$$\n\n`defun xa-std-sym-needs-bar `s$\n  `let* ``n `string-length s$$\n         `cc `if `fx= n 0$ 0 `char-code-at s 0$$$$\n    `or `fx= n 0$\n      `fx= cc 35$\n      `and `fx= cc 46$ `fx= n 1$$\n      `eq",
        __th_86
    );
    let __th_88 = cons(
        "ual s \"nil\"$\n      `and `or `fx= cc 45$ `fx= cc 43$ `and `fx>= cc 48$ `fx<= cc 57$$$\n        `or `xa-std-is-int-str s$ `xa-std-fl-lit-p s$$$\n      `xa-std-sym-scan s 0 n$$$$\n\n`defun xa-std-sym-bar-run `s i n$\n  `if `>= i n$\n    i\n    `let ``cc `char-code-at s i$$$\n      `if `or `equal cc 124$ `equal cc 92$$ i `xa-std-s",
        __th_87
    );
    let __th_89 = cons("ym-bar-run s `+ i 1$ n$$$$$\n\n`defun xa-std-sym-bar-esc `s i n acc$\n  `let `", __th_88);
    let __th_90 = cons(
        "`e `xa-std-sym-bar-run s i n$$$\n    `let ``acc2 `if `> e i$ `cons `substring s i e$ acc$ acc$$$\n      `if `>= e n$\n        `xa-std-join-rev `cons \"|\" acc2$$\n        `xa-std-sym-bar-esc s `+ e 1$ n `cons `if `equal `char-code-at s e$ 124$ \"\\\\|\" \"\\\\\\\\\"$ acc2$$$$$$\n\n`defun xa-std-sym-repr `s$\n  `if `xa",
        __th_89
    );
    let __th_91 = cons(
        "-std-sym-needs-bar s$ `xa-std-sym-bar-esc s 0 `string-length s$ `list \"|\"$$ s$$\n\n`defun xa-std-pow `b n acc$\n  `if `<= n 0$\n    acc\n    `if `equal `mod n 2$ 1$\n      `xa-std-pow `* b b$ `/ n 2$ `* acc b$$\n      `xa-std-pow `* b b$ `/ n 2$ acc$$$$\n\n`defun xa-std-f-two64 `$ `f64* `f64 4294967296$ `f64",
        __th_90
    );
    let __th_92 = cons(
        " 4294967296$$$\n\n`defun xa-std-bitlen-lo `n acc$\n  `if `< n 1$ acc `xa-std-bitlen-lo `/ n 2$ `+ acc 1$$$$\n\n`defun xa-std-bitlen `n acc p64$\n  `if `>= n p64$ `xa-std-bitlen `/ n p64$ `+ acc 64$ p64$ `xa-std-bitlen-lo n acc$$$\n\n`defun xa-std-nd-scaled `num den k$\n  `if `>= k 0$\n    `cons `* num `xa-std",
        __th_91
    );
    let __th_93 = cons(
        "-pow 2 k 1$$ den$\n    `cons num `* den `xa-std-pow 2 `- 0 k$ 1$$$$$\n\n`defun xa-std-f64-ldexp `x k$\n  `if `>= k 64$\n    `xa-std-f64-ldexp `f64/ x `xa-std-f-two64$$ `- k 64$$\n    `if `>= k 1$\n      `xa-std-f64-ldexp `f64/ x `f64 2$$ `- k 1$$\n      `if `<= k -64$\n        `xa-std-f64-ldexp `f64* x `xa-s",
        __th_92
    );
    let __th_94 = cons(
        "td-f-two64$$ `+ k 64$$\n        `if `<= k -1$ `xa-std-f64-ldexp `f64* x `f64 2$$ `+ k 1$$ x$$$$$\n\n`defun xa-std-f64-build `q k neg$\n  `let ``x `if `> `- `xa-std-bitlen-lo q 0$ k$ 1024$ `f64 \"inf\"$ `xa-std-f64-ldexp `f64 q$ k$$$$\n    `if neg `f64* x `f64 -1$$ x$$$\n\n`defun xa-std-f64-round `num den k n",
        __th_93
    );
    let __th_95 = cons(
        "eg$\n  `let ``nd `xa-std-nd-scaled num den k$$$\n    `let ``nn `car nd$$$\n      `let ``dd `cdr nd$$$\n        `let ``q `/ nn dd$$$\n          `let ``r2 `* `mod nn dd$ 2$$$\n            `xa-std-f64-build\n              `if `> r2 dd$ `+ q 1$ `if `< r2 dd$ q `if `equal `mod q 2$ 1$ `+ q 1$ q$$$\n             ",
        __th_94
    );
    let __th_96 = cons(
        " k\n              neg$$$$$$$\n\n`defun xa-std-f64-from-ratio `num den neg$\n  `let ``p64 `xa-std-pow 2 64 1$$$\n    `let ``k0 `- 52 `- `xa-std-bitlen num 0 p64$ `xa-std-bitlen den 0 p64$$$$$\n      `let ``nd `xa-std-nd-scaled num den k0$$$\n        `let ``k1 `if `< `/ `car nd$ `cdr nd$$ 4503599627370496$ `",
        __th_95
    );
    let __th_97 = cons(
        "+ k0 1$ k0$$$\n          `xa-std-f64-round num den `if `> k1 1074$ 1074 k1$ neg$$$$$$\n\n`defun xa-std-f64-conv `d e l neg$\n  `if `>= `+ `- l 1$ e$ 309$\n    `if neg `f64 \"-inf\"$ `f64 \"inf\"$$\n    `if `<= `+ l e$ -326$\n      `if neg `f64* `f64 0$ `f64 -1$$ `f64 0$$\n      `if `>= e 0$\n        `xa-std-f64-",
        __th_96
    );
    let __th_98 = cons(
        "from-ratio `* d `xa-std-pow 10 e 1$$ 1 neg$\n        `xa-std-f64-from-ratio d `xa-std-pow 10 `- 0 e$ 1$ neg$$$$$\n\n`defun xa-std-f64-skipws `s i n$\n  `if `>= i n$\n    i\n    `let ``c `char-code-at s i$$$\n      `if `or `or `equal c 32$ `equal c 9$$ `or `equal c 10$ `equal c 13$$$\n        `xa-std-f64-ski",
        __th_97
    );
    let __th_99 = cons(
        "pws s `+ i 1$ n$\n        i$$$$\n\n`defun xa-std-f64-scan-digits `s i n$\n  `if `>= i n$\n    i\n    `let ``c `char-code-at s i$$$\n      `if `and `>= c 48$ `<= c 57$$ `xa-std-f64-scan-digits s `+ i 1$ n$ i$$$$\n\n`defun xa-std-f64-exp-val `s i n acc$\n  `if `>= i n$\n    acc\n    `let ``c `char-code-at s i$$$\n",
        __th_98
    );
    let __th_100 = cons(
        "      `if `and `>= c 48$ `<= c 57$$\n        `xa-std-f64-exp-val s `+ i 1$ n `if `> acc 100000000000000$ acc `+ `* acc 10$ `- c 48$$$$\n        acc$$$$\n\n`defun xa-std-f64-exp `s i n$\n  `if `and `< i n$ `or `equal `char-code-at s i$ 101$ `equal `char-code-at s i$ 69$$$\n    `let ``c `if `< `+ i 1$ n$ `char-code",
        __th_99
    );
    let __th_101 = cons(
        "-at s `+ i 1$$ 0$$$\n      `if `equal c 45$\n        `- 0 `xa-std-f64-exp-val s `+ i 2$ n 0$$\n        `if `equal c 43$\n          `xa-std-f64-exp-val s `+ i 2$ n 0$\n          `xa-std-f64-exp-val s `+ i 1$ n 0$$$$\n    0$$\n\n`defun xa-std-f64-lead0 `s i n$\n  `if `and `< i n$ `equal `char-code-at s i$ 48$$",
        __th_100
    );
    let __th_102 = cons(
        " `xa-std-f64-lead0 s `+ i 1$ n$ i$$\n\n`defun xa-std-f64-any-nz `s i n$\n  `if `>= i n$ nil `if `equal `char-code-at s i$ 48$ `xa-std-f64-any-nz s `+ i 1$ n$ t$$$\n\n`defun xa-std-f64-from-digits `all f ex neg$\n  `let ``nl `string-length all$$$\n    `let ``z `xa-std-f64-lead0 all 0 nl$$$\n      `if `>= z n",
        __th_101
    );
    let __th_103 = cons(
        "l$\n        `if neg `f64* `f64 0$ `f64 -1$$ `f64 0$$\n        `let ``sig `- nl z$$$\n          `if `> sig 800$\n            `let ``d `int `string-append `substring all z `+ z 800$$ `if `xa-std-f64-any-nz all `+ z 800$ nl$ \"1\" \"0\"$$$$$\n              `xa-std-f64-conv d `+ `- ex f$ `- sig 801$$ 801 neg$$\n ",
        __th_102
    );
    let __th_104 = cons(
        "           `xa-std-f64-conv `int `substring all z nl$$ `- ex f$ sig neg$$$$$$$\n\n`defun xa-std-f64-parse `s$\n  `let ``n `string-length s$$$\n    `let ``i0 `xa-std-f64-skipws s 0 n$$$\n      `let ``c0 `if `< i0 n$ `char-code-at s i0$ 0$$$\n        `let ``i1 `if `or `equal c0 45$ `equal c0 43$$ `+ i0 1$ i",
        __th_103
    );
    let __th_105 = cons(
        "0$$$\n          `let ``e1 `xa-std-f64-scan-digits s i1 n$$$\n            `let ``dot `and `< e1 n$ `equal `char-code-at s e1$ 46$$$$\n              `let ``e2 `if dot `xa-std-f64-scan-digits s `+ e1 1$ n$ e1$$$\n                `let ``fs `if dot `substring s `+ e1 1$ e2$ \"\"$$$\n                  `xa-std-f6",
        __th_104
    );
    let __th_106 = cons(
        "4-from-digits\n                    `string-append `substring s i1 e1$ fs$\n                    `string-length fs$\n                    `xa-std-f64-exp s e2 n$\n                    `and `equal c0 45$ `or `> e1 i1$ `> e2 `+ e1 1$$$$$$$$$$$$$$",
        __th_105
    );
    xa_std_join_rev(__th_106)
}

/// Concatenates both encoded stdlib halves and expands placeholder delimiters into full stdlib source text.
pub fn xa_std_embedded_text() -> Val {
    let raw = concat(xa_std_embedded_chunks(), xa_std_pvec_chunks());
    let lp = xa_std_lparen();
    let rp = xa_std_rparen();
    let lim = raw.len();
    xa_std_expand_loop(raw, 0, lim, lp, rp, xa_std_find_special(raw, "`", 0, lim), xa_std_find_special(raw, "$", 0, lim), None)
}

/// Parses the expanded embedded stdlib source into S-expressions for standalone ELF64/XAO linking.
pub fn xa_std_embedded_forms() -> Val {
    xa_std_parse_lisp(xa_std_embedded_text())
}

