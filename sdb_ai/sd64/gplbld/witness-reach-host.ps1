# witness-reach-host.ps1 - RELEASE_1.1 458 (TEMPLATE row S21, the owner's "Measured minimum", 5 Dec 2026): is each of SD's doors
# reached from ANOTHER computer - this one - and refused when it should be.  Runs on THE HOST, never on the clone (clone-witness.ps1
# names it host-only), against a clone that clone-witness rolled back to an installed snapshot.
#
#   powershell -ExecutionPolicy Bypass -File C:\Users\dmont\SDCoreProject\SDCore4Windows\sdb_ai\sd64\gplbld\witness-reach-host.ps1 -Product Core|Solo -Budget '<why>'
#
# The clone's side is changed only through clone-witness: RunStep witness-vm-reach (coreprep/corelocal, soloprep/sololocal) and Exec
# (the network's category, the door rules' network types; as SYSTEM through the guest agent, which needs no network).  Every probe is
# made FROM HERE: a TCP connect (3 s), the ssh banner, a real ssh sign-in with WHO, a SCRAM login (scram-probe.py) with WHO.
#   Core: ssh 22 (OpenSSH, SD's door), API 4247; the account zr458 that coreprep makes (its password fetched from the clone, never shown).
#   Solo: ssh 4251 (Solo's own sshd: tester's Windows password, then the account password at SD's prompt), API 4249 as sduser.
# Phases, each after its change is read back, each beginning with the CONTROL (TCP 4999, witness-vm-reach's listener, a rule on every
# network type): a phase whose control is not reached measures nothing and says so.
#   P1  doors open, network Private      both reached: banner, sign-in + WHO, SCRAM + WHO
#   P2  doors open, network Public       both reached: banner, SCRAM
#   P3  the doors' allow rules narrowed to Private (as an administrator would, in Windows Firewall), network Public: both REFUSED
#   P4  the same rules, network Private  both reached (banner, TCP); then the rules' network types put back as they were
#   P5  the doors local (corelocal / sololocal), network Private: both REFUSED (the null control)
#   IPv6 is probed only where this host has an IPv6 route to the clone (a global address both sides); else it is said, not passed.
#   Domain: no domain controller here; Windows sets the Domain category only by authenticating to one, so it is read and flagged.
# Exit 0 every check passed, 1 a FAIL, 2 could not run or a phase measured nothing.
#
# START-HISTORY:
# 05 Dec 26  New (RELEASE_1.1 458).
# END-HISTORY

param(
    [Parameter(Mandatory = $true)][ValidateSet('Core', 'Solo')][string]$Product,
    [Parameter(Mandatory = $true)][string]$Budget,
    [int]$Id = 201
)
$ErrorActionPreference = 'Continue'
$cw = Join-Path $PSScriptRoot 'clone-witness.ps1'
$probe = Join-Path $PSScriptRoot 'scram-probe.py'
$stateDir = Join-Path $env:LOCALAPPDATA 'SD-verify\clones'
$results = New-Object System.Collections.ArrayList
function Say([string]$s) { Write-Host $s }
function Add-Result([string]$Check, [ValidateSet('PASS', 'FAIL', 'NOT-MEASURED', 'INFO')][string]$Verdict, [string]$Evidence) {
    $null = $results.Add([pscustomobject]@{ Check = $Check; Verdict = $Verdict; Evidence = $Evidence })
    Say ('  [' + $Verdict + '] RELEASE_1.1 458: ' + $Check)
    if ($Evidence) { Say ('         evidence: ' + $Evidence) }
}
function Invoke-Cw([string[]]$A) {
    Say ('  > clone-witness ' + ($A -join ' '))
    $o = @(& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $cw @A 2>&1 | ForEach-Object { [string]$_ })
    $code = $LASTEXITCODE
    foreach ($l in $o) { Say ('    | ' + $l) }
    Say ('    clone-witness exit ' + $code)
    return [pscustomobject]@{ Code = $code; Text = ($o -join "`n") }
}
# Exec of a script file (-Local), not -Command: a -Command argument through the nested powershell loses its double quotes (clone-witness,
# 4 Dec 26).  The file is written here, printed, and deleted after.
function Invoke-CloneExec([string]$Cmd) {
    $f = Join-Path $env:TEMP ('reach458-exec-' + [Guid]::NewGuid().ToString('N') + '.ps1')
    [IO.File]::WriteAllText($f, $Cmd, (New-Object Text.UTF8Encoding($false)))
    Say ('  clone script: ' + $Cmd)
    try { return (Invoke-Cw @('-Action', 'Exec', '-Id', [string]$Id, '-Local', $f, '-Budget', $Budget)) }
    finally { Remove-Item -LiteralPath $f -Force -ErrorAction SilentlyContinue }
}

