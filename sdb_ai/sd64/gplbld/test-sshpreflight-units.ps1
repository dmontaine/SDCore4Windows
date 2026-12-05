# test-sshpreflight-units.ps1 - ssh-preflight.ps1 reads SD's own sshd_config blocks as SD's (RELEASE_1.1 316).
#
#   powershell -ExecutionPolicy Bypass -File test-sshpreflight-units.ps1
#
# Free tier: no install, no elevation, nothing outside a scratch folder it makes and removes.  It takes Get-Directives and the
# four marker assignments OUT OF ssh-preflight.ps1 by its syntax tree (the script itself reads the machine at top level, so it
# is not dot-sourced) and drives the function on fixture files:
#   P1 a stock file gives the stock directives
#   P2 stock + SD's ssh-only block gives the same list (the block is SD's)
#   P3 stock + remote administration's OPEN fence gives the same list (sit3 step 9 refused on exactly this fence)
#   P4 stock + the SHUT fence ("DenyUsers *") gives the same list (remote.sdsys off leaves it; only the uninstall removes it)
#   P5 CONTROL: a directive somebody else added outside both blocks is still seen
#   P6 CONTROL: a directive after the fence's END is still seen (the fence closes)
# and Select-SshDir, which folder's stock configuration is compared (RELEASE_1.1 399):
#   S1 both servers, the sshd service the MSI's: Program Files (ACEVM, 28 Nov)
#   S2 both servers, the sshd service the capability's: System32
#   S3 both, no sshd service: System32, the first, as before
#   S4 only the MSI's: Program Files     S5 neither: System32 (the one named)
#   S6 a service path in neither folder: the first present one
#   S7 MUTANT: the old "first folder that has sshd.exe" picks System32 for S1 and is caught
# and Get-ConfigCase, which arm reads the configuration (RELEASE_1.1 466):
#   L1 no sshd_config: none          L2 sshd_config and its stock copy: compare
#   L3 sshd_config, no stock copy, NO server here: leftover (a removed server's folder; Tier 1 clone 201, 4 Dec)
#   L4 sshd_config, no stock copy, a server here: nostock (still "cannot determine")
#   L5 MUTANT: the old arm, which never asked whether a server is here, gives nostock for L3 and is caught
# Exit 0 all pass, 1 a row failed, 2 could not run.
#
# START-HISTORY:
# 15 Nov 26  New (RELEASE_1.1 316): VM sit3 step 9, a reinstall over an install with remote administration opened, was refused
#            "configured by somebody" on remote administration's own fence.
# 28 Nov 26  S1-S7 (RELEASE_1.1 399): with the capability beside the OpenSSH MSI, the folder of the sshd that runs is compared.
# 04 Dec 26  L1-L5 (RELEASE_1.1 466): a removed server's leftover sshd_config is its own refusal, not "cannot determine".
# END-HISTORY

$ErrorActionPreference = 'Stop'
$target = Join-Path $PSScriptRoot 'ssh-preflight.ps1'
[Console]::Out.WriteLine("test-sshpreflight-units: reading $target")
if (-not (Test-Path -LiteralPath $target)) { [Console]::Out.WriteLine('CANNOT RUN: ssh-preflight.ps1 not found'); exit 2 }

$tok = $null; $err = $null
$ast = [System.Management.Automation.Language.Parser]::ParseFile($target, [ref]$tok, [ref]$err)
if ($err.Count -ne 0) { [Console]::Out.WriteLine("CANNOT RUN: ssh-preflight.ps1 has $($err.Count) parse errors"); exit 2 }

$fn = @($ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Get-Directives' }, $true))
$want = @('SdBegin', 'SdEnd', 'RadminBeginPrefix', 'RadminEnd', 'ListenBegin', 'ListenEnd', 'ListenOurs')
$assigns = @($ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.AssignmentStatementAst] -and
            $n.Left -is [System.Management.Automation.Language.VariableExpressionAst] -and
            $want -contains $n.Left.VariablePath.UserPath }, $false))
[Console]::Out.WriteLine("  found: Get-Directives x$($fn.Count); markers $(@($assigns | ForEach-Object { $_.Left.VariablePath.UserPath }) -join ',')")
if ($fn.Count -ne 1 -or $assigns.Count -ne $want.Count) { [Console]::Out.WriteLine('CANNOT RUN: Get-Directives or a marker assignment is missing'); exit 2 }

