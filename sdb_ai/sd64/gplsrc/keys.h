/* KEYS.H
 * Keys for C implementation of BASIC functions
 * Copyright (c) 2006 Ladybridge Systems, All Rights Reserved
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
 * START-HISTORY:
 * 03 Dec 26 Windows port - RELEASE_1.1 431: K_API_LISTEN (89), REMOTE.API without a restart; Windows only.
 * 02 Dec 26 Windows port - RELEASE_1.1 424 (spec draft 3, P1): K_PHANTOM_ACCOUNT (87), a phantom's parent's account; Windows only.
 * 21 Nov 26 Windows port - RELEASE_1.1 379 (Linux sd-elevate cred-own): K_CRED_OWN (86), a session's own SD password; Windows only.
 * 18 Nov 26 Windows port - RELEASE_1.1 339 (Linux S.267): K_SDSYS_LOCAL (175), SDSYS reached from this computer by a listed user.
 * 17 Nov 26 Windows port - four-version audit round 1, owner's answer 5a: SKT_INFO_TRACE (10) is carried from Linux 400500c.
 *           (P-1969) K_OS_ADMINISTRATOR (63) is retired: nothing asked it; 63 stays reserved.
 * 17 Nov 26 Windows port - four-version audit round 1 (P-3078 to P-3081): K_WINSIZE and K_SH..K_PATH_IN before K_SET_ACCOUNT, and
 *           K_NON_DURABLE_TXN after K_USER_STATS (where a stale "113 left free" note stood), in Linux's order.  Order only.
 * 15 Nov 26 Windows port - from Linux d15ace15 (S.242 stage 3, RELEASE_1.1 299): K_XFER (173), the file transfer slot and server.
 * 13 Nov 26 Windows port - K_RUNIN_CHILD (84) and K_RUNIN_DEBUG (85), run.in WITH debug (RELEASE_1.1 253(b)); Windows only.
 * 13 Nov 26 Windows port - from Linux 7f7a4fd4 (RELEASE_1.1 182): K_LOCK_TRACE (115), LOCK.TRACER.
 * 13 Nov 26 Windows port - RELEASE_1.1 246: the AI keys' comment says the helper is here (op_ai.c); the numbers are unchanged.
 * 9 Nov 26 Windows port - from Linux debd0698 / S.88: SD_USER_HOME (112), the running user's home and a private directory below it.
 * 8 Nov 26 Windows port - from Linux 2eddc5ed (S.87 batch 16): K_KEEP_SELECT (107) is gone; the number stays reserved.
 * 25 Oct 26 Windows port - from Linux fc4030a (18 Oct 26) S.66: K_SHARED_READ, K_SHARED_WRITE, K_SHARED_REF and K_SHARED_ONCE (128-131), the shared
 *           account's gates and lookup test.  Linux's 127 is K_NET (S.65), which Windows does not carry yet; 127 stays free.
 * 31 Dec 23 SD launch - prior history suppressed
 * 17 Oct 26 Windows port - from Linux 9d6f407 - S.65 slice 1: K_NET (127), the per-account NET gate for SDNet remote files.
 * 17 Oct 26 Windows port - from Linux 71eb0aa - S.65 slice 2b: SD_FILE_PRIVATE (111), the SDEXT private-file test.
 * 17 Oct 26 Windows port - from Linux 71eb0aa - S.65 slice 1: K_NET (127), the per-account NET gate for SDNet remote files.
 * 31 Dec 23 SD launch - prior history suppressed 
 * 28 Jul 24 mab SD_ENCRYPT_SODIUM encode types
 * 08 Aug 24 mab SDEXT keys for salt and key from password
 * 09 Aug 24 mab embedded python SDEXT keys
 * rev 0.9.0 Jan 25 mab SD_EUID_SET SD_EUID_RESTORE
 * rev 0.9-2 Mar 25 mab add sdext_pyobj direct control of python dictionary object
 * 
 * 25 Aug 26 Windows port - VFS stripped: the C never implemented it
 * 29 Aug 26 Windows port - K_OS_ADMINISTRATOR added.  PRE_RELEASE_FIXES 56
 * END-HISTORY
 *
 * START-DESCRIPTION:
 *
 * END-DESCRIPTION
 *
 * START-CODE
 */

/* FLAGS argument to $INPUT */
#define IN_FIELD_MODE     0x0001
#define IN_UPCASE         0x0002
#define IN_DISPLAY        0x0010
#define IN_NOCRLF         0x0020
#define IN_NOLF           0x0040
#define IN_NOT_DATA       0x0080
#define IN_MASK           0x0100
#define IN_ERR_DISPLAYED  0x0200
#define IN_PASSWORD       0x0400
#define IN_TIMEOUT        0x0800
#define IN_THENELSE       0x1000

/* FILEINFO() function keys */
#define FL_OPEN            0
#define FL_VOCNAME         1
#define FL_PATH            2
#define FL_TYPE            3
   #define FL_TYPE_DH      3  /* DH file */
   #define FL_TYPE_DIR     4  /* Directory file */
   #define FL_TYPE_SEQ     5  /* Sequential file */
   #define FL_TYPE_NET     7  /* A file on another SD server (SDNet, S.65 slice 3d) */
   /* 6 was FL_TYPE_VFS - VFS scaffolding removed (plan G2).  A FILEINFO
      return value, never produced, so the number may be reused. */
#define FL_MODULUS         5
#define FL_MINMOD          6
#define FL_GRPSIZE         7
#define FL_LARGEREC        8
#define FL_MERGE           9
#define FL_SPLIT          10
#define FL_LOAD           11
#define FL_AK             13
#define FL_LINE           14
/* Values over 1000 are specific to Q_M */
#define FL_LOADBYTES    1000
#define FL_READONLY     1001
#define FL_TRIGGER      1002
#define FL_PHYSBYTES    1003
#define FL_VERSION      1004
#define FL_STATS_QUERY  1005
#define FL_SEQPOS       1006
#define FL_TRG_MODES    1007
#define FL_NOCASE       1008
#define FL_FILENO       1009
#define FL_JNL_FNO      1010
#define FL_AKPATH       1011
#define FL_ID           1012
#define FL_STATUS       1013
#define FL_MARK_MAPPING 1014
#define FL_RECORD_COUNT 1015
#define FL_PRI_BYTES    1016
#define FL_OVF_BYTES    1017
#define FL_NO_RESIZE    1018
#define FL_UPDATE       1019
#define FL_ENCRYPTED    1020
/* 17 Oct 26 dm (QM4 Fixes 62; owner's yes in chat): 1021 is the openQM FL$WHO, as the manual
   has it: the user numbers of the other sessions that hold this file open, a field mark
   between them, and null when there are none.  The caller is left out unless it has the file
   open through more than one file variable.  READ-ONLY, so it is in the 1000 block with the
   other queries and not with the 10000 actions.

   Until 17 Oct 26 1021 was FL_HOLDERS, the Windows port's text form ("12 (don), 14 (ann)"),
   which SD's own programs print in "cannot gain exclusive access" messages (10168).  That
   form stays, for those programs, at 1100: a number the manual does not use and is not
   likely to.  18 Oct 26 Windows port: carried here (Linux a0a1ad6); the text form (the Windows port's PRE_RELEASE_FIXES 16, shipped at
   1021 in W1.1) is at 1100 now, so a program of an installation that used FL$HOLDERS by number rather than by name changes.     */
#define FL_WHO          1021
#define FL_HOLDERS      1100
/* 12 Oct 26 dm - the openQM FILEINFO() keys above 1021, numbered as the openQM 4
   manual numbers them (1021 was the exception until 17 Oct 26, above).
   Mirrored in sdsys/syscom/keys.h.  Several have nothing to report in SD (no
   QMNet, no replication, no ECS, no distributed files) and answer as openQM
   does for a file without the feature.
   FL_COLLECTION was 1022, SD's own guess, on 13 Oct; the manual says 1035 and
   gives 1022 to FL_NETFILE.  It had not been released.                       */
