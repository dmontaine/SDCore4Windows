"""test-spooler-units.py - SPOOLER is Linux's command (RELEASE_1.1 430), and nothing a user can set reaches PowerShell unquoted.

WHY IT EXISTS.  RELEASE_1.1 219 (12 Nov 2026; owner: parity decides) made sd.conf's SPOOLER a printer NAME here, where Linux's is the
command a job is handed to.  The 3 Dec re-check of the deviations (RELEASE_1.1 423) found that a choice, not an OS need, and RELEASE_1.1
430 made it Linux's: spool_print_job() (gplsrc/linuxprt.c) runs "<SPOOLER> [-n copies] [-d printer] [-t banner] [-o options]
[-o landscape] <job file>" through PowerShell.  The SPOOLER text is the administrator's and is run as written, as Linux hands it to sh;
every argument after it can be set by any program (SETPTR, SETPU) and so goes through ps_quote().  A print unit's own SPOOLER counts only
with the OS access gate (Linux 5315c65).  Empty is the Windows default printer (Out-Printer; Linux agreed, mail 2026-12-03T1000).  A
SPOOLER whose first word is no command PowerShell can find is still a printer NAME, so a 2.0-0 setting prints where it did.

WHAT IT CHECKS.  S1 the SPOOLER text reaches the script only as the command itself, its first word through spooler_first_word() and
the whole through ps_quote() (for the printer-name fallback); the banner, the options and the printer are each ps_quote()d; S2 a print
unit's own SPOOLER only with os_gate_open(), else sd.conf's; S3 config.table says SPOOLER is live; S4 the command runs only when
Get-Command finds its first word, else the 2.0-0 printer name; S5 with no SPOOLER the Windows default printer (Out-Printer, no
command).  Free: reads files.  --selftest breaks a copy of each in memory and each check must go red.
"""
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
SD64 = os.path.normpath(os.path.join(HERE, '..'))
LINUXPRT = os.path.join(SD64, 'gplsrc', 'linuxprt.c')
TABLE = os.path.join(SD64, 'sdsys', 'config.table')


def read(p):
    with open(p, encoding='latin-1') as f:
        return f.read()


def body_of(src, name):
    m = re.search(r'\n(?:void|int|bool)\s+' + re.escape(name) + r'\s*\([^)]*\)\s*\{', src)
    if not m:
        return ''
    i, depth = m.end(), 1
    while i < len(src) and depth:
        depth += {'{': 1, '}': -1}.get(src[i], 0)
        i += 1
    return src[m.end():i]


def checks(prt, table):
    out = []
    body = body_of(prt, 'spool_print_job')
    uses = [u.strip() for u in re.findall(r'[^\n]*\bspooler\b[^\n]*', body) if not u.strip().startswith(('/*', '*'))]
    s1 = (bool(body) and 'spooler_first_word(qfirst, sizeof(qfirst), spooler) < 0' in body
          and 'ps_quote(qspool, sizeof(qspool), spooler) < 0' in body
          and 'ps_quote(qarg, sizeof(qarg), pu->banner) < 0' in body and 'ps_quote(qarg, sizeof(qarg), pu->options) < 0' in body
          and 'ps_quote(qprinter, sizeof(qprinter), pu->printer_name) < 0' in body
          and '"$global:LASTEXITCODE = 0; & %s%s %s; if ($LASTEXITCODE) { exit $LASTEXITCODE } } "' in body
          and 'qfirst, spooler, args, qfile, qfile, copies, qprinter[0] ? qprinter : qspool' in body)
    out.append(('S1 the SPOOLER text is the command as written; every argument after it (printer, banner, options, file) is ps_quote()d', s1,
                'uses: %s' % uses))
    s2 = ("if ((pu->spooler != NULL) && (pu->spooler[0] != '\\0') && os_gate_open())\n    spooler = pu->spooler;\n"
          "  else if (pcfg.spooler[0] != '\\0')\n    spooler = pcfg.spooler;" in body)
    out.append(('S2 a print unit\'s own SPOOLER only with the OS access gate, else sd.conf\'s (Linux 5315c65)', s2, ''))
    rows = [l for l in table.splitlines() if l.startswith('SPOOLER|')]
    s3 = len(rows) == 1 and rows[0].split('|')[6] == 'live'
    out.append(('S3 config.table has one SPOOLER row and it is live', s3, 'rows: %s' % [r[:60] for r in rows]))
    s4 = '"try { if (Get-Command -Name %s -ErrorAction SilentlyContinue) { "' in body and \
         '"else { $t = Get-Content -LiteralPath %s; 1..%d | ForEach-Object { $t | Out-Printer -Name %s } } } "' in body
    out.append(('S4 the command runs only when Get-Command finds its first word; else SPOOLER is the 2.0-0 printer name', s4, ''))
    s5 = re.search(r'\} else\s*\n(?:\s*/\*.*?\*/\s*\n)?\s*if \(snprintf\(script, sizeof\(script\),\s*\n\s*"\$ErrorActionPreference = \'Stop\'; "\s*\n\s*'
                   r'"try \{ \$t = Get-Content -LiteralPath %s; "\s*\n\s*"1\.\.%d \| ForEach-Object \{ \$t \| Out-Printer%s%s \} \} "', body, re.S)
    out.append(('S5 with no SPOOLER the job goes to Out-Printer (the Windows default printer, or AT\'s), and no command runs', s5 is not None, ''))
    return out


