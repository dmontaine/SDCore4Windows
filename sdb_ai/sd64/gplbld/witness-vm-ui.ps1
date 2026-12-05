# witness-vm-ui.ps1 - the installers' and uninstallers' SCREENS on a test clone, with nobody at them (RELEASE_1.1 433, 434, 440, 450,
# SOLO 96: the rows owed "someone at the window").  witness-vm-uilib.ps1 drives each screen and keeps what it said.
#
#   powershell -ExecutionPolicy Bypass -File C:\sdw\src\sdb_ai\sd64\gplbld\witness-vm-ui.ps1 -Only <section[,section]>
#
# Runs as tester, ELEVATED and INTERACTIVE, in tester's desktop session: coreinst from clone-witness InstallCore -Ui (run-install's
# sign-in task), every other section from clone-witness RunStep -Step witness-vm-ui -Sections ...  Sections run in the order given.
#   coreinst   433 "set" and 440 (Core): SD Core's installer interactively, with the tasks C:\sdw\ui-answers.txt names preselected
#              (/TASKS); every wizard screen logged and shot; finish-install's console answered from the same file: SDSYS's Windows
#              password, SDSYS's SD Core password, tester's SD Core password, then the closing key.  The answers file is deleted
#              as soon as it is read.  433: the console says "SDSYS PASSWORD: SET" and SDSYS's credential exists.  440: the tasks
#              page says "Let other computers ..." and never the wording 440 retired ($retired440).
#   uninskk, uninskd, uninsdk, uninsdd
#              434 and 450: SD Core's uninstaller interactively, answering Keep for the Windows accounts and the two letters for the
#              database and the configuration (k Keep, d Delete).  Before it, REMOTE.SDSYS API's setting is made with the installed
#              sd-sdsysapi.ps1 (on, 192.0.2.0/24, TEST-NET-1) so sd-tls\sdsys-api exists.  434: the data tree afterwards is
#              exactly what the answers keep (Linux's rule: the API setting follows the configuration, the TLS identity the
#              database).  450: the closing box carries "Kept: the ssh server SD Core installed still listens on this computer
#              only" when sshd_config held SD's local-only block before the uninstall; NOT-MEASURED when it did not.
#   keepinst   433 "keep": after an uninstall that kept the database (uninskd or uninskk), SD Core's installer again; Enter at both SDSYS prompts: "SDSYS PASSWORD: KEPT".
#   enterinst  433 "Enter": after an uninstall that deleted the database (uninsdk or uninsdd), SD Core's installer again; Enter at every prompt: "SDSYS PASSWORD: NOT SET
#              (asked at first sign-in)".
#   solodel    SOLO 96: SD Core Solo's uninstaller interactively, answering Delete: both of Solo's firewall rules are gone after it
#              (control: both there before).
#   soloinst   440 (Solo): after solodel, SD Core Solo's installer interactively (passwords made here, typed into the pages, never
#              printed): the tasks page says "Let other computers ..." and never the wording 440 retired.
# Every screen's UI Automation text is in the log and every screen is a PNG under C:\SD-witness\shots\<section>; at the end they are
# zipped to C:\SD-witness\shots-<time>.zip (path, size and SHA-256 printed) for clone-witness Fetch.  A screen text carrying an
# error wording is a FINDING.  Exit 0 passed, 1 FAIL or FINDING, 2 could not run or nothing measured.
#
# START-HISTORY:
# 05 Dec 26  New (the owner's "both", 5 Dec 2026), for the screen rows.  Exercised locally against a scratch Inno installer only.
# 05 Dec 26  Opus pre-run review (NO-GO) fixed: check-install's question and pauses answered (B1); enterinst types tester's password
#            (B2); an uninstall must be seen to happen before 434 counts (B3); a TLS handshake makes the identity first (S1); verdicts
#            read their own console step (S2); message boxes nested in the wizard (S3); field 5 of $cred (S6).
# 05 Dec 26  Opus re-review (NO-GO) fixed: a step ends at the cleared-buffer marker (B-A); the wrapped enterinst anchor (B-B); keepinst
#            and (delta review) enterinst NOT-MEASURED without their uninstall before them; key prompts end \s*$.  Delta review: GO.
# END-HISTORY

param([string[]]$Only = @(), [switch]$List)

$ErrorActionPreference = 'Continue'
. (Join-Path $PSScriptRoot 'witness-vm-lib.ps1')
. (Join-Path $PSScriptRoot 'witness-vm-uilib.ps1')

$known = @('coreinst', 'uninskk', 'uninskd', 'uninsdk', 'uninsdd', 'keepinst', 'enterinst', 'solodel', 'soloinst')
if ($List) { Write-Host ('sections: ' + ($known -join ',')); exit 0 }
$sections = Resolve-WitSections $Only $known
if ($null -eq $sections) { exit 2 }
Start-Wit 'witness-vm-ui' $sections
# it installs and UNINSTALLS SD Core and Solo: never on a machine that is not a test clone (C:\sdw from clone-witness, user tester)
if (-not (Test-Path -LiteralPath 'C:\sdw') -or $env:USERNAME -ne 'tester') { Write-Wit ('CANNOT RUN: not a test clone (C:\sdw ' + (Test-Path -LiteralPath 'C:\sdw') + ', user ' + $env:USERNAME + '); nothing was touched.'); exit 2 }
if (-not (Test-WitElevated)) { Write-Wit 'CANNOT RUN: not elevated.'; exit 2 }
Write-Wit ('  session ' + (Get-Process -Id $PID).SessionId + ' (0 has no desktop: nothing could be driven)')
if ((Get-Process -Id $PID).SessionId -eq 0) { Write-Wit 'CANNOT RUN: session 0.'; exit 2 }

