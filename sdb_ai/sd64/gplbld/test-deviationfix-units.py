#!/usr/bin/env python3
"""test-deviationfix-units.py - three choices the 3 Dec deviation re-check (RELEASE_1.1 423) found, made Linux's.

  python sdb_ai/sd64/gplbld/test-deviationfix-units.py
  python sdb_ai/sd64/gplbld/test-deviationfix-units.py --selftest

WHAT IT HOLDS, read off the source (no install, no SD, no elevation):

  A1-A3  RELEASE_1.1 431 (record row 21): REMOTE.API takes effect without a restart.  K$API.LISTEN (89) puts ON / LOCAL / OFF in the
         segment, only for a $internal program holding the flag; sdwind compares the segment with what it opened on every pass and
         reopens; REMOTEAPI calls the key when the listener moved and asks no restart question.
  P1-P3  RELEASE_1.1 433 (record row 36): the installer asks SDSYS's SD Core password.  finish-install.ps1 runs gpl.bp SDSYS_PW_SETUP
         under the one-shot internal marker, after the SDSYS Windows password, and reads $cred afterwards; the program uses LOGIN's rule
         (!PW_COMPLEX) and !CRED_SET for sdsys, takes the password HIDDEN, and never displays it.
  K1-K2  RELEASE_1.1 434 (record row 37): "delete the database, keep the configuration" keeps sd-tls with sd.conf, and "delete the
         configuration, keep the database" removes sd-tls with sd.conf.

NOT MEASURED HERE: that sdwind's new socket answers (a cycle and remote.api on/local/off with a client), that the password prompt
appears in the installer's window, and what the uninstaller leaves.  Exit 0 every row held, 1 a row failed, 2 a file is missing.
"""
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
SD64 = os.path.dirname(HERE)
FILES = {
    "sdwind": os.path.join(SD64, "gplsrc", "sdwind.c"),
    "op_kernel": os.path.join(SD64, "gplsrc", "op_kernel.c"),
    "keys": os.path.join(SD64, "gplsrc", "keys.h"),
    "intkeys": os.path.join(SD64, "sdsys", "gpl.bp", "int$keys.h"),
    "remoteapi": os.path.join(SD64, "sdsys", "gpl.bp", "remoteapi"),
    "finish": os.path.join(HERE, "finish-install.ps1"),
    "pwsetup": os.path.join(SD64, "sdsys", "gpl.bp", "sdsys_pw_setup"),
    "iss": os.path.join(HERE, "sd.iss"),
    "check": os.path.join(HERE, "check-install.ps1"),
    "acccopy": os.path.join(SD64, "sdsys", "gpl.bp", "acc_copy"),
}


def read(p):
    with open(p, encoding="latin-1", newline="") as f:
        return f.read()


