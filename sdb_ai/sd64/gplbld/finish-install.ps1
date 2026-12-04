# finish-install.ps1 - the one thing that happens after the installer closes.
#
#   powershell -ExecutionPolicy Bypass -File finish-install.ps1 -AppDir "C:\Program Files\SD"
#
# ONE WINDOW, ONE STEP.  Owner's instruction, 22 Aug 2026: "put them both in one
# script, call sd for the password and then move on to the post validation".
#
#   18 Sep 26 - HALF OF THAT WENT, RELEASE_1.1 64, AND THIS FILE IS THE HALF.  It
#   used to do two things and now does one: the installation check.  Step 1
#   opened SD at the end of an install so somebody could give their account a
#   password, and it existed for the account the installer had just adopted out
#   of the installing Windows administrator.  Nobody is adopted now; the one
#   account is SDSYS, and it authenticates with its WINDOWS password, which
#   install-sdsys.ps1 generates and prints into install-sdsys.log BEFORE the
#   wizard closes.  There is nothing for SD to ask for on the way in, so no
#   session is opened and no password is collected here.
#
#   THE STEP'S HISTORY STAYS WHERE IT IS USED - sd.iss, at the call site, and
#   PRE_RELEASE_FIXES 138 and 155: 138 is why it ran TWICE (an administrator had
#   two SD accounts and the install set one), 155 is the page's formatting.
#
#   THE CHECK runs in this same window, and a keypress closes the window at the
#   end.
#
# WHY ONE SCRIPT RATHER THAN TWO THINGS SETUP LAUNCHES.  Setup had been opening
# the password session from ssPostInstall - while the wizard was still on screen
# - and offering the check as a tickbox on the Finished page.  That produced two
# faults the owner met on a real install: the wizard sat open behind the SD
# window, and the check asked "shall I?" TWICE, once as the tickbox and once in
# the script.  Sequencing them here removes both: Setup launches this and exits,
# the tickbox is gone, and the only question left is the one the check asks.
#
# WHY IT IS ELEVATED, AND WHAT THAT COSTS.  The check runs on SETUP's token, and
# that is the only reason this script is elevated: the password step needed the
# same token and its reasoning is a gravestone in sd.iss - an unelevated token
# does not carry sdusers until the user signs out and back in, so it cannot open
# the data tree, and SecureCredStore had locked $cred to SYSTEM and
# Administrators.
#
# THAT IS A REAL TRADE rather than a free one: an administrator token reads the
# data tree through the Administrators ACE, so "you can reach the database" is
# answered about the wrong token.  check-install.ps1 detects this and says so,
# twice - in a banner and again beside the answer it affects - and the Start Menu
# shortcut is the run that answers it properly, once the user has signed out and
# back in.
#
# IT IS A NET GAIN AT INSTALL TIME, which is why this is acceptable rather than
# merely tolerable.  Unelevated, the catalogue check - the one thing this whole
# check exists for, after the 16 Aug 2026 install that shipped an empty
# catalogue - CANNOT RUN AT ALL on the installing user's token, because the tree
# is unreadable until they sign out.  Elevated, it runs.  A labelled answer
# beats a deferred one.

[CmdletBinding()]
param(
    # Where SD is installed.  PASSED BY SETUP, not defaulted from $PSScriptRoot:
    # that default comes out EMPTY in an advanced script's param block, which is
    # the fault adopt-account.ps1 records costing a real install.
    [string] $AppDir = '',

    # 18 Sep 26 - -WithPassword AND -User ARE BOTH GONE, RELEASE_1.1 64.  The
    # switch chose between collecting a credential and not; nothing collects one
    # here any more.  -User named WHOSE credential and was then the account name
    # looked for in $cred - which is why its default from $env:USERNAME was
    # called out as dangerous: a wrong value sets the password on the wrong
    # account.  Nothing reads either name now, so Setup passes neither, and a
    # future step that needs to know who is installing should be handed it
    # explicitly rather than defaulting it.

    # WHAT SETUP DID WITH THE SDSYS ACCOUNT - install-sdsys.ps1's own exit code,
    # passed through by RunFinishingStep: 0 it MADE the account, 2 it was already
    # there, 1 or 3 it could not.  -1 is the default and means NOBODY TOLD US - a
    # hand run of this script - and the prompt below is then skipped rather than
    # guessed at, because offering to set the password of an account this run
    # knows nothing about is how you overwrite a working one.
    [int] $SdsysCode = -1,

    # 19 Sep 26 - RELEASE_1.1 70.  WHO THE INSTALL ATTACHED, AND HOW IT WENT.
    #
    # -User CAME BACK, UNDER A NAME THAT SAYS WHERE IT COMES FROM.  The note
    # above records why the old one was dangerous - it defaulted from
    # $env:USERNAME, and a wrong value sets the password on the WRONG ACCOUNT -
    # and its own advice is followed here: Setup hands this over explicitly and
    # there is NO DEFAULT.  Empty means nobody said, and nothing is asked.
    [string] $AttachUser = '',

    # attach-account.ps1's exit code, passed through by RunFinishingStep: 0 it
    # MADE the account, 2 it was already there, 1 or 3 it could not.  -1 is the
    # default and means NOBODY TOLD US - a hand run - so the prompt is skipped
    # rather than guessed at, exactly as -SdsysCode is.
    [int] $AttachCode = -1,

    # Passed straight through to check-install.ps1.
    [switch] $Yes,

    # 03 Dec 26 - THE SILENT INSTALL'S ANSWER FILE (owner, 3 Dec 2026: "override the silent install decision, many safeguards
    # have been put in place since august"; asked how a silent install gets its passwords: "Answer file").  sd.iss passes it only
    # on a silent install, after checking sdsys-password is there.  Read once, then OVERWRITTEN AND DELETED before anything is set,
    # so the passwords are on disk only from the administrator writing them until this script starts.  Nothing here asks: an
    # answer that breaks the rule fails the step out loud (exit 1), never falls back to a password nobody knows.
    #   sdsys-password=      SDSYS's Windows password (required)
    #   sdsys-sd-password=   SDSYS's SD Core password (blank: asked at SDSYS's first sign-in, as Enter at the prompt)
    #   account-password=    the installing account's SD Core password (blank: set later with MODIFY.PASSWORD)
    [string] $AnswerFile = ''
)

$ErrorActionPreference = 'Stop'

if ($AppDir -eq '') { $AppDir = Join-Path $env:ProgramFiles 'SD' }
$Check = Join-Path $AppDir 'check-install.ps1'

# 19 Sep 26 - $SdExe AND $SysDir ARE BACK WITH THE STEP THAT NEEDED THEM,
# RELEASE_1.1 70.  The note below records them leaving with the -WithPassword
# half; they return for the same two jobs and no others - the sd.exe the
# password step starts, and the data tree, read for ONE question: did a
# credential appear in $cred.
$SdExe  = Join-Path $AppDir 'usr\bin\sd.exe'
$SysDir = Join-Path (Join-Path $env:ProgramData 'SD') 'sdsys'

# 18 Sep 26 - $SdExe AND $SysDir WENT WITH THE PASSWORD STEP, RELEASE_1.1 64.
# $SdExe was the sd.exe that step started; $SysDir was the data tree, read for
# one question only - did a credential appear in $cred.  Nothing left here reads
# either, and the 42-line block that stood below this point went with them: it
# was PRE_RELEASE_FIXES 138's reasoning for a step that ran twice, over an
# account model (an administrator has TWO SD accounts) that RELEASE_1.1 64
# deleted.  It is in that entry, and in sd.iss's gravestone at the call site.

