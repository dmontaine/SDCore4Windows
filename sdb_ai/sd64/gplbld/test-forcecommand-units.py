r"""test-forcecommand-units.py - SD's ssh ForceCommand runs under any Windows DefaultShell (RELEASE_1.1 411).

    python test-forcecommand-units.py

Exit 0 all checks passed, 1 a check failed, 2 the guard could not run.  No install, no elevation, no sshd: it runs the shells
itself and drives the PowerShell functions on sample text.

WHY IT EXISTS.  On ACEVM 30 Nov 2026 every ssh login failed after authentication ("C:\Program" not recognized) because
HKLM\SOFTWARE\OpenSSH\DefaultShell was PowerShell.  Win32-OpenSSH runs a forced command as ONE command line,
"<DefaultShell> <option> <ForceCommand text>", and the quoted long path SD wrote runs under cmd only.  The owner, 30 Nov:
"Yes, both before 2.0-1"; SD must not depend on which DefaultShell is installed; "Yes, repair on upgrade".

THE CHECKS
  F1  each shell, REALLY RUN: the text Get-ForceCommandText gives for a program whose path has a space (Git's whoami.exe under
      C:\Program Files) runs under cmd, Windows PowerShell and Git bash, built and started exactly as sshd builds it.
      CONTROL: the old quoted long path must FAIL under PowerShell, or the model is wrong and the guard refuses (exit 2).
  F2  the three copies of Get-ForceCommandText (allow-ssh-groups.ps1, remote-admin.ps1, Solo's solo-sshd.ps1) are the same.
  F3  every writer uses it: allow-ssh-groups' block, remote-admin's open arm, Solo's config.
  F4  Repair-ForceCommandLines rewrites SD's old lines in BOTH fences, leaves a ForceCommand outside them and one for another
      program alone, and a second pass changes nothing.
  F5  remote-admin's Get-RadminArmState reads an arm with the new text as open (and still the old one).
  F6  sd.iss runs allow-ssh-groups.ps1 -RepairForceCommand on a true upgrade (the else of "if not TrueUpgrade").
Every check prints what it used.  MUTANTS, one per check, must each turn their check red.
"""
import os
import re
import shutil
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
ASG = os.path.join(HERE, 'allow-ssh-groups.ps1')
RAD = os.path.join(HERE, 'remote-admin.ps1')
ISS = os.path.join(HERE, 'sd.iss')
SOLO = os.path.normpath(os.path.join(HERE, '..', '..', '..', '..', 'SDCore4WindowsSolo', 'sdb_ai', 'sd64', 'gplbld', 'solo-sshd.ps1'))
EXE = r'C:\Program Files\Git\usr\bin\whoami.exe'
SYS = os.environ.get('SystemRoot', r'C:\Windows')
PS = os.path.join(SYS, r'System32\WindowsPowerShell\v1.0\powershell.exe')
SHELLS = [('cmd', os.path.join(SYS, r'System32\cmd.exe'), '/c'), ('Windows PowerShell', PS, '-c'),
          ('Git bash', r'C:\Program Files\Git\bin\bash.exe', '-c')]


def read(p):
    with open(p, encoding='utf-8-sig', errors='replace', newline='') as f:
        return f.read().replace('\r\n', '\n')


def func(text, name):
    """The text of a PowerShell function, from its 'function NAME' line to the line that closes it at column 0."""
    m = re.search(r'(?m)^function ' + re.escape(name) + r'\b.*?^\}', text, re.S)
    return m.group(0) if m else None


def ps_run(script):
    d = tempfile.mkdtemp(prefix='fcu-')
    p = os.path.join(d, 'run.ps1')
    with open(p, 'w', encoding='utf-8', newline='\r\n') as f:
        f.write(script)
    r = subprocess.run([PS, '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', p], capture_output=True, text=True, timeout=120)
    shutil.rmtree(d, ignore_errors=True)
    return r.returncode, (r.stdout + r.stderr)


def fc_text(fn, exe):
    code, out = ps_run(fn + '\nWrite-Output ("TEXT=" + (Get-ForceCommandText \'' + exe.replace("'", "''") + '\'))\n')
    m = re.search(r'(?m)^TEXT=(.*)$', out)
    return m.group(1).strip() if m else None


def run_line(shell, opt, text):
    line = '"%s" %s %s' % (shell, opt, text)
    p = subprocess.run(line, capture_output=True, text=True, timeout=60)
    return line, p.returncode, (p.stdout + p.stderr).strip()


