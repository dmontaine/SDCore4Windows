/* WIN32VT.C
 * Turn on the Windows console's ANSI/VT processing, so the escape sequences SD
 * already emits actually do something.
 *
 * 26 Aug 26 Windows port - written after the owner found that clear-screen and
 * cursor positioning worked when SD was started from cmd.exe and did nothing
 * when it was started from PowerShell.
 *
 * WHY THAT HAPPENS, AND IT IS NOTHING TO DO WITH POWERSHELL BEING DIFFERENT AT
 * SD.  The default terminal type is "windows", a clone of xterm, so everything
 * SD draws with goes out as ANSI - terminfo.src:318 gives clear=\E[H\E[J and
 * cup=\E[%i%p1%d;%p2%dH.  Whether the console ACTS on those is one flag on the
 * screen buffer, ENABLE_VIRTUAL_TERMINAL_PROCESSING, and it is off unless some
 * program turns it on.  cmd.exe turns it on.  WINDOWS POWERSHELL 5.1 DOES NOT
 * - PowerShell 7 does, which is why this can look intermittent across machines.
 * The flag lives on the buffer, not the process, so SD inherited whatever its
 * launcher happened to leave there and had no opinion of its own.
 *
 * ***SD NEVER CALLED SetConsoleMode ANYWHERE.***  It relied entirely on being
 * started by something that had.
 *
 * WHY THIS IS NOT THE CHANGE THAT WAS REVERTED ON 23 Aug 2026, which matters
 * because that revert is in HISTORY.md and reads like a rule against touching
 * the Console API at all.  That leg replaced linuxio.c's SIX termios calls -
 * INPUT: canonical mode and echo - with the Console API, and failed because
 * Cygwin's tty layer implements termios in USERSPACE and sits in front of the
 * console, so the password prompt echoed in clear.  This touches none of that.
 * It sets ONE OUTPUT flag, adds nothing and removes nothing, and leaves every
 * termios call exactly where it is.  Different handle, different direction,
 * different layer.
 *
 * IT IS ITS OWN FILE BECAUSE windows.h DOES NOT BELONG IN linuxio.c.  That
 * file includes netdb.h, sys/socket.h and sys/un.h; windows.h redefines enough
 * of the socket world to make a mess of them.  win32sem.c, win32peer.c and the
 * rest exist for exactly this reason and this follows them.
 *
 * ***IT FAILS QUIETLY AND THAT IS DELIBERATE.***  A session with no console at
 * all - a phantom, an API server, output redirected to a file - has nothing to
 * set, and an older Windows will refuse the flag.  None of those is a reason
 * to stop SD starting, and none of them wants an error on the screen either.
 * The caller is told whether it worked and does not currently care.
 */

#include <windows.h>
#include <shellapi.h> /* 21 Nov 26: SHELLEXECUTEINFOW, for own_window()'s SDSYS step (RELEASE_1.1 374) */
#include <string.h>
#include <wchar.h>
#include <fcntl.h>  /* 11 Dec 26: open(), for phantom_leave_console() (RELEASE_1.1 469) */
#include <unistd.h> /* 11 Dec 26: isatty(), dup2(), close() */

/* ======================================================================
   phantom_leave_console()  -  a phantom has no console of its parent's

   11 Dec 26 Windows port - RELEASE_1.1 469 (a user's report on WC2.0-1, Google group 7-8 Dec; measured here the same
   day: a phantom typed in an SD window had that window's console host, 12084, as the session did).  THE PHANTOM CALLS
   THIS ITSELF, from sd.c right after comlin() (is_phantom), before the shared segment is bound or the terminal is used.
   op_phantom()'s child keeps fds 0-2 (daemon(1, 1)) and release_pipe_fds() gives back only a pipe, so a phantom typed
   at a terminal kept the session's window - its fds and, on Windows, the console itself, which every process it starts
   inherits.  OS.EXECUTE's PowerShell then sat on the session's window: the session froze from the PHANTOM command on,
   the command returned minutes late or never, and closing the window ended the phantom with it.  A phantom's output
   goes to its COMO file; it needs no window.

   NOT BEFORE THE EXEC, MEASURED 11 Dec: called in op_phantom()'s child before execle() (the first build of this fix),
   FreeConsole() succeeded and the exec'd phantom was on the window's console again - the MSYS2 runtime (3.6.10)
   attaches the new process.  A test program of the same shape (fork, daemon, execl, then OS.EXECUTE's fork + execv of
   cmd.exe) gave: leaving before the exec, the phantom shared the session's console host; leaving in the exec'd process,
   the phantom had none, and cmd.exe got a console of its own (not the session's) and no visible window.

   Each of 0-2 that is a terminal is reopened on /dev/null (read for 0, write for 1 and 2), as release_pipe_fds() does
   for a pipe; a file or socket is kept.  Then FreeConsole().  OS DEVIATION: Linux's phantom keeps its tty, where no
   shell command takes the session's input; Windows shares the console itself.  Fails quietly: a phantom with no
   console has nothing to leave. */

