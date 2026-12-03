/* WIN32OWNER.C
 * What SDSYS makes in a USER account belongs to that account's Windows user (RELEASE_1.1 422, spec B4)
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
 * 02 Dec 26 Windows port - written.  Spec parity/account-work-spec.md, B4 (draft 2, agreed with Linux, mail 1705/1750): the owner, 2 Dec
 *           2026, "I can't imagine that sdsys would own files that are created by a different account in their own directory".  A file
 *           SDSYS's session makes inside a user account (a program, its object, a catalogue entry, a new file and its subfiles) is created
 *           with SDSYS (or Administrators) as its Windows owner.  Access is already right - the account directory's inheritable entry
 *           gives the account's group Modify (create_account) - so only the owner is changed, and only where it is still SDSYS's.
 *           Linux does the same with a chown through its root helper.
 * 03 Dec 26 Windows port - the walk uses the wide calls (RELEASE_1.1 426, am1209 T8): the ANSI ones turned MSYS2's U+F0xx names for
 *           q?x, a|b and hi<c8> into '?', and the walk stopped at error 123, giving the import's files to nobody.  A drive path
 *           is walked as \\?\ with backslashes, so an entry past 259 characters is reached, not a stop (Fable's review).
 * END-HISTORY
 *
 * START-DESCRIPTION:
 *
 * This file includes windows.h and NO SD header, as win32gcat.c does and for the same reason.
 *
 * win32_account_owner(winpath, user, why, whylen) gives PATH, and when it is a directory everything below it to a depth of two
 * (an account's files are at most two levels down: bp\prog, bp.out\prog, cat\x, file\%0), the Windows owner USER - but only an
 * entry whose owner is still THIS PROCESS'S OWN USER or BUILTIN\Administrators (what an elevated SDSYS creates with).  Anything
 * owned by anybody else is left alone.  A reparse point (a link or junction) is never followed and never changed.  Setting an
 * owner other than oneself needs SeRestorePrivilege, which an elevated administrator holds disabled; it is enabled for the
 * call and put back.  Answers the number of entries changed (0 or more), or -1 with WHY.
 *
 * END-DESCRIPTION
 */

#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <aclapi.h>
#include <sddl.h>
#include <stdio.h>
#include <string.h>
#include <wchar.h>

#include "win32owner.h"

#define OWNER_DEPTH 2
#define OWNER_PATHMAX 1024 /* wide characters; an account path plus two levels */

static void owner_why(char *why, size_t whylen, const char *what, DWORD err) {
  if ((why != NULL) && (whylen > 0))
    snprintf(why, whylen, "%s (Windows error %lu)", what, (unsigned long)err);
}

/* is SID this process's own user, or BUILTIN\Administrators? */
static int owner_is_ours(PSID owner, PSID self, PSID admins) {
  if (owner == NULL)
    return 0;
  return ((self != NULL) && EqualSid(owner, self)) || ((admins != NULL) && EqualSid(owner, admins));
}

static int owner_one(const wchar_t *path, PSID target, PSID self, PSID admins, int *changed, char *why, size_t whylen) {
  PSID owner = NULL;
  PSECURITY_DESCRIPTOR sd = NULL;
  DWORD rc;

  rc = GetNamedSecurityInfoW(path, SE_FILE_OBJECT, OWNER_SECURITY_INFORMATION, &owner, NULL, NULL, NULL, &sd);
  if (rc != ERROR_SUCCESS) {
    owner_why(why, whylen, "the owner could not be read", rc);
    return -1;
  }
  if (owner_is_ours(owner, self, admins) && !EqualSid(owner, target)) {
    rc = SetNamedSecurityInfoW((LPWSTR)path, SE_FILE_OBJECT, OWNER_SECURITY_INFORMATION, target, NULL, NULL, NULL);
    if (rc != ERROR_SUCCESS) {
      LocalFree(sd);
      owner_why(why, whylen, "the owner could not be set", rc);
      return -1;
    }
    (*changed)++;
  }
  LocalFree(sd);
  return 0;
}

/* Wide throughout (03 Dec 26): a record id with a character Windows reserves (q?x, a|b, a byte above 127) is a file MSYS2 names
 * with U+F000 + byte; the ANSI calls return that character as '?', and the path built from it is refused with error 123. */
static int owner_walk(const wchar_t *path, int depth, PSID target, PSID self, PSID admins, int *changed, char *why, size_t whylen) {
  DWORD attr = GetFileAttributesW(path);
  wchar_t pattern[OWNER_PATHMAX + 4];
  wchar_t sub[OWNER_PATHMAX + 1];
  WIN32_FIND_DATAW fd;
  HANDLE h;

  if (attr == INVALID_FILE_ATTRIBUTES) {
    owner_why(why, whylen, "the path could not be read", GetLastError());
    return -1;
  }
  if (attr & FILE_ATTRIBUTE_REPARSE_POINT)
    return 0; /* never a link or a junction, nor anything through one */
  if (owner_one(path, target, self, admins, changed, why, whylen) != 0)
    return -1;
  if (!(attr & FILE_ATTRIBUTE_DIRECTORY) || (depth >= OWNER_DEPTH))
    return 0;
  if (wcslen(path) + 2 > OWNER_PATHMAX)
    return 0;
  wcscpy(pattern, path);
  wcscat(pattern, L"\\*");
  h = FindFirstFileW(pattern, &fd);
  if (h == INVALID_HANDLE_VALUE)
    return 0;
  do {
    if (!wcscmp(fd.cFileName, L".") || !wcscmp(fd.cFileName, L".."))
      continue;
    if (wcslen(path) + 1 + wcslen(fd.cFileName) > OWNER_PATHMAX)
      continue;
    wcscpy(sub, path);
    wcscat(sub, L"\\");
    wcscat(sub, fd.cFileName);
    if (owner_walk(sub, depth + 1, target, self, admins, changed, why, whylen) != 0) {
      FindClose(h);
      return -1;
    }
  } while (FindNextFileW(h, &fd));
  FindClose(h);
  return 0;
}

