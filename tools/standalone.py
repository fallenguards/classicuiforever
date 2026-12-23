"""Standalone packages: the full addon's built zip made into one zip per package, ClassicUI Forever: Standalone <Name>.

    python tools/standalone.py <full addon zip, or a worktree> <out dir> [--only=Id,Id]
    python tools/standalone.py --list

Each package is the whole addon (every cross-call resolves) with a generated first file, Package.lua, that sets
ns.PACKAGE (Core/Package.lua keeps its rows, boxes and modules, every other setting off) and the guard: the full addon
or another standalone enabled leaves this copy inert, every file returning at its first line. Saved variables are
renamed per package; one copy of our code ever runs, so no other global needs a new name.
"""
import io
import os
import re
import subprocess
import sys
import urllib.parse
import zipfile

SUITE = "ClassicUIForever"
# Where a package's players report problems: the full addon's tracker, the code being the same, its issue form's
# Which addon? picked by the link (.github/ISSUE_TEMPLATE, the dropdown id addon).
ISSUES = "https://github.com/fallenguards/classicuiforever/issues/new/choose?addon="
PREFIX = SUITE + "Standalone"

# id, name, pages (locale keys of options pages), roots (options rows, with every row under them), modules (modules
# with no options row), icon, forever (Forever only), project (CurseForge id once the project exists), notes.
PACKAGES = [
    # The bag bar rides the band: its rows (the Bags page's bag bar section) go with the bars. Classic fonts: the
    # buttons' key labels and counts. Era coins: bag money, quest rewards. Each piece takes the look it shows, and the
    # game windows it opens (the bank with the bags, the calendar and flight map with the maps, channels with chat).
    # A piece's id is its icon's and changelog's name (standalone_icons/<Id>.png, standalone_changelogs/<Id>.md).
    dict(id="ActionBars", name="Action Bars", pages=["GROUP_ACTION_BARS"],
         roots=["showBags", "bagsBesideBars", "hideKeyRing", "keyRingWithBags", "keyRingArtHidden", "eraBagSize",
                "reagentBagSlot", "hideBagsArt", "bagsAboveRow", "classicFonts", "bagsFoldCtrl"], modules=[], project=1771847,
         version="1.4.0",
         icon="Interface\\Icons\\INV_Sword_04", notes="The 1.x gryphon bar: square buttons, micro menu, XP bar, key ring."),
    dict(id="Bags", name="Bags", pages=["GROUP_BAGS"], roots=["eraCoins", "panelBank"], modules=["panels"],
         icon="Interface\\Icons\\INV_Misc_Bag_08", notes="1.x bag windows, one bag, and the bag bar."),
    dict(id="UnitFrames", name="Cast Bars and Unit Frames", pages=["GROUP_UNIT_FRAMES"], roots=["classicFonts", "hideLastNames"], modules=["buffArrow"],
         project=1773481, version="1.2.0",
         icon="Interface\\Icons\\INV_Misc_Head_Human_01", notes="1.x unit frames and cast bars."),
    dict(id="Nameplates", name="Nameplates", pages=["GROUP_NAMEPLATES"], roots=["classicFonts"], modules=[],
         project=1773378, version="1.1.0", icon="Interface\\Icons\\Ability_Hunter_SniperShot", notes="1.x nameplates."),
    dict(id="Chat", name="Chat", pages=["GROUP_CHAT"], roots=["panelChannels"], modules=["panels"],
         icon="Interface\\Icons\\INV_Misc_Note_01", notes="The 1.x chat frame look."),
    # The minimap and the world map are pieces of their own. The minimap takes the calendar its button opens and the
    # zone text beside its zone name; the world map the flight map, Era coins in its quest list, and the help button and
    # tips its frame carries.
    dict(id="Minimap", name="Minimap", pages=["GROUP_MINIMAP"], roots=["panelCalendar", "hideZoneText", "zoneTerritory"],
         modules=["panels"], project=1880609, version="1.0.1",
         icon="Interface\\Icons\\INV_Misc_Spyglass_03", notes="The 1.x minimap and its ring buttons."),
    dict(id="WorldMap", name="World Map", pages=["GROUP_MAP"],
         roots=["eraCoins", "panelTaxi", "hideHelpButtons", "hideHelpTips"], modules=["mapCoords", "panels"],
         project=1880607, version="1.0.1", icon="Interface\\Icons\\INV_Misc_Map_01", notes="Era's world map and its quest list."),
    # Every window in one piece (one piece runs at a time): the quest log and tracker, character, spellbook, talents,
    # Legacy and collections, professions, social, the game's own windows, menus and tooltips.
    dict(id="WindowsAndMenus", name="Windows and Menus",
         pages=["GROUP_ALL_WINDOWS", "GROUP_QUESTS", "GROUP_CHARACTER_AND_SPELLS", "GROUP_PROFESSIONS", "GROUP_SOCIAL"],
         roots=["classicFonts", "windowLocksAlways", "eraCoins", "dressUpLarge", "lootToast", "hideHelpButtons", "hideHelpTips",
                "groupFinder"],
         modules=["panels", "clientMenus", "tooltips", "questListFont"], project=1813615, version="1.3.0",
         icon="Interface\\Icons\\INV_Misc_Book_08",
         notes="The 1.x character sheet, spellbook, talents, quest log, professions and social windows, and the game's "
               "own windows and menus in 1.x frames."),
    dict(id="DamageMeterSkins", name="Damage Meter Skins", pages=["GROUP_DAMAGE_METER"], roots=[], modules=[], project=1773557,
         version="1.0.5",
         icon="Interface\\Icons\\INV_Misc_PocketWatch_01", notes="The game's damage meter in the classic look."),
]
for pkg in PACKAGES:
    pkg.setdefault("forever", False)
    pkg.setdefault("project", None)
    # Every package keeps the minimap options button: players find a package there, not by its slash command.
    if "GROUP_MINIMAP" not in pkg["pages"] and "minimapButton" not in pkg["roots"]:
        pkg["roots"] = pkg["roots"] + ["minimapButton"]
    pkg.setdefault("folder", PREFIX + pkg["id"])
    pkg.setdefault("title", "ClassicUI Forever: Standalone %s" % pkg["name"])
    pkg.setdefault("issues", ISSUES + urllib.parse.quote(pkg["title"]))
    # Each piece's own version, apart from the full addon's and from the other pieces': raise it in its entry.
    pkg.setdefault("version", "1.0.0")