# 4 Sep 26 - PRE_RELEASE_FIXES 155.  ONE WRAP WIDTH FOR EVERYTHING THIS SCRIPT
# SAYS, because it had three.  The banner below is hand-wrapped at about 72; the
# $Purpose strings were handed to Write-Host as ONE LINE EACH and wrapped at
# whatever the console happened to be, which on the owner's screen broke "its"
# across two lines mid-word.
#
# 74 IS CHOSEN AGAINST THE SMALL SCREEN, NOT THE BIG ONE.  Entry 150 is the
# neighbouring lesson - a dialog sized to the machine that built it and clipped
# on 1024x768 - and a console here is 80 columns until somebody widens it.
function Write-Wrapped {
    param(
        [string] $Text,
        [string] $Indent = '',
        [int]    $Width  = 74,
        [System.ConsoleColor] $Color
    )
    # 20 Sep 26 - THE DEFAULT WAS '', THEN BECAME '  ' THE SAME DAY (89 SUPERSEDED
    # BELOW), THEN WENT BACK TO '' ON 21 Sep 26 - OWNER'S RULING.  The 2-space
    # margin made every OTHER line on this page consistent with itself, but three
    # lines never could join it: `New password:` / `Repeat new password:` /
    # `Password set for account X` are SET_ACC_PASSWORD's own BASIC `display`
    # statements, printed straight to the inherited console, and this script has
    # no safe way to re-indent a child process's output while it is also reading
    # masked password input from that same console. Owner: "If we can't indent
    # those lines then nothing should be indented." So nothing on this page is,
    # any more - the whole margin is gone, not just the parts this script
    # controls, because a PARTIAL margin was the actual defect.
    # ***IT KEEPS THE GAPS, AND THE FIRST VERSION DID NOT.***  This file writes
    # two spaces after a full stop, and "Change it with  modify.password sdsys
    # from inside SD." sets its command off with two on each side.  A wrapper
    # built on -split '\s+' collapses every one of those to a single space -
    # a formatting regression introduced by the fix for a formatting complaint.
    # So each word carries the whitespace that FOLLOWED it, that gap is used
    # when the next word lands on the same line, and it is discarded at a line
    # break, which is where a gap should disappear anyway.
    $limit = $Width - $Indent.Length

    $tokens = @()
    foreach ($m in [regex]::Matches($Text, '\S+[ \t]*')) {
        $word = $m.Value.TrimEnd(" `t")
        $gap  = $m.Value.Substring($word.Length)
        $tokens += , ([PSCustomObject]@{ Word = $word; Gap = $gap })
    }

    function LineLength($toks) {
        $n = $toks.Count
        if ($n -eq 0) { return 0 }
        $len = 0
        for ($i = 0; $i -lt $n; $i++) {
            $len += $toks[$i].Word.Length
            if ($i -lt $n - 1) { $len += $toks[$i].Gap.Length }
        }
        return $len
    }

    # Greedy wrap into lines of TOKENS (not yet joined to strings), so the
    # short-word pass below can move a token across a line boundary.
    $lines = @()
    $cur = @()
    foreach ($t in $tokens) {
        if ($cur.Count -eq 0) {
            $cur = @($t)
        } else {
            $trial = LineLength (@($cur) + @($t))
            if ($trial -le $limit) { $cur += $t }
            else { $lines += , $cur; $cur = @($t) }
        }
    }
    if ($cur.Count -gt 0) { $lines += , $cur }

    # 21 Sep 26 - SHORT-WORD LINE-END AVOIDANCE, owner's rule ("move 'an' to
    # the next line, an upper-case letter").  A line must not end in a word of
    # 2 characters or fewer when another line follows it - a short function
    # word ("a", "an", "to", "of", ...) stranded at a line break reads as
    # orphaned from whatever it modifies on the next line.  The word is
    # pulled down to the FRONT of the following line instead, but only when
    # that still fits the width limit - the width constraint always wins over
    # this one, which is cosmetic. A forward sweep lets this cascade: if the
    # line a word was just pulled onto now itself ends short, that line is
    # still ahead in the loop and gets the same check applied to it.
    for ($i = 0; $i -lt $lines.Count - 1; $i++) {
        if ($lines[$i].Count -le 1) { continue }
        $last = $lines[$i][$lines[$i].Count - 1]
        if ($last.Word.Length -gt 2) { continue }
        $withMoved = @($last) + @($lines[$i + 1])
        if ((LineLength $withMoved) -le $limit) {
            $lines[$i]     = $lines[$i][0..($lines[$i].Count - 2)]
            $lines[$i + 1] = $withMoved
        }
    }

    $out = @()
    foreach ($ln in $lines) {
        $s = ''
        for ($i = 0; $i -lt $ln.Count; $i++) {
            $s += $ln[$i].Word
            if ($i -lt $ln.Count - 1) { $s += $ln[$i].Gap }
        }
        $out += $s
    }
    # ***A CALLER THAT PASSED NOTHING MUST NOT SILENTLY PRINT NOTHING.***  An
    # empty $Purpose would leave the step with no explanation and look
    # deliberate; say so instead.
    if ($out.Count -eq 0) { $out = @('(no text supplied)') }
    foreach ($l in $out) {
        if ($PSBoundParameters.ContainsKey('Color')) {
            Write-Host ($Indent + $l) -ForegroundColor $Color
        } else {
            Write-Host ($Indent + $l)
        }
    }
}

# 18 Sep 26 - Invoke-PasswordStep STOOD HERE, AND SO DID ITS CALLER BELOW.  It
# started one sd.exe per account with '-QUIET MODIFY.PASSWORD <account>' - that
# is how an install collected a password for the account it had just adopted -
# and then read $cred to prove one had actually been written, because a prompt
# that never appeared would otherwise have been indistinguishable from a
# success.  RELEASE_1.1 64 removed the adopted account, and this window now asks
# for the SDSYS WINDOWS password instead - Set-SdsysPassword below is what
# replaced it.  PRE_RELEASE_FIXES 138 and 155 are where the old step's reasoning
# lives.

# 19 Sep 26 - RELEASE_1.1 75.  SD'S OWN PASSWORD RULE, IN POWERSHELL, BECAUSE
# THIS ONE PROMPT CANNOT REACH THE BASIC THAT HOLDS IT.  Owner's ruling, taken
# on the SD Core for Linux side and binding in both ports: SD requires a complex
# password "even if the OS does not", for SDSYS and for every other account.
#
# ***THE OTHER THREE PROMPTS NEED NO POWERSHELL AT ALL***, which is worth saying
# because it is why this is the only copy: MODIFY.PASSWORD, CREATE.ACCOUNT and
# LOGIN's credential prompt all run through gpl.bp/pw_complex, and the install's
# own SD-password step is "sd -QUIET MODIFY.PASSWORD", so it inherits the check.
# This prompt sets a WINDOWS password with Set-LocalUser and never enters SD.
#
# ***A SECOND IMPLEMENTATION OF A RULE IS A THING THAT DRIFTS***, so it is not
# left to a reader's care: test-pwcomplex-units.py drives THIS function and the
# BASIC's ranges against the same table, and asserts that the sentence below and
# message 10920 say the same thing.
#
# IT IS A FLOOR, NOT A CEILING.  Set-LocalUser still applies the machine's own
# password policy afterwards, and the machine wins wherever it is stricter -
# which on a domain-managed box it may well be.
function Test-PasswordComplex {
    param([string] $Password)
    if ($Password.Length -lt 8) { return $false }
    $lower = $false; $upper = $false; $digit = $false; $symbol = $false
    foreach ($ch in $Password.ToCharArray()) {
        $c = [int][char]$ch
        # THE SYMBOL ARM NAMES ITS OWN RANGE AND THE CATCH-ALL FAILS CLOSED,
        # which is gpl.bp/pw_complex's shape and the Linux port's before that.
        # A character matching nothing is refused however these are ordered;
        # the earlier version tested out-of-range first and let the final else
        # mean "symbol", which fails OPEN the moment anybody reorders it.
        if     ($c -ge 97 -and $c -le 122) { $lower  = $true }
        elseif ($c -ge 65 -and $c -le 90)  { $upper  = $true }
        elseif ($c -ge 48 -and $c -le 57)  { $digit  = $true }
        elseif ($c -ge 32 -and $c -le 126) { $symbol = $true }
        else                               { return $false }
    }
    return ($lower -and $upper -and $digit -and $symbol)
}