def rows(t):
    out = []
    sw = t["sdwind"]
    loop = sw[sw.find("  while (!terminate) {"):]
    loop = loop[:loop.find("    FD_ZERO(&rd);")]
    out.append(("A1", "sdwind: on every pass, a change of the segment's api_port or api_local closes the listener and opens the new one",
                "if (((int)sysseg->api_port != api_open_port) || ((sysseg->api_local != 0) != api_open_local)) {" in loop
                and "close(api_listener);" in loop and "api_listener = open_api_listener(api_open_port, api_open_local);" in loop
                and "api_open_port = (int)sysseg->api_port;\n  api_open_local = (sysseg->api_local != 0);" in sw))
    ok = t["op_kernel"]
    kc = ok[ok.find("    case K_API_LISTEN:"):]
    kc = kc[:kc.find("      break;\n\n")]
    out.append(("A2", "K$API.LISTEN (89, both key files): only a $internal program holding the flag; ON, LOCAL or OFF, nothing else",
                "#define K_API_LISTEN         89" in t["keys"] and "$define K$API.LISTEN      89" in t["intkeys"]
                and "if (!(process.program.flags & HDR_INTERNAL) || !MY_ADMIN() ||" in kc
                and '!strcmp(w, "OFF")' in kc and '!strcmp(w, "ON") || !strcmp(w, "LOCAL")' in kc
                and "sysseg->api_port = SD_API_PORT;" in kc and "result.data.value = 1;" in kc))
    ra = t["remoteapi"]
    moved = ra.find("   if not(port.moved) then\n      stop\n   end\n")
    after = ra[moved:]
    out.append(("A3", "REMOTEAPI: when the listener moved it tells the running SD (K$API.LISTEN) and stops; no restart question is reached",
                moved > 0 and "   if kernel(K$API.LISTEN, action) then stop\n   stop sysmsg(10136)" in after
                and after.find("if kernel(K$API.LISTEN, action) then stop") < after.find("display sysmsg(10135)")))
    fi = t["finish"]
    win = fi.find("Set-SdsysPassword -LogFile $SdsysLog -Existing")
    sdp = fi.find("'-internal', '-QUIET', 'RUN', 'gpl.bp', 'SDSYS_PW_SETUP'")
    att = fi.find("if ($AttachAsks) {\n    $AttachStep")
    sec = fi[win:att] if 0 < win < att else ""
    out.append(("P1", "finish-install: after the SDSYS Windows password and before the attached account's, it runs SDSYS_PW_SETUP under the "
                "one-shot internal marker, then reads $cred rather than believing it",
                0 < win < sdp < att and "$marked = Set-SdInternalMarker -SdsysDir $SysDir -Writer 'finish-install'" in sec
                and "if ($marked) { $null = Remove-SdInternalMarker -SdsysDir $SysDir }" in sec
                and "if (-not (Test-SdCredentialSet -Path $sdsysCred)) {" in sec and "if ($SdsysAsks) {" in sec))
    pw = t["pwsetup"]
    out.append(("P2", "SDSYS_PW_SETUP: LOGIN's rule and writer for sdsys, both entries HIDDEN, three tries, Enter changes nothing",
                "deffun pw_complex(pw) calling '!pw_complex'" in pw and "input pw1 HIDDEN" in pw and "input pw2 HIDDEN" in pw
                and "acct = 'sdsys'" in pw and "call !CRED_SET(acct, pw1, ok)" in pw and "max.tries = 3" in pw
                and "if pw1 = '' then" in pw))
    shown = [l for l in pw.splitlines() if re.search(r"\b(display|crt|print)\b.*\bpw[12]\b", l) and not l.lstrip().startswith("*")]
    out.append(("P3", "SDSYS_PW_SETUP never displays the password, and clears it after the write", not shown and "pw1 = '' ; pw2 = ''" in pw,
                "%s" % shown))
    iss = t["iss"]
    # 3 Dec 26 (Linux mail T1145, deletesdcore.sh 486-502, 675): the TLS identity follows the DATABASE, the remote-API setting (sdsys-api) the CONFIGURATION
    out.append(("K1", "uninstall, delete the database and keep the configuration: sd.conf and sd-tls\\sdsys-api are kept, the TLS identity goes",
                "DbFailed := not DelTreeExceptOne(DataPath, 'sd.conf', 'sd-tls');" in iss
                and "if not DelTreeExceptOne(AddBackslash(DataPath) + 'sd-tls', 'sdsys-api', '') then" in iss
                and "function DelTreeExceptOne(const Root, KeepName, KeepName2: String): Boolean;" in iss
                and "((KeepName2 = '') or (CompareText(FR.Name, KeepName2) <> 0)) then" in iss))
    cb = iss[iss.find("  else if ConfDelete then"):]
    cb = cb[:cb.find("  { WHEN BOTH WENT")]
    out.append(("K2", "uninstall, delete the configuration and keep the database: sdsys-api goes with sd.conf, the TLS identity stays, "
                "and a failure is reported",
                "if not DeleteFile(AddBackslash(DataPath) + 'sd-tls\\sdsys-api') then" in cb and "ConfFailed := True;" in cb
                and "DelTree(AddBackslash(DataPath) + 'sd-tls'" not in cb))
    # 3 Dec 26 - RELEASE_1.1 412: what an earlier ssh server left, reported by the installation check (read only)
    ck = t["check"]
    blk = ck[ck.find("if ($null -ne $sshSvc) {\n    try {\n        $dsh"):]
    blk = blk[:blk.find("\nWrite-Host ''\nWrite-Host '============================='")]
    out.append(("S1", "check-install: a DefaultShell under HKLM\\SOFTWARE\\OpenSSH is reported as information",
                "Get-ItemProperty -LiteralPath 'HKLM:\\SOFTWARE\\OpenSSH' -Name 'DefaultShell'" in blk and "Info ('The ssh server''s default shell is set to '" in blk))
    out.append(("S2", "check-install: another enabled inbound ALLOW rule for TCP 22 beside SD's own is a PROBLEM, named; one that cannot be read is said",
                "Where-Object { @($_.LocalPort) -contains '22' }" in blk and "$_.Enabled -eq 'True' -and $_.Direction -eq 'Inbound' -and $_.Action -eq 'Allow'" in blk
                and "($_.Name -ne $sdRule.Name)" in blk and "Problem ('Another firewall rule also lets computers reach ssh (port 22): '" in blk
                and "Info 'Other firewall rules for port 22 could not be read.'" in blk))
    out.append(("S3", "check-install: two OpenSSH servers (System32 and Program Files) are both named, with the one the sshd service runs",
                "'System32\\OpenSSH\\sshd.exe'" in blk and "'OpenSSH\\sshd.exe'" in blk and "if ($sshExes.Count -gt 1) {" in blk
                and "Info ('The ssh server service runs '" in blk))
    # 3 Dec 26 - RELEASE_1.1 421 (w1206 T2): copy.to.account's names - the account a plain word, the file and the program record ids in any case
    ac = t["acccopy"]
    out.append(("C1", "acc_copy: the target account is a plain word; the file and the program are record ids in either case (as run.in since 6e549956)",
                "if w = tacc then gosub plain else gosub idword" in ac and "\nidword:\n" in ac
                and "'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789._-$%#&+='" in ac
                # 3 Dec 26 (Fable's review): no comma - the compile line's parser splits a token at one
                and "+=,'" not in ac))
    return [(r[0], r[1], r[2], r[3] if len(r) > 3 else "") for r in rows_fix(out)]


