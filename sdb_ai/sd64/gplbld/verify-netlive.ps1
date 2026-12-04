# verify-netlive.ps1 - the remote doors on a RUNNING SD: remote.api moves the listener with no restart (RELEASE_1.1 431) and
# remote.ssh on refuses to call ssh ON while sshd listens on this computer only by its own ListenAddress (RELEASE_1.1 453)
#
#   VerifyInstall2.ps1 -Run <token> -Only verify-netlive      ELEVATED, SDSYS signed in; ON A CLONE ONLY (C:\sdw present)
#
# Exit 0 every decisive check passed, 1 a check failed, 2 refused/VOID.
#
# 04 Dec 26 - New.  Both rows owed a run on an install: 431 "remote.api on/local/off with a client connecting, and a session that
#   stays"; 453 "remote.ssh on with a loopback ListenAddress in sshd_config shows 12758".
#
#   A0  the state before: sd.conf's API lines, who listens on 4247, the SD service's process id and start time.
#   A1  remote.api on: "The SD API is now ON."; within 20 s 4247 listens beyond loopback; a client connects to 127.0.0.1:4247
#       AND to this computer's own network address (the bind, not the firewall: a local connection is not filtered).
#   A2  remote.api local: "... now LOCAL."; 127.0.0.1 only: 127.0.0.1 connects, the network address does NOT.
#   A3  remote.api off: "... now OFF."; nothing listens on 4247; neither address connects.
#   A4  ONE SDSYS session runs DISPLAY NLMARK1, remote.api on, DISPLAY NLMARK2, remote.api off, DISPLAY NLMARK3: all three marks
#       come back - the session that moved the listener was not ended.  The SD service's process id is the same after A1-A4.
#       Disqualifiers everywhere: 10136 ("was not restarted"), 10133, 10134 ("Could not set the SD API", "was NOT changed").
#   B0  the state before: sshd_config's SHA-256, who listens on 22, every OpenSSH rule's RemoteAddress, SshInstalledBySd.
#   B1  "ListenAddress 127.0.0.1" put first in sshd_config, sshd restarted: 22 listens on 127.0.0.1 only.
#   B2  remote.ssh on: 12758 ("Remote ssh access is NOT on." ... "ListenAddress line"), NOT 10138 ("Remote ssh access is now ON.").
#   B3  CONTROL: sshd_config's own bytes put back (SHA-256 read back), sshd restarted, 22 listens as in B0; remote.ssh on now
#       says 10138 - so B2's refusal was the line, not the machine.  Then every OpenSSH rule's RemoteAddress is set back to B0's.
#
# A CLONE ONLY: it rewrites sshd_config and restarts sshd and SD's listener; it refuses where C:\sdw (clone-witness's folder) is
# not.  Everything it changes it puts back and reads back.
#
# NOT SHIPPED.  assert-current exempts every verify- script stage.py and sd.iss do not name.

$ErrorActionPreference = 'Stop'
$Gplbld = Split-Path -Parent $MyInvocation.MyCommand.Path

$id = [Security.Principal.WindowsIdentity]::GetCurrent()
if (-not (New-Object Security.Principal.WindowsPrincipal($id)).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host 'verify-netlive: refusing - not elevated; the SDSYS seat needs an elevated caller.'
    exit 2
}
if (-not (Test-Path -LiteralPath 'C:\sdw')) {
    Write-Host 'verify-netlive: refusing - C:\sdw is not here, so this is not a clone-witness clone; this step rewrites sshd_config and restarts sshd.'
    exit 2
}

$logDir = Join-Path $env:LOCALAPPDATA 'SD-verify'
if (-not (Test-Path -LiteralPath $logDir)) { $null = New-Item -ItemType Directory -Path $logDir -Force }
$log = Join-Path $logDir ('verify-netlive-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.log')
try { Start-Transcript -Path $log -Force | Out-Null } catch { }
Write-Host "transcript: $log"