# THE WORDING IS MESSAGE 10920's, WORD FOR WORD, and the units test asserts it.
# Two copies exist because this prompt runs outside SD; they must not differ.
$script:PwRuleText = 'A password needs at least 8 characters, with a lower-case letter, an upper-case letter, a digit and a symbol.'

function Set-SdsysPassword {
    # ASKS FOR IT, BECAUSE A GENERATED PASSWORD IN A LOG IS NOT A WAY IN.
    # Owner's ruling, 18 Sep 2026, after the first install to use the generated
    # one: "the password for the SDSYS account was never asked for or printed so
    # no way to get in".  install-sdsys.ps1 still generates one - the account
    # needs a password the moment it exists, and that is the path a hand run
    # takes - but it does it in a HIDDEN window (sd.iss's Exec, SW_HIDE), so this
    # is the first place in the whole install where a person can be asked.
    #
    # ***18 Sep 26, LATER STILL - AND IT ASKS ON "ALREADY THERE" TOO, WHICH IS
    # THE OWNER'S SECOND RULING AND IT REVERSES THIS STEP'S OWN PREMISE.***  The
    # twelfth pass prompted only when the install MADE the account, on the
    # reasoning "a reinstall cannot overwrite a working password" - and the
    # 21:28:44 run measured the hole in that word: install-sdsys.ps1 answered
    # "SDSYS already exists" (code 2) over an account whose generated password
    # was never known to anybody, and install-sdsys.log is OVERWRITTEN per run,
    # so the 17:55:27 password is not recoverable from anywhere.  An existing
    # password is not thereby a working one.  His words, verbatim, because the
    # model is load-bearing: "the only way to administer SD is to login to the
    # computer as the Windows user SDSYS ... Once connected the sdsys windows
    # user is in the sdsys sd account.  No other user has access to the SDSYS
    # account at all and the sdsys windows user only has access if logged in
    # locally, no remote access.  So without an sdsys password being entered at
    # install time there is no way to manage sd."
    #
    # ***HERE RATHER THAN IN install-sdsys.ps1, AND THAT IS MEASURED RATHER THAN
    # PREFERRED.***  That step runs at ssPostInstall, WHILE THE WIZARD IS STILL
    # ON SCREEN, and a console prompt there is the fault the owner met on 22 Aug
    # 2026 - the wizard sitting open behind a window of ours.  This script runs
    # from DeinitializeSetup, after the wizard has gone, in a window the install
    # already opens.
    #
    # AND IT CANNOT HANG AN INSTALL.  Redirected stdin means nobody is at a
    # console - the same guard check-install.ps1 uses - so the prompt is skipped
    # and the generated password is printed instead.
    param([string] $LogFile, [switch] $Existing)

    # 20 Sep 26 - THE PAGE SAYS THE ONE THING THAT MATTERS: ENTER KEEPS, TYPING
    # CHANGES.  Owner, on the first real upgrade over a kept data tree: the screen
    # "is too verbose and doesn't clearly tell the user that they can enter to keep
    # their current password or enter a new one.  That is basically all they need
    # to know, all the rest ends up being noise."  The empty line has always kept
    # the password - the loop below - but nothing before the prompt said so, and
    # the paragraph that stood here spent five lines on why the password was
    # unknown and repeated the opening sentence's "sign in as SDSYS and start SD
    # Core from an elevated prompt".  THE RULE STAYS, and stays before the prompt:
    # RELEASE_1.1 75, and test-pwcomplex-units reads PwRuleText.
    # 20 Sep 26 LATER STILL - NO HEADER OR RULE PRINTED HERE ANY MORE.  Both
    # moved out to the PASSWORDS manifest and "N of 2" section header that now
    # wrap this call, matching SD Core for Linux's installer layout (owner,
    # comparing this exact screen to Linux's) - a manifest naming both
    # passwords up front, then one numbered section per password, is also
    # where "(this Windows installation)" used to disambiguate from a Linux
    # install now lives: the section header below says "local Windows sdsys
    # account" instead. Layout match only, not wording-for-wording - the two
    # ports do not ask the same number of passwords or skip the same way, and
    # nothing here claims otherwise.
    # 21 Sep 26 - THE PROMPT ITSELF DROPPED ITS PARENTHETICAL ("(Enter keeps
    # the current one)" / "...the generated one"): the line above it already
    # says what Enter does, in both branches, so the prompt just names what it
    # wants - same shortening as the "N of M" header replacing this
    # function's own former banner.
    if ($Existing) {
        # 21 Sep 26 - TWO CALLS, NOT ONE STRING - owner's rule against a line
        # ending on a single orphaned word.  Each of these two sentences fits
        # width 72 on its own (31 and 43 characters), so wrapping them
        # together only ever produced a greedy break wherever the FIRST
        # sentence happened to run out of room, landing "one." alone on its
        # own line. Two short paragraphs read as two sentences, not as one
        # ragged one.
        Write-Wrapped -Text 'SDSYS already has a password.'
        Write-Wrapped -Text 'Press Enter to keep it, or type a new one.'
    } else {
        # 02 Oct 26 - owner: the user must be told the generated password is shown once
        # Enter is pressed (Show-GeneratedPassword, below).
        Write-Wrapped -Text ('Type the password you want for SDSYS, or press Enter to use the one ' +
            'the install generated.  It is shown when you press Enter.')
    }
    $prompt = 'SDSYS password'
    Write-Host ''

    if ([Console]::IsInputRedirected) {
        if ($Existing) { Keep-ExistingPassword } else {
            Write-Wrapped -Text ('Nobody is at this console, so nothing is asked and the generated ' +
                'password stands.')
            Write-Host ''
            Show-GeneratedPassword -LogFile $LogFile
        }
        return
    }

    $tries = 0
    while ($tries -lt 3) {
        $tries++
        # 21 Nov 26 - RELEASE_1.1 372 (owner: "the buffer is never pasted into a password prompt"): keys typed before this prompt
        # appeared are thrown away, not taken as the start of the password.  A console only; anywhere else the call is refused and skipped.
        try { $Host.UI.RawUI.FlushInputBuffer() } catch { }
        $a = Read-Host $prompt -AsSecureString
        if ($a.Length -eq 0) {
            # AN EMPTY LINE IS A DELIBERATE ANSWER rather than a mistake: SD's own
            # credential prompt ends the session on one (130's ruling).  On a
            # fresh account it means "keep the generated one" - which is then
            # printed, so it is shown rather than hunted for in a file.  On an
            # EXISTING account there is nothing generated this run and no copy
            # of the old one anywhere, so keeping is said plainly and with its
            # cure, because "kept a password nobody knows" is the state the
            # owner's ruling exists to end.
            Write-Host ''
            if ($Existing) { Keep-ExistingPassword } else {
                Write-Wrapped -Text ('No password typed, so the one the install generated stands.')
                Write-Host ''
                Show-GeneratedPassword -LogFile $LogFile
            }
            return
        }
        # 17 Nov 26 - four-version audit round 1 (owner's answer 7 of 17 Nov): SD CORE FOR LINUX'S FLOW, as MODIFY.PASSWORD
        # (set_acc_password) now asks.  The rule is judged BEFORE the repeat is asked for (the 21 Sep order, both entries
        # first, is withdrawn), and each failure names itself - the rule (10920's words, $script:PwRuleText) or "Passwords do
        # not match." - followed by "That was attempt N of 3." (10921's words).  The one "invalid or entries do not match"
        # line, "Type it again" and "Attempt N of 3" are gone.  The owner's 21 Sep rulings stand: "ERROR: " on a failure line,
        # no colour, nothing indented, and a blank line after each answer.
        # ***THE PASSWORD IS READ AS PLAIN TEXT ONLY FOR THE RULE AND THE COMPARISON, WHICH IS THE ONLY WAY A SecureString
        # CAN BE CHECKED AT ALL.***  A deliberate, bounded exception: the strings exist in this process for the length of the
        # test and are dropped on the next lines.  Everything else here keeps them as SecureStrings, including the call that
        # sets the account's password - so nothing is passed as an argument, which is the exposure sd-elevate.ps1 measured
        # (Win32_Process.CommandLine shows it verbatim).
        $pa = [Runtime.InteropServices.Marshal]::PtrToStringBSTR([Runtime.InteropServices.Marshal]::SecureStringToBSTR($a))
        $weak = -not (Test-PasswordComplex -Password $pa)
        $pa = $null
        if ($weak) {
            Write-Host ''
            Write-Host ('ERROR: ' + $script:PwRuleText)
            Write-Host ('That was attempt ' + $tries + ' of 3.')
            Write-Host ''
            continue
        }
        try { $Host.UI.RawUI.FlushInputBuffer() } catch { }   # RELEASE_1.1 372, as above
        $b = Read-Host 'Repeat new password' -AsSecureString
        Write-Host ''
        $pa = [Runtime.InteropServices.Marshal]::PtrToStringBSTR([Runtime.InteropServices.Marshal]::SecureStringToBSTR($a))
        $pb = [Runtime.InteropServices.Marshal]::PtrToStringBSTR([Runtime.InteropServices.Marshal]::SecureStringToBSTR($b))
        $same = ($pa -ceq $pb)
        $pa = $null; $pb = $null
        if (-not $same) {
            Write-Host ('ERROR: Passwords do not match.  That was attempt ' + $tries + ' of 3.')
            Write-Host ''
            continue
        }
        try {
            Set-LocalUser -Name 'SDSYS' -Password $a -ErrorAction Stop
        } catch {
            # A REFUSAL BY THE PASSWORD POLICY IS NOT A FAILED INSTALL.  Windows
            # says why, and saying it here is the difference between a retry and
            # a lockout - kept distinct from the standard message above, which
            # only covers what THIS script itself checked.
            Write-Host ('ERROR: Windows refused that password: ' + $_.Exception.Message)
            Write-Host ('That was attempt ' + $tries + ' of 3.')
            Write-Host ''
            continue
        }
        # 21 Sep 26 - "Password accepted." IS THE ONE STANDARD ACCEPTANCE
        # MESSAGE, owner's ruling. Section 2's own acceptance confirmation
        # ("Password set for account X") cannot be unified with this one from
        # here - see Set-AttachedAccountPassword's header comment: it is
        # printed by SET_ACC_PASSWORD's own BASIC `display`, inherited
        # console I/O this script does not control.
        # 21 Sep 26, LATER - NO GREEN EITHER, same reasoning as the errors
        # above: BASIC's identical "Password accepted." prints in the console
        # default, so this one does too now.
        Write-Host 'Password accepted.'
        Write-Host ''
        # THE LOG IS THE RECORD OF THIS MACHINE'S WAY IN, so the password it
        # printed a minute ago is not left standing as though it still worked.
        # On -Existing nothing was printed from the log - nothing was generated
        # this run - so there is no line to kill, and the note would say a
        # replacement happened where none was shown.
        if (-not $Existing) {
            try {
                Add-Content -Path $LogFile -ErrorAction Stop -Value (
                    (Get-Date -Format 's') + '  the password printed above was REPLACED by one set in ' +
                    'the finishing window.  No copy of it is kept here.')
            } catch {
                Write-Host ('ERROR: Could not note that in ' + $LogFile + ': ' + $_.Exception.Message)
            }
        }
        return
    }

    # 21 Sep 26 - FOUND WHILE REDOING THE RETRY LOOP, NOT SOMETHING ASKED FOR:
    # this fallback always claimed "the generated password stands" and called
    # Show-GeneratedPassword, even with -Existing, where nothing was generated
    # THIS run - the account's actual password is simply unchanged, and
    # Show-GeneratedPassword would have gone looking in the log for something
    # that was never written this time.
    if ($Existing) {
        Write-Host 'ERROR: Three attempts.  The password is unchanged.'
        Write-Host ''
    } else {
        Write-Host 'ERROR: Three attempts.  The generated password stands.'
        Write-Host ''
        Show-GeneratedPassword -LogFile $LogFile
    }
}

