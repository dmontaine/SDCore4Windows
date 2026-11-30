"""test-followlc-units.py - sd.iss follows Linux Core on PATH, Python and an ssh server that was already installed.

    python test-followlc-units.py

Exit 0 all checks passed, 1 a check failed, 2 the guard could not run.  No install, no elevation: it reads sd.iss.

WHY IT EXISTS (S.316, 30 Nov 2026).  The owner, on the three installer differences left OPEN by the shared behaviour check:
"on all three follow linux core" (Linux chat, mail 2026-11-30T2230).  Linux Core asks none of these questions, so:
  F1  no "Add SD Core to the system PATH" task; the [Registry] PATH entry has no Tasks: and still honours the
      administrator's earlier off (PathNoteSaysOff, RELEASE_1.1 371) and a true upgrade;
  F2  no "Install Python" task and no upgrade Python page; PythonChosen is PythonExeOffered;
  F3  with an ssh server already installed, ONE box (sshremotepresent), unticked; ApplySshFirewall leaves a server SD did
      not install alone when that box is unticked, BEFORE it can reach -Restrict;
  F4  the old boxes (sshremoteshut, sshremoteopen) are gone, and SshRemoteWanted reads the new one.
It prints each check's evidence.  THE NULL CASE IS REFUSED: a sd.iss without [Tasks] or ApplySshFirewall is exit 2.
MUTANTS, each of which must turn a check red: the PATH box back; the PATH note ignored; a Python task back; the Python
page back; the ssh box ticked; the early exit removed; the old open box back.
"""
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ISS = os.path.join(HERE, 'sd.iss')


def read(p):
    with open(p, encoding='utf-8', errors='replace', newline='') as f:
        return f.read().replace('\r\n', '\n')


def code_only(s):
    """sd.iss less its comments: ; lines, (* *) blocks and { text } ones ({app} has no space after the brace, so it stays)."""
    s = re.sub(r'(?m)^\s*;.*$', '', s)
    s = re.sub(r'\(\*.*?\*\)', '', s, flags=re.S)
    return re.sub(r'\{\s[^}]*\}', '', s)


def body(code, head):
    m = re.search(head, code, re.M)
    if not m:
        return None
    rest = code[m.end():]
    n = re.search(r'^(function|procedure) ', rest, re.M)
    return rest[:n.start()] if n else rest


def task(code, name):
    m = re.search(r'^Name: "' + re.escape(name) + r'";(.*?)(?=\n\S|\Z)', code, re.M | re.S)
    return m.group(1) if m else None


