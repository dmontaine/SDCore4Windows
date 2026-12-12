/* SD.C
 * Main module of SD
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
 * 11 Dec 26 Windows port - RELEASE_1.1 469: a phantom calls phantom_leave_console() (win32vt.c) right after comlin(): it leaves the
 *           console of the window PHANTOM was typed in, so OS.EXECUTE's programs no longer sit on that window.
 * 05 Dec 26 Windows port - RELEASE_1.1 464: runin_door's comment says the child keeps SeChangeNotifyPrivilege (comment only).
 * 22 Nov 26 Windows port - sd --version is "SD Core for Windows Version <stamp>", and the start-up log line names the product too
 *           (owner: "Fix the --version for Core"; then, through Linux mail T1030: no "(sd)", no "64 Bit" - no 32-bit version exists).
 * 18 Nov 26 Windows port - RELEASE_1.1 339: main() calls sdsys_local_detect() right after xfer_detect(); "ssh -t <user>@localhost sd-sdsys"
 *           makes this process the asker of the SD service's door (sd_sdsysask.c, win32sdsysask.c) and nothing else.
 * 18 Nov 26 Windows port - RELEASE_1.1 339: -SDSYSLOCAL pid, the claim the SD service's SDSYS session for a listed user's ssh login makes.
 * 17 Nov 26 Windows port - four-version audit round 3 (P-7017, P-7018, P-7019): "sd: -internal may only be used ..." in lower case, as Linux;
 *           the one-SD-per-session guard sits after comlin()'s declarations, where Linux has it.
 * 18 Nov 26 Windows port - four-version audit round 2 (P-5452): the one-SD-per-session guard says "type exit", lower case, as Linux sd.c:333-336.
 * 02 Dec 26 Windows port - RELEASE_1.1 424 (P2/P3): -RUNIN's child may be the account's own Windows user as well as sdrunin, and its one
 *           command "run <file> <program>" as well as "debug ...", the two names record ids (runin_id_word).
 * 17 Nov 26 Windows port - from Linux c359f30b (S.62, four-version audit round 1): -TERM's value is bounded (32), refused by name when longer.
 * 15 Nov 26 Windows port - from Linux d15ace15 (S.242 stage 3, RELEASE_1.1 299): main() calls xfer_detect() first; an sftp request sshd sent here
 *           is the file transfer server (sd_sftp.c), and it never opens SD's own window.
 * 14 Nov 26 Windows port - RELEASE_1.1 311: after "Error 5 getting semaphores", two lines say what it means (not an SD user, or made one
 *           since signing in) and what to do.  Windows only.
 * 14 Nov 26 Windows port - from Linux 64561d81 (S.230, RELEASE_1.1 286): a failed getcwd() leaves cwd empty, not unset.
 * 13 Nov 26 Windows port - RELEASE_1.1 253(b): -RUNIN account, run.in's debugged child (the SD service starts it as the bare account
 *           sdrunin); runin_door() lets it through only on that token, with "debug <file> <program>" as its one command.
 * 12 Nov 26 Windows port - RELEASE_1.1 245: an interactive console session runs in a classic window of SD's own (win32vt.c own_window()).
 * 8 Nov 26 Windows port - from Linux 14ddc2cf (S.152): fatal() and dump() are gone, and with fatal() the only longjmp to sd_exit, so its setjmp too.
 * 7 Nov 26 Windows port - from Linux 71db6b70 (S.87 batch 5): the -L option (apply a new licence: it set a flag nothing read) is gone; "sd -l"
 *           is an unrecognised option like any other.
 * 14 Sep 26 Windows port - program names are canonical LOWER case: the
 *           bootstrap processor is $bbproc and load_pcode() looks for lower-
 *           case pcode names.  RELEASE_1.1_FIXES.md 5, stage 3a.
 * 22 Aug 26 Windows port - a command on the command line no longer needs an
 *           elevated session: the gate moved to LOGIN, which admits an
 *           elevated session as before OR a command named on the invoking
 *           account's list in SDSYS batch.jobs.  PROJECT_STATUS.md 7 step 9
 * 20 Aug 26 Windows port - two comments corrected, no code changed: the
 *           -INTERNAL note claimed entering SDSYS needs the SDSYS password,
 *           which LOGIN stopped being true on 14 Aug; and check_admin()
 *           claimed the spawned children inherit an ordinary user's token,
 *           which the API's do not - sdwind is a service
 * 15 Aug 26 Windows port - the administrative switches need an ELEVATED
 *           session, not merely an administrator's account: check_admin()
 *           asks IsElevated(), and -CLEANUP, -D, -L, -M, -U, -SUSPEND and
 *           -RESUME now call it as -START, -STOP, -RESTART, -K and -I did
 * 24 Oct 26 Windows port - from Linux 2a68b2f - W.11 F9: load_pcode() searches a copy of bin/pcode that this process read itself (read_pcode_image()), not the one in the shared segment.
 * 31 Dec 23 SD launch - prior history suppressed
 * 15 Jun 24 add bootstrap build option install option -I
 * 02 Jul 24 -i  typeo will hit bootstrap option
 * 08 Aug 24 mab add code to embedded python if EMBED_PYTHON defined 
 * 18 Oct 26 Windows port - from Linux fa146d9 (16 Oct 26): A phantom that finds SD suspended gives back its user table cell (QM4 Fixes 280).
 * 09 Nov 26 Windows port - from Linux 2e0d2a97 (S.177): -stop and -restart call stop_sd_ex(TRUE), which ends with SIGKILL what is still running after the wait.
 * 10 Nov 26 Windows port - for Linux 5162a5d1 (S.102 stage 3), carry area 14: -JOB name, the claim a scheduled job's task makes (job_claim).
 *           Windows only: Linux reads the name from systemd's cgroup.  It grants nothing by itself; K$JOB.MARK tests it.
 * rev 0.9.1 Mar 25 return to single rev track
 * 20 Nov 26 Windows port - RELEASE_1.1 360: -SDSYSLOCAL with a standard input that is no terminal is a CN_PORT session (the SD
 *           service now starts SDSYS on two pipes, no pseudo console), as run.in's child is.
 * END-HISTORY
 *
 * START-DESCRIPTION:
 *
 * Available single letter options: EFGHJORVWY
 *
 * SD      -A            Query account name
 *         -Aname        Force entry to named account unless set in $LOGINS
 *         -Bn           Telnet binary mode? Additive: 1=input, 2=output,
 *                                                     4 = suppress telnet
 *         -D            Diagnostic dump
 *         -I            Bootstrap Install
 *         -K n          Kill user n
 *         -K ALL        Kill all users
 *         -M            Dump shared memory
 *         -N            Network connection (SDClient or direct telnet)
 *         -Pn           Execute phantom command (command in $IPC)
 *         -Q            SDClient
 *         -U            List current users
 *
 * "Word" options
 *    -CLEANUP      Clean up lost processes
 *    -INTERNAL     Run in internal mode
 *    -JOB name     A scheduled job's claim to be job <name> (only a key: see K$JOB.MARK)
 *    -RUNIN acct   run.in's debugged child; refused unless the process token is the SD service's sdrunin (runin_door)
 *    -QUIET        Suppress copyright/licence display on entry
 *    -RESUME       Resume updates
 *    -SUSPEND      Suspend updates
 *    -TERM xx      Set default terminal type
 *
 * Doubly prefixed word options
 *    --HELP        Display usage help
 *    --VERSION     Display revision stamp
 *
 *
 * Options applicable to Linux only:
 *    -Cs.r         Local client connection (s = send pipe, r = receive pipe)
 *    -N            Network connection
 *    -RESTART      Restart system
 *    -START        Start system
 *    -STOP         Stop system
 *
 * END-DESCRIPTION
 *
 * START-CODE
 */

