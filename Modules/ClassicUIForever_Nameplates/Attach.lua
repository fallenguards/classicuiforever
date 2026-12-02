local _, ns = ...

-- The Nameplates module's first file: from here on this addon's namespace reads and writes ClassicUI Forever's
-- (Core/Modules.lua). Its game settings go back through the core's ledger when it is turned off.
assert(ForeverClassicUI_AttachModule and ForeverClassicUI_AttachModule("ClassicUIForever_Nameplates", ns),
    "ClassicUI Forever: Nameplates needs ClassicUI Forever")
