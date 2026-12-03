# allow-ssh-groups.ps1 - the second layer of the ssh-only model: decide who may
# ssh into this machine at all.  PROJECT_STATUS.md 5.6.2.
#
#   powershell -ExecutionPolicy Bypass -File allow-ssh-groups.ps1 -Installed write the block and restart sshd
#   powershell -ExecutionPolicy Bypass -File allow-ssh-groups.ps1 -Check     print what it would write, touch nothing
#   powershell -ExecutionPolicy Bypass -File allow-ssh-groups.ps1 -Remove    take SD's block back out
#   powershell -ExecutionPolicy Bypass -File allow-ssh-groups.ps1 -RepairForceCommand   an upgrade's repair (below)
#   powershell -ExecutionPolicy Bypass -File allow-ssh-groups.ps1 -ListenLocal  sshd on 127.0.0.1 and ::1 only (RELEASE_1.1 439)
#   powershell -ExecutionPolicy Bypass -File allow-ssh-groups.ps1 -ListenAny    take that out again
#
# 30 Nov 26 - RELEASE_1.1 411 (owner: "Yes, both before 2.0-1"; "Yes, repair on upgrade").  sshd runs a forced command as ONE
# line, "<DefaultShell> <option> <text>", so the quoted long path ForceCommand "C:\Program Files\SD\usr\bin\sd.exe" worked
# under cmd only: under PowerShell every login failed ("C:\Program" not recognized, ACEVM 30 Nov), under Git bash too.  The
# text is now sd.exe's 8.3 short path with forward slashes (Get-ForceCommandText), which runs under all three
# (test-forcecommand-units.py drives each through CreateProcess).  A volume keeping no 8.3 names leaves only the quoted
# long path, and this script then says the ssh server must use cmd.  An upgrade never rewrites the block (sd.iss runs
# -Installed only when not TrueUpgrade), so -RepairForceCommand rewrites ONLY the ForceCommand lines that run SD inside
# SD's two fences (this block and remote-admin.ps1's), checks with sshd -T, puts the original back if sshd refuses,
# and restarts sshd only if a line changed.  Nothing else in the file moves: who may connect is as it was.
#
# Exit 0 done (or nothing to do), 1 failed, 2 refused - see "WHEN IT REFUSES".
#
# 17 Nov 26 - from Linux 1557e270 (S.62 LC3): the block ends with a key arm,
# "Match Group sdsshnokey ... / PubkeyAuthentication no" - see "KEY SIGN-IN"
# above Get-KeyArm.
#
# 27 Aug 26 - -Installed ADDED TO THE FIRST LINE ABOVE, WHICH HAD BEEN WRONG
# since the 21 Aug change of what that switch asserts.  The bare form documented
# here writes nothing: the test at the foot of this file exits 2 without it.
# -Check and -Remove return before that test and are right as written.
# PRE_RELEASE_FIXES.md 33.
#
# The deny rights in deny-logon.ps1 say where an account may NOT log in.  This
# says who may ssh.  Two independent controls: an account has to be in an
# allowed group AND not be denied the console, and neither one implies the
# other.  Suggested by the repository owner, 14 Aug 2026.
#
# WHEN IT REFUSES, and why refusing is the point.
#
#   1. If -Installed was not passed.  WHAT THAT SWITCH ASSERTS CHANGED ON
#      21 Aug 2026 and the old wording is kept here because it was wrong in a
#      way worth seeing: it said "SD did not install this ssh server", and the
#      installer only offered the task under Check: SshServerAbsent.
#
#      THAT MADE THE TASK A ONE-SHOT.  SD's own first install puts sshd.exe on
#      the machine for ever, uninstall always strips SD's block, and
#      SshServerAbsent asks what was true BEFORE the install began - so after
#      the first cycle the task could never be offered again, and this machine
#      was found on 21 Aug 2026 with a stock sshd_config: no AllowGroups and,
#      worse, no ForceCommand, so an sdsshonly account got a PowerShell prompt.
#
#      SO -Installed NOW MEANS "AN ADMINISTRATOR ASKED FOR THIS", and the task
#      is offered on any machine.
#
#      CORRECTED 24 Aug 2026 - the previous wording here said the task was
#      "unticked by default" and that this backstopped PROJECT_STATUS.md 5.9's
#      "never reconfigure an ssh server we did not install".  Neither half
#      held.  sd.iss:210 carries no Flags: unchecked, so the task is TICKED by
#      default (sd.iss:181-186 records the deliberate flip: "the model is what
#      SD expects to be running under rather than an option somebody
#      remembers").  What is actually left carrying 5.9 is REFUSAL 2 BELOW -
#      the existing-Allow/Deny check - plus the description at sd.iss:210
#      naming scp and sftp as the sharp edges.  On a machine with sshd but
#      NO Allow/Deny line, the default tick will apply the block on the next
#      install unless the administrator unticks it in the wizard.  That is
#      the exposure PROJECT_STATUS.md 5.9 leaves as an owner decision.
#
#      Running this script by hand still needs -Installed, which is what
#      keeps it from being a thing that happens by accident from the CLI.
#   2. If sshd_config already restricts who may connect.  An existing
#      AllowGroups, AllowUsers, DenyGroups or DenyUsers line is somebody's
#      policy, and merging into it blind is how you either widen it silently or
#      lock its author out.  SD's OWN block is exempt: it is fenced by the
#      markers below, so re-running replaces it rather than stacking.
#
# 18 Sep 26, LATER THE SAME DAY - ***THE RESULT STANDS BUT THE REASON CHANGED:
# RELEASE_1.1 64 REMOVES THE TIERS.***  The list stays sdssh-alone, not because
# an administrator has no remote door (64 gives every account ssh), but because
# routes are per-account memberships and no account is special: ssh admission
# is the account's own sdssh grant, and a Windows administrator's SD account is
# an ordinary account.  The 58 entry below is kept as the record of the
# earlier ruling; DisableForwarding stays under either model.
#
# 18 Sep 26 - ***ADMINISTRATORS ARE NOT IN THIS LIST ANY MORE. THE CONSOLE IS
# THE ONLY DOOR THEY HAVE.***  Owner's ruling, 18 Sep 2026, asked for as "the
# most secure solution that is possible": an administrator gets NO remote door,
# neither ssh nor the API, and losing LOCAL admin ssh is accepted - "ssh on the
# local machine is a convenience for us, but we can use a virtual machine to
# test ssh instead.  I don't have any problem with it not being available on the
# local computer."  RELEASE_1.1_FIXES.md 58.
#
# ***THE ARGUMENT THAT STOOD HERE WAS SOUND AND IS KEPT, BECAUSE ONLY ITS
# PREMISE DIED.***  It read: "THE LIST MUST INCLUDE ADMINISTRATORS, or the
# machine's own administrator loses ssh - the caution in 5.6.2"; and, on
# 5 Sep 26, "AND 167 IS NOT A REASON TO TAKE IT OUT.  READ THIS BEFORE YOU DO.
# ... THAT WOULD BREAK THE RULING RATHER THAN ENFORCE IT.  The owner's
# refinement of the same day keeps LOCAL ssh working for an administrator - 'if
# I am at the console, everything works, only remote access is denied' - and
# AllowGroups cannot tell one from the other: it matches on the GROUP, not the
# source, so removing the entry takes loopback with it."  ***EVERY WORD OF THAT
# IS STILL TRUE.  WHAT CHANGED IS THAT LOOPBACK ssh IS NO LONGER WANTED***, so
# the property AllowGroups cannot express is one nobody needs expressed.  The
# same paragraph also said the "Match Address 127.0.0.1,::1" hardening "IS THE
# OWNER'S TO ASK FOR" - he asked for more than it, and a group line he now gets
# to write plainly is safer than a Match block whose scope runs to end of file.
#
# ***AND LOGIN'S PEER TEST STAYS.***  PRE_RELEASE 170 is witnessed (b126) and is
# not being retired: it now guards a door the transport has already shut, which
# is the arrangement to want.  What is NOT acceptable is a single layer, and the
# reason is in the next paragraph.
#
# 18 Sep 26 - ***DisableForwarding, BECAUSE ForceCommand DOES NOT CONSTRAIN A
# FORWARD AND THE API'S PEER TEST CANNOT SEE THROUGH ONE.***  verify-apiremote
# wrote this down on 5 Sep and nothing acted on it: "an 'ssh -L' tunnel
# terminates on this host, so a tunnelled API connection is accepted FROM
# 127.0.0.1 and this gate reads it as local.  No peer test can see through
# that; it is an sshd matter".  Measured 18 Sep 2026 on this machine:
# sshd_config line 58 read "#AllowTcpForwarding yes" - commented, so the default
# (yes) applied - PermitOpen was unset, and "ssh -N" opens no session channel at
# all, so ForceCommand is never consulted on that path.  So any sdssh member
# could have sshd open a connection to 127.0.0.1:4247 on their behalf.
#
#   - DisableForwarding covers tcp, StreamLocal, agent, X11 and tun in one
#     keyword rather than four that can drift apart.  It is a recognised keyword
#     in the shipped server - OpenSSH_for_Windows_9.5p2, and the keyword table
#     was checked in the binary against a negative control.
#   - It is GLOBAL, like ForceCommand and for the same reason: the rule is about
#     the route in, not about who took it.  Nothing in gplbld forwards - the one
#     match across the directory was verify-apiremote's comment above - so no
#     verifier pays for this.
#   - scp and sftp were already gone with ForceCommand; this takes port
#     forwarding, which was the half that survived it.
#
# ***TWO INDEPENDENT LAYERS, DELIBERATELY.***  Administrators leave sdapi in the
# same change (CREATEA, MODIFYA), so a tunnelled connection now reaches a door
# that admits no administrator even if it believes the peer is local.  Either
# layer alone would hold; neither alone is where the boundary should rest.
#
# ***AND SSH_CLIENT ONLY WORKS AS A SECURITY SIGNAL WHILE THIS FILE LEAVES THE
# ENVIRONMENT ALONE.***  Measured 5 Sep 2026: sshd_config carries no AcceptEnv
# line and leaves PermitUserEnvironment at its default of "no", so a client
# cannot send or plant environment variables and sshd sets SSH_CLIENT itself
# after authentication.  If either ever changes here, LOGIN's peer test stops
# being trustworthy - it is the only thing standing between a remote
# administrator and SDSYS.
#
# BY SID, RESOLVED TO A NAME.  sshd's AllowGroups takes name patterns and has
# no SID syntax, but BUILTIN\Administrators is renamed on a localised Windows -
# so the literal "Administrators" is exactly the bug that locks out the German
# machine.  Resolve S-1-5-32-544 to whatever it is called here and write that.
# CREATEA does the same thing for the same reason; see its comment at the
# Administrators add.
#
# FOUR PATTERNS FOR TWO GROUPS, deliberately.  Win32-OpenSSH matches a group as
# "domain\group", with the computer name standing in for the domain on a local
# account, and reports of the bare name working on its own are mixed across
# versions.  Both forms are written for each group.  A pattern that matches
# nothing costs nothing - AllowGroups is a union - so listing both removes a
# question that would otherwise have to be answered per Windows build, and the
# failure it avoids is a lockout.
#
# IT GOES BEFORE THE FIRST Match BLOCK, NOT AT THE END OF THE FILE.  Everything
# after a Match line in sshd_config belongs to that Match, and the sshd_config
# Windows ships ends with "Match Group administrators".  Appending would put
# AllowGroups inside that block, where it would apply to administrators only -
# which reads as working and is the opposite of what it says.
#
# AND IT IS TESTED BEFORE IT IS KEPT.  sshd -T parses the config and exits
# non-zero if it cannot; the original is put back and sshd is left alone if it
# fails.  That catches a malformed file, not a wrong policy - nothing offline
# can tell you a pattern matches the wrong set of people, which is why -Check
# exists and why the installer says what it wrote.

