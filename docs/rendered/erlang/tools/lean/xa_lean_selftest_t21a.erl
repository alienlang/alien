% [Alien pure view (erlang) | 16 fns, 0 structs | 5 effectful]
-module(alien_mod).
-export([xal_st_prep_t21a/3, xal_st_finish_t21a/5]).

%% Positive Wave-T21A program covering i64, f64, str, custom field, generic, phantom, chained, refined,
%% nested struct field with refined newtype, carrier form, and traits on nominal newtypes.
% local
% -spec xal_st_t21a_pos_src() -> string().
xal_st_t21a_pos_src() ->
    ("(newtype UserId i64)\n" ++ "(newtype OrderId i64)\n" ++ "(newtype Meters f64)\n" ++ "(newtype Price f64 amount)\n" ++ "(newtype Name str)\n" ++ "(newtype (Tagged a) a)\n" ++ "(struct User (u i64))\n" ++ "(newtype (Id a) i64)\n" ++ "(newtype A i64)\n" ++ "(newtype B A)\n" ++ "(newtype Port (i64 p (and (>= p 1) (<= p 65535))))\n" ++ "(struct Server (port Port))\n" ++ "(struct Pt (x i64))\n" ++ "(newtype Wrap Pt)\n" ++ "(newtype Flag bool)\n" ++ "(data Ep (Tcp (p Port)) (Udp (n i64)))\n" ++ "(struct carid (val (__xa_ntbase i64)))\n" ++ "(struct carport (val (__xa_ntbase i64) (and (>= val 1) (<= val 65535))))\n" ++ "(trait (Tag a) (tag-num ((x a)) -> i64))\n" ++ "(impl (Tag UserId) (def tag-num ((x UserId)) -> i64 (userid-val x)))\n" ++ "(impl (Tag OrderId) (def tag-num ((x OrderId)) -> i64 (+ (orderid-val x) 1)))\n" ++ "(def rt-uid ((x i64)) -> i64 (ensures (= result x)) (userid-val (make-userid x)))\n" ++ "(def upd-uid ((u UserId) (y i64)) -> i64 (ensures (= result y)) (userid-val (userid-with-val u y)))\n" ++ "(def id-m ((m Meters)) -> Meters (make-meters (meters-val m)))\n" ++ "(def id-pr ((p Price)) -> Price (price-with-amount p (price-amount p)))\n" ++ "(def name-len ((n Name)) -> i64 (ensures (= result (len (name-val n)))) (len (name-val n)))\n" ++ "(def rt-tag ((x i64)) -> i64 (ensures (= result x)) (tagged-val (make-tagged x)))\n" ++ "(def mk-ph ((x i64)) -> (Id User) (make-id x))\n" ++ "(def rt-ph ((x i64)) -> i64 (ensures (= result x)) (id-val (mk-ph x)))\n" ++ "(def rt-chain ((x i64)) -> i64 (ensures (= result x)) (a-val (b-val (make-b (make-a x)))))\n" ++ "(def rt-car ((x i64)) -> i64 (ensures (= result x)) (carid-val (make-carid x)))\n" ++ "(def ok-carport ((p Carport)) -> i64 (ensures (and (>= result 1) (<= result 65535))) (carport-val p))\n" ++ "(def use-port ((p Port)) -> i64 (ensures (and (>= result 1) (<= result 65535))) (port-val p))\n" ++ "(def ok-80 () -> i64 (ensures (= result 80)) (port-val (make-port 80)))\n" ++ "(def mk-srv ((x i64)) -> Server (requires (and (>= x 1) (<= x 65535))) (make-Server (make-port x)))\n" ++ "(def srv-port ((s Server)) -> i64 (ensures (and (>= result 1) (<= result 65535))) (port-val (Server-port s)))\n" ++ "(def mk-ep ((p Port)) -> Ep (Tcp p))\n" ++ "(def ep-ok ((e Ep)) -> (i64 (>= result 1)) (match e ((Tcp p) (port-val p)) ((Udp n) 1)))\n" ++ "(def tag-u ((u UserId)) -> i64 (ensures (= result (userid-val u))) (tag-num u))\n" ++ "(def tag-o ((o OrderId)) -> i64 (ensures (= result (+ (orderid-val o) 1))) (tag-num o))\n" ++ "(def eq-uid ((u UserId) (v UserId)) -> bool (ensures (equal result (= (userid-val u) (userid-val v)))) (= u v))\n" ++ "(def same-uid ((u UserId)) -> UserId (ensures (= result u)) u)\n" ++ "(def eq-mk ((x i64) (y i64)) -> bool (ensures (equal result (= x y))) (= (make-userid x) (make-userid y)))\n" ++ "(def eq-name ((a Name) (b Name)) -> bool (ensures (equal result (equal (name-val a) (name-val b)))) (equal a b))\n" ++ "(def eq-port ((p Port) (q Port)) -> bool (ensures (equal result (= (port-val p) (port-val q)))) (= p q))\n" ++ "(def uid-p-ok ((u UserId)) -> bool (ensures (eq result t)) (userid-p u))\n" ++ "(def opt-uid ((u (? UserId))) -> i64 (ensures (>= result 0)) (if (null u) 0 (let ((v (userid-val u))) (if (>= v 0) v 0))))\n" ++ "(def mk-opt-uid ((x i64)) -> (? UserId) (ensures (if (null result) (< x 0) (= (userid-val result) x)))\n" ++ "  (if (< x 0) nil (make-userid x)))\n" ++ "(def use-opt-uid ((x i64)) -> i64 (ensures (>= result 0)) (opt-uid (make-userid x)))\n" ++ "(def eq-b ((x B) (y B)) -> bool (ensures (equal result (= (a-val (b-val x)) (a-val (b-val y))))) (= x y))\n" ++ "(def opt-port ((p (? Port))) -> i64 (ensures (>= result 1)) (if (null p) 1 (port-val p)))\n" ++ "(def req-uid ((x i64)) -> UserId (requires (> x 0)) (make-userid x))\n" ++ "(def uid-p-req ((x i64)) -> bool (requires (> x 0)) (ensures (eq result t)) (userid-p (req-uid x)))\n").

