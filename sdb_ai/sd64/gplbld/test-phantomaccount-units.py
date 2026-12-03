#!/usr/bin/env python3
"""test-phantomaccount-units.py - a phantom enters the account its parent stood in (RELEASE_1.1 424, spec draft 3, P1)

02 Dec 26 - New.  Spec parity/account-work-spec.md draft 3, P1, and a read-only review's findings 1 and 3: a phantom started by SDSYS after a
LOGTO was seeded as the administrator and landed in sdsys (kernel.c's seed, LOGIN's SDSYS case), and a member of a group account who started a
phantom there got their own account, not the group's.  Now:

  kernel.c      phantom_account_import(my_uptr) right after a phantom claims its cell (inside SHORT_CODE, before LOGIN can set the account)
  op_kernel.c   phantom_account_import keeps the cell's account; K_PHANTOM_ACCOUNT answers it to a $internal program only, "" otherwise
  keys.h        K_PHANTOM_ACCOUNT 87, and int$keys.h K$PHANTOM.ACCOUNT 87 (Windows range 58-89)
  login         a phantom whose parent stood in another account (not sdsys, not the user's own) enters it: before the forced-account and SDSYS
                cases, under LOGTO's test (from SDSYS, or in the account's group; not suspended), with K$ADMINISTRATOR cleared; and SH and
                OS.EXECUTE are off for a process from SDSYS outside sdsys

Reads source only.  NOT MEASURED HERE: that a phantom started on an install lands there - verify-accountwork.ps1's phantom case.
  python test-phantomaccount-units.py [--selftest]
"""
import os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
SD64 = os.path.normpath(os.path.join(HERE, os.pardir))
FILES = {
    "kernel": os.path.join(SD64, "gplsrc", "kernel.c"),
    "op_kernel": os.path.join(SD64, "gplsrc", "op_kernel.c"),
    "keys": os.path.join(SD64, "gplsrc", "keys.h"),
    "intkeys": os.path.join(SD64, "sdsys", "gpl.bp", "int$keys.h"),
    "login": os.path.join(SD64, "sdsys", "gpl.bp", "login"),
}


def load():
    out = {}
    for k, p in FILES.items():
        if not os.path.isfile(p):
            print("test-phantomaccount-units: NO TREE - missing " + p)
            sys.exit(2)
        with open(p, encoding="latin-1") as f:
            out[k] = f.read()
    return out


def code_b(t):
    """BASIC with whole-line comments removed (a line whose first non-blank is *)."""
    return "\n".join(l for l in t.split("\n") if not l.lstrip().startswith("*"))


def checks(s):
    rows = []

    def ck(name, ok, why=""):
        rows.append((name, bool(ok), why))

    k, ok_, keys, ik = s["kernel"], s["op_kernel"], s["keys"], s["intkeys"]
    lg = code_b(s["login"])

    m = re.search(r"if \(is_phantom\) \{\s*\n\s*my_uptr = UPtr\(phantom_user_index\);[^}]*?phantom_account_import\(my_uptr\);", k)
    ck("P1 kernel.c: a phantom takes its parent's account right after it claims its cell, inside SHORT_CODE", m is not None
       and k.find("StartExclusive(SHORT_CODE, 23);") < (m.start() if m else -1))
    ck("P2 op_kernel.c: phantom_account_import copies the cell's account, cleared first and bounded",
       re.search(r"void phantom_account_import\(USER_ENTRY \*uptr\) \{\s*\n\s*phantom_parent_account\[0\] = '\\0';\s*\n\s*if \(\(uptr != NULL\) && \(strlen\(\(char \*\)\(uptr->account\)\) <= MAX_ACCOUNT_NAME_LEN\)\)",
                 ok_) is not None)
    ck("P3 K_PHANTOM_ACCOUNT answers the parent's account to a $internal program only, '' otherwise",
       "case K_PHANTOM_ACCOUNT:\n      k_put_c_string((process.program.flags & HDR_INTERNAL) ? phantom_parent_account : \"\", &result);" in ok_)
    ck("P4 the key is 87 on both sides, and 87 is used by nothing else",
       re.search(r"#define K_PHANTOM_ACCOUNT\s+87\b", keys) is not None and re.search(r"\$define K\$PHANTOM\.ACCOUNT\s+87\b", ik) is not None
       and len(re.findall(r"#define K_\w+\s+87\b", keys)) == 1 and len(re.findall(r"\$define K\$[\w.]+\s+87\b", ik)) == 1)

    arm = lg.find("      case is.phantom and kernel(K$PHANTOM.ACCOUNT, 0) # ''")
    forced = lg.find("      case kernel(K$FORCED.ACCOUNT,0) # ''")
    sdsys = lg.find("      case upcase(@logname) = 'SDSYS' and (kernel(K$ADMINISTRATOR, -1)")
    ck("L1 LOGIN: the phantom arm comes before the forced-account and SDSYS cases", 0 < arm < forced < sdsys, "arm %d forced %d sdsys %d" % (arm, forced, sdsys))
    body = lg[arm:forced] if 0 < arm < forced else ""
    ck("L2 ...it is taken only for another account than sdsys and the user's own",
       "downcase(kernel(K$PHANTOM.ACCOUNT, 0)) # 'sdsys' and downcase(kernel(K$PHANTOM.ACCOUNT, 0)) # downcase(@logname)" in body)
    ck("L3 ...the account must be in the register, and the administrator flag is cleared before anything else is decided",
       "read acc.rec from acc.f, initial.account else" in body and 0 < body.find("void kernel(K$ADMINISTRATOR, 0)") < body.find("ph.ok = kernel(K$OS.SDSYS.USER, -1)"))
    ck("L4 ...LOGTO's test: from SDSYS, or the user in the account's group; a suspended account is refused; a refusal ends the connection",
       "if not(ph.ok) then ph.ok = is_grp_member(@logname, acc.rec<ACC$GROUP>)" in body
       and "if upcase(trim(acc.rec<ACC$SUSPENDED>)) = 'SUSPENDED' then ph.ok = @false" in body
       and re.search(r"if not\(ph\.ok\) then\s*\n\s*display sysmsg\(10051\)[^\n]*\n\s*audit\.reason = [^\n]+\n\s*goto terminate\.connection", body) is not None)
    ck("L5 LOGIN's gates: SH and OS.EXECUTE are off for a process from SDSYS outside sdsys, and only for it",
       "lg.from.sdsys = kernel(K$OS.SDSYS.USER, -1) and initial.account # 'sdsys'" in lg
       and "void kernel(K$SH,      not(lg.from.sdsys) and upcase(trim(acc.rec<ACC$SH>)) = 'YES')" in lg
       and "void kernel(K$OS.EXEC, not(lg.from.sdsys) and upcase(trim(acc.rec<ACC$OS.EXEC>)) = 'YES')" in lg
       and lg.find("lg.from.sdsys = ") < lg.find("void kernel(K$SH,      not(lg.from.sdsys)"))
    return rows