#define FL_NETFILE      1022 /* QMNet file?                            */
#define FL_SEQTYPE      1023 /* Sequential file sub-type, below        */
#define FL_SEQTYPE_PORT  1
#define FL_SEQTYPE_CHDEV 2
#define FL_SEQTYPE_FIFO  3
#define FL_SEQTYPE_DRIVE 4
#define FL_REPLICATED   1024 /* Replication targets                    */
#define FL_NOMAP        1025 /* Directory file, id translation off?    */
#define FL_ECS          1026 /* Created in ECS mode?                   */
#define FL_ECS_MAP_NAME 1027 /* ECS map name                           */
#define FL_ENCODING     1028 /* Data encoding of a directory file      */
#define FL_LAST_PART    1029 /* Last part of a distributed file        */
#define FL_INDEX_SCAN   1030 /* Index scanning operations supported?   */
#define FL_SEQ_KEY      1031 /* Sequential record id                   */
#define FL_NON_TXN      1032 /* Opened NON.TRANSACTIONAL?              */
#define FL_SYNC         1033 /* Opened with SYNC?                      */
#define FL_ID_CASING    1034 /* "L" or "U" for forced id casing        */
#define FL_COLLECTION   1035 /* Data collection file?                  */
#define FL_OWNER        1036 /* Owner of the file (Windows only)       */
#define FL_TEMP         1037 /* Temporary file?                        */
#define FL_TXN_UPDATE   1038 /* Updated in the current transaction?    */
#define FL_LOCKS        1039 /* Locks the caller holds in this file    */
#define FL_CONSTRAINTS  1040 /* Data integrity constraints?            */

/* Values over 10000 are restricted */
#define FL_EXCLUSIVE   10000
#define FL_FLAGS       10001
#define FL_STATS_ON    10002
#define FL_STATS_OFF   10003
#define FL_STATS       10004
#define FL_SETRDONLY   10005


/* RECORDLOCKED() function return values */
#define LOCK_OTHER_FILELOCK  -3
#define LOCK_OTHER_READU     -2
#define LOCK_OTHER_READL     -1
#define LOCK_NO_LOCK          0
#define LOCK_MY_READL         1
#define LOCK_MY_READU         2
#define LOCK_MY_FILELOCK      3

/* KERNEL() function action keys.
   Not all apply to GPL version. GPL developers should use values over
   1000 to avoid clashes with change in the non-GPL source.           */
#define K_INTERNAL            0
#define K_SECURE              1
#define K_LPTRHIGH            2
#define K_LPTRWIDE            3
#define K_PAGINATE            4
#define K_FLAGS               5
#define K_DATE_FORMAT         6
#define K_CRTHIGH             7
#define K_CRTWIDE             8
#define K_SET_DATE            9
#define K_IS_PHANTOM         10
#define K_TERM_TYPE          11
#define K_USERNAME           12
#define K_DATE_CONV          13
#define K_PPID               14
#define K_USERS              15
#define K_CONFIG_DATA        16
#define K_LICENCE            17
#define K_INIPATH            18
#define K_MONITOR            19
#define K_FORCED_ACCOUNT     20
#define K_SDNET              21
#define K_CPROC_LEVEL        22
#define K_HELP               23
#define K_SUPPRESS_COMO      24
#define K_IS_SDAPISRVR       25
#define K_ADMINISTRATOR      26
#define K_FILESTATS          27
#define K_TTY                28
#define K_GET_OPTIONS        29
#define K_SET_OPTIONS        30
#define K_PRIVATE_CATALOGUE  31
#define K_SYS_ID             32
#define K_CLEANUP            33
#define K_OBJKEY             34
#define K_COMMAND_OPTIONS    35
#define K_CASE_SENSITIVE     36
#define K_PACKAGE_DATA       37
/* 38 retired (was K_SET_LANGUAGE) - SD is English only; do not reuse */
#define K_HSM                39
#define K_COLLATION          40
#define K_GET_SDNET_CONNECTIONS  41
#define K_JNL                42
#define K_INVALIDATE_OBJECT  43
#define K_MESSAGE            44
#define K_SET_EXIT_CAUSE     45
#define K_COLLATION_NAME     46
#define K_AK_COLLATION       47
#define K_EXIT_STATUS        48
#define K_CASE_MAP           49
#define K_AUTOLOGOUT         50
#define K_MAP_DIR_IDS        51
#define K_IN_GROUP           52
#define K_BREAK_HANDLER      53
#define K_SETUID             54
#define K_SETGID             55
#define K_RUNEXE             56
#define K_AUDIT              57
#define K_WINPATH            58
#define K_WINPID             59
/* 17 Aug 26 Windows port - a SEPARATE key rather than making K_USERNAME
   settable.  K_USERNAME is read as kernel(K$USERNAME, 0) in two places, and
   k_get_c_string() renders that integer 0 as the string "0" - so overloading
   it would have renamed the session to "0" on every read from an $internal
   program, APISRVR:125 and CPROC:273 among them.  A new key cannot break a
   reader.  See op_kernel.c for the HDR_INTERNAL gate.                       */
#define K_SET_USERNAME       60

/* 23 Aug 26 Windows port - PROJECT_STATUS.md 7 step 14, shape (b).  Take on
   the authenticated user's Windows identity, no password held.  $internal
   only, and it FAILS CLOSED: 0 means the thread was not changed and the
   caller must refuse the login.  win32s4u.c.                                */
#define K_ASSUME_USER        61

/* 24 Aug 26 Windows port - PROJECT_STATUS.md 7 step 14, shape (b).  Ask what
   Windows identity this thread is ACTUALLY running as, and what SD believes,
   as two fields so they can be compared.  Read-only, so unlike K_ASSUME_USER
   it is NOT gated on HDR_INTERNAL: it reports the session's own identity,
   which @logname already exposes, and a diagnostic no ordinary program may
   run is one nobody runs.                                                   */
#define K_IMPERSONATING      62

/* 29 Aug 26 Windows port - PRE_RELEASE_FIXES 56, the owner's access model.
   IS THE SIGNED-IN PERSON AN ADMINISTRATOR?  Not "is this session elevated",
   which is K_ADMINISTRATOR (26) above and is a different question with an
   almost identical name - READ THE NOTE ON THAT ONE BEFORE USING THIS ONE.

     K_ADMINISTRATOR     the SESSION flag, USR_ADMIN.  Set on entering SDSYS,
                         cleared on the way out (CPROC), settable $internal.
     K_OS_ADMINISTRATOR  the PERSON, asked of Windows every time.  Nothing in
                         SD can set, clear or forge it, and a LOGTO does not
                         move it.

   Read-only, so it is NOT gated on HDR_INTERNAL, for K_IMPERSONATING's reason
   above: it reports a fact about the signed-in user that Windows already
   exposes, and reading it grants nothing.  BCOMP refuses KERNEL to anything
   not $internal in any case.  See op_kernel.c for the CN_SOCKET guard, which
   is not optional.
   17 Nov 26 Windows port - RETIRED, four-version audit round 1 (P-1965, P-1969): nothing asked it any more (RELEASE_1.1 64 took
   the last caller, LOGTO's SDSYS gate, on 18 Sep), and Linux has no such key.  63 stays reserved, unused, so that it is never
   given to another key; the notes on it in this file and in op_kernel.c are its history.                                      */

/* 05 Sep 26 Windows port - PRE_RELEASE_FIXES.md 167.  DOES THIS SESSION HAVE A
   DESKTOP UAC COULD RENDER ON?  The third question about a session, and it is
   about the ROUTE where the two above are about the person and the process:

     K_ADMINISTRATOR     the SESSION flag, USR_ADMIN - elevated, and settable
                         $internal.  What this session may DO.
     K_OS_ADMINISTRATOR  the PERSON, asked of Windows every time.  WHO signed
                         in.  A LOGTO does not move it.
     K_INTERACTIVE       the ROUTE.  How the session ARRIVED - console or a
                         service-installed remote desktop, versus ssh, the API
                         or an unattended scheduled task.

   ***IT IS DELIBERATELY INDEPENDENT OF ELEVATION, AND THAT IS THE WHOLE REASON
   IT IS A SEPARATE KEY.***  An administrator sitting at an UNELEVATED console
   must still be admitted - they log in to their own account and reach SDSYS
   with LOGTO, which asks UAC.  Folding the route into the seed would refuse
   them, because the seed also requires IsElevated().  Measured 5 Sep 2026:
   INTERACTIVE is TRUE in the filtered token and TRUE in the linked one, so it
   answers the same either side of a UAC prompt.

   IT CARRIES CN_SOCKET AS WELL AS THE SID, so one key answers for both of the
   routes the owner's ruling names.  A socket session is the API and has no
   desktop by construction; op_kernel.c has the reasoning.

   Read-only, so NOT gated on HDR_INTERNAL, for K_OS_ADMINISTRATOR's reason:
   it reports a fact about the session that grants nothing.  BCOMP refuses
   KERNEL to anything not $internal in any case.                             */
#define K_INTERACTIVE        64

