# witness-vm-console-seat.ps1 - SD's own full-screen pages in a CLASSIC CONSOLE, driven by keys and read from the screen, run AS
# THE ACCOUNT THAT STARTS IT (on the clone: SDSYS, by the seat task witness-vm-console.ps1 registers).  RELEASE_1.1 424, 456.
#
#   powershell -ExecutionPolicy Bypass -File witness-vm-console-seat.ps1 -Config <json>
#
# The JSON (written by witness-vm-console.ps1): SdExe, Report, Sections ("dbg424,del456", or "probe"), Account (the USER account
# whose programs the page reaches), Mark (the line the IDE marks), Mark2 (the line the debugger marks).
#
# WHAT IT DOES.  Prints, in the report, the identity and the two token facts it ran with (as sdsys-seat's SEAT line), the largest
# console window the session's font and display allow, then starts conhost.exe "<SdExe>" - a classic window, the kind a person
# gets - finds sd.exe (conhost's child) and goes through a fixed list of steps.  A step types its keys (witness-vm-conio.ps1 -Mode
# keys, through witness-vm-uilib.ps1 Send-ConKeys) and waits for its anchor on the VISIBLE WINDOW (-Mode screen); a step's stop
# text ends it at once as a failure.  EVERY step writes the keys it sent, what conio said, its verdict and the window as read.
# The first failed step ends the list; what follows tries to leave SD by its own keys before anything is killed.
#
# ANCHORS ARE FROM SOURCE (design-console-424-20261205.md, Opus review 5 Dec 26): tool_entries:1823 "<n> hit(s) in <m> accounts",
# 1840 "the programs", 1555 "deleted <id> from"; messages 12724 "Breakpoint set at line %1", 12062 "Breakpoints (module.line): %1",
# 12958 "Delete this record?"; debug:1642 "<program>, Line <n>"; the debugger's "Autos" pane title (debug:900), which the IDE lacks.
# STOP TEXTS: 12202 / 12607 "needs a window of at least" (the page or the debugger would not be the full screen), 12722 "breakpoints
# were not applied" (the IDE's and the child's paths differ), 1130 "Illegal call name", 12063 "No breakpoints are set".
#
# Section "probe" (for this computer, as an ordinary user): sign-on, WHO, the window size, TOOL.ENTRIES refused - the driver's own
# mechanics on the real sd.exe, with no fixture and no SDSYS.
#
# NOT SHIPPED.  assert-current exempts every witness- script stage.py and sd.iss do not name.
# START-HISTORY:
# 05 Dec 26  New (RELEASE_1.1 424 D1, 456 page D).
# 05 Dec 26  The leave ladder reads the last non-blank line first (round O: an old "Press Enter to return" above the prompt).
# END-HISTORY

param([string]$Config = '')

$ErrorActionPreference = 'Stop'
$u8 = New-Object Text.UTF8Encoding($false)
if ($Config -eq '' -or -not (Test-Path -LiteralPath $Config)) { Write-Host "witness-vm-console-seat: REFUSED - no config ($Config)"; exit 2 }
$cfg = Get-Content -LiteralPath $Config -Raw | ConvertFrom-Json
$report = [string]$cfg.Report
if ($report -eq '') { Write-Host 'witness-vm-console-seat: REFUSED - the config names no report'; exit 2 }
$part = $report + '.part'
[IO.File]::WriteAllText($part, '', $u8)
function Rep([string]$Line) { [IO.File]::AppendAllText($part, ($Line + "`n"), $u8) }
function RepScreen([string]$Text) { foreach ($l in ($Text -split "`r?`n")) { Rep ('| ' + $l.TrimEnd()) } }

$id = [Security.Principal.WindowsIdentity]::GetCurrent()
$pr = New-Object Security.Principal.WindowsPrincipal($id)
Rep ('SEAT identity=' + $id.Name + ' admin=' + $pr.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator) +
     ' interactive=' + $pr.IsInRole((New-Object Security.Principal.SecurityIdentifier('S-1-5-4'))) + ' session=' + (Get-Process -Id $PID).SessionId)