$shotRoot = Join-Path $script:WitRoot 'shots'
$dataDir = $script:WitDataDir
$tlsDir = Join-Path $dataDir 'sd-tls'
$apiFile = Join-Path $tlsDir 'sdsys-api'
$sshdCfg = Join-Path $env:ProgramData 'ssh\sshd_config'
$soloRoot = Join-Path $env:USERPROFILE 'SDCoreSolo'
$badScreen = '(?i)\berror\b|could not|failed|refused|not installed'
# the wording RELEASE_1.1 440 retired, as a pattern (test-retired-wording-units refuses the phrase itself anywhere in the tree)
$retired440 = '(?i)computers\s+on\s+your\s+network'

# ---------------------------------------------------------------------------------------------------- rules shared by the runs

# Inno's own screens; the generic OK and Next come last and are logged like any other (a screen they answer is in the log and a PNG)
# Opus review S3: a box Setup shows is a CHILD of the wizard in UI Automation's tree, so message-ok is not anchored on a top-level
# #32770, and it comes before the Wait rules, which would otherwise match the wizard around the box and keep the run waiting.
$wizardTail = @(
    @{ Name = 'ready'; Match = '(?-i)Ready to Install'; Press = '^Install'; Once = $true },
    @{ Name = 'finished'; Match = '(?-i)Setup has finished installing|Completing the'; Press = '^&?Finish'; Once = $true },
    @{ Name = 'message-ok'; Match = '(?s)\n\s*Button OK\b'; Press = '^OK$' },
    @{ Name = 'installing'; Match = '(?-i)Please wait while Setup installs'; Wait = $true },
    @{ Name = 'console'; Match = '^window \[ConsoleWindowClass\]'; Wait = $true },
    @{ Name = 'next'; Match = '(?m)^\s*Button &?Next'; Press = '^&?Next' }
)
# Inno's tasks page, by its own subtitle (the Ready page lists the same task names: Opus review N7)
$tasksMatch = '(?-i)Which additional tasks should be performed'
# Opus review B1: sd.iss runs finish-install without -Yes, so check-install asks "Run the checks now? (y/<n>)" (Enter = n), then
# "Press any key to continue." when it has something to say, then "Press any key to close this window.".
$checkTail = @(
    @{ Name = 'checks'; Prompt = '(?-i)Run the checks now\? \(y/<n>\): *$'; Send = "`r" },
    # Write-Host leaves the cursor on the next row, which the read includes: \s*, not " *" (measured 5 Dec 26 on a scratch console)
    @{ Name = 'continue'; Prompt = '(?-i)Press any key to continue\.\s*$'; Send = "`r"; Optional = $true },
    @{ Name = 'close'; Prompt = '(?-i)Press any key to close this window\.\s*$'; Send = "`r" }
)
# The finishing console cut at its "n of m: ..." headers, so a verdict reads only its own step (Opus review S2: "Password
# accepted." and "Password set for account" are printed by more than one step)
function Get-ConStep([string]$Text, [string]$Header) {
    $out = @(); $in = $false
    foreach ($l in ($Text -split "`n")) {
        if ($l -match '^\d+ of \d+: ') { $in = ($l -match $Header) }
        elseif ($l -match '^(Run the checks now|SD Core is installed)' -or $l -eq $script:ConClearedMark) { $in = $false }
        if ($in) { $out += $l }
    }
    return ($out -join "`n")
}

