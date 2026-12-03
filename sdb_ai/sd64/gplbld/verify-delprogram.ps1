# verify-delprogram.ps1 - deleting a program takes its compiled code and catalog entries; a global one is the administrator's
# (RELEASE_1.1 456), and an account's own files cannot be deleted under another VOC name (RELEASE_1.1 457), SD Core for Windows
#
#   VerifyInstall2.ps1 -Run <token> -Only verify-delprogram      ELEVATED (the SDSYS seat needs it); the only supported way
#
# Exit 0 every decisive check passed, 1 a check failed, 2 refused/VOID.
#
# 03 Dec 26 - New.  The owner, 3 Dec 2026: "deleting a program should always delete the catalog entry and compiled code", "and the voc
#   entry if there is one"; global: "the admin must remove the program which also deletes it's catalog entry, users can not remove a
#   globally cataloged program"; "The files essential to an accounts operation (BP included) should can not be deleted unless the whole
#   account is deleted".  The ordinary-user half of 456 and 457 was seen by hand on cycle 20261203-114633; this measures the rest:
#
#   P1  SDSYS writes, compiles and catalogs GLOBAL a program <name> in its own bp (3030), so gcat holds <name>
#   P2  the ordinary user (this Windows user's own account) compiles a program of the same name and DELETEs it: REFUSED (13052),
#       its source still there, nothing deleted
#   P3  SDSYS DELETEs its <name>: the compiled program goes (13051, a C:\ path, not /cygdrive), the global entry goes (3038), gcat no
#       longer holds it, the source is gone
#   P4  the user's DELETE now goes through (13051 with a C:\ path, 1 record deleted), the program no longer runs
#   P5  457: a second VOC name for the user's BP (COPY FROM VOC TO VOC BP,<name>BP) is refused by DELETE.FILE (6132); then removed
#
# Every SD session's output is printed whole.  Success is matched on the wording SD prints only on success, and a refusal or error
# wording is a disqualifier (CLAUDE.md, success wording).  NOT SHIPPED: assert-current exempts verify- scripts stage.py and sd.iss
# do not name.

param(
    [string]$Token = ''
)

$ErrorActionPreference = 'Stop'
$Gplbld = Split-Path -Parent $MyInvocation.MyCommand.Path

if ($Token -eq '' -or $Token -notmatch '^[a-z0-9]{2,12}$') {
    Write-Host "verify-delprogram: refusing - no usable -Token ('$Token'). Run it as:"
    Write-Host '    VerifyInstall2.ps1 -Run <token nobody has used> -Only verify-delprogram     (ELEVATED PowerShell)'
    exit 2
}
$id = [Security.Principal.WindowsIdentity]::GetCurrent()
if (-not (New-Object Security.Principal.WindowsPrincipal($id)).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host 'verify-delprogram: refusing - not elevated; the SDSYS seat needs an elevated caller.'
    exit 2
}

$logDir = Join-Path $env:LOCALAPPDATA 'SD-verify'
if (-not (Test-Path -LiteralPath $logDir)) { $null = New-Item -ItemType Directory -Path $logDir -Force }
$log = Join-Path $logDir ('verify-delprogram-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.log')
try { Start-Transcript -Path $log -Force | Out-Null } catch { }
Write-Host "transcript: $log"

$script:checks = @()
function Note($check, $expected, $got, $decisive = $true) {
    $pass = ("$expected" -eq "$got")
    $script:checks += [pscustomobject]@{ Check = $check; Expected = $expected; Observed = $got; Result = $(if ($pass) { 'PASS' } else { 'FAIL' }); Decisive = $decisive }
    Write-Host ("  [{0}] {1}: expected {2}, got {3}" -f $(if ($pass) { 'PASS' } else { 'FAIL' }), $check, $expected, $got)
}
function Show($label, $text) {
    Write-Host "   --- $label ---"
    foreach ($l in ($text -split "`r?`n")) { if ($l.Trim()) { Write-Host "   | $l" } }
}
function Count-Of($text, $literal) { return ([regex]::Matches($text, [regex]::Escape($literal))).Count }
function Strip($t) { return ($t -replace ([char]27 + '\[[0-9;]*[A-Za-z]'), '') }