/* 15 Sep 26 Windows port - RELEASE_1.1 45, the owner's "elevation is the only
   door to SDSYS" model.  DID THIS PROCESS START ELEVATED?  The fourth question,
   completing the table above: the PROCESS's own elevation, as IsElevated()
   answers it.

     K_ADMINISTRATOR     the SESSION flag, USR_ADMIN.  Set on entering SDSYS,
                         cleared on the way out.  A LOGTO moves it.
     K_OS_ADMINISTRATOR  the PERSON.  A LOGTO does not move it.
     K_INTERACTIVE       the ROUTE.  A LOGTO does not move it.
     K_OS_ELEVATED       the PROCESS's elevation.  IMMUTABLE for the process
                         life, so a LOGTO does not move it either - which is why
                         it, not the seed above, gates re-entry to SDSYS.

   CN_SOCKET as well as the token check, for K_OS_ADMINISTRATOR's reason: an API
   session is fork()ed by the elevated LocalSystem service, so IsElevated() is
   TRUE for it without the guard.  Read-only, so NOT gated on HDR_INTERNAL.   */
#define K_OS_ELEVATED        65

/* 17 Sep 26 Windows port - RELEASE_1.1 55.  HAND THIS CONNECTION OVER TO A
   SESSION THAT IS THE USER.  It replaces K_ASSUME_USER for the API and is the
   whole of 55's fix: K_ASSUME_USER adopts the user IN PLACE with seteuid, so
   the process's REAL token stays LocalSystem's underneath and SeTcb with it.
   This spawns a NEW process as the user - nothing of LocalSystem in it, the
   Linux port's setuid session - and moves the connection to it.

   Three steps, and it is 0 unless all three happen: have the relay stand up
   the handover pipe, open its client end, and CreateProcessAsUser sd on it.
   $internal only, like K_ASSUME_USER, and FAILS CLOSED for the same reason -
   a front that carried on after a failed handover would be the LocalSystem
   session 55 exists to abolish.  The caller refuses the login on 0.

   TWO CALLS SINCE RELEASE_1.1 57: the PREPARE - argument "<user><FM>P" -
   has the relay stand the pipe up and must be made BEFORE the SCRAM
   server-final is written; the COMMIT - plain "<user>" - spawns the
   session on the standing pipe and may follow the server-final.  Asked
   any later than before it, the relay is still reading the net when the
   client answers the server-final, and a fast client's first request is
   forwarded to a front that is past its last read and dropped - b194,
   measured by test-tlsrelay-units.py's test_handover_pre_request_byte.
   A commit with no standing pipe refuses.

   K_ASSUME_USER STAYS: ssh and the other callers still use it, and only the
   API stops.  See op_kernel.c, sd_tlssrv.c and win32session.c.             */
#define K_HANDOFF            66

/* 17 Sep 26 Windows port - RELEASE_1.1 55, the other side of K_HANDOFF.  AM I
   A PRE-AUTHENTICATED SESSION, AND WHO AM I?  The session K_HANDOFF spawns
   runs sd -N -H: the front already ran SCRAM, so this session must NOT run it
   again, and it has to set its own name without being told over a wire.

   TWO FIELDS, for K_IMPERSONATING's reason - one value cannot carry both
   answers and the pair is what makes the failure legible:

     <1>  1 if this session was started pre-authenticated, 0 if not
     <2>  its Windows user name, bare, from its OWN PROCESS TOKEN

   Field 1 = 1 with field 2 empty is a session that cannot name itself, and
   APISRVR must refuse it rather than carry on unnamed.  Folding the two into
   "the name, or empty" would make that case indistinguishable from an
   ordinary session, which would then be asked to run SCRAM on a pipe.

   ProcessUserName(), NOT ImpersonatingUser(): this session is not
   impersonating, it IS the user, and win32s4u.h says what that costs to get
   wrong.  Read-only, so NOT gated on HDR_INTERNAL - it reports this process's
   own identity, which @logname already exposes.                            */
#define K_API_PREAUTH        67

/* 17 Sep 26 Windows port - RELEASE_1.1 55.  IS A NAMED USER IN A NAMED LOCAL
   GROUP?  A live SAM query with no child process (win32group.c).

   IT EXISTS BECAUSE A PRE-AUTHENTICATED SESSION CANNOT RUN POWERSHELL.
   gpl.bp/is_grp_member ran Get-LocalGroupMember through os.execute; measured
   on b190, a session spawned AS the user by K_HANDOFF starts PowerShell and
   the child dies in DLL init with 0xC0000142 - a non-interactive S4U token
   cannot attach to winsta0\default, and only a POSIX console program like
   sd.exe survives that because it never loads user32.

   NOT K_IN_GROUP: in_group() (ingroup.c) reads the CALLING process's own
   groups and cannot be asked about another user at all.

   THE ARGUMENT IS "user<FM>group" AND THE ANSWER IS THREE-VALUED: 1 member,
   0 not a member, -1 COULD NOT TELL.  The third value is the whole reason the
   key is shaped this way - collapsing it into 0 is what made a DLL-init
   failure read as "not granted" for seven runs.  Not $internal-gated: it
   answers about Windows groups, which any caller can already read.        */
#define K_GROUP_MEMBER       68

/* 13 Oct 26 dm (Linux 7ff476f) - THE TERMINAL'S OWN SIZE.  kernel(K$WINSIZE, '') answers the terminal's width, a field mark and
   its height, as the kernel last read them from the tty (TIOCGWINSZ, at start-up and again whenever the terminal is resized:
   SIGWINCH), or null when it has not been able to - no tty (a phantom, a pipe, the API) or a terminal that reports 0 by 0.  LOGIN
   keeps what the kernel read and no longer overrides it with terminfo's 120 by 36.  Linux's number (its block 90-99), kept exactly;
   GPL.BP/INT$KEYS.H carries the same number. */
#define K_WINSIZE            92
/* 23 Oct 26 Windows port - from Linux 215ce2c (13 Oct 26), S.63.  The per-account OS-access gates, Linux's numbers.  K_REAL_USER 90 and
   K_LOGIN_UID 91 are Linux's own and are not carried (this port has K_OS_ADMINISTRATOR and K_ASSUME_USER for the same questions).
   GPL.BP/INT$KEYS.H must carry the same numbers.
     K_SH       the session may use SH and "!".  Set only from a $internal program, like K_ADMINISTRATOR.
     K_OS_EXEC  the session may use OS.EXECUTE and reach OS paths outside its own account.  Same rule.
     K_PATH_OK  the argument is a pathname; the answer is 1 if THIS ACCOUNT may open it - whoever asks.
                An $internal program (SED) is exempt from the gate itself, so it must ask on the user's
                behalf; it cannot be allowed to be the way round the gate.
     K_PATH_IN  (second sitting, 13 Oct) the argument is a directory, a field mark and a pathname; the
                answer is 1 if the pathname is inside that directory (realpath, so .. and links out do not
                count).  The geometry only: it does not ask the gate.  _VOC_REF uses it for a file reached
                through a Q-pointer into an account the user may enter.                                */
#define K_SH                 93
#define K_OS_EXEC            94
#define K_PATH_OK            95
#define K_PATH_IN            96

/* 18 Oct 26 Windows port - from Linux 0b6a207 (14 Oct 26 dm): 1.2-0 sheet items 24, 29 and 38 (LISTU).
   THE NUMBERS ARE LINUX'S, in its own block 90-99, and are kept exactly (kernel key numbers are
   compiled into BASIC programs shared byte for byte).  This port keeps 58-89 for its own keys.  90 and 91
   (Linux's K_REAL_USER, K_LOGIN_UID: PAM) are LEFT EMPTY on purpose; 92 is K_WINSIZE (screen library,
   area 6a) and 93-96 the S.63 gate keys K_SH, K_OS_EXEC, K_PATH_OK, K_PATH_IN (carried 23 Oct, below;
   12 Nov 26, RELEASE_1.1 264: this note said they were not).  GPL.BP/INT$KEYS.H carries the same numbers.
     K_SET_ACCOUNT  the account the session is in, for the user table.  The argument is the account name, set only from
                    a $internal program (LOGIN, CPROC's logto, APISRVR, which own entry to an account), and the name
                    as it stands is returned.  K_USERS answers it as the ninth value of each user.
     K_USER_PEAK    the most user table cells in use at once since SD started (sysseg->users_peak).               */
