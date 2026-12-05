# verify-accountwork.ps1 - working on another account (spec parity/account-work-spec.md, B6), SD Core for Windows
#
#   VerifyInstall2.ps1 -Run <token> -Only verify-accountwork      ELEVATED, SDSYS signed in; the only supported way
#
# Exit 0 every decisive check passed, 1 a check failed, 2 refused/VOID.
#
# 02 Dec 26 - New, RELEASE_1.1 420 and 422.  The owner, 2 Dec 2026: "The whole purpose of being able to logto another user is to be
#   able to test programs as that user"; "make sure ... that the target user actually has the ability to run the changes that are
#   made"; "It is important that all users in the group have the same access."  Spec B1 (LOGTO is the entered account) and B4
#   (what SDSYS creates in an account belongs to it), measured on an install.  B3 (copy between accounts) is not built yet: its
#   case T2 is added with it.
#
#   THREE THROWAWAY ACCOUNTS, made and removed here:  <prefix>a  a USER account, ssh, voc-on bp-on dict-on;
#                                                     <prefix>n  a USER account, ssh, no gate;
#                                                     <prefix>g  a GROUP account, bp-on, with <prefix>n as a member.
#
#   T1  SDSYS, from SDSYS: a program copied into a's bp and g's bp through a SET.FILE pointer (COPY), compiled there by RUN.IN.
#   T7  straight after T1, before anyone else touches them: the Windows owner and the access list of the source and the object
#       in each account.  B4: owner = the account's Windows user (a) or its Windows group (g); the account's group has Modify,
#       inherited from the account directory.
#   T2  (3 Dec 26, B3) copy.to.account a bp zt1 g: copied and compiled in g; refused again without replace (15194); replaced with
#       replace (15193); refused into sdsys.  After the replace, SDSYS's &entries.undo& and its .dic are the SDSYS account's
#       and SYSTEM's only, owned by SDSYS, protected (RELEASE_1.1 435, 455): owner and protection read with Get-Acl, and icacls
#       REFUSED to this administrator (the owner: "only sdsys ... not every administrator"; fixed 3 Dec 26 after w1209).
#   T3  SDSYS LOGTOs into a: the program runs; BASIC and a VOC and a dictionary write are ALLOWED (a's gates).  Then into n:
#       BASIC (12413) and a VOC write (12410) are REFUSED (n's gates) - the session is the entered account, not SDSYS.
#   T5  ...then LOGTO SDSYS from there: back, the administrator again (MODIFY.ACCOUNT a voc-on answers 10080, not 2001; 3 Dec 26).
#   T4  a's own Windows user signs on over ssh: runs the program SDSYS made, overwrites its source, recompiles, runs it again.
#   T9  (3 Dec 26, RELEASE_1.1 424, spec B6) SDSYS: OS-ON for a and g, then RUN.IN a RUN BP ZT9 and RUN.IN g RUN BP ZT9, ZT9 printing
#       OS.EXECUTE whoami: a's own Windows user in a, sdrunin in g (P3), never SDSYS.
#   T11 (5 Dec 26, RELEASE_1.1 465) SDSYS gives a ssh and the API (BOTH) and sets its SD password; an API session as a (the shipped
#       sdclilib.dll, in a child PowerShell) runs RUN BP ZT9: the session starts, ZTID is a's own Windows user, ZTERR 0.
#   T10 SDSYS LOGTO a, RUN BP ZT9: OS.EXECUTE refused (10054; P1, no shell after an administrator's LOGTO); ZT1, no shell, runs.
#   T12 (5 Dec 26, RELEASE_1.1 424) SDSYS makes z, a USER account whose Windows user is put in Administrators; RUN.IN z RUN BP ZT12:
#       the child's token is z's, Administrators deny-only, label Medium (sdrunin.c 706-730).  Control: this caller's own token.
#   T13 (5 Dec 26, RELEASE_1.1 424) ZT13 in SDSYS says admin 1 (control); after SDSYS's LOGTO a, PHANTOM RUN BP ZT13 is in a with
#       admin 0 (login 747-768).  SYSTEM(1050) is the flag; a user program's CALL $audit_read aborts 1130 (Opus review).
#   T8 (3 Dec 26, RELEASE_1.1 429) SDSYS turns SH on for g: MODIFY.ACCOUNT g SH-ON answers 10102 "has SH yes", not the old 10105
#       ("a group account ... has no shell to permit").
#   T6  n's own Windows user signs on over ssh: BASIC and SH are refused in n (12413, 10053: the controls), then LOGTO g: the
#       program runs, BASIC compiles, and SH whoami prints n's own Windows user - the group's bp.edit and SH, not n's, and what
#       runs runs as the member who entered.
#
# 04 Dec 26 - first run (clone 201, c2010541): T6's control matched the wrong words for 10053 (fixed); T9 printed no whoami
#   under RUN.IN, so ZT9 now prints os.error() and the line count too.
# 04 Dec 26 - second run (c2010552): ZTERR 127 for both accounts.  ZT9 prints the child's environment first (ZTENV) and T9 prints
#   the System 26 and Application 1000/1005 events written while it ran, to tell a missing desktop from a missing environment.
# 04 Dec 26 - the cause was the desktop (0xc0000142, process audit c2010640); sdrunin.c now gives the child its own logon's
#   station.  T9W prints each child's window station (Service-0x0-...$, two different); T9L runs ZT9 60 times (Fable's measurement).
# 04 Dec 26 - run424 (c2010715): PowerShell starts now, but whoami.exe fails under RUN.IN (error 122; works over ssh).  T9 decides
#   identity on the token (ZTID, WindowsIdentity) and keeps whoami as its own check; T9D/T9C run Fable's diagnosis under RUN.IN and
#   over ssh; ZTW puts TEMP in the account directory (sdrunin cannot write C:\WINDOWS\TEMP).
#
# NOT SHIPPED.  assert-current exempts every verify- script stage.py and sd.iss do not name.

param(
    [string]$Prefix = ''
)

$ErrorActionPreference = 'Stop'
$Gplbld = Split-Path -Parent $MyInvocation.MyCommand.Path

if ($Prefix -eq '' -or $Prefix -notmatch '^[a-z][a-z0-9]{2,14}$') {
    Write-Host "verify-accountwork: refusing - no usable -Prefix ('$Prefix'). Run it as:"
    Write-Host '    VerifyInstall2.ps1 -Run <token nobody has used> -Only verify-accountwork     (ELEVATED PowerShell)'
    exit 2
}
$id = [Security.Principal.WindowsIdentity]::GetCurrent()
if (-not (New-Object Security.Principal.WindowsPrincipal($id)).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host 'verify-accountwork: refusing - not elevated; the SDSYS seat needs an elevated caller.'
    exit 2
}

$logDir = Join-Path $env:LOCALAPPDATA 'SD-verify'
if (-not (Test-Path -LiteralPath $logDir)) { $null = New-Item -ItemType Directory -Path $logDir -Force }
$log = Join-Path $logDir ('verify-accountwork-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.log')
try { Start-Transcript -Path $log -Force | Out-Null } catch { }
Write-Host "transcript: $log"

$script:checks = @()
function Note($check, $expected, $got, $decisive = $true) {
    $pass = ("$expected" -eq "$got")
    $script:checks += [pscustomobject]@{
        Check = $check; Expected = $expected; Observed = $got
        Result = $(if ($pass) { 'PASS' } else { 'FAIL' }); Decisive = $(if ($decisive) { 'yes' } else { 'no' })
    }
    Write-Host ("  [{0}] {1}: expected {2}, got {3}{4}" -f $(if ($pass) { 'PASS' } else { 'FAIL' }), $check, $expected, $got,
                $(if ($decisive) { '' } else { '   (reported, not decisive)' }))
}
function Refuse($msg) { Write-Host ''; Write-Host "verify-accountwork: COULD NOT RUN - $msg"; throw 'REFUSED' }
function Step($n, $m) { Write-Host ''; Write-Host "== [$n] $m" }
function Show($label, $text) {
    Write-Host "   --- $label ---"
    foreach ($l in ($text -split "`r?`n")) { if ($l.Trim()) { Write-Host "   | $l" } }
}
function Count-Of($text, $literal) { return ([regex]::Matches($text, [regex]::Escape($literal))).Count }

& (Join-Path $Gplbld 'assert-current.ps1')
if ($LASTEXITCODE -ne 0) { Write-Host 'verify-accountwork: COULD NOT RUN - assert-current refuses.'; exit 2 }

. (Join-Path $Gplbld 'sdsys-seat.ps1')
. (Join-Path $Gplbld 'sdtestuser.ps1')
Assert-SdSeat -Label 'verify-accountwork'
Assert-SdSeat -Label 'verify-accountwork' -Internal

function Strip($t) { return ($t -replace ([char]27 + '\[[0-9]*[A-Za-z]'), '') }
function Invoke-SDSys([string[]]$commands) { return (Strip (Invoke-SdSeatText -Commands $commands -TimeoutSec 240)) }
function Invoke-SDInternal([string[]]$commands) { return (Strip (Invoke-SdSeatText -Commands $commands -TimeoutSec 300 -Internal)) }