#include <time.h>
#include <stdarg.h>
/* 20240126 mab add syslog */
#include <syslog.h>
#include <grp.h>

// #define DEBUG /* enables harcoded diagnostic output */

#define Public
#define init(a) = a

#include "sd.h"
#include "revstamp.h"
#include "header.h"
#include "debug.h"
#include "dh_int.h"
#include "tio.h"
#include "config.h"
#include "options.h"
/* 17 Aug 26 Windows port - its own header rather than a prototype here, so
   that sd.c never sees windows.h.  See win32pipe.h.                        */
#include "win32pipe.h"
#include "win32runin.h" /* 13 Nov 26 Windows port - RELEASE_1.1 253(b): -RUNIN's door; no Windows type */
#include "sd_sftp.h"    /* 15 Nov 26 Windows port - xfer_detect() (Linux d15ace15, S.242 stage 3, RELEASE_1.1 299) */
#include "win32sdsysask.h" /* 18 Nov 26 Windows port - sdsys_local_detect() (RELEASE_1.1 339); no Windows type */
#include "locks.h"
#include "keys.h"

#define BUILD_TARGET "64 Bit"

extern char *x_option; /* -x option */

/* 13 Aug 26 Windows port - embedded Python removed, see PROJECT_STATUS.md 5.15 */

bool bind_sysseg(bool create, char *errmsg);
void unbind_sysseg(void);
void dump_sysseg(bool dump_config);
void show_users(void);
void show_status(void);
void kill_user(char *user);

Private void sd_init(int argc, char *argv[]);
Private void check_admin(void);
Private void runin_door(void); /* 13 Nov 26 Windows port - RELEASE_1.1 253(b) */
Private bool comlin(int argc, char *argv[]);
Private bool load_pcode(char *pname, u_char **ptr);

void suspend_resume(bool suspend);
void cleanup(void);
void clean_stop(void);
void dump_pcode_file(void);
void own_window(const wchar_t* title); /* 12 Nov 26: win32vt.c, an interactive session in a window of its own (RELEASE_1.1 245) */

/* ====================================================================== */