# ------------------------------------------------------------------ probes (all from this host)
# One TCP connect, 3 s.  Returns 'reached', 'refused' (RST) or 'timeout' (dropped), and the first line the server sent within 3 s.
function Test-Port([string]$Ip, [int]$Port, [switch]$Banner) {
    # the address's own family: a default TcpClient is IPv4 only and could never reach an IPv6 address (Opus review)
    $c = New-Object Net.Sockets.TcpClient(([Net.IPAddress]::Parse($Ip)).AddressFamily)
    $line = ''
    try {
        $t = $c.ConnectAsync($Ip, $Port)
        if (-not $t.Wait(3000)) { return @('timeout', '') }
        if ($Banner) {
            $s = $c.GetStream(); $s.ReadTimeout = 3000
            $buf = New-Object byte[] 256
            try { $n = $s.Read($buf, 0, $buf.Length); $line = ([Text.Encoding]::ASCII.GetString($buf, 0, $n) -split "`n")[0].Trim() } catch { $line = '(no banner within 3 s)' }
        }
        return @('reached', $line)
    } catch {
        $m = $_.Exception; while ($null -ne $m.InnerException) { $m = $m.InnerException }
        if ($m.Message -match 'actively refused') { return @('refused', $m.Message) }
        return @('timeout', $m.Message)
    } finally { $c.Close() }
}
function Probe-Control([string]$Ip, [string]$Phase) {
    $r = Test-Port $Ip 4999 -Banner
    Say ('  ' + $Phase + ' control 4999: ' + $r[0] + ' ' + $r[1])
    $ok = ($r[0] -eq 'reached' -and $r[1] -eq 'SDW-458-CONTROL')
    Add-Result ($Phase + ': the control (4999) is reached first') $(if ($ok) { 'PASS' } else { 'NOT-MEASURED' }) ($r[0] + ' "' + $r[1] + '"')
    return $ok
}
function Probe-Door([string]$Ip, [int]$Port, [string]$Door, [string]$Phase, [ValidateSet('reached', 'refused')][string]$Want, [bool]$Ctl) {
    $r = Test-Port $Ip $Port -Banner:($Door -eq 'ssh')
    Say ('  ' + $Phase + ' ' + $Door + ' ' + $Port + ': ' + $r[0] + $(if ($r[1]) { ' "' + $r[1] + '"' } else { '' }))
    $got = $(if ($r[0] -eq 'reached') { 'reached' } else { 'refused' })
    $ok = ($got -eq $Want)
    if ($ok -and $Want -eq 'reached' -and $Door -eq 'ssh' -and $r[1] -notmatch '^SSH-2\.0-') { $ok = $false }
    $v = $(if (-not $Ctl) { 'NOT-MEASURED' } elseif ($ok) { 'PASS' } else { 'FAIL' })
    Add-Result ($Phase + ': ' + $Door + ' (' + $Port + ') ' + $Want + $(if ($Door -eq 'ssh' -and $Want -eq 'reached') { ', with an SSH-2.0 banner' } else { '' })) $v ($r[0] + ' ' + $r[1])
}
# A real ssh sign-in: the password by SSH_ASKPASS, SD lines on stdin.  The askpass echoes the variable by DELAYED expansion: a value
# so expanded is not parsed again, so the tester password's "^" (clone-witness New-TestPassword, not -Plain) survives; "echo %X%"
# strips it (Opus review, 5 Dec 26; clone-witness.ps1 records the same).
function Invoke-SshSignIn([string]$Ip, [int]$Port, [string]$User, [string]$WinPw, [string[]]$Lines, [string[]]$Secrets) {
    $ssh = Join-Path $env:WINDIR 'System32\OpenSSH\ssh.exe'
    $work = Join-Path $env:TEMP ('reach458-' + [Guid]::NewGuid().ToString('N'))
    $null = New-Item -ItemType Directory -Path $work
    $ask = Join-Path $work 'askpass.cmd'
    Set-Content -LiteralPath $ask -Encoding ascii -Value @('@echo off', 'setlocal EnableDelayedExpansion', 'echo(!SDREACHPW!')
    $env:SDREACHPW = $WinPw; $env:SSH_ASKPASS = $ask; $env:SSH_ASKPASS_REQUIRE = 'force'; $env:DISPLAY = 'localhost:0'
    $in = Join-Path $work 'in.txt'; $out = Join-Path $work 'out.txt'; $err = Join-Path $work 'err.txt'
    [IO.File]::WriteAllText($in, (($Lines -join "`n") + "`n"), [Text.Encoding]::ASCII)
    $a = @('-p', [string]$Port, '-o', 'StrictHostKeyChecking=no', '-o', 'UserKnownHostsFile=NUL', '-o', 'ConnectTimeout=15', '-o', 'LogLevel=ERROR',
           '-o', 'PreferredAuthentications=password,keyboard-interactive', '-o', 'NumberOfPasswordPrompts=1', ($User + '@' + $Ip), 'whoami')
    Say ('  > ' + $ssh + ' ' + ($a -join ' ') + '   [password by askpass; stdin: ' + (($Lines | ForEach-Object { $l = $_; foreach ($s in $Secrets) { if ($l -ceq $s) { $l = '<password>' } }; $l }) -join ', ') + ']')
    try {
        $p = Start-Process -FilePath $ssh -ArgumentList $a -RedirectStandardInput $in -RedirectStandardOutput $out -RedirectStandardError $err -NoNewWindow -PassThru
        if (-not $p.WaitForExit(90000)) { $null = & taskkill.exe /PID $p.Id /T /F 2>$null; Say '    the sign-in did not end within 90 s: killed' }
        $text = ([IO.File]::ReadAllText($out) + "`n" + [IO.File]::ReadAllText($err)) -replace "`r", ''
    } finally {
        Remove-Item Env:\SDREACHPW, Env:\SSH_ASKPASS, Env:\SSH_ASKPASS_REQUIRE, Env:\DISPLAY -ErrorAction SilentlyContinue
        Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
    }
    foreach ($s in $Secrets) { if ($s) { $text = [regex]::Replace($text, [regex]::Escape($s), '<password>', 'IgnoreCase') } }
    $text = $text -replace ([char]27 + '\[[0-9;?]*[A-Za-z]'), ''
    foreach ($l in ($text -split "`n")) { if ($l.Trim()) { Say ('    | ' + $l) } }
    return $text
}
function Invoke-Scram([string]$Ip, [int]$Port, [string]$User, [string]$Pw) {
    $py = (Get-Command python.exe -ErrorAction SilentlyContinue).Source
    if (-not $py -or -not (Test-Path -LiteralPath $probe)) { Say ('    scram-probe CANNOT RUN: python ' + $py + ', probe ' + $probe); return 'CANNOT RUN: no python or no scram-probe.py' }
    Say ('  > ' + $py + ' ' + $probe + ' --user ' + $User + ' --account ' + $User + ' --host ' + $Ip + ' --port ' + $Port + ' -- WHO   [SD_SCRAM_PASSWORD: not shown]')
    $psi = New-Object Diagnostics.ProcessStartInfo
    $psi.FileName = $py
    $psi.Arguments = '"' + $probe + '" --user ' + $User + ' --account ' + $User + ' --host ' + $Ip + ' --port ' + $Port + ' -- WHO'
    $psi.UseShellExecute = $false; $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true
    $psi.EnvironmentVariables['SD_SCRAM_PASSWORD'] = $Pw
    $psi.EnvironmentVariables['PYTHONIOENCODING'] = 'utf-8'
    $p = [Diagnostics.Process]::Start($psi)
    $o = $p.StandardOutput.ReadToEndAsync(); $e = $p.StandardError.ReadToEndAsync()
    if (-not $p.WaitForExit(90000)) { $null = & taskkill.exe /PID $p.Id /T /F 2>$null; Say '    scram-probe did not end within 90 s: killed' }
    $text = (($o.Result) + "`n" + ($e.Result)) -replace "`r", ''
    if ($Pw) { $text = $text.Replace($Pw, '<password>') }
    foreach ($l in ($text -split "`n")) { if ($l.Trim()) { Say ('    | ' + $l) } }
    return $text
}

