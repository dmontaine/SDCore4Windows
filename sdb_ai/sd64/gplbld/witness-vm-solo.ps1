# witness-vm-solo.ps1 - SD Core Solo's firewall doors, a kept reinstall and "start clean", on a test clone (RELEASE_1.1 437, 438,
# 447, 432: the Solo halves Core's clone rounds left owed).
#
#   powershell -ExecutionPolicy Bypass -File C:\sdw\src\sdb_ai\sd64\gplbld\witness-vm-solo.ps1 -Only <section[,section]>
#
# Run by clone-witness.ps1 RunStep -Step witness-vm-solo -Sections ..., as tester, ELEVATED and INTERACTIVE, on a clone where
# clone-witness InstallSolo installed Solo for tester from the tree here (RunStep refuses any other tree, which is this script's
# freshness check: Core's assert-current compares SD Core's install and does not apply).  The install was answered by Solo's own
# control file with api=open and ssh=open, elevated (Solo's installer accepts an elevated administrator, SOLO 88).
#   fwrestrict  437 control: every network Public, both of Solo's rules -Restrict; -Show both.  The HOST then connects to 4249 and
#               4251 and must NOT get in (the driver's probe; this script cannot reach from another computer).
#   fwopen      437: both rules -Open; -Show both say ON on every type of network; the rule's Profile is Any and its address any.
#               The host's connects must then get in (the driver's probe).
#   fw438       438: Public networks with Windows Firewall off, then with every inbound connection blocked: -Show of both scripts
#               says "does not filter" / "blocks all incoming connections" (and neither line while Public filters normally).
#               The profile is restored to what it was, and printed.
#   keepaddr    447: both rules narrowed to 10.10.10.0/24 (as an administrator would), uninstall with Keep (silent = Keep), reinstall
#               with reload-data=yes: both rules still hold exactly 10.10.10.0/24 and -Show says "ON for some addresses only".
#   newkey      432: the ssh host key before, uninstall with Keep (the key stays), reinstall with reload-data=no ("start clean"):
#               the key file and the key sshd serves on 4251 (ssh-keyscan) are new; Setup ran the machine step with -NewHostKey.
#   block442    442: an enabled inbound Block rule for TCP 4251 (made here, removed after): solo-ssh-firewall -Open and -Show name
#               it and it is still there after; api-firewall -Show and solo-ssh-firewall -Show print the rule's Profile.  Control:
#               -Open names no Block rule before it is made.
#   nets448     448: the API rule narrowed to Private, the ssh rule to Domain and Private (as an administrator would, in Windows
#               Firewall): solo-doors -Show says "api networks: Private" / "ssh networks: Domain or Private", and REMOTE.API /
#               REMOTE.SSH in an ADMIN-unlocked SD session say 12732 for each.  Control: the same session before the narrowing says 15968
#               ("open: other computers can connect").  Both rules are put back to every network type.  The session is
#               sd-solo.exe with the account password on its stdin first (as verify-carry-run.py), read from
#               C:\SD-witness\fixtures.json "soloaccount" (clone-witness SeedSolo); never printed.
#   keepprof    445 and SOLO 93: the same narrowing, uninstall with Keep through /SILENT /LOG (the progress window shown): its log
#               says the window was brought to the front and "solo-machine Remove (exit 0)", doors.saved notes api.profiles=Private
#               and ssh.profiles=Domain,Private; reinstall with reload-data=yes: Setup passes -ApiProfiles Private -SshProfiles
#               Domain,Private, and both rules hold exactly those network types after it.
#   lock455     455 (Solo): the bulk page's undo file made by the page's own sentence (create.file &bulk.undo&), then a scratch
#               program bp zl455 opens it and calls $tk_lockundo, the subroutine tool_bulk calls (1198).  The ACL of the file and
#               its .dic is printed BEFORE and AFTER: after it, each grants exactly SYSTEM and the Solo user, is owned by the user,
#               and does not inherit; before it Administrators could read it (control).  zl455 prints "ZL455 OK 1".
#   import428   428 (Solo): sdimport (C:\sdw\am, put there by the round's driver from AccountMigration) copied into sduser's bp,
#               compiled, and run after ADMIN on a dump written here (sdexport's JSON Lines: a hashed file with one dictionary item
#               and two records, a directory file with one program, one VOC sentence).  check changes nothing; the import says
#               "4 written ... 0 could not be written", "VOC items: 1 written" and names its report, which is in the account; the
#               imported program compiles with basic and runs; COUNT reads both records; the VOC sentence runs.
# keepaddr, newkey and keepprof each uninstall and reinstall: run each from a fresh snapshot of the Solo install.
# The reinstall's passwords (newkey) are made here, written to two files Setup reads, and both files are deleted right after;
# they are never printed.  Output as every witness-vm script: commands, raw output, before/after, verdicts, a summary and CSV in
# C:\SD-witness\logs.  Exit 0 passed, 1 FAIL or FINDING, 2 could not run or nothing measured.
#
# START-HISTORY:
# 04 Dec 26  New (RELEASE_1.1 462, "Then Solo"), for clone round H.  Not run.
# 04 Dec 26  Round H's two instrument faults: Wait-Uninstall waits for the kept state itself (the process names never matched
#            Inno's .tmp copy, so Keep was judged before it ran); the host keys are printed whole (the first 24 characters of
#            every ed25519 key are the same).  Fable's review: the kept state includes the catalog gone (a failed Keep still
#            writes the stamp); newkey also requires nothing served on 4251 and only the key pair left after Keep.
# 05 Dec 26  block442, nets448, keepprof (RELEASE_1.1 442, 448, 445, SOLO 93); Wait-Uninstall -Log (/SILENT /LOG).  Opus review:
#            the session ADMIN-unlocked, output to a file, both passwords masked case-blind; the 442 control needs -Open's success
#            line; the 445 reload judged on the firewall scripts' own lines; SOLO 93's window line must sit inside the Remove step.
# 05 Dec 26  lock455 and import428 (RELEASE_1.1 455's and 428's Solo halves), for the Solo round M.
# END-HISTORY

param([string[]]$Only = @(), [switch]$List)

$ErrorActionPreference = 'Continue'
. (Join-Path $PSScriptRoot 'witness-vm-lib.ps1')

$known = @('fwrestrict', 'fwopen', 'fw438', 'keepaddr', 'newkey', 'block442', 'nets448', 'keepprof', 'lock455', 'import428')
if ($List) { Write-Host ('sections: ' + ($known -join ',')); exit 0 }
$sections = Resolve-WitSections $Only $known
if ($null -eq $sections) { exit 2 }
Start-Wit 'witness-vm-solo' $sections
if (-not (Test-WitElevated)) { Write-Wit 'CANNOT RUN: not elevated.'; exit 2 }

$root = Join-Path $env:USERPROFILE 'SDCoreSolo'
$exe = Join-Path $root 'usr\bin\sd-solo.exe'
$apiFw = Join-Path $root 'api-firewall.ps1'
$sshFw = Join-Path $root 'solo-ssh-firewall.ps1'
$unins = Join-Path $root 'unins000.exe'
$keyPub = Join-Path $env:ProgramData 'SDCoreSolo\ssh\ssh_host_ed25519_key.pub'
$apiRule = 'SD-Solo-API-In-TCP'
$sshRule = 'SD-Solo-SSH-In-TCP'
$narrow = '10.10.10.0/24'
# Fable 4 Dec 26: Windows reads the rule back as 10.10.10.0/255.255.255.0 (measured in Core's Tier 1 run), so both forms are accepted
$narrowRe = '10\.10\.10\.0/(24|255\.255\.255\.0)'
$setupBad = @('given, refused', 'NOT INSTALLED', 'steps not completed', '\(exit [1-9]', 'IGNORED')
$setup = @(Get-ChildItem -LiteralPath 'C:\sdw' -Filter 'sd-solo-setup*.exe' -File -ErrorAction SilentlyContinue)
Write-Wit ('  Solo tree ' + $root + '   sd-solo.exe ' + $(if (Test-Path -LiteralPath $exe) { (Get-Item -LiteralPath $exe).LastWriteTime.ToString('s') } else { 'ABSENT' }))
Write-Wit ('  installer on the clone: ' + (($setup | ForEach-Object { $_.FullName + ' ' + $_.LastWriteTime.ToString('s') }) -join '; '))
foreach ($f in @($exe, $apiFw, $sshFw, $unins)) { if (-not (Test-Path -LiteralPath $f)) { Write-Wit ('CANNOT RUN: no ' + $f + ' (is Solo installed for ' + $env:USERNAME + '?)'); exit 2 } }
if ($setup.Count -ne 1) { Write-Wit ('CANNOT RUN: wanted one sd-solo-setup*.exe in C:\sdw, found ' + $setup.Count); exit 2 }