def run(prt, table, quiet=False):
    res = checks(prt, table)
    bad = [r for r in res if not r[1]]
    if not quiet:
        print('linuxprt.c : %s' % LINUXPRT)
        print('config.table: %s' % TABLE)
        for name, ok, why in res:
            print('  [%s] %s%s' % ('PASS' if ok else 'FAIL', name, '' if ok else '  ' + why))
    return bad


def selftest(prt, table):
    mutants = [
        ('S1', 'the banner goes into the command unquoted', lambda p, t: (p.replace('ps_quote(qarg, sizeof(qarg), pu->banner) < 0', 'snprintf(qarg, sizeof(qarg), "%s", pu->banner) < 0', 1), t)),
        ('S1', 'the printer-name fallback takes SPOOLER unquoted', lambda p, t: (p.replace('ps_quote(qspool, sizeof(qspool), spooler) < 0', 'snprintf(qspool, sizeof(qspool), "%s", spooler) < 0', 1), t)),
        ('S2', 'a print unit\'s SPOOLER without the OS gate', lambda p, t: (p.replace("(pu->spooler[0] != '\\0') && os_gate_open())", "(pu->spooler[0] != '\\0'))", 1), t)),
        ('S3', 'config.table marks SPOOLER inert again', lambda p, t: (p, t.replace('SPOOLER|text||||session|live|', 'SPOOLER|text||||session|inert|', 1))),
        ('S4', 'the command runs without asking Get-Command', lambda p, t: (p.replace('"try { if (Get-Command -Name %s -ErrorAction SilentlyContinue) { "', '"try { if ($true -or %s) { "', 1), t)),
        ('S5', 'no SPOOLER runs lp, as on Linux', lambda p, t: (p.replace('"1..%d | ForEach-Object { $t | Out-Printer%s%s } } "', '"1..%d | ForEach-Object { lp %s%s } } "', 1), t)),
    ]
    missed = 0
    for want, label, fn in mutants:
        p2, t2 = fn(prt, table)
        if (p2, t2) == (prt, table):
            print('  [MISSED] %s: the mutation changed nothing' % label)
            missed += 1
            continue
        names = [r[0][:2] for r in run(p2, t2, quiet=True)]
        ok = want in names
        missed += 0 if ok else 1
        print('  [%s] %s -> %s' % ('caught' if ok else 'MISSED', label, names))
    print('selftest: %d of %d mutants caught' % (len(mutants) - missed, len(mutants)))
    return 1 if missed else 0


if __name__ == '__main__':
    if not (os.path.isfile(LINUXPRT) and os.path.isfile(TABLE)):
        print('test-spooler-units: NO TREE - %s or %s missing' % (LINUXPRT, TABLE))
        sys.exit(2)
    prt, table = read(LINUXPRT), read(TABLE)
    if '--selftest' in sys.argv[1:]:
        if run(prt, table, quiet=True):
            print('selftest: the real files fail, so mutants prove nothing')
            sys.exit(1)
        sys.exit(selftest(prt, table))
    bad = run(prt, table)
    print('test-spooler-units: %s' % ('PASSED - 5 checks' if not bad else 'FAILED - %d of 5' % len(bad)))
    sys.exit(1 if bad else 0)
