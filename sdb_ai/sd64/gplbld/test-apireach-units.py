#!/usr/bin/env python3
"""test-apireach-units.py - who can reach the API: Windows Firewall itself, the rule's network types, and a narrowing kept across a reload
(RELEASE_1.1 438, 442, 445; the 439 marker)

03 Dec 26 - New.  The owner, 3 Dec 2026: SD opens every network type; the administrator may narrow it with Windows Firewall; SD keeps that
choice through upgrade, reinstall, reload and repair; only remote.api on (or the installer's question answered again) reopens every
network.  Fable's network audit of 3 Dec (P:/SDCoreProject/sdcore-mail/transfer/network-audit/windows-fable-network-3dec.md) found:

  438  api-firewall.ps1 never read whether Windows Firewall is on: Write-FirewallProfiles reads Get-NetFirewallProfile (ActiveStore) and
       reports "Windows Firewall does not filter" / "Windows Firewall blocks all incoming connections" in -Show and after -Open/-Restrict;
       report only, never Set-NetFirewallProfile
  442  Write-State printed no Profile though the verdict depends on it
  445  uninstall removes SD-API-In-TCP and the Keep note recorded only "open": api-firewall.ps1 -ProfileFile (canonical list) and
       -Open -Profiles <list>; sd.iss SaveApiAccessNote writes ApiProfiles, ApiNoteClear removes it, KeepApiFirewallOpen passes it back
       when ApiProfilesValid (Linux S.333 agreed the same)
  439  sd.iss writes HKLM64 SOFTWARE\\SD SshInstalledBySd=1 only when this installer installed the OpenSSH server (SshWasAbsent, the box,
       not a true upgrade, sshd.exe there afterwards), at ssPostInstall before ApplySshFirewall; never removed (SD never removes the server)

Reads source only.  NOT MEASURED HERE: a narrowed rule surviving a real uninstall-keep-reinstall, and the profile report on a machine
whose firewall is off - the witnesses owed on the rows.
  python test-apireach-units.py [--selftest]
"""
import os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
FILES = {
    "api": os.path.join(HERE, "api-firewall.ps1"),
    "iss": os.path.join(HERE, "sd.iss"),
}
EXPECTED = 10


def load():
    out = {}
    for k, p in FILES.items():
        if not os.path.isfile(p):
            print("test-apireach-units: NO TREE - missing " + p)
            sys.exit(2)
        with open(p, encoding="utf-8", errors="replace") as f:
            out[k] = f.read()
    return out


def code(text):
    """PowerShell with whole-line comments removed."""
    return "\n".join(l for l in text.split("\n") if not l.lstrip().startswith("#"))


def body(text, header):
    """A Pascal routine from its header to the first 'end;' at column 0; '' when absent."""
    i = text.find(header)
    if i < 0:
        return ""
    j = text.find("\nend;", i)
    return text[i:j] if j > 0 else ""


