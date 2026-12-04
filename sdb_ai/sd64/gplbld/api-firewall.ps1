# api-firewall.ps1 - decide whether other computers may reach this machine's
# SD API port.  PROJECT_STATUS.md 5.9, and the posture B reversal in 8.
#
#   powershell -ExecutionPolicy Bypass -File api-firewall.ps1 -Open              any address
#   powershell -ExecutionPolicy Bypass -File api-firewall.ps1 -Restrict          this machine only
#   powershell -ExecutionPolicy Bypass -File api-firewall.ps1 -Remove            take the rule away
#   powershell -ExecutionPolicy Bypass -File api-firewall.ps1 -Show              report, change nothing
#   powershell -ExecutionPolicy Bypass -File api-firewall.ps1 -ScopeFile <path>  write one word and stop
#   powershell -ExecutionPolicy Bypass -File api-firewall.ps1 -Retarget          move a rule left on the old port 4243 to 4247, scope untouched
#   powershell -ExecutionPolicy Bypass -File api-firewall.ps1 -Open -Profiles Private[,Domain,Public|Any]   any address, those network types only
#   powershell -ExecutionPolicy Bypass -File api-firewall.ps1 -Open -KeepAddresses   as -Open, but a rule narrowed to some addresses keeps them
#   powershell -ExecutionPolicy Bypass -File api-firewall.ps1 -ProfileFile <path>  write the rule's network types ('Domain,Private,Public', 'Private', ... or 'none') and stop
#
# Exit 0 applied, 1 failed, 2 refused.  ELEVATED - creating a firewall rule is
# a machine-wide change.  -Show, -ScopeFile and -ProfileFile are the read-only
# modes and none of them takes the elevation gate.
#
# 03 Dec 26 - RELEASE_1.1 445 (owner, 3 Dec 2026: SD opens every network type, the administrator may narrow it with Windows Firewall,
# and SD keeps that choice through upgrade, reinstall, reload and repair; agreed with Linux, its S.333).  The uninstaller removes this
# rule, so it notes the network types (-ProfileFile) beside the Keep note, and the reload puts exactly those back (-Open -Profiles).
# 03 Dec 26 - RELEASE_1.1 438: -Show, -Open and -Restrict also report whether Windows Firewall filters at all on each network type
# (Get-NetFirewallProfile, the ActiveStore: the default store reads NotConfigured, measured on the host 3 Dec 26).  Report only.
# 03 Dec 26 - RELEASE_1.1 442: Write-State prints the rule's Profile, which the open/shut verdict has depended on since 437.
# 03 Dec 26 - RELEASE_1.1 447, as Linux's "ufw: narrowed" (installsdcore.sh 2190: no rule for every address is added back):
# -Open -KeepAddresses, which only the installer's put-back of a KEPT rule passes (sd.iss KeepApiFirewallOpen), leaves a rule the
# administrator narrowed to some addresses on exactly those addresses.  -Open alone (remote.api open, a box ticked) is every address.
#
# 01 Oct 26 - THE PORT IS 4247 AND THERE IS NO -Port.  The owner ruled the API
# port fixed and not adjustable (SD_API_PORT in gplsrc/sddefs.h; it was 4243,
# which is OpenQM's).  A rule made by W1.1-1 or earlier still names 4243 and so
# admits nothing on 4247: -Show and -ScopeFile say so rather than describing its
# scope as if it applied, and -Retarget moves the one field, which the installer
# runs on an upgrade, where -Open and -Restrict must not run (they would change
# the scope on the strength of a box nobody saw).  -Open and -Restrict also
# correct the port of an existing rule, since they update it in place.
#
# -ScopeFile EXISTS FOR THE INSTALLER, and ssh-firewall.ps1's -ScopeFile is the
# precedent being copied.  PRE_RELEASE_FIXES 147: after an uninstall that kept
# the database and a reinstall, the API listens and its rule is gone, and the
# closing box has to say so - which it may only do if it MEASURED it.  A message
# that asserted "nobody can reach the API" from the install path alone would be
# a claim about a machine nobody looked at.
#
# THREE ANSWERS, NOT TWO, and that is the difference from the ssh one.  There it
# is always a question about a rule Windows created, so "open" or "restricted"
# covers it.  Here the rule is ours and may be ABSENT, which is the whole state
# 147 is about - so a missing rule answers "none" rather than being an error.
#
# WHY THIS IS NOT ssh-firewall.ps1 WITH A DIFFERENT PORT, which was the first
# thing tried.  That script TOGGLES a rule somebody else created: installing
# the OpenSSH capability creates OpenSSH-Server-In-TCP and enables it, so the
# question there is only how wide it should be.  NOTHING CREATES A RULE FOR
# 4247.  So this one owns its rule - it makes it, it names it, and -Remove
# takes it away on uninstall, which ssh-firewall must never do to Microsoft's.
#
# THE RULE IS OURS, AND THE NAME SAYS SO.  An administrator reading wf.msc
# should be able to tell at a glance which rules SD put there and remove them
# with the product.  Hence the SD- prefix and a description naming the config
# parameter that decides whether anything is listening at all.
#
# RemoteAddress, NOT Enabled=False, for -Restrict.  Same reasoning as
# ssh-firewall.ps1: both leave a local client working, because Windows does not
# filter loopback, but a DISABLED rule reads as something that got switched off
# and troubleshooting switches those back on.  A rule scoped to 127.0.0.1 and
# ::1 states the intent where somebody will read it.
#
# THE PORT IS NOT READ FROM sd.conf, deliberately.  This runs during
# installation, before the data tree is necessarily complete, and sd.conf no
# longer holds a port at all - APIPORT is an on/off switch (gplsrc/config.c) and
# the port is the constant below.  gplbld/test-apiport-units.py checks that it
# is the same number as SD_API_PORT.
#
# IT DOES NOT CHECK WHETHER SD IS LISTENING, and that is not an oversight: the
# rule outlives any particular run of the service, APIPORT can be commented out
# and back in without touching the firewall, and a rule for a port nothing has
# opened yet admits nothing.  api-firewall says who MAY reach the port; sd.conf
# says whether there is one.