function Get-Installer([string]$Filter) {
    $f = @(Get-ChildItem -LiteralPath 'C:\sdw' -Filter $Filter -File -ErrorAction SilentlyContinue)
    Write-Wit ('  installer ' + $Filter + ' in C:\sdw: ' + $(if ($f.Count) { ($f | ForEach-Object { $_.FullName + ' ' + $_.LastWriteTime.ToString('s') }) -join '; ' } else { 'NONE' }))
    if ($f.Count -ne 1) { return '' }
    return $f[0].FullName
}
function Get-CoreUninstaller {
    $k = @(Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*' -ErrorAction SilentlyContinue |
           Where-Object { $_.DisplayName -like 'SD Core*' -and $_.DisplayName -notlike '*Solo*' })
    Write-Wit ('  SD Core uninstall entries: ' + $(if ($k.Count) { ($k | ForEach-Object { $_.DisplayName + ' -> ' + $_.UninstallString }) -join '; ' } else { 'none' }))
    if ($k.Count -ne 1) { return '' }
    return ([string]$k[0].UninstallString).Trim('"')
}
# Every screen of a run is looked at for error wording: one carrying it is a FINDING, named with its text
function Test-Screens([string]$Row, [string]$Label, $Run) {
    $bad = @($Run.Screens | Where-Object { $_.Text -match $badScreen })
    if ($bad.Count) { foreach ($b in $bad) { Add-WitResult $Row ($Label + ': a screen carries error wording') 'FINDING' ('screen "' + $b.Name + '" (' + (Split-Path -Leaf $b.Shot) + '): ' + (($b.Text -split "`n") -join ' / ')) } }
    else { Add-WitResult $Row ($Label + ': no screen carries error wording (' + $Run.Screens.Count + ' screens)') 'INFO' }
}
function Get-ScreenText($Run, [string]$Name) { return ((@($Run.Screens | Where-Object { $_.Name -eq $Name }) | ForEach-Object { $_.Text }) -join "`n") }
# the data tree, as file paths relative to it, with each file's SHA-256 (the TLS identity is judged by content)
function Get-DataState {
    $s = [ordered]@{}
    if (-not (Test-Path -LiteralPath $dataDir)) { return $s }
    foreach ($f in @(Get-ChildItem -LiteralPath $dataDir -Recurse -File -Force -ErrorAction SilentlyContinue)) {
        $rel = $f.FullName.Substring($dataDir.Length).TrimStart('\')
        $h = try { (Get-FileHash -LiteralPath $f.FullName -Algorithm SHA256 -ErrorAction Stop).Hash.Substring(0, 16) } catch { 'unreadable' }
        $s[$rel] = $h
    }
    return $s
}
function Show-DataState([string]$When, $S) {
    $tls = @($S.Keys | Where-Object { $_ -like 'sd-tls\*' })
    Write-Wit ('  ' + $When + ': ' + $S.Count + ' file(s) under ' + $dataDir + '; sd.conf ' + $S.Contains('sd.conf') + '; sdsys\ files ' +
               @($S.Keys | Where-Object { $_ -like 'sdsys\*' }).Count)
    Write-Wit ('  ' + $When + ': sd-tls: ' + $(if ($tls.Count) { ($tls | ForEach-Object { $_ + '=' + $S[$_] }) -join ', ' } else { 'none' }))
}
function New-UiPassword {
    $sets = @('ABCDEFGHJKLMNPQRSTUVWXYZ', 'abcdefghijkmnopqrstuvwxyz', '23456789', '!#%-_+')
    $rng = New-Object Security.Cryptography.RNGCryptoServiceProvider
    $b = New-Object byte[] 1
    $pick = { param($s) $rng.GetBytes($b); $s[[int]$b[0] % $s.Length] }
    $c = @(); foreach ($s in $sets) { $c += (& $pick $s); $c += (& $pick $s); $c += (& $pick $s) }
    $c += (& $pick $sets[0]); $c += (& $pick $sets[1]); $c += (& $pick $sets[2]); $c += (& $pick $sets[1])
    return (-join ($c | Sort-Object { [guid]::NewGuid() }))
}

# ---------------------------------------------------------------------------------------------------- Core installs

function Invoke-CoreInstall([string]$Section, [object[]]$Con, [string[]]$Secrets, [string]$Tasks, [string]$Row) {
    $exe = Get-Installer 'sd-setup*.exe'
    if ($exe -eq '') { Add-WitResult '433' ($Section + ': the installer') 'NOT-MEASURED' 'wanted exactly one sd-setup*.exe in C:\sdw'; return $null }
    Set-UiShotDir (Join-Path $shotRoot $Section)
    $log = 'C:\sdw\setup-ui-' + $Section + '.log'
    $a = '/LOG="' + $log + '"' + $(if ($Tasks -ne '') { ' /TASKS="' + $Tasks + '"' } else { '' })
    $rules = @(
        @{ Name = 'welcome'; Match = '(?-i)Welcome to the'; Press = '^&?Next'; Once = $true },
        @{ Name = 'tasks'; Match = $tasksMatch; Press = '^&?Next'; Once = $true }
    ) + $wizardTail
    $r = Invoke-UiRun -Start @{ File = $exe; Args = $a } -Rules $rules -Console ($Con + $checkTail) -ConsoleMatch 'finish-install\.ps1' -Secrets $Secrets -TimeoutSec 1700 -StuckSec 240
    Write-Wit ('  ' + $Section + ': driver ok=' + $r.Ok + ' (' + $r.Why + '), setup exit ' + $r.ExitCode + ', ' + $r.Screens.Count + ' screens')
    Write-WitRaw ($Section + ': the finishing console as last read') $r.Console
    $sl = @(Select-String -LiteralPath $log -Pattern 'SD: |exited [1-9]|refusing' -ErrorAction SilentlyContinue | ForEach-Object { $_.Line })
    Write-WitRaw ($Section + ': ' + $log + ' (SD lines)') ($sl -join "`n")
    Test-Screens $Row $Section $r
    return $r
}
# finish-install's own test (Test-SdCredentialSet, Opus review S6): the record exists and its field 5 (the key) is not empty
function Test-SdsysCred([string]$Section, [string]$Account = 'sdsys') {
    $c = Join-Path $script:WitSdsys ('$cred\' + $Account)
    $f = @(); if (Test-Path -LiteralPath $c -PathType Leaf) { $f = @(Get-Content -LiteralPath $c -ErrorAction SilentlyContinue) }
    $set = ($f.Count -ge 5) -and ($f[4].Trim() -ne '')
    Write-Wit ('  ' + $Section + ': ' + $c + ' exists ' + (Test-Path -LiteralPath $c) + ', ' + $f.Count + ' field line(s), field 5 set: ' + $set)
    return $set
}

if ($sections -contains 'coreinst') {
    Write-Wit '=== coreinst: SD Core installed at its screens; the passwords typed in the finishing window (433 set, 440)'
    $ans = 'C:\sdw\ui-answers.txt'
    $A = @{}
    if (Test-Path -LiteralPath $ans) {
        foreach ($l in @(Get-Content -LiteralPath $ans)) { if ($l -match '^\s*([a-z-]+)\s*=(.*)$') { $A[$Matches[1]] = $Matches[2].Trim() } }
        Remove-Item -LiteralPath $ans -Force -ErrorAction SilentlyContinue
    }
    Write-Wit ('  answers file ' + $ans + ' read (keys: ' + (($A.Keys | Sort-Object) -join ',') + ') and deleted: ' + (-not (Test-Path -LiteralPath $ans)))
    $need = @('sdsys-password', 'sdsys-sd-password', 'account-password')
    if (@($need | Where-Object { -not $A[$_] }).Count) { Add-WitResult '433' 'coreinst: the three passwords' 'NOT-MEASURED' ('the answers file did not give ' + ($need -join ', ')) }
    else {
        $con = @(
            @{ Name = 'sdsys-windows'; Prompt = '(?-i)SDSYS password: *$'; Send = ($A['sdsys-password'] + "`r") },
            @{ Name = 'sdsys-windows-repeat'; Prompt = '(?-i)Repeat new password: *$'; Send = ($A['sdsys-password'] + "`r") },
            @{ Name = 'sdsys-sd'; Prompt = '(?-i)(^|\n)New password: *$'; Send = ($A['sdsys-sd-password'] + "`r") },
            @{ Name = 'sdsys-sd-repeat'; Prompt = '(?-i)Repeat new password: *$'; Send = ($A['sdsys-sd-password'] + "`r") },
            @{ Name = 'account'; Prompt = '(?-i) SD password: *$'; Send = ($A['account-password'] + "`r") },
            @{ Name = 'account-repeat'; Prompt = '(?-i)Enter password again: *$'; Send = ($A['account-password'] + "`r") })
        $r = Invoke-CoreInstall 'coreinst' $con @($A['sdsys-password'], $A['sdsys-sd-password'], $A['account-password']) ([string]$A['tasks']) '440'
        $A = @{}
        if ($null -ne $r) {
            $winStep = Get-ConStep $r.Console 'local Windows sdsys account'
            $sdStep = Get-ConStep $r.Console 'SD Core password for SDSYS'
            $acStep = Get-ConStep $r.Console 'Password for \S+''s SD Core account'
            Write-WitRaw 'coreinst: the three steps as cut from the console' ("[Windows]`n" + $winStep + "`n[SDSYS SD Core]`n" + $sdStep + "`n[account]`n" + $acStep)
            Set-WitCompare '433' 'coreinst: every console answer was typed and Setup ended' $true $r.Ok $true '' ($r.Why)
            Set-WitVerdict '433' 'coreinst: SDSYS_PW_SETUP set SDSYS''s SD Core password' $sdStep '(?-i)SDSYS PASSWORD: SET' @('(?-i)SDSYS PASSWORD: (FAILED|NOT SET|KEPT)')
            Set-WitCompare '433' 'coreinst: SDSYS''s SD Core credential is set afterwards' $true (Test-SdsysCred 'coreinst')
            Set-WitVerdict '433' 'coreinst: SDSYS''s Windows password accepted' $winStep '(?-i)Password accepted\.' @('(?-i)ERROR: (Windows refused|Three attempts|Passwords do not match)')
            Set-WitVerdict '433' 'coreinst: tester''s SD Core password set' $acStep '(?-i)Password (set for account|changed|accepted)' @('(?-i)Password not changed|ERROR:')
            Set-WitCompare '433' 'coreinst: tester''s SD Core credential is set afterwards' $true (Test-SdsysCred 'coreinst' 'tester')
            $t = Get-ScreenText $r 'tasks'
            Set-WitVerdict '440' 'coreinst: the tasks page offers the API to "other computers"' $t '(?-i)Let other computers reach it' @($retired440)
            Set-WitVerdict '440' 'coreinst: the tasks page offers ssh to "other computers"' $t '(?-i)Let other computers connect to this one over ssh \(port 22\)' @($retired440) 'shown only when no ssh server was there (-RemoveOpenSsh)'
            Write-WitRaw 'coreinst: the Ready page (the tasks chosen)' (Get-ScreenText $r 'ready')
        }
    }
}

# ---------------------------------------------------------------------------------------------------- Core uninstalls

function Invoke-CoreUninstall([string]$Section, [string]$Db, [string]$Conf) {
    $u = Get-CoreUninstaller
    if ($u -eq '' -or -not (Test-Path -LiteralPath $u)) { Add-WitResult '434' ($Section + ': the uninstaller') 'NOT-MEASURED' 'no single SD Core uninstall entry with its file'; return }
    $api = @(Get-ChildItem -LiteralPath (Join-Path $env:ProgramFiles 'SD') -Recurse -Filter 'sd-sdsysapi.ps1' -File -ErrorAction SilentlyContinue | Select-Object -First 1)
    if ($api.Count -eq 1) {
        Write-Wit ('  > powershell -NoProfile -ExecutionPolicy Bypass -File ' + $api[0].FullName + ' -Action on -Entries 192.0.2.0/24')
        $o = @(& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $api[0].FullName -Action on -Entries '192.0.2.0/24' 2>&1 | ForEach-Object { [string]$_ })
        Write-WitRaw ('sd-sdsysapi on (exit ' + $LASTEXITCODE + ')') ($o -join "`n")
    } else { Write-Wit '  sd-sdsysapi.ps1 not found under Program Files\SD' }
    # Opus review S1: the TLS identity (sd-tls\api.pem) is made at the API's first connection, and a fresh clone has had none.  One
    # TLS handshake to the API on this computer makes it, as any first client would; the certificate is not checked (nothing is sent).
    try {
        $tc = New-Object Net.Sockets.TcpClient('127.0.0.1', 4247)
        $ssl = New-Object Net.Security.SslStream($tc.GetStream(), $false, ({ $true } -as [Net.Security.RemoteCertificateValidationCallback]))
        $ssl.AuthenticateAsClient('localhost')
        Write-Wit ('  TLS handshake with 127.0.0.1:4247: ' + $ssl.SslProtocol + ', server certificate ' + $ssl.RemoteCertificate.Subject)
        $ssl.Close(); $tc.Close()
    } catch { Write-Wit ('  TLS handshake with 127.0.0.1:4247 failed: ' + $_.Exception.Message) }
    Start-Sleep -Seconds 3
    $before = Get-DataState
    Show-DataState 'before' $before
    $block = (Test-Path -LiteralPath $sshdCfg) -and ((Get-Content -Raw -LiteralPath $sshdCfg -ErrorAction SilentlyContinue) -match '# --- BEGIN SD local-only ssh')
    Write-Wit ('  before: ' + $sshdCfg + ' holds SD''s local-only block: ' + $block)
    if (-not $before.Contains('sd-tls\sdsys-api')) { Add-WitResult '434' ($Section + ': sd-tls\sdsys-api before the uninstall') 'NOT-MEASURED' 'the API setting could not be made, so its fate cannot be read'; return }
    $tlsOther = @($before.Keys | Where-Object { $_ -like 'sd-tls\*' -and $_ -ne 'sd-tls\sdsys-api' })
    Set-UiShotDir (Join-Path $shotRoot $Section)
    $word = @{ k = '^Keep'; d = '^Delete' }
    $rules = @(
        @{ Name = 'sure'; Match = '(?-i)Are you sure you want to completely remove'; Press = '^&?Yes'; Once = $true },
        @{ Name = 'accounts'; Match = '(?-i)Remove the Windows accounts SD Core created\?'; Press = '^Keep'; Once = $true },
        @{ Name = 'database'; Match = '(?-i)Remove the SD Core database\?'; Press = $word[$Db]; Once = $true },
        @{ Name = 'config'; Match = '(?-i)Remove the SD Core configuration file\?'; Press = $word[$Conf]; Once = $true },
        @{ Name = 'closing'; Match = '(?-i)SD Core database: (KEPT|DELETED|DELETE requested)'; Press = '^OK$'; Once = $true },
        @{ Name = 'removed'; Match = '(?-i)was successfully removed|could not be removed'; Press = '^OK$'; Once = $true },
        @{ Name = 'message-ok'; Match = '(?s)\n\s*Button OK\b'; Press = '^OK$' },
        @{ Name = 'progress'; Match = '(?-i)Uninstall Status|Please wait while'; Wait = $true }
    )
    $r = Invoke-UiRun -Start @{ File = $u; Args = '' } -Rules $rules -TimeoutSec 900 -StuckSec 240
    Write-Wit ('  ' + $Section + ': driver ok=' + $r.Ok + ' (' + $r.Why + '), uninstaller exit ' + $r.ExitCode + ', ' + $r.Screens.Count + ' screens')
    # Opus review B3: the uninstall must be SEEN to have happened before anything about what it left counts - its five screens in
    # order, the driver's clean end, the uninstaller's file and entry gone.  Otherwise "keep everything" would pass on a no-op.
    $seq = @($r.Screens | ForEach-Object { $_.Name } | Where-Object { $_ -in 'sure', 'database', 'config', 'closing', 'removed' })
    $inOrder = (($seq -join ',') -eq 'sure,database,config,closing,removed')
    $sw = [Diagnostics.Stopwatch]::StartNew()
    while ($sw.Elapsed.TotalSeconds -lt 60 -and (Test-Path -LiteralPath $u)) { Start-Sleep -Seconds 1 }
    $gone = -not (Test-Path -LiteralPath $u)
    $entry = @(Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*' -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -like 'SD Core*' -and $_.DisplayName -notlike '*Solo*' }).Count
    Write-Wit ('  ' + $Section + ': screens seen ' + ($seq -join ',') + '; in order ' + $inOrder + '; ' + $u + ' gone ' + $gone + '; SD Core uninstall entries left ' + $entry)
    if (-not ($r.Ok -and $inOrder -and $gone -and $entry -eq 0)) {
        Add-WitResult '434' ($Section + ': the uninstall happened (its screens in order, a clean end, the uninstaller and its entry gone)') 'FAIL' ('driver ' + $r.Why + '; screens ' + ($seq -join ','))
        return
    }
    Add-WitResult '434' ($Section + ': the uninstall happened (sure, database, config, closing, removed; uninstaller and entry gone)') 'INFO'
    # the uninstaller's copy may still be deleting when the original has gone: the tree is read once it is quiet for 10 s
    $prev = ''; $sw = [Diagnostics.Stopwatch]::StartNew(); $quiet = 0
    while ($sw.Elapsed.TotalSeconds -lt 120 -and $quiet -lt 10) { Start-Sleep -Seconds 1; $now = ((Get-DataState).Keys -join '|'); if ($now -eq $prev) { $quiet++ } else { $quiet = 0; $prev = $now } }
    $after = Get-DataState
    Show-DataState 'after' $after
    Test-Screens '434' $Section $r
    $closing = Get-ScreenText $r 'closing'
    $wantDb = $(if ($Db -eq 'd') { 'DELETED' } else { 'KEPT' }); $wantConf = $(if ($Conf -eq 'd') { 'DELETED' } else { 'KEPT' })
    Set-WitVerdict '434' ($Section + ': the closing box reports the answers') $closing ('(?s)(?-i)SD Core database: ' + $wantDb + '.*Configuration file: ' + $wantConf) @('(?-i)could NOT be removed|DELETE requested')
    # 434's rule: sdsys-api follows the configuration, every other sd-tls file the database, sd.conf the configuration
    $apiKept = $after.Contains('sd-tls\sdsys-api'); $confKept = $after.Contains('sd.conf')
    $tlsKept = @($tlsOther | Where-Object { $after.Contains($_) -and $after[$_] -eq $before[$_] }).Count
    $sdsysLeft = @($after.Keys | Where-Object { $_ -like 'sdsys\*' }).Count
    Write-Wit ('  after: sdsys-api ' + $apiKept + ', sd.conf ' + $confKept + ', TLS identity files unchanged ' + $tlsKept + ' of ' + $tlsOther.Count + ', sdsys\ files ' + $sdsysLeft)
    Set-WitCompare '434' ($Section + ': sd-tls\sdsys-api (follows the configuration)') ($Conf -eq 'k') $apiKept
    Set-WitCompare '434' ($Section + ': sd.conf (the configuration)') ($Conf -eq 'k') $confKept
    Set-WitCompare '434' ($Section + ': the TLS identity, ' + $tlsOther.Count + ' file(s) (follows the database)') $(if ($Db -eq 'k') { $tlsOther.Count } else { 0 }) $tlsKept ($tlsOther.Count -gt 0) 'no TLS identity file was there before'
    Set-WitCompare '434' ($Section + ': the database (sdsys\ has files)') ($Db -eq 'k') ($sdsysLeft -gt 0)
    if ($Db -eq 'd') {
        $extra = @($after.Keys | Where-Object { $_ -ne 'sd.conf' -and $_ -ne 'sd-tls\sdsys-api' })
        Set-WitCompare '434' ($Section + ': nothing but the configuration''s files left') 0 $extra.Count $true '' ($extra -join ', ')
    }
    if ($block) { Set-WitVerdict '450' ($Section + ': the closing box says the local-only ssh block was kept') $closing '(?-i)Kept: the ssh server SD Core installed still listens on this computer only' }
    else { Add-WitResult '450' ($Section + ': the closing box''s ssh note') 'NOT-MEASURED' ('sshd_config held no SD local-only block before the uninstall') }
}

foreach ($s in @('uninskk', 'uninskd', 'uninsdk', 'uninsdd')) {
    if ($sections -notcontains $s) { continue }
    $db = $s.Substring(5, 1); $cf = $s.Substring(6, 1)
    Write-Wit ('=== ' + $s + ': SD Core uninstalled at its screens: accounts Keep, database ' + $(if ($db -eq 'k') { 'Keep' } else { 'Delete' }) + ', configuration ' + $(if ($cf -eq 'k') { 'Keep' } else { 'Delete' }) + ' (434, 450)')
    Invoke-CoreUninstall $s $db $cf
}

if ($sections -contains 'keepinst') {
    Write-Wit '=== keepinst: SD Core installed again over the kept database; Enter at both SDSYS prompts (433 keep)'
    $con = @(
        @{ Name = 'sdsys-windows'; Prompt = '(?-i)SDSYS password: *$'; Send = "`r" },
        @{ Name = 'sdsys-sd'; Prompt = '(?-i)(^|\n)New password: *$'; Send = "`r" })
    # Opus re-review S-A: "kept" means after an uninstall that kept the database - no SD Core uninstall entry, SDSYS's credential
    # there.  Otherwise this is an upgrade, which says the same words, and nothing about 433's keep is measured.
    $pre = @(Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*' -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -like 'SD Core*' -and $_.DisplayName -notlike '*Solo*' }).Count
    $preCred = Test-SdsysCred 'keepinst (before)'
    Write-Wit ('  keepinst before: SD Core uninstall entries ' + $pre + '; SDSYS credential kept ' + $preCred)
    $r = $null
    if ($pre -ne 0 -or -not $preCred) { Add-WitResult '433' 'keepinst: an uninstall that kept the database before it' 'NOT-MEASURED' ('SD Core uninstall entries ' + $pre + ', SDSYS credential ' + $preCred + ': not a kept reinstall') }
    else { $r = Invoke-CoreInstall 'keepinst' $con @() '' '433' }
    if ($null -ne $r) {
        $sdStep = Get-ConStep $r.Console 'SD Core password for SDSYS'
        Write-WitRaw 'keepinst: the SDSYS SD Core step as cut from the console' $sdStep
        Set-WitCompare '433' 'keepinst: every console answer was typed and Setup ended' $true $r.Ok $true '' ($r.Why)
        Set-WitVerdict '433' 'keepinst: the window says SDSYS already has an SD Core password' $sdStep '(?-i)SDSYS already has an SD Core password'
        Set-WitVerdict '433' 'keepinst: Enter kept it' $sdStep '(?-i)SDSYS PASSWORD: KEPT' @('(?-i)SDSYS PASSWORD: (SET|FAILED|NOT SET)')
        Set-WitCompare '433' 'keepinst: SDSYS''s SD Core credential still exists' $true (Test-SdsysCred 'keepinst')
    }
}

if ($sections -contains 'enterinst') {
    Write-Wit '=== enterinst: SD Core installed with no database; Enter at both SDSYS prompts, tester''s password typed (433 Enter)'
    # Opus review B2: an empty answer at tester's prompt is asked again (Set-AttachedAccountPassword, three tries), so tester's is
    # typed (made here, never printed); the row is about SDSYS's Enter
    $pt = New-UiPassword
    $con = @(
        @{ Name = 'sdsys-windows'; Prompt = '(?-i)SDSYS password: *$'; Send = "`r" },
        @{ Name = 'sdsys-sd'; Prompt = '(?-i)(^|\n)New password: *$'; Send = "`r" },
        @{ Name = 'account'; Prompt = '(?-i) SD password: *$'; Send = ($pt + "`r") },
        @{ Name = 'account-repeat'; Prompt = '(?-i)Enter password again: *$'; Send = ($pt + "`r") })
    # Opus delta review N5: "no database" means after an uninstall that deleted it - no SD Core uninstall entry, no SDSYS credential.
    # Otherwise this is an upgrade over a kept one, and its FAIL would be charged to 433.
    $pre = @(Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*' -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -like 'SD Core*' -and $_.DisplayName -notlike '*Solo*' }).Count
    $preCred = Test-SdsysCred 'enterinst (before)'
    Write-Wit ('  enterinst before: SD Core uninstall entries ' + $pre + '; SDSYS credential there ' + $preCred)
    $r = $null
    if ($pre -ne 0 -or $preCred) { Add-WitResult '433' 'enterinst: an uninstall that deleted the database before it' 'NOT-MEASURED' ('SD Core uninstall entries ' + $pre + ', SDSYS credential ' + $preCred + ': not an install with no database') }
    else { $r = Invoke-CoreInstall 'enterinst' $con @($pt) '' '433' }
    $pt = $null
    if ($null -ne $r) {
        $sdStep = Get-ConStep $r.Console 'SD Core password for SDSYS'
        Write-WitRaw 'enterinst: the SDSYS SD Core step as cut from the console' $sdStep
        Set-WitCompare '433' 'enterinst: every console answer was typed and Setup ended' $true $r.Ok $true '' ($r.Why)
        Set-WitVerdict '433' 'enterinst: the window offers the first sign-in instead' $sdStep '(?-i)Press\s+Enter\s+to\s+set\s+it\s+at\s+SDSYS''s\s+first\s+sign-in\s+instead'
        Set-WitVerdict '433' 'enterinst: Enter left it to the first sign-in' $sdStep '(?-i)SDSYS PASSWORD: NOT SET \(asked at first sign-in\)' @('(?-i)SDSYS PASSWORD: (SET|FAILED|KEPT)')
        Set-WitCompare '433' 'enterinst: SDSYS has no SD Core credential' $false (Test-SdsysCred 'enterinst')
    }
}

# ---------------------------------------------------------------------------------------------------- Solo

if ($sections -contains 'solodel') {
    Write-Wit '=== solodel: SD Core Solo uninstalled at its screens, answering Delete (SOLO 96)'
    $unins = Join-Path $soloRoot 'unins000.exe'
    $rulesBefore = @('SD-Solo-API-In-TCP', 'SD-Solo-SSH-In-TCP' | ForEach-Object { $x = Get-NetFirewallRule -Name $_ -ErrorAction SilentlyContinue; Write-Wit ('  before: ' + $_ + ' ' + $(if ($x) { 'enabled=' + $x.Enabled + ' profile=' + $x.Profile } else { 'ABSENT' })); [bool]$x })
    if (-not (Test-Path -LiteralPath $unins)) { Add-WitResult 'SOLO 96' 'solodel: the uninstaller' 'NOT-MEASURED' ('no ' + $unins) }
    elseif (@($rulesBefore | Where-Object { $_ }).Count -ne 2) { Add-WitResult 'SOLO 96' 'solodel: both rules before (control)' 'NOT-MEASURED' 'both of Solo''s rules must be there before Delete is answered' }
    else {
        Set-UiShotDir (Join-Path $shotRoot 'solodel')
        $rules = @(
            @{ Name = 'sure'; Match = '(?-i)Are you sure you want to completely remove'; Press = '^&?Yes'; Once = $true },
            @{ Name = 'keepdelete'; Match = '(?-i)Keep or delete your SD Core Solo data and configuration\?'; Press = '^Delete'; Once = $true },
            @{ Name = 'deleted'; Match = '(?-i)were deleted from|could not be deleted|could not be removed'; Press = '^OK$'; Once = $true },
            @{ Name = 'removed'; Match = '(?-i)was successfully removed'; Press = '^OK$'; Once = $true },
            @{ Name = 'message-ok'; Match = '(?s)\n\s*Button OK\b'; Press = '^OK$' },
            @{ Name = 'progress'; Match = '(?-i)Uninstall Status|Please wait while'; Wait = $true }
        )
        $r = Invoke-UiRun -Start @{ File = $unins; Args = '' } -Rules $rules -TimeoutSec 600 -StuckSec 180
        Write-Wit ('  solodel: driver ok=' + $r.Ok + ' (' + $r.Why + '), uninstaller exit ' + $r.ExitCode + ', ' + $r.Screens.Count + ' screens')
        $sw = [Diagnostics.Stopwatch]::StartNew()
        while ($sw.Elapsed.TotalSeconds -lt 120 -and ((Get-NetFirewallRule -Name 'SD-Solo-API-In-TCP', 'SD-Solo-SSH-In-TCP' -ErrorAction SilentlyContinue) -or (Test-Path -LiteralPath $unins))) { Start-Sleep -Seconds 2 }
        Test-Screens 'SOLO 96' 'solodel' $r
        Set-WitVerdict 'SOLO 96' 'solodel: Delete was the answer and the data went' (Get-ScreenText $r 'deleted') '(?-i)were deleted from' @('(?-i)could not be')
        foreach ($n in @('SD-Solo-API-In-TCP', 'SD-Solo-SSH-In-TCP')) {
            $x = Get-NetFirewallRule -Name $n -ErrorAction SilentlyContinue
            Write-Wit ('  after: ' + $n + ' ' + $(if ($x) { 'enabled=' + $x.Enabled + ' profile=' + $x.Profile } else { 'ABSENT' }))
            Set-WitCompare 'SOLO 96' ('solodel: ' + $n + ' gone after Delete') $false ([bool]$x)
        }
    }
}

if ($sections -contains 'soloinst') {
    Write-Wit '=== soloinst: SD Core Solo installed at its screens (440, Solo)'
    $exe = Get-Installer 'sd-solo-setup*.exe'
    if ($exe -eq '') { Add-WitResult '440' 'soloinst: the installer' 'NOT-MEASURED' 'wanted exactly one sd-solo-setup*.exe in C:\sdw' }
    else {
        $pa = New-UiPassword; $pb = New-UiPassword
        Set-UiShotDir (Join-Path $shotRoot 'soloinst')
        $rules = @(
            @{ Name = 'welcome'; Match = '(?-i)Welcome to the'; Press = '^&?Next'; Once = $true },
            @{ Name = 'reload'; Match = '(?-i)Saved data was found'; Press = '^&?Next'; Once = $true },
            @{ Name = 'account'; Match = '(?-i)Account password'; Edits = @($pa, $pa); Press = '^&?Next'; Once = $true },
            @{ Name = 'admin'; Match = '(?-i)Administrator password'; Edits = @($pb, $pb); Press = '^&?Next'; Once = $true },
            @{ Name = 'global'; Match = '(?-i)Global password'; Press = '^&?Next'; Once = $true },
            @{ Name = 'osaccess'; Match = '(?-i)Shell and OS access'; Press = '^&?Next'; Once = $true },
            @{ Name = 'start'; Match = '(?-i)Where sessions start'; Press = '^&?Next'; Once = $true },
            @{ Name = 'viewer'; Match = '(?-i)PDF reader'; Press = '^&?Next'; Once = $true },
            @{ Name = 'tasks'; Match = $tasksMatch; Press = '^&?Next'; Once = $true }
        ) + $wizardTail
        $r = Invoke-UiRun -Start @{ File = $exe; Args = '/LOG="C:\sdw\setup-ui-soloinst.log"' } -Rules $rules -Secrets @($pa, $pb) -TimeoutSec 1700 -StuckSec 240
        $pa = $null; $pb = $null
        Write-Wit ('  soloinst: driver ok=' + $r.Ok + ' (' + $r.Why + '), setup exit ' + $r.ExitCode + ', ' + $r.Screens.Count + ' screens')
        $sl = @(Select-String -LiteralPath 'C:\sdw\setup-ui-soloinst.log' -Pattern 'SD Core Solo: ' -ErrorAction SilentlyContinue | ForEach-Object { $_.Line })
        Write-WitRaw 'soloinst: setup-ui-soloinst.log (SD Core Solo lines)' ($sl -join "`n")
        Test-Screens '440' 'soloinst' $r
        $t = Get-ScreenText $r 'tasks'
        Set-WitVerdict '440' 'soloinst: the tasks page offers the API to "other computers"' $t '(?-i)Let other computers reach it' @($retired440)
        Set-WitCompare '440' 'soloinst: Setup ended with exit 0' 0 $r.ExitCode
    }
}

# ---------------------------------------------------------------------------------------------------- the screenshots, for Fetch

if (Test-Path -LiteralPath $shotRoot) {
    $zip = Join-Path $script:WitRoot ('shots-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.zip')
    try {
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        [IO.Compression.ZipFile]::CreateFromDirectory($shotRoot, $zip)
        Write-Wit ('  SHOTS ' + $zip + ' ' + (Get-Item -LiteralPath $zip).Length + ' bytes SHA-256 ' + (Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash +
                   ' (' + @(Get-ChildItem -LiteralPath $shotRoot -Recurse -Filter '*.png').Count + ' PNGs)')
        Remove-Item -LiteralPath $shotRoot -Recurse -Force -ErrorAction SilentlyContinue
    } catch { Write-Wit ('  the screenshots could not be zipped: ' + $_.Exception.Message) }
}
exit (Complete-Wit)
