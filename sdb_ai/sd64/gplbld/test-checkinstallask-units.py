"""test-checkinstallask-units.py - check-install.ps1 asks again on an invalid answer to "Run the checks now?".

    python test-checkinstallask-units.py

Exit 0 all checks passed, 1 a check failed, 2 the guard could not run.  No install change, no elevation: it answers NO
(or gives no answer) in every case, so the checks themselves never run.

WHY IT EXISTS (owner, 30 Nov 2026): "the installer menus should be checked for an invalid response to any of the install
questions and ask again on an invalid entry", Core and Solo alike.  The question took anything but y/yes as no.

WHAT IT DOES: runs the real check-install.ps1 (and, as mutants, copies of it with the loop broken) with answers piped in,
and counts "Please answer y or n." and "Nothing was checked." in what it printed.  It prints each run's input and the
lines it judged.

THE NULL CASE IS REFUSED: a run that never shows the question is exit 2, not a pass.
"""
import os
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
SCRIPT = os.path.join(HERE, 'check-install.ps1')
RETRY = 'Please answer y or n.'
NOTHING = 'Nothing was checked.'

CASES = [
    # (input, retries expected, label)
    ('x\nyse\n maybe\nNo\n', 3, 'three invalid answers, then No'),
    ('\n', 0, 'a bare Enter is the default, no'),
    ('n\n', 0, 'n'),
    ('NO\n', 0, 'NO, any case'),
    ('zz\n', 1, 'an invalid answer, then the end of input (the default)'),
]


def run(script, text):
    p = subprocess.run(['powershell', '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', script],
                       input=text, capture_output=True, text=True, timeout=60)
    return p.returncode, p.stdout + p.stderr


def judge(script, verbose):
    bad = []
    asked = False
    for text, want, label in CASES:
        code, out = run(script, text)
        if 'Run the checks now?' in out or RETRY in out or NOTHING in out:
            asked = True
        got = out.count(RETRY)
        ok = (got == want) and (NOTHING in out) and code == 0
        if verbose:
            print('  input %r: exit %d, "%s" x%d (want %d), "%s" %s -> %s'
                  % (text, code, RETRY, got, want, NOTHING, 'seen' if NOTHING in out else 'NOT seen', 'ok' if ok else 'WRONG'))
        if not ok:
            bad.append(label)
    return asked, bad


def main():
    print('check-install.ps1: ' + SCRIPT)
    if not os.path.isfile(SCRIPT):
        print('NO TREE: check-install.ps1 not found')
        return 2
    with open(SCRIPT, encoding='utf-8-sig') as f:
        text = f.read()
    asked, bad = judge(SCRIPT, True)
    if not asked:
        print('REFUSED: the question never appeared in any run (the null case)')
        return 2
    for b in bad:
        print('FAIL ' + b)

    loop = "        if ($answer -match '^(y|yes|n|no)?$') { break }\n        Write-Host 'Please answer y or n.'\n"
    mutants = {
        'anything is accepted (the old behaviour)': text.replace(loop, '        break\n', 1),
        'the retry line not printed': text.replace("        Write-Host 'Please answer y or n.'\n", '', 1),
    }
    missed = 0
    tmpdir = tempfile.mkdtemp(prefix='ciask-')
    for name, mt in mutants.items():
        if mt == text:
            print('FAIL mutant did not apply: ' + name)
            missed += 1
            continue
        mp = os.path.join(tmpdir, 'check-install.ps1')
        with open(mp, 'w', encoding='utf-8', newline='') as f:
            f.write(mt)
        _, mbad = judge(mp, False)
        if mbad:
            print('ok   mutant caught: ' + name)
        else:
            print('FAIL mutant not caught: ' + name)
            missed += 1
    if bad or missed:
        print('test-checkinstallask-units: FAILED (%d cases wrong, %d mutants missed)' % (len(bad), missed))
        return 1
    print('test-checkinstallask-units: all %d cases right, %d mutants caught' % (len(CASES), len(mutants)))
    return 0


if __name__ == '__main__':
    sys.exit(main())