function Show-GeneratedPassword {
    # READS THE PASSWORD BACK OUT OF THE LOG install-sdsys.ps1 WROTE, and refuses
    # out loud when it cannot find it: an empty answer here would read as "no
    # password exists", which is the one reading worse than none.
    param([string] $LogFile)
    $shown = ''
    try {
        $hit = Select-String -LiteralPath $LogFile -Pattern 'SDSYS WINDOWS PASSWORD' -Context 0, 1 -ErrorAction Stop
        if ($hit) { $shown = (($hit[-1].Context.PostContext) -join ' ').Trim() }
    } catch { }
    if ($shown -eq '') {
        Write-Wrapped -Text ('The generated password could not be read back from ' + $LogFile +
            '.  Open that file yourself: the line after "SDSYS WINDOWS PASSWORD" is the password.')
        Write-Host ''
        return
    }
    Write-Host ('SDSYS password: ' + $shown) -ForegroundColor Cyan
    Write-Host ''
}

function Keep-ExistingPassword {
    # THE -Existing KEEP PATH, IN ITS OWN FUNCTION BECAUSE TWO CALL SITES NEED
    # THE SAME WORDS: the redirected-stdin skip and a deliberate empty line.
    # Nothing was generated this run and install-sdsys.log keeps no copy of any
    # earlier one - it is OVERWRITTEN per run, measured 18 Sep 2026 - so there
    # is nothing to print and the honest sentence says so.  The cure rides with
    # it because "kept a password nobody knows" is exactly the state the
    # owner's ruling exists to end, and a reader who kept by mistake has one
    # line telling them the way out.
    # 20 Sep 26 - SHORTENED to what a person keeping it needs: it is unchanged,
    # and the one line that recovers it if they never knew it.  The explanation
    # of WHY it cannot be shown (nothing was generated, no copy exists) went with
    # the rest of the page's noise - see Set-SdsysPassword.
    # 20 Sep 26, LATER - THE RECOVERY COMMAND IS OUT OF THE SCREEN (owner: warnings
    # and caveats belong in the installer documentation, and the text gives options,
    # not advice).  It is in SDCore4WindowsDocs, GettingStarted/01-installation.md,
    # "Warnings and things to know":  Set-LocalUser -Name SDSYS -Password
    # (Read-Host -AsSecureString)  from an elevated PowerShell.
    Write-Wrapped -Text 'The SDSYS password is unchanged.'
    Write-Host ''
}

