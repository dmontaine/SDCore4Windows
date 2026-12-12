/* OP_KERNEL.C
 * Kernel opcodes.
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
 * START-HISTORY:
 * 11 Dec 26 Windows port - RELEASE_1.1 469: op_phantom()'s child says why it does not leave the console itself (the exec undoes
 *           it); the phantom does, in sd.c (phantom_leave_console(), win32vt.c).
 * 03 Dec 26 Windows port - RELEASE_1.1 431: K_API_LISTEN (89), the running SD's API listener (sdwind reopens it).
 * 02 Dec 26 Windows port - RELEASE_1.1 424 (P2): K_RUNIN_DEBUG 'O' names the command (run or debug) and takes record ids for the file
 *           and the program; 'X' answers the child's exit code.
 * 02 Dec 26 Windows port - RELEASE_1.1 424 (spec draft 3, P1): phantom_account_import() and K_PHANTOM_ACCOUNT (87): a phantom enters the account
 *           its parent stood in (LOGIN), not its user's own.
 * 21 Nov 26 Windows port - RELEASE_1.1 379 (Linux sd-elevate cred-own): K_CRED_OWN (86), the session's own SD password through the
 *           SD service (win32credown.c; cred_own_key()).
 * 18 Nov 26 Windows port - RELEASE_1.1 344, from Linux 02507803 (S.264): K_OWN_ADDR (176), is an address one of this machine's own (sd_ownaddr.c).
 * 18 Nov 26 Windows port - the owner: LOGTO back into SDSYS as on Linux - K_OS_SDSYS_USER also answers 1 for a process LOGIN or CPROC
 *           granted USR_ADMIN (sdsys_entered, kept across LOGTO), not only for the desktop sign-in.
 * 18 Nov 26 Windows port - RELEASE_1.1 339 (Linux S.267): K_SDSYS_LOCAL (175), SDSYS reached from this computer by a listed user (win32localsdsys.c).
 * 17 Nov 26 Windows port - four-version audit round 3 (P-4609): case K_SH / K_OS_EXEC sit after K_MAXMIN_POS_SET, as Linux's (layout only).
 * 17 Nov 26 Windows port - from Linux 1557e270 (S.62 P-4608): a phantom child that cannot start writes "phantom: cannot start a phantom
 *           from <path> - <reason>" (or why there is no path) to the error log and ends; it called k_error(), whose longjmp() left the
 *           child running as a second copy of the session.
 * 17 Nov 26 Windows port - four-version audit round 1, second pass (P-1969): the K_OS_ADMINISTRATOR case is gone with the key (keys.h).
 * 17 Nov 26 Windows port - four-version audit round 1 (P-3088, P-3089, P-3090): op_login() discards its arguments unread, as Linux's
 *           does; the password was copied to a stack buffer and never wiped.  (P-3087) K_SHOW_SAFE before K_AI_*, as Linux orders them.
 * 16 Nov 26 Windows port - RELEASE_1.1 331 (Linux S.256): K_API_PREAUTH gives a third field, whether a pre-authenticated session's own token is
 *           elevated, so APISRVR can make an SDSYS session admitted by its remote door the administrator.
 * 15 Nov 26 Windows port - from Linux d15ace15 (S.242 stage 3, RELEASE_1.1 299): K_XFER (173), the file transfer slot and server (sd_sftp.c k_xfer()).
 * 14 Nov 26 Windows port - from Linux e99979d6 (S.241, RELEASE_1.1 284): a phantom gives back a pipe its session held on fds 0-2.
 * 14 Nov 26 Windows port - from Linux 64561d81 (S.230, RELEASE_1.1 286): a phantom's failed daemon() is logged.
 * 13 Nov 26 Windows port - K_RUNIN_CHILD (84) and K_RUNIN_DEBUG (85): run.in WITH debug (RELEASE_1.1 253(b)), Windows only - the child's
 *           account and store, and the SDSYS session's end of the run (runin_debug_key: ask the SD service, relay the screen and keys).
 * 13 Nov 26 Windows port - from Linux 7f7a4fd4 (RELEASE_1.1 182): K_LOCK_TRACE (115), LOCK.TRACER; the file is made by
 *           win32_locktrace_create() for SYSTEM and Administrators only, since the SD service is its one writer (RELEASE_1.1 247).
 * 13 Nov 26 Windows port - from Linux b1d496df (RELEASE_1.1 246): K_AI_START, POLL, CANCEL and STATUS (160-163) go to k_ai() (op_ai.c, its
 *           transport win32ai.c), as Linux's do; the "nohelper" stubs of 10 Nov are gone with the AI helper they stood in for.
 * 12 Nov 26 Windows port - from Linux S.8 (RELEASE_1.1 240 e): K_INTERNAL is set only by a program flagged HDR_INTERNAL; a read (-1) is unchanged.
 * 10 Nov 26 Windows port - from Linux d35f5e31 / d8dbde84 (S.88): K_SHOW_SAFE (151), another session's text made safe to print by the kernel's
 *           one rule (show_ts_safe()); kernel(K$AUTOLOGOUT, -2) returns the inactivity clock (keyin_idle_ms()).  And K_AI_START, POLL, CANCEL
 *           and STATUS (160-163) answered as Linux's op_ai.c answers with no helper running: no AI helper here yet (RELEASE_1.1 173).
 * 8 Nov 26 Windows port - from Linux 2eddc5ed (S.87 batch 16): K_KEEP_SELECT (107) is gone with the KEEP.SELECT statement and OPTION CLEAR.SELECT; the
 *           number stays reserved.
 * 28 Oct 26 Windows port - from Linux ec8459b - W.11 F10: K_PHANTOM_NONCE (144), the secret a phantom() hands the new process in its environment (SD_PHANTOM_NONCE) so that the
 *               start-up records PHANTOM leaves in $ipc can be shown to come from the process that started it; phantom_nonce_import() takes
 *               it out of the environment as the phantom starts.
 * 25 Oct 26 Windows port - from Linux fc4030a (S.66): K_SHARED_READ and K_SHARED_WRITE (the shared-account gates, set from $internal only), K_SHARED_REF
 *               (the acceptance test for an F-pointer into the shared account) and K_SHARED_ONCE (the audit line once per name); K_EDIT_KIND answers
 *               the REFUSING kind, 4 for shared.write (edit_refusal_for_name); K_EDIT_OK includes the shared.write rule.
 * 23 Oct 26 Windows port - from Linux b6186cc (17 Oct 26) S.64 part 2: K_EDIT_OS_OK asks edit_os_path_refusal() with the target's own name counted when it is a
 *               directory or anything but a plain file (edit_leaf_counts); K_EDIT_KIND and K_EDIT_OK answer EDIT_PROG for the private catalogue directory.
 * 20 Oct 26 Windows port - from Linux 00a5888 (18 Oct 26), encryption layer 3: K_SET_ACCOUNT (the account the session is in, set at sign-on,
 *               API sign-on and LOGTO either way) also empties the key ring of the XE conversion (kr_wipe, sd_keyring.c).  Linux does it in
 *               its K_NET set; this port has no K_NET (S.65), and K_SET_ACCOUNT is called at the same four places.
 * 18 Oct 26 Windows port - from Linux 7f7a4fd (16 Oct 26): K_PHANTOM_USER: PHANTOM USER n takes the user number n from those PHANTOMS keeps (QM4 gaps).
 * 17 Oct 26 Windows port - from Linux 9d6f407 - S.65 slice 1: K_NET (the per-account NET gate for SDNet remote files, set from $internal only; does nothing yet).
 * 17 Oct 26 Windows port - from Linux 9d6f407 - S.64 part 2: K_EDIT_OS_OK asks edit_os_path_refusal() with the target's own name counted when it is a directory or
 * 18 Oct 26 Windows port - from Linux ee56aba - S.65: setting K_NET from a $internal program (sign-on, the API server, LOGTO going in and coming back) calls net_close_all():
 * 18 Oct 26 Windows port - from Linux 5315c65 - S.65 slice 3e: K_EDIT_OK and K_EDIT_KIND accept the FILE VARIABLE of a file on another SD server (its edit kind was set at open from
 * 24 Oct 26 Windows port - from Linux 2a68b2f - W.11 F9: the privilege keys (administrator, SH, OS.EXEC, SD.ACCOUNTS, the edit, NET and shared gates) set and answer process-private
 *               words (SET_MY_PRIV, MY_PRIV, SET_MY_GATE, MY_GATE: sysseg.h), not the user table entry; paths are under sd_sysdir().
 * 19 Oct 26 Windows port - from Linux 2a68b2f - S.67 stage 1: K_MASTERS (150), the master files: one request string in, one answer string out (masters.c masters_request).
 * 18 Oct 26 Windows port - from Linux 2a68b2f - S.66: K_SHARED_READ and K_SHARED_WRITE (the shared-account gates, set from $internal only), K_SHARED_REF (the acceptance test for an
 *               F-pointer into the shared account) and K_SHARED_ONCE (the audit line once per name); K_EDIT_KIND answers the REFUSING kind, 4 for
 *               shared.write (edit_refusal_for_name); K_EDIT_OK includes the shared.write rule.
 * 18 Oct 26 Windows port - from Linux 2a68b2f - Encryption layer 3: the K_NET set that ends an account scope (sign-on, API sign-on, LOGTO) also empties the key ring of the XE
 *               conversion (kr_wipe, sd_keyring.c).
 *               the remote file's name; any other file variable is refused, the administrator excepted); kernel(K_NET, -2) from a $internal program
 *               sends the queued closes of remote files (net_flush_closes).
 * 18 Oct 26 Windows port - from Linux 5315c65 - S.65: setting K_NET from a $internal program (sign-on, the API server, LOGTO going in and coming back) calls net_close_all():
 *               the remote files and connections of the account scope that ended are dropped.
 * 17 Oct 26 Windows port - from Linux ee56aba - S.65 slice 1: K_NET (the per-account NET gate for SDNet remote files, set from $internal only; does nothing yet).
 * 17 Oct 26 Windows port - from Linux ee56aba - S.64 part 2: K_EDIT_OS_OK asks edit_os_path_refusal() with the target's own name counted when it is a directory or
 *               anything but a plain file (edit_leaf_counts: !OSCOPY / !IOSCOPY can copy INTO a program file or the private
 *               catalogue); K_EDIT_KIND and K_EDIT_OK answer EDIT_PROG for the private catalogue directory (edit_kind_of_path).
 * 17 Oct 26 dm  S.64: K_VOC_EDIT, K_BP_EDIT, K_DICT_EDIT (the edit gates, set from $internal only), K_EDIT_OK and K_EDIT_KIND (a $internal
 *               program asks whether the session may save a change to an open file) and K_EDIT_OS_OK (the same for an OS pathname).
 * 16 Oct 26 dm  K_PHANTOM_USER: PHANTOM USER n takes the user number n from those PHANTOMS keeps (QM4 gaps).
 * 31 Dec 23 SD launch - prior history suppressed
 * 28 Jul 24 mab remove op_cnctport() / CONNECT.PORT not supported
 * 17 Aug 26 Windows port - K_SET_USERNAME added, gated on HDR_INTERNAL;
 *           op_login() fails closed now that login_user() is gone.
 * 29 Aug 26 Windows port - K_OS_ADMINISTRATOR added, with kernel.c's
 *           CN_SOCKET guard.  PRE_RELEASE_FIXES 56.
 * 05 Sep 26 Windows port - K_INTERACTIVE added.  How the session ARRIVED,
 *           where the two above ask who and what.  PRE_RELEASE_FIXES 167.
 * 10 Nov 26 Windows port - from Linux 5162a5d1 (S.102 stage 3), carry area 14: K_JOB_MARK, on the process token and an
 *           administrator-only definition in place of Linux's cgroup (sd_jobmark.c, win32jobmark.c).
 * END-HISTORY
 *
 * START-DESCRIPTION:
 *
 * END-DESCRIPTION
 *
 * START-CODE
 */

#include <time.h>
#include <unistd.h>
#include "sd.h"
#include "revstamp.h"
#include "header.h"
#include "tio.h"
#include "debug.h"
#include "keys.h"
#include "syscom.h"
#include "config.h"
#include "options.h"
#include "dh_int.h"
#include "locks.h"
/* 23 Aug 26 Windows port - K_ASSUME_USER, PROJECT_STATUS.md 7 step 14. */
#include "win32s4u.h"
/* 17 Sep 26 Windows port - K_HANDOFF, RELEASE_1.1 55.  Neither header brings
   windows.h in: win32session.h declares the spawn with a void*, and sd_tls.h
   is careful to carry no Windows type (its own note says why). */
#include "win32session.h"
#include "win32group.h"   /* K_GROUP_MEMBER's live SAM query */
#include "sd_tls.h"
#include "sd_jobmark.h"   /* 10 Nov 26 Windows port - K_JOB_MARK (Linux S.102 stage 3, carry area 14) */
#include "win32auditpipe.h" /* 13 Nov 26 Windows port - K_LOCK_TRACE's file (RELEASE_1.1 182); no Windows type */
#include "win32runin.h"     /* 13 Nov 26 Windows port - K_RUNIN_CHILD, K_RUNIN_DEBUG (RELEASE_1.1 253(b)); no Windows type */
#include "win32credown.h"   /* 21 Nov 26 Windows port - K_CRED_OWN (RELEASE_1.1 379); no Windows type */
#include "win32owner.h"     /* 02 Dec 26 Windows port - K_ACCOUNT_OWNER (RELEASE_1.1 422); no Windows type */
#include "win32localsdsys.h" /* 18 Nov 26 Windows port - K_SDSYS_LOCAL (RELEASE_1.1 339); no Windows type */
#include "sd_ownaddr.h"      /* 18 Nov 26 Windows port - K_OWN_ADDR (RELEASE_1.1 344, Linux S.264) */

/* 18 Nov 26 Windows port - RELEASE_1.1 339: the reason word of the last '' or 0 that K_SDSYS_LOCAL answered, for the audit line. */
static const char* sd_local_why = "list-empty";
#include "sd_sftp.h"        /* 15 Nov 26 Windows port - K_XFER (Linux d15ace15, S.242 stage 3, RELEASE_1.1 299) */
#include <sys/time.h>

#include <syslog.h>

void kr_wipe(void); /* sd_keyring.c: empty the key ring of the XE conversion */

extern int txn_nondurable; /* txn.c: the next COMMIT is non-durable (K_NON_DURABLE_TXN) */

#include <sys/wait.h>
/* 16 Aug 26 Windows port - cygwin_conv_path(), for K_WINPATH.  sysseg.c
   includes this too, for CW_CYGWIN_PID_TO_WINPID.                        */
#include <sys/cygwin.h>

Public bool case_sensitive;

/* 03 Sep 26 Windows port - IsAdmin()'s ad-hoc declaration is gone; it and
   IsElevated() are in linuxlb.h now, which sd.h already includes.  They took a
   signature change for PRE_RELEASE_FIXES.md 96 and three private copies of a
   prototype are three places for one to be missed.                         */
