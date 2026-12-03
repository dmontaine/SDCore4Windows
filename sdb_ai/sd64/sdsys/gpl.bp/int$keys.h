      * INT$KEYS.H
      * Keys for internal use only
      * Copyright (c) 2007 Ladybridge Systems, All Rights Reserved
      *
      * This program is free software; you can redistribute it and/or modify
      * it under the terms of the GNU General Public License as published by
      * the Free Software Foundation; either version 3, or (at your option)
      * any later version.
      *
      * This program is distributed in the hope that it will be useful,
      * but WITHOUT ANY WARRANTY; without even the implied warranty of
      * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
      * GNU General Public License for more details.
      *
      * You should have received a copy of the GNU General Public License
      * along with this program; if not, write to the Free Software Foundation,
      * Inc., 59 Temple Place - Suite 330, Boston, MA 02111-1307, USA.
  	  * 
  	  * 
	  * START-HISTORY:
	  * 03 Dec 26 Windows port - RELEASE_1.1 431: K$API.LISTEN (89), Windows only.
	  * 02 Dec 26 Windows port - RELEASE_1.1 424 (spec draft 3, P1): K$PHANTOM.ACCOUNT (87), Windows only.
	  * 21 Nov 26 Windows port - RELEASE_1.1 379 (Linux sd-elevate cred-own): K$CRED.OWN (86), Windows only.
	  * 18 Nov 26 Windows port - RELEASE_1.1 339 (Linux S.267): K$SDSYS.LOCAL (175).
	  * 18 Nov 26 Windows port - four-version audit round 2 (P-5475): K$WINSIZE stands before the S.63 gates and K$LOCK.TRACE after the AI keys, in Linux's order.
	  * 17 Nov 26 Windows port - four-version audit round 1 (P-1965): K$OS.ADMINISTRATOR (63) is retired, as gplsrc/keys.h; nothing asked it.
	  * 13 Nov 26 Windows port - K$RUNIN.CHILD (84) and K$RUNIN.DEBUG (85), run.in WITH debug (RELEASE_1.1 253(b)).
	  * 13 Nov 26 Windows port - from Linux 7f7a4fd4 (RELEASE_1.1 182): K$LOCK.TRACE (115), LOCK.TRACER.
	  * 13 Nov 26 Windows port - RELEASE_1.1 246: the four AI keys answer as Linux's do now (op_ai.c); their "nohelper" notes are gone.
	  * 8 Nov 26 Windows port - from Linux 904fadd3 (S.87 batch 14): K$FORM.QUEUE (111) is gone with SP.ASSIGN; the number stays reserved.
	  * 8 Nov 26 Windows port - from Linux afc22bb6 (S.87 batch 13): $define for OS$OPEN, as # no longer starts a directive.
	  * 25 Oct 26 Windows port - from Linux fc4030a (S.66): K$SHARED.READ (128), K$SHARED.WRITE (129), K$SHARED.REF (130), K$SHARED.ONCE (131).
	  * 19 Jan 04  0.6.1 SD launch. Earlier history details suppressed.
	  * 29 Sep 26 Windows port - from Linux 9d6f407 - K$SET.LANGUAGE (38) retired: SD is English only.
	  * 17 Oct 26 Windows port - from Linux 9d6f407 - S.65 slice 1: K$NET (127), the per-account NET gate.
	  * 10 Nov 26 Windows port - from Linux 1d587a48: DEFAULT.DEPTH 43 (was 42), with gplsrc/tio.h DEFAULT_DEPTH (owner: "Change to 43").
	  * 18 Oct 26 Windows port - from Linux fa1cd4c - DEFAULT.WIDTH 140 and DEFAULT.DEPTH 42 (were 120 and 36); gplsrc/tio.h has the same two.
	  * 18 Oct 26 Windows port - from Linux fa1cd4c - S.66: K$SHARED.READ (128), K$SHARED.WRITE (129), K$SHARED.REF (130), K$SHARED.ONCE (131).
	  * END-HISTORY
      *
      *  START-DESCRIPTION:
      *
      *  END-DESCRIPTION
      *
      *  START-CODE

      $define MAX.CALL.NAME.LEN     63
      $define MAX.TRIGGER.NAME.LEN  32
      $define MAX.USERNAME.LEN      32
      $define MAX.PATHNAME.LEN     255
      $define MAX.ACCOUNT.NAME.LEN  32

      * Screen parameters, also defined in csrc tio.h
      $define MIN.WIDTH           20
      $define DEFAULT.WIDTH      140
      $define MAX.WIDTH        32767
      $define MIN.DEPTH           10
      $define DEFAULT.DEPTH       43
      $define MAX.DEPTH        32767


      $define DH.VERSION             2  ;* Current file version

      * FLAGS argument to $INPUT
      $define IN$FIELD.MODE      0x00000001  ;* INPUT.FIELD
      $define IN$UPCASE          0x00000002  ;* Force input to uppercase
      $define IN$DISPLAY         0x00000010  ;* Display existing field value
      $define IN$NOCRLF          0x00000020  ;* Suppress CR/LF (underscore used)
      $define IN$NOLF            0x00000040  ;* Suppress LF after CR (colon used)
      $define IN$NOT.DATA        0x00000080  ;* Do not use DATA queue
      $define IN$MASK            0x00000100  ;* INPUT @ with format mask
      $define IN$ERR.DISPLAYED   0x00000200  ;* Error is currently displayed (see op_tio.c)
      $define IN$PASSWORD        0x00000400  ;* Do password style masking of input
      $define IN$TIMEOUT         0x00000800  ;* Timeout present on e-stack
      $define IN$THENELSE        0x00001000  ;* THEN/ELSE clause(s) present
      $define IN$OVERLAY         0x00002000  ;* Start in overlay mode
      $define IN$EDIT            0x00004000  ;* Start in edit mode, don't clear on data
      $define IN$APPEND          0x00008000  ;* Append (used with IN$EDIT)
      $define IN$PANNING         0x00010000  ;* Panning input field
      $define IN$NO.ECHO.DATA    0x00020000  ;* Supress echo on input from DATA statements.
      $define IN$NO.ECHO         0x00080000  ;* NO.ECHO: no echo of typed characters (14 Oct 26, openQM 168)
      $define IN$IF              0x00100000  ;* INPUTIF: only if input is waiting (14 Oct 26, openQM 584)
      $define IN$FILL            0x00400000  ;* a fill string was given (K$INPUT.FILL.SET): fill the field with it (openQM 389)
      $define IN$RAW             0x00200000 ;* INPUT ... RAW: exactly `length` characters, no interpretation of newline or erase (openQM 548)

      * KERNEL() function action keys
      $define K$INTERNAL         0       ;* Set/clear internal mode
      $define K$SECURE           1       ;* Secure system (login required)?
      $define K$LPTRHIGH         2       ;* @LPTRHIGH
      $define K$LPTRWIDE         3       ;* @LPTRWIDE
      $define K$PAGINATE         4       ;* Pagination active?
      $define K$FLAGS            5       ;* Check/return header flags
      $define K$DATE.FORMAT      6       ;* European date format?
      $define K$CRTHIGH          7       ;* @CRTHIGH
      $define K$CRTWIDE          8       ;* @CRTWIDE
      $define K$SET.DATE         9       ;* Set current date
      $define K$IS.PHANTOM      10       ;* Phantom process?
      $define K$TERM.TYPE       11       ;* Terminal type name
      $define K$USERNAME        12       ;* User name
      $define K$DATE.CONV       13       ;* Set default date conversion
      $define K$PPID            14       ;* Get parent process id
      $define K$USERS           15       ;* User id/ip_addr list
      $define K$USERS.UID     1       ;* User id (value position in field)
      $define K$USERS.PID     2       ;* Process id
      $define K$USERS.IP      3       ;* IP address
      $define K$USERS.FLAGS   4       ;* Process flags
      $define K$USERS.PUID    5       ;* Parent process id for phantom
      $define K$USERS.UNAME   6       ;* User login name
      $define K$USERS.DEV     7       ;* TTY name
      $define K$USERS.LOGIN   8       ;* Login time
      $define K$USERS.ACCOUNT 9       ;* Account the session is in (14 Oct 26, sheet 24 and 29; empty until it enters one)
      $define K$CONFIG.DATA     16       ;* Configuration data
      $define K$LICENCE         17       ;* Validate licence data
      $define K$INIPATH         18       ;* Get ini file pathname
      $define K$MONITOR         19       ;* Report/Set/Clear pc monitor mode
      $define K$FORCED.ACCOUNT  20       ;* Force entry to named account unless set in $LOGINS
      $define K$SDNET           21       ;* Get/set SDNet status flag
      $define K$CPROC.LEVEL     22       ;* Get/set command processor level
      $define K$HELP            23       ;* Invoke help system
      $define K$SUPPRESS.COMO   24       ;* Suppress como file output
      $define K$IS.SDVBSRVR     25       ;* SDVbSrvr process?
      $define K$ADMINISTRATOR   26       ;* Get/set administrator rights
      $define K$FILESTATS       27       ;* Global file statistics
      $define K$TTY             28       ;* Get terminal device name
      $define K$GET.OPTIONS     29       ;* Get option flags
      $define K$SET.OPTIONS     30       ;* Set option flags
      $define K$PRIVATE.CATALOGUE 31     ;* Set private catalogue directory
      $define K$SYS.ID          32       ;* Get system id
      $define K$CLEANUP         33       ;* Remove defunct users
      $define K$OBJKEY          34       ;* Object action key
      $define K$COMMAND.OPTIONS 35       ;* SD command line option flag bit positions
      $define CMD.APPLY.LICENCE  0x0001  ;* -L Apply new licnce
      $define CMD.QUERY.ACCOUNT  0x0002  ;* -A Query account on entry
      $define CMD.INSTALL        0x0004  ;* -I Completing install
      $define CMD.QUIET          0x0008  ;* -QUIET - Suppress copyright/licence
      $define CMD.PERSONAL       0x0010  ;* -IP Completing personal install
      $define CMD.STDOUT         0x0020  ;* -STDOUT
      $define CMD.FLASH          0x0040  ;* -F option
      $define K$CASE.SENSITIVE  36       ;* REMOVE.TOKEN() case sensitive in TKN.NAME
      $define K$PACKAGE.DATA    37       ;* Get package licence data
      ;* 38 retired (was K$SET.LANGUAGE) - SD is English only; do not reuse
      $define K$HSM             39       ;* Hot spot monitor
      $define K$COLLATION       40       ;* Set collation map
      $define K$GET.SDNET.CONNECTIONS  41 ;* Get details of open SDNet connections
      $define K$JNL             42       ;* Journalling functions
      $define K$INVALIDATE.OBJECT  43    ;* Invalidate object cache
      $define K$MESSAGE         44       ;* Enable/disable message reception
      $define K$SET.EXIT.CAUSE  45       ;* Set k_exit_cause value
      $define K$COLLATION.NAME  46       ;* Set collation name
      $define K$AK.COLLATION    47       ;* Select/deselect AK collation map
      $define K$EXIT.STATUS     48       ;* Set/retrieve exit status
      $define K$CASE.MAP        49       ;* Set upper/lower case pairing
      $define K$AUTOLOGOUT      50       ;* Set/retrieve autologout period (-1 reads it; -2 reads the inactivity clock, in ms)
      $define K$MAP.DIR.IDS     51       ;* Enable/disable dir file id mapping
      $define K$IN.GROUP        52       ;* Is user in named group?
      $define K$BREAK.HANDLER   53       ;* Define break handler
      $define K$SETUID          54       ;* NIX authorisation
      $define K$SETGID          55       ;* NIX authorisation
      $define K$RUNEXE          56       ;* Run executable
      $define K$AUDIT           57       ;* Append a record to the audit trail
      $define K$WINPATH         58       ;* POSIX pathname as a Windows one
      $define K$WINPID          59       ;* This session pid as Windows counts it
      $define K$SET.USERNAME    60       ;* Set the session user name ($internal)
      $define K$ASSUME.USER     61       ;* Become the authenticated user ($internal)
      $define K$IMPERSONATING   62      ;* <1> identity Windows says, <2> token held?