function Invoke-Fw([string]$Script, [string[]]$A) {
    Write-Wit ('  > powershell -NoProfile -ExecutionPolicy Bypass -File ' + $Script + ' ' + ($A -join ' '))
    $o = @(& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $Script @A 2>&1 | ForEach-Object { [string]$_ })
    $code = $LASTEXITCODE
    Write-WitRaw ((Split-Path -Leaf $Script) + ' ' + ($A -join ' ') + ' (exit ' + $code + ')') ($o -join "`n")
    return [pscustomobject]@{ Code = $code; Text = ($o -join "`n") }
}
function Get-RuleState([string]$Name) {
    $r = Get-NetFirewallRule -Name $Name -ErrorAction SilentlyContinue
    if ($null -eq $r) { return 'ABSENT' }
    $a = @(($r | Get-NetFirewallAddressFilter).RemoteAddress) -join ','
    $p = @(($r | Get-NetFirewallPortFilter).LocalPort) -join ','
    return ('enabled=' + $r.Enabled + ' action=' + $r.Action + ' profile=' + $r.Profile + ' port=' + $p + ' remote=' + $a)
}
function Show-Rules([string]$When) {
    foreach ($n in @($apiRule, $sshRule)) { Write-Wit ('  ' + $When + ': ' + $n + ' ' + (Get-RuleState $n)) }
    $l = @(Get-NetTCPConnection -State Listen -ErrorAction SilentlyContinue | Where-Object { $_.LocalPort -in 4249, 4251 } |
           ForEach-Object { $_.LocalAddress + ':' + $_.LocalPort })
    Write-Wit ('  ' + $When + ': listeners on 4249/4251: ' + $(if ($l.Count) { ($l | Sort-Object -Unique) -join ', ' } else { 'none' }))
}
function Show-Profiles([string]$When) {
    foreach ($p in @(Get-NetFirewallProfile -PolicyStore ActiveStore)) {
        Write-Wit ('  ' + $When + ': profile ' + $p.Name + ' Enabled=' + $p.Enabled + ' DefaultInboundAction=' + $p.DefaultInboundAction + ' AllowInboundRules=' + $p.AllowInboundRules)
    }
}
function Wait-Uninstall([string]$Log = '') {
    # As Solo's cycle.ps1 step 5: Inno's uninstaller copies itself and returns, so the wait is on unins000.exe going, then its copy.
    # 05 Dec 26 - SOLO 93: given -Log, /SILENT (the progress window shown, so SetupWindowToFront has a window; still Keep, as
    # UninstallSilent is true) and /LOG="<Log>", which keepprof reads for the uninstall side's lines.
    $uArgs = @('/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART')
    if ($Log -ne '') { $uArgs = @('/SILENT', '/SUPPRESSMSGBOXES', '/NORESTART', ('/LOG="' + $Log + '"')) }
    Write-Wit ('  > ' + $unins + ' ' + ($uArgs -join ' ') + '  (silent = Keep, sd-solo.iss AskDataChoice; up to 4 minutes)')
    & $unins @uArgs | Out-Null
    $deadline = (Get-Date).AddSeconds(180)
    $present = { try { [bool](Test-Path -LiteralPath $unins -ErrorAction Stop) } catch { $true } }
    while ((& $present) -and (Get-Date) -lt $deadline) { Start-Sleep -Milliseconds 500 }
    # Round H (4 Dec 26): the process wait below saw nothing while the uninstaller's copy was still doing the Keep - the check ran
    # with sdsys\gcat still there and no stamp, and Setup 30 s later found the kept data (KeptWasFound).  The copy runs as
    # %TEMP%\_iu*.tmp (Fable, from Inno 6; not measured here), which the old names never matched; the names are widened and printed,
    # and the wait is on the OUTCOME the checks read:
    # the stamp written last by KeepDataOnly and the catalog gone (sd-solo.iss KeptWasFound's own test), up to 120 s.
    $procs = { @(Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.ProcessName -like '_unins*' -or $_.ProcessName -like 'unins*' -or $_.ProcessName -like '_iu*' }) }
    $deadline = (Get-Date).AddSeconds(60)
    while ((& $procs).Count -and (Get-Date) -lt $deadline) { Start-Sleep -Milliseconds 500 }
    $kept = { (Test-Path -LiteralPath (Join-Path $root '.sdcore-kept')) -and -not (Test-Path -LiteralPath (Join-Path $root 'sdsys\gcat')) }
    $sw = [Diagnostics.Stopwatch]::StartNew()
    while (-not (& $kept) -and $sw.Elapsed.TotalSeconds -lt 120) { Start-Sleep -Milliseconds 500 }
    # Fable: the copy may still be exiting once the stamp is written; Setup must not start under it
    $deadline = (Get-Date).AddSeconds(30)
    while ((& $procs).Count -and (Get-Date) -lt $deadline) { Start-Sleep -Milliseconds 500 }
    $gone = -not (& $present)
    Write-Wit ('  uninstaller: unins000.exe gone ' + $gone + '; uninstaller processes left ' + (& $procs).Count + ' (' + (((& $procs) | ForEach-Object { $_.ProcessName }) -join ', ') + ')' +
               '; waited ' + [int]$sw.Elapsed.TotalSeconds + ' s more for the kept state (stamp there, catalog gone): ' + $(if (& $kept) { 'reached' } else { 'NOT reached in 120 s' }))
    Write-Wit ('  after the uninstall: sd-solo.exe there ' + (Test-Path -LiteralPath $exe) + '; .sdcore-kept there ' + (Test-Path -LiteralPath (Join-Path $root '.sdcore-kept')) +
               '; sdsys\gcat there ' + (Test-Path -LiteralPath (Join-Path $root 'sdsys\gcat')))
    # Fable: KeepDataOnly writes the stamp even when its removal failed, so the catalog being gone is part of the answer
    return ($gone -and (& $kept))
}
function New-SoloPassword {
    $al = 'abcdefghijkmnpqrstuvwxyz'; $au = 'ABCDEFGHJKLMNPQRSTUVWXYZ'; $dg = '23456789'
    $all = $al + $au + $dg
    $rng = [Security.Cryptography.RandomNumberGenerator]::Create()
    $b = New-Object byte[] 16; $rng.GetBytes($b)
    $s = ($b | ForEach-Object { $all[$_ % $all.Length] }) -join ''
    return ($s.Substring(0, 6) + $al[$b[6] % $al.Length] + $au[$b[7] % $au.Length] + $dg[$b[8] % $dg.Length] + '-' + $s.Substring(6, 5))
}
function Invoke-Reinstall([string[]]$ConfLines, [string]$AccountPw, [string]$Tag) {
    # Setup reads sd-solo-setup.conf beside itself (C:\sdw) and, given, /ACCOUNTPASSWORDFILE; both are deleted after it returns.
    $conf = 'C:\sdw\sd-solo-setup.conf'; $acct = 'C:\sdw\acct-' + $Tag + '.txt'; $log = 'C:\sdw\setup-' + $Tag + '.log'
    [IO.File]::WriteAllText($conf, ((@('[install]') + $ConfLines) -join "`r`n") + "`r`n", [Text.Encoding]::ASCII)
    $shown = @($ConfLines | ForEach-Object { if ($_ -like 'admin-password=*') { 'admin-password=(generated, not shown)' } else { $_ } })
    Write-Wit ('  control file ' + $conf + ': [install] ' + ($shown -join '; '))
    $arg = '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /LOG="' + $log + '"'
    if ($AccountPw -ne '') { [IO.File]::WriteAllText($acct, $AccountPw + "`r`n", [Text.Encoding]::ASCII); $arg += ' /ACCOUNTPASSWORDFILE="' + $acct + '"' }
    Write-Wit ('  > ' + $setup[0].FullName + ' ' + $arg + '  (a few minutes)')
    $p = Start-Process -FilePath $setup[0].FullName -ArgumentList $arg -Wait -PassThru
    Remove-Item -LiteralPath $conf, $acct -Force -ErrorAction SilentlyContinue
    Write-Wit ('  setup exit ' + $p.ExitCode + '; answer files gone ' + (-not (Test-Path -LiteralPath $conf) -and -not (Test-Path -LiteralPath $acct)))
    # Setup's own lines only (Fable 4 Dec 26): the step reports AppendSummary copies into the log carry "0 refused", "must be
    # refused" and "asked for: open" on a good install, so a disqualifier must never read them.
    $lines = @(Select-String -LiteralPath $log -Pattern 'SD Core Solo: (control file|command line account|/ACCOUNTPASSWORDFILE|saved data|runas |NOT INSTALLED|steps not completed|solo-setup \(exit|solo-machine \S+ \(exit)' -ErrorAction SilentlyContinue | ForEach-Object { $_.Line })
    Write-WitRaw ('setup log ' + $log + ' (selected lines)') ($lines -join "`n")
    return [pscustomobject]@{ Code = $p.ExitCode; Log = ($lines -join "`n") }
}

