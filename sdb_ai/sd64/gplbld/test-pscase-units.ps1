# test-pscase-units.ps1 - no gplbld PowerShell script assigns one variable under two spellings that differ only by case.
#
#   powershell -ExecutionPolicy Bypass -File <tree>\sdb_ai\sd64\gplbld\test-pscase-units.ps1
#   powershell -ExecutionPolicy Bypass -File <tree>\sdb_ai\sd64\gplbld\test-pscase-units.ps1 -SelfTest
#
# WHY.  PowerShell variable names ignore case: $NAME and $name, $a and $A are ONE variable.  3 Dec 2026 two verifiers handed to
# the owner failed on it and cost him two reruns: verify-delprogram.ps1 set $NAME = $name.ToUpper() and every lower-case check
# then looked for the upper-case name (five false reds while SD printed the right lines); verify-accountwork.ps1 T2 set $a to an
# ACL and overwrote $A, account a's name.  Owner, the same day: "make any corrections or additions needed to make sure the
# testing rule is more closely followed in the future".
#
# THE RULE THIS HOLDS.  Within one function (or a script's top level), a variable is ASSIGNED - an assignment's target, a
# foreach variable or a parameter - under one spelling only.  A name only READ under another spelling is the same variable and
# harmless, so it is not reported.  Scoped names ($env:, $script:, $global:) and automatic variables are skipped.  It reads the
# scripts' syntax trees, so a name in a comment or a string does not count.
#
# Exit 0 none found, 1 one or more found (each named, with lines), 2 nothing to scan.  -SelfTest puts back, in scratch copies,
# the two clashes of 3 Dec (verify-delprogram's $NAME, verify-accountwork's $a) and a synthetic one, and requires all three to
# be found and the live files unchanged.  The same script is in Core and Solo: a mutant whose file is not in this tree (Solo has
# neither verifier) is reported [skip], and the synthetic one always runs; a known entry for an absent file is not checked.
#
# START-HISTORY:
# 03 Dec 26  New: the owner's request after the 3 Dec verifier reruns (CLAUDE.md, the testing budget).
# END-HISTORY

param([switch]$SelfTest)

$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$L = 'System.Management.Automation.Language'
# Clashes there on 3 Dec 26, each read that day and found to change nothing; listed so that every NEW one fails.  Respell one
# when its file is next changed for another reason, and take its line out here (build-sdpy, reclaim-profiles and
# test-jobs-helper-units ship, so are not edited for this alone: assert-current would go stale until a cycle).
$known = @{
    'build-sdpy.ps1|out'                  = 'the -Out parameter, then $out = if ($Out) {$Out} else {default}: one variable by design'
    'reclaim-profiles.ps1|profilesroot'   = 'the -ProfilesRoot parameter assigned to itself: one variable by design'
    'verify-batchjob.ps1|account'         = 'the elevated phase reads -Account; the first phase sets $account and passes it as -Account'
    'verify-batchjob.ps1|resultfile'      = 'the same, for -ResultFile'
    'test-jobs-helper-units.ps1|id'       = 'foreach $id ends at line 42; $iD at 213 is a fresh index, $id never read again'
    'test-pwcomplex-units.ps1|tab'        = '$TAB (the table) is not read after line 281 sets $tab'
    'witness-localsdsys.ps1|r'            = '$R (the row name) belongs to the loop ending before line 1261 sets $r; $R not read after'
    # Solo
    'probe-witness-solo42.ps1|script'     = 'the -Script parameter, then $script = if ($Script) {$Script} else {default}: one variable by design'
    'verify-solo.ps1|l'                   = 'every $L block (633, 723, 792, 1045, 1247, 1273, 1714, 1787, 1869) opens with $L = ; foreach $l only between'
    'witness-solo-host.ps1|l'             = 'every $L block (244, 260, 279) opens with $L = ; the foreach $l loops come after'
}
$automatic = @('_', 'args', 'input', 'this', 'true', 'false', 'null', 'matches', 'lastexitcode', 'error', 'host', 'psitem',
               'psscriptroot', 'pscommandpath', 'myinvocation', 'psboundparameters', 'erroractionpreference', 'pwd', 'home')

