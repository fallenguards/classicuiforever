local _, ns = ...

-- The Windows and Menus module's first file: from here on this addon's namespace reads and writes ClassicUI Forever's
-- (Core/Modules.lua). Its game settings go back through its own rows' restores when it is turned off.
assert(ForeverClassicUI_AttachModule and ForeverClassicUI_AttachModule("ClassicUIForever_Windows", ns),
    "ClassicUI Forever: Windows and Menus needs ClassicUI Forever")
