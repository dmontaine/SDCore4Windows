# witness-vm-reach.ps1 - the CLONE half of RELEASE_1.1 458 (TEMPLATE row S21: each door reached, or not, from ANOTHER computer).  This
# half only sets the doors up and says what it set; whether a door is reached is measured from the host by witness-reach-host.ps1,
# never read from a rule or a listener here.
#
#   powershell -ExecutionPolicy Bypass -File C:\sdw\src\sdb_ai\sd64\gplbld\witness-vm-reach.ps1 -Only <section[,section]>
#
# Run by clone-witness.ps1 RunStep -Step witness-vm-reach -Sections ..., as tester, ELEVATED and INTERACTIVE, on a clone.
#   coreprep   SD Core: an SD account zr458 (USER, ssh, then MODIFY.ACCOUNT BOTH and an SD password) made by SDSYS through the seat,
#              its password made here (letters, digits and "-": the host's ssh askpass hands it through cmd's echo) and written to
#              C:\SD-witness\reach458.json (SYSTEM and Administrators only) for the host to fetch; never printed.  Then the documented
#              steps "remote.api on" and "remote.ssh on", and both report forms.  Then the control listener (below).
#   corelocal  SD Core: "remote.api local" and "remote.ssh off", and both report forms (the null control: the host must be refused).
#   soloprep   SD Core Solo: the control listener; the two door rules and listeners printed (installed with api=open ssh=open).
#   sololocal  SD Core Solo: api-firewall.ps1 -Restrict and solo-ssh-firewall.ps1 -Restrict (the null control), and -Show of both.
# THE CONTROL LISTENER: TCP 4999 on every address, IPv4 and IPv6, with an inbound rule SDW-458-Control on every network type, run by a
# SYSTEM scheduled task for 60 minutes.  The host connects to it before every door probe, so a door that is "refused" while the control
# is reached was refused by this computer, not lost on the way.  Every section prints the network profile, the inbound rules that
# name the doors' ports (name, enabled, action, profile, remote addresses) and what listens on them.
# Exit 0 passed, 1 FAIL or FINDING, 2 could not run or nothing measured.
#
# START-HISTORY:
# 05 Dec 26  New (RELEASE_1.1 458, the owner's "Measured minimum", 5 Dec).
# END-HISTORY

param([string[]]$Only = @(), [switch]$List)

$ErrorActionPreference = 'Continue'
. (Join-Path $PSScriptRoot 'witness-vm-lib.ps1')

$known = @('coreprep', 'corelocal', 'soloprep', 'sololocal')
if ($List) { Write-Host ('sections: ' + ($known -join ',')); exit 0 }
$sections = Resolve-WitSections $Only $known
if ($null -eq $sections) { exit 2 }
Start-Wit 'witness-vm-reach' $sections
if (-not (Test-Path -LiteralPath 'C:\sdw') -or $env:USERNAME -ne 'tester') { Write-Wit ('CANNOT RUN: not a test clone (C:\sdw ' + (Test-Path -LiteralPath 'C:\sdw') + ', user ' + $env:USERNAME + ')'); exit 2 }
if (-not (Test-WitElevated)) { Write-Wit 'CANNOT RUN: not elevated.'; exit 2 }

$core = ($sections -contains 'coreprep') -or ($sections -contains 'corelocal')
$ports = $(if ($core) { @(22, 4247) } else { @(4251, 4249) })

