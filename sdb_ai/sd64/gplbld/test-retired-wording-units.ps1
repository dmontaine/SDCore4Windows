# test-retired-wording-units.ps1 - guard against a reworded phrase being fixed
# in one copy and left standing in another.  PRE_RELEASE_FIXES 121 was exactly
# that: 116 reworded remove-ssh.ps1's paragraph and left message 10148 still
# saying "SD will refuse to install here again" - the wording 116 had just
# retired.  The miss was found on a screen, which cost a cycle and a ~19-minute
# ssh reinstall (122); this finds it off disk in a second, with no install.
#
# 1 Sep 26 Windows port.  Written for the CLASS, not the one instance: a
# user-visible phrase that has been deliberately retired must not reappear
# anywhere in the shipped text - the message files, the installer script, and
# the gplbld scripts' own output.  When you rework wording, register the old
# phrase and its replacement in $RETIRED IN THE SAME COMMIT, and this fails the
# next time the old phrasing creeps back into any copy.
#
# INSTRUMENT RULES (CLAUDE.md), because a scan that finds nothing looks
# identical to a scan that ran against nothing:
#   - it ECHOES the corpus it built (file counts, resolved root) and the phrases;
#   - it REFUSES the null case out loud - too few files, or a replacement string
#     that is itself missing, is a FAIL, not a quiet pass;
#   - it carries a MACHINERY CANARY - a token known present must be found and a
#     nonsense token must not - so "0 violations" cannot come from a dead scan.
#
# Comments are stripped before scanning (# for .ps1; a leading ; and // for
# .iss), because this tree's habit is to QUOTE the retired wording in a comment
# beside the fix - remove-ssh.ps1:123 does exactly that - and an un-stripped
# scan would cry wolf on the documentation of the very fix it guards.  The cost
# is a rare false NEGATIVE (a retired phrase hidden after a # inside a string),
# which is the safe direction for a lint to err.  test-*/verify-* scripts are
# NOT in the corpus: they are dev tooling, and this file itself holds every
# retired phrase as a literal.
#
# Matching is case-INSENSITIVE on purpose - it is the more expansive choice, and
# comment-stripping is what makes it safe.  Message files are matched whole (one
# message is one unit), so a message hit is reported by file name; a script hit
# carries its line number.
#
# Unelevated, no SD, no install, no network, no run token.  It writes nothing.
# NOT a verifier: it makes no claim about the installed tree, so it is not named
# verify-* and belongs in neither post-cycle runner.

[CmdletBinding()]
param()

$ErrorActionPreference = 'Continue'

# Forward slashes so no path carries a backslash, per CLAUDE.md's inline rule.
$gplbld = ($PSScriptRoot -replace '\\', '/')
$sd64   = (Split-Path -Parent $PSScriptRoot) -replace '\\', '/'
$msgDir = "$sd64/sdsys/messages"
$bpDir  = "$sd64/sdsys/gpl.bp"

Write-Host "test-retired-wording-units: gplbld   $gplbld"
Write-Host "test-retired-wording-units: messages $msgDir"
Write-Host "test-retired-wording-units: gpl.bp   $bpDir"

