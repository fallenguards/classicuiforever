#!/usr/bin/env python3
"""The pull request rules (.github/scripts/pr_rules.py) on small cases, with the repo's real template
(run by tools/tests/pr_rules_test.lua; not a test of its own)."""
import os
import sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
sys.path.insert(0, os.path.join(ROOT, ".github", "scripts"))
import pr_rules  # noqa: E402

with open(os.path.join(ROOT, ".github", "pull_request_template.md"), encoding="utf-8") as handle:
    TEMPLATE = handle.read()

FILLED = TEMPLATE.replace("- [ ]", "- [x]").replace("Fixes #", "Fixes #12")
TWO_HEADINGS = "## What this changes\n\n- A thing\n\n## Tested on\n\nOffline tests passed.\n\nNo prior issue.\n"
ADDS = ('--- a/Locales/enUS_Windows.lua\n+++ b/Locales/enUS_Windows.lua\n@@ -1,2 +1,4 @@\n L["OPT_old"] = "Old"\n'
        '+L["OPT_newThing"] = "New thing"\n+L["OPT_newThing_TIP"] = "What it does."\n')
EDITS = '-L["OPT_old"] = "Old"\n+L["OPT_old"] = "Older"\n'
TIP_ONLY = '+L["OPT_old_TIP"] = "A tooltip for an option that was there."\n'

ISSUES = {
    12: {"number": 12, "labels": [{"name": "enhancement"}, {"name": "help wanted"}]},
    13: {"number": 13, "labels": [{"name": "enhancement"}]},
    14: {"number": 14, "labels": [{"name": "help wanted"}], "pull_request": {}},
}

# (name, description, diff, the words each expected problem holds; none means it passes)
CASES = [
    ("the template filled in and ticked", FILLED, "", []),
    ("a capital X and an edited AI line", FILLED.replace("- [x] One", "- [X] One").replace("yes / no", "yes"), "", []),
    ("the template as it comes: boxes not ticked", TEMPLATE, "", ["not ticked"]),
    ("a blank description", "", "", ["dropped these sections", "not ticked"]),
    ("no description at all", None, "", ["dropped these sections", "not ticked"]),
    ("two headings kept, the rest deleted", TWO_HEADINGS, "",
     ["Issue, Which piece it touches, Screenshots, Checklist", "One change"]),
    ("one box left open", FILLED.replace("- [x] Changelog", "- [ ] Changelog"), "", ["Changelog, What's New"]),
    ("a box ticked once and left open once", FILLED + "\n- [ ] One change; a new feature\n", "", ["One change"]),
    ("a heading only inside a comment", FILLED.replace("## Screenshots", "<!-- ## Screenshots -->"), "", ["Screenshots"]),
    ("a new option with an agreed issue", FILLED, ADDS, []),
    ("a new option with an agreed issue given as a link",
     FILLED.replace("Fixes #12", "https://github.com/o/r/issues/12"), ADDS, []),
    ("a new option and no issue", FILLED.replace("Fixes #12", "No prior issue."), ADDS, ["OPT_newThing) and links no issue"]),
    ("a new option and an issue without the go-ahead", FILLED.replace("#12", "#13"), ADDS, ["links no issue"]),
    ("a new option and a pull request in place of an issue", FILLED.replace("#12", "#14"), ADDS, ["links no issue"]),
    ("a new option and an issue that does not exist", FILLED.replace("#12", "#999"), ADDS, ["links no issue"]),
    ("an option's text edited", FILLED.replace("Fixes #12", ""), EDITS, []),
    ("a tooltip alone", FILLED.replace("Fixes #12", ""), TIP_ONLY, []),
]


def main():
    failed = 0
    for name, body, diff, expected in CASES:
        found = pr_rules.problems(body, TEMPLATE, diff, ISSUES.get)
        ok = len(found) == len(expected) and all(any(words in line for line in found) for words in expected)
        if not ok:
            failed += 1
            print("FAIL: %s\n  expected %r\n  found %r" % (name, expected, found))
    if pr_rules.new_options(ADDS) != ["OPT_newThing"] or pr_rules.linked_issues("see #3, o/r#4 and /issues/5") != [3, 5]:
        failed += 1
        print("FAIL: new_options or linked_issues")
    print("pr rules cases: %d, failed %d" % (len(CASES), failed))
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