if ($sections -contains 'fwrestrict') {
    Write-Wit ''
    Write-Wit '=== fwrestrict: 437 control - every network Public, both rules restricted'
    Write-Wit ('CLONE IPV4: ' + ((@(Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object { $_.IPAddress -notlike '127.*' } | ForEach-Object { $_.IPAddress })) -join ','))
    Write-Wit ('  network before: ' + ((Get-NetConnectionProfile | ForEach-Object { $_.InterfaceAlias + '=' + $_.NetworkCategory }) -join ', '))
    Get-NetConnectionProfile | ForEach-Object { Set-NetConnectionProfile -InterfaceIndex $_.InterfaceIndex -NetworkCategory Public }
    $cats = @(Get-NetConnectionProfile | ForEach-Object { [string]$_.NetworkCategory })
    Write-Wit ('  network now: ' + ($cats -join ', '))
    Set-WitCompare '437' 'fwrestrict: every network is Public' 'Public' $(if ($cats.Count -and -not @($cats | Where-Object { $_ -ne 'Public' }).Count) { 'Public' } else { $cats -join ',' })
    Show-Rules 'before'
    $a = Invoke-Fw $apiFw @('-Restrict'); $s = Invoke-Fw $sshFw @('-Restrict')
    Show-Rules 'after -Restrict'
    $a = Invoke-Fw $apiFw @('-Show'); $s = Invoke-Fw $sshFw @('-Show')
    Set-WitVerdict '437' 'fwrestrict: api-firewall -Show says LOCAL' $a.Text 'api-firewall: state is LOCAL at the firewall' @('state is ON', 'state is OFF')
    Set-WitVerdict '437' 'fwrestrict: solo-ssh-firewall -Show says LOCAL' $s.Text 'solo-ssh-firewall: state is LOCAL' @('state is ON', 'state is OFF')
    Write-Wit 'FWRESTRICT DONE'
}

if ($sections -contains 'fwopen') {
    Write-Wit ''
    Write-Wit '=== fwopen: 437 - both rules opened'
    Show-Rules 'before'
    $a = Invoke-Fw $apiFw @('-Open'); $s = Invoke-Fw $sshFw @('-Open')
    Show-Rules 'after -Open'
    Set-WitCompare '437' 'fwopen: the API rule is every address and every network type' 'profile=Any remote=Any' ((Get-RuleState $apiRule) -replace '^.*(profile=\S+) port=\S+ (remote=\S+)$', '$1 $2')
    Set-WitCompare '437' 'fwopen: the ssh rule is every address and every network type' 'profile=Any remote=Any' ((Get-RuleState $sshRule) -replace '^.*(profile=\S+) port=\S+ (remote=\S+)$', '$1 $2')
    $a = Invoke-Fw $apiFw @('-Show'); $s = Invoke-Fw $sshFw @('-Show')
    Set-WitVerdict '437' 'fwopen: api-firewall -Show says ON on every type of network' $a.Text 'state is ON at the firewall - other computers may reach the API, on every type of network' @('state is LOCAL', 'state is OFF', 'some addresses only')
    Set-WitVerdict '437' 'fwopen: solo-ssh-firewall -Show says ON on every type of network' $s.Text 'state is ON - other computers may reach ssh port 4251, on every type of network' @('state is LOCAL', 'state is OFF', 'some addresses only')
    Write-Wit 'FWOPEN DONE'
}

if ($sections -contains 'fw438') {
    Write-Wit ''
    Write-Wit '=== fw438: 438 - what Windows Firewall itself does on Public networks'
    $pub = Get-NetFirewallProfile -Name Public -PolicyStore ActiveStore
    $was = @{ Enabled = $pub.Enabled; AllowInboundRules = $pub.AllowInboundRules }
    Show-Profiles 'before'
    $a = Invoke-Fw $apiFw @('-Show'); $s = Invoke-Fw $sshFw @('-Show')
    $ctl = ($a.Text + "`n" + $s.Text)
    Add-WitResult '438' 'fw438 control: neither line while Public filters normally' $(if ($ctl -match 'does not filter|blocks all incoming') { 'FAIL' } else { 'PASS' }) ('Public before: ' + (Get-NetFirewallProfile -Name Public -PolicyStore ActiveStore | ForEach-Object { 'Enabled=' + $_.Enabled + ' AllowInboundRules=' + $_.AllowInboundRules }))
    try {
        Set-NetFirewallProfile -Name Public -Enabled False
        Show-Profiles 'Public off'
        $a = Invoke-Fw $apiFw @('-Show'); $s = Invoke-Fw $sshFw @('-Show')
        Set-WitVerdict '438' 'fw438: api-firewall names Public as not filtered' $a.Text 'api-firewall: on .*Public.* networks Windows Firewall does not filter' @('blocks all incoming')
        Set-WitVerdict '438' 'fw438: solo-ssh-firewall names Public as not filtered' $s.Text 'solo-ssh-firewall: on .*Public.* networks Windows Firewall does not filter' @('blocks all incoming')
        Set-NetFirewallProfile -Name Public -Enabled True -AllowInboundRules False
        Show-Profiles 'Public blocks all'
        $a = Invoke-Fw $apiFw @('-Show'); $s = Invoke-Fw $sshFw @('-Show')
        Set-WitVerdict '438' 'fw438: api-firewall names Public as blocking all' $a.Text 'api-firewall: on .*Public.* networks Windows Firewall blocks all incoming connections' @('does not filter')
        Set-WitVerdict '438' 'fw438: solo-ssh-firewall names Public as blocking all' $s.Text 'solo-ssh-firewall: on .*Public.* networks Windows Firewall blocks all incoming connections' @('does not filter')
    } finally {
        Set-NetFirewallProfile -Name Public -Enabled $was.Enabled -AllowInboundRules $was.AllowInboundRules
        Show-Profiles 'restored'
    }
    Write-Wit 'FW438 DONE'
}

