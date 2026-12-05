# witness-vm-console.ps1 - SD's master files page, the IDE and the debugger as SDSYS uses them, in a classic console, on a clone.
# RELEASE_1.1 424 (a USER account's debug from the page: E, a marked line, F7, the stop at the mark, the marks back) and 456 (the
# page's D on a program: its source, compiled code and catalogue entry go).  ELEVATED, with SDSYS signed in (the seat).
#
#   clone-witness.ps1 -Action RunStep -Id 201 -Step witness-vm-console -Sections dbg424,del456 -Budget '...'
#   (on the clone: witness-vm-console.ps1 -Only dbg424,del456, as tester, elevated and interactive)
#
# WHAT IT DOES.
#   setup   SDSYS (through the seat, piped) makes a USER account zcon<hhmmss> (bp-on), puts zdbg424 and zdel456 in its BP through
#           a SET.FILE pointer, compiles both there by RUN.IN, catalogues zdel456 there by RUN.IN, and takes SDSYS's copies away
#           (so the page's find has exactly one hit each).  The account's bp, bp.out and every file named zdel456* under it are
#           listed BEFORE.
#   console witness-vm-console-seat.ps1 runs AS SDSYS in SDSYS's signed-in session (a seat task: LogonType Interactive, RunLevel
#           Highest, as sdsys-seat.ps1's) and drives sd.exe in conhost: the page, K K (programs), F zdbg424, E, the mark at line 3,
#           F7 (stop at Line 3, not 1), BRK (lists .3), BRK 5, F9 (Line 5), F9 (the IDE back), F7 again (Line 3) and F9 (Line 5:
#           the debugger's mark came back to the IDE), Ctrl-Q; then F zdel456, D, Run.  Its report (every key, every window read)
#           is printed raw here.
#   after   the same listings AFTER; zdel456's source, object and catalogue file must be gone and zdbg424's source still there.
#   cleanup the pointer, SDSYS's copies, DELETE.ACCOUNT.
#
# Decisive: each named console step's "RESULT <step> OK" and the after-listing checks.  The report must carry SDSYS's identity,
# elevated and interactive (the seat's header), and its end marker; anything less is COULD NOT RUN (exit 2), not a pass.
#
# NOT SHIPPED.  assert-current exempts every witness- script stage.py and sd.iss do not name.
# START-HISTORY:
# 05 Dec 26  New (RELEASE_1.1 424, 456; design-console-424-20261205.md, Opus review 5 Dec).
# 05 Dec 26  -Only is [string[]], as witness-vm-ui's: clone-witness runs "-Only dbg424,del456" inside PowerShell, which passes an
#            array, and a [string] parameter joined it "dbg424 del456" (round N refused it as one unknown section).
# END-HISTORY

param([string[]]$Only = @())

$ErrorActionPreference = 'Stop'
$Gplbld = Split-Path -Parent $MyInvocation.MyCommand.Path
$known = @('dbg424', 'del456')
$secs = @(($Only -join ',') -split ',' | ForEach-Object { $_.Trim().ToLower() } | Where-Object { $_ -ne '' })
if ($secs.Count -eq 0) { Write-Host ('witness-vm-console: REFUSED - no -Only; sections: ' + ($known -join ', ')); exit 2 }
foreach ($s in $secs) { if ($known -notcontains $s) { Write-Host ('witness-vm-console: REFUSED - unknown section ' + $s + '; sections: ' + ($known -join ', ')); exit 2 } }
$me = [Security.Principal.WindowsIdentity]::GetCurrent()
if (-not (New-Object Security.Principal.WindowsPrincipal($me)).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host 'witness-vm-console: REFUSED - not elevated; the SDSYS seat needs an elevated caller.'; exit 2
}
$logDir = Join-Path $env:LOCALAPPDATA 'SD-verify'
if (-not (Test-Path -LiteralPath $logDir)) { $null = New-Item -ItemType Directory -Path $logDir -Force }
$log = Join-Path $logDir ('witness-vm-console-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.log')
try { Start-Transcript -Path $log -Force | Out-Null } catch { }
Write-Host "transcript: $log"
Write-Host ('witness-vm-console -Only ' + ($secs -join ',') + '  caller ' + $me.Name + '  ' + (Get-Date).ToString('s'))

$script:checks = @()
function Note($check, $expected, $got) {
    $pass = ("$expected" -eq "$got")
    $script:checks += [pscustomobject]@{ Check = $check; Expected = $expected; Observed = $got; Result = $(if ($pass) { 'PASS' } else { 'FAIL' }) }
    Write-Host ("  [{0}] {1}: expected {2}, got {3}" -f $(if ($pass) { 'PASS' } else { 'FAIL' }), $check, $expected, $got)
}
function Refuse($msg) { Write-Host ''; Write-Host "witness-vm-console: COULD NOT RUN - $msg"; throw 'REFUSED' }
function Show($label, $text) {
    Write-Host "   --- $label ---"
    foreach ($l in ($text -split "`r?`n")) { if ($l.Trim()) { Write-Host "   | $l" } }
}
function Count-Of($text, $literal) { return ([regex]::Matches($text, [regex]::Escape($literal))).Count }

