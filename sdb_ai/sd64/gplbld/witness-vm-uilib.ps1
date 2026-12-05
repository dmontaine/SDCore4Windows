# witness-vm-uilib.ps1 - drive a Windows installer's screens with nobody at them, and keep what they said: UI Automation for the
# wizard, task dialogs and message boxes, the console API for a PowerShell window's prompts, and a screenshot of every screen.
# Dot-sourced by witness-vm-ui.ps1 after witness-vm-lib.ps1 (Write-Wit, Write-WitRaw).  Defines functions; runs nothing.
#
# WHY.  The owner, 5 Dec 2026 ("both"): the rows that need someone at a screen (RELEASE_1.1 433, 434, 440, 450, SOLO 96) are to be
# witnessed on a clone with nobody at it.  An Inno wizard, its TaskDialogMsgBox and MsgBox are ordinary Win32 windows, which UI
# Automation reads (every element's Name) and presses (InvokePattern); finish-install.ps1 asks in a console window, which another
# process can read (ReadConsoleOutputCharacter) and type into (WriteConsoleInput) after AttachConsole - so no keystroke depends on
# which window has the focus, and no password is sent through the clipboard or a command line.
#
# WHAT IT PROVES, AND WHAT IT CANNOT.  Every screen the driver acts on is logged as UI Automation saw it (each element's control
# type and Name) and saved as a PNG beside the log; the verdicts read the logged text, and a person can look at the PNGs.  Text
# drawn by a control that does not report it to UI Automation is in the PNG only: such a check is NOT-MEASURED by the text, never
# passed.  A screen no rule answers is logged, shot, and left: the driver stops and says so.  A caller's generic rule (any
# message box's OK, any page's Next) presses what it matches, and that screen is logged and shot like any other.
#
# THE CONSOLE.  A process has one console, so reading or typing another window's console is done in a short-lived child PowerShell
# (Invoke-ConIo) that frees its own, attaches to the target's, does the one thing and exits.  What it types arrives on its stdin
# (a pipe), never on its command line; what it reads comes back on its stdout.  A secret typed is never written to the log: the
# screen read back shows Read-Host's stars.
#
# START-HISTORY:
# 05 Dec 26  New, for the owner's "both" (screen driving and the debugger driver).  Not run on a clone.
# 05 Dec 26  Opus pre-run review: Optional console entries (check-install's "Press any key to continue."); the console's text kept
#            on a stuck or timed-out run; only a console started by this run is answered.
# 05 Dec 26  Opus re-review: every buffer a Clear-Host replaced is kept (B-A); an answer that cannot be typed stops the run (N-b).
#            Delta review: the start time is taken before the start, console hosts are never the target, failed reads are said.
# 05 Dec 26  Send-ConKeys, Read-ConScreen, Wait-ConScreen: a full-screen program at SD's own window (RELEASE_1.1 424, 456).
# END-HISTORY

Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes, System.Drawing, System.Windows.Forms