function Get-Scope($node) {
    $p = $node.Parent
    while ($null -ne $p) {
        if ($p -is [System.Management.Automation.Language.FunctionDefinitionAst]) { return $p }
        $p = $p.Parent
    }
    return $null
}

function Find-Clashes([string]$path) {
    $t = $null; $e = $null
    $ast = [System.Management.Automation.Language.Parser]::ParseFile($path, [ref]$t, [ref]$e)
    if ($e.Count -gt 0) { return ,@("PARSE ERROR in " + $path) }
    $targets = New-Object System.Collections.ArrayList
    foreach ($a in $ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.AssignmentStatementAst] }, $true)) {
        $left = $a.Left
        if ($left -is [System.Management.Automation.Language.ConvertExpressionAst]) { $left = $left.Child }
        if ($left -is [System.Management.Automation.Language.VariableExpressionAst]) { [void]$targets.Add($left) }
    }
    foreach ($f in $ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.ForEachStatementAst] }, $true)) {
        [void]$targets.Add($f.Variable)
    }
    foreach ($p in $ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.ParameterAst] }, $true)) {
        [void]$targets.Add($p.Name)
    }
    # scope key -> lower name -> spelling -> first line
    $seen = @{}
    foreach ($v in $targets) {
        $vp = $v.VariablePath
        if (-not $vp.IsUnqualified -and -not $vp.IsLocal -and -not $vp.IsPrivate) { continue }
        $spell = $vp.UserPath -replace '^(?i)(local|private):', ''
        $low = $spell.ToLowerInvariant()
        if ($automatic -contains $low) { continue }
        $scope = Get-Scope $v
        $key = if ($null -eq $scope) { '(script)' } else { $scope.Name + '@' + $scope.Extent.StartLineNumber }
        if (-not $seen.ContainsKey($key)) { $seen[$key] = @{} }
        if (-not $seen[$key].ContainsKey($low)) { $seen[$key][$low] = New-Object 'System.Collections.Generic.Dictionary[string,int]' }
        $d = $seen[$key][$low]
        if (-not $d.ContainsKey($spell)) { $d[$spell] = $v.Extent.StartLineNumber }
    }
    $found = New-Object System.Collections.ArrayList
    foreach ($key in $seen.Keys) {
        foreach ($low in $seen[$key].Keys) {
            $d = $seen[$key][$low]
            if ($d.Count -lt 2) { continue }
            if ($key -eq '(script)' -and $known.ContainsKey((Split-Path -Leaf $path) + '|' + $low) -and -not $script:NoKnown) { continue }
            $parts = @($d.Keys | ForEach-Object { '$' + $_ + ' (line ' + $d[$_] + ')' })
            [void]$found.Add(("{0}: in {1}, one variable assigned as {2}" -f (Split-Path -Leaf $path), $key, ($parts -join ' and ')))
        }
    }
    return ,$found.ToArray()
}

function Scan([string]$dir) {
    $files = @(Get-ChildItem -LiteralPath $dir -Filter '*.ps1' -File)
    $all = New-Object System.Collections.ArrayList
    foreach ($f in $files) { foreach ($x in (Find-Clashes $f.FullName)) { [void]$all.Add($x) } }
    return ,@($files.Count, $all.ToArray())
}

Write-Output ("test-pscase-units: scanning {0}\*.ps1" -f $here)
$r = Scan $here
$count = $r[0]; $clashes = @($r[1])
if ($count -lt 50) { Write-Output ("NO TREE: only {0} scripts found - expected the gplbld folder" -f $count); exit 2 }
Write-Output ("{0} scripts read; {1} known clash(es) excused (listed in this script, read 3 Dec 26)" -f $count, $known.Count)
# a known entry whose file has gone or no longer clashes is stale: say so, so the list shrinks
$script:NoKnown = $true
foreach ($k in $known.Keys) {
    $kf = Join-Path $here ($k.Split('|')[0])
    if (-not (Test-Path -LiteralPath $kf)) { continue }      # the other product's file (one list serves Core and Solo)
    $still = (@(Find-Clashes $kf | ForEach-Object { $_ }) -match ('^' + [regex]::Escape($k.Split('|')[0]) + ': in \(script\), one variable assigned as \$' + [regex]::Escape($k.Split('|')[1]) + '\b')).Count -gt 0
    if (-not $still) { Write-Output ("  [FAIL] known clash {0} is gone - take its line out of `$known" -f $k); $clashes += "stale known entry $k" }
}
$script:NoKnown = $false
foreach ($c in $clashes) { Write-Output ("  [FAIL] " + $c) }
if ($clashes.Count -gt 0) { Write-Output ("{0} variable(s) assigned under two spellings (PowerShell names ignore case)" -f $clashes.Count); exit 1 }
Write-Output "  [PASS] no variable is assigned under two spellings that differ only by case"

