#!/usr/bin/env python3
"""test-sshreach-units.py - who can reach ssh: every OpenSSH rule, the firewall profiles, Block rules, and the listener
(RELEASE_1.1 438, 439, 441, 442)

03 Dec 26 - New.  Fable's network audit of 3 Dec 2026 (sdcore-mail transfer/network-audit/windows-fable-network-3dec.md, A3, A4,
A7, A8).  The owner, 3 Dec 2026: ssh and the API reachable remotely like Linux; SD opens every network type; an administrator may
narrow it with Windows Firewall and SD keeps that choice; status must say so.

  438  ssh-firewall.ps1 (-Show and after -Open/-Restrict) and check-install.ps1 (once, outside the ssh-only block) read
       Get-NetFirewallProfile's ActiveStore and say where Windows Firewall does not filter (off, or default inbound Allow) and
       where it blocks all incoming connections.  Report only: no profile is changed.
  439  ssh-firewall.ps1 runs allow-ssh-groups.ps1 -ListenLocal / -ListenAny.  -ListenLocal writes SD's fenced block
       (ListenAddress 127.0.0.1 and ::1) before the first Match and before any SD fence, only when HKLM\\SOFTWARE\\SD
       SshInstalledBySd = 1; checks with sshd -T (loopback only), puts the original back on failure, restarts sshd and reads
       back the listeners.  -ListenAny takes the block out and reads back a listener for other computers.
  441  ssh-firewall.ps1 acts on EVERY matching inbound OpenSSH rule: -Open/-Restrict set all, the read-back wants all, -Show is
       ON only when all are open on every type, -ScopeFile is 'open' when ANY is open to any address; exit 2 with no rule.
  442  ssh-firewall.ps1 names enabled inbound Block rules for sshd.exe or the ssh port (-Show and after -Open); never removes one.

Reads source only.  NOT MEASURED HERE: a real -Restrict/-Open on an install (sshd_config written, sshd restarted, listeners read),
a profile switched off, a Block rule present, and a connection from another computer - the witnesses owed on the rows.
  python test-sshreach-units.py [--selftest]
"""
import os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
FILES = {
    "ssh": os.path.join(HERE, "ssh-firewall.ps1"),
    "ags": os.path.join(HERE, "allow-ssh-groups.ps1"),
    "chk": os.path.join(HERE, "check-install.ps1"),
    "iss": os.path.join(HERE, "sd.iss"),
    "ins": os.path.join(HERE, "install-ssh.ps1"),
    "rsh": os.path.join(HERE, os.pardir, "sdsys", "gpl.bp", "remotessh"),
    "msg": os.path.join(HERE, os.pardir, "sdsys", "messages", "12758"),
}
EXPECTED = 27

# 03 Dec 26 - RELEASE_1.1 453, as Linux S.334: -Open with sshd still on this computer only is exit 3, NOT ENABLED, everywhere.
NE_IF = "if ($wantOpen -and $loopOnly) {"
NE_SAY = "ssh-firewall: NOT ENABLED for other computers - the rule is open, but sshd listens on this computer only ("
ISS_NE = "else if (Code = 3) and Wanted then\n    Result := 'ssh access for other computers is NOT ENABLED: the ssh server listens on this computer only, '"
ISS_AGAIN = "  if Wanted then\n    Again := '-Open'\n  else\n    Again := '-Restrict';"
RSH_NE = "   if rc = 3 and action = 'ON' then\n      void kernel(K$AUDIT, 'remote.ssh on')\n      @system.return.code = -ER$FAILED\n      stop sysmsg(12758)"

