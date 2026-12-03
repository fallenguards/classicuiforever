local _, ns = ...

-- The Cast Bars and Unit Frames module's first file: from here on this addon's namespace reads and writes ClassicUI Forever's
-- (Core/Modules.lua). Its game settings go back through its own rows' restores when it is turned off.
assert(ForeverClassicUI_AttachModule and ForeverClassicUI_AttachModule("ClassicUIForever_UnitFrames", ns),
    "ClassicUI Forever: Cast Bars and Unit Frames needs ClassicUI Forever")
