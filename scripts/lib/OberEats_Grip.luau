-- Ober Eats · The left hand closed round the handles of the paper bag.
--
-- VISE adds a turn to a bone on top of the game's animation (vise.anim.pose). Which way a finger bends is not
-- written down anywhere. On Jason it measured as -Z of the bone, so that is tried first; if the hand does not close, it
-- is measured on the ped itself: each finger is turned a little about each of its axes, and how far its tip goes towards
-- the palm gives the axis to bend it about. How far to turn is not trusted either: the bend is read back and corrected
-- until the fingers are where a hand that carries a light bag has them: a loose hook, a little more closed towards the
-- little finger. The thumb stays as the game has it: its joints do not bend about the axis of the others.
local M={}
local KEY="oe48_grip"
local TRY=math.rad(14)
local HOLD=.09                   -- for a turn to reach the skeleton
-- How bent the joints of each finger are, from the index to the little one: first, second and tip.
local HOOK={{30,60,22},{34,65,25},{38,68,28},{42,70,30}}
for _,f in HOOK do for j=1,3 do f[j]=math.rad(f[j]) end end
local MOST={math.rad(70),math.rad(95)}
local SLACK=math.rad(6)          -- what the hand moves by itself meanwhile
local USUAL={{0,0,-1},{0,0,-1}}
local CLOSE=.22
local function sub(a,b)return {a[1]-b[1],a[2]-b[2],a[3]-b[3]} end
local function dot(a,b)return a[1]*b[1]+a[2]*b[2]+a[3]*b[3] end
local function cross(a,b)return {a[2]*b[3]-a[3]*b[2],a[3]*b[1]-a[1]*b[3],a[1]*b[2]-a[2]*b[1]} end
local function unit(a)
    local l=math.sqrt(dot(a,a))
    return if l>1e-5 then {a[1]/l,a[2]/l,a[3]/l} else nil
end
local function turn(axis,angle)
    local s=math.sin(angle/2)
    return {x=axis[1]*s,y=axis[2]*s,z=axis[3]*s,w=math.cos(angle/2)}
end
local known
local proven=false              -- they closed a hand in this session
local distrust=false            -- the usual axes did not
-- A finger is a hinge: its axis is one of the bone's own. What the measure adds to that is the ped moving meanwhile.
local function snap(a)
    for k=1,3 do
        if math.abs(a[k])>.72 then
            local out={0,0,0}
            out[k]=if a[k]>0 then 1 else -1
            return out
        end
    end
    return a
end
local function saved()
    if known==nil then
        known=false
        local ok,text=pcall(vise.storage.get,KEY)
        local n={}
        if ok and type(text)=="string" then for v in text:gmatch("[^,]+") do table.insert(n,tonumber(v)) end end
        if #n==6 then
            local a,b=unit({n[1],n[2],n[3]}),unit({n[4],n[5],n[6]})
            if a and b then known={a,b} end
        end
    end
    return known or (if distrust then nil else USUAL)