/* enable or put back one privilege of this process's token; answers the previous state through OLD */
static int owner_privilege(const char *name, int enable, TOKEN_PRIVILEGES *old, DWORD *oldlen) {
  HANDLE tok;
  TOKEN_PRIVILEGES tp;
  LUID luid;
  int ok;

  if (!OpenProcessToken(GetCurrentProcess(), TOKEN_ADJUST_PRIVILEGES | TOKEN_QUERY, &tok))
    return 0;
  if (!LookupPrivilegeValueA(NULL, name, &luid)) {
    CloseHandle(tok);
    return 0;
  }
  tp.PrivilegeCount = 1;
  tp.Privileges[0].Luid = luid;
  tp.Privileges[0].Attributes = enable ? SE_PRIVILEGE_ENABLED : 0;
  ok = AdjustTokenPrivileges(tok, FALSE, &tp, sizeof(*old), old, oldlen) && (GetLastError() == ERROR_SUCCESS);
  CloseHandle(tok);
  return ok;
}

int win32_account_owner(const char *winpath, const char *user, char *why, size_t whylen) {
  BYTE target[SECURITY_MAX_SID_SIZE];
  DWORD tlen = sizeof(target);
  char domain[256];
  DWORD dlen = sizeof(domain);
  SID_NAME_USE use;
  BYTE admins[SECURITY_MAX_SID_SIZE];
  DWORD alen = sizeof(admins);
  HANDLE tok;
  BYTE tubuf[512];
  DWORD tulen = 0;
  PSID self = NULL;
  TOKEN_PRIVILEGES old;
  DWORD oldlen = 0;
  int changed = 0;
  int rc;

  if ((winpath == NULL) || (winpath[0] == '\0') || (user == NULL) || (user[0] == '\0')) {
    owner_why(why, whylen, "no path or no user", ERROR_INVALID_PARAMETER);
    return -1;
  }
  if (!LookupAccountNameA(NULL, user, (PSID)target, &tlen, domain, &dlen, &use) || (use != SidTypeUser)) {
    owner_why(why, whylen, "the account's Windows user was not found", GetLastError());
    return -1;
  }
  if (!CreateWellKnownSid(WinBuiltinAdministratorsSid, NULL, (PSID)admins, &alen)) {
    owner_why(why, whylen, "the Administrators group could not be named", GetLastError());
    return -1;
  }
  if (OpenProcessToken(GetCurrentProcess(), TOKEN_QUERY, &tok)) {
    if (GetTokenInformation(tok, TokenUser, tubuf, sizeof(tubuf), &tulen))
      self = ((TOKEN_USER *)tubuf)->User.Sid;
    CloseHandle(tok);
  }
  if (!owner_privilege(SE_RESTORE_NAME, 1, &old, &oldlen)) {
    owner_why(why, whylen, "SeRestorePrivilege could not be enabled (not an elevated administrator)", GetLastError());
    return -1;
  }
  {
    wchar_t wpath[OWNER_PATHMAX + 1];
    wchar_t *wp;
    size_t k;
    /* "\\?\" before a drive path (Fable's review, 3 Dec 26): a sub-path past 259 characters would otherwise fail GetFileAttributesW
       and stop the walk; the prefix needs backslashes throughout. */
    wcscpy(wpath, L"\\\\?\\");
    wp = wpath + 4;
    if (MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, winpath, -1, wp, OWNER_PATHMAX + 1 - 4) == 0)
      MultiByteToWideChar(CP_ACP, 0, winpath, -1, wp, OWNER_PATHMAX + 1 - 4);
    wpath[OWNER_PATHMAX] = L'\0';
    for (k = 0; wp[k] != L'\0'; k++)
      if (wp[k] == L'/')
        wp[k] = L'\\';
    if (!((((wp[0] >= L'A') && (wp[0] <= L'Z')) || ((wp[0] >= L'a') && (wp[0] <= L'z'))) && (wp[1] == L':') && (wp[2] == L'\\')))
      wp = wpath + 4; /* not a drive path (a UNC or relative one): no prefix */
    else
      wp = wpath;
    rc = owner_walk(wp, 0, (PSID)target, self, (PSID)admins, &changed, why, whylen);
  }
  if (oldlen > 0) {
    HANDLE t2;
    if (OpenProcessToken(GetCurrentProcess(), TOKEN_ADJUST_PRIVILEGES, &t2)) {
      AdjustTokenPrivileges(t2, FALSE, &old, 0, NULL, NULL); /* put back what it was */
      CloseHandle(t2);
    }
  }
  return (rc == 0) ? changed : -1;
}
