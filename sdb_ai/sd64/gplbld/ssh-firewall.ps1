# ssh-firewall.ps1 - decide whether other computers may reach this machine's
# ssh server.  PROJECT_STATUS.md 5.9.
#
#   powershell -ExecutionPolicy Bypass -File ssh-firewall.ps1 -Installed -Restrict   loopback only
#   powershell -ExecutionPolicy Bypass -File ssh-firewall.ps1 -Installed -Open       any address
#   powershell -ExecutionPolicy Bypass -File ssh-firewall.ps1 -Show                  report, change nothing
#
# Exit 0 applied, 1 failed, 2 refused or the rule is not there yet, 3 (-Open only) the rule is open but sshd
# listens on this computer only, by a ListenAddress of its own (RELEASE_1.1 453).
#
# WHY THIS EXISTS.  The OpenSSH server is an opt-in install (default off since
# 1 Sep 2026 - see install-ssh.ps1); SD accounts sign in over ssh, the API being
# the other, independent way in.  Installing the capability also creates
# OpenSSH-Server-In-TCP and ENABLES it.  Measured on this machine, 16 Aug 2026:
#
#     Name  OpenSSH-Server-In-TCP   Enabled True   Direction Inbound
#     Profile Private               Action Allow   RemoteAddress Any
#
# So making the install unconditional would, on its own, open port 22 to the
# whole local network on EVERY install - including for somebody whose only use
# of ssh is reaching their own machine, which is the case that made ssh
# mandatory in the first place.  The exposure is therefore separated from the
# install: the server is always there, and whether anyone else may reach it is
# the checkbox.
#
# RemoteAddress, NOT Enabled=False.  Both would leave "ssh localhost" working -
# Windows does not filter loopback traffic - but a disabled rule reads as
# something that got switched off, and troubleshooting switches those back on.
# A rule scoped to 127.0.0.1 states the intent where an administrator will read
# it, in wf.msc, and survives being re-enabled by somebody who did not know why
# it was off.
#
# 24 Aug 26 - THAT SAID "127.0.0.1 and ::1" UNTIL TODAY, AND ::1 IS THE ONE
# VALUE WINDOWS WILL NOT TAKE.  Passing it threw on every run, so the rule was
# never scoped at all.  The restrict branch below carries the measurement.
#
# -Installed IS REQUIRED FOR ANY CHANGE, for the reason allow-ssh-groups.ps1
# gives at length: SD does not reconfigure an ssh server it did not install.
# That rule covers this rule as much as it covers sshd_config - restricting the
# firewall of a server that predates SD would break somebody's remote access
# just as thoroughly as editing their config would.
#
# THE RULE IS LOOKED UP TWO WAYS.  The name above is what the capability has
# used for every build seen here, but it is Microsoft's name and not ours, so a
# miss falls back to matching the display name.  Failing to find it is exit 2
# rather than 1: the likely reason is that the capability has not finished
# registering it and a restart is outstanding, which is not a failure.

param(
    [switch]$Installed,
    [switch]$Restrict,
    [switch]$Open,
    [switch]$Show,

    # 30 Aug 26 - PRE_RELEASE_FIXES 76.  Write "open" or "restricted" to this
    # path and exit, changing nothing.  The installer needs the CURRENT scope
    # before it draws the wizard, because it is the default state of the "allow
    # remote access" checkbox on a machine that already has an ssh server: the
    # owner's ruling is that the box shows the truth, so that leaving it alone
    # changes nothing in either direction.
    #
    # A FILE RATHER THAN stdout, because Inno's Exec cannot capture stdout and
    # this file's own record warns off the alternative: sd.iss:712 documents an
    # inline -Command that "carried a brace bug for its entire life".
    # ssh-preflight.ps1 -ReasonFile is the precedent being copied.
    #
    # IT IS READ-ONLY AND SO IT DOES NOT TAKE THE -Installed GATE.  Reading the
    # scope of a server SD did not install is not reconfiguring it (5.9).
    [string]$ScopeFile = ''
)

$ErrorActionPreference = 'Stop'

$ruleName = 'OpenSSH-Server-In-TCP'

