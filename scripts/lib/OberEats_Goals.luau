-- Ober Eats · Daily goals: three a day of the game's clock, from 5 in the morning to 5 in the morning, with a bonus each.
-- They live in the story save next to the money, so loading an older save gives back both or neither.
local text=require("OberEats_Text")
local tr=text.tr
local M={}
local KEY="OberEatsGoals01"
local FIRST,DEADLINE=5,21
-- What each kind counts for one delivery.
local GAIN={
    by=function(d)return if d.hour>=FIRST and d.hour<DEADLINE then 1 else 0 end,
    count=function()return 1 end,
    clean=function(d)return if d.damage==0 then 1 else 0 end,
    quick=function(d)return if d.quick then 1 else 0 end,
    rush=function(d)return if d.rush then 1 else 0 end,
    errand=function(d)return if d.errand then 1 else 0 end,
    tips=function(d)return d.tip end,
    earn=function(d)return d.paid end,
}
local function title(g)
    local n=g.need
    if g.kind=="by" then return string.format(tr"Haz %d entregas antes de las %d h",n,if text.english() then "9 pm" else DEADLINE) end
    if g.kind=="count" then return string.format(tr"Haz %d entregas",n) end
    if g.kind=="clean" then return string.format(tr"Haz %d entregas sin golpes",n) end
    if g.kind=="quick" then return string.format(tr"Haz %d entregas rápidas",n) end
    if g.kind=="tips" then return string.format(tr"Gana $%d en propinas",n) end
    if g.kind=="rush" then return string.format(tr"Haz %d entregas en hora pico",n) end
    if g.kind=="errand" then return tr"Haz un encargo de farmacia o súper" end
    return string.format(tr"Gana $%d con tus entregas",n)
end
local function detail(kind)
    if kind=="clean" then return tr"Sin un solo golpe en el envase" end
    if kind=="quick" then return tr"En menos de la mitad del plazo" end
    if kind=="rush" then return tr"De 7 a 9, de 12 a 14 y de 19 a 22 h" end
    if kind=="errand" then return tr"Medicinas o compras del súper" end
    if kind=="earn" then return tr"Incluye tarifas y propinas" end
    return tr"Todas valen"
end
-- `credit(amount)` answers "paid", "refused" or "unknown".
function M.new(h,credit)
    local self={}
    local gen,day,list=nil,nil,{}
    local hour=0
    local function save()
        if not gen or not day then return false end
        local rows={}
        for _,g in list do table.insert(rows,string.format("%s,%d,%d,%d,%d",g.kind,g.need,g.have,g.bonus,if g.paid then 1 else 0)) end
        local ok,done=pcall(vise.gameui.save_set,KEY,gen,"1|"..day.."|"..table.concat(rows,";"))
        return ok and done==true
    end
    function self.load(id)
        gen,day,list=id,nil,{}
        local ok,_,data=pcall(vise.gameui.save_get,KEY)
        if not ok or type(data)~="string" then return end
        local when,rows=data:match("^1|(%-?%d+)|(.+)$")
        if not when then return end
        local found={}
        for kind,need,have,bonus,paid in rows:gmatch("(%a+),(%d+),(%d+),(%d+),([01])") do
            if GAIN[kind] and #found<3 and tonumber(need)>0 then
                table.insert(found,{kind=kind,need=tonumber(need),have=tonumber(have),bonus=math.min(tonumber(bonus),200),paid=paid=="1"})
            end
        end
        if #found>0 then day,list=tonumber(when),found end
    end
    -- The same day gives the same goals; how much they ask goes by the hours that are left.
    local function draw()
        local function pick(salt,options)
            local x=math.sin(day*12.9898+salt*78.233)*43758.5453
            return options[math.floor((x-math.floor(x))*#options)+1]
        end
        local short=hour>=18 or hour<FIRST
        local n=if short then 2 elseif hour<9 then 5 elseif hour<13 then 4 else 3
        list={if short then {kind="count",need=2,bonus=20} else {kind="by",need=n,bonus=n*12}}
        local few=if short then 1 else 0
        table.insert(list,pick(1,{{kind="clean",need=3-few,bonus=30-few*10},{kind="quick",need=3-few,bonus=36-few*12}}))
        local more={{kind="tips",need=if short then 20 else 40,bonus=if short then 15 else 30},
            {kind="earn",need=if short then 80 else 150,bonus=if short then 20 else 40},{kind="errand",need=1,bonus=25}}
        if hour>=FIRST and hour<20 then table.insert(more,{kind="rush",need=2,bonus=35}) end
        table.insert(list,pick(2,more))
        for _,g in list do g.have,g.paid=0,false end
    end
    -- Keeps the day. True when new goals have just been given out.
    function self.watch(today)
        if not gen or not today.known then return false end
        hour=today.hour
        local date=h.call("CLOCK::GET_CLOCK_DAY_OF_MONTH","->i32")
        local month=h.call("CLOCK::GET_CLOCK_MONTH","->i32")
        if type(date)~="number" then return false end
        local now=(if type(month)=="number" then month else 0)*31+date-(if hour<FIRST then 1 else 0)
        if now==day then return false end
        day=now
        draw()
        save()
        local names={}
        for _,g in list do table.insert(names,g.kind.." "..g.need) end
        h.log("Metas del día: "..table.concat(names,", "))
        return true
    end
    local function late(g)return g.kind=="by" and not g.paid and g.have<g.need and (hour>=DEADLINE or hour<FIRST) end
    -- Counts a delivery and pays what is reached. Returns the goals paid now.
    function self.delivered(d)
        local won={}
        if not day then return won end
        for _,g in list do
            if g.have<g.need then g.have=math.min(g.need,g.have+GAIN[g.kind](d)) end
        end
        for _,g in list do
            if g.have>=g.need and not g.paid then
                -- Sealed in the save before the money moves, so it can never be paid twice.
                g.paid=true
                if not save() then g.paid=false
                else
                    local result=credit(g.bonus)
                    if result=="paid" then table.insert(won,{title=title(g),bonus=g.bonus})
                    elseif result=="refused" then g.paid=false end
                    h.log(string.format("Meta %s: +$%d %s",g.kind,g.bonus,result))
                end
            end
        end
        save()
        return won
    end
    function self.view()
        if not day then return nil end
        local out={done=0}
        for _,g in list do
            if g.paid then out.done+=1 end
            local money=g.kind=="tips" or g.kind=="earn"
            table.insert(out,{title=title(g),detail=detail(g.kind),share=g.have/g.need,bonus=g.bonus,done=g.paid,late=late(g),
                count=if money then "$"..g.have..tr" de ".."$"..g.need else g.have..tr" de "..g.need})
        end
        return out
    end
    return self
end
return M
