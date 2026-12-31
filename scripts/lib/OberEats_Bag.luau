-- Ober Eats · The paper bag of an order. It hangs from the left hand while the order is out of the backpack, goes to
-- the customer at the handover and stays at the door when nobody takes it.
--
-- body_prop makes the object, owns it and knows how the game reads a pin. Its own way to place an object turns it
-- with the bone, and a bag must hang: here the turn of the hand is read from its knuckles every tick and the bag is
-- pinned again when it is no longer upright.
local BodyProp=require("body_prop")
local Grip=require("OberEats_Grip")
local M={}
local MODEL="ober_eats_bag"
local LEAN=math.rad(7)     -- the bottom away from the leg
local BASE=.396            -- from the handles, the model's origin, down to the base
local TURN=math.rad(1.5)   -- pinned again past this
local SHIFT=.006
local INSIDE=.016         -- half a finger and the handle

local function sub(a,b)return {a[1]-b[1],a[2]-b[2],a[3]-b[3]} end
local function dot(a,b)return a[1]*b[1]+a[2]*b[2]+a[3]*b[3] end
local function len(a)return math.sqrt(dot(a,a)) end
local function unit(a)
    local l=len(a)
    if l<1e-5 then return nil end
    return {a[1]/l,a[2]/l,a[3]/l}
end
local function cross(a,b)return {a[2]*b[3]-a[3]*b[2],a[3]*b[1]-a[1]*b[3],a[1]*b[2]-a[2]*b[1]} end
local function cols(x,y,z)return {{x[1],y[1],z[1]},{x[2],y[2],z[2]},{x[3],y[3],z[3]}} end
local function flip(a)return {{a[1][1],a[2][1],a[3][1]},{a[1][2],a[2][2],a[3][2]},{a[1][3],a[2][3],a[3][3]}} end
local function mul(a,b)
    local out={}
    for i=1,3 do
        out[i]={}
        for j=1,3 do out[i][j]=a[i][1]*b[1][j]+a[i][2]*b[2][j]+a[i][3]*b[3][j] end
    end
    return out
end
local function apply(a,v)return {dot(a[1],v),dot(a[2],v),dot(a[3],v)} end
local function between(a,b)
    local trace=0
    for i=1,3 do for j=1,3 do trace+=a[i][j]*b[i][j] end end
    return math.acos(math.clamp((trace-1)/2,-1,1))
end