* 29 Aug 26 Windows port - PRE_RELEASE_FIXES 56.  IS THE SIGNED-IN PERSON AN
*   ADMINISTRATOR - not "is this session elevated", which is K$ADMINISTRATOR
*   (26) and is a different question with a near-identical name.  26 is the
*   SESSION flag, set on entering SDSYS and cleared on the way out; this one
*   is the PERSON, asked of Windows each time, and a LOGTO does not move it.
*   Nothing in SD can set or forge it.  keys.h carries the same note.
* 17 Nov 26 Windows port - RETIRED, four-version audit round 1 (P-1965): nothing asked it (the last caller went with RELEASE_1.1 64), and
*   Linux has no such key.  63 stays reserved and unused; gplsrc/keys.h says the same.
* 05 Sep 26 Windows port - PRE_RELEASE_FIXES 167.  HOW DID THIS SESSION ARRIVE?
*   The third of the trio and the one about the ROUTE: 26 is what this session
*   may DO, 63 is WHO signed in, and this is HOW they got here.  True at the
*   console and through a remote desktop installed as a SERVICE; false over
*   ssh, over the API, and for an unattended scheduled task.
*
*   ***INDEPENDENT OF ELEVATION ON PURPOSE.***  An administrator at an
*   UNELEVATED console must still be admitted - they log in to their own
*   account and reach SDSYS with LOGTO, which is where UAC is asked.  Measured
*   5 Sep 2026: it answers the same either side of a UAC prompt, because
*   elevation reuses the logon session and its SIDs.
      $define K$INTERACTIVE      64      ;* Does this session have a desktop?