$sections = @(([string]$cfg.Sections) -split ',' | Where-Object { $_ -ne '' })
$acct = [string]$cfg.Account
$mark = [int]$cfg.Mark; $mark2 = [int]$cfg.Mark2
Rep ('CONFIG sd=' + $cfg.SdExe + ' sections=' + ($sections -join ',') + ' account=' + $acct + ' mark=' + $mark + ' mark2=' + $mark2)
if ($sections.Count -eq 0) { Rep 'REFUSED: no sections'; Rep 'ENDOFCONSOLE'; Move-Item -LiteralPath $part -Destination $report -Force; exit 2 }
if (($sections -contains 'dbg424' -or $sections -contains 'del456') -and ($acct -notmatch '^[a-z][a-z0-9]{2,19}$' -or $mark -lt 2 -or $mark2 -le $mark)) {
    Rep 'REFUSED: dbg424/del456 need a lower-case account name and Mark2 > Mark >= 2'; Rep 'ENDOFCONSOLE'; Move-Item -LiteralPath $part -Destination $report -Force; exit 2
}

# The largest window this session's console font and display allow (conhost caps SD's grow_console_window there: win32vt.c 168-260).
# Read on THIS process's own console, which has the same per-user defaults as the one about to be made.
if (-not ('SdCon.Big' -as [type])) {
    Add-Type -Namespace SdCon -Name Big -MemberDefinition @'
[System.Runtime.InteropServices.StructLayout(System.Runtime.InteropServices.LayoutKind.Sequential)] public struct COORD { public short X; public short Y; }
[System.Runtime.InteropServices.DllImport("kernel32.dll", SetLastError = true, CharSet = System.Runtime.InteropServices.CharSet.Unicode)]
public static extern System.IntPtr CreateFileW(string n, uint a, uint s, System.IntPtr sa, uint c, uint f, System.IntPtr t);
[System.Runtime.InteropServices.DllImport("kernel32.dll", SetLastError = true)] public static extern COORD GetLargestConsoleWindowSize(System.IntPtr h);
[System.Runtime.InteropServices.DllImport("kernel32.dll")] public static extern bool CloseHandle(System.IntPtr h);
'@
}
# 5 Dec 26 (the first exercise on this computer): 0xC0000000 is a NEGATIVE Int32 in PowerShell 5.1 and CreateFileW's uint refused
# it, before any report line was written; GENERIC_READ|GENERIC_WRITE is given as a uint, and a failure here is reported, not thrown.
$big = New-Object SdCon.Big+COORD
try {
    $h = [SdCon.Big]::CreateFileW('CONOUT$', [uint32]3221225472, 3, [IntPtr]::Zero, 3, 0, [IntPtr]::Zero)
    $big = [SdCon.Big]::GetLargestConsoleWindowSize($h)
    if ($h -ne [IntPtr]::new(-1)) { $null = [SdCon.Big]::CloseHandle($h) }
} catch { Rep ('LARGEST not read: ' + $_.Exception.Message) }
Rep ('LARGEST ' + $big.X + 'x' + $big.Y + ' (this session''s console font and display; 0x0 = not read)')
if ($big.X -gt 0 -and ($big.X -lt 140 -or $big.Y -lt 43) -and -not [bool]$cfg.AllowFont) {
    Rep 'FONT not changed: the config does not allow it (AllowFont is for the clone only); the window will be measured as it comes'
} elseif ($big.X -gt 0 -and ($big.X -lt 140 -or $big.Y -lt 43)) {
    # Too small for SD's full screen: a smaller font for this account's consoles (HKCU, the account the task runs as; a throwaway
    # clone).  Said in the report, so no run reads as if it had the default.
    $ck = 'HKCU:\Console'
    if (-not (Test-Path $ck)) { $null = New-Item -Path $ck -Force }
    Set-ItemProperty $ck -Name FaceName -Value 'Consolas'
    Set-ItemProperty $ck -Name FontSize -Value 0x000C0000 -Type DWord
    Rep ('FONT set: HKCU\Console FaceName Consolas, FontSize 12 (the largest window was under 140x43)')
}

. (Join-Path $PSScriptRoot 'witness-vm-uilib.ps1')
$sdExe = [string]$cfg.SdExe
if (-not (Test-Path -LiteralPath $sdExe)) { Rep ('REFUSED: no ' + $sdExe); Rep 'ENDOFCONSOLE'; Move-Item -LiteralPath $part -Destination $report -Force; exit 2 }
$conhost = Start-Process -FilePath (Join-Path $env:SystemRoot 'System32\conhost.exe') -ArgumentList ('"' + $sdExe + '"') -PassThru
$sdp = $null
for ($i = 0; $i -lt 80 -and $null -eq $sdp; $i++) {
    Start-Sleep -Milliseconds 250
    $sdp = Get-CimInstance Win32_Process -Filter ("ParentProcessId=" + $conhost.Id + " AND Name='sd.exe'") | Select-Object -First 1
}
if ($null -eq $sdp) { Rep ('REFUSED: conhost ' + $conhost.Id + ' started no sd.exe in 20 s'); try { Stop-Process -Id $conhost.Id -Force } catch { }; Rep 'ENDOFCONSOLE'; Move-Item -LiteralPath $part -Destination $report -Force; exit 2 }
$sdPid = [int]$sdp.ProcessId
Rep ('STARTED conhost ' + $conhost.Id + ', sd.exe ' + $sdPid + ': ' + $sdp.CommandLine)