bool recover_users(void);
bool pid_is_alive(int pid);
void set_date(int32_t);

#define INPUT_FILL_MAX 3
Private char input_fill[INPUT_FILL_MAX + 1] = ""; /* K_INPUT_FILL_SET / _GET (sheet item 389) */
Private int16_t phantom_requested_user = 0;           /* PHANTOM USER n (16 Oct 26): the user number the next phantom() is to take, 0 for any */

/* 26 Oct 26 dm - W.11 F10.  The secret a phantom() gives the process it starts: 16 to 64 characters of the base64 alphabet, made by the PHANTOM
   verb (SDEXT SD_RANDBYTES) and staged with K_PHANTOM_NONCE 'S'.  It travels in the new process's ENVIRONMENT, which only that operating-system
   user (and root) can read; it is not stored in $ipc or in the shared segment.  phantom_nonce_next is the one for the next phantom() and is
   cleared by it; phantom_nonce_mine is the one THIS process was started with (a phantom only), answered by K_PHANTOM_NONCE 'G'.             */
#define PHANTOM_NONCE_MIN 16
#define PHANTOM_NONCE_MAX 64
#define PHANTOM_NONCE_ENV "SD_PHANTOM_NONCE"
Private char phantom_nonce_next[PHANTOM_NONCE_MAX + 1] = "";
Private char phantom_nonce_mine[PHANTOM_NONCE_MAX + 1] = "";

Private bool phantom_nonce_valid(const char *t) {
  size_t len = strlen(t);
  size_t k;
  char c;

  if ((len < PHANTOM_NONCE_MIN) || (len > PHANTOM_NONCE_MAX))
    return FALSE;
  for (k = 0; k < len; k++) {
    c = t[k];
    if (!(((c >= 'A') && (c <= 'Z')) || ((c >= 'a') && (c <= 'z')) || ((c >= '0') && (c <= '9')) || (c == '+') || (c == '/') || (c == '='))) {
      return FALSE;
    }
  }
  return TRUE;
}

/* phantom_nonce_import()  -  a phantom's first act (kernel.c): take the secret out of the environment, so that nothing it runs inherits it */

void phantom_nonce_import(void) {
  const char *p;

  phantom_nonce_mine[0] = '\0';
  if ((p = getenv(PHANTOM_NONCE_ENV)) != NULL) {
    if (phantom_nonce_valid(p))
      strcpy(phantom_nonce_mine, p);
    /* 26 Oct 26 (review of F10): unsetenv() drops only the pointer; the string itself stays in the stack area that /proc/<pid>/environ shows to the
       same user and to root for the life of the phantom, so it is wiped in place first */
    memset((char *)p, 0, strlen(p));
    unsetenv(PHANTOM_NONCE_ENV);
  }
}

/* phantom_account_import()  -  a phantom's account (kernel.c, as it claims its cell): 02 Dec 26 Windows port, RELEASE_1.1 424 (spec draft 3,
   P1).  op_phantom() copied the parent's account into the cell under SHORT_CODE before the child existed; it is kept here, before LOGIN
   can set the cell's account, and answered by K_PHANTOM_ACCOUNT ("" for any other process).  Nothing a caller passes counts.          */

Private char phantom_parent_account[MAX_ACCOUNT_NAME_LEN + 1] = "";

void phantom_account_import(USER_ENTRY *uptr) {
  phantom_parent_account[0] = '\0';
  if ((uptr != NULL) && (strlen((char *)(uptr->account)) <= MAX_ACCOUNT_NAME_LEN))
    strcpy(phantom_parent_account, (char *)(uptr->account));
}

/* phantom_child_environment()  -  op_phantom(): a copy of this process's environment for the new process to be started with.  Any
   SD_PHANTOM_NONCE already in it is left out; a non-empty nonce is added, as SD_PHANTOM_NONCE=<nonce> in BUF.  Answers a malloc'd array
   (its strings are this process's own and BUF), or NULL if it could not be made.                                                      */

extern char **environ;

Private char **phantom_child_environment(const char *nonce, char *buf, size_t bufsz) {
  size_t count = 0;
  size_t k;
  size_t m = 0;
  char **env;

  while ((environ != NULL) && (environ[count] != NULL))
    count++;
  if ((env = (char **)malloc((count + 2) * sizeof(char *))) == NULL)
    return NULL;
  for (k = 0; k < count; k++) {
    /* sizeof the name is its length and the NUL, which is the length of "NAME=" */
    if (strncmp(environ[k], PHANTOM_NONCE_ENV "=", sizeof(PHANTOM_NONCE_ENV)) != 0)
      env[m++] = environ[k];
  }
  if (nonce[0] != '\0') {
    snprintf(buf, bufsz, "%s=%s", PHANTOM_NONCE_ENV, nonce);
    env[m++] = buf;
  }
  env[m] = NULL;
  return env;
}
Private char input_null_char = '\0';               /* INPUTNULL (sheet item 408): '\0' for none */
/* 18 Nov 26 Windows port - the owner, 18 Nov: "if sdsys logs into another account it needs to be able to log back into sdsys as on linux".
   1 once an $internal program (LOGIN or CPROC, on entry to SDSYS) has granted USR_ADMIN in this process; never cleared, so it holds after
   any number of LOGTOs - what Linux's K$ADMINISTRATOR, kept across LOGTO there, says (ours is cleared on the way out of SDSYS).
   K_OS_SDSYS_USER answers 1 for it.  No BASIC can set it: the grant is $internal only. */
Private int sdsys_entered = 0;
Private char *reset_all_command = NULL;            /* LOGTO ... RESET ALL (item 30): the command the bottom command processor is to run */
Private bool run_exe(char *exe_name, char *cmd_line);

/* ======================================================================
   op_kernel()  -  KERNEL()  -  Miscellaneous kernel functions            */

/* ======================================================================
   cred_own_key()  -  K_CRED_OWN, this session's own SD password through the SD service  (21 Nov 26 Windows port - RELEASE_1.1 379)

   Linux's MODIFY.PASSWORD runs "sudo sd-elevate cred-own" for a person who is not the administrator; this is that call, over
   win32credown.c's pipe instead of a command line, so the stored keys go from this process's memory to the service and nowhere
   else.  Only a $internal program may ask (MODIFY.PASSWORD).  The argument is the mode, then its lines, field mark separated; a
   line may hold no CR or LF.  The service names the account from this process's token; nothing here does.  The buffers that held
   the keys are wiped before returning.                                                                                      */

Private void cred_own_wipe(char *p, size_t n) {
  volatile char *v = p;

  while (n-- > 0)
    *(v++) = '\0';
}

Private void cred_own_key(DESCRIPTOR *descr, DESCRIPTOR *result) {
  char arg[CREDOWN_REQUEST_MAX + 1];
  char req[CREDOWN_REQUEST_MAX + 32];
  char ans[CREDOWN_ANSWER_MAX];
  char out[CREDOWN_ANSWER_MAX + 8];
  size_t used;
  char *p;

  if (!(process.program.flags & HDR_INTERNAL)) {
    k_put_c_string("ER" FIELD_MARK_STRING "only MODIFY.PASSWORD may ask the SD service for a password change", result);
    return;
  }
  if (k_get_c_string(descr, arg, sizeof(arg) - 1) < 1) {
    cred_own_wipe(arg, sizeof(arg));
    k_put_c_string("ER" FIELD_MARK_STRING "the request is empty or too long", result);
    return;
  }

  used = (size_t)snprintf(req, sizeof(req), "%s", CREDOWN_MAGIC);
  for (p = arg; (*p != '\0') && (used + 6 < sizeof(req)); p++) {
    if ((*p == '\n') || (*p == '\r')) {
      cred_own_wipe(arg, sizeof(arg));
      cred_own_wipe(req, sizeof(req));
      k_put_c_string("ER" FIELD_MARK_STRING "a line of the request holds a line break", result);
      return;
    }
    req[used++] = (*p == FIELD_MARK) ? '\n' : *p;
  }
  cred_own_wipe(arg, sizeof(arg));
  if (*p != '\0') {
    cred_own_wipe(req, sizeof(req));
    k_put_c_string("ER" FIELD_MARK_STRING "the request is too long", result);
    return;
  }
  memcpy(req + used, "\nEND\n", 6); /* with its terminator */

  if (win32_credown_ask(req, ans, sizeof(ans)) == 0) {
    if (strncmp(ans, "OK ", 3) == 0)
      snprintf(out, sizeof(out), "OK%c%s", FIELD_MARK, ans + 3);
    else
      snprintf(out, sizeof(out), "ER%c%s", FIELD_MARK, (strncmp(ans, "ER ", 3) == 0) ? ans + 3 : ans);
  } else {
    snprintf(out, sizeof(out), "ER%c%s", FIELD_MARK, ans);
  }
  cred_own_wipe(req, sizeof(req));
  k_put_c_string(out, result);
}

/* ======================================================================
   runin_debug_key()  -  K_RUNIN_DEBUG, the SDSYS session's end of run.in's debug  (13 Nov 26 Windows port - RELEASE_1.1 253(b))

   WHO MAY.  A $internal program, in a session holding the administrator flag, that is not itself a run.in child and not an API
   session.  The SD service asks the same of the token again (an elevated administrator), so this is the first of two locks.

   WHAT IS BELIEVED OF THE CHILD: NOTHING BUT BYTES.  "P" copies what the child wrote to this terminal as it came - the same bytes
   the program would have written to the administrator's terminal on Linux, where it runs in his session - and this keyboard to
   the child.  Nothing the child sends is a name this process opens.  Keys are relayed only from a terminal (a session reading a
   script has no keyboard to give).                                                                                            */

#define RUNIN_PUMP_MAX_MS 2000

Private int64 runin_now_ms(void) {
  struct timeval tv;

  gettimeofday(&tv, NULL);
  return (((int64)tv.tv_sec) * 1000) + (tv.tv_usec / 1000);
}

Private void runin_show(char *buf, int n) {
  switch (connection_type) {
    case CN_CONSOLE:
      write_console(buf, n);
      break;
    case CN_SOCKET:
    case CN_PORT:
      write_socket(buf, n, TRUE);
      break;
    default:
      fwrite(buf, 1, n, stdout);
      fflush(stdout);
      break;
  }
}

Private void runin_debug_key(DESCRIPTOR *descr, DESCRIPTOR *result) {
  char arg[(MAX_PATHNAME_LEN * 2) + 1];
  char req[RUNIN_LINE_MAX + 1];
  char ans[RUNIN_LINE_MAX + 1];
  char out[RUNIN_LINE_MAX + 8];
  char buf[4096];
  char keys[64];
  char *f[8];
  char *p;
  int nf;
  int n;
  int kn;
  int ms;
  int cols;
  int rows;
  bool kb;
  int64 until;

  result->data.value = -1;
  if (k_get_c_string(descr, arg, sizeof(arg) - 1) < 1)
    return;

  /* The fields: the action, then its arguments, field mark separated. */
  nf = 0;
  for (p = arg; (p != NULL) && (nf < 8); nf++) {
    f[nf] = p;
    if ((p = strchr(p, FIELD_MARK)) != NULL)
      *(p++) = '\0';
  }

  if (!(process.program.flags & HDR_INTERNAL) || !MY_PRIV(USR_ADMIN) || (runin_account != NULL) ||
      (connection_type == CN_SOCKET) || is_sdApiSrvr || is_phantom) {
    if (f[0][0] == 'O')
      k_put_c_string("ER" FIELD_MARK_STRING "only the administrator's own session may debug a program in another account", result);
    return;
  }

  switch (f[0][0]) {
    /* 2 Dec 26 Windows port - RELEASE_1.1 424 (P2): "O" <FM> run|debug <FM> account <FM> file <FM> program <FM> term <FM>
       cols <FM> rows; the file and the program are record ids (runin_id_word). */
    case 'O':
      if ((nf != 8) || !runin_cmd_word(f[1]) || !runin_plain_word(f[2], RUNIN_WORD_MAX) || !runin_id_word(f[3], RUNIN_WORD_MAX) ||
          !runin_id_word(f[4], RUNIN_WORD_MAX) || !runin_term_word(f[5]) ||
          ((cols = runin_size(f[6], RUNIN_MIN_COLS)) == 0) || ((rows = runin_size(f[7], RUNIN_MIN_ROWS)) == 0)) {
        k_put_c_string("ER" FIELD_MARK_STRING "the request is not command, account, file, program, terminal and size", result);
        return;
      }
      snprintf(req, sizeof(req), "%s%s\t%s\t%s\t%s\t%s\t%d\t%d\n", RUNIN_MAGIC, f[1], f[2], f[3], f[4], f[5], cols, rows);
      if (win32_runin_open(req, ans, sizeof(ans)) == 0) {
        /* "<pid>\t<store>" */
        if ((p = strchr(ans, '\t')) != NULL)
          *p = FIELD_MARK;
        snprintf(out, sizeof(out), "OK%c%s", FIELD_MARK, ans);
      } else {
        snprintf(out, sizeof(out), "ER%c%s", FIELD_MARK, ans);
      }
      k_put_c_string(out, result);
      break;

    case 'P':
      if (!win32_runin_is_open())
        return; /* -1 */
      ms = (nf > 1) ? atoi(f[1]) : 0;
      if (ms < 0)
        ms = 0;
      if (ms > RUNIN_PUMP_MAX_MS)
        ms = RUNIN_PUMP_MAX_MS;
      kb = (my_uptr != NULL) && (my_uptr->ttyname[0] != '\0');
      until = runin_now_ms() + ms;
      for (;;) {
        n = win32_runin_read(buf, sizeof(buf));
        if (n < 0) {
          result->data.value = 1; /* the child has ended and its last screen has been shown */
          return;
        }
        if (n > 0)
          runin_show(buf, n);

        kn = 0;
        if (kb) {
          while ((kn < (int)sizeof(keys) - 1) && keyready())
            keys[kn++] = (char)keyin(0);
        }
        if (break_pending) {
          break_pending = FALSE;
          keys[kn++] = tio.break_char; /* the break key, which the child's input takes as its own */
        }
        if ((kn > 0) && (win32_runin_write(keys, kn) != 0)) {
          result->data.value = 1;
          return;
        }

        if ((my_uptr != NULL) && my_uptr->events)
          process_events();
        if ((k_exit_cause & K_INTERRUPT) || (runin_now_ms() >= until))
          break;
        if ((n == 0) && (kn == 0))
          usleep(15000);
      }
      result->data.value = 0;
      break;

    /* 2 Dec 26 (P2): the child's exit code once the run has ended, -1 when it is not known.  Asked before 'C'. */
    case 'X':
      result->data.value = win32_runin_exit_code();
      break;

    case 'C':
      win32_runin_close();
      result->data.value = 1;
      break;
  }
}