# ------------------------------------------------------------------ the clone
$st = Get-Content -LiteralPath (Join-Path $stateDir ($Id.ToString() + '.json')) -Raw | ConvertFrom-Json
$ip = [string]$st.ip
Say ('witness-reach-host: product ' + $Product + ', clone ' + $Id + ' at ' + $ip + ', this host ' + ((@(Get-NetIPAddress -AddressFamily IPv4 | Where-Object { $_.IPAddress -ne '127.0.0.1' } | ForEach-Object { $_.IPAddress })) -join ', '))
Say ('budget: ' + $Budget)
if ($Product -eq 'Core') { $sshPort = 22; $apiPort = 4247; $prep = 'coreprep'; $local = 'corelocal' } else { $sshPort = 4251; $apiPort = 4249; $prep = 'soloprep'; $local = 'sololocal' }

$r = Invoke-Cw @('-Action', 'RunStep', '-Id', [string]$Id, '-Step', 'witness-vm-reach', '-Sections', $prep, '-Patch', '-Budget', $Budget)
if ($r.Code -ne 0) { Add-Result ($prep + ' on the clone (exit ' + $r.Code + ')') 'FAIL' 'its log is above'; }

# the credentials: Core's from the clone (coreprep wrote them), Solo's from the snapshot's secrets; neither is printed
$user = ''; $pw = ''; $winUser = ''; $winPw = ''; $acctPw = ''
if ($Product -eq 'Core') {
    $loc = Join-Path $stateDir ($Id.ToString() + '-reach458.json')
    Remove-Item -LiteralPath $loc -Force -ErrorAction SilentlyContinue
    $f = Invoke-Cw @('-Action', 'Fetch', '-Id', [string]$Id, '-Remote', 'C:\SD-witness\reach458.json', '-Local', $loc)
    if (Test-Path -LiteralPath $loc) {
        $j = Get-Content -LiteralPath $loc -Raw | ConvertFrom-Json
        $user = [string]$j.user; $pw = [string]$j.password; $winUser = $user; $winPw = $pw
        Remove-Item -LiteralPath $loc -Force
    }
    $null = Invoke-CloneExec "Remove-Item -LiteralPath 'C:\SD-witness\reach458.json' -Force; 'reach458.json left on the clone: ' + (Test-Path -LiteralPath 'C:\SD-witness\reach458.json')"
} else {
    $sec = @(Get-Content -LiteralPath (Join-Path $stateDir ($Id.ToString() + '.secrets')) -ErrorAction SilentlyContinue)
    $a1 = @($sec | Where-Object { $_ -like 'solo-account-password=*' }); $t1 = @($sec | Where-Object { $_ -like 'tester-password=*' })
    if ($a1.Count -eq 1 -and $t1.Count -eq 1) {
        $user = 'sduser'; $pw = $a1[0].Substring('solo-account-password='.Length); $acctPw = $pw
        $winUser = 'tester'; $winPw = $t1[0].Substring('tester-password='.Length)
    }
}
Say ('  credentials: user ' + $user + ', password ' + $(if ($pw) { $pw.Length.ToString() + ' characters' } else { 'NONE' }) + $(if ($Product -eq 'Solo') { '; ssh as Windows user ' + $winUser + ' (' + $winPw.Length + ' characters), then the account password' } else { '' }))
if (-not $pw) { Add-Result 'the credentials for the sign-ins' 'NOT-MEASURED' 'none were found; the sign-ins and SCRAM logins below cannot run' }