param(
    [switch]$Installed,
    [switch]$Check,
    [switch]$Remove,
    [switch]$RepairForceCommand,

    # 03 Dec 26 - RELEASE_1.1 439: what sshd listens on - see "LOCAL ssh ONLY AT THE LISTENER" above Get-SdInstalledSsh.
    # ssh-firewall.ps1 -Restrict runs -ListenLocal, -Open runs -ListenAny.
    [switch]$ListenLocal,
    [switch]$ListenAny,

    # Where sd.exe is, for the ForceCommand block below.  Set in the body if
    # not given - and NOT as a param default, because $PSScriptRoot comes out
    # empty in one (gplbld/adopt-account.ps1 records what that cost).
    [string]$SdExe = ''
)

$ErrorActionPreference = 'Stop'

if (-not $SdExe) { $SdExe = Join-Path $PSScriptRoot 'usr\bin\sd.exe' }

$cfg     = Join-Path $env:ProgramData 'ssh\sshd_config'
$backup  = Join-Path $env:ProgramData 'ssh\sshd_config.before-sd'
$sshd    = Join-Path $env:SystemRoot  'System32\OpenSSH\sshd.exe'
# 06 Oct 26 - RELEASE_1.1 121: the server the OpenSSH MSI installs is in Program Files\OpenSSH, not
# System32\OpenSSH.  "sshd -T" below must run the one that is actually here.
if (-not (Test-Path -LiteralPath $sshd)) {
    $pfSshd = Join-Path $(if ($env:ProgramW6432) { $env:ProgramW6432 } else { $env:ProgramFiles }) 'OpenSSH\sshd.exe'
    if (Test-Path -LiteralPath $pfSshd) { $sshd = $pfSshd }
}
$begin   = '# --- BEGIN SD ssh-only model - PROJECT_STATUS.md 5.6.2 ---'
$end     = '# --- END SD ssh-only model ---'