# 03 Dec 26 - THE SILENT INSTALL'S ANSWER FILE (see -AnswerFile above).  Read, then overwritten with zeros and deleted, and the
# deletion read back: a file still there after this is a failure, not a note.  Keys are case-blind; a value is the text after the
# first "=", with spaces at either end removed.  Unknown keys are named and ignored.
function Read-AnswerFile([string] $Path) {
    $found = @{}
    foreach ($l in [IO.File]::ReadAllLines($Path)) {
        $t = $l.Trim()
        if (($t -eq '') -or $t.StartsWith('#')) { continue }
        $i = $t.IndexOf('=')
        if ($i -lt 1) { Write-Host ('answer file: a line with no "key=" is ignored'); continue }
        $k = $t.Substring(0, $i).Trim().ToLowerInvariant()
        if (@('sdsys-password', 'sdsys-sd-password', 'account-password') -notcontains $k) {
            Write-Host ('answer file: unknown key "' + $k + '" ignored')
            continue
        }
        $found[$k] = $t.Substring($i + 1).Trim()
    }
    $len = (Get-Item -LiteralPath $Path).Length
    [IO.File]::WriteAllBytes($Path, (New-Object byte[] ([int]$len)))
    Remove-Item -LiteralPath $Path -Force
    if (Test-Path -LiteralPath $Path) { throw ('the answer file is still there after it was deleted: ' + $Path) }
    Write-Host ('answer file: read (' + (@($found.Keys | Sort-Object) -join ', ') + '), overwritten and deleted: ' + $Path)
    return $found
}

function ConvertTo-SecurePassword([string] $Plain) {
    $s = New-Object Security.SecureString
    foreach ($ch in $Plain.ToCharArray()) { $s.AppendChar($ch) }
    $s.MakeReadOnly()
    return $s
}

# An SD verb that asks for a password twice on its own hidden prompts (SDSYS_PW_SETUP, MODIFY.PASSWORD) is given the answer
# through a PowerShell PIPE - never on a command line, which Win32_Process.CommandLine would show, and never in a file.
# MEASURED on clone 201, 4 Dec 26: a redirected stdin FILE (Start-Process -RedirectStandardInput) set nothing, as "cmd < file"
# ends sd.exe at its first prompt; a pipe of two CR LF lines gave "New password" the password and "Repeat" an EMPTY line (SD
# reads a line at CR, so the LF is a second line); ONE piped item, the two answers joined by a bare CR, with no byte-order mark
# ($OutputEncoding ASCII), gave "Password set for account SDSYS".  The verb's output is printed with the password masked.  The
# same internal marker as the asking path.
function Invoke-SdAnswered([string[]] $SdArgs, [string] $Plain) {
    . (Join-Path $PSScriptRoot 'internal-marker.ps1')
    $marked = $false
    $keepEnc = $OutputEncoding
    $keepEap = $ErrorActionPreference
    try {
        $marked = Set-SdInternalMarker -SdsysDir $SysDir -Writer 'finish-install'
        $OutputEncoding = New-Object System.Text.ASCIIEncoding
        $ErrorActionPreference = 'Continue'      # sd.exe's stderr must not become a terminating error
        $out = (($Plain + "`r" + $Plain) | & $SdExe @SdArgs 2>&1 | ForEach-Object { [string]$_ }) -join "`n"
        $code = $LASTEXITCODE
        Write-Host ($out.Replace($Plain, '<password>'))
        return $code
    }
    finally {
        $OutputEncoding = $keepEnc
        $ErrorActionPreference = $keepEap
        if ($marked) { $null = Remove-SdInternalMarker -SdsysDir $SysDir }
    }
}

$Answers = $null
if ($AnswerFile -ne '') {
    try { Start-Transcript -Path (Join-Path (Join-Path $env:ProgramData 'SD') 'finish-install-silent.log') -Force | Out-Null } catch { }
    Write-Host ('finish-install: a silent install, answers from ' + $AnswerFile)
    if (-not (Test-Path -LiteralPath $AnswerFile -PathType Leaf)) {
        Write-Host ('ERROR: the answer file is not there: ' + $AnswerFile)
        exit 1
    }
    try { $Answers = Read-AnswerFile $AnswerFile }
    catch { Write-Host ('ERROR: the answer file: ' + $_.Exception.Message); exit 1 }
    if (-not $Answers.ContainsKey('sdsys-password') -or ($Answers['sdsys-password'] -eq '')) {
        Write-Host 'ERROR: the answer file gives no sdsys-password, so SDSYS would have a password nobody knows.  Nothing was set.'
        exit 1
    }
    foreach ($k in @('sdsys-password', 'sdsys-sd-password', 'account-password')) {
        if ($Answers.ContainsKey($k) -and ($Answers[$k] -ne '') -and -not (Test-PasswordComplex -Password $Answers[$k])) {
            Write-Host ('ERROR: ' + $k + ': ' + $script:PwRuleText + '  Nothing was set.')
            exit 1
        }
    }
}

Write-Host ''
Write-Host 'SD Core is installed.' -ForegroundColor White
Write-Host '====================='
Write-Host ''

# 18 Sep 26 - WHAT THIS WINDOW SAYS NOW, AND WHY IT SAYS LESS THAN IT DID.  It
# used to describe the account and send the reader to install-sdsys.log for the
# password.  Now it either ASKS for that password or says which case this is.
# Write-Wrapped is used for the text deliberately: these are the page's own
# 19 Sep 26 - RELEASE_1.1 70.  THE INSTALLING USER'S SD PASSWORD, ASKED HERE
# AND REQUIRED.
#
# WHY IT IS ASKED AT ALL, when the 18 Sep ruling was that the install asks for
# NO SD password.  That ruling's reason was "the installing user has already
# logged in to the OS with a password, and that login reaches their SD account"
# - TRUE, AND ONLY ABOUT THE CONSOLE.  RELEASE_1.1 68 then gave every account
# ssh and the API by DEFAULT, so the install was handing out routes the account
# could not authenticate on.  The owner's ruling, 19 Sep 2026: ask during the
# install and say it is only needed for remote access.
#
# ATTACH IS THE ONLY PATH THAT PRODUCES A CREDENTIAL-LESS ACCOUNT, which is why
# one prompt closes the whole hole.  An ordinary CREATE.ACCOUNT calls
# !set_passwd, which writes the Windows password AND $cred (createa:72, :844);
# ATTACH deliberately skips it, because the Windows account already exists and
# is not ours to touch.  So exactly one account per machine lands here.
#
# THE PASSWORD IS NEVER AN ARGUMENT.  SET_ACC_PASSWORD's own header states that
# as a rule and refuses a trailing token on purpose - "a second word is more
# likely a password than a keyword".  So MODIFY.PASSWORD is STARTED in this
# window and asks for itself, twice, hidden; nothing here ever holds the
# plaintext, and it cannot reach a command line, a log or the command stack.
#
# -QUIET SUPPRESSES THE VERB'S OWN EXPLANATORY PARAGRAPH, which this window has
# already given in its own words.  PRE_RELEASE_FIXES 155 added the switch for
# exactly this caller.
#
# REQUIRED MEANS ASKED AGAIN, NOT ENFORCED - and the difference is stated rather
# than hidden.  Nothing in an installer can stop somebody closing the window, so
# "required" here is: ask, verify a credential actually appeared, and ask again
# if it did not, up to $maxTries.  After that it prints the one command that
# puts it right rather than looping forever at somebody who has decided not to.
# 21 Nov 26 - RELEASE_1.1 378.  Does this $cred record hold a credential, by the test set_acc_password and LOGIN use: field 5
# (CRED$STOREDKEY) not empty.  No file is no credential.  A file this window cannot read keeps the old answer, "set", so a password
# nobody here has seen is never offered for replacement; this window is elevated and $cred grants Administrators full control.
function Test-SdCredentialSet {
    param([Parameter(Mandatory = $true)] [string] $Path)
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { return $false }
    try   { $fields = @(Get-Content -LiteralPath $Path -ErrorAction Stop) }
    catch { return $true }
    return (($fields.Count -ge 5) -and ($fields[4].Trim() -ne ''))
}

