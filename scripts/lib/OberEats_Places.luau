-- Where orders go: houses and a few workplaces near each local, all over the map.
-- The places come from Ober Driver's list, in OberEats_OD_drops_*: "Ober Driver by armaku" (CC BY 4.0,
-- https://github.com/armaku-mods/OberDriver). Without it the fixed routes remain.
local demand=require("OberEats_Demand")
local tr=require("OberEats_Text").tr
local shops=require("OberEats_Shops")
local M={}
local NEAREST,FARTHEST=250,2000
-- Shops of the routes' destinations that also hand out errands.
local SHOPS={["247"]="24/7",["Alpha Convenience Store"]=true,["Emilio's Auto Center Food Store"]=true,["LTD Food Mart"]=true,
    ["RON Stop'N'Snack"]=true,["Redshaw's General Store"]=true,["Trotman's Supermarket"]=true,["Vetiver Minimarket"]=true,
    ["Xero Food Mart"]=true,["Emerald Springs Country Store"]=true,["Sarena's Bargain Store"]=true}
function M.new(call,log,routes,separate)
    local ok,drops=pcall(require,"OberEats_OD_drops")
    if not ok or type(drops)~="table" or type(drops.sample)~="function" then
        drops=nil
        log("Lista de destinos no disponibles, se usan los fijos")
    end
    local self={}
    local function ten(n)return math.floor(n*10+.5)end
    local picks,byPlace={}, {}
    for id,r in routes do
        local place=ten(r.pick.x).."_"..ten(r.pick.y)
        local known=byPlace[place]
        if not known then
            known={place=place,pick=r.pick,meal=r.meal,pharmacy=r.pharmacy==true,fixed={}}
            byPlace[place]=known
            table.insert(picks,known)
        end
        if r.drop.home or r.drop.business then table.insert(known.fixed,id) end
    end
    for _,r in routes do
        local d=r.drop
        local shop=SHOPS[d.name]
        local place=if shop then ten(d.x).."_"..ten(d.y) else nil
        if place and not byPlace[place] and separate(d.x,d.y) then
            local known={place=place,pick={name=if shop==true then d.name else shop,x=d.x,y=d.y,z=d.z},
                meal="Compra del súper",store=true,pharmacy=false,fixed={}}
            byPlace[place]=known
            table.insert(picks,known)
        end
    end
    for _,l in shops.locals do
        local x,y,sells=l[2],l[3],l[5]
        local place=ten(x).."_"..ten(y)
        if not byPlace[place] and separate(x,y) then
            local pharmacy=sells=="farmacia"
            local store=sells=="tienda"
            local known={place=place,pick={name=l[1],x=x,y=y,z=l[4]},store=store,pharmacy=pharmacy,fixed={},
                meal=if pharmacy then "Medicamentos" elseif store then "Compra del súper" else sells}
            byPlace[place]=known
            table.insert(picks,known)
        end
    end
    self.picks=picks
    local out=buffer.create(256)
    local function words(label)
        if not label or label==0 then return nil end
        local n=call("VISE::_GET_TEXT_LABEL","u32,buf,i32->i32",label,out,256)
        return if type(n)=="number" and n>0 and n<=64 then buffer.readstring(out,0,n) else nil
    end
    -- The list's own rows: a door at street level, near the stop, that somebody can wait at.
    local function fits(row)
        local kind,label=row[1],row[10] or 0
        -- Houses, and every place with a name that is not a local of food itself.
        if not ((kind==1 or kind==5) and label==0 or (kind==0 or kind==5) and label~=0 and not shops.skip[label]) then return false end
        return math.abs(row[4]-row[8])<=20 and (row[2]-row[6])^2+(row[3]-row[7])^2<=300^2
            and separate(row[6]/10,row[7]/10)
    end
    local function always()return 1 end
    local made,gone={}, {}
    local function route(known,d,dish)
        local id=string.format("h_%s_%d_%d",known.place,ten(d.x),ten(d.y))
        local meal,errand=demand.dish(dish)
        if meal then id..="_"..dish end
        if made[id] then return id,made[id] end
        local drop={x=d.door.x,y=d.door.y,z=d.door.z,area=if d.area~=0 then drops.area_label(d.area) else 0,spot=ten(d.x).."_"..ten(d.y),stop={x=d.x,y=d.y,z=d.z or d.door.z}}
        if d.home and d.label==0 then
            drop.home=true
            drop.zone=words(drop.area)
            drop.name=tr"Casa en "..(drop.zone or "Leonida")
        else
            drop.business=true
            drop.name=words(d.label) or words(drop.area) or tr"Oficina"
        end
        made[id]={pick=known.pick,drop=drop,meal=meal or known.meal,errand=errand,
            pharmacy=if meal then errand=="pharmacy" else known.pharmacy}
        return id,made[id]
    end
    -- A route of a saved order or of the earnings list is made again from its key.
    setmetatable(routes,{__index=function(_,id)
        if type(id)~="string" or gone[id] then return nil end
        if made[id] then return made[id] end
        local a,b,x,y,dish=id:match("^h_(%-?%d+)_(%-?%d+)_(%-?%d+)_(%-?%d+)_?(%d*)$")
        local known=a and byPlace[a.."_"..b]
        if not known or not drops then return nil end
        x,y=tonumber(x),tonumber(y)
        local found,list=pcall(drops.sample,{x=x/10,y=y/10,z=0},0,2,4,1,1,always,false,fits)
        if not found then return nil end
        for _,d in list do
            if ten(d.x)==x and ten(d.y)==y then
                local _,r=route(known,d,tonumber(dish))
                return r
            end
        end
        gone[id]=true
        return nil
    end})
    -- The area's name may not be loaded yet when the route is made.
    function self.zone(p)
        if p.area and not p.zone then p.zone=words(p.area) end
        return p.zone or "Leonida"
    end
    -- A destination for this local, no farther than `reach` from `center`, where the player is: `used(spot)` tells the
    -- ones to avoid, taken only if nothing else is left.
    function self.route(known,used,dish,center,reach)
        local from,most=known.pick,math.max(FARTHEST,reach)
        if drops then
            local function suits(row)
                local away=(row[2]/10-from.x)^2+(row[3]/10-from.y)^2
                -- The door counts too: it can be a good way from where the car stops.
                local door=(row[6]/10-center.x)^2+(row[7]/10-center.y)^2
                return away>=NEAREST^2 and away<=most^2 and door<=reach^2 and fits(row)
            end
            local found,list=pcall(drops.sample,center,0,reach,1,2,1,
                function(d)return if used(ten(d.x).."_"..ten(d.y)) then 1e-6 else 1 end,false,suits)
            if found and list[1] then return route(known,list[1],dish) end
            if not found then log("Lista de destinos: "..tostring(list));drops=nil end
        end
        local inside={}
        for _,id in known.fixed do
            local d=routes[id].drop
            if (d.x-center.x)^2+(d.y-center.y)^2<=reach^2 then table.insert(inside,id) end
        end
        if #inside==0 then return nil end
        local id=inside[math.random(#inside)]
        return id,routes[id]
    end
    return self
end
return M
