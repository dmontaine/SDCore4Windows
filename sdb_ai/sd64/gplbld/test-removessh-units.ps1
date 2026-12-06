# test-removessh-units.ps1 - remove-ssh.ps1 keeps the OpenSSH MSI's sshd service when it removes the Windows capability
# beside it (RELEASE_1.1 399).
#
#   powershell -ExecutionPolicy Bypass -File test-removessh-units.ps1
#
# Free tier: no install, no elevation, no service touched.  It takes Format-RegValue, Compare-SvcSnapshot and
# ConvertFrom-FailureActions OUT OF remove-ssh.ps1 by its syntax tree (the script acts at top level, so it is not
# dot-sourced) and drives them; then it reads the script, SSHSRVR and the two messages for how they are wired.
#   F1 ACEVM's sshd FailureActions (28 Nov 2026) read as reset 86400, restart/0 three times
#   F2 a reboot action cannot be set again from here: $null, not something different
#   F3 a value too short to hold the structure: $null
#   C1 two equal records: no difference
#   C2 one value changed: one difference, naming the value
#   C3 a value gone after: caught         C4 a value that was not there before: caught
#   C5 NULL CASE: an empty record before is a difference, never "as it was"
#   C6 no service after: a difference
#   C7 MUTANT: a Compare that skips values new after is caught by C4's input
#   W1 the record is made before the capability is removed (syntax-tree order)
#   W2 the keep path ends in exit 4 and every other end of it in exit 5
#   W3 SSHSRVR shows 12991 for 4 and 12990 for 5 on REMOVE
#   W4 12991 and 12990 exist, one line each, no CR; 12990 names sc.exe privs and remote.ssh
#   W5 a capability removal that needed no restart exits 3, not 0
#   W6 the service record names every subkey     W7 sdset only when the descriptor differs
#   W8 FailureActions' recorded bytes go back only after the same actions are read
# Exit 0 all pass, 1 a row failed, 2 could not run.
#
# START-HISTORY:
# 28 Nov 26  New (RELEASE_1.1 399): on ACEVM removing the capability also deleted the MSI's sshd service.
# 06 Dec 26  W6-W8 (RELEASE_1.1 399, clone round T): subkeys recorded, sdset only on a difference, FailureActions bytes.
# END-HISTORY

$ErrorActionPreference = 'Stop'
$here   = $PSScriptRoot
$target = Join-Path $here 'remove-ssh.ps1'
$verb   = Join-Path (Split-Path -Parent $here) 'sdsys\gpl.bp\sshsrvr'
$msgDir = Join-Path (Split-Path -Parent $here) 'sdsys\messages'
[Console]::Out.WriteLine("test-removessh-units: reading $target")
[Console]::Out.WriteLine("                      and $verb, $msgDir\12990, 12991")
foreach ($p in @($target, $verb)) { if (-not (Test-Path -LiteralPath $p)) { [Console]::Out.WriteLine("CANNOT RUN: $p not found"); exit 2 } }

$tok = $null; $err = $null
$ast = [System.Management.Automation.Language.Parser]::ParseFile($target, [ref]$tok, [ref]$err)
if ($err.Count -ne 0) { [Console]::Out.WriteLine("CANNOT RUN: remove-ssh.ps1 has $($err.Count) parse errors"); exit 2 }
$want = @('Format-RegValue', 'Compare-SvcSnapshot', 'ConvertFrom-FailureActions')
$fns = @{}
foreach ($f in @($ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $true))) {
    if ($want -contains $f.Name) { $fns[$f.Name] = $f.Extent.Text }
}
[Console]::Out.WriteLine("  found: $(@($want | Where-Object { $fns.ContainsKey($_) }) -join ', ')")
if ($fns.Count -ne $want.Count) { [Console]::Out.WriteLine('CANNOT RUN: a function under test is missing'); exit 2 }
foreach ($n in $want) { Invoke-Expression $fns[$n] }

function New-Snap([hashtable]$values) {
    $t = [ordered]@{}
    foreach ($k in @($values.Keys | Sort-Object)) { $t[$k] = $values[$k] }
    return @{ Raw = @{}; Text = $t; Running = $true }
}
$rows = @()

