# remove-ssh.ps1 - take the Windows OpenSSH SERVER capability off this machine.
# PRE_RELEASE_FIXES 78.
#
#   powershell -ExecutionPolicy Bypass -File remove-ssh.ps1 -Show     report, change nothing
#   powershell -ExecutionPolicy Bypass -File remove-ssh.ps1           remove the capability
#
# Exit 0 removal staged behind a restart (see the restart note below), 1 the removal
# failed, 2 the question could not be answered or there was nothing to remove, 3 removed
# AT ONCE (the OpenSSH MSI's server by msiexec /x - RELEASE_1.1 121 - or the capability
# when Windows needed no restart - RELEASE_1.1 399), 4 the capability was removed and the
# OpenSSH MSI's server beside it was kept, its sshd service put back exactly as it was,
# 5 the capability was removed (or staged) but the MSI's sshd service is not back as it
# was (RELEASE_1.1 399; SSHSRVR shows 12991 for 4 and 12990 for 5).
#
# 28 Nov 26 - RELEASE_1.1 399.  BOTH SERVERS ON ONE MACHINE, AND THE CAPABILITY TAKES THE
# MSI'S SERVICE WITH IT.  Windows Update (KB5132061) completed the OpenSSH.Server capability
# on a machine whose server came from the OpenSSH MSI: two sshd.exe, one sshd service, the
# MSI's.  Removing the capability (owner: "remove the capability, keep the MSI") removed
# System32\OpenSSH AND deleted the sshd service although it pointed at Program Files
# (measured on ACEVM: "after sshd.exe=False service=ABSENT", port 22 dark).  msiexec /fa
# re-created the service but without RequiredPrivileges (its SetPrivilegesOnSshd action is
# skipped on a repair) and re-wrote the MSI's firewall rule open to any address.  So, when
# the sshd service is the MSI's, this script records the service first (every registry
# value and the security descriptor), removes the capability, puts the service back with
# New-Service and sc.exe, and compares every value with the record before it says kept.
#
# THE MIRROR OF install-ssh.ps1, and it uses the same capability name -
# OpenSSH.Server~~~~0.0.1.0.  The CLIENT capability is a different one and is
# NOT touched: ssh.exe, scp.exe and sftp.exe stay, because removing the server
# is about who can reach THIS machine, not about reaching others from it.
#
# ***THE REMOVAL IS STAGED BEHIND A REBOOT, AND SAYING SO IS MOST OF THIS
# SCRIPT'S JOB.***  Measured on the development host 30 Aug 2026: after
# Remove-WindowsCapability reported success, sshd.exe was STILL on disk, the
# sshd service was STILL Running/Automatic, the registry key was still there and
# RebootPending was True.  An administrator who runs this, sees ssh still
# working and reports a bug is the predictable outcome of not saying it - and
# the wizard read the machine correctly on exactly this state the same day.
#
# ***AND IT LEAVES C:\ProgramData\ssh BEHIND, WHICH IS A TRAP WITH TEETH.***
# Windows does not remove that directory with the capability, so sshd_config
# survives while sshd_config_default (which ships WITH the capability) does not.
# ssh-preflight.ps1 then takes its middle branch - "SD compares this computer's
# ssh configuration against the copy Windows ships, and that copy is missing" -
# and REFUSES THE NEXT SD INSTALL.  Measured 30 Aug 2026 by reading that
# script's three branches.  This one reports the directory so the administrator
# can decide; it does NOT delete it, because host keys live there and deleting
# them makes every client that knows this machine warn on the next connection.
#
# WHAT IT DOES NOT DO: it does not check whether SD accounts still need ssh.
# That is the caller's business and SSHSRVR does it, because the account
# register is SD's to read and this script has no session to read it with.
#
# 24 Sep 26 - dism.exe, NOT Get-/Remove-WindowsCapability.  RELEASE_1.1 109:
# on the owner's test machine the cmdlets threw "Class not registered" while
# dism.exe worked.  dism-capability.ps1, shared with install-ssh.ps1, holds why.
# Exit codes are unchanged; a dism failure also prints dism's own lines.

param(
    [switch]$Show
)

$ErrorActionPreference = 'Stop'

$CapName = 'OpenSSH.Server~~~~0.0.1.0'
$Sshd    = Join-Path $env:SystemRoot 'System32\OpenSSH\sshd.exe'
$SshDir  = Join-Path $env:ProgramData 'ssh'