#define K_SET_ACCOUNT        97
#define K_USER_PEAK          98
/* 14 Oct 26 dm - 1.2-0 sheet item 389 (INPUT var, length, fill).  The compiler cannot add an element to the stack of OP_INPUT /
   OP_INPUTAT without changing the kernel, APISRVR and the test for INPUT var, -1, so a fill string given in a program is handed to
   _INPUT / _INPUTAT through the kernel instead.
     K_INPUT_FILL_SET  the fill string the next INPUT or INPUT @ is to use (the compiler plants this call before it, and sets the
                       flag IN$FILL); the first three characters are kept.  Open to any program: it holds a string and nothing else.
     K_INPUT_FILL_GET  returns the fill string and forgets it, so that no later INPUT can see it.                            */
#define K_INPUT_FILL_SET     99
#define K_INPUT_FILL_GET     100
/* 14 Oct 26 dm - 1.2-0 sheet item 408 (INPUTNULL and INPUTTRAP).
     K_INPUT_NULL_SET  the INPUTNULL character: set it (the first character of the argument; null cancels), the old one returned.
                       It belongs to the process and CPROC cancels it at the command prompt, as the manual says.
     K_INPUT_NULL_GET  the INPUTNULL character now ("" for none).
     K_INPUT_TRAP_TEST called by _INPUTAT with the single character that was typed: if the program that executed the INPUT @ (the
                       caller of _INPUTAT) has an INPUTTRAP that names it, that program's itrap_hit is set to the number of the label
                       (the last one if there are more characters than labels) and 1 is returned, else 0.
     K_INPUT_TRAP_HIT  called by the stub that the INPUTTRAP statement compiles: the label number of the trap just taken, and forgets it. */
#define K_INPUT_NULL_SET     101
#define K_INPUT_NULL_GET     102
#define K_INPUT_TRAP_TEST    103
#define K_INPUT_TRAP_HIT     104
/* 15 Oct 26 dm - QM4 gaps Q-18, SYSTEM(1088).
     K_MAXMIN_POS_SET  _MAXIMUM and _MINIMUM leave the position of the element they found: field, value and subvalue numbers
                       joined by value marks, a null string if there was none.  SYSTEM(1088) gives it back.  The process's own. */
#define K_MAXMIN_POS_SET     105
/* 15 Oct 26 dm - QM4 gaps Q-8.
     K_PID_ALIVE       1 if the process with this id exists (a process of another user counts), 0 if it does not. */
#define K_PID_ALIVE          106
/* 107 was K_KEEP_SELECT (the KEEP.SELECT statement, removed 27 Oct 26, S.87 batch 16): the number stays reserved. */
/* 15 Oct 26 dm - QM4 gaps Q-8, COMMAND.LOGGING (the per-process form).
     K_CMDLOG          1 starts logging this process's commands, 0 stops, -1 only asks.  The pathname of the log comes back
                       when logging is on after the call, a null string when it is off or could not be started (the file
                       is made mode 0600, owned by the caller, and a symbolic link in its place refuses it).  The log is
                       clog.<user number>.log in the account directory; TEMPDIR is not used (it is /tmp unless sd.conf
                       says otherwise, a directory anyone can write to).
     K_CMDLOG_WRITE    "origin<field mark>command": one line is added to the log if logging is on, and nothing otherwise.
                       The line is tab separated: epoch value, user number, login name, origin, command.                  */
#define K_CMDLOG             108
#define K_CMDLOG_WRITE       109
/* 15 Oct 26 dm - QM4 gaps Q-8 (PHANTOM GROUP, sheet 427 and 433).
     K_GROUP_PHANTOM   the user number of a phantom this process has started: it is marked as grouped with this process and is
                       logged out when this process ends.  1 if it was marked, 0 if the number is not one of this process's
                       phantoms.  SYSTEM(1073) lists the grouped ones; K_USERS reports the mark as USR_GROUPED in the flags. */
#define K_GROUP_PHANTOM      110
/* 111 was K_FORM_QUEUE (SP.ASSIGN's form queues, removed 27 Oct 26, S.87 batch 14): the number stays reserved. */
/* 15 Oct 26 dm - QM4 gaps Q-8 (FSTAT.USER).
     K_USER_STATS      the file activity counts of one user (the number) or of every user (0): a field for each, the user number,
                       then opens, reads, writes, deletes, clears, selects, AK reads, AK writes, AK deletes, splits, merges and
                       the sdtime() the counts started at, as values, and the login name last. */
#define K_USER_STATS         112
/* 15 Oct 26 dm - QM4 gaps Q-16 and sheet 442 (NON.DURABLE.TXN, QMTxn mode 4).
     K_NON_DURABLE_TXN 1 makes the next COMMIT of this process non-durable: if the transaction is nested in another, its cached
                       updates and its locks go to the parent instead of to the files.  The COMMIT clears it, used or not.
                       A program compiled with $MODE NON.DURABLE.TXN sets it before each COMMIT. */
#define K_NON_DURABLE_TXN    113
/* 16 Oct 26 dm - QM4 gaps (PHANTOM USER n and the PHANTOMS parameter).
     K_PHANTOM_USER    n: the next phantom() of this process is to be user number n, and no other.  The number has to be one of
                       those the PHANTOMS parameter keeps and not be in use, or phantom() returns 0.  0 cancels.  phantom() clears
                       it, made or not.  Returns 1. */
#define K_PHANTOM_USER       114
/* 16 Oct 26 dm - QM4 gaps (LOCK.TRACER).  13 Nov 26 Windows port - from Linux 7f7a4fd4 (RELEASE_1.1 182), held back on 18 Oct
   (0480ce9a) until the SD service was the trail's one writer (RELEASE_1.1 247).
     K_LOCK_TRACE      1 starts lock tracing, 0 stops it, -1 only asks.  Starting (administrator only) makes an empty file
                       locktrace in the system directory that only SYSTEM and Administrators may use; every lock taken or let
                       go after that is sent by lock_trace() in op_lock.c to the SD service, which appends it.  Returns the
                       state after the call, -1 if the caller may not change it or the file could not be made. */
#define K_LOCK_TRACE         115
/* 28 Oct 26 Windows port - from Linux ec8459b - W.11 F10 (the start-up records of a phantom are written to $ipc, a file every SD user's process may write).
     K_PHANTOM_NONCE   'S' followed by 16 to 64 characters of the base64 alphabet: the secret the next phantom() of this process is to
                       give the new process (in its environment, SD_PHANTOM_NONCE, which only the same operating-system user can read).
                       Returns 1, or 0 and nothing staged if the text is not of that shape.  phantom() clears it, made or not.
                       'G' answers the secret THIS process was started with, or the null string when it was not started by a phantom()
                       that gave one (the environment variable is removed when the process starts, so nothing it runs inherits it). */
#define K_PHANTOM_NONCE      144
/* 16 Oct 26 dm - QM4 gaps (PROFILER).
     K_PROFILER        n > 0 starts the application event profiler in this process, logging the events whose PROF_x bits are in n (and
                       emptying the table); 0 stops it, leaving what was found; -1 asks which are being logged; -2 returns what was
                       found (see profiler.c).  Returns the events being logged, or the table.
     K_PROFILER_USER   user * 4096 + 2048 + n starts it in another process, user * 4096 alone stops it and has that process
                       write its table to the $ipc record F<user>.  The administrator only.  Returns 1 if the process was found,
                       0 if not, -1 if the caller may not. */
/* 23 Oct 26 Windows port - from Linux 7ceb50d (16 Oct 26, QM4 gap 22; the SD.ACCOUNTS gate).  K_SD_ACCOUNTS: like K_OS_EXEC, 1 / 0 sets
   (only from a $internal program), -1 asks; the session may reach any file under the directory of an account its user could LOGTO,
   except that account's VOC.  GPL.BP/INT$KEYS.H carries the same number. */
#define K_SD_ACCOUNTS        118
/* 16 Oct 26 dm - QM4 Fixes item 30 (LOGTO ... RESET ALL).  K_RESET_ALL with a command: keep it, cast off every programme and
   stacked command processor and return to the bottom one (k_exit_cause K_RESET_ALL_EXIT), which takes the command back with a
   null argument and runs it.  Returns 1 when accepted, 0 when refused (an API server has no bottom command processor to go
   back to).  With a null argument it returns the kept command, or the null string, and forgets it. */
#define K_RESET_ALL          119
/* 16 Oct 26 dm - QM4 Fixes item 484.  K_CLASS_MAIN with 1: the next k_call() may run a class module through its MAIN subroutine
   (kernel.c, class_main_ok).  CPROC sets it just before it calls a catalogued command; op_run() and op_chain() set it themselves.
   Used by that one call whatever becomes of it. */
