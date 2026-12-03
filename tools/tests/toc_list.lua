-- The addon's TOCs for tests that walk what the game loads: the core's and every module addon's
-- (Modules/<Addon>/<Addon>.toc), each with the folder its entries are relative to; tocs.files: every Lua file they
-- load, as a path from the addon's root, the core's first. Not a test itself (no _test suffix). A test that reads
-- ClassicUIForever.toc alone misses every file moved into a module (tools/tests/toc_walk_test.lua).
return function(root)
    local tocs = { { path = root .. "/ClassicUIForever.toc", folder = "" } }
    local pipe = io.popen('git -C "' .. root .. '" ls-files --cached --others --exclude-standard "Modules/*/*.toc" 2>/dev/null')
    if pipe then
        for line in pipe:lines() do
            local folder = line:match("^(Modules/[^/]+)/[^/]+%.toc$")
            if folder then tocs[#tocs + 1] = { path = root .. "/" .. line, folder = folder .. "/" } end
        end
        pipe:close()
    end
    tocs.files = {}
    for _, toc in ipairs(tocs) do
        local handle = assert(io.open(toc.path, "rb"))
        for line in handle:read("a"):gmatch("[^\r\n]+") do
            local file = line:match("^([^#%s].-%.lua)%s*$")
            if file then tocs.files[#tocs.files + 1] = toc.folder .. file:gsub("\\", "/") end
        end
        handle:close()
    end
    return tocs
end
