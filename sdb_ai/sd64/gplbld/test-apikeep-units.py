#!/usr/bin/env python3
"""test-apikeep-units.py - an uninstall that keeps the configuration keeps the API's firewall rule (RELEASE_1.1 454)

03 Dec 26 - New.  The owner, 3 Dec 2026 (Linux chat, mail T1545): "336 all settings should be kept on all four versions when keep is
chosen."  Linux's deletesdcore.sh keeps the API rule at Keep; both Solos keep theirs (SOLO 96).  sd.iss:

  K1  usUninstall no longer removes the rule (SaveApiAccessNote still notes it first)
  K2  usPostUninstall removes it exactly where no sd.conf survives: the no-tree branch and "if not FileExists(... sd.conf)"; nowhere else
  K3  RemoveApiFirewall removes SD-API-In-TCP by name (api-firewall.ps1 is gone by then) and reads back that it is gone, logging which

Reads source only.  NOT MEASURED HERE: an uninstall with Keep (rule kept) and with Delete (rule gone) on an install.
  python test-apikeep-units.py [--selftest]
"""
import os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
ISS = os.path.join(HERE, "sd.iss")
EXPECTED = 3


def load():
    if not os.path.isfile(ISS):
        print("test-apikeep-units: NO TREE - missing " + ISS)
        sys.exit(2)
    print("input: " + ISS)
    with open(ISS, encoding="utf-8", errors="replace") as f:
        return {"iss": f.read().replace("\r\n", "\n")}


def checks(s):
    rows = []

    def ck(name, ok):
        rows.append((name, bool(ok)))

    t = s["iss"]
    step = t[t.find("procedure CurUninstallStepChanged("):]
    unin = step[:step.find("if CurUninstallStep <> usPostUninstall then")]
    post = step[step.find("if CurUninstallStep <> usPostUninstall then"):]
    proc = t[t.find("procedure RemoveApiFirewall;"):]
    proc = proc[:proc.find("\nend;") + 5]
    print("  read: usUninstall %d chars, usPostUninstall %d chars, RemoveApiFirewall %d chars" % (len(unin), len(post), len(proc)))
    ck("K1 usUninstall notes the rule and does not remove it",
       len(unin) > 200 and "SaveApiAccessNote;" in unin and "RemoveApiFirewall;" not in unin)
    tail_ok = "  if not FileExists(AddBackslash(DataPath) + 'sd.conf') then\n  begin\n    ApiNoteClear;\n    RemoveApiFirewall;\n  end;" in post
    notree_ok = "ApiNoteClear;   { 14 Nov 26 - RELEASE_1.1 283: no tree, so no sd.conf to keep the API's state for }\n    RemoveApiFirewall;" in post
    ck("K2 usPostUninstall removes it only where no sd.conf survives (no tree; sd.conf gone), twice and nowhere else",
       tail_ok and notree_ok and post.count("    RemoveApiFirewall;") == 2 and t.count("    RemoveApiFirewall;") == 2)   # call sites (the declaration has no indent)
    ck("K3 RemoveApiFirewall removes SD-API-In-TCP by name and reads back that it is gone, logging which",
       "Remove-NetFirewallRule -Name ''SD-API-In-TCP'' -ErrorAction SilentlyContinue" in proc
       and "if (Get-NetFirewallRule -Name ''SD-API-In-TCP'' -ErrorAction SilentlyContinue) { exit 1 } else { exit 0 }" in proc
       and "is STILL THERE after its removal" in proc and "api-firewall.ps1" not in proc)
    return rows


MUTANTS = [
    ("the rule is removed at usUninstall again", "iss", "    SaveApiAccessNote;\n", "    SaveApiAccessNote;\n    RemoveApiFirewall;\n"),
    ("a kept sd.conf no longer keeps it", "iss", "  if not FileExists(AddBackslash(DataPath) + 'sd.conf') then\n  begin\n    ApiNoteClear;\n    RemoveApiFirewall;\n  end;",
     "  ApiNoteClear;\n  RemoveApiFirewall;"),
    ("the no-tree branch leaves the rule", "iss", "    RemoveApiFirewall;   { 03 Dec 26 - RELEASE_1.1 454: nor the API rule }\n", ""),
    ("the removal is not read back", "iss", "if (Get-NetFirewallRule -Name ''SD-API-In-TCP'' -ErrorAction SilentlyContinue) { exit 1 } else { exit 0 }", "exit 0"),
]


def main():
    s = load()
    rows = checks(s)
    if "--selftest" in sys.argv:
        bad = [n for n, ok in rows if not ok]
        if bad:
            print("test-apikeep-units: CANNOT SELFTEST - the live file already fails %s" % bad)
            return 2
        missed = 0
        for label, name, old, new in MUTANTS:
            if s[name].count(old) != 1:
                print("  [FAIL] %s: the text to mutate matches %d times, not once" % (label, s[name].count(old)))
                missed += 1
                continue
            m = dict(s)
            m[name] = s[name].replace(old, new)
            caught = [n for n, ok in checks(m) if not ok]
            print("  [%s] %s%s" % ("pass" if caught else "FAIL", label, ("  <- " + caught[0]) if caught else "  NOT CAUGHT"))
            if not caught:
                missed += 1
        print("test-apikeep-units --selftest: %d of %d mutants caught" % (len(MUTANTS) - missed, len(MUTANTS)))
        return 1 if missed else 0
    for n, ok in rows:
        print("  [%s] %s" % ("PASS" if ok else "FAIL", n))
    if len(rows) != EXPECTED:
        print("CANNOT RUN: expected %d checks, made %d" % (EXPECTED, len(rows)))
        return 2
    failed = sum(1 for n, ok in rows if not ok)
    print("test-apikeep-units: %d checks, %d failed" % (len(rows), failed))
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
