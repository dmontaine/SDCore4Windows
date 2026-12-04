<#
.SYNOPSIS
    Does SETPTR mode 1 print to a Windows printer - the one named with AT, and
    the user's default when none is named - and say so when it cannot?
    RELEASE_1.1 54.  ELEVATED (it creates two local printers).

.DESCRIPTION
    Until 17 Sep 2026 a mode-1 print job was written to sdsys\prt and handed to
    "lp" through system(); the install has no shell and no lp, so every job
    vanished with no message.  spool_print_job() now hands the file to
    PowerShell's Out-Printer (linuxprt.c).  This is the witness, and it has to
    print to something whose output can be READ BACK - the box's real default
    printer may be paper, or "Microsoft Print to PDF" on a PORTPROMPT: port that
    raises a Save dialog no unattended session can answer.  So it makes its own:

      two printers on the "Generic / Text Only" driver, each on a LOCAL PORT
      WHOSE NAME IS A FILE PATH, which Windows spools straight into that file.
      <Prefix>a is the printer SETPTR names with AT; <Prefix>d is made the
      running user's DEFAULT for the run (the previous default is recorded and
      put back, and "Let Windows manage my default printer" is turned off for
      the run because it ignores SetDefaultPrinter - also put back).  Neither
      touches paper.  The driver ships STAGED, not installed; if this run has
      to install it, it removes it again.

    Legs, each an SD session driven through sd.exe:
      1. named   SETPTR 0,...,1,AT <Prefix>a,BRIEF then LIST ... LPTR: the
                 text arrives in <Prefix>a's file.
      2. default SETPTR 0,...,1,BRIEF (no AT): the text arrives in <Prefix>d's
                 file - the default-printer path, which is the one that reads
                 "prints to the default Windows printer".
      3. refusal SETPTR ... AT zz-no-such-printer: the session prints
                 "Print job not sent: Windows refused it for printer ..." and
                 NEITHER file gains a job (the null case: a job going to the
                 wrong printer would be worse than none).
    Before any leg, both files are asserted ABSENT, so a stale file cannot
    score.  The job text carries the run's own prefix, so a file from another
    run cannot either.

    4 Dec 2026 - RELEASE_1.1 430: SPOOLER is Linux's COMMAND now (linuxprt.c
    spool_print_job).  Three more legs set SPOOLER= in the installed sd.conf
    (each new session reads it: sysseg.c session_trust, no restart) and put
    the file back byte for byte at the end (SHA-256 compared):
      5. command  SPOOLER=<stage>\rec.ps1 with AT <Prefix>a: the script is
                  run with Linux's arguments ('-d' <Prefix>a <job file>) and
                  copies the job (it carries WHO); <Prefix>a's file does NOT
                  grow (the command, not Windows printing, took the job).
      6. status   SPOOLER=<stage>\fail.ps1 (exit 3): the session says
                  "Print job not sent: SPOOLER ... ended with status 3".
      7. name     SPOOLER=<Prefix>a (no command by that name: the 2.0-0
                  printer-name setting) with no AT: the job lands in
                  <Prefix>a's file; the default printer's file does not grow.
    Empty SPOOLER is legs 2-3 (the default printer), as delivered.
    4 Dec 2026, after round E: a file port OVERWRITES its file per job and
    every leg prints the same listing, so legs 5 and 7 delete both port
    files first and judge by whether a file comes back, not by its size.

    NO ACCOUNT AND NO PROFILE: the prefix names two printers and two files,
    nothing in Windows' account database - so it is declared in
    clean-test-profiles.ps1's $notProfiles, not $stems.

.OUTPUTS
    Exit 0 every decisive check passed, 1 a check failed, 2 could not run.
#>

param(
    [Parameter(Mandatory = $true)] [string] $Prefix,
    [switch] $Keep
)

$ErrorActionPreference = 'Stop'

