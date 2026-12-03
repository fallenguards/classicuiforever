local _, ns = ...

-- The World Map module's first file: from here on this addon's namespace reads and writes ClassicUI Forever's
-- (Core/Modules.lua). Its game settings go back through its own rows' restores when it is turned off.
assert(ForeverClassicUI_AttachModule and ForeverClassicUI_AttachModule("ClassicUIForever_WorldMap", ns),
    "ClassicUI Forever: World Map needs ClassicUI Forever")