void phantom_leave_console(void) {
  int fd;

  for (fd = 0; fd <= 2; fd++) {
    if (!isatty(fd))
      continue;
    int null_fd = open("/dev/null", (fd == 0) ? O_RDONLY : O_WRONLY);
    if (null_fd < 0)
      continue;
    if (null_fd != fd) {
      dup2(null_fd, fd);
      close(null_fd);
    }
  }
  FreeConsole();
}

#ifndef ENABLE_VIRTUAL_TERMINAL_PROCESSING
/* Present since Windows 10 1511.  Defined here so an older SDK still builds;
   the runtime call is what decides, not the header. */
#define ENABLE_VIRTUAL_TERMINAL_PROCESSING 0x0004
#endif

static HANDLE vt_handle = INVALID_HANDLE_VALUE;
static DWORD vt_saved_mode = 0;
static int vt_changed = 0;

/* ======================================================================
   enable_console_vt()  -  ask the console to interpret ANSI escapes.

   Returns 1 if VT processing is on when this returns - whether or not this
   call is what turned it on - and 0 if there is no console to ask.         */

int enable_console_vt(void) {
  HANDLE h;
  DWORD mode;

  h = GetStdHandle(STD_OUTPUT_HANDLE);
  if ((h == NULL) || (h == INVALID_HANDLE_VALUE))
    return 0;

  /* Not a console - a pipe, a file, a Cygwin pty.  GetConsoleMode is how you
     find that out, and there is nothing to set in any of those cases.  A
     Cygwin pty needs nothing anyway: mintty interprets the escapes itself. */
  if (!GetConsoleMode(h, &mode))
    return 0;

  if (mode & ENABLE_VIRTUAL_TERMINAL_PROCESSING)
    return 1; /* Somebody already did - cmd.exe, or a previous SD. */

  if (!SetConsoleMode(h, mode | ENABLE_VIRTUAL_TERMINAL_PROCESSING))
    return 0; /* Refused.  Older Windows, or a redirected handle. */

  /* Remembered so shut_console() can put the console back as it was found.
     LEAVING IT ON WOULD BE HARMLESS AND STILL WRONG: the flag belongs to the
     window, which outlives this process, and a program that changes something
     it did not own should hand it back. */
  vt_handle = h;
  vt_saved_mode = mode;
  vt_changed = 1;
  return 1;
}

/* ======================================================================
   restore_console_vt()  -  put the mode back, if this process changed it.  */

void restore_console_vt(void) {
  if (vt_changed) {
    SetConsoleMode(vt_handle, vt_saved_mode);
    vt_changed = 0;
  }
}

/* ======================================================================
   console_window_cells()  -  the console WINDOW's size, as Windows has it now.

   10 Nov 26 Windows port - RELEASE_1.1 212.  The owner, 10 Nov: after Windows
   Terminal's F11 (full screen) the page did not grow to the new size, while
   the maximize button made it grow.  The tty's TIOCGWINSZ answer, which
   linuxio.c asks, is the MSYS2 runtime's, and it is brought up to date only
   when the runtime handles console input; F11 is the terminal's own key and
   sends SD no input, while a click on the maximize button does.  This asks
   the console itself: the visible window (srWindow), not the buffer, which
   can be taller.  Returns 1 and the size, or 0 when there is no console (an
   ssh session, a pipe, a file) - the caller then keeps the tty's answer.   */

