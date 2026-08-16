#!/usr/bin/env python3
"""Offline sanity checker for the Whiterun Trial Papyrus sources.

This is NOT the Papyrus compiler (that is a Windows tool shipped with the
Creation Kit). It catches the mistakes that are expensive to find in the CK:
unbalanced blocks, malformed properties, and calls to functions that do not
exist in base-game Papyrus (i.e. would need SKSE, which this mod must not use).
"""

import re
import sys
import pathlib

# Base-game (no SKSE) Papyrus members this mod is allowed to touch.
VANILLA_API = {
    "Debug": {"Trace", "Notification", "MessageBox"},
    "Game": {"GetPlayer", "GetFormFromFile"},
    "Utility": {"RandomFloat", "RandomInt", "Wait", "WaitMenuMode"},
}

# Instance methods used in this mod, with the type that declares them.
KNOWN_METHODS = {
    # Faction
    "GetCrimeGold", "SetCrimeGold", "ModCrimeGold", "PlayerPayCrimeGold",
    "SendPlayerToJail", "SetPlayerEnemy",
    # Actor
    "GetCrimeFaction", "SetActorValue", "GetActorValue", "StopCombatAlarm",
    "StopCombat", "SetRestrained", "IsDead", "SetDontMove", "EnableAI",
    # ObjectReference
    "MoveTo", "PlaceActorAtMe", "GetParentCell", "GetDistance", "Disable",
    "Delete", "IsDisabled", "GetBaseObject", "Enable",
    # Message / GlobalVariable / Quest / Form
    "Show", "SetValue", "GetValue", "Start", "Stop", "IsRunning",
    "RegisterForSingleUpdate", "RegisterForSingleUpdateGameTime",
    "UnregisterForUpdate", "UnregisterForUpdateGameTime",
    # this script's own members
    "Log", "RequestTrial", "RunTrial", "ResolveNotGuilty", "ResolveGuilty",
    "MovePlayerToTrialPosition", "GetCurrentJarl", "SpawnTrialGuards",
    "PlaceOneGuard", "CleanupGuards", "AbortTrial", "ResetTrialState",
    "ResetTrialSystem", "SetTrialActiveGlobal", "ShowFailureMessage",
    "OnGameLoaded", "OnPlayerDied",
}

# Common SKSE-only calls: hard failure, this mod targets Xbox.
SKSE_ONLY = {
    "GetActorBase", "GetFormEx", "SendModEvent", "RegisterForModEvent",
    "GetNumItems", "GetNthForm", "GetName", "SetName", "GetWornForm",
    "ModEvent", "GetBaseObject_SKSE", "OpenMenu", "GetItemCount_SKSE",
}

OPENERS = {
    "function": "endfunction",
    "event": "endevent",
    "if": "endif",
    "while": "endwhile",
    "state": "endstate",
    "auto state": "endstate",
    "struct": "endstruct",
    "group": "endgroup",
}


def strip_noise(text):
    """Remove block comments, doc comments and line comments."""
    text = re.sub(r"\{[^{}]*\}", " ", text, flags=re.S)   # doc comments
    text = re.sub(r";/.*?/;", " ", text, flags=re.S)      # block comments
    out = []
    for line in text.splitlines():
        out.append(line.split(";")[0].rstrip())
    return out


