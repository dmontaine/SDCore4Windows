# verify-accountmigration.ps1 - sdimport (github dmontaine/AccountMigration) on SD Core for Windows, run AS SDSYS
#
#   VerifyInstall2.ps1 -Run <token> -Only verify-accountmigration      ELEVATED, SDSYS signed in; the only supported way
#
# Exit 0 every decisive check passed, 1 a check failed, 2 refused/VOID.
#
# 02 Dec 26 - New, for the Linux agent's mail 2026-12-02T1150 (the owner asked Linux the same day that sdexport and sdimport
#   run on either operating system).  They are NOT part of SD.  Owner, in chat 2 Dec: "this script is only supposed to be run
#   as sdsys" - so this follows the repository's README step 3 as the administrator does it, through the SDSYS seat:
#
#   3.1 SDSYS makes the account;  3.2 the dump is put in its directory, sdimport in SDSYS's bp (as a Windows git clone
#   checks it out, CRLF);  3.3 BASIC BP SDIMPORT in SDSYS;  3.4 RUN BP SDIMPORT <account> <dump> CHECK, then <dump> ALL, from SDSYS.
#
#   03 Dec 26 - RELEASE_1.1 426 (spec B5): THE README'S ROUTE SINCE AccountMigration 94918f5.  sdimport runs in SDSYS, names the
#   account, and never LOGTOs; its report is written in SDSYS's directory (sdimport-report-<ACCOUNT>-<stamp>.txt); on SD Core for
#   Windows 2.0-1 it gives what it wrote to the account through !acct_owner (e8e4fb5), and the report says so - T8 of the spec,
#   checked here as the report's "was given to the account" line and the Windows owner of an imported program.  The paragraphs
#   below about the LOGTO route are history: the first version (am1203-am1207) ran sdimport inside the account.  The listing
#   (zzamlst) still runs after a LOGTO into the account, to see what arrived as its users see it.
#
#   A first version ran as the account's own user (-Run am1203): sdexport and sdimport compiled from the CRLF clone, sdexport
#   ran, and a dictionary write without dict.edit aborted a probe.  This one measures the README's route.  Where step 3.3 is
#   refused (a LOGTO'd session does not load the account's bp.edit, verify-apiadmin.ps1 step 4), that is reported, and
#   sdimport is compiled as SDSYS and its object handed to the account (verify-apiadmin's route), so step 3.4 is still
#   measured.
#
#   TWO DUMPS, written here as sdexport writes them: zzfo.json with LF line ends (from Linux) and zzwo.json with CRLF (from
#   QM on Windows), the same records under different file names.  They hold ids Windows cannot hold (a|b, NUL, CON,
#   nul.txt, trail., "trail "), a mapped id (q?x), ids differing only in case in a hashed AND a directory file, a byte-200
#   id, a field ending in CR, an I-type and an A-type dictionary item, a sentence and a menu.  What became of each is read
#   back through SD and from the disk and printed.  Decisive: nothing lost without being named in sdimport's report.
#
# NOT SHIPPED.  assert-current exempts every verify- script stage.py and sd.iss do not name.

param(
    [string]$Prefix = '',
    [string]$SourceDir = (Join-Path $env:USERPROFILE 'SDCoreProject\AccountMigration')
)

$ErrorActionPreference = 'Stop'
$Gplbld = Split-Path -Parent $MyInvocation.MyCommand.Path

if ($Prefix -eq '' -or $Prefix -notmatch '^[a-z][a-z0-9_]*$') {
    Write-Host "verify-accountmigration: refusing - no usable -Prefix ('$Prefix'). Run it as:"
    Write-Host '    VerifyInstall2.ps1 -Run <token nobody has used> -Only verify-accountmigration     (ELEVATED PowerShell)'
    exit 2
}
$id = [Security.Principal.WindowsIdentity]::GetCurrent()
if (-not (New-Object Security.Principal.WindowsPrincipal($id)).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host 'verify-accountmigration: refusing - not elevated; the SDSYS seat needs an elevated caller.'
    exit 2
}
$srcImp = Join-Path $SourceDir 'sdimport'
if (-not (Test-Path -LiteralPath $srcImp)) { Write-Host "verify-accountmigration: refusing - no $srcImp (clone github.com/dmontaine/AccountMigration there)."; exit 2 }

