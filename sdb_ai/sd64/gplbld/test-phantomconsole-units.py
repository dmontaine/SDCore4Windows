#!/usr/bin/env python3
"""test-phantomconsole-units.py - a phantom leaves its parent's terminal and console (RELEASE_1.1 469).

  python C:/Users/Don/SDCoreProject/SDCore4Windows/sdb_ai/sd64/gplbld/test-phantomconsole-units.py
  python .../test-phantomconsole-units.py --selftest

No elevation, no install, no sd.  Exit 0 all checks passed, 1 a check failed, 2 it could not run.  Written 11 Dec 26.

THE DEFECT (a user's report on WC2.0-1, 7-8 Dec 2026; measured 11 Dec: a phantom typed in an SD window had that
window's console host, as the session did): op_phantom()'s child kept fds 0-2 (daemon(1, 1)), release_pipe_fds() gave
back only a pipe, and the process stayed attached to the session's console.  OS.EXECUTE's PowerShell then sat on the
session's window: the session froze, the command returned minutes late or never.  The fix is phantom_leave_console()
(win32vt.c): each of 0-2 that is a terminal is reopened on /dev/null, then FreeConsole().

***WHAT THIS IS AND IS NOT.***  It reads gplsrc/win32vt.c, sd.c, op_kernel.c and sd.h as text (comments removed): the
function tests isatty on 0, 1 and 2 only, reopens on /dev/null and calls FreeConsole(); sd.c calls it for a phantom only,
after comlin() and before the shared segment is bound; and op_phantom() does NOT call it before its exec, where it was
MEASURED not to hold (11 Dec: the MSYS2 runtime attaches the exec'd process to the console again; the first build of the
fix did that and its phantom still had the window's console host).  It cannot say a phantom has no console: only a
measurement after a cycle can (RELEASE_1.1 469's Verified cell names it).  --selftest mutates the source and requires each
mutant to be caught.
"""

import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.abspath(os.path.join(HERE, os.pardir, "gplsrc"))
FILES = ("win32vt.c", "sd.c", "op_kernel.c", "sd.h")


def strip_comments(text):
    text = re.sub(r"/\*.*?\*/", lambda m: "\n" * m.group(0).count("\n"), text, flags=re.S)
    return re.sub(r"//[^\n]*", "", text)


def func_body(code, name):
    m = re.search(r"\bvoid\s+" + name + r"\s*\(\s*void\s*\)\s*\{", code)
    if not m:
        return None
    depth, i = 1, m.end()
    while i < len(code) and depth:
        depth += {"{": 1, "}": -1}.get(code[i], 0)
        i += 1
    return code[m.end():i - 1]


def checks(srcs):
    out = []

    def ck(name, ok, detail=""):
        out.append((name, bool(ok), detail))

    code = {f: strip_comments(t) for f, t in srcs.items()}
    body = func_body(code["win32vt.c"], "phantom_leave_console")
    ck("win32vt.c defines void phantom_leave_console(void)", body is not None)
    body = body or ""
    ck("sd.h declares it", re.search(r"\bvoid\s+phantom_leave_console\s*\(\s*void\s*\)\s*;", code["sd.h"]))
    ck("it walks fds 0 to 2 and no further", re.search(r"for\s*\(\s*fd\s*=\s*0\s*;\s*fd\s*<=\s*2\s*;", body), "loop not found")
    ck("it acts only on a terminal (isatty), so a file or socket is kept",
       re.search(r"if\s*\(\s*!\s*isatty\s*\(\s*fd\s*\)\s*\)\s*continue\s*;", body))
    ck("it opens /dev/null, read for 0 and write for 1 and 2",
       re.search(r'open\s*\(\s*"/dev/null"\s*,\s*\(\s*fd\s*==\s*0\s*\)\s*\?\s*O_RDONLY\s*:\s*O_WRONLY\s*\)', body))
    ck("it puts /dev/null on the fd with dup2 and closes the spare", re.search(r"dup2\s*\(\s*null_fd\s*,\s*fd\s*\)", body)
       and re.search(r"close\s*\(\s*null_fd\s*\)", body))
    ck("it never closes 0-2 outright (a closed fd would be reused by the next open)", not re.search(r"close\s*\(\s*fd\s*\)", body))
    fds_end = body.rfind("}")
    free = re.search(r"\bFreeConsole\s*\(\s*\)\s*;", body)
    ck("it leaves the console (FreeConsole), after the fds are re-pointed", free and free.start() > fds_end,
       "FreeConsole at %s, loop ends at %s" % (free and free.start(), fds_end))

    s = re.sub(r'"(?:[^"\\\n]|\\.)*"', '""', code["sd.c"])
    calls = list(re.finditer(r"\bphantom_leave_console\s*\(\s*\)\s*;", s))
    ck("sd.c calls phantom_leave_console() once", len(calls) == 1, "found %d" % len(calls))
    if calls:
        at = calls[0].start()
        ck("only for a phantom: the call is the body of if (is_phantom)",
           re.search(r"if\s*\(\s*is_phantom\s*\)\s*$", s[:at].rstrip() + "\n", re.M) or
           re.search(r"if\s*\(\s*is_phantom\s*\)\s*\Z", s[:at].rstrip()))
        com = re.search(r"\bcomlin\s*\(\s*argc\s*,\s*argv\s*\)", s)
        ck("after comlin() (which sets is_phantom from -p)", com and com.start() < at, "comlin %s, call %s" % (com and com.start(), at))
        # main()'s bind_sysseg is the first one after comlin(); an earlier one is a declaration or another function
        bind = re.compile(r"\bbind_sysseg\s*\(").search(s, com.end()) if com else None
        ck("before main()'s bind_sysseg() (nothing else has used the terminal)", bind and at < bind.start(),
           "call %s, bind_sysseg %s" % (at, bind and bind.start()))

    c = re.sub(r'"(?:[^"\\\n]|\\.)*"', '""', code["op_kernel.c"])
    ck("op_phantom does NOT call it before its exec (measured not to hold: the runtime re-attaches the exec'd process)",
       not re.search(r"\bphantom_leave_console\s*\(\s*\)\s*;", c))
    return out


