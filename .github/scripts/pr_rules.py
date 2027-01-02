"""Check a pull request's description against the template: its sections, its checklist and the issue-first rule.

A new option (a new OPT label in the English locale) needs a linked issue that carries the go-ahead label.
Usage: python pr_rules.py OWNER/REPO BASE_SHA TEMPLATE   (the description comes in the PR_BODY environment variable)
"""
import json
import os
import re
import subprocess
import sys

GO_AHEAD = "help wanted"
HEADING = re.compile(r"^##\s+(.+?)\s*$", re.M)
BOX = re.compile(r"^\s*[-*]\s*\[([ xX])\]\s*(.+?)\s*$", re.M)
OPTION = re.compile(r'^([+-])\s*L\["(OPT[A-Za-z0-9_]*)"\]\s*=', re.M)
ISSUE = re.compile(r"(?<![\w/])#(\d+)\b|/issues/(\d+)\b")


def visible(text):
    return re.sub(r"<!--.*?-->", "", text or "", flags=re.S)


def key(text):
    # A checklist line is known by its first three words, so "(AI tools used: yes)" still matches its template line.
    return " ".join(re.sub(r"[^a-z0-9]+", " ", text.lower()).split()[:3])


def missing_sections(body, template):
    have = {h.lower() for h in HEADING.findall(visible(body))}
    return [h for h in HEADING.findall(visible(template)) if h.lower() not in have]


def open_boxes(body, template):
    ticked = {}
    for mark, text in BOX.findall(visible(body)):
        ticked[key(text)] = ticked.get(key(text), True) and mark != " "
    return [text for _, text in BOX.findall(visible(template)) if not ticked.get(key(text))]


def new_options(diff):
    added, removed = set(), set()
    for sign, name in OPTION.findall(diff):
        (added if sign == "+" else removed).add(name)
    # A key both removed and added is an edit or a move; a tooltip alone is not a new option.
    return sorted(n for n in added - removed if not n.endswith("_TIP"))


def linked_issues(body):
    return sorted({int(a or b) for a, b in ISSUE.findall(visible(body))})


def agreed(numbers, lookup):
    for number in numbers:
        issue = lookup(number)
        if issue and "pull_request" not in issue and GO_AHEAD in [label["name"] for label in issue.get("labels", [])]:
            return True
    return False


def problems(body, template, diff, lookup):
    out = []
    gone = missing_sections(body, template)
    if gone:
        out.append("The description dropped these sections of the template: %s. Keep every heading of "
                   ".github/pull_request_template.md and fill it in." % ", ".join(gone))
    boxes = open_boxes(body, template)
    if boxes:
        out.append("These checklist lines are missing or not ticked: %s." % "; ".join(boxes))
    options = new_options(diff)
    if options and not agreed(linked_issues(body), lookup):
        out.append("This adds an option (%s) and links no issue with the maintainer's go-ahead. A new feature needs an "
                   'issue first, and the "%s" label on that issue is the go-ahead.' % (", ".join(options), GO_AHEAD))
    return out


def gh_lookup(repo):
    def lookup(number):
        run = subprocess.run(["gh", "api", f"repos/{repo}/issues/{number}"], capture_output=True, text=True,
                             encoding="utf-8")
        return json.loads(run.stdout) if run.returncode == 0 else None
    return lookup


def main(argv):
    repo, base, template_path = argv[1:4]
    with open(template_path, encoding="utf-8") as handle:
        template = handle.read()
    diff = subprocess.run(["git", "diff", base, "HEAD", "--", "Locales/enUS*.lua"], check=True, capture_output=True,
                          text=True, encoding="utf-8").stdout
    found = problems(os.environ.get("PR_BODY", ""), template, diff, gh_lookup(repo))
    for line in found:
        print("::error::" + line)
    if found:
        print("See .github/CONTRIBUTING.md. This check runs again when the description is edited.")
    return 1 if found else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