UNF_COND = "[string]$_.Enabled -eq 'False' -or [string]$_.DefaultInboundAction -eq 'Allow'"
BLK_COND = "[string]$_.Enabled -ne 'False' -and [string]$_.AllowInboundRules -eq 'False'"
UNF_SAY = "networks Windows Firewall does not filter, so other computers can reach ssh whatever SD''s rule says"
BLK_SAY = "networks Windows Firewall blocks all incoming connections, so SD''s rule lets nobody in there"
PROF_READ = "Get-NetFirewallProfile -PolicyStore ActiveStore -ErrorAction Stop"
SHOW_PROF = "        Write-ProfileReport $loopOnly     # 03 Dec 26 - RELEASE_1.1 438"
AFTER_PROF = "    Write-ProfileReport $loopOnly                  # 03 Dec 26 - RELEASE_1.1 438"
SHOW_BLK = "        Write-SshBlockWarning $ports      # 03 Dec 26 - RELEASE_1.1 442"
AFTER_BLK = "    if ($wantOpen) { Write-SshBlockWarning $ports } # 03 Dec 26 - RELEASE_1.1 442"
CHK_CALL = "Show-FwProfiles $(if ($null -ne $sshSvc) { 'ssh and the SD API' } else { 'the SD API' })"
SSH_ONLY = "if ($null -ne $sshSvc) {\n    try {\n        $dsh"
MARKER = "if ($ListenLocal -and -not $byUs) {"
BLOCK = "$block = @($listenBegin, 'ListenAddress 127.0.0.1', 'ListenAddress ::1', $listenEnd)"
WHERE = "if ($lines[$i] -match '^\\s*Match\\b' -or $lines[$i].StartsWith('# --- BEGIN SD ')) { $at = $i; break }"
SSHDT = "$p = Start-Process -FilePath $sshd -ArgumentList '-T' -NoNewWindow -Wait -PassThru `"
LOOPT = "elseif ($ListenLocal -and @($t.Addrs | Where-Object { -not (Test-LoopbackListen $_) }).Count -gt 0) {"
RESTORE = "if ($changed) { Set-Content -Path $cfg -Value $lines -Encoding ascii; $bad += ', PUT THE ORIGINAL BACK' }"
LOCAL_RB = "if ($wide.Count -gt 0) { Write-Log (\"allow-ssh-groups: FAILED - sshd_config is local-only, but something listens for other computers: \" + ($wide -join ', ')); exit 1 }"
ANY_RB = "if ($changed -or $had) { Write-Log \"allow-ssh-groups: FAILED - SD's local-only block is out, but sshd still listens on this computer only (another ListenAddress in sshd_config?)\"; exit 1 }"
CALL = "& $psExe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File $ags $listenArg"
CALL_RC = "if ($listenRc -ne 0) {"
LISTEN_ARG = "$listenArg = $(if ($wantOpen) { '-ListenAny' } else { '-ListenLocal' })"
OPEN_LOOP = "foreach ($rule in $rules) {\n            Write-Log (\"ssh-firewall: opening \" + $rule.Name + \" (\" + $rule.DisplayName + \")\")\n            Set-NetFirewallRule -Name $rule.Name -RemoteAddress Any -Profile Any -Enabled True"
RESTRICT_LOOP = "foreach ($rule in $rules) {\n            Write-Log (\"ssh-firewall: restricting \" + $rule.Name + \" (\" + $rule.DisplayName + \")\")\n            Set-NetFirewallRule -Name $rule.Name -RemoteAddress '127.0.0.1' -Enabled True"
READBACK = "if ($wantOpen) { $asked = Test-RuleOpen $applied } else { $asked = Test-RuleLoopbackOnly $applied }"
READBACK_ALL = "foreach ($rule in $rules) {\n        $applied = Get-NetFirewallRule -Name $rule.Name"
READBACK_EXIT = "if ($bad -gt 0) { exit 1 }"
SCOPE = "foreach ($rule in $rules) { if (Test-RuleAddrOpen $rule) { $verdict = 'open' } }"
SHOW_ALL = "$notOpen  = @($rules | Where-Object { -not (Test-RuleOpen $_) })"
SHOW_ON = "} elseif ($notOpen.Count -eq 0) {"
NORULE = "if ($rules.Count -eq 0) {\n        Write-Log \"ssh-firewall: no inbound OpenSSH rule found"
STRAY = "($sdNames -notcontains [string]$_.Name)"
BLK_QUERY = "foreach ($r in @(Get-NetFirewallRule -Direction Inbound -Action Block -Enabled True -ErrorAction Stop)) {"
BLK_EXES = "$exes = @((Join-Path $env:SystemRoot 'System32\\OpenSSH\\sshd.exe'), (Join-Path $pf64 'OpenSSH\\sshd.exe'))"
BLK_PORT = "foreach ($p in $ports) { if (@($pf.LocalPort) -contains [string]$p) { $hit = $true } }"
BW_SAY = ") wins over SD''s allow rule, so other computers cannot reach ssh until it is disabled or removed"
STATE = "\"  Profile=\" + $rule.Profile + \"  RemoteAddress=\" + $addr"


def load():
    out = {}
    for k, p in FILES.items():
        if not os.path.isfile(p):
            print("test-sshreach-units: NO TREE - missing " + p)
            sys.exit(2)
        with open(p, encoding="utf-8", errors="replace") as f:
            out[k] = f.read()
    return out


def code(text):
    return "\n".join(l for l in text.split("\n") if not l.lstrip().startswith("#"))