$script:checks = @()
function Note($check, $expected, $got, $decisive = $true) {
    $pass = ("$expected" -eq "$got")
    $script:checks += [pscustomobject]@{
        Check = $check; Expected = $expected; Observed = $got
        Result = $(if ($pass) { 'PASS' } else { 'FAIL' }); Decisive = $(if ($decisive) { 'yes' } else { 'no' })
    }
    Write-Host ("  [{0}] {1}: expected {2}, got {3}{4}" -f $(if ($pass) { 'PASS' } else { 'FAIL' }), $check, $expected, $got,
                $(if ($decisive) { '' } else { '   (reported, not decisive)' }))
}
function Refuse($msg) { Write-Host ''; Write-Host "verify-netlive: COULD NOT RUN - $msg"; throw 'REFUSED' }
function Step($n, $m) { Write-Host ''; Write-Host "== [$n] $m" }
function Show($label, $text) {
    Write-Host "   --- $label ---"
    foreach ($l in ($text -split "`r?`n")) { if ($l.Trim()) { Write-Host "   | $l" } }
}
function Has($text, $literal) { return ($text.IndexOf($literal, [StringComparison]::Ordinal) -ge 0) }

& (Join-Path $Gplbld 'assert-current.ps1')
if ($LASTEXITCODE -ne 0) { Write-Host 'verify-netlive: COULD NOT RUN - assert-current refuses.'; exit 2 }

. (Join-Path $Gplbld 'sdsys-seat.ps1')
Assert-SdSeat -Label 'verify-netlive' | ForEach-Object { Write-Host ([string]$_) }
function Strip($t) { return ($t -replace ([char]27 + '\[[0-9]*[A-Za-z]'), '') }
function Invoke-SDSys([string[]]$commands) { return (Strip (Invoke-SdSeatText -Commands $commands -TimeoutSec 240)) }

$sdConf = Join-Path $env:ProgramData 'SD\sd.conf'
$sshCfg = Join-Path $env:ProgramData 'ssh\sshd_config'
$lan = @(Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object { $_.IPAddress -notlike '127.*' -and $_.IPAddress -notlike '169.254.*' } | ForEach-Object { $_.IPAddress }) | Select-Object -First 1
function Listen([int]$port) { return @(Get-NetTCPConnection -State Listen -LocalPort $port -ErrorAction SilentlyContinue | ForEach-Object { $_.LocalAddress } | Sort-Object -Unique) }
function Reach([string]$ip, [int]$port) {
    $c = New-Object Net.Sockets.TcpClient
    try { return ($c.ConnectAsync($ip, $port).Wait(3000) -and $c.Connected) } catch { return $false } finally { $c.Close() }
}
function Svc { $s = Get-CimInstance Win32_Service -Filter "Name='SD'"; $p = Get-Process -Id $s.ProcessId -ErrorAction SilentlyContinue
               return ('pid ' + $s.ProcessId + ' started ' + $(if ($p) { $p.StartTime.ToString('s') } else { '?' })) }
function ApiLines { if (Test-Path -LiteralPath $sdConf) { return ((@(Get-Content -LiteralPath $sdConf | Where-Object { $_ -match 'APIPORT|APILOCAL' })) -join ' / ') } else { return '(no sd.conf)' } }
function Wide([string[]]$l) { return [bool](@(@($l) | Where-Object { $_ -and ($_ -notin @('127.0.0.1', '::1')) }).Count) }
function WaitFor([int]$port, [scriptblock]$ok) {
    for ($i = 0; $i -lt 20; $i++) { $l = Listen $port; if (& $ok $l) { break }; Start-Sleep -Seconds 1 }
    Write-Host ("   waited $i s; port $port listening on: " + $(if ($l.Count) { $l -join ', ' } else { '(nothing)' }))
    return , $l
}
$bad = @('SD was not restarted', 'Could not set the SD API', 'was NOT changed')
function Clean($o) { return (@($bad | Where-Object { Has $o $_ }).Count -eq 0) }

Write-Host 'verify-netlive (RELEASE_1.1 431: A0-A4; RELEASE_1.1 453: B0-B3)'
Write-Host "  computer : $env:COMPUTERNAME   network address used: $lan"
Write-Host "  sd.conf  : $sdConf"
Write-Host "  sshd     : $sshCfg"