# Every package's folder: the guard's list of copies of our code.
FOLDERS = [pkg["folder"] for pkg in PACKAGES]

# Files that still run while a package is inert: the notice needs its text (Core/Package.lua prints it).
LIVE = re.compile(r"^(Core/Localization\.lua|Core/Package\.lua|Locales/.*)$")
INERT_LINE = "if select(2, ...).INERT then return end "
SAVED = (("ForeverClassicUIDB", "DB"), ("ForeverClassicUICharDB", "CharDB"))
# Each package's CurseForge picture, its addon list icon in the zip; a package with none keeps its game icon.
ICONS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "standalone_icons")
ICON_FILE = "media/StandaloneIcon.tga"


def lua_list(items):
    return "{ " + ", ".join('"%s"' % item for item in items) + " }" if items else "{}"


def package_lua(pkg, icon=None):
    copies = ",\n".join('    "%s"' % folder for folder in FOLDERS)
    return "\n".join([
        "local ADDON, ns = ...",
        "-- %s, made by tools/standalone.py from the ClassicUI Forever build." % pkg["title"],
        'ns.PACKAGE = { id = "%s", title = "%s", pages = %s, roots = %s, modules = %s, broad = %s, piece = %s,' % (
            pkg["id"], pkg["title"], lua_list(pkg["pages"]), lua_list(pkg["roots"]), lua_list(pkg["modules"]),
            "true" if pkg.get("broad") else "false", "true" if pkg["folder"].startswith(PREFIX) else "false"),
        '    curseforge = %s, issues = "%s", icon = "%s" }' % (
            ('"https://www.curseforge.com/projects/%s"' % pkg["project"]) if pkg["project"] else "nil", pkg["issues"],
            (icon or pkg["icon"]).replace("\\", "\\\\")),
        "-- One copy of our code runs: the full addon or another package enabled leaves this one inert.",
        "local COPIES = {",
        copies,
        "}",
        "-- This character, as the game's AddOns list asks: with none the game answers for every character.",
        'local me = UnitGUID("player")',
        "local addons = C_AddOns",
        'if addons.GetAddOnEnableState("%s", me) > 0 then' % SUITE,
        '    ns.INERT = "full"',
        "else",
        "    for _, name in ipairs(COPIES) do",
        "        if name ~= ADDON and addons.GetAddOnEnableState(name, me) > 0 then",
        '            ns.INERT = "other"',
        "            break",
        "        end",
        "    end",
        "end",
        "-- Inert, the addon list's compartment entry still calls this; it does nothing unless the full addon set it.",
        "if ns.INERT and not ForeverClassicUI_OnAddonCompartmentClick then",
        "    ForeverClassicUI_OnAddonCompartmentClick = function() end",
        "end",
        "",
    ])