int console_window_cells(int* cols, int* rows) {
  HANDLE h;
  CONSOLE_SCREEN_BUFFER_INFO info;
  int c;
  int r;

  h = GetStdHandle(STD_OUTPUT_HANDLE);
  if ((h == NULL) || (h == INVALID_HANDLE_VALUE))
    return 0;
  if (!GetConsoleScreenBufferInfo(h, &info))
    return 0;
  c = info.srWindow.Right - info.srWindow.Left + 1;
  r = info.srWindow.Bottom - info.srWindow.Top + 1;
  if ((c <= 0) || (r <= 0))
    return 0;
  *cols = c;
  *rows = r;
  return 1;
}

/* ======================================================================
   grow_console_window()  -  make a small classic console window big enough
   for SD's full-screen pages.

   10 Nov 26 Windows port - RELEASE_1.1 215.  A console window opens at 120
   by 30, from the Start menu shortcut or a typed sd, and HOME, the IDE, CED
   and the toolkit take 140 by 43 at least, so an account that starts in HOME
   was refused, and on Core signed out (S.164).  The owner, 10 Nov, chose
   "SD grows its window": at start-up a CLASSIC console window smaller than
   want_cols by want_rows is made that size, or as big as the screen allows
   with the current font (GetLargestConsoleWindowSize).

   IT NEVER SHRINKS A WINDOW, and it acts only when all of these hold:
   - input and output are both a console: a script feeding SD, or reading
     its output, keeps the window it has;
   - the window is conhost's own (class ConsoleWindowClass).  Windows
     Terminal's sessions run on a pseudo console whose window is a hidden
     stand-in: the size there belongs to the terminal, and a program that
     resizes the buffer under it leaves the terminal and the buffer out of
     step.  So Windows Terminal is left alone, and its window is the person's
     to size.
   user32.dll is loaded here, for GetClassNameA only, rather than linked, so
   sd.exe's list of the DLLs it imports does not change.

   The buffer grows first (a window cannot be wider or taller than its
   buffer), then the window; the buffer's scrollback is kept.  Returns 1 if
   the window was made bigger, 0 if nothing was done.                      */

typedef int(WINAPI* class_name_fn)(HWND, LPSTR, int);

int grow_console_window(int want_cols, int want_rows) {
  HANDLE out;
  HANDLE in;
  DWORD mode;
  HWND w;
  HMODULE user32;
  class_name_fn class_name;
  char cls[64];
  int n;
  CONSOLE_SCREEN_BUFFER_INFO info;
  COORD largest;
  COORD buf;
  SMALL_RECT r;
  int cols;
  int rows;
  int c;

  out = GetStdHandle(STD_OUTPUT_HANDLE);
  in = GetStdHandle(STD_INPUT_HANDLE);
  if ((out == NULL) || (out == INVALID_HANDLE_VALUE) || (in == NULL) || (in == INVALID_HANDLE_VALUE))
    return 0;
  if (!GetConsoleMode(in, &mode)) /* input is not a console: a script */
    return 0;
  if (!GetConsoleScreenBufferInfo(out, &info)) /* nor is output */
    return 0;

  w = GetConsoleWindow();
  if (w == NULL)
    return 0;
  user32 = LoadLibraryA("user32.dll");
  if (user32 == NULL)
    return 0;
  class_name = (class_name_fn)(void (*)(void))GetProcAddress(user32, "GetClassNameA");
  n = (class_name == NULL) ? 0 : class_name(w, cls, (int)sizeof(cls));
  FreeLibrary(user32);
  if ((n <= 0) || (lstrcmpA(cls, "ConsoleWindowClass") != 0))
    return 0; /* not conhost's window: Windows Terminal, or something else */

  cols = info.srWindow.Right - info.srWindow.Left + 1;
  rows = info.srWindow.Bottom - info.srWindow.Top + 1;
  if ((cols >= want_cols) && (rows >= want_rows))
    return 0;

  largest = GetLargestConsoleWindowSize(out);
  c = want_cols;
  if (c > largest.X)
    c = largest.X;
  if (c < cols)
    c = cols;
  n = want_rows;
  if (n > largest.Y)
    n = largest.Y;
  if (n < rows)
    n = rows;
  if ((c == cols) && (n == rows))
    return 0; /* the screen takes no more */

  buf = info.dwSize;
  if (buf.X < c)
    buf.X = (SHORT)c;
  if (buf.Y < n)
    buf.Y = (SHORT)n;
  if ((buf.X != info.dwSize.X) || (buf.Y != info.dwSize.Y)) {
    if (!SetConsoleScreenBufferSize(out, buf))
      return 0;
  }

  r.Left = 0;
  r.Right = (SHORT)(c - 1);
  r.Top = info.srWindow.Top;
  if (r.Top + n > buf.Y)
    r.Top = (SHORT)(buf.Y - n);
  r.Bottom = (SHORT)(r.Top + n - 1);
  if (!SetConsoleWindowInfo(out, TRUE, &r))
    return 0;
  return 1;
}