# F: FailureActions as ACEVM's sshd held it after the 28 Nov restore (reg query, 15:23).
$hex = '8051010001000000010000000300000014000000010000000000000001000000000000000100000000000000'
$bytes = [byte[]]@(for ($i = 0; $i -lt $hex.Length; $i += 2) { [Convert]::ToByte($hex.Substring($i, 2), 16) })
$fa = ConvertFrom-FailureActions $bytes
$rows += , @('F1 ACEVM''s FailureActions: reset 86400, restart/0 x3', ($fa -and $fa.Reset -eq 86400 -and $fa.Actions -eq 'restart/0/restart/0/restart/0'), $(if ($fa) { "$($fa.Reset) $($fa.Actions)" } else { 'null' }))
$reboot = [byte[]]$bytes.Clone(); $reboot[20] = 2
$rows += , @('F2 a reboot action gives $null', ($null -eq (ConvertFrom-FailureActions $reboot)), 'not null')
$rows += , @('F3 too short gives $null', ($null -eq (ConvertFrom-FailureActions ([byte[]]@(1, 2, 3)))), 'not null')

# C: the comparison that decides "as it was".
$base = @{ 'ImagePath' = 'ExpandString:"C:\Program Files\OpenSSH\sshd.exe"'; 'Start' = 'DWord:2'; 'ObjectName' = 'String:LocalSystem'
           'RequiredPrivileges' = 'multi:SeAssignPrimaryTokenPrivilege|SeTcbPrivilege|SeBackupPrivilege|SeRestorePrivilege|SeImpersonatePrivilege'
           'FailureActions' = (Format-RegValue 'Binary' $bytes); '(security descriptor)' = 'D:(A;;CCLCSWRPWPDTLOCRRC;;;SY)' }
$a = New-Snap $base
$d = @(Compare-SvcSnapshot $a (New-Snap $base));       $rows += , @('C1 equal records: no difference', ($d.Count -eq 0), ($d -join '; '))
$chg = $base.Clone(); $chg['RequiredPrivileges'] = 'multi:'
$d = @(Compare-SvcSnapshot $a (New-Snap $chg));        $rows += , @('C2 one value changed: one difference naming it', ($d.Count -eq 1 -and $d[0] -like 'RequiredPrivileges:*'), ($d -join '; '))
$gone = $base.Clone(); $gone.Remove('FailureActions')
$d = @(Compare-SvcSnapshot $a (New-Snap $gone));       $rows += , @('C3 a value gone after: caught', ($d.Count -eq 1 -and $d[0] -like 'FailureActions:*missing'), ($d -join '; '))
$more = $base.Clone(); $more['DelayedAutostart'] = 'DWord:1'
$d = @(Compare-SvcSnapshot $a (New-Snap $more));       $rows += , @('C4 a value new after: caught', ($d.Count -eq 1 -and $d[0] -like 'DelayedAutostart:*'), ($d -join '; '))
$d = @(Compare-SvcSnapshot (New-Snap @{}) (New-Snap $base)); $rows += , @('C5 NULL CASE an empty record is never "as it was"', ($d.Count -ge 1), ($d -join '; '))
$d = @(Compare-SvcSnapshot $a $null);                  $rows += , @('C6 no service after: a difference', ($d.Count -ge 1), ($d -join '; '))
$mut = $fns['Compare-SvcSnapshot'] -replace '(?s)    foreach \(\$n in \$After\.Text\.Keys\) \{.*?\n    \}\r?\n', ''
if ($mut -eq $fns['Compare-SvcSnapshot']) { $rows += , @('C7 MUTANT applied', $false, 'the new-values loop was not found') }
else {
    Invoke-Expression $mut
    $d = @(Compare-SvcSnapshot $a (New-Snap $more))
    $rows += , @('C7 MUTANT a Compare blind to new values misses C4 (so C4 tests something)', ($d.Count -eq 0), ($d -join '; '))
    Invoke-Expression $fns['Compare-SvcSnapshot']
}

# W: how the script, the verb and the messages are wired.
$text = [IO.File]::ReadAllText($target)
$iSnap = $text.IndexOf('$before = Get-SvcSnapshot ''sshd''')
$iDism = $text.IndexOf('/Remove-Capability')
$rows += , @('W1 the record is made before the capability is removed', ($iSnap -gt 0 -and $iDism -gt $iSnap), "record at $iSnap, removal at $iDism")
$keep = @($ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.IfStatementAst] -and $n.Clauses[0].Item1.Extent.Text -eq '$keepMsi' -and
         $n.Clauses[0].Item2.Extent.Text -match 'Restore-SvcFromSnapshot' }, $true))