MUTANTS = [
    ("kernel.c never takes the parent's account", "kernel", "    phantom_account_import(my_uptr);\n", ""),
    ("the key answers anybody", "op_kernel", "(process.program.flags & HDR_INTERNAL) ? phantom_parent_account : \"\"", "phantom_parent_account"),
    ("the import keeps a stale account", "op_kernel", "  phantom_parent_account[0] = '\\0';\n  if ((uptr", "  if ((uptr"),
    ("int$keys.h has another number", "intkeys", "K$PHANTOM.ACCOUNT 87", "K$PHANTOM.ACCOUNT 88"),
    ("the phantom arm comes after the SDSYS case", "login", "      case is.phantom and kernel(K$PHANTOM.ACCOUNT, 0) # ''", "      case is.phantom and 0 and kernel(K$PHANTOM.ACCOUNT, 0) # ''"),
    ("the phantom keeps the administrator flag", "login", "         void kernel(K$ADMINISTRATOR, 0)\n         ph.ok = kernel(K$OS.SDSYS.USER, -1)\n", "         ph.ok = kernel(K$OS.SDSYS.USER, -1)\n"),
    ("any user's phantom enters any account", "login", "         if not(ph.ok) then ph.ok = is_grp_member(@logname, acc.rec<ACC$GROUP>)\n", "         ph.ok = @true\n"),
    ("a suspended account is entered", "login", "         if upcase(trim(acc.rec<ACC$SUSPENDED>)) = 'SUSPENDED' then ph.ok = @false\n", ""),
    ("SDSYS's phantom gets the account's shell", "login", "   void kernel(K$SH,      not(lg.from.sdsys) and upcase", "   void kernel(K$SH,      upcase"),
    ("sdsys's own sign-on loses its shell switches", "login", "lg.from.sdsys = kernel(K$OS.SDSYS.USER, -1) and initial.account # 'sdsys'", "lg.from.sdsys = kernel(K$OS.SDSYS.USER, -1)"),
]


def main():
    s = load()
    rows = checks(s)
    if "--selftest" in sys.argv:
        bad = [n for n, ok, w in rows if not ok]
        if bad:
            print("test-phantomaccount-units: CANNOT SELFTEST - the live files already fail %s" % bad)
            return 2
        missed = 0
        for label, name, old, new in MUTANTS:
            if s[name].count(old) != 1:
                print("  [FAIL] %s: the text to mutate matches %d times in %s, not once" % (label, s[name].count(old), name))
                missed += 1
                continue
            m = dict(s)
            m[name] = s[name].replace(old, new)
            caught = [n for n, ok, w in checks(m) if not ok]
            print("  [%s] %s%s" % ("pass" if caught else "FAIL", label, ("  <- " + caught[0]) if caught else "  NOT CAUGHT"))
            if not caught:
                missed += 1
        print("test-phantomaccount-units --selftest: %d of %d mutants caught" % (len(MUTANTS) - missed, len(MUTANTS)))
        return 1 if missed else 0
    for n, ok, w in rows:
        print("  [%s] %s%s" % ("PASS" if ok else "FAIL", n, ("   <- " + w) if (w and not ok) else ""))
    failed = sum(1 for n, ok, w in rows if not ok)
    if len(rows) != 9:
        print("CANNOT RUN: expected 9 checks, made %d" % len(rows))
        return 2
    print("test-phantomaccount-units: %d checks, %d failed" % (len(rows), failed))
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