# RELEASE_1.1 109, 24 Sep 2026 - sd.iss's [Code] Exec calls capture only the
# exit code, so a refusal's reason went nowhere.  Same log file install-ssh.ps1
# and allow-ssh-groups.ps1 append to, so one install's ssh setup is one file.
# 26 Oct 26, RELEASE_1.1 109: no log file (see install-ssh.ps1); output stays on stdout only.
function Write-Log {
    param([string]$Message)
    Write-Output $Message
}

# 03 Dec 26 - RELEASE_1.1 441 (Fable's network audit, A7).  EVERY MATCHING RULE, NOT THE FIRST.  This returned $r[0]: with the
# capability's rule (OpenSSH-Server-In-TCP) and the MSI's ("OpenSSH SSH Server Preview (sshd)") both present - this host has the
# MSI's beside an administrator's own - only one moved, and the other could stay open to every address after "remote.ssh off".
# Returns every inbound rule named OpenSSH-Server-In-TCP or displayed as 'OpenSSH SSH Server*', once each; possibly none.
function Get-SshRules {
    $all = @()
    $byName = Get-NetFirewallRule -Name $ruleName -ErrorAction SilentlyContinue
    if ($null -ne $byName) { $all += $byName }
    # Microsoft's name, not ours - match on what the user sees too.
    $all += @(Get-NetFirewallRule -ErrorAction SilentlyContinue |
                  Where-Object { $_.DisplayName -like 'OpenSSH SSH Server*' -and [string]$_.Direction -eq 'Inbound' })
    $seen = @{}
    $out = @()
    foreach ($r in $all) {
        if ($null -eq $r -or $seen.ContainsKey([string]$r.Name)) { continue }
        $seen[[string]$r.Name] = $true
        $out += $r
    }
    return $out
}

# 30 Aug 26 - ONE PLACE DECIDES OPEN OR SHUT, AND THAT IS DELIBERATE.
# -ScopeFile and -Show both need this answer, and on 30 Aug 2026 verify-tiers
# cost a run for exactly the shape of mistake two copies invite: the Count was
# updated and the list beside it was not.  A LIST, NOT A SCALAR - RemoteAddress
# can hold several entries, so this asks whether ANY of them is the
# unrestricted one rather than comparing a joined string.  Case-insensitive on
# purpose: "Any" is Windows' own keyword, not data.
#
# 03 Dec 26 - RELEASE_1.1 437 (owner, 3 Dec 2026: "ssh and the api need to be accessible remotely (ie: remote workers, traveling
# administrators ...) ... the behavior needs to be the same between linux and windows").  OPEN MEANS EVERY NETWORK TYPE TOO.  The
# capability's rule is Profile Private, and -Open set only RemoteAddress, so "remote" ssh worked only while Windows called the network
# Private: on a Public or Domain network nobody could reach it.  Linux's "local and remote" is `ufw allow 22/tcp` (or the active
# firewalld zone): reachable from anywhere.  So open is RemoteAddress Any AND Profile Any; Any address on fewer profiles is not open.
function Test-RuleAllProfiles($rule) {
    if ($null -eq $rule) { return $false }
    $p = [string]$rule.Profile
    return (($p -eq 'Any') -or (($p -match 'Domain') -and ($p -match 'Private') -and ($p -match 'Public')))
}

function Test-RuleOpen($rule) {
    if ($null -eq $rule) { return $false }
    $addrs = ($rule | Get-NetFirewallAddressFilter).RemoteAddress
    return (([string]$rule.Enabled -eq 'True') -and ($addrs -contains 'Any') -and (Test-RuleAllProfiles $rule))
}

# 03 Dec 26 - RELEASE_1.1 437 (Fable's network audit, D2): -ScopeFile answers the installer, which defaults a checkbox from it and
# must never shut what is open, so it keeps "open to any address" - a rule open on fewer network types is OPEN there.  -Show and the
# -Open read-back use Test-RuleOpen, which also wants every network type.  A disabled rule is open to nobody (audit A8).
function Test-RuleAddrOpen($rule) {
    if ($null -eq $rule) { return $false }
    if ([string]$rule.Enabled -ne 'True') { return $false }
    # 03 Dec 26 - RELEASE_1.1 447: ANY address other than this computer's own is open to someone.  It was "Any" only, so a rule an
    # administrator narrowed to some addresses read as shut, and the installer's scope read would then default its box to shut.
    return (@(@(($rule | Get-NetFirewallAddressFilter).RemoteAddress) | Where-Object { ($_ -notlike '127.*') -and ($_ -ne '::1') }).Count -gt 0)
}