def judge(asg, rad, iss, solo, user, verbose):
    rows = []

    def ck(i, what, ok, ev):
        rows.append((i, ok))
        if verbose:
            print('  [%s] %s %s\n         %s' % ('PASS' if ok else 'FAIL', i, what, ev))

    fn = func(asg, 'Get-ForceCommandText')
    text = fc_text(fn, EXE) if fn else None
    ok1, ev1 = text is not None and not text.startswith('"'), ['text: %r' % text]
    if text:
        for name, shell, opt in SHELLS:
            if not os.path.isfile(shell):
                ev1.append('%s: not on this machine' % name)
                continue
            line, rc, out = run_line(shell, opt, text)
            good = rc == 0 and user in out.lower()
            ok1 = ok1 and good
            ev1.append('%s: exit %d, %r -> %s' % (name, rc, out[:60], 'runs' if good else 'FAILS'))
    ck('F1', 'the ForceCommand text runs under every shell present', ok1, ' | '.join(ev1))

    copies = [('allow-ssh-groups', fn), ('remote-admin', func(rad, 'Get-ForceCommandText')), ('Solo solo-sshd', func(solo, 'Get-ForceCommandText') if solo else 'NO TREE')]
    # comments and blank lines dropped: remote-admin's copy carries its reason inside the function
    norm = [(n, '\n'.join(l for l in (c or '').split('\n') if l.strip() and not l.strip().startswith('#'))) for n, c in copies if c != 'NO TREE']
    ck('F2', 'the copies of Get-ForceCommandText are the same', all(c for _n, c in norm) and len(set(c for _n, c in norm)) == 1,
       ', '.join('%s %s' % (n, 'found' if c else 'MISSING') for n, c in norm) + ('' if solo else '; Solo tree absent'))

    w = ["('ForceCommand ' + (Get-ForceCommandText $sdexe))" in asg, "('    ForceCommand ' + (Get-ForceCommandText $sdExe))" in rad,
         (solo is None) or ("('ForceCommand ' + (Get-ForceCommandText (Join-Path $app 'usr\\bin\\sd-solo.exe')))" in solo)]
    ck('F3', 'every writer uses Get-ForceCommandText', all(w) and "ForceCommand \"' + $sdexe" not in asg and "ForceCommand \"' + $sdExe" not in rad,
       'allow-ssh-groups %s, remote-admin %s, solo-sshd %s' % tuple('yes' if x else 'NO' for x in w))

    rep = func(asg, 'Repair-ForceCommandLines')
    exe = r'C:\Program Files\SD\usr\bin\sd.exe'
    sample = ['Port 22', 'ForceCommand "%s"' % exe, '# --- BEGIN SD ssh-only model - PROJECT_STATUS.md 5.6.2 ---',
              'AllowGroups sdssh', 'ForceCommand "%s"' % exe, '# --- END SD ssh-only model ---',
              '# --- BEGIN SD remote administration (RELEASE_1.1 202) - remote-admin.ps1 writes this; do not edit within this fence ---',
              'Match User sdradmin,host\\sdradmin', '    ForceCommand "%s"' % exe, '    ForceCommand "C:\\Other\\x.exe"',
              '# --- END SD remote administration ---']
    want = 'C:/PROGRA~1/SD/usr/bin/sd.exe'
    ok4, ev4 = False, 'no Repair-ForceCommandLines'
    if rep:
        arr = '@(' + ', '.join("'" + s.replace("'", "''") + "'" for s in sample) + ')'
        script = ("$begin = '# --- BEGIN SD ssh-only model - PROJECT_STATUS.md 5.6.2 ---'\n$end = '# --- END SD ssh-only model ---'\n" + rep +
                  "\n$a = @(Repair-ForceCommandLines " + arr + " '" + exe + "' '" + want + "')\n$a | ForEach-Object { 'L=' + $_ }\n"
                  "$b = @(Repair-ForceCommandLines $a '" + exe + "' '" + want + "')\n'SAME=' + (($a -join '|') -ceq ($b -join '|'))\n")
        code, out = ps_run(script)
        got = re.findall(r'(?m)^L=(.*)$', out)
        exp = list(sample)
        exp[4] = 'ForceCommand ' + want
        exp[8] = '    ForceCommand ' + want
        ok4 = got == exp and 'SAME=True' in out
        ev4 = 'outside the fence %s, SD block %s, radmin arm %s, other program %s, second pass %s' % (
            'kept' if len(got) > 1 and got[1] == sample[1] else 'CHANGED', 'repaired' if len(got) > 4 and got[4] == exp[4] else 'NOT',
            'repaired' if len(got) > 8 and got[8] == exp[8] else 'NOT', 'kept' if len(got) > 9 and got[9] == sample[9] else 'CHANGED',
            'unchanged' if 'SAME=True' in out else 'CHANGED')
    ck('F4', 'the upgrade repair rewrites only SD\'s lines in its fences, once', ok4, ev4)

    st = func(rad, 'Get-RadminArmState')
    ok5, ev5 = False, 'no Get-RadminArmState'
    m = re.search(r'(?ms)^\$RadminUser\s*=.*?^\)\s*$', rad)
    if st and m:
        keys = m.group(0)
        def arm(fc):
            body = ["    %s %s" % kv for kv in re.findall(r"@\('(\w+)', '([^']*)'\)", keys)]
            return '\n'.join(['$RadminBegin', 'Match User sdradmin,host\\sdradmin'] + body + ['    ForceCommand ' + fc, '$RadminEnd'])
        script = keys + '\n' + st + '\n'
        for tag, fc in (('NEW', want), ('OLD', '"' + exe + '"')):
            lines = arm(fc).split('\n')
            arr = '@(' + ', '.join(l if l.startswith('$') else "'" + l.replace("'", "''") + "'" for l in lines) + ')'
            script += "'%s=' + (Get-RadminArmState (%s -join \"`n\"))\n" % (tag, arr)
        code, out = ps_run(script)
        ok5 = 'NEW=open' in out and 'OLD=open' in out
        ev5 = ' '.join(re.findall(r'(?m)^(NEW=\w+|OLD=\w+)', out)) or out[:120]
    ck('F5', 'remote-admin reads an arm with the new (and the old) text as open', ok5, ev5)

    i_up = iss.find('    else\n      { 30 Nov 26 - RELEASE_1.1 411')
    ok6 = (i_up >= 0 and 'SshLimit := RepairForceCommand;' in iss[i_up:i_up + 600]
           and "'\" -RepairForceCommand' +" in iss and iss.find('function RepairForceCommand: String;') >= 0)
    ck('F6', 'an upgrade runs allow-ssh-groups.ps1 -RepairForceCommand', ok6, 'else branch at %d' % i_up)
    return [i for i, ok in rows if not ok]


