#!/usr/bin/env python3
"""The checker's MODULECALL rule on small cases (run by tools/tests/modulecall_rule_test.lua; not a test of its own).
Each case is a core file using ns.BagIsParked, which only the Bags module defines: flagged or not, as it should be."""
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import check  # noqa: E402

OWNER = {"Modules/ClassicUIForever_Bags/Bags.lua": "local _, ns = ...\nfunction ns.BagIsParked(frame) return frame end\n"
         "ns.BAG_SIZES = {}\nns.bagFlag = true\nlocal B = ns.band\nfunction B.PetRowTop() return 1 end\n",
         # The core makes the shared table and fills it with its own; the module adds its fields.
         "UI/Widgets.lua": "local _, ns = ...\nlocal B = ns.band or {}\nns.band = B\nfunction B.SelectionHandle() end\n"}
CASES = [
    # Unsafe: each must be flagged.
    (True, "an alias kept and called", "local function F(frame)\n    local fn = ns.BagIsParked\n    fn(frame)\nend\n"),
    (True, "a guard block closed before the call",
     "local function F(frame)\n    if ns.BagIsParked then\n        print(1)\n    end\n    ns.BagIsParked(frame)\nend\n"),
    (True, "the wrong polarity: return while it is there",
     "local function F(frame)\n    if ns.BagIsParked then return end\n    ns.BagIsParked(frame)\nend\n"),
    (True, "a far guard of the wrong kind in the same function",
     "local function F(frame)\n    if ns.BagIsParked then\n        print(1)\n    end\n" + "    print(2)\n" * 12
     + "    ns.BagIsParked(frame)\nend\n"),
    (True, "a bare call", "local function F(frame)\n    return ns.BagIsParked(frame)\nend\n"),
    (True, "or proves nothing", "local function F(frame, x)\n    if x or ns.BagIsParked then ns.BagIsParked(frame) end\nend\n"),
    (True, "the else branch", "local function F(frame)\n    if ns.BagIsParked then\n        print(1)\n    else\n"
     "        ns.BagIsParked(frame)\n    end\nend\n"),
    (True, "a value passed on", "local function F(frame)\n    Step(1, 2, ns.BagIsParked)\nend\n"),
    (True, "a guard in another function", "local function G()\n    if not ns.BagIsParked then return end\nend\n"
     "local function F(frame)\n    ns.BagIsParked(frame)\nend\n"),
    # Safe: none may be flagged.
    (False, "and on the line", "local function F(frame)\n    return ns.BagIsParked and ns.BagIsParked(frame)\nend\n"),
    (False, "inside its if", "local function F(frame)\n    if ns.BagIsParked then\n        ns.BagIsParked(frame)\n    end\nend\n"),
    (False, "inside its if with another test",
     "local function F(frame, x)\n    if x and ns.BagIsParked then ns.BagIsParked(frame) end\nend\n"),
    (False, "an early return, far above",
     "local function F(frame)\n    if not ns.BagIsParked then return end\n" + "    print(2)\n" * 12
     + "    ns.BagIsParked(frame)\nend\n"),
    (False, "an early return of a joined test",
     "local function F(frame, x)\n    if not (x and ns.BagIsParked) then return end\n    ns.BagIsParked(frame)\nend\n"),
    (False, "a presence test alone", "local function F()\n    return ns.BagIsParked ~= nil\nend\n"),
    (False, "a test in a condition", "local function F(frame)\n    if not (frame and ns.BagIsParked) then return 1 end\nend\n"),
    (True, "an elseif keeps the if's block, the call after its end",
     "local function F(frame, x)\n    if x then\n        print(1)\n    elseif ns.BagIsParked then\n        print(2)\n    end\n"
     "    ns.BagIsParked(frame)\nend\n"),
    (True, "an alias passed on through return", "local function F()\n    return ns.BagIsParked\nend\n"),
    (False, "an early return joined by or", "local function F(frame, x)\n    if not ns.BagIsParked or x then return end\n"
     "    ns.BagIsParked(frame)\nend\n"),
    (False, "inside an elseif that tests it", "local function F(frame, x)\n    if x then\n        print(1)\n"
     "    elseif ns.BagIsParked then\n        ns.BagIsParked(frame)\n    end\nend\n"),
    (False, "another name of the same module tested", "local function F(frame)\n    if ns.BAG_SIZES then\n"
     "        Step(1, ns.BagIsParked)\n        ns.BagIsParked(frame)\n    end\nend\n"),
    (False, "a module's flag read in a condition", "local function F(frame)\n    return frame and not ns.bagFlag\nend\n"),
    (True, "== nil inside the branch", "local function F(frame)\n    if ns.BagIsParked == nil then ns.BagIsParked(frame) end\nend\n"),
    (True, "== nil in parentheses inside the branch",
     "local function F(frame)\n    if (ns.BagIsParked == nil) then ns.BagIsParked(frame) end\nend\n"),
    (False, "~= nil inside the branch", "local function F(frame)\n    if ns.BagIsParked ~= nil then ns.BagIsParked(frame) end\nend\n"),
    (False, "an early return on == nil", "local function F(frame)\n    if ns.BagIsParked == nil then return end\n"
     "    ns.BagIsParked(frame)\nend\n"),
    (True, "a module's field of a core table, called bare", "local function F()\n    return ns.band.PetRowTop()\nend\n"),
    (True, "a module's field through a local alias", "local function F()\n    local B = ns.band\n    return B.PetRowTop()\nend\n"),
    (False, "a module's field behind its test", "local function F()\n    local B = ns.band\n"
     "    if B.PetRowTop then return B.PetRowTop() end\nend\n"),
    (False, "the core's own field of the table", "local function F()\n    return ns.band.SelectionHandle()\nend\n"),
    (False, "a value kept behind its test",
     "local function F(frame)\n    if ns.BagIsParked then\n        local fn = ns.BagIsParked\n        fn(frame)\n    end\nend\n"),
]