%% Kernel-rejected Wave-T24 paper cut A negatives: false claims over newtype `=` (chains included), `<n>-p` (whose
%% operand keeps its callee `requires`), `(? N)` and `(? Port)` invariants, and an unguarded `make-port` under a
%% nullable return or inside an equality.
% local
xal_st_t24_knegs() ->
    Nts = "(newtype UserId i64)\n(newtype Port (i64 p (and (>= p 1) (<= p 65535))))\n",
    [
        [
            "t24_kneg_eq",
            "T24KNegEq",
            (Nts ++ "(def bad ((u UserId) (v UserId)) -> bool (ensures (eq result t)) (= u v))\n")
        ],
        [
            "t24_kneg_eq_mk",
            "T24KNegEqMk",
            (Nts ++ "(def bad ((x i64) (y i64)) -> bool (ensures (eq result t)) (= (make-userid x) (make-userid y)))\n")
        ],
        [
            "t24_kneg_pred",
            "T24KNegPred",
            (Nts ++ "(def bad ((u UserId)) -> bool (ensures (not result)) (userid-p u))\n")
        ],
        [
            "t24_kneg_opt",
            "T24KNegOpt",
            (Nts ++ "(def bad ((u (? UserId))) -> i64 (ensures (>= result 1)) (if (null u) 0 (userid-val u)))\n")
        ],
        [
            "t24_kneg_opt_port",
            "T24KNegOptPort",
            (Nts ++ "(def bad ((x i64)) -> (? Port) (if (< x 0) nil (make-port x)))\n")
        ],
        [
            "t24_kneg_eq_port",
            "T24KNegEqPort",
            (Nts ++ "(def bad ((x i64)) -> bool (= (make-port x) (make-port 5)))\n")
        ],
        [
            "t24_kneg_pred_req",
            "T24KNegPredReq",
            (Nts ++ "(def req-uid ((x i64)) -> UserId (requires (> x 0)) (make-userid x))\n" ++ "(def bad ((x i64)) -> bool (ensures (eq result t)) (userid-p (req-uid x)))\n")
        ],
        [
            "t24_kneg_opt_port_inv",
            "T24KNegOptPortInv",
            (Nts ++ "(def bad ((p (? Port))) -> i64 (ensures (>= result 2)) (if (null p) 2 (port-val p)))\n")
        ],
        [
            "t24_kneg_chain_eq",
            "T24KNegChainEq",
            (Nts ++ "(newtype A UserId)\n(def bad ((x A) (y A)) -> bool (ensures (eq result t)) (= x y))\n")
        ]
    ].