def main():
    for p in (ASG, RAD, ISS):
        print('file: ' + p)
        if not os.path.isfile(p):
            print('NO TREE: ' + p)
            return 2
    print('file: ' + SOLO + ('' if os.path.isfile(SOLO) else '   (absent: F2 and F3 check the multi-user copies only)'))
    if not os.path.isfile(EXE):
        print('CANNOT RUN: no ' + EXE + ' to run under each shell')
        return 2
    user = os.environ.get('USERNAME', '').lower()
    # THE CONTROL: the old quoted long path must fail under PowerShell, as on ACEVM, or the model of sshd's line is wrong.
    line, rc, out = run_line(PS, '-c', '"' + EXE + '"')
    print('control: %s -> exit %d, %r' % (line, rc, out[:80]))
    if rc == 0 or 'C:\\Program' not in out:
        print('REFUSED: the old quoted form did not fail under PowerShell - the model is wrong, nothing here can be believed')
        return 2
    asg, rad, iss = read(ASG), read(RAD), read(ISS)
    solo = read(SOLO) if os.path.isfile(SOLO) else None
    bad = judge(asg, rad, iss, solo, user, True)
    mutants = [
        ('the text is the quoted long path again', 'F1', 'asg', "    if ($short -and $short -notmatch '\\s') { return ($short -replace '\\\\', '/') }\n", ''),
        ('remote-admin\'s copy drifts', 'F2', 'rad', "return ($short -replace '\\\\', '/')", "return ($short)"),
        ('a writer writes the quoted path', 'F3', 'asg', "('ForceCommand ' + (Get-ForceCommandText $sdexe))", "('ForceCommand \"' + $sdexe + '\"')"),
        ('the repair touches lines outside the fences', 'F4', 'asg', "        if ($in -and $l -match", "        if ($l -match"),
        ('the arm reader takes only the quoted form', 'F5', 'rad', "'^    ForceCommand (\".+\"|\\S+)$'", "'^    ForceCommand \".+\"$'"),
        ('an upgrade does not repair', 'F6', 'iss', '      SshLimit := RepairForceCommand;', '      SshLimit := \'\';'),
    ]
    missed = 0
    for name, row, which, old, new in mutants:
        src = {'asg': asg, 'rad': rad, 'iss': iss}[which]
        if old not in src:
            print('FAIL mutant did not apply (its text is gone): ' + name)
            missed += 1
            continue
        args = {'asg': asg, 'rad': rad, 'iss': iss}
        args[which] = src.replace(old, new, 1)
        mbad = judge(args['asg'], args['rad'], args['iss'], solo, user, False)
        if row in mbad:
            print('ok   mutant caught by %s: %s' % (row, name))
        else:
            print('FAIL mutant not caught (%s): %s' % (row, name))
            missed += 1
    if bad or missed:
        print('test-forcecommand-units: FAILED (%d checks failed: %s; %d mutants missed)' % (len(bad), ' '.join(bad), missed))
        return 1
    print('test-forcecommand-units: all 6 checks passed, %d mutants caught' % len(mutants))
    return 0


if __name__ == '__main__':
    sys.exit(main())
