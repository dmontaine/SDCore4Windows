# test-silentinstall-units.ps1 - a silent install of SD Core runs only with an answer file, and the answer file is handled safely
#
#   powershell -ExecutionPolicy Bypass -File <tree>\sdb_ai\sd64\gplbld\test-silentinstall-units.ps1
#   powershell -ExecutionPolicy Bypass -File <tree>\sdb_ai\sd64\gplbld\test-silentinstall-units.ps1 -SelfTest
#
# WHY.  The owner, 3 Dec 2026: "override the silent install decision, many safeguards have been put in place since august"; asked
# how a silent install gets its passwords: "Answer file".  The 23 Aug ruling it overrides came from a silent install that left
# every account with no password.  So what this holds is that the override did not bring that back:
#
#   S1  sd.iss refuses a silent install unless AnswerFileHasSdsysPassword found the file and a non-blank sdsys-password
#   S2  the finishing step gets the answer file's PATH only (never a password), runs hidden and is waited for
#   F1  finish-install.ps1 exits 1 when the file gives no sdsys-password, and on a password that breaks the rule
#   F2  Read-AnswerFile, RUN on scratch files (lifted out of finish-install.ps1's syntax tree): the three keys read, spaces
#       around a value dropped, comments and unknown keys skipped, and the file OVERWRITTEN AND DELETED (read back gone)
#   F3  the SD passwords go to the verbs on standard input from a temp file that is overwritten and deleted, never as an argument
#   F4  the silent path runs check-install -Yes -NoPause (nobody is there to press a key) and asks nothing
#
# Exit 0 all pass, 1 a check failed, 2 no tree.  -SelfTest mutates scratch copies (the live files are not touched) and requires
# each mutant to be caught.
#
# START-HISTORY:
# 03 Dec 26  New, with the silent install.
# END-HISTORY

param([switch]$SelfTest)

$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$issPath = Join-Path $here 'sd.iss'
$finPath = Join-Path $here 'finish-install.ps1'
foreach ($p in @($issPath, $finPath)) {
    if (-not (Test-Path -LiteralPath $p)) { Write-Output ('test-silentinstall-units: NO TREE - missing ' + $p); exit 2 }
}
Write-Output ('test-silentinstall-units: sd.iss ' + $issPath)
Write-Output ('test-silentinstall-units: finish-install ' + $finPath)

