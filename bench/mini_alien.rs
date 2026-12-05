use std::cell::RefCell;
use std::collections::{HashMap, HashSet};
use std::env;
use std::ffi::{c_char, c_int, c_void, CString};
use std::fs;
use std::path::{Path, PathBuf};
use std::process::{self, Command};
use std::rc::Rc;
use std::sync::atomic::{AtomicUsize, Ordering};
use std::thread;

// ============================================================================
// 1. Symbol Interner & S-Expression AST
// ============================================================================

type SymId = u32;

const SYM_T: SymId = 0;
const SYM_QUOTE: SymId = 1;
const SYM_DOT: SymId = 2;
const SYM_DEFUN: SymId = 3;
const SYM_DEFUN_LOCAL: SymId = 4;
const SYM_DEFVAR: SymId = 5;
const SYM_DEF: SymId = 6;
const SYM_DEF_LOCAL: SymId = 7;

struct SymInterner {
    map: HashMap<Box<str>, SymId>,
    names: Vec<Box<str>>,
}

impl SymInterner {
    fn new() -> Self {
        let mut s = SymInterner {
            map: HashMap::with_capacity(256),
            names: Vec::with_capacity(256),
        };
        assert_eq!(s.intern("t"), SYM_T);
        assert_eq!(s.intern("quote"), SYM_QUOTE);
        assert_eq!(s.intern("."), SYM_DOT);
        assert_eq!(s.intern("defun"), SYM_DEFUN);
        assert_eq!(s.intern("defun-local"), SYM_DEFUN_LOCAL);
        assert_eq!(s.intern("defvar"), SYM_DEFVAR);
        assert_eq!(s.intern("def"), SYM_DEF);
        assert_eq!(s.intern("def-"), SYM_DEF_LOCAL);
        s
    }

    fn intern(&mut self, name: &str) -> SymId {
        if let Some(&id) = self.map.get(name) {
            return id;
        }
        let id = self.names.len() as SymId;
        let boxed: Box<str> = name.into();
        self.names.push(boxed.clone());
        self.map.insert(boxed, id);
        id
    }

    fn name(&self, id: SymId) -> &str {
        &self.names[id as usize]
    }
}

enum Expr {
    Nil,
    Int(i64),
    BigInt(Box<str>),
    Str(Box<str>),
    Sym(SymId),
    List(Vec<Expr>),
    Dotted(Vec<Expr>, Box<Expr>),
    Vec(Vec<Expr>),
}

#[inline]
fn is_ws(b: u8) -> bool {
    matches!(b, b' ' | b'\t' | b'\r' | b'\n')
}

#[inline]
fn is_delim(b: u8) -> bool {
    matches!(b, b' ' | b'\t' | b'\r' | b'\n' | b'(' | b')' | b';' | b'"' | b'\'')
}

fn is_int_bytes(bytes: &[u8]) -> bool {
    if bytes.is_empty() {
        return false;
    }
    let digits = if bytes[0] == b'-' {
        if bytes.len() == 1 {
            return false;
        }
        &bytes[1..]
    } else {
        bytes
    };
    digits.iter().all(|&b| b.is_ascii_digit())
}

#[derive(Copy, Clone, PartialEq, Eq)]
enum FrameKind {
    Top,
    List,
    Vec,
}

struct ParseFrame {
    kind: FrameKind,
    items: Vec<Expr>,
    quotes: u32,
}

fn wrap_quotes(mut expr: Expr, quotes: u32) -> Expr {
    for _ in 0..quotes {
        expr = Expr::List(vec![Expr::Sym(SYM_QUOTE), expr]);
    }
    expr
}

fn close_frame(kind: FrameKind, mut items: Vec<Expr>) -> Result<Expr, String> {
    match kind {
        FrameKind::Vec => Ok(Expr::Vec(items)),
        FrameKind::List => {
            if items.is_empty() {
                return Ok(Expr::Nil);
            }
            let len = items.len();
            if len >= 3 && matches!(items[len - 2], Expr::Sym(id) if id == SYM_DOT) {
                let tail = items.pop().unwrap();
                items.pop(); // remove '.'
                match tail {
                    Expr::Nil => Ok(Expr::List(items)),
                    Expr::List(more) => {
                        items.extend(more);
                        Ok(Expr::List(items))
                    }
                    Expr::Dotted(more, final_tail) => {
                        items.extend(more);
                        Ok(Expr::Dotted(items, final_tail))
                    }
                    other => Ok(Expr::Dotted(items, Box::new(other))),
                }
            } else {
                Ok(Expr::List(items))
            }
        }
        FrameKind::Top => Err("Unexpected ')' at top level".to_string()),
    }
}

fn parse_lisp(src: &str, interner: &mut SymInterner) -> Result<Vec<Expr>, String> {
    let bytes = src.as_bytes();
    let n = bytes.len();
    let mut pos = 0usize;
    let mut stack = Vec::with_capacity(64);
    stack.push(ParseFrame {
        kind: FrameKind::Top,
        items: Vec::with_capacity(256),
        quotes: 0,
    });
    let mut lower_buf = String::with_capacity(64);
    let mut str_buf = Vec::with_capacity(128);

    while pos < n {
        let b = bytes[pos];
        if is_ws(b) {
            pos += 1;
            continue;
        }
        if b == b';' {
            pos += 1;
            while pos < n && bytes[pos] != b'\n' {
                pos += 1;
            }
            continue;
        }
        if b == b'\'' {
            stack.last_mut().unwrap().quotes += 1;
            pos += 1;
            continue;
        }
        if b == b'(' {
            stack.push(ParseFrame {
                kind: FrameKind::List,
                items: Vec::new(),
                quotes: 0,
            });
            pos += 1;
            continue;
        }
        if b == b'#' && pos + 1 < n && bytes[pos + 1] == b'(' {
            stack.push(ParseFrame {
                kind: FrameKind::Vec,
                items: Vec::new(),
                quotes: 0,
            });
            pos += 2;
            continue;
        }
        if b == b')' {
            if stack.len() <= 1 {
                return Err("Unexpected ')'".to_string());
            }
            let frame = stack.pop().unwrap();
            if frame.quotes != 0 {
                return Err("Dangling quote before ')'".to_string());
            }
            let expr = close_frame(frame.kind, frame.items)?;
            let parent = stack.last_mut().unwrap();
            let q = parent.quotes;
            parent.quotes = 0;
            parent.items.push(wrap_quotes(expr, q));
            pos += 1;
            continue;
        }
        if b == b'"' {
            pos += 1;
            let start = pos;
            let mut has_escape = false;
            while pos < n {
                let c = bytes[pos];
                if c == b'"' {
                    break;
                }
                if c == b'\\' {
                    has_escape = true;
                    break;
                }
                pos += 1;
            }
            let text: Box<str> = if !has_escape {
                if pos >= n {
                    return Err("Unterminated string literal".to_string());
                }
                let s = &src[start..pos];
                pos += 1;
                s.into()
            } else {
                str_buf.clear();
                str_buf.extend_from_slice(&bytes[start..pos]);
                while pos < n {
                    let c = bytes[pos];
                    if c == b'"' {
                        pos += 1;
                        break;
                    }
                    if c == b'\\' {
                        pos += 1;
                        if pos >= n {
                            return Err("Unterminated string escape".to_string());
                        }
                        let esc = match bytes[pos] {
                            b'n' => b'\n',
                            b't' => b'\t',
                            b'r' => b'\r',
                            b'"' => b'"',
                            b'\\' => b'\\',
                            other => other,
                        };
                        str_buf.push(esc);
                        pos += 1;
                    } else {
                        str_buf.push(c);
                        pos += 1;
                    }
                }
                String::from_utf8_lossy(&str_buf).into_owned().into_boxed_str()
            };
            let parent = stack.last_mut().unwrap();
            let q = parent.quotes;
            parent.quotes = 0;
            parent.items.push(wrap_quotes(Expr::Str(text), q));
            continue;
        }

        // Atom (number or symbol)
        let start = pos;
        pos += 1;
        while pos < n && !is_delim(bytes[pos]) {
            pos += 1;
        }
        let tok_bytes = &bytes[start..pos];
        let tok_str = &src[start..pos];
        let expr = if is_int_bytes(tok_bytes) {
            match tok_str.parse::<i64>() {
                Ok(v) => Expr::Int(v),
                Err(_) => Expr::BigInt(tok_str.into()),
            }
        } else {
            let needs_lower = tok_bytes.iter().any(|&c| c.is_ascii_uppercase());
            let low: &str = if needs_lower {
                lower_buf.clear();
                for &c in tok_bytes {
                    lower_buf.push(c.to_ascii_lowercase() as char);
                }
                &lower_buf
            } else {
                tok_str
            };
            if low == "nil" {
                Expr::Nil
            } else {
                Expr::Sym(interner.intern(low))
            }
        };
        let parent = stack.last_mut().unwrap();
        let q = parent.quotes;
        parent.quotes = 0;
        parent.items.push(wrap_quotes(expr, q));
    }

    if stack.len() != 1 || stack[0].quotes != 0 {
        return Err("Unclosed list/vector or dangling quote".to_string());
    }
    Ok(stack.pop().unwrap().items)
}

fn count_nodes(expr: &Expr) -> usize {
    let mut total = 0usize;
    let mut stack = Vec::with_capacity(64);
    stack.push(expr);
    while let Some(e) = stack.pop() {
        total += 1;
        match e {
            Expr::List(xs) | Expr::Vec(xs) => {
                for x in xs {
                    stack.push(x);
                }
            }
            Expr::Dotted(xs, tail) => {
                for x in xs {
                    stack.push(x);
                }
                stack.push(tail);
            }
            Expr::Nil | Expr::Int(_) | Expr::BigInt(_) | Expr::Str(_) | Expr::Sym(_) => {}
        }
    }
    total
}

fn count_forms_summary(forms: &[Expr]) -> (usize, usize, usize) {
    let mut defuns = 0usize;
    let mut nodes = 0usize;
    for f in forms {
        if let Expr::List(xs) = f {
            if xs.len() >= 4 {
                if let Expr::Sym(h) = xs[0] {
                    if h == SYM_DEFUN || h == SYM_DEFUN_LOCAL || h == SYM_DEF || h == SYM_DEF_LOCAL {
                        defuns += 1;
                    }
                }
            }
        }
        nodes += count_nodes(f);
    }
    (defuns, forms.len(), nodes)
}

