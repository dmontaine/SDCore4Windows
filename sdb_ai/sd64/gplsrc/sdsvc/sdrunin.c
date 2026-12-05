/* sdrunin.c - run.in's debugged child, started by the SD service
 *
 * Copyright (c) Donald Montaine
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
 * START-HISTORY:
 * 05 Dec 26 Windows port - RELEASE_1.1 424: the child's default DACL is UAC's (runin_default_dacl): with LUA_TOKEN alone an
 *           administrator-backed child kept Administrators GENERIC_ALL there and died at start, 0xC0000142 (clone 201, round O T12).
 * 05 Dec 26 Windows port - RELEASE_1.1 424: runin_unelevate restricts with LUA_TOKEN; an administrator-backed USER account's child
 *           kept S-1-5-114 enabled, stayed elevated and was refused (clone 201, round N, T12).
 * 05 Dec 26 Windows port - RELEASE_1.1 467: comment only - store_acl's base grant covers sdrunin, not a USER account's child,
 *           which reaches its store through SeChangeNotifyPrivilege alone, pinned by test-runindebug-units.py.
 * 05 Dec 26 Windows port - RELEASE_1.1 464 (owner 4 Dec, "Yes, keep it"): the child keeps SeChangeNotifyPrivilege, every other
 *           privilege still removed (sdrunin_strip_privileges); whoami.exe exits 1 (error 122) on a token holding none.
 * 04 Dec 26 Windows port - RELEASE_1.1 424 (T9): the child's desktop name is "" (its own logon session's window station), not
 *           "winsta0\default", which the account cannot open; OS.EXECUTE's PowerShell died there with 0xc0000142 (clone 201).
 * 02 Dec 26 Windows port - RELEASE_1.1 424 (spec P2/P3, as Linux d0d859c8; the owner, 2 Dec: "It is critical that sdsys be able to
 *           run programs as other users"): run.in RUN comes here as DEBUG does, and the request names which (SDRUNIN2).  A USER
 *           account's child is the account's OWN Windows user (S4U, with sdusers and sdu_<account>), its Administrators group made
 *           deny-only and its integrity set to Medium if it was more (runin_unelevate), every privilege removed as before; a GROUP
 *           account's stays sdrunin.  The file and the program are record ids in any case (runin_id_word).  The child's process lets
 *           elevated Administrators query and wait on it, so the asker can read its exit code.
 * 15 Nov 26 Windows port - RELEASE_1.1 253: the base grants SD_RUNIN_ACCOUNT traverse (only), so the child, which holds no
 *           bypass-traverse privilege, can reach its own store; without it OPENPATH of the store gave "Error 3001" (store_acl).
 * 13 Nov 26 Windows port - RELEASE_1.1 287: a GROUP account's register group is sdg_<account>, and it was refused (only sdu_ was
 *           accepted), so run.in WITH debug could not be used in any group account.  Either of SD's own two names for that account
 *           is accepted now; any other group is still refused.
 * 13 Nov 26 Windows port - written.  RELEASE_1.1 253(b): run.in WITH debug, the Windows form of Linux's
 *           "run.in account debug file program" (.claude/design-runin-debug-20261113.md, section 6).
 * END-HISTORY
 *
 * START-DESCRIPTION:
 *
 * WHY THE SERVICE.  The debugged program must run in a process whose token never held elevation (../win32runin.h says
 * why), as the account's own sessions would run it.  Making that token takes SeTcb - an S4U logon with groups added -
 * and starting a process with it takes SeAssignPrimaryToken; LocalSystem has both, and the SD service is the one
 * LocalSystem process SD has that lives as long as SD does.  The SDSYS session asks over SD_RUNIN_PIPE.
 *
 * WHO MAY ASK.  An ELEVATED member of Administrators, read from the token of the thread that wrote the request
 * (ImpersonateNamedPipeClient at identification level, then RevertToSelf before anything else; a revert that fails ends
 * the service, which must never go on as somebody else).  The pipe's DACL already lets nobody else open it, and an
 * unelevated administrator's token holds Administrators for deny only, so this is the second of two locks.  The asker is
 * more privileged than anything this makes, so the check cannot be a way up; it exists so that the run is ONLY reachable
 * from an administrator's elevated session (owner, 13 Nov: nothing new is reachable unless an administrator uses DEBUG
 * under run.in).
 *
 * WHAT IT BELIEVES OF THE REQUEST.  Words, checked again here (runin_plain_word); the account's group is the register's,
 * read by this process, and must be sdu_<account> (a user account) or sdg_<account> (a group account); the store is made
 * here; no path comes from the wire.
 *
 * THE CHILD'S TOKEN, IN ORDER (the order is what test-runindebug-units.py holds):
 *   1. win32_s4u_logon_groups(<who>, {sdusers, <the account's group>})   who is the account's own Windows user for a USER
 *                                    account (sdu_<account>; 2 Dec 26, P2) and the bare account sdrunin for a GROUP
 *                                    account (sdg_<account>; P3).  sdusers reaches SD's shared segment and data tree,
 *                                    the account's group its directory.  Nothing else is added.
 *   2. DuplicateTokenEx -> primary    CreateProcessAsUser wants one; then runin_unelevate: a user who is a Windows
 *                                    administrator gets the token UAC would give him (Administrators deny-only,
 *                                    Medium integrity), never more
 *   3. every privilege REMOVED        not disabled: nothing in the child can enable one again.  The one exception is
 *                                    SeChangeNotifyPrivilege (bypass-traverse), left as the logon gave it: whoami.exe
 *                                    and its kind fail on a token with none (5 Dec 26, RELEASE_1.1 464)
 *   4. checked, not assumed           not elevated, integrity Medium or lower (Low is measured fatal to an MSYS2
 *                                    process here, RELEASE_1.1 53), no Administrators enabled, both groups present
 *                                    and enabled (design falsifier F2, asked of every run), the logon SID found
 *   5. the store                      a directory only this logon and administrators may use (sdrunin_store_make)
 *   6. a job                          KILL_ON_JOB_CLOSE, no breakaway: whatever the child starts is in it, and the run's
 *                                    end ends all of it.  Until 2 Dec 26 also a limit of ONE process; it went with P2,
 *                                    because the account's OS.EXECUTE and SH now apply in the child (design falsifier F6:
 *                                    the limit goes, never the token)
 *   7. CreateProcessAsUser, SUSPENDED, then AssignProcessToJobObject, then ResumeThread
 *
 * THE CHILD'S SCREEN AND KEYBOARD are the client end of a private pipe (only SYSTEM may open its name), handed over as
 * its standard handles, one duplicate per descriptor (win32session.c's shape, measured by probe-pipestd).  This relays
 * between that pipe and the asker's: the child's bytes to the asker, the asker's to the child.  The run ends when the
 * child's end closes (it has exited) or the asker's does (the job is terminated).  Then the store is removed.
 *
 * NOTHING HERE IS FATAL TO THE SERVICE.  A run that cannot start is answered "ER <reason>" and logged; the serving
 * thread goes back to waiting.
 *
 * END-DESCRIPTION
 *
 * START-CODE
 */

#include <windows.h>
#include <aclapi.h>
#include <sddl.h>
#include <userenv.h>
#include <bcrypt.h>
#include <stdio.h>
#include <stdlib.h>
#include <stdarg.h>
#include <string.h>
#include <wchar.h>

#include "../win32runin.h"
#include "../win32s4u.h"
#include "sdrunin.h"

#define RUNIN_INSTANCES 2
#define RUNIN_REQUEST_MS 10000  /* the request line must arrive within this */
#define RUNIN_WRITE_MS 60000    /* a write to the asker that takes longer ends the run */
#define RUNIN_KEY_MS 5000       /* a write of keys to the child that takes longer is dropped */
#define RUNIN_FLUSH_MS 3000     /* the child's last screen, read by the asker before the pipe is let go */
#define RUNIN_DRAIN_MS 5000     /* what the child wrote after the asker went, read and thrown away */
#define RUNIN_STOP_MS 8000
#define RUNIN_IO 4096
#define RUNIN_REGISTER_MAX 65536

/* What an administrator may do to the pipe: read and write data, read its owner and attributes.  Not
   FILE_CREATE_PIPE_INSTANCE, WRITE_DAC or WRITE_OWNER. */
#define RUNIN_PIPE_GRANT (FILE_READ_DATA | FILE_WRITE_DATA | FILE_READ_ATTRIBUTES | READ_CONTROL | SYNCHRONIZE)

/* What the child's logon may do to its store: list it, add, read, write and delete FILES in it.  NOT
   FILE_ADD_SUBDIRECTORY - a junction is a directory, so no link out of the store can be made - and not WRITE_DAC,
   WRITE_OWNER or DELETE on the directory itself. */
#define RUNIN_STORE_DIR_GRANT                                                                                          \
  (FILE_LIST_DIRECTORY | FILE_ADD_FILE | FILE_TRAVERSE | FILE_READ_ATTRIBUTES | FILE_READ_EA | FILE_DELETE_CHILD |    \
   READ_CONTROL | SYNCHRONIZE)
#define RUNIN_STORE_FILE_GRANT (FILE_GENERIC_READ | FILE_GENERIC_WRITE | DELETE)
/* What SD_RUNIN_ACCOUNT may do to the base the stores are in: pass through it to a name it knows.  Not list it, not
   inherited (15 Nov 26, RELEASE_1.1 253; see store_acl). */
#define RUNIN_BASE_GRANT (FILE_TRAVERSE | SYNCHRONIZE)

typedef struct {
  HANDLE job;
  HANDLE proc;
  HANDLE srv;            /* the service's end of the child's screen and keyboard (overlapped) */
  DWORD pid;
  char store[MAX_PATH];
} RUNIN_RUN;

static CRITICAL_SECTION runin_cs;
static BOOL runin_running = FALSE;
static HANDLE runin_stop_event = NULL;
static HANDLE runin_threads[RUNIN_INSTANCES];
static HANDLE runin_pipes[RUNIN_INSTANCES];
static int runin_nthreads = 0;
static char runin_pipe_name[MAX_PATH];
static char runin_sysdir[MAX_PATH];
static char runin_base[MAX_PATH];
static char runin_sd_exe[MAX_PATH];
static PSECURITY_DESCRIPTOR runin_pipe_sd = NULL;
static PACL runin_pipe_acl = NULL;
static BYTE runin_system_sid[SECURITY_MAX_SID_SIZE];
static BYTE runin_admins_sid[SECURITY_MAX_SID_SIZE];
static BYTE runin_own_sid[SECURITY_MAX_SID_SIZE];
static BOOL runin_sids_ok = FALSE;