#define K_CLASS_MAIN         120
/* 17 Oct 26 dm - S.64 (the edit gates, owner's request of 17 Oct).  K_VOC_EDIT, K_BP_EDIT and K_DICT_EDIT: like K_SD_ACCOUNTS, 1 / 0
   sets (only from a $internal program), -1 asks; may the session save changes to a VOC, to a program file (source or object code, and
   BASIC / CATALOG), to a dictionary.  Loaded at SIGN-ON only (LOGIN, the API server), never by LOGTO.  The administrator is never
   refused whatever they say.
     K_EDIT_OK    the argument is the pathname of an open file (FILEINFO(f, FL$PATH)); the answer is 1 if THIS SESSION may save a change to
                  it - the file is none of the three kinds, or the gate for its kind is on, or the session is the administrator.  It
                  does not matter who asks: a $internal program (exempt from the test in op_dio3.c, as it has to be to do its work)
                  that writes a file the USER named asks here first, as K_PATH_OK is asked.
     K_EDIT_KIND  the same argument; 0 the file is none of them, 1 a VOC, 2 a dictionary, 3 a program file.  For the message.
   GPL.BP/INT$KEYS.H carries the same numbers. */
#define K_VOC_EDIT           121
#define K_BP_EDIT            122
#define K_DICT_EDIT          123
#define K_EDIT_OK            124
#define K_EDIT_KIND          125
/*   K_EDIT_OS_OK the argument is an OPERATING SYSTEM pathname that the caller is about to write, create, delete or copy into (OSCOPY,
                  a print file): 1 if no component of it below the account's directory names a VOC, a dictionary or a program file
                  that THIS SESSION may not change (op_sh.c edit_os_path_refusal).  Not asked for reading. */
#define K_EDIT_OS_OK         126
/* 17 Oct 26 dm - S.65 slice 1 (SDNet, the NET gate).  K_NET: like K_SD_ACCOUNTS, 1 / 0 sets (only from a $internal program), -1 asks;
   may the session open a file on another SD server.  ACCOUNT-SCOPED: loaded at sign-on (LOGIN), at LOGTO (CPROC, restored when LOGTO
   returns) and by the API server, as K_SD_ACCOUNTS is.  The administrator is never refused.  The gate takes effect for the remote-file
   slices that follow and does nothing yet.  GPL.BP/INT$KEYS.H carries the same number. */
#define K_NET                127
/* 18 Oct 26 dm - S.66 (the shared account).  K_SHARED_READ and K_SHARED_WRITE: like K_SD_ACCOUNTS, 1 / 0 sets (only from a $internal program,
   n >= 0), -1 asks; the answer is the bit as 1 / 0.  ACCOUNT-SCOPED: loaded at sign-on (LOGIN), at LOGTO (CPROC, restored when LOGTO returns)
   and by the API server.  Each touches its own bit of the gates word and nothing else.  shared.read is tested by the
   BASIC lookup at OPEN (GPL.BP/_VOC_REF, !SHARED_REF); shared.write by the kernel at every write to a file inside the shared account's
   directory (op_sh.c edit_refusal_for_canon); the administrator is never refused.
     K_SHARED_REF  the argument is  pathname <FM> fno <FM> catname  (FM = char 254): 1 if that F-pointer target is acceptable as a file of
                   the shared account that other accounts may open by name (op_sh.c shared_ref_ok), else 0.  Reads only; any $internal caller.
     K_SHARED_ONCE the argument is a file name: 1 the first time THIS PROCESS is asked about that name (case aside), 0 afterwards, so that the
                   audit line is written once per name per session.  64 names are remembered; when full it answers 1.
   GPL.BP/INT$KEYS.H carries the same numbers. */
#define K_SHARED_READ        128
#define K_SHARED_WRITE       129
#define K_SHARED_REF         130
#define K_SHARED_ONCE        131
#define K_PROFILER           116
#define K_PROFILER_USER      117
/* 10 Nov 26 Windows port - from Linux (S.69 step 2): the in-SD AI helper's keys, so the screen library's AI routines ($tk_ai) carry
   unchanged.  13 Nov 26 (RELEASE_1.1 246): the helper is here now, and op_kernel.c sends all four to k_ai() (op_ai.c), as Linux does. */
/* 10 Nov 26 Windows port - from Linux d35f5e31 (S.88 phase 2, the readers of $IPC).  K_SHOW_SAFE: the argument is any text; the answer is
   that text with every byte of THE ONE RULE (op_lock.c show_unsafe_byte(): 0-31, 127, 128-159, 248-255) made '?', the same length.  It
   reads and changes nothing else and any program may ask: PSTAT, PROFILER DISPLAY and HSM USER n print the $IPC records S<n>, F<n> and
   H<n> that any SD user can write.  Same number as Linux; GPL.BP/INT$KEYS.H carries it. */
#define K_SHOW_SAFE          151
#define K_AI_START           160
#define K_AI_POLL            161
#define K_AI_CANCEL          162
#define K_AI_STATUS          163
/* 10 Nov 26 Windows port - from Linux 5162a5d1 (S.102 stage 3), carry area 14.  kernel(K$JOB.MARK, 0) answers the name of the scheduled
   administrator job this process IS, or "": the process token is the local Windows account SDSYS, a batch logon, elevated (what Task
   Scheduler gives a task registered by sd-jobs.ps1), the "sd -job <name>" claim names a definition in <ProgramData>\SD\sd-jobs that only
   SYSTEM and Administrators can write, and its command= is this session's own command line (sd_jobmark.c, win32jobmark.c).  Any program may
   ask; nothing sets it.  Same number as Linux; GPL.BP/INT$KEYS.H carries it. */
#define K_JOB_MARK           172
/* 15 Nov 26 Windows port - from Linux d15ace15 (S.242 stage 3, file transfer over the ssh login, RELEASE_1.1 299).  kernel(K$XFER, 'op'
   {: @fm : ...}) from a $internal program: the slot a session opens with RECEIVE / SEND (open, close, state) and the transfer server's side
   of it (find, serve, refuse); sd_sftp.c k_xfer() has the arguments and answers.  Same number as Linux; GPL.BP/INT$KEYS.H carries it.  */
#define K_XFER               173
/* 15 Nov 26 Windows port - RELEASE_1.1 310 (WINDOWS ONLY; Linux reserves the number, mail T1625).  kernel(K$OS.SDSYS.USER, -1): 1 when this
   process signed in as SDSYS at a desktop - its token is the local account SDSYS (by SID), an interactive logon, elevated
   (win32jobmark.c win32_sdsys_desktop_ok()); 0 otherwise.  Read-only, any program may ask.  CPROC's LOGTO SDSYS asks it: the way back to
   SDSYS for the session that came from there, which Linux answers with K$ADMINISTRATOR (kept across LOGTO there, cleared here).
   18 Nov 26 (owner: "log back into sdsys as on linux"): also 1 for any process LOGIN or CPROC admitted to SDSYS (op_kernel.c sdsys_entered,
   set with the $internal USR_ADMIN grant and never cleared), so an ssh, API, local-door or job SDSYS session comes back too, as on Linux. */
#define K_OS_SDSYS_USER      174
/* 18 Nov 26 Windows port - RELEASE_1.1 339 (Linux S.267, 38cfb301; the same number).  kernel(K$SDSYS.LOCAL, 0) answers the Windows user
   behind this session when it is a listed user's ssh login from this computer reaching SDSYS: the SD service started this sd as SDSYS
   ("sd -SDSYSLOCAL <pid>", sdsyslocal_claim) and the process asks every question again itself (win32localsdsys.c sdl_ssh_self), or '';
   1: the reason word of the last ''; 'api' : @fm : user: 1 when the API's recorded loopback peer is that user and on the local API list
   (sdl_api_listed), else 0; 'peer' (Windows only: no socket credential): the recorded loopback peer's user name, or ''.  Answers only,
   never a grant.  GPL.BP/INT$KEYS.H carries the same number. */
#define K_SDSYS_LOCAL        175
/* 18 Nov 26 Windows port - RELEASE_1.1 344, from Linux 02507803 (S.264; the same number).  kernel(K$OWN.ADDR, address): 1 when the
   address is one of this machine's own interface addresses (sd_ownaddr.c, getifaddrs, compared as bits), 0 when not, -1 when it is not
   an address or the interfaces could not be read.  GPL.BP/INT$KEYS.H carries the same number.                                        */