$Gplbld  = Split-Path -Parent $MyInvocation.MyCommand.Path
$sdExe   = Join-Path $env:ProgramFiles 'SD\usr\bin\sd.exe'
$ESC     = [char]27
$Driver  = 'Generic / Text Only'
$Stage   = Join-Path $env:ProgramData ('sdprint-' + $Prefix)
$PrnA    = $Prefix + 'a'          # named with AT
$PrnD    = $Prefix + 'd'          # the default for the run
$FileA   = Join-Path $Stage ($PrnA + '.prn')
$FileD   = Join-Path $Stage ($PrnD + '.prn')
$Marker  = 'ZZPRINT' + $Prefix.ToUpper()
$DefaultKey = 'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Windows'   # the user's default printer and LegacyDefaultPrinterMode
$Conf     = Join-Path $env:ProgramData 'SD\sd.conf'      # RELEASE_1.1 430's legs set SPOOLER= here and put the file back
$ConfKeep = Join-Path $env:ProgramData ('SD\sd.conf.before-' + $Prefix)
$RecPs1   = Join-Path $Stage 'rec.ps1'
$FailPs1  = Join-Path $Stage 'fail.ps1'
$RecArgs  = Join-Path $Stage 'spool-args.txt'
$RecJob   = Join-Path $Stage 'spool-job.txt'
$confHash = ''

$logDir = Join-Path $env:LOCALAPPDATA 'SD-verify'
if (-not (Test-Path -LiteralPath $logDir)) { $null = New-Item -ItemType Directory -Path $logDir -Force }
$log = Join-Path $logDir ('verify-print-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.log')
try { Start-Transcript -Path $log -Force | Out-Null } catch { }
Write-Host "transcript: $log"

$results = New-Object System.Collections.ArrayList
$failed  = $false
$refused = ''          # a SETUP: message - the run could not arrange its own preconditions, exit 2
$setMode = $false      # this run changed LegacyDefaultPrinterMode and must put it back
$prevMode = $null
$sizeAfterNamed = 0
$prevDefault = $null
$madeA = $false; $madeD = $false; $madePortA = $false; $madePortD = $false

function Note($check, $expected, $got) {
    $pass = ($expected -eq $got)
    if (-not $pass) { $script:failed = $true }
    $null = $results.Add([pscustomobject]@{ Check = $check; Expected = $expected; Observed = $got })
    Write-Host ("  [{0}] {1}: expected {2}, got {3}" -f $(if ($pass) { 'PASS' } else { 'FAIL' }), $check, $expected, $got)
}
function Fail($msg) { Write-Host ''; Write-Host "STOPPED: $msg" -ForegroundColor Red; try { Stop-Transcript | Out-Null } catch { }; exit 1 }
function Refuse($msg) {
    if ($script:failed) { Fail ($msg + '  (a decisive check had already FAILED, so this is exit 1, not 2)') }
    Write-Host ''; Write-Host "COULD NOT RUN: $msg" -ForegroundColor Yellow; try { Stop-Transcript | Out-Null } catch { }; exit 2
}
function Step($n, $msg) { Write-Host ''; Write-Host "== [$n] $msg" -ForegroundColor Cyan }

function Invoke-SD([string[]]$commands, [int]$TimeoutSec = 90) {
    $expanded = New-Object System.Collections.ArrayList
    foreach ($c in $commands) {
        $null = $expanded.Add($c)
        if ($c -match '^\s*LOGTO\b') { $null = $expanded.Add('TERM 200,9999') }
    }
    $body = "`n" + ((@('TERM 200,9999') + $expanded + @('OFF')) -join "`n") + "`n"
    # 2>&1 and stringify INSIDE the job: sd's PowerShell child writes Windows'
    # refusal ("Settings to access printer 'x' are not valid") to stderr, which
    # comes through sd.exe's stderr, and Receive-Job re-raises a job's error
    # stream in the caller - where $ErrorActionPreference = 'Stop' made the
    # refusal leg die instead of reading it (b177).  Merged as text it is
    # evidence, in Windows' own words, of what the session was told.
    $job = Start-Job -ScriptBlock { param($exe, $text) $text | & $exe 2>&1 | ForEach-Object { "$_" } } -ArgumentList $sdExe, $body
    if (Wait-Job $job -Timeout $TimeoutSec) { $out = Receive-Job $job -ErrorAction SilentlyContinue }
    else { Stop-Job $job; $out = Receive-Job $job -ErrorAction SilentlyContinue; $out += "<<TIMED OUT after $TimeoutSec s>>" }
    Remove-Job $job -Force
    return (($out -join "`n") -replace ($ESC + '\[[0-9]*[A-Za-z]'), '')
}