static void runin_nolog(const char* fmt, ...) {
  (void)fmt;
}

/* Never NULL: the parts the test drives on their own (sdrunin_store_make) log before sdrunin_start() was ever called. */
static sdrunin_log_fn runin_log = runin_nolog;

static void say(char* why, size_t whylen, const char* fmt, ...) {
  va_list ap;

  if ((why == NULL) || (whylen == 0))
    return;
  va_start(ap, fmt);
  vsnprintf(why, whylen, fmt, ap);
  va_end(ap);
}

static BOOL runin_well_known_sids(void) {
  HANDLE tok;
  BYTE buf[sizeof(TOKEN_USER) + SECURITY_MAX_SID_SIZE];
  DWORD n;
  BOOL ok;

  if (runin_sids_ok)
    return TRUE;
  n = sizeof(runin_system_sid);
  if (!CreateWellKnownSid(WinLocalSystemSid, NULL, (PSID)runin_system_sid, &n))
    return FALSE;
  n = sizeof(runin_admins_sid);
  if (!CreateWellKnownSid(WinBuiltinAdministratorsSid, NULL, (PSID)runin_admins_sid, &n))
    return FALSE;
  if (!OpenProcessToken(GetCurrentProcess(), TOKEN_QUERY, &tok))
    return FALSE;
  ok = GetTokenInformation(tok, TokenUser, buf, sizeof(buf), &n) &&
       CopySid(sizeof(runin_own_sid), (PSID)runin_own_sid, ((TOKEN_USER*)buf)->User.Sid);
  CloseHandle(tok);
  runin_sids_ok = ok;
  return ok;
}

/* ======================================================================
   The request                                                              */

int sdrunin_parse(const char* line, SDRUNIN_REQ* rq, char* why, size_t whylen) {
  char copy[RUNIN_LINE_MAX + 1];
  char* field[7];
  char* p;
  int i;

  memset(rq, 0, sizeof(*rq));
  if ((line == NULL) || (strlen(line) >= sizeof(copy)) || (strncmp(line, RUNIN_MAGIC, strlen(RUNIN_MAGIC)) != 0)) {
    say(why, whylen, "the request is not a run.in request");
    return -1;
  }
  strcpy(copy, line + strlen(RUNIN_MAGIC));
  p = copy;
  for (i = 0; i < 7; i++) {
    field[i] = p;
    p = strchr(p, '\t');
    if (i < 6) {
      if (p == NULL) {
        say(why, whylen, "the request has %d of its 7 fields", i + 1);
        return -1;
      }
      *(p++) = '\0';
    } else if (p != NULL) {
      say(why, whylen, "the request has more than 7 fields");
      return -1;
    }
  }
  /* 2 Dec 26 (P2): field 0 is the command; the account keeps the plain-word rule, the file and the program are record ids. */
  if (!runin_cmd_word(field[0])) {
    say(why, whylen, "the command must be run or debug");
    return -1;
  }
  if (!runin_plain_word(field[1], RUNIN_WORD_MAX)) {
    say(why, whylen, "the account must be a plain word");
    return -1;
  }
  if (!runin_id_word(field[2], RUNIN_WORD_MAX) || !runin_id_word(field[3], RUNIN_WORD_MAX)) {
    say(why, whylen, "the file and the program must each be a record id of letters, digits and . _ - $ %% # & + = ,");
    return -1;
  }
  if (strcmp(field[1], "sdsys") == 0) {
    say(why, whylen, "run.in works in the other accounts");
    return -1;
  }
  if (!runin_term_word(field[4])) {
    say(why, whylen, "the terminal type is not a plain name");
    return -1;
  }
  rq->cols = runin_size(field[5], RUNIN_MIN_COLS);
  rq->rows = runin_size(field[6], RUNIN_MIN_ROWS);
  if ((rq->cols == 0) || (rq->rows == 0)) {
    say(why, whylen, "the screen size is not %d to %d by %d to %d", RUNIN_MIN_COLS, RUNIN_MAX_SIZE, RUNIN_MIN_ROWS,
        RUNIN_MAX_SIZE);
    return -1;
  }
  strcpy(rq->cmd, field[0]);
  strcpy(rq->account, field[1]);
  strcpy(rq->file, field[2]);
  strcpy(rq->program, field[3]);
  strcpy(rq->term, field[4]);
  return 0;
}

/* Field n (1-based) of a register record as a directory file holds it: fields end at a field mark or a line break (mark
   mapping), a CR before a line feed is dropped, and only the first value is taken. */
static void register_field(const char* rec, int n, char* out, size_t outlen) {
  const char* p = rec;
  size_t k = 0;
  int f = 1;

  out[0] = '\0';
  while ((*p != '\0') && (f < n)) {
    if ((*p == '\xfe') || (*p == '\n'))
      f++;
    p++;
  }
  if (f != n)
    return;
  while ((*p != '\0') && (*p != '\xfe') && (*p != '\n') && (*p != '\xfd') && (k + 1 < outlen)) {
    if (*p != '\r')
      out[k++] = *p;
    p++;
  }
  out[k] = '\0';
  while ((k > 0) && (out[k - 1] == ' '))
    out[--k] = '\0';
}

int sdrunin_register(const char* sysdir, const char* account, char* group, size_t grouplen, char* why,
                     size_t whylen) {
  char path[MAX_PATH];
  char want[RUNIN_WORD_MAX + 8];
  char want_g[RUNIN_WORD_MAX + 8];
  char suspended[64];
  char* rec = NULL;
  HANDLE h;
  BY_HANDLE_FILE_INFORMATION info;
  DWORD n = 0;
  int rc = -1;

  group[0] = '\0';
  if (!runin_plain_word(account, RUNIN_WORD_MAX) ||
      (snprintf(path, sizeof(path), "%s\\accounts\\%s", sysdir, account) >= (int)sizeof(path))) {
    say(why, whylen, "no register record can be named for that account");
    return -1;
  }
  h = CreateFileA(path, GENERIC_READ, FILE_SHARE_READ | FILE_SHARE_WRITE, NULL, OPEN_EXISTING,
                  FILE_FLAG_OPEN_REPARSE_POINT, NULL);
  if (h == INVALID_HANDLE_VALUE) {
    DWORD attr = GetFileAttributesA(path);

    if ((attr != INVALID_FILE_ATTRIBUTES) && (attr & (FILE_ATTRIBUTE_DIRECTORY | FILE_ATTRIBUTE_REPARSE_POINT)))
      say(why, whylen, "the register record of %s is not a plain file", account);
    else
      say(why, whylen, "%s is not a registered account", account);
    return -1;
  }
  if (!GetFileInformationByHandle(h, &info) ||
      (info.dwFileAttributes & (FILE_ATTRIBUTE_REPARSE_POINT | FILE_ATTRIBUTE_DIRECTORY)) ||
      (info.nFileSizeHigh != 0) || (info.nFileSizeLow > RUNIN_REGISTER_MAX)) {
    say(why, whylen, "the register record of %s is not a plain file", account);
    goto done;
  }
  if ((rec = (char*)malloc(info.nFileSizeLow + 1)) == NULL) {
    say(why, whylen, "no memory");
    goto done;
  }
  if (!ReadFile(h, rec, info.nFileSizeLow, &n, NULL) || (n != info.nFileSizeLow)) {
    say(why, whylen, "the register record of %s could not be read", account);
    goto done;
  }
  rec[n] = '\0';

  register_field(rec, 5, suspended, sizeof(suspended)); /* ACC$SUSPENDED */
  if (_stricmp(suspended, "SUSPENDED") == 0) {
    say(why, whylen, "account %s is suspended", account);
    goto done;
  }
  register_field(rec, 3, group, grouplen); /* ACC$GROUP */
  snprintf(want, sizeof(want), "%s%s", RUNIN_GROUP_PREFIX, account);
  snprintf(want_g, sizeof(want_g), "%s%s", RUNIN_GROUP_PREFIX_GROUP, account);
  if ((_stricmp(group, want) != 0) && (_stricmp(group, want_g) != 0)) {
    say(why, whylen, "the register gives account %s the group \"%.80s\", not %s or %s", account, group, want, want_g);
    group[0] = '\0';
    goto done;
  }
  rc = 0;

done:
  if (rec != NULL)
    free(rec);
  CloseHandle(h);
  return rc;
}

/* ======================================================================
   The environment                                                          */

static int env_dropped(const WCHAR* var) {
  static const WCHAR* drop[] = {L"TERM", L"LINES", L"COLUMNS", L"" RUNIN_STORE_ENV, L"SD_SESSION",
                                L"SD_PHANTOM_NONCE", NULL};
  const WCHAR* eq;
  size_t len;
  int i;

  if (var[0] == L'=')
    return 0; /* the per-drive current directories: kept as they are */
  if ((eq = wcschr(var, L'=')) == NULL)
    return 1;
  len = (size_t)(eq - var);
  for (i = 0; drop[i] != NULL; i++) {
    if ((wcslen(drop[i]) == len) && (_wcsnicmp(var, drop[i], len) == 0))
      return 1;
  }
  return 0;
}

void* sdrunin_env(const void* src, const char* store, const char* term, int cols, int rows) {
  char add[4][MAX_PATH + 32];
  WCHAR wadd[4][MAX_PATH + 32];
  const WCHAR* p;
  WCHAR* out;
  WCHAR* q;
  size_t total = 1;
  size_t n;
  int i;

  if ((store == NULL) || (term == NULL))
    return NULL;
  snprintf(add[0], sizeof(add[0]), "TERM=%s", term);
  snprintf(add[1], sizeof(add[1]), "LINES=%d", rows);
  snprintf(add[2], sizeof(add[2]), "COLUMNS=%d", cols);
  if (snprintf(add[3], sizeof(add[3]), "%s=%s", RUNIN_STORE_ENV, store) >= (int)sizeof(add[3]))
    return NULL;
  for (i = 0; i < 4; i++) {
    if (MultiByteToWideChar(CP_ACP, 0, add[i], -1, wadd[i], MAX_PATH + 32) == 0)
      return NULL;
    total += wcslen(wadd[i]) + 1;
  }
  for (p = (const WCHAR*)src; (p != NULL) && (*p != L'\0'); p += wcslen(p) + 1) {
    if (!env_dropped(p))
      total += wcslen(p) + 1;
  }

  if ((out = (WCHAR*)malloc(total * sizeof(WCHAR))) == NULL)
    return NULL;
  q = out;
  for (p = (const WCHAR*)src; (p != NULL) && (*p != L'\0'); p += wcslen(p) + 1) {
    if (!env_dropped(p)) {
      n = wcslen(p) + 1;
      memcpy(q, p, n * sizeof(WCHAR));
      q += n;
    }
  }
  for (i = 0; i < 4; i++) {
    n = wcslen(wadd[i]) + 1;
    memcpy(q, wadd[i], n * sizeof(WCHAR));
    q += n;
  }
  *q = L'\0';
  return out;
}