/* ======================================================================
   console_write_direct()  -  a console session's output handed to Windows.

   12 Nov 26 Windows port - SOLO 63 (both products).  The owner: every
   full-screen page took 3 to 5 seconds to draw in a classic console window
   and was instant in Windows Terminal.  MEASURED, not assumed (strace of
   Core and Solo, and a probe built with this runtime, both 12 Nov 26): a
   page is about 500 writes of 30 to 180 bytes; through the MSYS2 runtime's
   console layer (fhandler_console) each cost about 9 ms of SD's output in a
   classic console, while the probe's own writes cost 0.07 ms there and
   WriteConsoleW 0.01 ms in every console state tried (raw tty, mouse
   reporting, polling).  Batching does not help: one large write through the
   runtime cost what the small ones did.  So the bytes go to WriteConsoleW.

   NOT THE REVERTED CHANGE OF 23 Aug 26 (the header above): output only; the
   termios calls and the runtime's input side are untouched.  And what the
   runtime's input side depends on still reaches it: a write that switches a
   terminal mode the input side reads (mouse reporting and bracketed paste,
   from $sl_mouse, application cursor keys; mode_switch_for_runtime() below)
   returns 0 and goes through write(), so the runtime sees it as before.

   SD's text is UTF-8 (the runtime's own charset, which converted it before);
   a character split across two writes is held back until the next.
   Returns 1 when the bytes were written here, 0 when the caller is to use
   write() - no console (ssh, a pipe, a file), a mode switch, or a refusal. */

/* After "ESC [ ?": 1 when the sequence is a DEC mode set or reset (final h or l) naming a mode other than 25 (cursor shown),
   12 (cursor blink) and 7 (line wrap) - mouse reporting, bracketed paste, application cursor keys and the rest, which change
   what the runtime's input side delivers.  The cursor's own (the windows entry's civis and cnorm, ESC[?25l ESC[?1c, sent around
   every page update) and anything that is not h or l (ESC[?1c) are the console's alone: 0.  Measured 12 Nov 26 (the owner): with
   every ESC [ ? handed to the runtime, a page still took a third to half a second, each such write costing what all did before.
   16 Nov 26 - RELEASE_1.1 305: 1049 (the alternate screen buffer, which SCREEN OPEN CLEAR enters in SD's own window) is the console's
   too: it changes nothing the runtime's input side reads, and WriteConsoleW is the path the reflow probe measured it on. */
static int mode_switch_for_runtime(const char* q, int n) {
  int i = 0;
  int v;
  int other = 0;

  while (i < n) {
    if ((q[i] < '0') || (q[i] > '9'))
      return 1; /* not a number list: hand it over, to be safe */
    v = 0;
    while ((i < n) && (q[i] >= '0') && (q[i] <= '9')) {
      v = v * 10 + (q[i] - '0');
      i++;
    }
    if ((v != 25) && (v != 12) && (v != 7) && (v != 1049))
      other = 1;
    if (i >= n)
      return 1; /* cut short: hand it over */
    if (q[i] == ';') {
      i++;
      continue;
    }
    if ((q[i] == 'h') || (q[i] == 'l'))
      return other;
    return 0; /* another final, as ESC[?1c: not a mode switch */
  }
  return 1;
}