# RELEASE_1.1 109, 24 Sep 2026 - sd.iss runs this from [Code] with no output
# capture, so a refusal's reason went nowhere.  Append-Log writes to the same
# file install-ssh.ps1 and ssh-firewall.ps1 use, so one install's ssh setup is
# one file to read.  Write-Log adds console output too, for a by-hand run -
# EXCEPT inside Get-Patterns, which returns a value: that function already
# uses Write-Host instead of Write-Output for exactly this reason (see its own
# comment), so it calls Append-Log alone, never Write-Log, or the fix here
# would reintroduce the bug that comment describes.
# 26 Oct 26, RELEASE_1.1 109: no log file (see install-ssh.ps1); output stays on stdout only.
function Append-Log {
    param([string]$Message)
}
function Write-Log {
    param([string]$Message)
    Write-Output $Message
    Append-Log $Message
}

# 30 Nov 26 - RELEASE_1.1 411: the ForceCommand text that runs sd.exe under any DefaultShell (see the header).  The same
# function is in remote-admin.ps1's radmin_functions; test-forcecommand-units.py holds the two equal.
function Get-ForceCommandText([string]$exe) {
    $short = ''
    try { $short = [string](New-Object -ComObject Scripting.FileSystemObject).GetFile($exe).ShortPath } catch { $short = '' }
    if ($short -and $short -notmatch '\s') { return ($short -replace '\\', '/') }
    return ('"' + $exe + '"')
}

# 30 Nov 26 - RELEASE_1.1 411: the upgrade's repair.  Returns the lines with every ForceCommand line inside SD's two fences
# that runs $exe (by its quoted long path, the form before 411) given the text Get-ForceCommandText gives now, indentation
# kept.  A ForceCommand for anything else, or outside the fences, is not touched.
function Repair-ForceCommandLines([string[]]$lines, [string]$exe, [string]$want) {
    $radminBegin = '# --- BEGIN SD remote administration (RELEASE_1.1 202)'
    $radminEnd = '# --- END SD remote administration ---'
    $out = @(); $in = $false
    foreach ($l in $lines) {
        if ($l -ceq $begin -or $l.StartsWith($radminBegin)) { $in = $true; $out += $l; continue }
        if ($l -ceq $end -or $l -ceq $radminEnd) { $in = $false; $out += $l; continue }
        if ($in -and $l -match '^(\s*)ForceCommand\s+"([^"]+)"\s*$' -and $Matches[2] -ieq $exe -and $want -cne ('"' + $exe + '"')) {
            $out += ($Matches[1] + 'ForceCommand ' + $want); continue
        }
        $out += $l
    }
    return $out
}

