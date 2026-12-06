# clone-witness.ps1 - witness SD Core for Windows on a THROWAWAY clone of the pve-test Windows 11 template, with nobody at it
#
#   powershell -ExecutionPolicy Bypass -File clone-witness.ps1 -Action New         -Id 201
#   powershell -ExecutionPolicy Bypass -File clone-witness.ps1 -Action Ssh         -Id 201 -Command 'whoami /groups'
#   powershell -ExecutionPolicy Bypass -File clone-witness.ps1 -Action Put         -Id 201 -Local <file> -Remote 'C:\sdw\x'
#   powershell -ExecutionPolicy Bypass -File clone-witness.ps1 -Action Get         -Id 201 -Remote 'C:\sdw\x' -Local <file>
#   powershell -ExecutionPolicy Bypass -File clone-witness.ps1 -Action InstallCore -Id 201 -Installer <sd-setup.exe> [-Tasks '...']
#   powershell -ExecutionPolicy Bypass -File clone-witness.ps1 -Action InstallSolo -Id 201 -Installer <sd-solo-setup.exe> [-SoloAnswers 'api=local;ssh=local']
#   powershell -ExecutionPolicy Bypass -File clone-witness.ps1 -Action Remove      -Id 201
#   powershell -ExecutionPolicy Bypass -File clone-witness.ps1 -Action List
#   powershell -ExecutionPolicy Bypass -File clone-witness.ps1 -Action Snapshot    -Id 201 -Name installed
#   powershell -ExecutionPolicy Bypass -File clone-witness.ps1 -Action Rollback    -Id 201 -Name installed
#   powershell -ExecutionPolicy Bypass -File clone-witness.ps1 -Action Stop|Start  -Id 201
#
# A TEST RUN STATES ITS BUDGET (owner, 4 Dec 26: "even with the clones are you following the testing rule"): New, PutTree,
# InstallCore, SignInSdsys and RunStep refuse without -Budget '<the runs planned, and which one this is>', and print it.
# PutTree and InstallCore also refuse unless the full free tier passed on this tree (free-pass.ps1; Fable's condition, 4 Dec).
#
# THE SOURCE MANIFEST (Fable's condition on kept clones, 4 Dec 26): the clone's state file records the tree PutTree copied and the
# tree InstallCore installed from (free-pass.ps1's Get-SdTreeState, plus both HEADs); a snapshot keeps them and a rollback restores
# them; RunStep refuses unless both equal the tree here now.  A rollback first fetches C:\sdw\*.log, then resets the guest clock.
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
# 04 Dec 26  -Budget on test runs; free-pass before PutTree/InstallCore; Start, Stop, Snapshot, Rollback and the source manifest
#            (clone 201 kept between runs, owner 4 Dec "yes to both"); agent errors decoded from CLIXML.
# 04 Dec 26  SignInTester and an Interactive RunStep (the admin caller); Python copied by PutTree; RunStep -Patch (Fable's
#            condition 2: unshipped verify-*.ps1 only, SHA-256 read back, the run says PATCHED); per-repository trees recorded.
# 04 Dec 26  InstallCore: setup-autologon and the reboot through the guest agent, not ssh; an ssh-server\ MSI beside -Installer is
#            copied beside it on the clone (the release layout); -RemoveOpenSsh takes the template's server off before setup
#            (RELEASE_1.1 439, 449: SD on a machine with no ssh server).
# 04 Dec 26  Fable's review: InstallCore deletes the last install's run-install.log and setup.log first; -KeptReinstall wants the
#            "already has an SD Core password" line; -RemoveOpenSsh fails before the reboot only on a capability still
#            Installed and judges the sshd.exe paths in run-install.log, just before setup; Rollback keeps a log's tail when
#            the agent's file-read fails.
# 04 Dec 26  -RemoveOpenSsh also sets aside the leftover C:\ProgramData\ssh and OpenSSH firewall rules: a machine that never had
#            a server (Tier 1 found ssh-preflight refusing the removed-server machine, RELEASE_1.1 466).
# 04 Dec 26  -KeepLeftover with -RemoveOpenSsh: the folder and rules stay, as a real removal leaves them (466's witness).
# 04 Dec 26  RunStep -Step witness-vm-<x> -Sections a,b runs that witness script (416); SeedRadmin (SDRADMIN's password chosen here,
#            into the clone's fixtures.json) and RemotePipe (this computer opens the broker's pipe as SDRADMIN over SMB; the
#            clone's broker.log must show the wall 1a refusal, 443).  New-TestPassword at the top, -Plain for an askpass password.
# 04 Dec 26  -Patch also sends an unshipped witness-vm-*.ps1 (round E's fixes went to the clone without a second install).
# 04 Dec 26  Send-CloneFile: a patched file over 60000 bytes goes in parts joined on the clone (round F: the agent's 61440 limit).
# 04 Dec 26  InstallSolo (RELEASE_1.1 462, "Then Solo"): InstallCore's sign-in and task, with Solo's own control file
#            (sd-solo-setup.conf beside the installer: admin-password and -SoloAnswers) and /ACCOUNTPASSWORDFILE; both files are
#            deleted on the clone right after setup; judged on setup.log's control-file, solo-setup and solo-machine lines.
# 05 Dec 26  The release's clients\Windows64 goes beside the installer on the clone too (round J: no client library installed, so
#            verify-accountwork T11 could not open an API session), and the install is failed unless usr\bin\sdclilib.dll is there.
# 05 Dec 26  SeedSolo: Solo's account password into the clone's fixtures.json for witness-vm-solo nets448 (RELEASE_1.1 448).
# 05 Dec 26  InstallCore -Ui: setup at its screens, driven by witness-vm-ui.ps1 -Only coreinst (433, 440), the passwords in
#            C:\sdw\ui-answers.txt; judged on that witness's exit.  Fetch: a file back through the guest agent in 1 MB parts,
#            SHA-256 compared (the screenshots' zip; scp cannot reach a clone whose only ssh server listens on itself).
# 05 Dec 26  Round M halted on one agent status read answering 500 "guest-exec-status failed - got timeout": that read is retried
#            (5 in a row at most, each said); Fetch reads 256 KB parts, each read again whole up to 3 times (Opus review: the
#            agent forgets a pid once answered); Fetch writes <local>.part and renames it only once the SHA-256 matched, so a
#            failed fetch leaves no file to be counted present; RunStep -Patch with only host-only tools differing sends nothing.
# 05 Dec 26  witness-reach-host.ps1 is host-only (RELEASE_1.1 458: it probes the clone from this computer, never runs there).
# END-HISTORY

param(
    [ValidateSet('New', 'Ready', 'Ssh', 'Exec', 'Put', 'Get', 'Fetch', 'PutTree', 'InstallCore', 'InstallSolo', 'SignInSdsys', 'SignInTester', 'RunStep', 'Remove', 'List',
                 'Start', 'Stop', 'Snapshot', 'Rollback', 'SeedRadmin', 'SeedSolo', 'RemotePipe')] [string] $Action = 'List',
    [string] $Budget = '',
    [switch] $Patch,
    [string] $Name = '',
    [string] $Step = '',
    [string] $Sections = '',
    [int]    $Id = 0,
    [string] $Command = '',
    [string] $Local = '',
    [string] $Remote = '',
    [string] $Installer = '',
    [string] $Tasks = '',
    [string] $SoloAnswers = 'api=local;ssh=local;os-access=none;start=menu;viewer=none',
    [switch] $RemoveOpenSsh,
    [switch] $KeptReinstall,
    [switch] $KeepLeftover,
    [switch] $Ui
)
if ($Ui -and $Action -ne 'InstallCore') { Write-Host 'clone-witness: REFUSED - -Ui is for InstallCore (Solo''s screens are witness-vm-ui soloinst, by RunStep)'; exit 2 }
if ($KeepLeftover -and -not $RemoveOpenSsh) { Write-Host 'clone-witness: REFUSED - -KeepLeftover only means something with -RemoveOpenSsh'; exit 2 }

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
# 4 Dec 26 (Fable): Exec of a script file (-Local) is a test run too - run C escaped both gates - so it states a budget as well
if ((@('New', 'PutTree', 'InstallCore', 'InstallSolo', 'SignInSdsys', 'SignInTester', 'RunStep') -contains $Action) -or ($Action -eq 'Exec' -and $Local -ne '')) {
    if ($Budget.Trim() -eq '') { Refuse ('-Action ' + $Action + ' is a test run: give -Budget ''<the runs planned, and which one this is>'' (CLAUDE.md, a testing budget)') }
    Say ('budget: ' + $Budget.Trim())
}
. (Join-Path $PSScriptRoot 'free-pass.ps1')

# The clone's state file (Get-StatePath): ip, the source manifest (tree, manifest, installedTree, installedManifest), and per snapshot
# snap-<name> holding the manifest it was taken with.
function Read-State {
    $p = Get-StatePath
    if (-not (Test-Path -LiteralPath $p)) { Refuse ('no clone ' + $Id + ' made by this script (no ' + $p + ')') }
    return (Get-Content -LiteralPath $p -Raw | ConvertFrom-Json)
}
function Save-State($S) { $S | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Get-StatePath) -Encoding ASCII }
function Set-Field($S, [string] $K, $V) { $S | Add-Member -NotePropertyName $K -NotePropertyValue $V -Force }
function Get-Manifest {
    $heads = foreach ($n in @('SDCore4Windows', 'SDCore4WindowsSolo')) {
        $r = Join-Path $script:FpProjDir $n
        $n + ' ' + (& git -C $r rev-parse --short=12 HEAD 2>$null | Select-Object -First 1)
    }
    $t = Get-SdTreeState
    return @($t, ('tree ' + $t + ' (' + ($heads -join ', ') + ', plus uncommitted edits if any)'))
}
# One repository's would-commit tree id, as free-pass.ps1 makes it (a temporary index; the real one untouched).
function Get-RepoTree([string] $Repo) {
    $r = Join-Path $script:FpProjDir $Repo
    $idx = Join-Path ([IO.Path]::GetTempPath()) ('cw-index-' + [guid]::NewGuid().ToString('N'))
    $keep = $env:GIT_INDEX_FILE
    try {
        $env:GIT_INDEX_FILE = $idx
        $null = & git -C $r read-tree HEAD 2>$null
        $null = & git -C $r add -A 2>$null
        return ((& git -C $r write-tree 2>$null | Select-Object -First 1).Trim())
    } finally {
        if ($null -eq $keep) { Remove-Item Env:\GIT_INDEX_FILE -ErrorAction SilentlyContinue } else { $env:GIT_INDEX_FILE = $keep }
        Remove-Item -LiteralPath $idx -Force -ErrorAction SilentlyContinue
    }
}
# Get-SdTreeState's hash for a given pair of trees (the same text, the same digest).
function Get-StateOf([string] $CoreTree, [string] $SoloTree) {
    $bytes = [Text.Encoding]::UTF8.GetBytes(('SDCore4Windows ' + $CoreTree + "`n" + 'SDCore4WindowsSolo ' + $SoloTree))
    return ([BitConverter]::ToString([Security.Cryptography.SHA256]::Create().ComputeHash($bytes))).Replace('-', '').Substring(0, 16)
}
function Assert-FreePass {
    $r = Test-SdFreePass 'SDCore4Windows'
    Say $r[1]
    if (-not $r[0]) { Refuse ('-Action ' + $Action + ' needs the full free tier passed on this tree first: check-free-tier.ps1 in Core (Fable''s condition, 4 Dec 26)') }
}