%% Module-scoped newtype positive program (carrier form inside a module, affine `&Buf` and plain-base `&Ids` borrows).
% local
% -spec xal_st_t21a_mod_src() -> string().
xal_st_t21a_mod_src() ->
    ("(module acct (export UserId make-userid userid-val Port make-port port-val)\n" ++ "  (newtype UserId i64)\n" ++ "  (struct port (val (__xa_ntbase (i64 p (and (>= p 1) (<= p 65535)))))))\n" ++ "(import acct)\n" ++ "(newtype Buf !i64-vec)\n" ++ "(def peek-buf ((b &Buf)) -> i64 (ensures (>= result 0)) (i64-vec-len (buf-val b)))\n" ++ "(newtype Ids i64-vec)\n" ++ "(def peek-ids ((m &Ids)) -> i64 (ensures (>= result 0)) (i64-vec-len (ids-val m)))\n" ++ "(def ok-mod ((x i64)) -> i64 (ensures (= result x)) (userid-val (make-userid x)))\n" ++ "(def ok-mport ((p Port)) -> i64 (ensures (>= result 1)) (port-val p))\n").

%% Kernel-rejected negative 1: `(make-port 0)` violates refined newtype obligation.
% local
% -spec xal_st_t21a_kneg_zero() -> string().
xal_st_t21a_kneg_zero() ->
    ("(newtype Port (i64 p (and (>= p 1) (<= p 65535))))\n" ++ "(def bad () -> Port (make-port 0))\n").

%% Kernel-rejected negative 2: passing an unrefined i64 into `make-port` without proving range.
% local
% -spec xal_st_t21a_kneg_unref() -> string().
xal_st_t21a_kneg_unref() ->
    ("(newtype Port (i64 p (and (>= p 1) (<= p 65535))))\n" ++ "(def use-port ((p Port)) -> i64 (ensures (>= result 1)) (port-val p))\n" ++ "(def bad ((x i64)) -> i64 (ensures (>= result 1)) (use-port (make-port x)))\n").

%% Kernel-rejected negative 3 (`t21_neg_nt_refine_forge_any`): untyped `any` (`AVal`) law claiming `port-val`
%% always satisfies `>= 1` must be refuted by the Lean kernel (on the erased AVal path, `port_val (AVal.int 0) = AVal.int 0`).
% local
% -spec xal_st_t21a_kneg_forge_any() -> string().
xal_st_t21a_kneg_forge_any() ->
    ("(newtype Port (i64 p (and (>= p 1) (<= p 65535))))\n" ++ "(law forge-any (x) (>= (port-val x) 1) t)\n").

%% Kernel-rejected negative 4 (C1): struct-based and bool-based newtype predicates MUST NOT prove constant `t` on `AVal`.
% local
% -spec xal_st_t21a_kneg_wrap_p() -> string().
xal_st_t21a_kneg_wrap_p() ->
    ("(struct Pt (x i64))\n" ++ "(newtype Wrap Pt)\n" ++ "(law bad-wrap (x) (wrap-p x) t)\n").

%% Kernel-rejected negative 5 (C1): bool-based newtype predicate uses `aIsBoolMember`, never constant `aTrue`.
% local
% -spec xal_st_t21a_kneg_flag_p() -> string().
xal_st_t21a_kneg_flag_p() ->
    ("(newtype Flag bool)\n" ++ "(law bad-flag (x) (flag-p x) t)\n").

