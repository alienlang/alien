// examples/alienpic/playground/web/playground_editor.mjs
// Zero-dependency syntax-highlighted Alien (.aln) & SQL-99 code editor (Profile B CSP, zero innerHTML).

const ALIEN_KW = new Set([
  "def", "def-", "struct", "data", "let", "let*", "if", "cond", "case", "match",
  "lambda", "progn", "and", "or", "not", "caps", "config", "route", "html-route",
  "model", "training", "features", "import", "module", "export", "t", "nil",
]);

const SQL_KW = new Set([
  "select", "from", "where", "join", "inner", "left", "on", "group", "having",
  "order", "by", "asc", "desc", "limit", "offset", "as", "and", "or", "not",
  "count", "sum", "avg", "min", "max", "distinct", "case", "when", "then", "else", "end",
  "insert", "into", "values", "update", "set", "delete", "show", "tables", "like",
  "true", "false", "null", "is", "in", "between",
]);

function mkSpan(doc, cls, text) {
  const s = doc.createElement("span");
  if (cls) s.className = cls;
  s.textContent = text;
  return s;
}

/** Tokenize Alien S-expression or SQL-99 code into safe DOM nodes (zero innerHTML). */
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

/** Analytical SQL-99 Warehouse presets (all pass pre-execution AST + DwPlan guards). */
export const WAREHOUSE_PRESETS = {
  funnel: [
    "-- AlienDW SQL-99: World Conversion Funnel (ALNDW1 columnar scan + HashAgg)",
    "SELECT creator_world, COUNT(*) AS exposures, SUM(engaged) AS engaged_cnt,",
    "       SUM(saved) AS saved_cnt, SUM(future_viral) AS viral_24h",
    "FROM engagement_events",
    "GROUP BY creator_world",
    "ORDER BY exposures DESC",
    "LIMIT 6;",
  ].join("\n"),
  events: [
    "-- AlienDW SQL-99: Latest Engagement Exposures + Live OLTP Deltas",
    "SELECT event_id, user_id, post_id, creator_world, event_type, engaged, saved, ts_sec",
    "FROM engagement_events",
    "ORDER BY ts_sec DESC",
    "LIMIT 25;",
  ].join("\n"),
  devices: [
    "-- AlienDW SQL-99: Account Activity by Device & Event Type",
    "SELECT device, event_type, COUNT(*) AS events, AVG(session_sec) AS avg_sec",
    "FROM account_events",
    "GROUP BY device, event_type",
    "ORDER BY events DESC",
    "LIMIT 16;",
  ].join("\n"),
  top_users: [
    "-- AlienDW SQL-99: Star-Schema Equi-Join (engagement_events JOIN users_dim)",
    "SELECT u.handle, u.home_world, COUNT(*) AS exposures, SUM(e.engaged) AS engaged_cnt",
    "FROM engagement_events e",
    "JOIN users_dim u ON e.user_id = u.user_id",
    "GROUP BY u.handle, u.home_world",
    "ORDER BY engaged_cnt DESC",
    "LIMIT 15;",
  ].join("\n"),
};

/** Interactive OLTP SQL presets for AlienDB. */
export const DB_PRESETS = {
  summary: [
    "-- AlienDB OLTP SQL Console (ACID MVCC + ADBW v1 WAL)",
    "SELECT world, COUNT(*) AS posts, SUM(likes) AS total_likes FROM posts GROUP BY world ORDER BY total_likes DESC;",
  ].join("\n"),
  top_posts: [
    "-- Interactive AlienDB SQL Console (ACID MVCC + ADBW v1 WAL)",
    "-- Press Ctrl/Cmd+Enter to run! Try SELECT, INSERT, UPDATE, DELETE, SHOW TABLES.",
    "SELECT id, world, author, likes, caption FROM posts ORDER BY likes DESC LIMIT 10;",
  ].join("\n"),
  recent_comments: [
    "-- Latest AlienDB comments table rows",
    "SELECT id, post_id, author, body FROM comments ORDER BY id DESC LIMIT 15;",
  ].join("\n"),
};

/** Interactive presets showcasing Web, DB, Warehouse, and ML live editing in the browser. */
export function buildPresets(defaultUiSrc, defaultBackendSrc, defaultModelSrc = "") {
  const defaultSql = DB_PRESETS.top_posts;
  const defaultWhSql = WAREHOUSE_PRESETS.funnel;

  const cyberpunkUi = defaultUiSrc
    .replace("\"AlienPic Live\"", "\"NEON::ALIENPIC\"")
    .replace("(vec 185273343 286803967 371209215 -251658241 -1801207809 505294079 347645695 259419903)",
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

  const mlViralRank = defaultBackendSrc.replace("(config :ml-rank-mode \"off\")", "(config :ml-rank-mode \"virality\")");
  const linearModelSrc = defaultModelSrc
    ? defaultModelSrc.replace(':arch "dcnv2"', ':arch "linear"').replace("(:hidden-dims (12 6))", "(:hidden-dims ())").replace(":lr 0.035", ":lr 0.05")
    : defaultModelSrc;

  return {
    default: { tab: "ui", ui: defaultUiSrc, backend: defaultBackendSrc, sql: defaultSql, wh: defaultWhSql, ml: defaultModelSrc },
    cyberpunk: { tab: "ui", ui: cyberpunkUi, backend: defaultBackendSrc, sql: defaultSql, wh: defaultWhSql, ml: defaultModelSrc },
    superlikes: { tab: "backend", ui: defaultUiSrc, backend: superLikesBackend, sql: defaultSql, wh: defaultWhSql, ml: defaultModelSrc },
    auth_route: { tab: "backend", ui: defaultUiSrc, backend: authRouteBackend, sql: defaultSql, wh: defaultWhSql, ml: defaultModelSrc, testPath: "/api/leaderboard" },
    sql_boost: { tab: "sql", ui: defaultUiSrc, backend: defaultBackendSrc, sql: sqlBoost, wh: defaultWhSql, ml: defaultModelSrc },
    wh_join: { tab: "wh", ui: defaultUiSrc, backend: defaultBackendSrc, sql: defaultSql, wh: WAREHOUSE_PRESETS.top_users, ml: defaultModelSrc },
    ml_virality: { tab: "ml", ui: defaultUiSrc, backend: mlViralRank, sql: defaultSql, wh: defaultWhSql, ml: defaultModelSrc, mlMode: "virality" },
    ml_linear: { tab: "ml", ui: defaultUiSrc, backend: defaultBackendSrc, sql: defaultSql, wh: defaultWhSql, ml: linearModelSrc },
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