function Show-Doors([string]$When) {
    foreach ($p in @(Get-NetConnectionProfile -ErrorAction SilentlyContinue)) {
        Write-Wit ('  ' + $When + ': network "' + $p.Name + '" interface ' + $p.InterfaceAlias + ' category ' + $p.NetworkCategory)
    }
    # so a P3 result can be attributed: each profile's state, and the enabled inbound Allow rules with no port named that apply on Public
    foreach ($f in @(Get-NetFirewallProfile -PolicyStore ActiveStore -ErrorAction SilentlyContinue)) {
        Write-Wit ('  ' + $When + ': firewall profile ' + $f.Name + ' enabled=' + $f.Enabled + ' defaultInbound=' + $f.DefaultInboundAction + ' allowInboundRules=' + $f.AllowInboundRules)
    }
    $anyPort = @(Get-NetFirewallRule -Direction Inbound -Action Allow -Enabled True -ErrorAction SilentlyContinue |
                 Where-Object { [string]$_.Profile -match 'Any|Public' } |
                 Where-Object { $pf = $_ | Get-NetFirewallPortFilter; ($pf.Protocol -eq 'TCP' -or $pf.Protocol -eq 'Any') -and @($pf.LocalPort) -contains 'Any' })
    Write-Wit ('  ' + $When + ': enabled inbound Allow rules on Public naming no port (TCP or any protocol): ' + $anyPort.Count)
    foreach ($r in $anyPort) {
        $prog = ($r | Get-NetFirewallApplicationFilter).Program
        Write-Wit ('  ' + $When + ':   ' + $r.Name + ' program=' + $prog + ' remote=' + (@(($r | Get-NetFirewallAddressFilter).RemoteAddress) -join ','))
    }
    foreach ($port in ($ports + @(4999))) {
        $rules = @(Get-NetFirewallPortFilter -Protocol TCP -ErrorAction SilentlyContinue | Where-Object { @($_.LocalPort) -contains [string]$port } |
                   Get-NetFirewallRule -ErrorAction SilentlyContinue | Where-Object { $_.Direction -eq 'Inbound' })
        if ($rules.Count -eq 0) { Write-Wit ('  ' + $When + ': port ' + $port + ': no inbound rule names it') }
        foreach ($r in $rules) {
            $a = @(($r | Get-NetFirewallAddressFilter).RemoteAddress) -join ','
            Write-Wit ('  ' + $When + ': port ' + $port + ': rule ' + $r.Name + ' enabled=' + $r.Enabled + ' action=' + $r.Action + ' profile=' + $r.Profile + ' remote=' + $a)
        }
        $l = @(Get-NetTCPConnection -State Listen -LocalPort $port -ErrorAction SilentlyContinue | ForEach-Object { [string]$_.LocalAddress } | Sort-Object -Unique)
        Write-Wit ('  ' + $When + ': port ' + $port + ': listening on ' + $(if ($l.Count) { $l -join ', ' } else { 'nothing' }))
    }
}

# A verdict on what listens on $Port, polled up to 20 s: 'any' = 0.0.0.0 or ::, 'loopback' = only 127.0.0.1 / ::1, 'some' = anything.
function Wait-Listen([int]$Port, [ValidateSet('any', 'loopback', 'some')][string]$Want, [string]$Check) {
    $sw = [Diagnostics.Stopwatch]::StartNew()
    do {
        $l = @(Get-NetTCPConnection -State Listen -LocalPort $Port -ErrorAction SilentlyContinue | ForEach-Object { [string]$_.LocalAddress } | Sort-Object -Unique)
        $ok = $(switch ($Want) {
            'any'      { [bool](@($l | Where-Object { $_ -eq '0.0.0.0' -or $_ -eq '::' }).Count) }
            'loopback' { $l.Count -gt 0 -and -not @($l | Where-Object { $_ -ne '127.0.0.1' -and $_ -ne '::1' }).Count }
            'some'     { $l.Count -gt 0 } })
        if ($ok) { break }
        Start-Sleep -Milliseconds 1000
    } while ($sw.Elapsed.TotalSeconds -lt 20)
    Add-WitResult '458' $Check $(if ($ok) { 'PASS' } else { 'FAIL' }) ('port ' + $Port + ' listening on ' + $(if ($l.Count) { $l -join ', ' } else { 'nothing' }) + ' after ' + [int]$sw.Elapsed.TotalSeconds + ' s; wanted ' + $Want)
}

