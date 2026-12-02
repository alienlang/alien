"""Check that Lean theorems discharge the optimizer's live value-model rules."""

import re


OPERATORS = {
    "+": "evalAdd",
    "-": "evalSub",
    "*": "evalMul",
    "fx+": "evalFxAdd",
    "fx-": "evalFxSub",
    "fx*": "evalFxMul",
    "fxand": "evalFxAnd",
    "fxor": "evalFxOr",
    "fxxor": "evalFxXor",
    "fxshl": "evalFxShl",
    "fxshr": "evalFxShr",
    "if": "evalIf",
    "and": "evalAnd",
    "or": "evalOr",
    "append": "evalAppend",
    "cons": "evalCons",
    "car": "evalCar",
    "cdr": "evalCdr",
}

GUARDS = {
    "int": "isIntRes",
    "fix": "isFixRes",
    "total-int": "isTotalIntRes",
    "total-fix": "isTotalFixRes",
    "list": "isListRes",
    "total": "isTotalRes",
}


def parse_rule(line: str) -> list:
    stack = [[]]
    for token in re.findall(r"[()]|[^\s()]+", line):
        if token == "(":
            stack.append([])
        elif token == ")" and len(stack) > 1:
            form = stack.pop()
            stack[-1].append(form)
        elif token == ")":
            raise ValueError(f"Unexpected closing parenthesis in rule {line!r}")
        else:
            stack[-1].append(token)
    if len(stack) != 1 or len(stack[0]) != 1 or not isinstance(stack[0][0], list):
        raise ValueError(f"Invalid compiled rule {line!r}")
    return stack[0][0]


def lean_pattern(pattern: list, variables: dict[str, str]) -> str:
    match pattern:
        case ["pvar", ".", variable]:
            return variables[variable]
        case ["plit"]:
            return "(.ok .nil)"
        case ["plit", ".", "t"]:
            return "(.ok .tVal)"
        case ["plit", ".", number] if re.fullmatch(r"-?[0-9]+", number):
            literal = int(number)
            return f"(.ok (ofInt ({literal})))"
        case ["papp", operator, args] if operator in OPERATORS and isinstance(args, list):
            application = " ".join(lean_pattern(arg, variables) for arg in args)
            return f"({OPERATORS[operator]} {application})"
        case _:
            raise ValueError(f"No Lean value-model interpretation for {pattern!r}")


def lean_obligation(
    name: str,
    variables: dict[str, str],
    lhs: str,
    rhs: str,
    requirements: list | str,
    backward: bool = False,
) -> str:
    binders = [f"({' '.join(variables.values())} : EvalRes)"] if variables else []
    if requirements != "nil":
        for index, (variable, separator, kind) in enumerate(requirements):
            if separator != ".":
                raise ValueError(f"Invalid requirement on {variable!r} in {name}")
            binders.append(f"(h{index} : {GUARDS[kind]} {variables[variable]})")
    theorem = f"law_{name.replace('-', '_')}_sound"
    if backward:
        lhs, rhs = rhs, lhs
    # Reuse the forward theorem after symmetry. Lean must discharge its
    # premises using the guards available in the selected direction.
    orient = "  symm\n" if backward else ""
    return (
        f"example {' '.join(binders)} : {lhs} = {rhs} := by\n"
        f"{orient}  apply {theorem} <;> assumption\n"
    )


def emit_law_obligations(definitions: str) -> str:
    """Return Lean checks to append to the private AlienOptRules proof file.

    EvalRes represents value and trap behavior. Runtime purity and effect
    guards remain pinned by the release harness's exact definition comparison.
    """
    obligations = []
    for line in definitions.splitlines():
        name, bidi, vars_, lhs, rhs, _fwd_pure, _bwd_pure, fwd, bwd = parse_rule(line)
        if not re.fullmatch(r"[a-z][a-z0-9-]*", name) or bidi not in {"nil", "t"}:
            raise ValueError(f"Invalid compiled rule {line!r}")
        variables = {var: f"v{i}" for i, var in enumerate(vars_)} if vars_ != "nil" else {}
        lhs, rhs = lean_pattern(lhs, variables), lean_pattern(rhs, variables)
        obligations.append(lean_obligation(name, variables, lhs, rhs, fwd))
        if bidi == "t":
            obligations.append(lean_obligation(name, variables, lhs, rhs, bwd, backward=True))
    if not obligations:
        raise ValueError("The optimizer reported no builtin rules")
    return "\nnamespace AlienOptRules\n\n" + "\n".join(obligations) + "\nend AlienOptRules\n"