void op_kernel() {
  /* Stack:

     |================================|=============================|
     |            BEFORE              |           AFTER             |
     |================================|=============================|
 top |  Qualifier                     |  Result                     |
     |--------------------------------|-----------------------------|
     |  Action key                    |                             |
     |================================|=============================|
     
   Keys:
     K$INTERNAL           Set or clear internal mode
     K$INTERNAL.QUERY     Query internal mode
     K$PAGINATE           Test or modify pagination flag
     K$FLAGS              Test/return program header flags
     K$DATE.FORMAT        European date format?
     K$CRTWIDE            Return display width
     K$CRTHIGH            Return display lines per page
     K$SET.DATE           Set current date
     K$IS.PHANTOM         Is this a phantom process
     K$TERM.TYPE          Terminal type name
     K$USERNAME           User name
     K$WINSIZE            The terminal's size as the kernel last read it from the tty
     K$DATE.CONV          Set default date conversion
     K$PPID               Get parent process id
     K$USERS              Get user list
     K$INIPATH            Get ini file pathname
     K$FORCED.ACCOUNT     Force entry to named account unless set in $LOGINS
     K$SDNET              Get/set SDNet status flag
     K$CPROC.LEVEL        Get/set command processor level
     K$SUPPRESS.COMO      Supress/resume como file output
     K$ADMINISTRATOR      Get/set administrator rights
     K$SECURE             Secure system?
     K$GET.OPTIONS        Get options flags
     K$SET.OPTIONS        Set options flags
     K$PRIVATE.CATALOGUE  Set private catalogue pathname
     K$CLEANUP            Clean up defunct users
     K$COMMAND.OPTIONS    Get command line option flags
     K$CASE.SENSITIVE     REMOVE.TOKEN() cases sensitivity
     (38 retired - was K$SET.LANGUAGE; SD is English only)
     K$COLLATION          Set/clear sort collation data
     K$GET.SDNET.CONNECTIONS  Get details of open SDNet connections
     K$INVALIDATE.OBJECT  Invalidate object cache
     K$MESSAGE            Enable/disable message reception
     K$SET.EXIT.CAUSE     Set k_exit_cause
     K$COLLATION.NAME     Set primary collation map name
     K$AK.COLLATION       Select AK collation map
     K$EXIT.STATUS        Set exit status
     K$AUTOLOGOUT         Set/retrieve autologout period (-1 reads it; -2 reads the inactivity clock in ms)
     K$MAP.DIR.IDS        Enable/disable dir file id mapping
     K$AUDIT              Append a record to the audit trail
 */

  DESCRIPTOR *descr;
  int action;
  DESCRIPTOR result;
  int32_t n;
  char s[(MAX_PATHNAME_LEN * 2) + 1];
  int16_t i;
  int16_t j;
  char *p;
  int32_t *q;
  USER_ENTRY *uptr;
  STRING_CHUNK *str;

  InitDescr(&result, INTEGER);
  result.data.value = 0;

  descr = e_stack - 2;
  GetInt(descr);
  action = descr->data.value;

  descr = e_stack - 1;
  k_get_value(descr);

  switch (action) {
    case K_INTERNAL:
      /* 12 Nov 26 Windows port - from Linux's S.8 (14 Sep 26; RELEASE_1.1 240 e).  Setting was unguarded.  KERNEL compiles only in internal
         mode, so this was reachable only from $internal code already; the guard makes that the rule rather than a consequence of BCOMP.
         No shipped BASIC sets it (every caller passes -1); sd -internal sets it in C (sd.c).  A refused attempt is not an error and
         changes nothing, as for K_ADMINISTRATOR. */
      GetInt(descr);
      if (descr->data.value < 0)
        result.data.value = internal_mode;
      else if (process.program.flags & HDR_INTERNAL)
        internal_mode = (descr->data.value != 0);

      break;

/* 20240219 mab always run in secure mode */
    case K_SECURE:
      GetInt(descr);
      if (descr->data.value < 0) {
//        if (is_nt)
          result.data.value = TRUE;
//        else
//          result.data.value = ((sysseg->flags & SSF_SECURE) != 0);
//      } else {
//        if (descr->data.value)
//          sysseg->flags |= SSF_SECURE;
//        else
//          sysseg->flags &= ~SSF_SECURE;
      }

      break;

    case K_LPTRHIGH: /* Same as SYSTEM(3) */
      if (process.program.flags & PF_PRINTER_ON)
        result.data.value = tio.lptr_0.lines_per_page;
      else
        result.data.value = tio.dsp.lines_per_page;

      break;

    case K_LPTRWIDE: /* Same as SYSTEM(2) */
      if (process.program.flags & PF_PRINTER_ON)
        result.data.value = tio.lptr_0.width;
      else
        result.data.value = tio.dsp.width;

      break;

    case K_PAGINATE:
      if ((n = descr->data.value) < 0) { /* Enquiry */
        result.data.value = (tio.dsp.flags & PU_PAGINATE) != 0;
      } else if (n == 2) { /* RUN NO.PAGE: headings never paginate */
        tio.dsp.flags |= PU_HF_NO_PAGE;
        tio.dsp.flags &= ~PU_PAGINATE;
      } else if (n == 3) { /* Lift the above */
        tio.dsp.flags &= ~PU_HF_NO_PAGE;
      } else { /* Set pagination state */
        if (n) {
          tio.dsp.flags |= PU_PAGINATE;
          tio.dsp.line = 0;
        } else {
          tio.dsp.flags &= ~PU_PAGINATE;
        }
      }
      break;

    case K_FLAGS:
      GetInt(descr);
      n = descr->data.value;
      if (n)
        result.data.value = ((process.program.flags & n) != 0);
      else
        result.data.value = process.program.flags;
      break;

    case K_DATE_FORMAT:
      GetInt(descr);
      n = descr->data.value;
      if (n >= 0)
        european_dates = (n != 0);
      result.data.value = european_dates;
      break;

    case K_CRTHIGH:
      tio_check_resize();
      result.data.value = tio.dsp.lines_per_page;
      break;

    case K_CRTWIDE:
      tio_check_resize();
      result.data.value = tio.dsp.width;
      break;

    /* 13 Oct 26 dm - the terminal's own size, as the kernel last read it from
       the tty: width, a field mark, height; null if it never could (no tty, or
       a terminal that says 0 by 0).  See linuxio.c and K_WINSIZE in keys.h.   */
    case K_WINSIZE: {
      int cols;
      int rows;

      if (console_window_size(&cols, &rows)) {
        sprintf(s, "%d%c%d", cols, FIELD_MARK, rows);
        k_put_c_string(s, &result);
      } else {
        k_put_c_string("", &result);
      }
    } break;

    case K_SET_DATE:
      GetInt(descr);
      set_date(descr->data.value);
      break;

    case K_IS_PHANTOM:
      result.data.value = is_phantom;
      break;

    case K_TERM_TYPE:
      k_get_string(descr);
      if (descr->data.str.saddr != NULL) {
        k_get_c_string(descr, s, 32);
        settermtype(s);
      }
      k_put_c_string(tio.term_type, &result);
      break;

    case K_USERNAME:
      k_put_c_string(process.username, &result);
      break;

/* 17 Aug 26 Windows port - SET the session's user name.  APISRVR needs it:
   the API authenticates against $CRED in BASIC now (section 7 step 6a), and
   the identity that follows from it - process.username and my_uptr->username,
   which is what @logname, K$USERNAME and THE AUDIT TRAIL all read - lives
   here in C with no route from BASIC.  op_login() used to set it as a side
   effect of checking /etc/shadow, which does not exist on this platform.

   GATED ON HDR_INTERNAL, exactly as K_ADMINISTRATOR is, and for the same
   reason: section 7 step 4 stamps the audit trail from my_uptr in C so that
   the BASIC caller cannot claim to be somebody else.  An ungated setter would
   hand that back.  Ordinary BASIC cannot reach KERNEL at all - BCOMP rejects
   it - and APISRVR carries $internal (line 59).

   A separate key rather than making K_USERNAME settable: see keys.h.       */
    case K_SET_USERNAME:
      {
        char uname[MAX_USERNAME_LEN + 1];

        if ((k_get_c_string(descr, uname, MAX_USERNAME_LEN) > 0) &&
            (process.program.flags & HDR_INTERNAL)) {
          strcpy(process.username, uname);
          strcpy((char *)(my_uptr->username), uname);
        }
      }
      /* Report the name as it actually stands, so a refused caller is simply
         told what it still is rather than getting an error.                 */
      k_put_c_string(process.username, &result);
      break;

    /* 23 Aug 26 Windows port - PROJECT_STATUS.md 7 step 14, shape (b).
       Become the user this session has just authenticated as.

       IT ANSWERS 1 OR 0 AND NOTHING ELSE, and 0 must be treated as fatal by
       the caller: a session that carries on believing it is the user while
       holding LocalSystem's token is worse than one that never started.
       APISRVR refuses the login on 0.

       $internal ONLY, like K_SET_USERNAME above.  The gate is what stops an
       ordinary BASIC program asking to become somebody else - it would fail
       anyway for want of SeTcbPrivilege in an interactive session, but a
       refusal that depends on a privilege the process happens not to hold is
       not a control.

       NO WAY BACK IS OFFERED TO BASIC.  RevertUserIdentity() exists in
       win32s4u.c and is deliberately not reachable from here: the session
       becomes the user once, at the point SCRAM succeeds, and stays that way
       until it ends.  A verb that could drop back to LocalSystem would undo
       the whole of this step.                                               */
    case K_ASSUME_USER:
      {
        char uname[MAX_USERNAME_LEN + 1];

        result.data.value = 0;
        if ((k_get_c_string(descr, uname, MAX_USERNAME_LEN) > 0) &&
            (process.program.flags & HDR_INTERNAL)) {
          if (AssumeUserIdentity(uname))
            result.data.value = 1;
        }
      }
      break;

/* 17 Sep 26 Windows port - RELEASE_1.1 55.  K_HANDOFF.  keys.h carries the
   reasoning; this is the mechanism, in the order it has to happen:

     1. the relay stands up the handover pipe and says READY (sd_tlssrv.c)
     2. the pipe's client end is opened and handed to a NEW sd, started as the
        authenticated user, on its std handles (win32session.c)
     3. the caller sends nothing more and exits, which closes the app-side
        socketpair - and THAT is what makes the relay cut over to the pipe

   TWO CALLS, AND THE SPLIT IS THE POINT (RELEASE_1.1 57).  Step 1 is made
   by a PREPARE call - the argument "<user><FM>P" - and steps 2-3 by the
   COMMIT call, plain "<user>".  The caller MUST prepare BEFORE the SCRAM
   server-final goes out: asking the relay for the pipe is what stops it
   reading the net, so asked any later (as APISRVR did until 57) a fast
   client's first post-login request is read off the net and forwarded to
   THIS front, which is past its last read and drops it -
   test-tlsrelay-units.py's test_handover_pre_request_byte measures exactly
   that window.  Prepared first, no client byte can exist before the request:
   the client cannot speak until it has seen the server-final, which is
   written after the prepare.  The commit may come after the server-final;
   only the caller's exit (step 3) closes the app side, and by then the pipe
   stands.  A commit with no prepare refuses, because that order cannot end
   anywhere safe.

   IT FAILS CLOSED AND SAYS WHY IN syslog.  The BASIC caller gets 1 or 0 for
   each call and nothing else - there is nowhere for a reason to go on the
   wire, because the client is mid-login - so every refusal is syslogged with
   the username.  A handover that returned 0 silently would present as a
   connection that closed for no reason, with the operator's only clue being
   that it happened at login.  syslog goes to the Windows Application log,
   provider sd_Log.

   NOTE THE ASYMMETRY WITH K_ASSUME_USER: that one changes THIS process, so
   its 1 means "I am now the user".  This one's 1 means "somebody else is, and
   the connection is theirs" - this process is still LocalSystem and its only
   remaining job is to stop.                                                 */
    case K_HANDOFF:
      {
        char uname[MAX_USERNAME_LEN + 4];
        char pipename[256];
        char why[512];
        static char handoff_pipe[256];  /* the pipe the "<FM>P" call stood up */
        void* proc = NULL;
        unsigned long spawned = 0;
        char* mode;

        result.data.value = 0;
        if ((k_get_c_string(descr, uname, MAX_USERNAME_LEN + 3) <= 0) ||
            !(process.program.flags & HDR_INTERNAL)) {
          syslog(LOG_ERR, "SD API: handover refused: %s",
                 (process.program.flags & HDR_INTERNAL)
                     ? "no user name was given"
                     : "the caller is not an $internal program");
          break;
        }
        mode = strchr(uname, FIELD_MARK);
        if (mode != NULL)
          *mode++ = '\0';
        if (mode != NULL && strcmp(mode, "P") == 0) {
          /* PREPARE.  Stand the pipe up and remember it; the commit below
             spawns on it.  syslog on refusal, 0 to the caller. */
          if (!sd_tls_relay_pipe(pipename, sizeof(pipename),
                                 SD_TLS_HANDSHAKE_MS, why, sizeof(why))) {
            syslog(LOG_ERR, "SD API: cannot stand up %s's handover pipe: %s",
                   uname, why);
            break;
          }
          snprintf(handoff_pipe, sizeof(handoff_pipe), "%s", pipename);
          result.data.value = 1;
          break;
        }
        if (mode != NULL) {
          syslog(LOG_ERR, "SD API: handover refused for %s: unknown mode",
                 uname);
          break;
        }
        /* COMMIT.  Spawn the session on the pipe the prepare stood up. */
        if (handoff_pipe[0] == '\0') {
          syslog(LOG_ERR, "SD API: handover refused for %s: no handover pipe "
                 "stands - the prepare must precede the server-final",
                 uname);
          break;
        }
        if (!win32_session_spawn(uname, handoff_pipe, &proc, &spawned, why,
                                 sizeof(why))) {
          syslog(LOG_ERR, "SD API: cannot start %s's session: %s", uname, why);
          handoff_pipe[0] = '\0';
          break;
        }
        /* Nothing waits on it: this process is about to exit, and the session
           lives as long as the connection does.  The handle is closed so the
           front leaves nothing of itself behind. */
        win32_session_close(proc);
        syslog(LOG_INFO, "SD API: session for %s started as pid %lu on %s",
               uname, spawned, handoff_pipe);
        handoff_pipe[0] = '\0';
        result.data.value = 1;
      }
      break;

/* 17 Sep 26 Windows port - RELEASE_1.1 55.  K_GROUP_MEMBER.  keys.h carries
   the reasoning; this is the mechanism.  The argument is "user<FM>group" so
   that one descriptor carries both, the way K_IMPERSONATING returns two.

   THREE ANSWERS, AND THE THIRD IS THE POINT: -1 means the question could not
   be answered, and a caller must not read it as "not a member".  The reason
   goes to the audit trail rather than to the caller, because the caller gets
   one integer and a BASIC program cannot be handed a sentence - and because
   the trail is the thing that was missing when this failure was silent.    */
    case K_GROUP_MEMBER:
      {
        char both[MAX_USERNAME_LEN + 264];
        char why[512];
        char* sep;
        int member = 0;

        result.data.value = -1;
        if (k_get_c_string(descr, both, sizeof(both) - 1) <= 0) {
          audit_message("group.member could not tell: no user and group given");
          break;
        }
        sep = strchr(both, FIELD_MARK);
        if (sep == NULL) {
          audit_message("group.member could not tell: no group given");
          break;
        }
        *sep = '\0';

        if (win32_group_has_member(both, sep + 1, &member, why, sizeof(why))) {
          result.data.value = member;
        } else {
          char note[640];

          snprintf(note, sizeof(note), "group.member could not tell: %s", why);
          audit_message(note);
        }
      }
      break;

/* 17 Sep 26 Windows port - RELEASE_1.1 55.  K_API_PREAUTH, the other side of
   K_HANDOFF.  keys.h carries the reasoning, including why it is two fields and
   why the name comes from ProcessUserName() rather than ImpersonatingUser().

   The pair is deliberately independent: field 1 comes from how this process
   was STARTED (sd.c's -H) and field 2 from what Windows says its token IS, so
   a session that was spawned pre-authenticated but cannot name itself reports
   1 and an empty name instead of quietly looking like an ordinary session. */
    /* 16 Nov 26 Windows port - RELEASE_1.1 331 (Linux S.256, remote administration through the API).  A THIRD FIELD: is THIS
       pre-authenticated session's own token elevated?  1 or 0, and 0 for any session that is not pre-authenticated.

       WHY NOT K_OS_ELEVATED.  That key answers FALSE for every CN_SOCKET session, and must: an API session used to be forked by the
       LocalSystem service and carry its elevated token (the kernel.c:240 trap).  A pre-authenticated session is different in the way that
       matters - win32session.c started it with the S4U token minted for the proven user, so IsElevated() reads THAT user's token and
       nothing borrowed.  Measured on the host (HISTORY, RELEASE_1.1 101): an S4U logon of SDSYS, a Windows administrator, comes back at
       High integrity with Administrators enabled; a standard account's has no administrator half.

       WHAT APISRVR DOES WITH IT.  Only an SDSYS session admitted by the remote door is handed over as SDSYS (vb.scram.final refuses the
       rest), and such a session is the administrator only while this reads 1 - its token is the same elevated SDSYS token the console's
       LOGIN requires.  The one other way to be a pre-authenticated SDSYS process is an elevated SDSYS running "sd -N -H" itself, which is
       already the console's administrator.  An undetermined answer is 0, the refusing one.  Read-only, so not gated on HDR_INTERNAL. */
    case K_API_PREAUTH:
      {
        char who[MAX_USERNAME_LEN + 1];
        char both[MAX_USERNAME_LEN + 16];
        int elevated = 0;

        if (!api_preauth || !ProcessUserName(who, sizeof(who)))
          who[0] = '\0';
        if (api_preauth) {
          PRIV_WHY why;

          elevated = IsElevated(&why) ? 1 : 0;
          if (why != PRIV_ANSWERED) {
            priv_log_undetermined("K$API.PREAUTH elevation", why);
            elevated = 0;
          }
        }
        snprintf(both, sizeof(both), "%d%c%s%c%d", api_preauth ? 1 : 0, FIELD_MARK,
                 who, FIELD_MARK, elevated);
        k_put_c_string(both, &result);
      }
      break;

/* 24 Aug 26 Windows port - PROJECT_STATUS.md 7 step 14 (b).  TWO FIELDS, and
   the pair is the whole point: field 1 is the identity Windows says this
   thread is running as, field 2 is whether SD still holds an S4U token for it.
   Reading either alone is what made step 14 hard to see - the old
   ImpersonatingUser() returned only the belief and would have reported "still
   impersonating" at the moment the identity was gone.

   Field 1 empty with field 2 = 1 is the defect: SD thinks it is the user and
   the thread is not.                                                        */
    case K_IMPERSONATING:
      {
        char who[256];
        char both[300];

        if (!ImpersonatingUser(who, sizeof(who)))
          who[0] = '\0';
        snprintf(both, sizeof(both), "%s%c%d", who, FIELD_MARK,
                 HoldingUserToken());
        k_put_c_string(both, &result);
      }
      break;

    case K_DATE_CONV:
      if ((result.data.value = (k_get_c_string(descr, s, 32))) > 0) {
        strcpy(default_date_conversion, s);
      }
      k_put_c_string(default_date_conversion, &result);
      break;

    case K_PPID:
      result.data.value = my_uptr->puid;
      break;

    case K_USERS:
      InitDescr(&result, STRING);
      result.data.str.saddr = NULL;
      ts_init(&(result.data.str.saddr), 128);
      GetInt(descr);
      n = descr->data.value; /* User number or zero for all */
      for (i = 1; i <= sysseg->max_users; i++) {
        uptr = UPtr(i);
        if (((n == 0) && (uptr->uid > 0)) || ((n != 0) && (uptr->uid == n))) {
          if (result.data.str.saddr != NULL)
            ts_copy_byte(FIELD_MARK);

          ts_printf("%d%c%d%c%s%c%d%c%d%c%s%c%s%c%d%c%s", (int)(uptr->uid), VALUE_MARK, (int)(uptr->pid), VALUE_MARK,
                    uptr->ip_addr, VALUE_MARK, (int)(uptr->flags | (uptr->grouped ? USR_GROUPED : 0)), VALUE_MARK, uptr->puid, VALUE_MARK,
                    uptr->username, VALUE_MARK, uptr->ttyname, VALUE_MARK, uptr->login_time, VALUE_MARK,
                    uptr->account);   /* 14 Oct 26: the ninth value (sheet 24, 29) */
          if (n)
            break;
        }
      }
      ts_terminate();
      break;

    case K_INIPATH:
      k_put_c_string(config_path, &result);
      break;

    case K_FORCED_ACCOUNT:
      k_put_c_string(forced_account, &result);
      break;

    case K_SDNET:
      if (descr->data.value < 0)
        result.data.value = ((my_uptr->flags & USR_SDNET) != 0);
      else if (descr->data.value)
        my_uptr->flags |= USR_SDNET;
      else
        my_uptr->flags &= ~USR_SDNET;
      break;

    case K_CPROC_LEVEL:
      if (descr->data.value > 0) {
        /* 12 Oct 26: a command level just entered starts without PTERM CTRL.FILTER */
        if (descr->data.value > cproc_level)
          ctrl_filter[(int16_t)(descr->data.value) & 63] = FALSE;
        cproc_level = (int16_t)(descr->data.value);
      }
      result.data.value = cproc_level;
      break;
      

    case K_SUPPRESS_COMO:
      if ((n = descr->data.value) < 0) { /* Enquiry */
        result.data.value = (tio.suppress_como);
      } else { /* Set suppression state */
        tio.suppress_como = (n != 0);
      }
      break;
/* 20240219 mab rebrand VBSRVR to APISRVR */
    case K_IS_SDAPISRVR:
      result.data.value = is_sdApiSrvr;
      break;

    case K_ADMINISTRATOR:
      GetInt(descr);
      n = descr->data.value;
      if (n >= 0) { /* Setting / clearing */
        /* 13 Aug 26 Windows port - this had a hole at each end.  Any positive
           argument granted the flag, so a BASIC program could make itself an
           administrator and every test of it was decorative; and the
           "|| IsAdmin()" meant an argument of zero re-granted rather than
           cleared whenever the caller was an OS administrator, so the flag
           could not be given up at all.

           Only a program compiled $internal may change it now - which is
           LOGIN and CPROC, the two that own entry to an account.  Ordinary
           BASIC cannot reach KERNEL at all (BCOMP rejects it), and would not
           carry HDR_INTERNAL if it could.  A refused attempt is not an error:
           the result below reports the flag as it actually stands, so a
           caller that tried to grant itself rights is simply told it has
           none.  See PROJECT_STATUS.md section 5.6.                        */

        if (process.program.flags & HDR_INTERNAL) {
          SET_MY_PRIV(USR_ADMIN, n > 0);
          if (n > 0) sdsys_entered = 1;     /* 18 Nov 26: the way back to SDSYS after a LOGTO (K_OS_SDSYS_USER) */
        }
      }
      result.data.value = MY_PRIV(USR_ADMIN);
      break;

    /* 29 Aug 26 Windows port - PRE_RELEASE_FIXES 56, the owner's access model.
       Is the SIGNED-IN PERSON an administrator?  The case above is the session
       flag and this is the person; keys.h has the two side by side, and the
       names are close enough that reading them together is worth the minute.

       WHY IT EXISTS.  The model makes entering SDSYS the only source of
       administrator rights, and LOGIN the place it happens - so "may this
       person be in SDSYS" carries far more weight than it did when SDSYS was
       somewhere you stepped into.  Measured 29 Aug 26: nothing asked that
       question anywhere.  elevate('START') gates on Start-Process -Verb RunAs
       succeeding (gplbld/sd-elevate.ps1:120), which gives an administrator a
       CONSENT prompt and a standard user a CREDENTIAL prompt - so a
       non-administrator holding an administrator's password reached SDSYS,
       and the trail then named the person who did NOT consent, because
       @logname and audit_message() still read the signed-in user.

       IsAdmin() ASKS getgrouplist(), WHICH IS THE RIGHT HALF OF THE PAIR.
       linuxlb.c has both: getgrouplist() is "is this ACCOUNT an
       administrator", getgroups() is "is this PROCESS elevated".  This gate
       wants the first - an administrator who has not elevated is still an
       administrator, and elevation is what the UAC prompt is for.

       THE CN_SOCKET GUARD IS NOT OPTIONAL AND IS THE WHOLE REASON THIS IS NOT
       A ONE-LINE CASE.  IsAdmin() reads getpwuid(getuid()) - the REAL uid.  An
       API session is fork()ed by the LocalSystem service and AssumeUserIdentity()
       (win32s4u.c) changes only the EFFECTIVE uid, so getuid() stays SYSTEM,
       whose token carries BUILTIN\Administrators, and IsAdmin() would answer
       TRUE for every remote client.  That is the identical shape of the hole
       kernel.c:240 closed on 21 Aug 26, where IsElevated() was true for every
       API session for exactly the same reason; this copies its guard rather
       than inventing a second discriminator that could drift away from it. */

    /* 03 Sep 26 Windows port - PRE_RELEASE_FIXES.md 96.  THIS ONE FEEDS A
       SENTENCE THAT IS WRITTEN DOWN AS FACT.  K$OS.ADMINISTRATOR reaches
       CPROC:2697, which prints 10002 and then writes CPROC:2699
       "LOGTO REFUSED account=SDSYS reason=not an administrator" into the audit
       trail an investigation reads - a reason nobody established, when the
       tier register may say otherwise.  The answer returned is unchanged and
       still fails closed; what is new is that the log now says which of the
       two happened.                                                        */

    /* 17 Nov 26 Windows port - K_OS_ADMINISTRATOR (63) is retired (four-version audit round 1, P-1969; keys.h): nothing asked it. */

    /* 14 Oct 26 dm - sheet items 24, 29 and 38.  K_SET_ACCOUNT: the account the session is in, for the user table
       (LISTU, !LISTU).  Set only from a $internal program, like K_SET_USERNAME; the name as it stands is returned,
       so a refused caller is told what it still is.  An overlength name (k_get_c_string answers -1) sets nothing.
       K_USER_PEAK: the most user table cells in use at once since SD started.
       18 Oct 26 Windows port - carried from Linux 0b6a207 with Linux's key numbers (97, 98).  The S.63 gate keys
       it sits among (K_SH, K_OS_EXEC, K_PATH_OK, K_PATH_IN) came on 23 Oct, further down this switch (12 Nov 26,
       RELEASE_1.1 264: this note said they were not carried).                                               */
    case K_SET_ACCOUNT:
      {
        char aname[MAX_ACCOUNT_NAME_LEN + 1];

        if ((process.program.flags & HDR_INTERNAL) && (k_get_c_string(descr, aname, MAX_ACCOUNT_NAME_LEN) >= 0)) {
          strcpy((char *)(my_uptr->account), aname);
          /* 20 Oct 26 Windows port - Linux 00a5888, encryption layer 3: the keys of the XE conversion belong to the account scope, and this
             is called at its four ends (sign-on, API sign-on, LOGTO going in and coming back).  Linux wipes in its K_NET set instead. */
          kr_wipe();
        }
      }
      k_put_c_string((char *)(my_uptr->account), &result);
      break;

    case K_USER_PEAK:
      result.data.value = (int32_t)(sysseg->users_peak);
      break;

    /* 14 Oct 26 dm - sheet item 389: the fill string of INPUT var, length, fill (see keys.h). */
    case K_INPUT_FILL_SET:
      {
        char fillbuf[INPUT_FILL_MAX + 1];
        int fl = k_get_c_string(descr, fillbuf, INPUT_FILL_MAX);

        strcpy(input_fill, (fl >= 0) ? fillbuf : "");
      }
      k_put_c_string("", &result);
      break;

    case K_INPUT_FILL_GET:
      k_put_c_string(input_fill, &result);
      input_fill[0] = '\0';
      break;

    /* 14 Oct 26 dm - sheet item 408: INPUTNULL and INPUTTRAP (see keys.h) */
    case K_INPUT_NULL_SET:
      {
        char nullbuf[8];
        char old[2];

        old[0] = input_null_char;
        old[1] = '\0';
        if (k_get_c_string(descr, nullbuf, 7) >= 0)
          input_null_char = nullbuf[0]; /* the first character; a null string cancels */
        k_put_c_string(old, &result);
      }
      break;

    case K_INPUT_NULL_GET:
      {
        char cur[2];

        cur[0] = input_null_char;
        cur[1] = '\0';
        k_put_c_string(cur, &result);
      }
      break;

    case K_INPUT_TRAP_TEST:
      {
        char typed[8];
        struct PROGRAM *caller = process.program.prev; /* the program that executed the INPUT @ (we are in _INPUTAT) */
        char *p;

        result.data.value = 0;
        if ((caller != NULL) && (caller->itrap_chars[0] != '\0') && (k_get_c_string(descr, typed, 7) == 1) &&
            ((p = strchr(caller->itrap_chars, typed[0])) != NULL)) {
          int pos = (int)(p - caller->itrap_chars) + 1;

          caller->itrap_hit = (int16_t)((pos > caller->itrap_n) ? caller->itrap_n : pos);
          result.data.value = 1;
        }
      }
      break;

    case K_INPUT_TRAP_HIT:
      result.data.value = process.program.itrap_hit;
      process.program.itrap_hit = 0;
      break;

    case K_MAXMIN_POS_SET:
      if (k_get_c_string(descr, maxmin_pos, (int)sizeof(maxmin_pos) - 1) < 0)
        maxmin_pos[0] = '\0';
      break;

    /* 13 Oct 26 dm - S.63.  The per-account OS-access gates, back.  Set exactly like K_ADMINISTRATOR:
       only a $internal program (LOGIN, CPROC - the two that own entry to an account) may change them, and
       they are loaded there from ACC$SH / ACC$OS.EXEC.  A non-internal caller cannot reach KERNEL at all
       (BCOMP), and an internal one that is not LOGIN or CPROC has no reason to call it with a positive
       argument.  USR_OS_EXEC is what op_sh.c reads; USR_SH is read by CPROC's SH gate through
       kernel(K$SH, -1).  17 Nov 26 (audit round 3, P-4609): placed after K_MAXMIN_POS_SET, as Linux's.   */
    case K_SH:
      GetInt(descr);
      n = descr->data.value;
      if (n >= 0) {
        if (process.program.flags & HDR_INTERNAL)
          SET_MY_PRIV(USR_SH, n > 0);
      }
      result.data.value = MY_PRIV(USR_SH);
      break;

    case K_OS_EXEC:
      GetInt(descr);
      n = descr->data.value;
      if (n >= 0) {
        if (process.program.flags & HDR_INTERNAL)
          SET_MY_PRIV(USR_OS_EXEC, n > 0);
      }
      result.data.value = MY_PRIV(USR_OS_EXEC);
      break;

    case K_CLASS_MAIN: /* 16 Oct 26, QM4 Fixes item 484: see keys.h */
      GetInt(descr);
      class_main_ok = (descr->data.value != 0);
      break;

    case K_RESET_ALL: /* 16 Oct 26, QM4 Fixes item 30: see keys.h */
      s[0] = '\0';
      if (k_get_c_string(descr, s, sizeof(s) - 1) > 0) {
        if (is_sdApiSrvr) {
          result.data.value = 0; /* Refused: nothing to go back to */
        } else {
          if (reset_all_command != NULL)
            free(reset_all_command);
          reset_all_command = strdup(s);
          k_exit_cause = K_RESET_ALL_EXIT;
          result.data.value = 1;
        }
      } else { /* Take the kept command back */
        k_put_c_string((reset_all_command != NULL) ? reset_all_command : "", &result);
        if (reset_all_command != NULL) {
          free(reset_all_command);
          reset_all_command = NULL;
        }
      }
      break;

    /* 05 Sep 26 Windows port - PRE_RELEASE_FIXES.md 167.  HOW DID THIS SESSION
       ARRIVE?  keys.h has the three-way table this completes.

       WHY IT EXISTS.  Owner's ruling, 5 Sep 2026: remote ssh and API access is
       TOTALLY DENIED to administrators - administration happens at the console
       or through a remote-control product or single-user remote desktop.  That
       is a refusal of the SESSION, not a narrowing of its rights, so LOGIN
       needs to ask the question before it chooses an account.  Nothing in the
       BASIC layer could ask it before this key.

       BOTH TERMS, BECAUSE THE RULING NAMES BOTH ROUTES.  IsInteractive() reads
       S-1-5-4 from the token and answers for ssh, RDP, the console and an
       unattended scheduled task.  It cannot answer for the API: an API session
       is fork()ed by the LocalSystem service and AssumeUserIdentity() changes
       only the EFFECTIVE uid, so the token walked here is the service's, not
       the caller's - the identical trap K_OS_ADMINISTRATOR's CN_SOCKET guard
       above exists for.  CN_SOCKET is the reliable discriminator there, and
       using the SAME one keeps the two keys from drifting apart.

       FAIL-CLOSED, AND THE UNDETERMINED CASE IS A REFUSAL.  IsInteractive()
       returns FALSE when it could not read the token at all; that answers
       "no desktop", which costs a local administrator a login they can retry
       and costs a remote one nothing they were entitled to.  The log line says
       which, so the refusal does not state a reason nobody established -
       PRE_RELEASE 96's rule.                                                */

    case K_INTERACTIVE: {
      PRIV_WHY why;
      bool has_desktop = IsInteractive(&why);

      if (why != PRIV_ANSWERED)
        priv_log_undetermined("K$INTERACTIVE", why);

      result.data.value =
          (has_desktop && (connection_type != CN_SOCKET)) ? TRUE : FALSE;
    } break;

    /* 15 Sep 26 Windows port - RELEASE_1.1 45, the owner's "elevation is the
       only door to SDSYS" model.  DID THIS PROCESS START ELEVATED?  The fourth
       session question, beside K_OS_ADMINISTRATOR (the person) and
       K_INTERACTIVE (the route): the PROCESS's own elevation.

       WHY A KEY AND NOT THE SEED.  K_ADMINISTRATOR (USR_ADMIN) is set on
       entering SDSYS and CLEARED on the way out (CPROC's LOGTO), so it cannot
       answer "may this session return to SDSYS" after a LOGTO down to a personal
       account.  A process's elevation is IMMUTABLE for its life, so IsElevated()
       asked fresh at any LOGTO is the same as at start - it survives a LOGTO for
       free, which is exactly what the re-entry gate needs.

       CN_SOCKET, for K_OS_ADMINISTRATOR's reason: an API session is fork()ed by
       the LocalSystem service, whose token is elevated, so IsElevated() answers
       TRUE for every remote client without this guard - the kernel.c:240 trap.
       Read-only, so not gated on HDR_INTERNAL. */
    case K_OS_ELEVATED: {
      PRIV_WHY why;
      bool elevated = IsElevated(&why);

      if (why != PRIV_ANSWERED)
        priv_log_undetermined("K$OS.ELEVATED", why);

      result.data.value =
          (elevated && (connection_type != CN_SOCKET)) ? TRUE : FALSE;
    } break;

    case K_SD_ACCOUNTS: /* 16 Oct 26, QM4 gap 22: the SD.ACCOUNTS gate, set as K_OS_EXEC is */
      GetInt(descr);
      n = descr->data.value;
      if (n >= 0) {
        if (process.program.flags & HDR_INTERNAL)
          SET_MY_PRIV(USR_SD_ACCOUNTS, n > 0);
      }
      result.data.value = MY_PRIV(USR_SD_ACCOUNTS);
      break;

    /* 17 Oct 26 dm - S.64: the edit gates, set as K_SD_ACCOUNTS is (only from a $internal program; -1 asks).  Loaded at sign-on
       only; the administrator needs no grant (edit_permitted() passes it).                                                  */
    case K_VOC_EDIT:
    case K_BP_EDIT:
    case K_DICT_EDIT: {
      u_int16_t edit_bit = (action == K_VOC_EDIT) ? UG_VOC_EDIT : ((action == K_BP_EDIT) ? UG_BP_EDIT : UG_DICT_EDIT);

      GetInt(descr);
      n = descr->data.value;
      if (n >= 0) {
        if (process.program.flags & HDR_INTERNAL)
          SET_MY_GATE(edit_bit, n > 0);
      }
      result.data.value = MY_GATE(edit_bit);
    } break;

    /* 17 Oct 26 dm - S.65 slice 1: the NET gate, set as K_SD_ACCOUNTS is (only from a $internal program; -1 asks).  Account-scoped:
       loaded at sign-on, at LOGTO and by the API server.  It takes effect for the remote-file slices that follow and does nothing yet;
       the administrator will need no grant (as edit_permitted() passes it).                                                        */
    case K_NET:
      GetInt(descr);
      n = descr->data.value;

      /* 18 Oct 26 S.65 slice 3e: -2 from a $internal program sends the closes that were queued for file variables that went out of scope
         (CPROC does it at the prompt), so that a record lock taken through a remote file does not outlive its file variable.  The answer
         is the gate, as for -1; the caller's STATUS() is given back (the handler is BASIC and leaves its own).  From a program that is not
         $internal it is -1.                                                                                                         */
      if ((n == -2) && (process.program.flags & HDR_INTERNAL)) {
        n = process.status;
        net_flush_closes();
        process.status = n;
        result.data.value = MY_GATE(UG_NET);
        break;
      }
      if (n >= 0) {
        if (process.program.flags & HDR_INTERNAL) {
          SET_MY_GATE(UG_NET, n > 0);

          /* 18 Oct 26 S.65: the gate is set when the account scope changes (sign-on, the API server's sign-on, LOGTO going in and
             coming back), and the remote files and connections belong to the account that opened them: drop them all.  Nothing
             happens unless this process ever opened one.  The handler is BASIC and moves the e-stack: nothing above is used after it. */
          result.data.value = MY_GATE(UG_NET);
          n = process.status; /* the handler is BASIC and leaves its own STATUS() behind; the caller's is given back */
          net_close_all();
          process.status = n;
          break;
        }
      }
      result.data.value = MY_GATE(UG_NET);
      break;

    /* K_EDIT_OK / K_EDIT_KIND: the argument is the pathname of an open file.  An $internal program is exempt from the test in
       op_dio3.c, so one that writes a file the USER named asks here first (see keys.h).                                      */
    case K_EDIT_OK:
    case K_EDIT_KIND: {
      char edit_name[MAX_PATHNAME_LEN + 1];

      /* No pathname is a refusal, not "nothing to guard": a gate that fails open on a path it cannot read is decoration (the
         administrator is the one session that is never refused).                                                          */
      edit_name[0] = '\0';
      result.data.value = 0;

      /* 18 Oct 26 S.65 slice 3e: the argument may be the FILE VARIABLE of a file on another SD server, which has no pathname here.  The
         kind is the one worked out from the remote file's name when it was opened.  Any other file variable has no pathname to ask
         about and is refused (fail closed; the administrator is never refused).  A string is handled as before. */
      if (descr->type == FILE_REF) {
        FILE_VAR *edit_fvar = descr->data.fvar;
        int edit_fkind = (edit_fvar->type == NET_FILE) ? (int)edit_fvar->access.net.edit_kind : EDIT_NONE;

        if (action == K_EDIT_OK) {
          if (MY_ADMIN())
            result.data.value = 1;
          else if (edit_fvar->type == NET_FILE)
            result.data.value = ((edit_fkind == EDIT_NONE) || edit_permitted(edit_fkind)) ? 1 : 0;
        } else
          result.data.value = edit_fkind;
        break;
      }

      if (action == K_EDIT_OK) {
        if (MY_ADMIN())
          result.data.value = 1;
        else if (k_get_c_string(descr, edit_name, MAX_PATHNAME_LEN) > 0)
          result.data.value = edit_ok_for_path(edit_name) ? 1 : 0;
      } else if (k_get_c_string(descr, edit_name, MAX_PATHNAME_LEN) > 0) {
        /* 18 Oct 26 S.66: after a refusal the answer is the REFUSING kind (4 for shared.write); a permitted file answers its raw kind */
        result.data.value = edit_refusal_for_name(edit_name);
        if (result.data.value == EDIT_NONE)
          result.data.value = edit_kind_of_path(edit_name);
      }
    } break;

    /* 17 Oct 26 dm - S.64: an OS pathname about to be written to (OSCOPY, a print file); see keys.h.  An empty or unreadable argument is
       a refusal for anybody who is not the administrator.                                                                       */
    case K_EDIT_OS_OK: {
      char edit_os_name[MAX_PATHNAME_LEN + 1];

      result.data.value = 0;
      if (MY_ADMIN())
        result.data.value = 1;
      else if (k_get_c_string(descr, edit_os_name, MAX_PATHNAME_LEN) > 0)
        /* The target may be a directory the file is copied INTO (a program file, the private catalogue): its own name counts then
           (edit_leaf_counts); a plain file or a name not made yet is a record, and only what is above it is asked. */
        result.data.value = (edit_os_path_refusal(edit_os_name, edit_leaf_counts(edit_os_name)) == EDIT_NONE) ? 1 : 0;
    } break;

    /* 18 Oct 26 dm - S.66: the shared-account gates, set as K_NET is (only from a $internal program; -1 asks), each its own bit and nothing
       else - no net_close_all().  Account-scoped: loaded at sign-on, at LOGTO and by the API server.  The kernel never reads the register;
       "blank means on" for shared.read is the loaders' rule.                                                                         */
    case K_SHARED_READ:
    case K_SHARED_WRITE: {
      u_int16_t shared_bit = (action == K_SHARED_READ) ? UG_SHARED_READ : UG_SHARED_WRITE;

      GetInt(descr);
      n = descr->data.value;
      if (n >= 0) {
        if (process.program.flags & HDR_INTERNAL)
          SET_MY_GATE(shared_bit, n > 0);
      }
      result.data.value = MY_GATE(shared_bit);
    } break;

    /* K_SHARED_REF: "<pathname><FM><fno><FM><catname>" - is that F-pointer target acceptable as a file of the shared account that other
       accounts may open by name?  Reads only.  An argument that does not split into three parts answers 0.  */
    case K_SHARED_REF: {
      char shared_buf[(3 * MAX_PATHNAME_LEN) + 4];
      char *shared_fno;
      char *shared_cat;

      result.data.value = 0;
      if (k_get_c_string(descr, shared_buf, (3 * MAX_PATHNAME_LEN) + 3) > 0) {
        shared_fno = strchr(shared_buf, FIELD_MARK);
        if (shared_fno != NULL) {
          *shared_fno++ = '\0';
          shared_cat = strchr(shared_fno, FIELD_MARK);
          if (shared_cat != NULL) {
            *shared_cat++ = '\0';
            result.data.value = shared_ref_ok(shared_buf, atoi(shared_fno), shared_cat) ? 1 : 0;
          }
        }
      }
    } break;

    /* K_SHARED_ONCE: 1 the first time this process is asked about a name, 0 afterwards (the audit line is written once per name) */
    case K_SHARED_ONCE: {
      char shared_name[MAX_PATHNAME_LEN + 1];

      shared_name[0] = '\0';
      (void)k_get_c_string(descr, shared_name, MAX_PATHNAME_LEN);
      result.data.value = shared_once(shared_name) ? 1 : 0;
    } break;

    /* May THIS ACCOUNT open this pathname?  An $internal program is exempt from the gate itself (it has to
       be, to do its work), so one that opens a file for the user - SED's PATH: - asks here first.        */
    case K_PATH_OK: {
      char path_ok_name[MAX_PATHNAME_LEN + 1];

      result.data.value = 0;
      if (k_get_c_string(descr, path_ok_name, MAX_PATHNAME_LEN) > 0)
        result.data.value = os_path_ok_for_account(path_ok_name) ? 1 : 0;
    } break;

    /* K_PATH_IN: "<directory><field mark><pathname>" - is the pathname inside the directory?  Geometry only (second
       sitting, 13 Oct): the caller has decided the directory is one the account may use.                     */
    case K_PATH_IN: {
      char path_in_buf[(2 * MAX_PATHNAME_LEN) + 2];
      char *path_in_sep;

      result.data.value = 0;
      if (k_get_c_string(descr, path_in_buf, (2 * MAX_PATHNAME_LEN) + 1) > 0) {
        path_in_sep = strchr(path_in_buf, FIELD_MARK);
        if (path_in_sep != NULL) {
          *path_in_sep = '\0';
          result.data.value = os_path_inside(path_in_buf, path_in_sep + 1) ? 1 : 0;
        }
      }
    } break;

    case K_FILESTATS:
      GetInt(descr);
      if (descr->data.value) { /* Reset counters */
        memset((char *)&(sysseg->global_stats), 0, sizeof(struct FILESTATS));
        sysseg->global_stats.reset = sdtime();
      } else {
        InitDescr(&result, STRING);
        result.data.str.saddr = NULL;
        ts_init(&(result.data.str.saddr), 5 * FILESTATS_COUNTERS);
        for (i = 0, q = (int32_t *)&(sysseg->global_stats.reset); i < FILESTATS_COUNTERS; i++, q++) {
          ts_printf("%d\xfe", *q);
        }
        (void)ts_terminate();
      }
      break;

    case K_TTY:
      k_put_c_string((char *)(my_uptr->ttyname), &result);
      break;

    case K_GET_OPTIONS:
      for (i = 0; i < NumOptions; i++)
        s[i] = option_flags[i] + '0';

      s[NumOptions] = '\0';
      k_put_c_string(s, &result);
      break;

    case K_SET_OPTIONS:
      j = k_get_c_string(descr, s, 200);
      for (i = 0; (i < j) && (i < NumOptions); i++)
        SetOption(i, s[i] == '1');

      break;

    case K_PRIVATE_CATALOGUE:
      j = k_get_c_string(descr, private_catalogue, MAX_PATHNAME_LEN);
      break;

    case K_CLEANUP:
      result.data.value = recover_users();
      break;

    /* 15 Oct 26 dm - QM4 gaps Q-8.  Is the process with this id still there?  (The user table keeps a killed session's
       slot until "sd -cleanup", so INHIBIT.LOGIN's setter is judged by the process, not by the table.)  1 or 0.        */
    case K_PID_ALIVE:
      GetInt(descr);
      result.data.value = pid_is_alive((int)(descr->data.value));
      break;

    /* 15 Oct 26 dm - QM4 gaps Q-8, COMMAND.LOGGING.  See keys.h.  The file is the user's own (mode 0600), and is opened
       with O_NOFOLLOW so that a link left in its place is not written through. */
    case K_PHANTOM_USER:
      /* PHANTOM USER n: see keys.h.  op_phantom() takes the number and checks it against PHANTOMS and the user map. */
      GetInt(descr);
      phantom_requested_user = (int16_t)descr->data.value;
      result.data.value = 1;
      break;

    /* 26 Oct 26 dm - W.11 F10: see keys.h.  'S' + text stages the secret for the next phantom() (nothing is staged unless the text is of the
       right shape); 'G' answers the secret this process was started with.  Any other argument answers 0 and changes nothing.            */
    case K_PHANTOM_NONCE:
      (void)k_get_c_string(descr, s, sizeof(s) - 1);
      if (s[0] == 'S') {
        phantom_nonce_next[0] = '\0';
        if (phantom_nonce_valid(s + 1)) {
          strcpy(phantom_nonce_next, s + 1);
          result.data.value = 1;
        }
      } else if ((s[0] == 'G') && (s[1] == '\0')) {
        k_put_c_string(phantom_nonce_mine, &result);
      }
      break;

    case K_LOCK_TRACE: {
      /* LOCK.TRACER (see keys.h).  Only an administrator changes it.  Starting makes an EMPTY locktrace file in the system
         directory and refuses a link or a directory in its place.  13 Nov 26 Windows port (Linux 7f7a4fd4, RELEASE_1.1 182):
         Linux's file is mode 0620 so that every session appends; here the SD service is its one writer, so
         win32_locktrace_create() gives it SYSTEM and Administrators and nobody else.                                    */
      int lt_arg;
      char lt_path[MAX_PATHNAME_LEN + 1];

      GetInt(descr);
      lt_arg = (int)descr->data.value;
      if (lt_arg == -1) {
        result.data.value = sysseg->lock_trace;
      } else if (!MY_ADMIN()) {
        result.data.value = -1;
      } else if (lt_arg == 0) {
        sysseg->lock_trace = 0;
        result.data.value = 0;
      } else {
        result.data.value = -1;
        if ((snprintf(lt_path, sizeof(lt_path), "%s%clocktrace", sd_sysdir(), DS) < (int)sizeof(lt_path)) &&
            (win32_locktrace_create(lt_path) == 0)) {
          sysseg->lock_trace = 1;
          result.data.value = 1;
        }
      }
    } break;

    case K_PROFILER:
      /* The application event profiler of this process (see keys.h and profiler.c).  Anyone may profile their own process. */
      GetInt(descr);
      if (descr->data.value == -2) {
        prof_dump(&result);
      } else {
        if (descr->data.value >= 0)
          prof_set((int16_t)(descr->data.value & PROF_ALL));
        result.data.value = prof_mask;
      }
      break;

    case K_PROFILER_USER: {
      /* Start or stop the profiler in another process.  The administrator only: what a profile holds is the files another
         user's programs open and the commands they execute. */
      int32_t pu_arg;
      int16_t pu_user;
      int16_t pu_i;
      USER_ENTRY* pu_ptr;

      GetInt(descr);
      pu_arg = descr->data.value;
      pu_user = (int16_t)(pu_arg / 4096);
      result.data.value = -1;
      if (MY_ADMIN() && (pu_arg > 0)) {
        result.data.value = 0;
        StartExclusive(SHORT_CODE, 66);
        for (pu_i = 1; pu_i <= sysseg->max_users; pu_i++) {
          pu_ptr = UPtr(pu_i);
          if ((pu_ptr->uid == pu_user) && (pu_user > 0)) {
            pu_ptr->prof_request = (int16_t)((pu_arg & 2048) ? (0x4000 | (pu_arg & PROF_ALL)) : 0);
            pu_ptr->events |= EVT_PROFILER;
            result.data.value = 1;
            break;
          }
        }
        EndExclusive(SHORT_CODE);
      }
    } break;

    case K_NON_DURABLE_TXN:
      GetInt(descr);
      txn_nondurable = (descr->data.value != 0);
      result.data.value = txn_nondurable;
      break;

    case K_USER_STATS: {
      int16_t us_i;
      USER_ENTRY* us_ptr;
      int32_t us_n;

      InitDescr(&result, STRING);
      result.data.str.saddr = NULL;
      ts_init(&(result.data.str.saddr), 128);
      GetInt(descr);
      us_n = descr->data.value; /* A user number, or zero for all */
      for (us_i = 1; us_i <= sysseg->max_users; us_i++) {
        us_ptr = UPtr(us_i);
        if (((us_n == 0) && (us_ptr->uid > 0)) || ((us_n != 0) && (us_ptr->uid == us_n))) {
          if (result.data.str.saddr != NULL)
            ts_copy_byte(FIELD_MARK);
          ts_printf("%d%c%d%c%d%c%d%c%d%c%d%c%d%c%d%c%d%c%d%c%d%c%d%c%d%c%s", (int)(us_ptr->uid), VALUE_MARK,
                    (int)(us_ptr->ustats.opens), VALUE_MARK, (int)(us_ptr->ustats.reads), VALUE_MARK,
                    (int)(us_ptr->ustats.writes), VALUE_MARK, (int)(us_ptr->ustats.deletes), VALUE_MARK,
                    (int)(us_ptr->ustats.clears), VALUE_MARK, (int)(us_ptr->ustats.selects), VALUE_MARK,
                    (int)(us_ptr->ustats.ak_reads), VALUE_MARK, (int)(us_ptr->ustats.ak_writes), VALUE_MARK,
                    (int)(us_ptr->ustats.ak_deletes), VALUE_MARK, (int)(us_ptr->ustats.splits), VALUE_MARK,
                    (int)(us_ptr->ustats.merges), VALUE_MARK, (int)(us_ptr->ustats.reset), VALUE_MARK,
                    us_ptr->username);
          if (us_n)
            break;
        }
      }
      ts_terminate();
    } break;

    case K_GROUP_PHANTOM: {
      /* PHANTOM GROUP: the phantom with this user number, if it is one this process started, is to be logged out when this
         process ends (ReleaseLicence).  Returns 1 if it was marked, 0 if not. */
      int16_t gu;
      USER_ENTRY* gptr;

      GetInt(descr);
      gu = (int16_t)descr->data.value;
      result.data.value = 0;
      StartExclusive(SHORT_CODE, 69);
      gptr = UserPtr(gu);
      if ((gptr != NULL) && (gptr->puid == process.user_no) && (gptr->uid == gu)) {
        gptr->grouped = 1;
        result.data.value = 1;
      }
      EndExclusive(SHORT_CODE);
    } break;

    case K_CMDLOG: {
      char* cl_dir;
      char cl_name[MAX_PATHNAME_LEN + 1];
      char cl_cwd[MAX_PATHNAME_LEN + 1];
      int cl_fd;

      GetInt(descr);
      n = descr->data.value;
      if (n == 0) {
        cmdlog_path[0] = '\0';
      } else if ((n > 0) && (cmdlog_path[0] == '\0')) {
        /* The account directory, never TEMPDIR: that is /tmp unless sd.conf says otherwise (config.c fills it in), a
           directory every user can write to, where another user could make the file first and be handed the log. */
        if (getcwd(cl_cwd, sizeof(cl_cwd)) == NULL)
          cl_cwd[0] = '\0';
        cl_dir = cl_cwd;
        if ((cl_dir[0] != '\0') &&
            (snprintf(cl_name, sizeof(cl_name), "%s%cclog.%d.log", cl_dir, DS, (int)process.user_no) < (int)sizeof(cl_name))) {
          cl_fd = open(cl_name, O_WRONLY | O_CREAT | O_APPEND | O_NOFOLLOW | O_CLOEXEC, 0600);
          if (cl_fd >= 0) {
            close(cl_fd);
            strcpy(cmdlog_path, cl_name);
          }
        }
      }
      k_put_c_string(cmdlog_path, &result);
    } break;

    case K_CMDLOG_WRITE: {
      char cw_line[4200];
      char cw_cmd[4096 + 1];
      int cw_n;
      int cw_fd;
      char* cw_p;
      char* cw_origin;
      char* cw_command;

      result.data.value = 0;
      if (cmdlog_path[0] != '\0') {
        if (k_get_c_string(descr, cw_cmd, (int)sizeof(cw_cmd) - 1) < 0)
          cw_cmd[0] = '\0';
        cw_p = strchr(cw_cmd, FIELD_MARK); /* origin, then the command */
        if (cw_p != NULL) {
          *cw_p++ = '\0';
          cw_origin = cw_cmd;
          cw_command = cw_p;
        } else {
          cw_origin = "";
          cw_command = cw_cmd;
        }
        {
          char* q;

          for (q = cw_command; *q != '\0'; q++) { /* one line per command: control characters become spaces */
            if (((u_char)*q < 32) || ((u_char)*q == 127))
              *q = ' ';
          }
          for (q = cw_origin; *q != '\0'; q++) {
            if (((u_char)*q < 32) || ((u_char)*q == 127))
              *q = ' ';
          }
        }
        cw_n = snprintf(cw_line, sizeof(cw_line), "%ld\t%d\t%s\t%s\t%s\n", (long)time(NULL), (int)process.user_no,
                        (char*)(my_uptr->username), cw_origin, cw_command);
        if (cw_n > 0) {
          if (cw_n > (int)sizeof(cw_line) - 1) {
            cw_n = (int)sizeof(cw_line) - 1;
            cw_line[cw_n - 1] = '\n';
          }
          cw_fd = open(cmdlog_path, O_WRONLY | O_APPEND | O_NOFOLLOW | O_CLOEXEC);
          if (cw_fd >= 0) {
            if (write(cw_fd, cw_line, (size_t)cw_n) == (ssize_t)cw_n)
              result.data.value = 1;
            close(cw_fd);
          }
        }
      }
    } break;

    case K_OBJKEY:
      result.data.value = object_key;
      break;

    case K_COMMAND_OPTIONS:
      result.data.value = command_options;
      break;

    case K_CASE_SENSITIVE:
      GetInt(descr);
      if (descr->data.value < 0)
        result.data.value = case_sensitive;
      else
        case_sensitive = (descr->data.value != 0);
      break;

    case K_HSM:
      GetInt(descr);
      switch (descr->data.value) {
        case 0: /* Disable */
          hsm = FALSE;
          break;
        case 1: /* Enable */
          hsm_on();
          break;
        case 2: /* Return data */
          InitDescr(&result, STRING);
          result.data.str.saddr = hsm_dump();
          break;
      }
      break;

    case K_COLLATION:
      k_get_string(descr);
      if (descr->data.str.saddr == NULL) {
        primary_collation = NULL;
        collation = NULL;
      } else {
        str = s_make_contiguous(descr->data.str.saddr, NULL);
        descr->data.str.saddr = str;
        memcpy(primary_collation_map, str->data, 256);
        primary_collation = primary_collation_map;
        collation = primary_collation_map;
      }
      break;

/* 18 Aug 26 Windows port - SDNET IS GONE and this returns an empty list.  The
   key is KEPT rather than deleted so that the numbering in INT$KEYS.H does not
   move and so a caller gets an empty answer instead of falling into the default
   case.  Nothing in GPL.BP calls it now: LISTSRVR went with the feature.
   PROJECT_STATUS.md section 8.                                              */
    case K_GET_SDNET_CONNECTIONS:
      InitDescr(&result, STRING);
      result.data.str.saddr = NULL;
      break;

    case K_INVALIDATE_OBJECT:
      invalidate_object();
      break;

    case K_MESSAGE:
      GetInt(descr);
      n = descr->data.value;
      if (n == 0)
        my_uptr->flags |= USR_MSG_OFF;
      else if (n > 0)
        my_uptr->flags &= ~USR_MSG_OFF;
      result.data.value = (my_uptr->flags & USR_MSG_OFF) == 0;
      break;

    case K_SET_EXIT_CAUSE:
      GetInt(descr);
      k_exit_cause = descr->data.value;
      break;

    case K_COLLATION_NAME:
      setsdstring(&collation_map_name, descr);
      break;

    case K_AK_COLLATION:
      if (descr->type == STRING) {
        str = descr->data.str.saddr;
        collation = (str == NULL) ? NULL : str->data;
      } else
        collation = primary_collation;
      break;

    case K_EXIT_STATUS:
      GetInt(descr);
      exit_status = descr->data.value;
      break;

    case K_CASE_MAP:
      GetString(descr);
      if ((str = descr->data.str.saddr) == NULL)
        set_default_character_maps();
      else {
        uc_chars[(u_char)(str->data[1])] = str->data[0];
        lc_chars[(u_char)(str->data[0])] = str->data[1];
        char_types[(u_char)(str->data[0])] |= CT_ALPHA | CT_GRAPH;
        char_types[(u_char)(str->data[1])] |= CT_ALPHA | CT_GRAPH;
      }
      break;

    case K_AUTOLOGOUT:
      GetInt(descr);
      if (descr->data.value >= 0)
        autologout = descr->data.value;
      /* 10 Nov 26 Windows port - from Linux d8dbde84 (S.88 review of L2): -2 gives the inactivity clock instead of the period (read only;
         keyin_idle_ms(), linuxio.c), for the IDE's countdown. */
      result.data.value = (descr->data.value == -2) ? keyin_idle_ms() : autologout;
      break;

    case K_MAP_DIR_IDS:
      GetInt(descr);
      if (descr->data.value >= 0)
        map_dir_ids = (descr->data.value != 0);
      result.data.value = map_dir_ids;
      break;

    case K_IN_GROUP:
      k_get_c_string(descr, s, 64);
      result.data.value = in_group(s);
      break;

    case K_BREAK_HANDLER:
      k_get_c_string(descr, s, 64);
      setstring(&process.program.break_handler, s);
      break;

    case K_RUNEXE:
      k_get_c_string(descr, s, sizeof(s) - 1);
      p = strchr(s, ' ');
      if (p != NULL) {
        *(p++) = '\0';
      }
      result.data.value = run_exe(s, p);
      break;

    /* 16 Aug 26 Windows port - PROJECT_STATUS.md 7 step 4.  The caller passes
       what happened and NOT who did it: audit_message() stamps the identity
       from my_uptr, which no BASIC program can reach.  Returns 0 always -
       there is no failure a caller could sensibly act on, and the login path
       must not be stopped by an unwritable audit file.                     */

    case K_AUDIT:
      k_get_c_string(descr, s, sizeof(s) - 1);
      audit_message(s);
      break;

    /* 16 Aug 26 Windows port - the POSIX name of a file as Windows spells it.
       BASIC has had no way to make one: OS$FULLPATH returns a POSIX path
       whatever its comment claims, and !ps_script works around the lack by
       naming its file relative to a working directory both sides share
       (PROJECT_STATUS.md 5.8).  That trick does not stretch to handing a
       pathname to Start-Process, which is a Windows program and cannot open
       /usr/bin/....  Answers an empty string rather than a guess if the
       runtime cannot convert - a wrong pathname here launches the wrong
       thing, and exepath.c makes the same choice for the same reason.     */

    case K_WINPATH:
      k_get_c_string(descr, s, sizeof(s) - 1);
      {
        char win[MAX_PATHNAME_LEN + 1];

        if (cygwin_conv_path(CCP_POSIX_TO_WIN_A, s, win, sizeof(win)) == 0)
          k_put_c_string(win, &result);
        else
          k_put_c_string("", &result);
      }
      break;

    /* 16 Aug 26 Windows port - this session's pid AS WINDOWS COUNTS IT.
       getpid() answers with the MSYS2 runtime's own number, which is not what
       Get-Process or Task Manager use - the daemon that called itself pid 87
       was 14712 to Windows (sysseg.c, win_pid()).  The elevated helper watches
       its owning session with Get-Process, so it needs the Windows number;
       given the runtime's, it would decide the session had gone at once, or
       worse, watch an unrelated process that happened to hold it.
       Answers 0 if the runtime cannot translate.                          */

    case K_WINPID:
      result.data.value =
          (int32_t)cygwin_internal(CW_CYGWIN_PID_TO_WINPID, getpid());
      break;

    /* 10 Nov 26 Windows port - from Linux d35f5e31 (S.88 phase 2): K_SHOW_SAFE, the text with every byte of the one rule as '?'
       (show_ts_safe(), op_lock.c), chunk by chunk, the same length.  The BASIC readers of $IPC (PSTAT, PROFILER, HSM) ask this. */
    case K_SHOW_SAFE: {
      STRING_CHUNK* safe_chunk;

      k_get_string(descr);
      InitDescr(&result, STRING);
      result.data.str.saddr = NULL;
      ts_init(&(result.data.str.saddr), 128);
      for (safe_chunk = descr->data.str.saddr; safe_chunk != NULL; safe_chunk = safe_chunk->next)
        show_ts_safe(safe_chunk->data, (int)(safe_chunk->bytes));
      (void)ts_terminate();
    } break;

    /* 13 Nov 26 Windows port - from Linux b1d496df (RELEASE_1.1 246): the in-SD AI helper (op_ai.c), a transport
       that only a $internal program may use, as Linux's.  Its pipe is \\.\pipe\sd-ai (win32ai.c). */
    case K_AI_START:
    case K_AI_POLL:
    case K_AI_CANCEL:
    case K_AI_STATUS:
      k_ai(action, descr, &result);
      break;

    /* 15 Nov 26 Windows port - from Linux d15ace15 (S.242 stage 3, RELEASE_1.1 299): the file transfer slot (RECEIVE / SEND) and the
       transfer server's side of it; $internal only (sd_sftp.c). */
    case K_XFER:
      k_xfer(descr, &result);
      break;

    /* 15 Nov 26 Windows port - RELEASE_1.1 310: did this process sign in as SDSYS at a desktop (win32jobmark.c)?  Read-only; no argument is read.
       18 Nov 26: ...or was it admitted to SDSYS at all (sdsys_entered: an ssh or API SDSYS session, the local SDSYS door, a job), as Linux. */
    case K_OS_SDSYS_USER: {
      char sdsys_why[256];
      result.data.value = (sdsys_entered || win32_sdsys_desktop_ok(sdsys_why, sizeof(sdsys_why))) ? 1 : 0;
      break;
    }

    /* 10 Nov 26 Windows port - from Linux 5162a5d1 (S.102 stage 3), carry area 14.  K_JOB_MARK: the name of the scheduled administrator job
       this process IS, or "".  Linux asks systemd's cgroup; here every one of these must hold (sd_jobmark.h, win32jobmark.c): not an API
       socket session; a "sd -job <name>" claim (job_claim); a process token that is the local account SDSYS, a batch logon (not network, not
       interactive), elevated; <ProgramData>/SD/sd-jobs (named from the registry, win32_job_dir(), never from SD_CONFIG) and its file <name>
       owned by and open only to SYSTEM and Administrators; and the file's command= exactly the kernel's own single_command.  Any program may
       ask; no argument is read, so nothing a caller passes counts.  A name, once answered, stays for the life of the process: every audit
       line it writes ends " job=<name>" (audit_message).  LOGIN asks it for an SDSYS login only (the SDSYS case), in place of the desktop
       it otherwise requires. */
    case K_JOB_MARK: {
      char jn[SD_JOB_NAME_MAX + 1];
      char jdir[MAX_PATHNAME_LEN + 1];
      char jwhy[256];

      if ((sd_job_active[0] == '\0') && (job_claim != NULL) && (single_command != NULL) && (connection_type != CN_SOCKET) &&
          win32_job_token_ok(jwhy, sizeof(jwhy)) && win32_job_dir(jdir, sizeof(jdir)) &&
          (sd_job_name(jdir, job_claim, single_command, win32_job_admin_path, jn, sizeof(jn)) == 0))
        strcpy(sd_job_active, jn);
      k_put_c_string(sd_job_active, &result);
    } break;

    /* 18 Nov 26 Windows port - RELEASE_1.1 339 (Linux S.267, 38cfb301; the owner, 17-18 Nov 2026: SDSYS reached from this computer by the
       users the administrator lists, ssh and the API, both empty as delivered).  Answers only, never a grant (keys.h has the four forms).
       Each form reads its list FIRST, so an empty list always answers list-empty and LOGIN / APISRVR write the line they always wrote.
       0: this process is the SD service's SDSYS session for the listed user's ssh login named by "sd -SDSYSLOCAL <pid>", and that login
       passes every question again, asked here (sdl_ssh_self); a socket session or a process with no claim is not-ssh.  'peer' and
       'api' read only what this process's API front recorded at accept (linuxio.c, sdl_peer_record): the caller's word for the user is
       compared with the recorded peer's name, never believed. */
    case K_OWN_ADDR: /* 18 Nov 26 Windows port - RELEASE_1.1 344 (Linux S.264): 1 the address is one of this machine's own, 0 not, -1 not an address / unreadable */
      {
        char own_arg[80];

        if (k_get_c_string(descr, own_arg, sizeof(own_arg) - 1) < 0)
          result.data.value = -1;
        else
          result.data.value = sd_own_address(own_arg);
      }
      break;

    case K_SDSYS_LOCAL: {
      char arg[80];
      char nm[SDL_NAME_MAX + 64];
      char lp[MAX_PATHNAME_LEN + 1];
      sdl_list sl;
      int alen = k_get_c_string(descr, arg, sizeof(arg) - 1);

      nm[0] = '\0';
      if ((alen == 1) && (arg[0] == '0')) {
        if (!sdl_list_path("ssh", lp, sizeof(lp)))
          sd_local_why = "list-unsafe";
        else if (sdl_read(lp, 1, &sl, &sd_local_why) <= 0)
          ;   /* list-empty or list-unsafe */
        else if ((sdsyslocal_claim == NULL) || (connection_type == CN_SOCKET))
          sd_local_why = "not-ssh";
        else if (sdl_ssh_self(strtoul(sdsyslocal_claim, NULL, 10), nm, sizeof(nm), &sd_local_why) != 0)
          nm[0] = '\0';
        k_put_c_string(nm, &result);
      } else if ((alen == 1) && (arg[0] == '1')) {
        snprintf(arg, sizeof(arg), "%s", sd_local_why);   /* k_put_c_string takes a char *, the reason word is a const string */
        k_put_c_string(arg, &result);
      } else if ((alen == 4) && (strcmp(arg, "peer") == 0)) {
        if (sdl_peer_sid()[0] == '\0')
          sd_local_why = sdl_peer_why();
        else if (!sdl_sid_name(sdl_peer_sid(), nm, sizeof(nm)))
          sd_local_why = "no-user";
        k_put_c_string(nm, &result);
      } else if ((alen > 4) && (strncmp(arg, "api", 3) == 0) && (arg[3] == FIELD_MARK)) {
        result.data.value = 0;
        if (!sdl_list_path("api", lp, sizeof(lp)))
          sd_local_why = "list-unsafe";
        else if (sdl_read(lp, 1, &sl, &sd_local_why) <= 0)
          ;   /* list-empty or list-unsafe */
        else if (sdl_peer_sid()[0] == '\0')
          sd_local_why = sdl_peer_why();
        else if (!sdl_sid_name(sdl_peer_sid(), nm, sizeof(nm)) || (stricmp(nm, arg + 4) != 0))
          sd_local_why = "other-user";
        else
          result.data.value = sdl_api_listed(sdl_peer_sid(), nm, sizeof(nm), &sd_local_why);
      } else {
        sd_local_why = "bad-argument";
        k_put_c_string("", &result);
      }
    } break;

    /* 13 Nov 26 Windows port - RELEASE_1.1 253(b), run.in WITH debug: see keys.h.  The child's answer exists only in a process sd.c's
       runin_door() let through on its token. */
    case K_RUNIN_CHILD:
      if ((runin_account != NULL) && (process.program.flags & HDR_INTERNAL)) {
        snprintf(s, sizeof(s), "%s%c%s%c%s", runin_account, FIELD_MARK, (runin_store != NULL) ? runin_store : "", FIELD_MARK,
                 (runin_groups != NULL) ? runin_groups : "");
        k_put_c_string(s, &result);
      } else {
        k_put_c_string("", &result);
      }
      break;

    case K_RUNIN_DEBUG:
      runin_debug_key(descr, &result);
      break;

    /* 02 Dec 26 Windows port - RELEASE_1.1 424: see phantom_account_import().  Read only; "" unless this process is a phantom; only to a
       $internal program (LOGIN), "" to anything else. */
    case K_PHANTOM_ACCOUNT:
      k_put_c_string((process.program.flags & HDR_INTERNAL) ? phantom_parent_account : "", &result);
      break;

    /* 02 Dec 26 Windows port - RELEASE_1.1 422 (spec B4).  K_ACCOUNT_OWNER: "winpath" <FM> "user" - what SDSYS made in a USER account
       becomes that account's Windows user's (win32owner.c: only entries still owned by this process's user or Administrators, two
       levels at most, no link followed).  Only a $internal program (!ACCT_OWNER) in a session that holds the administrator flag or came
       from SDSYS (sdsys_entered, or SDSYS at its desktop: the K_OS_SDSYS_USER test) - after a LOGTO the flag is off, but what the session
       makes is still made by SDSYS's process.  Anything else is answered "ER" and nothing is changed.  Answers "OK" <FM> count, or
       "ER" <FM> reason. */
    case K_ACCOUNT_OWNER:
      {
        char arg[MAX_PATHNAME_LEN + 256];
        char why[256];
        char *fm;
        int n;

        why[0] = '\0';
        if (!(process.program.flags & HDR_INTERNAL) || !(MY_ADMIN() || sdsys_entered || win32_sdsys_desktop_ok(why, sizeof(why)))) {
          k_put_c_string("ER\xFE" "only the administrator, through ACCT_OWNER", &result);
          break;
        }
        if ((k_get_c_string(descr, arg, sizeof(arg) - 1) < 1) || ((fm = strchr(arg, '\xFE')) == NULL)) {
          k_put_c_string("ER\xFE" "the argument is path <FM> user", &result);
          break;
        }
        *fm = '\0';
        n = win32_account_owner(arg, fm + 1, why, sizeof(why));
        if (n < 0) {
          char msg[300];
          snprintf(msg, sizeof(msg), "ER\xFE%s", why);
          k_put_c_string(msg, &result);
        } else {
          char msg[32];
          snprintf(msg, sizeof(msg), "OK\xFE%d", n);
          k_put_c_string(msg, &result);
        }
      }
      break;

    /* 03 Dec 26 Windows port - RELEASE_1.1 431 (deviation record row 21, a choice, not OS).  K_API_LISTEN: "ON", "LOCAL" or "OFF" puts
       the API listener the running SD uses into the shared segment; sdwind compares it on every pass of its loop (at most a tick,
       ten seconds) and reopens its socket, so REMOTE.API takes effect without a restart and no session ends - as Linux's restart
       of its socket unit does.  Only the administrator's REMOTEAPI ($internal, the flag).  1 done, 0 refused or not a word. */
    case K_API_LISTEN:
      {
        char w[16];

        result.data.value = 0;
        if (!(process.program.flags & HDR_INTERNAL) || !MY_ADMIN() || (k_get_c_string(descr, w, sizeof(w) - 1) < 1))
          break;
        if (!strcmp(w, "OFF")) {
          sysseg->api_local = 0;
          sysseg->api_port = 0;
        } else if (!strcmp(w, "ON") || !strcmp(w, "LOCAL")) {
          sysseg->api_local = (w[0] == 'L') ? 1 : 0;
          sysseg->api_port = SD_API_PORT;
        } else {
          break;
        }
        result.data.value = 1;
      }
      break;

    /* 21 Nov 26 Windows port - RELEASE_1.1 379: see cred_own_key(). */
    case K_CRED_OWN:
      cred_own_key(descr, &result);
      break;

    default:
      k_error("Illegal KERNEL() action key (%d)", action);
  }

  k_dismiss();
  *(e_stack - 1) = result;
}

