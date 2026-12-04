#!/usr/bin/env python3
"""test-nettypes-units.py - "remote" ssh and API reach this computer on EVERY type of network (RELEASE_1.1 437)

03 Dec 26 - New.  The owner, 3 Dec 2026: "ssh and the api need to be accessible remotely (ie: remote workers, traveling
administrators, etc. ... the behavior needs to be the same between linux and windows."  ssh-firewall.ps1 -Open set only the
RemoteAddress of the OpenSSH capability's rule, whose Profile is Private, so "remote" ssh worked only while Windows called the network
Private (found on ACEVM).  Linux's "local and remote" is `ufw allow 22/tcp` / a firewalld port: no network-type limit.

  ssh-firewall.ps1, api-firewall.ps1   open = RemoteAddress Any AND every profile (Test-RuleAllProfiles); -Open sets -Profile Any;
                                       -Show names a rule open on fewer network types ("OFF on some networks")
  api-firewall.ps1                     a new rule is -Profile Any
  check-install.ps1                    Test-NetTypes reports SD's ssh rule and SD-API-In-TCP open on fewer network types, the API one
                                       outside the ssh-only block

  api-firewall.ps1, sd.iss             (RELEASE_1.1 447, as Linux's "ufw: narrowed") -Open -KeepAddresses keeps a kept rule narrowed
                                       by address on those addresses, and only the installer's put-back of a KEPT rule passes it

Reads source only.  NOT MEASURED HERE: a connection from another computer on a Public network - the witness owed on the row.
  python test-nettypes-units.py [--selftest [--from=N]]     --from=N runs the mutants from the Nth (1-based) on: 11 = 447's
"""
import os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
FILES = {
    "ssh": os.path.join(HERE, "ssh-firewall.ps1"),
    "api": os.path.join(HERE, "api-firewall.ps1"),
    "chk": os.path.join(HERE, "check-install.ps1"),
    "iss": os.path.join(HERE, "sd.iss"),
}
EXPECTED = 9
KEEP_IF = "if ($KeepAddresses -and ($null -ne $rule) -and (Test-RuleSomeAddrs $rule)) {"
KEEP_OK = "$ok = (Test-RuleSomeAddrs $applied) -and ((@($addrs | Sort-Object) -join ',') -eq (@($keptAddrs | Sort-Object) -join ','))"
ALLPROF = "return (($p -eq 'Any') -or (($p -match 'Domain') -and ($p -match 'Private') -and ($p -match 'Public')))"
OPEN = "return (([string]$rule.Enabled -eq 'True') -and ($addrs -contains 'Any') -and (Test-RuleAllProfiles $rule))"
# 03 Dec 26 - RELEASE_1.1 447: any address but this computer's own is open (a rule narrowed by address is not shut)
ADDR = "return (@(@(($rule | Get-NetFirewallAddressFilter).RemoteAddress) | Where-Object { ($_ -notlike '127.*') -and ($_ -ne '::1') }).Count -gt 0)"


def load():
    out = {}
    for k, p in FILES.items():
        if not os.path.isfile(p):
            print("test-nettypes-units: NO TREE - missing " + p)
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

    sh, ap, ch = code(s["ssh"]), code(s["api"]), code(s["chk"])
    iss = s["iss"]
    for k, t in (("ssh", sh), ("api", ap)):
        ck("N1 %s-firewall: open is any address AND every network type (Domain, Private and Public)" % k, ALLPROF in t and OPEN in t)
    # Fable's network audit D2: the installer's -ScopeFile must never read a rule open on fewer network types as shut (APILOCAL, the
    # Keep note), so it keeps "open to any address"; a disabled rule is open to nobody (A8)
    ck("N6 -ScopeFile answers 'open' for any address on any network type (never shuts what was open); a disabled rule is not open",
       ADDR in sh and ADDR in ap and "if (Test-RuleAddrOpen $rule) { $verdict = 'open' }" in sh
       and "elseif (Test-RuleAddrOpen $rule)                          { $verdict = 'open' }" in ap)
    ck("N2 ssh-firewall -Open sets -Profile Any with RemoteAddress Any",
       "Set-NetFirewallRule -Name $rule.Name -RemoteAddress Any -Profile Any -Enabled True" in sh)
    ck("N3 api-firewall: a new rule is -Profile Any, and -Open widens an existing one to -Profile Any",
       "-Action Allow -Enabled True -RemoteAddress $remote -Profile Any" in ap
       and re.search(r"elseif \(\$Open\) \{\s*\n(?:\s*#.*\n)*\s*Set-NetFirewallRule -Name \$ruleName -LocalPort \$Port -Protocol TCP `\s*\n\s*-Enabled True -RemoteAddress \$remote -Profile Any", ap) is not None)
    ck("N4 both -Show reports name a rule open on fewer network types",
       "state is OFF on some networks - other computers may connect only while Windows calls the network" in sh
       and "state is OFF on some networks at the firewall - other computers may reach the API only while" in ap)
    ck("N5 check-install reports SD's ssh rule and SD-API-In-TCP open on fewer network types; the API one outside the ssh-only block",
       "function Test-NetTypes ($rule, $what, $fix) {" in ch and "Test-NetTypes $sdRule 'ssh' 'remote.ssh on'" in ch
       and ch.find("Test-NetTypes (Get-NetFirewallRule -Name 'SD-API-In-TCP'") >= 0
       and ch.find("Test-NetTypes (Get-NetFirewallRule -Name 'SD-API-In-TCP'") < ch.find("if ($null -ne $sshSvc) {\n    try {\n        $dsh"))
    # 03 Dec 26 - RELEASE_1.1 447: the put-back of a kept rule keeps an address narrowing; -Open alone stays every address
    ck("N7 api-firewall -Open -KeepAddresses: a rule narrowed by address keeps those addresses ($remote), read back as exactly them",
       KEEP_IF in ap and "$remote = $keptAddrs" in ap and KEEP_OK in ap
       and "$remote = if ($Open) { 'Any' } else { '127.0.0.1' }" in ap and ap.find("$remote = if ($Open)") < ap.find(KEEP_IF))
    ck("N8 -KeepAddresses only with -Open; sd.iss passes it only from KeepApiFirewallOpen, the put-back of a kept rule",
       "if ($KeepAddresses -and -not $Open) {" in ap and iss.count("-KeepAddresses") >= 1
       and "ProfArg := ProfArg + ' -KeepAddresses';" in iss
       and iss.find("ProfArg := ProfArg + ' -KeepAddresses';") > iss.find("function KeepApiFirewallOpen: String;")
       and iss.find("ProfArg := ProfArg + ' -KeepAddresses';") < iss.find("procedure MatchApiListenerToScope; forward;")
       and iss.count("ProfArg := ProfArg + ' -KeepAddresses';") == 1)
    return rows