#define K_OWN_ADDR           176
/* 13 Nov 26 Windows port - RELEASE_1.1 253(b), run.in WITH debug (win32runin.h).  WINDOWS ONLY, in the gap after the Windows-only
   58-68 that Linux leaves free (its 90 and 91 are above it):
     K_RUNIN_CHILD  for run.in's debugged child (sd -RUNIN, its token checked by sd.c runin_door()): account <FM> store <FM> the
                    token's local groups, comma separated; "" for every other process.  Only to a $internal program (LOGIN, $PDBG).
     K_RUNIN_DEBUG  the SDSYS session's end of a run, only to a $internal program in a session holding the administrator flag:
                    "O" <FM> account <FM> file <FM> program <FM> term <FM> cols <FM> rows   asks the SD service for the child;
                       answers "OK" <FM> pid <FM> store, or "ER" <FM> reason
                    "P" <FM> ms   relays for up to ms (at most 2000): the child's screen to this terminal, this keyboard to the
                       child, a break as the break key; answers 0 running, 1 the run is over, -1 no run open
                    "C"   ends the run (the service terminates the child's job); answers 1
   GPL.BP/INT$KEYS.H carries the same numbers. */
#define K_RUNIN_CHILD        84
#define K_RUNIN_DEBUG        85
/* 21 Nov 26 Windows port - RELEASE_1.1 379 (Linux sd-elevate cred-own; WINDOWS ONLY, in 58-89, Windows' range by PAL-7; Linux reserved
   it, mail 2026-11-22T0320.  90-99 are Linux's: 91 is its K_LOGIN_UID, so never 90 or 91 here).
   kernel(K$CRED.OWN, mode {: @fm : line ...}) from a $internal program: asks the SD service (win32credown.h) about the SESSION'S
   OWN account's SD password - "query", "verify" <FM> stored key, "set" <FM> the seven lines of win32credown.h.  Answers "OK" <FM>
   text or "ER" <FM> reason.  The service names the account from this process's token; nothing here names one.  An unelevated
   MODIFY.PASSWORD uses it, because $cred is SYSTEM and Administrators only.  GPL.BP/INT$KEYS.H carries the same number. */
#define K_CRED_OWN           86
/* 02 Dec 26 Windows port - RELEASE_1.1 424 (spec parity/account-work-spec.md draft 3, P1).  WINDOWS ONLY, in 58-89.  K_PHANTOM_ACCOUNT: for a
   phantom, the account its parent stood in when it started it (op_phantom() writes the cell, kernel.c keeps it before LOGIN runs); "" for
   any other process, and "" to anything but a $internal program.  LOGIN enters that account.  GPL.BP/INT$KEYS.H carries the same number. */
#define K_PHANTOM_ACCOUNT    87
/* 02 Dec 26 Windows port - RELEASE_1.1 422 (spec draft 2/3, B4).  WINDOWS ONLY, in 58-89.  K_ACCOUNT_OWNER: "winpath" <FM> "user" gives what
   SDSYS made under winpath (two levels, no link followed, only entries still owned by this process's user or Administrators) the Windows
   owner user; "OK" <FM> count or "ER" <FM> reason.  Only a $internal program in a session holding the administrator flag (!ACCT_OWNER). */
#define K_ACCOUNT_OWNER      88
/* 03 Dec 26 Windows port - RELEASE_1.1 431 (deviation record row 21, a choice, not OS).  WINDOWS ONLY, in 58-89 (the last of it).
   K_API_LISTEN: "ON", "LOCAL" or "OFF" sets the API listener the running SD uses (sysseg api_port / api_local), and sdwind reopens it
   within one tick, so REMOTE.API takes effect with no restart, as Linux's socket unit does.  Only a $internal program in a session
   holding the administrator flag (REMOTEAPI); 1 done, 0 refused.  sd.conf is the record for the next start (api-listener.ps1). */
#define K_API_LISTEN         89

/* PTERM() function action keys */
#define PT_BREAK              1
/* 2 was PT_INVERT (case inversion, removed 27 Oct 26, S.87): the number stays reserved. */
#define PT_BRKCH              3
#define PT_ONEWLINE           4
#define PT_INEWLINE           5
#define PT_BINARY_IN          6
#define PT_BINARY_OUT         7
#define PT_TELNET             8
#define PT_MARK               9  /* 12 Oct 26 (openQM item 155): ctrl-\ ctrl-] ctrl-^ type SM VM FM */
#define PT_ERASE             10  /* INPUT's erase key: 0 as the terminal type and PAL-21 say, 1-255 that one, 256 none */
#define PT_CTRL_FILTER       11  /* Discard control characters in INPUT and INPUT@ (per command processor level) */

/* SELECTINFO() function keys */
#define SL_ACTIVE       1
#define SL_COUNT        3

/* OSPATH() */
#define OS_PATHNAME     0  /* Test if valid filename */
#define OS_FILENAME     1  /* Test if valid pathname */
#define OS_EXISTS       2  /* Test if file exists */
#define OS_UNIQUE       3  /* Make a unique file name */
#define OS_FULLPATH     4  /* Return full DOS file name */
#define OS_DELETE       5  /* Delete file */
#define OS_CWD          6  /* Get current working directory */
#define OS_DTM          7  /* Get date/time modified */
#define OS_FLUSH_CACHE  8  /* Flush DH file cache */
#define OS_CD           9  /* Change working directory */
#define OS_MAPPED_NAME 10  /* Map a directory file name */
#define OS_OPEN        11  /* Check if file is open by pathanme */
#define OS_DIR         12  /* Return content of directory */
#define OS_MKDIR       13  /* Create a directory */
#define OS_MKPATH      14  /* Create a directory path */
#define OS_OWNER       15  /* Name of the user who owns the path (16 Oct 26, DIR_DICT's OWNER item); the number if the user has no name */
/* 12 Oct 26 dm - the openQM 4 manual's key 20.  SD's other OS_ numbers are the older
   scheme (the manual's OS$OPEN is 6, SD's is 11), so only numbers that clash with none
   of them are taken from the manual.  OS$FULLPATHX (9 in the manual, where SD's is
   OS_CD) is OS_FULLPATH under another name: SD keeps the case on Linux.            */
#define OS_INFO        20  /* Information in the form of the STATUS statement's array */
/* 20240225 mab add CHOWN to OSPATH                       */
#define OS_CHOWN      100  /* change file / dir ownership */

/* @functions */
#define IT_CS          -1  /* Clear screen */
#define IT_CAH         -2  /* Cursor home */
#define IT_CLEOS       -3  /* Clear to end of screen */
#define IT_CLEOL       -4  /* Clear to end of line */
#define IT_SBLINK      -5  /* Start flashing text */
#define IT_EBLINK      -6  /* End flashing text */
#define IT_CUB         -9  /* Backspace one char (or count in arg 2) */
#define IT_CUU        -10  /* Cursor up one line (or count in arg 2) */
#define IT_SHALF      -11  /* Start half brightness */
#define IT_EHALF      -12  /* End half brightness */
#define IT_SREV       -13  /* Start reverse video */
#define IT_EREV       -14  /* End reverse video */
#define IT_SUL        -15  /* Start underline */
#define IT_EUL        -16  /* End underline */
#define IT_IL         -17  /* Insert line (or as count in arg 2) */
#define IT_DL         -18  /* Delete line (or as count in arg 2) */
#define IT_ICH        -19  /* Insert character (or as count in arg 2) */
#define IT_DCH        -22  /* Delete character (or as count in arg 2) */
#define IT_AUXON      -23  /* Auxillary print mode on */
#define IT_AUXOFF     -24  /* Auxillary print mode off */
#define IT_E80        -29  /* Set 80 character wide mode */
#define IT_E132       -30  /* Set 132 character wide mode */
#define IT_RIC        -31  /* Reset inhibit cursor */
#define IT_SIC        -32  /* Set inhibit cursor */
#define IT_CUD        -33  /* Cursor down one line (or as count in arg 2) */
#define IT_CUF        -34  /* Cursor right one column (or as count in arg 2) */
#define IT_FGC        -37  /* Set foreground colour */
#define IT_BGC        -38  /* Set background colour */
#define IT_SLT        -54  /* Set line truncate */
#define IT_RLT        -55  /* Reset line truncate */
#define IT_SBOLD      -58  /* Start bold */
#define IT_EBOLD      -59  /* End bold */
#define IT_PAGINATE   -79  /* Turn on screen pagination */
#define IT_NCOMO      -80  /* Suppress como output */
#define IT_COMO       -81  /* Enable como output */
#define IT_ACMD       -108 /* Asynchronous command prefix */
#define IT_SCMD       -109 /* Synchronous command prefix */
#define IT_SCREEN     -256 /* Set screen shape (Q_M_Console/Q_M_Term)*/

