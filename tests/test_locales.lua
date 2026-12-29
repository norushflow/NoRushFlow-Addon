-- Every translated locale file must cover the keys of its enUS file, keep placeholders and line breaks, and
-- load without errors. Texts missing in a locale fall back to English, so extra keys are errors, missing ones too.
local function run(path, locale, addon)
    local chunk = assert(loadfile(path))
    local registered
    local registry = { Register = function(_, _, fn) registered = fn end }
    local env = setmetatable({ GetLocale = function() return locale end }, { __index = _G })
    if setfenv then setfenv(chunk, env) end
    chunk("NoRushFlow", registry)
    assert(registered, path .. ": no Register call")
    registered("NoRushFlow", addon)
end

local function count(text, pattern)
    local _, n = text:gsub(pattern, "")
    return n
end

local function edges(text) return text:match("^%s*"), text:match("%s*$") end

local locales, groups = {}, {}
for line in io.lines("NoRushFlow.toc") do
    local client, group, locale = line:match("^(%a+)\\Locales\\(%a+)\\(%a%a%a%a)%.lua")
    if client and locale ~= "enUS" then
        locales[#locales + 1] = { client = client, group = group, locale = locale, path = line:gsub("\\", "/"):gsub("\r", "") }
    end
end
assert(#locales > 0, "no locale files in the TOC")

local checked = 0
for _, entry in ipairs(locales) do
    local base = entry.path:gsub("[^/]+$", "")
    local english = { L = {} }
    run(base .. "enUS.lua", "enUS", english)
    local translated = { L = {} }
    run(entry.path, entry.locale, translated)
    for key in pairs(english.L) do
        assert(translated.L[key] ~= nil, entry.path .. ": missing " .. key)
    end
    for key, value in pairs(translated.L) do
        local source = english.L[key]
        assert(source ~= nil, entry.path .. ": key not in enUS: " .. key)
        assert(type(value) == "string", entry.path .. ": not a string: " .. key)
        for _, pattern in ipairs({ "%%[sd]", "|c%x%x%x%x%x%x%x%x", "|r", "\n", "%%%d?%.?%d?[sdfg]" }) do
            assert(count(value, pattern) == count(source, pattern),
                entry.path .. ": placeholder mismatch (" .. pattern .. ") in: " .. key)
        end
        local a1, a2 = edges(entry.locale == "deDE" and key or source)
        local b1, b2 = edges(value)
        assert(a1 == b1 and a2 == b2, entry.path .. ": leading or trailing space differs: " .. key)
    end
    checked = checked + 1
end

-- Texts written in the code: Shared/Locales/Inline_<locale>.lua fills Project.InlineL, keyed by the German text.
local function loadInline(path, locale)
    local chunk = assert(loadfile(path))
    local project = {}
    local env = setmetatable({ GetLocale = function() return locale end }, { __index = _G })
    if setfenv then setfenv(chunk, env) end
    chunk("NoRushFlow", project)
    return project.InlineL or {}
end

local englishInline = loadInline("Shared/Locales/Inline_enUS.lua", "enUS")
local inlineCount = 0
for _ in pairs(englishInline) do inlineCount = inlineCount + 1 end
assert(inlineCount > 100, "Inline_enUS.lua too small")
for line in io.lines("NoRushFlow.toc") do
    local locale = line:match("^Shared\\Locales\\Inline_(%a%a%a%a)%.lua")
    if locale and locale ~= "enUS" then
        local path = line:gsub("\\", "/"):gsub("\r", "")
        local translated = loadInline(path, locale:gsub("^esMX$", "esES"))
        local n = 0
        for key, value in pairs(translated) do
            local source = englishInline[key]
            assert(source ~= nil, path .. ": key not in Inline_enUS: " .. key)
            for _, pattern in ipairs({ "%%[sd]", "%%%.%df", "|c%x%x%x%x%x%x%x%x", "|r", "\n" }) do
                assert(count(value, pattern) == count(source, pattern),
                    path .. ": placeholder mismatch (" .. pattern .. ") in: " .. key)
            end
            local a1, a2 = edges(source)
            local b1, b2 = edges(value)
            assert(a1 == b1 and a2 == b2, path .. ": leading or trailing space differs: " .. key)
            n = n + 1
        end
        assert(n == inlineCount, path .. ": " .. n .. " entries, expected " .. inlineCount)
        checked = checked + 1
    end
end
print("locales ok (" .. checked .. " files)")