%% Extraction-rejected negatives `(vec source expected-substr)`: forge-through-any in defs, `->>` bad head, diagnostics.
% local
xal_st_t21a_extract_negs() ->
    Port = "(newtype Port (i64 p (and (>= p 1) (<= p 65535))))\n",
    [
        al_vec([
            (Port ++ "(def use-port ((p Port)) -> i64 (ensures (>= result 1)) (port-val p))\n" ++ "(def forge ((x any)) -> i64 (ensures (>= result 1)) (use-port x))\n"),
            "cannot extract contract for forge"
        ]),
        al_vec([
            (Port ++ "(def use-port ((p Port)) -> i64 (ensures (>= result 1)) (port-val p))\n" ++ "(def forge ((x any)) -> i64 (use-port x))\n"),
            "untyped function 'forge' calls or references 'use-port'"
        ]),
        al_vec([
            (Port ++ "(def use-port ((p Port)) -> i64 (ensures (>= result 1)) (port-val p))\n" ++ "(def forge (x) (use-port x))\n"),
            "untyped function 'forge' calls or references 'use-port'"
        ]),
        al_vec(["(def bad ((x i64)) -> i64 (->> x newtype))\n", "Invalid ->> step"]),
        al_vec(["(newtype or i64)\n", "newtype: invalid type name"]),
        al_vec(["(newtype (Box tuple) (list tuple))\n", "newtype: invalid type parameter"]),
        al_vec(["(newtype (Bad a a) a)\n", "newtype: duplicate type parameter"]),
        al_vec(["(newtype Bad !nil)\n", "newtype: invalid base type"]),
        al_vec(["(newtype Bad i64 p)\n", "newtype: invalid field name"]),
        al_vec(["(newtype Bad i64 _)\n", "newtype: invalid field name"]),
        al_vec(["(newtype A B) (newtype B A)\n", "newtype: cyclic newtype definition"]),
        al_vec(["(newtype (Buf N) (vec i64 N))\n", "newtype: length parameter"]),
        al_vec([
            ("(struct Pt (x i64)) (newtype Wrap Pt)\n" ++ "(def f ((x (or Wrap str))) -> bool (ensures (eq result t)) (wrap-p x))\n"),
            "cannot extract contract for f"
        ]),
        al_vec([
            ("(struct Pt (x i64)) (newtype Wrap Pt)\n" ++ "(def f ((x (? Wrap))) -> bool (ensures (eq result t)) (wrap-p x))\n"),
            "cannot extract contract for f"
        ]),
        al_vec([
            ("(newtype Flag bool)\n" ++ "(def f ((a Flag)) -> bool (ensures (eq result t)) (if (equal a (make-flag nil)) t (equal a (make-flag t))))\n"),
            "cannot extract contract for f"
        ])
    ].

%% Checks every extraction-time negative case, returning `(cons ok count-or-detail)`.
% local
% -spec xal_st_t21a_chk_negs(any(), integer()) -> any().
xal_st_t21a_chk_negs(Cases, N) ->
    case (Cases =:= nil orelse Cases =:= []) of
        true -> al_cons(true, N);
        false ->
            C = al_car(Cases),
            Src = al_at(C, 0),
            Want = al_at(C, 1),
            Pr = xal_parse_lisp(Src),
            case al_null(al_car(Pr)) of
                true -> al_cons(nil, ("parse failed on negative: " ++ al_cdr(Pr)));
                false ->
                    {values, Ok, Msg, _Dc, _Lc} = xal_translate_program_opts(al_cdr(Pr), "T21aNeg", nil),
                    case al_truthy(Ok) of
                        true -> al_cons(nil, ("accepted negative case: " ++ Src));
                        false -> case (not al_truthy(xal_str_contains_p(Msg, Want))) of
                            true -> al_cons(nil, ("wrong diagnostic (" ++ Msg ++ ") expected (" ++ Want ++ ")"));
                            false -> xal_st_t21a_chk_negs(al_cdr(Cases), al_wrap((N + 1)))
                        end
                    end
            end
    end.