# --------------------------------------------------------------------------
# THE REGISTER.  One row per retirement.  Retired = must not appear anywhere;
# Replacement = must appear somewhere (the positive control that proves the fix
# is real and the scan reaches it).  Ref names the PRE_RELEASE_FIXES entry.
$RETIRED = @(
    # 10114 AND THE WORD TIER.  RELEASE_1.1 3 retired the first wording
    # ("nothing has changed", which asserted an outcome two of its paths did
    # not measure) for "its tier in the register is unchanged".  RELEASE_1.1
    # 64 then removed the tiers entirely (18 Sep 26), so the message can no
    # longer name one; both earlier forms are now retired, one step at a
    # time, and the live text is "Unable to change the state of %1; its state
    # in the register is unchanged".
    @{ Ref = 'R1.1-64'
       Retired     = 'the tier of %1; its tier in the register is unchanged'
       Replacement = 'the state of %1; its state in the register is unchanged' }
    # RELEASE_1.1 11 - "powershell -File" WITHOUT A POLICY SWITCH, IN A COMMAND
    # SD PRINTS FOR SOMEBODY TO RUN.  The default execution policy on a Windows
    # client SKU is Restricted, so every one of those refused with "running
    # scripts is disabled on this system" - a message naming neither SD nor the
    # thing the user was trying to fix.  ***WITNESSED BY THE OWNER ON HIS OWN
    # MACHINE, 11 Sep 2026***, on cycle.ps1 in an elevated prompt.
    #
    # It is the sibling of PRE_RELEASE 173, which asked whether the scripts SD
    # RUNS are refused and fixed those.  Nobody asked it of the scripts SD TELLS
    # A USER TO RUN, and the answer was the same.
    #
    # ***REGISTERED BECAUSE IT HAD 175 COPIES*** across sd.iss, a message and 82
    # gplbld scripts, which is precisely the shape this lint exists for: a fix
    # that lands in one copy and misses another.
    #
    # ***THE TRAILING SPACE IS LOAD-BEARING.***  Every real invocation in this
    # tree spells it "powershell.exe" and already carries the switch, so the
    # pattern below cannot match one - and "powershell -File," in prose (a
    # comma, no space) is left alone deliberately.  Comments are stripped before
    # this runs, so a header line is invisible to it either way.
    @{ Ref = 'R11'
       Retired     = 'powershell -File '
       Replacement = 'powershell -ExecutionPolicy Bypass -File ' }
    # 130 - the account this described could never exist: LOGIN demands a
    # credential on every login and ends the session without one, so there was
    # no way to REACH a passwordless account that "works only at this computer".
    # Registered because the claim had SEVEN copies across messages, sd.iss and
    # hard-coded crt lines, which is how one gets missed.
    @{ Ref = '130'
       Retired     = 'set no password for now'
       Replacement = 'A password is required' }
    # 19 Sep 26 - 130b AND 130e RE-AIMED, RELEASE_1.1 69, AND THIS IS THE
    # "registration moves in the same commit as the message" case the 58 note
    # below describes.  Their replacement was "cannot be used at all", which 69
    # has just retired in its turn - leave it and both rows go red on their own
    # replacement-present line.  The RETIRED halves still earn their place:
    # "works only at this computer" is still false, because the account is
    # reachable at the keyboard AND cannot be reached from anywhere else.
    @{ Ref = '130b'
       Retired     = 'works only at this computer'
       Replacement = 'cannot be reached from another computer' }
    # 130c/130d - TWO COPIES THE FIRST SWEEP MISSED, found on a screen rather
    # than by grep.  They said the same false thing in different words, so
    # searching for "no password" and "works only at this computer" walked
    # straight past them.  THE LESSON IS ABOUT THE LINT ITSELF: it proves the
    # PHRASES registered here are gone, never that the CLAIM is - a copy worded
    # differently escapes it, and only reading the screen caught these.
    # 18 Sep 26 - 130c RE-AIMED, RELEASE_1.1 64.  Its replacement string,
    # "PASSWORD IS REQUIRED even here", had ONE copy: item 1 of the installer's
    # closing box, in each of the two arms that worded that step by whether ssh
    # or the API was reachable.  Slice 6 deleted both arms, because the step they
    # numbered - give the account this install just made a password - no longer
    # happens: there is one account, SDSYS, and it authenticates with its WINDOWS
    # password.  The replacement therefore left with the paragraph, and this row
    # went RED on its own "replacement present" line, which is the pair's second
    # half doing exactly what it is for.
    #
    # RE-AIMED AND NOT DELETED, because the RETIRED half still earns its place:
    # "you do not need one here" is still false, and item 1's wording could come
    # back in a new paragraph.  A row with no retired half catches nothing.
    # "A password is required" is the sentence 130's fix put in the shipped text
    # and it is still on the screen in both remaining places (finish-install.ps1
    # :307, messages/10089).  It is ALREADY 130's replacement, and sharing one is
    # this file's own practice: the ten R1.1-64b..j rows share a single sentence.
    @{ Ref = '130c'
       Retired     = 'NOT NEED ONE HERE'
       Replacement = 'A password is required' }
    # 20 Sep 26 - THE INSTALLER'S SCREENS WERE CUT TO WHAT A PERSON NEEDS (owner:
    # "too verbose"), which deleted the paragraphs that carried several of these
    # rows' REPLACEMENT wording.  EACH ROW BELOW MARKED "20 Sep 26" WAS RE-AIMED AT
    # WORDING STILL ON A SCREEN, and none was dropped: the RETIRED half is what
    # keeps a false sentence from coming back, and it does not care how long the
    # replacement is.  130d's silent-install refusal is now "a silent install has
    # nobody to ask".
    # 20 Sep 26, LATER - THE OWNER'S TERSE RULE ("dialogs give the options, not why")
    # cut the silent-install refusal to "SD Core cannot be installed silently. Run the
    # installer normally.", so 130d's replacement is now its first sentence.
    @{ Ref = '130d'
       Retired     = 'not need one at this machine'
       Replacement = 'cannot be installed silently' }
    # 130e - the TENTH copy, in the /SILENT refusal, which nobody had looked at
    # because that dialog only fires on a silent install.  Found on the third
    # sweep, after two "that is all of them" claims.  THE PATTERN IS THE POINT:
    # each earlier sweep searched for the WORDING of the copies already found;
    # only searching for the CLAIM - "don't need", "need not", "without a
    # password" - turned up the outlier.
    @{ Ref = '130e'
       Retired     = 'used only at this computer from a session run as administrator'
       Replacement = 'cannot be reached from another computer' }
    # RELEASE_1.1 69 - AND 130's OWN REPLACEMENT IS NOW THE RETIRED PHRASE.
    # "cannot be used at all" was true while LOGIN demanded a credential on
    # EVERY login; 64 narrowed that gate to an ELEVATED session and 66 creates
    # the installing user's account with no $cred on purpose, so an unelevated
    # console login to a passwordless account works - which the OWNER measured
    # on his own machine, unelevated, on 19 Sep 2026.  A shipped message
    # contradicting what the reader has just done is the class §0 treats most
    # harshly.
    #
    # ***FOUR COPIES, AND THE FOURTH IS WHY gpl.bp JOINED THE CORPUS.***
    # messages/10089, messages/10101, sd.iss's /SILENT refusal, and a
    # hard-coded crt block in set_acc_password that this lint could not see.
    # Two rows rather than one because the two copies of the claim are worded
    # differently - the messages say "at all: not here at the keyboard", the
    # installer says "AT ALL - not at this computer" - which is 130c/130d's
    # lesson arriving again: register the CLAIM in each spelling it has.
    @{ Ref = 'R1.1-69'
       Retired     = 'not here at the keyboard'
       Replacement = 'It still works here at the keyboard' }
    @{ Ref = 'R1.1-69b'
       Retired     = 'used AT ALL - not at this'
       Replacement = 'cannot be reached from another computer' }
    # The claim that SD asks on EVERY login is the same defect one sentence
    # later, and it had its own two spellings.  BOTH RETIRED HALVES ARE
    # FRAGMENTS THAT FITTED ON ONE SOURCE LINE OF THE OLD TEXT, which is this
    # corpus's rule and is easy to get wrong: the obvious phrase
    # "asks again the first time you open the account," straddled two crt
    # statements in the old set_acc_password, so registering it would have
    # guarded nothing while looking like a guard.
    # RELEASE_1.1 74 - 10158 OFFERED THE READER A TIER, AND 64 ABOLISHED TIERS.
    # Reported by the Linux port, 19 Sep 2026, who had the same stale line and
    # proposed the replacement text; checked here before it was believed.  The
    # KEYWORD DIFFERS BETWEEN THE PORTS and the difference is real rather than
    # a typo: ours is MODIFY.ACCOUNT <account> UNSUSPENDED (modifya:355), so
    # their "unsuspend" would name a word this tree refuses.  Told them.
    @{ Ref = 'R1.1-74'
       Retired     = 'can be given a tier again later'
       Replacement = 'lets it back in' }
    @{ Ref = 'R1.1-69c'
       Retired     = 'for one every time you open the account'
       Replacement = 'from an ELEVATED prompt' }
    @{ Ref = 'R1.1-69d'
       Retired     = 'SD asks again the first time you open'
       Replacement = 'from an ELEVATED prompt' }
    # 70 - the verb is update.accountS, and the closing box no longer tells the
    # reader to visit every account by hand.  One run in SDSYS, answering Y,
    # updates all of them - measured 2 Sep 2026 on guest Test 10, where one
    # update in SDSYS refreshed don, sdsys AND a PROGRAMMER that does not even
    # own the verb.
    #
    # ***THE BARE OLD NAME CANNOT BE REGISTERED AND THAT IS NOT AN OVERSIGHT.***
    # Matching is substring, so "update.account" is inside "update.accounts" -
    # registering it would make this lint fail against its own replacement, for
    # ever.  The retired INSTRUCTION is the distinguishing phrase, and it is the
    # part that was actually wrong.
    @{ Ref = '70'
       Retired     = 'Sign in and run this once in each account'
       Replacement = 'Every account has this release' }
    # 70b - AND THE REPLACEMENT ITSELF IS NOW RETIRED, ONE STEP LATER.  The
    # first fix made the instruction correct; the second made the instruction
    # unnecessary, because the installer now runs the walk itself
    # (upgrade-voc.ps1, "UPDATE.ACCOUNTS ALL").  A box that still tells the
    # reader to do it by hand is not merely redundant - it says the accounts
    # were NOT refreshed, which contradicts what the same box says four
    # paragraphs up.
    #
    # ***THE RETIRED STRING IS THE FALSE PREMISE, NOT THE INSTRUCTION.***  This
    # row was first written as "run this once and answer Y" and THIS LINT
    # REFUSED IT, naming the six lines: RefreshAccountVocs' three failure
    # branches each tell the reader to do exactly that, and on those paths it
    # is correct - the step did not run, so somebody must. A phrase still
    # needed somewhere is not retired. What IS retired is the claim underneath
    # it, which the upgrade has made false.  Registering update.accounts itself
    # would have been the same mistake one step worse: it is a live verb named
    # on every one of those paths.
    @{ Ref = '70b'
       Retired     = 'does not rebuild the one each account is using'
       Replacement = 'Every account has this release' }
    # 70c - the premise the instruction rested on, retired with it.  It is the
    # sentence a reader would re-type from memory when editing this text, and
    # it is now FALSE: new commands DO appear in an existing account on their
    # own, because the upgrade puts them there.
    @{ Ref = '70c'
       Retired     = 'NEW COMMANDS DO NOT APPEAR IN AN EXISTING ACCOUNT'
       Replacement = 'Every account has this release' }
    # 20 Sep 26 - ROWS 70, 70b AND 70c RE-AIMED TOGETHER.  Their three replacements
    # were the three sentences of the closing box's vocabulary paragraph, which the
    # owner's "as terse as possible" rule cut to one line: "Every account has this
    # release's commands."  The retired halves are untouched - "Sign in and run this
    # once in each account", "does not rebuild the one each account is using" and
    # "NEW COMMANDS DO NOT APPEAR IN AN EXISTING ACCOUNT" are still the false claims
    # that must not return.  (The old paragraph also said each account kept to its
    # "own tier", which RELEASE_1.1 64 made untrue.)
    # 139 - the uninstaller's two destructive questions no longer answer to
    # Yes/No: their choices are labelled Keep and Delete (sd.iss KeepOrDelete).
    # REGISTERED BECAUSE THE OLD SENTENCE IS STILL CORRECT-SOUNDING PROSE - it
    # reads fine, names a real button, and would be re-typed by anybody editing
    # this text from memory.  Both call sites carried it, which is the shape
    # that gets one of two copies fixed.
    #
    # The instruction to the reader is the whole of the guard: a dialog whose
    # buttons say Keep and Delete, above a sentence that says "choose No",
    # is worse than either wording alone.
    # 20 Sep 26 - 139 and 139b RE-AIMED: the dialogs no longer carry a "choose ..."
    # sentence, they say which button is the normal one ("Keep is the normal
    # choice" / "Keep is the safe choice").  The retired wording is unchanged: a
    # dialog whose buttons say Keep and Delete must never tell the reader to
    # choose No.
    # 20 Sep 26, LATER - "Keep is the normal/safe choice" was itself cut (the rule is
    # options, not advice on which to choose), so these two rows now point at the
    # questions themselves.  Their retired halves are what matter: a dialog whose
    # buttons say Keep and Delete must never tell the reader to choose No.
    @{ Ref = '139'
       Retired     = 'Choose No to keep them'
       Replacement = 'Remove the SD Core database' }
    @{ Ref = '139b'
       Retired     = 'the account you expect, choose No'
       Replacement = 'Remove the Windows accounts SD Core created' }
    # 129 - "the ssh-only model" is 124's retired premise in compressed form.
    # 124 registered the long phrase; this said the same thing in four words and
    # sat in the very page 124 had corrected, which is how it survived.
    # 20 Sep 26 - 129 and 129b RE-AIMED (see 130d), TWICE.  The "point of confining
    # ssh" and "THE COST, SAID PLAINLY" paragraphs went with the installer's cut and
    # then the "Before you install" page; the OpenSSH-already-installed POPUP, which
    # was the last place that said "ssh is limited to SD Core users" and "scp and
    # sftp stop working for everyone on this computer", was removed the same evening
    # at the owner's instruction (the group heading now says only "The ssh server is
    # already installed").
    #
    # 129's replacement is the closing dialog's own account of what happened to an
    # existing server.  ***129b'S REPLACEMENT IS NOT AN EQUIVALENT AND SAYS SO: THE
    # COST SENTENCE ITSELF IS ON NO SCREEN ANY MORE.***  What remains is the one line
    # that mentions scp and sftp at all, for an install with NO ssh server.  The
    # RETIRED half is unchanged and still guards against the old heading returning;
    # if the owner ever wants the cost disclosed again, this row is where its
    # replacement goes back.
    # 20 Sep 26, LATER STILL - THE TERSE RULE REMOVED EVERY SCP/SFTP MENTION FROM THE
    # INSTALLER'S SCREENS, including the "scp and sftp are unchanged" line 129b had
    # been re-aimed at.  129b's replacement is now the ssh report's first line and
    # the cost is documented ONLY in SDCore4WindowsDocs ("Warnings and things to
    # know"); the retired half still stops the old heading returning.
    @{ Ref = '129'
       Retired     = 'ssh-only model'
       Replacement = 'ssh is now limited to members of' }
    @{ Ref = '129b'
       Retired     = 'THE COST, SAID PLAINLY: scp and sftp'
       Replacement = 'No ssh server was installed' }
    @{ Ref = '117'
       Retired     = 'ssh is now limited to members of "sdusers"'
       Replacement = 'ssh is now limited to members of "sdssh"' }
    @{ Ref = '121'
       Retired     = 'refuse to install here again'
       Replacement = 'running the SD INSTALLER on this machine' }
    @{ Ref = '124'
       Retired     = 'sign in over ssh and nothing else'
       Replacement = 'sign in over ssh, or over the' }
    # 141 - "Until then it ..." introduced the ONE symptom the box knew about,
    # the sdusers token, on a machine where the reader is at least as likely to
    # meet the other one, PATH.  Registered on the connective rather than on
    # "cannot open its files", which is still true and still shipped: the two
    # copies worded the tail differently ("reports that" and "will report
    # that"), so the connective is the only fragment both carried, and it is
    # absent from both replacements.  That is the point of registering it -
    # sd.iss carries this claim TWICE, on the options page and in the closing
    # box, which is 121's shape exactly.
    # 10 Nov 26 - NoBasic: the claim was the installer's; tool.catalog (from SD Core for Linux) says "but
    # until then it cannot be run" about a program left uncompiled, which is a different and true sentence,
    # and its wording is the template's (Linux mail 2026-11-10T0900).
    @{ Ref = '141'
       Retired     = 'Until then it'
       Replacement = 'is not recognized'
       NoBasic     = $true }
    # RELEASE_1.1 58 - AN ADMINISTRATOR HAS NO REMOTE DOOR AT ALL.  Owner's
    # ruling, 18 Sep 2026.  Both phrases described the posture 58 replaced and
    # both were TRUE when written, which is exactly the class this lint exists
    # for: the claim is now false and the old words read as authoritative.
    #
    # 10175 said "ssh and the API, but only from this machine" - registered on
    # the qualifier rather than on "ssh and the API", which is still correct
    # elsewhere (10076/10077/10078 describe the OTHER tiers, whose routes did
    # not change).  Registering the bare phrase would have gone red on four
    # messages that are right.
    # ***RE-AIMED THE SAME DAY, AND THE MECHANISM IS WORTH SEEING.***  58's own
    # replacement string became the retired one twelve hours later, when the
    # owner narrowed the ruling (RELEASE_1.1 62: no ssh, but the API from this
    # machine).  The 58 pair was "but only from this machine" -> "refused for an
    # administrator, from every machine"; 10175 is DELETED by 64, so registering
    # 58's replacement as retired is what stops the intermediate wording
    # surviving in a second copy.  ***THIS IS THE ONE CASE WHERE A REGISTRATION
    # MUST MOVE IN THE SAME COMMIT AS THE MESSAGE***: leave it and the lint goes
    # red on its own replacement-present row, which is exactly what it did.
    # ***AND THE FIRST ATTEMPT AT THIS PAIR WAS ITSELF THE TRAP***: I registered
    # "refused for an administrator, from every machine" as retired, which is a
    # SUBSTRING of its own replacement, so the lint would have found the retired
    # phrase alive inside the new text and failed forever.  A retired string has
    # to be a fragment the new wording does NOT contain.
    # RELEASE_1.1 64 - THE ADMINISTRATOR-ROUTE WORDING LEAVES WITH 58 AND 62.
    # 10083 and 10175 are deleted, the three sd.iss wizard strings are
    # rewritten, and the one truth that replaces all of it is the per-account
    # model, said once in the wizard: "Every account decides its own ssh and
    # API access".  Each removed phrasing registers against it.
    # 20 Sep 26 - THAT SENTENCE WAS CUT WITH THE REST OF THE WIZARD'S EXPLANATION
    # (owner: "too verbose"), so the nine rows below shared the wizard's first
    # sentence about the routes instead.  THAT PAGE WAS THEN DELETED ITSELF (20 Sep
    # 26, owner's instruction), and the ssh task's label was then cut to "Install the
    # OpenSSH server", so they now share the remote-ssh task's label: "Let other
    # computers on your network connect to this one over ssh".  It is neutral, which
    # is all a REPLACEMENT has to be - its job is to show the corrected wording is
    # what is on screen; the RETIRED halves are what stop the administrator-route
    # claims coming back.
    # 03 Dec 26 - RELEASE_1.1 440 (owner: remote access is for remote workers and travelling administrators; 437 opens every type
    # of network): "on your network" said the opposite of what the boxes do, so it is retired and the rows below follow the new label.
    @{ Ref = 'R1.1-440'
       Retired     = 'computers on your network'
       Replacement = 'Let other computers connect to this one over ssh' }
    @{ Ref = 'R1.1-64b'
       Retired     = 'ssh and the API are refused'
       Replacement = 'Let other computers connect to this one over ssh' }
    @{ Ref = 'R1.1-64c'
       Retired     = 'always has both ssh and the API'
       Replacement = 'Let other computers connect to this one over ssh' }
    @{ Ref = 'R1.1-64d'
       Retired     = 'cannot be granted to one'
       Replacement = 'Let other computers connect to this one over ssh' }
    @{ Ref = 'R1.1-64e'
       Retired     = 'SD Core users and administrators'
       Replacement = 'Let other computers connect to this one over ssh' }
    @{ Ref = 'R1.1-64f'
       Retired     = 'have no remote access at all'
       Replacement = 'Let other computers connect to this one over ssh' }
    @{ Ref = 'R1.1-64g'
       Retired     = 'ssh is refused for an administrator'
       Replacement = 'Let other computers connect to this one over ssh' }
    @{ Ref = 'R1.1-64h'
       Retired     = 'no ssh, and the API only from this machine'
       Replacement = 'Let other computers connect to this one over ssh' }
    @{ Ref = 'R1.1-64i'
       Retired     = 'Administrators cannot sign in over ssh at all'
       Replacement = 'Let other computers connect to this one over ssh' }
    @{ Ref = 'R1.1-64j'
       Retired     = 'can use the API only from this computer'
       Replacement = 'Let other computers connect to this one over ssh' }
    # 20 Sep 26 - TWO SENTENCES THE INSTALLER'S CUT FOUND FALSE, not merely long.
    # (1) The existing-SDSYS closing line said the account "was left alone -
    # including its password, which is the one you set before".  Since the owner's
    # 18 Sep ruling the finishing window asks on an existing SDSYS too, and an
    # empty line KEEPS the password, so the sentence promised something the
    # window was about to offer to change.  (2) The upgrade memo said an account
    # "is never given a command its tier does not allow", and RELEASE_1.1 64
    # abolished the tiers.  Both are gone from the screen; these keep them gone.
    # 20 Sep 26, LATER - RE-AIMED, NOT RE-RETIRED.  The finish-page rebuild
    # (PROJECT_STATUS.md "START HERE") stopped AccountMsg's code-2 branch
    # printing "The SDSYS account already existed" at all - AccountsReport's
    # "Two accounts exist" / "One account exists" line covers both the
    # already-there and just-made cases now, so the old replacement text is
    # unreachable even though its literal still sits in sd.iss's source
    # (dead, not deleted - see the comment at AccountMsg's code 2).  A scan
    # of source text cannot tell reachable from dead, so leaving the old
    # anchor here would have kept passing while proving nothing.  Retired
    # unchanged: "which is the one you set before" is still gone.
    # 15 Nov 26 - RELEASE_1.1 320: the "Two accounts exist" count was false on an upgrade and when SDSYS ran setup; the line
    # names the administrator account instead, so the replacement anchor moves with it, and the count is retired too.
    @{ Ref = '20Sep-a'
       Retired     = 'which is the one you set before'
       Replacement = 'The SD Core administrator account is SDSYS' }
    @{ Ref = '15Nov-320'
       Retired     = 'Two accounts exist'
       Replacement = 'The SD Core administrator account is SDSYS' }
    @{ Ref = '20Sep-b'
       Retired     = 'command its tier does not allow'
       Replacement = 'Your database, accounts and settings are kept' }
)