& (Join-Path $Gplbld 'assert-current.ps1')
if ($LASTEXITCODE -ne 0) { Write-Host 'verify-delprogram: COULD NOT RUN - assert-current refuses.'; exit 2 }

. (Join-Path $Gplbld 'sdsys-seat.ps1')
function Invoke-SDSys([string[]]$commands) { return (Strip (Invoke-SdSeatText -Commands $commands -TimeoutSec 240)) }

# THE ORDINARY USER: this Windows user's own SD session, commands on sd.exe's standard input (sd.exe refuses a command-line command
# with arguments).  PowerShell's pipe puts a byte-order mark before the first line, so the first line is a throwaway WHO.
$SdExe = 'C:\Program Files\SD\usr\bin\sd.exe'
function Invoke-SDUser([string[]]$commands) {
    $lines = @('WHO') + $commands + @('OFF')
    Write-Host ("   user session ({0}) runs: {1}" -f $id.Name, (($commands) -join ' / '))
    return (Strip ((($lines | & $SdExe 2>&1) | ForEach-Object { [string]$_ }) -join "`n"))
}

$name = 'zzdp' + $Token
$upName = $name.ToUpper()   # NOT $NAME: PowerShell names ignore case, so $NAME overwrote $name (w1210's first run, 3 Dec 26)
$user = $env:USERNAME.ToLower()
$reg = Join-Path $env:ProgramData ('SD\sdsys\accounts\' + $user)
$userDir = ''
if (Test-Path -LiteralPath $reg) {
    $t = [Text.Encoding]::GetEncoding(28591).GetString([IO.File]::ReadAllBytes($reg))
    $userDir = ((($t -replace "`r", '') -split "[\xFE`n]")[0]) -replace '/', '\'
}
$sysBp = Join-Path $env:ProgramData 'SD\sdsys\bp'
$gcat = Join-Path $env:ProgramData 'SD\sdsys\gcat'
Write-Host 'verify-delprogram (RELEASE_1.1 456, 457: P1-P5)'
Write-Host "  program  : $upName     user: $user     user's account: $(if ($userDir) { $userDir } else { '(not in the register)' })"
Write-Host "  sd.exe   : $SdExe    SDSYS bp: $sysBp    gcat: $gcat"
if (-not $userDir -or -not (Test-Path -LiteralPath (Join-Path $userDir 'bp'))) { Write-Host "verify-delprogram: VOID - $user has no account with a bp here"; exit 2 }
if (Test-Path -LiteralPath (Join-Path $gcat $name)) { Write-Host "verify-delprogram: VOID - $name is already in gcat; use a fresh -Run"; exit 2 }

$src = 'crt "' + $upName + ' RAN"' + "`r`n"
[IO.File]::WriteAllText((Join-Path $sysBp $name), $src, [Text.Encoding]::ASCII)
[IO.File]::WriteAllText((Join-Path (Join-Path $userDir 'bp') $name), $src, [Text.Encoding]::ASCII)
Write-Host "  wrote both sources: $(Test-Path -LiteralPath (Join-Path $sysBp $name)) $(Test-Path -LiteralPath (Join-Path (Join-Path $userDir 'bp') $name))"

# P1
$o1 = Invoke-SDSys @("BASIC BP $upName", "CATALOG BP $upName GLOBAL")
Show 'P1 SDSYS: BASIC, CATALOG GLOBAL' $o1
Note 'P1 SDSYS compiled it' 1 (Count-Of $o1 'Compiled 1 program(s) with no errors')
Note "P1 SDSYS catalogued it globally (3030 '$name added to global catalog')" 1 (Count-Of $o1.ToLower() ($name + ' added to global catalog'))
Note 'P1 gcat holds it' $true (Test-Path -LiteralPath (Join-Path $gcat $name))

# P2
$o2 = Invoke-SDUser @("BASIC BP $upName", "DELETE BP $upName")
Show 'P2 the user: BASIC, DELETE (refused)' $o2
Note 'P2 the user compiled their own' 1 (Count-Of $o2 'Compiled 1 program(s) with no errors')
Note 'P2 the delete is refused (13052)' 1 (Count-Of $o2.ToLower() ($name + ' is in the global catalog, so only the administrator can delete it; nothing was deleted'))
Note 'P2 nothing was deleted (no "1 record(s) deleted")' 0 (Count-Of $o2 '1 record(s) deleted')
Note "P2 the user's source is still there" $true (Test-Path -LiteralPath (Join-Path (Join-Path $userDir 'bp') $name))

# P3
$o3 = Invoke-SDSys @("DELETE BP $upName")
Show 'P3 SDSYS: DELETE' $o3
$sysOut = (Join-Path $env:ProgramData 'SD\sdsys\bp.out')
Note "P3 its compiled program went (13051, a C:\ path)" 1 (Count-Of $o3.ToLower() ($name + ': its compiled program in ' + $sysOut.ToLower() + ' was deleted too'))
Note 'P3 no /cygdrive path is shown' 0 (Count-Of $o3 '/cygdrive')
Note "P3 the global entry went (3038)" 1 (Count-Of $o3.ToLower() ($name + ' deleted from the global catalog'))
Note 'P3 1 record deleted' 1 (Count-Of $o3 '1 record(s) deleted')
Note 'P3 gcat no longer holds it' $false (Test-Path -LiteralPath (Join-Path $gcat $name))
Note "P3 SDSYS's source is gone" $false (Test-Path -LiteralPath (Join-Path $sysBp $name))

# P4
$userOut = (Join-Path $userDir 'bp.out')
$o4 = Invoke-SDUser @("DELETE BP $upName", $upName)
Show 'P4 the user: DELETE, then run it' $o4
Note "P4 the user's compiled program went (13051, a C:\ path)" 1 (Count-Of $o4.ToLower() ($name + ': its compiled program in ' + $userOut.ToLower() + ' was deleted too'))
Note 'P4 1 record deleted' 1 (Count-Of $o4 '1 record(s) deleted')
Note 'P4 not refused this time' 0 (Count-Of $o4 'only the administrator can delete it')
Note 'P4 it no longer runs' 0 (Count-Of $o4 ($upName + ' RAN'))
Note "P4 the user's source is gone" $false (Test-Path -LiteralPath (Join-Path (Join-Path $userDir 'bp') $name))

# P5
$alias = ($upName + 'BP')
$o5 = Invoke-SDUser @("COPY FROM VOC TO VOC BP,$alias", "DELETE.FILE $alias", "DELETE VOC $alias")
Show 'P5 the user: a second VOC name for BP, DELETE.FILE it (refused), remove the name' $o5
$made = (Count-Of $o5 '1 record(s) copied') -ge 1
Note 'P5 the second name was made (1 record copied)' $true $made
if ($made) {
    Note "P5 DELETE.FILE $alias is refused (6132)" 1 (Count-Of $o5.ToUpper() ('CANNOT DELETE ' + $alias + ': THE ACCOUNT NEEDS IT, SO IT IS DELETED ONLY WITH THE ACCOUNT'))
    Note 'P5 BP is still there' $true (Test-Path -LiteralPath (Join-Path $userDir 'bp'))
}

try { Stop-Transcript | Out-Null } catch { }
$fail = @($script:checks | Where-Object { $_.Result -eq 'FAIL' -and $_.Decisive }).Count
Write-Host ("verify-delprogram: {0} checks, {1} failed" -f $script:checks.Count, $fail)
if ($script:checks.Count -lt 15) { Write-Host 'verify-delprogram: FAILED - too few checks ran (the null case)'; exit 1 }
exit $(if ($fail) { 1 } else { 0 })