# The register record, read from the disk: field 1 the path, field 3 the Windows group (keys.h ACC$PATH, ACC$GROUP).
function Get-Register($name) {
    $f = Join-Path $env:ProgramData ('SD\sdsys\accounts\' + $name)
    if (-not (Test-Path -LiteralPath $f)) { return $null }
    $t = [Text.Encoding]::GetEncoding(28591).GetString([IO.File]::ReadAllBytes($f))
    # 03 Dec 26: a register record is a directory file's record - mark mapping on - so its fields end at a LINE BREAK as well as a field mark
    # (sdsvc/sdrunin.c register_field reads it so).  Run w1203 split on the mark only, got one field, an empty group, and threw.
    $fl = ($t -replace "`r", '') -split "[\xFE`n]"
    return [pscustomobject]@{ Path = $fl[0]; Group = $(if ($fl.Count -ge 3) { $fl[2] } else { '' }) }
}
function Find-File($dir, $name) {
    if (-not (Test-Path -LiteralPath $dir)) { return $null }
    return @(Get-ChildItem -LiteralPath $dir -File -Force | Where-Object { $_.Name -ieq $name }) | Select-Object -First 1
}

$A = $Prefix + 'a'; $N = $Prefix + 'n'; $G = $Prefix + 'g'
$computer = $env:COMPUTERNAME
$sysBp = Join-Path $env:ProgramData 'SD\sdsys\bp'
$sysObj = Join-Path $env:ProgramData 'SD\sdsys\bp.out'
$ptrA = 'ZAWP' + $Prefix.ToUpper() + 'A'; $ptrG = 'ZAWP' + $Prefix.ToUpper() + 'G'
$Z = $Prefix + 'z'; $ptrZ = 'ZAWP' + $Prefix.ToUpper() + 'Z'      # 5 Dec 26 (T12): a USER account whose Windows user is in Administrators
Write-Host 'verify-accountwork (spec B6: T1, T7, T2, T3, T5, T4, T9, T11, T10, T12, T13, T8, T6)'
Write-Host "  accounts : $A (user, voc-on bp-on dict-on)   $N (user, no gate)   $G (group, bp-on, member $N)"
Write-Host "  computer : $computer"

$made = @()
$exitCode = 0
try {
    Step 'setup' 'SDSYS makes the three accounts'
    $pwA = New-SdTestPassword
    $pwN = New-SdTestPassword
    $o = Invoke-SDSys @("CREATE.ACCOUNT USER $A SSH voc-on bp-on dict-on", $pwA, $pwA,
                        "CREATE.ACCOUNT USER $N SSH", $pwN, $pwN,
                        "CREATE.ACCOUNT GROUP $G NO.QUERY",
                        "MODIFY.ACCOUNT $G bp-on",
                        "MODIFY.ACCOUNT $G ADD $N")
    Show 'CREATE.ACCOUNT x3, MODIFY.ACCOUNT x2' (($o -split "`n" | ForEach-Object { if ($_ -ceq $pwA -or $_ -ceq $pwN) { '<password>' } else { $_ } }) -join "`n")
    foreach ($x in @($A, $N, $G)) { if ($null -ne (Get-Register $x)) { $made += $x } }
    $rA = Get-Register $A; $rN = Get-Register $N; $rG = Get-Register $G
    Note 'the three accounts are in the register' 3 $made.Count
    if ($made.Count -ne 3) { Refuse 'an account was not made - the output above says why.' }
    $dirA = Join-Path $env:ProgramData ('SD\user_accounts\' + $A)
    $dirG = $rG.Path -replace '/', '\'
    if ($dirG -notmatch '^[A-Za-z]:\\') { $dirG = Join-Path $env:ProgramData ('SD\group_accounts\' + $G) }
    Write-Host "   $A : $dirA   group $($rA.Group)"
    Write-Host "   $N : group $($rN.Group)"
    Write-Host "   $G : $dirG   group $($rG.Group)"
    foreach ($r in @(@($A, $rA), @($N, $rN), @($G, $rG))) { if ("$($r[1].Group)".Trim() -eq '') { Refuse "the register record of $($r[0]) gave no group - the reader, not the product, is wrong" } }
    $gMembers = @()
    try { $gMembers = @(Get-LocalGroupMember -Group $rG.Group -ErrorAction Stop | ForEach-Object { ($_.Name -split '\\')[-1] }) } catch { }
    Note "$N is a member of $G's Windows group ($($rG.Group))" $true (@($gMembers | Where-Object { $_ -ieq $N }).Count -eq 1)
    foreach ($d in @($dirA, $dirG)) { if (-not (Test-Path -LiteralPath (Join-Path $d 'bp'))) { Refuse "no bp directory at $d" } }

    Step 'T1' 'SDSYS, from SDSYS: a program into a and into g (SET.FILE pointer, COPY), compiled there by RUN.IN'
    [IO.File]::WriteAllText((Join-Path $sysBp 'zt1'), "crt 'ZT1 RAN ' : @who`n")
    [IO.File]::WriteAllText((Join-Path $sysBp 'zg6'), "crt 'ZG6 RAN ' : @who`n")
    $o1 = Invoke-SDSys @("SET.FILE $A bp $ptrA", "SET.FILE $G bp $ptrG",
                         "COPY FROM BP TO $ptrA ZT1", "COPY FROM BP TO $ptrG ZG6",
                         "RUN.IN $A BASIC BP ZT1", "RUN.IN $G BASIC BP ZG6")
    Show 'SET.FILE, COPY, RUN.IN' $o1
    Note 'COPY wrote both programs (6189 "1 record(s) copied.")' 2 (Count-Of $o1 '1 record(s) copied.')
    Note 'RUN.IN compiled both, in their accounts' 2 (Count-Of $o1 'Compiled 1 program(s) with no errors')
    $fA = Find-File (Join-Path $dirA 'bp') 'zt1'; $oA = Find-File (Join-Path $dirA 'bp.out') 'zt1'
    $fG = Find-File (Join-Path $dirG 'bp') 'zg6'; $oG = Find-File (Join-Path $dirG 'bp.out') 'zg6'
    Note 'source and object exist in both accounts' 4 (@($fA, $oA, $fG, $oG) | Where-Object { $null -ne $_ }).Count
    if ($null -eq $fA -or $null -eq $oA -or $null -eq $fG -or $null -eq $oG) { Refuse 'T1 did not leave the four files - nothing below would measure them.' }

    Step 'T7' 'B4: who owns what SDSYS made, and who may use it (read before anyone else touches the files)'
    $ownerA = "$computer\$A"
    # Spec draft 2: the owner is the account's OS user for a USER account; a GROUP account's files keep SDSYS's owner (as Linux's sdsys)
    # and are reached through the group - so the group rows report the owner and decide on access only.
    foreach ($row in @(@($fA, $ownerA, $rA.Group), @($oA, $ownerA, $rA.Group), @($fG, '', $rG.Group), @($oG, '', $rG.Group))) {
        $acl = Get-Acl -LiteralPath $row[0].FullName
        Write-Host ("   {0}" -f $row[0].FullName)
        Write-Host ("      owner: {0}   protected: {1}" -f $acl.Owner, $acl.AreAccessRulesProtected)
        foreach ($r in $acl.Access) { Write-Host ("      {0,-32} {1,-6} {2,-40} inherited={3}" -f $r.IdentityReference, $r.AccessControlType, $r.FileSystemRights, $r.IsInherited) }
        if ($row[1] -ne '') { Note ("owner of " + $row[0].Directory.Name + '\' + $row[0].Name + " in " + $row[0].Directory.Parent.Name) $row[1].ToLower() $acl.Owner.ToLower() }
        Note ("no explicit (non-inherited) entry on " + $row[0].Name) 0 (@($acl.Access | Where-Object { -not $_.IsInherited })).Count
        $grp = @($acl.Access | Where-Object { ($_.IdentityReference.Value -split '\\')[-1] -ieq $row[2] -and $_.AccessControlType -eq 'Allow' -and
                 ((($_.FileSystemRights -band [Security.AccessControl.FileSystemRights]::Modify) -eq [Security.AccessControl.FileSystemRights]::Modify)) -and $_.IsInherited })
        Note ("the account's group " + $row[2] + " has Modify, inherited, on " + $row[0].Name) $true ($grp.Count -ge 1)
    }

    # 3 Dec 26 - RELEASE_1.1 421 (spec B3): copy.to.account, what the master files page's T runs.  After T7, so T7 read the files untouched.
    Step 'T2' 'B3: copy.to.account a bp zt1 -> g, compiled there; again refused without replace; with replace; never into sdsys'
    $o2 = Invoke-SDSys @("COPY.TO.ACCOUNT $A BP ZT1 $G", "COPY.TO.ACCOUNT $A BP ZT1 $G", "COPY.TO.ACCOUNT $A BP ZT1 $G REPLACE",
                         "COPY.TO.ACCOUNT $A BP ZT1 SDSYS")
    Show 'COPY.TO.ACCOUNT x4' $o2
    Note "T2 the first copy is written (15192 'Copied ZT1 from $A to $G')" 1 (Count-Of $o2.ToLower() ('copied zt1 from ' + $A + ' to ' + $G))
    Note "T2 it is compiled in $G after the copy and after the replace (15195, twice)" 2 (Count-Of $o2.ToLower() ('compiled zt1 in ' + $G + ' by run.in'))
    Note 'T2 the second, without replace, is refused (15194 "Nothing was copied"), and so is the copy into sdsys' 2 (Count-Of $o2 'Nothing was copied: ')
    Note "T2 the third, with replace, replaces and keeps the old one for undo (15193)" 1 (Count-Of $o2.ToLower() ('replaced zt1 in ' + $G))
    Note "T2 the copy is in $G's bp" $true ($null -ne (Find-File (Join-Path $dirG 'bp') 'zt1'))
    Note 'T2 no usage line, no compile failure' 0 ((Count-Of $o2 'Usage: copy.to.account') + (Count-Of $o2 'did not compile in'))
    # 3 Dec 26 - RELEASE_1.1 435 (owner "Yes, lock them"; Fable's review: L7 classes the names, nothing read the ACL).  The replace above
    # kept the old record in SDSYS's &entries.undo&.  3 Dec 26 - RELEASE_1.1 455 (the owner: "only sdsys should be able to read those
    # files not every administrator"; SYSTEM stays, as root reads them on Linux): the SDSYS account's and SYSTEM's only, owned by SDSYS.
    # 3 Dec 26 (w1209, cycle 20261203-114633): READ AS THIS ELEVATED ADMINISTRATOR, NOT THROUGH SDSYS'S SH.  SDSYS's seat answered SH with
    #   "Error 2 executing operating system command", and the old match then took the ECHOED command's 'ZZACL ... OWNER=' + ... as the
    #   value.  Measured instead: an elevated administrator's Get-Acl still returns the OWNER and the protection flag (Windows lets an
    #   administrator see them), while icacls, which lists the grants, is refused.  So: the owner must be the SDSYS account and the parts
    #   protected (Get-Acl); and the grants must be closed to this administrator - icacls's own refusal wording ("Access is denied." and
    #   "Successfully processed 0 files"), with "Successfully processed 1 files" a disqualifier.  The grants themselves (SDSYS and SYSTEM)
    #   cannot be listed from outside; $tk_lockundo reads them back before it lets a record in, and the replace above went through.
    $sdsysSid = ''
    try { $sdsysSid = (New-Object Security.Principal.NTAccount($env:COMPUTERNAME, 'SDSYS')).Translate([Security.Principal.SecurityIdentifier]).Value } catch { $sdsysSid = '' }
    Write-Host "    SDSYS account SID: $(if ($sdsysSid) { $sdsysSid } else { '(not found)' })"
    Write-Host "    reading as: $([Security.Principal.WindowsIdentity]::GetCurrent().Name)"
    Note 'T2 the SDSYS Windows account resolves to a SID (else nothing below can be compared)' $true ($sdsysSid -match '^S-1-5-21-')
    foreach ($un in @('&entries.undo&', '&entries.undo&.dic')) {
        $up = Join-Path $env:ProgramData ('SD\sdsys\' + $un)
        Write-Host "    $up"
        $own = ''; $prot = ''
        # $undoAcl, NOT $a: PowerShell names ignore case and $A is account a's name (w1211: T3-T6 ran against "...DirectorySecurity").
        try { $undoAcl = Get-Acl -LiteralPath $up -ErrorAction Stop; $own = $undoAcl.GetOwner([Security.Principal.SecurityIdentifier]).Value; $prot = [string]$undoAcl.AreAccessRulesProtected }
        catch { $own = 'unreadable: ' + $_.Exception.Message.Trim() }
        Write-Host "      Get-Acl: owner $own  protected $prot"
        Note "T2 $un is owned by the SDSYS account" $sdsysSid $own
        Note "T2 $un is protected (inheritance removed)" 'True' $prot
        # icacls writes its refusal to stderr; under this script's Stop preference that stderr line is a TERMINATING error (w1210's
        # first run ended here, exit 2, and T3-T6 never ran).  Continue for this one call only.
        $eapKeep = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
        try { $ic = (& icacls.exe $up 2>&1 | ForEach-Object { [string]$_ }) -join "`n" } finally { $ErrorActionPreference = $eapKeep }
        Write-Host ("      icacls: " + ($ic -replace "`n", ' | '))
        $refused = ($ic -match 'Access is denied\.') -and ($ic -match 'Successfully processed 0 files') -and ($ic -notmatch 'Successfully processed 1 files')
        Note "T2 $un : its grants are closed to this administrator (icacls: Access is denied, 0 processed)" $true $refused
    }

    Step 'T3' 'SDSYS LOGTO a (gates on): run, BASIC, a VOC write, a dictionary write; then LOGTO n (no gate): BASIC and a VOC write refused'
    $o3 = Invoke-SDInternal @("LOGTO $A", 'RUN BP ZT1', 'BASIC BP ZT1', 'COPY FROM VOC TO VOC WHO,ZTVOC3',
                              'CREATE.FILE ZTF3', 'COPY FROM DICT ZTF3 TO DICT ZTF3 @ID,ZTD3',
                              "LOGTO $N", 'BASIC BP ZT1', 'COPY FROM VOC TO VOC WHO,ZTVOC3N',
                              'LOGTO SDSYS', "MODIFY.ACCOUNT $A voc-on")   # 3 Dec 26: an action it already has - 10080 answers SDSYS, 2001 anyone else
    Show 'LOGTO a; LOGTO n; LOGTO SDSYS (T3, T5)' $o3
    Note "T3 the program SDSYS made runs in $A ('ZT1 RAN $A')" $true ($o3 -match ("ZT1 RAN " + [regex]::Escape($A) + '\b'))
    # 3 Dec 26 (w1204): the LOGTO from a to n must itself be admitted, or the n rows below are read in a (they were: "got 5" for a)
    Note "T3 LOGTO $N from $A is admitted (no 10003): the session came from SDSYS" 0 (Count-Of $o3 'User not allowed in requested account')
    Note "T3 in ${A}: BASIC compiles, the VOC and the dictionary take a write (its gates)" 3 ((Count-Of $o3 'Compiled 1 program(s) with no errors') + (Count-Of $o3 '1 record(s) copied.'))
    Note "T3 in ${N}: BASIC refused 12413 (its gates, not SDSYS's)" 1 (Count-Of $o3 'Programs can only be compiled or cataloged by an account that has bp.edit')
    Note "T3 in ${N}: a VOC write refused 12410" 1 (Count-Of $o3 'The VOC can only be changed by an account that has voc.edit')
    Step 'T5' 'LOGTO SDSYS from n: back, and the administrator again'
    # 3 Dec 26 (w1204): MODIFY.ACCOUNT with no action prints its usage to anyone; voc-on, which a already has, is answered 10080 only to the administrator
    Note 'T5 MODIFY.ACCOUNT answers in SDSYS as the administrator (10080 "already had that access", no 2001)' $true `
         (($o3 -match ([regex]::Escape($A) + ' already had that access')) -and ((Count-Of $o3 'Command requires administrator privileges') -eq 0))
    Note 'T5 no refusal of the way back (10002) and no "not in your VOC"' 0 ((Count-Of $o3 'SDSYS Account access is restricted') + (Count-Of $o3 'MODIFY.ACCOUNT is not in your VOC'))

    Step 'T4' "$A's own Windows user over ssh: runs what SDSYS made, overwrites its source, recompiles, runs again"
    $r4 = Invoke-SdAsTestUser -Name $A -Password $pwA -Commands @('RUN BP ZT1', 'COPY FROM BP TO BP ZT1,ZT1B', 'COPY FROM BP TO BP ZT1B,ZT1 OVERWRITING', 'BASIC BP ZT1', 'RUN BP ZT1')
    Show "ssh $A (exit $($r4.ExitCode))" ((Strip $r4.Out) + "`n" + $r4.Err)
    Note "T4 $A's user ran the program twice ('ZT1 RAN $A')" 2 ([regex]::Matches($r4.Out, ('ZT1 RAN ' + [regex]::Escape($A) + '\b'))).Count
    Note "T4 $A's user wrote two copies (one over SDSYS's source) and recompiled over SDSYS's object" 3 ((Count-Of $r4.Out '1 record(s) copied.') + (Count-Of $r4.Out 'Compiled 1 program(s) with no errors'))
    Note 'T4 no access error' 0 ([regex]::Matches($r4.Out, '(?i)permission denied|access is denied|status 3035|status 3018')).Count

    # 3 Dec 26 - RELEASE_1.1 424 (spec B6 T9, T10): what a program runs under RUN.IN is the account's identity, and after an
    # administrator's LOGTO there is no OS access.  ZT9 prints whoami behind 'ZTOS ': only a real OS.EXECUTE prints "ZTOS <computer>\".
    Step 'T9' "SDSYS: OS-ON for $A and $G; RUN.IN $A RUN BP ZT9 and RUN.IN $G RUN BP ZT9 - whoami is $A's user, then sdrunin"
    # 4 Dec 26: and its exit status.  The first run (clone 201, c2010541) printed "ZTOS " with nothing after it under RUN.IN, and
    # op_sh.c's child exits 127 without a word when it cannot start PowerShell; ZTERR says which it was.
    # 4 Dec 26, second run: ZTOS empty and ZTERR 127 for both accounts (c2010552).  To tell the causes apart (RELEASE_1.1 424), ZT9
    # first prints the child's environment as SD sees it (ENV(), op_misc.c op_env: getenv), and after the step the Windows event logs
    # are read for anything since it began: a PowerShell that could not start for want of the desktop writes System event 26
    # ("Application Popup", 0xc0000142) or Application event 1000.  Reported, not decisive: they say why, T9's notes say whether.
    # 4 Dec 26 (run424, c2010715): with the desktop fixed PowerShell starts, but whoami.exe fails under RUN.IN ("The data area passed
    # to a system call is too small", exit 1; over ssh it works).  Fable: the identity is the TOKEN's user, so ZTID prints
    # [WindowsIdentity]::GetCurrent().Name and ZTERR is that OS.EXECUTE's status; whoami is kept as ZTOS/ZTWHOERR, its own check.
    $zt9 = @'
crt "ZTENV SystemRoot=" : env("SystemRoot") : " USERNAME=" : env("USERNAME") : " USERPROFILE=" : env("USERPROFILE") : " TEMP=" : env("TEMP") : " PATH=" : env("PATH")[1,40]
os.execute "[Security.Principal.WindowsIdentity]::GetCurrent().Name" capturing w
crt "ZTID " : trim(w<1>)
crt "ZTERR " : os.error() : " lines " : dcount(w, @fm)
os.execute "whoami" capturing w
crt "ZTOS " : trim(w<1>)
crt "ZTWHOERR " : os.error()
'@
    [IO.File]::WriteAllText((Join-Path $sysBp 'zt9'), (($zt9 -replace "`r", '') + "`n"))
    $t9start = (Get-Date).AddSeconds(-5)
    $o9 = Invoke-SDSys @("COPY FROM BP TO $ptrA ZT9", "COPY FROM BP TO $ptrG ZT9", "RUN.IN $A BASIC BP ZT9", "RUN.IN $G BASIC BP ZT9",
                         "MODIFY.ACCOUNT $A OS-ON", "MODIFY.ACCOUNT $G OS-ON", "RUN.IN $A RUN BP ZT9", "RUN.IN $G RUN BP ZT9")
    Show 'COPY, RUN.IN BASIC, OS-ON, RUN.IN RUN (T9)' $o9
    Write-Host ("   --- Windows event logs since " + $t9start.ToString('s') + ' (System 26, Application 1000/1005), T9 ---')
    $ev = @()
    foreach ($q in @(@{ LogName = 'System'; Id = 26; StartTime = $t9start }, @{ LogName = 'Application'; Id = @(1000, 1005); StartTime = $t9start })) {
        try { $ev += @(Get-WinEvent -FilterHashtable $q -ErrorAction Stop) } catch { Write-Host ("   | " + $q.LogName + ': ' + $_.Exception.Message) }
    }
    foreach ($e in $ev) { Write-Host ("   | " + $e.TimeCreated.ToString('s') + ' ' + $e.LogName + ' ' + $e.Id + ' ' + (($e.Message -replace '\s+', ' ').Trim())) }
    Write-Host ("   | events read: " + $ev.Count)
    $comp = $env:COMPUTERNAME
    Note 'T9 ZT9 copied into both accounts and compiled there by RUN.IN' 4 ((Count-Of $o9 '1 record(s) copied.') + (Count-Of $o9 'Compiled 1 program(s) with no errors'))
    Note "T9 OS-ON answers 10102 for $A and for $G ('has SH ..., OS.EXECUTE yes')" 2 ([regex]::Matches($o9, '(?i)Account (' + [regex]::Escape($A) + '|' + [regex]::Escape($G) + ') has SH (yes|no), OS\.EXECUTE yes')).Count
    Note "T9 RUN.IN $A RUN: the child's token is $A's own Windows user ('ZTID $comp\$A')" 1 ([regex]::Matches($o9, '(?i)ZTID ' + [regex]::Escape($comp + [char]92 + $A) + '\b')).Count
    Note "T9 RUN.IN $G RUN: the child's token is sdrunin, the group accounts' user ('ZTID $comp\sdrunin')" 1 ([regex]::Matches($o9, '(?i)ZTID ' + [regex]::Escape($comp + [char]92 + 'sdrunin') + '\b')).Count
    Note 'T9 nothing ran as SDSYS (no "ZTID ...\sdsys", no "ZTOS ...\sdsys")' 0 ([regex]::Matches($o9, '(?i)ZT(ID|OS) [^\s]*\\sdsys\b')).Count
    # 4 Dec 26 (Fable, after c2010729): whoami.exe's failure under RUN.IN is its own row, RELEASE_1.1 464.  5 Dec 26: 464 built (the
    # child keeps SeChangeNotifyPrivilege), so these are decisive again, with ZTWHOERR 0 for both.
    Note "T9 whoami.exe under RUN.IN names $A ('ZTOS $comp\$A'; RELEASE_1.1 464)" 1 ([regex]::Matches($o9, '(?i)ZTOS ' + [regex]::Escape($comp + [char]92 + $A) + '\b')).Count
    Note "T9 whoami.exe under RUN.IN names sdrunin ('ZTOS $comp\sdrunin'; RELEASE_1.1 464)" 1 ([regex]::Matches($o9, '(?i)ZTOS ' + [regex]::Escape($comp + [char]92 + 'sdrunin') + '\b')).Count
    Note 'T9 whoami.exe exited 0 under RUN.IN in both ("ZTWHOERR 0")' 2 ([regex]::Matches($o9, '(?m)ZTWHOERR 0\s*$')).Count
    Note 'T9 no OS.EXECUTE refusal (10054) under RUN.IN' 0 (Count-Of $o9 'is not permitted to use OS.EXECUTE')

    # 4 Dec 26 - RELEASE_1.1 424: the child now starts with an EMPTY desktop name (sdsvc/sdrunin.c), so Windows gives it the window
    # station of its own logon session.  ZTW's OS.EXECUTE prints that station's name (user32 GetProcessWindowStation and
    # GetUserObjectInformationW UOI_NAME, through Add-Type; [char]34 because OS.EXECUTE's text reaches PowerShell as one argument).
    # Wanted: "Service-0x0-<luid>$" for each account, never WinSta0, and a different one for a and g (two logons, two stations).
    Step 'T9W' "RUN.IN $A RUN BP ZTW and RUN.IN $G RUN BP ZTW - each child's window station is its own logon's (Service-0x0-...), two different"
    $ztw = @'
c = "try { $t = (Get-Location).Path; $env:TEMP = $t; $env:TMP = $t; $q = [char]34; Add-Type -Namespace ZT -Name WS -MemberDefinition ("
c = c : "'[DllImport(' + $q + 'user32.dll' + $q + ')] public static extern IntPtr GetProcessWindowStation(); ' + "
c = c : "'[DllImport(' + $q + 'user32.dll' + $q + ', CharSet = CharSet.Unicode)] public static extern bool GetUserObjectInformationW(IntPtr h, int i, System.Text.StringBuilder b, int n, out int need);'); "
c = c : "$b = New-Object System.Text.StringBuilder 256; $n = 0; "
c = c : "$ok = [ZT.WS]::GetUserObjectInformationW([ZT.WS]::GetProcessWindowStation(), 2, $b, 512, [ref]$n); "
c = c : "'ZTWS ' + $b.ToString() + ' ok ' + $ok } catch { 'ZTWSERR ' + $_.Exception.Message }"
os.execute c capturing w
for i = 1 to dcount(w, @fm)
   crt "ZTWL " : w<i>
next i
crt "ZTWERR " : os.error()
'@
    [IO.File]::WriteAllText((Join-Path $sysBp 'ztw'), ($ztw -replace "`r", ''))
    $o9w = Invoke-SDSys @("COPY FROM BP TO $ptrA ZTW", "COPY FROM BP TO $ptrG ZTW", "RUN.IN $A BASIC BP ZTW", "RUN.IN $G BASIC BP ZTW",
                          "RUN.IN $A RUN BP ZTW", "RUN.IN $G RUN BP ZTW")
    Show 'COPY, RUN.IN BASIC, RUN.IN RUN ZTW (T9W)' $o9w
    $ws = @([regex]::Matches($o9w, '(?i)ZTWL ZTWS (Service-0x0-[0-9a-f]+\$) ok True') | ForEach-Object { $_.Groups[1].Value })
    Write-Host ("   window stations seen: " + $(if ($ws.Count) { $ws -join ', ' } else { '(none)' }))
    Note 'T9W ZTW copied into both accounts and compiled there by RUN.IN' 4 ((Count-Of $o9w '1 record(s) copied.') + (Count-Of $o9w 'Compiled 1 program(s) with no errors'))
    Note "T9W each run printed its own logon's station ('ZTWS Service-0x0-...`$ ok True'), one for $A and one for $G" 2 $ws.Count
    Note 'T9W the two stations are different (two logons)' 2 (@($ws | Sort-Object -Unique)).Count
    Note 'T9W no child on the interactive station (no "ZTWS WinSta0")' 0 ([regex]::Matches($o9w, '(?i)ZTWS WinSta0')).Count
    Note 'T9W no probe error (no "ZTWSERR")' 0 (Count-Of $o9w 'ZTWSERR')

    # 4 Dec 26 - RELEASE_1.1 424: and nothing runs out after many.  Every RUN.IN is a new logon with a new station; 60 in a row
    # (30 each, alternating) must all start PowerShell (ZTERR 0, one line) and print the right user.
    Step 'T9L' "60 x RUN.IN RUN BP ZT9 (30 $A, 30 $G alternating): every one ZTERR 0 and the right token user"
    $loop = @(); for ($k = 0; $k -lt 30; $k++) { $loop += "RUN.IN $A RUN BP ZT9"; $loop += "RUN.IN $G RUN BP ZT9" }
    Write-Host ("   commands: " + $loop.Count + " (first '" + $loop[0] + "', second '" + $loop[1] + "')")
    $o9l = Strip (Invoke-SdSeatText -Commands $loop -TimeoutSec 900)
    Show 'RUN.IN RUN BP ZT9 x 60 (T9L)' $o9l
    Note 'T9L all 60 started PowerShell ("ZTERR 0 lines 1")' 60 (Count-Of $o9l 'ZTERR 0 lines 1')
    Note "T9L 30 printed $A's own user ('ZTID $comp\$A')" 30 ([regex]::Matches($o9l, '(?i)ZTID ' + [regex]::Escape($comp + [char]92 + $A) + '\b')).Count
    Note "T9L 30 printed sdrunin ('ZTID $comp\sdrunin')" 30 ([regex]::Matches($o9l, '(?i)ZTID ' + [regex]::Escape($comp + [char]92 + 'sdrunin') + '\b')).Count
    Note 'T9L no exit 127' 0 ([regex]::Matches($o9l, 'ZT(ERR|WHOERR) 127\b')).Count

    # 4 Dec 26 - RELEASE_1.1 424: why whoami.exe fails under RUN.IN (Fable's probe, verbatim).  Reported, not decisive: D5 at size
    # 1024 failing means every program asking Windows for the user name fails (a product defect); D4 shows whether the S4U logon
    # session is sound; D3 /groups counts logon SIDs.  ZTD runs under RUN.IN for both accounts here, and over ssh as the control (T9C).
    Step 'T9D' "RUN.IN $A RUN BP ZTD and RUN.IN $G RUN BP ZTD - the whoami diagnosis (reported)"
    $ztd = @'
c = "$t=(Get-Location).Path; $env:TEMP=$t; $env:TMP=$t; 'D0 cwd=' + $t + ' sysroot=' + [Environment]::GetEnvironmentVariable('SystemRoot'); "
c = c : "$i=[Security.Principal.WindowsIdentity]::GetCurrent(); 'D1 ' + $i.Name + ' auth=' + $i.AuthenticationType + ' imp=' + $i.ImpersonationLevel + ' groups=' + $i.Groups.Count; "
c = c : "'D2 user=[' + [Environment]::UserName + ']'; "
c = c : "foreach ($a in '', '/user', '/logonid', '/groups /fo csv /nh') { $o = cmd /c ('whoami ' + $a + ' 2>&1'); 'D3 [' + $a + '] exit=' + $LASTEXITCODE + ' lines=' + @($o).Count + ' logonsids=' + @(@($o) -match 'S-1-5-5-').Count; @($o) | % { 'D3L ' + $_ } }; "
c = c : "$o = klist sessions 2>&1; 'D4 exit=' + $LASTEXITCODE; $o | % { 'D4 ' + $_ }; "
c = c : "try { $q=[char]34; Add-Type -Namespace ZT -Name GU -MemberDefinition ('[DllImport(' + $q + 'secur32.dll' + $q + ', CharSet=CharSet.Unicode, SetLastError=true)] public static extern byte GetUserNameExW(int f, System.Text.StringBuilder b, ref uint n);'); "
c = c : "foreach ($s in 0, 1, 1024) { $b = New-Object System.Text.StringBuilder 1100; $n=[uint32]$s; $r=[ZT.GU]::GetUserNameExW(2, $b, [ref]$n); $e=[Runtime.InteropServices.Marshal]::GetLastWin32Error(); 'D5 size=' + $s + ' ret=' + $r + ' err=' + $e + ' need=' + $n + ' name=' + $b.ToString() } } catch { 'D5ERR ' + $_.Exception.Message }; "
c = c : "try { $s = 'using System; using System.Text; using System.Collections.Generic; using System.Runtime.InteropServices; public static class ZD6 { "
c = c : "[DllImport(~advapi32.dll~, SetLastError=true)] static extern bool OpenProcessToken(IntPtr p, uint a, out IntPtr t); "
c = c : "[DllImport(~kernel32.dll~)] static extern IntPtr GetCurrentProcess(); "
c = c : "[DllImport(~advapi32.dll~, SetLastError=true)] static extern bool GetTokenInformation(IntPtr t, int c, IntPtr b, int n, out int need); "
c = c : "[DllImport(~advapi32.dll~, SetLastError=true, CharSet=CharSet.Unicode)] static extern bool LookupAccountSidW(string sys, IntPtr sid, StringBuilder name, ref int cn, StringBuilder dom, ref int cd, out int use); "
c = c : "[DllImport(~advapi32.dll~, SetLastError=true, CharSet=CharSet.Unicode)] static extern bool ConvertSidToStringSidW(IntPtr sid, out IntPtr s); "
c = c : "[DllImport(~kernel32.dll~)] static extern IntPtr LocalFree(IntPtr h); "
c = c : "[DllImport(~user32.dll~)] static extern IntPtr GetProcessWindowStation(); "
c = c : "[DllImport(~user32.dll~, SetLastError=true)] static extern bool GetUserObjectInformationW(IntPtr h, int i, IntPtr b, int n, out int need); "
c = c : "static string Sid(IntPtr p) { IntPtr s; if (!ConvertSidToStringSidW(p, out s)) return ~(sid err ~ + Marshal.GetLastWin32Error() + ~)~; string r = Marshal.PtrToStringUni(s); LocalFree(s); return r; } "
c = c : "static string Look(IntPtr p) { var n = new StringBuilder(256); var d = new StringBuilder(256); int cn = 256, cd = 256, u; bool ok = LookupAccountSidW(null, p, n, ref cn, d, ref cd, out u); "
c = c : "return ok ? (~ok ~ + d + ~/~ + n + ~ use=~ + u) : (~err=~ + Marshal.GetLastWin32Error() + ~ cn=~ + cn + ~ cd=~ + cd); } "
c = c : "public static string[] Run() { var o = new List<string>(); IntPtr t; "
c = c : "uint acc = 0x18; if (!OpenProcessToken(GetCurrentProcess(), acc, out t)) { o.Add(~D6 open 0x18 err=~ + Marshal.GetLastWin32Error()); acc = 0x8; "
c = c : "if (!OpenProcessToken(GetCurrentProcess(), acc, out t)) { o.Add(~D6 open 0x8 err=~ + Marshal.GetLastWin32Error()); return o.ToArray(); } } o.Add(~D6 opened access=0x~ + acc.ToString(~X~)); "
c = c : "for (int c = 1; c <= 64; c++) { int need; bool a = GetTokenInformation(t, c, IntPtr.Zero, 0, out need); int e1 = Marshal.GetLastWin32Error(); "
c = c : "string line = ~D6 class=~ + c + ~ probe=~ + a + ~ e1=~ + e1 + ~ need=~ + need; "
c = c : "if (need > 0) { IntPtr b = Marshal.AllocHGlobal(need); int n2; bool r = GetTokenInformation(t, c, b, need, out n2); "
c = c : "line += ~ call=~ + r + ~ e2=~ + (r ? 0 : Marshal.GetLastWin32Error()) + ~ ret=~ + n2; "
c = c : "if (r && (c == 1 || c == 4 || c == 5 || c == 25)) { IntPtr p1 = Marshal.ReadIntPtr(b); line += ~ sid=~ + Sid(p1) + ~ lookup ~ + Look(p1); } "
c = c : "if (r && (c == 2 || c == 28)) { int cnt = Marshal.ReadInt32(b); int logon = 0; line += ~ groups=~ + cnt; for (int i = 0; i < cnt; i++) { "
c = c : "IntPtr sid = Marshal.ReadIntPtr(b, IntPtr.Size + i * 2 * IntPtr.Size); uint at = (uint)Marshal.ReadInt32(b, IntPtr.Size + i * 2 * IntPtr.Size + IntPtr.Size); "
c = c : "if ((at & 0xC0000000) == 0xC0000000) logon++; o.Add(~D6G c=~ + c + ~ ~ + i + ~ ~ + Sid(sid) + ~ attr=0x~ + at.ToString(~X8~) + ~ lookup ~ + Look(sid)); } line += ~ logonsids=~ + logon; } "
c = c : "Marshal.FreeHGlobal(b); } o.Add(line); } "
c = c : "IntPtr ws = GetProcessWindowStation(); int wn; bool w1 = GetUserObjectInformationW(ws, 4, IntPtr.Zero, 0, out wn); int we = Marshal.GetLastWin32Error(); "
c = c : "string wl = ~D6W usersid probe=~ + w1 + ~ e=~ + we + ~ need=~ + wn; "
c = c : "if (wn > 0) { IntPtr wb = Marshal.AllocHGlobal(wn); int wn2; bool w2 = GetUserObjectInformationW(ws, 4, wb, wn, out wn2); "
c = c : "wl += ~ call=~ + w2 + (w2 ? ~ sid=~ + Sid(wb) : ~ e2=~ + Marshal.GetLastWin32Error()); Marshal.FreeHGlobal(wb); } "
c = c : "o.Add(wl); return o.ToArray(); } }' -replace '~', [char]34; Add-Type -TypeDefinition $s; [ZD6]::Run() } catch { 'D6ERR ' + $_.Exception.Message }"
os.execute c capturing w
for i = 1 to dcount(w, @fm)
   crt "ZTDL " : w<i>
next i
crt "ZTDERR " : os.error()
'@
    [IO.File]::WriteAllText((Join-Path $sysBp 'ztd'), ($ztd -replace "`r", ''))
    $o9d = Invoke-SDSys @("COPY FROM BP TO $ptrA ZTD", "COPY FROM BP TO $ptrG ZTD", "RUN.IN $A BASIC BP ZTD", "RUN.IN $G BASIC BP ZTD",
                          "RUN.IN $A RUN BP ZTD", "RUN.IN $G RUN BP ZTD")
    Show 'COPY, RUN.IN BASIC, RUN.IN RUN ZTD (T9D)' $o9d
    Note 'T9D ZTD copied into both accounts and compiled there by RUN.IN' 4 ((Count-Of $o9d '1 record(s) copied.') + (Count-Of $o9d 'Compiled 1 program(s) with no errors'))
    Note 'T9D the probe ran in both (two "ZTDL D1 " lines)' 2 ([regex]::Matches($o9d, 'ZTDL D1 ')).Count $false

    # 5 Dec 26 - RELEASE_1.1 465: an API session's child (win32session.c, the user's S4U token) was started on winsta0\default and
    # anything loading user32 died there (0xC0000142), so OS.EXECUTE's PowerShell exited 127.  It now gets "" (its own logon's
    # station), witness-gated because this token has no logon SID.  $A gets the API route and its SD password is set again, then a
    # REAL API session - the shipped client library, sdclilib.dll, loaded in a child PowerShell with a 120 s limit - runs RUN BP ZT9
    # (compiled in $A by T9, OS-ON since T9).  Decisive: the session starts (PROBE.CONNECT=YES), ZTID is $A's own Windows user and
    # ZTERR is 0.  Before the fix it would print ZTERR 127 and no user.  whoami.exe there (ZTOS) is reported.
    Step 'T11' "API: MODIFY.ACCOUNT $A BOTH, then an API session as $A runs RUN BP ZT9 - the session starts, OS.EXECUTE runs as $A"
    $o11 = Invoke-SDSys @("MODIFY.ACCOUNT $A BOTH", ("MODIFY.PASSWORD " + $A.ToUpper()), $pwA, $pwA)
    Show "MODIFY.ACCOUNT $A BOTH; MODIFY.PASSWORD (T11)" (($o11 -split "`n" | ForEach-Object { if ($_ -ceq $pwA) { '<password>' } else { $_ } }) -join "`n")
    Note "T11 $A's routes are ssh and the API (10078)" 1 ([regex]::Matches($o11, '(?i)SD routes for ' + [regex]::Escape($A) + ': ssh and the API\.')).Count
    Note "T11 no route failure (10081)" 0 (Count-Of $o11 'Unable to change remote access')
    Note "T11 $A's SD password set ('Password accepted.', no 'Unable to set password')" $true (($o11 -match 'Password accepted\.') -and ($o11 -notmatch 'Unable to set password'))
    # Fable 5 Dec 26: APIPORT is an on/off switch (above 0 is on); the port itself is fixed at 4247 (sddefs.h, stage.py).  An install
    # without the apiremote task has no APIPORT line at all, and T11 then fails here, not at the connect.
    $sdConf11 = Join-Path $env:ProgramData 'SD\sd.conf'
    $portLine = @(); if (Test-Path -LiteralPath $sdConf11) { $portLine = @(Get-Content -LiteralPath $sdConf11 | Where-Object { $_ -match '^\s*APIPORT\s*=\s*[1-9]\d*\s*$' }) }
    $cliDll = Join-Path $env:ProgramFiles 'SD\usr\bin\sdclilib.dll'
    Write-Host "   sd.conf      : $sdConf11   APIPORT line(s) above 0: $(if ($portLine.Count) { $portLine -join ' / ' } else { '(none)' })"
    Write-Host "   client       : $cliDll   present: $(Test-Path -LiteralPath $cliDll)   SHA-256: $(if (Test-Path -LiteralPath $cliDll) { (Get-FileHash -LiteralPath $cliDll -Algorithm SHA256).Hash } else { '-' })"
    Note 'T11 the API is on (one APIPORT line above 0 in sd.conf)' 1 $portLine.Count
    Note 'T11 the shipped client library is installed' $true (Test-Path -LiteralPath $cliDll)
    $out11 = ''; $err11 = ''
    $audit11 = Join-Path $env:ProgramData 'SD\sdsys\audit'
    $auditLen11 = 0; if (Test-Path -LiteralPath $audit11) { $auditLen11 = (Get-Item -LiteralPath $audit11).Length }
    if ($portLine.Count -eq 1 -and (Test-Path -LiteralPath $cliDll)) {
        $apiPort = 4247
        # The child: the library's own calls (bindings/sdclient.cs's signatures), nothing hand-built.  The password goes by environment, not argv.
        $child = @'
$ErrorActionPreference = 'Stop'
$dll = $env:ZAW_DLL
Add-Type -TypeDefinition (@"
using System; using System.Runtime.InteropServices;
public static class ZawApi {
  [DllImport(@"$dll", CallingConvention = CallingConvention.Cdecl)] public static extern int SDConnect(byte[] h, int p, byte[] u, byte[] pw, byte[] a);
  [DllImport(@"$dll", CallingConvention = CallingConvention.Cdecl)] public static extern IntPtr SDExecute(byte[] c, out int err);
  [DllImport(@"$dll", CallingConvention = CallingConvention.Cdecl)] public static extern IntPtr SDError();
  [DllImport(@"$dll", CallingConvention = CallingConvention.Cdecl)] public static extern void SDFree(IntPtr p);
  [DllImport(@"$dll", CallingConvention = CallingConvention.Cdecl)] public static extern void SDDisconnect();
}
"@)
function Z([string]$s) { return [Text.Encoding]::GetEncoding(28591).GetBytes($s + [char]0) }
function S([IntPtr]$p) { if ($p -eq [IntPtr]::Zero) { return '' } return [Runtime.InteropServices.Marshal]::PtrToStringAnsi($p) }
Write-Host ("API.CALL SDConnect 127.0.0.1 " + $env:ZAW_PORT + " user " + $env:ZAW_USER + " password <" + $env:ZAW_PW.Length + " chars> account " + $env:ZAW_ACCOUNT)
if ([ZawApi]::SDConnect((Z '127.0.0.1'), [int]$env:ZAW_PORT, (Z $env:ZAW_USER), (Z $env:ZAW_PW), (Z $env:ZAW_ACCOUNT)) -eq 0) {
    Write-Host ('PROBE.CONNECT=NO ' + (S ([ZawApi]::SDError()))); exit 1
}
Write-Host 'PROBE.CONNECT=YES'
Write-Host ('API.CALL SDExecute ' + $env:ZAW_CMD)
$err = 0
$v = [ZawApi]::SDExecute((Z $env:ZAW_CMD), [ref]$err)
if ($v -eq [IntPtr]::Zero) { Write-Host ('PROBE.EXECUTE=NO err ' + $err + ' ' + (S ([ZawApi]::SDError()))); [ZawApi]::SDDisconnect(); exit 4 }
Write-Host ('PROBE.EXECUTE=YES err ' + $err)
Write-Host '---- begin session output ----'
Write-Host ((S $v) -replace [char]0xFE, "`n")
Write-Host '---- end session output ----'
[ZawApi]::SDFree($v)
[ZawApi]::SDDisconnect()
exit 0
'@
        $childPs = Join-Path $env:TEMP ('zaw-api-' + $Prefix + '.ps1')
        $childOut = Join-Path $env:TEMP ('zaw-api-' + $Prefix + '.out')
        $childErr = Join-Path $env:TEMP ('zaw-api-' + $Prefix + '.err')
        [IO.File]::WriteAllText($childPs, $child)
        $env:ZAW_DLL = $cliDll; $env:ZAW_PORT = "$apiPort"; $env:ZAW_USER = $A; $env:ZAW_PW = $pwA; $env:ZAW_ACCOUNT = $A.ToUpper(); $env:ZAW_CMD = 'RUN BP ZT9'
        try {
            Write-Host "   child        : powershell -NoProfile -ExecutionPolicy Bypass -File $childPs  (limit 120 s)"
            $pp = Start-Process -FilePath 'powershell.exe' -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $childPs) `
                  -RedirectStandardOutput $childOut -RedirectStandardError $childErr -NoNewWindow -PassThru
            $null = $pp.Handle   # without it ExitCode reads back empty after WaitForExit
            if (-not $pp.WaitForExit(120000)) {
                try { $pp.Kill() } catch { }
                $null = $pp.WaitForExit(5000)   # let the killed child let go of its output files before they are read
                Write-Host '   the API child did not finish in 120 s and was ended'
            }
            if (Test-Path -LiteralPath $childOut) { $out11 = [IO.File]::ReadAllText($childOut) }
            if (Test-Path -LiteralPath $childErr) { $err11 = [IO.File]::ReadAllText($childErr) }
            Write-Host "   child exit   : $($pp.ExitCode)"
        } finally {
            foreach ($v in @('ZAW_DLL', 'ZAW_PORT', 'ZAW_USER', 'ZAW_PW', 'ZAW_ACCOUNT', 'ZAW_CMD')) { Remove-Item -LiteralPath ('Env:' + $v) -ErrorAction SilentlyContinue }
            foreach ($f in @($childPs, $childOut, $childErr)) { Remove-Item -LiteralPath $f -Force -ErrorAction SilentlyContinue }
        }
    }
    Show "API session as $A, RUN BP ZT9 (T11)" (Strip $out11)
    Show 'the API child''s errors (T11)' $(if ($err11.Trim()) { $err11 } else { '(none)' })
    # Fable 5 Dec 26: a refused connect is not by itself 465 (the route, the password or TLS refuse too).  The audit lines this step
    # wrote say which: "api handover failed user=" is the handover (465's site); anything else is not.
    $auditNew11 = ''
    if (Test-Path -LiteralPath $audit11) {
        try {
            $fs = [IO.File]::Open($audit11, 'Open', 'Read', 'ReadWrite')
            try { if ($fs.Length -gt $auditLen11) { $null = $fs.Seek($auditLen11, 'Begin'); $buf = New-Object byte[] ($fs.Length - $auditLen11); $null = $fs.Read($buf, 0, $buf.Length); $auditNew11 = [Text.Encoding]::GetEncoding(28591).GetString($buf) } }
            finally { $fs.Close() }
        } catch { $auditNew11 = "(the audit trail could not be read: $_)" }
    }
    Show "the audit trail's api lines written during T11 (from byte $auditLen11 of $audit11)" (($auditNew11 -split "[\xFE`r`n]" | Where-Object { $_ -match '(?i)\bapi' }) -join "`n")
    Note 'T11 no "api handover failed" in the audit trail (the 465 site)' 0 (Count-Of $auditNew11 'api handover failed')
    Note "T11 the API session as $A started (PROBE.CONNECT=YES)" 1 ([regex]::Matches($out11, '(?m)^PROBE\.CONNECT=YES')).Count
    Note 'T11 the command ran (PROBE.EXECUTE=YES)' 1 ([regex]::Matches($out11, '(?m)^PROBE\.EXECUTE=YES')).Count
    Note "T11 OS.EXECUTE in the API session runs as $A ('ZTID $comp\$A')" 1 ([regex]::Matches($out11, '(?i)ZTID ' + [regex]::Escape($comp + [char]92 + $A) + '\b')).Count
    Note 'T11 PowerShell started there ("ZTERR 0 lines 1"; was 127)' 1 (Count-Of $out11 'ZTERR 0 lines 1')
    Note 'T11 no OS.EXECUTE refusal (10054) in the API session' 0 (Count-Of $out11 'is not permitted to use OS.EXECUTE')
    Note "T11 whoami.exe in the API session names $A ('ZTOS $comp\$A')" 1 ([regex]::Matches($out11, '(?i)ZTOS ' + [regex]::Escape($comp + [char]92 + $A) + '\b')).Count $false

    Step 'T10' "SDSYS LOGTO $A, RUN BP ZT9: OS.EXECUTE refused (P1); RUN BP ZT1 (no shell) runs"
    $o10 = Invoke-SDInternal @("LOGTO $A", 'RUN BP ZT9', 'RUN BP ZT1', 'LOGTO SDSYS')
    Show "LOGTO $A; RUN BP ZT9; RUN BP ZT1 (T10)" $o10
    Note "T10 after SDSYS's LOGTO into $A, OS.EXECUTE is refused (10054)" $true ((Count-Of $o10 'is not permitted to use OS.EXECUTE') -ge 1)
    Note 'T10 and nothing ran (no "ZTID <computer>\", no "ZTOS <computer>\")' 0 ([regex]::Matches($o10, '(?i)ZT(ID|OS) ' + [regex]::Escape($comp + [char]92))).Count
    Note "T10 a program without a shell runs ('ZT1 RAN $A')" $true ($o10 -match ('ZT1 RAN ' + [regex]::Escape($A) + '\b'))

    # 3 Dec 26 - RELEASE_1.1 429 (owner, 2 Dec: "429 yes"): a GROUP account may have SH, off until the administrator turns it on.
    # 5 Dec 26 - RELEASE_1.1 424 owes "one RUN.IN as an administrator-backed account, token read" (sdsvc/sdrunin.c 706-730,
    # runin_unelevate: Administrators made deny-only, the label lowered to Medium).  $Z is a USER account whose Windows user this
    # run puts in Administrators.  ZT12 prints its token's user and whoami's Administrators and Mandatory Label rows.  NAMED LIMIT
    # (Opus review, 5 Dec): the logon is Network S4U, which gives an administrator a FULL token (sdrunin.c 692-694), so deny-only and
    # Medium are runin_unelevate's work unless the network logon was filtered too (LocalAccountTokenFilterPolicy unset filters it);
    # this shows the outcome, not which of the two made it.  The parser's control is this caller's own token (elevated: enabled, High).
    Step 'T12' "SDSYS: $Z (a USER account whose Windows user is in Administrators), OS-ON, RUN.IN $Z RUN BP ZT12 - the child's token is $Z's, Administrators deny-only, Medium"
    $ctl12 = @(whoami /groups /fo csv /nh | Where-Object { $_ -match 'S-1-5-32-544|Mandatory Label' })
    Show 'this caller''s own token (the parser''s control)' ($ctl12 -join "`n")
    # 5 Dec 26 (owner, in chat: "go ahead and set"): the round sets LocalAccountTokenFilterPolicy=1 on the clone, so the Network
    # S4U logon is NOT filtered and a deny-only, Medium child is runin_unelevate's work alone.  Printed, so the reader knows which.
    $latfp = (Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' -Name LocalAccountTokenFilterPolicy -ErrorAction SilentlyContinue).LocalAccountTokenFilterPolicy
    Show 'LocalAccountTokenFilterPolicy on this machine' $(if ($null -eq $latfp) { 'not set (the network logon is filtered too: T12 shows the outcome, not which of the two made it)' } elseif ($latfp -eq 1) { '1 (the network logon is a full token: deny-only and Medium below are sdrunin''s runin_unelevate)' } else { [string]$latfp })
    Note 'T12 control: the parser finds this elevated caller''s Administrators row Enabled and its label High' $true `
         ((@($ctl12 | Where-Object { $_ -match 'S-1-5-32-544' -and $_ -match 'Enabled group' }).Count -eq 1) -and (@($ctl12 | Where-Object { $_ -match 'High Mandatory Level' }).Count -eq 1))
    $pwZ = New-SdTestPassword
    $o12a = Invoke-SDSys @("CREATE.ACCOUNT USER $Z SSH", $pwZ, $pwZ)
    Show "CREATE.ACCOUNT USER $Z (T12)" (($o12a -split "`n" | ForEach-Object { if ($_ -ceq $pwZ) { '<password>' } else { $_ } }) -join "`n")
    if ($null -ne (Get-Register $Z)) { $made += $Z } else { Refuse "$Z was not made - the output above says why." }
    $admGroup = (Get-LocalGroup -SID 'S-1-5-32-544').Name
    Add-LocalGroupMember -Group $admGroup -Member $Z
    # Get-LocalGroupMember throws on a member SID it cannot resolve (Opus review): a read that fails is reported, not a COULD NOT RUN
    try { $inAdm = @(Get-LocalGroupMember -Group $admGroup -ErrorAction Stop | Where-Object { ($_.Name -split '\\')[-1] -ieq $Z }).Count }
    catch { $inAdm = 'unreadable: ' + $_.Exception.Message }
    Note "T12 $Z's Windows user is in $admGroup (read back)" 1 $inAdm
    $zt12 = @'
os.execute "[Security.Principal.WindowsIdentity]::GetCurrent().Name" capturing w
crt "ZTID " : trim(w<1>)
os.execute "whoami /groups /fo csv /nh" capturing w
crt "ZTWHOERR " : os.error() : " lines " : dcount(w, @fm)
n = dcount(w, @fm)
for i = 1 to n
   if index(w<i>, "S-1-5-32-544", 1) then crt "ZTGRP " : field(w<i>, ",", 3) : " " : field(w<i>, ",", 4)
   if index(w<i>, "Mandatory Label", 1) then crt "ZTGRP " : field(w<i>, ",", 1)
next i
'@
    # (Opus script review, 5 Dec: the whole CSV row is about 81 characters; only the SID and attributes, or the label's name, are
    #  printed, so a wrap at 80 columns cannot split what is matched.)
    [IO.File]::WriteAllText((Join-Path $sysBp 'zt12'), (($zt12 -replace "`r", '') + "`n"))
    $o12 = Invoke-SDSys @("SET.FILE $Z bp $ptrZ", "COPY FROM BP TO $ptrZ ZT12", "RUN.IN $Z BASIC BP ZT12", "MODIFY.ACCOUNT $Z OS-ON", "RUN.IN $Z RUN BP ZT12")
    Show 'SET.FILE, COPY, RUN.IN BASIC, OS-ON, RUN.IN RUN (T12)' $o12
    $grp12 = @([regex]::Matches($o12, '(?m)^ZTGRP .*$') | ForEach-Object { $_.Value })
    Note "T12 ZT12 compiled in $Z by RUN.IN" 1 (Count-Of $o12 'Compiled 1 program(s) with no errors')
    Note "T12 the child's token is $Z's own Windows user ('ZTID $comp\$Z')" 1 ([regex]::Matches($o12, '(?i)ZTID ' + [regex]::Escape($comp + [char]92 + $Z) + '\b')).Count
    Note 'T12 whoami /groups ran under RUN.IN ("ZTWHOERR 0")' 1 ([regex]::Matches($o12, '(?m)^ZTWHOERR 0 ')).Count
    Note "T12 Administrators (S-1-5-32-544) is 'Group used for deny only' in the child" 1 (@($grp12 | Where-Object { $_ -match 'S-1-5-32-544' -and $_ -match 'Group used for deny only' })).Count
    Note "T12 the child's label is Medium ('Mandatory Label\Medium Mandatory Level')" 1 (@($grp12 | Where-Object { $_ -match 'Medium Mandatory Level' })).Count
    Note 'T12 disqualifiers: no Administrators row Enabled, no High label' 0 (@($grp12 | Where-Object { ($_ -match 'S-1-5-32-544' -and $_ -match 'Enabled group') -or $_ -match 'High Mandatory Level' })).Count

    # 5 Dec 26 - RELEASE_1.1 424 owes "the phantom rule (login 748-762) headless from a LOGTO'd session": a phantom started after
    # SDSYS's LOGTO into $A enters $A, NOT sdsys, WITHOUT the administrator flag (login:760 clears the seed).  ZT13 writes @WHO, @LOGNAME
    # and SYSTEM(1050) (MY_ADMIN, op_sys.c; any program may ask it) into zt13.out of its own BP.  The control is ZT13 run in SDSYS's
    # own session, which must say 1: without it a 0 from the phantom would prove nothing.  ($audit_read was the first instrument; a
    # user program's CALL of a $ name aborts with 1130 - Opus review, 5 Dec, op_jumps.c 115-119.)
    Step 'T13' "SDSYS: RUN BP ZT13 (control: admin 1); then LOGTO $A, PHANTOM RUN BP ZT13 - the phantom is in $A, admin 0"
    $zt13 = @'
open "BP" to f else crt "ZT13 NO BP" ; stop
t = "ZTWHO " : @who : @fm : "ZTLOG " : @logname : @fm : "ZTADM " : system(1050) : @fm : "ZTEND"
write t on f, "zt13.out"
crt "ZT13 WROTE " : @who
'@
    [IO.File]::WriteAllText((Join-Path $sysBp 'zt13'), (($zt13 -replace "`r", '') + "`n"))
    foreach ($old in @((Find-File $sysBp 'zt13.out'), (Find-File (Join-Path $dirA 'bp') 'zt13.out'))) { if ($null -ne $old) { Remove-Item -LiteralPath $old.FullName -Force } }
    $o13c = Invoke-SDSys @('BASIC BP ZT13', 'RUN BP ZT13', "COPY FROM BP TO $ptrA ZT13", "RUN.IN $A BASIC BP ZT13")
    Show 'BASIC, RUN in SDSYS; COPY, RUN.IN BASIC into a (T13)' $o13c
    $c13 = Find-File $sysBp 'zt13.out'
    # byte for byte (ISO-8859-1, as Get-Register): read as UTF-8 a raw field mark 0xFE would become U+FFFD and match nothing (Opus review)
    $c13t = $(if ($null -ne $c13) { ([Text.Encoding]::GetEncoding(28591).GetString([IO.File]::ReadAllBytes($c13.FullName)) -replace "\xFE", "`n") -replace "`r", '' } else { '' })
    Show "SDSYS's zt13.out (the control)" $c13t
    Note 'T13 control: ZT13 in SDSYS''s own session says it is the administrator ("ZTADM 1")' 1 ([regex]::Matches($c13t, '(?m)^ZTADM 1\s*$')).Count
    # two compiles in this one output: SDSYS's own BASIC BP ZT13 (the control's) and RUN.IN $A BASIC (round N counted 1 and failed)
    Note "T13 ZT13 compiled twice: in SDSYS, and in $A by RUN.IN" 2 (Count-Of $o13c 'Compiled 1 program(s) with no errors')
    $o13 = Invoke-SDInternal @("LOGTO $A", 'PHANTOM RUN BP ZT13', 'LOGTO SDSYS')
    Show "LOGTO $A; PHANTOM RUN BP ZT13 (T13)" $o13
    $ph13 = $null
    for ($i = 0; $i -lt 45 -and $null -eq $ph13; $i++) { Start-Sleep -Seconds 2; $ph13 = Find-File (Join-Path $dirA 'bp') 'zt13.out' }
    $p13t = $(if ($null -ne $ph13) { ([Text.Encoding]::GetEncoding(28591).GetString([IO.File]::ReadAllBytes($ph13.FullName)) -replace "\xFE", "`n") -replace "`r", '' } else { '' })
    Show "$A's zt13.out (the phantom's; waited up to 90 s)" $p13t
    Note "T13 the phantom wrote its record in $A" $true ($null -ne $ph13)
    Note "T13 the phantom is in $A ('ZTWHO $A'), not sdsys" 1 ([regex]::Matches($p13t, '(?im)^ZTWHO ' + [regex]::Escape($A) + '\s*$')).Count
    Note "T13 the phantom is not the administrator ('ZTADM 0')" 1 ([regex]::Matches($p13t, '(?m)^ZTADM 0\s*$')).Count

    Step 'T8' "SDSYS: MODIFY.ACCOUNT $G SH-ON - allowed on a group account now (10102), not refused (10105)"
    $o8 = Invoke-SDSys @("MODIFY.ACCOUNT $G SH-ON")
    Show "MODIFY.ACCOUNT $G SH-ON (T8)" $o8
    # OS.EXECUTE is yes here: T9 turned it on for g first.
    Note "T8 SH-ON on $G answers 10102 'Account $G has SH yes, OS.EXECUTE yes'" $true ($o8 -match ('(?i)Account ' + [regex]::Escape($G) + ' has SH yes, OS\.EXECUTE yes'))
    Note "T8 no 10105 refusal ('is a group account and has no Windows user')" 0 (Count-Of $o8 'is a group account and has no Windows user')

    Step 'T6' "$N's own Windows user over ssh: BASIC and SH refused in $N, then LOGTO ${G}: the group's program runs, BASIC compiles, SH runs as $N"
    $r6 = Invoke-SdAsTestUser -Name $N -Password $pwN -Commands @('BASIC BP NOSUCH', 'SH whoami', "LOGTO $G", 'RUN BP ZG6', 'BASIC BP ZG6', 'RUN BP ZG6', 'SH whoami')
    Show "ssh $N (exit $($r6.ExitCode))" ((Strip $r6.Out) + "`n" + $r6.Err)
    Note "T6 control: in $N BASIC is refused 12413" 1 (Count-Of $r6.Out 'Programs can only be compiled or cataloged by an account that has bp.edit')
    Note "T6 in $G the program runs twice ('ZG6 RAN $G')" 2 ([regex]::Matches($r6.Out, ('ZG6 RAN ' + [regex]::Escape($G) + '\b'))).Count
    Note "T6 in $G BASIC compiles: the group's bp.edit, the same for every member" 1 (Count-Of $r6.Out 'Compiled 1 program(s) with no errors')
    # SH whoami twice: refused in n (no SH; 10053 names n), then in g it prints n's OWN Windows user - only a real run prints
    # "<computer>\<n>"; the command line says "whoami" and the refusal says "<n> is not permitted", neither with the backslash.
    $whoN = $env:COMPUTERNAME + [char]92 + $N
    # 4 Dec 26: message 10053's own words are "%1 is not permitted to use the operating system shell" (sdsys/messages/10053);
    # this matched "use the shell" and so failed on a correct refusal (clone 201, c2010541).
    Note "T6 control: in $N SH is refused (10053 '$N is not permitted to use the operating system shell')" 1 ([regex]::Matches($r6.Out, ('(?i)' + [regex]::Escape($N) + ' is not permitted to use the operating system shell'))).Count
    Note "T6 in $G SH runs (the group's SH) as $N's own Windows user ('$whoN')" 1 ([regex]::Matches($r6.Out, ('(?i)' + [regex]::Escape($whoN) + '\b'))).Count

    # 4 Dec 26 - RELEASE_1.1 424: T9D's control, the same probe over ssh (sshd's logon), where whoami works.  Reported, not decisive.
    Step 'T9C' "$N over ssh, LOGTO $G, RUN BP ZTD - the whoami diagnosis's control (reported)"
    $r9c = Invoke-SdAsTestUser -Name $N -Password $pwN -Commands @("LOGTO $G", 'RUN BP ZTD')
    Show "ssh $N (exit $($r9c.ExitCode)) (T9C)" ((Strip $r9c.Out) + "`n" + $r9c.Err)
    Note 'T9C the probe ran over ssh (one "ZTDL D1 " line)' 1 ([regex]::Matches($r9c.Out, 'ZTDL D1 ')).Count $false
}
catch {
    if ("$_" -ne 'REFUSED') { Write-Host "verify-accountwork: THREW - $_"; Write-Host $_.ScriptStackTrace }
    $exitCode = 2
}
finally {
    Write-Host ''
    Write-Host '== removing what this run made'
    try { Show 'pointers' (Invoke-SDSys @("DELETE VOC $ptrA", "DELETE VOC $ptrG", "DELETE VOC $ptrZ")) } catch { Write-Host "   DELETE VOC threw: $_" }
    foreach ($d in @($sysBp, $sysObj)) { foreach ($p in @('zt1', 'zg6', 'zt9', 'ztw', 'ztd', 'zt12', 'zt13', 'zt13.out')) {
        @(Get-ChildItem -LiteralPath $d -File -ErrorAction SilentlyContinue | Where-Object { $_.Name -ieq $p }) |
            ForEach-Object { Remove-Item -LiteralPath $_.FullName -Force -ErrorAction SilentlyContinue } } }
    # T12 put $Z's Windows user in Administrators: taken out first, so DELETE.ACCOUNT meets the account as it made it
    try { Remove-LocalGroupMember -Group (Get-LocalGroup -SID 'S-1-5-32-544').Name -Member $Z -ErrorAction Stop; Write-Host "   $Z taken out of Administrators" } catch { }
    foreach ($x in @($G, $A, $N, $Z)) {
        if ($made -notcontains $x -and $null -eq (Get-Register $x)) { continue }
        # 5 Dec 26: one Y - delacc asks one question (delacc input yn); a second Y reached TCL as "Y is not in your VOC".
        try { Show "DELETE.ACCOUNT $x" (Invoke-SDSys @("DELETE.ACCOUNT $x", 'Y')) } catch { Write-Host "   DELETE.ACCOUNT $x threw: $_" }
        $stillReg = ($null -ne (Get-Register $x))
        $stillWin = [bool](Get-LocalUser -Name $x -ErrorAction SilentlyContinue)
        Write-Host ("   {0}: register {1}   windows user {2}" -f $x, $(if ($stillReg) { 'STILL THERE' } else { 'gone' }), $(if ($stillWin) { 'STILL THERE' } else { 'gone' }))
    }
}

Write-Host ''
$script:checks | Format-Table -AutoSize | Out-String -Width 220 | Write-Host
$failed = @($script:checks | Where-Object { $_.Decisive -eq 'yes' -and $_.Result -eq 'FAIL' })
try { Stop-Transcript | Out-Null } catch { }
if ($failed.Count -gt 0) { Write-Host "verify-accountwork: FAILED - $($failed.Count) decisive check(s)."; exit 1 }
if ($exitCode -ne 0) { exit $exitCode }
if ($script:checks.Count -lt 20) { Write-Host "verify-accountwork: VOID - only $($script:checks.Count) checks were made; a run that measured less is not a pass."; exit 2 }
Write-Host 'verify-accountwork: PASSED - LOGTO was the entered account, the group gave every member its rights, and what SDSYS made belonged to the account.'
exit 0