# A file port's output lands when the spooler has finished, not when SD's
# session returns; give it a moment, but never score an absent file as present.
function Wait-Job-File([string]$path, [int]$seconds = 20) {
    $deadline = (Get-Date).AddSeconds($seconds)
    while ((Get-Date) -lt $deadline) {
        if ((Test-Path -LiteralPath $path) -and ((Get-Item -LiteralPath $path).Length -gt 0)) { Start-Sleep -Milliseconds 500; return $true }
        Start-Sleep -Milliseconds 500
    }
    return (Test-Path -LiteralPath $path)
}

# 0 for a file that is not there, so a leg that expects "unchanged" can read a
# size before and after without dying on the absent case (b176 did).
function File-Size([string]$path) {
    if (Test-Path -LiteralPath $path) { return [long](Get-Item -LiteralPath $path).Length } else { return [long]0 }
}

function Show($label, $text) {
    Write-Host "  --- $label ---"
    ($text -split "`n") | Where-Object { $_.Trim() -ne '' } | ForEach-Object { Write-Host ('  | ' + $_) }
}

# ---------------------------------------------------------------------------
$me = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
if (-not $me.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) { Refuse 'Run this from an ELEVATED PowerShell - it creates two local printers.' }
& (Join-Path $Gplbld 'assert-current.ps1')
if ($LASTEXITCODE -ne 0) { Refuse 'assert-current says the install is not current. Cycle first.' }
if (-not (Get-Service Spooler -ErrorAction SilentlyContinue) -or (Get-Service Spooler).Status -ne 'Running') { Refuse 'the Print Spooler service is not running.' }
# Get-PrinterDriver lists INSTALLED drivers.  Windows ships this one STAGED in
# the driver store (prnge001.inf) and installs it on first use, so a box that has
# never made a text printer has it in the store and not in the list - measured
# 17 Sep 2026, run b175, where the first version of this check refused on
# exactly that.  Add-PrinterDriver -Name installs it from the store; if this run
# installed it, cleanup removes it again so the box is left as it was found.
$installedDriver = $false
if (-not (Get-PrinterDriver -Name $Driver -ErrorAction SilentlyContinue)) {
    Write-Host "  '$Driver' is not installed; installing it from the driver store"
    try { Add-PrinterDriver -Name $Driver } catch { Refuse "the '$Driver' printer driver is not installed and Add-PrinterDriver could not install it from the driver store: $($_.Exception.Message)" }
    if (-not (Get-PrinterDriver -Name $Driver -ErrorAction SilentlyContinue)) { Refuse "Add-PrinterDriver returned and '$Driver' is still not listed." }
    $installedDriver = $true
    Write-Host "  installed (this run will remove it again)"
} else {
    Write-Host "  '$Driver' is already installed (left in place at the end)"
}
if (Get-Printer -Name $PrnA -ErrorAction SilentlyContinue) { Refuse "a printer named $PrnA already exists - a stale run? remove it first." }
if (Get-Printer -Name $PrnD -ErrorAction SilentlyContinue) { Refuse "a printer named $PrnD already exists - a stale run? remove it first." }