param(
    [switch]$Open,
    [switch]$Restrict,
    [switch]$Remove,
    [switch]$Show,
    [switch]$Retarget,
    [string]$ScopeFile = '',
    [string]$Profiles = '',      # 03 Dec 26 - RELEASE_1.1 445: with -Open only
    [string]$ProfileFile = '',   # 03 Dec 26 - RELEASE_1.1 445: read-only, for the uninstaller's note
    [switch]$KeepAddresses       # 03 Dec 26 - RELEASE_1.1 447: with -Open only; the put-back of a kept rule
)

$ErrorActionPreference = 'Stop'

# SD_API_PORT (gplsrc/sddefs.h).  Not a parameter, on purpose - see the header.
$Port = 4247

$ruleName    = 'SD-API-In-TCP'
$displayName = 'SD API (SDClient)'

function Get-ApiRule {
    return (Get-NetFirewallRule -Name $ruleName -ErrorAction SilentlyContinue)
}

# THE PORT THE RULE NAMES, as text ('' when there is no rule).  A rule made by
# an earlier build names 4243; asking it about scope as if it admitted traffic
# to 4247 would be a query that answers wrongly (5.23).
function Get-RulePort($rule) {
    if ($null -eq $rule) { return '' }
    return [string](($rule | Get-NetFirewallPortFilter).LocalPort)
}

function Test-RulePortOk($rule) {
    return ((Get-RulePort $rule) -eq [string]$Port)
}

# ONE PLACE DECIDES OPEN OR SHUT, which is ssh-firewall.ps1's rule and its
# comment says why: two copies of this test invite the failure where one is
# updated and the other is not.  -ScopeFile and the read-back verdict at the
# bottom both come here.
#
# A LIST, NOT A SCALAR - RemoteAddress can hold several entries, so this asks
# whether ANY of them is the unrestricted one rather than comparing a joined
# string.  A missing rule is not open.
#
# 03 Dec 26 - RELEASE_1.1 437 (owner, 3 Dec 2026: "ssh and the api need to be accessible remotely ... the behavior needs to be the
# same between linux and windows").  OPEN IS EVERY NETWORK TYPE TOO, as ssh-firewall.ps1: Any address on fewer profiles than
# Domain, Private and Public is not open (Linux's "local and remote" opens the port with no network-type limit).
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

# 03 Dec 26 - RELEASE_1.1 437 (Fable's network audit, D2): -ScopeFile answers the installer, which writes APILOCAL and the Keep note
# from it and must never shut what is open, so it keeps "open to any address" - a rule open on fewer network types is OPEN there.
# -Show and the -Open read-back use Test-RuleOpen, which also wants every network type.  A disabled rule is open to nobody (audit A8).
function Test-RuleAddrOpen($rule) {
    if ($null -eq $rule) { return $false }
    if ([string]$rule.Enabled -ne 'True') { return $false }
    # 03 Dec 26 - RELEASE_1.1 447: ANY address other than this computer's own is open to someone.  It was "Any" only, so a rule an
    # administrator narrowed to some addresses read 'restricted', and a reinstall then wrote APILOCAL=1 and shut an open API.
    return (@(@(($rule | Get-NetFirewallAddressFilter).RemoteAddress) | Where-Object { ($_ -notlike '127.*') -and ($_ -ne '::1') }).Count -gt 0)
}