%% Verifies structural properties of extracted positive Lean code: typed `structure` without proof field,
%% erased untyped `AVal` path (no `AVal.rawStruct` / `__struct_userid` / `__struct_port`), and 0 `sorry`.
% local
% -spec xal_st_t21a_model_ok_p(string(), string()) -> boolean().
xal_st_t21a_model_ok_p(C1, C2) ->
    case (not al_truthy(xal_str_contains_p(C1, "sorry"))) of
        true ->
            case (not al_truthy(xal_str_contains_p(C2, "sorry"))) of
                true ->
                    case al_truthy(xal_str_contains_p(C1, "structure Userid where\n  val : Int")) of
                        true ->
                            case al_truthy(xal_str_contains_p(C1, "structure Port where\n  val : Int")) of
                                true ->
                                    case al_truthy(xal_str_contains_p(C1, "structure Meters where\n  val : Float")) of
                                        true ->
                                            case al_truthy(xal_str_contains_p(C1, "structure Name where\n  val : List UInt8")) of
                                                true ->
                                                    case al_truthy(xal_str_contains_p(C1, "structure Id (a : Type) where\n  val : Int")) of
                                                        true ->
                                                            case (not al_truthy(xal_str_contains_p(C1, "__struct_userid"))) of
                                                                true ->
                                                                    case (not al_truthy(xal_str_contains_p(C1, "__struct_port"))) of
                                                                        true ->
                                                                            case (not al_truthy(xal_str_contains_p(C1, "__struct_meters"))) of
                                                                                true ->
                                                                                    case (not al_truthy(xal_str_contains_p(C1, "AVal.rawStruct 0 \"__struct_userid\""))) of
                                                                                        true ->
                                                                                            case al_truthy(xal_str_contains_p(
                                                                                                C1,
                                                                                                "def wrap_p (v : AVal) : AVal := if (aIsRawStruct 0 \"__struct_pt\" 1) v then aTrue else AVal.nil"
                                                                                            )) of
                                                                                                true ->
                                                                                                    case al_truthy(xal_str_contains_p(
                                                                                                        C1,
                                                                                                        "def flag_p (v : AVal) : AVal := if aIsBoolMember v then aTrue else AVal.nil"
                                                                                                    )) of
                                                                                                        true ->
                                                                                                            case al_truthy(xal_str_contains_p(C1, "theorem rt_uid_spec")) of
                                                                                                                true ->
                                                                                                                    case al_truthy(xal_str_contains_p(C1, "theorem use_port_spec")) of
                                                                                                                        true ->
                                                                                                                            case al_truthy(xal_str_contains_p(C1, "theorem srv_port_spec")) of
                                                                                                                                true ->
                                                                                                                                    case al_truthy(xal_str_contains_p(C1, "theorem ep_ok_spec")) of
                                                                                                                                        true ->
                                                                                                                                            case al_truthy(xal_str_contains_p(C1, "theorem tag_u_spec")) of
                                                                                                                                                true ->
                                                                                                                                                    case al_truthy(xal_str_contains_p(C1, "theorem eq_uid_spec")) of
                                                                                                                                                        true ->
                                                                                                                                                            case al_truthy(xal_str_contains_p(C1, "theorem eq_name_spec")) of
                                                                                                                                                                true ->
                                                                                                                                                                    case al_truthy(xal_str_contains_p(C1, "theorem uid_p_ok_spec")) of
                                                                                                                                                                        true ->
                                                                                                                                                                            case al_truthy(xal_str_contains_p(C1, "theorem opt_uid_spec")) of
                                                                                                                                                                                true ->
                                                                                                                                                                                    case al_truthy(xal_str_contains_p(C1, "theorem mk_opt_uid_spec")) of
                                                                                                                                                                                        true ->
                                                                                                                                                                                            case al_truthy(xal_str_contains_p(C1, "theorem eq_b_spec")) of
                                                                                                                                                                                                true ->
                                                                                                                                                                                                    case al_truthy(xal_str_contains_p(C1, "theorem opt_port_spec")) of
                                                                                                                                                                                                        true ->
                                                                                                                                                                                                            case al_truthy(xal_str_contains_p(C1, "theorem uid_p_req_spec")) of
                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                    case al_truthy(xal_str_contains_p(C2, "theorem ok_mod_spec")) of
                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                            case al_truthy(xal_str_contains_p(C2, "theorem ok_mport_spec")) of
                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                    case al_truthy(xal_str_contains_p(C2, "theorem peek_buf_spec")) of
                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                            xal_str_contains_p(C2, "theorem peek_ids_spec");
                                                                                                                                                                                                                                        false -> nil
                                                                                                                                                                                                                                    end;
                                                                                                                                                                                                                                false -> nil
                                                                                                                                                                                                                            end;
                                                                                                                                                                                                                        false -> nil
                                                                                                                                                                                                                    end;
                                                                                                                                                                                                                false -> nil
                                                                                                                                                                                                            end;
                                                                                                                                                                                                        false -> nil
                                                                                                                                                                                                    end;
                                                                                                                                                                                                false -> nil
                                                                                                                                                                                            end;
                                                                                                                                                                                        false -> nil
                                                                                                                                                                                    end;
                                                                                                                                                                                false -> nil
                                                                                                                                                                            end;
                                                                                                                                                                        false -> nil
                                                                                                                                                                    end;
                                                                                                                                                                false -> nil
                                                                                                                                                            end;
                                                                                                                                                        false -> nil
                                                                                                                                                    end;
                                                                                                                                                false -> nil
                                                                                                                                            end;
                                                                                                                                        false -> nil
                                                                                                                                    end;
                                                                                                                                false -> nil
                                                                                                                            end;
                                                                                                                        false -> nil
                                                                                                                    end;
                                                                                                                false -> nil
                                                                                                            end;
                                                                                                        false -> nil
                                                                                                    end;
                                                                                                false -> nil
                                                                                            end;
                                                                                        false -> nil
                                                                                    end;
                                                                                false -> nil
                                                                            end;
                                                                        false -> nil
                                                                    end;
                                                                false -> nil
                                                            end;
                                                        false -> nil
                                                    end;
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Extracts and writes one kernel-negative `.lean` file, returning `(cons t (list key path))` or `(cons nil err)`.
% local
% !caps: !fs
% -spec xal_st_t21a_prep_kneg(string(), string(), string(), string(), any()) -> any().
xal_st_t21a_prep_kneg(Key, ModName, Src, TmpDir, UsePre) ->
    Pr = xal_parse_lisp(Src),
    case al_null(al_car(Pr)) of
        true -> al_cons(nil, ("T21A " ++ Key ++ " failed to parse"));
        false ->
            {values, Ok, Code, _Dc, _Lc} = xal_translate_program_opts(al_cdr(Pr), ModName, UsePre),
            case (Ok =:= nil orelse Ok =:= []) of
                true -> al_cons(nil, ("T21A " ++ Key ++ " failed to extract: " ++ Code));
                false ->
                    Fp = (TmpDir ++ "/" ++ Key ++ ".lean"),
                    write_file(Fp, Code),
                    [true | [Key, Fp]]
            end
    end.