& (Join-Path $Gplbld 'assert-current.ps1')
if ($LASTEXITCODE -ne 0) { Write-Host 'witness-vm-console: COULD NOT RUN - assert-current refuses.'; exit 2 }
. (Join-Path $Gplbld 'sdsys-seat.ps1')
. (Join-Path $Gplbld 'sdtestuser.ps1')
Assert-SdSeat -Label 'witness-vm-console'

function Strip($t) { return ($t -replace ([char]27 + '\[[0-9]*[A-Za-z]'), '') }
function Invoke-SDSys([string[]]$commands) { return (Strip (Invoke-SdSeatText -Commands $commands -TimeoutSec 240)) }
function Get-Listing($dir) {
    $all = @(Get-ChildItem -LiteralPath $dir -Recurse -File -Force -ErrorAction SilentlyContinue | Where-Object { $_.Name -like 'zd*' } |
             ForEach-Object { $_.FullName.Substring($dir.Length).TrimStart('\') })
    return ($all | Sort-Object)
}

$stamp = Get-Date -Format 'HHmmss'
$acct = 'zcon' + $stamp
$ptr = 'ZCONP' + $stamp
$sysBp = Join-Path $env:ProgramData 'SD\sdsys\bp'
$sysObj = Join-Path $env:ProgramData 'SD\sdsys\bp.out'
$dirAcct = Join-Path $env:ProgramData ('SD\user_accounts\' + $acct)
$sdExe = Join-Path $env:ProgramFiles 'SD\usr\bin\sd.exe'
$work = Join-Path $env:ProgramData 'SD-verify\sdsysseat'
$tag = [Guid]::NewGuid().ToString('N').Substring(0, 10)
$cfgF = Join-Path $work ('con-' + $tag + '.json')
$repF = Join-Path $work ('con-' + $tag + '.out')
$wrap = Join-Path $work ('con-' + $tag + '.ps1')
Write-Host "  account  : $acct (USER, bp-on)   pointer $ptr   dir $dirAcct"
Write-Host "  sd.exe   : $sdExe"
Write-Host "  report   : $repF"
$made = $false
$exitCode = 0
try {
    Write-Host ''; Write-Host '== setup'
    $pw = New-SdTestPassword
    $o = Invoke-SDSys @("CREATE.ACCOUNT USER $acct SSH bp-on", $pw, $pw)
    Show "CREATE.ACCOUNT USER $acct" (($o -split "`n" | ForEach-Object { if ($_ -ceq $pw) { '<password>' } else { $_ } }) -join "`n")
    $pw = $null
    $made = Test-Path -LiteralPath (Join-Path $env:ProgramData ('SD\sdsys\accounts\' + $acct))
    Note "$acct is in the register" $true $made
    if (-not $made) { Refuse "$acct was not made - the output above says why" }
    $zdbg = "x = 1`nx = x + 1`nx = x + 1`ncrt ""ZD3 "" : x`nx = x + 1`ncrt ""ZD5 "" : x`nend`n"
    [IO.File]::WriteAllText((Join-Path $sysBp 'zdbg424'), $zdbg)
    [IO.File]::WriteAllText((Join-Path $sysBp 'zdel456'), "crt ""ZDEL456 RAN "" : @who`n")
    $o1 = Invoke-SDSys @("SET.FILE $acct bp $ptr", "COPY FROM BP TO $ptr zdbg424", "COPY FROM BP TO $ptr zdel456",
                         "RUN.IN $acct BASIC BP zdbg424", "RUN.IN $acct BASIC BP zdel456", "RUN.IN $acct CATALOG BP zdel456")
    Show 'SET.FILE, COPY x2, RUN.IN BASIC x2, RUN.IN CATALOG' $o1
    Note 'both programs copied ("1 record(s) copied." x2)' 2 (Count-Of $o1 '1 record(s) copied.')
    Note 'both compiled in the account by RUN.IN' 2 (Count-Of $o1 'Compiled 1 program(s) with no errors')
    # CATALOG with no mode word catalogues PRIVATELY (catalog:24); message 3031 "%1 added to private catalog", the call name lower case
    Note 'zdel456 added to the account''s private catalog by RUN.IN (3031)' 1 (Count-Of $o1 'zdel456 added to private catalog')
    foreach ($d in @($sysBp, $sysObj)) { foreach ($p in @('zdbg424', 'zdel456')) {
        @(Get-ChildItem -LiteralPath $d -File -ErrorAction SilentlyContinue | Where-Object { $_.Name -ieq $p }) | ForEach-Object { Remove-Item -LiteralPath $_.FullName -Force } } }
    # The page refuses an id with a character it does not handle (tool_entries check.word: a-z 0-9 . _ -): the names must be lower case
    $srcD = @(Get-ChildItem -LiteralPath (Join-Path $dirAcct 'bp') -File -Force -ErrorAction SilentlyContinue | Where-Object { $_.Name -ceq 'zdbg424' }).Count
    $srcX = @(Get-ChildItem -LiteralPath (Join-Path $dirAcct 'bp') -File -Force -ErrorAction SilentlyContinue | Where-Object { $_.Name -ceq 'zdel456' }).Count
    $objX = @(Get-ChildItem -LiteralPath (Join-Path $dirAcct 'bp.out') -File -Force -ErrorAction SilentlyContinue | Where-Object { $_.Name -ceq 'zdel456' }).Count
    Note "zdbg424 and zdel456 are in $acct's bp, lower case; zdel456's object in bp.out" 3 ($srcD + $srcX + $objX)
    if ($srcD + $srcX + $objX -ne 3) { Refuse 'the fixtures are not as the page needs them (above)' }
    $before = Get-Listing $dirAcct
    Show "BEFORE: files named zd* under $dirAcct" ($before -join "`n")
    $catBefore = @($before | Where-Object { $_ -match 'zdel456' -and $_ -notmatch '^bp(\.out)?\\' })
    Write-Host ('   zdel456 outside bp and bp.out before (its private catalog entry): ' + $(if ($catBefore.Count) { $catBefore -join ', ' } else { '(none)' }))
    # without this the after-check "no zdel456 file left" would pass on an entry that never existed (Opus review 5 Dec)
    Note 'zdel456''s private catalog entry is in the account before D' 1 $catBefore.Count

    Write-Host ''; Write-Host '== console (as SDSYS, in its own session)'
    $sess = Get-SeatSession -Account 'SDSYS'
    if (-not $sess.Ok) { Refuse ('the SDSYS seat: ' + $sess.Why) }
    Write-Host ('   SDSYS session: ' + $sess.Line)
    Initialize-SeatWorkDir -Dir $work -Account 'SDSYS'
    $cfg = [ordered]@{ SdExe = $sdExe; Report = $repF; Sections = ($secs -join ','); Account = $acct; Mark = 3; Mark2 = 5; AllowFont = $true }
    [IO.File]::WriteAllText($cfgF, ($cfg | ConvertTo-Json), (New-Object Text.UTF8Encoding($false)))
    $seatPs1 = Join-Path $Gplbld 'witness-vm-console-seat.ps1'
    foreach ($p in @($seatPs1, $cfgF)) { if ($p -match "'") { Refuse "a path holds a quote: $p" } }
    [IO.File]::WriteAllText($wrap, ("& '" + $seatPs1 + "' -Config '" + $cfgF + "'`r`nexit `$LASTEXITCODE`r`n"), [Text.Encoding]::ASCII)
    Show 'config' (Get-Content -LiteralPath $cfgF -Raw)
    Show 'seat script' (Get-Content -LiteralPath $wrap -Raw)
    Write-Host '   the seat task runs the console (up to 20 minutes) ...'
    $run = Invoke-SeatTask -Ps1 $wrap -OutFile $repF -Seconds 1200 -Account 'SDSYS'
    Write-Host ('   seat task: ' + $run.Detail + $(if ($run.Why) { '; ' + $run.Why } else { '' }))
    $rep = $(if (Test-Path -LiteralPath $repF) { Get-Content -LiteralPath $repF -Raw } elseif (Test-Path -LiteralPath ($repF + '.part')) { Get-Content -LiteralPath ($repF + '.part') -Raw } else { '' })
    Write-Host '   --- the console report, raw ---'
    foreach ($l in ($rep -split "`r?`n")) { Write-Host ('   ' + $l) }
    if ($rep -notmatch '(?m)^SEAT identity=\S+\\SDSYS admin=True interactive=True') { Refuse 'the report does not say it ran as SDSYS, elevated and interactive (its SEAT line above)' }
    if ($rep -notmatch '(?m)^ENDOFCONSOLE\s*$') { Refuse 'the report has no end marker - the console run was cut off' }

    $want = @('signon', 'who', 'window', 'page', 'kind-dict', 'kind-programs')
    if ($secs -contains 'dbg424') { $want += @('find-box', 'find', 'ide', 'mark', 'debug', 'brk-set', 'run-to-mark2', 'run-to-end', 'ide-back', 'debug-again', 'marks-back', 'run-to-end-2', 'ide-back-2', 'ide-leave', 'page-back') }
    if ($secs -contains 'del456') { $want += @('find-box-456', 'find-456', 'delete-box', 'delete') }
    $want += 'page-leave'
    foreach ($st in $want) { Note ("console step " + $st) 'OK' $(if ($rep -match ('(?m)^RESULT ' + [regex]::Escape($st) + ' OK')) { 'OK' } elseif ($rep -match ('(?m)^RESULT ' + [regex]::Escape($st) + ' (FAIL[^\r\n]*)')) { $Matches[1] } else { 'not run' }) }
    if ($secs -contains 'dbg424') {
        Write-Host ('   (corroborating, not decisive) BRK at the first stop listed the IDE''s mark: ' + $(if ($rep -match '(?m)^RESULT brk-list OK') { 'yes' } else { 'no' }))
    }

    if ($secs -contains 'del456') {
        Write-Host ''; Write-Host '== after (456)'
        $after = Get-Listing $dirAcct
        Show "AFTER: files named zd* under $dirAcct" ($after -join "`n")
        Note 'zdel456''s source is gone from bp' 0 @($after | Where-Object { $_ -match '^bp\\zdel456$' }).Count
        Note 'zdel456''s compiled program is gone from bp.out' 0 @($after | Where-Object { $_ -match '^bp\.out\\zdel456$' }).Count
        Note 'no file named zdel456* is left anywhere in the account (its catalog entry)' 0 @($after | Where-Object { $_ -match 'zdel456' }).Count
        Note 'control: zdbg424''s source is still in bp (D deleted one program)' 1 @($after | Where-Object { $_ -match '^bp\\zdbg424$' }).Count
        $box = [regex]::Match($rep, '(?s)STEP delete-box .*?(?=\nSTEP |\z)').Value
        Show 'the delete box as the page drew it (what it said would go)' (($box -split "`n" | Where-Object { $_ -match '(?i)catalog|compiled|Deletes|delete' }) -join "`n")
        Note 'the page said what it deleted ("deleted zdel456 from ... and its compiled program")' 1 ([regex]::Matches($rep, 'deleted zdel456 from [^\r\n]*and its compiled program')).Count
    }
}
catch {
    if ("$_" -ne 'REFUSED') { Write-Host "witness-vm-console: THREW - $_"; Write-Host $_.ScriptStackTrace }
    $exitCode = 2
}
finally {
    Write-Host ''
    Write-Host '== removing what this run made'
    try { Show 'pointer' (Invoke-SDSys @("DELETE VOC $ptr")) } catch { Write-Host "   DELETE VOC threw: $_" }
    foreach ($d in @($sysBp, $sysObj)) { foreach ($p in @('zdbg424', 'zdel456')) {
        @(Get-ChildItem -LiteralPath $d -File -ErrorAction SilentlyContinue | Where-Object { $_.Name -ieq $p }) | ForEach-Object { Remove-Item -LiteralPath $_.FullName -Force -ErrorAction SilentlyContinue } } }
    foreach ($f in @($cfgF, $wrap)) { Remove-Item -LiteralPath $f -Force -ErrorAction SilentlyContinue }
    if ($made -or (Test-Path -LiteralPath (Join-Path $env:ProgramData ('SD\sdsys\accounts\' + $acct)))) {
        try { Show "DELETE.ACCOUNT $acct" (Invoke-SDSys @("DELETE.ACCOUNT $acct", 'Y')) } catch { Write-Host "   DELETE.ACCOUNT threw: $_" }
        Write-Host ('   ' + $acct + ': register ' + $(if (Test-Path -LiteralPath (Join-Path $env:ProgramData ('SD\sdsys\accounts\' + $acct))) { 'STILL THERE' } else { 'gone' }) +
                    '   windows user ' + $(if (Get-LocalUser -Name $acct -ErrorAction SilentlyContinue) { 'STILL THERE' } else { 'gone' }))
    }
}

Write-Host ''
$script:checks | Format-Table -AutoSize | Out-String -Width 220 | Write-Host
$failed = @($script:checks | Where-Object { $_.Result -eq 'FAIL' })
try { Stop-Transcript | Out-Null } catch { }
if ($exitCode -ne 0) { Write-Host 'witness-vm-console: COULD NOT RUN (above).'; exit $exitCode }
if ($failed.Count -gt 0) { Write-Host "witness-vm-console: FAILED - $($failed.Count) check(s)."; exit 1 }
if ($script:checks.Count -lt 10) { Write-Host "witness-vm-console: VOID - only $($script:checks.Count) checks were made."; exit 2 }
Write-Host ('witness-vm-console: PASSED - ' + ($secs -join ', '))
exit 0