def rows_fix(out):
    return [(r[0], r[1], bool(r[2]), r[3] if len(r) > 3 else "") for r in out]


MUTANTS = [
    ("sdwind", "sdwind never reopens", "    if (((int)sysseg->api_port != api_open_port) ||", "    if (0 && ((int)sysseg->api_port != api_open_port) ||"),
    ("op_kernel", "anyone may set the listener", "if (!(process.program.flags & HDR_INTERNAL) || !MY_ADMIN() || (k_get_c_string(descr, w, sizeof(w) - 1) < 1))",
     "if (k_get_c_string(descr, w, sizeof(w) - 1) < 1)"),
    ("remoteapi", "REMOTEAPI asks the restart again", "   if kernel(K$API.LISTEN, action) then stop\n", ""),
    ("finish", "the SD password step is not run", "'-internal', '-QUIET', 'RUN', 'gpl.bp', 'SDSYS_PW_SETUP'", "'-internal', '-QUIET', 'RUN', 'gpl.bp', 'NOTHING'"),
    ("finish", "the marker is left behind", "            if ($marked) { $null = Remove-SdInternalMarker -SdsysDir $SysDir }\n        }\n        $null = $p\n    }\n    catch {\n        Write-Host ('ERROR: SD Core could not be started: ' + $_.Exception.Message)\n    }\n    Write-Host ''\n    if (-not (Test-SdCredentialSet -Path $sdsysCred))",
     "        }\n        $null = $p\n    }\n    catch {\n        Write-Host ('ERROR: SD Core could not be started: ' + $_.Exception.Message)\n    }\n    Write-Host ''\n    if (-not (Test-SdCredentialSet -Path $sdsysCred))"),
    ("pwsetup", "the password is shown", "               display sysmsg(10093, 'SDSYS') ;* Password set for account %1\n", "               display pw1\n"),
    ("pwsetup", "the second entry is echoed", "      input pw2 HIDDEN\n", "      input pw2\n"),
    ("acccopy", "an upper-case program name is refused again", "if w = tacc then gosub plain else gosub idword", "gosub plain"),
    ("check", "a stray port-22 rule is only information", "Problem ('Another firewall rule also lets computers reach ssh (port 22): '",
     "Info ('Another firewall rule also lets computers reach ssh (port 22): '"),
    ("check", "SD's own rule counts as stray", "(($null -eq $sdRule) -or ($_.Name -ne $sdRule.Name))", "($true)"),
    ("check", "a blocked read is silent", "        Info 'Other firewall rules for port 22 could not be read.'\n", "\n"),
    ("check", "the second server is not named", "    if ($sshExes.Count -gt 1) {", "    if ($sshExes.Count -gt 9) {"),
    ("iss", "a kept configuration loses the API setting", "DelTreeExceptOne(DataPath, 'sd.conf', 'sd-tls');", "DelTreeExceptOne(DataPath, 'sd.conf', '');"),
    ("iss", "a deleted database keeps the TLS identity", "      if not DelTreeExceptOne(AddBackslash(DataPath) + 'sd-tls', 'sdsys-api', '') then\n        DbFailed := True;\n", ""),
    ("iss", "a deleted configuration keeps the API setting", "      if not DeleteFile(AddBackslash(DataPath) + 'sd-tls\\sdsys-api') then\n", "      if False then\n"),
]


def report(t, quiet=False):
    res = rows(t)
    for rid, desc, ok, why in res:
        if not quiet:
            print("  [%s] %s %s%s" % ("PASS" if ok else "FAIL", rid, desc, "" if ok else "   <- " + why))
    return [r[0] for r in res if not r[2]]


def main():
    missing = [p for p in FILES.values() if not os.path.isfile(p)]
    if missing:
        print("test-deviationfix-units: NO TREE - missing %s" % missing)
        return 2
    t = {k: read(p) for k, p in FILES.items()}
    for k, p in FILES.items():
        print("reading %s" % p)
    if "--selftest" in sys.argv[1:]:
        if report(t, quiet=True):
            print("selftest: the real files fail, so mutants prove nothing")
            return 1
        missed = 0
        for f, label, old, new in MUTANTS:
            if t[f].count(old) != 1:
                print("  [CANNOT] %s: the text occurs %d times" % (label, t[f].count(old)))
                missed += 1
                continue
            t2 = dict(t)
            t2[f] = t[f].replace(old, new, 1)
            red = report(t2, quiet=True)
            print("  [%s] %s -> %s" % ("caught" if red else "MISSED", label, red))
            missed += 0 if red else 1
        print("selftest: %d mutants, %d missed or not applied" % (len(MUTANTS), missed))
        return 1 if missed else 0
    bad = report(t)
    print("test-deviationfix-units: %d rows, %d failed" % (len(rows(t)), len(bad)))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