function Start-Control {
    $f = Join-Path $script:WitRoot 'ctl4999.ps1'
    $body = @(
        '$end = (Get-Date).AddMinutes(60)',
        '$l = New-Object Net.Sockets.TcpListener([Net.IPAddress]::IPv6Any, 4999)',
        '$l.Server.DualMode = $true',
        '$l.Start()',
        'while ((Get-Date) -lt $end) {',
        '    if ($l.Pending()) { $c = $l.AcceptTcpClient(); $s = $c.GetStream(); $b = [Text.Encoding]::ASCII.GetBytes("SDW-458-CONTROL`n"); $s.Write($b, 0, $b.Length); $c.Close() }',
        '    else { Start-Sleep -Milliseconds 100 }',
        '}',
        '$l.Stop()')
    [IO.File]::WriteAllText($f, (($body -join "`n") + "`n"), [Text.Encoding]::ASCII)
    Remove-NetFirewallRule -Name 'SDW-458-Control' -ErrorAction SilentlyContinue
    $null = New-NetFirewallRule -Name 'SDW-458-Control' -DisplayName 'SDW 458 control 4999' -Direction Inbound -Action Allow -Protocol TCP -LocalPort 4999 -Profile Any
    $a = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument ('-NoProfile -ExecutionPolicy Bypass -File "' + $f + '"')
    $pr = New-ScheduledTaskPrincipal -UserId 'SYSTEM' -LogonType ServiceAccount -RunLevel Highest
    $null = Register-ScheduledTask -TaskName 'SDW-458-Control' -Action $a -Principal $pr -Force
    Start-ScheduledTask -TaskName 'SDW-458-Control'
    $sw = [Diagnostics.Stopwatch]::StartNew()
    while ($sw.Elapsed.TotalSeconds -lt 30 -and -not (Get-NetTCPConnection -State Listen -LocalPort 4999 -ErrorAction SilentlyContinue)) { Start-Sleep -Milliseconds 500 }
    $l = @(Get-NetTCPConnection -State Listen -LocalPort 4999 -ErrorAction SilentlyContinue | ForEach-Object { [string]$_.LocalAddress } | Sort-Object -Unique)
    Add-WitResult '458' 'the control listener on 4999 (every address) is up, with a rule on every network type' $(if ($l.Count) { 'PASS' } else { 'FAIL' }) ('listening on ' + ($l -join ', '))
}

# letters, digits and "-" (witness-vm's askpass alphabet, clone-witness New-TestPassword -Plain); 3 of each class and 6 more
function New-ReachPassword {
    $sets = @('abcdefghijkmnpqrstuvwxyz', 'ABCDEFGHJKLMNPQRSTUVWXYZ', '23456789', '-')
    $rng = New-Object Security.Cryptography.RNGCryptoServiceProvider
    $b = New-Object byte[] 1
    $chars = @()
    foreach ($s in $sets) { for ($i = 0; $i -lt 3; $i++) { $rng.GetBytes($b); $chars += $s[$b[0] % $s.Length] } }
    $all = -join $sets
    for ($i = 0; $i -lt 6; $i++) { $rng.GetBytes($b); $chars += $all[$b[0] % $all.Length] }
    return (-join ($chars | Sort-Object { Get-Random }))
}

if ($core) {
    . (Join-Path $PSScriptRoot 'sdsys-seat.ps1')
    $w = Invoke-WitSd -Commands @('WHO') -Label 'the seat answers as SDSYS' -TimeoutSec 90
    if (-not $w.Ok -or $w.Text -notmatch '(?m)^\s*\d+\s+SDSYS\b') { Write-Wit 'CANNOT RUN: the SDSYS seat did not answer (SignInSdsys).'; exit 2 }
}

