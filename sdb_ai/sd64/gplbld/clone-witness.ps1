# clone-witness.ps1 - witness SD Core for Windows on a THROWAWAY clone of the pve-test Windows 11 template, with nobody at it
#
#   powershell -ExecutionPolicy Bypass -File clone-witness.ps1 -Action New         -Id 201
#   powershell -ExecutionPolicy Bypass -File clone-witness.ps1 -Action Ssh         -Id 201 -Command 'whoami /groups'
#   powershell -ExecutionPolicy Bypass -File clone-witness.ps1 -Action Put         -Id 201 -Local <file> -Remote 'C:\sdw\x'
#   powershell -ExecutionPolicy Bypass -File clone-witness.ps1 -Action Get         -Id 201 -Remote 'C:\sdw\x' -Local <file>
#   powershell -ExecutionPolicy Bypass -File clone-witness.ps1 -Action InstallCore -Id 201 -Installer <sd-setup.exe> [-Tasks '...']
#   powershell -ExecutionPolicy Bypass -File clone-witness.ps1 -Action Remove      -Id 201
#   powershell -ExecutionPolicy Bypass -File clone-witness.ps1 -Action List
#
# WHY.  The owner, 3 Dec 2026: "this witnessing thing is painful on windows, can windows be modified in any way to make witnessing
# more of an automated procedure as on linux" and "anything you can do to make the testing and witness as easy as linux, do so".
# Linux witnesses on pve-test clones; this is the Windows half, on the template the HomeLab desk made for it (9004 tpl-win11-eval,
# local administrator `tester`, ssh key sign-in; P:\HomeLab\docs\pve-test-for-agents.md).  An administrator's ssh session on
# Windows carries the FULL token, so nothing here meets a UAC prompt; the silent install (sd.iss, an answer file - owner, 3 Dec:
# "override the silent install decision"; "Answer file") means nobody has to be at the wizard.
#
# RULES IT KEEPS (the guide's):  only VMIDs 200-299 and the `testing` pool; clones are linked (full=0) and deleted after the run;
# the token is read from %USERPROFILE%\.config\pve-test\sdcore-windows.token and NEVER printed; the template is cloned, never
# changed.  The clone's test passwords are generated here for that clone, kept in %LOCALAPPDATA%\SD-verify\clones\<id>.secrets
# (this user only) and never printed or committed; the answer file is written next to them, copied in, and deleted here at once.
#
# EVERY STEP PRINTS WHAT IT SENT AND WHAT CAME BACK (CLAUDE.md, an instrument shows what it did), and a step that cannot confirm
# its effect fails (exit 1); a refused input exits 2.
#
# START-HISTORY:
# 03 Dec 26  New: the owner's two requests above.
# END-HISTORY

param(
    [ValidateSet('New', 'Ready', 'Ssh', 'Exec', 'Put', 'Get', 'InstallCore', 'Remove', 'List')] [string] $Action = 'List',
    [int]    $Id = 0,
    [string] $Command = '',
    [string] $Local = '',
    [string] $Remote = '',
    [string] $Installer = '',
    [string] $Tasks = ''
)

$ErrorActionPreference = 'Stop'
$Api      = 'https://192.168.0.3:8006/api2/json'
$Node     = 'pve-test'
$Template = 9004
$TokenFile = Join-Path $env:USERPROFILE '.config\pve-test\sdcore-windows.token'
$KeyFile   = Join-Path $env:USERPROFILE '.ssh\id_ed25519'
$StateDir  = Join-Path $env:LOCALAPPDATA 'SD-verify\clones'
$Curl = Join-Path $env:SystemRoot 'System32\curl.exe'
# The OpenSSH client: Windows' own (System32\OpenSSH) or the MSI's (Program Files\OpenSSH), whichever is there, in that order.
$sshDirs = @((Join-Path $env:SystemRoot 'System32\OpenSSH'), (Join-Path $env:ProgramFiles 'OpenSSH'))
$Ssh = @($sshDirs | ForEach-Object { Join-Path $_ 'ssh.exe' } | Where-Object { Test-Path -LiteralPath $_ })[0]
$Scp = @($sshDirs | ForEach-Object { Join-Path $_ 'scp.exe' } | Where-Object { Test-Path -LiteralPath $_ })[0]
if (-not $Ssh -or -not $Scp) { Write-Output ('clone-witness: REFUSED - no ssh.exe and scp.exe in ' + ($sshDirs -join ' or ')); exit 2 }

