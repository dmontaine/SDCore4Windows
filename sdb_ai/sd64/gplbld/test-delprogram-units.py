#!/usr/bin/env python3
"""test-delprogram-units.py - deleting a program takes its compiled code, its catalogue entries and its VOC entry (RELEASE_1.1 456)

03 Dec 26 - New.  The owner, 3 Dec 2026: "deleting a program should always delete the catalog entry and compiled code", "and the voc
entry if there is one"; private: the entry of its name; global: "the admin must remove the program which also deletes it's catalog
entry, users can not remove a globally cataloged program".  Windows first; Linux S.339 matches.  The same file in SD Core for Windows
and SD Core Solo for Windows (DELETE, gpl.bp/delete; the master files page is test-toolentries-units.py T21).

  D1  prog.setup: a program file is the kernel's kind 3 that is not a .out file and not the private catalogue; its object file is the
      one the VOC names <file>.OUT, else the one beside it; the account's local catalogue VOC entries (V CS) are listed with the object
      each names; it runs once, after the file is opened (and, in Core, after edit_guard)
  D2  prog.check runs before the source is deleted and refuses anyone but the administrator a program in the global catalogue under its
      name (13052), giving the lock back and deleting nothing
  D3  prog.clean runs only after the source was deleted: the object (13051), every local entry naming that object (3040), the private
      entry of its name (3042), the global one only for the administrator (3038), then unload.object
  D4  DELETE ... ALL on a program file goes through delete.record, so nothing is skipped
  D5  13051 and 13052 are Linux's allocated texts, word for word

Reads source only.  NOT MEASURED HERE: DELETE on an install (compiled, catalogued local, private and global, as a user and as SDSYS).
  python test-delprogram-units.py [--selftest]
"""
import os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
SD64 = os.path.normpath(os.path.join(HERE, os.pardir))
FILES = {
    "delete": os.path.join(SD64, "sdsys", "gpl.bp", "delete"),
    "m13051": os.path.join(SD64, "sdsys", "messages", "13051"),
    "m13052": os.path.join(SD64, "sdsys", "messages", "13052"),
}
EXPECTED = 5


def load():
    out = {}
    for k, p in FILES.items():
        if not os.path.isfile(p):
            print("test-delprogram-units: NO TREE - missing " + p)
            sys.exit(2)
        with open(p, encoding="latin-1") as f:
            out[k] = f.read()
    print("inputs: " + ", ".join(FILES.values()))
    return out


def sect(t, a, b):
    i = t.find(a)
    if i < 0:
        return ""
    j = t.find(b, i + len(a))
    return t[i:j] if j > i else t[i:]


def checks(s):
    rows = []

    def ck(name, ok):
        rows.append((name, bool(ok)))

    d = s["delete"]
    setup = sect(d, "\nprog.setup:", "\nprog.check:")
    chk = sect(d, "\nprog.check:", "\nprog.clean:")
    clean = sect(d, "\nprog.clean:", "\n   * Avoid compiler warnings")
    drec = sect(d, "\ndelete.record:", "\nprog.setup:")
    print("  read: setup %d, check %d, clean %d, delete.record %d chars" % (len(setup), len(chk), len(clean), len(drec)))
    ck("D1 prog.setup: kind 3, not .out, not the private catalogue; the object file the VOC names <file>.OUT else beside; local V CS entries listed; called once after the open",
       len(setup) > 500
       and "if kernel(K$EDIT.KIND, pf.path) # 3 then return" in setup and "if pf.low[4] = '.out' then return" in setup
       and "then return   ;* the private catalogue" in setup
       and "read po.rec from @voc, file.name : '.out' else" in setup
       and "then obj.path = trim(po.rec<2>) else obj.path = pf.path : '.out'" in setup
       and "if upcase(lv.rec[1,1]) = 'V' and lv.rec<2> = 'CS' then" in setup
       and "if portion # '' then return" in setup
       and d.count("gosub prog.setup") == 1 and 0 < d.find("open portion, file.name to file else") < d.find("gosub prog.setup") < d.find("ids = ''"))
    i_chk = drec.find("gosub prog.check")
    i_del = drec.find("delete file, record.name")
    ck("D2 prog.check before the source delete; anyone but the administrator is refused a globally catalogued program (13052), the lock given back",
       0 < i_chk < i_del and "if not(prog.ok) then\n               release file, record.name\n               return" in drec
       and "if gcat.open and not(is.admin) then" in chk and "display sysmsg(13052, record.name)" in chk and "prog.ok = @false" in chk
       and "is.admin = kernel(K$ADMINISTRATOR, -1)" in setup)
    ck("D3 prog.clean only after the source went: object (13051), local entries naming it (3040), private (3042), global only for the administrator (3038), unload.object",
       "if rec.gone and prog.file then gosub prog.clean" in drec and "rec.gone = @false" in drec and drec.find("delete file, record.name") < drec.find("gosub prog.clean")
       and "display sysmsg(13051, record.name, ob.show)" in clean and "ob.show = kernel(K$WINPATH, obj.path)" in clean   # the Windows form (cycle 20261203-114633 showed /cygdrive)
       and "if loc.objs<li> = ob.low then" in clean and "display sysmsg(3040, loc.ids<li>)" in clean
       and "display sysmsg(3042, cn)" in clean and "if gcat.open and is.admin then" in clean and "display sysmsg(3038, cn)" in clean
       and "if cat.gone then unload.object" in clean)
    ck("D4 DELETE ... ALL on a program file goes through delete.record",
       "            if prog.file then\n               gosub delete.record\n            end else" in d)
    ck("D5 13051 and 13052 are Linux's texts word for word",
       s["m13051"] == "%1: its compiled program in %2 was deleted too\n"
       and s["m13052"] == "%1 is in the global catalog, so only the administrator can delete it; nothing was deleted\n")   # US spelling (owner's rule; test-usspelling)
    return rows


