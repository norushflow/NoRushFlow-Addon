-- luajit tests/run.lua <Retail|Forever> <test.lua> [arguments]
-- Runs a test with the file view of one client. Older tests name Shared/Modules/X.lua for the version
-- that is installed on their client. For Retail that is Retail/Modules/ActionBars/X.lua or
-- Retail/Modules/Menu/X.lua when it exists. The TOC order itself is not changed.
local client, test = arg[1], arg[2]
assert(client == "Retail" or client == "Forever", "client missing")
local open, load, lines = io.open, loadfile, io.lines
local toc = false
local function view(path)
    local root, name = tostring(path):match("^(.-)Shared/Modules/([%w_]+%.lua)$")
    if toc or client ~= "Retail" or not name then return path end
    for _, dir in ipairs({"Retail/Modules/ActionBars/", "Retail/Modules/Menu/"}) do
        local file = open(root .. dir .. name)
        if file then file:close() return root .. dir .. name end
    end
    return path
end
io.open = function(path, ...) return open(view(path), ...) end
-- A test that loads the TOC gets both versions in the real order and the client check of Bootstrap.
io.lines = function(path, ...)
    if tostring(path):match("%.toc$") then toc = true end
    return lines(path, ...)
end
loadfile = function(path, ...) return load(view(path), ...) end
-- A failed test assertion is reported and the test goes on, so one failure does not hide the rest.
-- Errors in addon code or a broken test step still end the run. Addon code keeps the normal assert.
-- ONLY keeps the entries of a client list that belong to this client: names, interface numbers or {interface, ...}.
function ONLY(list)
    local result = {}
    for _, entry in ipairs(list) do
        local value = type(entry) == "table" and entry[1] or entry
        if type(value) == "number" then value = value == 16001 and "Forever" or "Retail" end
        if value == client then result[#result + 1] = entry end
    end
    return result
end
local failed, strict = {}, assert
assert = function(ok, ...)
    if ok then return ok, ... end
    local info = debug.getinfo(2, "Sl")
    local file = info and info.short_src or ""
    if not (file:find("tests/", 1, true) or file == test) then return strict(ok, ...) end
    failed[#failed + 1] = file .. ":" .. info.currentline .. ": " .. tostring((...) or "assertion failed")
    return ok, ...
end
local args = {[0] = test}
for i = 3, #arg do args[i - 2] = arg[i] end
arg = args
local ok, problem = xpcall(function() strict(loadfile(test))(unpack(args)) end, debug.traceback)
for _, line in ipairs(failed) do io.stderr:write("NICHT ERFUELLT ", line, "\n") end
if not ok then io.stderr:write("ABBRUCH ", problem, "\n") end
if not ok or #failed > 0 then os.exit(1) end
