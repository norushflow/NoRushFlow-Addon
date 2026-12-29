-- Astra review of 28.12.2026, V1: the packager takes every tracked file that .pkgmeta does not leave out. What remains must be exactly the
-- files the add-on needs (tools/package.py), or tools/verify-package.py stops the release.
local function lines(command)
    local pipe, list = assert(io.popen(command .. " 2>/dev/null")), {}
    for line in pipe:lines() do list[#list + 1] = line end
    pipe:close() return list
end
local tracked = lines("git --no-optional-locks ls-files")
if #tracked == 0 then print("no git checkout, nothing compared") return end
local ignored, inside = {}, false
for line in io.lines(".pkgmeta") do
    if line:find("^ignore:") then inside = true elseif line:find("^%S") then inside = false end
    local name = inside and line:match("^%s+%-%s+(.-)%s*$")
    if name then ignored[name] = true end
end
local wanted, count = {}, 0
for _, path in ipairs(lines([==[python3 -B -c "import sys; sys.path.insert(0,'tools'); from package import manifest; print(*[p.as_posix() for p in manifest()[1]], sep='\n')"]==])) do
    wanted[path] = true count = count + 1
end
assert(count > 300, "the manifest cannot be read")
local wrong, found = {}, {}
for _, path in ipairs(tracked) do
    if not path:find("^%.") and not ignored[path] and not ignored[path:match("^[^/]+")] then
        found[path] = true
        if not wanted[path] then wrong[#wrong + 1] = "too much: " .. path end
    end
end
for path in pairs(wanted) do if not found[path] and not ignored[path] then wrong[#wrong + 1] = "missing or not tracked: " .. path end end
assert(#wrong == 0, table.concat(wrong, "\n"))
print("package contents ok (" .. count .. " files)")