if ($SelfTest) {
    $scratch = Join-Path ([System.IO.Path]::GetTempPath()) ("pscase-" + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $scratch | Out-Null
    try {
        $muts = @(
            @{ Label = "verify-delprogram's `$NAME = `$name.ToUpper() put back"; File = 'verify-delprogram.ps1';
               Old = '$upName = $name.ToUpper()'; New = '$NAME = $name.ToUpper()' },
            @{ Label = "verify-accountwork's `$a = Get-Acl put back (line 103 sets `$A)"; File = 'verify-accountwork.ps1';
               Old = '$undoAcl = Get-Acl'; New = '$a = Get-Acl' }
        )
        $holes = 0; $i = 0; $ran = 0; $changed = $false
        foreach ($m in $muts) {
            $i++
            $live = Join-Path $here $m.File
            if (-not (Test-Path -LiteralPath $live)) {
                Write-Output ("  [skip] mutant: {0} - {1} is not in this tree" -f $m.Label, $m.File); continue
            }
            $ran++
            $text = [System.IO.File]::ReadAllText($live)
            $n = ([regex]::Matches($text, [regex]::Escape($m.Old))).Count
            $mp = Join-Path $scratch ("m{0}.ps1" -f $i)
            [System.IO.File]::WriteAllText($mp, $text.Replace($m.Old, $m.New))
            $hits = @(Find-Clashes $mp | ForEach-Object { $_ })
            $ok = ($n -ge 1) -and ($hits.Count -gt 0)
            if (-not $ok) { $holes++ }
            Write-Output ("  [{0}] mutant: {1} (the text matched {2} time(s)); found: {3}" -f ($(if ($ok) { 'pass' } else { 'FAIL' })), $m.Label, $n, ($hits -join ' | '))
            if ([System.IO.File]::ReadAllText($live) -cne $text) { $changed = $true }
        }
        $syn = "function T(`$Name) {`n  foreach (`$item in 1..2) { `$ITEM = 3 }`n}`n`$ok = 1; `$OK = 2; `$env:X = 1; `$Env:x = 2; `$x = `$X`n"
        $sp = Join-Path $scratch 'm3.ps1'
        [System.IO.File]::WriteAllText($sp, $syn)
        $hits = @(Find-Clashes $sp | ForEach-Object { $_ })
        # want exactly two: $item/$ITEM in T, $ok/$OK at the top ($env: skipped; $x only read as $X)
        $ok3 = ($hits.Count -eq 2) -and (($hits -join ' ') -match 'ITEM') -and (($hits -join ' ') -match 'OK')
        if (-not $ok3) { $holes++ }
        Write-Output ("  [{0}] mutant: synthetic - foreach `$item/`$ITEM and `$ok/`$OK found, `$env: and a read-only `$X not ({1} found: {2})" -f ($(if ($ok3) { 'pass' } else { 'FAIL' })), $hits.Count, ($hits -join ' | '))
        Write-Output ("  live files unchanged: {0}" -f (-not $changed))
        Write-Output ("self-test: {0} mutants run, {1} not caught" -f ($ran + 1), $holes)
        if ($holes -gt 0 -or $changed) { exit 1 }
    } finally {
        Remove-Item -Recurse -Force -LiteralPath $scratch -ErrorAction SilentlyContinue
    }
}
exit 0