function Say([string]$t) { Write-Output ("remove-ssh: " + $t) }
# Say for a function that returns a value: Write-Output there would become part of what it returns
# (test-psreturn-units.ps1; memory ps-function-output-trap), so these lines go to the console directly.
function Note([string]$t) { [Console]::Out.WriteLine("remove-ssh: " + $t) }

$Sc = Join-Path $env:SystemRoot 'System32\sc.exe'

# ---- RELEASE_1.1 399: the MSI's sshd service, recorded and put back -------------------------
# Format-RegValue, Compare-SvcSnapshot and ConvertFrom-FailureActions touch nothing; the unit
# guard test-removessh-units.ps1 takes them out of this file by its syntax tree and drives them.
function Format-RegValue([string]$Kind, $Value) {
    switch ($Kind) {
        'Binary'      { return ('binary:' + ((@($Value) | ForEach-Object { ([byte]$_).ToString('x2') }) -join '')) }
        'MultiString' { return ('multi:' + (@($Value) -join '|')) }
        default       { return ($Kind + ':' + [string]$Value) }
    }
}

# Every difference between two records, as text; a record that holds nothing is itself a
# difference, so a restore can never be called exact against an empty record.  The items are
# returned one by one (no "return ,$d"), so @(Compare-SvcSnapshot ...) counts differences, not
# the one list: with the comma an identical pair counted 1 (probe on ACEVM's sshd, 28 Nov).
function Compare-SvcSnapshot($Before, $After) {
    $d = New-Object System.Collections.ArrayList
    if ($null -eq $Before -or $Before.Text.Count -eq 0) { $null = $d.Add('nothing was recorded before the removal'); return $d.ToArray() }
    if ($null -eq $After) { $null = $d.Add('the sshd service is not there'); return $d.ToArray() }
    foreach ($n in $Before.Text.Keys) {
        if (-not $After.Text.Contains($n))        { $null = $d.Add($n + ': was ' + $Before.Text[$n] + ', now missing') }
        elseif ($After.Text[$n] -cne $Before.Text[$n]) { $null = $d.Add($n + ': was ' + $Before.Text[$n] + ', now ' + $After.Text[$n]) }
    }
    foreach ($n in $After.Text.Keys) {
        if (-not $Before.Text.Contains($n)) { $null = $d.Add($n + ': not there before, now ' + $After.Text[$n]) }
    }
    return $d.ToArray()
}

# FailureActions as the service manager stores it (SERVICE_FAILURE_ACTIONS: reset period at 0,
# action count at 12, the actions' offset at 16, then type/delay pairs).  Only "none" and
# "restart" can be put back from here (reboot needs its message, run its command), so any other
# action gives $null and the restore says so rather than set something different.
function ConvertFrom-FailureActions([byte[]]$Bytes) {
    if ($null -eq $Bytes -or $Bytes.Length -lt 20) { return $null }
    $reset = [BitConverter]::ToUInt32($Bytes, 0)
    $count = [BitConverter]::ToUInt32($Bytes, 12)
    $off   = [BitConverter]::ToUInt32($Bytes, 16)
    if ($count -lt 1 -or $count -gt 16 -or $Bytes.Length -lt ($off + 8 * $count)) { return $null }
    $acts = @()
    for ($i = 0; $i -lt $count; $i++) {
        $t  = [BitConverter]::ToUInt32($Bytes, $off + 8 * $i)
        $ms = [BitConverter]::ToUInt32($Bytes, $off + 8 * $i + 4)
        if ($t -eq 0)     { $acts += ('/' + $ms) }
        elseif ($t -eq 1) { $acts += ('restart/' + $ms) }
        else              { return $null }
    }
    return @{ Reset = $reset; Actions = ($acts -join '/') }
}

