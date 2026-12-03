#!/usr/bin/env python3
"""test-radminpipe-units.py - the remote administration broker's pipe refuses a client on another computer (RELEASE_1.1 443)

04 Dec 26 - New.  Fable's network audit B6: sd-radmin.ps1's NamedPipeServerStream 'sd-radmin' had no PIPE_REJECT_REMOTE_CLIENTS (every
C pipe here sets it; .NET Framework's PipeOptions has no such flag), so anybody holding SDRADMIN's password might open
\\\\<machine>\\pipe\\sd-radmin over SMB and go around sshd's ForceCommand.  A deny ACE for NETWORK (S-1-5-2) is not the fix: the legitimate
caller under sshd IS a network logon and wall 2 requires S-1-5-2.  The fix (wall 1a): every connection is asked
GetNamedPipeClientComputerName first; only ERROR_PIPE_LOCAL (229) is admitted.  The pipe's SDDL is logged as it is made.

  R1  the type: only error 229 (ERROR_PIPE_LOCAL) answers "" (local)
  R2  the type: a SUCCESS (a client through SMB, loopback included) answers non-empty, as does any other error
  R3  Test-RadminLocalClient: a throw answers non-empty (refused), never ""
  R4  Invoke-Request asks wall 1a first, refuses on non-empty and returns, before the token (RunAsClient) and the request
  R5  -Serve compiles the type (Add-Type, unguarded, so a failure stops the broker) before the first New-RadminPipe
  R6  the pipe's SDDL is read back from the pipe and logged after it is made
  R7  no deny ACE and no S-1-5-2 in New-RadminPipe (it would lock out sshd's network logon), and wall 2 still requires S-1-5-2

Reads source only.  NOT MEASURED HERE: a client on a second computer - the witness owed on the row.
  python test-radminpipe-units.py [--selftest]
"""
import os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
FILES = {
    "broker": os.path.join(HERE, "sd-radmin.ps1"),
}
EXPECTED = 7
LOCAL = 'if (e == 229) return "";'
SUCCESS = 'return "client " + sb.ToString();'
CATCH = "try { return [SdRadminPipeClient]::Remote($pipe.SafePipeHandle) } catch { return ('error ' + $_.Exception.Message) }"
ASK = "    $remote = Test-RadminLocalClient $pipe\n    if ($remote -ne '') {\n"
ADDTYPE = "\n    Add-Type -TypeDefinition $RadminPipeClientType"
SDDL = "$sddl = $pipe.GetAccessControl().GetSecurityDescriptorSddlForm('Owner, Access')"
SDDLLOG = 'Write-Log "pipe made sddl=$sddl'


def load():
    out = {}
    for k, p in FILES.items():
        if not os.path.isfile(p):
            print("test-radminpipe-units: NO TREE - missing " + p)
            sys.exit(2)
        with open(p, encoding="utf-8", errors="replace") as f:
            out[k] = f.read().replace("\r\n", "\n")
    return out


def code(text):
    return "\n".join(l for l in text.split("\n") if not l.lstrip().startswith("#"))


def region(t, start, end="\n}"):
    i = t.find(start)
    if i < 0:
        return ""
    j = t.find(end, i)
    return t[i:j if j >= 0 else len(t)]