# Fills $rows (an ArrayList the caller made): a returned array would come back as ONE nested item (the comma-return trap).
function Get-Checks([string] $iss, [string] $fin, [System.Collections.ArrayList] $rows) {
    function Add($n, $ok) { [void]$rows.Add(@($n, [bool]$ok)) }

    Add 'S1 sd.iss: a silent install is refused unless the answer file gives sdsys-password' (
        $iss.Contains('if not AnswerFileHasSdsysPassword(SilentAnswerFile) then') -and
        $iss.Contains("if WizardSilent and (SilentAnswerFile = '') then") -and
        $iss.Contains("(Lowercase(Trim(Copy(L, 1, P - 1))) = 'sdsys-password') and (Trim(Copy(L, P + 1, Length(L))) <> '')"))
    Add 'S2 sd.iss: the finishing step gets the PATH, hidden, waited for' (
        $iss.Contains("Args := Args + ' -AnswerFile `"' + SilentAnswerFile + '`"';") -and
        $iss.Contains('Args, ExpandConstant(''{#DataDir}''), SW_HIDE, ewWaitUntilTerminated, Code) then') -and
        $iss.Contains("else if InstallReachedPostInstall and WizardSilent and (SilentAnswerFile <> '') then"))
    # S3 (clone 201, 3 Dec 26): the silent early exit before the closing boxes skipped InstallReachedPostInstall too
    Add 'S3 sd.iss: the silent exit before the closing boxes still sets InstallReachedPostInstall' (
        $iss -match "if WizardSilent then\r?\n    begin\r?\n      InstallReachedPostInstall := True;\r?\n      Exit;")

    # F1, F3, F4 are read from the code (comments dropped)
    $code = (($fin -split "`n") | Where-Object { -not $_.TrimStart().StartsWith('#') }) -join "`n"
    Add 'F1 finish-install: no sdsys-password, or one that breaks the rule, exits 1 before anything is set' (
        $code.Contains("if (-not `$Answers.ContainsKey('sdsys-password') -or (`$Answers['sdsys-password'] -eq '')) {") -and
        $code.Contains("-not (Test-PasswordComplex -Password `$Answers[`$k])) {"))
    # F3 (measured on clone 201, 4 Dec 26): a redirected stdin file set nothing; CR LF lines gave an empty repeat; ONE piped item,
    # the answers joined by a bare CR, no byte-order mark, set the password.  The output is printed with the password masked.
    Add 'F3 the SD passwords go through a pipe as one CR-joined item (ASCII, masked output); never a file or an argument' (
        $code.Contains('$out = (($Plain + "`r" + $Plain) | & $SdExe @SdArgs 2>&1') -and
        $code.Contains('$OutputEncoding = New-Object System.Text.ASCIIEncoding') -and
        $code.Contains("Write-Host (`$out.Replace(`$Plain, '<password>'))") -and
        (-not $code.Contains('-RedirectStandardInput')) -and
        ($code -notmatch "ArgumentList[^\n]*Answers\[") -and ($code -notmatch "SdAnswered @\([^)]*Answers"))
    Add 'F4 the silent path runs check-install -Yes -NoPause' ($code.Contains('& $Check -Yes -NoPause'))
}

# F2: Read-AnswerFile RUN on scratch files
function Test-ReadAnswerFile([string] $fin) {
    $t = $null; $e = $null
    $ast = [System.Management.Automation.Language.Parser]::ParseInput($fin, [ref]$t, [ref]$e)
    if ($e.Count -gt 0) { return @($false, 'finish-install has parse errors') }
    $fn = @($ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Read-AnswerFile' }, $true))
    if ($fn.Count -ne 1) { return @($false, 'Read-AnswerFile not found once') }
    . ([scriptblock]::Create($fn[0].Extent.Text))
    $dir = Join-Path ([IO.Path]::GetTempPath()) ('silentunits-' + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $dir | Out-Null
    try {
        $f = Join-Path $dir 'sd-setup.conf'
        [IO.File]::WriteAllText($f, ("# a comment`r`nSDSYS-Password =  Abc!2345xy  `r`nsdsys-sd-password=Qw3#rtyui`r`n" +
                                     "account-password=`r`nfavourite-colour=blue`r`nno equals here`r`n"))
        # a throw is the function's own read-back refusing (e.g. the file still there after deleting): F2 fails, the run goes on
        try { $got = Read-AnswerFile $f 6>$null } catch { return @($false, ('Read-AnswerFile threw: ' + $_.Exception.Message)) }
        $gone = -not (Test-Path -LiteralPath $f)
        $ok = $gone -and ($got['sdsys-password'] -ceq 'Abc!2345xy') -and ($got['sdsys-sd-password'] -ceq 'Qw3#rtyui') -and
              $got.ContainsKey('account-password') -and ($got['account-password'] -eq '') -and (-not $got.ContainsKey('favourite-colour')) -and
              ($got.Count -eq 3)
        return @($ok, ('keys ' + (@($got.Keys | Sort-Object) -join ',') + '; file gone ' + $gone))
    } finally {
        Remove-Item -Recurse -Force -LiteralPath $dir -ErrorAction SilentlyContinue
    }
}

function Invoke-All([string] $iss, [string] $fin, [System.Collections.ArrayList] $rows) {
    Get-Checks $iss $fin $rows
    $r = Test-ReadAnswerFile $fin
    [void]$rows.Add(@(('F2 Read-AnswerFile run on a scratch file: three keys, spaces dropped, others skipped, file deleted (' + $r[1] + ')'), [bool]$r[0]))
}

$iss = [IO.File]::ReadAllText($issPath)
$fin = [IO.File]::ReadAllText($finPath)
$rows = New-Object System.Collections.ArrayList
Invoke-All $iss $fin $rows
$fail = 0
foreach ($row in $rows) { Write-Output ('  [{0}] {1}' -f $(if ($row[1]) { 'PASS' } else { 'FAIL' }), $row[0]); if (-not $row[1]) { $fail++ } }
if ($rows.Count -ne 7) { Write-Output ('CANNOT RUN: expected 7 checks, made ' + $rows.Count); exit 2 }
Write-Output ('test-silentinstall-units: {0} checks, {1} failed' -f $rows.Count, $fail)
if ($fail -gt 0) { exit 1 }

if ($SelfTest) {
    $muts = @(
        @('the silent refusal is dropped', 'iss', "if WizardSilent and (SilentAnswerFile = '') then", 'if False then'),
        @('a blank sdsys-password is accepted', 'iss', "and (Trim(Copy(L, P + 1, Length(L))) <> '')", ''),
        @('the finishing step is not waited for', 'iss', 'SW_HIDE, ewWaitUntilTerminated, Code) then', 'SW_HIDE, ewNoWait, Code) then'),
        @('no sdsys-password goes through', 'fin', "if (-not `$Answers.ContainsKey('sdsys-password') -or (`$Answers['sdsys-password'] -eq '')) {", 'if ($false) {'),
        @('the answer file is not deleted', 'fin', '    Remove-Item -LiteralPath $Path -Force' + "`r`n", "`r`n"),
        @('a password on the command line', 'fin', "@('-internal', '-QUIET', 'MODIFY.PASSWORD', `$AttachUser) `$Answers['account-password']", "@('-internal', '-QUIET', 'MODIFY.PASSWORD', `$AttachUser, `$Answers['account-password']) `$Answers['account-password']"),
        @('the check waits for a key', 'fin', '& $Check -Yes -NoPause', '& $Check -Yes'),
        @('the answers joined by CR LF again (an empty repeat)', 'fin', '(($Plain + "`r" + $Plain) |', '(($Plain + "`r`n" + $Plain) |'),
        @('the password left unmasked in the output', 'fin', "Write-Host (`$out.Replace(`$Plain, '<password>'))", 'Write-Host $out'),
        @('the silent exit skips the flag again', 'iss', "    begin`n      InstallReachedPostInstall := True;`n      Exit;", "    begin`n      Exit;")
    )
    $holes = 0
    foreach ($m in $muts) {
        $src = if ($m[1] -eq 'iss') { $iss } else { $fin }
        $n = ([regex]::Matches($src, [regex]::Escape($m[2]))).Count
        if ($n -lt 1) { Write-Output ('  [FAIL] mutant: ' + $m[0] + ' - its text matches ' + $n + ' times'); $holes++; continue }
        $mut = $src.Replace($m[2], $m[3])
        $mrows = New-Object System.Collections.ArrayList
        if ($m[1] -eq 'iss') { Invoke-All $mut $fin $mrows } else { Invoke-All $iss $mut $mrows }
        $caught = @($mrows | Where-Object { -not $_[1] })
        if ($caught.Count -gt 0) { Write-Output ('  [pass] mutant: ' + $m[0] + '  <- ' + $caught[0][0]) }
        else { Write-Output ('  [FAIL] mutant: ' + $m[0] + '  NOT CAUGHT'); $holes++ }
    }
    Write-Output ('self-test: ' + $muts.Count + ' mutants, ' + $holes + ' not caught')
    if ($holes -gt 0) { exit 1 }
}
exit 0