# --------------------------------------------------------------------------
# THE CORPUS, read once into memory.
#   messages/*   : pure user text, each file scanned whole (Line = 0).
#   sd.iss, *.ps1: scanned with line-comments stripped (test-*/verify-* excluded).
#   gpl.bp/*     : hard-coded crt/display text, comment-stripped, scanned whole.
#
# 19 Sep 26 - gpl.bp JOINED THE CORPUS, RELEASE_1.1 69, AND IT IS THE THIRD TIME
# A COPY WAS FOUND BY READING RATHER THAN BY THIS LINT.  130's own note says the
# claim had "SEVEN copies across messages, sd.iss and hard-coded crt lines" -
# so the crt lines were always in scope for the SWEEPS and never in scope for
# the GUARD, and 69's fourth copy duly sat in set_acc_password:241-245 while
# this file reported every registered phrase absent.
#
# SCANNED WHOLE, PER FILE, AND THAT IS A COST WORTH NAMING.  222 files and
# ~78,000 lines: one corpus entry per line would make Find-Any walk 78,000
# strings for each of ~60 phrases, and this test has to stay in the free tier.
# Whole-file entries keep it at 222.  What that loses is the line number (a
# gpl.bp hit is reported by file, like a message) and any phrase that STRADDLES
# two source lines - a paragraph built from consecutive crt statements is on
# consecutive lines and Get-StrippedText joins with a newline, deliberately, so
# a phrase cannot be invented across a break the reader sees as two lines.
# ***REGISTER PHRASES THAT FIT ON ONE crt LINE.***  69's do.
if (-not (Test-Path -LiteralPath $msgDir)) {
    Write-Host "messages directory not found: $msgDir"
    exit 2
}
if (-not (Test-Path -LiteralPath $bpDir)) {
    Write-Host "gpl.bp directory not found: $bpDir"
    exit 2
}