if ($sections -contains 'keepaddr') {
    Write-Wit ''
    Write-Wit ('=== keepaddr: 447 - both rules narrowed to ' + $narrow + ', Keep, reinstall with reload')
    Show-Rules 'installed'
    foreach ($n in @($apiRule, $sshRule)) { Set-NetFirewallRule -Name $n -RemoteAddress $narrow }
    Show-Rules 'narrowed'
    $a = Invoke-Fw $apiFw @('-Show'); $s = Invoke-Fw $sshFw @('-Show')
    $pre = ($a.Text -match ('some addresses only at the firewall - other computers at ' + $narrowRe + ' ')) -and ($s.Text -match ('some addresses only - other computers at ' + $narrowRe + ' '))
    Add-WitResult '447' 'keepaddr precondition: both -Show say ON for some addresses only, naming the narrowing' $(if ($pre) { 'PASS' } else { 'FAIL' }) 'the -Show output above'
    if ($pre) {
        $gone = Wait-Uninstall
        Show-Rules 'after Keep'
        Add-WitResult '447' 'keepaddr: the Keep uninstall finished and left kept data' $(if ($gone -and -not (Test-Path -LiteralPath $exe)) { 'PASS' } else { 'FAIL' }) 'the uninstall lines above'
        $r = Invoke-Reinstall @('reload-data=yes') '' 'keepaddr'
        Show-Rules 'after the reinstall'
        Set-WitCompare '447' 'keepaddr: setup exit' '0' ([string]$r.Code)
        Set-WitVerdict '447' 'keepaddr: Setup reloaded the kept doors with their addresses (-KeepApiAddresses, -KeepSshAddresses)' $r.Log 'runas .*-KeepApiAddresses.*-KeepSshAddresses|runas .*-KeepSshAddresses.*-KeepApiAddresses' $setupBad
        Set-WitVerdict '447' 'keepaddr: solo-machine Install exit 0' $r.Log 'SD Core Solo: solo-machine Install \(exit 0\)' @('\(exit [1-9]')
        foreach ($n in @($apiRule, $sshRule)) {
            $got = (Get-RuleState $n) -replace '^.* (remote=\S*)$', '$1'
            Add-WitResult '447' ('keepaddr: ' + $n + ' still holds exactly ' + $narrow) $(if ($got -match ('^remote=' + $narrowRe + '$')) { 'PASS' } else { 'FAIL' }) ('got ' + $got)
        }
        $a = Invoke-Fw $apiFw @('-Show'); $s = Invoke-Fw $sshFw @('-Show')
        Set-WitVerdict '447' 'keepaddr: api-firewall -Show after: ON for some addresses only' $a.Text ('some addresses only at the firewall - other computers at ' + $narrowRe + ' ') @('state is ON at the firewall - other computers may reach the API, on every type', 'state is LOCAL')
        Set-WitVerdict '447' 'keepaddr: solo-ssh-firewall -Show after: ON for some addresses only' $s.Text ('some addresses only - other computers at ' + $narrowRe + ' ') @('state is ON - other computers may reach ssh port 4251, on every type', 'state is LOCAL')
    }
    Write-Wit 'KEEPADDR DONE'
}

if ($sections -contains 'newkey') {
    Write-Wit ''
    Write-Wit '=== newkey: 432 - Keep, then reinstall starting clean: a new ssh host key'
    # the client beside whichever OpenSSH the clone has: the Program Files MSI's first, then Windows' own (System32\OpenSSH)
    $kscan = @('C:\Program Files\OpenSSH\ssh-keyscan.exe', 'C:\Windows\System32\OpenSSH\ssh-keyscan.exe') |
             Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
    Write-Wit ('  ssh-keyscan: ' + $(if ($kscan) { $kscan } else { 'NONE FOUND' }))
    function Get-Served {
        if (-not $kscan) { return '' }
        $o = @(& $kscan -p 4251 -t ed25519 127.0.0.1 2>$null | ForEach-Object { [string]$_ } | Where-Object { $_ -match 'ssh-ed25519 ' })
        if ($o.Count -eq 0) { return '' }
        return (($o[0] -split '\s+')[2])
    }
    function Get-FileKey { if (Test-Path -LiteralPath $keyPub) { return ((Get-Content -LiteralPath $keyPub -TotalCount 1) -split '\s+')[1] } return '' }
    # Round H: the first 24 characters of every ed25519 public key are the same, so the evidence printed nothing that told two
    # keys apart.  A public key is not a secret: printed whole.
    function Show-Key([string]$K, [string]$None) { if ($K) { return $K } return $None }
    $k1 = Get-FileKey; $s1 = Get-Served
    Write-Wit ('  before: key file ' + $keyPub + ' ' + (Show-Key $k1 'ABSENT') + '; served on 4251 ' + (Show-Key $s1 'nothing'))
    $pre = ($k1 -ne '') -and ($s1 -eq $k1)
    Add-WitResult '432' 'newkey precondition: a host key, and sshd on 4251 serves it' $(if ($pre) { 'PASS' } else { 'FAIL' }) 'the before line above'
    if ($pre) {
        $gone = Wait-Uninstall
        $k2 = Get-FileKey
        Write-Wit ('  after Keep: key file ' + (Show-Key $k2 'ABSENT') + '; the same as before: ' + ($k2 -eq $k1))
        # Fable: an untouched .pub is also what a Remove step that never ran leaves.  Keep's Remove (solo-machine.ps1 -KeepHostKey)
        # stops Solo's sshd and empties the machine ssh folder but for the key pair: so nothing served on 4251, only the pair left.
        $s2 = Get-Served
        $sshDir = Split-Path -Parent $keyPub
        $left = @(Get-ChildItem -LiteralPath $sshDir -Recurse -Force -File -ErrorAction SilentlyContinue | ForEach-Object { $_.Name } | Sort-Object)
        Write-Wit ('  after Keep: served on 4251 ' + (Show-Key $s2 'nothing') + '; files left in ' + $sshDir + ': ' + $(if ($left.Count) { $left -join ', ' } else { 'none' }))
        $pairOnly = ($left.Count -eq 2) -and ($left -contains 'ssh_host_ed25519_key') -and ($left -contains 'ssh_host_ed25519_key.pub')
        Add-WitResult '432' 'newkey: the Keep uninstall finished and kept the host key' $(if ($gone -and $k2 -eq $k1) { 'PASS' } else { 'FAIL' }) 'the uninstall lines and the key line above'
        Add-WitResult '432' 'newkey: Keep''s machine step ran - nothing served on 4251, only the key pair left' $(if ($s2 -eq '' -and $pairOnly) { 'PASS' } else { 'FAIL' }) 'the "after Keep" lines above'
        $adminPw = New-SoloPassword; $acctPw = New-SoloPassword
        while ($acctPw -eq $adminPw) { $acctPw = New-SoloPassword }
        $r = Invoke-Reinstall @('reload-data=no', ('admin-password=' + $adminPw), 'api=open', 'ssh=open', 'os-access=none', 'start=menu', 'viewer=none') $acctPw 'newkey'
        $adminPw = $null; $acctPw = $null
        Set-WitCompare '432' 'newkey: setup exit' '0' ([string]$r.Code)
        Set-WitVerdict '432' 'newkey: Setup set the kept data aside and ran the machine step with -NewHostKey' $r.Log 'runas .*-NewHostKey' ($setupBad + @('asked for'))
        Set-WitVerdict '432' 'newkey: solo-machine Install exit 0' $r.Log 'SD Core Solo: solo-machine Install \(exit 0\)' $setupBad
        Set-WitVerdict '432' 'newkey: the kept data was moved aside (either answer does; -NewHostKey above is what says "start clean")' $r.Log 'SD Core Solo: saved data moved to ' $setupBad
        $k3 = ''; $s3 = ''
        for ($i = 0; $i -lt 20 -and $s3 -eq ''; $i++) { $k3 = Get-FileKey; $s3 = Get-Served; if ($s3 -eq '') { Start-Sleep -Seconds 3 } }
        Write-Wit ('  after start clean: key file ' + (Show-Key $k3 'ABSENT') + '; served on 4251 ' + (Show-Key $s3 'nothing'))
        Add-WitResult '432' 'newkey: the key file is new' $(if ($k3 -ne '' -and $k3 -ne $k1) { 'PASS' } else { 'FAIL' }) ('before ' + $k1 + ', after ' + (Show-Key $k3 'ABSENT'))
        Add-WitResult '432' 'newkey: sshd on 4251 serves the new key (ssh-keyscan)' $(if ($s3 -ne '' -and $s3 -eq $k3 -and $s3 -ne $k1) { 'PASS' } else { 'FAIL' }) ('served ' + (Show-Key $s3 'nothing'))
    }
    Write-Wit 'NEWKEY DONE'
}