function Say($m) { Write-Output ('clone-witness: ' + $m) }
function Refuse($m) { Say ('REFUSED - ' + $m); exit 2 }
function Fail($m) { Say ('FAILED - ' + $m); exit 1 }

if (-not (Test-Path -LiteralPath $StateDir)) { $null = New-Item -ItemType Directory -Path $StateDir -Force }
foreach ($f in @($Curl, $Ssh, $Scp)) { if (-not (Test-Path -LiteralPath $f)) { Refuse ('missing ' + $f) } }
if (-not (Test-Path -LiteralPath $TokenFile)) { Refuse ('no token at ' + $TokenFile) }
$Token = (Get-Content -LiteralPath $TokenFile -TotalCount 1).Trim()
if ($Action -ne 'List' -and ($Id -lt 200 -or $Id -gt 299)) { Refuse ('-Id ' + $Id + ' is outside this agent''s range 200-299') }

# One API call.  $Form: a hashtable sent as form fields (url-encoded); the answer's "data" is returned.  The token goes in a header
# file, not on the command line, so the process list never shows it.
function Invoke-Pve([string] $Method, [string] $Path, [hashtable] $Form = @{}) {
    $hdr = Join-Path $StateDir ('hdr-' + [guid]::NewGuid().ToString('N') + '.txt')
    try {
        [IO.File]::WriteAllText($hdr, ('Authorization: PVEAPIToken=' + $Token))
        $a = @('-sk', '-X', $Method, '-H', ('@' + $hdr), '-w', '\n%{http_code}')
        # a list value is sent as the same field repeated (agent/exec's command array)
        foreach ($k in $Form.Keys) { foreach ($v in @($Form[$k])) { $a += @('--data-urlencode', ($k + '=' + $v)) } }
        $a += ($Api + $Path)
        $raw = (Invoke-Native $Curl $a)[1]
    } finally { Remove-Item -LiteralPath $hdr -Force -ErrorAction SilentlyContinue }
    $lines = $raw.TrimEnd() -split "`n"
    $code = $lines[-1].Trim()
    $body = ($lines[0..([Math]::Max(0, $lines.Count - 2))] -join "`n")
    if ($code -notmatch '^2') {
        $why = $Method + ' ' + $Path + ' answered HTTP ' + $code + ': ' + $body.Substring(0, [Math]::Min(300, $body.Length))
        # 4 Dec 26: while a clone reboots its guest agent answers 500 "not running"; a caller that waits retries on a throw
        if ($script:PveSoft) { throw $why }
        Fail $why
    }
    try { return (ConvertFrom-Json $body).data } catch { return $body }
}

function Wait-Task([string] $Upid, [string] $What) {
    $enc = [uri]::EscapeDataString($Upid)
    for ($i = 0; $i -lt 180; $i++) {
        $s = Invoke-Pve 'GET' ('/nodes/' + $Node + '/tasks/' + $enc + '/status')
        if ($s.status -eq 'stopped') {
            if ($s.exitstatus -ne 'OK') { Fail ($What + ': task ended ' + $s.exitstatus) }
            Say ($What + ': task OK')
            return
        }
        Start-Sleep -Seconds 2
    }
    Fail ($What + ': task still running after 6 minutes')
}