$exitCode = 0
$apiStart = ''
$cfgBytes = $null
$ruleAddr = @{}
try {
    if (-not $lan) { Refuse 'no IPv4 network address on this computer to test the bind against' }

    Step 'A0' 'the API before'
    $apiStart = ApiLines
    $svc0 = Svc
    Write-Host "   sd.conf: $apiStart"
    Write-Host ("   4247 listening on: " + $(if ((Listen 4247).Count) { (Listen 4247) -join ', ' } else { '(nothing)' }))
    Write-Host "   SD service: $svc0"

    Step 'A1' 'remote.api on'
    $o = Invoke-SDSys @('remote.api on'); Show 'remote.api on' $o
    Note 'A1 says "The SD API is now ON."' $true (Has $o 'The SD API is now ON.')
    Note 'A1 no restart or failure wording' $true (Clean $o)
    $l = WaitFor 4247 { param($x) Wide $x }
    Note 'A1 4247 listens beyond loopback' $true (Wide $l)
    Note 'A1 a client connects to 127.0.0.1:4247' $true (Reach '127.0.0.1' 4247)
    Note "A1 a client connects to ${lan}:4247" $true (Reach $lan 4247)

    Step 'A2' 'remote.api local'
    $o = Invoke-SDSys @('remote.api local'); Show 'remote.api local' $o
    Note 'A2 says "The SD API is now LOCAL."' $true (Has $o 'The SD API is now LOCAL.')
    Note 'A2 no restart or failure wording' $true (Clean $o)
    $l = WaitFor 4247 { param($x) $x.Count -gt 0 -and -not (Wide $x) }
    Note 'A2 4247 listens on loopback only' $true ($l.Count -gt 0 -and -not (Wide $l))
    Note 'A2 a client connects to 127.0.0.1:4247' $true (Reach '127.0.0.1' 4247)
    Note "A2 CONTROL a client does NOT connect to ${lan}:4247" $false (Reach $lan 4247)

    Step 'A3' 'remote.api off'
    $o = Invoke-SDSys @('remote.api off'); Show 'remote.api off' $o
    Note 'A3 says "The SD API is now OFF."' $true (Has $o 'The SD API is now OFF.')
    Note 'A3 no restart or failure wording' $true (Clean $o)
    $l = WaitFor 4247 { param($x) $x.Count -eq 0 }
    Note 'A3 nothing listens on 4247' 0 $l.Count
    Note 'A3 127.0.0.1:4247 does NOT connect' $false (Reach '127.0.0.1' 4247)

    Step 'A4' 'one SDSYS session moves the listener twice and goes on'
    $o = Invoke-SDSys @('DISPLAY NLMARK1', 'remote.api on', 'DISPLAY NLMARK2', 'remote.api off', 'DISPLAY NLMARK3'); Show 'one session' $o
    foreach ($m in @('NLMARK1', 'NLMARK2', 'NLMARK3')) { Note "A4 the session printed $m" $true (Has $o $m) }
    Note 'A4 the session said ON then OFF' $true ((Has $o 'The SD API is now ON.') -and (Has $o 'The SD API is now OFF.'))
    Note 'A4 no restart or failure wording' $true (Clean $o)
    $svc1 = Svc
    Write-Host "   SD service now: $svc1"
    Note 'A4 the SD service was not restarted (same process and start)' $svc0 $svc1

    Step 'B0' 'ssh before'
    if (-not (Test-Path -LiteralPath $sshCfg)) { Refuse "no $sshCfg" }
    $cfgBytes = [IO.File]::ReadAllBytes($sshCfg)
    $cfgHash = (Get-FileHash -LiteralPath $sshCfg -Algorithm SHA256).Hash
    $l22 = Listen 22
    foreach ($r in @(Get-NetFirewallRule -Direction Inbound -ErrorAction SilentlyContinue | Where-Object { $_.Name -like 'OpenSSH*' })) {
        $ruleAddr[$r.Name] = @(($r | Get-NetFirewallAddressFilter).RemoteAddress)
    }
    Write-Host "   sshd_config SHA-256 $cfgHash, $($cfgBytes.Length) bytes"
    Write-Host ("   22 listening on: " + ($l22 -join ', '))
    foreach ($k in $ruleAddr.Keys) { Write-Host ("   rule $k RemoteAddress " + ($ruleAddr[$k] -join ',')) }
    Write-Host ('   SshInstalledBySd="' + [string](Get-ItemProperty 'HKLM:\SOFTWARE\SD' -Name SshInstalledBySd -ErrorAction SilentlyContinue).SshInstalledBySd + '"')
    if ($l22.Count -eq 0) { Refuse 'nothing listens on 22 before the test' }
    if ($ruleAddr.Count -eq 0) { Refuse 'no OpenSSH firewall rule before the test' }

    Step 'B1' 'ListenAddress 127.0.0.1 put first in sshd_config; sshd restarted'
    $nl = [Text.Encoding]::ASCII.GetBytes("ListenAddress 127.0.0.1`r`n")
    [IO.File]::WriteAllBytes($sshCfg, [byte[]]($nl + $cfgBytes))
    Write-Host ('   first line now: ' + (Get-Content -LiteralPath $sshCfg -TotalCount 1))
    Restart-Service sshd
    $l = WaitFor 22 { param($x) $x.Count -gt 0 -and -not (Wide $x) }
    Note 'B1 22 listens on 127.0.0.1 only' '127.0.0.1' ($l -join ',')

    Step 'B2' 'remote.ssh on'
    $o = Invoke-SDSys @('remote.ssh on'); Show 'remote.ssh on' $o
    Note 'B2 says 12758 "Remote ssh access is NOT on."' $true (Has $o 'Remote ssh access is NOT on.')
    Note 'B2 12758 names the ListenAddress line' $true (Has $o 'by a ListenAddress line')
    Note 'B2 does NOT say "Remote ssh access is now ON."' $false (Has $o 'Remote ssh access is now ON.')

    Step 'B3' 'CONTROL: sshd_config put back, sshd restarted, remote.ssh on again'
    [IO.File]::WriteAllBytes($sshCfg, $cfgBytes)
    $back = (Get-FileHash -LiteralPath $sshCfg -Algorithm SHA256).Hash
    Note 'B3 sshd_config is its own bytes again (SHA-256)' $cfgHash $back
    Restart-Service sshd
    $l = WaitFor 22 { param($x) (($x -join ',') -eq ($l22 -join ',')) }
    Note 'B3 22 listens as before' ($l22 -join ',') ($l -join ',')
    $o = Invoke-SDSys @('remote.ssh on'); Show 'remote.ssh on (control)' $o
    Note 'B3 CONTROL says "Remote ssh access is now ON."' $true (Has $o 'Remote ssh access is now ON.')
    Note 'B3 CONTROL does NOT say "NOT on"' $false (Has $o 'Remote ssh access is NOT on.')
}
catch {
    if ("$_" -ne 'REFUSED') { Write-Host "verify-netlive: THREW - $_"; Write-Host $_.ScriptStackTrace }
    $exitCode = 2
}
finally {
    Write-Host ''
    Write-Host '== putting back what this run changed'
    if ($cfgBytes) {
        $now = [IO.File]::ReadAllBytes($sshCfg)
        if ([Convert]::ToBase64String($now) -ne [Convert]::ToBase64String($cfgBytes)) {
            [IO.File]::WriteAllBytes($sshCfg, $cfgBytes); Restart-Service sshd -ErrorAction SilentlyContinue
            Write-Host '   sshd_config put back and sshd restarted'
        }
        Write-Host ('   sshd_config SHA-256 now ' + (Get-FileHash -LiteralPath $sshCfg -Algorithm SHA256).Hash)
    }
    foreach ($k in $ruleAddr.Keys) {
        try { Set-NetFirewallRule -Name $k -RemoteAddress $ruleAddr[$k] } catch { Write-Host "   rule $k could not be set back: $_" }
        Write-Host ("   rule $k RemoteAddress now " + ((Get-NetFirewallRule -Name $k | Get-NetFirewallAddressFilter).RemoteAddress -join ','))
    }
    if ($apiStart -ne '') {
        $word = 'off'
        if ($apiStart -match '(?m)(^|/ )\s*APIPORT\s*=') { $word = $(if ($apiStart -match '(?m)(^|/ )\s*APILOCAL\s*=\s*1') { 'local' } else { 'on' }) }
        try { Show "remote.api $word (as before)" (Invoke-SDSys @("remote.api $word")) } catch { Write-Host "   remote.api $word threw: $_" }
        Write-Host "   sd.conf now: $(ApiLines)"
    }
}

Write-Host ''
$script:checks | Format-Table -AutoSize | Out-String -Width 220 | Write-Host
$failed = @($script:checks | Where-Object { $_.Decisive -eq 'yes' -and $_.Result -eq 'FAIL' })
try { Stop-Transcript | Out-Null } catch { }
if ($failed.Count -gt 0) { Write-Host "verify-netlive: FAILED - $($failed.Count) decisive check(s)."; exit 1 }
if ($exitCode -ne 0) { exit $exitCode }
if ($script:checks.Count -lt 28) { Write-Host "verify-netlive: VOID - only $($script:checks.Count) checks were made; a run that measured less is not a pass."; exit 2 }
Write-Host 'verify-netlive: PASSED - remote.api moved the listener on the running SD with no restart and no session ended; remote.ssh on said NOT on while sshd listened on this computer only, and ON once it did not.'
exit 0