function Set-Category([string]$Cat) {
    $x = Invoke-CloneExec ("Get-NetConnectionProfile | Set-NetConnectionProfile -NetworkCategory $Cat; Start-Sleep -Seconds 3; " +
                           "(Get-NetConnectionProfile | ForEach-Object { 'category: ' + `$_.InterfaceAlias + ' ' + `$_.NetworkCategory }) -join '; '")
    # every network the clone has must read back as $Cat; none read is a failure, not a pass
    $cats = @([regex]::Matches($x.Text, 'category: .*? (Public|Private|DomainAuthenticated)\b') | ForEach-Object { $_.Groups[1].Value })
    $ok = ($cats.Count -gt 0) -and (@($cats | Where-Object { $_ -ne $Cat }).Count -eq 0)
    Add-Result ('the clone''s network set to ' + $Cat + ' and read back') $(if ($ok) { 'PASS' } else { 'FAIL' }) ('read back: ' + $(if ($cats.Count) { $cats -join ', ' } else { 'nothing' }))
    return $ok
}
$ruleSel = "`$rs = @(Get-NetFirewallPortFilter -Protocol TCP | Where-Object { @(`$_.LocalPort) -contains '$sshPort' -or @(`$_.LocalPort) -contains '$apiPort' } | Get-NetFirewallRule | Where-Object { `$_.Direction -eq 'Inbound' -and `$_.Action -eq 'Allow' -and `$_.Enabled -eq 'True' }); "
$saved = @()