try {
    # -----------------------------------------------------------------------
    Step 1 'Two printers on file ports, one of them the default for this run'
    if (Test-Path -LiteralPath $Stage) { Remove-Item -LiteralPath $Stage -Recurse -Force }
    $null = New-Item -ItemType Directory -Path $Stage -Force
    # The spooler (SYSTEM) writes the port file; make sure it may.
    $null = & icacls.exe $Stage /grant '*S-1-5-18:(OI)(CI)F' /T
    Add-PrinterPort -Name $FileA; $madePortA = $true
    Add-PrinterPort -Name $FileD; $madePortD = $true
    Add-Printer -Name $PrnA -DriverName $Driver -PortName $FileA; $madeA = $true
    Add-Printer -Name $PrnD -DriverName $Driver -PortName $FileD; $madeD = $true
    Write-Host "  $PrnA -> $FileA"
    Write-Host "  $PrnD -> $FileD"
    $prevDefault = (Get-CimInstance Win32_Printer | Where-Object { $_.Default } | Select-Object -First 1).Name
    Write-Host ("  previous default printer: " + $(if ($prevDefault) { $prevDefault } else { '(none)' }))
    # "Let Windows manage my default printer" (LegacyDefaultPrinterMode 0, the
    # Windows 10+ default) makes Windows set the default to the LAST-USED printer
    # and ignore a programmatic SetDefaultPrinter - measured 17 Sep 2026, run
    # b176: the call returned, the default stayed "Microsoft Print to PDF", and
    # the default leg's job went there.  Per-user, so it is turned off for the
    # run and put back in cleanup.  The SD sessions below run as this same user,
    # so this is the default they see.
    $prevMode = (Get-ItemProperty -Path $DefaultKey -ErrorAction SilentlyContinue).LegacyDefaultPrinterMode
    Write-Host ("  LegacyDefaultPrinterMode before: " + $(if ($null -ne $prevMode) { $prevMode } else { '(absent)' }))
    Set-ItemProperty -Path $DefaultKey -Name LegacyDefaultPrinterMode -Value 1 -Type DWord; $setMode = $true
    # 18 Nov 26: b342 and b345 refused here with the mode already 1 (b341 passed): a printer added a moment
    # earlier is not always ready to be the default.  So try up to 10 times, half a second apart, printing each
    # attempt; the refusal below still fires if none takes.
    $net = New-Object -ComObject WScript.Network
    $nowDefault = $null
    for ($try = 1; $try -le 10; $try++) {
        try { $net.SetDefaultPrinter($PrnD) } catch { Write-Host "  attempt ${try}: SetDefaultPrinter said: $($_.Exception.Message)" }
        $nowDefault = (Get-CimInstance Win32_Printer | Where-Object { $_.Default } | Select-Object -First 1).Name
        Write-Host "  attempt ${try}: default printer now: $nowDefault"
        if ($nowDefault -eq $PrnD) { break }
        Start-Sleep -Milliseconds 500
    }
    if ($nowDefault -ne $PrnD) {
        # Not a product finding: the default leg cannot be measured against a
        # default this run does not control, so stop here rather than score it.
        throw "SETUP: could not make $PrnD the default printer for the run (it is '$nowDefault'); the default leg would measure nothing."
    }
    Note 'the run''s default printer is the file-port printer' $PrnD $nowDefault
    Note 'control: neither port file exists before any job' $false ((Test-Path -LiteralPath $FileA) -or (Test-Path -LiteralPath $FileD))

    # -----------------------------------------------------------------------
    Step 2 "named: SETPTR ... AT $PrnA, then a LIST to the printer"
    $out = Invoke-SD @(("SETPTR 0,80,60,0,0,1,AT $PrnA,BRIEF"), "LIST VOC WITH @ID = ""$Marker"" OR @ID = ""WHO"" @ID LPTR")
    Show 'session' $out
    Note 'named: the session reported no refusal' $false ($out -match 'Print job not sent')
    $arrived = Wait-Job-File $FileA
    Note "named: a job arrived in $PrnA's file" $true $arrived
    $textA = $(if ($arrived) { Get-Content -LiteralPath $FileA -Raw } else { '' })
    Show "$PrnA file" $textA
    Note 'named: the job carries the listing (WHO)' $true ($textA -match '\bWHO\b')
    Note 'named: nothing arrived at the default printer''s file' $false (Test-Path -LiteralPath $FileD)
    $sizeAfterNamed = File-Size $FileA

    # -----------------------------------------------------------------------
    Step 3 'default: SETPTR ... with no AT - the default Windows printer'
    $out = Invoke-SD @('SETPTR 0,80,60,0,0,1,BRIEF', "LIST VOC WITH @ID = ""$Marker"" OR @ID = ""WHO"" @ID LPTR")
    Show 'session' $out
    Note 'default: the session reported no refusal' $false ($out -match 'Print job not sent')
    $arrived = Wait-Job-File $FileD
    Note "default: a job arrived in $PrnD's file" $true $arrived
    $textD = $(if ($arrived) { Get-Content -LiteralPath $FileD -Raw } else { '' })
    Show "$PrnD file" $textD
    Note 'default: the job carries the listing (WHO)' $true ($textD -match '\bWHO\b')
    if (-not $arrived) {
        Write-Host ("  where it went instead: default printer is now '" + (Get-CimInstance Win32_Printer | Where-Object { $_.Default } | Select-Object -First 1).Name + "'; " + $PrnA + "'s file is " + (File-Size $FileA) + " bytes (was " + $sizeAfterNamed + ")")
    }

    # -----------------------------------------------------------------------
    Step 4 'refusal: a printer that does not exist'
    $sizeA = File-Size $FileA
    $sizeD = File-Size $FileD
    $out = Invoke-SD @('SETPTR 0,80,60,0,0,1,AT zz-no-such-printer,BRIEF', "LIST VOC WITH @ID = ""WHO"" @ID LPTR")
    Show 'session' $out
    # 14 Nov 26 (RELEASE_1.1 300): the printer name is printed in single quotes ('zz-no-such-printer': linuxprt.c prints the quoted form it built for the PowerShell
    # command, %s = qprinter), as the 18:26 run's transcript shows; the pattern had none.  The quotes are optional here so the wording can lose or keep them.
    Note 'refusal: the session said the job was not sent, naming the printer' $true ($out -match "Print job not sent: Windows refused it for printer '?zz-no-such-printer'?")
    # linuxprt.c's -Command text catches its own error and writes only the
    # message.  Before that (b177, b178) the user saw PowerShell's six-line
    # dump - "At line:1 char:", carets, CategoryInfo - ahead of SD's line.
    Note 'refusal: Windows'' own sentence reached the terminal' $true ($out -match "Settings to access printer 'zz-no-such-printer' are not valid")
    Note 'refusal: and not PowerShell''s error dump (no CategoryInfo / At line:)' $false ($out -match 'CategoryInfo|FullyQualifiedErrorId|At line:\d+ char:')
    Start-Sleep -Seconds 3
    Note 'refusal: no job went to the named file instead' $sizeA (File-Size $FileA)
    Note 'refusal: no job went to the default file instead' $sizeD (File-Size $FileD)

    # -----------------------------------------------------------------------
    # RELEASE_1.1 430: SPOOLER in sd.conf.  The file is kept beside itself first and put back in the cleanup.
    if (-not (Test-Path -LiteralPath $Conf)) { throw "SETUP: no installed sd.conf at $Conf" }
    if (Test-Path -LiteralPath $ConfKeep) { throw "SETUP: $ConfKeep is there already - a stale run? put it back over sd.conf and delete it." }
    Copy-Item -LiteralPath $Conf -Destination $ConfKeep
    $confHash = (Get-FileHash -LiteralPath $Conf -Algorithm SHA256).Hash
    $confLines = @(Get-Content -LiteralPath $Conf)
    Write-Host ("  sd.conf SPOOLER before: " + $(if (@($confLines | Where-Object { $_ -match '^\s*SPOOLER\s*=' }).Count) { ($confLines | Where-Object { $_ -match '^\s*SPOOLER\s*=' }) -join ' / ' } else { '(no line)' }))
    function Set-Spooler([string]$Value) {
        $l = @($confLines | Where-Object { $_ -notmatch '^\s*SPOOLER\s*=' }) + @('SPOOLER=' + $Value)
        Set-Content -LiteralPath $Conf -Value $l -Encoding Ascii
        $now = @(Get-Content -LiteralPath $Conf | Where-Object { $_ -match '^\s*SPOOLER\s*=' })
        Write-Host ("  sd.conf now: " + ($now -join ' / '))
        if ($now.Count -ne 1 -or $now[0] -ne ('SPOOLER=' + $Value)) { throw "SPOOLER was not set to $Value" }
    }
    # The command: Linux's arguments arrive in $args; the last is the job file.  It writes what it was given and a copy of the job.
    Set-Content -LiteralPath $RecPs1 -Encoding Ascii -Value @(
        "(`$args | ForEach-Object { '[' + `$_ + ']' }) -join ' ' | Set-Content -LiteralPath '$RecArgs' -Encoding Ascii",
        "Copy-Item -LiteralPath `$args[-1] -Destination '$RecJob' -Force",
        'exit 0')
    Set-Content -LiteralPath $FailPs1 -Encoding Ascii -Value @('exit 3')
    # The SD session runs as this user, perhaps not elevated: it must be able to write the two record files.
    $null = & icacls.exe $Stage /grant '*S-1-5-32-545:(OI)(CI)M' /T

    Step 5 "SPOOLER a command: $RecPs1, with AT $PrnA"
    Set-Spooler $RecPs1
    # 4 Dec 26 (round E on clone 201): a file port OVERWRITES its file with each job, and every leg prints the same listing, so a
    # size before and after cannot tell a new job from none.  The port files are deleted first; a job makes the file again.
    Remove-Item -LiteralPath $FileA, $FileD -Force -ErrorAction SilentlyContinue
    Note 'command: control, neither port file is there before the job' $false ((Test-Path -LiteralPath $FileA) -or (Test-Path -LiteralPath $FileD))
    $out = Invoke-SD @(("SETPTR 0,80,60,0,0,1,AT $PrnA,BRIEF"), "LIST VOC WITH @ID = ""$Marker"" OR @ID = ""WHO"" @ID LPTR")
    Show 'session' $out
    Note 'command: the session reported no refusal' $false ($out -match 'Print job not sent')
    $gotArgs = $(if (Test-Path -LiteralPath $RecArgs) { (Get-Content -LiteralPath $RecArgs -Raw).Trim() } else { '' })
    Show 'the command was given' $gotArgs
    Note 'command: it was run (its record of its arguments exists)' $true (Test-Path -LiteralPath $RecArgs)
    Note "command: Linux's printer argument, -d $PrnA" $true ($gotArgs.Contains('[-d] [' + $PrnA + ']'))
    $jobText = $(if (Test-Path -LiteralPath $RecJob) { Get-Content -LiteralPath $RecJob -Raw } else { '' })
    Show 'the job file the command was handed' $jobText
    Note 'command: the job it was handed carries the listing (WHO)' $true ($jobText -match '\bWHO\b')
    Start-Sleep -Seconds 5
    Note "command: no job reached $PrnA's file or the default's (the command took it, not Windows printing)" $false ((Test-Path -LiteralPath $FileA) -or (Test-Path -LiteralPath $FileD))

    Step 6 "SPOOLER a command that fails: $FailPs1 (exit 3)"
    Set-Spooler $FailPs1
    $out = Invoke-SD @('SETPTR 0,80,60,0,0,1,BRIEF', "LIST VOC WITH @ID = ""WHO"" @ID LPTR")
    Show 'session' $out
    Note 'status: the session said the SPOOLER command ended with status 3' $true ($out -match ('Print job not sent: SPOOLER .*' + [regex]::Escape('fail.ps1') + '.* ended with status 3'))

    Step 7 "SPOOLER a printer name (the 2.0-0 setting): $PrnA, no AT"
    Set-Spooler $PrnA
    Remove-Item -LiteralPath $FileA, $FileD -Force -ErrorAction SilentlyContinue
    Note 'name: control, neither port file is there before the job' $false ((Test-Path -LiteralPath $FileA) -or (Test-Path -LiteralPath $FileD))
    $out = Invoke-SD @('SETPTR 0,80,60,0,0,1,BRIEF', "LIST VOC WITH @ID = ""$Marker"" OR @ID = ""WHO"" @ID LPTR")
    Show 'session' $out
    Note 'name: the session reported no refusal' $false ($out -match 'Print job not sent')
    $arrived = Wait-Job-File $FileA
    Note "name: a job arrived in $PrnA's file" $true $arrived
    $textA = $(if ($arrived) { Get-Content -LiteralPath $FileA -Raw } else { '' })
    Show "$PrnA file" $textA
    Note 'name: the job carries the listing (WHO)' $true ($textA -match '\bWHO\b')
    Note 'name: nothing arrived at the default printer''s file' $false (Test-Path -LiteralPath $FileD)
}
catch {
    if ($_.Exception.Message -like 'SETUP:*') {
        $refused = $_.Exception.Message.Substring(6).Trim()
        Write-Host ("verify-print: " + $refused) -ForegroundColor Yellow
    } else {
        Write-Host ("verify-print: " + $_.Exception.Message) -ForegroundColor Red
        $failed = $true
    }
}
finally {
    Write-Host ''
    Write-Host '=== cleanup ==='
    if ($confHash -ne '') {
        try {
            Copy-Item -LiteralPath $ConfKeep -Destination $Conf -Force
            Note 'cleanup: sd.conf is its own bytes again (SHA-256)' $confHash (Get-FileHash -LiteralPath $Conf -Algorithm SHA256).Hash
            Remove-Item -LiteralPath $ConfKeep -Force
        } catch { Write-Host "  could not put sd.conf back: $($_.Exception.Message) - copy $ConfKeep over $Conf" -ForegroundColor Red; $failed = $true }
    }
    try { if ($prevDefault) { (New-Object -ComObject WScript.Network).SetDefaultPrinter($prevDefault); Write-Host "  default printer put back: $prevDefault" } } catch { Write-Host "  could not restore the default printer: $($_.Exception.Message)" }
    if ($setMode) {
        try {
            if ($null -ne $prevMode) { Set-ItemProperty -Path $DefaultKey -Name LegacyDefaultPrinterMode -Value $prevMode -Type DWord; Write-Host "  LegacyDefaultPrinterMode put back: $prevMode" }
            else { Remove-ItemProperty -Path $DefaultKey -Name LegacyDefaultPrinterMode; Write-Host "  LegacyDefaultPrinterMode removed again (was absent)" }
        } catch { Write-Host "  could not restore LegacyDefaultPrinterMode: $($_.Exception.Message)" }
    }
    if (-not $Keep) {
        foreach ($p in @($PrnA, $PrnD)) { try { if (Get-Printer -Name $p -ErrorAction SilentlyContinue) { Remove-Printer -Name $p } } catch { Write-Host "  could not remove printer ${p}: $($_.Exception.Message)" } }
        foreach ($f in @($FileA, $FileD)) { try { if (Get-PrinterPort -Name $f -ErrorAction SilentlyContinue) { Remove-PrinterPort -Name $f } } catch { Write-Host "  could not remove port ${f}: $($_.Exception.Message)" } }
        try { if (Test-Path -LiteralPath $Stage) { Remove-Item -LiteralPath $Stage -Recurse -Force } } catch { }
        Note 'cleanup: both printers gone' $false ([bool](Get-Printer -Name $PrnA -ErrorAction SilentlyContinue) -or [bool](Get-Printer -Name $PrnD -ErrorAction SilentlyContinue))
        if ($installedDriver) {
            try { Remove-PrinterDriver -Name $Driver; Write-Host "  '$Driver' driver removed again (this run installed it)" } catch { Write-Host "  could not remove the '$Driver' driver this run installed: $($_.Exception.Message)" }
        }
    } else {
        Write-Host "  -Keep: $PrnA, $PrnD and $Stage left in place"
    }
}

Write-Host ''
$results | Format-Table -AutoSize | Out-String | Write-Host
$pass = ($results | Where-Object { $_.Expected -eq $_.Observed }).Count
Write-Host ("verify-print: {0} of {1} checks passed" -f $pass, $results.Count)
if ($refused) { Refuse $refused }
try { Stop-Transcript | Out-Null } catch { }
if ($failed) { exit 1 }
exit 0
