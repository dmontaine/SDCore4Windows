"""test-logtoback-units.py - the administrator's way back to SDSYS with LOGTO (RELEASE_1.1 310), held in the source.

    python test-logtoback-units.py              the checks
    python test-logtoback-units.py --selftest   each mutant below must turn a check red (the live files are not touched)

Owner, 15 Nov 2026: "the admin needs to be able to logto a users account and then log back to sdsys without having to log out
each time".  Linux b9e63f17 (S.246) asks K$ADMINISTRATOR, which its LOGTO keeps; Windows clears that flag leaving SDSYS, so the
Windows form asks kernel key 174, K$OS.SDSYS.USER (agreed with Linux, mail T1625): the process token is the LOCAL account SDSYS
by SID, an interactive logon, elevated.  These checks hold that the gate is exactly that and nothing wider:

  K1  keys.h and int$keys.h both define the key as 174
  K2  op_kernel.c answers it from win32_sdsys_desktop_ok() and reads no argument
  W1  win32_sdsys_desktop_ok() compares the token's user with the LOCAL SDSYS by SID (EqualSid), as win32_job_token_ok() does
  W2  ...requires INTERACTIVE, refuses NETWORK, and requires BUILTIN\\Administrators enabled
  C1  cproc refuses LOGTO SDSYS unless the key says yes, before any register read (the refusal is 10002, audited)
  C2  ...run.in's refusal (15073) comes BEFORE it, so a run cannot come back this way
  C3  ...the way back enters @sdsys itself (never a register path) and is the only thing that skips logto.authorised

It cannot say the key answers 1 for a real SDSYS desktop and 0 for anything else: that is the VM witness the row owes.
Exit 0 all pass, 1 a check failed, 2 could not run.

START-HISTORY:
15 Nov 26  New (RELEASE_1.1 310).
END-HISTORY
"""
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
SD = os.path.normpath(os.path.join(HERE, os.pardir))
FILES = {
    "keys": "gplsrc/keys.h",
    "intkeys": "sdsys/gpl.bp/int$keys.h",
    "opk": "gplsrc/op_kernel.c",
    "jm": "gplsrc/win32jobmark.c",
    "cproc": "sdsys/gpl.bp/cproc",
}


def load():
    out = {}
    for k, rel in FILES.items():
        p = os.path.join(SD, rel)
        if not os.path.isfile(p):
            print("CANNOT RUN: %s not found" % p)
            sys.exit(2)
        with open(p, encoding="latin-1") as f:
            out[k] = f.read().replace("\r\n", "\n")
    return out


def code_c(s):
    return re.sub(r"/\*.*?\*/", "", s, flags=re.S)


def code_b(s):
    return "\n".join(re.sub(r"\s*;\*.*$", "", ln) for ln in s.split("\n") if not ln.lstrip().startswith("*"))


def between(s, a, b):
    i = s.find(a)
    if i < 0:
        return ""
    j = s.find(b, i + len(a))
    return s[i:j if j > 0 else len(s)]