# 03 Dec 26 - RELEASE_1.1 447: open to some addresses only (Linux's "ON for some addresses only").
function Test-RuleSomeAddrs($rule) {
    return ((Test-RuleAddrOpen $rule) -and -not (@(($rule | Get-NetFirewallAddressFilter).RemoteAddress) -contains 'Any'))
}

# 19 Nov 26 - RELEASE_1.1 317 (VM sit7; owner, asked whether SD should remove such a rule or only report it: "warn only").
# AN INBOUND BLOCK RULE WINS OVER OUR ALLOW RULE, and Windows makes one when somebody presses Cancel at its "allow sdwind
# through?" prompt.  Measured on sit7: with an enabled Block rule for sdwind.exe, remote.api on left the listener on 0.0.0.0:4247
# and SD-API-In-TCP at Any, a TLS handshake from another computer timed out, and -Show said "other computers ... may reach the
# API".  This NEVER removes the rule: it may be the administrator's own (tight as delivered, loosening is theirs); it names it.
# Two kinds are reported: enabled inbound Block rules for SD's sdwind.exe (the program the API listens in), and ones that name
# TCP port 4247.  Returns the rules, possibly none; a failure to read the firewall returns none and says so.
# The query asks for the enabled inbound Block rules only and then reads each one's program and port: listing every filter on
# the machine (Get-NetFirewall*Filter -All) is refused unelevated ("Access is denied", measured on the host 19 Nov 26), and -Show
# is meant for an ordinary window too.
function Get-ApiBlockRules {
    $found = @()
    try {
        $sdwind = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot 'usr\bin\sdwind.exe'))
        foreach ($r in @(Get-NetFirewallRule -Direction Inbound -Action Block -Enabled True -ErrorAction Stop)) {
            $hit = $false
            foreach ($af in @($r | Get-NetFirewallApplicationFilter -ErrorAction SilentlyContinue)) {
                if ($af.Program -and $af.Program -ne 'Any' -and
                    [Environment]::ExpandEnvironmentVariables($af.Program) -ieq $sdwind) { $hit = $true }
            }
            foreach ($pf in @($r | Get-NetFirewallPortFilter -ErrorAction SilentlyContinue)) {
                if (($pf.Protocol -eq 'TCP' -or $pf.Protocol -eq 'Any') -and (@($pf.LocalPort) -contains [string]$Port)) { $hit = $true }
            }
            if ($hit) { $found += $r }
        }
    }
    catch {
        # Get-NetFirewallRule with filters THROWS when there is no Block rule at all: "No matching MSFT_NetFirewallRule objects
        # found by CIM query ..." (measured on the host 19 Nov 26).  That is the answer "none", not a failure.
        if ($_.Exception.Message -match 'No (matching )?MSFT_NetFirewallRule objects found') { return }
        # A failure is RETURNED as an object, never printed here: a function that prints and returns folds the line into its value
        # (memory ps-function-output-trap; test-outputtrap-units and test-psreturn-units hold the rule).  The caller prints it.
        return [pscustomobject]@{ Error = $_.Exception.Message }
    }
    return $found
}

function Write-BlockWarning {
    foreach ($b in @(Get-ApiBlockRules)) {
        if ($b.PSObject.Properties['Error']) { Write-Output ('api-firewall: could not read the other firewall rules (' + $b.Error + ')'); continue }
        Write-Output ('api-firewall: WARNING - the Windows firewall rule "' + $b.DisplayName + '" (' + $b.Name +
                      ') BLOCKS the API, so other computers cannot connect until it is disabled or removed')
    }
}

# 03 Dec 26 - RELEASE_1.1 445: THE NETWORK TYPES AS ONE CANONICAL LIST, so the uninstaller's note, the reload's -Profiles and the
# read-back compare the same text.  Always in the order Domain,Private,Public; Windows' 'Any' is all three; no rule is 'none'.
$allProfiles = @('Domain', 'Private', 'Public')

function Get-RuleProfileList($rule) {
    if ($null -eq $rule) { return 'none' }
    $p = [string]$rule.Profile
    if ($p -eq 'Any') { return ($allProfiles -join ',') }
    $have = @($allProfiles | Where-Object { $p -match $_ })
    if ($have.Count -eq 0) { return 'none' }
    return ($have -join ',')
}