/* Colours for AT_FGC and AT_BGC */
#define AT_BLACK                 0
#define AT_BLUE                  1
#define AT_GREEN                 2
#define AT_CYAN                  3
#define AT_RED                   4
#define AT_MAGENTA               5
#define AT_BROWN                 6
#define AT_WHITE                 7
#define AT_GREY                  8
#define AT_BRIGHT_BLUE           9
#define AT_BRIGHT_GREEN         10
#define AT_BRIGHT_CYAN          11
#define AT_BRIGHT_RED           12
#define AT_BRIGHT_MAGENTA       13
#define AT_YELLOW               14
#define AT_BRIGHT_WHITE         15

/* PRINTER.SETTING() function action keys [THIS FUNCITON IS OBSOLETE] */
#define LPTR_WIDTH               1
#define LPTR_LINES               2
#define LPTR_TOP_MARGIN          3
#define LPTR_BOTTOM_MARGIN       4
#define LPTR_LEFT_MARGIN         5
#define LPTR_DATA_LINES          6
#define LPTR_HEADING_LINES       7
#define LPTR_FOOTING_LINES       8
#define LPTR_MODE                9
#define LPTR_NAME               10
#define LPTR_FLAGS              11
#define LPTR_LINE_NO            12
#define LPTR_PAGE_NO            13
#define LPTR_LINES_LEFT         14
#define LPTR_COPIES             15
#define LPTR_BANNER             16

/* GETPU() and SETPU mode keys */
#define PU_DEFINED               0
#define PU_MODE                  1
#define PU_WIDTH                 2
#define PU_LENGTH                3
#define PU_TOPMARGIN             4
#define PU_BOTMARGIN             5
#define PU_LEFTMARGIN            6
#define PU_SPOOLFLAGS            7
#define PU_FORM                  9
#define PU_BANNER               10
#define PU_LOCATION             11
#define PU_COPIES               12
#define PU_PAGENUMBER           15
#define PU_LINESLEFT          1002
#define PU_HEADERLINES        1003
#define PU_FOOTERLINES        1004
#define PU_DATALINES          1005
#define PU_OPTIONS            1006
#define PU_PREFIX             1007
#define PU_SPOOLER            1008
#define PU_OVERLAY            1009
#define PU_CPI                1010
#define PU_PAPER_SIZE         1011
#define PU_LPI                1012
#define PU_WEIGHT             1013
#define PU_SYMBOL_SET         1014
#define PU_STYLE              1015
#define PU_NEWLINE            1016
#define PU_PRINTER_NAME       1017
#define PU_FILE_NAME          1018
#define PU_SEQNO              1019
/* 12 Oct 26 dm - the openQM 4 manual's GETPU() keys 1020 to 1025 (read only) */
/* 1020 was PU_FORM_QUEUE (form queues, removed 27 Oct 26, S.87 batch 14): the number stays reserved. */
#define PU_FORM_FEED          1021  /* The form feed string of this print unit */
#define PU_ENCODING           1022  /* Character encoding: SD is English only, null */
#define PU_FONT               1023  /* Font name: not used, null */
#define PU_PATHNAME           1024  /* Pathname of the output file, null when there is none open */
#define PU_FONT_SIZE          1025  /* GDI mode font size: not used, 0 */
#define PU_LINENO             2000

/* SETNLS key values */

#define NLS_CURRENCY             1
#define NLS_THOUSANDS            2
#define NLS_DECIMAL              3

/* SOCKET.INFO() and SET.SOCKET.MODE() keys */
#define SKT_INFO_OPEN            0    /* Is this a socket variable? */
#define SKT_INFO_TYPE            1    /* What sort of socket is this? */
#define SKT_INFO_TYPE_SERVER    1    /* From CREATE.SERVER.SOCKET() */
#define SKT_INFO_TYPE_INCOMING  2    /* From ACCEPT.SOCKET.CONNECTION() */
#define SKT_INFO_TYPE_OUTGOING  3    /* From OPEN.SOCKET() */
#define SKT_INFO_PORT            2    /* Port number */
#define SKT_INFO_IP_ADDR         3    /* IP address */
#define SKT_INFO_BLOCKING        4    /* Blocking mode? */
#define SKT_INFO_NO_DELAY        5    /* Nagle algorithm disabled? */
#define SKT_INFO_KEEP_ALIVE      6    /* Keep alive enabled? */
#define SKT_INFO_FAMILY		 7    /* Socket address family */
#define SKT_INFO_FAMILY_IPV4     1    /* Socket address family IPV4 */
#define SKT_INFO_FAMILY_IPV6     2    /* Socket address family IPV6 */
/* 15 Sep 26 Windows port - S.19/RELEASE_1.1 41.  OPEN.SOCKET flag: TLS 1.3
   client, no certificate check - for !sdclient, whose SCRAM login binds to
   the session.  And the SOCKET.INFO key that returns that login's c= value
   ("" without TLS).  Mirrored in sdsys/syscom/KEYS.H. */
#define SKT_TLS            0x01000000
#define SKT_INFO_TLS_CBIND       8    /* SCRAM c= for this TLS session */
/* 15 Oct 26 dm - QM4 gaps Q-5, SELECT.SOCKET().  The key (SD's own number: openQM's list does not give one) and the events
   a program can watch for.  Mirrored in sdsys/syscom/keys.h. */
#define SKT_INFO_EVENTS          9    /* Events to watch (SET.SOCKET.MODE) / events last found (SOCKET.INFO) */
/* 17 Nov 26 Windows port - from Linux 400500c (15 Oct 26); four-version audit round 1, owner's answer 5a.  Mirrored in sdsys/syscom/keys.h. */
#define SKT_INFO_TRACE          10    /* SET.SOCKET.MODE: the pathname of a log of the data sent and received; null turns it off */
/* 17 Oct 26 dm - S.65 slice 2.  (11 is kept as Linux has it; 10 is SKT_INFO_TRACE, carried 17 Nov 26.)  SOCKET.INFO only: the SHA-256 of the SubjectPublicKeyInfo of the certificate the server of a socket opened with
   SKT$TLS presented, as 64 lower case hex digits; "" for any other socket.  What a server definition pins.  Mirrored in sdsys/syscom/keys.h. */
#define SKT_INFO_TLS_SPKI       11
#define SKT_READ_EVENT           1    /* Data can be read, or a connection is waiting on a server socket, or it was closed */
#define SKT_WRITE_EVENT          2    /* Data can be sent */
#define SKT_EXCEPTION_EVENT      4    /* An exception condition */

/* JPARSE() and JBUILD() modes (13 Oct 26, data collections).  Mirrored in
   sdsys/syscom/keys.h; the values are SD's own - openQM names them only. */
#define JP_NULL                  1    /* A JSON null is read as a null string */
#define JP_UNQUOTED_NAME         2    /* Element names may be unquoted */
#define JB_INVALID               1    /* A value JSON cannot hold is saved as null */
#define JB_NULL                  2    /* A null string is saved as null */
#define JB_NUM                   4    /* A string that is a number is saved as one */
#define JB_SQUOTE_NAME           8    /* Names in single quotes */
#define JB_NOQUOTE_NAME          16   /* Names with no quotes */
#define JB_SQUOTE_VALUE          32   /* String values in single quotes */
#define JB_NOQUOTE_VALUE         64   /* String values with no quotes */
#define JB_PRETTY                128  /* SD's own: one element to a line, indented (used by CT) */

/* CSVPARSE() and CSVBUILD() modes (20 Oct 26, the CSV / JSON / XML task).  Mirrored in sdsys/syscom/keys.h; SD's own values. */
#define CSV_HEADER               1    /* First row names the columns (CSVPARSE); a header row is written (CSVBUILD) */
#define CSV_NUMBER               2    /* CSVPARSE: a field that is a number becomes one */
#define CSV_DYNAMIC              4    /* A dynamic array (rows by field mark, fields by value mark) in place of a data collection */
#define CSV_KEEPBLANK            8    /* CSVPARSE: a blank line is a row of one empty field, not skipped */
#define CSV_NOHEADER             16   /* CSVBUILD: no header row, even for rows that are named */
#define CSV_CRLF                 32   /* CSVBUILD: lines end with carriage return and line feed */
#define CSV_QUOTE2               64   /* CSVBUILD: enclose every field that is not a number (CSV.MODE 2) */
#define CSV_QUOTE3               128  /* CSVBUILD: enclose every field (CSV.MODE 3) */