def checks(s):
    rows = []

    def ck(name, ok):
        rows.append((name, bool(ok)))

    ap, t = code(s["api"]), s["iss"]
    fp = ap[ap.find("function Write-FirewallProfiles {"):ap.find("function Write-State(")] if "function Write-FirewallProfiles {" in ap else ""

    # 438
    ck("A1 438 api-firewall reads Windows Firewall's EFFECTIVE profiles and says off/Allow 'does not filter', AllowInboundRules False "
       "'blocks all incoming connections', and a read failure",
       "$profs = @(Get-NetFirewallProfile -PolicyStore ActiveStore -ErrorAction Stop)" in fp
       and "if (([string]$p.Enabled -eq 'False') -or ([string]$p.DefaultInboundAction -eq 'Allow')) { $unfiltered += [string]$p.Name }" in fp
       and "elseif ([string]$p.AllowInboundRules -eq 'False')" in fp
       and "networks Windows Firewall does not filter, " in fp and "networks Windows Firewall blocks all incoming connections, " in fp
       and "could not read whether Windows Firewall is on (" in fp)
    calls = [l for l in ap.split("\n") if l.strip().startswith("Write-FirewallProfiles")]
    i_show, i_modes = ap.find("if ($Show) {"), ap.find("$modes = @($Open, $Restrict, $Remove, $Retarget)")
    i_after = ap.find("Write-Output \"api-firewall: the SD API is reachable FROM THIS MACHINE ONLY\"")
    ck("A2 438 the profile report is in -Show and after -Open/-Restrict, and nothing changes a profile",
       len(calls) == 2 and i_show >= 0 and i_show < ap.find(calls[0] if calls else "\0") < i_modes
       and ap.rfind(calls[-1] if calls else "\0") > i_after > 0 and "Set-NetFirewallProfile" not in ap)
    # 442
    ck("A3 442 Write-State prints the rule's Profile (and Enabled)",
       "'  rule: {0}  Enabled {1}  Direction {2}  Action {3}  Profile {4}' -f" in ap and "$rule.Action, $rule.Profile)" in ap)
    # 445 api-firewall
    ck("A4 445 -Profiles goes with -Open only, takes Any or Domain/Private/Public, refuses anything else with exit 2",
       "[string]$Profiles = ''" in ap and "if ($m.Count -ne 1) { return '' }" in ap
       and "$wantList = ConvertTo-ProfileList $Profiles" in ap
       and re.search(r"-Profiles goes with -Open only[^\n]*\n\s*exit 2", ap) is not None
       and re.search(r"Domain, Private and Public'\)\n\s*exit 2", ap) is not None)
    ck("A5 445 a narrowed -Open makes or sets the rule on exactly those types, and the read-back compares them",
       "-Action Allow -Enabled True -RemoteAddress $remote -Profile $wantProfile" in ap
       and re.search(r"elseif \(\$narrow\) \{\s*\n\s*Set-NetFirewallRule -Name \$ruleName -LocalPort \$Port -Protocol TCP `\s*\n\s*-Enabled True -RemoteAddress \$remote -Profile \$wantProfile", ap) is not None
       and "elseif ($narrow) { $ok = (Test-RuleAddrOpen $applied) -and ($gotList -eq $wantList) }" in ap
       and "if (-not $Open)  { $ok = -not (Test-RuleAddrOpen $applied) }" in ap)
    i_pf = ap.find("if ($ProfileFile -ne '') {")
    ck("A6 445 -ProfileFile writes the canonical list (Any = Domain,Private,Public; no rule = none), read-only, before the elevation gate",
       "if ($p -eq 'Any') { return ($allProfiles -join ',') }" in ap and "if ($null -eq $rule) { return 'none' }" in ap
       and "[System.IO.File]::WriteAllText($ProfileFile, $list, [System.Text.Encoding]::ASCII)" in ap
       and 0 <= i_pf < ap.find("IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)"))
    # 445 sd.iss
    save, clear = body(t, "procedure SaveApiAccessNote;"), body(t, "procedure ApiNoteClear;")
    grp = body(t, "function GetApiRuleProfiles: String;")
    ck("I1 445 the uninstall notes the open rule's network types (ApiProfiles) and every clearing of the note removes them",
       "Profiles := GetApiRuleProfiles;" in save and "RegWriteStringValue(HKLM64, ApiNoteKey, 'ApiProfiles', Profiles)" in save
       and "RegDeleteValue(HKLM64, ApiNoteKey, 'ApiProfiles');" in clear
       and "'\" -ProfileFile \"'" in grp and "if (Words <> 'Any') and ApiProfilesValid(Words) then" in grp)
    keep = body(t, "function KeepApiFirewallOpen: String;")
    ck("I2 445 the reload puts the rule back with -Profiles <noted types>, plain -Open when none are noted",
       "api-firewall.ps1') + '\" -Open';" in keep and "if ApiNoteProfiles <> '' then\n    ProfArg := ' -Profiles ' + ApiNoteProfiles;" in keep
       and "  Args := Args + ProfArg;\n" in keep)
    valid, noted = body(t, "function ApiProfilesValid(S: String): Boolean;"), body(t, "function ApiNoteProfiles: String;")
    ck("I3 445 a noted value is used only when it is Any or a comma list of Domain, Private and Public (no trailing comma)",
       "RegQueryStringValue(HKLM64, ApiNoteKey, 'ApiProfiles', V) and ApiProfilesValid(V) then" in noted
       and "if (W <> 'Domain') and (W <> 'Private') and (W <> 'Public') then\n      Exit;" in valid
       and "if Rest = '' then\n        Exit;" in valid)
    # 439
    mark = body(t, "procedure NoteSshInstalledBySd;")
    post = t.find("if CurStep = ssPostInstall then")
    i_call = t.find("    NoteSshInstalledBySd;", post if post >= 0 else 0)
    ck("I4 439 SshInstalledBySd=1 only when this installer installed the server, at ssPostInstall before the ssh firewall; never removed",
       "if SshWasAbsent and SshServerWanted and (not TrueUpgrade) and SshdInstalled then" in mark
       and r"RegWriteStringValue(HKLM64, 'SOFTWARE\SD', 'SshInstalledBySd', '1')" in mark
       and 0 <= post < i_call < t.find("      SshFw := ApplySshFirewall;", post)
       and not re.search(r"RegDelete\w*\([^)]*'SshInstalledBySd'", t))
    return rows