# 5 Dec 26 (the exercise on this computer, SD's service not running): sd.exe said "SD has not been started" and "SD stopped - the
# reason is shown above" and the sign-on waited out its 90 s; both are stop texts now.
$common = 'needs a window of at least|Illegal call name|breakpoints were not applied|breakpoints were not handed|SD has not been started|SD stopped - the reason'
$promptRe = '(?m)^[^\r\n]{0,30}[:>]\s*$'          # a command prompt: a short line ending ':' or '>' (measured by the probe section)
$script:failed = ''
$script:results = @()
# One step: keys (may be empty: only wait), then wait for $Match on the window (and $Absent NOT on it); $Stop or the common stop
# texts end it as a failure.  Writes everything to the report.  Returns $true on the anchor.
function Step([string]$Name, [string]$Keys, [string]$Match, [string]$Stop = '', [int]$Timeout = 60, [string]$Absent = '', [bool]$Decisive = $true) {
    if ($script:failed -ne '') { return $false }
    Rep ''
    Rep ('STEP ' + $Name + ' keys=' + $(if ($Keys) { $Keys } else { '(none)' }) + ' match=/' + $Match + '/' + $(if ($Absent) { ' absent=/' + $Absent + '/' } else { '' }))
    if ($Keys -ne '') {
        $k = Send-ConKeys $sdPid $Keys
        Rep ('  conio: ' + $(if ($k.Ok) { $k.Text.Trim() } else { 'FAILED ' + $k.Why }))
        if (-not $k.Ok) { $script:failed = $Name; Rep ('RESULT ' + $Name + ' FAIL keys not sent'); return $false }
    }
    $stopAll = $(if ($Stop) { $Stop + '|' + $common } else { $common })
    $until = (Get-Date).AddSeconds($Timeout)
    $ok = $false; $why = ''; $text = ''
    do {
        $r = Read-ConScreen $sdPid
        if (-not $r.Ok) { $why = 'the screen could not be read: ' + $r.Why; $text = $r.Text; break }
        $text = $r.Text
        if ($text -match $stopAll) { $why = 'the screen shows /' + $Matches[0] + '/'; break }
        if ($text -match $Match -and ($Absent -eq '' -or $text -notmatch $Absent)) { $ok = $true; break }
        Start-Sleep -Milliseconds 700
    } while ((Get-Date) -lt $until)
    if (-not $ok -and $why -eq '') { $why = '/' + $Match + '/' + $(if ($Absent) { ' without /' + $Absent + '/' } else { '' }) + ' not on the window after ' + $Timeout + ' s' }
    Rep ('RESULT ' + $Name + ' ' + $(if ($ok) { 'OK' } else { 'FAIL ' + $why }) + $(if ($Decisive) { '' } else { ' (corroborating)' }))
    RepScreen $text
    $script:results += [pscustomobject]@{ Name = $Name; Ok = $ok; Decisive = $Decisive }
    if (-not $ok -and $Decisive) { $script:failed = $Name }
    return $ok
}