/* XPARSE() and XBUILD() modes (20 Oct 26, the CSV / JSON / XML task).  Mirrored in sdsys/syscom/keys.h; SD's own values. */
#define XML_TRIM                 1    /* XPARSE: white space taken off both ends of the text of an element */
#define XML_DECL                 1    /* XBUILD: the XML declaration first */
#define XML_PRETTY               2    /* XBUILD: one element to a line, indented */
#define XML_NOCHECK              4    /* XBUILD: a prefix need not have been declared by an xmlns attribute */

/* OBJINFO() keys */
#define OI_ISOBJ      0  /* Is descriptor an object */
#define OI_CLASS      1  /* Class name */

/* FCONTROL() keys */
#define FC_SET_JNL_FNO           1    /* Set jnl_fno in file header */
#define FC_KILL_JNL              2    /* Disable journalling on open file */
#define FC_SET_AKPATH            3    /* Set akpath eleent of file header */
#define FC_NON_TXN               4    /* Set open file as non-transactional */
#define FC_SPLIT_MERGE           5    /* Force split/merge */
#define FC_NO_RESIZE             6    /* Set DHF_NO_RESIZE flag */
/* 7 is Linux's FC_SET_MODE (SET.MODE: the permission bits of a record of a directory file).  Not carried here: POSIX permission
   bits mean nothing on NTFS, and the verb hangs on the S.63 OS-access gate.  The number is left unused.                      */
#define FC_SET_SEQ_KEY           8    /* Set the next id of WRITE ... CREATING.SEQKEY (hashed files; 15 Oct 26) */
#define FC_GET_SEQ_KEY           9    /* Take the next such id (null string if the file is not a hashed file) */
#define FC_NET_ADMIN           10    /* 21 Oct 26, S.73 item 3: run a server verb on the open remote file: "operation<FM>words"; the result is what it printed */
#define FC_NET_CREATE           11    /* ... CREATE.FILE on a server, no file yet: "server<FM>words"; the file variable is any local one */

/* SD_ENCRYPT_SODIUM encryption decryption  */
#define SD_EncodeHX     201  /* encode passed string as Hex String */
#define SD_Encode64     202  /* encode as Base64 */

/* Key Codes for op_sdext     */
#define SDEXT_TestIt   1  /* Function Test */
#define SD_SALT      100  /* sd_encrypt_sodium sd_salt function */
#define SD_KEYFROMPW 101  /* sd_encrypt_sodium sd_KeyFromPW function */
/* 5 Sep 26 Windows port - SD_EUID_SET (102) and SD_EUID_RESTORE (103) were
   defined here and implemented in sdext_eguid.c.  Removed with that file:
   PRE_RELEASE_FIXES 168.  The numbers are deliberately left unreused, so an
   old catalogued object calling one gets the unknown-key response rather than
   a different function.  SYS$UNX_EUID (system(28)) is a DIFFERENT thing and
   still exists - see syscom/KEYS.H. */

/* 19 Aug 26 Windows port - SCRAM-SHA-256 primitives for the API login
   exchange.  These must stay in step with the $defines of the same names in
   sdsys/syscom/KEYS.H, which is the BASIC half of the same table - they are
   two files, and nothing checks that they agree.  All six take and return
   base64.  docs/SCRAM_AUTH.md */
#define SD_SHA256       104  /* sd_scram sha256, 1 arg */
#define SD_HMACSHA256   105  /* sd_scram hmac-sha256: base64 key, TEXT msg */
#define SD_PBKDF2       106  /* sd_scram pbkdf2, 4 args: pw, salt, iter, len */
#define SD_RANDBYTES    107  /* sd_scram random bytes, 1 arg: count */
#define SD_XORBYTES     108  /* sd_scram xor, 2 args, equal lengths */
#define SD_CTEQUAL      109  /* sd_scram constant-time compare, 2 args */
/* 15 Sep 26 Windows port - S.19/RELEASE_1.1 41.  The SCRAM c= value this API
   session must carry: base64("p=tls-exporter,," + RFC 9266 binding), or ""
   when the session is not TLS (a local pipe connection).  Same number as
   Linux (S.19) so the two ports' catalogued objects agree.  No arguments. */
#define SD_TLS_CBIND    110  /* sd_tlssrv channel binding, 0 args */
/* 20 Oct 26 Windows port - from Linux 00a5888 (18 Oct 26), encryption layer 3.  The process-held key ring of the XE conversion
   (sd_keyring.c).  Same number as Linux (120).
   Args: the operation in lower case, then "set": name, base64 key (answers the key id as 8 hex digits); "clear": name or * for all
   (answers how many keys went); "list": none (answers one field per key: name, key id and 1 if it is the one new values are
   encrypted with, value-mark separated).  Mirrored in sdsys/syscom/keys.h. */
#define SD_KEYRING      120  /* sd_keyring key ring: set, clear, list */
/* 17 Oct 26 dm - S.65 slice 2b (Windows port 25 Oct 26: the same number).  Is a path a file or directory only the running
   user can touch (on Windows: not a link, owned by the running user, and no ACE for anyone but that user, SYSTEM and Administrators,
   a file's parent directory too)?
   Args: path, FILE or DIR.  Answers "1" or "0"; every failure is "0".  Mirrored
   in sdsys/syscom/keys.h. */
#define SD_FILE_PRIVATE 111  /* op_sdext private-file test, 2 args: path, FILE|DIR */
/* 9 Nov 26 Windows port - from Linux debd0698 / S.88: the running user's home (AppData\Local here) and a trusted directory below it,
   made private when missing (win32tls.c win32_user_home()).  Arg: a relative path, '' for the home.  Answers the path or ''.  Mirrored
   in sdsys/syscom/keys.h. */
#define SD_USER_HOME    112  /* op_sdext the user's home (+ a trusted directory below it), 1 arg: relative path */

/* embedded python  */
/* py  object types */
#define  SD_Obj_Unkn         0  /* Unknown python object type */
#define  SD_Obj_Str          1  /* String (Unicode) python object type */
#define  SD_Obj_List         2  /* List python object type */
#define  SD_Obj_Dict         3  /* Dictionary  python object type */
#define  SD_Obj_Long         4  /* Long (int)  python object type */
#define  SD_Obj_Float        5  /* Float (floating point)  python object type */


#define  SD_PyInit        2000  /* initialize the python interpreter   */
#define  SD_PyFinal       2001  /* Finalize the python interpreter   */
#define  SD_IsPyInit      2002  /* Is python interpreter initialized   */
#define  SD_PyRunStr      2010  /* Take the string in qmBasic variable VAL and run in python interpreter   */
#define  SD_PyRunFile     2011  /* Take the file and path defined in qmBasic variable VAL and run in python interpreter   */
#define  SD_PyGetAtt      2100  /* Return the (string) value of python attribute defined in qmBasic variable VAL   */

#define  SD_PyDictCrte    2200  /* Creaete new dictionary for sd */
#define  SD_PyDictClr     2201  /* Clear  dictionary Keys and Values, (Name remains in global dictionary) for sd */
#define  SD_PyDictVset    2202  /* set dictionary key : value    */
#define  SD_PyDictVget    2203  /* get value of dictionary item key   */
#define  SD_PyDictIDel    2204  /* delete item (key / value) from dictionary */
#define  SD_PyDictKeys    2205  /* get dictionay keys as fld mrk  separated string */
#define  SD_PyDictValues  2206  /* get dictionay values as fld mrk separated string */

#define SD_PYStrSet       2210  /* create and or set string */
#define SD_PYStrGet       2211  /* Get string */

#define SD_PYDelObj       2215  /* Delete Python Object */
#define SD_PyObjLen       2216  /* get object length (return SD_INT_OVERFLW  err overflow > 32bits)*/
#define SD_PyObjType      2217  /* get object type*/

/* 12 Sep 26 Windows port - UNCOMMENTED.  It was commented out with its number
   already reserved, which is why the removed API could append to a list, clear
   one and read one but could only CREATE one by running a script that said
   "x = []".  PROJECT_STATUS.md 5.27 fills the gap at the number that was kept
   for it rather than inventing a new one. */
#define SD_PyListCrte     2220  /* create list object */
#define SD_PyListGet      2221  /* get list items as fld mrk separated string */
#define SD_PyListAppd     2222  /* append object to list     */
#define SD_PyListClr      2223  /* clear list object   */
/* END-CODE */