/* ======================================================================
   op_lgnport()  -  Login a serial port process                           */

void op_lgnport() {
  /* Stack:

     |================================|=============================|
     |            BEFORE              |           AFTER             |
     |================================|=============================|
 top | Account name                   |  Successful? (true/false)   |
     |--------------------------------|-----------------------------|
     | Port name{:params}             |                             |
     |================================|=============================|
 */

  bool status = FALSE;

  process.status = ER_UNSUPPORTED;

  k_dismiss();
  k_dismiss();

  InitDescr(e_stack, INTEGER);
  (e_stack++)->data.value = status;
}

/* ======================================================================
   op_option()  -  OPTION() function                                      */

void op_option() {
  /* Stack:

     |================================|=============================|
     |            BEFORE              |           AFTER             |
     |================================|=============================|
 top |  Option number                 |  Option state               |
     |================================|=============================|
 */

  DESCRIPTOR *descr;
  int opt;

  descr = e_stack - 1;
  GetInt(descr);
  opt = descr->data.value;
  if ((opt >= 0) && (opt < NumOptions))
    descr->data.value = Option(opt);
  else
    descr->data.value = 0;
}

/* ======================================================================
   op_phantom()  -  PHANTOM  -  Start new process                         */

void op_phantom() {
  /* Stack:

     |================================|=============================|
     |            BEFORE              |           AFTER             |
     |================================|=============================|
 top |                                |  SD user id, zero if fails  |
     |================================|=============================|
 */

  int16_t i;
  USER_ENTRY *uptr;
  int16_t phantom_user_index;
  int16_t phantom_uid = 0;
  int16_t requested_user;
  char path[MAX_PATHNAME_LEN + 1];
  char bindir[MAX_PATHNAME_LEN + 1];
  char option[15 + 1];
  int cpid;
  char nonce_var[sizeof(PHANTOM_NONCE_ENV) + PHANTOM_NONCE_MAX + 1];
  char **child_env;

  /* Reserve a user table entry for the phantom process */

  requested_user = phantom_requested_user; /* PHANTOM USER n: asked for once, for this phantom only */
  phantom_requested_user = 0;

  /* 26 Oct 26 dm - W.11 F10.  The environment the new process starts with is made HERE, before the fork, from this process's own: with the
     staged secret in it (and any SD_PHANTOM_NONCE of this process's own taken out, so that a phantom started without one has none), asked for
     once, for this phantom only.  Nothing is changed in this process's environment, and the child allocates nothing.                       */

  child_env = phantom_child_environment(phantom_nonce_next, nonce_var, sizeof(nonce_var));
  phantom_nonce_next[0] = '\0';
  if (child_env == NULL)
    goto exit_op_phantom;

  StartExclusive(SHORT_CODE, 38);
  phantom_user_index = 0;
  for (i = 1; i <= sysseg->max_users; i++) {
    uptr = UPtr(i);
    if (uptr->uid == 0) /* Spare cell */
    {
      if (requested_user != 0) {
        /* 16 Oct 26 dm - PHANTOM USER n.  The number has to be one PHANTOMS keeps, and nobody may hold it; if either fails no
           cell is taken and phantom() answers 0.                                                                       */
        if ((sysseg->phantoms_range == 0) || (requested_user < sysseg->phantoms_base) ||
            (requested_user >= sysseg->phantoms_base + sysseg->phantoms_range) || *(UMap(requested_user)))
          break;
        *(UMap(requested_user)) = i;
        phantom_uid = requested_user;
      } else
        phantom_uid = assign_user_no(i, FALSE);
      uptr->uid = phantom_uid;
      uptr->puid = process.user_no;
      uptr->grouped = 0;
      strcpy((char *)(uptr->username), (char *)(my_uptr->username));
      strcpy((char *)(uptr->account), (char *)(my_uptr->account));   /* 14 Oct 26: starts in its parent's account */
      phantom_user_index = i;
      break;
    }
  }
  EndExclusive(SHORT_CODE);

  if (phantom_user_index == 0)
    goto exit_op_phantom;

  /* Construct command for CreateProcess */

  cpid = fork();
  if (cpid == 0) { /* Child process */
    //0387   close(0);
    //0387   close(1);
    //0387   close(2);
    for (i = 3; i < 1024; i++)
      close(i); /* 0401 */

    /* 14 Nov 26 Windows port - from Linux 64561d81 (S.230): a failed daemon() (its own fork) leaves the phantom running, attached to
       this process group; it is now said in the error log rather than ignored.  */
    if (daemon(1, 1) != 0)
      log_message("phantom: daemon() failed; the phantom runs without detaching");
    release_pipe_fds(); /* 14 Nov 26 S.241: a session run through a pipe must not hand that pipe to its phantom */
    /* 11 Dec 26 RELEASE_1.1 469: NOT HERE - the phantom leaves the window's console itself, in sd.c after comlin().  Measured: a
       FreeConsole() here is undone, because the MSYS2 runtime attaches the exec'd process to the console again. */

    /* 06 Oct 26 Windows port - RELEASE_1.1 119.  THIS BUILT "<sysdir>/bin/sd", WHICH
       HOLDS NO EXECUTABLE IN AN INSTALL (the Windows layout puts the programs in
       the program directory, pcode and pcode.old alone stay with SDSYS - exepath.c),
       so the exec never succeeded.  The program is found beside the running one,
       the rule every other spawn here uses.

       AND A FAILURE HERE MUST END THIS CHILD.  It used to "goto exit_op_phantom" on a
       long path and simply fall out of the block when execl() returned, which left
       the forked child running as a SECOND COPY of the calling session, in the
       background (daemon() had already detached it), with the parent's own program
       counter - and PHANTOM still answered the reserved user number as if a phantom
       had started.  _exit(), never return, from every failure below.            */

    /* 17 Nov 26 Windows port - from Linux 1557e270 (S.62 P-4608), as SD Core Solo: each failure below is written to the error log
       with log_message() and the child ends.  k_error() was called here, and a fatal k_error() does not return: it longjmp()s to
       the caller's command loop, so the child ran on as a second copy of the session and the _exit() after it was never reached.
       The child has no terminal of its own; the error log is where the reason can be read. */
    if (!exe_directory(bindir, sizeof(bindir))) {
      log_message("phantom: cannot start a phantom - the SD program directory cannot be found");
      _exit(1);
    }
    if (snprintf(path, sizeof(path), "%s/sd", bindir) >= (int)sizeof(path)) {
      log_message("phantom: cannot start a phantom - the path of sd is too long");
      _exit(1);
    }
    sprintf(option, "-p%d", phantom_user_index);
    execle(path, path, option, (char *)NULL, child_env); /* 28 Oct 26 F10: with the environment made above */
    {
      char phantom_msg[MAX_PATHNAME_LEN + 128];
      snprintf(phantom_msg, sizeof(phantom_msg), "phantom: cannot start a phantom from %s - %s", path, strerror(errno));
      log_message(phantom_msg);
    }
    _exit(1);
  } else if (cpid == -1) { /* Error */
    *(UMap(uptr->uid)) = 0;
    uptr->uid = 0; /* Release reserved user cell */
    uptr->puid = 0;
    phantom_uid = 0;
  } else { /* Parent process */
    waitpid(cpid, NULL, WNOHANG);
  }

exit_op_phantom:
  free(child_env); /* the child never gets here: it is the new program or it has gone; the secret is only in the environment it was given */
  memset(nonce_var, 0, sizeof(nonce_var));
  InitDescr(e_stack, INTEGER);
  (e_stack++)->data.value = phantom_uid;
}

