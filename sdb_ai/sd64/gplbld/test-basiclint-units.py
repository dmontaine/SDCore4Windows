#!/usr/bin/env python
r"""Free-tier guard: lint the SD BASIC sources in sdsys/gpl.bp.

WHY.  2 Dec 2026: an AccountMigration change shipped `'the dump''s items'`.
SD BASIC has no '' escape - the string ends at `dump` - and the program did
not compile.  Two reviews by reading missed it and bbcmp cannot compile that
program, so nothing caught it before Linux did (memory
sd-basic-no-doubled-quote).  A rule that a reader has to remember is a rule
that gets missed; this one is mechanical, so a guard checks it.

THE RULES, each named in every finding:
  B1  a doubled quote: a '...' (or "...") literal closes and the SAME quote
      opens again at once, as in 'it''s'.  An empty string by itself (x = '')
      is legal and is not flagged.
  B2  a CR byte (the tree is LF).
  B3  a byte above 0x7F outside a comment.  Some shipped files carry them on
      purpose (opcodes.h holds field marks inside its strings), so B3 FAILS
      only when a file changed since HEAD has more such lines than HEAD had;
      the rest are printed as info.
  B4  a merge conflict marker line (<<<<<<< , =======, >>>>>>> ).
  B5  START-HISTORY with no END-HISTORY.

THE TOKENIZER follows the compiler, not a guess.  gplsrc/op_str3.c (RMVTKN)
starts a string token at ", ' AND \ - all three are delimiters - and ends it
at the same character, with no escape.  A comment is a line whose first token
starts with * or !, or the rest of a line after a ; whose next token starts
with * or ! (bcomp, "Rest of line is a comment"), or a REM line.  Strings do
not span lines.

KNOWN: a finding in shipped code that is a real defect is NOT fixed by this
guard; it is listed in KNOWN with a reason, printed as KNOWN, and does not
fail the run until the owner decides.

Usage:
  python test-basiclint-units.py              lint gpl.bp (exit 0 pass, 1 fail, 2 NO TREE)
  python test-basiclint-units.py --file PATH  lint one file (the post-edit hook)
  python test-basiclint-units.py --selftest   planted defects and clean text
"""

import os
import re
import subprocess
import sys

NAME = 'test-basiclint-units'
HERE = os.path.dirname(os.path.abspath(__file__))
SD64 = os.path.dirname(HERE)
GPLBP = os.path.join(SD64, 'sdsys', 'gpl.bp')

# gpl.bp held 540 files on 3 Dec 2026.  Fewer than this means the guard read
# the wrong directory or a broken checkout, and a clean sweep of nothing is
# not a pass.
MIN_FILES = 300

# 'gpl.bp/<name>:<line>': ('<rule>', '<reason>').  Empty on 3 Dec 2026: the
# first run over the tree found no B1, B2, B4 or B5, and every B3 line was
# unchanged since HEAD.
KNOWN = {
}

QUOTES = ('"', "'", '\\')
REM_RE = re.compile(r'(?i)REM(\s|$)')
MARKER_RE = re.compile(r'^(<{7} |>{7} |={7}$)')


def scan_line(s):
    """Return (comment_start or None, [B1 columns], code_text) for one line.

    s has no line terminator.  code_text is the part that is not comment.
    """
    stripped = s.lstrip(' \t')
    if stripped[:1] in ('*', '!') or REM_RE.match(stripped):
        return 0, [], ''
    n = len(s)
    i = 0
    delim = None
    b1 = []
    cstart = None
    while i < n:
        c = s[i]
        if delim is not None:
            if c == delim:
                delim = None
                # The literal just closed.  The same quote straight after it
                # opens a NEW literal - which is what '' inside 'it''s' does.
                if c in ('"', "'") and i + 1 < n and s[i + 1] == c:
                    b1.append(i + 1)
            i += 1
            continue
        if c in QUOTES:
            delim = c
        elif c == ';':
            j = i + 1
            while j < n and s[j] in ' \t':
                j += 1
            if j < n and s[j] in ('*', '!'):
                cstart = i
                break
        i += 1
    code = s if cstart is None else s[:cstart]
    return cstart, b1, code


def has_high(text):
    return any(ord(ch) > 127 for ch in text)