function Get-StatePath { return (Join-Path $StateDir ($Id.ToString() + '.json')) }
function Get-Ip {
    $p = Get-StatePath
    if (-not (Test-Path -LiteralPath $p)) { Refuse ('no clone ' + $Id + ' made by this script (no ' + $p + ')') }
    return (Get-Content -LiteralPath $p -Raw | ConvertFrom-Json).ip
}
function Get-SshArgs([string] $Ip) {
    $kh = Join-Path $StateDir ($Id.ToString() + '.known_hosts')
    return @('-i', $KeyFile, '-o', 'BatchMode=yes', '-o', 'StrictHostKeyChecking=accept-new', '-o', ('UserKnownHostsFile=' + $kh),
             '-o', 'ConnectTimeout=10')
}
# A native command's stderr under 'Stop' is a TERMINATING error (ssh's "Permanently added ... to the list of known hosts" ended the
# first run of this script, 3 Dec 26): every native call goes through here, with 'Continue' for that call only.
function Invoke-Native([string] $Exe, [string[]] $NativeArgs) {
    $keep = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $out = (& $Exe @NativeArgs 2>&1 | ForEach-Object { [string]$_ }) -join "`n"
        return @($LASTEXITCODE, $out)
    } finally { $ErrorActionPreference = $keep }
}
function Invoke-CloneSsh([string] $Ip, [string] $Cmd) {
    return (Invoke-Native $Ssh ((Get-SshArgs $Ip) + @(('tester@' + $Ip), $Cmd)))
}
# PowerShell on the clone THROUGH THE GUEST AGENT, as SYSTEM: works whatever SD did to ssh (see -Action Exec).  @(exitcode, output).
function Invoke-AgentExec([string] $Cmd, [int] $WaitSec = 600) {
    $enc = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($Cmd))
    $r = Invoke-Pve 'POST' ('/nodes/' + $Node + '/qemu/' + $Id + '/agent/exec') @{
             command = @('powershell.exe', '-NoProfile', '-NonInteractive', '-EncodedCommand', $enc) }
    if (-not $r.pid) { $why = 'agent exec gave no pid: ' + ($r | ConvertTo-Json -Compress); if ($script:PveSoft) { throw $why }; Fail $why }
    for ($i = 0; $i -lt ($WaitSec / 2); $i++) {
        Start-Sleep -Seconds 2
        $s = Invoke-Pve 'GET' ('/nodes/' + $Node + '/qemu/' + $Id + '/agent/exec-status?pid=' + $r.pid)
        if ($s.exited) {
            # stderr carries PowerShell's CLIXML progress records; only a real error line is kept
            $err = (([string]$s.'err-data') -split "`n" | Where-Object { $_ -notmatch 'CLIXML|<Objs|^\s*$' }) -join "`n"
            return @([int]$s.exitcode, (([string]$s.'out-data').TrimEnd() + $(if ($err) { "`nstderr: " + $err } else { '' })))
        }
    }
    Fail ('agent exec still running after ' + $WaitSec + ' s: ' + $Cmd)
}