function Set-AttachedAccountPassword {
    param(
        [Parameter(Mandatory = $true)] [string] $Account,
        [int] $MaxTries = 3
    )

    $credDir  = Join-Path $SysDir '$cred'
    $credFile = Join-Path $credDir $Account.ToLower()

    # THE STORE IS READABLE HERE AND NOWHERE ELSE: secure-cred.ps1 locks $cred
    # to SYSTEM and Administrators, so this test works only because this window
    # is elevated - the same token the password step itself needs.
    #
    # ALREADY SET IS NOT A FAILURE AND MUST NOT BE OVERWRITTEN.  On a reinstall
    # over a tree whose accounts were kept, the credential is the one the person
    # has been using; asking again would replace a working password with a
    # freshly invented one, which is the fault the sixteenth pass had to fix for
    # SDSYS.  Here it is CHECKABLE, so it is checked rather than reasoned about.
    # 21 Nov 26 - RELEASE_1.1 378: SET BY SD'S OWN TEST, NOT BY THE FILE BEING THERE.  set_acc_password and LOGIN count a credential
    # only when the record's field 5 (CRED$STOREDKEY, int$keys.h) is not empty, so a record of another version or an empty file read
    # as "no password" there and as "already set" here.  A field mark is a line in a directory-file record, so field 5 is line 5.
    if (Test-SdCredentialSet -Path $credFile) {
        Write-Wrapped -Text "The account $Account already has an SD Core password."
        Write-Host ''
        return $true
    }

    # 20 Sep 26 - SHORTENED WITH THE REST OF THE INSTALLER'S SCREENS (owner: "too
    # verbose ... only what the user needs to know").  The one fact that must
    # survive is that this is NOT the Windows password and is only needed from
    # ANOTHER COMPUTER - it is what stops a person reading "password" and
    # changing their Windows one, or skipping a prompt they do need.
    # 20 Sep 26 LATER STILL - OWN HEADER LINE REMOVED; the "2 of 2" section
    # header that now wraps this call names the account instead, matching the
    # PASSWORDS-manifest layout above Set-SdsysPassword.
    # 21 Sep 26 - "This is not your Windows password." SHORTENED TO "For SD
    # Core, not Windows." - owner's template for this exact section. THE
    # PROMPTS THIS FUNCTION STARTS ("New password:" / "Repeat new password:")
    # ARE NOT TOUCHED: they are not printed by this script at all.  sd.exe
    # runs MODIFY.PASSWORD as a child process with inherited console I/O, and
    # those two lines are `display` statements in sdsys/gpl.bp/set_acc_password
    # (messages 10090/10091 area) - the same verb every account's password
    # change in SD Core uses, on both ports.  Renaming them is a product wording
    # change with a much wider blast radius than this installer screen, not a
    # layout change, and is deliberately out of scope here.
    Write-Wrapped -Text 'For SD Core, not Windows.'
    Write-Host ''

    for ($try = 1; $try -le $MaxTries; $try++) {
        try {
            # THE ACCOUNT IS ITS OWN ARGUMENT, not glued into a string: sd.c
            # joins argv from the first non-switch onward, so three elements
            # arrive as "MODIFY.PASSWORD <account>".
            #
            # IT NEEDS THE ELEVATED TOKEN AND HAS IT TWICE OVER - sd.c calls
            # check_admin() before accepting a command line at all, and
            # SET_ACC_PASSWORD refuses an account other than your own without
            # K$ADMINISTRATOR.  This runs on Setup's token.
            #
            # ***-internal IS WHAT MAKES THE VERB REACHABLE, AND LEAVING IT OUT
            # IS WHY THE FIRST BUILD OF THIS STEP FAILED ON A REAL INSTALL***
            # with "MODIFY.PASSWORD is not in your VOC", three times, exactly as
            # designed and to no purpose.  MODIFY.PASSWORD lives in
            # sdsys/voc_template, NOT in sdsys/newvoc - it is an SDSYS verb, and
            # an ordinary account's vocabulary does not contain it.  sd.c:607-612
            # sets forced_account = "SDSYS" for an internal session, which is the
            # whole reason attach-account.ps1 can call CREATE.ACCOUNT (also
            # voc_template-only) from the same installer.
            #
            # THE CODE THIS WAS RESTORED FROM DID NOT NEED IT, AND ITS OWN
            # COMMENT SAID WHY: under PRE_RELEASE 56's model an elevated session
            # LANDED IN SDSYS, so the verb was already in reach.  RELEASE_1.1 64
            # narrowed that landing to the Windows SDSYS account, so an elevated
            # session of the installing user now lands in their OWN account.  The
            # restored code carried a precondition 64 had removed.
            #
            # AND IT CHANGES WHAT IS ASKED, FOR THE BETTER: from SDSYS this is
            # setting SOMEBODY ELSE'S password, which SET_ACC_PASSWORD does NOT
            # require the current one for - "an administrator resetting a
            # forgotten password does not know it".  So the person types the new
            # password twice and is never asked for one they do not have.
            # RELEASE_1.1 82 (D2').  LOGIN admits an "sd -internal" session only
            # against a one-shot marker, which it deletes on admission; this writes
            # one immediately before the session and removes it afterwards in case
            # sd never consumed it.
            . (Join-Path $PSScriptRoot 'internal-marker.ps1')
            $marked = Set-SdInternalMarker -SdsysDir $SysDir -Writer 'finish-install'
            try {
                $p = Start-Process -FilePath $SdExe `
                        -ArgumentList '-internal', '-QUIET', 'MODIFY.PASSWORD', $Account `
                        -NoNewWindow -Wait -PassThru -ErrorAction Stop
            }
            finally {
                if ($marked) { $null = Remove-SdInternalMarker -SdsysDir $SysDir }
            }
            $null = $p
            Write-Host ''
        }
        catch {
            Write-Host ''
            Write-Host ('ERROR: SD Core could not be started: ' + $_.Exception.Message)
            break
        }

        # ***KEEP THIS CHECK.  IT IS THE ONE THAT CAUGHT THE 24 Aug 2026
        # REGRESSION***, when a login-path change meant the prompt never
        # appeared and the step passed anyway.  It covers the whole class: a
        # verb that was refused, a session that never started, a $cred that was
        # not writable, and an empty line typed at the prompt.
        if (Test-Path -LiteralPath $credFile) {
            # 21 Sep 26 - NO "Password set." HERE ANY MORE - it duplicated
            # SET_ACC_PASSWORD's own "Password set for account X", which this
            # window already shows (inherited console I/O from the sd.exe
            # child above). The blank line at line 587 already separates it
            # from what comes next; this branch only needs to return.
            return $true
        }

        if ($try -lt $MaxTries) {
            Write-Wrapped -Text 'ERROR: No password was set.  A password is required - trying again.'
            Write-Host ''
        }
    }

    # THE ESCAPE IS NAMED, NOT SILENT.  An account with no credential still
    # works at this keyboard, so the install is not broken - but it cannot be
    # reached remotely, and SD Core will ask again at the next ELEVATED sign-in.
    # 19 Sep 26 - THIS SENTENCE HAS BEEN WRONG IN BOTH DIRECTIONS IN ONE DAY,
    # WHICH IS WHY IT CARRIES A NOTE.  It first said "type MODIFY.PASSWORD",
    # which the reader could not do - the verb was in voc_template only.
    # RELEASE_1.1 71 then put it in newvoc on the owner's ruling, so they CAN,
    # but only for their OWN account: set_acc_password:123-126 refuses another
    # account without K$ADMINISTRATOR.  The qualifier is the whole point and
    # must not be dropped the next time this is tidied.
    Write-Wrapped -Text "ERROR: No SD Core password was set for $Account.  Set one with  MODIFY.PASSWORD  in SD Core."
    Write-Host ''
    return $false
}

# words, and gplbld/test-wraptext-units.ps1 lifts the function out of this file.
# 20 Sep 26, LATER - THE OPENING LINE ("SDSYS is the administrator account: sign in as
# SDSYS and start SD Core from an ELEVATED prompt") IS GONE: it is how to USE SD, not
# part of installing it, and the owner's rule puts that in the installation
# documentation.  The window goes straight to the password question.

