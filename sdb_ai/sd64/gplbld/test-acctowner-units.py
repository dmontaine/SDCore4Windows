#!/usr/bin/env python3
"""test-acctowner-units.py - what SDSYS makes in a user account is that account's (RELEASE_1.1 422, spec B4)

02 Dec 26 - New.  Spec parity/account-work-spec.md B4 (draft 2, agreed with Linux): a USER account's files are owned by its own Windows user;
a GROUP account's keep SDSYS's owner and are reached through the group.  Set at the named points, never on every WRITE.

  win32owner.c   only entries still owned by this process's user or Administrators; never a reparse point; two levels; SeRestorePrivilege
  op_kernel.c    K_ACCOUNT_OWNER (88): a $internal program in a session holding the flag or come from SDSYS; "OK"<FM>n | "ER"<FM>why
  acct_owner     the nearest registered directory; nothing for sdsys, shared, or a group account (not sdu_); the Windows user from sdu_<user>
  the points     cproc RUN.IN after revert.account; cproc LOGTO out of an account (the administrator's session); tool_entries after the IDE
                 and after a global change that changed something; createf for the administrator's session

Reads source only.  NOT MEASURED HERE: who owns the files on an install - verify-accountwork.ps1 T7.
  python test-acctowner-units.py [--selftest]
"""
import os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
SD64 = os.path.normpath(os.path.join(HERE, os.pardir))
GPLBP = os.path.join(SD64, "sdsys", "gpl.bp")
FILES = {
    "owner": os.path.join(SD64, "gplsrc", "win32owner.c"),
    "op_kernel": os.path.join(SD64, "gplsrc", "op_kernel.c"),
    "keys": os.path.join(SD64, "gplsrc", "keys.h"),
    "intkeys": os.path.join(GPLBP, "int$keys.h"),
    "acct_owner": os.path.join(GPLBP, "acct_owner"),
    "cproc": os.path.join(GPLBP, "cproc"),
    "tool_entries": os.path.join(GPLBP, "tool_entries"),
    "createf": os.path.join(GPLBP, "createf"),
}


def load():
    out = {}
    for k, p in FILES.items():
        if not os.path.isfile(p):
            print("test-acctowner-units: NO TREE - missing " + p)
            sys.exit(2)
        with open(p, encoding="latin-1") as f:
            out[k] = f.read()
    return out


def checks(s):
    rows = []

    def ck(name, ok):
        rows.append((name, bool(ok)))

    o, k = s["owner"], s["op_kernel"]
    ao = "\n".join(l for l in s["acct_owner"].split("\n") if not l.lstrip().startswith("*"))
    ck("W1 win32owner: an entry is changed only when its owner is this process's user or Administrators, and not already the target",
       "if (owner_is_ours(owner, self, admins) && !EqualSid(owner, target)) {" in o
       and "return ((self != NULL) && EqualSid(owner, self)) || ((admins != NULL) && EqualSid(owner, admins));" in o)
    ck("W2 ...a reparse point is never followed or changed, and the walk stops at two levels",
       re.search(r"if \(attr & FILE_ATTRIBUTE_REPARSE_POINT\)\s*\n\s*return 0;", o) is not None and "#define OWNER_DEPTH 2" in o
       and "if (!(attr & FILE_ATTRIBUTE_DIRECTORY) || (depth >= OWNER_DEPTH))" in o)
    ck("W3 ...the target must be a Windows USER (not a group), and SeRestorePrivilege is enabled for the call only",
       "(use != SidTypeUser)" in o and "owner_privilege(SE_RESTORE_NAME, 1, &old, &oldlen)" in o and "AdjustTokenPrivileges(t2, FALSE, &old, 0, NULL, NULL);" in o)
    # 3 Dec 26 (RELEASE_1.1 426, am1209 T8): the ANSI calls turned MSYS2's U+F0xx names (q?x, a|b) into '?' and the walk stopped at error 123
    ck("W4 ...the walk uses the wide calls only (a record id Windows reserves is a U+F0xx name), the account path read as UTF-8",
       all(c in o for c in ("GetFileAttributesW(path)", "FindFirstFileW(pattern, &fd)", "FindNextFileW(h, &fd)",
                            "GetNamedSecurityInfoW(path,", "SetNamedSecurityInfoW((LPWSTR)path,", "MultiByteToWideChar(CP_UTF8,",
                            'wcscpy(wpath, L"\\\\\\\\?\\\\");', "if (wp[k] == L'/')"))
       and re.search(r"\b(GetFileAttributesA|FindFirstFileA|FindNextFileA|GetNamedSecurityInfoA|SetNamedSecurityInfoA|WIN32_FIND_DATAA)\b", o) is None)
    ck("K1 K_ACCOUNT_OWNER: only a $internal program in a session holding the flag or come from SDSYS",
       "if (!(process.program.flags & HDR_INTERNAL) || !(MY_ADMIN() || sdsys_entered || win32_sdsys_desktop_ok(why, sizeof(why)))) {" in k)
    ck("K2 the key is 88 on both sides, and 88 is used by nothing else",
       re.search(r"#define K_ACCOUNT_OWNER\s+88\b", s["keys"]) is not None and re.search(r"\$define K\$ACCOUNT\.OWNER\s+88\b", s["intkeys"]) is not None
       and len(re.findall(r"#define K_\w+\s+88\b", s["keys"])) == 1 and len(re.findall(r"\$define K\$[\w.]+\s+88\b", s["intkeys"])) == 1)
    ck("A1 acct_owner: only the administrator's session (K$OS.SDSYS.USER), and nothing for sdsys, shared or a group account",
       re.search(r"if not\(kernel\(K\$OS\.SDSYS\.USER, -1\)\) then\s*\n\s*result = 'ER'", ao) is not None
       and "if best.id = 'sdsys' or best.id = 'shared' then return" in ao
       # 3 Dec 26 (RELEASE_1.1 422, as Linux 9867799c): a path in no registered account is 'ER', not 'OK' 0
       and re.search(r"if best\.id = '' then\s*\n\s*result = 'ER' : @fm : 'the path is in no registered account'\s*\n\s*return", ao) is not None
       and "if ao.group[1, 4] # 'sdu_' or len(ao.group) < 5 then return" in ao)
    ck("A2 ...the account is the NEAREST registered directory holding the path, at a separator, and the user is the sdu_ group's name",
       "if ao.n <= best.len then continue" in ao and "if win = ao.low or win[1, ao.n + 1] = ao.low : '\\' then" in ao
       and "result = kernel(K$ACCOUNT.OWNER, best.dir : @fm : ao.group[5, 9999])" in ao)
    cp, te, cf = s["cproc"], s["tool_entries"], s["createf"]
    ck("P1 the points: RUN.IN after revert.account; LOGTO out of an account by the administrator's session",
       "   gosub revert.account\n   void kernel(K$AUDIT, 'run.in end account=' : ri.acct)" in cp and "   call !acct_owner(acc.rec, ri.own.res)\n   return" in cp
       and "      call !acct_owner(account.path, logto.own.res)" in cp)
    ck("P2 ...the master files page after the IDE and after a global change that changed something; CREATE.FILE by the administrator's session",
       "execute sent\n   gosub drop.pointer\n   call !acct_owner(ap.f, own.res)" in te
       and re.search(r"if gnc<gk> > 0 then\s*\n\s*openpath @sdsys:@ds:'accounts' to gcaf then\s*\n\s*read gcar from gcaf, downcase\(gan<gk>\) then call !acct_owner", te) is not None
       and re.search(r"if kernel\(K\$OS\.SDSYS\.USER, -1\) then\s*\n\s*call !acct_owner\(", cf) is not None)
    return rows