# -Profiles as given, made canonical: 'Any', or a comma list of Domain, Private and Public (any case, any order).  Returns '' for
# anything else - an empty item, an unknown word - and the caller refuses it.
function ConvertTo-ProfileList([string]$text) {
    $t = $text.Trim()
    if ($t -ieq 'Any') { return ($allProfiles -join ',') }
    $want = @()
    foreach ($w in @($t -split ',')) {
        $m = @($allProfiles | Where-Object { $_ -ieq $w.Trim() })
        if ($m.Count -ne 1) { return '' }
        $want += $m[0]
    }
    return (@($allProfiles | Where-Object { $want -contains $_ }) -join ',')
}

# "Private" / "Domain and Private" / "Domain, Private and Public", for a sentence.
function Format-ProfileNames($names) {
    $n = @($names)
    if ($n.Count -le 1) { return ($n -join '') }
    return ((($n[0..($n.Count - 2)]) -join ', ') + ' and ' + $n[-1])
}

# 03 Dec 26 - RELEASE_1.1 438 (Fable's network audit, 3 Dec): WINDOWS FIREWALL ITSELF CAN BE OFF, or let everything in, or let nothing
# in, per network type - and then SD's rule decides nothing there.  REPORTED, NEVER CHANGED (the profiles are the administrator's) and
# never a refusal.  The EFFECTIVE values, -PolicyStore ActiveStore: the default store answers NotConfigured for a setting nobody set
# (measured on the host 3 Dec 26: Enabled True, DefaultInboundAction and AllowInboundRules NotConfigured; ActiveStore: True, Block,
# True), and a Group Policy setting is only in the active one.  "Does not filter" matters only while the listener is on an address
# other computers can use, so the listener on the port is read too (Get-NetTCPConnection); none listening, or unreadable, still warns,
# because SD may listen on every address when it next starts.  Printed with Write-Output from a function called as a statement and
# never captured (memory ps-function-output-trap); a read failure is said, not skipped.
function Write-FirewallProfiles {
    try {
        $profs = @(Get-NetFirewallProfile -PolicyStore ActiveStore -ErrorAction Stop)
    }
    catch {
        Write-Output ('api-firewall: could not read whether Windows Firewall is on (' + $_.Exception.Message + ')')
        return
    }
    $unfiltered = @()
    $shut       = @()
    foreach ($p in $profs) {
        Write-Output ('  Windows Firewall, {0} networks: Enabled {1}  DefaultInboundAction {2}  AllowInboundRules {3}' -f
                      $p.Name, $p.Enabled, $p.DefaultInboundAction, $p.AllowInboundRules)
        if (([string]$p.Enabled -eq 'False') -or ([string]$p.DefaultInboundAction -eq 'Allow')) { $unfiltered += [string]$p.Name }
        elseif ([string]$p.AllowInboundRules -eq 'False')                                      { $shut       += [string]$p.Name }
    }
    $lis = @(Get-NetTCPConnection -State Listen -LocalPort $Port -ErrorAction SilentlyContinue | ForEach-Object { [string]$_.LocalAddress } |
             Sort-Object -Unique)
    if ($lis.Count -eq 0) { Write-Output ('  API listener: none on port ' + $Port + ' now') }
    else                  { Write-Output ('  API listener: ' + ($lis -join ', ') + ' port ' + $Port) }
    $loopOnly = ($lis.Count -gt 0) -and (@($lis | Where-Object { ($_ -notlike '127.*') -and ($_ -ne '::1') }).Count -eq 0)
    # 03 Dec 26 - RELEASE_1.1 438 (Fable's review, finding 7), as Solo: with NOTHING listening, "does not filter" only when SD's rule is
    # open to any address (the API comes up there at SD's next start); an API that is off or LOCAL is not opened by a firewall that is off.
    $reachable = $(if ($lis.Count -gt 0) { -not $loopOnly } else { Test-RuleAddrOpen (Get-ApiRule) })
    if (($unfiltered.Count -gt 0) -and $reachable) {
        Write-Output ('api-firewall: on ' + (Format-ProfileNames $unfiltered) + ' networks Windows Firewall does not filter, ' +
                      "so other computers can reach the API whatever SD's rule says")
    }
    if ($shut.Count -gt 0) {
        Write-Output ('api-firewall: on ' + (Format-ProfileNames $shut) + ' networks Windows Firewall blocks all incoming connections, ' +
                      "so SD's rule lets nobody in there")
    }
}

function Write-State($rule) {
    if ($null -eq $rule) {
        Write-Output '  rule: not present'
        return
    }
    $filter = $rule | Get-NetFirewallPortFilter
    $addr   = ($rule | Get-NetFirewallAddressFilter).RemoteAddress
    # 03 Dec 26 - RELEASE_1.1 442: and the Profile, on which the verdict depends (437).
    Write-Output ('  rule: {0}  Enabled {1}  Direction {2}  Action {3}  Profile {4}' -f
                  $rule.Name, $rule.Enabled, $rule.Direction, $rule.Action, $rule.Profile)
    Write-Output ('        LocalPort {0}  RemoteAddress {1}' -f
                  $filter.LocalPort, ($addr -join ', '))
}

