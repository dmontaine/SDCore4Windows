#!/usr/bin/env python3
"""test-lockundo-units.py - an undo file in SDSYS's own account is SYSTEM's and Administrators' alone (RELEASE_1.1 435)

03 Dec 26 - New.  The owner, 3 Dec 2026: "Yes, lock them".  test-sysdirlock L7 found SDSYS's &entries.undo& inheriting sdusers (RX),
so every SD user could read records copy.to.account, the master files page and a bulk update keep there from other accounts.

  tk_lockundo    in SDSYS's own directory only: the data directory and name.dic get /inheritance:r and SYSTEM + Administrators (F), by SID;
                 ok only when icacls is SHOWN to have done both (two "UNDO LOCKED:" lines, no "UNDO NOT LOCKED:", exit 0); elsewhere ok untouched
  the callers    tool_entries and tool_bulk check.undo call it after $tk_ownfile on every use; acc_copy keep.old calls it before clearfile and
                 refuses on a failure
  sysdirlock     test-sysdirlock-units.ps1 classes the four names

Reads source only.  NOT MEASURED HERE: the ACL on an install - icacls of C:\\ProgramData\\SD\\sdsys\\&entries.undo& after a replace.
  python test-lockundo-units.py [--selftest]
"""
import os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
SD64 = os.path.normpath(os.path.join(HERE, os.pardir))
GPLBP = os.path.join(SD64, "sdsys", "gpl.bp")
FILES = {
    "lock": os.path.join(GPLBP, "tk_lockundo"),
    "tool_entries": os.path.join(GPLBP, "tool_entries"),
    "tool_bulk": os.path.join(GPLBP, "tool_bulk"),
    "acc_copy": os.path.join(GPLBP, "acc_copy"),
    "sysdirlock": os.path.join(HERE, "test-sysdirlock-units.ps1"),
    "iss": os.path.join(HERE, "sd.iss"),
}
EXPECTED = 8


def load():
    out = {}
    for k, p in FILES.items():
        if not os.path.isfile(p):
            print("test-lockundo-units: NO TREE - missing " + p)
            sys.exit(2)
        with open(p, encoding="latin-1") as f:
            out[k] = f.read()
    return out


def code(text):
    return "\n".join(l for l in text.split("\n") if not l.lstrip().startswith("*"))


def checks(s):
    rows = []

    def ck(name, ok):
        rows.append((name, bool(ok)))

    lk = code(s["lock"])
    ck("L1 tk_lockundo is $internal and catalogued $tk_lockundo",
       "$internal\nsubroutine tk_lockundo(fv, name, ok, why)\n$catalog $tk_lockundo" in lk)
    ck("L2 ...only a file standing directly in SDSYS's own directory is locked; anywhere else ok = 1 and nothing runs",
       "lwd = field(lwp, '\\', 1, dcount(lwp, '\\') - 1)" in lk
       and re.search(r"if downcase\(lwd\) # downcase\(lws\) then\s*\n\s*ok = 1\s.*\n\s*return", lk) is not None
       and "lws = kernel(K$WINPATH, @sdsys)" in lk)
    # 03 Dec 26 - RELEASE_1.1 455 (the owner: "only sdsys ... not every administrator"; SYSTEM stays as Linux's root): the SDSYS
    # account (COMPUTERNAME\SDSYS resolved to its SID) and SYSTEM, owner SDSYS, Administrators' grant removed.
    ck("L3 ...the data directory AND name.dic, inheritance removed, the SDSYS account and SYSTEM by SID, owner SDSYS, Administrators out",
       "foreach ($p in @('\" : lwp : \"', '\" : lwp : \".dic'))" in lk
       and "New-Object Security.Principal.NTAccount($env:COMPUTERNAME, 'SDSYS')" in lk
       and "/inheritance:r /grant:r '*S-1-5-18:(OI)(CI)(F)' ('*' + $sid + ':(OI)(CI)(F)') 2>&1" in lk
       and "/remove:g '*S-1-5-32-544' /T /C" in lk
       and "/setowner ('*' + $sid) /T /C" in lk
       and "S-1-5-32-544:(OI)" not in lk and "sdusers" not in lk)
    ck("L4 ...ok only when READ BACK: every item grants exactly SYSTEM and SDSYS, is owned by SDSYS, the file does not inherit; two 'UNDO LOCKED:', exit 0",
       "if lerr = 0 and ldone = 2 and lbad = 0 then" in lk
       and "$want = (@('S-1-5-18', $sid) | Sort-Object) -join ','" in lk
       and "if ($s -ne $want) {" in lk and "elseif ($own -ne $sid) {" in lk
       and "(-not $a.AreAccessRulesProtected)" in lk
       and "Get-ChildItem -LiteralPath $p -Recurse -Force" in lk
       and "Write-Output 'UNDO NOT LOCKED: the SDSYS Windows account was not found'; exit 1" in lk
       and "$e = 1; Write-Output ('UNDO NOT LOCKED: ' + $p + ' is missing')" in lk
       and re.search(r"^\s*ok = 0\s*$", lk, re.M) is not None)
    iss = s["iss"]
    ck("U1 the uninstaller takes back the four undo parts (takeown, Administrators F) before the database is deleted",
       "procedure UndoDelGrant(const P: String);" in iss
       and all("UndoDelGrant(AddBackslash(DataPath) + 'sdsys\\%s');" % n in iss for n in ("&entries.undo&", "&entries.undo&.dic", "&bulk.undo&", "&bulk.undo&.dic"))
       and 0 < iss.find("UndoDelGrant(AddBackslash(DataPath) + 'sdsys\\&bulk.undo&.dic');") < iss.find("DbFailed := not DelTree(DataPath, True, True, True)"))
    ck("C1 the pages: check.undo calls it after $tk_ownfile, so every use is locked (an earlier release's open file too)",
       all("   call $tk_ownfile(uf, UNDOF, uck, ucw)\n   if uck then call $tk_lockundo(uf, UNDOF, uck, ucw)" in s[k] for k in ("tool_entries", "tool_bulk")))
    ck("C2 copy.to.account: keep.old locks before clearfile, and a failure replaces nothing",
       re.search(r"call \$tk_lockundo\(uf, UNDOF, ulk, ulw\)\s*\n\s*if not\(ulk\) then\s*\n\s*close uf\s*\n\s*why = ulw\s*\n\s*return\s*\n\s*end\s*\n\s*clearfile uf",
                 code(s["acc_copy"])) is not None)
    ck("S1 test-sysdirlock classes the four names",
       all("'%s'" % n in s["sysdirlock"] for n in ("&entries.undo&", "&entries.undo&.dic", "&bulk.undo&", "&bulk.undo&.dic")))
    return rows