switch ($Action) {
    'List' {
        $pool = Invoke-Pve 'GET' '/pools/testing'
        $mine = @($pool.members | Where-Object { $_.vmid -ge 200 -and $_.vmid -le 299 })
        Say ('testing pool: ' + @($pool.members).Count + ' member(s); in 200-299: ' + $mine.Count)
        foreach ($m in $mine) { Say ('  ' + $m.vmid + '  ' + $m.name + '  ' + $m.status) }
    }
    'New' {
        Say ('cloning template ' + $Template + ' to ' + $Id + ' (linked, pool testing)')
        $up = Invoke-Pve 'POST' ('/nodes/' + $Node + '/qemu/' + $Template + '/clone') @{ newid = $Id; name = ('sdcw-' + $Id); pool = 'testing'; full = 0 }
        Wait-Task $up 'clone'
        $up = Invoke-Pve 'POST' ('/nodes/' + $Node + '/qemu/' + $Id + '/status/start')
        Wait-Task $up 'start'
        $ip = ''
        for ($i = 0; $i -lt 60 -and $ip -eq ''; $i++) {
            Start-Sleep -Seconds 5
            try {
                $hdr = Join-Path $StateDir ('hdr-' + [guid]::NewGuid().ToString('N') + '.txt')
                [IO.File]::WriteAllText($hdr, ('Authorization: PVEAPIToken=' + $Token))
                $raw = (Invoke-Native $Curl @('-sk', '-H', ('@' + $hdr), ($Api + '/nodes/' + $Node + '/qemu/' + $Id + '/agent/network-get-interfaces')))[1]
                Remove-Item -LiteralPath $hdr -Force -ErrorAction SilentlyContinue
                $r = (ConvertFrom-Json $raw).data.result
                foreach ($if in @($r)) { foreach ($a in @($if.'ip-addresses')) { if ($a.'ip-address' -like '10.10.10.*') { $ip = $a.'ip-address' } } }
            } catch { }
        }
        if ($ip -eq '') { Fail 'the guest agent gave no 10.10.10.x address in 5 minutes' }
        Say ('clone ' + $Id + ' is at ' + $ip)
        # my key into administrators_authorized_keys, appended to what the template has
        $akf = 'C:\ProgramData\ssh\administrators_authorized_keys'
        $cur = Invoke-Pve 'GET' ('/nodes/' + $Node + '/qemu/' + $Id + '/agent/file-read?file=' + [uri]::EscapeDataString($akf))
        $pub = (Get-Content -LiteralPath ($KeyFile + '.pub') -Raw).Trim()
        $text = ([string]$cur.content).TrimEnd("`r", "`n") + "`r`n" + $pub + "`r`n"
        $null = Invoke-Pve 'POST' ('/nodes/' + $Node + '/qemu/' + $Id + '/agent/file-write') @{ file = $akf; content = $text }
        $back = Invoke-Pve 'GET' ('/nodes/' + $Node + '/qemu/' + $Id + '/agent/file-read?file=' + [uri]::EscapeDataString($akf))
        if (-not ([string]$back.content).Contains($pub)) { Fail 'my key is not in administrators_authorized_keys after writing it' }
        Say 'my key is in the clone''s administrators_authorized_keys (read back)'
        @{ id = $Id; ip = $ip; made = (Get-Date -Format s) } | ConvertTo-Json | Set-Content -LiteralPath (Get-StatePath) -Encoding ASCII
        & $PSCommandPath -Action Ready -Id $Id
        exit $LASTEXITCODE
    }
    'Ready' {
        # the steps after the clone exists: ssh answers as tester, the session is elevated, the evaluation license is activated
        $ip = Get-Ip
        $ok = $false
        for ($i = 0; $i -lt 30 -and -not $ok; $i++) {
            $r = Invoke-CloneSsh $ip 'whoami'
            if ($r[0] -eq 0 -and $r[1] -match '\\tester\s*$') { $ok = $true; Say ('ssh answers: ' + $r[1].Trim()) } else { Start-Sleep -Seconds 10 }
        }
        if (-not $ok) { Fail 'ssh as tester did not answer in 5 minutes' }
        $r = Invoke-CloneSsh $ip '(New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)'
        Say ('elevated over ssh: ' + $r[1].Trim())
        if ($r[1].Trim() -ne 'True') { Fail 'the ssh session is not elevated' }
        $r = Invoke-CloneSsh $ip 'cscript //nologo C:\Windows\System32\slmgr.vbs /ato'
        Say ('license activation: exit ' + $r[0])
        Say ('clone ' + $Id + ' ready at ' + $ip)
    }
    'Ssh' {
        if ($Command -eq '') { Refuse 'no -Command' }
        $ip = Get-Ip
        Say ('ssh tester@' + $ip + ': ' + $Command)
        $r = Invoke-CloneSsh $ip $Command
        Write-Output $r[1]
        Say ('exit ' + $r[0])
        exit $r[0]
    }
    'Exec' {
        # 03 Dec 26 - THROUGH THE GUEST AGENT, NOT ssh, AS SYSTEM.  SD's install restricts ssh sign-in (its route groups), and the
        # first silent install on clone 201 measured that: setup exit 0, then "Permission denied" for tester.  The agent does not
        # depend on sshd, so it reads a clone whatever SD did to ssh.  -Command is PowerShell, passed base64 (-EncodedCommand).
        if ($Command -eq '') { Refuse 'no -Command' }
        Say ('agent exec (SYSTEM): ' + $Command)
        $r = Invoke-AgentExec $Command
        Write-Output $r[1]
        Say ('exit ' + $r[0])
        exit $r[0]
    }
    'Put' {
        if ($Local -eq '' -or $Remote -eq '') { Refuse 'Put needs -Local and -Remote' }
        $ip = Get-Ip
        $null = Invoke-CloneSsh $ip ('New-Item -ItemType Directory -Force -Path (Split-Path -Parent ''' + $Remote + ''') | Out-Null')
        $a = (Get-SshArgs $ip) + @($Local, ('tester@' + $ip + ':' + ($Remote -replace '\\', '/')))
        $sr = Invoke-Native $Scp $a
        if ($sr[1] -ne '') { Say ('scp: ' + $sr[1]) }
        if ($sr[0] -ne 0) { Fail ('scp exit ' + $sr[0]) }
        $r = Invoke-CloneSsh $ip ('(Get-Item -LiteralPath ''' + $Remote + ''').Length')
        Say ('put ' + $Local + ' (' + (Get-Item -LiteralPath $Local).Length + ' bytes) -> ' + $Remote + ' (' + $r[1].Trim() + ' bytes there)')
        if ($r[1].Trim() -ne [string](Get-Item -LiteralPath $Local).Length) { Fail 'the sizes differ' }
    }
    'Get' {
        if ($Local -eq '' -or $Remote -eq '') { Refuse 'Get needs -Remote and -Local' }
        $ip = Get-Ip
        $a = (Get-SshArgs $ip) + @(('tester@' + $ip + ':' + ($Remote -replace '\\', '/')), $Local)
        $sr = Invoke-Native $Scp $a
        if ($sr[1] -ne '') { Say ('scp: ' + $sr[1]) }
        if ($sr[0] -ne 0) { Fail ('scp exit ' + $sr[0]) }
        Say ('got ' + $Remote + ' -> ' + $Local + ' (' + (Get-Item -LiteralPath $Local).Length + ' bytes)')
    }
    'InstallCore' {
        if ($Installer -eq '' -or -not (Test-Path -LiteralPath $Installer)) { Refuse ('-Installer not found: ' + $Installer) }
        $ip = Get-Ip
        # three test passwords for THIS clone, kept beside its state (never printed), and an answer file made from them
        function New-TestPassword {
            $sets = @('abcdefghijkmnpqrstuvwxyz', 'ABCDEFGHJKLMNPQRSTUVWXYZ', '23456789', '!#%+-=?@^_')
            $rng = New-Object Security.Cryptography.RNGCryptoServiceProvider
            $b = New-Object byte[] 1
            $pick = { param($s) $rng.GetBytes($b); $s[$b[0] % $s.Length] }
            $chars = @(); foreach ($s in $sets) { $chars += (& $pick $s); $chars += (& $pick $s); $chars += (& $pick $s) }
            $all = -join $sets
            for ($i = 0; $i -lt 6; $i++) { $chars += (& $pick $all) }
            return (-join ($chars | Sort-Object { Get-Random }))
        }
        $sec = Join-Path $StateDir ($Id.ToString() + '.secrets')
        $pw = @{ 'sdsys-password' = (New-TestPassword); 'sdsys-sd-password' = (New-TestPassword); 'account-password' = (New-TestPassword) }
        ($pw.GetEnumerator() | ForEach-Object { $_.Key + '=' + $_.Value }) | Set-Content -LiteralPath $sec -Encoding ASCII
        Say ('test passwords for clone ' + $Id + ' kept in ' + $sec + ' (not shown)')
        $ans = Join-Path $StateDir ($Id.ToString() + '-sd-setup.conf')
        Copy-Item -LiteralPath $sec -Destination $ans -Force
        $dir = 'C:\sdw'
        $exeName = Split-Path -Leaf $Installer
        try {
            & $PSCommandPath -Action Put -Id $Id -Local $Installer -Remote ($dir + '\' + $exeName)
            if ($LASTEXITCODE -ne 0) { Fail 'copying the installer failed' }
            & $PSCommandPath -Action Put -Id $Id -Local $ans -Remote ($dir + '\sd-setup.conf')
            if ($LASTEXITCODE -ne 0) { Fail 'copying the answer file failed' }
        } finally {
            Remove-Item -LiteralPath $ans -Force -ErrorAction SilentlyContinue
            Say ('local answer file deleted: ' + (-not (Test-Path -LiteralPath $ans)))
        }
        # 03 Dec 26 - FROM A SIGNED-IN DESKTOP, NOT FROM ssh.  The first silent install ran setup from tester's ssh session: SD
        # grants administration only to an elevated process ON A DESKTOP (kernel.c 345-393, the owner's 5 Sep ruling), so every
        # internal SDSYS session the installer opens was refused 10002 and the accounts were never set up.  So, as a person would:
        # tester gets a generated password and signs in by itself after a reboot, and a task at that sign-in runs setup with the
        # highest run level on that desktop.  The task script then turns the automatic sign-in off again and removes itself.
        # The password reaches the clone in a script file (scp), never on a command line; that file deletes itself.
        $taskArg = if ($Tasks -ne '') { ' /TASKS="' + $Tasks + '"' } else { '' }
        $testerPw = New-TestPassword
        Add-Content -LiteralPath $sec -Value ('tester-password=' + $testerPw) -Encoding ASCII
        $wlKey = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon'
        $runPs = @(
            "`$log = '$dir\run-install.log'",
            # the task fires at EVERY sign-in, and ForceAutoLogon may sign in more than once: setup runs once
            "if (Test-Path -LiteralPath `$log) { ('again at ' + (Get-Date -Format s) + ', setup not run twice') | Add-Content `$log; exit 0 }",
            "`$me = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())",
            "('start ' + (Get-Date -Format s) + ' user=' + `$env:USERNAME + ' session=' + (Get-Process -Id `$PID).SessionId + ' elevated=' + `$me.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) | Set-Content `$log",
            "`$p = Start-Process -FilePath '$dir\$exeName' -ArgumentList '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /LOG=`"$dir\setup.log`"$taskArg' -Wait -PassThru",
            "('setup exit ' + `$p.ExitCode) | Add-Content `$log",
            "Set-ItemProperty -Path '$wlKey' -Name AutoAdminLogon -Value '0'",
            "Set-ItemProperty -Path '$wlKey' -Name ForceAutoLogon -Value '0'",
            "Remove-ItemProperty -Path '$wlKey' -Name DefaultPassword -ErrorAction SilentlyContinue",
            "Unregister-ScheduledTask -TaskName 'sdw-run' -Confirm:`$false",
            "('done ' + (Get-Date -Format s)) | Add-Content `$log"
        ) -join "`r`n"
        $setupPs = @(
            "`$pw = '$testerPw'",
            "Set-LocalUser -Name tester -Password (ConvertTo-SecureString `$pw -AsPlainText -Force)",
            # 4 Dec 26 - the HomeLab desk's fix (homelab-mail 20261204-082220, tested on its clone 190): the template's sysprep
            # answer file signs tester in once at the clone's first boot and leaves AutoLogonCount behind; with it, Winlogon cut
            # this sign-in short and cleared AutoAdminLogon (clone 201, 3 Dec).  Removed first, every clone of the current 9004.
            "Remove-ItemProperty -Path '$wlKey' -Name AutoLogonCount -ErrorAction SilentlyContinue",
            "Remove-ItemProperty -Path '$wlKey' -Name AutoLogonChecked -ErrorAction SilentlyContinue",
            "Set-ItemProperty -Path '$wlKey' -Name AutoAdminLogon -Value '1'",
            "Set-ItemProperty -Path '$wlKey' -Name DefaultUserName -Value 'tester'",
            "Set-ItemProperty -Path '$wlKey' -Name DefaultDomainName -Value `$env:COMPUTERNAME",
            "Set-ItemProperty -Path '$wlKey' -Name DefaultPassword -Value `$pw",
            "`$a = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument '-NoProfile -ExecutionPolicy Bypass -File $dir\run-install.ps1'",
            # two minutes after the sign-in: at +7 s setup's first net.exe failed to start (0xc0000142, an "Application Error"
            # popup; clone 201, 3 Dec 26) while the new desktop session was still starting, and setup stopped there
            "`$t = New-ScheduledTaskTrigger -AtLogOn -User (`$env:COMPUTERNAME + '\tester'); `$t.Delay = 'PT2M'",
            "`$pr = New-ScheduledTaskPrincipal -UserId (`$env:COMPUTERNAME + '\tester') -LogonType Interactive -RunLevel Highest",
            "Register-ScheduledTask -TaskName 'sdw-run' -Action `$a -Trigger `$t -Principal `$pr -Force | Out-Null",
            "Remove-Item -LiteralPath `$PSCommandPath -Force",
            "'automatic sign-in for tester and task sdw-run set; this script deleted: ' + (-not (Test-Path -LiteralPath `$PSCommandPath))"
        ) -join "`r`n"
        $runLocal = Join-Path $StateDir ($Id.ToString() + '-run-install.ps1')
        $setLocal = Join-Path $StateDir ($Id.ToString() + '-setup-autologon.ps1')
        try {
            [IO.File]::WriteAllText($runLocal, $runPs, [Text.Encoding]::ASCII)
            [IO.File]::WriteAllText($setLocal, $setupPs, [Text.Encoding]::ASCII)
            & $PSCommandPath -Action Put -Id $Id -Local $runLocal -Remote ($dir + '\run-install.ps1')
            if ($LASTEXITCODE -ne 0) { Fail 'copying run-install.ps1 failed' }
            & $PSCommandPath -Action Put -Id $Id -Local $setLocal -Remote ($dir + '\setup-autologon.ps1')
            if ($LASTEXITCODE -ne 0) { Fail 'copying setup-autologon.ps1 failed' }
        } finally {
            Remove-Item -LiteralPath $runLocal, $setLocal -Force -ErrorAction SilentlyContinue
        }
        $r = Invoke-CloneSsh $ip ('powershell -NoProfile -ExecutionPolicy Bypass -File ' + $dir + '\setup-autologon.ps1')
        Say ('setup-autologon: ' + $r[1].Trim())
        if ($r[1] -notmatch 'this script deleted: True') { Fail 'the automatic sign-in was not set up' }
        Say 'rebooting the clone; tester signs in by itself and the task runs setup on that desktop'
        $null = Invoke-CloneSsh $ip 'Restart-Computer -Force'
        Start-Sleep -Seconds 60
        # 4 Dec 26 - MEASURED ON CLONE 201: the first automatic sign-in after tester's password is changed is signed out by the
        # session ~8 s in (4647) and Windows clears AutoAdminLogon/DefaultUserName (DefaultPassword stays); the next boot's
        # sign-in holds.  So: if after 150 s of uptime setup has not started and nobody is signed in, the sign-in is re-armed
        # (no password sent: the stored one survives) and the clone rebooted - at most twice.  Each re-arm is printed.
        $script:PveSoft = $true
        $done = $false
        $rearms = 0
        $rearm = "`$w='HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon'; Remove-ItemProperty `$w -Name AutoLogonCount -ErrorAction SilentlyContinue; " +
                 "Set-ItemProperty `$w -Name AutoAdminLogon -Value '1'; Set-ItemProperty `$w -Name DefaultUserName -Value 'tester'; " +
                 "Set-ItemProperty `$w -Name DefaultDomainName -Value `$env:COMPUTERNAME; Restart-Computer -Force"
        for ($i = 0; $i -lt 70 -and -not $done; $i++) {
            try {
                $r = Invoke-AgentExec ("'up ' + [int]((Get-Date) - (Get-CimInstance Win32_OperatingSystem).LastBootUpTime).TotalSeconds; " +
                                       "'desktop ' + [bool](Get-Process explorer -ErrorAction SilentlyContinue); " +
                                       "Get-Content -LiteralPath '" + $dir + "\run-install.log' -ErrorAction SilentlyContinue") 60
                if ($r[1] -match '(?m)^done ') { $done = $true; Write-Output $r[1]; break }
                $up = 0; if ($r[1] -match '(?m)^up (\d+)') { $up = [int]$Matches[1] }
                if (($r[1] -notmatch '(?m)^start ') -and ($r[1] -match 'desktop False') -and ($up -gt 150)) {
                    if ($rearms -ge 2) { Fail 'nobody signed in after two re-armed reboots' }
                    $rearms++
                    Say ('nobody signed in ' + $up + ' s after boot and setup not started: re-arming the automatic sign-in, reboot ' + $rearms)
                    try { $null = Invoke-AgentExec $rearm 30 } catch { }
                    Start-Sleep -Seconds 60
                    continue
                }
                Start-Sleep -Seconds 20
            } catch { Start-Sleep -Seconds 20 }
        }
        $script:PveSoft = $false
        if (-not $done) { Fail 'run-install.log never said done in 20 minutes' }
        $r = Invoke-AgentExec ("'answer file still there: ' + (Test-Path '$dir\sd-setup.conf'); " +
                               "Select-String -LiteralPath '$dir\setup.log' -Pattern 'SD: silent install|refusing|exited [1-9]' | ForEach-Object { `$_.Line.Substring(24) }; " +
                               "'--- finish-install-silent.log'; Get-Content 'C:\ProgramData\SD\finish-install-silent.log' -ErrorAction SilentlyContinue | " +
                               "Where-Object { `$_ -match 'answer|password|exit|ERROR|silent' }")
        Write-Output $r[1]
        if ($r[1] -notmatch 'answer file still there: False') { Fail 'the answer file is still on the clone' }
        if ($r[1] -notmatch 'silent install done') { Fail 'finish-install did not finish (its log above)' }
        # 4 Dec 26: "done" is not enough - clone 201 finished with both SD passwords unset; each password is required by its line
        foreach ($want in @('SDSYS Windows password: set from the answer file', 'SDSYS SD Core password: set from the answer file',
                            'tester SD Core password: set from the answer file')) {
            if ($r[1] -notmatch [regex]::Escape($want)) { Fail ('finish-install''s log does not say: ' + $want) }
        }
        if ($r[1] -match 'a password step FAILED|ERROR:') { Fail 'finish-install reported a failed step (its log above)' }
        Say 'install done: answer file deleted, three passwords set, the check ran'
    }
    'Remove' {
        Say ('stopping and destroying clone ' + $Id)
        try { $up = Invoke-Pve 'POST' ('/nodes/' + $Node + '/qemu/' + $Id + '/status/stop'); Wait-Task $up 'stop' } catch { Say 'stop: not running or not there' }
        $up = Invoke-Pve 'DELETE' ('/nodes/' + $Node + '/qemu/' + $Id + '?purge=1&destroy-unreferenced-disks=1')
        Wait-Task $up 'destroy'
        foreach ($f in @((Get-StatePath), (Join-Path $StateDir ($Id.ToString() + '.secrets')), (Join-Path $StateDir ($Id.ToString() + '.known_hosts')))) {
            Remove-Item -LiteralPath $f -Force -ErrorAction SilentlyContinue
        }
        Say ('clone ' + $Id + ' destroyed; its state and test passwords deleted here')
    }
}
exit 0