$corpus = New-Object System.Collections.ArrayList   # each: @{ File; Line; Text }

$msgFiles = @(Get-ChildItem -LiteralPath $msgDir -File)
foreach ($f in $msgFiles) {
    $raw = Get-Content -LiteralPath $f.FullName -Raw
    if ($null -eq $raw) { $raw = '' }
    [void]$corpus.Add(@{ File = $f.Name; Line = 0; Text = $raw })
}

$scriptFiles = @()
$issPath = "$gplbld/sd.iss"
if (Test-Path -LiteralPath $issPath) { $scriptFiles += @{ Path = $issPath; Name = 'sd.iss'; Strip = 'iss' } }
foreach ($f in (Get-ChildItem -LiteralPath $gplbld -File -Filter '*.ps1')) {
    if ($f.Name -like 'test-*' -or $f.Name -like 'verify-*') { continue }
    # 20 Sep 26 - "hashblock", NOT "hash".  RELEASE_1.1 81.  "hash" truncates a
    # line at its first "#" and knows nothing of PowerShell's <# #> block, so
    # 655 lines of comment-based-help prose across 19 of these files were
    # reaching this corpus as live script text.  Nothing was firing on it, which
    # is the only reason it went unnoticed - but this lint's whole subject is
    # wording that a comment QUOTES beside the fix, so the day a registered
    # phrase landed in a .SYNOPSIS it would have cried wolf on the documentation
    # of the very fix it guards.  That is PRE_RELEASE 131 verbatim, from the one
    # comment syntax the stripper it produced did not cover.
    $scriptFiles += @{ Path = $f.FullName; Name = $f.Name; Strip = 'hashblock' }
}