/* ======================================================================
   own_window()  -  an interactive SD session lives in a window of its own.

   12 Nov 26 Windows port - RELEASE_1.1 245 (both products).  The owner: "on
   windows we treat sd as though it was a windows app, it always opens it's
   own window which it controls, it does not display in an existing console,
   it assumes a minimum screen size of 1920x1080"; and "the user can always
   make the window bigger than 140x43 that is just the starting size"; and,
   when it ends with an error, the window waits for Enter so the reason can
   be read.  Found in SOLO 63: a window Windows 11 hands to Windows Terminal
   drew SD's pages slowly and takes the window's size away from SD.

   sd.c calls this only for an interactive console session (no command on
   the line, not a phantom, a job, the bootstrap or a network session).  It
   returns only when the session is to run in this window:
     - SD_OWN_WINDOW is set: this process is the session a host started.
     - ssh (SSH_CONNECTION or SSH_CLIENT), session 0, or input or output not a
       console: there is no desktop window to open.
   Otherwise it does not return:
     - 21 Nov 26, RELEASE_1.1 374: the Windows user SDSYS on a UAC-limited
       token is started again elevated (Windows asks for consent) and this
       process ends; declined, it goes on below, LOGIN refuses it, and the
       host says why above "SD stopped" (SD_SDSYS_DECLINED: asked once).
     - a CLASSIC console window (ConsoleWindowClass) whose only client is this
       process - the Start Menu shortcut's conhost.exe, or the window opened
       below - becomes SD's: 140 by 43 to start (GetLargestConsoleWindowSize
       caps it), a 3000-line buffer, the title, and this process HOSTS the
       session: it starts this program again with the same arguments and
       SD_OWN_WINDOW=1 in the same window, waits, and when the session's exit
       status is not 0 says so and waits for Enter.  Ctrl-C and Ctrl-Break
       are the session's: the host's handler swallows them.
     - anything else (typed at a prompt, a window handed to Windows Terminal):
       conhost.exe is started with this program and its arguments, in a new
       window, and this process exits 0 - the prompt it was typed at comes
       back, as after notepad.  If conhost.exe cannot be started, it returns
       and the session runs here as before.
   It is its own function, here, because it needs windows.h (the header). */

typedef int(WINAPI* cls_fn)(HWND, LPSTR, int);

static BOOL WINAPI host_ctrl(DWORD ev) {
  return (ev == CTRL_C_EVENT || ev == CTRL_BREAK_EVENT) ? TRUE : FALSE;
}

/* The arguments of this process's command line, after the program name, by Windows' own quoting rule for argv[0]. */
static const WCHAR* cmdline_args(void) {
  const WCHAR* c = GetCommandLineW();
  if (*c == L'"') {
    c++;
    while (*c && *c != L'"') c++;
    if (*c == L'"') c++;
  } else {
    while (*c && *c != L' ' && *c != L'\t') c++;
  }
  while (*c == L' ' || *c == L'\t') c++;
  return c;
}

/* 21 Nov 26 Windows port - RELEASE_1.1 374.  Is this process the Windows user SDSYS on a UAC-limited token?  SDSYS is an
   administrator, so a desktop session of it starts limited, and LOGIN admits SDSYS only from an elevated process (message 10002).
   Measured on VM sit12, signed in to Windows as SDSYS: the Start menu's SD was refused and stopped; an elevated PowerShell running
   sd.exe worked.  TokenElevationTypeLimited only: a full token needs nothing, and a token with no linked administrator half (UAC off,
   or SDSYS taken out of Administrators) would turn "runas" into a request for SOMEBODY ELSE's credentials, whose session this is not.
   The name is compared ordinally (English only; no locale folding). */
static int sdsys_limited(void) {
  WCHAR name[64];
  DWORD len = 64;
  HANDLE tok;
  TOKEN_ELEVATION_TYPE type = TokenElevationTypeDefault;
  DWORD got = 0;
  int limited = 0;

  if (!GetUserNameW(name, &len) || CompareStringOrdinal(name, -1, L"SDSYS", -1, TRUE) != CSTR_EQUAL)
    return 0;
  if (OpenProcessToken(GetCurrentProcess(), TOKEN_QUERY, &tok)) {
    if (GetTokenInformation(tok, TokenElevationType, &type, sizeof(type), &got) && type == TokenElevationTypeLimited)
      limited = 1;
    CloseHandle(tok);
  }
  return limited;
}