def checks(s):
    rows = []

    def ck(name, ok):
        rows.append((name, bool(ok)))

    sh, ag, ch = code(s["ssh"]), code(s["ags"]), code(s["chk"])
    # 438
    ck("P1 438 ssh-firewall and check-install read the profiles in force (ActiveStore)", PROF_READ in sh and PROF_READ in ch)
    ck("P2 438 a profile off or allowing incoming by default is reported as not filtering ssh",
       sh.count(UNF_COND) == 1 and UNF_SAY in sh)
    ck("P3 438 a profile blocking all incoming is reported as letting nobody in", sh.count(BLK_COND) == 1 and BLK_SAY in sh)
    ck("P4 438 report only: no profile is changed; a read failure says it could not be read",
       "Set-NetFirewallProfile" not in sh and "Set-NetFirewallProfile" not in ch
       and "whether Windows Firewall is on could not be read" in sh and "Whether Windows Firewall is on could not be read." in ch)
    ck("P5 438 ssh-firewall reports the profiles in -Show and after -Open/-Restrict", SHOW_PROF in sh and AFTER_PROF in sh)
    ck("P6 438 check-install reports both conditions once, as Info, outside the ssh-only block",
       UNF_COND in ch and BLK_COND in ch and "networks Windows Firewall does not filter, so other computers can reach ' + $what" in ch
       and "networks Windows Firewall blocks all incoming connections, so SD''s rules let nobody in there.')" in ch
       and ch.count(CHK_CALL) == 1 and 0 <= ch.find(CHK_CALL) < ch.find(SSH_ONLY))
    # 439
    ck("L1 439 -ListenLocal touches sshd_config only for a server SD installed (HKLM 64-bit SOFTWARE\\SD SshInstalledBySd = 1)",
       "[Microsoft.Win32.RegistryView]::Registry64" in ag and "$hk.OpenSubKey('SOFTWARE\\SD')" in ag
       and "GetValue('SshInstalledBySd', '')" in ag and "return ($v -eq '1')" in ag
       and 0 <= ag.find(MARKER) < ag.find("Set-Content -Path $cfg -Value $new -Encoding ascii"))
    ck("L2 439 SD's fenced block: ListenAddress 127.0.0.1 and ::1, before the first Match and before any SD fence",
       "'# --- BEGIN SD local-only ssh (RELEASE_1.1 439) ---'" in ag and "'# --- END SD local-only ssh ---'" in ag
       and BLOCK in ag and WHERE in ag)
    ck("L3 439 checked with sshd -T, whose listen addresses must all be loopback",
       SSHDT in ag and "'^listenaddress\\s+(\\S+)'" in ag and LOOPT in ag)
    ck("L4 439 a refused result puts the original back", RESTORE in ag)
    ck("L5 439 listeners read back: local only fails on any other address; -ListenAny fails if SD's block went and only loopback listens",
       "Get-NetTCPConnection -State Listen" in ag and LOCAL_RB in ag and ANY_RB in ag)
    ck("L6 439 ssh-firewall runs -ListenLocal for -Restrict and -ListenAny for -Open, and fails on its failure",
       LISTEN_ARG in sh and CALL in sh and CALL_RC in sh)
    # 441
    ck("A1 441 every matching rule is gathered (no first-rule pick)",
       "$r[0]" not in sh and "function Get-SshRules {" in sh and "$rules = @(Get-SshRules)\n" in sh
       and "        $out += $r\n    }\n    return $out\n" in sh)
    ck("A2 441 -Open and -Restrict change every rule", OPEN_LOOP in sh and RESTRICT_LOOP in sh)
    ck("A3 441 every rule is read back as asked (-Restrict: 127.0.0.1 alone)",
       READBACK_ALL in sh and READBACK in sh and READBACK_EXIT in sh)
    ck("A4 441 -ScopeFile is 'open' when ANY rule is open to any address", SCOPE in sh)
    ck("A5 441 -Show is ON only when every rule is open on every type", SHOW_ALL in sh and SHOW_ON in sh)
    ck("A6 441 no rule is still exit 2", NORULE in sh and sh.find("exit 2", sh.find(NORULE)) - sh.find(NORULE) < 250)
    ck("A7 441 check-install counts every OpenSSH rule as SD's, not as another rule", STRAY in ch)
    # 442
    ck("B1 442 enabled inbound Block rules for either sshd.exe or the ssh port are found",
       BLK_QUERY in sh and BLK_EXES in sh and BLK_PORT in sh)
    ck("B2 442 they are named in -Show and after -Open, and never removed or disabled",
       BW_SAY in sh and SHOW_BLK in sh and AFTER_BLK in sh
       and "Remove-NetFirewallRule" not in sh and "Disable-NetFirewallRule" not in sh)
    ck("B3 442 Write-State prints each rule's display name and Profile",
       STATE in sh and "\"  (\" + $rule.DisplayName + \")  Enabled=\"" in sh)
    # 03 Dec 26 - RELEASE_1.1 450 (agreed with Linux, T0720): the uninstall KEEPS the local-only block and the closing box says so
    ck("U1 450 the uninstall (-Remove) keeps SD's local-only block, and the uninstaller's closing box names it and the lines to delete",
       "$new = @(Remove-OurBlock $lines)" in ag and "Remove-ListenBlock $lines))" not in ag.split("if ($Remove) {", 1)[-1].split("if (-not $Installed)", 1)[0]
       and "Body := Body + SshLocalOnlyKeptNote;" in s["iss"]
       and "'Kept: the ssh server SD Core installed still listens on this computer only. '" in s["iss"])
    # 03 Dec 26 - RELEASE_1.1 449: ssh.server install (install-ssh.ps1) marks only a server it installed itself
    ins = code(s["ins"])
    ck("M1 449 install-ssh.ps1 records SshInstalledBySd after its MSI install and its capability install, never for an UninstallPending re-add or a server already here",
       "Set-SdInstalledMarker       # 03 Dec 26 - RELEASE_1.1 449: installed here, from the MSI" in s["ins"]
       and "if ((($a.Code -eq 0) -or ($a.Code -eq $DismRestartNeeded)) -and ($state -ne 'UninstallPending')) { Set-SdInstalledMarker }" in ins
       and ins.count("Set-SdInstalledMarker") == 3)
    # 03 Dec 26 - RELEASE_1.1 453 (Linux S.334): the rule open with sshd on this computer only is NOT ENABLED, never "open"
    i_ne = sh.find(NE_IF)
    ck("N1 453 ssh-firewall -Open exits 3 when every listener is loopback, after the read-back and before exit 0, saying NOT ENABLED",
       0 < sh.find("$loopOnly = ") < i_ne and NE_SAY in sh and 0 < sh.find("exit 3", i_ne) - i_ne < 300
       and sh.find("exit 3", i_ne) < sh.find("    exit 0\n}", i_ne))
    iss = s["iss"]
    i_ok = iss.find("'Other computers CAN now connect to this one over ssh, on every type of network, '")
    ck("N2 453 the installer says NOT ENABLED for exit 3, only for 0 says other computers CAN connect, and repairs with the switch asked for",
       ISS_NE in iss and 0 < i_ok and iss.rfind("if Code = 0 then", 0, i_ok) > iss.rfind("function ApplySshFirewall", 0, i_ok)
       and ISS_AGAIN in iss and iss.count("ssh-firewall.ps1\" -Installed ' + Again") == 2
       and "ssh-firewall.ps1\" -Installed -Restrict' + #13#10#13#10\n  else\n    Result := 'Setting who may reach ssh FAILED" not in iss)
    rsh = s["rsh"]
    ck("N3 453 remote.ssh on with exit 3 is audited, fails and prints 12758, before 10139 and never 10138; 12758 says NOT on",
       RSH_NE in rsh and 0 < rsh.find(RSH_NE) < rsh.find("stop sysmsg(10139, downcase(action), rc)") < rsh.find("crt sysmsg(10138, action)")
       and s["msg"].startswith("Remote ssh access is NOT on."))
    return rows