if (-not ('SdUi.Native' -as [type])) {
    Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
using System.Text;
namespace SdUi {
    public static class Native {
        [DllImport("user32.dll")] public static extern IntPtr SendMessage(IntPtr h, int msg, IntPtr w, string l);
        [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
        [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
        public const int WM_SETTEXT = 0x000C;
    }
}
'@
}

$script:UiShotDir = ''
$script:UiShotNo = 0
$script:UiConIo = Join-Path $PSScriptRoot 'witness-vm-conio.ps1'

function Set-UiShotDir([string]$Dir) {
    if (-not (Test-Path -LiteralPath $Dir)) { $null = New-Item -ItemType Directory -Path $Dir -Force }
    $script:UiShotDir = $Dir; $script:UiShotNo = 0
}

# Saves the whole screen as a PNG in the shot folder.  Returns its path ('' if it could not).
function Save-UiShot([string]$Tag) {
    if ($script:UiShotDir -eq '') { return '' }
    $script:UiShotNo++
    $p = Join-Path $script:UiShotDir (('{0:d3}-' -f $script:UiShotNo) + ($Tag -replace '[^A-Za-z0-9-]', '_') + '.png')
    try {
        $b = [System.Windows.Forms.SystemInformation]::VirtualScreen
        $bmp = New-Object System.Drawing.Bitmap($b.Width, $b.Height)
        $g = [System.Drawing.Graphics]::FromImage($bmp)
        $g.CopyFromScreen($b.Left, $b.Top, 0, 0, $bmp.Size)
        $bmp.Save($p, [System.Drawing.Imaging.ImageFormat]::Png)
        $g.Dispose(); $bmp.Dispose()
        return $p
    } catch { return '' }
}

# The visible top-level windows of the given process ids, as AutomationElements.
function Get-UiWindows([int[]]$Pids) {
    $root = [System.Windows.Automation.AutomationElement]::RootElement
    $all = $root.FindAll([System.Windows.Automation.TreeScope]::Children, [System.Windows.Automation.Condition]::TrueCondition)
    $out = @()
    foreach ($w in $all) {
        try {
            if ($Pids -contains $w.Current.ProcessId -and -not $w.Current.IsOffscreen) { $out += $w }
        } catch { }
    }
    return $out
}

# Every element under a window that reports a Name, one line each: "<type> <name>" with a check box's or radio button's state.
# This is the text the verdicts read.
function Get-UiText($Win) {
    $lines = New-Object System.Collections.Generic.List[string]
    try { $lines.Add('window [' + $Win.Current.ClassName + '] ' + $Win.Current.Name) } catch { return '' }
    $els = $Win.FindAll([System.Windows.Automation.TreeScope]::Descendants, [System.Windows.Automation.Condition]::TrueCondition)
    foreach ($e in $els) {
        try {
            $n = [string]$e.Current.Name
            $t = $e.Current.ControlType.ProgrammaticName -replace '^ControlType\.', ''
            if ($t -eq 'Edit') {
                $pw = $e.Current.IsPassword
                $v = ''
                if (-not $pw) { try { $v = [string]$e.GetCurrentPattern([System.Windows.Automation.ValuePattern]::Pattern).Current.Value } catch { } }
                $lines.Add('  Edit ' + $n + $(if ($pw) { ' (password box)' } else { ' = ' + $v }))
                continue
            }
            if ([string]::IsNullOrWhiteSpace($n)) { continue }
            $state = ''
            try { $state = ' [' + $e.GetCurrentPattern([System.Windows.Automation.TogglePattern]::Pattern).Current.ToggleState + ']' } catch { }
            if ($state -eq '') { try { $state = $(if ($e.GetCurrentPattern([System.Windows.Automation.SelectionItemPattern]::Pattern).Current.IsSelected) { ' [selected]' } else { ' [not selected]' }) } catch { } }
            $lines.Add('  ' + $t + ' ' + ($n -replace "`r?`n", ' / ') + $state)
        } catch { }
    }
    return ($lines -join "`n")
}

function Find-UiElement($Win, [string]$TypeName, [string]$NameRe) {
    $els = $Win.FindAll([System.Windows.Automation.TreeScope]::Descendants, [System.Windows.Automation.Condition]::TrueCondition)
    foreach ($e in $els) {
        try {
            $t = $e.Current.ControlType.ProgrammaticName -replace '^ControlType\.', ''
            if ($t -eq $TypeName -and ([string]$e.Current.Name -replace '&', '') -match $NameRe -and $e.Current.IsEnabled) { return $e }
        } catch { }
    }
    return $null
}

# Presses the enabled button whose name (without "&") matches.  Returns $true if one was pressed.
function Invoke-UiButton($Win, [string]$NameRe) {
    $b = Find-UiElement $Win 'Button' $NameRe
    if ($null -eq $b) { return $false }
    try { $b.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke(); return $true } catch { return $false }
}

# Selects the radio button (or list item) whose name matches.  Returns $true if one was selected.
function Select-UiItem($Win, [string]$NameRe) {
    foreach ($t in @('RadioButton', 'ListItem')) {
        $e = Find-UiElement $Win $t $NameRe
        if ($null -ne $e) {
            try { $e.GetCurrentPattern([System.Windows.Automation.SelectionItemPattern]::Pattern).Select(); return $true } catch { }
            try { $e.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke(); return $true } catch { }
        }
    }
    return $false
}

# Sets a check box (by name) to on or off.  Returns $true if it ends in the state asked for.
function Set-UiCheck($Win, [string]$NameRe, [bool]$On) {
    foreach ($t in @('CheckBox', 'ListItem')) {
        $e = Find-UiElement $Win $t $NameRe
        if ($null -eq $e) { continue }
        try {
            $tp = $e.GetCurrentPattern([System.Windows.Automation.TogglePattern]::Pattern)
            for ($i = 0; $i -lt 3 -and (($tp.Current.ToggleState -eq 'On') -ne $On); $i++) { $tp.Toggle() }
            return (($tp.Current.ToggleState -eq 'On') -eq $On)
        } catch { }
    }
    return $false
}

# Fills the window's edit boxes, in screen order, with the values given ('' leaves a box empty).  WM_SETTEXT, so a password box
# takes it too.  Returns how many were set.
function Set-UiEdits($Win, [string[]]$Values) {
    $cond = New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::ControlTypeProperty, [System.Windows.Automation.ControlType]::Edit)
    $eds = @($Win.FindAll([System.Windows.Automation.TreeScope]::Descendants, $cond) | Where-Object { $_.Current.IsEnabled -and -not $_.Current.IsOffscreen } |
             Sort-Object { $_.Current.BoundingRectangle.Top }, { $_.Current.BoundingRectangle.Left })
    $n = 0
    for ($i = 0; $i -lt $Values.Count -and $i -lt $eds.Count; $i++) {
        $h = [IntPtr]$eds[$i].Current.NativeWindowHandle
        if ($h -ne [IntPtr]::Zero) { $null = [SdUi.Native]::SendMessage($h, [SdUi.Native]::WM_SETTEXT, [IntPtr]::Zero, $Values[$i]); $n++ }
    }
    return $n
}

# ---------------------------------------------------------------------------------------------------- the console

# One console operation in a child PowerShell (witness-vm-conio.ps1): 'read' returns the console's text up to its cursor;
# 'type' sends $Text as key presses (a "`r" is Enter).  The text goes on the child's stdin.  Returns @{ Ok; Text; Why }.
function Invoke-ConIo([int]$TargetPid, [string]$Mode, [string]$Text = '') {
    $psi = New-Object Diagnostics.ProcessStartInfo
    $psi.FileName = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $psi.Arguments = '-NoProfile -ExecutionPolicy Bypass -File "' + $script:UiConIo + '" -TargetPid ' + $TargetPid + ' -Mode ' + $Mode
    $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true
    $psi.RedirectStandardInput = $true; $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true
    $p = [Diagnostics.Process]::Start($psi)
    $outT = $p.StandardOutput.ReadToEndAsync(); $errT = $p.StandardError.ReadToEndAsync()
    # raw UTF-8 bytes, no byte-order mark (5 Dec 26, measured locally: StandardInput.Write put EF BB BF in front, typed as 3 keys)
    $b = (New-Object Text.UTF8Encoding($false)).GetBytes($Text)
    $p.StandardInput.BaseStream.Write($b, 0, $b.Length); $p.StandardInput.BaseStream.Flush(); $p.StandardInput.Close()
    if (-not $p.WaitForExit(30000)) { try { $p.Kill() } catch { }; return @{ Ok = $false; Text = ''; Why = 'conio did not end in 30 s' } }
    $o = [string]$outT.Result; $e = [string]$errT.Result
    if ($p.ExitCode -ne 0) { return @{ Ok = $false; Text = $o; Why = ('conio exit ' + $p.ExitCode + ': ' + $e.Trim()) } }
    return @{ Ok = $true; Text = $o; Why = '' }
}

# 5 Dec 26 (RELEASE_1.1 424, 456) - a FULL-SCREEN program in a console (SD's own window: the master files page, the IDE, the
# debugger).  Keys are named ({F7}, {CTRL-Q}; witness-vm-conio.ps1 -Mode keys) and measured on an MSYS2 program in conhost: each
# arrives as the VT sequence a keyboard gives (F7 ESC[18~, Ctrl-F7 ESC[18;5~, Ctrl-Q 0x11 once flow control is off, as in raw
# mode).  The screen is the VISIBLE WINDOW, every row (-Mode screen), its first line "WINDOW <cols>x<rows> ...".
# Each returns @{ Ok; Text; Why } and prints nothing; the caller logs (Write-WitRaw) what it sent and what it read.
function Send-ConKeys([int]$TargetPid, [string]$Keys) {
    if ($Keys -eq '') { return @{ Ok = $false; Text = ''; Why = 'no keys given (refused: nothing would be typed)' } }
    return (Invoke-ConIo $TargetPid 'keys' $Keys)
}
function Read-ConScreen([int]$TargetPid) {
    $r = Invoke-ConIo $TargetPid 'screen'
    if ($r.Ok -and $r.Text -notmatch '^WINDOW \d+x\d+ ') { return @{ Ok = $false; Text = $r.Text; Why = 'the screen read has no WINDOW line' } }
    return $r
}
# Reads the screen every $EverySec until $Match (a regex) is on it, or $TimeoutSec pass.  Ok only on a match; Text is the last
# screen read either way (the evidence of what was there instead), Why says which.  $NotMatch, when given, ends the wait at once as
# a failure (an error screen), so a run never waits out the timeout on a refusal it can already see.
function Wait-ConScreen([int]$TargetPid, [string]$Match, [int]$TimeoutSec = 60, [string]$NotMatch = '', [double]$EverySec = 1) {
    if ($Match -eq '') { return @{ Ok = $false; Text = ''; Why = 'no pattern to wait for (refused)' } }
    $until = (Get-Date).AddSeconds($TimeoutSec)
    $last = @{ Ok = $false; Text = ''; Why = 'not read' }
    do {
        $r = Read-ConScreen $TargetPid
        if (-not $r.Ok) { return @{ Ok = $false; Text = $r.Text; Why = ('the screen could not be read: ' + $r.Why) } }
        $last = $r
        if ($NotMatch -ne '' -and $r.Text -match $NotMatch) { return @{ Ok = $false; Text = $r.Text; Why = ('the screen shows /' + $NotMatch + '/ instead') } }
        if ($r.Text -match $Match) { return @{ Ok = $true; Text = $r.Text; Why = '' } }
        Start-Sleep -Milliseconds ([int]($EverySec * 1000))
    } while ((Get-Date) -lt $until)
    return @{ Ok = $false; Text = $last.Text; Why = ('/' + $Match + '/ not on the screen after ' + $TimeoutSec + ' s') }
}

# ---------------------------------------------------------------------------------------------------- the driver

# Drives the screens of a process tree until it ends.
#   $Start      @{ File; Args } - the program to start (setup or the uninstaller).
#   $Rules      ordered list of @{ Name; Match (regex on Get-UiText); Edits (string[]); Checks (@{ name-regex = $true/$false });
#               Select (regex); Press (regex); Once ($true: the rule fires at most once); Wait ($true: progress, nothing pressed) }.
#               The first rule that matches the screen acts; $StuckSec seconds with no action, no Wait screen and no console change
#               stops the run.
#   $Console    ordered list of @{ Name; Prompt (regex on the console's text, read after the last answer); Send (text; "`r" ends it);
#               Optional ($true: passed over when the next entry's prompt comes first) } for a console window started by this run
#               whose process command line matches $ConsoleMatch.  Each fires once, in order.
#   $Secrets    strings never logged: replaced by <secret> in anything printed.
# Returns @{ Ok; Why; Screens (list of @{ Name; Text; Shot }); Console (every buffer the console held, a cleared one first, each
# followed by $ConClearedMark); ExitCode }.
$script:ConClearedMark = '----- (the console was cleared here; what follows is its buffer after the clear)'
function Invoke-UiRun {
    param([hashtable]$Start, [object[]]$Rules, [object[]]$Console = @(), [string]$ConsoleMatch = '', [string[]]$Secrets = @(),
          [int]$TimeoutSec = 1500, [int]$StuckSec = 120)
    $res = @{ Ok = $false; Why = ''; Screens = (New-Object System.Collections.Generic.List[object]); Console = ''; ExitCode = $null }
    $mask = { param($s) foreach ($x in $Secrets) { if ($x -ne '') { $s = $s.Replace($x, '<secret>') } }; $s }
    Write-Wit ('  > start ' + $Start.File + ' ' + (& $mask $Start.Args))
    # Opus delta review S1: "started by this run" is measured from BEFORE the start - a console the program makes at once was
    # created before a later $t0 and never found
    $tStart = (Get-Date).AddSeconds(-1)
    if ([string]::IsNullOrWhiteSpace($Start.Args)) { $p = Start-Process -FilePath $Start.File -PassThru }
    else { $p = Start-Process -FilePath $Start.File -ArgumentList $Start.Args -PassThru }
    if ($null -eq $p) { $res.Why = 'the program did not start'; return $res }
    $null = $p.Handle   # held, so ExitCode can be read after the process has gone
    $t0 = Get-Date; $lastAct = Get-Date; $lastSig = ''; $fired = @{}; $conNext = 0; $conPid = 0; $conText = ''; $conAt = $null; $conSeen = ''; $conFail = ''
    # Opus re-review B-A: a read gives the buffer from its top to the cursor, so a Clear-Host (check-install's sign-out notice) throws
    # away every step before it.  A buffer that a SHORTER read replaces is kept, and Console returns every kept buffer, then the last.
    $conHist = New-Object System.Collections.Generic.List[string]
    $conTake = { param($t) if ($conText -ne '' -and $t.Length -lt $conText.Length) { $conHist.Add($conText) }; $t }
    $conAll = { (@($conHist) + @($conText)) -join ("`n" + $script:ConClearedMark + "`n") }
    while (((Get-Date) - $t0).TotalSeconds -lt $TimeoutSec) {
        Start-Sleep -Milliseconds 800
        # the tree: the started process and everything under it (Inno's .tmp copy, the uninstaller's copy, PowerShell children)
        $procs = @(Get-CimInstance Win32_Process -ErrorAction SilentlyContinue)
        $tree = @($p.Id); $grew = $true
        while ($grew) { $grew = $false; foreach ($x in $procs) { if (($tree -contains [int]$x.ParentProcessId) -and -not ($tree -contains [int]$x.ProcessId)) { $tree += [int]$x.ProcessId; $grew = $true } } }
        # Inno's uninstaller copies itself to %TEMP% and starts the copy with the original as its parent, then the original exits:
        # a process named _iu*.tmp or *.tmp started after us is followed too
        foreach ($x in $procs) { if ($x.Name -match '^(_iu.*|is-.*|.*)\.tmp$' -and $x.CreationDate -gt $t0 -and -not ($tree -contains [int]$x.ProcessId)) { $tree += [int]$x.ProcessId } }
        $live = @($procs | Where-Object { $tree -contains [int]$_.ProcessId })
        # the console window to answer
        if ($ConsoleMatch -ne '' -and $conPid -eq 0) {
            # only a console started by this run (Opus review S5: one left by an earlier section must not be answered)
            # the console HOST (conhost, OpenConsole) is never the target: it is a GUI program and an attach to it fails
            $c = @($procs | Where-Object { [string]$_.CommandLine -match $ConsoleMatch -and $_.CreationDate -gt $tStart -and $_.Name -notmatch '^(conhost|OpenConsole)\.exe$' } | Select-Object -First 1)
            if ($c.Count) { $conPid = [int]$c[0].ProcessId; Write-Wit ('  console found: pid ' + $conPid + ' ' + (& $mask ([string]$c[0].CommandLine))) }
        }
        if ($conPid -ne 0 -and $conNext -lt $Console.Count) {
            $r = Invoke-ConIo $conPid 'read'
            # a failed read is said, the first time and whenever its reason changes (instrument rule: show what it did)
            if (-not $r.Ok -and $r.Why -ne $conFail) { Write-Wit ('  console read FAILED: ' + $r.Why); $conFail = $r.Why }
            if ($r.Ok) {
                $conFail = ''
                $conText = (& $conTake $r.Text)
                # a console still printing is progress, not a stuck run
                if ($conText -ne $conSeen) { $conSeen = $conText; $lastAct = Get-Date }
                $q = $Console[$conNext]
                # an Optional entry whose prompt has not come is passed over once the entry after it is asked for
                if ($q.Optional -and ($conNext + 1) -lt $Console.Count -and $conText -notmatch $q.Prompt -and $conText -match $Console[$conNext + 1].Prompt -and
                    ($null -eq $conAt -or $conText -ne $conAt)) {
                    Write-Wit ('  console "' + $q.Name + '" not asked (optional); the next prompt is on screen')
                    $conNext++; $q = $Console[$conNext]
                }
                # the next answer waits until the console has changed since the last one was typed: a prompt still on screen
                # because its answer is not yet read must not take the next answer too (finish-install flushes typed-ahead keys)
                if (($null -eq $conAt -or $conText -ne $conAt) -and $conText -match $q.Prompt) {
                    Write-WitRaw ('console before "' + $q.Name + '"') (& $mask $conText)
                    $null = Save-UiShot ('console-' + $q.Name)
                    $w = Invoke-ConIo $conPid 'type' $q.Send
                    Write-Wit ('  console answer "' + $q.Name + '": ' + $(if ($q.Send -eq "`r") { 'Enter' } else { 'typed (' + $q.Send.TrimEnd("`r").Length + ' characters, not shown) and Enter' }) + $(if ($w.Ok) { '' } else { ' - FAILED: ' + $w.Why }))
                    # Opus re-review N-b: an answer that could not be typed is not counted as sent; the run stops there, left as it is
                    if (-not $w.Ok) {
                        $null = Save-UiShot ('console-' + $q.Name + '-not-typed')
                        $res.Console = (& $mask (& $conAll))
                        $res.Why = ('console answer "' + $q.Name + '" could not be typed (' + $w.Why + '); answers sent ' + $conNext + ' of ' + $Console.Count + ', left as it is')
                        return $res
                    }
                    $conNext++; $lastAct = Get-Date; $conAt = $conText
                    continue
                }
            }
        }
        # sd.iss starts finish-install.ps1 from DeinitializeSetup, ewNoWait, as Setup ends: the console outlives the tree it came from
        $conAlive = ($conPid -ne 0) -and [bool](Get-Process -Id $conPid -ErrorAction SilentlyContinue)
        $wins = @(Get-UiWindows $tree)
        if ($wins.Count -eq 0) {
            if ($live.Count -eq 0 -and -not $conAlive) {
                if ($conPid -ne 0) { $r = Invoke-ConIo $conPid 'read'; if ($r.Ok) { $conText = (& $conTake $r.Text) } }
                $res.Console = (& $mask (& $conAll))
                $p.Refresh(); try { $res.ExitCode = $p.ExitCode } catch { }
                $res.Ok = (@($Console | Select-Object -Skip $conNext | Where-Object { -not $_.Optional }).Count -eq 0)
                $res.Why = $(if ($res.Ok) { 'the program ended' } else { 'the program ended with console answers unsent (' + $conNext + ' of ' + $Console.Count + ')' })
                Write-Wit ('  ' + $res.Why + '; exit ' + $res.ExitCode)
                return $res
            }
            if (((Get-Date) - $lastAct).TotalSeconds -gt $StuckSec) {
                if ($conPid -ne 0) { $r = Invoke-ConIo $conPid 'read'; if ($r.Ok) { Write-WitRaw 'console when stuck' (& $mask $r.Text) } }
                $null = Save-UiShot 'stuck'
                $res.Console = (& $mask (& $conAll))
                $res.Why = ('no window and no console change for ' + $StuckSec + ' s (left as it is; console answers sent ' + $conNext + ' of ' + $Console.Count + ')')
                return $res
            }
            continue
        }
        foreach ($w in $wins) {
            $txt = Get-UiText $w
            $sig = $txt
            $rule = $null
            foreach ($ru in $Rules) {
                if ($ru.Once -and $fired.ContainsKey($ru.Name)) { continue }
                if ($txt -match $ru.Match) { $rule = $ru; break }
            }
            if ($null -eq $rule) {
                if ($sig -ne $lastSig) { Write-WitRaw 'screen (no rule yet)' (& $mask $txt); $lastSig = $sig }
                continue
            }
            # a Wait rule names a screen that is progress (the Installing page, a console window): logged and shot the first time,
            # then it only keeps the run from being judged stuck; the next window is looked at
            if ($rule.Wait) {
                if (-not $fired.ContainsKey($rule.Name)) {
                    $shot = Save-UiShot $rule.Name
                    Write-WitRaw ('screen "' + $rule.Name + '" (waiting; ' + (Split-Path -Leaf $shot) + ')') (& $mask $txt)
                    $res.Screens.Add(@{ Name = $rule.Name; Text = (& $mask $txt); Shot = $shot })
                    $fired[$rule.Name] = $true
                }
                $lastAct = Get-Date
                continue
            }
            $shot = Save-UiShot $rule.Name
            Write-WitRaw ('screen "' + $rule.Name + '" (' + (Split-Path -Leaf $shot) + ')') (& $mask $txt)
            $res.Screens.Add(@{ Name = $rule.Name; Text = (& $mask $txt); Shot = $shot })
            $did = @()
            if ($rule.Edits) { $did += ('edits set ' + (Set-UiEdits $w $rule.Edits) + ' of ' + $rule.Edits.Count) }
            if ($rule.Checks) { foreach ($k in $rule.Checks.Keys) { $did += ('check "' + $k + '" ' + $rule.Checks[$k] + ': ' + (Set-UiCheck $w $k $rule.Checks[$k])) } }
            if ($rule.Select) { $did += ('select "' + $rule.Select + '": ' + (Select-UiItem $w $rule.Select)) }
            if ($rule.Checks -or $rule.Select) { $after = Get-UiText $w; Write-WitRaw ('screen "' + $rule.Name + '" after setting it') (& $mask $after); $res.Screens.Add(@{ Name = ($rule.Name + ' (set)'); Text = (& $mask $after); Shot = (Save-UiShot ($rule.Name + '-set')) }) }
            if ($rule.Press) {
                $ok = Invoke-UiButton $w $rule.Press
                $did += ('press "' + $rule.Press + '": ' + $ok)
                if (-not $ok) { Write-Wit ('  rule "' + $rule.Name + '": ' + ($did -join '; ')); $res.Why = ('rule "' + $rule.Name + '" could not press ' + $rule.Press); return $res }
            }
            Write-Wit ('  rule "' + $rule.Name + '": ' + ($did -join '; '))
            $fired[$rule.Name] = $true; $lastAct = Get-Date; $lastSig = ''
            Start-Sleep -Milliseconds 700
            break
        }
        if (((Get-Date) - $lastAct).TotalSeconds -gt $StuckSec) {
            foreach ($w in $wins) { Write-WitRaw 'STUCK on this screen (no rule answers it)' (& $mask (Get-UiText $w)) }
            if ($conPid -ne 0) { $r = Invoke-ConIo $conPid 'read'; if ($r.Ok) { Write-WitRaw 'console when stuck' (& $mask $r.Text) } }
            $null = Save-UiShot 'stuck'
            $res.Console = (& $mask (& $conAll))
            $res.Why = ('no rule answered a screen for ' + $StuckSec + ' s (left as it is)')
            return $res
        }
    }
    # Opus review S4: the console's text is kept on every ending, a stuck or timed-out one most of all
    foreach ($w in @(Get-UiWindows $tree)) { Write-WitRaw 'TIMEOUT on this screen' (& $mask (Get-UiText $w)) }
    $null = Save-UiShot 'timeout'
    $res.Console = (& $mask (& $conAll))
    $res.Why = ('not finished in ' + $TimeoutSec + ' s (console answers sent ' + $conNext + ' of ' + $Console.Count + ')')
    return $res
}
