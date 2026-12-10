% [Alien pure view (erlang) | 6 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xal_t21_dyn_desugar/3, xal_t21_dyn_type_p/1, xal_t21_rw_dyn_spec/3, xal_t21_rw_dyn_type/3, xal_t21_pred_closed_p/2, xal_t21_refine_desugar/1]).

%% Closed-world dyn elimination for alien-lean: thread forms are expanded first (the Lean front end expands them
%% only after the trait pass), the reach set honours `--roots`, and `pre` is the program before module flattening.
xal_t21_dyn_desugar(Forms, Pre, Roots) ->
    case (not al_truthy(xat21_has_dyn_p([Forms]))) of
        true -> al_cons(true, Forms);
        false ->
            xal_let_ok(
                (xf(xal_expand_thread_forms(Forms)))(),
                xat21_dyn_desugar(xf, Pre, xal_t18b_compute_reach(xf, Roots))
            )
    end.

%% True for a `(dyn spec)` type form.
% -spec xal_t21_dyn_type_p(any()) -> boolean().
xal_t21_dyn_type_p(E) ->
    case (is_list(E) andalso E =/= []) of
        true ->
            case al_truthy(xat21_is(al_car(E), "dyn")) of true -> (xat21_plen(E) =:= 2); false -> nil end;
        false -> nil
    end.

%% Module rewriting of a `dyn` spec: the trait head names a definition (traits live in the module's definition
%% map, not its type map), so it is qualified like a function name; the rest of the spec is rewritten as types.
xal_t21_rw_dyn_spec(Spec, Tpset, Env) ->
    case al_truthy(xat21_name_p(Spec)) of
        true -> xal_mod_rw_sym(Spec, nil, nil, Env);
        false -> case ((is_list(Spec) andalso Spec =/= []) andalso al_truthy(xat21_name_p(al_car(Spec)))) of
            true -> xal_let_ok(
                (hd(xal_mod_rw_sym(al_car(Spec), nil, nil, Env)))(tl(xal_mod_rw_type(al_cdr(Spec), Tpset, Env))),
                [true | al_cons(hd, tl)]
            );
            false -> xal_mod_rw_type(Spec, Tpset, Env)
        end
    end.

%% Module rewriting of a `(dyn spec)` type form.
xal_t21_rw_dyn_type(E, Tpset, Env) ->
    xal_let_ok((sp(xal_t21_rw_dyn_spec(al_nth(1, E), Tpset, Env)))(), [true | [al_car(E), sp]]).

%% Scope-aware closedness (Section 5.5 rule 1): `xal-t12-pred-closed-p` delegates here.
% -spec xal_t21_pred_closed_p(any(), any()) -> boolean().
xal_t21_pred_closed_p(E, Binder) ->
    al_null(xat21_pred_free_bad([E], [Binder])).

%% Refinement front end for alien-lean (Sections 5.4 and 5.5), run on the raw program.
xal_t21_refine_desugar(Forms) ->
    xat21_refine_desugar(Forms).

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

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

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

