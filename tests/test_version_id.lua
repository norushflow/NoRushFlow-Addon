-- Private test packages carry an ID behind the version (tools/testpaket.py). The release path must refuse it.
local function read(path) local f=assert(io.open(path)) local t=f:read("*a") f:close() return t end
local version=assert(read("NoRushFlow.toc"):match("\n## Version: ([^\r\n]+)"))
assert(not version:find("test",1,true),"the repository keeps the release version: "..version)
local id=version.."-test.8+7fa0a68"
-- The setup compares releases, otherwise every test package would open the welcome window again.
for _,path in ipairs({"Retail/Modules/HUD/Core.lua","Forever/Modules/HUD/Core.lua"}) do
    local line=assert(read(path):match("\n(UI%.RELEASE = [^\n]+)"),path)
    for given,want in pairs({[id]=version,[version]=version,["1.5.0-beta.2"]="1.5.0-beta.2",["1.5.0-beta.2-test.9+abcdef1"]="1.5.0-beta.2"}) do
        local UI={VERSION=given}
        assert((loadstring or load)("local UI=... "..line))(UI)
        assert(UI.RELEASE==want,path.." "..given.." "..tostring(UI.RELEASE))
    end
end
for _,path in ipairs({"Retail/Modules/Setup/Welcome.lua","Forever/Modules/Setup/Welcome.lua","Retail/Modules/HUD/Core.lua"}) do
    for line in read(path):gmatch("[^\n]+") do
        assert(not (line:find("welcomeVersion",1,true) and line:find("UI.VERSION",1,true)),path..": "..line)
    end
end
local code=[[
import sys, tempfile, pathlib
sys.path.insert(0, "tools"); sys.dont_write_bytecode = True
import package, testpaket
version, files = package.manifest()
toc = pathlib.Path("NoRushFlow.toc").read_bytes()
test_id = version + "-test.8+7fa0a68"
marked = testpaket.stamp(toc, version, test_id)
assert marked.replace(test_id.encode(), version.encode()) == toc
number = testpaket.next_number
assert number("# x\n", "Forever") == 8 and number("# x\n", "Retail") == 9
# Both branches start from the same log. Their numbers never meet, also after several builds in a row (zentrale #81).
taken = {}
for client, odd in (("Retail", 1), ("Forever", 0)):
    log = "# x\n49\ta\n50\tb\n"
    for _ in range(4):
        n = number(log, client)
        assert n % 2 == odd and n > 50 and n not in taken, (client, n)
        taken[n] = client
        log += f"{n}\t{client}{n}\n"
assert sorted(taken) == [51, 52, 53, 54, 55, 56, 57, 58], taken
root = package.ROOT
with tempfile.TemporaryDirectory() as folder:
    package.ROOT = pathlib.Path(folder)
    (package.ROOT / package.TOC).write_bytes(marked)
    try: package.manifest()
    except ValueError as error: assert "Invalid TOC version" in str(error), error
    else: raise SystemExit("release path accepts a test ID")
rows = [l.split("\t") for l in (root / testpaket.LOG).read_text().splitlines() if not l.startswith("#")]
assert len({r[0] for r in rows}) == len(rows) == len({r[1] for r in rows})
]]
local path=os.tmpname()
local f=assert(io.open(path,"w")) f:write(code) f:close()
local ok=os.execute("python3 '"..path.."'")
os.remove(path)
assert(ok==0 or ok==true,"testpaket.py")
print("test ID: stamped copy only, setup and release path unaffected")
