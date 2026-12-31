-- Ober Eats · Fines for what a courier fails to do. They live in the story save next to the money. What the wallet
-- cannot pay stays as a debt and is taken from the next deliveries.
local M={}
local KEY="OberEatsFines01"
local WALLET,BANK=0x96F2DE61,0x545AA73A
local MOST=4                 -- faults in a row that still raise the fine
M.LABEL={ruined="Pedido arruinado por golpes",undelivered="Pedido sin entregar",cancel="Cancelado con la comida",
    early="Pedido cancelado",nopickup="No recogiste el pedido",light="Golpe leve",hard="Golpe fuerte",
    slight="Daño leve",medium="Daño medio",grave="Daño grave"}
-- Food spoiled up to LIMIT percent can still be handed over, for a fine that grows with the damage. Beyond it, it is ruined.
M.LIMIT=20
M.SLIGHT=5
function M.tier(damage)
    return if damage<=0 then nil elseif damage<=M.SLIGHT then "slight" elseif damage<=12 then "medium" else "grave"
end
-- These do not count as a fault.
local MINOR={light=true,slight=true,medium=true}
local BASE={
    ruined=function(fare)return 10+fare*.5 end,undelivered=function(fare)return 10+fare*.5 end,
    cancel=function(fare)return 10+fare*.4 end,early=function()return 5 end,nopickup=function()return 8 end,
    light=function(fare)return 2+fare*.05 end,hard=function(fare)return 5+fare*.15 end,
    slight=function(fare)return 2+fare*.05 end,medium=function(fare)return 4+fare*.12 end,grave=function(fare)return 7+fare*.25 end,
}
function M.new(h)
    local self={}
    local gen,count,total,debt,faults,recent=nil,0,0,0,0,{}
    local function save()
        if not gen then return false end
        local rows={}
        for _,r in recent do table.insert(rows,r.why..","..r.amount) end
        local ok,done=pcall(vise.gameui.save_set,KEY,gen,string.format("1|%d|%d|%d|%d|%s",count,total,debt,faults,table.concat(rows,";")))
        return ok and done==true
    end
    function self.load(id)
        gen,count,total,debt,faults,recent=id,0,0,0,0,{}
        local ok,_,data=pcall(vise.gameui.save_get,KEY)
        if not ok or type(data)~="string" then return end
        local a,b,c,d,rows=data:match("^1|(%d+)|(%d+)|(%d+)|(%d+)|(.*)$")
        if not a then return end
        count,total,debt,faults=tonumber(a),tonumber(b),tonumber(c),tonumber(d)
        for why,amount in rows:gmatch("(%a+),(%d+)") do
            if BASE[why] and #recent<4 then table.insert(recent,{why=why,amount=tonumber(amount)}) end
        end
    end
    -- Every fault in a row adds a quarter.
    function self.amount(why,fare)
        return math.floor(BASE[why](fare)*(1+.25*math.min(faults,MOST))+.5)
    end
    local function cash(account,amount)
        local n=h.call("VISE::_ADD_CASH","u32,i64->i64",account,amount)
        return if type(n)=="number" and n>=0 then n else nil
    end
    -- Takes what is owed: from the cash first, then from the bank. Returns what was taken.
    function self.collect()
        if debt<=0 or not gen then return 0 end
        local sum=0
        for _,account in {WALLET,BANK} do
            local before=cash(account,0)
            if debt>0 and before and before>=1 then
                local due=debt
                local want=math.min(due,math.floor(before))
                -- Written off before the money moves, so it can never be charged twice.
                debt=due-want
                if not save() then debt=due;break end
                cash(account,-want)
                local after=cash(account,0)
                local taken=if after then math.clamp(before-after,0,want) else want
                if taken<want then debt=due-taken;save() end
                sum+=taken
            end
        end
        if sum>0 then h.log(string.format("Multas: cobrados $%d, quedan $%d por pagar",sum,debt)) end
        return sum
    end
    -- Returns the fine and what is still owed of all of them.
    function self.charge(why,fare)
        local amount=self.amount(why,fare)
        count+=1;total+=amount;debt+=amount;if not MINOR[why] then faults=math.min(faults+1,9) end
        table.insert(recent,1,{why=why,amount=amount})
        if #recent>4 then table.remove(recent) end
        if not save() then h.log("No se pudo guardar la multa") end
        h.log(string.format("Multa: $%d · %s · faltas seguidas %d",amount,M.LABEL[why],faults))
        self.collect()
        return amount,debt
    end
    -- A delivery well done forgives a fault.
    function self.good()
        if faults>0 then faults-=1;save() end
    end
    function self.view()return {count=count,total=total,debt=debt,faults=faults,recent=recent,more=25*math.min(faults,MOST)} end
    return self
end
return M