MUTANTS = [
    ("an UninstallPending re-add is marked as SD's", "ins", " -and ($state -ne 'UninstallPending')) { Set-SdInstalledMarker }", ") { Set-SdInstalledMarker }"),
    ("the uninstall opens the server on the way out", "ags", "$new = @(Remove-OurBlock $lines)", "$new = @(Remove-OurBlock @(Remove-ListenBlock $lines))"),
    ("the closing box says nothing of the kept block", "iss", "  Body := Body + SshLocalOnlyKeptNote;", "  Body := Body;"),
    ("the local profile store is read", "ssh", "@(Get-NetFirewallProfile -PolicyStore ActiveStore -ErrorAction Stop)", "@(Get-NetFirewallProfile -ErrorAction Stop)"),
    ("default-inbound Allow is not seen", "ssh", UNF_COND, "[string]$_.Enabled -eq 'False'"),
    ("block-all is not seen", "ssh", BLK_COND, "$false"),
    ("a read failure is silent", "ssh", "Write-Output ('ssh-firewall: whether Windows Firewall is on could not be read (' + $ps[0].Error + ')')", "$null = 1"),
    ("-Show skips the profiles", "ssh", SHOW_PROF, "        $null = 1"),
    ("check-install's report moves into the ssh-only block", "chk", CHK_CALL + "\n", "\n"),
    ("the marker is not asked", "ags", MARKER, "if ($false) {"),
    ("the block goes after the first SD fence", "ags", " -or $lines[$i].StartsWith('# --- BEGIN SD ')) { $at = $i; break }", ") { $at = $i; break }"),
    ("sshd -T's addresses are not checked", "ags", LOOPT, "elseif ($false) {"),
    ("no put-back", "ags", RESTORE, "if ($changed) { $bad += ', PUT THE ORIGINAL BACK' }"),
    ("local-only read-back passes a wide listener", "ags", LOCAL_RB, "if ($false) { exit 1 }"),
    ("ssh-firewall ignores a listener failure", "ssh", CALL_RC, "if ($false) {"),
    ("first rule only again", "ssh", "        $out += $r\n    }\n    return $out\n", "        $out += $r\n    }\n    return $out[0]\n"),
    ("-Restrict changes one rule", "ssh", RESTRICT_LOOP, "foreach ($rule in @($rules[0])) {\n            Set-NetFirewallRule -Name $rule.Name -RemoteAddress '127.0.0.1' -Enabled True"),
    ("-Restrict read-back is 'not open'", "ssh", READBACK, "$asked = ((Test-RuleOpen $applied) -eq $wantOpen)"),
    ("-ScopeFile asks the first rule", "ssh", SCOPE, "if (Test-RuleAddrOpen $rules[0]) { $verdict = 'open' }"),
    ("-Show ON when any rule is open", "ssh", SHOW_ALL, "$notOpen  = @($rules | Where-Object { -not (Test-RuleAddrOpen $_) })"),
    ("no rule exits 0", "ssh", "which a restart completes\"\n        exit 2", "which a restart completes\"\n        exit 0"),
    ("check-install calls the MSI rule a stray", "chk", STRAY, "($_.Name -ne $sdRule.Name)"),
    ("Block rules on port 22 are missed", "ssh", BLK_PORT, "$null = $ports"),
    ("-Open does not warn of Block rules", "ssh", AFTER_BLK, "    $null = 1"),
    ("Write-State drops the profile", "ssh", STATE, "\"  RemoteAddress=\" + $addr"),
    # 03 Dec 26 - RELEASE_1.1 453
    ("-Open with a loopback-only sshd exits 0 again", "ssh", "                   ($listen -join ', ') + '), by a ListenAddress in its own sshd_config')\n        exit 3",
     "                   ($listen -join ', ') + '), by a ListenAddress in its own sshd_config')\n        exit 0"),
    ("the NOT ENABLED test is gone", "ssh", NE_IF, "if ($false) {"),
    ("the installer reads exit 3 as success", "iss", "  else if (Code = 3) and Wanted then\n", "  else if (Code = 99) and Wanted then\n"),
    ("the repair command is -Restrict for an open again", "iss", ISS_AGAIN, "  Again := '-Restrict';"),
    ("remote.ssh on says 'now ON' for exit 3", "rsh", "   if rc = 3 and action = 'ON' then", "   if rc = 99 and action = 'ON' then"),
    ("the rule change is not audited", "rsh", "      void kernel(K$AUDIT, 'remote.ssh on')\n      @system.return.code = -ER$FAILED\n      stop sysmsg(12758)",
     "      @system.return.code = -ER$FAILED\n      stop sysmsg(12758)"),
    ("12758 claims access is on", "msg", "Remote ssh access is NOT on.", "Remote ssh access is now on."),
]


def main():
    s = load()
    rows = checks(s)
    if "--selftest" in sys.argv:
        bad = [n for n, ok in rows if not ok]
        if bad:
            print("test-sshreach-units: CANNOT SELFTEST - the live files already fail %s" % bad)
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
        print("test-sshreach-units --selftest: %d of %d mutants caught" % (len(MUTANTS) - missed, len(MUTANTS)))
        return 1 if missed else 0
    for n, ok in rows:
        print("  [%s] %s" % ("PASS" if ok else "FAIL", n))
    if len(rows) != EXPECTED:
        print("CANNOT RUN: expected %d checks, made %d" % (EXPECTED, len(rows)))
        return 2
    failed = sum(1 for n, ok in rows if not ok)
    print("test-sshreach-units: %d checks, %d failed" % (len(rows), failed))
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