# 02 Sep 26 - THE STRIPPERS MOVED TO strip-comments.ps1, PRE_RELEASE_FIXES 143.
# They were written here for 131 and then assert-current.ps1 turned out to need
# the identical thing for the identical reason - a comment quoting the very
# spelling its paragraph warns about.  ONE COPY, TWO CALLERS, the suite-only.ps1
# precedent.  The reading below is unchanged; only where the functions live is.
. (Join-Path $PSScriptRoot 'strip-comments.ps1')

$bpFiles = @(Get-ChildItem -LiteralPath $bpDir -File)
foreach ($f in $bpFiles) {
    [void]$corpus.Add(@{ File = ('gpl.bp/' + $f.Name); Line = 0
                         Text = (Get-StrippedText -Path $f.FullName -Kind 'basic') })
}

$scriptLineCount = 0
$flatCount       = 0
foreach ($sf in $scriptFiles) {
    $issLines = New-Object System.Collections.ArrayList
    foreach ($e in @(Get-StrippedLines -Path $sf.Path -Kind $sf.Strip)) {
        $n = $e.Line
        $t = $e.Text
        if ($sf.Strip -eq 'iss') { [void]$issLines.Add(@{ Line = $n; Text = $t }) }
        if ($t.Trim().Length -gt 0) {
            [void]$corpus.Add(@{ File = $sf.Name; Line = $n; Text = $t })
            $scriptLineCount++
        }
    }

    # 02 Sep 26 - PRE_RELEASE 131 (b), AND THIS IS THE HALF THAT MATTERS.
    # sd.iss builds its dialogue as
    #     'the options page offers to install ' +
    #     'one. It is downloaded from Windows Update ...'
    # so a phrase straddling the break IS ON SCREEN and is on NO SINGLE LINE.
    # A line-by-line scan reports it absent - and "retired phrase absent" then
    # becomes a lie about wording that is shipping, with nothing in the output
    # to tell that apart from a genuine absence.
    #
    # Adjacent concatenated literals are joined into one extra corpus entry,
    # keyed to the run's FIRST line so the per-line report still locates a hit.
    # A run of one line adds nothing the per-line pass has not already got, so
    # it is skipped and the corpus does not double.  A #13#10 between fragments
    # becomes a newline rather than nothing, so a phrase cannot be invented
    # across a paragraph break that the reader sees as two.
    if ($sf.Strip -eq 'iss') {
        $runText = ''; $runStart = 0; $runLines = 0
        foreach ($e in $issLines) {
            if ($runLines -eq 0) { $runStart = $e.Line }
            foreach ($m in [regex]::Matches($e.Text, "'((?:[^']|'')*)'")) {
                $runText += $m.Groups[1].Value.Replace("''", "'")
            }
            if ($e.Text -match '#13') { $runText += "`n" }
            $runLines++
            if ($e.Text.TrimEnd() -notmatch '\+\s*$') {
                if ($runLines -ge 2 -and $runText.Trim().Length -gt 0) {
                    [void]$corpus.Add(@{ File = $sf.Name; Line = $runStart; Text = $runText })
                    $flatCount++
                }
                $runText = ''; $runLines = 0
            }
        }
    }
}