typedef BOOL(WINAPI* sei_fn)(SHELLEXECUTEINFOW*);

/* Start this program again elevated, with the same arguments, in the same directory: Windows shows its consent (UAC) for it.  TRUE
   when the elevated copy was started, and this one then has nothing to do.  shell32 is loaded here, as user32 is in own_window(), so
   the server links nothing new. */
static int start_elevated(const WCHAR* exe) {
  HMODULE shell32 = LoadLibraryA("shell32.dll");
  sei_fn run = NULL;
  SHELLEXECUTEINFOW sei;
  WCHAR dir[MAX_PATH];
  DWORD dn = GetCurrentDirectoryW(MAX_PATH, dir);
  int started = 0;

  if (shell32 != NULL)
    run = (sei_fn)(void (*)(void))GetProcAddress(shell32, "ShellExecuteExW");
  if (run != NULL) {
    memset(&sei, 0, sizeof(sei));
    sei.cbSize = sizeof(sei);
    sei.fMask = SEE_MASK_NOASYNC; /* the launch is finished before this process ends */
    sei.lpVerb = L"runas";
    sei.lpFile = exe;
    sei.lpParameters = cmdline_args();
    sei.lpDirectory = (dn > 0 && dn < MAX_PATH) ? dir : NULL;
    sei.nShow = SW_SHOWNORMAL;
    started = run(&sei) ? 1 : 0;
  }
  if (shell32 != NULL)
    FreeLibrary(shell32);
  return started;
}

static void size_own_window(HANDLE out, int want_cols, int want_rows, int buffer_rows) {
  COORD largest = GetLargestConsoleWindowSize(out);
  COORD buf;
  SMALL_RECT r;
  int c = want_cols, n = want_rows;
  if (largest.X > 0 && c > largest.X) c = largest.X;
  if (largest.Y > 0 && n > largest.Y) n = largest.Y;
  r.Left = 0; r.Top = 0; r.Right = 0; r.Bottom = 0;
  SetConsoleWindowInfo(out, TRUE, &r); /* the smallest window first, so the buffer may be set to anything */
  buf.X = (SHORT)c;
  buf.Y = (SHORT)((buffer_rows > n) ? buffer_rows : n);
  SetConsoleScreenBufferSize(out, buf);
  r.Right = (SHORT)(c - 1);
  r.Bottom = (SHORT)(n - 1);
  SetConsoleWindowInfo(out, TRUE, &r);
}