def judge(text, verbose=False):
    code = code_only(text)
    rows = []

    def ck(i, what, ok, ev=''):
        rows.append((i, what, bool(ok), ev))

    reg = re.search(r'ValueName: "Path"; ValueData: "\{olddata\};\{app\}\\usr\\bin"; \\\n\s*([^\n]*)', code)
    regline = reg.group(1) if reg else ''
    ck('F1', 'no PATH task; the PATH entry has no Tasks:, keeps NotOnPath, skips a true upgrade and the noted off',
       task(code, 'addtopath') is None and reg is not None and 'Tasks:' not in regline
       and "NotOnPath('{app}\\usr\\bin')" in regline and '(not TrueUpgrade)' in regline and '(not PathNoteSaysOff)' in regline,
       regline or 'no PATH entry')
    pc = body(code, r'^function PythonChosen')
    ck('F2', 'no Python task, no Python page, and PythonChosen is PythonExeOffered',
       task(code, 'installpython') is None and 'PythonPage' not in code and pc is not None
       and re.sub(r'\s+', ' ', pc).strip() == ': Boolean; begin Result := PythonExeOffered; end;',
       re.sub(r'\s+', ' ', pc or 'no PythonChosen').strip()[:80])
    tp = task(code, 'sshremotepresent')
    ck('F3a', 'one present-server box, sshremotepresent, unticked, shown only over a present server and not on a kept reinstall',
       tp is not None and re.search(r'Flags:[^;\n]*\bunchecked\b', tp) is not None
       and 'Check: (not SshServerAbsent) and (not KeptConfReinstall)' in tp, (tp or 'absent').strip()[:160])
    af = body(code, r'^function ApplySshFirewall')
    i_exit = af.find('if (not SshWasAbsent) and (not SshRemoteWanted) then') if af else -1
    i_restrict = af.find("' -Restrict'") if af else -1
    i_exit_body = af.find('Exit;', i_exit) if i_exit >= 0 else -1
    ck('F3b', 'ApplySshFirewall leaves a server SD did not install alone when the box is unticked, before any -Restrict',
       af is not None and i_exit >= 0 and i_restrict > 0 and 0 <= i_exit_body < i_restrict,
       'exit at %d, its Exit at %d, -Restrict at %d' % (i_exit, i_exit_body, i_restrict))
    sw = body(code, r'^function SshRemoteWanted')
    ck('F4', 'the old boxes are gone and SshRemoteWanted reads sshserver\\sshremote and sshremotepresent',
       task(code, 'sshremoteshut') is None and task(code, 'sshremoteopen') is None and sw is not None
       and "WizardIsTaskSelected('sshremotepresent')" in sw and "WizardIsTaskSelected('sshserver\\sshremote')" in sw
       and 'sshremoteopen' not in sw and 'sshremoteshut' not in sw, re.sub(r'\s+', ' ', sw or 'none').strip()[:120])
    if verbose:
        for i, what, ok, ev in rows:
            print('  [%s] %-4s %s\n         %s' % ('PASS' if ok else 'FAIL', i, what, ev))
    return [i for i, _w, ok, _e in rows if not ok]


def main():
    print('sd.iss: ' + ISS)
    if not os.path.isfile(ISS):
        print('NO TREE: sd.iss not found')
        return 2
    text = read(ISS)
    if '[Tasks]' not in text or 'function ApplySshFirewall' not in text:
        print('REFUSED: sd.iss has no [Tasks] or no ApplySshFirewall (the null case)')
        return 2
    bad = judge(text, True)
    mutants = [
        ('the PATH box back', '[Tasks]\n', '[Tasks]\nName: "addtopath"; Description: "Add SD Core to the system PATH"\n', 'F1'),
        ("the administrator's PATH off ignored", ' and (not PathNoteSaysOff)', '', 'F1'),
        ('a Python task back', '[Tasks]\n', '[Tasks]\nName: "installpython"; Description: "Install Python for all users"; Flags: unchecked\n', 'F2'),
        ('the Python page back', 'function PythonChosen: Boolean;\nbegin\n  Result := PythonExeOffered;',
         'function PythonChosen: Boolean;\nbegin\n  Result := PythonPage.Values[0];', 'F2'),
        ('the ssh box ticked', 'GroupDescription: "1)  The ssh server is already installed."; Flags: unchecked;',
         'GroupDescription: "1)  The ssh server is already installed.";', 'F3a'),
        ('the early exit removed', '  if (not SshWasAbsent) and (not SshRemoteWanted) then\n', '  if False then\n', 'F3b'),
        ('the old open box back', '[Tasks]\n', '[Tasks]\nName: "sshremoteopen"; Description: "x"\n', 'F4'),
    ]
    missed = 0
    for name, old, new, row in mutants:
        if old not in text:
            print('FAIL mutant did not apply (its text is gone): ' + name)
            missed += 1
            continue
        mbad = judge(text.replace(old, new, 1))
        if row in mbad:
            print('ok   mutant caught by %s: %s' % (row, name))
        else:
            print('FAIL mutant not caught (%s): %s' % (row, name))
            missed += 1
    if bad or missed:
        print('test-followlc-units: FAILED (%d checks failed: %s; %d mutants missed)' % (len(bad), ' '.join(bad), missed))
        return 1
    print('test-followlc-units: all 5 checks passed, %d mutants caught' % len(mutants))
    return 0


if __name__ == '__main__':
    sys.exit(main())