# Module addons (Modules/<Addon>/<Addon>.toc in the repo, a folder of their own in the release zip): a piece carries
# their files in its one folder, listed after the suite's, so it keeps every feature it had (one copy runs).
MODULE_TOC = re.compile(r"^Modules/([^/]+)/\1\.toc$")


def module_entries(files):
    entries = []
    for rel in sorted(files):
        m = MODULE_TOC.match(rel)
        if not m:
            continue
        for line in files[rel].decode("utf-8").replace("\r\n", "\n").split("\n"):
            line = line.strip()
            if line and not line.startswith("#"):
                entries.append("Modules\\%s\\%s" % (m.group(1), line.replace("/", "\\")))
    return entries


def toc_text(text, pkg, folder, icon=None, extra=()):
    nl = "\r\n" if "\r\n" in text else "\n"
    out, listed = [], False
    for line in text.split(nl):
        head = line.split(":", 1)[0]
        piece = folder.startswith(PREFIX)
        if head == "## Title":
            line = "## Title: " + pkg["title"]
        elif head == "## Version":
            line = "## Version: " + pkg["version"]
        elif head == "## Notes":
            line = "## Notes: " + (pkg["notes"] + " Standalone edition of ClassicUI Forever." if piece else pkg["notes"])
        elif head == "## IconTexture":
            line = "## IconTexture: " + (icon or pkg["icon"])
        elif head == "## X-Curse-Project-ID":
            if not pkg["project"]:
                continue
            line = "## X-Curse-Project-ID: %s" % pkg["project"]
        elif head == "## Interface" and pkg["forever"]:
            line = "## Interface: 16001"
        elif head in ("## SavedVariables", "## SavedVariablesPerCharacter"):
            for old, tail in SAVED:
                line = re.sub(r"\b%s\b" % old, folder + tail, line)
        elif not listed and line.strip() and not line.startswith("#"):
            out.append("Package.lua")
            listed = True
        out.append(line)
    while out and not out[-1].strip():
        out.pop()
    return nl.join(out + list(extra) + [""])


def lua_text(path, text, folder):
    for old, tail in SAVED:
        text = re.sub(r"\b%s\b" % old, folder + tail, text)
    if not LIVE.match(path):
        text = INERT_LINE + text
    return text