# 05 Dec 26 - the rule's network types as Windows reads them back ("Private", "Domain, Private", "Any"), or ABSENT.
function Get-RuleProfile([string]$Name) {
    $r = Get-NetFirewallRule -Name $Name -ErrorAction SilentlyContinue
    if ($null -eq $r) { return 'ABSENT' }
    return [string]$r.Profile
}
function Set-Narrowed {
    Set-NetFirewallRule -Name $apiRule -Profile Private
    Set-NetFirewallRule -Name $sshRule -Profile Domain, Private
    Write-Wit ('  narrowed: ' + $apiRule + ' profile ' + (Get-RuleProfile $apiRule) + '; ' + $sshRule + ' profile ' + (Get-RuleProfile $sshRule))
}
# 05 Dec 26 - RELEASE_1.1 448: one SD session in Solo's own shape (verify-solo.ps1 Invoke-Sd / Invoke-Pe): sd-solo.exe under cmd with
# its output to a FILE, never a pipe (a child holding a pipe open would hang the witness; verify-carry-run.py says the same); stdin the
# account password, ADMIN and the administrator password (REMOTE.API / REMOTE.SSH need an unlocked session, remotedoor 76; elevation
# gives nothing, kernel.c 377), TERM 200,9999, $Lines, three OFF; ASCII bytes, refused if the writer would send a preamble.  Both
# passwords are masked in the output, without regard to case, and never echoed.  Returns the session's text ('' if it did not run).
function Invoke-SoloSession([string[]]$Lines, [string]$Pw, [string]$AdminPw, [string]$Label) {
    Write-Wit ('  > ' + $exe + '   stdin: <account password>, ADMIN, <administrator password>, TERM 200,9999, ' + ($Lines -join ', ') + ', OFF, OFF, OFF')
    $out = Join-Path $env:TEMP ('solosession-' + [Guid]::NewGuid().ToString('N') + '.txt')
    $psi = New-Object Diagnostics.ProcessStartInfo
    $psi.FileName = $env:ComSpec
    $psi.Arguments = '/d /s /c ""' + $exe + '" >"' + $out + '" 2>&1"'
    $psi.UseShellExecute = $false; $psi.RedirectStandardInput = $true; $psi.WorkingDirectory = (Split-Path -Parent $exe)
    try { $p = [Diagnostics.Process]::Start($psi) } catch { Write-Wit ('  the session did not start: ' + $_.Exception.Message); return '' }
    $pre = $p.StandardInput.Encoding.GetPreamble().Length
    if ($pre -ne 0) { Write-Wit ('  REFUSED TO SEND: the stdin writer writes a ' + $pre + '-byte preamble') }
    else {
        $bytes = [Text.Encoding]::ASCII.GetBytes(((@($Pw, 'ADMIN', $AdminPw, 'TERM 200,9999') + $Lines + @('OFF', 'OFF', 'OFF')) -join "`n") + "`n")
        $p.StandardInput.BaseStream.Write($bytes, 0, $bytes.Length); $p.StandardInput.BaseStream.Flush()
        [Array]::Clear($bytes, 0, $bytes.Length)
    }
    $p.StandardInput.Close()
    if (-not $p.WaitForExit(120000)) {
        $null = & taskkill.exe /PID $p.Id /T /F 2>$null
        Write-Wit '  the session did not end within 120 s: killed with its tree (a throwaway clone)'
    }
    $text = ''
    if (Test-Path -LiteralPath $out) {
        $fs = [IO.File]::Open($out, 'Open', 'Read', 'ReadWrite')
        try { $text = (New-Object IO.StreamReader($fs, [Text.Encoding]::GetEncoding(28591))).ReadToEnd() } finally { $fs.Close() }
        Remove-Item -LiteralPath $out -Force -ErrorAction SilentlyContinue
    }
    foreach ($s in @($Pw, $AdminPw)) { if ($s -ne '') { $text = [regex]::Replace($text, [regex]::Escape($s), '<password>', 'IgnoreCase') } }
    $text = $text -replace "`r", ''
    Write-WitRaw ($Label + ' (exit ' + $p.ExitCode + ')') (($text -replace [char]27, '^[') -replace [char]7, '^G')
    return $text
}

if ($sections -contains 'block442') {
    Write-Wit ''
    Write-Wit '=== block442: 442 - a Block rule for TCP 4251 is named, never removed; -Show prints the rule''s Profile'
    $bName = 'SDW-442-Block'; $bDisp = 'SDW 442 block 4251'
    $blockRe = 'WARNING - the Windows firewall rule "' + $bDisp + '" \(' + $bName + '\) BLOCKS Solo''s ssh'
    Show-Rules 'before'
    Write-Wit ('  Block rule ' + $bName + ' there before: ' + ($null -ne (Get-NetFirewallRule -Name $bName -ErrorAction SilentlyContinue)))
    $s = Invoke-Fw $sshFw @('-Open')
    # the control must have opened the door (exit 0, its success line) and named no Block rule; empty or failed output is no control
    $ctlRan = ($s.Code -eq 0) -and ($s.Text -match 'other computers MAY reach Solo''s ssh on port 4251')
    Add-WitResult '442' 'block442 control: -Open opened the door and named no Block rule before one is made' $(if (-not $ctlRan) { 'NOT-MEASURED' } elseif ($s.Text -match 'BLOCKS Solo''s ssh') { 'FAIL' } else { 'PASS' }) ('exit ' + $s.Code)
    try {
        $null = New-NetFirewallRule -Name $bName -DisplayName $bDisp -Direction Inbound -Action Block -Protocol TCP -LocalPort 4251 -Enabled True
        Write-Wit ('  made: ' + $bName + ' ' + (Get-RuleState $bName))
        $s = Invoke-Fw $sshFw @('-Open')
        Set-WitVerdict '442' 'block442: solo-ssh-firewall -Open names the Block rule' $s.Text $blockRe @('could not read the other firewall rules')
        $s = Invoke-Fw $sshFw @('-Show')
        Set-WitVerdict '442' 'block442: solo-ssh-firewall -Show names the Block rule' $s.Text $blockRe @('could not read the other firewall rules')
        Set-WitVerdict '442' 'block442: solo-ssh-firewall -Show prints the rule''s Profile' $s.Text 'LocalPort 4251  RemoteAddress \S.*  Profile \S+'
        $a = Invoke-Fw $apiFw @('-Show')
        Set-WitVerdict '442' 'block442: api-firewall -Show prints the rule''s Profile' $a.Text 'LocalPort 4249  RemoteAddress \S.*  Profile \S+'
        $still = Get-RuleState $bName
        Add-WitResult '442' 'block442: the Block rule is still there, enabled, after -Open and -Show' $(if ($still -match '^enabled=True action=Block ') { 'PASS' } else { 'FAIL' }) $still
    } finally {
        Remove-NetFirewallRule -Name $bName -ErrorAction SilentlyContinue
        Write-Wit ('  removed by the witness: ' + $bName + ' now ' + (Get-RuleState $bName))
    }
    Write-Wit 'BLOCK442 DONE'
}

if ($sections -contains 'nets448') {
    Write-Wit ''
    Write-Wit '=== nets448: 448 - an open door narrowed to some network types says which, through REMOTE.API and REMOTE.SSH'
    $fx = Read-WitFixtures
    $pw = ''; $apw = ''
    if ($null -ne $fx -and $fx.ContainsKey('soloaccount')) { $pw = $fx['soloaccount'] }
    if ($null -ne $fx -and $fx.ContainsKey('soloadmin')) { $apw = $fx['soloadmin'] }
    $adminRe = 'Administrator commands unlocked for this session'; $adminBad = @('Wrong password - administrator commands stay locked', 'Command requires administrator privileges')
    if ($pw -eq '' -or $apw -eq '') {
        Add-WitResult '448' 'nets448: both passwords from C:\SD-witness\fixtures.json (clone-witness SeedSolo)' 'NOT-MEASURED' 'no soloaccount or soloadmin key'
    } else {
        Show-Rules 'before'
        $t0 = Invoke-SoloSession @('REMOTE.API', 'REMOTE.SSH') $pw $apw 'control session, every network type'
        Set-WitVerdict '448' 'nets448 control session: ADMIN unlocked (15892)' $t0 $adminRe $adminBad
        Set-WitVerdict '448' 'nets448 control: REMOTE.API says open (15968) before the narrowing' $t0 'The API is open: other computers can connect \(port 4249\)' @('open only while Windows calls')
        Set-WitVerdict '448' 'nets448 control: REMOTE.SSH says open (15968) before the narrowing' $t0 'ssh is open: other computers can connect \(port 4251\)' @('open only while Windows calls')
        try {
            Set-Narrowed
            $d = Invoke-Fw (Join-Path $root 'solo-doors.ps1') @('-Show', '-AppDir', $root)
            Set-WitVerdict '448' 'nets448: solo-doors -Show says "api networks: Private"' $d.Text '(?m)^api networks: Private\s*$'
            Set-WitVerdict '448' 'nets448: solo-doors -Show says "ssh networks: Domain or Private"' $d.Text '(?m)^ssh networks: Domain or Private\s*$'
            $t1 = Invoke-SoloSession @('REMOTE.API', 'REMOTE.SSH') $pw $apw 'session after the narrowing'
            Set-WitVerdict '448' 'nets448 session after the narrowing: ADMIN unlocked (15892)' $t1 $adminRe $adminBad
            Set-WitVerdict '448' 'nets448: REMOTE.API says 12732 for Private' $t1 'The API is open only while Windows calls the network Private: on other types of network only this computer can connect \(port 4249\)' @('The API is open: other computers')
            Set-WitVerdict '448' 'nets448: REMOTE.SSH says 12732 for Domain or Private' $t1 'ssh is open only while Windows calls the network Domain or Private: on other types of network only this computer can connect \(port 4251\)' @('ssh is open: other computers')
        } finally {
            Set-NetFirewallRule -Name $apiRule -Profile Any; Set-NetFirewallRule -Name $sshRule -Profile Any
            Write-Wit ('  put back: ' + $apiRule + ' profile ' + (Get-RuleProfile $apiRule) + '; ' + $sshRule + ' profile ' + (Get-RuleProfile $sshRule))
        }
    }
    $pw = $null; $apw = $null; $fx = $null
    Write-Wit 'NETS448 DONE'
}

