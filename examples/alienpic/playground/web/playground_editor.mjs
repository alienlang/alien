// examples/alienpic/playground/web/playground_editor.mjs
// Zero-dependency syntax-highlighted Alien (.aln) & SQL code editor (Profile B CSP, zero innerHTML).

const ALIEN_KW = new Set([
  "def", "def-", "struct", "data", "let", "let*", "if", "cond", "case", "match",
  "lambda", "progn", "and", "or", "not", "caps", "config", "route", "html-route",
  "import", "module", "export", "t", "nil",
]);

const SQL_KW = new Set([
  "select", "from", "where", "order", "by", "asc", "desc", "limit", "and", "or",
  "insert", "into", "values", "update", "set", "delete", "show", "tables", "like",
  "true", "false", "null",
]);

function mkSpan(doc, cls, text) {
  const s = doc.createElement("span");
  if (cls) s.className = cls;
  s.textContent = text;
  return s;
}

/** Tokenize Alien S-expression or SQL code into safe DOM nodes (zero innerHTML). */
export function highlightInto(doc, codeEl, text, lang = "aln") {
  const frag = doc.createDocumentFragment();
  const n = text.length;
  let i = 0;
  const push = (cls, s) => frag.appendChild(cls ? mkSpan(doc, cls, s) : doc.createTextNode(s));

  while (i < n) {
    const ch = text[i];
    if (lang === "aln" && ch === ";") {
      const nl = text.indexOf("\n", i);
      const end = nl < 0 ? n : nl;
      push("tok-cmt", text.slice(i, end));
      i = end;
      continue;
    }
    if (lang === "sql" && ch === "-" && text[i + 1] === "-") {
      const nl = text.indexOf("\n", i);
      const end = nl < 0 ? n : nl;
      push("tok-cmt", text.slice(i, end));
      i = end;
      continue;
    }
    if ((lang === "aln" && ch === "\"") || (lang === "sql" && ch === "'")) {
      const q = ch;
      let j = i + 1;
      while (j < n) {
        if (lang === "aln" && text[j] === "\\") { j += 2; continue; }
        if (lang === "sql" && text[j] === "'" && text[j + 1] === "'") { j += 2; continue; }
        if (text[j] === q) { j++; break; }
        j++;
      }
      push("tok-str", text.slice(i, j));
      i = j;
      continue;
    }
    if (ch === "(" || ch === ")") {
      push("tok-par", ch);
      i++;
      continue;
    }
    if (lang === "aln" && ch === ":" && /[a-zA-Z0-9_-]/.test(text[i + 1] || "")) {
      let j = i + 1;
      while (j < n && /[a-zA-Z0-9_?!/-]/.test(text[j])) j++;
      push("tok-key", text.slice(i, j));
      i = j;
      continue;
    }
    if ((ch >= "0" && ch <= "9") || (ch === "-" && text[i + 1] >= "0" && text[i + 1] <= "9")) {
      let j = i + 1;
      while (j < n && /[0-9.]/.test(text[j])) j++;
      push("tok-num", text.slice(i, j));
      i = j;
      continue;
    }
    if (/[a-zA-Z_@*+/<>=!?]/.test(ch)) {
      let j = i + 1;
      while (j < n && /[a-zA-Z0-9_?!*+/<>=:.-]/.test(text[j])) j++;
      const word = text.slice(i, j);
      if (lang === "sql") {
        push(SQL_KW.has(word.toLowerCase()) ? "tok-kw" : "", word);
      } else {
        const prev = text[i - 1];
        if (ALIEN_KW.has(word)) push("tok-kw", word);
        else if (prev === "(") push("tok-fn", word);
        else push("", word);
      }
      i = j;
      continue;
    }
    push("", ch);
    i++;
  }
  frag.appendChild(doc.createTextNode("\n"));
  codeEl.replaceChildren(frag);
}

