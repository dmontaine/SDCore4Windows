/* LINUXPRT.C
 * Printer i/o (Linux)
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
 * 03 Dec 26 Windows port - RELEASE_1.1 430 (deviation record row 17, a choice, not OS; owner 12 Nov "parity decides"): SPOOLER is Linux's
 *           COMMAND, given Linux's arguments (-n, -d, -t, -o, -o landscape, the job file) and run by PowerShell; a print unit's own
 *           SPOOLER only with the OS access gate.  Empty is the Windows default printer (Linux agreed, mail 2026-12-03T1000).  A SPOOLER
 *           whose first word is no command is still a printer NAME, so a 2.0-0 setting prints where it did after an upgrade.
 * 13 Nov 26 Windows port - RELEASE_1.1 219: a refused job names the printer it was sent to.  When that name came from SPOOLER
 *           the message printed the print unit's own name, which is unset on that path ("printer (null)").  Found by reading.
 *           It prints qprinter, the quoted name Windows was given, so SPOOLER is still read only through ps_quote.
 * 12 Nov 26 Windows port - RELEASE_1.1 219 (owner: parity decides): sd.conf's SPOOLER is the printer a job goes to when SETPTR names none
 *           (Linux: the lp command, such as "lp -d office"; Windows prints with Out-Printer, so here it is a printer NAME).  Quoted
 *           exactly as an AT name is, so it is never a command.  Empty, as delivered: the Windows default printer, as before.
 * 17 Sep 26 Windows port - RELEASE_1.1 54: spool_print_job() hands the job
 *           to WINDOWS PRINTING through PowerShell's Out-Printer - the
 *           session user's default printer, or the one SETPTR named with AT
 *           - started with fork/execl and waited for, no shell.  Until now
 *           it built an "lp" line and ran it through system(), and the
 *           install has no shell and no lp: every mode-1 job was written,
 *           then vanished with no message (gplbld/probe-system.c measured
 *           system() answering 127 under the installed runtime).  Owner's
 *           ruling, 17 Sep 2026: the default Windows printer, as upstream
 *           OpenQM does.  The Linux command build and its shell quoting are
 *           gone with it; git has them.
 * 17 Sep 26 Same day: the -Command text catches its own error and writes
 *           only the message, so a wrong AT name shows the user one sentence
 *           from Windows and one from SD, not PowerShell's six-line dump
 *           (seen on verify-print b177/b178).  Owner: "fix powershell dump".
 * 18 Oct 26 Windows port - from Linux 5315c65 - spool_print_job(): a print unit's own SPOOLER string (SETPTR ... SPOOLER, SETPU PU$SPOOLER: any program can set it) is the start
 *               of a shell command handed to system(), so it is used only by a session that holds the OS access gate (the administrator or
 *               OS.EXECUTE, os_gate_open()); anyone else prints through the configured spooler or lp.  Found by the QM4 evaluation and
 *               reproduced: an ordinary account with SH and OS.EXECUTE off ran "touch ...; true" through it.
 * 31 Dec 23 SD launch - prior history suppressed
 * END-HISTORY
 *
 * START-DESCRIPTION:
 *
 * Printers work by diverting the output to the prt subdirectory of the
 * SDSYS account and then feeding this file to the spooler.  On Linux the
 * spooler is lp; here it is Windows printing, reached through PowerShell:
 *
 *   powershell.exe -NoProfile -NonInteractive -Command
 *       "Get-Content -LiteralPath '<job file>' | Out-Printer"
 *   ... | Out-Printer -Name '<printer>'          when SETPTR ... AT <printer>
 *
 * Out-Printer with no -Name IS the Windows default printer.  THAT IS PER
 * USER: a console session prints to the signed-in user's default; an API or
 * ssh session runs as the SD user through S4U or sshd with no profile loaded
 * and may have no default printer at all, so such a session should name the
 * printer in SETPTR.  That is how Windows printers work, not a defect here.
 *
 * WHAT CARRIES OVER AND WHAT DOES NOT.  COPIES n becomes n passes over the
 * job.  AT names the printer.  BANNER, the -o options string and LANDSCAPE
 * had lp meanings and have no Out-Printer equivalent; they are accepted by
 * SETPTR as before and ignored here, and the description of SETPTR in the
 * documentation is where that is said to the user.  Out-Printer sends the
 * text as the printer's default form.
 *
 * WHY fork/execl AND NOT system().  system() is "/bin/sh -c" and the install
 * ships no shell (RELEASE_1.1 37 found the same thing in sdwind).  PowerShell
 * is found the way op_sh.c finds it, sd_powershell_path(), and started
 * directly; the arguments go to execl() as separate strings, so the only
 * quoting is PowerShell's own inside the -Command text, where a single quote
 * in a name is doubled.  The child is waited for, because end_file() removes
 * the job file the moment this returns - a job handed to a child that has not
 * yet read it would print nothing.
 *
 * FAILURES ARE SAID, ON THE TERMINAL.  The old code's only message was for an
 * over-long command line; a spooler that failed said nothing.  Now a launch
 * that cannot happen, or a PowerShell that exits non-zero (no such printer,
 * no default printer), is reported with tio_printf() so the user who typed
 * the PRINT sees why nothing came out.
 *
 * END-DESCRIPTION
 *
 * START-CODE
 */