* 15 Sep 26 Windows port - RELEASE_1.1 45, the owner's "elevation is the only
*   door to SDSYS" model.  DID THIS PROCESS START ELEVATED?  The fourth question:
*   26 is what the session may DO, 63 is WHO, 64 is the ROUTE, and this is the
*   PROCESS's own elevation.  IMMUTABLE for the process life, so a LOGTO does not
*   move it - which is why LOGTO SDSYS gates on this and not on the seed (26).
      $define K$OS.ELEVATED      65      ;* Did this process start elevated?
* 17 Sep 26 Windows port - RELEASE_1.1 55.  HAND THIS CONNECTION OVER TO A
*   SESSION THAT IS THE USER.  Replaces K$ASSUME.USER for the API and is the
*   whole of 55's fix: 61 adopts the user in place with seteuid, so the real
*   token stays LocalSystem's underneath; this spawns a NEW process as the user
*   over the relay's handover pipe - the Linux port's setuid session.
*   $internal only, and it FAILS CLOSED: 0 means no session was started and the
*   caller must refuse the login.  61 stays, for ssh and the other callers.
      $define K$HANDOFF          66      ;* Spawn the session AS the user ($internal)
* 17 Sep 26 Windows port - RELEASE_1.1 55, the other side of 66.  AM I A
*   PRE-AUTHENTICATED SESSION, AND WHO AM I?  The session 66 spawns runs
*   sd -N -H: the front already ran SCRAM, so this one must not run it again and
*   must set its own name from its OWN process token, not from the wire.
*   <1> 1 if pre-authenticated, 0 if not.  <2> the bare Windows user name.
*   <1>=1 with <2> empty is a session that cannot name itself - REFUSE it, do
*   not carry on unnamed.  Read-only, so not $internal-only.
* 16 Nov 26 Windows port - RELEASE_1.1 331 (Linux S.256): <3> 1 if a pre-authenticated session's own token is elevated, else 0 (and 0
*   when the check could not complete).  APISRVR makes an SDSYS session the remote door admitted the administrator only while it is 1.
      $define K$API.PREAUTH      67      ;* <1> pre-authenticated? <2> user name <3> its token elevated?
* 17 Sep 26 Windows port - RELEASE_1.1 55.  IS A NAMED USER IN A NAMED LOCAL
*   GROUP?  A live SAM query with NO CHILD PROCESS, which is what a
*   pre-authenticated session needs: one spawned AS the user by 66 cannot start
*   PowerShell at all (measured b190 - the child dies in DLL init, 0xC0000142,
*   because a non-interactive S4U token cannot attach to winsta0\default).
*   !is_grp_member uses this instead of os.execute.
*   ARGUMENT "user" : @fm : "group".  THREE ANSWERS: 1 member, 0 not a member,
*   -1 COULD NOT TELL - and a caller that reads -1 as 0 restores the defect
*   this replaced, where a failed lookup read as "not granted".
      $define K$GROUP.MEMBER     68      ;* 1 member, 0 not, -1 could not tell