/* ======================================================================
   op_chgphant()  -  Make process a "chargeable" phantom                  */

void op_chgphant() {
  /* Stack:

     |================================|=============================|
     |            BEFORE              |           AFTER             |
     |================================|=============================|
 top |                                |  1 = ok, 0 = error          |
     |================================|=============================|
 */

  bool status = TRUE;

  InitDescr(e_stack, INTEGER);
  (e_stack++)->data.value = status;
}


/* ======================================================================
   op_login()  -  LOGIN()  -  Perform login for socket based process      */

void op_login() {
  /* Stack:

     |================================|=============================|
     |            BEFORE              |           AFTER             |
     |================================|=============================|
 top |  Password                      |  1 = ok, 0 = error          |
     |--------------------------------|-----------------------------|
     |  User name                     |                             |
     |================================|=============================|
 */

/* 17 Aug 26 Windows port - FAILS CLOSED, and the opcode is kept only because
   opcodes.h is positional (section 6: retire in place, never delete a line -
   and BCOMP's int.intrinsics and its "on i goto" list are matched to it by
   position, so removing the intrinsic is a two-sided edit for no gain).

   login_user() is gone.  It read /etc/shadow, which MSYS2 does not have, so
   with APILOGIN=1 - what sd.conf ships - every API login was already refused;
   its other path trusted getpeereid() on an AF_UNIX socket that MSYS2 emulates
   over TCP loopback, and then called setgid()/setuid(), which mean nothing
   here and which section 7 step 6d says to drop anyway.  The API authenticates
   against $CRED in APISRVR now and sets its identity with K$SET.USERNAME.

   Anything still calling login() is therefore using a route that was broken
   and is now absent, so FALSE is the honest answer rather than a silent one.

   17 Nov 26 Windows port - as Linux S.18: the arguments are discarded unread.
   The password is never copied into a buffer, so there is nothing to wipe
   (it used to be copied to the stack and left there).                      */

  k_dismiss();   /* Password */
  k_dismiss();   /* User name */

  InitDescr(e_stack, INTEGER);
  (e_stack++)->data.value = FALSE;
}

