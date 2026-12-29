-- docs/agent-aoe-audit.md: every build has one row, every listed spell belongs to that build in the reviewed DB2 data,
-- and "in F" means that the current damage template of that build holds all of them (zentrale #52).
local profiles = assert(loadfile("tests/test_tartarus_coverage.lua"))("profiles")
local clients = ONLY and ONLY({"Retail","Forever"}) or {"Retail","Forever"}
local function read(path) local f = assert(io.open(path)) local s = f:read("*a") f:close() return s end
-- Text of one template below `at`: [spec] = {...} or the entry at that position.
local function template(source, class, spec, at)
    local text = source:sub(at or 1):gsub("%-%-[^\n]*", "")
    local block = text:match("\n    "..class.." = (%b{})")
    if not block then return end
    block = block:sub(2, -2)
    local named = block:match("%["..spec.."%] = (%b{})")
    if named then return named end
    local i, from = 0, 1
    while true do
        local open, close = block:find("%b{}", from)
        if not open then return end
        if not block:sub(from, open-1):find("=", 1, true) then i = i+1 if i == spec then return block:sub(open, close) end end
        from = close+1
    end
end
local rows, client = {}, nil
for line in read("docs/agent-aoe-audit.md"):gmatch("[^\n]+") do
    client = line:match("^## (%a+)$") or client
    local class, spec, ids, state = line:match("^| (%u+) | (%d+) | [^|]+ | ([^|]+) | ([^|]+) |")
    if class then
        local key = client..class..spec
        assert(not rows[key], "twice: "..key)
        rows[key] = {ids = ids, state = state}
    end
end
for _, name in ipairs(clients) do
    local source = read(name == "Retail" and "Retail/Modules/ActionBars/NRFRotationPresets.lua" or "Shared/Modules/NRFRotationPresets.lua")
    -- The first table with this client holds the current F templates.
    local first = assert(source:find("\n"..name.." = {", 1, true))
    local count = {}
    for _, p in ipairs(profiles) do if p.client == name then
        local key = name..p.class..p.spec
        local row = rows[key]
        assert(row, "no row for "..key)
        if row then
            local own, level = {}, {}
            for _, s in ipairs(p.spells) do own[s.id], level[s.id] = true, s.level end
            local n = 0
            for id in row.ids:gmatch("%d+") do
                n = n+1
                assert(own[tonumber(id)], key.." does not have "..id)
                if row.state == "in F" then assert((template(source, p.class, p.spec, first) or ""):find("%f[%d]"..id.."%f[%D]"), key.." F template lacks "..id) end
            end
            -- "G umgesetzt" and the area templates name the same builds.
            local at = assert(source:find("local areaPresets = {", 1, true))
            local areas = source:sub(at):match("%b{}")
            local entry = template("\n"..areas, p.class, p.spec)
            assert((entry ~= nil) == (row.state == "G umgesetzt"), key.." template and list differ")
            if entry then for id in row.ids:gmatch("%d+") do assert(entry:find("%f[%d]"..id.."%f[%D]"), key.." G template lacks "..id) end end
            assert(n > 0 or row.state == "Lücke", key.." has no spell but is "..row.state)
            assert(({["G umgesetzt"]=1, ["in F"]=1, offen=1, ["Lücke"]=1})[row.state], key.." state "..row.state)
            count[row.state] = (count[row.state] or 0)+1
        end
        rows[key] = nil
    end end
    print(name..": G "..(count["G umgesetzt"] or 0)..", in F "..(count["in F"] or 0)..", offen "..(count.offen or 0)..", Lücke "..(count["Lücke"] or 0))
end