void own_window(const WCHAR* title) {
  HANDLE in, out;
  DWORD m, sid = 0, list[4], n;
  HWND w;
  HMODULE user32;
  cls_fn class_name;
  char cls[64];
  int classic = 0;
  WCHAR exe[MAX_PATH], sysdir[MAX_PATH], conhost[MAX_PATH + 32];
  WCHAR* cmd;
  size_t len;
  STARTUPINFOW si;
  PROCESS_INFORMATION pi;
  DWORD code = 0;

  if (GetEnvironmentVariableW(L"SD_OWN_WINDOW", NULL, 0) > 0)
    return; /* the session a host started */
  if (GetEnvironmentVariableW(L"SSH_CONNECTION", NULL, 0) > 0 || GetEnvironmentVariableW(L"SSH_CLIENT", NULL, 0) > 0)
    return;
  in = GetStdHandle(STD_INPUT_HANDLE);
  out = GetStdHandle(STD_OUTPUT_HANDLE);
  if (!GetConsoleMode(in, &m) || !GetConsoleMode(out, &m))
    return;
  if (ProcessIdToSessionId(GetCurrentProcessId(), &sid) && sid == 0)
    return;
  if (GetModuleFileNameW(NULL, exe, MAX_PATH) == 0 || GetModuleFileNameW(NULL, exe, MAX_PATH) >= MAX_PATH)
    return;

  /* 21 Nov 26 Windows port - RELEASE_1.1 374 (owner, chat 21 Nov: sd.exe starts itself elevated for the Windows user SDSYS).  The
     Start menu's SD runs unelevated for everybody (one shortcut, all users), and SDSYS's session needs an elevated process: so SDSYS,
     and only SDSYS, is started again through UAC's consent and this copy ends before it hosts anything or binds the shared segment.
     LOGIN still decides; this only asks Windows for the token LOGIN requires.  Declined, the session runs here as before and LOGIN
     refuses it with 10002; the host then says why above "SD stopped".  A hosted session (SD_OWN_WINDOW), ssh and session 0 have
     returned above. */
  /* 21 Nov 26 - RELEASE_1.1 374, VM sit12 round 4: the line written here was cleared by SD's own start, so nobody saw it, and the
     conhost relaunch below re-ran this test and asked a second time.  A No is now remembered in SD_SDSYS_DECLINED, which the
     processes started from here inherit: nothing asks again, and the host says the line above "SD stopped", where it stays. */
  if ((GetEnvironmentVariableW(L"SD_SDSYS_DECLINED", NULL, 0) == 0) && sdsys_limited()) {
    if (start_elevated(exe))
      ExitProcess(0);
    SetEnvironmentVariableW(L"SD_SDSYS_DECLINED", L"1");
  }

  w = GetConsoleWindow();
  user32 = LoadLibraryA("user32.dll");
  if (w != NULL && user32 != NULL) {
    class_name = (cls_fn)(void (*)(void))GetProcAddress(user32, "GetClassNameA");
    if (class_name != NULL && class_name(w, cls, (int)sizeof(cls)) > 0 && lstrcmpA(cls, "ConsoleWindowClass") == 0)
      classic = 1;
  }
  if (user32 != NULL)
    FreeLibrary(user32);
  n = GetConsoleProcessList(list, 4);

  len = wcslen(exe) + wcslen(cmdline_args()) + 8;
  cmd = (WCHAR*)HeapAlloc(GetProcessHeap(), 0, len * sizeof(WCHAR));
  if (cmd == NULL)
    return;

  if (classic && n == 1) {
    /* SD's window: size it, title it, and host the session in it. */
    size_own_window(out, 140, 43, 3000);
    SetConsoleTitleW(title);
    SetConsoleCtrlHandler(host_ctrl, TRUE);
    SetEnvironmentVariableW(L"SD_OWN_WINDOW", L"1");
    swprintf(cmd, len, L"\"%ls\" %ls", exe, cmdline_args());
    memset(&si, 0, sizeof(si));
    si.cb = sizeof(si);
    if (!CreateProcessW(exe, cmd, NULL, NULL, TRUE, 0, NULL, NULL, &si, &pi)) {
      SetEnvironmentVariableW(L"SD_OWN_WINDOW", NULL);
      HeapFree(GetProcessHeap(), 0, cmd);
      return; /* run here instead */
    }
    WaitForSingleObject(pi.hProcess, INFINITE);
    GetExitCodeProcess(pi.hProcess, &code);
    CloseHandle(pi.hThread);
    CloseHandle(pi.hProcess);
    if (code != 0) {
      WCHAR msg[240], c;
      DWORD done;
      /* The owner's wording, 12 Nov 26: what the person needs first, the status after it for support and scripts.
         21 Nov 26 - RELEASE_1.1 374: after a No at SDSYS's elevation, why, first. */
      swprintf(msg, 240, L"%ls\r\nSD stopped - the reason is shown above. Press Enter to close this window. (exit status %lu)",
               (GetEnvironmentVariableW(L"SD_SDSYS_DECLINED", NULL, 0) > 0)
                   ? L"\r\nSDSYS needs an elevated session, and it was not started elevated."
                   : L"",
               (unsigned long)code);
      SetConsoleMode(in, ENABLE_LINE_INPUT | ENABLE_ECHO_INPUT | ENABLE_PROCESSED_INPUT);
      FlushConsoleInputBuffer(in);
      WriteConsoleW(out, msg, (DWORD)wcslen(msg), &done, NULL);
      while (ReadConsoleW(in, &c, 1, &done, NULL) && done == 1 && c != L'\n' && c != L'\r')
        ;
    }
    ExitProcess(code);
  }

  /* Elsewhere: SD in a new classic window, through conhost.exe; this process ends and the prompt it was typed at comes back. */
  if (GetSystemDirectoryW(sysdir, MAX_PATH) == 0) {
    HeapFree(GetProcessHeap(), 0, cmd);
    return;
  }
  swprintf(conhost, MAX_PATH + 32, L"%ls\\conhost.exe", sysdir);
  HeapFree(GetProcessHeap(), 0, cmd);
  len = wcslen(conhost) + wcslen(exe) + wcslen(cmdline_args()) + 12;
  cmd = (WCHAR*)HeapAlloc(GetProcessHeap(), 0, len * sizeof(WCHAR));
  if (cmd == NULL)
    return;
  swprintf(cmd, len, L"\"%ls\" \"%ls\" %ls", conhost, exe, cmdline_args());
  memset(&si, 0, sizeof(si));
  si.cb = sizeof(si);
  if (!CreateProcessW(conhost, cmd, NULL, NULL, FALSE, DETACHED_PROCESS, NULL, NULL, &si, &pi)) {
    HeapFree(GetProcessHeap(), 0, cmd);
    return; /* run here instead */
  }
  CloseHandle(pi.hThread);
  CloseHandle(pi.hProcess);
  ExitProcess(0);
}