function M.new(h)
    local call,log=h.call,h.log
    local carried,given,left=nil,{},nil
    local seconds,missing=0,false

    -- Hand of `ped`: wrist, knuckles of the middle and little fingers, and the joint the handles rest on.
    local function points(c)
        local wrist=h.bone(c.ped,c.wrist)
        if not wrist then return nil end
        local middle,joint=h.bone(c.ped,c.middle),h.bone(c.ped,c.joint)
        -- In a closed hand the handles rest inside the bend of the finger, not on its joint.
        local closed=c.grip.closed()
        if middle and joint and closed>0 then
            local tip=h.bone(c.ped,c.tip)
            local into=tip and unit(sub({(middle[1]+tip[1])/2,(middle[2]+tip[2])/2,(middle[3]+tip[3])/2},joint))
            local k=INSIDE*closed
            if into then joint={joint[1]+into[1]*k,joint[2]+into[2]*k,joint[3]+into[3]*k} end
        end
        return wrist,middle,h.bone(c.ped,c.little),joint
    end
    -- Axes fixed to the hand, whatever they are to the game.
    local function palm(wrist,middle,little)
        if not wrist or not middle or not little then return nil end
        local x=unit(sub(middle,wrist))
        local across=cross(sub(middle,wrist),sub(little,wrist))
        if not x or len(across)<.0006 then return nil end
        local z=unit(across)
        if not z then return nil end
        return cols(x,cross(z,x),z)
    end
    -- Where the bag hangs: its wide side along the walk, printed on both.
    local function hang(body,wrist,middle,joint)
        local fx,fy=body.m[1][2],body.m[2][2]
        local ahead=unit({fx,fy,0})
        if not ahead then return nil end
        local right={ahead[2],-ahead[1],0}
        local s,c=math.sin(LEAN),math.cos(LEAN)
        local up={right[1]*s,right[2]*s,c}
        local side={-right[1]*c,-right[2]*c,s}
        local grip={wrist[1],wrist[2],wrist[3]-.09}
        if joint and len(sub(joint,wrist))<.22 then grip=joint
        elseif middle and len(sub(middle,wrist))<.22 then grip=middle end
        return grip,cols(ahead,side,up)
    end
    local function show(c,on)
        local obj=c.prop.obj
        if obj and (c.shown~=on or c.seen~=obj) then
            c.shown,c.seen=on,obj
            call("ENTITY::SET_ENTITY_VISIBLE","h,b->",obj,on)
        end
    end
    local function carrier(ped)
        local wrist=h.index(ped,"SKEL_L_Hand",18905)
        if not wrist then return nil end
        local c={ped=ped,wrist=wrist,middle=h.index(ped,"SKEL_L_Finger20",26612),little=h.index(ped,"SKEL_L_Finger40",26614),
            joint=h.index(ped,"SKEL_L_Finger21",4185),tip=h.index(ped,"SKEL_L_Finger22",4186),grip=Grip.new(h,ped),check=0,still=0}
        c.prop=BodyProp.new({models={MODEL},bone=wrist,looks=1,storage_key="oe_v2_rotation",place_key="oe_bag_"..tostring(wrist),
            start_wait=1,log=function(s)log("Bolsa: "..s) end,
            target_fn=function(body)
                local a,b,_,d=points(c)
                if not a then return nil,nil end
                return hang(body,a,b,d)
            end})
        return c
    end
    local function pin(c,off,loc)
        c.off,c.loc,c.still=off,loc,0
        return c.prop:pin_at(off,loc)
    end
    local function carry(c,dt,want,hidden)
        local prop=c.prop
        local wrist,middle,little,joint
        local hand
        if want then
            wrist,middle,little,joint=points(c)
            hand=palm(wrist,middle,little)
        end
        -- With the hand's axes there is no need to stand still for a first look.
        if hand and prop.fit and prop.stage=="zero" then prop.still_s=0;prop.bone_m=nil end
        prop:update(dt,want,c.ped)
        if not want or not prop.obj then c.turn=nil;c.grip.update(dt,false);return end
        if hand and prop.fit and prop.stage=="zero" and prop.bone_m then
            c.turn=mul(flip(hand),prop.bone_m.m)
            c.off,c.fine=nil,false
            prop.stage,prop.kept="worn",true
            log("Bolsa en la mano")
        end
        if prop.stage=="worn" and c.turn and hand then
            local body=prop:frame(c.ped)
            local at,axes
            if body then at,axes=hang(body,wrist,middle,joint) end
            if at then
                c.still+=dt
                -- The first reading can come mid-stride: read again once with the hand at rest.
                if not c.fine and c.off and c.still>.35 and prop.still_s>.35 then
                    local now=prop:frame(prop.obj)
                    if now then c.turn=mul(flip(hand),mul(now.m,flip(c.loc)));c.fine=true end
                end
                local bone=flip(mul(hand,c.turn))
                local off,loc=apply(bone,sub(at,wrist)),mul(bone,axes)
                c.check+=dt
                local lost=false
                if c.check>=1 then c.check=0;lost=not prop:attached(prop.obj,c.ped) end
                if lost or not c.off or between(loc,c.loc)>TURN or len(sub(off,c.off))>SHIFT then pin(c,off,loc) end
            end
        end
        local out=not hidden and (prop.stage=="worn" or prop.stage=="final")
        show(c,out)
        c.grip.update(dt,out)
    end
    local function available()
        if call("STREAMING::IS_MODEL_VALID","u64->b",vise.mm3_64(MODEL))~=false then return true end
        if not missing then missing=true;log("Bolsa de papel no disponible: reinicia el juego para cargar el modelo") end
        return false
    end
    local function drop(c,why)
        if c then c.grip.stop();c.prop:remove(why) end
    end
    local bag={}
    function bag.update(dt,ped,want,hidden)
        seconds+=dt
        if carried and carried.ped~=ped then drop(carried,"otro personaje");carried=nil end
        if want and ped and not carried and available() then carried=carrier(ped) end
        if carried then
            carry(carried,dt,want,hidden)
            -- A new order tries again after a failure.
            if not want and not carried.prop.obj then carried.grip.stop();carried=nil end
        end
        for i=#given,1,-1 do
            local g=given[i]
            if h.valid(g.c.ped) and seconds<g.till then carry(g.c,dt,true,false)
            else drop(g.c,"entregada");table.remove(given,i) end
        end
        if left then
            local at=if ped then h.coords(ped) else nil
            if seconds>left.till or (at and (at.x-left.x)^2+(at.y-left.y)^2>45^2) then drop(left.c,"recogida");left=nil end
        end
    end
    -- To the customer's hand, the same bag when the player had it out.
    function bag.give(ped)
        if not available() then return end
        local obj=carried and carried.prop.obj
        local c=carrier(ped)
        if not c then return end
        if obj then
            carried.grip.stop();carried.prop:hold(nil);carried.prop:forget();carried.prop.stage="none"
            carried=nil
            c.prop.bone,c.prop.ped,c.prop.ped_model=c.wrist,ped,tostring(call("ENTITY::GET_ENTITY_MODEL","h->u64",ped))
            call("ENTITY::DETACH_ENTITY","h,b,b->",obj,false,false)
            c.prop.model_i,c.prop.model=1,vise.mm3_64(MODEL)
            c.prop:take(obj)
            show(c,false)
        end
        table.insert(given,{c=c,till=seconds+60})
    end
    -- On the floor at `p`, for a delivery with nobody at the door.
    function bag.leave(p,yaw)
        local obj=carried and carried.prop.obj
        if not obj or not p then return end
        if left then drop(left.c,"otra entrega") end
        local c=carried
        c.grip.stop()
        carried=nil
        call("ENTITY::DETACH_ENTITY","h,b,b->",obj,false,false)
        call("ENTITY::SET_ENTITY_COORDS_NO_OFFSET","h,v3,b,b,b,f32->",obj,p.x,p.y,p.z+BASE,false,false,false,0)
        call("ENTITY::SET_ENTITY_ROTATION","h,v3,i32,b->",obj,0,0,0,2,true)
        call("ENTITY::SET_ENTITY_HEADING","h,f32->",obj,yaw or 0)
        call("ENTITY::FREEZE_ENTITY_POSITION","h,b->",obj,true)
        show(c,true)
        left={c=c,x=p.x,y=p.y,till=seconds+120}
        log("Bolsa en la entrada")
    end
    function bag.unload(why)
        drop(carried,why)
        for _,g in given do drop(g.c,why) end
        if left then drop(left.c,why) end
        carried,given,left=nil,{},nil
    end
    return bag
end
return M