def checks(s):
    rows = []

    def ck(name, ok, why=""):
        rows.append((name, bool(ok), why))

    ck("K1 keys.h K_OS_SDSYS_USER and int$keys.h K$OS.SDSYS.USER are both 174",
       re.search(r"^#define K_OS_SDSYS_USER\s+174\b", s["keys"], re.M) and re.search(r"^\s*\$define K\$OS\.SDSYS\.USER\s+174\b", s["intkeys"], re.M))
    opk = code_c(s["opk"])
    case = between(opk, "case K_OS_SDSYS_USER:", "break;")
    ck("K2 op_kernel.c answers K_OS_SDSYS_USER from sdsys_entered or win32_sdsys_desktop_ok() and reads no argument",
       "result.data.value = (sdsys_entered || win32_sdsys_desktop_ok(" in case and "k_get" not in case and "descr" not in case, case[:120])
    # 18 Nov 26 - the owner: "log back into sdsys as on linux".  sdsys_entered is set ONLY with the $internal USR_ADMIN grant, never cleared.
    adm = between(opk, "case K_ADMINISTRATOR:", "break;")
    ck("K3 sdsys_entered is set only inside K_ADMINISTRATOR's $internal grant, starts 0, and nothing clears it",
       "if (process.program.flags & HDR_INTERNAL) {\n          SET_MY_PRIV(USR_ADMIN, n > 0);\n          if (n > 0) sdsys_entered = 1;" in adm
       and "Private int sdsys_entered = 0;" in opk and opk.count("sdsys_entered = ") == 2, adm[:160])
    jm = code_c(s["jm"])
    fn = between(jm, "int win32_sdsys_desktop_ok(char *why, size_t whylen)\n{", "\nint win32_job_admin_path")
    ck("W1 win32_sdsys_desktop_ok() compares the process user with the LOCAL SDSYS by SID",
       'snprintf(acct, sizeof(acct), "%s\\\\SDSYS", comp);' in fn and "LookupAccountNameA(NULL, acct" in fn and "use != SidTypeUser" in fn
       and "if (!EqualSid(user, (PSID)sbuf)) {" in fn and "OpenProcessToken(GetCurrentProcess(), TOKEN_QUERY, &tok)" in fn)
    ck("W2 ...and requires an interactive, non-network, elevated token, every failure answering 0",
       "member(WinInteractiveSid, &inter)" in fn and "member(WinNetworkSid, &net)" in fn and "member(WinBuiltinAdministratorsSid, &admins)" in fn
       and "if (!inter || net) {" in fn and "if (!admins) {" in fn and fn.count("return 1;") == 1)
    cp = code_b(s["cproc"])
    lg = between(cp, "\nint.logto:", "\nlogto.authorised:")
    ri = lg.find("if ri.active = 1 then")     # 02 Dec 26 (RELEASE_1.1 424, P2): a run in this session only; run.in's child (2) LOGTOs as its user
    # 17 Nov 26 - four-version audit round 1 (P-3266): Linux's forms - the name compared lower case, 10002 shown a line at a time
    # (lg.msg), and Linux's audit words.
    gate = lg.find("into.sdsys = (downcase(new.account) = \"sdsys\")")
    refuse = lg.find("if into.sdsys and not(kernel(K$OS.SDSYS.USER, -1)) then")
    msg = lg.find("lg.msg = sysmsg(10002)", refuse)
    audit = lg.find("void kernel(K$AUDIT, 'logto refused account=sdsys reason=sdsys is entered by its own session only')", refuse)
    reg = lg.find("openpath @sdsys:@ds:'accounts' to acc.f then")
    ck("C1 cproc refuses LOGTO SDSYS unless K$OS.SDSYS.USER, before the register is read (10002, audited)",
       0 <= gate < refuse < msg < audit < reg and lg.count("if into.sdsys and not(kernel(K$OS.SDSYS.USER, -1)) then") == 1, "gate %d refuse %d msg %d audit %d reg %d" % (gate, refuse, msg, audit, reg))
    # 02 Dec 26 RELEASE_1.1 424 (spec draft 3, P1): the mark is asked twice more in int.logto, and only for these: no ON.LOGTO of another
    #   account in a session that came from SDSYS, and logto.admin (no LOGIN paragraph, no home screen for the administrator's LOGTO).
    #   (The range read as int.logto runs on through load.account.switches, which asks it once for SH and OS.EXECUTE.)
    #   02 Dec 26 RELEASE_1.1 421 (spec draft 4, Linux 14190): and once more for the rule that, away from SDSYS, such a session takes LOGTO only
    #   when typed at the command prompt (K$CPROC.LEVEL 1, not in a paragraph), refused with 15190 and audited, before anything is changed.
    ck("C1c ...away from SDSYS a session from SDSYS takes LOGTO only typed at the prompt (15190), after the run.in and SDRADMIN refusals and before the sdsys test",
       re.search(r"if kernel\(K\$OS\.SDSYS\.USER, -1\) and downcase\(who\) # 'sdsys' then\s*\n\s*if kernel\(K\$CPROC\.LEVEL, 0\) # 1 or in\.paragraph then\s*\n\s*display sysmsg\(15190\)", lg) is not None
       and "' reason=not typed at the command prompt')" in lg
       and 0 <= ri < lg.find("display sysmsg(15190)") < gate)
    ck("C1b ...and the mark is asked in int.logto only for that refusal, the prompt rule, the ON.LOGTO gate, logto.admin and load.account.switches (P1)",
       lg.count("K$OS.SDSYS.USER") == 5
       and "if not(kernel(K$OS.SDSYS.USER, -1)) or downcase(who) = 'sdsys' then" in lg and "logto.admin = kernel(K$OS.SDSYS.USER, -1)" in lg
       and "lsw.from.sdsys = kernel(K$OS.SDSYS.USER, -1)" in lg,
       "count %d" % lg.count("K$OS.SDSYS.USER"))
    ck("C2 ...run.in's refusal (15073) comes before it", 0 <= ri < refuse and "display sysmsg(15073" in lg[ri:refuse])
    back = lg.find("if into.sdsys then\n      acc.rec = @sdsys\n      new.account = 'sdsys'\n   end")
    auth = lg.find("if into.sdsys then logto.ok = @true else gosub logto.authorised")
    ck("C3 ...the way back enters @sdsys itself after the register read, and only into.sdsys skips logto.authorised",
       reg < back < auth and lg.count("gosub logto.authorised") == 1 and lg.count("logto.ok = @true") == 1, "back %d auth %d" % (back, auth))
    # 03 Dec 26 - RELEASE_1.1 420 (spec B1, as Linux S.319's "if not(logto.marked) and not(is_grp_member(...))"): a session that came from SDSYS
    #   enters any registered account; everyone else needs the group.  verify-accountwork w1204 T3 found it missing (SDSYS's Windows user is in no sdu_ group).
    la = between(cp, "\nlogto.authorised:", "\n* ======")
    sus = la.find("if upcase(trim(acc.record<ACC$SUSPENDED>, ' ', 'B')) = 'SUSPENDED' then")
    mark = la.find("if not(kernel(K$OS.SDSYS.USER, -1)) and not(is_grp_member(@logname,acc.record<ACC$GROUP>)) then\n      display sysmsg(10003)")
    ck("C4 logto.authorised: the mark (K$OS.SDSYS.USER) or the account's group admits, after the suspension refusal (as Linux S.319)",
       0 < sus < mark and la.count("is_grp_member(") == 1, "suspended %d mark %d" % (sus, mark))
    return rows