# 05 Dec 26 - RELEASE_1.1 455: one "sd-solo.exe -internal <command>" session, the door solo-setup uses (solo-setup.ps1 Invoke-Sd), behind
# the one-shot marker LOGIN demands (internal-marker.ps1, shipped in the app dir), written just before it.  A $-named subroutine is
# callable only from internal-mode code (op_jumps.c 113) and $INTERNAL compiles only in an internal session (bcomp 3214), so this is
# the one way a harness reaches $tk_lockundo; its OS.EXECUTE passes os_permitted() on HDR_INTERNAL exactly as tool_bulk's does.
# The marker is removed afterwards if LOGIN did not consume it.  Returns the session's text.
function Invoke-SoloInternal([string]$Cmd, [string]$Label) {
    $sdsysDir = Join-Path $root 'sdsys'
    Write-Wit ('  > ' + $exe + ' -internal ' + $Cmd + '   (marker written in ' + $sdsysDir + ' just before)')
    if (-not (Set-SdInternalMarker -SdsysDir $sdsysDir -Writer 'witness-vm-solo')) { Write-Wit '  the internal marker could not be written'; return '' }
    $out = Join-Path $env:TEMP ('solointernal-' + [Guid]::NewGuid().ToString('N') + '.txt')
    $psi = New-Object Diagnostics.ProcessStartInfo
    $psi.FileName = $env:ComSpec
    $psi.Arguments = '/d /s /c ""' + $exe + '" -internal ' + $Cmd + ' >"' + $out + '" 2>&1"'
    $psi.UseShellExecute = $false; $psi.RedirectStandardInput = $true; $psi.WorkingDirectory = (Split-Path -Parent $exe)
    try { $p = [Diagnostics.Process]::Start($psi) } catch { Write-Wit ('  the session did not start: ' + $_.Exception.Message); $null = Remove-SdInternalMarker -SdsysDir $sdsysDir; return '' }
    $p.StandardInput.Close()
    if (-not $p.WaitForExit(120000)) { $null = & taskkill.exe /PID $p.Id /T /F 2>$null; Write-Wit '  the session did not end within 120 s: killed with its tree' }
    $left = Test-Path -LiteralPath (Join-Path $sdsysDir '$internal')
    $null = Remove-SdInternalMarker -SdsysDir $sdsysDir
    $text = ''
    if (Test-Path -LiteralPath $out) { $text = ([IO.File]::ReadAllText($out, [Text.Encoding]::GetEncoding(28591))) -replace "`r", ''; Remove-Item -LiteralPath $out -Force -ErrorAction SilentlyContinue }
    Write-WitRaw ($Label + ' (exit ' + $p.ExitCode + '; marker left unconsumed: ' + $left + ')') (($text -replace [char]27, '^[') -replace [char]7, '^G')
    return $text
}
# 05 Dec 26 - RELEASE_1.1 455: the ACL of one undo-file path, as SIDs: what it grants (sorted, unique), its owner, whether it inherits.
function Get-UndoAcl([string]$P) {
    if (-not (Test-Path -LiteralPath $P)) { return [pscustomobject]@{ There = $false; Grants = ''; Owner = ''; Protected = $false; Items = 0; BadItem = '' } }
    $a = Get-Acl -LiteralPath $P
    $g = (@($a.GetAccessRules($true, $true, [Security.Principal.SecurityIdentifier]) | ForEach-Object { $_.IdentityReference.Value }) | Sort-Object -Unique) -join ','
    $o = $a.GetOwner([Security.Principal.SecurityIdentifier]).Value
    $items = @(Get-ChildItem -LiteralPath $P -Recurse -Force -ErrorAction SilentlyContinue)
    $bad = ''
    foreach ($i in $items) {
        $ia = Get-Acl -LiteralPath $i.FullName
        $ig = (@($ia.GetAccessRules($true, $true, [Security.Principal.SecurityIdentifier]) | ForEach-Object { $_.IdentityReference.Value }) | Sort-Object -Unique) -join ','
        if ($ig -ne $g -and $bad -eq '') { $bad = $i.FullName + ' grants ' + $ig }
    }
    return [pscustomobject]@{ There = $true; Grants = $g; Owner = $o; Protected = $a.AreAccessRulesProtected; Items = $items.Count; BadItem = $bad }
}