def high_code_lines(data):
    """Line numbers (1-based) holding a byte > 0x7F outside a comment."""
    out = []
    for n, line in enumerate(data.decode('latin-1').split('\n'), 1):
        _, _, code = scan_line(line.rstrip('\r'))
        if has_high(code):
            out.append(n)
    return out


def lint(label, data, head=None, changed=False):
    """Return findings: list of (label, line, rule, level, detail).

    level is 'FAIL' or 'info'.  head is the HEAD bytes of the same file, or
    None for a file not in HEAD; changed says whether it differs from HEAD.
    """
    found = []
    text = data.decode('latin-1')
    lines = text.split('\n')

    cr_lines = [n for n, l in enumerate(lines, 1) if '\r' in l]
    if cr_lines:
        found.append((label, cr_lines[0], 'B2', 'FAIL',
                      '%d CR byte(s) on %d line(s), first at line %d'
                      % (text.count('\r'), len(cr_lines), cr_lines[0])))

    for n, raw in enumerate(lines, 1):
        line = raw.rstrip('\r')
        if MARKER_RE.match(line):
            found.append((label, n, 'B4', 'FAIL', 'merge conflict marker: %r' % line[:20]))
        _, b1, _ = scan_line(line)
        for col in b1:
            found.append((label, n, 'B1', 'FAIL',
                          'doubled quote at column %d - SD BASIC has no %s%s escape; '
                          'the literal ends there: %s'
                          % (col + 1, line[col], line[col], line.strip()[:100])))

    if 'START-HISTORY' in text and 'END-HISTORY' not in text:
        n = next(i for i, l in enumerate(lines, 1) if 'START-HISTORY' in l)
        found.append((label, n, 'B5', 'FAIL', 'START-HISTORY with no END-HISTORY'))

    now_high = high_code_lines(data)
    if now_high:
        before = len(high_code_lines(head)) if head is not None else 0
        grew = changed and len(now_high) > before
        for n in now_high:
            found.append((label, n, 'B3', 'FAIL' if grew else 'info',
                          ('byte > 0x7F outside a comment (%d such line(s) now, %d at HEAD)'
                           % (len(now_high), before)) if grew else
                          'byte > 0x7F outside a comment, no more such lines than at HEAD'))
    return found


# ---------------------------------------------------------------- git helpers

def git(repo, *args):
    try:
        r = subprocess.run(['git', '-C', repo] + list(args), capture_output=True, timeout=30)
    except Exception:
        return None
    return r.stdout if r.returncode == 0 else None


def repo_of(path):
    out = git(os.path.dirname(os.path.abspath(path)) or '.', 'rev-parse', '--show-toplevel')
    return out.decode('utf-8', 'replace').strip() if out else None


def rel_to(repo, path):
    return os.path.relpath(os.path.abspath(path), repo).replace('\\', '/')


def changed_paths(repo, reldir):
    """Repo-relative paths under reldir that differ from HEAD or are untracked."""
    out = set()
    for args in (('diff', '--name-only', 'HEAD', '--', reldir),
                 ('ls-files', '--others', '--exclude-standard', '--', reldir)):
        b = git(repo, *args)
        if b:
            out.update(l.strip() for l in b.decode('utf-8', 'replace').splitlines() if l.strip())
    return out


def head_bytes(repo, rel):
    return git(repo, 'show', 'HEAD:' + rel)


# ---------------------------------------------------------------- reporting

def report(findings):
    """Print findings, apply KNOWN, return the number of failures."""
    fails = 0
    for label, n, rule, level, detail in findings:
        key = '%s:%d' % (label, n)
        if level == 'FAIL' and key in KNOWN and KNOWN[key][0] == rule:
            level = 'KNOWN'
            detail += '  [' + KNOWN[key][1] + ']'
        if level == 'FAIL':
            fails += 1
        print('  %s  %s  %-5s %s' % (key, rule, level, detail))
    return fails


def lint_one(path):
    try:
        with open(path, 'rb') as f:
            data = f.read()
    except OSError as e:
        print('%s --file: cannot read %s: %s' % (NAME, path, e))
        return 2
    print('%s --file %s (%d bytes)' % (NAME, os.path.abspath(path), len(data)))
    if b'\0' in data:
        print('  skipped: holds a NUL byte, not BASIC source')
        return 0
    repo = repo_of(path)
    head, changed = None, True
    if repo:
        rel = rel_to(repo, path)
        head = head_bytes(repo, rel)
        changed = head is None or head != data
    found = lint(os.path.basename(path), data, head, changed)
    fails = report(found)
    print('%s --file: %d finding(s), %d failure(s)' % (NAME, len(found), fails))
    return 1 if fails else 0