/* ======================================================================
   The store                                                                */

static BOOL group_sid(const char* name, BYTE* sid);

/* SYSTEM, Administrators and this process's own user (LocalSystem in the service, the test's user in the test) full
   control, inherited; with logon, the child's two entries (see RUNIN_STORE_DIR_GRANT).

   15 Nov 26 (RELEASE_1.1 253): WITHOUT logon - the base - the account SD_RUNIN_ACCOUNT also gets RUNIN_BASE_GRANT, on the
   base alone.  The child holds no privilege (step 3), so it has no bypass-traverse either, and a base it could not
   traverse left its own store unreachable by path: measured 15 Nov on the host with the store's DACL, the parent closed and
   SeChangeNotifyPrivilege off, Windows answered access denied for the store and MSYS2's access() answered 0 for ANY name
   in it - "%0" included, so OPENPATH took the store for a hashed file and the child stopped at "Error 3001 opening file"
   ($pdbg line 67).  With the traverse grant: ENOENT again, a record written and read back, listing the base still refused.
   Traverse is not list: the child reaches only a name it already knows, its own store's, and each store's DACL admits one
   logon.  An account that cannot be looked up (not made yet) gets nothing; no run can start without it anyway.
   5 Dec 26 (RELEASE_1.1 464): the child now keeps SeChangeNotifyPrivilege, so it has bypass-traverse; the grant stays, so a
   GROUP account's store (its child is sdrunin) does not depend on a privilege a later change could take away.
   5 Dec 26 (RELEASE_1.1 467): A USER ACCOUNT'S CHILD IS NOT COVERED BY THIS GRANT.  Since 43ec4fcc it is the account's own
   Windows user (sdrunin_start, step 1), which has no entry here: it reaches its store through SeChangeNotifyPrivilege ALONE.
   Not a grant per user (the base's DACL would grow with every account) and not one to sdusers (every SD user, not only
   run.in's children): no permission is added.  The privilege is pinned instead - test-runindebug-units.py N6 reads it back
   and its mutant "the service removes SeChangeNotifyPrivilege too" must be caught - so taking it away fails the free tier. */
static PACL store_acl(PSID logon) {
  DWORD size = sizeof(ACL) + 5 * (sizeof(ACCESS_ALLOWED_ACE) + SECURITY_MAX_SID_SIZE);
  PACL acl = (PACL)LocalAlloc(LPTR, size);
  DWORD inh = OBJECT_INHERIT_ACE | CONTAINER_INHERIT_ACE;
  BYTE child[SECURITY_MAX_SID_SIZE];

  if ((acl == NULL) || !InitializeAcl(acl, size, ACL_REVISION) ||
      !AddAccessAllowedAceEx(acl, ACL_REVISION, inh, FILE_ALL_ACCESS, (PSID)runin_system_sid) ||
      !AddAccessAllowedAceEx(acl, ACL_REVISION, inh, FILE_ALL_ACCESS, (PSID)runin_admins_sid) ||
      (!EqualSid((PSID)runin_own_sid, (PSID)runin_system_sid) &&
       !AddAccessAllowedAceEx(acl, ACL_REVISION, inh, FILE_ALL_ACCESS, (PSID)runin_own_sid)) ||
      ((logon != NULL) && (!AddAccessAllowedAceEx(acl, ACL_REVISION, 0, RUNIN_STORE_DIR_GRANT, logon) ||
                           !AddAccessAllowedAceEx(acl, ACL_REVISION, OBJECT_INHERIT_ACE | INHERIT_ONLY_ACE,
                                                  RUNIN_STORE_FILE_GRANT, logon))) ||
      ((logon == NULL) && group_sid(SD_RUNIN_ACCOUNT, child) &&
       !AddAccessAllowedAceEx(acl, ACL_REVISION, 0, RUNIN_BASE_GRANT, (PSID)child))) {
    if (acl != NULL)
      LocalFree(acl);
    return NULL;
  }
  return acl;
}

static BOOL random_hex(char* out, size_t outlen, int bytes) {
  unsigned char b[16];
  int i;

  if ((bytes > 16) || ((size_t)(bytes * 2 + 1) > outlen))
    return FALSE;
  if (BCryptGenRandom(NULL, b, (ULONG)bytes, BCRYPT_USE_SYSTEM_PREFERRED_RNG) != 0)
    return FALSE;
  for (i = 0; i < bytes; i++)
    snprintf(out + (2 * i), 3, "%02x", b[i]);
  return TRUE;
}

/* The base: a directory, not a link, owned by SYSTEM, Administrators or this process's user, with the protected DACL
   above.  One that is not - made by somebody else while the service was not looking: the data tree gives sdusers
   Modify - is moved aside, never used. */
static int store_base_ready(const char* base, char* why, size_t whylen) {
  DWORD attr = GetFileAttributesA(base);
  PSID owner = NULL;
  PSECURITY_DESCRIPTOR osd = NULL;
  PACL acl = NULL;
  SECURITY_ATTRIBUTES sa;
  SECURITY_DESCRIPTOR sd;
  char aside[MAX_PATH + 48];
  char tag[17];
  BOOL ours = FALSE;
  DWORD rc;

  if (attr != INVALID_FILE_ATTRIBUTES) {
    if ((attr & FILE_ATTRIBUTE_DIRECTORY) && !(attr & FILE_ATTRIBUTE_REPARSE_POINT) &&
        (GetNamedSecurityInfoA(base, SE_FILE_OBJECT, OWNER_SECURITY_INFORMATION, &owner, NULL, NULL, NULL, &osd) ==
         ERROR_SUCCESS) &&
        (owner != NULL) &&
        (EqualSid(owner, (PSID)runin_system_sid) || EqualSid(owner, (PSID)runin_admins_sid) ||
         EqualSid(owner, (PSID)runin_own_sid)))
      ours = TRUE;
    if (osd != NULL)
      LocalFree(osd);
    if (!ours) {
      if (!random_hex(tag, sizeof(tag), 8) ||
          (snprintf(aside, sizeof(aside), "%s.untrusted-%s", base, tag) >= (int)sizeof(aside)) ||
          !MoveFileExA(base, aside, 0)) {
        say(why, whylen, "%s is not SD's own and could not be moved aside (error %lu)", base,
            (unsigned long)GetLastError());
        return -1;
      }
      runin_log("run.in debug: %s was not SD's own (a link, or owned by somebody else); moved aside to %s", base,
                aside);
      attr = INVALID_FILE_ATTRIBUTES;
    }
  }

  if ((acl = store_acl(NULL)) == NULL) {
    say(why, whylen, "the store's access list could not be built (error %lu)", (unsigned long)GetLastError());
    return -1;
  }
  if (attr == INVALID_FILE_ATTRIBUTES) {
    if (!InitializeSecurityDescriptor(&sd, SECURITY_DESCRIPTOR_REVISION) || !SetSecurityDescriptorDacl(&sd, TRUE, acl, FALSE) ||
        !SetSecurityDescriptorControl(&sd, SE_DACL_PROTECTED, SE_DACL_PROTECTED)) {
      LocalFree(acl);
      say(why, whylen, "the store's security descriptor could not be built");
      return -1;
    }
    sa.nLength = sizeof(sa);
    sa.lpSecurityDescriptor = &sd;
    sa.bInheritHandle = FALSE;
    if (!CreateDirectoryA(base, &sa) && (GetLastError() != ERROR_ALREADY_EXISTS)) {
      say(why, whylen, "%s could not be made (error %lu)", base, (unsigned long)GetLastError());
      LocalFree(acl);
      return -1;
    }
  }
  /* Made or found ours: its DACL is set again, whoever changed it. */
  rc = SetNamedSecurityInfoA((LPSTR)base, SE_FILE_OBJECT, DACL_SECURITY_INFORMATION | PROTECTED_DACL_SECURITY_INFORMATION,
                             NULL, NULL, acl, NULL);
  LocalFree(acl);
  if (rc != ERROR_SUCCESS) {
    say(why, whylen, "%s's access list could not be set (error %lu)", base, (unsigned long)rc);
    return -1;
  }
  return 0;
}

int sdrunin_store_make(const char* store_base, void* logon_sid, char* path, size_t pathlen, char* why, size_t whylen) {
  SECURITY_ATTRIBUTES sa;
  SECURITY_DESCRIPTOR sd;
  PACL acl;
  char tag[33];
  int ok = -1;

  path[0] = '\0';
  if (!runin_well_known_sids()) {
    say(why, whylen, "the well-known SIDs could not be made");
    return -1;
  }
  if ((logon_sid == NULL) || !IsValidSid((PSID)logon_sid)) {
    say(why, whylen, "no logon SID for the store");
    return -1;
  }
  if (store_base_ready(store_base, why, whylen) != 0)
    return -1;
  if (!random_hex(tag, sizeof(tag), 16) ||
      (snprintf(path, pathlen, "%s\\r%s", store_base, tag) >= (int)pathlen)) {
    say(why, whylen, "the store's name could not be made");
    path[0] = '\0';
    return -1;
  }
  if ((acl = store_acl((PSID)logon_sid)) == NULL) {
    say(why, whylen, "the store's access list could not be built");
    path[0] = '\0';
    return -1;
  }
  if (InitializeSecurityDescriptor(&sd, SECURITY_DESCRIPTOR_REVISION) && SetSecurityDescriptorDacl(&sd, TRUE, acl, FALSE) &&
      SetSecurityDescriptorControl(&sd, SE_DACL_PROTECTED, SE_DACL_PROTECTED)) {
    sa.nLength = sizeof(sa);
    sa.lpSecurityDescriptor = &sd;
    sa.bInheritHandle = FALSE;
    /* A NEW directory or nothing: a name that is there already is not this run's. */
    if (CreateDirectoryA(path, &sa))
      ok = 0;
    else
      say(why, whylen, "the store %s could not be made (error %lu)", path, (unsigned long)GetLastError());
  }
  LocalFree(acl);
  if (ok != 0)
    path[0] = '\0';
  return ok;
}