if ($sections -contains 'lock455') {
    Write-Wit ''
    Write-Wit '=== lock455: 455 (Solo) - the bulk page''s undo file, after $tk_lockundo, is the Solo user''s and SYSTEM''s alone'
    . (Join-Path $root 'internal-marker.ps1')
    $fx = Read-WitFixtures
    $pw = ''; $apw = ''
    if ($null -ne $fx -and $fx.ContainsKey('soloaccount')) { $pw = $fx['soloaccount'] }
    if ($null -ne $fx -and $fx.ContainsKey('soloadmin')) { $apw = $fx['soloadmin'] }
    $acctDir = Join-Path $root 'user_accounts\sduser'
    $undo = Join-Path $acctDir '&bulk.undo&'
    $me = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
    $want = (@('S-1-5-18', $me) | Sort-Object) -join ','
    Write-Wit ('  the Solo user (this witness''s user): ' + $env:USERNAME + ' ' + $me + '; wanted after: grants ' + $want + ', owner ' + $me + ', no inheritance')
    if ($pw -eq '' -or $apw -eq '') { Add-WitResult '455' 'lock455: both passwords from C:\SD-witness\fixtures.json (clone-witness SeedSolo)' 'NOT-MEASURED' 'no soloaccount or soloadmin key' }
    elseif (Test-Path -LiteralPath $undo) { Add-WitResult '455' 'lock455: no undo file before (control)' 'NOT-MEASURED' ($undo + ' is there already') }
    elseif ($undo.IndexOf("'") -ge 0) { Add-WitResult '455' 'lock455: the undo path' 'NOT-MEASURED' 'the path holds a quote' }
    else {
        # the page's own sentence (tool_bulk MKUNDO), in an ordinary session of the account
        $t0 = Invoke-SoloSession @('create.file &bulk.undo&') $pw $apw 'the undo file made by the page''s sentence'
        $b = Get-UndoAcl $undo; $bd = Get-UndoAcl ($undo + '.dic')
        Write-Wit ('  before: ' + $undo + ' there=' + $b.There + ' grants=' + $b.Grants + ' owner=' + $b.Owner + ' protected=' + $b.Protected)
        Write-Wit ('  before: ' + $undo + '.dic there=' + $bd.There + ' grants=' + $bd.Grants + ' owner=' + $bd.Owner + ' protected=' + $bd.Protected)
        Add-WitResult '455' 'lock455 control: the page''s sentence made the file and its .dic, and Administrators can read them before the lock' $(if ($b.There -and $bd.There -and ($b.Grants -split ',') -contains 'S-1-5-32-544' -and ($bd.Grants -split ',') -contains 'S-1-5-32-544') { 'PASS' } else { 'NOT-MEASURED' }) ('grants ' + $b.Grants + ' / ' + $bd.Grants)
        if ($b.There -and $bd.There) {
            $hDir = Join-Path $root 'sdsys\zw455'
            $c1 = Invoke-SoloInternal 'CREATE.FILE ZW455 DIRECTORY' 'internal: the harness file in SDSYS'
            if (-not (Test-Path -LiteralPath $hDir)) { Add-WitResult '455' 'lock455: the harness file' 'NOT-MEASURED' ('no ' + $hDir + ' after CREATE.FILE (' + (($c1 -split "`n" | Where-Object { $_.Trim() }) -join ' | ') + ')') }
            else {
                # each element in parentheses: in an array the comma binds tighter than + (round M Solo split this line in three)
                $src = @('$internal', ('openpath ''' + $undo + ''' to f else'), '   print ''ZL455 NOOPEN '' : status()', '   stop', 'end',
                         'call $tk_lockundo(f, ''&bulk.undo&'', ok, why)', 'print ''ZL455 OK '' : ok', 'print ''ZL455 WHY '' : why', 'end')
                [IO.File]::WriteAllText((Join-Path $hDir 'zl455'), (($src -join "`n") + "`n"), (New-Object Text.UTF8Encoding($false)))
                Write-WitRaw 'the harness zl455 (sdsys\zw455)' ($src -join "`n")
                $c2 = Invoke-SoloInternal 'BASIC ZW455 ZL455' 'internal: BASIC ZW455 ZL455'
                Set-WitVerdict '455' 'lock455: the harness compiled in the internal session' $c2 'Compiled 1 program\(s\) with no errors' @('Connection terminated', '(?m)^\s*[1-9]\d* error\(s\)', 'Programs can only be compiled')
                $c3 = Invoke-SoloInternal 'RUN ZW455 ZL455' 'internal: RUN ZW455 ZL455'
                Set-WitVerdict '455' 'lock455: $tk_lockundo returned ok (ZL455 OK 1)' $c3 '(?m)^ZL455 OK 1\s*$' @('ZL455 NOOPEN', '(?m)^ZL455 OK 0', 'Connection terminated', '(?i)not found')
                $a = Get-UndoAcl $undo; $ad = Get-UndoAcl ($undo + '.dic')
                foreach ($x in @(@($undo, $a), @(($undo + '.dic'), $ad))) {
                    $n = $x[0]; $r = $x[1]
                    Write-Wit ('  after: ' + $n + ' there=' + $r.There + ' grants=' + $r.Grants + ' owner=' + $r.Owner + ' protected=' + $r.Protected + ' items inside=' + $r.Items + $(if ($r.BadItem) { ' FIRST ITEM THAT DIFFERS: ' + $r.BadItem } else { '' }))
                    Set-WitCompare '455' ('lock455: ' + (Split-Path -Leaf $n) + ' grants exactly SYSTEM and the Solo user') $want $r.Grants $r.There 'the file is gone'
                    Set-WitCompare '455' ('lock455: ' + (Split-Path -Leaf $n) + ' is owned by the Solo user') $me $r.Owner $r.There 'the file is gone'
                    Set-WitCompare '455' ('lock455: ' + (Split-Path -Leaf $n) + ' does not inherit') 'True' ([string]$r.Protected) $r.There 'the file is gone'
                    Set-WitCompare '455' ('lock455: everything inside ' + (Split-Path -Leaf $n) + ' grants the same') '' $r.BadItem ($r.There -and $r.Items -gt 0) 'nothing inside was listed (an empty listing proves nothing)'
                }
            }
        }
    }
    $pw = $null; $apw = $null; $fx = $null
    Write-Wit 'LOCK455 DONE'
}

if ($sections -contains 'import428') {
    Write-Wit ''
    Write-Wit '=== import428: 428 (Solo) - sdimport in sduser after ADMIN'
    $fx = Read-WitFixtures
    $pw = ''; $apw = ''
    if ($null -ne $fx -and $fx.ContainsKey('soloaccount')) { $pw = $fx['soloaccount'] }
    if ($null -ne $fx -and $fx.ContainsKey('soloadmin')) { $apw = $fx['soloadmin'] }
    $acctDir = Join-Path $root 'user_accounts\sduser'
    $amSrc = 'C:\sdw\am\sdimport'
    $dump = 'C:\sdw\am\dump428.json'
    $bp = Join-Path $acctDir 'bp'
    if ($pw -eq '' -or $apw -eq '') { Add-WitResult '428' 'import428: both passwords from C:\SD-witness\fixtures.json (clone-witness SeedSolo)' 'NOT-MEASURED' 'no soloaccount or soloadmin key' }
    elseif (-not (Test-Path -LiteralPath $amSrc)) { Add-WitResult '428' 'import428: sdimport on the clone' 'NOT-MEASURED' ('no ' + $amSrc + ' (the driver puts it there)') }
    elseif (-not (Test-Path -LiteralPath $bp)) { Add-WitResult '428' 'import428: sduser''s bp' 'NOT-MEASURED' ('no ' + $bp) }
    else {
        Write-Wit ('  sdimport: ' + $amSrc + ' ' + (Get-Item -LiteralPath $amSrc).Length + ' bytes SHA-256 ' + (Get-FileHash -LiteralPath $amSrc -Algorithm SHA256).Hash)
        Copy-Item -LiteralPath $amSrc -Destination (Join-Path $bp 'sdimport') -Force
        # sdexport's JSON Lines, as its header documents them: a hashed file with a dictionary item and two records, a directory file
        # with one program, one VOC sentence; the last line's counts are what the lines hold (4 records with the dictionary item).
        $lines = @('{"sdexport":1,"account":"OLD428","path":"old428","date":"05 DEC 2026"}',
                   '{"file":"ZIMP428","part":"dict","kind":"dh"}', '{"id":"NAME","rec":["D","1","","Name","20L","S"]}',
                   '{"file":"ZIMP428","part":"data","kind":"dh"}', '{"id":"C1","rec":["Ada","100"]}', '{"id":"C2","rec":["Bo","200"]}',
                   '{"file":"ZIPRG428","part":"data","kind":"dir"}', '{"id":"ZP428","rec":["print \"ZP428 RAN \" : @who","end"]}',
                   '{"voc":"ZS428","rec":["S","COUNT ZIMP428 WITH @ID = \"C1\""]}',
                   '{"end":"sdexport","files":2,"records":4,"voc":1,"skipped":0}')
        Remove-Item -LiteralPath $dump -Force -ErrorAction SilentlyContinue
        [IO.File]::WriteAllText($dump, (($lines -join "`n") + "`n"), [Text.Encoding]::ASCII)
        Write-WitRaw ('the dump ' + $dump) ($lines -join "`n")
        $repBefore = @(Get-ChildItem -LiteralPath $acctDir -Filter 'sdimport-report-*' -ErrorAction SilentlyContinue).Count
        Write-Wit ('  before: zimp428 in the account ' + (Test-Path -LiteralPath (Join-Path $acctDir 'zimp428')) + '; ziprg428 ' + (Test-Path -LiteralPath (Join-Path $acctDir 'ziprg428')) + '; reports ' + $repBefore)
        $t = Invoke-SoloSession @('BASIC BP SDIMPORT', ('RUN BP SDIMPORT ' + $dump + ' CHECK ALL'),('RUN BP SDIMPORT ' + $dump + ' ALL'),
                                  'BASIC ZIPRG428 ZP428', 'RUN ZIPRG428 ZP428', 'COUNT ZIMP428', 'ZS428') $pw $apw 'sdimport in sduser after ADMIN'
        $adminRe = 'Administrator commands unlocked for this session'
        Set-WitVerdict '428' 'import428: ADMIN unlocked (15892)' $t $adminRe @('Wrong password - administrator commands stay locked')
        Set-WitVerdict '428' 'import428: check plans to MAKE zimp428 (it was not there)' $t '(?mi)^zimp428\s+make zimp428, \d+ record\(s\)' @('(?mi)^zimp428\s+add to ')
        Set-WitVerdict '428' 'import428: check changed nothing' $t 'check: nothing was changed\.' @()
        Set-WitVerdict '428' 'import428: the import wrote all 4 records, none failed' $t 'Records: 4 written, 0 kept, 0 moved to a \.dic\.invalid file, 0 could not be written\.' @('(?-i), \d+ COULD NOT BE WRITTEN', 'not a file sdexport wrote')
        Set-WitVerdict '428' 'import428: the VOC sentence was written' $t 'VOC items: 1 written, 0 moved to voc\.invalid, 0 could not be written\.'
        Set-WitVerdict '428' 'import428: sdimport says Solo compiles with basic' $t 'compile each in sduser with basic'
        Set-WitVerdict '428' 'import428: the report was written' $t '(?m)^Report: \S*sdimport-report-' @('FAILED part way', 'The report could not be written')
        Set-WitVerdict '428' 'import428: the imported program compiles with basic and runs in sduser' $t '(?mi)^ZP428 RAN sduser\s*$' @('Programs can only be compiled')
        Set-WitVerdict '428' 'import428: COUNT reads both imported records' $t '(?m)^\s*2 record\(s\) counted' @()
        Set-WitVerdict '428' 'import428: the imported VOC sentence runs (1 record, C1)' $t '(?m)^\s*1 record\(s\) counted' @()
        $reps = @(Get-ChildItem -LiteralPath $acctDir -Filter 'sdimport-report-*' -ErrorAction SilentlyContinue)
        Write-Wit ('  after: reports in the account: ' + (($reps | ForEach-Object { $_.Name + ' ' + $_.Length + ' bytes' }) -join '; '))
        Set-WitCompare '428' 'import428: one new report in sduser''s directory' ($repBefore + 1) $reps.Count
        if ($reps.Count) { Write-WitRaw ('the report ' + $reps[-1].Name) ([IO.File]::ReadAllText($reps[-1].FullName)) }
    }
    $pw = $null; $apw = $null; $fx = $null
    Write-Wit 'IMPORT428 DONE'
}

if ($sections -contains 'keepprof') {
    Write-Wit ''
    Write-Wit '=== keepprof: 445 and SOLO 93 - network types narrowed, Keep through a shown uninstall, reinstall with reload'
    Show-Rules 'installed'
    Set-Narrowed
    $pre = ((Get-RuleProfile $apiRule) -eq 'Private') -and ((Get-RuleProfile $sshRule) -eq 'Domain, Private')
    Add-WitResult '445' 'keepprof precondition: API rule Private, ssh rule Domain, Private' $(if ($pre) { 'PASS' } else { 'FAIL' }) ('api ' + (Get-RuleProfile $apiRule) + ', ssh ' + (Get-RuleProfile $sshRule))
    if ($pre) {
        $ulog = 'C:\sdw\uninstall-keepprof.log'
        Remove-Item -LiteralPath $ulog -Force -ErrorAction SilentlyContinue
        $gone = Wait-Uninstall $ulog
        Show-Rules 'after Keep'
        Add-WitResult '445' 'keepprof: the Keep uninstall finished and left kept data' $(if ($gone -and -not (Test-Path -LiteralPath $exe)) { 'PASS' } else { 'FAIL' }) 'the uninstall lines above'
        $ul = @(Select-String -LiteralPath $ulog -Pattern 'SD Core Solo: (Setup''s window|data choice|runas |solo-machine \S+ \(exit|the elevated step did not start)' -ErrorAction SilentlyContinue | ForEach-Object { $_.Line })
        Write-WitRaw ('uninstall log ' + $ulog + ' (selected lines; there: ' + (Test-Path -LiteralPath $ulog) + ')') ($ul -join "`n")
        # Opus review 5 Dec: "is already in front" is also what Own = 0 (no window) prints, so the window line must sit between the
        # Remove step's runas line and its exit line (RunMachineStep calls SetupWindowToFront there), and "brought" is preferred.
        $ui = -1; $wi = -1; $xi = -1
        for ($i = 0; $i -lt $ul.Count; $i++) {
            if ($ui -lt 0 -and $ul[$i] -match 'SD Core Solo: runas .*-Action Remove') { $ui = $i }
            elseif ($ui -ge 0 -and $wi -lt 0 -and $ul[$i] -match 'SD Core Solo: Setup''s window ') { $wi = $i }
            elseif ($ui -ge 0 -and $xi -lt 0 -and $ul[$i] -match 'SD Core Solo: solo-machine Remove \(exit') { $xi = $i }
        }
        Write-Wit ('  uninstall log order: runas Remove line ' + $ui + ', window line ' + $wi + ', Remove exit line ' + $xi)
        $win = ''; if ($ui -ge 0 -and $wi -gt $ui -and ($xi -lt 0 -or $wi -lt $xi)) { $win = $ul[$wi] }
        $wcheck = 'keepprof: between the Remove step''s runas and its exit, the uninstaller brought its window to the front'
        if ($win -match 'is already in front') { Add-WitResult 'SOLO 93' $wcheck 'NOT-MEASURED' ('"already in front" is also what no window at all prints (sd-solo.iss 1707): ' + $win) }
        else { Set-WitVerdict 'SOLO 93' $wcheck $win 'SD Core Solo: Setup''s window brought to the front for Windows'' prompt' @('could NOT be brought to the front') }
        Set-WitVerdict 'SOLO 93' 'keepprof: the uninstall''s machine step: solo-machine Remove (exit 0)' ($ul -join "`n") 'SD Core Solo: solo-machine Remove \(exit 0\)' @('the elevated step did not start', 'solo-machine Remove \(exit -?[1-9]')
        $saved = Join-Path $root 'doors.saved'
        $sv = ''; if (Test-Path -LiteralPath $saved) { $sv = (Get-Content -LiteralPath $saved) -join "`n" }
        Write-WitRaw ('kept ' + $saved) $sv
        Set-WitVerdict '445' 'keepprof: doors.saved notes api.profiles=Private' $sv '(?m)^api\.profiles=Private\s*$'
        Set-WitVerdict '445' 'keepprof: doors.saved notes ssh.profiles=Domain,Private' $sv '(?m)^ssh\.profiles=Domain,Private\s*$'
        $r = Invoke-Reinstall @('reload-data=yes') '' 'keepprof'
        Show-Rules 'after the reinstall'
        Set-WitCompare '445' 'keepprof: setup exit' '0' ([string]$r.Code)
        Set-WitVerdict '445' 'keepprof: Setup passed the kept network types (-ApiProfiles Private, -SshProfiles Domain,Private)' $r.Log 'runas .*-ApiProfiles Private.*-SshProfiles Domain,Private' $setupBad
        Set-WitVerdict '445' 'keepprof: solo-machine Install exit 0' $r.Log 'SD Core Solo: solo-machine Install \(exit 0\)' @('\(exit [1-9]')
        # Opus review 5 Dec: Keep leaves the narrowed rules in place (SOLO 96), so reading them back cannot tell "the reload applied the
        # kept types" from "the reload never touched them"; the firewall scripts' own lines, copied into setup.log, can.
        $full = ''; $sl = 'C:\sdw\setup-keepprof.log'
        if (Test-Path -LiteralPath $sl) { $full = (@(Select-String -LiteralPath $sl -Pattern '(api-firewall|solo-ssh-firewall): (created|updated) ' | ForEach-Object { $_.Line })) -join "`n" }
        Write-WitRaw ('setup log ' + $sl + ' (the firewall scripts'' created/updated lines)') $full
        Set-WitVerdict '445' 'keepprof: the reload set the API rule on Private networks only' $full 'api-firewall: (created|updated) SD-Solo-API-In-TCP for port 4249, on Private networks only' @('api-firewall: (created|updated) SD-Solo-API-In-TCP for port 4249, (every type of network|on (Domain|Public))')
        Set-WitVerdict '445' 'keepprof: the reload set the ssh rule on Domain,Private networks only' $full 'solo-ssh-firewall: (created|updated) SD-Solo-SSH-In-TCP for port 4251, on Domain, ?Private networks only' @('solo-ssh-firewall: (created|updated) SD-Solo-SSH-In-TCP for port 4251, (every type of network|on (Private networks|Public))')
        Set-WitCompare '445' 'keepprof: the API rule holds exactly Private after the reload' 'Private' (Get-RuleProfile $apiRule)
        Set-WitCompare '445' 'keepprof: the ssh rule holds exactly Domain, Private after the reload' 'Domain, Private' (Get-RuleProfile $sshRule)
    }
    Write-Wit 'KEEPPROF DONE'
}

exit (Complete-Wit)