/* ======================================================================
   op_logout()  -  LOGOUT()  -  Logout phantom process                    */

void op_logout() {
  /* Stack:

     |================================|=============================|
     |            BEFORE              |           AFTER             |
     |================================|=============================|
 top |  Immediate flag                |  1 = ok, 2 = reaped,        |
     |                                |  0 = error                  |
     |--------------------------------|-----------------------------|
     |  User number                   |                             |
     |================================|=============================|

 04 Sep 26 Windows port - PRE_RELEASE_FIXES.md 16.  ***2 IS NEW AND IT IS A
 DIFFERENT OUTCOME, NOT A WARMER 1.***  Raising EVT_TERMINATE at a process
 that no longer exists sets USR_LOGOUT and nothing ever clears it, so LISTU
 reads "(logout pending)" for ever and the file the dead session held stays
 locked.  When the process is gone the slot is REAPED instead, and the caller
 has to be able to tell the two apart because they need different words on
 screen: "asked it to go" against "it was already gone and has been cleared".
 Reporting a reap as a logout would be this file's own instrument rule broken.

 ***2 IS TRUTHY, WHICH IS WHY IT IS SAFE.***  Every existing caller writes
 "if not(logout(...))" or takes the value as a flag, and 2 reads as true
 there exactly as 1 does.  A new number was chosen over a second return
 argument for that reason.
 */

  DESCRIPTOR *descr;
  int user;
  int status = 0;
  bool immediate;

  /* Get immediate flag */

  descr = e_stack - 1;
  GetBool(descr);
  immediate = (descr->data.value != 0);
  k_pop(1);

  /* Get user number */

  descr = e_stack - 1;
  GetInt(descr);
  user = descr->data.value;

  if (user == 0) {
    k_exit_cause = (immediate) ? K_LOGOUT : K_TERMINATE;
    status = 1;
  } else if (reap_lost_user((int16_t)user)) {
    /* THE PROCESS WAS ALREADY GONE.  PRE_RELEASE_FIXES.md 16.  Its slot, and
       every file, record, group and task lock it still held, have been
       released.  Tried BEFORE raise_event() deliberately: raising an event at
       a process that cannot receive it is what sets USR_LOGOUT and leaves
       "(logout pending)" standing for ever, so asking the question in the
       other order would still leave the flag behind on the way past. */
    status = 2;
  } else {
    log_printf(sysmsg(1027), user); /* Force logout initiated for user %d */
    status = raise_event((immediate) ? EVT_LOGOUT : EVT_TERMINATE, user);
  }

  descr->data.value = status;
  return;
}