function Phase([string]$Name, [string]$Want, [switch]$SignIn, [switch]$Scram) {
    Say ''
    Say ('##### ' + $Name)
    $ctl = Probe-Control $ip $Name
    Probe-Door $ip $sshPort 'ssh' $Name $Want $ctl
    Probe-Door $ip $apiPort 'API' $Name $Want $ctl
    if ($SignIn -and $pw) {
        $lines = $(if ($Product -eq 'Solo') { @($acctPw, 'TERM 200,9999', 'WHO', 'OFF') } else { @('TERM 200,9999', 'WHO', 'OFF') })
        $t = Invoke-SshSignIn $ip $sshPort $winUser $winPw $lines @($winPw, $acctPw, $pw)
        $okSign = ($t -match ('(?mi)^\s*\d+\s+' + [regex]::Escape($user) + '\b')) -and ($t -notmatch '(?i)Permission denied|Connection refused|timed out|not permitted')
        Add-Result ($Name + ': a real ssh sign-in from this host reaches SD as ' + $user + ' (WHO)') $(if (-not $ctl) { 'NOT-MEASURED' } elseif ($okSign) { 'PASS' } else { 'FAIL' }) 'the sign-in output above'
    }
    if ($Scram -and $pw) {
        $t = Invoke-Scram $ip $apiPort $user $pw
        # WHO's answer is "| <number> <ACCOUNT>" (scram-probe prints each output line after "| "); the header's "user : x" and the
        # echoed "> WHO" cannot take that shape
        $okScram = ($t -match 'SCRAM: server signature VERIFIED') -and ($t -match ('(?mi)^\s*\|\s*\d+\s+' + [regex]::Escape($user) + '\b')) -and
                   ($t -notmatch 'login REFUSED|MISMATCH|CANNOT RUN|: REFUSED|password FOUND IN')
        $vs = $(if (-not $ctl -or $t -match '^CANNOT RUN: no python') { 'NOT-MEASURED' } elseif ($okScram) { 'PASS' } else { 'FAIL' })
        Add-Result ($Name + ': a SCRAM login from this host as ' + $user + ' is VERIFIED and WHO answers') $vs 'the scram-probe output above'
    }
}