def lint_tree():
    if not os.path.isdir(GPLBP):
        print('%s: NO TREE - missing %s' % (NAME, GPLBP))
        return 2
    repo = repo_of(GPLBP)
    reldir = rel_to(repo, GPLBP) if repo else None
    changed = changed_paths(repo, reldir) if repo else set()
    print('%s: linting %s (%d file(s) differ from HEAD or are untracked)'
          % (NAME, GPLBP, len(changed)))

    names = sorted(n for n in os.listdir(GPLBP)
                   if os.path.isfile(os.path.join(GPLBP, n))
                   and ('.' not in n or n.lower().endswith('.h')))
    findings, linted, skipped = [], 0, []
    for n in names:
        p = os.path.join(GPLBP, n)
        with open(p, 'rb') as f:
            data = f.read()
        if b'\0' in data:
            skipped.append(n)
            continue
        linted += 1
        rel = (reldir + '/' + n) if reldir else n
        is_changed = rel in changed
        head = head_bytes(repo, rel) if (repo and is_changed) else None
        findings += lint('gpl.bp/' + n, data, head, is_changed)

    fails = report(findings)
    per = {}
    for f in findings:
        per.setdefault((f[2], f[3]), 0)
        per[(f[2], f[3])] += 1
    for rule in ('B1', 'B2', 'B3', 'B4', 'B5'):
        cells = ['%s %d' % (lvl, per[(rule, lvl)]) for lvl in ('FAIL', 'info') if (rule, lvl) in per]
        print('  %s: %s' % (rule, ', '.join(cells) if cells else 'none'))
    if skipped:
        print('  skipped (NUL byte, not source): ' + ', '.join(skipped))
    if linted < MIN_FILES:
        print('%s: CANNOT RUN - linted %d file(s), expected at least %d' % (NAME, linted, MIN_FILES))
        return 1
    print('%s: %d file(s) linted, %d finding(s), %d failure(s)' % (NAME, linted, len(findings), fails))
    return 1 if fails else 0


# ---------------------------------------------------------------- selftest