def check(path):
    problems = []
    raw = path.read_text()
    lines = strip_noise(raw)

    # --- Scriptname must match the filename ------------------------------
    m = re.search(r"^\s*Scriptname\s+(\w+)", raw, re.I | re.M)
    if not m:
        problems.append("no Scriptname declaration")
    elif m.group(1).lower() != path.stem.lower():
        problems.append(
            "Scriptname '%s' does not match filename '%s'" % (m.group(1), path.stem))

    # --- Block balance ----------------------------------------------------
    stack = []
    for n, line in enumerate(lines, 1):
        s = line.strip()
        if not s:
            continue
        low = s.lower()

        # A single-line auto property is not a block.
        if re.match(r"^\s*\w[\w\[\]]*\s+property\s+\w+", low) and " auto" in low:
            continue

        head = re.match(r"^(endfunction|endevent|endif|endwhile|endstate|"
                        r"endstruct|endgroup|endproperty)\b", low)
        if head:
            closer = head.group(1)
            if not stack:
                problems.append("line %d: '%s' with nothing open" % (n, closer))
            else:
                opened, oline, expect = stack.pop()
                if closer != expect:
                    problems.append(
                        "line %d: '%s' closes '%s' opened at line %d (expected '%s')"
                        % (n, closer, opened, oline, expect))
            continue

        if re.match(r"^(else|elseif)\b", low):
            if not stack or stack[-1][2] != "endif":
                problems.append("line %d: '%s' outside an If block" % (n, s.split()[0]))
            continue

        # Function/Event declarations (skip 'native' one-liners).
        fm = re.match(r"^(?:\w[\w\[\]]*\s+)?(function|event)\s+\w+\s*\(", low)
        if fm and "native" not in low:
            stack.append((fm.group(1), n, "end" + fm.group(1)))
            continue

        if re.match(r"^if\b", low):
            stack.append(("if", n, "endif"))
            continue
        if re.match(r"^while\b", low):
            stack.append(("while", n, "endwhile"))
            continue
        if re.match(r"^(auto\s+)?state\s+\w+\s*$", low):
            stack.append(("state", n, "endstate"))
            continue

    for opened, oline, expect in stack:
        problems.append("line %d: '%s' never closed (missing %s)" % (oline, opened, expect))

    # --- SKSE usage -------------------------------------------------------
    for n, line in enumerate(lines, 1):
        for bad in SKSE_ONLY:
            if re.search(r"\.%s\s*\(" % bad, line):
                problems.append("line %d: '%s' requires SKSE - not allowed" % (n, bad))

    # --- Static calls against the vanilla whitelist -----------------------
    for n, line in enumerate(lines, 1):
        for obj, fn in re.findall(r"\b(Debug|Game|Utility)\.(\w+)\s*\(", line):
            if fn not in VANILLA_API[obj]:
                problems.append("line %d: %s.%s() is not a known base-game call"
                                % (n, obj, fn))

    # --- Instance calls ---------------------------------------------------
    for n, line in enumerate(lines, 1):
        for fn in re.findall(r"(?<![\w.])(?:\w+)\.(\w+)\s*\(", line):
            if fn in VANILLA_API["Debug"] | VANILLA_API["Game"] | VANILLA_API["Utility"]:
                continue
            if fn not in KNOWN_METHODS:
                problems.append("line %d: unverified method '%s()'" % (n, fn))

    # --- Property syntax --------------------------------------------------
    for n, line in enumerate(lines, 1):
        if re.search(r"\bproperty\b", line, re.I):
            if not re.match(r"^\s*\w[\w\[\]]*\s+Property\s+\w+"
                            r"(\s*=\s*[^\s]+)?\s+(Auto|AutoReadOnly|Conditional|Hidden)",
                            line, re.I):
                problems.append("line %d: malformed property declaration: %s"
                                % (n, line.strip()))

    return problems


def main():
    root = pathlib.Path(__file__).resolve().parent.parent / "Source" / "Scripts"
    files = sorted(root.glob("*.psc"))
    if not files:
        print("no .psc files found under %s" % root)
        return 1

    total = 0
    for f in files:
        issues = check(f)
        total += len(issues)
        if issues:
            print("FAIL %s" % f.name)
            for i in issues:
                print("     %s" % i)
        else:
            print("OK   %s" % f.name)

    print()
    if total:
        print("%d issue(s) found." % total)
        return 1
    print("All scripts passed structural checks.")
    print("NOTE: this is a static check, not the Papyrus compiler. Compile in")
    print("      the Creation Kit before shipping.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