# 03 Dec 26 - RELEASE_1.1 447: open to some addresses only (narrowed by address, not by network type).  Linux says "ON for some
# addresses only" for its ufw form of the same.
function Test-RuleSomeAddrs($rule) {
    return ((Test-RuleAddrOpen $rule) -and -not (@(($rule | Get-NetFirewallAddressFilter).RemoteAddress) -contains 'Any'))
}

# 03 Dec 26 - RELEASE_1.1 441: a -Restrict read-back.  127.0.0.1 alone, in any of the forms Windows may give it back in; Enabled
# too, since -Restrict sets it True.  "Not open to Any" would pass a rule left at LocalSubnet by a call that failed quietly.
function Test-RuleLoopbackOnly($rule) {
    if ($null -eq $rule) { return $false }
    $addrs = @(($rule | Get-NetFirewallAddressFilter).RemoteAddress)
    if ($addrs.Count -eq 0 -or [string]$rule.Enabled -ne 'True') { return $false }
    foreach ($a in $addrs) { if (@('127.0.0.1', '127.0.0.1/32', '127.0.0.1/255.255.255.255') -notcontains [string]$a) { return $false } }
    return $true
}

# 03 Dec 26 - RELEASE_1.1 442: and the DisplayName, so two rules can be told apart (441); Profile was already printed.
function Write-State($rule) {
    $addr = ($rule | Get-NetFirewallAddressFilter).RemoteAddress -join ','
    Write-Log ("ssh-firewall: " + $rule.Name + "  (" + $rule.DisplayName + ")  Enabled=" + $rule.Enabled +
                  "  Profile=" + $rule.Profile + "  RemoteAddress=" + $addr)
}

# 03 Dec 26 - RELEASE_1.1 438 (Fable's network audit, A3).  WHETHER WINDOWS FIREWALL FILTERS AT ALL.  OFF, LOCAL and ON were read from
# a rule's RemoteAddress alone; with a profile's firewall off, or its default inbound action Allow, the rule gates nothing there and
# "OFF" is false.  Linux's ssh_show says "NOT GATED BY THIS MACHINE'S FIREWALL" for the same state (sd-elevate ssh_show).  The other
# way round, "Block all incoming connections" (AllowInboundRules False) makes every allow rule, SD's too, admit nobody.
# REPORT ONLY: no profile is ever changed and nothing is refused (Linux's refusal where no firewall runs is its S.332, a known
# defect).  The ActiveStore is read - what is in force, Group Policy included - not the local store, whose "NotConfigured" says
# nothing.  Returns the profiles, or one object with Error; prints nothing (memory ps-function-output-trap).
function Get-FwProfiles {
    try { return @(Get-NetFirewallProfile -PolicyStore ActiveStore -ErrorAction Stop) }
    catch { return [pscustomobject]@{ Error = $_.Exception.Message } }
}

# $loopbackOnly: sshd was read listening on this computer only (439), so an unfiltered network still reaches nothing.
function Write-ProfileReport([bool]$loopbackOnly) {
    $ps = @(Get-FwProfiles)
    if ($ps.Count -eq 1 -and $ps[0].PSObject.Properties['Error']) {
        Write-Output ('ssh-firewall: whether Windows Firewall is on could not be read (' + $ps[0].Error + ')')
        return
    }
    $unf = @($ps | Where-Object { [string]$_.Enabled -eq 'False' -or [string]$_.DefaultInboundAction -eq 'Allow' } | ForEach-Object { [string]$_.Name })
    $blk = @($ps | Where-Object { [string]$_.Enabled -ne 'False' -and [string]$_.AllowInboundRules -eq 'False' } | ForEach-Object { [string]$_.Name })
    foreach ($p in $ps) {
        Write-Output ('ssh-firewall: Windows Firewall ' + $p.Name + ': Enabled=' + $p.Enabled + '  DefaultInboundAction=' +
                      $p.DefaultInboundAction + '  AllowInboundRules=' + $p.AllowInboundRules)
    }
    if ($unf.Count -gt 0) {
        if ($loopbackOnly) {
            Write-Output ('ssh-firewall: on ' + ($unf -join ', ') + ' networks Windows Firewall does not filter; sshd listens on this computer only, so other computers cannot reach ssh there either')
        } else {
            Write-Output ('ssh-firewall: on ' + ($unf -join ', ') + ' networks Windows Firewall does not filter, so other computers can reach ssh whatever SD''s rule says')
        }
    }
    if ($blk.Count -gt 0) {
        Write-Output ('ssh-firewall: on ' + ($blk -join ', ') + ' networks Windows Firewall blocks all incoming connections, so SD''s rule lets nobody in there')
    }
}