MUTANTS = [
    ("ssh open is address only again", "ssh", OPEN, "return ($addrs -contains 'Any')"),
    ("api open is address only again", "api", OPEN, "return ($addrs -contains 'Any')"),
    ("Private alone counts as every type", "ssh", "-and ($p -match 'Public')))", "))"),
    ("ssh -Open leaves the profile", "ssh", "-RemoteAddress Any -Profile Any -Enabled True", "-RemoteAddress Any -Enabled True"),
    ("a new API rule takes Windows' default", "api", "-Action Allow -Enabled True -RemoteAddress $remote -Profile Any", "-Action Allow -Enabled True -RemoteAddress $remote"),
    ("check-install forgets the API rule", "chk", "try { Test-NetTypes (Get-NetFirewallRule -Name 'SD-API-In-TCP'", "try { $null = (Get-NetFirewallRule -Name 'SD-API-In-TCP'"),
    ("the installer's API scope read wants every network type", "api", "elseif (Test-RuleAddrOpen $rule)                          { $verdict = 'open' }",
     "elseif (Test-RuleOpen $rule)                              { $verdict = 'open' }"),
    ("a rule narrowed by address reads shut again", "api", ADDR, "return (@(($rule | Get-NetFirewallAddressFilter).RemoteAddress) -contains 'Any')"),
    ("a disabled rule counts as open", "ssh", OPEN, "return (($addrs -contains 'Any') -and (Test-RuleAllProfiles $rule))"),
    ("check-install forgets the ssh rule", "chk", "        Test-NetTypes $sdRule 'ssh' 'remote.ssh on'\n", "\n"),
    # 11-14: 03 Dec 26, RELEASE_1.1 447 (--from=11)
    ("the put-back no longer keeps the addresses", "iss", "ProfArg := ProfArg + ' -KeepAddresses';", "ProfArg := ProfArg;"),
    ("kept addresses widened to every address", "api", "$remote = $keptAddrs", "$remote = 'Any'"),
    ("a kept narrowing read back as open to every address", "api", KEEP_OK,
     "$ok = (Test-RuleOpen $applied) -and ((@($addrs | Sort-Object) -join ',') -eq (@($keptAddrs | Sort-Object) -join ','))"),
    ("-KeepAddresses taken without -Open", "api", "if ($KeepAddresses -and -not $Open) {", "if ($false) {"),
]


def main():
    s = load()
    rows = checks(s)
    if "--selftest" in sys.argv:
        bad = [n for n, ok in rows if not ok]
        if bad:
            print("test-nettypes-units: CANNOT SELFTEST - the live files already fail %s" % bad)
            return 2
        missed = 0
        start = 1
        for a in sys.argv[1:]:
            if a.startswith("--from="):
                start = int(a.split("=", 1)[1])
        run = MUTANTS[start - 1:]
        if not run:
            print("test-nettypes-units: --from=%d leaves no mutant (there are %d)" % (start, len(MUTANTS)))
            return 2
        print("test-nettypes-units --selftest: mutants %d-%d of %d" % (start, len(MUTANTS), len(MUTANTS)))
        for label, name, old, new in run:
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
        print("test-nettypes-units --selftest: %d of %d mutants caught" % (len(run) - missed, len(run)))
        return 1 if missed else 0
    for n, ok in rows:
        print("  [%s] %s" % ("PASS" if ok else "FAIL", n))
    if len(rows) != EXPECTED:
        print("CANNOT RUN: expected %d checks, made %d" % (EXPECTED, len(rows)))
        return 2
    failed = sum(1 for n, ok in rows if not ok)
    print("test-nettypes-units: %d checks, %d failed" % (len(rows), failed))
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