foreach ($a in $assigns) { Invoke-Expression $a.Extent.Text }
Invoke-Expression $fn[0].Extent.Text
$sel = @($ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Select-SshDir' }, $true))
[Console]::Out.WriteLine("  found: Select-SshDir x$($sel.Count)")
if ($sel.Count -ne 1) { [Console]::Out.WriteLine('CANNOT RUN: Select-SshDir is missing'); exit 2 }
Invoke-Expression $sel[0].Extent.Text
$cc = @($ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Get-ConfigCase' }, $true))
[Console]::Out.WriteLine("  found: Get-ConfigCase x$($cc.Count)")
if ($cc.Count -ne 1) { [Console]::Out.WriteLine('CANNOT RUN: Get-ConfigCase is missing'); exit 2 }
Invoke-Expression $cc[0].Extent.Text

$scratch = Join-Path ([IO.Path]::GetTempPath()) ('sshpreflight-units-' + [Guid]::NewGuid().ToString('N'))
$null = New-Item -ItemType Directory -Path $scratch
$stock = @('# comment', 'AuthorizedKeysFile	.ssh/authorized_keys', 'Subsystem	sftp	sftp-server.exe',
           'Match Group administrators', '       AuthorizedKeysFile __PROGRAMDATA__/ssh/administrators_authorized_keys')
$sdBlock = @($SdBegin, 'AllowGroups sdssh', 'Match Group sdsshonly', '    ForceCommand "C:\Program Files\SD\usr\bin\sd.exe"', $SdEnd)
$open = @(($RadminBeginPrefix + ' - remote-admin.ps1 writes this; do not edit within this fence ---'),
          'Match User sdradmin,acevm\sdradmin', '    AuthenticationMethods password', '    PasswordAuthentication yes',
          '    ForceCommand "C:\Program Files\SD\usr\bin\sd.exe"', $RadminEnd)
$shut = @(($RadminBeginPrefix + ' - remote-admin.ps1 writes this; do not edit within this fence ---'),
          'Match User sdradmin,acevm\sdradmin', '    DenyUsers *', $RadminEnd)

function Get-For([string]$name, [string[]]$lines) {
    $p = Join-Path $scratch $name
    [IO.File]::WriteAllLines($p, $lines)
    return ((Get-Directives $p) -join ' | ')
}
$rows = @()
try {
    $base = Get-For 'stock' $stock
    [Console]::Out.WriteLine("  stock directives: $base")
    $rows += , @('P1 a stock file gives its 4 directives', ((@(Get-Directives (Join-Path $scratch 'stock')).Count -eq 4)), $base)
    $r = Get-For 'sd' ($sdBlock + $stock);              $rows += , @('P2 SD''s ssh-only block is not counted', ($r -ceq $base), $r)
    $r = Get-For 'open' ($sdBlock + $open + $stock);    $rows += , @('P3 the OPEN remote administration fence is not counted', ($r -ceq $base), $r)
    $r = Get-For 'shut' ($sdBlock + $shut + $stock);    $rows += , @('P4 the SHUT remote administration fence is not counted', ($r -ceq $base), $r)
    $r = Get-For 'other' ($sdBlock + $shut + @('PermitRootLogin yes') + $stock)
    $rows += , @('P5 CONTROL a directive somebody else added outside both blocks is seen', ($r -match 'PermitRootLogin yes'), $r)
    $r = Get-For 'after' ($stock + $open + @('Match Group developers', '    ForceCommand none'))
    $rows += , @('P6 CONTROL a directive after the fence''s END is seen', (($r -match 'Match Group developers') -and ($r -match 'ForceCommand none')), $r)
    # 05 Dec 26 - RELEASE_1.1 468: the local-only listen block (allow-ssh-groups.ps1 writes it, and keeps it through an uninstall)
    $listen = @($ListenBegin, 'ListenAddress 127.0.0.1', 'ListenAddress ::1', $ListenEnd)
    $r = Get-For 'listen' ($sdBlock + $listen + $stock);  $rows += , @('P7 SD''s local-only listen block is not counted', ($r -ceq $base), $r)
    $r = Get-For 'listenonly' ($stock + $listen);         $rows += , @('P8 the block left alone after an uninstall is not counted', ($r -ceq $base), $r)
    $r = Get-For 'listenplus' ($sdBlock + @($ListenBegin, 'ListenAddress 127.0.0.1', 'ListenAddress 0.0.0.0', 'ListenAddress ::1', $ListenEnd) + $stock)
    $rows += , @('P9 CONTROL any other line inside the listen markers is seen', (($r -match 'ListenAddress 0\.0\.0\.0') -and ($r -notmatch '127\.0\.0\.1')), $r)
    # P10: the markers are allow-ssh-groups.ps1's, character for character (the writer and this reader must agree)
    $asgPath = Join-Path (Split-Path -Parent $target) 'allow-ssh-groups.ps1'
    $asgText = [IO.File]::ReadAllText($asgPath)
    $asgOk = ($asgText.Contains("`$listenBegin = '" + $ListenBegin + "'")) -and ($asgText -match ('\$listenEnd\s+= ''' + [regex]::Escape($ListenEnd) + ''''))
    $rows += , @('P10 the listen markers equal allow-ssh-groups.ps1''s $listenBegin / $listenEnd', $asgOk, $asgPath)
    # P11 MUTANT: Get-Directives without the listen arm (the code before 468) counts the block, as round M's reinstall met it
    $oldGd = $fn[0].Extent.Text -replace '(?m)^\s*if \(\$inListen -and \(\$ListenOurs -ceq \$d\)\) \{ continue \}\r?\n', ''
    if ($oldGd -eq $fn[0].Extent.Text) { $rows += , @('P11 MUTANT applied', $false, 'the listen line was not found to remove') }
    else {
        Invoke-Expression $oldGd
        $r = Get-For 'listenmut' ($stock + $listen)
        $rows += , @('P11 MUTANT without the listen arm the block is counted and caught', ($r -cne $base), $r)
        Invoke-Expression $fn[0].Extent.Text
    }

    $sys = 'C:\WINDOWS\System32\OpenSSH'; $pf = 'C:\Program Files\OpenSSH'; $dirs = @($sys, $pf)
    $r = Select-SshDir $dirs ($pf + '\sshd.exe') @($sys, $pf);  $rows += , @('S1 both, the service the MSI''s: Program Files', ($r -eq $pf), $r)
    $r = Select-SshDir $dirs ($sys + '\sshd.exe') @($sys, $pf); $rows += , @('S2 both, the service the capability''s: System32', ($r -eq $sys), $r)
    $r = Select-SshDir $dirs '' @($sys, $pf);                   $rows += , @('S3 both, no sshd service: System32 as before', ($r -eq $sys), $r)
    $r = Select-SshDir $dirs ($pf + '\sshd.exe') @($pf);        $rows += , @('S4 only the MSI''s: Program Files', ($r -eq $pf), $r)
    $r = Select-SshDir $dirs '' @();                            $rows += , @('S5 neither: System32, the one named', ($r -eq $sys), $r)
    $r = Select-SshDir $dirs 'C:\Other\sshd.exe' @($pf);        $rows += , @('S6 a service path in neither folder: the first present', ($r -eq $pf), $r)
    # S7: the selection this replaced - the first folder that has sshd.exe, the service ignored.
    $old = $sel[0].Extent.Text -replace '(?s)if \(\$ServiceImage\) \{.*?\n    \}\r?\n', ''
    if ($old -eq $sel[0].Extent.Text) { $rows += , @('S7 MUTANT applied', $false, 'the service branch was not found to remove') }
    else {
        Invoke-Expression $old
        $r = Select-SshDir $dirs ($pf + '\sshd.exe') @($sys, $pf)
        $rows += , @('S7 MUTANT the old first-folder choice gives System32 for S1 and is caught', ($r -ne $pf), $r)
        Invoke-Expression $sel[0].Extent.Text
    }

    $r = Get-ConfigCase $false $false 0;  $rows += , @('L1 no sshd_config: none', ($r -ceq 'none'), $r)
    $r = Get-ConfigCase $true $true 1;    $rows += , @('L2 sshd_config and its stock copy: compare', ($r -ceq 'compare'), $r)
    $r = Get-ConfigCase $true $false 0;   $rows += , @('L3 a removed server''s leftover sshd_config: leftover', ($r -ceq 'leftover'), $r)
    $r = Get-ConfigCase $true $false 1;   $rows += , @('L4 a server here without its stock copy: nostock', ($r -ceq 'nostock'), $r)
    # L5: the arm this replaced - a missing stock copy was always "cannot determine", whether or not a server was here.
    $oldCc = $cc[0].Extent.Text -replace '(?m)^\s*if \(\$ServersHere -eq 0\)\s*\{ return ''leftover'' \}\r?\n', ''
    if ($oldCc -eq $cc[0].Extent.Text) { $rows += , @('L5 MUTANT applied', $false, 'the leftover line was not found to remove') }
    else {
        Invoke-Expression $oldCc
        $r = Get-ConfigCase $true $false 0
        $rows += , @('L5 MUTANT the old arm gives nostock for L3 and is caught', ($r -ne 'leftover'), $r)
        Invoke-Expression $cc[0].Extent.Text
    }
} finally {
    Remove-Item -LiteralPath $scratch -Recurse -Force -ErrorAction SilentlyContinue
}

$bad = 0
foreach ($row in $rows) {
    $ok = [bool]$row[1]
    if (-not $ok) { $bad++ }
    [Console]::Out.WriteLine(('  [{0}] {1}{2}' -f $(if ($ok) { 'PASS' } else { 'FAIL' }), $row[0], $(if ($ok) { '' } else { '   <- ' + $row[2] })))
}
if ($rows.Count -ne 23) { [Console]::Out.WriteLine("CANNOT RUN: expected 23 rows, made $($rows.Count)"); exit 2 }
[Console]::Out.WriteLine("test-sshpreflight-units: $($rows.Count - $bad) of $($rows.Count) passed")
if ($bad) { exit 1 } else { exit 0 }