MUTANTS = [
    ("cproc", "the gate is not asked", "if into.sdsys and not(kernel(K$OS.SDSYS.USER, -1)) then", "if into.sdsys and @false then"),
    ("cproc", "the way back takes the register's path", "      acc.rec = @sdsys\n      new.account = 'sdsys'", "      new.account = 'sdsys'"),
    ("cproc", "every account skips the group test", "if into.sdsys then logto.ok = @true else gosub logto.authorised", "logto.ok = @true"),
    ("cproc", "SDSYS's session needs the group again", "   if not(kernel(K$OS.SDSYS.USER, -1)) and not(is_grp_member(@logname,acc.record<ACC$GROUP>)) then",
     "   if not(is_grp_member(@logname,acc.record<ACC$GROUP>)) then"),
    ("cproc", "the mark admits anyone", "   if not(kernel(K$OS.SDSYS.USER, -1)) and not(is_grp_member(@logname,acc.record<ACC$GROUP>)) then",
     "   if @false and not(is_grp_member(@logname,acc.record<ACC$GROUP>)) then"),
    ("jm", "a network logon is let in", "    if (!inter || net) {", "    if (!inter) {"),
    ("jm", "an unelevated token is let in", "    if (!admins) {\n        snprintf(why, whylen, \"the process is not elevated\");\n        return 0;\n    }\n    return 1;\n}\n\nint win32_job_admin_path",
     "    return 1;\n}\n\nint win32_job_admin_path"),
    ("jm", "any account named SDSYS (no SID test)", "    if (!EqualSid(user, (PSID)sbuf)) {\n        snprintf(why, whylen, \"the process is not the local account SDSYS\");\n        return 0;\n    }\n    if (!member(WinNetworkSid",
     "    if (!member(WinNetworkSid"),
    ("opk", "the key reads a caller's argument", "      result.data.value = (sdsys_entered || win32_sdsys_desktop_ok(sdsys_why, sizeof(sdsys_why))) ? 1 : 0;", "      k_get_int(descr);\n      result.data.value = 1;"),
    ("opk", "any program may set the flag", "        if (process.program.flags & HDR_INTERNAL) {\n          SET_MY_PRIV(USR_ADMIN, n > 0);\n          if (n > 0) sdsys_entered = 1;",
     "        if (n > 0) sdsys_entered = 1;\n        if (process.program.flags & HDR_INTERNAL) {\n          SET_MY_PRIV(USR_ADMIN, n > 0);"),
    ("opk", "the way out clears the flag", "          if (n > 0) sdsys_entered = 1;", "          sdsys_entered = (n > 0);"),
    ("opk", "the flag is not asked", "(sdsys_entered || win32_sdsys_desktop_ok(", "(win32_sdsys_desktop_ok("),
    ("cproc", "a program's LOGTO away from SDSYS is taken (02 Dec 26, 15190)", "      if kernel(K$CPROC.LEVEL, 0) # 1 or in.paragraph then", "      if @false then"),
    ("cproc", "a paragraph's LOGTO away from SDSYS is taken (02 Dec 26, 15190)", "      if kernel(K$CPROC.LEVEL, 0) # 1 or in.paragraph then", "      if kernel(K$CPROC.LEVEL, 0) # 1 then"),
]


def main():
    s = load()
    if "--selftest" in sys.argv:
        base_red = [r[0] for r in checks(s) if not r[1]]
        if base_red:
            print("CANNOT SELFTEST: the live files already fail %s; a mutant could not be told from them" % base_red)
            return 2
        bad = 0
        for key, what, old, new in MUTANTS:
            if old not in s[key]:
                print("  [MUTANT CANNOT APPLY] %s: %s" % (key, what))
                bad += 1
                continue
            m = dict(s)
            m[key] = s[key].replace(old, new, 1)
            red = [r[0] for r in checks(m) if not r[1]]
            print("  [%s] %s: %s%s" % ("CAUGHT" if red else "MISSED", key, what, (" -> " + red[0][:40]) if red else ""))
            if not red:
                bad += 1
        print("test-logtoback-units --selftest: %d of %d mutants caught" % (len(MUTANTS) - bad, len(MUTANTS)))
        return 1 if bad else 0
    rows = checks(s)
    for name, ok, why in rows:
        print("  [%s] %s%s" % ("PASS" if ok else "FAIL", name, ("   <- " + why) if (not ok and why) else ""))
    if len(rows) != 11:     # 02 Dec 26: C1b added (RELEASE_1.1 424), C1c (RELEASE_1.1 421); 03 Dec 26: C4 (RELEASE_1.1 420)
        print("CANNOT RUN: expected 11 checks, made %d" % len(rows))
        return 2
    failed = sum(1 for r in rows if not r[1])
    print("test-logtoback-units: %d checks, %d failed" % (len(rows), failed))
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