# Returns the AllowGroups patterns, or $null with a reason on stdout.
function Get-Patterns {
    # 18 Sep 26 - THE REFUSAL CHANGED TARGET WITH THE LIST.  It used to resolve
    # S-1-5-32-544 and refuse if it could not, because the administrators group
    # was one of the two names written here; that name is gone (see the header),
    # so the guard would have been left measuring nothing - and a guard that
    # cannot fail is the vacuous pass PROJECT_STATUS.md 0 forbids.
    #
    # WHAT IS WORTH REFUSING NOW IS THE LOCKOUT THE PARAGRAPH BELOW DESCRIBES.
    # sdssh is the ONLY name in the line now, so writing it while the group does
    # not exist denies ssh to everybody, with no administrators entry left to
    # get back in through.  sd.iss calls sync-route-groups.ps1 first, which
    # creates and seeds it, so this should never fire on an install - it fires
    # for a hand run in the wrong order, which is exactly when it is wanted.
    $sdssh = Get-LocalGroup -Name 'sdssh' -ErrorAction SilentlyContinue
    if ($null -eq $sdssh) {
        # Write-Host, NOT Write-Output (20 Sep 26): a function's Write-Output lines ARE its return
        # value, so this refusal text was folded into $patterns as a SECOND element next to the
        # $null below, "$null -eq $patterns" was false, and the caller carried on to write an
        # AllowGroups line containing the refusal message.  Found by the scan that
        # test-outputtrap-units.ps1 now makes permanent.  (This file ships; the path is only
        # reachable when sdssh does not exist, which sd.iss's order prevents.)
        $msg = "allow-ssh-groups: the sdssh group does not exist - refusing to write an AllowGroups line that would deny ssh to every account (run gplbld/sync-route-groups.ps1 first)"
        Write-Host $msg
        Append-Log $msg
        return $null
    }
    # 21 Aug 26 Windows port - sdssh, NOT sdusers.  sdusers grants access to the
    # data FILES, so while it was the group named here "may read SD's files" and
    # "may ssh into this machine" were one fact: ssh could not be withdrawn from
    # an account without taking its files away as well.  They are separate now -
    # CREATE.ACCOUNT joins both, and MODIFY.ACCOUNT <account> NO.SSH removes only
    # this one.  Owner's decision, 21 Aug 2026.
    #
    # THE GROUP MUST EXIST AND BE POPULATED BEFORE THIS RUNS.  On an existing
    # installation every account is in sdusers and none is in sdssh, so writing
    # this line against an empty group locks all of them out at the next sshd
    # restart.  gplbld/sync-route-groups.ps1 creates it and seeds it from
    # sdusers, and sd.iss calls that FIRST - see the ordering comment there.
    # 18 Sep 26 - sdssh ALONE.  The administrators group left this list on the
    # owner's 18 Sep ruling; the header carries the argument it replaced.
    $names = @('sdssh')
    $out = New-Object System.Collections.ArrayList
    foreach ($n in $names) {
        $null = $out.Add($n)
        $null = $out.Add($env:COMPUTERNAME + '\' + $n)
    }
    return $out.ToArray()
}

# sshd_config lines that already decide who may connect, ignoring SD's own.
function Get-ExistingRestrictions([string[]]$lines) {
    # 13 Nov 26 Windows port - RELEASE_1.1 202: remote-admin.ps1's fenced block is SD's too ("Match User sdradmin" then "DenyUsers *" while
    # remote administration is shut), so its DenyUsers is not somebody else's restriction.  The fence lines are remote-admin.ps1's $RadminBegin
    # and $RadminEnd, matched by their fixed start.
    $inOurs = $false
    $inRadmin = $false
    $found = New-Object System.Collections.ArrayList
    foreach ($l in $lines) {
        if ($l -eq $begin) { $inOurs = $true; continue }
        if ($l -eq $end)   { $inOurs = $false; continue }
        if ($l.StartsWith('# --- BEGIN SD remote administration (RELEASE_1.1 202)')) { $inRadmin = $true; continue }
        if ($l -eq '# --- END SD remote administration ---') { $inRadmin = $false; continue }
        if ($inOurs -or $inRadmin) { continue }
        if ($l -match '^\s*(AllowGroups|AllowUsers|DenyGroups|DenyUsers)\b') {
            $null = $found.Add($l.Trim())
        }
    }
    return $found.ToArray()
}

function Remove-OurBlock([string[]]$lines) {
    $out = New-Object System.Collections.ArrayList
    $inOurs = $false
    foreach ($l in $lines) {
        if ($l -eq $begin) { $inOurs = $true; continue }
        if ($l -eq $end)   { $inOurs = $false; continue }
        if (-not $inOurs) { $null = $out.Add($l) }
    }
    return $out.ToArray()
}

# See the header: before the first Match, or at the end if there is none.
#
# NO BLANK LINE FOR READABILITY.  (This said "EXACTLY THREE LINES" until
# 18 Sep 26, when DisableForwarding made it four, or five with ForceCommand.
# The count was never the point and naming it here invited this comment to rot;
# verify-allowgroups asserts the arithmetic, which is where it belongs.)
# A blank line looks
# harmless and is not: it falls outside the markers, so Remove-OurBlock leaves
# it behind and every apply/remove cycle grows the file by one line.  Measured
# 14 Aug 2026 - the round trip was not byte-identical and a second run was not
# idempotent.  Add and Remove have to be exact inverses; the markers are
# comments and separate the block well enough on their own.
#
# AND ForceCommand IN THE SAME BLOCK: EVERY ssh SESSION LANDS IN SD.
# Owner's rule, 15 Aug 2026, in two parts - an SD account exists to use SD and
# should not be left at a PowerShell prompt, AND an ADMINISTRATOR CONNECTING
# REMOTELY GETS SD TOO.  So this is global rather than a "Match Group
# sdsshonly" block: the rule is about the route in, not about who took it.
#
# It fits the access model rather than straining it.  An ssh session cannot be
# elevated (PROJECT_STATUS.md 4), so an administrator arriving this way was
# already going to land in their OWN account and not SDSYS; forcing the command
# only removes the shell they could not have administered the machine from
# anyway.  Local console and Remote Desktop are untouched, which is where
# administration happens.
#
# NOT THE DefaultShell REGISTRY KEY.  HKLM\SOFTWARE\OpenSSH\DefaultShell would
# do the same job and lives outside sshd_config, where this script's markers
# cannot reverse it and -Remove could not put the machine back.  One file, one
# marked block, exactly invertible.
#
# scp and sftp stop working for everyone as a consequence - the command is
# forced, so there is no subsystem left to run.  That follows from the
# decision; it is not a side effect that was missed.
#
# 17 Nov 26 - KEY SIGN-IN, from Linux 1557e270 (S.62 LC3; the owner's decision
# of 17 Nov 2026: key sign-in over ssh is off as delivered for the accounts SD
# makes, and the administrator turns it on per account with modify.account
# <name> ssh-key-on).  Membership of the Windows group sdsshnokey means "this
# Windows user may NOT sign in with a key"; the arm sets PubkeyAuthentication no
# and nothing else, so a member still signs in with its password and every other
# setting comes from where it came before.  create.account puts a Windows user
# it MAKES in the group (an attached user - the installing user - never), and
# the installer makes the group EMPTY, so an upgrade changes nobody.
#
# A GROUP OF ITS OWN, NOT sdsshonly: sdsshonly carries the deny-logon rights
# (deny-logon.ps1) that no verb may lift, and ssh-key-on has to take an account
# out of this group.  A DENY GROUP, unlike sdssh: an allow group for keys would
# take keys away from every attached user too.  The price is the deny group's:
# if the group is missing or cannot be read, sshd matches nobody and keys are
# offered as the machine's own settings say.
#
# WHERE IT GOES: the last lines of SD's block, so it is the FIRST Match block of
# the file (SD's block is written before the first Match) - Linux puts it right
# after its sdsys arm and before the sdusers arms; here the SDRADMIN arm
# (remote-admin.ps1) is written LAST, after every Match, and is named out of
# this one.  sshd keeps the first value of a keyword; no other arm SD writes sets
# PubkeyAuthentication for anybody but SDRADMIN, and the stock "Match Group
# administrators" arm sets only AuthorizedKeysFile, so the arm decides the
# keyword for its members and nothing changes for anybody else.  WHAT IT CANNOT
# WIN AGAINST: an administrator's own Match block read earlier that sets
# PubkeyAuthentication yes for the same user - that is the administrator's policy.
# Both spellings of the group, as AllowGroups and remote-admin.ps1's Match line
# give theirs: Win32-OpenSSH may hand a local name over as "name" or "host\name".
function Get-KeyArm {
    $h = ([string]$env:COMPUTERNAME).ToLowerInvariant()
    return @(('Match Group sdsshnokey,' + $h + '\sdsshnokey User *,!sdsys,!' + $h + '\sdsys,!sdradmin,!' + $h + '\sdradmin'),
             '    PubkeyAuthentication no')
}

function Add-OurBlock([string[]]$lines, [string[]]$patterns, [string]$sdexe = '') {
    # 18 Sep 26 - DisableForwarding IN BOTH ARMS.  It does not depend on whether
    # SdExe resolved: a build that could not find sd.exe still must not leave
    # port forwarding open, and putting it in one arm only is how the two arms
    # drift.  See the header for why it is here at all.
    # 17 Nov 26 - from Linux 1557e270 (S.62 LC3): and the key arm LAST in the
    # block, in both arms, for the same reason (see "KEY SIGN-IN" above Get-KeyArm).
    if ($sdexe) {
        $block = @($begin,
                   ('AllowGroups ' + ($patterns -join ' ')),
                   ('ForceCommand ' + (Get-ForceCommandText $sdexe)),   # 30 Nov 26 - RELEASE_1.1 411
                   'DisableForwarding yes') + @(Get-KeyArm) + @($end)
    }
    else {
        $block = @($begin,
                   ('AllowGroups ' + ($patterns -join ' ')),
                   'DisableForwarding yes') + @(Get-KeyArm) + @($end)
    }
    $at = -1
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($lines[$i] -match '^\s*Match\b') { $at = $i; break }
        # 13 Nov 26 - RELEASE_1.1 202: remote-admin.ps1's fence opens on a comment line before its Match; this block goes above the fence, never inside it.
        if ($lines[$i].StartsWith('# --- BEGIN SD remote administration (RELEASE_1.1 202)')) { $at = $i; break }
    }
    if ($at -lt 0) { return @($lines + $block) }
    return @($lines[0..($at - 1)] + $block + $lines[$at..($lines.Count - 1)])
}