$logDir = Join-Path $env:LOCALAPPDATA 'SD-verify'
if (-not (Test-Path -LiteralPath $logDir)) { $null = New-Item -ItemType Directory -Path $logDir -Force }
$log = Join-Path $logDir ('verify-accountmigration-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.log')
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
function Refuse($msg) { Write-Host ''; Write-Host "verify-accountmigration: COULD NOT RUN - $msg"; throw 'REFUSED' }
function Step($n, $m) { Write-Host ''; Write-Host "== [$n] $m" }
function Show($label, $text) {
    Write-Host "   --- $label ---"
    foreach ($l in ($text -split "`r?`n")) { if ($l.Trim()) { Write-Host "   | $l" } }
}
function Count-Bytes($path) {
    # \\?\ so a file the SD server names NUL, CON or "trail." is read as the file, not the device or a trimmed name (am1206 threw).
    $p = $path
    if ($p -match '^[A-Za-z]:\\') { $p = '\\?\' + $p }
    try { $b = [IO.File]::ReadAllBytes($p) } catch { return "unreadable: $($_.Exception.InnerException.Message)$($_.Exception.Message)" }
    return "{0} bytes CR={1} LF={2}" -f $b.Length, @($b | Where-Object { $_ -eq 13 }).Count, @($b | Where-Object { $_ -eq 10 }).Count
}
function Hex($s) { -join ([Text.Encoding]::GetEncoding(28591).GetBytes($s) | ForEach-Object { '{0:X2}' -f $_ }) }

& (Join-Path $Gplbld 'assert-current.ps1')
if ($LASTEXITCODE -ne 0) { Write-Host 'verify-accountmigration: COULD NOT RUN - assert-current refuses.'; exit 2 }

. (Join-Path $Gplbld 'sdsys-seat.ps1')
Assert-SdSeat -Label 'verify-accountmigration'
Assert-SdSeat -Label 'verify-accountmigration' -Internal

function Invoke-SDSys([string[]]$commands) { return (Invoke-SdSeatText -Commands $commands -TimeoutSec 180) }
function Invoke-SDIn([string[]]$commands) {
    $t = Invoke-SdSeatText -Commands (@("LOGTO $Prefix") + $commands) -TimeoutSec 300 -Internal
    return ($t -replace ([char]27 + '\[[0-9]*[A-Za-z]'), '')
}

$head = ''
try { $head = (& git -C $SourceDir log --oneline -1 2>$null) } catch { $head = '(not a git clone)' }
$acct   = Join-Path $env:ProgramData ('SD\user_accounts\' + $Prefix)
$sysBp  = Join-Path $env:ProgramData 'SD\sdsys\bp'
$sysObj = Join-Path $env:ProgramData 'SD\sdsys\bp.out'
Write-Host 'verify-accountmigration (as SDSYS, README step 3)'
Write-Host "  account  : $Prefix   at $acct"
Write-Host "  source   : $SourceDir   at $head"
Write-Host ("  sdimport : {0}" -f (Count-Bytes $srcImp))

$made = $false
$exitCode = 0
try {
    Step '3.1' "SDSYS makes the account $Prefix"
    Add-Type -AssemblyName System.Web
    $winPw = [System.Web.Security.Membership]::GeneratePassword(24, 6) + 'aA1!'   # four classes: verify-apiadmin.ps1 says why
    $out = Invoke-SDSys @("CREATE.ACCOUNT USER $Prefix NONE", $winPw, $winPw)
    $made = Test-Path -LiteralPath (Join-Path $env:ProgramData ('SD\sdsys\accounts\' + $Prefix.ToUpper()))
    if (-not $made) { Show 'CREATE.ACCOUNT' $out; Refuse 'CREATE.ACCOUNT did not register the account.' }
    Note 'account registered' $true $made
    if (-not (Test-Path -LiteralPath (Join-Path $acct 'bp'))) { Refuse "no bp directory at $acct\bp" }

    Step '3.2' 'The dump into the account directory, sdimport into SDSYS''s bp'
    Copy-Item -LiteralPath $srcImp -Destination (Join-Path $sysBp 'sdimport') -Force
    $t0 = Get-Date
    $U = '\' + 'u00'   # sdexport's byte escape, built here so this file stays ASCII: $U + 'fd' is the six characters of a \u00XX
    $recs = @(
     @('{"id":"a|b","rec":["pipe"]}', 'a|b', 'pipe'),
     @('{"id":"NUL","rec":["device nul"]}', 'NUL', 'device nul'),
     @('{"id":"CON","rec":["device con"]}', 'CON', 'device con'),
     @('{"id":"nul.txt","rec":["nul dot txt"]}', 'nul.txt', 'nul dot txt'),
     @('{"id":"trail.","rec":["trailing dot"]}', 'trail.', 'trailing dot'),
     @('{"id":"trail ","rec":["trailing space"]}', 'trail ', 'trailing space'),
     @('{"id":"q?x","rec":["mapped"]}', 'q?x', 'mapped'),
     @('{"id":"Mixed","rec":["m lower"]}', 'Mixed', 'm lower'),
     @('{"id":"MIXED","rec":["m upper"]}', 'MIXED', 'm upper'),
     @(('{"id":"crf","rec":["field ends cr\u000d","v1' + $U + 'fdv2"]}'), 'crf', ("field ends cr" + [char]13 + [char]0xFE + "v1" + [char]0xFD + "v2")),
     @(('{"id":"hi' + $U + 'c8","rec":["byte 200 id"]}'),("hi" + [char]0xC8), 'byte 200 id'))
    # Every dump line is printable ASCII, as sdexport writes it (a byte outside it is \u00XX); am1204 had a raw byte and
    # sdimport refused the whole dump at line 18, rightly.
    foreach ($r in $recs) { if ($r[0] -match '[^\x20-\x7E]') { Refuse "dump line is not printable ASCII: $($r[0])" } }
    function New-Dump($h, $d, $eol) {
        $l = @('{"sdexport":1,"account":"OLDACCT","path":"/old/acct","date":"02 DEC 2026"}',
               ('{"file":"' + $h + '","part":"dict","kind":"dh"}'), '{"id":"ZZA","rec":["A","1"]}', '{"id":"ZZI","rec":["I","@ID","","Id","10L","S"]}',
               ('{"file":"' + $h + '","part":"data","kind":"dh"}'), '{"id":"Key1","rec":["lower"]}', '{"id":"KEY1","rec":["upper"]}',
               ('{"file":"' + $d + '","part":"data","kind":"dir"}'))
        $l += @($recs | ForEach-Object { $_[0] })
        # Every element parenthesised: in @(a + b, c) the comma binds before +, and am1205's line 20 held four objects.
        $l += @(('{"voc":"' + $h + 'SENT","rec":["S","WHO"]}'), ('{"voc":"' + $h + 'MENU","rec":["M","x"]}'),
                '{"skip":"$HOLD","why":"a system file"}', ('{"end":"sdexport","files":2,"records":' + (4 + $recs.Count) + ',"voc":2,"skipped":1}'))
        # The dump is checked before sdimport sees it: one JSON object per line, printable ASCII, and the line count the
        # layout above implies. A dump of the verifier's own making that sdexport could not have written is refused here.
        $want = 12 + $recs.Count
        if ($l.Count -ne $want) { Refuse "the dump for $h has $($l.Count) lines, not $want" }
        foreach ($x in $l) {
            if ($x -match '[^\x20-\x7E]') { Refuse "dump line is not printable ASCII: $x" }
            if ($x -notmatch '^\{[^{}]*(\[[^\[\]]*\])?[^{}]*\}$') { Refuse "dump line is not one object: $x" }
            try { $null = ConvertFrom-Json -InputObject $x -ErrorAction Stop } catch { Refuse "dump line is not JSON: $x" }
        }
        return (($l -join $eol) + $eol)
    }
    [IO.File]::WriteAllText((Join-Path $acct 'zzfo.json'), (New-Dump 'ZZFH' 'ZZFD' "`n"))
    [IO.File]::WriteAllText((Join-Path $acct 'zzwo.json'), (New-Dump 'ZZWH' 'ZZWD' "`r`n"))
    foreach ($n in @('zzfo.json', 'zzwo.json')) { Write-Host ("   {0,-12} {1}" -f $n, (Count-Bytes (Join-Path $acct $n))) }
    Write-Host ("   {0,-12} {1}" -f 'SDSYS bp\sdimport', (Count-Bytes (Join-Path $sysBp 'sdimport')))

    Step '3.3' 'BASIC BP SDIMPORT in SDSYS (README 3.2)'
    $o33 = Invoke-SDSys @('BASIC BP SDIMPORT')
    Show 'basic bp sdimport' $o33
    $compiled = ($o33 -match 'Compiled 1 program\(s\) with no errors') -and ($o33 -notmatch 'with errors in')
    Note 'sdimport compiles in SDSYS (from the CRLF clone)' $true $compiled
    if (-not $compiled) { Refuse 'sdimport did not compile in SDSYS - the output above says why.' }

    # The lister: compiled AS SDSYS and its object handed to the account (verify-apiadmin's route), to list what arrived there.
    $lst = @'
* zzamlst: list a file's records in hex
      words = trim(@sentence)
      n = dcount(words, ' ')
      fn = field(words, ' ', n)
      isd = 0
      if upcase(field(words, ' ', n - 1)) = 'DICT' then isd = 1
      tag = fn
      if isd then
         tag = 'dict.' : fn
         open 'dict', fn to f else
            crt 'LSTFAIL ' : tag : ' status ' : status()
            stop
         end
      end else
         if fn = 'voc' then
            f = @voc
         end else
            open fn to f else
               crt 'LSTFAIL ' : tag : ' status ' : status()
               stop
            end
         end
      end
      select f
      loop
         readnext id else exit
         if fn = 'voc' and downcase(id[1, 2]) # 'zz' then continue
         read r from f, id then
            crt 'R ' : tag : ' ' : oconv(id, 'MX0C') : ' ' : oconv(r, 'MX0C')
         end else
            crt 'RFAIL ' : tag : ' ' : oconv(id, 'MX0C') : ' status ' : status()
         end
      repeat
      crt 'LSTEND ' : tag
   end
'@
    $progs = @('zzamlst')
    [IO.File]::WriteAllBytes((Join-Path $sysBp 'zzamlst'), [Text.Encoding]::ASCII.GetBytes((($lst -split "`r?`n") -join "`n") + "`n"))
    $acctObj = Join-Path $acct 'bp.out'
    if (-not (Test-Path -LiteralPath $acctObj)) {
        $mk = Invoke-SDIn @('CREATE.FILE DATA bp.out DIRECTORY')
        if (-not (Test-Path -LiteralPath $acctObj)) { Show 'CREATE.FILE bp.out' $mk; Refuse 'no bp.out in the account.' }
    }
    try {
        $oc = Invoke-SDSys @($progs | ForEach-Object { "BASIC bp $_" })
        Show ('compiled as SDSYS: ' + ($progs -join ', ')) $oc
        foreach ($p in $progs) {
            $o = @(Get-ChildItem -LiteralPath $sysObj -File | Where-Object { $_.Name -ieq $p })
            if ($o.Count -ne 1) { Refuse "SDSYS's BASIC left no object for $p" }
            Copy-Item -LiteralPath $o[0].FullName -Destination (Join-Path $acctObj $p) -Force
        }
    } finally {
        foreach ($p in $progs) { foreach ($d in @($sysBp, $sysObj)) {
            @(Get-ChildItem -LiteralPath $d -File -ErrorAction SilentlyContinue | Where-Object { $_.Name -ieq $p }) |
                ForEach-Object { Remove-Item -LiteralPath $_.FullName -Force -ErrorAction SilentlyContinue } } }
    }
    $okN = ([regex]::Matches($oc, 'Compiled 1 program\(s\) with no errors')).Count
    Note 'the lister compiled as SDSYS without errors' $progs.Count $okN
    if ($okN -ne $progs.Count) { Refuse 'a program did not compile as SDSYS - the output above says why.' }

    Step '3.4' 'From SDSYS: RUN BP SDIMPORT <account> <dump> CHECK, then ALL, for both dumps; then LOGTO and list what arrived'
    $sysDir = Join-Path $env:ProgramData 'SD\sdsys'
    $fo = Join-Path $acct 'zzfo.json'; $wo = Join-Path $acct 'zzwo.json'
    # CHECK ALL, not CHECK: in a script the files or ALL are always given (README; sdimport:57) - am1208's bare CHECK asked, and the
    # next three commands were read as file names, so nothing was imported.
    $o34i = Invoke-SDSys @("RUN BP SDIMPORT $Prefix $fo CHECK ALL", "RUN BP SDIMPORT $Prefix $fo ALL",
                          "RUN BP SDIMPORT $Prefix $wo CHECK ALL", "RUN BP SDIMPORT $Prefix $wo ALL")
    Note 'sdimport asked nothing (no "Enter file(s) to be imported" in a script)' 0 (([regex]::Matches($o34i, 'Enter file\(s\) to be imported')).Count)
    Show 'the imports, from SDSYS' $o34i
    $o34l = Invoke-SDIn @('run bp zzamlst zzfh', 'run bp zzamlst dict zzfh', 'run bp zzamlst zzfd', 'run bp zzamlst zzfh.dic.invalid',
                          'run bp zzamlst zzwh', 'run bp zzamlst dict zzwh', 'run bp zzamlst zzwd', 'run bp zzamlst zzwh.dic.invalid',
                          'run bp zzamlst voc.invalid', 'run bp zzamlst voc')
    Show 'LOGTO + the listings' $o34l
    $o34 = $o34i + "`n" + $o34l
    if ($o34l -notmatch 'LSTEND voc') { Refuse 'the session never reached its last listing - nothing decisive was measured, and that is NOT a pass.' }
    Note 'sdimport ran in SDSYS and was not refused there (no "refuses", no usage line)' $true ($o34i -notmatch '(?i)sdimport (refuses|runs only)|usage:')
    Note 'the LF dump (Linux) was read to its end' $true ($o34 -notmatch "zzfo\.json, line")
    Note 'the CRLF dump (QM on Windows) was read to its end' $true ($o34 -notmatch "zzwo\.json, line")

    $got = @{}
    foreach ($m in [regex]::Matches($o34l, '(?m)^R (\S+) (\S*) (\S*)\s*$')) { $got[$m.Groups[1].Value + ' ' + $m.Groups[2].Value] = $m.Groups[3].Value }

    # The reports are SDSYS's now (README 3.4), named for the account and the time; check writes none.
    $reps = @(Get-ChildItem -LiteralPath $sysDir -File -Filter ('sdimport-report-' + $Prefix + '-*') -ErrorAction SilentlyContinue |
              Where-Object { $_.LastWriteTime -ge $t0 } | Sort-Object Name)
    Note 'reports written in SDSYS''s directory, one per import (check writes none)' 2 $reps.Count
    # T8 (spec B5 / B4): Windows' route gives what SDSYS wrote to the account through !acct_owner, and says so in the report.
    $given = @($reps | Where-Object { (Get-Content -LiteralPath $_.FullName -Raw) -match ('What SDSYS made in ' + [regex]::Escape($Prefix) + ' was given to the account \(\d+ entries changed\)') }).Count
    Note "T8 each report says what SDSYS made in $Prefix was given to the account (!acct_owner)" 2 $given
    $owned = @(Get-ChildItem -LiteralPath (Join-Path $acct 'zzfd') -File -Force -ErrorAction SilentlyContinue | Select-Object -First 1)
    if ($owned.Count -eq 1) {
        Note "T8 an imported record's Windows owner is $Prefix's user" ($env:COMPUTERNAME + '\' + $Prefix).ToLower() ((Get-Acl -LiteralPath $owned[0].FullName).Owner).ToLower()
    } else { Note 'T8 an imported record exists to read the owner of' $true $false }
    $repTxt = ''
    foreach ($rp in $reps) {
        Write-Host "   --- $($rp.Name): $(Count-Bytes $rp.FullName) ---"
        $t = [IO.File]::ReadAllText($rp.FullName); $repTxt += $t
        foreach ($l in ($t -split "`r?`n")) { Write-Host "   # $l" }
    }

    Step 'R' 'What became of each record, and whether a lost one was named'
    $silent = @()
    foreach ($pfx in @('zzf', 'zzw')) {
        $h = $pfx + 'h'; $d = $pfx + 'd'
        # A dump refused whole is named whole ("Nothing was changed", and the report says why); its records are not
        # counted as lost silently. The "read to its end" check above already fails decisively for it.
        if ($o34 -match ($pfx + 'o\.json, line')) {
            Write-Host "   $($pfx)o.json was refused whole: its records are named by the refusal, none counted below"
            continue
        }
        $ddir = Join-Path $acct $d
        Write-Host "   --- on disk, $ddir ---"
        if (Test-Path -LiteralPath $ddir) {
            # The name as UTF-16 code points too: the transcript drops characters a console cannot show (am1206 printed 'ab' for a|b).
            foreach ($f in (Get-ChildItem -LiteralPath $ddir -Force)) {
                $cp = ($f.Name.ToCharArray() | ForEach-Object { 'U+{0:X4}' -f [int]$_ }) -join ' '
                Write-Host ("   disk '{0}'  [{1}]  {2}" -f $f.Name, $cp, (Count-Bytes $f.FullName))
            }
        } else { Write-Host '   (not made)' }
        foreach ($r in $recs) {
            $rid = $r[1]
            $shown = -join ($rid.ToCharArray() | ForEach-Object { if ([int]$_ -lt 32 -or [int]$_ -gt 126) { '<{0:x2}>' -f [int]$_ } else { $_ } })
            $own = ($got[$d + ' ' + (Hex $rid)] -eq (Hex $r[2]))
            $named = $repTxt.Contains($d + ': ' + $shown)
            if (-not $own -and -not $named) { $silent += "$d '$rid'" }
            Write-Host ("   {0} {1,-10} own data back: {2,-5}  named in a report: {3}  listed as: {4}" -f $d, ("'" + $rid + "'"), $own, $named, $got[$d + ' ' + (Hex $rid)])
        }
        foreach ($pr in @(@('Key1', 'lower'), @('KEY1', 'upper'))) {
            $own = ($got[$h + ' ' + (Hex $pr[0])] -eq (Hex $pr[1]))
            $named = $repTxt.Contains($h + ': ' + $pr[0])
            if (-not $own -and -not $named) { $silent += "$h '$($pr[0])'" }
            Write-Host ("   {0} {1,-10} own data back: {2,-5}  named in a report: {3}" -f $h, ("'" + $pr[0] + "'"), $own, $named)
        }
        $ziAdded = $got.ContainsKey('dict.' + $h + ' ' + (Hex 'ZZI')); $ziNamed = $repTxt.Contains('dict ' + $h + ': ZZI')
        if (-not $ziAdded -and -not $ziNamed) { $silent += "dict $h ZZI" }
        Write-Host ("   dict {0} ZZI (I-type): added {1}, named {2}" -f $h, $ziAdded, $ziNamed)
        Note "ZZA (A-type) set aside in $h.dic.invalid" $true ($got.ContainsKey($h + '.dic.invalid ' + (Hex 'ZZA')))
        $sv = $h + 'sent'
        $vAdded = $got.ContainsKey('voc ' + (Hex $sv)); $vNamed = ($repTxt -match ('(?m)^\s+' + $sv + ' \(status'))
        if (-not $vAdded -and -not $vNamed) { $silent += "voc $sv" }
        Write-Host ("   voc {0}: added {1}, named {2}" -f $sv, $vAdded, $vNamed)
        Note ("menu " + $h.ToUpper() + "MENU set aside in voc.invalid") $true ($got.ContainsKey('voc.invalid ' + (Hex ($h.ToUpper() + 'MENU'))))
    }
    foreach ($s in $silent) { Write-Host "   LOST WITHOUT A WORD: $s" }
    Note 'records lost without being named in the report' 0 $silent.Count
}
catch {
    if ("$_" -ne 'REFUSED') { Write-Host "verify-accountmigration: THREW - $_"; Write-Host $_.ScriptStackTrace }
    $exitCode = 2
}
finally {
    # 3 Dec 26: what this run put in SDSYS - sdimport, its object, and this run's reports (they name the throwaway account)
    foreach ($d in @($sysBp, $sysObj)) {
        @(Get-ChildItem -LiteralPath $d -File -ErrorAction SilentlyContinue | Where-Object { $_.Name -ieq 'sdimport' }) |
            ForEach-Object { Remove-Item -LiteralPath $_.FullName -Force -ErrorAction SilentlyContinue }
    }
    @(Get-ChildItem -LiteralPath (Join-Path $env:ProgramData 'SD\sdsys') -File -Filter ('sdimport-report-' + $Prefix + '-*') -ErrorAction SilentlyContinue) |
        ForEach-Object { Write-Host "   removing $($_.Name)"; Remove-Item -LiteralPath $_.FullName -Force -ErrorAction SilentlyContinue }
    if ($made) {
        Write-Host ''
        Write-Host "== removing the throwaway account $Prefix"
        # 5 Dec 26: one Y - delacc asks one question; a second reached TCL as "Y is not in your VOC".
        try { Show 'DELETE.ACCOUNT' (Invoke-SDSys @("DELETE.ACCOUNT $Prefix", 'Y')) } catch { Write-Host "   DELETE.ACCOUNT threw: $_" }
        $stillReg = Test-Path -LiteralPath (Join-Path $env:ProgramData ('SD\sdsys\accounts\' + $Prefix.ToUpper()))
        $stillWin = [bool](Get-LocalUser -Name $Prefix -ErrorAction SilentlyContinue)
        Write-Host ("   register: {0}   windows user: {1}" -f $(if ($stillReg) { 'STILL THERE' } else { 'gone' }), $(if ($stillWin) { 'STILL THERE' } else { 'gone' }))
    }
}

Write-Host ''
$script:checks | Format-Table -AutoSize | Out-String | Write-Host
$failed = @($script:checks | Where-Object { $_.Decisive -eq 'yes' -and $_.Result -eq 'FAIL' })
try { Stop-Transcript | Out-Null } catch { }
if ($failed.Count -gt 0) { Write-Host "verify-accountmigration: FAILED - $($failed.Count) decisive check(s)."; exit 1 }
if ($exitCode -ne 0) { exit $exitCode }
Write-Host 'verify-accountmigration: PASSED - sdimport ran from SDSYS by the README, both dumps were read, nothing was lost unnamed, and what it made was given to the account.'
exit 0