# 03 Dec 26 - RELEASE_1.1 442 (Fable's network audit, A8).  AN INBOUND BLOCK RULE WINS OVER SD'S ALLOW RULE.  api-firewall.ps1 has
# reported one for the API since RELEASE_1.1 317 (Get-ApiBlockRules); ssh had nothing.  Enabled inbound Block rules for either
# OpenSSH server's sshd.exe, or naming TCP port 22 (or the port SD's rule opens), are NAMED, NEVER REMOVED: one may be the
# administrator's own, and loosening is theirs.  Only the enabled inbound Block rules are listed and then read one by one, as
# api-firewall does, because listing every filter is refused unelevated and -Show is meant for an ordinary window too.
# Returns the rules, possibly none, or one object with Error; prints nothing.
function Get-SshBlockRules([string[]]$ports) {
    $found = @()
    $pf64 = $(if ($env:ProgramW6432) { $env:ProgramW6432 } else { $env:ProgramFiles })
    $exes = @((Join-Path $env:SystemRoot 'System32\OpenSSH\sshd.exe'), (Join-Path $pf64 'OpenSSH\sshd.exe'))
    try {
        foreach ($r in @(Get-NetFirewallRule -Direction Inbound -Action Block -Enabled True -ErrorAction Stop)) {
            $hit = $false
            foreach ($af in @($r | Get-NetFirewallApplicationFilter -ErrorAction SilentlyContinue)) {
                if ($af.Program -and $af.Program -ne 'Any') {
                    $prog = [Environment]::ExpandEnvironmentVariables([string]$af.Program)
                    foreach ($e in $exes) { if ($prog -ieq $e) { $hit = $true } }
                }
            }
            foreach ($pf in @($r | Get-NetFirewallPortFilter -ErrorAction SilentlyContinue)) {
                if (($pf.Protocol -eq 'TCP' -or $pf.Protocol -eq 'Any')) {
                    foreach ($p in $ports) { if (@($pf.LocalPort) -contains [string]$p) { $hit = $true } }
                }
            }
            if ($hit) { $found += $r }
        }
    }
    catch {
        # As api-firewall measured: the filtered query THROWS when there is no Block rule at all.  That is "none".
        if ($_.Exception.Message -match 'No (matching )?MSFT_NetFirewallRule objects found') { return }
        return [pscustomobject]@{ Error = $_.Exception.Message }
    }
    return $found
}

function Write-SshBlockWarning([string[]]$ports) {
    foreach ($b in @(Get-SshBlockRules $ports)) {
        if ($b.PSObject.Properties['Error']) { Write-Output ('ssh-firewall: could not read the other firewall rules (' + $b.Error + ')'); continue }
        Write-Output ('ssh-firewall: WARNING - the inbound Block rule "' + $b.DisplayName + '" (' + $b.Name +
                      ') wins over SD''s allow rule, so other computers cannot reach ssh until it is disabled or removed')
    }
}

# The TCP ports SD's ssh rules open (22 for both OpenSSH servers' rules); 22 if none can be read.  Prints nothing.
function Get-SshPorts($rules) {
    $ports = @()
    foreach ($r in $rules) {
        foreach ($pf in @($r | Get-NetFirewallPortFilter -ErrorAction SilentlyContinue)) {
            foreach ($lp in @($pf.LocalPort)) { if ([string]$lp -match '^\d+$' -and $ports -notcontains [string]$lp) { $ports += [string]$lp } }
        }
    }
    if ($ports.Count -eq 0) { $ports = @('22') }
    return $ports
}