# 03 Dec 26 - RELEASE_1.1 439 (Fable's network audit, A4).  LOCAL ssh ONLY AT THE LISTENER.  "Local ssh only" scoped the firewall rule
# to 127.0.0.1 and left sshd listening on every address, so wherever Windows Firewall does not filter (off, default-allow, or a
# third-party firewall - RELEASE_1.1 438) other computers reached it.  Linux Core's local-only is the listener: ListenAddress
# 127.0.0.1 and ::1 in SD's own drop-in, checked with sshd -T, sshd restarted, what listens read back (ssh-forcecommand.sh
# --local-only); Windows Solo binds its sshd to loopback (solo-sshd.ps1).  Win32-OpenSSH reads no drop-in directory here, so the
# two lines go in a fenced block of sshd_config, like the ssh-only model's.
#
# ONLY FOR AN ssh SERVER SD INSTALLED, the header's rule (PROJECT_STATUS.md 5.9): the installer writes SshInstalledBySd = 1 under
# HKLM\SOFTWARE\SD (64-bit view) when it installs the server.  Without it -ListenLocal leaves sshd_config alone and says so.
# -ListenAny takes SD's OWN block out wherever it finds it, marker or not: it is text SD wrote, and a server SD installed, then
# kept through an uninstall and reinstall, has lost the marker but still carries the block - "remote.ssh on" must reach it.
#
# WHERE: before the first Match line AND before any of SD's fences ("# --- BEGIN SD "), because the ssh-only model's block ends in a
# Match arm (Get-KeyArm) - written inside it, these lines would be that Match's, and Remove-OurBlock would take them with its own.
# sshd keeps the FIRST value of most keywords but ListenAddress adds up, so sshd -T is read back: every listenaddress it reports
# must be loopback, or another ListenAddress keeps sshd reachable and the original is put back (as Linux).
$listenBegin = '# --- BEGIN SD local-only ssh (RELEASE_1.1 439) ---'
$listenEnd   = '# --- END SD local-only ssh ---'