void sdrunin_store_remove(const char* path) {
  char pattern[MAX_PATH + 4];
  char full[MAX_PATH * 2];
  WIN32_FIND_DATAA fd;
  HANDLE f;

  if ((path == NULL) || (path[0] == '\0') || (snprintf(pattern, sizeof(pattern), "%s\\*", path) >= (int)sizeof(pattern)))
    return;
  f = FindFirstFileA(pattern, &fd);
  if (f != INVALID_HANDLE_VALUE) {
    do {
      if ((strcmp(fd.cFileName, ".") == 0) || (strcmp(fd.cFileName, "..") == 0))
        continue;
      if (snprintf(full, sizeof(full), "%s\\%s", path, fd.cFileName) >= (int)sizeof(full))
        continue;
      if (fd.dwFileAttributes & FILE_ATTRIBUTE_REPARSE_POINT) {
        /* A link is removed as a link.  RemoveDirectory on a junction takes the junction, not what it points at. */
        if (fd.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY)
          RemoveDirectoryA(full);
        else
          DeleteFileA(full);
      } else if (fd.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY) {
        RemoveDirectoryA(full); /* nobody may make one here; an empty one goes, a full one is never walked */
      } else {
        if (fd.dwFileAttributes & FILE_ATTRIBUTE_READONLY)
          SetFileAttributesA(full, FILE_ATTRIBUTE_NORMAL);
        DeleteFileA(full);
      }
    } while (FindNextFileA(f, &fd));
    FindClose(f);
  }
  RemoveDirectoryA(path);
}

/* ======================================================================
   The token                                                                */

/* 5 Dec 26 (RELEASE_1.1 464): every privilege EXCEPT SeChangeNotifyPrivilege is removed; that one is left as the logon gave it
   (never enabled here).  whoami.exe, and any program that asks the token the same way, fails on a token holding no privilege at
   all ("The data area passed to a system call is too small", 122; measured on the host 4 Dec with the own token: five privileges
   or that one alone, whoami runs; none, it fails in every mode).  Every sign-in Windows makes holds it, it is bypass-traverse and
   nothing more, and RUNIN_BASE_GRANT stays so the store does not depend on it.  The owner, 4 Dec, told that zero privileges is
   the tighter choice: "Yes, keep it".  1 done; 0 not (why), including a token that still holds any other privilege. */
int sdrunin_strip_privileges(void* token, char* why, size_t whylen) {
  HANDLE tok = (HANDLE)token;
  BYTE buf[8192];
  DWORD len = 0;
  TOKEN_PRIVILEGES* tp = (TOKEN_PRIVILEGES*)buf;
  LUID keep;
  DWORD i, n;

  if (!LookupPrivilegeValueA(NULL, "SeChangeNotifyPrivilege", &keep)) {
    say(why, whylen, "SeChangeNotifyPrivilege could not be looked up (error %lu)", (unsigned long)GetLastError());
    return 0;
  }
  if (!GetTokenInformation(tok, TokenPrivileges, buf, sizeof(buf), &len)) {
    say(why, whylen, "the token's privileges could not be read (error %lu)", (unsigned long)GetLastError());
    return 0;
  }
  /* The list handed back holds only the ones to remove. */
  for (i = 0, n = 0; i < tp->PrivilegeCount; i++) {
    if ((tp->Privileges[i].Luid.LowPart == keep.LowPart) && (tp->Privileges[i].Luid.HighPart == keep.HighPart))
      continue;
    tp->Privileges[n].Luid = tp->Privileges[i].Luid;
    tp->Privileges[n].Attributes = SE_PRIVILEGE_REMOVED;
    n++;
  }
  tp->PrivilegeCount = n;
  if ((n > 0) && !AdjustTokenPrivileges(tok, FALSE, tp, 0, NULL, NULL)) {
    say(why, whylen, "the token's privileges could not be removed (error %lu)", (unsigned long)GetLastError());
    return 0;
  }
  /* AdjustTokenPrivileges can return TRUE having done only part of the job: ask again rather than believe it. */
  len = 0;
  if (!GetTokenInformation(tok, TokenPrivileges, buf, sizeof(buf), &len)) {
    say(why, whylen, "the token's privileges could not be read back (error %lu)", (unsigned long)GetLastError());
    return 0;
  }
  if ((tp->PrivilegeCount > 1) ||
      ((tp->PrivilegeCount == 1) &&
       ((tp->Privileges[0].Luid.LowPart != keep.LowPart) || (tp->Privileges[0].Luid.HighPart != keep.HighPart)))) {
    say(why, whylen, "the token still holds %lu privilege(s) other than SeChangeNotifyPrivilege", (unsigned long)tp->PrivilegeCount);
    return 0;
  }
  return 1;
}

static BOOL group_sid(const char* name, BYTE* sid) {
  char dom[256];
  DWORD n = SECURITY_MAX_SID_SIZE;
  DWORD dl = sizeof(dom);
  SID_NAME_USE use;

  return LookupAccountNameA(NULL, name, (PSID)sid, &n, dom, &dl, &use);
}

/* 5 Dec 26 (RELEASE_1.1 424, round O T12): the default DACL UAC gives a filtered token - the token's user GENERIC_ALL, SYSTEM
   GENERIC_ALL, its logon SID GENERIC_READ | GENERIC_EXECUTE.  An administrator's full token has Administrators GENERIC_ALL in its
   place, and LUA_TOKEN keeps it while making Administrators deny-only, so the child could not use what it made itself and died
   at start, 0xC0000142.  Measured on clone 201 as SYSTEM, 5 Dec (probe-unelevate2): LUA_TOKEN alone, 0xC0000142; with this DACL,
   the child ran; a non-administrator's token, which has this DACL already, ran either way.  1 done; 0 not (why). */
static int runin_default_dacl(HANDLE tok, char* why, size_t whylen) {
  BYTE ubuf[sizeof(TOKEN_USER) + SECURITY_MAX_SID_SIZE];
  BYTE lbuf[sizeof(TOKEN_GROUPS) + SECURITY_MAX_SID_SIZE];
  DWORD abuf[(sizeof(ACL) + 3 * (sizeof(ACCESS_ALLOWED_ACE) + SECURITY_MAX_SID_SIZE)) / sizeof(DWORD) + 1];
  TOKEN_GROUPS* lg = (TOKEN_GROUPS*)lbuf;
  TOKEN_DEFAULT_DACL dd;
  PSID user;
  DWORD n = 0;

  if (!GetTokenInformation(tok, TokenUser, ubuf, sizeof(ubuf), &n)) {
    say(why, whylen, "the account's token's user could not be read (error %lu)", (unsigned long)GetLastError());
    return 0;
  }
  user = ((TOKEN_USER*)ubuf)->User.Sid;
  n = 0;
  if (!GetTokenInformation(tok, TokenLogonSid, lbuf, sizeof(lbuf), &n)) {
    say(why, whylen, "the account's token's logon SID could not be read (error %lu)", (unsigned long)GetLastError());
    return 0;
  }
  if (lg->GroupCount != 1) {
    say(why, whylen, "the account's token holds %lu logon SIDs, not one", (unsigned long)lg->GroupCount);
    return 0;
  }
  if (!InitializeAcl((PACL)abuf, sizeof(abuf), ACL_REVISION) ||
      !AddAccessAllowedAce((PACL)abuf, ACL_REVISION, GENERIC_ALL, user) ||
      !AddAccessAllowedAce((PACL)abuf, ACL_REVISION, GENERIC_ALL, (PSID)runin_system_sid) ||
      !AddAccessAllowedAce((PACL)abuf, ACL_REVISION, GENERIC_READ | GENERIC_EXECUTE, lg->Groups[0].Sid)) {
    say(why, whylen, "the child's default DACL could not be made (error %lu)", (unsigned long)GetLastError());
    return 0;
  }
  dd.DefaultDacl = (PACL)abuf;
  if (!SetTokenInformation(tok, TokenDefaultDacl, &dd, sizeof(dd))) {
    say(why, whylen, "the child's default DACL could not be set (error %lu)", (unsigned long)GetLastError());
    return 0;
  }
  return 1;
}

/* 2 Dec 26 (P2): the token a USER account's own Windows user would have from UAC, never more.  S4U gives an administrator a
   FULL token (Administrators enabled, High integrity); the child gets a copy with Administrators deny-only and Medium
   integrity.  Every token, an administrator's or not, is filtered with LUA_TOKEN and given UAC's default DACL (a
   non-administrator's already had that DACL and nothing UAC filters).  *out is the new primary token, which the caller
   closes; 1 done, 0 not (why).  runin_token_ok then asks the result, not this. */
