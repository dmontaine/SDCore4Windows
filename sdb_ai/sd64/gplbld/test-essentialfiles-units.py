#!/usr/bin/env python3
"""test-essentialfiles-units.py - DELETE.FILE refuses an account's essential files (RELEASE_1.1 457)

03 Dec 26 - New.  The owner, 3 Dec 2026: "The files essential to an accounts operation (BP included) should can not be deleted
unless the whole account is deleted"; the list he chose: BP, BP.OUT, $HOLD, $SAVEDLISTS and their dictionaries (VOC and $ACC were
refused already).  The same file in SD Core for Windows and SD Core Solo for Windows.

  E1  deletef: check.essential runs right after the VOC/$ACC refusal and before any part is touched, and a hit stops with 6132
  E2  check.essential: by VOC name (BP, BP.OUT, $HOLD, $SAVEDLISTS) or by the data or dictionary path being the account's own
      bp, bp.out, $hold or $svlists (with or without .dic), relative or in @path; no CONTINUE in its loop
  E3  6132 says the account needs it and that it goes only with the account

Reads source only.  NOT MEASURED HERE: DELETE.FILE BP on an install, and a second VOC name pointing at bp.
  python test-essentialfiles-units.py [--selftest]
"""
import os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
SD64 = os.path.normpath(os.path.join(HERE, os.pardir))
FILES = {
    "deletef": os.path.join(SD64, "sdsys", "gpl.bp", "deletef"),
    "msg": os.path.join(SD64, "sdsys", "messages", "6132"),
}
EXPECTED = 3

CALL = "   ess.why = ''\n   gosub check.essential\n   if ess.why # '' then\n      @system.return.code = -ER$VNF\n      stop sysmsg(6132, file.name)"
BANNED = "   locate upcase(file.name) in banned.files<1,1> setting pos then"
NAMES = "ess.names = 'BP':@vm:'BP.OUT':@vm:'$HOLD':@vm:'$SAVEDLISTS'"
OS = "ess.os = 'bp':@vm:'bp.out':@vm:'$hold':@vm:'$svlists':@vm:'bp.dic':@vm:'bp.out.dic':@vm:'$hold.dic':@vm:'$svlists.dic'"
PATHS = "ess.paths = voc.rec<2,1> : @vm : voc.rec<3,1>"
HOME = "if field(ess.p, '\\', 1, ess.n - 1) = ess.home then ess.last = field(ess.p, '\\', ess.n)"
REL = "ess.last = ess.p                                     ;* relative: in this account"


def load():
    out = {}
    for k, p in FILES.items():
        if not os.path.isfile(p):
            print("test-essentialfiles-units: NO TREE - missing " + p)
            sys.exit(2)
        with open(p, encoding="latin-1") as f:
            out[k] = f.read()
    print("inputs: " + ", ".join(FILES.values()))
    return out


def checks(s):
    rows = []

    def ck(name, ok):
        rows.append((name, bool(ok)))

    d = s["deletef"]
    i_ban = d.find(BANNED)
    i_call = d.find(CALL)
    i_data = d.find("   if delete.data then")
    ck("E1 check.essential runs after the VOC/$ACC refusal, before any part is deleted, and a hit stops with 6132",
       0 < i_ban < i_call < i_data and d.count("gosub check.essential") == 1)
    body = d[d.find("\ncheck.essential:"):]
    body = body[:body.find("\n   return\n\n") + 12] if "\n   return\n\n" in body else body
    ck("E2 by name or by a data/dictionary path that is the account's own bp, bp.out, $hold or $svlists (relative or in @path), no CONTINUE",
       "\ncheck.essential:" in d and NAMES in body and OS in body and PATHS in body and HOME in body and REL in body
       and "ess.home = downcase(change(@path, '/', '\\'))" in body and "continue" not in body.lower())
    ck("E3 6132 says the account needs it and it goes only with the account",
       s["msg"].startswith("Cannot delete %1: the account needs it, so it is deleted only with the account"))
    return rows


MUTANTS = [
    ("the check is never called", "deletef", "   gosub check.essential\n", "   null\n"),
    ("BP.OUT is not essential", "deletef", "'BP':@vm:'BP.OUT':@vm:'$HOLD'", "'BP':@vm:'$HOLD'"),
    ("the dictionary path is not looked at", "deletef", "ess.paths = voc.rec<2,1> : @vm : voc.rec<3,1>", "ess.paths = voc.rec<2,1>"),
    ("a path in another account counts as this one's", "deletef", HOME, "ess.last = field(ess.p, '\\', ess.n)"),
    ("$svlists.dic is left out", "deletef", ":@vm:'$svlists.dic'", ""),
    ("6132 back to its old words", "msg", "Cannot delete %1: the account needs it, so it is deleted only with the account", "Cannot delete system file %1"),
]


def main():
    s = load()
    rows = checks(s)
    if "--selftest" in sys.argv:
        bad = [n for n, ok in rows if not ok]
        if bad:
            print("test-essentialfiles-units: CANNOT SELFTEST - the live files already fail %s" % bad)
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
        print("test-essentialfiles-units --selftest: %d of %d mutants caught" % (len(MUTANTS) - missed, len(MUTANTS)))
        return 1 if missed else 0
    for n, ok in rows:
        print("  [%s] %s" % ("PASS" if ok else "FAIL", n))
    if len(rows) != EXPECTED:
        print("CANNOT RUN: expected %d checks, made %d" % (EXPECTED, len(rows)))
        return 2
    failed = sum(1 for n, ok in rows if not ok)
    print("test-essentialfiles-units: %d checks, %d failed" % (len(rows), failed))
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