# $true only when the installer recorded that SD installed this ssh server.  Prints nothing.
function Get-SdInstalledSsh {
    try {
        $hk = [Microsoft.Win32.RegistryKey]::OpenBaseKey([Microsoft.Win32.RegistryHive]::LocalMachine, [Microsoft.Win32.RegistryView]::Registry64)
        $k = $hk.OpenSubKey('SOFTWARE\SD')
        if ($null -eq $k) { return $false }
        $v = [string]$k.GetValue('SshInstalledBySd', '')
        $k.Close()
        return ($v -eq '1')
    } catch { return $false }
}

function Remove-ListenBlock([string[]]$lines) {
    $out = New-Object System.Collections.ArrayList
    $in = $false
    foreach ($l in $lines) {
        if ($l -ceq $listenBegin) { $in = $true; continue }
        if ($l -ceq $listenEnd)   { $in = $false; continue }
        if (-not $in) { $null = $out.Add($l) }
    }
    return $out.ToArray()
}

function Add-ListenBlock([string[]]$lines) {
    $block = @($listenBegin, 'ListenAddress 127.0.0.1', 'ListenAddress ::1', $listenEnd)
    $at = -1
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($lines[$i] -match '^\s*Match\b' -or $lines[$i].StartsWith('# --- BEGIN SD ')) { $at = $i; break }
    }
    if ($at -lt 0) { return @($lines + $block) }
    if ($at -eq 0) { return @($block + $lines) }
    return @($lines[0..($at - 1)] + $block + $lines[$at..($lines.Count - 1)])
}