/* ======================================================================
   op_events()  -  EVENTS()                                               */

void op_events() {
  /* Stack:

     |================================|=============================|
     |            BEFORE              |           AFTER             |
     |================================|=============================|
 top |  Event flag values, 0 = query  | Event flag values           |
     |  -ve = unset event             |                             |
     |--------------------------------|-----------------------------|
     |  User number (-ve = all)       |                             |
     |================================|=============================|

 Negative user number is not meaningful for query.
 STATUS() = 0 if user found, non-zero if user not found
 */

  DESCRIPTOR *descr;
  int32_t flags;
  int user;
  USER_ENTRY *uptr;
  int16_t i;

  /* Get flag values */

  descr = e_stack - 1;
  GetInt(descr);
  flags = descr->data.value;

  /* Get user number */

  descr = e_stack - 2;
  GetInt(descr);
  user = descr->data.value;
  k_pop(1);

  process.status = 1;

  StartExclusive(SHORT_CODE, 46);
  for (i = 1; i <= sysseg->max_users; i++) {
    uptr = UPtr(i);
    if ((uptr->uid == user) || (user < 0)) {
      if (flags > 0)
        uptr->events |= flags;
      else if (flags < 0)
        uptr->events &= ~-flags;
      descr->data.value = uptr->events;
      process.status = 0;
      if (user > 0)
        break;
    }
  }
  EndExclusive(SHORT_CODE);
}

/* ======================================================================
   op_setflags()  -  SETFLAGS opcode  - Set opcode_flags                  */

void op_setflags() {
  register u_int16_t flags;

  flags = *(pc++);
  flags |= *(pc++) << 8;

  process.op_flags |= flags;
}

/* ======================================================================
   op_userno()  -  USERNO  -  Get user number                             */

void op_userno() {
  /* Stack:

     |================================|=============================|
     |            BEFORE              |           AFTER             |
     |================================|=============================|
 top |                                |  User no                    |
     |================================|=============================|
 */

  InitDescr(e_stack, INTEGER);
  (e_stack++)->data.value = process.user_no;
}

/* ======================================================================
   run_exe()  -  Run executable from SD session                           */

Private bool run_exe(char *exe_name, char *cmd_line) {
  //* NIX implementation to follow
  process.status = ER_FAILED;
  return FALSE;
}

/* END-CODE */