// ============================================================================
// 2. Workload 1: parse-audit
// ============================================================================

const BUILTIN_NAMES: &[&str] = &[
    "cons", "car", "cdr", "cadr", "cddr", "caar", "cdar", "list", "null", "not",
    "pairp", "symbolp", "stringp", "numberp", "functionp", "eq", "equal", "append",
    "reverse", "length", "nth", "elt", "assoc", "member", "+", "-", "*", "/", "mod",
    "<", ">", "<=", ">=", "=", "string-length", "string-ref", "substring",
    "string-append", "string-downcase", "char-code", "symbol-to-string",
    "string-to-symbol", "string-to-number", "number-to-string", "format-sexp",
    "parse-lisp", "format-program", "print", "print-err", "read-file", "write-file",
    "cli-args", "apply", "funcall", "error", "vec", "vec-ref", "vec-set", "vec-len",
    "vecp", "make-map", "map-get", "map-put", "map-del", "map-has", "map-len",
    "map-keys", "mapp", "bytes-byte", "bytes-u32", "bytes-u64", "bytes-concat",
    "bytes-patch-u32", "bytes-write-file", "bytes-u32-at", "bytes-u64-at",
    "char-code-at", "string-eq-at", "string-find", "string-join", "xa-jit-call",
    "fx+", "fx-", "fx*", "fx/", "fxmod", "fx<", "fx>", "fx<=", "fx>=", "fx=",
    "fxand", "fxor", "fxxor", "fxshl", "fxshr", "spawn", "self", "pidp", "send",
    "recv", "recv-timeout", "monitor", "node-listen", "node-connect", "make-pid",
    "sys-argv", "sys-stat", "sys-mkdir", "sys-rename", "sys-unlink", "sys-time-ns",
    "sys-readdir", "sys-exec",
    "len", "at", "put", "str", "sym", "int", "cat", "sub", "byte",
    "get", "has", "del", "map",
];

const SPECIAL_NAMES: &[&str] = &[
    "quote", "if", "let", "let*", "and", "or", "cond", "case", "lambda", "progn",
    "setq", "while", "catch-return", "return-val", "values", "mv-let", "bind",
    "defun", "defun-local", "def", "def-", "struct", "defvar", "export",
];

enum AuditTask<'a> {
    Eval(&'a Expr),
    Bind(SymId),
    PopScope(usize),
}