end
function M.new(h,ped)
    local pose=vise.anim and vise.anim.pose
    local self={}
    local fingers,wrist={},nil
    local stage,wait,tries,weight,bent,want=nil,0,0,0,nil,nil
    local seen,moved,origin={},{},nil
    local sent,since,look,closing,checked,off=false,0,0,0,false,false
    if not pose or not pose.set_many or not pose.clear then off=true end
    if not off then
        wrist=h.index(ped,"SKEL_L_Hand",18905)
        for f=1,4 do
            local joints={}
            for j=0,2 do joints[j+1]=h.index(ped,"SKEL_L_Finger"..f..j) end
            if #joints==3 then table.insert(fingers,{at=joints,name="skel_l_finger"..f,want=HOOK[f]}) end
        end
        if not wrist or #fingers<3 then off=true;h.log("Agarre: sin huesos de los dedos") end
    end
    -- Axes of the hand: along the fingers and out of the palm. Of the left one.
    local function hand()
        local w=h.bone(ped,wrist)
        local a,b=h.bone(ped,fingers[2].at[1]),h.bone(ped,fingers[#fingers].at[1])
        if not w or not a or not b then return nil end
        local along=unit(sub(a,w))
        local back=along and unit(cross(sub(a,w),sub(b,w)))
        return if back then along else nil,back and {-back[1],-back[2],-back[3]}
    end
    -- Bend of the first two joints of each finger, and where the tip is from the first one, towards the palm.
    local function read()
        local along,palm=hand()
        if not along then return nil end
        local out={}
        for i,f in fingers do
            local a,b,c=h.bone(ped,f.at[1]),h.bone(ped,f.at[2]),h.bone(ped,f.at[3])
            if not a or not b or not c then return nil end
            local p,q=sub(b,a),sub(c,b)
            local one=math.atan2(dot(p,palm),dot(p,along))
            local two=math.atan2(dot(q,palm),dot(q,along))
            local tip=sub(c,a)
            out[i]={one,(two-one+math.pi)%(2*math.pi)-math.pi,dot(tip,palm),dot(q,palm)}
        end
        return out
    end
    local function send(make)
        local list={}
        for i,f in fingers do
            for j=1,3 do
                local rot=make(i,j)
                if rot then table.insert(list,{bone=f.name..(j-1),rot=rot}) end
            end
        end
        if #list==0 then return true end
        sent=true
        local ok,done,why=pcall(pose.set_many,ped,list,{weight=1,additive=true,ttl_ms=1500})
        if ok and done~=false then return true end
        off=true
        h.log("Agarre no disponible: "..tostring(if ok then why else done))
        return false
    end
    local function release()
        if sent then sent=false;pcall(pose.clear,ped) end
    end
    local function give(why)
        off=true
        release()
        h.log("Agarre: "..why)
    end
    -- Stage 0 and 7 look at the hand as it is. 1 to 3 turn the first joints, 4 to 6 the second ones.
    local function measure(dt)
        if not stage then stage,wait,seen=0,0,{} end
        local axis=(stage-1)%3+1
        if stage>=1 and stage<=6 then
            local joint=if stage<=3 then 1 else 2
            local a={0,0,0};a[axis]=1
            -- A bone left out keeps the turn it had: the others are sent straight.
            if not send(function(_,j)return turn(a,if j==joint then TRY else 0) end) then return end
        else release() end
        wait+=dt
        if wait<HOLD then return end
        local now=read()
        if not now then stage=nil;tries+=1;if tries>20 then give("la mano no se puede leer") end;return end
        seen[stage]=now
        stage+=1;wait=0
        if stage<=7 then return end
        stage=nil
        tries+=1
        local axes,still={}, true
        for joint=1,2 do
            local sum={0,0,0}
            for i in fingers do
                local field=joint+2
                local rest=(seen[0][i][field]+seen[7][i][field])/2
                still=still and math.abs(seen[0][i][field]-seen[7][i][field])<.006
                for k=1,3 do sum[k]+=seen[(joint-1)*3+k][i][field]-rest end
            end
            local size=math.sqrt(dot(sum,sum))/#fingers
            axes[joint]=if size>.0022 then unit(sum) else nil
        end
        if still and axes[1] and axes[2] then
            known={snap(axes[1]),snap(axes[2])}
            h.log(string.format("Agarre medido: %.2f %.2f %.2f · %.2f %.2f %.2f",axes[1][1],axes[1][2],axes[1][3],axes[2][1],axes[2][2],axes[2][3]))
            origin=seen[7]
        elseif tries>=6 then give(if still then "los dedos no responden" else "la mano no se queda quieta") end
    end
    -- From 0, the hand as the game has it, to 1, round the handles.
    function self.closed()return if off or not bent then 0 else weight end
    function self.update(dt,on)
        if off then return end
        local axes=saved()
        if on and not axes then measure(dt);return end
        if not on and stage then stage=nil;release() end
        if not axes then return end
        if on and not bent then
            local now=origin or read()
            origin=nil
            if not now then return end
            bent,want,checked,since,look,closing={},{},false,1,0,0
            for i,f in fingers do
                want[i]={math.clamp(f.want[1]-now[i][1],0,MOST[1]),math.clamp(f.want[2]-now[i][2],0,MOST[2]),f.want[3]}
                bent[i]=table.clone(want[i])
            end
            moved=now
        end
        if not bent then return end
        weight=math.clamp(weight+(if on then dt else -dt)/CLOSE,0,1)
        if weight==0 then release();bent=nil;return end
        since+=dt
        -- Towards the bend asked for, without a jump.
        local moving=weight<1 or not on
        for i in fingers do
            for j=1,2 do
                local d=want[i][j]-bent[i][j]
                if math.abs(d)>.004 then bent[i][j]+=math.clamp(d,-3*dt,3*dt);moving=true end
            end
        end
        if moving or since>.4 then
            since=0
            local k=weight*weight*(3-2*weight)
            if not send(function(i,j)return turn(axes[math.min(j,2)],bent[i][j]*k) end) then return end
        end
        if weight<1 or not on then look=0;return end
        look+=dt;closing+=dt
        if look<.12 then return end
        look=0
        local now=read()
        if not now then return end
        for i,f in fingers do
            for j=1,2 do
                local short=f.want[j]-now[i][j]
                if math.abs(short)>.07 then want[i][j]=math.clamp(want[i][j]+math.clamp(short*.5,-.16,.16),0,MOST[j]) end
            end
        end
        if checked or closing<1.4 then return end
        checked=true
        local got,asked,one,two={0,0},{0,0},0,0
        for i,f in fingers do
            for j=1,2 do
                got[j]+=now[i][j]-moved[i][j]
                asked[j]+=math.max(f.want[j]-moved[i][j],0)
            end
            one+=now[i][1];two+=now[i][2]
        end
        local text=string.format("%.0f° de %.0f°, falanges a %.0f° y %.0f°",math.deg((got[1]+got[2])/#fingers),math.deg((asked[1]+asked[2])/#fingers),math.deg(one/#fingers),math.deg(two/#fingers))
        local slack=SLACK*#fingers
        if got[1]>=asked[1]*.45-slack and got[2]>=asked[2]*.45-slack then
            h.log("Mano cerrada: "..text)
            if not proven then
                proven=true
                pcall(vise.storage.set,KEY,string.format("%.4f,%.4f,%.4f,%.4f,%.4f,%.4f",axes[1][1],axes[1][2],axes[1][3],axes[2][1],axes[2][2],axes[2][3]))
            end
        elseif not proven and not distrust then
            -- Neither the usual axes nor any kept ones: looked for on this hand.
            h.log("La mano no cerró ("..text.."), se mide")
            distrust,known=true,false
            pcall(vise.storage.set,KEY,"")
            release()
            bent,weight=nil,0
        else
            give("la mano no cerró ("..text..")")
            if not proven then known=false end
        end
    end
    function self.stop()release();stage,bent,weight=nil,nil,0 end
    return self
end
return M
