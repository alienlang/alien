// examples/alienpic/playground/web/playground_editor.mjs
// Zero-dependency syntax-highlighted Alien (.aln) & AlienQL (AQL) code editor (Profile B CSP, zero innerHTML).

const ALIEN_KW = new Set([
  "def", "def-", "struct", "data", "let", "let*", "if", "cond", "case", "match",
  "lambda", "progn", "and", "or", "not", "caps", "config", "route", "html-route",
  "model", "training", "features", "import", "module", "export", "t", "nil",
  "query", "with", "union", "union-all", "intersect", "except",
  "tables", "render-sql", "render-ddl", "explain", "insert", "update", "delete",
  "inner", "left", "semi", "anti", "asc", "desc", "as", "col",
  "count", "count-distinct", "sum", "avg", "min", "max",
  "row-number", "rank", "dense-rank", "lag", "lead",
  "like", "ilike", "not-like", "not-ilike", "between", "in", "not-in",
  "is-null", "is-not-null", "true", "false", "null",
]);

function mkSpan(doc, cls, text) {
  const s = doc.createElement("span");
  if (cls) s.className = cls;
  s.textContent = text;
  return s;
}

/** Tokenize Alien (.aln) or AlienQL (AQL) S-expression code into safe DOM nodes (zero innerHTML). */
export function highlightInto(doc, codeEl, text, lang = "aln") {
  const frag = doc.createDocumentFragment();
  const n = text.length;
  let i = 0;
  const push = (cls, s) => frag.appendChild(cls ? mkSpan(doc, cls, s) : doc.createTextNode(s));

  while (i < n) {
    const ch = text[i];
    if (ch === ";") {
      const nl = text.indexOf("\n", i);
      const end = nl < 0 ? n : nl;
      push("tok-cmt", text.slice(i, end));
      i = end;
      continue;
    }
    if (ch === "\"") {
      let j = i + 1;
      while (j < n) {
        if (text[j] === "\\") { j += 2; continue; }
        if (text[j] === "\"") { j++; break; }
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
    if (ch === ":" && /[a-zA-Z0-9_-]/.test(text[i + 1] || "")) {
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
      const prev = text[i - 1];
      if (ALIEN_KW.has(word.toLowerCase())) push("tok-kw", word);
      else if (prev === "(") push("tok-fn", word);
      else push("", word);
      i = j;
      continue;
    }
    push("", ch);
    i++;
  }
  frag.appendChild(doc.createTextNode("\n"));
  codeEl.replaceChildren(frag);
}

/** Analytical Wave 9 AlienQL (AQL) Warehouse presets (all pass pre-execution AQL + DwPlan guards on 2.2K & 50.2K packs). */
export const WAREHOUSE_PRESETS = {
  funnel: [
    ";; AlienDW Wave 9 AlienQL (AQL): World Conversion Funnel (vectorized ALNDW1 scan + HashAgg)",
    "(query :from engagement_events",
    "       :group (creator_world)",
    "       :select ((as (count *) exposures)",
    "                (as (sum engaged) engaged_cnt)",
    "                (as (sum saved) saved_cnt)",
    "                (as (sum future_viral) viral_24h))",
    "       :order ((desc exposures))",
    "       :limit 6)",
  ].join("\n"),
  cte_window: [
    ";; AlienDW Wave 9 AlienQL (AQL): CTE + :having + Window RANK() + Export-Only SQL",
    "(with ((world_stats",
    "        (query :from engagement_events",
    "               :group (creator_world)",
    "               :having (> exposures 100)",
    "               :select ((as (count *) exposures)",
    "                        (as (sum engaged) engaged_cnt)",
    "                        (as (sum future_viral) viral_24h))",
    "               :limit 20)))",
    "  (query :from world_stats",
    "         :select (creator_world exposures engaged_cnt viral_24h)",
    "         :window ((as (rank :order ((desc engaged_cnt))) eng_rank))",
    "         :order ((asc eng_rank))))",
  ].join("\n"),
  events: [
    ";; AlienDW Wave 9 AlienQL (AQL): Latest Engagement Exposures + Live OLTP Deltas",
    "(query :from engagement_events",
    "       :select (event_id user_id post_id creator_world event_type engaged saved ts_sec)",
    "       :order ((desc ts_sec))",
    "       :limit 25)",
  ].join("\n"),
  devices: [
    ";; AlienDW Wave 9 AlienQL (AQL): Account Activity by Device & Event Type",
    "(query :from account_events",
    "       :group (device event_type)",
    "       :select ((as (count *) events)",
    "                (as (avg session_sec) avg_sec))",
    "       :order ((desc events))",
    "       :limit 16)",
  ].join("\n"),
  top_users: [
    ";; AlienDW Wave 9 AlienQL (AQL): Star-Schema Equi-Join (engagement_events JOIN users_dim)",
    "(query :from engagement_events",
    "       :join ((inner users_dim :on (= engagement_events.user_id users_dim.user_id)))",
    "       :group (handle home_world)",
    "       :select ((as (count *) exposures)",
    "                (as (sum engaged) engaged_cnt))",
    "       :order ((desc engaged_cnt))",
    "       :limit 15)",
  ].join("\n"),
};

/** Interactive OLTP AlienQL (AQL) presets for AlienDB (SQL execution removed; export via sql_render). */
export const DB_PRESETS = {
  summary: [
    ";; AlienDB OLTP AlienQL (AQL): Posts & Total Likes by World (db.aql + ADBW v1 WAL)",
    "(query :from posts",
    "       :group (world)",
    "       :select ((as (count *) posts)",
    "                (as (sum likes) total_likes))",
    "       :order ((desc total_likes)))",
  ].join("\n"),
  top_posts: [
    ";; Interactive AlienDB AlienQL (AQL) Console (ACID MVCC + db.aql + sql_render export)",
    ";; Press Ctrl/Cmd+Enter to run! Try (tables), (query ...), (render-sql :postgres ...), (insert ...), (update ...), (delete ...).",
    "(query :from posts",
    "       :select (id world author likes caption)",
    "       :order ((desc likes))",
    "       :limit 10)",
  ].join("\n"),
  recent_comments: [
    ";; Latest AlienDB comments table rows (AlienQL)",
    "(query :from comments",
    "       :select (id post_id author body)",
    "       :order ((desc id))",
    "       :limit 15)",
  ].join("\n"),
};

/** Interactive presets showcasing Web, DB (AQL), Warehouse (AQL), and ML live editing in the browser. */
export function buildPresets(defaultUiSrc, defaultBackendSrc, defaultModelSrc = "") {
  const defaultAql = DB_PRESETS.top_posts;
  const defaultWhAql = WAREHOUSE_PRESETS.funnel;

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

  const aqlBoost = [
    ";; Live AlienDB AlienQL DML: insert a new expedition post and watch AlienPic refresh immediately!",
    '(insert posts (99 "Europa" "@explorer" "Live AlienQL Expedition over Europa Ice Crust!" "photo_4" 999 1796539999))',
  ].join("\n");

  const mlViralRank = defaultBackendSrc.replace("(config :ml-rank-mode \"off\")", "(config :ml-rank-mode \"virality\")");
  const linearModelSrc = defaultModelSrc
    ? defaultModelSrc.replace(':arch "dcnv2"', ':arch "linear"').replace("(:hidden-dims (12 6))", "(:hidden-dims ())").replace(":lr 0.035", ":lr 0.05")
    : defaultModelSrc;

  return {
    default: { tab: "ui", ui: defaultUiSrc, backend: defaultBackendSrc, aql: defaultAql, wh: defaultWhAql, ml: defaultModelSrc },
    cyberpunk: { tab: "ui", ui: cyberpunkUi, backend: defaultBackendSrc, aql: defaultAql, wh: defaultWhAql, ml: defaultModelSrc },
    superlikes: { tab: "backend", ui: defaultUiSrc, backend: superLikesBackend, aql: defaultAql, wh: defaultWhAql, ml: defaultModelSrc },
    auth_route: { tab: "backend", ui: defaultUiSrc, backend: authRouteBackend, aql: defaultAql, wh: defaultWhAql, ml: defaultModelSrc, testPath: "/api/leaderboard" },
    aql_boost: { tab: "aql", ui: defaultUiSrc, backend: defaultBackendSrc, aql: aqlBoost, wh: defaultWhAql, ml: defaultModelSrc },
    wh_join: { tab: "wh", ui: defaultUiSrc, backend: defaultBackendSrc, aql: defaultAql, wh: WAREHOUSE_PRESETS.top_users, ml: defaultModelSrc },
    ml_virality: { tab: "ml", ui: defaultUiSrc, backend: mlViralRank, aql: defaultAql, wh: defaultWhAql, ml: defaultModelSrc, mlMode: "virality" },
    ml_linear: { tab: "ml", ui: defaultUiSrc, backend: defaultBackendSrc, aql: defaultAql, wh: defaultWhAql, ml: linearModelSrc },
  };
}

/** Wire up the code editor textarea, syntax highlight overlay, line gutter, and hotkeys. */
export function createCodeEditor({ doc, textarea, highlightEl, highlightCodeEl, gutterEl, readOnly = false, getContext = null, onInput = null, onRun, onChange }) {
  let lang = "aln";
  let timer = null;
  let isReadOnly = Boolean(readOnly);

  function applyReadOnlyAttr() {
    textarea.readOnly = isReadOnly;
    if (typeof textarea.setAttribute === "function") {
      textarea.setAttribute("aria-readonly", isReadOnly ? "true" : "false");
    }
  }
  applyReadOnlyAttr();

  function cancelPending() {
    if (timer !== null) {
      clearTimeout(timer);
      timer = null;
    }
  }

  function scheduleChange() {
    if (isReadOnly) return;
    cancelPending();
    const snapVal = textarea.value;
    const snapCtx = typeof getContext === "function" ? getContext() : undefined;
    timer = setTimeout(() => {
      timer = null;
      onChange?.(snapVal, snapCtx);
    }, 350);
  }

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
    if (!isReadOnly) onInput?.(textarea.value, typeof getContext === "function" ? getContext() : undefined);
    scheduleChange();
  });

  textarea.addEventListener("keydown", (ev) => {
    if ((ev.ctrlKey || ev.metaKey) && ev.key === "Enter") {
      ev.preventDefault();
      cancelPending();
      onRun?.(textarea.value);
      return;
    }
    if (ev.key === "Tab") {
      if (isReadOnly) return;
      ev.preventDefault();
      const s = textarea.selectionStart;
      const e = textarea.selectionEnd;
      textarea.value = textarea.value.slice(0, s) + "  " + textarea.value.slice(e);
      textarea.selectionStart = textarea.selectionEnd = s + 2;
      render();
      onInput?.(textarea.value, typeof getContext === "function" ? getContext() : undefined);
      scheduleChange();
    }
  });

  return {
    setValue(text, newLang = lang) {
      cancelPending();
      lang = newLang;
      textarea.value = text;
      render();
      syncScroll();
    },
    setReadOnly(flag) {
      isReadOnly = Boolean(flag);
      if (isReadOnly) cancelPending();
      applyReadOnlyAttr();
    },
    cancelPending,
    getValue: () => textarea.value,
  };
}