#include "sd.h"
#include "tio.h"
#include "config.h"
#include "options.h"

#include <sys/wait.h>

#define FILE_BUFF_SIZE 1024

void to_file(PRINT_UNIT* pu, char* str, int16_t bytes);

/* ======================================================================
   to_printer  -  Send text to printer                                    */

void to_printer(pu, str, bytes) PRINT_UNIT* pu;
char* str;
int16_t bytes;
{ to_file(pu, str, bytes); }

/* ======================================================================
   validate_printer()  -  Check printer name is valid                     */

bool validate_printer(printer_name) char* printer_name;
{ return TRUE; }

/* ======================================================================
   end_printer()  -  End access to printer                                */

void end_printer(pu) PRINT_UNIT* pu;
{
  if (!(pu->flags & PU_KEEP_OPEN)) {
    end_file(pu);
  }
}

/* ======================================================================
   ps_quote()  -  src inside PowerShell single quotes, ' doubled

   Returns the length written, or -1 if it does not fit.  Single quotes are
   the only character PowerShell interprets inside a single-quoted string, so
   doubling them is the whole of the escaping.                             */

static int ps_quote(char* dst, int dst_size, const char* src) {
  int n = 0;

  if (dst_size < 3)
    return -1;
  dst[n++] = '\'';
  for (; *src != '\0'; src++) {
    if (*src == '\'') {
      if (n + 3 >= dst_size)
        return -1;
      dst[n++] = '\'';
      dst[n++] = '\'';
    } else {
      if (n + 2 >= dst_size)
        return -1;
      dst[n++] = *src;
    }
  }
  dst[n++] = '\'';
  dst[n] = '\0';
  return n;
}

/* ======================================================================
   spool_print_job()  -  Hand the finished job file to Windows printing   */

/* 03 Dec 26 Windows port - RELEASE_1.1 430: the first word of a SPOOLER command, PowerShell-quoted, for Get-Command: up to the first
   blank, or a whole "double-quoted" path.  -1 when it does not fit or is empty. */
static int spooler_first_word(char* dst, int dst_size, const char* spooler) {
  char w[MAX_PATHNAME_LEN + 1];
  int n = 0;
  const char* p = spooler;

  while (*p == ' ')
    p++;
  if (*p == '"') {
    for (p++; (*p != '\0') && (*p != '"') && (n < (int)sizeof(w) - 1); p++)
      w[n++] = *p;
  } else {
    for (; (*p != '\0') && (*p != ' ') && (n < (int)sizeof(w) - 1); p++)
      w[n++] = *p;
  }
  w[n] = '\0';
  if (n == 0)
    return -1;
  return ps_quote(dst, dst_size, w);
}