# 20 Sep 26 LATER STILL - A MANIFEST AND NUMBERED SECTIONS, MATCHING SD CORE
# FOR LINUX'S INSTALLER LAYOUT.  Owner, looking at this exact screen next to
# Linux's: same shape wanted, not the same wording or count - Windows asks
# two passwords, not three, because there is no separate SD-side SDSYS
# credential here the way Linux has one (RELEASE_1.1 64's admin-at-login
# model). Each numbered section below still carries its own case-specific
# text (existing vs generated, skip vs always-ask); this block only prints
# what is coming and states the shared password rule once instead of per
# section.
$SdsysAsks  = $SdsysCode -in 0, 2
$AttachAsks = ($AttachCode -in 0, 2) -and ($AttachUser -ne '')
# 03 Dec 26 - a silent install asks nothing: what would have been asked is remembered, then done from the answer file below.
$SilentSdsysSd = $SdsysAsks
$SilentAttach  = $AttachAsks
if ($null -ne $Answers) { $SdsysAsks = $false; $AttachAsks = $false; $AttachCode = -1 }
if ($SdsysAsks -or $AttachAsks) {
    # 21 Sep 26 - NO TOP SEPARATOR, JUST THE BLANK LINE ABOVE THIS AND BELOW
    # THE HEADER, MATCHING THE OWNER'S OWN REVISED TEMPLATE.  "-----" is now
    # only what OPENS and CLOSES each numbered section below, not the manifest
    # itself - the manifest's own edges are blank lines, like the page's own
    # top header.  Likewise no closing separator after the rule: the "1 of 2"
    # section immediately below opens with its own.
    Write-Host 'PASSWORDS.' -ForegroundColor White
    Write-Host ''
    $n = 0
    if ($SdsysAsks)  { $n++; Write-Host ($n.ToString() + '. the local Windows sdsys account   - administration account') }
    # 03 Dec 26 - RELEASE_1.1 433: and SDSYS's SD Core password, asked here as SD Core for Linux's installer asks it.
    if ($SdsysAsks)  { Write-Host ''; $n++; Write-Host ($n.ToString() + '. the SDSYS SD Core account        - ssh and remote API access') }
    if ($AttachAsks) {
        if ($SdsysAsks) { Write-Host '' }
        $n++; Write-Host ($n.ToString() + '. your SD Core account              - remote API access')
    }
    Write-Host ''
    Write-Wrapped -Text $script:PwRuleText
    Write-Host ''
}
$SdsysStep = 0
if ($SdsysAsks) {
    $SdsysStep++
    Write-Host '---------------------------------------------------------------'
    Write-Host ("$SdsysStep of " + [Math]::Max($n, 1) + ': Password for the local Windows sdsys account')
    Write-Host '---------------------------------------------------------------'
    Write-Host ''
}

$SdsysLog = Join-Path (Join-Path $env:ProgramData 'SD') 'install-sdsys.log'
$SilentFailed = $false
if ($null -ne $Answers) {
    # 03 Dec 26 - the silent install: SDSYS's Windows password from the answer file, read back by Windows' own refusal or not.
    if ($SdsysCode -in 0, 2) {
        try {
            Set-LocalUser -Name 'SDSYS' -Password (ConvertTo-SecurePassword $Answers['sdsys-password']) -ErrorAction Stop
            Write-Host 'SDSYS Windows password: set from the answer file.'
            try { Add-Content -Path $SdsysLog -Value ((Get-Date -Format 's') + '  the generated password was REPLACED by the answer file''s.') } catch { }
        } catch {
            Write-Host ('ERROR: Windows refused the answer file''s SDSYS password: ' + $_.Exception.Message)
            $SilentFailed = $true
        }
    } else {
        Write-Host ('ERROR: no SDSYS account to set a password on (install-sdsys.ps1 exit ' + $SdsysCode + '; install-sdsys.log says why).')
        $SilentFailed = $true
    }
    $SdsysCode = -2      # the asking switch below has nothing to do (-2: done by the silent path; says nothing)
}
switch ($SdsysCode) {
    -2 { }
    0 {
        Set-SdsysPassword -LogFile $SdsysLog
    }
    2 {
        # 18 Sep 26, later still - THE OWNER'S SECOND RULING: THE PROMPT IS OWED
        # HERE TOO.  "SDSYS already exists" is the case his machine is in, and
        # the twelfth pass's "a reinstall cannot overwrite a working password"
        # assumed the existing password was known to somebody - the 21:28:44 run
        # measured that it was not, and the log it was written to is overwritten
        # per run.  Without a password entered at install time there is no way
        # to manage SD at all, so the window asks on both codes that mean the
        # account EXISTS (0 made, 2 already there) and leaves the asking-out to
        # the empty line, which says what keeping means.
        Set-SdsysPassword -LogFile $SdsysLog -Existing
    }
    default {
        Write-Wrapped -Text ('No SDSYS password was set here.  install-sdsys.log beside the data ' +
            'tree says why.')
        Write-Host ''
    }
}