MUTANTS = [
    ("a .out file's records count as programs", "delete", "   if pf.low[4] = '.out' then return", "   null"),
    ("a user may delete a globally catalogued program", "delete", "   if gcat.open and not(is.admin) then", "   if 0 then"),
    ("the check comes after the delete", "delete", "            gosub prog.check\n", ""),
    ("the object is not deleted", "delete", "         display sysmsg(13051, record.name, ob.show) ;* xx: its compiled program in xx was deleted too\n", ""),
    ("13051 shows the internal path again", "delete", "         ob.show = kernel(K$WINPATH, obj.path)", "         ob.show = obj.path"),
    ("a local entry is matched by anything", "delete", "         if loc.objs<li> = ob.low then", "         if 1 then"),
    ("a user's delete removes the global entry", "delete", "   if gcat.open and is.admin then", "   if gcat.open then"),
    ("a failed delete still cleans", "delete", "         if rec.gone and prog.file then gosub prog.clean", "         if prog.file then gosub prog.clean"),
    ("ALL skips the cleanup", "delete", "            if prog.file then\n               gosub delete.record\n            end else", "            if 0 then\n               gosub delete.record\n            end else"),
    ("13052 reworded", "m13052", "only the administrator can delete it", "only an administrator may delete it"),
]


def main():
    s = load()
    rows = checks(s)
    if "--selftest" in sys.argv:
        bad = [n for n, ok in rows if not ok]
        if bad:
            print("test-delprogram-units: CANNOT SELFTEST - the live files already fail %s" % bad)
            return 2
        missed = 0
        for label, name, old, new in MUTANTS:
            if s[name].count(old) != 1:
                print("  [FAIL] %s: the text to mutate matches %d times in %s, not once" % (label, s[name].count(old), name))
                missed += 1
                continue
            m = dict(s)
            m[name] = s[name].replace(old, new)
            caught = [n for n, ok in checks(m) if not ok]
            print("  [%s] %s%s" % ("pass" if caught else "FAIL", label, ("  <- " + caught[0]) if caught else "  NOT CAUGHT"))
            if not caught:
                missed += 1
        print("test-delprogram-units --selftest: %d of %d mutants caught" % (len(MUTANTS) - missed, len(MUTANTS)))
        return 1 if missed else 0
    for n, ok in rows:
        print("  [%s] %s" % ("PASS" if ok else "FAIL", n))
    if len(rows) != EXPECTED:
        print("CANNOT RUN: expected %d checks, made %d" % (EXPECTED, len(rows)))
        return 2
    failed = sum(1 for n, ok in rows if not ok)
    print("test-delprogram-units: %d checks, %d failed" % (len(rows), failed))
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