def selftest():
    def rules(text, head=None, changed=False):
        return sorted(set((r, lvl) for _, _, r, lvl, _ in
                          lint('t', text.encode('latin-1'), head, changed)))

    hdr = '* PROG\n* START-HISTORY:\n* 3 Dec 26 x\n* END-HISTORY\n'
    cases = [
        # (label, text, head, changed, expected set of (rule, level))
        ('B1 catches it\'\'s in a \'...\' literal', hdr + "x = 'the dump''s items'\n", None, False, [('B1', 'FAIL')]),
        ('B1 catches "" inside a "..." literal', hdr + 'x = "say ""hi"""\n', None, False, [('B1', 'FAIL')]),
        ('B1 catches \'\'\'\' (escape attempt for one quote)', hdr + "crt ''''\n", None, False, [('B1', 'FAIL')]),
        ('B1 passes an empty string x = \'\'', hdr + "x = ''\n", None, False, []),
        ('B1 passes if a # \'\' then b = \'\'', hdr + "if a # '' then b = ''\n", None, False, []),
        ('B1 passes kernel(K$X, \'\') and \'\' : \'\'', hdr + "y = kernel(K$X, '') : '' : ''\n", None, False, []),
        ('B1 ignores \'\' in a * comment line', hdr + "   * the dump''s items\n", None, False, []),
        ('B1 ignores \'\' in a ! comment line', hdr + "! it''s\n", None, False, []),
        ('B1 ignores \'\' after ;*', hdr + "x = 1 ;* don''t\n", None, False, []),
        ('B1 ignores \'\' after ; !', hdr + "x = 1 ; ! don''t\n", None, False, []),
        ('B1 ignores \'\' in a REM line', hdr + "REM it''s\n", None, False, []),
        ('B1 passes an apostrophe in "..."', hdr + 'x = "the dump\'s items"\n', None, False, []),
        ('B1 passes \'\' inside a \\...\\ literal', hdr + "x = \\it''s\\\n", None, False, []),
        ('B1 passes \'\\\\\' (backslashes inside \'...\')', hdr + "if d = '\\\\' then x = 1\n", None, False, []),
        ('B1 ;* inside a string is not a comment', hdr + "x = 'a ;* b' : 'c''d'\n", None, False, [('B1', 'FAIL')]),
        ('B2 catches a CR', hdr + 'x = 1\r\ny = 2\n', None, False, [('B2', 'FAIL')]),
        ('B2 passes LF only', hdr + 'x = 1\ny = 2\n', None, False, []),
        ('B3 info: high byte in code, file unchanged', hdr + 'x = "\xfe"\n', None, False, [('B3', 'info')]),
        ('B3 FAIL: new high byte in a changed file', hdr + 'x = "\xfe"\n', hdr.encode('latin-1'), True, [('B3', 'FAIL')]),
        ('B3 info: changed file, same count as HEAD', hdr + 'x = "\xfe"\nz = 1\n',
         (hdr + 'x = "\xfe"\n').encode('latin-1'), True, [('B3', 'info')]),
        ('B3 ignores a high byte in a comment', hdr + '* a \xe2\x94\x80 line\nx = 1 ;* \xe2\x96\x88\n', None, True, []),
        ('B4 catches <<<<<<< HEAD', hdr + '<<<<<<< HEAD\nx = 1\n', None, False, [('B4', 'FAIL')]),
        ('B4 catches ======= alone', hdr + 'x = 1\n=======\n', None, False, [('B4', 'FAIL')]),
        ('B4 catches >>>>>>> branch', hdr + '>>>>>>> Dev\n', None, False, [('B4', 'FAIL')]),
        ('B4 passes ======== in a comment', hdr + '* ========\n', None, False, []),
        ('B5 catches START-HISTORY without END', '* START-HISTORY:\n* x\nprogram p\n', None, False, [('B5', 'FAIL')]),
        ('B5 passes a closed history block', hdr + 'program p\n', None, False, []),
        ('clean: a file with no header at all', 'subroutine s(a)\n   a = 1\nreturn\n', None, False, []),
    ]
    bad = 0
    for label, text, head, changed, want in cases:
        got = rules(text, head, changed)
        ok = got == sorted(want)
        if not ok:
            bad += 1
        print('  [%s] %s%s' % ('pass' if ok else 'FAIL', label, '' if ok else '  got %r want %r' % (got, want)))

    # Mutants of a REAL file: plant each defect in a shipped source and the
    # guard must see it.  Guards against a tokenizer that passes everything.
    real = os.path.join(GPLBP, 'keyring_clear')
    mutants = 0
    if os.path.isfile(real):
        with open(real, 'rb') as f:
            base = f.read()
        if any(l[3] == 'FAIL' for l in lint('real', base)):
            print('  [FAIL] the live keyring_clear already fails; cannot plant mutants')
            bad += 1
        else:
            plants = [
                ('B1', base + b"   x = 'the dump''s items'\n"),
                ('B2', base.replace(b'\n', b'\r\n', 1)),
                ('B3', base + b'   x = "\xc3\xa9"\n'),
                ('B4', base + b'=======\n'),
                ('B5', base.replace(b'END-HISTORY', b'END-HISTORX')),
            ]
            for rule, data in plants:
                mutants += 1
                hit = [f for f in lint('real', data, base, True) if f[2] == rule and f[3] == 'FAIL']
                print('  [%s] mutant %s in keyring_clear%s'
                      % ('pass' if hit else 'FAIL', rule, '' if hit else '  NOT CAUGHT'))
                if not hit:
                    bad += 1
    else:
        print('  [FAIL] mutants: %s missing' % real)
        bad += 1

    total = len(cases) + mutants
    if total < 12:
        print('%s --selftest: only %d cases - nothing was really measured' % (NAME, total))
        return 1
    print('%s --selftest: %d cases (%d synthetic, %d mutants of a real file), %d failed'
          % (NAME, total, len(cases), mutants, bad))
    return 1 if bad else 0


def main():
    if '--selftest' in sys.argv:
        return selftest()
    if '--file' in sys.argv:
        i = sys.argv.index('--file')
        if i + 1 >= len(sys.argv):
            print('%s: --file needs a path' % NAME)
            return 2
        return lint_one(sys.argv[i + 1])
    return lint_tree()


if __name__ == '__main__':
    sys.exit(main())