$c0 = Invoke-CloneExec "(Get-NetConnectionProfile | ForEach-Object { 'category: ' + `$_.InterfaceAlias + ' ' + `$_.NetworkCategory }) -join '; '"
$cat0 = @([regex]::Matches($c0.Text, 'category: .*? (Public|Private)\b') | ForEach-Object { $_.Groups[1].Value } | Select-Object -Unique)
Say ('  the clone''s network category before: ' + $(if ($cat0.Count) { $cat0 -join ', ' } else { 'not read' }) + ' (put back at the end)')
if (Set-Category 'Private') { Phase 'P1 open, Private' 'reached' -SignIn -Scram }
if (Set-Category 'Public') { Phase 'P2 open, Public' 'reached' -Scram }
# P3/P4: every enabled inbound Allow rule that names a door's port, narrowed to Private; what each was is printed and put back after P4
# name and profile separated by a TAB (a rule name may hold a space); the clone's own count must equal both counts read here
$x = Invoke-CloneExec ($ruleSel + "foreach (`$r in `$rs) { 'was: ' + `$r.Name + [char]9 + ([string]`$r.Profile -replace ', ', ','); Set-NetFirewallRule -Name `$r.Name -Profile Private; 'now: ' + `$r.Name + [char]9 + [string](Get-NetFirewallRule -Name `$r.Name).Profile }; 'rules: ' + `$rs.Count")
$saved = @([regex]::Matches($x.Text, '(?m)^was: (.+?)\t(\S+)\s*$') | ForEach-Object { [pscustomobject]@{ Name = $_.Groups[1].Value; Profile = $_.Groups[2].Value } })
Say ('  rules narrowed (to be put back after P4): ' + $(if ($saved.Count) { ($saved | ForEach-Object { $_.Name + '=' + $_.Profile }) -join ', ' } else { 'NONE' }))
$nowPriv = @([regex]::Matches($x.Text, '(?m)^now: .+?\tPrivate\s*$')).Count
$cloneCount = $(if ($x.Text -match '(?m)^rules: (\d+)') { [int]$Matches[1] } else { -1 })
Add-Result 'the doors'' allow rules narrowed to Private and read back' $(if ($saved.Count -gt 0 -and $nowPriv -eq $saved.Count -and $cloneCount -eq $saved.Count) { 'PASS' } else { 'FAIL' }) ('the clone found ' + $cloneCount + ', ' + $saved.Count + ' recorded, ' + $nowPriv + ' read back Private')
if (Set-Category 'Public') { Phase 'P3 narrowed to Private, network Public' 'refused' }
if (Set-Category 'Private') { Phase 'P4 narrowed to Private, network Private' 'reached' }
if ($saved.Count) {
    $put = ($saved | ForEach-Object { "Set-NetFirewallRule -Name '" + ($_.Name -replace "'", "''") + "' -Profile " + $_.Profile + "; 'back: " + ($_.Name -replace "'", "''") + "' + [char]9 + ([string](Get-NetFirewallRule -Name '" + ($_.Name -replace "'", "''") + "').Profile -replace ', ', ',')" }) -join '; '
    $b = Invoke-CloneExec $put
    # "Domain,Private,Public" may read back as "Any": the same thing
    $bad = @($saved | Where-Object { $want = [regex]::Escape($_.Profile); if ($_.Profile -eq 'Domain,Private,Public' -or $_.Profile -eq 'Any') { $want = '(Any|Domain,Private,Public)' }
                                     $b.Text -notmatch ('(?m)^back: ' + [regex]::Escape($_.Name) + '\t' + $want + '\s*$') })
    Add-Result 'the doors'' allow rules put back as they were and read back' $(if ($bad.Count -eq 0) { 'PASS' } else { 'FAIL' }) $(if ($bad.Count) { 'not back: ' + (($bad | ForEach-Object { $_.Name }) -join ', ') } else { [string]$saved.Count + ' rule(s)' })
}
$r = Invoke-Cw @('-Action', 'RunStep', '-Id', [string]$Id, '-Step', 'witness-vm-reach', '-Sections', $local, '-Patch', '-Budget', $Budget)
if ($r.Code -ne 0) { Add-Result ($local + ' on the clone (exit ' + $r.Code + ')') 'FAIL' 'its log is above' }
if (Set-Category 'Private') { Phase 'P5 local (the null control), network Private' 'refused' }