Write-Host ("test-retired-wording-units: corpus = {0} message file(s) + {1} script file(s) + {2} gpl.bp file(s), {3} non-blank script line(s) after comment-strip" -f `
    $msgFiles.Count, $scriptFiles.Count, $bpFiles.Count, $scriptLineCount)
Write-Host ("test-retired-wording-units: {0} retired phrase(s) registered" -f $RETIRED.Count)
Write-Host ''

# Every location, case-insensitive, where $phrase occurs in the corpus.  A
# message is reported by file; a script line carries its number.
# 10 Nov 26 - $noBasic leaves the gpl.bp half out, for a row whose claim lived only in installer
# and script text (141): a program that happens to use the same words is not that claim.
function Find-Any([string]$phrase, [bool]$noBasic = $false) {
    $hits = New-Object System.Collections.ArrayList
    foreach ($c in $corpus) {
        if ($noBasic -and $c.File.StartsWith('gpl.bp/')) { continue }
        if ($c.Text.IndexOf($phrase, [System.StringComparison]::OrdinalIgnoreCase) -ge 0) {
            if ($c.Line -gt 0) { [void]$hits.Add(("{0}:{1}" -f $c.File, $c.Line)) }
            else               { [void]$hits.Add($c.File) }
        }
    }
    return @($hits.ToArray())
}

$pass = 0; $fail = 0
function Check($name, $ok, $detail) {
    if ($ok) { $script:pass++; Write-Host ("  [PASS] {0}" -f $name) }
    else     { $script:fail++; Write-Host ("  [FAIL] {0}{1}" -f $name, $(if ($detail) { " -- $detail" } else { '' })) }
}

# --------------------------------------------------------------------------
Write-Host '=== 0. the null case is refused: the corpus is real ==='
Check ("at least 100 message files were read (got $($msgFiles.Count))") ($msgFiles.Count -ge 100) $null
Check ("at least one script file was read (got $($scriptFiles.Count))") ($scriptFiles.Count -ge 1) $null
Check ("at least 100 gpl.bp files were read (got $($bpFiles.Count))") ($bpFiles.Count -ge 100) `
      'the BASIC half of the corpus is empty or nearly so, and every gpl.bp row below would pass vacuously'
Check ("script lines survived the comment-strip (got $scriptLineCount)") ($scriptLineCount -ge 1) $null
# A flattening that silently flattened NOTHING looks identical to one that
# worked - PRE_RELEASE 131 says so in as many words - so it is asserted, not
# assumed.
Check ("the .iss concatenation flattening produced entries (got $flatCount)") ($flatCount -ge 1) `
      'nothing was flattened, so a phrase split across a + break would still read as absent'

Write-Host ''
Write-Host '=== 1. THE MACHINERY CANARY: the scan finds what is there and only what is there ==='
$present = Find-Any 'the'
$absent  = Find-Any 'zqxjkvbwp_absent_canary_9137'
Check ("a token known present ('the') is found ($($present.Count) hit(s))") ($present.Count -gt 0) $null
Check ("a nonsense token is NOT found ($($absent.Count) hit(s))") ($absent.Count -eq 0) ($absent -join ', ')

# 02 Sep 26 - PRE_RELEASE 131's THREE CONTROLS, one per way this can go wrong.
# The first two FAILED before the fix and pass after; the third guards the fix
# itself, because over-stripping would be worse than the bug it repairs.
# 20 Sep 26 - THE STRADDLING PHRASE MOVED THREE TIMES.  It was "offers to install
# one", from an ssh paragraph the installer's cut removed; then the summary page's
# subtitle, deleted with the page; then the OpenSSH-present popup, deleted the same
# evening.  It is now the silent-install refusal: "... a silent install has nobody '
# + 'to ask.".  Pick a new one the same way whenever the text under it is edited: it
# has to be on screen and on NO single source line.
# 20 Sep 26, LATER - IT MOVED A FIFTH TIME, to the sshd_config result ("... and port
# forwarding is off. ' + 'Any existing sshd_config was kept ..."), because the
# consolidation of the closing popups shortened the ssh report line it had moved to.
$straddle = Find-Any 'port forwarding is off. Any existing sshd_config'
Check ("a phrase STRADDLING a '+' break is found ($($straddle.Count) hit(s))") ($straddle.Count -gt 0) `
      'sd.iss renders this across the sshd_config result''s two lines and no single line carries it - the flattening is not working'
$inBrace = Find-Any 'Lower case for the reason given at code 0'
Check ("text inside a Pascal { } comment is stripped ($($inBrace.Count) hit(s))") ($inBrace.Count -eq 0) `
      ("a retirement documented beside its fix would raise a false positive: " + ($inBrace -join ', '))
$inParenC = Find-Any 'THE OTHER BRANCH, AND THE TWO ARE EXHAUSTIVE'
Check ("text inside a Pascal (* *) comment is stripped ($($inParenC.Count) hit(s))") ($inParenC.Count -eq 0) `
      ("sd.iss uses (* *) for nearly every function header: " + ($inParenC -join ', '))
$const = Find-Any '{app}'
Check ("an Inno constant is NOT mistaken for a comment ($($const.Count) hit(s))") ($const.Count -gt 0) `
      'the brace strip is eating shipped text, which is a worse fault than the one it fixes'

# 19 Sep 26 - RELEASE_1.1 69.  THE BASIC HALF GETS THE SAME THREE CONTROLS, in
# the same both-directions shape: shipped text must survive the strip, and both
# comment forms must not.  The ";*" row is the one that matters most, because
# this tree echoes a message's own text after the call that displays it, and an
# unstripped echo would make every such message look like it has two copies.
$bpShipped = Find-Any 'Cannot open voc_template directory'
Check ("a gpl.bp crt literal SURVIVES the strip ($($bpShipped.Count) hit(s))") ($bpShipped.Count -gt 0) `
      'bbproc:~ has this as shipped crt text - the basic strip is eating code, so every gpl.bp row below is blind'
$bpStar = Find-Any 'START-HISTORY'
Check ("a whole-line * comment is stripped ($($bpStar.Count) hit(s))") ($bpStar.Count -eq 0) `
      ("208 gpl.bp files open with a START-HISTORY block and none of it is shipped text: " + ($bpStar -join ', '))
$bpTrail = Find-Any 'Interactive session startup'
Check ("a trailing ;* comment is stripped ($($bpTrail.Count) hit(s))") ($bpTrail.Count -eq 0) `
      ("login:228 carries this after ';*' - an echoed sysmsg text would read as a second copy: " + ($bpTrail -join ', '))

# 10 Nov 26 - THE NoBasic SCOPE IS A FILTER, NOT A BLINDFOLD: the same phrase is found in gpl.bp
# without it, and with it the script half is still read (the canary 'the' is found there).
$bpOnly  = Find-Any 'Until then it'
$scrThe  = Find-Any 'the' $true
Check ("CONTROL: without NoBasic the scan reaches gpl.bp ('Until then it' in tool_catalog: $($bpOnly.Count) hit(s))") (@($bpOnly | Where-Object { $_ -like 'gpl.bp/*' }).Count -gt 0) `
      'tool_catalog no longer carries the words, so this control proves nothing - pick another gpl.bp phrase'
Check ("CONTROL: with NoBasic the scripts are still read and no gpl.bp file is ($($scrThe.Count) hit(s))") `
      (($scrThe.Count -gt 0) -and (@($scrThe | Where-Object { $_ -like 'gpl.bp/*' }).Count -eq 0)) ($scrThe -join ', ')

Write-Host ''
Write-Host '=== 2. every retired phrase is GONE, and its replacement is present ==='
foreach ($e in $RETIRED) {
    $bad  = Find-Any $e.Retired ([bool]$e.NoBasic)
    $good = Find-Any $e.Replacement
    Check ("[$($e.Ref)] retired phrase absent: `"$($e.Retired)`"") ($bad.Count -eq 0) ("still in " + ($bad -join ', '))
    Check ("[$($e.Ref)] replacement present : `"$($e.Replacement)`"") ($good.Count -gt 0) 'the replacement wording is missing everywhere - is the fix in?'
}

Write-Host ''
if ($fail -gt 0) {
    Write-Host ("test-retired-wording-units: FAILED - {0} passed, {1} failed" -f $pass, $fail)
    exit 1
}
Write-Host ("test-retired-wording-units: PASSED - {0} of {0} checks passed." -f $pass)
exit 0