failed = 0
for want, what, code in CASES:
    corpus = dict(OWNER)
    corpus["Bar/Case.lua"] = "local _, ns = ...\n" + code
    lexed = {p: check.lex(t) for p, t in corpus.items()}
    funcs = {p: check.functions(lx) for p, lx in lexed.items()}
    got = bool(check.modulecall_hits(lexed, funcs).get("Bar/Case.lua"))
    if got != want:
        failed += 1
        print("FAIL %s: %s" % (what, "flagged" if got else "not flagged"))
print("modulecall cases: %d of %d as they should be" % (len(CASES) - failed, len(CASES)))

# MODULEKEY: db.oneBag is the Bags module's setting; each case is a line of the Action Bars module or the core.
MODULES = ('local MODULES = {\n    Bags = { addon = "ClassicUIForever_Bags", label = "GROUP_BAGS",\n'
           '        keys = { bags = true, oneBag = true },\n        cvars = {} },\n}\n')
KEY_CASES = [
    (True, "a raw read", "Bar/Case.lua", "local on = ns.db.oneBag == true\n"),
    (True, "a raw read through a local db", "Bar/Case.lua", "local db = ns.db\nif db.oneBag then Step() end\n"),
    (True, "a raw read through a local of another name", "Bar/Case.lua", "local settings = ns.db\nStep(settings.oneBag)\n"),
    (True, "by its key in brackets", "Bar/Case.lua", 'Step(ns.db["oneBag"])\n'),
    (True, "a name set to another name for it", "Bar/Case.lua",
     "local settings = ns.db\nlocal config = settings\nStep(config.oneBag)\n"),
    (True, "a name set with a fallback table", "Bar/Case.lua", "local settings = ns.db or {}\nStep(settings.oneBag)\n"),
    (True, "a name set without local", "Bar/Case.lua", "local settings\nsettings = ns.db\nStep(settings.oneBag)\n"),
    # The stated limit: a saved table handed on as an argument under another name is not followed.
    (False, "the limit: an argument of another name", "Bar/Case.lua",
     "local function Read(saved)\n    return saved.oneBag\nend\nRead(ns.db)\n"),
    (True, "compared with false", "Bar/Case.lua", "local off = ns.db.oneBag == false\n"),
    (True, "behind a test of the right kind on the line", "Bar/Case.lua",
     'local on = not ns.ModuleKeyOff("oneBag") and ns.db.oneBag == true\n'),
    (True, "behind a test of the wrong polarity", "Bar/Case.lua", 'if ns.ModuleKeyOff("oneBag") then Step(ns.db.oneBag) end\n'),
    (True, "after a guard block that closed", "Bar/Case.lua",
     'if not ns.ModuleKeyOff("oneBag") then end\nStep(ns.db.oneBag)\n'),
    (True, "in the else branch of its test", "Bar/Case.lua",
     'if not ns.ModuleKeyOff("oneBag") then\n    Step()\nelse\n    Step(ns.db.oneBag)\nend\n'),
    (True, "another module's file", "Modules/ClassicUIForever_ActionBars/Case.lua", "local on = ns.db.oneBag == true\n"),
    (False, "through the helper", "Bar/Case.lua", 'local on = ns.ModuleSetting("oneBag") == true\n'),
    (False, "a write", "Bar/Case.lua", "ns.db.oneBag = true\n"),
    (False, "a write of two", "Bar/Case.lua", "ns.db.other, ns.db.oneBag = 1, false\n"),
    (False, "a write by its key in brackets", "Bar/Case.lua", 'ns.db["oneBag"] = true\n'),
    (False, "a setting no module owns", "Bar/Case.lua", "local on = ns.db.lootToast == true\n"),
    (False, "another table's field of the same name", "Bar/Case.lua", "local on = self.db.oneBag == true\n"),
    (False, "the owner's own file", "Modules/ClassicUIForever_Bags/Case.lua", "local on = ns.db.oneBag == true\n"),
]
key_failed = 0
for want, what, path, code in KEY_CASES:
    lexed = {p: check.lex(t) for p, t in {"Core/Modules.lua": MODULES, path: "local _, ns = ...\n" + code}.items()}
    got = bool(check.modulekey_hits(lexed).get(path))
    if got != want:
        key_failed += 1
        print("FAIL modulekey, %s: %s" % (what, "flagged" if got else "not flagged"))
print("modulekey cases: %d of %d as they should be" % (len(KEY_CASES) - key_failed, len(KEY_CASES)))
sys.exit(1 if failed or key_failed else 0)