Say ''
Say '##### IPv6 and Domain'
$v6 = Invoke-CloneExec "(Get-NetIPAddress -AddressFamily IPv6 | ForEach-Object { 'v6: ' + `$_.IPAddress + ' ' + `$_.PrefixOrigin }) -join '; '"
$hostV6 = @(Get-NetIPAddress -AddressFamily IPv6 | Where-Object { $_.IPAddress -notmatch '^(fe80|::1)' } | ForEach-Object { $_.IPAddress })
$cloneV6 = @([regex]::Matches($v6.Text, 'v6: ([0-9a-fA-F:]+) ') | ForEach-Object { $_.Groups[1].Value } | Where-Object { $_ -notmatch '^(fe80|::1)' })
Say ('  this host''s IPv6 other than link-local and loopback: ' + $(if ($hostV6.Count) { $hostV6 -join ', ' } else { 'none' }) + '; the clone''s: ' + $(if ($cloneV6.Count) { $cloneV6 -join ', ' } else { 'none' }))
if ($hostV6.Count -and $cloneV6.Count) {
    foreach ($a in $cloneV6) { $c = Test-Port $a 4999 -Banner; Say ('  IPv6 ' + $a + ' control 4999: ' + $c[0]) }
    Add-Result 'IPv6: both have a global address; probed above (read the lines, a routed path was not assumed)' 'INFO' ''
} else {
    Add-Result ('IPv6: not measured - one side has no global IPv6 address, and this host (' + $(@(Get-NetIPAddress -AddressFamily IPv4 | Where-Object { $_.IPAddress -ne '127.0.0.1' } | ForEach-Object { $_.IPAddress }) -join ', ') + ') and the clone (' + $ip + ') are on different IPv4 subnets, so a link-local path was not assumed') 'INFO' ('host ' + $hostV6.Count + ', clone ' + $cloneV6.Count + ' global address(es)')
}
Add-Result 'Domain: no domain controller here; Windows gives the Domain category only to a network that authenticates to one, so it cannot be set and was not measured' 'INFO' ''

# put the clone back: its network category as read at the start, the control listener's task and rule removed (a Rollback follows anyway)
Say ''
Say '##### cleanup'
$cl = "Unregister-ScheduledTask -TaskName 'SDW-458-Control' -Confirm:`$false -ErrorAction SilentlyContinue; Remove-NetFirewallRule -Name 'SDW-458-Control' -ErrorAction SilentlyContinue; " +
      "'control task left: ' + [bool](Get-ScheduledTask -TaskName 'SDW-458-Control' -ErrorAction SilentlyContinue) + ', control rule left: ' + [bool](Get-NetFirewallRule -Name 'SDW-458-Control' -ErrorAction SilentlyContinue)"
$null = Invoke-CloneExec $cl
if ($cat0.Count -eq 1) { $null = Set-Category $cat0[0] } else { Say '  the category before was not one value: left Private (the round rolls back)' }

Say ''
Say ('==== SUMMARY witness-reach-host ' + $Product + ' (' + $results.Count + ' results)')
foreach ($v in @('PASS', 'FAIL', 'NOT-MEASURED', 'INFO')) { Say ('  ' + $v + ': ' + @($results | Where-Object { $_.Verdict -eq $v }).Count) }
foreach ($x in $results) { Say (('  {0,-13} {1}' -f $x.Verdict, $x.Check)) }
$fails = @($results | Where-Object { $_.Verdict -eq 'FAIL' }).Count
$nm = @($results | Where-Object { $_.Verdict -eq 'NOT-MEASURED' }).Count
$pass = @($results | Where-Object { $_.Verdict -eq 'PASS' }).Count
if ($fails) { Say ('witness-reach-host ' + $Product + ': FAILED (' + $fails + ')'); exit 1 }
if ($nm -or $pass -eq 0) { Say ('witness-reach-host ' + $Product + ': NOT MEASURED in part (' + $nm + ')'); exit 2 }
Say ('witness-reach-host ' + $Product + ': PASSED'); exit 0
