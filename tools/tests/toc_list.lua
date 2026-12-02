-- The addon's TOCs for tests that walk what the game loads: the core's and every module addon's
-- (Modules/<Addon>/<Addon>.toc), each with the folder its entries are relative to. Not a test itself (no _test suffix).
return function(root)
    local tocs = { { path = root .. "/ClassicUIForever.toc", folder = "" } }
    local pipe = io.popen('git -C "' .. root .. '" ls-files "Modules/*/*.toc" 2>/dev/null')
    if pipe then
        for line in pipe:lines() do
            local folder = line:match("^(Modules/[^/]+)/[^/]+%.toc$")
            if folder then tocs[#tocs + 1] = { path = root .. "/" .. line, folder = folder .. "/" } end
        end
        pipe:close()
    end
    return tocs
end