$exits = @()
if ($keep.Count -eq 1) {
    $exits = @($keep[0].FindAll({ param($n) $n -is [System.Management.Automation.Language.ExitStatementAst] }, $true) | ForEach-Object { $_.Pipeline.Extent.Text })
}
$last = $(if ($keep.Count -eq 1) { ($keep[0].Clauses[0].Item2.Statements | Select-Object -Last 1).Extent.Text } else { '' })
$rows += , @('W2 the keep path ends in exit 4, every other end in exit 5', ($keep.Count -eq 1 -and $last -eq 'exit 4' -and @($exits | Where-Object { $_ -ne '4' -and $_ -ne '5' }).Count -eq 0 -and @($exits | Where-Object { $_ -eq '4' }).Count -eq 1),
             "blocks $($keep.Count), last '$last', exits $($exits -join ',')")
$v = [IO.File]::ReadAllText($verb)
$rows += , @('W3 SSHSRVR: 4 -> 12991 and 5 -> 12990 on REMOVE',
             (($v -match "(?s)if rc = 4 and action = 'REMOVE' then\s*\r?\n\s*crt sysmsg\(12991\)") -and ($v -match "(?s)if rc = 5 and action = 'REMOVE' then\s*\r?\n\s*crt sysmsg\(12990\)")), 'not wired')
$m = @{}
foreach ($id in '12990', '12991') { $p = Join-Path $msgDir $id; $m[$id] = $(if (Test-Path -LiteralPath $p) { [IO.File]::ReadAllText($p) } else { '' }) }
$oneLine = @('12990', '12991' | Where-Object { $m[$_] -ne '' -and $m[$_] -notmatch "`r" -and $m[$_].TrimEnd("`n") -notmatch "`n" }).Count -eq 2
$rows += , @('W4 12990 and 12991: one line, no CR; 12990 names sc.exe privs and remote.ssh', ($oneLine -and $m['12990'] -match 'sc\.exe privs sshd' -and $m['12990'] -match 'remote\.ssh'), 'missing or wrong shape')
$rows += , @('W5 a capability removal with no restart exits 3', ($text -match '(?m)^if \(\$atOnce\) \{ exit 3 \}\r?$'), 'no "if ($atOnce) { exit 3 }"')
# 06 Dec 26 - clone round T (roundT-20261206.log): the restore made a Security subkey the MSI's service never had, and left
# FailureActions' pointer fields 0 where the MSI wrote 1.  The three changes, read in the functions that carry them.
$fnText = @{}
foreach ($f in @($ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $true))) { $fnText[$f.Name] = $f.Extent.Text }
$snapT = [string]$fnText['Get-SvcSnapshot']; $restT = [string]$fnText['Restore-SvcFromSnapshot']
$rows += , @('W6 the record names every subkey (round T: a Security subkey went unseen)',
             ($snapT -match 'Get-ChildItem -LiteralPath \$path -Recurse' -and $snapT -match "\`$text\['\(subkey\) ' \+ \`$rel\] = 'present'"), 'Get-SvcSnapshot does not list subkeys')
$iCmp = $restT.IndexOf('$sdNow -ceq $sd'); $iSet = $restT.IndexOf("@('sdset', 'sshd', `$sd)")
$rows += , @('W7 sdset only when the descriptor differs from the record', ($iCmp -gt 0 -and $iSet -gt $iCmp), "compare at $iCmp, sdset at $iSet")
$iConv = $restT.IndexOf('$same = ConvertFrom-FailureActions $nowFa'); $iWrite = $restT.IndexOf('-Name FailureActions -Type Binary -Value $was')
$rows += , @('W8 the recorded FailureActions bytes go back only after the same actions are read', ($iConv -gt 0 -and $iWrite -gt $iConv -and $restT -match '\$same\.Actions -ne \$fa\.Actions'), "check at $iConv, write at $iWrite")

$bad = 0
foreach ($row in $rows) {
    $ok = [bool]$row[1]
    if (-not $ok) { $bad++ }
    [Console]::Out.WriteLine(('  [{0}] {1}{2}' -f $(if ($ok) { 'PASS' } else { 'FAIL' }), $row[0], $(if ($ok) { '' } else { '   <- ' + $row[2] })))
}
if ($rows.Count -ne 18) { [Console]::Out.WriteLine("CANNOT RUN: expected 18 rows, made $($rows.Count)"); exit 2 }
[Console]::Out.WriteLine("test-removessh-units: $($rows.Count - $bad) of $($rows.Count) passed")
if ($bad) { exit 1 } else { exit 0 }
