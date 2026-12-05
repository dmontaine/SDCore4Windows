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
# keepaddr and newkey each uninstall and reinstall: run each from a fresh snapshot of the Solo install.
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
# END-HISTORY

param([string[]]$Only = @(), [switch]$List)

$ErrorActionPreference = 'Continue'
. (Join-Path $PSScriptRoot 'witness-vm-lib.ps1')

$known = @('fwrestrict', 'fwopen', 'fw438', 'keepaddr', 'newkey')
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
function Wait-Uninstall {
    # As Solo's cycle.ps1 step 5: Inno's uninstaller copies itself and returns, so the wait is on unins000.exe going, then its copy.
    Write-Wit ('  > ' + $unins + ' /VERYSILENT /SUPPRESSMSGBOXES /NORESTART  (silent = Keep, sd-solo.iss AskDataChoice; up to 4 minutes)')
    & $unins /VERYSILENT /SUPPRESSMSGBOXES /NORESTART | Out-Null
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

exit (Complete-Wit)