# One API call.  $Form: a hashtable sent as form fields (url-encoded); the answer's "data" is returned.  The token goes in a header
# file, not on the command line, so the process list never shows it.
function Invoke-Pve([string] $Method, [string] $Path, [hashtable] $Form = @{}) {
    $hdr = Join-Path $StateDir ('hdr-' + [guid]::NewGuid().ToString('N') + '.txt')
    try {
        [IO.File]::WriteAllText($hdr, ('Authorization: PVEAPIToken=' + $Token))
        $a = @('-sk', '-X', $Method, '-H', ('@' + $hdr), '-w', '\n%{http_code}')
        # a list value is sent as the same field repeated (agent/exec's command array); a key ending "@" names a FILE whose
        # content is the field's value (curl's name@file), so a secret is never on curl's command line
        foreach ($k in $Form.Keys) {
            foreach ($v in @($Form[$k])) {
                if ($k.EndsWith('@')) { $a += @('--data-urlencode', ($k.TrimEnd('@') + '@' + $v)) }
                else { $a += @('--data-urlencode', ($k + '=' + $v)) }
            }
        }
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
# 4 Dec 26 - round F: the guest agent's file-write takes at most 61440 characters ("value may only be 61440 characters long"), and
# witness-vm-radmin.ps1 is 64603 bytes.  A larger file goes in 60000-byte parts, <remote>.part<n>, joined in order on the clone and
# the parts deleted.  The caller reads the SHA-256 back, so a part lost or out of order fails there.
function Send-CloneFile([string] $LocalF, [string] $RemoteF) {
    $bytes = [IO.File]::ReadAllBytes($LocalF)
    if ($bytes.Length -le 60000) {
        $null = Invoke-Pve 'POST' ('/nodes/' + $Node + '/qemu/' + $Id + '/agent/file-write') @{ file = $RemoteF; 'content@' = $LocalF }
        return
    }
    $n = [int][Math]::Ceiling($bytes.Length / 60000)
    for ($i = 0; $i -lt $n; $i++) {
        $len = [Math]::Min(60000, $bytes.Length - $i * 60000)
        $part = New-Object byte[] $len
        [Array]::Copy($bytes, $i * 60000, $part, 0, $len)
        $tmpP = Join-Path $StateDir ($Id.ToString() + '-part' + $i + '.bin')
        try {
            [IO.File]::WriteAllBytes($tmpP, $part)
            $null = Invoke-Pve 'POST' ('/nodes/' + $Node + '/qemu/' + $Id + '/agent/file-write') @{ file = ($RemoteF + '.part' + $i); 'content@' = $tmpP }
        } finally { Remove-Item -LiteralPath $tmpP -Force -ErrorAction SilentlyContinue }
    }
    $join = "`$o = [IO.File]::Create('" + $RemoteF + "'); try { for (`$i = 0; `$i -lt " + $n + "; `$i++) { `$p = '" + $RemoteF + ".part' + `$i; " +
            "`$b = [IO.File]::ReadAllBytes(`$p); `$o.Write(`$b, 0, `$b.Length); Remove-Item -LiteralPath `$p -Force } } finally { `$o.Close() }; " +
            "'joined " + $n + " parts: ' + (Get-Item -LiteralPath '" + $RemoteF + "').Length + ' bytes'"
    $r = Invoke-AgentExec $join 60
    Say ($r[1].Trim() + ' (sent ' + $bytes.Length + ')')
}
# A clone's test password.  -Plain (SeedRadmin): letters and digits and "-" only, because witness-vm's ssh askpass hands the password
# through cmd's "echo %SDPROBEPW%", which eats "^" (sdtestuser.ps1 keeps the same alphabet for the same reason).
function New-TestPassword([switch] $Plain) {
    $sets = @('abcdefghijkmnpqrstuvwxyz', 'ABCDEFGHJKLMNPQRSTUVWXYZ', '23456789', $(if ($Plain) { '-' } else { '!#%+-=?@^_' }))
    $rng = New-Object Security.Cryptography.RNGCryptoServiceProvider
    $b = New-Object byte[] 1
    $pick = { param($s) $rng.GetBytes($b); $s[$b[0] % $s.Length] }
    $chars = @(); foreach ($s in $sets) { $chars += (& $pick $s); $chars += (& $pick $s); $chars += (& $pick $s) }
    $all = -join $sets
    for ($i = 0; $i -lt 6; $i++) { $chars += (& $pick $all) }
    return (-join ($chars | Sort-Object { Get-Random }))
}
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
    $busy = 0
    for ($i = 0; $i -lt ($WaitSec / 2); $i++) {
        Start-Sleep -Seconds 2
        # 5 Dec 26, round M: the agent answered one status read HTTP 500 "guest-exec-status failed - got timeout" while the
        # command was still running; that read alone is retried (up to 5 in a row, each said), any other error is not
        $soft = $script:PveSoft
        $script:PveSoft = $true
        try { $s = Invoke-Pve 'GET' ('/nodes/' + $Node + '/qemu/' + $Id + '/agent/exec-status?pid=' + $r.pid); $busy = 0 }
        catch {
            $why = $_.Exception.Message
            if ($why -notmatch "guest-exec-status' failed - got timeout" -or $busy -ge 5) { if ($soft) { throw $why }; Fail $why }
            $busy++
            # Write-Host, not Say: Say's Write-Output would fold into this function's return value (test-psreturn-units)
            Write-Host ('clone-witness: agent status read timed out (' + $busy + ' of 5 in a row); reading pid ' + $r.pid + ' again')
            continue
        } finally { $script:PveSoft = $soft }
        if ($s.exited) {
            # stderr carries PowerShell's CLIXML: progress records are dropped, its <S S="Error"> records decoded and kept (4 Dec 26:
            # dropping the whole CLIXML hid RunStep's "Access is denied"), and any plain line kept as it is
            $errRaw = [string]$s.'err-data'
            $errXml = @([regex]::Matches($errRaw, '<S S="Error">(.*?)</S>') | ForEach-Object {
                [Net.WebUtility]::HtmlDecode($_.Groups[1].Value) -replace '_x000D_', '' -replace '_x000A_', "`n" })
            $errPlain = @($errRaw -split "`n" | Where-Object { $_ -notmatch 'CLIXML|<Objs|</Objs>|^\s*$' })
            $err = ((($errXml -join '').TrimEnd()) + $(if ($errPlain.Count) { "`n" + ($errPlain -join "`n") } else { '' })).Trim()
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
        # 4 Dec 26: -Local <file> gives a script's text, which a -Command argument through a nested powershell would mangle
        if ($Command -eq '' -and $Local -ne '') {
            if (-not (Test-Path -LiteralPath $Local)) { Refuse ('no file ' + $Local) }
            $Command = Get-Content -LiteralPath $Local -Raw
            Say ('agent exec (SYSTEM) of ' + $Local + ' (' + $Command.Length + ' characters)')
        } elseif ($Command -eq '') { Refuse 'no -Command (or -Local <script file>)' }
        else { Say ('agent exec (SYSTEM): ' + $Command) }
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
    'Fetch' {
        # 5 Dec 26 - A FILE BACK THROUGH THE GUEST AGENT, NOT scp: after an install with -RemoveOpenSsh the only ssh server is SD's,
        # listening on the clone only.  Read in 1 MB parts, each base64 on the agent's output; the whole is then compared by SHA-256.
        if ($Local -eq '' -or $Remote -eq '') { Refuse 'Fetch needs -Remote and -Local' }
        if ($Remote -notmatch '^[A-Za-z]:\\[A-Za-z0-9_\-\\. ]+$') { Refuse ('-Remote is not a plain path: ' + $Remote) }
        $r = Invoke-AgentExec ("`$f = Get-Item -LiteralPath '" + $Remote + "'; '' + `$f.Length + ' ' + (Get-FileHash -LiteralPath '" + $Remote + "' -Algorithm SHA256).Hash") 120
        if ($r[1] -notmatch '^(\d+) ([0-9A-F]{64})') { Fail ('cannot read ' + $Remote + ' on the clone: ' + $r[1]) }
        $size = [long]$Matches[1]; $want = $Matches[2]
        # 5 Dec 26, round M: a failed part left a 0-byte local file that a caller's Test-Path counted as fetched; the local
        # file now exists only once its SHA-256 matched (a part file is written and renamed)
        $part = $Local + '.part'
        $out = [IO.File]::Create($part)
        $done = $false
        try {
            # 5 Dec 26 (Opus pre-run review, finding 1): the status read most likely to time out is the one carrying the finished
            # part, and the agent forgets a pid once it has answered it, so a retried STATUS read cannot recover it.  A failed
            # part is therefore read again whole (it changes nothing on the clone), 3 tries, each said; parts are 256 KB, not 1 MB.
            $partSize = 262144
            for ($off = [long]0; $off -lt $size; $off += $partSize) {
                $want1 = [Math]::Min($partSize, $size - $off)
                $cmd = "`$s = [IO.File]::OpenRead('" + $Remote + "'); try { `$null = `$s.Seek(" + $off + ", 'Begin'); `$b = New-Object byte[] " +
                       $want1 + "; `$n = `$s.Read(`$b, 0, `$b.Length); [Convert]::ToBase64String(`$b, 0, `$n) } finally { `$s.Close() }"
                $bytes = $null
                for ($try = 1; $try -le 3 -and $null -eq $bytes; $try++) {
                    $soft = $script:PveSoft
                    $script:PveSoft = $true
                    try {
                        $r = Invoke-AgentExec $cmd 300
                        $b64 = $r[1].Trim()
                        $bytes = [Convert]::FromBase64String($b64)
                        if ($r[0] -ne 0 -or $bytes.Length -ne $want1) { $bytes = $null; throw ('part read exit ' + $r[0] + ', ' + $b64.Length + ' base64 characters, not ' + $want1 + ' bytes') }
                    } catch {
                        $bytes = $null
                        Say ('part at ' + $off + ' (' + $want1 + ' bytes), try ' + $try + ' of 3 failed: ' + $_.Exception.Message)
                        if ($try -eq 3) { Fail ('fetch of ' + $Remote + ' gave up at offset ' + $off + ' after 3 tries') }
                    } finally { $script:PveSoft = $soft }
                }
                $out.Write($bytes, 0, $bytes.Length)
            }
            $done = $true
        } finally { $out.Close(); if (-not $done) { Remove-Item -LiteralPath $part -Force -ErrorAction SilentlyContinue } }
        $got = (Get-FileHash -LiteralPath $part -Algorithm SHA256).Hash
        if ($got -ne $want) { Remove-Item -LiteralPath $part -Force; Fail ('fetched ' + $Remote + ' but its SHA-256 here is ' + $got + ', on the clone ' + $want) }
        Move-Item -LiteralPath $part -Destination $Local -Force
        Say ('fetched ' + $Remote + ' -> ' + $Local + ' (' + $size + ' bytes, SHA-256 ' + $want + ' read back)')
    }
    { $_ -eq 'InstallCore' -or $_ -eq 'InstallSolo' } {
        if ($Installer -eq '' -or -not (Test-Path -LiteralPath $Installer)) { Refuse ('-Installer not found: ' + $Installer) }
        # 4 Dec 26 - InstallSolo: the same sign-in, task and reboot as InstallCore; what differs is the answers (Solo's control file
        # and /ACCOUNTPASSWORDFILE, both shipped installer features) and how the result is judged (setup.log, below).
        $isSolo = $Action -eq 'InstallSolo'
        $exeName = Split-Path -Leaf $Installer
        if ($isSolo -and $exeName -notlike 'sd-solo-setup*.exe') { Refuse ('InstallSolo needs a Solo installer (sd-solo-setup*.exe), not ' + $exeName) }
        if (-not $isSolo -and $exeName -like 'sd-solo-setup*') { Refuse ('InstallCore was given the Solo installer ' + $exeName + ': use InstallSolo') }
        $soloLines = @()
        if ($isSolo) {
            if ($RemoveOpenSsh -or $KeptReinstall -or $Tasks -ne '') { Refuse 'InstallSolo takes none of -RemoveOpenSsh, -KeptReinstall, -Tasks (its answers are -SoloAnswers)' }
            foreach ($a in @($SoloAnswers.Split(';') | ForEach-Object { $_.Trim() } | Where-Object { $_ })) {
                if ($a -notmatch '^((api|ssh)=(off|local|open)|os-access=(none|sh|os|both)|start=(menu|terminal)|viewer=none)$') { Refuse ('-SoloAnswers item not accepted here: ' + $a) }
                $soloLines += $a
            }
            Say ('Solo control file answers: ' + ($soloLines -join ', ') + ' (and admin-password; the account password goes by /ACCOUNTPASSWORDFILE)')
        }
        Assert-FreePass
        $man = Get-Manifest
        Say ('installing ' + $Installer + ' (' + (Get-Item -LiteralPath $Installer).LastWriteTime.ToString('s') + '), source ' + $man[1])
        # 5 Dec 26 - -Ui (RELEASE_1.1 433, 440): setup is driven at its screens by witness-vm-ui.ps1 -Only coreinst from the tree PutTree
        # unpacked, so that tree must be the one here; the passwords go in C:\sdw\ui-answers.txt (the witness deletes it on reading),
        # never as sd-setup.conf, which only a silent install reads.
        if ($Ui) {
            $st0 = Read-State
            if ($st0.tree -ne $man[0]) { Refuse 'the clone''s source tree is not the tree here now: PutTree first (-Ui runs witness-vm-ui.ps1 from it)' }
            Say ('-Ui: setup at its screens, driven by witness-vm-ui.ps1 -Only coreinst; tasks preselected: ' + $(if ($Tasks) { $Tasks } else { '(none)' }))
        }
        $ip = Get-Ip
        # three test passwords for THIS clone, kept beside its state (never printed), and an answer file made from them
        $sec = Join-Path $StateDir ($Id.ToString() + '.secrets')
        $dir = 'C:\sdw'
        if ($isSolo) {
            $pw = @{ 'solo-admin-password' = (New-TestPassword); 'solo-account-password' = (New-TestPassword) }
            if ($pw['solo-admin-password'] -eq $pw['solo-account-password']) { Fail 'the two generated passwords are the same' }
        } else {
            $pw = @{ 'sdsys-password' = (New-TestPassword); 'sdsys-sd-password' = (New-TestPassword); 'account-password' = (New-TestPassword) }
        }
        ($pw.GetEnumerator() | ForEach-Object { $_.Key + '=' + $_.Value }) | Set-Content -LiteralPath $sec -Encoding ASCII
        Say ('test passwords for clone ' + $Id + ' kept in ' + $sec + ' (not shown)')
        $ans = Join-Path $StateDir ($Id.ToString() + '-sd-setup.conf')
        $acct = Join-Path $StateDir ($Id.ToString() + '-acct.txt')
        if ($isSolo) {
            [IO.File]::WriteAllText($ans, ((@('[install]', ('admin-password=' + $pw['solo-admin-password'])) + $soloLines) -join "`r`n") + "`r`n", [Text.Encoding]::ASCII)
            [IO.File]::WriteAllText($acct, $pw['solo-account-password'] + "`r`n", [Text.Encoding]::ASCII)
        } elseif ($Ui) {
            [IO.File]::WriteAllText($ans, ((@(Get-Content -LiteralPath $sec) + @('tasks=' + $Tasks)) -join "`r`n") + "`r`n", [Text.Encoding]::ASCII)
        } else {
            Copy-Item -LiteralPath $sec -Destination $ans -Force
        }
        try {
            & $PSCommandPath -Action Put -Id $Id -Local $Installer -Remote ($dir + '\' + $exeName)
            if ($LASTEXITCODE -ne 0) { Fail 'copying the installer failed' }
            & $PSCommandPath -Action Put -Id $Id -Local $ans -Remote ($dir + '\' + $(if ($isSolo) { 'sd-solo-setup.conf' } elseif ($Ui) { 'ui-answers.txt' } else { 'sd-setup.conf' }))
            if ($LASTEXITCODE -ne 0) { Fail 'copying the answer file failed' }
            if ($isSolo) {
                & $PSCommandPath -Action Put -Id $Id -Local $acct -Remote ($dir + '\acct.txt')
                if ($LASTEXITCODE -ne 0) { Fail 'copying the account password file failed' }
            }
            # 4 Dec 26 - THE RELEASE LAYOUT: an ssh-server\OpenSSH-Win64-*.msi beside the installer goes beside it on the clone too
            # (sd.iss FindBeside), so "Install the OpenSSH server" installs offline as it does from the release folder.
            foreach ($m in @(Get-ChildItem -LiteralPath (Join-Path (Split-Path -Parent $Installer) 'ssh-server') -Filter 'OpenSSH-Win64-*.msi' -ErrorAction SilentlyContinue)) {
                & $PSCommandPath -Action Put -Id $Id -Local $m.FullName -Remote ($dir + '\ssh-server\' + $m.Name)
                if ($LASTEXITCODE -ne 0) { Fail ('copying ' + $m.Name + ' failed') }
            }
            # 5 Dec 26 - THE RELEASE LAYOUT, continued: clients\Windows64 (the clean-room client library, stage-clients.ps1) beside the
            # installer goes beside it on the clone.  sd.iss installs usr\bin\sdclilib.dll from {src}\clients\Windows64 and skips it
            # silently when the folder is absent - round J's T11 (RELEASE_1.1 465) found no client library on the clone for that reason.
            $cl = @(Get-ChildItem -LiteralPath (Join-Path (Split-Path -Parent $Installer) 'clients\Windows64') -File -ErrorAction SilentlyContinue |
                    Where-Object { $_.Name -like '*.dll' -or $_.Name -like '*.dll.a' })
            foreach ($c in $cl) {
                & $PSCommandPath -Action Put -Id $Id -Local $c.FullName -Remote ($dir + '\clients\Windows64\' + $c.Name)
                if ($LASTEXITCODE -ne 0) { Fail ('copying clients\Windows64\' + $c.Name + ' failed') }
            }
            Say ('beside the installer on the clone: clients\Windows64 ' + $cl.Count + ' file(s)' + $(if ($cl.Count) { ' (' + (($cl | ForEach-Object { $_.Name }) -join ', ') + ')' } else { ' - none beside ' + $Installer + ': the install will have no client library' }))
            # Fable 4 Dec 26: Solo's installer REFUSES a package without ssh-server\*.msi AND python\python-3*-amd64.exe beside it
            # (sd-solo.iss ~1047, the owner's 27 Sep ruling), with a MsgBox /SUPPRESSMSGBOXES does not answer.  Both go, or no install.
            if ($isSolo) {
                $py = @(Get-ChildItem -LiteralPath (Join-Path (Split-Path -Parent $Installer) 'python') -Filter 'python-3*-amd64.exe' -ErrorAction SilentlyContinue)
                $ms = @(Get-ChildItem -LiteralPath (Join-Path (Split-Path -Parent $Installer) 'ssh-server') -Filter '*.msi' -ErrorAction SilentlyContinue)
                if ($py.Count -lt 1 -or $ms.Count -lt 1) { Fail ('Solo''s package needs ssh-server\*.msi and python\python-3*-amd64.exe beside ' + $Installer + ': found ' + $ms.Count + ' and ' + $py.Count) }
                & $PSCommandPath -Action Put -Id $Id -Local $py[0].FullName -Remote ($dir + '\python\' + $py[0].Name)
                if ($LASTEXITCODE -ne 0) { Fail ('copying ' + $py[0].Name + ' failed') }
                Say ('beside the installer on the clone: ssh-server\' + $ms[0].Name + ', python\' + $py[0].Name)
            }
        } finally {
            Remove-Item -LiteralPath $ans, $acct -Force -ErrorAction SilentlyContinue
            Say ('local answer files deleted: ' + (-not (Test-Path -LiteralPath $ans) -and -not (Test-Path -LiteralPath $acct)))
        }
        # 03 Dec 26 - FROM A SIGNED-IN DESKTOP, NOT FROM ssh.  The first silent install ran setup from tester's ssh session: SD
        # grants administration only to an elevated process ON A DESKTOP (kernel.c 345-393, the owner's 5 Sep ruling), so every
        # internal SDSYS session the installer opens was refused 10002 and the accounts were never set up.  So, as a person would:
        # tester gets a generated password and signs in by itself after a reboot, and a task at that sign-in runs setup with the
        # highest run level on that desktop.  The task script then turns the automatic sign-in off again and removes itself.
        # The password reaches the clone in a script file (scp), never on a command line; that file deletes itself.
        $taskArg = if ($Tasks -ne '') { ' /TASKS="' + $Tasks + '"' } else { '' }
        if ($isSolo) { $taskArg = ' /ACCOUNTPASSWORDFILE="' + $dir + '\acct.txt"' }
        # Solo's installer leaves both answer files to its caller ("The file is the caller's to delete", sd-solo.iss): deleted
        # right after setup, and their absence written to run-install.log, which the judging below requires.
        $soloClean = if ($isSolo) { "Remove-Item -LiteralPath '$dir\acct.txt', '$dir\sd-solo-setup.conf' -Force -ErrorAction SilentlyContinue; " +
                                    "('solo answer files gone: ' + (-not (Test-Path -LiteralPath '$dir\acct.txt') -and -not (Test-Path -LiteralPath '$dir\sd-solo-setup.conf'))) | Add-Content `$log" } else { "" }
        $testerPw = New-TestPassword
        Add-Content -LiteralPath $sec -Value ('tester-password=' + $testerPw) -Encoding ASCII
        $wlKey = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon'
        $runPs = @(
            "`$log = '$dir\run-install.log'",
            # the task fires at EVERY sign-in, and ForceAutoLogon may sign in more than once: setup runs once
            "if (Test-Path -LiteralPath `$log) { ('again at ' + (Get-Date -Format s) + ', setup not run twice') | Add-Content `$log; exit 0 }",
            "`$me = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())",
            "('start ' + (Get-Date -Format s) + ' user=' + `$env:USERNAME + ' session=' + (Get-Process -Id `$PID).SessionId + ' elevated=' + `$me.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) | Set-Content `$log",
            "('sshd before setup: ' + ((@('C:\Windows\System32\OpenSSH\sshd.exe', 'C:\Program Files\OpenSSH\sshd.exe') | ForEach-Object { `$_ + '=' + (Test-Path -LiteralPath `$_) }) -join ', ')) | Add-Content `$log",
            $(if ($Ui) {
                "& powershell.exe -NoProfile -ExecutionPolicy Bypass -File '$dir\src\sdb_ai\sd64\gplbld\witness-vm-ui.ps1' -Only coreinst *>&1 | Out-File -LiteralPath '$dir\ui-install.log' -Encoding ascii -Width 250; " +
                "('ui witness exit ' + `$LASTEXITCODE) | Add-Content `$log; ('ui answers file gone: ' + (-not (Test-Path -LiteralPath '$dir\ui-answers.txt'))) | Add-Content `$log"
            } else {
                "`$p = Start-Process -FilePath '$dir\$exeName' -ArgumentList '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /LOG=`"$dir\setup.log`"$taskArg' -Wait -PassThru; ('setup exit ' + `$p.ExitCode) | Add-Content `$log"
            }),
            $soloClean,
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
        # 4 Dec 26 - -RemoveOpenSsh (RELEASE_1.1 439, 449): the template's OpenSSH server (the Windows capability) is taken off
        # AFTER everything is copied (scp needs it) and BEFORE setup, so SD meets a machine with no ssh server.  Both sshd.exe
        # paths sd.iss SshdInstalled reads are printed before and after; either still there fails the step.
        if ($RemoveOpenSsh) {
            $rm = "`$p = @('C:\Windows\System32\OpenSSH\sshd.exe', 'C:\Program Files\OpenSSH\sshd.exe'); " +
                  "'before: ' + ((`$p | ForEach-Object { `$_ + '=' + (Test-Path -LiteralPath `$_) }) -join ', '); " +
                  "'capabilities: ' + ((Get-WindowsCapability -Online -Name 'OpenSSH.Server*' | ForEach-Object { `$_.Name + '=' + `$_.State }) -join ', '); " +
                  "Stop-Service sshd -Force -ErrorAction SilentlyContinue; " +
                  "Get-WindowsCapability -Online -Name 'OpenSSH.Server*' | Where-Object { `$_.State -eq 'Installed' } | ForEach-Object { `$r = Remove-WindowsCapability -Online -Name `$_.Name; 'removed ' + `$_.Name + ' restart needed=' + `$r.RestartNeeded }; " +
                  "'after (files may go only at the reboot): ' + ((`$p | ForEach-Object { `$_ + '=' + (Test-Path -LiteralPath `$_) }) -join ', '); " +
                  "'capabilities after: ' + ((Get-WindowsCapability -Online -Name 'OpenSSH.Server*' | ForEach-Object { `$_.Name + '=' + `$_.State }) -join ', '); " +
                  "'sshd service: ' + [bool](Get-Service sshd -ErrorAction SilentlyContinue)"
            # -KeepLeftover (RELEASE_1.1 466's witness): the removed server's folder and rules stay, as a real removal leaves them
            if ($KeepLeftover) {
                $rm += "; 'leftover kept: C:\ProgramData\ssh\sshd_config=' + (Test-Path -LiteralPath 'C:\ProgramData\ssh\sshd_config')"
            } else { $rm += "; " +
                  "if (Test-Path -LiteralPath 'C:\ProgramData\ssh') { Rename-Item -LiteralPath 'C:\ProgramData\ssh' -NewName 'ssh.left-by-removal' -Force }; " +
                  "'leftover C:\ProgramData\ssh set aside: ' + (-not (Test-Path -LiteralPath 'C:\ProgramData\ssh')) + ' (now at C:\ProgramData\ssh.left-by-removal: ' + (Test-Path -LiteralPath 'C:\ProgramData\ssh.left-by-removal') + ')'; " +
                  "Get-NetFirewallRule -ErrorAction SilentlyContinue | Where-Object { `$_.Name -like 'OpenSSH*' } | ForEach-Object { Remove-NetFirewallRule -Name `$_.Name; 'leftover rule removed: ' + `$_.Name }; " +
                  "'OpenSSH rules left: ' + @(Get-NetFirewallRule -ErrorAction SilentlyContinue | Where-Object { `$_.Name -like 'OpenSSH*' }).Count" }
            $r = Invoke-AgentExec $rm 900
            Say ('remove OpenSSH (exit ' + $r[0] + '):')
            Write-Output $r[1]
            # Fable 4 Dec 26: a capability removal may finish only at the reboot, so here only the capability state is judged;
            # the two sshd.exe paths are judged in run-install.log, written just before setup runs (after the reboot).
            if ($r[1] -notmatch '(?m)^capabilities after: ') { Fail 'the removal did not report the capability state' }
            if ($r[1] -match '(?m)^capabilities after: .*=Installed') { Fail 'the OpenSSH server capability is still Installed after the removal' }
            # 4 Dec 26 - Tier 1: a removal leaves C:\ProgramData\ssh\sshd_config (and possibly the capability's firewall rule)
            # behind, and ssh-preflight refuses that machine (RELEASE_1.1 466).  -RemoveOpenSsh models a machine that NEVER
            # had a server, so both are set aside; the leftover config is kept beside it, the snapshot restores everything.
            if ($KeepLeftover) {
                if ($r[1] -notmatch '(?m)^leftover kept: C:\\ProgramData\\ssh\\sshd_config=True') { Fail '-KeepLeftover: no sshd_config was left to keep' }
            } else {
                if ($r[1] -notmatch '(?m)^leftover C:\\ProgramData\\ssh set aside: True') { Fail 'C:\ProgramData\ssh is still on the clone' }
                if ($r[1] -notmatch '(?m)^OpenSSH rules left: 0\s*$') { Fail 'an OpenSSH firewall rule is still on the clone' }
            }
        }
        # Fable 4 Dec 26: run-install.ps1 runs setup only when its log is absent, so a reinstall on the same clone would find the
        # last install's log and skip setup; both logs of the last install are deleted first and their absence printed.
        $r = Invoke-AgentExec ("Remove-Item -LiteralPath '$dir\run-install.log', '$dir\setup.log' -Force -ErrorAction SilentlyContinue; " +
                               "'last install''s logs gone: ' + (-not (Test-Path -LiteralPath '$dir\run-install.log') -and -not (Test-Path -LiteralPath '$dir\setup.log'))") 60
        Say ($r[1].Trim())
        if ($r[1] -notmatch 'logs gone: True') { Fail 'the last install''s run-install.log or setup.log is still on the clone' }
        # 4 Dec 26 - THROUGH THE GUEST AGENT, NOT ssh (as the steps after the install): with -RemoveOpenSsh there is no ssh by now.
        # As SYSTEM the script sets tester's password and Winlogon (HKLM) and registers tester's task exactly as before.
        $r = Invoke-AgentExec ('powershell -NoProfile -ExecutionPolicy Bypass -File ' + $dir + '\setup-autologon.ps1') 120
        Say ('setup-autologon: ' + $r[1].Trim())
        if ($r[1] -notmatch 'this script deleted: True') { Fail 'the automatic sign-in was not set up' }
        Say 'rebooting the clone; tester signs in by itself and the task runs setup on that desktop'
        $script:PveSoft = $true       # Fable 4 Dec 26: without it an agent error at the reboot is Fail, not the catch below
        try { $null = Invoke-AgentExec 'Restart-Computer -Force' 30 } catch { Say ('restart request: ' + $_.Exception.Message + ' (expected while it goes down)') }
        Start-Sleep -Seconds 60
        # 4 Dec 26 - MEASURED ON CLONE 201: the first automatic sign-in after tester's password is changed is signed out by the
        # session ~8 s in (4647) and Windows clears AutoAdminLogon/DefaultUserName (DefaultPassword stays); the next boot's
        # sign-in holds.  So: if after 150 s of uptime setup has not started and nobody is signed in, the sign-in is re-armed
        # (no password sent: the stored one survives) and the clone rebooted - at most twice.  Each re-arm is printed.
        $script:PveSoft = $true
        $done = $false
        $runLog = ''
        $rearms = 0
        $rearm = "`$w='HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon'; Remove-ItemProperty `$w -Name AutoLogonCount -ErrorAction SilentlyContinue; " +
                 "Set-ItemProperty `$w -Name AutoAdminLogon -Value '1'; Set-ItemProperty `$w -Name DefaultUserName -Value 'tester'; " +
                 "Set-ItemProperty `$w -Name DefaultDomainName -Value `$env:COMPUTERNAME; Restart-Computer -Force"
        for ($i = 0; $i -lt $(if ($Ui) { 100 } else { 70 }) -and -not $done; $i++) {
            try {
                $r = Invoke-AgentExec ("'up ' + [int]((Get-Date) - (Get-CimInstance Win32_OperatingSystem).LastBootUpTime).TotalSeconds; " +
                                       "'desktop ' + [bool](Get-Process explorer -ErrorAction SilentlyContinue); " +
                                       "Get-Content -LiteralPath '" + $dir + "\run-install.log' -ErrorAction SilentlyContinue") 60
                if ($r[1] -match '(?m)^done ') { $done = $true; $runLog = $r[1]; Write-Output $r[1]; break }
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
        if ($runLog -notmatch '(?m)^sshd before setup: ') { Fail 'run-install.log does not say which sshd.exe was there before setup' }
        if ($RemoveOpenSsh -and $runLog -notmatch '(?m)^sshd before setup: .*sshd\.exe=False, .*sshd\.exe=False\s*$') {
            Fail 'an sshd.exe was still on the clone when setup started, after the removal and the reboot'
        }
        if ($isSolo) {
            # 4 Dec 26 - SOLO IS JUDGED ON ITS OWN LOG (sd-solo.iss): the control file's and the account file's fate (PasswordFate),
            # then the two steps' exit lines (AppendSummary).  A refused password, an ignored file, a question asked, "NOT
            # INSTALLED", "steps not completed" or a non-zero exit fails it.
            $r = Invoke-AgentExec ("'sd-solo.exe there: ' + (Test-Path -LiteralPath 'C:\Users\tester\SDCoreSolo\usr\bin\sd-solo.exe'); " +
                                   "Select-String -LiteralPath '$dir\setup.log' -Pattern 'SD Core Solo: (control file|command line account|/ACCOUNTPASSWORDFILE|NOT INSTALLED|steps not completed|solo-setup \(exit|solo-machine \S+ \(exit|python \(exit)' | ForEach-Object { `$_.Line }")
            Write-Output $r[1]
            $wants = @('setup exit 0', 'solo answer files gone: True')
            foreach ($w in $wants) { if ($runLog -notmatch ('(?m)^' + [regex]::Escape($w) + '\s*$')) { Fail ('run-install.log does not say: ' + $w) } }
            $wants = @('sd-solo.exe there: True', 'sd-solo-setup.conf; admin-password given, accepted', 'acct.txt": given, accepted',
                       'SD Core Solo: solo-setup (exit 0)', 'SD Core Solo: solo-machine Install (exit 0)')
            foreach ($w in $wants) { if ($r[1] -notmatch [regex]::Escape($w)) { Fail ('setup.log does not say: ' + $w) } }
            # Fable 4 Dec 26: only Setup's own lines are read (selected above) - the step reports AppendSummary copies in carry
            # "0 refused", "must be refused" and "asked for: open" on a good install.
            if ($r[1] -match 'given, refused|IGNORED|asked for|NOT INSTALLED|steps not completed|\(exit [1-9]') { Fail 'setup.log has a refusal, an ignored file, a question or a failed step (above)' }
            $st = Read-State; Set-Field $st 'installedTree' $man[0]; Set-Field $st 'installedManifest' $man[1]; Set-Field $st 'installedProduct' 'Solo'; Save-State $st
            Say ('Solo install done: both answer files deleted, both passwords accepted, solo-setup and solo-machine exit 0; installed from ' + $man[1])
            exit 0
        }
        if ($Ui) {
            # 5 Dec 26 - -Ui is judged on the witness's own log (its verdicts and summary) and run-install's two lines; the PNGs stay on
            # the clone in the zip the log names (SHOTS ...), for Fetch.  The installed state is recorded only on a passing witness.
            $r = Invoke-AgentExec ("Get-Content -LiteralPath '$dir\ui-install.log' -ErrorAction SilentlyContinue") 120
            Write-Output $r[1]
            foreach ($w in @('ui witness exit 0', 'ui answers file gone: True')) { if ($runLog -notmatch ('(?m)^' + [regex]::Escape($w) + '\s*$')) { Fail ('run-install.log does not say: ' + $w + ' (the witness log above)') } }
            $st = Read-State; Set-Field $st 'installedTree' $man[0]; Set-Field $st 'installedManifest' $man[1]; Set-Field $st 'installedProduct' 'Core'; Save-State $st
            Say ('install done at its screens (witness-vm-ui coreinst exit 0); installed from ' + $man[1])
            exit 0
        }
        $r = Invoke-AgentExec ("'answer file still there: ' + (Test-Path '$dir\sd-setup.conf'); " +
                               "Select-String -LiteralPath '$dir\setup.log' -Pattern 'SD: silent install|refusing|exited [1-9]' | ForEach-Object { `$_.Line.Substring(24) }; " +
                               "'--- finish-install-silent.log'; Get-Content 'C:\ProgramData\SD\finish-install-silent.log' -ErrorAction SilentlyContinue | " +
                               "Where-Object { `$_ -match 'answer|password|exit|ERROR|silent' }")
        Write-Output $r[1]
        if ($r[1] -notmatch 'answer file still there: False') { Fail 'the answer file is still on the clone' }
        if ($r[1] -notmatch 'silent install done') { Fail 'finish-install did not finish (its log above)' }
        # 5 Dec 26 (Fable, round K review): clients\ went beside the installer, so the install must have put the client library in
        # usr\bin; sd.iss skips it silently when it cannot.  Read back here, before any snapshot is replaced.
        if ($cl.Count -gt 0) {
            $rc = Invoke-AgentExec "'client library installed: ' + (Test-Path 'C:\Program Files\SD\usr\bin\sdclilib.dll')"
            Write-Output $rc[1]
            if ($rc[1] -notmatch 'client library installed: True') { Fail 'clients\ was beside the installer but usr\bin\sdclilib.dll is not installed' }
        }
        # 4 Dec 26: "done" is not enough - clone 201 finished with both SD passwords unset; each password is required by its line
        # -KeptReinstall (Fable 4 Dec 26): over a kept database tester's SD Core password stays and finish-install says so
        # (finish-install.ps1, "already has an SD Core password; the answer file's is not used").
        $testerLine = $(if ($KeptReinstall) { 'tester already has an SD Core password; the answer file''s is not used' } else { 'tester SD Core password: set from the answer file' })
        Say ('wanted for tester: ' + $testerLine)
        foreach ($want in @('SDSYS Windows password: set from the answer file', 'SDSYS SD Core password: set from the answer file', $testerLine)) {
            if ($r[1] -notmatch [regex]::Escape($want)) { Fail ('finish-install''s log does not say: ' + $want) }
        }
        if ($r[1] -match 'a password step FAILED|ERROR:') { Fail 'finish-install reported a failed step (its log above)' }
        $st = Read-State; Set-Field $st 'installedTree' $man[0]; Set-Field $st 'installedManifest' $man[1]; Set-Field $st 'installedProduct' 'Core'; Save-State $st
        Say ('install done: answer file deleted, three passwords set, the check ran; installed from ' + $man[1])
    }
    'PutTree' {
        # 4 Dec 26 - THE SOURCE TREE ON THE CLONE, for the verifiers: every step calls assert-current, which compares the
        # installed tree with the sdb_ai\sd64 beside it (sources, bin\, sdsys\) by content and modification time.  So this tree,
        # zipped with its file times, is unpacked at C:\sdw\src\sdb_ai\sd64.  Before the install: ssh is open then.
        Assert-FreePass
        $man = Get-Manifest
        $sd64 = Split-Path -Parent $PSScriptRoot
        $zip = Join-Path $StateDir ($Id.ToString() + '-sd64.zip')
        Remove-Item -LiteralPath $zip -Force -ErrorAction SilentlyContinue
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        [IO.Compression.ZipFile]::CreateFromDirectory($sd64, $zip, [IO.Compression.CompressionLevel]::Fastest, $true)
        Say ('zipped ' + $sd64 + ' (' + (Get-Item -LiteralPath $zip).Length + ' bytes)')
        try {
            & $PSCommandPath -Action Put -Id $Id -Local $zip -Remote 'C:\sdw\sd64.zip'
            if ($LASTEXITCODE -ne 0) { Fail 'copying the tree failed' }
        } finally { Remove-Item -LiteralPath $zip -Force -ErrorAction SilentlyContinue }
        $ip = Get-Ip
        $r = Invoke-CloneSsh $ip ("Add-Type -AssemblyName System.IO.Compression.FileSystem; New-Item -ItemType Directory -Force C:\sdw\src\sdb_ai | Out-Null; " +
                                  "[IO.Compression.ZipFile]::ExtractToDirectory('C:\sdw\sd64.zip', 'C:\sdw\src\sdb_ai'); Remove-Item C:\sdw\sd64.zip; " +
                                  "'files ' + @(Get-ChildItem -Recurse -File C:\sdw\src\sdb_ai\sd64).Count + '; assert-current there: ' + (Test-Path C:\sdw\src\sdb_ai\sd64\gplbld\assert-current.ps1)")
        Say ('unpacked: ' + $r[1].Trim())
        if ($r[1] -notmatch 'assert-current there: True') { Fail 'the tree is not on the clone' }
        # 4 Dec 26 - PYTHON ON THE CLONE: assert-current asks stage.py for the install's names; the template has only the Store
        # stub, which exits 9009, and every step then refused STALE (clone 201, run c2010230).  This machine's own Python is
        # copied (no download), zipped once and cached, unpacked under Program Files and put FIRST on the machine PATH.
        $pyHome = (& python -c "import sys; print(sys.base_prefix)" | Select-Object -First 1).Trim()
        $pyLeaf = Split-Path -Leaf $pyHome
        $pyDest = 'C:\Program Files\' + $pyLeaf
        $r = Invoke-CloneSsh $ip ("Test-Path '" + $pyDest + "\python.exe'")
        if ($r[1].Trim() -ne 'True') {
            $pyZip = Join-Path $StateDir ('python-' + $pyLeaf + '.zip')
            if (-not (Test-Path -LiteralPath $pyZip)) {
                [IO.Compression.ZipFile]::CreateFromDirectory($pyHome, $pyZip, [IO.Compression.CompressionLevel]::Fastest, $true)
            }
            Say ('copying this machine''s ' + $pyHome + ' (' + (Get-Item -LiteralPath $pyZip).Length + ' bytes zipped) to the clone')
            & $PSCommandPath -Action Put -Id $Id -Local $pyZip -Remote 'C:\sdw\python.zip'
            if ($LASTEXITCODE -ne 0) { Fail 'copying Python failed' }
        }
        $r = Invoke-CloneSsh $ip ("if (-not (Test-Path '" + $pyDest + "\python.exe')) { Add-Type -AssemblyName System.IO.Compression.FileSystem; " +
                                  "[IO.Compression.ZipFile]::ExtractToDirectory('C:\sdw\python.zip', 'C:\Program Files'); Remove-Item C:\sdw\python.zip }; " +
                                  "`$m = [Environment]::GetEnvironmentVariable('Path', 'Machine'); if (-not `$m.StartsWith('" + $pyDest + ";')) { " +
                                  "[Environment]::SetEnvironmentVariable('Path', ('" + $pyDest + ";" + $pyDest + "\Scripts;' + `$m), 'Machine') }; " +
                                  "& '" + $pyDest + "\python.exe' --version; 'machine PATH starts: ' + ([Environment]::GetEnvironmentVariable('Path', 'Machine')).Substring(0, 60)")
        Say ('python on the clone: ' + ($r[1].Trim() -replace "`r?`n", '; '))
        if ($r[1] -notmatch 'Python 3\.\d+' -or $r[1] -notmatch [regex]::Escape('machine PATH starts: ' + $pyDest)) { Fail 'Python is not on the clone''s machine PATH' }
        if ((Get-SdTreeState) -ne $man[0]) { Fail 'the tree here changed while it was being copied: PutTree again' }
        $st = Read-State; Set-Field $st 'tree' $man[0]; Set-Field $st 'manifest' $man[1]
        Set-Field $st 'coreTree' (Get-RepoTree 'SDCore4Windows'); Set-Field $st 'soloTree' (Get-RepoTree 'SDCore4WindowsSolo'); Save-State $st
        Say ('source on the clone: ' + $man[1])
    }
    'SignInSdsys' {
        # 4 Dec 26 - SDSYS SIGNED IN AT THE CONSOLE, as the verifiers' SDSYS seat needs (sdsys-seat.ps1).  Its test password is
        # this clone's sdsys-password (the answer file's).  It reaches the clone in a script written through the guest agent,
        # which deletes itself; it is never on a command line.  Then a reboot, and a dropped first sign-in re-armed (InstallCore).
        $sec = Join-Path $StateDir ($Id.ToString() + '.secrets')
        $pwLine = @(Get-Content -LiteralPath $sec | Where-Object { $_ -like 'sdsys-password=*' })
        if ($pwLine.Count -ne 1) { Refuse ('no sdsys-password for clone ' + $Id + ' in ' + $sec) }
        $pw = $pwLine[0].Substring('sdsys-password='.Length)
        $wl = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon'
        $script = @(
            "`$w = '$wl'",
            "Remove-ItemProperty `$w -Name AutoLogonCount -ErrorAction SilentlyContinue",
            "Set-ItemProperty `$w -Name AutoAdminLogon -Value '1'",
            "Set-ItemProperty `$w -Name DefaultUserName -Value 'SDSYS'",
            "Set-ItemProperty `$w -Name DefaultDomainName -Value `$env:COMPUTERNAME",
            "Set-ItemProperty `$w -Name DefaultPassword -Value '$pw'",
            "Remove-Item -LiteralPath `$PSCommandPath -Force"
        ) -join "`r`n"
        $pw = $null
        $tmpScript = Join-Path $StateDir ($Id.ToString() + '-signin-sdsys.ps1')
        try {
            [IO.File]::WriteAllText($tmpScript, $script, [Text.Encoding]::ASCII)
            $null = Invoke-Pve 'POST' ('/nodes/' + $Node + '/qemu/' + $Id + '/agent/file-write') @{ file = 'C:\sdw\signin-sdsys.ps1'; 'content@' = $tmpScript }
        } finally { Remove-Item -LiteralPath $tmpScript -Force -ErrorAction SilentlyContinue }
        $script = $null
        $script:PveSoft = $true       # the command reboots the clone, so its status read may find the agent gone
        $r = Invoke-AgentExec "powershell -NoProfile -ExecutionPolicy Bypass -File C:\sdw\signin-sdsys.ps1; 'script deleted: ' + (-not (Test-Path C:\sdw\signin-sdsys.ps1))" 60
        Say ('sign-in set for SDSYS; ' + ($r[1] -split "`n" | Select-Object -Last 1))
        if ($r[1] -notmatch 'script deleted: True') { Fail 'the SDSYS sign-in script did not run and delete itself' }
        try { $null = Invoke-AgentExec 'Restart-Computer -Force' 20 } catch { }
        $script:PveSoft = $false
        Start-Sleep -Seconds 60
        $script:PveSoft = $true
        $rearm = "`$w='$wl'; Remove-ItemProperty `$w -Name AutoLogonCount -ErrorAction SilentlyContinue; Set-ItemProperty `$w -Name AutoAdminLogon -Value '1'; " +
                 "Set-ItemProperty `$w -Name DefaultUserName -Value 'SDSYS'; Set-ItemProperty `$w -Name DefaultDomainName -Value `$env:COMPUTERNAME; Restart-Computer -Force"
        $ok = $false; $rearms = 0
        for ($i = 0; $i -lt 40 -and -not $ok; $i++) {
            try {
                $r = Invoke-AgentExec ("'up ' + [int]((Get-Date) - (Get-CimInstance Win32_OperatingSystem).LastBootUpTime).TotalSeconds; " +
                                       "'owners ' + ((Get-CimInstance Win32_Process -Filter `"Name='explorer.exe'`" | ForEach-Object { (Invoke-CimMethod -InputObject `$_ -MethodName GetOwner).User }) -join ',')") 60
                $up = 0; if ($r[1] -match '(?m)^up (\d+)') { $up = [int]$Matches[1] }
                if ($r[1] -match '(?m)^owners .*\bSDSYS\b') {
                    if ($up -gt 90) { $ok = $true; Say ('SDSYS is signed in and stayed (' + $up + ' s since boot)') } else { Start-Sleep -Seconds 20 }
                    continue
                }
                if ($up -gt 150) {
                    if ($rearms -ge 2) { Fail 'SDSYS not signed in after two re-armed reboots' }
                    $rearms++
                    Say ('SDSYS not signed in ' + $up + ' s after boot: re-arming, reboot ' + $rearms)
                    try { $null = Invoke-AgentExec $rearm 30 } catch { }
                    Start-Sleep -Seconds 60
                    continue
                }
                Start-Sleep -Seconds 20
            } catch { Start-Sleep -Seconds 20 }
        }
        $script:PveSoft = $false
        if (-not $ok) { Fail 'SDSYS was not seen signed in' }
    }
    'SignInTester' {
        # 4 Dec 26 - TESTER SIGNED IN BESIDE SDSYS, as the owner's host has Don beside SDSYS.  The verifiers' caller must be an
        # elevated INTERACTIVE administrator (kernel.c 345-393): ssh, an S4U task and SYSTEM are not.  A task "Interactive" runs
        # only in a session the account already has (sdsys-seat.ps1), so tester needs a real one.  As a person would: SDSYS's
        # console session (SignInSdsys) is disconnected, and tester's name and password are TYPED at the sign-in screen through
        # Proxmox's sendkey, one key per call, each key name sent from a file (never on a command line).  The sign-in screen is
        # first made plain (name and password fields, no tiles, no lock screen, no Ctrl+Alt+Del) so the typing is not blind to
        # layout.  The outcome is read back: both accounts own an explorer.exe, tester's session Active.
        $sec = Join-Path $StateDir ($Id.ToString() + '.secrets')
        $pwLine = @(Get-Content -LiteralPath $sec | Where-Object { $_ -like 'tester-password=*' })
        if ($pwLine.Count -ne 1) { Refuse ('no tester-password for clone ' + $Id + ' in ' + $sec) }
        $chars = $pwLine[0].Substring('tester-password='.Length).ToCharArray()
        $pwLine = $null
        $shifted = @{ '!' = 'shift-1'; '@' = 'shift-2'; '#' = 'shift-3'; '%' = 'shift-5'; '^' = 'shift-6'; '_' = 'shift-minus'; '+' = 'shift-equal'; '?' = 'shift-slash' }
        $plain = @{ '-' = 'minus'; '=' = 'equal' }
        function Get-KeyName([char] $c) {
            $s = [string]$c
            if ($s -cmatch '^[a-z0-9]$') { return $s }
            if ($s -cmatch '^[A-Z]$') { return ('shift-' + $s.ToLower()) }
            if ($shifted.ContainsKey($s)) { return $shifted[$s] }
            if ($plain.ContainsKey($s)) { return $plain[$s] }
            Refuse 'the test password holds a character with no key mapping'
        }
        $keys = @('t', 'e', 's', 't', 'e', 'r', 'tab') + @($chars | ForEach-Object { Get-KeyName $_ }) + @('ret')
        $chars = $null
        $owners = "'owners ' + ((Get-CimInstance Win32_Process -Filter `"Name='explorer.exe'`" | ForEach-Object { (Invoke-CimMethod -InputObject `$_ -MethodName GetOwner).User } | Sort-Object -Unique) -join ',')"
        $r = Invoke-AgentExec ($owners + "; quser 2>&1 | Out-String") 60
        Write-Output $r[1]
        if ($r[1] -notmatch '(?m)^owners .*\bSDSYS\b') { Refuse 'SDSYS is not signed in: SignInSdsys first' }
        if ($r[1] -match '(?m)^owners .*\btester\b') { Say 'tester is already signed in'; exit 0 }
        $pol = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'
        $per = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Personalization'
        $r = Invoke-AgentExec ("Set-ItemProperty '$pol' -Name DontDisplayLastUserName -Value 1 -Type DWord; Set-ItemProperty '$pol' -Name DisableCAD -Value 1 -Type DWord; " +
                               "New-Item -Force '$per' | Out-Null; Set-ItemProperty '$per' -Name NoLockScreen -Value 1 -Type DWord; " +
                               "'sign-in screen: DontDisplayLastUserName=' + (Get-ItemProperty '$pol').DontDisplayLastUserName + ' DisableCAD=' + (Get-ItemProperty '$pol').DisableCAD + ' NoLockScreen=' + (Get-ItemProperty '$per').NoLockScreen; " +
                               "`$sid = ((quser 2>`$null) | Where-Object { `$_ -match '^\s*>?sdsys\s' } | ForEach-Object { (`$_ -split '\s+' | Where-Object { `$_ -match '^\d+$' })[0] }); " +
                               "'SDSYS session ' + `$sid; tsdiscon `$sid; Start-Sleep -Seconds 3; quser 2>&1 | Out-String") 60
        Write-Output $r[1]
        if ($r[1] -notmatch 'NoLockScreen=1') { Fail 'the sign-in screen was not made plain' }
        for ($try = 1; $try -le 2; $try++) {
            Start-Sleep -Seconds 10
            Say ('typing tester''s name and password at the console (' + $keys.Count + ' keys, attempt ' + $try + ')')
            foreach ($k in @('esc') + $keys) {
                $kf = Join-Path $StateDir ('key-' + [guid]::NewGuid().ToString('N') + '.txt')
                try {
                    [IO.File]::WriteAllText($kf, $k)
                    $null = Invoke-Pve 'PUT' ('/nodes/' + $Node + '/qemu/' + $Id + '/sendkey') @{ 'key@' = $kf }
                } finally { Remove-Item -LiteralPath $kf -Force -ErrorAction SilentlyContinue }
                Start-Sleep -Milliseconds 150
            }
            $seen = $false
            for ($i = 0; $i -lt 12 -and -not $seen; $i++) {
                Start-Sleep -Seconds 10
                $r = Invoke-AgentExec ($owners + "; quser 2>&1 | Out-String") 60
                if ($r[1] -match '(?m)^owners .*\btester\b' -and $r[1] -match '(?m)^owners .*\bSDSYS\b') { $seen = $true }
            }
            Write-Output $r[1]
            if ($seen) { break }
            Say ('tester not signed in after attempt ' + $try)
        }
        $keys = $null
        if (-not $seen) { Fail 'tester did not sign in beside SDSYS' }
        Say 'tester and SDSYS are both signed in (read back above)'
    }
    'RunStep' {
        # 4 Dec 26 - ONE VERIFIER STEP, ELEVATED, ON THE CLONE: VerifyInstall2.ps1 -Run c<id><n> -Only <step> from the tree PutTree
        # unpacked, started by a task as tester with LogonType INTERACTIVE and RunLevel Highest, so it runs inside tester's own
        # signed-in session (SignInTester) with an elevated interactive token, as the owner's elevated shell does.  S4U was tried
        # first and refused ("Access is denied"); it would have had no INTERACTIVE SID anyway.  The step's first lines print the
        # identity, elevation and S-1-5-4 it ran with; a step that ran as anyone else, or not elevated and interactive, fails.
        # Its whole output goes to a log, which is printed here, and its exit code is this action's.
        if ($Step -eq '') { Refuse 'RunStep needs -Step <verifier name>' }
        # 4 Dec 26: a witness-vm-* script (not a VerifyInstall2 step) runs as itself with -Only <Sections>, under the same caller rules.
        # Both names go into the runner script, so they are held to letters, digits, "-" and ",".
        if ($Step -notmatch '^[A-Za-z0-9-]+$') { Refuse ('-Step ' + $Step + ' is not a plain name') }
        $isWit = $Step -like 'witness-vm-*'
        if ($isWit -and $Sections -notmatch '^[a-z0-9]+(,[a-z0-9]+)*$') { Refuse ('a witness-vm script needs -Sections a[,b...] (letters and digits): ' + $Sections) }
        if (-not $isWit -and $Sections -ne '') { Refuse '-Sections is only for a witness-vm script' }
        $st = Read-State
        if ($st.installedProduct -eq 'Solo' -and -not $isWit) { Refuse ('the clone has SD Core Solo installed: ' + $Step + ' is a VerifyInstall2 step for SD Core') }
        $now = Get-Manifest
        Say ('here now:          ' + $now[1])
        Say ('source on clone:   ' + $(if ($st.manifest) { $st.manifest } else { '(none: PutTree not run)' }))
        Say ('installed from:    ' + $(if ($st.installedManifest) { $st.installedManifest } else { '(none: InstallCore not run)' }))
        if (($st.tree -ne $now[0] -or $st.installedTree -ne $now[0]) -and -not $Patch) {
            Refuse 'the clone''s source or install is not the tree here now: Rollback to a snapshot before the change, then PutTree and InstallCore (or -Patch, verifier scripts only)'
        }
        if ($st.tree -ne $now[0]) {
            # 4 Dec 26 - -Patch, FABLE'S CONDITION 2: a verifier script may be hot-patched onto an installed clone; nothing else.
            # The installed tree must be the clone's source tree, the Solo tree unchanged, and every Core file that differs a
            # verify-*.ps1 that stage.py and sd.iss do not name (so not shipped) - or this harness, which never goes to the clone.
            # Each patched file is copied by the guest agent and its SHA-256 read back; the run says PATCHED.
            if ($st.installedTree -ne $st.tree) { Refuse 'the clone was installed from another tree than its source: no patching' }
            # 4 Dec 26 (round 2 was refused here): HOST-ONLY TOOLS may differ in either tree - they run on this computer, never on
            # the clone - and are reported, not sent.  A named list, not a pattern: anything else that differs is refused.  It holds
            # only while no free guard (six name these files) is ever run on a clone (Fable, 4 Dec: VerifyInstall2 and verify-* never do).
            $hostOnly = @('sdb_ai/sd64/gplbld/clone-witness.ps1', 'sdb_ai/sd64/gplbld/check-free-tier.ps1', 'sdb_ai/sd64/gplbld/free-pass.ps1',
                          'sdb_ai/sd64/gplbld/witness-reach-host.ps1')
            $soloNow = Get-RepoTree 'SDCore4WindowsSolo'
            $coreNow = Get-RepoTree 'SDCore4Windows'
            $coreDir = Join-Path $script:FpProjDir 'SDCore4Windows'
            $soloDir = Join-Path $script:FpProjDir 'SDCore4WindowsSolo'
            $oldCore = $null; $oldSolo = $null
            if ($st.coreTree -and $st.soloTree -and (Get-StateOf $st.coreTree $st.soloTree) -eq $st.tree) { $oldCore = $st.coreTree; $oldSolo = $st.soloTree }
            else {
                # the clone's trees from its state hash: Solo's tree now or one of its last 30 commits', against Core's last 30
                $soloTrees = @($soloNow) + @(@(& git -C $soloDir rev-list -n 30 HEAD) | ForEach-Object { (& git -C $soloDir rev-parse ($_ + '^{tree}')).Trim() })
                $coreTrees = @(@(& git -C $coreDir rev-list -n 30 HEAD) | ForEach-Object { (& git -C $coreDir rev-parse ($_ + '^{tree}')).Trim() })
                foreach ($s in $soloTrees) {
                    foreach ($t in $coreTrees) { if ((Get-StateOf $t $s) -eq $st.tree) { $oldCore = $t; $oldSolo = $s; break } }
                    if ($oldCore) { break }
                }
            }
            if (-not $oldCore) { Refuse 'cannot tell what differs from the clone''s tree (neither tree is a recent commit''s): Rollback and reinstall' }
            Say ('the clone''s trees: Core ' + $oldCore.Substring(0, 12) + ', Solo ' + $oldSolo.Substring(0, 12))
            foreach ($f in @(& git -C $soloDir diff-tree -r --name-only $oldSolo $soloNow)) {
                if ($hostOnly -contains $f) { Say ('differs in Solo, host only: ' + $f) } else { Refuse ('differs in Solo and may not be patched: ' + $f) }
            }
            $core = $coreDir
            $changed = @(& git -C $core diff-tree -r --name-only $oldCore $coreNow)
            # 5 Dec 26 (Opus re-review B-D): whole-line comments do not ship a file - stage.py's comment naming verify-apiadmin.ps1
            # refused a verifier-only patch.  A name in a trailing comment still refuses (the safe side).
            $shipText = ((@(Get-Content (Join-Path $PSScriptRoot 'stage.py')) | Where-Object { $_ -notmatch '^\s*#' }) -join "`n") + "`n" +
                        ((@(Get-Content (Join-Path $PSScriptRoot 'sd.iss')) | Where-Object { $_ -notmatch '^\s*;' }) -join "`n")
            Say ('shipped-name test: stage.py and sd.iss, whole-line comments left out, ' + $shipText.Length + ' characters')
            $send = @()
            foreach ($f in $changed) {
                if ($hostOnly -contains $f) { Say ('differs, host only: ' + $f); continue }
                $leaf = Split-Path -Leaf $f
                # 4 Dec 26: witness-vm-*.ps1 too (a verifier by another name, run by RunStep -Sections; none is shipped)
                if ($f -notmatch '^sdb_ai/sd64/gplbld/(verify|witness-vm)-[^/]+\.ps1$' -or $shipText.IndexOf($leaf, [StringComparison]::OrdinalIgnoreCase) -ge 0) { Refuse ('differs and may not be patched: ' + $f) }
                $send += $f
            }
            # 5 Dec 26 (round M resumed after clone-witness's own Fetch fix): when every file that differs is a host-only tool, the
            # clone runs exactly what it was installed with; nothing is sent and nothing recorded as patched.  An empty diff still refuses.
            if ($send.Count -eq 0 -and $changed.Count -eq 0) { Refuse '-Patch with nothing to patch' }
            if ($send.Count -eq 0) { Say ('-Patch: only host-only tools differ (' + ($changed -join ', ') + '); nothing sent, the clone runs what it was installed with') }
            Assert-FreePass
            # 4 Dec 26 (Fable, second review): recorded BEFORE the first write, so a Fail on a read-back cannot leave an earlier file
            # patched and unrecorded; a Snapshot refuses a patched clone and Rollback clears the field.
            Set-Field $st 'patched' ($send -join ', '); Save-State $st
            foreach ($f in $send) {
                $localF = Join-Path $core ($f -replace '/', '\')
                $remoteF = 'C:\sdw\src\' + ($f -replace '/', '\')
                Send-CloneFile $localF $remoteF
                $want = (Get-FileHash -LiteralPath $localF -Algorithm SHA256).Hash
                $r = Invoke-AgentExec ("(Get-FileHash -LiteralPath '" + $remoteF + "' -Algorithm SHA256).Hash") 60
                if ($r[1].Trim() -ne $want) { Fail ('patched ' + $f + ' reads back ' + $r[1].Trim() + ', not ' + $want) }
                Say ('PATCHED (verifier script, SHA-256 read back): ' + $f)
            }
        }
        $run = 'c' + $Id + (Get-Date -Format 'HHmm')
        $log = 'C:\sdw\step-' + $Step + '.log'
        $runner = @(
            "`$id = [Security.Principal.WindowsIdentity]::GetCurrent()",
            "('CALLER ' + `$id.Name + ' elevated=' + (New-Object Security.Principal.WindowsPrincipal(`$id)).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator) + ' interactive=' + [bool](`$id.Groups | Where-Object { `$_.Value -eq 'S-1-5-4' }) + ' session=' + (Get-Process -Id `$PID).SessionId) | Set-Content '$log'",
            # 4 Dec 26 (Fable): one encoding for the whole log - "*>>" wrote UTF-16 between two ANSI lines, so the evidence printed
            # NUL-interleaved and a host-side match on it would silently find nothing
            $(if ($isWit) { "& 'C:\sdw\src\sdb_ai\sd64\gplbld\$Step.ps1' -Only $Sections *>&1 | Out-File -LiteralPath '$log' -Append -Encoding ascii -Width 250" }
              else { "& 'C:\sdw\src\sdb_ai\sd64\gplbld\VerifyInstall2.ps1' -Run $run -Only $Step *>&1 | Out-File -LiteralPath '$log' -Append -Encoding ascii -Width 250" }),
            "Add-Content -LiteralPath '$log' -Value ('STEP EXIT ' + `$LASTEXITCODE)"
        ) -join "`r`n"
        $tmpRunner = Join-Path $StateDir ($Id.ToString() + '-run-step.ps1')
        try {
            [IO.File]::WriteAllText($tmpRunner, $runner, [Text.Encoding]::ASCII)
            $null = Invoke-Pve 'POST' ('/nodes/' + $Node + '/qemu/' + $Id + '/agent/file-write') @{ file = 'C:\sdw\run-step.ps1'; 'content@' = $tmpRunner }
        } finally { Remove-Item -LiteralPath $tmpRunner -Force -ErrorAction SilentlyContinue }
        $cmd = "Remove-Item '$log' -ErrorAction SilentlyContinue; " +
               "`$a = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument '-NoProfile -ExecutionPolicy Bypass -File C:\sdw\run-step.ps1'; " +
               "`$pr = New-ScheduledTaskPrincipal -UserId (`$env:COMPUTERNAME + '\tester') -LogonType Interactive -RunLevel Highest; " +
               "Register-ScheduledTask -TaskName 'sdw-step' -Action `$a -Principal `$pr -Force | Out-Null; Start-ScheduledTask -TaskName 'sdw-step'; 'started run $run'"
        Say ('running ' + $Step + ' as run ' + $run)
        $r = Invoke-AgentExec $cmd 60
        Write-Output $r[1]
        $script:PveSoft = $true
        $doneStep = $false
        for ($i = 0; $i -lt 120 -and -not $doneStep; $i++) {
            Start-Sleep -Seconds 15
            try {
                $r = Invoke-AgentExec ("Get-Content -LiteralPath '$log' -Tail 3 -ErrorAction SilentlyContinue") 60
                if ($r[1] -match 'STEP EXIT') { $doneStep = $true }
            } catch { }
        }
        $script:PveSoft = $false
        if (-not $doneStep) { Fail ($Step + ' did not finish in 30 minutes') }
        $r = Invoke-AgentExec ("Get-Content -LiteralPath '$log'; Unregister-ScheduledTask -TaskName 'sdw-step' -Confirm:`$false") 120
        Write-Output $r[1]
        if ($r[1] -notmatch '(?m)^CALLER \S+\\tester elevated=True interactive=True session=[1-9]') { Fail 'the step did not run as tester, elevated and interactive, in a desktop session (its CALLER line above)' }
        $code = 1; if ($r[1] -match 'STEP EXIT (-?\d+)') { $code = [int]$Matches[1] }
        Say ($Step + ' exit ' + $code)
        exit $code
    }
    'SeedRadmin' {
        # 4 Dec 26 - RELEASE_1.1 443: SDRADMIN's Windows password chosen HERE, so this computer can sign in as SDRADMIN over SMB
        # (RemotePipe).  Kept in the clone's .secrets as sdradmin-password (InstallCore rewrites that file, so this comes after it) and
        # written on the clone as C:\SD-witness\fixtures.json {"sdradmin": ...}, which witness-vm-radmin's "on" uses instead of making
        # its own (Get-RadminPw).  Through the guest agent's file-write from a file deleted at once, never a command line.
        $sec = Join-Path $StateDir ($Id.ToString() + '.secrets')
        if (-not (Test-Path -LiteralPath $sec)) { Refuse ('no ' + $sec + ': InstallCore first') }
        $r = Invoke-AgentExec "New-Item -ItemType Directory -Force -Path C:\SD-witness | Out-Null; 'fixtures there before: ' + (Test-Path -LiteralPath C:\SD-witness\fixtures.json)" 60
        Write-Output $r[1]
        if ($r[1] -notmatch 'fixtures there before: False') { Refuse 'C:\SD-witness\fixtures.json is on the clone already (an earlier witness): Rollback first' }
        $pw = New-TestPassword -Plain
        $keep = @(Get-Content -LiteralPath $sec | Where-Object { $_ -notlike 'sdradmin-password=*' }) + @('sdradmin-password=' + $pw)
        Set-Content -LiteralPath $sec -Value $keep -Encoding ASCII
        $tmpFix = Join-Path $StateDir ($Id.ToString() + '-fixtures.json')
        try {
            [IO.File]::WriteAllText($tmpFix, (@{ sdradmin = $pw } | ConvertTo-Json), [Text.Encoding]::ASCII)
            $null = Invoke-Pve 'POST' ('/nodes/' + $Node + '/qemu/' + $Id + '/agent/file-write') @{ file = 'C:\SD-witness\fixtures.json'; 'content@' = $tmpFix }
        } finally { Remove-Item -LiteralPath $tmpFix -Force -ErrorAction SilentlyContinue }
        $pw = $null
        # SYSTEM and Administrators only, as Save-WitFixtures would make it (Fable: "on" skips that when a password is already there)
        $r = Invoke-AgentExec ("`$null = icacls.exe C:\SD-witness\fixtures.json /inheritance:r /grant:r '*S-1-5-18:F' '*S-1-5-32-544:F'; " +
                               "'fixtures keys: ' + (@((Get-Content -LiteralPath C:\SD-witness\fixtures.json -Raw | ConvertFrom-Json).PSObject.Properties.Name) -join ','); " +
                               "'fixtures readers: ' + (@((Get-Acl C:\SD-witness\fixtures.json).Access | ForEach-Object { [string]`$_.IdentityReference }) -join ',')") 60
        Write-Output $r[1]
        if ($r[1] -notmatch '(?m)^fixtures keys: sdradmin\s*$') { Fail 'fixtures.json on the clone does not hold exactly sdradmin' }
        if ($r[1] -match '(?m)^fixtures readers: .*Users') { Fail 'fixtures.json on the clone is still readable by Users' }
        Say ('SDRADMIN''s test password kept in ' + $sec + ' (not shown) and in the clone''s C:\SD-witness\fixtures.json')
    }
    'SeedSolo' {
        # 5 Dec 26 - RELEASE_1.1 448: witness-vm-solo nets448 opens an SD Core Solo session, which asks the account password first.
        # The password InstallSolo made (solo-account-password in the clone's .secrets) is written on the clone as
        # C:\SD-witness\fixtures.json {"soloaccount": ...}, SYSTEM and Administrators only, as SeedRadmin does; never printed.
        # Opus review 5 Dec: REMOTE.API needs an ADMIN-unlocked session, so the administrator password goes too (soloadmin).
        if ((Read-State).installedProduct -ne 'Solo') { Refuse 'the clone does not have SD Core Solo installed (InstallSolo first)' }
        $sec = Join-Path $StateDir ($Id.ToString() + '.secrets')
        $pwLine = @(Get-Content -LiteralPath $sec -ErrorAction SilentlyContinue | Where-Object { $_ -like 'solo-account-password=*' })
        $adLine = @(Get-Content -LiteralPath $sec -ErrorAction SilentlyContinue | Where-Object { $_ -like 'solo-admin-password=*' })
        if ($pwLine.Count -ne 1 -or $adLine.Count -ne 1) { Refuse ('no solo-account-password and solo-admin-password for clone ' + $Id + ' in ' + $sec + ': InstallSolo first') }
        $r = Invoke-AgentExec "New-Item -ItemType Directory -Force -Path C:\SD-witness | Out-Null; 'fixtures there before: ' + (Test-Path -LiteralPath C:\SD-witness\fixtures.json)" 60
        Write-Output $r[1]
        if ($r[1] -notmatch 'fixtures there before: False') { Refuse 'C:\SD-witness\fixtures.json is on the clone already (an earlier witness): Rollback first' }
        $tmpFix = Join-Path $StateDir ($Id.ToString() + '-fixtures.json')
        try {
            [IO.File]::WriteAllText($tmpFix, ([ordered]@{ soloaccount = $pwLine[0].Substring('solo-account-password='.Length); soloadmin = $adLine[0].Substring('solo-admin-password='.Length) } | ConvertTo-Json), [Text.Encoding]::ASCII)
            $null = Invoke-Pve 'POST' ('/nodes/' + $Node + '/qemu/' + $Id + '/agent/file-write') @{ file = 'C:\SD-witness\fixtures.json'; 'content@' = $tmpFix }
        } finally { Remove-Item -LiteralPath $tmpFix -Force -ErrorAction SilentlyContinue }
        $pwLine = $null; $adLine = $null
        $r = Invoke-AgentExec ("`$null = icacls.exe C:\SD-witness\fixtures.json /inheritance:r /grant:r '*S-1-5-18:F' '*S-1-5-32-544:F'; " +
                               "'fixtures keys: ' + (@((Get-Content -LiteralPath C:\SD-witness\fixtures.json -Raw | ConvertFrom-Json).PSObject.Properties.Name) -join ','); " +
                               "'fixtures readers: ' + (@((Get-Acl C:\SD-witness\fixtures.json).Access | ForEach-Object { [string]`$_.IdentityReference }) -join ',')") 60
        Write-Output $r[1]
        if ($r[1] -notmatch '(?m)^fixtures keys: soloaccount,soloadmin\s*$') { Fail 'fixtures.json on the clone does not hold exactly soloaccount,soloadmin' }
        if ($r[1] -match '(?m)^fixtures readers: .*Users') { Fail 'fixtures.json on the clone is still readable by Users' }
        Say ('Solo''s account and administrator passwords written to the clone''s C:\SD-witness\fixtures.json (not shown)')
    }
    'RemotePipe' {
        # 4 Dec 26 - RELEASE_1.1 443: THE BROKER'S PIPE OPENED FROM ANOTHER COMPUTER - THIS ONE.  As SDRADMIN over SMB, which is a network
        # logon (S-1-5-2) and so would pass the pipe's ACL and wall 2; only wall 1a (GetNamedPipeClientComputerName must say
        # ERROR_PIPE_LOCAL) stands between it and the broker.  The decision is the clone's broker.log: a "refused remote=" line "not a
        # client on this computer" for this attempt, and no line past wall 1a ("caller=").  An attempt that never reached the broker
        # (SMB refused, or the pipe's ACL said no) measures nothing and exits 2.  The clone's SMB-In firewall rules are opened for the
        # attempt and put back.  Needs SeedRadmin, then witness-vm-radmin -Sections on (the door open, the broker running).
        $sec = Join-Path $StateDir ($Id.ToString() + '.secrets')
        $pwLine = @(Get-Content -LiteralPath $sec | Where-Object { $_ -like 'sdradmin-password=*' })
        if ($pwLine.Count -ne 1) { Refuse ('no sdradmin-password for clone ' + $Id + ': SeedRadmin first') }
        $ip = Get-Ip
        $blog = 'C:\ProgramData\SD\remote-admin\broker.log'
        $r = Invoke-AgentExec ("'computer ' + `$env:COMPUTERNAME; 'broker.log lines ' + @(Get-Content -LiteralPath '$blog' -ErrorAction SilentlyContinue).Count; " +
                               "'broker task ' + (Get-ScheduledTask -TaskPath '\SD\' -TaskName 'sdcore-radmin' -ErrorAction SilentlyContinue).State; " +
                               "'server service ' + (Get-Service LanmanServer).Status; " +
                               "'smb rules ' + ((@(Get-NetFirewallRule -Name 'FPS-SMB-In-TCP*' -ErrorAction SilentlyContinue) | ForEach-Object { `$_.Name + '=' + `$_.Enabled }) -join ',')") 60
        Write-Output $r[1]
        if ($r[1] -notmatch '(?m)^computer (\S+)') { Fail 'the clone did not say its name' }
        $cn = $Matches[1]
        if ($r[1] -notmatch '(?m)^broker\.log lines (\d+)') { Fail 'broker.log could not be counted' }
        $mark = [int]$Matches[1]
        if ($r[1] -notmatch '(?m)^broker task Running') { Refuse 'the broker task is not running on the clone: witness-vm-radmin -Sections on first' }
        $opened = ''
        if (-not ('SdCw.Net' -as [type])) {
            Add-Type -TypeDefinition @'
using System; using System.Runtime.InteropServices;
namespace SdCw {
  public static class Net {
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    struct NETRESOURCE { public int dwScope, dwType, dwDisplayType, dwUsage; public string lpLocalName, lpRemoteName, lpComment, lpProvider; }
    [DllImport("mpr.dll", CharSet = CharSet.Unicode)] static extern int WNetAddConnection2W(ref NETRESOURCE nr, string pw, string user, int flags);
    [DllImport("mpr.dll", CharSet = CharSet.Unicode)] static extern int WNetCancelConnection2W(string name, int flags, bool force);
    public static int Add(string remote, string user, string pw) { var n = new NETRESOURCE(); n.dwType = 0; n.lpRemoteName = remote; return WNetAddConnection2W(ref n, pw, user, 0); }
    public static int Cancel(string remote) { return WNetCancelConnection2W(remote, 0, true); }
  }
}
'@
        }
        $ipc = '\\' + $ip + '\IPC$'
        $user = $cn + '\sdradmin'
        $hostSaw = ''
        $smb = -1
        try {
            # 4 Dec 26 (Fable): the rules are opened HERE, inside the try whose finally closes them, after every check that can exit
            $ro = Invoke-AgentExec ("`$off = @(Get-NetFirewallRule -Name 'FPS-SMB-In-TCP*' -ErrorAction SilentlyContinue | Where-Object { [string]`$_.Enabled -eq 'False' }); " +
                                    "`$off | Enable-NetFirewallRule; 'smb rules opened ' + ((`$off | ForEach-Object { `$_.Name }) -join ',')") 60
            Write-Output $ro[1]
            if ($ro[1] -match '(?m)^smb rules opened (.*)$') { $opened = $Matches[1].Trim() }
            $smb = [SdCw.Net]::Add($ipc, $user, $pwLine[0].Substring('sdradmin-password='.Length))
            $pwLine = $null
            Say ('this computer: SMB sign-in to ' + $ipc + ' as ' + $user + ': ' + $smb + $(if ($smb -eq 0) { ' (connected)' } else { ' (Windows error)' }))
            if ($smb -eq 0) {
                $c = New-Object IO.Pipes.NamedPipeClientStream($ip, 'sd-radmin', [IO.Pipes.PipeDirection]::InOut)
                try {
                    $c.Connect(15000)
                    $hostSaw = 'connected'
                    $buf = New-Object byte[] 16
                    $t = $c.ReadAsync($buf, 0, 16)
                    if ($t.Wait(15000)) { $hostSaw += '; then the broker ended it (read ' + $t.Result + ' bytes)' } else { $hostSaw += '; then nothing for 15 s' }
                } catch { $hostSaw += $(if ($hostSaw) { '; then ' } else { 'not connected: ' }) + $_.Exception.GetBaseException().Message }
                finally { $c.Dispose() }
                Say ('this computer: \\' + $ip + '\pipe\sd-radmin ' + $hostSaw)
            }
        } finally {
            $pwLine = $null
            if ($smb -eq 0) { Say ('SMB connection closed: ' +[SdCw.Net]::Cancel($ipc)) }
            Start-Sleep -Seconds 3
            $put = "'smb rules put back: ' + '$opened'"
            if ($opened -ne '') { $put = "@('" + (($opened -split ',') -join "','") + "') | ForEach-Object { Disable-NetFirewallRule -Name `$_ }; " + $put }
            $r2 = Invoke-AgentExec ("@(Get-Content -LiteralPath '$blog') | Select-Object -Skip $mark | ForEach-Object { 'NEW ' + `$_ }; " + $put) 60
            Write-Output $r2[1]
        }
        $new = @($r2[1] -split "`r?`n" | Where-Object { $_ -like 'NEW *' })
        $refused = @($new | Where-Object { $_ -match 'refused remote=client \S.*result=refused:not a client on this computer' })   # "client <name>": the broker saw a remote name (Fable)
        $past = @($new | Where-Object { $_ -match 'caller=' })
        Say ('broker.log since the attempt: ' + $new.Count + ' line(s); wall 1a refusals ' + $refused.Count + '; lines past wall 1a ' + $past.Count)
        if ($smb -ne 0 -or ($hostSaw -notlike 'connected*' -and $refused.Count -eq 0)) { Refuse 'the attempt never reached the broker (SMB or the pipe''s ACL said no): nothing measured' }
        if ($refused.Count -ge 1 -and $past.Count -eq 0) { Say 'PASSED - the broker refused a client on another computer at wall 1a, before reading its token or request'; exit 0 }
        Fail 'the broker did not refuse the remote client at wall 1a (see broker.log above)'
    }
    'Start' {
        $null = Read-State
        $up = Invoke-Pve 'POST' ('/nodes/' + $Node + '/qemu/' + $Id + '/status/start'); Wait-Task $up 'start'
        & $PSCommandPath -Action Ready -Id $Id
        exit $LASTEXITCODE
    }
    'Stop' {
        # a kept clone (201) is stopped between runs (the desk, 4 Dec 26): a clean shutdown, then a hard stop if it does not end
        $null = Read-State
        $up = Invoke-Pve 'POST' ('/nodes/' + $Node + '/qemu/' + $Id + '/status/shutdown') @{ timeout = 180; forceStop = 1 }
        Wait-Task $up 'shutdown (forced after 180 s)'
        $s = Invoke-Pve 'GET' ('/nodes/' + $Node + '/qemu/' + $Id + '/status/current')
        Say ('clone ' + $Id + ' is ' + $s.status)
        if ($s.status -ne 'stopped') { Fail 'the clone is not stopped' }
    }
    'Snapshot' {
        # WITH ITS MEMORY (vmstate): a rollback resumes the running machine, signed-in desktops included, in about a minute
        if ($Name -notmatch '^[a-z][a-z0-9]{0,30}$') { Refuse '-Name must be a lower-case letter then letters or digits (ready, installed)' }
        $st = Read-State
        if ($st.patched) { Refuse ('the clone carries hot-patched files (' + $st.patched + '): Rollback first; a snapshot would mislabel them') }
        $have = @(Invoke-Pve 'GET' ('/nodes/' + $Node + '/qemu/' + $Id + '/snapshot') | ForEach-Object { $_.name })
        if ($have -contains $Name) {
            Say ('replacing snapshot ' + $Name)
            $up = Invoke-Pve 'DELETE' ('/nodes/' + $Node + '/qemu/' + $Id + '/snapshot/' + $Name); Wait-Task $up 'delete snapshot'
        }
        $desc = 'source ' + $(if ($st.manifest) { $st.manifest } else { 'none' }) + '; installed ' + $(if ($st.installedManifest) { $st.installedManifest } else { 'none' })
        $up = Invoke-Pve 'POST' ('/nodes/' + $Node + '/qemu/' + $Id + '/snapshot') @{ snapname = $Name; vmstate = 1; description = $desc }
        Wait-Task $up ('snapshot ' + $Name)
        Set-Field $st ('snap-' + $Name) ([pscustomobject]@{ tree = $st.tree; manifest = $st.manifest; installedTree = $st.installedTree;
                                                           coreTree = $st.coreTree; soloTree = $st.soloTree;
                                                           installedManifest = $st.installedManifest; installedProduct = $st.installedProduct;
                                                           time = (Get-Date -Format s) })
        Save-State $st
        # 4 Dec 26 (Fable): the test passwords belong to the snapshot - InstallSolo/InstallCore rewrite <id>.secrets, and a
        # rollback to an older snapshot must find that snapshot's.  Kept beside it as <id>.secrets-<name>; never printed.
        $secNow = Join-Path $StateDir ($Id.ToString() + '.secrets')
        if (Test-Path -LiteralPath $secNow) { Copy-Item -LiteralPath $secNow -Destination ($secNow + '-' + $Name) -Force; Say ('test passwords kept with snapshot ' + $Name + ' (not shown)') }
        $have = @(Invoke-Pve 'GET' ('/nodes/' + $Node + '/qemu/' + $Id + '/snapshot') | ForEach-Object { $_.name })
        Say ('snapshots now: ' + ($have -join ', ') + '; ' + $Name + ' holds ' + $desc)
        if ($have -notcontains $Name) { Fail ('snapshot ' + $Name + ' is not listed') }
    }
    'Rollback' {
        $st = Read-State
        $snap = $st.('snap-' + $Name)
        if (-not $snap) { Refuse ('no snapshot ' + $Name + ' recorded for clone ' + $Id + ' in ' + (Get-StatePath)) }
        # 1. the logs first (Fable's condition): a rollback destroys them
        $s = Invoke-Pve 'GET' ('/nodes/' + $Node + '/qemu/' + $Id + '/status/current')
        if ($s.status -eq 'running') {
            $keepDir = Join-Path $StateDir ($Id.ToString() + '-logs-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
            $null = New-Item -ItemType Directory -Force -Path $keepDir
            # 4 Dec 26: only logs written AFTER the snapshot - an older one is in the snapshot and survives the rollback, and
            # setup.log (written at install) timed the agent's file-read out.  The guest clock is reset at every rollback, so its
            # file times compare with this machine's; a minute's margin.  A log the agent's file-read cannot return (Fable 4 Dec 26:
            # an msiexec verbose log is large) is kept as its last 400 lines read by an agent command, and the kept file says so;
            # one neither way can read is named NOT FETCHED and the rollback goes on.
            $since = ([datetime]::Parse([string]$snap.time)).ToUniversalTime().AddMinutes(-1).ToString('o')
            $r = Invoke-AgentExec ("Get-ChildItem -LiteralPath C:\sdw -Filter *.log -File -ErrorAction SilentlyContinue | " +
                                   "ForEach-Object { `$_.FullName + '|' + `$(if (`$_.LastWriteTimeUtc -gt [datetime]::Parse('$since').ToUniversalTime()) { 'new' } else { 'old' }) }") 60
            $all = @(($r[1] -split "`n") | ForEach-Object { $_.Trim() } | Where-Object { $_ -match '^C:\\sdw\\[^\\|]+\.log\|(new|old)$' })
            $names = @($all | Where-Object { $_.EndsWith('|new') } | ForEach-Object { $_.Split('|')[0] })
            foreach ($o in @($all | Where-Object { $_.EndsWith('|old') })) { Say ('not fetched, older than the snapshot so kept by it: ' + $o.Split('|')[0]) }
            foreach ($f in $names) {
                $text = ''; $how = 'whole'
                $script:PveSoft = $true
                try {
                    $c = Invoke-Pve 'GET' ('/nodes/' + $Node + '/qemu/' + $Id + '/agent/file-read?file=' + [uri]::EscapeDataString($f))
                    $text = [string]$c.content
                } catch {
                    $why = $_.Exception.Message
                    try {
                        $t = Invoke-AgentExec ("Get-Content -LiteralPath '" + $f + "' -Tail 400") 120
                        $text = '(file-read failed: ' + $why + '; the last 400 lines follow)' + "`r`n" + [string]$t[1]
                        $how = 'last 400 lines'
                    } catch { $how = 'NOT FETCHED (' + $why + '; ' + $_.Exception.Message + ')' }
                } finally { $script:PveSoft = $false }
                [IO.File]::WriteAllText((Join-Path $keepDir (Split-Path -Leaf $f)), $text)
                Say ('kept ' + $f + ': ' + $how + ', ' + $text.Length + ' characters')
            }
            Say ('kept ' + $names.Count + ' log(s) written since the snapshot, in ' + $keepDir)
        } else { Say ('clone is ' + $s.status + ': no logs to keep') }
        # 2. the rollback
        $up = Invoke-Pve 'POST' ('/nodes/' + $Node + '/qemu/' + $Id + '/snapshot/' + $Name + '/rollback'); Wait-Task $up ('rollback to ' + $Name)
        $s = Invoke-Pve 'GET' ('/nodes/' + $Node + '/qemu/' + $Id + '/status/current')
        if ($s.status -ne 'running') { $up = Invoke-Pve 'POST' ('/nodes/' + $Node + '/qemu/' + $Id + '/status/start'); Wait-Task $up 'start' }
        # 3. the guest clock: a memory snapshot resumes at the time it was taken
        $script:PveSoft = $true
        $clock = $null
        for ($i = 0; $i -lt 20 -and -not $clock; $i++) {
            try {
                $utc = (Get-Date).ToUniversalTime().ToString('o')
                $clock = Invoke-AgentExec ("'guest before ' + (Get-Date).ToUniversalTime().ToString('s'); Set-Date -Date ([datetime]::Parse('$utc').ToLocalTime()) | Out-Null; " +
                                           "'guest after  ' + (Get-Date).ToUniversalTime().ToString('s')") 60
            } catch { Start-Sleep -Seconds 5 }
        }
        $script:PveSoft = $false
        if (-not $clock) { Fail 'the guest agent did not answer after the rollback' }
        Write-Output $clock[1]
        Say ('host now     ' + (Get-Date).ToUniversalTime().ToString('s'))
        # 4. the manifest goes back with the machine
        foreach ($k in @('tree', 'manifest', 'installedTree', 'installedManifest', 'coreTree', 'soloTree')) { Set-Field $st $k $snap.$k }
        # 4 Dec 26 - which product the snapshot holds; a snapshot from before InstallSolo existed holds Core or nothing
        Set-Field $st 'installedProduct' $(if ($snap.installedProduct) { [string]$snap.installedProduct } elseif ($snap.installedTree) { 'Core' } else { '' })
        Set-Field $st 'patched' ''
        Save-State $st
        $secNow = Join-Path $StateDir ($Id.ToString() + '.secrets')
        if (Test-Path -LiteralPath ($secNow + '-' + $Name)) { Copy-Item -LiteralPath ($secNow + '-' + $Name) -Destination $secNow -Force; Say ('test passwords of snapshot ' + $Name + ' restored (not shown)') }
        else { Say ('no test passwords kept with snapshot ' + $Name + ': ' + $secNow + ' left as it is') }
        Say ('clone ' + $Id + ' is back at ' + $Name + ' (' + $snap.time + '): source ' + $(if ($snap.manifest) { $snap.manifest } else { 'none' }) +
             '; installed ' + $(if ($snap.installedManifest) { $snap.installedManifest } else { 'none' }))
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