static int runin_unelevate(HANDLE tok, HANDLE* out, char* why, size_t whylen) {
  SID_AND_ATTRIBUTES dis[1];
  BYTE ibuf[sizeof(TOKEN_MANDATORY_LABEL) + SECURITY_MAX_SID_SIZE];
  TOKEN_MANDATORY_LABEL* tml = (TOKEN_MANDATORY_LABEL*)ibuf;
  BYTE medium[SECURITY_MAX_SID_SIZE];
  TOKEN_MANDATORY_LABEL set;
  DWORD n = sizeof(medium);
  DWORD rid;

  *out = NULL;
  dis[0].Sid = (PSID)runin_admins_sid;
  dis[0].Attributes = 0;
  /* 5 Dec 26 (RELEASE_1.1 424, round N T12): LUA_TOKEN, Windows' own UAC filter.  Administrators made deny-only ALONE left
     S-1-5-114 ("Local account and member of Administrators group") enabled, and TokenIsElevated stayed 1, so runin_token_ok
     refused every administrator-backed USER account ("the child's token would be elevated"; clone 201, LocalAccountTokenFilterPolicy
     1).  Measured on a full administrator token, 5 Dec: deny 544 only, elevated 1; LUA_TOKEN, 114 and 544 deny-only, elevated 0.
     LUA_TOKEN also covers the other groups UAC filters (Backup Operators and the rest), which a hand-picked list would miss. */
  if (!CreateRestrictedToken(tok, LUA_TOKEN, 1, dis, 0, NULL, 0, NULL, out)) {
    say(why, whylen, "the account's token could not be restricted (CreateRestrictedToken error %lu)", (unsigned long)GetLastError());
    *out = NULL;
    return 0;
  }
  n = 0;
  if (!GetTokenInformation(*out, TokenIntegrityLevel, ibuf, sizeof(ibuf), &n)) {
    say(why, whylen, "the account's token's integrity could not be read");
    goto fail;
  }
  rid = *GetSidSubAuthority(tml->Label.Sid, (DWORD)(*GetSidSubAuthorityCount(tml->Label.Sid) - 1));
  if (rid > SECURITY_MANDATORY_MEDIUM_RID) {
    n = sizeof(medium);
    if (!CreateWellKnownSid(WinMediumLabelSid, NULL, (PSID)medium, &n)) {
      say(why, whylen, "the Medium integrity label could not be made");
      goto fail;
    }
    set.Label.Sid = (PSID)medium;
    set.Label.Attributes = SE_GROUP_INTEGRITY;
    if (!SetTokenInformation(*out, TokenIntegrityLevel, &set, sizeof(set) + GetLengthSid((PSID)medium))) {
      say(why, whylen, "the account's token could not be set to Medium integrity (error %lu)", (unsigned long)GetLastError());
      goto fail;
    }
  }
  if (!runin_default_dacl(*out, why, whylen))
    goto fail;
  return 1;

fail:
  CloseHandle(*out);
  *out = NULL;
  return 0;
}

/* Step 4: what the token IS, read back.  logon gets the logon SID.  who is the user it was made for, for the reasons. */
static int runin_token_ok(HANDLE tok, const char* who, const char* group, BYTE* logon, char* why, size_t whylen) {
  TOKEN_ELEVATION el;
  BYTE ibuf[sizeof(TOKEN_MANDATORY_LABEL) + SECURITY_MAX_SID_SIZE];
  TOKEN_MANDATORY_LABEL* tml = (TOKEN_MANDATORY_LABEL*)ibuf;
  BYTE* gbuf = NULL;
  TOKEN_GROUPS* tg;
  BYTE users[SECURITY_MAX_SID_SIZE];
  BYTE acct[SECURITY_MAX_SID_SIZE];
  BOOL have_users = FALSE;
  BOOL have_acct = FALSE;
  BOOL have_logon = FALSE;
  DWORD n = 0;
  DWORD rid;
  DWORD i;
  int ok = 0;

  if (!GetTokenInformation(tok, TokenElevation, &el, sizeof(el), &n) || el.TokenIsElevated) {
    say(why, whylen, "the child's token would be elevated");
    return 0;
  }
  n = 0;
  if (!GetTokenInformation(tok, TokenIntegrityLevel, ibuf, sizeof(ibuf), &n)) {
    say(why, whylen, "the child's integrity could not be read");
    return 0;
  }
  rid = *GetSidSubAuthority(tml->Label.Sid, (DWORD)(*GetSidSubAuthorityCount(tml->Label.Sid) - 1));
  if (rid > SECURITY_MANDATORY_MEDIUM_RID) {
    say(why, whylen, "the child's integrity would be above Medium (is %s in Administrators?)", who);
    return 0;
  }
  if (!group_sid(RUNIN_USERS_GROUP, users) || !group_sid(group, acct)) {
    say(why, whylen, "the groups %s and %s could not be looked up", RUNIN_USERS_GROUP, group);
    return 0;
  }
  n = 0;
  (void)GetTokenInformation(tok, TokenGroups, NULL, 0, &n);
  if ((n == 0) || ((gbuf = (BYTE*)malloc(n)) == NULL) || !GetTokenInformation(tok, TokenGroups, gbuf, n, &n)) {
    say(why, whylen, "the child's groups could not be read");
    goto done;
  }
  tg = (TOKEN_GROUPS*)gbuf;
  for (i = 0; i < tg->GroupCount; i++) {
    DWORD a = tg->Groups[i].Attributes;
    BOOL enabled = (a & SE_GROUP_ENABLED) && !(a & SE_GROUP_USE_FOR_DENY_ONLY);

    if (enabled && EqualSid(tg->Groups[i].Sid, (PSID)runin_admins_sid)) {
      say(why, whylen, "the child's token would hold Administrators (is %s in that group?)", who);
      goto done;
    }
    if (enabled && EqualSid(tg->Groups[i].Sid, (PSID)users))
      have_users = TRUE;
    if (enabled && EqualSid(tg->Groups[i].Sid, (PSID)acct))
      have_acct = TRUE;
    if ((a & SE_GROUP_LOGON_ID) && !have_logon) {
      have_logon = CopySid(SECURITY_MAX_SID_SIZE, (PSID)logon, tg->Groups[i].Sid);
    }
  }
  if (!have_users || !have_acct) {
    say(why, whylen, "the logon did not put %s%s%s in the child's token (design falsifier F2)",
        have_users ? "" : RUNIN_USERS_GROUP, (!have_users && !have_acct) ? " and " : "", have_acct ? "" : group);
    goto done;
  }
  if (!have_logon) {
    say(why, whylen, "the child's token has no logon SID");
    goto done;
  }
  ok = 1;

done:
  if (gbuf != NULL)
    free(gbuf);
  return ok;
}

/* ======================================================================
   Starting and ending a run                                                */

static void run_end(RUNIN_RUN* run) {
  DWORD code = 0;

  if (run->job != NULL)
    TerminateJobObject(run->job, 1);
  if (run->proc != NULL) {
    WaitForSingleObject(run->proc, 5000);
    GetExitCodeProcess(run->proc, &code);
    CloseHandle(run->proc);
  }
  if (run->job != NULL)
    CloseHandle(run->job);
  if (run->srv != NULL)
    CloseHandle(run->srv);
  if (run->store[0] != '\0')
    sdrunin_store_remove(run->store);
  runin_log("run.in debug: run of pid %lu ended (exit %lu); its store is removed", (unsigned long)run->pid,
            (unsigned long)code);
  memset(run, 0, sizeof(*run));
}