* 18 Oct 26 Windows port - from Linux 0b6a207 (14 Oct 26): sheet items 24, 29 and 38 (LISTU).  K$SET.ACCOUNT: the account the session is in, for the user
*   table; settable only from $internal (LOGIN, CPROC's logto, APISRVR), the name as it stands is returned.
*   K$USER.PEAK: the most user table cells in use at once since SD started.  Linux's numbers, kept exactly
*   (its block is 90-99; 90-96 are left empty here).  Must match gplsrc/keys.h.
      $define K$SET.ACCOUNT     97       ;* Set the session's account name (user table)
      $define K$USER.PEAK       98       ;* Peak number of users since SD started
      $define K$INPUT.FILL.SET  99       ;* The fill string for the next INPUT / INPUT @ (14 Oct 26, openQM 389)
      $define K$INPUT.FILL.GET  100      ;* ...and its pick-up by _INPUT / _INPUTAT, which forgets it
      $define K$INPUT.NULL.SET  101      ;* INPUTNULL: set the character, old one returned (14 Oct 26, openQM 408)
      $define K$INPUT.NULL.GET  102      ;* INPUTNULL: the character now
      $define K$INPUT.TRAP.TEST 103      ;* _INPUTAT: is this typed character trapped by the caller's INPUTTRAP?
      $define K$INPUT.TRAP.HIT  104      ;* the stub of INPUTTRAP: which label, and forget it
      $define K$MAXMIN.POS.SET  105      ;* _MAXIMUM and _MINIMUM leave the position they found, for SYSTEM(1088) (15 Oct 26, Q-18)
      $define K$PID.ALIVE       106      ;* 1 if the process with this id exists, 0 if not (15 Oct 26, Q-8, !login_inhibit)
      * 107 was K$KEEP.SELECT (KEEP.SELECT, removed 27 Oct 26, S.87 batch 16): the number stays reserved.
      $define K$CMDLOG          108      ;* COMMAND.LOGGING: 1 on, 0 off, -1 ask; the log's pathname when it is on, else null (15 Oct 26, Q-8)
      $define K$CMDLOG.WRITE    109      ;* "origin<FM>command": one line in the command log if it is on (15 Oct 26, Q-8)
      $define K$GROUP.PHANTOM   110      ;* Mark the phantom with this user number as grouped with this process: 1 if marked (15 Oct 26, Q-8, PHANTOM GROUP)
      * 17 Nov 26 Windows port - four-version audit round 1 (P-3355 to P-3359): the keys 112 to 144 stand in Linux's order.
      $define K$NON.DURABLE.TXN 113      ;* 1: the next COMMIT is non-durable, a nested transaction goes to its parent (15 Oct 26, sheet 442; carried 25 Oct 26 with QMClient)
      $define K$USER.STATS      112     ;* File activity counts of a user (0: all): uid, 11 counts, when counting began, login name (15 Oct 26, Q-8)
      $define K$PHANTOM.USER    114      ;* The next phantom() is to be this user number (one PHANTOMS keeps, not in use); 0 cancels (16 Oct 26, PHANTOM USER)
      $define K$PHANTOM.NONCE   144      ;* 'S':secret stages the secret the next phantom() gives the new process (its environment); 'G' answers the one this process was started with (26 Oct 26, W.11 F10)
      $define K$CLASS.MAIN      120      ;* 1: the next call may run a class module through its MAIN subroutine (CPROC, before it calls a catalogued command) (16 Oct 26, Fixes item 484)
      $define K$IS.SDAPISRVR     25      ;* Is this process an API server?  (kernel.h K_IS_SDAPISRVR; named here 16 Oct 26)
      $define K$RESET.ALL       119      ;* LOGTO ... RESET ALL: with a command, keep it and return to the bottom command processor, which takes it back with a null argument; 1 accepted, 0 refused (an API session) (16 Oct 26, Fixes item 30)
      $define K$SD.ACCOUNTS     118      ;* may reach files under the directory of an account its user could LOGTO, except its VOC (set from $internal; -1 asks) (16 Oct 26, carried 23 Oct 26)
      $define K$VOC.EDIT        121      ;* may save changes to a VOC (set from $internal at sign-on only; -1 asks) (17 Oct 26, S.64; carried 23 Oct 26)
      $define K$BP.EDIT         122      ;* may save changes to a program file, source or object, and BASIC / CATALOG (same rules) (17 Oct 26, S.64)
      $define K$DICT.EDIT       123      ;* may save changes to a dictionary (same rules) (17 Oct 26, S.64)
      $define K$EDIT.OK         124      ;* the pathname of an open file: 1 if THIS SESSION may save a change to it (17 Oct 26, S.64; ask before writing a file the user named)
      $define K$EDIT.KIND       125      ;* the same argument: 0 none of the three, 1 a VOC, 2 a dictionary, 3 a program file (for the message) (17 Oct 26, S.64)
      $define K$EDIT.OS.OK      126      ;* an OS pathname about to be written, created, deleted or copied into: 1 if no part of it below the account names a guarded file the session may not change (17 Oct 26, S.64)
      $define K$NET             127     ;* may open a file on another SD server (SDNet): account-scoped like K$SD.ACCOUNTS (set from $internal; -1 asks); does nothing until the remote-file slices (17 Oct 26, S.65 slice 1)
      $define K$SHARED.READ     128     ;* may open the files of the shared account by name: account-scoped like K$SD.ACCOUNTS (set from $internal; -1 asks) (18 Oct 26, S.66)
      $define K$SHARED.WRITE    129     ;* may write records in the files of the shared account (same rules) (18 Oct 26, S.66)
      $define K$SHARED.REF      130     ;* argument pathname:@fm:fno:@fm:catname: 1 if that F-pointer target is acceptable as a shared file, else 0; reads only (18 Oct 26, S.66)
      $define K$SHARED.ONCE     131     ;* a file name: 1 the first time this process is asked about it, 0 afterwards (the audit of a shared open) (18 Oct 26, S.66)
      $define K$PROFILER        116     ;* n > 0 start the application event profiler (the events in n), 0 stop, -1 ask, -2 the table (16 Oct 26)
      $define K$PROFILER.USER   117      ;* user * 4096 + 2048 + n start it in another process, user * 4096 alone stop it and have it write F<user> to $ipc; administrator only
      * 10 Nov 26 Windows port - from Linux (S.69 step 2): the in-SD AI helper's four keys, so the AI routines carry unchanged.  13 Nov 26 (RELEASE_1.1 246):
      *   the kernel serves them as Linux's does (op_ai.c, the pipe \\.\pipe\sd-ai).  Must match gplsrc/keys.h.
      $define K$SHOW.SAFE       151     ;* any text: the same text with every byte of the kernel's one rule (0-31, 127, 128-159, 248-255) as '?', the same length; for printing another session's text (10 Nov 26, Linux d35f5e31, S.88)
      $define K$AI.START        160     ;* system:@fm:maxtokens:@fm:prompt, answered 'OK' or 'ERR':@fm:why
      $define K$AI.POLL         161     ;* 'W' waiting, 'D':@fm:the helper's reply (JSON), or 'E':@fm:why
      $define K$AI.CANCEL       162     ;* give the request up ('OK')
      $define K$AI.STATUS       163     ;* the helper's status line, 'D':@fm:json, or 'E':@fm:why
      $define K$LOCK.TRACE      115      ;* 1 start lock tracing (administrator: makes the locktrace file), 0 stop, -1 ask; the state, -1 if refused (16 Oct 26; carried 13 Nov 26, RELEASE_1.1 182)
* 10 Nov 26 Windows port - from Linux 5162a5d1 (S.102 stage 3), carry area 14.  kernel(K$JOB.MARK, 0) answers the name of the scheduled administrator
*   job this process is (Task Scheduler's batch logon of the local account SDSYS, elevated, and an administrator-only definition in sd-jobs naming
*   this very command), or ''.  Must match gplsrc/keys.h.
      $define K$JOB.MARK       172      ;* The scheduled job this session is, or ''
* 15 Nov 26 Windows port - from Linux d15ace15 (S.242 stage 3, RELEASE_1.1 299).  kernel(K$XFER, op {: @fm : ...}): the file transfer slot (open,
*   close, state) and the transfer server's side (find, serve, refuse).  The arguments and answers are at k_xfer() in gplsrc/sd_sftp.c.  Must match
*   gplsrc/keys.h.
      $define K$XFER           173      ;* File transfer over the ssh login: the slot and the server (S.242)
* 15 Nov 26 Windows port - RELEASE_1.1 310 (Windows only; Linux reserves 174, mail T1625).  kernel(K$OS.SDSYS.USER, -1): 1 when this process
*   signed in as SDSYS at a desktop (the local SDSYS by SID, interactive, elevated).  CPROC's LOGTO SDSYS asks it.  Must match gplsrc/keys.h.
      $define K$OS.SDSYS.USER  174      ;* Did this process sign in as SDSYS at a desktop?
* 18 Nov 26 Windows port - RELEASE_1.1 339 (Linux S.267, the same number).  kernel(K$SDSYS.LOCAL, 0): the Windows user behind a listed
*   user's ssh login from this computer that the SD service started as SDSYS, or ''; 1: the reason word of the last ''; 'api' : @fm : user:
*   1 when the API's loopback peer is that user and on the local API list; 'peer' (Windows only): that peer's user name, or ''.  Must match
*   gplsrc/keys.h.
      $define K$SDSYS.LOCAL    175      ;* A listed user's local login reaching SDSYS, or '' (S.267)
* 18 Nov 26 Windows port - RELEASE_1.1 344 (Linux S.264).  kernel(K$OWN.ADDR, address): 1 the address is one of this machine's own, 0 not,
*   -1 not an address or unreadable.  Must match gplsrc/keys.h.
      $define K$OWN.ADDR       176      ;* Is this address one of this machine's own? (S.264)
* 13 Nov 26 Windows port - RELEASE_1.1 253(b), run.in WITH debug; Windows only.  Must match gplsrc/keys.h, which says what each answers.
      $define K$RUNIN.CHILD     84      ;* run.in's debugged child: account:@fm:store:@fm:groups, '' for any other process
      $define K$RUNIN.DEBUG     85      ;* the SDSYS session's end of a run: 'O', 'P' (relay) or 'C' (end)
      $define K$CRED.OWN        86      ;* the session's OWN SD password via the SD service: 'query', 'verify', 'set' (RELEASE_1.1 379)
      $define K$PHANTOM.ACCOUNT 87      ;* a phantom's parent's account at its start, '' otherwise; $internal only (02 Dec 26, RELEASE_1.1 424)
      $define K$ACCOUNT.OWNER   88      ;* winpath<FM>user: SDSYS-owned files there become the user's; 'OK'<FM>n | 'ER'<FM>why (RELEASE_1.1 422)
      $define K$API.LISTEN      89      ;* 'ON' | 'LOCAL' | 'OFF': the running SD's API listener, reopened by sdwind; 1 or 0 (03 Dec 26, RELEASE_1.1 431)
      * 13 Oct 26 dm (Linux 7ff476f) - The terminal's own size: kernel(K$WINSIZE, '') answers width, a field mark, height as the kernel last
      *   read them from the tty (start-up and every SIGWINCH), or null when it could not.  Must match gplsrc/keys.h.
      $define K$WINSIZE          92      ;* The terminal's size from the tty
* 23 Oct 26 Windows port - from Linux 215ce2c (13 Oct 26), S.63.  K$REAL.USER 90 and K$LOGIN.UID 91 are Linux's own and are not carried.
* 13 Oct 26 dm - S.63.  The per-account OS-access gates are back (see gplsrc/keys.h): K$SH and
*   K$OS.EXEC, at 93 and 94 now.  Settable only from $internal, like K$ADMINISTRATOR; LOGIN and CPROC
*   load them at account entry from ACC$SH / ACC$OS.EXEC.  K$PATH.OK asks whether THIS ACCOUNT may open
*   a pathname - for an $internal program (SED) that is exempt from the gate itself.  Must match keys.h.
      $define K$SH              93       ;* may use SH and "!"
      $define K$OS.EXEC         94       ;* may use OS.EXECUTE and reach OS paths outside its account
      $define K$PATH.OK         95       ;* 1 if this account may open the pathname
* 13 Oct 26 dm - second sitting.  K$PATH.IN: "directory : @fm : pathname", 1 if the pathname is inside the
*   directory (geometry only, realpath).  _VOC_REF uses it for a file reached through a Q-pointer.
      $define K$PATH.IN         96       ;* 1 if the pathname is inside the directory

      * PTERM() action keys
      $define PT$BREAK           1       ;* Trap break character as break?
      $define PT$BRKCH           3       ;* Set break character
      $define PT$ONEWLINE        4       ;* Set output newline mode
      $define PT$INEWLINE        5       ;* Set input newline mode
      $define PT$BINARY.IN       6       ;* Telnet binary mode, client -> server
      $define PT$BINARY.OUT      7       ;* Telnet binary mode, server -> client
      $define PT$TELNET          8       ;* Recognise TN_IAC on input?
      $define PT$MARK            9       ;* Typed ctrl-\ ctrl-] ctrl-^ become SM VM FM?
      $define PT$ERASE          10       ;* INPUT erase key: 0 default, 1-255 a character, 256 none
      $define PT$CTRL.FILTER    11       ;* Discard control characters in INPUT and INPUT@?

      * OSPATH() action keys
      $define OS$PATHNAME        0       ;* Test if valid filename
      $define OS$FILENAME        1       ;* Test if valid pathname
      $define OS$EXISTS          2       ;* Test if file exists
      $define OS$UNIQUE          3       ;* Make a unique file name
      $define OS$FULLPATH        4       ;* Return full DOS file name
      $define OS$DELETE          5       ;* Delete file
      $define OS$CWD             6       ;* Get current working directory
      $define OS$DTM             7       ;* Get date/time modified
      $define OS$FLUSH.CACHE     8       ;* Flush DH file cache
      $define OS$CD              9       ;* Change working directory
      $define OS$MAPPED.NAME    10       ;* Map a directory file name
      $define OS$OPEN          11       ;* Check if file is open by pathanme
      $define OS$DIR            12       ;* Return content of directory
      $define OS$MKDIR          13       ;* Create a directory
      $define OS$MKPATH         14       ;* Create a directory path
      $define OS$OWNER          15       ;* Name of the user who owns the path (16 Oct 26)
      * 20240225 mab add chown to OSPATH function
      $define OS$CHOWN        100       ;* Chown on file / directory

      * DH library errors
      $define DHE.RECORD.NOT.FOUND     401       ;* Record not found (read, select, etc)

      * @ABORT.CODE
      $define K$LOGOUT           3               ;* LOGOUT of phantom process
      $define K$RESET.ALL.CODE   4               ;* LOGTO ... RESET ALL: every level was cast off and the bottom command processor called again

      * Kernel k_exit_cause values (from csrc kernel.h)
      $define K$EXIT.ABORT       3

      * USER_ENTRY flag word from kernel(K$USERS,n)
      $define USR$PHANTOM      0x0001    ;* Process is a phantom
      $define USR$LOGOUT       0x0002    ;* Logout in progress
      $define USR$SDVBSRVR     0x0004    ;* SDVbSrvr process
      $define USR$ADMIN        0x0008    ;* Administrator privileges
      $define USR$SDNET        0x0010    ;* SDNet process (USR$SDVBSRVR also set)
      $define USR$CHGPHANT     0x0020    ;* Chargeable phantom
      $define USR$MSG.OFF      0x0040    ;* Messge reception disabled
      $define USR$GROUPED      0x0800    ;* (K$USERS only) a phantom grouped with its parent: logged out when the parent ends

      * USER_ENTRY events word
      $define EVT$LOGOUT       0x0001    ;* Forced logout - immediate termination
      $define EVT$STATUS       0x0002    ;* Return status dump
      $define EVT$UNLOAD       0x0004    ;* Unload inactive cached object code
      $define EVT$BREAK        0x0008    ;* Clear break inhibit counter
      $define EVT$HSM.ON       0x0010    ;* Enable HSM
      $define EVT$HSM.DUMP     0x0020    ;* Return HSM data
      $define EVT$PDUMP        0x0040    ;* Force process dump
      $define EVT$FLUSH.CACHE  0x0080    ;* Flush DH cache
      $define EVT$JNL.SWITCH   0x0100    ;* Switch journal file
      $define EVT$TERMINATE    0x0200    ;* Forced logout - graceful termination
      $define EVT$MESSAGE      0x0400    ;* Send immediate message

      * Opcode prefix flags as defined in kernel.h.  These are used by the READV
      * recursive function (See op_dio3.c).                                       */
      $define P$LOCKED      2
      $define P$LLOCK       4
      $define P$ULOCK       8
      $define P$READONLY   16
      $define P$PICKREAD   32

      * BTree flag keys
      $define BT.RIGHT.ALIGNED 1
      $define BT.DESCENDING    2
      $define BT.UNIQUE        4
      $define BT.DATA          8

      * Undocumented FILEINFO() keys
      $define FL$EXCLUSIVE   10000    ;* Set exclusive file access
      $define FL$FLAGS       10001    ;* Fetch file flags
      * LS 16 bits are from file header...
      $define FL$FLAGS.NORESIZE   0x00000008   ;* No splits/merges
      $define FL$FLAGS.NOCASE     0x00000010   ;* Case insensitive ids
      $define FL$FLAGS.TRUSTED    0x00000020   ;* Access requires trusted program
      $define FL$FLAGS.COLLECTION 0x00000100   ;* Data collection file: records are collections (13 Oct 26)