# Runs sshd -T on the file as it is now.  Returns ExitCode, the listenaddress values and sshd's error text; prints nothing.
function Get-SshdT {
    $errFile = Join-Path $env:TEMP 'sd-sshd-t.err'
    $outFile = Join-Path $env:TEMP 'sd-sshd-t.out'
    $p = Start-Process -FilePath $sshd -ArgumentList '-T' -NoNewWindow -Wait -PassThru `
             -RedirectStandardOutput $outFile -RedirectStandardError $errFile
    $addrs = @()
    if (Test-Path $outFile) {
        foreach ($l in @(Get-Content $outFile)) { if ($l -match '^listenaddress\s+(\S+)') { $addrs += $Matches[1] } }
    }
    $err = @()
    if (Test-Path $errFile) { $err = @(Get-Content $errFile) }
    Remove-Item $outFile, $errFile -ErrorAction SilentlyContinue
    return [pscustomobject]@{ ExitCode = $p.ExitCode; Addrs = $addrs; Err = $err }
}

# "127.0.0.1:22", "[::1]:22", "0.0.0.0:22", "[::]:22" -> the host part; loopback is 127.x.x.x or ::1.
function Test-LoopbackListen([string]$a) {
    $h = $a
    if ($h -match '^\[(.*)\](:\d+)?$') { $h = $Matches[1] } elseif ($h -match '^([^:]+):\d+$') { $h = $Matches[1] }
    return (($h -match '^127\.') -or ($h -eq '::1'))
}

# The addresses something listens on, on the ports sshd -T reported; waits up to 10 s for sshd to come back after a restart.
function Get-ListenNow([string[]]$sshdAddrs) {
    $ports = @()
    foreach ($a in $sshdAddrs) { if ($a -match ':(\d+)$' -and $ports -notcontains $Matches[1]) { $ports += $Matches[1] } }
    if ($ports.Count -eq 0) { $ports = @('22') }
    $now = @()
    for ($t = 0; $t -lt 20; $t++) {
        $now = @(Get-NetTCPConnection -State Listen -ErrorAction SilentlyContinue |
                 Where-Object { $ports -contains [string]$_.LocalPort } | ForEach-Object { [string]$_.LocalAddress } | Select-Object -Unique)
        if ($now.Count -gt 0) { break }
        Start-Sleep -Milliseconds 500
    }
    return $now
}

try {
    # 03 Dec 26 - RELEASE_1.1 439: what sshd listens on, before Get-Patterns: it moves no group and needs none resolved.
    if ($ListenLocal -or $ListenAny) {
        if ($ListenLocal -and $ListenAny) { Write-Log "allow-ssh-groups: -ListenLocal and -ListenAny are contradictory"; exit 1 }
        $principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
        if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
            Write-Log "allow-ssh-groups: not elevated - C:\ProgramData\ssh is not readable without it"
            exit 1
        }
        # 03 Dec 26 - RELEASE_1.1 439 (Fable's review, finding 3): a step with nothing of SD's to do answers 0 BEFORE it reads or tests
        # anything, so a server SD did not install, a missing sshd_config or another server's own sshd -T fault never fails the firewall
        # change ssh-firewall.ps1 has already made and read back.
        $byUs = Get-SdInstalledSsh
        if ($ListenLocal -and -not $byUs) {
            Write-Log "allow-ssh-groups: this ssh server was not installed by SD (no SshInstalledBySd under HKLM\SOFTWARE\SD), so sshd_config was not changed and sshd listens where it did"
            exit 0
        }
        if (-not (Test-Path $cfg)) {
            if ($ListenAny) { Write-Log ("allow-ssh-groups: no " + $cfg + " - SD has no local-only block to take out"); exit 0 }
            Write-Log ("allow-ssh-groups: no " + $cfg + " - sshd has not started yet, nothing to edit"); exit 2
        }
        $lines = @(Get-Content -Path $cfg)
        $had = ($lines -ccontains $listenBegin)
        Write-Log ("allow-ssh-groups: listen: " + $cfg + "  sshd " + $sshd + "  SD installed this ssh server: " + $(if ($byUs) { 'yes' } else { 'no' }) +
                   "  SD's local-only block (before): " + $(if ($had) { 'present' } else { 'absent' }))
        if ($ListenAny -and -not $had) {
            Write-Log "allow-ssh-groups: SD's local-only block is not in sshd_config, so nothing was changed and sshd listens as its own configuration says"
            exit 0
        }
        if ($ListenLocal) { $new = @(Add-ListenBlock (Remove-ListenBlock $lines)) } else { $new = @(Remove-ListenBlock $lines) }
        $changed = (($new -join "`n") -cne ($lines -join "`n"))
        if ($changed) {
            if (-not (Test-Path $backup)) { Copy-Item -Path $cfg -Destination $backup }
            Set-Content -Path $cfg -Value $new -Encoding ascii
        }
        # sshd -T on the result, changed or not: a block already there is checked as if it had just been written.
        $t = Get-SshdT
        $bad = ''
        if ($t.ExitCode -ne 0) { $bad = 'sshd -T rejected the result' }
        elseif ($t.Addrs.Count -eq 0) { $bad = 'sshd -T named no address it would listen on' }
        elseif ($ListenLocal -and @($t.Addrs | Where-Object { -not (Test-LoopbackListen $_) }).Count -gt 0) {
            $bad = 'another ListenAddress in sshd_config keeps sshd reachable from other computers'
        }
        if ($bad -ne '') {
            if ($changed) { Set-Content -Path $cfg -Value $lines -Encoding ascii; $bad += ', PUT THE ORIGINAL BACK' }
            Write-Log ("allow-ssh-groups: FAILED - " + $bad + ".  sshd -T listens: " + ($t.Addrs -join ' ') + "  sshd said:")
            foreach ($e in $t.Err) { Write-Log ("    " + $e) }
            exit 1
        }
        Write-Log ("allow-ssh-groups: sshd -T listens: " + ($t.Addrs -join ' ') + "  (block " + $(if ($changed) { 'written' } else { 'unchanged' }) + ")")
        $svc = Get-Service sshd -ErrorAction SilentlyContinue
        if ($null -eq $svc -or $svc.Status -ne 'Running') {
            Write-Log ("allow-ssh-groups: sshd is " + $(if ($svc) { [string]$svc.Status } else { 'not a service here' }) + "; the setting applies whenever it next starts (nothing listening to read back)")
            exit 0
        }
        if ($changed) { Restart-Service sshd }
        $now = @(Get-ListenNow $t.Addrs)
        Write-Log ("allow-ssh-groups: listening now: " + $(if ($now.Count -gt 0) { $now -join ', ' } else { 'nothing' }))
        if ($now.Count -eq 0) {
            Write-Log "allow-ssh-groups: FAILED - sshd is running but nothing listens on its port, so what it listens on could not be read back"
            exit 1
        }
        $wide = @($now | Where-Object { -not (($_ -match '^127\.') -or ($_ -eq '::1')) })
        if ($ListenLocal) {
            if ($wide.Count -gt 0) { Write-Log ("allow-ssh-groups: FAILED - sshd_config is local-only, but something listens for other computers: " + ($wide -join ', ')); exit 1 }
            Write-Log "allow-ssh-groups: LOCAL ONLY - sshd listens on this computer only (127.0.0.1 and ::1)"
        } else {
            if ($wide.Count -eq 0) {
                if ($changed -or $had) { Write-Log "allow-ssh-groups: FAILED - SD's local-only block is out, but sshd still listens on this computer only (another ListenAddress in sshd_config?)"; exit 1 }
                Write-Log "allow-ssh-groups: NOTE - sshd listens on this computer only, by sshd_config's own ListenAddress (not SD's); other computers cannot reach it"
                exit 0
            }
            Write-Log ("allow-ssh-groups: sshd listens for other computers (" + ($wide -join ', ') + ")" + $(if ($had) { "; SD's local-only block was taken out" } else { '' }))
        }
        exit 0
    }

    # 30 Nov 26 - RELEASE_1.1 411: the upgrade's repair, before Get-Patterns: it moves no group and needs none resolved.
    if ($RepairForceCommand) {
        $principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
        if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
            Write-Log "allow-ssh-groups: not elevated - C:\ProgramData\ssh is not readable without it"
            exit 1
        }
        if (-not (Test-Path $cfg)) { Write-Log ("allow-ssh-groups: no " + $cfg + " - nothing to repair"); exit 0 }
        $want = Get-ForceCommandText $SdExe
        Write-Log ("allow-ssh-groups: repair: sd.exe " + $SdExe + "  ForceCommand " + $want)
        if ($want.StartsWith('"')) {
            Write-Log "allow-ssh-groups: NOTE this volume gives sd.exe no 8.3 short name, so ForceCommand stays the quoted long path; the ssh server must use cmd as its shell (no DefaultShell under HKLM\SOFTWARE\OpenSSH)"
        }
        $lines = @(Get-Content -Path $cfg)
        $new = @(Repair-ForceCommandLines $lines $SdExe $want)
        $changed = 0
        for ($i = 0; $i -lt $lines.Count; $i++) {
            if ($new[$i] -cne $lines[$i]) { $changed++; Write-Log ("    was: " + $lines[$i]); Write-Log ("    now: " + $new[$i]) }
        }
        if ($changed -eq 0) { Write-Log "allow-ssh-groups: repair: no ForceCommand of SD's needed it - nothing changed"; exit 0 }
        Set-Content -Path $cfg -Value $new -Encoding ascii
        $errFile = Join-Path $env:TEMP 'sd-sshd-t.err'
        $outFile = Join-Path $env:TEMP 'sd-sshd-t.out'
        $p = Start-Process -FilePath $sshd -ArgumentList '-T' -NoNewWindow -Wait -PassThru `
                 -RedirectStandardOutput $outFile -RedirectStandardError $errFile
        if ($p.ExitCode -ne 0) {
            Set-Content -Path $cfg -Value $lines -Encoding ascii
            Write-Log "allow-ssh-groups: repair: sshd -T rejected the result, PUT THE ORIGINAL BACK.  sshd said:"
            if (Test-Path $errFile) { Get-Content $errFile | ForEach-Object { Write-Log ("    " + $_) } }
            Remove-Item $outFile, $errFile -ErrorAction SilentlyContinue
            exit 1
        }
        Remove-Item $outFile, $errFile -ErrorAction SilentlyContinue
        Restart-Service sshd
        Write-Log ("allow-ssh-groups: ForceCommand repaired (" + $changed + " line(s)), sshd restarted, sshd is " + (Get-Service sshd).Status)
        exit 0
    }

    $patterns = Get-Patterns
    if ($null -eq $patterns) { exit 1 }

    if ($Check) {
        # Deliberately does not read sshd_config: this is the half that can be
        # inspected without elevation, and the group names are the half that
        # can be wrong.
        Write-Output ("allow-ssh-groups: would write:  AllowGroups " + ($patterns -join ' '))
        Write-Output ("allow-ssh-groups: and the key arm:  " + ((Get-KeyArm) -join ' / '))
        Write-Output ("allow-ssh-groups: administrators group resolves to '" + (Get-LocalGroup -SID 'S-1-5-32-544').Name + "' on this machine")
        Write-Output ("allow-ssh-groups: target " + $cfg)
        exit 0
    }

    $principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
    if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        Write-Log "allow-ssh-groups: not elevated - C:\ProgramData\ssh is not readable without it"
        exit 1
    }

    if (-not (Test-Path $cfg)) {
        # sshd writes its config on first start, so this means sshd has never
        # run.  Not an error worth failing an install over.
        Write-Log ("allow-ssh-groups: no " + $cfg + " - sshd has not started yet, nothing to edit")
        exit 2
    }

    $lines = @(Get-Content -Path $cfg)

    if ($Remove) {
        # 03 Dec 26 - RELEASE_1.1 450 (agreed with Linux, mail T0720; CLAUDE.md: tight security is delivered): the uninstall KEEPS SD's
        # local-only ListenAddress block.  Taking it out would open the ssh server SD installed to other computers on the way out, a
        # wider setting nobody asked for.  The uninstaller's closing box says it was kept and names the lines to delete (sd.iss
        # SshLocalOnlyKeptNote), as Linux's names its drop-in.  (Fable's finding 1 first had it removed; Linux decided 30 Nov to keep.)
        $new = @(Remove-OurBlock $lines)
        if ($new.Count -eq $lines.Count) {
            Write-Log "allow-ssh-groups: no SD block present, nothing removed"
            exit 0
        }
        Set-Content -Path $cfg -Value $new -Encoding ascii
        Restart-Service sshd -ErrorAction SilentlyContinue
        Write-Log "allow-ssh-groups: SD block removed, sshd restarted"
        exit 0
    }

    if (-not $Installed) {
        Write-Log "allow-ssh-groups: -Installed not given - this rewrites sshd_config and restarts sshd, so it has to be asked for"
        exit 2
    }

    $existing = Get-ExistingRestrictions $lines
    if ($existing.Count -gt 0) {
        Write-Log "allow-ssh-groups: sshd_config already says who may connect, leaving it alone:"
        foreach ($e in $existing) { Write-Log ("    " + $e) }
        exit 2
    }

    if (-not (Test-Path $backup)) { Copy-Item -Path $cfg -Destination $backup }
    $original = $lines

    $new = Add-OurBlock (Remove-OurBlock $lines) $patterns $SdExe
    Set-Content -Path $cfg -Value $new -Encoding ascii

    # sshd -T parses the file and exits non-zero if it cannot.  No inline
    # "2>&1": PowerShell 5.1 turns a native program's stderr into a terminating
    # error under 'Stop', which would send a perfectly good config to the catch.
    $errFile = Join-Path $env:TEMP 'sd-sshd-t.err'
    $outFile = Join-Path $env:TEMP 'sd-sshd-t.out'
    $p = Start-Process -FilePath $sshd -ArgumentList '-T' -NoNewWindow -Wait -PassThru `
             -RedirectStandardOutput $outFile -RedirectStandardError $errFile
    if ($p.ExitCode -ne 0) {
        Set-Content -Path $cfg -Value $original -Encoding ascii
        Write-Log ("allow-ssh-groups: sshd -T rejected the result, PUT THE ORIGINAL BACK.  sshd said:")
        if (Test-Path $errFile) { Get-Content $errFile | ForEach-Object { Write-Log ("    " + $_) } }
        Remove-Item $outFile, $errFile -ErrorAction SilentlyContinue
        exit 1
    }
    Remove-Item $outFile, $errFile -ErrorAction SilentlyContinue

    Restart-Service sshd
    Write-Log ("allow-ssh-groups: wrote  AllowGroups " + ($patterns -join ' '))
    Write-Log ("allow-ssh-groups: and    " + ((Get-KeyArm) -join ' / ') + "  (members of sdsshnokey are offered no key sign-in)")
    if ($SdExe -and (Get-ForceCommandText $SdExe).StartsWith('"')) {   # 30 Nov 26 - RELEASE_1.1 411
        Write-Log "allow-ssh-groups: NOTE this volume gives sd.exe no 8.3 short name, so ForceCommand is the quoted long path; the ssh server must use cmd as its shell (no DefaultShell under HKLM\SOFTWARE\OpenSSH)"
    }
    Write-Log ("allow-ssh-groups: original kept at " + $backup)
    Write-Log ("allow-ssh-groups: sshd is " + (Get-Service sshd).Status)
    exit 0
}
catch {
    Write-Log ("allow-ssh-groups: FAILED - " + $_.Exception.Message)
    Write-Log $_.ScriptStackTrace
    exit 1
}