int main(int argc, char *argv[]) {
  /* 13Jan22 gwb Refactored to remove "goto" calls. */

  int status = 1;
  char errmsg[80 + 1];

  tio.term_type[0] = '\0';

  /* 15 Nov 26 Windows port - from Linux d15ace15 (S.242 stage 3, RELEASE_1.1 299).  FIRST, before anything can print: an sftp request that
     sshd sent here (no terminal, SSH_ORIGINAL_COMMAND the Subsystem path) is the file transfer server, not a login.  Its channel is moved
     off descriptors 0 and 1 (sd_sftp.c). */
  xfer_detect(argc);

  /* 18 Nov 26 Windows port - RELEASE_1.1 339 (Linux S.267).  "ssh -t <user>@localhost sd-sdsys": SSH_ORIGINAL_COMMAND exactly sd-sdsys
     turns this process into the asker of the SD service's door (sd_sdsysask.c), which relays the SDSYS session and exits; it never
     binds the shared segment or runs LOGIN as this user.  Anything else returns here and changes nothing. */
  sdsys_local_detect(argc);

 /* 20240126 mab add syslog */
 /* log startup and command line args */
  int arg;
  #define msgsz 256
  char msg[msgsz];
  openlog ("sd_Log", LOG_CONS | LOG_PID | LOG_NDELAY, LOG_LOCAL1);
  syslog (LOG_INFO, "SD Core for Windows command line:");
  strcpy(msg,"sd ");
  for (arg = 1; (arg < argc); arg++) {
    if ((strlen(msg)+ strlen(argv[arg]) + 2) < msgsz){
      strcat(msg," "); 
      strcat(msg,argv[arg]); 
    } else {
      break;
    }
  }
  syslog (LOG_INFO, "%s",msg); 

  set_default_character_maps();
  sd_init(argc, argv);

  if (!(command_options & CMD_FLASH)) {
    /* Get config file path */
    if (!GetConfigPath(config_path)) {
      clean_stop();
      return status; /* TODO: add a custom return value for this failure. */
    }

    fullpath(config_path, config_path);
  }

  /* Process the command line */
  if (!comlin(argc, argv)) {
    clean_stop();
    return status; /* TODO: add a custom return value for this failure. */
  }

  /* 11 Dec 26 Windows port - RELEASE_1.1 469: a phantom leaves the console of the window PHANTOM was typed in, HERE, in the phantom
     itself, before the shared segment is bound or anything uses the terminal (win32vt.c phantom_leave_console()).  Done in
     op_phantom()'s child before the exec it did not hold: MEASURED, the MSYS2 runtime attaches the exec'd process to the console
     again (a test program of the same shape, 11 Dec; the installed fix's phantom had the window's console host). */
  if (is_phantom)
    phantom_leave_console();

  /* 12 Nov 26 Windows port - RELEASE_1.1 245 (owner: "on windows we treat sd as though it was a windows app, it always opens it's own
     window which it controls").  An interactive console session - no command on the line, not a phantom, a scheduled job, the
     bootstrap or a network session - runs in a classic console window of SD's own; win32vt.c own_window() opens or takes it, and
     returns only when the session is to run here.  Before the shared segment is bound, so a process that opens a new window and ends
     has touched nothing. */
  /* 15 Nov 26 Windows port - RELEASE_1.1 299: and never the file transfer server (is_xfer, set by xfer_detect() at the top of main()). */
  if ((connection_type == CN_CONSOLE) && !is_phantom && !is_bootstrap && !is_xfer && (single_command == NULL) && (job_claim == NULL))
    own_window(L"SD Core");

  if (!bind_sysseg(FALSE, errmsg)) {
    fprintf(stderr, "%s\n", errmsg);
    /* 14 Nov 26 Windows port - RELEASE_1.1 311: "Error 5 getting semaphores" alone was true and said nothing to the person who saw it
       (VM sit2, a Windows user in no SD group).  The semaphores refuse a token without sdusers: either the user is not an SD user, or
       was made one after signing in (Windows applies a new group at the next sign-in; Getting Started 01).  The exit is unchanged. */
    if (sem_access_denied)
      fprintf(stderr,
              "This Windows user is not an SD user, or was made one after signing in to Windows.\n"
              "An administrator makes an SD user with CREATE.ACCOUNT; a user just made signs out of Windows and in again.\n");
    clean_stop();
    return status; /* TODO: add a custom return value for this failure. */
  }

  if (sysseg->flags & SSF_SUSPEND) {
    fprintf(stderr, "SD is suspended\n");
    /* 16 Oct 26 (openQM 280): a phantom that stops here has a user table cell reserved for it by PHANTOM; given back, it
       would otherwise stay as a process that appears to run and cannot be logged out. */
    if (is_phantom && (phantom_user_index >= 1) && (phantom_user_index <= sysseg->max_users)) {
      USER_ENTRY *puptr = UPtr(phantom_user_index);
      if (puptr->uid != 0) {
        *(UMap(puptr->uid)) = 0;
        puptr->uid = 0;
        puptr->puid = 0;
      }
    }
    clean_stop();
    return status; /* TODO: add a custom return value for this failure. */
  }

  /* Set pcode pointers */

#undef Pcode
/* 
 * The block below is kind of interesting.  The #define functions as a function call that works like
 * this:
 * Given a call like Pcode(chain), the preprocessor is going to emit this:
 * if (!load_pcode("chain", &pcode_chain)) {
 *   clean_stop();
 *   return status;
 * }
  * 
 * Now the line below where pcode.h is included is going to trigger a call to load_pcode() for each
 * line in the pcode.h file that references the Pcode() macro.  It's clever in that you don't need to 
 * somehow specify a static list of pcode value names, you just add them to the include file and they'll
 * get pulled in automatically since the compiler preprocessor will have "unrolled" all of the entries
 * in the pcode.h include file, resulting in them being loaded at run time.
 * 
 * A similar method is used in kernel.h to declare all of the pcode variables via this define:
 * #define Pcode(a) Public u_char* pcode_##a;
 * Public has been defined in sddefs.h as "extern".  Given a call of Pcode(chain), the pre-processor
 * is going to expand that as:
 * extern u_char* pcode_chain;
 * 
 * -gwb
 * 
 */
 
#define Pcode(a)                       \
     if (!load_pcode(#a, &pcode_##a)) { \
      clean_stop();                    \
      return status;                   \
    }                                  \
 

#include "pcode.h" /* this loads up all the pcode object code from the "pcode" file. */

  /* Go run the system */
  if (!init_kernel()) {
    clean_stop();
    return status; /* TODO: add a custom return value for this failure. */
  }

  /* Initialize English messages */
  if (!init_messages()) {
    clean_stop();
    return status; /* TODO: add a custom return value for this failure. */
  }

#ifdef DEBUG
  dump_pcode_file();
#endif

  kernel(); /* Run the command processor */

  s_free_all(); /* Only really needed for MEMTRACE */

  status = exit_status;

  // abort:
  //   dh_shutdown();
  //   unbind_sysseg();
  //   shut_console();

  /* 13 Aug 26 Windows port - the embedded Python interpreter was shut down
     here.  Removed with the rest of it (PROJECT_STATUS.md 5.15). */

  clean_stop();
  return status;
}

void clean_stop(void) {
  /* these functions were originally called at the end of main().
   * I've moved them to their own function in order to remove all of the
   * instances of "goto abort" that were in main().
   * 13Jan22 gwb */

  dh_shutdown();
  unbind_sysseg();
  shut_console();
}

/* ======================================================================
   Initialialisation tasks that need to be done very early                */

Private void sd_init(int argc, char *argv[]) {
  char cwd[MAX_PATHNAME_LEN + 1];

  /* Save the current working directory for use by SYSTEM(1024) */

  /* 14 Nov 26 dm - a failed getcwd() (the directory removed, or a path too long) left cwd unset and strlen() read past it;
     SYSTEM(1024) is then the empty string.  */
  if (getcwd(cwd, MAX_PATHNAME_LEN) == NULL)
    cwd[0] = '\0';
  entry_dir = k_alloc(MAX_PATHNAME_LEN, strlen(cwd) + 1); /* was hard coded at 110 -gwb */
  /* Modified by Composer AI - 2026/06/10.
     k_alloc() can return NULL; abort startup rather than strcpy to NULL. */
  if (entry_dir == NULL) {
    fprintf(stderr, "sd: insufficient memory for entry directory\n");
    exit(1);
  }
  /* -------------------- */
  strcpy(entry_dir, cwd);
}

/* ====================================================================== */

Private bool comlin(int argc, char *argv[]) {
  int arg;
  int socket_handle = 0;
  char c;
  int16_t bytes;
  int n; /* Fix for Issue #15 - 11Jan22 gwb */
  int RxPipe;
  int TxPipe;

/* 15 Aug 26 Windows port - ONE SD PER SESSION.  Owner's rule, 15 Aug 2026:
   somebody who shells out of SD with SH must not be able to start a second
   one.  op_sh.c marks the shell it launches with SD_SESSION, and that is what
   this reads; the comment there explains why it is a guard rather than a
   boundary, and what the real boundary is.

   Before any option is read, so it applies to every form of the command, and
   worded for a user rather than an administrator: the way back is the shell
   they are standing in.  17 Nov 26 (audit round 3, P-7019): after the
   declarations, where Linux has it.                                        */
  if (getenv("SD_SESSION") != NULL) {
    fprintf(stderr, "SD is already running in this session - type exit to return to it.\n");  /* 18 Nov 26: lower case, as Linux */
    exit(1);
  }

  for (arg = 1; (arg < argc) && (argv[arg][0] == '-'); arg++) {
    /* 8 Nov 26 Windows port - from Linux 843344ba (S.87 batch 15): sd -<n>, the forced user number, is gone with FIXUSERS / PORTMAP. */
    if (!stricmp(argv[arg], "-CLEANUP")) {
/* 15 Aug 26 Windows port - the administrative switches all take the elevation
   gate now, not just the three that had it.  Each of them either changes the
   state of the server or reports on everybody's sessions; see check_admin(). */
      check_admin();
      cleanup();
      exit(0);
    } else if (!stricmp(argv[arg], "-INTERNAL")) {
/* 15 Aug 26 Windows port - -INTERNAL TAKES THE GATE TOO.  It names SDSYS for
   itself below, and LOGIN refuses SDSYS to an unelevated session anyway
   (sysmsg 10002), so this was always going to fail - but only after starting
   up, connecting and reaching the BASIC layer, and it failed with a message
   about accounts rather than about elevation.  Refusing here says the true
   reason at the door and leaves the BASIC gate as the second of two.
   Nothing spawns sd -internal: the bootstrap, the installer's adopt step and
   an administrator at the keyboard are all elevated already.               */
      check_admin();
      internal_mode = TRUE;
    } else if (!stricmp(argv[arg], "-QUIET")) {
      command_options |= CMD_QUIET;
    } else if (!stricmp(argv[arg], "-TERM")) {
      if (++arg < argc) {
        /* 17 Nov 26 Windows port - from Linux c359f30b (S.62): bounded; an unbounded strcpy into the 32 + 1 byte term_type overran struct tio. */
        if (strlen(argv[arg]) > sizeof(tio.term_type) - 1) {
          fprintf(stderr, "sd: the terminal type is longer than %d characters\n", (int)(sizeof(tio.term_type) - 1));
          exit(1);
        }
        strcpy(tio.term_type, argv[arg]);
      }
    } else if (!stricmp(argv[arg], "-RUNIN")) {
/* 13 Nov 26 Windows port - RELEASE_1.1 253(b).  "sd -RUNIN account ... debug file program": run.in's debugged child, which the SD
   service starts (gplsrc/sdsvc/sdrunin.c) as the bare account sdrunin.  Anybody may TYPE it; runin_door() below lets it through only
   for a process whose token is that account's, as the service makes it, and nobody else can make one.  The account is consumed here
   as -TERM consumes its argument. */
      if (++arg >= argc) {
        fprintf(stderr, "sd: -RUNIN needs an account name\n");
        exit(1);
      }
      runin_account = argv[arg];
    } else if (!stricmp(argv[arg], "-JOB")) {
/* 10 Nov 26 Windows port - for Linux 5162a5d1 (S.102 stage 3), carry area 14.  The name a scheduled job's task gives on its command line
   ("sd -job <name> <command>", written by sd-jobs.ps1).  ONLY A KEY: kernel(K$JOB.MARK) answers it only for a process whose token is
   Task Scheduler's elevated batch logon of SDSYS and whose command is the one the administrator-only definition of <name> names.  Anybody
   may type it; for anybody else it answers "" and changes nothing. */
      if (++arg < argc)
        job_claim = argv[arg];
    } else if (!stricmp(argv[arg], "-SDSYSLOCAL")) {
/* 18 Nov 26 Windows port - RELEASE_1.1 339 (Linux S.267).  The pid of the listed user's sd.exe in an ssh login from this computer, which
   the SD service gives the SDSYS process it starts for that login (sdsvc/sdsyslocal.c).  ONLY A KEY: kernel(K$SDSYS.LOCAL, 0) answers a
   user only for a process that is the SD service's S4U logon of SDSYS, a child of the SD service, and finds that pid passing every
   question again itself (win32localsdsys.c sdl_ssh_self).  Anybody may type it; for anybody else it answers "" and changes nothing. */
      if (++arg < argc)
        sdsyslocal_claim = argv[arg];
    } else if (!stricmp(argv[arg], "-I")) {
/* 20240702 mab Bootstrap build arg must be exactly "-I" */		  
        /* Bootstrap Install*/
        check_admin();
        is_bootstrap = TRUE;
        internal_mode = TRUE;
        strcpy(command_processor, "$bbproc");

    } else {
      switch (UpperCase(argv[arg][1])) {
        
        case 'A': /* Query account */
          if (argv[arg][2] == '\0') {
            command_options |= CMD_QUERY_ACCOUNT;
          } else {
            forced_account = argv[arg] + 2;
          }
          break;
        
        case 'B': /* Enable telnet binary mode */
          c = argv[arg][2];
          telnet_binary_mode_in = c & 1;
          telnet_binary_mode_out = c & 2;
          if (c & 4)
            telnet_negotiation = FALSE;
          break;

        case 'D': /* Diagnostic report */
          check_admin();
          dump_sysseg(TRUE);
          exit(0);

/* 17 Sep 26 Windows port - RELEASE_1.1 55.  PRE-AUTHENTICATED API SESSION.
   The LocalSystem front (a "sd -N -Q" that did the TLS relay and SCRAM) spawns
   this process AS the authenticated user with the plaintext pipe already on 0
   and 1 (win32session.c hands it over as std handles, not a socket).  -H marks
   that: it is an API server session like -Q (same binary telnet modes), but
   pre-authenticated - it starts no relay and sends no ACK (linuxio.c) and runs
   no SCRAM (APISRVR); it is already the user it runs as.  It rides with -N,
   which sets CN_SOCKET.                                                      */
        case 'H': /* Pre-authenticated API session (RELEASE_1.1 55) */
          is_sdApiSrvr = TRUE;
          api_preauth = TRUE;
          telnet_binary_mode_in = TRUE;
          telnet_binary_mode_out = TRUE;
          break;

        case 'K': /* Kill user */
          check_admin();
          if (++arg < argc) {
            if (!stricmp(argv[arg], "ALL"))
              kill_user(NULL);
            else
              kill_user(argv[arg]);
            exit(0);
          }
          fprintf(stderr, "User number, login name or ALL required\n");
          exit(1);

        case 'M': /* Dump memory */
          check_admin();
          dump_sysseg(FALSE);
          exit(0);

        case 'P': /* Execute phantom command */
          /* Modified by Composer AI - 2026/06/10. atoi -> strtol (no overflow UB). */
          /* phantom_user_index = atoi(argv[arg] + 2); */
          phantom_user_index = (int)strtol(argv[arg] + 2, NULL, 10);
          /* -------------------- */
          is_phantom = TRUE;
          connection_type = CN_NONE;
          break;

        case 'Q': /* Start SDClient session (NT style login) */
/* 20240219 mab rebrand VBSRVR to APISRVR */     
          is_sdApiSrvr = TRUE;
          telnet_binary_mode_in = TRUE;
          telnet_binary_mode_out = TRUE;
          break;

        case 'U': /* Show users */
          check_admin();
          show_users();
          exit(0);

        case 'C': /* SDLocal client connection */
          connection_type = CN_PIPE;
/* 17 Aug 26 Windows port - A PIPE NAME IS ACCEPTED HERE, WHICH IS WHAT THE
   CLIENT HAS ALWAYS SENT.  section 7 step 11.  This parsed only
   "-C<txfd>!<rxfd>" and exit(1)'d on anything else, while SDConnectLocal()
   builds "sd.exe -Q -C \\.\pipe\~SDPipe<pid>-<n>" - a pipe NAME, in the NEXT
   argument.  The two halves have never agreed, so SDConnectLocal() could not
   have worked on any platform, and it is the same in sdb64: see
   UPSTREAM_FIXES.md.

   The descriptor form is kept rather than replaced.  It costs one sscanf, it
   is what a Unix parent doing fork-then-exec with inherited descriptors would
   still send, and removing a calling convention nothing here can survey is
   not worth the risk.

   THE NAME IS A SEPARATE ARGUMENT AND MUST BE CONSUMED HERE.  The loop above
   stops at the first argument not beginning with "-", and a pipe name does
   not, so leaving it would end option parsing and then be taken for a command
   to execute.  -TERM consumes its argument the same way.                   */
/* 17 Aug 26 Windows port - THE DESCRIPTOR FORM IS NOW THE ONE THE CLIENT SENDS,
   and it sends "-C1!0", which is two no-op dup2 calls: SDConnectLocal() hands
   the pipes over as this process's STANDARD HANDLES, so they already are 0
   and 1 before main() runs.  Note the order - tx first, rx second.

   THE NAME FORM IS REFUSED RATHER THAN LEFT TO HANG.  It is kept as a branch
   because the code behind it is correct and measured, and the flaw is not in
   it: a descriptor built by cygwin_attach_handle_to_fd() from a raw HANDLE is
   reported PERMANENTLY READY by select(), so sdpoll() answers "input waiting"
   for ever and this process spins reading one byte at a time - alive, silent,
   and never replying.  That is indistinguishable from a hung server, and a
   caller who reaches this branch deserves to be told rather than left to
   diagnose it again.  PROJECT_STATUS.md section 7 step 11 has the measurement
   and gplsrc/win32pipe.c has the mechanism.                                 */
          if (sscanf(argv[arg], "-C%d!%d", &TxPipe, &RxPipe) == 2) {
            dup2(RxPipe, 0);
            dup2(TxPipe, 1);
          } else {
            if (++arg >= argc)
              exit(1);
            fprintf(stderr,
                    "-C with a pipe name is not supported: a descriptor made "
                    "from a raw HANDLE is always ready to select(), so this "
                    "process would never answer.  Pass the pipes as standard "
                    "handles and use -C1!0.  See PROJECT_STATUS.md 7 step 11.\n");
            exit(1);
          }
          break;

        case 'N': /* Network server */
          connection_type = CN_SOCKET;
          break;

        case 'R':
          if (!stricmp(argv[arg], "-RESUME")) {
            check_admin();
            suspend_resume(FALSE);
            exit(0);
          }

          if (stricmp(argv[arg], "-RESTART") == 0) {
            check_admin();
            if (stop_sd_ex(TRUE) && start_sd()) {
              printf("SD has been restarted\n");
              exit(0);
            }
            exit(1);
          }

          goto unrecognised;

        case 'S':
          if (!stricmp(argv[arg], "-SUSPEND")) {
            check_admin();
            suspend_resume(TRUE);
            exit(0);
          }

          if (stricmp(argv[arg], "-START") == 0) {
            check_admin();
            if (start_sd()) {
              printf("SD (%s) has been started\n", BUILD_TARGET);
              exit(0);
            }
            exit(1);
          }

          if (stricmp(argv[arg], "-STATUS") == 0) { /* openQM 3.4-12, item 511 */
            show_status();
            exit(0);
          }

          if (stricmp(argv[arg], "-STOP") == 0) {
            check_admin();
            if (stop_sd_ex(TRUE)) {
              printf("SD (%s) has been shut down\n", BUILD_TARGET);
              exit(0);
            }
            exit(1);
          }
          /* Modified by Composer AI - 2026/06/10.
             Intentional fall-through: unrecognized -S... options are
             handled as long options in case '-'. */
          __attribute__((fallthrough));
          /* -------------------- */

        case '-':
          if (!stricmp(argv[arg], "--HELP")) {
            goto help;
          } else if (!stricmp(argv[arg], "--VERSION")) {
/* rev 0.9.1 Mar 25 return to single rev track */            
            printf("SD Core for Windows Version %s\n", SD_REV_STAMP);
            exit(0);
          } else
            goto unrecognised;
          break;

        default:
          goto unrecognised;
      }
    }
  }

  /* 13 Aug 26 Windows port - internal mode is for SDSYS and nothing else.

     Internal programs are the only ones allowed to set the administrator
     flag, and BCOMP will only compile one for SDSYS, so an internal session
     in an ordinary account has no business it could legitimately conduct.
     Allowing one was how an account could build itself a program that
     granted it administrator rights - demonstrated, and now closed at both
     ends.  Naming any other account with -INTERNAL is refused rather than
     quietly redirected, so nobody is left wondering where they ended up.

     20 Aug 26 - THE JUSTIFICATION THAT STOOD HERE IS FALSE, AND THE GATE IS
     NOT.  It read: "There is no bypass here: entering SDSYS needs the SDSYS
     password like any other entry", plus a note about LOGIN admitting an
     administrator to a credential-less account with a warning.  Both describe
     the password login DELETED THE NEXT DAY - LOGIN's 14 Aug reversal, its
     history block and the comment at its end: "Login takes no password: the
     operating system authenticated this user before SD started, and the two
     gates above are group membership and elevation."  Written 13 Aug, stale
     on 14 Aug, never updated.  The changelog got this right and this comment
     did not, because a dated entry is superseded by the next one while a
     comment in the present tense just goes on being read.

     WHAT THE GATE ACTUALLY RESTS ON, which never depended on a password:
     ELEVATION, TWICE.  check_admin() above refuses an unelevated session at
     the door, and LOGIN refuses SDSYS to a session without K$ADMINISTRATOR
     (sysmsg 10002), which kernel.c seeds from IsElevated().  So reaching
     SDSYS this way takes a Windows administrator who has actually elevated -
     somebody who can already do anything on the machine, which is why this
     buys an attacker nothing.

     THE FLAG IS UNPUBLISHED, NOT SECRET, and nothing here rests on it being
     unknown.  The source is GPL, so anyone may read this file and find it;
     what "unpublished" means is that --HELP does not list it and no
     user-facing document explains it, because it is for developing SD.  Do
     not add an obscurity argument to the reasoning above - the two elevation
     checks are the protection and they hold against a reader who knows
     everything in this comment.  LOGIN says the same at its K$INTERNAL test.

     The install is not affected - "sd -i" runs $BBPROC, which never goes
     through LOGIN.  See PROJECT_STATUS.md section 5.6.                     */

  if (internal_mode) {
    if ((forced_account != NULL) && stricmp(forced_account, "SDSYS")) {
      fprintf(stderr, "sd: -internal may only be used with the SDSYS account\n");  /* 17 Nov 26: lower case, as Linux */
      exit(1);
    }
    forced_account = "SDSYS";
  }

  /* Anything else on the command line is considered to be a command
    to be executed.                                                  */

  if (arg < argc) {
/* 15 Aug 26 Windows port - A COMMAND IS A PARAMETER TOO.  Owner's rule,
   15 Aug 2026: "sd LISTF" runs LISTF just as "sd -start" started the server,
   and an unelevated session has no business doing either from the command
   line.

   20 Aug 26 Windows port - THE JUSTIFICATION THAT STOOD HERE WAS FALSE FOR ONE
   DAY, and the gate never rested on it.  It read: "whoever is at the console or
   on Remote Desktop is an administrator, because SD's own accounts are confined
   to ssh".  That was true by construction while every SD account went into
   sdsshonly, which carries SeDenyInteractiveLogonRight and
   SeDenyRemoteInteractiveLogonRight; CREATE.ACCOUNT's RDPACCOUNT keyword skipped
   that group, so for a day a NON-administrator could be at a console.

   21 Aug 26 Windows port - AND IT IS TRUE BY CONSTRUCTION AGAIN.  RDPACCOUNT is
   gone (owner's decision, 21 Aug 2026 - see CREATEA), so every account SD
   creates is in sdsshonly unless Windows already calls it an administrator.
   The old sentence could be restored; it is not, because the gate should not
   depend on it a second time.

   WHAT THE GATE ACTUALLY RESTS ON, which never depended on that claim: it asks
   whether the SESSION IS ELEVATED, not how the person arrived.  A user who
   reaches a console some other way gets an ordinary unelevated token like
   anyone else, so "sd LISTF" is refused for them exactly as it is for an
   unelevated administrator - which is the behaviour wanted.  The old sentence
   explained why the refusal was near-unreachable, not why it was right.

   AN ssh SESSION STILL ARRIVES AT SD ITSELF through ForceCommand rather than
   at a prompt, and that is unchanged.

   THE INCONSISTENCY THIS EXPOSES IS REAL AND IS LEFT ALONE (section 8,
   difficulty 3): from a desktop, "sd LISTF" is refused while "sd" then LISTF
   at the prompt works.  Defensible - the gate is on the command line form, and
   an interactive session is what an account is for - but it only becomes
   visible with this class of user, and it is a decision rather than an
   oversight.

   NOT "with no shell", which this comment claimed until 15 Aug 2026: SH hands
   one back.  It changes nothing about this gate - that shell is still
   unelevated, so "sd LISTF" typed in it is refused like any other - but it is
   why the SD_SESSION guard in comlin() exists at all, and the owner's answer
   to the rest is a menu system inside SD, where SH is never reachable.

   Plain "sd" with nothing after it is untouched: that is how a user reaches
   their own account, and it is the whole of what an ordinary session may do.
   Nothing SD spawns passes a command this way - a phantom carries its command
   in the user table and gets only "-p<n>".

   22 Aug 26 Windows port - THE GATE HAS MOVED TO LOGIN, AND IT IS A LIST NOW
   RATHER THAN A TOKEN TEST.  PROJECT_STATUS.md 7 step 9.  check_admin() stood
   here and refused every unelevated command line, which also refused the thing
   step 9 exists for: a scheduled job runs as a batch account and is NOT
   elevated, so it never reached LOGIN and section 8's "needs no new C code"
   was wrong on exactly this point.  Measured before it was changed - "sd COUNT
   VOC" from an ordinary shell answered "This command needs an elevated
   session", exit 1.

   THE SHAPE IS STEP 7'S, and it is the owner's decision of 22 Aug 2026 taken
   from three offered: ELEVATION STILL PASSES ON ITS OWN, so nothing an
   administrator does today changes, AND an account with the command on its
   list in SDSYS batch.jobs passes too.  Everyone else is refused exactly as
   before - by LOGIN, with a message that says which of the two it was.

   WHY IT IS SAFE TO ADMIT THE COMMAND HERE.  Nothing executes it at this
   point: sd.c only stores it (SYSTEM(1026)), LOGIN runs first and CPROC does
   not pick it up until its single-command branch, which is after the whole
   login paragraph.  LOGIN is FAIL-CLOSED - no batch.jobs file, no record for
   the account, or a name not on it, are all refusals - so removing the test
   here does not open anything the list does not name.

   AND THE LIST IS NOT IN THE VOC, though section 8 designed it there.  SDSYS
   voc is inside the data tree, which grants sdusers Modify - measured 22 Aug
   by writing a file into it from an ordinary token - and a VOC record cannot
   carry an ACL of its own.  batch.jobs is a separate file locked read-only by
   secure-osusers.ps1, which is step 7's lesson applied rather than repeated. */

    bytes = 0;
    for (n = arg; n < argc; n++) {
      bytes += strlen(argv[n]) + 1;
    }

    single_command = k_alloc(109, bytes);
    /* Modified by Composer AI - 2026/06/10.
       k_alloc() can return NULL; skip single-command mode on failure. */
    if (single_command == NULL) {
      fprintf(stderr, "sd: insufficient memory for command line\n");
      exit(1);
    }
    /* -------------------- */
    n = 0;
    while (1) {
      strcpy(single_command + n, argv[arg]);
      n += strlen(argv[arg]);
      if (++arg == argc)
        break;
      single_command[n++] = ' ';
    }
  }

  /* 13 Nov 26 Windows port - RELEASE_1.1 253(b): run.in's debugged child is let through here or not at all (runin_door exits). */
  if (runin_account != NULL)
    runin_door();

  /* 20 Nov 26 Windows port - RELEASE_1.1 360.  THE SD SERVICE'S SDSYS SESSION IS ON TWO PIPES, NOT A CONSOLE.  Under the pseudo console it
     had until now, the MSYS2 runtime's console master thread ("consm", named in its own thread table in sit8's dumps) spun at a core
     and the session took no key.  sdsvc/sdsyslocal.c gives the process two pipes as its standard handles and CREATE_NO_WINDOW, so it
     owns no console and has no such thread; here it becomes CN_PORT, exactly as run.in's child (runin_door above): output written to
     descriptor 1 as it is made, input read from descriptor 0 by keyin's poll.  Only with a standard input that is no terminal: the
     claim is a word anybody may type, and it changes nothing else (K$SDSYS.LOCAL decides, kernel.c names the terminal). */
  if ((sdsyslocal_claim != NULL) && (connection_type == CN_CONSOLE) && !isatty(0))
    connection_type = CN_PORT;

  /* Start connection */

  switch (connection_type) {
    case CN_SOCKET:
      if (!start_connection(socket_handle))
        exit(1);
      break;
    case CN_PIPE:
    case CN_PORT:
      if (!start_connection(0))
        exit(1);
      break;
    case CN_WINSTDOUT:
      break;
  }

  if (connection_type != CN_SOCKET)
    telnet_negotiation = FALSE;

  return TRUE;

unrecognised:
  fprintf(stderr, "Unrecognized argument '%s'\n", argv[arg]);
help:
  fprintf(stderr, "\nUsage:\n");
  fprintf(stderr, "   sd xxx\n");
  fprintf(stderr, "      Execute SD command xxx\n\n");
  fprintf(stderr, "   sd {options}\n");
  fprintf(stderr, "      -a          Prompt for account unless forced elsewhere\n");
  fprintf(stderr,
          "      -axxx       Enter SD in account xxx unless forced "
          "elsewhere\n");
  fprintf(stderr, "      -k n        Kill (logout) user n\n");
  fprintf(stderr, "      -k all      Kill (logout) all users n\n");
  fprintf(stderr, "      -u          List current users\n");
  fprintf(stderr, "      -status     Show version, start time and process counts\n");
  fprintf(stderr, "      -quiet      Suppress all displays on entry\n");
  fprintf(stderr, "      --help      Show this summary\n");
  fprintf(stderr, "      --version   Report version number\n");

  fprintf(stderr, "      -start      Start system\n");
  fprintf(stderr, "      -stop       Stop system\n");
  return FALSE;
}

/* ======================================================================
   runin_door()  -  run.in's debugged child, or nothing  (13 Nov 26 Windows port - RELEASE_1.1 253(b))

   THE TOKEN DECIDES, NOT THE COMMAND LINE.  win32_runin_child_verify() (win32runin.c) reads this process's token: the local
   account sdrunin or (2 Dec 26, P2) the account's own Windows user, not elevated, no privilege but SeChangeNotifyPrivilege (5 Dec 26, RELEASE_1.1 464), Medium integrity or lower, no Administrators.  Only the SD service can
   make such a process - the account has no password anybody knows and every interactive kind of logon is denied it, and an
   S4U logon needs SeTcb - so a person typing "sd -RUNIN account" is refused here, before the shared segment is bound.

   WHAT ELSE MUST HOLD, AND IT IS THE SERVICE'S COMMAND LINE CHECKED AGAIN: no other entry mode with it (-INTERNAL, -A, -JOB,
   -P, -Q, -H, -N, -C); the account a plain word; the command exactly "debug <file> <program>", plain words; the run's store in
   the environment, which is taken out of it here so that nothing the program runs could inherit it (as a phantom's nonce is).

   THE SESSION'S SCREEN AND KEYBOARD ARE ITS STANDARD HANDLES, A PIPE TO THE SERVICE, so it is CN_PORT: output is written to
   descriptor 1 as it is made (write_socket), input read from descriptor 0 (keyin's poll), no console asked for anything.  Which
   account it enters, with what, is LOGIN's (K$RUNIN.CHILD): the account named here, and only if this token holds its group.  */

Private void runin_door(void) {
  static char groups[1024];
  char why[256];
  char cmd[3][RUNIN_WORD_MAX + 2];
  char extra[8];
  char* store;
  int n;

  if (internal_mode || (forced_account != NULL) || (job_claim != NULL) || is_phantom || is_sdApiSrvr ||
      (connection_type != CN_CONSOLE)) {
    fprintf(stderr, "sd: -RUNIN cannot be given with another entry mode\n");
    exit(1);
  }
  if (!runin_plain_word(runin_account, RUNIN_WORD_MAX)) {
    fprintf(stderr, "sd: -RUNIN needs a plain account name\n");
    exit(1);
  }
  if (!win32_runin_child_verify(runin_account, groups, sizeof(groups), why, sizeof(why))) {
    fprintf(stderr, "sd: -RUNIN is only for run.in's program, which the SD service starts: %s\n", why);
    exit(1);
  }

  /* 2 Dec 26 Windows port - RELEASE_1.1 424 (P2): "run <file> <program>" as well as "debug ..."; the two names are record ids. */
  n = 0;
  if (single_command != NULL)
    n = sscanf(single_command, "%65s %65s %65s %7s", cmd[0], cmd[1], cmd[2], extra);
  if ((n != 3) || !runin_cmd_word(cmd[0]) || !runin_id_word(cmd[1], RUNIN_WORD_MAX) ||
      !runin_id_word(cmd[2], RUNIN_WORD_MAX)) {
    fprintf(stderr, "sd: -RUNIN runs \"run <file> <program>\" or \"debug <file> <program>\" and nothing else\n");
    exit(1);
  }

  store = getenv(RUNIN_STORE_ENV);
  if ((store == NULL) || (*store == '\0') || (strlen(store) > MAX_PATHNAME_LEN)) {
    fprintf(stderr, "sd: -RUNIN was given no store by the SD service\n");
    exit(1);
  }
  runin_store = strdup(store);
  unsetenv(RUNIN_STORE_ENV);
  runin_groups = groups;
  if (runin_store == NULL) {
    fprintf(stderr, "sd: insufficient memory\n");
    exit(1);
  }
  connection_type = CN_PORT;
}

/* ======================================================================
   check_admin()  -  Check user has admin rights                          */

void check_admin() {
  PRIV_WHY why;

  /* 13 Aug 26 Windows port - was (geteuid() != 0) && !in_group("admin").
     Neither half means anything here: there is no uid zero on Windows, and
     "admin" is a Linux group name.

     15 Aug 26 Windows port - AND IT NOW ASKS IsElevated(), NOT IsAdmin().
     Owner's rule, 15 Aug 2026: an unelevated session must not be able to
     drive sd from the command line.  It could: "sd -start" and "sd -stop"
     both worked for any administrator who had not elevated, because
     IsAdmin() answers "is this ACCOUNT an administrator" while IsElevated()
     answers "may this PROCESS act as one right now".  That is the same
     distinction PROJECT_STATUS.md 5.6 draws for entry to SDSYS, applied to
     the switches - and an ordinary user was never meant to have it either
     way, since IsAdmin() would have refused them.

     THE COST, STATED: there is no service (PROJECT_STATUS.md 5.7), so SD is
     started by hand, and now only from an elevated window.  After a restart
     nobody but an administrator can bring SD up.

     WHAT IS DELIBERATELY NOT GATED, BECAUSE SD SPAWNS ITSELF.  op_kernel.c
     builds "-p<n>" and forks sd for every PHANTOM, and the client, network
     and API paths use -C, -N and -Q.  Gating them would break phantoms, the
     client library, network logins and the API - the last of which is what
     this port is for (PROJECT_STATUS.md 1).

     20 Aug 26 Windows port - AND THE REASON THAT USED TO BE GIVEN FOR IT IS
     FALSE FOR ONE OF THOSE FOUR.  It read "Those children inherit an ORDINARY
     user's token".  True for PHANTOM and for -C, whose parent is a user's own
     sd.exe.  NOT TRUE FOR THE API: its parent is sdwind, which is a Windows
     service running as LocalSystem, so an API session inherits SYSTEM'S
     token.  Measured 20 Aug 2026 with gplbld/verify-apiadmin.ps1 - a
     PROGRAMMER-tier account over a remote API connection opened and wrote
     $cred, which is granted to SYSTEM and Administrators alone.

     THE DECISION NOT TO GATE IS UNCHANGED AND IS STILL RIGHT - check_admin()
     is about the COMMAND LINE, and these children are spawned by SD rather
     than typed by anybody.  What is wrong is only the sentence that said the
     children are harmless because they are unprivileged.  This is the third
     place in the tree to rest on that assumption; APISRVR carried the other
     two.  PROJECT_STATUS.md's opening section has the finding and the fix
     options, and nothing is fixed yet.                                     */

  /* 03 Sep 26 Windows port - PRE_RELEASE_FIXES.md 96, AND THIS SITE IS THE ONE
     THE ENTRY WAS FILED FOR.  The old message told an already-elevated
     administrator to elevate, because a check that could not COMPLETE returned
     the same FALSE as a check that answered no.  On Cygwin that is reachable
     without any memory failure: getgroups() resolves through Windows, so a
     domain account with the controller unreachable lands here.

     IT PRINTS RATHER THAN LOGGING, AND THAT IS FORCED.  check_admin() runs
     from comlin() at sd.c:175 and bind_sysseg() is at :180, so sysseg is still
     init(NULL) - log_message() dereferences it unguarded (k_error.c:582) and
     would crash at start-up.  priv_log_undetermined() tests sysseg for exactly
     this reason and would silently do nothing here, which is why this site
     does not call it.  stderr is all there is, and it already printed.     */

  if (!IsElevated(&why)) {
    if (why != PRIV_ANSWERED) {
      fprintf(stderr, "Cannot tell whether this session is elevated: %s.\n"
                      "Refusing rather than guessing - this is NOT a statement "
                      "that you lack administrator rights.\n",
              priv_why_text(why));
    } else {
      fprintf(stderr, "This command needs an elevated session - "
                      "start the shell with \"Run as administrator\"\n");
    }
    exit(1);
  }
}

/* ====================================================================== */

/* 24 Oct 26 dm - W.11 F9.  The p-code every session runs used to be the copy the starter put in the shared segment, which any member of sdusers
   can write: a changed byte there was code in the next session of anybody, SDSYS included.  A session now reads <sysdir>/bin/pcode itself, once, into
   its own memory (30 KB), from the system directory its configuration names.  The file is held to the rule the global catalogue is (object.c,
   gcat_object_writable()): refused when others, or the group sdusers, can write it, or when it cannot be examined.  The segment's copy is still made at
   start (the layout is unchanged) and nothing runs from it.                                                                                         */

Private u_char *pcode_image = NULL;
Private int pcode_image_len = 0;

Private bool read_pcode_image(void) {
  char path[MAX_PATHNAME_LEN + 1];
  struct stat st;
  struct group *gr;
  int fd;

  if (sd_sysdir()[0] == '\0') {
    fprintf(stderr, "Cannot read pcode file - no system directory (is the configuration file readable?)\n");
    return FALSE;
  }
  if (snprintf(path, MAX_PATHNAME_LEN + 1, "%s%cbin%cpcode", sd_sysdir(), DS, DS) >= (MAX_PATHNAME_LEN + 1)) {
    fprintf(stderr, "Overflowed file/pathname length in read_pcode_image()!\n");
    return FALSE;
  }
  if (((fd = open(path, O_RDONLY | O_BINARY)) < 0) || (fstat(fd, &st) != 0)) {
    fprintf(stderr, "Cannot read pcode file - %s.\n", strerror(errno));
    if (fd >= 0)
      close(fd);
    return FALSE;
  }
  gr = getgrnam("sdusers");
  if ((st.st_mode & S_IWOTH) || ((st.st_mode & S_IWGRP) && (gr != NULL) && (st.st_gid == gr->gr_gid)) || !S_ISREG(st.st_mode) || (st.st_size <= 0)) {
    fprintf(stderr, "The pcode file is not trusted (it is writable by others or by sdusers, or it is not a file).\n");
    close(fd);
    return FALSE;
  }
  pcode_image_len = (int)st.st_size;
  if ((pcode_image = (u_char *)malloc(pcode_image_len)) == NULL) {
    fprintf(stderr, "Cannot read pcode file - no memory.\n");
    close(fd);
    return FALSE;
  }
  if (read(fd, pcode_image, pcode_image_len) != pcode_image_len) {
    fprintf(stderr, "Unable to load pcode [%d].\n", errno);
    free(pcode_image);
    pcode_image = NULL;
    close(fd);
    return FALSE;
  }
  close(fd);
  return TRUE;
}

Private bool load_pcode(char *pname, u_char **ptr) {
  char u_pname[MAX_PROGRAM_NAME_LEN + 1];
  OBJECT_HEADER *obj;
  int i;
  u_char *pcode;

  if ((pcode_image == NULL) && !read_pcode_image())
    return FALSE;
  pcode = pcode_image;

  /* Take a local copy of the pcode name and force it to lower case, the
     canonical case of every program name since RELEASE_1.1 5 stage 3a.  The
     names come from pcode.h, already lower, so this only guards a future
     entry; the headers they must match are written by bbcmp.py.         */

  strcpy(u_pname, pname);
  LowerCaseString(u_pname);

  /* Search for this item in the pcode library */
  for (i = 0; i < pcode_image_len; i += (obj->object_size + 3) & ~3) {
    obj = (OBJECT_HEADER *)(pcode + i);
    if (obj->magic == HDR_MAGIC_INVERSE) {
      convert_object_header(obj);
    } else if (obj->magic != HDR_MAGIC) {
      fprintf(stderr, "Pcode is corrupt (%s)\n", u_pname);
      return FALSE;
    }

    if (!strcmp(obj->ext_hdr.prog.program_name, u_pname)) { /* Found it */
      *ptr = pcode + i;
      return TRUE;
    }
  }

  fprintf(stderr, "Pcode item %s not found\n", u_pname);
  return FALSE;
}

/* END-CODE */
