-- Zentrale #80, 28.12.2026: the steps of the guided setup, without a window. Both clients use the same ones.
local client=ONLY({"Retail","Forever"})[1]
local Project={Inline=function(_,en) return en end,Register=function(_,_,fn) fn(nil,{}) end}
GetLocale=function() return "enUS" end
assert(loadfile("Shared/Modules/SetupSteps.lua"))("NoRushFlow",Project)
local S=Project.SetupSteps
local function start(store)
    local t={store=store or {},ran={},fight=false,paints=0,answer=true}
    local function action(name) return function(finish,all)
        t.ran[#t.ran+1]=name..(all and "*" or "")
        if t.answer=="wait" then t.finish=finish elseif t.answer=="error" then error("x") else finish(t.answer,name.."!") end
    end end
    t.flow=S.Flow(t.store,{clear=action("clear"),layout=action("layout"),bars=action("bars")},function() return t.fight end,function() t.paints=t.paints+1 end)
    return t,t.flow
end
local function ran(t) return table.concat(t.ran," ") end

-- Page by page. "Next" never runs anything and stays closed until the page is done or skipped.
do
    local t,f=start()
    assert(f.Open()=="welcome" and not f.CanBack() and not f.CanSkip() and not f.CanRun() and f.CanNext())
    assert(f.Next() and f.Step()=="clear" and ran(t)=="")
    assert(not f.CanNext() and not f.Next() and f.Skip() and f.Step()=="layout" and ran(t)=="")
    assert(f.Run() and ran(t)=="layout" and f.Step()=="layout" and f.CanNext() and not f.CanSkip())
    assert(f.Back() and f.Step()=="clear" and f.CanNext() and f.Next() and f.Next() and f.Step()=="bars")
    assert(f.Run() and f.Next() and f.Step()=="done" and not f.CanNext() and not f.CanSkip() and not f.CanRun())
    assert(f.State("clear")=="skipped" and f.State("bars")=="done" and select(2,f.State("bars"))=="bars!")
    -- Before the end is closed the same page opens again, afterwards a new round starts.
    local _,again=start(t.store) assert(again.Open()=="done" and again.Finish())
    local _,round=start(t.store) assert(round.Open()=="welcome" and round.State("layout")==nil)
end
-- Closed in between: the first open page comes back.
do
    local t,f=start() f.Open() f.Next() f.Skip() f.Run()
    local _,g=start(t.store) assert(g.Open()=="bars")
end
-- One click: layout and bars, never the clearing, then the last page.
do
    local t,f=start() f.Open()
    assert(f.All() and ran(t)=="layout* bars*" and f.Step()=="done" and f.State("clear")=="skipped" and not f.Busy())
    local c,g=start() g.Open() g.Next() g.Run() g.Back() g.All()
    assert(ran(c)=="clear layout* bars*" and g.State("clear")=="done")
end
-- A failed step is not done: the page can be left, the end names it, the next opening leads back.
do
    local t,f=start() t.answer=false f.Open() f.All()
    assert(f.Step()=="done" and f.State("layout")=="failed" and f.Finish())
    local _,g=start(t.store) assert(g.Open()=="layout" and not g.CanNext() and g.CanSkip() and g.Skip() and g.State("layout")=="failed")
    local e,h=start() e.answer="error" h.Open() h.Next() h.Run() assert(h.State("clear")=="failed" and not h.Busy())
end
-- Combat: nothing starts, nothing is remembered as a click, leafing stays possible. A running "all" goes on afterwards.
do
    local t,f=start() f.Open() f.Next() t.fight=true
    assert(f.Waiting() and not f.CanRun() and not f.Run() and f.Skip() and f.Back())
    t.fight=false f.Resume() assert(ran(t)=="" and f.CanRun())
    local c,g=start() g.Open() c.fight=true assert(not g.All()) c.fight=false c.answer="wait"
    g.All() c.fight=true c.finish(true) assert(ran(c)=="layout*" and g.Waiting() and g.Busy() and g.Step()=="welcome")
    g.Resume() assert(ran(c)=="layout*")
    c.fight=false c.answer=true g.Resume() assert(ran(c)=="layout* bars*" and g.Step()=="done")
end
-- A fight in the middle of a step: it starts again afterwards, alone or as a part of "all".
do
    local t,f=start() t.answer="wait" f.Open() f.Next() f.Skip() f.Run()
    t.fight=true t.finish(nil) assert(f.Waiting() and f.Busy() and f.State("layout")==nil and ran(t)=="layout")
    t.fight=false t.answer=true f.Resume() assert(ran(t)=="layout layout" and f.State("layout")=="done" and f.Step()=="layout" and not f.Busy())
    local c,g=start() c.answer="wait" g.Open() g.All() c.fight=true c.finish(nil) c.fight=false c.answer=true g.Resume()
    assert(ran(c)=="layout* layout* bars*" and g.Step()=="done" and g.State("layout")=="done")
end
-- An error in a timer still ends the step.
do
    local said,failed geterrorhandler=function() return function(e) said=e end end
    S.Guard(function(a) assert(a==1) error("late") end,function() failed=true end)(1) assert(failed and said:find("late"))
    failed=nil S.Guard(function() end,function() failed=true end)() assert(not failed)
end
-- While a step runs nothing else starts, and a late second answer changes nothing.
do
    local t,f=start() t.answer="wait" f.Open() f.Next() f.Run()
    assert(f.Busy() and not f.Run() and not f.All() and not f.Back() and not f.Skip() and not f.CanNext() and f.Open()=="clear")
    local late=t.finish late(true) late(false) assert(f.State("clear")=="done" and not f.Busy() and ran(t)=="clear")
end
print("setup flow ok "..client)