%% Extracts and writes a list of `(list key mod-name src)` kernel negatives, returning `(cons t jobs)` or `(cons nil err)`.
% local
% !caps: !fs
% -spec xal_st_t21a_prep_knegs(any(), string(), any(), any()) -> any().
xal_st_t21a_prep_knegs(Specs, TmpDir, UsePre, Acc) ->
    case (Specs =:= nil orelse Specs =:= []) of
        true -> al_cons(true, lists:reverse(Acc));
        false ->
            Sp = al_car(Specs),
            R = xal_st_t21a_prep_kneg(al_nth(0, Sp), al_nth(1, Sp), al_nth(2, Sp), TmpDir, UsePre),
            case al_null(al_car(R)) of
                true -> R;
                false -> xal_st_t21a_prep_knegs(al_cdr(Specs), TmpDir, UsePre, al_cons(al_cdr(R), Acc))
            end
    end.

%% Checks that every kernel-negative job failed under Lean 4 (`unsolved goals`, or an unprovable `requires` auto-param),
%% returning `(cons ok count-or-detail)`.
% local
% !caps: (!io !exec)
% -spec xal_st_t21a_chk_knegs(any(), any(), any(), any(), any(), integer()) -> any().
xal_st_t21a_chk_knegs(Jobs, LeanBin, TmpDir, ResMap, UsePre, N) ->
    case (Jobs =:= nil orelse Jobs =:= []) of
        true -> al_cons(true, N);
        false ->
            J = al_car(Jobs),
            E = xal_st_get_lean_res(LeanBin, TmpDir, ResMap, al_nth(0, J), al_nth(1, J), UsePre),
            Out = (al_nth(1, E) ++ "\n" ++ al_nth(2, E)),
            case ((not (al_nth(0, E) =:= 0)) andalso
                (al_truthy(xal_str_contains_p(Out, "unsolved goals")) orelse
                    al_truthy(xal_str_contains_p(Out, "could not synthesize default value")))) of
                true -> xal_st_t21a_chk_knegs(al_cdr(Jobs), LeanBin, TmpDir, ResMap, UsePre, al_wrap((N + 1)));
                false -> al_cons(nil, (al_nth(0, J) ++ " rc=" ++ al_str(al_nth(0, E)) ++ " out=" ++ Out))
            end
    end.