/** Interactive presets showcasing live UI, Backend, and SQL editing in the browser. */
export function buildPresets(defaultUiSrc, defaultBackendSrc) {
  const defaultSql = [
    "-- Interactive AlienDB SQL Console (ACID MVCC + ADBW v1 WAL)",
    "-- Press Ctrl/Cmd+Enter to run! Try SELECT, INSERT, UPDATE, DELETE, SHOW TABLES.",
    "SELECT id, world, author, likes, caption FROM posts ORDER BY likes DESC LIMIT 10;",
  ].join("\n");

  const cyberpunkUi = defaultUiSrc
    .replace("\"AlienPic Live\"", "\"NEON::ALIENPIC\"")
    .replace("(vec 185273343 253176575 353835263 -1 -1768443905 505294079 343998719 -518174465)",
      "(vec 100991487 235609599 302916607 -1 -809464321 672551935 16766719 -65281)")
    .replace("\"LIKED!\"", "\"⚡ BOOSTED!\"");

  const superLikesBackend = defaultBackendSrc
    .replace("(config :like-step 1)", "(config :like-step 10)")
    .replace("(config :default-sort \"newest\")", "(config :default-sort \"top-likes\")")
    .replace("(config :caption-prefix \"\")", "(config :caption-prefix \"[TOP] \")");

  const authRouteBackend = defaultBackendSrc
    .replace("(config :require-auth nil)", "(config :require-auth t)")
    .replace("(config :site-title \"AlienPic: Full-Stack Wasm\")",
      "(config :site-title \"AlienPic (JWT + CSRF Enforced)\")") +
    "\n;; Added live custom telemetry route:\n" +
    "(route \"GET\" \"/api/leaderboard\"\n" +
    "  (json-obj \"mode\" \"auth-enforced\" \"total_posts\" (db-count \"posts\") \"total_likes\" (db-total-likes) \"tx\" (db-tx)))\n";

  const sqlBoost = [
    "-- Live AlienDB DML: insert a new expedition post and watch AlienPic refresh immediately!",
    "INSERT INTO posts VALUES (99, 'Europa', '@explorer', 'Live SQL Expedition over Europa Ice Crust!', 'photo_4', 999, 1796539999);",
  ].join("\n");

  return {
    default: { tab: "ui", ui: defaultUiSrc, backend: defaultBackendSrc, sql: defaultSql },
    cyberpunk: { tab: "ui", ui: cyberpunkUi, backend: defaultBackendSrc, sql: defaultSql },
    superlikes: { tab: "backend", ui: defaultUiSrc, backend: superLikesBackend, sql: defaultSql },
    auth_route: { tab: "backend", ui: defaultUiSrc, backend: authRouteBackend, sql: defaultSql, testPath: "/api/leaderboard" },
    sql_boost: { tab: "sql", ui: defaultUiSrc, backend: defaultBackendSrc, sql: sqlBoost },
  };
}

/** Wire up the code editor textarea, syntax highlight overlay, line gutter, and hotkeys. */
export function createCodeEditor({ doc, textarea, highlightEl, highlightCodeEl, gutterEl, onRun, onChange }) {
  let lang = "aln";
  let timer = null;

  function render() {
    const val = textarea.value;
    highlightInto(doc, highlightCodeEl, val, lang);
    const lines = val.split("\n").length;
    let nums = "";
    for (let i = 1; i <= lines; i++) nums += i + "\n";
    gutterEl.textContent = nums;
  }

  function syncScroll() {
    highlightEl.scrollTop = textarea.scrollTop;
    highlightEl.scrollLeft = textarea.scrollLeft;
    gutterEl.scrollTop = textarea.scrollTop;
  }

  textarea.addEventListener("scroll", syncScroll);
  textarea.addEventListener("input", () => {
    render();
    clearTimeout(timer);
    timer = setTimeout(() => onChange?.(textarea.value), 350);
  });

  textarea.addEventListener("keydown", (ev) => {
    if ((ev.ctrlKey || ev.metaKey) && ev.key === "Enter") {
      ev.preventDefault();
      clearTimeout(timer);
      onRun?.(textarea.value);
      return;
    }
    if (ev.key === "Tab") {
      ev.preventDefault();
      const s = textarea.selectionStart;
      const e = textarea.selectionEnd;
      textarea.value = textarea.value.slice(0, s) + "  " + textarea.value.slice(e);
      textarea.selectionStart = textarea.selectionEnd = s + 2;
      render();
      clearTimeout(timer);
      timer = setTimeout(() => onChange?.(textarea.value), 350);
    }
  });

  return {
    setValue(text, newLang = lang) {
      lang = newLang;
      textarea.value = text;
      render();
      syncScroll();
    },
    getValue: () => textarea.value,
  };
}
