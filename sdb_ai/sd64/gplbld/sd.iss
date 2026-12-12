; sd.iss - Inno Setup script for SD on Windows
;
; Build:
;   cd sdb_ai/sd64
;   make sd
;   python3 gplbld/stage.py --stage ../../stage --force --bootstrap
;   "C:\Program Files (x86)\Inno Setup 6\ISCC.exe" /DStage=..\..\stage gplbld\sd.iss
;
; This packages the tree gplbld/stage.py produces.  It does not build anything
; and it must not: the staged tree is already compiled AND already bootstrapped,
; which is what lets an install be a file copy needing neither Python nor a
; compiler on the target.  See PROJECT_STATUS.md 5.16.
;
; THE LAYOUT IS LOAD-BEARING, NOT TIDINESS.  Binaries go in
; C:\Program Files\SD\usr\bin, two components down, because shipping
; msys-2.0.dll beside sd.exe relocates the entire POSIX namespace: the runtime
; derives its root by stripping TWO components from the directory holding the
; DLL.  usr\bin puts the root on C:\Program Files\SD\.  One level up and the
; root becomes C:\Program Files\, which would mean creating C:\Program Files\dev.
; etc\fstab then maps /dev/shm back out to C:\ProgramData\SD\shm, because
; shm_open() creates files there and Program Files is read-only to ordinary
; users.  Both are measured, not guessed - the trap is in PROJECT_STATUS.md 6.
;
; Do not "simplify" this by putting the executables directly in the app folder.

#ifndef Stage
  #define Stage "..\..\stage"
#endif
#ifndef AppVer
  #define AppVer "WC2.0-2"
#endif

; 11 Dec 26 - AppVer WC2.0-1 -> WC2.0-2, a bug-fix release for Windows only (owner, 11 Dec: "we have to do a 2.0-2 release now
; for windows only"; RELEASE_1.1 469, a phantom held its window).  AppId unchanged, so WC2.0-1 -> WC2.0-2 is an upgrade.
; 06 Dec 26 - AppVer WC2.0-0 -> WC2.0-1, the 2.0-1 release (owner, 6 Dec: "prepare 2.0-1").  The same places move with it
; as on 22 Nov; AppId is unchanged, so WC2.0-0 -> WC2.0-1 is a recognised upgrade.

; 22 Nov 26 - AppVer W2.0-0 -> WC2.0-0, owner's instruction: "WC2.0-0 for core, WS2.0-0 for [solo] ... so that the user sees
; those release numbers".  The installer becomes sd-setup-WC2.0-0.exe (OutputBaseFilename); the kernel and BASIC stamps
; (revstamp.h, both copies) and the $release VOC record say the same, as login compares system(1012) with SD.REV.STAMP.

; 29 Sep 26 - AppVer W1.1-0 -> W1.1-1 (RELEASE_1.1 112, English only), owner's
; instruction.  The release string moved in lockstep in the same five places as
; on 15 Sep.  AppId is unchanged, so W1.1-0 -> W1.1-1 is a recognised upgrade.

; 26 Sep 26 - OPTIONAL PYTHON INSTALL, owner's instruction: the release zip
; carries python.org's installer in python\ beside this .exe, and an unchecked
; task installs it for all users.  Nothing is added to the installer itself.
; See the "installpython" task and InstallPython.
;
; 15 Sep 26 - AppVer W1.0-0 -> W1.1-0 (RELEASE_1.1), owner's instruction.  This
; renames the installer to sd-setup-W1.1-0.exe (OutputBaseFilename), the caption
; and the Apps & Features entry.  SD's own release string moved in lockstep -
; gplsrc/revstamp.h, gplsrc/sdclilib/revstamp.h, sdsys/gpl.bp/revstamp.h and the
; $release records in newvoc and voc_template - so SYSTEM(1012) and every banner
; read W1.1-0 too; the segment numerics in gplsrc/revstamp.h were left as W1.0-0
; shipped them.  AppId is unchanged, so W1.0-0 -> W1.1-0 is a recognised upgrade.
;
; 1 Sep 26 - THE PRODUCT IS "SD Core", AND THE WIZARD SAID "SD".  Owner, on
; reading the caption during the guest run: "the title of the sd setup dialog
; should be SD Core W1.0-0 (the word Core is missing)".  sd.exe's own banner has
; said "SD Core for Windows" throughout, so the installer was the odd one out.
; AppVerName is {#AppName} {#AppVer}, so this one define fixes the caption AND
; the Apps & Features entry, which read "SD W1.0-0".
;
; WHAT ELSE MOVES, TRACED RATHER THAN ASSUMED.  DefaultGroupName is {#AppName}
; too, so a FRESH install's Start Menu folder becomes "SD Core"; an upgrade
; keeps the old one, because UsePreviousGroup defaults to yes.  DefaultDirName
; is the literal {autopf}\SD and does NOT move - the install path stays
; C:\Program Files\SD, which the disclosure page promises is fixed.  AppId is
; untouched, so upgrades are still recognised.  The two scripts that find the
; install by name both still match: VerifyInstall1.ps1:252 and sdtestuser.ps1
; use -like 'SD *', and capture-state.ps1:217 uses -match 'SD'.
#define AppName    "SD Core"
#define AppPublisher "SD Core"
; 22 Nov 26 - AppPublisher was "String Database" (Apps & features shows it); owner: "String Database" should appear nowhere a user could see it.
#define DataDir    "{commonappdata}\SD"

[Setup]
AppId={{9F2B7C41-3D6A-4E58-9B0F-5C7A1E2D8B34}
AppName={#AppName}
AppVersion={#AppVer}
AppVerName={#AppName} {#AppVer}
AppPublisher={#AppPublisher}
DefaultDirName={autopf}\SD
DefaultGroupName={#AppName}
DisableProgramGroupPage=yes

; 22 Aug 26 - THE INSTALL LOCATION IS NOT A CHOICE.  Owner's decision: the DATA
; tree is not offered as one - DataDir is #defined above as {commonappdata}\SD,
; a compile-time constant with no wizard page - so offering an alternative to
; {autopf}\SD was an asymmetry with nothing behind it.  A user who moved the
; program directory got a half-movable install: the programs somewhere of their
; choosing, the data always in C:\ProgramData\SD.
;
; AND IT WAS NOT COST-FREE, WHICH IS HOW IT WAS FOUND.  Twenty-one verify
; scripts locate the install as "$env:ProgramFiles\SD", and assert-current.ps1:40
; hardcodes the literal "C:\Program Files\SD\usr\bin\sd.exe" - so on an install
; the user had moved, the staleness guard would compare against a path that does
; not exist and the whole suite would fail without saying why.  Inno DOES record
; the real location (HKLM ...\Uninstall\{AppId}_is1, InstallLocation, measured
; 22 Aug), so teaching all twenty-two to read it was possible; removing the
; choice removes the class of fault instead.
;
; UsePreviousAppDir=no MATTERS AS MUCH AS DisableDirPage.  Without it Inno
; reuses the directory a PREVIOUS install recorded, so a machine that once
; installed elsewhere would keep doing so and the pin would silently not apply
; there - which is the one case this is for.
;
; /DIR= ON THE COMMAND LINE STILL OVERRIDES BOTH.  That is Inno's behaviour and
; is left alone: it is an explicit act by somebody who has read this far, not a
; wizard page a user clicks past.
DisableDirPage=yes
UsePreviousAppDir=no
OutputBaseFilename=sd-setup-{#AppVer}
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
; 8 Nov 26 - taller, so the tasks page shows every box without scrolling once the opengates box is back (RELEASE_1.1 185's stated remedy).
; 10 Nov 26 - 150, Inno's most (170 was refused: "Value of WizardSizePercent is invalid"), for the start box (RELEASE_1.1 210): at 145 the
;   owner saw Home screen and not Command prompt, below the bottom of the list.  The choice is now ONE box under 5), so one line more, not three.
; 21 Nov 26 - 140 wide (RELEASE_1.1 375, the owner on VM sit12: "Can the finish dialog be made wider to reduce the scroll" - a Keep reinstall's
;   closing page needed three screens).  The text column of every page and of the closing report (ShowFinishedReport reads the page's own
;   width) grows with it; no page of this script sets a fixed width.
WizardSizePercent=140,150

; 02 Sep 26 - WINDOWS 10 AND 11, NOTHING EARLIER.  Owner's ruling, 2 Sep 2026:
; "I don't believe in supporting versions no longer supported by the vendor",
; and then, on 10: "just because 10 is still in extended support".
;
; ***SO THE FLOOR IS A SUPPORT DATE, NOT A TECHNICAL LIMIT, AND IT WILL MOVE.***
; Nothing here needs anything Windows 10 lacks; 10 is admitted because Microsoft
; still supports it and drops out when that ends.  Whoever raises this to 11 is
; applying the rule rather than changing it - do not go looking for the feature
; that stopped working, because there is not one.
;
; 10.0 ADMITS BOTH 10 AND 11, which is not obvious: Windows 11 reports itself as
; NT 10.0 and is told apart by build number, not version.  So one directive
; covers both and excludes 8.1 and earlier.
;
; IT WAS ABSENT UNTIL NOW, which meant Inno's own default applied - Windows 7
; SP1 - so the installer had been promising four unsupported versions it was
; never tested on.  Found 2 Sep 2026 while checking whether TaskDialogMsgBox
; could fall back to a plain MsgBox on an older Windows; it cannot arise here,
; and the check turned up this instead.
MinVersion=10.0

; Creating C:\Program Files\SD and writing the ACLs on C:\ProgramData\SD both
; need an elevated token, and so does installing OpenSSH Server.  Inno asks for
; it through UAC, which is why the installer can do things a normal SD session
; cannot - creating Windows accounts among them.
PrivilegesRequired=admin

; Inno warns that {username} is a per-user value being used in an
; administrative install, and it is right to.  We mean it, and the limit is
; understood: {username} is whoever authenticated the UAC prompt.  When an
; administrator installs SD for themselves - the common case, and the one the
; opt-in ssh checkbox is aimed at - that is the right person.  When a STANDARD
; user runs setup and an administrator types credentials, it is the
; administrator who joins sdusers and the standard user who does not, and they
; will find SD cannot open its files.  There is no reliable way to ask Inno who
; is at the keyboard, so the final message tells the user how to add anyone
; else - with CREATE.ACCOUNT, which is the only answer it gives.  It used to
; offer "net localgroup sdusers <name> /add" as a fallback for somebody who
; already has a Windows account; that was dropped on 15 Aug 2026 because it does
; not work.  See the comment on the MsgBox itself.
UsedUserAreasWarning=no

; The server is PE32+ and the MSYS2 runtime is 64 bit.  There is no 32 bit build.
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible

; The PATH entry below is a machine environment change; without this the
; setting does not reach already-running processes.
ChangesEnvironment=yes

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Messages]
; 1 Sep 26 - reworded from Inno's stock SelectTasksLabel2 at the owner's request.
; [name] renders as AppName, "SD Core".  Must sit after [Languages], which is
; what it overrides.
SelectTasksLabel2=Select additional tasks for Setup to perform while installing [name], then click Next.
; 19 Nov 26 - RELEASE_1.1 356: Inno's stock ReadyLabel2a ends "or click Back if you want to review or change any settings", and an
; upgrade that skips every earlier page shows Ready FIRST, with no Back button (sit6, Solo).  One sentence that is true either way.
ReadyLabel2a=Click Install to continue with the installation.

[Tasks]
; 30 Nov 26 - S.316, THE OWNER ON THE THREE OPEN DIFFERENCES: "on all three follow linux core" (Linux chat, mail
; 2026-11-30T2230).  Linux Core asks none of them, so this page loses three: (1) NO "Add SD Core to the system PATH" BOX -
; PATH is added on every first install, as Linux's /usr/local/bin (the [Registry] entry; an administrator's earlier
; append.sd.path off survives a Keep reinstall, PathNoteSaysOff); (2) NO "Install Python" BOX OR PAGE - Python is
; installed whenever python.org's installer is beside this one and no all-users 3.13+ is registered (PythonChosen);
; (3) WITH AN ssh SERVER ALREADY INSTALLED, ONE BOX, UNTICKED, THAT ONLY OPENS - unticked leaves the server and its
; firewall rule exactly as they were (ApplySshFirewall), as Linux Core never touches a server it did not install.
; The groups are renumbered 1-3.  Guards: test-followlc-units.py.

; ===========================================================================
; ssh IS TWO SEPARATE CHOICES AGAIN, AND THE SECOND DEPENDS ON THE FIRST.
; Owner's ruling, 30 Aug 2026, superseding the 16 Aug 2026 decision that made
; the server unconditional:
;
;   "if an ssh server is installed, the user should have a separate choice to
;    allow remote access.  If a server is not installed the user should have
;    two choices, install the server, and allow remote access.  Allowing remote
;    access should not be an option if they choose not to install the ssh
;    server."
;
; THAT IS THREE REQUIREMENTS AND THEY DO NOT FIT ONE [Tasks] ENTRY, which is
; why there are four below for what a reader sees as at most two boxes.
;
;   server ABSENT   -> "sshserver" (install it) and, INDENTED UNDER IT,
;                      "sshserver\sshremote" (allow remote access).
;   server PRESENT  -> the remote box alone, because there is nothing to
;                      install; this is PRE_RELEASE 76, where the installer
;                      previously asked nothing at all and set no firewall.
;
; ***THE DEPENDENCY IS INNO'S, NOT OURS, AND THAT IS THE POINT.***  A child
; task written "parent\child" is greyed AND unchecked by Inno whenever the
; parent is unchecked.  So "allowing remote access should not be an option if
; they choose not to install the ssh server" is enforced as a UI STATE the
; reader can see, not as an error message after the fact.  Do not replace this
; with a validation check in NextButtonClick: that would let the box be ticked
; and then complain, which is the thing the owner asked against.
;
; WHY A CHILD CANNOT SERVE BOTH CASES.  Inno does not create a child whose
; parent's Check is False, so the "server present" case cannot reuse
; sshserver\sshremote - the parent is not there to hang it on.  Hence the two
; flat entries below it, whose Checks are mutually exclusive with the child's.
;
; ***AND THE TWO FLAT ONES DIFFER ONLY IN THEIR DEFAULT, WHICH IS READ FROM THE
; MACHINE.***  Owner's ruling, 30 Aug 2026, on what an unticked box should do to
; an ssh server SD did not install: the box shows the CURRENT firewall scope, so
; leaving it alone changes nothing in either direction.  Ticking an unticked box
; opens; unticking a ticked box restricts.  The alternative - always defaulting
; unchecked and restricting on apply - would silently loopback-lock the ssh a
; site already uses for its own administration, because OpenSSH-Server-In-TCP is
; Windows' shared rule and not one of ours.  SshCurrentlyOpen reads it.
;
; THE GROUP IS "ssh:" RATHER THAN "Remote access:" because the first box is not
; about remote access at all - it is about whether the service exists.
; ***THE TWO FLAGS BELOW ARE THE WHOLE OF THE THREE STATES, AND LEAVING THEM OFF
; PRODUCED TWO WRONG ONES.  Measured 30 Aug 2026 by the owner at the wizard, and
; then read out of Inno's own help (ISetup.chm, "Tasks section") rather than
; guessed a second time:***
;
;   dontinheritcheck - "Specifies that the task should not automatically become
;                       checked when its parent is checked."
;   checkablealone   - "Specifies that the task can be checked when none of its
;                       children are.  BY DEFAULT, if no Tasks parameter
;                       directly references the task, unchecking all of the
;                       task's children will cause the task to become
;                       unchecked."
;
; WITHOUT THEM THE OWNER SAW EXACTLY WHAT THE DEFAULTS PROMISE: ticking the
; server ticked the remote box with it, and unticking the remote box untick the
; SERVER - so "install the server, no remote access" could not be expressed at
; all.  The three states he asked for are:
;
;   parent off                -> no server, and the child cannot be selected
;                                ("A child task can't be selected if its parent
;                                task isn't selected" - same help topic)
;   parent on, child off      -> server, no remote access   <- needs BOTH flags
;   parent on, child on       -> server with remote access
;
; ***AND THE `Check:` ON THE [Run] ENTRY IS NOT THE `Tasks:` PARAMETER THE HELP
; MEANS.***  The exemption reads "unless a Tasks parameter DIRECTLY REFERENCES
; the parent task"; install-ssh.ps1 carries `Check: SshServerWanted`, which is a
; Check and not a Tasks parameter, so the exemption does not apply here and
; checkablealone is doing real work rather than being belt-and-braces.
; 1 Sep 26 - OPT-IN, NOT OPT-OUT, AND THE COST IS ON THE LABEL.  Owner's ruling,
; 1 Sep 2026: do not tick this by default.  Installing the server is a
; Feature-on-Demand download from Windows Update that is a few minutes on a fast
; machine and up to about an hour on a slow one, and forcing that on every
; install - for a server the administrator may not need, since an administrator
; reaches SD Core by elevation rather than over ssh - is a deal-breaker for an
; open-source tool.  So it defaults OFF (Flags: unchecked) and the cost lives in
; the Description, at the choice, rather than on a page of its own: the owner's
; word, "I don't like having the explanation separate from the choice."
;
; LEAVING IT OFF DOES NOT MAKE ACCOUNTS UNUSABLE, and the label must not imply it
; does.  Owner's correction, 1 Sep 2026: an account can also be reached through
; the API - a separate port-4247 listener (its own choice below), NOT carried
; over ssh (sd.iss:349, "the ssh tunnel is no longer part of the design") - so
; creating accounts is independent of whether an ssh server exists.  What ssh
; provides is interactive sign-in over "ssh localhost" or remotely.  The older
; "accounts sign in over ssh and nothing else" premise is wrong and is filed
; separately.  PRE_RELEASE_FIXES 124.
Name: "sshserver"; Description: "Install the OpenSSH server"; \
    GroupDescription: "1)  SSH Server - Availability and Access:"; Flags: checkablealone unchecked; \
    Check: SshServerAbsent

; 03 Dec 26 - RELEASE_1.1 440 (owner: remote access is for remote workers and travelling administrators): "other computers", not
; "on your network" - the box opens every type of network (437).
Name: "sshserver\sshremote"; Description: "Let other computers connect to this one over ssh (port 22)"; \
    Flags: unchecked dontinheritcheck; \
    Check: SshServerAbsent and (not KeptConfReinstall)

; 20 Sep 26 - THE GROUP HEADING IS THE MESSAGE.  A popup used to open on this page
; to say OpenSSH was already installed and what SD would do to it; the owner: it
; "shouldn't be the first one and the whole text could be summarized on the
; screen where it would be chosen ... with the simple line 'The ssh server is
; already installed.'"  The present-server task is the only row of this group
; that shows on such a machine, so its heading says it in place of "SSH Server -
; Availability and Access".
; 30 Nov 26 - S.316 ("on all three follow linux core"): ONE BOX, UNTICKED, THAT ONLY OPENS.  Until today two boxes,
; sshremoteshut (unticked) and sshremoteopen (TICKED where port 22 was open), and unticking the second RESTRICTED a
; server SD did not install (PRE_RELEASE 76).  Linux Core never restricts one: Enter leaves it exactly as it was, and
; its "local and remote" only opens.  Ticked here: ssh-firewall.ps1 -Open.  Unticked: ApplySshFirewall does nothing.
Name: "sshremotepresent"; Description: "Let other computers connect to this one over ssh (port 22)"; \
    GroupDescription: "1)  The ssh server is already installed."; Flags: unchecked; \
    Check: (not SshServerAbsent) and (not KeptConfReinstall)

; ===========================================================================
; 25 Aug 26 - THIS IS NO LONGER A TASK.  THERE IS NO CHECKBOX.  The work still
; happens on every install; what has gone is the pretence that it was optional.
;
; OWNER'S REASON, AND IT IS THE WHOLE OF IT: "My suggestion would be to change
; it from a tick box that can't be ticked off, to just a statement without a
; tick box.  Seeing a tick box a user just assumes it is an option."  A
; checkbox is a promise that unticking is supported.  This was ticked by
; default and expected never to be unticked, which made the checkbox the
; misleading part - not the wording, which 5.9's option C had already fixed.
;
; WHAT MADE IT SAFE TO DROP THE OPT-OUT.  The opt-out existed for the machine
; that already had an ssh server somebody else configured.  Since the same day,
; InitializeSetup REFUSES TO INSTALL on such a machine at all
; (ssh-preflight.ps1), so that machine no longer reaches this page.  On the
; machine that is left - Windows' own server, configured by nobody but SD -
; there was never a case for declining.
;
; It was disclosed on a "Before you install" page instead, which was deleted on
; 20 Sep 26 (owner's instruction); the ssh consequences are now said only in the
; ssh task label, the box shown when OpenSSH is already installed, and the
; closing dialog.
;
; ApplyAllowGroups no longer tests WizardIsTaskSelected: see its own comment.
; The reasoning below is kept because it is why the step exists and what it
; costs, none of which changed.
; ===========================================================================
;
; THE SECOND LAYER OF 5.6.2.  PROMOTED FROM A SUBTASK on 16 Aug 2026, because
; the parent it hung off no longer exists.
;
; ITS Check IS GONE - owner's decision, 21 Aug 2026, and the comment it replaces
; said "Do not remove it".  That reasoning was right about the risk and wrong
; about the mechanism, and the mechanism made the task a ONE-SHOT:
;
;   - Uninstall ALWAYS strips SD's block (RemoveAllowGroups, below).
;   - SshServerAbsent asks whether sshd.exe was missing BEFORE THIS INSTALL
;     BEGAN - SshWasAbsent, set in InitializeSetup.
;   - SD'S OWN FIRST INSTALL PUTS sshd.exe THERE FOR EVER.
;
; So it worked exactly once, on a machine with no ssh server, and every cycle
; since removed it and could not re-apply it.  Found 21 Aug 2026 by
; verify-routes.ps1: 30/32, and the two failures were this - sshd_config stock,
; no AllowGroups and no ForceCommand.  THE ForceCommand HALF IS THE SHARP ONE:
; without it an ssh session lands at a PowerShell prompt instead of in SD, so an
; account confined to sdsshonly gets a shell on the server - the thing the
; confinement exists to prevent, arriving by the far door.
;
; AND IT IS ON BY DEFAULT - owner's decision, 21 Aug 2026, the second change to
; this task that day.  "Flags: unchecked" is gone.
;
; WHAT THAT REVERSES, AND IT IS WORTH BEING HONEST ABOUT.  When the Check came
; off earlier the same day, the note here said 5.9 - "we never reconfigure an
; ssh server we did not install" - was carried by Flags: unchecked, because
; nothing happened unless an administrator ticked a box.  That is no longer
; true: A SILENT INSTALL NOW APPLIES THIS, since an Inno task without
; "unchecked" is selected in silent mode too.
;
; WHAT STILL CARRIES IT IS allow-ssh-groups.ps1's SECOND REFUSAL, and it is the
; stronger of the two guards rather than the weaker: it reads sshd_config and
; REFUSES if an AllowGroups, AllowUsers, DenyGroups or DenyUsers line is already
; there.  So somebody else's access policy is never widened, replaced or merged
; into - which is the thing 5.9 exists to protect.  What has gone is the
; protection against SD configuring a server on a machine that has NO policy at
; all, and on such a machine SD's model is the only model there is.
;
; THE COST IS STATED IN THE DESCRIPTION AND HAS NOT CHANGED: ForceCommand stops
; scp and sftp working FOR EVERYONE on the machine.  It is now the default
; rather than a choice, so the description is the only warning an administrator
; gets before accepting it, and the box can still be UNticked.
;
; Limiting ssh is about SD's access model rather than about who installed the
; server, which is why the Check went; making it the default says that model is
; what SD expects to be running under rather than an option somebody remembers.
;
; SshWasAbsent IS STILL RIGHT FOR THE OTHER TWO USES and keeps its Check: the
; firewall step and the "did SD put this here" report are both genuinely about
; whose server it is.
;
; TWO BACKSTOPS REMAIN IN allow-ssh-groups.ps1, and the second is the one that
; matters now: it refuses if sshd_config ALREADY says who may connect, so it
; cannot silently widen or replace somebody else's policy.
;
; The deny rights say where an account may NOT log in.  This says who may ssh at
; all: two independent controls rather than one.  Still off by default, because
; it writes to a file outside SD's own tree.
;
; THE LIST INCLUDES ADMINISTRATORS.  Without that the machine's own
; administrator loses ssh the moment this is applied - the caution in 5.6.2, and
; the reason this is offered rather than done silently.  allow-ssh-groups.ps1
; resolves the name from S-1-5-32-544 rather than writing "Administrators",
; which would be wrong on a localised Windows.
;
; THE DESCRIPTION NAMES scp AND sftp because the ForceCommand half of that
; script stops them working for everyone, which follows from the decision and is
; not a side effect that was missed - but it is not something to discover after
; ticking a box that only mentioned AllowGroups, which is what it used to say.
; 24 Aug 26 - DESCRIPTION LEADS WITH THE DESTRUCTIVE EDGE.  On a machine that
; already has sshd and uses it - for scp, for sftp, for a shell - ticking this
; without reading breaks that use silently.  The 21 Aug flip made this default-
; ticked; option C from PROJECT_STATUS.md 5.9 keeps that (Flags: unchecked
; would trade one problem for a weaker default; SshWasAbsent would reintroduce
; the "task a one-shot" trap allow-ssh-groups.ps1:22-27 records), so the
; warning has to be in the description itself, and it has to be the first
; thing read.  Previous wording was "Limit ssh to SD users and administrators,
; and put every ssh session straight into SD (disables scp and sftp)" - the
; sharp edge was at the end, past a comma and inside a parenthesis, which was
; exactly what a reader who scanned would skip.
; (no Name: line here on purpose - see the 25 Aug 26 note at the top of this
;  block.  The wording that used to be the Description appeared on a
;  "Before you install" page as a statement; that page was deleted 20 Sep 26.)

; THE API PORT.  Owner's decision, 21 Aug 2026: the API is reached AT THE PORT,
; at 4247 (fixed since 01 Oct 26, owner's ruling; it was 4243), and the ssh
; tunnel is no longer part of the design (8, posture B reversed).
; gplsrc/sdwind.c binds every interface and gplbld/stage.py ships APIPORT=4247
; active, so the firewall rule is what decides who may reach it.
;
; ===========================================================================
; 25 Aug 26 - OPT-IN NOW.  Owner's decision, reversing the default this block
; argued for.  The paragraph it reverses is kept below rather than deleted,
; because the argument was a real one and a future session should be able to
; see what was traded away.
;
; WHAT DECIDED IT.  The two remote options defaulted OPPOSITE ways - ssh off
; unless ticked, the API on unless cleared - and both open a port to the local
; network.  That asymmetry was found while writing the stand-alone mode page,
; when a summary line describing both as "optional" turned out to be true and
; still misleading.  A default that has to be explained in the sentence next to
; it is the wrong default; the owner's own rule about the limitssh checkbox -
; "seeing a tick box a user just assumes it is an option" - is the same
; instinct pointing the other way.
;
; WHAT IT COSTS, STATED PLAINLY, because the superseded argument below is right
; about it: somebody who wanted a remote API client and did not read the task
; list now gets "cannot connect".  ApplyApiFirewall's not-wanted branch already
; prints the exact command to open it later, and the mode page names the API as
; one of the things a full installation is FOR, so it is a discoverable failure
; rather than a silent one.
;
; Nothing else changed: ApplyApiFirewall already scoped the rule to loopback
; when the task was not selected, exactly as ApplySshFirewall does.
; ---------------------------------------------------------------------------
; SUPERSEDED 25 Aug 26, kept for its reasoning:
;
;   TICKED BY DEFAULT, AND IT IS THE ONE TASK HERE THAT DIFFERS FROM sshremote
;   ON PURPOSE.  sshremote is unchecked because ssh has a use for somebody who
;   never wants a remote connection at all - a local user reaches SD by ssh'ing
;   to localhost, which is the case that made the ssh server mandatory.  THE API
;   HAS NO SUCH CASE after this change: its whole purpose is a client on another
;   machine, so an install that leaves the port firewalled off ships a feature
;   that does not work, with "cannot connect" as the symptom of not having read
;   the task list.  That is the same argument gplbld/stage.py records for APIPORT
;   itself being active.
; ===========================================================================
; 26 Aug 26 - GATED, matching sshremote two entries above.  A stand-alone
; install writes an sd.conf with no APIPORT, so SD opens no socket at all and
; ApplyApiFirewall exits: the box could never do anything.  Offering it two
; screens after the mode page promised no port was opened is the fault, not
; the firewall rule.  sshremote's Check also carries SshServerAbsent; there is
; no equivalent condition here, so this one is the mode alone.
; 30 Aug 26 - THIS IS A SERVICE SWITCH NOW, NOT A FIREWALL SWITCH.
; PRE_RELEASE_FIXES 75, the owner's ruling of 30 Aug 2026: "the api box
; unchecked should mean not provide the service at all - the port should not be
; left open."  So it no longer decides who may reach a listener that exists
; regardless; it decides whether SD opens one at all, by choosing which sd.conf
; is installed ([Files]).  The firewall then FOLLOWS the service rather than
; gating it.
;
; NO Check: AT ALL ANY MORE.  It used to carry "not StandaloneChosen"; the mode
; that condition referred to is gone, and this box is what replaced it.
; 30 Aug 26 - THE THIRD STATE IS BACK, AS A CHILD TASK.  PRE_RELEASE_FIXES 75.
; The ruling above stands untouched - an unticked parent still means SD opens no
; socket at all - and the cost the entry recorded is what this removes: with one
; box, a program on THIS machine talking to 127.0.0.1:4243 had to tick it, and
; ticking it also opened the port to the network.
;
; ***THE SHAPE IS THE ONE ALREADY RULED FOR ssh, NOT A NEW IDEA.***  sshserver /
; sshremote is a parent and a child, and Inno greys and unchecks a child whose
; parent is unchecked - so "you cannot let the network in without providing the
; service" is a state the reader SEES rather than a message after the fact.
;
; AND THE DEFAULT MOVES THE SAFE WAY: ticking the parent alone now leaves the
; rule RESTRICTED to this computer.  Opening 4247 to the network is a second,
; deliberate click rather than a side effect of wanting the API at all.
; remote.api on|local|off (entry 78) changes it afterwards either way.
; 31 Aug 26 - THE THREE FLAGS THAT MAKE THE PAIR BEHAVE.  PRE_RELEASE_FIXES 85,
; RE-OPENED because the entry was struck on "ISCC compiled it" and the owner
; then watched the wizard: "the two API entries are linked together like the ssh
; entries were before they were fixed.  If you select or delete one, you select
; or delete both."
;
; ***THAT REVERSED THE ENTIRE POINT OF 85.***  Without dontinheritcheck, Inno
; ticks the child whenever the parent is ticked - so asking for the API re-ticked
; "let other computers reach it" and the default opened 4243 to the network
; again, which is the exact cost this entry exists to remove.
;
; THE SAME TWO FLAGS 67 ALREADY PAID FOR, READ OUT OF ISetup.chm RATHER THAN
; ASSUMED A THIRD TIME.  dontinheritcheck - "the task should not automatically
; become checked when its parent is checked".  checkablealone - "the task can be
; checked when none of its children are", because by default "unchecking all of
; the task's children will cause the task to become unchecked", which is what
; made unticking the child also untick the parent on the ssh pair.
;
; THE PARENT KEEPS unchecked AND THE ssh PARENT DOES NOT, AND THAT IS THE
; RULING RATHER THAN AN INCONSISTENCY: 75 says an unticked API box means SD
; opens no socket at all, so the API defaults OFF; the ssh server defaults ON
; when the machine has none.
;
; AND THE CHILD'S GroupDescription IS GONE.  The ssh child carries none - the
; parent's heading covers the group - and a second copy on the child is what
; made this pair render unlike the one it was copied from.
;
; ***ONLY THE WIZARD CAN JUDGE THIS.  ISCC CHECKS THAT TASKS COMPILE, NOT THAT
; THEY BEHAVE*** - it passed the broken version - and no cycle or suite run ever
; sees this page.  cycle.ps1 -SkipInstall builds the installer without touching
; the tree; running the .exe to the tasks page and cancelling writes nothing.
; 02 Sep 26 - "Check: ApiConfAbsent", PRE_RELEASE_FIXES 89 Defect A, owner's
; ruling of 2 Sep 2026.  THE BOX COULD NOT OPEN A SOCKET ON A TREE THAT ALREADY
; HAD sd.conf, because the [Files] pair that writes it is onlyifdoesntexist on
; both arms - so on the uninstall-then-reinstall path it was offered, ticked,
; and inert.  Hidden now, the way sshserver hides on a machine that already has
; a server.  The subtask goes with it: a child cannot outlive its parent.
;
; ***AND THE FIREWALL CALL IS GATED IN THE SAME EDIT, WHICH IS THE HALF THAT
; MATTERS.***  ApplyApiFirewall follows ApiNetworkWanted, and a hidden task
; reads as NOT selected - so hiding this box alone would have CLOSED port 4243
; on every reinstall, turning "visible but inert" into "invisible but active".
; That is the trap ShouldSkipPage's own comment records, arriving by a second
; route.  The box and its firewall action now stand or fall together.
Name: "apiremote"; Description: "Provide the SD Core API (port 4247)"; \
    GroupDescription: "2)  SD Core API - Availability and Access:"; Flags: unchecked checkablealone; \
    Check: ApiConfAbsent
Name: "apiremote\apinetwork"; Description: "Let other computers reach it"; \
    Flags: unchecked dontinheritcheck
; 26 Sep 26 - PYTHON, FROM THE RELEASE ZIP.  Owner, 26 Sep 2026: the release
; carries python.org's installer in python\ beside this .exe so nobody waits on
; a download, and the box is unchecked.  Read from {src}, never copied into the
; installer.  Offered only when that .exe is there AND no all-users 64-bit
; Python 3.13+ is registered - the helper's floor, and the only scope SD can
; reach (python-detect.ps1).  Installed FOR ALL USERS at ssPostInstall; see
; InstallPython.
; 30 Nov 26 - S.316: THE BOX IS GONE ("on all three follow linux core"; Linux's distribution has Python, so Linux Core asks
; nothing).  Python is installed whenever PythonExeOffered, with no question, on a first install and an upgrade alike.
; 25 Oct 26 - Linux f811e1f (19 Oct 26): OPEN EVERY ACCESS GATE FOR THE INSTALLING USER'S ACCOUNT, OFF UNLESS TICKED.  An SD account starts with
; every access gate closed (S.63, S.64, S.65, S.66), the installing user's too, and that stays the delivered state; the owner (on Linux, 19 Oct,
; warned that opening is a looser default) chose a question whose answer is No unless given.  Ticked, attach-account.ps1 -OpenGates runs
; MODIFY.ACCOUNT with every on-word after the account is made and reads the result back (8 Nov 26: files-admin-on and pins-on too).  The tasks page is
; skipped on an upgrade, where the account exists and nothing here applies, and /TASKS=opengates answers it on a silent run.  The text gives
; the option only; what each gate is and how to close one again is in the installation document.
; 8 Nov 26 - SHOWN AGAIN, AND EVERY GATE (owner on Linux, 1 Nov 2026, bfca310a: "we need to add that back", "Every gate"; here, 8 Nov: all gates open if requested).  The 26 Oct removal and
; the hiding before it are undone.  It had been hidden because the box did not say what an access gate is and sat below the fold: the text now names them and
; the wizard is taller.  /TASKS=opengates still answers it on a silent install.  Left unticked the account starts closed, and an administrator opens a gate later with modify.account.
; 16 Nov 26 - file transfer (xfer-on) joins every gate, Linux db29dcc7; XFER=1 in sd.conf stays off (the docs say so).
Name: "opengates"; Description: "Open every access gate for your SD Core account (ssh, API, shell, editing, files, AI, file transfer)"; \
    GroupDescription: "3)  SD Core account:"; Flags: unchecked
; 10 Nov 26 - RELEASE_1.1 210: WHERE NEW SESSIONS START, the home/prompt question (Linux e0e38810; owner, 3 Nov 2026, "the home/prompt
; question"; found missing here by the owner, 10 Nov).  The home screen is the delivered start and needs nothing (no start.default means
; the home screen); the command prompt runs set-start-default.ps1 (SET.START.DEFAULT TERMINAL).  The tasks page is skipped on an upgrade,
; so an upgrade keeps the start.default the site already has.  /TASKS=startprompt answers it on a silent install.  Options only on the
; screen; what each means is in the installation document.  17 Nov 26 (audit round 3, P-1435, P-2329): an upgrade of a tree from before
; the home screen (W1.1-3 and earlier) keeps the prompt, as Linux's; see SetStartDefault.
; 10 Nov 26 - ONE BOX, NOT A GROUP OF TWO: the two radio choices under a heading of their own (box 6) were three lines, and the last one,
;   Command prompt, fell below the bottom of the list at the wizard's tallest (WizardSizePercent 150 is Inno's most).  Unticked is the home
;   screen, as delivered; it sits in group 5 with the account's other box.
Name: "startprompt"; Description: "Start new sessions at the command prompt, not the home screen"; Flags: unchecked

[Files]
; --- C:\Program Files\SD\ --------------------------------------------------
; Everything here is program.  It is overwritten on upgrade and removed on
; uninstall, which is what should happen to program files.
;
; CORRECTED 25 Aug 2026, in place per the standing rule about wrong comments.
; This said "REPLACED on upgrade", and replaced is not what happens: Inno's
; [Files] copies and overwrites, and never removes a file that is ABSENT from
; the new version - which is the entire reason [InstallDelete] exists.  So a
; script dropped from stage.py sits here until somebody uninstalls SD.  The
; difference is invisible until the first time something is retired, which is
; why it went unnoticed.  stage.py's PF_RETIRED is the list that removes one,
; and assert-current section B4 is what notices a leftover in the first place.
Source: "{#Stage}\ProgramFiles\*"; DestDir: "{app}"; \
    Flags: recursesubdirs createallsubdirs ignoreversion

; --- THE ONE FILE THAT IS NEEDED BEFORE ANY FILE IS INSTALLED --------------
; 25 Aug 26 - ssh-preflight.ps1 decides whether SD may install here AT ALL, so
; InitializeSetup has to run it before the wizard is drawn and long before the
; line above has copied anything.  dontcopy embeds a second copy in the
; installer for ExtractTemporaryFile to unpack into {tmp}; it is NOT installed
; by this entry.
;
; THE {app} COPY ABOVE IS DELIBERATE AS WELL, not a duplicate by accident: it
; is what lets an administrator re-run the check by hand afterwards, the same
; way ssh-firewall.ps1 and allow-ssh-groups.ps1 can be re-run.  stage.py:598
; carries the same note from the other end.
;
; NAMED EXPLICITLY rather than swept up by a wildcard, because a wildcard here
; would silently embed every script in the staged tree in the installer twice
; and nobody would notice the size.
Source: "{#Stage}\ProgramFiles\ssh-preflight.ps1"; Flags: dontcopy

; 30 Aug 26 - AND ssh-firewall.ps1 FOR THE SAME REASON, PRE_RELEASE_FIXES 76.
; InitializeSetup asks it -ScopeFile for the CURRENT firewall scope, because
; that is the default state of the "allow remote access" checkbox and a [Tasks]
; Check is evaluated while the wizard is being built.  Same shape as the line
; above: a second embedded copy for ExtractTemporaryFile, with the {app} copy
; further up still the one an administrator re-runs by hand.
Source: "{#Stage}\ProgramFiles\ssh-firewall.ps1"; Flags: dontcopy

; 25 Oct 26 - RELEASE_1.1 170, S.66.  make-shared.ps1 -Preflight refuses the install, before one file is written, when an account named
; shared already exists that is not SD's own.  Same shape as the two lines above: a second embedded copy for ExtractTemporaryFile, with the
; {app} copy (stage.py ships it) the one that makes the account at ssPostInstall.
Source: "{#Stage}\ProgramFiles\make-shared.ps1"; Flags: dontcopy

; 06 Oct 26 - RELEASE_1.1 121, owner: "ssh.server already answered use bundled MSI".  KEEP A COPY OF THE OpenSSH
; MSI IN THE INSTALL FOLDER when one is beside the installer - whether or not the ssh box is ticked, and on an
; upgrade too - so that the verb "ssh.server install", which can only see {app}, installs from it (seconds, no
; network) instead of downloading from Windows Update.  install-ssh.ps1 looks for {app}\ssh-server\OpenSSH-Win64-*.msi
; by itself.  external: the file is the one found beside the installer at run time (FindBeside), so nothing binary
; is compiled into the installer or enters the repository.  skipifsourcedoesntexist: a release folder without
; ssh-server installs exactly as before.  Costs about 6.5 MB under {app}; uninstall removes it with the rest.
Source: "{code:SshMsiSource}"; DestDir: "{app}\ssh-server"; \
    Flags: external ignoreversion skipifsourcedoesntexist; Check: SshMsiFound

; 19 Nov 26 - RELEASE_1.1 351 (Linux S.262).  THE CLIENT LIBRARIES COME FROM BESIDE THE INSTALLER.  The GPL client is no
; longer built; the clean-room library is in the release package's clients\Windows64 (gplbld\
; stage-clients.ps1 puts it there, for a cycle too).  The DLLs go in usr\bin beside sd.exe, because SDConnectLocal starts
; the sd.exe beside the DLL, and every file (DLLs and import libraries) in usr\clients\client64, where a person
; building a client program finds them.  external + skipifsourcedoesntexist: nothing binary is compiled into the installer,
; and an installer run with no clients folder beside it installs no client library (as Linux's from a clone).  stage.py's
; PF_RETIRED deletes the old copies first, so an upgrade never keeps the GPL ones.
; 21 Nov 26 - RELEASE_1.1 383 (owner: "pull the 32 bit dlls from the release.  We will keep them in case someone wants them,
; but the old programs written for qm will not work out of the box with sd because of the changes we have made").  Only the
; 64-bit pair is installed; the 32-bit qmclilib/qmclient set stays in the private store and is not shipped.  PF_RETIRED still
; deletes any 32-bit copy an earlier version installed, and the emptied usr\clients\client32 with it.
Source: "{src}\clients\Windows64\*.dll"; DestDir: "{app}\usr\bin"; Flags: external ignoreversion skipifsourcedoesntexist
Source: "{src}\clients\Windows64\*.dll"; DestDir: "{app}\usr\clients\client64"; Flags: external ignoreversion skipifsourcedoesntexist
Source: "{src}\clients\Windows64\*.dll.a"; DestDir: "{app}\usr\clients\client64"; Flags: external ignoreversion skipifsourcedoesntexist

; --- C:\ProgramData\SD\ ----------------------------------------------------
; THE DATA TREE IS INSTALLED ONCE AND NEVER TOUCHED AGAIN.
;
; uninsneveruninstall, because this is the user's database.  Uninstalling SD
; must not remove accounts, passwords or data - the repository owner's
; instruction, 14 Aug 2026 - and the boundary between "shipped" and "the
; user's" runs through the middle of this tree: accounts ships with the SDSYS
; record in it and then accumulates every account the user creates.  There is
; no way to remove the shipped half without risking the other, so none of it
; is removed.  The opt-in path in [Code] deletes the whole tree instead, which
; is honest about what it is doing.
;
; The Check picks the branch rather than blocking one.  On a FIRST install
; this entry lays down the whole tree.  On a machine that already has
; C:\ProgramData\SD\sdsys it is skipped, and the generated upgrade.iss
; included below does the work instead - replacing the shipped half in place
; and leaving the user's half alone.
;
; CORRECTED 25 Aug 2026, in place rather than deleted, per the standing rule
; about wrong comments.  This paragraph used to end "UPGRADING AN EXISTING
; DATABASE IS NOT SOLVED - a new release's gpl.bp.out will not reach an
; existing install, and that needs a migration story before there is ever a
; second release."  That was true for eleven days and is the sentence a
; returning reader will remember, so it is kept next to what replaced it.
Source: "{#Stage}\ProgramData\sdsys\*"; DestDir: "{#DataDir}\sdsys"; \
    Flags: recursesubdirs createallsubdirs uninsneveruninstall; Check: DataTreeAbsent

; sd.conf is separate from the tree above because it needs BOTH flags:
; onlyifdoesntexist so a reinstall does not discard settings the user edited,
; and uninsneveruninstall so uninstalling does not delete their configuration.
; Without the second one Inno removes it like any other installed file, because
; unlike the database it genuinely is one.
;
; 25 Aug 26 - TWO SOURCES, ONE DESTINATION, chosen by the mode page.  A
; stand-alone install must open no port at all, and that is decided by sd.conf
; carrying no APIPORT - not by a firewall rule.  gplbld/stage.py derives the
; stand-alone file from SD_CONF by commenting out one line and REFUSES if that
; line is not found, so the pair cannot drift.
;
; THE Check: IS SAFE HERE IN A WAY IT WOULD NOT BE ON A [Tasks] ENTRY.  [Files]
; checks are evaluated during the install step, long after the wizard - the same
; timing DataTreeAbsent above has always relied on.
;
; ONE OF THE TWO ALWAYS FIRES AND NEVER BOTH: ApiWanted is a single Boolean and
; these are its two branches.  onlyifdoesntexist still applies to each, so
; neither overwrites a configuration the user has edited, and an upgrade
; rewrites nothing either way.
;
; 30 Aug 26 - RE-KEYED FROM StandaloneChosen TO THE API BOX.  PRE_RELEASE_FIXES
; 75.  The two files are unchanged and so is the mechanism; what changed is the
; question that picks between them.  sd-standalone.conf is SD_CONF with APIPORT
; commented out, and stage.py:499 records why that is the real switch rather
; than a firewall rule: "open_api_listener() returns -1 for 'no listener' when
; the port is <= 0".  So an unticked API box now means NO LISTENER, which is
; what the owner asked for - "the port should not be left open" - rather than a
; listener with a closed port in front of it.
;
; ***THE FILE NAME IS NOW WRONG AND IS DELIBERATELY NOT RENAMED.***  There is no
; stand-alone mode any more, but sd-standalone.conf is generated by stage.py and
; renaming it would touch the staging script, the upgrade branch and this entry
; for no behavioural gain, in the same change that already moves the meaning.
; stage.py's own comment now says what it is: the no-listener configuration.
Source: "{#Stage}\ProgramData\sd.conf"; DestDir: "{#DataDir}"; \
    Flags: onlyifdoesntexist uninsneveruninstall; Check: ApiWanted
Source: "{#Stage}\ProgramData\sd-standalone.conf"; DestDir: "{#DataDir}"; \
    DestName: "sd.conf"; \
    Flags: onlyifdoesntexist uninsneveruninstall; Check: not ApiWanted

; --- THE UPGRADE BRANCH, GENERATED --------------------------------------------
; 25 Aug 26.  gplbld/stage.py writes <stage>\upgrade.iss from SDSYS_SHIP +
; SDSYS_EMPTY + the terminfo pair, minus SDSYS_PRESERVE, and it carries its own
; [InstallDelete] and [Files] sections gated on Check: DataTreeUpgrade.  Read
; that file's header for the rule; read stage.py's SDSYS_PRESERVE for what an
; upgrade must never touch and why.
;
; IT IS INCLUDED RATHER THAN WRITTEN HERE BECAUSE A COPY WOULD GO STALE
; SILENTLY, and the thing it would go stale about is which directories an
; upgrade DELETES from a live database.  Same reasoning as the MSYS2 DLL
; closure being computed instead of listed.
;
; A MISSING FILE IS A BUILD FAILURE, DELIBERATELY.  #include stops ISCC if the
; file is not there, and a tree staged without --bootstrap gets an upgrade.iss
; whose only content is #error.  Both are loud.  The quiet failure this avoids
; is an installer that builds cleanly and then cannot upgrade anything.
;
; THIS LINE MUST STAY LAST IN [Files], AND IT MUST NOT MOVE BELOW [Code].  The
; include opens [InstallDelete], so any Source: entry put after it lands in the
; wrong section - and inside [Code] the generated file's own ";" header
; comments stop being comments and are compiled as Pascal, which answers
; "'BEGIN' expected" on line 1 of a file that has no Pascal in it at all.
; Both measured 25 Aug 2026 against the real ISCC, the second one by doing it.
;
; PASS AN ABSOLUTE /DStage.  cycle.ps1 does - it is %USERPROFILE%\SDCoreProject\Project_Staging\stagetest by
; default - and it is the only supported way to build.  ISPP resolves a
; RELATIVE #include against the directory holding THIS file, gplbld\, while
; ISCC resolves a relative Source: against SourceDir; the two are not the same
; directory, so a relative /DStage would send them to different places.  It
; fails loudly either way, naming the file it could not open.
#include AddBackslash(Stage) + "upgrade.iss"

[Dirs]
; Created empty and left alone.  shm is where etc\fstab maps /dev/shm, so every
; SD user needs to be able to write in it; the ACLs below grant that.
Name: "{#DataDir}\user_accounts"; Flags: uninsneveruninstall
Name: "{#DataDir}\group_accounts"; Flags: uninsneveruninstall
Name: "{#DataDir}\shm"; Flags: uninsneveruninstall

; 02 Sep 26 - PRE_RELEASE_FIXES 120.  THE THREE SDSYS DIRECTORIES THAT SHIP
; EMPTY, AND WHY BEING EMPTY IS THE WHOLE DEFECT.
;
; stage.py creates sdsys\bp, sdsys\bp.out and sdsys\batch.jobs EMPTY and puts
; all three on the PRESERVED list (12 Nov 26: bp then gets four named Python
; samples, RELEASE_1.1 256; the [Dirs] entry below is still what keeps it) - "the directory still has to exist", because
; SDSYS's VOC record bp (seeded from voc_template at build time) is an
; F-pointer at it and secure-sysdirs.ps1 hardens it.
;
; ***uninsneveruninstall ON THE [Files] TREE PROTECTS FILES, NOT AN EMPTY
; DIRECTORY.***  On a normal site nobody has written a BASIC program or
; scheduled a batch job, so these three hold nothing at uninstall time and the
; uninstaller takes the directories - while sdsys\accounts, which has content,
; survives.  That asymmetry is exactly what was measured on guest Test 1: the
; store gone and batch.jobs.dic still present and correctly locked.
;
; ***AND THE REINSTALL COULD NOT PUT THEM BACK***, which is what made it a
; blocker rather than a blemish: the data tree is present so DataTreeAbsent is
; false, the whole-tree [Files] entry does not fire, and upgrade.iss replaces
; only SHIPPED files - these are preserved either way.  So the site stayed
; unhardened for ever and was told so on every later install, while the remedy
; the closing box printed named the very paths that did not exist and exited 2
; as well.
;
; A [Dirs] entry fixes both halves at once and is why this is three lines
; rather than new code: it carries NO Check:, so it runs on every install and
; HEALS a tree that already lost them, and uninsneveruninstall stops the
; uninstaller taking them again.
;
; bp.out IS HERE THOUGH 120 DID NOT NAME IT, AND THAT IS DELIBERATE.  It is the
; same class - created empty, preserved, same disappearance - but NOTHING
; HARDENS IT, so its loss is reported by nobody.  A silent sibling of a defect
; that at least announced itself is the more dangerous of the two, not the
; less, and leaving it would be fixing the instance instead of the class.
Name: "{#DataDir}\sdsys\bp"; Flags: uninsneveruninstall
Name: "{#DataDir}\sdsys\bp.out"; Flags: uninsneveruninstall
Name: "{#DataDir}\sdsys\batch.jobs"; Flags: uninsneveruninstall

; 02 Sep 26 - PRE_RELEASE_FIXES 132.  THE OTHER THREE, FOUND BY MEASURING THE
; FIX ABOVE RATHER THAN BY ANOTHER SITE LOSING THEM.
;
; The witness run for 120 swept every SDSYS_PRESERVE directory instead of only
; the three it had just fixed, and found cat, prt and $hold gone by the same
; mechanism on the same install.  ONLY cat SAID SO: secure-sysdirs.ps1 hardens
; it, so its absence reached the closing box as "An SD Core system directory
; was NOT locked (code 2)"; nothing hardens prt or $hold, so those two vanished
; in silence.  That is the bp.out argument above, and it now has evidence
; instead of foresight.
;
; ***WHAT MAKES THIS WORSE THAN THREE MISSING DIRECTORIES IS THAT THE INSTALLER
; PROMISES THEM BY NAME.***  The upgrade notice at the MsgBox below tells the
; reader "YOUR DATA IS UNTOUCHED: ... anything you catalogued, the print queue,
; held output ..." - cat, prt and $hold, three of its six named promises - and
; that sentence is generated from stage.py's SDSYS_PRESERVE while the
; protection was enumerated here by hand.  The promise tracked a ten-entry list
; and the machine tracked a three-entry one.
;
; ***dumps IS NOT HERE, AND THAT IS A DECISION RATHER THAN AN OVERSIGHT.***  It
; is in the same class and does NOT disappear, because secure-dumps.ps1 creates
; it when absent and its [Run] entry carries no Check: - so it is repaired on
; every install by a second mechanism.  test-dirscoverage-units.ps1 knows that,
; declares it as the one exemption, and FAILS if the reason stops being true.
; Two mechanisms doing one job is what let this drift twice; the guard is what
; stops a third time.
Name: "{#DataDir}\sdsys\cat"; Flags: uninsneveruninstall
Name: "{#DataDir}\sdsys\prt"; Flags: uninsneveruninstall
Name: "{#DataDir}\sdsys\$hold"; Flags: uninsneveruninstall

; 02 Sep 26 - AND THE LAST FOUR, ON THE OWNER'S RULING THE SAME DAY: "as long
; as the directories are not needed and reinstalled when the install after
; removal happens".
;
; These four are in SDSYS_EMPTY and SDSYS_PRESERVE like the six above, and they
; survive a reinstall today - but only because the install happens to write
; records into them: $cred gets a credential from the adopt step, os.users gets
; the installing user, and WRITE_INSTALL_DICTS fills the two dictionaries.
; Measured on the 2 Sep 16:13 install: 1, 1, 5 and 3 entries.
;
; ***THAT IS NOT WHAT THE RULING ASKS FOR, WHICH IS WHY THEY ARE HERE RATHER
; THAN EXEMPT.***  Having content means the uninstaller does not TAKE the
; directory; it does not mean anything REINSTALLS it.  A site whose $cred or
; os.users happened to be empty at uninstall time would lose it exactly as cat,
; prt and $hold were lost, and no later install would put it back - the whole
; shape of 120.  A [Dirs] entry is the only one of the two mechanisms that
; heals, and it costs one line.
;
; NOTHING NEEDS THEM ABSENT.  A [Dirs] entry only ever creates, and both
; secure-cred.ps1 and secure-osusers.ps1 exit 2 when their path is missing - so
; guaranteeing existence can only move those from a failure to a success.
;
; AND THE UNINSTALL'S "remove the database" IS UNAFFECTED, checked rather than
; assumed: that path never consults the uninstall log, so uninsneveruninstall
; cannot keep anything the user asked to destroy.
;
; 16 Sep 26 - RELEASE_1.1 38 SPLIT THAT PATH IN TWO AND THE SENTENCE ABOVE HAD
; TO CHANGE WITH IT.  It used to read "that path is DelTree(DataPath, True,
; True, True), which deletes the tree outright"; there are now two, because the
; configuration file is a separate question.  "Delete both" is still that same
; DelTree; "delete the database, keep sd.conf" is DelTreeExceptOne, which walks
; the top level and deletes everything except that one name.  NEITHER reads the
; uninstall log, so the conclusion is unchanged - but a comment naming one call
; as THE path is how the next reader concludes the other one cannot exist.
; 28 Oct 26 - RELEASE_1.1 175: no os.users and os.users.dic here any more (retired, owner 23 Oct).  A first install does not make them; an upgraded machine keeps its old
; ones, unread, until upgrade_gates has copied them into the register.
Name: "{#DataDir}\sdsys\$cred"; Flags: uninsneveruninstall
Name: "{#DataDir}\sdsys\batch.jobs.dic"; Flags: uninsneveruninstall

; 7 Nov 26 - RELEASE_1.1 197 (from Linux 29c4a48f, S.87): the copies of the VOC
; records an update removed, which RESTORE.VOC puts back.  Created empty and
; PRESERVED like the ten above, and here for 120's reason: an upgrade from a
; release that had no such directory would otherwise never get one (upgrade.iss
; touches only shipped names), and SecureSysdirs would then report it missing.
; voc_removed itself SHIPS, so the upgrade replaces it and it needs no entry.
Name: "{#DataDir}\sdsys\voc_removed.saved"; Flags: uninsneveruninstall

[Icons]
; 12 Nov 26 - SOLO 63 (owner: "change both shortcuts to use conhost"): the shortcut runs SD inside conhost.exe, the classic
; console, named outright.  Started plainly, a console program on Windows 11 is handed to Windows Terminal when that is the
; default terminal, and in that window a full-screen page took about a second; in conhost.exe, measured the same day, 0.09 s.
; {sys} is System32: this installer runs in 64-bit mode, and conhost.exe has no SysWOW64 copy.  The icon stays SD's own.
Name: "{group}\SD"; Filename: "{sys}\conhost.exe"; Parameters: """{app}\usr\bin\sd.exe"""; WorkingDir: "{#DataDir}"; IconFilename: "{app}\usr\bin\sd.exe"

; 22 Aug 26 - THE CHECK NEEDS TO BE FINDABLE, AND THAT IS NOT A CONVENIENCE.
; check-install.ps1 is offered as a tickbox at the end of the install, but the
; run it does there is ALWAYS the incomplete one: the installing user's token
; cannot carry sdusers until they sign out and back in, so every database check
; reports "not yet" by design.  The run that actually checks the database is
; the one AFTERWARDS - so without this shortcut the check could never be
; completed by anybody who did not write the command down.
;
; NOT ELEVATED, DELIBERATELY.  The question is whether this user's ORDINARY
; sign-in can reach SD; an administrator token reads the data tree through the
; Administrators ACE and would pass regardless.  The script detects elevation
; and says what the answer is worth, but that is the backstop, not the intent.
Name: "{group}\Check the SD Core installation"; \
    Filename: "{sys}\WindowsPowerShell\v1.0\powershell.exe"; \
    Parameters: "-NoProfile -ExecutionPolicy Bypass -File ""{app}\check-install.ps1"""; \
    WorkingDir: "{app}"; \
    Comment: "Check that SD Core is installed and working. It only looks; it changes nothing."

[Run]
; ORDER MATTERS.  The group has to exist before icacls can grant to it, and the
; ACLs have to be right before anyone is invited in.

; sdusers is the group SD's own account provisioning uses - CREATE.ACCOUNT adds
; each new Windows user to it (PROJECT_STATUS.md 5.6).  Creating it here means
; a fresh machine can create accounts without a manual step.  Failure is not
; fatal: it already existing is the common case on a reinstall.
;
; NOTE IT IS NOT THE ADMINISTRATOR GROUP, and never was.  This grants access to
; the FILES; who administers SD is Windows Administrators (5.6.1).  The two are
; separate questions and it is worth not confusing them: an administrator who
; has not elevated does not carry Administrators in their token either, so they
; need sdusers to reach the data tree just as an ordinary user does.
Filename: "{sys}\net.exe"; Parameters: "localgroup sdusers /add /comment:""SD users"""; \
    Flags: runhidden skipifdoesntexist; StatusMsg: "Creating the sdusers group..."

; AND PUT THE INSTALLING USER IN IT.  Without this, the icacls below locks the
; person who just installed SD out of their own database: the ACL grants
; SYSTEM, Administrators and sdusers, and an ordinary session carries a
; UAC-filtered token whose Administrators membership is "deny only" - so it
; matches none of the three.  SD would install perfectly and then fail to open
; anything, which is about the worst first impression available.
;
; This does NOT take effect in the session that runs the installer.  Windows
; fixes group membership in the access token at logon, so it stays invisible
; until the user signs out and back in.  That is the trap in
; PROJECT_STATUS.md 6, and it is why the wizard says so at the end.
Filename: "{sys}\net.exe"; Parameters: "localgroup sdusers ""{username}"" /add"; \
    Flags: runhidden skipifdoesntexist; StatusMsg: "Adding {username} to sdusers..."

; sdsshonly is the group that confines an account to ssh (PROJECT_STATUS.md
; 5.6.2).  CREATE.ACCOUNT puts every NON-administrator account it creates into
; it; the deny rights below are what the membership actually means.
;
; IT IS DELIBERATELY NOT sdusers.  That grants access to the data files and
; administrators are in it too, so denying console logon there would lock the
; machine's administrators out of their own console.
Filename: "{sys}\net.exe"; Parameters: "localgroup sdsshonly /add /comment:""SD accounts restricted to ssh"""; \
    Flags: runhidden skipifdoesntexist; StatusMsg: "Creating the sdsshonly group..."

; 17 Nov 26 - from Linux 1557e270 (S.62 LC3; the owner's decision of 17 Nov 2026:
; key sign-in over ssh is off as delivered for the accounts SD makes, and the
; administrator turns it on per account with modify.account <name> ssh-key-on).
; sdsshnokey is the group whose members sshd offers no key sign-in
; (allow-ssh-groups.ps1's key arm).  It is made EMPTY here, and THIS INSTALLER
; PUTS NOBODY IN IT, on a fresh install or an upgrade: CREATE.ACCOUNT puts in each
; Windows user it makes from now on, and nothing else does.  So an upgrade changes
; no existing account's key sign-in, and a second upgrade does not either: "net
; localgroup /add" fails on a group that exists and leaves its members alone.  The
; installing user is attached, not made by SD, and is never in it.  A DENY group:
; one that is missing matches nobody, which is why the uninstaller removes it only
; with the accounts (OfferAccountRemoval), never with the route groups.
Filename: "{sys}\net.exe"; Parameters: "localgroup sdsshnokey /add /comment:""SD accounts offered no ssh key sign-in"""; \
    Flags: runhidden skipifdoesntexist; StatusMsg: "Creating the sdsshnokey group..."

; AND THIS IS WHAT MAKES THAT GROUP MEAN ANYTHING.  Applied ONCE, here, rather
; than per account: Windows has no cmdlet for user rights assignment, so doing
; it per account would need an LsaAddAccountRights P/Invoke or a secedit
; rewrite on every account creation.
;
; TWO RIGHTS, AND DELIBERATELY NOT A THIRD.  SeDenyInteractiveLogonRight blocks
; the console and SeDenyRemoteInteractiveLogonRight blocks Remote Desktop.
; SeDenyNetworkLogonRight IS NOT SET AND MUST NOT BE: Win32-OpenSSH
; authenticates with a network logon - cleartext network for passwords, S4U for
; keys - so denying it would remove the one route this is meant to preserve.
;
; LsaAddAccountRights rather than secedit, because secedit is a read-modify-
; write of the ENTIRE USER_RIGHTS area: it would rewrite unrelated machine
; policy and race anything else editing it.  This adds one right to one SID.
; Both calls are idempotent - adding a right an account already holds succeeds.
;
; Failure is not fatal, on the same reasoning as the ssh install: a machine
; where this cannot be applied should still get a working SD, with the
; restriction absent rather than the install broken.
;
; CORRECTED 16 Aug 2026, AND IT IS STILL A LOOSE END.  This comment used to
; claim the step "is checked at the end by CurStepChanged so it cannot fail
; silently, which is the mistake the OpenSSH step made".  IT IS NOT CHECKED -
; CurStepChanged never read it, and the mistake it names as somebody else's was
; being made here too.  Corrected in place rather than deleted, per the standing
; rule about wrong comments.
;
; NOT FIXED IN THE SAME PASS, deliberately, because it is not the ssh work and
; the fix is not a comment: unlike the OpenSSH step there is no machine state
; Inno can read to tell whether the rights were applied - user rights
; assignment needs LsaEnumerateAccountRights, so judging it means shelling out
; to a script the way ApplyAllowGroups does.  Recorded in PROJECT_STATUS.md 7
; step 3 rather than left here.
;
; What it costs while it stays unchecked: an account confined to sdsshonly on a
; machine where the deny rights never landed is NOT confined at all, and the
; install says nothing.  That is a quiet weakening, not a broken install, which
; is why it can wait - but it is exactly the shape of the six defects of
; 16 Aug 2026, each of which sat at a seam between two halves that were correct
; alone.
; CLOSED 17 Aug 2026: THE STEP MOVED TO THE CODE SECTION, as ApplyDenyLogon,
; called at ssPostInstall.  The loose end the comment above records was that a
; Run entry discards the exit code, so the one thing this step could not do was
; report having failed - and a group that is not actually denied the console is
; a quiet weakening nobody would notice.  The reasoning is on that function.

; THIS IS THE STEP THAT MAKES THE DATA PRIVATE.  Nothing SD does at runtime
; substitutes for it.  C:\ProgramData grants BUILTIN\Users:(I)(OI)(CI)(RX) by
; inheritance, so without this the whole database is world readable and
; snooping needs no privilege at all.
;
; /inheritance:r FIRST and in the same command - /grant alone leaves the
; inherited Users:(RX) in place and the tree stays readable.
;
; SIDs, not names: *S-1-5-18 is SYSTEM and *S-1-5-32-544 is
; BUILTIN\Administrators, and both are renamed on a localised Windows.
; sdusers is our own name, so it is safe to write out.
;
; Everything created underneath inherits this afterwards, including files SD
; writes through the MSYS2 runtime - NTFS applies inheritance in the kernel, so
; it works even though the mount is noacl and chmod is a no-op.  That is what
; makes one icacls enough.  See PROJECT_STATUS.md 5.7.
Filename: "{sys}\icacls.exe"; \
    Parameters: """{#DataDir}"" /inheritance:r /grant ""*S-1-5-18:(OI)(CI)F"" /grant ""*S-1-5-32-544:(OI)(CI)F"" /grant ""sdusers:(OI)(CI)M"""; \
    Flags: runhidden; StatusMsg: "Securing the data directory..."

; AND THEN TAKE MOST OF THAT BACK ON ONE FILE.  The grant above is what every
; SD user needs to use the database; inherited onto the audit trail it would
; also let them read, rewrite and delete the record of what they did.  This
; step breaks inheritance on that one file and leaves sdusers with AppendData
; and nothing else - measured 16 Aug 2026: appending works, reading,
; truncating, overwriting, renaming and deleting are all refused.
;
; IT MUST COME AFTER THE icacls ABOVE.  Run it before and inheritance puts the
; directory's Modify straight back on the file.
;
; A SHIPPED SCRIPT RATHER THAN AN INLINE COMMAND, for the reason the OpenSSH
; entry below gives at length: an inline parameter is where a brace bug hid for
; its whole life, and a file can be parse-checked on its own.
;
; No exit code check here, deliberately.  secure-audit.ps1 never truncates an
; existing trail and SD falls back to creating the file itself if this step did
; not run - the trail is then inherited-Modify rather than append-only, which
; is the pre-16-Aug behaviour and not a broken install.  PROJECT_STATUS.md 7
; step 4 names this as the thing to check if a trail turns out to be editable.
Filename: "{sys}\WindowsPowerShell\v1.0\powershell.exe"; \
    Parameters: "-NoProfile -NonInteractive -ExecutionPolicy Bypass -File ""{app}\secure-audit.ps1"" -Path ""{#DataDir}\sdsys\audit"""; \
    Flags: runhidden; StatusMsg: "Making the audit trail append-only..."

; 02 Sep 26 - PRE_RELEASE_FIXES.md 28.  AFTER the tree ACL for the same reason
; as secure-audit.ps1 above: inheritance would otherwise put sdusers Modify back
; on the directory, which is the whole defect - a process dump carries the
; variable state of the session that wrote it, and sdsys is readable by every
; SD user.  stage.py's SD_CONF points DUMPDIR here; without that, pdump.c:98
; falls back to sysdir and this directory is never used.
;
; No exit code check, on secure-audit.ps1's precedent: if this step does not
; run, dumps land in a directory that is inherited-Modify rather than
; write-only, which is the pre-28 behaviour and not a broken install.
Filename: "{sys}\WindowsPowerShell\v1.0\powershell.exe"; \
    Parameters: "-NoProfile -NonInteractive -ExecutionPolicy Bypass -File ""{app}\secure-dumps.ps1"" -Path ""{#DataDir}\sdsys\dumps"""; \
    Flags: runhidden; StatusMsg: "Securing the process-dump directory..."

; 25 Oct 26 - RELEASE_1.1 171 (Linux S.65 slice 2b).  The folder for the SDNet server logins each person keeps (set.netlogin):
; an SD user may add a folder to it and owns what they add, and nothing inside it is given to sdusers.  AFTER the tree ACL
; above, for the reason secure-audit.ps1 gives.  No exit code check: without this folder set.netlogin stops and says so, and
; SD_FILE_PRIVATE refuses a folder whose ACL is not what it should be, so a failure here fails closed.
Filename: "{sys}\WindowsPowerShell\v1.0\powershell.exe"; \
    Parameters: "-NoProfile -NonInteractive -ExecutionPolicy Bypass -File ""{app}\secure-sdnet.ps1"" -Path ""{#DataDir}\sd-net"""; \
    Flags: runhidden; StatusMsg: "Preparing the server login folder..."

; THE CREDENTIAL STORE IS NOT LOCKED HERE.  It is locked from the Code section,
; by SecureCredStore, called at ssPostInstall.  MOVED OUT OF THIS SECTION
; 17 Aug 2026 because a Run entry discards the exit code, and this is the one
; step whose silent failure is a privilege escalation rather than a degraded
; install.  The reasoning, and what the entry here got wrong for its whole
; life, are on that function.

; THE ELEVATION HELPER'S LOG, and it must exist before the helper ever runs.
; sd-elevate.ps1 logs only if this file is already there, precisely so that a
; missing one means "no logging" rather than "a log created with the data
; tree's Modify for every SD user" - see the note at the top of that script.
;
; SAME ORDERING RULE AS THE AUDIT TRAIL ABOVE: after the icacls, never before.
;
; NOT IN sdsys, and not in the user's AppData either.  sdsys is the database;
; the operational logs an administrator goes looking for - sdsvc.log,
; adopt-account.log - live here.  AppData was considered and rejected on
; 16 Aug 2026: the user owns their own profile, so the person the log is about
; could reset its ACL and rewrite it.  secure-log.ps1's header has the full
; reasoning.
;
; No exit code check, as above.  If this step does not run, sd-elevate.ps1
; finds no file and logs nothing, which is exactly the pre-16-Aug behaviour.
Filename: "{sys}\WindowsPowerShell\v1.0\powershell.exe"; \
    Parameters: "-NoProfile -NonInteractive -ExecutionPolicy Bypass -File ""{app}\secure-log.ps1"" -Path ""{#DataDir}\sd-elevate.log"""; \
    Flags: runhidden; StatusMsg: "Securing the elevation log..."

; WHERE !ps_script PUTS A SCRIPT THAT MAY CARRY A PASSWORD.  It used to write
; them into the account directory, which the grant above leaves writable by
; every SD user - so one user could read another's new Windows password, and,
; worse, rewrite a pending script before the elevated helper ran it.  This
; creates SDSYS\pstmp with a per-creator ACL; secure-psdir.ps1 has the detail.
;
; ORDER: after the icacls, as above, and before anything that can call
; !ps_script.  The step this used to name - adopt-account.ps1, which ran at
; ssPostInstall and was the install's own first caller - is deleted with the
; tier teardown, RELEASE_1.1 64.  The position is kept because secure-psdir.ps1
; fails closed and has to be in place before any caller exists.
;
; NOT A [Dirs] ENTRY, deliberately.  Creating anything under {#DataDir}\sdsys
; before [Files] runs risks the installer's own "a database is already here"
; test seeing a directory it did not put there - PROJECT_STATUS.md section 6.
; The script creates it, which keeps that test looking at an untouched tree.
;
; !ps_script FAILS CLOSED if this directory is absent, so a failure here stops
; account creation rather than quietly writing privileged scripts somewhere
; every SD user can edit them.  That is the intended trade.
Filename: "{sys}\WindowsPowerShell\v1.0\powershell.exe"; \
    Parameters: "-NoProfile -NonInteractive -ExecutionPolicy Bypass -File ""{app}\secure-psdir.ps1"" -Path ""{#DataDir}\sdsys\pstmp"""; \
    Flags: runhidden; StatusMsg: "Securing the script directory..."

; WHERE DELETE_USER RECORDS A PROFILE IT COULD NOT REMOVE.  28 Aug 26,
; PRE_RELEASE_FIXES.md 36.  A Windows profile cannot be deleted while its
; registry hive is still mounted, so gpl.bp/delete_user keeps both halves of
; the profile and writes a record here; sdsvc.exe runs reclaim-profiles.ps1 at
; every service start - which is every boot, as LocalSystem - and that is when
; the pair finally goes.
;
; SAME REASON AS THE ENTRY ABOVE, AND IT IS THE SERIOUS HALF AGAIN.  The
; icacls that secures the data tree grants sdusers:(OI)(CI)M to everything
; underneath.  Left to inherit, this store would be A LIST OF DIRECTORIES
; EVERY SD USER CAN EDIT AND LocalSystem LATER DELETES.  secure-reclaim.ps1
; breaks inheritance and grants SYSTEM and Administrators only.
;
; ORDER: after the icacls, as above, or inheritance puts the Modify back.
;
; WHY IT IS DONE HERE AND NOT LEFT TO DELETE_USER, which creates the directory
; with the same ACL if it is missing: the parent is writable by every SD user,
; so one of them could create this directory FIRST and own it, and
; DELETE_USER's "create it if absent" would then find it already there and
; leave their ACL alone.  Creating it during the install closes that window.
; The sweep re-asserts the ACL at every boot as the third line of defence, and
; refuses any record file not owned by SYSTEM or Administrators.
;
; A FAILURE HERE IS NOT FATAL and the exit code is not checked: no store means
; DELETE_USER reports status 8 - "left behind and nothing is coming back for
; it" - which is a warning with instructions, not a broken install.
Filename: "{sys}\WindowsPowerShell\v1.0\powershell.exe"; \
    Parameters: "-NoProfile -NonInteractive -ExecutionPolicy Bypass -File ""{app}\secure-reclaim.ps1"" -Path ""{#DataDir}\profile-reclaim"""; \
    Flags: runhidden; StatusMsg: "Securing the profile reclaim store..."

; WHERE THE API's TLS RELAY KEEPS ITS SERVER KEY.  RELEASE_1.1 41 (Linux
; S.19), the Windows shape of Linux's /etc/sd-tls.  gplsrc/sd_tlssrv.c writes
; api.pem here on the first API connection - an Ed25519 private key and its
; self-signed certificate.
;
; SAME REASON AND SAME SHAPE AS secure-reclaim ABOVE.  The icacls that secures
; the data tree grants sdusers:(OI)(CI)M to everything underneath.  Left to
; inherit, the server's PRIVATE KEY would be readable by every SD user, and an
; SD user could create this directory first and own the whole key store.
; secure-tls.ps1 breaks inheritance and grants SYSTEM and Administrators only;
; the relay (win32tls.c) refuses the directory - and api.pem - in any other
; state, so a skipped step means no API connection rather than a readable key.
;
; ORDER: after the icacls, as above, or inheritance puts the Modify back.  It
; is directly under {#DataDir}, not under sdsys, so it does not disturb the
; installer's "a database is already here" test (that looks at {#DataDir}\sdsys).
;
; NOT A [Dirs] ENTRY, deliberately: the relay must never create it (its parent
; is sdusers-writable), so the install is the one moment it can be made with
; the right ACL and no window for an SD user to make it first.
;
; A FAILURE HERE IS NOT FATAL to the install - a machine that never turns on
; the API port needs no key - but it does stop the API working until repaired,
; so unlike secure-reclaim the exit code is worth surfacing in the log.  The
; step is still non-blocking; the relay's own refusal is the real gate.
Filename: "{sys}\WindowsPowerShell\v1.0\powershell.exe"; \
    Parameters: "-NoProfile -NonInteractive -ExecutionPolicy Bypass -File ""{app}\secure-tls.ps1"" -Path ""{#DataDir}\sd-tls"""; \
    Flags: runhidden; StatusMsg: "Securing the API key directory..."

; OPT-IN AND DEFAULT OFF SINCE 1 Sep 2026 - see the note in [Tasks].  The Check
; is SshServerWanted (the ticked box, which only appears when this machine has
; none), so a server is installed only when the user asks for one and one that
; already exists is never touched.
;
; A FAILURE HERE - OR THE BOX SIMPLY LEFT UNTICKED, WHICH IS NOW THE DEFAULT -
; MUST NOT FAIL THE SD INSTALL.  Installing is a Features on Demand download, and
; policy, a WSUS with no FoD source, a metered connection or an offline machine
; can each block it (5.9); and by default the user has not asked for it at all.
; Either way the machine lands in an SD with no ssh server, in which NO ACCOUNT
; BUT THE INSTALLING USER'S CAN SIGN IN ANYWHERE.  That is now the DEFAULT rather
; than an edge case, and it is not silent: SshReport says so at the end.
;
; MOVED OUT OF THIS FILE ON PURPOSE - see install-ssh.ps1.  It used to be an
; inline -Command, and it carried a brace bug for its entire life: Inno escapes
; a literal "{" as "{{" but needs no escape for "}", so "}}" reached PowerShell
; as two closing braces and the whole script was a syntax error before it ran.
; Ticking the box installed nothing and, because this entry deliberately checks
; no exit code, said nothing either.  A shipped file can be read and
; parse-checked on its own; an inline parameter cannot.
;
; IT STAYS A [Run] ENTRY RATHER THAN MOVING TO [Code] WITH THE OTHERS, and the
; reason is the StatusMsg.  This step hands off to TiWorker and can work for
; minutes with nothing on screen; it was reported as a hang during testing on
; 14 Aug 2026, when it was optional and rare.  It is now on every install of a
; machine without ssh, so the one line saying what it is doing matters more than
; the exit code does - and the exit code is not what is judged anyway.
;
; CORRECTED 16 Aug 2026.  This comment used to end "Exit 2 means installed,
; restart required, which CurStepChanged reports."  IT DID NOT.  Nothing read
; this entry's exit code at all - a [Run] entry discards it - and CurStepChanged
; handled only ApplyAllowGroups and AdoptAccount.  The claim is left visible
; rather than deleted because it is the second comment in this file found
; asserting a check that was never written.  What replaces it is better than the
; exit code would have been: SshReport reads the MACHINE STATE afterwards, which
; also answers correctly when the capability was already installed.
; 06 Oct 26 - TWO ENTRIES, ONE PER CASE, so each carries its own progress line: the MSI beside the
; installer (offline, fast) and the Windows download (up to 30 minutes, said plainly).  Same script,
; same gate; only -Msi and the message differ.
Filename: "{sys}\WindowsPowerShell\v1.0\powershell.exe"; \
    Parameters: "-NoProfile -NonInteractive -ExecutionPolicy Bypass -File ""{app}\install-ssh.ps1""{code:SshMsiArg}"; \
    Flags: runhidden skipifdoesntexist; Check: SshServerWanted and (not TrueUpgrade) and SshMsiFound; \
    StatusMsg: "Installing OpenSSH Server..."
Filename: "{sys}\WindowsPowerShell\v1.0\powershell.exe"; \
    Parameters: "-NoProfile -NonInteractive -ExecutionPolicy Bypass -File ""{app}\install-ssh.ps1"""; \
    Flags: runhidden skipifdoesntexist; Check: SshServerWanted and (not TrueUpgrade) and (not SshMsiFound); \
    StatusMsg: "Downloading and installing OpenSSH Server. This can take up to 30 minutes..."
; 30 Aug 26 - THE GATE IS THE BOX NOW, NOT THE MACHINE.  PRE_RELEASE_FIXES 67.
; It used to read "SshServerAbsent and not StandaloneChosen", which is the whole
; of the defect that entry recorded: the reader could leave every ssh box blank
; and still get the capability installed, sshd started and sshd_config rewritten,
; because this line never tested a box at all.  SshServerWanted IS the box, and
; it can only be true when the server was absent - that is its own Check.

; THE FULL-SCREEN EDITORS, 26 Aug 2026, and this is not a task either.  There
; are two verbs and two editors: EDIT runs Microsoft Edit and MICRO runs micro.
; CORRECTED 19 Nov 2026 (four-version audit, OUTSTANDING item 3): this said micro
; "is always a winget install".  Since PRE_RELEASE_FIXES 66 BOTH ship in usr\bin
; beside sd.exe (stage.py BUNDLED_EDITORS, pinned by SHA-256: Edit 1.2.1, micro
; 2.0.15), and install-editors.ps1 takes that bundled copy first; winget is only
; its fallback when a bundled copy is missing.
; Offering them as a checkbox would mean a programmer account with a verb that
; does nothing on a machine where somebody unticked a box months earlier.
;
; IT RUNS ON A STAND-ALONE INSTALLATION TOO, unlike the ssh line above.  A
; stand-alone install is the one person at one computer writing code, which is
; exactly who wants an editor.
;
; ITS EXIT CODE IS NOT READ, AND THAT IS DELIBERATE RATHER THAN THE OVERSIGHT
; THE SSH ENTRY ABOVE RECORDS.  There is no state to check afterwards that the
; script has not already checked, and no outcome that should stop an install:
; exit 2 means SD is complete and one editor verb is not.  What replaces the
; exit code is the script's own log, C:\ProgramData\SD\install-editors.log,
; written because a runhidden step that prints has said nothing.
Filename: "{sys}\WindowsPowerShell\v1.0\powershell.exe"; \
    Parameters: "-NoProfile -NonInteractive -ExecutionPolicy Bypass -File ""{app}\install-editors.ps1"""; \
    Flags: runhidden skipifdoesntexist; \
    StatusMsg: "Checking for the full-screen editors..."

; THE SERVICE, AND IT IS NOT A TASK - owner's decision, 15 Aug 2026.  SD must
; be running when the installer finishes and after every Windows startup, so
; this is not offered, it is done.  Until now there was no service at all and
; "sd -start" had to be typed after every restart.
;
; BEFORE the account step in [Code], which is why it is here rather than at
; ssPostInstall.  That step used to be adopt-account.ps1, which started SD
; itself if it had to; it is install-sdsys.ps1 now, which never talks to SD at
; all - it creates a Windows account.  The ordering is kept because the service
; should be running before the wizard reports anything about SD.
;
; No Tasks: condition and no Check:.  A shipped .ps1 rather than inline sc.exe
; for the reason above the ssh entry - sc.exe binPath quoting inside an Inno
; parameter is exactly the sort of thing that silently produces a broken
; service, and a shipped file can be read and parse-checked on its own.
Filename: "{sys}\WindowsPowerShell\v1.0\powershell.exe"; \
    Parameters: "-NoProfile -NonInteractive -ExecutionPolicy Bypass -File ""{app}\install-service.ps1"" -Install -AppDir ""{app}"""; \
    Flags: runhidden skipifdoesntexist; \
    BeforeInstall: ApiRuleBeforeService; \
    StatusMsg: "Creating and starting the SD service..."

; THE POST-INSTALL CHECK IS NOT A [Run] ENTRY AT ALL ANY MORE - 22 Aug 2026.
; It was a "postinstall" tickbox here, and the owner met two faults with that on
; a real install:
;
;   * TWO YES/NO QUESTIONS for one action - the tickbox on the Finished page and
;     then the script asking again.  The script's question is the one that gets
;     read, so the tickbox was the one to go.
;   * It ran while the wizard was still on screen, so the install window sat
;     open behind it.
;
; Both are now answered by finish-install.ps1, launched from DeinitializeSetup
; once the wizard has gone - see RunFinishingStep and DeinitializeSetup in
; the Code section.  It does two things IN ORDER in one window: it ASKS FOR THE
; SDSYS PASSWORD when the install has just made that account, and then it runs
; the check.  The old password step went with the adopted account (RELEASE_1.1
; 64); what replaced it is a WINDOWS password, asked for where the person can see
; it.  Setup waits on neither.

; THERE IS DELIBERATELY NO "SET THE SDSYS PASSWORD" STEP.
;
; Removed 14 Aug 2026 with the decision that a Windows administrator IS an SD
; administrator (PROJECT_STATUS.md 5.6.1).  Whoever runs this installer is an
; administrator - Inno requires it - so they already administer SD when it
; finishes, and there is nothing they must set to get in.  Accounts still carry
; passwords; what changed is that the SDSYS password is no longer what confers
; administration, so demanding one at install time asks for a credential that
; secures nothing the installer has not already granted.
;
; It was also broken two ways over, which is how the decision came up.  Measured
; on a real interactive install, 14 Aug 2026:
;
;   1. sd -internal needs a running server and the installer never runs
;      sd -start, so it failed with "SD has not been started".
;   2. Inno logs the entry as "Run as: Original user", so it ran with the
;      UNELEVATED token - which does not carry sdusers until the user signs out
;      and back in, so it could not have opened the database either.
;
; And "nowait" meant the console vanished before either message could be read,
; so it looked to the user as though nothing had happened at all.  If a password
; step is ever wanted back, all three have to be fixed together.
;
; ***18 SEP 2026, RELEASE_1.1 64 - THE REASONING ABOVE IS SUPERSEDED AND THE STEP
; IS BACK, SOMEWHERE ELSE.  It rested on "the SDSYS password is no longer what
; confers administration", which was true while every Windows administrator was
; also an SD administrator.  64 makes SDSYS the ONLY administrator and reaches it
; only through the Windows account of that name - so that password IS the way in.
; The install asks for it now, in finish-install.ps1's window rather than in the
; wizard, because the wizard is still on screen at ssPostInstall (fault 1 above
; in a new coat).  THE MEASUREMENT STANDS AND IS WHY IT LIVES THERE: an
; unelevated postinstall Run entry cannot set a Windows password, and the
; finishing window runs on Setup's elevated token after the wizard has gone.***

[UninstallRun]
; 13 Nov 26 - RELEASE_1.1 246: THE AI HELPER SERVICE sd-ai goes too (stopped and deleted, its event log source removed).  Its state,
; {#DataDir}\ai (settings and keys), stays with the database, as Linux keeps /var/lib/sd-ai until the accounts go.  Independent of
; the SD service below, so the order between them does not matter.
Filename: "{sys}\WindowsPowerShell\v1.0\powershell.exe"; \
    Parameters: "-NoProfile -NonInteractive -ExecutionPolicy Bypass -File ""{app}\install-aihelper.ps1"" -Remove"; \
    Flags: runhidden skipifdoesntexist; RunOnceId: "RemoveSDAiService"

; THE SERVICE GOES FIRST, and the order is load-bearing.  Removing it stops it,
; which stops SD; doing it the other way round lets the service notice the
; daemon has gone and, with the restart action configured, start it again from
; files that are being deleted underneath it.
;
; It is also why this is not left to "sd -stop" alone below - that would end
; the daemon while leaving a service pointing at an executable about to vanish,
; which is how a machine ends up with a permanently failing service after an
; uninstall.
Filename: "{sys}\WindowsPowerShell\v1.0\powershell.exe"; \
    Parameters: "-NoProfile -NonInteractive -ExecutionPolicy Bypass -File ""{app}\install-service.ps1"" -Remove"; \
    Flags: runhidden skipifdoesntexist; RunOnceId: "RemoveSDService"

; Stop the server before removing the files it is running from.  Ignore any
; failure: not running is the normal case, and after the service has gone it
; is the usual one.
Filename: "{app}\usr\bin\sd.exe"; Parameters: "-stop"; Flags: runhidden; \
    RunOnceId: "StopSD"

; 15 Nov 26 - RELEASE_1.1 321: then close any SD window still waiting at "SD stopped ... Press Enter" (an sd.exe sd -stop cannot
; see; it holds the runtime's DLLs, so the files under usr\bin would stay).  After StopSD, so nothing live is left to close.
; {{ is Inno's escape for a brace.  The install's copy of this step is CloseLeftoverSdWindows in [Code].
Filename: "{sys}\WindowsPowerShell\v1.0\powershell.exe"; \
    Parameters: "-NoProfile -NonInteractive -Command ""Get-Process -Name sd -ErrorAction SilentlyContinue | Where-Object {{ $_.Path -like '{app}\usr\bin\*' } | ForEach-Object {{ Stop-Process -Id $_.Id -Force; Wait-Process -Id $_.Id -Timeout 5 -ErrorAction SilentlyContinue }"""; \
    Flags: runhidden; RunOnceId: "CloseLeftoverSD"

[Code]

{ ---------------------------------------------------------------------------
  Detection helpers
  --------------------------------------------------------------------------- }

var
  DataTreeWasAbsent: Boolean;
  { 21 Nov 26 - RELEASE_1.1 369(b): did the route group sdssh exist when Setup started?  The uninstaller now keeps the groups with kept
    accounts, so the closing box must not say they were recreated when they were not.  Sampled with DataTreeWasAbsent. }
  RouteGroupsKept: Boolean;
  { 17 Nov 26 - four-version audit round 3 (P-1435, P-2329), Linux's 14 Nov 26 "an upgrade does not ask where sessions start":
    the data tree is kept from a release before the home screen (W1.1-3 and earlier: no gpl.bp.out\tool_home; 21 Nov 26, RELEASE_1.1 376:
    NOT "its newvoc has no set.start.default", which no tree's newvoc has), where every session started at the prompt.  Sampled with
    DataTreeWasAbsent, before [Files] replaces anything. }
  DataTreeBeforeHome: Boolean;
  SshWasAbsent: Boolean;
  { 13 Nov 26 - RELEASE_1.1 213.  THE API RULE IS MADE BEFORE SD STARTS.  The service entry in [Run] starts SD,
    whose listener opens at once when sd.conf turns the API on; the rule used to come at ssPostInstall, seconds
    later, so Windows logged event 2011 (no rule for a listening program) at every install.  ApiRuleBeforeService,
    the BeforeInstall of that entry, makes the rule first and keeps its message here; ssPostInstall uses it and
    makes the rule itself only if the entry did not run.  Solo's SOLO 33 is the same order reached another way. }
  EarlyApiFwDone: Boolean;
  EarlyApiFw: String;
  { 02 Sep 26 - PRE_RELEASE_FIXES 133.  DID ApplyAllowGroups ACTUALLY WRITE?
    The closing box used to answer that from SshWasAbsent - "did this machine
    already have a server" - while the ACTION is gated on "not TrueUpgrade".
    The two conditions are independent, and an install where ssh was already
    present with TrueUpgrade false satisfies both, which is exactly the
    post-uninstall reinstall.  So the box told the reader ssh had been left
    alone on a path where sshd_config had just been rewritten and sshd
    restarted.  This records what happened instead of inferring it. }
  AllowGroupsWrote: Boolean;
  { 31 Aug 26 - PRE_RELEASE_FIXES 88.  Was SD ALREADY INSTALLED when we
    arrived - not merely "is there a data tree"?

    ***IT MUST BE SAMPLED ONCE, LIKE THE TWO ABOVE, AND FOR A SHARPER REASON:
    THE INSTALLER WRITES THIS KEY ITSELF.***  Inno creates the uninstall entry
    at the END of the install, so a live query later in the same run would
    start answering TRUE and the wizard would contradict itself.  Read in
    InitializeSetup, before anything is written.

    WHY IT IS NOT DataTreeUpgrade.  That asks about C:\ProgramData\SD\sdsys,
    which the UNINSTALLER DELIBERATELY KEEPS - so uninstall-then-install looks
    identical to an upgrade by that test, while the uninstaller has already
    torn down RemoveAllowGroups, RemoveApiFirewall and RemoveFromPath.  Skipping
    the tasks page there would leave the reader no way to put any of it back and
    never ask.  The uninstall key is the discriminator: the uninstaller removes
    it, so present means SD is genuinely installed right now. }
  SdWasInstalled: Boolean;
  { 30 Aug 26 - PRE_RELEASE_FIXES 76.  Was the EXISTING ssh server's firewall
    rule already open to the network when we arrived?  Sampled once in
    InitializeSetup, for the same reason as the two above and for one more of
    its own: it is the DEFAULT STATE of a checkbox, and a [Tasks] Check is
    evaluated while the wizard is being built, so it has to be a plain Boolean
    by then and not a shell-out.

    ONLY MEANINGFUL WHEN SshWasAbsent IS FALSE.  When SD installs the server
    itself the rule does not exist yet, and install-ssh.ps1 creates it open -
    which is why the absent case defaults its box UNCHECKED and this one does
    not.  Left False in that case and never read; the [Tasks] Checks that use
    it all carry "not SshServerAbsent" first. }
  SshRuleWasOpen: Boolean;
  { 03 Sep 26 - PRE_RELEASE_FIXES 146.  Was there an sd.conf when we ARRIVED?

    ***THIS IS SdWasInstalled's REASON, WORD FOR WORD, AND ApiConfAbsent WAS
    NOT BUILT THAT WAY - SO THE INSTALLER ANSWERED ITS OWN QUESTION.***  The
    function used to call FileExists live, and it is asked twice with [Files]
    writing sd.conf in between: TRUE at the tasks page, so the box is offered,
    then FALSE at ssPostInstall, where the firewall call is gated on it.  Both
    arms of that gate were then unsatisfiable together - an upgrade fails
    "not TrueUpgrade", a fresh install fails this - so ApplyApiFirewall never
    ran on ANY path and "let other computers reach it" did nothing at all.

    MEASURED 3 Sep 2026 on guest Windows 11 - SSH no SD - Test B, both API
    boxes ticked: APIPORT=4243 active, a listener on 0.0.0.0:4243, and no
    firewall rule - api-firewall.ps1 -Show printing "rule: not present".

    THE QUESTION IS ABOUT THE MACHINE AS WE FOUND IT, so it is asked once, in
    InitializeSetup, exactly as the four above are.  All three readers want
    that same answer: the tasks page (was the box offerable), the firewall gate
    (was the box offered, so is the tick meaningful), and ApiListenerAfterwards
    (is there a preserved sd.conf to read, or is the box the only answer). }
  ApiConfWasAbsent: Boolean;
  { 19 Nov 26 - RELEASE_1.1 357: install-aihelper.ps1 copied to the temporary folder at usUninstall (StashAccountSweep), run with
    -RemoveProfile only after the database is deleted; empty when the copy failed, and then the profile is left. }
  AiHelperScript: String;
  { 29 Aug 26 - PRE_RELEASE_FIXES 39.  Where the account sweep was stashed at
    usUninstall, or empty if it could not be.  It has to be COPIED out of the
    application directory before that directory is deleted: the sweep is
    offered at usPostUninstall, to follow the database question the owner's
    ruling says it follows, and by then everything under the app directory has
    gone - which is the same reason RemoveAllowGroups runs at usUninstall
    instead.  Empty means "do not offer it", so a failed copy costs the prompt
    rather than producing one whose Yes cannot do anything. }
  SdAccountsScript: String;
  { 30 Aug 26 - StandaloneWasMarked IS GONE WITH THE MODE IT RECORDED.
    PRE_RELEASE_FIXES 75.  Nothing reads the '$standalone' marker any more. }
  { 22 Aug 26 - THE FINISHING STEP RUNS AFTER THE WIZARD HAS GONE, so what it
    needs to know has to outlive the procedure that learns it.  Both are set at
    ssPostInstall and read in DeinitializeSetup.

    InstallReachedPostInstall IS A GUARD, NOT A CONVENIENCE.  DeinitializeSetup
    is called however Setup ends, cancelling included; without this, cancelling
    on the first page would still open an SD session on a machine that has just
    had nothing installed.

    ***18 Sep 26 - PasswordStepWanted STOOD HERE AND IS GONE, RELEASE_1.1 64.***
    It was '(AdoptCode = 0)' - true only when the install had just MADE the
    person's account, which is exactly when there was a credential to collect.
    Nothing collects one any more, so the variable, its assignment in
    ssPostInstall and the '-WithPassword' it gated in RunFinishingStep all left
    together.

    ***18 Sep 26, LATER STILL - AND SdsysCode BELONGS HERE, WHICH THE CYCLE'S
    OWN COMPILE HAD TO SAY.***  The twelfth pass passed it to
    RunFinishingStep's command line but left the variable a LOCAL of
    CurStepChanged, and ISCC answered "Unknown identifier 'SdsysCode'" at the
    use - the first compiler to see the file, because nothing in a session
    compiles [Code].  It is install-sdsys.ps1's exit code (0 made the account,
    2 it was already there, 1 or 3 could not), assigned at ssPostInstall and
    read by the finishing window, which is this block's own rule above: what
    the wizard's last window needs has to outlive the step that learned it. }
  InstallReachedPostInstall: Boolean;
  { 03 Dec 26 - the silent install's answer file (owner, 3 Dec 2026: "override the silent install decision"; "Answer file").
    Set by InitializeSetup only on a silent install that has one with an sdsys-password; '' otherwise. }
  SilentAnswerFile: String;
  { 20 Sep 26 - THE WHOLE CLOSING REPORT, AND THE FLAG THAT KEEPS IT FROM BEING
    DRAWN TWICE.  Owner, seeing two popups and then the wizard's own last page:
    "Can the information on the two popups be consolidated into the final
    screen".  ssPostInstall used to SHOW the report in a modal box (and the
    sshd_config result in a second one); it now only ASSEMBLES it, and the
    Finished page draws it.  Same rule as the two variables above: what the
    wizard's last page needs has to outlive the step that learned it. }
  FinishReport: String;
  FinishReportShown: Boolean;
  { 20 Sep 26 - THE OTHER TWO PIECES OF THE FINISHED PAGE, split out of what
    used to be all of FinishReport so the page can hold his spec's three
    fixed status lines and "accounts exist" paragraph in fixed positions
    rather than wherever they fell in one flat string.  Script-level for the
    same reason as FinishReport: assembled in CurStepChanged, read in
    CurPageChanged, which runs after that procedure has returned. }
  StatusReport: String;
  AccountsReport: String;
  { 21 Nov 26 - THE OWNER (chat): "If there are warnings they should not be buried in other text.  They need to be explicit, stand out so
    that they can not be missed."  Every warning of the Finished page - what a Keep did not put back, with the exact steps - is gathered
    here, each paragraph marked with !! (MarkWarn), and the page draws it FIRST, in bold red (ShowFinishedReport), above the rest. }
  WarnReport: String;
  SdsysCode: Integer;
  { 18 Sep 26 - RELEASE_1.1 66.  attach-account.ps1's exit code (0 the account
    was made, 2 it was already there, 1 refused, 3 no server), assigned at
    ssPostInstall and read by the closing dialog.  Script-level for the reason
    the paragraph above had to learn from a failed compile: what the wizard's
    last window needs has to outlive the step that learned it. }
  AttachCode: Integer;
  { 25 Oct 26 - the opengates task's one result line (Linux f811e1f); empty unless the task was ticked and the account was just made. }
  OpenGatesMsg: String;
  { 26 Sep 26 - python.org's installer beside this one ('' when absent), and
    whether a usable all-users Python was already here.  Sampled once in
    InitializeSetup: the [Tasks] Check reads them while the wizard is built,
    and after InstallPython the live answer would change. }
  PythonExePath: String;
  PythonWasFound: Boolean;
  { 06 Oct 26 (RELEASE_1.1 121) - the OpenSSH server MSI found beside this installer, or ''. }
  SshMsiPath: String;

{ 30 Aug 26 - IS THE EXISTING ssh SERVER'S FIREWALL RULE ALREADY OPEN TO THE
  NETWORK?  PRE_RELEASE_FIXES 76.  Called once from InitializeSetup, and only
  when a server was already here; the answer becomes the default state of the
  "allow remote access" checkbox, so that leaving the box alone changes nothing.

  ***EVERY FAILURE PATH ANSWERS False, AND THAT IS THE SAFE DIRECTION.***  The
  box this feeds OPENS a port when ticked, so "we could not find out" must not
  pre-tick it.  There are four ways to get nothing - the extract fails, the
  script will not start, it exits non-zero, or the file it should have written
  is missing or says something else - and all four land on False.

  IT IS READ-ONLY.  -ScopeFile carries no -Installed gate because reading the
  scope of a server SD did not install is not reconfiguring it (5.9). }
function GetSshRuleIsOpen: Boolean;
var
  Ps, ScriptPath, ScopePath: String;
  Scope: AnsiString;
  Code: Integer;
begin
  Result := False;

  ExtractTemporaryFile('ssh-firewall.ps1');
  Ps         := ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe');
  ScriptPath := ExpandConstant('{tmp}\ssh-firewall.ps1');
  ScopePath  := ExpandConstant('{tmp}\ssh-firewall-scope.txt');

  if not Exec(Ps,
              '-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' +
              ScriptPath + '" -ScopeFile "' + ScopePath + '"',
              '', SW_HIDE, ewWaitUntilTerminated, Code) then
  begin
    Log('SD: ssh-firewall.ps1 -ScopeFile could not be started; ' +
        'the remote-ssh box defaults to unticked.');
    Exit;
  end;

  if Code <> 0 then
  begin
    Log('SD: ssh-firewall.ps1 -ScopeFile exited ' + IntToStr(Code) +
        '; the remote-ssh box defaults to unticked.');
    Exit;
  end;

  if not FileExists(ScopePath) then
  begin
    Log('SD: ssh-firewall.ps1 -ScopeFile wrote no file; ' +
        'the remote-ssh box defaults to unticked.');
    Exit;
  end;

  Scope := '';
  LoadStringFromFile(ScopePath, Scope);

  { MATCHED ON THE POSITIVE WORD ONLY.  "restricted" CONTAINS neither "open"
    nor anything else this tests, so there is no wording shared by the two
    answers - the trap CLAUDE.md's "anchor on the SUCCESS wording" section is
    about.  Anything unrecognised is False. }
  Result := (Trim(String(Scope)) = 'open');
  if Result then
    Log('SD: existing ssh firewall scope read as "' + Trim(String(Scope)) +
        '"; the remote-ssh box starts TICKED, so leaving it alone keeps the ' +
        'exposure this machine already had.')
  else
    Log('SD: existing ssh firewall scope read as "' + Trim(String(Scope)) +
        '"; the remote-ssh box starts unticked.');
end;

(* 24 Sep 26 - EVERY POWERSHELL THIS INSTALLER STARTS USES WINDOWS POWERSHELL'S
   OWN MODULES.  RELEASE_1.1 110.

   On the owner's test machine install-sdsys.ps1 died at ConvertTo-SecureString
   with "error occurred while loading the extended type data file ...
   ObjectSecurity: The member AuditToString is already present" - so SDSYS was
   never made.  That is Windows PowerShell 5.1 loading a SECOND
   Microsoft.PowerShell.Security, the PowerShell 7 shape of it, which carries a
   types file for members 5.1 already defines in its own types.ps1xml (line
   3004 there).  5.1 finds it because PSModulePath names PowerShell 7's module
   folders - a PowerShell 7 window passes that to everything it starts, and an
   account can carry it in its own environment.  Reproduced 24 Sep 2026 with a
   stand-in module first in PSModulePath: the same exception, the same inner
   text.  Both fixes tried there worked; this is the one that does not depend
   on where the bad value came from.

   SET, NOT REMOVED.  With the variable absent, PowerShell rebuilds it from the
   machine and user settings - which is one of the places the bad value can
   live.  An explicit value in Setup's own environment is what every Exec, and
   finish-install.ps1's window, inherits.  Windows PowerShell adds the user's
   own WindowsPowerShell\Modules to it by itself; nothing SD runs needs more. *)
function SetEnvironmentVariable(lpName: String; lpValue: String): BOOL;
  external 'SetEnvironmentVariableW@kernel32.dll stdcall';

procedure UseWindowsPowerShellModules;
var
  Value: String;
begin
  Value := ExpandConstant('{commonpf64}\WindowsPowerShell\Modules;{sys}\WindowsPowerShell\v1.0\Modules');
  Log('SD: PSModulePath was "' + GetEnv('PSModulePath') + '"');
  if SetEnvironmentVariable('PSModulePath', Value) then
    Log('SD: PSModulePath set to "' + Value + '" for every PowerShell this runs')
  else
    Log('SD: PSModulePath could NOT be set; PowerShell steps inherit it unchanged');
end;

function InitializeUninstall: Boolean;
begin
  UseWindowsPowerShellModules;
  Result := True;
end;

(* 26 Sep 26 - THE FIRST FILE MATCHING Pattern IN {src}\Dir, OR ''.  Taken
   from SD Core Solo's sd-solo.iss (ruling 17).  A paren-star comment because a
   brace comment ends at the first closing brace, and the source-folder
   constant contains one. *)
function FindBeside(Dir, Pattern: String): String;
var
  F: TFindRec;
begin
  Result := '';
  if FindFirst(ExpandConstant('{src}\') + Dir + '\' + Pattern, F) then
  begin
    Result := ExpandConstant('{src}\') + Dir + '\' + F.Name;
    FindClose(F);
  end;
end;

(* 06 Oct 26 - RELEASE_1.1 121.  IS AN ssh SERVER'S sshd.exe ON THIS COMPUTER, FROM
   EITHER SOURCE?  Windows' own Feature on Demand puts it in System32\OpenSSH; the
   OpenSSH MSI that now travels beside this installer puts it in Program Files\OpenSSH.
   Both are Microsoft's Win32-OpenSSH, and every question below - was a server here
   before, is one here now - means "either".  Setup is a 64-bit install
   (ArchitecturesInstallIn64BitMode), so {sys} and {commonpf64} are the real 64-bit
   folders and not the redirected ones. *)
function SshdInstalled: Boolean;
begin
  Result := FileExists(ExpandConstant('{sys}\OpenSSH\sshd.exe')) or
            FileExists(ExpandConstant('{commonpf64}\OpenSSH\sshd.exe'));
end;

(* The extra argument install-ssh.ps1 takes when the MSI is beside the installer: ' -Msi
   "path"', or nothing, in which case the script uses the Windows capability as before.
   {code:} output is inserted after expansion, so the path's braces and quotes are not
   re-read by Inno. *)
function SshMsiArg(Param: String): String;
begin
  if SshMsiPath <> '' then
    Result := ' -Msi "' + SshMsiPath + '"'
  else
    Result := '';
end;

(* 06 Oct 26 - RELEASE_1.1 121.  The Source of the [Files] entry that keeps a copy of the MSI in the
   install folder: the file found beside the installer, or '' - and then that entry's Check
   (SshMsiFound) is false and nothing is copied. *)
function SshMsiSource(Param: String): String;
begin
  Result := SshMsiPath;
end;

{ 06 Oct 26 - RELEASE_1.1 121, AND THE OWNER'S RULE THE SAME DAY: "if it has to be downloaded the
  installer should be given the warning that it could take up to 1/2 hr."  With the OpenSSH MSI beside
  the installer the server installs from it, offline; without it install-ssh.ps1 falls back to the
  Windows capability, a Feature-on-Demand download from Windows Update (measured 19 minutes on the
  development machine, 1 Sep 2026).  The two cases are told apart here, and the second says so, both on
  the Ready to Install page and on the step's own progress line.  Asks the wizard directly (as
  SshServerWanted does) because this must be defined above UpdateReadyMemo. }
function SshMsiFound: Boolean;
begin
  Result := SshMsiPath <> '';
end;

function SshWillDownload: Boolean;
begin
  Result := WizardIsTaskSelected('sshserver') and (not SshMsiFound);
end;

(* 26 Sep 26 - IS AN ALL-USERS 64-BIT PYTHON 3.13+ REGISTERED?  The same
   question python-detect.ps1 asks: HKLM PythonCore only, because SD's accounts
   and API sessions cannot reach a per-user install, and an entry whose
   InstallPath is gone does not count.  HKLM64 because Setup is a 32-bit
   process and plain HKLM is redirected (see SdWasInstalled).  Key names are
   "3.14", or "3.14-32" for a 32-bit build, which sdpy.exe cannot load. *)
function PythonInHklm: Boolean;
var
  Names: TArrayOfString;
  I, Minor: Integer;
  N, Dir: String;
begin
  Result := False;
  if not IsWin64 then
    Exit;
  if not RegGetSubkeyNames(HKLM64, 'SOFTWARE\Python\PythonCore', Names) then
    Exit;
  for I := 0 to GetArrayLength(Names) - 1 do
  begin
    N := Names[I];
    if (Copy(N, 1, 2) = '3.') and (Pos('-', N) = 0) then
    begin
      Minor := StrToIntDef(Copy(N, 3, Length(N) - 2), 0);
      Dir := '';
      if (Minor >= 13) and
         RegQueryStringValue(HKLM64, 'SOFTWARE\Python\PythonCore\' + N + '\InstallPath', '', Dir) and
         (Dir <> '') and DirExists(Dir) then
      begin
        Log('Python ' + N + ' registered for all users at ' + Dir);
        Result := True;
      end;
    end;
  end;
end;

function PythonExeOffered: Boolean;
begin
  Result := (PythonExePath <> '') and not PythonWasFound;
end;

(* 25 Oct 26 - THE SHARED ACCOUNT'S PREFLIGHT, RELEASE_1.1 170 (S.66).  Linux's
   shared_preflight: an SD account named shared that is not SD's own (its register
   record's line 1 is not group_accounts\shared, or its line 3 is not sdg_shared)
   cannot become the shared account, and every account would be able to open its
   files by name.  So the install stops BEFORE ANYTHING IS CHANGED.

   THE CHECK IS make-shared.ps1 -Preflight, extracted like ssh-preflight.ps1, so
   that it can be read and tested on its own; it exits 0 to go on and 4 for a
   foreign account, with the register record named in the reason file.  A check
   that did not run is NOT waved through.  The screen gives the result and the
   record; what to do about it is in the installation documentation. *)
function SharedPreflightOk: Boolean;
var
  Ps, Script, ReasonPath: String;
  Reason: AnsiString;
  Code: Integer;
begin
  Result := True;
  ExtractTemporaryFile('make-shared.ps1');
  Ps := ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe');
  Script := ExpandConstant('{tmp}\make-shared.ps1');
  ReasonPath := ExpandConstant('{tmp}\make-shared-reason.txt');
  if not Exec(Ps, '-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' + Script +
                  '" -Preflight -DataDir "' + ExpandConstant('{#DataDir}') +
                  '" -ReasonFile "' + ReasonPath + '"',
              '', SW_HIDE, ewWaitUntilTerminated, Code) then
  begin
    Log('SD: refusing - make-shared.ps1 -Preflight could not be started.');
    SuppressibleMsgBox('SD Core could not check for an existing account named shared, so it was not installed.',
                       mbError, MB_OK, IDOK);
    Result := False;
    Exit;
  end;
  if Code <> 0 then
  begin
    Reason := '';
    if FileExists(ReasonPath) then
      LoadStringFromFile(ReasonPath, Reason);
    Log('SD: refusing - make-shared.ps1 -Preflight exited ' + IntToStr(Code) + ': ' + String(Reason));
    SuppressibleMsgBox('SD Core was not installed.' + #13#10#13#10 + String(Reason) + #13#10,
                       mbError, MB_OK, IDOK);
    Result := False;
  end;
end;

{ 14 Nov 26 - RELEASE_1.1 294 (owner, 14 Nov: refuse a half tree, "tell the installer why with how to correct").  A data tree whose
  sdsys is there but whose account register (sdsys\accounts, one file per account) holds no account.  An earlier install or removal
  did not finish: the 01:11 half tree of 14 Nov, found by setup running as an upgrade over it, made no accounts and no shared account
  and reported success.  True when there is no file in the register (or no register).  The caller asks only when sdsys exists. }
function DataTreeHasNoAccounts: Boolean;
var
  R: TFindRec;
begin
  Result := True;
  if FindFirst(ExpandConstant('{#DataDir}\sdsys\accounts\*'), R) then
  begin
    try
      repeat
        if (R.Name <> '.') and (R.Name <> '..') and ((R.Attributes and FILE_ATTRIBUTE_DIRECTORY) = 0) then
          Result := False;
      until (not Result) or (not FindNext(R));
    finally
      FindClose(R);
    end;
  end;
end;

{ 03 Dec 26 - the silent install's answer file: True when Path is a file with an "sdsys-password=" line whose value is not blank
  (keys case-blind, "#" lines skipped, spaces around the value ignored).  Reads only that; finish-install.ps1 reads the rest. }
function AnswerFileHasSdsysPassword(Path: String): Boolean;
var
  Lines: TArrayOfString;
  I, P: Integer;
  L: String;
begin
  Result := False;
  if not FileExists(Path) then
  begin
    Log('SD: silent install - no answer file at ' + Path);
    Exit;
  end;
  if not LoadStringsFromFile(Path, Lines) then
  begin
    Log('SD: silent install - the answer file could not be read: ' + Path);
    Exit;
  end;
  for I := 0 to GetArrayLength(Lines) - 1 do
  begin
    L := Trim(Lines[I]);
    if (L = '') or (Copy(L, 1, 1) = '#') then continue;
    P := Pos('=', L);
    if (P > 1) and (Lowercase(Trim(Copy(L, 1, P - 1))) = 'sdsys-password') and (Trim(Copy(L, P + 1, Length(L))) <> '') then
      Result := True;
  end;
  if Result then
    Log('SD: silent install - answer file ' + Path + ' gives sdsys-password')
  else
    Log('SD: silent install - answer file ' + Path + ' gives no sdsys-password');
end;

function InitializeSetup: Boolean;
var
  PreflightPs, PreflightScript, PreflightReasonPath: String;
  PreflightReason: AnsiString;
  PreflightCode, GroupCode: Integer;
begin
  UseWindowsPowerShellModules;

  (* ASKED ONCE, BEFORE ANY FILE IS COPIED, AND THE ANSWER CACHED.

     A Check function is evaluated PER FILE.  When this tested DirExists
     directly, the first file of the sdsys set created the directory, every
     later evaluation therefore answered False, and the remaining ~3,260 files
     were silently skipped - producing an install whose database contained 16
     files and no catalogue at all.  Setup still exited 0.

     It survived the first round of testing because the upgrade case skips the
     whole set consistently and so looks identical either way.  Only a genuine
     first install exposes it.  Measured 14 Aug 2026. *)
  DataTreeWasAbsent := not DirExists(ExpandConstant('{#DataDir}\sdsys'));
  { 21 Nov 26 - RELEASE_1.1 369(b): net localgroup answers 0 for a group that exists and 2 for one that does not. }
  RouteGroupsKept := Exec(ExpandConstant('{sys}\net.exe'), 'localgroup sdssh', '', SW_HIDE, ewWaitUntilTerminated, GroupCode) and
                     (GroupCode = 0);
  { 21 Nov 26 - RELEASE_1.1 376 (VM sit12: a fresh install left at the home screen, Keep, reinstall: start.default became terminal).  The
    marker was newvoc\set.start.default, which THIS release's newvoc never carries either (SET.START.DEFAULT is SDSYS's own verb, in
    voc_template only; test-home-units H15), so every tree read as one from before the home screen.  The marker is now the home screen's
    own program, as in Linux's deletesdcore.sh: its compiled object (gpl.bp.out\tool_home) or, in an older development tree, its source. }
  DataTreeBeforeHome := (not DataTreeWasAbsent) and
                        DirExists(ExpandConstant('{#DataDir}\sdsys\newvoc')) and
                        not FileExists(ExpandConstant('{#DataDir}\sdsys\gpl.bp.out\tool_home')) and
                        not FileExists(ExpandConstant('{#DataDir}\sdsys\gpl.bp\tool_home'));

  (* 31 Aug 26 - IS SD INSTALLED RIGHT NOW?  PRE_RELEASE_FIXES 88.  Sampled
     here and never again, because Inno writes this very key at the end of the
     install - see the variable's own comment.

     ***THE APPID IS SPELLED OUT, AND THE FIRST ATTEMPT ASKED ISPP FOR IT AND
     DID NOT COMPILE - TWICE OVER.***  A preprocessor call in the string was
     one failure; writing the preprocessor function's NAME in this very comment
     was the other, because ISPP expands a brace-hash sequence wherever it
     finds one, comments included, and a bare call with no arguments is
     "Insufficient parameters" pointing at a line of English.  Same family as
     the hash-13 trap recorded at the closing message box.  So the literal
     appears twice in this file, here and in [Setup], and a reader comparing
     them sees the same characters.

     ***HKLM64, NOT HKLM, AND THAT IS MEASURED RATHER THAN REASONED - PLAIN
     HKLM FINDS NOTHING HERE.***  Setup is a 32-BIT process, so an unqualified
     HKLM from [Code] is redirected to SOFTWARE\WOW6432Node, and SD's key is
     not there.  A throwaway Inno probe asked all three on this machine, with
     SD installed as the control:

         HKLM   -> not found      HKLM32 -> not found      HKLM64 -> FOUND

     ***THIS IS THE FAILURE THAT WOULD HAVE LOOKED LIKE A PASS.***  It compiles
     clean, SdWasInstalled is simply always False, TrueUpgrade never fires, and
     the whole of 88 does nothing while every test of it reports success.
     Asking WOW6432Node explicitly does not help either: from a redirected
     process that resolves to WOW6432Node\WOW6432Node.

     The 32-bit view is still asked, second, so a hypothetical 32-bit install
     is not missed; IsWin64 guards it because HKxx64 is only valid on 64-bit
     Windows. *)
  if IsWin64 then
    SdWasInstalled :=
      RegKeyExists(HKLM64, 'SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\{9F2B7C41-3D6A-4E58-9B0F-5C7A1E2D8B34}_is1') or
      RegKeyExists(HKLM32, 'SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\{9F2B7C41-3D6A-4E58-9B0F-5C7A1E2D8B34}_is1')
  else
    SdWasInstalled :=
      RegKeyExists(HKLM, 'SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\{9F2B7C41-3D6A-4E58-9B0F-5C7A1E2D8B34}_is1');

  (* AND THE SAME TREATMENT FOR ssh AS OF 16 Aug 2026, FOR A REASON THAT ONLY
     ARRIVED WITH THE MANDATORY INSTALL.

     Tested by looking for the file rather than by asking Windows.
     Get-WindowsCapability -Online REQUIRES ELEVATION - measured 14 Aug 2026 -
     and while Inno happens to be elevated, a file test costs nothing, cannot
     fail for a reason unrelated to the question, and is instant.

     WHY IT IS NOW CACHED.  While ssh was a task, the live test was safe: it
     was read before anything was installed, and the only consumer downstream
     asked WizardIsTaskSelected, which cannot be true on a machine that already
     had a server.  Now the installer installs one itself, so from ssPostInstall
     onwards the live answer is False on EVERY machine and "did we put this
     here?" becomes unanswerable - taking the firewall step and the whole ssh
     report with it, since both must do nothing to a server SD did not install.
     The question is about the machine as we found it, so it is asked once,
     here, exactly as the data tree above is. *)
  SshWasAbsent := not SshdInstalled;
  SshMsiPath := FindBeside('ssh-server', 'OpenSSH-Win64-*.msi');
  Log('OpenSSH MSI beside the installer: "' + SshMsiPath + '"; sshd.exe already on this computer=' +
      IntToStr(Ord(not SshWasAbsent)));

  { 26 Sep 26 - Python: the machine as we found it, for the same reason. }
  PythonExePath := FindBeside('python', 'python-3*-amd64.exe');
  PythonWasFound := PythonInHklm;
  Log('Python beside the installer: "' + PythonExePath +
      '"; all-users Python 3.13+ already registered=' + IntToStr(Ord(PythonWasFound)));

  (* 18 Sep 26 - SdsysCode STARTS AT 2 AND NOT AT ITS ZERO INITIALISATION.
    A script-level Integer arrives 0, and 0 is install-sdsys.ps1's "the account
    was MADE" - the one reading that makes the finishing window ask for the
    SDSYS password.  ssPostInstall overwrites it before the window can read it
    on every path the InstallReachedPostInstall gate admits, so this is the
    second line of defence rather than the mechanism, exactly like the
    WizardSilent check beside this value's readers: an unset SdsysCode must
    refuse to ask rather than ask.  2 is install-sdsys.ps1's own "already
    there", the code whose meaning is "nothing to ask". *)
  SdsysCode := 2;

  (* 18 Sep 26 - AND AttachCode STARTS AT 2 FOR EXACTLY THE SAME REASON,
    RELEASE_1.1 66.  A script-level Integer arrives 0, and 0 is
    attach-account.ps1's "the account was MADE" - the one reading that makes
    the closing dialog tell the reader they have an account.  On any path that
    does not reach ssPostInstall nothing has been made, so an unset AttachCode
    must say nothing rather than announce an account that is not there.  2 is
    the script's own "already there", the code that claims nothing. *)
  AttachCode := 2;

  (* 30 Aug 26 - AND, IF ONE IS ALREADY HERE, HOW EXPOSED IT ALREADY IS.
     PRE_RELEASE_FIXES 76.  This is the default state of the "allow remote
     access" box on a machine SD is not installing ssh onto, and the owner's
     ruling is that the box shows the truth so that leaving it alone changes
     nothing: "default the box to the current scope".

     ONLY ASKED WHEN THERE IS SOMETHING TO ASK ABOUT.  On a machine with no ssh
     server there is no rule to read, netsh would answer nothing useful, and the
     cost would be paid on every install for an answer nobody reads.

     ssh-firewall.ps1 -Show IS READ-ONLY AND NEEDS NO ELEVATION - it is the one
     mode of that script that does not carry the -Installed gate, precisely
     because it changes nothing.  Its line is
       ssh-firewall: OpenSSH-Server-In-TCP  Enabled=True  Profile=Private  RemoteAddress=Any
     and "RemoteAddress=Any" is the whole of what is being asked.  Anything else
     - a loopback literal, a subnet, a list - is not "open to the network", so
     the test is for Any and everything else counts as restricted.

     A FAILURE TO READ IT MUST DEFAULT TO RESTRICTED, NOT OPEN.  If the query
     does not run, or the rule is missing because the capability has not
     finished registering it, the safe default for a checkbox that OPENS a port
     is unticked.  GetSshRuleIsOpen returns False on every error path and says
     so in its own comment. *)
  if not SshWasAbsent then
    SshRuleWasOpen := GetSshRuleIsOpen
  else
    SshRuleWasOpen := False;

  (* 03 Sep 26 - AND WHETHER THIS MACHINE ALREADY HAD AN sd.conf.
     PRE_RELEASE_FIXES 146.

     IT MUST BE SAMPLED HERE AND NOWHERE LATER, AND THE REASON IS THE SAME ONE
     SdWasInstalled's comment gives: THE INSTALLER WRITES THE THING BEING
     TESTED FOR.  The [Files] pair at the sd.conf entries is onlyifdoesntexist
     on both arms, so after that step the file ALWAYS exists and a live test
     answers False on every machine from ssPostInstall onwards - which silently
     took the whole API firewall step with it.

     ANY MOVE OF THIS LINE BELOW [Files] REINTRODUCES 146 SILENTLY, which is
     why test-apigate-units.ps1 asserts that ApiConfAbsent reads this variable
     and never the file system. *)
  ApiConfWasAbsent := not FileExists(ExpandConstant('{#DataDir}\sd.conf'));

  { 14 Nov 26 - RELEASE_1.1 294: A HALF TREE IS REFUSED, AND SAID WHY, WITH HOW TO CORRECT IT (owner's ruling).  sdsys is there and no
    account is: the install would run as an upgrade or a reinstall over nothing and make no accounts.  Nothing has been copied yet. }
  if (not DataTreeWasAbsent) and DataTreeHasNoAccounts then
  begin
    Log('SD: refusing - ' + ExpandConstant('{#DataDir}\sdsys') + ' is there and ' + ExpandConstant('{#DataDir}\sdsys\accounts') +
        ' holds no account: a half data tree.');
    SuppressibleMsgBox('SD Core was not installed.' + #13#10#13#10 +
                       'The data folder ' + ExpandConstant('{#DataDir}') + ' has a system folder and no accounts, so an earlier install or ' +
                       'removal did not finish.' + #13#10#13#10 +
                       'To correct it: delete ' + ExpandConstant('{#DataDir}') + ' (or restore it from a backup), then run this setup again.',
                       mbError, MB_OK, IDOK);
    Result := False;
    Exit;
  end;

  (* SD DOES NOT SUPPORT UNATTENDED INSTALLATION.  Owner's ruling, 23 Aug 2026,
     in his own words: "unattended deployment is not supported in sd - install
     can only happen at the keyboard or in a remoted session."  There is
     deliberately NO escape switch.

     WHY IT IS A RULING AND NOT A PRECAUTION.  The install ENDS by asking for a
     password - DeinitializeSetup runs the step only when not silent - so a
     silent install finishes with an EMPTY credential register: no account
     reachable over ssh or through the API, and an elevated INTERACTIVE session
     stops at the credential prompt with nobody to answer it.  (19 Sep 2026,
     RELEASE_1.1 69: this used to read "an elevated 'sd <command>' at a
     console", which the batch exemption of 22 Aug 2026 had already made
     false - login:1081 hoists batch.command out and the gate requires it
     EMPTY, so a one-shot command never stops.  The ruling is unaffected; the
     example was.)  The tree
     otherwise looks complete and nothing said a word.  That cost two sessions
     in Aug 2026, handed over as an unexplained hang in SD's start-up, and it
     was neither in start-up nor in SD.

     A WARNING WOULD NOT HAVE DONE.  Nobody reads output from a silent install;
     that is what silent means.  An earlier version of this gate offered
     /NOPASSWORD=yes to proceed anyway, and the owner removed it: a switch that
     buys a credential-less system is a switch somebody will paste from a forum.

     REMOTE DESKTOP IS NOT UNATTENDED and is unaffected - the wizard runs, a
     person answers it.  5.6.2 puts a remoted session on the console's side of
     the line, and that is where installation lives too. *)
  { 03 Dec 26 - THE RULING ABOVE IS OVERRIDDEN, AND ITS REASON IS MET INSTEAD.  The owner, 3 Dec 2026: "override the silent
    install decision, many safeguards have been put in place since august"; asked how a silent install gets its passwords:
    "Answer file".  So a silent install runs ONLY with an answer file (sd-setup.conf beside this setup, or /ANSWERS=<path>) that
    gives sdsys-password: the passwords the finishing window would ask are read from it, and finish-install.ps1 overwrites and
    deletes it.  Without one the refusal below stands, so a silent install still cannot leave SDSYS with a password nobody knows
    - the fault the ruling came out of.  The rest of the wizard's answers are its tasks (/TASKS=). }
  SilentAnswerFile := '';
  if WizardSilent then
  begin
    SilentAnswerFile := ExpandConstant('{param:ANSWERS|}');
    if SilentAnswerFile = '' then
      SilentAnswerFile := ExpandConstant('{src}\sd-setup.conf');
    if not AnswerFileHasSdsysPassword(SilentAnswerFile) then
      SilentAnswerFile := '';
  end;
  if WizardSilent and (SilentAnswerFile = '') then
  begin
    Log('SD: refusing a silent install - no answer file with sdsys-password (sd-setup.conf beside setup, or /ANSWERS=).');
    SuppressibleMsgBox(
      { 20 Sep 26 - OWNER'S RULE FOR EVERY INSTALLER SCREEN: "The installer dialogs
        should only deal with the installing task.  All the warnings and caveats
        should be in the installer documentation.  The installer text should be as
        terse as possible and just give the options, not why they should be chosen
        or not."  So this, like every message below, says WHAT and not WHY; the
        reasons and caveats it used to carry are in the installation page of
        SDCore4WindowsDocs (GettingStarted/01-installation.md, "Warnings and things
        to know"). }
      'SD Core cannot be installed silently without an answer file giving sdsys-password: sd-setup.conf beside the setup, or /ANSWERS=<file>.',
      mbError, MB_OK, IDOK);
    Result := False;
    Exit;
  end;

  (* SD INSTALLS ONLY BESIDE THE ssh SERVER IT OWNS.  Owner's ruling,
     25 Aug 2026: "I would actually prefer that SD refused to install if
     another ssh server is installed.  It adds a layer of unpredictability.
     If we support only the windows ssh server, then we know what it is that
     is being used and we have control over how it is configured."  And on a
     Microsoft server somebody has already configured: "I lean toward refusing
     in both cases because the pre-existing configuration could defeat our
     security.  If the user wants to change our security policy after the
     fact, that is not on us."

     IT CLOSES A HOLE THAT WAS LIVE.  SshWasAbsent above asks whether
     MICROSOFT's OpenSSH is present, and the rest of this file read that as
     "is there an ssh server".  Beside Bitvise or freeSSHd those are different
     questions: SD concluded there was none, installed Windows OpenSSH, and it
     could not bind port 22 because the other server held it.  The whole access
     path was then broken and nothing in the install said so.

     HERE, AND NOT LATER, BECAUSE HERE IS FREE.  InitializeSetup runs before
     the wizard is drawn and before one file is written, so a refusal costs the
     user nothing but the time to read it.  NO ESCAPE SWITCH, for the reason
     the silent-install ruling above gives.

     THE CHECK IS A SCRIPT, NOT PASCAL HERE, for the reason install-ssh.ps1
     records: a file can be read, parse-checked and TESTED on its own.
     probe-sshpreflight.ps1 exercises both polarities on a throwaway guest.
     It is embedded with dontcopy ([Files]) because it must run before the
     copy step, and installed to {app} as well so it can be re-run by hand. *)
  ExtractTemporaryFile('ssh-preflight.ps1');
  PreflightPs         := ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe');
  PreflightScript     := ExpandConstant('{tmp}\ssh-preflight.ps1');
  PreflightReasonPath := ExpandConstant('{tmp}\ssh-preflight-reason.txt');

  if not Exec(PreflightPs,
              '-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' +
              PreflightScript + '" -ReasonFile "' + PreflightReasonPath + '"',
              '', SW_HIDE, ewWaitUntilTerminated, PreflightCode) then
  begin
    (* THE CHECK ITSELF DID NOT RUN.  Treated as a refusal, not waved through:
       the whole point is that this machine is knowable, and a check that did
       not run has established nothing.  Same reasoning as the script's own
       exit 2. *)
    Log('SD: refusing - ssh-preflight.ps1 could not be started.');
    SuppressibleMsgBox(
      'SD Core could not check this computer''s ssh server, so it was not installed.',
      mbError, MB_OK, IDOK);
    Result := False;
    Exit;
  end;

  if PreflightCode <> 0 then
  begin
    PreflightReason := '';
    if FileExists(PreflightReasonPath) then
      LoadStringFromFile(PreflightReasonPath, PreflightReason);
    Log('SD: refusing - ssh-preflight exited ' + IntToStr(PreflightCode) +
        ': ' + String(PreflightReason));
    SuppressibleMsgBox(
      { The #13#10 stays at the END of the line above, never at the start of
        this one: ISPP reads a leading '#' as a preprocessor directive, and
        cycle.ps1 refuses the build for it.  It caught exactly that here on
        25 Aug 2026 - before ISCC ran, which is what that guard is for. }
      'SD Core was not installed, because of this computer''s ssh server.' + #13#10#13#10 +
      String(PreflightReason) + #13#10 +
      'Remove the other ssh server, or return this computer''s ssh configuration ' +
      'to the way Windows shipped it, and run this installer again.',
      mbError, MB_OK, IDOK);
    Result := False;
    Exit;
  end;

  { 25 Oct 26 - RELEASE_1.1 170, S.66.  The name shared belongs to SD's shared
    account.  An account the administrator already made with that name stops the
    install here, before one file is written. }
  if not SharedPreflightOk then
  begin
    Result := False;
    Exit;
  end;

  Result := True;
end;

function DataTreeAbsent: Boolean;
begin
  Result := DataTreeWasAbsent;
end;

(* THE OTHER BRANCH, AND THE TWO ARE EXHAUSTIVE.  Every entry in the generated
   upgrade.iss is gated on this; the whole-tree entry in [Files] is gated on
   DataTreeAbsent above.  One or the other fires on every install, never both
   and never neither.

   IT READS THE SAME CACHED ANSWER, which is the point.  DataTreeWasAbsent is
   sampled once in InitializeSetup because a live DirExists is destroyed by
   the first file the installer writes - that bug skipped ~3,260 files and
   still exited 0, and it is recorded where the variable is set.  A second
   function asking Windows again would reintroduce it on the upgrade side,
   where it would be far harder to see: the deletes would run and the copies
   would not. *)
function DataTreeUpgrade: Boolean;
begin
  Result := not DataTreeWasAbsent;
end;

(* 31 Aug 26 - AN INSTALL OVER A LIVE SD, WHICH IS NOT THE SAME QUESTION.
   PRE_RELEASE_FIXES 88.  Owner's ruling: "on an upgrade, just skip this page
   entirely.  If the admin wants to make additional choices, we have given them
   the command line tools."

   ***BOTH HALVES, AND THE SECOND IS THE ONE THAT WAS NEARLY MISSED.***
   DataTreeUpgrade alone would also be true after an UNINSTALL, because the
   uninstaller keeps the data tree on purpose - and by then it has already run
   RemoveAllowGroups, RemoveApiFirewall and RemoveFromPath.  Skipping the page
   there would hand the reader a machine whose ssh confinement, API rule and
   PATH entry had just been removed, with nothing to put them back and no
   question asked.  So that case SHOWS the page, and the owner checked the
   consequence himself: with a server still present the reader simply gets the
   open-the-port question, defaulted from the live scope.

   AND ON THAT PATH THE DEFAULTS ARE HONEST TOO: the uninstall key is gone, so
   UsePreviousTasks has nothing to restore and the boxes come up as declared
   rather than as the last install's answers. *)
function TrueUpgrade: Boolean;
begin
  Result := DataTreeUpgrade and SdWasInstalled;
end;

(* THE PAGE ITSELF.  ShouldSkipPage was removed on 30 Aug 2026 with the mode
   page (see the note further down); this brings it back for the tasks page
   alone.

   ***SKIPPING THE PAGE IS ONLY HALF OF THE RULING, AND ON ITS OWN IT WOULD BE
   WORSE THAN THE DEFECT.***  Inno still initialises every task from its
   declared default PLUS the UsePreviousTasks restoration, and
   WizardIsTaskSelected keeps answering - so hiding the page without gating the
   ACTIONS would turn "visible but inert" into INVISIBLE BUT ACTIVE: firewall
   rules moving from state nobody saw, and install-ssh.ps1 able to install a
   server silently.  The gates are at the [Run] entry, the [Registry] entry,
   the two ApplyXxxFirewall call sites and ApplyAllowGroups, each carrying
   "not TrueUpgrade".

   02 Sep 26 - ApplyAllowGroups JOINED THAT LIST LATE, WHICH IS PRE_RELEASE 118.
   This sentence used to read "the two ApplyXxxFirewall call sites" and was
   accurate about the gates that existed while being wrong about the ones that
   were needed - an upgrade rewrote sshd_config and bounced sshd having just
   told the reader it changed nothing.  A list like this is a claim; when a
   gate is added the claim has to move with it. *)
function ShouldSkipPage(PageID: Integer): Boolean;
begin
  Result := (PageID = wpSelectTasks) and TrueUpgrade;
  { 09 Oct 26 - RELEASE_1.1 131.  An upgrade from a build with no Python support was never asked, because
    the Python box lives on the tasks page this skips.  The one question has a page of its own, shown
    only on a true upgrade, only when python.org's installer is beside this one and no all-users Python
    3.13+ is registered (PythonExeOffered).  Default: not ticked.  Everything else on the tasks page
    stays unasked and unchanged, as the ruling above says. }
  { 30 Nov 26 - S.316: THAT PAGE IS GONE with the tasks-page box ("on all three follow linux core"): Python is installed
    whenever PythonExeOffered, on an upgrade too (PythonChosen), as Windows Solo does. }
  { 13 Nov 26 - RELEASE_1.1 282: the remote administration question (RELEASE_1.1 202, Linux S.155) is GONE.  Owner, 13 Nov 2026:
    "should we always install remote ssh admin off and then the admin has to turn it on, preventing the need to enter that password
    during install or even ask about remote ssh admin.  It's just an available feature that can be turned on."  On Windows the page
    forced SDSYS's Windows password into the install (only SDSYS, or a caller giving its password, can register the broker task that
    runs as SDSYS - measured, RELEASE_1.1 280).  Remote administration is delivered off and opened with REMOTE.SDSYS ON at SDSYS's
    console; the uninstaller still removes it (RemoveRemoteAdmin). }
end;

{ 09 Oct 26 - RELEASE_1.1 131.  Is Python to be installed?  The tasks-page box (a first install, or
  /TASKS=installpython on a silent run) or, on a true upgrade, the box on PythonPage.  The page cannot
  be ticked unless PythonExeOffered, so the answer cannot say yes for an installer that is not there.
  30 Nov 26 - S.316 ("on all three follow linux core"): no box and no page any more; the answer is PythonExeOffered itself -
  python.org's installer is beside this one and no all-users 64-bit 3.13+ is registered. }
function PythonChosen: Boolean;
begin
  Result := PythonExeOffered;
end;

(* 31 Aug 26 - AND THE READY PAGE HAD TO GO WITH IT.  PRE_RELEASE_FIXES 88.

   ***SKIPPING THE TASKS PAGE LEFT THE TASKS SELECTED, AND "Ready to Install"
   LISTS SELECTED TASKS.***  So an upgrade showed a memo promising to add SD to
   the PATH, open port 22 and provide the API - four things the gates above
   make certain it will NOT do.  The owner ran it and said the page "talks
   about additional tasks, but doesn't really explain anything.  Not sure why
   it is there."  He was being generous: it was not merely unexplained, it was
   FALSE, and it is 5.21's rule showing up one page later - a control, or here
   a promise, that cannot act.

   THE TASK MEMO IS DROPPED RATHER THAN THE TASKS DESELECTED.  Deselecting
   would empty the memo too, and would even make the five gates redundant - but
   it works by reaching into the wizard's state to fix a display problem, and
   anything reading WizardIsTaskSelected afterwards would get an answer the
   reader never gave.  The gates say what happens; this says what happens.  Two
   statements of the same fact are better than one statement and one silence.

   A FIRST INSTALL IS UNTOUCHED, deliberately: there the task list is accurate,
   it is the only summary of what was chosen, and Inno's default assembly is
   what every other page on that path was written against. *)
function UpdateReadyMemo(Space, NewLine, MemoUserInfoInfo, MemoDirInfo,
  MemoTypeInfo, MemoComponentsInfo, MemoGroupInfo, MemoTasksInfo: String): String;
begin
  if not TrueUpgrade then
  begin
    { ***ALL SIX, IN INNO'S ORDER, AND NOT JUST THE TWO THIS INSTALLER HAPPENS
      TO USE.***  Defining this function REPLACES the default assembly
      outright, so naming only Dir and Tasks would silently drop anything a
      later [Components] or [Types] section produced - a regression nobody
      would see, because it removes information rather than adding it.  Written
      to reproduce the default exactly. }
    Result := '';
    if MemoUserInfoInfo   <> '' then Result := Result + MemoUserInfoInfo   + NewLine + NewLine;
    if MemoDirInfo        <> '' then Result := Result + MemoDirInfo        + NewLine + NewLine;
    if MemoTypeInfo       <> '' then Result := Result + MemoTypeInfo       + NewLine + NewLine;
    if MemoComponentsInfo <> '' then Result := Result + MemoComponentsInfo + NewLine + NewLine;
    if MemoGroupInfo      <> '' then Result := Result + MemoGroupInfo      + NewLine + NewLine;
    if MemoTasksInfo      <> '' then Result := Result + MemoTasksInfo      + NewLine + NewLine;
    { 06 Oct 26 - the download warning (owner), only when the server will be downloaded. }
    if SshWillDownload then
      Result := Result + 'The OpenSSH server will be downloaded from Windows Update.' + NewLine +
                Space + 'This can take up to 30 minutes.' + NewLine + NewLine;
    Exit;
  end;

  Result :=
    'Upgrading the SD Core already installed on this computer.' + NewLine + NewLine +
    Space + 'The program files are replaced.' + NewLine +
    Space + 'Your database, accounts and settings are kept.';
  { 09 Oct 26 - RELEASE_1.1 131: only when the box on PythonPage was ticked. }
  if PythonChosen then
    Result := Result + NewLine + NewLine + Space + 'Python is installed for all users.';
end;

function SshServerAbsent: Boolean;
begin
  Result := SshWasAbsent;
end;


{ 30 Aug 26 - THE THREE ANSWERS THE ssh BOXES PRODUCE.  PRE_RELEASE_FIXES 67
  and 76.  They exist so that no other part of this file has to know that one
  reader-facing question is spelled with four [Tasks] entries. }

{ 30 Aug 26 - DOES THIS INSTALL PROVIDE THE API AT ALL?  PRE_RELEASE_FIXES 75.
  One box, two consequences, and they must not drift apart: it picks which
  sd.conf is installed ([Files]) and therefore whether SD opens a listener, and
  it is what ApplyApiFirewall then follows.  A single function so that both read
  the same answer. }
function ApiWanted: Boolean;
begin
  Result := WizardIsTaskSelected('apiremote');
end;

(* 02 Sep 26 - CAN THE API BOX ACT AT ALL?  PRE_RELEASE_FIXES 89, Defect A.
   Owner's ruling, 2 Sep 2026: hide it when it cannot, which is the shape
   sshserver already uses to hide on a machine that has a server.

   ***THE HONEST TEST IS sd.conf's EXISTENCE, NOT THE PATH THAT LED HERE.***
   The [Files] pair that writes sd.conf is onlyifdoesntexist on BOTH arms, so
   the box can move the listener only when there is no sd.conf to preserve.
   Asking that directly is narrower than asking "is this an upgrade", and it
   stays true however the tree came to be here.

   THE PATH IT WAS FILED FOR: uninstall then reinstall with the database KEPT.
   The uninstall key is gone, so SdWasInstalled and TrueUpgrade are both false
   and the tasks page IS shown - while the data tree is present, so sd.conf is
   preserved and ticking "Provide the SD Core API" opened no socket. *)
{ 03 Sep 26 - PRE_RELEASE_FIXES 146.  READS THE SAMPLE, NEVER THE FILE.

  This used to be a live FileExists, and because the installer writes sd.conf
  itself the same call answered TRUE at the tasks page and FALSE at
  ssPostInstall - offering the box and then disabling the action it gates.
  ApiConfWasAbsent is taken once in InitializeSetup; see its declaration. }
function ApiConfAbsent: Boolean;
begin
  Result := ApiConfWasAbsent;
end;

{ 14 Nov 26 - RELEASE_1.1 283 (Linux 58e60670; owner 14 Nov: "those questions should not be asked during an upgrade if the config
  file has been saved.  If closed they stay closed, if open they stay open"; Linux, same day: "kept configuration: nothing is closed,
  nothing is opened, nothing is asked").  AN INSTALL OVER A KEPT sd.conf WHEN SD WAS UNINSTALLED: not a true upgrade (the uninstall
  key is gone, so the tasks page is shown) but not a fresh install either.  The API box is already hidden there (ApiConfAbsent);
  this is the same for the ssh ACCESS questions - "let other computers connect over ssh" in its three forms.  THE SERVER BOX
  ("Install the OpenSSH server") IS NOT AN ACCESS QUESTION and stays, and so does the sshd_config confinement, which the uninstaller
  took away and the install must put back.  A HIDDEN TASK READS AS UNSELECTED, so hiding without gating the action would CLOSE an
  open port: the call site of ApplySshFirewall carries the gate (SshScopeKept). }
function KeptConfReinstall: Boolean;
begin
  Result := (not TrueUpgrade) and (not ApiConfAbsent);
end;

{ The ssh firewall rule is left exactly as the machine has it: a true upgrade, or a kept-configuration reinstall over an ssh
  server SD did not just install.  (A server this install adds is still scoped, to this computer only, as a fresh one is.) }
function SshScopeKept: Boolean;
begin
  Result := TrueUpgrade or (KeptConfReinstall and (not SshWasAbsent));
end;

(* WILL THERE BE AN API LISTENER WHEN THIS INSTALL FINISHES?

   ***THIS EXISTS BECAUSE HIDING THE BOX WOULD OTHERWISE HAVE MADE THE CLOSING
   REPORT LIE, AND IN THE DANGEROUS DIRECTION.***  Three places read ApiWanted
   as "is there an API" - two "no ssh server" paragraphs and the account
   summary - and a hidden task reads as NOT selected.  On a preserved tree
   whose sd.conf runs the API, the account summary would have stated
   "Nothing can reach this account from another machine", which is a false
   claim of isolation.  Fixing Defect A without this would have replaced an
   inert tickbox with a wrong security sentence: a worse bargain.

   IT READS THE FILE RATHER THAN GUESSING FROM THE PATH.  stage.py ships two
   variants and says which is which in as many words - "full (APIPORT=4247) and
   stand-alone (APIPORT unset)" - so an ACTIVE APIPORT line is the honest test,
   and a commented or valueless one is not a listener.  Where there is no
   sd.conf to read, the box is the only answer there is, and it is offered.

   02 Oct 26 - RELEASE_1.1 117 item 5.  APIPORT IS AN ON/OFF SWITCH NOW, and
   the test is config.c's: a number above zero is ON, zero is OFF.  This used
   to call any non-empty value a listener, so "APIPORT=0" made the closing
   report say the API was on when SD would not open a socket. *)
function ApiConfHasListener: Boolean;
var
  Lines: TArrayOfString;
  I, Eq: Integer;
  L: String;
begin
  Result := False;
  if not LoadStringsFromFile(ExpandConstant('{#DataDir}\sd.conf'), Lines) then
    Exit;
  for I := 0 to GetArrayLength(Lines) - 1 do
  begin
    L := Trim(Lines[I]);
    if L <> '' then
    begin
      if (Copy(L, 1, 1) <> '#') and (Copy(L, 1, 1) <> ';') then
      begin
        if Pos('APIPORT', Uppercase(L)) = 1 then
        begin
          Eq := Pos('=', L);
          if Eq > 0 then
          begin
            Result := StrToIntDef(Trim(Copy(L, Eq + 1, Length(L))), 0) > 0;
            Exit;
          end;
        end;
      end;
    end;
  end;
end;

function ApiListenerAfterwards: Boolean;
begin
  if ApiConfAbsent then
    Result := ApiWanted
  else
    Result := ApiConfHasListener;
end;

{ 8 Nov 26 - RELEASE_1.1 197, from Linux 843344ba (S.87 batch 15) and its installer's
  RETIRED-CONF block.  PARAMETERS SD NO LONGER HAS ARE TAKEN OUT OF A KEPT sd.conf.
  config.c refuses an unrecognised parameter and SD then does not start, and sd.conf
  is onlyifdoesntexist, so an upgrade keeps a file written while a parameter existed.
  Only a line that BEGINS with the exact name and an equals sign is removed (a comment,
  or another name that merely starts the same way, is left alone) - Linux's rule.  The
  list is the parameters config.c no longer reads; test-retiredconf-units holds it to
  config.c.  Run at ssInstall: before the file copy and before every [Run] entry, any
  of which may start SD.  The file is rewritten only when a line goes, and what went is
  written to the setup log, not to a screen. }
function RetiredConfNames: String;
begin
  Result := 'INVCASE CODEPAGE EXCLREM RINGWAIT TXCHAR APILOGIN CREATUSR JNLDIR JNLMODE GDI FIXUSERS PORTMAP FILERULE';
end;

function IsRetiredConfLine(L: String): Boolean;
var
  Eq: Integer;
  K: String;
begin
  Result := False;
  Eq := Pos('=', L);
  if Eq < 2 then
    Exit;
  K := Copy(L, 1, Eq - 1);
  if Pos(' ', K) > 0 then
    Exit;
  Result := Pos(' ' + K + ' ', ' ' + RetiredConfNames + ' ') > 0;
end;

procedure RemoveRetiredConf;
var
  Lines, Kept: TArrayOfString;
  I, N: Integer;
  Conf, Removed: String;
begin
  Conf := ExpandConstant('{#DataDir}\sd.conf');
  if not LoadStringsFromFile(Conf, Lines) then
    Exit;
  SetArrayLength(Kept, GetArrayLength(Lines));
  N := 0;
  Removed := '';
  for I := 0 to GetArrayLength(Lines) - 1 do
  begin
    if IsRetiredConfLine(Lines[I]) then
      Removed := Removed + ' ' + Copy(Lines[I], 1, Pos('=', Lines[I]) - 1)
    else
    begin
      Kept[N] := Lines[I];
      N := N + 1;
    end;
  end;
  if Removed = '' then
    Exit;
  SetArrayLength(Kept, N);
  if SaveStringsToFile(Conf, Kept, False) then
    Log('RetiredConf: removed from sd.conf:' + Removed)
  else
    Log('RetiredConf: COULD NOT rewrite sd.conf, which still names:' + Removed);
end;

{ 21 Nov 26 - UpgradeScreenTheme (17 Nov, P-4944, Linux S.172: a kept sd.conf with no SCREENTHEME line got paper, and a kept
  SCREENTHEME=blue was changed to paper once) IS REMOVED.  The owner, chat 21 Nov 2026, asked whether that one-time change should
  stand as an exception to "put back exactly as it was": "Each user can change their theme, I would think they would get their
  existing theme back."  So a kept sd.conf's SCREENTHEME is left exactly as it is, and a kept file with no line stays as it was
  (the library's own default, mono).  The delivered paper is the shipped sd.conf's, which only a FRESH install writes. }

{ 30 Aug 26 - MAY OTHER COMPUTERS REACH IT?  PRE_RELEASE_FIXES 75.

  SEPARATE FROM ApiWanted ON PURPOSE, and the two answer different questions:
  ApiWanted decides whether SD opens a socket at all (which sd.conf is
  installed), this decides only the FIREWALL SCOPE of a socket that exists.
  Collapsing them is what cost the local-only state in the first place.

  NO PARENT TEST HERE.  Inno unchecks a child whose parent is unchecked, so
  this cannot be true while ApiWanted is false - and re-deriving the parent
  would be a second opinion that could disagree with the wizard the user
  actually saw. }
function ApiNetworkWanted: Boolean;
begin
  Result := WizardIsTaskSelected('apiremote\apinetwork');
end;

{ Was the rule already open when we arrived?  Only meaningful when a server was
  already here - see the variable's own comment. }
function SshCurrentlyOpen: Boolean;
begin
  Result := SshRuleWasOpen;
end;

{ ***DOES THIS MACHINE END THE INSTALL WITH AN ssh SERVER?***  Either it already
  had one, or the reader ticked the box to install one.  This is what the
  capability install is gated on now, and it is the owner's ruling of 30 Aug
  2026 replacing "install it whenever it is absent": PRE_RELEASE 67's complaint
  was that declining ssh still installed the server, because the install step
  tested SshServerAbsent and never tested the box at all. }
function SshServerWanted: Boolean;
begin
  Result := WizardIsTaskSelected('sshserver');
end;

function SshServerPresentAfterwards: Boolean;
begin
  Result := (not SshWasAbsent) or SshServerWanted;
end;

{ ***MAY OTHER COMPUTERS REACH IT?***  Two entries can carry this answer (three
  until 30 Nov 26, S.316: sshremoteshut and sshremoteopen became sshremotepresent) and
  exactly one of them can be visible on any given run, because their Checks
  partition on SshServerAbsent.  ORed rather than
  chosen by re-testing those conditions here: re-deriving which box SHOULD have
  been shown would be a second copy of the partition, and the two copies would
  drift.  Asking all three asks the wizard what it actually displayed.

  AND IT CANNOT BE TRUE WITHOUT A SERVER.  sshserver\sshremote is a child task,
  so Inno unchecks it whenever its parent is unchecked - which is the whole of
  "allowing remote access should not be an option if they choose not to install
  the ssh server".  The AND below is belt to that brace, and it is cheap: it
  makes the property hold even if somebody later flattens the child. }
function SshRemoteWanted: Boolean;
begin
  Result := (WizardIsTaskSelected('sshserver\sshremote') or
             WizardIsTaskSelected('sshremotepresent'))
            and SshServerPresentAfterwards;
end;

{ Registered by the OpenSSH capability, not by us.  Its absence just after an
  install is what "a restart is outstanding" looks like from here - measured
  14 Aug 2026, when Add-WindowsCapability completed and the service did not
  exist until after a reboot.  Read from the registry rather than by shelling
  out to sc.exe: it is the same fact, and it costs nothing. }
function SshServiceRegistered: Boolean;
begin
  Result := RegKeyExists(HKEY_LOCAL_MACHINE, 'SYSTEM\CurrentControlSet\Services\sshd');
end;

{ 03 Dec 26 - RELEASE_1.1 439: A MARKER THAT THIS INSTALLER PUT THE OpenSSH SERVER HERE - HKLM64 SOFTWARE\SD, SshInstalledBySd = 1.
  ssh-firewall.ps1 reads it to decide whether it may bind sshd to loopback: SD reconfigures only a server it installed (5.9), and
  SshWasAbsent is sampled per run, so a later run of this installer, or remote.ssh, cannot tell otherwise.  Written only when the
  server was absent as we arrived, the box asked for one, this is not a true upgrade (the install-ssh.ps1 [Run] entries' own Check)
  and sshd.exe is there now - at ssPostInstall, which is after the [Run] section.  NEVER written for a server that was already here,
  and never cleared by an install: a reinstall over the server SD put here finds it present and leaves the earlier marker standing.
  NOT REMOVED AT UNINSTALL: SD's uninstaller never removes the OpenSSH server (the capability stays; see CurUninstallStepChanged), so
  the server the marker describes is still the one SD installed.  HKLM64, writable by an administrator only, as ApiNoteKey. }
procedure NoteSshInstalledBySd;
begin
  if SshWasAbsent and SshServerWanted and (not TrueUpgrade) and SshdInstalled then
  begin
    if RegWriteStringValue(HKLM64, 'SOFTWARE\SD', 'SshInstalledBySd', '1') then
      Log('SD: OpenSSH Server installed by this installer; SshInstalledBySd=1 written.')
    else
      Log('SD: OpenSSH Server installed by this installer; SshInstalledBySd could NOT be written.');
  end
  else
    Log('SD: SshInstalledBySd not written (server already here=' + IntToStr(Ord(not SshWasAbsent)) + ', box=' +
        IntToStr(Ord(SshServerWanted)) + ', true upgrade=' + IntToStr(Ord(TrueUpgrade)) + ', sshd.exe now=' + IntToStr(Ord(SshdInstalled)) + ').');
end;

(* THERE IS NO "Before you install" PAGE, AND NO MODE PAGE.  Two removals, kept
   as one gravestone because a reader arriving here looks for both.

   20 Sep 26 - THE "Before you install" PAGE (a memo listing every change Setup
   makes to Windows, and the ssh and API consequences) WAS DELETED ON THE OWNER'S
   INSTRUCTION: "The whole Before you install page should be deleted."  It had
   already been cut to a list that day ("too verbose"), and its last paragraph -
   that SD Core users can read each other's files - was false: each account
   directory has been locked to its own sdu_ group since the "B work" (see
   secure-account-dirs.ps1).  The page's history is in HISTORY.md and
   PRE_RELEASE_FIXES 39, 67, 74, 75 and 141; the lesson from all of them is that a
   page which describes behaviour is where a claim quietly goes false.

   30 Aug 26 - THE MODE PAGE, AND WITH IT ModePage, FullRadio, StandaloneRadio,
   ModeMemo, StandaloneChosen, StandaloneWasMarked, WriteStandaloneMarker and the
   '$standalone' marker.  PRE_RELEASE_FIXES 75, the owner's ruling: "we should
   remove the standalone option - if the user does a full install and leaves both
   ssh and api unchecked, there will be no ssh server install and is basically
   the same as a standalone install."  Its three differences are answered
   elsewhere: the sshserver box gates the capability install (PRE_RELEASE 67),
   CREATE.ACCOUNT's blanket refusal 10100 is gone from CREATEA, and the apiremote
   box picks between the two sd.conf variants.  ONE WRINKLE: sd.conf is
   onlyifdoesntexist, so a reinstall does NOT turn APIPORT back on by itself.
   ShouldSkipPage went with it - it existed only to hide the mode page on an
   upgrade.  Recorded in PRE_RELEASE 75. *)

{ Where the installer keeps what an uninstall noted for the reinstall that follows it: the API's open rule (RELEASE_1.1 283), remote
  administration (369) and the PATH box (371).  HKLM64, which only an administrator can write; the long reason is at ApiNoteSaysOpen. }
function ApiNoteKey: String;
begin
  Result := 'SOFTWARE\SD\SetupNotes';
end;

{ 21 Nov 26 - RELEASE_1.1 371, the owner's rule "a Keep must restore the system exactly": the PATH box.  An uninstall always takes SD's
  folder off the system PATH (RemoveFromPath), so a reinstall that kept the database asked the box again, ticked, and an administrator
  who had left SD off the PATH got it on unless he unticked it again.  The uninstall now notes the one case that differs from the
  box's default (SD's folder was NOT on PATH: the word off, SavePathNote) and this wizard unticks the box to match.  The box is still
  shown, so the administrator can change his mind.  Only the word off does anything; the note is spent by any install.
  30 Nov 26 - S.316: no box any more; the [Registry] PATH entry's Check reads this, so the word off keeps SD off the PATH
  (append.sd.path on puts it back). }
function PathNoteSaysOff: Boolean;
var
  V: String;
begin
  Result := RegQueryStringValue(HKLM64, ApiNoteKey, 'Path', V) and (V = 'off');
end;

procedure PathNoteClear;
begin
  RegDeleteValue(HKLM64, ApiNoteKey, 'Path');
end;

procedure InitializeWizard;
begin
  { 21 Nov 26 - RELEASE_1.1 371: the PATH box is NOT unticked here.  Measured on VM sit12: the uninstall had written Path=off and the
    reinstall's box still started ticked, because Inno fills the task list after InitializeWizard has returned, so a WizardSelectTasks
    call made here changes nothing.  It is made in CurPageChanged, at wpSelectTasks, where the list exists. }

  { 1 Sep 26 - MORE AIR BETWEEN THE TASKS.  Owner, looking at the wizard: the
    rows ran together, worst where the wrapped ssh label met its child box.  A
    taller minimum row height separates them; taken from the control's own value
    and nudged with ScaleY so it is right at any DPI, and set ONCE here rather
    than in CurPageChanged so revisiting the page does not keep adding to it. }
  WizardForm.TasksList.MinItemHeight := WizardForm.TasksList.MinItemHeight + ScaleY(6);

  { 09 Oct 26 - RELEASE_1.1 131: the upgrade's one Python question was created here.  30 Nov 26 - S.316: gone; Python
    is installed with no question whenever PythonExeOffered (PythonChosen). }
end;

{ ---------------------------------------------------------------------------
  Install
  --------------------------------------------------------------------------- }

{ 15 Nov 26 - RELEASE_1.1 321 (VM, measured by vm-321-check): A FINISHED SD WINDOW OUTLIVES sd -stop.  When a session ends with an
  error, SD's window host (win32vt.c own_window, itself sd.exe) waits at "SD stopped ... Press Enter to close this window" with the
  runtime's DLLs loaded.  No SD session list holds it, so sd -stop cannot end it, and the upgrade met Inno's files-in-use page naming
  cygsodium-26.dll until the owner signed SDSYS out.  Called only AFTER sd -stop: SD is down by then, so what is left of the program folder's
  own sd.exe is such a window and closing it loses nothing.  The same step is in [UninstallRun] after StopSD.  Returns PowerShell's exit. }
function CloseLeftoverSdWindows: Integer;
var
  Bin, Params: String;
begin
  Bin := ExpandConstant('{app}\usr\bin');
  StringChangeEx(Bin, '''', '''''', True);
  Params := '-NoProfile -NonInteractive -Command "Get-Process -Name sd -ErrorAction SilentlyContinue | ' +
            'Where-Object { $_.Path -like ''' + Bin + '\*'' } | ' +
            'ForEach-Object { Stop-Process -Id $_.Id -Force; Wait-Process -Id $_.Id -Timeout 5 -ErrorAction SilentlyContinue }"';
  if not Exec(ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe'), Params, '', SW_HIDE, ewWaitUntilTerminated, Result) then
    Result := -1;
  Log('SD: leftover SD windows closed after sd -stop, exit ' + IntToStr(Result));
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  Exe: String;
  Code: Integer;
begin
  Result := '';
  NeedsRestart := False;

  { An upgrade replaces sd.exe and the MSYS2 DLLs.  A running server holds them
    open, and a half-replaced runtime is a worse outcome than a failed install. }
  Exe := ExpandConstant('{app}\usr\bin\sd.exe');
  if FileExists(Exe) then
  begin
    Exec(Exe, '-stop', '', SW_HIDE, ewWaitUntilTerminated, Code);
    CloseLeftoverSdWindows;
  end;

  { 15 Nov 26 - RELEASE_1.1 321 (VM round 2): THE AI HELPER SERVICE TOO.  sd-ai.exe runs from the program folder's lib\sd-ai, so a reinstall over a
    running install met Inno's "applications are using files" page naming the SD Core AI helper.  Stopped here, before that check;
    install-aihelper.ps1 starts it again once the files are in place (as the SD service is started again).  Stop-Service waits for the
    stop; no service (a first install) is not an error. }
  Exec(ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe'),
       '-NoProfile -NonInteractive -Command "Stop-Service -Name ''sd-ai'' -Force -ErrorAction SilentlyContinue"',
       '', SW_HIDE, ewWaitUntilTerminated, Code);
end;

{ Deny the sdsshonly group the console and Remote Desktop, and return what to
  tell the user if it did not happen.  PROJECT_STATUS.md 5.6.2, 7 step 3.

  MOVED OUT OF [Run] 17 Aug 2026, WHICH IS THE WHOLE OF THIS CHANGE.  The
  script was always correct - it checks every NTSTATUS and throws, so its exit
  code means something - but a [Run] entry discards the exit code, so the one
  thing this step could not do was report having failed.  sd.iss carried a
  comment claiming CurStepChanged checked it; that claim was corrected in place
  on 16 Aug 2026 and the check itself is what this supplies.

  WHAT IT COSTS WHEN IT FAILS, and why it is worth a paragraph in the closing
  box: an account in sdsshonly on a machine where the deny rights never landed
  is NOT confined to ssh at all.  It can sign in at the console like anyone
  else.  That is a quiet weakening rather than a broken install - which is
  precisely why nobody would notice it, and why it must say so out loud.

  NOT FATAL, on the same reasoning as the OpenSSH step: a machine where user
  rights cannot be set should still get a working SD with the restriction
  absent, rather than a failed install.

  THE READ-BACK LIVES IN verify-sshonly.ps1, NOT HERE.  Confirming the rights
  are present afterwards needs LsaEnumerateAccountRights, and that script
  already dumps and checks them - so repeating it here would be a second
  implementation of the same assertion, to be kept in step with the first. }
function ApplyDenyLogon: String;
var
  Code: Integer;
  Ps, Script: String;
begin
  Result := '';
  Ps := ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe');
  Script := ExpandConstant('{app}\deny-logon.ps1');

  if not Exec(Ps, '-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' +
                  Script + '" sdsshonly',
              '', SW_HIDE, ewWaitUntilTerminated, Code) then
    Code := -1;

  if Code = 0 then
    Exit;

  Result := 'SD Core accounts were NOT confined to ssh (code ' + IntToStr(Code) + '). ' +
            'Run from an ELEVATED PowerShell prompt:' + #13#10#13#10 +
            '    powershell -ExecutionPolicy Bypass -File "' + Script + '" sdsshonly' + #13#10#13#10;
end;

{ Create sdssh and sdapi - the two groups that say which REMOTE route an
  account may use - and seed sdssh from sdusers.  21 Aug 2026.

  IT MUST RUN BEFORE ApplyAllowGroups AND THAT IS NOT A PREFERENCE.  From this
  release sshd's AllowGroups names sdssh instead of sdusers.  On a machine that
  already has SD, every account is in sdusers and none is in sdssh - so if the
  AllowGroups line is written first, sshd is restarted pointing at a group with
  nobody in it and EVERY EXISTING ACCOUNT LOSES ssh at that instant.  The
  seeding in the script is what makes the change invisible to a working
  deployment; the ordering here is what lets the seeding happen in time.

  NOT IN [Run] BESIDE sdsshonly, for a reason worth keeping: the script seeds
  only the group IT created, because "was this group here a moment ago" is the
  only honest test for "does this installation predate the split".  Creating it
  in [Run] would answer that question wrongly - the script would find the group
  present, decline to seed, and produce exactly the empty-AllowGroups lockout
  above.

  NOT FATAL, like the two ssh steps below.  A failure leaves ssh restricted to
  whoever is in sdssh, which the script prints, and the recovery is one
  net localgroup command that it also prints. }
function SyncRouteGroups: String;
var
  Code: Integer;
  Ps, Script, Args: String;
begin
  Result := '';
  Ps := ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe');
  Script := ExpandConstant('{app}\sync-route-groups.ps1');
  { 18 Nov 26 - four-version audit round 2 (Linux's mail 2026-11-18T0220, item 1): ON A FIRST INSTALL sdssh IS MADE EMPTY.
    the Run section has just put the installing user in sdusers, so the seed would have delivered that user with ssh on, unasked;
    Linux Core makes sdssh empty.  DataTreeWasAbsent (sampled in InitializeSetup, before any file was written) is the
    marker that predates this run.  An upgrade from before the route split still seeds, and keeps the ssh it had. }
  Args := '-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' + Script + '"';
  if DataTreeWasAbsent then
    Args := Args + ' -FirstInstall';

  if not Exec(Ps, Args, '', SW_HIDE, ewWaitUntilTerminated, Code) then
    Code := -1;

  if Code = 0 then
    Exit;

  Result := 'The ssh and API access groups were NOT set up (code ' + IntToStr(Code) + '). ' +
            'Run from an ELEVATED PowerShell prompt:' + #13#10#13#10 +
            '    powershell -ExecutionPolicy Bypass -File "' + Script + '"' + #13#10#13#10;
end;

{ Applies the AllowGroups block and returns what to tell the user, or '' if the
  task was not selected.  PROJECT_STATUS.md 5.6.2.

  RUN FROM [Code] AND NOT AS A [Run] ENTRY, because the exit code is the whole
  point.  allow-ssh-groups.ps1 has THREE outcomes, not two, and the middle one
  is the likely one on a fresh machine: 2 means "refused, and here is why" -
  usually that OpenSSH needs a restart before sshd has ever run, so there is no
  sshd_config to edit yet.  A [Run] entry would discard that and the user would
  tick a box and silently get nothing, which is exactly the failure the OpenSSH
  step made for its whole life.

  It runs even in a silent install; only the reporting is skipped. }
{ 30 Nov 26 - RELEASE_1.1 411: an upgrade's one change to sshd_config.  allow-ssh-groups.ps1 -RepairForceCommand rewrites only
  the ForceCommand lines that run SD inside SD's two fences into the form any ssh shell can run (the 8.3 short path), checks with
  sshd -T, puts the original back if sshd refuses, and restarts sshd only if a line changed.  '' when done or nothing to do; a
  failure says what to run. }
function RepairForceCommand: String;
var
  Code: Integer;
  Ps: String;
begin
  Result := '';
  if not FileExists(ExpandConstant('{commonappdata}\ssh\sshd_config')) then
    Exit;
  Ps := ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe');
  if Exec(Ps, '-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' +
              ExpandConstant('{app}\allow-ssh-groups.ps1') + '" -RepairForceCommand' +
              ' -SdExe "' + ExpandConstant('{app}\usr\bin\sd.exe') + '"',
          '', SW_HIDE, ewWaitUntilTerminated, Code) and (Code = 0) then
    Exit;
  Result := 'ssh''s forced command could NOT be updated. Run from an ELEVATED PowerShell prompt:' + #13#10#13#10 +
            '    powershell -ExecutionPolicy Bypass -File "' + ExpandConstant('{app}\allow-ssh-groups.ps1') + '" -RepairForceCommand' + #13#10#13#10;
end;

function ApplyAllowGroups: String;
var
  Code: Integer;
  Ps: String;
begin
  Result := '';
  { PRE_RELEASE_FIXES 133.  Cleared on EVERY entry, not once at start-up: the
    only honest default is "it has not written", and a flag that survived a
    path which exits early below would report a write that did not happen. }
  AllowGroupsWrote := False;

  { 25 Aug 26 - A STAND-ALONE INSTALL DOES NOT TOUCH sshd_config AT ALL, and
    that is the promise the mode page makes in as many words: "no ssh server is
    installed and no ssh configuration is touched ... scp and sftp go on
    working".  Forcing the SD command here is precisely what stops scp working,
    so this is the step that promise is about.

    IT RETURNS '' RATHER THAN A MESSAGE.  There is nothing to report about work
    that was correctly not done; SshReport says the one thing worth saying about
    an install with no ssh server, in one place. }

  { 30 Aug 26 - RE-KEYED FROM StandaloneChosen.  PRE_RELEASE_FIXES 67 and 75.
    The question this asked has not changed - "is there an ssh server here for
    SD to configure?" - only the thing that answers it.  It used to be the mode;
    it is now the machine plus the sshserver box, which is the same question
    asked directly.  With no server there is no sshd_config to write, and
    writing one would be configuring a service that does not exist. }
  if not SshServerPresentAfterwards then
    Exit;
  { 25 Aug 26 - THE TASK GATE IS GONE BECAUSE THE TASK IS GONE.  This used to
    read "if not WizardIsTaskSelected('limitssh') then Exit", and before that
    it named a subtask that no longer existed - a stale name here would have
    read as "the user did not tick it" for ever, silently.  Now there is no
    box to tick: SD's ssh model applies on every install, and the "Before you
    install" page says so instead of a checkbox implying a choice.

    WHAT USED TO CARRY 5.9 HERE, AND WHAT CARRIES IT NOW.  The default-ticked
    box was the user's way to decline on a machine whose ssh server SD did not
    install.  InitializeSetup now REFUSES that machine outright
    (ssh-preflight.ps1), so it never reaches this line, and the only machine
    that does is one whose ssh server SD installed and nobody else has
    configured.  allow-ssh-groups.ps1's second refusal stays as a backstop for
    hand-running the script; it is no longer the thing standing between SD and
    somebody else's sshd_config, because that machine is turned away earlier. }

  Ps := ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe');
  if not Exec(Ps, '-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' +
                  ExpandConstant('{app}\allow-ssh-groups.ps1') + '" -Installed' +
                  ' -SdExe "' + ExpandConstant('{app}\usr\bin\sd.exe') + '"',
              '', SW_HIDE, ewWaitUntilTerminated, Code) then
  begin
    Result := 'ssh could NOT be limited to SD Core users: the script did not run.';
    Exit;
  end;

  if Code = 0 then
    { 25 Aug 26 - "Any existing", NOT "The original".  Owner's wording, on
      reading this box during the no-ssh guest run.  "The original" implies the
      reader had an sshd_config of their own, and on the machine this message
      most often appears on there was no ssh server at all ten minutes earlier -
      the file was created by the OpenSSH install, not by them.  "Any existing"
      is true either way. }
    { 1 Sep 26 - "sdssh", NOT "sdusers".  PRE_RELEASE_FIXES 117.  This line said
      sdusers and had done since before 21 Aug 2026, when allow-ssh-groups.ps1
      was deliberately changed the other way: :130 writes @('sdssh', admins)
      under a comment at :118 reading "sdssh, NOT sdusers".  The message was
      left behind by that change, and read back off the guest on 1 Sep the live
      file says AllowGroups sdssh VIRTUAL\sdssh Administrators VIRTUAL\...
      IT MATTERED MORE THAN A NAME.  The 21 Aug ruling split "may read SD's
      files" from "may ssh into this machine" so ssh could be withdrawn without
      taking the database away - create.account joins both, modify.account
      <account> no.ssh removes only sdssh.  Naming sdusers here re-welds them,
      and since EVERY SD account is in sdusers a reader who believed it would
      both over-read who can reach the machine and add the wrong group when
      granting access. }
    { PRE_RELEASE_FIXES 133 - THIS IS THE ONE BRANCH THAT WROTE.  Code 0 is the
      only outcome where allow-ssh-groups.ps1 edited sshd_config and restarted
      sshd; code 2 explicitly changed nothing, and the else branch failed and
      left the file as it was.  So the flag is set HERE and nowhere else.
      THE begin/end IS LOAD-BEARING: this arm was a single statement and the
      else-chain below binds to it, so a second statement without the block is
      a compile error - caught by check-iss.ps1 rather than by a cycle. }
  begin
    AllowGroupsWrote := True;
    { 18 Sep 26 - RELEASE_1.1 64.  The administrators clause left this string
      with the tiers: AllowGroups names sdssh and nothing else, and ssh
      admission is the account's own grant.  The first clause is a registered
      replacement in test-retired-wording-units.ps1 (Ref 117), kept word for
      word; only the tail changed. }
    Result := 'ssh is now limited to members of "sdssh", and port forwarding is off. ' +
              'Any existing sshd_config was kept as sshd_config.before-sd.';
  end
  else if Code = 2 then
    { The common case on a machine that has just been told to restart: sshd
      writes its config on first start, so there is nothing to edit yet. }
    Result := 'ssh was NOT limited. Restart, then run from an ELEVATED PowerShell prompt:' + #13#10#13#10 +
              '    powershell -ExecutionPolicy Bypass -File "' + ExpandConstant('{app}\allow-ssh-groups.ps1') + '" -Installed'
  else
    Result := 'Limiting ssh FAILED. Run from an ELEVATED PowerShell prompt to see why:' + #13#10#13#10 +
              '    powershell -ExecutionPolicy Bypass -File "' + ExpandConstant('{app}\allow-ssh-groups.ps1') + '" -Installed';
end;

{ Scope the OpenSSH firewall rule to match the checkbox, and return what to tell
  the user.  PROJECT_STATUS.md 5.9.

  ONLY IF SD INSTALLED THE SERVER.  The rule belongs to the ssh server, and "we
  do not touch an ssh server we did not install" covers its firewall rule as
  squarely as it covers sshd_config - restricting the rule of a server that
  predates SD would break somebody's remote access just as thoroughly as
  editing their config would.  SshWasAbsent, not SshServerAbsent evaluated now,
  which by this point answers False on every machine.

  RUN FROM [Code] LIKE ApplyAllowGroups AND FOR THE SAME REASON: the exit code
  distinguishes three outcomes and the middle one is likely on a fresh machine.
  It is also fast, so it needs no StatusMsg - which is what kept the OpenSSH
  install itself in [Run]. }
{ 03 Dec 26 - RELEASE_1.1 453, as Linux S.334: ssh-firewall.ps1 -Open exits 3 when the rule is open but sshd listens on this
  computer only by a ListenAddress of its own; that is NOT ENABLED, never "other computers CAN now connect".  The repair
  commands below name the switch that was asked for (-Open or -Restrict), not always -Restrict. }
function ApplySshFirewall: String;
var
  Code: Integer;
  Ps, Args, Again: String;
  Wanted: Boolean;
begin
  Result := '';

  { 30 Aug 26 - THERE IS NOTHING TO SCOPE IF THERE IS NO SERVER.
    PRE_RELEASE_FIXES 67.  The reader can now decline the capability, and on
    that install port 22 belongs to nobody: writing a rule for a service that
    does not exist would be the same lie in the other direction. }
  if not SshServerPresentAfterwards then
    Exit;

  { 30 Nov 26 - S.316, THE OWNER: "on all three follow linux core".  A SERVER SD DID NOT INSTALL IS NEVER RESTRICTED: with
    one already here and its box (sshremotepresent, unticked by default) left unticked, nothing is run and the server and
    its firewall rule stay exactly as they were, open or local - Linux Core's Enter.  Ticked, it is opened below (-Open).
    This narrows PRE_RELEASE 76 (below): the choice offered for a present server is now only to open it. }
  if (not SshWasAbsent) and (not SshRemoteWanted) then
  begin
    Result := 'The ssh server that was already installed is left as it was.' + #13#10#13#10;
    Exit;
  end;

  { 30 Aug 26 - AND THE "not SshWasAbsent" EXIT IS GONE, WHICH IS THE WHOLE OF
    PRE_RELEASE_FIXES 76.  It used to return here whenever the machine already
    had a server, so on a reinstall - or on any machine with ssh already on it -
    the installer asked nothing and set nothing, and whatever scope the rule
    happened to carry simply persisted.  The owner's ruling of 30 Aug 2026 is
    that the choice must be offered in that case too:

      "if an ssh server is installed, the user should have a separate choice to
       allow remote access."

    ***5.9 IS NARROWED, NOT ABANDONED, AND THE NARROWING IS WHAT MAKES IT SAFE.***
    "We never reconfigure or restart an ssh server we did not install" exists to
    stop SD breaking a server a site runs for its own reasons.  That risk is real
    here - OpenSSH-Server-In-TCP is Windows' shared rule, not one of ours, so
    restricting it would cut off the site's own ssh - and it is answered by the
    DEFAULT rather than by refusing to act: the box is pre-set from the rule's
    current scope (GetSshRuleIsOpen), so an installer who touches nothing changes
    nothing.  A rule that was open stays open; one that was loopback-only stays
    loopback-only.  Only a deliberate click moves it, which is exactly the
    decision 76 said there was no way to make.

    WHAT IS STILL NOT DONE TO A FOREIGN SERVER: its configuration.  sshd_config
    is ApplyAllowGroups' business and it keeps its own rules; this is the
    firewall alone. }

  Wanted := SshRemoteWanted;
  Ps := ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe');
  Args := '-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' +
          ExpandConstant('{app}\ssh-firewall.ps1') + '" -Installed';
  if Wanted then
    Args := Args + ' -Open'
  else
    Args := Args + ' -Restrict';
  if Wanted then
    Again := '-Open'
  else
    Again := '-Restrict';

  if not Exec(Ps, Args, '', SW_HIDE, ewWaitUntilTerminated, Code) then
  begin
    Result := 'Who may reach ssh could NOT be set: the script did not run.' + #13#10#13#10;
    Exit;
  end;

  if Code = 0 then
  begin
    if Wanted then
      Result := 'Other computers CAN now connect to this one over ssh, on every type of network, ' +
                'because you asked for that.' + #13#10#13#10
    else
      Result := 'ssh can be reached from this computer only.' + #13#10#13#10;
  end
  else if (Code = 3) and Wanted then
    Result := 'ssh access for other computers is NOT ENABLED: the ssh server listens on this computer only, ' +
              'by a ListenAddress line in C:\ProgramData\ssh\sshd_config. Remove that line, restart the ssh ' +
              'server, then run remote.ssh on.' + #13#10#13#10
  else if Code = 2 then
    { The likely case when a restart is outstanding: the capability has not
      finished registering its firewall rule, so there is nothing to scope. }
    Result := 'Who may reach ssh has NOT been set yet. Restart, then run from an ' +
              'ELEVATED PowerShell prompt:' + #13#10#13#10 +
              '    powershell -ExecutionPolicy Bypass -File "' + ExpandConstant('{app}') + '\ssh-firewall.ps1" -Installed ' + Again + #13#10#13#10
  else
    Result := 'Setting who may reach ssh FAILED. Run from an ELEVATED PowerShell prompt ' +
              'to see why:' + #13#10#13#10 +
              '    powershell -ExecutionPolicy Bypass -File "' + ExpandConstant('{app}') + '\ssh-firewall.ps1" -Installed ' + Again + #13#10#13#10;
end;

{ WHO MAY REACH THE API PORT.  Owner's decision, 21 Aug 2026: the API is
  reached at the port, not through an ssh tunnel (8, posture B reversed).

  NO SshWasAbsent GUARD, and that is the difference from ApplySshFirewall
  above.  That one refuses unless SD installed the ssh server itself, because
  SD does not reconfigure an ssh server it did not install (5.9) - the rule is
  about somebody else's software.  THIS RULE IS SD'S OWN, for SD's own port,
  created by api-firewall.ps1 and removed by it on uninstall, so there is no
  pre-existing configuration to respect and nothing to refuse.

  NO PORT EITHER, because there is nothing to pass: 01 Oct 26 the API port is
  fixed at 4247 (gplsrc/sddefs.h), the script has no -Port, and APIPORT in
  sd.conf only switches the listener on.  The rule is always for 4247. }
function ApplyApiFirewall: String;
var
  Code: Integer;
  Ps, Args: String;
  Wanted: Boolean;
begin
  Result := '';

  { 25 Aug 26 - NO RULE AT ALL ON A STAND-ALONE INSTALL, not even a -Restrict
    one.  The stand-alone sd.conf carries no APIPORT, so SD binds no socket
    (gplsrc/sdwind.c, open_api_listener: port <= 0 returns "no listener").  A
    firewall rule for a port nothing is listening on would be a rule describing
    a service that does not exist - and the mode page tells the reader there is
    "no rule to open", which has to stay true.

    api-firewall.ps1 -Restrict is NOT harmless-and-tidy here for that reason:
    it would leave behind a rule naming port 4247 that the uninstaller then has
    to remove, on a system that never had the API. }
  { 30 Aug 26 - RE-KEYED FROM StandaloneChosen TO THE API BOX ITSELF, AND THE
    EXIT NOW MEANS THE SAME THING IT ALWAYS DID.  PRE_RELEASE_FIXES 75.  An
    unticked box no longer means "the listener exists but keep others off it";
    it means SD installs the no-listener sd.conf and opens no socket at all, so
    there is again no service for a rule to describe - which is exactly what the
    comment above says about writing one.

    ***THE COST THIS USED TO CARRY IS PAID OFF, 30 Aug 2026 - PRE_RELEASE 75.***
    There used to be a third state - listener up, firewall restricted - which is
    what a local application talking to the API on 127.0.0.1 relied on, and
    collapsing the box to "provide it or do not" took it away: a local-only
    consumer had to tick the box, and ticking it also opened 4243 to the
    network.  The child task apiremote\apinetwork restores it, on the same
    parent/child shape already ruled for ssh.

    THE OWNER'S RULING IS UNTOUCHED.  "The api box unchecked should mean not
    provide the service at all" is still exactly what the Exit below does; what
    changed is only the SCOPE applied when the service IS provided. }
  if not ApiWanted then
    Exit;

  { 30 Aug 26 - THE SCOPE FOLLOWS THE CHILD, NOT THE PARENT, and that one line
    is the whole of 75's fix.  Parent alone -> -Restrict, this computer only.
    Parent and child -> -Open.  It was ApiWanted, which could only ever be true
    here, so the else arm was dead and every install that provided the API
    opened it to the network. }
  Wanted := ApiNetworkWanted;
  Ps := ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe');
  Args := '-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' +
          ExpandConstant('{app}\api-firewall.ps1') + '"';
  if Wanted then
    Args := Args + ' -Open'
  else
    Args := Args + ' -Restrict';

  if not Exec(Ps, Args, '', SW_HIDE, ewWaitUntilTerminated, Code) then
  begin
    Result := 'Who may reach the SD Core API could NOT be set: the script did not run.' + #13#10#13#10;
    Exit;
  end;

  if Code = 0 then
  begin
    if Wanted then
      Result := 'Other computers CAN now reach the SD Core API (port 4247), on every type of network.' + #13#10#13#10
    else
      { 30 Aug 26 - THIS ARM WAS UNREACHABLE UNTIL NOW.  PRE_RELEASE_FIXES 75:
        Wanted was ApiWanted, which is always true by the time we get here, so
        every install that provided the API took the branch above.  It is the
        DEFAULT arm now - parent ticked, child not - so its wording matters.

        AND IT NAMES THE VERB FIRST, not the script.  remote.api shipped with
        entry 78; telling the reader to run a PowerShell file when SD has a
        command for it is exactly the staleness 77 was filed for.  The script
        stays as the second line because remote.api needs SD running and an
        administrator signed in, and this text is read at install time. }
      Result := 'The SD Core API can be reached from this computer only.' + #13#10#13#10;
  end
  else
    Result := 'Setting who may reach the SD Core API FAILED. Run from an ELEVATED ' +
              'PowerShell prompt to see why:' + #13#10#13#10 +
              '    powershell -ExecutionPolicy Bypass -File "' + ExpandConstant('{app}') + '\api-firewall.ps1" -Open' + #13#10#13#10;
end;

{ 01 Oct 26 - AN UPGRADE MOVES THE RULE'S PORT, AND NOTHING ELSE.  The owner
  fixed the API port at 4247 (gplsrc/sddefs.h; it was 4243).  An upgrade keeps
  sd.conf, whose APIPORT line still reads as ON, so the listener moves to 4247
  by itself - and the SD-API-In-TCP rule an earlier build made still names
  4243, so a site that had opened the API to the network would be locked out of
  it by the upgrade.  ApplyApiFirewall cannot be the fix: it chooses a scope,
  and on an upgrade the tasks page was never shown, so any scope it chose would
  be a guess (the reason it does not run here at all).  api-firewall.ps1
  -Retarget changes the one field, checks the scope did not move, and does
  nothing where there is no rule, the rule is already right, or the rule is on
  any port but the old 4243 (an administrator's own, or Solo's).

  RETURNS '' ON SUCCESS AND ON "NOTHING TO DO", which is the common case, so the
  closing page says nothing about it; a failure carries ELEVATED, so
  IsFailureText sends it to the closing box.  The wording follows
  ApplyApiFirewall's. }
function RetargetApiFirewall: String;
var
  Code: Integer;
  Ps, Args: String;
begin
  Result := '';
  Ps := ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe');
  Args := '-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' +
          ExpandConstant('{app}\api-firewall.ps1') + '" -Retarget';
  if not Exec(Ps, Args, '', SW_HIDE, ewWaitUntilTerminated, Code) then
  begin
    Result := 'Moving the SD Core API rule to port 4247 FAILED: the script did not run.' + #13#10#13#10;
    Exit;
  end;
  if Code <> 0 then
    Result := 'Moving the SD Core API rule to port 4247 FAILED. Run from an ELEVATED ' +
              'PowerShell prompt to see why:' + #13#10#13#10 +
              '    powershell -ExecutionPolicy Bypass -File "' + ExpandConstant('{app}') + '\api-firewall.ps1" -Retarget' + #13#10#13#10;
end;

{ 14 Nov 26 - RELEASE_1.1 283 (Linux 58e60670, owner 14 Nov: "If closed they stay closed, if open they stay open").  THE API
  ACROSS AN UNINSTALL THAT KEEPS sd.conf, THEN AN INSTALL.  The uninstaller always removes the API's firewall rule (RemoveApiFirewall:
  removing closes, and it must not open a port on its way out), so an API that had been open to other computers came back blocked:
  the install is neither a true upgrade (the uninstall key is gone) nor a fresh one (sd.conf is there), so no step touched the rule.
  The uninstaller now notes the rule's scope before it goes (SaveApiAccessNote) and this installer puts an OPEN one back.  Only the
  word open does anything: a closed or absent rule stays as the uninstall left it.
  03 Dec 26 - RELEASE_1.1 454: the uninstaller now KEEPS the rule when sd.conf is kept (the owner: Keep keeps every setting), so a
  reinstall usually finds it where it was; an open one is set again in place on its noted types (api-firewall.ps1 updates, never
  remakes), and any other is left alone.  The note is still written, for a rule removed by hand in between.
  WHERE: HKLM64, which only an administrator can write.  A note in the data tree would let any SD user, who may modify everything
  there, open the API by writing one word.  HKLM64 and not HKLM because Setup is a 32-bit process (see SdWasInstalled).
  The note is removed by whichever comes first: this install, or an uninstall that leaves no sd.conf. }
{ ApiNoteKey itself is declared above InitializeWizard (21 Nov 26, RELEASE_1.1 371: the wizard reads the PATH note before the tasks page). }

function ApiNoteSaysOpen: Boolean;
var
  V: String;
begin
  Result := RegQueryStringValue(HKLM64, ApiNoteKey, 'ApiAccess', V) and (V = 'open');
end;

procedure ApiNoteClear;
begin
  RegDeleteValue(HKLM64, ApiNoteKey, 'ApiAccess');
  RegDeleteValue(HKLM64, ApiNoteKey, 'ApiProfiles');   { 03 Dec 26 - RELEASE_1.1 445: the network types go with the note, always }
end;

{ 03 Dec 26 - RELEASE_1.1 445 (owner, 3 Dec 2026: the administrator may narrow SD's rule with Windows Firewall and SD keeps that
  choice through upgrade, reinstall, reload and repair; agreed with Linux, its S.333).  THE NOTE ALSO RECORDS THE NETWORK TYPES the
  rule had (ApiProfiles, api-firewall.ps1 -ProfileFile's canonical answer), and the reload puts back exactly those.  Valid is 'Any' or
  a comma list of Domain, Private and Public, exact case, no spaces - which is also what keeps the value fit to go on a command line.
  Anything else reads as no value, and the reload is then plain -Open (every type), as before 445. }
function ApiProfilesValid(S: String): Boolean;
var
  Rest, W: String;
  P: Integer;
begin
  Result := False;
  if S = '' then
    Exit;
  if S = 'Any' then
  begin
    Result := True;
    Exit;
  end;
  Rest := S;
  while Rest <> '' do
  begin
    P := Pos(',', Rest);
    if P = 0 then
    begin
      W := Rest;
      Rest := '';
    end
    else
    begin
      W := Copy(Rest, 1, P - 1);
      Rest := Copy(Rest, P + 1, Length(Rest));
      if Rest = '' then
        Exit;   { a trailing comma }
    end;
    if (W <> 'Domain') and (W <> 'Private') and (W <> 'Public') then
      Exit;
  end;
  Result := True;
end;

function ApiNoteProfiles: String;
var
  V: String;
begin
  Result := '';
  if RegQueryStringValue(HKLM64, ApiNoteKey, 'ApiProfiles', V) and ApiProfilesValid(V) then
    Result := V;
end;

{ 21 Nov 26 - RELEASE_1.1 369(a), 368: WHAT AN UNINSTALL THAT KEEPS THE DATABASE TOOK AWAY AND A REINSTALL CANNOT PUT BACK, SAID AT THE END.
  Remote administration is closed by every uninstall (RemoveRemoteAdmin: it closes, never opens), and Linux then reopens it from a note at
  the next install.  Windows cannot: the broker task and the jobs' tasks run as SDSYS, and Windows registers such a task only for SDSYS
  itself (row 280, measured), which the installer, an administrator, is not.  So the uninstall notes that it was on - in the same key
  and for the same reason as the API's note, HKLM64 so that only an administrator can write it - and the reinstall says that it is off
  and was on, then spends the note.  The note is also cleared by an uninstall that leaves no database (the accounts it concerns are gone),
  and a note anything but the word on says nothing. }
function RadminNoteSaysOn: Boolean;
var
  V: String;
begin
  Result := RegQueryStringValue(HKLM64, ApiNoteKey, 'RemoteAdmin', V) and (V = 'on');
end;

procedure RadminNoteClear;
begin
  RegDeleteValue(HKLM64, ApiNoteKey, 'RemoteAdmin');
end;

{ At usUninstall, BEFORE RemoveRemoteAdmin: the state file is read while it still exists.  Only the word on is noted. }
procedure SaveRadminNote;
var
  S: AnsiString;
begin
  S := '';
  if LoadStringFromFile(ExpandConstant('{#DataDir}\remote-admin\state'), S) and (Trim(String(S)) = 'on') then
    RegWriteStringValue(HKLM64, ApiNoteKey, 'RemoteAdmin', 'on')
  else
    RadminNoteClear;
end;

{ 21 Nov 26 - RELEASE_1.1 371: at usUninstall, BEFORE RemoveFromPath takes the entry.  Notes off only when the system PATH could be read and SD's
  folder was not on it; on it, or unreadable, the note is cleared and the reinstall's box keeps its default (ticked). }
procedure SavePathNote;
var
  Path: String;
begin
  Path := '';
  if RegQueryStringValue(HKLM, 'SYSTEM\CurrentControlSet\Control\Session Manager\Environment', 'Path', Path) and
     (Pos(';' + Lowercase(ExpandConstant('{app}\usr\bin')) + ';', ';' + Lowercase(Path) + ';') = 0) then
    RegWriteStringValue(HKLM64, ApiNoteKey, 'Path', 'off')
  else
    PathNoteClear;
end;

{ How many scheduled-job definitions a kept data tree holds: the plain files of sd-jobs, less the remote administration broker's one-shot
  radmin- ones and the helper's own .new temporary.  An uninstall removes the jobs' TASKS and keeps these (sd-jobs.ps1 job-unschedule). }
function KeptJobCount: Integer;
var
  FR: TFindRec;
  Dir: String;
begin
  Result := 0;
  Dir := ExpandConstant('{#DataDir}\sd-jobs\');
  if FindFirst(Dir + '*', FR) then
  begin
    try
      repeat
        if ((FR.Attributes and FILE_ATTRIBUTE_DIRECTORY) = 0) and
           (Copy(FR.Name, 1, 7) <> 'radmin-') and (Copy(FR.Name, 1, 1) <> '.') then
          Result := Result + 1;
      until not FindNext(FR);
    finally
      FindClose(FR);
    end;
  end;
end;

{ 21 Nov 26 - THE OWNER'S RULE (chat): "if the admin says not to delete during a deletion then the system should be put back exactly as it
  was before the uninstall.  If that is impossible then the admin needs to be warned during the install the exact steps they must take to
  restore the system exactly as it was."  This installer cannot register the jobs' tasks (they run as SDSYS, row 280), so the closing page
  gives the exact command for each kept definition.  SafeJobWord: only lower case letters, digits and a hyphen, and with Extra also a
  space, a colon and a full stop (a schedule), so nothing but a plain word of those is ever printed from a file. }
function SafeJobWord(const S: String; const Extra: Boolean): Boolean;
var
  I: Integer;
  C: Char;
begin
  Result := (Length(S) > 0) and (Length(S) <= 40);
  for I := 1 to Length(S) do
  begin
    C := S[I];
    if not (((C >= 'a') and (C <= 'z')) or ((C >= '0') and (C <= '9')) or (C = '-') or
            (Extra and ((C = ' ') or (C = ':') or (C = '.')))) then
      Result := False;
  end;
end;

{ One closing-page line per kept definition: the set.job command that gives it its task again, from the file's own job= and schedule=
  lines.  A definition that is not plain (an unknown job, an odd character, a missing line) is named and not trusted. }
function KeptJobSteps: String;
var
  FR: TFindRec;
  Dir, Name, JobId, Sched, Line: String;
  Lines: TArrayOfString;
  I: Integer;
begin
  Result := '';
  Dir := ExpandConstant('{#DataDir}\sd-jobs\');
  if FindFirst(Dir + '*', FR) then
  begin
    try
      repeat
        Name := FR.Name;
        if ((FR.Attributes and FILE_ATTRIBUTE_DIRECTORY) = 0) and
           (Copy(Name, 1, 7) <> 'radmin-') and (Copy(Name, 1, 1) <> '.') then
        begin
          JobId := '';
          Sched := '';
          if LoadStringsFromFile(Dir + Name, Lines) then
          begin
            for I := 0 to GetArrayLength(Lines) - 1 do
            begin
              Line := Trim(Lines[I]);
              if Copy(Line, 1, 4) = 'job=' then
                JobId := Copy(Line, 5, 40);
              if Copy(Line, 1, 9) = 'schedule=' then
                Sched := Copy(Line, 10, 40);
            end;
          end;
          { 21 Nov 26 - RELEASE_1.1 370, the owner's layout on VM sit12 round 4: the commands only, one per job, 5 spaces in; no reason
            sentence before them (a damaged definition gives <job> <schedule> to fill in). }
          if SafeJobWord(Name, False) and ((JobId = 'backup-all') or (JobId = 'update-accounts')) and SafeJobWord(Sched, True) then
            Result := Result + '     set.job change ' + Name + ' ' + JobId + ' ' + Sched + #13#10
          else if SafeJobWord(Name, False) then
            Result := Result + '     set.job change ' + Name + ' <job> <schedule>' + #13#10
          else
            Result := Result + '     (a definition whose name is not plain: delete it from ' + ExpandConstant('{#DataDir}\sd-jobs') + ')' + #13#10;
        end;
      until not FindNext(FR);
    finally
      FindClose(FR);
    end;
  end;
end;

{ 21 Nov 26 - RELEASE_1.1 370.  THE RESTORE: what a Keep uninstall took away and only SDSYS can put back, put back AS SDSYS.  The owner, 21 Nov
  2026: a Keep must put the system back exactly as it was, and "Yes, build it" to an installer helper that does it as SDSYS.  MEASURED on a VM
  that day (probe-sdsys-taskreg.ps1): an administrator and SYSTEM are refused registering a task that runs as SDSYS, but a SYSTEM task that mints
  SDSYS's S4U token registers it.  run-restore-kept.ps1 (this installer, elevated) registers that one SYSTEM task, "sdsvc.exe -restore-kept"
  (gplsrc/sdsvc/sdrestore.c), which starts sd-restore-kept.ps1 AS SDSYS; the script gives each kept job definition to the same validating verb as
  an administrator's own set.job, and reopens remote administration from the uninstall's note under Linux's trust rules.  What comes back is
  READ from its own lines below; anything that did not is warned about in red with the exact steps (KeptMsg).  Runs on a silent install too.
  The script's output is captured to a file in Setup's own temporary folder. }
function RunRestoreKept: String;
var
  Code: Integer;
  OutFile: String;
  S: AnsiString;
begin
  Result := '';
  OutFile := ExpandConstant('{tmp}\restore-kept.txt');
  DeleteFile(OutFile);
  Exec(ExpandConstant('{sys}\cmd.exe'),
       '/c ""' + ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe') +
       '" -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' + ExpandConstant('{app}\run-restore-kept.ps1') +
       '" -AppDir "' + ExpandConstant('{app}') + '" > "' + OutFile + '" 2>&1"',
       '', SW_HIDE, ewWaitUntilTerminated, Code);
  S := '';
  if LoadStringFromFile(OutFile, S) then
    Result := String(S);
end;

{ The integer that follows Marker in Text, or -1. }
function RestoreNumber(const Text, Marker: String): Integer;
var
  P: Integer;
  D: String;
begin
  Result := -1;
  P := Pos(Marker, Text);
  if P = 0 then
    Exit;
  P := P + Length(Marker);
  D := '';
  while (P <= Length(Text)) and (Text[P] >= '0') and (Text[P] <= '9') do
  begin
    D := D + Text[P];
    P := P + 1;
  end;
  if D <> '' then
    Result := StrToIntDef(D, -1);
end;

{ Every line of Text that starts with Prefix, indented four spaces, each ending in a line break, and with anything but printable ASCII
  left out, so nothing but plain text from the helper's output is put on the page. }
function RestoreLines(const Text, Prefix, Needle: String): String;
var
  Rest, Line, Clean: String;
  P, I: Integer;
begin
  Result := '';
  Rest := Text;
  while Rest <> '' do
  begin
    P := Pos(#10, Rest);
    if P = 0 then
    begin
      Line := Rest;
      Rest := '';
    end
    else
    begin
      Line := Copy(Rest, 1, P - 1);
      Rest := Copy(Rest, P + 1, Length(Rest));
    end;
    Line := Trim(Line);
    if (Copy(Line, 1, Length(Prefix)) = Prefix) and ((Needle = '') or (Pos(Needle, Line) > 0)) then
    begin
      Clean := '';
      for I := 1 to Length(Line) do
        if (Line[I] >= ' ') and (Line[I] <= '~') then
          Clean := Clean + Line[I];
      Result := Result + '    ' + Clean + #13#10;
    end;
  end;
end;

{ 21 Nov 26 - RELEASE_1.1 370, the owner on VM sit12: the restore's "RESTORE job NAME: NOT scheduled again - its definition is damaged" line
  only repeated the sentence KeptJobSteps writes for the same job ("The scheduled job named ... has a damaged definition.  Make it again
  with: ..."), so the jobs' reasons leave out the damaged ones.  Any other reason the restore gave is still shown. }
function RestoreJobReasons(const Text: String): String;
var
  Rest, Line: String;
  P: Integer;
begin
  Result := '';
  Rest := RestoreLines(Text, 'RESTORE job ', ': NOT scheduled again');
  while Rest <> '' do
  begin
    P := Pos(#13#10, Rest);
    if P = 0 then
    begin
      Line := Rest;
      Rest := '';
    end
    else
    begin
      Line := Copy(Rest, 1, P - 1);
      Rest := Copy(Rest, P + 2, Length(Rest));
    end;
    if (Line <> '') and (Pos('its definition is damaged', Line) = 0) then
      Result := Result + Line + #13#10;
  end;
end;

{ The kept rule put back: api-firewall.ps1 -Open, as ApplyApiFirewall does for a box ticked.  Not a choice made now - the
  administrator's own earlier answer, read from the machine.  A failure carries ELEVATED so IsFailureText sends it to the closing box. }
function KeepApiFirewallOpen: String;
var
  Code: Integer;
  Ps, Args, ProfArg, ProfNote: String;
begin
  Result := '';
  Ps := ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe');
  Args := '-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' +
          ExpandConstant('{app}\api-firewall.ps1') + '" -Open';
  { 03 Dec 26 - RELEASE_1.1 445: on exactly the network types the rule had when the uninstall noted it (ApiNoteProfiles); no valid
    note of them is every type, as before. }
  ProfArg := '';
  if ApiNoteProfiles <> '' then
    ProfArg := ' -Profiles ' + ApiNoteProfiles;
  { 03 Dec 26 - RELEASE_1.1 447, as Linux's "ufw: narrowed": the kept rule keeps an administrator's narrowing by address. }
  ProfArg := ProfArg + ' -KeepAddresses';
  Args := Args + ProfArg;
  Log('SD: putting back the kept API rule: api-firewall.ps1 -Open' + ProfArg);
  if not Exec(Ps, Args, '', SW_HIDE, ewWaitUntilTerminated, Code) then
  begin
    Result := 'Putting back the rule that let other computers reach the SD Core API FAILED: the script did not run.' + #13#10#13#10;
    Exit;
  end;
  if Code = 0 then
  begin
    Result := 'Other computers can still reach the SD Core API (port 4247), as before the uninstall.' + #13#10#13#10;
    { 03 Dec 26 - RELEASE_1.1 445 (Fable's review, finding 5): the uninstall could not read the types, so this opened every type. }
    if RegQueryStringValue(HKLM64, ApiNoteKey, 'ApiProfiles', ProfNote) and (ProfNote = 'unknown') then
      Result := Result + 'The types of network it was open on before could not be read, so it is open on every type of network. ' +
                'To close it on some, use Windows Defender Firewall.' + #13#10#13#10;
  end
  else
    Result := 'Putting back the rule that let other computers reach the SD Core API FAILED. Run from an ELEVATED ' +
              'PowerShell prompt to see why:' + #13#10#13#10 +
              '    powershell -ExecutionPolicy Bypass -File "' + ExpandConstant('{app}') + '\api-firewall.ps1" -Open' + ProfArg + #13#10#13#10;
end;

{ 13 Nov 26 - RELEASE_1.1 213: the BeforeInstall of the service entry in [Run] - the same choice ssPostInstall made,
  made before SD's listener can open.  See EarlyApiFwDone.
  14 Nov 26 - RELEASE_1.1 283: the third arm, the kept rule put back (see ApiNoteKey); the note is spent on any install. }
procedure MatchApiListenerToScope; forward;     { 15 Nov 26 - RELEASE_1.1 317: defined after GetApiRuleScope, which it reads }

procedure ApiRuleBeforeService;
begin
  if (not TrueUpgrade) and ApiConfAbsent then
    EarlyApiFw := ApplyApiFirewall
  else if TrueUpgrade then
    EarlyApiFw := RetargetApiFirewall
  else if ApiNoteSaysOpen and ApiConfHasListener then
    EarlyApiFw := KeepApiFirewallOpen;
  MatchApiListenerToScope;
  ApiNoteClear;
  EarlyApiFwDone := True;
end;

(* ***WHO MAY REACH THE API PORT - MEASURED, NOT INFERRED.***
   PRE_RELEASE_FIXES 147.  Answers 'open', 'restricted', 'none', or '' when it
   could not be read.

   ***THE EMPTY STRING IS AN ANSWER AND THE CALLER TREATS IT AS ONE.***  Every
   failure lands there - the script is not installed, will not start, exits
   non-zero, wrote no file, or wrote a word this does not know - and the box
   that reads this then says NOTHING about the firewall at all.  A sentence
   asserting "no other computer can reach the API" on the strength of a
   measurement that did not happen is the null case the instrument rules forbid,
   and saying nothing is the honest version of not knowing.

   IT READS THE INSTALLED SCRIPT RATHER THAN EXTRACTING A TEMPORARY COPY, which
   is where it differs from GetSshRuleIsOpen: that one runs in InitializeSetup,
   before the file copy, and this runs at ssPostInstall - so the shipped script
   is already there and is the same copy remote.api will use afterwards.

   READ-ONLY, AND THE SCRIPT SAYS SO: -ScopeFile is one of api-firewall.ps1's
   two modes that take no elevation gate, because they change nothing. *)
function GetApiRuleScope: String;
var
  Ps, ScriptPath, ScopePath, Scope: String;
  Raw: AnsiString;
  Code: Integer;
begin
  Result := '';

  ScriptPath := ExpandConstant('{app}\api-firewall.ps1');
  if not FileExists(ScriptPath) then
  begin
    Log('SD: api-firewall.ps1 is not installed; the API firewall scope is unknown.');
    Exit;
  end;

  Ps        := ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe');
  ScopePath := ExpandConstant('{tmp}\api-firewall-scope.txt');

  if not Exec(Ps,
              '-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' +
              ScriptPath + '" -ScopeFile "' + ScopePath + '"',
              '', SW_HIDE, ewWaitUntilTerminated, Code) then
  begin
    Log('SD: api-firewall.ps1 -ScopeFile could not be started; the API firewall scope is unknown.');
    Exit;
  end;

  if Code <> 0 then
  begin
    Log('SD: api-firewall.ps1 -ScopeFile exited ' + IntToStr(Code) +
        '; the API firewall scope is unknown.');
    Exit;
  end;

  if not FileExists(ScopePath) then
  begin
    Log('SD: api-firewall.ps1 -ScopeFile wrote no file; the API firewall scope is unknown.');
    Exit;
  end;

  Raw := '';
  LoadStringFromFile(ScopePath, Raw);
  Scope := Trim(String(Raw));

  { THE THREE WORDS THE SCRIPT WRITES, AND NOTHING ELSE IS PASSED ON.  Anything
    unrecognised stays '' rather than reaching the box as though it were one of
    them - a fourth word added there must be handled here before it can mean
    anything. }
  if (Scope = 'open') or (Scope = 'restricted') or (Scope = 'none') then
    Result := Scope
  else
    Log('SD: api-firewall.ps1 -ScopeFile wrote "' + Scope + '", which is not one of ' +
        'open, restricted or none; the API firewall scope is unknown.');

  Log('SD: API firewall scope read as "' + Scope + '".');
end;

{ 03 Dec 26 - RELEASE_1.1 445: THE NETWORK TYPES SD's API RULE HAS NOW - api-firewall.ps1 -ProfileFile, read-only, as GetApiRuleScope.
  Answers its canonical list ('Domain,Private,Public', 'Private', ...) or '' for anything else, including 'none' and every failure,
  each logged.  Its one reader is SaveApiAccessNote, which then records no network types (the reload is every type, as before 445). }
function GetApiRuleProfiles: String;
var
  Ps, ScriptPath, OutPath, Words: String;
  Raw: AnsiString;
  Code: Integer;
begin
  Result := '';
  ScriptPath := ExpandConstant('{app}\api-firewall.ps1');
  if not FileExists(ScriptPath) then
  begin
    Log('SD: api-firewall.ps1 is not installed; the API rule''s network types are unknown.');
    Exit;
  end;
  Ps      := ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe');
  OutPath := ExpandConstant('{tmp}\api-firewall-profiles.txt');
  if not Exec(Ps, '-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' + ScriptPath + '" -ProfileFile "' + OutPath + '"',
              '', SW_HIDE, ewWaitUntilTerminated, Code) then
  begin
    Log('SD: api-firewall.ps1 -ProfileFile could not be started; the API rule''s network types are unknown.');
    Exit;
  end;
  Raw := '';
  if (Code <> 0) or (not LoadStringFromFile(OutPath, Raw)) then
  begin
    Log('SD: api-firewall.ps1 -ProfileFile exited ' + IntToStr(Code) + ' or wrote no file; the API rule''s network types are unknown.');
    Exit;
  end;
  Words := Trim(String(Raw));
  if (Words <> 'Any') and ApiProfilesValid(Words) then
    Result := Words
  else
    Log('SD: api-firewall.ps1 -ProfileFile wrote "' + Words + '", not a list of network types; none is recorded.');
  Log('SD: API rule network types read as "' + Words + '".');
end;

{ 15 Nov 26 - RELEASE_1.1 317: the listener's address follows the scope just decided (called from ApiRuleBeforeService, before the
  service starts, so the first listener is already the right one).  With the API on (sd.conf's APIPORT) and SD's rule not 'open',
  api-listener.ps1 -Local writes APILOCAL=1 so sdwind binds 127.0.0.1 only, as Linux's LOCAL.  A listener on every interface with no
  allow rule of SD's (a reinstall that kept sd.conf, VM sit3 step 10c) made Windows ask the person whether to let sdwind through:
  Allow opened the API behind SD's back, Cancel added Block rules that later beat remote.api on.  'open' leaves the file alone (every
  interface, the rule open).  Logged only: the closing page says nothing new. }
procedure MatchApiListenerToScope;
var
  Scope: String;
  Code: Integer;
begin
  if not ApiConfHasListener then
    Exit;
  Scope := GetApiRuleScope;
  if Scope = 'open' then
  begin
    Log('SD: API rule open - the listener stays on every interface.');
    Exit;
  end;
  if not Exec(ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe'),
              '-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' + ExpandConstant('{app}\api-listener.ps1') + '" -Local',
              '', SW_HIDE, ewWaitUntilTerminated, Code) then
    Log('SD: api-listener.ps1 -Local could not be started; the listener stays on every interface.')
  else
    Log('SD: API rule "' + Scope + '" - api-listener.ps1 -Local exited ' + IntToStr(Code) + ' (0 or 3: APILOCAL=1, 127.0.0.1 only).');
end;

{ What happened to the ssh server, judged from the state of the machine rather
  than from an exit code.

  FROM STATE, DELIBERATELY.  install-ssh.ps1 is a [Run] entry and a [Run] entry
  discards its exit code - a comment in this file claimed otherwise for months.
  Reading the machine is better than fixing that would have been: it answers the
  same way whether the capability was installed just now, was already there, or
  failed, and it cannot drift from what the user will actually experience.

  THE FAILURE BRANCH IS THE ONE THAT MATTERS.  While ssh was optional, no ssh
  meant the user had declined it.  It is now the state a blocked Features on
  Demand download leaves behind, and in it every account CREATE.ACCOUNT makes is
  denied the console and Remote Desktop with no ssh to fall back on - so it must
  be said in as many words rather than left to be discovered one account later. }
function SshReport: String;
begin
  { 25 Aug 26 - ON A STAND-ALONE INSTALL THIS IS THE ONLY PARAGRAPH ABOUT ssh,
    and it says what was NOT done rather than reporting an outcome.

    IT HAS TO BE SAID SOMEWHERE.  The three branches below all describe an ssh
    server SD installed or found; every one of them is false here, and saying
    nothing at all would leave a reader who half-remembers the disclosure page
    wondering whether the ssh step failed silently.  What was not done, and
    what that costs them, is the useful thing to close on.

    IT ALSO NAMES THE WAY OUT.  Reinstalling is the only route to a full
    system, and it is better read here - once, at the end, while they still
    have the installer - than discovered later. }
  { 30 Aug 26 - RE-KEYED FROM StandaloneChosen.  PRE_RELEASE_FIXES 67 and 75.
    The reader who declined the ssh server gets this instead of the old
    stand-alone paragraph, and it says the same operational things because they
    are the same install - which is the owner's whole argument for removing the
    mode.  What has gone from it is the claim that the decision is irreversible:
    ticking the box on a later run of this installer is now all it takes,
    because the ssh boxes read machine state rather than a marker. }
  if not SshServerPresentAfterwards then
  begin
    { 1 Sep 26 - PRE_RELEASE_FIXES 124.  This branch is SshWasAbsent AND NOT
      SshServerWanted (SshServerPresentAfterwards = (not SshWasAbsent) or
      SshServerWanted), so "you did not ask" is always right here - the
      ticked-but-download-failed case is the sshd.exe-missing branch below.  What
      WAS wrong is "ssh and nothing else, nobody can sign in": false when the API
      is provided, so the "who can sign in" line is conditioned on ApiWanted. }
    { 20 Sep 26 - THE "who can still sign in" LINES ARE GONE (owner's rule: dialogs
      say what happened, not what it means).  They were conditioned on
      ApiListenerAfterwards (PRE_RELEASE 89 Defect A: a hidden API box reads as
      not selected, so ApiWanted would have promised "no API" over a preserved
      configuration that runs one) and are in the installation documentation's
      "An installation with neither is a supported choice". }
    Result := 'No ssh server was installed.' + #13#10#13#10;
    Exit;
  end;

  { 30 Aug 26 - THIS TEXT WAS TRUE UNTIL TODAY AND IS NOW HALF FALSE.
    PRE_RELEASE_FIXES 76.  It promised that SD "left both its configuration and
    its firewall rule exactly as they were" on a machine that already had ssh.
    The configuration half still holds - nothing here writes sshd_config for a
    server SD did not install - but the firewall half no longer does, because
    the owner's ruling of 30 Aug 2026 is that the scope choice must be offered
    in exactly this case.  The box is pre-set from the rule's current scope, so
    a reader who touched nothing still changed nothing; saying so is the honest
    version, and claiming SD kept its hands off the rule would now be a lie. }
  if not SshWasAbsent then
  begin
    { 02 Sep 26 - PRE_RELEASE_FIXES 133.  THE WORDING NOW COMES FROM WHAT
      ApplyAllowGroups DID, NOT FROM WHO INSTALLED THE SERVER.  This branch is
      selected by "not SshWasAbsent" and used to assert flatly that SD "did not
      change its configuration" - but the write is gated on "not TrueUpgrade",
      an independent condition, and an install where ssh was already present
      with TrueUpgrade false satisfies both.  That is the post-uninstall
      reinstall exactly, and on it the reader was told ssh had been left alone
      while sshd_config had just been rewritten and sshd restarted.
      118's own lesson, in its own words: "A list like this is a claim; when a
      gate is added the claim has to move with it." Here the claim was a
      premise in a message and it never moved. }
    if AllowGroupsWrote then
      { 20 Sep 26 - THE PREVIOUS-FILE CLAUSE MOVED TO THE LINE UNDER THIS ONE.  The
        sshd_config result (SshLimit) is part of the same report now and already says
        "Any existing sshd_config was kept as sshd_config.before-sd", so saying it
        here too printed it twice on one screen. }
      Result := 'OpenSSH Server was already installed; the ssh service was restarted.' + #13#10#13#10
    else
      Result := 'OpenSSH Server was already installed and was not changed.' + #13#10#13#10;
    Exit;
  end;

  if not SshdInstalled then
  begin
    { 20 Sep 26 - REASONS AND CONSEQUENCES REMOVED (owner's rule), including the
      "accounts with API access can use the API meanwhile" clause that
      ApiListenerAfterwards conditioned; the installation documentation carries
      them ("If it cannot be installed, the install still succeeds"). }
    Result := 'The OpenSSH server could NOT be installed.' + #13#10#13#10 +
              'Run from an ELEVATED PowerShell prompt:' + #13#10#13#10 +
              '    powershell -ExecutionPolicy Bypass -File "' + ExpandConstant('{app}') + '\install-ssh.ps1"' + #13#10#13#10;
    Exit;
  end;

  if not SshServiceRegistered then
  begin
    Result := 'OpenSSH Server was installed and NEEDS A RESTART before it will run.' + #13#10#13#10;
    Exit;
  end;

  Result := 'OpenSSH Server was installed and is running.' + #13#10#13#10;
end;

{ GIVE THE INSTALLING USER AN SD ACCOUNT.  Without this SD installs perfectly
  and then refuses the person who installed it: every SD account brings its own
  Windows account and theirs existed first, so "sd" answers "Account DON not in
  register" (PROJECT_STATUS.md 7 step 1f).

  FROM [Code] AT ssPostInstall, NOT FROM [Run], AND THAT IS THE WHOLE TRICK.
  The step needs an elevated token - it reaches SDSYS through sd -internal -
  and this runs with Setup's own.  The SDSYS password step that used to live at
  the bottom of this file was a "postinstall" checkbox, which Inno runs as the
  ORIGINAL user, and that is one of the three reasons it never worked.  The
  script handles the other two, starting a server and keeping its output.

  Returns the script's exit code, or -1 if it could not be run at all. }
{ BRING AN UPGRADED INSTALL'S DICTIONARIES UP TO THE RELEASE.

  WHY THE DICTIONARIES ARE BUILT AT INSTALL RATHER THAN SHIPPED.  Owner,
  25 Aug 2026: this repository holds no binary bits, and a dictionary is more
  efficient as a DYNAMIC file - so the dictionaries are created and loaded
  during the install.  gplbld\FILES_DICTS is the tracked source, 76 records,
  and gpl.bp\write_install_dicts is what turns it into dictionaries.

  A FIRST INSTALL HAS NOTHING TO DO HERE and this returns at once.  It copies
  the whole staged tree, whose dictionaries the BUILD's own bootstrap already
  wrote.  An upgrade deliberately preserves the user's data tree - dictionaries
  included, because they live inside it - so without this step a release that
  edited FILES_DICTS would never reach an upgraded machine, and a field would
  resolve on a fresh install and not on an upgraded one.

  IT MERGES RATHER THAN REPLACING, which is why it is that program and not a
  file copy: WRITE_INSTALL_DICTS writes one record at a time and clears
  nothing, so a dictionary item an administrator added survives.  That is
  UPDATE.ACCOUNTS's shape, which is already the ruling for VOC.

  ORDERING.  After the four ACL steps above, deliberately: each of them grants
  BUILTIN\Administrators full control on the path it locks, so an elevated
  process can still write, and running after them means this never widens
  anything they have just narrowed.  Before AdoptAccount because both start a
  server and each stops one only if it started it, so the cheaper property is
  that neither depends on the other.

  ELEVATED, AND THEREFORE HERE RATHER THAN IN the Run section: the script
  reaches SDSYS through sd -internal, which needs Setup's own token.  The same
  three faults AdoptAccount's header lists apply, and upgrade-dicts.ps1 handles
  them the same way.

  Returns '' when it worked or had nothing to do, and a paragraph for the
  closing box when it did not. }
{ 16 Sep 26 - RELEASE_1.1 40.  NAME THE STEP BEFORE IT BLOCKS.

  The three Refresh* steps below each run a hidden sd -internal session through
  Exec with ewWaitUntilTerminated, so the wizard's thread is stopped for as long
  as the step takes and the reader is shown a page that does not move.  The
  owner's requirement of 15 Sep 2026 is per-step progress, and this is it: the
  step says what it is about to do, and the caption is painted BEFORE the call
  that blocks.

  ***A MOVING BAR IS DELIBERATELY NOT ATTEMPTED, AND THE REASON IS MEASUREMENT
  RATHER THAN EFFORT.***  Nothing repaints while the thread is blocked - a
  marquee gauge does not animate either, because the animation is driven by the
  message loop this call is not running.  Making the bar move means Exec'ing
  without waiting, pumping messages, and having the three .ps1 drivers emit
  progress for the page to read: a much larger change, offered rather than
  assumed.  What this fixes is the part the owner actually reported - a wizard
  that appears frozen with no clue which step it is in.

  AND THE TIMINGS THAT PROMPTED THE ROW WERE MOSTLY RELEASE_1.1 39.  Before that
  fix each step blocked for ~5 minutes and then failed; the whole upgrade now
  runs in about 19 seconds on this machine.  The silence is still worth fixing
  because these two steps walk EVERY ACCOUNT and EVERY FILE, so they scale with
  the site's data and this developer box has two accounts - but the entry's
  "silent for minutes" should be read as 39's hang, not as today's behaviour. }
procedure SayStep(const S: String);
begin
  WizardForm.StatusLabel.Caption := S;
  { Update, not Refresh: paint this one label now, without pumping a message
    loop that would let the reader click things during an install step. }
  WizardForm.StatusLabel.Update;
  { And into the setup log (/LOG=<file>), so that a caption shown for two
    seconds on a fast box leaves a record verify-realupgrade -Compare can read
    - and a first install, which must announce none of these, leaves none. }
  Log('SayStep: ' + S);
end;

function RefreshDictionaries: String;
var
  Code: Integer;
  Ps: String;
begin
  Result := '';
  if DataTreeWasAbsent then Exit;

  { AFTER the guard, so a first install - where this is a no-op - does not
    announce a step that is not going to run. }
  SayStep('Bringing this release''s dictionaries forward into your database...');

  Ps := ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe');
  if not Exec(Ps, '-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' +
                  ExpandConstant('{app}\upgrade-dicts.ps1') + '" -AppDir "' +
                  ExpandConstant('{app}') + '" -DataDir "' +
                  ExpandConstant('{#DataDir}') + '"',
              '', SW_HIDE, ewWaitUntilTerminated, Code) then
  begin
    Result := 'The dictionary update could not be started. Run upgrade-dicts.ps1 ' +
              'from the SD Core program folder, as an administrator.' + #13#10#13#10;
    Exit;
  end;

  { JUDGED ON THE SCRIPT'S OWN EXIT CODES, which its header lists.  Anything
    that is not one of the three named failures is still a failure - a case
    that fell through silently is how a step of this shape hides. }
  case Code of
    0: ;
    3: Result := 'SD Core would not start during the upgrade, so the dictionaries ' +
                 'were not updated. Run upgrade-dicts.ps1 from the SD Core ' +
                 'program folder, as an administrator, once SD Core is running.' + #13#10#13#10;
    { DO NOT LET A #13 START A LINE, even in the middle of an expression: ISPP
      reads a leading "#" as a preprocessor directive and answers "Unknown
      preprocessor directive", naming a line that looks like ordinary Pascal.
      Both branches below wrapped that way when they were written and were
      caught by compiling the section rather than by reading it - which is the
      same fault that cost a cycle on 19 Aug 2026, and the reason cycle.ps1
      lints for it before it stages anything. }
    4: Result := 'This installer did not carry the dictionary definitions, so ' +
                 'the dictionaries were not updated. That is a fault in the ' +
                 'build - please report it.' + #13#10#13#10;
  else
    Result := 'The dictionaries could not be updated. See upgrade-dicts.log in ' +
              'the SD Core data folder.' + #13#10#13#10;
  end;
end;

{ BRING AN UPGRADED INSTALL'S ACCOUNT VOCABULARIES UP TO THE RELEASE.
  PRE_RELEASE_FIXES 70.

  THE HOLE IT CLOSES.  An upgrade REPLACES newvoc and REBUILDS NOTHING (and,
  since 21 Sep 26, REMOVES voc_template, which no longer ships).  Every account's
  live VOC - SDSYS's own included - is built FROM those templates by the
  bootstrap and by CREATEA, and is named in neither
  stage.py list, so nothing an upgrade does can reach it.  A release that adds
  a verb therefore shipped the verb and left no account able to type it, and
  the only cure was a sentence in the closing box asking the administrator to
  run update.accounts by hand.

  IT CALLS THE EXISTING ALL-ACCOUNTS PATH, WHICH IS THE ENTRY'S RULING.
  LOGIN's UPDATE.VOC walk already reads sdsys\accounts and rewrites every
  registered account's VOC from NEWVOC at that account's own tier, honouring a
  site's own lock marker on everything but a verb.  "UPDATE.ACCOUNTS ALL" is
  that same walk with its question already answered (LOGIN mode 4).  A second
  implementation would drift from the first at the next tier change.

  DO NOT LET ANY LINE OF ANY COMMENT IN THIS FILE START WITH A BRACKETED WORD.
  ISCC reads it as a section tag and answers "Invalid section tag", aborting the
  compile - and it does that INSIDE a brace comment, because the section scan
  runs before Pascal comments are considered at all.  The lock marker is spelled
  with brackets, so a sentence about it is the natural way to write one; both
  paragraphs here were rewritten to keep the brackets away from a line start.

  MEASURED TWICE ON 4 Sep 2026, AND THE SECOND TIME IS THE INSTRUCTIVE ONE.
  The first wrapping put the marker at the start of line 2908 and cost a cycle
  at step 4, after the service had been stopped and the tree staged.  The fix
  reworded the sentence - and rewrapped it so the marker began line 2908 again.
  ***THE ERROR MESSAGE IS IDENTICAL, LINE NUMBER INCLUDED, SO IT READ AS "THE
  EDIT DID NOT APPLY" RATHER THAN AS A SECOND INSTANCE.***  Check the line
  itself, not the line number.  cycle.ps1's pre-flight lint now refuses this
  before it stops the service; C:\Users\dmont\sdout\check-iss.ps1 compiles this
  file alone in about a minute and is the thing to run before handing a cycle
  over with a [Code] change in it.

  A FIRST INSTALL HAS NOTHING TO DO HERE and this returns at once: it lays down
  the whole staged tree, whose VOC the build's own bootstrap already wrote.

  ORDERING.  After RefreshDictionaries, which is where the ACL reasoning above
  applies unchanged, and before AdoptAccount for the reason that function's
  header gives: each of the three starts a server and stops one only if it
  started it, so none depends on another.  An account adopt creates AFTER this
  runs needs no refresh - CREATEA builds its VOC from the NEW newvoc.

  Returns '' when it worked or had nothing to do, and a paragraph for the
  closing box when it did not. }
function RefreshAccountVocs: String;
var
  Code: Integer;
  Ps: String;
begin
  Result := '';
  if DataTreeWasAbsent then Exit;

  { RELEASE_1.1 40.  THE LONGEST OF THE THREE ON A REAL SITE - it walks every
    registered account, so it grows with the estate rather than with the
    release. }
  SayStep('Refreshing the vocabulary of every account...');

  Ps := ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe');
  if not Exec(Ps, '-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' +
                  ExpandConstant('{app}\upgrade-voc.ps1') + '" -AppDir "' +
                  ExpandConstant('{app}') + '" -DataDir "' +
                  ExpandConstant('{#DataDir}') + '"',
              '', SW_HIDE, ewWaitUntilTerminated, Code) then
  begin
    Result := 'The vocabulary update could not be started. In SDSYS, as an ' +
              'administrator, run this once and answer Y:' + #13#10#13#10 +
              '    update.accounts' + #13#10#13#10;
    Exit;
  end;

  { JUDGED ON THE SCRIPT'S OWN EXIT CODES, which its header lists.  Anything
    that is not one of the named failures is still a failure - a case that fell
    through silently is how a step of this shape hides.  EVERY branch names the
    hand cure, because the reader's account is unusable for new commands until
    somebody runs it. }
  case Code of
    0: ;
    3: Result := 'SD Core would not start during the upgrade. In SDSYS, as an ' +
                 'administrator, run this once and answer Y:' + #13#10#13#10 +
                 '    update.accounts' + #13#10#13#10;
    { DO NOT LET A #13 START A LINE, even in the middle of an expression: ISPP
      reads a leading "#" as a preprocessor directive and answers "Unknown
      preprocessor directive", naming a line that looks like ordinary Pascal.
      RefreshDictionaries' comment has the whole trap. }
    4: Result := 'This computer''s database is older than the update.accounts ' +
                 'command. In SDSYS, as an administrator:' + #13#10#13#10 +
                 '    update.accounts' + #13#10#13#10 +
                 'Answer Y when it offers to update every registered account.' + #13#10#13#10;
  else
    Result := 'The account vocabularies could not be updated (see upgrade-voc.log ' +
              'in the SD Core data folder). In SDSYS, as an administrator, run this ' +
              'once and answer Y:' + #13#10#13#10 +
              '    update.accounts' + #13#10#13#10;
  end;
end;

{ CONVERT AN UPGRADED INSTALL'S FILES TO CASE-INSENSITIVE RECORD IDS.
  RELEASE_1.1 5 D2.  A fresh install makes every file case insensitive as it
  is created (the kernel forces it), so no two record ids can differ only by
  case.  An upgrade keeps the user's existing data files, which were built case
  sensitive, so this walks every account's files and converts each one - after
  scanning it read-only for a case-only duplicate FIRST, so a conversion can
  never lose a record.  A file that holds such a duplicate is left exactly as
  it was and named in nocase-upgrade.log, for the administrator to resolve.

  Exit codes, from upgrade-nocase.ps1's header: 0 clean, 2 done but some files
  were left - a duplicate, an index, or a file outside its account, each named
  in the log (a WARNING, not a failure; 17 Nov 26, owner's ruling D4), 1 a real failure,
  3 SD would not start.  A first install has nothing to do and returns at once.

  Ordering: after RefreshAccountVocs, so the account register it walks is the
  one that step has already brought forward.  ISCC note, as elsewhere in this
  file: no comment line here may start with a bracketed word or a hash. }
function RefreshNocase: String;
var
  Code: Integer;
  Ps: String;
begin
  Result := '';
  if DataTreeWasAbsent then Exit;

  { RELEASE_1.1 40.  This one walks every FILE, not every account, so on a site
    with real data it is the one most likely to sit still for a while. }
  SayStep('Checking every file for record ids that differ only by case...');

  Ps := ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe');
  if not Exec(Ps, '-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' +
                  ExpandConstant('{app}\upgrade-nocase.ps1') + '" -AppDir "' +
                  ExpandConstant('{app}') + '" -DataDir "' +
                  ExpandConstant('{#DataDir}') + '"',
              '', SW_HIDE, ewWaitUntilTerminated, Code) then
  begin
    Result := 'The case conversion could not be started. Run upgrade-nocase.ps1 ' +
              'from the SD Core program folder, as an administrator.' + #13#10#13#10;
    Exit;
  end;

  case Code of
    0: ;
    2: Result := 'Some files were not converted to case-insensitive record ids. ' +
                 'nocase-upgrade.log in the SD Core data folder names each one.' + #13#10#13#10;
    3: Result := 'SD Core would not start during the upgrade, so your files were ' +
                 'not converted. Run upgrade-nocase.ps1 ' +
                 'from the SD Core program folder, as an administrator, once SD ' +
                 'Core is running.' + #13#10#13#10;
  else
    Result := 'Some files could not be converted. See nocase-upgrade.log in the ' +
              'SD Core data folder.' + #13#10#13#10;
  end;
end;

{ CARRY AN UPGRADED INSTALL'S SH AND OS.EXECUTE GRANTS TO THE ACCOUNTS.
  RELEASE_1.1 170 (Linux S.63; the owner's answer of 23 Oct 2026: the grant is
  the account's and sdsys\os.users is retired).  Until this release the grant
  was a record in os.users keyed by the Windows login; now it is two fields of
  the account's register record, and a blank reads as denied.  An upgrade
  replaces programs and rebuilds nothing, so this copies, once, what os.users
  says about each USER account's Windows user into those fields - without it
  everybody who could use sh, edit or OS.EXECUTE the day before would lose
  them.  A first install has no os.users and returns at once.

  Exit codes, from upgrade-gates.ps1's header: 0 complete, 1 it did not reach
  COMPLETE, 3 SD would not start.

  Ordering: after RefreshNocase, so the register it rewrites is the finished
  one, and before MakeSdsysAccount and AttachInstallerAccount, whose accounts
  are written with their own grants and need no carrying. }
function RefreshGates: String;
var
  Code: Integer;
  Ps: String;
begin
  Result := '';
  if DataTreeWasAbsent then Exit;

  SayStep('Carrying each account''s shell and OS.EXECUTE access forward...');

  Ps := ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe');
  if not Exec(Ps, '-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' +
                  ExpandConstant('{app}\upgrade-gates.ps1') + '" -AppDir "' +
                  ExpandConstant('{app}') + '" -DataDir "' +
                  ExpandConstant('{#DataDir}') + '"',
              '', SW_HIDE, ewWaitUntilTerminated, Code) then
  begin
    Result := 'The shell and OS.EXECUTE access of existing accounts could not ' +
              'be carried forward. Run upgrade-gates.ps1 from the SD Core ' +
              'program folder, as an administrator.' + #13#10#13#10;
    Exit;
  end;

  case Code of
    0: ;
    3: Result := 'SD Core would not start during the upgrade, so the shell and ' +
                 'OS.EXECUTE access of existing accounts was not carried forward. ' +
                 'Run upgrade-gates.ps1 from the SD Core program folder, as an ' +
                 'administrator, once SD Core is running.' + #13#10#13#10;
  else
    Result := 'The shell and OS.EXECUTE access of existing accounts could not ' +
              'be carried forward. See upgrade-gates.log in the SD Core data ' +
              'folder.' + #13#10#13#10;
  end;
end;

(* 30 Aug 26 - THE '$standalone' MARKER AND WriteStandaloneMarker ARE GONE.
   PRE_RELEASE_FIXES 75.  The marker existed for one reader - CREATEA, which
   used it to refuse CREATE.ACCOUNT USER - and that refusal is removed with it,
   on the owner's ruling that it is redundant now the ssh server is a per-install
   choice answered per route rather than a mode.

   NOTHING IS LEFT TO CLEAN UP ON AN EXISTING SYSTEM.  A machine installed
   stand-alone before today still has the file; CREATEA no longer reads it, and
   no ship list has ever named it, so the generated upgrade.iss will not delete
   it either.  It becomes an inert text file in SDSYS whose own contents explain
   what it used to do - which is the reason it was written for a human in the
   first place, and is a better outcome than an upgrade silently removing a file
   somebody may have noticed. *)

function MakeSdsysAccount: Integer;
var
  Code: Integer;
  Ps: String;
begin
  Ps := ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe');
  { -DataDir IS PASSED, NOT LEFT TO THE SCRIPT, for the reason the step this
    replaces records: its default used to be $PSScriptRoot, which comes out
    EMPTY in a param default when the script is an advanced one with a mandatory
    parameter - so the step failed on a real install with nothing readable.
    Setup knows where it put the data; say so.
    Do not start a line in this file with a square bracket, even in a comment:
    ISCC scans for section tags first and answers "Invalid section tag". }
  if not Exec(Ps, '-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' +
                  ExpandConstant('{app}\install-sdsys.ps1') + '" -DataDir "' +
                  ExpandConstant('{#DataDir}') + '"',
              '', SW_HIDE, ewWaitUntilTerminated, Code) then
  begin
    Result := -1;
    Exit;
  end;
  Result := Code;
end;

(* 18 Sep 26 - THE INSTALLING USER'S OWN ACCOUNT, RELEASE_1.1 66.

   SDSYS COVERS ADMINISTRATION AND DOES NOT GIVE THE PERSON WHO INSTALLED SD AN
   ACCOUNT.  CREATE.ACCOUNT refuses every name that already has a Windows
   account - createa's is_user case, message 10038 - and under 64 nothing else
   mints one, so that refusal is a permanent wall rather than an inconvenience:
   after install day the installing user can never have an account at all.  The
   owner met it directly, logged in as SDSYS and unable to create his own.
   attach-account.ps1 crosses it once, through CREATEA's install-only ATTACH
   keyword, and mints an ORDINARY account - no tier, the route keyword said like
   anybody's.

   THE STEP EXISTED AND DID NOTHING FOR ONE INSTALL, which is why this comment
   is here rather than a line of code on its own.  The verb half was written,
   compiled and shipped on 18 Sep 2026 while nothing in this file called the
   script and nothing in stage.py shipped it; the install ran clean and made no
   account, and only the empty accounts register said so.  A capability nothing
   invokes is indistinguishable from one that was never built.

   -User IS THE ELEVATION'S USER, NOT THE DESKTOP'S.  Inno's username constant
   is the account that authenticated the elevation prompt, which is the person
   installing - not necessarily whoever double-clicked.  -AppDir and -DataDir
   are passed rather than left to the script's defaults for the reason
   MakeSdsysAccount records above: a PSScriptRoot default comes out EMPTY in an
   advanced script's param block, and Setup knows where it put both trees.

   SW_HIDE, so everything the script has to say goes to its own log - which is
   what the script is built for and why it logs at all. *)
function AttachInstallerAccount: Integer;
var
  Code: Integer;
  Ps, Gates: String;
begin
  Ps := ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe');
  Gates := '';
  { 25 Oct 26 - the task "opengates" (Linux f811e1f): only a tick or /TASKS=opengates adds the switch. }
  if WizardIsTaskSelected('opengates') then
    Gates := ' -OpenGates';
  if not Exec(Ps, '-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' +
                  ExpandConstant('{app}\attach-account.ps1') + '" -User "' +
                  ExpandConstant('{username}') + '" -AppDir "' +
                  ExpandConstant('{app}') + '" -DataDir "' +
                  ExpandConstant('{#DataDir}') + '"' + Gates,
              '', SW_HIDE, ewWaitUntilTerminated, Code) then
  begin
    { -1 means the process never started, which is not one of the script's own
      codes and must not be read as one of them. }
    Result := -1;
    Exit;
  end;
  Result := Code;
end;

(* 25 Oct 26 - THE SHARED ACCOUNT, RELEASE_1.1 170 (S.66).  A group account named
   shared whose files every account with the shared.read gate opens by name.
   make-shared.ps1 makes it through CREATE.ACCOUNT GROUP shared behind a one-shot
   marker and judges the result on what the system holds (the register record,
   the directory's ACL, the group's members), not on an exit code.  Its codes:
   0 made, 2 already there and as designed, 3 SD would not start, 1 anything else.

   AFTER AttachInstallerAccount, as Linux makes it after the installing user's
   account, and BEFORE SecureAccountDirs, which also knows the name and keeps the
   directory at sdusers Modify.  The returned text is EMPTY unless the account
   could not be made: a healthy install says nothing about it here, and the
   caveats live in the installation documentation, not on this page.

   SW_HIDE, so everything it has to say goes to make-shared.log. *)
function MakeSharedAccount: String;
var
  Code: Integer;
  Ps: String;
begin
  Result := '';
  Ps := ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe');
  if not Exec(Ps, '-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' +
                  ExpandConstant('{app}\make-shared.ps1') + '" -AppDir "' +
                  ExpandConstant('{app}') + '" -DataDir "' +
                  ExpandConstant('{#DataDir}') + '"',
              '', SW_HIDE, ewWaitUntilTerminated, Code) then
    Code := -1;
  Log('SD: make-shared.ps1 exited ' + IntToStr(Code));
  if (Code = 0) or (Code = 2) then
    Exit;
  Result := 'The shared account was not created (code ' + IntToStr(Code) + '). See ' +
            ExpandConstant('{#DataDir}') + '\make-shared.log' + #13#10#13#10;
end;

(* 10 Nov 26 - WHERE NEW SESSIONS START, RELEASE_1.1 210 (Linux e0e38810).  Only when the
   command prompt was chosen (task startprompt): the home screen is the delivered start and
   needs nothing written.  set-start-default.ps1 runs SET.START.DEFAULT TERMINAL from an
   -internal session and judges the result on sdsys\start.default, not on an exit code.
   Codes: 0 written, 3 SD would not start, 1 anything else.  The returned text is EMPTY
   unless it could not be written. *)
function SetStartDefault: String;
var
  Code: Integer;
  Ps: String;
begin
  Result := '';
  { A FRESH INSTALL ONLY.  Inno remembers the tasks of the last install (UsePreviousTasks), so on an upgrade startprompt
    could read as chosen again and put back a start the administrator has since changed with SET.START.DEFAULT MENU.
    An upgrade keeps the start.default the site has, as Linux's offers what the site had.
    17 Nov 26 - four-version audit round 3 (P-1435, P-2329), as Linux's 14 Nov 26 upgrade: AND AN UPGRADE OF A TREE FROM BEFORE
    THE HOME SCREEN (DataTreeBeforeHome) KEEPS THE PROMPT, where every session of that release started; it used to send every
    account to the home screen.  Only when the tree has no start.default (that release wrote none); an account's own start
    setting is not touched.  The installer says which. }
  if not DataTreeWasAbsent then
  begin
    if not DataTreeBeforeHome then
      Exit;
    if FileExists(ExpandConstant('{#DataDir}\sdsys\start.default')) then
      Exit;
  end
  else if not WizardIsTaskSelected('startprompt') then
    Exit;
  Ps := ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe');
  if not Exec(Ps, '-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' +
                  ExpandConstant('{app}\set-start-default.ps1') + '" -AppDir "' +
                  ExpandConstant('{app}') + '" -DataDir "' +
                  ExpandConstant('{#DataDir}') + '"',
              '', SW_HIDE, ewWaitUntilTerminated, Code) then
    Code := -1;
  Log('SD: set-start-default.ps1 exited ' + IntToStr(Code));
  if Code = 0 then
  begin
    if not DataTreeWasAbsent then
      Result := 'New sessions start at the command prompt, as before this upgrade.' + #13#10#13#10;
    Exit;
  end;
  Result := 'New sessions still start at the home screen (code ' + IntToStr(Code) + '). See ' +
            ExpandConstant('{#DataDir}') + '\set-start-default.log' + #13#10#13#10;
end;

(* 26 Oct 26 - THE CONTEXT HELP, RELEASE_1.1 184.  The [?] buttons of the toolkit
   pages show records of the file context.help in the shared account; load-help.ps1
   runs LOAD.HELP to fill it from sdsys\helptext, at install and at upgrade (it
   replaces the shipped records and keeps the administrator's own).  Until this
   release neither the text nor this step shipped.

   IT NEVER STOPS THE INSTALL AND SAYS NOTHING ON THE INSTALLER'S SCREEN: a help box
   that is empty is not worth a message here, and the caveats live in the
   documentation.  The exit code goes to the setup log and the rest to
   load-help.log.  Codes: 0 loaded, 2 nothing to load into, 3 SD would not start,
   1 anything else. *)
procedure LoadContextHelp;
var
  Code: Integer;
  Ps: String;
begin
  Ps := ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe');
  if not Exec(Ps, '-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' +
                  ExpandConstant('{app}\load-help.ps1') + '" -AppDir "' +
                  ExpandConstant('{app}') + '" -DataDir "' +
                  ExpandConstant('{#DataDir}') + '"',
              '', SW_HIDE, ewWaitUntilTerminated, Code) then
    Code := -1;
  Log('SD: load-help.ps1 exited ' + IntToStr(Code) + '; see ' + ExpandConstant('{#DataDir}') + '\load-help.log');
end;

(* 13 Nov 26 - THE SHARED ACCOUNT'S DOCUMENTATION, RELEASE_1.1 252 (audit P-25) and 265.  Linux's SHARED-CONTENT, CHANGES-DOC and
   MANUALS-PDF: shared-docs.ps1 makes the shared account's pdf directory administrator-only, copies the changes document that sits beside
   this installer ({src}) and hands the pdf folder beside it to DOCS.INSTALL.  At install and at upgrade, after LoadContextHelp.
   NEVER STOPS THE INSTALL.  Codes: 0 done, 2 no shared account, 1 anything else - the only one the closing box mentions. *)
function SharedDocs: String;
var
  Code: Integer;
  Ps: String;
begin
  Result := '';
  Ps := ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe');
  if not Exec(Ps, '-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' +
                  ExpandConstant('{app}\shared-docs.ps1') + '" -AppDir "' +
                  ExpandConstant('{app}') + '" -DataDir "' +
                  ExpandConstant('{#DataDir}') + '" -SourceDir "' +
                  AddBackslash(ExpandConstant('{src}')) + '."',      { '.': a root folder (E:\) must not end in the backslash that escapes the quote }
              '', SW_HIDE, ewWaitUntilTerminated, Code) then
    Code := -1;
  Log('SD: shared-docs.ps1 exited ' + IntToStr(Code) + '; see ' + ExpandConstant('{#DataDir}') + '\shared-docs.log');
  if (Code = 0) or (Code = 2) then
    Exit;
  Result := 'The documentation in the shared account was not fully set up (code ' + IntToStr(Code) + '). See ' +
            ExpandConstant('{#DataDir}') + '\shared-docs.log' + #13#10#13#10;
end;

(* 19 Nov 26 - RELEASE_1.1 346, from Linux ce649c1a: THE EXAMPLE PROGRAMS ARE NOT PUT INTO ANY ACCOUNT HERE (owner, 19 Nov 2026: "wouldnt it
   be easier to just have the user load the examples rather than do it for every account.  most accounts will not need the examples"; of bp.edit,
   "respect the gate").  They are installed under sdsys\examples with the system, and a person types load.examples in their own account (or uses
   the home screen's Example programs tile) when the account has bp.edit; the administrator may name accounts.  An upgrade leaves the examples.bp
   an account already has as it is.  LoadExamples and load-examples.ps1 (16 Nov 26, Linux's EXAMPLES block) are gone; test-examples-units.py
   holds that they stay gone. *)

{ 18 Sep 26 - THE PASSWORD STEP IS GONE, RELEASE_1.1 64, AND WHAT FOLLOWS IS
  HISTORY IN FRONT OF LIVE CODE.  No SD session is opened at the end of an
  install, and nothing here asks for a password: there is no adopted account to
  give a credential to.  The one account is SDSYS, and it authenticates with its
  WINDOWS password, which install-sdsys.ps1 generates and prints before the
  wizard closes.  ***THE DEAD HALF OF finish-install.ps1 WENT WITH IT - the
  -WithPassword switch, -User, Invoke-PasswordStep and the two calls to it,
  which is the whole of what this function existed to launch.***  THE PARAGRAPHS
  BELOW ARE THE ONLY PLACE THE STEP'S REASONING IS RECORDED IN THIS FILE, so
  they stay: they say what the step WAS for, for the day somebody asks why. }

{ AND THE INSTALL ENDED IN AN SD SESSION, WHICH IS HOW THE PASSWORD WAS TAKEN.
  Owner's decision, 21 Aug 2026: the installing user's password was collected by
  leaving them in SD at the end of the install, not by an installer password
  page.  ADOPT created no Windows user and set no password, so the account it
  had just made had no credential, and LOGIN's require.credential asked for one
  before the prompt appeared.  This function only opened the door; the asking
  was SD's.

  ELEVATED, AND THEREFORE HERE RATHER THAN AS A "postinstall" [Run] CHECKBOX,
  which is what the approved plan called for.  The gravestone in the [Run]
  section above is why it is not.  Three things killed the old SDSYS password
  step; a postinstall checkbox fixes only the third:

    1. sd -internal needed a running server.  Answered - [Run] installs and
       starts the service before this, and the step that started SD itself when
       it had to was adopt-account.ps1, deleted with the tier teardown
       (RELEASE_1.1 64).  install-sdsys.ps1 needs no server at all.
    2. Inno logs a postinstall entry as "Run as: Original user", so it runs on
       the UNELEVATED token.  THIS ONE IS STILL FATAL AND IS THE WHOLE REASON
       FOR THE DIFFERENT SHAPE.  That token does not carry sdusers until the
       user signs out and back in, so it cannot open the data tree at all; and
       SecureCredStore has just locked $cred to SYSTEM and Administrators, so
       even if it could, !CRED_SET could not write the credential.  Setup's own
       token carries Administrators and both ACLs grant it.
    3. "nowait" meant the console vanished before anything could be read.
       SW_SHOW is the answer to that, and the ewNoWait note below says why
       not waiting is not the same fault twice.

  SD's own permission model needs no elevation for this - setting your OWN
  password takes the "own" branch in SET_ACC_PASSWORD and never reaches the
  administrator test - so what elevation buys is those two file ACLs and
  nothing else.  An elevated session still lands in the user's own account:
  the case that sent an elevated session to SDSYS was deleted from LOGIN on
  15 Aug 2026.

  A NEW CONSOLE, AND THAT IS FREE.  Setup is a GUI process with no console of
  its own, so Windows gives sd.exe one, and SW_SHOW makes it visible.

  ewNoWait, AND IT IS NOT THE "nowait" THAT KILLED THE OLD STEP.  That one hid
  a console for a command which exited at once, so the error vanished before
  anybody could read it.  This leaves a VISIBLE window running an INTERACTIVE
  session that stays until the person quits it - which is the owner's
  instruction in its own words: the password is collected "by leaving them in
  SD at the end of the install".  Waiting would instead hold the wizard open
  behind a prompt they have to know to type OFF at.

  CALLED AFTER THE CLOSING DIALOG, so the two do not compete: a modal box with
  focus while SD is asking for a password is how a password gets typed into the
  wrong window.

  A PROCEDURE, NOT A FUNCTION, and that is the honest shape.  Exec would answer
  whether the process STARTED, and nothing here can learn more than that - SD
  outlives this call, so whether a password was set is unknowable from Setup.
  The dialog therefore says what is about to be offered and how to get back to
  it, and there is no result worth returning. }
procedure RunFinishingStep;
var
  Code: Integer;
  Args: String;
begin
  { REWRITTEN 22 Aug 2026, owner: "put them both in one script, call sd for the
    password and then move on to the post validation", and put both AFTER the
    installer window has closed.  ONE OF THE TWO WENT IN RELEASE_1.1 64 - the
    password step, with the adopted account - so this launches the check.

    THIS USED TO Exec sd.exe DIRECTLY, from ssPostInstall.  Two faults came of
    that on a real install: the wizard stayed on screen behind the SD window,
    and the CHECK was a separate Finished-page tickbox, so ONE ACTION ASKED THE
    USER TWICE.  Setup launches ONE script, in ONE window, and that is still the
    answer to both faults.

    ELEVATED, AND THAT IS NOT A CHOICE.  The check runs on Setup's token because
    the password step needed it and the two shared one window: the gravestone in
    the Run section records why - an unelevated token does not carry sdusers
    until the user signs out, so it cannot open the data tree, and
    SecureCredStore had locked $cred to SYSTEM and Administrators.  THAT IS A
    REAL TRADE and is written up in finish-install.ps1's header: the check
    answers the database question about the ADMINISTRATOR token, says so twice
    on screen, and the Start Menu shortcut is the run that answers it properly
    after a sign-out.

    ewNoWait, so Setup does not sit behind the window it just opened.  Nothing
    waits on SD here any more, because nothing here starts one: the script's own
    wait, which is what used to sequence the two steps, went with the first of
    them.

    A PROCEDURE, NOT A FUNCTION.  Exec answers whether the process STARTED and
    nothing here can learn more: the script outlives this call, so what the
    check found is unknowable from Setup. }
  { 18 Sep 26 - -User AND -WithPassword ARE GONE FROM THIS CALL, RELEASE_1.1 64.
    -User named whose credential to set, and was then the account name the script
    looked for in $cred afterwards; -WithPassword was gated on PasswordStepWanted,
    which is deleted.  The script reads neither now, so passing them would be a
    call that says something its callee does not believe.  -AppDir stays, and is
    still passed rather than defaulted. }
  { 18 Sep 26, LATER THE SAME DAY - -SdsysCode IS NEW, AND IT IS WHAT MAKES THE
    WINDOW ASK FOR THE SDSYS PASSWORD.  It is install-sdsys.ps1's exit code as
    MakeSdsysAccount returned it - 0 it made the account, 2 it was already there -
    and finish-install.ps1 prompts on BOTH (the owner's second ruling, 18 Sep 26,
    later that day; corrected here 20 Sep 26, when this comment still said "only
    on 0").  On 2 an empty answer keeps the existing password, so a reinstall
    cannot overwrite a working one by accident.  AN INTEGER AND NOT A
    CREDENTIAL: nothing secret crosses this line.  The owner's ruling, after the
    first install to use the generated password: "never asked for or printed so
    no way to get in". }
  { 19 Sep 26 - AND WHO WAS ATTACHED, RELEASE_1.1 70.  -AttachUser and
    -AttachCode are the same shape as -SdsysCode above and carry the same
    guarantee: AN INTEGER AND A NAME, NEVER A CREDENTIAL.  The password itself
    is typed at MODIFY.PASSWORD's own hidden prompts inside that window, so
    nothing secret crosses this line either.

    THE NAME IS PASSED EXPLICITLY AND NEVER DEFAULTED, which is the whole of
    what the old -User parameter got wrong: it defaulted from the environment,
    and a wrong value sets a password on the WRONG ACCOUNT.  This is the same
    username constant AttachInstallerAccount used, so the account asked about
    is the account that was made. }
  Args := '-NoProfile -ExecutionPolicy Bypass -File "' +
          ExpandConstant('{app}\finish-install.ps1') + '" -AppDir "' +
          ExpandConstant('{app}') + '" -SdsysCode ' + IntToStr(SdsysCode) +
          ' -AttachUser "' + ExpandConstant('{username}') + '"' +
          ' -AttachCode ' + IntToStr(AttachCode);

  { 03 Dec 26 - THE SILENT INSTALL: the same step, hidden and waited for, with the answer file (which it reads, overwrites and
    deletes; its window asks nothing).  The PATH is passed, never a password.  Its exit code is logged: 0 done, 1 a password step
    failed or the file was refused, otherwise check-install's. }
  if SilentAnswerFile <> '' then
  begin
    Args := Args + ' -AnswerFile "' + SilentAnswerFile + '"';
    if not Exec(ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe'),
                Args, ExpandConstant('{#DataDir}'), SW_HIDE, ewWaitUntilTerminated, Code) then
      Log('SD: silent install - finish-install.ps1 could not be launched')
    else
      Log('SD: silent install - finish-install.ps1 exit ' + IntToStr(Code) + ' (its log: ' +
          ExpandConstant('{#DataDir}') + '\finish-install-silent.log)');
    Exit;
  end;

  if not Exec(ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe'),
              Args, ExpandConstant('{#DataDir}'), SW_SHOW,
              ewNoWait, Code) then
    { Not worth a message box - there is no wizard left to put one on, and the
      user has just been told to type "sd", which meets the same fault. }
    Log('finish-install.ps1 could not be launched');
end;

{ AFTER THE WIZARD HAS GONE, WHICH IS THE WHOLE POINT OF PUTTING IT HERE.
  Owner's instruction, 22 Aug 2026.  DeinitializeSetup runs as Setup terminates,
  with the wizard form already destroyed and Setup's ELEVATED token still held -
  the only hook that has both.  ssPostInstall has the token but runs with the
  wizard still on screen, and a postinstall Run entry runs after the window but
  on the UNELEVATED token, which the password step cannot use.

  IT FIRES ON A CANCELLED INSTALL TOO, hence the flag.  DeinitializeSetup is
  called however Setup ends - including when the user cancels on the first page
  - so without InstallReachedPostInstall this would open an SD session on a
  machine where nothing was installed. }
procedure DeinitializeSetup;
begin
  (* 23 Aug 2026 - "not WizardSilent" SHOULD NOW BE UNREACHABLE: InitializeSetup
     refuses a silent install outright, because SD does not support unattended
     installation (owner's ruling, same day).  It is kept as a second line of
     defence rather than tidied away, since what it guards is a password prompt
     opening with nobody to answer it - the exact fault that ruling came out of. *)
  if InstallReachedPostInstall and not WizardSilent then
    RunFinishingStep
  { 03 Dec 26 - a silent install runs it too, but only with the answer file InitializeSetup accepted (SilentAnswerFile);
    without one it never got this far. }
  else if InstallReachedPostInstall and WizardSilent and (SilentAnswerFile <> '') then
    RunFinishingStep;
end;

{ 28 Oct 26 - RELEASE_1.1 175: SecureOsUsers is GONE, and so is the shell permission list it locked.  os.users is retired (owner 23 Oct; S.63): SH and OS.EXECUTE are fields of
  the account's register record, which SDSYS's own ACL already protects.  An UPGRADED machine keeps its old sdsys\os.users, unread, and upgrade_gates copies it into the
  register once.

  Locking one object with a given script.  Called once per path rather than passing
  both, because -File binds a comma-joined argument in ways that are worth not
  depending on.  The name is historical - it was written for os.users and every
  script that locks a path now goes through it.  A separate function because
  Inno's Pascal Script has NO NESTED FUNCTIONS - declaring one inside another is
  "'BEGIN' expected" at the inner declaration, which does not name the cause. }
function LockOsUsersPath(Ps, Script, Target: String; var Code: Integer): Boolean;
begin
  if not Exec(Ps, '-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' +
                  Script + '" -Path "' + Target + '"',
              '', SW_HIDE, ewWaitUntilTerminated, Code) then
    Code := -1;
  Result := (Code = 0);
end;

{ 14 Nov 26 - RELEASE_1.1 293.  The same call with -KeepChildren, for the sdsys
  folder itself: sdusers may no longer add a name to it, and the children that
  still inherit keep their Modify.  secure-sysdirs.ps1 has the measurement. }
function LockKeepChildrenPath(Ps, Script, Target: String; var Code: Integer): Boolean;
begin
  if not Exec(Ps, '-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' +
                  Script + '" -Path "' + Target + '" -KeepChildren',
              '', SW_HIDE, ewWaitUntilTerminated, Code) then
    Code := -1;
  Result := (Code = 0);
end;

{ 17 Nov 26 - P-2914 (Linux S.100).  The same call with -AdminOnly, for sdsys\docs\admin: SYSTEM and Administrators only, no sdusers
  ACE at all, as Linux's docs/admin is 700 / 600 and owned by sdsys.  secure-sysdirs.ps1 has the grants. }
function LockAdminOnlyPath(Ps, Script, Target: String; var Code: Integer): Boolean;
begin
  if not Exec(Ps, '-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' +
                  Script + '" -Path "' + Target + '" -AdminOnly',
              '', SW_HIDE, ewWaitUntilTerminated, Code) then
    Code := -1;
  Result := (Code = 0);
end;

{ 14 Nov 26 - RELEASE_1.1 293.  Locks each sdsys entry in Names ('/' between
  them: no name has one, and test-usspelling reads a name between slashes as a
  name, not a word) with LockOsUsersPath, one call apiece as SecureSysdirs does, and returns
  the first path that failed, or '' when every one was locked. }
function LockSysdirNames(Ps, Script, Names: String; var Code: Integer): String;
var
  Rest, Name, Target: String;
  P: Integer;
begin
  Result := '';
  Rest := Names;
  while Rest <> '' do
  begin
    P := Pos('/', Rest);
    if P = 0 then
    begin
      Name := Rest;
      Rest := '';
    end
    else
    begin
      Name := Copy(Rest, 1, P - 1);
      Rest := Copy(Rest, P + 1, Length(Rest));
    end;
    Target := ExpandConstant('{#DataDir}\sdsys\') + Name;
    if not LockOsUsersPath(Ps, Script, Target, Code) then
    begin
      Result := Target;
      Exit;
    end;
  end;
end;

{ LOCK THE ACCOUNT DIRECTORIES.  PROJECT_STATUS.md section 8, "the B work".

  THE HOLE: the data tree grants sdusers Modify with (OI)(CI), so every account
  directory inherits it and any SD user can read and rewrite any other
  account's files outside SD.  Measured on the 16:54:55 install: from an
  ordinary session, listing another account's directory returned 6 entries and
  writing into it was allowed.

  SD ALREADY REFUSES THAT SESSION, so this aligns the file layer with the rule
  CPROC has enforced since 14 Aug 2026 rather than inventing a new one - LOGTO
  into that account answered "User not allowed in requested account" in the
  same measurement.

  TWO SCRIPTS, AND THE ORDER MATTERS.  secure-accounts.ps1 does the CONTAINER:
  it takes sdusers' inheritable Modify off user_accounts and leaves CREATOR
  OWNER inheritable, which is what lets CREATE.ACCOUNT populate a directory it
  has just made.  secure-account-dirs.ps1 then stamps each EXISTING account
  with its own sdu_<name>.  Container first: the second is pointless while the
  first is still handing out Modify to everybody.

  AFTER AdoptAccount, deliberately.  Adopt is what creates the installing
  user's own account, and running after it means that account is stamped by
  this step on the very install that creates it, rather than waiting for the
  next one.

  NEW accounts are stamped by CREATE.ACCOUNT itself (CREATEA's
  secure.account.dir), so this step is for the ones already on disk - which is
  why it runs unconditionally on every install rather than only on a fresh
  one. }
{ 20 Oct 26 - RELEASE_1.1 161.  THE GROUP ACCOUNTS' CONTAINER WAS NEVER LOCKED.
  This step named user_accounts only, so group_accounts kept the data tree's
  inheritable sdusers Modify (measured on the 23:04 install of 19 Oct: sdusers
  (I)(OI)(CI)(M)), although secure-accounts.ps1's header said it was run for
  both.  A group account whose own create-time stamp failed (message 10055: the
  account is still reported made) was therefore left with that inherited Modify,
  readable and writable by every SD user outside SD, and never repaired, since
  the re-apply below named user_accounts and sdu_ only.  The same two scripts
  now run over group_accounts with the group prefix CREATE.ACCOUNT GROUP uses
  (sdg_).  A failed stamp then fails closed: the directory inherits only SYSTEM,
  Administrators and CREATOR OWNER, nothing for other SD users.  The container
  keeps sdusers' AD (add a subdirectory) because CREATE.ACCOUNT runs as an
  unelevated SD user, in user_accounts too.  Linux found the same SHAPE in its
  group accounts (mails T1610, T1625); the mechanism there is file ownership. }
function SecureAccountRoot(Ps, Container, PerAccount, Root, GroupPrefix: String;
  var Code: Integer; var Hint: String): Boolean;
var
  Args: String;
begin
  Args := ' -Root "' + Root + '"';
  if GroupPrefix <> 'sdu_' then
    Args := Args + ' -GroupPrefix ' + GroupPrefix;

  Result := Exec(Ps, '-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' +
                 Container + '" -Path "' + Root + '"',
                 '', SW_HIDE, ewWaitUntilTerminated, Code) and (Code = 0);

  if Result then
    Result := Exec(Ps, '-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' +
                   PerAccount + '"' + Args,
                   '', SW_HIDE, ewWaitUntilTerminated, Code) and (Code = 0);

  if not Result then
    Hint := Hint +
            '    powershell -ExecutionPolicy Bypass -File "' + Container + '" -Path "' + Root + '"' + #13#10 +
            '    powershell -ExecutionPolicy Bypass -File "' + PerAccount + '"' + Args + #13#10;
end;

function SecureAccountDirs: String;
var
  Code, FailCode: Integer;
  Ps, Container, PerAccount, Hint: String;
  UserOk, GroupOk: Boolean;
begin
  Result := '';
  Code := 0;
  FailCode := 0;
  Hint := '';
  Ps := ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe');
  Container := ExpandConstant('{app}\secure-accounts.ps1');
  PerAccount := ExpandConstant('{app}\secure-account-dirs.ps1');

  UserOk := SecureAccountRoot(Ps, Container, PerAccount,
              ExpandConstant('{#DataDir}\user_accounts'), 'sdu_', Code, Hint);
  if not UserOk then
    FailCode := Code;
  GroupOk := SecureAccountRoot(Ps, Container, PerAccount,
              ExpandConstant('{#DataDir}\group_accounts'), 'sdg_', Code, Hint);
  if (not GroupOk) and (FailCode = 0) then
    FailCode := Code;

  if UserOk and GroupOk then
    Exit;

  { NAMED, NOT BURIED, like the credential store and the shell list: an ACL
    that is the whole of a control fails silently, and nothing else in the
    install would reveal it. }
  Result := 'The account directories were NOT locked (code ' + IntToStr(FailCode) + '). ' +
            'Run from an ELEVATED PowerShell prompt:' + #13#10#13#10 +
            Hint + #13#10;
end;

{ LOCK THE GLOBAL CATALOGUE.  PROJECT_STATUS.md 8, UPSTREAM_FIXES.md 7.

  gcat holds the object code every session executes - $LOGIN among it, which
  CPROC calls for EVERY session - and the data tree grants sdusers Modify, so
  without this any SD user can replace a program that runs in everybody's
  session or delete one and stop the machine signing in.

  IT REUSES LockOsUsersPath, which is generic despite the name: one path, one
  script, one exit code.  A second copy of four lines would only be a second
  place to fix.

  THE BASIC HALF IS NOT ENOUGH ON ITS OWN, which is why this exists as well.
  CATALOG and DELCAT now test K$ADMINISTRATOR, but a gate in a program protects
  that program; the ACL protects the directory from everything, including code
  not yet written.  secure-gcat.ps1's header carries the consequence: global
  cataloguing now needs a genuinely ELEVATED session. }
{ LOCK THE BATCH COMMAND LIST.  PROJECT_STATUS.md 7 step 9.

  THE SAME CONTROL AS THE SHELL LIST ABOVE, on a different file and against a
  different escalation.  SDSYS batch.jobs names, per account, the commands that
  account may run from the command line - which is how a scheduled job runs
  anything at all now that LOGIN admits a listed command instead of demanding an
  elevated session.  LOGIN reads it from the USER'S OWN process, so ordinary
  users must be able to READ it and must never be able to WRITE it: a user who
  can add a line to their own record grants themselves the command line.

  IT REUSES secure-osusers.ps1, which takes -Path and is not specific to
  os.users.  A second script would be a second thing to keep true.

  WHY NOT IN THE VOC, where section 8 designed it: SDSYS voc is inside the data
  tree, which grants sdusers Modify - measured 22 Aug 2026 by writing a file
  into it from an ordinary token - and a VOC record cannot carry an ACL of its
  own.  Then the list would be decoration, which is what happened to $CRED.

  TWO OBJECTS, TWO CALLS, and the dictionary for the reason SecureOsUsers gives:
  an administrator reads the list THROUGH it. }
function SecureBatchJobs: String;
var
  Code: Integer;
  Ps, Script, Store, Dict, Failed: String;
begin
  Result := '';
  Code := 0;
  Ps := ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe');
  Script := ExpandConstant('{app}\secure-osusers.ps1');
  Store := ExpandConstant('{#DataDir}\sdsys\batch.jobs');
  Dict := ExpandConstant('{#DataDir}\sdsys\batch.jobs.dic');

  Failed := '';
  if not LockOsUsersPath(Ps, Script, Store, Code) then
    Failed := Store
  else if not LockOsUsersPath(Ps, Script, Dict, Code) then
    Failed := Dict;

  if Failed = '' then
    Exit;

  Result := 'The batch command list was NOT locked (code ' + IntToStr(Code) + '). ' +
            'Run from an ELEVATED PowerShell prompt:' + #13#10#13#10 +
            '    powershell -ExecutionPolicy Bypass -File "' + Script + '" -Path "' + Store + '"' + #13#10 +
            '    powershell -ExecutionPolicy Bypass -File "' + Script + '" -Path "' + Dict + '"' + #13#10#13#10;
end;

function SecureGcat: String;
var
  Code: Integer;
  Ps, Script, Target, Objects, Failed: String;
begin
  Result := '';
  Code := 0;
  Ps := ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe');
  Script := ExpandConstant('{app}\secure-gcat.ps1');
  Target := ExpandConstant('{#DataDir}\sdsys\gcat');
  Objects := ExpandConstant('{#DataDir}\sdsys\gpl.bp.out');

  { gpl.bp.out BESIDE gcat - owner's instruction, 18 Aug 2026.  It holds the
    compiled objects the global catalogue is loaded FROM, and it measured
    sdusers:(I)(OI)(CI)(M) on the 11:27:32 install after gcat was already
    locked.  On its own it is the weaker path - planting an object there does
    nothing until an administrator re-catalogues it - but that is a delay, not
    a barrier, and nothing writes it after an install except a gpl.bp
    recompile, which is elevated anyway.

    Called once per path, like SecureOsUsers: -File binds a comma-joined
    argument in ways that are worth not depending on. }
  Failed := '';
  if not LockOsUsersPath(Ps, Script, Target, Code) then
    Failed := Target
  else if not LockOsUsersPath(Ps, Script, Objects, Code) then
    Failed := Objects;

  if Failed = '' then
    Exit;

  { NAMED, NOT BURIED, like the credential store and the shell list: this ACL
    is the whole of a control and it fails silently if the step does not run. }
  Result := 'The global catalog was NOT locked (code ' + IntToStr(Code) + '). ' +
            'Run from an ELEVATED PowerShell prompt:' + #13#10#13#10 +
            '    powershell -ExecutionPolicy Bypass -File "' + Script + '" -Path "' + Failed + '"' + #13#10#13#10;
end;

{ LOCK THE PCODE LIBRARY, and return what to tell the user if it did not
  happen.  PROJECT_STATUS.md 7 step 15.

  ONE LEVEL BELOW SecureGcat, AND THE PAIR IS THE POINT.  gcat decides which
  catalogued program runs for every session; <sysdir>\bin\pcode is the
  interpreter that runs it.  sysseg.c:189/193/279 reads that file whole into
  the shared segment at start-up and every session executes it through
  load_pcode() - so an SD user who could write it would run their own code in
  SDSYS's and an administrator's sessions from the next SD start.  It measured
  sdusers:(I)(OI)(CI)(M) on the 10:01:45 install, and the write was PROVED from
  an unelevated token rather than read off the ACE.

  ONE PATH, so no per-path loop: that directory holds only pcode and pcode.old.
  It must run AFTER the data-tree icacls, like every other lock here, or
  inheritance puts the Modify straight back. }
function SecurePcode: String;
var
  Code: Integer;
  Ps, Script, Target: String;
begin
  Result := '';
  Code := 0;
  Ps := ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe');
  Script := ExpandConstant('{app}\secure-pcode.ps1');
  Target := ExpandConstant('{#DataDir}\sdsys\bin');

  if LockOsUsersPath(Ps, Script, Target, Code) then
    Exit;

  { NAMED, NOT BURIED, like the global catalogue and the credential store: this
    ACL is the whole of a control and it fails silently if the step does not
    run. }
  Result := 'The pcode library was NOT locked (code ' + IntToStr(Code) + '). ' +
            'Run from an ELEVATED PowerShell prompt:' + #13#10#13#10 +
            '    powershell -ExecutionPolicy Bypass -File "' + Script + '" -Path "' + Target + '"' + #13#10#13#10;
end;

{ LOCK THE SEVEN SDSYS SYSTEM DIRECTORIES NOTHING WRITES, and return what to
  tell the user if it did not happen.  PROJECT_STATUS.md 7 step 15, on the
  OWNER'S RULING of 24 Aug 2026.

  THE REST OF THE INHERITED sdusers:(M) LIST, minus the one that is used.
  Everything under the data tree inherits sdusers:(OI)(CI)(M) from the [Run]
  icacls above; SecureGcat and SecurePcode took two of those back, and this
  takes seven more.  accounts is the account register, $map and messages and
  newvoc are read by the interpreter and by CREATE.ACCOUNT, bp and cat are
  SDSYS's own program library and catalogue, and sd.conf is the configuration
  every sd.exe reads at start-up.  A user who can write them can rewrite who
  exists, what SDSYS runs, and how the server is configured.

  ***$ipc IS DELIBERATELY ABSENT AND MUST NOT BE ADDED.***  It is the eighth
  member of that list and the ONE an ordinary session was measured writing -
  every session modifies $ipc\%0, PHANTOM writes its command there (sd.c:55),
  APISRVR:214 opens it.  Locking it breaks every session and every phantom.
  The measurement is probe-syswrites.ps1: 15 verbs including the spooler and
  the saved-list family, plus a separate PHANTOM pass, on the 15:14:28 install
  of 24 Aug 2026.

  ***THAT NAME IS WRITTEN BARE, WITHOUT ITS DIRECTORY, DELIBERATELY, AND SO
  MUST ANY OTHER DEVELOPMENT SCRIPT NAMED IN THIS FILE.***  assert-current.ps1
  decides whether a file on its $neverShipped list really ships by scanning
  THIS FILE and stage.py for the name preceded by a quote or a path separator
  - the test that tells a ship list from a passing remark.  Prefixing that
  probe with its directory here put a development-only script back under the
  guard and made the whole tree report stale because a COMMENT mentioned it,
  measured 24 Aug 2026.  A script that really ships is quoted in stage.py's
  tuple and expanded from the app directory below; anything else gets a bare
  name.  (And that constant is not spelled out here either - Pascal comments
  do not nest, so ITS closing brace would end this one.)

  SEVEN CALLS, NOT ONE, and not a Pascal array either.  LockOsUsersPath is
  generic despite its name and passes ONE -Path, which is what SecureOsUsers
  and SecureGcat already do for their two: -File binds a comma-joined argument
  in ways that are worth not depending on.  No array is used anywhere in this
  file and this is not the place to find out how Inno's Pascal Script handles
  one.

  sd.conf IS A FILE AND THE OTHER SIX ARE DIRECTORIES.  The script branches on
  PSIsContainer because (OI) and (CI) are container-inherit flags and icacls
  REFUSES them on a file; nothing is needed here, but it is the reason this
  list may not be reordered into something that assumes all seven are alike.

  IT MUST RUN AFTER THE DATA-TREE icacls, like every other lock here, or
  inheritance puts the Modify straight back.  ssPostInstall is after the whole
  Run section, so that ordering is structural rather than a rule about where
  to put a line. }
function SecureSysdirs: String;
var
  Code: Integer;
  Ps, Script, Failed: String;
  Accounts, Map, Messages, Newvoc, Bp, Cat, Conf, Voc, VocRm, VocRmSaved, ConfTable, VocTpl: String;
  ErrLog, Root: String;   { 14 Nov 26 - RELEASE_1.1 293 }
  Stacks: String;         { 14 Nov 26 - RELEASE_1.1 301 }
  DocsAdmin, AdminSwitch: String;   { 17 Nov 26 - P-2914 }
begin
  Result := '';
  Code := 0;
  Ps := ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe');
  Script := ExpandConstant('{app}\secure-sysdirs.ps1');

  Accounts := ExpandConstant('{#DataDir}\sdsys\accounts');
  Map      := ExpandConstant('{#DataDir}\sdsys\$map');
  Messages := ExpandConstant('{#DataDir}\sdsys\messages');
  Newvoc   := ExpandConstant('{#DataDir}\sdsys\newvoc');
  Bp       := ExpandConstant('{#DataDir}\sdsys\bp');
  Cat      := ExpandConstant('{#DataDir}\sdsys\cat');
  Conf     := ExpandConstant('{#DataDir}\sd.conf');

  { 22 Sep 26 - voc AND gpl.bp ADDED, RELEASE_1.1 104.  They were the only two of
    SDSYS's inherited-Modify directories left open, and nothing had ever asked
    whether anything writes them: probe-syswrites.ps1's own root list stopped at
    the same seven this function did.  Both were measured 22 Sep 2026 carrying
    ace\sdusers = Modify while their six siblings read no ordinary-user write.

    THE EVIDENCE IS THE SAME KIND THE OTHER SEVEN HAVE.  probe-syswrites.ps1 was
    extended with both paths and run unelevated: an ordinary user's session and a
    separate PHANTOM pass each changed ONLY $ipc\%0 - voc and gpl.bp untouched in
    both.  So they meet secure-sysdirs.ps1's criterion, "directories that nothing
    writes", which is the whole justification for locking any of them.

    WHY LOCKING THEM DOES NOT BREAK THE THINGS THAT DO WRITE THEM.  SDSYS's own
    VOC is rewritten by UPDATE.ACCOUNT / $LOGIN mode 2 run IN SDSYS, and GPL.BP is
    written when the BASIC is recompiled - both administrator actions, and
    Administrators keep Modify through the grant secure-sysdirs.ps1 leaves in
    place.  $ipc is still deliberately NOT here; see that script's header, which
    records it as the one target an ordinary session was measured writing. }
  Voc      := ExpandConstant('{#DataDir}\sdsys\voc');
  { 9 Nov 26 - gpl.bp IS NOT LOCKED HERE ANY MORE: it is never installed (owner,
    "the gpl.bp and c source should never be installed just distributed with the
    installer"; stage.py SDSYS_BUILD_SEED), so there is nothing to lock. }

  { 7 Nov 26 - THE VOC DELETION LIST (from Linux 29c4a48f, S.87; RELEASE_1.1 197).
    voc_removed is SD's own list of records it no longer ships; voc_removed.saved
    holds the copies an update saved before it removed one, which the
    administrator's RESTORE.VOC puts back into an account.  NEITHER MAY BE
    WRITABLE BY AN ORDINARY SESSION: a user who could add a "saved copy" would
    have the administrator restore a record of the user's choosing into another
    account, and one who could edit the list would have every update delete
    what it names.  On Linux both are the sdsys user's, mode 755, so only an
    update run by sdsys saves a copy and removes a record; this is the same
    rule.  An ordinary user's own VOC refresh then saves nothing and so removes
    nothing (message 12909), and the installer's UPDATE.ACCOUNTS ALL, run
    elevated, does the removals. }
  VocRm      := ExpandConstant('{#DataDir}\sdsys\voc_removed');
  VocRmSaved := ExpandConstant('{#DataDir}\sdsys\voc_removed.saved');

  { 10 Nov 26 - THE TABLE OF sd.conf's PARAMETERS (from Linux S.75 A6; RELEASE_1.1
    218).  TOOL.CONFIG shows it to the administrator; the helper that writes
    sd.conf keeps its own list, so a changed table cannot widen what SET.CONFIG
    writes, but it could make the page tell the administrator a wrong range or a
    wrong reason.  Locked, like sd.conf itself, rather than left inheriting
    sdusers Modify from sdsys. }
  ConfTable  := ExpandConstant('{#DataDir}\sdsys\config.table');

  { 12 Nov 26 - VOC_TEMPLATE IS INSTALLED AGAIN (RELEASE_1.1 266; owner, 12 Nov:
    "Yes, install it", for parity with Linux).  UPDATE.ACCOUNTS refreshes SDSYS's
    own VOC from it, so whoever could write it would put records into the
    administrator's VOC.  Locked like newvoc, which feeds every other account. }
  VocTpl     := ExpandConstant('{#DataDir}\sdsys\voc_template');

  Failed := '';
  if not LockOsUsersPath(Ps, Script, Accounts, Code) then
    Failed := Accounts
  else if not LockOsUsersPath(Ps, Script, Map, Code) then
    Failed := Map
  else if not LockOsUsersPath(Ps, Script, Messages, Code) then
    Failed := Messages
  else if not LockOsUsersPath(Ps, Script, Newvoc, Code) then
    Failed := Newvoc
  else if not LockOsUsersPath(Ps, Script, Bp, Code) then
    Failed := Bp
  else if not LockOsUsersPath(Ps, Script, Cat, Code) then
    Failed := Cat
  else if not LockOsUsersPath(Ps, Script, Conf, Code) then
    Failed := Conf
  else if not LockOsUsersPath(Ps, Script, Voc, Code) then
    Failed := Voc
  else if not LockOsUsersPath(Ps, Script, VocRm, Code) then
    Failed := VocRm
  else if not LockOsUsersPath(Ps, Script, VocRmSaved, Code) then
    Failed := VocRmSaved
  else if not LockOsUsersPath(Ps, Script, ConfTable, Code) then
    Failed := ConfTable
  else if not LockOsUsersPath(Ps, Script, VocTpl, Code) then
    Failed := VocTpl;

  { 14 Nov 26 - THE REST OF sdsys, AND THE FOLDER ITSELF (RELEASE_1.1 293, Linux
    parity: there sdsys is 755 and only errlog, prt, dumps and $ipc are group
    writable, mail 1535).  These fifteen still inherited sdusers Modify, and an
    ordinary account could create files in sdsys.  probe-syswrites.ps1 on the VM,
    14 Nov 2026 08:43 (an unelevated session and a PHANTOM): only $ipc\%0 was
    written; every name below was untouched.  $hold and $hold.dic too (Linux keeps
    both 755, mail 14 Nov 17:35): a hold file goes to the ACCOUNT's own $hold, a
    relative path (to_file.c:238), so only SDSYS's own sessions use these.  LEFT
    OPEN, deliberately: $ipc (every session writes it), errlog (every session
    appends to it), prt, and dumps and pstmp, which their own scripts secure. }
  { 14 Nov 26 - RELEASE_1.1 301: stacks, SDSYS's command history.  CPROC makes
    <account dir>\stacks at the first logout of an account whose VOC has
    $COMMAND.STACK, and SDSYS's account dir is sdsys, so it appeared at runtime
    and inherited sdusers Modify from the folder lock's inherit-only grant: an
    ordinary user could write the history SDSYS recalls and re-runs.  On Linux
    root makes it, 755.  Made here, empty, so it can be locked with the rest;
    only SDSYS's own (elevated) sessions write it, through Administrators. }
  Stacks := ExpandConstant('{#DataDir}\sdsys\stacks');
  if (Failed = '') and not DirExists(Stacks) then
    ForceDirectories(Stacks);
  if Failed = '' then
    Failed := LockSysdirNames(Ps, Script,
      'syscom/terminfo/terminfo.src/helptext/dir_dict/licence/contrib/' +
      'agent-pack/bp.out/pcode.out/stacks/' +
      'examples/' +
      'docs/' +
      'dict.dic/voc.dic/$map.dic/accounts.dic/$hold/$hold.dic', Code);

  { 17 Nov 26 - P-2914, THE AI LINE'S DOCUMENTATION (Linux S.100; owner, 1 Nov 2026: "install the user/admin docs too ... with the
    caveat that the admin doc should only be available to the admin").  stage.py ships docs\user and docs\admin from the documentation
    repository; docs is locked above like agent-pack (sdusers read, administrators write), which docs\user inherits.  docs\admin is then
    taken from sdusers altogether: SYSTEM and Administrators only, as Linux's is 700 / 600 for the sdsys user.  gpl.bp tk_aidocs also asks
    the kernel for the administrator before it looks there.  On an upgrade upgrade.iss replaces docs whole, and this re-locks it. }
  DocsAdmin := ExpandConstant('{#DataDir}\sdsys\docs\admin');
  if (Failed = '') and not LockAdminOnlyPath(Ps, Script, DocsAdmin, Code) then
    Failed := DocsAdmin;

  { errlog is not shipped: the first process that logs creates it, in sdsys.
    Once the folder is locked an ordinary session could not, so it is made here,
    empty, before the lock, as Linux's installer touches it; it inherits Modify. }
  ErrLog := ExpandConstant('{#DataDir}\sdsys\errlog');
  if (Failed = '') and not FileExists(ErrLog) then
    SaveStringToFile(ErrLog, '', False);

  Root := ExpandConstant('{#DataDir}\sdsys');
  if (Failed = '') and not LockKeepChildrenPath(Ps, Script, Root, Code) then
  begin
    Result := 'The SD Core system folder was NOT locked (code ' + IntToStr(Code) + '): ' +
              Root + '. Run from an ELEVATED PowerShell prompt:' + #13#10#13#10 +
              '    powershell -ExecutionPolicy Bypass -File "' + Script + '" -Path "' + Root + '" -KeepChildren' + #13#10#13#10;
    Exit;
  end;

  if Failed = '' then
    Exit;

  { NAMED, NOT BURIED, like the global catalogue and the credential store: this
    ACL is the whole of a control and it fails silently if the step does not
    run.  The path that failed is named because TWELVE are attempted (seven until
    22 Sep 2026, then voc and gpl.bp - RELEASE_1.1 104; voc_removed and
    voc_removed.saved from 7 Nov 2026 - RELEASE_1.1 197; config.table from 10 Nov
    2026 - RELEASE_1.1 218; voc_template from 12 Nov 2026 - RELEASE_1.1 266) and the manual command
    below is only worth anything if it says which one. }
  if Failed = DocsAdmin then
    AdminSwitch := ' -AdminOnly'
  else
    AdminSwitch := '';
  Result := 'An SD Core system directory was NOT locked (code ' + IntToStr(Code) + '): ' +
            Failed + '. Run from an ELEVATED PowerShell prompt:' + #13#10#13#10 +
            '    powershell -ExecutionPolicy Bypass -File "' + Script + '" -Path "' + Failed + '"' + AdminSwitch + #13#10#13#10;
end;

{ 14 Nov 26 - RELEASE_1.1 293, FOUND BY THE FIRST RUN OF verify-sysdiracl ON THE 15:38 INSTALL.  start.default is the one name of
  the eighteen that is not in the staged tree: SET.START.DEFAULT (SetStartDefault) writes it, AFTER SecureSysdirs.  It was in
  LockSysdirNames' list, secure-sysdirs.ps1 refuses a path that is not there (exit 2), and LockSysdirNames stops at the first
  failure - so it skipped every name after it, the errlog creation and the folder lock, and the install reported nothing that
  reached the closing page.  Eleven rows of the verifier were red.  It is now locked HERE, after SetStartDefault, on every
  install, when the file exists (a kept one is locked too).  Where there is none, there is nothing to lock. }
function LockStartDefault: String;
var
  Code: Integer;
  Ps, Script, Target: String;
begin
  Result := '';
  Target := ExpandConstant('{#DataDir}\sdsys\start.default');
  if not FileExists(Target) then
    Exit;
  Ps := ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe');
  Script := ExpandConstant('{app}\secure-sysdirs.ps1');
  if not LockOsUsersPath(Ps, Script, Target, Code) then
    Result := 'The SD Core start setting was NOT locked (code ' + IntToStr(Code) + '): ' + Target +
              '. Run from an ELEVATED PowerShell prompt:' + #13#10#13#10 +
              '    powershell -ExecutionPolicy Bypass -File "' + Script + '" -Path "' + Target + '"' + #13#10#13#10;
end;

{ 17 Nov 26 - FOUND ON THE FRESH INSTALL OF 17 Nov (icacls): SDSYS's OWN examples.bp AND examples.bp.out were writable by every SD user.
  LOAD.EXAMPLES (LoadExamples, AFTER SecureSysdirs) makes them in sdsys, SDSYS's account directory, so they inherited the folder's
  inherit-only sdusers Modify, while bp.out beside them reads sdusers (RX).  Linux's sdsys is the sdsys user's, 755, so no other user can
  write them there.  Locked HERE, after LoadExamples, as bp.out is (sdusers read, administrators write), on every install and upgrade,
  each only when it exists (LOAD.EXAMPLES may have failed; secure-sysdirs.ps1 refuses a missing path), as LockStartDefault does.
  SDSYS's own LOAD.EXAMPLES and REMOVE.EXAMPLES run elevated and keep their write through Administrators.
  19 Nov 26 - RELEASE_1.1 346: the installer no longer runs LOAD.EXAMPLES, so on a fresh install neither file exists and this does nothing;
  it stays for an upgrade over a tree an earlier release (or the administrator) gave them to. }
function LockSdsysExamples: String;
var
  Code: Integer;
  Ps, Script, Rest, Name, Target: String;
  P: Integer;
begin
  Result := '';
  Ps := ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe');
  Script := ExpandConstant('{app}\secure-sysdirs.ps1');
  Rest := 'examples.bp/examples.bp.out';
  while Rest <> '' do
  begin
    P := Pos('/', Rest);
    if P = 0 then
    begin
      Name := Rest;
      Rest := '';
    end
    else
    begin
      Name := Copy(Rest, 1, P - 1);
      Rest := Copy(Rest, P + 1, Length(Rest));
    end;
    Target := ExpandConstant('{#DataDir}\sdsys\') + Name;
    if DirExists(Target) then
      if not LockOsUsersPath(Ps, Script, Target, Code) then
        Result := Result + 'SDSYS''s example programs were NOT locked (code ' + IntToStr(Code) + '): ' + Target +
                  '. Run from an ELEVATED PowerShell prompt:' + #13#10#13#10 +
                  '    powershell -ExecutionPolicy Bypass -File "' + Script + '" -Path "' + Target + '"' + #13#10#13#10;
  end;
end;

{ LOCK THE CREDENTIAL STORE, and return what to tell the user if it did not
  happen.  PROJECT_STATUS.md 7 step 6.

  WHAT IT PREVENTS IS WRITING, NOT READING.  $CRED holds a per-account salt
  and an Argon2 verifier, never a password.  The data tree grants sdusers
  Modify, and inherited onto the credential store that lets any SD user
  OVERWRITE another account's verifier with one derived from a password they
  chose, then authenticate through the API as that account - a straight
  privilege escalation, where reading an Argon2 verifier is worth little.
  It stays reachable by everything that needs it: API sessions are forked by
  sdwind, which runs as LocalSystem, and MODIFY.PASSWORD is an administration
  verb run from an elevated session.

  IT MUST RUN AFTER THE DATA-TREE icacls, or inheritance puts that Modify
  straight back.  ssPostInstall is after the whole Run section, so that
  ordering is structural here rather than a rule about where to put a line.

  THE PATH IS DOUBLE QUOTED, LIKE EVERY OTHER SCRIPT ARGUMENT IN THIS FILE.
  CORRECTED 17 Aug 2026, and the comment it replaces had been wrong since the
  step was written.  That comment said the path had to be SINGLE quoted
  because "PowerShell EXPANDS $CRED inside a double-quoted string", leaving
  -Path as ...\sdsys\ with the step reporting success.

  THAT IS TRUE OF -Command AND FALSE OF -File, AND THIS IS -File.  Measured
  17 Aug 2026, driving powershell.exe from a batch file so the command line
  reaches it as raw as Inno's does, with a probe script that printed its own
  argument:

    -File    -Path '...\sdsys\$CRED'   ->  ['...\sdsys\$CRED']  151 chars
    -File    -Path "...\sdsys\$CRED"   ->  [...\sdsys\$CRED]    149 chars
    -Command -Path "...\sdsys\$CRED"   ->  [...\sdsys\]         144 chars

  So -File never runs the argument through the expression parser: it neither
  expands $CRED nor strips single quotes, and the shipped single quotes
  arrived as part of the value.  Test-Path then failed and secure-cred.ps1
  exited 2 saying "does not exist - nothing secured" - correctly, on a path
  that really did not exist.  The escape the status file proposed instead,
  a backtick before the $, is wrong for the same reason: -File delivers the
  backtick literally too.

  AND THE EXIT CODE IS CHECKED, which is why this is here and not in Run.
  The step was copied from secure-audit.ps1, including its deliberate absence
  of a check - but that rationale does not carry across.  A missed audit ACL
  leaves an editable trail, which is the pre-16-Aug behaviour; a missed
  credential ACL leaves an escalation open, and it did, silently, for a whole
  session.  A Run entry discards the exit code (this file records the same
  mistake being made about the OpenSSH entry), so checking it means Exec. }
{ PUT EVERY NON-ADMINISTRATOR SD ACCOUNT BACK INTO sdsshonly, and return what
  to tell the user if it did not happen.  PRE_RELEASE_FIXES 135.

  WHY IT IS NEEDED AT ALL.  The uninstaller deletes sdsshonly outright, and a
  Windows local group takes its membership with it.  This install recreated the
  group and deny-logon.ps1 has just reapplied SeDenyInteractiveLogonRight and
  SeDenyRemoteInteractiveLogonRight to it - correctly, and to a group with
  NOBODY IN IT.  Without this step every account that was confined to ssh
  silently gets the console and Remote Desktop back, and the box below tells
  the reader their accounts are untouched while it is true of the data and
  false of the access.

  ***IT IS IN [Code] AND NOT [Run] FOR SecureCredStore's REASON***, written out
  where that one is: a Run entry discards the exit code, and this is a step
  whose silent failure is a privilege escalation rather than a degraded
  install.  Any non-zero is reported in the closing box.

  ***AFTER AdoptAccount, DELIBERATELY.***  Adopt is the install's own writer
  into the register, so running after it means the register this reads is the
  finished one.  The adopted user is an administrator - the installer required
  elevation to get here - so the script skips them by the same rule CREATEA
  uses, and the ordering costs nothing either way.

  IT READS THE REGISTER RATHER THAN ANY LOCAL GROUP, on the owner's ruling of
  2 Sep 2026, because the same repair has to work when SD is MOVED to a new
  computer and the only thing that arrives is the data tree.  The script's own
  header carries that reasoning. }
function RestoreSshOnly: String;
var
  Code: Integer;
  Ps, Script, Data: String;
begin
  Result := '';
  Code := 0;
  Ps := ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe');
  Script := ExpandConstant('{app}\restore-sshonly.ps1');
  Data := ExpandConstant('{#DataDir}');

  if not FileExists(Script) then
  begin
    Result := 'The ssh-only confinement could NOT be restored: restore-sshonly.ps1 ' +
              'is not installed.' + #13#10#13#10;
    Exit;
  end;

  if not Exec(Ps, '-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' +
                  Script + '" -DataDir "' + Data + '"',
              '', SW_HIDE, ewWaitUntilTerminated, Code) then
    Code := -1;

  if Code = 0 then
    Exit;

  { Exit 2 is "could not measure and did nothing" and exit 1 is "a repair
    failed"; both leave accounts unconfined, so both say the same thing to the
    reader and the code distinguishes them for whoever reads the log. }
  Result := 'The ssh-only confinement was NOT restored (code ' + IntToStr(Code) + '). ' +
            'Run from an ELEVATED PowerShell prompt:' + #13#10#13#10 +
            '    powershell -ExecutionPolicy Bypass -File "' + Script + '" -DataDir "' + Data + '"' + #13#10#13#10;
end;

function SecureCredStore: String;
var
  Code: Integer;
  Ps, Script, Store: String;
begin
  Result := '';
  Ps := ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe');
  Script := ExpandConstant('{app}\secure-cred.ps1');
  Store := ExpandConstant('{#DataDir}\sdsys\$cred');

  if not Exec(Ps, '-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' +
                  Script + '" -Path "' + Store + '"',
              '', SW_HIDE, ewWaitUntilTerminated, Code) then
    Code := -1;

  if Code = 0 then
    Exit;

  { NAMED, NOT BURIED.  Anything other than 0 means other SD users can still
    overwrite each other's stored credentials, so the one thing this must not
    do is finish quietly.  The recovery is the same script the installer
    itself ran, so the user gets the same code path rather than a hand-built
    icacls line that could grant something subtly different. }
  Result := 'The credential store was NOT locked (code ' + IntToStr(Code) + '). ' +
            'Run from an ELEVATED PowerShell prompt:' + #13#10#13#10 +
            '    powershell -ExecutionPolicy Bypass -File "' + Script + '" -Path "' + Store + '"' + #13#10#13#10;
end;

{ ---------------------------------------------------------------------------
  The closing summary box
  --------------------------------------------------------------------------- }

{ 20 Sep 26 - THE GetSystemMetrics IMPORT THAT STOOD HERE (SM_CYSCREEN, for the
  popup's overflow test) IS GONE: ShowFinishedReport measures the wizard PAGE, not
  the desktop. }

{ A CUSTOM FORM RATHER THAN MsgBox, BECAUSE MsgBox HAS NO WIDTH TO SET.
  Owner, 23 Aug 2026: "this dialog is very tall, can it be made wider and
  shorter?"  Windows sizes a message box itself and Inno exposes no control
  over it, so the only way to widen this one is to stop calling MsgBox.

  MEASURED BEFORE IT WAS BUILT, BECAUSE WIDENING ALONE DOES NOT DO IT.  The
  healthy-install text, Segoe UI 9pt, wrapped with TextRenderer.MeasureText:

      450px text column            675px tall   <- about what MsgBox chose
      800px text column            555px tall   <- widening buys 120px, 18%
      800px, blank lines collapsed 345px        <- the other 210px is spacing

  So the FIFTEEN BLANK SEPARATOR LINES cost more height than the narrow column
  does, and a wider MsgBox - if there were such a thing - would still have been
  tall.  This draws each paragraph as its own control with a SEVEN pixel gap in
  place of a fifteen pixel empty line, which is what actually makes it short.

  IT CHANGES NOT ONE WORD OF THE MESSAGE.  The split is on the blank lines the
  string already contains, so every fragment assembled above still reads the
  same and still concatenates the same way - the blank lines become layout
  instead of characters.  DO NOT "SIMPLIFY" THIS INTO A SINGLE MEMO: a memo
  renders those blank lines and the box goes straight back to being tall.

  THE WIDTH IS MEASURED, NOT CHOSEN.  On the owner's screen the MsgBox came out
  454x885 and the first attempt at this - ScaleX(820) - came out 1413x493,
  which he called "way too wide".  His instruction was halfway between the two,
  so ScaleX(542): measured 940x557 on the same screen.  Height is down 37% and
  the width is his.  Re-measure before changing it rather than nudging it.

  THE MEMO IS STILL HERE AS A FALLBACK, DELIBERATELY.  A label stack cannot
  scroll - Inno's scripting exposes no TScrollBox - so on a short screen, or an
  install unlucky enough to raise every warning above at once, the stack can be
  taller than the desktop with no way to reach the bottom.  When it does not
  fit this falls back to a scrolling memo holding the same string, which is no
  worse than what shipped before.

  ***20 Sep 26 - THIS IS NO LONGER A POPUP.*** The owner, seeing this box, a
  second box for the sshd_config result, and then the wizard's own last page:
  "Can the information on the two popups be consolidated into the final
  screen".  The procedure below keeps everything above that still applies - the
  paragraph split on blank lines, the seven-pixel gap, and the scrolling-memo
  fallback for a stack that will not fit - but draws it ON THE FINISHED PAGE, in
  place of the stock label, instead of on a custom form.  What changed with the
  move: (1) THERE IS NO TPanel HOST, because a panel paints its own grey
  background and the modern wizard's last page is white, so the paragraphs are
  parented to the page directly; (2) the overflow test is the PAGE'S height, not
  the screen's, since the page is fixed-size and a stack that fits the desktop
  can still fall off the bottom of it; (3) the label stack is held in an array
  so it can be freed when the memo takes over.  THE MEMO FALLBACK MATTERS MORE
  NOW THAN IT DID: the label it replaces clips silently, and what gets clipped
  is the tail of the report - which is where the repair commands are. }
procedure ShowFinishedReport(const Msg: String);
var
  Page: TWinControl;
  Para: array[0..63] of TNewStaticText;
  Memo: TNewMemo;
  Rest, Chunk, Plain, AfterText: String;
  N, I, P, Y, TextW, GapY, MaxH, L, T, KeepN, WarnBottom, WarnTop, WarnH, Avail, WarnLabelsFrom: Integer;
  WarnText: String;
  WarnSeen: Boolean;
  WarnMemo: TNewMemo;
begin
  { 21 Nov 26 - the owner's rule (see WarnReport): a paragraph that starts with !! is a WARNING and is drawn bold and red.  The marks are
    taken out of what goes to the log and to the scrolling memo, whose plain text keeps the warning's own capital letters.
    AND THE RED SURVIVES THE OVERFLOW (VM sit11, 21 Nov, the owner's screenshot of an ordinary UPGRADE page: this page is small, so the report
    already falls back to the scrolling memo - plain, no colour - on a plain upgrade, and a Keep reinstall's page is longer).  So when the page
    does not fit, the labels up to the LAST warning stay (the first line and the red block, as labels) and only what comes after them goes
    into the scrolling memo, below them; the whole page goes to the memo only if the warnings alone take more than 60 percent of it. }
  KeepN := 0;
  WarnBottom := 0;
  WarnTop := 0;
  WarnLabelsFrom := 0;
  WarnText := '';
  WarnSeen := False;
  AfterText := '';
  Plain := Msg;
  StringChange(Plain, '!!', '');

  { 24 Sep 26 - THE PAGE IS ALSO WRITTEN TO A FILE, RELEASE_1.1 110.  An install
    on the owner's test machine said SDSYS "could NOT" be created, with a code;
    by the time anybody asked, nobody remembered the wording, and the code was
    the one fact that would have told a script that failed (1) from one that
    never started (-1).  Appended, never replaced, so a second install does not
    erase the first one's record.  The data tree is locked to administrators,
    and nothing on this page is a secret - the SDSYS password is never in it.
    A failed write changes nothing on screen: this page is the report, and the
    file is its copy. }
  SaveStringToFile(ExpandConstant('{#DataDir}\install-summary.log'),
                   '=== ' + GetDateTimeString('yyyy-mm-dd hh:nn:ss', '-', ':') +
                   '  the Finished page said:' + #13#10 + Plain + #13#10#13#10, True);

  Page := WizardForm.FinishedLabel.Parent;
  L := WizardForm.FinishedLabel.Left;
  T := WizardForm.FinishedLabel.Top;
  TextW := WizardForm.FinishedLabel.Width;
  MaxH := Page.ClientHeight - T - ScaleY(8);
  GapY := ScaleY(7);

  WizardForm.FinishedLabel.Visible := False;

  N := 0;
  Y := 0;
  Rest := Msg;
  while (Rest <> '') and (N < 64) do
  begin
    P := Pos(#13#10#13#10, Rest);
    if P = 0 then
    begin
      Chunk := Rest;
      Rest := '';
    end
    else
    begin
      Chunk := Copy(Rest, 1, P - 1);
      Rest := Copy(Rest, P + 4, Length(Rest));
    end;

    { Every optional fragment ends with a blank line, so an empty chunk is the
      normal case rather than a malformed message. }
    if Trim(Chunk) = '' then
      Continue;

    Para[N] := TNewStaticText.Create(WizardForm);
    Para[N].Parent := Page;
    Para[N].AutoSize := False;
    Para[N].WordWrap := True;
    Para[N].Left := L;
    Para[N].Top := T + Y;
    Para[N].Width := TextW;
    { 21 Nov 26 - a WARNING paragraph: bold and red, set BEFORE the caption so AdjustHeight measures the bold text. }
    if Copy(Chunk, 1, 2) = '!!' then
    begin
      Chunk := Copy(Chunk, 3, Length(Chunk));
      { 21 Nov 26 - RELEASE_1.1 370: remember where the first warning starts (the labels above it stay) and every paragraph from there to
        the last warning, for the red memo that takes over when the warnings alone are most of the page. }
      if not WarnSeen then
      begin
        WarnSeen := True;
        WarnTop := Y;
        WarnLabelsFrom := N;        { this label is the first warning's }
      end
      else
        WarnText := WarnText + AfterText;      { a plain paragraph between two warnings }
      WarnText := WarnText + Chunk + #13#10#13#10;
      Para[N].Font.Style := [fsBold];
      Para[N].Font.Color := clRed;
      Para[N].Caption := Chunk;
      Para[N].AdjustHeight();
      Y := Y + Para[N].Height + GapY;
      N := N + 1;
      KeepN := N;                  { the labels up to here stay if the page overflows }
      WarnBottom := Y - GapY;      { and here is where they end }
      AfterText := '';             { what follows the LAST warning starts again }
      Continue;
    end;
    Para[N].Caption := Chunk;
    Para[N].AdjustHeight();
    Y := Y + Para[N].Height + GapY;
    N := N + 1;
    AfterText := AfterText + Chunk + #13#10#13#10;
  end;

  { No trailing gap under the last paragraph. }
  if Y > GapY then
    Y := Y - GapY;

  { More than 64 paragraphs is not a real install, but it is not allowed to
    silently drop the tail either: Rest <> '' sends it to the memo too. }
  if (Y > MaxH) or (Rest <> '') then
  begin
    if (KeepN > 0) and (Rest = '') and (WarnBottom * 10 <= MaxH * 6) then
    begin
      { 21 Nov 26 - the red block stays as labels; only what follows it is scrolled, in a memo under it. }
      for I := KeepN to N - 1 do
        Para[I].Free();
      Memo := TNewMemo.Create(WizardForm);
      Memo.Parent := Page;
      Memo.Left := L;
      Memo.Top := T + WarnBottom + GapY;
      Memo.Width := TextW;
      Memo.Height := MaxH - WarnBottom - GapY;
      Memo.ReadOnly := True;
      Memo.WordWrap := True;
      Memo.ScrollBars := ssVertical;
      Memo.Text := Trim(AfterText);
    end
    else if (KeepN > 0) and (Rest = '') then
    begin
      { 21 Nov 26 - RELEASE_1.1 370 (VM sit12, round 2: a damaged job definition's warning block was right in its words, but the page fell
        back to ONE plain memo, no red, because the warnings alone were over 60 percent of this small page - the red was lost exactly when
        it mattered).  The warnings are drawn in their OWN memo, bold and red, which scrolls if it must; what comes before the first warning
        stays as labels above it; what comes after the last one is a plain memo below.  If nothing comes after, the red memo takes the
        rest of the page, otherwise six tenths of it. }
      for I := WarnLabelsFrom to N - 1 do
        Para[I].Free();
      Avail := MaxH - WarnTop;
      if Trim(AfterText) = '' then
        WarnH := Avail
      else
        WarnH := (Avail * 6) div 10;
      WarnMemo := TNewMemo.Create(WizardForm);
      WarnMemo.Parent := Page;
      WarnMemo.Left := L;
      WarnMemo.Top := T + WarnTop;
      WarnMemo.Width := TextW;
      WarnMemo.Height := WarnH;
      WarnMemo.ReadOnly := True;
      WarnMemo.WordWrap := True;
      WarnMemo.ScrollBars := ssVertical;
      WarnMemo.Font.Style := [fsBold];
      WarnMemo.Font.Color := clRed;
      WarnMemo.Text := Trim(WarnText);
      if Trim(AfterText) <> '' then
      begin
        Memo := TNewMemo.Create(WizardForm);
        Memo.Parent := Page;
        Memo.Left := L;
        Memo.Top := T + WarnTop + WarnH + GapY;
        Memo.Width := TextW;
        Memo.Height := Avail - WarnH - GapY;
        Memo.ReadOnly := True;
        Memo.WordWrap := True;
        Memo.ScrollBars := ssVertical;
        Memo.Text := Trim(AfterText);
      end;
    end
    else
    begin
      for I := 0 to N - 1 do
        Para[I].Free();
      Memo := TNewMemo.Create(WizardForm);
      Memo.Parent := Page;
      Memo.Left := L;
      Memo.Top := T;
      Memo.Width := TextW;
      Memo.Height := MaxH;
      Memo.ReadOnly := True;
      Memo.WordWrap := True;
      Memo.ScrollBars := ssVertical;
      Memo.Text := Plain;
    end;
  end;
end;

{ 21 Nov 26 - mark every paragraph of S (blocks split on a blank line) as a warning for ShowFinishedReport, which draws it bold and red.
  Written before ShowFinishedReport's callers and after it, so it is declared here, below it, and used only by CurStepChanged. }
function MarkWarn(const S: String): String;
var
  Rest, Chunk: String;
  P: Integer;
begin
  Result := '';
  Rest := S;
  while Rest <> '' do
  begin
    P := Pos(#13#10#13#10, Rest);
    if P = 0 then
    begin
      Chunk := Rest;
      Rest := '';
    end
    else
    begin
      Chunk := Copy(Rest, 1, P - 1);
      Rest := Copy(Rest, P + 4, Length(Rest));
    end;
    if Trim(Chunk) <> '' then
      Result := Result + '!!' + Chunk + #13#10#13#10;
  end;
end;

{ 20 Sep 26 - THE DISCRIMINATOR BETWEEN A STATUS LINE AND A FAILURE
  PARAGRAPH.  His spec wants the ssh/API results as fixed SHORT lines; the
  functions that build them (ApplySshFirewall, ApplyApiFirewall,
  ApplyAllowGroups, SshReport, above) also use the same Result variable to
  carry a FAILURE, complete with an "ELEVATED PowerShell" remediation
  command - never short.  CHECKED AGAINST THOSE FOUR FUNCTIONS' CURRENT TEXT
  RATHER THAN ASSUMED: every failure string there carries at least one of
  the three words below, and no success string does.  Re-check here if any
  of those four change their wording. }
function IsFailureText(const S: String): Boolean;
begin
  Result := (Pos('ELEVATED', S) > 0) or (Pos(' NOT ', S) > 0) or (Pos('FAILED', S) > 0);
end;

(* 26 Sep 26 - INSTALL PYTHON FOR ALL USERS, and return what to tell the user.
   Setup is elevated here, so InstallAllUsers=1 needs no prompt of its own.
   PrependPath=1 because sdpy.exe finds python3.dll by the DLL search, which
   includes PATH.  Judged by the exit code AND by an all-users registration
   appearing: a zero exit that left only a per-user install is a failure.
   3010 is the Windows Installer "succeeded, restart required" code.  Its own
   log goes to the data directory beside the other install logs.  The failure
   text carries " NOT " so IsFailureText routes it to FinishReport. *)
function InstallPython: String;
var
  Params, LogPath: String;
  Code: Integer;
  Registered: Boolean;
begin
  Result := '';
  if not (PythonExeOffered and PythonChosen) then
    Exit;
  SayStep('Installing Python...');
  LogPath := ExpandConstant('{#DataDir}\python-install.log');
  Params := '/quiet InstallAllUsers=1 PrependPath=1 Include_test=0 /log "' + LogPath + '"';
  Log('InstallPython: ' + PythonExePath + ' ' + Params);
  if not Exec(PythonExePath, Params, '', SW_HIDE, ewWaitUntilTerminated, Code) then
    Code := -1;
  Registered := PythonInHklm;
  Log('InstallPython: exit ' + IntToStr(Code) + ', registered for all users=' +
      IntToStr(Ord(Registered)));
  if ((Code = 0) or (Code = 3010)) and Registered then
    Result := 'Python: installed for all users.' + #13#10
  else
    Result := 'Python was NOT installed (code ' + IntToStr(Code) + '). ' +
              'Its log is ' + LogPath + '.' + #13#10#13#10;
end;

(* 13 Nov 26 - RELEASE_1.1 246, THE AI HELPER SERVICE (Linux's sd-ai, S.69 step 2).  install-aihelper.ps1 makes the service sd-ai
   (the virtual account NT SERVICE\sd-ai) and its state directory {#DataDir}\ai, and starts it.  The same day the helper became the
   native program lib\sd-ai\sd-ai.exe (the owner: "python not being an integral part of windows argues for the c helper"), so it no
   longer waits for or depends on the Python step.  Nothing is turned on: no provider, no key, nobody in sdaiusers.  NEVER STOPS THE
   INSTALL.  Codes: 0 running; anything else is the one the closing box mentions. *)
function InstallAiHelper: String;
var
  Code: Integer;
  Ps: String;
begin
  Result := '';
  SayStep('Setting up the AI helper...');
  Ps := ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe');
  if not Exec(Ps, '-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' +
                  ExpandConstant('{app}\install-aihelper.ps1') + '" -Install -AppDir "' +
                  ExpandConstant('{app}') + '" -DataDir "' +
                  ExpandConstant('{#DataDir}') + '"',
              '', SW_HIDE, ewWaitUntilTerminated, Code) then
    Code := -1;
  Log('SD: install-aihelper.ps1 exited ' + IntToStr(Code) + '; see ' + ExpandConstant('{#DataDir}') + '\install-aihelper.log');
  if Code = 0 then
    Exit;
  Result := 'The AI helper service was NOT set up (code ' + IntToStr(Code) + '). See ' +
            ExpandConstant('{#DataDir}') + '\install-aihelper.log' + #13#10#13#10;
end;

procedure CurStepChanged(CurStep: TSetupStep);
var
  SshLimit: String;
  SshFw: String;
  ApiFw: String;
  SshMsg: String;
  { 31 Aug 26 - PRE_RELEASE_FIXES 88.  What the closing box says INSTEAD of the
    ssh and API paragraphs on an upgrade.  Without it those paragraphs simply
    vanish and the reader is told nothing at all about the two settings the
    installer just declined to touch. }
  UpgMsg: String;
  RouteMsg: String;
  { 18 Sep 26, later still - SdsysCode IS NO LONGER DECLARED HERE: it is
    script-level now (the var block under [Code]), because RunFinishingStep
    reads it after this procedure has returned and a local cannot cross that
    boundary - the cycle's ISCC compile said so at the use. }
  AccountMsg: String;
  { 18 Sep 26 - RELEASE_1.1 66.  What the closing dialog says about the
    INSTALLING user's own ordinary account, separately from AccountMsg, which
    is about SDSYS.  They are two different accounts answering two different
    questions and a reader needs both. }
  AttachMsg: String;
  CredMsg: String;
  DenyMsg: String;
  BjMsg: String;
  GcatMsg: String;
  PcodeMsg: String;
  SysdirMsg: String;
  AcctAclMsg: String;
  SharedMsg: String;
  DocsMsg: String;
  ExamplesMsg: String;
  StartMsg: String;
  DictMsg: String;
  { 04 Sep 26 - PRE_RELEASE_FIXES 70.  Its own variable rather than folded into
    DictMsg, because the two steps fail independently and the cure is different:
    a dictionary that did not update leaves a field unrecognised, a vocabulary
    that did not leaves a whole command untypeable. }
  VocMsg: String;
  { Its positive half.  Exactly one of the two is ever non-empty on an upgrade,
    neither on a first install - see where they are assigned. }
  VocDoneMsg: String;
  { 14 Sep 26 - RELEASE_1.1 5 D2.  Empty on a first install and on an upgrade
    whose files all converted; non-empty when a file held a case-only duplicate
    and was left, or the step could not run.  Its own variable for the same
    reason as VocMsg: it fails independently and its cure is its own. }
  NocaseMsg: String;
  GatesMsg: String;
  SshOnlyMsg: String;
  MarkerMsg: String;
  { 03 Sep 26 - PRE_RELEASE_FIXES 135 and 147.  The two things a kept database
    does NOT carry: the membership of the Windows groups that decide who may
    reach SD, and the firewall rule in front of the API.  They are separate
    variables because they are gated on different questions and either can be
    the only one that fires. }
  AccessMsg: String;
  { 21 Nov 26 - RELEASE_1.1 368, 369(a): what the uninstall closed and the reinstall cannot reopen (see RadminNoteSaysOn). }
  KeptMsg: String;
  KeptJobs, KeptCount: Integer;
  { 21 Nov 26 - RELEASE_1.1 370: the restore's text, what it said, and the plain lines for what it put back. }
  RestoreText, RestoredMsg: String;
  RestoreRan, RadminWas: Boolean;
  JobsDone, JobsNot: Integer;
  ApiRuleMsg: String;
  ApiScope: String;
  { 26 Sep 26 - InstallPython's answer: empty when the box was not ticked. }
  PyMsg: String;
  { 13 Nov 26 - RELEASE_1.1 246: InstallAiHelper's answer, empty unless the service could not be set up. }
  AiMsg: String;
begin
  { 8 Nov 26 - RELEASE_1.1 197: a kept sd.conf loses its retired parameters before
    anything can start SD (see RemoveRetiredConf). }
  if CurStep = ssInstall then
    RemoveRetiredConf;
  { 21 Nov 26 - a kept SCREENTHEME is no longer touched (see the note where UpgradeScreenTheme was). }

  if CurStep = ssPostInstall then
  begin
    { THE CREDENTIAL STORE GOES FIRST, ahead of even the firewall.  It is the
      only step here that closes a hole rather than configuring something, and
      AdoptAccount below is the install's own first writer into the data tree
      as an elevated process - so locking before it runs means the store is
      never open while an account is being made.  It needs no ordering against
      the Run section beyond being after it, which ssPostInstall guarantees. }
    CredMsg := SecureCredStore;

    { 28 Oct 26 - RELEASE_1.1 175: the shell permission list (os.users) is retired, so there is no second ACL to set beside the credential store.

      Beside the credential store, same control, different escalation: this one is the command
      line rather than the shell.  Order between them does not matter. }
    BjMsg := SecureBatchJobs;

    { Third of the three ACL steps, and the same reasoning: it closes a hole
      rather than configuring something, and it is silent if it does not run.
      Order between the three does not matter - different paths, no shared
      state. }
    GcatMsg := SecureGcat;

    { AND THE LEVEL BELOW IT, 23 Aug 2026, section 7 step 15.  Beside
      SecureGcat because they are the same control at two depths: gcat is
      which program runs, pcode is the interpreter that runs it.  Order
      between them does not matter - different paths, no shared state. }
    PcodeMsg := SecurePcode;

    { AND THE REST OF THE INHERITED Modify LIST, 24 Aug 2026, section 7 step
      15, on the owner's ruling.  Beside the two above because it is the same
      control over the remaining seven paths: gcat is which program runs,
      pcode is the interpreter that runs it, and these are the register, the
      system programs and the configuration.  Order between them does not
      matter - different paths, no shared state - and it goes last of the four
      only because it is the one whose list is longest to read.

      IT MUST STAY AFTER THE [Run] icacls, which ssPostInstall guarantees.
      $ipc is deliberately not in it; see the function. }
    SysdirMsg := SecureSysdirs;

    { 26 Sep 26 - PYTHON, AFTER THE ACL STEPS: it closes no hole, so it waits
      behind the ones that do, and it is the slowest step here. }
    PyMsg := InstallPython;
    { 13 Nov 26 - RELEASE_1.1 246: the AI helper service.  Native (sd-ai.exe), so it needs nothing from the Python step above;
      its place here is only where its line falls in the closing box. }
    AiMsg := InstallAiHelper;

    { AHEAD OF THE ssh STEPS BELOW because it is the one that confines the
      accounts rather than configuring the server, and it needs nothing from
      them - only that the sdsshonly group exists, which [Run] created.  It ran
      from [Run] until 17 Aug 2026, earlier than this, and the move is safe for
      the same reason: the rights are held by the GROUP, so nothing that has
      already happened depends on when they land. }
    DenyMsg := ApplyDenyLogon;

    NoteSshInstalledBySd;   { 03 Dec 26 - RELEASE_1.1 439: after the [Run] install-ssh.ps1 entries, before anything reads it }

    { Before the silent-install exit below: the work happens either way, and it
      is only the message about it that a silent install skips.  The firewall
      goes first - it decides who can reach the server at all, and the two
      steps are independent, so the more fundamental one is done first. }
    { 31 Aug 26 - NOT ON AN UPGRADE.  PRE_RELEASE_FIXES 88.  The tasks page was
      never shown, so SshRemoteWanted is answering from whatever
      UsePreviousTasks restored - and ApplySshFirewall ALWAYS acts, -Open or
      -Restrict, so letting it run would move port 22 on the strength of a box
      nobody saw.  ***AND THE "SAFE" DIRECTION IS NOT SAFE EITHER***: a false
      SshRemoteWanted means -Restrict, which would silently CLOSE a port the
      site had deliberately opened.  Doing nothing is the ruling and is also
      the only answer that cannot be wrong.  remote.ssh on|off changes it.
      14 Nov 26 - RELEASE_1.1 283: THE SAME FOR A KEPT-CONFIGURATION REINSTALL over an ssh server that was already here (SshScopeKept):
      its three access boxes are hidden (KeptConfReinstall), so they read as unselected and this call would close an open port. }
    if not SshScopeKept then
    begin
      SshFw := ApplySshFirewall;
      { 02 Sep 26 - SshReport IS NO LONGER CALLED HERE, PRE_RELEASE_FIXES 133.
        It ran BEFORE ApplyAllowGroups and therefore could not know whether the
        write had happened - which is how it came to answer from SshWasAbsent
        instead.  It is called below, immediately after that step, and SshMsg
        has exactly one other reader (the closing box), so moving it changes
        nothing else. }
    end
    else
    begin
      { SAY SO, rather than letting two paragraphs quietly disappear.  20 Sep 26 -
        THE COMMAND LIST THAT USED TO FOLLOW (remote.ssh, remote.api, ssh.server,
        append.sd.path) IS IN THE INSTALLATION DOCUMENTATION ("Changing any of it
        afterwards"), on the owner's rule that dialogs give options and not
        instructions.  04 Sep 26 - THE VOCABULARY PARAGRAPH IS NOT WRITTEN HERE AND
        MUST NOT BE.  PRE_RELEASE_FIXES 70.  This runs BEFORE RefreshAccountVocs, so
        any claim made here would be about a step that has not happened yet - which
        is 133's defect exactly.  VocDoneMsg carries it, set after the step and only
        when the step returned nothing to report. }
      UpgMsg := 'Your ssh and API settings were not changed.' + #13#10#13#10;
    end;

    { The other remote route, and the same reasoning about ordering: it decides
      who may reach the API port at all, and it depends on nothing above it.
      Owner's decision of 21 Aug 2026 makes this a route in its own right
      rather than something carried inside an ssh tunnel. }
    { 31 Aug 26 - AND THE SAME FOR THE API, for the same reason and with the
      same asymmetry: ApplyApiFirewall follows ApiNetworkWanted, which on a
      skipped page is the previous install's answer.  Running it would either
      re-open 4243 to the network unasked or shut a port the site had opened.
      remote.api on|local|off is the way to change it. }
    { 02 Sep 26 - "and ApiConfAbsent", PRE_RELEASE_FIXES 89 Defect A.  THE BOX
      IS NOW HIDDEN WHEN IT CANNOT ACT, AND THIS IS THE OTHER HALF OF THAT.
      A hidden task reads as NOT selected, so ApiNetworkWanted goes false and
      this call would have CLOSED port 4243 on every uninstall-then-reinstall -
      "visible but inert" becoming "invisible but active", which is the trap
      ShouldSkipPage's comment records, arriving by a second route.

      SO THE BOX AND THE FIREWALL STAND OR FALL TOGETHER, which also ends the
      half-acting shape 89 was filed for: the reader used to get a firewall
      change and no service change from one tick.  Where the box is not
      offered, the site's own rule is left exactly as it was and remote.api
      on|local|off is the way to change it. }
    { 13 Nov 26 - RELEASE_1.1 213: the gate and both arms (ApplyApiFirewall, and on a true upgrade RetargetApiFirewall,
      the port only) are in ApiRuleBeforeService, the BeforeInstall of the service entry, so the rule is made before SD
      starts.  Called here only when that entry did not run; either way its message is what this step reports. }
    if not EarlyApiFwDone then
      ApiRuleBeforeService;
    ApiFw := EarlyApiFw;

    { 03 Sep 26 - AND THEN ASK WHO MAY ACTUALLY REACH IT.  PRE_RELEASE_FIXES 147.

      ***STRICTLY AFTER THE LINE ABOVE.***  That call is the only thing in this
      installer that creates the rule, so a sample taken before it would report
      the state this install was about to change - 146's mistake from the other
      end, and the reason ApiConfAbsent must be sampled EARLY while this must be
      sampled LATE.  The difference is which side of the write each one is
      asking about.

      ONLY WHEN THERE IS SOMEBODY TO TELL.  Its one reader is the kept-database
      box further down, which appears only when the tree was already here; on a
      first install nothing reads it and the query would be a PowerShell launch
      for nobody. }
    if not DataTreeAbsent then
      ApiScope := GetApiRuleScope;

    { STRICTLY BEFORE ApplyAllowGroups.  That step points sshd at the sdssh
      group; this one creates it and seeds it from sdusers, which is the set
      that could ssh in a moment ago.  The other order hands sshd an empty
      group and locks every existing account out of the machine.  See the
      function's own comment. }
    RouteMsg := SyncRouteGroups;

    { 02 Sep 26 - "not TrueUpgrade", PRE_RELEASE_FIXES 118.  THE CLOSING BOX
      SAID ssh WAS LEFT ALONE AND THIS LINE HAD JUST REWRITTEN sshd_config.
      Measured on guest Windows 11 - Test 1: the box promises "YOUR ssh AND API
      SETTINGS WERE LEFT EXACTLY AS THEY WERE ... has changed nothing about who
      may reach this machine", and sshd_config's mtime moved at 15:18:45 with
      sshd.pid at 15:18:46 - so the file was rewritten and the service bounced
      inside the upgrade, dropping every live ssh session one dialog after the
      reader accepted a promise that it would not.

      THE FIREWALL HALF OF THE CLAIM WAS ALREADY TRUE: 88 gated
      ApplyApiFirewall directly above and ApplySshFirewall with it.  This step
      was simply not among them, which is the whole of the defect.

      SyncRouteGroups ABOVE IS DELIBERATELY LEFT UNGATED, and that is not an
      oversight to tidy later: sync-route-groups.ps1 seeds only the group IT
      created, so on a tree that already has sdssh it declines to seed and
      changes nobody's access.  Gating it would instead risk leaving the groups
      missing on a tree that lost them.  The ordering note above still holds -
      the seeding step must precede the AllowGroups write whenever both run.

      21 Sep 26 - RELEASE_1.1 95: THE 18 SEP NOTE THAT STOOD HERE IS WITHDRAWN.
      It said the script also enforced an administrator route rule (no ssh for an
      administrator, the API for one) and that being ungated was therefore
      load-bearing.  That rule was 62's and 63's, and RELEASE_1.1 64 superseded
      both - every account has ssh and the API, SDSYS has neither - so the block
      that enforced it was removed from the script and would, on a reinstall or
      upgrade over kept accounts, have taken every Windows administrator's own
      account out of sdssh.  The script is back to seeding only the group it
      created, so "changes nobody's access" is true again and being ungated is
      harmless again, for the reason given above. }
    if not TrueUpgrade then
    begin
      SshLimit := ApplyAllowGroups;
      { PRE_RELEASE_FIXES 133 - AND STRICTLY AFTER IT.  SshReport's
        "already had a server" branch now reports whether AllowGroups actually
        wrote, so calling it before this line would read a flag that is still
        False and reproduce the very claim this fixes. }
      SshMsg := SshReport;
    end
    else
      { 30 Nov 26 - RELEASE_1.1 411 (owner: "Yes, repair on upgrade").  The block above is not rewritten on an upgrade, so the
        ForceCommand lines it wrote before 411 (the quoted long path, which only cmd can run) are repaired in place: nothing else in
        sshd_config moves. }
      SshLimit := RepairForceCommand;

    { AN UPGRADE'S DICTIONARIES, and a no-op on a first install.  See the
      function: it is here rather than earlier because every ACL step above
      leaves Administrators full control, so nothing it writes is blocked, and
      running after them means it cannot re-open anything they narrowed. }
    DictMsg := RefreshDictionaries;

    { AN UPGRADE'S ACCOUNT VOCABULARIES, and a no-op on a first install.
      PRE_RELEASE_FIXES 70.  Beside the dictionary step and for the same
      reason: both bring forward a part of the data tree that an upgrade
      preserves and therefore cannot replace. }
    VocMsg := RefreshAccountVocs;

    { AND THE POSITIVE HALF, WRITTEN ONLY WHERE THE STEP ACTUALLY RAN AND
      REPORTED NOTHING.  Exactly one of VocDoneMsg and VocMsg is ever non-empty,
      and on a first install neither is - the same shape as the ssh pair above,
      and for the same reason: a box that tells the reader their accounts were
      refreshed, on a machine where the step failed, is worse than a box that
      says nothing.  Gated on DataTreeUpgrade rather than TrueUpgrade because
      that is what RefreshAccountVocs itself is gated on: an install over a tree
      an uninstall left behind refreshes it too, and SdWasInstalled is false
      there. }
    { AN UPGRADE'S FILES CONVERTED TO CASE-INSENSITIVE IDS, and a no-op on a
      first install.  RELEASE_1.1 5 D2.  After the vocabulary step so the
      register it walks is the finished one. }
    NocaseMsg := RefreshNocase;

    { EACH ACCOUNT'S SH AND OS.EXECUTE GRANT CARRIED FROM os.users, and a no-op
      on a first install.  RELEASE_1.1 170.  After the case step so the register
      is the finished one; see the function. }
    GatesMsg := RefreshGates;

    if DataTreeUpgrade and (VocMsg = '') then
      VocDoneMsg := 'Every account has this release''s commands.' + #13#10#13#10;

    { Same rule - an unattended install must still end with a usable account.
      WHAT IT CALLS CHANGED ON 18 SEP 2026, RELEASE_1.1 64: this was
      AdoptAccount, which gave the INSTALLING user an SD account.  The decision
      allows one administrator, SDSYS, reached only by the Windows account of
      that name - so the step creates that account instead, from
      install-sdsys.ps1, and the code it returns means the same thing: 0 made,
      2 already there, 1 or 3 could not. }
    SdsysCode := MakeSdsysAccount;

    { 18 Sep 26 - AND THE INSTALLING USER'S OWN ORDINARY ACCOUNT, RELEASE_1.1
      66.  See AttachInstallerAccount for why it is needed at all: 10038 makes
      this the only moment such an account can ever be created.

      IT SITS EXACTLY WHERE AdoptAccount USED TO, AND THE TWO COMMENTS BELOW
      ARE WHY.  Both say "AFTER adopt" and both were written against that step
      standing here: RestoreSshOnly reads the register and wants the finished
      one, and SecureAccountDirs stamps the account directories and wants this
      install's account rather than the next install's.  Putting the call here
      satisfies both without either needing to change.

      AFTER SDSYS rather than before it, so that a failure to make the
      administrator account is reported first - it is the one the machine
      cannot be managed without. }
    AttachCode := AttachInstallerAccount;

    { 25 Oct 26 - THE OPENGATES TASK'S RESULT (Linux f811e1f).  attach-account.ps1 answers 4 for "the account was made, a gate was asked for and
      not every one is open afterwards": the account exists, so everything after this reads it as 0 (finish-install.ps1 asks for its password
      on 0 and 2 only), and the warning travels in OpenGatesMsg.  A 0 with the task ticked means the script read every gate back as open. }
    OpenGatesMsg := '';
    if AttachCode = 4 then
    begin
      AttachCode := 0;
      OpenGatesMsg := 'Some access gates are NOT open for ' + Lowercase(ExpandConstant('{username}')) +
                      '. Details: ' + ExpandConstant('{#DataDir}') + '\attach-account.log' + #13#10#13#10;
    end
    else if (AttachCode = 0) and WizardIsTaskSelected('opengates') then
      OpenGatesMsg := 'Every access gate is open for ' + Lowercase(ExpandConstant('{username}')) + '.' + #13#10#13#10;

    { 25 Oct 26 - AND THE SHARED ACCOUNT, RELEASE_1.1 170.  See MakeSharedAccount.
      Before SecureAccountDirs below, so the directory it makes is stamped by
      the same sweep that stamps every other group account (which knows the name
      shared and grants sdusers rather than sdg_shared). }
    SharedMsg := MakeSharedAccount;

    { 10 Nov 26 - RELEASE_1.1 210: where new sessions start, when the command prompt was chosen on a fresh install.
      After the accounts are made (the verb needs a working SDSYS); empty unless it could not be written. }
    StartMsg := SetStartDefault;
    StartMsg := StartMsg + LockStartDefault;   { 14 Nov 26 - RELEASE_1.1 293: after the file exists, see LockStartDefault }

    { AFTER adopt, so the register this reads is the finished one.  See the
      function: this is the step that undoes an uninstall having deleted
      sdsshonly and taken every membership with it. }
    SshOnlyMsg := RestoreSshOnly;

    { 30 Aug 26 - THE MARKER STEP IS GONE.  PRE_RELEASE_FIXES 75.  MarkerMsg is
      kept as an empty string rather than being unpicked from the closing
      dialog, so the paragraph it used to contribute simply is not there. }
    MarkerMsg := '';

    { AFTER Adopt, so the account it has just made is stamped on this very
      install rather than on the next one.  See SecureAccountDirs. }
    AcctAclMsg := SecureAccountDirs;

    { 26 Oct 26 - THE CONTEXT HELP, RELEASE_1.1 184.  After SecureAccountDirs, so
      the file it makes in the shared account is made under the account's final
      permissions.  Never stops the install: see LoadContextHelp. }
    LoadContextHelp;
    { 13 Nov 26 - the shared account's documentation, RELEASE_1.1 252 / 265.  After SecureAccountDirs, which stamps the shared
      directory itself and not what is under it, so the pdf directory's own access list stands.  See SharedDocs. }
    DocsMsg := SharedDocs;
    { 19 Nov 26 - RELEASE_1.1 346: no account is given the example programs here (the person loads their own).  SDSYS's own examples.bp, if an
      earlier release or the administrator made it, is still locked on every install and upgrade: see LockSdsysExamples. }
    ExamplesMsg := LockSdsysExamples;

    case SdsysCode of
      0: begin
           { DO NOT START A LINE WITH #13, even in the middle of an expression.
             ISPP reads a leading "#" as a preprocessor directive and answers
             "Unknown preprocessor directive" - the same class of trap as the
             square bracket the AdoptAccount comment warns about.  Every other
             line break in this file leaves the #13#10 at the END of a line for
             this reason. }
           { LOWER CASE, 23 Aug 2026, AND IT IS THE PRODUCT THAT MOVED RATHER
             THAN A PREFERENCE HERE.  Uppercase stood until the account-name
             half of 5.12 landed on 22 Aug: CREATEA downcases the register key
             and adopt-account.ps1 follows, so LIST ACCOUNTS answers "don".
             Naming it DON here sent the reader looking for an account spelled
             a way nothing in the product spells it.  The constant expanded
             below is the WINDOWS name and may be mixed case, which is why this
             folds rather than just dropping the call.

             AND DO NOT WRITE THAT CONSTANT'S NAME IN A BRACE COMMENT.  Pascal
             comments do not nest and the closing brace of the constant ENDS
             THE COMMENT, so the prose after it compiles as code - "Identifier
             expected", pointing at a line that looks like English.  Same class
             as the square bracket the AdoptAccount comment warns about, and it
             cost a compile here on 23 Aug 2026. }
           { 18 Sep 26 - RELEASE_1.1 64.  THIS SENTENCE SAID THE DECISION'S
             OPPOSITE.  It read: you also have an SD Core account of your own,
             named don - which was true while ADOPT minted one, and is what the
             decision forbids.  What the install leaves behind is not an account
             for the reader but the key to the only account there is: SDSYS,
             bound to the Windows account of that name. }
           { 20 Sep 26 - THE CLOSING BOX SAYS THE THREE THINGS A READER NEEDS: what
             SDSYS is for, how to get in, and that a window is about to open.  The
             paragraphs that stood below (the numbered steps, "SDSYS HAS NO SD
             PASSWORD TO SET" and their comment blocks) explained rather than
             instructed; their history is in HISTORY.md, PRE_RELEASE_FIXES 130 and
             RELEASE_1.1 64.  Owner: "the whole installer is too verbose." }
           { 20 Sep 26, LATER - THE "SDSYS is the administrator account ... sign in as
             SDSYS from an ELEVATED prompt" PARAGRAPH IS OUT OF THIS BOX TOO (owner:
             dialogs deal only with the installing task).  The finishing window still
             says it in one line, and the installation documentation says the rest. }
           AccountMsg := '';
           { REPLACED "Type sd to use it; there is no password to set, because
             Windows has already authenticated you."  The second half stopped
             being true on 21 Aug 2026 and was the wrong half of the truth even
             before: the console does not ask for a password and still does not,
             but the account needs one to be reachable from anywhere else.

             AND THE FIRST HALF CONTRADICTED THE SIGN-OUT PARAGRAPH ABOVE, which
             has always been the accurate one - an ordinary "sd" cannot open the
             database until this user's token carries sdusers.  The window below
             runs on SETUP's token, which carries Administrators, and that is
             the whole reason it can run now. }
           { 22 Aug 26 - IT NOW DESCRIBES TWO STEPS IN ONE WINDOW, because that
             is what happens.  The check used to be a tickbox on the Finished
             page, which asked the user a second time for one action; the
             tickbox is gone and both steps run from one script after this
             wizard closes.  Somebody who is not told that a window will open
             by itself, after the installer has apparently finished, has every
             reason to think something has gone wrong. }
           { 20 Sep 26 - NOTHING MORE IS SAID HERE: the Finished page's own last
             sentence ("When you click Finish, a window opens to set the SDSYS
             password and check the installation") now closes the same report, so
             repeating it in this paragraph would print it twice on one screen. }

           { 25 Aug 26 - WHAT THE PASSWORD IS FOR DEPENDS ON THE INSTALL, and
             the full-install sentence is false on a stand-alone system: there
             is no ssh and no API, so nothing reaches this account from another
             machine and a password buys nothing today.

             THE STEP IS STILL OFFERED, DELIBERATELY.  Skipping it would be a
             third behaviour to test and would leave $cred empty - the state
             that cost two sessions in Aug 2026 - for the sake of saving one
             prompt.  Saying plainly that it is optional here, and why somebody
             might still want it, is the honest version of the same saving. }
           { 30 Aug 26 - RE-KEYED FROM StandaloneChosen TO THE TWO BOXES THAT NOW
             DECIDE THE SAME THING.  PRE_RELEASE_FIXES 67 and 75.  The condition
             this branch cares about was never really "is this stand-alone" - it
             was "can anything reach this account from another machine", and that
             is now answered directly: no ssh server and no API listener. }
           { 02 Sep 26 - ApiListenerAfterwards, AND THIS IS THE SITE THAT MADE
             THE PREDICATE NECESSARY.  PRE_RELEASE 89 Defect A hides the API box
             on a tree that already has sd.conf; a hidden task reads as not
             selected, so this branch would have told the reader "Nothing can
             reach this account from another machine" on a machine still running
             the API.  A false claim of isolation is worse than the inert
             tickbox the ruling set out to remove. }
           { 18 Sep 26 - THE STEP IT NUMBERED IS GONE, RELEASE_1.1 64, and so is
             the ssh/api split that decided how to word it.  Both arms described
             a window that opened SD so the reader could set a password on the
             account the install had just given them.  No account is given to
             them any more.

             18 Sep 26, LATER - AND THE PASSWORD IS ASKED FOR NOW, so this item
             says WHERE rather than where to read it.  install-sdsys.ps1
             generates one inside a HIDDEN window (Exec above, SW_HIDE) and the
             owner's verdict on the first install to use it was "never asked for
             or printed so no way to get in"; the finishing window asks for it
             now, so this paragraph promises the question instead of sending the
             reader to a log. }
      { 23 Aug 26 - WHAT SKIPPING ACTUALLY COSTS, owner's instruction the same
        day.  The paragraph above named ssh and the API and stopped there, which
        reads as "some features are unavailable".  It is stronger than that.

        02 Sep 26 - AND IT IS STRONGER AGAIN THAN THIS NOTE SAID.
        PRE_RELEASE_FIXES 130.  This paragraph used to finish "with no password
        the account is reachable ONLY from this machine, and only from an
        elevated session", and that was measured false on a guest: LOGIN asks
        for a credential on EVERY login and ends the session without one, so a
        passwordless account is reachable from nowhere at all - the elevated
        console included.  The reasoning it gave (5.6.2 gives local terminal
        access to administrators; $cred is locked to SYSTEM and Administrators)
        was sound about WHO could read the credential and said nothing about
        whether LOGIN would let the session proceed, which is the part that
        decides it.

        REMOTE DESKTOP IS NAMED because it is the case people get wrong: it
        feels like connecting from another computer and is not.  5.6.2 puts it
        with the physical console, on the administrator's side of the line. }
         end;
      { Lower case for the reason given at code 0 above. }
      { 18 Sep 26 - CODE 2 IS ABOUT SDSYS NOW, RELEASE_1.1 64: the install found
        the Windows account already there and left it alone.
        20 Sep 26 - AND NOW EMPTY, NOT A SENTENCE: AccountsReport's "Two
        accounts exist" / "One account exists" line covers this case
        already existed or just made read the same - so a paragraph here
        would only repeat it.  Ref 20Sep-a's replacement moved with it; see
        test-retired-wording-units.ps1. }
      2: AccountMsg := '';
    else
      { Named rather than buried: without an account the person who just
        installed SD cannot use it at all, and the recovery is one command.

        THE RECOVERY IS THE SCRIPT, NOT THE VERB.  Owner's instruction,
        15 Aug 2026: ADOPT is not public.  This branch used to print
        "sd -internal CREATE.ACCOUNT USER <name> ADOPT", which is the one
        place in the product that documented it - contradicting the decision
        recorded in PROJECT_STATUS.md 7 step 1f, that K$INTERNAL is not a wall
        but stays undocumented, not in the changelog and not in this dialog.

        { 18 Sep 26 - AND THE RECOVERY IS A DIFFERENT SCRIPT, RELEASE_1.1 64.
          This block said that adopt-account.ps1 ships beside sd.exe and is what
          the installer itself ran, so naming it gave the user the SAME code
          path - and 29 Aug 26 added that it goes in through "sd -internal",
          which is exempt from the sdusers gate so the branch was a setback
          rather than a lockout.  Both halves describe a script that no longer
          exists.  What the installer runs now is install-sdsys.ps1, which
          creates a WINDOWS account and never speaks to SD at all, so the
          recovery named in the message below needs no server and no verb. }
      { 18 Sep 26 - REWRITTEN WITH THE STEP IT REPORTS, RELEASE_1.1 64.  It said
        "SD Core could NOT give you an account automatically", named
        adopt-account.ps1 and told the reader to run it by hand - a script that
        no longer exists.  TWO FACTS REPLACED THE FIRST HALF: there is no
        account to be given any more (an administrator signs in as the Windows
        SDSYS account instead), and the account the install DOES need is the
        Windows one, which is the only thing this branch can have failed to
        make.  The recovery is the same script the step itself runs. }
      AccountMsg := 'SD Core could NOT create its administrator account (code ' +
                    IntToStr(SdsysCode) + '). Run from an ELEVATED PowerShell prompt:' + #13#10#13#10 +
                    '    powershell -ExecutionPolicy Bypass -File "' + ExpandConstant('{app}') + '\install-sdsys.ps1"' + #13#10#13#10 +
                    'What went wrong is recorded in ' + ExpandConstant('{#DataDir}') +
                    '\install-sdsys.log' + #13#10#13#10;
    end;

    (* 18 Sep 26 - AND WHAT THE INSTALLING USER'S OWN ACCOUNT CAME TO,
       RELEASE_1.1 66.  Reported separately from SDSYS above because they are
       two accounts and the reader needs both answers: SDSYS is how the machine
       is administered, this is how the person who installed it uses SD.

       LOWER CASE, for the reason the code-0 branch above records at length:
       CREATEA downcases the register key, so LIST ACCOUNTS answers the folded
       spelling and naming it any other way sends the reader looking for an
       account spelled a way nothing in the product spells it.  The username
       constant expands to the WINDOWS name and may be mixed case, which is why
       this folds rather than just dropping the call.

       AND IT TELLS THEM TO SIGN OUT, WHICH IS NOT A FORMALITY.  CREATEA adds
       the account to sdusers, and WINDOWS FIXES GROUP MEMBERSHIP AT SIGN-IN -
       so the session that ran this installer does not carry sdusers and "sd"
       from it cannot open the database.  The account is correct and the token
       is stale.  Saying only "you have an account now" would send somebody
       straight into a permission error on a healthy install. *)
    case AttachCode of
      0: AttachMsg := 'You also have an SD Core account named ' +
                      Lowercase(ExpandConstant('{username}')) + '.' + #13#10#13#10 +
                      { 19 Sep 26 - RELEASE_1.1 70.  THIS SAID SD CORE WOULD OFFER A
                        PASSWORD AT FIRST SIGN-IN, which was true for one day.  The
                        window now ASKS, because 68 gives the account ssh and the API
                        by default and an account cannot use either without one. }
                      { 19 Sep 26 - WRONG IN BOTH DIRECTIONS IN ONE DAY, SO IT CARRIES A NOTE.
                        It said MODIFY.PASSWORD changed it at any time, which the reader could
                        not do - the verb was voc_template-only. RELEASE_1.1 71 put it in
                        newvoc on the owner's ruling, so they CAN, but only for their OWN
                        account. The qualifier is the point; do not drop it. }
                      'The window that opens on Finish also asks for its password.' + #13#10#13#10;
      { Nothing to announce: the account was there before this install, so it
        is not news and its password and routes are whatever they already were. }
      2: AttachMsg := '';
    else
      { NAMED RATHER THAN BURIED, the same rule as the SDSYS branch above, and
        here the consequence is the one the step exists to prevent: 10038 means
        this account cannot be created later by ordinary means, so a reader who
        is not told now may never find out that the door has shut.

        THE RECOVERY IS THE SCRIPT, NOT THE VERB.  Owner's standing instruction,
        15 Aug 2026: the internal keyword is not public, and this dialog is one
        of the places that must not document it.  The script ships beside
        sd.exe and is the same code path the installer itself just ran, so
        naming it gives the reader exactly what failed and nothing more. }
      AttachMsg := 'SD Core could NOT create an SD Core account for you (code ' +
                   IntToStr(AttachCode) + '). Run from an ELEVATED PowerShell prompt:' + #13#10#13#10 +
                   '    powershell -ExecutionPolicy Bypass -File "' + ExpandConstant('{app}') + '\attach-account.ps1" -User ' + Lowercase(ExpandConstant('{username}')) + #13#10#13#10 +
                   'What went wrong is recorded in ' + ExpandConstant('{#DataDir}') +
                   '\attach-account.log' + #13#10#13#10;
    end;

    { /SUPPRESSMSGBOXES DOES NOT SUPPRESS THESE.  Measured 14 Aug 2026: a
      /VERYSILENT /SUPPRESSMSGBOXES install still stopped and waited for OK on
      both boxes below, so an unattended deployment would hang until somebody
      walked past.  WizardSilent is the test that actually works.  The
      uninstaller's confirmation is guarded separately by UninstallSilent,
      which is a different flag for the same reason. }
    { 03 Dec 26 - THE SILENT INSTALL STILL RUNS THE FINISHING STEP.  Everything from here to InstallReachedPostInstall builds the
      closing boxes and nothing else, so a silent install skips it as before - but that also skipped the flag, and the first silent
      install on a clone (201, 3 Dec) ended without finish-install.ps1: the answer file was never read or deleted and no password
      was set.  The flag is set here for a silent install, which only got this far with an accepted answer file. }
    if WizardSilent then
    begin
      InstallReachedPostInstall := True;
      Exit;
    end;

    { Group membership is fixed in the access token at logon, so the sdusers
      membership just granted is not in this user's token yet and the data
      tree will refuse them until they sign out and back in.  Saying so here
      is the difference between "SD is broken" and "sign out and back in".
      PROJECT_STATUS.md 6. }
    { THE VERB IS THE ONLY ANSWER THIS BOX GIVES.  It used to end by offering
      "net localgroup sdusers <name> /add" for somebody who already has a
      Windows account.  REMOVED 15 Aug 2026 (owner's decision) BECAUSE IT DOES
      NOT WORK: sdusers grants access to the data tree, but login needs a
      linked SD account, so a user added that way and nothing else is refused
      with "Account X not in register" - which is the exact symptom don himself
      had before step 1f (PROJECT_STATUS.md 7).  The door for an existing
      Windows account is ADOPT, and that stays undocumented deliberately.
      SD has accounts rather than accounts and users (docs/TCL_VERBS.md), so
      CREATE.ACCOUNT IS the account-creation interface. }
    { "SD is installed." USED TO BE THE FIRST LINE OF THE BODY and is now the
      window title instead - dropped 23 Aug 2026, owner, when the box stopped
      being a MsgBox.  A MsgBox is captioned "Setup" and cannot be told
      otherwise, so the body had to say it; a TSetupForm has a caption of its
      own and saying it twice wasted the first line of a box being shortened. }
    { 20 Sep 26 - THE sshd_config RESULT JOINS THE REPORT, right after the ssh
      result it belongs beside, instead of opening a second popup.  It has no
      trailing blank line of its own (it used to be the whole of a MsgBox). }
    if SshLimit <> '' then
      SshLimit := SshLimit + #13#10#13#10;

    { ASSEMBLED, NOT SHOWN.  This was ShowSummaryBox('SD Core is installed', ...)
      - a modal box that closed before the wizard's own last page opened.  The
      Finished page draws FinishReport now (CurPageChanged). }
    { 20 Sep 26 - THREE PIECES NOW, NOT ONE FLAT STRING.  The owner's
      specification for the Finished page (PROJECT_STATUS.md "START HERE",
      verbatim) is six fixed lines for a clean install - installed, sign
      out, three short status lines, the accounts, the next screen - with no
      slot for a failure.  Asked and answered this session: failures and
      upgrade-specific facts still appear, as extra paragraphs, and the
      three status lines hold only their SHORT success text, never a
      failure's remediation block.  So FinishReport is now the EXTRA
      paragraphs alone (empty on a clean first install, exactly his page),
      StatusReport is the three fixed status lines below, and
      AccountsReport is the "accounts exist" paragraph below that.
      CurPageChanged wraps all three in the fixed template - see it for the
      final order, which puts FinishReport straight after the sign-out
      line. }
    FinishReport :=
           { EMPTY ON EVERY HEALTHY INSTALL, and first when it is not.  This
             is the one line in the box that reports a hole rather than a
             setting. }
           CredMsg +
           BjMsg +
           GcatMsg +
           PcodeMsg +
           SysdirMsg +
           AcctAclMsg +
           { Empty unless make-shared.ps1 could not make the shared account. }
           SharedMsg +
           { Empty unless shared-docs.ps1 could not set up the shared account's documentation. }
           DocsMsg +
           { 19 Nov 26 - RELEASE_1.1 346: empty unless SDSYS's examples.bp could not be locked (LockSdsysExamples). }
           ExamplesMsg +
           { 13 Nov 26 - RELEASE_1.1 246: empty unless install-aihelper.ps1 could not set up the AI helper service. }
           AiMsg +
           { Empty unless the command prompt was chosen and set-start-default.ps1 could not write it, or an upgrade of a tree from
             before the home screen kept the prompt (one line saying so). }
           StartMsg +
           { Empty on every first install and on every upgrade that worked. }
           DictMsg +
           { And its pair, for the same reason.  PRE_RELEASE_FIXES 70: empty
             unless an upgrade could not refresh the account vocabularies, in
             which case a command this release added cannot be typed anywhere
             and the reader has to run update.accounts by hand. }
           VocMsg +
           { Beside CredMsg and for the same reason: both are empty on a healthy
             install, and both report a protection that is absent rather than a
             setting that is present. }
           DenyMsg +
           { And with DenyMsg, because they are the two halves of one control:
             DenyMsg reports that sdsshonly carries no deny rights, this reports
             that it has the rights and nobody in it.  Either way an account
             meant to be confined to ssh is not.  PRE_RELEASE_FIXES 135. }
           SshOnlyMsg +
           { And beside DenyMsg for the third time: empty unless the ssh and API
             groups could not be set up, in which case ssh is refused to
             everyone but administrators and the person needs to know now. }
           RouteMsg +
           { EMPTY ON A FIRST INSTALL, and empty on an upgrade that changed
             nothing worth reporting.  PRE_RELEASE_FIXES 88, 70; RELEASE_1.1
             5 D2 for NocaseMsg. }
           UpgMsg +
           VocDoneMsg +
           NocaseMsg +
           GatesMsg +
           MarkerMsg;

    { 20 Sep 26 - ONLY THE FAILURE HALF OF EACH, as four ifs rather than four
      more '+' lines above, because the split is the point: the success half
      of SshMsg, SshLimit, SshFw and ApiFw is StatusReport's job below
      (SshLimit excepted - see there), and a message IsFailureText flags is
      never short, so folding it into FinishReport unconditionally would
      print its remediation block twice on one page. }
    if IsFailureText(SshMsg) then FinishReport := FinishReport + SshMsg;
    if IsFailureText(SshLimit) then FinishReport := FinishReport + SshLimit;
    if IsFailureText(SshFw) then FinishReport := FinishReport + SshFw;
    if IsFailureText(ApiFw) then FinishReport := FinishReport + ApiFw;
    if IsFailureText(PyMsg) then FinishReport := FinishReport + PyMsg;

    { 20 Sep 26 - SAME RULE FOR THE TWO ACCOUNT MESSAGES: AccountsReport
      below carries the "already existed" and "was just made" cases, which
      are not failures and would otherwise print twice. }
    if IsFailureText(AccountMsg) then FinishReport := FinishReport + AccountMsg;
    if IsFailureText(AttachMsg) then FinishReport := FinishReport + AttachMsg;
    if IsFailureText(OpenGatesMsg) then FinishReport := FinishReport + OpenGatesMsg;

    { 20 Sep 26 - THE THREE STATUS LINES, SHORT ONES ONLY.  His spec:
      "<SSH server status line>", then the ssh and the API "user
      availability" lines, each "short one line only".  A message
      IsFailureText flags carries a remediation command and is never short,
      so it is excluded here and picked up by FinishReport above instead -
      the reader still sees it, one paragraph further down, rather than a
      multi-line failure masquerading as a one-line status.  SshLimit is
      DELIBERATELY NOT one of the three: its success text ("ssh is now
      limited to members of sdssh...") is reference material the
      installation documentation now carries, so it contributes to
      StatusReport not at all - only its failure half appears, in
      FinishReport above. }
    StatusReport := '';
    if (SshMsg <> '') and not IsFailureText(SshMsg) then
      StatusReport := StatusReport + SshMsg;
    if (SshFw <> '') and not IsFailureText(SshFw) then
      StatusReport := StatusReport + SshFw;
    if (ApiFw <> '') and not IsFailureText(ApiFw) then
      StatusReport := StatusReport + ApiFw;
    { 26 Sep 26 - a fourth line, only when the Python box was ticked. }
    if (PyMsg <> '') and not IsFailureText(PyMsg) then
      StatusReport := StatusReport + PyMsg;

    { 20 Sep 26 - "TWO ACCOUNTS EXIST: SDSYS AND <name>.  THE NEXT SCREEN
      WILL ASK FOR THEIR PASSWORDS." - his words, checked against what the
      finishing window (finish-install.ps1) actually does rather than
      assumed true.  SDSYS: Set-SdsysPassword always asks, made or already
      there, so that half is unconditional whenever SdsysCode says the
      account exists.  THE INSTALLING USER IS NOT ALWAYS ASKED -
      Set-AttachedAccountPassword reads $cred first and says nothing when a
      credential is already there (measured this pass, on a real install:
      "The account Don already has an SD Core password, so it was left
      alone") - so the sentence is hedged rather than promising a prompt
      that sometimes does not come.  ONE ACCOUNT if attach failed: AttachMsg's
      failure text is already in FinishReport above with its own
      remediation, so this line only ever reports the happy half.  NOTHING
      AT ALL if SdsysCode itself failed: there is no "accounts exist" to
      claim, and AccountMsg's failure text above already carries the
      remediation. }
    { 15 Nov 26 - RELEASE_1.1 320 (VM sit3): NOT A COUNT.  "Two accounts exist: SDSYS and <name>" was false on an upgrade (the
      register also held the old release's accounts) and read "SDSYS and sdsys" when SDSYS itself ran setup.  The line now says
      only what this install made or kept: the administrator account, and the installing user's own account when that is
      someone other than SDSYS. }
    AccountsReport := '';
    if SdsysCode in [0, 2] then
    begin
      if (AttachCode in [0, 2]) and (Lowercase(ExpandConstant('{username}')) <> 'sdsys') then
        AccountsReport := 'The SD Core administrator account is SDSYS. Your account, ' +
          Lowercase(ExpandConstant('{username}')) + ', is an SD Core account too.' + #13#10#13#10 +
          'The next screen will ask for the SDSYS password, and yours too ' +
          'if it is not already set.' + #13#10#13#10
      else
        AccountsReport := 'The SD Core administrator account is SDSYS.' + #13#10#13#10 +
          'The next screen will ask for its password.' + #13#10#13#10;
    end;
    { 25 Oct 26 - the opengates task's result when it is good news (a warning went to FinishReport above). }
    if not IsFailureText(OpenGatesMsg) then
      AccountsReport := AccountsReport + OpenGatesMsg;
    { 20 Sep 26 - THE "TO GIVE SOMEBODY ELSE ACCESS" BLOCK THAT ENDED THIS BOX IS
      OUT, on the owner's rule that dialogs deal only with the installing task and
      that how-to-use text belongs in the installation documentation.  IT IS
      THERE NOW, INCLUDING THE TWO FACTS ITS OLD COMMENTS EXISTED TO PROTECT: the
      keyword on CREATE.ACCOUNT is not optional (message 10082), and the UAC
      confirmation at LOGTO SDSYS cannot be shown over ssh or through most
      remote-control tools, so the screen freezes.  The history (15 and 16 Aug
      2026) is in HISTORY.md. }

    { 20 Sep 26 - THE sshd_config RESULT IS NO LONGER ITS OWN BOX (owner:
      consolidate the popups into the final screen).  The reason it had one -
      that it reports what happened to a file outside SD's tree and can say
      "nothing was changed", which must not be buried under six paragraphs about
      accounts - is met by where it now sits: directly under the ssh result, ABOVE
      the SDSYS and account paragraphs.  See FinishReport above. }

    if not DataTreeAbsent then
    begin
      { 03 Sep 26 - WHAT A KEPT DATABASE DOES NOT CARRY.  PRE_RELEASE_FIXES 135.
        It goes in THIS box, one paragraph under the promise, because that is
        135's whole finding: the box says "YOUR DATA IS UNTOUCHED" and a reader
        fairly takes it as a promise about ACCESS.  The correction belongs where
        the promise is, not in a release note nobody is holding.

        ***GATED ON "SD Core WAS NOT INSTALLED WHEN SETUP STARTED", NOT ON
        "IS THIS AN UPGRADE".***  An in-place upgrade leaves every group and its
        membership alone, so nothing was lost and there is nothing to say.  What
        loses them is the uninstaller, which deletes the three route groups
        outright - and a Windows local group takes its membership with it.  The
        tree then outlives the install, and this is the branch that meets it:
        TrueUpgrade is "the data tree is here AND SD was installed", so inside
        this branch "not TrueUpgrade" is exactly "the product was gone and the
        data stayed".

        EVERY CLAIM IS ABOUT WHAT THE INSTALLER DOES, not about what this
        machine's groups happen to hold, and that is deliberate: an invariant
        cannot go stale between being measured and being read.
        sync-route-groups.ps1 never seeds sdapi and says so in its own header;
        restore-sshonly.ps1 repopulates sdsshonly from the register;  sdssh is
        seeded from sdusers whenever this install had to create it. }
      AccessMsg := '';
      if not TrueUpgrade then
      begin
        { 21 Nov 26 - RELEASE_1.1 369(b): TWO OUTCOMES NOW, TOLD APART BY WHAT SETUP FOUND (RouteGroupsKept, sampled before any file was
          written).  The uninstaller keeps the route groups with kept accounts, so the usual reinstall finds them and seeds nothing:
          every account's ssh, API, files and AI access is as the administrator left it.  Only a machine where the groups were gone
          (an older uninstaller took them, or the tree was moved here) gets them recreated, with ssh from sdusers as before. }
        if RouteGroupsKept then
          AccessMsg :=
            'Your database was kept, and so were its Windows groups:' + #13#10#13#10
        else
          AccessMsg :=
            'Your database was kept, but its Windows groups were recreated:' + #13#10#13#10;

        { ONLY IF THE STEP DID NOT REPORT A PROBLEM.  RestoreSshOnly's failure is
          already in the summary box the reader has just closed, and claiming the
          confinement was restored here would contradict it in the dangerous
          direction - a message asserting a control that is not there, which is
          the fault 133 was filed for. }
        if SshOnlyMsg = '' then
          AccessMsg := AccessMsg +
            '    The ssh-only confinement IS restored, from the account register.' + #13#10;

        if RouteGroupsKept then
          AccessMsg := AccessMsg +
            '    ssh, API, files and AI access are as they were.' + #13#10#13#10
        else
          AccessMsg := AccessMsg +
            '    ssh access is restored for every member of "sdusers".' + #13#10 +
            '    API access is NOT restored.' + #13#10#13#10;

        AccessMsg := AccessMsg +
          'Set access per account, in SD Core as an administrator:' + #13#10#13#10 +
          '    modify.account <name> ssh | api | both | none' + #13#10#13#10;
      end;

      { 03 Sep 26 - THE OTHER HALF OF THE SAME SILENCE.  PRE_RELEASE_FIXES 147:
        after an uninstall that kept the database, the API listens and its rule
        is gone, the tasks page cannot offer the box because sd.conf is
        preserved, and nothing anywhere says so.  A site loses network API
        access and is told only that its data is safe.

        ***IT IS NOT FIXED BY UNGATING THE FIREWALL CALL ABOVE, AND MUST NOT
        BE.***  That is the change 89 rejected: on a preserved tree it would let
        a hidden box NARROW a scope the site chose.  Saying it out loud leaves
        the choice where it belongs and takes nothing away.

        THREE CONDITIONS, EACH DOING WORK.  sd.conf preserved, so "Setup did not
        ask" is true and the case where the firewall step ran and FAILED has its
        own message already.  A listener, so there is something to be
        unreachable.  And a MEASURED absence of the rule - never an assumed one,
        and never "restricted", which is a state somebody chose deliberately
        with remote.api local. }
      { 21 Nov 26 - RELEASE_1.1 368, 369(a).  The two things an uninstall that kept the database closed and this install cannot reopen
        (RadminNoteSaysOn says why): the jobs' tasks - their definitions are in the kept tree - and remote administration.  Results
        only; what to do about them is in the documentation.  Not on an upgrade, where no uninstall ran.  The note is spent here
        whatever it said. }
      { 21 Nov 26 - THE OWNER'S TWO RULES.  (1) A Keep puts the system back as it was; what this installer cannot put back is warned about
        with the exact steps.  (2) "If there are warnings they should not be buried in other text.  They need to be explicit, stand out so
        that they can not be missed."  So every such warning goes to WarnReport (MarkWarn), which the Finished page draws first, in bold
        red; none of them is part of FinishReport.  Here: remote administration and the jobs' tasks (KeptMsg), the access groups when they
        had to be made again (AccessMsg), and the API's missing firewall rule (ApiRuleMsg). }
      { 21 Nov 26 - RELEASE_1.1 370: THE INSTALL NOW TRIES TO PUT THEM BACK (RunRestoreKept: as SDSYS, through one SYSTEM task) and READS what
        came back; only what did not is warned about, with the reason the restore gave and the exact steps.  What did come back is one
        plain line in RestoredMsg.  No restore result at all (it did not run, or did not finish) counts as nothing restored. }
      KeptMsg := '';
      KeptCount := 0;
      RestoredMsg := '';
      if not TrueUpgrade then
      begin
        KeptJobs := KeptJobCount;
        RadminWas := RadminNoteSaysOn;
        RestoreText := '';
        if (KeptJobs > 0) or RadminWas then
          RestoreText := RunRestoreKept;
        RestoreRan := Pos('sdrestore: child exit 0', RestoreText) > 0;
        JobsDone := RestoreNumber(RestoreText, 'RESTORE jobs: ');
        JobsNot := RestoreNumber(RestoreText, ' scheduled again, ');
        { 21 Nov 26 - RELEASE_1.1 370, round 4: the page gives no reason sentences (the owner's layout), only the steps. }
        if RadminWas then
        begin
          if RestoreRan and (Pos('RESTORE remote-admin: open', RestoreText) > 0) then
            RestoredMsg := RestoredMsg + 'Remote administration: on again, as it was before the uninstall.' + #13#10#13#10
          else
          begin
            { 21 Nov 26 - RELEASE_1.1 370, the owner's layout (VM sit12 round 4): heading, how to correct, the command 5 spaces in; no
              reason sentence, no word left dangling on a line of its own. }
            KeptCount := KeptCount + 1;
            KeptMsg := KeptMsg + IntToStr(KeptCount) + '. REMOTE ADMINISTRATION IS OFF.' + #13#10 +
              'To correct, sign into Windows as SDSYS, and start SD Core.' + #13#10 + 'At the colon prompt type:' + #13#10 +
              '     remote.sdsys on' + #13#10#13#10;
          end;
        end;
        if KeptJobs > 0 then
        begin
          if RestoreRan and (JobsDone >= 1) and (JobsNot = 0) then
            RestoredMsg := RestoredMsg + 'Scheduled jobs: ' + IntToStr(JobsDone) + ' scheduled again, as they were before the uninstall.' + #13#10#13#10
          else
          begin
            KeptCount := KeptCount + 1;
            KeptMsg := KeptMsg + IntToStr(KeptCount) + '. SCHEDULED JOBS COULD NOT BE SCHEDULED AGAIN.' + #13#10 +
              'To correct, sign into Windows as SDSYS, and start SD Core.' + #13#10 + 'At the colon prompt type:' + #13#10 +
              KeptJobSteps + #13#10;   { 21 Nov 26 (370): the owner's layout, one command per job }
          end;
        end;
        if KeptCount > 0 then
          KeptMsg := 'WARNING: SOME SETTINGS NEED TO BE FIXED.' + #13#10#13#10 + KeptMsg;   { 21 Nov 26 (370 round 5): the owner's heading; the old one left "NOW." alone on a line }
      end;
      RadminNoteClear;
      PathNoteClear;   { 21 Nov 26 - RELEASE_1.1 371: spent by any install; the wizard already read it }
      WarnReport := '';
      if (not TrueUpgrade) and (not RouteGroupsKept) and (AccessMsg <> '') then
      begin
        WarnReport := WarnReport + MarkWarn('WARNING: THE WINDOWS GROUPS THAT SAY WHO MAY USE ssh, THE API, FILES AND THE AI WERE GONE, ' +
          'SO ACCESS IS NOT AS IT WAS.' + #13#10#13#10 + AccessMsg);
        SetLength(AccessMsg, 0);   { emptied, not assigned '': test-apigate-units counts the one initialisation of AccessMsg }
      end;
      WarnReport := WarnReport + MarkWarn(KeptMsg);

      ApiRuleMsg := '';
      if (not ApiConfAbsent) and ApiListenerAfterwards and (ApiScope = 'none') then
        WarnReport := WarnReport + MarkWarn('WARNING: NO FIREWALL RULE LETS OTHER COMPUTERS REACH THE SD CORE API. To allow it, ' +
          'in SD Core as an administrator:' + #13#10#13#10 + '    remote.api on' + #13#10#13#10 +
          'or "remote.api local" for this computer only.');

      { 30 Aug 26 - REWRITTEN, BECAUSE IT SAID THE OPPOSITE OF WHAT HAD JUST
        HAPPENED.  PRE_RELEASE_FIXES 77.

        IT FIRED ON THE CONDITION THAT MAKES IT FALSE, which is what made it
        provable rather than arguable: this branch is "not DataTreeAbsent", and
        DataTreeUpgrade is "not DataTreeWasAbsent" - THE SAME PREDICATE - and
        that is what gates the generated upgrade branch's [InstallDelete]
        and [Files] entries.  So "the newly built system files were NOT
        installed over it" was printed at precisely the moment they were.

        ***AND THE LINE ABOVE IS WRAPPED THE WAY IT IS ON PURPOSE.***  ISCC
        splits the file into sections BEFORE any Pascal comment is understood,
        so a bracketed word that starts a line is read as a SECTION TAG even
        inside braces.  This comment first said "... [InstallDelete] and" /
        "[Files].  So ..." and cost a cycle step: "Error on line 3319: Invalid
        section tag.  Compile aborted."  Same class as the "#" hazard the
        SuppressibleMsgBox comment above records - a character that means
        something to a layer that runs before the one you are writing for.
        NEVER LET A LINE IN THIS FILE BEGIN WITH [Anything] UNLESS IT IS
        MEANT AS A SECTION HEADER.  "Upgrading an existing
        database in place is not yet supported" had been false since 25 Aug
        2026, when the owner ruled "preserve the user's own files, replace all
        the shipped ones" and it was built and verified (task table H.3).

        THE ORIGINAL PURPOSE WAS SOUND AND IS KEPT: say out loud what was and
        was not touched, so that nobody has to guess.  What changed is that the
        answer is now the other way round.

        MEASURED BEFORE IT WAS REWORDED, on the owner's own 30 Aug reinstall:
        voc.dic, dict.dic, accounts.dic, $map.dic and three os.users.dic
        records all carried the install's timestamp, in the tree this box had
        just called untouched.

        THE THIRD PARAGRAPH IS NOT PADDING.  sd.conf being onlyifdoesntexist is
        why re-running the installer does NOT turn the API back on, which cost
        the owner a confused half hour on 30 Aug 2026.  Saying it here is the
        cheapest place it can be said.

        EVERY CLAIM BELOW COMES FROM stage.py's OWN LISTS - SDSYS_PRESERVE for
        what is kept, SDSYS_SHIP minus it for what is replaced.  Check it there
        rather than against this comment if either list moves. }
      { PRE_RELEASE_FIXES 150, 3 Sep 26 - WIDENED, NOT TRIMMED: with 135's
        AccessMsg and 147's ApiRuleMsg this box reached ~818px as a plain MsgBox
        and its tail fell off a 768 screen, so it was moved to the same custom
        form as the healthy-install box, which scrolls when it will not fit.
        20 Sep 26 - AND NOW IT IS NOT A BOX AT ALL: it is appended to FinishReport
        and drawn on the Finished page with the rest, so an upgrade over a kept
        database no longer raises a second popup.  The scrolling fallback went
        with it (ShowFinishedReport). }
      FinishReport := FinishReport +
             'An existing SD Core database was found at ' + ExpandConstant('{#DataDir}\sdsys') + ' ' +
             'and was kept.' + #13#10#13#10 +
             { PRE_RELEASE_FIXES 135.  Directly under the promise it qualifies,
               and empty on an in-place upgrade - see the builder above. }
             AccessMsg +
             RestoredMsg +
             'SD Core''s own system files were replaced.' + #13#10#13#10 +
             { 30 Aug 26 - THE LAST SENTENCE WENT STALE BETWEEN BEING WRITTEN AND
               BEING READ, WHICH IS THIS FILE'S OLDEST HABIT.  It said "edit
               sd.conf and restart the SD service", which was the only way when
               77 was fixed a few hours earlier - and PRE_RELEASE 78 shipped
               "remote.api on|local|off" in the SAME install, which does exactly
               that and reads the file back afterwards.  Caught by looking at
               the rendered box rather than at the source.  The tasks-page
               message above carries the same warning from 21 and 25 Aug: "each
               time the text went on asserting the old shape until somebody
               noticed." }
             'Your configuration (sd.conf) was not changed.' +
             { PRE_RELEASE_FIXES 147.  Last, because it is the exception to the
               sentence immediately above it: the configuration was kept and the
               rule in front of it was not.  Empty unless that was measured. }
             ApiRuleMsg + #13#10#13#10;
    end;

    { AND THE INSTALL ENDS IN SD.  Owner's decision, 21 Aug 2026: the installing
      user's password is collected by leaving them in SD, not by an installer
      password page.  The function's own comment carries why it is here rather
      than in a postinstall [Run] entry, which is where the plan put it.

      LAST OF EVERYTHING, AND AFTER EVERY BOX.  It needs the ACLs set at the
      top of this step and the account AdoptAccount made; and a modal box
      holding focus while SD asks for a password is how a password is typed
      into the wrong window.

      ONLY WHEN AN ACCOUNT WAS JUST MADE.  Code 2 is the reinstall case: that
      account was left alone and keeps whatever password it had.  If it has
      none, LOGIN asks the first time its owner opens it - the rule lives
      there and this is only the install's convenience.

      A SILENT INSTALL NEVER REACHES THIS LINE, because the WizardSilent guard
      above it exits first.  That is deliberate and needs no second test: an
      unattended deployment must not put a console in front of nobody, and the
      account it leaves without a password is the case LOGIN exists for.

      NO BOX IF IT FAILS, ONLY A LOG LINE.  Exec answers whether the process
      STARTED, and the only reason it would not is a missing sd.exe - which the
      user is about to discover for themselves, having just been told to type
      "sd".  There is nothing a box could say that the next thing they do will
      not. }
    { 22 Aug 26 - RECORDED HERE, RUN LATER.  This used to call the password step
      directly, which opened SD while the wizard was still on screen.  The check
      runs from DeinitializeSetup now, once the window has gone, so all that
      happens here is remembering that the install got this far. }
    InstallReachedPostInstall := True;
    { 18 Sep 26 - THERE IS NO PASSWORD STEP ANY MORE, RELEASE_1.1 64, SO THE
      VARIABLE THAT SAID WHETHER TO RUN ONE IS DELETED RATHER THAN LEFT FALSE.
      PasswordStepWanted was '(AdoptCode = 0)' - true only when the install had
      just made the person's account, with no credential - and nothing opens a
      session to collect one now.  The one account is SDSYS, and it
      authenticates with its WINDOWS password, which install-sdsys.ps1 generates
      and prints into its own log.  finish-install.ps1's dead -WithPassword half
      left in the same change, so this hook remembers one thing: THAT THE
      INSTALL GOT THIS FAR, which is what DeinitializeSetup's guard reads. }
  end;
end;

procedure CurPageChanged(CurPageID: Integer);
begin
  { 21 Nov 26 - RELEASE_1.1 371: the PATH box was unticked here when PathNoteSaysOff.  30 Nov 26 - S.316: there is no PATH box
    any more; the [Registry] entry's own Check reads PathNoteSaysOff instead. }

  { 22 Aug 26 - THE FINISHED PAGE SAYS WHAT HAPPENS NEXT.  Owner, looking at
    it: "the last pane of the wizard doesn't say anything about the script that
    is going to run after the user clicks Finish".  It said Inno's stock text -
    Setup has finished, click Finish to exit - which is now untrue by omission:
    clicking Finish opens a console window that asks for a password.

    20 Sep 26 - AND IT NOW CARRIES THE WHOLE REPORT.  The closing report used to
    appear in a modal box at ssPostInstall (and a second box for the sshd_config
    result) BEFORE this page, dismissed before the reader got here.  Owner:
    "Can the information on the two popups be consolidated into the final
    screen".  So this page opens with "Setup has finished", then FinishReport
    (what happened, and any step that did not complete with the command to run),
    then the sentence about the window that opens on Finish.

    THE STOCK LABEL CLIPS SILENTLY and would hide the tail of a long report, which
    is where the repair commands are - the first version of this page was cut off
    mid-sentence for exactly that reason (22 Aug 26).  So the report is drawn by
    ShowFinishedReport, which lays the paragraphs out itself and falls back to a
    scrolling memo when they will not fit.  The flag stops a second CurPageChanged
    from drawing it twice.

    20 Sep 26 - AND THE WRAPPER IS NOW HIS SPEC, NOT A PARAGRAPH THIS
    PROCEDURE WROTE.  PROJECT_STATUS.md "START HERE", verbatim, six lines
    for a clean install.  The sign-out line is fixed text here rather than
    built in CurStepChanged (it no longer names the sdusers group - the
    installation documentation carries that level of detail now).
    FinishReport, StatusReport and AccountsReport are the three pieces
    CurStepChanged assembled - see the comment above FinishReport's
    assignment there for what each one holds and why the split exists.  The
    old closing sentence ("When you click Finish, a window opens...") is
    gone: AccountsReport's own second line now says what that window will
    ask for, which is the same information stated once rather than twice. }
  if (CurPageID = wpFinished) and InstallReachedPostInstall and not FinishReportShown then
  begin
    FinishReportShown := True;
    ShowFinishedReport('SD Core is installed.' + #13#10#13#10 +
      WarnReport +
      'You must sign out or restart before using SD Core.' + #13#10#13#10 +
      FinishReport +
      StatusReport +
      AccountsReport +
      'Information status will be available if requested.');
  end;

  (* 20 Sep 26 - THE "OpenSSH Server is already installed" POPUP IS GONE, and with
     it the silent-mode guard that existed only to stop that box blocking a
     silent install.  Owner: it should not be the first thing that pops up, and
     "the whole text could be summarized on the screen where it would be chosen
     ... with the simple line 'The ssh server is already installed.'"  The line
     is now the group heading of the two present-server tasks (see [Tasks]).
     Four rewordings of the old box are in the history of PRE_RELEASE_FIXES 76
     and HISTORY.md; the pattern they record - a box asserting a shape the file
     had stopped having - is the reason to prefer a heading over a paragraph.
     NOTHING ELSE IN THIS PROCEDURE CAN BLOCK A SILENT INSTALL: it only sets a
     label caption. *)
end;

{ ---------------------------------------------------------------------------
  Uninstall
  --------------------------------------------------------------------------- }

procedure RemoveFromPath;
var
  Path, Dir, Lower, LowerDir, Rebuilt: String;
  P: Integer;
begin
  (* INNO DOES NOT UNDO AN APPENDED PATH.  The [Registry] entry appends to the
     existing value with the olddata constant, and the uninstaller has no way
     to know which part it contributed - so by default it leaves a dead
     directory on the system PATH for ever.  Measured 14 Aug 2026: after a
     clean uninstall the SD directory was still on PATH.  Strip it by name.

     This comment is not brace-delimited on purpose: a brace comment cannot
     mention a brace-delimited Inno constant, because the first closing brace
     ends the comment and everything after it is parsed as code. *)
  if not RegQueryStringValue(HKLM, 'SYSTEM\CurrentControlSet\Control\Session Manager\Environment', 'Path', Path) then
    Exit;

  Dir := ExpandConstant('{app}\usr\bin');
  Lower := ';' + Lowercase(Path) + ';';
  LowerDir := ';' + Lowercase(Dir) + ';';
  P := Pos(LowerDir, Lower);
  if P = 0 then
    Exit;

  { Rebuilt from the original text, so surviving entries keep their case. }
  Rebuilt := Copy(Path, 1, P - 1) + Copy(Path, P + Length(Dir) + 1, MaxInt);
  if (Length(Rebuilt) > 0) and (Rebuilt[1] = ';') then
    Delete(Rebuilt, 1, 1);

  (* AND THE SAME AT THE OTHER END, WHICH WAS MISSING AND LEFT AN EMPTY PATH
     ENTRY BEHIND ON EVERY UNINSTALL.  Reported by the owner on 16 Aug 2026,
     who read the system PATH and found 23 empty entries in 30 - the visible
     symptom being a long run of semicolons that makes it look as though SD
     was never added at all.

     The cause is an asymmetry two lines up: the head copy KEEPS the separator
     that preceded our directory, while the tail copy starts AFTER the one that
     followed it.  With an entry in the middle that is exactly right - "a;" and
     "b" rejoin as "a;b".  With our entry LAST, and Inno always appends so it
     always is, the tail is empty and the kept separator dangles.  The next
     install then appends after it, so the run grows by one every cycle.

     A LOOP, NOT A SINGLE STRIP, AND THAT IS THE USEFUL PART: after our entry
     is removed, every empty slot this bug ever left is trailing, so this
     clears the whole accumulated run on the next uninstall rather than only
     the one just created.  It can only ever delete separators, never a real
     entry, which is what makes it safe to apply to a PATH we do not own. *)
  while (Length(Rebuilt) > 0) and (Rebuilt[Length(Rebuilt)] = ';') do
    Delete(Rebuilt, Length(Rebuilt), 1);

  RegWriteExpandStringValue(HKLM, 'SYSTEM\CurrentControlSet\Control\Session Manager\Environment', 'Path', Rebuilt);
end;

(* Take SD's AllowGroups block back out of sshd_config.

   BECAUSE IT IS THE ONE THING SD WROTE OUTSIDE ITS OWN TREE.  Everything else
   the uninstaller leaves behind is either the user's data or a group their data
   is ACL'd to; this is a line in somebody else's configuration file, and
   leaving it would keep restricting who may ssh into a machine that no longer
   has SD on it.  The script removes only what is between its own markers and
   is a no-op if the block is not there, so this is safe on a machine where the
   task was never ticked.

   AT usUninstall, NOT usPostUninstall: by the latter the script it runs has
   already been deleted along with the rest of {app}.

   Not brace-delimited, for the reason RemoveFromPath gives above - and this
   comment is how that trap was hit a second time. *)
procedure RemoveAllowGroups;
var
  Ps, Script: String;
  Code: Integer;
begin
  Script := ExpandConstant('{app}\allow-ssh-groups.ps1');
  if not FileExists(Script) then
    Exit;
  Ps := ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe');
  Exec(Ps, '-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' + Script + '" -Remove',
       '', SW_HIDE, ewWaitUntilTerminated, Code);
end;

(* Take SD's own API firewall rule away.

   AND THIS ONE IS REMOVED WHERE THE ssh RULE IS NOT, which looks like the same
   decision going two ways and is not.  The ssh rule was created by the OpenSSH
   capability, the capability stays behind, and putting the rule back would mean
   WIDENING it - an uninstaller must not open a port on its way out.  THE API
   RULE IS SD'S OWN: api-firewall.ps1 created it, it names a port only SD
   listens on, and removing it CLOSES rather than opens.  Leaving it would
   leave a rule for a service that is gone, pointing at a port that will admit
   whatever binds it next.

   03 Dec 26 - RELEASE_1.1 454 (the owner, 3 Dec 2026, Linux chat relayed in mail T1545: "336 all settings should be kept on all
   four versions when keep is chosen"; Linux's deletesdcore.sh, both Solos the same).  NOW ONLY WHEN THE CONFIGURATION GOES.
   With sd.conf kept the rule stays as it is (the API's setting is part of the configuration, as 434 made sd-tls\sdsys-api), and
   a reinstall finds it; the reason above holds for a removal that keeps nothing.  So this runs at usPostUninstall, after the
   Keep or Delete answer, where api-firewall.ps1 is already gone with {app}: the one rule SD made is removed here directly by name
   (what api-firewall.ps1 -Remove did) and READ BACK; the log says which.

   Not brace-delimited - see RemoveFromPath. *)
procedure RemoveApiFirewall;
var
  Code: Integer;
begin
  if not Exec(ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe'),
              '-NoProfile -NonInteractive -Command "Remove-NetFirewallRule -Name ''SD-API-In-TCP'' -ErrorAction SilentlyContinue; ' +
              'if (Get-NetFirewallRule -Name ''SD-API-In-TCP'' -ErrorAction SilentlyContinue) { exit 1 } else { exit 0 }"',
              '', SW_HIDE, ewWaitUntilTerminated, Code) then
    Log('SD: the API firewall rule SD-API-In-TCP could not be removed: PowerShell did not run.')
  else if Code = 0 then
    Log('SD: the API firewall rule SD-API-In-TCP is gone (the configuration was not kept).')
  else
    Log('SD: the API firewall rule SD-API-In-TCP is STILL THERE after its removal (exit ' + IntToStr(Code) + ').');
end;

{ 14 Nov 26 - RELEASE_1.1 283.  Run at usUninstall BEFORE RemoveApiFirewall: the rule is read while it still exists.  An open one
  is noted (see ApiNoteKey); anything else, including a scope that could not be read, clears the note, so a stale 'open' can never
  survive a rule that was closed.  Whether sd.conf survives is asked later, at usPostUninstall, which clears the note when it did not. }
{ 03 Dec 26 - RELEASE_1.1 445: AND THE NETWORK TYPES the open rule had (ApiProfiles), so a reload puts a narrowed rule back narrowed;
  types that cannot be read leave no ApiProfiles value, and that reload is every type. }
procedure SaveApiAccessNote;
var
  Profiles: String;
begin
  if GetApiRuleScope = 'open' then
  begin
    RegWriteStringValue(HKLM64, ApiNoteKey, 'ApiAccess', 'open');
    Profiles := GetApiRuleProfiles;
    { 03 Dec 26 - RELEASE_1.1 445 (Fable's review, finding 5): types that cannot be read are noted 'unknown', not left out, so the
      reload can say it opened every type instead of widening a narrowed rule without a word. }
    if Profiles <> '' then
      RegWriteStringValue(HKLM64, ApiNoteKey, 'ApiProfiles', Profiles)
    else
      RegWriteStringValue(HKLM64, ApiNoteKey, 'ApiProfiles', 'unknown');
  end
  else
    ApiNoteClear;
end;

(* Take the administrator's scheduled jobs away: every Task Scheduler task
   SET.JOB made, then the definitions beside the data tree.

   10 Nov 26 - RELEASE_1.1 222, from Linux's deletesdcore.sh (S.102 stage 3),
   which stops and removes every sdcore-job timer and unit FIRST and then
   removes the definitions.  A TASK LEFT BEHIND WOULD START A PROGRAM THAT IS
   GONE, as SDSYS, at whatever time it was given, for as long as the machine
   lives.  So this is done on a silent uninstall too, and whether or not the
   database is kept: like RemoveApiFirewall it closes rather than opens.  The
   definitions go with the tasks because a definition with no task is nothing
   SET.JOB would read as a job that runs.

   THE HELPER'S OTHER VERBS ARE SDSYS'S ALONE AND THIS ONE IS NOT: whoever is
   uninstalling is an administrator and not SDSYS, and the verb only removes.

   AT usUninstall for the same reason as RemoveAllowGroups: by usPostUninstall
   the script has been deleted with the rest of the application directory.
   That is also before the [UninstallRun] entries stop the server.

   21 Nov 26 - RELEASE_1.1 368, from Linux S.284: ONLY THE TASKS GO NOW (job-unschedule).  The definitions stay in the data tree, so a
   Keep keeps the administrator's jobs and a Delete takes them with the tree (DelTree); the paragraph above about the definitions
   going with the tasks held while nothing could keep them.  The reinstall reports how many it found (KeptJobCount); it cannot register
   their tasks again, which run as SDSYS and can be registered only by SDSYS (row 280).

   Not brace-delimited - see RemoveFromPath. *)
procedure RemoveScheduledJobs;
var
  Ps, Script: String;
  Code: Integer;
begin
  Script := ExpandConstant('{app}\sd-jobs.ps1');
  if not FileExists(Script) then
    Exit;
  Ps := ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe');
  Exec(Ps, '-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' + Script + '" job-unschedule',
       '', SW_HIDE, ewWaitUntilTerminated, Code);
end;

(* Take remote administration away: the broker task \SD\sdcore-radmin, SD's remote administration block in sshd_config (sshd restarted),
   SDRADMIN out of sdssh and disabled, its deny rights, and <ProgramData>\SD\remote-admin.

   13 Nov 26 - RELEASE_1.1 202, from Linux's deletesdcore.sh (S.106), which removes the sdsys arm.  Like RemoveScheduledJobs it closes and
   never opens, so it runs on a silent uninstall too and whether or not the database is kept; and at usUninstall because the script goes
   with {app}.  THE ACCOUNT ITSELF IS LEFT, disabled and still in sdusers, for the "Remove the Windows accounts SD Core created?" question,
   which removes every account carrying SD's stamp; that question reads sdusers, so -Remove does not take SDRADMIN out of it.  The other
   sshd block (allow-ssh-groups.ps1's, RemoveAllowGroups) and this one each leave the other alone.

   Not brace-delimited - see RemoveFromPath. *)
procedure RemoveRemoteAdmin;
var
  Ps, Script: String;
  Code: Integer;
begin
  Script := ExpandConstant('{app}\remote-admin.ps1');
  if not FileExists(Script) then
    Exit;
  Ps := ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe');
  Exec(Ps, '-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' + Script + '" -Remove',
       '', SW_HIDE, ewWaitUntilTerminated, Code);
end;

(* Copy the account sweep somewhere that outlives the application directory.

   PRE_RELEASE_FIXES 39.  The sweep is offered AFTER the database question, and
   that question is at usPostUninstall - by which point {app} and everything in
   it is gone.  So the script is taken now, while it still exists.

   A FAILED COPY LEAVES SdAccountsScript EMPTY AND THE PROMPT IS NOT OFFERED.
   Asking a question whose Yes cannot be carried out is worse than not asking.

   Not brace-delimited - see RemoveFromPath. *)
procedure StashAccountSweep;
var
  Src, Dst: String;
begin
  { 19 Nov 26 - RELEASE_1.1 357: the AI helper's script too, for its service profile after the database question (see AiHelperScript). }
  AiHelperScript := '';
  Src := ExpandConstant('{app}\install-aihelper.ps1');
  Dst := ExpandConstant('{tmp}\install-aihelper.ps1');
  if FileExists(Src) then
    if CopyFile(Src, Dst, False) then
      AiHelperScript := Dst;

  SdAccountsScript := '';
  Src := ExpandConstant('{app}\remove-sdaccounts.ps1');
  if not FileExists(Src) then
    Exit;
  Dst := ExpandConstant('{tmp}\remove-sdaccounts.ps1');
  { 1 Sep 26 - CopyFile, not FileCopy.  Inno renamed the support function and
    warns "Support function FileCopy has been renamed. Use CopyFile instead" on
    every build; identical signature (SourceFile, DestFile, FailIfExists). }
  if CopyFile(Src, Dst, False) then
    SdAccountsScript := Dst;
end;

(* REMOVE SD CORE'S THREE ROUTE GROUPS AT UNINSTALL.  PRE_RELEASE_FIXES 74,
   owner's ruling 2 Sep 2026: "remove the groups at uninstall".

   THREE, NOT FOUR.  sdusers STAYS and its reason is unchanged: deleting it
   would orphan the permissions on the database, which this uninstall
   deliberately leaves behind unless the user asked otherwise.

   sdsshonly IS THE ONE THAT MATTERS, AND REMOVING IT CHANGES BEHAVIOUR RATHER
   THAN JUST TIDYING.  It carries SeDenyInteractiveLogonRight and
   SeDenyRemoteInteractiveLogonRight (deny-logon.ps1:29), so an account KEPT by
   the question above is, until now, still denied the console and Remote Desktop
   by a group belonging to software that has uninstalled itself.  Removing it
   gives those accounts the console back - which is the model the closing page
   already states, "accounts you keep are ordinary Windows accounts once SD Core
   is gone".  A deny that outlives the thing that imposed it was never part of
   that promise.

   UNCONDITIONAL, AND CALLED BEFORE THE TWO QUESTIONS RATHER THAN AFTER THEM.
   The obvious placement is "after the account sweep", and it is wrong: that
   block Exits early three times - no stashed script, no {username}, or the user
   answering No - so a call at the end would be SKIPPED on exactly the common
   path, where the accounts are kept.  These groups go whatever is answered
   about accounts and about the database, so they go where nothing can skip
   them.

   REMOVING THEM FIRST DOES NOT DISTURB THE SWEEP: remove-sdaccounts.ps1 finds
   its candidates through sdusers, which stays, and deleting an account drops
   its memberships anyway.

   net.exe RATHER THAN A SCRIPT, because by usPostUninstall {app} and
   everything in it is gone - the same constraint that makes StashAccountSweep
   copy its script to {tmp} first.  net.exe is in {sys} and is always there.

   A GROUP THAT IS ALREADY ABSENT IS NOT AN ERROR, and the exit code is
   deliberately not tested: net returns non-zero for "does not exist", and a
   stand-alone install never created sdssh or sdapi at all.  An uninstaller that
   reported a failure for work it did not need to do would be worse than one
   that says nothing.  Not brace-delimited - see RemoveFromPath. *)
procedure RemoveSdGroups;
var
  Net: String;
  Code: Integer;
begin
  { 02 Sep 26 - NOT ON A SILENT UNINSTALL.  Owner, 2 Sep 2026: "if we don't
    allow silent installs, we should not allow silent uninstalls."  Refusing
    them outright is not available - cycle.ps1:497 runs the uninstaller with
    /VERYSILENT and the development cycle would stop - but the principle
    applies to THIS step, and it is the step that needed it.

    REMOVING sdsshonly IS A SECURITY-POSTURE CHANGE, NOT TIDYING.  It gives any
    KEPT account the console and Remote Desktop back.  Doing that unattended,
    with nobody shown the closing page that says so, is the shape the owner was
    objecting to.

    SO THE REMOVAL IS TIED TO THE DISCLOSURE: the page that announces it only
    renders on an interactive uninstall, and now so does the removal.  The two
    cannot drift apart, which is what PRE_RELEASE_FIXES 74 was filed about in
    the first place - a disclosure that did not match what was left behind.

    THE COST, STATED: a scripted unattended uninstall still leaves the three
    groups, so 74 is fixed on the interactive path only.  That is the safe
    direction - it leaves MORE behind rather than silently changing who can
    sign in - and it matches sd.iss's existing rule that a silent uninstall
    never deletes the database. }
  if UninstallSilent then
    Exit;

  { 21 Nov 26 - RELEASE_1.1 369(b): ONLY sdsshonly GOES HERE NOW.  It is the one route group that carries Windows rights (the console
    and Remote Desktop denials), so the reason above is its alone.  The six that only SAY which account may use which route (sdssh, sdapi,
    sdfiles, sdfileswrite, sdfilesadmin, sdaiusers) used to go here too, and a Keep reinstall then found them gone: API, files and AI were
    off for every account and ssh was on for every member of sdusers (the seed of sync-route-groups.ps1), which is not what the
    administrator had set.  They stay with the kept accounts and go with the accounts or the data tree - RemoveRouteGroups, as Linux's
    deletesdcore.sh keeps them with the accounts (Linux mail 22 Nov, cell Core S5). }
  Net := ExpandConstant('{sys}\net.exe');
  Exec(Net, 'localgroup sdsshonly /delete', '', SW_HIDE, ewWaitUntilTerminated, Code);
end;

{ 21 Nov 26 - RELEASE_1.1 369(b).  THE SIX ROUTE GROUPS THAT HOLD AN ADMINISTRATOR'S CHOICE - sdssh, sdapi, sdfiles, sdfileswrite,
  sdfilesadmin, sdaiusers - removed WHEN THEIR ACCOUNTS OR THEIR DATA TREE ARE: after the accounts sweep removed the accounts (their
  memberships went with them, so the groups are empty), and where no data tree survives the uninstall (the reinstall then starts as a
  first install and must not meet old members).  On a Keep with the accounts kept they stay, as sdsshnokey does for the same reason
  (OfferAccountRemoval); sync-route-groups.ps1 then finds each one and seeds nothing, so the reinstall changes nobody's access.
  NOT ON A SILENT UNINSTALL, as before: a silent one keeps the database and the accounts, and so keeps these.  Absent is not an error;
  the exit code is not tested.  Not brace-delimited - see RemoveFromPath. }
procedure RemoveRouteGroups;
var
  Net: String;
  Code: Integer;
begin
  if UninstallSilent then
    Exit;

  Net := ExpandConstant('{sys}\net.exe');
  Exec(Net, 'localgroup sdssh /delete',     '', SW_HIDE, ewWaitUntilTerminated, Code);
  Exec(Net, 'localgroup sdapi /delete',     '', SW_HIDE, ewWaitUntilTerminated, Code);
  { 25 Oct 26 - RELEASE_1.1 171: the two groups of the files-only SDNet login route go with the others. }
  Exec(Net, 'localgroup sdfiles /delete',      '', SW_HIDE, ewWaitUntilTerminated, Code);
  Exec(Net, 'localgroup sdfileswrite /delete', '', SW_HIDE, ewWaitUntilTerminated, Code);
  Exec(Net, 'localgroup sdfilesadmin /delete', '', SW_HIDE, ewWaitUntilTerminated, Code);
  { 13 Nov 26 - RELEASE_1.1 246: the AI gate's group goes with the others. }
  Exec(Net, 'localgroup sdaiusers /delete',    '', SW_HIDE, ewWaitUntilTerminated, Code);
end;

{ PRE_RELEASE_FIXES 140, owner's ruling 2 Sep 2026.  REMOVE sdusers WHEN NO DATA
  TREE SURVIVES THIS UNINSTALL - not when a particular button was pressed.

  WHAT WENT WRONG, MEASURED END TO END ON GUEST Windows 11 - Test 10.  Delete
  the database, keep the accounts, reinstall: every former SD account came back
  in sdusers AND in sdssh, not in sdsshonly, and not in the SD register at all.
  So it could reach the machine over ssh, and the console and Remote Desktop
  denials no longer applied to it - sdsshonly carries those rights ON THE GROUP,
  and an empty group denies nobody.  The reinstall does not merely fail to
  restore the confinement, it POSITIVELY GRANTS ssh back: sync-route-groups.ps1
  seeds sdssh from sdusers, correctly for its own case, and the account never
  left sdusers.

  THE OLD COMMENT NAMED THE CONDITION IT DID NOT TEST.  sdusers was kept
  unconditionally, justified as "a data tree the user chose to keep is ACL'd to
  it, so deleting the group would orphan the permissions on their own database"
  - a reason that is conditional on the tree surviving, applied by code that was
  not.  With the database deleted there is no tree to orphan, and the group's
  only remaining effect is to hand the next install a seed list of accounts that
  no longer have SD accounts.

  ***AND GATING ON THE ANSWER ALONE IS NOT ENOUGH, WHICH IS WHY THIS TAKES A
  PARAMETER RATHER THAN READING THE BUTTON.***  Three Exits stand between
  RemoveSdGroups and the question - "the tree is already gone", UninstallSilent,
  and then KeepOrDelete - so a machine whose tree was deleted by hand, or by an
  uninstall that failed half way, never reaches the question and would keep the
  group with no button ever pressed.  "Is there a tree afterwards" covers all
  three, and gets the silent case right for free: a silent uninstall keeps the
  database, so it keeps the group.

  IT NARROWS RATHER THAN CLOSES, AND THE OWNER WAS TOLD SO BEFORE HE CHOSE.  The
  Windows accounts themselves stay - enabled, with their passwords, in their
  sdu_ groups.  What goes is the seed list that hands them ssh back on the next
  install.  They lose the route in, not their existence. }
procedure RemoveSdUsersGroup;
var
  Net: String;
  Code: Integer;
begin
  Net := ExpandConstant('{sys}\net.exe');
  Exec(Net, 'localgroup sdusers /delete', '', SW_HIDE, ewWaitUntilTerminated, Code);
  { 25 Oct 26 - S.66, RELEASE_1.1 170: the shared account's group goes with the data tree it belonged to (Linux removes it on a full DELETE only).
    It has no members, so nothing is lost. }
  Exec(Net, 'localgroup sdg_shared /delete', '', SW_HIDE, ewWaitUntilTerminated, Code);
end;

{ THE TWO DESTRUCTIVE QUESTIONS ASK WITH LABELLED CHOICES, NOT Yes/No.
  Owner's ruling, 2 Sep 2026, on PRE_RELEASE_FIXES 139: "if possible label the
  buttons Keep and Delete, no ambiguity."  He had just answered both prompts on
  guest Test 10 and got both backwards - reporting the database kept and the
  accounts gone, when the data tree was gone and the accounts were untouched.
  Both questions had the same shape, one after the other, and in each of them
  the safe answer was the negative one.

  EVERY FACT BELOW IS MEASURED, not read out of the help, which is a compressed
  .chm and cannot be searched from the build tree.  probe-taskdialog.iss, in
  gplbld, compiled and ran each one on 2 Sep 2026, and is kept so this stays
  re-checkable when Inno changes - three of them are invisible to a compiler.

  ITS NAME IS WRITTEN WITHOUT A PATH SEPARATOR ON PURPOSE.  assert-current
  decides whether a gplbld script ships by looking for a quote or a slash before
  its name in this file (assert-current.ps1:1007), which is how wiring one into
  the install silently puts it back under the staleness guard.  Written
  "gplbld/probe-taskdialog.iss" it read as a Source line, and the 19:40:27 cycle
  duly reported the probe as shipping when it does not:

    MB_YESNO or MB_DEFBUTTON2   COMPILES, then fails at RUN time with "Internal
                                error: TaskDialogMsgBox: Invalid Buttons".  The
                                MB_DEFBUTTON flags are not accepted here, so the
                                default button cannot be set through them.
    bare MB_YESNO               accepted.  Renders as stacked COMMAND LINKS
                                carrying the labels, not as push buttons.
    Labels[0] / Labels[1]       IDYES / IDNO.
    focus                       follows Labels[0].
    Escape, and the X           THERE IS NO X, AND ESCAPE DOES NOTHING.  The
                                dialog cannot be dismissed without choosing,
                                which is why no third outcome is handled below.
    in an UNINSTALLER           WORKS, same mapping as in Setup.  Inno's
                                uninstaller is a separate executable, so this
                                did not follow from the Setup measurement; the
                                probe was made uninstallable and run.

  ***SO THE ORDER IS FORCED RATHER THAN PREFERRED.***  Focus follows Labels[0],
  so the safe answer has to be first - which makes Keep IDYES and Delete IDNO,
  the INVERSE of what both call sites tested before this change.

  THE INVERSION LIVES HERE, ONCE.  Two copies of a reversed test is how the
  next person ships a Keep link that deletes, and this function exists to make
  that impossible rather than merely unlikely.

  NO FALLBACK IS HANDLED, and that is a consequence of MinVersion rather than
  an omission.  The owner's ruling of 2 Sep 2026 admits Windows 10 and 11 and
  nothing earlier, and task dialogs are universal on both, so the plain-MsgBox
  path - where these labels would be lost and the buttons would read Yes/No
  again - cannot arise.  See MinVersion in [Setup]: raise that floor and this
  stays true; lower it and this comment is the thing that stops being so.

  IT RETURNS "DELETE", NOT "YES".  A caller reading "if KeepOrDelete then" is
  reading "if the user chose Delete", which is the question actually asked. }
function KeepOrDelete(const Instruction, Text: String): Boolean;
var
  Labels: TArrayOfString;
begin
  SetArrayLength(Labels, 2);
  Labels[0] := 'Keep';
  Labels[1] := 'Delete';
  Result := TaskDialogMsgBox(Instruction, Text, mbConfirmation, MB_YESNO, Labels, 0) = IDNO;
end;

{ THE ANSWER IS RECORDED AND CONFIRMED, BOTH WAYS.  PRE_RELEASE_FIXES 139's
  second half, on the owner's ruling of 2 Sep 2026.

  WHAT IT FIXES, AND THE ASYMMETRY IS THE DEFECT.  The accounts question below
  confirms afterwards both ways and leaves sd-remove-accounts.log behind.  This
  one did neither: its only MsgBox fired when DelTree FAILED, so permanently
  destroying every account, every password and the configuration was the
  QUIETEST path through the whole wizard.  The more destructive of the two
  questions had the less feedback.

  IT ALWAYS WRITES, INCLUDING ON "KEEP".  A log written only when something was
  destroyed cannot tell "kept" from "never asked", and that is the distinction
  somebody reads it for.  On 2 Sep 2026 the data tree was gone, the owner
  believed he had kept it, and nothing on disk could say which had been chosen -
  so the entry could not record whether the click was wrong or the code was.

  AND IT IS STAMPED, because on that same day a copy of the ACCOUNTS log from an
  EARLIER uninstall was nearly taken for that run's.  A log that cannot say WHEN
  answers about the wrong run, confidently.

  Append: False - one line, this uninstall's.  The install that follows a
  removal writes nothing here, so the newest file is always the last answer
  given, and the stamp says whether that was a minute ago or last month. }
{ 16 Sep 26 - RELEASE_1.1 38.  IT NOW CARRIES BOTH ANSWERS, AND THAT IS WHY IT
  GREW PARAMETERS RATHER THAN GAINING A TWIN.  The owner's 15 Sep refinement
  makes the database and the configuration two separately selectable items, so
  there are two answers to record - but the header above is emphatic that two
  dialogs about one outcome is how a reader learns to click through them, and
  an uninstall is exactly where that habit costs a database.  So: TWO log
  lines, ONE dialog stating both. }
{ 03 Dec 26 - RELEASE_1.1 450 (agreed with Linux, mail T0720): the uninstall keeps SD's local-only ListenAddress block (439), so the
  ssh server SD installed is not opened to other computers on the way out.  Said in the closing box, with the lines to delete, as
  Linux's uninstaller names its drop-in.  '' when sshd_config has no such block. }
function SshLocalOnlyKeptNote: String;
var
  Cfg: String;
  Text: AnsiString;
begin
  Result := '';
  Cfg := ExpandConstant('{commonappdata}\ssh\sshd_config');
  if FileExists(Cfg) and LoadStringFromFile(Cfg, Text) then
    if Pos('# --- BEGIN SD local-only ssh (RELEASE_1.1 439) ---', String(Text)) > 0 then
      Result := #13#10#13#10 + 'Kept: the ssh server SD Core installed still listens on this computer only. ' +
                'To let other computers connect, delete the lines from "# --- BEGIN SD local-only ssh" to ' +
                '"# --- END SD local-only ssh ---" in ' + Cfg + ' and restart the ssh server (Restart-Service sshd).';
end;

procedure RecordDatabaseChoice(const DataPath: String;
                               const Deleted, Failed, ConfDeleted, ConfFailed: Boolean);
var
  LogPath, Outcome, ConfOutcome, ConfPath, Note, Stamp, Body: String;
begin
  if not Deleted then
    Outcome := 'KEPT'
  else if Failed then
    Outcome := 'DELETE requested, but some files could NOT be removed'
  else
    Outcome := 'DELETED';

  if not ConfDeleted then
    ConfOutcome := 'KEPT'
  else if ConfFailed then
    ConfOutcome := 'DELETE requested, but it could NOT be removed'
  else
    ConfOutcome := 'DELETED';

  ConfPath := AddBackslash(DataPath) + 'sd.conf';
  LogPath  := ExpandConstant('{%TEMP|C:\Windows\Temp}\sd-remove-database.log');
  Stamp    := GetDateTimeString('yyyy-mm-dd hh:nn:ss', '-', ':');

  { BOTH LINES ARE WRITTEN ON EVERY PATH, INCLUDING "KEPT".  A log written only
    when something was destroyed cannot tell "kept" from "never asked", which is
    the distinction somebody reads it for - and with two questions there are now
    four combinations, so a line that names only one of them is worse than none. }
  if SaveStringToFile(LogPath,
                      Stamp + '  database ' + Outcome     + '  ' + DataPath + #13#10 +
                      Stamp + '  config '   + ConfOutcome + '  ' + ConfPath + #13#10, False) then
    Note := #13#10#13#10 + 'These answers are recorded in:' + #13#10 + LogPath
  else
    { SAYING SO IS THE POINT.  A recording step that fails silently leaves
      exactly the state this was built to end. }
    Note := #13#10#13#10 + 'These answers could NOT be recorded: ' + LogPath +
            ' was not writable.';

  Body := 'SD Core database: ' + Outcome + #13#10 + DataPath + #13#10#13#10 +
          'Configuration file: ' + ConfOutcome + #13#10 + ConfPath + #13#10#13#10;

  if not (Deleted or ConfDeleted) then
    Body := Body + 'Nothing was removed.'
  else if Deleted and not ConfDeleted then
    Body := Body + 'The database was removed. The configuration file was kept.'
  else if ConfDeleted and not Deleted then
    Body := Body + 'The database was kept. The configuration file was removed.'
  else
    Body := Body + 'The database and the configuration file were removed.';
  Body := Body + SshLocalOnlyKeptNote;   { 03 Dec 26 - RELEASE_1.1 450 }

  if Failed or ConfFailed then
    MsgBox(Body + #13#10#13#10 +
           'Some of what you asked to remove could NOT be removed.' + Note,
           mbError, MB_OK)
  else
    MsgBox(Body + Note, mbInformation, MB_OK);
end;

{ 16 Sep 26 - RELEASE_1.1 38.  "Delete the database but KEEP the configuration"
  is the one combination DelTree cannot express, because sd.conf lives INSIDE
  the tree being deleted.

  IT EMPTIES THE FOLDER RATHER THAN DELETING AND RECREATING IT, deliberately.
  C:\ProgramData\SD carries an ACL granting sdusers modify rights over
  everything beneath it (see secure-reclaim.ps1 and the [Dirs] block); a
  recreated folder would inherit the default instead, leaving the kept sd.conf
  under weaker protection than the one it replaced.  Emptying in place keeps
  the directory object, and therefore its ACL, untouched.

  REPARSE POINTS ARE SKIPPED, AND THAT IS A SAFETY GUARD RATHER THAN TIDINESS.
  PRE_RELEASE_FIXES 41's positive control found a sweep that had resolved
  "All Users" - a junction to C:\ProgramData - and was about to recurse through
  it.  Nothing SD installs under its data tree is a link, so skipping one can
  only decline to follow something that should not be there, and the count
  below reports it rather than passing over it in silence. }
const
  { $400.  Inno predefines FILE_ATTRIBUTE_READONLY, HIDDEN, SYSTEM, DIRECTORY,
    ARCHIVE, NORMAL and TEMPORARY - but NOT REPARSE_POINT, so it is named here.
    Written out rather than left as a bare $400 at the test below, because an
    unexplained magic number in a delete path is the thing a later reader
    "simplifies". }
  SD_FILE_ATTRIBUTE_REPARSE_POINT = $400;

{ 03 Dec 26 - RELEASE_1.1 434 (deviation record row 37, a choice, not OS): KeepName2 is kept as well ('' keeps nothing more).  "Delete
  the database, keep the configuration" keeps sd.conf and, of sd-tls, only the remote-API setting sdsys-api: as Linux, the setting
  follows the configuration (/etc/sdcore/sdsys-api) and the TLS identity the database (/etc/sd-tls). }
function DelTreeExceptOne(const Root, KeepName, KeepName2: String): Boolean;
var
  FR: TFindRec;
  Full: String;
  Ok: Boolean;
begin
  Ok := True;
  if FindFirst(AddBackslash(Root) + '*', FR) then
  begin
    try
      repeat
        if (FR.Name <> '.') and (FR.Name <> '..') and
           (CompareText(FR.Name, KeepName) <> 0) and
           ((KeepName2 = '') or (CompareText(FR.Name, KeepName2) <> 0)) then
        begin
          Full := AddBackslash(Root) + FR.Name;
          if (FR.Attributes and SD_FILE_ATTRIBUTE_REPARSE_POINT) <> 0 then
            Ok := False
          else if (FR.Attributes and FILE_ATTRIBUTE_DIRECTORY) <> 0 then
          begin
            if not DelTree(Full, True, True, True) then
              Ok := False;
          end
          else
            if not DeleteFile(Full) then
              Ok := False;
        end;
      until not FindNext(FR);
    finally
      FindClose(FR);
    end;
  end;
  Result := Ok;
end;

{ ------------------------------------------------------------------------
  THE SECOND QUESTION - the Windows accounts.  PRE_RELEASE_FIXES 39, owner's
  ruling 29 Aug 2026.  The database question removes the SD-side records; this
  one removes the Windows accounts themselves, and until it existed
  uninstalling left every one of them enabled while REMOVING the sshd_config
  ForceCommand that confined them to SD.

  SEPARATE, AND DEFAULTING TO No, exactly like the database question - the
  ruling asked for "a second separate prompt".

  IT NAMES THE ACCOUNT IT IS KEEPING, IN THE QUESTION.  The ruling requires
  the installing user to be excluded "by construction", and the instrument
  rule applies to an uninstaller too: a wrong answer has to be visible while
  it can still be refused, not discovered at the next sign-in.

  16 Sep 26 - LIFTED OUT OF CurUninstallStepChanged INTO ITS OWN PROCEDURE,
  AND THAT MOVE IS RELEASE_1.1 50's FIX.  It ends in three early Exits, and
  while it sat inline those Exits were the caller's, so anything that had to
  happen AFTER the sweep could not be written at all - which is why
  RemoveSdUsersGroup was called before it, inside the delete branch.  That
  ordering destroyed sdusers first, and sdusers membership is the sweep's ONLY
  candidate set (remove-sdaccounts.ps1:22, ":91"), so choosing Delete on the
  database silently guaranteed the accounts question could remove nothing -
  and the script then reported success on a set it had never enumerated.
  Measured 16 Sep 2026 on a real uninstall: "There is no sdusers group here",
  then "SD created no accounts on this machine, so there is nothing to
  remove".  As a procedure, the Exits are its own and the caller can order the
  two properly.
  ------------------------------------------------------------------------ }
procedure OfferAccountRemoval;
var
  Ps, LogPath, KeepUser: String;
  Code, NetCode: Integer;
begin
  if SdAccountsScript = '' then
    Exit;

  KeepUser := ExpandConstant('{username}');
  if KeepUser = '' then
    Exit;

  if not KeepOrDelete('Remove the Windows accounts SD Core created?',
            'The accounts CREATE.ACCOUNT made, with their sdu_ and sdg_ groups and ' +
            'profiles.' + #13#10#13#10 +
            'The account ' + KeepUser + ' is always kept.') then
    Exit;

  { THROUGH cmd SO THE OUTPUT IS KEPT.  The sweep prints what it removed and
    what it kept, and Exec cannot capture that; a window that closes is the
    same as no report at all.  The log is named back to the user below.

    THE SCRIPT REFUSES ON ITS OWN if -Keep names nobody in sdusers, or if the
    sweep would take the last local administrator - so a wrong answer here
    stops there rather than in the middle of the accounts. }
  LogPath := ExpandConstant('{%TEMP|C:\Windows\Temp}\sd-remove-accounts.log');
  Ps := ExpandConstant('{sys}\cmd.exe');
  Exec(Ps, '/c ""' + ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe') +
           '" -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' +
           SdAccountsScript + '" -Remove -Keep "' + KeepUser + '" > "' + LogPath + '" 2>&1"',
       '', SW_HIDE, ewWaitUntilTerminated, Code);

  { 17 Nov 26 - from Linux 1557e270 (S.62 LC3): sdsshnokey goes with the accounts, and only with them.  On a keep its members ARE the
    accounts whose key sign-in is off, and removing it would give every one of them key sign-in back (a deny group that is missing
    matches nobody), which is why RemoveSdGroups does not take it.  Absent is not an error; the exit code is not tested. }
  if Code = 0 then
    Exec(ExpandConstant('{sys}\net.exe'), 'localgroup sdsshnokey /delete', '', SW_HIDE, ewWaitUntilTerminated, NetCode);

  { 21 Nov 26 - RELEASE_1.1 369(b): the six route groups go with the accounts too (see RemoveRouteGroups); on a keep they stay. }
  if Code = 0 then
    RemoveRouteGroups;

  if Code = 0 then
    MsgBox('The Windows accounts SD Core created were removed; ' + KeepUser +
           ' was kept.' + #13#10#13#10 +
           'Details:' + #13#10 + LogPath,
           mbInformation, MB_OK)
  else
    MsgBox('The Windows accounts were NOT removed.' + #13#10#13#10 +
           'Reason:' + #13#10 + LogPath,
           mbInformation, MB_OK);
end;

{ 03 Dec 26 - RELEASE_1.1 455: an undo file in sdsys is closed to Administrators; before the database is deleted, take ownership and
  give Administrators full control, as for ai and runin.  Nothing is done to a path that is not there. }
procedure UndoDelGrant(const P: String);
var
  Code: Integer;
begin
  if not DirExists(P) then
    Exit;
  Exec(ExpandConstant('{sys}\takeown.exe'), '/F "' + P + '" /R /D Y', '', SW_HIDE, ewWaitUntilTerminated, Code);
  Exec(ExpandConstant('{sys}\icacls.exe'), '"' + P + '" /grant *S-1-5-32-544:(OI)(CI)F /T /C', '', SW_HIDE, ewWaitUntilTerminated, Code);
  Log('SD: undo file ' + P + ' taken back for the deletion (icacls exit ' + IntToStr(Code) + ').');
end;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
var
  DataPath: String;
  DbDelete, ConfDelete, DbFailed, ConfFailed, UsersGroupGoes: Boolean;
  Code: Integer;   { 13 Nov 26 - RELEASE_1.1 246: the AI state folder's takeown / icacls }
begin
  if CurUninstallStep = usUninstall then
  begin
    StashAccountSweep;
    RemoveAllowGroups;
    SaveApiAccessNote;
    { 03 Dec 26 - RELEASE_1.1 454: the API rule is no longer removed here; usPostUninstall removes it only when sd.conf does not survive }
    RemoveScheduledJobs;
    SaveRadminNote;   { 21 Nov 26 - RELEASE_1.1 369(a): BEFORE RemoveRemoteAdmin, which takes the state file away }
    RemoveRemoteAdmin;
    SavePathNote;   { 21 Nov 26 - RELEASE_1.1 371: BEFORE RemoveFromPath, which takes the entry away }
    RemoveFromPath;
    Exit;
  end;

  if CurUninstallStep <> usPostUninstall then
    Exit;

  { PRE_RELEASE_FIXES 74 - see RemoveSdGroups.  Here, not further down, because
    everything below this point can Exit early. }
  RemoveSdGroups;

  { sdusers is NOT removed here, and that is now a decision about WHEN rather
    than whether.  CREATE.ACCOUNT adds every SD user to it, and a data tree the
    user chose to keep is ACL'd to it, so deleting the group would orphan the
    permissions on their own database.  That reason holds only while a tree
    survives, so the removal is made below at the two points where none does -
    see RemoveSdUsersGroup, PRE_RELEASE_FIXES 140. }

  { AND THE ssh FIREWALL RULE IS DELIBERATELY NOT PUT BACK, which is worth
    stating because RemoveAllowGroups two procedures up sets the opposite
    precedent - SD reverses what it wrote outside its own tree.

    The asymmetry is deliberate.  Restoring that rule means WIDENING it, and an
    uninstaller must not open a network port on a machine on its way out; a
    server left reachable from itself is the harmless direction to fail in.  SD
    did not create the rule either - the OpenSSH capability did, and the
    capability stays, for the same "it may be in use by something else" reason
    that keeps the server itself installed.

    ssh-firewall.ps1 -Installed -Open is there for somebody who wants it back. }

  DataPath := ExpandConstant('{#DataDir}');
  if not DirExists(DataPath) then
  begin
    { PRE_RELEASE_FIXES 140 - THE PATH THAT NEVER REACHES THE QUESTION.  The
      tree is already gone, deleted by hand or by an uninstall that failed half
      way, so nothing below runs and no button is ever pressed.  There is no
      database left for sdusers to hold permissions on, and leaving it seeds the
      next install's sdssh with accounts that no longer exist in SD.

      16 Sep 26 - RELEASE_1.1 50, THE SECOND INSTANCE, WHICH THE FIRST FIX DID
      NOT REACH.  The entry named this path as the same shape as the one below
      and only the one below was corrected: here the accounts question was
      never offered AT ALL, and sdusers - the sweep's ONLY candidate set - was
      destroyed on the way out, so nothing afterwards could even enumerate
      what SD had made.

      IT IS THE WORSE OF THE TWO, not a lesser variant.  RemoveSdGroups above
      has already taken sdsshonly, so every SD-created account is left enabled
      with the ssh confinement gone - which is verbatim the harm the question
      exists to prevent - and unlike the path below, the reader was never
      given the chance to say otherwise.

      A MISSING TREE SAYS NOTHING ABOUT WHETHER THE WINDOWS ACCOUNTS SURVIVE.
      They are Windows accounts, not tree contents; StashAccountSweep copied
      the sweep out of the PROGRAM folder, not out of the database; and the
      sweep reads the GROUP.  So the question is answerable here exactly as it
      is below.  (The program folder is spelled with a brace constant in the
      code above and deliberately not here - a Pascal comment ends at the
      first closing brace, so naming it inside one would end this comment in
      the middle of a sentence and hand the rest to the compiler.)

      SILENT-GUARDED ON ITS OWN, because the UninstallSilent test below this
      block is unreachable from inside it.  Same rule and same reason: an
      unattended removal must not take accounts, and there is nobody there to
      answer.  BEFORE RemoveSdUsersGroup, for the reason the call below
      carries. }
    if not UninstallSilent then
      OfferAccountRemoval;
    RemoveRouteGroups;   { 21 Nov 26 - RELEASE_1.1 369(b): no tree survives, so nothing keeps them; it declines on a silent uninstall }
    RemoveSdUsersGroup;
    ApiNoteClear;   { 14 Nov 26 - RELEASE_1.1 283: no tree, so no sd.conf to keep the API's state for }
    RemoveApiFirewall;   { 03 Dec 26 - RELEASE_1.1 454: nor the API rule }
    RadminNoteClear;   { 21 Nov 26 - RELEASE_1.1 369(a): nor the accounts remote administration concerned }
    PathNoteClear;   { 21 Nov 26 - RELEASE_1.1 371: a reinstall is a fresh install, the PATH box at its default }
    Exit;
  end;

  { A SILENT UNINSTALL MUST NEVER DELETE THE DATABASE.  An unattended removal
    that takes the user's accounts with it is the worst possible default, and
    there is nobody there to answer the question. }
  if UninstallSilent then
    Exit;

  { Names exactly what it destroys and where.  "Do you want to remove your
    settings?" is how people lose data.  The choices are labelled - see
    KeepOrDelete, which carries why, and which returns "the user chose
    Delete" rather than "yes". }
  { 16 Sep 26 - RELEASE_1.1 38.  TWO QUESTIONS, EACH SELECTABLE ON ITS OWN OR
    TOGETHER, on the owner's refinement of 15 Sep 2026.  This was ONE question
    that took both, and its own text admitted it ("...and your configuration
    file"), so there was no way to keep settings while discarding accounts, or
    the reverse.  BOTH STILL DEFAULT TO KEEP, and both are still below the
    UninstallSilent guard above - that guard is the part that must never
    drift, because an unattended removal taking either is the worst default. }
  DbDelete := KeepOrDelete('Remove the SD Core database?',
            DataPath + #13#10#13#10 +
            'Delete removes every SD Core account, every password and all data ' +
            'stored in them, including the SDSYS account.');

  ConfDelete := KeepOrDelete('Remove the SD Core configuration file?',
            AddBackslash(DataPath) + 'sd.conf' + #13#10 + AddBackslash(DataPath) + 'sd-tls\sdsys-api' + #13#10#13#10 +
            'The SD Core settings file, and the remote API setting.');

  { sd.conf LIVES INSIDE THE TREE, which is why these two answers cannot each
    be a plain delete.  "Both" is one DelTree; "the database but NOT the
    configuration" has to empty the folder around the one file, which is what
    DelTreeExceptOne does and why the folder itself is left standing. }
  DbFailed   := False;
  ConfFailed := False;

  if DbDelete then
  begin
    { 13 Nov 26 - RELEASE_1.1 246: the AI helper's state folder ai in the data tree (its keys folder) grants only SYSTEM and the service
      NT SERVICE\sd-ai, so this elevated uninstaller could not delete it and DelTree failed on it.  When the database is
      deleted, take ownership of that folder and give Administrators full control first; nothing else changes.
      13 Nov 26 - RELEASE_1.1 253: run.in debug's per-run store runin is closed to Administrators the same way, so it gets the
      same treatment (the 17:12 cycle of 13 Nov stopped on the two folders). }
    if DirExists(AddBackslash(DataPath) + 'ai') then
    begin
      Exec(ExpandConstant('{sys}\takeown.exe'), '/F "' + AddBackslash(DataPath) + 'ai" /R /D Y', '', SW_HIDE, ewWaitUntilTerminated, Code);
      Exec(ExpandConstant('{sys}\icacls.exe'), '"' + AddBackslash(DataPath) + 'ai" /grant *S-1-5-32-544:(OI)(CI)F /T /C', '', SW_HIDE,
           ewWaitUntilTerminated, Code);
    end;
    if DirExists(AddBackslash(DataPath) + 'runin') then
    begin
      Exec(ExpandConstant('{sys}\takeown.exe'), '/F "' + AddBackslash(DataPath) + 'runin" /R /D Y', '', SW_HIDE, ewWaitUntilTerminated, Code);
      Exec(ExpandConstant('{sys}\icacls.exe'), '"' + AddBackslash(DataPath) + 'runin" /grant *S-1-5-32-544:(OI)(CI)F /T /C', '', SW_HIDE,
           ewWaitUntilTerminated, Code);
    end;
    { 03 Dec 26 - RELEASE_1.1 455 (the owner: only SDSYS reads them, and SYSTEM as Linux's root): SDSYS's undo files are SDSYS's and
      SYSTEM's alone, owned by SDSYS ($tk_lockundo), so this elevated uninstaller is refused them as it is ai and runin.  Same cure. }
    UndoDelGrant(AddBackslash(DataPath) + 'sdsys\&entries.undo&');
    UndoDelGrant(AddBackslash(DataPath) + 'sdsys\&entries.undo&.dic');
    UndoDelGrant(AddBackslash(DataPath) + 'sdsys\&bulk.undo&');
    UndoDelGrant(AddBackslash(DataPath) + 'sdsys\&bulk.undo&.dic');
    if ConfDelete then
      DbFailed := not DelTree(DataPath, True, True, True)
    else
    begin
      { 03 Dec 26 - RELEASE_1.1 434, as Linux (mail 2026-12-03T1145; deletesdcore.sh 486-502, 675): the TLS identity follows the
        DATABASE and goes with it; the remote-API setting (sd-tls\sdsys-api) follows the CONFIGURATION and stays with sd.conf. }
      DbFailed := not DelTreeExceptOne(DataPath, 'sd.conf', 'sd-tls');
      if not DelTreeExceptOne(AddBackslash(DataPath) + 'sd-tls', 'sdsys-api', '') then
        DbFailed := True;
    end;
    { 19 Nov 26 - RELEASE_1.1 357: with the AI keys gone, the sd-ai service account's profile (their DPAPI master key) goes too; Windows
      never removes a deleted service's profile.  Only here: a kept database keeps it, or a reinstall could not read the kept keys. }
    if (not DbFailed) and (AiHelperScript <> '') then
      Exec(ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe'),
           '-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' + AiHelperScript + '" -RemoveProfile',
           '', SW_HIDE, ewWaitUntilTerminated, Code);
  end
  else if ConfDelete then
  begin
    { FileExists FIRST, because DeleteFile on a file that was never there
      returns False and would be reported as a failure to remove something
      that is already absent - the outcome the reader asked for. }
    if FileExists(AddBackslash(DataPath) + 'sd.conf') then
      ConfFailed := not DeleteFile(AddBackslash(DataPath) + 'sd.conf');
    { 03 Dec 26 - RELEASE_1.1 434, as Linux: the configuration includes the remote-API setting (sd-tls\sdsys-api), which goes;
      the TLS identity follows the database, which is kept, so it stays (a client that checks the key still trusts it). }
    if FileExists(AddBackslash(DataPath) + 'sd-tls\sdsys-api') then
      if not DeleteFile(AddBackslash(DataPath) + 'sd-tls\sdsys-api') then
        ConfFailed := True;
  end;

  { WHEN BOTH WENT, ONE DelTree TOOK THEM, so the configuration's outcome IS
    the database's outcome; reporting them apart would invent a distinction
    the code never made. }
  if DbDelete and ConfDelete then
    ConfFailed := DbFailed;

  { ALWAYS CALLED, ON ALL FOUR COMBINATIONS.  Most of 139 was that a "keep"
    left no dialog and no file, so afterwards it was indistinguishable from
    never having been asked - and with two questions there are now four
    outcomes to tell apart rather than two. }
  RecordDatabaseChoice(DataPath, DbDelete, DbFailed, ConfDelete, ConfFailed);

  { 14 Nov 26 - RELEASE_1.1 283: the API's noted state is for a reinstall that finds sd.conf; with none left it means nothing. }
  { 03 Dec 26 - RELEASE_1.1 454: and with none left the API rule goes too; with sd.conf kept, it stays as it is. }
  if not FileExists(AddBackslash(DataPath) + 'sd.conf') then
  begin
    ApiNoteClear;
    RemoveApiFirewall;
  end;

  UsersGroupGoes := DbDelete;

  { RELEASE_1.1 50 - THE ACCOUNTS QUESTION RUNS WHILE sdusers STILL EXISTS, AND
    THAT ORDERING IS THE WHOLE FIX.  OfferAccountRemoval drives a sweep whose
    only candidate set is sdusers membership, so it must come BEFORE
    RemoveSdUsersGroup below.  It used to come after, and the result was an
    accounts question that could never remove anything and said so as though it
    had looked. }
  OfferAccountRemoval;

  { PRE_RELEASE_FIXES 140, MOVED OUT OF THE DELETE BRANCH TO HERE -
    RELEASE_1.1 50.  The reason for removing it is unchanged: the reader chose
    Delete, so no database survives for sdusers to hold permissions on, and
    leaving the group seeds the next install's sdssh with accounts that no
    longer exist in SD.  That still holds when the configuration file was kept,
    because what survives then is sd.conf and nothing sdusers grants rights to.

    ON THE PARTIAL-FAILURE PATH TOO, DELIBERATELY.  DbFailed means some of the
    tree resisted, and RecordDatabaseChoice tells the reader to treat the
    database as gone - so keeping the group would preserve a seed list for a
    database they have been told is not coming back, which is the worse of the
    two errors.  The group is recreated by the next install either way.

    ***AND IT IS LAST RATHER THAN EARLIER, WHICH IS THE PART THAT WAS WRONG.***
    Removing it first emptied the sweep's candidate set and turned the accounts
    question into a no-op that reported success. }
  if UsersGroupGoes then
  begin
    { 21 Nov 26 - RELEASE_1.1 369(b): the database is gone, so the route groups' members are of no account to a reinstall. }
    RemoveRouteGroups;
    RemoveSdUsersGroup;
    RadminNoteClear;   { 21 Nov 26 - RELEASE_1.1 369(a): and so are the accounts remote administration concerned }
    PathNoteClear;   { 21 Nov 26 - RELEASE_1.1 371: a reinstall is a fresh install, the PATH box at its default }
  end;
end;

function NotOnPath(Dir: String): Boolean;
var
  Path: String;
begin
  Dir := ExpandConstant(Dir);
  if not RegQueryStringValue(HKLM, 'SYSTEM\CurrentControlSet\Control\Session Manager\Environment', 'Path', Path) then
  begin
    Result := True;
    Exit;
  end;
  { Semicolons either side so that a directory whose name is a prefix of
    another entry is not mistaken for it. }
  Result := Pos(';' + Lowercase(Dir) + ';', ';' + Lowercase(Path) + ';') = 0;
end;

[Registry]
; The system PATH, so "sd" works from any directory - one of the three things
; the install layout has to deliver (PROJECT_STATUS.md 5.8).  It also means the
; MSYS2 DLLs beside sd.exe are the ones found, which is the answer to Git for
; Windows shipping a rival msys-2.0.dll: Windows searches the executable's own
; directory first, and nothing on PATH can displace it.
;
; 31 Aug 26 - "and not TrueUpgrade", PRE_RELEASE_FIXES 88.  The tasks page is
; not shown on an upgrade, so the box behind this entry carries whatever
; UsePreviousTasks restored rather than anything the reader chose.  NotOnPath
; already makes it a no-op on the ordinary upgrade - the entry is there - but
; that is a coincidence of state, not a decision, and the ruling is that an
; upgrade changes none of these.  append.sd.path on is the way back.
;
; 30 Nov 26 - S.316, THE OWNER: "on all three follow linux core".  NO TASK: Linux Core puts sd on the path always
; (/usr/local/bin), with no question, so this entry is written on every install that is not a true upgrade.  The one
; exception is the administrator's own earlier choice: an uninstall that kept the database noted SD's folder was OFF the
; PATH (RELEASE_1.1 371, PathNoteSaysOff), and a Keep must restore the system exactly, so then it is not added.
Root: HKLM; Subkey: "SYSTEM\CurrentControlSet\Control\Session Manager\Environment"; \
    ValueType: expandsz; ValueName: "Path"; ValueData: "{olddata};{app}\usr\bin"; \
    Check: NotOnPath('{app}\usr\bin') and (not TrueUpgrade) and (not PathNoteSaysOff)

; 18 Nov 26 - four-version audit round 2 (P-0288), as Linux copies each audit
; record to the system journal ("sd-audit"): the event log source sd-audit, to
; which every session copies each audit record (k_error.c audit_message(),
; win32audit.c win32_audit_event()).  The message file is the .NET Framework's
; EventLogMessages.dll, whose every id is "%1" - what New-EventLog registers,
; and what install-aihelper.ps1's sd-ai source already uses.  Written on an
; upgrade as well: it opens nothing and closes nothing an administrator chose.
; A machine where the key cannot be written still audits: the copy is best effort.
Root: HKLM; Subkey: "SYSTEM\CurrentControlSet\Services\EventLog\Application\sd-audit"; \
    ValueType: expandsz; ValueName: "EventMessageFile"; \
    ValueData: "%SystemRoot%\Microsoft.NET\Framework64\v4.0.30319\EventLogMessages.dll"; \
    Flags: uninsdeletekey
Root: HKLM; Subkey: "SYSTEM\CurrentControlSet\Services\EventLog\Application\sd-audit"; \
    ValueType: dword; ValueName: "TypesSupported"; ValueData: "7"
