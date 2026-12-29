-- zentrale #77: in the chat line of Retail the cursor stood in the colon of "Say:". Blizzard measures the channel name when it
-- changes; the add-on set its wider face only on the open line. Whatever the channel, the text starts behind the name.
local open = dofile("tests/retail_screen.lua")
local HIDDEN = {}
local function screen()
    local w = open({screen = {1920, 1080}, pixels = {1920, 1080}})
    local env, box = w.env, w.env.ChatFrame1EditBox
    local focus, hidden = false, false
    local public = env.issecretvalue
    env.issecretvalue = function(v) return v == HIDDEN or (public and public(v)) or false end
    local function label(shown)
        local t = w.widget("FontString", box)
        t:SetFont("Blizzard", 14, "") t.shown, t.words = shown, ""
        -- Eight pixels a letter at 14, wider with the face of the add-on.
        function t:GetWidth() if hidden then return HIDDEN end return self.fixed or #self.words * 8 * self.size / 14 * (self.font == "Blizzard" and 1 or 1.1) end
        return t
    end
    box.header, box.headerSuffix, box.languageHeader = label(true), label(false), label(false)
    box.headerSuffix.words = "...: "
    box.insets = {0, 13, 0, 0}
    function box:SetTextInsets(...) assert(type((...)) == "number") self.insets = {...} end
    function box:GetTextInsets() return unpack(self.insets) end
    function box:HasFocus() return focus end
    -- ChatFrameEditBoxMixin:UpdateHeader of 12.1.7.
    local function header(words, language)
        local h, s, l = box.header, box.headerSuffix, box.languageHeader
        h.fixed, h.words = nil, words
        s.shown = not hidden and h:GetWidth() > 215
        if s.shown then h.fixed = 215 end
        l.shown, l.words = language ~= nil, language or ""
        local was = hidden hidden = false
        box.insets[1] = 15 + h:GetWidth() + (s.shown and s:GetWidth() or 0) + (language and l:GetWidth() or 0)
        hidden = was
    end
    local function free(why)
        local h, s, l = box.header, box.headerSuffix, box.languageHeader
        local need = 15 + h:GetWidth() + (s.shown and s:GetWidth() or 0) + (l.shown and l:GetWidth() or 0)
        assert(math.abs(box.insets[1] - need) < .01, ("%s: text at %.1f, name ends at %.1f"):format(why, box.insets[1], need))
        assert(box.insets[2] == 13)
    end
    local function tick() for _, f in ipairs(w.all) do if f.scripts.OnUpdate and f:IsVisible() then pcall(f.scripts.OnUpdate, f, .3) end end w.flush() end
    return w, box, header, free, tick, function(v) focus = v end, function(v) hidden = v end
end

-- The usual way: the face is there after login, before the line opens.
local w, box, header, free, tick, focus, hide = screen()
header("Say: ")
w.begin()
assert(box.header.font ~= "Blizzard" and box.header.size > 14, "the face comes too late")
free("after login")
for _, case in ipairs({{"Say: "}, {"Guild: "}, {"[2. Trade - City]: "}, {"Tell Xy: "}, {"Tell Averylongname-AnEvenLongerRealmName: "}, {"Say: ", "[Darnassian] "}, {"P: "}}) do
    focus(false) tick()
    header(case[1], case[2]) focus(true) tick() free(case[1])
    header("Yell: ") tick() free("changed while open")
end

-- A line that is open already when the face comes: it gets its room at once.
w, box, header, free, tick, focus, hide = screen()
header("Say: ") focus(true)
local before = box.insets[1]
w.begin()
assert(box.header.font ~= "Blizzard" and box.insets[1] > before) free("open line")

-- A whisper name the client keeps secret: no error, and Blizzard's own next measurement is right.
w, box, header, free, tick, focus, hide = screen()
header("Tell Xy: ") hide(true) focus(true)
w.begin()
assert(#(w.spaces.UI.Kompakt.skinErrors or {}) == 0 and box.header.font ~= "Blizzard")
for why in pairs(w.problems) do error(why) end
header("Tell Xy: ") hide(false) free("secret name")
print("Retail chat input: cursor behind every channel name OK")
