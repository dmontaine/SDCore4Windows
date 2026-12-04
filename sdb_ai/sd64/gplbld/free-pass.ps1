# free-pass.ps1 - the full free tier's PASS MARKER: written by check-free-tier.ps1 after a full run, required by the push hook and by
# clone-witness.ps1 before a build, so the full tier has run on exactly the tree about to be pushed or installed.
#
#   . <gplbld>\free-pass.ps1
#   Get-SdTreeState                       -> a 16-hex hash of BOTH repositories' working trees as they would be committed
#   Write-SdFreePass $failed $logDir      -> writes %LOCALAPPDATA%\SD-verify\free-pass-<repository>.json
#   Test-SdFreePass                       -> @(ok, reason)   (prints nothing; the caller prints the reason)
#   powershell -File free-pass.ps1 -Check -> prints the reason and exits 0 (a pass for this state) or 1
#
# 04 Dec 26 - New (owner, 4 Dec: shorten testing; Fable's condition on the change-selected tier: the full tier still runs before any
# push and any clone build).  THE STATE IS THE TREE THE WORKING COPY WOULD COMMIT, not HEAD: git read-tree HEAD into a TEMPORARY
# index, git add -A, git write-tree.  The real index is never touched.  So a full pass taken before a commit still matches after it
# (the commit makes that tree), and any edit after the pass does not.  Both repositories, because their guards read each other.
#
# KNOWN RED: a guard that fails on every run for a reason held by an open table row.  A pass with exactly those failures is a pass;
# any other failure is not.  A row closing takes its line out of this list.

param([switch]$Check)

$script:FpKnownRed = @{
    # 04 Dec 26: empty - RELEASE_1.1 396 closed (test-sysdirlock skips an unreadable tree out loud).
}
$script:FpGplbld   = $PSScriptRoot
$script:FpRepoRoot = Split-Path -Parent (Split-Path -Parent (Split-Path -Parent $PSScriptRoot))
$script:FpProduct  = Split-Path -Leaf $script:FpRepoRoot
$script:FpProjDir  = Split-Path -Parent $script:FpRepoRoot

function Get-SdTreeState {
    $parts = foreach ($name in @('SDCore4Windows', 'SDCore4WindowsSolo')) {
        $r = Join-Path $script:FpProjDir $name
        if (-not (Test-Path -LiteralPath (Join-Path $r '.git'))) { $name + ' none'; continue }
        $idx = Join-Path ([IO.Path]::GetTempPath()) ('fp-index-' + [guid]::NewGuid().ToString('N'))
        $keep = $env:GIT_INDEX_FILE
        try {
            $env:GIT_INDEX_FILE = $idx
            $null = & git -C $r read-tree HEAD 2>$null
            $null = & git -C $r add -A 2>$null
            $tree = (& git -C $r write-tree 2>$null | Select-Object -First 1)
        } finally {
            if ($null -eq $keep) { Remove-Item Env:\GIT_INDEX_FILE -ErrorAction SilentlyContinue } else { $env:GIT_INDEX_FILE = $keep }
            Remove-Item -LiteralPath $idx -Force -ErrorAction SilentlyContinue
        }
        $name + ' ' + $tree
    }
    $bytes = [Text.Encoding]::UTF8.GetBytes(($parts -join "`n"))
    return ([BitConverter]::ToString([Security.Cryptography.SHA256]::Create().ComputeHash($bytes))).Replace('-', '').Substring(0, 16)
}

function Get-SdFreePassPath([string] $Product = $script:FpProduct) {
    return (Join-Path $env:LOCALAPPDATA ('SD-verify\free-pass-' + $Product + '.json'))
}

function Write-SdFreePass([string[]] $Failed, [string] $LogDir) {
    $state = Get-SdTreeState
    $p = Get-SdFreePassPath
    @{ product = $script:FpProduct; state = $state; failed = @($Failed); time = (Get-Date -Format s); log = $LogDir } |
        ConvertTo-Json | Set-Content -LiteralPath $p -Encoding ASCII
    return @($p, $state)
}

# @(ok, reason) for ONE product's marker against the trees as they are now.
function Test-SdFreePass([string] $Product = $script:FpProduct) {
    $p = Get-SdFreePassPath $Product
    if (-not (Test-Path -LiteralPath $p)) { return @($false, ('no full free-tier pass for ' + $Product + ' (' + $p + ')')) }
    try { $m = Get-Content -LiteralPath $p -Raw | ConvertFrom-Json } catch { return @($false, ('unreadable marker ' + $p)) }
    $now = Get-SdTreeState
    if ($m.state -ne $now) { return @($false, ('the last full free tier of ' + $Product + ' (' + $m.time + ', state ' + $m.state + ') was on another tree; now ' + $now)) }
    $unknown = @(@($m.failed) | Where-Object { $_ -and -not $script:FpKnownRed.ContainsKey($_) })
    if ($unknown.Count -gt 0) { return @($false, ('the full free tier of ' + $Product + ' at ' + $m.time + ' failed: ' + ($unknown -join ', '))) }
    $known = @(@($m.failed) | Where-Object { $_ }) | ForEach-Object { $_ + ' = ' + $script:FpKnownRed[$_] }
    return @($true, ('full free tier of ' + $Product + ' passed on this tree at ' + $m.time + ' (state ' + $now + ')' +
                     $(if ($known) { '; known red: ' + ($known -join '; ') } else { '' })))
}

if ($Check) {
    $ok = $true
    foreach ($prod in @('SDCore4Windows', 'SDCore4WindowsSolo')) {
        $r = Test-SdFreePass $prod
        Write-Output ('free-pass: ' + $r[1])
        if (-not $r[0]) { $ok = $false }
    }
    if ($ok) { exit 0 } else { exit 1 }
}
