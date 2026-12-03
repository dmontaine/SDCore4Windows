/* WIN32OWNER.H - see win32owner.c (02 Dec 26 Windows port, RELEASE_1.1 422, spec B4).  No SD header, no windows.h: plain C types only. */

#ifndef WIN32OWNER_H
#define WIN32OWNER_H

#include <stddef.h>

/* Give WINPATH (and, for a directory, everything below it to a depth of two) the Windows owner USER, where the owner is still this
   process's own user or BUILTIN\Administrators.  Links are never followed.  Answers the number changed, or -1 with WHY. */
int win32_account_owner(const char *winpath, const char *user, char *why, size_t whylen);

#endif