%% Prepares Wave-T21A live Lean 4 jobs: whole-file positive, module positive, and 14 kernel-refuted negatives.
% !caps: !fs
xal_st_prep_t21a(LeanBin, TmpDir, UsePre) ->
    Nr = xal_st_t21a_chk_negs(xal_st_t21a_extract_negs(), 0),
    case al_null(al_car(Nr)) of
        true -> al_vec([done, nil, ("T21A negative extraction failed: " ++ al_cdr(Nr))]);
        false -> case (LeanBin =:= nil orelse LeanBin =:= []) of
            true -> al_vec([skip]);
            false -> P1 = xal_parse_lisp(xal_st_t21a_pos_src()),
            P2 = xal_parse_lisp(xal_st_t21a_mod_src()),
            case (al_null(al_car(P1)) orelse al_null(al_car(P2))) of
                true -> al_vec([done, nil, "T21A positive source failed to parse"]);
                false ->
                    {values, Ok1, C1, Dc1, _Lc1} = xal_translate_program_opts(al_cdr(P1), "T21aPos", UsePre),
                    {values, Ok2, C2, _Dc2, _Lc2} = xal_translate_program_opts(al_cdr(P2), "T21aMod", UsePre),
                    case (Ok1 =:= nil orelse Ok1 =:= []) of
                        true -> al_vec([done, nil, ("T21A positive failed to extract: " ++ C1)]);
                        false -> case (Ok2 =:= nil orelse Ok2 =:= []) of
                            true -> al_vec([done, nil, ("T21A module positive failed to extract: " ++ C2)]);
                            false -> Kr = xal_st_t21a_prep_knegs(
                                [["t21a_kneg_zero", "T21aKNegZero", xal_st_t21a_kneg_zero()] | [["t21a_kneg_unref", "T21aKNegUnref", xal_st_t21a_kneg_unref()] | [["t21a_kneg_forge_any", "T21aKNegForgeAny", xal_st_t21a_kneg_forge_any()] | [["t21a_kneg_wrap_p", "T21aKNegWrapP", xal_st_t21a_kneg_wrap_p()] | al_cons(["t21a_kneg_flag_p", "T21aKNegFlagP", xal_st_t21a_kneg_flag_p()], xal_st_t24_knegs())]]]],
                                TmpDir,
                                UsePre,
                                nil
                            ),
                            case al_null(al_car(Kr)) of
                                true -> al_vec([done, nil, al_cdr(Kr)]);
                                false ->
                                    F1 = (TmpDir ++ "/t21a_pos.lean"),
                                    F2 = (TmpDir ++ "/t21a_mod.lean"),
                                    Mok = xal_st_t21a_model_ok_p(C1, C2),
                                    write_file(F1, C1),
                                    write_file(F2, C2),
                                    al_vec([
                                        run,
                                        [["t21a_pos", F1] | al_cons(["t21a_mod", F2], al_cdr(Kr))],
                                        al_vec([F1, F2, al_cdr(Kr), Dc1, al_cdr(Nr), Mok])
                                    ])
                            end
                        end
                    end
            end
        end
    end.