def checks(s):
    rows = []

    def ck(name, ok, got=""):
        rows.append((name, bool(ok), got))

    b = code(s["broker"])
    ty = region(b, "public static class SdRadminPipeClient {", "\n'@")
    ck("R1 the type asks GetNamedPipeClientComputerNameW and only ERROR_PIPE_LOCAL (229) answers \"\" (a client on this computer)",
       'EntryPoint = "GetNamedPipeClientComputerNameW")]' in ty and LOCAL in ty and ty.count('return "";') == 1, "type %d chars" % len(ty))
    ck("R2 the type: a success (a client that came through SMB, loopback included) and any other error answer non-empty",
       ("if (GetNamedPipeClientComputerName(pipe, sb, (uint)(sb.Capacity * 2))) " + SUCCESS) in ty and 'return "error " + e;' in ty)
    ck("R3 Test-RadminLocalClient: a throw answers 'error ...' (refused), never ''",
       CATCH in region(b, "function Test-RadminLocalClient("))
    inv = region(b, "function Invoke-Request(")
    a, r = inv.find(ASK), inv.find("$pipe.RunAsClient(")
    ret = inv.find("        return $false\n    }", a)
    ck("R4 Invoke-Request asks wall 1a first and returns on a remote client, before the token is read (RunAsClient) or the request",
       a >= 0 and r > a and 0 <= ret < r and inv.find("Read-Request $pipe") > r and inv.find("refused remote=$remote", a) < ret,
       "ask=%d return=%d RunAsClient=%d" % (a, ret, r))
    at, np = b.find(ADDTYPE), b.find("$pipe = New-RadminPipe $sdsysSid $radminSid")
    ck("R5 -Serve compiles the type, unguarded (a failure stops the broker), before the first New-RadminPipe",
       at > b.find("if (-not $Serve) {") >= 0 and 0 <= at < np and b.count("Add-Type") == 1,
       "Add-Type=%d New-RadminPipe=%d" % (at, np))
    sd, lg = b.find(SDDL), b.find(SDDLLOG)
    ck("R6 the pipe's SDDL is read back from the pipe itself and logged after it is made", np < sd < lg, "sddl=%d log=%d" % (sd, lg))
    nr = region(b, "function New-RadminPipe(")
    ck("R7 no deny ACE and no S-1-5-2 on the pipe (sshd's caller is a network logon); wall 2 still requires S-1-5-2",
       nr != "" and "Deny" not in nr and "S-1-5-2" not in nr and "$c.Groups -notcontains 'S-1-5-2'" in inv)
    return rows


MUTANTS = [
    ("any error counts as local", "broker", LOCAL, 'if (e != 0) return "";'),
    ("an SMB client counts as local", "broker", SUCCESS, 'return "";'),
    ("a throw admits the client", "broker", "catch { return ('error ' + $_.Exception.Message) }", "catch { return '' }"),
    ("Invoke-Request never asks wall 1a", "broker", "    if ($remote -ne '') {\n", "    if ($false) {\n"),
    ("a failed Add-Type is swallowed", "broker", ADDTYPE, "\n    try { Add-Type -TypeDefinition $RadminPipeClientType } catch { }"),
    ("the SDDL is not logged", "broker", SDDLLOG, 'Write-Log "pipe made'),
    ("a deny ACE for NETWORK is added", "broker", "    $sec.SetAccessRuleProtection($true, $false)\n",
     "    $sec.SetAccessRuleProtection($true, $false)\n    $sec.AddAccessRule((New-Object IO.Pipes.PipeAccessRule((New-Object Security.Principal.SecurityIdentifier('S-1-5-2')), [IO.Pipes.PipeAccessRights]::FullControl, 'Deny')))\n"),
]


def main():
    s = load()
    print("test-radminpipe-units: subject " + FILES["broker"])
    rows = checks(s)
    if "--selftest" in sys.argv:
        bad = [n for n, ok, g in rows if not ok]
        if bad:
            print("test-radminpipe-units: CANNOT SELFTEST - the live file already fails %s" % bad)
            return 2
        missed = 0
        for label, name, old, new in MUTANTS:
            if s[name].count(old) != 1:
                print("  [FAIL] %s: the text to mutate matches %d times in %s, not once" % (label, s[name].count(old), name))
                missed += 1
                continue
            m = dict(s)
            m[name] = s[name].replace(old, new)
            caught = [n for n, ok, g in checks(m) if not ok]
            print("  [%s] %s%s" % ("pass" if caught else "FAIL", label, ("  <- " + caught[0][:3]) if caught else "  NOT CAUGHT"))
            if not caught:
                missed += 1
        print("test-radminpipe-units --selftest: %d of %d mutants caught" % (len(MUTANTS) - missed, len(MUTANTS)))
        return 1 if missed else 0
    for n, ok, g in rows:
        print("  [%s] %s%s" % ("PASS" if ok else "FAIL", n, ("  (" + g + ")") if g else ""))
    if len(rows) != EXPECTED:
        print("CANNOT RUN: expected %d checks, made %d" % (EXPECTED, len(rows)))
        return 2
    failed = sum(1 for n, ok, g in rows if not ok)
    print("test-radminpipe-units: %d checks, %d failed" % (len(rows), failed))
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