static int run_start(const SDRUNIN_REQ* rq, const char* group, RUNIN_RUN* run, char* why, size_t whylen) {
  const char* groups[3];
  const char* who;
  HANDLE imp = NULL;
  HANDLE prim0 = NULL;
  HANDLE prim = NULL;
  PSECURITY_DESCRIPTOR psd = NULL;
  SECURITY_ATTRIBUTES psa;
  char* logon_str = NULL;
  char* user_str = NULL;
  char sddl[512];
  BYTE ubuf[sizeof(TOKEN_USER) + SECURITY_MAX_SID_SIZE];
  DWORD un = 0;
  HANDLE cli = INVALID_HANDLE_VALUE;
  HANDLE inh[3] = {NULL, NULL, NULL};
  BYTE logon[SECURITY_MAX_SID_SIZE];
  char ioname[96];
  char tag[33];
  char cmd[MAX_PATH + 512];
  char dir[MAX_PATH];
  char* slash;
  PSECURITY_DESCRIPTOR iosd = NULL;
  SECURITY_ATTRIBUTES sa;
  OVERLAPPED ov;
  STARTUPINFOEXA six;
  PROCESS_INFORMATION pi;
  JOBOBJECT_EXTENDED_LIMIT_INFORMATION jl;
  SIZE_T alen = 0;
  void* env = NULL;
  void* newenv = NULL;
  int i;
  int ok = 0;

  memset(run, 0, sizeof(*run));
  ZeroMemory(&six, sizeof(six));
  ZeroMemory(&pi, sizeof(pi));
  six.StartupInfo.cb = sizeof(six);

  /* 1.  2 Dec 26 (P2/P3): a USER account's child is its own Windows user (the register's group is sdu_<account>, and an SD user
     account is named after its Windows user); a GROUP account's is sdrunin.  sdrunin_register allowed only those two groups. */
  who = (_strnicmp(group, RUNIN_GROUP_PREFIX, strlen(RUNIN_GROUP_PREFIX)) == 0) ? rq->account : SD_RUNIN_ACCOUNT;
  groups[0] = RUNIN_USERS_GROUP;
  groups[1] = group;
  groups[2] = NULL;
  imp = (HANDLE)win32_s4u_logon_groups(who, groups);
  if (imp == NULL) {
    say(why, whylen,
        "the account %s could not be logged on with the groups %s and %s (for a group account install-service.ps1 makes "
        "%s; the SD service, LocalSystem, is the only process that may do this)",
        who, RUNIN_USERS_GROUP, group, SD_RUNIN_ACCOUNT);
    return 0;
  }
  /* 2. */
  if (!DuplicateTokenEx(imp, TOKEN_ALL_ACCESS, NULL, SecurityImpersonation, TokenPrimary, &prim0)) {
    say(why, whylen, "DuplicateTokenEx failed (error %lu)", (unsigned long)GetLastError());
    goto done;
  }
  if (!runin_unelevate(prim0, &prim, why, whylen))
    goto done;
  /* 3. */
  if (!sdrunin_strip_privileges(prim, why, whylen))
    goto done;
  /* 4. */
  if (!runin_token_ok(prim, who, group, logon, why, whylen))
    goto done;
  /* 5. */
  if (sdrunin_store_make(runin_base, (void*)logon, run->store, sizeof(run->store), why, whylen) != 0)
    goto done;

  /* The child's screen and keyboard: a pipe whose name only SYSTEM may open. */
  if (!random_hex(tag, sizeof(tag), 16) ||
      (snprintf(ioname, sizeof(ioname), "\\\\.\\pipe\\sd-runin-io-%s", tag) >= (int)sizeof(ioname)) ||
      !ConvertStringSecurityDescriptorToSecurityDescriptorA("D:P(A;;GA;;;SY)", SDDL_REVISION_1, &iosd, NULL)) {
    say(why, whylen, "the child's pipe could not be named");
    goto done;
  }
  sa.nLength = sizeof(sa);
  sa.lpSecurityDescriptor = iosd;
  sa.bInheritHandle = FALSE;
  run->srv = CreateNamedPipeA(ioname, PIPE_ACCESS_DUPLEX | FILE_FLAG_OVERLAPPED | FILE_FLAG_FIRST_PIPE_INSTANCE,
                              PIPE_TYPE_BYTE | PIPE_READMODE_BYTE | PIPE_WAIT | PIPE_REJECT_REMOTE_CLIENTS, 1, 65536,
                              65536, 0, &sa);
  if (run->srv == INVALID_HANDLE_VALUE) {
    run->srv = NULL;
    say(why, whylen, "the child's pipe could not be made (error %lu)", (unsigned long)GetLastError());
    goto done;
  }
  cli = CreateFileA(ioname, GENERIC_READ | GENERIC_WRITE, 0, NULL, OPEN_EXISTING, 0, NULL);
  if (cli == INVALID_HANDLE_VALUE) {
    say(why, whylen, "the child's end of its pipe could not be opened (error %lu)", (unsigned long)GetLastError());
    goto done;
  }
  ZeroMemory(&ov, sizeof(ov));
  if ((ov.hEvent = CreateEventA(NULL, TRUE, FALSE, NULL)) != NULL) {
    if (!ConnectNamedPipe(run->srv, &ov) && (GetLastError() == ERROR_IO_PENDING))
      WaitForSingleObject(ov.hEvent, 1000);
    CloseHandle(ov.hEvent);
  }
  /* One inheritable duplicate per descriptor (win32session.c: one handle shared by 0 and 1 breaks the runtime's pipe
     handler and its select). */
  for (i = 0; i < 3; i++) {
    if (!DuplicateHandle(GetCurrentProcess(), cli, GetCurrentProcess(), &inh[i], 0, TRUE, DUPLICATE_SAME_ACCESS)) {
      say(why, whylen, "the child's handles could not be made (error %lu)", (unsigned long)GetLastError());
      goto done;
    }
  }
  six.StartupInfo.dwFlags = STARTF_USESTDHANDLES;
  six.StartupInfo.hStdInput = inh[0];
  six.StartupInfo.hStdOutput = inh[1];
  six.StartupInfo.hStdError = inh[2];
  /* 4 Dec 26 (RELEASE_1.1 424 T9): an EMPTY desktop name, not "winsta0\\default".  The account's token (an S4U network logon made
     in session 0, win32s4ulogon.c) has no rights on the console's interactive station, and a program that loads user32 died
     starting there: clone 201's process audit (c2010640) showed OS.EXECUTE's PowerShell created and exiting 0xc0000142 in 9 ms,
     reported as 127.  "" makes Windows connect the child to the window station of its OWN logon session (Service-0x0-<luid>$),
     made for that logon alone - as for sshd's children, where the same OS.EXECUTE runs.  NOT NULL: NULL inherits the service's
     own station, which the account cannot open either.  Fable decided between this and a station built here (the fallback). */
  six.StartupInfo.lpDesktop = (char*)"";
  /* Exactly these three cross, nothing else of the service's (win32relay.c's correctness point). */
  InitializeProcThreadAttributeList(NULL, 1, 0, &alen);
  six.lpAttributeList = (LPPROC_THREAD_ATTRIBUTE_LIST)HeapAlloc(GetProcessHeap(), 0, alen);
  if ((six.lpAttributeList == NULL) || !InitializeProcThreadAttributeList(six.lpAttributeList, 1, 0, &alen) ||
      !UpdateProcThreadAttribute(six.lpAttributeList, 0, PROC_THREAD_ATTRIBUTE_HANDLE_LIST, inh, sizeof(inh), NULL,
                                 NULL)) {
    if (six.lpAttributeList != NULL) {
      HeapFree(GetProcessHeap(), 0, six.lpAttributeList);
      six.lpAttributeList = NULL;
    }
    say(why, whylen, "the child's handle list could not be made (error %lu)", (unsigned long)GetLastError());
    goto done;
  }

  /* The account's own environment block, less what the run sets, plus TERM, LINES, COLUMNS and the store. */
  if (!CreateEnvironmentBlock(&env, prim, FALSE))
    env = NULL;
  if ((newenv = sdrunin_env(env, run->store, rq->term, rq->cols, rq->rows)) == NULL) {
    say(why, whylen, "the child's environment could not be made");
    goto done;
  }

  /* 6. */
  if ((run->job = CreateJobObjectA(NULL, NULL)) == NULL) {
    say(why, whylen, "the child's job could not be made (error %lu)", (unsigned long)GetLastError());
    goto done;
  }
  /* 2 Dec 26 (P2): no longer a job of ONE process.  In the child the account's switches apply in full, as on Linux, and a program
     that may use OS.EXECUTE or SH must be able to start what they start (design falsifier F6: "if it does, the limit goes, never
     the token").  Everything the child starts is in the job, cannot leave it (no breakaway), and ends with it. */
  ZeroMemory(&jl, sizeof(jl));
  jl.BasicLimitInformation.LimitFlags = JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE | JOB_OBJECT_LIMIT_DIE_ON_UNHANDLED_EXCEPTION;
  if (!SetInformationJobObject(run->job, JobObjectExtendedLimitInformation, &jl, sizeof(jl))) {
    say(why, whylen, "the child's job limits could not be set (error %lu)", (unsigned long)GetLastError());
    goto done;
  }

  /* The child: sd.exe -RUNIN <account>, RUN or DEBUG file program as its one command.  Its working directory is sd.exe's own,
     which the account can read; LOGIN changes to the account's. */
  snprintf(dir, sizeof(dir), "%s", runin_sd_exe);
  if ((slash = strrchr(dir, '\\')) != NULL)
    *slash = '\0';
  if (snprintf(cmd, sizeof(cmd), "\"%s\" -RUNIN %s -QUIET -TERM %s %s %s %s", runin_sd_exe, rq->account, rq->term,
               rq->cmd, rq->file, rq->program) >= (int)sizeof(cmd)) {
    say(why, whylen, "the child's command line is too long");
    goto done;
  }
  /* 2 Dec 26 (P2): the child's process object.  SYSTEM and the child's own user and logon all of it; elevated Administrators
     only query and wait, so the asker (win32runin.c) can read its exit code.  Nobody else. */
  if (!GetTokenInformation(prim, TokenUser, ubuf, sizeof(ubuf), &un) ||
      !ConvertSidToStringSidA(((TOKEN_USER*)ubuf)->User.Sid, &user_str) || !ConvertSidToStringSidA((PSID)logon, &logon_str) ||
      (snprintf(sddl, sizeof(sddl), "D:P(A;;GA;;;SY)(A;;GA;;;%s)(A;;GA;;;%s)(A;;0x%lx;;;BA)", user_str, logon_str,
                (unsigned long)(PROCESS_QUERY_LIMITED_INFORMATION | SYNCHRONIZE)) >= (int)sizeof(sddl)) ||
      !ConvertStringSecurityDescriptorToSecurityDescriptorA(sddl, SDDL_REVISION_1, &psd, NULL)) {
    say(why, whylen, "the child's process security could not be made (error %lu)", (unsigned long)GetLastError());
    goto done;
  }
  psa.nLength = sizeof(psa);
  psa.lpSecurityDescriptor = psd;
  psa.bInheritHandle = FALSE;
  /* 7. */
  if (!CreateProcessAsUserA(prim, runin_sd_exe, cmd, &psa, NULL, TRUE,
                            CREATE_SUSPENDED | CREATE_NO_WINDOW | EXTENDED_STARTUPINFO_PRESENT | CREATE_UNICODE_ENVIRONMENT,
                            newenv, dir, &six.StartupInfo, &pi)) {
    say(why, whylen, "the child could not be started (CreateProcessAsUser error %lu)", (unsigned long)GetLastError());
    goto done;
  }
  if (!AssignProcessToJobObject(run->job, pi.hProcess)) {
    say(why, whylen, "the child could not be put in its job (error %lu); it was not let run", (unsigned long)GetLastError());
    TerminateProcess(pi.hProcess, 1);
    CloseHandle(pi.hThread);
    CloseHandle(pi.hProcess);
    goto done;
  }
  ResumeThread(pi.hThread);
  CloseHandle(pi.hThread);
  run->proc = pi.hProcess;
  run->pid = pi.dwProcessId;
  ok = 1;

done:
  /* The child holds its own copies; the service keeps none of the client end, or the child's exit would never reach
     the relay as the end of its pipe. */
  for (i = 0; i < 3; i++) {
    if (inh[i] != NULL)
      CloseHandle(inh[i]);
  }
  if (cli != INVALID_HANDLE_VALUE)
    CloseHandle(cli);
  if (six.lpAttributeList != NULL) {
    DeleteProcThreadAttributeList(six.lpAttributeList);
    HeapFree(GetProcessHeap(), 0, six.lpAttributeList);
  }
  if (newenv != NULL)
    free(newenv);
  if (env != NULL)
    DestroyEnvironmentBlock(env);
  if (iosd != NULL)
    LocalFree(iosd);
  if (psd != NULL)
    LocalFree(psd);
  if (user_str != NULL)
    LocalFree(user_str);
  if (logon_str != NULL)
    LocalFree(logon_str);
  if (prim != NULL)
    CloseHandle(prim);
  if (prim0 != NULL)
    CloseHandle(prim0);
  if (imp != NULL)
    CloseHandle(imp);
  if (!ok)
    run_end(run);
  return ok;
}

/* ======================================================================
   Who asks                                                                 */