* 14 Sep 26 Windows port - RELEASE_1.1 5 D2.  Every hashed file is created
*     NOCASE by the kernel (gplsrc/op_dio1.c), whatever flags it is given.
*     KEEPCASE is a creation REQUEST, never a header bit (dh.h DHF_KEEPCASE,
*     outside DHF_CREATE), honoured only in internal mode: it lets tooling
*     build a case-sensitive fixture for the upgrade's twin refusal.
      $define FL$FLAGS.KEEPCASE   0x00000004   ;* REQUEST: create case sensitive (internal mode only)
      * MS 16 bits are internal...
      $define FL$FLAGS.TRIGGER    0x00010000   ;* File has trigger
      $define FL$FLAGS.AK         0x00020000   ;* File has AK indices
      $define FL$FLAGS.RDONLY     0x00040000   ;* Read only
      $define FL$FLAGS.UPDATED    0x00080000   ;* Written since opened
      $define FL$STATS.ON    10002
      $define FL$STATS.OFF   10003
      $define FL$STATS       10004
      $define FL$STATS.RESET           1
      $define FL$STATS.OPENS           2
      $define FL$STATS.READS           3
      $define FL$STATS.WRITES          4
      $define FL$STATS.DELETES         5
      $define FL$STATS.CLEARS          6
      $define FL$STATS.SELECTS         7
      $define FL$STATS.SPLITS          8
      $define FL$STATS.MERGES          9
      $define FL$STATS.AKREADS        10
      $define FL$STATS.AKWRITES       11
      $define FL$STATS.AKDELETES      12
      $define FL$SETRDONLY   10005           ;* Make file read only (cannot reverse)

      * $LOGINS file
      * Id = Uppercase user name or "Console". Name cannot start with $ sign.
      $define LGN$LAST.ACCOUNT     1    ;* Last account name
      $define LGN$DATE             2    ;* Date of last login
      $define LGN$TIME             3    ;* Time of last login
      $define LGN$PASSWORD         4    ;* Encrypted password
      $define LGN$FORCE.ACCOUNT    5    ;* Forced account name
      $define LGN$ADMIN            6    ;* Administrator?
      $define LGN$MIN              7    ;* Minimum password length
      $define LGN$OWNER            8    ;* Owner's name etc
      $define LGN$VALID.ACCOUNTS   9    ;* Valid accounts, blank = unrestricted
      $define LGN$BANNED.ACCOUNTS 10    ;* Banned accounts

      * $CRED file - account credentials.  13 Aug 26 Windows port.
      * Id = uppercase account name.  Replaces the password fields of the
      * $LOGINS register, which was removed on 20240612.  The password is
      * never stored.  See PROJECT_STATUS.md section 5.6.
      *
      * 19 Aug 26 Windows port - VERSION 2, FOR SCRAM.  docs/SCRAM_AUTH.md.
      * Version 1 held CRED$SALT and CRED$VERIFIER, an Argon2 key derived by
      * !SD_KEY_FROM_PW.  SCRAM needs material the client can prove knowledge
      * of without sending the password, which an Argon2 verifier cannot
      * supply, so the record holds StoredKey and ServerKey instead.
      *
      * THE VERSION IS FIELD 1 SO THAT AN OLD RECORD CANNOT BE MISREAD.  A
      * version 1 record has base64 salt in field 1, which is not "2", so
      * !CRED_VERIFY refuses it rather than deriving nonsense from a salt it
      * has mistaken for a version number.  There is no migration: the
      * plaintext was never stored, so every account has to run MODIFY.PASSWORD
      * again.
      *
      * CRED$MECH is informational.  Nothing gates on it today - CRED$VERSION
      * carries that job - but it is written so that a later mechanism, most
      * likely SCRAM-SHA-256-PLUS once there is a TLS channel to bind to, can
      * be told apart within the same record version.
      $define CRED$VERSION         1    ;* Record format version, currently 2
      $define CRED$MECH            2    ;* Mechanism name, informational
      $define CRED$SALT            3    ;* Salt, base64
      $define CRED$ITER            4    ;* PBKDF2 iteration count
      $define CRED$STOREDKEY       5    ;* SHA256(ClientKey), base64
      $define CRED$SERVERKEY       6    ;* HMAC(SaltedPassword,"Server Key"), b64

      * Cost and sizes for new credentials.  The iteration count is written
      * into each record rather than read from here at verify time, so raising
      * it applies to new passwords without invalidating existing ones.
      $define SCRAM$CRED.VERSION   2    ;* Value written to CRED$VERSION
      $define SCRAM$ITERATIONS 600000   ;* PBKDF2 cost for a new password
      $define SCRAM$KEY.LEN       32    ;* SaltedPassword length, = SHA-256

      * 20 Aug 26 Windows port - WHAT A CLIENT WILL ACCEPT FROM A SERVER'S i=.
      * A server does not get to choose the client's CPU cost: below the floor
      * the derivation a captured exchange is judged against is weakened, above
      * the ceiling it is a denial of service against the caller.  The ceiling
      * is far above SCRAM$ITERATIONS, so raising the cost needs no change here.
      *
      * THE C CLIENT HOLDS THE SAME TWO NUMBERS SEPARATELY - SCRAM_MIN_ITERATIONS
      * and SCRAM_MAX_ITERATIONS in gplsrc/sdclilib/sdclilib.c - and nothing
      * cross-checks them.  Same arrangement as the SDEXT key numbers, and for
      * the same reason: the DLL ships as one file and cannot read this.
      $define SCRAM$MIN.ITER    4096    ;* Floor on a server's i=
      $define SCRAM$MAX.ITER 10000000   ;* Ceiling on a server's i=

      * ID = $SECURE
      *    F1 = Secure system? (boolean)


      * Variable types ++ALLTYPES++

      $define V$UNASSIGNED    0
      $define V$ADDR          1
      $define V$INTEGER       2
      $define V$FLOATNUM      3
      $define V$SUBR          4
      $define V$STRING        5
      $define V$FILE.REF      6
      $define V$ARRAY         7
      ;* These tokens are from csrc descr.h
      * AH$PICK.STYLE (0x0001, a Pick style matrix) was removed 28 Oct 26 (S.87): the bit stays reserved
      $define AH$AUTO.DELETE 0x0002  ;* Self-deleting common block
      $define V$COMMON        8
      $define V$IMAGE         9
      $define V$BTREE        10
      $define V$SELLIST      11
      * V$PMATRIX (12, a Pick style matrix in a common block) was removed 28 Oct 26 (S.87): the number stays reserved
      $define V$SOCK         13
      $define V$LOCALVARS    14
      $define V$OBJ          15
      $define V$OBJCD        16
      $define V$OBJCDX       17
      $define V$PERSISTENT   18
      $define V$COLL         19
      ;* Not variable types: what DEBUG.INFO(6) says an element of a collection holds
      $define V$JSON.BOOLEAN 20
      $define V$JSON.NULL    21

      * Option flags (see also csrc options.h)
      $define OPT.QUERY.DEBUG          1 ;* QPROC debugging (restricted)
      * 27 Oct 26: options 2, 3, 4, 5, 9, 10, 14, 15, 16, 17, 19, 20, 23, 24, 25 and 27 to 33 are RETIRED (the owner's emulation survey, entries A-001 to A-018 and
      * A-039 to A-041).  Their numbers stay reserved so that the later options keep theirs; see gplsrc/options.h.
      $define OPT.DUMP.ON.ERROR        6 ;* Dump process on error
      $define OPT.NO.USER.ABORTS      11 ;* Suppress user options to abort
      * 27 Oct 26 (S.87 batch 7): options 12, 34, 35, 38, 42, 43, 44, 47, 51, 54 and 57 are RETIRED too (entries A-020 to A-026, A-029, A-034, A-035 and A-037).
      $define OPT.SHOW.STACK.ON.ERROR 13 ;* Show stack on error
      * 27 Oct 26 (S.87 batch 8): options 21, 40, 48 and 55 are RETIRED too (entries A-019, A-033, A-036 and A-030).
      * 27 Oct 26 (S.87 batch 12): options 22, 37 and 56 are RETIRED too (entries A-038, A-028 and A-031).
      * 27 Oct 26 (S.87 batch 16): options 0, 7, 8, 26, 36 and 39 are RETIRED too (entries A-042, A-044, A-027 and A-032).
      $define OPT.GIT                 49 ;* .gitignore and .gitattributes are not mapped in a directory file (kernel)
      $define OPT.DIR.DTM             50 ;* A write to a directory file moves the directory's date and time modified (kernel)
      $define OPT.SPOOL.COMMAND       53 ;* Show the operating system command that prints (kernel)
      $define OPT.INHERIT.OWNERSHIP   60 ;* CREATE.FILE gives a new file the account directory's owner and group (kernel)

      * MKINDEX flag values (additive)
      $define MKI$CREATE               1 ;* Create indices
      $define MKI$BUILD                2 ;* Build indices
      $define MKI$NO.NULLS             4 ;* NO.NULLS (for create mode)
      $define MKI$NO.CASE              8 ;* NO.CASE (for create mode)

      * FCONTROL.INT() keys (the internal function; the public FCONTROL() has the openQM numbers, FC$ in keys.h).
      * 15 Oct 26 dm - these were FC$ and FCONTROL; renamed so that keys.h can give FC$ its openQM meaning.
      $define FCI$SET.JNL.FNO          1 ;* Set jnl_fno in file header
      $define FCI$KILL.JNL             2 ;* Disable journalling on open file
      $define FCI$SET.AKPATH           3 ;* Set akpath element of file header
      $define FCI$NON.TXN              4 ;* Set open file as non-transactional
      $define FCI$SPLIT.MERGE          5 ;* Force split/merge
      $define FCI$NO.RESIZE            6 ;* Set DHF_NO_RESIZE flag
      $define FCI$SET.MODE             7 ;* Set the permission bits of a record of a directory file: "id<FM>ooo" (15 Oct 26, Q-8)
      $define FCI$SET.SEQ.KEY          8 ;* Set the next id of WRITE ... CREATING.SEQKEY (hashed files only)
      $define FCI$GET.SEQ.KEY          9 ;* Take the next such id; a null string for a file that is not a hashed file
      $define FCI$NET.ADMIN           10 ;* 21 Oct 26, S.73 item 3: run a verb on the SERVER of an open remote file (NET_FILE): the qualifier is "operation<FM>words", the result what it printed, STATUS() its return code
      $define FCI$NET.CREATE          11 ;* ... CREATE.FILE on a server, no file yet: "server<FM>words"; the file variable is any local file (the VOC the verb has open)



      * !!ATVAR!!
      $define READ.ONLY.AT.VARS 'ABORT.CODE,ANS,CRTHIGH,CRTWIDE,DATE,DAY,GID,HOSTNAME,IP.ADDR,LEVEL,LOGNAME,LPTRHIGH,LPTRWIDE,MONTH,PARASENTENCE,PATH,PIB,POB,SDSYS,SELECTED,SIB,SOB,TERM.TYPE,TIME,TTY,UID,USER,USERNO,USER.NO,WHO,YEAR,YEAR4'

      * END-CODE