fn run_parse_audit(path: &str) {
    let src = fs::read_to_string(path).unwrap_or_else(|e| {
        eprintln!("Failed to read {}: {}", path, e);
        process::exit(1);
    });
    let mut interner = SymInterner::new();
    let forms = parse_lisp(&src, &mut interner).unwrap_or_else(|e| {
        eprintln!("Parse error in {}: {}", path, e);
        process::exit(1);
    });

    let sym_let = interner.intern("let");
    let sym_let_star = interner.intern("let*");
    let sym_lambda = interner.intern("lambda");
    let sym_mv_let = interner.intern("mv-let");
    let sym_bind = interner.intern("bind");
    let sym_cond = interner.intern("cond");
    let sym_case = interner.intern("case");

    let mut builtins: HashSet<SymId> = HashSet::with_capacity(BUILTIN_NAMES.len() * 2);
    for &name in BUILTIN_NAMES {
        builtins.insert(interner.intern(name));
    }
    let mut specials: HashSet<SymId> = HashSet::with_capacity(SPECIAL_NAMES.len() * 2);
    for &name in SPECIAL_NAMES {
        specials.insert(interner.intern(name));
    }

    let mut arities: HashMap<SymId, usize> = HashMap::with_capacity(forms.len());
    let mut globals: HashSet<SymId> = HashSet::new();
    let mut defun_list: Vec<(Vec<SymId>, &[Expr])> = Vec::with_capacity(forms.len());

    let mut nodes = 0usize;
    for f in &forms {
        nodes += count_nodes(f);
        if let Expr::List(xs) = f {
            if xs.len() >= 4 {
                if let Expr::Sym(h) = xs[0] {
                    if h == SYM_DEFUN || h == SYM_DEFUN_LOCAL || h == SYM_DEF || h == SYM_DEF_LOCAL {
                        if let Expr::Sym(name) = xs[1] {
                            let mut params = Vec::new();
                            let mut arity = 0usize;
                            if let Expr::List(ps) = &xs[2] {
                                arity = ps.len();
                                for p in ps {
                                    if let Expr::Sym(pid) = *p {
                                        params.push(pid);
                                    }
                                }
                            }
                            arities.insert(name, arity);
                            defun_list.push((params, &xs[3..]));
                            continue;
                        }
                    }
                }
            }
            if xs.len() >= 2 {
                if let (Expr::Sym(h), Expr::Sym(name)) = (&xs[0], &xs[1]) {
                    if *h == SYM_DEFVAR {
                        globals.insert(*name);
                    }
                }
            }
        }
    }

    let mut issues = 0usize;
    let mut bound: HashMap<SymId, u32> = HashMap::with_capacity(64);
    let mut undo: Vec<SymId> = Vec::with_capacity(128);
    let mut work: Vec<AuditTask<'_>> = Vec::with_capacity(256);

    for (params, bodies) in &defun_list {
        bound.clear();
        undo.clear();
        work.clear();

        for &p in params {
            *bound.entry(p).or_insert(0) += 1;
            undo.push(p);
        }
        for body in bodies.iter().rev() {
            work.push(AuditTask::Eval(body));
        }

        while let Some(task) = work.pop() {
            match task {
                AuditTask::Bind(v) => {
                    *bound.entry(v).or_insert(0) += 1;
                    undo.push(v);
                }
                AuditTask::PopScope(cnt) => {
                    for _ in 0..cnt {
                        let v = undo.pop().unwrap();
                        if let Some(c) = bound.get_mut(&v) {
                            *c -= 1;
                            if *c == 0 {
                                bound.remove(&v);
                            }
                        }
                    }
                }
                AuditTask::Eval(expr) => match expr {
                    Expr::Nil | Expr::Int(_) | Expr::BigInt(_) | Expr::Str(_) => {}
                    Expr::Sym(id) => {
                        if *id != SYM_T
                            && !bound.contains_key(id)
                            && !arities.contains_key(id)
                            && !globals.contains(id)
                            && !builtins.contains(id)
                        {
                            issues += 1;
                        }
                    }
                    Expr::Vec(xs) => {
                        for x in xs.iter().rev() {
                            work.push(AuditTask::Eval(x));
                        }
                    }
                    Expr::Dotted(xs, tail) => {
                        work.push(AuditTask::Eval(tail));
                        for x in xs.iter().rev() {
                            work.push(AuditTask::Eval(x));
                        }
                    }
                    Expr::List(xs) => {
                        if xs.is_empty() {
                            continue;
                        }
                        if let Expr::Sym(h) = xs[0] {
                            if h == SYM_QUOTE {
                                continue;
                            }
                            if h == sym_let {
                                let mut vars: Vec<SymId> = Vec::new();
                                let mut inits: Vec<&Expr> = Vec::new();
                                if xs.len() >= 2 {
                                    if let Expr::List(bindings) = &xs[1] {
                                        for b in bindings {
                                            if let Expr::List(pair) = b {
                                                if pair.len() >= 2 {
                                                    inits.push(&pair[1]);
                                                    if let Expr::Sym(vid) = pair[0] {
                                                        vars.push(vid);
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                                if !vars.is_empty() {
                                    work.push(AuditTask::PopScope(vars.len()));
                                }
                                for body in xs[2..].iter().rev() {
                                    work.push(AuditTask::Eval(body));
                                }
                                for &vid in vars.iter().rev() {
                                    work.push(AuditTask::Bind(vid));
                                }
                                for init in inits.into_iter().rev() {
                                    work.push(AuditTask::Eval(init));
                                }
                                continue;
                            }
                            if h == sym_let_star {
                                let mut pairs: Vec<(Option<SymId>, &Expr)> = Vec::new();
                                let mut bound_cnt = 0usize;
                                if xs.len() >= 2 {
                                    if let Expr::List(bindings) = &xs[1] {
                                        for b in bindings {
                                            if let Expr::List(pair) = b {
                                                if pair.len() >= 2 {
                                                    let vid = match pair[0] {
                                                        Expr::Sym(id) => {
                                                            bound_cnt += 1;
                                                            Some(id)
                                                        }
                                                        _ => None,
                                                    };
                                                    pairs.push((vid, &pair[1]));
                                                }
                                            }
                                        }
                                    }
                                }
                                if bound_cnt > 0 {
                                    work.push(AuditTask::PopScope(bound_cnt));
                                }
                                for body in xs[2..].iter().rev() {
                                    work.push(AuditTask::Eval(body));
                                }
                                for (vid, init) in pairs.into_iter().rev() {
                                    if let Some(id) = vid {
                                        work.push(AuditTask::Bind(id));
                                    }
                                    work.push(AuditTask::Eval(init));
                                }
                                continue;
                            }
                            if h == sym_lambda {
                                let mut vars: Vec<SymId> = Vec::new();
                                if xs.len() >= 2 {
                                    if let Expr::List(ps) = &xs[1] {
                                        for p in ps {
                                            if let Expr::Sym(pid) = *p {
                                                vars.push(pid);
                                            }
                                        }
                                    }
                                }
                                if !vars.is_empty() {
                                    work.push(AuditTask::PopScope(vars.len()));
                                }
                                for body in xs[2..].iter().rev() {
                                    work.push(AuditTask::Eval(body));
                                }
                                for &vid in vars.iter().rev() {
                                    work.push(AuditTask::Bind(vid));
                                }
                                continue;
                            }
                            if h == sym_mv_let || h == sym_bind {
                                if xs.len() >= 3 {
                                    let mut vars: Vec<SymId> = Vec::new();
                                    if let Expr::List(vs) = &xs[1] {
                                        for v in vs {
                                            if let Expr::Sym(vid) = *v {
                                                vars.push(vid);
                                            }
                                        }
                                    }
                                    if !vars.is_empty() {
                                        work.push(AuditTask::PopScope(vars.len()));
                                    }
                                    for body in xs[3..].iter().rev() {
                                        work.push(AuditTask::Eval(body));
                                    }
                                    for &vid in vars.iter().rev() {
                                        work.push(AuditTask::Bind(vid));
                                    }
                                    work.push(AuditTask::Eval(&xs[2]));
                                }
                                continue;
                            }
                            if h == sym_cond {
                                for cl in xs[1..].iter().rev() {
                                    if let Expr::List(items) = cl {
                                        for item in items.iter().rev() {
                                            work.push(AuditTask::Eval(item));
                                        }
                                    }
                                }
                                continue;
                            }
                            if h == sym_case {
                                if xs.len() >= 2 {
                                    for cl in xs[2..].iter().rev() {
                                        if let Expr::List(items) = cl {
                                            if items.len() > 1 {
                                                for item in items[1..].iter().rev() {
                                                    work.push(AuditTask::Eval(item));
                                                }
                                            }
                                        }
                                    }
                                    work.push(AuditTask::Eval(&xs[1]));
                                }
                                continue;
                            }
                            if specials.contains(&h) {
                                for arg in xs[1..].iter().rev() {
                                    work.push(AuditTask::Eval(arg));
                                }
                                continue;
                            }
                            // Regular function call
                            if bound.contains_key(&h) {
                                issues += 1;
                            } else if let Some(&arity) = arities.get(&h) {
                                if xs.len() - 1 != arity {
                                    issues += 1;
                                }
                            } else if !builtins.contains(&h) {
                                issues += 1;
                            }
                            for arg in xs[1..].iter().rev() {
                                work.push(AuditTask::Eval(arg));
                            }
                        } else {
                            for item in xs.iter().rev() {
                                work.push(AuditTask::Eval(item));
                            }
                        }
                    }
                },
            }
        }
    }

    println!(
        "AUDIT defuns={} forms={} nodes={} issues={}",
        defun_list.len(),
        forms.len(),
        nodes,
        issues
    );
}

// ============================================================================
// 3. Workload 2: eval-symbolic (TCO Symbolic Evaluator)
// ============================================================================

#[derive(Clone, PartialEq, Eq, Hash)]
enum MapKey {
    Nil,
    Int(i64),
    Sym(SymId),
    Str(Rc<str>),
}

impl MapKey {
    fn from_val(v: &Val) -> Self {
        match v {
            Val::Nil => MapKey::Nil,
            Val::Int(n) => MapKey::Int(*n),
            Val::Sym(id) => MapKey::Sym(*id),
            Val::Str(s) => MapKey::Str(Rc::clone(s)),
            Val::BigInt(s) => MapKey::Str(Rc::clone(s)),
            _ => panic!("Unsupported map key type"),
        }
    }

    fn to_val(&self) -> Val {
        match self {
            MapKey::Nil => Val::Nil,
            MapKey::Int(n) => Val::Int(*n),
            MapKey::Sym(id) => Val::Sym(*id),
            MapKey::Str(s) => Val::Str(Rc::clone(s)),
        }
    }
}

// Baker's rerootable persistent map: O(1) persistent updates & lookups in linear use,
// while preserving full immutability if older map snapshots are ever queried!
enum MapNode {
    Root(HashMap<MapKey, Val>),
    Diff {
        key: MapKey,
        old_val: Option<Val>,
        parent: Rc<RefCell<MapNode>>,
    },
    Empty,
}

#[derive(Clone)]
struct PersistentMap {
    node: Rc<RefCell<MapNode>>,
}

impl PersistentMap {
    fn new() -> Self {
        PersistentMap {
            node: Rc::new(RefCell::new(MapNode::Root(HashMap::new()))),
        }
    }

    fn reroot(&self) {
        if matches!(&*self.node.borrow(), MapNode::Root(_)) {
            return;
        }
        let mut chain: Vec<Rc<RefCell<MapNode>>> = Vec::new();
        let mut cur = Rc::clone(&self.node);
        loop {
            let next = match &*cur.borrow() {
                MapNode::Root(_) => break,
                MapNode::Diff { parent, .. } => Rc::clone(parent),
                MapNode::Empty => unreachable!(),
            };
            chain.push(cur);
            cur = next;
        }
        // `cur` is the current Root; walk backwards down `chain` to reroot at `self.node`.
        let mut map = match std::mem::replace(&mut *cur.borrow_mut(), MapNode::Empty) {
            MapNode::Root(m) => m,
            _ => unreachable!(),
        };
        let mut parent_rc = cur;
        for child_rc in chain.into_iter().rev() {
            let (key, old_val) =
                match std::mem::replace(&mut *child_rc.borrow_mut(), MapNode::Empty) {
                    MapNode::Diff { key, old_val, .. } => (key, old_val),
                    _ => unreachable!(),
                };
            let prev_in_map = match old_val {
                Some(v) => map.insert(key.clone(), v),
                None => map.remove(&key),
            };
            *parent_rc.borrow_mut() = MapNode::Diff {
                key,
                old_val: prev_in_map,
                parent: Rc::clone(&child_rc),
            };
            parent_rc = child_rc;
        }
        *parent_rc.borrow_mut() = MapNode::Root(map);
    }

    fn get(&self, key: &MapKey) -> Val {
        self.reroot();
        match &*self.node.borrow() {
            MapNode::Root(m) => m.get(key).cloned().unwrap_or(Val::Nil),
            _ => unreachable!(),
        }
    }

    fn has(&self, key: &MapKey) -> bool {
        self.reroot();
        match &*self.node.borrow() {
            MapNode::Root(m) => m.contains_key(key),
            _ => unreachable!(),
        }
    }

    fn len(&self) -> usize {
        self.reroot();
        match &*self.node.borrow() {
            MapNode::Root(m) => m.len(),
            _ => unreachable!(),
        }
    }

    fn keys(&self) -> Val {
        self.reroot();
        match &*self.node.borrow() {
            MapNode::Root(m) => {
                let mut acc = Val::Nil;
                for k in m.keys() {
                    acc = Val::Cons(Rc::new((k.to_val(), acc)));
                }
                acc
            }
            _ => unreachable!(),
        }
    }

    fn put(&self, key: MapKey, val: Val) -> PersistentMap {
        self.reroot();
        let mut map = match std::mem::replace(&mut *self.node.borrow_mut(), MapNode::Empty) {
            MapNode::Root(m) => m,
            _ => unreachable!(),
        };
        let old_val = map.insert(key.clone(), val);
        let new_node = Rc::new(RefCell::new(MapNode::Root(map)));
        *self.node.borrow_mut() = MapNode::Diff {
            key,
            old_val,
            parent: Rc::clone(&new_node),
        };
        PersistentMap { node: new_node }
    }

    fn del(&self, key: &MapKey) -> PersistentMap {
        self.reroot();
        let mut map = match std::mem::replace(&mut *self.node.borrow_mut(), MapNode::Empty) {
            MapNode::Root(m) => m,
            _ => unreachable!(),
        };
        let old_val = map.remove(key);
        let new_node = Rc::new(RefCell::new(MapNode::Root(map)));
        *self.node.borrow_mut() = MapNode::Diff {
            key: key.clone(),
            old_val,
            parent: Rc::clone(&new_node),
        };
        PersistentMap { node: new_node }
    }
}

#[derive(Copy, Clone, PartialEq, Eq)]
enum BuiltinId {
    Add,
    Sub,
    Mul,
    Div,
    Mod,
    Lt,
    Gt,
    Le,
    Ge,
    NumEq,
    Cons,
    Car,
    Cdr,
    Cadr,
    Cddr,
    Caar,
    Cdar,
    List,
    Null,
    Not,
    Reverse,
    Length,
    Nth,
    Append,
    Pairp,
    Symbolp,
    Stringp,
    Numberp,
    Functionp,
    Eq,
    Equal,
    StringAppend,
    NumberToString,
    StringToNumber,
    StringLength,
    StringRef,
    Substring,
    StringDowncase,
    CharCode,
    SymbolToString,
    StringToSymbol,
    MakeMap,
    MapGet,
    MapPut,
    MapDel,
    MapHas,
    MapLen,
    MapKeys,
    Mapp,
    VecNew,
    VecRef,
    VecSet,
    VecLen,
    Vecp,
    Error,
}

#[derive(Clone)]
struct ClosureData {
    fn_id: usize,
    env: Option<Rc<EnvFrame>>,
}

#[derive(Clone)]
enum Val {
    Nil,
    Int(i64),
    BigInt(Rc<str>),
    Str(Rc<str>),
    Sym(SymId),
    Cons(Rc<(Val, Val)>),
    Vec(Rc<RefCell<Vec<Val>>>),
    Map(PersistentMap),
    Closure(Rc<ClosureData>),
    UserFn(usize),
    Builtin(BuiltinId),
}

impl Val {
    #[inline]
    fn is_truthy(&self) -> bool {
        !matches!(self, Val::Nil)
    }

    #[inline]
    fn as_int(&self) -> i64 {
        match self {
            Val::Int(n) => *n,
            _ => panic!("Expected integer value"),
        }
    }
}

fn val_eq(a: &Val, b: &Val) -> bool {
    match (a, b) {
        (Val::Nil, Val::Nil) => true,
        (Val::Int(x), Val::Int(y)) => x == y,
        (Val::BigInt(x), Val::BigInt(y)) => x == y,
        (Val::Sym(x), Val::Sym(y)) => x == y,
        (Val::Str(x), Val::Str(y)) => Rc::ptr_eq(x, y),
        (Val::Cons(x), Val::Cons(y)) => Rc::ptr_eq(x, y),
        (Val::Vec(x), Val::Vec(y)) => Rc::ptr_eq(x, y),
        (Val::Map(x), Val::Map(y)) => Rc::ptr_eq(&x.node, &y.node),
        (Val::UserFn(x), Val::UserFn(y)) => x == y,
        (Val::Builtin(x), Val::Builtin(y)) => x == y,
        (Val::Closure(x), Val::Closure(y)) => Rc::ptr_eq(x, y),
        _ => false,
    }
}

fn val_equal(a: &Val, b: &Val) -> bool {
    let mut stack = vec![(a, b)];
    while let Some((x, y)) = stack.pop() {
        match (x, y) {
            (Val::Nil, Val::Nil) => {}
            (Val::Int(u), Val::Int(v)) if u == v => {}
            (Val::BigInt(u), Val::BigInt(v)) if u == v => {}
            (Val::Sym(u), Val::Sym(v)) if u == v => {}
            (Val::Str(u), Val::Str(v)) if u == v => {}
            (Val::Cons(p1), Val::Cons(p2)) => {
                if !Rc::ptr_eq(p1, p2) {
                    stack.push((&p1.1, &p2.1));
                    stack.push((&p1.0, &p2.0));
                }
            }
            (Val::Vec(v1), Val::Vec(v2)) => {
                if !Rc::ptr_eq(v1, v2) {
                    let b1 = v1.borrow();
                    let b2 = v2.borrow();
                    if b1.len() != b2.len() {
                        return false;
                    }
                    for (e1, e2) in b1.iter().zip(b2.iter()) {
                        if !val_equal(e1, e2) {
                            return false;
                        }
                    }
                }
            }
            (Val::UserFn(u), Val::UserFn(v)) if u == v => {}
            (Val::Builtin(u), Val::Builtin(v)) if u == v => {}
            (Val::Closure(u), Val::Closure(v)) if Rc::ptr_eq(u, v) => {}
            _ => return false,
        }
    }
    true
}

fn expr_to_val(expr: &Expr) -> Val {
    match expr {
        Expr::Nil => Val::Nil,
        Expr::Int(n) => Val::Int(*n),
        Expr::BigInt(s) => Val::BigInt(Rc::from(&**s)),
        Expr::Str(s) => Val::Str(Rc::from(&**s)),
        Expr::Sym(id) => Val::Sym(*id),
        Expr::List(xs) => {
            let mut acc = Val::Nil;
            for x in xs.iter().rev() {
                acc = Val::Cons(Rc::new((expr_to_val(x), acc)));
            }
            acc
        }
        Expr::Dotted(xs, tail) => {
            let mut acc = expr_to_val(tail);
            for x in xs.iter().rev() {
                acc = Val::Cons(Rc::new((expr_to_val(x), acc)));
            }
            acc
        }
        Expr::Vec(xs) => {
            let items: Vec<Val> = xs.iter().map(expr_to_val).collect();
            Val::Vec(Rc::new(RefCell::new(items)))
        }
    }
}

fn format_val(v: &Val, interner: &SymInterner, out: &mut String) {
    match v {
        Val::Nil => out.push_str("nil"),
        Val::Int(n) => out.push_str(&n.to_string()),
        Val::BigInt(s) => out.push_str(s),
        Val::Sym(id) => out.push_str(interner.name(*id)),
        Val::Str(s) => {
            out.push('"');
            for ch in s.chars() {
                match ch {
                    '"' => out.push_str("\\\""),
                    '\\' => out.push_str("\\\\"),
                    '\n' => out.push_str("\\n"),
                    '\t' => out.push_str("\\t"),
                    '\r' => out.push_str("\\r"),
                    other => out.push(other),
                }
            }
            out.push('"');
        }
        Val::Cons(_) => {
            out.push('(');
            let mut cur = v;
            let mut first = true;
            loop {
                match cur {
                    Val::Cons(pair) => {
                        if !first {
                            out.push(' ');
                        }
                        first = false;
                        format_val(&pair.0, interner, out);
                        cur = &pair.1;
                    }
                    Val::Nil => break,
                    other => {
                        out.push_str(" . ");
                        format_val(other, interner, out);
                        break;
                    }
                }
            }
            out.push(')');
        }
        Val::Vec(items) => {
            out.push_str("#(");
            for (i, item) in items.borrow().iter().enumerate() {
                if i > 0 {
                    out.push(' ');
                }
                format_val(item, interner, out);
            }
            out.push(')');
        }
        Val::Map(_) => out.push_str("#<map>"),
        Val::Closure(_) | Val::UserFn(_) | Val::Builtin(_) => out.push_str("#<fn>"),
    }
}

struct EnvFrame {
    slots: Vec<Val>,
    parent: Option<Rc<EnvFrame>>,
}

enum Node {
    Lit(Val),
    Local(usize, usize),
    Global(SymId),
    If(Box<Node>, Box<Node>, Box<Node>),
    Let(Vec<Node>, Box<Node>),
    And(Vec<Node>),
    Or(Vec<Node>),
    Cond(Vec<(Node, Option<Node>)>),
    Progn(Vec<Node>),
    MakeClosure(usize),
    CallUser(usize, Vec<Node>),
    CallBuiltin(BuiltinId, Vec<Node>),
    Funcall(Box<Node>, Vec<Node>),
    Apply(Box<Node>, Vec<Node>),
    CallDyn(Box<Node>, Vec<Node>),
}

struct FnDef {
    arity: usize,
    body: Node,
}

struct Compiler {
    builtins: HashMap<SymId, BuiltinId>,
    defun_ids: HashMap<SymId, usize>,
    funcs: Vec<FnDef>,
    sym_if: SymId,
    sym_let: SymId,
    sym_let_star: SymId,
    sym_and: SymId,
    sym_or: SymId,
    sym_cond: SymId,
    sym_lambda: SymId,
    sym_progn: SymId,
    sym_funcall: SymId,
    sym_apply: SymId,
}

impl Compiler {
    fn new(interner: &mut SymInterner) -> Self {
        let mut builtins = HashMap::new();
        let pairs: &[(&str, BuiltinId)] = &[
            ("+", BuiltinId::Add),
            ("fx+", BuiltinId::Add),
            ("-", BuiltinId::Sub),
            ("fx-", BuiltinId::Sub),
            ("*", BuiltinId::Mul),
            ("fx*", BuiltinId::Mul),
            ("/", BuiltinId::Div),
            ("fx/", BuiltinId::Div),
            ("mod", BuiltinId::Mod),
            ("fxmod", BuiltinId::Mod),
            ("<", BuiltinId::Lt),
            ("fx<", BuiltinId::Lt),
            (">", BuiltinId::Gt),
            ("fx>", BuiltinId::Gt),
            ("<=", BuiltinId::Le),
            ("fx<=", BuiltinId::Le),
            (">=", BuiltinId::Ge),
            ("fx>=", BuiltinId::Ge),
            ("=", BuiltinId::NumEq),
            ("fx=", BuiltinId::NumEq),
            ("cons", BuiltinId::Cons),
            ("car", BuiltinId::Car),
            ("cdr", BuiltinId::Cdr),
            ("cadr", BuiltinId::Cadr),
            ("cddr", BuiltinId::Cddr),
            ("caar", BuiltinId::Caar),
            ("cdar", BuiltinId::Cdar),
            ("list", BuiltinId::List),
            ("null", BuiltinId::Null),
            ("not", BuiltinId::Not),
            ("reverse", BuiltinId::Reverse),
            ("length", BuiltinId::Length),
            ("nth", BuiltinId::Nth),
            ("elt", BuiltinId::Nth),
            ("append", BuiltinId::Append),
            ("pairp", BuiltinId::Pairp),
            ("symbolp", BuiltinId::Symbolp),
            ("stringp", BuiltinId::Stringp),
            ("numberp", BuiltinId::Numberp),
            ("functionp", BuiltinId::Functionp),
            ("eq", BuiltinId::Eq),
            ("equal", BuiltinId::Equal),
            ("string-append", BuiltinId::StringAppend),
            ("number-to-string", BuiltinId::NumberToString),
            ("string-to-number", BuiltinId::StringToNumber),
            ("string-length", BuiltinId::StringLength),
            ("string-ref", BuiltinId::StringRef),
            ("substring", BuiltinId::Substring),
            ("string-downcase", BuiltinId::StringDowncase),
            ("char-code", BuiltinId::CharCode),
            ("symbol-to-string", BuiltinId::SymbolToString),
            ("string-to-symbol", BuiltinId::StringToSymbol),
            ("make-map", BuiltinId::MakeMap),
            ("map-get", BuiltinId::MapGet),
            ("map-put", BuiltinId::MapPut),
            ("map-del", BuiltinId::MapDel),
            ("map-has", BuiltinId::MapHas),
            ("map-len", BuiltinId::MapLen),
            ("map-keys", BuiltinId::MapKeys),
            ("mapp", BuiltinId::Mapp),
            ("vec", BuiltinId::VecNew),
            ("vec-ref", BuiltinId::VecRef),
            ("vec-set", BuiltinId::VecSet),
            ("vec-len", BuiltinId::VecLen),
            ("vecp", BuiltinId::Vecp),
            ("error", BuiltinId::Error),
        ];
        for &(name, bid) in pairs {
            builtins.insert(interner.intern(name), bid);
        }
        let sym_if = interner.intern("if");
        let sym_let = interner.intern("let");
        let sym_let_star = interner.intern("let*");
        let sym_and = interner.intern("and");
        let sym_or = interner.intern("or");
        let sym_cond = interner.intern("cond");
        let sym_lambda = interner.intern("lambda");
        let sym_progn = interner.intern("progn");
        let sym_funcall = interner.intern("funcall");
        let sym_apply = interner.intern("apply");
        Compiler {
            builtins,
            defun_ids: HashMap::new(),
            funcs: Vec::new(),
            sym_if,
            sym_let,
            sym_let_star,
            sym_and,
            sym_or,
            sym_cond,
            sym_lambda,
            sym_progn,
            sym_funcall,
            sym_apply,
        }
    }

    fn resolve_local(scopes: &[Vec<SymId>], sym: SymId) -> Option<(usize, usize)> {
        for (depth, frame) in scopes.iter().rev().enumerate() {
            for (slot, &id) in frame.iter().enumerate() {
                if id == sym {
                    return Some((depth, slot));
                }
            }
        }
        None
    }

    fn compile_body(&mut self, exprs: &[Expr], scopes: &mut Vec<Vec<SymId>>) -> Node {
        match exprs.len() {
            0 => Node::Lit(Val::Nil),
            1 => self.compile_expr(&exprs[0], scopes),
            _ => Node::Progn(
                exprs
                    .iter()
                    .map(|e| self.compile_expr(e, scopes))
                    .collect(),
            ),
        }
    }

    fn compile_let_star(
        &mut self,
        bindings: &[Expr],
        body: &[Expr],
        scopes: &mut Vec<Vec<SymId>>,
    ) -> Node {
        if bindings.is_empty() {
            return self.compile_body(body, scopes);
        }
        if let Expr::List(pair) = &bindings[0] {
            if pair.len() >= 2 {
                if let Expr::Sym(var) = pair[0] {
                    let init = self.compile_expr(&pair[1], scopes);
                    scopes.push(vec![var]);
                    let rest = self.compile_let_star(&bindings[1..], body, scopes);
                    scopes.pop();
                    return Node::Let(vec![init], Box::new(rest));
                }
            }
        }
        panic!("Invalid let* binding")
    }

    fn compile_expr(&mut self, expr: &Expr, scopes: &mut Vec<Vec<SymId>>) -> Node {
        match expr {
            Expr::Nil => Node::Lit(Val::Nil),
            Expr::Int(n) => Node::Lit(Val::Int(*n)),
            Expr::BigInt(s) => Node::Lit(Val::BigInt(Rc::from(&**s))),
            Expr::Str(s) => Node::Lit(Val::Str(Rc::from(&**s))),
            Expr::Vec(_) | Expr::Dotted(_, _) => Node::Lit(expr_to_val(expr)),
            Expr::Sym(id) => {
                if *id == SYM_T {
                    return Node::Lit(Val::Sym(SYM_T));
                }
                if let Some((depth, slot)) = Self::resolve_local(scopes, *id) {
                    return Node::Local(depth, slot);
                }
                if let Some(&fid) = self.defun_ids.get(id) {
                    return Node::Lit(Val::UserFn(fid));
                }
                if let Some(&bid) = self.builtins.get(id) {
                    return Node::Lit(Val::Builtin(bid));
                }
                Node::Global(*id)
            }
            Expr::List(xs) => {
                if xs.is_empty() {
                    return Node::Lit(Val::Nil);
                }
                if let Expr::Sym(h) = xs[0] {
                    if h == SYM_QUOTE {
                        return Node::Lit(if xs.len() >= 2 {
                            expr_to_val(&xs[1])
                        } else {
                            Val::Nil
                        });
                    }
                    if h == self.sym_if {
                        let test = self.compile_expr(&xs[1], scopes);
                        let then_br = self.compile_expr(&xs[2], scopes);
                        let else_br = if xs.len() >= 4 {
                            self.compile_expr(&xs[3], scopes)
                        } else {
                            Node::Lit(Val::Nil)
                        };
                        return Node::If(Box::new(test), Box::new(then_br), Box::new(else_br));
                    }
                    if h == self.sym_let {
                        let mut vars = Vec::new();
                        let mut inits = Vec::new();
                        if let Expr::List(bindings) = &xs[1] {
                            for b in bindings {
                                if let Expr::List(pair) = b {
                                    if pair.len() >= 2 {
                                        if let Expr::Sym(vid) = pair[0] {
                                            inits.push(self.compile_expr(&pair[1], scopes));
                                            vars.push(vid);
                                        }
                                    }
                                }
                            }
                        }
                        if vars.is_empty() {
                            return self.compile_body(&xs[2..], scopes);
                        }
                        scopes.push(vars);
                        let body = self.compile_body(&xs[2..], scopes);
                        scopes.pop();
                        return Node::Let(inits, Box::new(body));
                    }
                    if h == self.sym_let_star {
                        return match &xs[1] {
                            Expr::List(bindings) => {
                                self.compile_let_star(bindings, &xs[2..], scopes)
                            }
                            Expr::Nil => self.compile_body(&xs[2..], scopes),
                            _ => panic!("Invalid let* bindings"),
                        };
                    }
                    if h == self.sym_and {
                        let args = xs[1..]
                            .iter()
                            .map(|e| self.compile_expr(e, scopes))
                            .collect();
                        return Node::And(args);
                    }
                    if h == self.sym_or {
                        let args = xs[1..]
                            .iter()
                            .map(|e| self.compile_expr(e, scopes))
                            .collect();
                        return Node::Or(args);
                    }
                    if h == self.sym_cond {
                        let mut clauses = Vec::with_capacity(xs.len() - 1);
                        for cl in &xs[1..] {
                            if let Expr::List(items) = cl {
                                if !items.is_empty() {
                                    let test = self.compile_expr(&items[0], scopes);
                                    let body = if items.len() > 1 {
                                        Some(self.compile_body(&items[1..], scopes))
                                    } else {
                                        None
                                    };
                                    clauses.push((test, body));
                                }
                            }
                        }
                        return Node::Cond(clauses);
                    }
                    if h == self.sym_progn {
                        return self.compile_body(&xs[1..], scopes);
                    }
                    if h == self.sym_lambda {
                        let mut params = Vec::new();
                        if let Expr::List(ps) = &xs[1] {
                            for p in ps {
                                if let Expr::Sym(pid) = *p {
                                    params.push(pid);
                                }
                            }
                        }
                        let arity = params.len();
                        scopes.push(params);
                        let body = self.compile_body(&xs[2..], scopes);
                        scopes.pop();
                        let fn_id = self.funcs.len();
                        self.funcs.push(FnDef { arity, body });
                        return Node::MakeClosure(fn_id);
                    }
                    if h == self.sym_funcall {
                        let callee = self.compile_expr(&xs[1], scopes);
                        let args = xs[2..]
                            .iter()
                            .map(|e| self.compile_expr(e, scopes))
                            .collect();
                        return Node::Funcall(Box::new(callee), args);
                    }
                    if h == self.sym_apply {
                        let callee = self.compile_expr(&xs[1], scopes);
                        let args = xs[2..]
                            .iter()
                            .map(|e| self.compile_expr(e, scopes))
                            .collect();
                        return Node::Apply(Box::new(callee), args);
                    }

                    // Direct call to user defun or builtin (if not shadowed by a local)
                    if Self::resolve_local(scopes, h).is_none() {
                        if let Some(&fid) = self.defun_ids.get(&h) {
                            let args = xs[1..]
                                .iter()
                                .map(|e| self.compile_expr(e, scopes))
                                .collect();
                            return Node::CallUser(fid, args);
                        }
                        if let Some(&bid) = self.builtins.get(&h) {
                            let args = xs[1..]
                                .iter()
                                .map(|e| self.compile_expr(e, scopes))
                                .collect();
                            return Node::CallBuiltin(bid, args);
                        }
                    }
                }
                let callee = self.compile_expr(&xs[0], scopes);
                let args = xs[1..]
                    .iter()
                    .map(|e| self.compile_expr(e, scopes))
                    .collect();
                Node::CallDyn(Box::new(callee), args)
            }
        }
    }
}

struct Evaluator {
    interner: SymInterner,
    funcs: Vec<FnDef>,
    globals: HashMap<SymId, Val>,
}

impl Evaluator {
    #[inline]
    fn get_local(env: &Option<Rc<EnvFrame>>, depth: usize, slot: usize) -> Val {
        let mut cur = env.as_ref().expect("Missing lexical frame");
        for _ in 0..depth {
            cur = cur.parent.as_ref().expect("Missing parent lexical frame");
        }
        cur.slots[slot].clone()
    }

    fn apply_builtin(&mut self, bid: BuiltinId, args: &[Val]) -> Val {
        match bid {
            BuiltinId::Add => {
                let mut sum = 0i64;
                for a in args {
                    sum = sum.wrapping_add(a.as_int());
                }
                Val::Int(sum)
            }
            BuiltinId::Sub => match args.len() {
                0 => Val::Int(0),
                1 => Val::Int(args[0].as_int().wrapping_neg()),
                _ => {
                    let mut acc = args[0].as_int();
                    for a in &args[1..] {
                        acc = acc.wrapping_sub(a.as_int());
                    }
                    Val::Int(acc)
                }
            },
            BuiltinId::Mul => {
                let mut prod = 1i64;
                for a in args {
                    prod = prod.wrapping_mul(a.as_int());
                }
                Val::Int(prod)
            }
            BuiltinId::Div => Val::Int(args[0].as_int() / args[1].as_int()),
            BuiltinId::Mod => Val::Int(args[0].as_int().rem_euclid(args[1].as_int())),
            BuiltinId::Lt => {
                if args[0].as_int() < args[1].as_int() {
                    Val::Sym(SYM_T)
                } else {
                    Val::Nil
                }
            }
            BuiltinId::Gt => {
                if args[0].as_int() > args[1].as_int() {
                    Val::Sym(SYM_T)
                } else {
                    Val::Nil
                }
            }
            BuiltinId::Le => {
                if args[0].as_int() <= args[1].as_int() {
                    Val::Sym(SYM_T)
                } else {
                    Val::Nil
                }
            }
            BuiltinId::Ge => {
                if args[0].as_int() >= args[1].as_int() {
                    Val::Sym(SYM_T)
                } else {
                    Val::Nil
                }
            }
            BuiltinId::NumEq => {
                if args[0].as_int() == args[1].as_int() {
                    Val::Sym(SYM_T)
                } else {
                    Val::Nil
                }
            }
            BuiltinId::Cons => Val::Cons(Rc::new((args[0].clone(), args[1].clone()))),
            BuiltinId::Car => match &args[0] {
                Val::Cons(p) => p.0.clone(),
                Val::Nil => Val::Nil,
                _ => panic!("car on non-list"),
            },
            BuiltinId::Cdr => match &args[0] {
                Val::Cons(p) => p.1.clone(),
                Val::Nil => Val::Nil,
                _ => panic!("cdr on non-list"),
            },
            BuiltinId::Cadr => match &args[0] {
                Val::Cons(p) => match &p.1 {
                    Val::Cons(p2) => p2.0.clone(),
                    Val::Nil => Val::Nil,
                    _ => panic!("cadr on non-list"),
                },
                Val::Nil => Val::Nil,
                _ => panic!("cadr on non-list"),
            },
            BuiltinId::Cddr => match &args[0] {
                Val::Cons(p) => match &p.1 {
                    Val::Cons(p2) => p2.1.clone(),
                    Val::Nil => Val::Nil,
                    _ => panic!("cddr on non-list"),
                },
                Val::Nil => Val::Nil,
                _ => panic!("cddr on non-list"),
            },
            BuiltinId::Caar => match &args[0] {
                Val::Cons(p) => match &p.0 {
                    Val::Cons(p2) => p2.0.clone(),
                    Val::Nil => Val::Nil,
                    _ => panic!("caar on non-list"),
                },
                Val::Nil => Val::Nil,
                _ => panic!("caar on non-list"),
            },
            BuiltinId::Cdar => match &args[0] {
                Val::Cons(p) => match &p.0 {
                    Val::Cons(p2) => p2.1.clone(),
                    Val::Nil => Val::Nil,
                    _ => panic!("cdar on non-list"),
                },
                Val::Nil => Val::Nil,
                _ => panic!("cdar on non-list"),
            },
            BuiltinId::List => {
                let mut acc = Val::Nil;
                for a in args.iter().rev() {
                    acc = Val::Cons(Rc::new((a.clone(), acc)));
                }
                acc
            }
            BuiltinId::Null | BuiltinId::Not => {
                if matches!(args[0], Val::Nil) {
                    Val::Sym(SYM_T)
                } else {
                    Val::Nil
                }
            }
            BuiltinId::Reverse => {
                let mut acc = Val::Nil;
                let mut cur = &args[0];
                while let Val::Cons(p) = cur {
                    acc = Val::Cons(Rc::new((p.0.clone(), acc)));
                    cur = &p.1;
                }
                acc
            }
            BuiltinId::Length => {
                let mut len = 0i64;
                let mut cur = &args[0];
                while let Val::Cons(p) = cur {
                    len += 1;
                    cur = &p.1;
                }
                Val::Int(len)
            }
            BuiltinId::Nth => {
                let mut idx = args[0].as_int();
                let mut cur = &args[1];
                while idx > 0 {
                    match cur {
                        Val::Cons(p) => {
                            cur = &p.1;
                            idx -= 1;
                        }
                        _ => return Val::Nil,
                    }
                }
                match cur {
                    Val::Cons(p) => p.0.clone(),
                    _ => Val::Nil,
                }
            }
            BuiltinId::Append => {
                let mut items = Vec::new();
                for list in &args[..args.len().saturating_sub(1)] {
                    let mut cur = list;
                    while let Val::Cons(p) = cur {
                        items.push(p.0.clone());
                        cur = &p.1;
                    }
                }
                let mut acc = args.last().cloned().unwrap_or(Val::Nil);
                for x in items.into_iter().rev() {
                    acc = Val::Cons(Rc::new((x, acc)));
                }
                acc
            }
            BuiltinId::Pairp => {
                if matches!(args[0], Val::Cons(_)) {
                    Val::Sym(SYM_T)
                } else {
                    Val::Nil
                }
            }
            BuiltinId::Symbolp => {
                if matches!(args[0], Val::Sym(_) | Val::Nil) {
                    Val::Sym(SYM_T)
                } else {
                    Val::Nil
                }
            }
            BuiltinId::Stringp => {
                if matches!(args[0], Val::Str(_)) {
                    Val::Sym(SYM_T)
                } else {
                    Val::Nil
                }
            }
            BuiltinId::Numberp => {
                if matches!(args[0], Val::Int(_) | Val::BigInt(_)) {
                    Val::Sym(SYM_T)
                } else {
                    Val::Nil
                }
            }
            BuiltinId::Functionp => {
                if matches!(args[0], Val::Closure(_) | Val::UserFn(_) | Val::Builtin(_)) {
                    Val::Sym(SYM_T)
                } else {
                    Val::Nil
                }
            }
            BuiltinId::Eq => {
                if val_eq(&args[0], &args[1]) {
                    Val::Sym(SYM_T)
                } else {
                    Val::Nil
                }
            }
            BuiltinId::Equal => {
                if val_equal(&args[0], &args[1]) {
                    Val::Sym(SYM_T)
                } else {
                    Val::Nil
                }
            }
            BuiltinId::StringAppend => {
                let mut out = String::new();
                for a in args {
                    if let Val::Str(s) = a {
                        out.push_str(s);
                    } else {
                        panic!("string-append expects strings");
                    }
                }
                Val::Str(Rc::from(out))
            }
            BuiltinId::NumberToString => match &args[0] {
                Val::Int(n) => Val::Str(Rc::from(n.to_string())),
                Val::BigInt(s) => Val::Str(Rc::clone(s)),
                _ => panic!("number-to-string expects number"),
            },
            BuiltinId::StringToNumber => match &args[0] {
                Val::Str(s) => match s.parse::<i64>() {
                    Ok(v) => Val::Int(v),
                    Err(_) => Val::BigInt(Rc::clone(s)),
                },
                _ => panic!("string-to-number expects string"),
            },
            BuiltinId::StringLength => match &args[0] {
                Val::Str(s) => Val::Int(s.len() as i64),
                _ => panic!("string-length expects string"),
            },
            BuiltinId::StringRef => match (&args[0], &args[1]) {
                (Val::Str(s), Val::Int(i)) => {
                    let b = s.as_bytes()[*i as usize];
                    let ch = (b as char).to_string();
                    Val::Str(Rc::from(ch))
                }
                _ => panic!("string-ref expects string and int"),
            },
            BuiltinId::Substring => match (&args[0], &args[1], &args[2]) {
                (Val::Str(s), Val::Int(a), Val::Int(b)) => {
                    Val::Str(Rc::from(&s[*a as usize..*b as usize]))
                }
                _ => panic!("substring expects string and two ints"),
            },
            BuiltinId::StringDowncase => match &args[0] {
                Val::Str(s) => Val::Str(Rc::from(s.to_ascii_lowercase())),
                _ => panic!("string-downcase expects string"),
            },
            BuiltinId::CharCode => match &args[0] {
                Val::Str(s) => Val::Int(s.as_bytes()[0] as i64),
                _ => panic!("char-code expects string"),
            },
            BuiltinId::SymbolToString => match &args[0] {
                Val::Sym(id) => Val::Str(Rc::from(self.interner.name(*id))),
                Val::Nil => Val::Str(Rc::from("nil")),
                _ => panic!("symbol-to-string expects symbol"),
            },
            BuiltinId::StringToSymbol => match &args[0] {
                Val::Str(s) => {
                    let low = s.to_ascii_lowercase();
                    if low == "nil" {
                        Val::Nil
                    } else {
                        Val::Sym(self.interner.intern(&low))
                    }
                }
                _ => panic!("string-to-symbol expects string"),
            },
            BuiltinId::MakeMap => Val::Map(PersistentMap::new()),
            BuiltinId::MapGet => match &args[0] {
                Val::Map(m) => m.get(&MapKey::from_val(&args[1])),
                _ => panic!("map-get expects map"),
            },
            BuiltinId::MapPut => match &args[0] {
                Val::Map(m) => Val::Map(m.put(MapKey::from_val(&args[1]), args[2].clone())),
                _ => panic!("map-put expects map"),
            },
            BuiltinId::MapDel => match &args[0] {
                Val::Map(m) => Val::Map(m.del(&MapKey::from_val(&args[1]))),
                _ => panic!("map-del expects map"),
            },
            BuiltinId::MapHas => match &args[0] {
                Val::Map(m) => {
                    if m.has(&MapKey::from_val(&args[1])) {
                        Val::Sym(SYM_T)
                    } else {
                        Val::Nil
                    }
                }
                _ => panic!("map-has expects map"),
            },
            BuiltinId::MapLen => match &args[0] {
                Val::Map(m) => Val::Int(m.len() as i64),
                _ => panic!("map-len expects map"),
            },
            BuiltinId::MapKeys => match &args[0] {
                Val::Map(m) => m.keys(),
                _ => panic!("map-keys expects map"),
            },
            BuiltinId::Mapp => {
                if matches!(args[0], Val::Map(_)) {
                    Val::Sym(SYM_T)
                } else {
                    Val::Nil
                }
            }
            BuiltinId::VecNew => Val::Vec(Rc::new(RefCell::new(args.to_vec()))),
            BuiltinId::VecRef => match &args[0] {
                Val::Vec(v) => v.borrow()[args[1].as_int() as usize].clone(),
                _ => panic!("vec-ref expects vector"),
            },
            BuiltinId::VecSet => match &args[0] {
                Val::Vec(v) => {
                    v.borrow_mut()[args[1].as_int() as usize] = args[2].clone();
                    args[2].clone()
                }
                _ => panic!("vec-set expects vector"),
            },
            BuiltinId::VecLen => match &args[0] {
                Val::Vec(v) => Val::Int(v.borrow().len() as i64),
                _ => panic!("vec-len expects vector"),
            },
            BuiltinId::Vecp => {
                if matches!(args[0], Val::Vec(_)) {
                    Val::Sym(SYM_T)
                } else {
                    Val::Nil
                }
            }
            BuiltinId::Error => {
                let mut msg = String::new();
                if let Some(a) = args.first() {
                    format_val(a, &self.interner, &mut msg);
                }
                panic!("Lisp error: {}", msg);
            }
        }
    }

    fn eval_node(&mut self, node_ptr: *const Node, mut env: Option<Rc<EnvFrame>>) -> Val {
        let mut cur_ptr = node_ptr;
        loop {
            // SAFETY: `self.funcs` is never mutated during evaluation, so all `*const Node`
            // pointers inside `self.funcs` remain valid for the entire duration of `eval_node`.
            let node: &Node = unsafe { &*cur_ptr };
            match node {
                Node::Lit(v) => return v.clone(),
                Node::Local(depth, slot) => return Self::get_local(&env, *depth, *slot),
                Node::Global(sym) => {
                    return self.globals.get(sym).cloned().unwrap_or_else(|| {
                        panic!("Unbound variable: {}", self.interner.name(*sym))
                    });
                }
                Node::If(test, then_br, else_br) => {
                    let cond = self.eval_node(&**test as *const Node, env.clone());
                    cur_ptr = if cond.is_truthy() {
                        &**then_br as *const Node
                    } else {
                        &**else_br as *const Node
                    };
                }
                Node::Let(inits, body) => {
                    let mut slots = Vec::with_capacity(inits.len());
                    for init in inits {
                        slots.push(self.eval_node(init as *const Node, env.clone()));
                    }
                    env = Some(Rc::new(EnvFrame { slots, parent: env }));
                    cur_ptr = &**body as *const Node;
                }
                Node::And(exprs) => {
                    if exprs.is_empty() {
                        return Val::Sym(SYM_T);
                    }
                    let last = exprs.len() - 1;
                    for e in &exprs[..last] {
                        let v = self.eval_node(e as *const Node, env.clone());
                        if !v.is_truthy() {
                            return Val::Nil;
                        }
                    }
                    cur_ptr = &exprs[last] as *const Node;
                }
                Node::Or(exprs) => {
                    if exprs.is_empty() {
                        return Val::Nil;
                    }
                    let last = exprs.len() - 1;
                    for e in &exprs[..last] {
                        let v = self.eval_node(e as *const Node, env.clone());
                        if v.is_truthy() {
                            return v;
                        }
                    }
                    cur_ptr = &exprs[last] as *const Node;
                }
                Node::Cond(clauses) => {
                    let mut matched: Option<*const Node> = None;
                    for (test, body) in clauses {
                        let v = self.eval_node(test as *const Node, env.clone());
                        if v.is_truthy() {
                            if let Some(b) = body {
                                matched = Some(b as *const Node);
                                break;
                            } else {
                                return v;
                            }
                        }
                    }
                    if let Some(bptr) = matched {
                        cur_ptr = bptr;
                    } else {
                        return Val::Nil;
                    }
                }
                Node::Progn(exprs) => {
                    if exprs.is_empty() {
                        return Val::Nil;
                    }
                    let last = exprs.len() - 1;
                    for e in &exprs[..last] {
                        let _ = self.eval_node(e as *const Node, env.clone());
                    }
                    cur_ptr = &exprs[last] as *const Node;
                }
                Node::MakeClosure(fn_id) => {
                    return Val::Closure(Rc::new(ClosureData {
                        fn_id: *fn_id,
                        env,
                    }));
                }
                Node::CallBuiltin(bid, args) => match args.len() {
                    0 => return self.apply_builtin(*bid, &[]),
                    1 => {
                        let a0 = self.eval_node(&args[0] as *const Node, env.clone());
                        return self.apply_builtin(*bid, &[a0]);
                    }
                    2 => {
                        let a0 = self.eval_node(&args[0] as *const Node, env.clone());
                        let a1 = self.eval_node(&args[1] as *const Node, env.clone());
                        return self.apply_builtin(*bid, &[a0, a1]);
                    }
                    3 => {
                        let a0 = self.eval_node(&args[0] as *const Node, env.clone());
                        let a1 = self.eval_node(&args[1] as *const Node, env.clone());
                        let a2 = self.eval_node(&args[2] as *const Node, env.clone());
                        return self.apply_builtin(*bid, &[a0, a1, a2]);
                    }
                    4 => {
                        let a0 = self.eval_node(&args[0] as *const Node, env.clone());
                        let a1 = self.eval_node(&args[1] as *const Node, env.clone());
                        let a2 = self.eval_node(&args[2] as *const Node, env.clone());
                        let a3 = self.eval_node(&args[3] as *const Node, env.clone());
                        return self.apply_builtin(*bid, &[a0, a1, a2, a3]);
                    }
                    _ => {
                        let mut vals = Vec::with_capacity(args.len());
                        for a in args {
                            vals.push(self.eval_node(a as *const Node, env.clone()));
                        }
                        return self.apply_builtin(*bid, &vals);
                    }
                },
                Node::CallUser(fid, args) => {
                    if args.len() <= 4 {
                        let mut buf = [Val::Nil, Val::Nil, Val::Nil, Val::Nil];
                        for (i, a) in args.iter().enumerate() {
                            buf[i] = self.eval_node(a as *const Node, env.clone());
                        }
                        let fdef = &self.funcs[*fid];
                        debug_assert_eq!(fdef.arity, args.len());
                        if let Some(ref mut env_rc) = env {
                            if let Some(frame) = Rc::get_mut(env_rc) {
                                frame.parent = None;
                                frame.slots.clear();
                                for item in buf.iter_mut().take(args.len()) {
                                    frame.slots.push(std::mem::replace(item, Val::Nil));
                                }
                                cur_ptr = &fdef.body as *const Node;
                                continue;
                            }
                        }
                        let mut slots = Vec::with_capacity(args.len());
                        for item in buf.iter_mut().take(args.len()) {
                            slots.push(std::mem::replace(item, Val::Nil));
                        }
                        env = Some(Rc::new(EnvFrame {
                            slots,
                            parent: None,
                        }));
                        cur_ptr = &fdef.body as *const Node;
                        continue;
                    }
                    let mut vals = Vec::with_capacity(args.len());
                    for a in args {
                        vals.push(self.eval_node(a as *const Node, env.clone()));
                    }
                    let fdef = &self.funcs[*fid];
                    debug_assert_eq!(fdef.arity, vals.len());
                    if let Some(ref mut env_rc) = env {
                        if let Some(frame) = Rc::get_mut(env_rc) {
                            frame.parent = None;
                            frame.slots = vals;
                            cur_ptr = &fdef.body as *const Node;
                            continue;
                        }
                    }
                    env = Some(Rc::new(EnvFrame {
                        slots: vals,
                        parent: None,
                    }));
                    cur_ptr = &fdef.body as *const Node;
                }
                Node::Funcall(callee_node, args) | Node::CallDyn(callee_node, args) => {
                    let callee = self.eval_node(&**callee_node as *const Node, env.clone());
                    let mut vals = Vec::with_capacity(args.len());
                    for a in args {
                        vals.push(self.eval_node(a as *const Node, env.clone()));
                    }
                    match callee {
                        Val::Builtin(bid) => return self.apply_builtin(bid, &vals),
                        Val::UserFn(fid) => {
                            let fdef = &self.funcs[fid];
                            env = Some(Rc::new(EnvFrame {
                                slots: vals,
                                parent: None,
                            }));
                            cur_ptr = &fdef.body as *const Node;
                        }
                        Val::Closure(cl) => {
                            let fdef = &self.funcs[cl.fn_id];
                            env = Some(Rc::new(EnvFrame {
                                slots: vals,
                                parent: cl.env.clone(),
                            }));
                            cur_ptr = &fdef.body as *const Node;
                        }
                        _ => panic!("Attempted to call non-function"),
                    }
                }
                Node::Apply(callee_node, args) => {
                    let callee = self.eval_node(&**callee_node as *const Node, env.clone());
                    let mut vals = Vec::new();
                    if !args.is_empty() {
                        let last = args.len() - 1;
                        for a in &args[..last] {
                            vals.push(self.eval_node(a as *const Node, env.clone()));
                        }
                        let tail = self.eval_node(&args[last] as *const Node, env.clone());
                        let mut cur = &tail;
                        while let Val::Cons(p) = cur {
                            vals.push(p.0.clone());
                            cur = &p.1;
                        }
                    }
                    match callee {
                        Val::Builtin(bid) => return self.apply_builtin(bid, &vals),
                        Val::UserFn(fid) => {
                            let fdef = &self.funcs[fid];
                            env = Some(Rc::new(EnvFrame {
                                slots: vals,
                                parent: None,
                            }));
                            cur_ptr = &fdef.body as *const Node;
                        }
                        Val::Closure(cl) => {
                            let fdef = &self.funcs[cl.fn_id];
                            env = Some(Rc::new(EnvFrame {
                                slots: vals,
                                parent: cl.env.clone(),
                            }));
                            cur_ptr = &fdef.body as *const Node;
                        }
                        _ => panic!("Attempted to apply non-function"),
                    }
                }
            }
        }
    }
}

fn run_eval_symbolic(path: &str) {
    let src = fs::read_to_string(path).unwrap_or_else(|e| {
        eprintln!("Failed to read {}: {}", path, e);
        process::exit(1);
    });
    let mut interner = SymInterner::new();
    let forms = parse_lisp(&src, &mut interner).unwrap_or_else(|e| {
        eprintln!("Parse error in {}: {}", path, e);
        process::exit(1);
    });

    let bench_main_sym = interner.intern("bench-main");
    let mut compiler = Compiler::new(&mut interner);

    // Pass 1: register all top-level defun names and reserve function IDs.
    let mut defun_forms: Vec<(usize, Vec<SymId>, &[Expr])> = Vec::new();
    let mut defvar_forms: Vec<(SymId, &Expr)> = Vec::new();
    for f in &forms {
        if let Expr::List(xs) = f {
            if xs.len() >= 4 {
                if let (Expr::Sym(h), Expr::Sym(name)) = (&xs[0], &xs[1]) {
                    if *h == SYM_DEFUN || *h == SYM_DEFUN_LOCAL {
                        let mut params = Vec::new();
                        if let Expr::List(ps) = &xs[2] {
                            for p in ps {
                                if let Expr::Sym(pid) = *p {
                                    params.push(pid);
                                }
                            }
                        }
                        let fid = compiler.funcs.len();
                        compiler.defun_ids.insert(*name, fid);
                        compiler.funcs.push(FnDef {
                            arity: params.len(),
                            body: Node::Lit(Val::Nil),
                        });
                        defun_forms.push((fid, params, &xs[3..]));
                        continue;
                    }
                }
            }
            if xs.len() >= 3 {
                if let (Expr::Sym(h), Expr::Sym(name)) = (&xs[0], &xs[1]) {
                    if *h == SYM_DEFVAR {
                        defvar_forms.push((*name, &xs[2]));
                    }
                }
            }
        }
    }

    // Pass 2: compile all defun bodies.
    let mut scopes = Vec::new();
    for (fid, params, bodies) in defun_forms {
        scopes.clear();
        scopes.push(params);
        let body = compiler.compile_body(bodies, &mut scopes);
        compiler.funcs[fid].body = body;
    }

    let mut compiled_defvars = Vec::with_capacity(defvar_forms.len());
    for (name, init_expr) in defvar_forms {
        scopes.clear();
        let node = compiler.compile_expr(init_expr, &mut scopes);
        compiled_defvars.push((name, node));
    }

    let bench_main_id = *compiler
        .defun_ids
        .get(&bench_main_sym)
        .expect("bench-main not defined");
    let funcs = compiler.funcs;

    let mut evaluator = Evaluator {
        interner,
        funcs,
        globals: HashMap::new(),
    };

    for (name, init_node) in &compiled_defvars {
        let val = evaluator.eval_node(init_node as *const Node, None);
        evaluator.globals.insert(*name, val);
    }

    let entry_ptr = &evaluator.funcs[bench_main_id].body as *const Node;
    let init_env = Some(Rc::new(EnvFrame {
        slots: Vec::new(),
        parent: None,
    }));
    let result = evaluator.eval_node(entry_ptr, init_env);
    let mut formatted = String::new();
    format_val(&result, &evaluator.interner, &mut formatted);
    println!("EVAL {}", formatted);
}

// ============================================================================
// 4. Workload 3: parallel-batch
// ============================================================================

const PARALLEL_FILES: &[&str] = &[
    "src/xa_ir_asm.aln",
    "src/xa_stdlib.aln",
    "src/xa_stdlib_embed.aln",
    "src/xa_air.aln",
    "src/xa_air_lower.aln",
    "src/xa_air_rt_w1_data.aln",
    "src/xa_be_x64.aln",
    "src/xa_be_a64.aln",
    "src/xa_comp_mac.aln",
    "src/xa_comp_traits.aln",
    "src/xa_comp_types.aln",
    "src/xa_comp_o2.aln",
    "src/xa_comp_caps.aln",
    "src/xa_comp_mod.aln",
    "tools/xa_cli.aln",
    "tools/xa_xao_linker.aln",
    "tools/xa_eval_ext.aln",
    "tools/xa_self_test.aln",
];

fn run_parallel_batch(repo_root: &str, workers: usize) {
    let root = Path::new(repo_root);
    let mut jobs: Vec<PathBuf> = Vec::with_capacity(PARALLEL_FILES.len() * 4);
    for _ in 0..4 {
        for &rel in PARALLEL_FILES {
            jobs.push(root.join(rel));
        }
    }
    let total_files = jobs.len();
    let num_workers = workers.max(1).min(total_files);
    let next_idx = AtomicUsize::new(0);

    let (total_defuns, total_forms, total_nodes) = thread::scope(|s| {
        let mut handles = Vec::with_capacity(num_workers);
        for _ in 0..num_workers {
            let jobs_ref = &jobs;
            let next_ref = &next_idx;
            handles.push(s.spawn(move || {
                let mut d_sum = 0usize;
                let mut f_sum = 0usize;
                let mut n_sum = 0usize;
                loop {
                    let idx = next_ref.fetch_add(1, Ordering::Relaxed);
                    if idx >= jobs_ref.len() {
                        break;
                    }
                    let path = &jobs_ref[idx];
                    let src = fs::read_to_string(path).unwrap_or_else(|e| {
                        panic!("Failed to read {}: {}", path.display(), e);
                    });
                    let mut interner = SymInterner::new();
                    let forms = parse_lisp(&src, &mut interner).unwrap_or_else(|e| {
                        panic!("Parse error in {}: {}", path.display(), e);
                    });
                    let (d, f, n) = count_forms_summary(&forms);
                    d_sum += d;
                    f_sum += f;
                    n_sum += n;
                }
                (d_sum, f_sum, n_sum)
            }));
        }
        let mut td = 0usize;
        let mut tf = 0usize;
        let mut tn = 0usize;
        for h in handles {
            let (d, f, n) = h.join().expect("Worker thread panicked");
            td += d;
            tf += f;
            tn += n;
        }
        (td, tf, tn)
    });

    println!(
        "PAR files={} defuns={} forms={} nodes={}",
        total_files, total_defuns, total_forms, total_nodes
    );
}

// ============================================================================
// 5. Workload 4: live-codegen (cdylib via rustc -O + dlopen/dlsym)
// ============================================================================

const RTLD_NOW: c_int = 2;

#[link(name = "dl")]
extern "C" {
    fn dlopen(filename: *const c_char, flag: c_int) -> *mut c_void;
    fn dlsym(handle: *mut c_void, symbol: *const c_char) -> *mut c_void;
    fn dlclose(handle: *mut c_void) -> c_int;
}

fn find_rustc() -> PathBuf {
    if let Some(path_var) = env::var_os("PATH") {
        for dir in env::split_paths(&path_var) {
            let cand = dir.join("rustc");
            if cand.is_file() {
                return cand;
            }
        }
    }
    if let Some(home) = env::var_os("HOME") {
        let cand = PathBuf::from(home).join(".cargo").join("bin").join("rustc");
        if cand.is_file() {
            return cand;
        }
    }
    PathBuf::from("rustc")
}

fn run_live_codegen(n_funcs: i64, iters: i64) {
    let rustc_bin = find_rustc();
    let pid = process::id();
    let mut checksum: i64 = 0;

    for k in 0..n_funcs {
        let fn_name = format!("gen_fn_{}", k);
        let rs_path = format!("/tmp/ma_rs_gen_{}_{}.rs", pid, k);
        let so_path = format!("/tmp/ma_rs_gen_{}_{}.so", pid, k);

        let code = format!(
            "#[no_mangle]\n\
             pub extern \"C\" fn {name}(n: i64) -> i64 {{\n\
                 let mut acc: i64 = {k} + 7;\n\
                 let m: i64 = {k} * 7 + 13;\n\
                 let c: i64 = {k} * 11 + 31;\n\
                 let d: i64 = {k} + 3;\n\
                 let mut i: i64 = 0;\n\
                 while i < n {{\n\
                     if acc % d == 0 {{\n\
                         acc = (acc * m + c + i * 3) % 1048576;\n\
                     }} else {{\n\
                         acc = (acc * (m + 2) + c + i) % 1048576;\n\
                     }}\n\
                     i += 1;\n\
                 }}\n\
                 acc\n\
             }}\n",
            name = fn_name,
            k = k
        );

        fs::write(&rs_path, &code).unwrap_or_else(|e| {
            eprintln!("Failed to write {}: {}", rs_path, e);
            process::exit(1);
        });

        let status = Command::new(&rustc_bin)
            .arg("-O")
            .arg("--crate-type")
            .arg("cdylib")
            .arg(&rs_path)
            .arg("-o")
            .arg(&so_path)
            .status()
            .unwrap_or_else(|e| {
                let _ = fs::remove_file(&rs_path);
                eprintln!("Failed to spawn {}: {}", rustc_bin.display(), e);
                process::exit(1);
            });

        if !status.success() {
            let _ = fs::remove_file(&rs_path);
            let _ = fs::remove_file(&so_path);
            eprintln!("rustc failed for {} with status {}", rs_path, status);
            process::exit(1);
        }

        let c_so = CString::new(so_path.as_str()).unwrap();
        let c_sym = CString::new(fn_name.as_str()).unwrap();

        let val = unsafe {
            let handle = dlopen(c_so.as_ptr(), RTLD_NOW);
            if handle.is_null() {
                let _ = fs::remove_file(&rs_path);
                let _ = fs::remove_file(&so_path);
                eprintln!("dlopen failed for {}", so_path);
                process::exit(1);
            }
            let sym = dlsym(handle, c_sym.as_ptr());
            if sym.is_null() {
                dlclose(handle);
                let _ = fs::remove_file(&rs_path);
                let _ = fs::remove_file(&so_path);
                eprintln!("dlsym failed for {}", fn_name);
                process::exit(1);
            }
            let func: extern "C" fn(i64) -> i64 = std::mem::transmute(sym);
            let res = func(iters);
            dlclose(handle);
            res
        };

        let _ = fs::remove_file(&rs_path);
        let _ = fs::remove_file(&so_path);
        checksum += val;
    }

    println!("CODEGEN n={} checksum={}", n_funcs, checksum);
}

// ============================================================================
// 6. CLI Entrypoint
// ============================================================================

fn main() {
    let args: Vec<String> = env::args().collect();
    if args.len() < 2 {
        eprintln!(
            "Usage: {} <parse-audit|eval-symbolic|parallel-batch|live-codegen> ...",
            args[0]
        );
        process::exit(1);
    }

    match args[1].as_str() {
        "parse-audit" => {
            if args.len() < 3 {
                eprintln!("Usage: {} parse-audit <aln-file>", args[0]);
                process::exit(1);
            }
            run_parse_audit(&args[2]);
        }
        "eval-symbolic" => {
            if args.len() < 3 {
                eprintln!("Usage: {} eval-symbolic <aln-file>", args[0]);
                process::exit(1);
            }
            run_eval_symbolic(&args[2]);
        }
        "parallel-batch" => {
            if args.len() < 4 {
                eprintln!("Usage: {} parallel-batch <repo-root> <workers>", args[0]);
                process::exit(1);
            }
            let workers: usize = args[3].parse().unwrap_or_else(|_| {
                eprintln!("Invalid workers count: {}", args[3]);
                process::exit(1);
            });
            run_parallel_batch(&args[2], workers);
        }
        "live-codegen" => {
            if args.len() < 4 {
                eprintln!("Usage: {} live-codegen <n-funcs> <iters-per-func>", args[0]);
                process::exit(1);
            }
            let n_funcs: i64 = args[2].parse().unwrap_or_else(|_| {
                eprintln!("Invalid n-funcs: {}", args[2]);
                process::exit(1);
            });
            let iters: i64 = args[3].parse().unwrap_or_else(|_| {
                eprintln!("Invalid iters-per-func: {}", args[3]);
                process::exit(1);
            });
            run_live_codegen(n_funcs, iters);
        }
        other => {
            eprintln!("Unknown subcommand: {}", other);
            process::exit(1);
        }
    }
}