MUTANTS = [
    ("every account's undo file is locked", "lock", "   if downcase(lwd) # downcase(lws) then", "   if 0 then"),
    ("the dictionary is left open", "lock", "', '\" : lwp : \".dic'))", "'))"),
    ("sdusers keeps read", "lock", "('*' + $sid + ':(OI)(CI)(F)') 2>&1", "('*' + $sid + ':(OI)(CI)(F)') 'sdusers:(OI)(CI)(RX)' 2>&1"),
    ("Administrators granted again", "lock", "'*S-1-5-18:(OI)(CI)(F)' ('*'", "'*S-1-5-18:(OI)(CI)(F)' '*S-1-5-32-544:(OI)(CI)(F)' ('*'"),
    ("Administrators' grant left in place", "lock", "/remove:g '*S-1-5-32-544' /T /C", "/T /C"),
    ("the owner is not set", "lock", "/setowner ('*' + $sid) /T /C", "/T /C"),
    ("any grant passes the read-back", "lock", "if ($s -ne $want) {", "if ($false) {"),
    ("any owner passes the read-back", "lock", "elseif ($own -ne $sid) {", "elseif ($false) {"),
    ("the uninstaller forgets &bulk.undo&", "iss", "    UndoDelGrant(AddBackslash(DataPath) + 'sdsys\\&bulk.undo&');\n", ""),
    ("inheritance is kept", "lock", "$p /inheritance:r /grant:r", "$p /grant:r"),
    ("one lock is enough", "lock", "ldone = 2 and", "ldone >= 1 and"),
    ("the exit code is not read", "lock", "if lerr = 0 and ldone", "if ldone"),
    ("the master files page skips it", "tool_entries", "   if uck then call $tk_lockundo(uf, UNDOF, uck, ucw)", "   null"),
    ("bulk skips it", "tool_bulk", "   if uck then call $tk_lockundo(uf, UNDOF, uck, ucw)", "   null"),
    ("copy.to.account writes anyway", "acc_copy", "      close uf\n      why = ulw\n      return\n", "      null\n"),
    ("the guard forgets &bulk.undo&.dic", "sysdirlock", ",'&bulk.undo&.dic')", ")"),
]


def main():
    s = load()
    rows = checks(s)
    if "--selftest" in sys.argv:
        bad = [n for n, ok in rows if not ok]
        if bad:
            print("test-lockundo-units: CANNOT SELFTEST - the live files already fail %s" % bad)
            return 2
        missed = 0
        for label, name, old, new in MUTANTS:
            if s[name].count(old) != 1:
                print("  [FAIL] %s: the text to mutate matches %d times in %s, not once" % (label, s[name].count(old), name))
                missed += 1
                continue
            m = dict(s)
            m[name] = s[name].replace(old, new)
            caught = [n for n, ok in checks(m) if not ok]
            print("  [%s] %s%s" % ("pass" if caught else "FAIL", label, ("  <- " + caught[0]) if caught else "  NOT CAUGHT"))
            if not caught:
                missed += 1
        print("test-lockundo-units --selftest: %d of %d mutants caught" % (len(MUTANTS) - missed, len(MUTANTS)))
        return 1 if missed else 0
    for n, ok in rows:
        print("  [%s] %s" % ("PASS" if ok else "FAIL", n))
    if len(rows) != EXPECTED:
        print("CANNOT RUN: expected %d checks, made %d" % (EXPECTED, len(rows)))
        return 2
    failed = sum(1 for n, ok in rows if not ok)
    print("test-lockundo-units: %d checks, %d failed" % (len(rows), failed))
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