/* An elevated administrator, from the token of the thread that wrote the request.  who gets DOMAIN\name. */
static int runin_client_ok(HANDLE h, char* who, size_t wholen, char* why, size_t whylen) {
  HANDLE tok = NULL;
  TOKEN_ELEVATION el;
  BYTE ubuf[sizeof(TOKEN_USER) + SECURITY_MAX_SID_SIZE];
  BYTE ibuf[sizeof(TOKEN_MANDATORY_LABEL) + SECURITY_MAX_SID_SIZE];
  TOKEN_MANDATORY_LABEL* tml = (TOKEN_MANDATORY_LABEL*)ibuf;
  BYTE* gbuf = NULL;
  TOKEN_GROUPS* tg;
  char name[128];
  char dom[128];
  DWORD nl = sizeof(name);
  DWORD dl = sizeof(dom);
  SID_NAME_USE use;
  DWORD n = 0;
  DWORD rid;
  DWORD i;
  BOOL admin = FALSE;
  int ok = 0;

  snprintf(who, wholen, "?");
  if (ImpersonateNamedPipeClient(h)) {
    if (!OpenThreadToken(GetCurrentThread(), TOKEN_QUERY, TRUE, &tok))
      tok = NULL;
    if (!RevertToSelf()) {
      /* Never go on as somebody else in a LocalSystem process. */
      runin_log("run.in debug: RevertToSelf failed (error %lu) - the service ends", (unsigned long)GetLastError());
      ExitProcess(1);
    }
  }
  if (tok == NULL) {
    say(why, whylen, "the asker could not be identified");
    return 0;
  }
  if (GetTokenInformation(tok, TokenUser, ubuf, sizeof(ubuf), &n) &&
      LookupAccountSidA(NULL, ((TOKEN_USER*)ubuf)->User.Sid, name, &nl, dom, &dl, &use))
    snprintf(who, wholen, "%s\\%s", dom, name);

  n = 0;
  if (!GetTokenInformation(tok, TokenElevation, &el, sizeof(el), &n) || !el.TokenIsElevated) {
    say(why, whylen, "the asker is not an elevated administrator's session");
    goto done;
  }
  n = 0;
  if (!GetTokenInformation(tok, TokenIntegrityLevel, ibuf, sizeof(ibuf), &n)) {
    say(why, whylen, "the asker's integrity could not be read");
    goto done;
  }
  rid = *GetSidSubAuthority(tml->Label.Sid, (DWORD)(*GetSidSubAuthorityCount(tml->Label.Sid) - 1));
  if (rid < SECURITY_MANDATORY_HIGH_RID) {
    say(why, whylen, "the asker is not an elevated administrator's session");
    goto done;
  }
  n = 0;
  (void)GetTokenInformation(tok, TokenGroups, NULL, 0, &n);
  if ((n == 0) || ((gbuf = (BYTE*)malloc(n)) == NULL) || !GetTokenInformation(tok, TokenGroups, gbuf, n, &n)) {
    say(why, whylen, "the asker's groups could not be read");
    goto done;
  }
  tg = (TOKEN_GROUPS*)gbuf;
  for (i = 0; i < tg->GroupCount; i++) {
    if (EqualSid(tg->Groups[i].Sid, (PSID)runin_admins_sid) && (tg->Groups[i].Attributes & SE_GROUP_ENABLED) &&
        !(tg->Groups[i].Attributes & SE_GROUP_USE_FOR_DENY_ONLY))
      admin = TRUE;
  }
  if (!admin) {
    say(why, whylen, "the asker is not an elevated administrator's session");
    goto done;
  }
  ok = 1;

done:
  if (gbuf != NULL)
    free(gbuf);
  CloseHandle(tok);
  return ok;
}

/* ======================================================================
   The pipe                                                                 */

/* One overlapped read or write on h, given ms (INFINITE allowed) to finish, and ended at once by the stop event. */
static BOOL runin_io(HANDLE h, HANDLE ev, BOOL writing, void* buf, DWORD len, DWORD* done, DWORD ms) {
  OVERLAPPED ov;
  HANDLE waits[2];
  BOOL ok;
  DWORD w;

  *done = 0;
  ZeroMemory(&ov, sizeof(ov));
  ov.hEvent = ev;
  ResetEvent(ev);
  ok = writing ? WriteFile(h, buf, len, NULL, &ov) : ReadFile(h, buf, len, NULL, &ov);
  if (!ok && (GetLastError() != ERROR_IO_PENDING))
    return FALSE;
  waits[0] = ev;
  waits[1] = runin_stop_event;
  w = WaitForMultipleObjects(2, waits, FALSE, ms);
  if (w != WAIT_OBJECT_0) {
    CancelIoEx(h, &ov);
    (void)GetOverlappedResult(h, &ov, done, TRUE);
    *done = 0;
    return FALSE;
  }
  return GetOverlappedResult(h, &ov, done, FALSE);
}

static BOOL runin_write_all(HANDLE h, HANDLE ev, const char* buf, DWORD len, DWORD ms) {
  DWORD n;

  while (len > 0) {
    if (!runin_io(h, ev, TRUE, (void*)buf, len, &n, ms) || (n == 0))
      return FALSE;
    buf += n;
    len -= n;
  }
  return TRUE;
}

static DWORD WINAPI runin_flush_thread(LPVOID arg) {
  FlushFileBuffers((HANDLE)arg);
  return 0;
}

/* The child's last screen reaches the asker before the pipe is let go: FlushFileBuffers waits until the asker has read
   everything, and is given RUNIN_FLUSH_MS to do it. */
static void runin_flush(HANDLE h) {
  HANDLE t = CreateThread(NULL, 0, runin_flush_thread, (LPVOID)h, 0, NULL);

  if (t == NULL)
    return;
  if (WaitForSingleObject(t, RUNIN_FLUSH_MS) == WAIT_TIMEOUT) {
    CancelSynchronousIo(t);
    WaitForSingleObject(t, 1000);
  }
  CloseHandle(t);
}

/* Between the asker's pipe h and the child's run->srv, until the child's end closes or the asker's does. */
static void runin_relay(HANDLE h, RUNIN_RUN* run) {
  OVERLAPPED ovc;
  OVERLAPPED ovk;
  HANDLE evc = CreateEventA(NULL, TRUE, FALSE, NULL);
  HANDLE evk = CreateEventA(NULL, TRUE, FALSE, NULL);
  HANDLE evw = CreateEventA(NULL, TRUE, FALSE, NULL);
  HANDLE waits[3];
  char cbuf[RUNIN_IO];
  char kbuf[RUNIN_IO];
  BOOL cpend = FALSE;
  BOOL kpend = FALSE;
  BOOL child_done = FALSE;
  BOOL asker_gone = FALSE;
  ULONGLONG drain_until = 0;
  DWORD n;
  DWORD nw;
  DWORD w;
  DWORD nwait;
  DWORD ms;

  if ((evc == NULL) || (evk == NULL) || (evw == NULL))
    goto out;

  while (!child_done) {
    if (!cpend) {
      ZeroMemory(&ovc, sizeof(ovc));
      ovc.hEvent = evc;
      ResetEvent(evc);
      if (!ReadFile(run->srv, cbuf, sizeof(cbuf), NULL, &ovc) && (GetLastError() != ERROR_IO_PENDING)) {
        child_done = TRUE; /* every copy of the child's end is closed: it has exited */
        break;
      }
      cpend = TRUE;
    }
    if (!asker_gone && !kpend) {
      ZeroMemory(&ovk, sizeof(ovk));
      ovk.hEvent = evk;
      ResetEvent(evk);
      if (!ReadFile(h, kbuf, sizeof(kbuf), NULL, &ovk) && (GetLastError() != ERROR_IO_PENDING)) {
        asker_gone = TRUE;
      } else {
        kpend = TRUE;
      }
      if (asker_gone) {
        TerminateJobObject(run->job, 1);
        drain_until = GetTickCount64() + RUNIN_DRAIN_MS;
      }
    }

    nwait = 0;
    waits[nwait++] = evc;
    waits[nwait++] = runin_stop_event;
    if (kpend)
      waits[nwait++] = evk;
    ms = INFINITE;
    if (asker_gone) {
      ULONGLONG now = GetTickCount64();
      ms = (now >= drain_until) ? 0 : (DWORD)(drain_until - now);
    }
    w = WaitForMultipleObjects(nwait, waits, FALSE, ms);

    if (w == WAIT_OBJECT_0) {                     /* the child wrote, or its end closed */
      cpend = FALSE;
      if (!GetOverlappedResult(run->srv, &ovc, &n, FALSE) || (n == 0)) {
        child_done = TRUE;
      } else if (!asker_gone) {
        if (!runin_write_all(h, evw, cbuf, n, RUNIN_WRITE_MS)) {
          asker_gone = TRUE;
          TerminateJobObject(run->job, 1);
          drain_until = GetTickCount64() + RUNIN_DRAIN_MS;
        }
      }
    } else if (w == WAIT_OBJECT_0 + 1) {          /* the service is stopping */
      TerminateJobObject(run->job, 1);
      break;
    } else if ((w == WAIT_OBJECT_0 + 2) && kpend) { /* the asker typed, or went */
      kpend = FALSE;
      if (!GetOverlappedResult(h, &ovk, &n, FALSE) || (n == 0)) {
        asker_gone = TRUE;
        TerminateJobObject(run->job, 1);
        drain_until = GetTickCount64() + RUNIN_DRAIN_MS;
      } else {
        (void)runin_write_all(run->srv, evw, kbuf, n, RUNIN_KEY_MS);
      }
    } else if (w == WAIT_TIMEOUT) {               /* the asker went and the child has had its time to end */
      break;
    } else {
      TerminateJobObject(run->job, 1);
      break;
    }
  }

  if (cpend) {
    CancelIoEx(run->srv, &ovc);
    (void)GetOverlappedResult(run->srv, &ovc, &nw, TRUE);
  }
  if (kpend) {
    CancelIoEx(h, &ovk);
    (void)GetOverlappedResult(h, &ovk, &nw, TRUE);
  }
  if (!asker_gone)
    runin_flush(h);

out:
  if (evc != NULL)
    CloseHandle(evc);
  if (evk != NULL)
    CloseHandle(evk);
  if (evw != NULL)
    CloseHandle(evw);
}

static void runin_answer(HANDLE h, HANDLE ev, const char* fmt, ...) {
  char line[RUNIN_LINE_MAX];
  va_list ap;
  DWORD n;
  int len;

  va_start(ap, fmt);
  len = vsnprintf(line, sizeof(line) - 1, fmt, ap);
  va_end(ap);
  if ((len < 0) || (len >= (int)sizeof(line) - 1))
    len = (int)sizeof(line) - 2;
  line[len++] = '\n';
  (void)runin_io(h, ev, TRUE, line, (DWORD)len, &n, 2000);
  /* Read before the pipe is let go: DisconnectNamedPipe throws away what the asker has not read, so a refusal would reach
     it as "ended before it answered" (measured by test-runindebug-units.py N7 before this line was here). */
  runin_flush(h);
}