# ---------------------------------------------------------------------------
# 03 Dec 26 - RELEASE_1.1 433 (deviation record row 36, a choice, not OS): SDSYS'S SD CORE PASSWORD, the one ssh and the SD API
# check (SCRAM, never the Windows password).  SD Core for Linux's installer asks it; Windows asked it only at SDSYS's first console
# sign-in (LOGIN, 10089), which still asks when nobody answers here.  The 20 Sep note above ("two passwords, not three, because there
# is no separate SD-side SDSYS credential here") predates S.256, which gave SDSYS one.  MODIFY.PASSWORD cannot set it from here
# (only SDSYS may set another account's), so gpl.bp SDSYS_PW_SETUP does, through !CRED_SET, under the one-shot internal marker, on
# this console: LOGIN's prompt and rule.  Enter keeps a password SDSYS has, or leaves the first sign-in to ask.  Its last line says
# what happened, and $cred is read afterwards rather than believed.
if ($SdsysAsks) {
    $SdsysStep++
    Write-Host '---------------------------------------------------------------'
    Write-Host ("$SdsysStep of " + [Math]::Max($n, 1) + ': SD Core password for SDSYS (ssh and remote API)')
    Write-Host '---------------------------------------------------------------'
    Write-Host ''
    $sdsysCred = Join-Path (Join-Path $SysDir '$cred') 'sdsys'
    $hadCred = Test-SdCredentialSet -Path $sdsysCred
    if ($hadCred) { Write-Wrapped -Text 'SDSYS already has an SD Core password.  Press Enter to keep it, or type a new one.' }
    else { Write-Wrapped -Text 'For SD Core, not Windows.  Press Enter to set it at SDSYS''s first sign-in instead.' }
    Write-Host ''
    try {
        . (Join-Path $PSScriptRoot 'internal-marker.ps1')
        $marked = Set-SdInternalMarker -SdsysDir $SysDir -Writer 'finish-install'
        try {
            $p = Start-Process -FilePath $SdExe -ArgumentList '-internal', '-QUIET', 'RUN', 'gpl.bp', 'SDSYS_PW_SETUP' `
                    -NoNewWindow -Wait -PassThru -ErrorAction Stop
        }
        finally {
            if ($marked) { $null = Remove-SdInternalMarker -SdsysDir $SysDir }
        }
        $null = $p
    }
    catch {
        Write-Host ('ERROR: SD Core could not be started: ' + $_.Exception.Message)
    }
    Write-Host ''
    if (-not (Test-SdCredentialSet -Path $sdsysCred)) {
        Write-Wrapped -Text 'SDSYS has no SD Core password yet.  It is asked at SDSYS''s first sign-in.'
        Write-Host ''
    }
}

# ---------------------------------------------------------------------------
# 19 Sep 26 - AND THE INSTALLING USER'S OWN SD PASSWORD, RELEASE_1.1 70.
#
# AFTER SDSYS, because that is the order they matter in: SDSYS is how the
# machine is administered and this is how the person uses it from elsewhere.
#
# BOTH CODES THAT MEAN THE ACCOUNT EXISTS ARE ASKED - 0 made, 2 already there -
# and unlike the SDSYS block above, the "already there" case does not have to be
# reasoned about: the function READS $cred and leaves a credential that is
# already set alone.  A reinstall over kept accounts therefore cannot overwrite
# a working password, which is the fault the sixteenth pass had to fix for SDSYS
# precisely because a Windows password cannot be inspected that way.
if ($AttachAsks) {
    $AttachStep = $SdsysStep + 1     # 03 Dec 26: $SdsysStep counts both SDSYS sections (RELEASE_1.1 433)
    Write-Host '---------------------------------------------------------------'
    Write-Host ("$AttachStep of " + [Math]::Max($n, 1) + ": Password for $AttachUser" + "'s SD Core account")
    Write-Host '---------------------------------------------------------------'
    Write-Host ''
}
switch ($AttachCode) {
    { $_ -in 0, 2 } {
        if ($AttachUser -ne '') {
            $null = Set-AttachedAccountPassword -Account $AttachUser
        }
        else {
            # THE NULL CASE, REFUSED OUT LOUD.  A code saying an account exists
            # with no name to go with it is a wiring fault in sd.iss, not a
            # normal path, and setting a password on a guessed name is the exact
            # danger the old -User default was condemned for.
            Write-Wrapped -Text ('ERROR: Setup reported that an account was attached but did not say ' +
                'whose, so no password was asked for.  Start SD Core from an ELEVATED prompt and ' +
                'it will ask.')
            Write-Host ''
        }
    }
    default {
        # 1, 3 or -1.  Nothing is said about a password for an account that was
        # not made - attach-account.log already carries why, and sd.iss's own
        # closing dialog names the recovery.  A hand run of this script lands
        # here too, which is why it is silence rather than a warning.
    }
}

# ---------------------------------------------------------------------------
# 03 Dec 26 - THE SILENT INSTALL'S TWO SD CORE PASSWORDS, each given to the verb that asks for it on its own hidden prompts (on
# standard input, Invoke-SdAnswered) and then READ BACK in $cred, as the asking path reads it: a verb that set nothing fails here.
# A blank answer is the asking path's Enter: SDSYS's is asked at its first sign-in, the account's is set later with MODIFY.PASSWORD.
if ($null -ne $Answers) {
    $sdsysCred = Join-Path (Join-Path $SysDir '$cred') 'sdsys'
    if ($SilentSdsysSd -and $Answers.ContainsKey('sdsys-sd-password') -and ($Answers['sdsys-sd-password'] -ne '')) {
        try {
            $rc = Invoke-SdAnswered @('-internal', '-QUIET', 'RUN', 'gpl.bp', 'SDSYS_PW_SETUP') $Answers['sdsys-sd-password']
            Write-Host ''
            Write-Host ('SDSYS_PW_SETUP exit ' + $rc)
        } catch { Write-Host ('ERROR: SD Core could not be started: ' + $_.Exception.Message) }
        if (Test-SdCredentialSet -Path $sdsysCred) { Write-Host 'SDSYS SD Core password: set from the answer file.' }
        else { Write-Host 'ERROR: SDSYS SD Core password: the answer file gave one and none is set.'; $SilentFailed = $true }
    } else {
        Write-Host 'SDSYS SD Core password: none in the answer file; asked at SDSYS''s first sign-in.'
    }
    if ($SilentAttach -and $Answers.ContainsKey('account-password') -and ($Answers['account-password'] -ne '')) {
        $acctCred = Join-Path (Join-Path $SysDir '$cred') $AttachUser.ToLower()
        if (Test-SdCredentialSet -Path $acctCred) {
            Write-Host ($AttachUser + ' already has an SD Core password; the answer file''s is not used (as Enter keeps it).')
        } else {
            try {
                $rc = Invoke-SdAnswered @('-internal', '-QUIET', 'MODIFY.PASSWORD', $AttachUser) $Answers['account-password']
                Write-Host ''
                Write-Host ('MODIFY.PASSWORD exit ' + $rc)
            } catch { Write-Host ('ERROR: SD Core could not be started: ' + $_.Exception.Message) }
            if (Test-SdCredentialSet -Path $acctCred) { Write-Host ($AttachUser + ' SD Core password: set from the answer file.') }
            else { Write-Host ('ERROR: ' + $AttachUser + ' SD Core password: the answer file gave one and none is set.'); $SilentFailed = $true }
        }
    } elseif ($SilentAttach) {
        Write-Host ($AttachUser + ' SD Core password: none in the answer file; set it later with MODIFY.PASSWORD.')
    }
    $Answers = @{ silent = $true }     # the passwords leave this process's variables
}

# ---------------------------------------------------------------------------
# 13 Nov 26 - RELEASE_1.1 281: THE TASK SCHEDULER FOLDER \SD, MADE NOW, SYSTEM AND ADMINISTRATORS ONLY.  Scheduled jobs (SET.JOB) and
# remote administration put tasks there that run as SDSYS or SYSTEM, and any signed-in user may otherwise create \SD first (measured;
# sd-taskfolder.ps1's header).  Made here, at install, there is no such window.  An existing \SD owned by SYSTEM, Administrators or one of
# its members is tightened; any other is left alone and named, and both features refuse it until it is deleted.  Silent when all is well.
try {
    . (Join-Path $PSScriptRoot 'sd-taskfolder.ps1')
    $tsSvc = New-Object -ComObject Schedule.Service
    $tsSvc.Connect()
    $null = Initialize-SdTaskFolder $tsSvc
}
catch {
    Write-Wrapped -Text ('Task Scheduler folder \SD: ' + $_.Exception.Message)
    Write-Host ''
}

# ---------------------------------------------------------------------------
# 13 Nov 26 - RELEASE_1.1 282: the install no longer opens remote administration (RELEASE_1.1 202's -RemoteAdmin step is gone).  Owner,
# 13 Nov 2026: it is delivered off and is "just an available feature that can be turned on" - REMOTE.SDSYS ON at SDSYS's console.

# ---------------------------------------------------------------------------
# AND ON TO THE CHECK.  Called rather than launched: same window, same console,
# and its exit code becomes this script's, so anything reading the result of the
# finishing step gets the check's verdict rather than "the launcher started".
if (-not (Test-Path -LiteralPath $Check)) {
    Write-Host ("ERROR: The installation check is missing - expected " + $Check)
    Write-Host ''
    # PAUSE HERE TOO.  Every other ending is check-install's, which waits for a
    # key of its own; this one returns without ever reaching it.  Since -NoExit
    # went, an unpaused exit closes the window instantly - so the one message
    # that reports a broken install would be the only one nobody could read.
    if (-not [Console]::IsInputRedirected) {
        # ReadKey BLOCKS rather than throwing when there is no console - see the
        # note in check-install.ps1's Finish().  IsInputRedirected is the guard.
        Write-Host 'Press any key to close this window.' -ForegroundColor Cyan
        try   { $null = $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown') }
        catch { }
    }
    Write-Host ''
    exit 2
}

if ($null -ne $Answers) {
    # 03 Dec 26 - the silent install: the check answers its own question and never waits for a key (nobody is there).
    & $Check -Yes -NoPause
    $checkCode = $LASTEXITCODE
    Write-Host ('finish-install: silent install done; check-install exit ' + $checkCode + $(if ($SilentFailed) { '; a password step FAILED (above)' } else { '' }))
    try { Stop-Transcript | Out-Null } catch { }
    if ($SilentFailed) { exit 1 }
    exit $checkCode
}
& $Check -Yes:$Yes
exit $LASTEXITCODE