MUTANTS = [
    ("any owner's file is taken", "owner", "if (owner_is_ours(owner, self, admins) && !EqualSid(owner, target)) {", "if (!EqualSid(owner, target)) {"),
    ("a link is followed", "owner", "  if (attr & FILE_ATTRIBUTE_REPARSE_POINT)\n    return 0;", "  if (0)\n    return 0;"),
    ("a group can be the owner", "owner", "(use != SidTypeUser)", "(use == SidTypeInvalid)"),
    ("the walk lists names in ANSI again", "owner", "  WIN32_FIND_DATAW fd;", "  WIN32_FIND_DATAA fd;"),
    ("the key answers anybody", "op_kernel", "|| !(MY_ADMIN() || sdsys_entered || win32_sdsys_desktop_ok(why, sizeof(why)))) {", ") {"),
    ("a group account's files are given away", "acct_owner", "   if ao.group[1, 4] # 'sdu_' or len(ao.group) < 5 then return", "   if len(ao.group) < 5 then return"),
    ("sdsys's own files are given away", "acct_owner", "if best.id = 'sdsys' or best.id = 'shared' then return", "if best.id = 'shared' then return"),
    ("a path in no account is OK 0 again", "acct_owner", "      result = 'ER' : @fm : 'the path is in no registered account'\n", ""),
    ("the first match wins, not the nearest", "acct_owner", "      if ao.n <= best.len then continue\n", ""),
    ("RUN.IN leaves SDSYS's object", "cproc", "   call !acct_owner(acc.rec, ri.own.res)\n", ""),
    ("LOGTO out leaves what SDSYS made", "cproc", "      call !acct_owner(account.path, logto.own.res)\n", ""),
    ("the IDE leaves SDSYS's program", "tool_entries", "   call !acct_owner(ap.f, own.res)", "   null"),
    ("CREATE.FILE leaves SDSYS's file", "createf", "      call !acct_owner((if create.data then data.path else dict.path), own.res)", "      null"),
]


def main():
    s = load()
    rows = checks(s)
    if "--selftest" in sys.argv:
        bad = [n for n, ok in rows if not ok]
        if bad:
            print("test-acctowner-units: CANNOT SELFTEST - the live files already fail %s" % bad)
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
        print("test-acctowner-units --selftest: %d of %d mutants caught" % (len(MUTANTS) - missed, len(MUTANTS)))
        return 1 if missed else 0
    for n, ok in rows:
        print("  [%s] %s" % ("PASS" if ok else "FAIL", n))
    if len(rows) != 10:
        print("CANNOT RUN: expected 10 checks, made %d" % len(rows))
        return 2
    failed = sum(1 for n, ok in rows if not ok)
    print("test-acctowner-units: %d checks, %d failed" % (len(rows), failed))
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