# 03 Dec 26 - RELEASE_1.1 439: the addresses something listens on for those ports now, read from the kernel's table (unelevated
# too); prints nothing.  A loopback address is 127.x.x.x or ::1.
function Get-SshListening([string[]]$ports) {
    $out = @()
    foreach ($c in @(Get-NetTCPConnection -State Listen -ErrorAction SilentlyContinue)) {
        if ($ports -contains [string]$c.LocalPort -and $out -notcontains [string]$c.LocalAddress) { $out += [string]$c.LocalAddress }
    }
    return $out
}

function Test-LoopbackAddr([string]$a) {
    return (($a -match '^127\.') -or ($a -eq '::1'))
}

try {
    # 03 Dec 26 - RELEASE_1.1 441: every matching rule (Get-SshRules); each step below acts on, or reads, all of them.
    $rules = @(Get-SshRules)

    # -ScopeFile IS ANSWERED FIRST, BEFORE THE "no rule" EXIT BELOW, because it
    # has to answer even when there is no rule.  A missing rule is not an error
    # for this question: it means nothing is open, which is exactly what the
    # caller needs to know, and exiting 2 here would leave the installer with no
    # answer at all for a case that has a perfectly good one.
    # 03 Dec 26 - RELEASE_1.1 441: 'open' if ANY rule is open to any address - one open rule is enough to reach ssh, and the installer
    # defaults its checkbox from this, so it must never read an open machine as shut.
    if ($ScopeFile -ne '') {
        $verdict = 'restricted'
        foreach ($rule in $rules) { if (Test-RuleAddrOpen $rule) { $verdict = 'open' } }
        [System.IO.File]::WriteAllText($ScopeFile, $verdict, [System.Text.Encoding]::ASCII)
        Write-Output ("ssh-firewall: current scope is " + $verdict + " (" + $rules.Count + " OpenSSH rule(s) read)")
        exit 0
    }

    if ($rules.Count -eq 0) {
        Write-Log "ssh-firewall: no inbound OpenSSH rule found - the capability has probably not finished registering it, which a restart completes"
        exit 2
    }
    $ports = @(Get-SshPorts $rules)

    if ($Show) {
        foreach ($rule in $rules) { Write-State $rule }
        # 30 Aug 26 - AND SAY WHAT IT MEANS.  "remote.ssh" with no keyword runs
        # this, and until now an administrator asking who may reach ssh got a
        # firewall rule dumped at them rather than an answer.  api-listener.ps1
        # -Show ends on a plain sentence and this now matches it.  The test is
        # Test-RuleOpen, the SAME function -ScopeFile uses, so the reported
        # state and the state the installer defaults its checkbox from cannot
        # disagree.
        # 03 Dec 26 - RELEASE_1.1 441: ON only when EVERY rule is open on every type of network; otherwise the rules that differ are
        # named.  Allow rules add up, so the networks other computers reach ssh on are those of the rules open to any address.
        $notOpen  = @($rules | Where-Object { -not (Test-RuleOpen $_) })
        $addrOpen = @($rules | Where-Object { Test-RuleAddrOpen $_ })
        $differ   = ($notOpen | ForEach-Object { '"' + $_.DisplayName + '"' }) -join ', '
        # 03 Dec 26 - RELEASE_1.1 439: what sshd listens on.  A listener on this computer only admits nobody else whatever the rules say.
        $listen = @(Get-SshListening $ports)
        $loopOnly = ($listen.Count -gt 0) -and (@($listen | Where-Object { -not (Test-LoopbackAddr $_) }).Count -eq 0)
        if ($listen.Count -gt 0) { Write-Output ('ssh-firewall: listening on port ' + ($ports -join ',') + ': ' + ($listen -join ', ')) }
        else { Write-Output ('ssh-firewall: nothing is listening on port ' + ($ports -join ',')) }
        if ($loopOnly) {
            Write-Output 'ssh-firewall: state is OFF - sshd listens on this computer only, so only this computer may connect over ssh'
        } elseif ($notOpen.Count -eq 0) {
            Write-Output 'ssh-firewall: state is ON - other computers may connect over ssh, on every type of network'
        } elseif (@($addrOpen | Where-Object { Test-RuleAllProfiles $_ }).Count -gt 0) {
            Write-Output ('ssh-firewall: state is MIXED - another rule lets other computers connect over ssh on every type of network, but ' +
                          $differ + ' differ(s); remote.ssh on or off sets every rule the same')
        } elseif (($addrOpen.Count -gt 0) -and (@($addrOpen | Where-Object { -not (Test-RuleSomeAddrs $_) }).Count -eq 0)) {
            # 03 Dec 26 - RELEASE_1.1 447
            $who = ($addrOpen | ForEach-Object { @(($_ | Get-NetFirewallAddressFilter).RemoteAddress) -join ',' }) -join '; '
            Write-Output ('ssh-firewall: state is ON for some addresses only - other computers at ' + $who +
                          ' may connect over ssh; remote.ssh on opens it to every address, on every type of network')
        } elseif ($addrOpen.Count -gt 0) {
            $nets = ($addrOpen | ForEach-Object { [string]$_.Profile }) -join ', '
            Write-Output ('ssh-firewall: state is OFF on some networks - other computers may connect only while Windows calls the network ' +
                          $nets + '; remote.ssh on opens it on every type of network')
            if ($rules.Count -gt 1) { Write-Output ('ssh-firewall: the rule(s) not open on every type of network: ' + $differ) }
        } else {
            Write-Output 'ssh-firewall: state is OFF - only this computer may connect over ssh'
        }
        Write-ProfileReport $loopOnly     # 03 Dec 26 - RELEASE_1.1 438
        Write-SshBlockWarning $ports      # 03 Dec 26 - RELEASE_1.1 442
        exit 0
    }

    # 30 Aug 26 - THE GATE STAYS, ITS REASON IS NARROWED.  PRE_RELEASE_FIXES 76.
    # It used to mean "SD installed this server, so SD may reconfigure it" (5.9).
    # The owner's ruling of 30 Aug 2026 is that the installer must also offer the
    # scope choice on a server SD did NOT install, so the flag now means the
    # weaker and more accurate thing: THE CALLER HAS ESTABLISHED THAT IT MAY
    # CHANGE THIS RULE.  For the installer that means the reader was shown a
    # checkbox pre-set to the rule's current scope, so an untouched box changes
    # nothing; for a person at a prompt it means they typed it deliberately.
    #
    # THE NAME IS KEPT ON PURPOSE.  It appears in the installer's own closing
    # text and in the documentation as the command to re-run by hand, so
    # renaming it would silently invalidate instructions already given to users.
    # What 5.9 still forbids is untouched: nothing here edits sshd_config.
    # 03 Dec 26 - RELEASE_1.1 439: nothing HERE does; allow-ssh-groups.ps1 -ListenLocal / -ListenAny (run below) edits it, and only
    # for an ssh server SD installed (-ListenAny also takes out SD's own block wherever it finds it).  5.9 is kept there.
    if (-not $Installed) {
        Write-Log "ssh-firewall: -Installed not given - it is the deliberate-action gate, and this script will not change a firewall rule without it"
        exit 2
    }

    $principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
    if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        Write-Log "ssh-firewall: not elevated - the firewall cannot be changed without it"
        exit 1
    }

    if ($Open -and $Restrict) {
        Write-Log "ssh-firewall: -Open and -Restrict are contradictory"
        exit 1
    }
    if (-not $Open -and -not $Restrict) {
        Write-Log "ssh-firewall: give -Open or -Restrict"
        exit 1
    }

    if ($Open) {
        # Put it back the way the capability leaves it.  Said explicitly rather
        # than "do nothing", because a REINSTALL may be widening a rule this
        # script restricted last time.
        # 03 Dec 26 - RELEASE_1.1 437: and on every type of network (Profile Any), as Linux's "local and remote".
        # 03 Dec 26 - RELEASE_1.1 441: every matching rule.
        foreach ($rule in $rules) {
            Write-Log ("ssh-firewall: opening " + $rule.Name + " (" + $rule.DisplayName + ")")
            Set-NetFirewallRule -Name $rule.Name -RemoteAddress Any -Profile Any -Enabled True
        }
        Write-Log "ssh-firewall: other computers MAY reach this machine over ssh, on every type of network"
    }
    else {
        # 24 Aug 26 - 127.0.0.1 ALONE.  THIS LINE USED TO PASS @('127.0.0.1','::1')
        # AND IT THREW EVERY TIME IT RAN, WHICH WAS THE WHOLE BUG.
        #
        # Windows refuses ANY IPv6 loopback literal in -RemoteAddress:
        # "An unspecified, multicast, broadcast, or loopback IPv6 address was
        # specified".  Under ErrorActionPreference Stop the whole call throws,
        # the catch below reports FAILED and exits 1, and the rule is LEFT AT
        # RemoteAddress=Any - port 22 open to the local network, which is the
        # exact exposure this script exists to prevent.
        #
        # IT WAS NEVER A REGRESSION.  sd.iss only calls this when SshWasAbsent,
        # so on every machine it had run on - all of which already had sshd - the
        # step exited before reaching here.  Found on the first install ever
        # performed on a machine with no ssh server, VM Windows 11 -
        # sshRemoteTest, 24 Aug 2026.
        #
        # DROPPING ::1 IS SAFE AND THAT WAS MEASURED, NOT ASSUMED - it matters
        # because sshd binds :::22 as well as 0.0.0.0:22, so an IPv6 "ssh
        # localhost" is a real case.  With the rule scoped to 127.0.0.1 alone,
        # dialled with a socket of the MATCHING address family each time:
        #     127.0.0.1:22 via AF_INET   REACHABLE
        #     ::1:22       via AF_INET6  REACHABLE
        # which is the header's own point above - Windows does not filter
        # loopback traffic at all, so the value here only has to be something no
        # remote address matches.  127.0.0.1/32 is accepted too and normalises
        # to the same thing; the bare address is what wf.msc shows most plainly.
        #
        # probe-sshfirewall.ps1 re-takes this measurement, and it names the
        # address family on every dial: New-Object Net.Sockets.TcpClient defaults
        # to AF_INET and CANNOT dial an IPv6 literal, which fails with "None of
        # the discovered or specified addresses match the socket address family"
        # and reads exactly like "::1 is blocked".  That false reading was drawn
        # here first and nearly became the reason not to make this fix.
        # 03 Dec 26 - RELEASE_1.1 441: every matching rule.
        foreach ($rule in $rules) {
            Write-Log ("ssh-firewall: restricting " + $rule.Name + " (" + $rule.DisplayName + ")")
            Set-NetFirewallRule -Name $rule.Name -RemoteAddress '127.0.0.1' -Enabled True
        }
        Write-Log "ssh-firewall: ssh is reachable FROM THIS MACHINE ONLY"
    }

    # ***THE VERDICT IS GATED ON A READ-BACK, NOT ON HAVING MADE THE CALL.***
    # PRE_RELEASE_FIXES 81.  This script already avoids the '::1' literal that
    # made the call throw - the comment above records it - but it still trusted
    # the throw/catch to catch a failure, and api-firewall.ps1 proved on
    # 30 Aug 2026 that the CIM error can come back NON-TERMINATING despite
    # ErrorActionPreference = 'Stop': it printed the error, carried on, claimed
    # "reachable FROM THIS MACHINE ONLY", printed RemoteAddress=Any underneath
    # and exited 0.
    #
    # NOTHING IS KNOWN TO BE WRONG HERE, and that is the point of adding it
    # anyway: the two scripts do the same job and one of them was found lying
    # about it, so both now check the machine instead of assuming the call
    # worked.  Test-RuleOpen is the same function -Show and -ScopeFile use.
    # 03 Dec 26 - RELEASE_1.1 441: EVERY rule is read back and every one must read as asked: -Open open to any address on every
    # type of network (Test-RuleOpen), -Restrict 127.0.0.1 alone (Test-RuleLoopbackOnly - "not open" alone would pass a rule at
    # Any on Private, which still admits the network).
    $wantOpen = [bool]$Open
    $bad = 0
    foreach ($rule in $rules) {
        $applied = Get-NetFirewallRule -Name $rule.Name
        if ($wantOpen) { $asked = Test-RuleOpen $applied } else { $asked = Test-RuleLoopbackOnly $applied }
        if (-not $asked) {
            $bad++
            Write-Log ('ssh-firewall: FAILED - the rule ' + $applied.Name + ' was NOT changed.  Asked for ' +
                          $(if ($wantOpen) { 'Any on every type of network' } else { '127.0.0.1' }) +
                          ', the rule still reads ' +
                          ((($applied | Get-NetFirewallAddressFilter).RemoteAddress) -join ',') + ' on ' + [string]$applied.Profile)
        }
        Write-State $applied
    }
    if ($bad -gt 0) { exit 1 }

    # 03 Dec 26 - RELEASE_1.1 439 (Fable's network audit, A4).  "LOCAL ssh ONLY" AT THE LISTENER TOO, AS LINUX AND WINDOWS SOLO DO IT.
    # The rule scoped to 127.0.0.1 gates nothing where Windows Firewall does not filter (438), while sshd listens on every address;
    # Linux Core writes ListenAddress 127.0.0.1 and ::1 (ssh-forcecommand.sh --local-only, checked with sshd -T) and Windows Solo
    # binds its sshd to loopback (solo-sshd.ps1).  allow-ssh-groups.ps1 does the sshd_config edit, with its backup, sshd -T and
    # put-back pattern: -ListenLocal writes SD's local-only block ONLY for an ssh server SD installed (HKLM\SOFTWARE\SD
    # SshInstalledBySd = 1) and says so otherwise; -ListenAny takes SD's block out again.  Each restarts sshd and reads back what
    # listens.  A CHILD powershell, so its 'exit' and Stop preference cannot reach this one; its own lines are its report.
    $ags = Join-Path $PSScriptRoot 'allow-ssh-groups.ps1'
    $psExe = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $listenArg = $(if ($wantOpen) { '-ListenAny' } else { '-ListenLocal' })
    if (-not (Test-Path -LiteralPath $ags)) {
        Write-Log ('ssh-firewall: FAILED - ' + $ags + ' is not there, so what sshd listens on was not set')
        exit 1
    }
    Write-Log ('ssh-firewall: running ' + $ags + ' ' + $listenArg)
    & $psExe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File $ags $listenArg
    $listenRc = $LASTEXITCODE
    if ($listenRc -eq 2) {
        # No sshd_config yet: sshd has never started.  The same answer as "no rule yet" - a restart, then this again.
        Write-Log ('ssh-firewall: what sshd listens on was NOT set yet (' + $listenArg + ' exited 2); the firewall rules above are set')
        exit 2
    }
    if ($listenRc -ne 0) {
        Write-Log ('ssh-firewall: FAILED - ' + $listenArg + ' exited ' + $listenRc + '; the firewall rules above are set, what sshd listens on is not')
        exit 1
    }

    $listen = @(Get-SshListening $ports)
    $loopOnly = ($listen.Count -gt 0) -and (@($listen | Where-Object { -not (Test-LoopbackAddr $_) }).Count -eq 0)
    Write-ProfileReport $loopOnly                  # 03 Dec 26 - RELEASE_1.1 438
    if ($wantOpen) { Write-SshBlockWarning $ports } # 03 Dec 26 - RELEASE_1.1 442
    # 03 Dec 26 - RELEASE_1.1 453, as Linux S.334 (its installer said "ssh access: ENABLED" while sshd listened on this computer
    # only).  -ListenAny exits 0 when SD's block is out and sshd still listens on loopback only by a ListenAddress of its own (a
    # server SD did not install, whose configuration SD does not change): the rule is open but no other computer can connect.
    # That is not "applied": exit 3, so the installer and remote.ssh on say NOT ENABLED instead of open.
    if ($wantOpen -and $loopOnly) {
        Write-Log ('ssh-firewall: NOT ENABLED for other computers - the rule is open, but sshd listens on this computer only (' +
                   ($listen -join ', ') + '), by a ListenAddress in its own sshd_config')
        exit 3
    }
    exit 0
}
catch {
    Write-Log ("ssh-firewall: FAILED - " + $_.Exception.Message)
    Write-Log $_.ScriptStackTrace
    exit 1
}