try {
    # Sign-on.  SDSYS starts at the TCL prompt ':' (cproc:464): home_entry:58 returns at once for the administrator, so the home
    # screen never opens for it (Opus review 5 Dec; the Alt-T branch is gone - conio has no Alt-letter either).  The home screen on
    # the window ends the step as a failure.  The probe section (an ordinary user here) may be shown it, and only records it.
    if ($sections -contains 'probe') { $null = Step 'signon' '' ('(?i)\bTerminal\b|' + $promptRe) '' 90 }
    else { $null = Step 'signon' '' $promptRe '' 90 '(?i)\bTerminal\b' }
    # WHO prints "<user number> <account>" (cproc:2789): the account must be SDSYS
    $whoRe = $(if ($sections -contains 'probe') { '(?m)^\s*\d+ \S+' } else { '(?im)^\s*\d+ sdsys\b' })
    $null = Step 'who' 'WHO{ENTER}' $whoRe 'is not in your VOC' 30
    $w = Read-ConScreen $sdPid
    $cols = 0; $rows = 0
    if ($w.Text -match '^WINDOW (\d+)x(\d+)') { $cols = [int]$Matches[1]; $rows = [int]$Matches[2] }
    Rep ('WINDOW ' + $cols + 'x' + $rows + ' (SD wants 140x43)')
    if ($script:failed -eq '' -and ($cols -lt 140 -or $rows -lt 43)) { $script:failed = 'window'; Rep ('RESULT window FAIL ' + $cols + 'x' + $rows + ' is under 140x43') }
    elseif ($script:failed -eq '') { Rep 'RESULT window OK'; $script:results += [pscustomobject]@{ Name = 'window'; Ok = $true; Decisive = $true } }

    if ($sections -contains 'probe') {
        # This computer, an ordinary user: the page refuses anyone but the administrator (tool_entries:91), so the refusal or a
        # "not in your VOC" is the expected end; the driver's keys and reads were what was exercised.
        $null = Step 'page-refused' 'TOOL.ENTRIES{ENTER}' '(?i)administrator|not in your VOC|E edit, N new, D delete' '' 30
    }
    if ($sections -contains 'dbg424' -or $sections -contains 'del456') {
        $null = Step 'page' 'TOOL.ENTRIES{ENTER}' 'E edit, N new, D delete' '(?i)not in your VOC|administrator privileges' 60
        $null = Step 'kind-dict' 'K' 'the dictionary items' '' 30
        $null = Step 'kind-programs' 'K' 'the programs' '' 30
    }
    if ($sections -contains 'dbg424') {
        $null = Step 'find-box' 'F' 'Part of a program id' '' 20
        # A hit row is "<account> <file> [>] <id> <built> ..." (tool_entries:703, 715): anchored on the ROW and the count, so the status
        # line of an earlier find cannot pass it.
        $null = Step 'find' 'zdbg424{ENTER}' ('(?is)' + $acct + '\s+bp\s+>?\s*zdbg424\b.*\b1 hit in \d+ accounts') '\b0 hits in' 120
        $null = Step 'ide' 'E' 'ZD3' '(?i)refused|does not handle' 90 'Autos'
        $down = ('{DOWN}' * ($mark - 1))
        $null = Step 'mark' ($down + '{SHIFT-F7}') ('Breakpoint set at line ' + $mark + '\b') '' 20
        # In the full screen the stop is in the debugger's bar: "<program> : <line>.<sub>" (debug:1652-1655); "<program>, Line <n>"
        # is line mode's only (debug:1640-1644).  A stop at line 1 means the IDE's marks did not reach the child.
        $at = '(?i)zdbg424 : '
        $null = Step 'debug' '{F7}' ($at + $mark + '\b') ($at + '1\b|Error \d+') 180
        $null = Step 'brk-list' 'BRK{ENTER}' ('Breakpoints \(module\.line\):[^\r\n]*\b\d+\.' + $mark + '\b') 'No breakpoints are set' 20 '' $false
        $null = Step 'brk-set' ('BRK ' + $mark2 + '{ENTER}BRK{ENTER}') ('Breakpoints \(module\.line\):[^\r\n]*\b\d+\.' + $mark2 + '\b') '' 20
        $null = Step 'run-to-mark2' '{F9}' ($at + $mark2 + '\b') '' 60
        # The run ends and the IDE asks for Return before it draws itself (ide:3983, retake.screen 4158-4160, message 12228)
        $null = Step 'run-to-end' '{F9}' 'Press Return to go back to the IDE' '' 90 'Autos'
        $null = Step 'ide-back' '{ENTER}' 'ZD3' '' 60 'Press Return to go back|Autos'
        # The marks round trip: the debugger's mark came back to the IDE (bk.take), so the second F7 stops at the IDE's mark and
        # then at the debugger's - which only the round trip can explain.
        $null = Step 'debug-again' '{F7}' ($at + $mark + '\b') ($at + '1\b|Error \d+') 180
        $null = Step 'marks-back' '{F9}' ($at + $mark2 + '\b') '' 60
        $null = Step 'run-to-end-2' '{F9}' 'Press Return to go back to the IDE' '' 90 'Autos'
        $null = Step 'ide-back-2' '{ENTER}' 'ZD3' '' 60 'Press Return to go back|Autos'
        # The IDE quits; the page asks for Enter before it draws itself (tool_entries retake.page, message 12870)
        $null = Step 'ide-leave' '{CTRL-Q}' 'Press Enter to return' '(?i)has changes\.  Save them' 60
        $null = Step 'page-back' '{ENTER}' 'E edit, N new, D delete' '' 60 'Press Enter to return'
    }
    if ($sections -contains 'del456') {
        $null = Step 'find-box-456' 'F' 'Part of a program id' '' 20
        $null = Step 'find-456' 'zdel456{ENTER}' ('(?is)' + $acct + '\s+bp\s+>?\s*zdel456\b.*\b1 hit in \d+ accounts') '\b0 hits in' 120
        $null = Step 'delete-box' 'D' 'Delete this record\?' '' 30
        $null = Step 'delete' 'r' 'deleted zdel456 from' 'was not deleted|is locked by|any more' 60
    }
    if ($sections -contains 'dbg424' -or $sections -contains 'del456') {
        $null = Step 'page-leave' '{CTRL-Q}' $promptRe '' 30 'E edit, N new, D delete'
    }
} catch {
    Rep ('THREW ' + $_.Exception.Message)
    if ($script:failed -eq '') { $script:failed = 'threw' }
} finally {
    Rep ''
    # LEAVING SD BY ITS OWN KEYS, never by killing it (a killed session can hold SD's SHORT_CODE semaphore and wedge the caller's
    # cleanup through the seat; memory sd-wedge-shortcode-semaphore).  Up to 12 times: read the window, press the key for what is on
    # it (Opus review 5 Dec: a blind ladder typed F3 and Ctrl-Q into the two "press Return" inputs and then killed sd.exe).
    $gone = $false
    for ($i = 1; $i -le 12 -and -not $gone; $i++) {
        $gone = ($null -eq (Get-Process -Id $sdPid -ErrorAction SilentlyContinue))
        if ($gone) { break }
        $cur = Read-ConScreen $sdPid
        $t = [string]$cur.Text
        $key = 'OFF{ENTER}'; $what = 'a prompt (or nothing known)'
        # the LAST non-blank line decides first: old text above it stays on the main screen (round O: a "Press Enter to return" left
        # above ten ':' prompts took {ENTER} twelve times and sd.exe was left running)
        $lastL = [string](@($t -split "`r?`n" | Where-Object { $_.Trim() -ne '' }) | Select-Object -Last 1)
        # the full-screen boxes first (Opus review: one ending in a short line with ':' would otherwise be taken for the prompt)
        if ($t -match '(?i)has changes\.  Save them') { $key = '{RIGHT}{ENTER}'; $what = 'the unsaved-tab box (Save,Discard,Cancel): Discard' }
        elseif ($t -match 'Delete this record\?') { $key = '{ESC}'; $what = 'the delete box: Cancel' }
        elseif ($t -match 'Autos' -and $lastL -notmatch 'Press Return to go back') { $key = '{F3}'; $what = 'the debugger: Stop' }
        elseif ($lastL -match '^[^\r\n]{0,30}:\s*$') { $key = 'OFF{ENTER}'; $what = 'the prompt' }
        elseif ($lastL -match 'Press Return to go back|Press Enter to return|SD stopped - the reason') { $key = '{ENTER}'; $what = 'a "press Return" input' }
        elseif ($t -match 'Press Return to go back|Press Enter to return|SD stopped - the reason') { $key = '{ENTER}'; $what = 'a "press Return" input (not on the last line)' }
        elseif ($t -match 'E edit, N new, D delete' -or $t -match 'ZD3') { $key = '{CTRL-Q}'; $what = 'the page or the IDE: leave' }
        if (-not $cur.Ok) { $what = 'an unreadable window (' + $cur.Why + ')' }
        Rep ('LEAVE ' + $i + ': ' + $what + ' -> ' + $key)
        try { $null = Send-ConKeys $sdPid $key } catch { Rep ('  keys not sent: ' + $_.Exception.Message) }
        for ($j = 0; $j -lt 5 -and -not $gone; $j++) { Start-Sleep -Seconds 1; $gone = ($null -eq (Get-Process -Id $sdPid -ErrorAction SilentlyContinue)) }
    }
    if (-not $gone) {
        $last = Read-ConScreen $sdPid
        Rep 'LEFT RUNNING: sd.exe did not end by its own keys; it is NOT killed.  Its last window:'; RepScreen $last.Text
        if ($script:failed -eq '') { $script:failed = 'leave' }
    } else {
        Rep ('ENDED sd.exe ' + $sdPid + ' by its own keys')
        try { if (-not $conhost.HasExited) { Stop-Process -Id $conhost.Id -Force } } catch { }
    }
    $okN = @($script:results | Where-Object { $_.Ok }).Count
    Rep ('SUMMARY steps=' + $script:results.Count + ' ok=' + $okN + ' failed=' + $(if ($script:failed) { $script:failed } else { '(none)' }))
    Rep 'ENDOFCONSOLE'
    Move-Item -LiteralPath $part -Destination $report -Force
}
exit $(if ($script:failed) { 1 } else { 0 })