static void runin_serve_one(HANDLE h, HANDLE ev) {
  char line[RUNIN_LINE_MAX + 1];
  char who[260];
  char why[400];
  char group[RUNIN_WORD_MAX + 8];
  SDRUNIN_REQ rq;
  RUNIN_RUN run;
  ULONGLONG until = GetTickCount64() + RUNIN_REQUEST_MS;
  DWORD got = 0;
  DWORD n;
  char* nl = NULL;

  memset(&run, 0, sizeof(run));
  /* The request, one line, read whole and bounded.  ImpersonateNamedPipeClient needs something read first. */
  while (got < RUNIN_LINE_MAX) {
    ULONGLONG now = GetTickCount64();

    if ((now >= until) || !runin_io(h, ev, FALSE, line + got, RUNIN_LINE_MAX - got, &n, (DWORD)(until - now)) ||
        (n == 0))
      return;
    got += n;
    line[got] = '\0';
    if ((nl = memchr(line, '\n', got)) != NULL)
      break;
  }
  if ((nl == NULL) || ((DWORD)(nl - line) + 1 != got) || (strlen(line) != got)) {
    runin_answer(h, ev, "ER the request is not one line, or more was sent before the answer");
    return;
  }
  *nl = '\0';

  if (!runin_client_ok(h, who, sizeof(who), why, sizeof(why))) {
    runin_log("run.in debug: refused %s: %s", who, why);
    runin_answer(h, ev, "ER %s", why);
    return;
  }
  if ((sdrunin_parse(line, &rq, why, sizeof(why)) != 0) ||
      (sdrunin_register(runin_sysdir, rq.account, group, sizeof(group), why, sizeof(why)) != 0)) {
    runin_log("run.in debug: refused %s: %s", who, why);
    runin_answer(h, ev, "ER %s", why);
    return;
  }
  if (!run_start(&rq, group, &run, why, sizeof(why))) {
    runin_log("run.in debug: could not start for %s, account %s: %s", who, rq.account, why);
    runin_answer(h, ev, "ER %s", why);
    return;
  }
  runin_log("run.in %s: %s runs %s %s in account %s; the child is pid %lu as %s with %s and %s, store %s", rq.cmd, who,
            rq.file, rq.program, rq.account, (unsigned long)run.pid,
            (_strnicmp(group, RUNIN_GROUP_PREFIX, strlen(RUNIN_GROUP_PREFIX)) == 0) ? rq.account : SD_RUNIN_ACCOUNT,
            RUNIN_USERS_GROUP, group, run.store);
  runin_answer(h, ev, "OK %lu\t%s", (unsigned long)run.pid, run.store);
  runin_relay(h, &run);
  run_end(&run);
}

static DWORD WINAPI runin_thread(LPVOID arg) {
  int slot = (int)(INT_PTR)arg;
  HANDLE h = runin_pipes[slot];
  HANDLE ev;
  HANDLE waits[2];
  OVERLAPPED ov;
  DWORD n;
  DWORD w;
  BOOL connected;

  if ((ev = CreateEventA(NULL, TRUE, FALSE, NULL)) == NULL)
    return 1;
  waits[0] = ev;
  waits[1] = runin_stop_event;

  while (WaitForSingleObject(runin_stop_event, 0) != WAIT_OBJECT_0) {
    ZeroMemory(&ov, sizeof(ov));
    ov.hEvent = ev;
    ResetEvent(ev);
    connected = ConnectNamedPipe(h, &ov);
    if (!connected) {
      switch (GetLastError()) {
        case ERROR_PIPE_CONNECTED:
          connected = TRUE;
          break;
        case ERROR_IO_PENDING:
          w = WaitForMultipleObjects(2, waits, FALSE, INFINITE);
          if (w == WAIT_OBJECT_0) {
            connected = GetOverlappedResult(h, &ov, &n, FALSE);
          } else {
            CancelIoEx(h, &ov);
            (void)GetOverlappedResult(h, &ov, &n, TRUE);
          }
          break;
        case ERROR_NO_DATA:
          break;
        default:
          Sleep(100);
          break;
      }
    }
    if (connected && (WaitForSingleObject(runin_stop_event, 0) != WAIT_OBJECT_0))
      runin_serve_one(h, ev);
    DisconnectNamedPipe(h);
  }
  CloseHandle(ev);
  return 0;
}

/* ======================================================================
   Starting and stopping                                                    */

static void runin_release(void) {
  int i;

  for (i = 0; i < RUNIN_INSTANCES; i++) {
    if ((runin_pipes[i] != NULL) && (runin_pipes[i] != INVALID_HANDLE_VALUE))
      CloseHandle(runin_pipes[i]);
    runin_pipes[i] = NULL;
  }
  if (runin_stop_event != NULL)
    CloseHandle(runin_stop_event);
  runin_stop_event = NULL;
  if (runin_pipe_sd != NULL)
    LocalFree(runin_pipe_sd);
  if (runin_pipe_acl != NULL)
    LocalFree(runin_pipe_acl);
  runin_pipe_sd = NULL;
  runin_pipe_acl = NULL;
  DeleteCriticalSection(&runin_cs);
}

int sdrunin_start(const char* pipe_name, const char* sysdir, const char* store_base, const char* sd_exe,
                  sdrunin_log_fn log) {
  EXPLICIT_ACCESSA ea[2];
  SECURITY_ATTRIBUTES sa;
  char why[400];
  int i;

  runin_log = (log != NULL) ? log : runin_nolog;
  if (runin_running)
    return 0;
  if ((pipe_name == NULL) || (sysdir == NULL) || (store_base == NULL) || (sd_exe == NULL) ||
      (strlen(pipe_name) >= sizeof(runin_pipe_name)) || (strlen(sysdir) >= sizeof(runin_sysdir) - 80) ||
      (strlen(store_base) >= sizeof(runin_base) - 40) || (strlen(sd_exe) >= sizeof(runin_sd_exe))) {
    runin_log("run.in debug: not started - no pipe name, system directory, store or sd.exe");
    return -1;
  }
  strcpy(runin_pipe_name, pipe_name);
  strcpy(runin_sysdir, sysdir);
  strcpy(runin_base, store_base);
  strcpy(runin_sd_exe, sd_exe);
  InitializeCriticalSection(&runin_cs);
  ZeroMemory(runin_pipes, sizeof(runin_pipes));
  runin_nthreads = 0;

  if (!runin_well_known_sids()) {
    runin_log("run.in debug: not started - the well-known SIDs could not be made");
    runin_release();
    return -1;
  }
  /* The store's base is made (or put right) now, so that the first run does not find somebody else's. */
  if (store_base_ready(runin_base, why, sizeof(why)) != 0) {
    runin_log("run.in debug: not started - %s", why);
    runin_release();
    return -1;
  }

  /* The pipe: this process's own user all (LocalSystem - and the only one that may make another instance of the name),
     Administrators read and write.  Nobody else is in it. */
  ZeroMemory(ea, sizeof(ea));
  ea[0].grfAccessPermissions = FILE_ALL_ACCESS;
  ea[0].Trustee.ptstrName = (LPSTR)runin_own_sid;
  ea[1].grfAccessPermissions = RUNIN_PIPE_GRANT;
  ea[1].Trustee.ptstrName = (LPSTR)runin_admins_sid;
  for (i = 0; i < 2; i++) {
    ea[i].grfAccessMode = SET_ACCESS;
    ea[i].grfInheritance = NO_INHERITANCE;
    ea[i].Trustee.TrusteeForm = TRUSTEE_IS_SID;
    ea[i].Trustee.TrusteeType = TRUSTEE_IS_UNKNOWN;
  }
  runin_pipe_sd = LocalAlloc(LPTR, SECURITY_DESCRIPTOR_MIN_LENGTH);
  if ((SetEntriesInAclA(2, ea, NULL, &runin_pipe_acl) != ERROR_SUCCESS) || (runin_pipe_sd == NULL) ||
      !InitializeSecurityDescriptor(runin_pipe_sd, SECURITY_DESCRIPTOR_REVISION) ||
      !SetSecurityDescriptorDacl(runin_pipe_sd, TRUE, runin_pipe_acl, FALSE) ||
      !SetSecurityDescriptorControl(runin_pipe_sd, SE_DACL_PROTECTED, SE_DACL_PROTECTED) ||
      !SetSecurityDescriptorOwner(runin_pipe_sd, (PSID)runin_own_sid, FALSE)) {
    runin_log("run.in debug: not started - the pipe's security descriptor could not be built (error %lu)",
              (unsigned long)GetLastError());
    runin_release();
    return -1;
  }
  if ((runin_stop_event = CreateEventA(NULL, TRUE, FALSE, NULL)) == NULL) {
    runin_release();
    return -1;
  }
  sa.nLength = sizeof(sa);
  sa.lpSecurityDescriptor = runin_pipe_sd;
  sa.bInheritHandle = FALSE;
  for (i = 0; i < RUNIN_INSTANCES; i++) {
    runin_pipes[i] = CreateNamedPipeA(runin_pipe_name,
                                      PIPE_ACCESS_DUPLEX | FILE_FLAG_OVERLAPPED | ((i == 0) ? FILE_FLAG_FIRST_PIPE_INSTANCE : 0),
                                      PIPE_TYPE_BYTE | PIPE_READMODE_BYTE | PIPE_WAIT | PIPE_REJECT_REMOTE_CLIENTS,
                                      RUNIN_INSTANCES, 65536, 4096, 0, &sa);
    if (runin_pipes[i] == INVALID_HANDLE_VALUE) {
      runin_log("run.in debug: not started - %s could not be made (error %lu%s)", runin_pipe_name,
                (unsigned long)GetLastError(), (i == 0) ? "; another process may hold the name" : "");
      runin_pipes[i] = NULL;
      runin_release();
      return -1;
    }
  }
  for (i = 0; i < RUNIN_INSTANCES; i++) {
    runin_threads[i] = CreateThread(NULL, 0, runin_thread, (LPVOID)(INT_PTR)i, 0, NULL);
    if (runin_threads[i] == NULL)
      break;
    runin_nthreads++;
  }
  if (runin_nthreads == 0) {
    runin_release();
    return -1;
  }
  runin_running = TRUE;
  runin_log("run.in debug: serving %s with %d instance(s); the child is %s as %s, stores under %s", runin_pipe_name,
            runin_nthreads, runin_sd_exe, SD_RUNIN_ACCOUNT, runin_base);
  return 0;
}

void sdrunin_stop(void) {
  int i;

  if (!runin_running)
    return;
  SetEvent(runin_stop_event);
  if (WaitForMultipleObjects((DWORD)runin_nthreads, runin_threads, TRUE, RUNIN_STOP_MS) == WAIT_TIMEOUT)
    runin_log("run.in debug: a serving thread did not end in %d seconds", RUNIN_STOP_MS / 1000);
  for (i = 0; i < runin_nthreads; i++)
    CloseHandle(runin_threads[i]);
  runin_nthreads = 0;
  runin_running = FALSE;
  runin_release();
  runin_log("run.in debug: stopped");
}

/* END-CODE */