int console_write_direct(const char* p, int bytes) {
  static int state = 0; /* 0 not asked yet, 1 a console, -1 not */
  static HANDLE h = INVALID_HANDLE_VALUE;
  static char carry[4];
  static int ncarry = 0;
  WCHAR wbuf[4100];
  char cbuf[4100];
  DWORD mode;
  DWORD done;
  int i;
  int n;
  int take;
  int keep;
  int need;
  int wn;
  int off;
  int wrote = 0;

  if (state == 0) {
    h = GetStdHandle(STD_OUTPUT_HANDLE);
    state = ((h != NULL) && (h != INVALID_HANDLE_VALUE) && GetConsoleMode(h, &mode)) ? 1 : -1;
  }
  if (state < 0)
    return 0;
  for (i = 0; i + 2 < bytes; i++) {
    if ((p[i] == 27) && (p[i + 1] == '[') && (p[i + 2] == '?') && mode_switch_for_runtime(p + i + 3, bytes - i - 3))
      return 0; /* a mode switch the runtime's input side must see */
  }
  /* The escapes are the console's to act on, as enable_console_vt() asked; the runtime may have changed the mode since. */
  if (!GetConsoleMode(h, &mode))
    return 0;
  if (!(mode & ENABLE_VIRTUAL_TERMINAL_PROCESSING) && !SetConsoleMode(h, mode | ENABLE_VIRTUAL_TERMINAL_PROCESSING))
    return 0;

  while ((bytes > 0) || (ncarry > 0)) {
    memcpy(cbuf, carry, ncarry);
    take = bytes;
    if (take > 4096 - ncarry)
      take = 4096 - ncarry;
    memcpy(cbuf + ncarry, p, take);
    n = ncarry + take;
    p += take;
    bytes -= take;
    ncarry = 0;

    /* A UTF-8 sequence that this chunk cuts short is kept for the next one. */
    keep = 0;
    for (i = n - 1; (i >= 0) && (i >= n - 3); i--) {
      unsigned char c = (unsigned char)cbuf[i];
      if ((c & 0xC0) == 0x80)
        continue; /* a continuation byte: look further back */
      need = ((c & 0xE0) == 0xC0) ? 2 : ((c & 0xF0) == 0xE0) ? 3 : ((c & 0xF8) == 0xF0) ? 4 : 1;
      if (n - i < need)
        keep = n - i;
      break;
    }
    if (keep > 0) { /* to the front of the next chunk, or of the next call */
      memcpy(carry, cbuf + n - keep, keep);
      ncarry = keep;
      n -= keep;
    }
    if (n <= 0)
      break;

    /* A failure before anything was written hands the whole write to the runtime; after, the rest is dropped rather than
       written twice. */
    wn = MultiByteToWideChar(CP_UTF8, 0, cbuf, n, wbuf, 4100);
    if (wn <= 0)
      return wrote;
    off = 0;
    while (off < wn) {
      if (!WriteConsoleW(h, wbuf + off, (DWORD)(wn - off), &done, NULL) || (done == 0))
        return wrote;
      off += (int)done;
      wrote = 1;
    }
    if ((bytes == 0) && (ncarry > 0))
      break; /* the held-back bytes wait for the next write */
  }
  return 1;
}