void spool_print_job(PRINT_UNIT* pu) {
  char psh[MAX_PATHNAME_LEN + 1];
  char qfile[MAX_PATHNAME_LEN + 8];
  char qprinter[MAX_PATHNAME_LEN + 8];
  char qfirst[MAX_PATHNAME_LEN + 8];
  char qspool[MAX_PATHNAME_LEN + 8];
  char qarg[MAX_PATHNAME_LEN + 8];
  char args[4 * MAX_PATHNAME_LEN + 64];
  char script[8 * MAX_PATHNAME_LEN + 512];
  const char* spooler = NULL;
  int copies = (pu->copies > 1) ? pu->copies : 1;
  int an = 0;
  pid_t cpid;
  int status = 0;

  if (ps_quote(qfile, sizeof(qfile), pu->file.pathname) < 0) {
    tio_printf("Print job not sent: the job file's name is too long\n");
    return;
  }

  /* 03 Dec 26 Windows port - RELEASE_1.1 430 (deviation record row 17, a choice, not OS; the owner, 12 Nov: "parity decides").  SPOOLER is
     Linux's: the COMMAND a job is handed to, "<spooler> [-n copies] [-d printer] [-t banner] [-o options] [-o landscape] <job file>".
     A print unit's own SPOOLER (SETPTR ... SPOOLER, SETPU PU$SPOOLER) counts only in a session that holds the OS access gate, as Linux's
     5315c65; otherwise sd.conf's.  It is run by PowerShell as written (the administrator's text, as Linux's goes to sh), and every
     argument after it is a single-quoted literal (ps_quote).  Empty, as delivered, is the Windows default printer (Out-Printer), as
     Linux's empty SPOOLER is lp's default - agreed with Linux, mail 2026-12-03T1000.  KEPT FROM 2.0-0 FOR AN UPGRADE: a SPOOLER whose
     first word is no command PowerShell can find is a printer NAME, as it was (12 Nov, RELEASE_1.1 219), so a setting made then still
     prints where it did. */
  if ((pu->spooler != NULL) && (pu->spooler[0] != '\0') && os_gate_open())
    spooler = pu->spooler;
  else if (pcfg.spooler[0] != '\0')
    spooler = pcfg.spooler;

  qprinter[0] = '\0';
  if (pu->printer_name != NULL && pu->printer_name[0] != '\0') {
    if (ps_quote(qprinter, sizeof(qprinter), pu->printer_name) < 0) {
      tio_printf("Print job not sent: the printer name is too long\n");
      return;
    }
  }

  if (spooler != NULL) {
    if ((spooler_first_word(qfirst, sizeof(qfirst), spooler) < 0) || (ps_quote(qspool, sizeof(qspool), spooler) < 0)) {
      tio_printf("Print job not sent: the SPOOLER setting is too long or empty\n");
      return;
    }
    /* Linux's arguments, in Linux's order, each only when Linux gives it */
    args[0] = '\0';
    if (copies > 1)
      an += snprintf(args + an, sizeof(args) - an, " '-n' '%d'", copies);
    if (qprinter[0] && (an < (int)sizeof(args)))
      an += snprintf(args + an, sizeof(args) - an, " '-d' %s", qprinter);
    if ((pu->banner != NULL) && (an < (int)sizeof(args))) {
      if (ps_quote(qarg, sizeof(qarg), pu->banner) < 0) {
        tio_printf("Print job not sent: the banner is too long\n");
        return;
      }
      an += snprintf(args + an, sizeof(args) - an, " '-t' %s", qarg);
    }
    if ((pu->options != NULL) && (an < (int)sizeof(args))) {
      if (ps_quote(qarg, sizeof(qarg), pu->options) < 0) {
        tio_printf("Print job not sent: the options are too long\n");
        return;
      }
      an += snprintf(args + an, sizeof(args) - an, " '-o' %s", qarg);
    }
    if ((pu->flags & PU_LAND) && (an < (int)sizeof(args)))
      an += snprintf(args + an, sizeof(args) - an, " '-o' 'landscape'");
    if (an >= (int)sizeof(args)) {
      tio_printf("Print job not sent: the print command is too long\n");
      return;
    }
    if (snprintf(script, sizeof(script),
                 "$ErrorActionPreference = 'Stop'; "
                 "try { if (Get-Command -Name %s -ErrorAction SilentlyContinue) { "
                 "$global:LASTEXITCODE = 0; & %s%s %s; if ($LASTEXITCODE) { exit $LASTEXITCODE } } "
                 "else { $t = Get-Content -LiteralPath %s; 1..%d | ForEach-Object { $t | Out-Printer -Name %s } } } "
                 "catch { [Console]::Error.WriteLine($_.Exception.Message); exit 1 }",
                 qfirst, spooler, args, qfile, qfile, copies, qprinter[0] ? qprinter : qspool) >= (int)sizeof(script)) {
      tio_printf("Print job not sent: the print command is too long\n");
      return;
    }
  } else
  /* The job text is read once; each copy is one Out-Printer.  With no -Name
     Out-Printer uses the session user's default printer.  The try/catch is
     for the user's screen: PowerShell's child shares this session's stderr,
     and an uncaught error there is six lines of CategoryInfo and carets
     before the one line below that says what happened.  The catch leaves
     Windows' own sentence ("Settings to access printer 'x' are not valid.")
     and exit 1. */
  if (snprintf(script, sizeof(script),
               "$ErrorActionPreference = 'Stop'; "
               "try { $t = Get-Content -LiteralPath %s; "
               "1..%d | ForEach-Object { $t | Out-Printer%s%s } } "
               "catch { [Console]::Error.WriteLine($_.Exception.Message); exit 1 }",
               qfile, copies,
               qprinter[0] ? " -Name " : "", qprinter) >= (int)sizeof(script)) {
    tio_printf("Print job not sent: the print command is too long\n");
    return;
  }

  sd_powershell_path(psh, sizeof(psh));

  /* 18 Oct 26 Windows port - from Linux 88dce92 (openQM SPOOL.COMMAND): a diagnostic aid - show the
     command the print is about to run.  Linux shows its lp command line; here the command is the
     PowerShell invocation below (an OS difference: the same option, this port's command). */
  if (Option(OptSpoolCommand))
    tio_printf("%s -NoProfile -NonInteractive -ExecutionPolicy Bypass -Command %s\n", psh, script);

  cpid = fork();
  if (cpid < 0) {
    tio_printf("Print job not sent: cannot start PowerShell (errno %d)\n", errno);
    return;
  }
  if (cpid == 0) {
    execl(psh, "powershell.exe", "-NoProfile", "-NonInteractive",
          "-ExecutionPolicy", "Bypass", "-Command", script, (char*)NULL);
    _exit(127);                       /* only reached if exec failed */
  }
  if (waitpid(cpid, &status, 0) < 0) {
    tio_printf("Print job sent, but its outcome could not be read (errno %d)\n", errno);
    return;
  }
  /* 15 Oct 26 dm - QM4 gaps Q-18: SYSTEM(20), the count of jobs passed to the spooler, for all sessions.
     18 Oct 26 Windows port: counted when PowerShell has run, as Linux counts after system(cmd), whatever the outcome. */
  __atomic_fetch_add(&sysseg->print_jobs, 1, __ATOMIC_SEQ_CST);
  if (!WIFEXITED(status) || WEXITSTATUS(status) != 0) {
    if (WIFEXITED(status) && WEXITSTATUS(status) == 127)
      tio_printf("Print job not sent: PowerShell did not start (%s)\n", psh);
    else if (spooler != NULL)      /* 03 Dec 26 - RELEASE_1.1 430: the SPOOLER command, or the SPOOLER printer of 2.0-0 */
      tio_printf("Print job not sent: SPOOLER %s ended with status %d\n", qspool, WIFEXITED(status) ? WEXITSTATUS(status) : -1);
    else if (qprinter[0])
      tio_printf("Print job not sent: Windows refused it for printer %s (exit %d) - is the name right?\n",
                 qprinter, WIFEXITED(status) ? WEXITSTATUS(status) : -1);
    else
      tio_printf("Print job not sent: Windows refused it for the default printer (exit %d) - is one set for this user?\n",
                 WIFEXITED(status) ? WEXITSTATUS(status) : -1);
  }
}

/* END-CODE */
