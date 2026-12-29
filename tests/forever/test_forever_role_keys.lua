-- Zentrale #80: the same role lies on the same key in every class and talent tree of Forever. The spells are written down here,
-- not read from the table, so a wrong role in GridSpells.lua shows up. Target: matrix 8111082569 with the decisions 8111173633.
local NRF={Bars={}}
assert(loadfile("Forever/Modules/ActionBars/GridSpells.lua"))(nil,{Register=function(_,_,run) run(nil,NRF) end})
local keys={"F8","F10","8","9","0","SHIFT-F8","SHIFT-F10","SHIFT-8","SHIFT-9","SHIFT-0","4","SHIFT-4",
    "CTRL-Q","CTRL-X","CTRL-E","CTRL-2","CTRL-3","CTRL-4"}
local roles={
    {"group buff","9",{WARRIOR={6673},PALADIN={20217},PRIEST={1243},MAGE={1459},DRUID={1126},SHAMAN={[3]=5675}}},
    {"group version of the buff","CTRL-3",{PRIEST={21562},MAGE={23028},DRUID={21849}}},
    {"group rescue","SHIFT-9",{SHAMAN={[3]=16190}}},
    {"resurrection","CTRL-Q",{PALADIN={7328},PRIEST={2006},SHAMAN={2008},DRUID={437138}}},
    {"combat resurrection","0",{DRUID={20484}}},
    {"big heal","1",{PALADIN={635,false,false},PRIEST={2060,2060,false},SHAMAN={false,false,331},DRUID={false,false,5185}}},
    {"instant heal or heal over time","2",{PALADIN={1311606,false,false},PRIEST={402174,139,false},SHAMAN={false,false,408521},DRUID={false,false,774}}},
    {"fast heal","3",{PALADIN={19750,19750,19750},PRIEST={2061},SHAMAN={false,false,8004},DRUID={8936}}},
    {"moved for the group version","CTRL-4",{PRIEST={976},MAGE={1008}}},
}
local checks=0
for class,trees in pairs(NRF.Bars.gridSpells) do for tree=1,3 do
    local entry,at=trees[tree],{}
    assert(#entry==18,class..tree..": 18 places")
    local function put(key,list) for _,id in ipairs(list) do
        assert(not at[id],class..tree..": "..id.." on "..tostring(at[id]).." and "..key)
        at[id]=key
    end end
    for i,key in ipairs(keys) do put(key,entry[i]) end
    for key,list in pairs(entry.core) do put(key,list) end
    for _,role in ipairs(roles) do
        local spells=role[3][class]
        local id=spells and (spells[tree] or #spells==1 and spells[1])
        if id then
            assert(at[id]==role[2],class..tree..": "..role[1].." "..id.." on "..tostring(at[id])..", not "..role[2])
            checks=checks+1
        end
    end
    if class=="MAGE" then assert(#entry[9]==0,"MAGE"..tree..": SHIFT-9 stays empty") end
end end
assert(checks==67,"checked "..checks)
print("forever role keys ok",checks)