%% Verifies live Lean 4.36.0 results for Wave-T21A (0 sorry, 0 sorryAx, 0 warnings, 14/14 kernel negatives refuted).
% !caps: (!io !exec)
xal_st_finish_t21a(LeanBin, TmpDir, Prep, ResMap, UsePre) ->
    Tag = al_at(Prep, 0),
    case (Tag =:= skip) of
        true -> xal_st_skip("t21a-newtypes-lean4");
        false -> case (Tag =:= done) of
            true -> xal_st_report("t21a-newtypes-lean4", al_at(Prep, 1), al_at(Prep, 2));
            false -> St = al_at(Prep, 2),
            E1 = xal_st_get_lean_res(LeanBin, TmpDir, ResMap, "t21a_pos", al_at(St, 0), UsePre),
            E2 = xal_st_get_lean_res(LeanBin, TmpDir, ResMap, "t21a_mod", al_at(St, 1), UsePre),
            Ok1 = case (al_nth(0, E1) =:= 0) of
                true ->
                    case al_truthy(xal_st_no_sorry_ax_p(al_nth(1, E1), al_nth(2, E1))) of
                        true ->
                            xal_st_no_warn_p(al_nth(1, E1), al_nth(2, E1));
                        false -> nil
                    end;
                false -> nil
            end,
            Ok2 = case (al_nth(0, E2) =:= 0) of
                true ->
                    case al_truthy(xal_st_no_sorry_ax_p(al_nth(1, E2), al_nth(2, E2))) of
                        true ->
                            xal_st_no_warn_p(al_nth(1, E2), al_nth(2, E2));
                        false -> nil
                    end;
                false -> nil
            end,
            Kr = xal_st_t21a_chk_knegs(al_at(St, 2), LeanBin, TmpDir, ResMap, UsePre, 0),
            Pass = case al_truthy(al_at(St, 5)) of
                true ->
                    case al_truthy(Ok1) of
                        true ->
                            case al_truthy(Ok2) of true -> al_car(Kr); false -> nil end;
                        false -> nil
                    end;
                false -> nil
            end,
            xal_st_report(
                "t21a-newtypes-lean4",
                Pass,
                case al_truthy(Pass) of
                    true -> ("exit=0 sorry=0 warnings=0 defuns=" ++ al_str(al_at(St, 3)) ++ " extract_rej=" ++ al_str(al_at(St, 4)) ++ " kernel_refuted=" ++ al_str(al_cdr(Kr)) ++ "/" ++ al_str(al_cdr(Kr)));
                    false ->
                        ("mok=" ++ case al_truthy(al_at(St, 5)) of
                    true -> "t";
                    false -> "nil"
                end ++ " ok1=" ++ case al_truthy(Ok1) of
                    true -> "t";
                    false -> "nil"
                end ++ " rc1=" ++ al_str(al_nth(0, E1)) ++ " err1=" ++ al_nth(2, E1) ++ " ok2=" ++ case al_truthy(Ok2) of
                    true -> "t";
                    false -> "nil"
                end ++ " rc2=" ++ al_str(al_nth(0, E2)) ++ " err2=" ++ al_nth(2, E2) ++ " kneg=" ++ case al_truthy(al_car(Kr)) of
                    true -> "ok";
                    false -> al_str(al_cdr(Kr))
                end)
                end
            )
        end
    end.

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_wrap(X) when is_integer(X) ->
    ((X + (1 bsl 60)) band ((1 bsl 61) - 1)) - (1 bsl 60).

al_vec(Xs) -> {al_vec, Xs}.

al_at(nil, _) -> nil;
al_at({al_vec, L}, I) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    lists:nth(K + 1, L);
al_at(L, I) when is_list(L) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    lists:nth(K + 1, L).

al_nth(I, L) when is_list(L), I >= 0 ->
    case I < length(L) of
        true -> lists:nth(I + 1, L);
        false -> nil
    end;
al_nth(_, _) -> nil.

al_cons(H, nil) -> [H];
al_cons(H, T) -> [H | T].

al_car([H | _]) -> H;
al_car(_) -> nil.

al_cdr([_ | T]) -> T;
al_cdr(_) -> nil.

al_str(X) when is_integer(X) -> integer_to_list(X);
al_str(X) when is_float(X) -> float_to_list(X, [{decimals, 16}, compact]);
al_str(X) when is_atom(X) -> atom_to_list(X);
al_str(X) when is_list(X) -> X;
al_str(X) -> lists:flatten(io_lib:format("~p", [X])).

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