if ($sections -contains 'coreprep') {
    Write-Wit ''
    Write-Wit '=== coreprep: SD Core - account zr458 (ssh and the API), remote.api on, remote.ssh on, the control listener'
    Show-Doors 'before'
    # a rerun without a Rollback would meet the old zr458: CREATE.ACCOUNT refuses it and the Windows password stays the old one
    if (Get-LocalUser -Name 'zr458' -ErrorAction SilentlyContinue) { Write-Wit 'CANNOT RUN: a Windows user zr458 already exists - roll the clone back first.'; exit 2 }
    $pw = New-ReachPassword
    $r = Invoke-WitSd -Commands @('CREATE.ACCOUNT USER zr458 SSH', $pw, $pw, 'MODIFY.ACCOUNT zr458 BOTH', 'MODIFY.PASSWORD ZR458', $pw, $pw) -Label 'zr458: CREATE.ACCOUNT, MODIFY.ACCOUNT BOTH, MODIFY.PASSWORD' -Secrets @($pw) -TimeoutSec 300
    Set-WitVerdict '458' 'coreprep: zr458''s SD password set' $r.Text 'Password accepted\.' @('Unable to set password', 'Nothing was created', 'is not in register', 'Command requires administrator')
    Set-WitVerdict '458' 'coreprep: zr458''s routes are ssh and the API (10078)' $r.Text '(?i)SD routes for zr458: ssh and the API\.' @('Unable to change remote access', 'is not in register')
    $fix = Join-Path $script:WitRoot 'reach458.json'
    [IO.File]::WriteAllText($fix, ([ordered]@{ user = 'zr458'; password = $pw } | ConvertTo-Json), [Text.Encoding]::ASCII)
    $null = & icacls.exe $fix /inheritance:r /grant:r '*S-1-5-18:F' '*S-1-5-32-544:F' 2>&1
    $pw = $null
    Write-Wit ('  zr458''s password written to ' + $fix + ' (SYSTEM and Administrators only; not shown)')
    $r = Invoke-WitSd -Commands @('remote.api on no.restart', 'remote.ssh on', 'remote.api', 'remote.ssh') -Label 'remote.api on, remote.ssh on, then both reports' -TimeoutSec 300
    # failure wording from sdsys/messages 10133, 10134, 10136, 10139, 12758 (Opus review: the first anchors were not SD's words)
    Set-WitVerdict '458' 'coreprep: remote.api on (10132)' $r.Text '(?i)The SD API is now ON\.' @('Could not set the SD API', 'firewall rule was NOT changed', 'SD was not restarted', 'is not in your VOC')
    Set-WitVerdict '458' 'coreprep: remote.ssh on (10138)' $r.Text '(?i)Remote ssh access is now ON\.' @('Could not set remote ssh access', 'There is no ssh server', 'Remote ssh access is NOT on')
    Wait-Listen 4247 'any' 'coreprep: the API listener moved to every address (sdwind reopens within a 10 s tick)'
    Wait-Listen 22 'any' 'coreprep: sshd listens on every address'
    Start-Control
    Show-Doors 'after coreprep'
}

if ($sections -contains 'corelocal') {
    Write-Wit ''
    Write-Wit '=== corelocal: SD Core - remote.api local, remote.ssh off (the null control: the host must be refused)'
    Show-Doors 'before'
    $r = Invoke-WitSd -Commands @('remote.api local no.restart', 'remote.ssh off', 'remote.api', 'remote.ssh') -Label 'remote.api local, remote.ssh off, then both reports' -TimeoutSec 300
    Set-WitVerdict '458' 'corelocal: remote.api local (10132)' $r.Text '(?i)The SD API is now LOCAL\.' @('Could not set the SD API', 'firewall rule was NOT changed', 'SD was not restarted')
    Set-WitVerdict '458' 'corelocal: remote.ssh off (10138)' $r.Text '(?i)Remote ssh access is now OFF\.' @('Could not set remote ssh access')
    # the null control is only one if the doors still RUN: refused because closed to others, not because nothing listens
    Wait-Listen 4247 'loopback' 'corelocal: the API listens on 127.0.0.1 only'
    Wait-Listen 22 'any' 'corelocal: sshd still listens (remote.ssh off narrows the firewall rule, ssh-firewall.ps1)'
    Show-Doors 'after corelocal'
}

if ($sections -contains 'soloprep') {
    Write-Wit ''
    Write-Wit '=== soloprep: SD Core Solo - the control listener; the doors as installed (api=open ssh=open)'
    Show-Doors 'before'
    Start-Control
    Show-Doors 'after soloprep'
}

if ($sections -contains 'sololocal') {
    Write-Wit ''
    Write-Wit '=== sololocal: SD Core Solo - both doors -Restrict (the null control: the host must be refused)'
    $root = Join-Path $env:USERPROFILE 'SDCoreSolo'
    Show-Doors 'before'
    foreach ($s in @('api-firewall.ps1', 'solo-ssh-firewall.ps1')) {
        foreach ($a in @('-Restrict', '-Show')) {
            $f = Join-Path $root $s
            Write-Wit ('  > powershell -NoProfile -ExecutionPolicy Bypass -File ' + $f + ' ' + $a)
            $o = @(& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $f $a 2>&1 | ForEach-Object { [string]$_ })
            $code = $LASTEXITCODE
            Write-WitRaw ($s + ' ' + $a + ' (exit ' + $code + ')') ($o -join "`n")
            if ($a -eq '-Restrict') { Set-WitCompare '458' ('sololocal: ' + $s + ' -Restrict exit') 0 $code }
        }
    }
    Wait-Listen 4249 'some' 'sololocal: the API still listens (the null control needs a running door)'
    Wait-Listen 4251 'some' 'sololocal: Solo''s sshd still listens'
    Show-Doors 'after sololocal'
}

exit (Complete-Wit)