MUTANTS = [
    ("the default store, which reads NotConfigured", "api", "Get-NetFirewallProfile -PolicyStore ActiveStore -ErrorAction Stop",
     "Get-NetFirewallProfile -ErrorAction Stop"),
    ("DefaultInboundAction Allow is not counted", "api", " -or ([string]$p.DefaultInboundAction -eq 'Allow')", ""),
    ("AllowInboundRules is not read", "api", "elseif ([string]$p.AllowInboundRules -eq 'False')", "elseif ($false)"),
    ("-Show forgets the profile report", "api", "        Write-FirewallProfiles   # 03 Dec 26 - RELEASE_1.1 438\n", "\n"),
    ("the report turns the firewall on", "api", "    $unfiltered = @()\n", "    Set-NetFirewallProfile -Enabled True\n    $unfiltered = @()\n"),
    ("Write-State drops the Profile", "api", "$rule.Action, $rule.Profile)", "$rule.Action, '')"),
    ("an unknown word passes", "api", "if ($m.Count -ne 1) { return '' }", "if ($m.Count -gt 1) { return '' }"),
    ("a refused -Profiles exits 0", "api", "Domain, Private and Public')\n            exit 2", "Domain, Private and Public')\n            exit 0"),
    ("the read-back ignores the types", "api", " -and ($gotList -eq $wantList) }", " }"),
    ("a narrowed new rule is made every type", "api", "-Action Allow -Enabled True -RemoteAddress $remote -Profile $wantProfile",
     "-Action Allow -Enabled True -RemoteAddress $remote -Profile Any"),
    ("a narrowed existing rule is set every type", "api",
     "-Enabled True -RemoteAddress $remote -Profile $wantProfile\n        Write-Output \"api-firewall: updated",
     "-Enabled True -RemoteAddress $remote -Profile Any\n        Write-Output \"api-firewall: updated"),
    ("-ProfileFile writes Windows' Any", "api", "if ($p -eq 'Any') { return ($allProfiles -join ',') }", "if ($p -eq 'Any') { return 'Any' }"),
    ("-ProfileFile writes none whatever the rule", "api", "WriteAllText($ProfileFile, $list,", "WriteAllText($ProfileFile, 'none',"),
    ("ApiNoteClear leaves the types", "iss", "  RegDeleteValue(HKLM64, ApiNoteKey, 'ApiProfiles');   {", "  {"),
    ("the uninstall forgets the types", "iss", "RegWriteStringValue(HKLM64, ApiNoteKey, 'ApiProfiles', Profiles)",
     "RegWriteStringValue(HKLM64, ApiNoteKey, 'ApiProfilez', Profiles)"),
    ("the reload drops -Profiles", "iss", "  Args := Args + ProfArg;\n", "\n"),
    ("a noted value is used unchecked", "iss", "'ApiProfiles', V) and ApiProfilesValid(V) then", "'ApiProfiles', V) then"),
    ("any word passes ApiProfilesValid", "iss", "if (W <> 'Domain') and (W <> 'Private') and (W <> 'Public') then\n      Exit;",
     "if False then\n      Exit;"),
    ("the marker is written for a server already here", "iss",
     "if SshWasAbsent and SshServerWanted and (not TrueUpgrade) and SshdInstalled then",
     "if SshServerWanted and (not TrueUpgrade) and SshdInstalled then"),
    ("the marker is never written", "iss", "    NoteSshInstalledBySd;   {", "    {"),
]


def main():
    s = load()
    rows = checks(s)
    if "--selftest" in sys.argv:
        bad = [n for n, ok in rows if not ok]
        if bad:
            print("test-apireach-units: CANNOT SELFTEST - the live files already fail %s" % bad)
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
        print("test-apireach-units --selftest: %d of %d mutants caught" % (len(MUTANTS) - missed, len(MUTANTS)))
        return 1 if missed else 0
    for n, ok in rows:
        print("  [%s] %s" % ("PASS" if ok else "FAIL", n))
    if len(rows) != EXPECTED:
        print("CANNOT RUN: expected %d checks, made %d" % (EXPECTED, len(rows)))
        return 2
    failed = sum(1 for n, ok in rows if not ok)
    print("test-apireach-units: %d checks, %d failed" % (len(rows), failed))
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