def mutants(srcs):
    res = []

    def mut(name, f, old, new):
        if old not in srcs[f]:
            res.append((name, None))
            return
        m = dict(srcs)
        m[f] = srcs[f].replace(old, new, 1)
        res.append((name, m))

    mut("the phantom's call is gone", "sd.c", "  if (is_phantom)\n    phantom_leave_console();", "  if (is_phantom)\n    ;")
    mut("every process leaves the console, not only a phantom", "sd.c", "  if (is_phantom)\n    phantom_leave_console();",
        "  phantom_leave_console();")
    mut("the call moved back before the exec", "op_kernel.c", "    release_pipe_fds(); /* ",
        "    phantom_leave_console();\n    release_pipe_fds(); /* ")
    call = "  if (is_phantom)\n    phantom_leave_console();\n"
    anchor = "  if (sysseg->flags & SSF_SUSPEND) {"
    if call in srcs["sd.c"] and anchor in srcs["sd.c"]:
        m = dict(srcs)
        m["sd.c"] = srcs["sd.c"].replace(call, "", 1).replace(anchor, call + anchor, 1)
        res.append(("the call moved after bind_sysseg", m))
    else:
        res.append(("the call moved after bind_sysseg", None))
    mut("FreeConsole is gone", "win32vt.c", "  FreeConsole();\n}", "}")
    mut("a terminal is kept (test inverted)", "win32vt.c", "    if (!isatty(fd))\n      continue;", "    if (isatty(fd))\n      continue;")
    mut("the loop stops at fd 1", "win32vt.c", "  for (fd = 0; fd <= 2; fd++) {\n    if (!isatty", "  for (fd = 0; fd <= 1; fd++) {\n    if (!isatty")
    mut("stdin opened for writing", "win32vt.c", "    int null_fd = open(\"/dev/null\", (fd == 0) ? O_RDONLY : O_WRONLY);\n    if (null_fd < 0)\n      continue;\n    if (null_fd != fd) {\n      dup2",
        "    int null_fd = open(\"/dev/null\", O_WRONLY);\n    if (null_fd < 0)\n      continue;\n    if (null_fd != fd) {\n      dup2")
    mut("the fd is closed instead of re-pointed", "win32vt.c", "      dup2(null_fd, fd);\n      close(null_fd);\n    }\n  }\n  FreeConsole",
        "      close(fd);\n      close(null_fd);\n    }\n  }\n  FreeConsole")
    mut("the declaration is gone", "sd.h", "void phantom_leave_console(void);", "")
    return res


def main():
    srcs = {}
    for f in FILES:
        p = os.path.join(SRC, f)
        if not os.path.isfile(p):
            print("test-phantomconsole-units: CANNOT RUN - no %s" % p)
            return 2
        srcs[f] = open(p, errors="replace").read()
    if "--selftest" in sys.argv:
        base = checks(srcs)
        if not all(ok for _, ok, _ in base):
            print("selftest: CANNOT RUN - the unmutated source already fails:")
            for n, ok, d in base:
                if not ok:
                    print("  FAIL %s (%s)" % (n, d))
            return 2
        bad = 0
        ms = mutants(srcs)
        for name, m in ms:
            if m is None:
                print("  [NOT APPLIED] %s" % name)
                bad += 1
                continue
            caught = [n for n, ok, _ in checks(m) if not ok]
            if caught:
                print("  [caught] %s  (%d check(s) failed)" % (name, len(caught)))
            else:
                print("  [MISSED] %s" % name)
                bad += 1
        print("test-phantomconsole-units --selftest: %d mutant(s), %d not caught" % (len(ms), bad))
        return 1 if bad else 0
    print("sources : %s (%s)" % (SRC, ", ".join(FILES)))
    res = checks(srcs)
    fails = 0
    for name, ok, detail in res:
        print("  [%s] %s%s" % ("PASS" if ok else "FAIL", name, "" if ok or not detail else "  (" + str(detail) + ")"))
        fails += 0 if ok else 1
    print("test-phantomconsole-units: %d checks, %d failed" % (len(res), fails))
    return 1 if fails else 0


if __name__ == "__main__":
    sys.exit(main())
