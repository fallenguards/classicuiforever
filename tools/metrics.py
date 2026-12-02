#!/usr/bin/env python3
"""Code size at a commit, for the refactor's before/after report (dev/plans/REFACTOR.md section 4).

    python tools/metrics.py <sha>                 counts at one commit
    python tools/metrics.py <base> <head>         both, the change, and files added, deleted and moved

Files are read at the commit (git show), never from the working tree. Kinds by path: tools/tests/ tests,
tools/ and .github/ tooling, .lua elsewhere shipped Lua, .xml shipped XML, .toc, image/font/sound assets, the rest
other. Lua lines are tokenized: a line counts as code when any of it is outside a comment (strings are code), so
block comments and long strings are counted right. Shipped Lua is also counted as the TOCs list it (what loads).
"""
import collections
import re
import subprocess
import sys

ASSET = (".tga", ".blp", ".png", ".jpg", ".ttf", ".otf", ".ogg", ".mp3", ".wav")


def git(*args):
    return subprocess.run(["git", *args], capture_output=True, check=True).stdout


def kind(path):
    low = path.lower()
    if low.endswith(ASSET):
        return "assets"
    if path.startswith("tools/tests/"):
        return "tests"
    if path.startswith(("tools/", ".github/")):
        return "tooling"
    if low.endswith(".lua"):
        return "shipped lua"
    if low.endswith(".xml"):
        return "shipped xml"
    if low.endswith(".toc"):
        return "toc"
    return "other"


def long_open(text, i):
    """The level of a long bracket opening at i ([[, [=[, ...), or None."""
    m = re.match(r"\[(=*)\[", text[i:i + 64])
    return len(m.group(1)) if m else None


def lua_code_lines(text):
    """Nonblank lines holding anything outside a comment."""
    code = set()
    line, i, n = 0, 0, len(text)
    while i < n:
        c = text[i]
        if c == "\n":
            line += 1
            i += 1
        elif c in " \t\r":
            i += 1
        elif text.startswith("--", i):
            level = long_open(text, i + 2)
            if level is not None:
                close = "]" + "=" * level + "]"
                end = text.find(close, i + 4 + level)
                end = n if end < 0 else end + len(close)
                line += text.count("\n", i, end)
                i = end
            else:
                end = text.find("\n", i)
                i = n if end < 0 else end
        elif c in "'\"":
            code.add(line)
            j = i + 1
            while j < n and text[j] != c:
                if text[j] == "\\":
                    if text[j + 1:j + 2] == "\n":
                        line += 1
                        code.add(line)
                    j += 2
                    continue
                if text[j] == "\n":
                    break
                j += 1
            i = j + 1
        elif c == "[" and long_open(text, i) is not None:
            level = long_open(text, i)
            close = "]" + "=" * level + "]"
            end = text.find(close, i + 2 + level)
            end = n if end < 0 else end + len(close)
            for k in range(line, line + text.count("\n", i, end) + 1):
                code.add(k)
            line += text.count("\n", i, end)
            i = end
        else:
            code.add(line)
            i += 1
    return len(code)


def physical(text):
    if not text:
        return 0
    return text.count("\n") + (0 if text.endswith("\n") else 1)


def toc_files(sha, toc_paths):
    listed = set()
    for toc in toc_paths:
        folder = toc.rsplit("/", 1)[0] + "/" if "/" in toc else ""
        for raw in git("show", "%s:%s" % (sha, toc)).decode("utf-8", "replace").splitlines():
            entry = raw.strip()
            if entry and not entry.startswith("#"):
                listed.add(folder + entry.replace("\\", "/"))
    return listed


def count(sha):
    paths = [p for p in git("ls-tree", "-r", "--name-only", sha).decode().splitlines() if p]
    rows = collections.defaultdict(lambda: [0, 0, 0])
    lua = {}
    for path in paths:
        k = kind(path)
        row = rows[k]
        row[0] += 1
        if k == "assets":
            continue
        text = git("show", "%s:%s" % (sha, path)).decode("utf-8", "replace")
        row[1] += physical(text)
        if path.endswith(".lua"):
            n = lua_code_lines(text)
            lua[path] = n
        else:
            n = sum(1 for ln in text.split("\n") if ln.strip())
        row[2] += n
    tocs = [p for p in paths if p.endswith(".toc") and not p.startswith(("tools/", "dev/"))]
    loaded = toc_files(sha, tocs)
    loads = [p for p in loaded if p.endswith(".lua")]
    rows["loaded lua (TOCs)"] = [len(loads), 0, sum(lua.get(p, 0) for p in loads)]
    return rows


def show(title, rows):
    print(title)
    print("  %-18s %6s %9s %9s" % ("kind", "files", "lines", "code"))
    for k in sorted(rows):
        files, lines, code = rows[k]
        print("  %-18s %6d %9d %9d" % (k, files, lines, code))


def main(argv):
    if len(argv) not in (1, 2):
        sys.exit(__doc__)
    base = git("rev-parse", "--short", argv[0]).decode().strip()
    before = count(base)
    show("at %s" % base, before)
    if len(argv) == 1:
        return
    head = git("rev-parse", "--short", argv[1]).decode().strip()
    after = count(head)
    show("at %s" % head, after)
    print("change (%s..%s)" % (base, head))
    for k in sorted(set(before) | set(after)):
        b, a = before.get(k, [0, 0, 0]), after.get(k, [0, 0, 0])
        print("  %-18s %+6d %+9d %+9d" % (k, a[0] - b[0], a[1] - b[1], a[2] - b[2]))
    status = collections.Counter()
    for raw in git("diff", "-M", "--name-status", base, head).decode().splitlines():
        status[raw.split("\t")[0][0]] += 1
    print("  files: %d added, %d deleted, %d moved, %d changed" % (status["A"], status["D"], status["R"], status["M"]))


if __name__ == "__main__":
    main(sys.argv[1:])