# The service's own path, unquoted and without arguments, or '' when there is no such service.
function Get-SvcImage([string]$Name) {
    $img = (Get-ItemProperty -LiteralPath ('HKLM:\SYSTEM\CurrentControlSet\Services\' + $Name) -Name ImagePath -ErrorAction SilentlyContinue).ImagePath
    if (-not $img) { return '' }
    $b = $img.Trim()
    if ($b.StartsWith('"')) { $b = ($b -split '"')[1] } else { $b = ($b -split ' ')[0] }
    return [Environment]::ExpandEnvironmentVariables($b)
}

# Every value of the service's key (Raw for the restore, Text to compare and print) and its
# security descriptor.  $null when the service is not there.
function Get-SvcSnapshot([string]$Name) {
    $path = 'HKLM:\SYSTEM\CurrentControlSet\Services\' + $Name
    if (-not (Test-Path -LiteralPath $path)) { return $null }
    $key  = Get-Item -LiteralPath $path
    $raw  = @{}
    $text = [ordered]@{}
    foreach ($v in @($key.GetValueNames() | Sort-Object)) {
        $kind = [string]$key.GetValueKind($v)
        $val  = $key.GetValue($v, $null, 'DoNotExpandEnvironmentNames')
        $raw[$v]  = @{ Kind = $kind; Value = $val }
        $text[$v] = Format-RegValue $kind $val
    }
    $ErrorActionPreference = 'Continue'            # as Invoke-Sc
    $sd = (@(& $Sc sdshow $Name 2>$null) | Where-Object { $_ -match '^\s*[DOGS]:' }) -join ''
    $text['(security descriptor)'] = $sd.Trim()
    # 06 Dec 26 - RELEASE_1.1 399, clone round T: the values alone missed a Security subkey that sc.exe sdset made where the
    # MSI's service had none.  So every subkey is named, and its values recorded, except Security's, which IS the descriptor
    # compared above (its bytes need not be the same for the same descriptor).  The restore puts back no subkey but
    # Security, so any other one ends in "NOT AS IT WAS", which is the truth.
    foreach ($sk in @(Get-ChildItem -LiteralPath $path -Recurse -ErrorAction SilentlyContinue)) {
        $rel = $sk.Name.Substring($key.Name.Length + 1)
        $text['(subkey) ' + $rel] = 'present'
        if ($rel -eq 'Security') { continue }
        foreach ($v in @($sk.GetValueNames() | Sort-Object)) {
            $text['(subkey) ' + $rel + '\' + $v] = Format-RegValue ([string]$sk.GetValueKind($v)) $sk.GetValue($v, $null, 'DoNotExpandEnvironmentNames')
        }
    }
    $svc = Get-Service -Name $Name -ErrorAction SilentlyContinue
    return @{ Raw = $raw; Text = $text; Running = ($svc -and $svc.Status -eq 'Running') }
}

function Show-SvcSnapshot([string]$Label, $Snap) {
    if ($null -eq $Snap) { Say ($Label + ' sshd service: ABSENT'); return }
    Say ($Label + ' sshd service (' + $(if ($Snap.Running) { 'running' } else { 'not running' }) + '):')
    foreach ($n in $Snap.Text.Keys) { Say ('    ' + $n + ' = ' + $Snap.Text[$n]) }
}

# sc.exe, judged on its own success line ("[SC] ... SUCCESS") as well as its exit code.
function Invoke-Sc([string[]]$ScArgs) {
    $ErrorActionPreference = 'Continue'            # 5.1: sc.exe's stderr under 'Stop' would end the script here
    $o = @(& $Sc @ScArgs 2>&1 | ForEach-Object { [string]$_ })
    $ok = ($LASTEXITCODE -eq 0) -and (@($o | Where-Object { $_ -match '^\[SC\] .*SUCCESS' }).Count -gt 0)
    Note ('  $ sc.exe ' + ($ScArgs -join ' ') + '  ->  ' + $(if ($ok) { 'SUCCESS' } else { 'FAILED: ' + (($o | Where-Object { $_ -ne '' }) -join ' ') }))
    return $ok
}

# Puts the sshd service back from the record.  Returns '' when every step reported success,
# otherwise why not.  Exactness is decided afterwards, by Compare-SvcSnapshot.
function Restore-SvcFromSnapshot($Snap) {
    $r = $Snap.Raw
    foreach ($need in 'ImagePath', 'DisplayName', 'Start', 'ObjectName', 'Type', 'ErrorControl') {
        if (-not $r.ContainsKey($need)) { return ('the record has no ' + $need) }
    }
    if ([int]$r['Type'].Value -ne 16)              { return ('the service was of type ' + $r['Type'].Value + ', not a program of its own') }
    if ([string]$r['ObjectName'].Value -ne 'LocalSystem') { return ('the service ran as ' + $r['ObjectName'].Value + ', which cannot be set again without its password') }
    $startMap = @{ 2 = 'Automatic'; 3 = 'Manual'; 4 = 'Disabled' }
    $errMap   = @{ 0 = 'ignore'; 1 = 'normal'; 2 = 'severe'; 3 = 'critical' }
    if (-not $startMap.ContainsKey([int]$r['Start'].Value))      { return ('start type ' + $r['Start'].Value + ' is not one this script sets') }
    if (-not $errMap.ContainsKey([int]$r['ErrorControl'].Value)) { return ('error control ' + $r['ErrorControl'].Value + ' is not one this script sets') }
    $fa = $null
    if ($r.ContainsKey('FailureActions')) {
        $fa = ConvertFrom-FailureActions ([byte[]]$r['FailureActions'].Value)
        if ($null -eq $fa) { return 'its failure actions are not ones this script can set again' }
    }
    $p = @{ Name = 'sshd'; BinaryPathName = [string]$r['ImagePath'].Value; DisplayName = [string]$r['DisplayName'].Value
            StartupType = $startMap[[int]$r['Start'].Value] }
    if ($r.ContainsKey('Description')) { $p.Description = [string]$r['Description'].Value }
    Note ('  New-Service -Name sshd -BinaryPathName ' + $p.BinaryPathName + ' -StartupType ' + $p.StartupType)
    try { $null = New-Service @p -ErrorAction Stop } catch { return ('New-Service failed: ' + $_.Exception.Message) }
    if (-not (Invoke-Sc @('config', 'sshd', 'error=', $errMap[[int]$r['ErrorControl'].Value]))) { return 'sc.exe config error= failed' }
    if ($r.ContainsKey('DelayedAutostart') -and [int]$r['DelayedAutostart'].Value -eq 1) {
        if (-not (Invoke-Sc @('config', 'sshd', 'start=', 'delayed-auto'))) { return 'sc.exe config start= delayed-auto failed' }
    }
    if ($r.ContainsKey('RequiredPrivileges')) {
        if (-not (Invoke-Sc @('privs', 'sshd', ((@($r['RequiredPrivileges'].Value)) -join '/')))) { return 'sc.exe privs failed' }
    }
    if ($fa) {
        if (-not (Invoke-Sc @('failure', 'sshd', 'reset=', [string]$fa.Reset, 'actions=', $fa.Actions))) { return 'sc.exe failure failed' }
        # 06 Dec 26 - RELEASE_1.1 399, clone round T: the MSI stores 1 in the two pointer fields (reboot message, command) of
        # FailureActions, sc.exe 0; with no RebootMessage or FailureCommand value both mean "none", but the bytes differed and
        # the comparison rightly said NOT AS IT WAS.  Once the service manager holds the same actions, the recorded bytes go back.
        $svcPath = 'HKLM:\SYSTEM\CurrentControlSet\Services\sshd'
        $nowFa = [byte[]](Get-Item -LiteralPath $svcPath).GetValue('FailureActions', $null)
        $was = [byte[]]$r['FailureActions'].Value
        if ($null -ne $nowFa -and (Format-RegValue 'Binary' $nowFa) -ne (Format-RegValue 'Binary' $was)) {
            $same = ConvertFrom-FailureActions $nowFa
            if ($null -eq $same -or $same.Reset -ne $fa.Reset -or $same.Actions -ne $fa.Actions) { return 'the failure actions set are not the recorded ones' }
            try { Set-ItemProperty -LiteralPath $svcPath -Name FailureActions -Type Binary -Value $was -ErrorAction Stop; Note '  FailureActions: the recorded bytes written back (same actions)' }
            catch { return ('FailureActions could not be written back: ' + $_.Exception.Message) }
        }
    }
    # 06 Dec 26 - RELEASE_1.1 399, clone round T: sdset makes a Security subkey even when it sets the descriptor the new
    # service already has (the MSI's had none), so it runs only when the descriptor differs - or when the record HAD that
    # subkey, which only sdset makes again (Opus review 6 Dec).
    $sd = $Snap.Text['(security descriptor)']
    $ErrorActionPreference = 'Continue'            # as Invoke-Sc: sc.exe's stderr under 'Stop' would end the script
    $sdNow =((@(& $Sc sdshow sshd 2>$null) | Where-Object { $_ -match '^\s*[DOGS]:' }) -join '').Trim()
    if ($sd -and $sdNow -ceq $sd -and -not $Snap.Text.Contains('(subkey) Security')) { Note '  security descriptor: already the recorded one, not set' }
    elseif ($sd) { if (-not (Invoke-Sc @('sdset', 'sshd', $sd))) { return 'sc.exe sdset failed' } }
    if ($Snap.Running) {
        try { Start-Service -Name sshd -ErrorAction Stop; Note '  sshd started again' } catch { return ('sshd did not start: ' + $_.Exception.Message) }
    }
    return ''
}

function Report([string]$label) {
    $svc = Get-Service -Name sshd -ErrorAction SilentlyContinue
    Say ("{0,-7} sshd.exe={1} service={2} ProgramData\ssh={3}" -f `
         $label,
         (Test-Path -LiteralPath $Sshd),
         $(if ($svc) { $svc.Status } else { 'ABSENT' }),
         (Test-Path -LiteralPath $SshDir))
}

Say ("capability : " + $CapName)
Say ("sshd.exe   : " + $Sshd)

$principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    # THE CHECK COMES BEFORE THE CAPABILITY QUERY AND COVERS -Show TOO, because
    # /Online needs elevation even to READ - measured 30 Aug 2026 on the cmdlet,
    # "The requested operation requires elevation"; dism.exe refuses the same
    # way.  So -Show is not a read-only escape from this and the message must
    # not imply it is.
    Say 'not elevated - Windows will not report or change a capability without it'
    exit 1
}

# 06 Oct 26 - RELEASE_1.1 121.  A SERVER THAT CAME FROM THE OpenSSH MSI IS REMOVED WITH THE MSI.  When the SD
# installer finds Microsoft's OpenSSH MSI beside itself it installs the server from that (install-ssh.ps1 -Msi),
# into Program Files\OpenSSH; the Windows capability then reads "not present", and the capability route below
# would answer "nothing to remove" about a server that is plainly there.  So: no sshd.exe in System32 and one in
# Program Files means the MSI's, and that is removed with msiexec /x on its own product code, found in the
# Uninstall key (ProductName "OpenSSH", Manufacturer Microsoft Corporation, the key is the GUID - read from the
# MSI's database, 6 Oct 2026).  An MSI removal needs no restart, unlike the capability's staged one.
$MsiSshd = Join-Path $(if ($env:ProgramW6432) { $env:ProgramW6432 } else { $env:ProgramFiles }) 'OpenSSH\sshd.exe'
if ((-not (Test-Path -LiteralPath $Sshd)) -and (Test-Path -LiteralPath $MsiSshd)) {
    $Sshd = $MsiSshd
    $code = ''
    foreach ($root in 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall',
                      'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall') {
        foreach ($k in @(Get-ChildItem -LiteralPath $root -ErrorAction SilentlyContinue)) {
            if ($k.PSChildName -notmatch '^\{[0-9A-Fa-f-]{36}\}$') { continue }
            $prop = Get-ItemProperty -LiteralPath $k.PSPath -ErrorAction SilentlyContinue
            if ($prop -and $prop.DisplayName -ceq 'OpenSSH') { $code = $k.PSChildName; break }
        }
        if ($code) { break }
    }
    Say ("server     : installed from the OpenSSH MSI (" + $Sshd + "), product code " + $(if ($code) { $code } else { 'NOT FOUND' }))
    Report $(if ($Show) { 'machine' } else { 'before' })
    if ($Show) { exit 0 }
    if (-not $code) {
        Say 'the OpenSSH MSI is not listed among the installed programs, so it cannot be removed from here'
        exit 2
    }
    $p = Start-Process -FilePath (Join-Path $env:SystemRoot 'System32\msiexec.exe') `
            -ArgumentList @('/x', $code, '/qn', '/norestart') -Wait -PassThru
    Say ('msiexec /x ' + $code + ' exited ' + $p.ExitCode + '  (0 done, 3010 done and a restart wanted)')
    if ($p.ExitCode -ne 0 -and $p.ExitCode -ne 3010) { exit 1 }
    Report 'after'
    if (Test-Path -LiteralPath $Sshd) { Say 'sshd.exe is STILL there after the MSI removal'; exit 1 }
    Say 'removed, and no restart was required'
    if (Test-Path -LiteralPath $SshDir) {
        Say ''
        Say ('NOTE: ' + $SshDir + ' has been left in place. It holds the host keys and')
        Say 'sshd_config, and the MSI does not remove it. Running the SD INSTALLER on this machine again'
        Say 'compares sshd_config with sshd_config_default, which went with the server; Setup treats a'
        Say 'missing copy as "cannot tell" and stops. "ssh.server install" puts the server back.'
    }
    # 3, not 0: SSHSRVR prints message 10148 for a 0, and that one says the removal completes at the next
    # restart and the server is still running until then - true of the capability, FALSE of this removal
    # (measured 6 Oct 2026: sshd.exe, the service, port 22 and the MSI entry were all gone straight away).
    exit 3
}

try {
    . (Join-Path $PSScriptRoot 'dism-capability.ps1')
    $q = Invoke-Dism -DismArgs '/Get-CapabilityInfo', ('/CapabilityName:' + $CapName)
} catch {
    Say ('the capability list could not be read: ' + $_.Exception.Message)
    exit 2
}

if ($q.Code -ne 0) {
    Say ('the capability list could not be read: dism exited ' + $q.Code)
    foreach ($l in $q.Lines) { Say ('    ' + $l) }
    exit 2
}

$state = Get-CapabilityState $q
if ($state -eq '') {
    Say 'Windows does not offer that capability on this machine at all'
    exit 2
}

Say ("state      : " + $state)

# 30 Aug 26 - "before" IS A LIE ON THE -Show PATH, because nothing comes after
# it.  "ssh.server" with no keyword runs -Show, and the first thing it printed
# to the owner on 30 Aug 2026 was a line labelled "before" that was the whole
# output.  A label that promises a second half has to deliver one.
#
# 02 Sep 26 - AND THE LABEL THAT REPLACED IT COLLIDED.  PRE_RELEASE_FIXES.md
# 127.  "state" is already used eleven lines above for the CAPABILITY state
# ("state      : Installed"), so witnessing 115 on 2 Sep 2026 produced a
# four-line report naming "state" twice, meaning two different things:
#
#     state      : Installed                                  <- the capability
#     state   sshd.exe=True service=Running ...               <- the machine
#
# A reader cannot tell which one is authoritative.  "machine" says whose state
# it is, is exactly the 7 characters the {0,-7} field holds, and leaves
# "before"/"after" on the acting paths untouched.
Report $(if ($Show) { 'machine' } else { 'before' })

# 28 Nov 26 - RELEASE_1.1 399.  Is the sshd service the OpenSSH MSI's, beside the capability?
$svcImage = Get-SvcImage 'sshd'
$msiHere  = Test-Path -LiteralPath $MsiSshd
$keepMsi  = $msiHere -and ($svcImage -ne '') -and ($svcImage -ieq $MsiSshd)
if ($msiHere) {
    Say ('also here  : ' + $MsiSshd + ' (the OpenSSH MSI''s server)')
    Say ('sshd runs  : ' + $(if ($svcImage) { $svcImage } else { '(no sshd service)' }))
    if ($keepMsi) { Say 'removing the capability keeps the MSI''s server: its sshd service is recorded first and put back after' }
}

if ($Show) { exit 0 }

# NOT INSTALLED IS NOT A FAILURE, but it is not a removal either, and it must
# not report one.  A caller that treats "nothing to do" as "done" is the null
# case the instrument rule refuses.
if ($state -ne 'Installed') {
    Say 'it is not installed, so there is nothing to remove'
    exit 2
}

# THE RECORD COMES BEFORE ANYTHING CHANGES.  A record that cannot be made stops the run here, with
# nothing removed: removing the capability without it is the 28 Nov outcome, a server with no service.
$before = $null
if ($keepMsi) {
    $before = Get-SvcSnapshot 'sshd'
    if ($null -eq $before -or $before.Text.Count -lt 2 -or -not $before.Text['(security descriptor)']) {
        Say 'the MSI''s sshd service could not be recorded in full, so nothing was removed'
        exit 1
    }
    Show-SvcSnapshot 'recorded' $before
}

$r = Invoke-Dism -DismArgs '/Remove-Capability', ('/CapabilityName:' + $CapName), '/NoRestart'
if ($r.Code -ne 0 -and $r.Code -ne $DismRestartNeeded) {
    Say ('the removal failed: dism exited ' + $r.Code)
    foreach ($l in $r.Lines) { Say ('    ' + $l) }
    exit 1
}

Report 'after'

if ($keepMsi) {
    $staged = ($r.Code -eq $DismRestartNeeded) -or (Test-Path -LiteralPath $Sshd)
    $now = Get-SvcSnapshot 'sshd'
    if ($staged) {
        # Windows finishes the removal at the restart, and may delete the service then, where this
        # script cannot follow.  The record is printed above so it can be put back by hand.
        Say 'ACCEPTED, BUT A RESTART IS NEEDED. Windows has staged the removal; the MSI''s sshd'
        Say 'service may be deleted with it at the restart, and is NOT put back by this script.'
        exit 5
    }
    if ($null -eq $now) {
        Say 'the capability took the MSI''s sshd service with it; putting it back:'
        $why = Restore-SvcFromSnapshot $before
        if ($why) { Say ('NOT PUT BACK: ' + $why); exit 5 }
        $now = Get-SvcSnapshot 'sshd'
    } else {
        Say 'the MSI''s sshd service is still here'
    }
    Show-SvcSnapshot 'now' $now
    $diff = @(Compare-SvcSnapshot $before $now)
    if ($diff.Count -gt 0) {
        Say 'NOT AS IT WAS:'
        foreach ($x in $diff) { Say ('    ' + $x) }
        exit 5
    }
    if ($before.Running -and -not $now.Running) { Say 'NOT AS IT WAS: sshd was running and is not'; exit 5 }
    Say ('the capability is removed; the MSI''s sshd service is as it was (' + $before.Text.Count + ' values and the security descriptor compared)')
    exit 4
}

# ***THE READ-BACK, AND IT IS EXPECTED TO DISAGREE WITH THE SUCCESS.***  On a
# machine that needs a restart, sshd.exe is still on disk here and the service
# is still Running - that is not a failure and must not be reported as one.
# What is reported is the truth: the removal is accepted and incomplete.
$atOnce = -not ($r.Code -eq $DismRestartNeeded -or (Test-Path -LiteralPath $Sshd))
if (-not $atOnce) {
    Say 'ACCEPTED, BUT A RESTART IS NEEDED. Windows has staged the removal; the'
    Say 'ssh server is still on this machine and still running until you reboot.'
} else {
    Say 'removed, and no restart was required'
}

if (Test-Path -LiteralPath $SshDir) {
    # 1 Sep 26 - SAY WHICH INSTALL.  PRE_RELEASE_FIXES 116.  This paragraph used
    # to read "SD will REFUSE to install here again", and it is printed at an SD
    # prompt to somebody who has just typed "ssh.server remove" - so "install
    # here again" attaches to the ssh server, which is the one thing it does NOT
    # mean.  The refusal is ssh-preflight.ps1's, and sd.iss is its only caller;
    # SSHSRVR maps INSTALL to install-ssh.ps1, which calls no script at all.
    # MEASURED ON THE GUEST, 1 Sep 2026, in exactly this state: ssh.server
    # install was NOT refused and put the server back, while ssh-preflight.ps1
    # returned exit 2 - so both halves of the old sentence were wrong about
    # which install they governed.  It had already misled two readers with the
    # source open (entry 78 and PROJECT_STATUS's HANDOFF 8).
    #
    # AND IT IS "STOPS", NOT "REFUSES".  The branch that fires is the middle one,
    # "CANNOT DETERMINE", which the script treats as a refusal - the outcome is
    # the same and the reason is different, and the reason is what tells the
    # reader how to clear it.
    Say ''
    Say ('NOTE: ' + $SshDir + ' has been left in place. It holds the host keys and')
    Say 'sshd_config. Windows does not remove it with the capability.'
    Say ''
    Say 'That matters for ONE thing: running the SD INSTALLER on this machine'
    Say 'again. Setup compares sshd_config against the copy Windows ships,'
    Say 'sshd_config_default - and that copy went WITH the capability. Without'
    Say 'it Setup cannot tell whether the configuration has been edited, so it'
    Say 'stops rather than guess.'
    Say ''
    Say '"ssh.server install" is NOT affected: it puts the server back, and'
    Say 'sshd_config_default comes back with it. If you do not intend to run an'
    Say 'ssh server on this machine again, remove that directory as well.'
}

# 28 Nov 26 - RELEASE_1.1 399: gone now is 3, as the MSI branch, so SSHSRVR does not show 10148's
# "completes when Windows next restarts" about a removal that needed no restart (ACEVM, 28 Nov).
if ($atOnce) { exit 3 }
exit 0