def icon_tga(pkg):
    """The package's addon list icon from its CurseForge picture (standalone_icons/<Id>.png) as a 64 x 64 texture."""
    path = os.path.join(ICONS, pkg["id"] + ".png")
    if not os.path.isfile(path):
        return None
    from PIL import Image
    buf = io.BytesIO()
    Image.open(path).convert("RGBA").resize((64, 64), Image.LANCZOS).save(buf, "TGA")
    return buf.getvalue()


def zip_files(full_zip):
    src = zipfile.ZipFile(full_zip)
    files = {}
    for n in src.namelist():
        if n.endswith("/"):
            continue
        if n.startswith(SUITE + "/"):
            files[n[len(SUITE) + 1:]] = src.read(n)
        elif n.startswith(SUITE + "_"):
            files["Modules/" + n] = src.read(n)
    return files


# A worktree as it is now, for trying a package in game before a release (release.sh's skip lists, comments kept).
SKIP_DIRS = ("dev/", ".github/", "tools/", "docs/")
SKIP_FILES = {".gitignore", ".luacheckrc", "release.sh", "release.conf", "README.md", "ziptest.sh", "cf_upload.py",
              "process_changelog.py"}


def tree_files(root):
    listed = subprocess.run(["git", "-C", root, "ls-files", "--cached", "--others", "--exclude-standard"],
                            capture_output=True, text=True, check=True).stdout.split("\n")
    files = {}
    for rel in listed:
        if rel and not rel.startswith(SKIP_DIRS) and rel not in SKIP_FILES and os.path.isfile(os.path.join(root, rel)):
            with open(os.path.join(root, rel), "rb") as handle:
                files[rel] = handle.read()
    return files


def build(source, out_dir, only):
    files = tree_files(source) if os.path.isdir(source) else zip_files(source)
    # The release build's commit beside each package zip, for the zip test's pass mark; a worktree build has none.
    commit = None
    if not os.path.isdir(source) and os.path.isfile(source + ".commit"):
        with open(source + ".commit", encoding="utf-8") as handle:
            commit = handle.read()
    made = []
    for pkg in PACKAGES:
        if only and pkg["id"] not in only:
            continue
        folder = pkg["folder"]
        path = "%s/%s-%s.zip" % (out_dir, folder, pkg["version"])
        tga = icon_tga(pkg)
        icon = "Interface\\AddOns\\%s\\%s" % (folder, ICON_FILE[:-4].replace("/", "\\")) if tga else None
        modules = module_entries(files)
        with zipfile.ZipFile(path, "w", zipfile.ZIP_DEFLATED) as out:
            if tga:
                out.writestr(folder + "/" + ICON_FILE, tga)
            for rel, data in sorted(files.items()):
                if MODULE_TOC.match(rel):
                    continue
                if rel == SUITE + ".toc":
                    rel = folder + ".toc"
                    data = toc_text(data.decode("utf-8"), pkg, folder, icon, modules).encode("utf-8")
                elif rel.endswith(".lua"):
                    data = lua_text(rel, data.decode("utf-8"), folder).encode("utf-8")
                out.writestr(folder + "/" + rel, data)
            out.writestr(folder + "/Package.lua", package_lua(pkg, icon).encode("utf-8"))
        if commit:
            with open(path + ".commit", "w", encoding="utf-8", newline="\n") as handle:
                handle.write(commit)
        elif os.path.exists(path + ".commit"):
            os.remove(path + ".commit")
        made.append(path)
    return made


if __name__ == "__main__":
    if "--list" in sys.argv:
        print(" ".join(pkg["id"] for pkg in PACKAGES))
        sys.exit(0)
    args = [a for a in sys.argv[1:] if not a.startswith("--only")]
    only = None
    for a in sys.argv[1:]:
        if a.startswith("--only="):
            only = set(a.split("=", 1)[1].split(","))
    if len(args) != 2 or (only and not only <= {pkg["id"] for pkg in PACKAGES}):
        sys.exit(__doc__ + "\nPackages: " + " ".join(pkg["id"] for pkg in PACKAGES))
    for path in build(args[0], args[1], only):
        print("built " + path)
