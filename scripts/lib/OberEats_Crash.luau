-- Ober Eats · What a crash does to the food. Told by how sharply the vehicle's speed changes, which no brake and no
-- curve can do, and by the damage to its body where the game keeps count of it.
local M={}
local WINDOW=.25     -- a crash is over in less
local GRIP=12        -- m/s lost or turned in a second by the tyres alone
local HIT=2.2        -- m/s beyond that: from here the food feels it, a wall at some 12 km/h
local SETTLE=.35     -- it is told once, when its worst moment is known
local EPISODE=1.2    -- what comes within this time is the same crash
-- How hard it was, in the same m/s: below HARD (a wall at some 28 km/h) it is light, from SEVERE on (some 57 km/h) the food is lost.
local HARD,SEVERE=6.8,14.5
-- Percent of the food spoiled: 2 to 5 for a light one, 8 to 18 for a hard one. They add up.
local function spoil(force)
    if force>=SEVERE then return 100,"severe" end
    if force>=HARD then return math.floor(8+(force-HARD)/(SEVERE-HARD)*10+.5),"hard" end
    return math.floor(2+math.max(0,force-HIT)/(HARD-HIT)*3+.5),"light"
end
function M.new()
    local self={}
    local past={}
    local worst,due,over=0,nil,0
    function self.reset()table.clear(past);worst,due,over=0,nil,0 end
    -- Percent of the food spoiled by a crash that has just ended, and how bad it was: "light", "hard" or "severe". `vel` is {x,y,z}; `fallen`, whether the rider lies on the ground.
    function self.step(now,v,hp,vel,fallen)
        local last=past[#past]
        if last and (now-last.at>.5 or now<last.at) then table.clear(past);last=nil end
        local hit=0
        if v and vel then
            while past[1] and (now-past[1].at>WINDOW or past[1].v~=v) do table.remove(past,1) end
            for _,p in past do
                local x,y,z=vel[1]-p.vel[1],vel[2]-p.vel[2],(vel[3]-p.vel[3])*.6
                local jolt=math.sqrt(x*x+y*y+z*z)-GRIP*(now-p.at)
                if jolt>=HIT then hit=math.max(hit,jolt) end
                if type(hp)=="number" and p.hp and hp>=0 and p.hp-hp>=12 then hit=math.max(hit,math.min(12.5,2.5+(p.hp-hp)*.12)) end
            end
            table.insert(past,{at=now,v=v,vel=vel,hp=if type(hp)=="number" then hp else nil})
        elseif last and fallen then
            -- Thrown off the bike with the backpack on.
            local speed=math.sqrt(last.vel[1]^2+last.vel[2]^2)
            if speed>=3 then hit=.5+speed*.8 end
            table.clear(past)
        end
        if due then worst=math.max(worst,hit)
        elseif hit>0 and now>=over then worst,due=hit,now+SETTLE end
        if not due or now<due then return 0 end
        local total=worst
        worst,due,over=0,nil,now+EPISODE-SETTLE
        return spoil(total)
    end
    return self
end
return M