try {
    # ANSWERED FIRST, AND BEFORE THE ELEVATION GATE BELOW, because it changes
    # nothing and because a caller that gets no answer at all is worse than one
    # that gets "none": the installer's alternative to a measurement is a guess.
    # The file is written before anything is printed, so a caller reading the
    # file rather than the output cannot be told a rule exists by a line that
    # was produced on the way to failing.
    if ($ScopeFile -ne '') {
        $rule = Get-ApiRule
        # A rule that names another port admits nothing on this one, so it is
        # 'none' - the answer the installer's closing box has to give is whether
        # anyone can reach the API, and with a stale rule nobody can.
        if (($null -eq $rule) -or (-not (Test-RulePortOk $rule))) { $verdict = 'none' }
        elseif (Test-RuleAddrOpen $rule)                          { $verdict = 'open' }
        else                                                      { $verdict = 'restricted' }
        [System.IO.File]::WriteAllText($ScopeFile, $verdict, [System.Text.Encoding]::ASCII)
        Write-Output ("api-firewall: current scope is " + $verdict)
        exit 0
    }

    # 03 Dec 26 - RELEASE_1.1 445: THE RULE'S NETWORK TYPES, for the uninstaller's note (sd.iss SaveApiAccessNote), which a reload
    # hands back as -Open -Profiles.  Read-only, before the elevation gate, file first, as -ScopeFile.  No rule is 'none'.
    if ($ProfileFile -ne '') {
        $rule = Get-ApiRule
        $list = Get-RuleProfileList $rule
        [System.IO.File]::WriteAllText($ProfileFile, $list, [System.Text.Encoding]::ASCII)
        Write-Output ("api-firewall: the rule's network types are " + $list + ' (Profile ' + $(if ($rule) { [string]$rule.Profile } else { 'no rule' }) + ')')
        exit 0
    }

    if ($Show) {
        $rule = Get-ApiRule
        Write-State $rule
        # 03 Sep 26 - AND SAY WHAT IT MEANS, matching ssh-firewall.ps1 -Show.
        # PRE_RELEASE_FIXES 148: "remote.api" with no keyword runs this, and
        # until now an administrator asking who may reach the API got a rule
        # dump and no plain answer.  THREE STATES, because our rule can be
        # ABSENT where ssh's - created by the OpenSSH capability - cannot: a
        # machine that kept its database through a reinstall (147) has a
        # listener and no rule, and "state is OFF at the firewall" is the whole
        # point of saying this.  Test-RuleOpen is the SAME test -ScopeFile and
        # the write-back verdict use, so the three cannot disagree.
        if ($null -eq $rule) {
            Write-Output 'api-firewall: state is OFF at the firewall - no rule, so only this computer may reach the API'
        } elseif (-not (Test-RulePortOk $rule)) {
            Write-Output ('api-firewall: state is OFF at the firewall - the rule is for port ' +
                          (Get-RulePort $rule) + ' and the API is on port ' + $Port +
                          ', so only this computer may reach the API')
        } elseif (Test-RuleOpen $rule) {
            # 21 Nov 26 - RELEASE_1.1 381: ON and LOCAL say "at the firewall" as OFF does; REMOTE.API OFF printed sd.conf's
            # "state : OFF" over this "state is LOCAL", and two states read as a contradiction.
            Write-Output 'api-firewall: state is ON at the firewall - other computers may reach the API, on every type of network'
            Write-BlockWarning   # 19 Nov 26 - RELEASE_1.1 317: unless a Block rule says otherwise, and then it is named
        } elseif (Test-RuleSomeAddrs $rule) {
            # 03 Dec 26 - RELEASE_1.1 447: narrowed by address, as Linux's "ON for some addresses only".
            Write-Output ('api-firewall: state is ON for some addresses only at the firewall - other computers at ' +
                          (@(($rule | Get-NetFirewallAddressFilter).RemoteAddress) -join ',') +
                          ' may reach the API; remote.api on opens it to every address, on every type of network')
            Write-BlockWarning   # 03 Dec 26 - RELEASE_1.1 442 (docs review): named here too
        } elseif (Test-RuleAddrOpen $rule) {
            # 03 Dec 26 - RELEASE_1.1 437: any address, but not every network type.
            Write-Output ('api-firewall: state is OFF on some networks at the firewall - other computers may reach the API only while ' +
                          'Windows calls the network ' + [string]$rule.Profile + '; remote.api on opens it on every type of network')
            Write-BlockWarning   # 03 Dec 26 - RELEASE_1.1 442 (docs review): named here too
        } else {
            Write-Output 'api-firewall: state is LOCAL at the firewall - only this computer may reach the API'
        }
        Write-FirewallProfiles   # 03 Dec 26 - RELEASE_1.1 438
        exit 0
    }

    $modes = @($Open, $Restrict, $Remove, $Retarget) | Where-Object { $_ }
    if ($modes.Count -ne 1) {
        Write-Output 'api-firewall: give exactly one of -Open, -Restrict, -Remove, -Retarget or -Show'
        exit 1
    }

    # 03 Dec 26 - RELEASE_1.1 445: -Profiles only with -Open, and only the three words or Any.  Refused (exit 2) before anything
    # changes; the echo says what was given and what it was read as.
    $wantList = $allProfiles -join ','
    if ($Profiles -ne '') {
        if (-not $Open) {
            Write-Output ('api-firewall: -Profiles goes with -Open only (given "' + $Profiles + '")')
            exit 2
        }
        $wantList = ConvertTo-ProfileList $Profiles
        if ($wantList -eq '') {
            Write-Output ('api-firewall: -Profiles "' + $Profiles + '" refused - give Any, or a comma list of Domain, Private and Public')
            exit 2
        }
        Write-Output ('api-firewall: -Profiles "' + $Profiles + '" read as ' + $wantList)
    }
    if ($KeepAddresses -and -not $Open) {
        Write-Output 'api-firewall: -KeepAddresses goes with -Open only'
        exit 2
    }
    $narrow = [bool]$Open -and ($wantList -ne ($allProfiles -join ','))
    $wantProfile = $wantList -replace ',', ', '

    # Elevation is checked only for the modes that change something, so -Show
    # stays usable from an ordinary window - which is where somebody asking
    # "can anyone reach my API port?" actually is.
    $pr = New-Object Security.Principal.WindowsPrincipal(
              [Security.Principal.WindowsIdentity]::GetCurrent())
    if (-not $pr.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        Write-Output 'api-firewall: this needs an ELEVATED PowerShell - a firewall rule is machine-wide.'
        exit 2
    }

    if ($Remove) {
        $rule = Get-ApiRule
        if ($null -eq $rule) {
            Write-Output 'api-firewall: no rule to remove'
            exit 0
        }
        Remove-NetFirewallRule -Name $ruleName
        Write-Output "api-firewall: removed $ruleName"
        exit 0
    }

    # 01 Oct 26 - -Retarget MOVES THE PORT AND NOTHING ELSE, and that is the
    # whole reason it is not -Open or -Restrict.  An upgrade must not choose a
    # scope (the installer never showed the box, so any scope it chose would be
    # a guess in one direction or the other), but it cannot leave the rule on
    # 4243 either: the listener moves to 4247 by itself, and a rule for the old
    # port would shut a site out of an API it had deliberately opened.  Same
    # sources, same service, new number.  No rule is not an error - a site that
    # never provided the API has nothing to move.
    #
    # THE SCOPE IS READ BEFORE AND AFTER AND THE CALL FAILS IF IT MOVED, for the
    # reason the read-back at the bottom of this file exists: a cmdlet that
    # reports success has not shown the rule says what was asked.
    if ($Retarget) {
        $rule = Get-ApiRule
        if ($null -eq $rule) {
            Write-Output 'api-firewall: no rule, so there is no port to move'
            exit 0
        }
        $before      = Get-RulePort $rule
        $scopeBefore = (@(($rule | Get-NetFirewallAddressFilter).RemoteAddress) | Sort-Object) -join ','
        Write-Output "api-firewall: before - rule is for port $before, RemoteAddress $scopeBefore"
        if ($before -eq [string]$Port) {
            Write-Output "api-firewall: already port $Port - nothing to change"
            exit 0
        }
        # ONLY THE OLD PORT MOVES.  A rule on any other port is not one an
        # earlier build of this product made: it is an administrator's own
        # (the old -Port parameter allowed one).  -Show still says it admits
        # nothing on this port.  (Solo shared this rule name until 1 Oct 26 and
        # now has its own, SD-Solo-API-In-TCP; a rule an older Solo left here is
        # moved to 4247 by this script when it finds it on 4243, and Solo's
        # script adopts it instead only when this product is not installed.)
        if ($before -ne '4243') {
            Write-Output "api-firewall: the rule is for port $before, not the old port 4243 - leaving it alone"
            exit 0
        }
        Set-NetFirewallRule -Name $ruleName -LocalPort $Port -Protocol TCP
        $applied    = Get-ApiRule
        $after      = Get-RulePort $applied
        $scopeAfter = (@(($applied | Get-NetFirewallAddressFilter).RemoteAddress) | Sort-Object) -join ','
        Write-Output "api-firewall: after  - rule is for port $after, RemoteAddress $scopeAfter"
        if ($after -ne [string]$Port -or $scopeAfter -ne $scopeBefore) {
            Write-Output "api-firewall: FAILED - asked to move the rule to port $Port and leave who may reach it alone"
            Write-State $applied
            exit 1
        }
        Write-Output "api-firewall: moved $ruleName from port $before to port $Port; who may reach it is unchanged"
        exit 0
    }

    # ***NO '::1'.  WINDOWS REFUSES ANY IPv6 LOOPBACK LITERAL IN -RemoteAddress***
    # - "An unspecified, multicast, broadcast, or loopback IPv6 address was
    # specified" - and the rule is then LEFT AT RemoteAddress=Any, which is the
    # exact exposure this script exists to prevent.
    #
    # ssh-firewall.ps1 HIT THIS FIRST AND FIXED IT; THIS FILE DID NOT GET THE
    # FIX, and it stayed broken until "remote.api local" ran it in front of the
    # owner on 30 Aug 2026.  Its sibling's comment describes this defect word
    # for word.  Third time in one week that a rule was applied in one file and
    # not the other - see CRED_SET and MODIFYA on close-before-write.
    #
    # LOOPBACK IS NOT FILTERED BY WINDOWS FIREWALL AT ALL, so 127.0.0.1 alone
    # loses nothing: an IPv6 loopback connection is not matched against this
    # rule in the first place.  What the scope governs is off-box traffic.
    $remote = if ($Open) { 'Any' } else { '127.0.0.1' }

    # IDEMPOTENT, because the installer runs it on every install including a
    # reinstall over the top.  An existing rule is UPDATED rather than removed
    # and remade: remaking it would lose any grouping or profile scoping an
    # administrator had applied by hand, and would leave a window with no rule.
    #
    # 03 Dec 26 - RELEASE_1.1 445: -Open -Profiles narrower than every type (the reload putting back an administrator's narrowing)
    # takes the two $narrow arms; everything else is unchanged, and open with no -Profiles is still every type (437).
    $rule = Get-ApiRule
    # 03 Dec 26 - RELEASE_1.1 447: the put-back of a kept rule keeps an administrator's address narrowing (Linux "ufw: narrowed").
    $keptAddrs = @()
    if ($KeepAddresses -and ($null -ne $rule) -and (Test-RuleSomeAddrs $rule)) {
        $keptAddrs = @(($rule | Get-NetFirewallAddressFilter).RemoteAddress)
        $remote = $keptAddrs
        Write-Output ('api-firewall: -KeepAddresses: the rule is narrowed to ' + ($keptAddrs -join ',') +
                      ' and keeps those addresses (no rule for every address is put back)')
    } elseif ($KeepAddresses) {
        Write-Output 'api-firewall: -KeepAddresses: the rule is not narrowed by address, so open is every address, as -Open'
    }
    if (($null -eq $rule) -and $narrow) {
        $null = New-NetFirewallRule -Name $ruleName -DisplayName $displayName `
                    -Description ('Inbound TCP for the SD API listener.  ' +
                                  'Whether anything is listening is set by APIPORT in sd.conf.') `
                    -Direction Inbound -Protocol TCP -LocalPort $Port `
                    -Action Allow -Enabled True -RemoteAddress $remote -Profile $wantProfile
        Write-Output "api-firewall: created $ruleName for port $Port, network types $wantList"
    }
    elseif ($null -eq $rule) {
        $null = New-NetFirewallRule -Name $ruleName -DisplayName $displayName `
                    -Description ('Inbound TCP for the SD API listener.  ' +
                                  'Whether anything is listening is set by APIPORT in sd.conf.') `
                    -Direction Inbound -Protocol TCP -LocalPort $Port `
                    -Action Allow -Enabled True -RemoteAddress $remote -Profile Any
        Write-Output "api-firewall: created $ruleName for port $Port"
    }
    elseif ($narrow) {
        Set-NetFirewallRule -Name $ruleName -LocalPort $Port -Protocol TCP `
                            -Enabled True -RemoteAddress $remote -Profile $wantProfile
        Write-Output "api-firewall: updated $ruleName for port $Port, network types $wantList"
    }
    elseif ($Open) {
        # 03 Dec 26 - RELEASE_1.1 437: open is every type of network too, so a rule scoped to fewer profiles is widened.
        Set-NetFirewallRule -Name $ruleName -LocalPort $Port -Protocol TCP `
                            -Enabled True -RemoteAddress $remote -Profile Any
        Write-Output "api-firewall: updated $ruleName for port $Port, every type of network"
    }
    else {
        Set-NetFirewallRule -Name $ruleName -LocalPort $Port -Protocol TCP `
                            -Enabled True -RemoteAddress $remote
        Write-Output "api-firewall: updated $ruleName for port $Port"
    }

    # ***THE VERDICT IS GATED ON A READ-BACK, NOT ON HAVING MADE THE CALL.***
    # PRE_RELEASE_FIXES 81.  On 30 Aug 2026 this script printed
    #
    #   Set-NetFirewallRule : An unspecified, multicast, broadcast, or loopback
    #   IPv6 address was specified.
    #   api-firewall: updated SD-API-In-TCP for port 4243   (its port then)
    #   api-firewall: the SD API is reachable FROM THIS MACHINE ONLY
    #     rule: ... RemoteAddress Any
    #
    # - a failure, then two claims of success, then its own evidence
    # contradicting them, then exit 0.  "remote.api local" duly reported "The
    # SD API is now LOCAL" while the port was open to the network.
    #
    # THE THROW/CATCH BELOW WAS SUPPOSED TO PREVENT THAT AND DID NOT.  The CIM
    # error came back NON-TERMINATING despite ErrorActionPreference = 'Stop',
    # so execution simply carried on.  Relying on a cmdlet to throw is
    # therefore not enough, and ssh-firewall.ps1 relies on exactly the same
    # thing - it is given the same gate in the same commit.
    #
    # SO THE RULE IS RE-READ AND COMPARED WITH WHAT WAS ASKED FOR.  This is
    # CLAUDE.md's instrument rule applied to a firewall: a step that did
    # nothing must fail rather than pass, and the state it compared has to be
    # the state on the machine rather than the state it intended to set.
    #
    # 03 Dec 26 - RELEASE_1.1 445: the network types are read back too.  Open every type: Test-RuleOpen, as before.  Open narrowed:
    # any address AND exactly the types asked.  Restrict: not open to any address on any type (stricter than "not Test-RuleOpen",
    # which a rule left at Any on fewer types would have passed).
    $applied = Get-ApiRule
    $addrs   = @($applied | Get-NetFirewallAddressFilter).RemoteAddress
    $gotList = Get-RuleProfileList $applied
    if (-not $Open)  { $ok = -not (Test-RuleAddrOpen $applied) }
    elseif ($keptAddrs.Count -gt 0) {
        # 447: exactly the kept addresses, and the types asked (every type unless -Profiles narrowed them)
        $ok = (Test-RuleSomeAddrs $applied) -and ((@($addrs | Sort-Object) -join ',') -eq (@($keptAddrs | Sort-Object) -join ',')) -and ($gotList -eq $wantList)
    }
    elseif ($narrow) { $ok = (Test-RuleAddrOpen $applied) -and ($gotList -eq $wantList) }
    else             { $ok = Test-RuleOpen $applied }

    if (-not $ok) {
        Write-Output ('api-firewall: FAILED - the rule was NOT changed.  Asked for ' +
                      $(if ($keptAddrs.Count -gt 0) { ($keptAddrs -join ',') + ' on ' + $wantList } elseif ($Open) { 'Any on ' + $wantList } else { $remote }) +
                      ', the rule still reads ' + ($addrs -join ',') + ' on ' + $gotList)
        Write-State $applied
        exit 1
    }

    if ($keptAddrs.Count -gt 0) {
        Write-Output ('api-firewall: other computers at ' + ($keptAddrs -join ',') + " MAY reach the SD API on port $Port" +
                      $(if ($narrow) { ' while Windows calls the network ' + ((Format-ProfileNames ($wantList -split ',')) -replace ' and ', ' or ') } else { '' }))
        Write-BlockWarning
    } elseif ($narrow) {
        $which = (Format-ProfileNames ($wantList -split ',')) -replace ' and ', ' or '
        Write-Output ("api-firewall: other computers MAY reach the SD API on port $Port while Windows calls the network " + $which)
        Write-BlockWarning
    } elseif ($Open) {
        Write-Output "api-firewall: other computers MAY reach the SD API on port $Port"
        Write-BlockWarning   # 19 Nov 26 - RELEASE_1.1 317: reported, never removed (owner: "warn only")
    } else {
        Write-Output "api-firewall: the SD API is reachable FROM THIS MACHINE ONLY"
    }
    Write-FirewallProfiles   # 03 Dec 26 - RELEASE_1.1 438: reported after -Open and -Restrict, never changed

    Write-State $applied
    exit 0
}
catch {
    Write-Output ('api-firewall: FAILED - ' + $_.Exception.Message)
    Write-Output $_.ScriptStackTrace
    exit 1
}
